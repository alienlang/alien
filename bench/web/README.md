# AlienWeb Benchmark Suite (`bench/web/`)

Reproducible head-to-head server benchmarks comparing **AlienWeb (`exp.web`, pure `.aln` on ACR, `--acr --strict-types -O2`)** against hand-written C and Rust baselines and the most popular web stacks in Go, Bun, Node.js, Python and Ruby on matched workloads. Every arm uses `W=4` workers (`ALIEN_ACR_WORKERS=4`, `GOMAXPROCS=4`, 4 cluster, Gunicorn, Uvicorn or Puma workers, 4 C or Rust threads). Response checksums are verified on every run, and a run whose checksum differs from the others fails the suite.

The Core, 14-stack, and prior quiet-host Extended tables below come from verified runs on commit `944d1f30` (Wave 4) on a Linux x86-64, AMD EPYC Genoa 192-vCPU shared host, except the two Ruby stack rows (commit `57b7f135`, see below); the pinned `RUNS=5` Extended Protocol & Core Sweep section and [`results_protocols.json`](results_protocols.json) come from the `feat/web-ext-perf-sweep` optimization branch based on `85f89a34f`. The core suite reports the median of 5 runs; the 14-stack suite and the prior extended suite report the median of 3 runs. The suites are separate runs under different host load, so the shared arms differ by run-to-run noise (for example AlienWeb W1 is 475k req/s in the core run and 571k req/s in the stacks run).

See also:
- **Protocol & Core Sweep Chart (`RUNS=5` pinned)**: [`docs/assets/alienweb-protocols.svg`](../../docs/assets/alienweb-protocols.svg) (auto-generated from [`results_protocols.json`](results_protocols.json) via [`render_svg.aln`](render_svg.aln)).
- **TechEmpower-style 5-endpoint HTTP + AlienDB suite**: [`bench/web/techempower/README.md`](techempower/README.md) (`/json`, `/db`, `/queries?queries=20`, `/fortunes`, `/updates?queries=20`), visualized in [`docs/assets/alienweb-benchmarks.svg`](../../docs/assets/alienweb-benchmarks.svg), with the companion strict-typed starter service [`examples/web/starter_api.aln`](../../examples/web/starter_api.aln).
- **Consolidated AlienWeb test gate**: `make test-web` or `build/alien-runner web` ([`tests/web/run_web_tests.aln`](../../tests/web/run_web_tests.aln): 25 fast / 28 `--full` suites).

<p align="center">
  <img src="../../docs/assets/alienweb-protocols.svg" alt="AlienWeb Extended Protocol and Core HTTP/1.1 Benchmark Results (640px mobile-friendly)" width="640">
</p>

## Workloads

### Core suite (`run_web_bench.sh`) and 14-stack suite (`run_stacks_bench.sh`)

All four HTTP and RPC workloads share the raw-TCP `TCP_NODELAY` keep-alive load generator [`loadgen.go`](loadgen.go).

- **W1 (Dynamic Routed JSON REST API, HTTP/1.1)**: `GET /users/:id/posts/:slug?fmt=short` (`64` clients x `500` varying requests = `32,000` requests) with security headers (`x-content-type-options: nosniff`, `x-frame-options: DENY`) and dynamic JSON output. No static wire caching.
- **W3 (Typed Binary RPC, `ALNR` v1)**: `32` persistent TCP clients x `1,000` unary RPCs = `32,000` RPCs encoding 61-bit `i64` inputs and returning `x * 3 + 7` over the exact 16-byte little-endian `ALNR` v1 frame format.
- **W4 (Auto-Escaped SSR HTML, 100-Row Table)**: `GET /table/:page` (`32` clients x `100` pages = `3,200` pages, `320,000` escaped rows) rendering adversarial text (`User <id> & "quote" 'x'`) and URL validation (blocking `java\tscript:alert(1)` as `#blocked-url`). AlienWeb is measured with the default 16 KiB ACR nursery and, in the core suite, with `ALIEN_ACR_NURSERY_KB=64` (`N64`).
- **W8a (Full-Stack HTTP + 10k In-Memory KV)**: `GET /kv/:id` (`64` clients x `500` requests = `32,000` requests) serving live key lookups from a 10,000-entry in-memory store. This is not a durable database measurement (see W6).

### Extended suite (`run_extended_bench.sh`, `bench_w2b_h3.aln`)

Each sample starts fresh loopback servers and a matched client; Alien and Go arms alternate order between runs.

- **W2 (TLS 1.3 + HTTP/2 Dynamic JSON)**: `2,048` requests to the typed route `GET /api/items/:id<i64>` over `16` concurrent streams on one certificate-pinned TLS 1.3 connection negotiated with ALPN `h2` ([`bench_w2_tls_h2.aln`](bench_w2_tls_h2.aln) on `exp.web.tls_split` vs. [`bench_w2_tls_h2.go`](bench_w2_tls_h2.go)).
- **W2b (HTTP/3 + QUIC Dynamic JSON)**: the same W2 workload (32 warmup calls, then 16 lanes x 128 calls multiplexed on one QUIC connection, every response verified) served by [`exp.web.h3_server`](../../lib/exp/web/h3_server.aln) ([`bench_w2b_h3.aln`](bench_w2b_h3.aln)). No `quic-go` is vendored, so there is no Go arm: the client is the pure-Alien `acr_h3` client in its own process, and the server runs in a child process so the reported peak RSS is the server's alone.
- **W5 (Live CDC Patch Fan-Out, true 1:1 subscribers)**: `64` commit-atomic transactions fanned out to `1,000` and `5,000` real subscriber actors (Go: goroutines), each making its own `cdc-subscribe` call and sending its own acks (`64,000` and `320,000` verified patch deliveries). Each delivery is a real `live-patch-encode-json` patch checked by the subscriber against an independently built expected string and monotonic transaction order. Both arms partition subscribers identically and evenly over `max(ceil(n / 1024), min(n, W))` brokers (`W` = `ALIEN_ACR_WORKERS` or `GOMAXPROCS`, at most 1,024 per broker, the `exp.web.live_acr` `CdcBroker` cap and Go's `shardCap`) ([`bench_w5_live.aln`](bench_w5_live.aln) vs. [`bench_w5_live.go`](bench_w5_live.go)).
- **W6 (Full-Stack AlienWeb + AlienDB MVCC)**: `4,096` HTTP/1.1 requests (16 lanes x 64 rounds x 4 operations) mixing point reads, bounded 8-row range reads and writes against a 10,000-row transactional AlienDB table ([`lib/exp/db/store.aln`](../../lib/exp/db/store.aln)) with `exp.web.data` `LeaseAuthority` fenced snapshot reads ([`bench_w6_db.aln`](bench_w6_db.aln)). Go uses a sorted, immutable two-level table behind a single operation lane ([`bench_w6_db.go`](bench_w6_db.go)).
- **W7 (`wasm32-web` Browser RPC)**: live end-to-end triple RPCs (`3,200` requests per run, 16 concurrent calls over matched 16-slot HTTP/1.1 keep-alive pools, one server request worker per arm). The Alien arm encodes and decodes 61-bit BigInts with the pure-Alien `wasm32-web` client ([`lib/exp/web/wasm_rpc.aln`](../../lib/exp/web/wasm_rpc.aln) plus `createHttpKeepAlivePool` in [`wasm_bridge.mjs`](../../lib/exp/web/wasm_bridge.mjs)) against the native ACR server [`tests/web/wasm_rpc_srv.aln`](../../tests/web/wasm_rpc_srv.aln); the baseline sends JSON decimal strings to a local Node HTTP server ([`bench_w7_wasm.mjs`](bench_w7_wasm.mjs)). Every answer is checked exactly against `input * 3`.

## Core Results (median of 5 runs, `W=4`)

Measured with `RUNS=5 ./bench/web/run_web_bench.sh` on commit `944d1f30` (host load about 55). AlienWeb and C cells show throughput, then `p50` / `p99` latency in microseconds and peak resident memory (`VmHWM`).

| Workload | AlienWeb (`--acr -O2`) | C (`gcc -O3` `epoll`) | Go `1.27` (`net/http`) | Node.js `v24` (`cluster` x 4) |
| --- | ---: | ---: | ---: | ---: |
| **W1: Dynamic JSON API** (req/s) | **474,594** (`99.5` / `333.5`, `4.86 MB`) | 562,457 (`78.8` / `305.6`, `2.74 MB`) | 215,173 | 129,528 |
| **W3: Binary RPC `ALNR` v1** (RPC/s) | **574,845** (`45.0` / `121.5`, `3.44 MB`) | 552,367 (`44.3` / `122.5`) | 489,425 | 253,270 |
| **W4: SSR HTML, default 16 KiB nursery** (pages/s) | 86,447 (`257.0` / **`536.5`**, `3.75 MB`) | 89,961 (`p99` `791.3`) | 6,127 | 15,047 |
| **W4: SSR HTML, `N64` (64 KiB nursery)** (pages/s) | **110,372** (`230.1` / **`424.9`**, `5.26 MB`) | 89,961 | 6,127 | 15,047 |
| **W8a: HTTP + 10k In-Memory KV** (req/s) | **498,802** (`101.5` / `299.4`, `6.31 MB`) | 562,751 | 223,040 | 126,503 |

### Speedup ratios (AlienWeb throughput / baseline throughput)

| Workload | vs. C `-O3` | vs. Go 1.27 | vs. Node.js v24 |
| --- | ---: | ---: | ---: |
| W1 | 0.84x | **2.21x** | **3.66x** |
| W3 | **1.04x** | **1.17x** | **2.27x** |
| W4 (default) | 0.96x (32% lower `p99`) | **14.11x** | **5.75x** |
| W4 (`N64`) | **1.23x** | **18.01x** | **7.34x** |
| W8a | 0.89x | **2.24x** | **3.94x** |

### Checksums (identical in every run)

| Workload | Checksum | Arms |
| --- | --- | --- |
| W1 | `9d384daea609491a` | All arms |
| W3 | `5b902f80` | All arms |
| W4 | `7eb03ff397c1fd40` | AlienWeb (default and `N64`), C, Node.js |
| W4 (Go) | `3f4ec3b52cc7f440` | Go `html/template` spells quotes as `&#34;` / `&#39;` instead of `&quot;` / `&#x27;`; checked for run-to-run determinism |
| W8a | `23199743cb0209d8` | All arms |

### Wave-4 hot-path work (W3 and W4)

- **W3 beats C `-O3`** (+4.1% throughput, lower `p99`). An inline 16-byte word codec, a 1-entry unary method cache and a 5-register fast path cut AlienWeb user-space instructions by 22.8% (751.8M to 580.5M per 128k RPCs); its kernel instruction count (1,310M) is also below C's (1,411M).
- **W4 7-byte SWAR HTML escaper** (`bytes-u56-at` plus `strbuf-push-u56!` in [`html.aln`](../../lib/exp/web/html.aln)) scans and copies 7 clean bytes per step. In a paired 9-round interleaved A/B on the same host, AlienWeb with the **default 16 KiB nursery** served **114,580 pages/s**, beating C `-O3` (81,440, **1.41x**) and Rust `-O3` (111,647, **1.03x**); `N64` reached 126,464. User instructions per page fell from 418k to 375k (-10%) and user cycles per page from 97k to 67k-73k (-25% to -31%). The A/B is a separate measurement from the official median above, which ran on a loaded host.

**Highlights**:
- Beats **Go 1.27** on every core workload (**2.21x** W1, **1.17x** W3, **14.11x** / **18.01x** W4, **2.24x** W8a) and **Node.js v24** on every core workload (**3.66x** W1, **2.27x** W3, **5.75x** / **7.34x** W4, **3.94x** W8a).
- Beats hand-written **C `-O3`** on **W3** (1.04x) and on **W4 with a 64 KiB nursery** (1.23x); default-nursery W4 reaches 96% of C with a 32% lower `p99` (536.5 vs. 791.3 us). W1 and W8a reach 84% and 89% of C. C keeps the lowest memory and `p50` latency on W1.
- AlienWeb does more per request than [`bench_web_c.c`](bench_web_c.c), which is a minimal hard-coded-route harness: RFC 9112 anti-smuggling validation, per-request monotonic timestamps, compiled radix routing, unforgeable `SafeHtml` active-MIME sink checks, and isolated green actors.

## Popular Web Stacks (14 stacks, median of 3 runs, `W=4`)

`./bench/web/run_stacks_bench.sh` runs AlienWeb against 13 other stacks with the same load generator, the same request budgets and the same checksum checks.

### Stacks and versions

| Arm | Version and configuration (`W=4`) |
| --- | --- |
| AlienWeb-O2 | `build/alien --acr --strict-types -O2`, `ALIEN_ACR_WORKERS=4` |
| C `-O3` | GCC 11.5.0, `-O3 -pthread`, 4-thread `SO_REUSEPORT` `epoll` ([`bench_web_c.c`](bench_web_c.c)) |
| Rust `-O3` | rustc 1.99.1, `-C opt-level=3 -C target-cpu=native`, zero-crate 4-thread `SO_REUSEPORT` `epoll` ([`bench_web_rust.rs`](bench_web_rust.rs)) |
| Bun 1.3.11 | `Bun.serve` (HTTP) and `Bun.listen` (W3), 4 `reusePort` workers ([`bench_web_bun.mjs`](bench_web_bun.mjs)) |
| Go 1.27 | Go 1.27.3, `GOMAXPROCS=4`, `net/http` + `html/template` ([`bench_web_go.go`](bench_web_go.go)) |
| Node.js v24 raw | Node.js v24.19.0, `node:http`, `node:cluster` x 4 ([`bench_web_node.mjs`](bench_web_node.mjs)) |
| Fastify 5 | Fastify 5.12.8 on Node.js v24.19.0, `node:cluster` x 4, `logger: false` ([`bench_web_node_frameworks.mjs`](bench_web_node_frameworks.mjs)) |
| Express 5 | Express 5.3.0 on Node.js v24.19.0, `node:cluster` x 4, `etag` and `x-powered-by` off |
| Python aiohttp | Python 3.9.25, aiohttp 3.13.5 + uvloop, Jinja2, 4 `SO_REUSEPORT` workers ([`bench_web_python.py`](bench_web_python.py)) |
| Python FastAPI + Uvicorn | FastAPI 0.128.8, Uvicorn 0.39.0 (`--workers 4 --loop uvloop --http httptools --no-access-log`), Jinja2 |
| Python Flask + Gunicorn | Flask 3.1.3, Gunicorn 23.0.0 (`-w 4 --worker-class gthread --threads 1`), Jinja2 |
| Python Django + Gunicorn | Django 4.2.30 (`DEBUG=False`, empty `MIDDLEWARE`), Gunicorn 23.0.0 (`-w 4 --worker-class gthread --threads 1`), Django templates |
| Ruby Puma + Rack | Ruby 3.4.2 `+YJIT`, Puma 8.1.4 (`-w 4 -t 8:24`, `preload_app!`), `CGI.escapeHTML` ([`bench_web_ruby.rb`](bench_web_ruby.rb)) |
| Ruby Puma + Sinatra | Sinatra 4.2.2 (`production`, logging and protection off) on the same Puma setup |

### Throughput (higher is better)

Measured with `RUNS=3 ./bench/web/run_stacks_bench.sh` on commit `944d1f30` (host load about 64). Each cell is the median throughput. The Ruby gems were absent on that sweep, so the two Ruby rows (marked `*`) come from the previous matched `W=4` run on commit `57b7f135` and their ratios are cross-run. W3 (raw-TCP `ALNR`) results are in the [core suite](#core-results-median-of-5-runs-w4).

| Stack | W1 JSON (req/s) | W4 SSR HTML (pages/s) | W8a HTTP + KV (req/s) |
| --- | ---: | ---: | ---: |
| **AlienWeb-O2** | **571,058** | **79,994** | **455,294** |
| C `-O3` | 615,541 | 75,236 | 557,202 |
| Rust `-O3` | 563,998 | 88,826 | 516,890 |
| Bun 1.3.11 | 319,158 | 22,725 | 257,832 |
| Go 1.27 | 210,552 | 5,914 | 211,010 |
| Node.js v24 raw | 93,492 | 14,476 | 75,002 |
| Node.js v24 + Fastify 5 | 108,061 | 14,983 | 101,941 |
| Node.js v24 + Express 5 | 69,927 | 13,427 | 93,446 |
| Python aiohttp | 82,291 | 4,755 | 77,806 |
| Python FastAPI + Uvicorn | 12,185 | 2,344 | 15,554 |
| Python Flask + Gunicorn | 2,325 | 1,071 | 3,541 |
| Python Django + Gunicorn | 2,179 | 306 | 2,952 |
| Ruby 3.4 + YJIT, Puma + Rack `*` | 39,112 | 10,251 | 41,963 |
| Ruby 3.4 + YJIT, Puma + Sinatra `*` | 15,876 | 7,273 | 20,889 |

AlienWeb peaks at 4.86 MB (W1), 3.69 MB (W4) and 6.30 MB (W8a). On W1 its `p99` is 318.6 us vs. Rust's 402.9 us; on W4 its `p99` is 924.1 us vs. C 930.6 us and Rust 957.0 us.

### AlienWeb speedup (AlienWeb throughput / stack throughput)

| Stack | W1 | W4 | W8a |
| --- | ---: | ---: | ---: |
| C `-O3` | 0.93x | **1.06x** | 0.82x |
| Rust `-O3` | **1.01x** | 0.90x | 0.88x |
| Bun 1.3.11 | **1.79x** | **3.52x** | **1.77x** |
| Go 1.27 | **2.71x** | **13.5x** | **2.16x** |
| Node.js v24 raw | **6.11x** | **5.53x** | **6.07x** |
| Fastify 5 | **5.28x** | **5.34x** | **4.47x** |
| Express 5 | **8.17x** | **5.96x** | **4.87x** |
| Python aiohttp | **6.94x** | **16.8x** | **5.85x** |
| Python FastAPI + Uvicorn | **46.9x** | **34.1x** | **29.3x** |
| Python Flask + Gunicorn | **246x** | **74.7x** | **129x** |
| Python Django + Gunicorn | **262x** | **261x** | **154x** |
| Ruby Puma + Rack `*` | **14.6x** | **7.80x** | **10.8x** |
| Ruby Puma + Sinatra `*` | **36.0x** | **11.0x** | **21.8x** |

### Notes and caveats

- **`W=4` parity**: every stack runs exactly four workers (threads for C and Rust, ACR workers for AlienWeb, `GOMAXPROCS=4` for Go, four OS processes for Bun, Node.js, Python and Ruby; each Puma worker also runs its own 8 to 24 thread pool) behind one loopback port, driven by the same [`loadgen.go`](loadgen.go) budgets. Frameworks run in production mode with access logging off.
- **W3 arms**: the binary `ALNR` v1 RPC is a raw-TCP protocol, so only the six stacks with a raw socket server (AlienWeb, C, Rust, Go, Bun, Node.js) run it; frameworks are HTTP-only. W3 is reported in the core suite above.
- **Ruby rows**: the `puma`, `rack` and `sinatra` gems were absent on the `944d1f30` sweep (the runner printed `[SKIP]`), so the Ruby rows are the prior matched `W=4` run on `57b7f135`, not a fresh measurement.
- **HTML entity groups (W4)**: every engine escapes `&`, `<`, `>`, `"` and `'` and blocks `java\tscript:alert(1)` as `#blocked-url`, but spells the quote entities differently, so W4 has three checksum groups, each checked for run-to-run determinism:
  - `&quot;` + `&#x27;` (`7eb03ff397c1fd40`): AlienWeb, C, Rust, Bun, Node.js raw, Fastify, Express, Django templates.
  - `&#34;` + `&#39;` (`3f4ec3b52cc7f440`): Go `html/template` and Jinja2 (FastAPI, aiohttp, Flask).
  - `&quot;` + `&#39;` (`2a831acf94b60340`): Ruby `CGI.escapeHTML` (Puma + Rack, Puma + Sinatra).
  W1 (`9d384daea609491a`), W3 (`5b902f80`) and W8a (`23199743cb0209d8`) checksums are identical across every arm.
- **Memory is a multi-process upper bound**: the runner sums `/proc/<pid>/status` `VmHWM` over the master and every descendant worker. Pre-forked workers (Node.js cluster, Gunicorn, Uvicorn, Puma `preload_app!`) share copy-on-write pages, which this sum counts once per process, so the figures for those stacks are upper bounds on unique memory. AlienWeb, C, Rust and Go run as one process, where `VmHWM` is exact.
- **Baselines**: the C and Rust arms are minimal hand-written `epoll` servers with hard-coded routes (no framework, no crates), not feature-equivalent stacks. Python numbers use the host's CPython 3.9.25; a newer CPython may be faster, so treat them as a lower bound for current Python. The Ruby arms use YJIT.

### Usage

```sh
# All 14 stacks, W1, W3, W4 and W8a, median of 3 runs (RUNS overrides the run count)
./bench/web/run_stacks_bench.sh
RUNS=5 ./bench/web/run_stacks_bench.sh

# Point the runner at specific toolchains instead of PATH
GO_BIN=/usr/bin/go RUSTC_BIN=$HOME/.cargo/bin/rustc BUN_BIN=$HOME/.bun/bin/bun \
  NODE_BIN=/usr/bin/node PYTHON_BIN=/usr/bin/python3 RUBY_BIN=/usr/bin/ruby \
  ./bench/web/run_stacks_bench.sh
```

Go is required for the shared load generator (the runner prints `[SKIP] loadgen: go not found` and exits otherwise). Every other stack is optional: a missing compiler, runtime, npm package (`fastify`, `express`; `NODE_PATH` is honored), Python package (`fastapi`, `uvicorn`, `aiohttp`, `flask`, `gunicorn`, `django`, `jinja2`) or Ruby gem (`puma`, `rack`, `sinatra`) prints `[SKIP] <stack>: <tool> not found` and that arm is left out of the results instead of being reported as a pass. The runner prints the detected versions first and kills every server's whole process tree after each sample.

## Extended Protocol & Core Sweep (`RUNS=5`, pinned `W=4`)

Measured on a Linux x86-64 host (`192` logical CPUs, background 1-minute load `180.04` to `175.38`, pinned `server=166,138,120,182`, `client=86,181,31,58,62,98,9,119`, `W=4` workers, `RUNS=5`, alternating arm order) with exact per-round samples recorded in [`results_protocols.json`](results_protocols.json) and rendered into [`docs/assets/alienweb-protocols.svg`](../../docs/assets/alienweb-protocols.svg) via `./bench/web/render_svg.aln`. Because this sweep ran under ~180 background host load on 192 vCPUs, several min/max ranges overlap (`W2`, `W5`, `W6`, and `W3` vs. C), so ratios reflect in-sweep medians rather than noise-free statistical significance. Checksums are byte-identical across arms on W1, W2, W2b, W3, W5, W6, W7, and W8a; on W4, Go `html/template` emits equivalent HTML entities (`&#34;`/`&#39;`, checksum `3f4ec3b52cc7f440` vs. `7eb03ff397c1fd40`), checked for run-to-run determinism:

- **Extended Protocols (higher in-sweep median across all 5 head-to-head arms + pure-Alien HTTP/3; min/max ranges overlap on W2, W5, and W6 under ~180 host load)**:
  - **W2 (TLS 1.3 + HTTP/2 JSON)**: AlienWeb **22,288 req/s** (`p50` `399 us`, `7.05 MB` RSS) vs. Go 1.27.3 `14,864 req/s` (`p50` `558 us`, `14.60 MB` RSS) -> **1.50x** Go median at **2.07x** less memory.
  - **W2b (HTTP/3 + QUIC JSON)**: AlienWeb `h3_server` **11,333 req/s** (peak `14,350`, `p50` `1,035 us`, `7.44 MB` server RSS; uses pooled H3 request workers and static QPACK fast paths).
  - **W5 (Live CDC, 1,000 subs)**: AlienWeb **542,918 deliv/s** (`p50` `632 us`, `p99` `2,767 us`, `48.7 MB`) vs. Go 1.27.3 `441,858 deliv/s` (`p50` `671 us`, `p99` `6,623 us`, `21.1 MB`) -> **1.23x** Go median with 58% lower `p99`.
  - **W5 (Live CDC, 5,000 subs)**: AlienWeb **591,250 deliv/s** (`p99` `24,373 us`, `160.4 MB`) vs. Go 1.27.3 `534,399 deliv/s` (`p99` `25,264 us`, `83.2 MB`) -> **1.11x** Go median (Go keeps lower RSS at 5k actors).
  - **W6 (Web + DB MVCC, 10k rows)**: AlienWeb + AlienDB **53,213 req/s** (`p99` `2,294 us`, `11.3 MB`) vs. Go 1.27.3 `47,452 req/s` (`p99` `2,901 us`, `14.0 MB`) -> **1.12x** Go median at 19% less memory.
  - **W7 (`wasm32-web` Browser RPC)**: Wasm ALNR + Alien ACR **51,125 req/s** (`p50` `247 us`, `3.20 MB` server RSS) vs. Node.js v24 JSON `17,870 req/s` (`p50` `617 us`, `79.7 MB` server RSS) -> **2.86x** Node median at **24.9x** less server memory.
- **Core HTTP/1.1 & Binary RPC (same pinned `RUNS=5` sweep)**:
  - **W1 (Dynamic JSON API)**: AlienWeb **254,062 req/s** (`5.90 MB`) exceeds Bun 1.3.11 (**1.55x**), Go 1.27.3 (**2.18x**), and Node.js v24 (**3.75x**) medians; reaches `0.92x` minimal hand-written C `-O3` (`275,240`) with lower `p99` (`2,051` vs `2,590 us`).
  - **W3 (Typed Binary RPC `ALNR` v1)**: AlienWeb **295,752 RPC/s** (`4.25 MB`) posts the highest in-sweep median across all 5 arms (**1.03x** C `-O3` median with overlapping min/max ranges, **1.20x** Go, **1.35x** Bun, **2.46x** Node).
  - **W4 (Escaped SSR HTML, 100-Row Table)**: AlienWeb **42,486 pages/s** (`5.03 MB`) posts the highest in-sweep median across all 5 arms (**1.61x** C `-O3`, **2.52x** Bun, **4.89x** Node, **13.08x** Go).
  - **W8a (HTTP/1.1 + 10k KV)**: AlienWeb **216,344 req/s** (`6.89 MB`) exceeds Bun (**1.41x**), Go (**2.19x**), and Node (**3.65x**) medians; `0.78x` minimal C `-O3` (`277,479`).

Optimizations behind this sweep (all general-purpose in `lib/`):
- **HTTP/1.1 (`lib/exp/web/server.aln`)**: 2-slot validated HTTP/1.1 header-block cache (accelerating multi-header keep-alive clients such as Go `net/http` in W6 as well as W1/W4/W8a), 7-byte SWAR target validation via `bytes-u56-at`, and direct non-pipelined flush.
- **HTTP/2 (`lib/acr_h2.aln`, `lib/acr_h2_conn.aln`)**: single-slot HPACK response header cache on unchanged `HpackCtx`, direct small-body DATA framing bypassing pending-queue copies, and batched `H2SrvWriterEvs` coordinator notifications.
- **HTTP/3 (`lib/acr_h3.aln`, `lib/acr_h3_qpack.aln`, `lib/exp/web/h3_server.aln`)**: per-connection pooled request worker actors with verdict-synchronized mailbox hygiene (eliminating per-stream `spawn`/`monitor`/`DOWN` churn), static QPACK fast paths for `x-content-type-options` and `content-type`, in-place `!i64-vec` gate stats, and 7-byte SWAR target validation.
- **Live CDC & SSE (`lib/exp/web/live.aln`, `lib/exp/web/sse.aln`)**: zero-alloc SIMD `bytes-find-json-special` fast path and `strbuf-push-i64!` in `live-patch-encode-json`, plus cached O(N) SIMD EOL scanning in `sse-event-bytes`.

## Extended Results (prior quiet-host snapshot, median of 3 runs)

Measured with `RUNS=3 ./bench/web/run_extended_bench.sh` on commit `944d1f30`. Ranges and "quiet" figures come from additional runs on a lightly loaded host, as noted.

| Workload | Arm | Rate/s | `p50` (us) | `p99` (us) | Peak RSS | Speedup | Verified checksum |
| --- | --- | ---: | ---: | ---: | ---: | ---: | --- |
| **W2: TLS 1.3 + H2 JSON** | AlienWeb | **34,742** (quiet **41,687**) | **342** | **1,003** | **5.39 MB** | **1.28x** | `b20edaed5236ae10` |
| | Go 1.27 | 27,107 (quiet 32,405) | 471 | 1,203 | 14.21 MB | 1.00x | `b20edaed5236ae10` |
| **W2b: HTTP/3 + QUIC JSON** | AlienWeb `h3_server` | 13,610 to 15,359 | | | 8.5 to 9.2 MB | no Go arm | `b20edaed5236ae10` |
| **W5: Live CDC, 1,000 subs (1:1)** | AlienWeb | 684,425 | 934 | **1,683** | 44.9 MB | 0.92x | `aa6c4cf9...6078` |
| | Go 1.27 | **744,369** | | 3,064 | | 1.00x | same |
| **W5: Live CDC, 5,000 subs (1:1)** | AlienWeb | **773,544** | | **7,834** | 160.5 MB | **1.02x** | `176c4e21...9e0d` |
| | Go 1.27 | 760,033 | | 14,104 | **88.5 MB** | 1.00x | same |
| **W6: AlienWeb + AlienDB MVCC** | AlienWeb | 85,611 (A/B 105,058 to 114,191) | | | **9.59 MB** | 0.92x | `604b54657b80246a` |
| | Go 1.27 | **92,664** (A/B 106,758) | | | 13.79 MB | 1.00x | `604b54657b80246a` |
| **W7: `wasm32-web` RPC** | Wasm `ALNR` + ACR server | **49,191** (peak 66,577) | | | **2.58 MB** (server) | **1.76x to 1.97x** | every answer verified |
| | Node JSON + Node server | 27.9k to 30.9k | | | 81 to 85 MB (server) | 1.00x | every answer verified |

W2, W5 and W6 rates are requests or deliveries per second and the speedup is relative to Go. W7 is relative to the matched keep-alive Node JSON arm. W2b uses the same workload and checksum as W2; it has no Go arm because no QUIC library is vendored. Full W5 checksums: 1,000 subscribers `aa6c4cf938acf7d9055661a8ca504781dcfb78cf00f730609e43c7825a4d6078`, 5,000 subscribers `176c4e2198879760b77e7eca1dd9fa3b19f0350f427a99d0bc45e8c596869e0d`.

**Notes on the extended results**:
- **W2** now beats Go by **1.28x** (loaded run) to **1.29x** (quiet run, 41,687 vs. 32,405 req/s) with a 27% lower `p50`, a 17% lower `p99` and **2.64x less memory**. The previous 0.46x gap came from two actor spawns per H2 stream and a per-spawn capture `mmap`; pooled H2 handler workers, a faster Curve25519, a soft nursery limit and a per-connection H2 fast context removed it.
- **W5** uses one real subscriber actor per subscriber on both sides, with brokers split symmetrically in both arms (4 at 1,000 subscribers, 5 at 5,000). At 5,000 subscribers AlienWeb **beats Go (1.02x) with a 44% lower `p99`**; at 1,000 it reaches 0.92x with a 45% lower `p99`. AlienWeb still uses more memory at 5,000 subscribers (1.81x Go), even after sliced commit waits cut 4 KiB `munmap` calls by 81%.
- **W6** reaches 0.92x Go on the loaded run while running real AlienDB transactions and lease-fenced snapshot reads, and 105k to 114k req/s on a 5-run A/B (+29.5% from moving JSON encoding to workers and `db-snap-put-direct`, with 58.4% fewer `clock_gettime` calls), with 30.4% less memory than Go.
- **W7** beats the Node JSON arm by **1.76x to 1.97x** (quiet runs 60,906 to 68,685 req/s) and the Alien server uses **31x+ less memory** than the Node server.
- **W2b** serves the W2 workload over HTTP/3 with an 8.5 to 9.2 MB server peak. It is not directly comparable with W2 (different transport, different client process, separate run).

## Remaining Runtime-Level Gaps

These are measured causes outside the web adapter, recorded so they are fixed in the module that owns the invariant rather than patched around in `lib/exp/web/`:

- **W5, per-actor memory (ACR runtime in `src/`)**: with 1:1 subscriber actors, resident memory grows with attached thread contexts and parked-actor blocks (160.5 MB vs. Go 88.5 MB at 5,000 subscribers). `CdcShardedBroker` spreads publishes across relay shards but measured slower than per-1,024 brokers on this workload, so the benchmark keeps `CdcBroker`.
- **W1 and W8a vs. C, runtime I/O path**: user time is dominated by the ACR read park/wake, scheduler and reactor; a cheaper park/wake and a vDSO clock are open work. W6 also amortizes its lease fence by hand (`lease-cap-valid-local-p`, `lease-refresh`, `lease-advance-async`); a reusable amortized fence in `exp.web.data` is open work.

## Reproduce


```sh
# Core suite: W1, W3, W4 (default and N64), W8a vs. C -O3, Go and Node.js (RUNS defaults to 5)
./bench/web/run_web_bench.sh

# 14 popular web stacks: W1, W3, W4, W8a (RUNS defaults to 3)
./bench/web/run_stacks_bench.sh

# Extended suite: W2, W5 (1,000 and 5,000 subscribers), W6 vs. Go, and W7 vs. Node.js (RUNS=3 or 5, default 3)
RUNS=3 ./bench/web/run_extended_bench.sh

# W2b: HTTP/3 + QUIC (default 3 runs, 16 lanes, 128 calls per lane)
./build/alien --acr --strict-types -O2 --lib-dir lib --file bench/web/bench_w2b_h3.aln --out-elf /tmp/w2b
/tmp/w2b

# CPU, syscall, memory and hotspot profile of AlienWeb vs. C -O3 (perf and strace passes are optional)
./bench/web/profile_web.aln w1 w3 w4 w8a
```

`run_web_bench.sh` needs Go for the load generator; the C and Node.js arms need `gcc` and `node`. `run_extended_bench.sh` needs `/usr/bin/go` for W2, W5 and W6 and `/usr/bin/node` for W7. `bench_w2b_h3.aln` needs only `build/alien`. `profile_web.aln` accepts `TARGETS`, `PROFILE_SCALE`, `WORK_DIR`, `SKIP_STRACE=1` and `SKIP_PERF_REC=1`. Each script prints `[SKIP] <check>: <tool> not found` for a missing tool instead of reporting a pass.
