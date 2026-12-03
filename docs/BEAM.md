# Alien BEAM-style M:N preemptive green-actor runtime

**Status: Experimental Linux x86-64 M:N preemptive green-actor runtime implemented and verified under `experiments/beam/` (P0 + P1a + P1b + P2 local M:N complete; P3 AArch64 and scheduler-aware nonblocking I/O remain future work).**

Alien retains its stock OS-thread actor runtime unchanged. The opt-in BEAM-style runtime multiplexes green actors with private heaps, guarded stacks, and private thread contexts over a bounded pool of Linux worker threads. A compiler pass inserts verified work-budget preemption checkpoints (`rt_beam_poll`) and checks the post-RA x86-64 machine CFG so a CPU-bound actor yields fairly even if it never calls `recv`.

## 1. Zero stock cost invariant

The stock `make all` / `make bootstrap` compiler and shipped tools contain zero BEAM runtime code, flags, passes, data tables, or build dependencies. Plain Alien builds never load or reference anything under `experiments/beam/`.

- **Separate companion build**: `experiments/beam/alien-beam.aln` stitches unmodified `src/xa_compiler_all.aln` with the checked-in `experiments/beam/{driver,x64-switch,beam-runtime,beam-pass,beam-compile}.aln` modules using a stock `alien-compiler`, caching the resulting `beam-compiler` in a private mode-0700 user-owned directory.
- **No user-supplied privileged AIR**: Only checked-in trusted BEAM runtime forms are accepted; the generic manifest bundler is private (`def-`).
- **Live lowering only**: All optional Alien-S v2 runtime routines are lowered live through `xa-air-rt-lower-routines`, verified by stock `xa-air-verify-mod-opts` (`privileged`), and linked against untouched stock Stage 2a routines shaken from merged user + BEAM refs via `xa-air-m4b-stage2-rt-from-refs`. No stock runtime routine is overridden and no x64 template table entry is touched.
- **Verified byte-for-byte parity**: `experiments/beam/stock-cost-check.aln --strict` checks source diff allowlist (with path-separator boundaries), zero forbidden tokens across `Makefile`, `bootstrap/stage0_vm.c`, `src/`, `tools/`, `lib/`, and `lib/exp/`, assembled freshness, byte-for-byte identity of rebuilt `alien-compiler`, `alien`, and `alien-run`, 48 compiled ELFs across `elf`, `air-m4b`, and `aarch64-linux` at `-O1`/`-O2`, O1/O2 runtime output, and `strace` syscall parity (`clone/clone3=0`, `arch_prctl=1`).

## 2. Architecture and memory layout

### Per-TC private BEAM fields
Stock Alien maps a 131072-byte (128 KiB) Thread Context (TC) for main and worker threads, using offsets up to `69928`. BEAM stores private per-TC state at `TC + 122880` (`0x1E000`, zero-initialized on `mmap`):

| Offset | Field | Purpose |
|---|---|---|
| `122880` | `beam_reds` | Signed remaining reduction budget (default 2000; main refills to `1<<50` on first poll and is never preempted) |
| `122888` | `beam_actor` | `BeamActor*` for green actors; always `0` for native main and scheduler workers |
| `122896` | `beam_worker` | Owning `BeamWorker*` for green actors and worker threads; `0` for native main |
| `122904` | `beam_suppress` | Suppression depth (`> 0` defers yields during unwind/startup) |
| `122912` | `beam_pending_yield` | Deferred yield flag set if budget expires while suppressed |
| `122920` | `beam_saved_try` | Saved 6-word outer `xa-try` unwind record pointer for `rt_beam_actor_catch` |
| `122928` | `beam_yield_kind` | Switch reason: `1`=preempt, `2`=park, `3`=normal exit, `4`=error exit (any other value fail-stops) |
| `122936` | `beam_park_dl` | Monotonic absolute nanosecond deadline for `park` (`-1` = infinite, `> 0` = deadline) |

### Execution context and isolation
- **Context switch (`experiments/beam/x64-switch.aln`)**: `rt_beam_ctx_switch(out_sp_ptr, in_sp, in_tc)` validates preconditions, saves the 6 SysV callee-saved GPRs (including `r12`=hp, `r13`=hl, `rbx`/`r14`/`r15`=roots, `rbp`), stores outgoing SP, switches `GS` via checked `arch_prctl(ARCH_SET_GS, in_tc)` (fail-stopping with exit `125` on error before touching `rsp`), then switches `rsp`, restores incoming callee-saves, and returns. Fresh frames synthesized by `rt_beam_ctx_init_frame` start with `rbp=0`, canonical `nil` (`7`) in root registers, SysV 16-byte stack alignment, and a non-returning `rt_beam_ctx_trampoline` (fail-stops with exit `124` if an entry ever returns).
- **Private heaps and guarded stacks**: Each green actor gets a private 64 KiB initial nursery (grows via stock `rt_gc_grow_for` on demand), a full 131072-byte private TC, and a separately mapped guarded stack (default 256 KiB demand-paged via `ALIEN_BEAM_STACK_KB`, with a 4 KiB `PROT_NONE` guard page at the bottom and soft stack-overflow trap at `TC+504 = base + 32768` so deep recursion and 500-deep structural `equal` behave safely without corrupting adjacent memory).
- **Trap routing and off-stack reaping**: Every green actor executes inside `rt_b_xa_try` with `TC+63392 = rt_beam_actor_catch`. Uncaught errors, division-by-zero, OOM, and stack-overflow traps unwind cleanly, reclaim the dying actor's private heap (rewinding `hp`/`hl`), and switch off-stack to the owning scheduler worker. The scheduler unmaps the actor's guarded stack and 131072-byte TC off-stack, unlinks its hash-table entry, drains unread messages, marks the permanent tombstone `ST_REAPED`, and delivers zero-GC `(down pid normal|error)` monitor notifications.

### M:N scheduling, locking, and timers
- **Bounded workers and placement**: Lazy initialization spawns `N` worker OS threads (`ALIEN_BEAM_WORKERS`, default `min(online_cpus, 4)`, range `1..64`) with a futex-backed `w.ready` startup handshake. Spawns place green actors via lock-free power-of-two-choices over worker loads. Native `main` remains on its OS thread (`id=1`, `ST_NATIVE_MAIN`) and bridges via lock-protected mailboxes and futex wakeups.
- **Strict acyclic lock hierarchy**: `beam_tbl_lock` and `beam_desc_lock` never nest any other lock. Message delivery and park commit always lock `actor.mbox_lock -> worker.lock`. This prevents deadlocks, lost wakeups during `Running -> Parking -> Waiting`, and double-enqueues.
- **Permanent descriptors and ID bounds**: 176-byte `BeamActor` descriptors are allocated from chunked `mmap` pools and retained as tombstones until process exit (never freed or recycled). Local actor IDs are never reissued and fail closed before 32-bit wrap. Live actor count (`ALIEN_BEAM_MAX_LIVE`, default `100000`) and per-actor mailbox depth (`ALIEN_BEAM_MAX_MBOX`, default `1000000`) are bounded.
- **Intrusive active-timer list**: Waiting actors with deadlines (`recv-timeout`, `recv-match :after`) link intrusively into their owning worker's timer list (`in_timer_list` flag prevents duplicates; message wake clears `timer_dl = 0` under `w.lock`). Workers scan and compact the timer list on every loop iteration so expired timers wake promptly even when the runnable queue is saturated. Note that the deterministic P0 reference model (`experiments/beam/scheduler-model.aln`) models single-scheduler `(actor_id, wait_epoch, deadline)` transitions and generational PIDs as a simplified specification, while the M:N runtime uses permanent non-reused tombstones and intrusive lazy-pruned per-worker timer lists.

## 3. Compiler preemption pass and post-RA CFG verification

`experiments/beam/beam-pass.aln` runs on AIR-L after Stage 1 optimization (after TCO, inlining, and loop lowering) and before register allocation:

1. **Static feature audit**: Walks all user `call.rt`, `tailcall.rt`, `h.clo.new`, `l.sym.addr`, quotes, data, and `bclo-refs`. Fails closed with `beam-pass:` on unsupported blocking or conflicting primitives: distributed TCP (`node-listen`, `node-connect`), JIT/sandboxes (`xa-jit-*`), stock parallel pools (`future`, `force`, `pmap`, `pmap-vec`, `pfold`, `par-run`), subprocesses (`proc-*`, `sys-exec`), Unix sockets (`unix-*`), and blocking filesystem/stdin I/O (`read-line`, `read-file`, `write-file`, `append-file`, `bytes-write-file`, `mmap-file`, `sys-stat`, `sys-lstat`, `sys-readlink`, `sys-getcwd`, `sys-mkdir`, `sys-rename`, `sys-unlink`, `sys-readdir`).
2. **Actor ABI & first-class closure rewriting**: Rewrites `rt_b_{self,spawn,send,recv,recv_timeout,recv_mbox_raw,monitor}` to `rt_beam_*` and rewrites first-class actor closure references (`h.clo.new`) to `__beam_b_*` / `rt_beam_clo_*`. Stock `recv-match` stash/deadline helpers (`rt_b_recv_stash_take`, `rt_b_recv_stash_put`, `rt_b_recv_deadline`) operate purely on private TC slots and work natively.
3. **Checkpoint insertion**: Runs 3-color DFS across all AIR-L blocks to find every cycle-header block, verifies no cycle header has raw `ptr`-typed block parameters, and inserts ordinary GC-safepoint `(call.rt (sym rt_beam_poll))` at entry block 0 (after any leading `l.clo.self`) and at every cycle header. Rebuilds each function via `xa-air-opt-rebuild-fn` and verifies the rewritten module with stock `xa-air-verify-mod-opts`.
4. **Fast-path poll**: `rt_beam_poll` is 5 x86-64 instructions (`mov r11, gs:[122880]; sub r11, 1; mov gs:[122880], r11; jle rt_beam_poll_slow; ret`).
5. **Post-RA x86-64 machine CFG verifier**: Runs after peephole optimization on every user function (including top-level init). Splits emitted x86-64 IR into machine blocks (splitting at `rt_beam_poll` and terminating on known noreturn traps), verifies all local switch jump-table targets (`xjta_*`/`xjtd_*`) are claimed, rejects any poll-free cycle across the entire function, rejects any external or indirect tail-jump (`jmp` / `jmp-r`) reachable from entry or any labeled 0-indegree root without crossing a poll, and checks a finite straight-line instruction bound (`<= 100000`). Individual native runtime builtins run atomically without internal preemption.

## 4. Supported feature matrix and configuration

- **Supported**: `spawn`, `self`, `send`, `recv`, `recv-timeout`, `recv-match` (with `:when` guards, `:after` timeouts, stashing, `nil` messages), `monitor`, `pidp`, `make-pid`, first-class actor builtin closures (`funcall`/`apply`), nested `xa-try`, `with-arena`, `catch-return`, `print`, `print-err`, `sys-time-ns`, `cli-args`, `sys-argv`, full pure/numeric/collection/SIMD language core, `-O1` and `-O2`, `--gc-size`.
- **Rejected fail-closed at compile time**: `node-listen`, `node-connect`, `xa-jit-*`, `future`, `force`, `pmap`, `pmap-vec`, `pfold`, `par-run`, `proc-*`, `unix-*`, `sys-exec`, `read-line`, and blocking filesystem I/O (`read-file`, `write-file`, `append-file`, `mmap-file`, `sys-*` fs calls).
- **Runtime env knobs**: `ALIEN_BEAM_WORKERS` (`1..64`, default `min(cpus, 4)`), `ALIEN_BEAM_BUDGET` (`1..100000000`, default `2000`), `ALIEN_BEAM_STACK_KB` (`64..2048`, default `256`), `ALIEN_BEAM_MAX_LIVE` (`1..1000000`, default `100000`), `ALIEN_BEAM_MAX_MBOX` (`1..100000000`, default `1000000`).

## 5. Verification results and measured performance

All results measured on Linux x86-64 (`devvm49050`) against pinned base `7bad4f2` (and pre-rebase base `9ec5a7c`):

- **Zero-stock-cost parity (`experiments/beam/stock-cost-check.aln --strict`)**: **62/62 PASS** against pinned `9ec5a7c` (including 30 pre-change snapshot ELFs + 18 private fixture ELFs) and **32/32 PASS, 0 FAIL, 0 SKIP** against clean `git archive 7bad4f2`. Independently rebuilt stock `alien-compiler` (verified Stage-2 == Stage-3 fixed point), `alien`, `alien-run`, and all compiled ELFs (`elf`, `air-m4b`, `aarch64-linux`, `-O1`/`-O2`) are byte-for-byte identical; actorless `strace` reports `clone/clone3=0`, `arch_prctl=1`.
- **P0 native probe (`experiments/beam/build.aln`)**: 10/10 manifest negative rejections, ASM signature rejection, integrated relocation + guarded-stack/TC switch probe (`trace=SASBSaSbS`, return to host), and 6/6 standalone negative fail-stop modes (including `ARCH_SET_GS` `-EPERM` and `PROT_NONE` `SIGSEGV`) all PASS.
- **Full end-to-end BEAM suite (`experiments/beam/run-beam-tests.aln --strict --scale-100k`)**: **45/45 PASS, 0 FAIL, 0 SKIP**:
  - `alien-beam.aln` CLI `--help` and end-to-end compile+run.
  - `xa-beam-selftest-all` (manifest, ASM signature, 25 runtime routines AIR-verified, compiler pass + post-RA CFG mutant rejections).
  - Deterministic scheduler model (`scheduler-model-test.aln`, 11/11 at `-O1` and `-O2`, including lost-wakeup, double-enqueue, and stale-timer mutants).
  - `t01..t07` across `-O1`/`-O2` and `ALIEN_BEAM_WORKERS=1`/`4`, with exact stock `air-m4b` stdout & exit-code parity on `t01, t03, t04, t05, t06`.
  - **CPU-hog fairness (`t02_cpu_hog_fairness -O2`)**: 200 ping-pong rounds while a 2-billion-iteration non-receiving tight loop spins concurrently. Pre-declared pass threshold: `p99_us < 50000` (50 ms) and hog still running. Measured at `W=1`: **`p50 = 12 us`, `p99 = 35 us`, `max = 36 us`** (total 17 ms vs `--coop` starving for 5,009 ms and failing). Measured at `W=4`: **`p50 = 19 us`, `p99 = 137 us`, `max = 142 us`**.
  - **Forced budget=1 + GC64K stress (`t03`)**: 8 actors yielding on every function entry and loop iteration under `--gc-size 65536` with mixed boxed/`i64`/`f64`, variadics, closures, mutual TCO, `with-arena`, and nested `xa-try`: exact checksum `214581` matching stock.
  - **Crash isolation (`t05`)**: normal exit, `(error "boom")`, div-by-zero, deep stack overflow, dead PID `noproc`, 500-deep recursive `equal`, and healthy sibling survival all PASS.
  - **Negative compile rejections (`t08`)**: `node-listen`, `future`, `sys-exec`, `read-file`, and aliased first-class `sys-exec` all fail closed with `beam-pass:` and leave no partial ELF.
  - **100,000-actor M:N scale (`t07 -- 100000`, `ALIEN_BEAM_WORKERS=4`)**: 5,000-hop ring + **100,000 simultaneously live green actors** at a barrier + 2,000 monitored spawn/exit churn completed in **49.2 s**, **`VmHWM = 3,224,528 KB` (~32 KB/actor)**, **`peak_threads = 5`** (1 main + 4 workers; bound `<= 6`).

## 6. Remaining future work (P3)

- AArch64 green context switch (pinned `x28` TC switching) and AArch64 runtime testing.
- Optional work-stealing across workers and FSGSBASE fast-path `wrgsbase` when CPUID/kernel support is detected.
- Nonblocking epoll/eventfd socket I/O and bounded dirty worker pool for blocking syscalls.
- Actor-free fast-path delegation in `alien-beam.aln` to stock compilation when a program is proven actor-free.
