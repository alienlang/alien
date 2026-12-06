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
   - C pthreads and Rust `std::thread` run `N=1,000` (checksum `500500`) and are explicitly reported as OS-thread limit rather than faked.
5. **Median run & kernel-measured RSS**:
   - Each `(workload, language)` cell reports the median run by `elapsed_ns`. The default is 3 runs; the published run uses 5.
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

## Wave 10 results (median of 5, `W=4`, `9a9203902`)

Linux x86-64, AMD EPYC Genoa, 166 logical CPUs. The standard runner used normal system scheduling, with four Alien server workers and `GOMAXPROCS=8` for the shared HTTP client. A scratch copy added server and client timeouts without changing the timed code. Node.js ran directly. All **180 samples** across **36 cells** matched their expected checksums with zero failures or skips. See [results.json](results.json) for the measured medians.

| Workload | Metric | Alien ACR | Go (`go1.27.3`) | Erlang (`OTP-26`) | Node.js (`v24.19.0`) | C (`pthreads`/`epoll`) | Rust (`std`) |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `pingpong` | ns/hop (wall ms) | **62.01 (12.40)** | 152.25 (30.45) | 212.70 (42.54) | 198.94 (39.79) | 8,555.40 (1,711.08) | 9,410.16 (1,882.03) |
| `ring` | ns/hop (wall ms) | **129.66 (12.96)** | 191.32 (19.13) | 383.65 (38.36) | 377.57 (37.76) | 19,393.75 (1,939.37) | 20,308.47 (2,030.85) |
| `fanout` | wall ms / VmHWM KiB (KiB/actor) | **88.64 / 78,352 (1.57)** | 105.84 / 140,916 (2.82) | 274.57 / 196,720 (3.93) | 120.84 / 181,248 (3.62) | 38.18 / 5,316 (5.32), N=1k | 55.77 / 5,372 (5.37), N=1k |
| `churn` | µs/actor (wall ms) | **0.47 (4.71)** | 0.97 (9.74) | 3.45 (34.55) | 0.67 (6.70) | 24.43 (244.31) | 34.27 (342.69) |
| `http_ka` | req/s (p50 / p99 µs) | 399,065.9 (113.4 / 317.1) | 180,231.1 (263.5 / 1,403.6) | 191,859.0 (181.9 / 569.6) | 100,592.1 (383.2 / 2,299.6) | 425,332.4 (108.9 / 284.9) | **425,553.9 (87.3 / 263.5)** |
| `http_ka_varied` | req/s (p50 / p99 µs) | 340,390.9 (123.2 / 413.8) | 177,047.9 (276.8 / 1,386.7) | 180,681.4 (254.3 / 975.2) | 98,555.3 (397.0 / 2,299.3) | 419,162.1 (111.5 / 298.6) | **525,643.5 (85.6 / 269.5)** |

Alien led the four actor workloads at equal actor counts. Rust had the highest median throughput on both HTTP workloads, with C within 0.06% of Rust on `http_ka`. C and Rust's fan-out timings are not directly comparable with the 50,000-actor arms.

### Before and after: Alien medians

| Metric | Before `2c26103e` | After `9a9203902` | Change vs before |
| --- | ---: | ---: | ---: |
| `pingpong` ns/hop | 70.97 | 62.01 | -12.63% |
| `ring` ns/hop | 121.66 | 129.66 | +6.58% |
| `fanout` ms (50k live) | 76.22 | 88.64 | +16.29% |
| `fanout` KiB/actor | 1.54 | 1.57 | +1.95% |
| `churn` µs/actor | 0.46 | 0.47 | +2.17% |
| `http_ka` req/s | 633,015.4 | 399,065.9 | -36.96% |
| `http_ka_varied` req/s | n/a | 340,390.9 | n/a |

These are cross-run comparisons against the previously committed scorecard (`2c26103e`), measured under different host conditions. In a separate affinity check with the same server and client binaries, sharing four cores roughly halved `http_ka` throughput compared with either disjoint core sets or normal scheduling, so this scorecard uses normal scheduling across disjoint server/client cores.

## How to Reproduce

```bash
# Full 6-language benchmark suite (median of 3 runs, W=4 workers, saves bench/acr/conc_bench/results.json)
./bench/acr/conc_bench/run_conc_bench.sh

# Use the published run count without updating tracked results or charts
RUNS=5 WORKERS=4 UPDATE_BENCH_DOCS=0 OUT_JSON=/tmp/conc-results.json ./bench/acr/conc_bench/run_conc_bench.sh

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
