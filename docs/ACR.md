# ACR: Alien Concurrent Runtime

[Docs Index](README.md) · [Concurrency Guide](concurrency-guide.md) · [Language Guide](language-guide.md) · [CLI & Tooling](cli-and-tooling.md) · [Compiler Internals](internals.md)

**ACR (Alien Concurrent Runtime)** is Alien's first-party, opt-in M:N preemptive green-actor runtime, invoked via `build/alien --acr` (or `--runtime=acr`) on both `--target x86-64-linux` (default) and `--target aarch64-linux`. Its preemptive reduction scheduling, isolated per-actor heaps, and link/supervisor fault-handling model are inspired by BEAM, while staying 100% native to Alien's compiler, portable AIR IR, and static zero-libc ELF64 toolchain.

For tutorials, runnable examples, and guidance on when to pick ACR vs. stock OS-thread actors or pure fork-join parallelism, see the **[Concurrency Guide](concurrency-guide.md)**.

## 1. Zero stock cost & repository layout

Stock Alien keeps its default OS-thread actor runtime completely unchanged. Default builds (`build/alien` without `--acr`) never invoke ACR codegen or runtime lowering and pay **zero runtime overhead**.

- **Compiler & runtime modules (`src/`, 11 of 29 `COMPILER_MODULES`)**: `src/xa_acr_driver.aln`, `src/xa_acr_x64_switch.aln`, `src/xa_acr_a64_switch.aln`, `src/xa_acr_links.aln`, `src/xa_acr_runtime.aln`, `src/xa_acr_dirty_io.aln`, `src/xa_acr_reactor.aln`, [`src/xa_acr_par.aln`](../src/xa_acr_par.aln), `src/xa_acr_pass.aln`, `src/xa_acr_compile.aln`, and `src/xa_acr_compile_a64.aln`.
- **Standard libraries (`lib/`)**:
  - `lib/acr_supervisor.aln` (`(import acr_supervisor)`): `link`, `unlink`, `trap-exit`, `exit-actor`, `start-supervisor`, `start-supervisor-opts` (`one-for-one`, `one-for-all`, `rest-for-one`, sliding restart-intensity windows `max-restarts` within `max-seconds`).
  - [`lib/acr_net.aln`](../lib/acr_net.aln) (`(import acr_net)`): TCP over IPv4/IPv6, UDP over IPv4/IPv6, and DNS (A and AAAA queries).
  - [`lib/acr_http.aln`](../lib/acr_http.aln) (`(import acr_http)`): HTTP/1.1 client and supervised server, keep-alive, routing, chunked output, and Server-Sent Events (SSE).
  - [`lib/acr_tls.aln`](../lib/acr_tls.aln) (`(import acr_tls)`): Zero-dependency pure-Alien RFC 8446 TLS 1.3 (`TLS_CHACHA20_POLY1305_SHA256`, X25519, HKDF-SHA256, SHA-512, Ed25519, structural X.509 SPKI key pinning, OpenSSL 3.x interop) and HTTPS client/server.
- **Tests & benchmarks**:
  - `tests/acr/` (`make test-acr`, `make test-acr-a64`, `tests/acr/run-acr-tests.aln`, `tests/acr/run-acr-a64-tests.aln`).
  - [`bench/acr/`](../bench/acr/): `make bench-acr` runs the [harness](../bench/acr/run_acr_bench.aln) against the [actor workloads](../bench/acr/acr_vs_stock.aln).
- **Actor-free fast-path delegation**: The driver can delegate standalone x86-64 `--file` builds to stock compilation if the [`xac-acr-source-actor-free-p`](../tools/xa_cli.aln#L3170) sees no actor, import, parallelism, socket, or supported blocking-I/O markers (matched case-insensitively, because the reader folds symbol case). AArch64, `--acr-coop`, `--acr-workers`, and `--no-actor-fastpath` bypass delegation.
- **Verification of runtime routines**: ACR Alien-S v2 runtime routines are lowered via `xa-air-rt-lower-routines`, verified by `xa-air-verify-mod-opts` (`privileged`), and linked against stock runtime routines shaken from merged user + ACR references without overriding stock runtime routines or x64 template table entries.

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
- **Linux AArch64 (`src/xa_acr_a64_switch.aln`)**: `rt_acr_a64_ctx_switch` saves AAPCS64 integer and FP callee-saves (`x19`..`x27`, `x29`, `x30`, `d8`..`d15`), switches the TC in both `x28` and `TPIDR_EL0` without syscalls, maintains 16-byte SP alignment, and routes fresh frames through a non-returning trampoline (fail-stop exit `124` on illegal return, `125` on invalid preconditions).

### Isolation, scheduling, work-stealing, pooling, and fault tolerance

- **Isolated heaps & guarded stacks**: Each green actor receives a private 64 KiB initial nursery (grows via stock `rt_gc_grow_for`), a 131,072-byte private TC, and a demand-paged guarded stack: `ALIEN_ACR_STACK_KB` (default 256 KiB) of usable stack above the soft stack-overflow trap at `TC+504`, plus a guard margin below it made of a 4 KiB `PROT_NONE` red-zone guard page, 256 KiB of headroom for the stock runtime's unguarded routines, and the largest frame any compiled user function claims (`acr_max_frame`, computed by `src/xa_acr_compile.aln`), shared across both `spawn` (`src/xa_acr_runtime.aln`) and `future`/`pmap` (`src/xa_acr_par.aln`). In addition, `rt_w1d_eq_rec` enforces a stack floor loaded once per top-level comparison (`TC+504` on non-ACR stacks, and 16 KiB above the `PROT_NONE` guard page on ACR stacks), so deep recursion, deep `equal`, deep map keys, and large frames fail only their own actor cleanly instead of crashing the VM (`t15_small_stack_deep_equal`, `t16_guard_headroom`).
- **M:N scheduler & work-stealing**: `AcrWorker` OS threads (`ALIEN_ACR_WORKERS`, default `max(1, min(online CPUs, 4))`, range `1..64`) use power-of-two-choices spawn placement, acyclic locking (`actor.mbox_lock -> worker.lock`), intrusive active-timer compaction on every loop iteration, and non-blocking `cmpxchg` trylock work-stealing with Dekker idle-worker wakeups (`ALIEN_ACR_WORK_STEAL=1`) so idle workers wake immediately and rebalance CPU-bound actors without deadlock risk.
- **Zero-syscall actor resource pooling**: A bounded per-worker freelist (`ALIEN_ACR_POOL_CAP`, default 16) recycles the stack, TC, 64 KiB nursery, and 4 KiB remembered set. The worker clears the entire TC off-stack before reusing it.
- **Actor descriptors & bounds**: ACR reuses 224-byte descriptors only after their last scheduler, lookup, or link reference drops. Local PIDs are never reused. `ALIEN_ACR_MAX_LIVE` and `ALIEN_ACR_MAX_MBOX` bound live actors and mailbox depth.
- **Distinct `ST_WAITING_IO` (state 5)**: Separates in-flight I/O parks from mailbox/exit wakes so incoming messages or exit signals cannot prematurely wake an actor while the dirty I/O pool or `epoll` reactor owns its request. Every I/O wait (reactor waiter `+56`, dirty job `+120`, future waiter node `+16`) loops on its own completion word, which the completer publishes with release only after it has stopped touching the waiter's stack memory (pinning the actor descriptor across the wake), and `rt_acr_park_wait_io` consumes `act.io_done` (`+216`) as a one-shot wake token, so a late wake from an earlier wait costs the next wait one spurious iteration instead of completing it. A forced exit (`exit-actor` with `'kill`, or a linked crash) lets a dirty I/O job finish first, but cancels a pending `epoll` reactor wait (the operation returns `nil`), so an actor parked with no timeout still exits promptly.
- **Crash isolation, links, and supervisors**: Uncaught errors, division by zero, OOM, and stack overflow unwind through `rt_acr_actor_catch`, reclaim heap memory, switch off-stack to the scheduler worker, unlink the actor, propagate links (`src/xa_acr_links.aln`), and deliver zero-GC `(down pid normal|error)` monitor notices. `lib/acr_supervisor.aln` exposes `link`, `unlink`, `trap-exit`, `exit-actor`, `start-supervisor`, and `start-supervisor-opts` supporting `one-for-one`, `one-for-all`, and `rest-for-one` restart strategies with monotonic sliding restart-intensity windows (`max-restarts` within `max-seconds`).

### Bounded dirty I/O pool & dedicated `epoll` reactor

ACR uses two I/O subsystems to park green actors waiting on supported kernel operations without blocking their scheduler workers:

- **Bounded dirty I/O thread pool ([`src/xa_acr_dirty_io.aln`](../src/xa_acr_dirty_io.aln))**: `ALIEN_ACR_DIRTY_WORKERS` OS threads offload file reads/writes, directory and metadata operations, `read-line`, `sys-exec`, and `proc-spawn`/`proc-write`/`proc-read-line`/`proc-wait`. Calls from green actors park in `ST_WAITING_IO`; the pool works with off-heap arguments, and the caller builds the result on its own heap. A slow operation can still occupy a dirty worker.
- **Dedicated Linux `epoll` + `eventfd2` reactor ([`src/xa_acr_reactor.aln`](../src/xa_acr_reactor.aln))**: A single OS thread multiplexes the eight `unix-*` builtins and TCP/UDP sockets for both address families. The socket handle table has 4,096 slots, each with a 48-bit generation, so a closed handle never names a later socket in its slot; writes use `MSG_NOSIGNAL`. On both x86-64 (packed 12-byte `epoll_event`) and AArch64 (aligned 16-byte `epoll_event`), readiness uses `fd + 1` (tagged with a registration generation for the persistent edge-triggered registrations of TCP/UDP handles) rather than a waiter pointer. Close retires the handle before canceling pending waiters and releasing the slot for reuse.

### Structured parallelism on green actors

`future`/`force`, `pmap`, `pmap-vec`, `pfold`, and `par-run` (the lowering target for `par-let`) use [ACR's parallel runtime](../src/xa_acr_par.aln) under `--acr`. This lets one program combine actors and structured parallelism on the same scheduler. `force` parks a green actor while its future is pending. ACR uses actor-local heaps and transfers results back; the stock `pmap` borrowed-input fast path does not describe the ACR implementation.

The `acr-http-request` client returns the final response after informational responses such as `103 Early Hints`. Response headers use lowercase names. A single `set-cookie` value is a string; repeated values are returned as a list of strings in wire order, without splitting commas inside a cookie. Pass a list under `Set-Cookie` to `acr-http-response` to emit separate cookie lines; an empty list emits none. The library writes its own message framing: handler or caller `Content-Length` and `Transfer-Encoding` fields are dropped (a handler `Content-Length` is kept only on `HEAD` and `304` responses), and a handler response with a `1xx` status closes the connection. The server answers `400` to an HTTP/1.1 request without exactly one valid `Host` field and to an HTTP/1.0 request carrying `Transfer-Encoding` (RFC 9112 3.2 and 6.1). The HTTPS server and the `acr_cluster` TLS listener run each TLS handshake in its connection's own actor, so a peer that never sends a ClientHello cannot stall the accept loop.

## 3. Compiler preemption pass and post-RA CFG verifier

`src/xa_acr_pass.aln` runs on AIR-L after Stage 1 optimization and before register allocation (on both x86-64 via `src/xa_acr_compile.aln` and AArch64 via `src/xa_acr_compile_a64.aln`):

1. **Static feature audit (fail-closed)**: Walks user `call.rt`, `tailcall.rt`, `h.clo.new`, `l.sym.addr`, quotes, data, and `bclo-refs`. Rejects in-process JIT and its sandboxes (`xa-jit-call`, `xa-jit-sandbox*`) and `mmap-file` (distributed TCP nodes `node-listen`/`node-connect` are rewritten onto non-blocking ACR dirty-I/O + HMAC-SHA256 peer transport).
2. **Runtime rewriting**: Rewrites stock actor and parallel builtins (including first-class closures), routes `unix-*` and `acr_net` hooks to the `epoll` reactor, and routes supported filesystem, stdin and subprocess operations to the dirty pool. Supervision and networking hooks lower directly to `call.rt` or `tailcall.rt`.
3. **Preemption checkpoint insertion**: Finds every AIR-L cycle header via 3-color DFS, verifies no cycle header takes raw `ptr` block parameters, inserts ordinary GC-safepoint `(call.rt (sym rt_acr_poll))` at entry block 0 and every cycle header (omitted only when `--acr-coop` is explicitly requested), and verifies the module with `xa-air-verify-mod-opts`. On x86-64, the `rt_acr_poll` fast path is 3 instructions (`sub qword ptr gs:[122880], 1; jle rt_acr_poll_slow; ret`).
4. **Post-RA CFG verification**: Runs `xa-acr-verify-post-ra-cfg` after register allocation and peephole optimization on every user function, verifying complete jump-table target coverage (each dispatch is wired to the exact targets its emitted `xjtbl_*` table lists, on both targets), zero poll-free cycles, zero unpolled external or indirect tail-jumps from every entry root, and a finite straight-line bound (`<= 100000` instructions). The roots are block 0, every block with a global label, and every block whose label is address-taken (a catch handler's `lea`/`adr`, a RIP-relative load or data word, or a direct call), regardless of incoming edges, since runtime unwind enters a landing pad without crossing any poll. An unreferenced local label (dead code that `-O2` jump threading leaves behind) is not a root.

## 4. CLI flags and runtime configuration knobs

### `build/alien` ACR CLI flags

| Flag | Description |
|---|---|
| `--acr` *(or `--runtime=acr`)* | Compile and link using the ACR M:N green-actor runtime (`--runtime=stock` is the default). |
| `--acr-workers <N>` | Set `ALIEN_ACR_WORKERS` for the driver-launched run (`1..64`); not embedded in the output binary. |
| `--acr-coop` | Omit preemption polls for fairness ablations. Requires `--acr` and cannot be combined with `-O2`. |
| `--no-actor-fastpath` | Disable automatic stock delegation for eligible actor-free x86-64 `--file` builds. |
| `--target <x86-64-linux\|aarch64-linux>` | Select x86-64 (default) or AArch64 ACR codegen and ELF64 output. |

`--acr` fails closed (non-zero exit, no ELF) on compile flags its compile entries cannot honor: a restrictive `--caps` (anything but `all`), `--check-contracts`, `--trace`, and `--profile`/`--profile-json`. Without this, an `--acr --caps none` build could still perform I/O. `--acr` is likewise rejected with `--jit-aln`, `--sandbox`/`--safe-jit`, `--fast`, `--xao-cache`/`--auto-xao`, `--eval-fast`, daemon modes and non-compiling modes, and `--acr-coop` cannot be combined with `-O2`.

If QEMU is installed outside `/usr/local/bin`, pass its path to the test runner and make sure `build/alien` can also find it on `PATH` for the module-importing examples:

```bash
build/alien-run --lib-dir lib tests/acr/run-acr-a64-tests.aln --qemu "$(command -v qemu-aarch64)"
```

### `ALIEN_ACR_*` runtime environment variables

Scheduler settings are read at initialization by [`rt_acr_ensure_sched`](../src/xa_acr_runtime.aln#L1098). The dirty pool reads its own setting when the pool starts.

| Environment variable | Range | Default | Purpose |
|---|---|---|---|
| `ALIEN_ACR_WORKERS` | `1..64` | `max(1, min(online CPUs, 4))` | Scheduler OS worker threads |
| `ALIEN_ACR_BUDGET` | `1..100000000` | `2000` | Reductions per preemptive time slice |
| `ALIEN_ACR_STACK_KB` | `64..2048` | `256` | Usable demand-paged stack (KiB) per green actor above the overflow trap (the guard margin is mapped below it) |
| `ALIEN_ACR_MAX_LIVE` | `1..1000000` | `100000` | Maximum simultaneous live green actors |
| `ALIEN_ACR_MAX_MBOX` | `1..100000000` | `1000000` | Maximum queued messages per actor mailbox |
| `ALIEN_ACR_FSGSBASE` | `0..1` | `1` (auto) | Enable `wrgsbase` when kernel `HWCAP2_FSGSBASE` is present |
| `ALIEN_ACR_POOL_CAP` | `0..256` | `16` | Per-worker recycled `(stack, TC, nursery, remset)` freelist capacity |
| `ALIEN_ACR_WORK_STEAL` | `0..1` | `1` | Enable non-blocking `cmpxchg` work-stealing with Dekker idle-worker wakeup |
| `ALIEN_ACR_DIRTY_WORKERS` | `1..16` | `2` | Bounded dirty I/O worker pool size |

## 5. Verification results and head-to-head benchmarks

### Test gates (`make test-acr`, `make test-acr-a64`)

- **x86-64 ([strict runner](../tests/acr/run-acr-tests.aln))**: **164/164 passed, 0 failures, 0 skips**. The fixture matrix covers `-O1`/`-O2` and `W=1`/`W=4`, including `t15_small_stack_deep_equal` (64 KiB small-stack deep structural `equal` isolation + stock parity) and `t16_guard_headroom` (green-stack guard headroom for deep `equal` and large frames across 64 KiB and default stacks), `xa-acr-selftest-all` (8/8 including par and frame-guard accounting), fairness, work stealing, pooling, 10,000 live actors (`--scale-100k` selects 100,000), stock parity, fail-closed rejections (including CLI flags ACR cannot honor), distributed multi-process `node-listen`/`node-connect` (`t20_acr_dist_nodes`), pure-Alien TLS 1.3 & OpenSSL 3.x interop (`t21_acr_tls_https`), Wave-T7 `--strict-types` interop (`t22_acr_wave_t7_types`), actor lifecycle, hardening, and I/O regressions, forced-exit reactor cancellation / 48-bit handles / HTTP smuggling (`t24_acr_kill_handles_http_regress`), the wake-token / TC lifetime stress (`t21_tc_lifetime_stress`), and reactor/dirty-IO handoff (`t25_reactor_dio_handoff`).
- **AArch64 ([QEMU runner](../tests/acr/run-acr-a64-tests.aln))**: **38/38 passed, 0 failures**. Includes supervision, TCP/UDP/IPv6/DNS and Unix socket I/O, killing actors during I/O (including infinite reactor waits), structured parallelism, HTTP/SSE, pure-Alien TLS 1.3 + OpenSSL interop, distributed multi-process nodes, Wave-T7 `--strict-types`, subprocess and stdin offload, reactor-close, hardening, and self-kill regressions, `t24_acr_kill_handles_http_regress`, the wake-token / TC lifetime stress (`t21_tc_lifetime_stress`), and reactor/dirty-IO handoff (`t25_reactor_dio_handoff`).

### Head-to-head benchmark (`make bench-acr`, Linux x86-64, `-O2`)

These Linux x86-64 measurements were recorded on `ee7c314`; they are not pass thresholds. Re-run `make bench-acr` for the stock-versus-ACR actor workloads. The harness requires GNU `/usr/bin/time`; its stock `fanout 1000` run also requires capacity for 1,001 OS threads. Work-stealing and reactor checks run in the ACR test suites. The [HTTP benchmark](../bench/acr/acr_http_bench.aln) runs separately and reports ACR throughput, with no stock baseline.

| Benchmark | Variant | Primary Metric | Wall (ms) | VmHWM / Notes |
| --- | --- | --- | ---: | --- |
| `examples/multicore_actors.aln` | stock `-O2` | parity=ok (identical stdout) | 10 | 2,656 KB |
| `examples/multicore_actors.aln` | ACR `-O2` (`W=4`) | parity=ok (identical stdout) | 14 | 2,656 KB |
| `pingpong 50000` | stock | `8666 ns/hop` | 878 | -- |
| `pingpong 50000` | ACR `W=1` (`FSGSBASE=0`) | `737 ns/hop` | 84 | `arch_prctl` fallback |
| `pingpong 50000` | ACR `W=1` (`FSGSBASE=1`) | **`149-231 ns/hop` (37-58x faster)** | 14-23 | `wrgsbase` + Dekker futex skip |
| `pingpong 50000` | ACR `W=4` (`FSGSBASE=1`) | **`151-194 ns/hop` (44-57x faster)** | 15-19 | `wrgsbase` + Dekker futex skip + adaptive spin |
| `churn 5000` | stock | `255.20 us/actor` | 1,291 | -- |
| `churn 5000` | ACR `POOL_CAP=0` | `23.04 us/actor` | 128 | 1,328 KB |
| `churn 5000` | ACR `POOL_CAP=32` (`W=1` / `W=4`) | **`1.65 us/actor` (`W=1`, 154x faster) / `3.83 us/actor` (`W=4`)** | 8 / 19 | Selective TC clear + pooled `(stack, TC, nursery, remset)` |
| [`acr_http_bench`](../bench/acr/acr_http_bench.aln) (`64` clients, `W=4`) | ACR HTTP/1.1 (`lib/acr_http.aln`) | **`20,146-56,977 req/sec`** keep-alive (`p50=636 us`) / **`5,777-11,209 req/sec`** fresh-conn | 112-317 / 142-276 | Supervised green-actor HTTP/1.1 + SSE (persistent ET epoll) |
| `fanout 1000` | stock | `254 ms` (1,001 OS threads) | 269 | 18,592 KB |
| `fanout 1000` | ACR `W=4` | **`157 ms` (1.62x faster, 5 OS threads)** | 169 | 26,560 KB |
| `fanout 10000` | ACR `W=4` | `1747 ms` (5 OS threads) | 1,756 | 306,768 KB |
| `fanout 100000` | ACR `W=4` | **`23.25 s` (100k live actors, 5 OS threads)** | 23,289 | `VmHWM = 3.00 GiB` (~31.4 KB/actor); no stock run at this scale |
| `hog 200` (CPU hog, `W=1`) | stock | `p50=20 us`, `p99=52 us` | 12 | OS preemption |
| `hog 200` (CPU hog, `W=1`) | ACR `--acr-coop` | starves `5011 ms` | -- | Cooperative baseline |
| `hog 200` (CPU hog, `W=1`) | ACR preemptive | **`p50=10 us`, `p99=33 us`** | 15 | Preemptive reduction scheduling |
