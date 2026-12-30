# ACR: Alien Concurrent Runtime

[Docs Index](README.md) | [Concurrency Guide](concurrency-guide.md) | [Language Guide](language-guide.md) | [CLI & Tooling](cli-and-tooling.md) | [Compiler Internals](internals.md)

**ACR (Alien Concurrent Runtime)** is Alien's opt-in M:N preemptive green-actor runtime (`build/alien --acr` or `--runtime=acr`) for Linux (`x86-64-linux`, `aarch64-linux`), Android (`aarch64`/`x86-64` via `epoll`), Apple Silicon (`darwin`/`ios`/`ios-sim` via `kqueue`), and Windows x64 (`x86-64-pc-windows-msvc` COFF via Windows Fibers, Winsock2 `WSAEventSelect` + thread-pool wait, and `WaitOnAddress`; see [Multi-Target Guide](multi-target.md)).

Its preemptive reduction scheduling, isolated per-actor heaps, and link/supervisor fault handling are inspired by BEAM while staying 100% native to Alien's compiler, AIR IR, and static zero-libc ELF64 toolchain. See the **[Concurrency Guide](concurrency-guide.md)** for tutorials and model-selection guidance.

## 1. Zero Stock Cost & Repository Layout

Stock Alien keeps its default OS-thread actor runtime completely unchanged. Default builds (`build/alien` without `--acr`) never invoke ACR codegen or runtime lowering and pay **zero runtime overhead**.

- **Compiler & runtime modules ([`src/`](../src/), 20 of 280 `COMPILER_MODULES`):**
  - Core & switching: [`src/acr/xa_acr_driver.aln`](../src/acr/xa_acr_driver.aln), [`src/acr/xa_acr_x64_switch.aln`](../src/acr/xa_acr_x64_switch.aln), [`src/acr/xa_acr_a64_switch.aln`](../src/acr/xa_acr_a64_switch.aln), [`src/acr/xa_acr_links.aln`](../src/acr/xa_acr_links.aln), [`src/acr/xa_acr_pass.aln`](../src/acr/xa_acr_pass.aln), [`src/acr/xa_acr_compile.aln`](../src/acr/xa_acr_compile.aln), [`src/acr/xa_acr_compile_a64.aln`](../src/acr/xa_acr_compile_a64.aln).
  - Runtime & parallelism: [`src/acr/xa_acr_runtime.aln`](../src/acr/xa_acr_runtime.aln), [`src/acr/xa_acr_runtime_core.aln`](../src/acr/xa_acr_runtime_core.aln), `src/acr/xa_acr_runtime_sched.aln`, `src/acr/xa_acr_dirty_io.aln`, `src/acr/xa_acr_dirty_io_pool.aln`, [`src/acr/xa_acr_par.aln`](../src/acr/xa_acr_par.aln).
  - Reactor & `io_uring`: `src/acr/xa_acr_reactor.aln`, `src/acr/xa_acr_reactor_uring.aln`, `src/acr/xa_acr_reactor_core.aln`, `src/acr/xa_acr_reactor_net.aln`, `src/acr/xa_acr_reactor_node.aln`, `src/acr/xa_acr_reactor_tcp.aln`, [`src/acr/xa_acr_uring_pbuf.aln`](../src/acr/xa_acr_uring_pbuf.aln).
- **Standard libraries ([`lib/`](../lib/), 61 `acr_*` modules):**
  - **Supervision, OTP, ETS, hot reload, QoS, linear moves, refs & chaos (12):**
    - `acr_supervisor`: `link`, `unlink`, `spawn-link`, `trap-exit`, `exit-actor`, `start-supervisor`, `start-supervisor-opts` (`one-for-one`, `one-for-all`, `rest-for-one`, sliding restart windows).
    - `acr_otp` (GenServer/GenStatem), `acr_ets` (+ `acr_ets_core`, `acr_ets_i64`, `acr_ets_wheel` concurrent ETS-style dual-arena tables and O(1) TTL wheel), `acr_reload` (hot code reloading), `acr_qos` and `acr_qos_affinity` (soft-real-time QoS quotas, watermarks, CPU pinning), `acr_linear` (zero-copy linear packed-vector move helpers), [`lib/acr_mods/acr_ref.aln`](../lib/acr_mods/acr_ref.aln) (`(acr-make-ref)` process-local references), and `acr_chaos` (deterministic fault injection).
  - **Networking, HTTP/1.1, WebSockets & TLS 1.3 (18):**
    - [`lib/acr_mods/acr_net.aln`](../lib/acr_mods/acr_net.aln): TCP/UDP over IPv4/IPv6, DNS A/AAAA, `sendfile`/`splice`, UDP GSO/GRO.
    - [`lib/acr_web_mods/acr_http.aln`](../lib/acr_web_mods/acr_http.aln) (+ `acr_http_client`, `acr_http_parse`, `acr_http_pool`, `acr_http_tls_buf`): HTTP/1.1 client/server, HTTP/HTTPS routing, keep-alive, chunked output, SSE, RFC 9112 Section 9.6 linger-on-close, and `:tls-owner` enforcement.
      - Includes DNS-rebind-safe pinned dialing (`http-pool-request-pinned` dials an IPv4 `dial-ip` while sending real authority as `Host`/`:authority`/SNI, requires TLS pin or CA trust, and keys connections by `partition-key`, authority, and TLS scope).
    - [`lib/acr_web_mods/acr_ws.aln`](../lib/acr_web_mods/acr_ws.aln) (+ `acr_ws_wire`): RFC 6455 WS/WSS client/server, bounded Pong queues, 65,536-frame cap, single handshake deadline.
    - [`lib/acr_tls_mods/acr_tls.aln`](../lib/acr_tls_mods/acr_tls.aln) (+ `acr_tls_asn1`, `acr_tls_crypto`, `acr_tls_keeper`, `acr_tls_msg`, `acr_tls_poly1305`, `acr_tls_psk`, `acr_tls_pqc`, `acr_tls_sansio`, `acr_tls_sansio_core`, `acr_tls_vault`): zero-dependency RFC 8446 TLS 1.3 (`TLS_CHACHA20_POLY1305_SHA256`, AES-128-GCM, `TLS_AES_256_GCM_SHA384`, X25519 + hybrid `X25519MLKEM768`, ML-DSA-44/65/87 certs, PSK, KeyUpdate, HRR, X.509 v3 + SPKI pinning, OpenSSL 3.x interop).
  - **HTTP/2, HTTP/3, QUIC & gRPC (21):**
    - `acr_h2`, `acr_h2_conn`, `acr_h2_hpack`, `acr_huff`, `http.huff_rfc`: RFC 9113 HTTP/2 + HPACK Huffman.
    - `acr_h3` & `acr_h3_qpack`: multiplexed `H3Client`, streaming response cap (`acr-h3-request-cap` cancels over-cap streams with `STOP_SENDING` `H3_REQUEST_CANCELLED` / `RESET_STREAM` via `quic-stream-abort`), and RFC 9204 QPACK static/dynamic codec (`qpack-table-new-encoder`, `qpack-encode-section-stream`, `qpack-table-blocked-count`).
    - `acr_quic`, `acr_quic_cc`, `acr_quic_crypto`, `acr_quic_tx`, `acr_quic_pqc`, `acr_quic_sansio`, `acr_quic_sansio_core`, `acr_quic_wire`: RFC 9000/9001 QUIC + HTTP/3 with AES-128-GCM, AES-256-GCM (SHA-384), and ChaCha20-Poly1305, Ed25519 or ML-DSA-44/65/87 server identities (`quic-mldsa-server-config`, `SecretBuf` 1-RTT vaults), and RFC 9001 Section 6 Key Update (`quic-config-with-max-datagram`, `quic-debug-ku`).
      - Supports X25519 or hybrid `X25519MLKEM768` (`0x11EC`, via `kex-pq-flag`/`kex-pq-only-flag`/`kex-classic-flag`), UDP GSO/GRO coalescing, O(1) chunked stream send queue, and O(log n) AVL `SentTree` ACK retirement.
    - [`lib/acr_web_mods/acr_grpc.aln`](../lib/acr_web_mods/acr_grpc.aln) (+ `acr_grpc_codec`, `acr_grpc_health`, `acr_grpc_stream`, `acr_grpc_tls`, `acr_proto`): unary, server-streaming, and bidirectional gRPC with interceptors, health checking, h2c or TLS 1.3/ALPN `h2`/mTLS, per-RPC supervised handler actors, deadlines, flow control, and `GsDispatchOf` zero-closure dispatch.
  - **Distributed clustering, consensus, CRDTs, sessions, wire drivers & observability (11):**
    - [`lib/acr_mods/acr_cluster.aln`](../lib/acr_mods/acr_cluster.aln) (Distributed ACR v2, remote `monitor`/`demonitor`, cluster registry, TLS 1.3 node bridge).
    - `acr_raft` + `acr_raft_store` + `acr_raft_wire` (Raft consensus KV with durable WAL and dynamic membership), `acr_swim` (SWIM gossip), `acr_crdt` (state/delta CRDTs), `acr_session` (typed session protocols), `acr_pg` and `acr_redis` (PostgreSQL and Redis wire drivers), and `acr_observer` + `acr_observer_http` (live introspection and HTTP dashboard).
      - A persistent Raft node (`raft-start-persistent`) locks its directory with the file `LOCK` while it is open. A second
        process or cluster on the same directory is refused. So is a file system without `flock`, since nothing else keeps
        two writers apart. Versions before this don't look at the lock. Never delete `LOCK` while a node runs.
      - A start cuts off an append that never finished, and says how many bytes that was. It refuses other damage in `wal.bin`,
        says so on standard error and changes no file, since acknowledged entries can be behind it. The other nodes go on.
        Don't start with an empty directory: that node would have forgotten its vote. **To bring one refused node back** while
        the others have a leader:
        1. Read a key that you know is there with `raft-kv-get`. When its value comes, ask `raft-leader`, and stop the cluster.
        2. Move the directory of the refused node away, `node-2` for example, and keep it.
        3. Copy the whole directory of the leader to its place, `node-0` to `node-2` for example. Start the cluster.
      - A node can also refuse to start after a power cut, although nothing is lost: when an append broke off that had a whole
        `wal.bin`, or a part of one, as a value, for example in a cluster that stores backups of such logs. The start can't tell
        these records from its own. Bring the node back in the same way.
      - **Known problem: damage at the very end of `wal.bin`.** When it looks just like an append that never finished, the last
        append is cut off although it was acknowledged: zeros from its checksum to the end of the file, or a file that
        has lost its end. The start says how many bytes it cuts off. After a normal stop there should be none, so take the
        message seriously then: the other nodes still have that write, as long as they have no damage too. The same goes for
        damage to the length and the checksum of one record with nothing but one truncation behind it, which a node writes when
        a new leader replaces its last entries: the start cuts both off. Then entries that were replaced can come back on this
        node, until the leader replaces them again. With more damage than that, a start can cut back to the first damaged record.
      - When a node can't say any more what is in its `wal.bin`, after a disk error for example, it says so, writes nothing more
        and doesn't lead: another server takes over. A cluster of one server can still be read. Stop the cluster and start it
        again when the disk is well.
      - The files of a new node follow the umask (`0644` without one). When a node writes a file new, as at a snapshot,
        it keeps the rights of the old one, so files with mode `0600` stay private. One that replaces none gets what
        `wal.bin` and `snap.bin` both allow, and `0600` when neither is there or a link is in its place. The group of a
        file can't be seen, so it never gets more rights than everybody has: `0640` becomes `0600`, and `0664` becomes
        `0644`. **If a group reads the files of a node, you have to act.** Rights such as `0640`, which a new node under
        umask `027` gets, are lost at the next rewrite. Run `chmod 644` on the files once and keep others out at the
        directory (`chgrp` it to the group, then `chmod 750`). To protect a node altogether, protect the data directory
        (`chmod 700`). **Whoever can write the data directory is trusted:** such a user can replace or delete any file
        in it, and the store does not defend itself against that. A new file that its owner can't open, because of the
        umask and a failed `fchmod`, replaces none: the snapshot is refused, and the old files stay. A `LOCK` is never
        removed. If both happen at a first start, a `LOCK` can stay that nobody can open; remove it by hand.
      - A node takes a snapshot by itself after 256 entries or 64 MiB of them. That shortens `wal.bin`, and holds up writes for
        a moment: 0.2 to 0.7 s with 60 MiB of data on a busy disk. A start reads a log of any length, in pieces, and says so
        when it takes more than 10 seconds.
      - **Limit: 64 MiB for all keys and values together.** Above that a node can't take a snapshot. It says so, and its log
        grows. At 240 MiB a leader takes no more writes, but the cluster can still be read and started. Then read the data and write them to
        a new cluster. One write, with its key and all its values, can have up to 64 MiB. `raft-snapshot` shortens the log
        of the leader only.
      - A log that is missing or empty although the node has had a term is refused. Its entries are lost, and a new log would
        hide that.
      - **Copies of the directories** are for rescuing data. Never put the old directory of one node back into a cluster that
        went on without it: it could vote twice, and acknowledged writes can go. If you have to go back, stop all nodes and
        use copies of all of them that were made together. Everything written since then is lost.
      - A Raft leader that removed itself stands for election until it knows that the removal is committed. It then takes a
        snapshot and stays quiet, also after a restart. If it dies before that snapshot is written, it stands again after
        the restart, even when the next leader has committed the removal since. The other servers ignore it while their
        leader is alive, but its own term keeps rising. Adding it back may then cost one election, and the first
        `raft-add-voter` may return nil although the change went through.
      - `raft-write-outcome` answers `done`, `refused` or `unknown`. A write is `unknown` when it got no answer in time, when the
        leader lost its office while the write waited, or when a store failed: it may be committed, now or later. Read before
        you write it again. `refused` means that it changes nothing, also later. A command that isn't `put`, `del`, `cas`,
        `cfg-add` or `cfg-rem` with three strings is seen by no server: it is refused, or the call ends in a type error. A `cfg-add` starts the new server
        first, so that one can be there, without being a voter, also when the answer is `refused`. The functions that return a
        bool give `t` only for `done`, so their nil can mean `unknown` as well.
- **Tests & benchmarks:**
  - [`tests/acr/`](../tests/acr/) (`make test-acr`, `make test-acr-a64`, `tests/acr/run-acr-tests.aln`, `tests/acr/run-acr-a64-tests.aln`): the runners, shared helpers and [fixture registry](../tests/acr/acr_fixture_registry.aln), with fixtures grouped by subject.
    - Runtime: basics, rejected programs and a few fixtures that other gates name by path stay in `tests/acr/`; the rest is in `codegen/`, `dirty_io/`, `ets/`, `io_uring/`, `lifecycle/`, `memory/`, `observer/`, `scheduler/` and `timers_mailboxes/`. `win64/` holds the Windows live suite, which only [`windows-acr.yml`](../.github/workflows/windows-acr.yml) builds and runs.
    - Protocols: [`tests/acr/net/`](../tests/acr/net/) holds sockets, UDP/DNS and wire drivers, with `http/`, `http2/` (and gRPC), `tls/`, `quic/` (and HTTP/3), `websocket/` and `distribution/` (clusters and Raft) below it.
    - Compile a fixture from a subfolder with `--lib-dir lib --lib-dir tests/acr` so it can import the shared `acr_*_helpers` modules. A new folder must be added to `fixture-dirs` in the registry; `check-test-hygiene.aln` and the runners reject unlisted folders and unregistered files.
  - [`bench/acr/`](../bench/acr/): `make bench-acr` ([harness](../bench/acr/run_acr_bench.aln) vs [workloads](../bench/acr/acr_vs_stock.aln)), [6-language concurrency suite](../bench/acr/conc_bench/README.md), and [protocol and scale suite](../bench/acr/proto_bench/README.md) (HTTPS/PSK, gRPC, Raft, 500k live actors, HTTP/3 showcase).
- **Actor-free fast-path delegation:** Standalone x86-64 `--file` builds delegate to stock compilation when [`xac-acr-source-actor-free-p`](../tools/alien_cli/xa_cli_compile_b.aln#L13) finds no actor, import, parallelism, socket, or blocking-I/O markers. AArch64, `--acr-coop`, `--acr-workers`, and `--no-actor-fastpath` bypass delegation.
- **Verification of runtime routines:** ACR Alien-S v2 runtime routines lower via `xa-air-rt-lower-routines`, pass `xa-air-verify-mod-opts` (`privileged`), and link against tree-shaken stock routines without overriding stock templates.

For TLS servers using `acr-tls-accept-fd-opts`, a nonnegative `timeout-ms` shares one deadline across handshake reads and server flight writes (negative `timeout-ms` uses a 10-second per-flight timeout). After a HelloRetryRequest, the server sends ServerHello (plus compatibility CCS if needed) followed by the sealed encrypted handshake flight in a second write.

## 2. Architecture and Runtime Design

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
- **`122976`:**
  - **Field:** `acr_wait_hint`
  - **Purpose:** The blocking wait an actor is entering, read by `rt_acr_otp_force_exit`: `(1 << 62) | (fd + 1)` for a reactor wait (`fd + 1 = 0` when the fd is outside the index), `(1 << 62) | (1 << 60)` for a shutdown-signal wait (which has no fd), `1 << 61` for a future wait, and `0` otherwise (cleared on every exit from a wait, parked or not). The waiter publishes the hint, passes a full barrier, and then checks its kill flag; the killer sets the flag, passes a full barrier, and then reads the hint, so one of the two always sees the other (reused as the pooled remset link when detached)
- **`73992`, `74000`, `74008`** (Linux, Android and Apple; only in programs that use `unwind-protect` or `defer`, and in the shared runtime of `--xao-cache` and `alien-link`):
  - **Fields:** running cleanups, forced-cleanup allowance, forced-cleanup deadline
  - **Purpose:** How many `unwind-protect` cleanups run on this stack, `1` plus the polls that a killed actor has left for all its cleanups (`0` before the first of them), and the monotonic time at which they end. Both limits are set once per exit and cleared when the actor ends. Stock Windows threads use `74000` to `74023` for [their startup](air.md#appendix-b-thread-context-slots), never in the same program

### Context switching (x86-64 FSGSBASE and AArch64 `x28`)

- **Linux x86-64 (`src/acr/xa_acr_x64_switch.aln`):**
  - `rt_acr_ctx_switch(out_sp_ptr, in_sp, in_tc)` validates preconditions, saves SysV callee-saved GPRs (`rbx`, `rbp`, `r12`..`r15`), stores outgoing SP, switches `GS` to `in_tc`, switches `rsp`, and restores incoming callee-saves.
  - Scheduler init probes `/proc/self/auxv` for `HWCAP2_FSGSBASE` (overrideable via `ALIEN_ACR_FSGSBASE=0|1`), switching via a single `wrgsbase rdx` (`F3 48 0F AE DA`) with zero syscalls and falling back to `arch_prctl(ARCH_SET_GS, in_tc)`.
- **Linux AArch64 (`src/acr/xa_acr_a64_switch.aln`):**
  - `rt_acr_a64_ctx_switch` saves AAPCS64 integer and FP callee-saves (`x19`..`x27`, `x29`, `x30`, `d8`..`d15`), switches TC in `x28` and `TPIDR_EL0` without syscalls, maintains 16-byte SP alignment, and routes fresh frames through a non-returning trampoline (fail-stop exit `124`/`125`).

### Isolation, scheduling, work-stealing, pooling, and fault tolerance

- **Isolated heaps & slab parking:**
  - By default (`ALIEN_ACR_SLAB=1`, `ALIEN_ACR_GUARD_PAGES=0`), green actors allocate from 256-slot slab regions via per-worker magazines with lazy TC init, a 16 KiB nursery (`ALIEN_ACR_NURSERY_KB`), and a 4 KiB remset.
  - Each active actor attaches a pooled 131,072-byte TC (32-slot chunks at 132 KiB stride with a 4 KiB coloring pad) and a demand-paged software-guarded stack (`ALIEN_ACR_STACK_KB`, default 256 KiB above `TC+504`).
  - Above `ALIEN_ACR_TC_CACHE` (default `1024`), a clean slab actor parking in `recv` (yield kind `6`) detaches its 128 KiB TC back to the pool (`act+32 = NULL`) and can evacuate its slab slot (`act+40 = 0`, block at `act+248`) when its layout fits the 2 KiB class-31 ceiling.
  - `rt_acr_park_evac` runs one minor GC (`rt_gc_entry`, sizing survivors `<= 1 KiB` via a stack scratch buffer); `rt_acr_stk_detach` stores live stack and TC ranges as a template-delta image (`rt_acr_dimg_store`, 8 per-worker templates at `+127616`), shrinking parked `bench_scale.aln` actors to a 256 B descriptor plus a 256 to 320 B block.
  - On wake, `rt_acr_stk_attach` restores TC and stack at the new slot top; when the heap block holds only pid boxes and pairs with no old-gen/remset/arena/FFI state, `rt_acr_park_heap_direct` copies and rebases roots without running GC (otherwise `rt_acr_park_restore` runs minor GC). OOM on re-attach reaps the actor cleanly as an `error` exit.
  - Deep stacks, live `xa-try`/arena/FFI state, and guard-page/legacy modes keep their slot. Small 1- or 2-arg spawns call directly from stack (`rt_acr_apply_list_entry`) without touching `TC+69800`. Backlog receivers pop a page of immediate messages into a private batch (`act+232`, unread count at `act+224` counted toward `ALIEN_ACR_MAX_MBOX`).
- **Guarded stacks & stack-overflow containment:**
  - `ALIEN_ACR_GUARD_PAGES=1` or `ALIEN_ACR_SLAB=0` maps a 4 KiB `PROT_NONE` guard page with 256 KiB runtime headroom plus `acr_max_frame` across `spawn` (`src/acr/xa_acr_runtime.aln`) and `future`/`pmap` (`src/acr/xa_acr_par.aln`).
  - `rt_w1d_eq_rec` enforces a stack floor 16 KiB above the guard page, and `recv-match` compiles clause and `:after` bodies in tail position (`t27_recv_match_tco`), containing deep recursion or `equal` faults to the offending actor (`t15_small_stack_deep_equal`, `t16_guard_headroom`).
- **M:N scheduler, direct handoff & work-stealing:**
  - `AcrWorker` OS threads (`ALIEN_ACR_WORKERS`, default `max(1, min(allowed CPUs, online CPUs, 4))`, range `1..256`) use locality / power-of-two-choices placement, `runnext` LIFO (`+80`), direct recv handoff (`rt_acr_try_recv_handoff`/`rt_acr_finish_handoff`, bypassed above `ALIEN_ACR_TC_CACHE`), a 4x64-bit cache-line-separated sleeping-worker bitset (`acr_sleep_bits` + hardware `ctz`), and destination caching (`+104`/`+112`).
  - Acyclic locking (`actor.mbox_lock -> worker.lock`), intrusive timer compaction, non-blocking `cmpxchg` batch stealing with StoreLoad-fenced idle wakeups (`ALIEN_ACR_WORK_STEAL=1`), adaptive spinning, and a 2 ms idle prober that rescues `runnext` actors stranded for 200 us prevent starvation and deadlock.
  - A worker may keep a few deque actors private while it chooses the next one. Peers cannot see those, so its last step before every switch publishes them, whether or not a peer is idle at that moment, and wakes a sleeper if there is one. A full barrier separates the two, so a peer that goes idle at any time either sees the actors or is seen. No actor runs while its worker hides another. A path that takes an actor and puts it back wakes a sleeper too, because the peer's last look may have fallen in between.
  - `ALIEN_ACR_SIM_SEED=<n>` enables single-worker deterministic seeded scheduling for a fixed actor batch.
- **Zero-syscall actor resource pooling:** Default slab mode exchanges 32-node batches of slots, pooled TCs, descriptors, and spawn args through global stacks, scrubbing only nonzero live TC slots on detach. Legacy mode recycles coalesced mappings via a per-worker freelist (`ALIEN_ACR_POOL_CAP`, default 256).
- **Lock-free message nodes, main fan-in lane & vDSO clocks:**
  - Non-immediate message nodes draw from a per-worker magazine (sched TC `+127600`, `<= 256 KiB`) refilling/spilling in 32-node (x64) or 8-node (AArch64) batches; the global pool trims after 250 ms idle.
  - Green senders sending single immediate words to native main push onto a lock-free Treiber stack (`rt_acr_mlane_push`, 16 B nodes at `+127696`, depth in bits 48..63); locked deliveries spill the lane first to preserve order.
  - Falls back to the locked path at 4,096 words, within 8,192 messages of `ALIEN_ACR_MAX_MBOX`, under `ALIEN_ACR_SIM_SEED`, or in `--acr --lib`; unread batch words at `act+224` keep `ALIEN_ACR_MAX_MBOX` exact.
  - A busy green receiver has the same lane at `act+152`. If a locked delivery cannot map a mailbox page for the spill, that send raises out of memory, but the words already accepted stay in the lane, in order, ahead of newer ones: `recv` takes them without a page, and actor exit frees them. Each refused send costs O(1) however many words wait, and the lane never holds more than 8,192 ([`t79_acr_glane_page_oom`](../tests/acr/timers_mailboxes/t79_acr_glane_page_oom.aln)).
  - Staged `io_uring` writes reuse cached 64 KiB slabs (`ALIEN_ACR_URING_SEND_POOL_CAP`) only after every SEND CQE completes. Under `--acr`, `sys-time-ns`, `recv-match` `:after` deadlines, and reactor/dirty-I/O timers read Linux vDSO `clock_gettime` (`ALIEN_ACR_NO_VDSO=1` forces syscalls).
- **Actor descriptors & lock-free liveness:**
  - 224-byte descriptors recycle only when all scheduler, lookup, and link references drop. Local ids are never reused while their actor lives: the 32-bit id wraps to 2 after about 4.29 billion allocations (see Local id wrap below). They live in a 262,144-bucket table (2 MiB demand-zero) behind 256 stripe locks.
  - `rt_acr_pid_alive` (`rt_acr_tbl_alive_lf`) checks liveness lock-free via acquire loads and a per-stripe even/odd unlink sequence counter, falling back to the locked path only on concurrent stripe unlinks. `ALIEN_ACR_MAX_LIVE` bounds live actors, while `ALIEN_ACR_MAX_MBOX` bounds ordinary queued messages (including user-initiated trapped `exit-actor` notices, which raise mailbox capacity exceeded at cap; runtime-generated linked `EXIT` and local/remote monitor `DOWN` notices are cap-exempt).
- **Non-raising actor admission (`try-spawn`):** The ACR hook `(__acr_rt_try_spawn fn args-list)` takes two tagged
  values, requires only `!actors`, and returns a `pid` or `nil` (`(? pid)`). Like `spawn`, it runs `fn` in a new
  actor with the given proper argument list. Unlike `spawn`, refusal at `ALIEN_ACR_MAX_LIVE` returns `nil`
  without starting an actor or holding a live slot. The caller can handle overload directly, including in a cleanup,
  without catching an exception. The non-closure `fn` check and improper-list `args-list` check run before the
  limit check and still raise, even at the cap. At `ALIEN_ACR_MAX_LIVE`, `nil` is returned before argument
  encoding/serialization, so serialization errors (such as deeply nested or unserializable message values)
  and later id/memory errors raise only when a slot is available (other spawn errors still raise when there is room).
  Right after a `DOWN` message, a transient `nil` may still occur while an idle worker returns credits, so callers should retry.
  This is an ACR hook, like `__acr_rt_try_send`: declare this non-inlinable effect-polymorphic stub in the caller's module
  (matching `_f`'s parameter list to the worker's arity, e.g. `(fn (any any any) any !e)` as in `t84_acr_try_spawn.aln`, so
  effectful `!actors` workers compile without `!dyn`) and use `--acr` to substitute the runtime entry:
  `(def- (__acr_rt_try_spawn !e) ((_f (fn (any any any) any !e)) _args) -> (? pid) (!actors !e) (progn (self) nil))`.
  Never use a bare `nil` body: it gets inlined away before the ACR pass replaces `__acr_rt_try_spawn`, silently
  admitting 0 actors. There is no stock or Wasm32 `try-spawn` builtin.
- **ETS tables under failing clients and shards ([`acr_ets`](../lib/acr_mods/acr_ets.aln), [`t78_acr_ets_failure_isolation`](../tests/acr/ets/t78_acr_ets_failure_isolation.aln)):**
  - A shard replies through the non-raising `rt_acr_try_send` hook (`nil` instead of an error when the receiver is at `ALIEN_ACR_MAX_MBOX`, its node is unreachable, or the message cannot be encoded), so an overloaded client loses only its own replies, never the shared shard.
  - Table-wide calls (`ets-size`, `ets-keys`, `ets-expire-now`, `ets-get-many`, `ets-put-many`, and their `ets-i64-*` twins) send nothing when a target shard is already dead, recheck shard liveness in slices of at most 250 ms, and return `nil` when a shard exits mid-call, never a partial result. `ets-size` and `ets-expire-now` are typed `(? i64)`: `0` means empty and `nil` means unavailable.
  - A call that fails before its 12 s deadline (a dead shard, a refused send, or an error reply) still collects every reply that live shards owe it, so it leaves no stray message in the caller's mailbox. The deadline is absolute: replies that trickle in do not extend it, and a reply first received after it is discarded even if the caller was only late to run.
  - **Late replies after the 12 s timeout:** a shard drops a command whose deadline has passed, but one that a live shard starts in time and finishes late is still answered (and a write may still be applied) after the caller has returned `nil`. Every call has its own never-reused correlation ref (table-wide calls a separate one for each target shard), so no later ETS call can take that reply for its own: it drops the reply and waits for its answer. The late reply is not hidden from other receives: a caller that runs an ordinary wildcard `(recv)` after a timed-out call, before its next ETS call on a table of the same kind, can observe an `EtsShardReply` or `EtsI64Reply` value there. A long-lived actor that mixes the two should match its own message shapes, or make its ETS calls from a helper actor.
- **Lifecycle guarantees under overload ([Issue #7](https://github.com/alienlang/alien/issues/7), reported by `@nshkrdotcom`; [`LifecycleWave2Safety.lean`](../bench/verify/acr/LifecycleWave2Safety.lean), [`t76_acr_wave2_lifecycle`](../tests/acr/lifecycle/t76_acr_wave2_lifecycle.aln)):**
  - **Atomic `spawn-link`:** `(spawn-link thunk)` (`rt_acr_spawn_link`) links the child to the caller before
    the child is published or runnable. `rt_acr_spawn_impl` takes both link nodes with a non-raising
    allocator before the descriptor; if either allocation fails it rolls back everything it took (live
    count, stack/TC region, capture, argument message) and only then raises out of memory, so no child
    exists. It installs both link halves under the two mailbox locks before publishing the child.
    Neither side can exit in a spawn-to-link window, so a crashing parent always reaches every child it
    started. `lib/acr_tls_mods/acr_supervisor.aln` starts every child with it (the old spawn, `link`, `'start` handshake
    is gone).
  - **Dead-watcher cleanup:** a local monitor registration names its watcher by the watcher's descriptor,
    pinned for as long as the registration exists, so it can never alias a later actor that reuses the
    watcher's local id. The inline slot (`act+240`) is reused once its watcher has exited. Spilled
    registrations (`act+96`: a header node holding the threshold and length, then one node per watcher) are
    pushed in O(1) and swept of exited watchers whenever the list reaches a doubling threshold
    `2^k >= max(64, 2 x live watchers at that sweep)`. Without `demonitor`, the list stays below that
    threshold, which is at most `2 x max(64, 2 x live watchers at the last sweep)`, at amortized O(1) per
    `monitor` call, and every live watcher still receives its `DOWN`. Remote monitor records pin their
    watcher's descriptor the same way, and an exiting actor purges its remote monitors before its id leaves
    the actor table.
  - **Remote `pid-alive`:** reports node-incarnation reachability, never per-actor liveness. It returns
    `nil` without an authenticated `node-connect` connection to the pid's node id, and `nil` for every pid
    of that node after the connection received an invalid HELLO (wrong node id, zero creation).
    For a pid that carries a creation it returns `t` only once the current connection's HELLO named that
    same creation; a creation-0 pid (`make-pid`, or a pid from a node that had not called `node-listen`)
    returns `t` while the connection exists. Use `monitor` for remote actor liveness.
  - **Remote `exit-actor`:** forwarded over the node connection as one `ACR_CTRL_EXIT` frame (kind kill,
    normal, or other) and applied on the receiver with local semantics (`'kill` forces exit, a `trap-exit`
    target receives `(exit sender reason)` subject to `ALIEN_ACR_MAX_MBOX` and the pending-byte budget,
    `normal` is ignored by a non-trapping target, any other reason forces exit). It returns `t` once the
    frame is written to the peer socket: delivery is asynchronous, and remote mailbox overflow is not
    reported back. The frame is written under the peer lock only after re-checking that the connection
    generation and its HELLO did not change. It raises when the sending node never called `node-listen`
    (`exit-actor: a remote exit signal needs node-listen on the sending node`), without a connection
    (`exit-actor: no node-connect connection to the destination node`), when the destination sent no valid
    HELLO (a pre-Wave-2 or mismatched node), when the notice cannot be encoded or exceeds 4 KiB encoded, or
    when the write fails. The receiver reads the notice into a fixed scratch buffer with no allocation,
    accepts only the exact 3-element list `(exit sender reason)` whose frame kind agrees with the reason
    (kill, normal, other), drops a well-formed notice whose sender has no node id, and requires the sender's
    node field to name another node and to match the node that first spoke on that connection.
  - **Trust boundary:** `ACR_CTRL_EXIT`, HELLO, and monitor frames ride the
    `ALIEN_NODE_COOKIE`-authenticated TCP connection, like Erlang distribution. The cookie is one shared
    cluster secret, so every cookie holder is the same trust principal: the per-connection sender check
    enforces sender-node consistency (no node 0, no spoofing of the receiving node, no switching node ids
    mid-connection), not a cryptographic per-node identity between different cookie holders. The connection
    is not encrypted, so use a TLS or other encrypted tunnel on untrusted networks.
  - **Protocol compatibility:** an ACR listener sends HELLO (`ACR_CTRL_HELLO`) on every authenticated
    connection, and `node-connect` waits up to 2 s for it (returning at once if the connection drops).
    Both nodes must run this version for remote `exit-actor` and creation checks. A pre-Wave-2 ACR dialer
    drops the connection when it sees HELLO. Against a pre-Wave-2 listener (no HELLO), `node-connect` still
    succeeds after the wait, and the missing HELLO is cached for that connection (a late valid HELLO still
    replaces it) so later calls do not wait again; plain sends and monitors keep working, remote
    `exit-actor` raises, and `pid-alive` is `t` only for creation-0 pids.
  - **Per-actor node overflow isolation:** before reserving any connection bytes, the node reader looks up
    the frame's target once, and keeps that pinned descriptor for delivery. A frame for a dead or stale pid,
    for a mailbox already at `ALIEN_ACR_MAX_MBOX`, or one that does not fit the pending-byte budget without
    waiting is read into a fixed 4 KiB scratch buffer and discarded, with no allocation and no reservation.
    The budget is a hard 16 MiB per connection (never exceeded, even by the first frame) and 256 MiB
    globally (288 MiB while the connection holds at most 256 KiB). Past 12 MiB on the connection, only a
    target with an empty mailbox may add a frame, and only one of at most half the remaining budget: a
    single remote frame above 12 MiB is dropped on arrival, and no non-draining actor can take the last 4
    MiB that healthy actors need. The empty-mailbox test counts the messages waiting in the mailbox (the
    quantity `ALIEN_ACR_MAX_MBOX` bounds). A message that an actor has already scanned and set aside during
    a selective receive is decoded into that actor's heap and its wire node is freed, so it no longer holds
    any connection bytes and is not counted. Each inbound connection has its own exact counter, shared with
    the stock transport. A counter is reused only after its connection has closed and every message it
    queued is freed, so unread messages left behind by closed connections neither count against a new one
    nor lock it out: past 255 counters, further ones come from a 1 MiB table mapped on first need. A
    connection is refused only when that table cannot be mapped. Only capacity overflow (message cap, byte
    budget, or a full mailbox at delivery) is counted (`acr_node_ovf_drops`). The reader never sleeps and
    never closes the shared peer connection (the former up to 2 s `nanosleep` retry, the 30 s reservation
    wait, and the teardown are gone), so other actors behind the same link keep receiving in order.
  - **Incarnation epochs:** after `node-listen`, the 32-bit pid node field is `(creation << 16) | node id`.
    The creation (1..65535) is drawn from `getrandom`, with a clock, pid, and counter fallback, and always
    differs from any earlier listener's creation in the same process. Peers learn it from HELLO, and node
    ids are 1..65534. A pid minted by an earlier incarnation of this node maps to local id 0 and is never
    delivered, linked, or signalled, even when its local id is live again (`DOWN` `noproc`, `pid-alive`
    `nil`). The 16-bit space means two incarnations of one node id from different process runs collide with
    probability about 1/65535 per pair; it is not an unconditional guarantee. Creation 0 (pre-listen pids
    and `make-pid`) matches any incarnation of that node, but such a pid is not `equal` to the real pid;
    compare node id and local id (`acr_supervisor` `pid-node-field` and `pid-local-id`) instead.
  - **Local id wrap:** the id word packs `(wrap epoch << 32) | next id`, so one 64-bit CAS hands out an id
    or wraps it back to 2 and increments the epoch. Worker id magazines are refilled by the same CAS and
    never cross the ceiling. After the first wrap, allocation skips ids held by live actors, and publication
    checks for a duplicate and inserts in one step under the actor-table bucket lock, retrying with a fresh
    id. So two in-flight spawns can never publish the same id. The `lid_seed` and `test_mon_fail` regression
    hooks fail closed unless `ALIEN_ACR_TEST_HOOKS=1`.
- **Distinct `ST_WAITING_IO` (state 5):**
  - Separates in-flight I/O parks from mailbox/exit wakes: reactor waiters (`+56`), dirty jobs (`+120`), and future waiters (`+16`) loop on release-published completion words while pinning the actor descriptor, and `rt_acr_park_wait_io` consumes `act.io_done` (`+216`) as a one-shot token.
  - A forced exit costs the same however many other actors are parked on I/O: the killer reads the target's wait hint (`TC + 122976`) and walks only the waiters parked on the same fd, in that fd's home shard, or nothing when the target is not in a reactor wait. Shutdown-signal waits (`acr-signal-wait`) share one chain of their own. The exception is an fd of 1,048,576 or above, which is not indexed: killing its waiter scans every shard. An actor blocked in `force`, `pmap`, or `pfold` wakes at once, unlinks its waiter node from the future's cell, and exits; the future itself keeps running. This exit does not unwind: an enclosing `xa-try` cannot catch it and pending `defer` cleanups do not run. A `'kill` noticed at a `recv` or a preemption check instead raises `actor exited by signal`, so an `xa-try` around that point can still run code before the next check ends the actor ([`t77_acr_kill_blocking_waits`](../tests/acr/lifecycle/t77_acr_kill_blocking_waits.aln)). The HTTPS servers do not rely on cleanups alone: a keeper ([`acr_tls_keeper`](../lib/acr_tls_mods/acr_tls_keeper.aln)) wipes the `SecretSlot`s of an HTTP/1.1 connection shortly after its actor has ended, however it ended. That can be a moment after a server's stop call has returned. The keeper is the reaper of the server, or in `web.tls_split` one more actor for each server, which makes room and comes back later when `ALIEN_ACR_MAX_LIVE` leaves the server unable to serve anybody.
  - **A killed actor finishes its cleanups, within one bound.** The error raised at a `recv` or a preemption check runs every enclosing `unwind-protect` and `defer` cleanup, and a kill that arrives during a cleanup waits for it. The first cleanup to see the kill starts the bound ([`rt_acr_cleanup_left`](../src/acr/xa_acr_runtime_sched.aln)):
    - **Size:** 100 ms and 4,096 reductions, for all cleanups of the exit together. Neither is ever renewed.
    - **Effect:** when either is used up, the actor ends at once. No further cleanup and no `xa-try` runs. So keep cleanups short, and put the most important one innermost.
    - **Loops:** a killed actor has no time slice. Each of its preemption checks costs one reduction and reads the clock, and every 64th lets other actors run first. A single builtin is never interrupted, so one that takes longer than the bound ends late.
    - **Files:** a file job may take what is left of the 100 ms. One that has not started by then never runs. One that is running finishes without the actor. Only if the kernel has no memory for the 12 KiB that such a job needs does the actor wait for the running call to return, however long that takes.
    - **Pipes and FIFOs:** `fd-open`, `fd-openat`, `fd-write-append`, `sys-fd-read-bytes` and `sys-fd-write-bytes` wait for the other end without blocking their scheduler worker, also until the bound, whether called directly or through a function value. A function of the program that has one of these names is not affected. A FIFO opened for reading opens at once.
    - **Subprocesses:** `sys-exec` and the `proc-*` calls end and reap their child, as in any forced exit, even when the call is still queued behind other jobs at the bound. That includes a queued `(proc-write h nil)`, which would only have closed the child's input. A `(proc-write h nil)` that has already started finishes as in any other actor: it closes the child's input and returns, and the child and its process slot still belong to whoever holds the handle, who must call `proc-wait` to reap the child and free the slot (`proc-kill-pgrp` can end a child from `proc-spawn-pgrp` first, but does not free its slot). If another actor is still using the same handle, the child is killed, but the killed actor does not wait for that actor: the last one to let go of the handle reaps the child. A child that the kernel takes long to end is reaped by the next `proc-spawn`, and keeps its process slot until then.
    - **Sockets:** an operation that would block returns as cancelled.
    - **Messages and futures:** `recv` ends its cleanup at once. `force`, `pmap` and `pfold` do so when they have to wait; `force` returns a result that is ready. The outer cleanups still run.
    - **Other nodes:** a send that finds the connection busy waits until the bound at most.
    - **Not covered:** printing to a terminal or pipe that nobody reads, a single write of more than 4,096 bytes with `sys-fd-write-bytes`, and a system call that was already blocking when the kill came. Each of them holds up its scheduler worker, as anywhere else.
    - **`--acr-coop` is an exception:** without preemption checks, only the waits above meet the bound. A cleanup that loops or calls slow builtins runs to its end, like any other code in that mode.
    - Linux, Android and Apple share these rules, whether the program is compiled whole, with `--xao-cache` or by `alien-link` ([`t81_acr_kill_cleanup`](../tests/acr/lifecycle/t81_acr_kill_cleanup.aln), [`t82_acr_kill_cleanup_bound`](../tests/acr/lifecycle/t82_acr_kill_cleanup_bound.aln)). For Windows, see [Native Windows x64](#6-native-windows-x64-x86-64-pc-windows-msvc).
  - Outside a cleanup, forced exits (`exit-actor` `'kill` or linked crash) let dirty file jobs finish, SIGKILL and reap direct children of in-flight subprocess jobs (`sys-exec`, `proc-*`), and cancel pending `epoll` waits (`nil`). Subprocesses remain in the caller's process group.
- **Crash isolation, links, and supervisors:** Uncaught errors, division by zero, OOM, and stack overflow unwind via `rt_acr_actor_catch`, reclaim heap memory, propagate links (`src/acr/xa_acr_links.aln`), and send zero-GC `(down pid normal|error)` notices. [`lib/acr_tls_mods/acr_supervisor.aln`](../lib/acr_tls_mods/acr_supervisor.aln) provides `one-for-one`, `one-for-all`, and `rest-for-one` supervisors with sliding restart windows.
- **Linear packed-vector moves (`t44_acr_linear_send`):**
  - Sending a unique `!i64-vec` or `!f64-vec` (`>= 64 KiB`) to a local PID lowers to `rt_acr_send_move`: on x86-64, `rt_acr_mv_detach` remaps whole 4 KiB data pages via `mremap(MREMAP_MAYMOVE | MREMAP_DONTUNMAP)` (old-gen moves freely; reused nursery/ring regions draw on a 4,096-move `acr_mv_pin_budget`), shrinking the sender's vector to empty.
  - When the budget is spent, across VMAs, on non-4 KiB page sizes, or on AArch64 (qemu-user compatibility), it copies once and drops source pages with `MADV_DONTNEED`.
  - `rt_acr_mv_adopt` maps pages into receiver old-gen with `mremap(MREMAP_FIXED)` (or copies), turning the vector into an ordinary GC-managed value. Dead/unknown PIDs, full mailboxes, or reaped receivers unmap staged pages immediately. [`lib/acr_mods/acr_linear.aln`](../lib/acr_mods/acr_linear.aln) provides `recv-i64-vec`/`recv-f64-vec`; use-after-send and double-send are compile-time errors.

### Bounded dirty I/O pool & dedicated `epoll` reactor

ACR parks green actors waiting on supported kernel operations without blocking scheduler workers:

- **Bounded dirty I/O thread pool ([worker routines](../src/acr/xa_acr_dirty_io_pool.aln), [ABI wrappers](../src/acr/xa_acr_dirty_io.aln)):**
  - `ALIEN_ACR_DIRTY_WORKERS` sets each lane's base size. Offloads file reads/writes, directory/metadata ops, `fd-fdatasync`, `fd-fsync-dir`, `sys-fd-read-bytes`, `read-line`, `sys-exec`, and `proc-*` with off-heap arguments while callers park in `ST_WAITING_IO`.
  - On Linux and Apple (Darwin/iOS), filesystem syncs (`fd-fdatasync`, `fd-fsync-dir`) run on the slow lane separate from fast-lane regular-file `read-file`/`sys-stat`.
  - **Raw descriptor reads (`sys-fd-read-bytes`, Linux and Apple):** An actor parks while a slow-lane worker makes one plain `read` call into a buffer outside the heap. Results, errors and timeouts are those of the descriptor: `O_NONBLOCK`, `SO_RCVTIMEO` and terminal settings work as in native main. The read borrows the descriptor and changes none of its flags. Several actors and other processes may read from one pipe, socket or terminal: each byte reaches one of them and the rest keep waiting. A forced exit interrupts the read with a signal to that worker thread alone: `SIGURG`, or a free real-time signal when the host program handles `SIGURG`. The program may take over the signal in use at any time: each read and each kill checks the handler first and moves to another signal. A library gives every signal that it used its default action back at shutdown. In a program that blocks the real-time signals 40 to 64, a worker accepts only the two highest free ones (three when `SIGURG` is taken), so such a program should read lower ones with `signalfd` or `sigwait`. Input that arrives after an exit call returns goes to other readers: every call, also when several actors kill one reader, waits until the worker has left the read and repeats the signal until then. That takes about 0.01 ms, but a read that the kernel does not let a signal interrupt, such as one from a slow disk, holds the call and its scheduler worker until it ends. When the program takes over all signals that a worker accepts during one read (on Apple systems `SIGURG` alone), the call returns at once and the actor ends with its read. In a cleanup, a read that a kill interrupts starts again and waits for input until the bound of the cleanups. Native main occupies no scheduler worker and reads directly. At most 56 of these reads, `read-line` calls and other blocking operations run at once; the rest queue. `sys-fd-write-bytes`, `sys-fd-read-ptr` and `sys-fd-read-exact-ptr` still run where they are called.
  - **Windows x64 processes and links:** The same pool serves `sys-readlink` (fast lane) and `sys-exec` and `proc-*` (slow lane).
    - Capacity: `proc-write`, `proc-read-line` and `proc-wait` give their worker back while they wait and other requests queue, so no number of blocked process calls can use up the pool. `sys-exec` and `read-line` keep their worker; at most 56 of the 64 slow workers run them at once. The pool grows after a request is queued, never from a stale idle count.
    - Name resolution: an `argv[0]` containing `/`, `\` or `:` runs as given. A bare name resolves only in the Windows system directory, never in the working directory or `PATH`. Both try `.exe` when the last component has no dot.
    - Paths with `..`: `sys-readlink` and program paths leave the real directory before each `..`, so `link/..` is the parent of the link target, as on Linux. A path through a missing name or a file does not exist. Neither does a name that Windows would silently change: one that ends in a dot or a space, or that selects a stream with `:`. The verbatim prefix `\\?\` works for programs, but only with backslashes. `sys-readlink` of `link/` or `link/.` is `nil`, because it names the directory behind the link.
    - Batch files: a `.bat` or `.cmd` program is refused like one that cannot run. Windows would pass it to `cmd.exe`, whose quoting rules differ, so an argument could add a command. Run `cmd.exe /c` explicitly instead.
    - A program that cannot run gives `sys-exec` exit status `127` with a `cannot execute` message on its stderr result, as on Linux. `proc-spawn` raises an I/O error instead: Windows has no forked child that could report `127` through `proc-wait`.
    - Command lines use UCRT quoting and may hold 32,767 UTF-16 code units including the terminator. Longer ones raise.
    - A child inherits only its three standard handles, never sockets, files or another child's pipes.
    - `proc-read-line` strips at most one CR before LF or end of input. Unlike Linux, 16 MiB followed by a bare CR at end of input exceeds the line limit and poisons the handle.
    - `proc-wait` drains stdout while a concurrent `proc-write` finishes, then the last writer closes stdin.
    - A forced exit runs no error handler of the dead actor. A program launched at that moment is ended before its first instruction. One pipe write of at most 4 KiB may still go through. The exit terminates the child of an active or deferred `sys-exec`, `proc-write`, `proc-read-line` or `proc-wait` and confirms its exit on the slow lane, so no scheduler waits. Deferred `(proc-write h nil)` still delivers end of input. A grandchild that keeps a pipe open cannot delay teardown. If the end of a process cannot be confirmed, the runtime keeps its handle, does not reuse its slot, and reports the failure at shutdown.
    - When the program itself ends, the runtime terminates every child that nobody waited for, including one that would have finished by itself. It ends all of them before it waits for any, so one that does not end cannot keep the others alive. Call `proc-wait` before returning if its work matters.
    - If memory runs out inside a line, `proc-read-line` raises and keeps what it has read. The next call continues the same line.
    - `sys-readlink` decodes the substitute name of symbolic links and junctions. It returns relative targets unchanged and maps `\??\X:\` to `X:\`, `\??\UNC\` to `\\` and `\??\Volume{...}\` to `\\?\Volume{...}\`.
- **File locks (`fd-flock`, Linux and Apple):**
  - Native main and non-blocking/unlock calls (`LOCK_NB`, `LOCK_UN`) run directly. Blocking green-actor locks try `LOCK_NB` first, parking on `EWOULDBLOCK` for slow-lane deferred retries (5 ms alone; backing off to 25 ms after four retries when others are queued, with separate deadline FIFOs and optional retry-worker expansion below pool cap).
  - Contended calls record `(st_dev, st_ino)` via `fstat` (on Linux) or normalized `rt_pal_fstat` (on Apple) and recheck before each retry (returning `-EBADF` / `-9` on mismatch). `fd-flock` and `fd-fdatasync` borrow the original descriptor without duplicating/closing it (preserving POSIX record locks); killing a parked actor does not issue `LOCK_UN`, so the descriptor owner or supervisor remains responsible for unlocking or closing.
  - `fd-open`, `fd-close`, `fd-size`, `fd-ftruncate`, `fd-fallocate*`, `fd-write-append`, and positional reads/writes run synchronously on both Linux and Apple.
- **Linux socket reactor ([manifest](../src/acr/xa_acr_reactor.aln), [shards](../src/acr/xa_acr_reactor_core.aln), [io_uring](../src/acr/xa_acr_reactor_uring.aln), [sockets](../src/acr/xa_acr_reactor_net.aln), [nodes](../src/acr/xa_acr_reactor_node.aln)):**
  - Worker-local `epoll` shards and fallback reactors multiplex `unix-*`, IPv4/IPv6 TCP/UDP, zero-copy `sendfile(2)`/`splice(2)` (`acr-net-sendfile*`, `acr-net-splice`, `acr-net-uring-probe`, `acr-http-send-file`), and distributed ACR v2 node transport.
  - The 1,048,576-slot demand-paged handle table (`MAP_NORESERVE` + `MADV_NOHUGEPAGE`, `fd < 1,048,576`, 40-bit generations, 64 cache-line-separated stripes, lock-free CAS borrow/release `rt_acr_tcp_fd_get`/`put`, `MSG_NOSIGNAL` writes) tracks per-fd waiters.
  - TCP reads ([`src/acr/xa_acr_reactor_tcp.aln`](../src/acr/xa_acr_reactor_tcp.aln)) use a lazily reserved 64 KiB per-worker scratch buffer (re-derived after every park; non-worker threads use a 4 KiB stack buffer), leaving zero receive buffers resident while parked.
  - Each shard uses a deadline min-heap (O(1) next timeout, O(log N) insert/remove) with `epoll_pwait2` nanosecond waits (falling back to `epoll_pwait`).
  - `__acr_rt_tcp_sendfile` requires `!io` + `!fs-ro`, opens with `O_NONBLOCK|O_CLOEXEC` (`+ O_NOFOLLOW` in sandbox mode), and checks deadlines/kills. Windows keeps the same contract over its dirty file lane and Winsock reactor, as section 6 describes. Readiness keys use `fd + 1` plus generation; close retires the handle before canceling waiters.

### TCP peer addresses and shutdown signals

- **`acr_net/acr-tcp-peer-addr`:** Borrows a connected ACR TCP handle across `getpeername(2)` so concurrent closes cannot redirect lookups. Returns numeric `IP:port`, `[IP]:port`, RFC 5952 dual-stack `[::ffff:127.0.0.1]:54321`, or `nil` (no reverse DNS). Available in standalone and `--lib` builds.
- **`acr_net/acr-signal-arm` / `acr-signal-wait`:** Replaces process-wide SIGINT/SIGTERM dispositions on opt-in until exit, coalescing repeated deliveries via pending bits (SIGINT before SIGTERM) and parking waiters in `<= 10 ms` reactor slices without consuming mailbox messages. Standalone Linux/macOS processes only (not `--lib` or iOS libraries).

### Structured parallelism on green actors

- `future`/`force`, `pmap`, `pmap-vec`, `pfold`, and `par-run` (`par-let`) run on [ACR's parallel runtime](../src/acr/xa_acr_par.aln) under `--acr`, letting one program mix actors and fork-join on the same scheduler (`force` parks green actors).
- Read-only borrows of outer `!T`/`&T` inside `par-let` follow rules B1..B3. Spawned branches take private deep copies (`rt_acr_copy_capture`, or `rt_w2p_copy_capture` above 4 KiB / 16 KiB AArch64) so caller GC or unwind never reaches running branches; unmappable branches run lazily at join.
- Large borrowed inputs remain cheaper on stock's zero-copy pool ([AIR runtime contract](air.md#par-let-read-only-borrow-runtime-contract-invariants-i1-to-i7)).
- `pfold` preserves the exact stock reduction tree (`clamp(n / 32, 1, 4096)` chunks across up to 256 green actors) for identical results across all worker counts and `alien-eval`. `spawn` rejects improper argument lists before creating an actor.

**HTTP/1.1 client/server details (`lib/acr_web_mods/acr_http.aln`):**

- `acr-http-request` skips informational `1xx` responses (such as `103 Early Hints`), lowercases header names, returns single or wire-ordered list `set-cookie` values without comma-splitting, drops caller/handler `Content-Length`/`Transfer-Encoding` (except `Content-Length` on `HEAD`/`304`), and closes on handler `1xx` responses.
- On keep-alive connections, standalone `GET`/`HEAD` heads `<= 256` B reuse their last parse directly when byte-identical, or derive via `repeat-http-request` ([`lib/acr_tls_mods/acr_http_parse.aln`](../lib/acr_tls_mods/acr_http_parse.aln)) when only one non-framing single-occurrence header value changes (`t_w12b_http_varied_rss`). All other heads take the strict parser.
- A server closes an accepted HTTP or HTTPS socket at once, without an answer, when it can't hand it over: the reaper's mailbox stays at `ALIEN_ACR_MAX_MBOX` for about 5 ms, or the reaper has ended. At `ALIEN_ACR_MAX_LIVE` it closes the new socket as well and goes on: open connections are still served, and the next client is answered as soon as enough actors have ended. A plain connection needs one actor, and an HTTPS connection with a request needs two. There is no `503`, because the client's unread request would turn the close into a reset that can drop the answer. The server of `acr-https-start` in `acr_tls` does the same at `ALIEN_ACR_MAX_LIVE`; its connections need one actor.
- `acr-http-stop` ends within about 10 s by the clock, also when the server's actors don't answer. If they do, the key slots of the server's HTTPS connections are wiped when it returns.
- A pooled client socket has one owner. It belongs to the caller from its claim until its checkin is queued, and to the pool otherwise. The pool keeps a socket only if its reply reached the caller, and closes it when the caller's mailbox is full. A request that finds the pool's mailbox full for its checkout waits for up to 2 s; the claim waits 5 ms and the checkin is tried once. If only the claim or the checkin finds it full, the request uses a new connection or closes its own, and still returns its response.

## 3. Compiler Preemption Pass and Post-RA CFG Verifier

`src/acr/xa_acr_pass.aln` runs on AIR-L after Stage 1 optimization and before register allocation (`src/acr/xa_acr_compile.aln` on x86-64, `src/acr/xa_acr_compile_a64.aln` on AArch64):

1. **Static feature audit (fail-closed):** Walks user `call.rt`, `tailcall.rt`, `h.clo.new`, `l.sym.addr`, quotes, data, and `bclo-refs`. Rejects in-process JIT/sandboxes (`xa-jit-call`, `xa-jit-sandbox*`) and `mmap-file` (`node-listen`/`node-connect` rewrite onto non-blocking ACR dirty-I/O + HMAC-SHA256 transport).
2. **Runtime rewriting:** Rewrites actor/parallel builtins (including first-class closures), routes `unix-*` and `acr_net` hooks to the socket reactor, routes filesystem/stdin/subprocess ops to the dirty pool, and lowers supervision/net hooks directly to `call.rt`/`tailcall.rt`.
3. **Preemption checkpoint insertion:**
   - Finds AIR-L cycle headers via 3-color DFS, rejects raw `ptr` cycle params, and rematerializes hoisted foreign `(l.i64.to.ptr x) (cap ffi)` pointers so no raw `ptr` crosses a poll (AIR rule P1).
   - Inserts `(call.rt (sym rt_acr_poll))` at block 0 and every cycle header (unless `--acr-coop`), behind the block's leading `h.refine` instructions, and verifies with `xa-air-verify-mod-opts` (3-instruction x86-64 fast path: `sub qword ptr gs:[122880], 1; jle rt_acr_poll_slow; ret`).
4. **Post-RA CFG verification (`xa-acr-verify-post-ra-cfg`):**
   - Runs after register allocation and peephole optimization on every user function, verifying complete jump-table coverage against emitted `xjtbl_*` metadata on both targets (allowing only validated scratch-temp restores before `jmp r11` on x86-64 and failing closed on any `r11` write or missing table).
   - Enforces zero poll-free cycles, zero unpolled external/indirect tail-jumps from every entry root (block 0, global labels, and address-taken labels such as catch landing pads, excluding dead local labels), and a `<= 100,000`-instruction straight-line bound.

## 4. CLI Flags and Runtime Configuration Knobs

### `build/alien` ACR CLI flags

- **`--acr` *(or `--runtime=acr`)*:** Compile and link using the ACR M:N green-actor runtime (`--runtime=stock` is the default).
- **`--acr-workers <N>`:** Set `ALIEN_ACR_WORKERS` for the driver-launched run (`1..256`); not embedded in the output binary.
- **`--acr-coop`:** Omit preemption polls for fairness ablations. Requires `--acr` and cannot be combined with `-O2`. The cleanups of a killed actor are then bounded only [where they wait](#isolation-scheduling-work-stealing-pooling-and-fault-tolerance).
- **`--acr-rt-qos`:** Opt-in soft-real-time QoS build: stamps [`lib/acr_tls_mods/acr_qos.aln`](../lib/acr_tls_mods/acr_qos.aln) enabled (requires `--acr`; runtime alternative is `ALIEN_ACR_RT_QOS=1`).
- **`--no-actor-fastpath`:** Disable automatic stock delegation for eligible actor-free x86-64 `--file` builds.
- **`--target <x86-64-linux|aarch64-linux|x86-64-pc-windows-msvc|...>`:** Select x86-64 Linux (default), AArch64 Linux, Windows x64 COFF (`win64` / `x86-64-pc-windows-msvc`), or Apple / Android ACR object targets.

**`--caps`, `--check-contracts`, and `-g` support:**

- Linux `--acr` ELF builds honor `--caps <mask>`, `--check-contracts`, and `-g` (with `--debug-prefix-map`) via `xa-acr-compile-elf-opts` / `xa-acr-compile-a64-elf-opts` (builds without those flags stay byte-identical).
- `--caps` is checked statically before codegen (`--caps actors` rejects `!io`/`!fs`/`!net`/`!exec`; `--caps none` rejects `!actors`; `--caps actors,io` adds `!io`).
- Under `--check-contracts`, contract violations inside a green actor are catchable with `xa-try` and otherwise crash only that actor (`(down pid error)`). `-g` appends DWARF 4 info (`gdb` backtraces end at `rt_acr_ctx_trampoline`; see [DEBUG-INFO.md](debug-info.md#10-scope-limits--next-steps), [`tests/acr/codegen/t64_acr_dwarf_caps.aln`](../tests/acr/codegen/t64_acr_dwarf_caps.aln)).
- `--acr` fails closed on `--trace`, `--profile`/`--profile-json`, `--jit-aln`, `--sandbox`/`--safe-jit`, `--fast`, `--xao-cache`/`--auto-xao` outside x86-64 Linux, `--eval-fast`, daemon modes, `-O2 --acr-coop`, and non-`all` `--caps`/`--check-contracts`/`-g` on `--acr --lib`, Windows x64, Apple, and Android objects.

If QEMU is installed outside `/usr/local/bin`, pass its path to the test runner and ensure `build/alien` can find it on `PATH`:

```bash
build/alien-run --lib-dir lib tests/acr/run-acr-a64-tests.aln --qemu "$(command -v qemu-aarch64)"
```

### `ALIEN_ACR_*` runtime environment variables

`ALIEN_ACR_WORKERS` is read once by [`rt_acr_latched_nworkers`](../src/acr/xa_acr_runtime_sched.aln#L889), when the first subsystem that needs the worker count asks for it. A socket wait before any spawn can make that the reactor, while it builds its worker-integrated shards, and otherwise it is the scheduler. Either way the other subsystem reuses the latched count rather than probing again. [`rt_acr_ensure_sched`](../src/acr/xa_acr_runtime_sched.aln#L1006) reads the remaining scheduler settings when the scheduler initializes, and the dirty pool reads its own setting when the pool starts.

- **`ALIEN_ACR_WORKERS`:**
  - **Range:** `1..256`
  - **Default:** `max(1, min(allowed CPUs, online CPUs, 4))`
  - **Purpose:** Scheduler OS worker threads
- **`ALIEN_ACR_BUDGET`:**
  - **Range:** `1..100000000`
  - **Default:** `2000`
  - **Purpose:** Reductions per preemptive time slice
- **`ALIEN_ACR_STACK_KB`:**
  - **Range:** `64..2048`
  - **Default:** `256`
  - **Purpose:** Usable demand-paged stack (KiB) per green actor above the overflow trap
- **`ALIEN_ACR_MAX_LIVE`:**
  - **Range:** `1..1000000`
  - **Default:** `100000`
  - **Purpose:** Maximum simultaneous live green actors
- **`ALIEN_ACR_MAX_MBOX`:**
  - **Range:** `1..100000000`
  - **Default:** `1000000`
  - **Purpose:** Maximum queued ordinary application messages per actor mailbox (strictly enforced across
    both locked delivery and concurrent lock-free fan-in lanes via near-cap lane freezing; includes
    user-initiated `(exit-actor target reason)` notices delivered to `trap-exit` actors, which raise mailbox
    capacity exceeded at cap, while `'kill` bypasses the mailbox and terminates immediately).
    Runtime-generated lifecycle notices (linked process `(exit pid normal|error|noproc)`, local monitor
    `(down pid normal|error|noproc)`, and remote monitor
    `(:down ref pid normal|error|noproc|:noconnection)`) are exempt from `ALIEN_ACR_MAX_MBOX` so supervisors
    and monitors receive crash/exit notifications even at a saturated mailbox. Cap-exempt notices remain
    subject to host memory limits and are dropped on allocation failure (`-2` OOM) or if an actor's queued
    signal counter reaches its `2^31 - 1` ceiling; adversarial churn of many linked/monitored deaths into a
    non-draining actor grows memory proportionally to the queued notices.
- **`ALIEN_ACR_FSGSBASE`:**
  - **Range:** `0..1`
  - **Default:** `1` (auto)
  - **Purpose:** Enable `wrgsbase` when kernel `HWCAP2_FSGSBASE` is present
- **`ALIEN_ACR_POOL_CAP`:**
  - **Range:** `0..1024`
  - **Default:** `256` (`<= 32` workers; `min(8 * nw, 1024)` above 32 workers)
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
  - **Default:** `1024` (`<= 128` workers; `8 * nw` above 128 workers, up to `2048` at 256 workers)
  - **Purpose:** Max attached pooled TCs retained across `recv` parks (`0` detaches every clean `recv`-parked slab actor)
- **`ALIEN_ACR_MSG_POOL_CAP`:**
  - **Range:** `0..65536`
  - **Default:** `4096` (x64) / `1024` (AArch64) up to 8 workers, scaling by `ceil(nw / 8)` up to `65536`
  - **Purpose:** Max pooled non-immediate message nodes (16 MiB at `<= 8` workers). At `>= 512`, each worker keeps a `<= 256 KiB` lock-free magazine (64 nodes x64, 16 AArch64); the global pool trims to a 1 MiB warm floor after 250 ms idle and drains on `--lib` shutdown.
- **`ALIEN_ACR_OLD_POOL_CAP`:**
  - **Range:** `0..1073741824`
  - **Default:** `67108864` (64 MiB at `<= 8` workers; `8 MiB * nw` up to `512 MiB` at `64..256` workers)
  - **Purpose:** Byte cap for the power-of-2 old-gen slab pool (`64K`/`128K`/`256K`/`512K`/`1M`/`2M`; `0` disables pooling; `--acr --lib` uses the 64 MiB default and drains on shutdown).
  - **Trimming & warm budget:** Per-worker magazines cache up to three 64 KiB slabs plus one slab of each larger bucket (`128K`/`256K`/`512K`/`1M`/`2M`). A bucket is idle once it serves no allocation for 250 ms (10 ms while the pool exceeds its warm budget of 256 KiB/worker, 1 MiB floor to 32 MiB ceiling). For idle buckets, a worker with no work trims its own magazine to one 64 KiB slab and zero larger slabs, even when the pool is below its warm floor, then trims the shared lists while the pool holds more than that floor (4 MiB, or 1 MiB when the cap is below 4 MiB). A cap `<= 1 MiB` or `ALIEN_ACR_POOL_CAP <= 16` keeps no warm floor and trims both without the idle delay. Above the warm budget, `rt_acr_old_zero` drops freed pages via `MADV_DONTNEED` where it can instead of zeroing them; minor GCs cap promotion at `rt_acr_old_soft_end`.
- **`ALIEN_ACR_SIM_SEED`:**
  - **Range:** `0..2^60`
  - **Default:** `0` (off)
  - **Purpose:** Deterministic single-worker seeded scheduling for repeatable actor-batch simulation
- **`ALIEN_ACR_SIM_TC_OOM`:**
  - **Range:** `0..1`
  - **Default:** `0`
  - **Purpose:** Test-only (with `ALIEN_ACR_SIM_SEED!=0`): inject TC re-attach OOM to verify force-kill teardown
- **`ALIEN_ACR_WAKE_STATS`:**
  - **Range:** `0..1`
  - **Default:** `0`
  - **Purpose:** Diagnostic (native ACR executables only): count detached-wake restores (`direct_ok`, `direct_pair`, `direct_root`, `fallback_gc`), template-delta images (`delta_img`/`delta_wake`), and fan-in lane pushes (`lane_push`), printing `ACR-WAKE-STAT <name>` on first event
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
  - **Purpose:** Opt in to native Linux `io_uring` reactor; falls back to epoll if setup fails
- **`ALIEN_ACR_URING_PBUF`:**
  - **Range:** `0`, `2..256`
  - **Default:** `256`
  - **Purpose:** With `ALIEN_ACR_IO_URING=1` on `DEFER_TASKRUN` rings: provided buffer ring size (power of two) for multishot `IORING_OP_RECV`; `0` keeps readiness I/O
- **`ALIEN_ACR_URING_ACCEPT`:**
  - **Range:** `0..1`
  - **Default:** `1`
  - **Purpose:** On `DEFER_TASKRUN` rings, use multishot TCP ACCEPT after a live loopback probe; `0` keeps `accept4`
- **`ALIEN_ACR_URING_BATCH`:**
  - **Range:** `0..1`
  - **Default:** `0`
  - **Purpose:** On `DEFER_TASKRUN` rings, combine non-cancel submissions with the owner's `GETEVENTS` poll; `0` keeps split submit/wait
- **`ALIEN_ACR_URING_UDP_MSHOT`:**
  - **Range:** `0..1`
  - **Default:** `0`
  - **Purpose:** Opt in to multishot UDP `IORING_OP_RECVMSG` on standalone Linux `DEFER_TASKRUN` rings after a live probe
- **`ALIEN_ACR_URING_SEND_ZC`:**
  - **Range:** `0..1`
  - **Default:** `0`
  - **Purpose:** Opt in to staging blocking TCP writes (16 KiB..1 MiB) with `IORING_OP_SEND_ZC` on standalone Linux completion-I/O rings (`PBUF` enabled)
- **`ALIEN_ACR_URING_SEND_ALL`:**
  - **Range:** `0..1`
  - **Default:** `0`
  - **Purpose:** Route every ordinary completion-path stream write through `IORING_OP_SEND` instead of trying `sendto` first for 4 KiB..64 KiB writes
- **`ALIEN_ACR_URING_SEND_POOL_CAP`:**
  - **Range:** `0..8388608`
  - **Default:** `4194304` (4 MiB)
  - **Purpose:** Byte cap of the lock-free 64 KiB staging slab pool for `IORING_OP_SEND`, `SEND_ZC`, and large reads (`0` maps/unmaps per write; unmapped on teardown/`--lib` shutdown)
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
  - **Purpose:** Opt-in runtime enable for soft-real-time QoS (`lib/acr_tls_mods/acr_qos.aln`, alternative to `--acr-rt-qos`)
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

**Adaptive nursery growth & slab retention:**

- Slab actors start at `ALIEN_ACR_NURSERY_KB` (default 16 KiB). Under pressure, minor GC doubles the empty nursery.
- When a medium allocation (`<= 128 KiB`) exceeds half the nursery on an unsandboxed green actor (modes `0`/`3`; Tier-1 sandboxes never grow external nurseries), `rt_alloc_slow` jumps to the smallest power-of-two `>= 2 * sz` within the active cap and `acr_nur_grown` budget.
- Automatic growth scales up to 64 KiB for small-object churn (stepping 16 KiB base nurseries at `2x` allocated bytes while `<= 128` live actors, `4x` above `128` live actors or larger nurseries, and skipping in-slot `MADV_DONTNEED` only while base nursery `<= 16 KiB`, live actors `<= 128`, and `acr_pool_cap > 16`) and up to 256 KiB when medium requests,
  live-actor estimates (`4 MiB`), or `>= 1/6` promotion rates fit the `acr_nur_grown` budget (32 MiB, or 4
  MiB/worker from 8 workers up). An explicit `ALIEN_ACR_NURSERY_MAX` replaces this policy (honoring smaller
  `--gc-size`, rounded to 16 KiB). Freed grown nurseries beyond per-worker magazines (three 32 KiB and three
  64 KiB slabs plus one per larger bucket, trimming idle worker magazines to one 32 KiB slab and zero larger
  slabs after 250 ms) and a 2 MiB global warm floor drop their tail pages (`[p + pg, p + sz)`) via
  `MADV_DONTNEED` while keeping page 0 mapped for the freelist link.
- Oversubscription-aware spin: `rt_acr_latched_nworkers` records allowed CPUs capped by online (`0` when allowed is unknown). While awake workers (`nw - acr_w_asleep`) saturate all allowed CPUs, native main parks immediately on `futex` (and caps spin at 128 probes when `nw >= allowed` with sleeping workers to bound spin latency while workers wake), and idle workers skip post-run spinning whenever native main is awake or has pending mail.
- Detaching `recv` parks keep grown nurseries warm while within budget and shrink back to slab size past budget so 10k..100k idle actors still compact. Actor exit releases any external nursery.
- Global slab reclamation retains up to 64 warm spilled slots at pool caps `> 16` (none at `<= 16`), discarding idle pages while keeping slab addresses reusable. Cold-slot ledger pages (`acr_slab_cold_pages`) are bounded to at most `min(2048, ceil(acr_max_live / 510) + 16)` pages, allocate and unmap outside `acr_slab_lock`, retain at most one spare page (plus any page whose `munmap` failed) in `acr_slab_cold_spare` for reuse and `--lib` teardown, and restore unpushed slots to `acr_slab_free` while halting idle trim on `mmap` outage (`t80_acr_slab_cold_outage`).
- Linux epoll blocking TCP accept samples a listener's readiness epoch before nonblocking `accept4`, and the UDP receives (single, batch and GRO) sample the socket's epoch before their nonblocking receive. Each retries if a linked peer consumed the edge and took only some of the work, instead of parking on a socket that stays readable, and neither adds syscalls when nobody contended.

**Linux `io_uring` readiness & completion I/O details:**

- **Ring setup:** On Linux x86-64 and AArch64, `ALIEN_ACR_IO_URING=1` allocates a 256-entry multishot ring per worker using `SINGLE_ISSUER | DEFER_TASKRUN` when supported (`ALIEN_ACR_IO_URING_DEFER=0` uses a cooperative ring; no `SQPOLL` threads). Workers drain ready CQEs directly and watch epoll for raw descriptors and nudges.
- **Stream completion I/O:** On `DEFER_TASKRUN` rings, connected reads use multishot `IORING_OP_RECV` over a provided buffer ring (FIFO-stashed, up to 64 KiB/read). Writes batch `IORING_OP_SEND`, trying `sendto` first for 4..64 KiB idle writes; retiring rings save stashed bytes on the handle.
- **Multishot TCP accept & batching:** After a loopback `F_MORE` probe, listeners drain their FIFO and try `accept4` before arming multishot `IORING_OP_ACCEPT` (pausing at 128 queued fds, rearming below 64). Combined submit-and-poll runs outside the shard lock (waits `<= 1 ms`).
- **Opt-in multishot UDP (`ALIEN_ACR_URING_UDP_MSHOT=1`):** Uses 256 x 68 KiB provided buffers per worker ring and fills parked batch buffers directly; excess datagrams enter a per-socket 64-slot FIFO (4,460,544 B virtual space, released via `MADV_DONTNEED` when empty) and cancel the shot until drained. Retiring rings transfer unread datagrams to the socket handle.
- **Opt-in zero-copy TCP send (`ALIEN_ACR_URING_SEND_ZC=1`):** Stages 16 KiB..1 MiB writes in separate slabs, holding each until `F_NOTIF` when `F_MORE` is set (quarantining unresolved slabs on teardown). Measure on a real NIC first; Linux `--acr --lib` uses epoll and never enables `io_uring`.
- **Fallback & probing:** Unavailable multishot rings fall back to one-shot rings (`NODROP`, `EXT_ARG`, `POLL_ADD`), then epoll; failed running rings migrate waiters to epoll. `acr-net-uring-probe` returns negative errno or a mask (`1` setup, `2` UDP multishot, `4` `SEND_ZC`); `acr-net-uring-shards` counts active rings. Epoll stays default. Windows has no `io_uring`: there they return `-38` (`ENOSYS`) and `0`, as on a Linux kernel without it.
- **Regression coverage:** [`t_w11c_uring_p3_udp_sendzc.aln`](../tests/acr/io_uring/t_w11c_uring_p3_udp_sendzc.aln) checks opt-in/kill switches, IPv4/IPv6 UDP ordering, concurrent batch readers, 32/64-datagram bursts, backpressure/RSS, cancellation/rebind, TCP wire integrity, retirement drains (counters `43`..`56`), and stalled-peer ring retirement on 1 and 4 workers.

## 5. Verification Results and Head-to-Head Benchmarks

### Test gates (`make test-acr`, `make test-acr-a64`)

- **x86-64 ([strict runner](../tests/acr/run-acr-tests.aln)):** **191 fixtures** (16 core, 78 library, and 97 strict fixtures across `-O1`/`-O2` x `W=1`/`W=4`) plus extra reactor, old-gen pool, TCP hazard-pin, QoS, parity, rejection, and scale checks.
- **AArch64 ([QEMU runner](../tests/acr/run-acr-a64-tests.aln)):** Dedicated QEMU user-mode matrix covering core, library, reactor, UDP-multishot/`SEND_ZC`, TCP hazard-pin, and grouped hook-rejection checks.
- **Reload, codec & slab-churn regressions ([`t_hunt_acr_w3`](../tests/acr/lifecycle/t_hunt_acr_w3.aln), both runners):** covers [`lib/acr_mods/acr_reload.aln`](../lib/acr_mods/acr_reload.aln) closures, bounded `grpc-format-timeout`, XAO/codec fuzzing, QoS/transfer edge cases, and slab TC churn under `--gc-size 65536`, `ALIEN_ACR_TC_CACHE=2`, `ALIEN_ACR_SIM_SEED`, and `ALIEN_ACR_SIM_TC_OOM=1` ([`SlabDetachment.lean`](../bench/verify/acr/SlabDetachment.lean)).
- **Lean 4 formal verification (`make verify-acr`, wired into `make verify`):**
  - Eight `Acr*Proof.lean` files make **98 claims** about decision rules of 8 protocols, over code extracted from the shipped
    `lib/acr_*.aln`: Raft votes, commits and log merges, HTTP/2 flow control, QUIC loss, congestion and packet numbers, CRDT
    register merges and the steps of the counter and set merges, restart intensity, session duality, request-line atoms
    and HTTP/3 frame types. For counters and sets it is not proved that the merge loop visits every entry, or that the
    tests around it pick the right map. The counter claims speak about counts, not about which replicas a map holds. The
    [gate](../bench/verify/app_bind/check-acr-extraction.aln) kills 96 planted faults. It also finds the callers of the
    proved functions and pins their text. That is an alarm for edits. Whether a caller acts on the answer is left to the
    [native tests](../bench/verify/acr/README.md#native-tests-of-the-callers). Each file lists the copies and effects it does
    not cover.
  - **19** hand-written models under [`bench/verify/acr/`](../bench/verify/acr/) prove **1,774 public (2,053 total)
    machine-checked theorems**. They do not detect regressions in shipped code:
    - Core & scheduling: `A64PreemptSafe.lean`, `ChaseLevDequeSafety.lean`, `PreemptSafe.lean`, `DirectHandoff.lean`, `SlabDetachment.lean`, `GcSemiSpaceSafety.lean`, `DirtyIoOffloadSafety.lean`, `LifecycleWave2Safety.lean`.
    - Protocols & networking: `AcrProtocols.lean`, `CrdtSec.lean`, `QuicH2Safety.lean`, `RaftSafety.lean`, `RaftWalMembershipSafety.lean`, `SessionSafety.lean`, `UringPbufSafety.lean`, `UringSendZcSafety.lean`.
    - Pruning, pools & HTTP/3: `TemplateDeltaLaneSafety.lean`, `TreeShakePoolSafety.lean`, `AdaptiveNurseryEpollH3Safety.lean`.
  - `ChaseLevDequeSafety.lean` verifies an atomic-step SC transition model of the per-worker 256-slot Split
    Chase-Lev work-stealing deque (`CL_TOP <= CL_SPLIT <= CL_BOT`), locked overflow FIFO spill/drain
    conservation, zero duplicate pops/steals under stalled thief snapshots, exact sequential deque
    linearizability, owner `cachedTop` fast-empty soundness, both unconditional and napper-gated Dekker
    publish-on-idle-sleeper wakeup protocols (including departing-prober `CL_TOP < CL_SPLIT` rescue and
    `ran == 0` consumed-wake pass-on), and mutated-transition negative controls (`MutBatchCas2Step`,
    `MutNoFenceReclaimStep`, `MutDropOnFullStep`, `MutDekNoFenceStep`, `MutNapperNoClScanStep`);
    hardware x86-64 and AArch64 barriers are verified separately via `objdump`.
  - `LifecycleWave2Safety.lean` (39 public theorems, `design-spec`) verifies the Issue #7 lifecycle
    guarantees: atomic spawn-link leaves no orphan after a parent crash and resolves every linked child by
    exit reason and trap flag, the dead-watcher sweep bounds monitor registrations at amortized O(1) and
    descriptor-keyed registrations never alias a reused id, stale-incarnation pids are never delivered, the
    packed (epoch, id) allocator with check-and-insert publication keeps live ids distinct across wraps and
    in-flight spawns, and node overflow is isolated per actor without consuming the connection byte budget.
    Each part has a negative control that reproduces the old defect.
  - `TemplateDeltaLaneSafety.lean` verifies the template-delta codec, class-hint non-ratchet, Dekker wakeups, and bounded `ALIEN_ACR_MAX_MBOX` accounting across the fan-in lane and `act+224` private batch. Its 4,096-word lane bound assumes that every spill finds its mailbox pages; after a failed one a green lane holds at most 8,192 words, which `t79_acr_glane_page_oom` tests.
  - `TreeShakePoolSafety.lean` verifies compile-time subsystem pruning bisimulation across 14 `acr-no-reactor` and 4 `acr-no-node` sites, open-world descriptor safety, HTTP pool network partitioning (`FixedHash` collision bounds over `tlsScopeHashInputs`/`dialHashInputs`), ticket-strip isolation, and lease conservation.
  - `AdaptiveNurseryEpollH3Safety.lean` verifies adaptive slab nursery growth, `TC+122904` park-evacuation suppression, Linux `EPOLLET` shared-listener readiness-epoch zero-lost-wakeup, and HTTP/3 streaming byte-cap enforcement (`261`/`264`/`262` precedence over `268`, GREASE bounding, RFC 9000 FIN abort, and zero-`MAX_STREAM_DATA` drain).

These counts list configured checks (grouped checks count once; host-dependent skips are reported separately). See the [ACR Lean verification README](../bench/verify/acr/README.md) for per-file theorem counts.

### Linux completion I/O bakeoff (`W=4`)

[The loopback harness](../bench/acr/uring_bakeoff.aln) checks responses from server and load-generator actors in one `--acr -O2` binary across five configurations: `epoll` (`ALIEN_ACR_IO_URING=0`), `Base io_uring` (`ACCEPT=0, BATCH=0`), `Accept-only` (`1/0`), `Batch-only` (`0/1`), and `Accept + Batch` (`1/1`).

Measured on Linux 6.16.1 (AMD EPYC Genoa) pinned to five physical cores on one NUMA node (`W=4`, 11 rotated untraced rounds, warmups excluded, all 220 runs `>= 1.254 s`). Each throughput value is **median req/s (sample CoV)**:

- **`http` (64 x 10,000, 80 warmups/client, shortest 1.254 s):**
  - **epoll:** 439,144 (5.3%)
  - **Base io_uring:** 459,485 (6.6%)
  - **Accept-only:** 463,419 (7.1%)
  - **Batch-only:** 477,804 (8.0%)
  - **Accept + Batch:** 481,647 (5.9%)
- **`http-fresh` (32 x 2,400, 24 warmups/client, shortest 1.885 s):**
  - **epoll:** 33,591 (20.1%)
  - **Base io_uring:** 27,646 (11.6%)
  - **Accept-only:** 29,340 (8.2%)
  - **Batch-only:** 29,588 (14.0%)
  - **Accept + Batch:** 28,399 (9.2%)
- **`echo256` (16 x 500, 5 warmups/client, shortest 1.793 s):**
  - **epoll:** 3,855 (12.2%)
  - **Base io_uring:** 3,199 (20.9%)
  - **Accept-only:** 3,059 (14.7%)
  - **Batch-only:** 3,141 (8.6%)
  - **Accept + Batch:** 2,859 (11.3%)
- **`echo1024` (8 x 320, 4 warmups/client, shortest 2.416 s):**
  - **epoll:** 829 (14.7%)
  - **Base io_uring:** 720 (8.9%)
  - **Accept-only:** 739 (13.6%)
  - **Batch-only:** 814 (17.3%)
  - **Accept + Batch:** 691 (11.2%)

Within-round paired ratios (**median ratio, wins/11**, higher favors numerator):

- **`http`:**
  - **Accept-only / Base io_uring:** 1.010x (6/11)
  - **Batch-only / Base io_uring:** 1.018x (7/11)
  - **Accept + Batch / Accept-only:** 1.005x (7/11)
  - **Accept + Batch / Base io_uring:** 1.006x (6/11)
  - **Accept + Batch / epoll:** 1.087x (10/11)
- **`http-fresh`:**
  - **Accept-only / Base io_uring:** 1.040x (8/11)
  - **Batch-only / Base io_uring:** 1.059x (7/11)
  - **Accept + Batch / Accept-only:** 1.015x (6/11)
  - **Accept + Batch / Base io_uring:** 1.016x (6/11)
  - **Accept + Batch / epoll:** 0.821x (2/11)
- **`echo256`:**
  - **Accept-only / Base io_uring:** 0.973x (4/11)
  - **Batch-only / Base io_uring:** 0.982x (4/11)
  - **Accept + Batch / Accept-only:** 0.970x (3/11)
  - **Accept + Batch / Base io_uring:** 0.948x (4/11)
  - **Accept + Batch / epoll:** 0.778x (0/11)
- **`echo1024`:**
  - **Accept-only / Base io_uring:** 1.028x (6/11)
  - **Batch-only / Base io_uring:** 1.057x (6/11)
  - **Accept + Batch / Accept-only:** 1.035x (7/11)
  - **Accept + Batch / Base io_uring:** 0.990x (5/11)
  - **Accept + Batch / epoll:** 0.859x (2/11)

`Accept + Batch` beats `epoll` in 10 of 11 keep-alive HTTP rounds (`1.087x`), while `epoll` leads on fresh HTTP and both large-echo workloads. Because `BATCH` shows mixed gains and regresses `echo256` alongside multishot `ACCEPT`, `epoll` stays the overall default and `ALIEN_ACR_URING_BATCH=1` stays opt-in.

In a separate `strace -f -c` sample of `echo256 16 64 0`, `Accept + Batch` issued 4,508 `sendto` and 161 `recvfrom` syscalls vs 5,121 and 10,379 on `epoll`.

To reproduce a cell on five distinct cores:

```sh
build/alien --acr -O2 --lib-dir lib --file bench/acr/uring_bakeoff.aln --bin "$SCRATCH/uring-bakeoff"
ALIEN_ACR_WORKERS=4 ALIEN_ACR_IO_URING=1 ALIEN_ACR_URING_ACCEPT=1 ALIEN_ACR_URING_BATCH=1 \
  timeout -k 5 90 taskset -c "$CPUS" "$SCRATCH/uring-bakeoff" -- http 64 10000 80
```

### UDP multishot & zero-copy send loopback bakeoff (`W=4`)

Using the same five-core NUMA affinity and 11 rotated rounds (`ALIEN_ACR_IO_URING=1`, `ACCEPT=1`, `BATCH=1` for the `io_uring` arms; `IO_URING=0` for `epoll`), this bakeoff compares `epoll`, `io_uring` default (both opt-ins off), `+ SEND_ZC`, `+ UDP multishot`, and `+ both`. Rates are medians (sample CoV) in req/s (HTTP/TCP) or 16-datagram bursts/s (UDP):

- **`http` (64 x 10,000, 80 warmups/client):**
  - **epoll:** 385,951 (4.7%)
  - **io_uring default:** 406,560 (7.8%)
  - **+ SEND_ZC:** 394,332 (9.1%)
  - **+ UDP multishot:** 424,190 (5.8%)
  - **+ both:** 407,103 (5.8%)
- **`echo64` (16 x 800, 5 warmups/client):**
  - **epoll:** 18,365 (5.9%)
  - **io_uring default:** 15,814 (4.6%)
  - **+ SEND_ZC:** 13,261 (4.7%)
  - **+ UDP multishot:** 15,711 (3.7%)
  - **+ both:** 13,431 (2.9%)
- **`echo256` (16 x 240, 5 warmups/client):**
  - **epoll:** 4,264 (3.7%)
  - **io_uring default:** 3,731 (4.3%)
  - **+ SEND_ZC:** 3,499 (1.9%)
  - **+ UDP multishot:** 3,761 (3.2%)
  - **+ both:** 3,467 (4.0%)
- **`udp_mshot` (16 x 1,000, 5 warmups/client):**
  - **epoll:** 17,510 (13.6%)
  - **io_uring default:** 17,853 (2.7%)
  - **+ SEND_ZC:** 17,928 (14.4%)
  - **+ UDP multishot:** 15,017 (5.1%)
  - **+ both:** 15,055 (15.3%)

Within-round paired ratios (**median ratio, wins/11**):

- **`http`:**
  - **io_uring default / epoll:** 1.055x (8/11)
  - **SEND_ZC / default:** 1.012x (8/11)
  - **UDP multishot / default:** 0.992x (5/11)
  - **Both / default:** 0.989x (5/11)
- **`echo64`:**
  - **io_uring default / epoll:** 0.861x (0/11)
  - **SEND_ZC / default:** 0.852x (0/11)
  - **UDP multishot / default:** 1.003x (6/11)
  - **Both / default:** 0.858x (0/11)
- **`echo256`:**
  - **io_uring default / epoll:** 0.871x (0/11)
  - **SEND_ZC / default:** 0.945x (2/11)
  - **UDP multishot / default:** 1.019x (8/11)
  - **Both / default:** 0.956x (1/11)
- **`udp_mshot`:**
  - **io_uring default / epoll:** 0.979x (5/11)
  - **SEND_ZC / default:** 1.043x (8/11)
  - **UDP multishot / default:** 0.845x (0/11)
  - **Both / default:** 0.845x (4/11)

- **Takeaways for `SEND_ZC`:** On loopback, the kernel usually copies anyway (119 of 131 notifications marked copied in a `-O2` four-worker sample) while charging for both send and notification CQEs. Keep `ALIEN_ACR_URING_SEND_ZC=1` opt-in for real NIC workloads.
- **Takeaways for UDP multishot:** A `strace -f -c` sample of `udp_mshot 16 160 5` cut `recvmmsg` calls from 11,425 to 0 (with 2,403 vs 1,755 `io_uring_enter` calls), but individual CQE and buffer-recycling overhead left loopback 15.5% slower by paired median (`0.845x`). `ALIEN_ACR_URING_UDP_MSHOT=1` therefore stays opt-in.

### Six-language concurrency and HTTP/1.1 benchmark

The [concurrency runner](../bench/acr/conc_bench/run_conc_bench.aln) checks all 252 samples across seven rounds (`W=4`). The six arms and shared HTTP client inherit the same 16-CPU mask. The [results JSON](../bench/acr/conc_bench/results.json) stores one elapsed-time median run per cell.

- **Ping-pong:** **51.92 ns/hop** (**2.97x** Go).
- **1,000-actor ring:** **101.21 ns/hop** (**1.73x** Go).
- **50,000-actor fan-out:** **32.51 ms** wall time (**2.99x** Go).
- **Fan-out memory:** **0.69 KiB/actor** (**4.08x** less peak RSS than Go).
- **Actor churn:** **0.42 us/actor** (**1.54x** Node.js by elapsed time; **1.91x** Go).
- **HTTP/1.1 keep-alive (`http_ka`):** **608,451.6 req/s** (**#1**: **1.10x** C `epoll` `551,078.5`, **1.98x** Rust `std` `306,697.2` [inflated by a noisy `35.2 ms` `max_us` outlier on Rust's median sample; representative Alien/Rust ratio is **1.30x** in prior and scattered captures to **1.45x** in a 15-round interleaved check], **2.77x** Erlang `219,650.3`, **2.94x** Go `206,951.1`).
- **HTTP/1.1 unique request IDs (`http_ka_varied`):** **589,777.6 req/s** (**#1**: **1.17x** C `epoll` `502,941.1`, **1.33x** Rust `std` `443,946.0`, **2.84x** Erlang `207,327.1`, **2.91x** Go `202,794.3`; single median sample stored per cell; see [methodology](../bench/acr/conc_bench/README.md) for two-block vs single-block 8-CPU affinity details).

### Protocol and actor scale benchmark

The [protocol scorecard](../bench/acr/proto_bench/README.md) records **155 checksum-verified samples** across ten default workloads and 31 implemented cells with zero failures or skips (default `epoll` backend):

- **HTTPS keep-alive:** **342,627.78 req/s** (**1.66x** Go), p99 **361.18 us** (**3.80x** lower than Go).
- **HTTPS server peak RSS:** **13,328 KiB** (**-17.6%** lower than Go's **16,184 KiB**).
- **Fresh TLS 1.3 handshakes:** **5,500.79 req/s** (**1.33x** Go), **12,624 KiB** peak RSS (**-15.2%** lower than Go).
- **TLS 1.3 resumption (`https-psk`):** **7,603.21 req/s** (**1.58x** Go `4,801.06 req/s`, **7.15x** Node.js), p99 **768.24 us** (**2.06x** lower than Go), **12,328 KiB** peak RSS (**-16.5%** lower than Go `14,764 KiB`). Rates include native client overhead.
- **gRPC over TLS:** **166,707.14 calls/s** (**1.75x** Go), **11,612 KiB** peak RSS (**-27.6%** lower than Go).
- **gRPC over h2c:** **212,718.31 calls/s** (**2.40x** Go), **11,784 KiB** peak RSS (**-23.2%** lower than Go).
- **Raft consensus (in-process):** **135,967.91 commits/s** (**1.43x** Go `94,872.99`, **1.61x** Erlang `84,541.94`) at **5,280 KiB** peak RSS (**2.78x** less than Go `14,664 KiB`, **12.1x** less than Erlang `63,760 KiB`).
- **Actor scale, total wall time vs Node.js:**
  - **100k:** **93.28 ms** (**1.86x** faster than Node.js, **1.70x** Go).
  - **250k:** **207.31 ms** (**1.89x** faster than Node.js, **2.04x** Go).
  - **500k:** **399.69 ms** (**2.00x** faster than Node.js, **2.18x** Go).
- **Actor scale, peak memory vs Node.js:**
  - **100k:** **0.66 KiB/actor** (**3.40x** less than Node.js, **4.45x** Go).
  - **250k:** **0.62 KiB/actor** (**2.87x** less than Node.js, **4.65x** Go).
  - **500k:** **0.57 KiB/actor** (**2.45x** less than Node.js, **5.04x** Go).
- **HTTP/3 loopback (Alien-only, unranked):**
  - **30,589.48 GETs/s**.
  - **9,331.39** 8 KiB echoes/s.

The shared TLS client offers hybrid `X25519MLKEM768` and `X25519` shares (HTTPS/gRPC probes negotiate ChaCha20-Poly1305 on Alien/Go and AES-256-GCM on Node.js); these are stack-default results rather than cipher-matched ablations.

### Head-to-head ACR vs. Stock OS-Thread Benchmark (`make bench-acr`, Linux x86-64, `-O2`)

Single-run Linux x86-64 measurements on AMD EPYC Genoa (not pass thresholds; wall time includes process startup, while primary metrics time inside the workload). The separate [HTTP benchmark](../bench/acr/acr_http_bench.aln) uses a different load and has no stock baseline:

- **`pingpong 50000`:**
  - **Metric:** ns/hop (wall ms)
  - **Stock OS threads:** 6,666 (669)
  - **ACR configuration and result:** `W=1`: **71** (10); `W=4`: **70** (10)
- **`pingpong 50000` (`FSGSBASE`):**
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

`--acr --lib` builds a relocatable library object for `x86-64-linux`, `aarch64-linux`, `aarch64-linux-android`, `x86-64-linux-android`, `aarch64-apple-darwin`, `aarch64-apple-ios`, and `aarch64-apple-ios-sim` (iOS objects are always libraries).

Linux libraries use the Android pthread/epoll runtime (Bionic-compatible `pthread_create`, raw `epoll`, no raw `clone`, `%gs`, or `TPIDR_EL0` writes; `!exec` and `!jit` denied). Apple libraries use `kqueue` (`EVFILT_USER` wakeup) and `libSystem` pthreads. `--lib-prefix`, `--emit-header`, and `--emit-modulemap` work as for stock objects:

```bash
build/alien --acr --lib --lib-dir lib --lib-prefix m4_ --target aarch64-apple-ios --file app.aln \
  --out-obj app.o --emit-header app.h --emit-modulemap module.modulemap
```

Every library scheduler worker, reactor, dirty-I/O, and control thread is a joinable pthread tracked in a bounded thread table, and allocator chunks are tracked in a ledger. `<pfx>alien_lib_shutdown()`:

1. Fails closed with `-1` (`EBUSY`) while a host thread remains attached (call `<pfx>alien_lib_thread_detach()` first), while a `node-listen` listener or node peer exists, or while green actors remain alive after a ~2 s drain.
2. Raises the stop flag, wakes idle threads (futex, eventfd, or `NOTE_TRIGGER`), waits for exit, and `pthread_join`s each thread.
3. Closes reactor/wakeup fds and open ACR sockets, unmaps shards, fd tables, worker arrays, timer heaps, actor tables, and ledger chunks, and resets ACR globals.
4. Runs stock teardown and returns `0` so the host may `dlclose()` the library (reloading starts clean; calling `<pfx>alien_lib_init()` without unloading fails closed). Any thread failing to stop within ~5 s returns `-1` and blocks new attaches.

**C++ exceptions (AArch64):** when a C++ function called from Alien throws, the host can catch the exception after it leaves the export or `ffi-callback`. Each one it leaves restores the calling thread's state, so further calls, GC, thread detach and shutdown work as usual. As after an Alien trap, a handle that is still taken (`ffi-handle-take`) is poisoned. Four limits apply:

- `unwind-protect` and `defer` cleanups do not run for the discarded Alien frames.
- A throw inside an actor, or from a top-level form during init, still ends in `std::terminate`.
- x86-64 `--acr --lib` objects have no unwind tables, so there every such throw ends in `std::terminate`.
- Throws are tested on Linux only. The macOS, iOS and simulator objects have the same tables, and `ld64.lld` links them.

The tables add 29 KiB to a small library, about 14% of its loaded size. [`acr_lib_throw_test.aln`](../tests/multi_target/lib_objects/acr_lib_throw_test.aln) covers this.

Executables and non-library objects tree-shake this shutdown code out completely. [`tests/multi_target/lib_objects/acr_lib_mobile_test.aln`](../tests/multi_target/lib_objects/acr_lib_mobile_test.aln) verifies 3 `dlopen`/`dlclose` cycles on x86-64 Linux (zero leaked threads, fds, or bytes under `strace`), static Bionic runs on both Android ISAs, and Mach-O audits on all three Apple targets.

See [Section 4](#4-cli-flags-and-runtime-configuration-knobs) for `--acr` CLI flags, fail-closed combinations, and `ALIEN_ACR_*` runtime environment variables.

## 6. Native Windows x64 (`x86-64-pc-windows-msvc`)

ACR builds Windows x64 console programs as COFF objects, cross-compiled from Linux or macOS, because native Windows host packages aren't shipped yet. The [Windows guide](windows.md) owns the build and link recipes for both runtimes, the features that work, the calls the compiler rejects and how real Windows testing differs from Wine. This section keeps the runtime's internals.

Stock Windows executables run spawned actors on native threads. Use ACR for links, `acr_net` sockets and parallel forms that spread work across threads. The compiler also checks an ACR program's calls while it builds the object ([`xa-acr-coff-check-refs`](../src/acr/xa_acr_compile.aln)), so an unwired call such as a Unix socket or many descriptor operations stops the build.

### Runtime Architecture & Contracts

- **Scheduling & Context Switching:** Green actors run on Windows Fibers (`CreateFiberEx` / `SwitchToFiber`) managed by Win32 worker threads synchronized with `WaitOnAddress` / `WakeByAddressSingle` (`synchronization.lib`). Scheduler and actor TCs use a dedicated `VirtualAlloc` ownership ledger (`TC+130816`) and per-slab 4 KiB message/future freelists so `VirtualFree(..., 0, MEM_RELEASE)` never frees an interior sub-allocation.
- **CET Hardware Shadow-Stack Compatibility:** Nonlocal exits (`error`, `return-val`, forced actor termination) never rewrite `RIP`/`RSP` across frames. Instead, escapes propagate through ordinary returns using a per-TC pending escape record (`TC+123008`), verified across the whole COFF image before emission (`xa-acr-win-esc-verify`).
- **Bounded Forced Cleanup & Shutdown:** Forced actor termination runs user `unwind-protect` / `defer` cleanups within a bounded budget (4,096 reduction decrements and 100 ms wall clock), skips remaining user cleanups if exceeded, and drains runtime-owned sockets and futures before reaping. Process exit drains runtime threads within a 5-second bound.
- **I/O & Networking:** Blocking file I/O and console output (`print`, `print-err`) run on a dedicated dirty-I/O worker pool with line-atomic console serialization. TCP/UDP networking runs on a native Winsock2 reactor driven by `WSAEventSelect` and Windows thread-pool waits. UDP batches (`udp-recv-batch`, `udp-send-batch`) make one call per datagram, and UDP segmentation offload reports itself as unsupported, so QUIC falls back to plain batches. On Windows, `acr-dns-resolve` uses a local-only resolver (IPv4/IPv6 literals and `localhost`; other hostnames return `nil`), and `acr-net-splice` always returns `nil`, as on Apple, so relay with `acr-tcp-read` and `acr-tcp-write` instead.
- **Listening Ports Are Exclusive:** Windows has no `SO_REUSEPORT`. A socket that sets `SO_REUSEADDR` can be taken over at its exact address by another socket that sets it too, while a plain socket doesn't share an exact address under enhanced socket security. A plain wildcard listener still gives its specific addresses to another socket of the same account, so every Alien listener binds with `SO_EXCLUSIVEADDRUSE` and never sets `SO_REUSEADDR`. This protects the port on every address that overlaps the listener's: the same address, or any address that a listener on all addresses covers. Other addresses can still use the same port number, for example `::1` next to `127.0.0.1`.
    - `acr-tcp-listen-reuseport` and `acr-tcp6-listen-reuseport` return a working listener for the first caller and `nil` for every later one on the same port at an overlapping address, in this process or another.
    - `acr-http-start` with `:reuseport t` opens one listener per acceptor, so it starts with one acceptor and returns `nil`, leaving no port bound, with more. A loopback server (`port >= 0`) has four acceptors by default, so there `:reuseport t` returns `nil` unless you also pass `:acceptors 1`. A server on all addresses (negative `port`) has one by default and starts.
    - To accept in parallel, omit `:reuseport`: up to 16 acceptors then share one listener.
- **Sharded ETS:** [Sharded ETS](#isolation-scheduling-work-stealing-pooling-and-fault-tolerance) tables, string and packed integer, run on Windows. As on Linux, a shard's reply to a client with a full mailbox is dropped instead of raising in the shard.
- **File transfers:** `acr-net-sendfile` and its head and status variants keep the Linux contract, including offsets, counts, a file that shrinks while it goes out, one deadline for the whole transfer, and cancellation when the actor is killed. `TransmitFile` wants an overlapped handle or a completion port, while every socket here is readiness driven and parks its actor on an operation record, so the runtime alternates the lanes it already has instead: a dirty file worker opens and checks the file and reads at most 256 KiB at a time, and the reactor sends each buffer as an ordinary write. Memory stays bounded and no scheduler thread makes a file system call, at the cost of one copy through that buffer and one file job per 256 KiB. The file handle is private to the transfer: it takes none of the 4,096 `fd-open` slots, and the worker that reads the last byte closes it. The deadline also ends a wait for the file lane, including a retry while its 1,024-job queue is full; the worker then finishes and cleans up alone. The same holds before the first file worker exists: a transfer starts one and parks only its own actor until it is up, so a slow thread start holds no scheduler. A zero timeout never waits for the socket or for a place in that queue, but does let an accepted file job finish, and gives the first worker of the process one second to start. After that it answers `-1`, also when the worker comes up late. The socket is held per piece, so give one response one writer. The actor's active-wait slot holds one operation at a time, which is exactly why the lanes alternate rather than overlap. A half-close works too, while `acr-net-splice` answers `nil` and the io_uring probe answers `-38`, since Windows has neither. This is what lets an AlienWeb server with static assets build and run on Windows; its acceptors share one exclusive listener there.
- **Current Builtin Limits on Windows x64 ACR:** `extern-c`, raw-pointer `ffi-*` forms, distributed `node-listen` (a `make-pid` address with a nonzero node other than this one therefore always behaves as an unreachable node; node 0 still names a local actor), and `shm-ring-call` are not yet wired on Windows x64 ACR (programs calling them fail to compile rather than silently misbehaving).
- **Supported CLI Flags:** `--acr` on `x86-64-pc-windows-msvc` (`win64`) accepts `--file`, `--out-obj`, `--link-exe`, `--gc-size`, `--strict-types`, `--fp-contract=fast|off`, `--caps all` (default), `--opt-notes` (`--out-obj` only, reporting `route=acr-x64`), and `-O1`/`-O2`. Unsupported combinations (`--lib`, `--link-shared`, `--link-staticlib`, `--bin`, `--out-elf`, `--hidden`, `--freestanding`, `--otel`, `--lib-prefix`, `--emit-header`, `--emit-modulemap`, `--strict-c-abi`, `--lib-shared-rt`, `--function-sections`, `--no-shake`, `--verify-ir`, `--verify-ir-tv-dir`, `--gc-stats`, `--caps` other than `all`, `--check-contracts`, `--no-typecheck`, `--acr-coop`, `--acr-rt-qos`, `--acr-workers`, `--no-actor-fastpath`, `-g`, `-O0`, `-Os`, `--run`) fail closed at argument validation, and so does every option that would have no effect on the build, such as `--args`, `--file-arg`, `--bench`, `--workers` or `--timeout-ms`. `--link-lib` and `--link-dir` need `--link-exe`.

### Standard Input and Hash Builtins

- SHA-256, HMAC-SHA256, HKDF-SHA256-Expand, SHA-1, HMAC-SHA1 and CRC32C use the portable software implementations, because the Win64 runtime omits the SysV SHA-NI and SSE4.2 leaves. This covers `sha256`, `hmac-sha256`, `bytes-sha256-*`, `bytes-hmac-sha256-*`, `bytes-hkdf-sha256-*`, `bytes-sha1`, `bytes-hmac-sha1`, `crc32c-str`, `crc32c-u8-vec` and `bytes-crc32c`. Raw-pointer `ffi-*` forms remain unsupported.
- `read-line` uses the dirty I/O pool and serializes access to standard input. As on Linux, it strips LF or CRLF, returns a final unterminated line without a trailing CR, and returns `nil` at EOF. Empty lines return `""`. A missing, invalid, write-only or directory standard input also reads as `nil`. Empty messages on a message-mode pipe are skipped. The line limit is 16 MiB; after a longer line, every later read raises the same error.
- Killing a parked reader retracts queued jobs or detaches a running job without waiting for stdin. An already running `ReadFile` is not interrupted; the worker can consume and discard one line before the next reader proceeds. If the program exits while that read is still blocked, shutdown can take up to five seconds.

See [`docs/designs/compiler/alien-acr-win64-design.md`](designs/compiler/alien-acr-win64-design.md) for the complete Windows x64 ABI, CET verifier rules, and test matrix specification.
