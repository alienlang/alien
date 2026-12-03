# ACR: Alien Concurrent Runtime

[Docs Index](README.md) · [Concurrency Guide](concurrency-guide.md) · [Language Guide](language-guide.md) · [CLI & Tooling](cli-and-tooling.md) · [Compiler Internals](internals.md)

**ACR (Alien Concurrent Runtime)** is Alien's first-party, opt-in M:N preemptive green-actor runtime, invoked via `build/alien --acr` (or `--runtime=acr`) on both `--target x86-64-linux` (default) and `--target aarch64-linux`. Its preemptive reduction scheduling, isolated per-actor heaps, and link/supervisor fault-handling model are inspired by BEAM, while staying 100% native to Alien's compiler, portable AIR IR, and static zero-libc ELF64 toolchain.

For tutorials, runnable examples, and guidance on when to pick ACR vs. stock OS-thread actors or pure fork-join parallelism, see the **[Concurrency Guide](concurrency-guide.md)**.

## 1. Zero stock cost & repository layout

Stock Alien keeps its default OS-thread actor runtime completely unchanged. Default builds (`build/alien` without `--acr`) never invoke ACR codegen or runtime lowering and pay **zero runtime overhead**.

- **Compiler & runtime modules (`src/`)**: `src/xa_acr_driver.aln`, `src/xa_acr_x64_switch.aln`, `src/xa_acr_a64_switch.aln`, `src/xa_acr_links.aln`, `src/xa_acr_runtime.aln`, `src/xa_acr_dirty_io.aln`, `src/xa_acr_reactor.aln`, `src/xa_acr_pass.aln`, `src/xa_acr_compile.aln`, and `src/xa_acr_compile_a64.aln`.
- **Standard libraries (`lib/`)**:
  - `lib/acr_supervisor.aln` (`(import acr_supervisor)`): `link`, `unlink`, `trap-exit`, `exit-actor`, `start-supervisor`, `start-supervisor-opts` (`one-for-one`, `one-for-all`, `rest-for-one`, sliding restart-intensity windows `max-restarts` within `max-seconds`).
  - `lib/acr_net.aln` (`(import acr_net)`): `acr-tcp-listen`, `acr-tcp-accept`, `acr-tcp-connect`, `acr-tcp-read`, `acr-tcp-write`, `acr-tcp-close` (owned 4,096-slot handle table, `MSG_NOSIGNAL`).
- **Tests & benchmarks**:
  - `tests/acr/` (`make test-acr`, `make test-acr-a64`, `tests/acr/run-acr-tests.aln`, `tests/acr/run-acr-a64-tests.aln`).
  - `bench/acr/` (`make bench-acr`, `bench/acr/run_acr_bench.aln`).
- **Actor-free fast-path delegation**: Single-file actor-free programs passed to `--acr` automatically delegate to stock `air-m4b` compilation unless `--no-actor-fastpath` is specified.
- **Verification of runtime routines**: ACR Alien-S v2 runtime routines are lowered via `xa-air-rt-lower-routines`, verified by `xa-air-verify-mod-opts` (`privileged`), and linked against stock Stage 2a routines shaken from merged user + ACR references without overriding stock runtime routines or x64 template table entries.

## 2. Architecture and runtime design

### Per-TC private ACR fields

Stock Alien maps a 131,072-byte (128 KiB) Thread Context (TC) and uses offsets up to `69928`. ACR stores private per-TC state at `TC + 122880` (`0x1E000`, zero-initialized on `mmap`):

| Offset | Field | Purpose |
|---|---|---|
| `122880` | `acr_reds` | Signed remaining reduction budget (default 2000; native main refills to `1<<50` and is never preempted) |
| `122888` | `acr_actor` | `AcrActor*` for green actors; `0` for native main and scheduler workers |
| `122896` | `acr_worker` | Owning `AcrWorker*` for green actors and worker threads; `0` for native main |
| `122904` | `acr_suppress` | Suppression depth (`> 0` defers yields during unwind/startup) |
| `122912` | `acr_pending_yield` | Deferred yield flag set if budget expires while suppressed |
| `122920` | `acr_saved_try` | Saved outer `xa-try` unwind record pointer for `rt_acr_actor_catch` |
| `122928` | `acr_yield_kind` | Switch reason: `1`=preempt, `2`=park, `3`=normal exit, `4`=error exit, `5`=park I/O (`ST_WAITING_IO`) |
| `122936` | `acr_park_dl` | Monotonic absolute nanosecond deadline for `park` (`-1` = infinite, `> 0` = deadline) |

### Context switching (x86-64 FSGSBASE and AArch64 `x28`)

- **Linux x86-64 (`src/xa_acr_x64_switch.aln`)**: `rt_acr_ctx_switch(out_sp_ptr, in_sp, in_tc)` validates preconditions, saves SysV callee-saved GPRs (`rbx`, `rbp`, `r12`..`r15`), stores outgoing SP, switches `GS` to `in_tc`, switches `rsp`, and restores incoming callee-saves. At scheduler initialization, ACR probes `/proc/self/auxv` for `AT_HWCAP2` bit `HWCAP2_FSGSBASE` (overrideable via `ALIEN_ACR_FSGSBASE=0|1`); when supported, `rt_acr_ctx_switch` executes a single `wrgsbase rdx` instruction (`F3 48 0F AE DA`) with zero syscalls, falling back cleanly to checked `arch_prctl(ARCH_SET_GS, in_tc)`.
- **Linux AArch64 (`src/xa_acr_a64_switch.aln`)**: `rt_acr_a64_ctx_switch` saves AAPCS64 integer and FP callee-saves (`x19`..`x27`, `x29`, `x30`, `d8`..`d15`), switches the pinned TC register `x28` in a single register move (`mov x28, x2`, zero syscalls), maintains 16-byte SP alignment, and routes fresh frames through a non-returning trampoline (fail-stop exit `124` on illegal return, `125` on invalid preconditions).

### Isolation, scheduling, work-stealing, pooling, and fault tolerance

- **Isolated heaps & guarded stacks**: Each green actor receives a private 64 KiB initial nursery (grows via stock `rt_gc_grow_for`), a 131,072-byte private TC, and a demand-paged guarded stack (default 256 KiB via `ALIEN_ACR_STACK_KB`, 4 KiB `PROT_NONE` red-zone guard page, soft stack-overflow trap at `TC+504`).
- **M:N scheduler & work-stealing**: `AcrWorker` OS threads (`ALIEN_ACR_WORKERS`, default `min(nproc, 8)`, range `1..64`) use power-of-two-choices spawn placement, acyclic locking (`actor.mbox_lock -> worker.lock`), intrusive active-timer compaction on every loop iteration, and non-blocking `cmpxchg` trylock work-stealing with Dekker idle-worker wakeups (`ALIEN_ACR_WORK_STEAL=1`) so idle workers wake immediately and rebalance CPU-bound actors without deadlock risk.
- **Zero-syscall `(stack, TC)` pooling**: A bounded per-worker freelist (`ALIEN_ACR_POOL_CAP`, default 16) recycles reaped `(stack, TC)` pairs by zeroing live TC metadata (`0..70000` and `122880..122976`) without `mmap`/`munmap` or page-fault churn.
- **Actor descriptors & bounds**: Actor descriptors (`224` bytes) are permanent non-reused tombstones with 32-bit local ID exhaustion checks, bounded live actor count (`ALIEN_ACR_MAX_LIVE`), and bounded per-actor mailbox depth (`ALIEN_ACR_MAX_MBOX`).
- **Distinct `ST_WAITING_IO` (state 5)**: Separates in-flight I/O parks from mailbox/exit wakes so incoming messages or exit signals cannot prematurely wake an actor while the dirty I/O pool or `epoll` reactor owns its request.
- **Crash isolation, links, and supervisors**: Uncaught errors, division by zero, OOM, and stack overflow unwind through `rt_acr_actor_catch`, reclaim heap memory, switch off-stack to the scheduler worker, unlink the actor, propagate links (`src/xa_acr_links.aln`), and deliver zero-GC `(down pid normal|error)` monitor notices. `lib/acr_supervisor.aln` exposes `link`, `unlink`, `trap-exit`, `exit-actor`, `start-supervisor`, and `start-supervisor-opts` supporting `one-for-one`, `one-for-all`, and `rest-for-one` restart strategies with monotonic sliding restart-intensity windows (`max-restarts` within `max-seconds`).

### Bounded dirty I/O pool & dedicated `epoll` reactor

ACR provides two non-blocking I/O engines so scheduler workers never stall on kernel I/O:

- **Bounded dirty I/O thread pool (`src/xa_acr_dirty_io.aln`)**: Maintains `ALIEN_ACR_DIRTY_WORKERS` OS threads (default 2, range `1..16`) offloading `read-file`, `write-file`, `append-file`, `bytes-write-file`, `sys-stat`, `sys-mkdir`, `sys-rename`, and `sys-unlink`. Blocking filesystem calls marshal arguments off-heap, park the calling green actor in `ST_WAITING_IO` (state 5, `yk=5`), run the syscall on a dirty worker, wake the actor via `rt_acr_wake_from_io`, and construct the Alien return value on the actor's own private heap with full GC safety.
- **Dedicated single Linux `epoll` + `eventfd2` reactor (`src/xa_acr_reactor.aln`)**: A single dedicated reactor OS thread multiplexes all 8 non-blocking `unix-*` builtins (`unix-listen`, `unix-connect`, `unix-accept`, `unix-read-line`, `unix-read-line-bounded`, `unix-write`, `unix-write-bounded`, `unix-close`) and all 6 `lib/acr_net.aln` IPv4 TCP primitives (`acr-tcp-listen`, `acr-tcp-accept`, `acr-tcp-connect`, `acr-tcp-read`, `acr-tcp-write`, `acr-tcp-close`) backed by an owned 4,096-slot handle table and `MSG_NOSIGNAL`. The reactor handles both x86-64 (12-byte packed `epoll_event`) and AArch64 (16-byte aligned `epoll_event`) layouts using ABA-free `fd+1` event data, parking actors in `ST_WAITING_IO` with zero worker or dirty-pool stalling.

## 3. Compiler preemption pass and post-RA CFG verifier

`src/xa_acr_pass.aln` runs on AIR-L after Stage 1 optimization and before register allocation (on both x86-64 via `src/xa_acr_compile.aln` and AArch64 via `src/xa_acr_compile_a64.aln`):

1. **Static feature audit (fail-closed)**: Walks all user `call.rt`, `tailcall.rt`, `h.clo.new`, `l.sym.addr`, quotes, data, and `bclo-refs`. Fails closed with `acr-pass:` on unsupported primitives:
   - Distributed TCP nodes: `node-listen`, `node-connect`
   - In-process JIT / sandboxes: `xa-jit-call`, `xa-jit-sandbox*`
   - Stock fork-join / futures: `future`, `force`, `pmap`, `pmap-vec`, `pfold`, `par-run`
   - Subprocesses: `proc-*`, `sys-exec`
   - Unwired blocking I/O & dir/stat calls: `read-line`, `mmap-file`, `sys-lstat`, `sys-readlink`, `sys-getcwd`, `sys-readdir`
2. **Runtime rewriting**: Rewrites stock actor builtins and first-class closures to `rt_acr_*` / `rt_acr_clo_*`, routes all 8 `unix-*` builtins to the `epoll` reactor, routes supported filesystem builtins to `rt_acr_io_*`, and lowers supervision (`lib/acr_supervisor.aln`) and TCP (`lib/acr_net.aln`) hooks directly to `call.rt`/`tailcall.rt`.
3. **Preemption checkpoint insertion**: Finds every AIR-L cycle header via 3-color DFS, verifies no cycle header takes raw `ptr` block parameters, inserts ordinary GC-safepoint `(call.rt (sym rt_acr_poll))` at entry block 0 and every cycle header (omitted only when `--acr-coop` is explicitly requested), and verifies the module with `xa-air-verify-mod-opts`. On x86-64, the `rt_acr_poll` fast path is 5 instructions (`mov r11, gs:[122880]; sub r11, 1; mov gs:[122880], r11; jle rt_acr_poll_slow; ret`).
4. **Post-RA CFG verification**: Runs `xa-acr-verify-post-ra-cfg` after register allocation and peephole optimization on every user function, verifying complete jump-table target coverage (`xjta_*`/`xjtd_*`), zero poll-free cycles, zero unpolled external or indirect tail-jumps from entry or labeled 0-indegree roots, and a finite straight-line bound (`<= 100000` instructions).

## 4. CLI flags and runtime configuration knobs

### `build/alien` ACR CLI flags

| Flag | Description |
|---|---|
| `--acr` *(or `--runtime=acr`)* | Compile and link using the ACR M:N green-actor runtime (`--runtime=stock` is the default). |
| `--acr-workers <N>` | Set scheduler worker count when executing with `--run`. |
| `--acr-coop` | Compile in cooperative mode (omit preemption polls; for benchmarking preemption vs starvation). |
| `--no-actor-fastpath` | Disable automatic delegation to stock `air-m4b` for single-file actor-free programs. |
| `--target <x86-64-linux\|aarch64-linux>` | Select x86-64 (default) or AArch64 ACR codegen and ELF64 output. |

### `ALIEN_ACR_*` runtime environment variables

| Environment variable | Range | Default | Purpose |
|---|---|---|---|
| `ALIEN_ACR_WORKERS` | `1..64` | `min(nproc, 8)` | Scheduler OS worker threads |
| `ALIEN_ACR_BUDGET` | `1..100000000` | `2000` | Reductions per preemptive time slice |
| `ALIEN_ACR_STACK_KB` | `64..2048` | `256` | Demand-paged guarded stack size per green actor |
| `ALIEN_ACR_MAX_LIVE` | `1..1000000` | `100000` | Maximum simultaneous live green actors |
| `ALIEN_ACR_MAX_MBOX` | `1..100000000` | `1000000` | Maximum queued messages per actor mailbox |
| `ALIEN_ACR_FSGSBASE` | `0..1` | `1` (auto) | Enable `wrgsbase` when kernel `HWCAP2_FSGSBASE` is present |
| `ALIEN_ACR_POOL_CAP` | `0..256` | `16` | Per-worker recycled `(stack, TC)` freelist capacity |
| `ALIEN_ACR_WORK_STEAL` | `0..1` | `1` | Enable non-blocking `cmpxchg` work-stealing with Dekker idle-worker wakeup |
| `ALIEN_ACR_DIRTY_WORKERS` | `1..16` | `2` | Bounded dirty I/O worker pool size |

## 5. Verification results and head-to-head benchmarks

### Test gates (`make test-acr`, `make test-acr-a64`)

- **x86-64 (`tests/acr/run-acr-tests.aln --strict`)**: **65/65 PASS, 0 FAIL, 0 SKIP** covering `t01`..`t13` across `-O1`/`-O2` and `W=1`/`W=4`, CPU-hog fairness ablation (`--acr-coop` vs preemptive), work-stealing scaling, FSGSBASE & pool churn, dirty file I/O under `W=1`, links/supervisors (`one-for-one`, `one-for-all`, `rest-for-one`, sliding restart-intensity windows), single-thread `epoll` reactor (64 TCP clients + 16 Unix domain socket clients + concurrent CPU ticker + 20 dirty file reads + timeouts), stock `air-m4b` parity, negative fail-closed rejections, and 100,000 live actors.
- **AArch64 E2E (`tests/acr/run-acr-a64-tests.aln` under `qemu-aarch64`)**: **14/14 PASS** plus `t12` (links & supervisors) and `t13` (TCP + `unix-*` `epoll` reactor + concurrent ticker + dirty I/O) **PASS**, with work-stealing scaling of **`3.12x` to `3.65x`** on `W=4`.

### Head-to-head benchmark (`make bench-acr`, `bench/acr/run_acr_bench.aln`, Linux x86-64, `-O2`)

| Benchmark | Variant | Primary Metric | Wall (ms) | VmHWM / Notes |
| --- | --- | --- | ---: | --- |
| `examples/multicore_actors.aln` | stock `air-m4b -O2` | parity=ok (identical stdout) | 10 | 2,656 KB |
| `examples/multicore_actors.aln` | ACR `-O2` (`W=4`) | parity=ok (identical stdout) | 14 | 2,656 KB |
| `pingpong 50000` | stock `air-m4b` | `8666 ns/hop` | 878 | -- |
| `pingpong 50000` | ACR `W=1` (`FSGSBASE=0`) | `737 ns/hop` | 84 | `arch_prctl` fallback |
| `pingpong 50000` | ACR `W=1` (`FSGSBASE=1`) | **`363 ns/hop` (23.9x faster)** | 50 | **2.03x** from `wrgsbase` |
| `pingpong 50000` | ACR `W=4` (`FSGSBASE=1`) | `412 ns/hop` | 52 | -- |
| `churn 5000` | stock `air-m4b` | `255.20 us/actor` | 1,291 | -- |
| `churn 5000` | ACR `POOL_CAP=0` | `23.04 us/actor` | 128 | 1,328 KB |
| `churn 5000` | ACR `POOL_CAP=16` | **`14.00 us/actor` (18.2x faster)** | 82 | **1.65x** from `(stack, TC)` pooling |
| `fanout 1000` | stock `air-m4b` | `254 ms` (1,001 OS threads) | 269 | 18,592 KB |
| `fanout 1000` | ACR `W=4` | **`157 ms` (1.62x faster, 5 OS threads)** | 169 | 26,560 KB |
| `fanout 10000` | ACR `W=4` | `1747 ms` (5 OS threads) | 1,756 | 306,768 KB |
| `fanout 100000` | ACR `W=4` | **`23.25 s` (100k live actors, 5 OS threads)** | 23,289 | `VmHWM = 3.00 GiB` (~31.4 KB/actor); stock cannot spawn 100k OS threads |
| `hog 200` (CPU hog, `W=1`) | stock `air-m4b` | `p50=20 us`, `p99=52 us` | 12 | OS preemption |
| `hog 200` (CPU hog, `W=1`) | ACR `--acr-coop` | starves `5011 ms` | -- | Cooperative baseline |
| `hog 200` (CPU hog, `W=1`) | ACR preemptive | **`p50=10 us`, `p99=33 us`** | 15 | Preemptive reduction scheduling |
| `t09_work_stealing` (`W=4`) | `WORK_STEAL=0` vs `1` | `2.42x` vs **`3.59x` (up to `4.19x`)** | -- | Dekker idle-worker wakeup (`3.12x-3.65x` AArch64 QEMU) |
| `t13_tcp_epoll_reactor` | x86-64 (`W=1`/`W=4`, `-O1`/`-O2`) & AArch64 QEMU (`W=4`, `-O2`) | 64 TCP + 16 Unix + CPU ticker + 20 dirty reads + timeouts | PASS | Dual-arch single `epoll` + `eventfd2` reactor |
