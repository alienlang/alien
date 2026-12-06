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

Median **requests/s** [min–max], rounded to the nearest request. Bold marks the fastest median, not statistical significance. [Raw samples and latency percentiles](results.json) include all 125 measurements.

| Endpoint | AlienWeb + AlienDB | Go | Bun | Node.js | Python + SQLite |
| --- | ---: | ---: | ---: | ---: | ---: |
| `/json` | **180,835** [140,135–316,958] | 124,539 [113,159–159,805] | 117,949 [105,334–217,734] | 94,276 [75,319–100,634] | 22,646 [11,264–48,308] |
| `/db` | **147,085** [84,099–177,097] | 137,928 [100,816–147,558] | 141,476 [63,073–189,396] | 80,850 [60,017–101,880] | 27,236 [17,785–40,209] |
| `/queries?queries=20` | 44,194 [39,596–63,953] | **82,584** [71,703–112,946] | 78,405 [45,559–84,441] | 49,417 [43,759–80,165] | 14,193 [4,128–21,271] |
| `/fortunes` | **155,120** [78,120–172,237] | 34,111 [26,944–40,418] | 82,776 [36,740–91,439] | 62,733 [36,986–73,126] | 23,336 [17,061–28,910] |
| `/updates?queries=20` | 12,102 [9,322–15,949] | **83,873** [64,276–99,179] | 66,345 [61,321–96,925] | 57,953 [29,255–69,881] | 4,253 [3,696–4,580] |

AlienWeb led three of five endpoints by median; Go led batch reads by **1.87×** and batch writes by **6.93×**. The sweep did not reach the batch throughput targets. The point-read ranges overlap substantially, and the shared host and nursery setting differ from the prior sweep, so differences from historical medians are not controlled speedups. These are whole-stack results: a locked dense table is not an MVCC index, and SQLite executes SQL and maintains a WAL even in this non-durable configuration.

### Method and hardware

- Alien compiler from branch base `a2861f2b4d`, which contains `b2c074028`, with the library changes described below. Run started 2026-12-06 23:29 UTC on a Linux 6.16.1 x86-64 KVM guest, AMD EPYC Genoa, with 192 visible vCPUs on one NUMA node and one thread per visible core. `uptime` load averages (1, 5, 15 min) were **230.05 / 246.81 / 240.72** at the start and **175.22 / 213.08 / 229.01** at the end. The pinned CPUs were not reserved.
- Four workers per server: ACR workers and acceptors, `GOMAXPROCS=4`, `SO_REUSEPORT` HTTP workers for Bun and Node, or asyncio processes sharing one listening socket for Python. One server runs at a time. Server CPUs were `16,53,125,143`; the Go driver was pinned separately to `60,63,72,82,112,181,186,191`. Every sample used 64 persistent `TCP_NODELAY` connections, with at most one request in flight per connection.
- All five arms reported `verify=ok endpoints=5 db_distinct_ids=64` **before any timing**. The verifier checks status, MIME, JSON structure and ranges, count limits, seeds, read-after-update values and 64 distinct `/db` IDs within 96 probes (sampling is with replacement). It compares the entire sorted Fortune HTML document and requires escaped script tags. Warmup and timed requests also check status, MIME and payload shape.
- Five rounds, rotating endpoint order, with fresh tables and a fresh server for every sample. The stack order varies by endpoint but repeats across rounds. The client warms each connection with 100 requests, waits at a barrier, then times 500 requests per connection (32,000 per sample). Throughput includes client validation; latency is through receipt of the complete response. Reported p50 and p99 are medians of per-run percentiles, not pooled histograms.

| Stack | HTTP/runtime | Database |
| --- | --- | --- |
| AlienWeb | `--acr --strict-types -O2`, 256 KiB nursery | Volatile AlienDB MVCC; one World snapshot owner, immutable Fortune snapshot, no WAL |
| Go 1.27.3 | `net/http`, `encoding/json`, `html/template` | Shared dense table, `RWMutex` held across each batch |
| Bun 1.3.11 | `Bun.serve`, `JSON.stringify` | Shared dense table, versioned atomic reads and exclusive batch writes |
| Node.js 24.19.0 | `node:http`, `JSON.stringify` | Same table and application code as Bun |
| CPython 3.9.25 | asyncio streams, `json`, `html.escape` | SQLite 3.34.1 WAL on tmpfs, `synchronous=OFF`, one connection per worker |

### AlienWeb profile and tuning

Baseline CPU profiles used a separate `-g` build, `perf record -e cycles:u -F 999`, the 64-client driver and a 64 KiB nursery. `/db` spent 27% of sampled cycles in `rt_spin_lock`. `/queries` spent 40% in primary-key lookup and row unpacking (`rt_b_map_get_raw` and `world-value`), plus 13% in `rt_spin_lock`. `/updates` spent 16% in minor/major GC scanning, 9% in map lookups and 9% in HAMT node replacement/insertion helpers, in addition to 13% in `rt_spin_lock`. Inverse throughput is not request latency at 64 concurrent clients.

- AlienWeb already inherits ACR's round-robin reactor homing from `b2c074028`. Its HTTP/1.1 server now reuses the immutable request on exact repeats of a validated, small, unframed GET or HEAD. A hit avoids reparsing and request-object allocation; handlers, timestamps, response framing and connection limits still run normally.
- `/queries` reuses the committed snapshot's primary-key map for the entire batch, then sends one packed result and emits JSON in one pre-sized `strbuf` on the connection actor. It does not replicate World or return a precomputed response. The old benchmark already made one mailbox round trip for the batch.
- `/updates` now uses `db-txn-overwrite-batch` instead of constructing transaction internals in the benchmark. It shares the unchanged primary-key order tree, validates every replacement, stages a single unindexed table root and records chronological commit operations. The store maintains secondary indexes on indexed tables. Each write still path-copies its HAMT nodes, and the single World actor still serializes batches. The old benchmark already committed once and did not sync a WAL. No durable storage path was disabled or changed. Scratch arena staging was slower and was not retained.

In a separate paired profile with both builds at 256 KiB, `/queries` ran at 48.8k then 52.4k requests/s, and `/updates` ran at 9.0k then 10.1k. These are single diagnostic samples, not estimates of speedup. In the final build, lookup and row unpacking still accounted for 41% of sampled `/queries` cycles. For `/updates`, minor/major GC scanning accounted for 18%, HAMT insertion and replacement helpers for 17%, and spin locking for 10%. The single owner and per-row path copying remain the limits of this approach.

## Reproduce

From the repository root with a current `build/alien`, `build/alien-run`, `go`, `python3`, `node` (resolved via `-p 'process.execPath'`), and `bun` on `PATH` (or overridden via `GO_BIN`, `PYTHON_BIN`, `NODE_BIN`, `BUN_BIN`). Omit the CPU lists or select allowed disjoint CPU sets if reproducing on another host. Use an executable tmpfs for the exact SQLite configuration below.

```sh
uptime
PATH="$PWD/build:$PATH" TMPDIR=/dev/shm RUNS=5 PYTHON_BIN=/usr/bin/python3 \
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
