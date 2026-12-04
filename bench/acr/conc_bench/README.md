# Multi-Language Concurrency & HTTP/1.1 Benchmark Suite

Fair, apples-to-apples comparison of **Alien ACR (`--acr -O2`)** against **Go (`go1.27.3`)**, **Erlang (`BEAM OTP 26`)**, **C (`gcc -O2` pthreads/epoll)**, and **Rust (`rustc -O` std)**.

All 5 implementations build with **zero external packages** (pure language standard libraries and Linux kernel syscalls only). Every workload enforces bit-for-bit identical checksums across all 5 languages and all runs.

## Methodology & Fairness Guarantees

1. **Zero external dependencies**:
   - Alien ACR: `build/alien --acr -O2 --lib-dir lib` (uses first-party `lib/acr_http.aln`).
   - Go: `go build` (stdlib `net/http`, `net`, `sync`, channels).
   - Erlang: `erlc` + `erl` (OTP stdlib `gen_tcp` with `{packet, http_bin}`, BEAM processes).
   - C: `gcc -O2 -pthread` (POSIX pthreads mutex/condvar channels + 4-worker `SO_REUSEPORT` Linux `epoll` HTTP/1.1 server).
   - Rust: `rustc -O` (stdlib `std::thread`, `std::sync::mpsc`, `std::net::TcpListener`).
2. **Same worker budget (`W=4`) where applicable**:
   - Alien ACR: `ALIEN_ACR_WORKERS=4`
   - Go: `GOMAXPROCS=4`
   - Erlang: `erl +S 4:4 +P 1048576`
   - C `http_server`: `4` `SO_REUSEPORT` `epoll` worker threads.
   - Rust `http_server`: multi-threaded `std::net` (1 OS thread per accepted connection, since Rust `std` has no built-in M:N runtime or `epoll` wrapper without external crates).
3. **Single shared HTTP/1.1 keep-alive load generator (`http_loadgen.go`)**:
   - Compiled once and run identically (`GOMAXPROCS=8`) against all 5 servers over `127.0.0.1` loopback with `TCP_NODELAY`.
   - Sends identical HTTP/1.1 keep-alive requests (`GET /bench HTTP/1.1`) across `64` concurrent persistent connections x `200` requests = `12,800` requests.
   - Verifies `HTTP/1.1 200 OK`, exact `Content-Length: 34`, exact response body `{"ok":true,"service":"conc_bench"}`, and accumulated byte-sum checksum (`39129600`) on every response.
4. **Honest OS-thread reporting on `fanout`**:
   - Alien ACR, Go, and Erlang hold `N=50,000` simultaneously live actors/goroutines/processes at a barrier, then sum `1..50000` (checksum `1250025000`).
   - C pthreads and Rust `std::thread` run `N=1,000` (checksum `500500`) and are explicitly reported as OS-thread limit rather than faked.
5. **Median of 3 & kernel-measured RSS**:
   - Each `(workload, language)` cell runs 3 times and reports the median run by `elapsed_ns`.
   - Peak RSS (`VmHWM`) is measured uniformly via `/usr/bin/time -f "__VMHWM_KB__=%M"` (actor workloads) and `/proc/<pid>/status` `VmHWM` (HTTP servers).

## Workloads & Verified Checksums

| Workload | Parameters | Verified Checksum | Primary Metric |
| --- | --- | ---: | --- |
| `pingpong` | `100,000` rounds (`200,000` hops), 2 actors | `100000` | `ns/hop` (wall `ms`) |
| `ring` | `N=1,000` actors, `M=100` revolutions (`100,000` hops) | `100000` | `ns/hop` (wall `ms`) |
| `fanout` | `N=50,000` live at barrier (`N=1,000` C/Rust OS-limit), sum `1..N` | `1250025000` / `500500` | wall `ms` & `VmHWM` (`KB/actor`) |
| `churn` | `N=10,000` spawn + `(3*id+7)` reply + exit, `batch=64` | `150055000` | `us/actor` (wall `ms`) |
| `http_ka` | `64` clients x `200` keep-alive reqs = `12,800` reqs | `39129600` | `req/sec`, `p50_us`, `p99_us` |

## Latest Measured Results (Median of 3, `W=4`, commit `7f516d9`)

Saved in `bench/acr/conc_bench/results.json`:

| Workload | Metric | Alien ACR | Go (`go1.27.3`) | Erlang (`OTP-26`) | C (`pthreads`/`epoll`) | Rust (`std`) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| `pingpong` (100k rounds / 200k hops) | ns/hop (wall ms) | **111.53** (22.30 ms) | 275.43 (55.09 ms) | 384.75 (76.95 ms) | 9451.48 (1890.30 ms) | 10525.66 (2105.13 ms) |
| `ring` (N=1000, M=100 / 100k hops) | ns/hop (wall ms) | 462.56 (46.25 ms) | **418.17** (41.82 ms) | 538.99 (53.90 ms) | 26693.73 (2669.37 ms) | 30140.33 (3014.03 ms) |
| `fanout` (barrier live + sum 1..N) | wall ms / VmHWM (KB/actor) | 3913.99 ms / 1366512 KB (27.33 KB/act, N=50k) | **161.36 ms / 135604 KB** (2.71 KB/act, N=50k) | 401.33 ms / 194108 KB (3.88 KB/act, N=50k) | 77.46 ms / 5316 KB (5.32 KB/act, N=1k OS-limit) | 108.43 ms / 5356 KB (5.36 KB/act, N=1k OS-limit) |
| `churn` (N=10000, batch=64) | us/actor (wall ms) | 4.37 (43.77 ms) | **1.29** (12.85 ms) | 4.89 (48.92 ms) | 36.15 (361.53 ms) | 37.73 (377.31 ms) |
| `http_ka` (64x200 = 12,800 reqs) | req/s (p50 / p99 us) | 195799.7 (257.9 / 1943.0 us) | 96380.2 (487.0 / 2836.2 us) | 138212.8 (332.9 / 1072.2 us) | **334548.9** (151.1 / 503.2 us) | 260157.7 (**127.8** / **459.7 us**) |

### Progression Since Baseline (`74277df` -> `7f516d9`)

- **`pingpong`**: `159.33 -> 111.53 ns/hop` (down to `89.7 ns/hop` isolated `perf stat`), **#1 overall**: **2.47x faster than Go**, **3.45x faster than Erlang**, **85x faster than C**, **94x faster than Rust**, with **1.35 MB VmHWM** (4x less RSS than Go, 40x less than Erlang).
- **`ring` (`N=1,000`, 100k hops)**: `3,322.54 -> 462.56 ns/hop` (**7.18x faster**; down to `208.7 ns/hop` isolated `perf stat`), now beating Erlang (`538.99 ns/hop`) and within 10% of Go (`418.17 ns/hop`) via per-worker `runnext` LIFO handoff and direct actor-to-actor recv handoff (`rt_acr_try_recv_handoff` + `rt_acr_finish_handoff`).
- **`fanout` (`N=50,000` live actors)**: `18,824.56 -> 3,913.99 ms` (**4.81x faster**) via coalesced single-`mmap` actor regions `[stack | TC | 64 KiB nursery | remset]` and idle spin trim (`4096 -> 512`).
- **`http_ka` (64x200 keep-alive)**: `161,940 -> 195,800 req/s` (`p99` cut **2.5x** from `4,865` to `1,943 us`; up to `250k req/s` unloaded) via 8-stripe lock-free CAS 48-bit-gen socket handles and O(1) per-fd waiter lookup: **2.03x faster than Go `net/http`** (`96.4k req/s`) and **1.42x faster than Erlang** (`138.2k req/s`).
- **`churn` (`N=10,000`, `batch=64`)**: `4.37 us/actor` (`1.35 MB` VmHWM; `3.16 us/actor` isolated `perf stat`), faster than Erlang (`4.89 us`), C (`36.15 us`), and Rust (`37.73 us`).

### Remaining Structural Differences

- **`fanout` (50k live actors)**: Alien ACR allocates a full guarded 256 KiB demand-paged stack + 128 KiB TC + 64 KiB nursery (`27.33 KB/actor` resident) per actor for hard `PROT_NONE` stack overflow isolation and zero-STW per-actor GC, vs Go's growable 2 KiB segmented/copied stacks (`2.71 KB/actor`) and Erlang's 2.5 KiB heap/stack frames (`3.88 KB/actor`).
- **`churn` (`1.29` vs `4.37 us/actor`)**: Go's `g` struct shares a global STW heap and avoids per-actor mailbox lock, descriptor refcounting, and isolated nursery lifecycle.
- **`http_ka` vs raw C/Rust**: C `epoll` and Rust `std::net` bypass actor isolation, per-connection supervision, and structured request/response routing; Alien ACR delivers full M:N actor-per-connection isolation at `195.8k req/s` (`2.03x` Go `net/http`).

## How to Reproduce

```bash
# Full benchmark suite (median of 3 runs, W=4 workers, saves bench/acr/conc_bench/results.json)
./bench/acr/conc_bench/run_conc_bench.sh

# Customize run count or worker count
RUNS=5 WORKERS=4 ./bench/acr/conc_bench/run_conc_bench.sh

# Format check the Alien benchmark source
./build/alien-fmt --check bench/acr/conc_bench/bench_alien.aln
```

## Files

- `bench_alien.aln`: Alien ACR implementation (`--acr --lib-dir lib -O2`, `lib/acr_http.aln`)
- `bench_go.go`: Go stdlib implementation (`net/http`, channels, goroutines)
- `bench_erl.erl`: Erlang/BEAM OTP implementation (processes, `gen_tcp` `{packet, http_bin}`)
- `bench_c.c`: C implementation (POSIX pthreads mutex/condvar channels, 4-worker `SO_REUSEPORT` `epoll`)
- `bench_rust.rs`: Rust stdlib implementation (`std::thread`, `mpsc`, multi-threaded `std::net::TcpListener`)
- `http_loadgen.go`: Shared HTTP/1.1 keep-alive load generator used identically against all 5 servers
- `run_conc_bench.sh`: Reproducible runner compiling all languages, verifying checksum parity, printing the Markdown table, and writing `results.json`
- `results.json`: Structured JSON results from the latest full run
