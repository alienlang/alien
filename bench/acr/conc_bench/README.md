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

## Current results (median of 5, `W=4`, `6c67009c2`)

Linux x86-64, AMD EPYC Genoa, 192 logical CPUs (quiet window). The runner used normal system scheduling without fixed CPU affinity, with four Alien server workers and `GOMAXPROCS=8` for the shared HTTP client. Node.js ran directly via its resolved `process.execPath` binary. All **180 samples** across **36 cells** matched their expected checksums with zero failures or skips. [Results JSON](results.json) retains the elapsed-time median sample for each cell.

- **Actors:** Alien leads the primary metric on all four workloads at matched actor counts (`pingpong` **70.70 ns/hop**, `ring` **117.67 ns/hop**, `fanout` **91.70 ms**, `churn` **0.46 µs/actor**).
- **Fan-out memory:** Alien uses **0.92 KiB/actor** at 50,000 actors (vs Go `2.77`, Node.js `3.61`, Erlang `3.95 KiB/actor`). C and Rust run the configured 1,000-thread workload and are not ranked against the 50,000-actor arms.
- **HTTP/1.1:** On repeated-request `http_ka`, Alien records **667,584.4 req/s**, a statistical near-tie edging C `epoll` (`665,126.0`, **1.004x**) while leading Rust (**1.23x** `542,062.4`), Erlang (**2.86x** `233,790.2`), Go (**3.23x** `206,971.3`), and Node.js (**4.79x** `139,238.2`). On unique-request-ID `http_ka_varied`, Alien records **597,943.4 req/s** (**1.01x** Rust `594,119.0`, **2.70x-4.64x** Erlang/Go/Node, **0.95x** C `epoll` `629,409.0`).

<details>
<summary>Six-language medians (`6c67009c2`, 192-CPU Genoa)</summary>

| Workload | Metric | Alien ACR | Go (`go1.27.3`) | Erlang (`OTP-26`) | Node.js (`v24.19.0`) | C (`pthreads`/`epoll`) | Rust (`std`) |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `pingpong` | ns/hop (wall ms) | **70.70** (14.14) | 161.79 (32.36) | 373.16 (74.63) | 155.55 (31.11) | 5,879.11 (1,175.82) | 6,476.72 (1,295.34) |
| `ring` | ns/hop (wall ms) | **117.67** (11.76) | 189.88 (18.99) | 583.43 (58.34) | 264.87 (26.49) | 13,873.02 (1,387.30) | 14,110.02 (1,411.00) |
| `fanout` | wall ms / VmHWM KiB (KiB/actor) | **91.70** / 46,080 (0.92) | 114.08 / 138,336 (2.77) | 246.67 / 197,296 (3.95) | 101.37 / 180,468 (3.61) | 39.04 / 3,072 (3.07), N=1k | 52.65 / 6,172 (6.17), N=1k |
| `churn` | µs/actor (wall ms) | **0.46** (4.64) | 0.92 (9.22) | 3.43 (34.30) | 0.54 (5.38) | 23.27 (232.68) | 22.80 (227.99) |
| `http_ka` | req/s (p50 / p99 µs) | **667,584.4** (86.2 / 207.9) | 206,971.3 (232.3 / 1,154.9) | 233,790.2 (255.5 / 480.2) | 139,238.2 (283.0 / 1,613.5) | 665,126.0 (73.6 / 192.3) | 542,062.4 (61.9 / 219.1) |
| `http_ka_varied` | req/s (p50 / p99 µs) | 597,943.4 (92.1 / 229.3) | 202,712.0 (235.7 / 1,087.9) | 221,333.4 (264.4 / 484.0) | 128,834.0 (316.1 / 2,020.2) | **629,409.0** (74.9 / 208.1) | 594,119.0 (63.4 / 280.3) |

</details>

### Historical same-host comparison: Wave 11 vs Wave 12F (166-CPU Genoa)

The baseline is the [published Wave 11 `b429e9642` scorecard](https://github.com/alienlang/alien/blob/1c997c01c/bench/acr/conc_bench/results.json), also on 166-logical-CPU Genoa (superseding the intermediate 192-CPU Wave 12B snapshot, which ran on a different host class and is not directly comparable). These are separate runs, not isolated effects of a single change. Percentages use elapsed time or RSS before rounding, and the recorded `req_per_sec` for HTTP.

<details>
<summary>Wave 11 and Wave 12F comparison</summary>

| Metric | Wave 11 (`b429e9642`) | Wave 12F (`d8a53c549`) | Change vs Wave 11 |
| --- | ---: | ---: | ---: |
| `pingpong` ns/hop | 61.42 | 61.91 | +0.79% |
| `ring` ns/hop | 130.91 | 126.24 | -3.56% |
| `ring` VmHWM KiB | 17,264 | 14,608 | -15.38% |
| `fanout` ms (50k live) | 84.06 | 87.66 | +4.28% |
| `fanout` KiB/actor | 1.59 | 0.88 | -45.00% |
| `churn` µs/actor | 0.51 | 0.47 | -7.71% |
| `http_ka` req/s | 469,619.2 | 499,207.7 | +6.30% |
| `http_ka_varied` req/s | 427,213.5 | 464,270.3 | +8.67% |

</details>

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
