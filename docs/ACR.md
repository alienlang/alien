# ACR: Alien Concurrent Runtime

ACR (Alien Concurrent Runtime) is an opt-in, M:N preemptive green-actor runtime and companion compiler for Alien, implemented entirely under [`experiments/acr/`](../experiments/acr/) with zero stock cost. Its preemptive reduction scheduling, isolated actor heaps, and link/supervisor fault-handling model are inspired by BEAM, while staying 100% native to Alien's compiler, AIR IR, and static ELF64 toolchain.

Stock Alien keeps its OS-thread actor runtime completely unchanged. Plain `make all` and `make bootstrap` builds never load, compile, or reference anything under [`experiments/acr/`](../experiments/acr/).

## 1. Zero stock cost invariant

The stock compiler and shipped tools contain zero ACR code, flags, passes, data tables, or build dependencies.

- [`experiments/acr/alien-acr.aln`](../experiments/acr/alien-acr.aln) builds a separate companion `acr-compiler` by stitching unmodified [`src/xa_compiler_all.aln`](../src/xa_compiler_all.aln) with the checked-in [`experiments/acr/driver.aln`](../experiments/acr/driver.aln), [`x64-switch.aln`](../experiments/acr/x64-switch.aln), [`acr-links.aln`](../experiments/acr/acr-links.aln), [`acr-runtime.aln`](../experiments/acr/acr-runtime.aln), [`acr-dirty-io.aln`](../experiments/acr/acr-dirty-io.aln), [`acr-pass.aln`](../experiments/acr/acr-pass.aln), and [`acr-compile.aln`](../experiments/acr/acr-compile.aln) modules, caching the binary in a private mode-0700 user-owned directory keyed by SHA-256.
- Only checked-in trusted ACR runtime forms are compiled; the generic manifest bundler is private (`def-`).
- All 57 Alien-S v2 runtime routines are lowered live via [`xa-air-rt-lower-routines`](../src/xa_air_rt.aln#L2893), verified by stock [`xa-air-verify-mod-opts`](../src/xa_air.aln#L7632) (`privileged`), and linked against untouched stock Stage 2a routines shaken from merged user + ACR references. No stock runtime routine is overridden and no x64 template table entry is touched.
- [`experiments/acr/stock-cost-check.aln`](../experiments/acr/stock-cost-check.aln) (`--strict`) verifies the diff allowlist (with path-separator boundaries), zero forbidden hook tokens across [`Makefile`](../Makefile), [`bootstrap/stage0_vm.c`](../bootstrap/stage0_vm.c), [`src/`](../src/), [`tools/`](../tools/), [`lib/`](../lib/), and [`lib/exp/`](../lib/exp/), byte-for-byte identity of independently rebuilt `alien-compiler`, `alien`, `alien-run`, and compiled ELFs across `elf`, `air-m4b`, and `aarch64-linux` at `-O1`/`-O2`, runtime output parity, and `strace` actorless syscall parity (`clone/clone3=0`, `arch_prctl=1`).

## 2. Architecture and runtime design

### Per-TC private ACR fields

Stock Alien maps a 131072-byte (128 KiB) Thread Context (TC) and uses offsets up to `69928`. ACR stores private per-TC state at `TC + 122880` (`0x1E000`, zero-initialized on `mmap`):

| Offset | Field | Purpose |
|---|---|---|
| `122880` | `acr_reds` | Signed remaining reduction budget (default 2000; native main refills to `1<<50` and is never preempted) |
| `122888` | `acr_actor` | `AcrActor*` for green actors; `0` for native main and scheduler workers |
| `122896` | `acr_worker` | Owning `AcrWorker*` for green actors and worker threads; `0` for native main |
| `122904` | `acr_suppress` | Suppression depth (`> 0` defers yields during unwind/startup) |
| `122912` | `acr_pending_yield` | Deferred yield flag set if budget expires while suppressed |
| `122920` | `acr_saved_try` | Saved outer [`xa-try`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15) unwind record pointer for [`rt_acr_actor_catch`](../experiments/acr/acr-runtime.aln#L1002) |
| `122928` | `acr_yield_kind` | Switch reason: `1`=preempt, `2`=park, `3`=normal exit, `4`=error exit, `5`=park I/O |
| `122936` | `acr_park_dl` | Monotonic absolute nanosecond deadline for `park` (`-1` = infinite, `> 0` = deadline) |

### Context switching (x86-64 FSGSBASE and AArch64 `x28`)

- On Linux x86-64 ([`experiments/acr/x64-switch.aln`](../experiments/acr/x64-switch.aln)), [`rt_acr_ctx_switch`](../experiments/acr/x64-switch.aln#L80)`(out_sp_ptr, in_sp, in_tc)` validates preconditions, saves SysV callee-saved GPRs (`rbx`, `rbp`, `r12`..`r15`), stores outgoing SP, switches `GS` to `in_tc`, switches `rsp`, and restores incoming callee-saves. During scheduler initialization, ACR probes `/proc/self/auxv` for `AT_HWCAP2` bit `HWCAP2_FSGSBASE` (overrideable via `ALIEN_ACR_FSGSBASE=0|1`); when supported, [`rt_acr_ctx_switch`](../experiments/acr/x64-switch.aln#L80) executes a single `wrgsbase rdx` instruction (`F3 48 0F AE DA`) with zero syscalls, falling back cleanly to checked `arch_prctl(ARCH_SET_GS, in_tc)`.
- On Linux AArch64 ([`experiments/acr/a64-switch.aln`](../experiments/acr/a64-switch.aln)), [`rt_acr_a64_ctx_switch`](../experiments/acr/a64-switch.aln#L163) saves AAPCS64 integer and FP callee-saves (`x19`..`x27`, `x29`, `x30`, `d8`..`d15`), switches the pinned TC register `x28` in one register move (`mov x28, x2`, zero syscalls), maintains 16-byte SP alignment, and routes fresh frames through a non-returning trampoline (fail-stop exit `124` on illegal return, `125` on invalid preconditions).

### Isolation, scheduling, pooling, and fault tolerance

- Each green actor receives a private 64 KiB initial nursery (grows via stock [`rt_gc_grow_for`](../src/xa_air_rt_w1_sys.aln#L2359)), a 131072-byte private TC, and a demand-paged guarded stack (default 256 KiB via `ALIEN_ACR_STACK_KB`, 4 KiB `PROT_NONE` guard page, soft stack-overflow trap at `TC+504`).
- `AcrWorker` threads (`ALIEN_ACR_WORKERS`, default `min(cpus, 4)`, range `1..64`) use power-of-two-choices spawn placement, acyclic locking (`actor.mbox_lock -> worker.lock`), intrusive active-timer compaction on every loop iteration, and non-blocking `cmpxchg` trylock work-stealing (`ALIEN_ACR_WORK_STEAL=1`) so idle workers rebalance CPU-bound actors without deadlock risk.
- A bounded per-worker freelist (`ALIEN_ACR_POOL_CAP`, default 16) recycles reaped `(stack, TC)` pairs by zeroing live TC metadata (`0..70000` and `122880..122976`) without `mmap`/`munmap` or page-fault churn.
- Actor descriptors (`224` bytes) are permanent non-reused tombstones with 32-bit local ID exhaustion checks, bounded live actor count (`ALIEN_ACR_MAX_LIVE`), and bounded per-actor mailbox depth (`ALIEN_ACR_MAX_MBOX`).
- Uncaught errors, div-by-zero, OOM, and stack overflow unwind through [`rt_acr_actor_catch`](../experiments/acr/acr-runtime.aln#L1002), reclaim heap memory, switch off-stack to the scheduler worker, unlink the actor, propagate links ([`experiments/acr/acr-links.aln`](../experiments/acr/acr-links.aln)), and deliver zero-GC `(down pid normal|error)` monitor notices.
- [`experiments/acr/supervisor.aln`](../experiments/acr/supervisor.aln) exposes [`link`](../experiments/acr/supervisor.aln#L32), [`unlink`](../experiments/acr/supervisor.aln#L36), [`trap-exit`](../experiments/acr/supervisor.aln#L40), [`exit-actor`](../experiments/acr/supervisor.aln#L44), and a `one-for-one` supervisor ([`start-supervisor`](../experiments/acr/supervisor.aln#L216)) that automatically restarts crashing children up to `max-restarts` while healthy siblings keep running.

### Nonblocking dirty I/O pool and `epoll`

[`experiments/acr/acr-dirty-io.aln`](../experiments/acr/acr-dirty-io.aln) maintains a bounded dirty I/O thread pool (`ALIEN_ACR_DIRTY_WORKERS`, default 2, range `1..16`) plus raw Linux `epoll_create1`/`epoll_ctl`/`epoll_wait`/`eventfd2` support ([`rt_acr_epoll_wait_fd`](../experiments/acr/acr-dirty-io.aln#L588)). Blocking filesystem builtins ([`read-file`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15), [`write-file`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15), [`append-file`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15), [`bytes-write-file`](api-reference.md#5-sse2-byte-scanners--immutable-binary-operations-12), [`sys-stat`](api-reference.md#os-filesystem--process-syscalls), [`sys-mkdir`](api-reference.md#os-filesystem--process-syscalls), [`sys-rename`](api-reference.md#os-filesystem--process-syscalls), [`sys-unlink`](api-reference.md#os-filesystem--process-syscalls)) marshal arguments off-heap, park the calling green actor (`ST_WAITING`, `yk=5`), run the syscall on a dirty worker, wake the actor via [`rt_acr_wake_from_io`](../experiments/acr/acr-runtime.aln#L830), and construct the Alien return value on the actor's own private heap with full GC safety. Scheduler worker threads never stall on file I/O.

## 3. Compiler preemption pass and post-RA CFG verifier

[`experiments/acr/acr-pass.aln`](../experiments/acr/acr-pass.aln) runs on AIR-L after Stage 1 optimization and before register allocation:

1. Walks all user `call.rt`, `tailcall.rt`, `h.clo.new`, `l.sym.addr`, quotes, data, and `bclo-refs`. Fails closed with `acr-pass:` on unsupported primitives ([`node-listen`](api-reference.md#os-thread-actors--distributed-tcp-nodes), [`node-connect`](api-reference.md#os-thread-actors--distributed-tcp-nodes), `xa-jit-*`, [`future`](api-reference.md#zero-capability-pure-concurrency), [`force`](api-reference.md#zero-capability-pure-concurrency), [`pmap`](api-reference.md#os-thread-actors--distributed-tcp-nodes), [`pmap-vec`](api-reference.md#zero-capability-pure-concurrency), [`pfold`](api-reference.md#zero-capability-pure-concurrency), `par-run`, [`proc-*`](api-reference.md#os-filesystem--process-syscalls), [`unix-*`](api-reference.md#generation-pinned-af_unix-domain-sockets-8), [`sys-exec`](api-reference.md#os-filesystem--process-syscalls), [`read-line`](api-reference.md#higher-order-call-parsing-formatting-error-trapping--io-15), [`mmap-file`](api-reference.md#os-filesystem--process-syscalls), `sys-lstat`, `sys-readlink`, `sys-getcwd`, `sys-readdir`).
2. Rewrites stock actor builtins and first-class closures to `rt_acr_*` / `rt_acr_clo_*`, routes supported filesystem builtins to `rt_acr_io_*`, and lowers supervision/epoll hooks (`__acr_rt_*`) directly to `call.rt`/`tailcall.rt`.
3. Finds every AIR-L cycle header via 3-color DFS, verifies no cycle header takes raw `ptr` block parameters, inserts ordinary GC-safepoint `(call.rt (sym rt_acr_poll))` at entry block 0 and every cycle header, and verifies the module with stock [`xa-air-verify-mod-opts`](../src/xa_air.aln#L7632). The [`rt_acr_poll`](../experiments/acr/acr-runtime.aln#L116) fast path is 5 x86-64 instructions (`mov r11, gs:[122880]; sub r11, 1; mov gs:[122880], r11; jle rt_acr_poll_slow; ret`, branching to [`rt_acr_poll_slow`](../experiments/acr/acr-runtime.aln#L1149)).
4. Runs [`xa-acr-verify-post-ra-cfg`](../experiments/acr/acr-pass.aln#L910) after register allocation and peephole optimization on every user function, verifying complete jump-table target coverage (`xjta_*`/`xjtd_*`), zero poll-free cycles, zero unpolled external or indirect tail-jumps from entry or labeled 0-indegree roots, and a finite straight-line bound (`<= 100000` instructions).
5. In [`experiments/acr/alien-acr.aln`](../experiments/acr/alien-acr.aln), strictly actor-free single-file programs automatically delegate to stock `alien-compiler` (opt out with `--no-actor-fastpath`).

## 4. Runtime configuration knobs

| Environment variable | Range | Default | Purpose |
|---|---|---|---|
| `ALIEN_ACR_WORKERS` | `1..64` | `min(cpus, 4)` | Scheduler OS worker threads |
| `ALIEN_ACR_BUDGET` | `1..100000000` | `2000` | Reductions per preemptive time slice |
| `ALIEN_ACR_STACK_KB` | `64..2048` | `256` | Demand-paged guarded stack size per green actor |
| `ALIEN_ACR_MAX_LIVE` | `1..1000000` | `100000` | Maximum simultaneous live green actors |
| `ALIEN_ACR_MAX_MBOX` | `1..100000000` | `1000000` | Maximum queued messages per actor mailbox |
| `ALIEN_ACR_FSGSBASE` | `0..1` | `1` (auto) | Enable `wrgsbase` when kernel `HWCAP2_FSGSBASE` is present |
| `ALIEN_ACR_POOL_CAP` | `0..256` | `16` | Per-worker recycled `(stack, TC)` freelist capacity |
| `ALIEN_ACR_WORK_STEAL` | `0..1` | `1` | Enable non-blocking cross-worker work stealing |
| `ALIEN_ACR_DIRTY_WORKERS` | `1..16` | `2` | Bounded dirty I/O worker pool size |

## 5. Verification results and head-to-head benchmarks

All results measured on Linux x86-64 (`devvm49050`) against `origin/main` (`66fb6a8`):

- [`experiments/acr/run-acr-tests.aln`](../experiments/acr/run-acr-tests.aln) (`--strict --scale-100k`): **57/57 PASS, 0 FAIL, 0 SKIP** (`t01`..`t11` across `-O1`/`-O2` and `W=1`/`W=4`, [`xa-acr-selftest-all`](../experiments/acr/acr-compile.aln#L278) 5/5 over 57 AIR-verified routines, [`scheduler-model-test.aln`](../experiments/acr/scheduler-model-test.aln) O1 & O2, CPU-hog fairness ablation, stock `air-m4b` parity on `t01, t03, t04, t05, t06`, 5/5 negative rejections, and 100,000 simultaneous live green actors in **28.7 s** on 5 OS threads at `VmHWM = 3,231,260 KB`).
- [`experiments/acr/tests/t12_links_supervisor.aln`](../experiments/acr/tests/t12_links_supervisor.aln): PASS at both `-O1` and `-O2` ([`link`](../experiments/acr/supervisor.aln#L32), [`unlink`](../experiments/acr/supervisor.aln#L36), [`trap-exit`](../experiments/acr/supervisor.aln#L40), cascading kill, and `one-for-one` supervisor restarting a crashing child twice while sibling stays alive).
- [`experiments/acr/build.aln`](../experiments/acr/build.aln): x86-64 native relocation + guarded-stack/TC switch probe (`trace=SASBSaSbS`) and 6/6 negative fail-stop modes PASS.
- [`experiments/acr/build-a64.aln`](../experiments/acr/build-a64.aln): AArch64 green context-switch probe (`trace=SASBSaSbS`, `x28` TC switch, GPR + `d8..d15` preservation) and 6/6 negative fail-stop modes PASS under `/usr/local/bin/qemu-aarch64`.
- [`experiments/acr/stock-cost-check.aln`](../experiments/acr/stock-cost-check.aln) (`--strict`): byte-for-byte parity PASS with 0 failures and 0 skips.

### Head-to-head benchmark ([`experiments/acr/bench/run_acr_bench.aln`](../experiments/acr/bench/run_acr_bench.aln), `-O2`)

| Benchmark | Variant | Primary Metric | Wall (ms) | VmHWM (KB) |
| --- | --- | --- | ---: | ---: |
| [`examples/multicore_actors.aln`](../examples/multicore_actors.aln) | stock `air-m4b -O2` | parity=ok | 10 | 2656 |
| [`examples/multicore_actors.aln`](../examples/multicore_actors.aln) | ACR `-O2` (`W=4`) | parity=ok (identical stdout) | 14 | 2656 |
| `pingpong 50000` | stock `air-m4b` | `8666 ns/hop` | 878 | -- |
| `pingpong 50000` | ACR `W=1` (`FSGSBASE=0`) | `737 ns/hop` | 84 | -- |
| `pingpong 50000` | ACR `W=1` (`FSGSBASE=1`) | **`363 ns/hop` (23.9x faster)** | 50 | -- |
| `pingpong 50000` | ACR `W=4` (`FSGSBASE=1`) | `412 ns/hop` | 52 | -- |
| `churn 5000` | stock `air-m4b` | `255.20 us/actor` | 1291 | -- |
| `churn 5000` | ACR `POOL_CAP=0` | `23.04 us/actor` | 128 | 1328 |
| `churn 5000` | ACR `POOL_CAP=16` | **`14.00 us/actor` (18.2x faster)** | 82 | -- |
| `fanout 1000` | stock `air-m4b` | `254 ms` (1001 OS threads) | 269 | 18592 |
| `fanout 1000` | ACR `W=4` | `157 ms` (5 OS threads) | 169 | 26560 |
| `fanout 10000` | ACR `W=4` | `1747 ms` (5 OS threads) | 1756 | 306768 |
| `fanout 100000` | ACR `W=4` | **`23250 ms` (5 OS threads, ~31.4 KB/actor)** | 23289 | 3142048 |
| `hog 200` (CPU hog) | stock `air-m4b` | `p50=20 us`, `p99=52 us`, `max=94 us` | 12 | -- |
| `hog 200` (CPU hog) | ACR `W=1` | **`p50=10 us`, `p99=33 us`, `max=142 us`** | 15 | -- |
| `hog 200` (CPU hog) | ACR `W=4` | `p50=19 us`, `p99=68 us`, `max=99 us` | 18 | -- |
| `t09_work_stealing` (`W=4`) | `WORK_STEAL=0` vs `1` | `2.42x` vs **`3.40x`** speedup, max ping `109` -> **`66 us`** | 247 vs 189 | -- |
