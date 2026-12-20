# AlienOS Playground: Rebuilding AlienPic Full-Stack Playground on Top of AlienOS

- **Status**: v2.3 (Implemented & verified 15/15 E2E against [`docs/ALIEN-OS-API.md`](ALIEN-OS-API.md) v4.2, `lib/os*.aln`, and `examples/alien_os/os_wasm_live.aln`)
- **Target Live URL**: `https://alienlang.github.io/alien/playground/` (zero-server static GitHub Pages; existing root `index.html` and `/alienpic/` untouched)
- **Builds On**:
  - [`docs/ALIEN-OS-DESIGN.md`](ALIEN-OS-DESIGN.md) & [`docs/ALIEN-OS-API.md`](ALIEN-OS-API.md) (official AlienOS App SDK `lib/os*.aln` + canonical stateful `examples/alien_os/os_wasm_live.aln`)
  - [`docs/ALIENPIC-PLAYGROUND-DESIGN.md`](ALIENPIC-PLAYGROUND-DESIGN.md) (Playground v2 4-tab IDE, AlienDB, AlienDW, Alien-ML, and AlienAI Mini-GPT)
- **Core Repo Impact**: Zero edits to `src/`, `lib/`, or `examples/alien_os/`; Playground compiles `examples/alien_os/os_wasm_live.aln` directly into `alien_os.wasm` and boots the entire 10-domain application suite via a pure Section 10.4 declarative JSON manifest (`buildPlaygroundOsManifest`). Strict Wave R0 caps (`<= 2,000` LOC/file, `<= 150` LOC/fn, adjacent `;;` docblocks); Profile B `<meta>` CSP; zero `innerHTML`; `IP_HITS=0`.

---

## 1. Motivation, Architectural Thesis & Honest Threat Model

### 1.1 Architectural Thesis

Playground v2 (`f63cd88aa`) runs six real pure-Alien WebAssembly engines in the browser (`alien_touch_vm_dev.wasm`, `alien_touch_compiler.wasm`, `alienpic_backend.wasm`, `alienpic_warehouse.wasm`, `alienpic_ml.wasm`, `alienpic_llm.wasm`), coordinated by ad-hoc JavaScript glue. AlienOS (`2ef6722de`, `examples/alien_os/`) provides a pure-Alien (`--caps none`) capability/actor microkernel (`alien_os.wasm`, ~283 KiB gzipped) with domains, supervision trees, authoritative `ObjectTable` epochs, attenuated `CapTable` slots, linear frame IPC with `ERR_MOVED` tombstones, capability-gated RamFS, and domain crash reclamation.

Rebuilding the Playground **as a multi-domain application suite on top of AlienOS** unifies the full vertical Alien stack:

1. **In-Wasm authoritative microkernel (`alien_os.wasm`)**: Compiled directly from the canonical stateful `examples/alien_os/os_wasm_live.aln` over `lib/os_service.aln` + `lib/os_ref*.aln`, exporting ONLY `os_k_boot`, `os_k_exec`, and `os_k_read` (never legacy caller-forged `os_step_json` / `os_boot_json`).
2. **Real capability-enforced Agentic AI security**: Untrusted `dom:alienai` starts with read-only capabilities only (`ZERO WRITE`, `ZERO GRANT`, `ZERO REVOKE`, `ZERO IPC`). Approving a DB-mutating `like_post` tool binds an immutable single-use approval record to a real `CAP_FLAG_ONESHOT` (`flags=1`) capability derived by `workbench` on `o_db` scoped strictly to `/dev/db/tx` and atomically consumed inside `alien_os.wasm` via CAS `fs_write`. Non-DB `draft_caption` derives and consumes a one-shot `W` cap on `o_ui` (`/dev/ui/composer`) and never mints `o_db` `WRITE`.
3. **Real transferable linear IPC across Web Workers**: Sending `ALNDW1` packs/deltas to `dom:aliendw` and `ALNM1` bundles to `dom:alienml` runs a staged reserve-post-detach-release-ack transfer state machine in `alien_os.wasm` paired with browser Transferable `ArrayBuffer` moves (`postMessage(..., [buf])`), physically detaching the sender's buffer (`buf.byteLength === 0`) and recording per-transfer `ERR_MOVED` tombstones.
4. **Serialized Crash & Supervisor Recovery**: Fault injection or watchdog crashes transition domains through `RUNNING -> QUIESCING -> RECOVERING -> RUNNING/FAILED`, terminating real Workers (`aliendw`, `alienml`, `alienai`) or cooperatively restarting main-thread Wasm instances (`aliendb`, `alienpic-ui`), invalidating all old-generation capabilities, reclaiming frames, preserving operator object-epoch revocations across restarts, and re-hydrating cleanly from durable storage (preserving all acknowledged committed AlienDB WAL + media entries across an `aliendb` crash).
5. **Unified Canonical AlienOS VFS**: Editable Playground sources (`/apps/alienpic/{ui,backend,model}.aln`, `/apps/alienpic/aql/{console,warehouse}.aql`) live in AlienOS's capability-gated VFS with `(boot_id, expected_rev)` compare-and-swap writes, immutable `/etc` and `/data/packs` trees, and bidirectional IDE/Shell sync.

### 1.2 Honest Browser Isolation Boundary & Threat Model

**Browser TCB (explicitly trusted)**:
- `alien_os.wasm` (canonical stateful kernel binary compiled from `examples/alien_os/os_wasm_live.aln`).
- `playground_os_host.mjs` (main-thread kernel broker and domain supervisor).
- Audited static bootstrap/RPC Worker scripts (`playground_wh_worker.mjs`, `playground_ml_worker.mjs`, `playground_llm_worker.mjs`). Because same-origin Web Workers have access to origin storage (`IndexedDB`, `Cache API`, `fetch`), untrusted execution inside Workers is confined strictly to untrusted data (`.alndw`, `.alnm`, AlienQL queries, LLM prompts/tool proposals) executed inside compiled pure-Alien Wasm modules with a reviewed minimal import surface -- NOT arbitrary user-supplied Worker JS.

**Real Enforced Security & Isolation Properties**:
1. **No forged kernel state**: The Playground's `alien_os.wasm` exposes ONLY `os_k_boot`, `os_k_exec`, and `os_k_read` as application exports (`playground_os_host.mjs` explicitly rejects any binary exporting legacy `os_step_json` or `os_boot_json`).
2. **Preemptive Worker isolation**: `dom:aliendw`, `dom:alienml`, and `dom:alienai` run in dedicated Web Worker heaps with hard `worker.terminate()` preemption and zero-copy Transferable `ArrayBuffer` hops.
3. **Cooperative main-thread restart**: `dom:aliendb` and `dom:alienpic-ui` share the main event loop with the host and support cooperative lock-serialized restart and caught-trap recovery under existing Wasm execution/memory budgets (explicitly NOT hard preemption of an infinite synchronous loop on the main thread).
4. **Complete host-mediated authorization**: Every VFS read/write, DB/DW/ML API operation, linear IPC transfer, AI tool approval, and domain crash passes through a `(boot_id, caller_dom, caller_gen)`-bound `KernelPort` checked by `alien_os.wasm` BEFORE the side effect commits.
5. **Strict Profile B `<meta>` CSP** (`default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; worker-src 'self'; connect-src 'self'; img-src 'self' data: blob:; style-src 'self'; frame-src 'self'; base-uri 'none'; form-action 'none'`) and **zero `innerHTML`/`outerHTML`/`insertAdjacentHTML`** across all Playground and AlienOS UI modules.
6. **Hardware isolation non-goal**: Browser Worker heaps + kernel mediation substitute for Ring-0 MMU/IOMMU hardware page tables (Phase S2 bare-metal target). A compromised main-thread JS runtime or DevTools session is outside the browser threat model.

---

## 2. Domain Topology, ObjectTable, Generation-Bound Capabilities & Operation Matrix

### 2.1 Supervised Domains & Exact Counter Semantics

When booted with `boot_profile("playground", framed_ro, init_files)`, `alien_os.wasm` assigns a monotonic `boot_id` and creates 10 domains:

- **0:**
  - **Domain:** `kernel`
  - **Role:** `microkernel`
  - **Supervisor:** `none`
  - **Crashable?:** No
  - **Execution Boundary:** `alien_os.wasm`
- **1:**
  - **Domain:** `init`
  - **Role:** `supervisor`
  - **Supervisor:** `kernel`
  - **Crashable?:** No
  - **Execution Boundary:** `AlienOsHost` supervisor
- **2:**
  - **Domain:** `vfs`
  - **Role:** `service`
  - **Supervisor:** `init`
  - **Crashable?:** No
  - **Execution Boundary:** In-kernel VFS (`/etc`, `/apps/alienpic`, `/data/packs`)
- **3:**
  - **Domain:** `aliendb`
  - **Role:** `service`
  - **Supervisor:** `init`
  - **Crashable?:** Yes (cooperative)
  - **Execution Boundary:** Main-thread `alienpic_backend.wasm` + atomic IDB WAL/media
- **4:**
  - **Domain:** `aliendw`
  - **Role:** `service`
  - **Supervisor:** `init`
  - **Crashable?:** Yes (preemptive)
  - **Execution Boundary:** Web Worker `playground_wh_worker.mjs` + `alienpic_warehouse.wasm` (lazy)
- **5:**
  - **Domain:** `alienml`
  - **Role:** `service`
  - **Supervisor:** `init`
  - **Crashable?:** Yes (preemptive)
  - **Execution Boundary:** Web Worker `playground_ml_worker.mjs` + `alienpic_ml.wasm` (lazy)
- **6:**
  - **Domain:** `alienai`
  - **Role:** `untrusted`
  - **Supervisor:** `init`
  - **Crashable?:** Yes (preemptive)
  - **Execution Boundary:** Web Worker `playground_llm_worker.mjs` + `alienpic_llm.wasm` (on-demand)
- **7:**
  - **Domain:** `alienpic-ui`
  - **Role:** `app`
  - **Supervisor:** `init`
  - **Crashable?:** Yes (cooperative)
  - **Execution Boundary:** Main-thread `alien_touch_vm_dev.wasm` + `alien_touch_compiler.wasm`
- **8:**
  - **Domain:** `workbench`
  - **Role:** `app`
  - **Supervisor:** `init`
  - **Crashable?:** No
  - **Execution Boundary:** Main-thread 4-tab IDE (`Web | DB | Warehouse | ML`)
- **9:**
  - **Domain:** `shell`
  - **Role:** `service`
  - **Supervisor:** `init`
  - **Crashable?:** No
  - **Execution Boundary:** Main-thread AlienOS Terminal & Kernel Inspector

Only the 5 domains with defined recovery pipelines (`aliendb`, `aliendw`, `alienml`, `alienai`, `alienpic-ui`) are crashable; attempting to crash `kernel`, `init`, `vfs`, `workbench`, or `shell` fails closed with `ERR_NOT_CRASHABLE`.

Each domain entry stores `{id, name, role, supervisor, status, restarts, domain_gen, heap_kb}`, where `status` is one of `"running"`, `"quiescing"`, `"recovering"`, `"failed"`, and `domain_gen` starts at `1` and increments monotonically on every crash.

**Exact Counter Precision & Fail-Closed Saturation**:
- All security-relevant monotonic counters (`boot_id`, `obj.epoch`, `cap.obj_epoch`, `cap.slot_epoch`, `domain_gen`, `next_cap`, `next_frame`, `next_ipc`, `file_rev`, `req_id`, `db_incarnation`) use **checked 52-bit exact integers** (`1 <= n <= 4503599627370495`, i.e., `2^52 - 1`), represented bit-identically in Alien 61-bit fixnums, JS IEEE-754 `Number`, and JSON without precision loss.
- Checked increment fails closed with `ERR_EPOCH_EXHAUSTED` (permanently retiring the object/slot) instead of wrapping or silently coercing.
- Malformed or out-of-range identity fields are rejected fail-closed (`ERR_INVALID_ID`), NEVER coerced to fallback defaults or truncated with `| 0`.

### 2.2 Authoritative ObjectTable (Section 10.4 Canonical SDK Object Kinds)

Every object in `buildPlaygroundOsManifest` uses strictly the 7 canonical object kinds accepted by `lib/os_ref.aln` (`vfs`, `ipc-chan`, `uart`, `irq`, `sysinfo`, `dma`, `clock`), assigning each subsystem an independent `vfs` object with its own monotonic `epoch` and `op_revoked` flag plus strict path prefix isolation:

- **`o_vfs`:**
  - **SDK Kind:** `vfs`
  - **Name:** `root`
  - **Owner:** `vfs`
  - **Prefix / Channel Scope:** `/` (`/etc`, `/data/packs` immutable)
  - **Purpose:** Capability-gated virtual filesystem (`/apps/alienpic/*`)
- **`o_db`:**
  - **SDK Kind:** `vfs`
  - **Name:** `aliendb`
  - **Owner:** `aliendb`
  - **Prefix / Channel Scope:** `/dev/db` (`/dev/db/status`, `/dev/db/tx`)
  - **Purpose:** Independent-epoch AlienDB OLTP read/write & one-shot `like_post` gate
- **`o_dw`:**
  - **SDK Kind:** `vfs`
  - **Name:** `aliendw`
  - **Owner:** `aliendw`
  - **Prefix / Channel Scope:** `/dev/dw` (`/dev/dw/status`, `/dev/dw/catalog`)
  - **Purpose:** Independent-epoch AlienDW OLAP query/import/delta gate
- **`o_ml`:**
  - **SDK Kind:** `vfs`
  - **Name:** `alienml`
  - **Owner:** `alienml`
  - **Prefix / Channel Scope:** `/dev/ml` (`/dev/ml/status`, `/dev/ml/weights`)
  - **Purpose:** Independent-epoch Alien-ML scoring/training/import gate
- **`o_ui`:**
  - **SDK Kind:** `vfs`
  - **Name:** `composer`
  - **Owner:** `alienpic-ui`
  - **Prefix / Channel Scope:** `/dev/ui` (`/dev/ui/composer`)
  - **Purpose:** Independent-epoch Upload Composer gate for one-shot `draft_caption` (zero `o_db` `W`)
- **`o_ipc`:**
  - **SDK Kind:** `ipc-chan`
  - **Name:** `pack_bus`
  - **Owner:** `workbench`
  - **Prefix / Channel Scope:** `allowed_dst=[aliendw,alienml,workbench,aliendb,alienpic-ui]`, `max_bytes=4096`
  - **Purpose:** Two-phase staged linear IPC channel (`ERR_MOVED` tombstones)
- **`o_sysinfo`:**
  - **SDK Kind:** `sysinfo`
  - **Name:** `sysinfo`
  - **Owner:** `kernel`
  - **Prefix / Channel Scope:** --
  - **Purpose:** Paginated `< 8 KiB` `snapshot` (`domains`, `objects`, `caps`, `frames`, `vfs`, `audit`) + `dom_info`
- **`o_tty`:**
  - **SDK Kind:** `uart`
  - **Name:** `console`
  - **Owner:** `shell`
  - **Prefix / Channel Scope:** --
  - **Purpose:** Interactive `alien-os>` console output object
- **`o_dma`:**
  - **SDK Kind:** `dma`
  - **Name:** `dma0`
  - **Owner:** `aliendw`
  - **Prefix / Channel Scope:** --
  - **Purpose:** Pinned transfer page pool for Warehouse staging

Each `ObjectTable` entry stores `{id, kind, name, owner, epoch, active, op_revoked}`. When operator `init` calls `cap_revoke(slot, "obj")`, `epoch` increments AND `op_revoked` is recorded (`true`) so that **domain crash/watchdog respawn preserves operator revocations** (`ref-mint-defaults` skips `op_revoked` objects and `op_revoked_slots` entries). Only explicit `init` recovery (`restoreDefaults` / `reboot`) restores revoked object epochs while keeping `framed_ro` sticky.

### 2.3 Generation-Bound Request Identity, `CapSlot` & Anti-Escalation Rules

Rights bitmask (identical to `os_kernel.aln`):
`1=READ (R), 2=WRITE (W), 4=EXEC (X), 8=SEND (S), 16=RECV (V), 32=GRANT (G), 64=REVOKE (K), 128=IRQ (I)`.

Each Playground `CapSlot` stores:
`{id, boot_id, obj_id, obj_epoch, owner, owner_gen, rights, slot_epoch, flags, scope, active}`
- `flags`: `0` = durable capability; `1` = `CAP_FLAG_ONESHOT`.
- `scope`: `""` = unscoped; non-empty SHA-256 hex digest = bound operation scope.

**Generation-Bound Request Identity**:
Every `KernelPort` is issued by `AlienOsHost` bound to `(boot_id, caller_dom, caller_gen)` and includes all three in every syscall envelope. Before ANY capability check runs, `os-app-verify-caller(st, req)` verifies:
1. `req.boot_id == st.boot_id`.
2. `domains[req.caller_dom]` exists AND `req.caller_gen == domains[req.caller_dom].domain_gen`.
3. For normal operations, `domains[req.caller_dom].status == "running"` (for explicit `init`-mediated recovery steps, see §4.1).
Thus a queued callback from a crashed/old `KernelPort` fails closed with `ERR_STALE_GEN` even after a replacement domain starts!

**Unified Verification (`os-app-cap-verify`)**:
A capability `cid` presented by verified `(boot_id, caller_dom, caller_gen)` for object `oid` and required rights `req` is valid ONLY IF ALL hold:
1. `c.active == true` AND `c.boot_id == st.boot_id`.
2. `c.owner == caller_dom` AND `c.owner_gen == caller_gen`.
3. `c.obj_id == oid` AND `objects[oid].active == true` AND `c.obj_epoch == objects[oid].epoch`.
4. `(c.rights & req) == req`.

**Strict Separation of Durable vs. One-Shot/Scoped Caps**:
- **Ambient domain checks** (`os-app-domain-has-durable-cap-p(st, dom, dom_gen, oid, req)`) strictly REQUIRE `c.flags == 0` AND `c.scope == ""` in addition to `os-app-cap-verify`. A one-shot or scoped cap can NEVER satisfy an ambient VFS, IPC, revocation, or service check.
- **One-shot / scoped consumption** (`os-app-cap-consume(st, caller_dom, caller_gen, cid, oid, req, expected_scope)`) strictly REQUIRES `os-app-cap-verify`, `c.flags == 1` (`CAP_FLAG_ONESHOT`), `c.scope != ""`, and `c.scope == expected_scope`, and **atomically sets `c.active = false` and increments `c.slot_epoch`** in the same pure transition.

**Monotonic Derivation & Anti-Escalation (`os-app-cap-derive`)**:
1. Verifies `parent_cid` via `os-app-cap-verify(st, caller_dom, caller_gen, parent_cid, parent.obj_id, 32)` (`GRANT`).
2. **Forbids deriving from ANY one-shot or scoped parent**: rejects `parent.flags != 0` OR `parent.scope != ""` (`ERR_CAP_NON_DELEGABLE`). Only durable unscoped caps with `GRANT (32)` can derive children.
3. `child_rights = parent.rights & mask`.
4. **Untrusted-domain invariant**: If `domains[to_dom].role == "untrusted"` (`alienai`) and `(child_rights & (2 | 32 | 64)) != 0`, derivation MUST specify `oneshot = true` AND non-empty `scope` (`ERR_UNTRUSTED_DURABLE_WRITE` otherwise), and `GRANT (32)` + `REVOKE (64)` are unconditionally stripped (`child_rights & ~96`).
5. Whenever `oneshot == true` or `scope != ""`, `GRANT (32)` and `REVOKE (64)` are unconditionally stripped.
6. `child.owner_gen` is stamped with `domains[to_dom].domain_gen`; `child.boot_id` with `st.boot_id`.
7. **Revocation authorization**: `cap_revoke_obj(oid)` and `cap_revoke_slot(cid)` both strictly verify that the caller holds a durable cap on the target's `oid` with `REVOKE (64)`. `cap_revoke_slot` invalidates only that single slot; `cap_revoke_obj` bumps `ObjectTable[oid].epoch` O(1) and sets `revoked_by_op = true`, invalidating root and ALL derived caps on `oid`.

### 2.4 Initial CapTable & Complete Operation Authorization Matrix

**Double-Latched Framed Read-Only Detection**:
`framed_ro` is detected at boot (`try { framed = window.self !== window.top } catch { framed = true }`, failing closed on exception) and latched in TWO independent places:
1. A non-writable JS module `const HOST_FRAMED_RO = ...` inside `playground_os_host.mjs` (survives Wasm re-instantiation!).
2. A monotonic `(defvar *k-framed-ro-locked* nil)` inside `os_kernel_wasm.aln` (transitions `nil -> t` once and NEVER back to `nil` across reboots!).

- **`workbench`:**
  - **Normal Initial Caps:** `o_vfs` (`R+W+G+K`), `o_db`/`o_dw`/`o_ml`/`o_ui_composer` (`R+W+G+K`), `o_ipc_db`/`dw`/`ml`/`ai` (`S+V+G+K`)
  - **Framed Read-Only Initial Caps (`framed_ro=true`):** `o_vfs` (`R`), `o_db`/`o_dw`/`o_ml` (`R`), `o_ipc_db`/`dw`/`ml`/`ai` (`S+V`) -- **ZERO `W`/`G`/`K`**
- **`shell`:**
  - **Normal Initial Caps:** `o_vfs` (`R+W+G+K`), `o_db`/`o_dw`/`o_ml` (`R+G+K`), `o_ipc_*` (`S+V+G+K`)
  - **Framed Read-Only Initial Caps (`framed_ro=true`):** `o_vfs` (`R`), `o_db`/`o_dw`/`o_ml` (`R`) -- **ZERO `W`/`G`/`K`**
- **`alienpic-ui`:**
  - **Normal Initial Caps:** `o_vfs` (`R`), `o_db` (`R+W`), `o_ml` (`R`), `o_ui_composer` (`R+W`), `o_ipc_db`/`ml` (`S+V`)
  - **Framed Read-Only Initial Caps (`framed_ro=true`):** `o_vfs` (`R`), `o_db` (`R`), `o_ml` (`R`), `o_ipc_db`/`ml` (`S+V`) -- **ZERO `W`**
- **`aliendb`:**
  - **Normal Initial Caps:** `o_vfs` (`R`), `o_db` (`R+W`), `o_ipc_db` (`S+V`), `o_ipc_dw` (`S`)
  - **Framed Read-Only Initial Caps (`framed_ro=true`):** `o_vfs` (`R`), `o_db` (`R`), `o_ipc_db` (`S+V`) -- **ZERO `W`**
- **`aliendw`:**
  - **Normal Initial Caps:** `o_dw` (`R+W`), `o_ipc_dw` (`S+V`), `o_ipc_ml` (`S`)
  - **Framed Read-Only Initial Caps (`framed_ro=true`):** `o_dw` (`R`), `o_ipc_dw` (`S+V`) -- **ZERO `W`**
- **`alienml`:**
  - **Normal Initial Caps:** `o_ml` (`R+W`), `o_ipc_ml` (`S+V`)
  - **Framed Read-Only Initial Caps (`framed_ro=true`):** `o_ml` (`R`), `o_ipc_ml` (`S+V`) -- **ZERO `W`**
- **`alienai`:**
  - **Normal Initial Caps:** `o_db` (`R`), `o_dw` (`R`), `o_ml` (`R`), `o_ipc_ai` (`S+V`) -- **ZERO `W`/`G`/`K`**
  - **Framed Read-Only Initial Caps (`framed_ro=true`):** `o_db` (`R`), `o_dw` (`R`), `o_ml` (`R`), `o_ipc_ai` (`S+V`) -- **ZERO `W`/`G`/`K`**

**Complete Operation Authorization Matrix** (checked BEFORE effect commits; raw engine/storage/Worker methods remain private behind `KernelPort`-checked adapters):

- **`GET`/`HEAD` API, private `POST /api/auth/session` (Symbol token), read-only `POST /api/aql`:**
  - **Principal:** `alienpic-ui` / `workbench` / `alienai`
  - **Required Kernel Check:** `o_db` `READ (1)` + quote-aware single-form AlienQL parser verifying `query`/`tables`/`render-sql`/`render-ddl` only + zero mutation output check
  - **Framed RO Behavior:** Allowed (memory-only DB; ephemeral session; 0 storage writes)
- **Mutating HTTP (`POST /api/posts`, `like`, `DELETE`), mutating `POST /api/aql`, `resetDb`, `setBackendSrc`, `saveMedia`:**
  - **Principal:** `alienpic-ui` / `workbench`
  - **Required Kernel Check:** `o_db` `WRITE (2)` (plus `o_vfs` `WRITE` when saving `backend.aln`)
  - **Framed RO Behavior:** **DENIED (`403` / `ERR_CAP_DENIED`)**
- **Static manifest-verified starter Warehouse hydration (`users_dim_200`, `account_events_500`, `engagement_events_1500`) & read-only AlienQL/funnel:**
  - **Principal:** `init` / `workbench` -> `aliendw`
  - **Required Kernel Check:** Private `BOOTSTRAP_STARTER` message (SHA-256 verified against static `packs/manifest.json`) + `o_dw` `READ (1)` + `o_ipc_dw` `S`/`V`
  - **Framed RO Behavior:** Allowed (in-memory only; 0 IDB/Cache writes)
- **Warehouse OLTP delta append, local `.alndw` import (`VALIDATE_IMPORT`), 50K optional pack download, Warehouse reset:**
  - **Principal:** `workbench` / `aliendb` -> `aliendw`
  - **Required Kernel Check:** `o_dw` `WRITE (2)` (checked BEFORE `appendAtomic` / Cache write!) + `o_ipc_dw` `S`/`V`
  - **Framed RO Behavior:** **DENIED**
- **Static manifest-verified pretrained ML hydration (`recsys_pretrained.alnm`), offline eval, online scoring:**
  - **Principal:** `init` / `workbench` / `alienpic-ui` -> `alienml`
  - **Required Kernel Check:** Private `BOOTSTRAP_PRETRAINED` message (SHA-256 verified) + `o_ml` `READ (1)` + `o_ipc_ml` `S`/`V`
  - **Framed RO Behavior:** Allowed (in-memory only; 0 Cache writes)
- **ML browser AdamW training, `model.aln` edit, `.alnm` import, reset weights:**
  - **Principal:** `workbench` -> `alienml`
  - **Required Kernel Check:** `o_ml` `WRITE (2)` + `o_ipc_ml` `S`/`V`
  - **Framed RO Behavior:** **DENIED**
- **AI read-only tools (`query_warehouse_preset`, `query_db_preset`, `inspect_ml`, `filter_world`):**
  - **Principal:** `alienai`
  - **Required Kernel Check:** `o_db`/`o_dw`/`o_ml` `READ (1)`
  - **Framed RO Behavior:** 0 optional downloads in framed mode
- **AI Confirm `like_post(post_id)`:**
  - **Principal:** `workbench` -> `alienai` -> `aliendb`
  - **Required Kernel Check:** Immutable approval record + `cap_derive` + atomic `cap_consume(o_db, WRITE, oneshot, canonical_scope)` inside `withDbLock`
  - **Framed RO Behavior:** **DENIED**
- **AI Confirm `draft_caption(world, caption)`:**
  - **Principal:** `workbench` -> `alienai` -> `alienpic-ui`
  - **Required Kernel Check:** Immutable approval record + `cap_derive` + atomic `cap_consume(o_ui_composer, WRITE, oneshot, canonical_scope)` (ZERO `o_db` `WRITE`)
  - **Framed RO Behavior:** **DENIED**
- **VFS `fs_read` / `fs_list`:**
  - **Principal:** caller port
  - **Required Kernel Check:** `o_vfs` `READ (1)`
  - **Framed RO Behavior:** Allowed
- **VFS `fs_write` (saving `.aln`/`.aql` edits):**
  - **Principal:** `workbench` / `shell`
  - **Required Kernel Check:** `o_vfs` `WRITE (2)` + canonical path + non-immutable root/prefix + `(boot_id, expected_rev)` CAS
  - **Framed RO Behavior:** **DENIED** (running read-only AlienQL in `DB`/`Warehouse` tabs executes the editor buffer WITHOUT requiring `fs_write`)
- **User fault injection (`crash <dom>`):**
  - **Principal:** `shell`
  - **Required Kernel Check:** Non-framed (`framed_ro == false`) + crashable target
  - **Framed RO Behavior:** **DENIED (`ERR_FRAMED_READONLY`)**
- **Watchdog recovery (hung/crashed Worker):**
  - **Principal:** `init`
  - **Required Kernel Check:** Authenticated `init` port only; preserves `framed_ro` & operator revocations
  - **Framed RO Behavior:** Allowed (memory-only read-only recovery)
- **Restore Default Caps UI button:**
  - **Principal:** `init` (`supervisor_restore_defaults`)
  - **Required Kernel Check:** Authenticated `init` port + `framed_ro == false`; clears `revoked_by_op` & restores exact §2.4 defaults (never grants `W/G/K` to `alienai`)
  - **Framed RO Behavior:** **DENIED (`ERR_FRAMED_READONLY`)**

---

## 3. Adopting the Official AlienOS App SDK (`lib/os*.aln`) & Canonical Stateful Wasm ABI

### 3.1 Clean SDK Layering (Zero Parallel Shims)

- **Official AlienOS App SDK ([`docs/ALIEN-OS-API.md`](ALIEN-OS-API.md) v4.2 + `lib/os*.aln` + `examples/alien_os/os_wasm_live.aln`)**:
  - Provides the pure `--caps none` generation-bound microkernel (`lib/os_ref.aln`, `os_ref_ipc.aln`, `os_ref_life.aln`, `os_vfs.aln`, `os_sys.aln`, `os_service.aln`), `CAP_FLAG_ONESHOT` argument-scoped capabilities, serialized `RUNNING -> QUIESCING -> RECOVERING -> RUNNING|FAILED` domain lifecycle, staged 2-phase linear IPC (`ipc_reserve_move` / `ipc_commit_detach` / `ipc_abort_move` / `ipc_release_frame`), canonical CAS VFS with immutable mounts, sticky `framed_ro` latch across reboots, structured effects, bounded retention with `< 8 KiB` cursor-paginated `snapshot`, and checked 52-bit exact monotonic counters.
  - Exposes ONE canonical stateful Wasm entrypoint (`examples/alien_os/os_wasm_live.aln`) exporting ONLY `os_k_boot`, `os_k_exec`, and `os_k_read` (never legacy caller-forged `os_step_json` / `os_boot_json`).
- **Playground Suite (zero edits to `src/`, `lib/`, or `examples/alien_os/`)**:
  - Compiles `examples/alien_os/os_wasm_live.aln` directly into `alien_os.wasm` in `examples/alienpic/playground/build_playground.aln`.
  - Boots the entire 10-domain, 9-object, 40-cap Playground topology via `buildPlaygroundOsManifest` in `examples/alienpic/playground/web/playground_os_host.mjs` (100% Section 10.4 declarative JSON manifest; zero Playground names anywhere in `lib/os*.aln` or `examples/alien_os/`).

### 3.2 Normative Three-Function Stateful Wasm ABI (`docs/ALIEN-OS-API.md` Section 10.2)

Toolchain runtime exports (`memory`, `alien_wasm_alloc`, `alien_wasm_free`) are private to `playground_os_host.mjs`; the ONLY application exports are:

```lisp
;; Boot from Section 10.4 declarative JSON manifest; returns bytes written, -1..-16 status, or <= -17 resize (-1 - len).
os_k_boot(boot_id: i64, flags: i64, man_ptr: i32, man_len: i64, out_ptr: i32, out_cap: i64) -> i64

;; Execute one broker-authenticated {req_id, principal, op, args} JSON request parsed with json/parse-unique.
;; Returns committed req_id (>= 0) on commit, or -1..-5 pre-commit error (zero kernel state change).
os_k_exec(req_ptr: i32, req_len: i64) -> i64

;; Pure idempotent read of stored response for req_id from bounded 64-entry response ring; <= -17 resize.
os_k_read(req_id: i64, out_ptr: i32, out_cap: i64) -> i64
```

**Broker Obligations Enforced by `playground_os_host.mjs`**:
1. Fails closed on startup if `alien_os.wasm` exports legacy `os_step_json` or `os_boot_json`, or omits any of `os_k_boot` / `os_k_exec` / `os_k_read`.
2. Allocates strictly monotonic 52-bit `req_id` and `boot_id` counters centrally (never caller-supplied).
3. Refreshes domain principals exclusively from `os_k_boot`, `reboot`, and `domain_finish_respawn` kernel responses.
4. Handles Wasm linear-memory growth safely by recreating `Uint8Array(memory.buffer, ...)` after every call and handling `-1 - len` (`rc <= -17`) buffer resizing on pure `os_k_boot` / `os_k_read` without re-executing `os_k_exec`.

### 3.3 Canonical VFS Rules & Bounded Kernel Retention

- **Single Canonical Path Validator** (used on boot, `fs_read`, `fs_write`, `fs_list`):
  - Paths for `fs_read`/`fs_write`: must start with `/`, length `1..256`, printable ASCII `0x21..0x7E` only (no whitespace, NUL, control chars, or `\`), no trailing `/`, no `//`, no `.` or `..` segments.
  - `fs_list`: accepts `"/"` (list-only root) OR any canonical path; matches strictly on segment boundaries (`prefix == "/"` OR `path == prefix` OR `path` starts with `prefix + "/"`).
  - Immutable roots & subtrees: exact `/etc`, `/data/packs`, AND any path under `/etc/...` or `/data/packs/...` reject `fs_write` with `ERR_EROFS`.
  - Per-file cap: `<= 65,536` B; total VFS cap: `<= 524,288` B across `<= 64` files.
  - **Mandatory CAS**: Every file stores `{text, rev}`. Updating an existing file REQUIRES `(boot_id, expected_rev)` matching live `(st.boot_id, file.rev)` (`ERR_CONFLICT` otherwise); creating a new file requires explicit `create: true` (fails with `ERR_EEXIST` if already present).
- **Strict Bounded Kernel Table Retention & Effective-Validity Eviction**:
  - `caps`: max **128** entries. When full, evicts the oldest **effectively invalid** slot (`!active || boot_id != st.boot_id || obj_epoch != objects[oid].epoch || owner_gen != domains[owner].domain_gen`) so repeated `revoke-obj` / `restore` cycles never exhaust slots with stale active rows; fails closed with `ERR_CAP_TABLE_FULL` only if all 128 slots are effectively live.
  - `frames`: max **64** live/reclaimed frames (`in_flight` and unreleased `delivered` frames with live handles are NEVER evicted early; only `reclaimed` / `released` frames are eligible for eviction).
  - `retired_handles` tombstone ring: max **128** retired `handle_id`s (`fid@moves`) returning `TRAP ERR_MOVED`; older retired handles return `ERR_HANDLE_EXPIRED` (fail-closed, never falsely returning `OK`).
  - `ipc`: max **20** entries; `audit`: max **40** entries stored (`<= 160` chars each).
  - **Encoded snapshot budget**: `os-app-snapshot` accepts `{audit_limit: 20, cap_offset: 0, cap_limit: 40}` and redacts ONLY VFS metadata when `shell` lacks `o_vfs READ (1)` (so `Domains`, `Caps`, and `Restore Defaults` remain fully operable after `Revoke VFS`), keeping default Inspector poll payloads strictly `< 8 KiB`.

---

## 4. Runtime Coordination, Linear IPC, AI Confirmation & Crash Recovery

### 4.1 `AlienOsHost` Principal Ports & `RUNNING -> QUIESCING -> RECOVERING -> RUNNING/FAILED` Supervisor

`examples/alienpic/playground/web/playground_os_host.mjs` owns `alien_os.wasm` privately and issues generation-bound `KernelPort`s (`boot_id`, `caller_dom`, `caller_gen`, typed opcode allowlist). When a domain restarts, `AlienOsHost` issues a new `KernelPort` bound to `new_gen`; old ports permanently fail with `ERR_STALE_GEN`.

**Serialized Crash / Recovery State Machine** (per-domain Promise lock `crashChains[dom]`):

1. **Close Admission & Acquire Exclusive Domain Barrier (No Self-Deadlock)**:
   - Immediately flip the domain's admission gate closed and abort any active `runWithRecovery` attempt (`noRetry = true`) **before** awaiting the exclusive queue (so a watchdog trigger never waits behind itself!).
   - For `aliendb`, acquire `withDbLock("alienpic_db_lock_v2")` (in normal mode; in `framed_ro` mode use the latched memory-only adapter with zero IndexedDB calls).
2. **Phase A -- `domain_begin_crash(dom, caller, caller_gen)`** (inside barrier):
   - Validates `dom` is crashable and caller is authorized (`shell` non-framed OR `init` watchdog).
   - Sets `domains[dom].status = "quiescing"`, increments `domains[dom].domain_gen` -> `new_gen`, **deactivates ALL old-gen caps owned by `dom`**, and reclaims all frames where `owner == dom` OR `in_flight` with `src == dom || dst == dom`.
3. **Phase B -- Real Runtime Teardown**:
   - Terminates concrete Web Worker (`aliendw`, `alienml`, `alienai`) or discards `bExp`/`AlienWebHost` (`aliendb`, `alienpic-ui`), clearing all stale closures and pending approvals while `dom` holds zero active caps.
4. **Phase C -- `domain_begin_recovery(dom, new_gen)` (`init` port only)**:
   - Verifies `status == "quiescing"` and `domain_gen == new_gen`.
   - Transitions `status = "recovering"` and mints `new_gen` **recovery/default caps** strictly from hardcoded §2.4 defaults, **respecting BOTH `*k-framed-ro-locked*` AND `objects[oid].revoked_by_op`** (never minting active caps on an operator-revoked object!).
   - Recovery-only kernel admission rule: while `status == "recovering"`, normal user requests to `dom` remain rejected (`ERR_DOMAIN_RECOVERING`), while `init`-initiated bootstrap hydration (`ipc_reserve_move` for `BOOTSTRAP_*` into `dst` in `"recovering"`, and `fs_read` by `init` or recovering `aliendb`/`alienpic-ui` with valid `new_gen` `o_vfs READ`) is permitted.
5. **Phase D -- Re-Hydration**:
   - **`aliendw`**: If never lazily initialized, skips Worker spawn (stays lazy). If active, spawns fresh Worker bound to `new_gen` and re-hydrates last-ACKed base catalog (including local `.alndw` imports!) + both delta stripes from immutable copies via `transferLinearBuffer`, preserving `(workerGen, resetEpoch, catalogRev, stateRev)` fences.
   - **`alienml`**: Cancels in-flight continuations via `(boot_id, ml_gen, model_rev, wh_reset_epoch)` and clears derived UI scores/metrics. If active, spawns fresh Worker and re-transfers pretrained `recsys_pretrained.alnm` via `transferLinearBuffer`.
   - **`alienai`**: Remains unloaded (on-demand), all pending approval records cancelled.
   - **`aliendb`**: Re-instantiates `alienpic_backend.wasm`, reloads committed `db_bundle` + per-post media from IndexedDB (in normal mode; memory-only seed in `framed_ro`, distinguishing `missing` vs `corrupt`/`io_error`), reads `/apps/alienpic/backend.aln` from VFS, re-establishes session, and syncs `alienpic-ui`.
   - **`alienpic-ui`**: Reads `/apps/alienpic/alienpic.aln` from VFS, recompiles with `alien_touch_compiler.wasm`, mounts fresh `AlienWebHost`.
6. **Phase E -- `domain_finish_respawn(dom, new_gen, ok)` (`init` port only)**:
   - Verifies `status == "recovering"` and `domain_gen == new_gen`.
   - On `ok == true`: transitions `status = "running"`, increments `restarts`, allocates a fresh respawn frame, publishes new `KernelPort(boot_id, dom, new_gen)`, and logs `SUPERVISOR(init): restarted <dom>`.
   - On `ok == false`: transitions `status = "failed"`, **deactivates all `new_gen` caps**, reclaims any `in_flight` recovery frames, and surfaces a recovery failure banner (never publishing a half-ready domain).

### 4.2 Stage-Then-Publish Atomic `aliendb` Persistence & DB Incarnation

- **Stage-then-publish commits**: `playground_engine.mjs` computes candidate `{manifestB64, ckptB64, walBytes, txId, mediaAdd, bundleVer}` privately and commits `db_bundle` + per-post media keys (`media:<id>`) in ONE IndexedDB `readwrite` transaction (verifying `stored.bundleVer === expectedBundleVer` inside the transaction as an optimistic compare-and-commit fence when `navigator.locks` is unavailable, failing closed on conflict or abort!). Live in-memory engine state is published ONLY after `tx.oncomplete`; on abort/conflict, candidate state is discarded and live memory reloads from committed storage.
- **DB Incarnation (`db_incarnation`)**: `resetDb` atomically replaces `db_bundle`, clears/namespaces media keys, and increments durable `db_incarnation` (so `tx_id` can never alias across a reset!).
- **Framed Read-Only Mode**: Latched `HOST_FRAMED_RO` selects a strictly memory-only storage adapter on BOTH cold boot AND crash recovery (zero IndexedDB/Cache/localStorage accesses).
- **Read-Only AlienQL Parser**: `isReadOnlyAql(text)` skips `;` line comments and double-quoted string literals (`"..."` with `\` escapes), enforces exactly one balanced top-level S-expression, and allows ONLY read-only verbs (`query`, `tables`, `render-sql`, `render-ddl`); raw SQL strings, multi-form inputs, and all DML (`insert`, `update`, `delete`) fail closed, and backend responses are also verified to carry zero mutation side effects. SQL text exists strictly as read-only rendered export output via `db.sql_render` and `dw.sql_render`.
- **BroadcastChannel**: Wake-up hint only (triggers `loadPersistedDb()` inside `withDbLock`, never advances `tx_id` from BC payload).

### 4.3 Staged Two-Phase Linear IPC Transfer (`transferLinearBuffer`) & Binary Worker Protocol

1. **Immutable recovery source**: Callers retain immutable base copies; host creates a disposable copy `const txBuf = bytes.slice().buffer`.
2. **Phase 1 -- Reserve (`ipc_reserve_move`)**: Kernel verifies `(boot_id, src, src_gen)` `SEND (8)` + `(boot_id, dst, dst_gen)` `RECV (16)` on `chan_oid`, `chan.allowed_dst == dst`, `byte_len <= chan.max_bytes`, and `dst.status in {"running", "recovering"}`. Allocates `fid`, `handle_id = fid + "@0"`, and transfer ID `xid` (`state = "in_flight"`, storing `src_gen`, `dst_gen`, `chan_epoch`, `op_tag`).
3. **Phase 2 -- Post & Detach Staging**:
   - Host posts `{type, stageOnly: true, transferBuf: txBuf, xid, fid, dstGen}` via `worker.postMessage(msg, [txBuf])`. The Worker **stages** the received `ArrayBuffer` without applying it until the broker sends `{type: "IPC_RELEASE", xid}`.
   - If `postMessage` throws before detach (`txBuf.byteLength > 0`): host calls `ipc_abort_move(xid)` (releasing reservation cleanly).
   - Once detached (`txBuf.byteLength === 0`): host calls `ipc_commit_detach(xid)` -> kernel transfers ownership to `dst`, mints new handle `fid + "@1"`, and records old handle `fid + "@0"` in `retired_handles` (`TRAP ERR_MOVED`).
   - If `ipc_commit_detach` fails or throws ambiguously: host aborts the Worker attempt (terminating/recovering `dst` and reclaiming `xid` by either endpoint) rather than letting the Worker apply an unrecorded transfer.
4. **Phase 3 -- Release, Apply & Frame Release**:
   - After confirmed `ipc_commit_detach`, host sends `{type: "IPC_RELEASE", xid}` -> Worker applies the staged `ArrayBuffer` into Wasm linear memory (with base64 fallback only for legacy unit tests) and ACKs `{xid, dstGen}` -> host calls `ipc_release_frame(xid)` releasing the live handle for future bounded recycling.
- **Honest disclosure**: Transfer is zero-copy **across the JS main-thread to Worker hop**, followed by standard copy into Wasm linear memory inside the Worker.

### 4.4 Hardened AlienAI One-Shot Scoped Confirm Protocol

1. **Immutable Approval Record**: On AI tool proposal (`like_post(post_id)` or `draft_caption(world, caption)`), `workbench` validates against the v2 allowlist and creates an immutable record:
   `{proposal_id, tool, normalized_args, boot_id, ai_gen, ui_gen, llm_gen_id, acting_explorer, db_incarnation, preview_tx_id, backend_rev, state: "PENDING", cancelled: false}`.
   `canonical_scope = sha256Hex(canonicalJsonTuple)` binds ALL of these fields (zero delimiter ambiguity, zero FNV).
2. **Continuous Cancellation**: Cancel, Stop, Unload, new prompt (`llm_gen_id++`), explorer switch, WAL commit, DB reset, `alienai`/`alienpic-ui` crash, or OS reboot sets `rec.cancelled = true` on BOTH `PENDING` and `EXECUTING` records (until the irreversible commit boundary).
3. **Single-Use Atomic Execution**:
   - On Confirm click: synchronously verify `rec.state === "PENDING" && !rec.cancelled`; transition `rec.state = "EXECUTING"`.
   - **`like_post(post_id)`**:
     1. Acquire `withDbLock("alienpic_db_lock_v2")` -> perform **ONE** authoritative `loadPersistedDb()` reload.
     2. **Final post-await validation**: verify `!rec.cancelled`, live `boot_id`, `ai_gen`, `llm_gen_id`, `acting_explorer`, `db_incarnation`, `tx_id === rec.preview_tx_id`, and `backend_rev === rec.backend_rev`. If any drifted, set `rec.state = "STALE"` and refuse cleanly.
     3. Execute **three consecutive synchronous Wasm calls (zero `await` between them)** inside a private Confirm-only adapter deriving both scope and HTTP request from `rec`:
        - `cap_derive(wbPort, wb_db_cap, "alienai", mask=2, oneshot=true, scope=canonical_scope)` -> `cid`
        - `cap_consume(aiPort, cid, "o_db", req=2, scope=canonical_scope)` -> atomically validates & permanently deactivates `cid`
        - Non-reentrant, no-reload `runRequestDirectUnlocked("POST", "/api/posts/" + rec.normalized_args.post_id + "/like", ...)` staging candidate WAL!
     4. Await atomic IndexedDB `tx.oncomplete` -> publish committed state -> set `rec.state = "CONSUMED"` -> only THEN report success.
   - **`draft_caption(world, caption)`**:
     - Performs equivalent final freshness check (`!rec.cancelled`, `boot_id`, `ai_gen`, `ui_gen`, `llm_gen_id`, `acting_explorer`), derives & atomically consumes a one-shot scoped cap on **`o_ui_composer` (`WRITE`)** (NEVER `o_db` `WRITE`), pre-fills the Upload Composer fields, and marks `rec.state = "CONSUMED"`.

---

## 5. AlienOS Desktop Chrome & Zero-`innerHTML` Kernel Inspector UI

1. **AlienOS System Bar (Cosmic Dark & Crisp Light)**:
   - AlienOS + AlienPic lockup + live kernel `t=<N>` tick badge.
   - **Live Domain Health Strip**: clickable pills for `db`, `dw`, `ml`, `ai`, `ui` showing live status (`●` running, `○` lazy/unloaded, `⟳` recovering, `!` failed) + `g<domain_gen>`.
   - **Workspace Switcher**: `Playground` (default full-bleed 4-tab IDE + iOS 26 / Android 15 preview) | `Split OS` (live AlienOS Terminal + Kernel Inspector docked beside Playground) | `AlienOS` (full-screen OS view).
   - Global controls: `iOS 26` / `Android 15` skin toggle, `Cosmic Dark` / `Crisp Light` theme toggle (synced across OS chrome, IDE, and AlienPic Wasm VM), `Reboot OS` (disabled & kernel-blocked in `framed_ro`).
2. **AlienOS Terminal & 5-Tab Kernel Inspector (`playground_os_ui.mjs`)**:
   - **100% pure DOM (`document.createElement` + `textContent` + `replaceChildren`), ZERO `innerHTML`**.
   - Interactive `alien-os>` terminal with history + one-click scenario buttons (`Crash AlienDW`, `Crash AlienDB (WAL)`, `Linear IPC + ERR_MOVED`, `Revoke VFS`, `Restore Defaults`, `V1 MIR Demo`) -- mutating controls disabled in `framed_ro`.
   - 5 Inspector Subtabs: `Domains` (live `Crash & Respawn` buttons on crashable domains), `Caps & Objects` (live `Revoke Obj`, `Revoke Slot`, `Restore Defaults`), `Linear Frames` (`handle_id`, `owner`, `tombstones`, bytes, IPC log), `VFS` (canonical paths, `rev`, size, read preview, "Open in IDE"), and `Audit` (paginated live kernel audit stream).

---

## 6. Concrete File Plan, Byte Budget & Verification Gates

### 6.1 Concrete File Plan (Zero edits to `src/`, `lib/`, or `examples/alien_os/`)

- **`docs/ALIEN-OS-PLAYGROUND-DESIGN.md`:**
  - **Action:** NEW
  - **Purpose & Size Cap:** Converged architecture & security spec (zero em dashes)
- **`examples/alienpic/playground/build_playground.aln`:**
  - **Action:** EDIT
  - **Purpose & Size Cap:** Compile canonical `examples/alien_os/os_wasm_live.aln -> alien_os.wasm`, copy `alien-os-icon*.svg` & `playground_os_{host,ui}.mjs`
- **`examples/alienpic/playground/web/playground_os_host.mjs`:**
  - **Action:** NEW
  - **Purpose & Size Cap:** Section 10.4 declarative Playground manifest, Section 10.2 `os_k_boot`/`os_k_exec`/`os_k_read` broker, serialized `QUIESCING/RECOVERING` supervisor, staged 2-phase `transferLinearBuffer`, AI one-shot Confirm authorization
- **`examples/alienpic/playground/web/playground_os_ui.mjs`:**
  - **Action:** NEW
  - **Purpose & Size Cap:** Zero-`innerHTML` AlienOS Top Bar, Domain Health Strip, Terminal & 5-tab Kernel Inspector
- **`examples/alienpic/playground/web/playground_wh_worker.mjs` & `playground_ml_worker.mjs`:**
  - **Action:** EDIT
  - **Purpose & Size Cap:** Staged binary `ArrayBuffer` receive + `IPC_RELEASE` / `IPC_DISCARD` + `BOOTSTRAP_*` vs `VALIDATE_IMPORT` separation
- **`examples/alienpic/playground/web/playground_wasm_rt.mjs`:**
  - **Action:** NEW
  - **Purpose & Size Cap:** Shared fail-closed Wasm32 runtime bridge (unsigned pointer-bounds & overlap validation, bounded resize caps, trap/OOM recycling) and CSP-pinned Trusted Types Worker/SSR policies (`alien-pg-worker`, `alien-pg-ssr`)
- **`examples/alienpic/playground/web/playground_live_host.mjs`:**
  - **Action:** NEW
  - **Purpose & Size Cap:** Modular live AlienPic host mount, SVG charts, and upload helpers extracted from `playground_app.mjs` (paired with consolidated `alien_touch_web.mjs`)
- **`examples/alienpic/playground/web/{index.html,playground.css,playground_engine.mjs,playground_wh_client.mjs,playground_app.mjs}`:**
  - **Action:** EDIT
  - **Purpose & Size Cap:** Wire all subsystems through `osHost` & `playground_wasm_rt.mjs`, stage-then-publish atomic IDB WAL+media, `db_incarnation`, quote-aware AlienQL lexer, `forceCrashAndRespawn`, VFS CAS sync, Trusted Types CSP, `<= 640px` mobile-responsive layout, and AlienOS workspace switcher
- **`examples/alienpic/playground/web/playground_share.mjs`:**
  - **Action:** NEW
  - **Purpose & Size Cap:** Zero-server, CSP/Trusted-Types-safe `#pg1=`/`#pg1z=` shareable workspace permalink codec (`<= 32 KiB` decoded cap, baseline-relative, streaming zip-bomb rejection, allowlisted schema, read-only hydration on load)
- **`examples/alienpic/playground/native_oracle.aln`:**
  - **Action:** NEW
  - **Purpose & Size Cap:** Pure-Alien Native vs Wasm32 differential oracle verifying bit-exact AlienDW Wave 9 execution parity across all 5 `WAREHOUSE_PRESETS`, Gate A cross-target Mini-GPT parity (`--llm-parity`, `< 1e-4`), and Gate B cross-target ML parity including 3-step stateful AdamW (`--ml-parity`)
- **`bench/verify/playground/PlaygroundGuardProofs.lean`:**
  - **Action:** NEW
  - **Purpose & Size Cap:** 34 Init-only, zero-`sorry` Lean 4.36.0 safety proofs covering `wh_guard` abstract model bounds (incl. `<= 512` AST nodes, `<= 4,096` dim rows & `sr.rows * rightRowBytes <= 16 MiB`), AlienOS fail-closed trap recovery (`opRevokedObjs` & `opRevokedSlots`) vs explicit operator reboot (incl. post-reboot snapshot failure fault), Wasm32 linear-memory bounds/disjointness, exact-byte cache soundness & non-poisoning, `HashStr2` 2-string NULL isolation, `PlanFilter` cardinality preservation, `fe_sexpr` nesting depth caps, fused Star-Join slot disjointness, lazy `ChunkStrDict` load-factor safety, flat `f32-vec` AD indexing, and custom-section stripping preservation
- **`tests/web/alienpic_playground_e2e_test.aln`:**
  - **Action:** EDIT
  - **Purpose & Size Cap:** Keep Groups 1-16 passing + **Group 17** (500-case deterministic PRNG fuzz across AlienDB/AlienDW/ALNM1, Native-vs-Wasm32 differential oracle, exact-key cache invalidation & non-poisoning tests, and `#pg1=`/`#pg1z=` share permalink roundtrip/zip-bomb tests, verified on both Node v24 and Bun 1.3.11)
- **`bench/playground/{run_bench.mjs,results.json}`:**
  - **Action:** NEW
  - **Purpose & Size Cap:** Reproducible Wasm32 size, initial RAM, and cold+warm latency benchmark suite across Node v24 and Bun 1.3.11
- **`README.md`, `examples/alienpic/README.md`, `examples/alienpic/playground/README.md`:**
  - **Action:** EDIT
  - **Purpose & Size Cap:** Document AlienOS-hosted Playground architecture & live URL

### 6.2 Byte Budget
- `alien_os.wasm` (`examples/alien_os/os_wasm_live.aln` with `-O1 --verify-ir --wasm-compact --wasm-strip --wasm-min-pages 16 --wasm-stack-size 512`): **`269.6 KiB` raw / `101.6 KiB` gz9** (`1.0 MiB` init RAM, 0 imports, 0 custom sections), loaded in parallel with `alienpic_backend.wasm` (`185.0 KiB` gz9, `1.0 MiB` RAM) and `alien_touch_compiler.wasm` (`76.5 KiB` gz9, `1.0 MiB` RAM). Total 7-Wasm-module bundle is **`0.98 MiB` gz9** (`2.67 MiB` raw; `10.75 MiB` total / `3.31 MiB` eager cold-boot initial linear RAM).
- `alienpic_warehouse.wasm` (`342.3 KiB` gz9, `1.0 MiB` init RAM) and `alienpic_ml.wasm` (`107.8 KiB` gz9, `1.0 MiB` init RAM) compile with `-O1 --verify-ir --wasm-compact --wasm-strip --wasm-min-pages 16 --wasm-stack-size 256`; `alienpic_llm.wasm` (`144.6 KiB` gz9) compiles with `-O1 --verify-ir --wasm-strip --wasm-min-pages 16 --wasm-stack-size 256`; all three remain strictly lazy on-demand alongside 50K packs and the `q8` LLM.

### 6.3 Mandatory Verification Gates
1. **Legacy AlienOS golden compatibility**: `./build/alien-run --lib-dir lib examples/alien_os/test_os_native.aln` and `./build/alien-run --lib-dir lib examples/alien_os/test_os_wasm.aln` -> **PASS** (legacy stateless `os_boot_json`/`os_step_json` golden output + resize-retry untouched, PLUS new `os_kernel_wasm` stateful tests).
2. **Bundle build & fail-closed post-build Wasm32 gate**: `ALIEN_NO_MACRO_CACHE=1 ./build/alien-run --lib-dir lib examples/alienpic/playground/build_playground.aln --out-dir dist/alienpic-playground` -> **PASS** (enforces `--verify-ir --warn=non-exhaustive`, local `build/alien`, canonical sections, 0 imports across all 7 binaries, stripped metadata, 0 host/compiler provenance substrings, and `alien_os.wasm` exporting ONLY `os_k_*` and NOT `os_step_json`/`os_boot_json`).
3. **17-Group E2E Suite & Lean 4.36.0 Proofs** (`./build/alien-run --lib-dir lib tests/web/alienpic_playground_e2e_test.aln dist/alienpic-playground`, `NODE_BIN=$(which bun) ./build/alien-run --lib-dir lib tests/web/alienpic_playground_e2e_test.aln dist/alienpic-playground`, and `lean bench/verify/playground/PlaygroundGuardProofs.lean`):
   - **Groups 1–13**: All existing Playground v2 assertions PASS unchanged.
   - **Group 14 (AlienOS Kernel Governance, VFS & AI One-Shot Security)**:
     - Verifies `os_k_exec` rejects unbooted calls (`ERR_NOT_BOOTED`), duplicate-key JSON smuggling, non-monotonic `req_id`, and `framed_ro` downgrade (`*k-framed-ro-locked*` + `HOST_FRAMED_RO`); verifies pre-commit negative return leaves state untouched and `os_k_read(req_id)` is pure read-only retryable.
     - Verifies generation-bound `KernelPort`s reject stale-gen calls (`ERR_STALE_GEN`), scoped parents cannot re-derive (`ERR_CAP_NON_DELEGABLE`), `alienai` cannot receive durable `WRITE` (`ERR_UNTRUSTED_DURABLE_WRITE`), and operator `revoke-obj` persists across domain respawn until `supervisor_restore_defaults`.
     - Verifies VFS canonical paths (`..`, `.`, `//`, `\`, NUL, `> 256` B rejected; `/` list-only), immutable `/etc` & `/data/packs` roots and descendants (`ERR_EROFS`), mandatory `(boot_id, expected_rev)` CAS, `revoke-obj o_vfs` locking writes while Inspector remains usable, and `supervisor_restore_defaults`.
     - Verifies AI Confirm: `like_post` consumes one-shot `o_db` `WRITE` atomically with full context check (`explorer`, `db_incarnation`, `tx_id`, `backend_rev`, `llm_gen_id`, `ai_gen`), replay -> `ERR_CAP_REVOKED_SLOT`, tampered args/explorer/incarnation -> rejected, cancel during `EXECUTING` aborts before commit, `draft_caption` uses `o_ui_composer` (never `o_db` `WRITE`) and blocks double-click replay, and `domain_begin_crash("alienai")` invalidates derived caps before `cap_consume`.
     - Verifies `framed_ro` positive shell allowlist, quote-aware read-only AlienQL (`(query :from posts :where (= caption "a)b;c"))`), raw-SQL fail-closed rejection, render-only SQL export (`sql_render`), read-only starter Warehouse/ML previews (including after framed watchdog restart!), and 0 IndexedDB/Cache/localStorage writes.
     - Verifies bounded retention stress test (150+ grant/revoke/transfer/crash cycles stay within cap/frame/audit limits with effective-validity eviction and `< 8 KiB` default snapshots) + exact 52-bit counter saturation boundary check.
   - **Group 15 (Staged Linear IPC Detachment & Live Crash/Supervisor Recovery)**:
     - Verifies staged `transferLinearBuffer`: `ArrayBuffer.byteLength === 0` on detach, pre-detach `postMessage` throw calls `ipc_abort_move`, Worker stages until `IPC_RELEASE`, `ipc_release_frame` frees live handle, old `handle_id` traps `TRAP ERR_MOVED` even across multi-hop return, and revoking `o_ipc_dw` blocks transfer BEFORE `postMessage`.
     - Verifies serialized `RUNNING -> QUIESCING -> RECOVERING -> RUNNING/FAILED` for `aliendw`, `alienml`, `alienai`, `alienpic-ui`: terminates real Workers, bumps `domain_gen`, rejects non-crashable targets (`kernel`/`init`/`vfs`/`workbench`/`shell`), preserves lazy unopened domains, preserves local `.alndw` imports across `aliendw` crash, and leaves zero active caps on simulated recovery failure (`status="failed"`).
     - Verifies `crashDomain("aliendb")` inside `withDbLock`: discards backend Wasm + closure caches, re-instantiates `alienpic_backend.wasm`, replays atomic stage-then-publish IndexedDB WAL + per-post media entries, confirms acknowledged likes AND uploaded post media survive crash, and confirms aborted IDB transactions never corrupt live memory.
4. **Repo Gates**: `./build/alien-test --only 0` (Phase 0), `./build/alien-fmt --check examples/alien_os/*.aln examples/alienpic/playground/*.aln`, `./build/alien-run --lib-dir lib tools/scripts/sync-doc-links.aln --check`, `IP_HITS=0`, `git diff origin/main -- src/ lib/` empty, Profile B CSP + zero `innerHTML` scan, and independent adversarial code review (`APPROVE`).
5. **Live Deployment**: Deploy `/playground/` to `origin/gh-pages` (leaving root `index.html` and `/alienpic/` untouched) and verify live HTTP `200`.
