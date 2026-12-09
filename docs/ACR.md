# ACR: Alien Concurrent Runtime

[Docs Index](README.md) · [Concurrency Guide](concurrency-guide.md) · [Language Guide](language-guide.md) · [CLI & Tooling](cli-and-tooling.md) · [Compiler Internals](internals.md)

**ACR (Alien Concurrent Runtime)** is Alien's first-party, opt-in M:N preemptive green-actor runtime, invoked via `build/alien --acr` (or `--runtime=acr`) on Linux (`x86-64-linux` default, `aarch64-linux`), Android (`aarch64-linux-android`, `x86-64-linux-android` via `epoll`), and Apple Silicon (`aarch64-apple-darwin`, `aarch64-apple-ios`, `aarch64-apple-ios-sim` via `kqueue`; see [Multi-Target Guide](MULTI-TARGET.md)). Its preemptive reduction scheduling, isolated per-actor heaps, and link/supervisor fault-handling model are inspired by BEAM, while staying 100% native to Alien's compiler, portable AIR IR, and static zero-libc ELF64 toolchain.

For tutorials, runnable examples, and guidance on when to pick ACR vs. stock OS-thread actors or pure fork-join parallelism, see the **[Concurrency Guide](concurrency-guide.md)**.

## 1. Zero stock cost & repository layout

Stock Alien keeps its default OS-thread actor runtime completely unchanged. Default builds (`build/alien` without `--acr`) never invoke ACR codegen or runtime lowering and pay **zero runtime overhead**.

- **Compiler & runtime modules (`src/`, 20 of 191 `COMPILER_MODULES`)**: `src/xa_acr_driver.aln`, `src/xa_acr_x64_switch.aln`, `src/xa_acr_a64_switch.aln`, `src/xa_acr_links.aln`, `src/xa_acr_runtime.aln`, `src/xa_acr_runtime_core.aln`, `src/xa_acr_runtime_sched.aln`, `src/xa_acr_dirty_io.aln`, `src/xa_acr_dirty_io_pool.aln`, `src/xa_acr_reactor.aln`, `src/xa_acr_reactor_uring.aln`, `src/xa_acr_reactor_core.aln`, `src/xa_acr_reactor_net.aln`, `src/xa_acr_reactor_node.aln`, `src/xa_acr_reactor_tcp.aln`, `src/xa_acr_uring_pbuf.aln`, [`src/xa_acr_par.aln`](../src/xa_acr_par.aln), `src/xa_acr_pass.aln`, `src/xa_acr_compile.aln`, and `src/xa_acr_compile_a64.aln`.
- **Standard libraries (`lib/`, 53 `lib/acr_*.aln` modules)**:
  - **Supervision, OTP, ETS, hot reload, QoS, linear moves & chaos (8)**: `acr_supervisor` (`link`, `unlink`, `trap-exit`, `exit-actor`, `start-supervisor`, `start-supervisor-opts` with `one-for-one`, `one-for-all`, `rest-for-one` and sliding restart windows), `acr_otp` (GenServer/GenStatem behaviors), `acr_ets` (concurrent ETS-style tables), `acr_reload` (zero-downtime hot code reloading), `acr_qos` and `acr_qos_affinity` (soft-real-time QoS quotas, watermarks, CPU pinning), `acr_linear` (zero-copy linear packed-vector move helpers), and `acr_chaos` (deterministic fault/chaos injection).
  - **Networking, HTTP/1.1, WebSockets & TLS 1.3 (15)**: [`lib/acr_net.aln`](../lib/acr_net.aln) (TCP/UDP over IPv4/IPv6, DNS A/AAAA, `sendfile`/`splice`, UDP GSO/GRO), [`lib/acr_http.aln`](../lib/acr_http.aln) (+ `acr_http_client`, `acr_http_parse`, `acr_http_pool`, `acr_http_tls_buf`: HTTP/1.1 client/server, connection/PSK pooling with DNS-rebind-safe pinned dialing (`http-pool-request-pinned` dials an IPv4 `dial-ip` while sending the real authority as `Host`, `:authority` and TLS SNI, requires a TLS pin or CA trust, and keys connections by `partition-key`, authority and TLS scope), unified HTTP/HTTPS routing, keep-alive, chunked output, SSE, RFC 9112 Section 9.6 linger-on-close, and `:tls-owner` stream enforcement), [`lib/acr_ws.aln`](../lib/acr_ws.aln) (+ `acr_ws_wire`: RFC 6455 WS/WSS client/server, bounded Pong queues, 65536-frame cap, single handshake deadline), and [`lib/acr_tls.aln`](../lib/acr_tls.aln) (+ `acr_tls_asn1`, `acr_tls_crypto`, `acr_tls_msg`, `acr_tls_psk`, `acr_tls_pqc`, `acr_tls_vault`: zero-dependency RFC 8446 TLS 1.3 with `TLS_CHACHA20_POLY1305_SHA256`, AES-128-GCM, `TLS_AES_256_GCM_SHA384`, X25519 + default hybrid `X25519MLKEM768`, ML-DSA-44/65/87 certificates and CertificateVerify, PSK/session tickets, KeyUpdate, HelloRetryRequest, full X.509 v3 + SNI/SAN/EKU/KU/NameConstraints validation, SPKI key pinning, and OpenSSL 3.x interop).
  - **HTTP/2, HTTP/3, QUIC & gRPC (18)**: `acr_h2`, `acr_h2_conn`, `acr_h2_hpack`, `acr_huff` (RFC 9113 HTTP/2 + HPACK Huffman), `acr_h3` (concurrent requests multiplexed on one shared `H3Client`; `acr-h3-request-cap` refuses a response whose DATA payload exceeds a byte cap, or whose raw stream bytes exceed the cap plus 128 KiB, while it streams in and cancels only that stream with `STOP_SENDING` `H3_REQUEST_CANCELLED` (plus `RESET_STREAM` while the request is still unsent) through `quic-stream-abort`, leaving the connection serving; forbidden or malformed response frames close the connection with the RFC 9114 error), `acr_h3_qpack` (RFC 9204 QPACK static & dynamic table codec with `qpack-table-new-encoder`, `qpack-encode-section-stream`, `qpack-table-blocked-count`, and bounded unacked tracking), `acr_quic`, `acr_quic_cc`, `acr_quic_crypto`, `acr_quic_tx` (UDP GSO/GRO coalescing, RFC 9001 Section 6 Key Update helpers, and the O(1) chunked stream send queue: a write conses one chunk and a STREAM frame slices or coalesces queued chunks, so multi-MiB uploads and responses cost linear time; the `SentTree` in `acr_quic_wire` retires each ACK range with one O(log n) AVL range cut), `acr_quic_pqc` (ML-DSA-44/65/87 server identities via `quic-mldsa-server-config` and `SecretBuf` 1-RTT secret vaults), `acr_quic_wire` (RFC 9000/9001 QUIC + HTTP/3 with AES-128-GCM, AES-256-GCM (`TLS_AES_256_GCM_SHA384`, SHA-384 key schedule) and ChaCha20-Poly1305 packet protection and AES-ECB / ChaCha20 header protection on the hardware AEAD builtins, Ed25519 or ML-DSA certificates, RFC 9001 Section 6 key update with 32- or 48-byte secrets including `quic-config-with-max-datagram` and `quic-debug-ku`, and X25519 or hybrid `X25519MLKEM768` (`0x11EC`) key exchange selected by OR-ing `kex-pq-flag`, `kex-pq-only-flag` or `kex-classic-flag` from `acr_quic_crypto` into the `quic-connect-cipher` / `quic-listen-cipher` preference; listeners accept a hybrid share by default, clients offer it only when asked, and the ClientHello spans several Initial CRYPTO frames), and [`lib/acr_grpc.aln`](../lib/acr_grpc.aln) (+ `acr_grpc_codec`, `acr_grpc_health`, `acr_grpc_stream`, `acr_grpc_tls`, `acr_proto`: unary, server-streaming, and bidirectional gRPC with interceptors and health checking over h2c or TLS 1.3/ALPN `h2`/mTLS with per-RPC supervised handler actors, deadlines, flow control, and `GsDispatchOf` zero-closure dispatch).
  - **Distributed clustering, consensus, CRDTs, sessions, wire drivers & observability (10)**: [`lib/acr_cluster.aln`](../lib/acr_cluster.aln) (Distributed ACR v2, remote `monitor`/`demonitor`, cluster registry, TLS 1.3 node bridge), `acr_raft` + `acr_raft_store` (Raft consensus KV with durable WAL and dynamic membership), `acr_swim` (SWIM membership gossip), `acr_crdt` (state/delta CRDTs), `acr_session` (typed session protocols), `acr_pg` and `acr_redis` (PostgreSQL and Redis wire-protocol drivers), and `acr_observer` + `acr_observer_http` (live runtime introspection and HTTP dashboard).
- **Tests & benchmarks**:
  - `tests/acr/` (`make test-acr`, `make test-acr-a64`, `tests/acr/run-acr-tests.aln`, `tests/acr/run-acr-a64-tests.aln`).
  - [`lib/acr_ref.aln`](../lib/acr_ref.aln) provides `(acr-make-ref)` (`!actors`): a positive, process-local reference for correlating actor replies without a mailbox round trip. It returns `nil` on the stock runtime. References are not unique across processes or restarts.
  - [`bench/acr/`](../bench/acr/): `make bench-acr` runs the [harness](../bench/acr/run_acr_bench.aln) against the [actor workloads](../bench/acr/acr_vs_stock.aln). The [concurrency suite](../bench/acr/conc_bench/README.md) compares Alien ACR with Go, Erlang/BEAM, Node.js, C, and Rust. The [protocol and scale suite](../bench/acr/proto_bench/README.md) covers HTTPS (including TLS 1.3 resumption), gRPC, Raft, live-actor scale, and an Alien-only QUIC/HTTP/3 showcase.
- **Actor-free fast-path delegation**: The driver can delegate standalone x86-64 `--file` builds to stock compilation if the [`xac-acr-source-actor-free-p`](../tools/alien_cli/xa_cli_compile.aln#L1539) sees no actor, import, parallelism, socket, or supported blocking-I/O markers (matched case-insensitively, because the reader folds symbol case). AArch64, `--acr-coop`, `--acr-workers`, and `--no-actor-fastpath` bypass delegation.
- **Verification of runtime routines**: ACR Alien-S v2 runtime routines are lowered via `xa-air-rt-lower-routines`, verified by `xa-air-verify-mod-opts` (`privileged`), and linked against stock runtime routines shaken from merged user + ACR references without overriding stock runtime routines or x64 template table entries.

For TLS servers using `acr-tls-accept-fd-opts`, a nonnegative `timeout-ms` gives handshake reads and server flight writes one shared deadline. Without a deadline (negative `timeout-ms`), each flight write has a 10-second timeout. After any HelloRetryRequest, the server sends ServerHello with compatibility CCS if needed, then sends the sealed encrypted handshake flight in a second write.

## 2. Architecture and runtime design

### Per-TC private ACR fields

Stock Alien maps a 131,072-byte (128 KiB) Thread Context (TC) and uses offsets up to `69928`. ACR stores private per-TC state at `TC + 122880` (`0x1E000`, zero-initialized on `mmap`):

- **`122880`:**
  - **Field:** `acr_reds`
  - **Purpose:** Signed remaining reduction budget (default 2000; native main refills to `1<<50` and is never preempted)
- **`122888`:**
  - **Field:** `acr_actor`
  - **Purpose:** `AcrActor*` for green actors; `0` for native main and scheduler workers
- **`122896`:**
  - **Field:** `acr_worker`
  - **Purpose:** Owning `AcrWorker*` for green actors and worker threads; `0` for native main
- **`122904`:**
  - **Field:** `acr_suppress`
  - **Purpose:** Suppression depth (`> 0` defers yields during unwind/startup)
- **`122912`:**
  - **Field:** `acr_pending_yield`
  - **Purpose:** Deferred yield flag set if budget expires while suppressed
- **`122920`:**
  - **Field:** `acr_saved_try`
  - **Purpose:** Saved outer `xa-try` unwind record pointer for `rt_acr_actor_catch`
- **`122928`:**
  - **Field:** `acr_yield_kind`
  - **Purpose:** Switch reason: `1`=preempt, `2`=park, `3`=normal exit, `4`=error exit, `5`=park I/O (`ST_WAITING_IO`), `6`=recv park (eligible for TC detachment)
- **`122936`:**
  - **Field:** `acr_park_dl`
  - **Purpose:** Monotonic absolute nanosecond deadline for `park` (`-1` = infinite, `> 0` = deadline)
- **`122944`:**
  - **Field:** `acr_send_act`
  - **Purpose:** Pinned `AcrActor*` matching `acr_send_pid` (reused as pooled-TC freelist link when detached)
- **`122952`:**
  - **Field:** `acr_send_pid`
  - **Purpose:** Per-actor destination PID cache for single-destination `send` (reused as pooled-TC batch link when detached)
- **`122960`:**
  - **Field:** `acr_direct_msg`
  - **Purpose:** Lock-free direct immediate handoff word (`payload ^ 3`; `0` = empty), populated on untimed parked wake and consumed lock-free in `recv`

### Context switching (x86-64 FSGSBASE and AArch64 `x28`)

- **Linux x86-64 (`src/xa_acr_x64_switch.aln`)**: `rt_acr_ctx_switch(out_sp_ptr, in_sp, in_tc)` validates preconditions, saves SysV callee-saved GPRs (`rbx`, `rbp`, `r12`..`r15`), stores outgoing SP, switches `GS` to `in_tc`, switches `rsp`, and restores incoming callee-saves. At scheduler initialization, ACR probes `/proc/self/auxv` for `AT_HWCAP2` bit `HWCAP2_FSGSBASE` (overrideable via `ALIEN_ACR_FSGSBASE=0|1`); when supported, `rt_acr_ctx_switch` executes a single `wrgsbase rdx` instruction (`F3 48 0F AE DA`) with zero syscalls, falling back cleanly to checked `arch_prctl(ARCH_SET_GS, in_tc)`.
- **Linux AArch64 (`src/xa_acr_a64_switch.aln`)**: `rt_acr_a64_ctx_switch` saves AAPCS64 integer and FP callee-saves (`x19`..`x27`, `x29`, `x30`, `d8`..`d15`), switches the TC in both `x28` and `TPIDR_EL0` without syscalls, maintains 16-byte SP alignment, and routes fresh frames through a non-returning trampoline (fail-stop exit `124` on illegal return, `125` on invalid preconditions).

### Isolation, scheduling, work-stealing, pooling, and fault tolerance

- **Isolated heaps & guarded stacks**: By default (`ALIEN_ACR_SLAB=1`, `ALIEN_ACR_GUARD_PAGES=0`), green actors are allocated from 256-slot slab regions recycled through per-worker magazines with lazy worker-side TC initialization, a private 16 KiB initial nursery (`ALIEN_ACR_NURSERY_KB`, grows via old-gen promotion / external nursery), a 4 KiB remembered set, a pooled 131,072-byte TC (allocated from 32-slot chunks at a 135,168-byte / 132 KiB stride with a 4 KiB L1/L2 cache-set coloring pad) attached on demand, and a demand-paged software-guarded stack (`ALIEN_ACR_STACK_KB`, default 256 KiB, above the soft stack-overflow trap at `TC+504`). When the number of attached TCs exceeds `ALIEN_ACR_TC_CACHE` (default `1024`), a clean slab actor parking in `recv` (yield kind `6`) detaches its 128 KiB TC back to the TC pool and saves its live TC fields into a compact in-slot block (`act+32 = NULL`), re-attaching a pooled TC on wake (if re-attachment fails under OOM, the actor is force-killed using the worker's reserve TC so monitors/links see an `error` exit). Such a parker also gives back its whole slab slot when it can: just before the switch `rt_acr_park_evac` first verifies that the minimum block layout (`96 + (top - fp) + switch_frame`) fits the 2 KiB class-31 ceiling (skipping GC immediately for deep stacks), then empties its nursery with one ordinary minor GC (`rt_gc_entry`; with no old generation and at most 1 KiB used, survivors are evacuated into a 1 KiB stack scratch buffer first to measure their exact post-GC size, then transferred into an exact-class compact block, otherwise survivors are promoted into its own old generation), and the scheduler (`rt_acr_stk_detach`) checks that the only stack-interior words are the frame-pointer chain and the root restore record (`TC+122920`), then stores the live stack bytes and the live TC ranges in that block (64-byte classes from a per-worker prefaulted chunk) and recycles the slot (`act+40 = 0`, block at `act+248`). Actors parked at one code point share almost every one of those words, so `rt_acr_dimg_store` keeps only the words that differ from an immutable per-worker template of the same stack depth (8 slots at sched TC `+127616`, most recently matched first; a word within 1 MiB of the old stack top or inside the actor's descriptor matches by offset): a block holds its header, the heap image, a bitmap over the TC words and stack words, and the differing words, and names its template at block `+8`. A new template is built from the parking image (4 MiB arena in total, never freed while blocks may name it) when no template of that depth leaves at most `max(baseline + 16, words / 8)` words different; the block falls back to the sparse snapshot plus a raw stack copy without one. `rt_acr_park_evac` sizes the block from a shared 64-entry class hint learned from the last matched store of the same stack depth and heap size (only ever raised, so freed blocks keep serving later parks of that shape), else from the sparse layout, which the store then shrinks to its class with 32 bytes of slack. On wake, `rt_acr_stk_attach` takes a pooled TC and slot, rebuilds the TC ranges and stack at the new slot top (a delta block writes every word itself, so a reused TC needs no clear), rebases the saved stack pointer, the frame-pointer chain, `TC+122920`, an on-stack `mv-marker` and the saved hp/hl, and `rt_acr_park_restore` moves the heap block back into the new nursery with a second minor GC. When the block holds only pid boxes and pairs and the restored TC carries no old generation, remset, weak symbols, futures, shared binaries, JIT, FFI or arena state, `rt_acr_park_heap_direct` instead copies it into the nursery during the attach and rebases exactly the roots that minor GC would forward (counted stack slots, saved root registers, TC root ranges and pair fields), so the wake runs no GC. A parked barrier actor of `bench/acr/proto_bench/bench_scale.aln` thus costs one 256-byte descriptor plus a 256- to 320-byte block (a sparse 1,216-byte block before Wave 12D) instead of a 4 KiB slot page; deep stacks (an image that does not fit 2 KiB), live `xa-try`/catch/arena/FFI state, guard-page and legacy modes keep their slot. If the TC or slot cannot be re-attached under OOM, the actor (which needs no stack of its own to die) is reaped directly as an `error` exit. Above the TC cache, a spawned child also takes its slot only when it first runs, so freshly recycled slots are reused while still resident. A child spawned with one or two inline arguments whose function takes exactly that many is called with them from its own stack (`rt_acr_apply_list_entry`), with no argument list and without the TC page of the shared apply buffer (`TC+69800`), so a `ring` actor keeps one TC page fewer resident. A receiver draining a backlog takes a whole page of queued immediate messages off its mailbox in one locked step into a private batch (`act+232`, free once its inline spawn arguments are decoded) and pops the rest without the mailbox lock (words held in that batch still count toward `ALIEN_ACR_MAX_MBOX` via their unread count at `act+224`). Setting `ALIEN_ACR_GUARD_PAGES=1` or `ALIEN_ACR_SLAB=0` selects per-actor coalesced mappings with a 4 KiB `PROT_NONE` red-zone guard page, 256 KiB of headroom for the stock runtime's unguarded routines, and the largest frame any compiled user function claims (`acr_max_frame`, computed fail-closed on both x86-64 via `src/xa_acr_compile.aln` and AArch64 via `src/xa_acr_compile_a64.aln`), shared across both `spawn` (`src/xa_acr_runtime.aln`) and `future`/`pmap` (`src/xa_acr_par.aln`). In addition, `rt_w1d_eq_rec` enforces a stack floor loaded once per top-level comparison (`TC+504` on non-ACR stacks, and 16 KiB above the `PROT_NONE` guard page on ACR stacks), and `recv-match` compiles clause and `:after` bodies in true tail position (`t27_recv_match_tco`), so infinite actor loops never leak stack frames and deep recursion, deep `equal`, deep map keys, and large frames fail only their own actor cleanly instead of crashing the VM (`t15_small_stack_deep_equal`, `t16_guard_headroom`).
- **M:N scheduler, direct handoff & work-stealing**: `AcrWorker` OS threads (`ALIEN_ACR_WORKERS`, default `max(1, min(online CPUs, 4))`, range `1..64`) use locality-aware local placement / power-of-two-choices flood spreading, per-worker `runnext` LIFO handoff (`AcrWorker+80`), direct actor-to-actor recv handoff (`rt_acr_try_recv_handoff` with Linux-style `rt_acr_finish_handoff` post-switch lock release via `AcrWorker+96`, bypassed while attached TCs exceed `ALIEN_ACR_TC_CACHE`), a worker destination descriptor cache (`AcrWorker+104`/`+112`), acyclic locking (`actor.mbox_lock -> worker.lock`), intrusive active-timer compaction with descriptor reference pinning, and non-blocking `cmpxchg` batch work-stealing with StoreLoad-fenced idle-sleeper wakeups (`ALIEN_ACR_WORK_STEAL=1`) and adaptive idle spinning so idle workers wake immediately and rebalance CPU-bound actors without deadlock risk. While any peer is awake, one idle worker stays a prober (2 ms naps) and rescues a `runnext` actor stranded behind a worker blocked in a syscall once that worker's dispatch progress has stalled for 200 us. Setting `ALIEN_ACR_SIM_SEED=<n>` enables single-worker deterministic seeded scheduling for repeatable runs of a fixed initial actor batch (programs depending on wall-clock timers or post-release native-main timing remain externally timed).
- **Zero-syscall actor resource pooling**: In default slab mode, per-worker slot, pooled-TC, descriptor, and compact spawn-arg magazines exchange 32-node batches through locked global stacks (reused by both workers and native main); detached TCs are scrubbed of nonzero live slots before returning to the TC pool instead of zeroing 128 KiB. In legacy mode (`ALIEN_ACR_SLAB=0` / `ALIEN_ACR_GUARD_PAGES=1`), a bounded per-worker freelist (`ALIEN_ACR_POOL_CAP`, default 256) recycles the coalesced `(stack, TC, nursery, remset)` mapping with cross-worker stealing.
- **Lock-free message nodes & vDSO clocks**: Non-immediate message nodes come from a per-worker magazine (sched TC `+127600`, at most 256 KiB) that refills from and spills to the byte-capped global pool in 32-node (x64) or 8-node (AArch64) batches, so a fan-out takes `acr_msg_lock` about once per batch; the global pool is trimmed only after 250 ms without pool activity. Native main's mailbox also has a lock-free fan-in lane: a green sender's single immediate word to native main is pushed onto a Treiber stack (`rt_acr_mlane_push`, 16-byte nodes from a per-worker magazine at sched TC `+127696`, the head word packing the lane depth in bits 48..63) instead of contending for main's mailbox lock. Every locked delivery to main first spills the lane into the queue, and main takes the lane under its lock only once its queue is empty, so each sender's messages stay in order; from 64 lane words a pusher that wins main's lock without waiting spills the lane, at 4,096 words or within 8,192 messages of `ALIEN_ACR_MAX_MBOX` (and below a 65,536-message cap, under `ALIEN_ACR_SIM_SEED` and in `--acr --lib` objects) the locked path is used. The words main has taken off the lane into its private batch keep counting toward `ALIEN_ACR_MAX_MBOX` (their unread count at `act+224`), so the cap stays exact. A push onto an empty lane wakes a sleeping main, as does a spill whose page allocation failed and left the lane words on the overflow chain; main rechecks the lane and that chain after publishing its sleep flag. Staged io_uring writes reuse cached 64 KiB slabs (`ALIEN_ACR_URING_SEND_POOL_CAP`); a slab goes back to the pool only after every SEND op on it completed through its CQE. Under `--acr`, `sys-time-ns`, every `recv-match` `:after` deadline (`rt_b_recv_deadline` -> `rt_acr_recv_deadline`) and the reactor, TCP, node and dirty-I/O deadline reads use the Linux vDSO `clock_gettime` probed at scheduler start (`ALIEN_ACR_NO_VDSO=1` falls back to the syscall), so steady-state TLS + HTTP/2 serving issues no `clock_gettime` syscalls.
- **Actor descriptors & bounds**: ACR reuses 224-byte descriptors only after their last scheduler, lookup, or link reference drops. Local PIDs are never reused; they are published in a 262,144-bucket table (2 MiB of demand-zero pages, so a lookup among half a million live actors walks about two descriptors) behind 256 stripe locks. Liveness checks (`rt_acr_pid_alive`, which `lib/acr_http.aln`, `lib/acr_session.aln` and `lib/mvc/app.aln` call on every request) take no lock, pin or reference count: `rt_acr_tbl_alive_lf` walks the bucket with acquire loads (inserts publish the bucket head with release), trusts a descriptor whose PID word matches before and after its live flag is read (PIDs are never reused, and reaping clears the flag with release before any DOWN is delivered), and proves a PID absent only when the stripe's unlink sequence was even and unchanged across the walk (every unlink makes it odd around its release-stored chain edits); a walk that races an unlink in the same stripe falls back to the locked lookup. `ALIEN_ACR_MAX_LIVE` and `ALIEN_ACR_MAX_MBOX` bound live actors and mailbox depth.
- **Distinct `ST_WAITING_IO` (state 5)**: Separates in-flight I/O parks from mailbox/exit wakes so incoming messages or exit signals cannot prematurely wake an actor while the dirty I/O pool or `epoll` reactor owns its request. Every I/O wait (reactor waiter `+56`, dirty job `+120`, future waiter node `+16`) loops on its own completion word, which the completer publishes with release only after it has stopped touching the waiter's stack memory (pinning the actor descriptor across the wake), and `rt_acr_park_wait_io` consumes `act.io_done` (`+216`) as a one-shot wake token, so a late wake from an earlier wait costs the next wait one spurious iteration instead of completing it. A forced exit (`exit-actor` with `'kill`, or a linked crash) lets a dirty file I/O job finish first, SIGKILLs and reaps the direct child of an in-flight dirty subprocess job (`sys-exec`, `proc-spawn`, `proc-write`, `proc-read-line`, `proc-wait`) without waiting on pipes a surviving grandchild still holds, and cancels a pending `epoll` reactor wait (the operation returns `nil`), so an actor parked with no timeout still exits promptly. Subprocesses stay in the caller's process group, so terminal job control and group signals (Ctrl-C, `timeout`) still reach them.
- **Crash isolation, links, and supervisors**: Uncaught errors, division by zero, OOM, and stack overflow unwind through `rt_acr_actor_catch`, reclaim heap memory, switch off-stack to the scheduler worker, unlink the actor, propagate links (`src/xa_acr_links.aln`), and deliver zero-GC `(down pid normal|error)` monitor notices. `lib/acr_supervisor.aln` exposes `link`, `unlink`, `trap-exit`, `exit-actor`, `start-supervisor`, and `start-supervisor-opts` supporting `one-for-one`, `one-for-all`, and `rest-for-one` restart strategies with monotonic sliding restart-intensity windows (`max-restarts` within `max-seconds`).
- **Linear packed-vector moves (`t44_acr_linear_send`)**: When the message of `(send pid v)` is a uniquely owned `!i64-vec` or `!f64-vec` (a `!T` parameter or binding, or a fresh or update expression on one), AIR lowering marks the `rt_b_send` call `send-move` and the ACR pass routes it to `rt_acr_send_move` (stock builds ignore the mark). For a local PID and a vector of at least 64 KiB in the sender's own heap, `rt_acr_mv_detach` moves the whole data pages out with `mremap(MREMAP_MAYMOVE | MREMAP_DONTUNMAP)` on x86-64. Because a move splits the source VMA for good, only an old generation that the next major GC unmaps moves freely; the reused nursery and retained ring regions draw on a process-wide budget of 4,096 moves (`acr_mv_pin_budget`). The vector is copied once instead (its source pages dropped with `MADV_DONTNEED`, whole kernel pages only) when that budget is spent, when the range spans VMAs, when the kernel page size is not 4 KiB (x86-64 Android may emulate 16 KiB pages), and always on AArch64, since qemu-user mishandles `MREMAP_DONTUNMAP`, copies only the partial head and tail pages into a token message, and shrinks the sender's object to an empty vector, so `send` returns an empty vector after a move. `recv` adopts the token with `rt_acr_mv_adopt`: it reserves old-generation space aligned with the staged pages and, when the destination and length are whole kernel pages, moves them in with `mremap(MREMAP_FIXED)` (a retained ring region draws on the same budget; otherwise it copies), so the vector becomes an ordinary object of the receiver's heap that its GC frees and that can be updated in place. Both ends take the page size from `rt_acr_pagesz`, which probes it once on first use, so a send from native `main` before any `spawn` moves as well. A dead or unknown PID, a full mailbox, or a receiver reaped with the token unread (`rt_acr_reap_actor`) unmaps the staged pages at once. Smaller, remote, or non-heap vectors keep the wire copy. [`lib/acr_linear.aln`](../lib/acr_linear.aln) provides `recv-i64-vec` and `recv-f64-vec`, which return the next message as a fresh unique vector so a receiver can move it on again. On x86-64 an 8 MiB move costs tens of microseconds instead of milliseconds. Use-after-send, double send, and use after a branch that sent are compile-time uniqueness errors.

### Bounded dirty I/O pool & dedicated `epoll` reactor

ACR uses two I/O subsystems to park green actors waiting on supported kernel operations without blocking their scheduler workers:

- **Bounded dirty I/O thread pool ([worker routines](../src/xa_acr_dirty_io_pool.aln), [ABI wrappers](../src/xa_acr_dirty_io.aln))**: `ALIEN_ACR_DIRTY_WORKERS` sets the base size of each lane. The pool offloads file reads/writes, directory and metadata operations, `fd-fdatasync`, `fd-fsync-dir`, `read-line`, `sys-exec`, and `proc-spawn`/`proc-write`/`proc-read-line`/`proc-wait`. Green actors park in `ST_WAITING_IO`; the pool works with off-heap arguments, and the caller builds the result on its own heap. On Linux, filesystem syncs run on the slow lane, separate from fast-lane operations such as regular-file `read-file` and `sys-stat`. A slow operation can still occupy a dirty worker.
- **File locks on Linux**: Native main calls `fd-flock` directly, as do green actors using `LOCK_NB` or `LOCK_UN`. For a blocking shared or exclusive acquisition, a green actor first tries `LOCK_NB` and parks only on `EWOULDBLOCK`. One slow-lane worker at a time services deferred retries. A lone waiter retries every 5 ms. With other retries queued, a job backs off to 25 ms after four 5 ms retries. Two deadline-ordered FIFOs keep retries separate from ready demand. Below the pool cap, the pool can add a retry worker if every slow-lane worker is counted as blocked on a pipe, stdin, or a subprocess. Blocking calls that are not counted, such as a slow filesystem sync, can still delay a retry. Killing a parked actor need not wait for the lock holder. A contended `fd-flock` records the descriptor's `(st_dev, st_ino)` with `fstat` before parking and checks both before each retry. A failed `fstat` or a mismatch returns `-EBADF` (`-9`). This check cannot detect reopening the same inode or a close and reuse between the initial probe and any retry's `flock`. `fd-flock` and `fd-fdatasync` still borrow the original descriptor: keep it open until the call returns or the actor's monitor delivers `down`. No helper duplicate is closed, since on Linux that could discard process-owned POSIX record locks. If an acquisition already in flight succeeds as the actor is killed, the lock belongs to the caller's open file description, not the actor. The runtime does not issue `LOCK_UN` on cancellation because that could undo another user's lock on the same open file description. The descriptor owner or supervisor remains responsible for unlocking or closing all aliases. `fd-open`, `fd-close`, `fd-size`, `fd-ftruncate`, the `fd-fallocate` variants, `fd-write-append`, and positional reads/writes (including `u8` variants) still run synchronously and can stall a worker on slow storage or special files. Apple PAL support for these syscalls is unchanged.
- **Linux socket reactor ([manifest](../src/xa_acr_reactor.aln), [shards and waiters](../src/xa_acr_reactor_core.aln), [io_uring backends](../src/xa_acr_reactor_uring.aln), [sockets](../src/xa_acr_reactor_net.aln), [node transport](../src/xa_acr_reactor_node.aln))**: Worker-local `epoll` shards and dedicated fallback reactors multiplex the eight `unix-*` builtins, TCP/UDP sockets for both address families, zero-copy `sendfile(2)`/`splice(2)` transfers (`acr-net-sendfile`, `acr-net-sendfile-status`, `acr-net-sendfile-with-head`, `acr-net-splice` with whole-relay timeout and dual-endpoint close cancellation, `acr-net-uring-probe`, and `acr-http-send-file` in `lib/acr_http.aln`), and distributed ACR v2 node transport. The socket handle table has 4,096 slots, each with a 48-bit generation, protected by 8 cache-line-separated lock stripes with lock-free CAS borrow/release (`rt_acr_tcp_fd_get`/`put`, reserving one ref at `>= 4294967294` for close) and indexed per-fd waiter lists; writes use `MSG_NOSIGNAL`. TCP reads ([`src/xa_acr_reactor_tcp.aln`](../src/xa_acr_reactor_tcp.aln)) receive into a lazily reserved 64 KiB scratch region of the current worker, re-derived after every park because a stolen actor resumes elsewhere, then copy the bytes out; a thread with no ACR worker (native main or an `--acr --lib` host thread) receives into a 4 KiB buffer on its own stack, and only larger reads map a private buffer. A parked reader therefore keeps no receive buffer resident, and `--acr --lib` shutdown unmaps the regions. Each shard has a deadline min-heap, so finding the next timeout takes O(1), and registering or removing one takes O(log N). Positive waits use `epoll_pwait2` for nanosecond timeouts when available and fall back to millisecond-rounded `epoll_pwait` when the kernel or sandbox rejects it. File transfers route through the dedicated `__acr_rt_tcp_sendfile` hook requiring both `!io` and `!fs-ro`, open with `O_NONBLOCK|O_CLOEXEC` (plus `O_NOFOLLOW` in sandbox mode) before validating regular-file mode, and enforce whole-transfer deadlines and kill checks. On both x86-64 (packed 12-byte `epoll_event`) and AArch64 (aligned 16-byte `epoll_event`), readiness uses `fd + 1` (tagged with a registration generation for persistent edge-triggered registrations) rather than a waiter pointer. Close retires the handle before canceling pending waiters on either key and releasing the slot for reuse.

### TCP peer addresses and shutdown signals

`acr_net/acr-tcp-peer-addr` accepts a connected TCP handle returned by ACR. It borrows the handle across `getpeername(2)` so a concurrent close cannot redirect the lookup to a reused OS descriptor. The result is a numeric `IP:port` for IPv4, `[IP]:port` for IPv6, or `nil` for invalid, closed, unconnected, or non-TCP handles. IPv4 peers on a dual-stack IPv6 listener use RFC 5952 mixed notation, for example `[::ffff:127.0.0.1]:54321`. No reverse DNS lookup is performed.

`acr_net/acr-signal-arm` replaces the process-wide SIGINT and SIGTERM dispositions until process exit. Call it and check the result before advertising readiness; without opt-in, the dispositions are unchanged. `acr-signal-wait` also arms on demand. Each signal is represented by a pending bit and is consumed by only one waiter; repeated deliveries can coalesce, and SIGINT is returned first if both are pending. A waiting actor parks on reactor timers in slices of at most 10 ms and does not consume mailbox messages. Signal collection is for standalone ACR processes on Linux and macOS, not `--lib` or iOS library builds, where process-wide handlers could outlive the image. TCP peer lookup is available in those library builds.

### Structured parallelism on green actors

`future`/`force`, `pmap`, `pmap-vec`, `pfold`, and `par-run` (the lowering target for `par-let`) use [ACR's parallel runtime](../src/xa_acr_par.aln) under `--acr`. This lets one program combine actors and structured parallelism on the same scheduler. `force` parks a green actor while its future is pending. ACR uses actor-local heaps and transfers results back; the stock `pmap` borrowed-input fast path does not describe the ACR implementation. Read-only borrows of outer `!T` owners and `&T` parameters inside `par-let` work under `--acr` with the same static rules as stock (B1 to B3). Before branch 1 runs inline on the caller's heap, every spawned branch gets a private deep copy of its captures (`rt_acr_copy_capture`, falling back to `rt_w2p_copy_capture` for captures over one 4 KiB block, 16 KiB on AArch64): every object in the caller's nursery (which holds open `with-arena` frames) or old space (which holds large blocks and a green actor's own captures) is copied, so a collection, arena reset or error unwind on the caller never reaches a running branch, and the borrowed owner keeps updating in place after the join. A branch whose copy space or registration tables cannot be mapped runs lazily on the caller's heap at the join instead of aborting. Copies cost time and memory proportional to the captured data, so large borrowed inputs are cheaper on the stock pool, which reads them in place ([runtime contract](AIR.md#par-let-read-only-borrow-runtime-contract-invariants-i1-to-i7)). `pfold` keeps the stock reduction tree, which depends only on the input length n (`clamp(n / 32, 1, 4096)` chunks, spread over at most 64 green actors), so its results and its first error match stock and `alien-eval` for any combiner and any `ALIEN_ACR_WORKERS`. As in stock, `spawn` rejects an improper argument list with a catchable error before it creates the actor.

The `acr-http-request` client returns the final response after informational responses such as `103 Early Hints`. Response headers use lowercase names. A single `set-cookie` value is a string; repeated values are returned as a list of strings in wire order, without splitting commas inside a cookie. Pass a list under `Set-Cookie` to `acr-http-response` to emit separate cookie lines; an empty list emits none. The library writes its own message framing: handler or caller `Content-Length` and `Transfer-Encoding` fields are dropped (a handler `Content-Length` is kept only on `HEAD` and `304` responses), and a handler response with a `1xx` status closes the connection.

On a keep-alive connection, the server reuses its last parse for a standalone `GET` or `HEAD` head of at most 256 bytes. A byte-identical head reuses the parse directly. A head that changes only the value of one field line derives the new request from the previous one instead (`repeat-http-request` in [`lib/acr_http_parse.aln`](../lib/acr_http_parse.aln)). This applies to per-request IDs, trace IDs and rotating tokens. The field must occur once and must not be `Host`, `Connection`, `Content-Length` or `Transfer-Encoding`. Its name, colon and line ends must stay in place, and the new value passes the same control-byte check and OWS trimming as the full parser, so the request record equals a full parse. Every other head, including partial heads and pipelined suffixes, takes the strict parser. [`t_w12b_http_varied_rss`](../tests/acr/t_w12b_http_varied_rss.aln) covers varied values, duplicate fields, framing fields, pipelining and rejection, and checks that no request's bytes leak into another response.

## 3. Compiler preemption pass and post-RA CFG verifier

`src/xa_acr_pass.aln` runs on AIR-L after Stage 1 optimization and before register allocation (on both x86-64 via `src/xa_acr_compile.aln` and AArch64 via `src/xa_acr_compile_a64.aln`):

1. **Static feature audit (fail-closed)**: Walks user `call.rt`, `tailcall.rt`, `h.clo.new`, `l.sym.addr`, quotes, data, and `bclo-refs`. Rejects in-process JIT and its sandboxes (`xa-jit-call`, `xa-jit-sandbox*`) and `mmap-file` (distributed TCP nodes `node-listen`/`node-connect` are rewritten onto non-blocking ACR dirty-I/O + HMAC-SHA256 peer transport).
2. **Runtime rewriting**: Rewrites stock actor and parallel builtins (including first-class closures), routes `unix-*` and `acr_net` hooks to the socket reactor, and routes supported filesystem, stdin and subprocess operations to the dirty pool. Supervision and networking hooks lower directly to `call.rt` or `tailcall.rt`.
3. **Preemption checkpoint insertion**: Finds every AIR-L cycle header via 3-color DFS, verifies no cycle header takes raw `ptr` block parameters, rematerializes each foreign `(l.i64.to.ptr x) (cap ffi)` pointer that -O2 LICM or FFI loop versioning hoisted out of a loop at the top of every other block that reads it (so no raw `ptr` is live across a header poll, AIR rule P1), inserts ordinary GC-safepoint `(call.rt (sym rt_acr_poll))` at entry block 0 and every cycle header (omitted only when `--acr-coop` is explicitly requested), and verifies the module with `xa-air-verify-mod-opts`. On x86-64, the `rt_acr_poll` fast path is 3 instructions (`sub qword ptr gs:[122880], 1; jle rt_acr_poll_slow; ret`).
4. **Post-RA CFG verification**: Runs `xa-acr-verify-post-ra-cfg` after register allocation and peephole optimization on every user function, verifying complete jump-table target coverage (each dispatch is wired to the exact targets its emitted `xjtbl_*` table lists, on both targets, and a dispatch whose table is missing from that metadata fails closed; on x86-64 a switch's scratch-temp restore between the table load and `jmp r11` keeps the dispatch in each form the backend emits for it: the reload from `[rbp + off]`, the register move that peephole slot forwarding turns it into, and the `mov reg, imm` or, for zero, the self-zeroing `xor reg, reg` that constant forwarding makes of a known value; any other instruction there, a non-self `xor` included, and any write to `r11` fails closed), zero poll-free cycles, zero unpolled external or indirect tail-jumps from every entry root, and a finite straight-line bound (`<= 100000` instructions). The roots are block 0, every block with a global label, and every block whose label is address-taken (a catch handler's `lea`/`adr`, a RIP-relative load or data word, or a direct call), regardless of incoming edges, since runtime unwind enters a landing pad without crossing any poll. An unreferenced local label (dead code that `-O2` jump threading leaves behind) is not a root.

## 4. CLI flags and runtime configuration knobs

### `build/alien` ACR CLI flags

- **`--acr` *(or `--runtime=acr`)*:** Compile and link using the ACR M:N green-actor runtime (`--runtime=stock` is the default).
- **`--acr-workers <N>`:** Set `ALIEN_ACR_WORKERS` for the driver-launched run (`1..64`); not embedded in the output binary.
- **`--acr-coop`:** Omit preemption polls for fairness ablations. Requires `--acr` and cannot be combined with `-O2`.
- **`--acr-rt-qos`:** Opt-in soft-real-time QoS build: stamps `lib/acr_qos.aln` enabled (requires `--acr`; runtime alternative is `ALIEN_ACR_RT_QOS=1`).
- **`--no-actor-fastpath`:** Disable automatic stock delegation for eligible actor-free x86-64 `--file` builds.
- **`--target <x86-64-linux|aarch64-linux>`:** Select x86-64 (default) or AArch64 ACR codegen and ELF64 output.

`--acr` ELF builds (x86-64 and AArch64 Linux) honor `--caps <mask>`, `--check-contracts` and `-g` (with `--debug-prefix-map`), alone or combined with `-O2`, `--acr-coop` and `--acr-rt-qos`; the CLI then calls `xa-acr-compile-elf-opts` / `xa-acr-compile-a64-elf-opts`, while builds without those flags keep their packed entries and stay byte-identical. `--caps` is checked statically before codegen: `--caps actors` admits `spawn`/`send`/`recv` and rejects `!io`, `!fs`, `!net` and `!exec` at compile time, `--caps none` also rejects `!actors`, and `--caps actors,io` adds `!io` only. Under `--check-contracts` a `requires`, `ensures` or refinement violation inside a green actor is catchable with `xa-try`; uncaught, it crashes only that actor (its monitors receive `(down pid error)`). `-g` appends DWARF 4 lines, parameters, CFI and `.symtab` to the unchanged image; `gdb` backtraces from a green actor end at `rt_acr_ctx_trampoline` (see [DEBUG-INFO.md](DEBUG-INFO.md#10-scope-limits--next-steps)). [`tests/acr/t64_acr_dwarf_caps.aln`](../tests/acr/t64_acr_dwarf_caps.aln) covers all three on x86-64 `-O1`/`-O2` (with a live `gdb` session) and AArch64 under `qemu-aarch64`.

`--acr` fails closed (non-zero exit, no ELF) on compile flags its compile entries cannot honor: `--trace` and `--profile`/`--profile-json`, plus `--caps` (other than `all`), `--check-contracts` and `-g` for `--acr --lib` / Apple / Android objects. `--acr` is likewise rejected with `--jit-aln`, `--sandbox`/`--safe-jit`, `--fast`, `--xao-cache`/`--auto-xao`, `--eval-fast`, daemon modes and non-compiling modes, and `--acr-coop` cannot be combined with `-O2`.

If QEMU is installed outside `/usr/local/bin`, pass its path to the test runner and make sure `build/alien` can also find it on `PATH` for the module-importing examples:

```bash
build/alien-run --lib-dir lib tests/acr/run-acr-a64-tests.aln --qemu "$(command -v qemu-aarch64)"
```

### `ALIEN_ACR_*` runtime environment variables

Scheduler settings are read at initialization by [`rt_acr_ensure_sched`](../src/xa_acr_runtime_sched.aln#L1506). The dirty pool reads its own setting when the pool starts.

- **`ALIEN_ACR_WORKERS`:**
  - **Range:** `1..64`
  - **Default:** `max(1, min(online CPUs, 4))`
  - **Purpose:** Scheduler OS worker threads
- **`ALIEN_ACR_BUDGET`:**
  - **Range:** `1..100000000`
  - **Default:** `2000`
  - **Purpose:** Reductions per preemptive time slice
- **`ALIEN_ACR_STACK_KB`:**
  - **Range:** `64..2048`
  - **Default:** `256`
  - **Purpose:** Usable demand-paged stack (KiB) per green actor above the overflow trap (the guard margin is mapped below it)
- **`ALIEN_ACR_MAX_LIVE`:**
  - **Range:** `1..1000000`
  - **Default:** `100000`
  - **Purpose:** Maximum simultaneous live green actors
- **`ALIEN_ACR_MAX_MBOX`:**
  - **Range:** `1..100000000`
  - **Default:** `1000000`
  - **Purpose:** Maximum queued messages per actor mailbox
- **`ALIEN_ACR_FSGSBASE`:**
  - **Range:** `0..1`
  - **Default:** `1` (auto)
  - **Purpose:** Enable `wrgsbase` when kernel `HWCAP2_FSGSBASE` is present
- **`ALIEN_ACR_POOL_CAP`:**
  - **Range:** `0..256`
  - **Default:** `256`
  - **Purpose:** Legacy per-worker recycled `(stack, TC, nursery, remset)` freelist capacity (`ALIEN_ACR_SLAB=0` / `ALIEN_ACR_GUARD_PAGES=1`)
- **`ALIEN_ACR_SLAB`:**
  - **Range:** `0..1`
  - **Default:** `1`
  - **Purpose:** Enable 256-slot slab actor regions and per-worker magazines (`0` selects per-actor mappings)
- **`ALIEN_ACR_GUARD_PAGES`:**
  - **Range:** `0..1`
  - **Default:** `0`
  - **Purpose:** Force per-actor mappings with a `PROT_NONE` guard page below every actor stack
- **`ALIEN_ACR_NURSERY_KB`:**
  - **Range:** `16..256`
  - **Default:** `16`
  - **Purpose:** Initial per-actor nursery size in KiB
- **`ALIEN_ACR_NURSERY_MAX`:**
  - **Range:** `0..262144`
  - **Default:** automatic
  - **Purpose:** Explicit adaptive nursery limit in bytes for slab actors; `0` disables adaptive growth
- **`ALIEN_ACR_TC_CACHE`:**
  - **Range:** `0..1000000`
  - **Default:** `1024`
  - **Purpose:** Max attached pooled TCs retained across `recv` parks (`0` detaches every clean `recv`-parked slab actor)
- **`ALIEN_ACR_MSG_POOL_CAP`:**
  - **Range:** `0..65536`
  - **Default:** `4096` (x64) / `1024` (AArch64)
  - **Purpose:** Max pooled non-immediate ACR message nodes (16 MiB default). At `>= 512` nodes each worker also keeps a lock-free magazine of at most 256 KiB (64 nodes on x64, 16 on AArch64, outside the cap and never trimmed) that refills and spills in half-magazine batches. The global pool is trimmed to a 1 MiB warm floor only after 250 ms without pool activity (idle hysteresis; idle workers wake once the deferred trim is due), at most 256 nodes per native-main wait, and every pooled node and magazine is drained on `--lib` shutdown
- **`ALIEN_ACR_OLD_POOL_CAP`:**
  - **Range:** `0..1073741824`
  - **Default:** `67108864` (64 MiB)
  - **Purpose:** Byte cap for the power-of-2 ACR old-gen slab pool (`64K`/`128K`/`256K`/`512K`/`1M`/`2M`; per-worker magazines hold up to 512 KiB of each small bucket and one 1 MiB and one 2 MiB slab; `0` disables pooling; native ACR executables read it on first pool use, so it also covers a native-main GC before the first spawn. `--acr --lib` embedded objects do not populate `rt_cli_envp`, so they ignore this variable and use the 64 MiB default; `--lib` shutdown stores a `-1` sentinel so late frees unmap instead of re-pooling; trimmed at idle to a 4 MiB global warm floor, 1 MiB when cap < 4 MiB, 0 under low cap, and drained on `--lib` shutdown). Above a low cap a bucket is trimmed only after it has served no allocation for 250 ms (10 ms while the pool is over its warm budget), so the brief idle gaps of a busy server keep the slabs its next major GCs recycle. Pooled slabs stay resident up to a warm budget of 8 MiB per worker (32 to 64 MiB); past that, `rt_acr_old_zero` drops each freed slab's used pages after the first with `MADV_DONTNEED` (once a one-time probe has shown that a successful drop zeroes pages, never on Apple, whose `MADV_FREE` may keep the bytes; otherwise, and whenever a drop fails, it zeroes them by hand), so a burst of major GCs cannot keep hundreds of MiB of garbage resident under a raised cap. A major GC leaves a pooled to-space untrimmed and minor GCs then promote into it only up to about what a trim would have kept (`rt_acr_old_soft_end`: semi-space size + nursery + 4 KiB), so the next to-space lands in the same bucket
- **`ALIEN_ACR_SIM_SEED`:**
  - **Range:** `0..2^60`
  - **Default:** `0` (off)
  - **Purpose:** Deterministic single-worker seeded scheduling for repeatable actor-batch simulation
- **`ALIEN_ACR_SIM_TC_OOM`:**
  - **Range:** `0..1`
  - **Default:** `0`
  - **Purpose:** Test-only (active when `ALIEN_ACR_SIM_SEED!=0`): inject TC re-attach OOM to verify force-kill teardown
- **`ALIEN_ACR_WAKE_STATS`:**
  - **Range:** `0..1`
  - **Default:** `0`
  - **Purpose:** Diagnostic: count stack-detached wake restores in `rt_acr_park_heap_direct` (`direct_ok`, `direct_pair`, `direct_root` when a saved root register or TC root range was rebased, `fallback_gc` for a nonempty mixed image left to the minor-GC restore), template-delta parked images stored (`delta_img`) and restored (`delta_wake`), and words pushed onto native main's fan-in lane (`lane_push`), and print `ACR-WAKE-STAT <name>` to stderr on each counter's first event. Native ACR executables only (`--acr --lib` objects do not populate `rt_cli_envp` and stay off). Unset or `0`: no counting; each detached-wake restore adds one load of the cached setting plus untaken compare-and-branches
- **`ALIEN_ACR_WORK_STEAL`:**
  - **Range:** `0..1`
  - **Default:** `1`
  - **Purpose:** Enable non-blocking `cmpxchg` work-stealing with Dekker idle-worker wakeup
- **`ALIEN_ACR_DIRTY_WORKERS`:**
  - **Range:** `1..16`
  - **Default:** `2`
  - **Purpose:** Bounded dirty I/O worker pool size
- **`ALIEN_ACR_REACTOR_SPIN`:**
  - **Range:** `0..4096`
  - **Default:** `0`
  - **Purpose:** Opt-in non-blocking `epoll_pwait(0)` busy-poll rounds before reactor sleep
- **`ALIEN_ACR_IO_URING`:**
  - **Range:** `0..1`
  - **Default:** `0`
  - **Purpose:** Opt in to the native Linux `io_uring` readiness reactor; fall back to epoll if ring initialization fails
- **`ALIEN_ACR_URING_PBUF`:**
  - **Range:** `0`, `2..256`
  - **Default:** `256`
  - **Purpose:** With `ALIEN_ACR_IO_URING=1` on `DEFER_TASKRUN` rings: provided buffer ring size for multishot `IORING_OP_RECV` stream reads (rounded down to a power of two); `0` keeps the readiness path
- **`ALIEN_ACR_URING_ACCEPT`:**
  - **Range:** `0..1`
  - **Default:** `1`
  - **Purpose:** On opted-in `DEFER_TASKRUN` rings, use multishot TCP ACCEPT after a live loopback probe; `0` keeps `accept4` and readiness waits
- **`ALIEN_ACR_URING_BATCH`:**
  - **Range:** `0..1`
  - **Default:** `0`
  - **Purpose:** On opted-in `DEFER_TASKRUN` rings, combine non-cancel submissions with the owner's `GETEVENTS` poll; `0` keeps split submit/wait
- **`ALIEN_ACR_URING_UDP_MSHOT`:**
  - **Range:** `0..1`
  - **Default:** `0`
  - **Purpose:** Opt in to multishot UDP `IORING_OP_RECVMSG` on standalone Linux `DEFER_TASKRUN` worker rings after a live probe; `0` keeps readiness and `recvfrom`/`recvmmsg`
- **`ALIEN_ACR_URING_SEND_ZC`:**
  - **Range:** `0..1`
  - **Default:** `0`
  - **Purpose:** Opt in to staging blocking TCP writes from 16 KiB through 1 MiB with `IORING_OP_SEND_ZC` on supported standalone Linux completion-I/O rings (`PBUF` enabled); `0` keeps the ordinary write path
- **`ALIEN_ACR_URING_SEND_ALL`:**
  - **Range:** `0..1`
  - **Default:** `0`
  - **Purpose:** Send every ordinary completion-path stream write through `IORING_OP_SEND`, rather than trying `sendto` first for writes over 4 KiB through 64 KiB or when the worker has no other actors to batch
- **`ALIEN_ACR_URING_SEND_POOL_CAP`:**
  - **Range:** `0..8388608`
  - **Default:** `4194304` (4 MiB)
  - **Purpose:** Byte cap of the lock-free pool of 64 KiB staging slabs used by staged `IORING_OP_SEND` writes over 4 KiB, `SEND_ZC` attempts, and large completion-path reads on shallow stacks (`0` maps and unmaps a slab per write); cached slabs are unmapped on ring teardown and `--lib` shutdown
- **`ALIEN_ACR_TEST_URING_GEN`:**
  - **Range:** `0..2150483646`
  - **Default:** `0`
  - **Purpose:** Test-only: seed the `io_uring` token generation counter near its 31-bit wrap boundary
- **`ALIEN_ACR_TEST_URING_FAIL_AFTER`:**
  - **Range:** `0..N`
  - **Default:** `0`
  - **Purpose:** Test-only: force mid-flight `io_uring` -> `epoll` waiter migration after `N` polls
- **`ALIEN_ACR_RT_QOS`:**
  - **Range:** `0..1`
  - **Default:** `0`
  - **Purpose:** Opt-in runtime enable for soft-real-time QoS (`lib/acr_qos.aln`, alternative to `--acr-rt-qos`)
- **`ALIEN_ACR_PIN_WORKERS`:**
  - **Range:** `0..1`
  - **Default:** `0`
  - **Purpose:** Pin QoS scheduler worker threads to distinct allowed CPUs (requires rt-qos)
- **`ALIEN_ACR_HEAP_QUOTA_KB`:**
  - **Range:** `1..1048576`
  - **Default:** unset
  - **Purpose:** Default per-actor heap quota in KiB for `qos-spawn-quoted` (requires rt-qos)
- **`ALIEN_ACR_MBOX_WATERMARK`:**
  - **Range:** `1..1048576`
  - **Default:** `1024`
  - **Purpose:** Default high watermark for bounded QoS mailboxes (requires rt-qos)

Slab actors start at `ALIEN_ACR_NURSERY_KB`, normally 16 KiB. After sustained allocation pressure, a collection can double the empty nursery; when a medium allocation (`<= 128 KiB`, such as a `strbuf` or HTTP response chunk) exceeds half the current nursery on an unsandboxed green actor (normal mode `0` or `xa-try` / `--lib` contained trap mode `3`; Tier-1 sandboxes `1` and `2` never grow external nurseries), `rt_alloc_slow` collects and jumps in one step to the smallest power-of-two size `>= 2 * sz` within the active cap and `acr_nur_grown` budget so the allocation stays young instead of bypassing into old-gen. The automatic policy grows up to 64 KiB for small-object churn. It can grow further, up to 256 KiB, when a medium/large allocation request fits the 4 MiB live-actor estimate or the grown-nursery budget (`acr_nur_grown`), when the next size times the live actor count fits a 4 MiB estimate, or when the collection promoted at least 1/16 of the nursery (data that outlives a small nursery, such as a request handler's in-flight state) and the grown nurseries actually mapped stay within a grown-nursery budget of 32 MiB, or 4 MiB per worker from 8 workers up (`acr_nur_grown`, counted exactly as nurseries grow, return to the slab size and exit). Neither figure reserves or caps process memory. An explicit `ALIEN_ACR_NURSERY_MAX` replaces this policy with a size limit. The limit also honors a smaller configured `--gc-size` and rounds down to a 16 KiB boundary. It does not change the initial slab size or limit individual allocations. A `recv` park that would detach the actor keeps a grown nursery warm while the grown nurseries fit that budget, so a keep-alive handler's next request neither collects into a fresh mapping nor faults its nursery in again; past the budget, eligible parks return a grown nursery to the slab size before detaching, so 10k to 100k idle actors still compact. Actor exit releases any external nursery still owned.

For TCP accept on Linux epoll, a blocking accept samples the listener's readiness epoch before its nonblocking `accept4`. If another acceptor consumes the edge before the waiter links, the epoch check retries rather than parking on a listen queue that may still be nonempty. This does not add a syscall to an uncontended accept.

Global slab reclamation retains up to 64 warm spilled slots at slab pool caps above 16. At caps of 16 or below it retains none; idle reclaim discards the pages while keeping the slab addresses available for reuse.

On Linux x86-64 and AArch64, `ALIEN_ACR_IO_URING=1` tries a 256-entry multishot ring per worker. Owned TCP and UDP sockets reuse their existing descriptor borrow and keep a read watch across waits; the runtime adds write interest only while a writer is blocked. Workers drain ready completions directly from the mapped ring, even with no parked actors, and batch submissions with timed waits. There are no SQPOLL kernel threads. Raw descriptor readiness and scheduler nudges still go through epoll, which the ring watches.

Where the kernel supports it, each ring is created `SINGLE_ISSUER | DEFER_TASKRUN` (set `ALIEN_ACR_IO_URING_DEFER=0` to use a cooperative ring instead), so only its owning worker submits and runs completion task work. A kernel poll keeps its socket alive until the owner cancels it. UDP and Unix close wait for that cancel, including on previous home rings, unless the owner stalls in a long native call. In that case the file reference can outlive close. Connected TCP sockets are shut down without waiting for ring cancellation.

On rings with `SINGLE_ISSUER | DEFER_TASKRUN`, connected stream reads use one multishot `IORING_OP_RECV` per socket over a provided buffer ring. The reactor stashes the entire CQ snapshot in per-socket FIFO order before waking readers, allowing a parked read to take up to 64 KiB at once. Fully consumed buffers return to the ring in order. Stream writes can batch `IORING_OP_SEND` across a scheduling round. With no SEND in flight on the handle, writes larger than 4 KiB through 64 KiB try nonblocking `sendto` first to avoid an extra staging copy; smaller writes try it when the worker has no other runnable actor. A splice relays its stashed bytes before disarming receive, and a retiring ring saves undelivered bytes on the socket handle so the next read consumes them before reading the socket.

A live loopback probe checks that multishot `IORING_OP_ACCEPT` produces a successful CQE with `F_MORE`. A qualifying listener starts unarmed: it drains its FIFO and tries nonblocking `accept4` before arming for a blocking accept. If the issuer stalls, peers can poll the listener and let parked acceptors retry without waiting for it. CQEs deliver nonblocking, close-on-exec fds to parked acceptors or to a demand-paged FIFO. At 128 queued fds, the owner cancels intake and leaves new connections in the TCP backlog. Already-posted fds still fit in the FIFO, which reserves room for every fd the handle table can represent. The listener can rearm below 64 queued fds or when a caller parks again; the owner also disarms idle listeners before sleeping. A successful or transient terminal CQE rearms for remaining waiters, while a hard error such as `EMFILE` fails at most one accept. Close cancels any live token and keeps the listener fd borrowed through its terminal CQE. Retirement preserves accepted fds on the listener and hands parked acceptors to readiness I/O with their remaining timeouts.

Logical SQ work stays queued until the owning worker polls, including during runnable-actor bursts. Newly routed owned fds can go straight to the calling worker's shard. The owner validates tokens before staging raw fds and can use the full SQ. Combined submit-and-poll calls run outside the shard lock, even with a zero timeout, and positive waits are capped at 1 ms. Deletion and rehoming cannot race unconsumed SQEs during that handoff. Harvest-generated work is submitted in the same poll, and SEND buffers stay reserved through completion or cancellation.

Opt-in multishot UDP uses an independent provided-buffer group of 256 × 68 KiB buffers per participating worker ring and at most one active multishot `RECVMSG` per socket. Harvest validates `io_uring_recvmsg_out` and fills a parked reader's batch buffers directly, without allocating Alien values under the shard lock. Excess datagrams go to a FIFO shared by `udp-recv-from` and `udp-recvmmsg`. Per participating socket, the FIFO reserves 64 × 68 KiB plus a 4 KiB record (4,460,544 bytes of virtual address space), with a separate 4 KiB `msghdr` mapping. The mappings round up to the kernel page size. Untouched pages do not consume RSS. When the FIFO empties, the runtime calls `madvise(MADV_DONTNEED)` on the touched data range to release its pages without unmapping the FIFO. On larger-page kernels it keeps the first page, which also holds the record. These figures exclude shared ring buffers and caller-supplied receive storage.

The reactor returns selected buffers immediately and wakes readers after the CQ snapshot. If that snapshot leaves the FIFO populated, the reactor cancels the shot rather than continuing to pull from the socket. The 64 slots absorb bursts beyond a parked reader's immediate receive capacity, but enough CQEs posted before or racing cancellation can still overflow them. After cancellation, the kernel queues or drops subsequent datagrams according to `SO_RCVBUF`. The next receive drains the FIFO first, then reads any kernel backlog directly with nonblocking `recvmmsg`. Only a reader that still needs data rearms the shot; a terminal CQE never rearms on its own. A zero-timeout poll never starts a shot: it consumes queued data, checks an existing shot, or reads the socket nonblocking. The multishot path rejects kernel-truncated packets but clips to a smaller caller limit as in `recvfrom`.

Timeout or kill of the last waiter cancels the request; close detaches its fd index and keeps its `msghdr` pinned until the terminal CQE. A retiring ring transfers unread datagrams to the handle before readiness resumes, even if the separate `msghdr` page must remain pinned. Closing the handle releases that spilled FIFO. A stalled issuer can hand off an unpublished request, but only the issuer can enter the kernel for an active multishot request.

For a qualifying TCP write, opt-in `SEND_ZC` stages each attempt in a separate slab, independent of the actor's stack or moving heap. A positive result advances the write by exactly that many bytes. A result with `F_MORE` leaves the old slab reserved until `F_NOTIF`; without `F_MORE` the result is terminal. The notification's copied bit is counted separately and never used as a byte count. Enable this only after measuring the actual NIC workload: Linux loopback usually copies the bytes anyway and still generates the second CQE.

Socket close and actor cancellation do not recycle a slab while the kernel may still own it. A retiring worker ring cancels sends that still owe a result, drains completions on the issuer, and keeps any unresolved slabs quarantined until process exit. This is the standalone Linux ring shutdown path; normal standalone process exit is kernel teardown, not a joinable per-worker shutdown API. Desktop Linux `--acr --lib` uses the Android pthread runtime target, which stubs out io_uring and uses epoll. Neither Phase 3 switch enables a ring in those libraries; library shutdown still joins and frees their epoll workers.

If multishot polling is unavailable, or `ALIEN_ACR_REACTORS` explicitly requests dedicated reactors, the runtime tries dedicated one-shot rings before falling back to epoll. Rings require `IORING_FEAT_NODROP`, `IORING_FEAT_EXT_ARG`, and `POLL_ADD`, plus `ASYNC_CANCEL` for multishot or `POLL_REMOVE` for one-shot. A failed running ring migrates readiness waits to epoll with their original deadlines. `acr-net-uring-probe` returns the negative setup errno or a mask: `1` means setup succeeded, `2` means the initialized runtime enabled UDP multishot, and `4` means it enabled `SEND_ZC`. Before reactor initialization only bit `1` is reported; querying the probe does not start the reactor. `acr-net-uring-shards` counts active rings. Epoll remains the default.

The [Phase 3 regression](../tests/acr/t_w11c_uring_p3_udp_sendzc.aln) checks the opt-ins and kill switches, IPv4/IPv6 UDP order and peer identity, concurrent batch readers, 32- and 64-datagram bursts to a parked reader, maximum payload, idle-socket backpressure and RSS, cancellation/rebind, and TCP wire integrity. Test-only counters `43`–`52` sum live and retired rings, tracking UDP arms, accepted datagrams, drops, active arms, buffers being harvested, staged `SEND_ZC` SQEs, notifications, copied notifications, outstanding slabs, and quarantined slabs. Retirement cells check UDP FIFO spill, missing UDP terminal CQEs, `SEND_ZC` results and notifications during drain (counters `56` and `55`), missing notifications, and retry before the kernel acquires an SQE. With one and four workers, a stalled-peer cell retires the ring before the native peer drains the TCP window. A retirement-cancelled `SEND_ZC` result that confirms no bytes were sent lets readiness finish the suffix; an unobserved result is not replayed.

## 5. Verification results and head-to-head benchmarks

### Test gates (`make test-acr`, `make test-acr-a64`)

- **x86-64 ([strict runner](../tests/acr/run-acr-tests.aln))**: **656 configured top-level checks**: 584 fixture cells (146 fixtures × `-O1`/`-O2` × `W=1`/`W=4`), 42 extra reactor and old-gen pool cells, and 30 other checks, including both QoS modes, stock parity, rejection, and scale.
- **AArch64 ([QEMU runner](../tests/acr/run-acr-a64-tests.aln))**: **169 configured top-level checks**, including 14 Phase 3 cells and four grouped hook-rejection checks. This is a separate matrix, not a repeat of the x86-64 matrix.
- **Wave 3 bug hunt ([`t_hunt_acr_w3`](../tests/acr/t_hunt_acr_w3.aln), both runners)**: regressions for `lib/acr_reload.aln` composing with escaping effectful closures (its version registration now threads the spec's `!e` instead of declaring `!dyn`, so registering a pure behavior needs only `!io !actors !try`) and a bounded `grpc-format-timeout`, plus XAO/codec fuzzing, QoS and transfer edge cases, and slab TC churn under `--gc-size 65536`, `ALIEN_ACR_TC_CACHE=2`, `ALIEN_ACR_SIM_SEED` and `ALIEN_ACR_SIM_TC_OOM=1`. The TC ownership, no-lost-wakeup and linear-send models are machine-checked in [`bench/verify/acr/SlabDetachment.lean`](../bench/verify/acr/SlabDetachment.lean).
- **Lean 4 formal verification (`make verify-acr`, also run by `make verify`)**: **17** proof files under [`bench/verify/acr/`](../bench/verify/acr/) prove **1,662 public (1,820 total) zero-sorry theorems** (`A64PreemptSafe.lean`, `AcrProtocols.lean`, `AdaptiveNurseryEpollH3Safety.lean`, `CrdtSec.lean`, `DirectHandoff.lean`, `DirtyIoOffloadSafety.lean`, `GcSemiSpaceSafety.lean`, `PreemptSafe.lean`, `QuicH2Safety.lean`, `RaftSafety.lean`, `RaftWalMembershipSafety.lean`, `SessionSafety.lean`, `SlabDetachment.lean`, `TemplateDeltaLaneSafety.lean`, `TreeShakePoolSafety.lean`, `UringPbufSafety.lean`, `UringSendZcSafety.lean`; `TemplateDeltaLaneSafety.lean` models the template-delta codec, `38157f8bb` hint non-ratchet, Dekker no-lost-wakeup, and bounded `ALIEN_ACR_MAX_MBOX` accounting `<= mcap + peakPending` across the split `pushCheck`/`pushCas` window, with exact `<= mcap` when no pusher stalls across locked delivery and accounting for `act+224` private batch words; `TreeShakePoolSafety.lean` models Wave 13B compile-time subsystem pruning bisimulation across all 14 `acr-no-reactor` and 4 `acr-no-node` sites with end-to-end `xa-acr-feature-reach` composition and open-world descriptor safety, plus Wave 13E browser network partitioning, inhabited `FixedHash` localized finite-preimage collision-extraction (`CollisionIn` over `tlsScopeHashInputs` and `dialHashInputs`, with pigeonhole guard `every_fixedHash_collides` and machine-checked non-vacuity on `concreteHash32`), ticket-strip isolation, fail-closed input validation, and interleaved `had-lease` / `tls-connect-safe` coordinator lease conservation; `AdaptiveNurseryEpollH3Safety.lean` models Wave 13D adaptive slab-actor nursery growth, `TC+122904` park-evacuation suppression and compact-detach eligibility, zero double-`munmap` and OOM catch unwind, Wave 13D Linux `epoll` (`EPOLLET`) shared-listener readiness-epoch per-step and global reachable-state zero-lost-wakeup and sticky bit-31 non-spin termination, and Wave 13H HTTP/3 streaming cap with proved scanner-validator coherence and unconditional fail-closed precedence (`261`/`264`/`262` over stream-only `268`), GREASE raw-cap bounding, RFC 9000 completed-FIN abort, and inductive `rx-reset = -2` zero-`MAX_STREAM_DATA` drain).

These are configured cases, not pass totals. Grouped checks count once; host-dependent skips are reported separately. The separate compile-performance gate is not in these counts. See the [ACR Lean verification README](../bench/verify/acr/README.md) for the current ACR Lean proof files and audited theorem counts.

### Linux completion I/O bakeoff (`W=4`)

[The loopback harness](../bench/acr/uring_bakeoff.aln) checks responses from the server and load-generator actors in one `--acr -O2` binary. All five configurations use the same runtime build. Phase 1 sets `ACCEPT=0 BATCH=0`; Accept-only sets `1/0`, Batch-only `0/1`, and Phase 2 `1/1`. With `ALIEN_ACR_IO_URING=0`, neither switch applies.

On Linux 6.16.1 (x86-64 AMD EPYC Genoa), every run used the same `taskset` mask of five distinct physical cores on one NUMA node, with four ACR workers. Each of 11 untraced rounds ran all five configurations for each workload, rotating their order by one position each round. Warmup was excluded. The throughput table shows median requests/s and sample coefficient of variation (standard deviation divided by mean). The paired table divides throughput within each round, then takes the median of those ratios; wins count ratios strictly above 1.000 before rounding.

All 220 measured runs lasted at least 1.254 s. Each throughput cell below is **median req/s (CoV)**.

- **`http`:**
  - **Clients × requests (warmups/client):** 64 × 10,000 (80)
  - **Shortest run (s):** 1.254
  - **epoll:** 439,144 (5.3%)
  - **Phase 1:** 459,485 (6.6%)
  - **Accept-only:** 463,419 (7.1%)
  - **Batch-only:** 477,804 (8.0%)
  - **Phase 2:** 481,647 (5.9%)
- **`http-fresh`:**
  - **Clients × requests (warmups/client):** 32 × 2,400 (24)
  - **Shortest run (s):** 1.885
  - **epoll:** 33,591 (20.1%)
  - **Phase 1:** 27,646 (11.6%)
  - **Accept-only:** 29,340 (8.2%)
  - **Batch-only:** 29,588 (14.0%)
  - **Phase 2:** 28,399 (9.2%)
- **`echo256`:**
  - **Clients × requests (warmups/client):** 16 × 500 (5)
  - **Shortest run (s):** 1.793
  - **epoll:** 3,855 (12.2%)
  - **Phase 1:** 3,199 (20.9%)
  - **Accept-only:** 3,059 (14.7%)
  - **Batch-only:** 3,141 (8.6%)
  - **Phase 2:** 2,859 (11.3%)
- **`echo1024`:**
  - **Clients × requests (warmups/client):** 8 × 320 (4)
  - **Shortest run (s):** 2.416
  - **epoll:** 829 (14.7%)
  - **Phase 1:** 720 (8.9%)
  - **Accept-only:** 739 (13.6%)
  - **Batch-only:** 814 (17.3%)
  - **Phase 2:** 691 (11.2%)

Each paired cell is **median ratio (wins out of 11)**; higher favors the numerator.

- **`http`:**
  - **Accept-only / Phase 1:** 1.010× (6/11)
  - **Batch-only / Phase 1:** 1.018× (7/11)
  - **Phase 2 / Accept-only:** 1.005× (7/11)
  - **Phase 2 / Phase 1:** 1.006× (6/11)
  - **Phase 2 / epoll:** 1.087× (10/11)
- **`http-fresh`:**
  - **Accept-only / Phase 1:** 1.040× (8/11)
  - **Batch-only / Phase 1:** 1.059× (7/11)
  - **Phase 2 / Accept-only:** 1.015× (6/11)
  - **Phase 2 / Phase 1:** 1.016× (6/11)
  - **Phase 2 / epoll:** 0.821× (2/11)
- **`echo256`:**
  - **Accept-only / Phase 1:** 0.973× (4/11)
  - **Batch-only / Phase 1:** 0.982× (4/11)
  - **Phase 2 / Accept-only:** 0.970× (3/11)
  - **Phase 2 / Phase 1:** 0.948× (4/11)
  - **Phase 2 / epoll:** 0.778× (0/11)
- **`echo1024`:**
  - **Accept-only / Phase 1:** 1.028× (6/11)
  - **Batch-only / Phase 1:** 1.057× (6/11)
  - **Phase 2 / Accept-only:** 1.035× (7/11)
  - **Phase 2 / Phase 1:** 0.990× (5/11)
  - **Phase 2 / epoll:** 0.859× (2/11)

Phase 2 beat epoll in 10 of 11 keep-alive HTTP rounds. Epoll led on fresh HTTP and both echo workloads. Phase 2 did not consistently beat Phase 1: its paired gains on the HTTP workloads were small, and it trailed on both echo workloads. Batch-only showed small median gains in three workloads, but with only 6 or 7 wins out of 11; with multishot ACCEPT enabled, batching also regressed `echo256`. These measurements do not justify enabling BATCH by default. Epoll remains the overall default, and batching is opt-in on eligible rings.

A separate `strace -f -c` sample of `echo256 16 64 0` counted 4,508 `sendto` and 161 `recvfrom` calls on Phase 2, versus 5,121 and 10,379 on epoll. These are syscalls, not SEND/RECV SQEs, and this traced sample is not part of the throughput table.

To reproduce a cell, choose a private `SCRATCH` directory, set `CPUS` to five CPUs on separate cores, and substitute the arguments and switch settings from the tables. Run all configurations once per workload per round, rotating the order rather than grouping repeated runs of a configuration.

```sh
build/alien --acr -O2 --lib-dir lib --file bench/acr/uring_bakeoff.aln --bin "$SCRATCH/uring-bakeoff"
ALIEN_ACR_WORKERS=4 ALIEN_ACR_IO_URING=1 ALIEN_ACR_URING_ACCEPT=1 ALIEN_ACR_URING_BATCH=1 \
  timeout -k 5 90 taskset -c "$CPUS" "$SCRATCH/uring-bakeoff" -- http 64 10000 80
```

### Phase 3 paired loopback bakeoff (`W=4`)

The 264-run bakeoff compared the Phase 2 runtime at `5d175624c` and Phase 3 using the same harness. Each of 11 rounds rotated all six configurations per workload. All io_uring arms used `ALIEN_ACR_IO_URING=1`, `ALIEN_ACR_URING_ACCEPT=1`, and `ALIEN_ACR_URING_BATCH=1` to match the Phase 2 comparison; epoll used `ALIEN_ACR_IO_URING=0`. “Default” refers to the two Phase 3 switches being unset, not to the overall backend or BATCH default. Warmups are excluded. Four workers and the calling thread shared an affinity mask of five separate cores on one NUMA node. Rates are medians (sample CoV): requests/s for HTTP and TCP, and 16-datagram bursts/s for UDP.

- **`http`:**
  - **Clients × requests (warmups/client):** 64 × 10,000 (80)
  - **Phase 2 io_uring:** 406,487 (4.9%)
  - **Phase 3 epoll:** 385,951 (4.7%)
  - **Phase 3 io_uring default:** 406,560 (7.8%)
  - **+ SEND_ZC:** 394,332 (9.1%)
  - **+ UDP multishot:** 424,190 (5.8%)
  - **+ both:** 407,103 (5.8%)
- **`echo64`:**
  - **Clients × requests (warmups/client):** 16 × 800 (5)
  - **Phase 2 io_uring:** 15,954 (4.3%)
  - **Phase 3 epoll:** 18,365 (5.9%)
  - **Phase 3 io_uring default:** 15,814 (4.6%)
  - **+ SEND_ZC:** 13,261 (4.7%)
  - **+ UDP multishot:** 15,711 (3.7%)
  - **+ both:** 13,431 (2.9%)
- **`echo256`:**
  - **Clients × requests (warmups/client):** 16 × 240 (5)
  - **Phase 2 io_uring:** 3,672 (4.1%)
  - **Phase 3 epoll:** 4,264 (3.7%)
  - **Phase 3 io_uring default:** 3,731 (4.3%)
  - **+ SEND_ZC:** 3,499 (1.9%)
  - **+ UDP multishot:** 3,761 (3.2%)
  - **+ both:** 3,467 (4.0%)
- **`udp_mshot`:**
  - **Clients × requests (warmups/client):** 16 × 1,000 (5)
  - **Phase 2 io_uring:** 17,669 (10.8%)
  - **Phase 3 epoll:** 17,510 (13.6%)
  - **Phase 3 io_uring default:** 17,853 (2.7%)
  - **+ SEND_ZC:** 17,928 (14.4%)
  - **+ UDP multishot:** 15,017 (5.1%)
  - **+ both:** 15,055 (15.3%)

- **`http`:**
  - **Default / Phase 2:** 0.992× (5/11)
  - **Default / epoll:** 1.055× (8/11)
  - **SEND_ZC / default:** 1.012× (8/11)
  - **UDP multishot / default:** 0.992× (5/11)
  - **Both / default:** 0.989× (5/11)
- **`echo64`:**
  - **Default / Phase 2:** 0.982× (4/11)
  - **Default / epoll:** 0.861× (0/11)
  - **SEND_ZC / default:** 0.852× (0/11)
  - **UDP multishot / default:** 1.003× (6/11)
  - **Both / default:** 0.858× (0/11)
- **`echo256`:**
  - **Default / Phase 2:** 1.003× (6/11)
  - **Default / epoll:** 0.871× (0/11)
  - **SEND_ZC / default:** 0.945× (2/11)
  - **UDP multishot / default:** 1.019× (8/11)
  - **Both / default:** 0.956× (1/11)
- **`udp_mshot`:**
  - **Default / Phase 2:** 0.993× (4/11)
  - **Default / epoll:** 0.979× (5/11)
  - **SEND_ZC / default:** 1.043× (8/11)
  - **UDP multishot / default:** 0.845× (0/11)
  - **Both / default:** 0.845× (4/11)

The second table gives median within-round ratios and counts of rounds won. With both opt-ins off, the ordinary TCP CQE path bypasses Phase 3 per-operation bookkeeping. Its HTTP median was essentially even with Phase 2 and beat epoll in eight of 11 rounds. It fell short of 410k requests/s in this run, although the same runtime changes on the preceding compiler base (`9247f4b86`) measured 418,047 requests/s with the same protocol. Both echo sizes recovered to near Phase 2 rates with `SEND_ZC` off; epoll remained faster. With `SEND_ZC` on, loopback can copy anyway while charging for both the send result and the notification and retaining the staging slab. In a separate `-O2` four-worker regression run, 119 of 131 notifications were marked copied. Use `ALIEN_ACR_URING_SEND_ZC=1` only after measuring a real NIC workload; this benchmark does not establish a zero-copy gain.

An HTTP-only repeat after rebasing onto `6d4cc2223` used 11 rounds of the same workload and three arms. The medians were 397,689 req/s for Phase 2, 393,754 for epoll, and 410,833 for default Phase 3. Default Phase 3 beat each comparator in seven of 11 rounds, with median paired gains of 1.8% over Phase 2 and 4.6% over epoll. The two runs straddle 410k, so this is not a guaranteed throughput floor.

A separate `strace -f -c` sample of `udp_mshot 16 160 5` counted 11,425 `recvmmsg` and 1,755 `io_uring_enter` calls with multishot off, versus zero `recvmmsg` and 2,403 enters with multishot on. Multishot does not enter the ring once per datagram: an already-posted CQ snapshot can fill a parked batch directly, without another FIFO copy or ring submission. It still pays for individual CQEs, buffer recycling, and task-work progress. On this loopback workload multishot was 15.5% slower by paired median with no wins, so `ALIEN_ACR_URING_UDP_MSHOT=1` remains opt-in. The default UDP path was within 1% of Phase 2 by paired median. These runs do not measure queued traffic on a real NIC, QUIC, or TLS.

### Six-language concurrency and HTTP/1.1 benchmark

The [six-language concurrency results](../bench/acr/conc_bench/results.json) on `866d478d6` (192 logical CPUs, `W=4`, five rounds) record checksum parity across all six workloads. See the [full concurrency table](concurrency-guide.md#8-measured-benchmark-results) for the language-by-language results.

- **Actor workloads:** Alien leads the primary metrics at matched counts: ping-pong (**71.20 ns/hop**), ring (**128.38 ns/hop**; peak RSS **13,824 KiB**, higher than Go and C), 50,000-actor fan-out (**82.24 ms**, **0.92 KiB/actor**), and churn (**0.46 µs/actor**).
- **HTTP/1.1 throughput:** On repeated-request `http_ka`, Alien records **612,449.9 req/s** (within **0.32% between medians** of C `epoll` **614,418.2 req/s**, `0.997x`, and ahead of Rust **586,334.9**, Erlang **221,798.6**, Go **202,011.6**, and Node.js **130,608.7 req/s**). On unique-request-ID `http_ka_varied`, Alien records **576,795.8 req/s** (near-tie with Rust **581,327.2**, `0.992x`, ahead of Erlang **218,536.2**, Go **202,861.1**, and Node.js **115,693.1 req/s**; **0.90x** C `epoll` **642,460.5 req/s**).

### Protocol and actor scale benchmark

The [protocol scorecard](../bench/acr/proto_bench/README.md) has **155 checksum-verified samples** across ten default workloads and 31 implemented cells, with zero failures or skips. Alien used the default epoll backend.

- **HTTPS:** Alien measured **240,470.71 req/s** on keep-alive (+2.26% compared with the previous scorecard) with peak server RSS of **14,628 KiB** (-41.71%, below Go's **15,924 KiB**), and **3,741.52 req/s** on fresh TLS 1.3 handshakes (-0.40%).
- **TLS 1.3 resumption:** `https-psk` measured **5,353.94 req/s** for Alien, **4,293.03** for Go, and **1,056.03** for Node.js. The native clients restrict key exchange to X25519. Every sample reports **256** resumed connections, checksum **32896**, and suite **4865** (`TLS_AES_128_GCM_SHA256`). Rates include the native client overhead.
- **gRPC:** Alien measured **138,348.28 calls/s** over TLS and **162,741.44 calls/s** over h2c, with peak server RSS down **21.39%** and **12.58%**. TLS p99 was **737.11 µs** for Alien vs **2,244.21 µs** for Go.
- **Raft:** Alien reached **95,010.15 commits/s**, Go **81,217.00**, and Erlang **69,605.12** in the in-process benchmark.
- **Scale:** Alien used **0.83**, **0.73**, and **0.65 KiB/actor** in peak memory at 100k, 250k, and 500k.
- **QUIC:** SentTree construction plus ACK ran **2.0x-4.2x** faster at all four depths. The Alien-only HTTP/3 loopback showcase measured **13,153.26 GETs/s** and **5,133.91 8 KiB echoes/s**; these rates track host conditions, and a same-window control run of the previous toolchain measured **12,581.06** and **4,002.07**.

The shared client for the other TLS workloads offers hybrid `X25519MLKEM768` and `X25519` key shares, but the report does not record the negotiated group. HTTPS probes and the first gRPC/TLS connection recorded ChaCha20-Poly1305 for Alien and Go and AES-256-GCM for Node.js. These are stack-default results, not a cipher-matched comparison or an isolation of the cost of hybrid key exchange.

### Head-to-head ACR vs. Stock OS-Thread Benchmark (`make bench-acr`, Linux x86-64, `-O2`)

These single-run Linux x86-64 measurements were recorded on Linux x86-64 (AMD EPYC Genoa) at `199b4b14`; they are not pass thresholds. The `make bench-acr` wall column includes process overhead, while its primary metrics are timed inside the workloads. The separate [HTTP benchmark](../bench/acr/acr_http_bench.aln) uses a different load from the six-language benchmark and has no stock baseline. For encrypted protocols, Raft, and up to 500,000 live actors, see the [Protocol & Scale Showcase](../bench/acr/proto_bench/README.md).

- **`pingpong 50000`:**
  - **Metric:** ns/hop (wall ms)
  - **Stock OS threads:** 6,666 (669)
  - **ACR configuration and result:** `W=1`: **71** (10); `W=4`: **70** (10)
- **`pingpong 50000`:**
  - **Metric:** ns/hop (wall ms)
  - **Stock OS threads:** 6,666 (669)
  - **ACR configuration and result:** `W=1`, `FSGSBASE=0`: 216 (25); `FSGSBASE=1`: 71 (10)
- **`churn 5000`:**
  - **Metric:** us/actor (wall ms)
  - **Stock OS threads:** 84.76 (427)
  - **ACR configuration and result:** `W=1`, `POOL_CAP=0`: **4.63** (27); `POOL_CAP=16`: **3.70** (22)
- **`fanout 200`:**
  - **Metric:** elapsed ms (wall ms)
  - **Stock OS threads:** 6 (12)
  - **ACR configuration and result:** `W=4`: **1** (4)
- **`fanout 1000`:**
  - **Metric:** elapsed ms (wall ms)
  - **Stock OS threads:** 76 (82)
  - **ACR configuration and result:** `W=4`: **3** (7)
- **`fanout 10000`:**
  - **Metric:** elapsed ms (wall ms)
  - **Stock OS threads:** not run
  - **ACR configuration and result:** `W=4`: **17** (22)
- **`fanout 100000`:**
  - **Metric:** elapsed ms (wall ms)
  - **Stock OS threads:** not run
  - **ACR configuration and result:** `W=4`: **167** (179)
- **`hog 200`:**
  - **Metric:** p50 / p99 / max us
  - **Stock OS threads:** 13 / 22 / 49
  - **ACR configuration and result:** `W=1`: **6 / 12 / 25**; `W=4`: **1 / 17 / 27**
- **HTTP/1.1 keep-alive (64 x 100):**
  - **Metric:** req/s (p50 / p99 us; elapsed ms)
  - **Stock OS threads:** not run
  - **ACR configuration and result:** `W=4`: **301,151** (149 / 695; 21)
- **HTTP/1.1 fresh connection (32 x 50):**
  - **Metric:** req/s (p50 / p99 us; elapsed ms)
  - **Stock OS threads:** not run
  - **ACR configuration and result:** `W=4`: **23,310** (1,288 / 2,507; 68)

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

See [Section 4](#4-cli-flags-and-runtime-configuration-knobs) for `--acr` CLI flags, fail-closed combinations, and `ALIEN_ACR_*` runtime environment variables.
