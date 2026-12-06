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

## Wave 11 results (median of 5, `W=4`, `9247f4b86`)

Linux x86-64, AMD EPYC Genoa, 192 logical CPUs (quiet window, load `< 25%` of host capacity). The standard runner used normal system scheduling, with four Alien server workers and `GOMAXPROCS=8` for the shared HTTP client. Node.js ran directly via its resolved `process.execPath` binary. All **180 samples** across **36 cells** matched their expected checksums with zero failures or skips. See [results.json](results.json) for the measured medians.

| Workload | Metric | Alien ACR | Go (`go1.27.3`) | Erlang (`OTP-26`) | Node.js (`v24.19.0`) | C (`pthreads`/`epoll`) | Rust (`std`) |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `pingpong` | ns/hop (wall ms) | **70.89 (14.17)** | 163.72 (32.74) | 372.46 (74.49) | 157.17 (31.43) | 6,763.33 (1,352.67) | 6,506.57 (1,301.31) |
| `ring` | ns/hop (wall ms) | **132.72 (13.27)** | 192.46 (19.25) | 523.87 (52.39) | 241.99 (24.20) | 13,690.26 (1,369.03) | 14,173.18 (1,417.32) |
| `fanout` | wall ms / VmHWM KiB (KiB/actor) | **81.37 / 78,336 (1.57)** | 102.05 / 138,316 (2.77) | 252.91 / 205,968 (4.12) | 95.64 / 180,332 (3.61) | 39.50 / 3,072 (3.07), N=1k | 52.17 / 6,160 (6.16), N=1k |
| `churn` | µs/actor (wall ms) | **0.46 (4.65)** | 0.96 (9.62) | 3.80 (38.00) | 0.86 (8.63) | 21.13 (211.27) | 22.50 (225.04) |
| `http_ka` | req/s (p50 / p99 µs) | 472,136.7 (92.8 / 340.0) | 209,357.2 (227.5 / 1,159.4) | 235,666.5 (243.3 / 446.3) | 123,984.2 (346.2 / 2,092.2) | **577,273.0 (75.6 / 222.0)** | 391,190.9 (61.5 / 228.3) |
| `http_ka_varied` | req/s (p50 / p99 µs) | 420,885.2 (100.1 / 331.9) | 192,608.4 (247.5 / 1,253.7) | 207,886.6 (215.3 / 611.4) | 128,638.1 (313.2 / 2,063.7) | **593,122.6 (75.7 / 252.6)** | 450,494.8 (63.5 / 236.7) |

Alien led all four actor workloads at equal actor counts (and held the lowest memory per actor at `1.57 KiB/actor`), beat Rust (`1.21x`), Erlang (`2.00x`), Go (`2.26x`), and Node.js (`3.81x`) on `http_ka`, and beat Erlang (`2.02x`), Go (`2.19x`), and Node.js (`3.27x`) on `http_ka_varied`, trailing only C `epoll` (and Rust on `http_ka_varied`). C and Rust's fan-out timings are not directly comparable with the 50,000-actor arms.

### Before and after: Alien medians

| Metric | Wave 10 (`9a9203902`) | Wave 11 (`9247f4b86`) | Change vs Wave 10 |
| --- | ---: | ---: | ---: |
| `pingpong` ns/hop | 62.01 | 70.89 | +14.32% |
| `ring` ns/hop | 129.66 | 132.72 | +2.36% |
| `fanout` ms (50k live) | 88.64 | 81.37 | -8.20% |
| `fanout` KiB/actor | 1.57 | 1.57 | 0.00% |
| `churn` µs/actor | 0.47 | 0.46 | -2.13% |
| `http_ka` req/s | 399,065.9 | 472,136.7 | +18.31% |
| `http_ka_varied` req/s | 340,390.9 | 420,885.2 | +23.65% |

These are cross-run comparisons against the previously committed Wave 10 scorecard (`9a9203902`). In a separate affinity check with the same server and client binaries, sharing four cores roughly halved `http_ka` throughput compared with either disjoint core sets or normal scheduling, so this scorecard uses normal scheduling across disjoint server/client cores.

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
