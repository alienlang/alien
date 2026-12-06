# AlienOS App API & SDK: Capability-Injected Two-Tier Application Interface

- **Status**: Approved v4.2 (unanimous APPROVE after four rounds of independent review by Opus, Codex and Neon; v4.1 folds in their LOW clarifications; v4.2 records the hardening from the post-implementation adversarial review)
- **Companion**: [`docs/ALIEN-OS-DESIGN.md`](ALIEN-OS-DESIGN.md) (Layer 0/1/2 architecture and the 15 Layer-0 syscalls) and [`examples/alien_os/README.md`](../examples/alien_os/README.md) (runnable prototype).
- **Scope**: the official programming interface for AlienOS applications (Tier 1), the system and driver interface (Tier 2), a portable reference microkernel, a capability-gated VFS, a stateful kernel-service ABI for multi-domain hosts, a host adapter, and three sample applications.
- **Invariants**: zero ambient authority; every SDK module except the host adapter compiles under `--caps none`; zero external dependencies; Wave R0 caps (every `lib/**/*.aln` file `<= 2,000` LOC, every function `<= 150` LOC, `max-waivers 0`); general-purpose open-source content only.

---

## 1. Goals, Non-Goals & Trust Model

### 1.1 Goals

1. **No ambient authority.** An application receives everything it may touch in one injected context. There is no global filesystem, environment, clock, console or network.
2. **Two tiers.** Tier 1 (`exp.os`) is the application API. Tier 2 (`exp.os_sys`) is the typed system and driver API over the 15 Layer-0 syscalls plus named service calls.
3. **Pluggable drivers.** The same unmodified application runs on (a) the portable reference microkernel `exp.os_ref` (pure; native and `wasm32-web`), (b) the AlienOS Layer-1 demo kernel in `examples/alien_os/` (pure; native and `wasm32-web`), and (c) the host adapter `exp.os_host` over a scoped host directory on Linux and macOS.
4. **Multi-domain hosts.** A stateful kernel service (`exp.os_service`) with a declarative boot manifest lets any multi-domain application suite describe its topology as data and drive the kernel through a bounded, retry-safe request ABI.

### 1.2 Non-Goals

POSIX compatibility, file descriptors, `fork`, signals, blocking I/O, and hardware isolation (Layer 0 MMU/IOMMU enforcement is tracked in [`docs/ALIEN-OS-DESIGN.md`](ALIEN-OS-DESIGN.md)).

### 1.3 Trust Model

| Party | Trusted for | Holds kernel state |
|---|---|---|
| Kernel driver (`exp.os_ref`, the demo driver) | All authorization decisions | Yes (it is the state) |
| Tier 1 scheduler (`os-run` in `exp.os`) | Executing app requests, the per-run handle registry, console capture | Yes, never exposed to the app |
| Launchers, service, host adapter, shell (Tier 2 callers) | Minting the initial grants they were configured with | Yes (explicitly threaded) |
| Broker host of the stateful service | Mapping callers (for example Web Workers) to domains, supplying fresh boot ids | No (opaque compartment, section 10) |
| Applications | Nothing | **Never** |

- **Applications never hold kernel state.** An app is a pure *program* that returns requests and continuations (section 4.1). The scheduler applies each request through the driver and feeds the result to the continuation. A continuation can capture old results (for example a moved frame handle) and submit them again; the kernel then answers `ERR_MOVED`. Because the app never holds a state value, it cannot fork, roll back, or replay kernel transitions.
- **Handles are registered names.** A handle is a value naming a kernel slot plus SDK attenuation (path, mask, fixed destination). The scheduler only accepts handles it issued in this run (launch grants and handles returned by earlier requests), compared by value. A handle constructed or modified by the app is rejected with `ERR_PERM` before reaching the driver; the driver then independently re-checks owner, liveness, epochs, generation, rights and prefix.
- **Pure Tier 2 callers can fork.** Code that threads kernel state explicitly (launchers, tests, the shell) is trusted system code. A forkable pure simulation is a feature there (deterministic replay, property tests); irreversible transitions are enforced only where one party owns the state, which is the scheduler for apps and the kernel compartment for the service.

---

## 2. Module Architecture

| Module | Tier | Caps | Role |
|---|---|---|---|
| [`lib/exp/os_sys.aln`](../lib/exp/os_sys.aln) | 2 | `none` | Rights, error codes, 52-bit counters, `Principal`, `OsDriver`, typed wrappers for the 15 syscalls and the service calls. |
| [`lib/exp/os.aln`](../lib/exp/os.aln) | 1 | `none` | Handles, `AppCtx`, `OsProg` programs, request constructors, sequencing macros, the scheduler `os-run`. |
| [`lib/exp/os_vfs.aln`](../lib/exp/os_vfs.aln) | driver | `none` | Strict canonicalizer, segment-exact scopes, immutable prefixes, CAS writes, quotas, list-only root. |
| [`lib/exp/os_ref.aln`](../lib/exp/os_ref.aln), [`lib/exp/os_ref_ipc.aln`](../lib/exp/os_ref_ipc.aln), [`lib/exp/os_ref_life.aln`](../lib/exp/os_ref_life.aln) | driver | `none` | Reference microkernel: manifest boot, principals, slots, one-shot caps, frames, direct and staged IPC, lifecycle, `framed_ro`, effects, trap dispatcher, launcher. |
| [`lib/exp/os_service.aln`](../lib/exp/os_service.aln) | service | `none` | Pure stateful dispatcher behind `os_k_boot` / `os_k_exec` / `os_k_read`, paginated snapshots. |
| [`lib/exp/os_host.aln`](../lib/exp/os_host.aln) | adapter | `!fs-ro !fs !try` | Loads a scoped host directory into the reference kernel, runs an app, commits its VFS writes back. |
| [`examples/alien_os/os_app_driver.aln`](../examples/alien_os/os_app_driver.aln) | driver | `none` | Trap binding for the AlienOS Layer-1 demo kernel (`os_kernel.aln`) and its launcher. |
| [`examples/alien_os/os_apps.aln`](../examples/alien_os/os_apps.aln) | apps | `none` | `app-cat`, `app-pipe`, `app-monitor`, importing only `exp.os` and `exp.str`. |

Dependencies (acyclic): `os_sys <- os <- apps`; `os_sys <- os_vfs <- os_ref <- os_ref_ipc <- os_ref_life`; `os_ref* <- os_service`; `os_ref* + os <- os_host`; `os_kernel + os_sys + os <- os_app_driver`.

The reference kernel keeps a private [capability index](../lib/exp/os_ref_index.aln) on live state. Derive quota checks, durable receive lookups, and selection of the oldest invalid unreserved slot no longer sort or scan the capability table. Revocation visits the affected slots and their descendants, and changing eviction eligibility can walk the ordered queue (at most 512 slots). The index is not part of service replies or diagnostic snapshots. Those snapshots are not kernel checkpoints. A low-level state without a matching index uses the original table checks.

---

## 3. Common Conventions (`exp.os_sys`)

### 3.1 Rights

`R=1` read, `W=2` write, `X=4` advance or arm, `S=8` IPC send, `V=16` IPC receive, `G=32` grant (derive), `K=64` revoke, `I=128` IRQ. Matches the demo kernel. A mask outside `0..255` is `ERR_ARG`.

### 3.2 Error Codes

Every failure string is `CODE: detail` with one registry code. `(os-err-code s)` returns the code. Drivers MUST map native messages onto the registry and MUST NOT emit other codes.

| Code | Meaning |
|---|---|
| `ERR_ARG` | Malformed argument (type, range, length bound, empty name). |
| `ERR_PATH` | Path rejected by the canonicalizer, or outside the slot prefix. |
| `ERR_RIGHTS` | Slot is valid but lacks a required right, or `revoke-obj` through a narrowed prefix. |
| `ERR_REVOKED` | The slot or an ancestor was revoked, evicted, or (one-shot) consumed. |
| `ERR_STALE` | The slot or an ancestor no longer matches an object epoch, owner generation or boot id. |
| `ERR_PRINCIPAL` | Caller principal does not name a live domain instance (`boot_id`, `dom`, `gen`). |
| `ERR_STATE` | Operation invalid in the current lifecycle, frame or transfer state. |
| `ERR_MOVED` | Frame handle used after move, release, unmap, abort or reclamation. |
| `ERR_PERM` | Not the owner, not the required principal, or a handle not issued by the scheduler. |
| `ERR_ENOENT` / `ERR_EXIST` | Missing file or directory; file exists on create, or file/directory conflict. |
| `ERR_CAS` | `(boot_id, expected_rev)` precondition failed. |
| `ERR_QUOTA` | Per-file, total byte, or file-count quota exceeded. |
| `ERR_RO` | Immutable prefix or the `framed_ro` latch forbids the operation. |
| `ERR_ONESHOT` | One-shot slot used for delegation, a non-consuming op, or outside its argument. |
| `ERR_DST` / `ERR_SIZE` | IPC destination not in `allowed_dst`, or payload over `max_bytes` (direct and staged). |
| `ERR_LIMIT` | Bounded table, effect queue, step budget, or 52-bit counter exhausted. |
| `ERR_NOSYS` | Op not implemented by this driver profile (section 9.4). |
| `ERR_KIND` | Handle kind does not fit the request. |

### 3.3 Exact 52-bit Counters & Length Bounds

Ids, epochs, generations, revisions, ticks, sequence numbers, boot ids and request ids are integers in `0 .. 2^52 - 1` (exact in JSON and JavaScript). `(os-ctr-next n)` returns `n + 1` or `-1` at the limit; callers fail closed with `ERR_LIMIT` and leave state unchanged, except object epochs, which retire the object permanently and domain generations, which move the domain to `FAILED`. String bounds (`ERR_ARG` beyond): domain, object, role and label names `<= 64` bytes of `[A-Za-z0-9._-]`; paths `<= 1024`; frame payloads `<= 4096`; audit lines `<= 256` (truncated).

### 3.4 Principals

`(struct Principal (boot-id i64) (dom str) (gen i64))`. A principal is *live* iff `boot-id` equals the kernel boot id, `dom` exists and `gen` equals its current generation; otherwise `ERR_PRINCIPAL`. A live principal whose domain is not `RUNNING` gets `ERR_STATE` except for the lifecycle ops that name it as target. Every trap verifies the principal before reading any other argument. `kernel` and `init` are the **operator** principals.

### 3.5 Driver Interface

```lisp
(struct OsDriver
  (name str) (profile i64)
  (trap (fn (any Principal str (vec any)) (vec any)))   ; (kst p op args) -> #(kst' ok payload)
  (drain (fn (any) (vec any))))                          ; (kst) -> #(kst' effects)
```

- `trap` is pure and deterministic. On failure (`ok = nil`) it MUST return the input `kst` unchanged, with no exception (drivers whose native kernel logs denials discard that state). An operation whose *outcome* is a state change the caller did not hope for (a quarantined staged commit, section 6.2; a recovery that ends in `FAILED`, section 8) is reported as success with a structured outcome map. Arguments are positional; wrong count or type is `ERR_ARG`; an unknown op is `ERR_NOSYS`.
- `drain` returns and clears the pending effect records (section 9.2).
- `os-trap` validates the result shape; a malformed driver result becomes `ERR_STATE` with the input state.

---

## 4. Tier 1: Standard App API (`exp.os`)

### 4.1 Programs, Results and Entry Contract

```lisp
(data OsProg (OsDone (code i64) (msg str)) (OsStep (req OsReq) (k (fn (OsRes) OsProg))))
(struct OsReq (op str) (args (vec any)))
(struct OsRes (ok bool) (val any) (err str))
(struct AppCtx (role str) (args (list str)) (bag (map str any)))
(struct AppSpec (name str) (doc str) (roles (list str)) (main (fn (AppCtx) OsProg)))
```

- `(os-do req k)` builds a step; `(os-exit code msg)` ends the program. Macros `(os-let ((x req) ...) body...)` bind each successful value in sequence and end the program with exit code `1` and the error on the first failure; `(os-try (r req) body...)` binds the full `OsRes` so the app can handle expected errors (used by the negative proofs in section 12).
- `(os-run drv kst launch spec fuel) -> RunOut` is the scheduler. `RunOut` carries `code`, `console`, `kst'`, `effects`, `steps`. Each step costs one unit of `fuel` (default 10,000); exhaustion ends the run with `ERR_LIMIT`. `launch` maps each role to `#(principal bag)`.
- An `AppCtx` is data: launch arguments (never authority), the role name and the role's CapBag.
- A runtime error raised by app code itself (for example a type error on a value it built) aborts the whole run like a domain fault; the pure scheduler has no catch boundary, so launchers that host untrusted apps run them behind an effectful `xa-try` boundary.
- **Request allowlist.** The scheduler accepts only the Tier 1 ops of sections 4.4 to 4.7 and `switch-role`, each with a fixed argument schema and required handle kinds and rights (table below). Any other op name, including every raw Tier 2 syscall or service-call name, fails `ERR_NOSYS` before reaching the driver, so time, frames and lifecycle calls are reachable only through injected handles.

| Tier 1 op | Handles (rights) | Tier 2 calls |
|---|---|---|
| `open-at`, `create-at` | `DirCap` (`R` or `W`; `W` for create) | `fs_stat` (open only) |
| `read`, `write` | `FileCap` (`R` / `W`) | `fs_read` / `fs_write` |
| `list` | `DirCap` (`R`) | `fs_list` |
| `attenuate-ro`, `subdir`, `derive`, `derive-oneshot` | any slot handle (`G`) | `cap_derive` (and `fs_stat` for `derive-oneshot` on a `DirCap`) |
| `revoke-slot`, `revoke-obj`, `inspect` | any slot handle (`revoke-obj`: `K`) | `cap_revoke`, `cap_inspect` |
| `alloc-frame`, `read-frame`, `release-frame` | none, `FrameCap`, `FrameCap` | `mem_alloc_pages`, `frame_read`, `ipc_release_frame` |
| `send-move`, `recv`, `pending` | `TxCap` + `FrameCap` (`S`), `RxCap` (`V`), `RxCap` (`V`) | `ipc_send_move`, `ipc_recv`, `ipc_wait` |
| `now`, `timer-due`, `advance`, `timer` | `ClockCap` (`R`, `R`, `X`, `X`) | `clock_ns`, `yield` |
| `print`, `println`, `console-text` | `ConsoleCap` (`W`) | none |
| `inspect-domains` | `InspectCap` (`R`) | `dom_info` |

### 4.2 CapBag (Explicit Injection)

| Name | Handle | Conventional grant |
|---|---|---|
| `"root"` | `DirCap` | Directory with rights `R`, `RW` or `RWG`. |
| `"tx"` / `"rx"` | `TxCap` / `RxCap` | Send endpoint with fixed destination; receive endpoint. |
| `"clock"` | `ClockCap` | `R` reads time; `X` advances and arms timers. |
| `"console"` | `ConsoleCap` | `W` appends to the captured console. |
| `"inspect"` | `InspectCap` | `R` reads domain health and own-slot validity. |

Typed lookups `os-bag-dir`, `os-bag-tx`, `os-bag-rx`, `os-bag-clock`, `os-bag-console`, `os-bag-inspect` return `(? Handle)`. There is no other source of handles.

**Roles.** `AppSpec.roles` lists the package's roles (for example `("main" "worker")`); the launcher binds each to a domain and a bag. `(os-switch-role name)` is a request whose result is that role's `AppCtx`; subsequent requests run under that role's principal and registry partition. A role switch never adds authority to a role; it models two domains' threads interleaved in one deterministic schedule.

### 4.3 Handles

| Handle | Fields | Enforcement |
|---|---|---|
| `DirCap` | `slot path rights` | Kernel: slot rights and slot prefix; scheduler: `path` under prefix, `rights` mask. |
| `FileCap` | `slot path rights rev boot create` | Kernel: slot, prefix, CAS; scheduler: mask. |
| `TxCap` / `RxCap` | `slot dst rights` / `slot rights` | Kernel: `S`/`V`, `allowed_dst`; scheduler: fixed `dst`. |
| `FrameCap` | `handle` | Kernel: per-transfer id (section 6.3). |
| `ClockCap`, `ConsoleCap` | `rights` | Scheduler (clock and console are unprivileged at Layer 0; the tokens exist so apps get no ambient time or output). |
| `InspectCap` | `slot rights` | Kernel `dom_info` (`R` on a `sysinfo` object) on the reference kernel; API-level token checked for principal liveness on the demo driver. |
| `Timer` | `deadline` | Data. |

Scheduler enforcement is trusted because the scheduler, not the app, holds the registry (section 1.3).

### 4.4 os-fs

- `(os-open-at dir rel mask)`: `rel` must pass the relative canonicalizer (section 7.1) or `ERR_PATH` before any trap. File rights are `dir.rights & mask`. The scheduler stats the file (`fs_stat`, needs `R` or `W`) to capture `rev` and `boot`; a missing file is `ERR_ENOENT`.
- `(os-create-at dir rel)`: `rel` is validated like `os-open-at` (`ERR_PATH`); no stat; `create = t`, `rev = 0`, rights `dir.rights & W`.
- `(os-read file)` (`R`) returns the text. `(os-write file text)` (`W`) is a CAS `fs_write` with `(file.boot, file.rev, file.create)` and returns a successor `FileCap` (`create = nil`, new `rev`). Concurrent writers, reboots or an existing file on create give `ERR_CAS` / `ERR_EXIST`.
- `(os-list dir)` (`R`) returns sorted child names.
- `(os-attenuate-ro dir)` derives a child slot with mask `R` (needs `G`). `(os-subdir dir rel mask)` validates `rel` (`ERR_PATH`) and derives a child slot whose kernel prefix is `dir.path/rel` (needs `G`); on drivers without prefix support it returns `ERR_NOSYS`.

### 4.5 os-ipc

- `(os-alloc-frame label data)` (`mem_alloc_pages` with one page; payload `<= 4096` or `ERR_SIZE`) returns a `FrameCap`.
- `(os-send-move tx frame)` moves the frame to `tx.dst` (section 6.1) and returns the sequence number. The old handle is dead (`ERR_MOVED`).
- `(os-recv rx)` returns the oldest queued frame for the caller as a fresh `FrameCap`, or `nil`. `(os-pending rx)` returns the queue length (`ipc_wait`).
- `(os-read-frame frame)` returns the payload; `(os-release-frame frame)` frees it.

### 4.6 os-clock, os-console

- `(os-now clock)` (`R`) returns `clock_ns`. `(os-advance clock n)` (`X`, `1 <= n <= 10^6`) yields `n` ticks and returns the new time. `(os-timer clock n)` (`X`) returns `Timer(now + n)`; `(os-timer-due clock timer)` (`R`) returns a bool. One tick is one virtual millisecond.
- `(os-print con s)` / `(os-println con s)` (`W`) append to the run's console (bounded to 64 KiB, `ERR_LIMIT` beyond). `(os-console-text con)` (`W`) returns the captured text. Output never reaches a host stream from inside an app; `RunOut.console` carries it to the launcher.

### 4.7 os-cap

- Tier 1 derivation always targets the caller's own domain (apps cannot name other domains; cross-domain grants are launcher or Tier 2 work).
- `(os-derive h mask)`: same handle kind, new slot, rights `h.rights & mask` (needs `G`).
- `(os-derive-oneshot h mask arg)`: one-shot slot (section 5.3). On a `DirCap`, `arg` is a relative path; the scheduler first stats it through the durable parent slot and returns a one-shot `FileCap` carrying that `rev` (`create = t` when absent), so the single read or CAS write needs no further stat. On a `TxCap`, `arg` is a `FrameCap` and the result is a one-shot `TxCap`.
- `(os-revoke-slot h)`: revokes `h`'s slot and, through the ancestor rule, all descendants. `(os-revoke-obj h)` (needs `K` and an unnarrowed prefix) bumps the object epoch. A handle the launcher passed through without deriving (a *borrowed* slot such as a service's manifest receive slot) cannot be revoked by the app (`ERR_PERM`); only launcher-derived slots belong to the app's lifecycle.
- `(os-inspect h)` returns `{slot, obj, rights, prefix, valid, reason}` for a slot the caller owns. `(os-inspect-domains insp)` returns `{name, state, gen, restarts, sup}` rows.

---

## 5. Tier 2: System & Driver API (`exp.os_sys`)

### 5.1 The 15 Layer-0 Syscalls

Typed wrapper `sys-<name>`; positional arguments. Rights are checked on the named slot after principal verification.

| # | Op | Arguments | Result | Rule |
|---|---|---|---|---|
| 1 | `mem_alloc_pages` | `n label data` | `(vec handle)` | `1 <= n <= 16`, frames owned by caller. |
| 2 | `mem_unmap` | `handle` | `t` | Owner, state `owned`; frame freed, handle tombstoned. |
| 3 | `dma_alloc_pinned` | `slot n` | `(vec handle)` | `W` on a `dma` object; frames pinned. |
| 4 | `cap_derive` | `slot to mask flags arg prefix` | `slot'` | Section 5.3. |
| 5 | `cap_revoke` | `slot mode` | `t` | `"slot"`: the owner, an operator, or the owner of a valid ancestor slot (the grantor chain). `"obj"`: owner, `K`, prefix `/` or object-wide. |
| 6 | `cap_inspect` | `slot` | `map` | Owner (stale and consumed slots stay inspectable until evicted). |
| 7 | `ipc_send_move` | `slot handle dst` | `seq` | Section 6.1. |
| 8 | `ipc_recv` | `slot` | `handle` or `nil` | Durable `V` on the channel; pops the caller's oldest queued frame. |
| 9 | `ipc_wait` | `slot` | count | Durable `V`; non-blocking. |
| 10 | `domain_spawn` | `name role` | `Principal` | Caller is an operator or has manifest role `supervisor`; child supervised by caller; names are never reused within a boot, so `FAILED` domains keep their entry and the 64-entry table is an operator-visible bound (`ERR_LIMIT`). |
| 11 | `domain_kill` | `name` | `t` | Caller supervises the target; performs `domain_begin_crash`. |
| 12 | `irq_register` | `slot` | `irq-id` | `I` on an `irq` object. |
| 13 | `irq_ack` | `slot` | `t` | IRQ registered by the caller through that slot's object. |
| 14 | `clock_ns` | none | `ns` | Unprivileged; `tick * 10^6`, saturating. |
| 15 | `yield` | `n` | new tick | Unprivileged; `1 <= n <= 10^6`. |

### 5.2 Service Calls

`fs_read slot path`, `fs_stat slot path` (`{rev, size}`), `fs_write slot path data boot expected_rev create`, `fs_list slot path`, `frame_read handle`, `dom_info slot`, `ipc_reserve_move slot handle dst`, `ipc_commit_detach xfer`, `ipc_abort_move xfer`, `ipc_release_frame handle`, `domain_begin_crash dom`, `domain_begin_recovery dom`, `domain_finish_respawn dom`, `domain_fail dom`, `latch_ro`, `reboot boot_id` (service only), `snapshot slot table after` (service only).

### 5.3 Slots, Validity, Derivation & One-Shot Caps

Slot record: `id obj obj_epoch owner owner_gen boot_id rights slot_epoch flags arg prefix parent depth active`.

- `prefix` is the **resource confinement**: a canonical path for `vfs` objects (`/` is the whole VFS), `""` for other objects. It is allowed on durable slots.
- `arg` is the **one-shot argument**, non-empty iff `flags & CAP_FLAG_ONESHOT` (`CAP_FLAG_ONESHOT = 1`). A slot is **durable** iff `flags == 0`.

**Validity**, checked in this order with the first failure reported:

1. The slot exists (`ERR_REVOKED` if unknown or evicted) and `owner == caller.dom` (`ERR_PERM`). Checking owner first means a non-owner learns nothing about foreign slots.
2. For the slot and each ancestor up to the root (depth `<= 8`): it exists (`ERR_REVOKED` if evicted), is `active` (`ERR_REVOKED`), has `boot_id` equal to the kernel boot id, `owner_gen` equal to its owner's current generation, and an owner domain that is not `FAILED` (`ERR_STALE`), and its object exists, is not retired and has `obj_epoch` equal to the object epoch (`ERR_STALE`). Checking ancestors in full means a grantor's crash (generation bump) or revocation invalidates every descendant, including slots held by other domains.
3. `rights & req == req` (`ERR_RIGHTS`).
4. Scope: VFS paths must be segment-exactly under `prefix` (`ERR_PATH`); one-shot slots must match `arg` exactly (`ERR_ONESHOT`).

**`cap_derive(slot, to, mask, flags, arg, prefix)`**: the parent is valid with `G` and durable (one-shot parents fail `ERR_ONESHOT`); `to` is a `RUNNING` domain; parent depth `< 8` (`ERR_LIMIT`). The child gets `obj`, `obj_epoch` from the parent, `owner = to`, `owner_gen = to.gen`, current `boot_id`, `parent = slot`, `depth + 1`, and rights `parent.rights & mask`. Child `prefix` defaults to the parent's; a given prefix must be canonical and segment-exactly under the parent's (`ERR_PATH`); non-VFS objects require `""`. With `CAP_FLAG_ONESHOT`, `G` and `K` are stripped (`rights & ~96`), and `arg` must be non-empty: a canonical path under the child prefix for VFS objects, or a frame handle id for channels.

**One-shot use table.** A one-shot slot is consumed (`active = false`, `slot_epoch + 1`) in the same transition as its first *authorized and successful* use; a failed or unauthorized use does not consume it.

| Op | One-shot accepted | Scoped argument | Consumes |
|---|---|---|---|
| `fs_read`, `fs_write` | yes | `path` | yes |
| `ipc_send_move`, `ipc_reserve_move` | yes (sender slot) | `handle` | yes |
| `fs_stat`, `fs_list`, `ipc_recv`, `ipc_wait`, `cap_derive`, `cap_revoke "obj"`, `dom_info`, `snapshot`, `dma_alloc_pinned`, `irq_*` | no (`ERR_ONESHOT`) | | |
| `cap_inspect`, `cap_revoke "slot"` | yes | none | no |

Destination receive authority is always a durable `V` slot; one-shot slots never count for it. Under `framed_ro`, consuming uses fail `ERR_RO` (consumption is a state write).

**Revocation.** `cap_revoke "slot"` deactivates one slot and always increments its `slot_epoch` (also on an already consumed one-shot slot, so a revocation between reserve and commit quarantines the staged frame); descendants fail rule 2. Besides the owner, an operator or the owner of any valid ancestor slot may revoke it; any other caller gets `ERR_PERM` without learning the slot's state. `cap_revoke "obj"` requires `K` and a prefix of `/` (VFS) or `""`; it bumps the object epoch (retiring it at the 52-bit limit). When the caller is an operator, the object is marked `op_revoked`. Every slot minted from `default_caps` (at boot or by hydration) records its manifest index; an operator's `revoke "slot"` on such a slot records `(dom, index)` in `op_revoked_slots`. Non-operator revocations set no marks (section 8).

**Eviction.** The cap table holds `<= 512` slots, and `cap_derive` fails `ERR_LIMIT` when the target domain already holds 128 valid slots (hydration is exempt), so no single domain can fill the table. When full, invalid slots (inactive, stale or consumed) are evicted oldest id first, except slots named by a live staged reservation, which are never evicted; a descendant of an evicted slot fails rule 2 as `ERR_REVOKED`. Ids are never reused. If nothing is evictable, derive and hydration fail `ERR_LIMIT`.

---

## 6. Linear IPC

Frame states: `owned`, `queued`, `staged`, `free`, `reclaimed`. A channel object has `allowed_dst` (list of domains; empty means every domain except the sender) and `max_bytes` (default 4096), and a bounded queue (`<= 64` entries, counting reservations).

### 6.1 Direct Move

`ipc_send_move(slot, handle, dst)`: principal; sender slot valid with `S` (one-shot: `arg == handle`); `handle` is the frame's current handle, owned by caller, state `owned` (tombstoned id: `ERR_MOVED`); `dst != caller` (`ERR_ARG`); `dst` in `allowed_dst` (`ERR_DST`); `dst` is `RUNNING` and holds a valid durable `V` slot on the same channel object (`ERR_PERM`; this tells a sender holding `S` whether a listed destination can currently receive, an accepted disclosure since `allowed_dst` is already known to it); payload `<= max_bytes` (`ERR_SIZE`); queue not full and `moves + 2 <= 2^52 - 1` (`ERR_LIMIT`). Commit, in one transition: tombstone the handle, `moves + 1`, `owner = dst`, `state = queued`, append `(seq, fid, dst)` to the channel queue. A queued frame is inaccessible (`frame_read`, `ipc_send_move`, `ipc_release_frame`, `mem_unmap` fail `ERR_STATE` for the destination and `ERR_MOVED` for the sender's old handle). `ipc_recv` by `dst` pops its oldest entry, checks that the frame is `queued` with `owner == dst` (otherwise the entry is dropped as stale), sets `state = owned` and issues `fid@moves`. The sender's old handles fail `ERR_MOVED` and a guessed successor id fails `ERR_PERM` (not the owner).

### 6.2 Staged Two-Phase Move

For hosts that move the backing memory externally (a `Transferable` buffer between Workers, or DMA):

1. `ipc_reserve_move(slot, handle, dst)`: every direct-move check. Commit: tombstone the handle, `state = staged`, record the reservation `{xfer, fid, src, src_gen, dst, dst_gen, chan, chan_epoch, slot, slot_epoch}` (`slot_epoch` read after any one-shot consumption) and reserve one queue entry; `owner` stays `src` while staged, but every sender handle fails `ERR_MOVED`. Returns transfer id `x:fid@k` (a separate namespace from handle ids). Emits `ipc_transfer`.
2. The broker performs the external move only after reserve succeeded.
3. `ipc_commit_detach(xfer)`. **Pre-ownership checks** fail with the state unchanged and the frame still `staged` (retryable): invalid principal (`ERR_PRINCIPAL`), a caller other than the reserving instance or an unknown or foreign id (`ERR_PERM` / `ERR_STATE`), a full effect queue (`ERR_LIMIT`). **Re-validation**: the recorded sender slot and its ancestors pass rule 2 (a one-shot slot whose only change since reserve is this reservation's consumption, detected by its recorded `slot_epoch`, counts as active) and still carry `S`; `dst` is `RUNNING` with `gen == dst_gen` and a valid durable `V` slot; the channel epoch is unchanged. If re-validation passes, atomically: `owner = dst`, `state = queued`, `moves + 1`, the reserved entry becomes a queue entry `(seq, fid, dst)`, result `{outcome: "committed", seq}`. If it fails, the frame goes to kernel custody (`state = reclaimed`, payload cleared, reservation dropped, effect `ipc_quarantine`) and the trap **succeeds** with `{outcome: "quarantined", error}`, because the host may already have detached the memory; there is never a second owner.
4. `ipc_abort_move(xfer)` (sender principal, only while `staged`): atomically deletes the transfer record, releases its reserved queue entry, and sets `state = owned` under fresh handle `fid@(k+1)` (`moves + 1`). A successful or quarantining commit likewise retires the transfer id; replaying a retired id fails `ERR_STATE` with no change. The broker MUST only abort when it has not started the external move; this is a broker obligation the kernel cannot observe.
5. `ipc_release_frame(handle)` / `mem_unmap(handle)`: current owner, state `owned`; `state = free`, payload cleared, handle tombstoned.
6. **Latch interaction**: commit and abort are not on the `framed_ro` allowlist, so latching freezes staged transfers (fail closed, never a second owner) until a reboot or a crash of the sender domain reclaims them.

### 6.3 Per-Transfer Handle Ids

A frame handle id is `fid@k`, `k` the frame's move count at issue. A handle is *current* iff the frame is `owned`, the caller owns it and `k == moves`. Any older id fails `ERR_MOVED`; an id with `k > moves` was never issued and fails `ERR_PERM`; a freed or reclaimed frame fails `ERR_MOVED` for every id, and so does any id whose frame number lies below the frame-id high-water mark after the frame was evicted. Ids are never reused, so a frame returning to its first owner arrives under a new id and the old one keeps trapping.

### 6.4 Crash Interaction

When a domain begins crashing: its `owned` and `queued`-to-it frames go to kernel custody (`reclaimed`); staged transfers it sent are reclaimed; staged transfers addressed to it stay `staged` with a dead reservation, so commit fails (reclaim) and abort returns the frame to the sender; its queue entries are dropped.

---

## 7. Canonical Capability-Gated VFS (`exp.os_vfs`)

### 7.1 Canonical Paths

Absolute: `/` or `/seg(/seg)*`. Relative: `seg(/seg)*`. Each `seg` is 1..255 bytes of printable ASCII (`0x20..0x7e`), none `/` or `\`, and not `.` or `..`; total `<= 1024` bytes, `<= 32` segments. The canonicalizer **rejects** (never rewrites) anything else: `..`, `.`, `//`, trailing `/`, NUL or control bytes. Containment is segment-exact: `p` is under `q` iff `q == "/"`, `p == q`, or `p` starts with `q + "/"`.

### 7.2 Mounts, Quotas & Root

- **Immutable prefixes** (manifest, for example `/etc`): writes under them fail `ERR_RO`. `initial_vfs` populates them at boot (revision `1`).
- **Root is list-only**: `/` can be listed, never read or written (`ERR_ARG`). Directories are implicit.
- **Shape**: a write fails `ERR_EXIST` if `path` is a proper prefix directory of an existing file or a proper ancestor of `path` is a file; `initial_vfs` is checked the same way.
- **Quotas**: `quota_file` (default 65,536 bytes), `quota_total` (default 1 MiB) and `max_files` (default 256) are checked on post-write values (`ERR_QUOTA`).
- `fs_list` of a missing directory is `ERR_ENOENT`; of a file is `ERR_ARG`.

### 7.3 Access Rules & CAS

All `fs_*` ops require a VFS slot whose prefix contains `path` (segment-exact). `fs_read` needs `R`; `fs_stat` needs `R` or `W`; `fs_list` needs `R`; `fs_write` needs `W`. `fs_write(slot, path, data, boot, expected_rev, create)` succeeds only if `boot` equals the kernel boot id (`ERR_CAS`) and either `create` with the file absent and `expected_rev == 0`, or not `create` with the file present at `rev == expected_rev` (`ERR_EXIST`, `ERR_ENOENT`, `ERR_CAS`). A successful write sets `rev` to the next VFS-global revision (never repeated within a boot) and emits `{kind: "vfs_write", path, rev, size}`.

---

## 8. Domain Lifecycle

| Op | Caller | From | To | Notes |
|---|---|---|---|---|
| `domain_begin_crash dom` | operator, or `dom`'s supervisor (`domain_kill`) | `RUNNING` | `QUIESCING` | `gen + 1` (exhausted: `FAILED`); section 6.4 frame handling; effect `crash_domain`. |
| same | same | `QUIESCING`, `RECOVERING` | `FAILED` | A crash during recovery is terminal; effect `fail_domain`. |
| `domain_begin_recovery dom` | `init` only | `QUIESCING` | `RECOVERING` or `FAILED` | If `restarts >= restart_budget` (default 8): `FAILED`, effect `fail_domain`, success result `{outcome: "FAILED"}`. Otherwise hydrate, result `{outcome: "RECOVERING"}`. |
| `domain_finish_respawn dom` | `init` only | `RECOVERING` | `RUNNING` | `restarts + 1`; returns the new `Principal`; effect `respawn_domain`. |
| `domain_fail dom` | `init` only | any but `FAILED` | `FAILED` | Effect `fail_domain`. |

- **Every transition to `FAILED`** (crash during recovery, budget exhausted, generation exhausted, `domain_fail` from any state) performs the section 6.4 frame, transfer and queue cleanup in the same transition, and rule 2 treats all slots owned by a `FAILED` domain as stale (and evictable), so its delegations die too.
- Protected domains `kernel` and `init` cannot be targeted (`ERR_PERM`). Lifecycle ops from any other caller fail `ERR_PERM`; from a wrong state `ERR_STATE`.
- The generation bump makes every slot owned by the old instance stale; descendants die by the ancestor rule.
- **Hydration** (inside `domain_begin_recovery`): re-mints the domain's manifest `default_caps` at the new generation, bound to each object's current epoch, skipping objects marked `op_revoked` and `(dom, index)` pairs in `op_revoked_slots`. Object epochs and `framed_ro` are never reset. Hydration is manifest-derived, so it is allowed under `framed_ro`. The successor principal is only released by `domain_finish_respawn`, so no request can run as the new instance while it is `RECOVERING`.

---

## 9. `framed_ro`, Effects, Retention & Conformance

### 9.1 `framed_ro`

`latch_ro` (operator only) or manifest `framed_ro: true` (or boot flag bit 0) sets the latch; there is no unlatch. The latch is also **monotonic across reboots of one service instance**: once any boot of a service has latched, every later `reboot` boots latched as well (section 10.2), so a reboot can never clear it. While set, the kernel admits exactly: `clock_ns`, `cap_inspect`, `ipc_wait`, `fs_read` and `fs_list` and `fs_stat` (durable slots only), `frame_read`, `dom_info`, `snapshot`, `domain_begin_crash`, `domain_begin_recovery`, `domain_finish_respawn`, `domain_fail`, and `latch_ro` (a no-op). Every other op fails `ERR_RO` before any change, including `yield` (time is frozen).

### 9.2 Effects

Committed mutating ops append effect records `{id, kind, ...}` to a bounded kernel queue (`<= 64`); an op that would overflow it fails `ERR_LIMIT` before committing. Kinds: `vfs_write`, `crash_domain`, `fail_domain`, `respawn_domain`, `ipc_transfer`, `ipc_quarantine`, `latch_ro`, `reboot`. Ids are `boot_id.seq` (52-bit `seq`; an op that would need a `seq` beyond the limit fails `ERR_LIMIT`), stable across retries. The scheduler drains after every trap into `RunOut.effects` (bounded to 1,024; overflow ends the run with `ERR_LIMIT`); the service stores a response's effects with it. Hosts deduplicate by id, so retried reads are safe. Effects are data, never callbacks.

### 9.3 Bounded Retention

Reference kernel bounds (manifest may lower them): domains `<= 64`, objects `<= 64`, cap slots `<= 512`, frames `<= 256` (freed and reclaimed frames are evicted oldest first), queue `<= 64` per channel, effects `<= 64`, audit `<= 64` lines, service responses `<= 64`.

### 9.4 Conformance Profiles

`OsDriver.profile` bits: `1` core Tier 1, `2` generations, prefixes and one-shot caps, `4` lifecycle state machine, `8` staged IPC, `16` CAS VFS with mounts and quotas, `32` `framed_ro`, `64` effects. `exp.os_ref` and the host adapter implement `127`. The demo driver implements `1` (section 11.2).

---

## 10. Stateful Kernel-Service ABI (`exp.os_service`)

### 10.1 Pure Dispatcher

```lisp
(os-service-boot boot-id flags manifest)   -> #(svc response-json)    ; manifest: parsed map or nil
(os-service-exec svc endpoint req-json)    -> #(svc status)           ; status >= 0 committed req_id; < 0 pre-commit
(os-service-read svc req-id endpoint)      -> #(status response-json) ; read-only
```

`svc` holds the kernel state, the boot inputs, the sticky latch bit, `last_req_id` (initially `-1`) and a ring of the last 64 responses, each recorded with the endpoint that submitted it. A failed boot (invalid `boot_id` or manifest) returns an **unbooted** `svc`, so `exec` answers `-5` and a corrected boot is accepted. Live multi-domain binaries built on this service must never export the stateless `os_step_json`; [`examples/alien_os/os_wasm.aln`](../examples/alien_os/os_wasm.aln) keeps `os_boot_json` / `os_step_json` for the existing single-user demo only.

`endpoint` is an opaque id supplied only by the trusted broker (never parsed from the request): exec records it with the response, and read answers `-2` unless the reading endpoint equals the recorded one. `(os-service-run svc reqs)` is the pure reference compartment: a tail-recursive loop over a list of `#(endpoint request-json)` pairs, used by the tests.

### 10.2 Normative ABI

- **Return-code ranges**: every response is at least 16 bytes, so the resize convention `-1 - len` is always `<= -17`; status codes use `-1 .. -16`.
- **`os_k_boot(boot_id, flags, man_ptr, man_len, out_ptr, out_cap) -> i64`**. `boot_id` (`1 .. 2^52 - 1`) is supplied by the broker from a persisted monotonic counter, so every boot and reboot of a service instance uses a strictly larger id. `man_len == 0` selects the default topology. Response `{ok, boot_id, principals: {dom: {boot_id, dom, gen}}, effects}`. Returns the length or `-1 - len` when `out_cap` is too small. Calling it again with byte-identical inputs before any accepted request returns the stored response (resize retry); any other call after boot returns `-6` (already booted). Restarting with a new boot uses the `reboot` op.
- **Broker obligations** (normative, modelled by `os-broker-*` in `exp.os_service` and tested): the broker authenticates each client endpoint (for example one Worker port per domain) and binds it to exactly one principal, replacing any client-supplied principal; it allocates `req_id` itself from one global monotonic counter, never accepting a client-supplied id; it forwards a response read only to the endpoint recorded for that `req_id`; and it refreshes an endpoint's principal only from boot, reboot or `domain_finish_respawn` responses.
- **`os_k_exec(req_ptr, req_len) -> i64`**. Request `{req_id, principal: {boot_id, dom, gen}, op, args}` parsed with `json/parse-unique` (duplicate keys rejected); `args` is a JSON array of positional arguments; `req_len <= 512 KiB`. `req_id` is an integer in `0 .. 2^52 - 1` strictly greater than `last_req_id`; a request whose id equals `last_req_id` and whose bytes equal the stored request is answered with that id without re-executing (at-most-once). Pre-commit statuses (nothing changes, nothing stored): `-1` malformed, `-2` non-monotonic `req_id`, `-3` too large, `-4` same id with different bytes, `-5` not booted. Otherwise the request is **committed**: `last_req_id = req_id`, the op runs, and its response (`ok`, `output` or `error`, `effects`) is stored even if the op failed (a post-commit error leaves kernel state unchanged, section 3.5). Returns `req_id`.
- **`os_k_read(req_id, out_ptr, out_cap) -> i64`**: copies the stored response with the resize convention; read-only and idempotent; `-2` for an unknown, evicted or foreign id. The live compartment binds the endpoint per message channel and passes it to `os-service-read`, which is why the message ABI carries no endpoint argument.
- **`reboot`** (`args [new_boot_id]`, operator; the broker overwrites `new_boot_id` with its own next counter value, exactly as it does for `req_id`): handled at the service boundary before the kernel's latch gate, so it is allowed while latched; `new_boot_id > boot_id` or `ERR_ARG`; replaces the kernel with a fresh boot of the stored manifest and flags, latched if the service's sticky latch bit is set; keeps `last_req_id` (request ids stay monotonic across reboots), emits `reboot`, and the response lists the new principals. All old principals, slots and CAS tokens then fail (`ERR_PRINCIPAL`, `ERR_STALE`, `ERR_CAS`).
- **`snapshot`** (`args [slot, table, after]`): needs a valid slot with `R` on a `sysinfo` object (operators are granted one by the default manifest). A `sysinfo` `R` slot grants global *metadata* visibility (all domains, objects, frame states and VFS paths with revision and size); only the `caps` table is filtered for non-operators. Tables and row schemas: `domains {name, state, gen, restarts, sup}`, `objects {id, kind, name, epoch, active}`, `caps {id, obj, owner, rights, prefix, flags, valid}` (non-operators see only their own slots), `frames {id, owner, state, moves, size}`, `vfs {path, rev, size}`, `audit {seq, line}`. Rows never include file contents, frame payloads or labels. Rows are in id order after cursor `after` (`""` for the start); a page holds whole rows while its complete JSON response stays `< 8 KiB` and returns `{rows, next}` (`next` is the last id, or `null` at the end). Paths are printable ASCII (section 7.1), so JSON escaping at most doubles them and every row stays below 2.5 KiB; each page therefore makes progress.

### 10.3 Kernel Compartment (State Ownership) & Deliverable Scope

Alien has no mutable globals, so authoritative state is owned by a compartment that calls the pure dispatcher and keeps `svc` private.

**Delivered in this wave (normative and tested):** (a) the pure triple `os-service-boot` / `os-service-exec` / `os-service-read`; (b) the exact request and response JSON, status codes, replay and reboot rules of section 10.2; (c) the pure reference compartment `os-service-run`; (d) the pure broker model `os-broker-*` enforcing the broker obligations.

**Follow-up (non-normative here):** the pointer/length signatures of section 10.2 are the compartment *message* ABI that a live compartment will expose: natively a service process whose tail-recursive loop carries `svc`; in `wasm32-web` either a dedicated kernel Worker that keeps `svc` private and forwards only `os_k_*` messages, or direct `os_k_*` Wasm exports once a runtime-owned persistent cell exists. No `!ffi` wrapper exporting `os_k_*` is part of this wave.

### 10.4 Boot Manifest

```json
{"domains": [{"name": "kernel", "sup": "", "role": "microkernel"}, ...],
 "objects": [{"id": "o1", "kind": "vfs", "name": "root", "owner": "ramfs"},
             {"id": "o2", "kind": "ipc-chan", "name": "bus", "owner": "nic", "allowed_dst": [], "max_bytes": 4096}, ...],
 "default_caps": [{"obj": "o1", "owner": "shell", "rights": 99, "prefix": "/"}, ...],
 "immutable_prefixes": ["/etc"], "initial_vfs": {"/etc/motd": "..."}, "framed_ro": false,
 "quota_file": 65536, "quota_total": 1048576, "max_files": 256, "restart_budget": 8}
```

The manifest is parsed with `json/parse-unique` (duplicate keys rejected). Validation is strict (`ERR_ARG` fails the boot): unknown keys, duplicate names, dangling references, a supervision cycle, missing `kernel` or `init`, `kernel` not the root, non-canonical paths, string bounds (section 3.3), table bounds (section 9.3), unknown object kinds (`vfs`, `ipc-chan`, `uart`, `irq`, `sysinfo`, `dma`, `clock`), quota fields outside their ranges (`quota_file 0..65536`, `quota_total 0..4194304`, `max_files 0..256`, `restart_budget 0..1000000`, `max_bytes 1..4096`), and `initial_vfs` contents that violate the per-file, total or file-count quota or the shape rule of section 7.2. Nothing is published unless every check passes. Omitting the manifest selects the default AlienOS topology: the demo's seven domains and objects `o1..o4`, plus `o5` (`sysinfo`) and `o6` (`dma`), with default caps mirroring the demo kernel plus `sysinfo R` for `kernel`, `init` and `shell` and `dma W` for `nic`. The SDK contains no application-specific names.

---

## 11. Drivers, Host Adapter & Shell Integration

### 11.1 Reference Driver

`(os-ref-driver)` wraps `exp.os_ref`. `(os-ref-launch kst grants)` derives fresh attenuated slots for each role from operator-held or named parent slots, records them as the role's bag, and returns `#(kst' launch)`.

### 11.2 AlienOS Layer-1 Demo Driver

[`examples/alien_os/os_app_driver.aln`](../examples/alien_os/os_app_driver.aln) maps traps onto `os_kernel` transitions only (no table writes), after its own checks:

- **Principal**: boot id is the constant `1`; `gen` is the domain's restart count; checked on every trap.
- **Slot checks**: the driver reads the slot, requires `owner == principal.dom`, then calls `os-cap-check` with the needed rights (`G` for derive, `K` for `revoke-obj`, owner for `revoke-slot`) before invoking `os-cap-derive`, `os-cap-revoke-*`, `os-fs-*`. A forged `c1` from `sandbox` fails `ERR_PERM`.
- **Prefixes**: the demo RamFS is one object (`o1`); every demo slot has prefix `/` and `os-subdir` returns `ERR_NOSYS`.
- **CAS**: revisions are content-derived (`1 + FNV-1a-32(content)`). Demo CAS therefore detects any difference from the content the token was taken on, but not an intervening write that restored identical content (ABA on content), which this limited profile accepts. `boot` is `1`.
- **IPC**: `ipc_send_move` calls `os-ipc-send-move`. The demo has no `queued` state (the receiver owns a frame from send time) and its snapshot schema is fixed, so the driver's state is a per-run wrapper `{kernel, ipc_start, run_doms, seen}` around the kernel snapshot: `ipc_start` is the IPC sequence at launch and `run_doms` the domains of this run. `ipc_recv` and `ipc_wait` consider only IPC log entries with `seq >= ipc_start` whose source is a run domain, whose destination is the caller and whose frame the caller still owns, skipping handles in `seen`. Frames moved before the run are never surfaced. Handles are `fid@moves` from the demo frame table.
- **Unsupported** (`ERR_NOSYS`): staged IPC, one-shot derive, derive with a prefix other than `/`, `mem_unmap` and `ipc_release_frame`, `dma_alloc_pinned`, `irq_*`, `domain_spawn`, lifecycle service calls except `domain_kill` (mapped to `os-crash-domain`, which restarts immediately), `latch_ro`. `dom_info` is served from the demo domain table for an API-level `InspectCap`.
- **Launch**: shell-hosted apps run in the `shell` domain only with loader-derived slots (for example `root` is a fresh `RWG` child of `c1`, never `c1` itself, and `tx` a fresh `S` child of `c7`); the worker role of `app-pipe` runs in `ramfs` with a handle on its existing `V` slot `c4`. The registry keeps every other slot of those domains unreachable from the app. Every resulting state remains a valid snapshot for `os_wasm.aln`. Two disclosed limits of this profile: the demo IPC log keeps 20 entries, so at most the last 20 moves of a run are receivable; and demo frames are provisioned per allocation without eviction, as in the existing demo kernel.

### 11.3 Host Adapter

`(os-host-run root spec args rights)` (`!fs-ro !fs !try`):

1. Resolve `root` canonically; load at most 192 regular files (leaving 64 creatable entries under `max_files` 256), each `<= 64 KiB`, total `<= 4 MiB`, skipping hidden entries (names starting with `.`, as `exp.fs_safe/walk-files-safe` does), symlinks, special files and any name that is not printable ASCII (reported, never loaded, so Unicode normalization aliases on macOS volumes cannot arise), re-validating every relative path with the canonicalizer, and failing closed if two paths collide under ASCII case folding. The files are mounted at `/host` in a fresh reference kernel (`quota_total` 4 MiB).
2. Run the app with the scheduler; `root` is a `DirCap` on `/host` with rights `rights` (for example `R` or `RWG`), plus `console`.
3. If the exit code is `0`, commit the final content of every path named by a `vfs_write` effect, refusing (per path, `ERR_PATH` in the report) any hidden segment, any parent that exists as a symlink or non-directory, any case-fold alias of an existing entry, any existing target that is not a regular file, and any existing host file that was not loaded (so a VFS create can never clobber a skipped host file such as an oversized one); re-resolve the target with `exp.fs_safe` (rejecting any canonical form outside `root` and any case-fold collision with a different existing file; VFS paths are printable ASCII by construction), create missing parent directories under `root` after the same check, and write with `exp.sh` `write-atomic`. VFS path `/host/a/b` maps to `root/a/b`; effects for paths outside `/host` cannot occur (no other writable mount exists) and would be ignored. Each file commits all-or-nothing; the result lists per-path success or error. Nonzero exit commits nothing.
4. Commit is advisory against concurrent host writers (the same TOCTOU disclosure as `exp.fs_safe`).

Unreadable files are skipped and reported, never fatal. Returns `#(exit-code console-text commit-report msg)`.

### 11.4 Shell, Wasm and Web

- `examples/alien_os/os_shell.aln` adds `apps` (registered apps with roles and grants) and `run <app> [args]`, plus `(os-exec-cmd-fx st line) -> #(st output effects)`, which returns structured effects for every command (`crash` gives `crash_domain`, `write` gives `vfs_write`, `reset` gives `reboot`, `run` forwards the app's effects). `os-exec-cmd` is unchanged.
- `os_wasm.aln` needs no ABI change: `run` executes inside `os_step_json`. The browser demo gains an "SDK Apps" scenario button and help text. `test_os_wasm.aln` runs all three apps inside the compiled Wasm.

---

## 12. Sample Applications (`examples/alien_os/os_apps.aln`)

| App | Grants | Behavior and proofs |
|---|---|---|
| `app-cat [path]` | `root` `DirCap` `RWG`, `console` | Attenuates `root` to read-only, reads `path` (default `etc/motd`), then proves a write through the RO handle fails `ERR_RIGHTS` and `../etc/motd` fails `ERR_PATH`. |
| `app-pipe [text]` | `main`: `tx` (dst = worker), `console`; `worker`: `rx` | Allocates a frame, moves it to the worker, receives and reads it there, then proves `main` re-reading and re-sending the old handle fail `ERR_MOVED`. |
| `app-monitor [n]` | `clock` `RX`, `inspect`, `console` | Prints domain state, generation and restarts, the clock before and after advancing `n` ticks, and a timer that is not due before and due after. |

Apps import only `exp.os` and `exp.str`. The test suite checks the import list and compiles the module under `--caps none`.

---

## 13. File Plan & Verification

| File | Target LOC |
|---|---|
| `lib/exp/os_sys.aln`, `lib/exp/os.aln`, `lib/exp/os_vfs.aln` | ~250, ~700, ~250 |
| `lib/exp/os_ref.aln`, `os_ref_ipc.aln`, `os_ref_life.aln` | ~700, ~500, ~500 |
| `lib/exp/os_service.aln`, `lib/exp/os_host.aln` | ~450, ~250 |
| `examples/alien_os/os_app_driver.aln`, `os_apps.aln` | ~450, ~200 |
| `tests/os_app_api_test.aln` | ~700 |

Gates: `tests/os_app_api_test.aln` (reference driver, scheduler registry and forgery rejection, service ABI including pre/post-commit and reboot replay, host adapter over a scoped temp dir, and the demo driver through a child run of `examples/alien_os/test_os_apps.aln`; positive and negative cases for derive widening of rights and prefix, one-shot delegation and consumption, traversal, RO denial, CAS, quotas, immutable prefixes, direct and staged use-after-move, slot/object/generation revocation, lifecycle transitions, `framed_ro`, snapshot authorization, 52-bit limits, and `--caps none` compilation); the existing `test_os_native.aln`, `test_os_fuzz.aln`, `test_os_wasm.aln`; `alien-fmt --check`; `alien-test --only 0`; `sync-doc-links.aln --check`; `node --check`.

---

## 14. Risks & Open Work

| Risk | Mitigation |
|---|---|
| Forged handles | Scheduler registry rejects unissued handles; driver re-checks owner and validity. Tested. |
| Demo kernel lacks generations per slot, prefixes, CAS and staged IPC | Profile `1` with `ERR_NOSYS`; full semantics on `exp.os_ref` and the host adapter. |
| Live stateful Wasm | Kernel compartment (section 10.3); runtime cell is follow-up work. |
| Host commit races | Advisory, re-resolved per file, documented like `exp.fs_safe`. |
| Snapshot growth | Bounded retention and `< 8 KiB` cursor pages. |

---

## Building Capability-Isolated AlienOS Apps with AlienMVC (`exp.mvc.os`)

Rather than hand-writing raw `OsProg` plumbing for stateful or graphical AlienOS applications, you can build them with **[Universal AlienMVC (`exp.mvc.os`)](ALIEN-MVC-GUIDE.md#95-alienos-capability-isolated-domains-expmvcos)** directly on top of `exp.os` and `exp.os_ref`:

- **Disjoint 2-domain isolation**: `os-mvc-run-app` and `os-mvc-run-compositor` launch the untrusted `app` domain (`rights = 3` R|W on `/app`, zero `G`/`K` revoke rights, send-only `TxCap` to `compositor`) and the `compositor` domain (recv-only `RxCap`, zero VFS access) in **separate `os-run` calls**, so `(os-switch-role "compositor")` deterministically fails with `ERR_ARG`.
- **Capability-scoped AlienDB persistence**: `os-mvc-save-state` and `os-mvc-load-state` persist compact versioned AlienDB snapshots (`<= 65,536 B`) under `/app` via `FileCap` CAS, surfacing `ERR_CAS`, `ERR_PATH`, `ERR_RIGHTS`, and `ERR_QUOTA` fail-closed.
- **Zero-copy GUI frames & click round-trips**: `defui-view` trees lower via `exp.mvc.display` into renderable `CompactDisplayFrame` payloads (`<= 48` commands, `<= 3,900 B`), move zero-copy via `os-send-move` (trapping re-read/re-send with `ERR_MOVED`), paint in `compositor` via `exp.browser.paint`, and feed validated `(frame-seq, hit-idx)` clicks back into `app` via `os-mvc-step`.

See the **[AlienMVC User Guide](ALIEN-MVC-GUIDE.md)**, **[Alien App Builder Guide](ALIEN-APP-BUILDER-GUIDE.md)**, **[Universal AlienMVC Design](ALIEN-MVC-UNIVERSAL-DESIGN.md)**, and runnable **[Universal AlienPic on AlienOS](../examples/alienpic/mvc/alienos_app.aln)**.
