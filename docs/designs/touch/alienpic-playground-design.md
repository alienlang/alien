# AlienPic Full-Stack Wasm Playground v2 Design (`Web` + `DB` + `Warehouse` + `ML` + `Mini-LLM`)

Status: **v7.4 (Opus / Codex / Neon Reviewed Specification)**
Code Location: `examples/alienpic/playground/`
Live Target URL: **`https://alienlang.github.io/alien/playground/`** (published on `gh-pages` alongside untouched `https://alienlang.github.io/alien/alienpic/`, linked prominently from root [`README.md`](../../../README.md))

---

## 1. Goals, Measured Probes & Feasibility Boundaries

Transform the zero-server AlienPic Playground (`examples/alienpic/playground/`) into an **Alien-themed**, static-hostable full-stack IDE on GitHub Pages that runs all 5 pillars of Alien (`AlienUI/Mobile`, `AlienWeb`, `AlienDB`, `AlienDW`, and `Alien-ML`) directly in the browser with **zero backend server**.

### Measured `wasm32-web` Sizes & Latencies (`bench/playground/results.json`)

All 6 Alien-compiled modules build with `build/alien --target wasm32-web -O1 --verify-ir --warn=non-exhaustive --wasm-strip --wasm-min-pages 16 --no-macro-cache --lib-dir lib` using empirically verified Pareto flags (`compiler`/`backend`/`os` use `--wasm-compact --wasm-stack-size 512`; `warehouse`/`ml` use `--wasm-compact --wasm-stack-size 256` with fused vectorized Star-Join/StrDict and flat `f32-vec` AD; `llm` uses full-speed SIMD + `--wasm-stack-size 256`; `alien_touch_vm_dev.wasm` strips its custom `'name'` section), validated by `build_playground.aln`'s fail-closed 0-import, 0-custom-section Wasm gate and timed in Node v24.19.0 & Bun 1.3.11 ([`bench/playground/results.json`](../../../bench/playground/results.json)):

- **`alien_touch_vm_dev.wasm`:**
  - **Pure `.aln` Dependencies:** `ext/touch/core/*` (C11->wasm32, 0 imports, 0 custom sections)
  - **Raw Size:** 111.0 KiB
  - **Gzip-9 Size:** 50.5 KiB
  - **Measured (Node v24 / Bun 1.3.11):** `< 1 ms` hot-reload; `0.31 MiB` initial linear RAM
  - **Loading & Thread:** Eager, main thread (`alien_touch_web.mjs` + `playground_live_host.mjs`)
- **`alien_touch_compiler.wasm`:**
  - **Pure `.aln` Dependencies:** `touch.{fe,fe_sexpr,bc_emit,inc_compile}` (direct zero-`f64`/zero-`BigInt` reader, `--verify-ir --wasm-compact --wasm-stack-size 512`, 0 imports)
  - **Raw Size:** 214.1 KiB
  - **Gzip-9 Size:** 76.5 KiB
  - **Measured (Node v24 / Bun 1.3.11):** `10.75 ms` / `13.27 ms` full `alienpic_live.aln` AMBC compile (`1.00 MiB` init RAM)
  - **Loading & Thread:** Eager, main thread (`playground_wasm_rt.mjs`)
- **`alienpic_backend.wasm`:**
  - **Pure `.aln` Dependencies:** `web.*` + `db.{store,btree,aql,sql_render,graph,wal}` (`--verify-ir --wasm-compact --wasm-stack-size 512`, HS256-tree-shaken `web.auth`, 0 imports)
  - **Raw Size:** 498.0 KiB
  - **Gzip-9 Size:** 185.0 KiB
  - **Measured (Node v24 / Bun 1.3.11):** `1.12 ms` / `2.03 ms` AlienQL query; `0.62 ms` / `0.85 ms` SafeHtml SSR `/p/24` (`1.00 MiB` init RAM)
  - **Loading & Thread:** Eager, main thread (`playground_wasm_rt.mjs`)
- **`alien_os.wasm`:**
  - **Pure `.aln` Dependencies:** `examples/alien_os/os_wasm_live.aln` (`--verify-ir --wasm-compact --wasm-stack-size 512`, 0 imports)
  - **Raw Size:** 269.6 KiB
  - **Gzip-9 Size:** 101.6 KiB
  - **Measured (Node v24 / Bun 1.3.11):** `2.42 ms` / `2.28 ms` 10-domain `< 8 KiB` paginated snapshot (`1.00 MiB` init RAM)
  - **Loading & Thread:** Eager, main thread (`playground_os_host.mjs` + `playground_wasm_rt.mjs`)
- **`alienpic_warehouse.wasm`:**
  - **Pure `.aln` Dependencies:** `dw.{schema,column,format_core,plan,aql,aql_exec_vec,sql_render}` (fused zero-materialization Star-Join + `HashStr2` & lazy `ChunkStrDict` Mode 2, `--verify-ir --wasm-compact --wasm-stack-size 256`, 0 imports)
  - **Raw Size:** 980.9 KiB
  - **Gzip-9 Size:** 342.3 KiB
  - **Measured (Node v24 / Bun 1.3.11):** `7.56 ms` / `9.46 ms` warm 40K funnel (`178.4 ms` / `223.7 ms` cold; `--wasm-compact` trades one-time cold DEFLATE decode latency for `-226 KiB` gz9 & `-4.5 MiB` RAM), `9.59 ms` / `9.60 ms` warm 40K star join (`132.1 ms` / `165.2 ms` cold), `7.11 ms` / `10.79 ms` warm 40K CTE + `:having` + Window (`125.8 ms` / `148.9 ms` cold); `1.00 MiB` init RAM
  - **Loading & Thread:** Lazy, **`playground_wh_worker.mjs`** (`playground_wasm_rt.mjs`)
- **`alienpic_ml.wasm`:**
  - **Pure `.aln` Dependencies:** Pure flat `f32-vec` forward + exact reverse-mode AD + stateful AdamW (`ALNO1`)/SGD + raw-logit tie-aware ROC-AUC + `ml.math_pure` (zero `ml.{tensor,ops,autograd,nn,optim}` import, `--verify-ir --wasm-compact --wasm-stack-size 256`, 0 imports)
  - **Raw Size:** 261.9 KiB
  - **Gzip-9 Size:** 107.8 KiB
  - **Measured (Node v24 / Bun 1.3.11):** `2.90 ms` / `4.38 ms` 48-row DCNv2 stateful AdamW step (`1.00 MiB` init RAM); in-browser validation split `eng_auc=0.841` vs `0.622` / `vir_auc=0.685` vs `0.497`; offline post-embargo sealed test split `eng_auc=0.718` vs `0.567` / `vir_auc=0.695` vs `0.503`; cross-target Gate B verified against native `ml.autograd` + `ml.recsys_models` + `ml.optim` including 3-step stateful AdamW (`sgd=2.98e-8`, `adamw=1.79e-7`)
  - **Loading & Thread:** Lazy, **`playground_ml_worker.mjs`** (`playground_wasm_rt.mjs`)
- **`alienpic_llm.wasm`:**
  - **Pure `.aln` Dependencies:** Pure KV-cached `f32-vec` RoPE SwiGLU + `ml.{bpe,sampling}` (zero `ml.tensor`/`ml.nn` import, `--verify-ir --wasm-stack-size 256`, 0 imports)
  - **Raw Size:** 394.0 KiB
  - **Gzip-9 Size:** 144.6 KiB
  - **Measured (Node v24 / Bun 1.3.11):** `606.1 tok/s` / `511.5 tok/s` warm INT8 KV-cached Mini-GPT with RFC 8259 JSON PDA (`6.60 ms` / `7.82 ms` warm, `121.8 ms` / `153.0 ms` cold PDA init; `153 KiB` `q8_row` pack; cross-target Gate A `1.91e-6` via `llm_eval_logits` vs native `ml.nn/minigpt-forward`)
  - **Loading & Thread:** On-demand, **`playground_llm_worker.mjs`** (`playground_wasm_rt.mjs`)

*Transfer-size & real-browser validation note*: All 7 zero-import, zero-custom-section `.wasm` modules combined total **`2.67 MiB` raw / `0.98 MiB` gz9** (`1,008.4 KiB` gz9; `10.75 MiB` combined initial linear RAM; **`3.31 MiB`** eager cold-boot RAM), plus **`102.2 KiB` gz9** for the minified Web Shell (`index.html`, `playground.css`, consolidated `alien_touch_web.mjs`, minified `am_web_dev_client.mjs`, `playground_live_host.mjs`, `playground_wasm_rt.mjs`, `playground_share.mjs`, and IDE/OS modules). Eager cold boot (`os` + `vm-dev` + `compiler` + `backend` + Web Shell) is **`515.9 KiB` gz9**. Verified live in real **iOS 27.0 Mobile Safari** and Apple WebKit (`390x844` mobile, live `#pg1=` shared permalink creation, and live ML/DW/OS boot) with **0 console errors**, **0 CSP/Trusted Types violations**, **0 horizontal overflow**, and **42/42 HTTP 200**. Warehouse, ML, LLM, and optional data/model packs load strictly lazily or on demand.

### Feasibility Scope
- **Included in this build**:
  1. Dedicated GH Page at `https://alienlang.github.io/alien/playground/` on `gh-pages` (root `gh-pages/index.html` keeps redirecting to `./alienpic/` so existing bookmarks stay unbroken; root `README.md` links both).
  2. Official Alien Cosmic Dark + Crisp Light themes and SVG brand assets (including new `docs/assets/alien-ml-icon{,-dark}.svg` and `docs/assets/icons/alien-ml-icon-mono.svg`).
  3. Top-level **4-Tab Workbench** (`Web`, `DB`, `Warehouse`, `ML`) beside the persistent live **AlienPic** preview (collapsible view switch below `960 px`).
  4. Prepopulated **AlienDB** OLTP tables + batched live event capture into **AlienDW** columnar `ALNDW1` tables (`users_dim`, `account_events`, `engagement_events`) with starter pack (2,200 total rows) + downloadable full pack (50,200 total rows).
  5. **Alien-ML** tab with 2 leak-free pretrained models (`engagement_ranker` and `virality_predictor`), live editable `model.aln`, non-blocking Web Worker mini-batch training with live SVG loss/AUC chart + Cancel, time-ordered embargoed offline evaluation vs. explicit heuristic baselines, and **live online feed re-ranking** in AlienPic.
  6. **Stretch (On-Demand Mini Agentic LLM)**: Pure-Alien KV-cached RoPE SwiGLU Mini-GPT (`787,584` params, INT8 `ALNM1` downloadable pack `~820 KiB` raw) trained offline by a pure-Alien script, verified for multi-step KV-cache logit parity against `ml.nn/minigpt-forward`, running in an unloadable Web Worker with strict read-only vs. single-use user-confirmed mutating tool boundaries.
- **Explicitly deferred**:
  - General-purpose 1B+ cloud LLMs (hundreds of MB; local `.alnm`/`.alndw` file import supports user-supplied packs up to 16 MiB).
  - Multi-node TCP Raft / native `io_uring` benchmarks (Wasm has no raw TCP sockets).

---

## 2. Alien Visual Design Theme & Brand Assets

All colors, typography, and SVG icons match `docs/assets/alien-*.svg` and `docs/assets/charts/bench-*.svg`:

- **`--bg`:**
  - **Cosmic Dark (`alien-lockup-dark.svg`):** `#0b1120`
  - **Crisp Light (`alien-lockup-light.svg`, `bench-*.svg`):** `#ffffff`
- **`--surface`:**
  - **Cosmic Dark (`alien-lockup-dark.svg`):** `#111827`
  - **Crisp Light (`alien-lockup-light.svg`, `bench-*.svg`):** `#f6f8fa`
- **`--surface-2`:**
  - **Cosmic Dark (`alien-lockup-dark.svg`):** `#162033`
  - **Crisp Light (`alien-lockup-light.svg`, `bench-*.svg`):** `#ffffff`
- **`--border`:**
  - **Cosmic Dark (`alien-lockup-dark.svg`):** `#24324a`
  - **Crisp Light (`alien-lockup-light.svg`, `bench-*.svg`):** `#d0d7de`
- **`--divider`:**
  - **Cosmic Dark (`alien-lockup-dark.svg`):** `#1b263b`
  - **Crisp Light (`alien-lockup-light.svg`, `bench-*.svg`):** `#eaeef2`
- **`--text`:**
  - **Cosmic Dark (`alien-lockup-dark.svg`):** `#f0fdfa`
  - **Crisp Light (`alien-lockup-light.svg`, `bench-*.svg`):** `#1f2328`
- **`--muted`:**
  - **Cosmic Dark (`alien-lockup-dark.svg`):** `#94a3b8`
  - **Crisp Light (`alien-lockup-light.svg`, `bench-*.svg`):** `#57606a`
- **`--accent` (Alien Teal):**
  - **Cosmic Dark (`alien-lockup-dark.svg`):** `#5eead4` (grad `#5eead4 -> #14b8a6 -> #0d9488`)
  - **Crisp Light (`alien-lockup-light.svg`, `bench-*.svg`):** `#0f766e` (grad `#14b8a6 -> #0f766e`)
- **`--accent-soft`:**
  - **Cosmic Dark (`alien-lockup-dark.svg`):** `rgba(20, 184, 166, 0.16)`
  - **Crisp Light (`alien-lockup-light.svg`, `bench-*.svg`):** `rgba(15, 118, 110, 0.10)`
- **`--ok` / `--warn` / `--err`:**
  - **Cosmic Dark (`alien-lockup-dark.svg`):** `#22c55e` / `#f59e0b` / `#ef4444`
  - **Crisp Light (`alien-lockup-light.svg`, `bench-*.svg`):** `#16a34a` / `#d97706` / `#dc2626`

### Exact Brand Asset Mapping
Bundled under `./assets/brand/` (matching unsuffixed light icon filenames in `docs/assets/`):
- Lockup: `docs/assets/alien-lockup-dark.svg`, `docs/assets/alien-lockup-light.svg`
- Web tab: `docs/assets/alien-web-icon-dark.svg`, `docs/assets/alien-web-icon.svg`
- DB tab: `docs/assets/alien-db-icon-dark.svg`, `docs/assets/alien-db-icon.svg`
- Warehouse tab: `docs/assets/alien-warehouse-icon-dark.svg`, `docs/assets/alien-warehouse-icon.svg`
- Mobile preview: `docs/assets/alien-touch-icon-dark.svg`, `docs/assets/alien-touch-icon.svg`
- **New ML tab icons (deliverable)**: `docs/assets/alien-ml-icon.svg`, `docs/assets/alien-ml-icon-dark.svg`, `docs/assets/icons/alien-ml-icon-mono.svg` matching the `128x128` viewBox, stroke widths (`6.5` / `4.5` / `4.6`), and teal gradients of the existing icons.
- Typography: `ui-monospace, 'SFMono-Regular', Menlo, Consolas, monospace` for lockup/code/AlienQL/metrics; `system-ui, -apple-system, 'Segoe UI', Helvetica, Arial, sans-serif` for UI chrome.
- Responsive & Accessible Layout: split-pane above `960 px`; below `960 px`, a top view toggle switches between **Editor Workbench** and **Live AlienPic Preview** so neither pane is squeezed. All tabs implement `role="tablist"`, `aria-selected`, and `ArrowLeft`/`ArrowRight` keyboard navigation.

---

## 3. Worker Architecture, Memory Budget & Online ML Orchestration

### Dedicated Per-Subsystem ES Module Workers (Zero UI Blocking)
Every heavy Wasm engine runs in its own same-origin ES Module Web Worker (`worker-src 'self'`, never `blob:` workers) so terminating or unloading one subsystem never disrupts any other:

- **AlienUI VM + Compiler + Backend:**
  - **Thread / Worker:** Main thread (`< 10 ms` turns)
  - **Target Working Memory (measured in Group 10-12):** ~45 MiB combined
  - **Crash / Unload Behavior:** Sync guard; last-good state retained
- **AlienDW Warehouse:**
  - **Thread / Worker:** `./playground_wh_worker.mjs`
  - **Target Working Memory (measured in Group 10-12):** Target `<= 96 MiB` (256 MiB Wasm hard ceiling)
  - **Crash / Unload Behavior:** Terminate & respawn from cached `ALNDW1` packs + IDB delta
- **Alien-ML RecSys:**
  - **Thread / Worker:** `./playground_ml_worker.mjs`
  - **Target Working Memory (measured in Group 10-12):** Target `<= 64 MiB`
  - **Crash / Unload Behavior:** Terminate & respawn from cached `recsys_pretrained.alnm`
- **Alien-ML Mini-LLM:**
  - **Thread / Worker:** `./playground_llm_worker.mjs`
  - **Target Working Memory (measured in Group 10-12):** Target `<= 48 MiB`
  - **Crash / Unload Behavior:** Explicit **Unload** button + 5-min idle terminate (reclaims full linear memory)

- **Bounded Cooperative Turns & Cancellation**:
  - ML training runs **1 mini-batch step per Worker message turn** (`batch_size <= 64`, target `< 40 ms`/turn). Between turns, `playground_ml_worker.mjs` checks for `CANCEL` (aborting cleanly while preserving the previous deployed weights) and services `SCORE_BATCH` online ranking requests with strict priority over queued training steps.
  - LLM generation runs **1 token per Worker message turn**, streaming tokens to the UI and honoring **Stop** immediately between tokens.

### Cross-Wasm Online ML Feed Ranking Contract
1. **Single Source of Truth**: `backend.aln` defines `(config :ml-rank-mode "off"|"engagement"|"virality")`. Toggling the ML Rank control in the UI edits that config line in `backend.aln` and validates via `backend_check`.
2. **Backend Candidate API**: Add `GET /api/feed?candidates=1` in `backend_wasm.aln`, which returns the full filtered candidate pool (up to 100 posts, bypassing `:feed-limit`) together with `ml_rank_mode`, `feed_limit`, `now_unix` (UTC scoring timestamp), and each post's `author_pop` (from `users`), `caption_len`, `likes`, `comments`, and `created_at`.
3. **Host Scoring & Race-Free Hydration**:
   - Maintain a monotonic `feedReqGen` counter incremented on EVERY filter, sort, mode, **active explorer profile switch**, model deploy, DB write, or Reset event (including transitions back to `ml_rank_mode = "off"`).
   - Capture `const myGen = ++feedReqGen` at the start of every feed refresh, and verify `myGen === feedReqGen` before EVERY VM hydration (including ML error/timeout fallback paths!) so stale async completions can never overwrite newer feed state.
   - When `ml_rank_mode != "off"`, the host builds the 8-D feature vectors using the shared scoring timestamp `now_unix` and active explorer's `home_world`, calls `mlWorker.scoreBatch(candidates, mode, myGen)`, re-sorts with stable `(score desc, id desc)` tie-breaking, trims to `feed_limit`, attaches `ml_score` (displayed as `Score 0.87`, clearly labeled a model score rather than a calibrated probability), and hydrates `alienpic_live.aln` (adding `(pscores (vec i64))` in permille `0..1000` to `State`; one-time AMSD schema bump). On any ML error/timeout, falls back cleanly to standard AlienDB sorting if `myGen === feedReqGen`.

---

## 4. Detailed Tab Specifications

### Tab 1: `Web` (`alienpic.aln` + `backend.aln`)
- Sub-tabs for live AlienUI (`alienpic.aln`) and live AlienWeb (`backend.aln`), plus Network log, route tester, and sandboxed `SafeHtml` `/p/:id` SSR preview.
- Preserves all verified v1 features (hot-reload preserving state, HS256 JWT + CSRF, RFC 7578 binary multipart upload, rate limit, custom routes).

### Tab 2: `DB` (`AlienDB` Operational OLTP)
- Prepopulated with live app tables (`users`, `posts`, `comments`, `bookmarks`) + `AlienGraph` edges + atomic IndexedDB `ADBM`/`ADBC`/`ADBW` CRC32C WAL (`alien_playground_db_v2`).
- Interactive OLTP **AlienQL (AQL)** console (`(tables)`, `(query ...)`, `(insert ...)`, `(update ...)`, `(delete ...)`, plus export-only `(render-sql ...)` / `(render-ddl ...)` via `db.sql_render`; zero SQL execution), table/WAL metrics, **Compact WAL**, and **Reset DB** buttons.

### Tab 3: `Warehouse` (`AlienDW` Columnar OLAP, `alienpic_warehouse.wasm`)

#### Star-Schema Tables (Canonical Single-Table `ALNDW1` Stripes, Local Dictionaries Only)
1. **`users_dim`** (1 non-null, strictly unique row per `user_id`; `200` users including the 6 live AlienPic explorers `user_id 1..6`):
   - `user_id` (`DwI64`, verified unique non-null PK), `handle` (`DwStrDict`), `home_world` (`DwStrDict`), `signup_device` (`DwStrDict`: `ios`, `android`, `web`), `account_age_days` (`DwI64`), `author_pop` (`DwI64`)
2. **`account_events`** (`500` rows starter / `10,000` rows full):
   - `event_id` (`DwI64`), `user_id` (`DwI64`), `event_type` (`DwStrDict`: `account_created`, `login`, `logout`, `profile_updated`, `follow`, `photo_uploaded`), `device` (`DwStrDict`), `session_sec` (`DwI64`), `ts_sec` (`DwI64`, UTC epoch seconds)
3. **`engagement_events`** (`1,500` rows in public starter pack / `40,000` rows in public full pack, covering Train + Validation splits; **strictly 1 row per post exposure/impression** with pre-exposure point-in-time features and 24h post-exposure attribution labels):
   - `event_id` (`DwI64`), `user_id` (`DwI64`), `post_id` (`DwI64`), `creator_world` (`DwStrDict`), `user_world` (`DwStrDict`: user's `home_world` from `users_dim`), `event_type` (`DwStrDict`: primary outcome `impression`, `click`, `like`, `bookmark`, `comment`), `hour_of_day` (`DwI64`, UTC `0..23`), `post_age_hr` (`DwI64`, floor `(ts_sec - post_created_ts) / 3600`), `author_pop` (`DwI64`, point-in-time creator popularity at `ts_sec`), `caption_len` (`DwI64`), `prior_likes` (`DwI64`, likes strictly before `ts_sec`), `prior_comments` (`DwI64`, comments strictly before `ts_sec`), `engaged` (`DwI64`: `1` if user interacted within 24h attribution window, else `0`), `saved` (`DwI64`: `1` if bookmarked within 24h, else `0`), `future_viral` (`DwI64`: `1` if post gained `>= 25` new likes in `(ts_sec, ts_sec + 86400]`, else `0`), `ts_sec` (`DwI64`, UTC epoch seconds).

#### AlienQL Pipeline, Strict Plan-Level Cardinality Guard & Vectorized Fast Paths
- **Explicit 4-Stage Pipeline in `warehouse_wasm.aln` (Wave 9 AlienQL-Only, Zero SQL Execution)**:
  1. `dw.aql/dw-aql-parse-sexp` (homoiconic AlienQL `(query :from ... :join ... :where ... :group ... :select ... :order ... :limit ...)`, `(tables)`, `(explain ...)`, and export-only `(render-sql [:duckdb|:postgres|:sqlite] (query ...))` via `dw.sql_render`; raw SQL strings fail closed) followed immediately by a **Pre-Optimization AlienQL Join Policy Guard (`wh_guard/guard-aql-sexp`)** on the parsed S-expression (before `dw-aql-bind-sexp` / `dw-optimize-plan` can collapse `:where false` into `PlanEmpty`):
     - At most **one fact table** (`account_events` or `engagement_events`) and **at most one `JOIN` (`<= 1` join total)** may appear anywhere in the query (rejecting 2-way/3-way fact-to-fact joins even under `:where false`, AND repeated aliased `users_dim` self-joins, bounding intermediate joined row width to `<= 22` columns).
     - Any join must be an equi-join with the **verified unique-PK** dimension table `users_dim` on the right-hand input whose **sole `:on` equality key is `(= user_id users_dim.user_id)`** (`len(hash_keys) == 1`, rejecting extra string equality join keys; rejecting `:from users_dim :join ((inner <fact> ...))` with a hint to put the fact table on the left).
  2. `dw.aql/dw-aql-bind-sexp` against the frozen catalog snapshot -> produces the exact verified, optimized `DwPlan`.
  3. **Pre-Execution `DwPlan` Resource & Byte-Bound Guard** (checked against the exact same catalog snapshot used for binding and execution):
     - Verify `users_dim.user_id` is non-null and strictly unique whenever `users_dim` is loaded or imported locally (fail closed on duplicates or nulls!).
     - Re-verify the bound `DwPlan` has `<= 1` `PlanHashJoin` (rejecting any `PlanAsofJoin`), `len(hash_keys) == 1` on `user_id`, and every scan table has `<= 66,536` rows (`<= 65,536` base `ALNDW1` stripe + `<= 1,000` live delta rows).
     - **Pre-Execution Projection, Sort/TopN, Aggregate-State & Query-Deadline Bounds**: Cap AlienQL query text at `<= 16 KiB`, cap **every physical `PlanProject` node in the bound `DwPlan`** at **`<= 24` columns**, and cap every `GROUP BY` aggregate list at **`<= 16` expressions**. Propagate conservative per-slot string byte bounds and row counts (`PlanEmpty` -> `0` rows, `PlanHashJoin` -> `<= left_rows`, `PlanHashAgg` -> `<= input_rows` or `1` for global agg) bottom-up across every `DwPlan` node (`PlanEmpty`, `PlanScan`, `PlanFilter`, `PlanSort`, `PlanTopN`, `PlanLimit`, `PlanHashJoin`, `PlanProject` including fail-closed `ExprFunc` bounds, `PlanHashAgg`); fail closed if any string slot bound cannot be established. For every `GROUP BY` node, require `left_input_rows * (encoded_key_bytes + 64 * num_aggs) <= 16 MiB` BEFORE executing `dw-vec-eval-plan`. For every **`PlanSort` AND `PlanTopN`** node, require `sort_input_rows * sum(sort_str_slot_max_bytes) <= 16 MiB` BEFORE execution.
     - **Cross-Tab Durable `resetEpoch`, `catalogRev` & Watchdog Readiness Protocol**: `resetEpoch` is stored **durably inside the shared IndexedDB store (`alien_playground_wh_delta_v2`)**. Reset DB / Reset All increments `resetEpoch` and clears both delta queues atomically inside **one `readwrite` IndexedDB transaction** and broadcasts `{ type: "WH_RESET", resetEpoch }` over `BroadcastChannel` strictly as an advisory hint (never the correctness fence). Every pending delta row and every host catalog snapshot is stamped with its producing `resetEpoch`, and every Worker acknowledges `(workerGen, resetEpoch, catalogRev)` on hydration. Every delta flush checks `stored.resetEpoch === capturedEpoch` inside the same `readwrite` IndexedDB transaction AND filters **every individual row** so ONLY rows with `row.resetEpoch === stored.resetEpoch` are written (dropping any older pending rows rather than retrying them); similarly, hydrated Live Delta Stripes admit ONLY rows with `row.resetEpoch === catalog.resetEpoch`. On any mismatch, the flush aborts its write, discards ONLY rows with `row.resetEpoch < stored.resetEpoch` (preserving any newer-epoch events already captured after the Reset!), advances `catalog.resetEpoch` to `stored.resetEpoch` if behind, bumps `catalogRev`, and re-hydrates the worker. For query admission, the durable IndexedDB `stored.resetEpoch` read is the query's ordering point against Reset: immediately before dispatching a query (and repeated after any intervening queue wait or hydration), the host verifies **`workerAcked.workerGen === workerGen && stored.resetEpoch === workerAcked.resetEpoch && catalogRev === workerAcked.catalogRev`** (re-hydrating if behind) before admitting the query. Queries already admitted before a concurrent remote Reset may return their valid pre-Reset snapshot; any local Reset or subsequent observed epoch advance discards older-epoch responses before UI display. A **5-second per-attempt deadline** covers every dispatched query AND **every admission-gating hydration (initial hydration, same-worker re-hydration after Reset/flush, and replacement hydration; stale ACKs do not reset the 5-second attempt timer)**, paired with an exact replacement counter **`recoverySpawns`** (`0..2`) and an **end-to-end 10-second deadline on every queued query**: `recoverySpawns` starts at `0`, increments by `1` on EVERY replacement worker spawn (`workerGen + 1`), allows spawning ONLY while `recoverySpawns < 2` (at most **2 total replacement workers** per recovery episode), and resets to `0` ONLY upon receiving a hydration ACK matching the current `(workerGen, resetEpoch, catalogRev)` or upon explicit user **Retry/Reload**. On timeout, in-flight requests reject cleanly and the host terminates the worker; if `recoverySpawns < 2`, it increments `recoverySpawns`, spawns `workerGen + 1`, and hydrates; if `recoverySpawns == 2` is exhausted, the host halts automatic respawns (immediately rejecting any newly submitted queries with `"warehouse recovery failed"` and zero worker spawn until the user clicks Retry/Reload) and rejects all queued queries with `"warehouse recovery failed"`. Independently, any queued query reaching its 10-second end-to-end deadline rejects immediately with `"warehouse recovery failed"` without waiting for another attempt timeout.
  4. `dw.aql_exec_vec/dw-vec-eval-plan` executes **that exact validated `DwPlan`** with `DwExecConfig` (`max-steps = 2000000`), while `dw.sql_render/dw-render-query` optionally emits read-only parameterized DuckDB/PostgreSQL/SQLite SQL strictly for external export. Result serialization enforces BOTH a `<= 500` row cap AND an incremental **`<= 512 KiB` serialized JSON byte budget** during row construction (stopping before allocating past 512 KiB and emitting `"truncated": true` with the total row count so repeated large dictionary strings cannot exhaust Worker memory).
- **Vectorized Columnar Fast Paths**: Built-in Warehouse summary panels and ML feature extraction read `DwColChunk` arrays directly via `dw.column` (`dw-col-i64-at` / `dw-col-str-at`) without materializing boxed row lists. Group 10 explicitly benchmarks 40K-row scan/agg latency and peak memory in Wasm.
- **Preset Queries (All Guaranteed Bounded N:1 or Single-Table)**:
  1. Engagement rate & counts by `creator_world` (`GROUP BY creator_world`)
  2. Event outcome breakdown (`GROUP BY event_type`)
  3. Account lifecycle by `device` and `event_type`
  4. Bounded N:1 Star Join: Top engaged explorers (`engagement_events JOIN users_dim ON engagement_events.user_id = users_dim.user_id`)
  5. Live session events (`WHERE ts_sec >= 1796000000 ORDER BY ts_sec DESC LIMIT 20`)

#### Live OLTP -> Warehouse Dual-Table Event Capture
- Maintains **two** bounded IndexedDB delta queues (`alien_playground_wh_delta_v2`, max `1,000` rows per table, deduplicated by monotonic `event_id >= 1_000_000` across tabs; completely disabled in framed read-only mode):
  - **Account Delta Stripe** (`account_events` schema): records `login`, explorer switches, and `photo_uploaded`.
  - **Engagement Delta Stripe** (`engagement_events` schema): records live interactions (`click` on Inspect, `like`, `bookmark`, `comment`) capturing pre-action `prior_likes`, `prior_comments`, `caption_len`, UTC `hour_of_day`, `post_age_hr`, `author_pop`, and active explorer's `home_world` (`engaged = 1`, `saved = 0/1`, `future_viral = 0`).
- Delta queues flush in batches into two per-table Live Delta `ALNDW1` stripes (debounced 1.5 s or immediately before a Warehouse query), unioned with base stripes via `dw-table-from-stripes`.
- **ML Isolation**: ML model fitting strictly reads the **base `engagement_events` pack train split only** (balanced exposures + settled 24h outcomes), never the action-only live delta stripe and never the validation split. Live interactive tuning evaluates on the time-ordered validation split inside the browser pack. The **sealed held-out test split** (`ts_sec > T_val + 86400`) is stored strictly in a separate offline test artifact (`tests/web/alienpic_ml_sealed_test.alndw`) using a distinct offline-only table schema name **`sealed_engagement_test`** (different `DwSchema` hash so even manual local `.alndw` import into the browser Warehouse rejects it fail-closed!), never shipped in `dist/` or public browser packs, and scored only by the offline/CI baseline gate after freezing the checkpoint.
- **Reset Semantics**: **Reset DB** resets AlienDB OLTP tables and clears live Warehouse delta queues; **Reset All** resets DB, live deltas, editor buffers, and active ML weights to pretrained checkpoints (Cache API packs remain cached unless cleared via *Manage Packs*).

### Tab 4: `ML` (`Alien-ML` Training, Offline & Online Inference, `alienpic_ml.wasm`)

#### Strictly Leak-Free, Train/Serve-Identical Features (`D = 8`)
Every feature uses the exact same raw inputs, UTC clock, and pure transform in both base-pack training and live AlienPic serving, verified by a pinned parity fixture **`tests/web/alienpic_ml_feature_parity.json`** (added during implementation) containing paired Warehouse exposure rows (`post_age_hr`, `hour_of_day`, `prior_likes`, `prior_comments`, `author_pop`, `caption_len`, `creator_world`, `user_world`) AND the exact live `/api/feed?candidates=1` response envelope (`now_unix`, `posts[i]` carrying raw stored `caption_len` independent of display `:caption-prefix`, `created_at`, `likes`, `comments`, `author_pop`, `world`, plus a non-ASCII caption and a non-empty `:caption-prefix`) + active explorer `home_world` + frozen `world_priors` + the **exact golden expected 8-D vector**, asserting BOTH production adapters match the golden expected vector within `<= 1e-6`:
1. `same_world`: `1.0` if active explorer's `home_world` (from `users_dim`, selectable across `@nova`/`@orion`/`@lyra`/`@vega`/`@solis`/`@kael` as a client-side view filter with zero DB writes, so switching explorers also works in framed read-only mode) equals `creator_world`, else `0.0`.
2. `world_prior`: **strictly settled, past-only smoothed `engaged` rate keyed on `creator_world`**:
   - During training on time-sorted exposures, row `i` at timestamp `ts_i` counts ONLY earlier training rows `j` whose 24h attribution window settled at or before `ts_i` (`ts_j + 86400 <= ts_i`, excluding same-timestamp and immature outcomes): `(settled_engaged_pos[creator_world] + 1.0) / (settled_cnt[creator_world] + 2.0)` (with fallback `0.5` for any unknown world outside the 6 canonical worlds).
   - The final training-split settled per-`creator_world` prior map (JSON object keyed by the 6 canonical world names `{"Europa": ..., "Mars": ..., "Kepler": ..., "Pandora": ..., "Titan": ..., "Gliese": ...}`, fallback `0.5` for unknown worlds) is persisted in `ALNM1` metadata and used unchanged for **validation, sealed test, and online serving** (verified in Group 11: mutating validation labels leaves validation feature vectors unchanged).
3. `freshness`: `1.0 / (1.0 + max(0, post_age_hr) / 12.0)` where `post_age_hr = floor(max(0, scoring_ts - post_created_ts) / 3600)` using UTC `ts_sec` / `now_unix`.
4. `author_pop_norm`: `min(1.0, author_pop / 100.0)` (`author_pop` at `ts_sec` in Warehouse; current user `author_pop` from `users` online).
5. `hour_peak`: UTC `hour_of_day = floor(ts / 3600) mod 24`: `1.0` if `18..23`, `0.5` if `11..17`, else `0.2`.
6. `caption_len_norm`: `min(1.0, caption_len / 120.0)` where `caption_len` is strictly the **UTF-8 byte length of the raw stored post caption before any `:caption-prefix` display formatting**, provided directly per post by `GET /api/feed?candidates=1`.
7. `prior_likes_log`: `min(1.0, ln(1.0 + prior_likes) / 6.5)`.
8. `prior_comments_norm`: `min(1.0, prior_comments / 10.0)`.

#### 3-Way Time-Ordered Split With 24h Embargoes, Two Pretrained Models & Explicit Baselines
- **Split Discipline**: Only base exposures with fully observed 24h attribution windows (`ts_sec <= T_max - 86400`) enter the ML dataset. Sort by `ts_sec` and partition into 3 disjoint time-ordered splits separated by 24h embargoes so zero attribution windows straddle any boundary:
  - **Train (~60%)**: `ts_sec <= T_train` (shipped in public browser Warehouse pack; model gradient updates + running settled `world_prior`).
  - **Embargo 1**: `(T_train, T_train + 86400]` dropped.
  - **Validation (~15%)**: `T_train + 86400 < ts_sec <= T_val` (shipped in public browser Warehouse pack; live interactive model-editing feedback, loss/AUC curve, and hyperparameter exploration using frozen train-only `world_priors`).
  - **Embargo 2**: `(T_val, T_val + 86400]` dropped.
  - **Sealed Held-Out Test (~20%)**: `ts_sec > T_val + 86400` (stored strictly in offline-only `tests/web/alienpic_ml_sealed_test.alndw` under distinct schema name `sealed_engagement_test`, excluded from public browser packs and rejected by the browser `.alndw` importer; scored only by the frozen checkpoint baseline gate).
- **Pretrained Models & Baselines**:
  1. **`engagement_ranker`** (`DCNv2` via `ml.recsys_models`, editable to `mlp` via `ml.recsys` or `linear` via `ml.ops/t-linear`): predicts `engaged` (`0/1`), compared against heuristic baseline `score_eng_base = 0.5 * freshness + 0.5 * prior_likes_log`.
  2. **`virality_predictor`** (2-head Multi-Task MLP): Head 0 predicts `future_viral` (post gained `>= 25` new likes in `(ts_sec, ts_sec + 86400]`, strictly future outcome), Head 1 predicts `saved` (`0/1`), compared against heuristic baseline `score_vir_base = 0.5 * prior_likes_log + 0.5 * author_pop_norm`.
- **Editable `model.aln`**: architecture (`linear` | `mlp` | `dcnv2`), `cross-layers` (`1..2` for `dcnv2`), `hidden-dims` (non-empty `1..4` layers each in `1..32` for `dcnv2`/`mlp`, empty `()` for `linear`, matching `ALNM1` bounds identically), `optimizer` (`adamw` | `sgd`), `lr`, `epochs` (`1..30`), `batch-size` (`16..64`), `train-rows` (`100..1200`), and feature mask. Live SVG Loss & ROC-AUC chart uses SVG presentation attributes + CSS classes only (zero inline `style="..."`).

---

## 5. Stretch Goal: Embedded Mini Agentic LLM (`AlienAI`)

### Pure-Alien KV-Cached Inference (`examples/alienpic/playground/llm_wasm.aln`)
Dedicated `--caps none --strict-types` module (`<= 800` LOC, zero edits to `lib/ml/`):
- **Architecture**: `MiniGptCfg` Pre-Norm RMSNorm + NeoX RoPE + SwiGLU (`vocab_size = 512` byte-level BPE via `ml.bpe`, `d_model = 128`, `n_layers = 4`, `n_heads = 4`, `d_ff = 256`, `max_seq = 160`, untied `tok_emb`/`lm_head` = **787,584 parameters**).
- **KV-Cached Decode**: Dequantizes `ALNM1` `q8_row` weights once into flat `f32-vec` arrays (`~3.1 MiB` for the default 788K pack) + preallocated `f32-vec` KV cache sized dynamically from the loaded pack's `n_layers`, `max_seq`, and `d_model` (`640 KiB` at `4 x 160 x 128`), stepping 1 token per message turn inside `playground_llm_worker.mjs` with `ml.sampling` (`sample-token` + `grammar-json-init`).
- **Generation Lifecycle, Stop & Truncation Safety**:
  - Each user prompt increments a monotonic `llmGenId`.
  - Context budgets are derived dynamically from the loaded pack's `max_seq` (`64..256`): `prompt_cap = floor(max_seq * 0.6)` and `gen_cap = max_seq - prompt_cap` (for default `max_seq = 160`: `<= 96` prompt tokens and `>= 64` generation tokens, hard stop at `max_seq`). Prompts are truncated safely on UTF-8/token boundaries to `<= prompt_cap`.
  - Only an explicit terminal `{ status: "complete", genId, text }` message (where `eos_id` is emitted on or before the final permitted step: `gen_tokens <= gen_cap` and `prompt_tokens + gen_tokens <= max_seq`) matching the active `llmGenId` may be parsed for a tool call. Clicking **Stop**, exhausting either `gen_cap` OR `max_seq` without emitting `eos_id` (both classified as `{ status: "truncated" }`), erroring, or closing the drawer increments `llmGenId` and invalidates any queued Worker completion AND any pending confirmation card so stopped/truncated/incomplete turns produce **zero side effects**.
- **Two Separate Parity Gates**:
  - **Gate A (KV-cache math parity)**: Compare KV-cached `llm_wasm.aln` against `ml.nn/minigpt-forward` on the **identical dequantized weights** across successive autoregressive positions `pos = 0..15`, asserting max absolute logit difference `< 1e-4`.
  - **Gate B (INT8 quantization fidelity)**: Compare FP32 vs. `q8_row` dequantized checkpoints on pinned prompts, asserting `>= 98%` top-1 token agreement and exact tool-call parity.

### Pure-Alien Offline Trainer (`examples/alienpic/playground/train_playground_models.aln`)
- Standalone executable pure-Alien script (`#!/usr/bin/env alien-run`, zero C code, zero external deps; run offline to produce deterministic packs, never executed inside normal `build_playground.aln`).
- **Honest Framing & Pinned OOD Benchmark**:
  - Labeled clearly in the UI as an **on-device 788K-param specialized AlienPic tool-routing Mini-GPT (INT8 Wasm)** with clickable suggested-prompt chips, NOT a general cloud chatbot.
  - Natural-language replies are templated from grounded AlienDB/AlienDW/Alien-ML tool outputs.
  - Evaluated on a pinned fixture **`tests/web/alienpic_llm_ood_prompts.json`** containing **30 hand-written prompts** disjoint from training templates (**20 in-domain paraphrases** covering every tool + **10 off-topic abstention prompts**): acceptance gates `>= 17/20` (`>= 85%`) exact tool+argument match on in-domain paraphrases and `>= 9/10` (`>= 90%`) proper `unknown` abstention on off-topic inputs.

### Strict Agentic Tool Security Boundary
- **Closed Allowlist & Argument Validator**: Host validates every completed JSON tool call against a closed per-tool schema table; unknown tools or invalid arguments collapse to `unknown` with zero side effects.
- **Read-Only Tools (auto-run on terminal `"complete"` only)**:
  - `filter_world` (`world ∈ {"All","Europa","Mars","Kepler","Pandora","Titan","Gliese"}`, `sort ∈ {"newest","top-likes","oldest"}`)
  - `query_db_preset` (`preset ∈ {"summary","top_posts","recent_comments"}`; never arbitrary user queries)
  - `query_warehouse_preset` (`preset ∈ {"funnel","events","devices","top_users"}`; never arbitrary user queries)
  - `inspect_ml` (active model metrics and online rank status)
  - `unknown` (safe abstention + suggested prompts)
- **State-Mutating Tools (ALWAYS require explicit user click on a single-use Confirm button bound to `{action, normalizedArgs, actingExplorer, dbTx, llmGenId, nonce}`, disabled in framed mode, invalidated synchronously on click / Stop / Reset / DB write / explorer switch / tab switch; NEVER auto-executed)**:
  - `like_post` (`post_id`: existing positive int)
  - `set_ml_rank` (`mode ∈ {"off","engagement","virality"}`)
  - `draft_caption` (`world`: prefills Upload composer text; user still submits)
- **Prompt-Injection Isolation**: Post captions, comments, and query outputs are rendered strictly via `textContent` and are **never re-injected into the LLM prompt** as instructions.

---

## 6. Binary Pack Formats, Content-Hashed Caching & GitHub Pages Deployment

### 6.1 Canonical Single-Table `ALNDW1` Packs
Each table is a standard `ALNDW1` DEFLATE stripe (`lib/dw/format.aln`, local dictionaries, CRC32C-verified, `<= 65,536` rows per stripe):
- Starter bundle (auto-loaded with Warehouse tab, 2,200 total rows): `users_dim_200-<sha12>.alndw` (`200` rows), `account_events_500-<sha12>.alndw` (`500` rows), `engagement_events_1500-<sha12>.alndw` (`1,500` rows).
- Full bundle (on-demand download, 50,200 total rows): `account_events_10k-<sha12>.alndw` (`10,000` rows), `engagement_events_40k-<sha12>.alndw` (`40,000` rows) alongside `users_dim_200`.
- **Local `.alndw` Import Contract**: Disabled in framed read-only mode. Enforce `file.size <= 16 MiB` while streaming/reading; probe the 3 known Playground schemas (`users_dim`, `account_events`, `engagement_events`) via `dw-stripe-open` under `TrustUntrusted` matching `dwstripehandle-schema-hash` (rejecting unknown schemas including offline `sealed_engagement_test` cleanly); verify `row_count <= 65,536` and **`sum(dwcolmeta-uncomp-len) <= 16 MiB`** across all columns (exact verified identity in `lib/dw/format.aln` `parse-pages-loop` / `parse-col-meta`: `dwcolmeta-uncomp-len == dwcolmeta-dict-len + sum(page.null_len + page.uncomp_len)`, counting dictionary, bitmap, and data bytes exactly once!) **before** calling `dw-stripe-decode`; when importing `users_dim`, verify non-null strictly unique `user_id` PKs before swapping atomically so invalid files never corrupt active tables.

### 6.2 `ALNM1` Binary Weight Pack Wire Specification (Little-Endian)
- **Header (44 bytes)**:
  - `[0..7]` `magic` = `"ALNM1\0\0\0"`
  - `[8..11]` `version:u32` = `1`
  - `[12..15]` `kind:u32` (`1 = recsys_bundle`, `2 = minigpt_q8`)
  - `[16..19]` `flags:u32` = `0`
  - `[20..23]` `meta_len:u32` (`<= 262,144` B)
  - `[24..27]` `dir_len:u32` (`<= 65,536` B)
  - `[28..31]` `ntensors:u32` (`<= 256`)
  - `[32..39]` `payload_len:u64` (`<= 16,777,216` B)
  - `[40..43]` `header_crc32c:u32` (Castagnoli CRC32C over bytes `0..39`)
- **Strict EOF**: File length MUST equal `44 + meta_len + dir_len + payload_len + 4`.
- **Metadata JSON (`meta_len` B)**: Validated before allocation:
  - `kind = 1` (`recsys_bundle`): `eng_cfg` (`arch ∈ {"dcnv2","mlp","linear"}`, `structure = "parallel"` pinned for `dcnv2`, `in_dim = 8`, `cross_layers ∈ 1..2` for `dcnv2`, `hidden_dims` non-empty `1..4` layers each in `1..32` for `dcnv2` and `mlp`, `hidden_dims = []` for `linear`, `out_dim = 1`), `vir_cfg` (`arch = "mlp"`, `in_dim = 8`, `hidden_dims` non-empty `1..4` layers each in `1..32`, `out_dim = 2`), finite 6-key `world_priors` object keyed by canonical world name (fallback `0.5`), `t_train_end`, `t_val_end`, `baseline_metrics`.
  - `kind = 2` (`minigpt_q8`): strict positive integer ranges `vocab_size in 257..2048` (`0..255` raw bytes + ordered merges + special tokens including EOS), `d_model in 2..256`, `n_layers in 1..6`, `n_heads in 1..d_model` (checked `> 0` before division) with `d_model % n_heads == 0` and **even head dimension** `(d_model / n_heads) % 2 == 0` (matching `ml.nn/validate-minigpt-cfg`), `d_ff in 1..1024`, `max_seq in 64..256`, finite positive `rope_base > 0.0` and `eps > 0.0`, and **one canonical `ml.bpe` tokenizer representation** (`bpe_merges` ordered `[left_id, right_id]` pairs + `special_tokens` list + `eos_id`) validated BEFORE constructing `ml.bpe` (eliminating every `(error ...)` trap path in `lib/ml/bpe.aln`):
    - `256 + len(bpe_merges) + len(special_tokens) == vocab_size` with `len(special_tokens) >= 1`.
    - For merge step `m = 0..len(bpe_merges)-1` (defining `new_id = 256 + m`): both `left_id` and `right_id` MUST be in `0..new_id - 1` (already defined), every `[left_id, right_id]` pair and every resulting merged byte string MUST be strictly unique (no duplicate merge pairs or colliding merged strings), and `byte_len[left_id] + byte_len[right_id] <= 64` checked BEFORE string concatenation.
    - Each special token string MUST be **`2..64` B** (rejecting 1-byte specials that collide with raw bytes `0..255`), strictly unique across `special_tokens` (and disjoint from merged strings), with total expanded BPE byte table (`256 + sum(merged_lens) + sum(special_lens)`) `<= 65,536` B checked BEFORE constructing `ml.bpe`.
    - `eos_id` validation runs in strict order: (a) `0 <= eos_id < vocab_size`, (b) `eos_id >= 256 + len(bpe_merges)` (must be a special token), (c) `eos_id` equals the exact EOS ID resolved by `bpe-make-byte-tokenizer-with-specials` (`"<|endoftext|>"` if present in `special_tokens`, otherwise `256 + len(bpe_merges)`). Both the JSON grammar PDA and Worker decode loop use that single verified `eos_id`.
- **Tensor Directory (`dir_len` B, exactly `ntensors` sequential records)**:
  - `name_len:u16` (`1..128`), `name` (unique UTF-8; duplicates rejected), `dtype:u8` (`0 = f32_le`, `1 = q8_row`), `rank:u8` (`1..4`), `dims[rank]:u32`, `data_off:u64`, `data_len:u64`, `scale_off:u64`, `scale_len:u64`.
  - All offsets are **0-based relative to Payload start**.
  - **Dtype Rules**:
    - `f32_le` (`dtype = 0`): `data_len == numel * 4`, MUST have `scale_off == 0` and `scale_len == 0`, all values finite (`!NaN && !Inf`).
    - `q8_row` (`dtype = 1`): allowed ONLY on rank-2 matrices (`rank == 2`, `[rows, cols]`), `data_len == rows * cols`, `scale_len == rows * 4` (`f32_le` per-row scale where `w[r,c] = i8[r,c] * scale[r]`), every scale finite with `0.0 < scale[r] <= 1e35` so every decoded FP32 weight `i8[r,c] * scale[r]` is strictly finite (`!NaN && !Inf`).
  - **Exact Required Tensor Manifests & Dtypes (Matching Library `[out_dim, in_dim]` Linear Layout, Zero Transposition)**:
    - `kind = 1` (`recsys_bundle`, all tensors `f32_le`; loading strips only the `eng.` / `vir.` namespace prefix to feed `ml.recsys_models` / `ml.recsys` / `ml.ops/t-linear` directly):
      - `eng.*` by `eng_cfg.arch`:
        - `"dcnv2"` (`structure = "parallel"`, `head_in = in_dim + last(hidden_dims)`): `eng.cross.{l}.w` `[8, 8]`, `eng.cross.{l}.b` `[8]` (`l = 0..cross_layers-1`), `eng.deep.{k}.w` `[d_out, d_in]`, `eng.deep.{k}.b` `[d_out]` (`k = 0..len(hidden_dims)-1`), `eng.head.w` `[1, head_in]`, `eng.head.b` `[1]`.
        - `"mlp"`: `eng.mlp.{k}.w` `[d_out, d_in]`, `eng.mlp.{k}.b` `[d_out]` (`k = 0..len(hidden_dims)-1`), `eng.head.w` `[1, last_h]`, `eng.head.b` `[1]`.
        - `"linear"`: `eng.head.w` `[1, 8]`, `eng.head.b` `[1]`.
      - `vir.*` (`arch = "mlp"`, `out_dim = 2`): `vir.mlp.{k}.w` `[d_out, d_in]`, `vir.mlp.{k}.b` `[d_out]` (`k = 0..len(hidden_dims)-1`), `vir.head.w` `[2, last_h]`, `vir.head.b` `[2]`.
    - `kind = 2` (`minigpt_q8`, matching `ml.nn/init-minigpt` exact keys so Gate A parity needs zero key remapping):
      - `tok_emb` `[V, D]` (`q8_row`), `ln_f.w` `[D]` (`f32_le`), `lm_head.w` `[V, D]` (`q8_row`).
      - For each layer `i in 0..n_layers-1`: `blocks.{i}.norm1.w` `[D]` (`f32_le`), `blocks.{i}.attn.wq` `[D, D]` (`q8_row`), `blocks.{i}.attn.wk` `[D, D]` (`q8_row`), `blocks.{i}.attn.wv` `[D, D]` (`q8_row`), `blocks.{i}.attn.wo` `[D, D]` (`q8_row`), `blocks.{i}.norm2.w` `[D]` (`f32_le`), `blocks.{i}.mlp.w_gate` `[D_ff, D]` (`q8_row`), `blocks.{i}.mlp.w_up` `[D_ff, D]` (`q8_row`), `blocks.{i}.mlp.w_down` `[D, D_ff]` (`q8_row`).
  - **Pre-Allocation Bounds**: Check `dims[k] > 0`, overflow-safe `numel <= 4,194,304`, non-overlapping payload ranges strictly within `[0, payload_len)`, and aggregate decoded FP32 footprint `<= 8 MiB`.
- **Payload (`payload_len` B)** + **Trailer (4 B)**: `body_crc32c:u32` covering metadata + directory + payload.
- Hard streaming byte ceiling (`<= 16 MiB`) enforced while reading from network, Cache API, or local files.

### 6.3 Content-Hashed Packs, Same-Origin Integrity & Failure UX
- `packs/manifest.json` carries a `build_id` and is fetched with `{ cache: "no-store" }`. Every pack filename is content-hashed (`<id>-<sha12>.{alndw,alnm}`), and `build_playground.aln` stamps `?v=<build_id>` on Wasm/ES-module URLs to avoid deploy skew under GitHub Pages `max-age=600`.
- **Shared-Origin Threat Model**: `alienlang.github.io` shares origin storage across org Pages repos. Manifest SHA-256 verifies integrity against corruption/truncation, not independent authenticity; every pack is **re-verified against SHA-256 on every Cache API hit** and decoded as `TrustUntrusted`.
- **Cache Namespace & Failure UX**: Uses `caches.open("alien-playground-packs-v2")` (disjoint from `alienpic-rel-*`), evicts superseded hashes, supports streaming progress + **Cancel** (`AbortController`) + **Retry**, degrades gracefully to in-memory on `QuotaExceededError` or Safari Private Mode, and exposes a **Packs** popover with cached sizes, hashes, and **Unload / Clear Cache**.

### 6.4 Profile B CSP, Framed Read-Only Lockout & GitHub Pages Layout
- **Profile B `<meta>` CSP**:
  ```
  default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; worker-src 'self';
  connect-src 'self'; img-src 'self' data: blob:; style-src 'self';
  frame-src 'self'; base-uri 'none'; form-action 'none'
  ```
- **Zero inline styles/scripts/HTML sinks**: All charts use SVG presentation attributes + CSS classes; zero `innerHTML`/`outerHTML`/`insertAdjacentHTML`.
- **Clickjacking Defense (Full Framed Read-Only Lockout)**:
  - Before booting storage or registering handlers, evaluate `const FRAMED_READ_ONLY = (() => { try { return window.top !== window.self; } catch { return true; } })();`.
  - When `FRAMED_READ_ONLY === true`: force pure **in-memory** storage (zero IndexedDB / Cache API writes on cold boot, seed, or compaction), disable automatic Warehouse login/exposure capture, disable local file imports and model deployment, display a read-only banner with a standalone-tab link, and reject ALL mutations (POST API writes, AlienQL DML, Upload, Reset DB/All, mutating AI confirmations) inside `playground_engine.mjs` dispatch before any Wasm write runs.
- **GitHub Pages (`origin/gh-pages`)**: Keep `index.html` redirecting to `./alienpic/` and `alienpic/` untouched; publish the Playground at `playground/` (linked from root [`README.md`](../../../README.md) and `examples/alienpic/README.md`).

---

## 7. Verification Plan

1. **Automated Pure-Alien + Node v24 E2E Suite (`tests/web/alienpic_playground_e2e_test.aln`)**:
   - **Groups 1-9**: Existing Web/DB/Hot-Reload/Auth/Upload/SSR/WAL/Adversarial regressions remain 100% PASS.
   - **Group 10 (Warehouse `ALNDW1` + SQL + Join Guard + 40K Perf Gate)**: Decode `users_dim_200`, `account_events_*`, `engagement_events_*` (2,200-row starter & 50,200-row full bundle) under `TrustUntrusted`, verify bounded N:1 star join, `GROUP BY`, vectorized 40K scan latency & peak memory, dual live delta stripe union, **fail-closed rejection of 2-way AND 3-way fact-to-fact joins (including under `WHERE FALSE` via the pre-optimization AST policy guard!), repeated aliased `users_dim` joins (`> 1` join), AND extra string equality join hash keys (`len(hash_keys) > 1`)**, **null and duplicate `users_dim.user_id` rejection**, **`PlanProject` `<= 24` column guard** (24 visible cols PASS, 25 visible cols FAIL, and 24 visible + 1 hidden `ORDER BY` col FAIL), **`PlanSort` AND `PlanTopN` string sort-work guard & `DwExpr` bound analyzer** (covering an over-budget string sort with `LIMIT 1`, a projected string literal alias sorted over 10K rows, `MIN`/`MAX` on both column and expression arguments like `MIN('x')`, SQL `WHERE FALSE` (`PlanEmpty`) string projection AND global aggregate 1-row result, direct plan-level unit tests for `ExprCase` branch bounds and fail-closed unknown bounds, and a 5 s Warehouse Worker timeout/respawn verifying unchanged-snapshot restoration, interleaved Reset/delta-flush via `catalogRev`/`workerGen`, AND cross-tab/watchdog `resetEpoch` + `workerGen` regressions with `WH_RESET` withheld: (1) tab B pauses a flush, tab A commits Reset, tab B observes Reset and captures a new-epoch event before the paused old flush resumes (asserting zero cleared rows in IndexedDB or query result AND the new-epoch event survives), (2) tab B has a stale hydrated worker with **no pending flush**, tab A commits Reset, and tab B queries directly (pre-query reconciliation re-hydrates and returns zero cleared rows), (3) replacement worker holds its hydration ACK with `resetEpoch`/`catalogRev` unchanged (verifying `workerAcked.workerGen === workerGen` blocks dispatch until replacement ACKs), (4) a remote Reset commits during an intervening queue/hydration wait (verifying the durable `stored.resetEpoch` read is repeated rather than reused), (5a) a mixed-epoch pending batch spanning Reset where `capturedEpoch === stored.resetEpoch` (verifying flush writes ONLY `row.resetEpoch === stored.resetEpoch` and drops older pending rows), (5b) an **isolated hydration test feeding mixed-epoch rows directly to live-stripe hydration without passing through flush** (verifying hydration retains ONLY `row.resetEpoch === catalog.resetEpoch`), (6a) **recovery-cap exhaustion, halted rejection & Retry/Reload reset test** (successive non-ACKing replacement Workers with a later-enqueued query whose 10 s deadline has not expired: asserts exact 2 total replacement spawns, final worker terminated, zero further auto-respawns, queued query rejected with `"warehouse recovery failed"`, a new query submitted while halted rejects immediately with zero clock advance & zero spawn, and invoking Retry/Reload with ACKs withheld spawns a fresh full 2 replacement workers before halting again), (6b) **queued-query deadline test** (queued query hits its 10 s end-to-end deadline while `recoverySpawns < 2`: asserts immediate `"warehouse recovery failed"` rejection without waiting for another 5 s attempt timeout), (6c) **ACK retry-budget reset test** (episode 1 exhausts replacement #1 and receives a matching `(workerGen, resetEpoch, catalogRev)` hydration ACK on replacement #2 resetting `recoverySpawns = 0`; episode 2 consumes the full fresh 2-spawn budget: replacement #1 times out, replacement #2 spawns and hydrates cleanly), (6d) **mismatched-ACK non-reset & non-timer-restart test** (in each single-field variant mismatching `workerGen`, `resetEpoch`, or `catalogRev`, enqueue a fresh eligible query after replacement #2 spawns, inject the mismatched ACK partway through replacement #2's 5-second window while that query is eligible, and assert zero dispatch AND that at the **original** 5-second deadline replacement #2 is terminated, the still-eligible query rejects with `"warehouse recovery failed"`, `recoverySpawns == 2` is unchanged, and zero 3rd spawn occurs), and (6e) **non-replacement hydration timeout test** (withhold ACK on initial hydration and on same-worker post-Reset re-hydration, verifying the 5-second attempt watchdog triggers recovery before queued queries hit their 10-second deadline)!), **pre-execution `GROUP BY` encoded-key + aggregate-state byte-bound rejections** (three isolated cases asserting exact diagnostics before `dw-ref-eval-plan`: (a) keys-only 500-row case with 33,538 B repeated dict string + 19-digit `event_id` + 0 aggregates exceeding 16 MiB on keys alone, (b) combined-budget 500-row case with 33,450 B string + i64 key + 1 `COUNT(*)` where keys alone are 16,749,000 B `<= 16 MiB` but combined 16,781,000 B `> 16 MiB`, and (c) wide-query rejection with `> 16` `COUNT(*)` aggregates!), **incremental `<= 512 KiB` JSON serialization cap** (repeated large dictionary string across 500 rows stops cleanly with `"truncated": true` without OOM), **aggregate `sum(dwcolmeta-uncomp-len) <= 16 MiB` boundary tests** (multi-column sum `> 16 MiB` rejected before decode even when each column is `< 16 MiB`; plus a two-sided dictionary-heavy boundary pair where both encoded files are `< 16 MiB` AND **both pass `dw-stripe-open` cleanly under `TrustUntrusted`**: exact `16 MiB` total PASSES decode proving `dict_len` is not double-counted, and `16 MiB + 1` FAILS specifically with the Playground aggregate-limit diagnostic before `dw-stripe-decode` is called), **rejection of offline `sealed_engagement_test` by the browser importer**, and corrupt `.alndw` rejection.
   - **Group 11 (ML Leak-Free Training, Offline & Online Inference)**: Decode `recsys_pretrained.alnm` (`ALNM1` `kind = 1` CRC32C, strict EOF, overlap, `f32_le` finite & `scale_off/len == 0` checks, exact `[out_dim, in_dim]` tensor manifest loaded directly into `ml.recsys_models`/`recsys`/`ops/t-linear` with zero transpose, plus rejection of empty `hidden_dims` on `dcnv2`/`mlp`), verify **immature-outcome invariance** (`ts_j > ts_i - 86400`) and **validation-label invariance** (mutating validation labels leaves validation feature vectors unchanged), verify **pinned offline-vs-online 8-D feature parity** (`tests/web/alienpic_ml_feature_parity.json` driving a **real `GET /api/feed?candidates=1` call on `alienpic_backend.wasm`** seeded with a non-ASCII caption + non-empty `:caption-prefix`, plus the Warehouse extractor, both asserted `<= 1e-6` against golden expected 8-D vectors), verify 3-way time-ordered split (sealed `tests/web/alienpic_ml_sealed_test.alndw` absent from `dist/` and beating explicit heuristic baselines), edit `model.aln`, run mini-batch Wasm training confirming loss decrease + Cancel safety, and verify online candidate scoring re-ranks live AlienPic feed with `Score` badges and `feedReqGen` invalidation (including explorer switches and fallback paths).
   - **Group 12 (Mini-LLM Parity, `kind = 2` Negative Validation, Pack Integrity & Prompt-Injection Defense)**: Gate A KV-cache vs. `ml.nn/minigpt-forward` `< 1e-4` parity across `pos = 0..15` on identical dequantized weights; Gate B INT8 top-1 (`>= 98%`) & tool parity; **single-field negative mutations on a valid `kind = 2` `ALNM1` pack (rebuilding affected lengths and both CRCs and asserting the exact targeted error message)** covering odd head dim, `n_layers <= 0`, `n_heads <= 0`, `max_seq < 64`, `max_seq > 256`, **`eos_id = -1`** (verifying range check runs first), `eos_id >= vocab_size`, **in-vocab non-special `eos_id`**, **mismatched `eos_id` vs. BPE resolved EOS**, `q8_row` scale `> 1e35` / `<= 0`, vocab/merge count mismatch, undefined merge operand, **duplicate merge pair**, **colliding merged byte string**, **empty `""` special token**, **1-byte special token**, **65-byte special token**, **duplicate special token**, **special token matching a merged token expansion**, per-token `> 64 B` merge overflow, and aggregate BPE table `> 65,536 B` overflow (using a dedicated larger-vocab metadata fixture); pinned 30-prompt fixture `tests/web/alienpic_llm_ood_prompts.json` (`>= 17/20` in-domain paraphrases, `>= 9/10` off-topic abstentions); prompt-injection test proving untrusted captions/comments never trigger mutating tools; **Stop, `gen_cap`-only truncation (short prompt), joint `gen_cap`/`max_seq` truncation (full prompt), final-permitted-step EOS (`complete`), and independent `max_seq` unit guard** checks (including queued Worker completions); single-use full-argument confirmation invalidation (**including explorer-switch invalidation regression**); `manifest.json` SHA-256 verification.
   - **Group 13 (Alien Theme, Framed Read-Only Lockout & GH Pages Bundle)**: Verify dark/light Alien CSS tokens, official SVG icons + new `alien-ml-icon*.svg`, Profile B CSP (`worker-src 'self'`), **framed cold boot + reads produce zero IndexedDB/Cache writes** and reject all mutations at dispatch, zero inline styles/HTML sinks, and `README.md` GH Pages link.
2. **Real Browser Verification**: Run headless browser check for CSP, Workers, and framed lockout when Chromium/Playwright is installed (or report `[SKIP]` cleanly per repo dependency rules).
3. **Repo Gates & Live Deploy**: Phase 0 (`build/alien-test --only 0`), `alien-fmt --check`, `sync-doc-links.aln --check`, cross-model adversarial code review before landing on `origin/main`, and live `gh-pages` deployment to `https://alienlang.github.io/alien/playground/`.
