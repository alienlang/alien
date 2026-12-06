# ACR: Alien Concurrent Runtime

[Docs Index](README.md) · [Concurrency Guide](concurrency-guide.md) · [Language Guide](language-guide.md) · [CLI & Tooling](cli-and-tooling.md) · [Compiler Internals](internals.md)

**ACR (Alien Concurrent Runtime)** is Alien's first-party, opt-in M:N preemptive green-actor runtime, invoked via `build/alien --acr` (or `--runtime=acr`) on Linux (`x86-64-linux` default, `aarch64-linux`), Android (`aarch64-linux-android`, `x86-64-linux-android` via `epoll`), and Apple Silicon (`aarch64-apple-darwin`, `aarch64-apple-ios`, `aarch64-apple-ios-sim` via `kqueue`; see [Multi-Target Guide](MULTI-TARGET.md)). Its preemptive reduction scheduling, isolated per-actor heaps, and link/supervisor fault-handling model are inspired by BEAM, while staying 100% native to Alien's compiler, portable AIR IR, and static zero-libc ELF64 toolchain.

For tutorials, runnable examples, and guidance on when to pick ACR vs. stock OS-thread actors or pure fork-join parallelism, see the **[Concurrency Guide](concurrency-guide.md)**.

## 1. Zero stock cost & repository layout

Stock Alien keeps its default OS-thread actor runtime completely unchanged. Default builds (`build/alien` without `--acr`) never invoke ACR codegen or runtime lowering and pay **zero runtime overhead**.

- **Compiler & runtime modules (`src/`, 15 of 137 `COMPILER_MODULES`)**: `src/xa_acr_driver.aln`, `src/xa_acr_x64_switch.aln`, `src/xa_acr_a64_switch.aln`, `src/xa_acr_links.aln`, `src/xa_acr_runtime.aln`, `src/xa_acr_runtime_core.aln`, `src/xa_acr_runtime_sched.aln`, `src/xa_acr_dirty_io.aln`, `src/xa_acr_dirty_io_pool.aln`, `src/xa_acr_reactor.aln`, `src/xa_acr_reactor_tcp.aln`, [`src/xa_acr_par.aln`](../src/xa_acr_par.aln), `src/xa_acr_pass.aln`, `src/xa_acr_compile.aln`, and `src/xa_acr_compile_a64.aln`.
- **Standard libraries (`lib/`)**:
  - `lib/acr_supervisor.aln` (`(import acr_supervisor)`): `link`, `unlink`, `trap-exit`, `exit-actor`, `start-supervisor`, `start-supervisor-opts` (`one-for-one`, `one-for-all`, `rest-for-one`, sliding restart-intensity windows `max-restarts` within `max-seconds`).
  - [`lib/acr_net.aln`](../lib/acr_net.aln) (`(import acr_net)`): TCP over IPv4/IPv6, UDP over IPv4/IPv6, and DNS (A and AAAA queries).
  - [`lib/acr_http.aln`](../lib/acr_http.aln) (`(import acr_http)`): HTTP/1.1 client and supervised server, unified HTTP/HTTPS routing, keep-alive, chunked output, and Server-Sent Events (SSE). On HTTPS connections, only the connection actor may call `acr-http-stream-start` (passing the unmodified map of the current request; missing or mismatched `:tls-owner` is refused fail-closed without writing), while any actor may write chunks to and end the returned stream handle. When the server ends a connection that still has unanswered client input queued (requests pipelined past `:max-keep-alive-requests` or in their own TLS records after `Connection: close`, or the rest of an upload refused with 413), it lingers before closing (RFC 9112 Section 9.6): HTTPS sends `close_notify` first, then input is discarded until the client closes or pauses for 100 ms (at most 1 s), so the close cannot reset the connection and drop the final response.
  - [`lib/acr_tls.aln`](../lib/acr_tls.aln) (`(import acr_tls)`): Zero-dependency pure-Alien RFC 8446 TLS 1.3 (`TLS_CHACHA20_POLY1305_SHA256`, X25519, HKDF-SHA256, SHA-512, Ed25519, ECDSA-P256, RSA-PSS/PKCS1v15-SHA256, full X.509 v3 chain + PEM CA bundle validation with RFC 6125 SNI, typed DNS/IP SANs, leaf/intermediate EKU & NamedBitList `keyUsage`, fail-closed `NameConstraints`, structural SPKI key pinning, OpenSSL 3.x interop) and HTTPS client/server. It handles `KeyUpdate` in both directions (`acr-tls-key-update` starts one), answers a ClientHello without an X25519 share with one HelloRetryRequest, and signs with constant-time fixed-window Ed25519 scalar multiplication. `acr-tls-close-notify` sends `close_notify` without closing the socket (`acr-tls-close` sends it and closes). A `timeout-ms` bounds the whole handshake or `acr-tls-read` call, not each record. The HTTPS server closes the socket of any handler that crashes, rejects CR/LF in request lines and response headers, and caps header blocks at 64 KiB.
  - [`lib/acr_ws.aln`](../lib/acr_ws.aln) (`(import acr_ws)`): Zero-dependency pure-Alien RFC 6455 WebSocket client and server (framing, masking, fragmentation, UTF-8 validation, SHA-1/Base64 upgrade handshake, ping/pong/close lifecycle, pub-sub), plus WSS over TLS 1.3. A WSS connection keeps at most one automatic Pong in flight and answers only the most recent unanswered Ping (RFC 6455 section 5.5.3), so a Ping flood cannot grow its queues. Both ws:// and wss:// readers cap one fragmented message at 65536 frames (Close 1009) and read the whole HTTP Upgrade head under one `read-timeout-ms` deadline, so neither a 1-byte continuation stream nor a trickled handshake can pin a connection.
  - [`lib/acr_cluster.aln`](../lib/acr_cluster.aln) (`(import acr_cluster)`): Distributed ACR v2 with location-transparent remote `monitor`/`demonitor`, `:DOWN :noconnection` on peer disconnect, cluster named process registry, and TLS 1.3 node bridge.
  - [`lib/acr_grpc.aln`](../lib/acr_grpc.aln) (`(import acr_grpc)`): gRPC unary and server-streaming clients and servers over HTTP/2, cleartext (h2c) or TLS 1.3 with ALPN `h2` and optional mTLS, with deadlines (`grpc-timeout`), flow control and trailers-only errors. Every RPC runs in a fresh handler actor supervised by a watcher that is pooled per connection, so no mailbox message, link or monitor left by one call reaches another caller on the same connection. `grpc-server-start` / `grpc-server-start-tls` take a route table; `grpc-server-start-dispatch-opts` / `grpc-server-start-dispatch-tls-opts` take a statically effect-checked `GsDispatchOf` thunk, which each handler actor runs as its entry (a top-level function is spawned without copying a closure, the fastest server path). A dispatch thunk should end by tail-calling `grpc-dispatch-unary` or `grpc-dispatch-stream`: work after the final status still holds an in-flight handler slot (bounded by max-streams) with no stream deadline left to cancel it.
- **Tests & benchmarks**:
  - `tests/acr/` (`make test-acr`, `make test-acr-a64`, `tests/acr/run-acr-tests.aln`, `tests/acr/run-acr-a64-tests.aln`).
  - [`bench/acr/`](../bench/acr/): `make bench-acr` runs the [harness](../bench/acr/run_acr_bench.aln) against the [actor workloads](../bench/acr/acr_vs_stock.aln); [`bench/acr/conc_bench/`](../bench/acr/conc_bench/README.md) compares Alien ACR against Go, Erlang, C, and Rust with zero external dependencies.
- **Actor-free fast-path delegation**: The driver can delegate standalone x86-64 `--file` builds to stock compilation if the [`xac-acr-source-actor-free-p`](../tools/alien_cli/xa_cli_compile.aln#L1270) sees no actor, import, parallelism, socket, or supported blocking-I/O markers (matched case-insensitively, because the reader folds symbol case). AArch64, `--acr-coop`, `--acr-workers`, and `--no-actor-fastpath` bypass delegation.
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
| `122944` | `acr_send_act` | Pinned `AcrActor*` matching `acr_send_pid` (reused as pooled-TC freelist link when detached) |
| `122952` | `acr_send_pid` | Per-actor destination PID cache for single-destination `send` (reused as pooled-TC batch link when detached) |
| `122960` | `acr_direct_msg` | Lock-free direct immediate handoff word (`payload ^ 3`; `0` = empty), populated on untimed parked wake and consumed lock-free in `recv` |

### Context switching (x86-64 FSGSBASE and AArch64 `x28`)

- **Linux x86-64 (`src/xa_acr_x64_switch.aln`)**: `rt_acr_ctx_switch(out_sp_ptr, in_sp, in_tc)` validates preconditions, saves SysV callee-saved GPRs (`rbx`, `rbp`, `r12`..`r15`), stores outgoing SP, switches `GS` to `in_tc`, switches `rsp`, and restores incoming callee-saves. At scheduler initialization, ACR probes `/proc/self/auxv` for `AT_HWCAP2` bit `HWCAP2_FSGSBASE` (overrideable via `ALIEN_ACR_FSGSBASE=0|1`); when supported, `rt_acr_ctx_switch` executes a single `wrgsbase rdx` instruction (`F3 48 0F AE DA`) with zero syscalls, falling back cleanly to checked `arch_prctl(ARCH_SET_GS, in_tc)`.
- **Linux AArch64 (`src/xa_acr_a64_switch.aln`)**: `rt_acr_a64_ctx_switch` saves AAPCS64 integer and FP callee-saves (`x19`..`x27`, `x29`, `x30`, `d8`..`d15`), switches the TC in both `x28` and `TPIDR_EL0` without syscalls, maintains 16-byte SP alignment, and routes fresh frames through a non-returning trampoline (fail-stop exit `124` on illegal return, `125` on invalid preconditions).

### Isolation, scheduling, work-stealing, pooling, and fault tolerance

- **Isolated heaps & guarded stacks**: By default (`ALIEN_ACR_SLAB=1`, `ALIEN_ACR_GUARD_PAGES=0`), green actors are allocated from 256-slot slab regions recycled through per-worker magazines with lazy worker-side TC initialization, a private 16 KiB initial nursery (`ALIEN_ACR_NURSERY_KB`, grows via old-gen promotion / external nursery), a 4 KiB remembered set, a pooled 131,072-byte TC (allocated from 32-slot chunks at a 135,168-byte / 132 KiB stride with a 4 KiB L1/L2 cache-set coloring pad) attached on demand, and a demand-paged software-guarded stack (`ALIEN_ACR_STACK_KB`, default 256 KiB, above the soft stack-overflow trap at `TC+504`). When the number of attached TCs exceeds `ALIEN_ACR_TC_CACHE` (default `1024`), a clean slab actor parking in `recv` (yield kind `6`) detaches its 128 KiB TC back to the TC pool and saves its live TC fields into a compact in-slot block (`act+32 = NULL`), re-attaching a pooled TC on wake (if re-attachment fails under OOM, the actor is force-killed using the worker's reserve TC so monitors/links see an `error` exit). Such a parker also gives back its whole slab slot when it can: just before the switch `rt_acr_park_evac` first verifies that the minimum block layout (`96 + (top - fp) + switch_frame`) fits the 2 KiB class-31 ceiling (skipping GC immediately for deep stacks), then empties its nursery with one ordinary minor GC (`rt_gc_entry`; with no old generation and at most 1 KiB used, survivors are evacuated into a 1 KiB stack scratch buffer first to measure their exact post-GC size, then transferred into an exact-class compact block, otherwise survivors are promoted into its own old generation), and the scheduler (`rt_acr_stk_detach`) checks that the only stack-interior words are the frame-pointer chain and the root restore record (`TC+122920`), then copies the live stack bytes and a sparse TC snapshot into that block (64-byte classes from a per-worker prefaulted chunk, shrunk only when unused) and recycles the slot (`act+40 = 0`, block at `act+248`). On wake, `rt_acr_stk_attach` takes a pooled TC and slot, copies the stack to the new slot top, rebases the saved stack pointer, the frame-pointer chain, `TC+122920`, an on-stack `mv-marker` and the saved hp/hl, and `rt_acr_park_restore` moves the heap block back into the new nursery with a second minor GC. A parked `fanout` actor thus costs one 256-byte descriptor plus a block of about 900 bytes instead of a 4 KiB slot page; deep stacks (an image that does not fit 2 KiB), live `xa-try`/catch/arena/FFI state, guard-page and legacy modes keep their slot. If the TC or slot cannot be re-attached under OOM, the actor (which needs no stack of its own to die) is reaped directly as an `error` exit. Above the TC cache, a spawned child also takes its slot only when it first runs, so freshly recycled slots are reused while still resident. A receiver draining a backlog takes a whole page of queued immediate messages off its mailbox in one locked step into a private batch (`act+232`, free once its inline spawn arguments are decoded) and pops the rest without the mailbox lock (words held in that batch still count toward `ALIEN_ACR_MAX_MBOX` via their unread count at `act+224`). Setting `ALIEN_ACR_GUARD_PAGES=1` or `ALIEN_ACR_SLAB=0` selects per-actor coalesced mappings with a 4 KiB `PROT_NONE` red-zone guard page, 256 KiB of headroom for the stock runtime's unguarded routines, and the largest frame any compiled user function claims (`acr_max_frame`, computed fail-closed on both x86-64 via `src/xa_acr_compile.aln` and AArch64 via `src/xa_acr_compile_a64.aln`), shared across both `spawn` (`src/xa_acr_runtime.aln`) and `future`/`pmap` (`src/xa_acr_par.aln`). In addition, `rt_w1d_eq_rec` enforces a stack floor loaded once per top-level comparison (`TC+504` on non-ACR stacks, and 16 KiB above the `PROT_NONE` guard page on ACR stacks), and `recv-match` compiles clause and `:after` bodies in true tail position (`t27_recv_match_tco`), so infinite actor loops never leak stack frames and deep recursion, deep `equal`, deep map keys, and large frames fail only their own actor cleanly instead of crashing the VM (`t15_small_stack_deep_equal`, `t16_guard_headroom`).
- **M:N scheduler, direct handoff & work-stealing**: `AcrWorker` OS threads (`ALIEN_ACR_WORKERS`, default `max(1, min(online CPUs, 4))`, range `1..64`) use locality-aware local placement / power-of-two-choices flood spreading, per-worker `runnext` LIFO handoff (`AcrWorker+80`), direct actor-to-actor recv handoff (`rt_acr_try_recv_handoff` with Linux-style `rt_acr_finish_handoff` post-switch lock release via `AcrWorker+96`, bypassed while attached TCs exceed `ALIEN_ACR_TC_CACHE`), a worker destination descriptor cache (`AcrWorker+104`/`+112`), acyclic locking (`actor.mbox_lock -> worker.lock`), intrusive active-timer compaction with descriptor reference pinning, and non-blocking `cmpxchg` batch work-stealing with StoreLoad-fenced idle-sleeper wakeups (`ALIEN_ACR_WORK_STEAL=1`) and adaptive idle spinning so idle workers wake immediately and rebalance CPU-bound actors without deadlock risk. While any peer is awake, one idle worker stays a prober (2 ms naps) and rescues a `runnext` actor stranded behind a worker blocked in a syscall once that worker's dispatch progress has stalled for 200 us. Setting `ALIEN_ACR_SIM_SEED=<n>` enables single-worker deterministic seeded scheduling for repeatable runs of a fixed initial actor batch (programs depending on wall-clock timers or post-release native-main timing remain externally timed).
- **Zero-syscall actor resource pooling**: In default slab mode, per-worker slot, pooled-TC, descriptor, and compact spawn-arg magazines exchange 32-node batches through locked global stacks (reused by both workers and native main); detached TCs are scrubbed of nonzero live slots before returning to the TC pool instead of zeroing 128 KiB. In legacy mode (`ALIEN_ACR_SLAB=0` / `ALIEN_ACR_GUARD_PAGES=1`), a bounded per-worker freelist (`ALIEN_ACR_POOL_CAP`, default 256) recycles the coalesced `(stack, TC, nursery, remset)` mapping with cross-worker stealing.
- **Actor descriptors & bounds**: ACR reuses 224-byte descriptors only after their last scheduler, lookup, or link reference drops. Local PIDs are never reused. `ALIEN_ACR_MAX_LIVE` and `ALIEN_ACR_MAX_MBOX` bound live actors and mailbox depth.
- **Distinct `ST_WAITING_IO` (state 5)**: Separates in-flight I/O parks from mailbox/exit wakes so incoming messages or exit signals cannot prematurely wake an actor while the dirty I/O pool or `epoll` reactor owns its request. Every I/O wait (reactor waiter `+56`, dirty job `+120`, future waiter node `+16`) loops on its own completion word, which the completer publishes with release only after it has stopped touching the waiter's stack memory (pinning the actor descriptor across the wake), and `rt_acr_park_wait_io` consumes `act.io_done` (`+216`) as a one-shot wake token, so a late wake from an earlier wait costs the next wait one spurious iteration instead of completing it. A forced exit (`exit-actor` with `'kill`, or a linked crash) lets a dirty file I/O job finish first, SIGKILLs and reaps the direct child of an in-flight dirty subprocess job (`sys-exec`, `proc-spawn`, `proc-write`, `proc-read-line`, `proc-wait`) without waiting on pipes a surviving grandchild still holds, and cancels a pending `epoll` reactor wait (the operation returns `nil`), so an actor parked with no timeout still exits promptly. Subprocesses stay in the caller's process group, so terminal job control and group signals (Ctrl-C, `timeout`) still reach them.
- **Crash isolation, links, and supervisors**: Uncaught errors, division by zero, OOM, and stack overflow unwind through `rt_acr_actor_catch`, reclaim heap memory, switch off-stack to the scheduler worker, unlink the actor, propagate links (`src/xa_acr_links.aln`), and deliver zero-GC `(down pid normal|error)` monitor notices. `lib/acr_supervisor.aln` exposes `link`, `unlink`, `trap-exit`, `exit-actor`, `start-supervisor`, and `start-supervisor-opts` supporting `one-for-one`, `one-for-all`, and `rest-for-one` restart strategies with monotonic sliding restart-intensity windows (`max-restarts` within `max-seconds`).
- **Linear packed-vector moves (`t44_acr_linear_send`)**: When the message of `(send pid v)` is a uniquely owned `!i64-vec` or `!f64-vec` (a `!T` parameter or binding, or a fresh or update expression on one), AIR lowering marks the `rt_b_send` call `send-move` and the ACR pass routes it to `rt_acr_send_move` (stock builds ignore the mark). For a local PID and a vector of at least 64 KiB in the sender's own heap, `rt_acr_mv_detach` moves the whole data pages out with `mremap(MREMAP_MAYMOVE | MREMAP_DONTUNMAP)` on x86-64. Because a move splits the source VMA for good, only an old generation that the next major GC unmaps moves freely; the reused nursery and retained ring regions draw on a process-wide budget of 4,096 moves (`acr_mv_pin_budget`). The vector is copied once instead (its source pages dropped with `MADV_DONTNEED`, whole kernel pages only) when that budget is spent, when the range spans VMAs, when the kernel page size is not 4 KiB (x86-64 Android may emulate 16 KiB pages), and always on AArch64, since qemu-user mishandles `MREMAP_DONTUNMAP`, copies only the partial head and tail pages into a token message, and shrinks the sender's object to an empty vector, so `send` returns an empty vector after a move. `recv` adopts the token with `rt_acr_mv_adopt`: it reserves old-generation space aligned with the staged pages and, when the destination and length are whole kernel pages, moves them in with `mremap(MREMAP_FIXED)` (a retained ring region draws on the same budget; otherwise it copies), so the vector becomes an ordinary object of the receiver's heap that its GC frees and that can be updated in place. Both ends take the page size from `rt_acr_pagesz`, which probes it once on first use, so a send from native `main` before any `spawn` moves as well. A dead or unknown PID, a full mailbox, or a receiver reaped with the token unread (`rt_acr_reap_actor`) unmaps the staged pages at once. Smaller, remote, or non-heap vectors keep the wire copy. [`lib/acr_linear.aln`](../lib/acr_linear.aln) provides `recv-i64-vec` and `recv-f64-vec`, which return the next message as a fresh unique vector so a receiver can move it on again. On x86-64 an 8 MiB move costs tens of microseconds instead of milliseconds. Use-after-send, double send, and use after a branch that sent are compile-time uniqueness errors.

### Bounded dirty I/O pool & dedicated `epoll` reactor

ACR uses two I/O subsystems to park green actors waiting on supported kernel operations without blocking their scheduler workers:

- **Bounded dirty I/O thread pool ([worker routines](../src/xa_acr_dirty_io_pool.aln), [ABI wrappers](../src/xa_acr_dirty_io.aln))**: `ALIEN_ACR_DIRTY_WORKERS` OS threads offload file reads/writes, directory and metadata operations, `read-line`, `sys-exec`, and `proc-spawn`/`proc-write`/`proc-read-line`/`proc-wait`. Calls from green actors park in `ST_WAITING_IO`; the pool works with off-heap arguments, and the caller builds the result on its own heap. A slow operation can still occupy a dirty worker.
- **Linux socket reactor ([`src/xa_acr_reactor.aln`](../src/xa_acr_reactor.aln))**: Worker-local `epoll` shards and dedicated fallback reactors multiplex the eight `unix-*` builtins, TCP/UDP sockets for both address families, zero-copy `sendfile(2)`/`splice(2)` transfers (`acr-net-sendfile`, `acr-net-sendfile-status`, `acr-net-sendfile-with-head`, `acr-net-splice` with whole-relay timeout and dual-endpoint close cancellation, `acr-net-uring-probe`, and `acr-http-send-file` in `lib/acr_http.aln`), and distributed ACR v2 node transport. The socket handle table has 4,096 slots, each with a 48-bit generation, protected by 8 cache-line-separated lock stripes with lock-free CAS borrow/release (`rt_acr_tcp_fd_get`/`put`, reserving one ref at `>= 4294967294` for close) and indexed per-fd waiter lists; writes use `MSG_NOSIGNAL`. TCP reads ([`src/xa_acr_reactor_tcp.aln`](../src/xa_acr_reactor_tcp.aln)) receive into a lazily reserved 64 KiB scratch region of the current worker, re-derived after every park because a stolen actor resumes elsewhere, then copy the bytes out; a thread with no ACR worker (native main or an `--acr --lib` host thread) receives into a 4 KiB buffer on its own stack, and only larger reads map a private buffer. A parked reader therefore keeps no receive buffer resident, and `--acr --lib` shutdown unmaps the regions. Each shard has a deadline min-heap, so finding the next timeout takes O(1), and registering or removing one takes O(log N). Positive waits use `epoll_pwait2` for nanosecond timeouts when available and fall back to millisecond-rounded `epoll_pwait` when the kernel or sandbox rejects it. File transfers route through the dedicated `__acr_rt_tcp_sendfile` hook requiring both `!io` and `!fs-ro`, open with `O_NONBLOCK|O_CLOEXEC` (plus `O_NOFOLLOW` in sandbox mode) before validating regular-file mode, and enforce whole-transfer deadlines and kill checks. On both x86-64 (packed 12-byte `epoll_event`) and AArch64 (aligned 16-byte `epoll_event`), readiness uses `fd + 1` (tagged with a registration generation for persistent edge-triggered registrations) rather than a waiter pointer. Close retires the handle before canceling pending waiters on either key and releasing the slot for reuse.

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

Scheduler settings are read at initialization by [`rt_acr_ensure_sched`](../src/xa_acr_runtime_sched.aln#L1468). The dirty pool reads its own setting when the pool starts.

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
| `ALIEN_ACR_MSG_POOL_CAP` | `0..65536` | `4096` (x64) / `1024` (AArch64) | Max pooled non-immediate ACR message nodes (16 MiB default; trimmed at idle to a 1 MiB warm floor, bounded to 256 nodes per native-main wait, and drained on `--lib` shutdown) |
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

On Linux x86-64 and AArch64, `ALIEN_ACR_IO_URING=1` tries a 256-entry multishot ring per worker. Owned TCP and UDP sockets reuse their existing descriptor borrow and keep a read watch across waits; the runtime adds write interest only while a writer is blocked. Workers drain ready completions directly from the mapped ring, even with no parked actors, and batch submissions with timed waits. There are no SQPOLL kernel threads. Raw descriptor readiness and scheduler nudges still go through epoll, which the ring watches.

Where the kernel supports it, each ring is created `SINGLE_ISSUER | DEFER_TASKRUN` (set `ALIEN_ACR_IO_URING_DEFER=0` to use a cooperative ring instead), so only its owning worker submits and runs completions. A kernel poll keeps its socket alive until that owner cancels it, so closing a UDP or Unix handle waits for the owner to finish the cancel, including on a ring the socket was moved off earlier: the port is free when the close returns. TCP closes never wait, because they already shut the socket down. A worker stuck in one long native call cannot cancel; a close waits for it at most 50 ms per stall, then the release completes asynchronously.

If multishot is unavailable, or `ALIEN_ACR_REACTORS` explicitly requests dedicated reactors, the runtime tries dedicated one-shot rings before falling back to epoll. Rings require `IORING_FEAT_NODROP`, `IORING_FEAT_EXT_ARG`, and `POLL_ADD`, plus `ASYNC_CANCEL` for multishot or `POLL_REMOVE` for one-shot. A failed running ring migrates live waits to epoll with their original deadlines. `acr-net-uring-probe` checks setup only; `acr-net-uring-shards` counts active rings without starting the reactor. Epoll remains the default.

## 5. Verification results and head-to-head benchmarks

### Test gates (`make test-acr`, `make test-acr-a64`)

- **x86-64 ([strict runner](../tests/acr/run-acr-tests.aln))**: **217/217 passed, 0 failures, 0 skips** (expanded in Waves 1–3 with `t32..t42`, `t45_acr_hot_reload`, `t46_acr_rt_qos` flag+env modes, and `xa-acr-selftest-all` (9/9)). The fixture matrix covers `-O1`/`-O2` and `W=1`/`W=4`, including `t15_small_stack_deep_equal`, `t16_guard_headroom`, `t_hunta64_guard_frame`, `xa-acr-selftest-all` (9/9), fairness, work stealing, pooling, 10,000 live actors (`--scale-100k` selects 100,000), stock parity, fail-closed rejections, `recv-match` tail-call elimination (`t27_recv_match_tco`), distributed ACR v2 (`t20_acr_dist_nodes`, `t30_acr_dist_v2`), Internet-grade pure-Alien TLS 1.3 + X.509 v3 CA/P256/RSA-PSS/EKU/KU/typed-SAN/NameConstraints validation (`t21_acr_tls_https`, `t28_acr_tls_ca_p256`, `t_hunt2b_tls_*`, `t_hunt4c_x509_usage`), pure-Alien RFC 6455 WebSockets & unified HTTPS (`t29_acr_ws_https`, `t_hunt3a_ws_close_code`), Wave-T7 `--strict-types` interop (`t22_acr_wave_t7_types`, `t26_acr_strict_libs`), zero-downtime hot code reloading (`lib/acr_reload.aln`, `t45_acr_hot_reload`), opt-in soft-real-time QoS (`--acr-rt-qos`, `lib/acr_qos.aln`, `t46_acr_rt_qos`), forced-exit reactor & subprocess dirty-I/O kill cancellation (`t_hunt2a_kill_*`, `t_hunt3b_kill_proc_read`), TCP handle refcount cap (`t_hunt3a_refcount_cap`), and wake-token/TC lifetime stress (`t21_tc_lifetime_stress`, `t25_reactor_dio_handoff`).
- **AArch64 ([QEMU runner](../tests/acr/run-acr-a64-tests.aln))**: **51/51 passed, 0 failures**. Mirrors the full x86-64 matrix under `qemu-aarch64` across supervision, TCP/UDP/IPv6/DNS/Unix reactor I/O, structured parallelism, HTTP/SSE/HTTPS/WebSockets, Internet-grade TLS 1.3 + X.509 v3 + OpenSSL interop, Distributed ACR v2, `recv-match` TCO, Wave-T7 `--strict-types`, subprocess dirty-I/O kill cancellation, and all regression fixtures.
- **Wave 3 bug hunt ([`t_hunt_acr_w3`](../tests/acr/t_hunt_acr_w3.aln), both runners)**: regressions for `lib/acr_reload.aln` composing with escaping effectful closures (its version registration now threads the spec's `!e` instead of declaring `!dyn`, so registering a pure behavior needs only `!io !actors !try`) and a bounded `grpc-format-timeout`, plus XAO/codec fuzzing, QoS and transfer edge cases, and slab TC churn under `--gc-size 65536`, `ALIEN_ACR_TC_CACHE=2`, `ALIEN_ACR_SIM_SEED` and `ALIEN_ACR_SIM_TC_OOM=1`. The TC ownership, no-lost-wakeup and linear-send models are machine-checked in [`bench/verify/acr/SlabDetachment.lean`](../bench/verify/acr/SlabDetachment.lean).

### 6-Language Concurrency & HTTP/1.1 Benchmark (`bench/acr/conc_bench/`, `W=4`, `2c26103e`)

Zero external dependencies across all 6 languages (`Alien ACR -O2`, `Go 1.27.3`, `Erlang OTP 26`, `Node.js v24.19.0`, `C gcc -O2` pthreads/4-worker `SO_REUSEPORT` `epoll`, `Rust 1.99.1 -O` std). Shared HTTP/1.1 load generator (`64` persistent clients x `200` reqs = `12,800` reqs), median of 5 runs on quiet 192-vCPU AMD EPYC-Genoa, bit-exact checksum parity verified on every cell. See [`bench/acr/conc_bench/README.md`](../bench/acr/conc_bench/README.md) for methodology and raw JSON.

| Workload | Metric | Alien ACR | Go (`go1.27.3`) | Erlang (`OTP-26`) | Node.js (`v24.19.0`) | C (`pthreads`/`epoll`) | Rust (`std`) |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `pingpong` (100k rounds / 200k hops) | ns/hop (wall ms) | **70.97** (14.19 ms) | 161.48 (32.30 ms) | 371.94 (74.39 ms) | 140.31 (28.06 ms) | 6,507.27 (1,301.45 ms) | 7,000.52 (1,400.10 ms) |
| `ring` (N=1000, M=100 / 100k hops) | ns/hop (wall ms) | **121.66** (12.16 ms) | 185.32 (18.53 ms) | 535.96 (53.60 ms) | 262.42 (26.24 ms) | 13,251.37 (1,325.14 ms) | 13,747.94 (1,374.79 ms) |
| `fanout` (live barrier + sum 1..N) | wall ms / VmHWM (KB/actor) | **76.22 ms / 76,800 KB** (1.54 KB/act, N=50k) | 95.82 ms / 136,808 KB (2.74 KB/act, N=50k) | 242.91 ms / 201,300 KB (4.03 KB/act, N=50k) | 95.41 ms / 180,304 KB (3.61 KB/act, N=50k) | 37.32 ms / 3,072 KB (3.07 KB/act, N=1k OS-limit) | 48.46 ms / 6,180 KB (6.18 KB/act, N=1k OS-limit) |
| `churn` (N=10000, batch=64) | us/actor (wall ms) | **0.46** (4.62 ms) | 0.95 (9.47 ms) | 3.37 (33.65 ms) | 0.53 (5.29 ms) | 19.99 (199.94 ms) | 20.74 (207.39 ms) |
| `http_ka` (64x200 = 12,800 reqs) | req/s (p50 / p99 us) | **633,015.4** (87.9 / 234.1 us) | 206,630.1 (230.9 / 1,122.3 us) | 235,729.8 (207.2 / 485.0 us) | 129,157.4 (307.8 / 1,872.1 us) | 592,893.0 (80.0 / **233.9** us) | 518,713.1 (**64.7** / 251.2 us) |

### Head-to-head ACR vs. Stock OS-Thread Benchmark (`make bench-acr`, Linux x86-64, `-O2`)

These single-run Linux x86-64 measurements were recorded on Linux x86-64 (AMD EPYC Genoa) at `199b4b14`; they are not pass thresholds. The `make bench-acr` wall column includes process overhead, while its primary metrics are timed inside the workloads. The separate [HTTP benchmark](../bench/acr/acr_http_bench.aln) uses a different load from the six-language benchmark and has no stock baseline. For encrypted protocols, Raft, and up to 500,000 live actors, see the [Protocol & Scale Showcase](../bench/acr/proto_bench/README.md).

| Benchmark | Metric | Stock OS threads | ACR configuration and result |
| --- | --- | ---: | --- |
| `pingpong 50000` | ns/hop (wall ms) | 6,666 (669) | `W=1`: **71** (10); `W=4`: **70** (10) |
| `pingpong 50000` | ns/hop (wall ms) | 6,666 (669) | `W=1`, `FSGSBASE=0`: 216 (25); `FSGSBASE=1`: 71 (10) |
| `churn 5000` | us/actor (wall ms) | 84.76 (427) | `W=1`, `POOL_CAP=0`: **4.63** (27); `POOL_CAP=16`: **3.70** (22) |
| `fanout 200` | elapsed ms (wall ms) | 6 (12) | `W=4`: **1** (4) |
| `fanout 1000` | elapsed ms (wall ms) | 76 (82) | `W=4`: **3** (7) |
| `fanout 10000` | elapsed ms (wall ms) | not run | `W=4`: **17** (22) |
| `fanout 100000` | elapsed ms (wall ms) | not run | `W=4`: **167** (179) |
| `hog 200` | p50 / p99 / max us | 13 / 22 / 49 | `W=1`: **6 / 12 / 25**; `W=4`: **1 / 17 / 27** |
| HTTP/1.1 keep-alive (64 x 100) | req/s (p50 / p99 us; elapsed ms) | not run | `W=4`: **301,151** (149 / 695; 21) |
| HTTP/1.1 fresh connection (32 x 50) | req/s (p50 / p99 us; elapsed ms) | not run | `W=4`: **23,310** (1,288 / 2,507; 68) |

### Embedding ACR in a host process (`--acr --lib`)

`--acr --lib` builds a relocatable library object for `x86-64-linux`, `aarch64-linux`, `aarch64-linux-android`, `x86-64-linux-android`, `aarch64-apple-darwin`, `aarch64-apple-ios` and `aarch64-apple-ios-sim` (iOS objects are always libraries). Linux libraries use the same pthread runtime as Android (Bionic-compatible `pthread_create`, raw `epoll`, no raw `clone`, `%gs` or `TPIDR_EL0` writes; `!exec` and `!jit` are denied as on Android), and Apple libraries use the `kqueue` reactor with an `EVFILT_USER` wakeup and libSystem pthreads. `--lib-prefix`, `--emit-header` and `--emit-modulemap` work exactly as for stock objects:

```bash
build/alien --acr --lib --lib-dir lib --lib-prefix m4_ --target aarch64-apple-ios --file app.aln \
  --out-obj app.o --emit-header app.h --emit-modulemap module.modulemap
```

In a library every scheduler worker, reactor, dirty-I/O and control thread is a joinable pthread recorded in a bounded thread table, and the never-unmapped allocator chunks are recorded in a ledger. `<pfx>alien_lib_shutdown()` then:

1. fails closed with `-1` (`EBUSY`) while a host thread is still attached (call `<pfx>alien_lib_thread_detach()` first), while a `node-listen` listener or a node peer exists, or while green actors are still alive after a ~2 s drain;
2. raises the stop flag, wakes every idle thread (futex bumps, eventfd writes or `NOTE_TRIGGER`), waits for each one to leave the runtime and `pthread_join`s it;
3. closes the reactor and wakeup fds and every socket still in the ACR handle table, unmaps the shards, fd tables, worker array, timer heaps, actor table and every ledger chunk, and resets the ACR globals;
4. runs the stock teardown (library threads, pool, TLS key, permanent slabs) and returns `0`, so the host may `dlclose()` the library. Reloading it starts from a fresh image; without unloading, a later `<pfx>alien_lib_init()` fails closed as for every stock library. A runtime thread that does not stop within ~5 s makes shutdown return `-1` and leaves the library refusing new attaches.

Executables and non-library objects never reference this machinery: its runtime routines are tree-shaken out and the stop checks sit in `(impl (acr-lib ...))` arms that only library builds select, so their code and data bytes are unchanged. [`tests/multi_target/acr_lib_mobile_test.aln`](../tests/multi_target/acr_lib_mobile_test.aln) runs 3 `dlopen` / workload / shutdown / `dlclose` cycles on x86-64 Linux (thread and fd counts restored, 0 leaked bytes under `strace`), static Bionic runs for both Android ISAs, and Mach-O audits for the three Apple targets.

`--acr` fails closed (non-zero exit, no ELF) on compile flags its compile entries cannot honor: a restrictive `--caps` (anything but `all`), `--check-contracts`, `--trace`, and `--profile`/`--profile-json`. Without this, an `--acr --caps none` build could still perform I/O. `--acr` is likewise rejected with `--jit-aln`, `--sandbox`/`--safe-jit`, `--fast`, `--xao-cache`/`--auto-xao`, `--eval-fast`, daemon modes and non-compiling modes, and `--acr-coop` cannot be combined with `-O2`.

If QEMU is installed outside `/usr/local/bin`, pass its path to the test runner and make sure `build/alien` can also find it on `PATH` for the module-importing examples:

```bash
build/alien-run --lib-dir lib tests/acr/run-acr-a64-tests.aln --qemu "$(command -v qemu-aarch64)"
```

### `ALIEN_ACR_*` runtime environment variables

Scheduler settings are read at initialization by [`rt_acr_ensure_sched`](../src/xa_acr_runtime_sched.aln#L1468). The dirty pool reads its own setting when the pool starts.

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
| `ALIEN_ACR_MSG_POOL_CAP` | `0..65536` | `4096` (x64) / `1024` (AArch64) | Max pooled non-immediate ACR message nodes (16 MiB default; trimmed at idle to a 1 MiB warm floor, bounded to 256 nodes per native-main wait, and drained on `--lib` shutdown) |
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

On Linux x86-64 and AArch64, `ALIEN_ACR_IO_URING=1` tries a 256-entry multishot ring per worker. Owned TCP and UDP sockets reuse their existing descriptor borrow and keep a read watch across waits; the runtime adds write interest only while a writer is blocked. Workers drain ready completions directly from the mapped ring, even with no parked actors, and batch submissions with timed waits. There are no SQPOLL kernel threads. Raw descriptor readiness and scheduler nudges still go through epoll, which the ring watches.

If multishot is unavailable, or `ALIEN_ACR_REACTORS` explicitly requests dedicated reactors, the runtime tries dedicated one-shot rings before falling back to epoll. Rings require `IORING_FEAT_NODROP`, `IORING_FEAT_EXT_ARG`, and `POLL_ADD`, plus `ASYNC_CANCEL` for multishot or `POLL_REMOVE` for one-shot. A failed running ring migrates live waits to epoll with their original deadlines. `acr-net-uring-probe` checks setup only; `acr-net-uring-shards` counts active rings without starting the reactor. Epoll remains the default.
