# Progressive Universal AlienMVC: Verified Privacy, AlienDW (Warehouse), and Alien-ML Integration

- **Status**: Approved v4.2 (Unanimous 3/3 APPROVE)
- **Target Repo**: `alienlang/alien` (strictly additive: `lib/privacy/`, `lib/mvc/{privacy,warehouse,ml}.aln`, `bench/verify/privacy/`, `tests/privacy/`, `examples/alienpic/mvc/`, `docs/`)
- **Non-Disruption Guarantee**: Zero edits to `src/`, zero edits to `lib/crypto*`, zero edits to `lib/db/*`, `lib/dw/*`, `lib/ml/*`, `lib/web/*`, and zero edits to existing `lib/mvc/{core,schema,router,view,model,app,controller}.aln`.
- **Prerequisites (Already Landed on `origin/main`)**:
  - Universal AlienMVC (`docs/ALIEN-MVC-UNIVERSAL-DESIGN.md`, `lib/mvc/{universal,sync,sync_broker,display,desktop,os}.aln`, `bench/verify/mvc/AlienMvcSafety.lean`)
  - AlienDB AQL-only MVCC + durable storage + zero-ETL bridge (`lib/db/{store,storage,dw_bridge}.aln`)
  - AlienDW AQL-only columnar lakehouse + durable HTAP CDC actor + ML/GPU bridges (`lib/dw/{db_bridge,db_cdc_actor,aql,sql_render,ml_bridge,gpu_ml_bridge}.aln`)
  - Alien-ML RecSys serving, ANN retrieval, continuous-batching LLM inference + OpenAI SSE (`lib/ml/{recsys,recsys_serve,infer_engine,infer_openai}.aln`)
  - Alien-to-Lean-4 mechanized extractor (`build/alien-lean --roots ...`)

---

## 1. Executive Summary & Design Philosophy

Most applications outgrow basic CRUD quickly: they add private user data that only its owner may see, live analytical dashboards backed by a warehouse, and ML ranking or AI features. In conventional ecosystems (Rails, Django, Next.js, Phoenix, Supabase), each tier introduces another language, serialization boundary, and ad-hoc filter. Private fields routinely leak through forgotten serializers, shared sync channels, warehouse ETL scripts, ML feature pipelines, or LLM prompts.

Alien compiles **UI + MVC + OLTP (`db`) + Warehouse (`dw`) + ML (`ml`)** inside one statically-typed, capability-checked, Lean-4-verifiable language. This design connects those layers under two principles:

1. **Progressive Introduction of Complexity (Levels 0 to 4) in Both Code and Docs**:
   - Every tier is strictly opt-in at the module level with zero boilerplate and zero extra runtime overhead for apps that stay at lower levels.
   - A developer starts at **Level 0** (~25 lines, in-memory, single target) and climbs to **Level 1** (multi-platform AlienDB + sync), **Level 2** (Verified Privacy), **Level 3** (Live AlienDW AQL analytics), and **Level 4** (Alien-ML ranking, ANN, and AI SSE) without rewriting earlier layers.
2. **Practical Verified Privacy: Proofs Free as a Byproduct of Checks (and Vice Versa)**:
   - We explicitly **omit differential privacy (DP), Renyi budget accountants, and hermetic OS/side-channel protection**. The goal is a clear, low-ceremony improvement over mainstream frameworks without academic overhead.
   - A developer writes **one concise, declarative `PrivacyPolicy`** per table (field visibility, allowed purposes, optional consent flags, and authoritative `owner-field`). That single policy drives:
     1. **Runtime enforcement** across Web/Touch/Desktop/AlienOS projection, `SyncBroker` delivery/publication, AlienDW zero-ETL CDC column stripping, Alien-ML feature export/ranking, AI prompt field projection, and durable subject erasure.
     2. **Startup/preflight sink audits** failing closed if a view, warehouse query, ML feature spec, or AI prompt references a disallowed field (such as `UserAccount.email` or `Photo.private_notes`).
     3. **Machine-checked Lean 4 proofs (`0 sorry`, Init-only) as a free byproduct**: `build/alien-lean` mechanically extracts the **exact executable Alien decision and field-projection functions** from `lib/privacy/policy.aln` into `bench/verify/privacy/PrivacyPolicyExtracted.lean`. `bench/verify/privacy/PrivacySafety.lean` proves universal theorems directly over the extracted code. An opt-in certificate emitter (`privacy-emit-lean-cert`) then generates concrete per-app Lean 4 theorems (verified by `lean -DwarningAsError=true` and checked for byte-for-byte freshness against the live app policy) certifying the app's policy decisions with zero Lean written by the app developer.

---

## 2. Progressive Complexity Ladder (Code & Guide Alignment)

Both the library dependency graph and `docs/ALIEN-APP-BUILDER-GUIDE.md` follow the exact same five-level ladder:

- **L0: Hello App:**
  - **Developer Goal:** Prototype a single-target app in 60 seconds
  - **Opt-In Modules Added:** `mvc.{core,router,view}` (or `touch.ui`)
  - **Excluded Stack Weight:** No DB, Privacy, Sync, DW, or ML serving/training
  - **Guarantees Unlocked:** Typed routes, XSS-safe HTML or `AM_PROFILE_UI_V1` UI
- **L1: Universal Durable App:**
  - **Developer Goal:** Ship one AlienDB schema across Web, AlienTouch, Desktop & AlienOS + sync
  - **Opt-In Modules Added:** `mvc.{schema,universal,sync,display,desktop,os}`, `db.store`
  - **Excluded Stack Weight:** No Privacy, DW, or ML serving/training
  - **Guarantees Unlocked:** Serializable MVCC, `Changeset` allowlists, `mvc-delta-v1` sync, Lean M1-M8 proofs
- **L2: Verified Privacy:**
  - **Developer Goal:** Protect owner-only/role/purpose fields + durable erasure fence
  - **Opt-In Modules Added:** `privacy.{policy,erasure}`, `mvc.privacy`
  - **Excluded Stack Weight:** No DW engine, no ML serving/training; pure policy/projection works on `wasm32-web`
  - **Guarantees Unlocked:** Authoritative owner-derived projection, sink leak checks, durable erasure journal, **free Lean 4 extracted proofs**
- **L3: Live Warehouse (WH):**
  - **Developer Goal:** Real-time AQL analytics dashboards with zero ETL scripts
  - **Opt-In Modules Added:** `mvc.warehouse`, `dw.{db_bridge,db_cdc_actor,aql,sql_render}`
  - **Excluded Stack Weight:** No ML serving/training runtime (`dw.schema` shares only lightweight numeric codecs)
  - **Guarantees Unlocked:** Privacy-projected shadow `DbSnap` + CDC to `ALNDWC1`, AQL-only vectorized rollups, pre-filtered owner-scoped AQL, SQL export rendering
- **L4: ML Ranking & AI Assist:**
  - **Developer Goal:** Feed ranking, vector search & policy-checked AI streaming
  - **Opt-In Modules Added:** `mvc.ml`, `dw.ml_bridge`, `ml.{recsys_serve,infer_openai}`
  - **Excluded Stack Weight:** GPU optional (`dw.gpu_ml_bridge` opt-in)
  - **Guarantees Unlocked:** Shared numeric feature transform across WH/MVC, consent/erasure-filtered RecSys/ANN ranking, field-filtered LLM SSE streaming

### Strict Acyclic Dependency DAG

```
Level 0-1: mvc.{core,schema,universal,sync,sync_broker,display,desktop,os} + db.*
                 |
Level 2a:  privacy.policy  (--caps none --strict-types, wasm32-web, alien-lean extracted)
                 |
Level 2b:  privacy.erasure (OLTP durable journal on db.{store,storage} ONLY: zero DW, zero ML, zero !actors)
           mvc.privacy     (--caps none --strict-types, wasm32-web: pure projection & SyncDelta parse-filter-reserialize; zero DW, zero ML, zero !actors)
                 |
      +----------+----------+------------------+
      |                     |                  |
Level 2c (opt-in !actors)   Level 3            Level 4
  Sync cleanup adapter       mvc.warehouse  mvc.ml
  (in app/sync shell:        (L2 + dw.*,    (L2 + dw.ml_bridge + ml.{recsys_serve,infer_openai},
   calls sync-broker-revoke)  registers DW       registers ML eviction hook)
                              cleanup hook)
```

- Level 2 (`privacy.{policy,erasure}` and `mvc.privacy`) NEVER imports `dw.*`, `ml.*`, or `mvc.sync_broker`.
- All effectful sink cleanup adapters (Sync broker `!actors`, AlienDW `CdcDel` push, Alien-ML cache eviction) are registered cleanly by the layers/entrypoints that import them, verified by standalone L0/L1/L2 build tests.

---

## 3. Pillar 1: Verified Privacy (`lib/privacy/` & `lib/mvc/privacy.aln`)

### 3.1 Core Decision Kernel (`lib/privacy/policy.aln`, `--caps none --strict-types`, `wasm32-web`)

Every runtime check and every Lean 4 extracted theorem runs on the **exact same pure kernel** using Alien fix61 integer ops (`fxand`, `fx=`, `fx<`, `fx<=`, `fx>`, `fx>=`) that `tools/lean/xa_lean_prelude.aln` models directly into `_typed` Lean companions.

#### Constants & Unconditional Entry Range Guards

- **`PRIVACY-MAX-ID`:**
  - **Value:** `4503599627370495` (`2^52 - 1`)
  - **Purpose:** Unified authenticated ID ceiling (aligned with `mvc.universal`, fits inside signed fix61)
- **`PRIVACY-MAX-PURP-MASK`:**
  - **Value:** `63` (`0b111111`)
  - **Purpose:** Strict upper bound on `allowed-purposes` and `consent-mask` (`0 <= mask <= 63`)
- **`PRIVACY-MAX-ROLE-MASK`:**
  - **Value:** `1073741823` (`2^30 - 1`)
  - **Purpose:** Strict upper bound on `viewer-roles` and `req-roles` (`0 <= roles <= 2^30 - 1`, never negative)

**Unconditional Entry Validation**: `privacy-field-allowed-core`, `privacy-public-sink-allowed-core`, and `privacy-shared-export-allowed-core` validate **every** mask/flag argument unconditionally at function entry (`0 <= allowed-purposes <= 63`, `0 <= subject-consent-mask <= 63`, `0 <= viewer-roles <= 2^30 - 1`, `0 <= req-roles <= 2^30 - 1`, `req-consent ∈ {0, 1}`, and `req-purpose ∈ {1, 2, 4, 8, 16, 32}`). Thus negative sentinels such as `-1` or malformed masks fail closed across **every** visibility mode, including `VIS-PUBLIC` and `req-consent = 0`.

#### Closed Visibility Lattice (`vis` code)

- **`VIS-PUBLIC`:**
  - **Code:** `0`
  - **Decision Rule (`privacy-vis-code-ok`):** Always `true` (after entry mask/purpose/consent checks pass)
- **`VIS-AUTH`:**
  - **Code:** `1`
  - **Decision Rule (`privacy-vis-code-ok`):** `(privacy-valid-id-p viewer-id)` (`1 <= viewer-id <= 2^52 - 1`)
- **`VIS-OWNER`:**
  - **Code:** `2`
  - **Decision Rule (`privacy-vis-code-ok`):** **Strictly owner-only** (no role/admin override): `(and (privacy-valid-id-p viewer-id) (privacy-valid-id-p owner-id) (fx= viewer-id owner-id))`
- **`VIS-OWNER-OR-ROLE`:**
  - **Code:** `3`
  - **Decision Rule (`privacy-vis-code-ok`):** `(and (privacy-valid-id-p viewer-id) (privacy-valid-role-mask-p viewer-roles) (privacy-valid-role-mask-p req-roles) (or (and (privacy-valid-id-p owner-id) (fx= viewer-id owner-id)) (and (fx> req-roles 0) (fx= (fxand viewer-roles req-roles) req-roles))))`
- **`VIS-ROLE`:**
  - **Code:** `4`
  - **Decision Rule (`privacy-vis-code-ok`):** `(and (privacy-valid-id-p viewer-id) (privacy-valid-role-mask-p viewer-roles) (privacy-valid-role-mask-p req-roles) (fx> req-roles 0) (fx= (fxand viewer-roles req-roles) req-roles))`
- **`VIS-DENY` (or any code `< 0` or `>= 5`):**
  - **Code:** `5`
  - **Decision Rule (`privacy-vis-code-ok`):** Unconditionally `false` (fail closed)

#### Closed Purpose Bitmask (`req-purpose` bit)

- **`PURP-CORE`:**
  - **Bit:** `1`
  - **Sink Binding (Fixed by Sink, Never Caller-Supplied):** Interactive UI, API responses, authenticated owner Sync (exempt from opt-in consent so core operation never deadlocks)
- **`PURP-ANALYTICS`:**
  - **Bit:** `2`
  - **Sink Binding (Fixed by Sink, Never Caller-Supplied):** AlienDW zero-ETL CDC projection & AQL analytics (consent-checkable)
- **`PURP-ML-RANKING`:**
  - **Bit:** `4`
  - **Sink Binding (Fixed by Sink, Never Caller-Supplied):** Online RecSys scoring & filtered ANN vector retrieval (consent-checkable)
- **`PURP-ML-TRAINING`:**
  - **Bit:** `8`
  - **Sink Binding (Fixed by Sink, Never Caller-Supplied):** Offline AlienDW-to-Alien-ML batch feature matrix export (consent-checkable)
- **`PURP-AI-ASSIST`:**
  - **Bit:** `16`
  - **Sink Binding (Fixed by Sink, Never Caller-Supplied):** Policy-checked record-field LLM prompt projection (consent-checkable)
- **`PURP-SECURITY`:**
  - **Bit:** `32`
  - **Sink Binding (Fixed by Sink, Never Caller-Supplied):** Security audit & erasure verification (exempt from opt-in consent so erasure/audit never deadlocks)

#### All 11 Extracted Kernel Roots (`alien-lean --roots ...`)

All 11 functions below live in `lib/privacy/policy.aln` using only `fx*` arithmetic/bitwise ops and structural recursion so `build/alien-lean` extracts them verbatim into `bench/verify/privacy/PrivacyPolicyExtracted.lean`:

1. `privacy-single-purpose-p (p i64) -> bool`: true iff `p ∈ {1, 2, 4, 8, 16, 32}`.
2. `privacy-valid-id-p (id i64) -> bool`: `(and (fx>= id 1) (fx<= id 4503599627370495))`.
3. `privacy-valid-purp-mask-p (m i64) -> bool`: `(and (fx>= m 0) (fx<= m 63))`.
4. `privacy-valid-role-mask-p (m i64) -> bool`: `(and (fx>= m 0) (fx<= m 1073741823))`.
5. `privacy-vis-code-ok (vis viewer-id owner-id viewer-roles req-roles : i64) -> bool`: validates role masks unconditionally and enforces the closed visibility lattice.
6. `privacy-purpose-ok (allowed-purposes req-purpose : i64) -> bool`: requires `(privacy-valid-purp-mask-p allowed-purposes)`, `(privacy-single-purpose-p req-purpose)`, and `(fx= (fxand allowed-purposes req-purpose) req-purpose)`.
7. `privacy-consent-ok (req-consent consent-mask req-purpose : i64) -> bool`:
   - Unconditionally requires `(privacy-single-purpose-p req-purpose)`, `(privacy-valid-purp-mask-p consent-mask)`, and `(or (fx= req-consent 0) (fx= req-consent 1))`.
   - If `req-consent == 0` OR `req-purpose == PURP-CORE (1)` OR `req-purpose == PURP-SECURITY (32)`: returns `true` (so a field with `PURP-CORE | PURP-ANALYTICS` and `req-consent = 1` still works in core UI while requiring consent for analytics!).
   - Otherwise (`req-consent == 1` and non-core purpose): returns `(fx= (fxand consent-mask req-purpose) req-purpose)`.
8. `privacy-field-allowed-core (vis allowed-purposes req-roles req-consent viewer-id owner-id viewer-roles req-purpose subject-consent-mask : i64) -> bool`: logical AND of `privacy-vis-code-ok`, `privacy-purpose-ok`, and `privacy-consent-ok`.
9. `privacy-public-sink-allowed-core (vis allowed-purposes req-consent req-purpose subject-consent-mask : i64) -> bool`: requires `vis == VIS-PUBLIC (0)` AND `privacy-purpose-ok` AND `privacy-consent-ok`. Used for public views and public Sync channels (e.g. `"feed"`).
10. `privacy-shared-export-allowed-core (vis allowed-purposes req-consent req-purpose subject-consent-mask : i64) -> bool`: requires `(or (fx= vis 0) (fx= vis 1))` (`VIS-PUBLIC` or `VIS-AUTH`) AND `privacy-purpose-ok` AND `privacy-consent-ok`. **Strictly NEVER admits `VIS-OWNER (2)`, `VIS-OWNER-OR-ROLE (3)`, `VIS-ROLE (4)`, or `VIS-DENY (5)`** into shared AlienDW stripes or offline ML training matrices.
11. `privacy-filter-field-pairs (rules-enc pairs viewer-id owner-id viewer-roles req-purpose subject-consent-mask)`: pure list filter over `(list (pair str str))` that looks up each key in `rules-enc` (deny-by-default if absent) and keeps the pair iff `privacy-field-allowed-core` returns `true`.

#### Authoritative Provenance Binding

1. **Separated Contexts**:
   ```lisp
   ;; Authenticated caller identity ONLY (from verified session/JWT).
   (struct ViewerAuth
     (viewer-id i64)      ;; 0 = guest; 1..2^52-1 = verified principal
     (viewer-roles i64))  ;; verified role bitmask (0..2^30-1)

   ;; Row-subject privacy metadata loaded fresh from the authoritative DB snapshot.
   (struct SubjectMeta
     (owner-id i64)       ;; derived authoritatively from DB row[policy.owner-field]
     (consent-mask i64)   ;; loaded from owner's authoritative UserAccount row (0 if absent)
     (consent-epoch i64)  ;; monotonic consent version on UserAccount
     (erased bool))       ;; loaded from durable _privacy_erased_subjects table
   ```
2. **Authoritative Owner Extraction & Immutability**:
   - `privacy-project-row` and `mvc-privacy-project-row` NEVER accept a separate caller-supplied `owner-id`. They read `(get row-map (privacypolicy-owner-field policy))` directly from the authoritative DB-backed row map using strict canonical decimal parsing (`privacy-parse-canonical-id`: ASCII `'1'..'9'` followed by `'0'..'9'`, value in `[1, 2^52 - 1]`, rejecting `""`, `"0"`, `"007"`, `"+7"`, `"-1"`, `" 7"`, `"7.0"`), verifying equality against `subject-meta.owner-id` and failing closed on mismatch or parse error.
   - `policy.owner-field` is server-assigned on insert and excluded from all update `Changeset` `:permit` allowlists.
3. **Sink-Fixed Purpose & Single Policy Representation**:
   - Every sink fixes its own `req-purpose` internally (`PURP-CORE` for UI/Sync, `PURP-ANALYTICS` for WH, `PURP-ML-RANKING` for ranking, `PURP-ML-TRAINING` for offline ML export, `PURP-AI-ASSIST` for AI prompts).
   - `FieldPrivacyRule.req-consent` (`bool`) maps strictly to `0` (`nil`) or `1` (`t`) when passed to the extracted kernel.
   - `PrivacyPolicy` stores a single validated `(rules (list FieldPrivacyRule))` constructed exclusively via `privacy-policy-new`, which rejects empty names, `table-id < 0`, duplicate field names, invalid `vis` (`not in 0..5`), invalid `purposes` (`not in 0..63`), invalid `req-roles` (`not in 0..2^30-1`), or `VIS-ROLE`/`VIS-OWNER-OR-ROLE` with `req-roles == 0`.
   - **No PK pseudonymization exception**: Tables projected into AlienDW require a non-sensitive integer surrogate PK (`VIS-PUBLIC`, `PURP-CORE | PURP-ANALYTICS`, `req-consent = nil`) so `db.dw_bridge/db-cdc-events->dw-tx` aligns `CdcDel` tombstones canonically and Theorem `P4` holds with zero exceptions.

### 3.2 Free Proofs as a Byproduct of Checks (`bench/verify/privacy/`)

#### Layer A: Mechanically Extracted Core Proofs (`PrivacyPolicyExtracted.lean` + `PrivacySafety.lean`)

1. `bench/verify/privacy/PrivacyPolicyExtracted.lean` is generated verbatim by `build/alien-lean --file lib/privacy/policy.aln --module PrivacyPolicyExtracted --roots ...` (all 11 roots listed above) and verified byte-for-byte fresh in tests/CI.
2. `bench/verify/privacy/PrivacySafety.lean` (Init-only, `0 sorry`, `lean -DwarningAsError=true`) imports `PrivacyPolicyExtracted` and proves over the **extracted `_typed` Lean companions** (with explicit `aIn61` fix61 hypotheses where required, plus `AVal` non-truthy bounds for out-of-range inputs):
   - **`P1_owner_only_requires_owner`**: `privacy_field_allowed_core_typed 2 ap rr rc vid oid vroles purp cm = true -> vid = oid /\ 1 <= vid /\ vid <= 4503599627370495`.
   - **`P2_owner_only_blocks_guest`**: `vid <= 0 -> privacy_field_allowed_core_typed 2 ... = false`.
   - **`P3_owner_only_blocks_non_owner`**: `vid != oid -> privacy_field_allowed_core_typed 2 ... = false` (for ALL `vroles`, including every role bit set).
   - **`P4_owner_only_never_public_or_shared_export`**: Both `privacy_public_sink_allowed_core_typed` and `privacy_shared_export_allowed_core_typed` return `false` for `vis = 2` (and `vis in {3, 4, 5}`).
   - **`P5_purpose_soundness`**: If allowed is `true`, then `purp in {1,2,4,8,16,32}`, `0 <= ap <= 63`, and `aFxAndInt ap purp = purp`.
   - **`P6_consent_soundness`**: If `rc = 1`, `purp not in {1, 32}`, and allowed is `true`, then `0 <= cm <= 63` and `aFxAndInt cm purp = purp`; if `rc not in {0, 1}`, allowed is `false`.
   - **`P7_deny_by_default`** (stated per exact signature, including `VIS-PUBLIC` with `rc = 0`):
     - `privacy_field_allowed_core_typed` returns `false` for any `vis < 0`, `vis >= 5`, `purp not in {1,2,4,8,16,32}`, `ap < 0`, `ap > 63`, `cm < 0`, `cm > 63`, `vroles < 0`, `vroles > 1073741823`, `rr < 0`, `rr > 1073741823`, or `rc not in {0, 1}`.
     - `privacy_public_sink_allowed_core_typed` returns `false` for any `vis != 0`, `purp not in {1,2,4,8,16,32}`, `ap < 0`, `ap > 63`, `cm < 0`, `cm > 63`, or `rc not in {0, 1}`.
     - `privacy_shared_export_allowed_core_typed` returns `false` for any `vis not in {0, 1}`, `purp not in {1,2,4,8,16,32}`, `ap < 0`, `ap > 63`, `cm < 0`, `cm > 63`, or `rc not in {0, 1}`.
   - **`P8_role_strictness`**: For `vis = 4`, allowed `= true` implies `1 <= vid <= 4503599627370495`, `0 < rr <= 1073741823`, `0 <= vroles <= 1073741823`, and `aFxAndInt vroles rr = rr`.
   - **`P9_projection_non_leakage`** (over the **extracted** `privacy-filter-field-pairs`): every `(k, v)` in the output list has a matching rule passing `privacy_field_allowed_core_typed`; corollary: if `viewer != owner`, no `VIS-OWNER` field appears in the projected output.
   - **`P10_erasure_model_completeness`** (explicitly labeled an **abstract state-machine model theorem**, separate from extracted P1-P9): once `markErased(uid)` commits to the durable journal, the logical deny fence immediately excludes `uid` on every read path, drain retry is idempotent, and once `acked_sinks_mask` covers `required_sinks_mask`, `erasureComplete(uid)` holds.

#### Layer B: Zero-Boilerplate Per-App Lean Certificate (`privacy-emit-lean-cert`)

- App policies (e.g. `alienpic-photo-policy`, `alienpic-user-policy`) are pure literal definitions.
- `privacy-emit-lean-cert(module-name, policies)` sanitizes Lean identifiers strictly (ASCII `[A-Za-z_][A-Za-z0-9_]*`, rejecting collisions) and emits an Init-only Lean 4 file (`bench/verify/privacy/AlienPicPrivacyCert.lean`) importing `PrivacySafety`, with concrete per-field theorems discharged in 1 line via `P1`-`P8`.
- **Freshness & Audit Harness**: `make verify-mvc` builds `PrivacyPolicyExtracted.lean`, `PrivacySafety.lean`, and `AlienPicPrivacyCert.lean` in an isolated `LEAN_PATH` snapshot directory with `lean -DwarningAsError=true`, checks byte-for-byte freshness of BOTH `PrivacyPolicyExtracted.lean` and `AlienPicPrivacyCert.lean`, and runs the static gate + full axiom audit (`run_verify.aln`) covering every public theorem and imported module.

### 3.3 Durable, Resumable Cross-Layer Erasure & Consent Withdrawal (`lib/privacy/erasure.aln`)

Level 2 stays completely free of `dw.*`, `ml.*`, and `!actors` using a **durable journal inside AlienDB** and an explicit sink bitmask (`SINK-SYNC = 1`, `SINK-DW = 2`, `SINK-ML = 4`):

- **Reserved Privacy Tables in AlienDB** (disjoint from app tables `10..15` and desktop sync table `65500`):
  - Table `65510` (`_privacy_erased_subjects`): `(subject_id : i64 PK, erasure_epoch : i64)` (immediate, restart-durable logical deny fence; minimal numeric suppression list prevents resurrection from stale replays).
  - Table `65511` (`_privacy_cleanup_journal`): `(intent_id : i64 PK, subject_id : i64, kind : str ["erasure" | "consent_revoke"], intent_epoch : i64, revoked_purpose_bit : i64, targets_json : str [list of (table_id, pk)], required_sinks_mask : i64, acked_sinks_mask : i64)`.
- **Durable Transaction Boundary**:
  - Production / durable persistence runs through **`db.storage/disk-db-exec-txn-checked`** (handling uncertain commits and fenced `DiskDb` handles identically to `mvc.desktop`).
  - Pure in-memory unit tests can invoke the identical pure txn builders against `db.store/db-exec-txn`.
- **Two-Phase Execution (Immediate Logical Denial + Resumable Sink Drain)**:
  1. **Atomic OLTP Phase (`privacy-begin-erasure!`)**: Inside **ONE single durable transaction** (`disk-db-exec-txn-checked`), writes `_privacy_erased_subjects[uid]`, collects ALL owned PKs, rows authored by `uid` (likes/comments), and child rows attached to `uid`'s deleted content (via an app-provided collector callback) into `_privacy_cleanup_journal` with the app's exact `required_sinks_mask`, and deletes those OLTP rows atomically. If the process crashes immediately afterward, reopening `DiskDb` preserves both `_privacy_erased_subjects` and the pending journal intent!
  2. **Idempotent Registered Sink Drain (`privacy-drain-intent!`)**:
     - Refuses to acknowledge any bit in `required_sinks_mask` unless the corresponding sink adapter is actually registered AND returns `res/Ok`.
     - **Sync adapter (opt-in `!actors` shell, bit `1`)**: calls `sync-broker-revoke(b, uid, min-epoch, nil, abs-exp)` AND publishes authenticated `'delete` `SyncDelta`s on public channels so other clients evict erased rows.
     - **WH adapter (L3 `mvc.warehouse`, bit `2`)**: for `"consent_revoke"`, checks live `(fxand current_consent_mask revoked_purpose_bit) == 0` serialized against re-grant puts (if the user already re-granted that exact purpose bit, safely skips the delete and still sets bit `2` in `acked_sinks_mask` so `dw-drain-pending` never hangs); otherwise allocates the next authoritative monotonic `tx_id` strictly chained to the warehouse's `last_tx_id`, pushes canonical `CdcDel` tombstones via `db.dw_bridge/db-cdc-events->dw-tx`, and flushes.
     - **ML adapter (L4 `mvc.ml`, bit `4`)**: evicts cached feature/embedding rows keyed by `uid` and marks active index state refreshed.
  3. **Completion Receipt (`ErasureReceipt`)**: Issued ONLY when `(fxand acked_sinks_mask required_sinks_mask) == required_sinks_mask`. `receipt-sha256` is documented explicitly as a deterministic SHA-256 integrity digest (not a signed cryptographic MAC).
- **Consent Withdrawal vs Re-Grant**:
  - Updating `UserAccount.consent_mask` increments `UserAccount.consent_epoch` atomically.
  - Revoking `PURP-AI-ASSIST` takes effect immediately on the next prompt call (live DB consent lookup, no persisted cache to drain). Revoking any cached-sink purpose bit `P in {PURP-ANALYTICS, PURP-ML-RANKING, PURP-ML-TRAINING}` writes one `"consent_revoke"` intent per revoked bit (`revoked_purpose_bit = P`, `intent_epoch = new_consent_epoch`) into `_privacy_cleanup_journal` in the same DB transaction.
  - Before applying a `"consent_revoke"` deletion in AlienDW or ML, the sink checks live `(fxand current_consent_mask revoked_purpose_bit) == 0` (serialized against re-grant puts). Thus revoking `ANALYTICS` at epoch 5 and then revoking `ML-RANKING` at epoch 6 still executes the `ANALYTICS` tombstone because bit `2` remains `0`; conversely, if the user re-granted bit `2`, the stale intent is skipped and acknowledged so `dw-drain-pending` clears cleanly.
  - On consent re-grant, the app explicitly records a re-sync / emits a fresh projected `CdcPut` for the subject's owned rows serialized with drain (never assuming passive CDC will re-emit previously tombstoned rows).
- **Live Deny Fence on Every Read Path**:
  - Every OLTP read, Sync delivery, WH query, and ML rank/export checks live `_privacy_erased_subjects` AND live `consent_mask` BEFORE returning rows (and durable WH aggregate RPCs fail closed with `Err "dw-drain-pending"` whenever an un-drained `SINK-DW` intent exists in `_privacy_cleanup_journal`!).

### 3.4 MVC Privacy Gate & Sync Guard (`lib/mvc/privacy.aln`)

Pure `--caps none --strict-types` (`wasm32-web` clean, zero `!actors`, zero DW/ML):

- **`mvc-privacy-load-subject-meta-for-row(snap, table-id, pk, owner-field, user-table-id) -> (res/Result SubjectMeta str)`**: authoritatively reads `owner-id` directly from the DB row at `(table-id, pk)` (never from client or delta payload!), then loads `consent_mask`, `consent_epoch`, and `_privacy_erased_subjects` membership from `snap`. For post-erasure delete routing after the OLTP row is removed, `mvc-privacy-load-subject-meta-for-erasure(snap, intent-id, table-id, pk, user-table-id)` binds `(table-id, pk)` to the committed `_privacy_cleanup_journal` target entry and its `subject_id`.
- **`mvc-privacy-project-row(policy, viewer, subject-meta, row-map) -> (res/Result (map str str) str)`**:
  - Fails closed if `subject-meta.erased == true`.
  - Extracts `owner-id` authoritatively from `row-map[policy.owner-field]` via `privacy-parse-canonical-id`, checks equality with `subject-meta.owner-id`, fixes `req-purpose = PURP-CORE`, and runs the extracted `privacy-filter-field-pairs` filter.
- **`mvc-privacy-audit-sink(policy, sink-kind, fields) -> (res/Result bool str)`**:
  - `'public-view` / `'public-sync` -> `privacy-public-sink-allowed-core(vis, purposes, 0, PURP-CORE, 0)`
  - `'owner-view` -> `vis in {VIS-PUBLIC, VIS-AUTH, VIS-OWNER, VIS-OWNER-OR-ROLE}` and `PURP-CORE`
  - `'warehouse-cdc` -> `privacy-shared-export-allowed-core(vis, purposes, 0, PURP-ANALYTICS, 0)`
  - `'ml-ranking` -> `privacy-shared-export-allowed-core(vis, purposes, 0, PURP-ML-RANKING, 0)`
  - `'ml-training` -> `privacy-shared-export-allowed-core(vis, purposes, 0, PURP-ML-TRAINING, 0)`
  - `'ai-prompt` -> `privacy-purpose-ok(purposes, PURP-AI-ASSIST)` and `vis in {VIS-PUBLIC, VIS-AUTH}` (or `'ai-prompt-owner` allowing `VIS-OWNER` ONLY if `PURP-AI-ASSIST` is ALSO explicitly set)
- **`mvc-privacy-guard-sync-delta(policy-registry, delta, channel-audience, viewer, subject-meta) -> (res/Result SyncDelta str)`**:
  - Looks up `PrivacyPolicy` strictly by `(syncdelta-model delta)` from `policy-registry` (unknown model fails closed).
  - **Strict Audience & Delete Authorization**: rejects any `channel-audience` outside `{'public-channel, 'owner-channel}`. If `channel-audience == 'owner-channel`, requires `(and (privacy-valid-id-p viewer.viewer-id) (fx= viewer.viewer-id subject-meta.owner-id))` BEFORE evaluating any fields (so a non-owner NEVER receives ANY delta, not even `VIS-PUBLIC` fields, on another user's private channel).
  - For `'delete` ops: requires authoritative publisher/delete authority established by the effectful shell from either the pre-delete DB row owner (`actor == owner`) or a committed `_privacy_cleanup_journal` erasure target (`mvc-privacy-load-subject-meta-for-erasure`), verifies the channel-audience gate, and returns a sanitized `SyncDelta` with `payload-json = "{}"`.
  - For `'put` / `'set-state` ops:
    1. Rejects if `subject-meta.erased == true`.
    2. Parses `payload-json` once via `json/parse-unique` (rejecting malformed JSON, duplicate decoded keys including unicode escapes like `\u0070rivate_notes`, non-object roots, and nested object/array containers).
    3. Authoritatively extracts `owner-id` from parsed `policy.owner-field` and verifies equality with freshly-loaded `subject-meta.owner-id`.
    4. Filters keys via `privacy-public-sink-allowed-core` (`'public-channel`) or `privacy-field-allowed-core` (`'owner-channel`).
    5. **Re-serializes a fresh canonical JSON string** via `json/encode` (never forwarding raw unprojected input bytes!).

---

## 4. Pillar 2: Universal AlienMVC <-> AlienDW Warehouse (`lib/mvc/warehouse.aln`)

### 4.1 Privacy-Projected Shadow `DbSnap`, Schema-Bound Manifests & Zero-ETL CDC

Because `dw.db_cdc_actor/dw-htap-durable-start` snapshots all columns of `table-id`, `mvc.warehouse` **NEVER passes a raw OLTP `DbSnap` to AlienDW**:

1. **`mvc-dw-derive-schema(db-schema, policy) -> (res/Result DwProjectionSpec str)`**:
   - Requires the integer surrogate PK column to have `VIS-PUBLIC`, `PURP-CORE | PURP-ANALYTICS`, `req-consent = nil`.
   - Admits ONLY columns whose `FieldPrivacyRule` passes `privacy-shared-export-allowed-core(vis, purposes, 0, PURP-ANALYTICS, 0)`.
   - **`VIS-OWNER`, `VIS-OWNER-OR-ROLE`, `VIS-ROLE`, `VIS-DENY`, and undeclared columns are physically absent from the projected `TableSchema` and `DwSchema`.**
   - **Mandatory `owner-field`**: fails closed unless `policy.owner-field` is an `i64` column in `db-schema` that passes `privacy-shared-export-allowed-core`, resolving `owner-col-idx >= 0` unconditionally so every WH and ML read path can enforce live owner/erased/consent fences.
   - Computes `analytics-consent-req : bool` (`true` iff ANY projected column has `req-consent = true`, defining the row-level consent rule cleanly) and a full provenance `projection-fingerprint` (SHA-256 over `table-id`, `table-name`, `owner-field`, `analytics-consent-req`, and every projected column's `(name, type, vis, purposes, req-consent)` tuple).
2. **`mvc-dw-project-snap(raw-snap, proj-spec, consent-lookup, erased-lookup) -> (res/Result DbSnap str)`** (takes validated `DwProjectionSpec` from `mvc-dw-derive-schema`):
   - Builds a fresh **privacy-projected shadow `DbSnap`** containing ONLY the projected columns and ONLY rows whose owner is NOT erased and satisfies `PURP-ANALYTICS` consent (when required).
   - **Persisted Manifest Identity**: `mvc-dw-durable-start` writes `projection-fingerprint` to `<warehouse-dir>/.mvc_dw_projection.sha256` on fresh initialization; if `<warehouse-dir>` already contains any persisted warehouse files and `.mvc_dw_projection.sha256` is **missing OR mismatches**, startup fails closed with `res/Err "dw-projection-mismatch"` unless explicitly rebuilt!
3. **`mvc-dw-project-cdc-tx(raw-cdc-tx, proj-spec, consent-lookup, erased-lookup, prev-tx-id) -> (res/Result DwCdcTx str)`** (takes validated `DwProjectionSpec`):
   - Projects each `CdcPut` row through `DwProjectionSpec`, converting erased or non-analytics-consented rows into canonical `CdcDel` tombstones while maintaining exact `(prev-tx-id, tx-id)` predecessor continuity via `db.dw_bridge`.

### 4.2 Honest Dual Backends & Materialized Owner Pre-Filter for AQL

Server config `MvcWhConfig` holds the trusted `admin-analytics-role` bitmask (never taken from request parameters).

1. **Backend A: In-Memory / Snapshot `HtapView` (`MvcWhView`) - Full Typed AQL**:
   - **Concrete Table Pre-Filter (`mvc-dw-filter-table-rows(policy, proj-spec, dw-tbl, filter-owner-opt, consent-lookup, erased-lookup)`)**:
     - First validates `proj-spec` against BOTH `policy` and `dw-tbl`'s `DwSchema` (`mvc-dw-validate-proj-spec`, verifying `proj-spec.owner-col-idx` matches `policy.owner-field` and all projected columns match `dw-tbl`, failing closed on mismatch).
     - Uses `proj-spec.owner-col-idx` (sole source of the owner ordinal) and `proj-spec.analytics-consent-req` (with `consent-lookup` and `erased-lookup` constructed server-side from the current `DbSnap`) to perform an explicit column-wise row gather directly on `DwTable` chunks, building a fresh filtered `DwTable` containing ONLY rows where:
       - `not (erased-lookup owner-id)` (immediate live deny fence),
       - if `proj-spec.analytics-consent-req`: `(fxand (consent-lookup owner-id) PURP-ANALYTICS) == PURP-ANALYTICS`, AND
       - when `filter-owner-opt = Some vid`: `row[proj-spec.owner-col-idx] == vid`.
   - **Owner-Scoped Creator Analytics (`mvc-dw-query-owner-aql(wh, policy, proj-spec, viewer, consent-lookup, erased-lookup, aql-str)`)**:
     1. Requires `(privacy-valid-id-p viewer.viewer-id)` and `(not (erased-lookup viewer.viewer-id))`.
     2. Validates `proj-spec` against `policy` and `wh`'s `DwTable` and uses `proj-spec.owner-col-idx` as the sole owner ordinal.
     3. Calls `mvc-dw-filter-table-rows` with `(Some viewer.viewer-id)` to materialize an owner-exclusive `DwTable`.
     4. Binds `aql-str` via `dw.aql/dw-aql-parse-plan` against the single-table map `(map wh.table-name owner-dw-tbl)`.
     5. **Structurally validates the bound `DwPlan` AST** (`mvc-dw-plan-single-table-p`), rejecting any `PlanJoin` or foreign table scan (not by string-searching `":join"`).
     6. Executes `dw.aql/dw-aql-eval-plan(cfg, tbl-map, (dwaqlbound-plan bound))`. Because the input table contains **zero rows from any other user**, no aggregate, sort, limit, or alias can observe foreign data.
   - **Admin Global Analytics (`mvc-dw-query-admin-aql(wh, wh-cfg, viewer, consent-lookup, erased-lookup, aql-str)`)**:
     - Requires `(privacy-vis-code-ok VIS-ROLE viewer.viewer-id 0 viewer.viewer-roles wh-cfg.admin-analytics-role)`.
     - Filters `DwTable` via `mvc-dw-filter-table-rows` with `None` (enforcing live erased/consent fence even before CDC drain!) before running `dw-aql-parse-plan` + `dw-aql-eval-plan`.
   - **SQL Export Rendering Only (`mvc-dw-export-sql(wh, wh-cfg, viewer, aql-str, dialect)`)**:
     - Same admin role gate; parses AQL into a bound `DwPlan` and renders parameterized SQL via `dw.sql_render/dw-render-query(dialect, tbl-map, (dwaqlbound-plan bound))` (never executing SQL).
2. **Backend B: Durable ACR HTAP Actor (`dw.db_cdc_actor`) - Fixed RPCs Only**:
   - Bootstrapped strictly from the **privacy-projected shadow `DbSnap`** with `.mvc_dw_projection.sha256` verification.
   - Checks live `_privacy_erased_subjects` AND rejects reads with `res/Err "dw-drain-pending"` whenever an un-drained `SINK-DW` cleanup intent exists in `_privacy_cleanup_journal`.
   - Truthfully exposes ONLY the actor's real RPCs:
     - `mvc-dw-durable-push-tx` (projects CDC tx through `mvc-dw-project-cdc-tx`),
     - `mvc-dw-durable-flush`,
     - `mvc-dw-durable-owner-count(wh, viewer, erased-lookup, pending-dw-p)` -> validates `(privacy-valid-id-p viewer.viewer-id)`, `(not (erased-lookup viewer.viewer-id))`, and `(not pending-dw-p)`, then reads `proj-spec.owner-col-idx` directly from `wh`'s startup-validated `DwProjectionSpec` (verified against `policy` and the projected `DwSchema` at `mvc-dw-durable-start`) and calls `dw-htap-durable-query-count(apid, proj-spec.owner-col-idx, viewer.viewer-id, viewer.viewer-id)`,
     - `mvc-dw-durable-admin-agg(wh, wh-cfg, viewer, pending-dw-p, group-col-name, val-col-name)` -> role-gated + `(not pending-dw-p)`, resolves column names internally to `i64` ordinals against the projected `DwSchema`, calls `dw-htap-durable-query-agg(apid, grp-idx, val-idx)`.

---

## 5. Pillar 3: Universal AlienMVC <-> Alien-ML (`lib/mvc/ml.aln`)

### 5.1 Policy-Checked Feature Specs & Authoritative Subject Provenance

```lisp
(struct MvcFeatureSpec
  (name str)
  (purpose i64)              ;; PURP-ML-RANKING (4) or PURP-ML-TRAINING (8) ONLY
  (input-fields (list str))  ;; validated by name against PrivacyPolicy
  (dim i64))                 ;; fixed output feature width (> 0)
```

- **`mvc-ml-validate-feature-spec(policy, spec) -> (res/Result bool str)`**:
  - Verifies `spec.purpose in {PURP-ML-RANKING, PURP-ML-TRAINING}`, `spec.dim > 0`, and non-empty `spec.input-fields`.
  - Verifies EVERY field in `spec.input-fields` is declared in `policy` and passes `privacy-shared-export-allowed-core(vis, purposes, 0, spec.purpose, 0)` (strictly rejecting `VIS-OWNER`, `VIS-OWNER-OR-ROLE`, `VIS-ROLE`, `VIS-DENY`, and fields lacking `spec.purpose`).
- **Offline Warehouse Matrix Export (`mvc-ml-export-dw-matrix(policy, proj-spec, spec, dw-tbl, consent-lookup, erased-lookup)`)**:
  - Forces `spec.purpose == PURP-ML-TRAINING`, runs `mvc-ml-validate-feature-spec`, and FIRST applies `mvc-dw-filter-table-rows(policy, proj-spec, dw-tbl, None, consent-lookup, erased-lookup)` (validating `proj-spec` against `policy` and `dw-tbl`'s schema, enforcing the live erased-subject fence AND `proj-spec.analytics-consent-req` warehouse fence so rows awaiting an analytics-revocation tombstone can never enter a training matrix even if training consent remains set!).
  - Next applies the training-specific row filter using `proj-spec.owner-col-idx` checking live `PURP-ML-TRAINING` consent whenever any field in `spec.input-fields` has `req-consent = t`.
  - **Resolves `feat-idxs (pvec i64)` internally by column name** from the validated `DwTable` schema (never trusting caller-supplied column indices!).
  - Exports the dense `[N, D]` `DwMlTensor` via `dw.ml_bridge/dw-table-export-f32-matrix(filtered-tbl, feat-idxs)`, stamped with `(policy-name, spec-name, row-count)`.
  - (Optional GPU note: on NVIDIA `sm_80+` silicon, apps pass individual `DwGpuCol` handles built from this exact consent/erasure-filtered `DwTable` into `dw.gpu_ml_bridge/dw-gpu-olap-pack-vram`.)
- **Online Serving Parity (`mvc-ml-extract-row-features`)**:
  - Applies the **exact same pure numeric projection** on live DB-backed rows, checking `erased-lookup` and `PURP-ML-RANKING` consent.

### 5.2 Consent- & Erasure-Filtered RecSys Ranking & ANN Retrieval

- **`mvc-ml-rank-candidates(policy, spec, consent-lookup, erased-lookup, query-vec, candidates, cat-lo, cat-hi, top-k, req-id, model-ver, dense-ctx, sparse-bags, item-slot, retrieval-us, ranking-us)`**:
  1. Validates `spec` for `PURP-ML-RANKING` against `policy`.
  2. Each `MlCandidate` carries `(id, owner-id, category, feature-vec)` constructed from authoritative DB-loaded records (never client-supplied ownership).
  3. **Pre-filters `candidates`** (shared by BOTH the ANN/RecSys path AND chronological fallback!) to drop any candidate where `(erased-lookup owner-id)` is true OR (when any field in `spec.input-fields` has `req-consent = t`) `consent-lookup(owner-id)` lacks `PURP-ML-RANKING`.
  4. Packs surviving candidates into `i64-vec` IDs, `i32-vec` categories, and flat `f32-vec` features and calls `dw.ml_bridge/dw-ann-exact-simd-topk(ids, cats, flat, spec.dim, cat-lo, cat-hi, query-vec, top-k)` -> returns ranked `(list (pair i64 f64))`.
  5. Unpacks ranked `(ids, scores)` into aligned `(list i64)` and `(list f64)`, optionally constructs `PredictItem` payloads for downstream DLRM scoring via `ml.recsys_serve/build-recommend-items(ids, dense-ctx, sparse-bags, item-slot, nil)` when `dense-ctx`/`sparse-bags` are provided, and formats the wire response via `ml.recsys_serve/format-recommend-response(req-id, ids, scores, scores, top-k, model-ver, retrieval-us, ranking-us)`.
  6. **Graceful fallback**: if `top-k <= 0` or zero embeddings survive, returns chronological order over the **exact same authorized, non-erased, consented candidate list**.

### 5.3 Policy-Checked Record-Field Prompt Projection & SSE Streaming (`ml.infer_openai`)

- **`mvc-ai-build-chat-prompt(policy, viewer, subject-meta, row-map, allowed-fields, system-prompt, user-instruction, template-kind)`**:
  1. Fails closed if `subject-meta.erased == true`.
  2. Authoritatively extracts `owner-id` from `row-map[policy.owner-field]` (verifying equality with `subject-meta.owner-id`).
  3. Checks EVERY field in `allowed-fields` via `privacy-field-allowed-core` with sink-fixed `PURP-AI-ASSIST (16)` and `subject-meta.consent-mask`. Fields lacking `PURP-AI-ASSIST` (such as `Photo.private_notes` and `UserAccount.email` in AlienPic) are rejected for ALL callers (including the owner); any `VIS-OWNER` field that explicitly opts into `PURP-AI-ASSIST` still requires `viewer == owner` + consent.
  4. Builds typed `ml.infer_openai/ChatMessage` structs from ONLY the projected fields and formats them via `format-chat-template` (`'llama3` or `'chatml`).
- **`mvc-ai-stream-tokens(req-id, created-unix, model, tokens, stop-strings)`**:
  - Passes tokens through `ml.infer_openai/stop-buffer-init`, `stop-buffer-push`, and `stop-buffer-flush` (UTF-8 safe) and emits OpenAI SSE chunks via `format-chat-sse-chunk(req-id, created-unix, model, role, content, finish-reason)` + `format-sse-done`.

---

## 6. Progressive 4-Platform AlienPic Reference (`examples/alienpic/mvc/`)

`examples/alienpic/mvc/` showcases Levels 1 through 4 cleanly in layered, opt-in files across **Web, AlienTouch, Desktop, and AlienOS** without breaking existing L1 entrypoints:

- **`alienpic_schema.aln` + `alienpic_store.aln`:**
  - **Level:** **L1**
  - **Contents:** Shared AlienDB schema & store across all 4 platforms (extends `Photo` with `private_notes` and adds table `15` `UserAccount` with `email`, `consent_mask`, `consent_epoch`; `author_id` excluded from update allowlists)
- **`alienpic_privacy.aln`:**
  - **Level:** **L2**
  - **Contents:** Pure literal `PhotoPolicy` + `UserPolicy` (`private_notes` & `email` marked `VIS-OWNER`, `PURP-CORE` only); owner-only projection; negative leak checks; durable `ap-begin-erasure!` journal (dispatched to registered Sync/WH/ML hooks by caller); generates `bench/verify/privacy/AlienPicPrivacyCert.lean`
- **`alienpic_analytics.aln`:**
  - **Level:** **L3**
  - **Contents:** Privacy-projected shadow `DbSnap` -> AlienDW `HtapView` + durable `dw.db_cdc_actor` (with `.mvc_dw_projection.sha256` check) + materialized pre-filtered owner-scoped AQL Creator Analytics + parameterized SQL export rendering (`sql_render`) + registered WH cleanup hook
- **`alienpic_ml.aln`:**
  - **Level:** **L4**
  - **Contents:** Shared feature spec (WH `DwMlTensor` + live serving), consent/erasure-filtered RecSys/ANN "For You" ranker (`dw-ann-exact-simd-topk` + `recsys_serve`), policy-checked streaming auto-caption prompt (`infer_openai`), and registered ML eviction hook
- **`{web,touch,desktop,alienos}_app.aln` + `test_universal_alienpic.aln`:**
  - **Level:** **L1-L4**
  - **Contents:** Exercises owner-only redaction, live AQL analytics summary, ML ranked feed, consent withdrawal + re-grant, and durable crash-resumable RTBF erasure across all 4 platforms

---

## 7. Honest Threat Model & Explicit Non-Goals

- **Guest or other user reads `'owner-only` field (`email`, `private_notes`):**
  - **Defense:** Extracted `privacy-vis-code-ok` enforces `viewer == owner` and `1 <= viewer <= 2^52-1`; `owner-id` derived authoritatively from DB row
  - **Verified By:** Lean 4 extracted `P1`, `P2`, `P3`, `P9` + `AlienPicPrivacyCert.lean`
- **Negative mask sentinel (`-1`) bypasses role, purpose, or consent check:**
  - **Defense:** Unconditional entry range checks inside extracted kernel before `fxand`
  - **Verified By:** Lean 4 extracted `P5`, `P6`, `P7`, `P8`
- **Admin role bypasses `'owner-only`:**
  - **Defense:** `VIS-OWNER (2)` ignores `viewer-roles`; admin override requires explicit `VIS-OWNER-OR-ROLE (3)`
  - **Verified By:** Lean 4 extracted `P3`
- **Private field or foreign row leaks on Sync channel:**
  - **Defense:** `mvc-privacy-guard-sync-delta` binds policy by `delta.model`, enforces independent owner-channel audience gate, parses via `parse-unique`, filters, and re-serializes
  - **Verified By:** Lean 4 `P4` + adversarial Sync JSON tests
- **Private field lands in AlienDW `ALNDWC1` stripes:**
  - **Defense:** `mvc-dw-project-snap` builds a privacy-projected shadow `DbSnap` + `.mvc_dw_projection.sha256` manifest check before `dw-htap-durable-start`
  - **Verified By:** Lean 4 `P4`, `P5` + durable HTAP test
- **Creator A reads Creator B's owner-scoped analytics:**
  - **Defense:** `mvc-dw-filter-table-rows` materializes owner-exclusive `DwTable` before AQL binding + AST check rejects `PlanJoin`
  - **Verified By:** WH adversarial test
- **Private or non-consented row enters ML training matrix or ranking:**
  - **Defense:** `mvc-ml-export-dw-matrix` requires `owner-field`, resolves ordinals by name, and pre-filters by live `PURP-ML-TRAINING` consent + `_privacy_erased_subjects`
  - **Verified By:** Lean 4 `P4`, `P5`, `P6` + ML negative tests
- **Process crash mid-erasure strands AlienDW or ML data:**
  - **Defense:** Durable `_privacy_erased_subjects` deny fence + `_privacy_cleanup_journal` written atomically via `disk-db-exec-txn-checked`; live fence blocks reads until registered sinks ack
  - **Verified By:** Lean 4 model `P10` + restart-resume erasure test
- **Delayed or consecutive consent-revokes race with re-grant:**
  - **Defense:** Live `(fxand current_consent_mask revoked_purpose_bit) == 0` checked per purpose bit serialized with re-grant puts; skipped stale intents still ack
  - **Verified By:** Consecutive-revoke & revoke/re-grant tests
- **Extracted Lean file or per-app cert drifts from Alien code:**
  - **Defense:** CI regenerates both `PrivacyPolicyExtracted.lean` and `AlienPicPrivacyCert.lean` and checks byte-for-byte identity
  - **Verified By:** `tests/privacy/` + `make verify-mvc`

**Explicit Non-Goals (Honest Scope Boundary)**:
- **No differential privacy or statistical re-identification defense** on public aggregate counts/sums.
- **No hermetic OS / side-channel / timing / compromised-root defense**.
- **Logical deletion vs physical reclamation**: `ALNDVD1` delete vectors and tombstones provide immediate logical exclusion; physical removal of historical stripes, WAL segments, offline backups, already-downloaded client copies, and already-trained neural weights is out of scope.
- **Free-text AI inputs (`system-prompt`, `user-instruction`)** are outside record-field projection; `mvc-ai-build-chat-prompt` certifies record-field flow only.
- **Policy certificates prove decision rules**, not that every custom controller remembered to call the projection gate (enforced via MVC helpers, sink audits, and integration tests).

---

## 8. Verification Plan & Acceptance Criteria

1. **Lean 4 Verification (`make verify-mvc` & `bench/verify/privacy/`)**:
   - `PrivacyPolicyExtracted.lean` freshly generated via `build/alien-lean` (all 11 roots, byte-identical freshness test).
   - `PrivacySafety.lean` proving `P1`-`P9` directly on **extracted** code + `P10` erasure state-machine model (`0 sorry`, Init-only, `lean -DwarningAsError=true`).
   - `AlienPicPrivacyCert.lean` emitted from live AlienPic policies, byte-identical freshness tested, and compiled with `lean -DwarningAsError=true`.
   - Isolated `LEAN_PATH` build + full static gate + axiom audit of every public theorem and imported module via `run_verify.aln`.
2. **Test Suites (`make test-mvc`)**:
   - `wasm32-web` compilation check for `lib/privacy/policy.aln` and `lib/mvc/privacy.aln`.
   - Separate L0/L1/L2 build checks confirming zero DW/ML imports in L0-L2 apps.
   - `tests/privacy/privacy_wh_ml_test.aln` covering all visibility/purpose/consent edge cases (including `-1` masks, non-canonical owner IDs, unicode-escaped Sync JSON keys, owner-channel audience enforcement, owner-field update rejection, `DiskDb` restart-resumable erasure journal, `dw-drain-pending` live fence, consecutive purpose revokes + interleaved re-grant fencing, shadow-`DbSnap` durable HTAP actor + missing/mismatched `.mvc_dw_projection.sha256` rejection + materialized pre-filtered owner AQL + `sql_render`, internal-ordinal ML export + `dw-ann-exact-simd-topk` + `recsys_serve`, and field-filtered `infer_openai` SSE).
   - Updated 4-platform `examples/alienpic/mvc/test_universal_alienpic.aln`.
3. **Repo Hygiene**:
   - `./build/alien-test --only 0` (Wave R0 size caps, `0` waivers), `./build/alien-fmt --check`, `sync-doc-links.aln --check` (`0` errors/drift, zero prose em dashes), zero `src/` or crypto edits, `IP_HITS=0`.
4. **Documentation**:
   - Progressive L0-L4 rewrite of `docs/ALIEN-APP-BUILDER-GUIDE.md`, new `docs/ALIEN-PRIVACY-GUIDE.md`, and cross-links in `docs/README.md`, `README.md`, `docs/ALIEN-MVC-GUIDE.md`, `docs/ALIEN-DW-GUIDE.md`, `docs/ML-GUIDE.md`, `docs/ALIEN-DB-GUIDE.md`, and `examples/alienpic/mvc/README.md`.
