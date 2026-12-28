# Alien Concurrency Guide

[Docs Index](README.md) · [Language Guide](language-guide.md) · [ACR Reference](acr.md) · [API Reference](api-reference.md) · [CLI & Tooling](cli-and-tooling.md)

This guide is the practical reference for writing concurrent, parallel, fault-tolerant, and networked programs in **Alien**, written for both human engineers and coding agents.

It covers Alien's pure deterministic fork-join primitives, stock OS-thread actors, and the opt-in **ACR (Alien Concurrent Runtime)** M:N preemptive green-actor runtime (`build/alien --acr`), along with verified benchmarks and a playbook for choosing the right model.

[Install Alien](install.md) before running the examples.

## Table of Contents

1. [At a Glance: Picking the Right Concurrency Model](#1-at-a-glance-picking-the-right-concurrency-model)
2. [Core Concepts & Mental Model](#2-core-concepts--mental-model)
3. [Pure Deterministic Parallelism](#3-pure-deterministic-parallelism)
4. [Actor Basics & Selective Receive](#4-actor-basics--selective-receive)
5. [Links, Trapping Exits & Supervision Trees](#5-links-trapping-exits--supervision-trees)
6. [Non-Blocking Networking & File I/O under ACR](#6-non-blocking-networking--file-io-under-acr)
7. [Running, Cross-Compiling & Tuning ACR](#7-running-cross-compiling--tuning-acr)
8. [Measured Benchmark Results](#8-measured-benchmark-results)
9. [How to Use ACR Well - and When NOT to Bother](#9-how-to-use-acr-well---and-when-not-to-bother)

---

## 1. At a Glance: Picking the Right Concurrency Model

Alien gives you four concurrency tiers over one immutable language. Pick the simplest tier that fits the workload:

- **Sequential pure:**
  - **Entrypoint / Primitives:** Plain `def`, `with-arena`, `!T` FBIP, AVX2/NEON SIMD
  - **Capabilities:** *(none)*
  - **Execution Backing:** Single OS thread (+ auto 4-chunk SIMD for `>= 128 KB` vectors)
  - **Typical Footprint / Scale:** 1 thread, 32 MiB nursery
  - **Best For:** CLI tools, compilers, parsers, numeric kernels, formally verified pure code (`--verify`)
- **Pure fork-join:**
  - **Entrypoint / Primitives:** `par-let`, `pmap-vec`, `pfold`, `par-run`, `future`/`force`, borrowed `pmap`
  - **Capabilities:** *(none)* (`pmap`: `!actors`)
  - **Execution Backing:** Stock OS worker pool or ACR green actors
  - **Typical Footprint / Scale:** Stock `pmap` borrows read-only inputs; `<= 126` items without `mmap`
  - **Best For:** Deterministic CPU-bound batch parallelism, divide-and-conquer, map-reduce
- **Stock OS-thread actors:**
  - **Entrypoint / Primitives:** `spawn`, `self`, `send`, `recv`, `recv-timeout`, `recv-match`, `monitor`, `node-listen`/`node-connect`
  - **Capabilities:** `!actors` (plus `!net` for remote nodes)
  - **Execution Backing:** 1 Linux `clone` OS thread per actor (default `build/alien`)
  - **Typical Footprint / Scale:** `256 KB` nursery + `2 MiB` guarded stack per actor; tens to hundreds of actors
  - **Best For:** Small actor scripts (`<= 16` actors), actor programs that need `xa-jit-*` or `mmap-file`
- **ACR M:N green actors:**
  - **Entrypoint / Primitives:** Core actor ops + `node-listen`/`node-connect` + strictly typed `lib/acr_tls_mods/acr_supervisor.aln` & `lib/acr_mods/acr_net.aln` + `lib/acr_web_mods/acr_http.aln` + pure-Alien TLS 1.3 `lib/acr_tls_mods/acr_tls.aln` + non-blocking sockets, files and subprocess I/O
  - **Capabilities:** `!actors` (plus `!io`/`!net`/`!fs` as needed)
  - **Execution Backing:** M:N preemptive green actors (`build/alien --acr`, x86-64 & AArch64)
  - **Typical Footprint / Scale:** `16 KiB` initial nursery + `256 KiB` guarded stack (`0.69 KiB/actor` peak RSS at 50k in the [fan-out benchmark](../bench/acr/conc_bench/README.md), `0.57 KiB/actor` at 500k in the [scale scorecard](../bench/acr/proto_bench/README.md))
  - **Best For:** Hundreds to 500k+ concurrent actors, high-fanout HTTP/HTTPS/TCP/UDP/Unix servers, distributed nodes, fault-tolerant supervision trees, preemptive fairness, rapid actor churn

Default stock builds (`build/alien` without `--acr`) never invoke ACR codegen or runtime code and pay **zero runtime overhead**.

---

---

## 8. Measured Benchmark Results

These Linux x86-64 (`-O2`) measurements are generated from [`bench/acr/conc_bench/results.json`](../bench/acr/conc_bench/results.json), not pass thresholds. All six arms and the shared HTTP client use the same 16 logical CPUs.

See [`bench/acr/conc_bench/README.md`](../bench/acr/conc_bench/README.md) and the [full ACR reference](acr.md#5-verification-results-and-head-to-head-benchmarks) for methodology and raw JSON.

### 6-Language Concurrency & HTTP/1.1 Head-to-Head (`W=4`, Zero External Deps)

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/conc/conc-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/conc/conc-1-light.svg"><img src="assets/bench/conc/conc-1-light.svg" alt="Actor Ping-Pong (ns/hop)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/conc-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/conc-2-light.svg"><img src="assets/bench/conc-2-light.svg" alt="HTTP/1.1 Keep-Alive (req/s)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/conc/conc-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/conc/conc-3-light.svg"><img src="assets/bench/conc/conc-3-light.svg" alt="1,000-Actor Ring (ns/hop)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/conc/conc-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/conc/conc-4-light.svg"><img src="assets/bench/conc/conc-4-light.svg" alt="Actor Churn (us/actor)" width="390"></picture>
</p>

<!-- BENCH:CONCURRENCY_TABLE:START -->
- **`pingpong` (`100k` rounds / `200k` hops):**
  - **Metric:** ns/hop (wall ms)
  - **Alien ACR:** **51.92** (10.38 ms)
  - **Go (`go1.27.4`):** 153.97 (30.79 ms)
  - **Erlang (`OTP-26`):** 214.72 (42.94 ms)
  - **Node.js (`v24.19.0`):** 178.74 (35.75 ms)
  - **C (`pthreads`/`epoll`):** 6,702.72 (1,340.54 ms)
  - **Rust (`std`):** 6,745.96 (1,349.19 ms)
- **`ring` (`N=1,000`, `M=100` / `100k` hops):**
  - **Metric:** ns/hop (wall ms)
  - **Alien ACR:** **101.21** (10.12 ms)
  - **Go (`go1.27.4`):** 175.17 (17.52 ms)
  - **Erlang (`OTP-26`):** 332.49 (33.25 ms)
  - **Node.js (`v24.19.0`):** 344.89 (34.49 ms)
  - **C (`pthreads`/`epoll`):** 11,520.51 (1,152.05 ms)
  - **Rust (`std`):** 11,541.65 (1,154.17 ms)
- **`fanout` (live barrier + sum `1..N`):**
  - **Metric:** wall ms / VmHWM (`KB/actor`)
  - **Alien ACR:** **32.51 ms / 34,528 KB** (0.69 KB/act, N=50k)
  - **Go (`go1.27.4`):** 97.23 ms / 140,856 KB (2.82 KB/act, N=50k)
  - **Erlang (`OTP-26`):** 239.21 ms / 198,084 KB (3.96 KB/act, N=50k)
  - **Node.js (`v24.19.0`):** 114.68 ms / 181,308 KB (3.63 KB/act, N=50k)
  - **C (`pthreads`/`epoll`):** 36.63 ms / 6,644 KB (6.64 KB/act, N=1k OS-limit)
  - **Rust (`std`):** 43.75 ms / 9,324 KB (9.32 KB/act, N=1k OS-limit)
- **`churn` (`N=10,000`, `batch=64`):**
  - **Metric:** us/actor (wall ms)
  - **Alien ACR:** **0.42** (4.25 ms)
  - **Go (`go1.27.4`):** 0.81 (8.12 ms)
  - **Erlang (`OTP-26`):** 3.06 (30.59 ms)
  - **Node.js (`v24.19.0`):** 0.65 (6.54 ms)
  - **C (`pthreads`/`epoll`):** 19.84 (198.45 ms)
  - **Rust (`std`):** 22.93 (229.30 ms)
- **`http_ka` (`64x200` = `12,800` reqs):**
  - **Metric:** req/s (`p50` / `p99` us, server VmHWM)
  - **Alien ACR:** **608,451.6** (91.3 / 255.8 us, 5,604 KB)
  - **Go (`go1.27.4`):** 206,951.1 (225.5 / 1,236.1 us, 13,808 KB)
  - **Erlang (`OTP-26`):** 219,650.3 (267.2 / 527.6 us, 69,496 KB)
  - **Node.js (`v24.19.0`):** 96,761.4 (418.4 / 2,459.0 us, 349,760 KB)
  - **C (`pthreads`/`epoll`):** 551,078.5 (83.5 / 323.2 us, 2,236 KB)
  - **Rust (`std`):** 306,697.2 (39.3 / 1,108.8 us, 3,476 KB)
- **`http_ka_varied` (`64x200` = `12,800` reqs, unique `X-Request-Id`):**
  - **Metric:** req/s (`p50` / `p99` us, server VmHWM)
  - **Alien ACR:** **589,777.6** (87.4 / 362.0 us, 5,532 KB)
  - **Go (`go1.27.4`):** 202,794.3 (240.5 / 1,212.2 us, 14,120 KB)
  - **Erlang (`OTP-26`):** 207,327.1 (279.7 / 500.5 us, 69,104 KB)
  - **Node.js (`v24.19.0`):** 102,945.9 (406.3 / 2,377.0 us, 349,816 KB)
  - **C (`pthreads`/`epoll`):** 502,941.1 (88.0 / 252.7 us, 2,232 KB)
  - **Rust (`std`):** 443,946.0 (46.7 / 1,439.1 us, 3,480 KB)

Verified bit-for-bit identical checksums across all 6 languages (`W=4` workers, median of 7 runs, stdlib-only with zero external packages, commit `d8b183b2`): `pingpong=100000`, `ring=100000`, `fanout=1250025000` (`N=50,000`) / `500500` (`N=1,000` OS-limit), `churn=150055000`, `http_ka=39129600`.
<!-- BENCH:CONCURRENCY_TABLE:END -->

Summary of the [six-language harness](../bench/acr/conc_bench/README.md) above:

- **Actor workloads:** Alien leads all four at matched counts (`fanout` compares the four 50,000-actor green runtimes; C/Rust run 1,000 OS threads).
- **Repeated-request `http_ka`:** **608,451.6 req/s** (**#1**: **1.10x** C `epoll` `551,078.5`, **1.98x** Rust `std` `306,697.2` [inflated by a noisy `35.2 ms` `max_us` outlier on Rust's median sample; representative Alien/Rust ratio is **1.30x** in prior and scattered captures to **1.45x** in a 15-round interleaved check], **2.77x** Erlang `219,650.3`, **2.94x** Go `206,951.1`).
- **Unique-request-ID `http_ka_varied`:** **589,777.6 req/s** (**#1**: **1.17x** C `epoll` `502,941.1`, **1.33x** Rust `std` `443,946.0`, **2.84x** Erlang `207,327.1`, **2.91x** Go `202,794.3`; `conc_bench/results.json` stores one median sample per cell).
- **Closest latency rivals:** Alien leads p99 on repeated requests (**255.8 us** vs **323.2 us** for C) and edges C on varied p50 (**87.4 us** vs **88.0 us**); C has lower p50 on repeated requests (**83.5 us** vs **91.3 us**) and lower p99 on varied requests (**252.7 us** vs **362.0 us**), while Rust leads p50 on both (**39.3 us** / **46.7 us**).

### ACR vs. Stock OS Threads & Scale

The [protocol and scale scorecard](../bench/acr/proto_bench/README.md) verifies ten workloads, including fresh and resumed TLS 1.3, gRPC, Raft, actor scale, and an unranked Alien-only HTTP/3 showcase.

- **HTTPS keep-alive:** **342,627.78 req/s** (**1.66x** Go), p99 **361.18 µs** (**3.80x** lower than Go), **13,328 KiB** peak RSS (**-17.6%** lower than Go).
- **Raft, three in-process replicas:** **135,967.91 commits/s** (**1.43x** Go `94,872.99`, **1.61x** Erlang `84,541.94`) at **5,280 KiB** peak RSS (**2.78x** less than Go).
- **500,000 live actors:** **399.69 ms** total (**2.00x** faster than Node.js, **2.18x** Go).
- **500,000 live actors, peak memory:** **0.57 KiB/actor** (**2.45x** less than Node.js, **5.04x** Go).

See the [ACR reference](acr.md#5-verification-results-and-head-to-head-benchmarks) for stock OS-thread and Linux `io_uring` comparisons.

### Multicore Work-Stealing, `epoll` Reactor & Cross-Arch Gates

- **Work stealing (`t09_work_stealing`):** Exercises CPU-bound workloads on 4 workers on both x86-64 and AArch64 QEMU.
- **Single-thread `epoll` reactor (`t13_tcp_epoll_reactor`):** 64 IPv4 TCP clients, 16 Unix socket clients, a CPU ticker, 20 dirty file reads, and accept/read timeouts **PASS** on x86-64 (`W=1`/`W=4`, `-O1`/`-O2`) and AArch64 QEMU (`W=2`, `-O1`).
- **Verification gates:**
  - x86-64 [`tests/acr/run-acr-tests.aln`](../tests/acr/run-acr-tests.aln): **656 configured top-level checks** (584 fixture matrix cells, 42 reactor/old-gen pool cells, 30 QoS/parity/rejection/scale checks; see [`docs/acr.md`](acr.md#test-gates-make-test-acr-make-test-acr-a64)).
  - AArch64 [`tests/acr/run-acr-a64-tests.aln`](../tests/acr/run-acr-a64-tests.aln): **169 configured top-level checks** under QEMU.

---

---

## 2. Core Concepts & Mental Model

Alien actors communicate by sending immutable values instead of sharing writable state. The runtime still uses synchronization internally, but application code does not need locks to protect actor-local values.

### Isolated Per-Actor Heaps & Guarded Stacks

- **Zero global stop-the-world GC pauses**: Every actor owns a private Thread Context (TC) and private nursery (`16 KiB` initial nursery via `ALIEN_ACR_NURSERY_KB` under ACR, `256 KB` under stock OS-thread actors), so one actor's GC never pauses another actor.
- **Stack overflow safety**: Each ACR green actor receives a demand-paged guarded stack (default `256 KB` via `ALIEN_ACR_STACK_KB`, vs `2 MiB` for stock OS threads) with a `PROT_NONE` red-zone guard page and a soft stack-overflow trap that unwinds cleanly instead of crashing the process with `SIGSEGV`.

### Share-Nothing Messaging & Zero-Copy Large Binaries

- Messages sent via `(send pid val)` are copied into the recipient's isolated heap, **except** immutable strings/binaries `>= 4 KB`, which are promoted once to off-heap atomic reference-counted `SHARED_BIN` buffers and shared across actors with zero copying.
- **Zero-copy linear vector moves (`--acr`):**
  - Sending a uniquely owned `!i64-vec` or `!f64-vec` (`>= 64 KiB`) to a local actor remaps its pages into the receiver's heap (tens of microseconds for 8 MiB on x86-64), leaving the sender's vector empty and rejecting later uses at compile time.
  - Use `recv-i64-vec` / `recv-f64-vec` from [`lib/acr_mods/acr_linear.aln`](../lib/acr_mods/acr_linear.aln) to receive the vector as a fresh unique binding for in-place updates and forwarding ([details](acr.md#isolation-scheduling-work-stealing-pooling-and-fault-tolerance), [`tests/acr/memory/t44_acr_linear_send.aln`](../tests/acr/memory/t44_acr_linear_send.aln)).
- Closures are rejected in actor messages on every backend (both stock and ACR) to preserve strict heap isolation.
- Local messages and `spawn` arguments obey the same 256-level nesting cap as remote TCP messages: a deeper value fails cleanly in the sender with a catchable `Unserializable message value`, so every receiver, down to a 256 KB ACR green-actor stack, can decode what it is sent.

### Preemptive Reduction Scheduling vs. Cooperative Starvation

- Under `build/alien --acr`, the compiler inserts a reduction-budget poll (`rt_acr_poll`, a three-instruction fast path on x86-64) at function entry and every loop header (with a post-RA CFG verifier rejecting any poll-free loop or unpolled tail-jump fail-closed).
- Each actor runs for up to `ALIEN_ACR_BUDGET` reductions (default `2000`) before yielding cleanly back to its worker queue.
- **Why preemption matters**: In the `t02` test with one worker, the preemptive build finished the fairness check in 43 ms; the cooperative `--acr-coop` build failed that check after about 4.9 s. This ablation is separate from the `hog 200` latency benchmark.

### M:N Workers, Work-Stealing, Pooling & Zero-Syscall Switches

- **M:N workers**: ACR maps arbitrarily many green actors onto `ALIEN_ACR_WORKERS` OS worker threads (default `max(1, min(allowed CPUs, online CPUs, 4))`, range `1..256`) using power-of-two-choices spawn placement.
- **Work-stealing with Dekker idle wakeup**: Idle workers steal runnable actors via non-blocking `cmpxchg` trylocks (`ALIEN_ACR_WORK_STEAL=1`) and wake when a producer enqueues work using Dekker-style synchronization.
- **Zero-syscall actor resource pooling**: A bounded per-worker freelist (`ALIEN_ACR_POOL_CAP`, default `256`) recycles actor stacks, Thread Contexts, nurseries, and remembered sets. Workers clear reaped TCs off-stack before reuse.
- **Zero-syscall context switches**:
  - **x86-64**: Runtime-probes `/proc/self/auxv` (`AT_HWCAP2`) for `FSGSBASE`; when supported (`ALIEN_ACR_FSGSBASE=1`, default), switches `GS` with a single `wrgsbase rdx` instruction, falling back automatically to `arch_prctl` on older kernels/CPUs.
  - **AArch64**: Switches the pinned TC register `x28` and mirrors it in `TPIDR_EL0` without syscalls, while preserving AAPCS64 integer and floating-point (`d8..d15`) callee-saves.

### Non-Blocking I/O: Dirty Pool vs. `epoll` Reactor & `ST_WAITING_IO`

ACR keeps scheduler workers responsive under blocking I/O through two dedicated subsystems and a distinct actor park state:

- **`ST_WAITING_IO` (state 5)**: Parks an actor specifically on an in-flight I/O completion rather than a mailbox receive, preventing incoming messages or exit signals from prematurely waking an actor while a kernel or dirty-worker operation owns its request.
- **Bounded dirty I/O thread pool (`ALIEN_ACR_DIRTY_WORKERS`, default `2`, range `1..16`)**: Runs filesystem and metadata operations, `read-line`, `sys-exec`, and `proc-*` off the scheduler. Arguments cross the I/O boundary off-heap; the parked actor builds the result on its own heap when it wakes.
- **Per-worker Linux `epoll` shards (and opt-in `io_uring`):**
  - Worker-local `epoll` shards (with fallback reactors, opt-in Linux `io_uring` via `ALIEN_ACR_IO_URING=1`, and Darwin `kqueue` on Apple targets) multiplex IPv4/IPv6 TCP/UDP and all eight `unix-*` builtins on x86-64 and AArch64.
  - Close retires the socket handle before canceling pending operations and releasing the slot; socket I/O never occupies the dirty pool.

---

## 3. Pure Deterministic Parallelism

Use pure fork-join constructs for CPU-bound work with deterministic results and, except for `pmap`, no capability tags. Stock builds run on the OS worker pool; `--acr` runs `pmap`, `pmap-vec`, `pfold`, `par-let`, `par-run`, and `future`/`force` on green actors.

On `wasm32-wasi` and `wasm32-web`, `pmap-vec`, `pfold`, `par-let`/`par-run`, and `future`/`force` lower to single-threaded, zero-syscall serial routines with fresh `with-arena` budgets and identical reduction trees.

`pmap` requires `!actors` (rejected on `wasm32`), and `wasm32` futures evaluate lazily on first `force` with memoization. Use stock for standalone batch jobs that do not need actors.

### Structured Fork-Join: `par-let`, `pmap-vec`, `pfold`, `par-run`, `future`/`force`

- **`(par-let ((x e1) (y e2) ...) body...)`:**
  - Pure structured fork-join with 2-level divide-and-conquer, affine `!T` unique bindings, read-only borrows of outer `!T`/`&T` across sibling branches (keeping outer `!T` values owned for post-join FBIP under stock invariants I1..I7 in [AIR.md](air.md#par-let-read-only-borrow-runtime-contract-invariants-i1-to-i7)), and direct Lean 4 extraction.
  - Returning a borrowed binding (B1), mutating/consuming an outer `!T` (B2), assigning outer globals (B3), or capturing borrows in nested `lambda`/`future`/`spawn`/`pmap-vec`/`pfold`/lexical `par-let` is rejected statically.
  - Under `--acr`, spawned branches read private deep copies while branch 1 reads in place (invariants A1..A4).
- **`(pmap-vec f v)`:** Chunked pure parallel map over flat vector `v`.
- **`(pfold f c e xs)`:** Deterministic parallel map-reduce (**3.14x** on 4 vCPUs), splitting `n` items into `clamp(floor(n / 32), 1, 4096)` chunks folded left from `e` and combined left with `c` for bit-identical results across 1 core, 4+ cores, and `alien-eval`.
- **`(par-run thunks)`**: Evaluates a vector of zero-argument pure thunks in parallel and returns a vector of their results in input order.
- **`(future expr)` / `(force fut)` / `(futurep v)`**: Starts an asynchronous pure computation; `force` retrieves its result and `futurep` tests the handle. `force` parks a waiting green actor under ACR.

```lisp
(def- fib ((n i64) (a i64) (b i64)) -> i64
  (if (<= n 0) a (fib (- n 1) b (+ a b))))

(def main ()
  (par-let ((f35 (fib 35 0 1))
            (f36 (fib 36 0 1)))
    (let ((sum-sq (pfold (lambda (x) (* x x)) + 0 '(1 2 3 4 5 6 7 8)))
          (mapped (pmap-vec (lambda (x) (+ x 10)) #(1 2 3 4)))
          (fut (future (fib 30 0 1))))
      (list f35 f36 sum-sq mapped (force fut)))))
```

Save as `pure_par.aln`. Both stock and Linux `--acr` ELF builds accept `--caps none` to enforce static capability isolation on the pure example (see [ACR CLI flags](acr.md#4-cli-flags-and-runtime-configuration-knobs)):

```bash
build/alien --file pure_par.aln --caps none --run main
build/alien --acr -O2 --caps none --acr-workers 4 --no-actor-fastpath --file pure_par.aln --run main
# => (9227465 14930352 204 #(11 12 13 14) 832040)
```

### Zero-Copy Borrowed `pmap` with `with-arena`

For parallel list processing over large inputs (such as parsing dozens of files), pair `(pmap f xs)` (`!actors`, with a statically verified pure worker `f`) with `(with-arena ...)` inside the worker:

- On stock Alien, read-only inputs are borrowed directly across pool workers with **zero `mmap`/`munmap` for `<= 126` items**. ACR runs the same `pmap` call on green actors; the stock borrow guarantee does not apply.
- Each worker reclaims its temporary allocations in O(1) on `(with-arena ...)` exit, returning only the compact summary.
- Traps are reconciled deterministically at the **lowest failing index**.

```lisp
(def- summarize-blob ((blob str)) -> i64
  (with-arena
    (let ((forms (parse-lisp blob)))
      (len forms))))

(def count-all-forms ((blobs (list str))) -> (list i64) !actors
  (pmap summarize-blob blobs))

(def main () -> (list i64) !actors
  (count-all-forms (list "(foo 1)" "(bar 2) (baz 3)")))
```

<details>
<summary>View in Alien-H (<code>.alh</code>)</summary>

```rust
fn summarize_blob(blob: str) -> i64 {
  with_arena { let_par { forms = parse_lisp(blob) } { len(forms) } }
}

pub fn count_all_forms(blobs: list<str>) -> list<i64> !actors {
  pmap(summarize_blob, blobs)
}

pub fn main() -> list<i64> !actors {
  count_all_forms(list("(foo 1)", "(bar 2) (baz 3)"))
}
```

</details>

Save as `pmap_demo.aln`:

```bash
build/alien --file pmap_demo.aln --run main
build/alien --acr -O2 --acr-workers 4 --file pmap_demo.aln --run main
# => (1 2)
```

This exact `pmap` + `with-arena` pattern powers the `parallel-batch` workload in the [Runtime Comparison benchmarks](benchmarks.md#3-runtime-comparison).

### `catch-return` Barrier Rule

Every concurrent task body (`par-let`, `pmap`, `pmap-vec`, `pfold`, `future`) establishes a hard `catch-return` barrier: `(return-val ...)` cannot escape an enclosing `catch-return` outside the task and raises `return-val outside catch-return`.

Each task body also starts with a fresh 64-level `with-arena` budget, whether run on a pool worker or inline on the caller (see [Fresh `with-arena` Budget per Task](language-guide.md#fresh-with-arena-budget-per-task)).

---

## 4. Actor Basics & Selective Receive

Both stock OS-thread actors and ACR `--acr` green actors expose the exact same core message-passing API under `!actors`:

- **`(spawn fn args)`:** Spawns a new isolated actor calling `(apply fn args)` and returns its `pid`.
- **`(self)`:** Returns the calling actor's `pid`.
- **`(send pid msg)`:** Asynchronously enqueues `msg` in `pid`'s mailbox (zero-copy for strings/binaries `>= 4 KB`). Stock local actors use a lock-free MPSC queue; ACR protects its queue with a short mailbox lock.
- **`(recv)`:** Blocks until any message arrives and returns it.
- **`(recv-timeout ms)`:** Waits up to `ms` ms; returns `(cons 'ok msg)` on message arrival or `nil` on timeout.
- **`(recv-match clauses...)`:** Selective receive matching ADT/list/literal patterns with optional `:when` guards and monotonic `(:after ms body...)`; unmatched messages remain in a GC-rooted FIFO stash for later receives.
- **`(monitor pid)`:** Delivers `(down pid normal)` or `(down pid error)` when a monitored actor terminates. If it has already exited or is absent when monitored, the notice is `(down pid noproc)`.

### Example: Selective Receive & Crash Isolation (`monitor`)

The program below runs on stock Alien and ACR. Each worker waits for `go` before it can exit, so the parent can register its monitor first:

```lisp
(data JobReply
  (OkVal (id i64) (val i64)))

(def- worker ((parent pid) (id i64) (n i64)) !actors
  (recv-match
    ('go
     (if (= n 0)
       (error "division by zero requested")
       (send parent (OkVal id (/ 1000 n)))))
    ((:after 5000) (error "worker did not receive go"))))

(def- collect ((remaining i64) (acc i64)) -> i64 !actors
  (if (<= remaining 0)
    acc
    (recv-match
      ;; Only accept positive results; keep unrelated messages stashed
      ((OkVal id v) :when (> id 0)
       (collect (- remaining 1) (+ acc v)))
      ;; Handle monitored worker crashes gracefully
      ((list 'down _pid 'error)
       (collect (- remaining 1) acc))
      ((list 'down _pid 'normal)
       (collect remaining acc))
      ((:after 2000)
       (error "timed out waiting for workers")))))

(def main () -> i64 !actors
  (let* ((me (self))
         (w1 (spawn worker (list me 1 10)))
         (w2 (spawn worker (list me 2 0)))   ; crashes cleanly in isolation
         (w3 (spawn worker (list me 3 25))))
    (monitor w1)
    (monitor w2)
    (monitor w3)
    (send w1 'go)
    (send w2 'go)
    (send w3 'go)
    (collect 3 0)))
; => 140  (100 + 40; worker 2 crash is isolated and counted via (down pid error))
```

Save as `actor_basics.aln` and run it with either runtime:

```bash
# Stock OS-thread actors
build/alien --file actor_basics.aln --run main

# ACR M:N green actors
build/alien --acr --file actor_basics.aln --run main
```

---

## 5. Links, Trapping Exits & Supervision Trees

Under `--acr`, the standard library module **`lib/acr_tls_mods/acr_supervisor.aln`** (`(import acr_supervisor)` or `(import acr_supervisor :as sup)`) adds Erlang/OTP-style bidirectional links, exit trapping, explicit exit signals, and restart supervisors.

### `monitor` vs. `link`

- **`(monitor pid)`:**
  - **Direction:** One-way (observer -> target)
  - **Default Behavior on Crash:** Delivers `(down pid normal\|error)` to the observer, or `noproc` if the target is already gone; the observer stays alive
  - **Typical Use:** Request/response waiters, health probes, inspecting worker completion
- **`(link pid)`:**
  - **Direction:** Bidirectional (A <-> B)
  - **Default Behavior on Crash:** Abnormal exit of either actor kills the other unless it enabled `(trap-exit t)`
  - **Typical Use:** Fate-sharing worker groups, parent/child supervision trees

### Low-Level Link Primitives (`lib/acr_tls_mods/acr_supervisor.aln`)

- `(link pid)` / `(unlink pid)`: Establish or remove a bidirectional link with `pid`.
- `(spawn-link thunk)`: Spawn an actor running the nullary `thunk` already linked to the caller. The link is installed before the child can run, so no crash of either side can fall between spawn and link and orphan the child (supervisors start every child this way).
- `(trap-exit flag)`: Enable (`t`) or disable (`nil`) exit trapping on the current actor, returning the previous boolean state. When enabled, abnormal exit signals arrive in the mailbox as `(list 'exit from-pid reason)` instead of terminating the actor (except an untrappable `'kill` signal).
- `(exit-actor pid reason)`: Send an exit signal with `reason` (e.g. `'shutdown`, `'kill`, `'error`) to
  `pid`. Untrappable `'kill` bypasses the mailbox and terminates immediately; non-`'kill` signals delivered
  to a `trap-exit` actor count against `ALIEN_ACR_MAX_MBOX` and raise `mailbox capacity exceeded` when the
  target mailbox is full, whereas runtime-generated linked `exit` and monitor `down`/`:down` notices are
  cap-exempt. For a pid on another node, the signal is forwarded over the `node-connect` connection and
  applied there with the same semantics. The call returns `t` once the frame is written: delivery is
  asynchronous and remote mailbox overflow is not reported. It raises when the sending node never called
  `node-listen`, when there is no connection to that node, when the peer runs a pre-Wave-2 ACR node protocol
  (no valid HELLO), or when the reason does not fit 4 KiB encoded. All nodes holding the same
  `ALIEN_NODE_COOKIE` are one trust principal; use an encrypted tunnel on untrusted networks.
- `pid-alive` on a remote pid reports node reachability only: `t` while an authenticated connection to the pid's node exists and, for a pid that carries a node incarnation, that connection's HELLO named the same incarnation; `nil` otherwise. Use `monitor` to learn when a specific remote actor exits.
- Monitors on a long-lived actor stay bounded without `demonitor`: registrations left by exited watchers are reclaimed automatically (amortized O(1) per `monitor`).

### Choosing a Supervision Strategy & Sliding Restart Intensity

Call `(sup/start-supervisor-opts strategy child-specs max-restarts max-seconds)` with a strategy symbol, child specs `(list id fn args)`, and restart limits (`sup/start-supervisor` defaults to a 60-second window).

Each child spec must have three fields with a callable `fn` and proper list `args`; invalid specs raise in the caller before any child starts. Both entry points require `!io`, `!actors`, and `!dyn`.

- **`'one-for-one`:**
  - **What Restarts on Child Crash:** Only the crashed child
  - **When to Use:** Independent peers (TCP connection handlers, stateless worker pools)
- **`'one-for-all`:**
  - **What Restarts on Child Crash:** Kills all siblings and restarts every child in spec order
  - **When to Use:** Tightly coupled actors that cannot make sense without a shared fresh start
- **`'rest-for-one`:**
  - **What Restarts on Child Crash:** Keeps earlier children intact; kills and restarts the crashed child plus all downstream children in spec order
  - **When to Use:** Ordered pipelines or layered services (e.g. `cache -> parser -> router`) where later stages depend on earlier stages

**Sliding restart-intensity window**: If more than `max-restarts` abnormal crashes occur within the trailing `max-seconds` monotonic window, the supervisor terminates all remaining children, notifies its parent with `(list 'sup-max-restarts cid dead-pid count)`, and exits.

**Supervisor protocol messages** (sent to the parent actor that called `start-supervisor*`):
- On startup: `(list 'sup-ready sup-pid ((id pid) ...))`
- On `'one-for-one` restart: `(list 'child-restarted cid old-pid new-pid recent-count)`
- On `'one-for-all` / `'rest-for-one` restart: `(list 'children-restarted strategy cid dead-pid ((id pid) ...) recent-count)`
- On normal child completion: `(list 'child-done cid dead-pid)`
- On restart-intensity overflow: `(list 'sup-max-restarts cid dead-pid count)`
- Control messages you can send to `sup-pid`: `(list 'which-children reply-pid)` -> replies `(list 'children ((id pid) ...))`; `'stop` -> kills children cleanly and replies `(list 'sup-stopped sup-pid)`.

### Example: `rest-for-one` Pipeline Supervisor with Sliding Intensity Window

```lisp
(import acr_supervisor :as sup)

(def- stage-loop ((parent pid) stage-name (n i64)) !actors
  (recv-match
    ('stop 'bye)
    ('crash (error (cat "stage crashed: " (str stage-name))))
    ('ping
     (send parent (list 'pong stage-name (self) n))
     (stage-loop parent stage-name (+ n 1)))))

(def- start-stage ((parent pid) stage-name) !actors
  (send parent (list 'started stage-name (self)))
  (stage-loop parent stage-name 0))

(def- wait-started (want) -> pid !actors
  (recv-match
    ((list 'started nm p) :when (eq nm want) p)
    ((:after 5000) (error (cat "timeout waiting for " (str want))))))

(def main () (!io !actors !dyn)
  (let* ((me (self))
         (specs (list (list 'ingest start-stage (list me 'ingest))
                      (list 'parse  start-stage (list me 'parse))
                      (list 'emit   start-stage (list me 'emit))))
         ;; Allow at most 3 restarts in any sliding 10-second window
         (sup-pid (sup/start-supervisor-opts 'rest-for-one specs 3 10))
         (p-ingest (wait-started 'ingest))
         (p-parse  (wait-started 'parse))
         (p-emit   (wait-started 'emit)))
    ;; Crash the middle stage: ingest stays alive, parse + emit restart in order
    (send p-parse 'crash)
    (let ((p-parse-2 (wait-started 'parse))
          (p-emit-2  (wait-started 'emit)))
      (send p-ingest 'ping)
      (let ((ingest-alive
              (recv-match
                ((list 'pong 'ingest p _) (equal p p-ingest))
                ((:after 5000) (error "ingest did not reply")))))
        (send sup-pid 'stop)
        (recv-match
          ((list 'sup-stopped p) :when (equal p sup-pid) 'ok)
          ((:after 5000) (error "supervisor did not stop")))
        (list ingest-alive
              (not (equal p-parse p-parse-2))
              (not (equal p-emit p-emit-2)))))))
```

Save as `sup_demo.aln` and run with `--acr` and `--lib-dir lib`:

```bash
build/alien --acr --lib-dir lib -O2 --file sup_demo.aln --run main
# => (t t t)  (ingest survived, parse restarted, emit restarted)
```

---

## 6. Non-Blocking Networking & File I/O under ACR

ACR parks green actors that are waiting on supported socket or filesystem operations, leaving scheduler workers free to run other actors:

- **Sockets, distributed actors & TLS 1.3:**
  - IPv4/IPv6 TCP and UDP ([`lib/acr_mods/acr_net.aln`](../lib/acr_mods/acr_net.aln)), Unix sockets (`unix-*`), and distributed actors (`node-listen`/`node-connect` with `ALIEN_NODE_COOKIE` HMAC-SHA256 mutual auth) share the non-blocking ACR reactor and dirty-I/O pool.
  - DNS uses UDP, [`lib/acr_web_mods/acr_http.aln`](../lib/acr_web_mods/acr_http.aln) layers HTTP/1.1 and SSE on TCP, and [`lib/acr_tls_mods/acr_tls.aln`](../lib/acr_tls_mods/acr_tls.aln) implements zero-dependency RFC 8446 TLS 1.3 (`TLS_CHACHA20_POLY1305_SHA256`, X25519, Ed25519, X.509 SPKI pinning, verified against OpenSSL 3.x).
  - Both [`lib/acr_tls_mods/acr_supervisor.aln`](../lib/acr_tls_mods/acr_supervisor.aln) and [`lib/acr_mods/acr_net.aln`](../lib/acr_mods/acr_net.aln) carry strict static types for `--acr --strict-types`.
- **Filesystem, stdin, and subprocess operations** run on the bounded dirty I/O pool. A calling green actor waits for completion without occupying a scheduler worker.

### IPv4 TCP Primitives (`lib/acr_mods/acr_net.aln`)

Import with `(import acr_net)` or `(import acr_net :as net)`. Backed by an owned 1,048,576-slot demand-paged handle table and `MSG_NOSIGNAL` (no `SIGPIPE` process kills):

- **`acr-tcp-listen`:**
  - **Signature:** `(port i64)`
  - **Return Value:** `(cons lfd bound-port)` on success, or `nil` on error. `port = 0` picks an ephemeral port on `127.0.0.1`; `port < 0` binds `0.0.0.0:abs(port)`.
- **`acr-tcp-accept`:**
  - **Signature:** `(lfd i64) (timeout-ms i64)`
  - **Return Value:** Client `fd` on success, or `nil` on timeout/error (`timeout-ms < 0` waits indefinitely).
- **`acr-tcp-connect`:**
  - **Signature:** `(host str) (port i64) (timeout-ms i64)`
  - **Return Value:** Connected `fd` on success, or `nil` on timeout/error (`host` is dotted IPv4 or `"localhost"`).
- **`acr-tcp-read`:**
  - **Signature:** `(fd i64) (max-bytes i64) (timeout-ms i64)`
  - **Return Value:** Non-empty `str` chunk, `""` on clean EOF, or `nil` on timeout/error.
- **`acr-tcp-write`:**
  - **Signature:** `(fd i64) (data str) (timeout-ms i64)`
  - **Return Value:** Total bytes written on success, or `nil` on timeout/error.
- **`acr-tcp-close`:**
  - **Signature:** `(fd i64)`
  - **Return Value:** `t` on success, or `nil` on invalid `fd`.

#### Example: Concurrent IPv4 TCP Echo Server

Each accepted connection spawns a green actor. While waiting for input, actors park in `ST_WAITING_IO` instead of holding an OS thread. This loopback example serves one connection and reads the full echo even if TCP splits it into multiple chunks:

```lisp
(import acr_net :as net)

(def- echo-client ((cfd i64)) (!io !actors)
  (let ((chunk (net/acr-tcp-read cfd 4096 10000)))
    (cond
      ((null chunk)
       (net/acr-tcp-close cfd)
       'timeout-or-err)
      ((= (len chunk) 0)
       (net/acr-tcp-close cfd)
       'eof)
      (t
       (let ((nw (net/acr-tcp-write cfd chunk 10000)))
         (if (null nw)
           (progn (net/acr-tcp-close cfd) 'write-err)
           (echo-client cfd)))))))

(def- accept-loop ((lfd i64) (remaining i64) (parent pid)) (!io !actors)
  (if (<= remaining 0)
    (send parent 'server-done)
    (let ((cfd (net/acr-tcp-accept lfd 10000)))
      (if (null cfd)
        (send parent 'server-error)
        (progn
          (spawn echo-client (list cfd))
          (accept-loop lfd (- remaining 1) parent))))))

(def- read-exact ((fd i64) (remaining i64) (acc str)) !io
  (if (= remaining 0)
    acc
    (let ((chunk (net/acr-tcp-read fd remaining 5000)))
      (if (or (null chunk) (= (len chunk) 0))
        nil
        (read-exact fd (- remaining (len chunk)) (cat acc chunk))))))

(def- run-client ((port i64) (parent pid)) (!io !actors)
  (let ((fd (net/acr-tcp-connect "127.0.0.1" port 5000))
        (message "hello-acr"))
    (if (null fd)
      (send parent (list 'client-got nil))
      (let ((reply (if (net/acr-tcp-write fd message 5000)
                     (read-exact fd (len message) "")
                     nil)))
        (net/acr-tcp-close fd)
        (send parent (list 'client-got reply))))))

(def main () (!io !actors)
  (let* ((me (self))
         (lp (or (net/acr-tcp-listen 0) (error "could not listen")))
         (lfd (car lp))
         (port (cdr lp)))
    (spawn accept-loop (list lfd 1 me))
    (spawn run-client (list port me))
    (let ((reply (recv-match ((list 'client-got s) s) ((:after 10000) nil)))
          (accepted (recv-match
                      ('server-done t)
                      ('server-error nil)
                      ((:after 5000) nil))))
      (net/acr-tcp-close lfd)
      (if (and accepted reply) reply (error "TCP echo failed")))))
; => "hello-acr"
```

Save as `tcp_echo.aln`:

```bash
build/alien --acr --lib-dir lib -O2 --file tcp_echo.aln --run main
# => "hello-acr"
```

### IPv6, UDP, and DNS (`lib/acr_mods/acr_net.aln`)

[`acr-tcp6-listen`](../lib/acr_mods/acr_net.aln#L348) and [`acr-tcp6-connect`](../lib/acr_mods/acr_net.aln#L353) use IPv6; accept, read, write, and close use the same functions as IPv4. Port `0` binds `[::1]` on an ephemeral port, and negative listen ports bind `[::]` at the absolute port number. The connect call accepts an IPv6 literal or `"localhost"`.

- **[`acr-udp-bind`](../lib/acr_mods/acr_net.aln#L358):**
  - **Arguments:** `host port`
  - **Result:** `(cons fd bound-port)` or `nil`; address literals select IPv4/IPv6 and port `0` chooses an ephemeral port.
- **[`acr-udp-send-to`](../lib/acr_mods/acr_net.aln#L363):**
  - **Arguments:** `fd host port data timeout-ms`
  - **Result:** Bytes sent or `nil`.
- **[`acr-udp-recv-from`](../lib/acr_mods/acr_net.aln#L368):**
  - **Arguments:** `fd max-bytes timeout-ms`
  - **Result:** `(list payload peer-ip peer-port)` or `nil`.
- **[`acr-udp-close`](../lib/acr_mods/acr_net.aln#L372):**
  - **Arguments:** `fd`
  - **Result:** `t` if closed, otherwise `nil`.

- [`acr-dns-resolve`](../lib/acr_mods/acr_net.aln#L1136) checks address literals and `/etc/hosts` before querying `/etc/resolv.conf` for A and AAAA records (returns a list of address strings or `nil`; requires `!io !fs-ro !try`).
- [`acr-dns-query-server`](../lib/acr_mods/acr_net.aln#L1047) queries an explicit UDP nameserver (`host server-ip server-port qtype timeout-ms`; `qtype` `1` = A, `28` = AAAA).
- TCP connect takes an address literal or `"localhost"` (not an arbitrary hostname); see [`t17_acr_net_udp_dns_v6.aln`](../tests/acr/net/t17_acr_net_udp_dns_v6.aln).

### HTTP/1.1 and Server-Sent Events (`lib/acr_web_mods/acr_http.aln`)

- **Server & client:** Import `acr_http` for a supervised HTTP/1.1 accept loop (one monitored green actor per connection, keep-alive, exact/prefix routes) and `acr-http-request` / `acr-http-get` / `acr-http-post` (the convenience client buffers the body).
- **SSE streaming:** Start a chunked response with `content-type: text/event-stream`, emit events with `acr-http-stream-chunk`, and return `acr-http-stream-end`.
- **RFC 9112 framing & linger:** HTTP/1.0 responses never send `Transfer-Encoding` (written raw and closed; client pool never reuses HTTP/1.0 connections that carried `Transfer-Encoding`). When closing with queued client input (excess pipelined requests or 413 rejections), the server drains until EOF or a 100 ms idle pause (up to 1 s) so the final response is not reset.

This example serves one SSE event over loopback and decodes the chunked response:

```lisp
(import acr_http :as http)

;; Write one SSE event and finish the chunked response.
(def- events ((request map)) -> map (!io !actors)
  (let ((stream (http/acr-http-stream-start request 200
                  (map "content-type" "text/event-stream"))))
    (if (http/acr-http-stream-chunk stream "data: ready\n\n")
      (http/acr-http-stream-end stream)
      (error "SSE write failed"))))

;; Start on an ephemeral port, fetch the event, and stop the server.
(def main () (!io !actors !dyn)
  (let ((server (http/acr-http-listen 0 events)))
    (if (null server)
      (error "HTTP listen failed")
      (let ((response (http/acr-http-get "127.0.0.1"
                        (http/acr-http-port server) "/events")))
        (http/acr-http-stop server)
        (if (null response)
          (error "HTTP request failed")
          (list (get response ':status) (get response ':body)))))))
```

<details>
<summary>View in Alien-H (<code>.alh</code>)</summary>

```rust
import acr_http as http;

/// Write one SSE event and finish the chunked response.
fn events(request: map) -> map (!io !actors) {
  let_par {
    stream =
      http::acr_http_stream_start(
        request,
        200,
        map("content-type", "text/event-stream")
      )
  } {
    if http::acr_http_stream_chunk(stream, "data: ready\n\n") {
      http::acr_http_stream_end(stream)
    } else {
      error("SSE write failed")
    }
  }
}

/// Start on an ephemeral port, fetch the event, and stop the server.
pub fn main() (!io !actors !dyn) {
  let_par { server = http::acr_http_listen(0, events) } {
    if null(server) {
      error("HTTP listen failed")
    } else {
      let_par {
        response =
          http::acr_http_get(
            "127.0.0.1",
            http::acr_http_port(server),
            "/events"
          )
      } {
        http::acr_http_stop(server);
        if null(response) {
          error("HTTP request failed")
        } else {
          list(get(response, :status), get(response, :body))
        }
      }
    }
  }
}
```

</details>

Save as `http_sse.aln`:

```bash
build/alien --acr -O2 --lib-dir lib --file http_sse.aln --run main
# => (200 "data: ready\n\n")
```

### Non-Blocking Unix Domain Sockets (`unix-*`)

All 8 `AF_UNIX` builtins (`unix-listen`, `unix-connect`, `unix-accept`, `unix-read-line`, `unix-read-line-bounded`, `unix-write`, `unix-write-bounded`, `unix-close`) are automatically lowered by ACR to the same non-blocking `epoll` reactor:

```lisp
(def- ux-handler ((ch i64)) (!net !actors)
  (let ((line (unix-read-line-bounded ch 4096 5000)))
    (if (stringp line)
      (unix-write-bounded ch (cat "ECHO:" line "\n") 5000)
      nil)
    (unix-close ch)))

(def- ux-server ((lh i64) (parent pid)) (!net !actors)
  (let ((ch (unix-accept lh)))
    (if (not (null ch))
      (spawn ux-handler (list ch))
      nil)
    (send parent 'ux-accepted)))

(def main ((sock str)) (!net !fs !actors)
  (let ((me (self))
        (lh (or (unix-listen sock) (error "could not listen"))))
    (spawn ux-server (list lh me))
    (let* ((ch (unix-connect sock))
           (reply (if ch
                    (let ((reply (if (unix-write-bounded ch "ping\n" 5000)
                                   (unix-read-line-bounded ch 4096 5000)
                                   nil)))
                      (unix-close ch)
                      reply)
                    nil)))
      (recv-match ('ux-accepted 'ok) ((:after 5000) 'timeout))
      (unix-close lh)
      (sys-unlink sock)
      (if (stringp reply) reply (error "Unix echo failed")))))
```

Save as `unix_echo.aln`. Use a private temporary directory for the socket:

```bash
(
  scratch=$(mktemp -d) || exit 1
  trap 'rm -rf -- "$scratch"' EXIT
  build/alien --acr -O2 --file unix_echo.aln --run main --args "(\"$scratch/echo.sock\")"
)
# => "ECHO:ping"
```

### Non-Blocking File I/O Alongside Live Actors

Because ACR offloads `read-file`, `write-file`, `append-file`, `bytes-write-file`, `sys-stat`, `sys-mkdir`, `sys-rename`, and `sys-unlink` to the dirty I/O pool, a disk-bound actor will not stall a latency-sensitive peer actor even when `ALIEN_ACR_WORKERS=1`:

```lisp
(def- writer-actor ((path str) (parent pid)) (!fs !actors)
  (write-file path "header:")
  (append-file path "payload")
  (let ((data (read-file path)))
    (sys-unlink path)
    (send parent (list 'file-ok data))))

(def- fast-pong () !actors
  (recv-match
    ((list 'ping from) (send from 'pong) (fast-pong))
    ('stop 'bye)))

(def main ((path str)) (!fs !actors)
  (let* ((me (self))
         (pong (spawn fast-pong nil)))
    (spawn writer-actor (list path me))
    (send pong (list 'ping me))
    (let ((p (recv-match ('pong 'pong) ((:after 5000) 'timeout)))
          (f (recv-match ((list 'file-ok s) s) ((:after 5000) "timeout"))))
      (send pong 'stop)
      (list p f))))
```

Save as `dirty_demo.aln`. Run it with one scheduler worker and a private temp file:

```bash
(
  scratch=$(mktemp -d) || exit 1
  trap 'rm -rf -- "$scratch"' EXIT
  ALIEN_ACR_WORKERS=1 build/alien --acr -O2 --file dirty_demo.aln --run main --args "(\"$scratch/payload.txt\")"
)
# => (pong "header:payload")
```

### Subprocesses and Standard Input

`sys-exec` (`!exec`) runs a command and returns `(exit-code stdout stderr)`. Interactive subprocesses use `proc-spawn`, `proc-write` (pass `nil` to close child stdin), `proc-read-line`, and `proc-wait` (`!exec`), while `read-line` (`!io`) reads stdin (`nil` on EOF).

All of these run on the dirty I/O pool so peer actors keep running on the same scheduler worker; avoid unbounded waits that occupy a dirty worker indefinitely.

```lisp
;; Feed one line from stdin to a child process and collect its output.
(def main () (!io !exec)
  (let ((input (read-line)))
    (if (null input)
      (error "Expected a line on stdin")
      (sys-exec (list "/bin/cat") input))))
```

<details>
<summary>View in Alien-H (<code>.alh</code>)</summary>

```rust
/// Feed one line from stdin to a child process and collect its output.
pub fn main() (!io !exec) {
  let_par { input = read_line() } {
    if null(input) {
      error("Expected a line on stdin")
    } else {
      sys_exec(list("/bin/cat"), input)
    }
  }
}
```

</details>

Save as `proc_input.aln`. Run the resulting binary with piped stdin (`/bin/cat` must be installed):

```bash
build/alien --acr -O2 --file proc_input.aln --out-elf ./proc_input
printf 'hello-acr\n' | ALIEN_ACR_WORKERS=1 ./proc_input --call main
# => (0 "hello-acr" "")
```

See the [subprocess and stdin fixture](../tests/acr/dirty_io/t18_acr_proc_readline.aln) for an interactive `proc-*` round-trip and a single-scheduler-worker progress check.

---

## 7. Running, Cross-Compiling & Tuning ACR

### CLI Flags (`build/alien`)

- **`--acr` *(or `--runtime=acr`)*:** Compile and link with the opt-in ACR M:N green-actor runtime (default is `--runtime=stock`).
- **`--acr-workers <N>`:** Set `ALIEN_ACR_WORKERS` for the driver-launched run (`1..256`); not embedded in the output binary.
- **`--acr-coop`:** Disable preemptive reduction polls (for fairness ablations). Requires `--acr` and cannot be combined with `-O2`. Loops in the cleanups of a killed actor are [not bounded](acr.md#isolation-scheduling-work-stealing-pooling-and-fault-tolerance) in this mode.
- **`--acr-rt-qos`:** Opt-in soft-real-time QoS build: stamps [`lib/acr_tls_mods/acr_qos.aln`](../lib/acr_tls_mods/acr_qos.aln) enabled (requires `--acr`; runtime alternative is `ALIEN_ACR_RT_QOS=1`).
- **`--no-actor-fastpath`:** Disable the [stock fast path](acr.md#1-zero-stock-cost--repository-layout) for eligible actor-free x86-64 files.
- **`--target <x86-64-linux\|aarch64-linux>`:** Target architecture (`x86-64-linux` default; full AArch64 E2E supported under `--acr`).
- **`--lib-dir lib`:** Search root for `acr_supervisor`, `acr_net`, `acr_http`, `acr_tls`, `acr_ws`, and `acr_cluster` imports.

Use the [TCP echo example](#example-concurrent-ipv4-tcp-echo-server) above for these commands.

```bash
# Compile and run on x86-64 Linux with -O2 and 4 scheduler workers
build/alien --acr -O2 --lib-dir lib --acr-workers 4 --file tcp_echo.aln --run main

# Build a standalone static ELF64 binary (zero libc)
build/alien --acr -O2 --lib-dir lib --file tcp_echo.aln --out-elf build/tcp_echo
ALIEN_ACR_WORKERS=4 ALIEN_ACR_MAX_MBOX=100000 build/tcp_echo --call main

# Cross-compile an ACR actor program to Linux AArch64
build/alien --acr --target aarch64-linux -O2 --lib-dir lib \
  --file tcp_echo.aln --out-elf build/tcp_echo_arm64

# Run the full ACR test gates and benchmarks
make test-acr      # x86-64 strict test suite (217 checks)
make test-acr-a64  # AArch64 QEMU test suite (51 checks)
make bench-acr     # head-to-head ACR vs stock benchmark suite
./bench/acr/conc_bench/run_conc_bench.aln  # 6-language concurrency & HTTP/1.1 benchmark suite
```

### Runtime Environment Variables (`ALIEN_ACR_*`)

Compiled ACR binaries read these core settings at subsystem init (see [ACR Reference: `ALIEN_ACR_*` runtime environment variables](acr.md#alien_acr_-runtime-environment-variables) for all 29 documented knobs, including slab/TC cache, `io_uring`, simulation seeds, and QoS):

- **`ALIEN_ACR_WORKERS`:**
  - **Range:** `1..256`
  - **Default:** `max(1, min(allowed CPUs, online CPUs, 4))`
  - **Purpose:** Number of OS scheduler worker threads
- **`ALIEN_ACR_BUDGET`:**
  - **Range:** `1..100000000`
  - **Default:** `2000`
  - **Purpose:** Reductions per preemptive time slice before yielding
- **`ALIEN_ACR_NURSERY_KB`:**
  - **Range:** `16..256`
  - **Default:** `16`
  - **Purpose:** Initial per-actor nursery size in KiB
- **`ALIEN_ACR_STACK_KB`:**
  - **Range:** `64..2048`
  - **Default:** `256`
  - **Purpose:** Demand-paged guarded stack size (KiB) per green actor
- **`ALIEN_ACR_MAX_LIVE`:**
  - **Range:** `1..1000000`
  - **Default:** `100000`
  - **Purpose:** Maximum simultaneous live green actors
- **`ALIEN_ACR_MAX_MBOX`:**
  - **Range:** `1..100000000`
  - **Default:** `1000000`
  - **Purpose:** Maximum queued ordinary application messages per actor mailbox (back-pressure cap, including user-initiated trapped `exit-actor` notices; runtime-generated linked `exit` and local/remote monitor `down`/`:down` notices are cap-exempt)
- **`ALIEN_ACR_FSGSBASE`:**
  - **Range:** `0..1`
  - **Default:** `1` (auto)
  - **Purpose:** Use x86-64 `wrgsbase` when kernel `HWCAP2_FSGSBASE` is present (`0` forces `arch_prctl`)
- **`ALIEN_ACR_SLAB`:**
  - **Range:** `0..1`
  - **Default:** `1`
  - **Purpose:** Enable 256-slot slab actor regions and per-worker magazines (`0` selects per-actor mappings)
- **`ALIEN_ACR_WORK_STEAL`:**
  - **Range:** `0..1`
  - **Default:** `1`
  - **Purpose:** Enable non-blocking `cmpxchg` work-stealing with Dekker idle-worker wakeup
- **`ALIEN_ACR_DIRTY_WORKERS`:**
  - **Range:** `1..16`
  - **Default:** `2`
  - **Purpose:** Bounded dirty I/O OS thread pool size for blocking filesystem/subprocess builtins
- **`ALIEN_ACR_IO_URING`:**
  - **Range:** `0..1`
  - **Default:** `0`
  - **Purpose:** Opt in to the native Linux `io_uring` readiness/completion reactor (`0` uses `epoll` shards)
- **`ALIEN_ACR_RT_QOS`:**
  - **Range:** `0..1`
  - **Default:** `0`
  - **Purpose:** Opt-in runtime enable for soft-real-time QoS (`lib/acr_tls_mods/acr_qos.aln`, alternative to `--acr-rt-qos`)

---

---

## 9. How to Use ACR Well - and When NOT to Bother

ACR is a specialized server and concurrency runtime, not a blanket replacement for stock Alien. Both human developers and coding agents should choose it intentionally.

### When ACR Shines

- **Hundreds to 100,000+ concurrent actors**: Connection-per-actor network servers, chat/pub-sub brokers, state machines, and fan-out coordinators where spawning OS threads hits kernel limits or wastes memory (`~31.4 KiB/actor` at 100k live actors on 5 OS threads).
- **High-fanout TCP and Unix domain socket servers**: Programs using `lib/acr_mods/acr_net.aln` (`acr-tcp-*`) and `unix-*` where many connections sit idle or stream concurrently on one `epoll` reactor thread.
- **Fairness under mixed CPU + latency-sensitive actors**: Workloads where long-running compute actors must share a small core budget (`W=1..4`) with low-latency message/socket handlers without starvation (`p99 = 33 us` on `W=1` in the benchmark sample).
- **Fault-tolerant supervision trees**: Long-lived services that need `link`, `trap-exit`, `one-for-one`, `one-for-all`, `rest-for-one`, and sliding restart-intensity budgets (`lib/acr_tls_mods/acr_supervisor.aln`).
- **High actor churn & tight message ping-pong**: Request-per-actor architectures spawning thousands of short-lived actors (**41.0x** faster churn and **53.8x** faster hop latency than stock in the sample).

### When NOT to Bother with ACR

- **CPU-bound batch parallelism without actors or I/O**: Start with stock Alien and `par-let`, `pmap-vec`, `pfold`, or borrowed `pmap` with `with-arena`. These forms also work with ACR; a standalone batch job does not need its scheduler.
- **Small, short-lived scripts (`<= 16` actors)**: For quick CLI tools like [`examples/multicore_actors.aln`](../examples/multicore_actors.aln), stock OS threads finished in **10 ms** vs **14 ms** on ACR in the sample (because ACR initializes its scheduler workers). Stock Alien is simpler and faster to start.
- **Programs requiring features that fail closed under `--acr`**: The compiler rejects the following operations:
  - In-process JIT and sandboxes: `xa-jit-call`, `xa-jit-sandbox*` (distributed TCP nodes `node-listen` and `node-connect` are supported natively under `--acr`).
  - File mapping: `mmap-file`.
- **Formally verified pure cores (`--verify` / `--verify-native`)**: Keep verification-critical algorithms in pure functions with no `!actors` tag; verify them directly with `--verify` / `--verify-native`, then call them from actors as needed.

### High-Leverage Patterns & Anti-Patterns

- **Message sizing**: Keep routine control messages small (fixnums, symbols, small structs/ADTs) or send large immutable payloads as `>= 4 KB` strings/binaries so they take the zero-copy ref-counted `SHARED_BIN` path. Avoid repeatedly sending huge nested lists between actors.
- **Back-pressure**: Set `ALIEN_ACR_MAX_MBOX` to a realistic bound. If a live recipient's mailbox is full,
  `send` (and non-`'kill` `exit-actor` into a `trap-exit` actor) raises an error in the sender without
  blocking or terminating the recipient, while runtime-generated linked `exit` and monitor `down`/`:down`
  notices remain deliverable at cap. A remote message that arrives for a full mailbox is dropped for that
  actor alone (like a send to a dead pid); the node connection never stalls or closes, so other actors on
  the same link are unaffected. Each connection also has a hard 16 MiB pending-byte budget: past 12 MiB only
  actors with an empty mailbox receive new frames (each at most half the remaining budget), so remote frames
  above 12 MiB and bulk data for an actor that is not draining its mailbox are dropped. Use acknowledgements
  or `monitor` when a remote sender needs delivery confirmation.
- **Worker sizing**: Size `ALIEN_ACR_WORKERS` to available physical cores (default `max(1, min(allowed CPUs, online CPUs, 4))`). Oversubscribing workers beyond physical cores adds contention without improving throughput.
- **Dirty I/O sizing**: If your service runs heavy concurrent disk writes/reads alongside actors, raise `ALIEN_ACR_DIRTY_WORKERS` (up to `16`); otherwise keep the default (`2`).
- **Supervisor strategy discipline**:
  - Use `'one-for-one` for independent connection/request handlers.
  - Use `'rest-for-one` for ordered startup pipelines where stage `k+1` depends on stage `k`.
  - Use `'one-for-all` only when sibling actors share an indivisible invariant.
  - Enable `(trap-exit t)` only in supervisors or dedicated coordinator actors - let ordinary worker actors crash cleanly so their supervisor handles recovery.
- **Socket hygiene**: Always pass a finite `timeout-ms` to `acr-tcp-accept`, `acr-tcp-read`, and `acr-tcp-write`, and close every client `fd` on timeout, EOF, and error branches so slots in the 1,048,576-entry handle table are returned promptly.
- **Never disable preemption in production**: `--acr-coop` exists for ablation benchmarks; keep default preemptive scheduling enabled so a single busy loop cannot freeze socket accepts or heartbeats.

### Pre-Flight Checklist for Coding Agents Before Adding `--acr`

Before choosing `build/alien --acr` for a task, verify all 6 items:

1. **Does the program actually use actors (`!actors`) at scale, need supervision (`acr_supervisor`), or need concurrent TCP/Unix sockets (`acr_net` / `unix-*`)?** If it only needs parallel batch CPU work, stay on stock Alien with `par-let`/`pmap`/`pfold` + `with-arena`.
2. **Are any fail-closed primitives used?** Check for `xa-jit-*` and `mmap-file` (`node-listen`/`node-connect` are now supported under `--acr`).
3. **Is `--lib-dir lib` passed** whenever importing `acr_supervisor`, `acr_net`, `acr_http`, `acr_tls`, `acr_ws`, or `acr_cluster`?
4. **Are timeouts and clean closes in place** on every `acr-tcp-*` / `unix-*` and `recv-match` path (`(:after ms ...)`) so actors never leak or hang?
5. **Are capability annotations minimal and accurate** (`!actors`, `!io`, `!net`, `!fs`, plus `!exec` for subprocesses and `!dyn` for `start-supervisor` or `start-supervisor-opts`)?
6. **Have you tested with both `ALIEN_ACR_WORKERS=1` and `ALIEN_ACR_WORKERS=4` (and `-O2`)** to catch any hidden ordering assumptions or race conditions?
