# ACR: Alien Concurrent Runtime

[Docs Index](README.md) · [Concurrency Guide](concurrency-guide.md) · [Language Guide](language-guide.md) · [CLI & Tooling](cli-and-tooling.md) · [Compiler Internals](internals.md)

**ACR (Alien Concurrent Runtime)** is Alien's first-party, opt-in M:N preemptive green-actor runtime, invoked via `build/alien --acr` (or `--runtime=acr`) on both `--target x86-64-linux` (default) and `--target aarch64-linux`. Its preemptive reduction scheduling, isolated per-actor heaps, and link/supervisor fault-handling model are inspired by BEAM, while staying 100% native to Alien's compiler, portable AIR IR, and static zero-libc ELF64 toolchain.

For tutorials, runnable examples, and guidance on when to pick ACR vs. stock OS-thread actors or pure fork-join parallelism, see the **[Concurrency Guide](concurrency-guide.md)**.

## 1. Zero stock cost & repository layout

Stock Alien keeps its default OS-thread actor runtime completely unchanged. Default builds (`build/alien` without `--acr`) never invoke ACR codegen or runtime lowering and pay **zero runtime overhead**.

- **Compiler & runtime modules (`src/`, 11 of 29 `COMPILER_MODULES`)**: `src/xa_acr_driver.aln`, `src/xa_acr_x64_switch.aln`, `src/xa_acr_a64_switch.aln`, `src/xa_acr_links.aln`, `src/xa_acr_runtime.aln`, `src/xa_acr_dirty_io.aln`, `src/xa_acr_reactor.aln`, [`src/xa_acr_par.aln`](../src/xa_acr_par.aln), `src/xa_acr_pass.aln`, `src/xa_acr_compile.aln`, and `src/xa_acr_compile_a64.aln`.
- **Standard libraries (`lib/`)**:
  - `lib/acr_supervisor.aln` (`(import acr_supervisor)`): `link`, `unlink`, `trap-exit`, `exit-actor`, `start-supervisor`, `start-supervisor-opts` (`one-for-one`, `one-for-all`, `rest-for-one`, sliding restart-intensity windows `max-restarts` within `max-seconds`).
  - [`lib/acr_net.aln`](../lib/acr_net.aln) (`(import acr_net)`): TCP over IPv4/IPv6 (including `SO_REUSEPORT` multi-listener binding via `acr-tcp-listen-reuseport` / `acr-tcp6-listen-reuseport`), UDP over IPv4/IPv6, monotonic clock (`acr-monotonic-ns`), and DNS (A and AAAA queries).
  - [`lib/acr_http.aln`](../lib/acr_http.aln) (`(import acr_http)`): HTTP/1.1 client, keep-alive connection pool, and supervised server, unified HTTP/HTTPS routing, keep-alive, chunked output, and Server-Sent Events (SSE).
  - [`lib/acr_tls.aln`](../lib/acr_tls.aln) (`(import acr_tls)`): Zero-dependency pure-Alien RFC 8446 TLS 1.3 (`TLS_CHACHA20_POLY1305_SHA256`, `TLS_AES_128_GCM_SHA256`, X25519 and ECDHE P-256, ALPN, mutual TLS / client certificates, HKDF-SHA256, SHA-512, Ed25519, ECDSA-P256, RSA-PSS/PKCS1v15-SHA256, full X.509 v3 chain + PEM CA bundle validation with RFC 6125 SNI, typed DNS/IP SANs, leaf/intermediate EKU & NamedBitList `keyUsage`, fail-closed `NameConstraints`, structural SPKI key pinning, OpenSSL 3.x interop) and HTTPS client/server. It handles `KeyUpdate` in both directions (`acr-tls-key-update` starts one), answers a ClientHello without an X25519 share with one HelloRetryRequest, and signs with constant-time fixed-window Ed25519 scalar multiplication. A `timeout-ms` bounds the whole handshake or `acr-tls-read` call, not each record. The HTTPS server closes the socket of any handler that crashes, rejects CR/LF in request lines and response headers, and caps header blocks at 64 KiB.
  - [`lib/acr_ws.aln`](../lib/acr_ws.aln) (`(import acr_ws)`): Zero-dependency pure-Alien RFC 6455 WebSocket (`ws://` and TLS `wss://`) client and server (framing, masking, fragmentation, UTF-8 validation, SHA-1/Base64 upgrade handshake, ping/pong/close lifecycle, pub-sub).
  - [`lib/acr_cluster.aln`](../lib/acr_cluster.aln) (`(import acr_cluster)`): Distributed ACR v2 with location-transparent remote `monitor`/`demonitor`, `:DOWN :noconnection` on peer disconnect, cluster named process registry, and TLS 1.3 node bridge.
  - [`lib/acr_otp.aln`](../lib/acr_otp.aln) (`(import acr_otp)`): OTP behaviors (`GenServer`, `GenStateMachine`, timers, call/cast correlation).
  - [`lib/acr_ets.aln`](../lib/acr_ets.aln) (`(import acr_ets)`): Actor-backed ETS tables (`set`, `ordered-set`, `bag`, `duplicate-bag`, public/protected/private access).
  - [`lib/acr_raft.aln`](../lib/acr_raft.aln) (`(import acr_raft)`): Pure-Alien Raft consensus key-value cluster (Figure 8 commit safety, leader no-op, ReadIndex linearizable reads, snapshots/compaction, transport chaos & partitions).
  - [`lib/acr_crdt.aln`](../lib/acr_crdt.aln) & [`lib/acr_swim.aln`](../lib/acr_swim.aln): State-based CRDTs (`GCounter`, `PNCounter`, `LWWRegister`, wire-closed `ORSet`, `MVRegister`, canonical wire codecs) and SWIM failure detection with incarnation refutation and anti-entropy CRDT gossip.
- **Tests, formal proofs & benchmarks**:
  - `tests/acr/` (`make test-acr`, `make test-acr-a64`, `tests/acr/run-acr-tests.aln`, `tests/acr/t_perf_acr_compile.aln`, `tests/acr/run-acr-a64-tests.aln`).
  - [`bench/verify/acr/`](../bench/verify/acr/README.md) (`make verify-acr`, wired into `make verify`): 198 kernel-checked Lean 4 theorems across [`AcrProtocols.lean`](../bench/verify/acr/AcrProtocols.lean) (28), [`RaftSafety.lean`](../bench/verify/acr/RaftSafety.lean) (46), [`CrdtSec.lean`](../bench/verify/acr/CrdtSec.lean) (90), and [`SessionSafety.lean`](../bench/verify/acr/SessionSafety.lean) (34) with 0 `sorry`, 0 custom axioms, and automated `#print axioms` auditing.
  - [`bench/acr/`](../bench/acr/): `make bench-acr` runs the [harness](../bench/acr/run_acr_bench.aln) against the [actor workloads](../bench/acr/acr_vs_stock.aln); [`bench/acr/conc_bench/`](../bench/acr/conc_bench/README.md) compares Alien ACR against Go, Erlang, Node.js, C, and Rust with zero external dependencies.
- **Parallel compilation & pre-lowering shaking**: ACR builds pre-shake unreachable optional runtime routines and static `.data` builtin-closure records (`xa-acr-shake-opt-bundle`) before live Alien-S v2 lowering, and parallelize both optional runtime compilation (`>= 16` routines) and user codegen (`>= 16` functions) via `pmap-vec` on x86-64 and AArch64.
- **Actor-free fast-path delegation**: The driver can delegate standalone x86-64 `--file` builds to stock compilation if the [`xac-acr-source-actor-free-p`](../tools/xa_cli.aln#L3693) sees no actor, import, parallelism, socket, or supported blocking-I/O markers (matched case-insensitively, because the reader folds symbol case). AArch64, `--acr-coop`, `--acr-workers`, and `--no-actor-fastpath` bypass delegation.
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

- **Isolated heaps & guarded stacks**: Each green actor receives a coalesced single-`mmap` region containing a private 64 KiB initial nursery (grows via stock `rt_gc_grow_for`), a 4 KiB remembered set, a 131,072-byte private TC, and a demand-paged guarded stack: `ALIEN_ACR_STACK_KB` (default 256 KiB) of usable stack above the soft stack-overflow trap at `TC+504`, plus a guard margin below it made of a 4 KiB `PROT_NONE` red-zone guard page, 256 KiB of headroom for the stock runtime's unguarded routines, and the largest frame any compiled user function claims (`acr_max_frame`, computed fail-closed on both x86-64 via `src/xa_acr_compile.aln` and AArch64 via `src/xa_acr_compile_a64.aln`), shared across both `spawn` (`src/xa_acr_runtime.aln`) and `future`/`pmap` (`src/xa_acr_par.aln`). In addition, `rt_w1d_eq_rec` enforces a stack floor loaded once per top-level comparison (`TC+504` on non-ACR stacks, and 16 KiB above the `PROT_NONE` guard page on ACR stacks), and `recv-match` compiles clause and `:after` bodies in true tail position (`t27_recv_match_tco`), so infinite actor loops never leak stack frames and deep recursion, deep `equal`, deep map keys, and large frames fail only their own actor cleanly instead of crashing the VM (`t15_small_stack_deep_equal`, `t16_guard_headroom`).
- **M:N scheduler, direct handoff & work-stealing**: `AcrWorker` OS threads (`ALIEN_ACR_WORKERS`, default `max(1, min(online CPUs, 4))`, range `1..64`) use power-of-two-choices spawn placement, per-worker `runnext` LIFO handoff (`AcrWorker+80`), direct actor-to-actor recv handoff (`rt_acr_try_recv_handoff` with Linux-style `rt_acr_finish_handoff` post-switch lock release via `AcrWorker+96`), a worker destination descriptor cache (`AcrWorker+104`/`+112`), acyclic locking (`actor.mbox_lock -> worker.lock`), intrusive active-timer compaction on every loop iteration, and non-blocking `cmpxchg` trylock work-stealing with Dekker idle-worker wakeups (`ALIEN_ACR_WORK_STEAL=1`) and adaptive idle spinning (`512` iterations) so idle workers wake immediately and rebalance CPU-bound actors without deadlock risk.
- **Zero-syscall actor resource pooling**: A bounded per-worker freelist (`ALIEN_ACR_POOL_CAP`, default 256) recycles the coalesced `(stack, TC, nursery, remset)` mapping with cross-worker stealing. Both x86-64 and AArch64 perform selective 888-byte live-slot TC clearing (`rt_acr_clear_tc`) off-stack before reuse instead of zeroing 128 KiB.
- **Actor descriptors & bounds**: ACR reuses 224-byte descriptors only after their last scheduler, lookup, or link reference drops. Local PIDs are never reused. `ALIEN_ACR_MAX_LIVE` and `ALIEN_ACR_MAX_MBOX` bound live actors and mailbox depth.
- **Distinct `ST_WAITING_IO` (state 5)**: Separates in-flight I/O parks from mailbox/exit wakes so incoming messages or exit signals cannot prematurely wake an actor while the dirty I/O pool or `epoll` reactor owns its request. Every I/O wait (reactor waiter `+56`, dirty job `+120`, future waiter node `+16`) loops on its own completion word, which the completer publishes with release only after it has stopped touching the waiter's stack memory (pinning the actor descriptor across the wake), and `rt_acr_park_wait_io` consumes `act.io_done` (`+216`) as a one-shot wake token, so a late wake from an earlier wait costs the next wait one spurious iteration instead of completing it. A forced exit (`exit-actor` with `'kill`, or a linked crash) lets a dirty file I/O job finish first, SIGKILLs and reaps the direct child of an in-flight dirty subprocess job (`sys-exec`, `proc-spawn`, `proc-write`, `proc-read-line`, `proc-wait`) without waiting on pipes a surviving grandchild still holds, and cancels a pending `epoll` reactor wait (the operation returns `nil`), so an actor parked with no timeout still exits promptly. Subprocesses stay in the caller's process group, so terminal job control and group signals (Ctrl-C, `timeout`) still reach them.
- **Crash isolation, links, and supervisors**: Uncaught errors, division by zero, OOM, and stack overflow unwind through `rt_acr_actor_catch`, reclaim heap memory, switch off-stack to the scheduler worker, unlink the actor, propagate links (`src/xa_acr_links.aln`), and deliver zero-GC `(down pid normal|error)` monitor notices. `lib/acr_supervisor.aln` exposes `link`, `unlink`, `trap-exit`, `exit-actor`, `start-supervisor`, and `start-supervisor-opts` supporting `one-for-one`, `one-for-all`, and `rest-for-one` restart strategies with monotonic sliding restart-intensity windows (`max-restarts` within `max-seconds`).

### Bounded dirty I/O pool & dedicated `epoll` reactor

ACR uses two I/O subsystems to park green actors waiting on supported kernel operations without blocking their scheduler workers:

- **Bounded dirty I/O thread pool ([`src/xa_acr_dirty_io.aln`](../src/xa_acr_dirty_io.aln))**: `ALIEN_ACR_DIRTY_WORKERS` OS threads offload file reads/writes, directory and metadata operations, `read-line`, `sys-exec`, and `proc-spawn`/`proc-write`/`proc-read-line`/`proc-wait`. Calls from green actors park in `ST_WAITING_IO`; the pool works with off-heap arguments, and the caller builds the result on its own heap. A slow operation can still occupy a dirty worker.
- **Sharded Linux `epoll` + `eventfd2` reactors ([`src/xa_acr_reactor.aln`](../src/xa_acr_reactor.aln))**: `ALIEN_ACR_REACTORS` dedicated OS threads (default `4`, range `1..16`, cache-line-aligned shards routed by `fd % nshards`) multiplex the eight `unix-*` builtins, TCP/UDP sockets for both address families (including `SO_REUSEPORT` multi-listener sockets), and distributed ACR v2 node transport. The socket handle table has 4,096 cache-line-separated slots, each with a 48-bit generation, protected by 8 lock stripes with lock-free CAS borrow/release (`rt_acr_tcp_fd_get`/`put`, reserving one ref at `>= 4294967294` for close) and O(1) per-fd waiter lookup; writes use `MSG_NOSIGNAL`. On both x86-64 (packed 12-byte `epoll_event`) and AArch64 (aligned 16-byte `epoll_event`), readiness uses `fd + 1` (tagged with a registration generation for persistent edge-triggered registrations) rather than a waiter pointer. Close retires the handle before canceling pending waiters across all shards and releasing the slot for reuse.

### Structured parallelism on green actors

`future`/`force`, `pmap`, `pmap-vec`, `pfold`, and `par-run` (the lowering target for `par-let`) use [ACR's parallel runtime](../src/xa_acr_par.aln) under `--acr`. This lets one program combine actors and structured parallelism on the same scheduler. `force` parks a green actor while its future is pending. ACR uses actor-local heaps and transfers results back; the stock `pmap` borrowed-input fast path does not describe the ACR implementation.

The `acr-http-request` client returns the final response after informational responses such as `103 Early Hints`. Response headers use lowercase names. A single `set-cookie` value is a string; repeated values are returned as a list of strings in wire order, without splitting commas inside a cookie. Pass a list under `Set-Cookie` to `acr-http-response` to emit separate cookie lines; an empty list emits none. The library writes its own message framing: handler or caller `Content-Length` and `Transfer-Encoding` fields are dropped (a handler `Content-Length` is kept only on `HEAD` and `304` responses), and a handler response with a `1xx` status closes the connection.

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

Scheduler settings are read at initialization by [`rt_acr_ensure_sched`](../src/xa_acr_runtime.aln#L1195). The dirty pool reads its own setting when the pool starts.

| Environment variable | Range | Default | Purpose |
|---|---|---|---|
| `ALIEN_ACR_WORKERS` | `1..64` | `max(1, min(online CPUs, 4))` | Scheduler OS worker threads |
| `ALIEN_ACR_BUDGET` | `1..100000000` | `2000` | Reductions per preemptive time slice |
| `ALIEN_ACR_STACK_KB` | `64..2048` | `256` | Usable demand-paged stack (KiB) per green actor above the overflow trap (the guard margin is mapped below it) |
| `ALIEN_ACR_MAX_LIVE` | `1..1000000` | `100000` | Maximum simultaneous live green actors |
| `ALIEN_ACR_MAX_MBOX` | `1..100000000` | `1000000` | Maximum queued messages per actor mailbox |
| `ALIEN_ACR_FSGSBASE` | `0..1` | `1` (auto) | Enable `wrgsbase` when kernel `HWCAP2_FSGSBASE` is present |
| `ALIEN_ACR_POOL_CAP` | `0..256` | `256` | Per-worker recycled `(stack, TC, nursery, remset)` freelist capacity |
| `ALIEN_ACR_WORK_STEAL` | `0..1` | `1` | Enable non-blocking `cmpxchg` work-stealing with Dekker idle-worker wakeup |
| `ALIEN_ACR_DIRTY_WORKERS` | `1..16` | `2` | Bounded dirty I/O worker pool size |
| `ALIEN_ACR_REACTORS` | `1..16` | `4` | Sharded `epoll` + `eventfd2` reactor OS threads (`fd % nshards`) |

## 5. Verification results and head-to-head benchmarks

### Test & formal verification gates (`make test-acr`, `make test-acr-a64`, `make verify-acr`)

- **x86-64 ([strict runner](../tests/acr/run-acr-tests.aln) + [`t_perf_acr_compile`](../tests/acr/t_perf_acr_compile.aln))**: Exercises `-O1`/`-O2` and `W=1`/`W=4` across `t15_small_stack_deep_equal`, `t16_guard_headroom`, `t_hunta64_guard_frame`, `xa-acr-selftest-all` (8/8), fairness ablation, work stealing, pooling, 10,000 live actors (`--scale-100k` selects 100,000), stock parity, fail-closed rejections, `recv-match` tail-call elimination (`t27_recv_match_tco`), distributed ACR v2 (`t20_acr_dist_nodes`, `t30_acr_dist_v2`, `t_hunt_acr_cluster`), pure-Alien TLS 1.3 + X.509 v3 CA/P256/RSA-PSS/AES-128-GCM/ALPN/mTLS (`t21_acr_tls_https`, `t28_acr_tls_ca_p256`, `t34_acr_tls_mtls_aesgcm`, `t_hunt2b_tls_*`, `t_hunt4c_x509_usage`), pure-Alien RFC 6455 WebSockets & WSS (`t29_acr_ws_https`, `t33_acr_otp_ets_wss`, `t_hunt3a_ws_close_code`), sharded epoll + `SO_REUSEPORT` + HTTP pool (`t32_acr_sharded_epoll`), OTP/ETS (`t33_acr_otp_ets_wss`), Raft KV (`t35_acr_raft_kv`), CRDTs & SWIM (`t40_acr_crdt_swim`), Wave-T7/T9A `--strict-types`, forced-exit reactor & subprocess dirty-I/O kill cancellation (`t_hunt2a_kill_*`, `t_hunt3b_kill_proc_read`), TCP handle refcount cap (`t_hunt3a_refcount_cap`), wake-token/TC lifetime stress (`t21_tc_lifetime_stress`, `t25_reactor_dio_handoff`), and pre-lowering shaking + parallel codegen (`t_perf_acr_compile`).
- **AArch64 ([QEMU runner](../tests/acr/run-acr-a64-tests.aln))**: Mirrors the x86-64 matrix under `qemu-aarch64` across supervision, sharded TCP/UDP/IPv6/DNS/Unix reactor I/O (`t32_acr_sharded_epoll`), structured parallelism, HTTP/SSE/HTTPS/WebSockets/WSS, OTP/ETS (`t33_acr_otp_ets_wss`), TLS 1.3 + X.509 v3 + AES-128-GCM/mTLS + OpenSSL interop (`t34_acr_tls_mtls_aesgcm`), Raft KV (`t35_acr_raft_kv`), CRDTs/SWIM (`t40_acr_crdt_swim`), Distributed ACR v2 (`t_hunt_acr_cluster`), `recv-match` TCO, subprocess dirty-I/O kill cancellation, and all regression fixtures.
- **Lean 4 formal proofs (`make verify-acr`, wired into `make verify`)**: **198 public theorems** kernel-checked with `lean -DwarningAsError=true` and `#print axioms` audit (0 `sorry`, 0 `sorryAx`, 0 custom axioms, 0 `opaque`) across [`bench/verify/acr/AcrProtocols.lean`](../bench/verify/acr/AcrProtocols.lean) (28), [`bench/verify/acr/RaftSafety.lean`](../bench/verify/acr/RaftSafety.lean) (46), [`bench/verify/acr/CrdtSec.lean`](../bench/verify/acr/CrdtSec.lean) (90), and [`bench/verify/acr/SessionSafety.lean`](../bench/verify/acr/SessionSafety.lean) (34).

### 5-Language Concurrency & HTTP/1.1 Benchmark (`bench/acr/conc_bench/`, `W=4`, `7f516d9`)

Zero external dependencies across all 5 languages (`Alien ACR -O2`, `Go 1.27.3`, `Erlang OTP 26`, `C gcc -O2` pthreads/4-worker `SO_REUSEPORT` `epoll`, `Rust 1.99.1 -O` std). Shared HTTP/1.1 load generator (`64` persistent clients x `200` reqs = `12,800` reqs), median of 3 runs, bit-exact checksum parity verified on every cell. See [`bench/acr/conc_bench/README.md`](../bench/acr/conc_bench/README.md) for methodology and raw JSON.

| Workload | Metric | Alien ACR | Go (`1.27.3`) | Erlang (`OTP-26`) | C (`pthreads`/`epoll`) | Rust (`std`) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| `pingpong` (100k rounds / 200k hops) | ns/hop (wall ms) | **111.53** (22.30 ms) | 275.43 (55.09 ms) | 384.75 (76.95 ms) | 9451.48 (1890.30 ms) | 10525.66 (2105.13 ms) |
| `ring` (N=1000, M=100 / 100k hops) | ns/hop (wall ms) | 462.56 (46.25 ms) | **418.17** (41.82 ms) | 538.99 (53.90 ms) | 26693.73 (2669.37 ms) | 30140.33 (3014.03 ms) |
| `fanout` (live barrier + sum 1..N) | wall ms / VmHWM (KB/actor) | 3913.99 ms / 1366512 KB (27.33 KB/act, N=50k) | **161.36 ms / 135604 KB** (2.71 KB/act, N=50k) | 401.33 ms / 194108 KB (3.88 KB/act, N=50k) | 77.46 ms / 5316 KB (N=1k OS-limit) | 108.43 ms / 5356 KB (N=1k OS-limit) |
| `churn` (N=10000, batch=64) | us/actor (wall ms) | 4.37 (43.77 ms) | **1.29** (12.85 ms) | 4.89 (48.92 ms) | 36.15 (361.53 ms) | 37.73 (377.31 ms) |
| `http_ka` (64x200 = 12,800 reqs) | req/s (p50 / p99 us) | 195799.7 (257.9 / 1943.0 us) | 96380.2 (487.0 / 2836.2 us) | 138212.8 (332.9 / 1072.2 us) | **334548.9** (151.1 / 503.2 us) | 260157.7 (**127.8** / **459.7 us**) |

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
