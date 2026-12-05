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
  - [`lib/acr_http.aln`](../lib/acr_http.aln) (`(import acr_http)`): HTTP/1.1 client and supervised server, unified HTTP/HTTPS routing, keep-alive, chunked output, and Server-Sent Events (SSE).
  - [`lib/acr_tls.aln`](../lib/acr_tls.aln) (`(import acr_tls)`): Zero-dependency pure-Alien RFC 8446 TLS 1.3 (`TLS_CHACHA20_POLY1305_SHA256`, X25519, HKDF-SHA256, SHA-512, Ed25519, ECDSA-P256, RSA-PSS/PKCS1v15-SHA256, full X.509 v3 chain + PEM CA bundle validation with RFC 6125 SNI, typed DNS/IP SANs, leaf/intermediate EKU & NamedBitList `keyUsage`, fail-closed `NameConstraints`, structural SPKI key pinning, OpenSSL 3.x interop) and HTTPS client/server. It handles `KeyUpdate` in both directions (`acr-tls-key-update` starts one), answers a ClientHello without an X25519 share with one HelloRetryRequest, and signs with constant-time fixed-window Ed25519 scalar multiplication. A `timeout-ms` bounds the whole handshake or `acr-tls-read` call, not each record. The HTTPS server closes the socket of any handler that crashes, rejects CR/LF in request lines and response headers, and caps header blocks at 64 KiB.
  - [`lib/acr_ws.aln`](../lib/acr_ws.aln) (`(import acr_ws)`): Zero-dependency pure-Alien RFC 6455 WebSocket client and server (framing, masking, fragmentation, UTF-8 validation, SHA-1/Base64 upgrade handshake, ping/pong/close lifecycle, pub-sub), plus WSS over TLS 1.3. A WSS connection keeps at most one automatic Pong in flight and answers only the most recent unanswered Ping (RFC 6455 section 5.5.3), so a Ping flood cannot grow its queues.
  - [`lib/acr_cluster.aln`](../lib/acr_cluster.aln) (`(import acr_cluster)`): Distributed ACR v2 with location-transparent remote `monitor`/`demonitor`, `:DOWN :noconnection` on peer disconnect, cluster named process registry, and TLS 1.3 node bridge.
- **Tests & benchmarks**:
  - `tests/acr/` (`make test-acr`, `make test-acr-a64`, `tests/acr/run-acr-tests.aln`, `tests/acr/run-acr-a64-tests.aln`).
  - [`bench/acr/`](../bench/acr/): `make bench-acr` runs the [harness](../bench/acr/run_acr_bench.aln) against the [actor workloads](../bench/acr/acr_vs_stock.aln); [`bench/acr/conc_bench/`](../bench/acr/conc_bench/README.md) compares Alien ACR against Go, Erlang, C, and Rust with zero external dependencies.
- **Actor-free fast-path delegation**: The driver can delegate standalone x86-64 `--file` builds to stock compilation if the [`xac-acr-source-actor-free-p`](../tools/xa_cli.aln#L3975) sees no actor, import, parallelism, socket, or supported blocking-I/O markers (matched case-insensitively, because the reader folds symbol case). AArch64, `--acr-coop`, `--acr-workers`, and `--no-actor-fastpath` bypass delegation.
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
| `122928` | `acr_yield_kind` | Switch reason: `1`=preempt, `2`=park, `3`=normal exit, `4`=error exit, `5`=park I/O (`ST_WAITING_IO`), `6`=recv park (eligible for TC detachment) |
| `122936` | `acr_park_dl` | Monotonic absolute nanosecond deadline for `park` (`-1` = infinite, `> 0` = deadline) |

### Context switching (x86-64 FSGSBASE and AArch64 `x28`)

- **Linux x86-64 (`src/xa_acr_x64_switch.aln`)**: `rt_acr_ctx_switch(out_sp_ptr, in_sp, in_tc)` validates preconditions, saves SysV callee-saved GPRs (`rbx`, `rbp`, `r12`..`r15`), stores outgoing SP, switches `GS` to `in_tc`, switches `rsp`, and restores incoming callee-saves. At scheduler initialization, ACR probes `/proc/self/auxv` for `AT_HWCAP2` bit `HWCAP2_FSGSBASE` (overrideable via `ALIEN_ACR_FSGSBASE=0|1`); when supported, `rt_acr_ctx_switch` executes a single `wrgsbase rdx` instruction (`F3 48 0F AE DA`) with zero syscalls, falling back cleanly to checked `arch_prctl(ARCH_SET_GS, in_tc)`.
- **Linux AArch64 (`src/xa_acr_a64_switch.aln`)**: `rt_acr_a64_ctx_switch` saves AAPCS64 integer and FP callee-saves (`x19`..`x27`, `x29`, `x30`, `d8`..`d15`), switches the TC in both `x28` and `TPIDR_EL0` without syscalls, maintains 16-byte SP alignment, and routes fresh frames through a non-returning trampoline (fail-stop exit `124` on illegal return, `125` on invalid preconditions).

### Isolation, scheduling, work-stealing, pooling, and fault tolerance

- **Isolated heaps & guarded stacks**: By default (`ALIEN_ACR_SLAB=1`, `ALIEN_ACR_GUARD_PAGES=0`), green actors are allocated from 256-slot slab regions recycled through per-worker magazines with lazy worker-side TC initialization, a private 16 KiB initial nursery (`ALIEN_ACR_NURSERY_KB`, grows via old-gen promotion / external nursery), a 4 KiB remembered set, a pooled 131,072-byte TC attached on demand, and a demand-paged software-guarded stack (`ALIEN_ACR_STACK_KB`, default 256 KiB, above the soft stack-overflow trap at `TC+504`). When the number of attached TCs exceeds `ALIEN_ACR_TC_CACHE` (default `1024`), a clean slab actor parking in `recv` (yield kind `6`) detaches its 128 KiB TC back to the TC pool and saves its live TC fields into a compact in-slot block (`act+32 = NULL`), re-attaching a pooled TC on wake (if re-attachment fails under OOM, the actor is force-killed using the worker's reserve TC so monitors/links see an `error` exit). Setting `ALIEN_ACR_GUARD_PAGES=1` or `ALIEN_ACR_SLAB=0` selects per-actor coalesced mappings with a 4 KiB `PROT_NONE` red-zone guard page, 256 KiB of headroom for the stock runtime's unguarded routines, and the largest frame any compiled user function claims (`acr_max_frame`, computed fail-closed on both x86-64 via `src/xa_acr_compile.aln` and AArch64 via `src/xa_acr_compile_a64.aln`), shared across both `spawn` (`src/xa_acr_runtime.aln`) and `future`/`pmap` (`src/xa_acr_par.aln`). In addition, `rt_w1d_eq_rec` enforces a stack floor loaded once per top-level comparison (`TC+504` on non-ACR stacks, and 16 KiB above the `PROT_NONE` guard page on ACR stacks), and `recv-match` compiles clause and `:after` bodies in true tail position (`t27_recv_match_tco`), so infinite actor loops never leak stack frames and deep recursion, deep `equal`, deep map keys, and large frames fail only their own actor cleanly instead of crashing the VM (`t15_small_stack_deep_equal`, `t16_guard_headroom`).
- **M:N scheduler, direct handoff & work-stealing**: `AcrWorker` OS threads (`ALIEN_ACR_WORKERS`, default `max(1, min(online CPUs, 4))`, range `1..64`) use locality-aware local placement / power-of-two-choices flood spreading, per-worker `runnext` LIFO handoff (`AcrWorker+80`), direct actor-to-actor recv handoff (`rt_acr_try_recv_handoff` with Linux-style `rt_acr_finish_handoff` post-switch lock release via `AcrWorker+96`, bypassed while attached TCs exceed `ALIEN_ACR_TC_CACHE`), a worker destination descriptor cache (`AcrWorker+104`/`+112`), acyclic locking (`actor.mbox_lock -> worker.lock`), intrusive active-timer compaction with descriptor reference pinning, and non-blocking `cmpxchg` batch work-stealing with StoreLoad-fenced idle-sleeper wakeups (`ALIEN_ACR_WORK_STEAL=1`) and adaptive idle spinning so idle workers wake immediately and rebalance CPU-bound actors without deadlock risk. Setting `ALIEN_ACR_SIM_SEED=<n>` enables single-worker deterministic seeded scheduling for repeatable runs of a fixed initial actor batch (programs depending on wall-clock timers or post-release native-main timing remain externally timed).
- **Zero-syscall actor resource pooling**: In default slab mode, per-worker slot, pooled-TC, descriptor, and compact spawn-arg magazines exchange 32-node batches through locked global stacks (reused by both workers and native main); detached TCs are scrubbed of nonzero live slots before returning to the TC pool instead of zeroing 128 KiB. In legacy mode (`ALIEN_ACR_SLAB=0` / `ALIEN_ACR_GUARD_PAGES=1`), a bounded per-worker freelist (`ALIEN_ACR_POOL_CAP`, default 256) recycles the coalesced `(stack, TC, nursery, remset)` mapping with cross-worker stealing.
- **Actor descriptors & bounds**: ACR reuses 224-byte descriptors only after their last scheduler, lookup, or link reference drops. Local PIDs are never reused. `ALIEN_ACR_MAX_LIVE` and `ALIEN_ACR_MAX_MBOX` bound live actors and mailbox depth.
- **Distinct `ST_WAITING_IO` (state 5)**: Separates in-flight I/O parks from mailbox/exit wakes so incoming messages or exit signals cannot prematurely wake an actor while the dirty I/O pool or `epoll` reactor owns its request. Every I/O wait (reactor waiter `+56`, dirty job `+120`, future waiter node `+16`) loops on its own completion word, which the completer publishes with release only after it has stopped touching the waiter's stack memory (pinning the actor descriptor across the wake), and `rt_acr_park_wait_io` consumes `act.io_done` (`+216`) as a one-shot wake token, so a late wake from an earlier wait costs the next wait one spurious iteration instead of completing it. A forced exit (`exit-actor` with `'kill`, or a linked crash) lets a dirty file I/O job finish first, SIGKILLs and reaps the direct child of an in-flight dirty subprocess job (`sys-exec`, `proc-spawn`, `proc-write`, `proc-read-line`, `proc-wait`) without waiting on pipes a surviving grandchild still holds, and cancels a pending `epoll` reactor wait (the operation returns `nil`), so an actor parked with no timeout still exits promptly. Subprocesses stay in the caller's process group, so terminal job control and group signals (Ctrl-C, `timeout`) still reach them.
- **Crash isolation, links, and supervisors**: Uncaught errors, division by zero, OOM, and stack overflow unwind through `rt_acr_actor_catch`, reclaim heap memory, switch off-stack to the scheduler worker, unlink the actor, propagate links (`src/xa_acr_links.aln`), and deliver zero-GC `(down pid normal|error)` monitor notices. `lib/acr_supervisor.aln` exposes `link`, `unlink`, `trap-exit`, `exit-actor`, `start-supervisor`, and `start-supervisor-opts` supporting `one-for-one`, `one-for-all`, and `rest-for-one` restart strategies with monotonic sliding restart-intensity windows (`max-restarts` within `max-seconds`).
- **Linear packed-vector moves (`t44_acr_linear_send`)**: When the message of `(send pid v)` is a uniquely owned `!i64-vec` or `!f64-vec` (a `!T` parameter or binding, or a fresh or update expression on one), AIR lowering marks the `rt_b_send` call `send-move` and the ACR pass routes it to `rt_acr_send_move` (stock builds ignore the mark). For a local PID and a vector of at least 64 KiB in the sender's own heap, `rt_acr_mv_detach` moves the whole data pages out with `mremap(MREMAP_MAYMOVE | MREMAP_DONTUNMAP)` on x86-64. Because a move splits the source VMA for good, only an old generation that the next major GC unmaps moves freely; the reused nursery and retained ring regions draw on a process-wide budget of 4,096 moves (`acr_mv_pin_budget`). The vector is copied once instead (its source pages dropped with `MADV_DONTNEED`) when that budget is spent, when the range spans VMAs, and always on AArch64, since qemu-user mishandles `MREMAP_DONTUNMAP`, copies only the partial head and tail pages into a token message, and shrinks the sender's object to an empty vector, so `send` returns an empty vector after a move. `recv` adopts the token with `rt_acr_mv_adopt`: it reserves old-generation space aligned with the staged pages and moves them in with `mremap(MREMAP_FIXED)` (a retained ring region draws on the same budget), so the vector becomes an ordinary object of the receiver's heap that its GC frees and that can be updated in place. A dead or unknown PID, a full mailbox, or a receiver reaped with the token unread (`rt_acr_reap_actor`) unmaps the staged pages at once. Smaller, remote, or non-heap vectors keep the wire copy. [`lib/acr_linear.aln`](../lib/acr_linear.aln) provides `recv-i64-vec` and `recv-f64-vec`, which return the next message as a fresh unique vector so a receiver can move it on again. On x86-64 an 8 MiB move costs tens of microseconds instead of milliseconds. Use-after-send, double send, and use after a branch that sent are compile-time uniqueness errors.

### Bounded dirty I/O pool & dedicated `epoll` reactor

ACR uses two I/O subsystems to park green actors waiting on supported kernel operations without blocking their scheduler workers:

- **Bounded dirty I/O thread pool ([`src/xa_acr_dirty_io.aln`](../src/xa_acr_dirty_io.aln))**: `ALIEN_ACR_DIRTY_WORKERS` OS threads offload file reads/writes, directory and metadata operations, `read-line`, `sys-exec`, and `proc-spawn`/`proc-write`/`proc-read-line`/`proc-wait`. Calls from green actors park in `ST_WAITING_IO`; the pool works with off-heap arguments, and the caller builds the result on its own heap. A slow operation can still occupy a dirty worker.
- **Linux socket reactor ([`src/xa_acr_reactor.aln`](../src/xa_acr_reactor.aln))**: Worker-local `epoll` shards and dedicated fallback reactors multiplex the eight `unix-*` builtins, TCP/UDP sockets for both address families, zero-copy `sendfile(2)`/`splice(2)` transfers (`acr-net-sendfile`, `acr-net-sendfile-status`, `acr-net-sendfile-with-head`, `acr-net-splice` with whole-relay timeout and dual-endpoint close cancellation, `acr-net-uring-probe`, and `acr-http-send-file` in `lib/acr_http.aln`), and distributed ACR v2 node transport. The socket handle table has 4,096 slots, each with a 48-bit generation, protected by 8 cache-line-separated lock stripes with lock-free CAS borrow/release (`rt_acr_tcp_fd_get`/`put`, reserving one ref at `>= 4294967294` for close) and indexed per-fd waiter lists; writes use `MSG_NOSIGNAL`. Each shard has a deadline min-heap, so finding the next timeout takes O(1), and registering or removing one takes O(log N). Positive waits use `epoll_pwait2` for nanosecond timeouts when available and fall back to millisecond-rounded `epoll_pwait` when the kernel or sandbox rejects it. File transfers route through the dedicated `__acr_rt_tcp_sendfile` hook requiring both `!io` and `!fs-ro`, open with `O_NONBLOCK|O_CLOEXEC` (plus `O_NOFOLLOW` in sandbox mode) before validating regular-file mode, and enforce whole-transfer deadlines and kill checks. On both x86-64 (packed 12-byte `epoll_event`) and AArch64 (aligned 16-byte `epoll_event`), readiness uses `fd + 1` (tagged with a registration generation for persistent edge-triggered registrations) rather than a waiter pointer. Close retires the handle before canceling pending waiters on either key and releasing the slot for reuse.

### Structured parallelism on green actors

`future`/`force`, `pmap`, `pmap-vec`, `pfold`, and `par-run` (the lowering target for `par-let`) use [ACR's parallel runtime](../src/xa_acr_par.aln) under `--acr`. This lets one program combine actors and structured parallelism on the same scheduler. `force` parks a green actor while its future is pending. ACR uses actor-local heaps and transfers results back; the stock `pmap` borrowed-input fast path does not describe the ACR implementation.

The `acr-http-request` client returns the final response after informational responses such as `103 Early Hints`. Response headers use lowercase names. A single `set-cookie` value is a string; repeated values are returned as a list of strings in wire order, without splitting commas inside a cookie. Pass a list under `Set-Cookie` to `acr-http-response` to emit separate cookie lines; an empty list emits none. The library writes its own message framing: handler or caller `Content-Length` and `Transfer-Encoding` fields are dropped (a handler `Content-Length` is kept only on `HEAD` and `304` responses), and a handler response with a `1xx` status closes the connection.

## 3. Compiler preemption pass and post-RA CFG verifier

`src/xa_acr_pass.aln` runs on AIR-L after Stage 1 optimization and before register allocation (on both x86-64 via `src/xa_acr_compile.aln` and AArch64 via `src/xa_acr_compile_a64.aln`):

1. **Static feature audit (fail-closed)**: Walks user `call.rt`, `tailcall.rt`, `h.clo.new`, `l.sym.addr`, quotes, data, and `bclo-refs`. Rejects in-process JIT and its sandboxes (`xa-jit-call`, `xa-jit-sandbox*`) and `mmap-file` (distributed TCP nodes `node-listen`/`node-connect` are rewritten onto non-blocking ACR dirty-I/O + HMAC-SHA256 peer transport).
2. **Runtime rewriting**: Rewrites stock actor and parallel builtins (including first-class closures), routes `unix-*` and `acr_net` hooks to the socket reactor, and routes supported filesystem, stdin and subprocess operations to the dirty pool. Supervision and networking hooks lower directly to `call.rt` or `tailcall.rt`.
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

Scheduler settings are read at initialization by [`rt_acr_ensure_sched`](../src/xa_acr_runtime.aln#L2644). The dirty pool reads its own setting when the pool starts.

| Environment variable | Range | Default | Purpose |
|---|---|---|---|
| `ALIEN_ACR_WORKERS` | `1..64` | `max(1, min(online CPUs, 4))` | Scheduler OS worker threads |
| `ALIEN_ACR_BUDGET` | `1..100000000` | `2000` | Reductions per preemptive time slice |
| `ALIEN_ACR_STACK_KB` | `64..2048` | `256` | Usable demand-paged stack (KiB) per green actor above the overflow trap (the guard margin is mapped below it) |
| `ALIEN_ACR_MAX_LIVE` | `1..1000000` | `100000` | Maximum simultaneous live green actors |
| `ALIEN_ACR_MAX_MBOX` | `1..100000000` | `1000000` | Maximum queued messages per actor mailbox |
| `ALIEN_ACR_FSGSBASE` | `0..1` | `1` (auto) | Enable `wrgsbase` when kernel `HWCAP2_FSGSBASE` is present |
| `ALIEN_ACR_POOL_CAP` | `0..256` | `256` | Legacy per-worker recycled `(stack, TC, nursery, remset)` freelist capacity (`ALIEN_ACR_SLAB=0` / `ALIEN_ACR_GUARD_PAGES=1`) |
| `ALIEN_ACR_SLAB` | `0..1` | `1` | Enable 256-slot slab actor regions and per-worker magazines (`0` selects per-actor mappings) |
| `ALIEN_ACR_GUARD_PAGES` | `0..1` | `0` | Force per-actor mappings with a `PROT_NONE` guard page below every actor stack |
| `ALIEN_ACR_NURSERY_KB` | `16..256` | `16` | Initial per-actor nursery size in KiB |
| `ALIEN_ACR_TC_CACHE` | `0..1000000` | `1024` | Max attached pooled TCs retained across `recv` parks (`0` detaches every clean `recv`-parked slab actor) |
| `ALIEN_ACR_SIM_SEED` | `0..2^60` | `0` (off) | Deterministic single-worker seeded scheduling for repeatable actor-batch simulation |
| `ALIEN_ACR_SIM_TC_OOM` | `0..1` | `0` | Test-only (active when `ALIEN_ACR_SIM_SEED!=0`): inject TC re-attach OOM to verify force-kill teardown |
| `ALIEN_ACR_WORK_STEAL` | `0..1` | `1` | Enable non-blocking `cmpxchg` work-stealing with Dekker idle-worker wakeup |
| `ALIEN_ACR_DIRTY_WORKERS` | `1..16` | `2` | Bounded dirty I/O worker pool size |
| `ALIEN_ACR_REACTOR_SPIN` | `0..4096` | `0` | Opt-in non-blocking `epoll_pwait(0)` busy-poll rounds before reactor sleep |
| `ALIEN_ACR_IO_URING` | `0..1` | `0` | Opt in to the native Linux `io_uring` readiness reactor; fall back to epoll if ring initialization fails |
| `ALIEN_ACR_TEST_URING_GEN` | `0..2147483646` | `0` | Test-only: seed the `io_uring` token generation counter near its 31-bit wrap boundary |
| `ALIEN_ACR_TEST_URING_FAIL_AFTER` | `0..N` | `0` | Test-only: force mid-flight `io_uring` -> `epoll` waiter migration after `N` polls |
| `ALIEN_ACR_RT_QOS` | `0..1` | `0` | Opt-in runtime enable for soft-real-time QoS (`lib/acr_qos.aln`, alternative to `--acr-rt-qos`) |
| `ALIEN_ACR_PIN_WORKERS` | `0..1` | `0` | Pin QoS scheduler worker threads to distinct allowed CPUs (requires rt-qos) |
| `ALIEN_ACR_HEAP_QUOTA_KB` | `1..1048576` | unset | Default per-actor heap quota in KiB for `qos-spawn-quoted` (requires rt-qos) |
| `ALIEN_ACR_MBOX_WATERMARK` | `1..1048576` | `1024` | Default high watermark for bounded QoS mailboxes (requires rt-qos) |

Global slab reclamation retains up to 64 warm spilled slots at slab pool caps above 16. At caps of 16 or below it retains none; idle reclaim discards the pages while keeping the slab addresses available for reuse.

On Linux x86-64 and AArch64, `ALIEN_ACR_IO_URING=1` tries a 256-entry ring per reactor shard. The backend uses raw syscalls, one-shot polls, batched submission/completion, and timed `GETEVENTS`. Owned TCP/UDP operations use the ring with their existing descriptor borrow, not a new descriptor per wait. Raw descriptor waits arm epoll synchronously; the ring polls the epoll descriptor for those events and eventfd wakeups. The ring requires `IORING_FEAT_NODROP`, `IORING_FEAT_EXT_ARG`, and `POLL_ADD`/`POLL_REMOVE`. If any ring cannot initialize, all shards start on epoll. A running ring that fails or loses completions migrates live waits to its shard's epoll backend, retaining their original deadlines. `acr-net-uring-probe` reports only setup support; `acr-net-uring-shards` counts active ring shards without initializing the reactor. Epoll remains the default.

## 5. Verification results and head-to-head benchmarks

### Test gates (`make test-acr`, `make test-acr-a64`)

- **x86-64 ([strict runner](../tests/acr/run-acr-tests.aln))**: **217/217 passed, 0 failures, 0 skips** (expanded in Waves 1–3 with `t32..t42`, `t45_acr_hot_reload`, `t46_acr_rt_qos` flag+env modes, and `xa-acr-selftest-all` (9/9)). The fixture matrix covers `-O1`/`-O2` and `W=1`/`W=4`, including `t15_small_stack_deep_equal`, `t16_guard_headroom`, `t_hunta64_guard_frame`, `xa-acr-selftest-all` (9/9), fairness, work stealing, pooling, 10,000 live actors (`--scale-100k` selects 100,000), stock parity, fail-closed rejections, `recv-match` tail-call elimination (`t27_recv_match_tco`), distributed ACR v2 (`t20_acr_dist_nodes`, `t30_acr_dist_v2`), Internet-grade pure-Alien TLS 1.3 + X.509 v3 CA/P256/RSA-PSS/EKU/KU/typed-SAN/NameConstraints validation (`t21_acr_tls_https`, `t28_acr_tls_ca_p256`, `t_hunt2b_tls_*`, `t_hunt4c_x509_usage`), pure-Alien RFC 6455 WebSockets & unified HTTPS (`t29_acr_ws_https`, `t_hunt3a_ws_close_code`), Wave-T7 `--strict-types` interop (`t22_acr_wave_t7_types`, `t26_acr_strict_libs`), zero-downtime hot code reloading (`lib/acr_reload.aln`, `t45_acr_hot_reload`), opt-in soft-real-time QoS (`--acr-rt-qos`, `lib/acr_qos.aln`, `t46_acr_rt_qos`), forced-exit reactor & subprocess dirty-I/O kill cancellation (`t_hunt2a_kill_*`, `t_hunt3b_kill_proc_read`), TCP handle refcount cap (`t_hunt3a_refcount_cap`), and wake-token/TC lifetime stress (`t21_tc_lifetime_stress`, `t25_reactor_dio_handoff`).
- **AArch64 ([QEMU runner](../tests/acr/run-acr-a64-tests.aln))**: **51/51 passed, 0 failures**. Mirrors the full x86-64 matrix under `qemu-aarch64` across supervision, TCP/UDP/IPv6/DNS/Unix reactor I/O, structured parallelism, HTTP/SSE/HTTPS/WebSockets, Internet-grade TLS 1.3 + X.509 v3 + OpenSSL interop, Distributed ACR v2, `recv-match` TCO, Wave-T7 `--strict-types`, subprocess dirty-I/O kill cancellation, and all regression fixtures.
- **Wave 3 bug hunt ([`t_hunt_acr_w3`](../tests/acr/t_hunt_acr_w3.aln), both runners)**: regressions for `lib/acr_reload.aln` composing with escaping effectful closures (its version registration now declares `!dyn`, like `grpc-route-unary`) and a bounded `grpc-format-timeout`, plus XAO/codec fuzzing, QoS and transfer edge cases, and slab TC churn under `--gc-size 65536`, `ALIEN_ACR_TC_CACHE=2`, `ALIEN_ACR_SIM_SEED` and `ALIEN_ACR_SIM_TC_OOM=1`. The TC ownership, no-lost-wakeup and linear-send models are machine-checked in [`bench/verify/acr/SlabDetachment.lean`](../bench/verify/acr/SlabDetachment.lean).

### 6-Language Concurrency & HTTP/1.1 Benchmark (`bench/acr/conc_bench/`, `W=4`, `5b9876b`)

Zero external dependencies across all 6 languages (`Alien ACR -O2`, `Go 1.27.3`, `Erlang OTP 26`, `Node.js v24.19.0`, `C gcc -O2` pthreads/4-worker `SO_REUSEPORT` `epoll`, `Rust 1.99.1 -O` std). Shared HTTP/1.1 load generator (`64` persistent clients x `200` reqs = `12,800` reqs), median of 3 runs, bit-exact checksum parity verified on every cell. See [`bench/acr/conc_bench/README.md`](../bench/acr/conc_bench/README.md) for methodology and raw JSON.

| Workload | Metric | Alien ACR | Go (`go1.27.3`) | Erlang (`OTP-26`) | Node.js (`v24.19.0`) | C (`pthreads`/`epoll`) | Rust (`std`) |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `pingpong` (100k rounds / 200k hops) | ns/hop (wall ms) | **94.79** (18.95 ms) | 162.18 (32.44 ms) | 212.75 (42.55 ms) | 206.47 (41.29 ms) | 7,756.30 (1,551.26 ms) | 8,320.13 (1,664.03 ms) |
| `ring` (N=1000, M=100 / 100k hops) | ns/hop (wall ms) | **207.10** (20.71 ms) | 218.75 (21.88 ms) | 453.79 (45.38 ms) | 388.17 (38.82 ms) | 15,255.66 (1,525.57 ms) | 18,537.66 (1,853.77 ms) |
| `fanout` (live barrier + sum 1..N) | wall ms / VmHWM (KB/actor) | 1,655.50 ms / 1,391,744 KB (27.83 KB/act, N=50k) | 142.63 ms / **138,260 KB** (2.77 KB/act, N=50k) | 272.68 ms / 203,652 KB (4.07 KB/act, N=50k) | **112.45 ms** / 182,588 KB (3.65 KB/act, N=50k) | 54.24 ms / 3,988 KB (3.99 KB/act, N=1k OS-limit) | 70.65 ms / 5,356 KB (5.36 KB/act, N=1k OS-limit) |
| `churn` (N=10000, batch=64) | us/actor (wall ms) | 3.50 (35.04 ms) | 0.91 (9.06 ms) | 3.32 (33.23 ms) | **0.65** (6.50 ms) | 24.20 (241.97 ms) | 34.72 (347.18 ms) |
| `http_ka` (64x200 = 12,800 reqs) | req/s (p50 / p99 us) | 380,465.1 (152.5 / **265.2** us) | 173,975.7 (274.9 / 1,416.2 us) | 200,156.1 (248.9 / 611.2 us) | 98,137.0 (392.2 / 2,215.5 us) | 418,656.3 (113.2 / 298.7 us) | **529,023.5** (**105.2** / 300.4 us) |

### Head-to-head ACR vs. Stock OS-Thread Benchmark (`make bench-acr`, Linux x86-64, `-O2`)

These Linux x86-64 measurements were recorded on `7f516d9`; they are not pass thresholds. Re-run `make bench-acr` for the stock-versus-ACR actor workloads. The [HTTP benchmark](../bench/acr/acr_http_bench.aln) runs separately and reports ACR throughput, with no stock baseline.

| Benchmark | Variant | Primary Metric | Wall (ms) | Notes |
| --- | --- | --- | ---: | --- |
| `pingpong 50000` | stock OS threads | `4,200 ns/hop` | 420 | `clone` OS threads |
| `pingpong 50000` | ACR `W=1` / `W=4` (`FSGSBASE=1`) | **`150 ns/hop` (`W=1`) / `129 ns/hop` (`W=4`, 32.6x faster)** | 15 / 12 | `wrgsbase` + direct recv handoff + `finish_task_switch` |
| `churn 5000` (`batch=8`) | stock OS threads | `273.79 us/actor` | 1,368 | `clone` OS threads |
| `churn 5000` (`batch=8`) | ACR `W=1` / `W=4` (`POOL_CAP=64`) | **`1.36 us/actor` (`W=1`, 201x faster) / `5.79 us/actor` (`W=4`)** | 6 / 28 | Coalesced mapping + selective TC clear + pooled freelist |
| [`acr_http_bench`](../bench/acr/acr_http_bench.aln) (`64` clients, `W=4`) | ACR HTTP/1.1 (`lib/acr_http.aln`) | **`109,875 req/sec`** keep-alive (`p50=398 us`) / **`11,164 req/sec`** fresh-conn | 58 / 143 | Supervised green-actor HTTP/1.1 + SSE (8-stripe CAS handles + ET epoll) |
| `fanout 1000` | stock OS threads | `298 ms` (1,001 OS threads) | 298 | OS thread limit |
| `fanout 1000` | ACR `W=4` | **`87 ms` (3.4x faster, 5 OS threads)** | 87 | Coalesced single-`mmap` actor regions |
| `fanout 10000` (`t07` scale gate) | ACR `W=4` | **`825 ms` (10k live actors, 5 OS threads)** | 825 | `VmHWM = 284 MB` |
| `hog 200` (CPU hog, `W=1`) | ACR `--acr-coop` | starves `4,533 ms` | -- | Cooperative baseline |
| `hog 200` (CPU hog, `W=1`) | ACR preemptive | **`p50=6 us`, `p99=145 us`, `max=275 us`** | 15 | Preemptive reduction scheduling under 200M-iter CPU hog |
