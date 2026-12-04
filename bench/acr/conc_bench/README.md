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

## Latest Measured Results (Median of 3, `W=4`, commit `74277df`)

Saved in `bench/acr/conc_bench/results.json`:

| Workload | Metric | Alien ACR | Go (`go1.27.3`) | Erlang (`OTP-26`) | C (`pthreads`/`epoll`) | Rust (`std`) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| `pingpong` (100k rounds / 200k hops) | ns/hop (wall ms) | **159.33** (31.86 ms) | 217.60 (43.52 ms) | 328.14 (65.63 ms) | 8174.06 (1634.81 ms) | 9045.59 (1809.12 ms) |
| `ring` (N=1000, M=100 / 100k hops) | ns/hop (wall ms) | 3322.54 (332.25 ms) | **286.93** (28.69 ms) | 707.60 (70.76 ms) | 32356.20 (3235.62 ms) | 35022.37 (3502.24 ms) |
| `fanout` (barrier live + sum 1..N) | wall ms / VmHWM (KB/actor) | 18824.56 ms / 1346592 KB (26.93 KB/act, N=50k) | **289.62 ms / 132940 KB** (2.66 KB/act, N=50k) | 794.61 ms / 184768 KB (3.70 KB/act, N=50k) | 129.30 ms / 3984 KB (3.98 KB/act, N=1k OS-limit) | 172.10 ms / 4024 KB (4.02 KB/act, N=1k OS-limit) |
| `churn` (N=10000, batch=64) | us/actor (wall ms) | 4.10 (41.08 ms) | **1.60** (16.00 ms) | 6.68 (66.81 ms) | 80.52 (805.23 ms) | 119.21 (1192.09 ms) |
| `http_ka` (64x200 = 12,800 reqs) | req/s (p50 / p99 us) | 161940.5 (224.2 / 4865.5 us) | 87839.2 (480.6 / 4038.9 us) | 116702.1 (438.1 / **1227.0 us**) | **167519.7** (147.2 / 3791.7 us) | 40644.5 (**94.1** / 2738.8 us) |

## Performance Targets Where Other Languages Beat Alien ACR

1. **`fanout` (`N=50,000` live actors): 65x slower wall time & 10.1x higher RSS than Go; 23.7x slower & 7.3x higher RSS than Erlang**:
   - Alien ACR uses `18,824.56 ms` and `26.93 KB/actor` (`1.35 GB` VmHWM), vs Go (`289.62 ms`, `2.66 KB/actor`) and Erlang (`794.61 ms`, `3.70 KB/actor`).
   - Root causes to attack: per-actor `mmap`/`munmap` syscalls (stack + guard page + 128 KiB TC + 64 KiB nursery + remset) when exceeding the 16-slot per-worker freelist, per-actor page-faulting across multiple separate VMAs (hitting Linux `mmap_lock` contention at 50k actors), and large initial per-actor TC/nursery footprint.
2. **`ring` (`N=1,000` actors, `100,000` hops): 11.6x slower than Go (`286.93 ns/hop`) and 4.7x slower than Erlang (`707.60 ns/hop`)**:
   - While Alien ACR wins 2-actor `pingpong` (`159.33 ns/hop`), latency jumps 20.8x to `3,322.54 ns/hop` at 1,000 actors.
   - Root causes to attack: cross-worker hop placement (power-of-two-choices spreads sequential ring nodes across all 4 workers, causing cross-worker futex wakes/locks on ~75% of hops instead of local LIFO/next-run handoff), plus cache/TLB misses across 1,000 separate 128 KiB TCs and guarded stacks.
3. **`churn` (`N=10,000`, `batch=64`): 2.56x slower than Go (`1.60 us/actor` vs `4.10 us/actor`)**:
   - Alien ACR already beats Erlang (`6.68 us/actor`), C (`80.52 us/actor`), and Rust (`119.21 us/actor`), but trails Go.
   - Root causes to attack: `ALIEN_ACR_POOL_CAP` default (16 per worker = 64 total across 4 workers) spills to `mmap`/`munmap` under slight worker imbalance, full TC selective clear + monitor setup/teardown cost on every short-lived actor.
4. **`http_ka` tail latency (`p99_us`) & single-request latency (`p50_us`)**:
   - Alien ACR achieves `161,940.5 req/s` (beating Go `net/http` by 1.84x and Erlang `gen_tcp` by 1.39x, within 3.3% of 4-worker C `epoll`), but C `epoll` has lower `p50` (`147.2 us` vs `224.2 us`) and Erlang has much tighter `p99` (`1,227.0 us` vs `4,865.5 us`).
   - Root causes to attack: single dedicated `epoll` reactor thread bottleneck vs sharded per-worker pollers, and per-request header/map allocations inside `lib/acr_http.aln`.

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
