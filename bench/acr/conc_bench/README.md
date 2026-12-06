# Multi-Language Concurrency & HTTP/1.1 Benchmark Suite

Fair, apples-to-apples comparison of **Alien ACR (`--acr -O2`)** against **Go (`go1.27.3`)**, **Erlang (`BEAM OTP 26`)**, **Node.js (`v24.19.0`)**, **C (`gcc -O2` pthreads/epoll)**, and **Rust (`rustc -O` std)**.

All six implementations build and run with **zero external packages** (language standard libraries and Linux system calls only). Every sample must match the exact checksum for its workload and actor count.

## Methodology & Fairness Guarantees

1. **Zero external dependencies**:
   - Alien ACR: `build/alien --acr -O2 --lib-dir lib` (uses first-party `lib/acr_http.aln`).
   - Go: `go build` (stdlib `net/http`, `net`, `sync`, channels).
   - Erlang: `erlc` + `erl` (OTP stdlib `gen_tcp` with `{packet, http_bin}`, BEAM processes).
   - Node.js: `node` stdlib only (`node:http`, `node:cluster`, Promise-backed async FIFO `Mailbox` actors; zero npm packages).
   - C: `gcc -O2 -pthread` (POSIX pthreads mutex/condvar channels + 4-worker `SO_REUSEPORT` Linux `epoll` HTTP/1.1 server).
   - Rust: `rustc -O` (stdlib `std::thread`, `std::sync::mpsc`, `std::net::TcpListener`).
2. **Same worker budget (`W=4`) where applicable**:
   - Alien ACR: `ALIEN_ACR_WORKERS=4`
   - Go: `GOMAXPROCS=4`
   - Erlang: `erl +S 4:4 +P 1048576`
   - Node.js: one V8 event loop for the async actor workloads, and `node:cluster` with four workers (`SCHED_RR` sharing one port) for both HTTP workloads.
   - C `http_server`: `4` `SO_REUSEPORT` `epoll` worker threads.
   - Rust `http_server`: multi-threaded `std::net` (1 OS thread per accepted connection, since Rust `std` has no built-in M:N runtime or `epoll` wrapper without external crates).
3. **Single shared HTTP/1.1 keep-alive load generator (`http_loadgen.go`)**:
   - Compiled once and run identically (`GOMAXPROCS=8`) against all 6 servers over `127.0.0.1` loopback with `TCP_NODELAY`.
   - Sends HTTP/1.1 keep-alive requests (`GET /bench HTTP/1.1`) across `64` concurrent persistent connections x `200` requests = `12,800` requests, in two workloads: `http_ka` repeats one byte-identical request per connection, and `http_ka_varied` (loadgen argument `vary=1`) gives every request a unique `X-Request-Id` header, so no server can reuse a previous request's parse. Requests are framed before the timed loop in both modes.
   - Verifies `HTTP/1.1 200 OK`, exact `Content-Length: 34`, exact response body `{"ok":true,"service":"conc_bench"}`, and accumulated byte-sum checksum (`39129600`) on every response.
   - Like the static `RESP_200_KA` wires of the C and Rust servers, the Alien handler returns one response map built at startup (every request still runs the router and the handler), and `bench_alien.aln` exports only `xa-cli-main`, so the tree shaker drops the unused HTTPS, TLS and client code of `lib/acr_http.aln` from the binary.
4. **Honest OS-thread reporting on `fanout`**:
   - Alien ACR, Go, Erlang, and Node.js hold `N=50,000` simultaneously live actors/goroutines/processes/async tasks at a barrier, then sum `1..50000` (checksum `1250025000`).
   - C pthreads and Rust `std::thread` run `N=1,000` (checksum `500500`). The OS-limit label identifies this smaller configured workload, not a measured maximum thread count.
5. **Median run & kernel-measured RSS**:
   - Each `(workload, language)` cell reports the median run by `elapsed_ns`. The default is 3 runs; the published run uses 5. The runner checks every sample before selecting the median and saves only the median to JSON.
   - Actor workloads report peak RSS from `/usr/bin/time -f "__VMHWM_KB__=%M"`. HTTP sums `/proc/<pid>/status` `VmHWM` across the server tree (primary and workers for Node.js), excluding any timeout supervisor.

## Workloads & Verified Checksums

| Workload | Parameters | Verified Checksum | Primary Metric |
| --- | --- | ---: | --- |
| `pingpong` | `100,000` rounds (`200,000` hops), 2 actors | `100000` | `ns/hop` (wall `ms`) |
| `ring` | `N=1,000` actors, `M=100` revolutions (`100,000` hops) | `100000` | `ns/hop` (wall `ms`) |
| `fanout` | `N=50,000` live at barrier (`N=1,000` C/Rust OS-limit), sum `1..N` | `1250025000` / `500500` | wall `ms` & `VmHWM` (`KB/actor`) |
| `churn` | `N=10,000` spawn + `(3*id+7)` reply + exit, `batch=64` | `150055000` | `us/actor` (wall `ms`) |
| `http_ka` | `64` clients x `200` keep-alive reqs = `12,800` reqs | `39129600` | `req/sec`, `p50_us`, `p99_us` |
| `http_ka_varied` | as `http_ka`, each request with a unique `X-Request-Id` | `39129600` | `req/sec`, `p50_us`, `p99_us` |

## Wave 11 results (median of 5, `W=4`, `b429e9642`)

Linux x86-64, AMD EPYC Genoa, 166 logical CPUs. The unmodified runner used normal system scheduling without fixed CPU affinity, with four Alien server workers and `GOMAXPROCS=8` for the shared HTTP client. Node.js ran directly via its resolved `process.execPath` binary. All **180 samples** across **36 cells** matched their expected checksums with zero failures or skips. See [results.json](results.json) for the measured medians.

| Workload | Metric | Alien ACR | Go (`go1.27.3`) | Erlang (`OTP-26`) | Node.js (`v24.19.0`) | C (`pthreads`/`epoll`) | Rust (`std`) |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `pingpong` | ns/hop (wall ms) | **61.42** (12.28) | 154.11 (30.82) | 222.35 (44.47) | 196.56 (39.31) | 8,539.55 (1,707.91) | 8,995.69 (1,799.14) |
| `ring` | ns/hop (wall ms) | **130.91** (13.09) | 182.38 (18.24) | 351.60 (35.16) | 333.53 (33.35) | 16,780.43 (1,678.04) | 15,886.08 (1,588.61) |
| `fanout` | wall ms / VmHWM KiB (KiB/actor) | **84.06 / 79,680 (1.59)** | 103.77 / 139,580 (2.79) | 266.26 / 195,428 (3.91) | 111.30 / 182,648 (3.65) | 51.83 / 5,312 (5.31), N=1k | 61.79 / 8,020 (8.02), N=1k |
| `churn` | µs/actor (wall ms) | **0.51** (5.10) | 1.10 (10.99) | 3.32 (33.16) | 0.65 (6.53) | 23.42 (234.21) | 37.83 (378.32) |
| `http_ka` | req/s (p50 / p99 µs) | **469,619.2** (116.6 / 261.6) | 170,647.8 (286.5 / 1,426.8) | 189,979.3 (217.8 / 555.8) | 88,701.2 (440.1 / 2,899.2) | 351,644.0 (121.2 / 339.0) | 459,244.8 (81.8 / 252.3) |
| `http_ka_varied` | req/s (p50 / p99 µs) | 427,213.5 (139.0 / 285.1) | 173,363.5 (282.8 / 1,380.4) | 166,520.3 (296.8 / 587.8) | 96,252.7 (417.3 / 2,731.5) | **451,741.5** (110.1 / 311.1) | 108,615.2 (102.8 / 388.1) |

Alien led all four actor workloads at equal actor counts and had the lowest memory per actor in fan-out. It had the highest throughput on repeated-request HTTP keep-alive; C `epoll` led the unique-request-ID workload. The Rust median sample for `http_ka_varied` included a **109,635.3 µs** maximum request latency; its throughput here should not be read as a general capacity limit. C and Rust's fan-out timings are not directly comparable with the 50,000-actor arms.

### Before and after: Alien medians

| Metric | Wave 10 (`9a9203902`) | Wave 11 (`b429e9642`) | Change vs Wave 10 |
| --- | ---: | ---: | ---: |
| `pingpong` ns/hop | 62.01 | 61.42 | -0.95% |
| `ring` ns/hop | 129.66 | 130.91 | +0.96% |
| `fanout` ms (50k live) | 88.64 | 84.06 | -5.17% |
| `fanout` KiB/actor | 1.57 | 1.59 | +1.69% |
| `churn` µs/actor | 0.47 | 0.51 | +8.25% |
| `http_ka` req/s | 399,065.9 | 469,619.2 | +17.68% |
| `http_ka_varied` req/s | 340,390.9 | 427,213.5 | +25.51% |

Wave 10 values come from the [published `9a9203902` scorecard](https://github.com/yariv/alien/blob/e64a4e0f3/bench/acr/conc_bench/results.json). Both runs used normal scheduling without fixed server/client affinity. These are cross-run differences, not isolated effects of HTTP connection homing or any other individual change. Percent changes use the underlying elapsed time or RSS where available, and the recorded `req_per_sec` for HTTP.

## How to Reproduce

```bash
# Full 6-language benchmark suite (median of 3 runs, W=4 workers, saves bench/acr/conc_bench/results.json)
./bench/acr/conc_bench/run_conc_bench.sh

# Use the published run count without updating tracked results or charts
RUNS=5 WORKERS=4 UPDATE_BENCH_DOCS=0 OUT_JSON="$(mktemp)" ./bench/acr/conc_bench/run_conc_bench.sh

# Syntax check Node.js and runner scripts, and format check the Alien benchmark source
node --check bench/acr/conc_bench/bench_node.js
bash -n bench/acr/conc_bench/run_conc_bench.sh
./build/alien-fmt --check bench/acr/conc_bench/bench_alien.aln
```

## Files

- `bench_alien.aln`: Alien ACR implementation (`--acr --lib-dir lib -O2`, `lib/acr_http.aln`)
- `bench_go.go`: Go stdlib implementation (`net/http`, channels, goroutines)
- `bench_erl.erl`: Erlang/BEAM OTP implementation (processes, `gen_tcp` `{packet, http_bin}`)
- `bench_node.js`: Node.js stdlib implementation (Promise-backed async `Mailbox` actors, `node:http` + `node:cluster` `W=4`)
- `bench_c.c`: C implementation (POSIX pthreads mutex/condvar channels, 4-worker `SO_REUSEPORT` `epoll`)
- `bench_rust.rs`: Rust stdlib implementation (`std::thread`, `mpsc`, multi-threaded `std::net::TcpListener`)
- `http_loadgen.go`: Shared HTTP/1.1 keep-alive load generator used identically against all 6 servers
- `run_conc_bench.sh`: Reproducible runner compiling/checking all 6 languages, verifying checksum parity, printing the Markdown table, and writing `results.json`
- `results.json`: Structured JSON results from the latest full run
