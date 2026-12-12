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

## Current results (median of 5, `W=4`, `a3bc8eee5f`)

Linux x86-64, AMD EPYC Genoa, 166 logical CPUs. The stock runner, all six arms and the shared Go load generator inherit one 16-CPU `taskset` mask. This is the count recorded as `host_cpus` in [results.json](results.json).

Each selected CPU was below 5% busy in three consecutive 3-second `/proc/stat` windows before launch. The mask uses one logical CPU per core as reported by Linux. SMT siblings outside the mask were active, so this is not an exclusive-host measurement.

The runner takes five consecutive samples per language in a fixed order. Servers share the mask with the load generator. Rust led both HTTP rows in the [preceding, unpinned 192-CPU run](https://github.com/alienlang/alien/blob/a3bc8eee5f/bench/acr/conc_bench/results.json). Different affinity and host conditions prevent attributing the change in rank to the runtime alone. The varied workload also sends more header bytes, so the two modes do not isolate parser caching costs.

All **180 samples** across **36 cells** match their expected checksums with zero failures or skips. The runner saves one elapsed-time median sample per cell. Reported latency and memory come from that same sample.

- **Ping-pong:** **54.25 ns/hop** (**3.10x** Go).
- **1,000-actor ring:** **120.57 ns/hop** (**1.75x** Go).
- **50,000-actor fan-out:** **40.70 ms** (**2.65x** Go). C and Rust run 1,000 threads and are not ranked against the 50,000-actor arms.
- **Fan-out peak RSS:** **0.69 KiB/actor** (**4.08x** less peak RSS than Go).
- **Churn:** **0.45 µs/actor** (**1.57x** Node.js by elapsed time).
- **Repeated HTTP:** **494,551.4 req/s** (**1.18x** C `epoll`, **1.36x** Rust `std`).
- **Varied HTTP:** **451,124.6 req/s** (**1.17x** C `epoll`, **1.22x** Rust `std`).
- **Latency caveat:** Throughput leads do not imply p50 or p99 leads. C leads p99 on repeated HTTP; Rust leads p50 on both.

<details>
<summary>Six-language medians (16 pinned CPUs)</summary>

- **`pingpong`**, ns/hop (wall ms):
  - **Alien ACR:** **54.25** (10.85)
  - **Go:** 168.29 (33.66)
  - **Erlang:** 234.05 (46.81)
  - **Node.js:** 231.74 (46.35)
  - **C:** 9,175.38 (1,835.08)
  - **Rust:** 9,043.81 (1,808.76)
- **`ring`**, ns/hop (wall ms):
  - **Alien ACR:** **120.57** (12.05)
  - **Go:** 210.73 (21.07)
  - **Erlang:** 400.67 (40.07)
  - **Node.js:** 358.77 (35.88)
  - **C:** 14,896.83 (1,489.68)
  - **Rust:** 17,090.37 (1,709.04)
- **`fanout`**, wall ms / VmHWM KiB (KiB/actor):
  - **Alien ACR:** **40.70** / 34,528 (0.69)
  - **Go:** 108.05 / 140,904 (2.82)
  - **Erlang:** 278.76 / 195,460 (3.91)
  - **Node.js:** 124.99 / 182,620 (3.65)
  - **C:** 42.24 / 7,972 (7.97), N=1k
  - **Rust:** 52.94 / 9,336 (9.34), N=1k
- **`churn`**, µs/actor (wall ms):
  - **Alien ACR:** **0.45** (4.50)
  - **Go:** 1.06 (10.63)
  - **Erlang:** 3.64 (36.42)
  - **Node.js:** 0.71 (7.07)
  - **C:** 24.51 (245.09)
  - **Rust:** 33.05 (330.46)
- **`http_ka`**, req/s (elapsed ms; p50 / p99 µs):
  - **Alien ACR:** **494,551.4** (25.88; 114.4 / 303.6)
  - **Go:** 164,666.5 (77.73; 294.2 / 1,536.0)
  - **Erlang:** 181,148.7 (70.66; 294.6 / 564.5)
  - **Node.js:** 84,123.2 (152.16; 450.4 / 3,077.4)
  - **C:** 418,190.1 (30.61; 107.1 / 290.0)
  - **Rust:** 362,490.4 (35.31; 56.0 / 1,366.9)
- **`http_ka_varied`**, req/s (elapsed ms; p50 / p99 µs):
  - **Alien ACR:** **451,124.6** (28.37; 119.9 / 339.8)
  - **Go:** 166,105.7 (77.06; 293.6 / 1,531.8)
  - **Erlang:** 170,247.4 (75.18; 288.4 / 695.3)
  - **Node.js:** 75,438.5 (169.67; 497.5 / 3,657.5)
  - **C:** 386,060.2 (33.16; 120.7 / 420.2)
  - **Rust:** 369,325.3 (34.66; 65.5 / 1,449.3)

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

Use a clean checkout of `a3bc8eee5f` with the [native bootstrap compiler](../../../docs/language-intro.md#quickstart) installed. Rebuild the compiler and tools in that checkout rather than reusing another revision's `build/alien`.

```bash
make -j4 compiler NO_CACHE=1 && make -j4 tools

# Select a fresh 16-CPU mask on your host; the recorded run used this mask.
IDLE16=13,15,25,31,35,37,45,49,57,61,63,115,131,139,149,155
command -v taskset >/dev/null && [ "$(taskset -c "$IDLE16" nproc)" = 16 ] || exit 1
RUNS=5 WORKERS=4 UPDATE_BENCH_DOCS=0 OUT_JSON="$(mktemp)" \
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
