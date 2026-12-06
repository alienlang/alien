# AlienWeb Benchmark Suite (`bench/web/`)

Reproducible head-to-head server benchmarks comparing **AlienWeb (`exp.web`, pure `.aln` on ACR, `--acr --strict-types -O2`)** against hand-written C and Rust baselines and the most popular web stacks in Go, Bun, Node.js, Python and Ruby on matched workloads. Every arm uses `W=4` workers (`ALIEN_ACR_WORKERS=4`, `GOMAXPROCS=4`, 4 cluster, Gunicorn, Uvicorn or Puma workers, 4 C or Rust threads). Response checksums are verified on every run, and a run whose checksum differs from the others fails the suite.

All numbers below come from verified runs on one commit tree: Linux x86-64, AMD EPYC Genoa 192-vCPU host. The core suite reports the median of 5 runs; the 14-stack suite and the extended suite report the median of 3 runs. The core and 14-stack suites are separate runs of the same binaries, so the shared arms differ by run-to-run noise (for example Go W1 is 205k req/s in the core run and 137k req/s in the stacks run).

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

Each cell shows throughput, then `p50` / `p99` latency in microseconds and peak resident memory (`VmHWM`, summed over processes for Node.js).

| Workload | AlienWeb (`--acr -O2`) | C (`gcc -O3` `epoll`) | Go `1.27` (`net/http`) | Node.js `v24` (`cluster` x 4) |
| --- | ---: | ---: | ---: | ---: |
| **W1: Dynamic JSON API** (req/s) | **468,606** (`112.0` / `332.4`, `4,712 KiB`) | 476,549 (`88.3` / `344.8`, `2,748 KiB`) | 205,364 (`222.2` / `1,321.8`, `23,000 KiB`) | 107,260 (`438.9` / `1,894.2`, `403,752 KiB`) |
| **W3: Binary RPC `ALNR` v1** (RPC/s) | **564,220** (`47.7` / `130.2`, `3,464 KiB`) | 590,744 (`40.0` / `113.7`, `2,568 KiB`) | 495,391 (`58.9` / `150.1`, `13,920 KiB`) | 328,144 (`75.5` / `321.2`, `361,716 KiB`) |
| **W4: SSR HTML, default 16 KiB nursery** (pages/s) | 77,635 (`280.4` / `748.8`, `3,464 KiB`) | 87,709 (`198.2` / `795.9`, `2,700 KiB`) | 6,487 (`3,978.6` / `14,322.4`, `22,748 KiB`) | 19,598 (`1,212.1` / `4,235.9`, `400,720 KiB`) |
| **W4: SSR HTML, `N64` (64 KiB nursery)** (pages/s) | **103,747** (`246.7` / `763.3`, `5,076 KiB`) | 87,709 | 6,487 | 19,598 |
| **W8a: HTTP + 10k In-Memory KV** (req/s) | **496,360** (`98.4` / `366.7`, `6,156 KiB`) | 564,274 (`78.5` / `234.4`, `2,756 KiB`) | 241,271 (`205.1` / `1,022.8`, `23,048 KiB`) | 117,327 (`366.2` / `1,768.4`, `412,600 KiB`) |

### Speedup ratios (AlienWeb throughput / baseline throughput)

| Workload | vs. C `-O3` | vs. Go 1.27 | vs. Node.js v24 | Peak memory vs. Go / Node.js |
| --- | ---: | ---: | ---: | ---: |
| W1 | 0.98x | **2.28x** | **4.37x** | 4.9x / 86x lower |
| W3 | 0.96x | **1.14x** | **1.72x** | 4.0x / 104x lower |
| W4 (default) | 0.89x | **11.97x** | **3.96x** | 6.6x / 116x lower |
| W4 (`N64`) | **1.18x** | **15.99x** | **5.29x** | 4.5x / 79x lower |
| W8a | 0.88x | **2.06x** | **4.23x** | 3.7x / 67x lower |

### Checksums (identical in every run)

| Workload | Checksum | Arms |
| --- | --- | --- |
| W1 | `9d384daea609491a` | All arms |
| W3 | `5b902f80` | All arms |
| W4 | `7eb03ff397c1fd40` | AlienWeb (default and `N64`), C, Node.js |
| W4 (Go) | `3f4ec3b52cc7f440` | Go `html/template` spells quotes as `&#34;` / `&#39;` instead of `&quot;` / `&#x27;`; checked for run-to-run determinism |
| W8a | `23199743cb0209d8` | All arms |

**Highlights**:
- Beats **Go 1.27** on every core workload (**2.28x** W1, **1.14x** W3, **11.97x** / **15.99x** W4, **2.06x** W8a) with 3.7x to 6.6x lower peak memory.
- Beats **Node.js v24** on every core workload (**4.37x** W1, **1.72x** W3, **3.96x** / **5.29x** W4, **4.23x** W8a) with 67x to 116x lower summed peak memory.
- Beats hand-written **C `-O3`** on **W4 with a 64 KiB nursery** (**1.18x**, with a lower `p99`), and reaches **98%** of C on W1 (with a lower `p99`), **96%** on W3, **89%** on default-nursery W4 and **88%** on W8a. C keeps the lowest memory and `p50` latency everywhere.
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

Each cell is the median throughput; the last column is the summed peak `VmHWM` of the whole process tree on W1.

| Stack | W1 JSON (req/s) | W3 `ALNR` RPC (RPC/s) | W4 SSR HTML (pages/s) | W8a HTTP + KV (req/s) | W1 peak RSS |
| --- | ---: | ---: | ---: | ---: | ---: |
| **AlienWeb-O2** | **490,435** | **585,932** | **84,108** | **509,274** | **4.5 MiB** |
| C `-O3` | 513,912 | 554,185 | 79,296 | 577,939 | 2.7 MiB |
| Rust `-O3` | 414,846 | 592,574 | 98,104 | 596,359 | 3.6 MiB |
| Bun 1.3.11 | 247,253 | 385,272 | 28,413 | 292,744 | 245 MiB |
| Go 1.27 | 136,564 | 503,006 | 6,381 | 233,610 | 22.5 MiB |
| Node.js v24 raw | 110,136 | 257,413 | 19,115 | 101,994 | 395 MiB |
| Node.js v24 + Fastify 5 | 132,028 | | 16,458 | 120,965 | 436 MiB |
| Node.js v24 + Express 5 | 80,037 | | 16,588 | 107,083 | 398 MiB |
| Python aiohttp | 75,887 | | 5,177 | 91,900 | 165 MiB |
| Python FastAPI + Uvicorn | 12,356 | | 2,461 | 16,231 | 228 MiB |
| Python Flask + Gunicorn | 2,774 | | 1,129 | 3,297 | 139 MiB |
| Python Django + Gunicorn | 2,187 | | 330 | 2,106 | 159 MiB |
| Ruby 3.4 + YJIT, Puma + Rack | 39,112 | | 10,251 | 41,963 | 141 MiB |
| Ruby 3.4 + YJIT, Puma + Sinatra | 15,876 | | 7,273 | 20,889 | 187 MiB |

### AlienWeb speedup (AlienWeb throughput / stack throughput)

| Stack | W1 | W3 | W4 | W8a |
| --- | ---: | ---: | ---: | ---: |
| C `-O3` | 0.95x | **1.06x** | **1.06x** | 0.88x |
| Rust `-O3` | **1.18x** | 0.99x | 0.86x | 0.85x |
| Bun 1.3.11 | **1.98x** | **1.52x** | **2.96x** | **1.74x** |
| Go 1.27 | **3.59x** | **1.16x** | **13.18x** | **2.18x** |
| Node.js v24 raw | **4.45x** | **2.28x** | **4.40x** | **4.99x** |
| Fastify 5 | **3.71x** | | **5.11x** | **4.21x** |
| Express 5 | **6.13x** | | **5.07x** | **4.76x** |
| Python aiohttp | **6.46x** | | **16.25x** | **5.54x** |
| Python FastAPI + Uvicorn | **39.7x** | | **34.2x** | **31.4x** |
| Python Flask + Gunicorn | **177x** | | **74.5x** | **154x** |
| Python Django + Gunicorn | **224x** | | **255x** | **242x** |
| Ruby Puma + Rack | **12.5x** | | **8.21x** | **12.1x** |
| Ruby Puma + Sinatra | **30.9x** | | **11.6x** | **24.4x** |

### Notes and caveats

- **`W=4` parity**: every stack runs exactly four workers (threads for C and Rust, ACR workers for AlienWeb, `GOMAXPROCS=4` for Go, four OS processes for Bun, Node.js, Python and Ruby; each Puma worker also runs its own 8 to 24 thread pool) behind one loopback port, driven by the same [`loadgen.go`](loadgen.go) budgets. Frameworks run in production mode with access logging off.
- **W3 arms**: the binary `ALNR` v1 RPC is a raw-TCP protocol, so only the six stacks with a raw socket server (AlienWeb, C, Rust, Go, Bun, Node.js) run it. Frameworks are HTTP-only and are left blank, not skipped silently.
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

## Extended Results (median of 3 runs)

| Workload | Arm | Rate/s | `p50` (us) | `p99` (us) | Peak RSS (KiB) | Speedup | Verified checksum |
| --- | --- | ---: | ---: | ---: | ---: | ---: | --- |
| **W2: TLS 1.3 + H2 JSON** | AlienWeb | 11,928 | 1,314.7 | 2,651.7 | 9,936 | 0.46x | `b20edaed5236ae10` |
| | Go 1.27 | **26,084** | 465.4 | 1,594.8 | 14,716 | 1.00x | `b20edaed5236ae10` |
| **W2b: HTTP/3 + QUIC JSON** | AlienWeb `h3_server` | **14,515** | 1,074.2 | 1,680.7 | 11,208 | no Go arm | `b20edaed5236ae10` |
| **W5: Live CDC, 1,000 subs (1:1)** | AlienWeb | 471,299 | 1,001 | **2,542** | 45,176 | 0.86x | `aa6c4cf938acf7d9055661a8ca504781dcfb78cf00f730609e43c7825a4d6078` |
| | Go 1.27 | **547,395** | 732 | 3,146 | 19,496 | 1.00x | same |
| **W5: Live CDC, 5,000 subs (1:1)** | AlienWeb | 509,763 | 4,202 | **10,877** | 158,984 | 0.69x | `176c4e2198879760b77e7eca1dd9fa3b19f0350f427a99d0bc45e8c596869e0d` |
| | Go 1.27 | **739,179** | 2,751 | 15,440 | 90,816 | 1.00x | same |
| **W6: AlienWeb + AlienDB MVCC** | AlienWeb | 87,099 | 139.4 | 901.0 | **9,728** | 0.91x | `604b54657b80246a` |
| | Go 1.27 | **95,478** | 116.8 | 895.8 | 14,332 | 1.00x | `604b54657b80246a` |
| **W7: `wasm32-web` RPC** | Wasm `ALNR` + ACR server | **35,563** | **418** | **1,144** | **2,692** (server) | **2.20x** | 9,600 answers verified |
| | Node JSON + Node server | 16,129 | 854 | 2,816 | 85,596 (server) | 1.00x | 9,600 answers verified |

W2, W5 and W6 rates are requests or deliveries per second and the speedup is relative to Go. W7 is relative to the Node JSON arm. W2b is the median of three 3-run sets (set medians 14,463, 14,515 and 14,824 req/s, every sample with checksum `b20edaed5236ae10`, the same as W2); it has no Go arm because no QUIC library is vendored. W7 per-run SHA-256 checksums (input order) agree between arms on all 3 runs: `323895e3...fc6a47`, `c94ef29b...7a8633`, `878c89da...51d6`.

W7 artifact sizes: `wasm32-web` client `447,846` bytes (`153,681` gzipped), JS bridge `17,019` bytes, native ACR server ELF `1,522,984` bytes.

**Notes on the extended results**:
- **W7** beats the Node JSON arm by **2.20x** with half the `p50` and 2.5x lower `p99`, and the Alien server peaks at **31.8x less memory** than the Node server (2,692 KiB vs. 85,596 KiB). The Wasm arm was faster in all 3 paired runs (28.9k / 35.6k / 41.6k vs. 15.8k / 16.1k / 16.2k req/s).
- **W2b** serves the W2 workload over HTTP/3 at 14.5k req/s with an 11,208 KiB server peak. It is not directly comparable with W2 (different transport, different client process, separate run).
- **W5** uses one real subscriber actor per subscriber on both sides. AlienWeb has a lower `p99` than Go at both sizes but lower throughput (0.86x and 0.69x) and more memory (2.3x and 1.75x Go): each attached ACR thread context keeps tens of KB resident.
- **W6** reaches 0.91x Go with 1.47x lower peak memory while running real AlienDB transactions and lease-fenced snapshot reads; `p99` is at parity.
- **W2** reaches 0.46x Go. The measured cause is in the ACR runtime and `acr_h2`, below, not in `lib/exp/web/`.

## Remaining Runtime-Level Gaps

These are measured causes outside the web adapter, recorded so they are fixed in the module that owns the invariant rather than patched around in `lib/exp/web/`:

- **W2 (TLS 1.3 + H2), per-spawn capture `mmap` plus two spawns per H2 stream**: `strace -k` attributes almost every per-request `mmap`/`munmap` to `spawn-srv-handler` in [`lib/acr_h2.aln`](../../lib/acr_h2.aln), which spawns a watcher actor that spawns and monitors the handler actor (2 spawns per stream). Each spawn of a heap closure goes through `rt_w2p_copy_capture` in `src/xa_air_rt_w2_par.aln`, which maps a scratch area sized by the spawner's whole heap (64 to 160 KiB for the H2 coordinator) and frees it with two `munmap`s, so every request pays about 2.1 `mmap` and 4.2 `munmap` calls, each `munmap` a TLB shootdown across all workers (85.7% of server CPU was kernel time). An uncommitted prototype that runs the handler inline in the coordinator under `xa-try` reached about 1.5x Go on the same host. The fixes belong in the runtime (a reusable per-worker capture scratch) and in `acr_h2` (an inline or pooled handler mode); HEADERS and DATA frames are already coalesced into one write.
- **W5, per-actor memory and fan-out cost (ACR runtime in `src/`)**: with 1:1 subscriber actors, resident memory grows with attached thread contexts and parked-actor blocks, and fan-out throughput is bounded by per-message wake cost. `CdcShardedBroker` spreads publishes across relay shards but measured slower than per-1,024 brokers on this workload, so the benchmark keeps `CdcBroker`.
- **W6 and W1/W8a, runtime I/O path and clock**: user time is dominated by the ACR read park/wake, scheduler and reactor, and the server makes about 1.26 `clock_gettime` syscalls per request without a vDSO clock. A cheaper park/wake, a cached or vDSO clock and a reusable amortized lease fence in `exp.web.data` (the W6 benchmark amortizes it by hand with `lease-cap-valid-local-p`, `lease-refresh` and `lease-advance-async`) are open work.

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
