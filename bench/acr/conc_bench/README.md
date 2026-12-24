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
   - Actor workloads report peak RSS from `/usr/bin/time -f "__VMHWM_KB__=%M"`. HTTP sums per-process `VmHWM` across the server tree. For Node.js cluster, this can count shared pages more than once and combine peaks from different times.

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
  - **Primary Metric:** `req/sec` (secondary: `p50_us`, `p99_us`)
- **`http_ka_varied`:**
  - **Parameters:** as `http_ka`, each request with a unique `X-Request-Id`
  - **Verified Checksum:** `39129600`
  - **Primary Metric:** `req/sec` (secondary: `p50_us`, `p99_us`)

## Current results (median of 7, `W=4`, `91b2476e24`)

Linux x86-64, AMD EPYC Genoa, 166 logical CPUs (GCC 15.2.1, Go 1.27.3, Erlang OTP-26, Node.js 24.19.0, Rust 1.99.1). The stock runner, all six arms and the shared Go load generator inherit one 16-CPU sibling-clean `taskset` mask (`142,66,54,146,148,92,62,130,150,144,134,122,116,64,60,40`). This is the count recorded as `host_cpus` in [results.json](results.json).

Each selected physical core had both SMT siblings >= 97% idle before launch. The runner takes seven consecutive samples per language in a fixed order. Servers share the mask with the load generator. The varied workload also sends more header bytes, so the two modes do not isolate parser caching costs.

All **252 samples** across **36 cells** (median of 7 runs, pinned 16-CPU mask) match their expected checksums with zero failures or skips. The runner saves one elapsed-time median sample per cell (no per-round `med/min` spread is serialized in `results.json`). Reported latency and memory come from that same sample. Alien ACR holds the highest median across all 6 workloads, with a narrow `+2.7%` (`1.03x`) lead over C `epoll` on `http_ka_varied`.

- **Ping-pong:** **53.05 ns/hop** (**2.96x** Go).
- **1,000-actor ring:** **97.87 ns/hop** (**1.87x** Go).
- **50,000-actor fan-out:** **38.48 ms** (**2.77x** Go). C and Rust run 1,000 threads and are not ranked against the 50,000-actor arms.
- **Fan-out peak RSS:** **0.64 KiB/actor** (**4.38x** less peak RSS than Go).
- **Churn:** **0.41 µs/actor** (**1.67x** Node.js by elapsed time).
- **Repeated HTTP:** **519,449.8 req/s** (**#1**: **1.17x** C `epoll` `442,804.9`, **1.30x** Rust `std` `400,703.9`, **2.97x** Go `174,729.4`).
- **Varied HTTP:** **480,604.8 req/s** (narrow `+2.7%` / `1.03x` median lead over C `epoll` `468,027.1`; **1.19x** Rust `std` `403,911.1`, **2.73x** Go `176,330.6`).
- **Latency caveat:** Throughput leads do not imply p50 or p99 leads. C leads p99 on both HTTP workloads; Rust leads p50 on both.

<details>
<summary>Six-language medians (16 pinned CPUs)</summary>

- **`pingpong`**, ns/hop (wall ms):
  - **Alien ACR:** **53.05** (10.61)
  - **Go:** 157.07 (31.41)
  - **Erlang:** 215.93 (43.19)
  - **Node.js:** 198.43 (39.69)
  - **C:** 8,331.81 (1,666.36)
  - **Rust:** 8,621.81 (1,724.36)
- **`ring`**, ns/hop (wall ms):
  - **Alien ACR:** **97.87** (9.78)
  - **Go:** 182.97 (18.30)
  - **Erlang:** 376.72 (37.67)
  - **Node.js:** 343.02 (34.30)
  - **C:** 12,983.05 (1,298.30)
  - **Rust:** 13,907.72 (1,390.77)
- **`fanout`**, wall ms / VmHWM KiB (KiB/actor):
  - **Alien ACR:** **38.48** / 31,872 (0.64)
  - **Go:** 106.68 / 139,584 (2.79)
  - **Erlang:** 277.41 / 196,696 (3.93)
  - **Node.js:** 124.56 / 179,996 (3.60)
  - **C:** 41.50 / 5,316 (5.32), N=1k
  - **Rust:** 49.45 / 9,344 (9.34), N=1k
- **`churn`**, µs/actor (wall ms):
  - **Alien ACR:** **0.41** (4.16)
  - **Go:** 0.96 (9.57)
  - **Erlang:** 3.61 (36.12)
  - **Node.js:** 0.70 (6.97)
  - **C:** 20.77 (207.74)
  - **Rust:** 27.64 (276.37)
- **`http_ka`**, req/s (elapsed ms; p50 / p99 µs):
  - **Alien ACR:** **519,449.8** (24.64; 103.4 / 282.0)
  - **Go:** 174,729.4 (73.26; 279.7 / 1,350.3)
  - **Erlang:** 181,788.3 (70.41; 241.3 / 673.1)
  - **Node.js:** 93,237.4 (137.28; 432.9 / 3,312.3)
  - **C:** 442,804.9 (28.91; 106.7 / 277.2)
  - **Rust:** 400,703.9 (31.94; 55.4 / 1,373.7)
- **`http_ka_varied`**, req/s (elapsed ms; p50 / p99 µs):
  - **Alien ACR:** **480,604.8** (26.63; 106.7 / 468.0)
  - **Go:** 176,330.6 (72.59; 283.7 / 1,351.6)
  - **Erlang:** 177,750.7 (72.01; 338.8 / 786.1)
  - **Node.js:** 93,732.8 (136.56; 448.4 / 2,974.6)
  - **C:** 468,027.1 (27.35; 102.9 / 269.6)
  - **Rust:** 403,911.1 (31.69; 56.7 / 1,415.4)

</details>

### Historical same-host comparison: Wave 11 vs Wave 12F (166-CPU Genoa)

The baseline is the [published Wave 11 `0a13caa9c` scorecard](https://github.com/alienlang/alien/blob/1996793c0/bench/acr/conc_bench/results.json), also on 166-logical-CPU Genoa (superseding the intermediate 192-CPU Wave 12B snapshot, which ran on a different host class and is not directly comparable). These are separate runs, not isolated effects of a single change. Percentages use elapsed time or RSS before rounding, and the recorded `req_per_sec` for HTTP.

<details>
<summary>Wave 11 and Wave 12F comparison</summary>

- **`pingpong` ns/hop:**
  - **Wave 11 (`0a13caa9c`):** 61.42
  - **Wave 12F (`e0b043b07`):** 61.91
  - **Change vs Wave 11:** +0.79%
- **`ring` ns/hop:**
  - **Wave 11 (`0a13caa9c`):** 130.91
  - **Wave 12F (`e0b043b07`):** 126.24
  - **Change vs Wave 11:** -3.56%
- **`ring` VmHWM KiB:**
  - **Wave 11 (`0a13caa9c`):** 17,264
  - **Wave 12F (`e0b043b07`):** 14,608
  - **Change vs Wave 11:** -15.38%
- **`fanout` ms (50k live):**
  - **Wave 11 (`0a13caa9c`):** 84.06
  - **Wave 12F (`e0b043b07`):** 87.66
  - **Change vs Wave 11:** +4.28%
- **`fanout` KiB/actor:**
  - **Wave 11 (`0a13caa9c`):** 1.59
  - **Wave 12F (`e0b043b07`):** 0.88
  - **Change vs Wave 11:** -45.00%
- **`churn` µs/actor:**
  - **Wave 11 (`0a13caa9c`):** 0.51
  - **Wave 12F (`e0b043b07`):** 0.47
  - **Change vs Wave 11:** -7.71%
- **`http_ka` req/s:**
  - **Wave 11 (`0a13caa9c`):** 469,619.2
  - **Wave 12F (`e0b043b07`):** 499,207.7
  - **Change vs Wave 11:** +6.30%
- **`http_ka_varied` req/s:**
  - **Wave 11 (`0a13caa9c`):** 427,213.5
  - **Wave 12F (`e0b043b07`):** 464,270.3
  - **Change vs Wave 11:** +8.67%

</details>

## How to Reproduce

Use a clean checkout of `91b2476e24` with the [native bootstrap compiler](../../../docs/language-intro.md#quickstart) installed. Rebuild the compiler and tools in that checkout rather than reusing another revision's `build/alien`.

```bash
make -j4 compiler NO_CACHE=1 && make -j4 tools

# Select a fresh 16-CPU mask on your host; the recorded run used this mask.
IDLE16=142,66,54,146,148,92,62,130,150,144,134,122,116,64,60,40
command -v taskset >/dev/null && [ "$(taskset -c "$IDLE16" nproc)" = 16 ] || exit 1
RUNS=7 WORKERS=4 UPDATE_BENCH_DOCS=0 OUT_JSON="$(mktemp)" \
  taskset -c "$IDLE16" bash bench/acr/conc_bench/run_conc_bench.sh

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
