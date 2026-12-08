<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-os-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-os-banner-light.svg">
    <img src="assets/alien-os-banner-light.svg" alt="AlienOS: Three-Layer Capability Microkernel and SDK" width="440">
  </picture>
</p>

# AlienOS App API & SDK: Capability-Injected Two-Tier Application Interface

- **Status**: Approved v4.4 (v4.0 reached unanimous APPROVE across independent reviews; v4.1 folded in LOW clarifications; v4.2 recorded post-implementation adversarial hardening; v4.3 records subsequent normative hardening, including canonical bytewise `map-keys` snapshot pagination order, strict `AppSpec.roles` launch intersection, boolean `derive` + explicit `mask` validation, trusted `endpoint-response` `ok` boolean, and staged-transfer sequence reservation / ceiling quarantine; v4.4 records the SDK and kernel security hardening of section 1.4: borrowed-slot `K` stripping, the `derive-oneshot` stat-rights rule, the host fault boundary, fail-closed malformed programs, the per-domain live-frame quota, the per-sender reservation cap, and foreign frame non-disclosure)
- **Companion**: [`docs/ALIEN-OS-DESIGN.md`](ALIEN-OS-DESIGN.md) (Layer 0/1/2 architecture and the 15 Layer-0 syscalls), [`docs/ALIEN-OS-FORMAL.md`](ALIEN-OS-FORMAL.md) (38/38 headline invariants, 215 public / 389 total theorems in Init-only Lean 4.36.0, 0 `sorry`), and [`examples/alien_os/README.md`](../examples/alien_os/README.md) (runnable prototype).
- **Scope**: the official programming interface for AlienOS applications (Tier 1), the system and driver interface (Tier 2), a portable reference microkernel, a capability-gated VFS, a stateful kernel-service ABI for multi-domain hosts, a host adapter, and three sample applications.
- **Invariants**: zero ambient authority; every SDK module except the host adapter compiles under `--caps none`; zero external dependencies; Wave R0 caps (every `lib/**/*.aln` file `<= 2,000` LOC, every function `<= 150` LOC, `max-waivers 0`); general-purpose open-source content only.

---

## 1. Goals, Non-Goals & Trust Model

### 1.1 Goals

1. **No ambient authority.** An application receives everything it may touch in one injected context. There is no global filesystem, environment, clock, console or network.
2. **Two tiers.** Tier 1 (`os`) is the application API. Tier 2 (`os_sys`) is the typed system and driver API over the 15 Layer-0 syscalls plus named service calls.
3. **Pluggable drivers.** The same unmodified application runs on three backends:
   - The portable reference microkernel `os_ref` (pure; native and `wasm32-web`).
   - The AlienOS Layer-1 demo kernel in `examples/alien_os/` (pure; native and `wasm32-web`).
   - The host adapter `os_host` over a scoped host directory on Linux and macOS.
4. **Multi-domain hosts.** A stateful kernel service (`os_service`) with a declarative boot manifest lets any multi-domain application suite describe its topology as data and drive the kernel through a bounded, retry-safe request ABI.

### 1.2 Non-Goals

POSIX compatibility, file descriptors, `fork`, signals, blocking I/O, and hardware isolation (Layer 0 MMU/IOMMU enforcement is tracked in [`docs/ALIEN-OS-DESIGN.md`](ALIEN-OS-DESIGN.md)).

### 1.3 Trust Model

- **Kernel driver (`os_ref`, the demo driver)**:
  - *Trusted for*: All authorization decisions.
  - *Holds kernel state*: Yes (it is the state).
- **Tier 1 scheduler (`os-run` in `os`)**:
  - *Trusted for*: Executing app requests, the per-run handle registry, console capture.
  - *Holds kernel state*: Yes, never exposed to the app.
- **Launchers, service, host adapter, shell (Tier 2 callers)**:
  - *Trusted for*: Minting the initial grants they were configured with.
  - *Holds kernel state*: Yes (explicitly threaded).
- **Broker host of the stateful service**:
  - *Trusted for*: Mapping callers (for example Web Workers) to domains, supplying fresh boot ids.
  - *Holds kernel state*: No (opaque compartment, section 10).
- **Applications**:
  - *Trusted for*: Nothing.
  - *Holds kernel state*: **Never**.

Key trust invariants:

- **Applications never hold kernel state.**
  - An app is a pure *program* that returns requests and continuations (section 4.1); the scheduler applies each request through the driver and feeds the result to the continuation.
  - A continuation can capture old results (for example a moved frame handle) and submit them again, which answers `ERR_MOVED`. Because the app never holds a state value, it cannot fork, roll back, or replay kernel transitions.
- **Handles are registered names.**
  - A handle is a value naming a kernel slot plus SDK attenuation (path, mask, fixed destination).
  - The scheduler only accepts handles it issued in this run (launch grants and handles returned by earlier requests), compared by value; any app-constructed or modified handle fails `ERR_PERM` before reaching the driver.
  - The driver independently re-checks owner, liveness, epochs, generation, rights, and prefix.
- **Pure Tier 2 callers can fork.**
  - Code that threads kernel state explicitly (launchers, tests, the shell) is trusted system code, where forkable pure simulation enables deterministic replay and property tests.
  - Irreversible transitions are enforced where one party owns the state: the scheduler for apps and the kernel compartment for the service.

### 1.4 Security Guarantees (Summary)

Each guarantee below is normative, specified in the section named, and pinned by a negative regression in `tests/os_app_api_test.aln`:

- **Borrowed authority stays borrowed (section 4.7)**: a child derived from a launcher-borrowed handle through `os-derive`, `os-subdir` or `os-derive-oneshot` (`DirCap` and `TxCap`) has `K` (64) cleared, so an app can never bump the epoch of an object it was only lent.
- **No `G`-only stat oracle (section 4.7)**: `os-derive-oneshot` on a `DirCap` needs SDK `R` or `W` before its `fs_stat`, the same rule `os-open-at` applies.
- **Hosts survive faulting apps (sections 4.1 and 11.3)**: `os-host-run` runs each app behind an `xa-try` boundary, and the scheduler ends any malformed or forged program with exit `1` and `ERR_ARG`; in both cases nothing is committed.
- **No single domain exhausts physical frames (section 9.3)**: every domain, including a zero-capability `sandbox`, is charged for the frames it owns, has staged, or has sent but not yet seen received, and is held to half of the frame table (128 of 256 frames); `ipc_recv` refuses to take a receiver past its quota. Neither parking frames in another domain's queue nor receiving can lift a domain above its share, so other domains can always allocate and move frames.
- **No single sender monopolizes a channel queue with reservations (section 6.2)**: a sender holds at most half of the queue bound (32 of 64) in uncommitted staged reservations.
- **Foreign frames are opaque (section 6.3)**: a frame handle presented by a domain instance that never handed the frame on fails one uniform `ERR_PERM`, whatever the frame's state, existence or move count; only the owner and the tombstoned former owner instances are told `ERR_MOVED`.

---

## 2. Module Architecture

- **[`lib/os_sys.aln`](../lib/os_sys.aln)** *(Tier 2 · caps `none`)*: Rights, error codes, 52-bit counters, `Principal`, `OsDriver`, typed wrappers for the 15 syscalls and the service calls, `os-trap` immutability enforcement on failed traps, and zero-cons `os-vec-push` (one allocation and one block copy; first an affine `vec-make` copy, which cut forced GCs by 39.5% on the 40-iteration Wasm32 workload, `68,802 -> 41,606`, now the builtin `vec-push`, 1.8x faster per append on Wasm32).
- **[`lib/os.aln`](../lib/os.aln)** *(Tier 1 · caps `none`)*: Handles, `AppCtx`, `OsProg` programs, request constructors, sequencing macros, role-intersecting launchers (`os-launch` / `os-launch-for`), and the scheduler `os-run` with O(1)-amortized effect/console accumulation (2.54x faster on 1,000-write + 1,000-line runs, 7,133 to 2,808 us/run).
- **[`lib/os_vfs.aln`](../lib/os_vfs.aln)** *(driver · caps `none`)*: Single-pass strict canonicalizer (`segs-ok-p`), segment-exact scopes, immutable prefixes, order-independent manifest loader (`init-files`), fused 12-guard CAS writes, quotas, list-only root (-73.4% native VFS microbenchmark, 9.91 to 2.64 ms; -53.4% WASI). A single-pass segment scan, an ancestor-skip bound and affine map builds later cut the [`bench/alien_os/vfs.aln`](../bench/alien_os/vfs.aln) run (50 manifest boots plus 1,500 CAS rewrites, digests `38400 2269`) from 1.388 to 1.138 ms native `-O2` and from 38.288 to 23.573 ms on Node WASI (single-CPU before/after medians from the VFS hardening work; not yet in a committed results file).
- **[`lib/os_ref.aln`](../lib/os_ref.aln), [`lib/os_ref_index.aln`](../lib/os_ref_index.aln), [`lib/os_ref_ipc.aln`](../lib/os_ref_ipc.aln), [`lib/os_ref_life.aln`](../lib/os_ref_life.aln)** *(driver · caps `none`)*:
  - Reference microkernel: manifest boot, principals, slots, unified capability index (`ci/slot-valid-p`), one-shot caps, shifted 64-entry audit ring (`ref-audit` drops the oldest line with the builtin `vec-tail` / `vec-push` block copies, 5x faster on Wasm32 than a 64-element vector literal), affine vector IPC queues with single-pass sorted `evq-merge`, direct and staged IPC with sequence reservation and ceiling quarantine, frame tombstones, the per-domain frame quota and per-sender reservation cap, lifecycle with effect-free recovery hydration under queue pressure, `framed_ro`, effects, a trap dispatcher that picks the op family with one jump on the op name's first byte, launcher. The 100-cycle crash, reclaim and rehydration simulator in the pinned [`bench/alien_os/results.json`](../bench/alien_os/results.json) snapshot runs in 0.816 ms native and 12.007 ms on Wasm32.
- **[`lib/os_service.aln`](../lib/os_service.aln)** *(service · caps `none`)*: Pure stateful dispatcher behind `os_k_boot` / `os_k_exec` / `os_k_read`, paginated snapshots.
- **[`lib/os_host.aln`](../lib/os_host.aln)** *(adapter · caps `!fs-ro !fs !try`)*: Loads a scoped host directory into the reference kernel, runs an app, commits its VFS writes back.
- **[`examples/alien_os/os_app_driver.aln`](../examples/alien_os/os_app_driver.aln)** *(driver · caps `none`)*: Trap binding for the AlienOS Layer-1 demo kernel (`os_kernel.aln`) and its launcher.
- **[`examples/alien_os/os_apps.aln`](../examples/alien_os/os_apps.aln)** *(apps · caps `none`)*: `app-cat`, `app-pipe`, `app-monitor`, importing only `os` and `str`.

Dependencies (acyclic): `os_sys <- os <- apps`; `os_sys <- os_vfs <- os_ref <- os_ref_ipc <- os_ref_life`; `os_ref* <- os_service`; `os_ref* + os <- os_host`; `os_kernel + os_sys + os <- os_app_driver`.

The reference kernel keeps a private [capability index](../lib/os_ref_index.aln) on live state:

- Derive quota checks, durable receive lookups, and selection of the oldest invalid unreserved slot no longer sort or scan the capability table, and `ref-slot-valid-p` delegates directly to `ci/slot-valid-p` so validity scans avoid allocating error strings.
- Revocation visits the affected slots and their descendants, and changing eviction eligibility can walk the ordered queue (at most 512 slots).
- The index is excluded from service replies and diagnostic snapshots (which are not kernel checkpoints); a low-level state without a matching index falls back to the original table checks. Indexed vs unindexed differential verification passes with 0 diffs across 106,237 transitions; its pre-index baseline runs behind a reference implementation of the section 6.3 and 9.3 frame rules (plain table scans), and a scripted probe drives every rule on both the indexed and the unindexed candidate. (Published suite baselines in `bench/alien_os/results.json` remain the archived reference capture; latest code timings reflect these optimizations separately.)

---

## 3. Common Conventions (`os_sys`)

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
| `ERR_MOVED` | Frame handle used after move, release, unmap, abort or reclamation (told only to the frame's owner or a tombstoned former owner, section 6.3). |
| `ERR_PERM` | Not the owner, not the required principal, a handle not issued by the scheduler, or a frame handle the caller does not hold. |
| `ERR_ENOENT` / `ERR_EXIST` | Missing file, directory, or DNS name; file exists on create, or file/directory conflict. |
| `ERR_CAS` | `(boot_id, expected_rev)` precondition failed. |
| `ERR_QUOTA` | Per-file, total byte, or file-count quota exceeded. |
| `ERR_RO` | Immutable prefix or the `framed_ro` latch forbids the operation. |
| `ERR_ONESHOT` | One-shot slot used for delegation, a non-consuming op, or outside its argument. |
| `ERR_DST` / `ERR_SIZE` | IPC destination not in `allowed_dst`, or payload over `max_bytes` (direct and staged). |
| `ERR_LIMIT` | Bounded table, effect queue, step budget, per-domain frame quota, per-sender reservation cap, or 52-bit counter exhausted. |
| `ERR_NOSYS` | Op not implemented by this driver profile (section 9.4). |
| `ERR_KIND` | Handle kind does not fit the request. |
| `ERR_CORRUPT` | On-media checksum, AEAD tag, wire framing, policy floor, or manifest integrity check failed. |
| `ERR_SIG` | A required signature is missing, below threshold, of a disabled role, or a trusted key's signature fails ([boot, packages & keystore design](ALIEN-OS-BOOT-PKG-KEYSTORE-DESIGN.md)). |
| `ERR_ROLLBACK` | A floor, epoch or freshness record would move backwards, or a same-generation fork or an unauthorized successor was presented. |
| `ERR_DEV_FAULT` | Device-reported failure, bus or IOMMU fault, or quarantine ([HW-HAL design](ALIEN-OS-HW-HAL-DESIGN.md) Section 4.2). |
| `ERR_DEV_TIMEOUT` | A bounded device wait expired (HW-HAL design Section 4.2). |
| `ERR_NET_RESET` | A network transport, TLS handshake, or interface reset or refused the connection ([AlienNet](ALIEN-OS-NETWORKING-DESIGN.md) Section 11). |
| `ERR_NET_TIMEOUT` | A network resolution, connect, handshake, read, write, or persist deadline expired. |
| `ERR_NET_PROTO` | A network peer or resolver violated a protocol or framing rule. |

### 3.3 Exact 52-bit Counters & Length Bounds

Ids, epochs, generations, revisions, ticks, sequence numbers, boot ids and request ids are integers in `0 .. 2^52 - 1` (exact in JSON and JavaScript):

- **Overflow behavior**: `(os-ctr-next n)` returns `n + 1` or `-1` at the limit; callers fail closed with `ERR_LIMIT` and leave state unchanged, except object epochs (which retire the object permanently) and domain generations (which move the domain to `FAILED`).
- **String bounds (`ERR_ARG` beyond)**: domain, object, role and label names `<= 64` bytes of `[A-Za-z0-9._-]`; paths `<= 1024`; frame payloads `<= 4096`; audit lines `<= 256` (truncated).

### 3.4 Principals

`(struct Principal (boot-id i64) (dom str) (gen i64))`. Every trap verifies the principal before reading any other argument; `kernel` and `init` are the **operator** principals:

- **Liveness**: a principal is *live* iff `boot-id` equals the kernel boot id, `dom` exists and `gen` equals its current generation; otherwise `ERR_PRINCIPAL`.
- **State check**: a live principal whose domain is not `RUNNING` gets `ERR_STATE` except for the lifecycle ops that name it as target.

### 3.5 Driver Interface

```lisp
(struct OsDriver
  (name str) (profile i64)
  (trap (fn (any Principal str (vec any)) (vec any)))   ; (kst p op args) -> #(kst' ok payload)
  (drain (fn (any) (vec any))))                          ; (kst) -> #(kst' effects)
```

- **`trap` contract**: pure and deterministic; arguments are positional (wrong count or type is `ERR_ARG`; unknown op is `ERR_NOSYS`).
  - On failure (`ok = nil`) it MUST return the input `kst` unchanged, with no exception (drivers whose native kernel logs denials discard that state).
  - An operation whose *outcome* is an unexpected state change (a quarantined staged commit, section 6.2; a recovery ending in `FAILED`, section 8) is reported as success with a structured outcome map.
- **`drain`**: returns and clears the pending effect records (section 9.2).
- **`os-trap`**: validates the result shape and enforces input `kst` immutability on failed driver traps; a malformed driver result becomes `ERR_STATE` with the original input state unchanged.

---

## 4. Tier 1: Standard App API (`os`)

### 4.1 Programs, Results and Entry Contract

```lisp
(data OsProg (OsDone (code i64) (msg str)) (OsStep (req OsReq) (k (fn (OsRes) OsProg))))
(struct OsReq (op str) (args (vec any)))
(struct OsRes (ok bool) (val any) (err str))
(struct AppCtx (role str) (args (list str)) (bag (map str any)))
(struct AppSpec (name str) (doc str) (roles (list str)) (main (fn (AppCtx) OsProg)))
```

- **Combinators**: `(os-do req k)` builds a step; `(os-exit code msg)` ends the program.
  - `(os-let ((x req) ...) body...)` binds each successful value in sequence and exits with code `1` and the error on the first failure.
  - `(os-try (r req) body...)` binds the full `OsRes` so the app can handle expected errors (used by the negative proofs in section 12).
- **Scheduler**: `(os-run drv kst launch spec fuel) -> RunOut` (`code`, `console`, `kst'`, `effects`, `steps`). Each step costs one unit of `fuel` (default 10,000); exhaustion ends the run with `ERR_LIMIT`. `launch` maps each role to `#(principal bag borrowed)`. `os-run` intersects `launch` strictly with `spec.roles` (`build-roles`), and `os-launch-for` filters undeclared host rows before deriving any capabilities; invalid rows or grants (including non-boolean `derive` values or missing explicit `mask`) roll back atomically to the pre-launch `kst` (formalized in Lean 4 T17 [`launch_role_intersection_containment`](ALIEN-OS-FORMAL.md#wave-910-vfs-launcher--scheduler-rollback-invariants-t15-through-t18-kernelinvariantslean)).
- **Atomic step rollback & O(1)-amortized accumulation**: `trap`, `run-loop`, `oneshot-dir` (when `cap_derive` fails after `fs_stat`), and two-trap `advance` (`yield` followed by `clock_ns`) roll back atomically to pre-step state and pre-step effects on any failure or `> 1,024` effect-log overflow (formalized in Lean 4 T18 [`atomic_step_rollback_consistency`](ALIEN-OS-FORMAL.md#wave-910-vfs-launcher--scheduler-rollback-invariants-t15-through-t18-kernelinvariantslean)). Effects and console chunks use O(1)-amortized reversed-list accumulation (`push-effects`, `rev-list-to-vec`) without redundant bag-name sorting (2.54x faster on 1,000-write + 1,000-line runs: 7,133 to 2,808 us/run). `os-arg-or` guards `i >= 0` before indexing launch args.
- **Context**: an `AppCtx` is data containing launch arguments (never authority), the role name, and the role's CapBag. Handle registry keys (`hkey`) use length-prefixed injective field encoding (`enc-field`) to prevent delimiter collisions.
- **Fault boundary**: a runtime error raised by app code itself (for example a type error on a value it built) aborts the whole run like a domain fault; the pure scheduler has no catch boundary, so launchers hosting untrusted apps run them behind an effectful `xa-try` boundary. The host adapter does (section 11.3): a fault returns exit `1` with `ERR_STATE: app faulted: <first 200 bytes>` and commits nothing.
- **Malformed programs fail closed**: structs and ADTs are plain tagged vectors, so an app can return or forge ill-typed values. The scheduler checks every step and ends the run with exit `1` and `ERR_ARG: app returned a malformed program`, never a runtime trap, when a continuation returns a non-`OsProg` value, an `OsDone` carries a non-integer code or non-string message, or an `OsStep` carries a non-`OsReq` request (or one whose `op` is not a string or whose `args` is not a vector) or a non-function continuation.
- **Request allowlist**:
  - The scheduler accepts only the Tier 1 ops of sections 4.4 to 4.7 and `switch-role`, each with a fixed argument schema and required handle kinds and rights (list below).
  - Any other op name, including every raw Tier 2 syscall or service-call name, fails `ERR_NOSYS` before reaching the driver, so time, frames and lifecycle calls are reachable only through injected handles.

Tier 1 op allowlist:

- **`open-at`, `create-at`**: `DirCap` (`R` or `W`; `W` for create) -> Tier 2 `fs_stat` (open only).
- **`read`, `write`**: `FileCap` (`R` / `W`) -> Tier 2 `fs_read` / `fs_write`.
- **`list`**: `DirCap` (`R`) -> Tier 2 `fs_list`.
- **`attenuate-ro`, `subdir`, `derive`, `derive-oneshot`**: any slot handle (`G`; `derive-oneshot` on a `DirCap` also needs `R` or `W`) -> Tier 2 `cap_derive` (and `fs_stat` for `derive-oneshot` on a `DirCap`).
- **`revoke-slot`, `revoke-obj`, `inspect`**: any slot handle (`revoke-obj`: `K`) -> Tier 2 `cap_revoke`, `cap_inspect`.
- **`alloc-frame`, `read-frame`, `release-frame`**: none, `FrameCap`, `FrameCap` -> Tier 2 `mem_alloc_pages`, `frame_read`, `ipc_release_frame`.
- **`send-move`, `recv`, `pending`**: `TxCap` + `FrameCap` (`S`), `RxCap` (`V`), `RxCap` (`V`) -> Tier 2 `ipc_send_move`, `ipc_recv`, `ipc_wait`.
- **`now`, `timer-due`, `advance`, `timer`**: `ClockCap` (`R`, `R`, `X`, `X`) -> Tier 2 `clock_ns`, `yield`.
- **`print`, `println`, `console-text`**: `ConsoleCap` (`W`) -> Tier 2 none.
- **`inspect-domains`**: `InspectCap` (`R`) -> Tier 2 `dom_info`.

### 4.2 CapBag (Explicit Injection)

- **`"root"`** (`DirCap`): Directory with rights `R`, `RW` or `RWG`.
- **`"tx"` / `"rx"`** (`TxCap` / `RxCap`): Send endpoint with fixed destination; receive endpoint.
- **`"clock"`** (`ClockCap`): `R` reads time; `X` advances and arms timers.
- **`"console"`** (`ConsoleCap`): `W` appends to the captured console.
- **`"inspect"`** (`InspectCap`): `R` reads domain health and own-slot validity.

Typed lookups `os-bag-dir`, `os-bag-tx`, `os-bag-rx`, `os-bag-clock`, `os-bag-console`, `os-bag-inspect` return `(? Handle)`. There is no other source of handles.

**Roles.** `AppSpec.roles` lists the package's roles (for example `("main" "worker")`); the launcher binds each to a domain and a bag.

- `(os-switch-role name)` returns that role's `AppCtx`; subsequent requests run under that role's principal and registry partition.
- A role switch never adds authority to a role; it models two domains' threads interleaved in one deterministic schedule.

### 4.3 Handles

- **`DirCap`** (`slot path rights`): Kernel enforces slot rights and slot prefix; scheduler enforces `path` under prefix and `rights` mask.
- **`FileCap`** (`slot path rights rev boot create`): Kernel enforces slot, prefix, and CAS; scheduler enforces mask.
- **`TxCap` / `RxCap`** (`slot dst rights` / `slot rights`): Kernel enforces `S`/`V` and `allowed_dst`; scheduler enforces fixed `dst`.
- **`FrameCap`** (`handle`): Kernel enforces per-transfer id (section 6.3).
- **`ClockCap`, `ConsoleCap`** (`rights`): Enforced by scheduler (clock and console are unprivileged at Layer 0; tokens prevent ambient time or output).
- **`InspectCap`** (`slot rights`): Kernel `dom_info` (`R` on a `sysinfo` object) on the reference kernel; API-level token checked for principal liveness on the demo driver.
- **`Timer`** (`deadline`): Pure data.

Scheduler enforcement is trusted because the scheduler, not the app, holds the registry (section 1.3).

### 4.4 os-fs

- `(os-open-at dir rel mask)`: `rel` must pass the relative canonicalizer (section 7.1) or `ERR_PATH` before any trap. File rights are `dir.rights & mask`. The scheduler stats the file (`fs_stat`, needs `R` or `W`) to capture `rev` and `boot`; a missing file is `ERR_ENOENT`.
- `(os-create-at dir rel)`: `rel` is validated like `os-open-at` (`ERR_PATH`); no stat; `create = t`, `rev = 0`, rights `dir.rights & W`.
- `(os-read file)` (`R`) returns the text. `(os-write file text)` (`W`) is a CAS `fs_write` with `(file.boot, file.rev, file.create)` and returns a successor `FileCap` (`create = nil`, new `rev`). Concurrent writers, reboots or an existing file on create give `ERR_CAS` / `ERR_EXIST`.
- `(os-list dir)` (`R`) returns sorted child names.
- `(os-attenuate-ro dir)` derives a child slot with mask `R` (needs `G`). `(os-subdir dir rel mask)` validates `rel` (`ERR_PATH`) and derives a child slot whose kernel prefix is `dir.path/rel` (needs `G`); on drivers without prefix support it returns `ERR_NOSYS`.

### 4.5 os-ipc

- `(os-alloc-frame label data)` (`mem_alloc_pages` with one page; payload `<= 4096` or `ERR_SIZE`) returns a `FrameCap`, or fails `ERR_LIMIT` once the role's domain is charged its full live-frame quota (section 9.3), so an app in a zero-capability domain can never exhaust the frame table. `(os-recv rx)` likewise fails `ERR_LIMIT` (frame left queued) for a full receiver.
- `(os-send-move tx frame)` moves the frame to `tx.dst` (section 6.1) and returns the sequence number. The old handle is dead (`ERR_MOVED`).
- `(os-recv rx)` returns the oldest queued frame for the caller as a fresh `FrameCap`, or `nil`. `(os-pending rx)` returns the queue length (`ipc_wait`).
- `(os-read-frame frame)` returns the payload; `(os-release-frame frame)` frees it.

### 4.6 os-clock, os-console

- `(os-now clock)` (`R`) returns `clock_ns`. `(os-advance clock n)` (`X`, `1 <= n <= 10^6`) yields `n` ticks and returns the new time (rolling back atomically if `clock_ns` fails after `yield`). `(os-timer clock n)` (`X`) checks that `now + n` fits the 52-bit counter bound (`ERR_LIMIT` on overflow) and returns `Timer(now + n)`; `(os-timer-due clock timer)` (`R`) returns a bool. One tick is one virtual millisecond.
- `(os-print con s)` / `(os-println con s)` (`W`) append to the run's console (bounded to 64 KiB, `ERR_LIMIT` beyond). `(os-console-text con)` (`W`) returns the captured text. Output never reaches a host stream from inside an app; `RunOut.console` carries it to the launcher.

### 4.7 os-cap

- Tier 1 derivation always targets the caller's own domain (apps cannot name other domains; cross-domain grants are launcher or Tier 2 work).
- `(os-derive h mask)`: same handle kind, new slot, rights `h.rights & mask` (needs `G`).
- `(os-derive-oneshot h mask arg)`: one-shot slot (section 5.3).
  - On a `DirCap`, `arg` is a relative path; the scheduler stats it through the durable parent slot and returns a one-shot `FileCap` carrying that `rev` (`create = t` when absent), so the single read or CAS write needs no further stat.
  - The `DirCap` form needs SDK `R` or `W` (as `os-open-at` does) before the stat; a `G`-only handle fails `ERR_RIGHTS` for existing and absent files alike and mints no slot, so it learns neither existence nor revision.
  - On a `TxCap`, `arg` is a `FrameCap` and the result is a one-shot `TxCap`.
- `(os-revoke-slot h)` revokes `h`'s slot and, through the ancestor rule, all descendants; `(os-revoke-obj h)` (needs `K` and an unnarrowed prefix) bumps the object epoch.
  - A handle the launcher passed through without deriving (a *borrowed* slot such as a service's manifest receive slot) cannot be revoked by the app (`ERR_PERM`); borrowed authority is keyed run-wide by `(principal, kernel slot)` (`borrow-key`, rejecting legacy or delimiter-containing slot strings), so only launcher-derived slots belong to the app's lifecycle.
  - Children inherit that restriction: `os-derive`, `os-subdir` and `os-derive-oneshot` (`DirCap` and `TxCap`) on a borrowed handle clear `K` (64) from the requested mask (`derive-mask`), so neither the child handle nor its kernel slot can revoke the object and invalidate the borrowed slot or other domains' slots on it. Handles the launcher derived for the app keep `K`.
- `(os-inspect h)` returns `{slot, obj, rights, prefix, valid, reason}` for a slot the caller owns. `(os-inspect-domains insp)` returns `{name, state, gen, restarts, sup}` rows.

---

## 5. Tier 2: System & Driver API (`os_sys`)

### 5.1 The 15 Layer-0 Syscalls

Typed wrapper `sys-<name>`; positional arguments. Rights are checked on the named slot after principal verification:

1. **`mem_alloc_pages`** `(n label data) -> (vec handle)`: `1 <= n <= 16`, frames owned by caller; the caller's live frames plus `n` must fit its per-domain quota (section 9.3, `ERR_LIMIT`).
2. **`mem_unmap`** `(handle) -> t`: Owner, state `owned`; frame freed, handle tombstoned.
3. **`dma_alloc_pinned`** `(slot n) -> (vec handle)`: `W` on a `dma` object; frames pinned and charged to the same per-domain quota.
4. **`cap_derive`** `(slot to mask flags arg prefix) -> slot'`: Section 5.3.
5. **`cap_revoke`** `(slot mode) -> t`: `"slot"`: the owner, an operator, or the owner of a valid ancestor slot (the grantor chain). `"obj"`: owner, `K`, prefix `/` or object-wide.
6. **`cap_inspect`** `(slot) -> map`: Owner (stale and consumed slots stay inspectable until evicted).
7. **`ipc_send_move`** `(slot handle dst) -> seq`: Section 6.1.
8. **`ipc_recv`** `(slot) -> handle or nil`: Durable `V` on the channel; pops the caller's oldest queued frame.
9. **`ipc_wait`** `(slot) -> count`: Durable `V`; non-blocking.
10. **`domain_spawn`** `(name role) -> Principal`: Caller is an operator or has manifest role `supervisor`; child supervised by caller; names are never reused within a boot, so `FAILED` domains keep their entry and the 64-entry table is an operator-visible bound (`ERR_LIMIT`).
11. **`domain_kill`** `(name) -> t`: Caller supervises the target; performs `domain_begin_crash`.
12. **`irq_register`** `(slot) -> irq-id`: `I` on an `irq` object.
13. **`irq_ack`** `(slot) -> t`: IRQ registered by the caller through that slot's object.
14. **`clock_ns`** `(none) -> ns`: Unprivileged; `tick * 10^6`, saturating.
15. **`yield`** `(n) -> new tick`: Unprivileged; `1 <= n <= 10^6`.

### 5.2 Service Calls

- **VFS & memory**: `fs_read slot path`, `fs_stat slot path` (`{rev, size}`), `fs_write slot path data boot expected_rev create`, `fs_list slot path`, `frame_read handle`, `dom_info slot`.
- **Staged IPC**: `ipc_reserve_move slot handle dst`, `ipc_commit_detach xfer`, `ipc_abort_move xfer`, `ipc_release_frame handle`.
- **Lifecycle & service**: `domain_begin_crash dom`, `domain_begin_recovery dom`, `domain_finish_respawn dom`, `domain_fail dom`, `latch_ro`, `reboot boot_id` (service only), `snapshot slot table after` (service only).
- **Device (HW-HAL Tier-2)**: `dev_mmio_map slot map_off map_len perm`, `dev_dma_map slot frame iova len perm`, `dev_dma_unmap slot iova len`, `dev_dma_lend slot frame iova len perm` (kernel-side lender only), `dev_reset slot`. Each returns a `DevOutcome` payload `(tag error_token value diag)`; typed wrappers live in `lib/os_dev.aln`, and drivers without these services answer `ERR_NOSYS` ([HW-HAL design](ALIEN-OS-HW-HAL-DESIGN.md) Sections 4.2 and 7.3).

### 5.3 Slots, Validity, Derivation & One-Shot Caps

Slot record: `id obj obj_epoch owner owner_gen boot_id rights slot_epoch flags arg prefix parent depth active`.

- `prefix` is the **resource confinement**: a canonical path for `vfs` objects (`/` is the whole VFS), `""` for other objects. It is allowed on durable slots.
- `arg` is the **one-shot argument**, non-empty iff `flags & CAP_FLAG_ONESHOT` (`CAP_FLAG_ONESHOT = 1`). A slot is **durable** iff `flags == 0`.

**Validity**, checked in this order with the first failure reported:

1. **Existence & owner**: the slot exists (`ERR_REVOKED` if unknown or evicted) and `owner == caller.dom` (`ERR_PERM`), so a non-owner learns nothing about foreign slots.
2. **Ancestor chain (depth `<= 8`)**: for the slot and each ancestor up to the root:
   - Exists (`ERR_REVOKED` if evicted) and is `active` (`ERR_REVOKED`).
   - Matches kernel `boot_id`, its owner's current `owner_gen`, and an owner domain that is not `FAILED` (`ERR_STALE`); its object exists, is not retired, and matches `obj_epoch` (`ERR_STALE`).
   - Checking ancestors in full means a grantor's crash (generation bump) or revocation invalidates every descendant, including slots held by other domains.
3. **Rights**: `rights & req == req` (`ERR_RIGHTS`).
4. **Scope**: VFS paths must be segment-exactly under `prefix` (`ERR_PATH`); one-shot slots must match `arg` exactly (`ERR_ONESHOT`).

**`cap_derive(slot, to, mask, flags, arg, prefix)`**:

- **Preconditions**: parent is valid with `G` and durable (one-shot parents fail `ERR_ONESHOT`); `to` is a `RUNNING` domain; parent depth `< 8` (`ERR_LIMIT`).
- **Child fields**: inherits `obj` and `obj_epoch` from parent, sets `owner = to`, `owner_gen = to.gen`, current `boot_id`, `parent = slot`, `depth + 1`, and rights `parent.rights & mask`.
- **Prefix**: child `prefix` defaults to parent's (a given prefix must be canonical and segment-exactly under parent's, `ERR_PATH`; non-VFS requires `""`).
- **One-shot**: with `CAP_FLAG_ONESHOT`, `G` and `K` are stripped (`rights & ~96`), and `arg` must be non-empty (canonical path under child prefix for VFS, or frame handle id for channels).

**One-shot use table.** A one-shot slot is consumed (`active = false`, `slot_epoch + 1`) in the same transition as its first *authorized and successful* use; a failed or unauthorized use does not consume it:

- **`fs_read`, `fs_write`**: one-shot accepted (`yes`), scoped argument `path`, consumes `yes`.
- **`ipc_send_move`, `ipc_reserve_move`**: one-shot accepted (`yes`, sender slot), scoped argument `handle`, consumes `yes`.
- **`fs_stat`, `fs_list`, `ipc_recv`, `ipc_wait`, `cap_derive`, `cap_revoke "obj"`, `dom_info`, `snapshot`, `dma_alloc_pinned`, `irq_*`**: one-shot rejected (`ERR_ONESHOT`).
- **`cap_inspect`, `cap_revoke "slot"`**: one-shot accepted (`yes`), scoped argument none, consumes `no`.

Destination receive authority is always a durable `V` slot; one-shot slots never count for it. Under `framed_ro`, consuming uses fail `ERR_RO` (consumption is a state write).

**Revocation:**

- **`cap_revoke "slot"`**:
  - Deactivates one slot and always increments `slot_epoch` (including on an already consumed one-shot slot, so revocation between reserve and commit quarantines the staged frame); descendants fail rule 2.
  - Allowed for the owner, an operator, or the owner of any valid ancestor slot; any other caller gets `ERR_PERM` without learning slot state.
- **`cap_revoke "obj"`**: requires `K` and a prefix of `/` (VFS) or `""`; bumps the object epoch (retiring it at the 52-bit limit).
- **Operator revocation marks**: when called by an operator, `revoke "obj"` marks the object `op_revoked`, and `revoke "slot"` on a manifest `default_caps` slot records `(dom, index)` in `op_revoked_slots`. Non-operator revocations set no marks (section 8).

**Eviction:**

- The cap table holds `<= 512` slots, and `cap_derive` fails `ERR_LIMIT` when the target domain already holds 128 valid slots (hydration is exempt), so no single domain can fill the table.
- When full, invalid slots (inactive, stale or consumed) are evicted oldest id first, except slots named by a live staged reservation (never evicted); a descendant of an evicted slot fails rule 2 as `ERR_REVOKED`.
- Ids are never reused. If nothing is evictable, derive and hydration fail `ERR_LIMIT`.

---

## 6. Linear IPC

Frame states: `owned`, `queued`, `staged`, `free`, `reclaimed`. A channel object has `allowed_dst` (list of domains; empty means every domain except the sender) and `max_bytes` (default 4096), and a bounded queue (`<= 64` entries, counting reservations).

### 6.1 Direct Move

`ipc_send_move(slot, handle, dst)` validates preconditions, commits atomically, and delivers via `ipc_recv`:

- **Preconditions**: live principal; sender slot valid with `S` (one-shot: `arg == handle`); `handle` is current, owned by caller, state `owned` (tombstoned id: `ERR_MOVED`; a frame the caller neither owns nor formerly owned: `ERR_PERM`, section 6.3); `dst != caller` (`ERR_ARG`); `dst` in `allowed_dst` (`ERR_DST`).
- **Size & queue bounds**: payload `<= max_bytes` (`ERR_SIZE`); queue not full, `moves + 2 <= 2^52 - 1`, and `next_ipc + map-len(xfers) < 2^52 - 1` (`send-seq-room-p`, reserving one sequence number per outstanding staged transfer; `ERR_LIMIT` beyond).
- **Receiver check**: `dst` is `RUNNING` and holds a valid durable `V` slot on the same channel object (`ERR_PERM`; this discloses to a sender with `S` whether a listed destination can receive, accepted since `allowed_dst` is already known).
- **Atomic commit**: tombstones the handle (records the sending instance and its last generation in the frame's `tombs` map), increments `moves + 1`, sets `owner = dst` and `state = queued`, and appends `(seq, fid, dst)` to the channel queue. The frame stays charged to the sender (section 9.3) until it is received.
- **Queued frames**: inaccessible while queued (`frame_read`, `ipc_send_move`, `ipc_release_frame`, `mem_unmap` fail `ERR_STATE` for `dst`, `ERR_MOVED` for the sender's old handle, and `ERR_PERM` for every other domain).
- **Receive (`ipc_recv`)**: pops `dst`'s oldest entry, verifies `queued` + `owner == dst` (else drops as stale), sets `state = owned`, and issues `fid@moves`, moving the frame's quota charge from the sender to `dst`. When `dst` is already charged its full quota it fails `ERR_LIMIT` instead, with state unchanged (the frame stays queued for it until it releases frames). Old sender handles fail `ERR_MOVED`; a guessed successor fails `ERR_PERM`.

### 6.2 Staged Two-Phase Move

For hosts that move the backing memory externally (a `Transferable` buffer between Workers, or DMA):

1. **`ipc_reserve_move(slot, handle, dst)`**: runs every direct-move check (including `send-seq-room-p` sequence headroom reservation so a valid reservation can always commit), tombstones the handle, sets `state = staged`, records `{xfer, fid, src, src_gen, dst, dst_gen, chan, chan_epoch, slot, slot_epoch}` (`slot_epoch` after any one-shot consumption), and reserves one queue entry.
   - **Per-sender cap**: after the direct-move checks, a sender that already holds its cap of pending reservations (half the queue bound, 32 of 64, across all channels; section 9.3) fails `ERR_LIMIT` with state unchanged. A single sender therefore never pins a whole shared queue with reservations it never commits; other senders keep the rest, and commit, abort, quarantine or a crash of the sender frees its share. Direct sends are not capped: their entries belong to the receiver, which drains them with `ipc_recv`.
   - `owner` stays `src` while staged, but every sender handle fails `ERR_MOVED`. Returns transfer id `x:fid@k` (separate namespace from handle ids) and emits `ipc_transfer`.
2. **External move**: the broker performs the external move only after reserve succeeded.
3. **`ipc_commit_detach(xfer)`**:
   - **Pre-ownership checks** (fail retryably with state unchanged and frame still `staged`): invalid principal (`ERR_PRINCIPAL`), caller other than the reserving instance or unknown/foreign id (`ERR_PERM` / `ERR_STATE`), or full effect queue (`ERR_LIMIT`).
   - **Re-validation**: recorded sender slot and ancestors pass rule 2 (a one-shot slot whose only change is this reservation's consumption, detected via `slot_epoch`, counts as active) and explicitly still carry the `SEND` right (`ERR_RIGHTS` otherwise); `dst` is `RUNNING` with `gen == dst_gen` and a valid durable `V` slot; channel epoch unchanged.
   - **On pass**: if `next_ipc` is at the 52-bit ceiling (possible only on legacy overcommitted states), fails retryably with `ERR_LIMIT`; otherwise atomically sets `owner = dst`, `state = queued`, `moves + 1`, turns the reservation into `(seq, fid, dst)`, and returns `{outcome: "committed", seq}`.
   - **On failure**: moves the frame to kernel custody (`state = reclaimed`, payload cleared, reservation dropped, effect `ipc_quarantine`) without consuming an IPC sequence number (so ceiling states can still quarantine), and **succeeds** with `{outcome: "quarantined", error}` so there is never a second owner.
4. **`ipc_abort_move(xfer)`** (sender principal, only while `staged`): atomically deletes the transfer record, releases its reserved queue entry, and sets `state = owned` under fresh handle `fid@(k+1)` (`moves + 1`).
   - A successful or quarantining commit likewise retires the transfer id; replaying a retired id fails `ERR_STATE` with no change.
   - The broker MUST only abort when it has not started the external move (a broker obligation the kernel cannot observe).
5. **`ipc_release_frame(handle)` / `mem_unmap(handle)`**: current owner, state `owned`; `state = free`, payload cleared, handle tombstoned.
6. **Latch interaction**: commit and abort are not on the `framed_ro` allowlist, so latching freezes staged transfers (fail closed, never a second owner) until a reboot or a crash of the sender domain reclaims them.

### 6.3 Per-Transfer Handle Ids

A frame handle id is `fid@k`, where `k` is the frame's move count at issue. A handle is *current* iff the frame is `owned`, the caller owns it, and `k == moves`. Ownership is checked first, so the answers below never depend on state the caller is not entitled to see:

- **Owner**: any older id fails `ERR_MOVED`; an id with `k > moves` was never issued and fails `ERR_PERM`; a freed (or, for the kernel, reclaimed) frame fails `ERR_MOVED` for every id; a staged frame fails `ERR_MOVED` and a frame queued for the caller fails `ERR_STATE`.
- **Former owner**: each hand-off by a live instance to a different owner (direct send, commit, or a commit quarantine into kernel custody) records in the frame's `tombs` map the previous owner's domain name, its instance generation and the frame generation it last held (one entry per domain, the newest instance). That same instance presenting an id with `k` at most that generation fails `ERR_MOVED` (`handle ... used after move`) whatever the frame's current state; a later generation fails `ERR_PERM`, so a former owner learns nothing about later moves. The bound is the last generation held, not the exact set: an id below it that a third domain held in between also answers `ERR_MOVED`, which discloses nothing, because every generation up to the instance's last one is provably dead. Crash reclaims tombstone nobody, and a respawned successor (a new generation) is a different instance: its predecessor's frames, reclaimed or handed on, answer `ERR_PERM`, as does an unreceived queued frame for a receiver that crashed.
- **Any other domain**: one uniform `ERR_PERM` (`frame handle ... is not held by caller`) for every id, whether the frame is owned, queued, staged, free, reclaimed, evicted or was never issued. A domain without authority over a frame cannot probe its existence, its state or its move count. This holds through every handle op (`frame_read`, `mem_unmap`, `ipc_release_frame`, and `ipc_send_move` / `ipc_reserve_move` once the sender slot passed).
- **Eviction**: an evicted frame keeps no tombstone, so after eviction every id on it fails `ERR_PERM`, including for its last owner.
- Ids are never reused, so a frame returning to its first owner arrives under a new id and the old one keeps trapping.

### 6.4 Crash Interaction

When a domain begins crashing:

- Its `owned` and `queued`-to-it frames go to kernel custody (`reclaimed`, `owner = kernel`, no tombstone), and its queue entries are dropped; reclaimed frames are charged to nobody, including the senders of the queued ones. Frames it sent that are still queued for a live receiver stay deliverable and stay charged to its domain name, so its successor carries them until they are received.
- Staged transfers it sent are reclaimed; staged transfers addressed to it stay `staged` with a dead reservation, so commit fails (reclaim) and abort returns the frame to the sender.

---

## 7. Canonical Capability-Gated VFS (`os_vfs`)

### 7.1 Canonical Paths

- **Syntax**: Absolute `/` or `/seg(/seg)*`; relative `seg(/seg)*`. Each `seg` is 1..255 bytes of printable ASCII (`0x20..0x7e`), none `/` or `\`, and not `.` or `..`; total `<= 1024` bytes, `<= 32` segments. Validated in a single pass (`segs-ok-p`).
- **Rejection & containment**: the canonicalizer **rejects** (never rewrites) anything else (`..`, `.`, `//`, trailing `/`, NUL or control bytes). Containment is segment-exact: `p` is under `q` iff `q == "/"`, `p == q`, or `p` starts with `q + "/"`. Manifest initialization (`init-files`) checks ancestor conflicts against the whole input map in one pass (proved order-independent in Lean 4 T15 [`vfs_ancestor_conflict_order_independent`](ALIEN-OS-FORMAL.md#wave-910-vfs-launcher--scheduler-rollback-invariants-t15-through-t18-kernelinvariantslean)), and fused 12-guard `os-vfs-write` guarantees zero mutation on rejection (Lean 4 T16 [`vfs_write_no_mutation_on_reject_and_quota`](ALIEN-OS-FORMAL.md#wave-910-vfs-launcher--scheduler-rollback-invariants-t15-through-t18-kernelinvariantslean)); together these single-pass paths cut pure VFS microbenchmark latency by 73.4% natively (9.91 to 2.64 ms) and 53.4% under WASI.

### 7.2 Mounts, Quotas & Root

- **Immutable prefixes** (manifest, for example `/etc`): writes under them fail `ERR_RO`. `initial_vfs` populates them at boot (revision `1`).
- **Root is list-only**: `/` can be listed, never read or written (`ERR_ARG`). Directories are implicit.
- **Shape**: a write fails `ERR_EXIST` if `path` is a proper prefix directory of an existing file or a proper ancestor of `path` is a file; `initial_vfs` is checked the same way.
- **Quotas**: `quota_file` (default 65,536 bytes), `quota_total` (default 1 MiB) and `max_files` (default 256) are checked on post-write values (`ERR_QUOTA`).
- `fs_list` of a missing directory is `ERR_ENOENT`; of a file is `ERR_ARG`.

### 7.3 Access Rules & CAS

All `fs_*` ops require a VFS slot whose prefix contains `path` (segment-exact): `fs_read` needs `R`, `fs_stat` needs `R` or `W`, `fs_list` needs `R`, and `fs_write` needs `W`.

- **CAS preconditions**: `fs_write(slot, path, data, boot, expected_rev, create)` succeeds only if `boot` equals the kernel boot id (`ERR_CAS`) and either `create` with the file absent and `expected_rev == 0`, or not `create` with the file present at `rev == expected_rev` (`ERR_EXIST`, `ERR_ENOENT`, `ERR_CAS`).
- **Commit effect**: sets `rev` to the next VFS-global revision (never repeated within a boot) and emits `{kind: "vfs_write", path, rev, size}`.

---

## 8. Domain Lifecycle

- **`domain_begin_crash dom`** *(operator, or `dom`'s supervisor via `domain_kill`)*:
  - `RUNNING` -> `QUIESCING`: `gen + 1` (exhausted: `FAILED`); section 6.4 frame handling; effect `crash_domain`.
  - `QUIESCING` or `RECOVERING` -> `FAILED`: a crash during recovery is terminal; effect `fail_domain`.
- **`domain_begin_recovery dom`** *(`init` only)*:
  - `QUIESCING` -> `RECOVERING` or `FAILED`: if `restarts >= restart_budget` (default 8), requires effect-queue room (`ERR_LIMIT` if full) and transitions to `FAILED` with effect `fail_domain` and result `{outcome: "FAILED"}`; otherwise hydrates without emitting an effect record and returns `{outcome: "RECOVERING"}` even under effect-queue pressure.
- **`domain_finish_respawn dom`** *(`init` only)*:
  - `RECOVERING` -> `RUNNING`: `restarts + 1`; returns the new `Principal`; effect `respawn_domain`.
- **`domain_fail dom`** *(`init` only)*:
  - any state except `FAILED` -> `FAILED`: effect `fail_domain`.

Lifecycle invariants:

- **Every transition to `FAILED`** (crash during recovery, budget exhausted, generation exhausted, `domain_fail` from any state) runs section 6.4 frame, transfer, and queue cleanup in the same transition. Rule 2 treats all slots owned by a `FAILED` domain as stale (and evictable), so its delegations die too.
- Protected domains `kernel` and `init` cannot be targeted (`ERR_PERM`). Lifecycle ops from any other caller fail `ERR_PERM`; from a wrong state `ERR_STATE`.
- The generation bump makes every slot owned by the old instance stale; descendants die by the ancestor rule.
- **Hydration** (inside `domain_begin_recovery`):
  - Re-mints the domain's manifest `default_caps` at the new generation, bound to each object's current epoch, skipping objects marked `op_revoked` and `(dom, index)` pairs in `op_revoked_slots`.
  - Object epochs and `framed_ro` are never reset; hydration is manifest-derived so it is allowed under `framed_ro`.
  - The successor principal is released only by `domain_finish_respawn`, so no request can run as the new instance while it is `RECOVERING`.

---

## 9. `framed_ro`, Effects, Retention & Conformance

### 9.1 `framed_ro`

`latch_ro` (operator only) or manifest `framed_ro: true` (or boot flag bit 0) sets the latch; there is no unlatch.

- **Monotonic across reboots**: once any boot of a service instance has latched, every later `reboot` boots latched as well (section 10.2), so a reboot can never clear it.
- **Admitted ops while set**: `clock_ns`, `cap_inspect`, `ipc_wait`, `fs_read`/`fs_list`/`fs_stat` (durable slots only), `frame_read`, `dom_info`, `snapshot`, `domain_begin_crash`, `domain_begin_recovery`, `domain_finish_respawn`, `domain_fail`, and `latch_ro` (no-op).
- **Denied ops**: every other op fails `ERR_RO` before any change, including `yield` (time is frozen).

### 9.2 Effects

Committed mutating ops append effect records `{id, kind, ...}` to a bounded kernel queue (`<= 64`); an op that would overflow it fails `ERR_LIMIT` before committing.

- **Kinds & IDs**: `vfs_write`, `crash_domain`, `fail_domain`, `respawn_domain`, `ipc_transfer`, `ipc_quarantine`, `latch_ro`, `reboot`. Ids are `boot_id.seq` (52-bit `seq`; exceeding the limit fails `ERR_LIMIT`), stable across retries.
- **Delivery**: the scheduler drains after every trap into `RunOut.effects` (bounded to 1,024; overflow ends the run with `ERR_LIMIT`); the service stores a response's effects with it. Hosts deduplicate by id, so retried reads are safe. Effects are data, never callbacks.

### 9.3 Bounded Retention

Reference kernel bounds: domains `<= 64`, objects `<= 64`, cap slots `<= 512`, frames `<= 256` (freed and reclaimed frames are evicted oldest first), queue `<= 64` per channel, effects `<= 64`, audit `<= 64` lines, service responses `<= 64`. The table sizes live in the kernel state's `limits` map (`caps`, `frames`, `queue`), which Tier 2 code may lower.

Per-principal shares of the shared tables, so no single domain can deny service to the others:

- **Cap slots**: `cap_derive` fails `ERR_LIMIT` when the target domain already holds 128 valid slots (section 5.3).
- **Live frames**: a domain is charged for every frame it owns in state `owned` or `staged` and every frame it sent that is still `queued` (in flight: the frame's tombstone for that domain holds the generation just before the current one). `ipc_recv` moves the charge from the sender to the receiver; freed and reclaimed frames are charged to nobody. `mem_alloc_pages` and `dma_alloc_pinned` fail `ERR_LIMIT` (`<dom> holds <n> of its <q> frames`, the caller's own charge only) when the charge plus the request exceeds the quota, and `ipc_recv` fails the same way when the receiver is already charged its full quota (the frame stays queued; state unchanged). The quota is `limits.dom_frames` when set, capped at `limits.frames`, else half of `limits.frames` rounded up (128 of 256). Sends, commits and aborts never change the sender's charge, so every domain stays within its quota and no single domain can hold more than its share of the table, whether by staging, by parking frames in other domains' queues, or by receiving. A sender therefore pays for frames a receiver has not taken yet, and a receiver at its quota must release frames before it can receive more. The check is O(1) while the whole frame table (or else the held-frame index) fits the quota; otherwise it counts the caller's charged frames among the indexed held frames, or scans the frame table on a state without the index.
- **Pending reservations**: `ipc_reserve_move` fails `ERR_LIMIT` when the sender already holds `limits.dom_xfers` pending reservations (capped at `limits.queue`), else half of `limits.queue` rounded up (32 of 64).

### 9.4 Conformance Profiles

`OsDriver.profile` bits: `1` core Tier 1, `2` generations, prefixes and one-shot caps, `4` lifecycle state machine, `8` staged IPC, `16` CAS VFS with mounts and quotas, `32` `framed_ro`, `64` effects. `os_ref` and the host adapter implement `127`. The demo driver implements `1` (section 11.2).

---

## 10. Stateful Kernel-Service ABI (`os_service`)

### 10.1 Pure Dispatcher

```lisp
(os-service-boot boot-id flags manifest)   -> #(svc response-json)    ; manifest: parsed map or nil
(os-service-exec svc endpoint req-json)    -> #(svc status)           ; status >= 0 committed req_id; < 0 pre-commit
(os-service-read svc req-id endpoint)      -> #(status response-json) ; read-only
```

- `svc` holds the kernel state, boot inputs, sticky latch bit, `last_req_id` (initially `-1`), and a ring of the last 64 responses, each recorded with its submitting endpoint and a trusted `ok` boolean (checked via shared `endpoint-response` on lifecycle refreshes instead of substring-scanning JSON).
- A failed boot (invalid `boot_id` or manifest) returns an **unbooted** `svc`, so `exec` answers `-5` and a corrected boot is accepted.
- Live multi-domain binaries built on this service must never export the stateless `os_step_json`; [`examples/alien_os/os_wasm.aln`](../examples/alien_os/os_wasm.aln) keeps `os_boot_json` / `os_step_json` for the existing single-user demo only.
- `endpoint` is an opaque id supplied only by the trusted broker (never parsed from the request): exec records it with the response, and read answers `-2` unless the reading endpoint matches.
- `(os-service-run svc reqs)` is the pure reference compartment: a tail-recursive loop over `#(endpoint request-json)` pairs, used by tests.

### 10.2 Normative ABI

- **Return-code ranges**: every response is at least 16 bytes, so the resize convention `-1 - len` is always `<= -17`; status codes use `-1 .. -16`.
- **`os_k_boot(boot_id, flags, man_ptr, man_len, out_ptr, out_cap) -> i64`**:
  - `boot_id` (`1 .. 2^52 - 1`) comes from the broker's persisted monotonic counter, so every boot and reboot uses a strictly larger id; `man_len == 0` selects the default topology.
  - Response `{ok, boot_id, principals: {dom: {boot_id, dom, gen}}, effects}`; returns length or `-1 - len` when `out_cap` is too small.
  - Re-calling with byte-identical inputs before any accepted request returns the stored response (resize retry); any other call after boot returns `-6` (already booted). Restarting uses the `reboot` op.
- **Broker obligations** (normative, modelled by `os-broker-*` in `os_service` and tested):
  - Authenticates each client endpoint (for example one Worker port per domain) and binds it to one principal, replacing any client-supplied principal.
  - Allocates `req_id` from one global monotonic counter (never accepting a client-supplied id), forwards response reads only to the endpoint recorded for that `req_id`, and refreshes principals only from boot, reboot, or `domain_finish_respawn` responses.
- **`os_k_exec(req_ptr, req_len) -> i64`**:
  - Request `{req_id, principal: {boot_id, dom, gen}, op, args}` parsed with `json/parse-unique` (duplicate keys rejected); `args` is a positional JSON array; `req_len <= 512 KiB`.
  - `req_id` is in `0 .. 2^52 - 1` strictly greater than `last_req_id`; an id equal to `last_req_id` with identical bytes answers with that id without re-executing (at-most-once).
  - Pre-commit statuses (no change, nothing stored): `-1` malformed, `-2` non-monotonic `req_id`, `-3` too large, `-4` same id with different bytes, `-5` not booted.
  - Otherwise **committed**: sets `last_req_id = req_id`, runs the op, stores its response (`ok`, `output` or `error`, `effects`) even on op failure (post-commit errors leave kernel state unchanged, section 3.5), and returns `req_id`.
- **`os_k_read(req_id, out_ptr, out_cap) -> i64`**:
  - Copies the stored response with the resize convention; read-only and idempotent; `-2` for an unknown, evicted, or foreign id.
  - The live compartment binds the endpoint per message channel and passes it to `os-service-read`, so the message ABI carries no endpoint argument.
- **`reboot`** (`args [new_boot_id]`, operator; broker overwrites `new_boot_id` with its next counter value, just like `req_id`):
  - Handled at the service boundary before the kernel's latch gate (allowed while latched); requires `new_boot_id > boot_id` or `ERR_ARG`.
  - Replaces the kernel with a fresh boot of the stored manifest and flags (latched if the sticky latch bit is set), keeps `last_req_id` monotonic across reboots, emits `reboot`, and returns new principals; all old principals, slots, and CAS tokens then fail (`ERR_PRINCIPAL`, `ERR_STALE`, `ERR_CAS`).
- **`snapshot`** (`args [slot, table, after]`):
  - Needs a valid `R` slot on a `sysinfo` object (granted to operators by the default manifest), giving global *metadata* visibility; only `caps` is filtered for non-operators.
  - Tables & schemas: `domains {name, state, gen, restarts, sup}`, `objects {id, kind, name, epoch, active}`, `caps {id, obj, owner, rights, prefix, flags, valid}` (own slots for non-operators), `frames {id, owner, state, moves, size}`, `vfs {path, rev, size}`, `audit {seq, line}`.
  - Rows never include file contents, frame payloads, or labels.
  - Pagination: rows in canonical bytewise `map-keys` order after cursor `after` (`""` for start), using cursor-first lazy row projection (`page` / `page-table`) that stops at the `< 8 KiB` JSON envelope bound (-34.7% first-page snapshot latency, 102.46 to 66.94 us/req), returning `{rows, next}` (`null` at end). Printable-ASCII paths (section 7.1) at most double on JSON escaping, keeping every row `< 2.5 KiB` so every page makes progress.

### 10.3 Kernel Compartment (State Ownership) & Deliverable Scope

Alien has no mutable globals, so authoritative state is owned by a compartment that calls the pure dispatcher and keeps `svc` private.

- **Delivered in this wave (normative and tested)**:
  - (a) the pure triple `os-service-boot` / `os-service-exec` / `os-service-read`;
  - (b) the exact request and response JSON, status codes, replay and reboot rules of section 10.2;
  - (c) the pure reference compartment `os-service-run`;
  - (d) the pure broker model `os-broker-*` enforcing the broker obligations.
- **Follow-up (non-normative here)**:
  - The pointer/length signatures of section 10.2 define the compartment *message* ABI for a live compartment.
  - Natively this is a service process whose tail-recursive loop carries `svc`; in `wasm32-web` it is either a dedicated kernel Worker forwarding `os_k_*` messages, or direct `os_k_*` Wasm exports once a runtime-owned persistent cell exists.
  - No `!ffi` wrapper exporting `os_k_*` is part of this wave.

### 10.4 Boot Manifest

```json
{"domains": [{"name": "kernel", "sup": "", "role": "microkernel"}, ...],
 "objects": [{"id": "o1", "kind": "vfs", "name": "root", "owner": "ramfs"},
             {"id": "o2", "kind": "ipc-chan", "name": "bus", "owner": "nic", "allowed_dst": [], "max_bytes": 4096}, ...],
 "default_caps": [{"obj": "o1", "owner": "shell", "rights": 99, "prefix": "/"}, ...],
 "immutable_prefixes": ["/etc"], "initial_vfs": {"/etc/motd": "..."}, "framed_ro": false,
 "quota_file": 65536, "quota_total": 1048576, "max_files": 256, "restart_budget": 8}
```

The manifest is parsed with `json/parse-unique` (duplicate keys rejected), and nothing is published unless every check passes (`ERR_ARG` fails the boot):

- **Structure & names**: rejects unknown keys, duplicate names, dangling references, supervision cycles, missing `kernel`/`init`, non-root `kernel`, non-canonical paths, out-of-bounds strings (section 3.3) or tables (section 9.3), and unknown object kinds (`vfs`, `ipc-chan`, `uart`, `irq`, `sysinfo`, `dma`, `clock`).
- **Quotas & initial VFS**: validates ranges (`quota_file 0..65536`, `quota_total 0..4194304`, `max_files 0..256`, `restart_budget 0..1000000`, `max_bytes 1..4096`) and ensures `initial_vfs` respects per-file, total, and file-count quotas plus the shape rule (section 7.2).
- **Default topology**: omitting the manifest selects the demo's seven domains and objects `o1..o4`, plus `o5` (`sysinfo`) and `o6` (`dma`), with default caps mirroring the demo kernel plus `sysinfo R` for `kernel`, `init` and `shell` and `dma W` for `nic`. The SDK contains no application-specific names.

---

## 11. Drivers, Host Adapter & Shell Integration

### 11.1 Reference Driver

`(os-ref-driver)` wraps `os_ref`. `(os-ref-launch kst grants)` derives fresh attenuated slots for each role from operator-held or named parent slots, records them as the role's bag, and returns `#(kst' launch)`.

### 11.2 AlienOS Layer-1 Demo Driver

[`examples/alien_os/os_app_driver.aln`](../examples/alien_os/os_app_driver.aln) maps traps onto `os_kernel` transitions only (no table writes), after its own checks:

- **Principal**: boot id is the constant `1`; `gen` is the domain's restart count; checked on every trap.
- **Slot checks**: reads the slot, requires `owner == principal.dom`, then calls `os-cap-check` with the needed rights (`G` for derive, `K` for `revoke-obj`, owner for `revoke-slot`) before invoking `os-cap-derive`, `os-cap-revoke-*`, `os-fs-*`. A forged `c1` from `sandbox` fails `ERR_PERM`.
- **Prefixes**: the demo RamFS is one object (`o1`); every demo slot has prefix `/` and `os-subdir` returns `ERR_NOSYS`.
- **CAS**: revisions are content-derived (`1 + FNV-1a-32(content)`), detecting any content change from when the token was taken, though not an intervening write restoring identical content (ABA on content), which this limited profile accepts. `boot` is `1`.
- **IPC**:
  - `ipc_send_move` calls `os-ipc-send-move`. Because the demo lacks a `queued` state and has a fixed snapshot schema, driver state wraps the kernel snapshot as `{kernel, ipc_start, run_doms, seen}` (`ipc_start` = launch IPC seq, `run_doms` = domains in this run).
  - `ipc_recv` and `ipc_wait` consider only IPC log entries with `seq >= ipc_start` from a run domain to the caller whose frame the caller still owns, skipping `seen` handles (frames moved before the run never surface). Handles are `fid@moves` from the demo frame table.
- **Unsupported (`ERR_NOSYS`)**:
  - Staged IPC, one-shot derive, derive with a non-`/` prefix, `mem_unmap`, `ipc_release_frame`, `dma_alloc_pinned`, `irq_*`, `domain_spawn`, `latch_ro`, and lifecycle service calls except `domain_kill` (mapped to `os-crash-domain`, which restarts immediately).
  - `dom_info` is served from the demo domain table for an API-level `InspectCap`.
- **Launch & limits**:
  - Shell-hosted apps run in `shell` with loader-derived slots (e.g. `root` is a fresh `RWG` child of `c1`, never `c1` itself; `tx` is a fresh `S` child of `c7`); `app-pipe`'s worker runs in `ramfs` with a handle on its existing `V` slot `c4`. `aod-launch-rows` returns `nil` on empty role lists, and `os_shell.aln` derives `aod-wrap` run domains from the admitted launch rows' principals while short-circuiting empty-role specs with zero caps.
  - Multi-page `mem_alloc_pages` checks every `os-frame-alloc` call so crossing the 9-digit snapshot ID ceiling (`< 10^9`) rolls back atomically with zero leaked frames; `map-err` passes canonical Tier 2 registry error codes verbatim. `os_kernel.aln` enforces 9-digit snapshot ID ceilings (`< 10^9`) on caps, frames, and crashes, `0..255` rights masks, 1..64 B frame labels, 4096 B payloads, UTF-8 continuation-safe 256 B audit truncation (`utf8-safe-cut`), and `os_vfs`-backed RamFS canonical paths, list-only root, file/dir non-overlap, and 64 KiB / 256-file / 512 KiB quotas.
  - The registry keeps every other slot unreachable from the app, and every state stays a valid `os_wasm.aln` snapshot.
  - Disclosed limits: the demo IPC log keeps 20 entries (at most the last 20 moves are receivable), and demo frames allocate without eviction up to the 9-digit snapshot ID ceiling.

### 11.3 Host Adapter

`(os-host-run root spec args rights)` (`!fs-ro !fs !try`):

1. **Scoped load into `/host`**:
   - Resolves `root` canonically and loads at most 192 accepted regular files (counting only accepted files against the 192-file / 4 MiB quota, leaving 64 creatable entries under `max_files` 256), each `<= 64 KiB`, total `<= 4 MiB`, mounted at `/host` in a fresh reference kernel (`quota_total` 4 MiB).
   - Skips hidden entries (names starting with `.`, as `fs_safe/walk-files-safe` does), symlinks, special files, and non-printable-ASCII names (reported, never loaded, preventing macOS Unicode normalization aliases), and fails closed on unreadable directories (`search-without-read-p`) and `lstat` errors (`dir-entry-err`).
   - Re-validates every relative path with the canonicalizer and fails closed if two paths collide under ASCII case folding.
2. **Run**: executes the app with the scheduler (`launch-rows` binds only roles declared in `AppSpec.roles`); `root` is a `DirCap` on `/host` with rights `rights` (for example `R` or `RWG`), plus `console`.
   - **Fault boundary**: the run happens inside `xa-try` (`run-guarded`), so a runtime error raised by app code returns `#(1 "" report "ERR_STATE: app faulted: <first 200 bytes>")` instead of aborting the host, and like any nonzero exit commits nothing. A malformed or forged program also ends with exit `1` (section 4.1).
3. **All-or-nothing per-file commit (exit code `0` only; nonzero commits nothing)**:
   - Commits the final content of every path named by a `vfs_write` effect (`root/a/b` for `/host/a/b`; effects outside `/host` cannot occur and are ignored).
   - Refuses per path (`ERR_PATH` in the report): hidden or empty segments anywhere across the full path (`has-hidden-segment-p`, `path-entry-err`), any parent that is a symlink or non-directory, case-fold aliases of existing entries (including exact loaded targets), non-regular targets, and existing host files that were not loaded (preventing a VFS create from clobbering a skipped oversized file).
   - Re-resolves targets with `fs_safe` (rejecting paths outside `root` or case-fold collisions), creates missing parent directories under `root` after the same check, and writes with `sh` `write-atomic`; returns per-path success or error.
4. **Concurrency**: commit is advisory against concurrent host writers (the same TOCTOU disclosure as `fs_safe`).

Unreadable files are skipped and reported, never fatal. Returns `#(exit-code console-text commit-report msg)`.

### 11.4 Shell, Wasm and Web

- `examples/alien_os/os_shell.aln` adds `apps` (registered apps with roles and grants) and `run <app> [args]`.
  - Also adds `(os-exec-cmd-fx st line) -> #(st output effects)`, returning structured effects for every command (`crash` -> `crash_domain`, `write` -> `vfs_write`, `reset` -> `reboot`, `run` forwards app effects). `os-exec-cmd` is unchanged.
- `os_wasm.aln` keeps its existing JSON snapshot ABI (`run` executes inside `os_step_json`) and rejects null output pointers with nonzero capacity (`-1`) while keeping zero-capacity (`out-cap == 0`) size probes and 0-import determinism. The browser demo gains an "SDK Apps" scenario button and help text. `test_os_wasm.aln` runs all three apps inside the compiled Wasm. On the 40-iteration workload, zero-cons `os-vec-push` cut forced GCs by 39.5% (`68,802 -> 41,606`); `tests/os_wasm_live_test.aln` was then scaled up to 60 stateful iterations (continuing up to 80 if needed) to keep forced GCs above the `>= 60,000` live stress floor (`63,120-68,807` real forced GCs) with reset-survival verification.

---

## 12. Sample Applications (`examples/alien_os/os_apps.aln`)

- **`app-cat [path]`**:
  - *Grants*: `root` `DirCap` `RWG`, `console`.
  - *Behavior & proofs*: attenuates `root` to read-only, reads `path` (default `etc/motd`), then proves a write through the RO handle fails `ERR_RIGHTS` and `../etc/motd` fails `ERR_PATH`.
- **`app-pipe [text]`**:
  - *Grants*: `main`: `tx` (dst = worker), `console`; `worker`: `rx`.
  - *Behavior & proofs*: allocates a frame, moves it to the worker, receives and reads it there, then proves `main` re-reading and re-sending the old handle fail `ERR_MOVED`.
- **`app-monitor [n]`**:
  - *Grants*: `clock` `RX`, `inspect`, `console`.
  - *Behavior & proofs*: prints domain state, generation and restarts, the clock before and after advancing `n` ticks, and a timer that is not due before and due after.

Apps import only `os` and `str`. The test suite checks the import list and compiles the module under `--caps none`.

---

## 13. File Plan & Verification

| File | Target LOC |
|---|---|
| `lib/os_sys.aln`, `lib/os.aln`, `lib/os_vfs.aln` | ~250, ~700, ~250 |
| `lib/os_ref.aln`, `os_ref_index.aln`, `os_ref_ipc.aln`, `os_ref_life.aln` | ~700, ~350, ~500, ~500 |
| `lib/os_service.aln`, `lib/os_host.aln` | ~450, ~250 |
| `examples/alien_os/os_app_driver.aln`, `os_apps.aln` | ~450, ~200 |
| `tests/os_app_api_test.aln` | ~700 |

Verification gates:

- **`tests/os_app_api_test.aln`**: reference driver, scheduler registry and forgery rejection, service ABI (pre/post-commit and reboot replay), host adapter over a scoped temp dir, and the demo driver via a child run of `examples/alien_os/test_os_apps.aln`.
  - Covers positive/negative cases for derive widening (rights and prefix), one-shot delegation/consumption, traversal, RO denial, CAS, quotas, immutable prefixes, direct and staged use-after-move, slot/object/generation revocation, lifecycle, `framed_ro`, snapshot auth, 52-bit limits, and `--caps none`.
  - Section 1.4 regressions (each fails on a kernel without the rule):
    - `test-sdk-borrowed-k-strip`, `test-sdk-borrowed-k-oneshot-strip`, `test-sdk-oneshot-stat-rights`, `test-sdk-malformed-programs` and `test-host-fault-boundary` for the SDK and host rules.
    - `test-frame-quota-hog` (a `sandbox` filling its 128 frames while `shell` and `ramfs` still allocate, send and receive), `test-frame-quota-accounting` (staged, in-flight, received and pinned DMA frames, a refused receive, overrides) and `test-frame-quota-inflight` (a sender at 128 cannot allocate by parking frames in a queue, a full receiver cannot receive, crash interplay) for the frame quota.
    - `test-sdk-frame-hog`: a grantless Tier 1 app in `sandbox` stops at `128 ERR_LIMIT`.
    - `test-foreign-frame-nondisclosure`: uniform `ERR_PERM` for strangers and successor instances across every generation and frame state, `ERR_MOVED` for former owner instances only up to the last generation they held.
    - `test-reservation-cap`: the 33rd pending reservation fails while other senders still reserve.
- **`tests/os_ref_index_diff.aln`**: 0 diffs between the indexed kernel and the pre-index baseline wrapped in a scan-based reference of the section 6.3 and 9.3 rules, plus a scripted lockstep probe of every rule on indexed and unindexed states (each injected rule bug fails it).
- **Additional suites & lints**: `test_os_native.aln`, `test_os_fuzz.aln`, `test_os_wasm.aln`, `tests/os_wasm_live_test.aln` (60-iteration GC-pressure stress), `tests/run_os_formal_test.aln` (38/38 headline invariants, 0 `sorry`, and 344 source anchors for the guards modeled by T19..T38; see [`docs/ALIEN-OS-FORMAL.md`](ALIEN-OS-FORMAL.md)), `alien-fmt --check`, `alien-test --only 0`, `sync-doc-links.aln --check`, and `node --check`.

---

## 14. Risks & Open Work

| Risk | Mitigation |
|---|---|
| Forged handles | Scheduler registry rejects unissued handles; driver re-checks owner and validity. Tested. |
| Demo kernel lacks generations per slot, prefixes, CAS and staged IPC | Profile `1` with `ERR_NOSYS`; full semantics on `os_ref` and the host adapter. |
| Live stateful Wasm | Kernel compartment (section 10.3); runtime cell is follow-up work. |
| Host commit races | Advisory, re-resolved per file, documented like `fs_safe`. |
| Snapshot growth | Bounded retention and `< 8 KiB` cursor pages. |
| Frame-table exhaustion | Per-domain live-frame quota covering owned, staged and in-flight frames, with a quota-checked `ipc_recv` (half the table, section 9.3). Two or more colluding domains can still fill the table between them, and quotas are per domain rather than per supervision subtree, so a manifest `supervisor` that spawns children multiplies its share; an operator crash of any hog reclaims its frames. A receiver that never drains keeps its senders' in-flight frames charged to them. |
| Channel queue monopolization | Per-sender reservation cap (half the queue bound, section 6.2). Direct sends to a receiver that never drains can still fill a shared channel; the receiver controls that by draining, and per-destination shares or reservation deadlines are open work. |
| Cap-table quota is per target, not per grantor | One `G` holder can fill the 512-slot table with valid slots across several targets, so hydration fails `ERR_LIMIT` (retryable) until an operator revokes the grantor's root or crashes it. Open work. |
| Foreign frame probing | Owner-first handle checks with tombstones: strangers get one uniform `ERR_PERM` (section 6.3). |
| Snapshot metadata visibility | Any `R` holder on `sysinfo` sees all VFS paths, frame owners and move counts, and audit lines (section 10.2); intended for operators and granted only to `kernel`, `init` and `shell` by default. |

---

## Building Capability-Isolated AlienOS Apps with AlienMVC (`mvc.os`)

Rather than hand-writing raw `OsProg` plumbing for stateful or graphical AlienOS applications, you can build them with **[Universal AlienMVC (`mvc.os`)](ALIEN-MVC-GUIDE.md#95-alienos-capability-isolated-domains-mvcos)** directly on top of `os` and `os_ref`:

- **Disjoint 2-domain isolation**:
  - `os-mvc-run-app` and `os-mvc-run-compositor` launch the untrusted `app` domain (`rights = 3` R|W on `/app`, zero `G`/`K` revoke rights, send-only `TxCap` to `compositor`) and the `compositor` domain (recv-only `RxCap`, zero VFS access) in **separate `os-run` calls**.
  - `(os-switch-role "compositor")` deterministically fails with `ERR_ARG`.
- **Capability-scoped AlienDB persistence**: `os-mvc-save-state` and `os-mvc-load-state` persist compact versioned AlienDB snapshots (`<= 65,536 B`) under `/app` via `FileCap` CAS, surfacing `ERR_CAS`, `ERR_PATH`, `ERR_RIGHTS`, and `ERR_QUOTA` fail-closed.
- **Zero-copy GUI frames & click round-trips**:
  - `defui-view` trees lower via `mvc.display` into renderable `CompactDisplayFrame` payloads (`<= 48` commands, `<= 3,900 B`).
  - Frames move zero-copy via `os-send-move` (trapping re-read/re-send with `ERR_MOVED`), paint in `compositor` via `browser.paint`, and feed validated `(frame-seq, hit-idx)` clicks back into `app` via `os-mvc-step`.

See the **[AlienMVC User Guide](ALIEN-MVC-GUIDE.md)**, **[Alien App Builder Guide](ALIEN-APP-BUILDER-GUIDE.md)**, **[Universal AlienMVC Design](ALIEN-MVC-UNIVERSAL-DESIGN.md)**, and runnable **[Universal AlienPic on AlienOS](../examples/alienpic/mvc/alienos_app.aln)**.
