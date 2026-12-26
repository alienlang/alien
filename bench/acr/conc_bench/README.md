# Multi-Language Concurrency & HTTP/1.1 Benchmark Suite

Fair, apples-to-apples comparison of **Alien ACR (`--acr -O2`)** against **Go (`go1.27.4`)**, **Erlang (`BEAM OTP 26`)**, **Node.js (`v24.19.0`)**, **C (`gcc -O2` pthreads/epoll)**, and **Rust (`rustc -O` std)**.

All six implementations build and run with **zero external packages** (language standard libraries and Linux system calls only). Every sample must match the exact checksum for its workload and actor count.

## Methodology & Fairness Guarantees

1. **Zero external dependencies**:
   - Alien ACR: `build/alien --acr -O2 --lib-dir lib` (uses first-party `lib/acr_mods/acr_http.aln`).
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
   - Like the static `RESP_200_KA` wires of the C and Rust servers, the Alien handler returns one response map built at startup (every request still runs the router and the handler), and `bench_alien.aln` exports only `xa-cli-main`, so the tree shaker drops the unused HTTPS, TLS and client code of `lib/acr_mods/acr_http.aln` from the binary.
4. **Honest OS-thread reporting on `fanout`**:
   - Alien ACR, Go, Erlang, and Node.js hold `N=50,000` simultaneously live actors/goroutines/processes/async tasks at a barrier, then sum `1..50000` (checksum `1250025000`).
   - C pthreads and Rust `std::thread` run `N=1,000` (checksum `500500`). The OS-limit label identifies this smaller configured workload, not a measured maximum thread count.
5. **Median run & kernel-measured RSS**:
   - Each `(workload, language)` cell reports the median run by `elapsed_ns`. The default is 3 runs; the published run uses 7. The runner checks every sample before selecting the median and saves only the median to JSON.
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

## Current results (median of 7, `W=4`, [`d8b183b289`](https://github.com/alienlang/alien/commit/d8b183b2893a447981ea72e273dc561c0a68ff4c))

Linux x86-64, AMD EPYC Genoa, 166 logical CPUs (GCC 15.2.1, Go 1.27.4, Erlang OTP-26, Node.js 24.19.0, Rust 1.100.0). The stock runner, all six arms and the shared Go load generator inherit one 16-CPU sibling-clean `taskset` mask spanning two 8-CPU even-numbered blocks (assumed by CPU numbering; guest exposes one shared L3 across `0-165`): `64,66,68,70,72,74,76,78,144,146,148,150,152,154,156,158` with symmetric THP policy (`THP_enabled=1`). One-minute load moved from `17.85` to `16.28` during the run. This mask count (`16`) is recorded as `host_cpus` in [results.json](results.json).

Two 16-CPU captures were taken at [`d8b183b289`](https://github.com/alienlang/alien/commit/d8b183b2893a447981ea72e273dc561c0a68ff4c) on this host: an initial capture pinned to a scattered 16-CPU even-numbered mask across non-adjacent 8-CPU blocks (unarchived mask list; load `21.5`, `6/6 #1` with `http_ka` `486.1k` vs C `377.3k` and Rust `374.8k` [`1.30x`], `http_ka_varied` `418.4k` vs C `415.4k`, rejected due to cross-block penalty and a `vmhwm_kb=0` `/usr/bin/time` quirk on C `pingpong`), and the committed two-block capture above. Relative to the prior `91b2476e24` snapshot, C, Go, and Erlang improved across all workloads, while 4 medians slowed: Rust `http_ka` `-23.5%` (`400.7k -> 306.7k req/s` due to a noisy `35.2 ms` `max_us` outlier), Alien `ring` `+3.4%` (`9.79 -> 10.12 ms`), Alien `churn` `+2.2%` (`4.16 -> 4.26 ms`), and Node `ring` `+0.5%` (`34.30 -> 34.49 ms`). Alien `fanout` peak RSS also rose `+8.3%` (`31,872 -> 34,528 KiB`, `0.64 -> 0.69 KiB/actor`, `4.38x -> 4.08x` vs Go), and several ratios narrowed (`ring` vs Go `1.87x -> 1.73x`, `churn` vs Node `1.67x -> 1.54x`, `churn` vs Go `2.30x -> 1.91x`, `http_ka` vs C `1.17x -> 1.10x`), so changes reflect both compiler/runtime work such as [`f39785182e`](https://github.com/alienlang/alien/commit/f39785182eace49bf20999a33e9cdc64a17de640) / [`da32aefa82`](https://github.com/alienlang/alien/commit/da32aefa82c11a896f394b801b009c887b4ba024) and CPU-mask locality rather than an isolated code-only delta. In unarchived interleaved session probes, pinning both `W=4` server and 8-thread loadgen inside one 8-CPU even-numbered block (`16,18,20,22,24,26,28,30`, 7 rounds) raised both arms to `~607-658k req/s` with Alien leading `http_ka` (`658.2k` vs C `642.9k`, `1.024x`) while C edged Alien on `http_ka_varied` (`606.9k` vs C `619.0k`, `0.980x`); on the two-block 16-CPU mask, a 7-round interleaved check reproduced Alien's lead on both (`1.083x` `http_ka`, `1.133x` `http_ka_varied`), and a 15-round interleaved check measured `1.14x` vs C / `1.45x` vs Rust on `http_ka` and `1.09x` vs C on `http_ka_varied`.

The runner takes seven consecutive samples per language in a fixed order. Servers share the mask with the load generator. The varied workload also sends more header bytes, so the two modes do not isolate parser caching costs.

All **252 samples** across **36 cells** (median of 7 runs, pinned 16-CPU two-block mask) match their expected checksums with zero failures or skips. The runner saves one elapsed-time median sample per cell (no per-round `med/min` spread is serialized in `results.json`). Reported latency and memory come from that same sample. Alien ACR holds the highest median across all 6 workloads (`6/6 #1`).

- **Ping-pong:** **51.92 ns/hop** (**2.97x** Go).
- **1,000-actor ring:** **101.21 ns/hop** (`+3.4%` vs `9.79 ms` prior; **1.73x** Go, down from `1.87x`; peak RSS `13,280 KiB`, `-9.1%` vs `14,608 KiB`).
- **50,000-actor fan-out:** **32.51 ms** (**2.99x** Go). C and Rust run 1,000 threads and are not ranked against the 50,000-actor arms.
- **Fan-out peak RSS:** **0.69 KiB/actor** (`34,528 KiB`, `+8.3%` vs `31,872 KiB` prior; **4.08x** less peak RSS than Go, down from `4.38x`).
- **Churn:** **0.42 us/actor** (`+2.2%` vs `4.16 ms` prior; **1.54x** Node.js vs `1.67x` prior; **1.91x** Go vs `2.30x` prior).
- **Repeated HTTP:** **608,451.6 req/s** (**#1**: **1.10x** C `epoll` `551,078.5` [vs `1.17x` prior], **1.98x** Rust `std` `306,697.2` [inflated by a noisy `35.2 ms` `max_us` outlier on Rust's median sample; representative Alien/Rust ratio is **1.30x** in prior and scattered captures to **1.45x** in a 15-round interleaved check], **2.77x** Erlang `219,650.3`, **2.94x** Go `206,951.1`).
- **Varied HTTP:** **589,777.6 req/s** (**#1**: **1.17x** C `epoll` `502,941.1`, **1.33x** Rust `std` `443,946.0`, **2.84x** Erlang `207,327.1`, **2.91x** Go `202,794.3`).
- **Latency caveat:** Throughput leads do not imply p50 or p99 leads. Alien leads p99 on `http_ka` (`255.8 us` vs C `323.2 us`), C leads p50 on `http_ka` (`83.5 us` vs `91.3 us`) and p99 on `http_ka_varied` (`252.7 us` vs `362.0 us`; Alien p50 `87.4 us` vs C `88.0 us`), and Rust leads p50 on both (`39.3 us` / `46.7 us`).

<details>
<summary>Six-language medians (16 pinned CPUs, two 8-CPU even-numbered blocks)</summary>

- **`pingpong`**, ns/hop (wall ms):
  - **Alien ACR:** **51.92** (10.38)
  - **Go:** 153.97 (30.79)
  - **Erlang:** 214.72 (42.94)
  - **Node.js:** 178.74 (35.75)
  - **C:** 6,702.72 (1,340.54)
  - **Rust:** 6,745.96 (1,349.19)
- **`ring`**, ns/hop (wall ms):
  - **Alien ACR:** **101.21** (10.12)
  - **Go:** 175.17 (17.52)
  - **Erlang:** 332.49 (33.25)
  - **Node.js:** 344.89 (34.49)
  - **C:** 11,520.51 (1,152.05)
  - **Rust:** 11,541.65 (1,154.17)
- **`fanout`**, wall ms / VmHWM KiB (KiB/actor):
  - **Alien ACR:** **32.51** / 34,528 (0.69)
  - **Go:** 97.23 / 140,856 (2.82)
  - **Erlang:** 239.21 / 198,084 (3.96)
  - **Node.js:** 114.68 / 181,308 (3.63)
  - **C:** 36.63 / 6,644 (6.64), N=1k
  - **Rust:** 43.75 / 9,324 (9.32), N=1k
- **`churn`**, us/actor (wall ms):
  - **Alien ACR:** **0.42** (4.25)
  - **Go:** 0.81 (8.12)
  - **Erlang:** 3.06 (30.59)
  - **Node.js:** 0.65 (6.54)
  - **C:** 19.84 (198.45)
  - **Rust:** 22.93 (229.30)
- **`http_ka`**, req/s (elapsed ms; p50 / p99 us):
  - **Alien ACR:** **608,451.6** (21.04; 91.3 / 255.8)
  - **Go:** 206,951.1 (61.85; 225.5 / 1,236.1)
  - **Erlang:** 219,650.3 (58.27; 267.2 / 527.6)
  - **Node.js:** 96,761.4 (132.28; 418.4 / 2,459.0)
  - **C:** 551,078.5 (23.23; 83.5 / 323.2)
  - **Rust:** 306,697.2 (41.73; 39.3 / 1,108.8)
- **`http_ka_varied`**, req/s (elapsed ms; p50 / p99 us):
  - **Alien ACR:** **589,777.6** (21.70; 87.4 / 362.0)
  - **Go:** 202,794.3 (63.12; 240.5 / 1,212.2)
  - **Erlang:** 207,327.1 (61.74; 279.7 / 500.5)
  - **Node.js:** 102,945.9 (124.34; 406.3 / 2,377.0)
  - **C:** 502,941.1 (25.45; 88.0 / 252.7)
  - **Rust:** 443,946.0 (28.83; 46.7 / 1,439.1)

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

Use a clean checkout with the [native bootstrap compiler](../../../docs/language-intro.md#quickstart) installed. Rebuild the compiler and tools in that checkout rather than reusing another revision's `build/alien`. The recorded run used [`d8b183b289`](https://github.com/alienlang/alien/commit/d8b183b2893a447981ea72e273dc561c0a68ff4c), whose runner was a Bash script with the same settings, commands and JSON format.

```bash
make -j4 compiler NO_CACHE=1 && make -j4 tools

# Select a fresh 16-CPU sibling-clean mask across two 8-CPU even-numbered blocks; the recorded run used this mask.
IDLE16=64,66,68,70,72,74,76,78,144,146,148,150,152,154,156,158
command -v taskset >/dev/null && [ "$(taskset -c "$IDLE16" nproc)" = 16 ] || exit 1
RUNS=7 WORKERS=4 UPDATE_BENCH_DOCS=0 OUT_JSON="$(mktemp)" \
  taskset -c "$IDLE16" ./build/alien-run --lib-dir lib bench/acr/conc_bench/run_conc_bench.aln

# Syntax check the Node.js source, format check the Alien sources, and test the runner with stub toolchains
node --check bench/acr/conc_bench/bench_node.js
./build/alien-fmt --check bench/acr/conc_bench/*.aln
./build/alien-run --lib-dir lib tests/regress/conc/conc_bench_runner_test.aln
```

## Files

- `bench_alien.aln`: Alien ACR implementation (`--acr --lib-dir lib -O2`, `lib/acr_mods/acr_http.aln`)
- `bench_go.go`: Go stdlib implementation (`net/http`, channels, goroutines)
- `bench_erl.erl`: Erlang/BEAM OTP implementation (processes, `gen_tcp` `{packet, http_bin}`)
- `bench_node.js`: Node.js stdlib implementation (Promise-backed async `Mailbox` actors, `node:http` + `node:cluster` `W=4`)
- `bench_c.c`: C implementation (POSIX pthreads mutex/condvar channels, 4-worker `SO_REUSEPORT` `epoll`)
- `bench_rust.rs`: Rust stdlib implementation (`std::thread`, `mpsc`, multi-threaded `std::net::TcpListener`)
- `http_loadgen.go`: Shared HTTP/1.1 keep-alive load generator used identically against all 6 servers
- `run_conc_bench.aln`: Reproducible runner compiling/checking all 6 languages, verifying checksum parity, printing a summary list, and writing `results.json` (`--help` lists the settings)
- `conc_bench_core.aln`: Pure part of the runner: settings, workloads, sample checks, medians and report text
- `results.json`: Structured JSON results from the latest full run
