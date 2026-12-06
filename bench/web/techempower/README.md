# TechEmpower-style HTTP + database benchmark

Five HTTP/1.1 workloads, one host, and one shared database per stack. This is not an official TechEmpower Framework Benchmarks submission. The database arms use embedded, **non-durable** storage, not a remote database.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/te-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/te-1-light.svg"><img src="../../../docs/assets/bench/te-1-light.svg" alt="TechEmpower: /json (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/te-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/te-2-light.svg"><img src="../../../docs/assets/bench/te-2-light.svg" alt="TechEmpower: /db (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/te-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/te-3-light.svg"><img src="../../../docs/assets/bench/te-3-light.svg" alt="TechEmpower: /fortunes (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/te-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/te-4-light.svg"><img src="../../../docs/assets/bench/te-4-light.svg" alt="TechEmpower: /queries (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/te-5-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/te-5-light.svg"><img src="../../../docs/assets/bench/te-5-light.svg" alt="TechEmpower: /updates (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/te-6-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/te-6-light.svg"><img src="../../../docs/assets/bench/te-6-light.svg" alt="TechEmpower: /json p50 Latency" width="390"></picture>
</p>

## Workloads

| GET | Work per request |
| --- | --- |
| `/json` | Serialize `{"message":"Hello, World!"}`. |
| `/db` | Read one randomly chosen World row. |
| `/queries?queries=20` | Read 20 independently sampled rows from one consistent snapshot. |
| `/fortunes` | Fetch 12 standard rows, append the request-time row, sort by UTF-8 byte order, and render an escaped HTML5 table. |
| `/updates?queries=20` | Read and overwrite 20 sampled rows in one atomic transaction, then serialize the updated rows. |

`World` has 10,000 rows with IDs `1..10000`; the seed is `1 + (id × 73) mod 10000`. Update values are sampled from `1..10000`. Sampling is with replacement; for duplicate keys, the last write wins and the response preserves operation order. The `queries` count defaults to one for absent, malformed or non-positive input and is capped at 500. No stack serves cached JSON, HTML, or HTTP responses.

## Results from this host

Median **requests/s**, rounded to the nearest request. Bold marks the fastest median, not statistical significance. [Raw samples and latency percentiles](results.json) include every measured iteration.

| Endpoint | AlienWeb + AlienDB | Go | Bun | Node.js | Python + SQLite |
| --- | ---: | ---: | ---: | ---: | ---: |
| `/json` | **322,220** | 114,950 | 162,365 | 116,043 | 38,091 |
| `/db` | **191,553** | 156,709 | 167,304 | 102,717 | 31,277 |
| `/queries?queries=20` | 62,105 | **89,780** | 69,566 | 75,972 | 9,909 |
| `/fortunes` | **127,166** | 42,566 | 63,159 | 55,642 | 18,583 |
| `/updates?queries=20` | 7,690 | **92,051** | 56,797 | 61,921 | 4,649 |

AlienWeb led three endpoints. Go led batch reads and writes, by **1.45×** and **12.0×** over AlienWeb respectively. Backend semantics matter: a packed array with a write lock is not a persistent MVCC index, and SQLite is executing SQL and maintaining a WAL. These are comparisons of the whole configured stacks, not language-only or database-only results.

### Method and hardware

- Alien compiler and libraries from the benchmark branch base `f63cd88aa`. Linux x86-64 KVM guest, AMD EPYC Genoa, 192 visible vCPUs. The one-minute load average fell from **246.09 to 222.43** during the sweep. CPU affinity was identical for all arms; the cores were not reserved. In particular, the observed AlienWeb `/db` range (160k–194k) overlaps Bun's (134k–200k). Do not treat the point-read ordering as definitive.
- `W=4` per server: four ACR workers/acceptors, `GOMAXPROCS=4`, four `SO_REUSEPORT` worker threads for Bun and Node, or four asyncio processes sharing a listening socket for Python. One server runs at a time. The Go driver uses eight logical CPUs separate from the pinned servers, and the same 64 persistent `TCP_NODELAY` connections for every sample. Each connection has at most one outstanding request.
- Every arm passes conformance **before any timing**. The verifier checks status, MIME, JSON structure and ranges, seed values, random ID diversity, count edges and read-after-update values. It compares the entire sorted HTML document, normalizing quote and plus entity spellings but requiring the literal `&lt;script&gt;` and `&lt;/script&gt;` escapes. It rejects raw script markup. During warmup and timing, every response also gets a status, MIME and payload-shape check.
- Three rounds, rotating endpoint and stack order. Fresh tables and server for each sample. The client warms each connection with 100 requests, waits at a barrier, then times 500 requests per connection (32,000 total). Throughput includes client validation; request latency is measured through receipt of the complete response. Reported p50 and p99 are medians of per-run percentiles, not pooled histograms.

| Stack | HTTP/runtime | Database |
| --- | --- | --- |
| AlienWeb | `--acr --strict-types -O2`, 64 KiB nursery | AlienDB in-memory MVCC; one World snapshot owner, immutable Fortune snapshot |
| Go 1.27.3 | `net/http`, `encoding/json`, `html/template` | Shared dense table, `RWMutex` held across each batch |
| Bun 1.3.11 | `Bun.serve`, `JSON.stringify` | Shared dense table, versioned atomic reads and exclusive batch writes |
| Node.js 24.19.0 | `node:http`, `JSON.stringify` | Same table and application code as Bun |
| CPython 3.9.25 | asyncio streams, `json`, `html.escape` | One SQLite WAL database on tmpfs, `synchronous=OFF`, one connection per worker |

### AlienWeb profile and tuning

Sampled the initial implementation with `perf record -e cycles:u -F 999`, using a separate `-g` build and the same 64-client driver. Self samples on `/db` were led by `rt_spin_lock` (19%). On `/queries`, primary-key lookup and row unpacking (`world-value` and `rt_b_map_get_raw`) accounted for 34%; on `/updates`, minor/major GC accounted for 21% and map lookups for another 12%. Fortune escaping and sorting were distributed across several small functions; the final renderer streams directly into one buffer using AlienWeb's text escaper with a literal HTML skeleton.

The tuned implementation sends one packed batch through the mailbox and encodes JSON in a pre-sized affine `strbuf` on the connection actor. Updates stage fixed-schema World row overwrites in a single new table root and publish through `db-exec-txn`; intermediate roots are never visible. The fixed schema has no secondary indexes and writes cannot add or remove a primary key. The remaining batch gaps do not justify claiming a clean sweep: the single World owner remains on the critical path and the persistent row map still allocates on every overwrite.

## Reproduce

From the repository root with a current `build/alien`, `build/alien-run`, `go`, `python3`, `node` (resolved via `-p 'process.execPath'`), and `bun` on `PATH` (or overridden via `GO_BIN`, `PYTHON_BIN`, `NODE_BIN`, `BUN_BIN`). Omit the CPU lists or select allowed disjoint CPU sets if reproducing on another host. Use an executable tmpfs for the exact SQLite configuration below.

```sh
uptime
PATH="$PWD/build:$PATH" TMPDIR=/dev/shm RUNS=3 \
  SERVER_CPUS=16,53,125,143 CLIENT_CPUS=60,63,72,82,112,181,186,191 \
  ./bench/web/techempower/run_te_bench.aln /tmp/te-results.json
```

Omit the output argument to replace `results.json`. The runner builds the AlienWeb arm, `te_go.go`, and the local `te_loadgen.go`. This driver follows the [Wave-4 raw TCP driver](../loadgen.go) but adds the five endpoint paths and randomized response verification. A failed arm or sample aborts without replacing the output. [Wave-4 historical data](../README.md) in the SVG comes from the core and extended tables at `944d1f30`. The separate core-only JSON snapshot in `bench/web/results.json` uses different rates and was not mixed into those historical figures.

For a standalone strict-typed example with a writable MVCC counter, see [the starter API](../../../examples/web/starter_api.aln):

```sh
./build/alien --acr --strict-types -O2 --lib-dir lib \
  --file examples/web/starter_api.aln --out-elf /tmp/starter-api
/tmp/starter-api -- --self-test
/tmp/starter-api  # serves on port 8080; pass -- 0 for an ephemeral port
```
