# Alien App Builder Guide

Build applications in Alien **progressively**: start with a 25-line single-target app, then opt into multi-platform durability, verified privacy (with free Lean 4 proofs as a byproduct of your checks), live AlienDW analytics, and Alien-ML ranking or AI assist **only when you need them**.

Every tier is strictly opt-in at the module level: apps that stop at Level 0 or Level 1 pay zero boilerplate and pull in zero warehouse or ML code.

> **Start here, then dive deeper:**
> [Install Alien](install.md) | [AlienMVC User Guide](mvc.md) · [Verified Privacy Guide](privacy.md) · [AlienDB User Guide](db.md) · [AlienDW User Guide](dw.md) · [Alien-ML User Guide](ml.md) · [AlienTouch Guide](touch.md) · [AlienOS API](os.md)

---

## The 5-Level Progressive Ladder

- **L0: Hello App:**
  - **When You Need It:** Prototype one screen or HTTP endpoint in 60 seconds
  - **What You Add:** `mvc.{core,router,view}` (or `touch.ui`)
  - **Excluded Weight:** No DB, Privacy, Sync, DW, or ML
  - **Guarantees Unlocked:** Typed routes, XSS-safe HTML or `AM_PROFILE_UI_V1` UI
- **L1: Universal Durable App:**
  - **When You Need It:** Persist data in AlienDB and ship to Web, AlienTouch, Desktop & AlienOS + live sync
  - **What You Add:** `db.store`, `mvc.{schema,universal,sync,display,desktop,os}`
  - **Excluded Weight:** No Privacy, DW, or ML
  - **Guarantees Unlocked:** Serializable MVCC, `Changeset` allowlists, `mvc-delta-v1` sync, Lean M1-M8 safety
- **L2: Verified Privacy:**
  - **When You Need It:** Protect owner-only/role/purpose fields & support user deletion (RTBF)
  - **What You Add:** `privacy.{policy,erasure}`, `mvc.privacy`
  - **Excluded Weight:** No DW engine, no ML serving/training; pure policy runs on `wasm32-web`
  - **Guarantees Unlocked:** Automatic field redaction, sink leak checks, restart-resumable erasure journal, **free Lean 4 owner-only & purpose proofs**
- **L3: Live Warehouse (WH):**
  - **When You Need It:** Real-time creator/admin analytics dashboards with zero ETL scripts
  - **What You Add:** `mvc.warehouse`, `dw.{aql,sql_render,db_cdc_actor}`
  - **Excluded Weight:** No ML serving/training runtime
  - **Guarantees Unlocked:** Privacy-filtered zero-ETL CDC (`private_notes`/`email` stripped before `ALNDWC1`), pre-filtered owner-scoped AQL, SQL export rendering
- **L4: ML Ranking & AI Assist:**
  - **When You Need It:** Feed ranking, semantic vector search & policy-checked AI streaming
  - **What You Add:** `mvc.ml`, `dw.ml_bridge`, `ml.{recsys_serve,infer_openai}`
  - **Excluded Weight:** GPU optional (`dw.gpu_ml_bridge` opt-in)
  - **Guarantees Unlocked:** Zero-skew WH/MVC features, consent/erasure-filtered RecSys/ANN ranking, field-filtered LLM SSE streaming

Every level is demonstrated live in progressive, layered files under [`examples/alienpic/mvc/`](../examples/alienpic/mvc/README.md).

---

## Level 0: Hello App (Single Target, Zero Ceremony)

**When to stop here:** You want a fast SSR web app, JSON API, or single-screen AlienTouch UI with zero persistence or privacy infrastructure.

```lisp
(import mvc.view :as v)
(import mvc.router :as r)

;; Compile-time XSS-escaped HTML view (zero runtime template parser).
(v/defview hello-page ((title str) (count i64))
  (:main
    (:h1 title)
    (:p (cat "Active items: " (str count)))))
```

- Web SSR uses `defview` (`mvc.view`, `SafeHtmlBuilder`) and `defapp` (`mvc.app`).
- Mobile/PWA/Desktop/AlienOS UIs use `defui-view` / `ui-node` (`mvc.universal`, `AM_PROFILE_UI_V1`).
- See the [AlienMVC User Guide](mvc.md) for the 60-second `alien-mvc` CLI scaffold.

---

## Level 1: Universal Durable App (4 Platforms + AlienDB + Live Sync)

**When to upgrade:** You need durable storage, multi-platform reach (**Web**, **AlienTouch**, **Native Desktop**, **AlienOS**), or offline-first live sync.

**What stays unchanged:** Your views and route handlers keep the same pure functional style.

**What you add:** One pure `--caps none --strict-types` schema module (`alienpic_schema.aln`) and one shared AlienDB repository (`alienpic_store.aln`, tables `10..14`). Every platform target compiles directly against the same schema and store:

- **Web (SSR + API + Live SSE):**
  - **Entry Point in `examples/alienpic/mvc/`:** `web_app.aln`
  - **View Layer:** `defview` (`SafeHtmlBuilder`)
  - **Storage & Isolation:** AlienDB (`db`) + `SyncBroker` (`--acr`)
- **AlienTouch (iOS / Android / PWA):**
  - **Entry Point in `examples/alienpic/mvc/`:** `touch_app.aln`
  - **View Layer:** `defui-view` (`AM_PROFILE_UI_V1`)
  - **Storage & Isolation:** `AM-CAP-STORAGE` + `SyncCursor` / `SyncOutbox`
- **Native Desktop:**
  - **Entry Point in `examples/alienpic/mvc/`:** `desktop_app.aln`
  - **View Layer:** `defui-view` -> `browser.paint` / pure Alien `touch.desktop_host` (`lib/touch/host_mods/desktop_host.aln`)
  - **Storage & Isolation:** Single `DiskDb` (`mvc.desktop`, sync table `65500`)
- **AlienOS:**
  - **Entry Point in `examples/alienpic/mvc/`:** `alienos_app.aln`
  - **View Layer:** `defui-view` -> `CompactDisplayFrame` (`<= 3,900 B`)
  - **Storage & Isolation:** 2-user-domain `os-run` (`app` R|W only, zero `G`/`K` + separate `compositor`)

Run all four platforms and their cross-platform `mvc-delta-v1` sync test:

```bash
./build/alien --acr --strict-types --lib-dir lib --file examples/alienpic/mvc/web_app.aln --run main
./build/alien --strict-types --lib-dir lib --file examples/alienpic/mvc/touch_app.aln --run main
./build/alien --strict-types --lib-dir lib --file examples/alienpic/mvc/desktop_app.aln --run main
./build/alien --lib-dir lib --file examples/alienpic/mvc/alienos_app.aln --run main
./build/alien --lib-dir lib --lib-dir examples/alienpic --file examples/alienpic/mvc/test_universal_alienpic.aln --run main
```

---

## Level 2: Add Verified Privacy (Proofs Free as a Byproduct of Checks)

**When to upgrade:** Your app stores private fields (like `email` or `private_notes`) that only the authenticated owner may see, or needs reliable user deletion (RTBF).

**What stays unchanged:** All Level-1 schemas, tables, and routes continue working untouched. Level 2 imports **zero** warehouse (`dw.*`) and **zero** ML (`ml.*`) code; `privacy.policy` and `mvc.privacy` compile cleanly under `--caps none --strict-types` and `wasm32-web`.

**What you add (~20 lines, see [`examples/alienpic/mvc/alienpic_privacy.aln`](../examples/alienpic/mvc/alienpic_privacy.aln)):**

Declare one `PrivacyPolicy` per table stating field visibility (`VIS-PUBLIC`, `VIS-AUTH`, `VIS-OWNER`, `VIS-OWNER-OR-ROLE`, `VIS-ROLE`, `VIS-DENY`) and allowed purposes (`PURP-CORE`, `PURP-ANALYTICS`, `PURP-ML-RANKING`, `PURP-ML-TRAINING`, `PURP-AI-ASSIST`):

```lisp
(pol/privacy-policy-new "alienpic_photo" (aps/AP-TBL-PHOTOS) "creator-id"
  (list
    (pol/privacy-rule-new "id"            (pol/VIS-PUBLIC) 15 0 nil)
    (pol/privacy-rule-new "world-id"      (pol/VIS-PUBLIC) 15 0 t)
    (pol/privacy-rule-new "creator-id"    (pol/VIS-PUBLIC) 15 0 nil)
    (pol/privacy-rule-new "title"         (pol/VIS-PUBLIC) 23 0 t)
    (pol/privacy-rule-new "caption"       (pol/VIS-PUBLIC) 23 0 t)
    (pol/privacy-rule-new "likes-count"   (pol/VIS-PUBLIC) 15 0 t)
    (pol/privacy-rule-new "private_notes" (pol/VIS-OWNER)  (pol/PURP-CORE) 0 nil)))
```

**What you get automatically from that single policy (zero Lean code written by you):**
1. **Authoritative Runtime Projection**: `mvc-privacy-project-row` reads `owner-id` strictly from the DB row (`creator-id`) and strips `private_notes` for guests and every non-owner (even role-bearing admins!).
2. **SyncDelta Protection**: `mvc-privacy-guard-sync-delta` parses via `parse-unique`, rejects nested containers, enforces an independent owner-channel audience gate, strips private fields, and re-serializes clean JSON.
3. **Startup Sink Leak Checks**: `mvc-privacy-audit-sink` fails closed if a public view, warehouse CDC projection, ML feature spec, or AI prompt asks for `private_notes` or `email`.
4. **Durable, Crash-Resumable Erasure**: `privacy-begin-erasure-disk` commits `_privacy_erased_subjects` (table `65510`, immediate logical deny fence surviving restarts) and `_privacy_cleanup_journal` (table `65511`) atomically inside AlienDB, tracking per-sink acknowledgments (`SINK-SYNC`, `SINK-DW`, `SINK-ML`) and per-purpose consent revocations.
5. **Free Machine-Checked Lean 4 Proofs**:
   - `build/alien-lean` extracts the actual executable checker in `lib/privacy/policy.aln` into `PrivacyPolicyExtracted.lean`, and `PrivacySafety.lean` proves universal isolation theorems (`P1`-`P9` and `P11`) directly on that extracted Alien code. `P10` covers a separate erasure model.
   - `privacy-emit-lean-cert` generates concrete per-app theorems (such as `alienpic_photo_private_notes_only_owner`, `alienpic_photo_private_notes_blocks_non_owner`, and `alienpic_user_email_never_in_warehouse_or_ml_train`) checked by `make verify-mvc`.

See the **[Verified Privacy Guide](privacy.md)** for full details and honest scope boundaries (we intentionally omit differential privacy and hermetic OS isolation to keep adoption effortless).

---

## Level 3: Add Live Warehouse Analytics (Zero-ETL AlienDW + AQL)

**When to upgrade:** You want real-time creator dashboards or global admin rollups without maintaining separate ETL pipelines or SQL databases.

**What stays unchanged:** Your OLTP tables, views, and Level-2 `PrivacyPolicy` stay untouched. Level 3 never imports Alien-ML serving/training.

**What you add (~30 lines, see [`examples/alienpic/mvc/alienpic_analytics.aln`](../examples/alienpic/mvc/alienpic_analytics.aln)):**
1. Derive a validated `DwProjectionSpec` via `mvc-dw-derive-schema`: `VIS-OWNER` fields (`private_notes`, `email`) are **physically absent** from the derived `DwSchema` and from the shadow `DbSnap` passed to `dw.db_cdc_actor` (`ALNDWC1` stripes never store private bytes!).
2. Query using **AlienQL (AQL)** only:
   - **Creator Analytics (`mvc-dw-query-owner-aql`)**: materializes an owner-exclusive `DwTable` via `mvc-dw-filter-table-rows` *before* AQL binding and structurally rejects `PlanJoin`, so Creator A can never observe Creator B's counts or sums:
     ```lisp
     (wh/mvc-dw-query-owner-aql wh policy viewer consent-fn erased-fn
       "(query :from photos :select ((count *) (sum likes-count)))")
     ```
   - **Admin Global Rollups (`mvc-dw-query-admin-aql`)**: gated by trusted `MvcWhConfig.admin-analytics-role` plus the live erased/consent deny fence.
   - **Durable HTAP Actor (`mvc-dw-durable-start`)**: verifies `.mvc_dw_projection.sha256` on startup (failing closed on missing or mismatched metadata) and fails closed with `dw-drain-pending` while erasure/consent cleanup intents are pending. The files follow the snapshot that you pass, so always pass the current one. After a refused push, send the same change again or start the table again ([details](dw.md)).
   - **SQL Export Rendering Only (`mvc-dw-export-sql`)**: renders parameterized PostgreSQL/DuckDB/SQLite strings via `dw.sql_render` for external BI exports (AlienDB and AlienDW execute AQL only).

---

## Level 4: Add ML Ranking & AI Assist (Alien-ML + Filtered ANN + LLM SSE)

**When to upgrade:** You want personalized feed ranking ("For You"), vector similarity search, offline model training from warehouse data, or streaming AI completions (auto-captioning / alt-text).

**What stays unchanged:** Your Level-1 store, Level-2 `PrivacyPolicy`, and Level-3 `DwProjectionSpec` stay untouched. `mvc.ml` is 100% pure (`--caps none`) and runs on CPU without requiring a GPU (NVIDIA `sm_80+` VRAM packing via `dw.gpu_ml_bridge` is strictly opt-in).

**What you add (~40 lines, see [`examples/alienpic/mvc/alienpic_ml.aln`](../examples/alienpic/mvc/alienpic_ml.aln)):**
1. **Validated Feature Specs (`MvcFeatureSpec`)**: Declare `input-fields` by name (`("world-id" "likes-count")`) and purpose (`PURP-ML-RANKING` or `PURP-ML-TRAINING`). Attempting to add `"private_notes"` or `"email"` fails closed immediately!
2. **Offline WH -> ML Training Export (`mvc-ml-export-dw-matrix`)**: Enforces the warehouse analytics fence *first*, then live `PURP-ML-TRAINING` consent, resolves column ordinals internally by name, and exports a dense `[N, D]` `DwMlTensor` via `dw.ml_bridge/dw-table-export-f32-matrix`.
3. **Consent- & Erasure-Filtered Feed Ranking (`mvc-ml-rank-candidates`)**: Filters out erased and non-consented subjects before calling `dw.ml_bridge/dw-ann-exact-simd-topk` and formatting responses via `ml.recsys_serve/format-recommend-response` (sharing the exact same authorized candidate list for chronological fallback).
4. **Policy-Checked AI Prompt Projection & SSE (`mvc-ai-build-chat-prompt`, `mvc-ai-stream-tokens`)**:
   - Only fields tagged with `PURP-AI-ASSIST` (e.g., `"title"`, `"caption"`) can enter the formatted Llama-3 / ChatML prompt; `"private_notes"` and `"email"` fail closed even for the photo owner.
   - Streams tokens through `ml.infer_openai`'s UTF-8-safe stop buffer into OpenAI SSE chunks.

Run the complete Level 1 through Level 4 E2E suite and verify all Lean 4 proofs (including the extracted privacy kernel and auto-generated AlienPic certificate):

```bash
make test-mvc
make verify-mvc
```

---

## Deep-Dive Engine Guides

- **Universal AlienMVC:**
  - **User Guide:** [AlienMVC User Guide](mvc.md)
  - **Architecture & Design Spec:** [Universal AlienMVC Design](designs/web/alien-mvc-universal-design.md) · [Web MVC Design](designs/web/alien-mvc-design.md)
- **Verified Privacy + WH + ML:**
  - **User Guide:** [Verified Privacy Guide](privacy.md)
  - **Architecture & Design Spec:** [Privacy, WH & ML Design](designs/ml/alien-privacy-wh-ml-design.md)
- **AlienWeb:**
  - **User Guide:** [AlienWeb User Guide](web.md)
  - **Architecture & Design Spec:** [AlienWeb Design](designs/web/alien-web-design.md)
- **AlienTouch & Alien-UI:**
  - **User Guide:** [AlienTouch Guide](touch.md)
  - **Architecture & Design Spec:** [Alien-UI Design](designs/touch/alien-ui-design.md)
- **AlienDB (AQL-only OLTP):**
  - **User Guide:** [AlienDB User Guide](db.md)
  - **Architecture & Design Spec:** [AlienDB Design](designs/db/alien-db-design.md)
- **AlienDW (AQL-only WH):**
  - **User Guide:** [AlienDW User Guide](dw.md)
  - **Architecture & Design Spec:** [AlienDW Design](designs/db/alien-dw-design.md)
- **Alien-ML & Inference:**
  - **User Guide:** [Alien-ML User Guide](ml.md)
  - **Architecture & Design Spec:** [Alien-ML Inference Spec](designs/ml/ml-infer.md)
- **AlienOS & AlienBrowser:**
  - **User Guide:** [AlienOS API](os.md)
  - **Architecture & Design Spec:** [AlienOS Design](designs/os/alien-os-design.md) · [AlienBrowser Design](designs/web/alien-browser-design.md)
- **Reference Sample:**
  - **User Guide:** [4-Platform AlienPic (L1-L4)](../examples/alienpic/mvc/README.md)
  - **Architecture & Design Spec:** [AlienPic Overview](../examples/alienpic/README.md)
