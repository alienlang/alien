# Multi-Language Concurrency & HTTP/1.1 Benchmark Suite

Fair, apples-to-apples comparison of **Alien ACR (`--acr -O2`)** against **Go (`go1.27.3`)**, **Erlang (`BEAM OTP 26`)**, **Node.js (`v24.19.0`)**, **C (`gcc -O2` pthreads/epoll)**, and **Rust (`rustc -O` std)**.

All 6 implementations build and run with **zero external packages** (pure language standard libraries and Linux kernel syscalls only). Every workload enforces bit-for-bit identical checksums across all 6 languages and all runs.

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
   - Node.js: single-threaded V8 event loop for async actor workloads (`pingpong`, `ring`, `fanout`, `churn`, with every `spawnActor` and `Mailbox.recv()` yielding asynchronously via the microtask queue), and `node:cluster` with `W=4` worker processes (`SCHED_RR` sharing one bound port) for `http_ka` (compared with ~34.8k req/s single-process at `WORKERS=1`, 4-worker `node:cluster` reaches 98.1k req/s).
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
5. **Median of 3 & kernel-measured RSS**:
   - Each `(workload, language)` cell runs 3 times and reports the median run by `elapsed_ns`.
   - Peak RSS (`VmHWM`) is measured uniformly via `/usr/bin/time -f "__VMHWM_KB__=%M"` (actor workloads) and `/proc/<pid>/status` `VmHWM` summed across the server process tree (identical to single-PID `VmHWM` for single-process servers, and summing primary + all `W=4` worker processes for Node.js `node:cluster`).

## Workloads & Verified Checksums

| Workload | Parameters | Verified Checksum | Primary Metric |
| --- | --- | ---: | --- |
| `pingpong` | `100,000` rounds (`200,000` hops), 2 actors | `100000` | `ns/hop` (wall `ms`) |
| `ring` | `N=1,000` actors, `M=100` revolutions (`100,000` hops) | `100000` | `ns/hop` (wall `ms`) |
| `fanout` | `N=50,000` live at barrier (`N=1,000` C/Rust OS-limit), sum `1..N` | `1250025000` / `500500` | wall `ms` & `VmHWM` (`KB/actor`) |
| `churn` | `N=10,000` spawn + `(3*id+7)` reply + exit, `batch=64` | `150055000` | `us/actor` (wall `ms`) |
| `http_ka` | `64` clients x `200` keep-alive reqs = `12,800` reqs | `39129600` | `req/sec`, `p50_us`, `p99_us` |
| `http_ka_varied` | as `http_ka`, each request with a unique `X-Request-Id` | `39129600` | `req/sec`, `p50_us`, `p99_us` |

## Latest Measured Results (Median of 3, `W=4`, commit `5b9876b`)

Saved in `bench/acr/conc_bench/results.json`:

| Workload | Metric | Alien ACR | Go (`go1.27.3`) | Erlang (`OTP-26`) | Node.js (`v24.19.0`) | C (`pthreads`/`epoll`) | Rust (`std`) |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `pingpong` (100k rounds / 200k hops) | ns/hop (wall ms) | **94.79** (18.95 ms) | 162.18 (32.44 ms) | 212.75 (42.55 ms) | 206.47 (41.29 ms) | 7756.30 (1551.26 ms) | 8320.13 (1664.03 ms) |
| `ring` (N=1000, M=100 / 100k hops) | ns/hop (wall ms) | **207.10** (20.71 ms) | 218.75 (21.88 ms) | 453.79 (45.38 ms) | 388.17 (38.82 ms) | 15255.66 (1525.57 ms) | 18537.66 (1853.77 ms) |
| `fanout` (barrier live + sum 1..N) | wall ms / VmHWM (KB/actor) | 1655.50 ms / 1391744 KB (27.83 KB/act, N=50k) | 142.63 ms / **138260 KB** (2.77 KB/act, N=50k) | 272.68 ms / 203652 KB (4.07 KB/act, N=50k) | **112.45 ms** / 182588 KB (3.65 KB/act, N=50k) | 54.24 ms / 3988 KB (3.99 KB/act, N=1k OS-limit) | 70.65 ms / 5356 KB (5.36 KB/act, N=1k OS-limit) |
| `churn` (N=10000, batch=64) | us/actor (wall ms) | 3.50 (35.04 ms) | 0.91 (9.06 ms) | 3.32 (33.23 ms) | **0.65** (6.50 ms) | 24.20 (241.97 ms) | 34.72 (347.18 ms) |
| `http_ka` (64x200 = 12,800 reqs) | req/s (p50 / p99 us) | 380465.1 (152.5 / **265.2** us) | 173975.7 (274.9 / 1416.2 us) | 200156.1 (248.9 / 611.2 us) | 98137.0 (392.2 / 2215.5 us) | 418656.3 (113.2 / 298.7 us) | **529023.5** (**105.2** / 300.4 us) |

### Key Highlights (`5b9876b`)

- **`pingpong`**: **94.79 ns/hop** (18.95 ms), **#1 overall**: **1.71x faster than Go**, **2.18x faster than Node.js**, **2.24x faster than Erlang**, **82x to 88x faster than C/Rust**, at **1.35 MB VmHWM** (4x less RSS than Go, 47x less than Erlang, 43x less than Node.js).
- **`ring` (`N=1,000`, 100k hops)**: **207.10 ns/hop** (20.71 ms), **#1 overall**: **1.06x faster than Go**, **1.87x faster than Node.js**, and **2.19x faster than Erlang**.
- **`http_ka` (64x200 keep-alive)**: **380,465.1 req/s** (`p50=152.5 us`, `p99=265.2 us`, the lowest p99 of all six, `7.94 MB` VmHWM), **#1 among managed/actor runtimes**: **3.88x faster than Node.js `node:cluster` (`W=4`)** at **44x less RSS** (`7.9 MB` vs `349.8 MB`), **2.19x faster than Go `net/http`**, and **1.90x faster than Erlang**.
- **`churn` (`N=10,000`, `batch=64`)**: `3.50 us/actor` (`1.35 MB` VmHWM), **6.9x faster than C** and **9.9x faster than Rust**, while keeping full per-actor isolation and monitor exit notices.

### Structural Differences Across Runtimes

- **`fanout` (50k live actors)**: Alien ACR allocates a full guarded 256 KiB demand-paged stack + 128 KiB TC + 64 KiB nursery (`27.83 KB/actor` resident) per actor for hard `PROT_NONE` stack overflow isolation and zero-STW per-actor GC, vs Go's growable 2 KiB segmented/copied stacks (`2.77 KB/actor`), Erlang's 2.5 KiB heap/stack frames (`4.07 KB/actor`), and Node.js V8 heap Promise frames (`3.65 KB/actor`, single-threaded event loop with shared V8 heap).
- **`churn` (`0.65` Node.js / `0.91` Go vs `3.50 us/actor` Alien ACR)**: Node.js schedules lightweight microtask closures on a single-threaded shared V8 heap (no OS/M:N thread handoff and no per-actor stack), and Go's `g` struct shares a global STW heap, whereas Alien ACR and Erlang allocate isolated per-actor heaps/mailboxes with exit monitoring.
- **`http_ka` (`node:cluster` vs single-process `node:http` vs Alien ACR / C / Rust)**: In a separate single-process run, `node:http` (`WORKERS=1`) saturated one V8 event loop at ~34.8k req/s; `node:cluster` (`W=4`) scales to 98.1k req/s across 4 worker processes at 349.8 MB combined cluster VmHWM. C `epoll` and Rust `std::net` bypass actor isolation and per-connection supervision; Alien ACR delivers full M:N actor-per-connection isolation at `380.5k req/s`.
- **Measurement hygiene**: every Node.js arm runs the real interpreter (`process.execPath`), never the `/usr/local/bin/node` telemetry wrapper, whose synchronous `scribe_cat` child would otherwise dominate `/usr/bin/time` peak RSS.

## How to Reproduce

```bash
# Full 6-language benchmark suite (median of 3 runs, W=4 workers, saves bench/acr/conc_bench/results.json)
./bench/acr/conc_bench/run_conc_bench.sh

# Customize run count or worker count
RUNS=5 WORKERS=4 ./bench/acr/conc_bench/run_conc_bench.sh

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
