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
| `/json` | **158,636** [50,499–187,929] | 110,630 [34,273–118,964] | 112,995 [98,554–141,738] | 87,725 [68,420–103,844] | 39,886 [21,085–52,923] |
| `/db` | **163,580** [94,873–180,380] | 110,624 [53,670–128,492] | 92,251 [85,539–149,244] | 73,353 [42,416–97,888] | 27,019 [17,327–54,526] |
| `/queries?queries=20` | **121,612** [91,546–138,916] | 61,220 [53,632–69,908] | 73,878 [29,229–85,686] | 58,505 [50,142–89,466] | 12,953 [6,769–23,825] |
| `/fortunes` | **114,225** [92,230–179,323] | 28,799 [16,774–37,134] | 52,567 [39,823–57,442] | 52,012 [43,659–68,049] | 22,810 [13,244–32,854] |
| `/updates?queries=20` | **77,173** [37,263–86,612] | 62,169 [42,451–83,225] | 65,671 [29,524–89,774] | 45,720 [37,397–57,202] | 3,661 [3,523–4,134] |

AlienWeb had the highest median on all five endpoints. Its median was **1.65×** the next stack (Bun) on batch reads and **1.18×** the next stack (Bun) on batch writes, **1.24×** Go. The `/updates` ranges of AlienWeb, Go and Bun overlap substantially, so that lead is not statistically established. The host was more heavily loaded than in the previous sweep, and most arms had lower medians on unchanged code paths (for example Go `/json` and Bun `/fortunes`). The AlienWeb `/json` and `/fortunes` paths did not change in this sweep, so do not read their lower medians as regressions or the other differences from historical medians as controlled speedups. These are whole-stack results: SQLite executes SQL and maintains a WAL even in this non-durable configuration.

### Method and hardware

- Alien compiler from branch base `9994a85b0`, with the library and benchmark changes described below. Run started 2026-12-07 00:14 UTC on a Linux 6.16.1 x86-64 KVM guest, AMD EPYC Genoa, with 192 visible vCPUs on one NUMA node and one thread per visible core. `uptime` load averages (1, 5, 15 min) were **245.93 / 232.39 / 225.11** at the start and **287.16 / 260.56 / 238.71** at the end. The pinned CPUs were not reserved.
- Four workers per server: ACR workers and acceptors, `GOMAXPROCS=4`, `SO_REUSEPORT` HTTP workers for Bun and Node, or asyncio processes sharing one listening socket for Python. One server runs at a time. Server CPUs were `16,53,125,143`; the Go driver was pinned separately to `60,63,72,82,112,181,186,191`. Every sample used 64 persistent `TCP_NODELAY` connections, with at most one request in flight per connection.
- All five arms reported `verify=ok endpoints=5 db_distinct_ids=64` **before any timing**. The verifier checks status, MIME, JSON structure and ranges, count limits, seeds, read-after-update values and 64 distinct `/db` IDs within 96 probes (sampling is with replacement). It compares the entire sorted Fortune HTML document and requires escaped script tags. Warmup and timed requests also check status, MIME and payload shape.
- Five rounds, rotating endpoint order, with fresh tables and a fresh server for every sample. The stack order varies by endpoint but repeats across rounds. The client warms each connection with 100 requests, waits at a barrier, then times 500 requests per connection (32,000 per sample). Throughput includes client validation; latency is through receipt of the complete response. Reported p50 and p99 are medians of per-run percentiles, not pooled histograms.

| Stack | HTTP/runtime | Database |
| --- | --- | --- |
| AlienWeb | `--acr --strict-types -O2`, 256 KiB nursery | Volatile AlienDB: one `exp.db.store` MVCC commit seeds both tables; immutable Fortune snapshot; World in `exp.db.dense` tables, one writer and four read replicas, no WAL |
| Go 1.27.3 | `net/http`, `encoding/json`, `html/template` | Shared dense table, `RWMutex` held across each batch |
| Bun 1.3.11 | `Bun.serve`, `JSON.stringify` | Shared dense table, versioned atomic reads and exclusive batch writes |
| Node.js 24.19.0 | `node:http`, `JSON.stringify` | Same table and application code as Bun |
| CPython 3.9.25 | asyncio streams, `json`, `html.escape` | SQLite 3.34.1 WAL on tmpfs, `synchronous=OFF`, one connection per worker |

### AlienWeb architecture and profile

The previous sweep served World from the persistent HAMT primary-key map of an `exp.db.store` snapshot, through one actor. Its profiles attributed 41% of sampled `/queries` cycles to map lookup and row unpacking, and 44% of `/updates` cycles to GC scanning, HAMT path copying and lookups, in addition to `rt_spin_lock` on that actor's mailbox.

- **Dense-key storage.** The new pure module [`exp.db.dense`](../../../lib/exp/db/dense.aln) stores a table with contiguous integer keys and fixed-width `i64` columns in one affine `!i64-vec`. A point read is a bounds check and a load through a borrowing macro. `dense-set-batch` checks every key before its first write, applies the pairs in order (the last write of a repeated key wins) and updates the vector in place, so a 20-row batch allocates no row objects or map nodes. `dense-from-snap` copies a committed `exp.db.store` table and rejects sparse, short or non-integer tables; `dense-export-rows` returns rows for committing back into MVCC. A dense table keeps no snapshot history: its owner serializes reads and writes, which is why this benchmark replicates it rather than sharing it. On one core, an isolated loop of one million 20-row read-and-update batches took 0.29 µs per batch.
- **One writer, four read replicas.** Each replica actor loads its own copy from the committed snapshot and serves `/db` and `/queries`; connection actors pick a replica from the low bits of the monotonic clock. Replicas are not bound to ACR workers. The writer owns the authoritative copy. For each update batch it reads every sampled row, commits the batch, enqueues the committed pairs at all four replicas, and only then answers the client. Mailboxes are FIFO, so any request sent after that response queues behind the batch at whichever replica receives it. A replica applies a batch, and answers all 20 reads of a `/queries` request, within one turn, so a batch read sees exactly one commit prefix. A read concurrent with an unanswered update may see it at one replica and not yet at another.
- **Writer on the native main thread.** A green actor yields after `ALIEN_ACR_BUDGET` reductions (default 2,000) and then waits behind runnable connection actors. With a spawned writer and four replicas, the server used only 124% of its four CPUs during `/updates` in one measurement, so the writer's queueing, not CPU, limited throughput. Raising the budget to 20,000 moved one three-sample median from 63k to 85k requests/s. Rather than change runtime settings, the benchmark runs the writer on the native main thread, which ACR never preempts; it shares the same four pinned CPUs. In three interleaved pairs of diagnostic samples before the sweep, it measured 91k to 119k requests/s against 72k to 87k for Go.
- **Not retained.** With the writer still a green actor, one read replica instead of four reached a five-sample `/queries` median of 77k requests/s against 119k for four in the same session. Grouping queued update requests per publish with `(:after 0)` receives was slower (a 38k median against 63k): `strace` showed about one `mmap`/`munmap` pair per two requests. Forwarding each batch along a replica chain, with the last replica answering, was slower than the broadcast in three of four interleaved pairs. These were single sessions of three to five samples on a loaded host.
- **Unchanged paths.** `/json` and `/fortunes` still go through the keep-alive request reuse added in commit `9994a85b0` and the immutable Fortune snapshot, and `exp.web.server` is otherwise unchanged in this dense-table pass. `/queries` and `/updates` still send one packed reply and emit JSON in one pre-sized `strbuf` on the connection actor. No response is cached and no durable storage path was disabled or changed.

## Reproduce

From the repository root with a current `build/alien`, `build/alien-run`, `go`, `python3`, `node` (resolved via `-p 'process.execPath'`), and `bun` on `PATH` (or overridden via `GO_BIN`, `PYTHON_BIN`, `NODE_BIN`, `BUN_BIN`). Omit the CPU lists or select allowed disjoint CPU sets if reproducing on another host. Use an executable tmpfs for the exact SQLite configuration below.

```sh
uptime
PATH="$PWD/build:$PATH" TMPDIR=/dev/shm RUNS=5 PYTHON_BIN=/usr/bin/python3 \
  SERVER_CPUS=16,53,125,143 CLIENT_CPUS=60,63,72,82,112,181,186,191 \
  ./bench/web/techempower/run_te_bench.aln /tmp/te-results.json

# Regenerate and verify the mobile-friendly SVG chart directly from results.json (zero hand-typed numbers):
PATH="$PWD/build:$PATH" ./bench/web/techempower/render_svg.aln
PATH="$PWD/build:$PATH" ./bench/web/techempower/render_svg.aln --check
```

Omit the output argument to replace `results.json`. The runner builds the AlienWeb arm, `te_go.go`, and the local `te_loadgen.go`. This driver follows the [Wave-4 raw TCP driver](../loadgen.go) but adds the five endpoint paths and randomized response verification. A failed arm or sample aborts without replacing the output. `docs/assets/alienweb-benchmarks.svg` is auto-generated directly from `results.json` via [`render_svg.aln`](render_svg.aln).

For a standalone strict-typed example with a writable MVCC counter, see [the starter API](../../../examples/web/starter_api.aln):

```sh
./build/alien --acr --strict-types -O2 --lib-dir lib \
  --file examples/web/starter_api.aln --out-elf /tmp/starter-api
/tmp/starter-api -- --self-test
/tmp/starter-api  # serves on port 8080; pass -- 0 for an ephemeral port
```
