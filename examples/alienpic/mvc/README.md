# Universal AlienPic (`examples/alienpic/mvc/`)

Multi-platform **Universal AlienMVC + AlienDB** reference app organized **progressively across Levels 1 through 4** so you can adopt each layer independently without rewriting earlier code.

## Progressive File Layout

- **Level 1: Universal Core + 4 Platforms:**
  - **Files:** `alienpic_schema.aln`, `alienpic_store.aln`, `web_app.aln`, `touch_app.aln`, `desktop_app.aln`, `alienos_app.aln`, `test_universal_alienpic.aln`
  - **What It Demonstrates:** Shared pure schema & AlienDB store (tables `10..14`), `mvc-delta-v1` sync, running across Web SSR/API, AlienTouch, Native Desktop (`DiskDb`), and AlienOS (2-user-domain isolation)
- **Level 2: Verified Privacy:**
  - **Files:** `alienpic_privacy.aln`
  - **What It Demonstrates:** Concise `PhotoPolicy` + `UserPolicy` (`private_notes` & `email` strictly `VIS-OWNER`, `PURP-CORE` only), authoritative owner-derived projection, durable RTBF erasure journal (`65510..65511`), and automatic generation of [`bench/verify/privacy/AlienPicPrivacyCert.lean`](../../../bench/verify/privacy/AlienPicPrivacyCert.lean) (47 free Lean 4 theorems!)
- **Level 3: Live AlienDW Analytics:**
  - **Files:** `alienpic_analytics.aln`
  - **What It Demonstrates:** Privacy-projected shadow `DbSnap` (`private_notes` physically absent from `DwSchema`), pre-filtered owner-scoped AQL Creator Analytics, role-gated admin rollups, durable `db_cdc_actor`, and parameterized SQL export rendering (`dw.sql_render`)
- **Level 4: Alien-ML Ranking & AI:**
  - **Files:** `alienpic_ml.aln`
  - **What It Demonstrates:** Shared feature spec, consent/erasure-filtered WH -> ML training matrix export, SIMD ANN + `recsys_serve` "For You" ranking, and policy-checked Llama-3 auto-caption prompt + OpenAI SSE streaming
- **Full L1-L4 E2E Suite:**
  - **Files:** `test_privacy_wh_ml.aln`
  - **What It Demonstrates:** Exercises every Level 2-4 guarantee including `DiskDb` restart-resumable erasure, consecutive consent revokes, tampered/missing warehouse sidecar rejection, and live byte-for-byte Lean certificate freshness

## Quick Run Commands

```bash
# Level 1: All 4 platforms + cross-platform sync E2E
./build/alien --acr --strict-types --lib-dir lib --file examples/alienpic/mvc/web_app.aln --run main
./build/alien --strict-types --lib-dir lib --file examples/alienpic/mvc/touch_app.aln --run main
./build/alien --strict-types --lib-dir lib --file examples/alienpic/mvc/desktop_app.aln --run main
./build/alien --lib-dir lib --file examples/alienpic/mvc/alienos_app.aln --run main
./build/alien --lib-dir lib --lib-dir examples/alienpic --file examples/alienpic/mvc/test_universal_alienpic.aln --run main

# Levels 2-4: Verified Privacy + AlienDW AQL + Alien-ML + Lean Cert Freshness E2E
./build/alien --acr --lib-dir lib --file examples/alienpic/mvc/test_privacy_wh_ml.aln --run main

# Full MVC + Privacy test & Lean 4 proof gates
make test-mvc
make verify-mvc
```

See the **[Alien App Builder Guide](../../../docs/app-builder.md)** and **[Verified Privacy Guide](../../../docs/privacy.md)**.
