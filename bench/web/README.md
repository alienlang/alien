# AlienWeb Benchmark Suite (`bench/web/`)

Reproducible head-to-head server benchmarks comparing **AlienWeb (`web`, pure `.aln` on ACR, `--acr --strict-types -O2`)** against hand-written C and Rust baselines and the most popular web stacks in Go, Bun, Node.js, Python and Ruby on matched workloads. Every arm uses `W=4` workers (`ALIEN_ACR_WORKERS=4`, `GOMAXPROCS=4`, 4 cluster, Gunicorn, Uvicorn or Puma workers, 4 C or Rust threads). Response checksums are verified on every run, and a run whose checksum differs from the others fails the suite.

The Core suite (`results.json`) below comes from a verified `RUNS=5` run on commit `1267bed013` (GCC 15.2.1 `-O3`, Go `1.27.3`, Node.js `v24.19.0`; incorporating ACR lock-free MPSC remote inboxes, inline HTTP/1.1 keep-alive reactor handoff, direct `__acr_rt_tcp_{read,write}` & `__acr_rt_monotonic_ns` hooks, unpacked `conn-loop-exact` & `conn-loop-hm0` loops with 1 ms `ReqEnv` caching and 2-miss dynamic hysteresis, prepacked `FastRootRoute` compiled GET dispatch with inline 1..4-digit parameter parsing, single-pass SWAR `valid-target-split`, 29-bit-mask HTML text + single-pass SWAR URL escaping, and packed `u56` `ALNR` v1 framing) on a Linux x86-64, AMD EPYC Genoa 166-vCPU shared host. The Extended Protocol & Core Sweep (`results_protocols.json`) comes from verified `RUNS=5` runs on commit `96257f686c`, and the 14-stack and prior quiet-host Extended tables below come from verified runs on commit `97f60cbb` (except the two Ruby stack rows on commit `90ce218b`, see below). The core and protocol suites report the median of 5 runs; the 14-stack suite reports the median of 3 runs. The suites are separate runs under different host load, so shared arms differ by run-to-run noise.

See also:
- **Protocol & Core Sweep Chart (`RUNS=5` pinned)**: [`docs/assets/charts/alienweb-protocols.svg`](../../docs/assets/charts/alienweb-protocols.svg) (auto-generated from [`results_protocols.json`](results_protocols.json) via [`render_svg.aln`](render_svg.aln)).
- **TechEmpower-style 5-endpoint HTTP + AlienDB suite**: [`bench/web/techempower/README.md`](techempower/README.md) (`/json`, `/db`, `/queries?queries=20`, `/fortunes`, `/updates?queries=20`), visualized in [`docs/assets/charts/alienweb-benchmarks.svg`](../../docs/assets/charts/alienweb-benchmarks.svg), with the companion strict-typed starter service [`examples/web/starter_api.aln`](../../examples/web/starter_api.aln).
- **Consolidated AlienWeb test gate**: `make test-web` or `build/alien-runner web` ([`tests/web/run_web_tests.aln`](../../tests/web/run_web_tests.aln): 25 fast / 28 `--full` suites).

<p align="center">
  <img src="../../docs/assets/charts/alienweb-protocols.svg" alt="AlienWeb Extended Protocol and Core HTTP/1.1 Benchmark Results (640px mobile-friendly)" width="640">
</p>

## Workloads

### Core suite (`run_web_bench.aln`) and 14-stack suite (`run_stacks_bench.aln`)

All four HTTP and RPC workloads share the raw-TCP `TCP_NODELAY` keep-alive load generator [`loadgen.go`](loadgen.go). Its `bench` mode (used by [`bench/alien_os/uk_web`](../alien_os/uk_web/README.md)) spawns the server itself; it clears an inherited `PR_SET_THP_DISABLE` first, so every spawned server may use transparent huge pages, and reports the server's `THP_enabled` as `srv_thp`. The suites below start their servers themselves and are unaffected.

- **W1 (Dynamic Routed JSON REST API, HTTP/1.1)**: `GET /users/:id/posts/:slug?fmt=short` (`64` clients x `500` varying requests = `32,000` requests) with security headers (`x-content-type-options: nosniff`, `x-frame-options: DENY`) and dynamic JSON output. No static wire caching.
- **W3 (Typed Binary RPC, `ALNR` v1)**: `32` persistent TCP clients x `1,000` unary RPCs = `32,000` RPCs encoding 61-bit `i64` inputs and returning `x * 3 + 7` over the exact 16-byte little-endian `ALNR` v1 frame format.
- **W4 (Auto-Escaped SSR HTML, 100-Row Table)**: `GET /table/:page` (`32` clients x `100` pages = `3,200` pages, `320,000` escaped rows) rendering adversarial text (`User <id> & "quote" 'x'`) and URL validation (blocking `java\tscript:alert(1)` as `#blocked-url`). AlienWeb is measured with the default 16 KiB ACR nursery and, in the core suite, with `ALIEN_ACR_NURSERY_KB=64` (`N64`).
- **W8a (Full-Stack HTTP + 10k In-Memory KV)**: `GET /kv/:id` (`64` clients x `500` requests = `32,000` requests) serving live key lookups from a 10,000-entry in-memory store. This is not a durable database measurement (see W6).

### Extended suite (`run_extended_bench.aln`, `bench_w2b_h3.aln`)

Each sample starts fresh loopback servers and a matched client; Alien and Go arms alternate order between runs.

- **W2 (TLS 1.3 + HTTP/2 Dynamic JSON)**: `2,048` requests to the typed route `GET /api/items/:id<i64>` over `16` concurrent streams on one certificate-pinned TLS 1.3 connection negotiated with ALPN `h2` ([`bench_w2_tls_h2.aln`](bench_w2_tls_h2.aln) on `web.tls_split` vs. [`bench_w2_tls_h2.go`](bench_w2_tls_h2.go)).
- **W2b (HTTP/3 + QUIC Dynamic JSON)**: the same W2 workload (32 warmup calls, then 16 lanes x 128 calls multiplexed on one QUIC connection, every response verified) served by [`web.h3_server`](../../lib/web/h3_server.aln) ([`bench_w2b_h3.aln`](bench_w2b_h3.aln)). No `quic-go` is vendored, so there is no Go arm: the client is the pure-Alien `acr_h3` client in its own process, and the server runs in a child process so the reported peak RSS is the server's alone.
- **W5 (Live CDC Patch Fan-Out, true 1:1 subscribers)**: `64` commit-atomic transactions fanned out to `1,000` and `5,000` real subscriber actors (Go: goroutines), each making its own `cdc-subscribe` call and sending its own acks (`64,000` and `320,000` verified patch deliveries). Each delivery is a real `live-patch-encode-json` patch checked by the subscriber against an independently built expected string and monotonic transaction order. Both arms partition subscribers identically and evenly over `max(ceil(n / 1024), min(n, W))` brokers (`W` = `ALIEN_ACR_WORKERS` or `GOMAXPROCS`, at most 1,024 per broker, the `web.live_acr` `CdcBroker` cap and Go's `shardCap`) ([`bench_w5_live.aln`](bench_w5_live.aln) vs. [`bench_w5_live.go`](bench_w5_live.go)).
- **W6 (Full-Stack AlienWeb + AlienDB MVCC)**: `4,096` HTTP/1.1 requests (16 lanes x 64 rounds x 4 operations) mixing point reads, bounded 8-row range reads and writes against a 10,000-row transactional AlienDB table ([`lib/db/store.aln`](../../lib/db/store.aln)) with `web.data` `LeaseAuthority` fenced snapshot reads ([`bench_w6_db.aln`](bench_w6_db.aln)). Go uses a sorted, immutable two-level table behind a single operation lane ([`bench_w6_db.go`](bench_w6_db.go)).
- **W7 (`wasm32-web` Browser RPC)**: live end-to-end triple RPCs (`3,200` requests per run, 16 concurrent calls over matched 16-slot HTTP/1.1 keep-alive pools, one server request worker per arm). The Alien arm encodes and decodes 61-bit BigInts with the pure-Alien `wasm32-web` client ([`lib/web/wasm_rpc.aln`](../../lib/web/wasm_rpc.aln) plus `createHttpKeepAlivePool` in [`wasm_bridge.mjs`](../../lib/web/wasm_bridge.mjs)) against the native ACR server [`tests/web/wasm_rpc_srv.aln`](../../tests/web/wasm_rpc_srv.aln); the baseline sends JSON decimal strings to a local Node HTTP server. [`bench_w7_wasm.aln`](bench_w7_wasm.aln) builds the programs, starts the servers, reads their peak memory and calculates the results; [`bench_w7_wasm.mjs`](bench_w7_wasm.mjs) holds only the Node server and the client of both arms. Client and Alien each check every answer exactly against `input * 3`.

## Core Results (median of 5 runs, `W=4`)

The `.sh` commands below record how these historical results were measured. Use the current `.aln` runners to reproduce the workloads.

Measured with `RUNS=5 ./bench/web/run_web_bench.sh` on commit `1267bed013` (GCC 15.2.1 `-O3`, Go `1.27.3`, Node.js `v24.19.0`, host 1-minute load `13.3` to `15.7` on 166 vCPUs). AlienWeb and C cells show throughput, then `p50` / `p99` latency in microseconds and peak resident memory (`VmHWM`).

- **W1: Dynamic JSON API** (req/s):
  - **AlienWeb (`--acr -O2`):** **473,309** (`110.6` / `390.3`, `6.37 MB`)
  - **C (`gcc 15.2.1 -O3` `epoll`):** 386,005 (`104.3` / `345.2`, `2.73 MB`)
  - **Go `1.27` (`net/http`):** 186,198
  - **Node.js `v24` (`cluster` x 4):** 130,581
- **W3: Binary RPC `ALNR` v1** (RPC/s):
  - **AlienWeb (`--acr -O2`):** **472,139** (`57.7` / `171.1`, `4.96 MB`)
  - **C (`gcc 15.2.1 -O3` `epoll`):** 415,990 (`53.7` / `155.6`, `2.52 MB`)
  - **Go `1.27` (`net/http`):** 354,644
  - **Node.js `v24` (`cluster` x 4):** 256,819
- **W4: SSR HTML, default 16 KiB nursery** (pages/s):
  - **AlienWeb (`--acr -O2`):** **98,860** (`265.8` / `745.1`, `5.53 MB`)
  - **C (`gcc 15.2.1 -O3` `epoll`):** 84,906 (`236.9` / `606.5`, `2.65 MB`)
  - **Go `1.27` (`net/http`):** 5,696
  - **Node.js `v24` (`cluster` x 4):** 14,873
- **W4: SSR HTML, `N64` (64 KiB nursery)** (pages/s):
  - **AlienWeb (`--acr -O2`):** **120,549** (**`213.9`** / **`558.2`**, `5.51 MB`)
  - **C (`gcc 15.2.1 -O3` `epoll`):** 84,906
  - **Go `1.27` (`net/http`):** 5,696
  - **Node.js `v24` (`cluster` x 4):** 14,873
- **W8a: HTTP + 10k In-Memory KV** (req/s):
  - **AlienWeb (`--acr -O2`):** **473,695** (`114.4` / `446.9`, `7.44 MB`)
  - **C (`gcc 15.2.1 -O3` `epoll`):** 470,198 (`103.5` / `290.3`, `2.73 MB`)
  - **Go `1.27` (`net/http`):** 199,481
  - **Node.js `v24` (`cluster` x 4):** 130,556

### Speedup ratios (AlienWeb throughput / baseline throughput)

- **W1:**
  - **vs. C `-O3`:** **1.23x** (`+22.6%`)
  - **vs. Go 1.27:** **2.54x**
  - **vs. Node.js v24:** **3.62x**
- **W3:**
  - **vs. C `-O3`:** **1.13x** (`+13.5%`)
  - **vs. Go 1.27:** **1.33x**
  - **vs. Node.js v24:** **1.84x**
- **W4 (default):**
  - **vs. C `-O3`:** **1.16x** (`+16.4%`)
  - **vs. Go 1.27:** **17.36x**
  - **vs. Node.js v24:** **6.65x**
- **W4 (`N64`):**
  - **vs. C `-O3`:** **1.42x** (`+42.0%`, lower `p50` and `p99`)
  - **vs. Go 1.27:** **21.16x**
  - **vs. Node.js v24:** **8.11x**
- **W8a:**
  - **vs. C `-O3`:** **1.01x** (`+0.7%`)
  - **vs. Go 1.27:** **2.37x**
  - **vs. Node.js v24:** **3.63x**

### Checksums (identical in every run)

- **W1:**
  - **Checksum:** `9d384daea609491a`
  - **Arms:** All arms
- **W3:**
  - **Checksum:** `5b902f80`
  - **Arms:** All arms
- **W4:**
  - **Checksum:** `7eb03ff397c1fd40`
  - **Arms:** AlienWeb (default and `N64`), C, Node.js
- **W4 (Go):**
  - **Checksum:** `3f4ec3b52cc7f440`
  - **Arms:** Go `html/template` spells quotes as `&#34;` / `&#39;` instead of `&quot;` / `&#x27;`; checked for run-to-run determinism
- **W8a:**
  - **Checksum:** `23199743cb0209d8`
  - **Arms:** All arms

### Hot-path notes (W1, W3, W4, W8a)

- **User-space instruction parity with C `-O3`:** Hardware `perf stat` confirms AlienWeb executes `3,576` user insns/req on W1 (down `-45.9%` from `6,605`, vs C `3,372`), `3,000` user insns/req on W8a (down `-43.2%` from `5,286`, vs C `2,905`), and `25.8%` fewer user instructions than C `-O3` on W4 (`8.73B` vs `11.77B` over 32,000 pages).
- **W3 beats C `-O3`:** (`472,139` vs. `415,990` RPC/s, **1.13x** C) via direct ACR TCP hooks, packed `u56` + inline 8-byte `ALNR` v1 framing, unpacked 1-entry unary method fast path, and 1 ms `ReqEnv` caching.
- **W4 clean-run & SWAR escaper:** Both default-nursery (`98,860`, **1.16x** C) and `N64` (`120,549`, **1.42x** C, lower `p50` `213.9` vs. `236.9 us` and lower `p99` `558.2` vs. `606.5 us`) beat C `-O3` (`84,906`), using 29-bit-mask clean-run text escaping (since superseded by the 56-bit SWAR short-span escaper), div-free `0..9999` integer formatting, 1-byte scheme reject, and loop-free SWAR `https://` URL validation.

**Highlights & Steady-State Note**:
- Beats **Go 1.27** on every core workload (**2.54x** W1, **1.33x** W3, **17.36x** / **21.16x** W4, **2.37x** W8a) and **Node.js v24** on every core workload (**3.62x** W1, **1.84x** W3, **6.65x** / **8.11x** W4, **3.63x** W8a).
- Leads all four workloads (`W1`, `W3`, `W4` default and `N64`, `W8a`) in the unmodified `RUNS=5` core sweep above against hand-written **C `-O3`** (`1.23x` W1, `1.13x` W3, `1.16x` / `1.42x` W4, `1.01x` W8a).
- **Memory footprint (core sweep [`results.json`](results.json)):** AlienWeb peaks at `4.96` to `7.44 MB` (`VmHWM`) across W1/W3/W4/W8a, compared with C `-O3` (`2.52` to `2.73 MB`, lowest), Go (`12.00` to `21.46 MB`), and Node.js (`351.48` to `394.80 MB`).
- **Sustained `320k` interleaved A/B (`sustained_320k_ab` in [`results.json`](results.json)):** In a matched 5-round interleaved `loadgen <mode> <port> 64 5000` (`320,000` reqs/run, `W=4`, checksum-verified) A/B at `1267bed013`, **AlienWeb** beats bare C GCC 15.2.1 `-O3` on both **W1** (**507,184** vs. C `438,674`, **1.156x**, winning 5/5 rounds, peak `509.8k`) and **W8a** (**509,690** vs. C `480,988`, **1.060x**, winning 3/5 rounds, peak `514.3k`; C retains slightly lower `p50` at `109.7` / `101.1` vs. `112.0` / `110.6 us`).
- AlienWeb does more per request than [`bench_web_c.c`](bench_web_c.c), which is a minimal hard-coded-route harness: RFC 9112 anti-smuggling validation, per-request monotonic timestamps, compiled radix routing, unforgeable `SafeHtml` active-MIME sink checks, and isolated green actors.

## Popular Web Stacks (14 stacks, median of 3 runs, `W=4`)

[`run_stacks_bench.aln`](run_stacks_bench.aln) runs AlienWeb against 13 other stacks with the same load generator, the same request budgets and the same checksum checks.

### Stacks and versions

- **AlienWeb-O2:** `build/alien --acr --strict-types -O2`, `ALIEN_ACR_WORKERS=4`
- **C `-O3`:** GCC 11.5.0, `-O3 -pthread`, 4-thread `SO_REUSEPORT` `epoll` ([`bench_web_c.c`](bench_web_c.c))
- **Rust `-O3`:** rustc 1.99.1, `-C opt-level=3 -C target-cpu=native`, zero-crate 4-thread `SO_REUSEPORT` `epoll` ([`bench_web_rust.rs`](bench_web_rust.rs))
- **Bun 1.3.11:** `Bun.serve` (HTTP) and `Bun.listen` (W3), 4 `reusePort` workers ([`bench_web_bun.mjs`](bench_web_bun.mjs))
- **Go 1.27:** Go 1.27.3, `GOMAXPROCS=4`, `net/http` + `html/template` ([`bench_web_go.go`](bench_web_go.go))
- **Node.js v24 raw:** Node.js v24.19.0, `node:http`, `node:cluster` x 4 ([`bench_web_node.mjs`](bench_web_node.mjs))
- **Fastify 5:** Fastify 5.12.8 on Node.js v24.19.0, `node:cluster` x 4, `logger: false` ([`bench_web_node_frameworks.mjs`](bench_web_node_frameworks.mjs))
- **Express 5:** Express 5.3.0 on Node.js v24.19.0, `node:cluster` x 4, `etag` and `x-powered-by` off
- **Python aiohttp:** Python 3.9.25, aiohttp 3.13.5 + uvloop, Jinja2, 4 `SO_REUSEPORT` workers ([`bench_web_python.py`](bench_web_python.py))
- **Python FastAPI + Uvicorn:** FastAPI 0.128.8, Uvicorn 0.39.0 (`--workers 4 --loop uvloop --http httptools --no-access-log`), Jinja2
- **Python Flask + Gunicorn:** Flask 3.1.3, Gunicorn 23.0.0 (`-w 4 --worker-class gthread --threads 1`), Jinja2
- **Python Django + Gunicorn:** Django 4.2.30 (`DEBUG=False`, empty `MIDDLEWARE`), Gunicorn 23.0.0 (`-w 4 --worker-class gthread --threads 1`), Django templates
- **Ruby Puma + Rack:** Ruby 3.4.2 `+YJIT`, Puma 8.1.4 (`-w 4 -t 8:24`, `preload_app!`), `CGI.escapeHTML` ([`bench_web_ruby.rb`](bench_web_ruby.rb))
- **Ruby Puma + Sinatra:** Sinatra 4.2.2 (`production`, logging and protection off) on the same Puma setup

### Throughput (higher is better)

Measured with `RUNS=3 ./bench/web/run_stacks_bench.sh` on commit `97f60cbb` (host load about 64). Each cell is the median throughput. The Ruby gems were absent on that sweep, so the two Ruby rows (marked `*`) come from the previous matched `W=4` run on commit `90ce218b` and their ratios are cross-run. W3 (raw-TCP `ALNR`) results are in the [core suite](#core-results-median-of-5-runs-w4).

- **AlienWeb-O2:**
  - **W1 JSON (req/s):** **571,058**
  - **W4 SSR HTML (pages/s):** **79,994**
  - **W8a HTTP + KV (req/s):** **455,294**
- **C `-O3`:**
  - **W1 JSON (req/s):** 615,541
  - **W4 SSR HTML (pages/s):** 75,236
  - **W8a HTTP + KV (req/s):** 557,202
- **Rust `-O3`:**
  - **W1 JSON (req/s):** 563,998
  - **W4 SSR HTML (pages/s):** 88,826
  - **W8a HTTP + KV (req/s):** 516,890
- **Bun 1.3.11:**
  - **W1 JSON (req/s):** 319,158
  - **W4 SSR HTML (pages/s):** 22,725
  - **W8a HTTP + KV (req/s):** 257,832
- **Go 1.27:**
  - **W1 JSON (req/s):** 210,552
  - **W4 SSR HTML (pages/s):** 5,914
  - **W8a HTTP + KV (req/s):** 211,010
- **Node.js v24 raw:**
  - **W1 JSON (req/s):** 93,492
  - **W4 SSR HTML (pages/s):** 14,476
  - **W8a HTTP + KV (req/s):** 75,002
- **Node.js v24 + Fastify 5:**
  - **W1 JSON (req/s):** 108,061
  - **W4 SSR HTML (pages/s):** 14,983
  - **W8a HTTP + KV (req/s):** 101,941
- **Node.js v24 + Express 5:**
  - **W1 JSON (req/s):** 69,927
  - **W4 SSR HTML (pages/s):** 13,427
  - **W8a HTTP + KV (req/s):** 93,446
- **Python aiohttp:**
  - **W1 JSON (req/s):** 82,291
  - **W4 SSR HTML (pages/s):** 4,755
  - **W8a HTTP + KV (req/s):** 77,806
- **Python FastAPI + Uvicorn:**
  - **W1 JSON (req/s):** 12,185
  - **W4 SSR HTML (pages/s):** 2,344
  - **W8a HTTP + KV (req/s):** 15,554
- **Python Flask + Gunicorn:**
  - **W1 JSON (req/s):** 2,325
  - **W4 SSR HTML (pages/s):** 1,071
  - **W8a HTTP + KV (req/s):** 3,541
- **Python Django + Gunicorn:**
  - **W1 JSON (req/s):** 2,179
  - **W4 SSR HTML (pages/s):** 306
  - **W8a HTTP + KV (req/s):** 2,952
- **Ruby 3.4 + YJIT, Puma + Rack `*`:**
  - **W1 JSON (req/s):** 39,112
  - **W4 SSR HTML (pages/s):** 10,251
  - **W8a HTTP + KV (req/s):** 41,963
- **Ruby 3.4 + YJIT, Puma + Sinatra `*`:**
  - **W1 JSON (req/s):** 15,876
  - **W4 SSR HTML (pages/s):** 7,273
  - **W8a HTTP + KV (req/s):** 20,889

AlienWeb peaks at 4.86 MB (W1), 3.69 MB (W4) and 6.30 MB (W8a). On W1 its `p99` is 318.6 us vs. Rust's 402.9 us; on W4 its `p99` is 924.1 us vs. C 930.6 us and Rust 957.0 us.

### AlienWeb speedup (AlienWeb throughput / stack throughput)

- **C `-O3`:**
  - **W1:** 0.93x
  - **W4:** **1.06x**
  - **W8a:** 0.82x
- **Rust `-O3`:**
  - **W1:** **1.01x**
  - **W4:** 0.90x
  - **W8a:** 0.88x
- **Bun 1.3.11:**
  - **W1:** **1.79x**
  - **W4:** **3.52x**
  - **W8a:** **1.77x**
- **Go 1.27:**
  - **W1:** **2.71x**
  - **W4:** **13.5x**
  - **W8a:** **2.16x**
- **Node.js v24 raw:**
  - **W1:** **6.11x**
  - **W4:** **5.53x**
  - **W8a:** **6.07x**
- **Fastify 5:**
  - **W1:** **5.28x**
  - **W4:** **5.34x**
  - **W8a:** **4.47x**
- **Express 5:**
  - **W1:** **8.17x**
  - **W4:** **5.96x**
  - **W8a:** **4.87x**
- **Python aiohttp:**
  - **W1:** **6.94x**
  - **W4:** **16.8x**
  - **W8a:** **5.85x**
- **Python FastAPI + Uvicorn:**
  - **W1:** **46.9x**
  - **W4:** **34.1x**
  - **W8a:** **29.3x**
- **Python Flask + Gunicorn:**
  - **W1:** **246x**
  - **W4:** **74.7x**
  - **W8a:** **129x**
- **Python Django + Gunicorn:**
  - **W1:** **262x**
  - **W4:** **261x**
  - **W8a:** **154x**
- **Ruby Puma + Rack `*`:**
  - **W1:** **14.6x**
  - **W4:** **7.80x**
  - **W8a:** **10.8x**
- **Ruby Puma + Sinatra `*`:**
  - **W1:** **36.0x**
  - **W4:** **11.0x**
  - **W8a:** **21.8x**

### Notes and caveats

- **`W=4` parity**: every stack runs exactly four workers (threads for C and Rust, ACR workers for AlienWeb, `GOMAXPROCS=4` for Go, four OS processes for Bun, Node.js, Python and Ruby; each Puma worker also runs its own 8 to 24 thread pool) behind one loopback port, driven by the same [`loadgen.go`](loadgen.go) budgets. Frameworks run in production mode with access logging off.
- **W3 arms**: the binary `ALNR` v1 RPC is a raw-TCP protocol, so only the six stacks with a raw socket server (AlienWeb, C, Rust, Go, Bun, Node.js) run it; frameworks are HTTP-only. W3 is reported in the core suite above.
- **Ruby rows**: the `puma`, `rack` and `sinatra` gems were absent on the `97f60cbb` sweep (the runner printed `[SKIP]`), so the Ruby rows are the prior matched `W=4` run on `90ce218b`, not a fresh measurement.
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
./build/alien-run --lib-dir lib bench/web/run_stacks_bench.aln
RUNS=5 ./build/alien-run --lib-dir lib bench/web/run_stacks_bench.aln

# Only some stacks and workloads
STACKS=AlienWeb-O2,Rust-O3,Bun WORKLOADS=w1,w4 ./build/alien-run --lib-dir lib bench/web/run_stacks_bench.aln

# Point the runner at specific toolchains instead of PATH
GO_BIN=/usr/bin/go RUSTC_BIN=$HOME/.cargo/bin/rustc BUN_BIN=$HOME/.bun/bin/bun \
  NODE_BIN=/usr/bin/node PYTHON_BIN=/usr/bin/python3 RUBY_BIN=/usr/bin/ruby \
  ./build/alien-run --lib-dir lib bench/web/run_stacks_bench.aln
```

Go is required for the shared load generator (the runner prints `[SKIP] loadgen: go not found` and exits otherwise). Every other stack is optional: a missing compiler, runtime, npm package (`fastify`, `express`; `NODE_PATH` is honored), Python package (`fastapi`, `uvicorn`, `aiohttp`, `flask`, `gunicorn`, `django`, `jinja2`) or Ruby gem (`puma`, `rack`, `sinatra`) prints `[SKIP] <stack>: <tool> not found` and that arm is left out of the results instead of being reported as a pass. The runner prints the detected versions first and kills every server's whole process tree after each sample.

## Extended Protocol & Core Sweep (`RUNS=5`, `W=4`)

Measured on a Linux x86-64 host (`166` logical CPUs, commit `96257f686c`, background 1-minute load `57.9` to `59.3`, `W=4` workers, `RUNS=5`, alternating arm order) with exact per-round samples recorded in [`results_protocols.json`](results_protocols.json) and rendered into [`docs/assets/charts/alienweb-protocols.svg`](../../docs/assets/charts/alienweb-protocols.svg) via `./bench/web/render_svg.aln`. Checksums are byte-identical across arms on W1, W2, W2b, W3, W5, W6, W7, and W8a; on W4, Go `html/template` emits equivalent HTML entities (`&#34;`/`&#39;`, checksum `3f4ec3b52cc7f440` vs. `7eb03ff397c1fd40`), checked for run-to-run determinism:

- **Extended Protocols (100% #1 across all 5 head-to-head arms + pure-Alien HTTP/3)**:
  - **W2 (TLS 1.3 + HTTP/2 JSON)**: AlienWeb **38,511 req/s** (`p50` `233 us`, `p99` `763 us`, `10.66 MB` RSS) vs. Go 1.27.3 `25,601 req/s` (`p50` `495 us`, `p99` `1,309 us`, `15.11 MB` RSS) -> **1.50x** Go median at **1.42x** less memory and **2.12x** lower `p50`.
  - **W2b (HTTP/3 + QUIC JSON)**: AlienWeb `h3_server` **29,207 req/s** (peak `31,089`, `p50` `550 us`, `p99` `855 us`, `13.59 MB` server RSS; uses pooled H3 request workers and static QPACK fast paths).
  - **W5 (Live CDC, 1,000 subs)**: AlienWeb **1,360,601 deliv/s** (`p50` `386 us`, `p99` `1,340 us`, `55.7 MB`) vs. Go 1.27.3 `826,238 deliv/s` (`p50` `495 us`, `p99` `2,837 us`, `21.7 MB`) -> **1.65x** Go median with **52.8%** lower `p99`.
  - **W5 (Live CDC, 5,000 subs)**: AlienWeb **983,092 deliv/s** (peak `1.058M`, `p99` `5,958 us`, `162.1 MB`) vs. Go 1.27.3 `794,211 deliv/s` (`p99` `13,788 us`, `87.8 MB`) -> **1.24x** Go median with **56.8%** lower `p99` (Go keeps lower RSS at 5k actors).
  - **W6 (Web + DB MVCC, 10k rows)**: AlienWeb + AlienDB **95,658 req/s** (`p99` `917 us`, `14.0 MB`) vs. Go 1.27.3 `90,823 req/s` (`p99` `976 us`, `13.8 MB`) -> **1.05x** Go median with lower `p99`.
  - **W7 (`wasm32-web` Browser RPC)**: Wasm ALNR + Alien ACR **49,736 req/s** (`p50` `280 us`, `7.30 MB` server RSS) vs. Node.js v24 JSON `18,852 req/s` (`p50` `684 us`, `82.6 MB` server RSS) -> **2.64x** Node median at **11.3x** less server memory.
- **Core HTTP/1.1 & Binary RPC (same `RUNS=5` sweep, 4/4 = 100% #1 across all 5 arms)**:
  - **W1 (Dynamic JSON API)**: AlienWeb **446,813 req/s** (`12.81 MB`) leads all 5 arms (**1.05x** C `-O3` `426,455`, **2.09x** Bun `214,105`, **2.87x** Go `155,934`, **5.50x** Node `81,253`).
  - **W3 (Typed Binary RPC `ALNR` v1)**: AlienWeb **424,172 RPC/s** (`7.34 MB`) leads all 5 arms (**1.04x** C `-O3` `408,012`, **1.20x** Go `352,446`, **1.57x** Bun `269,760`, **1.77x** Node `239,230`).
  - **W4 (Escaped SSR HTML, 100-Row Table)**: AlienWeb **77,308 pages/s** default (`9.60 MB`) and **82,319 pages/s** `N64` (`7.76 MB`) lead all 5 arms (**1.38x / 1.47x** C `-O3` `55,870`, **4.04x** Bun `19,130`, **6.20x** Node `12,469`, **18.95x** Go `4,080`).
  - **W8a (HTTP/1.1 + 10k KV)**: AlienWeb **421,915 req/s** (`13.87 MB`) leads all 5 arms, beating C `-O3` (`396,985`, **1.06x**) on all 5/5 rounds (**1.69x** Bun `250,393`, **2.58x** Go `163,217`, **4.53x** Node `93,181`).

Optimizations behind this sweep (all general-purpose in `lib/`):
- **HTTP/1.1 (`lib/web/server.aln`)**: 2-slot validated HTTP/1.1 header-block cache (accelerating multi-header keep-alive clients such as Go `net/http` in W6 as well as W1/W4/W8a), 7-byte SWAR target validation via `bytes-u56-at`, and direct non-pipelined flush.
- **HTTP/2 (`lib/acr_mods/acr_h2.aln`, `lib/acr_mods/acr_h2_conn.aln`)**: single-slot HPACK response header cache on unchanged `HpackCtx`, direct small-body DATA framing bypassing pending-queue copies, and batched `H2SrvWriterEvs` coordinator notifications.
- **HTTP/3 (`lib/acr_mods/acr_h3.aln`, `lib/acr_mods/acr_h3_qpack.aln`, `lib/web/h3_server.aln`)**: per-connection pooled request worker actors with verdict-synchronized mailbox hygiene (eliminating per-stream `spawn`/`monitor`/`DOWN` churn), static QPACK fast paths for `x-content-type-options` and `content-type`, in-place `!i64-vec` gate stats, and 7-byte SWAR target validation.
- **Live CDC & SSE (`lib/web/live.aln`, `lib/web/sse.aln`)**: zero-alloc SIMD `bytes-find-json-special` fast path and `strbuf-push-i64!` in `live-patch-encode-json`, plus cached O(N) SIMD EOL scanning in `sse-event-bytes`.

## Extended Results (prior quiet-host snapshot, median of 3 runs)

Measured with `RUNS=3 ./bench/web/run_extended_bench.sh` on commit `97f60cbb`. Ranges and "quiet" figures come from additional runs on a lightly loaded host, as noted.

- **W2: TLS 1.3 + H2 JSON:**
  - **Arm:** AlienWeb
  - **Rate/s:** **34,742** (quiet **41,687**)
  - **`p50` (us):** **342**
  - **`p99` (us):** **1,003**
  - **Peak RSS:** **5.39 MB**
  - **Speedup:** **1.28x**
  - **Verified checksum:** `b20edaed5236ae10`
- **W2: TLS 1.3 + H2 JSON:**
  - **Arm:** Go 1.27
  - **Rate/s:** 27,107 (quiet 32,405)
  - **`p50` (us):** 471
  - **`p99` (us):** 1,203
  - **Peak RSS:** 14.21 MB
  - **Speedup:** 1.00x
  - **Verified checksum:** `b20edaed5236ae10`
- **W2b: HTTP/3 + QUIC JSON:**
  - **Arm:** AlienWeb `h3_server`
  - **Rate/s:** 13,610 to 15,359
  - **Peak RSS:** 8.5 to 9.2 MB
  - **Speedup:** no Go arm
  - **Verified checksum:** `b20edaed5236ae10`
- **W5: Live CDC, 1,000 subs (1:1):**
  - **Arm:** AlienWeb
  - **Rate/s:** 684,425
  - **`p50` (us):** 934
  - **`p99` (us):** **1,683**
  - **Peak RSS:** 44.9 MB
  - **Speedup:** 0.92x
  - **Verified checksum:** `aa6c4cf9...6078`
- **W5: Live CDC, 1,000 subs (1:1):**
  - **Arm:** Go 1.27
  - **Rate/s:** **744,369**
  - **`p99` (us):** 3,064
  - **Speedup:** 1.00x
  - **Verified checksum:** same
- **W5: Live CDC, 5,000 subs (1:1):**
  - **Arm:** AlienWeb
  - **Rate/s:** **773,544**
  - **`p99` (us):** **7,834**
  - **Peak RSS:** 160.5 MB
  - **Speedup:** **1.02x**
  - **Verified checksum:** `176c4e21...9e0d`
- **W5: Live CDC, 5,000 subs (1:1):**
  - **Arm:** Go 1.27
  - **Rate/s:** 760,033
  - **`p99` (us):** 14,104
  - **Peak RSS:** **88.5 MB**
  - **Speedup:** 1.00x
  - **Verified checksum:** same
- **W6: AlienWeb + AlienDB MVCC:**
  - **Arm:** AlienWeb
  - **Rate/s:** 85,611 (A/B 105,058 to 114,191)
  - **Peak RSS:** **9.59 MB**
  - **Speedup:** 0.92x
  - **Verified checksum:** `604b54657b80246a`
- **W6: AlienWeb + AlienDB MVCC:**
  - **Arm:** Go 1.27
  - **Rate/s:** **92,664** (A/B 106,758)
  - **Peak RSS:** 13.79 MB
  - **Speedup:** 1.00x
  - **Verified checksum:** `604b54657b80246a`
- **W7: `wasm32-web` RPC:**
  - **Arm:** Wasm `ALNR` + ACR server
  - **Rate/s:** **49,191** (peak 66,577)
  - **Peak RSS:** **2.58 MB** (server)
  - **Speedup:** **1.76x to 1.97x**
  - **Verified checksum:** every answer verified
- **W7: `wasm32-web` RPC:**
  - **Arm:** Node JSON + Node server
  - **Rate/s:** 27.9k to 30.9k
  - **Peak RSS:** 81 to 85 MB (server)
  - **Speedup:** 1.00x
  - **Verified checksum:** every answer verified

W2, W5 and W6 rates are requests or deliveries per second and the speedup is relative to Go. W7 is relative to the matched keep-alive Node JSON arm. W2b uses the same workload and checksum as W2; it has no Go arm because no QUIC library is vendored. Full W5 checksums: 1,000 subscribers `aa6c4cf938acf7d9055661a8ca504781dcfb78cf00f730609e43c7825a4d6078`, 5,000 subscribers `176c4e2198879760b77e7eca1dd9fa3b19f0350f427a99d0bc45e8c596869e0d`.

**Notes on the extended results**:
- **W2** now beats Go by **1.28x** (loaded run) to **1.29x** (quiet run, 41,687 vs. 32,405 req/s) with a 27% lower `p50`, a 17% lower `p99` and **2.64x less memory**. The previous 0.46x gap came from two actor spawns per H2 stream and a per-spawn capture `mmap`; pooled H2 handler workers, a faster Curve25519, a soft nursery limit and a per-connection H2 fast context removed it.
- **W5** uses one real subscriber actor per subscriber on both sides, with brokers split symmetrically in both arms (4 at 1,000 subscribers, 5 at 5,000). At 5,000 subscribers AlienWeb **beats Go (1.02x) with a 44% lower `p99`**; at 1,000 it reaches 0.92x with a 45% lower `p99`. AlienWeb still uses more memory at 5,000 subscribers (1.81x Go), even after sliced commit waits cut 4 KiB `munmap` calls by 81%.
- **W6** reaches 0.92x Go on the loaded run while running real AlienDB transactions and lease-fenced snapshot reads, and 105k to 114k req/s on a 5-run A/B (+29.5% from moving JSON encoding to workers and `db-snap-put-direct`, with 58.4% fewer `clock_gettime` calls), with 30.4% less memory than Go.
- **W7** beats the Node JSON arm by **1.76x to 1.97x** (quiet runs 60,906 to 68,685 req/s) and the Alien server uses **31x+ less memory** than the Node server.
- **W2b** serves the W2 workload over HTTP/3 with an 8.5 to 9.2 MB server peak. It is not directly comparable with W2 (different transport, different client process, separate run).

## Remaining Runtime-Level Gaps

These are measured causes outside the web adapter, recorded so they are fixed in the module that owns the invariant rather than patched around in `lib/web/`:

- **W5, per-actor memory (ACR runtime in `src/`)**: with 1:1 subscriber actors, resident memory grows with attached thread contexts and parked-actor blocks (160.5 MB vs. Go 88.5 MB at 5,000 subscribers). `CdcShardedBroker` spreads publishes across relay shards but measured slower than per-1,024 brokers on this workload, so the benchmark keeps `CdcBroker`.
- **W1 and W8a vs. C, runtime I/O path**: user time is dominated by the ACR read park/wake, scheduler and reactor; a cheaper park/wake and a vDSO clock are open work. W6 also amortizes its lease fence by hand (`lease-cap-valid-local-p`, `lease-refresh`, `lease-advance-async`); a reusable amortized fence in `web.data` is open work.

## Reproduce


```sh
# Core suite: W1, W3, W4 (default and N64), W8a vs. C -O3, Go and Node.js (RUNS defaults to 5)
./build/alien-run --lib-dir lib bench/web/run_web_bench.aln

# 14 popular web stacks: W1, W3, W4, W8a (RUNS defaults to 3)
./build/alien-run --lib-dir lib bench/web/run_stacks_bench.aln

# Extended suite: W2, W5 (1,000 and 5,000 subscribers), W6 vs. Go, and W7 vs. Node.js (RUNS=3 or 5, default 3)
RUNS=3 ./build/alien-run --lib-dir lib bench/web/run_extended_bench.aln

# W7 alone, with every sample: scratch files below the given directory, 3 or 5 runs
./build/alien-run --lib-dir lib bench/web/bench_w7_wasm.aln "${TMPDIR:-/tmp}" 3

# W2b: HTTP/3 + QUIC (default 3 runs, 16 lanes, 128 calls per lane)
./build/alien --acr --strict-types -O2 --lib-dir lib --file bench/web/bench_w2b_h3.aln --out-elf /tmp/w2b
/tmp/w2b

# CPU, syscall, memory and hotspot profile of AlienWeb vs. C -O3 (perf and strace passes are optional)
./bench/web/profile_web.aln w1 w3 w4 w8a
```

`run_web_bench.aln` needs Go for the load generator; the C and Node.js arms need `gcc` and `node`. `run_extended_bench.aln` needs `/usr/bin/go` for W2, W5 and W6 and `/usr/bin/node` for W7. `bench_w7_wasm.aln` accepts another Node.js program in `NODE_BIN`. `bench_w2b_h3.aln` needs only `build/alien`. Each script prints `[SKIP] <check>: <tool> not found` for a missing tool instead of reporting a pass.

`profile_web.aln` profiles each server in up to three passes, each with a fresh server: `perf stat` with memory and I/O counters from `/proc`, `strace -f -c`, and `perf record`. It accepts `TARGETS`, `PROFILE_SCALE`, `WORK_DIR`, `SKIP_STRACE=1` and `SKIP_PERF_REC=1`; see `--help`. The program exits 1 with the output of the failed program when a build, a server, a load, `perf` or `strace` fails, and when `strace` cannot attach. It never prints a section from a failed pass. A missing `perf` or `strace`, or a `perf` that may not count cycles, only skips its passes.

`WORK_DIR` can hold other files. Links and FIFOs in place of an output are replaced and never followed or opened. A directory there, or a link that cannot be removed, is an error. Files that control a run are in a private directory `run.<id>`, which is removed at the end.

All processes and temporary files of a run are removed when it ends, also after Ctrl-C, `timeout` or `SIGKILL`. The profiler finds processes in `/proc` in two ways:

- By relationship: all descendants of the servers and tools it started, and all members of the sessions that these lead. This includes a process that has cleared its environment, as long as its parent or its session leads back to the run.
- By tag: every process with `ALIEN_WEB_PROFILE_RUN=<id>` in its environment. This includes a daemon that has forked twice and called `setsid`.

A process that has lost both is not found: one that has moved to a new session, whose parent has exited, and that has also removed the tag from its environment before the teardown. Finding it would need a cgroup or a child subreaper, which the profiler does not use.

The three runners share [`web_bench_common.aln`](web_bench_common.aln) and list their settings with `--help`:

- **All three**: `RUNS`, and `WORK_DIR` (parent of a private scratch directory that is always removed; a relative path means the caller's directory).
- **Core and 14-stack suites**: `WORKLOADS` (such as `w1,w8a`) and `TIMEOUT` (seconds per build or load run).
- **Core suite**: `ALIEN_ONLY=1`, `SKIP_C=1`, `SKIP_GO=1`, `SKIP_NODE=1`, and `WORKERS` for AlienWeb and C (Go and Node.js are fixed at 4 workers and skipped otherwise).
- **14-stack suite**: `STACKS` and the `*_BIN` overrides shown above.

A build failure, a server that does not start, a missing or different checksum (HTTP workloads need `ordered_checksum`), or a run in which no server could be measured exits 1. An invalid setting, an empty selection such as `STACKS=,`, or HTTP-only stacks with only `WORKLOADS=w3` exits 2. Servers are stopped through their process tree in `/proc`. When a signal kills the runner or `alien-run`, a watchdog also stops running builds and load generators. [`tests/web/run_web_bench_runners_test.aln`](../../tests/web/run_web_bench_runners_test.aln) covers all of this, and [`tests/web/bench_w7_wasm_test.aln`](../../tests/web/bench_w7_wasm_test.aln) covers W7.
