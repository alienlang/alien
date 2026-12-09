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

- **`pingpong`:**
  - **Parameters:** `100,000` rounds (`200,000` hops), 2 actors
  - **Verified Checksum:** `100000`
  - **Primary Metric:** `ns/hop` (wall `ms`)
- **`ring`:**
  - **Parameters:** `N=1,000` actors, `M=100` revolutions (`100,000` hops)
  - **Verified Checksum:** `100000`
  - **Primary Metric:** `ns/hop` (wall `ms`)
- **`fanout`:**
  - **Parameters:** `N=50,000` live at barrier (`N=1,000` C/Rust OS-limit), sum `1..N`
  - **Verified Checksum:** `1250025000` / `500500`
  - **Primary Metric:** wall `ms` & `VmHWM` (`KB/actor`)
- **`churn`:**
  - **Parameters:** `N=10,000` spawn + `(3*id+7)` reply + exit, `batch=64`
  - **Verified Checksum:** `150055000`
  - **Primary Metric:** `us/actor` (wall `ms`)
- **`http_ka`:**
  - **Parameters:** `64` clients x `200` keep-alive reqs = `12,800` reqs
  - **Verified Checksum:** `39129600`
  - **Primary Metric:** `req/sec`, `p50_us`, `p99_us`
- **`http_ka_varied`:**
  - **Parameters:** as `http_ka`, each request with a unique `X-Request-Id`
  - **Verified Checksum:** `39129600`
  - **Primary Metric:** `req/sec`, `p50_us`, `p99_us`

## Current results (median of 5, `W=4`, `411bbceb3`)

Linux x86-64, AMD EPYC Genoa, 192 logical CPUs (quiet window). The runner used normal system scheduling without fixed CPU affinity, with four Alien server workers and `GOMAXPROCS=8` for the shared HTTP client. Node.js ran directly via its resolved `process.execPath` binary. All **180 samples** across **36 cells** matched their expected checksums with zero failures or skips. [Results JSON](results.json) retains the elapsed-time median sample for each cell.

- **Actors:** Alien leads the primary metric on all four workloads (`pingpong` **70.04 ns/hop**, `ring` **105.11 ns/hop**, `fanout` **34.77 ms**, `churn` **0.45 µs/actor**).
- **Fan-out memory:** Alien uses **0.68 KiB/actor** at 50,000 actors (vs Go `2.77`, Node.js `3.58`, Erlang `4.06 KiB/actor`). C (`39.30 ms`) and Rust (`55.63 ms`) run the configured 1,000-thread workload and are not ranked against the 50,000-actor arms.
- **HTTP/1.1:** On repeated-request `http_ka`, Alien leads all six languages at **663,121.0 req/s** (**1.19x** Rust `556,050.0` and C `epoll` `555,580.6`, **2.83x** Erlang `234,118.1`, **3.31x** Go `200,507.2`, and **5.33x** Node.js `124,534.6`). On unique-request-ID `http_ka_varied`, Alien also leads all six languages at **572,503.0 req/s** (**1.09x** C `epoll` `523,625.2`, **1.19x** Rust `480,357.1`, **2.64x** Erlang `216,863.8`, **2.91x** Go `196,525.1`, and **5.05x** Node.js `113,305.9`).

<details>
<summary>Six-language medians (`411bbceb3`, 192-CPU Genoa)</summary>

- **`pingpong`:**
  - **Metric:** ns/hop (wall ms)
  - **Alien ACR:** **70.04** (14.00)
  - **Go (`go1.27.3`):** 164.55 (32.91)
  - **Erlang (`OTP-26`):** 373.61 (74.72)
  - **Node.js (`v24.19.0`):** 154.26 (30.85)
  - **C (`pthreads`/`epoll`):** 6,374.12 (1,274.82)
  - **Rust (`std`):** 6,873.93 (1,374.79)
- **`ring`:**
  - **Metric:** ns/hop (wall ms)
  - **Alien ACR:** **105.11** (10.51)
  - **Go (`go1.27.3`):** 194.69 (19.47)
  - **Erlang (`OTP-26`):** 528.18 (52.82)
  - **Node.js (`v24.19.0`):** 242.01 (24.20)
  - **C (`pthreads`/`epoll`):** 13,578.66 (1,357.87)
  - **Rust (`std`):** 13,691.27 (1,369.13)
- **`fanout`:**
  - **Metric:** wall ms / VmHWM KiB (KiB/actor)
  - **Alien ACR:** **34.77** / 33,792 (0.68)
  - **Go (`go1.27.3`):** 111.69 / 138,344 (2.77)
  - **Erlang (`OTP-26`):** 268.84 / 202,868 (4.06)
  - **Node.js (`v24.19.0`):** 106.20 / 178,772 (3.58)
  - **C (`pthreads`/`epoll`):** 39.30 / 3,072 (3.07), N=1k
  - **Rust (`std`):** 55.63 / 6,172 (6.17), N=1k
- **`churn`:**
  - **Metric:** µs/actor (wall ms)
  - **Alien ACR:** **0.45** (4.59)
  - **Go (`go1.27.3`):** 0.98 (9.79)
  - **Erlang (`OTP-26`):** 3.52 (35.23)
  - **Node.js (`v24.19.0`):** 0.56 (5.63)
  - **C (`pthreads`/`epoll`):** 23.51 (235.07)
  - **Rust (`std`):** 23.79 (237.87)
- **`http_ka`:**
  - **Metric:** req/s (p50 / p99 µs)
  - **Alien ACR:** **663,121.0** (82.6 / 216.5)
  - **Go (`go1.27.3`):** 200,507.2 (237.1 / 1,265.9)
  - **Erlang (`OTP-26`):** 234,118.1 (196.7 / 480.2)
  - **Node.js (`v24.19.0`):** 124,534.6 (308.9 / 2,205.3)
  - **C (`pthreads`/`epoll`):** 555,580.6 (82.9 / 238.8)
  - **Rust (`std`):** 556,050.0 (61.2 / 230.8)
- **`http_ka_varied`:**
  - **Metric:** req/s (p50 / p99 µs)
  - **Alien ACR:** **572,503.0** (88.7 / 247.8)
  - **Go (`go1.27.3`):** 196,525.1 (238.1 / 1,218.0)
  - **Erlang (`OTP-26`):** 216,863.8 (250.3 / 520.9)
  - **Node.js (`v24.19.0`):** 113,305.9 (351.7 / 2,457.0)
  - **C (`pthreads`/`epoll`):** 523,625.2 (85.9 / 278.5)
  - **Rust (`std`):** 480,357.1 (77.7 / 324.1)

</details>

### Historical same-host comparison: Wave 11 vs Wave 12F (166-CPU Genoa)

The baseline is the [published Wave 11 `b429e9642` scorecard](https://github.com/alienlang/alien/blob/1c997c01c/bench/acr/conc_bench/results.json), also on 166-logical-CPU Genoa (superseding the intermediate 192-CPU Wave 12B snapshot, which ran on a different host class and is not directly comparable). These are separate runs, not isolated effects of a single change. Percentages use elapsed time or RSS before rounding, and the recorded `req_per_sec` for HTTP.

<details>
<summary>Wave 11 and Wave 12F comparison</summary>

- **`pingpong` ns/hop:**
  - **Wave 11 (`b429e9642`):** 61.42
  - **Wave 12F (`d8a53c549`):** 61.91
  - **Change vs Wave 11:** +0.79%
- **`ring` ns/hop:**
  - **Wave 11 (`b429e9642`):** 130.91
  - **Wave 12F (`d8a53c549`):** 126.24
  - **Change vs Wave 11:** -3.56%
- **`ring` VmHWM KiB:**
  - **Wave 11 (`b429e9642`):** 17,264
  - **Wave 12F (`d8a53c549`):** 14,608
  - **Change vs Wave 11:** -15.38%
- **`fanout` ms (50k live):**
  - **Wave 11 (`b429e9642`):** 84.06
  - **Wave 12F (`d8a53c549`):** 87.66
  - **Change vs Wave 11:** +4.28%
- **`fanout` KiB/actor:**
  - **Wave 11 (`b429e9642`):** 1.59
  - **Wave 12F (`d8a53c549`):** 0.88
  - **Change vs Wave 11:** -45.00%
- **`churn` µs/actor:**
  - **Wave 11 (`b429e9642`):** 0.51
  - **Wave 12F (`d8a53c549`):** 0.47
  - **Change vs Wave 11:** -7.71%
- **`http_ka` req/s:**
  - **Wave 11 (`b429e9642`):** 469,619.2
  - **Wave 12F (`d8a53c549`):** 499,207.7
  - **Change vs Wave 11:** +6.30%
- **`http_ka_varied` req/s:**
  - **Wave 11 (`b429e9642`):** 427,213.5
  - **Wave 12F (`d8a53c549`):** 464,270.3
  - **Change vs Wave 11:** +8.67%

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
