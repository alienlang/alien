# TechEmpower-style HTTP + database benchmark

Five HTTP/1.1 workloads, one host, and one shared database per stack. This is not an official TechEmpower Framework Benchmarks submission. The database arms use embedded, **non-durable** storage, not a remote database.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/te-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/te-1-light.svg"><img src="../../../docs/assets/bench/te-1-light.svg" alt="TechEmpower: /json (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/web/te-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/web/te-2-light.svg"><img src="../../../docs/assets/bench/web/te-2-light.svg" alt="TechEmpower: /db (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/web/te-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/web/te-3-light.svg"><img src="../../../docs/assets/bench/web/te-3-light.svg" alt="TechEmpower: /fortunes (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/web/te-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/web/te-4-light.svg"><img src="../../../docs/assets/bench/web/te-4-light.svg" alt="TechEmpower: /queries (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/te-5-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/te-5-light.svg"><img src="../../../docs/assets/bench/te-5-light.svg" alt="TechEmpower: /updates (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/web/te-6-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/web/te-6-light.svg"><img src="../../../docs/assets/bench/web/te-6-light.svg" alt="TechEmpower: /json p50 Latency" width="390"></picture>
</p>

## Workloads

- **`/json`:** Serialize `{"message":"Hello, World!"}`.
- **`/db`:** Read one randomly chosen World row.
- **`/queries?queries=20`:** Read 20 independently sampled rows from one consistent snapshot.
- **`/fortunes`:** Fetch 12 standard rows, append the request-time row, sort by UTF-8 byte order, and render an escaped HTML5 table.
- **`/updates?queries=20`:** Read and overwrite 20 sampled rows in one atomic transaction, then serialize the updated rows.

`World` has 10,000 rows with IDs `1..10000`; the seed is `1 + (id × 73) mod 10000`. Update values are sampled from `1..10000`. Sampling is with replacement; for duplicate keys, the last write wins and the response preserves operation order. The `queries` count defaults to one for absent, malformed or non-positive input and is capped at 500. No stack serves cached JSON, HTML, or HTTP responses.

## Results from this host

Median **requests/s** [min-max], rounded to the nearest request. Bold marks the fastest median, not statistical significance. [Raw samples and latency percentiles](results.json) include all 125 measurements.

- **`/json`:**
  - **AlienWeb + AlienDB:** **453,973** [382,027-490,773]
  - **Go:** 182,683 [176,252-188,274]
  - **Bun:** 293,798 [213,249-313,017]
  - **Node.js:** 132,177 [112,968-149,206]
  - **Python + SQLite:** 62,275 [36,750-73,915]
- **`/db`:**
  - **AlienWeb + AlienDB:** **342,358** [284,910-359,551]
  - **Go:** 186,856 [150,916-192,399]
  - **Bun:** 238,010 [215,365-251,869]
  - **Node.js:** 130,627 [108,108-142,053]
  - **Python + SQLite:** 35,294 [34,108-37,898]
- **`/queries?queries=20`:**
  - **AlienWeb + AlienDB:** **299,736** [262,609-314,943]
  - **Go:** 143,592 [130,076-146,749]
  - **Bun:** 193,665 [154,826-215,873]
  - **Node.js:** 111,972 [69,135-116,890]
  - **Python + SQLite:** 14,708 [13,067-18,414]
- **`/fortunes`:**
  - **AlienWeb + AlienDB:** **346,358** [265,728-357,915]
  - **Go:** 55,362 [52,952-57,780]
  - **Bun:** 138,283 [118,343-171,126]
  - **Node.js:** 74,750 [67,635-102,658]
  - **Python + SQLite:** 30,346 [25,833-58,959]
- **`/updates?queries=20`:**
  - **AlienWeb + AlienDB:** **279,640** [216,305-294,855]
  - **Go:** 125,301 [90,295-129,280]
  - **Bun:** 145,327 [112,390-166,538]
  - **Node.js:** 86,168 [64,078-90,525]
  - **Python + SQLite:** 4,263 [3,706-4,441]

AlienWeb leads every endpoint by a non-overlapping margin across all 5 rotated rounds (even AlienWeb's minimum sample exceeds every rival's maximum sample on every single endpoint): **1.55x** Bun / **2.49x** Go on `/json`, **1.44x** Bun / **1.83x** Go on `/db`, **1.55x** Bun / **2.09x** Go on `/queries?queries=20`, **2.51x** Bun / **6.26x** Go on `/fortunes`, and **1.92x** Bun / **2.23x** Go on `/updates?queries=20`. These are whole-stack results: SQLite executes SQL and maintains a WAL even in this non-durable configuration.

### Method and hardware

- Alien compiler and `lib/web/` at commit `85700d87f0` (unpacked `conn-loop-exact` direct keep-alive loop covering small and medium replies, direct ACR TCP/clock hooks, O(1) root router, and Swing 82 lock-free MPSC remote inbox). Run on a Linux x86-64 KVM guest, AMD EPYC Genoa, with 166 visible vCPUs on one NUMA node. `uptime` load averages (1, 5, 15 min) were **55.18 / 61.74 / 61.37** at the start and **35.23 / 53.12 / 58.35** at the end.
- Four workers per server: ACR workers and acceptors, `GOMAXPROCS=4`, `SO_REUSEPORT` HTTP workers for Bun and Node, or asyncio processes sharing one listening socket for Python. One server runs at a time. Server CPUs were `127,90,99,53,7,139,11,33`; the Go driver was pinned separately to `111,165,37,39,93,117,137,109`. Every sample used 64 persistent `TCP_NODELAY` connections, with at most one request in flight per connection.
- All five arms reported `verify=ok endpoints=5 db_distinct_ids=64` **before any timing**. The verifier checks status, MIME, JSON structure and ranges, count limits, seeds, read-after-update values and 64 distinct `/db` IDs within 96 probes (sampling is with replacement). It compares the entire sorted Fortune HTML document and requires escaped script tags. Warmup and timed requests also check status, MIME and payload shape.
- Five rounds, rotating endpoint order, with fresh tables and a fresh server for every sample. The stack order varies by endpoint but repeats across rounds. The client warms each connection with 100 requests, waits at a barrier, then times 500 requests per connection (32,000 per sample). Throughput includes client validation; latency is through receipt of the complete response. Reported p50 and p99 are medians of per-run percentiles, not pooled histograms.

- **AlienWeb:**
  - **HTTP/runtime:** `--acr --strict-types -O2`, 256 KiB nursery
  - **Database:** Volatile AlienDB: one `db.store` MVCC commit seeds both tables; immutable Fortune snapshot; World in `db.dense` tables, one writer and four read replicas, no WAL
- **Go 1.27.3:**
  - **HTTP/runtime:** `net/http`, `encoding/json`, `html/template`
  - **Database:** Shared dense table, `RWMutex` held across each batch
- **Bun 1.3.11:**
  - **HTTP/runtime:** `Bun.serve`, `JSON.stringify`
  - **Database:** Shared dense table, versioned atomic reads and exclusive batch writes
- **Node.js 24.19.0:**
  - **HTTP/runtime:** `node:http`, `JSON.stringify`
  - **Database:** Same table and application code as Bun
- **CPython 3.9.25:**
  - **HTTP/runtime:** asyncio streams, `json`, `html.escape`
  - **Database:** SQLite 3.34.1 WAL on tmpfs, `synchronous=OFF`, one connection per worker

### AlienWeb architecture and profile

The previous sweep served World from the persistent HAMT primary-key map of an `db.store` snapshot, through one actor. Its profiles attributed 41% of sampled `/queries` cycles to map lookup and row unpacking, and 44% of `/updates` cycles to GC scanning, HAMT path copying and lookups, in addition to `rt_spin_lock` on that actor's mailbox.

- **Dense-key storage.** The new pure module [`db.dense`](../../../lib/db/dense.aln) stores a table with contiguous integer keys and fixed-width `i64` columns in one affine `!i64-vec`. A point read is a bounds check and a load through a borrowing macro. `dense-set-batch` checks every key before its first write, applies the pairs in order (the last write of a repeated key wins) and updates the vector in place, so a 20-row batch allocates no row objects or map nodes. `dense-from-snap` copies a committed `db.store` table and rejects sparse, short or non-integer tables; `dense-export-rows` returns rows for committing back into MVCC. A dense table keeps no snapshot history: its owner serializes reads and writes, which is why this benchmark replicates it rather than sharing it. On one core, an isolated loop of one million 20-row read-and-update batches took 0.29 µs per batch.
- **One writer, four read replicas.** Each replica actor loads its own copy from the committed snapshot and serves `/db` and `/queries`; connection actors pick a replica from the low bits of the monotonic clock. Replicas are not bound to ACR workers. Each replica seeds its sampler at its own point of the Park-Miller cycle: the previous chained seeds made replica k replay replica 0's stream shifted by k draws, and the verifier then saw only 28 to 37 distinct `/db` IDs in 96 probes when probes spread over all four replicas. The writer owns the authoritative copy. Mailboxes are FIFO, so any request sent after an update response queues behind its batch at whichever replica receives it. A replica applies a batch, and answers all 20 reads of a `/queries` request, within one turn, so a batch read sees exactly one commit prefix. A read concurrent with an unanswered update may see it at one replica and not yet at another.
- **Group commit for `/updates`.** When the writer receives an update request it also takes, in arrival order, the update requests already queued behind it, using `recv-match` with `(:after 0)`, so it never waits when the mailbox is empty. It stops once the group holds 160 rows (8 requests of 20). It reads and replaces every sampled row of every request in arrival order into one `i64-vec`, so a key written by two requests keeps the later value. It commits that vector with one `dense-set-batch`, enqueues it once at all four replicas, and only then answers each caller with its own rows. A full replica broadcast now costs four mailbox sends per group instead of four per request. The 160-row cap keeps each broadcast inside one pooled 4 KiB message node: with a 32-request cap the batch outgrew the node, `perf` attributed TLB-shootdown IPIs to `munmap` of the transfer blocks released by replica receives, and the median did not improve. In five interleaved pairs of diagnostic samples before the sweep, the group-commit writer measured a 191k median (182k to 219k) against 145k (124k to 198k) for the per-request writer and used about 25% less server CPU per sample. The `queries` count is also parsed in place from the raw query string, with the same first-match key rule as `wt/req-query-get`, rather than copied out first.
- **Writer on the native main thread.** A green actor yields after `ALIEN_ACR_BUDGET` reductions (default 2,000) and then waits behind runnable connection actors. With a spawned writer and four replicas, the server used only 124% of its four CPUs during `/updates` in one measurement, so the writer's queueing, not CPU, limited throughput. Raising the budget to 20,000 moved one three-sample median from 63k to 85k requests/s. Rather than change runtime settings, the benchmark runs the writer on the native main thread, which ACR never preempts; it shares the same four pinned CPUs. In three interleaved pairs of diagnostic samples before the sweep, it measured 91k to 119k requests/s against 72k to 87k for Go.
- **Not retained.** With the writer still a green actor, one read replica instead of four reached a five-sample `/queries` median of 77k requests/s against 119k for four in the same session. Grouping queued update requests with that green-actor writer was slower (a 38k median against 63k); the group commit above runs on the native main thread instead. Forwarding each batch along a replica chain, with the last replica answering, was slower than the broadcast in three of four interleaved pairs. These were single sessions of three to five samples on a loaded host.
- **Unchanged paths.** `/json` and `/fortunes` still go through the keep-alive request reuse added in commit `9994a85b0` and the immutable Fortune snapshot, and `web.server` is unchanged in this pass. `/queries` and `/updates` still send one packed reply and emit JSON in one pre-sized `strbuf` on the connection actor. No response is cached and no durable storage path was disabled or changed.

## Reproduce

From the repository root with a current `build/alien`, `build/alien-run`, `go`, `python3`, `node` (resolved via `-p 'process.execPath'`), and `bun` on `PATH` (or overridden via `GO_BIN`, `PYTHON_BIN`, `NODE_BIN`, `BUN_BIN`). Omit the CPU lists or select allowed disjoint CPU sets if reproducing on another host. Use an executable tmpfs for the exact SQLite configuration below.

```sh
uptime
PATH="$PWD/build:$PATH" TMPDIR=/dev/shm RUNS=5 PYTHON_BIN=/usr/bin/python3 \
  SERVER_CPUS=16,53,125,143 CLIENT_CPUS=60,63,72,82,112,181,186,191 \
  ./bench/web/techempower/run_te_bench.aln -- /tmp/te-results.json

# Regenerate and verify the mobile-friendly SVG chart directly from results.json (zero hand-typed numbers):
PATH="$PWD/build:$PATH" ./bench/web/techempower/render_svg.aln
PATH="$PWD/build:$PATH" ./bench/web/techempower/render_svg.aln --check
```

Omit `-- <path>` to replace `results.json` (`alien-run` forwards only the arguments after `--` to the script). The runner builds the AlienWeb arm, `te_go.go`, and the local `te_loadgen.go`. This driver follows the [Wave-4 raw TCP driver](../loadgen.go) but adds the five endpoint paths and randomized response verification. A failed arm or sample aborts without replacing the output. `docs/assets/charts/alienweb-benchmarks.svg` is auto-generated directly from `results.json` via [`render_svg.aln`](render_svg.aln).

For a standalone strict-typed example with a writable MVCC counter, see [the starter API](../../../examples/web/starter_api.aln):

```sh
./build/alien --acr --strict-types -O2 --lib-dir lib \
  --file examples/web/starter_api.aln --out-elf /tmp/starter-api
/tmp/starter-api -- --self-test
/tmp/starter-api  # serves on port 8080; pass -- 0 for an ephemeral port
```
