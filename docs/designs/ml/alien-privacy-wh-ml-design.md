# Progressive Universal AlienMVC: Verified Privacy, AlienDW (Warehouse), and Alien-ML Integration

- **Status**: Approved v4.2 (unanimous 3/3 APPROVE)
- **Target Repo**: `alienlang/alien` (strictly additive: `lib/privacy/`, `lib/mvc/{privacy,warehouse,ml}.aln`, `bench/verify/privacy/`, `tests/privacy/`, `examples/alienpic/mvc/`, `docs/`)
- **Non-Disruption Guarantee**: zero edits to `src/`, `lib/crypto*`, `lib/db/*`, `lib/dw/*`, `lib/ml/*`, `lib/web/*`, and existing `lib/mvc/{core,schema,router,view,model,app,controller}.aln`.
- **Prerequisites (Already Landed on `origin/main`)**:
  - Universal AlienMVC (`docs/designs/web/alien-mvc-universal-design.md`, `lib/mvc/{universal,sync,sync_broker,display,desktop,os}.aln`, `bench/verify/mvc/AlienMvcSafety.lean`); AlienDB MVCC + durable storage + zero-ETL bridge (`lib/db/{store,storage,dw_bridge}.aln`); AlienDW columnar lakehouse + durable HTAP CDC actor + ML/GPU bridges (`lib/dw/{db_bridge,db_cdc_actor,aql,sql_render,ml_bridge,gpu_ml_bridge}.aln`).
  - Alien-ML RecSys, ANN, LLM inference + OpenAI SSE (`lib/ml/{recsys,recsys_serve,infer_engine,infer_openai}.aln`); the Lean 4 extractor (`build/alien-lean --roots ...`).

## 1. Executive Summary & Design Philosophy

Alien compiles **UI + MVC + OLTP (`db`) + Warehouse (`dw`) + ML (`ml`)** in one typed, capability-checked, Lean-4-verifiable language, so private fields cannot leak through per-tier serializers, sync channels, ETL, feature pipelines, or LLM prompts. Two principles:

1. **Progressive Introduction of Complexity (Levels 0 to 4) in Both Code and Docs**: every tier is opt-in per module with zero boilerplate and zero runtime overhead for apps that stay lower; apps climb L0 (~25 lines, in-memory, single target) to L4 without rewriting earlier layers (Section 2).
2. **Practical Verified Privacy: Proofs Free as a Byproduct of Checks (and Vice Versa)**: explicitly **omits differential privacy (DP), Renyi budget accountants, and hermetic OS/side-channel protection**. One declarative `PrivacyPolicy` per table (field visibility, allowed purposes, optional consent flags, authoritative `owner-field`) drives:
   - Runtime enforcement on every sink (projection, `SyncBroker`, AlienDW CDC, ML export/ranking, AI prompts, durable erasure).
   - Fail-closed startup/preflight sink audits (e.g. `UserAccount.email`, `Photo.private_notes`).
   - `0 sorry` Init-only Lean 4 proofs over the extracted kernel plus per-app certificates (Section 3.2) with zero app-written Lean.

## 2. Progressive Complexity Ladder (Code & Guide Alignment)

The library dependency graph and `docs/app-builder.md` follow the same five-level ladder (goal; opt-in modules; excluded weight; guarantees):

- **L0: Hello App:** single-target prototype in 60 seconds; `mvc.{core,router,view}` (or `touch.ui`); no DB, Privacy, Sync, DW, or ML serving/training; typed routes, XSS-safe HTML or `AM_PROFILE_UI_V1` UI.
- **L1: Universal Durable App:** one AlienDB schema across Web, AlienTouch, Desktop & AlienOS + sync; `mvc.{schema,universal,sync,display,desktop,os}`, `db.store`; no Privacy, DW, or ML; serializable MVCC, `Changeset` allowlists, `mvc-delta-v1` sync, Lean M1-M8 proofs.
- **L2: Verified Privacy:** owner-only/role/purpose fields + durable erasure fence; `privacy.{policy,erasure}`, `mvc.privacy`; no DW engine or ML, pure policy/projection works on `wasm32-web`; owner-derived projection, sink leak checks, durable erasure journal, **free Lean 4 extracted proofs**.
- **L3: Live Warehouse (WH):** real-time AQL dashboards, zero ETL scripts; `mvc.warehouse`, `dw.{db_bridge,db_cdc_actor,aql,sql_render}`; no ML runtime (`dw.schema` shares only lightweight numeric codecs); privacy-projected shadow `DbSnap` + CDC to `ALNDWC1`, AQL-only vectorized rollups, pre-filtered owner-scoped AQL, SQL export rendering.
- **L4: ML Ranking & AI Assist:** feed ranking, vector search & policy-checked AI streaming; `mvc.ml`, `dw.ml_bridge`, `ml.{recsys_serve,infer_openai}`; GPU optional (`dw.gpu_ml_bridge` opt-in); shared numeric feature transform across WH/MVC, consent/erasure-filtered RecSys/ANN ranking, field-filtered LLM SSE streaming.

**Strict acyclic dependency DAG**:

- Level 0-1 `mvc.{core,schema,universal,sync,sync_broker,display,desktop,os}` + `db.*` -> Level 2a `privacy.policy` (`--caps none --strict-types`, `wasm32-web`, `alien-lean` extracted) -> Level 2b `privacy.erasure` (OLTP durable journal on `db.{store,storage}` ONLY) and `mvc.privacy` (`--caps none --strict-types`, `wasm32-web`, pure projection & `SyncDelta` parse-filter-reserialize), both zero DW, zero ML, zero `!actors`.
- On top of L2: Level 2c opt-in `!actors` Sync cleanup adapter (app/sync shell, calls `sync-broker-revoke`); Level 3 `mvc.warehouse` (L2 + `dw.*`, registers the DW cleanup hook); Level 4 `mvc.ml` (L2 + `dw.ml_bridge` + `ml.{recsys_serve,infer_openai}`, registers the ML eviction hook).
- Level 2 (`privacy.{policy,erasure}`, `mvc.privacy`) NEVER imports `dw.*`, `ml.*`, or `mvc.sync_broker`. Effectful sink cleanup adapters (Sync broker `!actors`, AlienDW `CdcDel` push, Alien-ML cache eviction) are registered by the layers/entrypoints that import them, verified by standalone L0/L1/L2 build tests.

## 3. Pillar 1: Verified Privacy (`lib/privacy/` & `lib/mvc/privacy.aln`)

### 3.1 Core Decision Kernel (`lib/privacy/policy.aln`, `--caps none --strict-types`, `wasm32-web`)

Every runtime check and every extracted Lean 4 theorem runs on the **same pure kernel** using fix61 integer ops (`fxand`, `fx=`, `fx<`, `fx<=`, `fx>`, `fx>=`) that `tools/lean/prelude/xa_lean_prelude.aln` models into `_typed` Lean companions.

**Constants & unconditional entry range guards**:

- **`PRIVACY-MAX-ID`** = `4503599627370495` (`2^52 - 1`): unified authenticated ID ceiling (aligned with `mvc.universal`, fits signed fix61).
- **`PRIVACY-MAX-PURP-MASK`** = `63` (`0b111111`): bound on `allowed-purposes` and `consent-mask` (`0 <= mask <= 63`). **`PRIVACY-MAX-ROLE-MASK`** = `1073741823` (`2^30 - 1`): bound on `viewer-roles` and `req-roles` (`0 <= roles <= 2^30 - 1`, never negative).
- **Unconditional Entry Validation**: `privacy-field-allowed-core`, `privacy-public-sink-allowed-core`, and `privacy-shared-export-allowed-core` validate **every** mask/flag at entry (`0 <= allowed-purposes <= 63`, `0 <= subject-consent-mask <= 63`, `0 <= viewer-roles <= 2^30 - 1`, `0 <= req-roles <= 2^30 - 1`, `req-consent in {0, 1}`, `req-purpose in {1, 2, 4, 8, 16, 32}`).
  - Thus negative sentinels such as `-1` or malformed masks fail closed in **every** visibility mode, including `VIS-PUBLIC` and `req-consent = 0`.

**Closed visibility lattice (`vis` code; rule in `privacy-vis-code-ok`)**:

- **`VIS-PUBLIC`** `0`: always `true` (after entry checks). **`VIS-AUTH`** `1`: `(privacy-valid-id-p viewer-id)` (`1 <= viewer-id <= 2^52 - 1`).
- **`VIS-OWNER`** `2`: **strictly owner-only** (no role/admin override): `(and (privacy-valid-id-p viewer-id) (privacy-valid-id-p owner-id) (fx= viewer-id owner-id))`.
- **`VIS-OWNER-OR-ROLE`** `3`: `(and (privacy-valid-id-p viewer-id) (privacy-valid-role-mask-p viewer-roles) (privacy-valid-role-mask-p req-roles) (or (and (privacy-valid-id-p owner-id) (fx= viewer-id owner-id)) (and (fx> req-roles 0) (fx= (fxand viewer-roles req-roles) req-roles))))`.
- **`VIS-ROLE`** `4`: `(and (privacy-valid-id-p viewer-id) (privacy-valid-role-mask-p viewer-roles) (privacy-valid-role-mask-p req-roles) (fx> req-roles 0) (fx= (fxand viewer-roles req-roles) req-roles))`.
- **`VIS-DENY` (or any code `< 0` or `>= 5`)** `5`: unconditionally `false` (fail closed).

**Closed purpose bitmask (`req-purpose` bit; sink binding fixed by sink, never caller-supplied)**:

- **`PURP-CORE`** `1` (interactive UI, API responses, authenticated owner Sync; exempt from opt-in consent so core operation never deadlocks); **`PURP-ANALYTICS`** `2` (AlienDW zero-ETL CDC projection & AQL analytics); **`PURP-ML-RANKING`** `4` (online RecSys scoring & filtered ANN retrieval).
- **`PURP-ML-TRAINING`** `8` (offline AlienDW-to-Alien-ML batch feature export); **`PURP-AI-ASSIST`** `16` (policy-checked record-field LLM prompt projection); **`PURP-SECURITY`** `32` (security audit & erasure verification; consent-exempt so erasure/audit never deadlocks). Bits `2`-`16` are consent-checkable.

**All 11 extracted kernel roots (`alien-lean --roots ...`)**, in `lib/privacy/policy.aln` using only `fx*` ops and structural recursion, extracted verbatim into `bench/verify/privacy/PrivacyPolicyExtracted.lean`:

1. `privacy-single-purpose-p (p i64) -> bool`: true iff `p in {1, 2, 4, 8, 16, 32}`.
2. `privacy-valid-id-p (id i64) -> bool`: `(and (fx>= id 1) (fx<= id 4503599627370495))`.
3. `privacy-valid-purp-mask-p (m i64) -> bool`: `(and (fx>= m 0) (fx<= m 63))`.
4. `privacy-valid-role-mask-p (m i64) -> bool`: `(and (fx>= m 0) (fx<= m 1073741823))`.
5. `privacy-vis-code-ok (vis viewer-id owner-id viewer-roles req-roles : i64) -> bool`: validates role masks unconditionally and enforces the lattice.
6. `privacy-purpose-ok (allowed-purposes req-purpose : i64) -> bool`: requires `(privacy-valid-purp-mask-p allowed-purposes)`, `(privacy-single-purpose-p req-purpose)`, and `(fx= (fxand allowed-purposes req-purpose) req-purpose)`.
7. `privacy-consent-ok (req-consent consent-mask req-purpose : i64) -> bool`: unconditionally requires `(privacy-single-purpose-p req-purpose)`, `(privacy-valid-purp-mask-p consent-mask)`, and `(or (fx= req-consent 0) (fx= req-consent 1))`.
   - Returns `true` if `req-consent == 0` OR `req-purpose == PURP-CORE (1)` OR `req-purpose == PURP-SECURITY (32)` (so a `PURP-CORE | PURP-ANALYTICS` field with `req-consent = 1` still works in core UI); otherwise (`req-consent == 1` and non-core purpose) `(fx= (fxand consent-mask req-purpose) req-purpose)`.
8. `privacy-field-allowed-core (vis allowed-purposes req-roles req-consent viewer-id owner-id viewer-roles req-purpose subject-consent-mask : i64) -> bool`: AND of `privacy-vis-code-ok`, `privacy-purpose-ok`, `privacy-consent-ok`.
9. `privacy-public-sink-allowed-core (vis allowed-purposes req-consent req-purpose subject-consent-mask : i64) -> bool`: `vis == VIS-PUBLIC (0)` AND `privacy-purpose-ok` AND `privacy-consent-ok`; used for public views and public Sync channels (e.g. `"feed"`).
10. `privacy-shared-export-allowed-core (vis allowed-purposes req-consent req-purpose subject-consent-mask : i64) -> bool`: `(or (fx= vis 0) (fx= vis 1))` AND `privacy-purpose-ok` AND `privacy-consent-ok`; **NEVER admits `VIS-OWNER (2)`, `VIS-OWNER-OR-ROLE (3)`, `VIS-ROLE (4)`, or `VIS-DENY (5)`** into shared AlienDW stripes or offline ML training matrices.
11. `privacy-filter-field-pairs (rules-enc pairs viewer-id owner-id viewer-roles req-purpose subject-consent-mask)`: pure filter over `(list (pair str str))`, looking up each key in `rules-enc` (deny-by-default if absent) and keeping it iff `privacy-field-allowed-core` is `true`.

**Authoritative provenance binding**:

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

- **Authoritative owner extraction & immutability**: `privacy-project-row` and `mvc-privacy-project-row` NEVER accept a caller-supplied `owner-id`; they read `(get row-map (privacypolicy-owner-field policy))` from the DB-backed row with strict canonical decimal parsing.
  - `privacy-parse-canonical-id`: ASCII `'1'..'9'` then `'0'..'9'`, value in `[1, 2^52 - 1]`, rejecting `""`, `"0"`, `"007"`, `"+7"`, `"-1"`, `" 7"`, `"7.0"`. The parsed owner must equal `subject-meta.owner-id`; mismatch or parse error fails closed.
  - `policy.owner-field` is server-assigned on insert and excluded from all update `Changeset` `:permit` allowlists.
- **Sink-fixed purpose**: every sink fixes its own `req-purpose` (`PURP-CORE` UI/Sync, `PURP-ANALYTICS` WH, `PURP-ML-RANKING` ranking, `PURP-ML-TRAINING` offline ML export, `PURP-AI-ASSIST` AI prompts). `FieldPrivacyRule.req-consent` (`bool`) maps strictly to `0` (`nil`) or `1` (`t`) for the kernel.
- **Single policy representation**: `PrivacyPolicy` stores one validated `(rules (list FieldPrivacyRule))` built only by `privacy-policy-new`, which rejects empty names, `table-id < 0`, duplicate field names, invalid `vis` (`not in 0..5`), invalid `purposes` (`not in 0..63`), invalid `req-roles` (`not in 0..2^30-1`), or `VIS-ROLE`/`VIS-OWNER-OR-ROLE` with `req-roles == 0`.
- **No PK pseudonymization exception**: tables projected into AlienDW require a non-sensitive integer surrogate PK (`VIS-PUBLIC`, `PURP-CORE | PURP-ANALYTICS`, `req-consent = nil`) so `db.dw_bridge/db-cdc-events->dw-tx` aligns `CdcDel` tombstones canonically and Theorem `P4` holds with zero exceptions.

### 3.2 Free Proofs as a Byproduct of Checks (`bench/verify/privacy/`)

**Layer A: mechanically extracted core proofs (`PrivacyPolicyExtracted.lean` + `PrivacySafety.lean`)**: `PrivacyPolicyExtracted.lean` is generated by `build/alien-lean --file lib/privacy/policy.aln --module PrivacyPolicyExtracted --roots ...` (all 11 roots) and checked byte-for-byte fresh in tests/CI.

`bench/verify/privacy/PrivacySafety.lean` (Init-only, `0 sorry`, `lean -DwarningAsError=true`) imports `PrivacyPolicyExtracted` and proves over the **extracted `_typed` companions** (explicit `aIn61` fix61 hypotheses where required, `AVal` non-truthy bounds for out-of-range inputs):

- **`P1_owner_only_requires_owner`**: `privacy_field_allowed_core_typed 2 ap rr rc vid oid vroles purp cm = true -> vid = oid /\ 1 <= vid /\ vid <= 4503599627370495`.
- **`P2_owner_only_blocks_guest`**: `vid <= 0 -> privacy_field_allowed_core_typed 2 ... = false`. **`P3_owner_only_blocks_non_owner`**: `vid != oid -> privacy_field_allowed_core_typed 2 ... = false` (for ALL `vroles`, including every role bit set).
- **`P4_owner_only_never_public_or_shared_export`**: `privacy_public_sink_allowed_core_typed` and `privacy_shared_export_allowed_core_typed` return `false` for `vis = 2` (and `vis in {3, 4, 5}`).
- **`P5_purpose_soundness`**: allowed `true` implies `purp in {1,2,4,8,16,32}`, `0 <= ap <= 63`, and `aFxAndInt ap purp = purp`.
- **`P6_consent_soundness`**: if `rc = 1`, `purp not in {1, 32}`, and allowed is `true`, then `0 <= cm <= 63` and `aFxAndInt cm purp = purp`; if `rc not in {0, 1}`, allowed is `false`.
- **`P7_deny_by_default`** (per exact signature, including `VIS-PUBLIC` with `rc = 0`): `privacy_field_allowed_core_typed` is `false` for any `vis < 0`, `vis >= 5`, `purp not in {1,2,4,8,16,32}`, `ap < 0`, `ap > 63`, `cm < 0`, `cm > 63`, `vroles < 0`, `vroles > 1073741823`, `rr < 0`, `rr > 1073741823`, or `rc not in {0, 1}`.
  - `privacy_public_sink_allowed_core_typed` is `false` for any `vis != 0`; `privacy_shared_export_allowed_core_typed` for any `vis not in {0, 1}`; both also for `purp not in {1,2,4,8,16,32}`, `ap < 0`, `ap > 63`, `cm < 0`, `cm > 63`, or `rc not in {0, 1}`.
- **`P8_role_strictness`**: for `vis = 4`, allowed `= true` implies `1 <= vid <= 4503599627370495`, `0 < rr <= 1073741823`, `0 <= vroles <= 1073741823`, and `aFxAndInt vroles rr = rr`.
- **`P9_projection_non_leakage`** (over **extracted** `privacy-filter-field-pairs`): every `(k, v)` in the output has a matching rule passing `privacy_field_allowed_core_typed`; corollary: if `viewer != owner`, no `VIS-OWNER` field appears.
- **`P10_erasure_model_completeness`** (an **abstract state-machine model theorem**, separate from extracted P1-P9 and P11): once `markErased(uid)` commits to the durable journal, the logical deny fence excludes `uid` on every read path, drain retry is idempotent, and once `acked_sinks_mask` covers `required_sinks_mask`, `erasureComplete(uid)` holds.

**Layer B: zero-boilerplate per-app Lean certificate (`privacy-emit-lean-cert`)**: app policies (e.g. `alienpic-photo-policy`, `alienpic-user-policy`) are pure literals. `privacy-emit-lean-cert(module-name, policies)` sanitizes Lean identifiers (ASCII `[A-Za-z_][A-Za-z0-9_]*`, rejecting collisions) and emits an Init-only file (`bench/verify/privacy/AlienPicPrivacyCert.lean`) importing `PrivacySafety`, with per-field theorems discharged in 1 line via `P1`-`P8`.

- **Freshness & audit harness**: `make verify-mvc` builds `PrivacyPolicyExtracted.lean`, `PrivacySafety.lean`, and `AlienPicPrivacyCert.lean` in an isolated `LEAN_PATH` snapshot with `lean -DwarningAsError=true`, checks byte-for-byte freshness of BOTH generated files, and runs the static gate + full axiom audit (`run_verify.aln`) over every public theorem and imported module.

### 3.3 Durable, Resumable Cross-Layer Erasure & Consent Withdrawal (`lib/privacy/erasure.aln`)

Level 2 stays free of `dw.*`, `ml.*`, and `!actors` via a **durable journal inside AlienDB** and a sink bitmask (`SINK-SYNC = 1`, `SINK-DW = 2`, `SINK-ML = 4`):

- **Reserved privacy tables** (disjoint from app tables `10..15` and desktop sync table `65500`): table `65510` (`_privacy_erased_subjects`): `(subject_id : i64 PK, erasure_epoch : i64)` (immediate, restart-durable logical deny fence; minimal numeric suppression list prevents resurrection from stale replays).
  - Table `65511` (`_privacy_cleanup_journal`): `(intent_id : i64 PK, subject_id : i64, kind : str ["erasure" | "consent_revoke"], intent_epoch : i64, revoked_purpose_bit : i64, targets_json : str [list of (table_id, pk)], required_sinks_mask : i64, acked_sinks_mask : i64)`.
- **Durable transaction boundary**: production persistence runs through **`db.storage/disk-db-exec-txn-checked`** (uncertain commits and fenced `DiskDb` handles handled as in `mvc.desktop`); pure in-memory tests may run the same txn builders against `db.store/db-exec-txn`.
- **Two-phase execution**:
  1. **Atomic OLTP phase (`privacy-begin-erasure!`)**: in **ONE durable transaction** (`disk-db-exec-txn-checked`), writes `_privacy_erased_subjects[uid]`, collects ALL owned PKs, rows authored by `uid` (likes/comments), and child rows attached to `uid`'s deleted content (app-provided collector callback) into `_privacy_cleanup_journal` with the app's exact `required_sinks_mask`, and deletes those OLTP rows atomically.
     - A crash right after leaves both the fence and the pending intent intact on `DiskDb` reopen.
  2. **Idempotent registered sink drain (`privacy-drain-intent!`)**: never acknowledges a bit in `required_sinks_mask` unless that sink adapter is registered AND returns `res/Ok`.
     - **Sync adapter** (opt-in `!actors` shell, bit `1`): `sync-broker-revoke(b, uid, min-epoch, nil, abs-exp)` AND authenticated `'delete` `SyncDelta`s on public channels so other clients evict erased rows.
     - **WH adapter** (L3 `mvc.warehouse`, bit `2`): for `"consent_revoke"`, checks live `(fxand current_consent_mask revoked_purpose_bit) == 0` serialized against re-grant puts (if already re-granted, skips the delete and still sets bit `2` in `acked_sinks_mask` so `dw-drain-pending` never hangs); otherwise allocates the next monotonic `tx_id` chained to the warehouse's `last_tx_id`, pushes canonical `CdcDel` tombstones via `db.dw_bridge/db-cdc-events->dw-tx`, and flushes.
     - **ML adapter** (L4 `mvc.ml`, bit `4`): evicts cached feature/embedding rows keyed by `uid` and marks active index state refreshed.
  3. **Completion receipt (`ErasureReceipt`)**: issued ONLY when `(fxand acked_sinks_mask required_sinks_mask) == required_sinks_mask`. `receipt-sha256` is a deterministic SHA-256 integrity digest (not a signed MAC).
- **Consent withdrawal vs re-grant**: updating `UserAccount.consent_mask` atomically increments `UserAccount.consent_epoch`. Revoking `PURP-AI-ASSIST` applies on the next prompt (live DB lookup, no cache). Revoking a cached-sink bit `P in {PURP-ANALYTICS, PURP-ML-RANKING, PURP-ML-TRAINING}` writes one `"consent_revoke"` intent per bit (`revoked_purpose_bit = P`, `intent_epoch = new_consent_epoch`) into `_privacy_cleanup_journal` in the same transaction.
  - Before a `"consent_revoke"` deletion in AlienDW or ML, the sink checks live `(fxand current_consent_mask revoked_purpose_bit) == 0` (serialized against re-grant puts): revoking `ANALYTICS` at epoch 5 then `ML-RANKING` at epoch 6 still executes the `ANALYTICS` tombstone (bit `2` stays `0`); if bit `2` was re-granted, the stale intent is skipped and acknowledged so `dw-drain-pending` clears.
  - On re-grant the app explicitly records a re-sync / emits a fresh projected `CdcPut` for the subject's owned rows serialized with drain (never assuming passive CDC re-emits tombstoned rows).
- **Live deny fence on every read path**: every OLTP read, Sync delivery, WH query, and ML rank/export checks live `_privacy_erased_subjects` AND live `consent_mask` BEFORE returning rows; durable WH aggregate RPCs fail closed with `Err "dw-drain-pending"` while an un-drained `SINK-DW` intent exists in `_privacy_cleanup_journal`.

### 3.4 MVC Privacy Gate & Sync Guard (`lib/mvc/privacy.aln`)

Pure `--caps none --strict-types` (`wasm32-web` clean, zero `!actors`, zero DW/ML):

- **`mvc-privacy-load-subject-meta-for-row(snap, table-id, pk, owner-field, user-table-id) -> (res/Result SubjectMeta str)`**: reads `owner-id` from the DB row at `(table-id, pk)` (never from client or delta payload), then loads `consent_mask`, `consent_epoch`, and `_privacy_erased_subjects` membership from `snap`.
  - For post-erasure delete routing, `mvc-privacy-load-subject-meta-for-erasure(snap, intent-id, table-id, pk, user-table-id)` binds `(table-id, pk)` to the committed `_privacy_cleanup_journal` target and its `subject_id`.
- **`mvc-privacy-project-row(policy, viewer, subject-meta, row-map) -> (res/Result (map str str) str)`**: fails closed if `subject-meta.erased == true`; extracts `owner-id` from `row-map[policy.owner-field]` via `privacy-parse-canonical-id`, checks equality with `subject-meta.owner-id`, fixes `req-purpose = PURP-CORE`, and runs extracted `privacy-filter-field-pairs`.
- **`mvc-privacy-audit-sink(policy, sink-kind, fields) -> (res/Result bool str)`**:
  - `'public-view` / `'public-sync` -> `privacy-public-sink-allowed-core(vis, purposes, 0, PURP-CORE, 0)`; `'owner-view` -> `vis in {VIS-PUBLIC, VIS-AUTH, VIS-OWNER, VIS-OWNER-OR-ROLE}` and `PURP-CORE`.
  - `'warehouse-cdc` -> `privacy-shared-export-allowed-core(vis, purposes, 0, PURP-ANALYTICS, 0)`; `'ml-ranking` -> `privacy-shared-export-allowed-core(vis, purposes, 0, PURP-ML-RANKING, 0)`; `'ml-training` -> `privacy-shared-export-allowed-core(vis, purposes, 0, PURP-ML-TRAINING, 0)`.
  - `'ai-prompt` -> `privacy-purpose-ok(purposes, PURP-AI-ASSIST)` and `vis in {VIS-PUBLIC, VIS-AUTH}` (or `'ai-prompt-owner` allowing `VIS-OWNER` ONLY if `PURP-AI-ASSIST` is ALSO explicitly set).
- **`mvc-privacy-guard-sync-delta(policy-registry, delta, channel-audience, viewer, subject-meta) -> (res/Result SyncDelta str)`**: looks up `PrivacyPolicy` strictly by `(syncdelta-model delta)` from `policy-registry` (unknown model fails closed).
  - **Audience & delete authorization**: rejects any `channel-audience` outside `{'public-channel, 'owner-channel}`; if `channel-audience == 'owner-channel`, requires `(and (privacy-valid-id-p viewer.viewer-id) (fx= viewer.viewer-id subject-meta.owner-id))` BEFORE evaluating fields (a non-owner NEVER receives ANY delta, not even `VIS-PUBLIC` fields, on another user's private channel).
  - `'delete` ops require publisher/delete authority established by the effectful shell from the pre-delete DB row owner (`actor == owner`) or a committed `_privacy_cleanup_journal` erasure target (`mvc-privacy-load-subject-meta-for-erasure`), pass the audience gate, and return a sanitized `SyncDelta` with `payload-json = "{}"`.
  - `'put` / `'set-state` ops:
    - (1) reject if `subject-meta.erased == true`; (2) parse `payload-json` once via `json/parse-unique` (rejecting malformed JSON, duplicate decoded keys including unicode escapes like `\u0070rivate_notes`, non-object roots, and nested object/array containers).
    - (3) extract `owner-id` from parsed `policy.owner-field` and verify equality with freshly loaded `subject-meta.owner-id`; (4) filter keys via `privacy-public-sink-allowed-core` (`'public-channel`) or `privacy-field-allowed-core` (`'owner-channel`); (5) **re-serialize fresh canonical JSON** via `json/encode` (never forwarding raw input bytes).

## 4. Pillar 2: Universal AlienMVC <-> AlienDW Warehouse (`lib/mvc/adapters_mods/warehouse.aln`)

### 4.1 Privacy-Projected Shadow `DbSnap`, Schema-Bound Manifests & Zero-ETL CDC

`dw.db_cdc_actor/dw-htap-durable-start` snapshots all columns of `table-id`, so `mvc.warehouse` **NEVER passes a raw OLTP `DbSnap` to AlienDW**:

1. **`mvc-dw-derive-schema(db-schema, policy) -> (res/Result DwProjectionSpec str)`**: requires the integer surrogate PK column to be `VIS-PUBLIC`, `PURP-CORE | PURP-ANALYTICS`, `req-consent = nil`; admits ONLY columns passing `privacy-shared-export-allowed-core(vis, purposes, 0, PURP-ANALYTICS, 0)`. **`VIS-OWNER`, `VIS-OWNER-OR-ROLE`, `VIS-ROLE`, `VIS-DENY`, and undeclared columns are physically absent from the projected `TableSchema` and `DwSchema`.**
   - **Mandatory `owner-field`**: fails closed unless `policy.owner-field` is an `i64` column in `db-schema` passing `privacy-shared-export-allowed-core`, resolving `owner-col-idx >= 0` unconditionally so every WH and ML read path can enforce live owner/erased/consent fences.
   - Computes `analytics-consent-req : bool` (`true` iff ANY projected column has `req-consent = true`) and a provenance `projection-fingerprint` (SHA-256 over `table-id`, `table-name`, `owner-field`, `analytics-consent-req`, and every projected column's `(name, type, vis, purposes, req-consent)`).
2. **`mvc-dw-project-snap(raw-snap, proj-spec, consent-lookup, erased-lookup) -> (res/Result DbSnap str)`** (validated `DwProjectionSpec` from `mvc-dw-derive-schema`): builds a fresh **privacy-projected shadow `DbSnap`** with ONLY projected columns and ONLY rows whose owner is NOT erased and satisfies `PURP-ANALYTICS` consent (when required).
   - **Persisted manifest identity**: `mvc-dw-durable-start` writes `projection-fingerprint` to `<warehouse-dir>/.mvc_dw_projection.sha256` on fresh init; if `<warehouse-dir>` holds persisted warehouse files and `.mvc_dw_projection.sha256` is **missing OR mismatches**, startup fails closed with `res/Err "dw-projection-mismatch"` unless explicitly rebuilt.
3. **`mvc-dw-project-cdc-tx(raw-cdc-tx, proj-spec, consent-lookup, erased-lookup, prev-tx-id) -> (res/Result DwCdcTx str)`**: projects each `CdcPut` through `DwProjectionSpec`, converting erased or non-analytics-consented rows into canonical `CdcDel` tombstones with exact `(prev-tx-id, tx-id)` predecessor continuity via `db.dw_bridge`.

### 4.2 Honest Dual Backends & Materialized Owner Pre-Filter for AQL

Server config `MvcWhConfig` holds the trusted `admin-analytics-role` bitmask (never from request parameters).

1. **Backend A: In-Memory / Snapshot `HtapView` (`MvcWhView`) - Full Typed AQL**:
   - **Concrete table pre-filter (`mvc-dw-filter-table-rows(policy, proj-spec, dw-tbl, filter-owner-opt, consent-lookup, erased-lookup)`)**: first validates `proj-spec` against BOTH `policy` and `dw-tbl`'s `DwSchema` (`mvc-dw-validate-proj-spec`: `proj-spec.owner-col-idx` matches `policy.owner-field`, all projected columns match `dw-tbl`; fail closed on mismatch).
     - Using `proj-spec.owner-col-idx` (sole owner ordinal) and `proj-spec.analytics-consent-req` (with server-side `consent-lookup`/`erased-lookup` from the current `DbSnap`), gathers column-wise from `DwTable` chunks a fresh `DwTable` with ONLY rows where `not (erased-lookup owner-id)`, if `proj-spec.analytics-consent-req` then `(fxand (consent-lookup owner-id) PURP-ANALYTICS) == PURP-ANALYTICS`, and when `filter-owner-opt = Some vid`, `row[proj-spec.owner-col-idx] == vid`.
   - **Owner-scoped creator analytics (`mvc-dw-query-owner-aql(wh, policy, proj-spec, viewer, consent-lookup, erased-lookup, aql-str)`)**: (1) requires `(privacy-valid-id-p viewer.viewer-id)` and `(not (erased-lookup viewer.viewer-id))`; (2) validates `proj-spec` against `policy` and `wh`'s `DwTable`, using `proj-spec.owner-col-idx` as the sole owner ordinal; (3) `mvc-dw-filter-table-rows` with `(Some viewer.viewer-id)` materializes an owner-exclusive `DwTable`;
     - (4) binds `aql-str` via `dw.aql/dw-aql-parse-plan` against `(map wh.table-name owner-dw-tbl)`; (5) **structurally validates the bound `DwPlan` AST** (`mvc-dw-plan-single-table-p`), rejecting any `PlanJoin` or foreign table scan (not by string-searching `":join"`); (6) executes `dw.aql/dw-aql-eval-plan(cfg, tbl-map, (dwaqlbound-plan bound))`. The input holds **zero rows from other users**, so no aggregate, sort, limit, or alias can observe foreign data.
   - **Admin global analytics (`mvc-dw-query-admin-aql(wh, wh-cfg, viewer, consent-lookup, erased-lookup, aql-str)`)**: requires `(privacy-vis-code-ok VIS-ROLE viewer.viewer-id 0 viewer.viewer-roles wh-cfg.admin-analytics-role)`; filters via `mvc-dw-filter-table-rows` with `None` (live erased/consent fence even before CDC drain) before `dw-aql-parse-plan` + `dw-aql-eval-plan`.
   - **SQL export rendering only (`mvc-dw-export-sql(wh, wh-cfg, viewer, aql-str, dialect)`)**: same admin gate; renders parameterized SQL via `dw.sql_render/dw-render-query(dialect, tbl-map, (dwaqlbound-plan bound))` (never executing SQL).
2. **Backend B: Durable ACR HTAP Actor (`dw.db_cdc_actor`) - Fixed RPCs Only**: bootstrapped strictly from the **privacy-projected shadow `DbSnap`** with `.mvc_dw_projection.sha256` verification; checks live `_privacy_erased_subjects` AND rejects reads with `res/Err "dw-drain-pending"` while an un-drained `SINK-DW` intent exists. Exposes ONLY the actor's real RPCs:
   - `mvc-dw-durable-push-tx` (projects through `mvc-dw-project-cdc-tx`) and `mvc-dw-durable-flush`.
   - `mvc-dw-durable-owner-count(wh, viewer, erased-lookup, pending-dw-p)`: validates `(privacy-valid-id-p viewer.viewer-id)`, `(not (erased-lookup viewer.viewer-id))`, `(not pending-dw-p)`, reads `proj-spec.owner-col-idx` from `wh`'s startup-validated `DwProjectionSpec` (checked against `policy` and the projected `DwSchema` at `mvc-dw-durable-start`), and calls `dw-htap-durable-query-count(apid, proj-spec.owner-col-idx, viewer.viewer-id, viewer.viewer-id)`.
   - `mvc-dw-durable-admin-agg(wh, wh-cfg, viewer, pending-dw-p, group-col-name, val-col-name)`: role-gated + `(not pending-dw-p)`, resolves names to `i64` ordinals against the projected `DwSchema`, calls `dw-htap-durable-query-agg(apid, grp-idx, val-idx)`.

## 5. Pillar 3: Universal AlienMVC <-> Alien-ML (`lib/mvc/adapters_mods/ml.aln`)

### 5.1 Policy-Checked Feature Specs & Authoritative Subject Provenance

```lisp
(struct MvcFeatureSpec
  (name str)
  (purpose i64)              ;; PURP-ML-RANKING (4) or PURP-ML-TRAINING (8) ONLY
  (input-fields (list str))  ;; validated by name against PrivacyPolicy
  (dim i64))                 ;; fixed output feature width (> 0)
```

- **`mvc-ml-validate-feature-spec(policy, spec) -> (res/Result bool str)`**: `spec.purpose in {PURP-ML-RANKING, PURP-ML-TRAINING}`, `spec.dim > 0`, non-empty `spec.input-fields`, and EVERY field declared in `policy` and passing `privacy-shared-export-allowed-core(vis, purposes, 0, spec.purpose, 0)` (rejecting `VIS-OWNER`, `VIS-OWNER-OR-ROLE`, `VIS-ROLE`, `VIS-DENY`, and fields lacking `spec.purpose`).
- **Offline warehouse matrix export (`mvc-ml-export-dw-matrix(policy, proj-spec, spec, dw-tbl, consent-lookup, erased-lookup)`)**: forces `spec.purpose == PURP-ML-TRAINING`, runs `mvc-ml-validate-feature-spec`, and FIRST applies `mvc-dw-filter-table-rows(policy, proj-spec, dw-tbl, None, consent-lookup, erased-lookup)`.
  - That pre-filter enforces the live erased fence AND the `proj-spec.analytics-consent-req` fence, so rows awaiting an analytics-revocation tombstone never enter a training matrix even if training consent remains.
  - Then applies the training row filter on `proj-spec.owner-col-idx`, checking live `PURP-ML-TRAINING` consent whenever any field in `spec.input-fields` has `req-consent = t`; **resolves `feat-idxs (pvec i64)` internally by column name** from the validated schema (never caller-supplied indices); exports the dense `[N, D]` `DwMlTensor` via `dw.ml_bridge/dw-table-export-f32-matrix(filtered-tbl, feat-idxs)`, stamped `(policy-name, spec-name, row-count)`.
  - Optional GPU: on NVIDIA `sm_80+`, apps pass `DwGpuCol` handles built from this exact filtered `DwTable` into `dw.gpu_ml_bridge/dw-gpu-olap-pack-vram`.
- **Online serving parity (`mvc-ml-extract-row-features`)**: the **same pure numeric projection** on live DB-backed rows, checking `erased-lookup` and `PURP-ML-RANKING` consent.

### 5.2 Consent- & Erasure-Filtered RecSys Ranking & ANN Retrieval

- **`mvc-ml-rank-candidates(policy, spec, consent-lookup, erased-lookup, query-vec, candidates, cat-lo, cat-hi, top-k, req-id, model-ver, dense-ctx, sparse-bags, item-slot, retrieval-us, ranking-us)`**:
  1. Validates `spec` for `PURP-ML-RANKING` against `policy`. Each `MlCandidate` carries `(id, owner-id, category, feature-vec)` from authoritative DB-loaded records (never client-supplied ownership).
  2. **Pre-filters `candidates`** (shared by BOTH the ANN/RecSys path AND the chronological fallback), dropping any candidate with `(erased-lookup owner-id)` true OR (when any field in `spec.input-fields` has `req-consent = t`) `consent-lookup(owner-id)` lacking `PURP-ML-RANKING`.
  3. Packs survivors into `i64-vec` IDs, `i32-vec` categories, and flat `f32-vec` features and calls `dw.ml_bridge/dw-ann-exact-simd-topk(ids, cats, flat, spec.dim, cat-lo, cat-hi, query-vec, top-k)` -> ranked `(list (pair i64 f64))`.
  4. Unpacks into aligned `(list i64)` and `(list f64)`, optionally builds `PredictItem` payloads for DLRM scoring via `ml.recsys_serve/build-recommend-items(ids, dense-ctx, sparse-bags, item-slot, nil)` when `dense-ctx`/`sparse-bags` are given, and formats via `ml.recsys_serve/format-recommend-response(req-id, ids, scores, scores, top-k, model-ver, retrieval-us, ranking-us)`.
  5. **Graceful fallback**: if `top-k <= 0` or zero embeddings survive, returns chronological order over the **same authorized, non-erased, consented candidate list**.

### 5.3 Policy-Checked Record-Field Prompt Projection & SSE Streaming (`ml.infer_openai`)

- **`mvc-ai-build-chat-prompt(policy, viewer, subject-meta, row-map, allowed-fields, system-prompt, user-instruction, template-kind)`**: (1) fails closed if `subject-meta.erased == true`; (2) extracts `owner-id` from `row-map[policy.owner-field]` (equal to `subject-meta.owner-id`); (3) checks EVERY field in `allowed-fields` via `privacy-field-allowed-core` with sink-fixed `PURP-AI-ASSIST (16)` and `subject-meta.consent-mask`;
  - Fields lacking `PURP-AI-ASSIST` (e.g. AlienPic `Photo.private_notes`, `UserAccount.email`) are rejected for ALL callers, including the owner; a `VIS-OWNER` field that opts into `PURP-AI-ASSIST` still requires `viewer == owner` + consent. (4) Builds typed `ml.infer_openai/ChatMessage` structs from ONLY projected fields, formatted via `format-chat-template` (`'llama3` or `'chatml`).
- **`mvc-ai-stream-tokens(req-id, created-unix, model, tokens, stop-strings)`**: passes tokens through `ml.infer_openai/stop-buffer-init`, `stop-buffer-push`, `stop-buffer-flush` (UTF-8 safe) and emits OpenAI SSE chunks via `format-chat-sse-chunk(req-id, created-unix, model, role, content, finish-reason)` + `format-sse-done`.

## 6. Progressive 4-Platform AlienPic Reference (`examples/alienpic/mvc/`)

Layered opt-in files across **Web, AlienTouch, Desktop, and AlienOS**, without breaking existing L1 entrypoints:

- **L1** `alienpic_schema.aln` + `alienpic_store.aln`: shared schema & store (extends `Photo` with `private_notes`; adds table `15` `UserAccount` with `email`, `consent_mask`, `consent_epoch`; `author_id` excluded from update allowlists).
- **L2** `alienpic_privacy.aln`: literal `PhotoPolicy` + `UserPolicy` (`private_notes` & `email` `VIS-OWNER`, `PURP-CORE` only), owner-only projection, negative leak checks, durable `ap-begin-erasure!` journal (caller dispatches to registered Sync/WH/ML hooks), generates `bench/verify/privacy/AlienPicPrivacyCert.lean`.
- **L3** `alienpic_analytics.aln`: shadow `DbSnap` -> `HtapView` + durable `dw.db_cdc_actor` (`.mvc_dw_projection.sha256` check), owner-scoped AQL Creator Analytics, `sql_render` export, WH cleanup hook. **L4** `alienpic_ml.aln`: shared feature spec, "For You" ranker (`dw-ann-exact-simd-topk` + `recsys_serve`), streaming auto-caption (`infer_openai`), ML eviction hook.
- **L1-L4** `{web,touch,desktop,alienos}_app.aln` + `test_universal_alienpic.aln`: owner-only redaction, AQL summary, ranked feed, consent withdrawal + re-grant, crash-resumable RTBF erasure on all 4 platforms.

## 7. Honest Threat Model & Explicit Non-Goals

Threat -> defense (section) -> verified by:

- Guest/other user reads `'owner-only` field (`email`, `private_notes`) -> `privacy-vis-code-ok` (`viewer == owner`, `1 <= viewer <= 2^52-1`) + DB-derived `owner-id` (Section 3.1) -> `P1`, `P2`, `P3`, `P9` + `AlienPicPrivacyCert.lean`. Negative mask sentinel (`-1`) bypass -> entry range checks before `fxand` -> `P5`, `P6`, `P7`, `P8`. Admin bypasses `'owner-only` -> `VIS-OWNER (2)` ignores `viewer-roles`, override needs `VIS-OWNER-OR-ROLE (3)` -> `P3`.
- Private field or foreign row on Sync -> `mvc-privacy-guard-sync-delta` binds policy by `delta.model`, owner-channel gate, `parse-unique`, re-serialize (Section 3.4) -> `P4` + adversarial Sync JSON tests. Private field in AlienDW `ALNDWC1` stripes -> `mvc-dw-project-snap` shadow `DbSnap` + manifest check before `dw-htap-durable-start` (Section 4.1) -> `P4`, `P5` + durable HTAP test.
- Creator A reads Creator B's analytics -> owner-exclusive `DwTable` + `PlanJoin`-rejecting AST check (Section 4.2) -> WH adversarial test. Private/non-consented row in ML training or ranking -> `mvc-ml-export-dw-matrix` / `mvc-ml-rank-candidates` fences (Sections 5.1-5.2) -> `P4`, `P5`, `P6` + ML negative tests.
- Crash mid-erasure -> durable fence + journal via `disk-db-exec-txn-checked`, reads blocked until sinks ack (Section 3.3) -> model `P10` + restart-resume test. Consent-revoke vs re-grant races -> per-bit live check, stale intents still ack -> consecutive-revoke & revoke/re-grant tests. Extracted Lean/cert drift -> CI byte-identity regeneration -> `tests/privacy/` + `make verify-mvc`.

**Explicit non-goals**:

- No differential privacy or statistical re-identification defense on public aggregates; no hermetic OS / side-channel / timing / compromised-root defense.
- Logical deletion only (`ALNDVD1` delete vectors and tombstones give immediate logical exclusion; physical removal of historical stripes, WAL segments, offline backups, downloaded client copies, and trained neural weights is out of scope).
- Free-text AI inputs (`system-prompt`, `user-instruction`) are outside record-field projection (`mvc-ai-build-chat-prompt` certifies record-field flow only).
- Policy certificates prove decision rules, not that every custom controller calls the projection gate (enforced via MVC helpers, sink audits, and integration tests).

## 8. Verification Plan & Acceptance Criteria

1. **Lean 4 (`make verify-mvc`, `bench/verify/privacy/`)**: `PrivacyPolicyExtracted.lean` freshly generated via `build/alien-lean` (all 11 roots, byte-identical freshness test).
   - `PrivacySafety.lean` proving `P1`-`P9` on **extracted** code + `P10` model (`0 sorry`, Init-only, `lean -DwarningAsError=true`); `AlienPicPrivacyCert.lean` emitted from live policies, freshness tested, compiled with `lean -DwarningAsError=true`; isolated `LEAN_PATH` build + static gate + axiom audit of every public theorem and imported module via `run_verify.aln`.
2. **Tests (`make test-mvc`)**: `wasm32-web` compile check for `lib/privacy/policy.aln` and `lib/mvc/privacy.aln`; separate L0/L1/L2 build checks (zero DW/ML imports in L0-L2 apps); updated 4-platform `examples/alienpic/mvc/test_universal_alienpic.aln`.
   - `tests/privacy/privacy_wh_ml_test.aln`: all visibility/purpose/consent edge cases (`-1` masks, non-canonical owner IDs, unicode-escaped Sync JSON keys, owner-channel audience, owner-field update rejection, `DiskDb` restart-resumable erasure journal, `dw-drain-pending` fence, consecutive purpose revokes + interleaved re-grant fencing),
   - plus shadow-`DbSnap` durable HTAP actor + missing/mismatched `.mvc_dw_projection.sha256` rejection + pre-filtered owner AQL + `sql_render`, internal-ordinal ML export + `dw-ann-exact-simd-topk` + `recsys_serve`, and field-filtered `infer_openai` SSE.
3. **Repo hygiene**: `./build/alien-test --only 0` (Wave R0 size caps, `0` waivers), `./build/alien-fmt --check`, `sync-doc-links.aln --check` (`0` errors/drift, zero prose em dashes), zero `src/` or crypto edits, `IP_HITS=0`.
4. **Documentation**: progressive L0-L4 rewrite of `docs/app-builder.md`, new `docs/privacy.md`, cross-links in `docs/README.md`, `README.md`, `docs/mvc.md`, `docs/dw.md`, `docs/ml.md`, `docs/db.md`, and `examples/alienpic/mvc/README.md`.
