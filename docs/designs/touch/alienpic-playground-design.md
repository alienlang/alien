# AlienPic Full-Stack Wasm Playground v2 Design (`Web` + `DB` + `Warehouse` + `ML` + `Mini-LLM`)

- Status: **v7.4 (reviewed specification)**; code: `examples/alienpic/playground/`.
- Live target: **`https://alienlang.github.io/alien/playground/`** (on `gh-pages` beside untouched `https://alienlang.github.io/alien/alienpic/`, linked from root [`README.md`](../../../README.md)).

## 1. Goals, Measured Probes & Feasibility Boundaries

Turn the zero-server AlienPic Playground (`examples/alienpic/playground/`) into an **Alien-themed**, static-hostable full-stack IDE on GitHub Pages running all 5 Alien pillars (`AlienUI/Mobile`, `AlienWeb`, `AlienDB`, `AlienDW`, `Alien-ML`) in the browser with **zero backend server**.

**Measured `wasm32-web` sizes & latencies ([`bench/playground/results.json`](../../../bench/playground/results.json), Node v24.19.0 & Bun 1.3.11):**

- Build: `build/alien --target wasm32-web -O1 --verify-ir --warn=non-exhaustive --wasm-strip --wasm-min-pages 16 --no-macro-cache --lib-dir lib` plus `compiler`/`backend`/`os` `--wasm-compact --wasm-stack-size 512`, `warehouse`/`ml` `--wasm-compact --wasm-stack-size 256`, `llm` SIMD + `--wasm-stack-size 256`; `alien_touch_vm_dev.wasm` strips its custom `'name'` section; `build_playground.aln` enforces a fail-closed 0-import, 0-custom-section gate.
- Modules (sources; raw / gz9; headline latency; loading):
  - `alien_touch_vm_dev.wasm`: `ext/touch/core/*` (C11->wasm32); 111.0 / 50.5 KiB; `< 1 ms` hot-reload, `0.31 MiB` RAM; eager main thread (`alien_touch_web.mjs` + `playground_live_host.mjs`).
  - `alien_touch_compiler.wasm`: `touch.{fe,fe_sexpr,bc_emit,inc_compile}` (zero-`f64`/zero-`BigInt` reader); 214.1 / 76.5 KiB; `10.75 ms` full `alienpic_live.aln` AMBC compile; eager (`playground_wasm_rt.mjs`).
  - `alienpic_backend.wasm`: `web.*` + `db.{store,btree,aql,sql_render,graph,wal}` (HS256-tree-shaken `web.auth`); 498.0 / 185.0 KiB; `1.12 ms` AlienQL query; eager. `alien_os.wasm`: `examples/alien_os/os_wasm_live.aln`; 269.6 / 101.6 KiB; `2.42 ms` `< 8 KiB` snapshot; eager (`playground_os_host.mjs`).
  - `alienpic_warehouse.wasm`: `dw.{schema,column,format_core,plan,aql,aql_exec_vec,sql_render}` (fused zero-materialization Star-Join + `HashStr2` & lazy `ChunkStrDict` Mode 2); 980.9 / 342.3 KiB; `7.56 ms` warm 40K funnel (`--wasm-compact` trades cold decode for `-226 KiB` gz9 & `-4.5 MiB` RAM); lazy **`playground_wh_worker.mjs`**.
  - `alienpic_ml.wasm`: flat `f32-vec` forward + reverse-mode AD + AdamW (`ALNO1`)/SGD + tie-aware ROC-AUC + `ml.math_pure` (zero `ml.{tensor,ops,autograd,nn,optim}` import); 261.9 / 107.8 KiB; `2.90 ms` 48-row DCNv2 AdamW step; sealed test `eng_auc=0.718` vs `0.567`, `vir_auc=0.695` vs `0.503` baseline; lazy **`playground_ml_worker.mjs`**.
  - `alienpic_llm.wasm`: KV-cached `f32-vec` RoPE SwiGLU + `ml.{bpe,sampling}` (zero `ml.tensor`/`ml.nn` import); 394.0 / 144.6 KiB; `606.1 tok/s` warm INT8 with RFC 8259 JSON PDA (`153 KiB` `q8_row` pack); on-demand **`playground_llm_worker.mjs`**.
- **Totals**: 7 modules **`2.67 MiB` raw / `0.98 MiB` gz9** (`10.75 MiB` combined initial RAM, **`3.31 MiB`** eager) + **`102.2 KiB` gz9** Web Shell (`index.html`, `playground.css`, `alien_touch_web.mjs`, `am_web_dev_client.mjs`, `playground_live_host.mjs`, `playground_wasm_rt.mjs`, `playground_share.mjs`, IDE/OS modules); eager cold boot **`515.9 KiB` gz9**.
- Verified in **iOS 27.0 Mobile Safari** and Apple WebKit (`390x844`, live `#pg1=` permalink): **0 console errors**, **0 CSP/Trusted Types violations**, **0 horizontal overflow**, **42/42 HTTP 200**.

**Feasibility scope:**

- **Included**: GH Page `https://alienlang.github.io/alien/playground/` (root `gh-pages/index.html` keeps redirecting to `./alienpic/`); Alien themes and icons (Section 2); **4-Tab Workbench** (`Web`, `DB`, `Warehouse`, `ML`) beside the live **AlienPic** preview; AlienDB + live capture into AlienDW `ALNDW1` (starter 2,200 rows, full 50,200); Alien-ML with 2 leak-free pretrained models and **live online feed re-ranking** (Section 4).
  - **Stretch**: on-demand Mini-GPT (`787,584` params, INT8 `ALNM1` pack `~820 KiB` raw) with read-only vs single-use user-confirmed mutating tools (Section 5).
- **Deferred**: 1B+ cloud LLMs (local `.alnm`/`.alndw` import accepts user packs up to 16 MiB); multi-node TCP Raft / native `io_uring` benchmarks (no raw TCP in Wasm).

## 2. Alien Visual Design Theme & Brand Assets

Colors, typography, and icons match `docs/assets/alien-*.svg` and `docs/assets/charts/bench-*.svg`. Tokens (Cosmic Dark `alien-lockup-dark.svg` / Crisp Light `alien-lockup-light.svg`, `bench-*.svg`):

- `--bg` `#0b1120` / `#ffffff`; `--surface` `#111827` / `#f6f8fa`; `--surface-2` `#162033` / `#ffffff`; `--border` `#24324a` / `#d0d7de`; `--divider` `#1b263b` / `#eaeef2`; `--text` `#f0fdfa` / `#1f2328`; `--muted` `#94a3b8` / `#57606a`.
- `--accent` (Alien Teal) `#5eead4` (grad `#5eead4 -> #14b8a6 -> #0d9488`) / `#0f766e` (grad `#14b8a6 -> #0f766e`); `--accent-soft` `rgba(20, 184, 166, 0.16)` / `rgba(15, 118, 110, 0.10)`; `--ok` / `--warn` / `--err` `#22c55e` / `#f59e0b` / `#ef4444` and `#16a34a` / `#d97706` / `#dc2626`.
- **Brand assets** under `./assets/brand/` (unsuffixed light names as in `docs/assets/`): lockup `docs/assets/alien-lockup-dark.svg`, `docs/assets/alien-lockup-light.svg`; Web `docs/assets/alien-web-icon-dark.svg`, `docs/assets/alien-web-icon.svg`; DB `docs/assets/alien-db-icon-dark.svg`, `docs/assets/alien-db-icon.svg`; Warehouse `docs/assets/alien-warehouse-icon-dark.svg`, `docs/assets/alien-warehouse-icon.svg`.
  - Preview `docs/assets/alien-touch-icon-dark.svg`, `docs/assets/alien-touch-icon.svg`.
  - **New ML icons (deliverable)**: `docs/assets/alien-ml-icon.svg`, `docs/assets/alien-ml-icon-dark.svg`, `docs/assets/icons/alien-ml-icon-mono.svg` (`128x128` viewBox, strokes `6.5` / `4.5` / `4.6`, existing teal gradients).
- Typography: `ui-monospace, 'SFMono-Regular', Menlo, Consolas, monospace` (lockup/code/AlienQL/metrics); `system-ui, -apple-system, 'Segoe UI', Helvetica, Arial, sans-serif` (chrome). Split-pane above `960 px`, view toggle (**Editor Workbench** / **Live AlienPic Preview**) below; tabs use `role="tablist"`, `aria-selected`, `ArrowLeft`/`ArrowRight`.

## 3. Worker Architecture, Memory Budget & Online ML Orchestration

- **Per-subsystem ES Module Workers**: each heavy engine runs in its own same-origin module Worker (`worker-src 'self'`, never `blob:`), so unloading one never disrupts others (thread; working memory measured in Groups 10-12; crash/unload):
  - AlienUI VM + Compiler + Backend: main thread (`< 10 ms` turns); ~45 MiB combined; sync guard, last-good state retained.
  - AlienDW: `./playground_wh_worker.mjs`; target `<= 96 MiB` (256 MiB Wasm hard ceiling); terminate & respawn from cached `ALNDW1` packs + IDB delta. Alien-ML RecSys: `./playground_ml_worker.mjs`; `<= 64 MiB`; respawn from cached `recsys_pretrained.alnm`.
  - Mini-LLM: `./playground_llm_worker.mjs`; `<= 48 MiB`; explicit **Unload** + 5-min idle terminate (reclaims linear memory).
- **Bounded turns & cancellation**: ML training runs **1 mini-batch per Worker message turn** (`batch_size <= 64`, target `< 40 ms`/turn); between turns `playground_ml_worker.mjs` checks `CANCEL` (keeping previous deployed weights) and serves `SCORE_BATCH` with strict priority over queued steps. LLM generation runs **1 token per turn**, streaming and honoring **Stop** between tokens.
- **Cross-Wasm online ranking contract**:
  1. Source of truth: `backend.aln` `(config :ml-rank-mode "off"|"engagement"|"virality")`; the UI ML Rank control edits that line and validates via `backend_check`.
  2. `GET /api/feed?candidates=1` in `backend_wasm.aln` returns the filtered candidate pool (up to 100 posts, bypassing `:feed-limit`) with `ml_rank_mode`, `feed_limit`, `now_unix` (UTC scoring time), and per-post `author_pop` (from `users`), `caption_len`, `likes`, `comments`, `created_at`.
  3. Monotonic `feedReqGen` increments on EVERY filter, sort, mode, **explorer switch**, model deploy, DB write, or Reset (incl. back to `ml_rank_mode = "off"`); each refresh captures `const myGen = ++feedReqGen` and checks `myGen === feedReqGen` before EVERY VM hydration (incl. ML error/timeout fallbacks).
  4. With `ml_rank_mode != "off"`, the host builds 8-D features from `now_unix` and the explorer's `home_world`, calls `mlWorker.scoreBatch(candidates, mode, myGen)`, re-sorts stably by `(score desc, id desc)`, trims to `feed_limit`, attaches `ml_score` (shown as `Score 0.87`, a model score, not a calibrated probability).
     - Then hydrates `alienpic_live.aln` (adds `(pscores (vec i64))` permille `0..1000` to `State`; one-time AMSD schema bump). ML error/timeout falls back to AlienDB sorting if `myGen === feedReqGen`.

## 4. Detailed Tab Specifications

- **Tab 1: `Web` (`alienpic.aln` + `backend.aln`)**: live AlienUI and AlienWeb sub-tabs, Network log, route tester, sandboxed `SafeHtml` `/p/:id` SSR preview; keeps all v1 features (state-preserving hot reload, HS256 JWT + CSRF, RFC 7578 binary multipart upload, rate limit, custom routes).
- **Tab 2: `DB` (`AlienDB` Operational OLTP)**: app tables (`users`, `posts`, `comments`, `bookmarks`) + `AlienGraph` edges + atomic IndexedDB `ADBM`/`ADBC`/`ADBW` CRC32C WAL (`alien_playground_db_v2`); **AlienQL (AQL)** console (`(tables)`, `(query ...)`, `(insert ...)`, `(update ...)`, `(delete ...)`, export-only `(render-sql ...)` / `(render-ddl ...)` via `db.sql_render`; zero SQL execution), table/WAL metrics, **Compact WAL**, **Reset DB**.
- **Tab 3: `Warehouse` (`AlienDW` Columnar OLAP, `alienpic_warehouse.wasm`)**, star-schema single-table `ALNDW1` stripes with local dictionaries only:
  1. **`users_dim`** (exactly 1 non-null row per `user_id`; `200` users incl. the 6 live explorers `user_id 1..6`): `user_id` (`DwI64`, verified unique non-null PK), `handle` (`DwStrDict`), `home_world` (`DwStrDict`), `signup_device` (`DwStrDict`: `ios`, `android`, `web`), `account_age_days` (`DwI64`), `author_pop` (`DwI64`).
  2. **`account_events`** (`500` starter / `10,000` full): `event_id` (`DwI64`), `user_id` (`DwI64`), `event_type` (`DwStrDict`: `account_created`, `login`, `logout`, `profile_updated`, `follow`, `photo_uploaded`), `device` (`DwStrDict`), `session_sec` (`DwI64`), `ts_sec` (`DwI64`, UTC epoch seconds).
  3. **`engagement_events`** (`1,500` starter / `40,000` full, Train + Validation; **1 row per exposure** with pre-exposure point-in-time features and 24h attribution labels): `event_id`, `user_id`, `post_id` (`DwI64`), `creator_world`, `user_world` (`DwStrDict`; `home_world` from `users_dim`), `event_type` (`DwStrDict`: `impression`, `click`, `like`, `bookmark`, `comment`), `hour_of_day` (`DwI64`, UTC `0..23`).
     - `post_age_hr` (`DwI64`, floor `(ts_sec - post_created_ts) / 3600`), `author_pop` (point-in-time at `ts_sec`), `caption_len`, `prior_likes` / `prior_comments` (strictly before `ts_sec`), `engaged` (`1` if interacted within 24h, else `0`), `saved` (`1` if bookmarked within 24h), `future_viral` (`1` if `>= 25` new likes in `(ts_sec, ts_sec + 86400]`), `ts_sec` (all `DwI64`).

**AlienQL pipeline (Wave 9 AlienQL-only, zero SQL execution) in `warehouse_wasm.aln`:**

1. `dw.aql/dw-aql-parse-sexp` (`(query :from ... :join ... :where ... :group ... :select ... :order ... :limit ...)`, `(tables)`, `(explain ...)`, export-only `(render-sql [:duckdb|:postgres|:sqlite] (query ...))` via `dw.sql_render`; raw SQL fails closed), then the **pre-optimization join policy guard `wh_guard/guard-aql-sexp`** on the S-expression (before `dw-aql-bind-sexp` / `dw-optimize-plan` can fold `:where false` into `PlanEmpty`):
   - At most **one fact table** (`account_events` or `engagement_events`) and **`<= 1` join total** (rejects 2-way/3-way fact-to-fact joins even under `:where false` and repeated aliased `users_dim` self-joins; joined width `<= 22` columns).
   - A join must be an equi-join with **verified unique-PK** `users_dim` on the right whose **sole `:on` key is `(= user_id users_dim.user_id)`** (`len(hash_keys) == 1`; `:from users_dim :join ((inner <fact> ...))` is rejected with a hint to put the fact table left).
2. `dw.aql/dw-aql-bind-sexp` against the frozen catalog snapshot -> exact optimized `DwPlan`.
3. **Pre-execution `DwPlan` resource guard** (same snapshot as binding and execution):
   - `users_dim.user_id` non-null and strictly unique whenever loaded or imported (fail closed); `<= 1` `PlanHashJoin` (no `PlanAsofJoin`), `len(hash_keys) == 1` on `user_id`; every scan table `<= 66,536` rows (`<= 65,536` base stripe + `<= 1,000` live delta).
   - Query text `<= 16 KiB`; **every operator that sets an output width (scan, project, join, window, aggregate, and the empty result of a filter that no row can pass) `<= 24` columns**; every `GROUP BY` aggregate list **`<= 16` expressions**, so at most 8 group columns beside 16 aggregates.
   - Per-slot string byte bounds and row counts propagate bottom-up (`PlanEmpty` -> `0` rows, `PlanHashJoin` -> `<= left_rows`, `PlanHashAgg` -> `<= input_rows` or `1` for global agg) over `PlanEmpty`, `PlanScan`, `PlanFilter`, `PlanSort`, `PlanTopN`, `PlanLimit`, `PlanHashJoin`, `PlanProject` (fail-closed `ExprFunc` bounds), `PlanHashAgg`; fail closed if any string bound is unknown.
   - Before `dw-vec-eval-plan`: every `GROUP BY` needs `left_input_rows * (encoded_key_bytes + 64 * num_aggs) <= 16 MiB`; every **`PlanSort` AND `PlanTopN`** needs `sort_input_rows * sum(sort_str_slot_max_bytes) <= 16 MiB`.
4. `dw.aql_exec_vec/dw-vec-eval-plan` runs **that exact `DwPlan`** with `DwExecConfig` (`max-steps = 2000000`); `dw.sql_render/dw-render-query` optionally emits read-only parameterized DuckDB/PostgreSQL/SQLite SQL for export only. Results cap at `<= 500` rows AND an incremental **`<= 512 KiB` JSON budget** (stops before allocating past it, emits `"truncated": true` with the total count).

**Cross-tab durable `resetEpoch`, `catalogRev` & watchdog readiness:**

- `resetEpoch` lives **durably in IndexedDB `alien_playground_wh_delta_v2`**. Reset DB / Reset All increments it and clears both delta queues in **one `readwrite` transaction**, then broadcasts `{ type: "WH_RESET", resetEpoch }` on `BroadcastChannel` as an advisory hint only (never the fence).
- Pending delta rows and host catalog snapshots carry their `resetEpoch`; Workers ACK `(workerGen, resetEpoch, catalogRev)` on hydration. A flush checks `stored.resetEpoch === capturedEpoch` inside the same transaction AND writes ONLY rows with `row.resetEpoch === stored.resetEpoch` (older rows dropped, not retried); live-stripe hydration admits ONLY `row.resetEpoch === catalog.resetEpoch`.
- On mismatch the flush aborts, discards ONLY `row.resetEpoch < stored.resetEpoch` (newer-epoch events captured after Reset survive), advances `catalog.resetEpoch` to `stored.resetEpoch` if behind, bumps `catalogRev`, and re-hydrates.
- Query admission orders on the durable `stored.resetEpoch` read: right before dispatch (and again after any queue wait or hydration) the host requires **`workerAcked.workerGen === workerGen && stored.resetEpoch === workerAcked.resetEpoch && catalogRev === workerAcked.catalogRev`** (re-hydrating if behind). Queries admitted before a concurrent remote Reset may return their valid pre-Reset snapshot; a local Reset or later observed epoch advance discards older-epoch responses before display.
- A **5-second per-attempt deadline** covers every dispatched query AND **every admission-gating hydration (initial, same-worker re-hydration after Reset/flush, replacement; stale ACKs do not reset the timer)**; every queued query also has an **end-to-end 10-second deadline**.
- Replacement counter **`recoverySpawns`** (`0..2`): starts `0`, +1 per replacement spawn (`workerGen + 1`), spawns only while `recoverySpawns < 2` (**2 replacements max** per episode), resets to `0` ONLY on a hydration ACK matching the current `(workerGen, resetEpoch, catalogRev)` or explicit **Retry/Reload**.
  - On timeout, in-flight requests reject and the worker is terminated; below the cap the host spawns and hydrates `workerGen + 1`; when exhausted it halts respawns, rejects queued and newly submitted queries immediately with `"warehouse recovery failed"` (zero spawn until Retry/Reload). A queued query hitting its 10-second deadline rejects immediately with `"warehouse recovery failed"`.

**Fast paths, presets, live capture & isolation:**

- Summary panels and ML feature extraction read `DwColChunk` arrays via `dw.column` (`dw-col-i64-at` / `dw-col-str-at`) without boxed rows; Group 10 benchmarks 40K-row scan/agg latency and peak memory.
- Presets (all bounded N:1 or single-table): (1) engagement rate by `creator_world` (`GROUP BY creator_world`); (2) outcome breakdown (`GROUP BY event_type`); (3) account lifecycle by `device` and `event_type`; (4) N:1 star join top explorers (`engagement_events JOIN users_dim ON engagement_events.user_id = users_dim.user_id`); (5) live session (`WHERE ts_sec >= 1796000000 ORDER BY ts_sec DESC LIMIT 20`).
- **Dual-table live capture**: two bounded IndexedDB delta queues (`alien_playground_wh_delta_v2`, max `1,000` rows per table, deduplicated by monotonic `event_id >= 1_000_000` across tabs, disabled in framed read-only mode): **Account Delta Stripe** (`account_events` schema: `login`, explorer switches, `photo_uploaded`).
  - **Engagement Delta Stripe** (`engagement_events` schema: `click` on Inspect, `like`, `bookmark`, `comment`, with pre-action `prior_likes`, `prior_comments`, `caption_len`, UTC `hour_of_day`, `post_age_hr`, `author_pop`, explorer `home_world`; `engaged = 1`, `saved = 0/1`, `future_viral = 0`).
  - Queues flush in batches into per-table Live Delta `ALNDW1` stripes (debounced 1.5 s or right before a query), unioned with base stripes via `dw-table-from-stripes`.
- **ML isolation**: fitting reads ONLY the **base `engagement_events` train split** (never the action-only live delta, never validation).
  - Interactive tuning evaluates on the in-browser validation split. The **sealed test split** (`ts_sec > T_val + 86400`) lives only offline in `tests/web/alienpic_data/alienpic_ml_sealed_test.alndw` under distinct schema **`sealed_engagement_test`** (different `DwSchema` hash, so a manual browser `.alndw` import fails closed), never in `dist/` or public packs, scored only by the offline/CI gate after freezing the checkpoint.
- **Reset**: **Reset DB** resets AlienDB tables and clears live Warehouse deltas; **Reset All** also resets editor buffers and ML weights to pretrained (Cache API packs stay unless cleared via *Manage Packs*).

**Tab 4: `ML` (`Alien-ML` Training, Offline & Online Inference, `alienpic_ml.wasm`), leak-free train/serve-identical features (`D = 8`):**

- Same raw inputs, UTC clock, and transforms in training and serving, pinned by **`tests/web/alienpic_data/alienpic_ml_feature_parity.json`**: paired Warehouse rows (`post_age_hr`, `hour_of_day`, `prior_likes`, `prior_comments`, `author_pop`, `caption_len`, `creator_world`, `user_world`) AND the exact `/api/feed?candidates=1` envelope.
  - Envelope: `now_unix`, `posts[i]` with raw stored `caption_len` independent of `:caption-prefix`, `created_at`, `likes`, `comments`, `author_pop`, `world`, a non-ASCII caption and non-empty `:caption-prefix`; plus explorer `home_world`, frozen `world_priors`, and the golden 8-D vector; both adapters must match within `<= 1e-6`.
1. `same_world`: `1.0` if the explorer's `home_world` (from `users_dim`; explorers `@nova`/`@orion`/`@lyra`/`@vega`/`@solis`/`@kael` are a client-side filter with zero DB writes, so switching works in framed read-only mode) equals `creator_world`, else `0.0`.
2. `world_prior`: **settled, past-only smoothed `engaged` rate per `creator_world`**: training row `i` at `ts_i` counts ONLY earlier rows `j` with `ts_j + 86400 <= ts_i`: `(settled_engaged_pos[creator_world] + 1.0) / (settled_cnt[creator_world] + 2.0)` (fallback `0.5` for unknown worlds).
   - The final train-split map (keys `{"Europa": ..., "Mars": ..., "Kepler": ..., "Pandora": ..., "Titan": ..., "Gliese": ...}`, fallback `0.5`) is stored in `ALNM1` metadata and used unchanged for **validation, sealed test, and serving** (Group 11: mutating validation labels leaves validation features unchanged).
3. `freshness`: `1.0 / (1.0 + max(0, post_age_hr) / 12.0)`, `post_age_hr = floor(max(0, scoring_ts - post_created_ts) / 3600)` (UTC `ts_sec` / `now_unix`).
4. `author_pop_norm`: `min(1.0, author_pop / 100.0)` (`author_pop` at `ts_sec` offline; current `users` value online).
5. `hour_peak`: UTC `hour_of_day = floor(ts / 3600) mod 24`: `1.0` if `18..23`, `0.5` if `11..17`, else `0.2`.
6. `caption_len_norm`: `min(1.0, caption_len / 120.0)`, `caption_len` = **UTF-8 byte length of the raw stored caption before `:caption-prefix` formatting**, from `GET /api/feed?candidates=1`.
7. `prior_likes_log`: `min(1.0, ln(1.0 + prior_likes) / 6.5)`. 8. `prior_comments_norm`: `min(1.0, prior_comments / 10.0)`.

**3-way time-ordered split, pretrained models & baselines:**

- Only exposures with fully observed 24h windows (`ts_sec <= T_max - 86400`) enter; sorted by `ts_sec` into disjoint splits with 24h embargoes (no window straddles a boundary): **Train (~60%)** `ts_sec <= T_train` (public pack; gradients + running `world_prior`).
  - **Embargo 1** `(T_train, T_train + 86400]` dropped; **Validation (~15%)** `T_train + 86400 < ts_sec <= T_val` (public pack; interactive feedback with frozen train-only `world_priors`); **Embargo 2** `(T_val, T_val + 86400]` dropped; **Sealed Test (~20%)** `ts_sec > T_val + 86400` (offline only, see above).
- **`engagement_ranker`** (`DCNv2` via `ml.recsys_models`, editable to `mlp` via `ml.recsys` or `linear` via `ml.ops/t-linear`) predicts `engaged` (`0/1`) vs baseline `score_eng_base = 0.5 * freshness + 0.5 * prior_likes_log`; **`virality_predictor`** (2-head MTL MLP) predicts `future_viral` and `saved` (`0/1`) vs `score_vir_base = 0.5 * prior_likes_log + 0.5 * author_pop_norm`.
- **Editable `model.aln`**: architecture (`linear` | `mlp` | `dcnv2`), `cross-layers` (`1..2` for `dcnv2`), `hidden-dims` (`1..4` layers each `1..32` for `dcnv2`/`mlp`, empty `()` for `linear`, same as `ALNM1` bounds), `optimizer` (`adamw` | `sgd`), `lr`, `epochs` (`1..30`), `batch-size` (`16..64`), `train-rows` (`100..1200`), feature mask; SVG Loss & ROC-AUC chart uses presentation attributes + CSS classes only (zero inline `style="..."`).

## 5. Stretch Goal: Embedded Mini Agentic LLM (`AlienAI`)

- **Pure-Alien KV-cached inference (`examples/alienpic/playground/llm_wasm.aln`)**: `--caps none --strict-types`, `<= 800` LOC, zero edits to `lib/ml/`.
  - `MiniGptCfg` Pre-Norm RMSNorm + NeoX RoPE + SwiGLU (`vocab_size = 512` byte-level BPE via `ml.bpe`, `d_model = 128`, `n_layers = 4`, `n_heads = 4`, `d_ff = 256`, `max_seq = 160`, untied `tok_emb`/`lm_head` = **787,584 parameters**).
  - Dequantizes `q8_row` once into flat `f32-vec` (`~3.1 MiB`) + preallocated KV cache sized from the pack's `n_layers`, `max_seq`, `d_model` (`640 KiB` at `4 x 160 x 128`); 1 token per turn in `playground_llm_worker.mjs` with `ml.sampling` (`sample-token` + `grammar-json-init`).
  - Each prompt increments monotonic `llmGenId`; budgets from `max_seq` (`64..256`): `prompt_cap = floor(max_seq * 0.6)`, `gen_cap = max_seq - prompt_cap` (default `160`: `<= 96` prompt, `>= 64` generation, hard stop at `max_seq`); prompts truncated on UTF-8/token boundaries to `<= prompt_cap`.
  - Only a terminal `{ status: "complete", genId, text }` (with `eos_id` emitted on or before the last permitted step: `gen_tokens <= gen_cap` and `prompt_tokens + gen_tokens <= max_seq`) matching the active `llmGenId` may be parsed for a tool call. **Stop**, exhausting `gen_cap` OR `max_seq` without `eos_id` (`{ status: "truncated" }`), errors, or closing the drawer increment `llmGenId`, invalidating queued completions and pending confirmations (**zero side effects**).
  - **Gate A (KV-cache math)**: `llm_wasm.aln` vs `ml.nn/minigpt-forward` on **identical dequantized weights** over `pos = 0..15` (`llm_eval_logits`), max abs logit diff `< 1e-4`. **Gate B (INT8 fidelity)**: FP32 vs `q8_row` on pinned prompts, `>= 98%` top-1 agreement and exact tool-call parity.
- **Pure-Alien offline trainer (`examples/alienpic/playground/train_playground_models.aln`)**: standalone `#!/usr/bin/env alien-run` script (zero C, zero external deps), run offline for deterministic packs, never inside `build_playground.aln`.
  - UI framing: **on-device 788K-param AlienPic tool-routing Mini-GPT (INT8 Wasm)** with suggested-prompt chips, NOT a cloud chatbot; replies are templated from grounded tool outputs.
  - **`tests/web/alienpic_data/alienpic_llm_ood_prompts.json`**: **30 hand-written prompts** disjoint from training templates (**20 in-domain paraphrases** covering every tool + **10 off-topic**); gates `>= 17/20` (`>= 85%`) exact tool+argument match and `>= 9/10` (`>= 90%`) `unknown` abstention.
- **Agentic tool security boundary**: every completed JSON tool call is checked against a closed per-tool schema; unknown tools or invalid args collapse to `unknown` (zero side effects).
  - **Read-only (auto-run on terminal `"complete"` only)**: `filter_world` (`world in {"All","Europa","Mars","Kepler","Pandora","Titan","Gliese"}`, `sort in {"newest","top-likes","oldest"}`), `query_db_preset` (`preset in {"summary","top_posts","recent_comments"}`), `query_warehouse_preset` (`preset in {"funnel","events","devices","top_users"}`) (never arbitrary queries), `inspect_ml`, `unknown`.
  - **Mutating (NEVER auto-executed)**: `like_post` (`post_id`: existing positive int), `set_ml_rank` (`mode in {"off","engagement","virality"}`), `draft_caption` (`world`: prefills Upload text; user still submits). Each needs an explicit click on a single-use Confirm bound to `{action, normalizedArgs, actingExplorer, dbTx, llmGenId, nonce}`, disabled in framed mode, invalidated synchronously on click / Stop / Reset / DB write / explorer switch / tab switch.
  - **Prompt-injection isolation**: captions, comments, and query outputs render via `textContent` only and are **never re-injected into the LLM prompt**.

## 6. Binary Pack Formats, Content-Hashed Caching & GitHub Pages Deployment

### 6.1 Canonical Single-Table `ALNDW1` Packs

- Each table is a standard `ALNDW1` DEFLATE stripe (`lib/dw/format.aln`, local dictionaries, CRC32C-verified, `<= 65,536` rows per stripe). Starter (auto-loaded, 2,200 rows): `users_dim_200-<sha12>.alndw` (`200`), `account_events_500-<sha12>.alndw` (`500`), `engagement_events_1500-<sha12>.alndw` (`1,500`). Full (on demand, 50,200 rows): `account_events_10k-<sha12>.alndw` (`10,000`), `engagement_events_40k-<sha12>.alndw` (`40,000`) + `users_dim_200`.
- **Local `.alndw` import** (disabled in framed read-only mode): `file.size <= 16 MiB` while reading; probe the 3 schemas (`users_dim`, `account_events`, `engagement_events`) via `dw-stripe-open` under `TrustUntrusted` matching `dwstripehandle-schema-hash` (unknown schemas incl. `sealed_engagement_test` rejected); `row_count <= 65,536` and **`sum(dwcolmeta-uncomp-len) <= 16 MiB`** across columns **before** `dw-stripe-decode`.
  - Exact identity from `lib/dw/format.aln` `parse-pages-loop` / `parse-col-meta`: `dwcolmeta-uncomp-len == dwcolmeta-dict-len + sum(page.null_len + page.uncomp_len)` (dictionary, bitmap, data bytes counted once). Importing `users_dim` verifies non-null unique `user_id` before an atomic swap.

### 6.2 `ALNM1` Binary Weight Pack Wire Specification (Little-Endian)

- **Header (44 bytes)**: `[0..7]` `magic` = `"ALNM1\0\0\0"`; `[8..11]` `version:u32` = `1`; `[12..15]` `kind:u32` (`1 = recsys_bundle`, `2 = minigpt_q8`); `[16..19]` `flags:u32` = `0`; `[20..23]` `meta_len:u32` (`<= 262,144` B); `[24..27]` `dir_len:u32` (`<= 65,536` B); `[28..31]` `ntensors:u32` (`<= 256`); `[32..39]` `payload_len:u64` (`<= 16,777,216` B); `[40..43]` `header_crc32c:u32` (Castagnoli CRC32C over bytes `0..39`).
- **Strict EOF**: file length MUST equal `44 + meta_len + dir_len + payload_len + 4`.
- **Metadata JSON (`meta_len` B)**, validated before allocation:
  - `kind = 1` (`recsys_bundle`): `eng_cfg` (`arch in {"dcnv2","mlp","linear"}`, `structure = "parallel"` pinned for `dcnv2`, `in_dim = 8`, `cross_layers in 1..2` for `dcnv2`, `hidden_dims` non-empty `1..4` layers each in `1..32` for `dcnv2` and `mlp`, `hidden_dims = []` for `linear`, `out_dim = 1`), `vir_cfg` (`arch = "mlp"`, `in_dim = 8`, `hidden_dims` non-empty `1..4` layers each in `1..32`, `out_dim = 2`).
    - Finite 6-key `world_priors` keyed by canonical world (fallback `0.5`), `t_train_end`, `t_val_end`, `baseline_metrics`.
  - `kind = 2` (`minigpt_q8`): `vocab_size in 257..2048` (`0..255` raw bytes + ordered merges + specials incl. EOS), `d_model in 2..256`, `n_layers in 1..6`, `n_heads in 1..d_model` (checked `> 0` before division) with `d_model % n_heads == 0` and **even head dimension** `(d_model / n_heads) % 2 == 0` (as `ml.nn/validate-minigpt-cfg`), `d_ff in 1..1024`, `max_seq in 64..256`, finite `rope_base > 0.0`, `eps > 0.0`.
  - `kind = 2` tokenizer: **one canonical `ml.bpe` representation** (`bpe_merges` ordered `[left_id, right_id]` + `special_tokens` + `eos_id`) validated BEFORE constructing `ml.bpe` (no `(error ...)` trap path in `lib/ml/bpe.aln`):
    - `256 + len(bpe_merges) + len(special_tokens) == vocab_size`, `len(special_tokens) >= 1`.
    - Merge step `m = 0..len(bpe_merges)-1` (`new_id = 256 + m`): `left_id`, `right_id` in `0..new_id - 1`; merge pairs and merged byte strings strictly unique; `byte_len[left_id] + byte_len[right_id] <= 64` checked BEFORE concatenation.
    - Special tokens **`2..64` B** (no 1-byte specials colliding with raw bytes `0..255`), unique and disjoint from merged strings; total BPE byte table `256 + sum(merged_lens) + sum(special_lens)` `<= 65,536` B, checked BEFORE constructing `ml.bpe`.
    - `eos_id` in strict order: (a) `0 <= eos_id < vocab_size`; (b) `eos_id >= 256 + len(bpe_merges)` (a special); (c) equals the EOS resolved by `bpe-make-byte-tokenizer-with-specials` (`"<|endoftext|>"` if present, else `256 + len(bpe_merges)`). The JSON grammar PDA and Worker decode loop use that single verified `eos_id`.
- **Tensor directory (`dir_len` B, exactly `ntensors` sequential records)**: `name_len:u16` (`1..128`), `name` (unique UTF-8; duplicates rejected), `dtype:u8` (`0 = f32_le`, `1 = q8_row`), `rank:u8` (`1..4`), `dims[rank]:u32`, `data_off:u64`, `data_len:u64`, `scale_off:u64`, `scale_len:u64`; offsets are **0-based relative to Payload start**.
  - `f32_le` (`dtype = 0`): `data_len == numel * 4`, `scale_off == 0` and `scale_len == 0`, all values finite (`!NaN && !Inf`).
  - `q8_row` (`dtype = 1`): rank-2 only (`rank == 2`, `[rows, cols]`), `data_len == rows * cols`, `scale_len == rows * 4` (`f32_le` per-row scale, `w[r,c] = i8[r,c] * scale[r]`), every scale finite with `0.0 < scale[r] <= 1e35` so every decoded weight `i8[r,c] * scale[r]` is finite.
- **Required tensor manifests (library `[out_dim, in_dim]` linear layout, zero transposition)**:
  - `kind = 1` (all `f32_le`; loading strips only the `eng.` / `vir.` prefix to feed `ml.recsys_models` / `ml.recsys` / `ml.ops/t-linear`), `eng.*` by `eng_cfg.arch`: `"dcnv2"` (`structure = "parallel"`, `head_in = in_dim + last(hidden_dims)`): `eng.cross.{l}.w` `[8, 8]`, `eng.cross.{l}.b` `[8]` (`l = 0..cross_layers-1`), `eng.deep.{k}.w` `[d_out, d_in]`, `eng.deep.{k}.b` `[d_out]` (`k = 0..len(hidden_dims)-1`), `eng.head.w` `[1, head_in]`, `eng.head.b` `[1]`.
    - `"mlp"`: `eng.mlp.{k}.w` `[d_out, d_in]`, `eng.mlp.{k}.b` `[d_out]`, `eng.head.w` `[1, last_h]`, `eng.head.b` `[1]`; `"linear"`: `eng.head.w` `[1, 8]`, `eng.head.b` `[1]`; `vir.*` (`arch = "mlp"`, `out_dim = 2`): `vir.mlp.{k}.w` `[d_out, d_in]`, `vir.mlp.{k}.b` `[d_out]`, `vir.head.w` `[2, last_h]`, `vir.head.b` `[2]`.
  - `kind = 2` (exact `ml.nn/init-minigpt` keys, so Gate A needs zero remapping): `tok_emb` `[V, D]` (`q8_row`), `ln_f.w` `[D]` (`f32_le`), `lm_head.w` `[V, D]` (`q8_row`); per layer `i in 0..n_layers-1`: `blocks.{i}.norm1.w` `[D]` and `blocks.{i}.norm2.w` `[D]` (`f32_le`).
    - `q8_row`: `blocks.{i}.attn.wq`, `blocks.{i}.attn.wk`, `blocks.{i}.attn.wv`, `blocks.{i}.attn.wo` `[D, D]`; `blocks.{i}.mlp.w_gate`, `blocks.{i}.mlp.w_up` `[D_ff, D]`; `blocks.{i}.mlp.w_down` `[D, D_ff]`.
- **Pre-allocation bounds**: `dims[k] > 0`, overflow-safe `numel <= 4,194,304`, non-overlapping ranges strictly inside `[0, payload_len)`, aggregate decoded FP32 `<= 8 MiB`.
- **Payload (`payload_len` B)** + **Trailer (4 B)** `body_crc32c:u32` over metadata + directory + payload; hard streaming ceiling `<= 16 MiB` from network, Cache API, or local files.

### 6.3 Content-Hashed Packs, Same-Origin Integrity & Failure UX

- `packs/manifest.json` carries `build_id`, fetched with `{ cache: "no-store" }`; pack names are content-hashed (`<id>-<sha12>.{alndw,alnm}`); `build_playground.aln` stamps `?v=<build_id>` on Wasm/ES-module URLs (no deploy skew under Pages `max-age=600`).
- **Shared-origin threat model**: `alienlang.github.io` shares origin storage across org Pages repos; manifest SHA-256 gives integrity against corruption/truncation, not authenticity; every pack is **re-verified on every Cache API hit** and decoded as `TrustUntrusted`.
- `caches.open("alien-playground-packs-v2")` (disjoint from `alienpic-rel-*`) evicts superseded hashes, streams progress with **Cancel** (`AbortController`) + **Retry**, falls back to in-memory on `QuotaExceededError` or Safari Private Mode, and offers a **Packs** popover (sizes, hashes, **Unload / Clear Cache**).

### 6.4 Profile B CSP, Framed Read-Only Lockout & GitHub Pages Layout

- **Profile B `<meta>` CSP**:

  ```
  default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; worker-src 'self';
  connect-src 'self'; img-src 'self' data: blob:; style-src 'self';
  frame-src 'self'; base-uri 'none'; form-action 'none'
  ```

- Zero inline styles/scripts/HTML sinks: SVG presentation attributes + CSS classes; zero `innerHTML`/`outerHTML`/`insertAdjacentHTML`.
- **Framed read-only lockout**: before storage boot or handler registration, `const FRAMED_READ_ONLY = (() => { try { return window.top !== window.self; } catch { return true; } })();`. When `FRAMED_READ_ONLY === true`: pure **in-memory** storage (zero IndexedDB / Cache API writes on boot, seed, or compaction), no Warehouse login/exposure capture, no file imports or model deploys, read-only banner with a standalone-tab link.
  - ALL mutations (POST writes, AlienQL DML, Upload, Reset DB/All, mutating AI confirmations) rejected in `playground_engine.mjs` dispatch before any Wasm write.
- **GitHub Pages (`origin/gh-pages`)**: `index.html` keeps redirecting to `./alienpic/`, `alienpic/` untouched; Playground at `playground/` (linked from root [`README.md`](../../../README.md) and `examples/alienpic/README.md`).

## 7. Verification Plan

1. **Pure-Alien + Node v24 E2E suite (`tests/web/alienpic_playground_e2e_test.aln`)**: **Groups 1-9** (Web/DB/Hot-Reload/Auth/Upload/SSR/WAL/Adversarial) stay 100% PASS.
   - **Group 10 (Warehouse `ALNDW1` + SQL + Join Guard + 40K Perf Gate)**: decode `users_dim_200`, `account_events_*`, `engagement_events_*` (2,200 / 50,200 rows) under `TrustUntrusted`; N:1 star join, `GROUP BY`, 40K scan latency & peak memory, dual delta union.
     - Guards: reject 2-way AND 3-way fact-to-fact joins (incl. `WHERE FALSE` via the pre-optimization guard), repeated aliased `users_dim` joins (`> 1` join), extra string join keys (`len(hash_keys) > 1`); reject null/duplicate `users_dim.user_id`; **`PlanProject` `<= 24`** (24 visible PASS, 25 FAIL, 24 visible + 1 hidden `ORDER BY` FAIL).
     - **`PlanSort` AND `PlanTopN` sort-work guard & `DwExpr` bound analyzer**: over-budget string sort with `LIMIT 1`; projected string literal alias sorted over 10K rows; `MIN`/`MAX` on column and expression args (`MIN('x')`); `WHERE FALSE` (`PlanEmpty`) string projection and global-aggregate 1-row result; plan-level unit tests for `ExprCase` branch bounds and fail-closed unknown bounds.
     - 5 s Worker timeout/respawn restoring the unchanged snapshot; interleaved Reset/flush via `catalogRev`/`workerGen`; cross-tab/watchdog `resetEpoch` + `workerGen` regressions with `WH_RESET` withheld:
       - (1) tab B pauses a flush, tab A Resets, tab B captures a new-epoch event before the old flush resumes (zero cleared rows in IndexedDB or results; new event survives); (2) stale hydrated worker, **no pending flush**, remote Reset, direct query (pre-query reconciliation re-hydrates, zero cleared rows); (3) replacement holds its ACK with `resetEpoch`/`catalogRev` unchanged (`workerAcked.workerGen === workerGen` blocks dispatch).
       - (4) remote Reset during a queue/hydration wait (the durable `stored.resetEpoch` read is repeated, not reused); (5a) mixed-epoch batch spanning Reset with `capturedEpoch === stored.resetEpoch` (writes ONLY `row.resetEpoch === stored.resetEpoch`); (5b) **isolated hydration of mixed-epoch rows without flush** (retains ONLY `row.resetEpoch === catalog.resetEpoch`).
       - (6a) **recovery-cap exhaustion & Retry/Reload**: non-ACKing replacements with a later query whose 10 s deadline is unexpired: exactly 2 replacement spawns, final worker terminated, zero further respawns, queued query rejected `"warehouse recovery failed"`, a new query while halted rejects immediately (zero clock advance, zero spawn), Retry/Reload with ACKs withheld spawns a fresh 2 before halting again.
       - (6b) **queued-query deadline**: 10 s deadline while `recoverySpawns < 2` rejects immediately; (6c) **ACK budget reset**: a matching `(workerGen, resetEpoch, catalogRev)` ACK on replacement #2 resets `recoverySpawns = 0`, and episode 2 gets a full fresh 2-spawn budget.
       - (6d) **mismatched ACK** (each single-field variant of `workerGen`, `resetEpoch`, `catalogRev`, injected mid-window with a fresh eligible query): zero dispatch.
         - At the **original** 5-second deadline replacement #2 is terminated, the query rejects `"warehouse recovery failed"`, `recoverySpawns == 2` unchanged, zero 3rd spawn. (6e) **non-replacement hydration timeout** (ACK withheld on initial and same-worker post-Reset hydration): the 5-second watchdog triggers recovery before the 10-second deadlines.
     - **`GROUP BY` byte-bound rejections** with exact diagnostics before `dw-ref-eval-plan`: (a) keys-only 500 rows, 33,538 B repeated dict string + 19-digit `event_id` + 0 aggregates over 16 MiB; (b) 500 rows, 33,450 B string + i64 key + 1 `COUNT(*)`: keys 16,749,000 B `<= 16 MiB` but combined 16,781,000 B `> 16 MiB`; (c) `> 16` `COUNT(*)` aggregates.
     - **`<= 512 KiB` JSON cap** (large dictionary string x 500 rows stops with `"truncated": true`, no OOM); **`sum(dwcolmeta-uncomp-len) <= 16 MiB`**: multi-column sum `> 16 MiB` rejected before decode with every column `< 16 MiB`.
       - Dictionary-heavy pair, both files `< 16 MiB` and **both passing `dw-stripe-open` under `TrustUntrusted`**: exact `16 MiB` PASSES (no `dict_len` double count), `16 MiB + 1` FAILS with the Playground aggregate-limit diagnostic before `dw-stripe-decode`; `sealed_engagement_test` import rejected; corrupt `.alndw` rejected.
   - **Group 11 (ML Leak-Free Training, Offline & Online Inference)**: decode `recsys_pretrained.alnm` (`ALNM1` `kind = 1` CRC32C, strict EOF, overlap, `f32_le` finite & `scale_off/len == 0`, exact `[out_dim, in_dim]` manifest into `ml.recsys_models`/`recsys`/`ops/t-linear` with zero transpose, empty `hidden_dims` on `dcnv2`/`mlp` rejected); **immature-outcome invariance** (`ts_j > ts_i - 86400`) and **validation-label invariance**.
     - **8-D feature parity** (`tests/web/alienpic_data/alienpic_ml_feature_parity.json` driving a **real `GET /api/feed?candidates=1` on `alienpic_backend.wasm`** with a non-ASCII caption + non-empty `:caption-prefix`, plus the Warehouse extractor, both `<= 1e-6` vs golden); 3-way split (sealed `tests/web/alienpic_data/alienpic_ml_sealed_test.alndw` absent from `dist/`, beats baselines); edit `model.aln`, Wasm training loss decrease + Cancel safety.
       - Online re-ranking with `Score` badges and `feedReqGen` invalidation (incl. explorer switches and fallbacks).
   - **Group 12 (Mini-LLM Parity, `kind = 2` Negative Validation, Pack Integrity & Prompt-Injection Defense)**: Gate A `< 1e-4` over `pos = 0..15`; Gate B `>= 98%` top-1 & tool parity; **single-field mutations of a valid `kind = 2` pack** (lengths and both CRCs rebuilt, exact targeted error asserted):
     - odd head dim, `n_layers <= 0`, `n_heads <= 0`, `max_seq < 64`, `max_seq > 256`, **`eos_id = -1`** (range check first), `eos_id >= vocab_size`, **in-vocab non-special `eos_id`**, **mismatched `eos_id` vs BPE EOS**, `q8_row` scale `> 1e35` / `<= 0`, vocab/merge count mismatch, undefined merge operand, **duplicate merge pair**, **colliding merged string**.
     - **empty `""` special**, **1-byte special**, **65-byte special**, **duplicate special**, **special equal to a merged expansion**, per-token `> 64 B` merge overflow, aggregate BPE table `> 65,536 B` (larger-vocab fixture).
     - `tests/web/alienpic_data/alienpic_llm_ood_prompts.json` (`>= 17/20`, `>= 9/10`); untrusted captions/comments never trigger mutating tools; **Stop, `gen_cap`-only truncation (short prompt), joint `gen_cap`/`max_seq` truncation (full prompt), final-step EOS (`complete`), independent `max_seq` guard** (incl. queued completions); single-use confirmation invalidation (**incl. explorer switch**); `manifest.json` SHA-256 verification.
   - **Group 13 (Alien Theme, Framed Read-Only Lockout & GH Pages Bundle)**: dark/light tokens, official SVG icons + `alien-ml-icon*.svg`, Profile B CSP (`worker-src 'self'`), **framed cold boot + reads produce zero IndexedDB/Cache writes** and mutations are rejected at dispatch, zero inline styles/HTML sinks, `README.md` Pages link.
2. **Real browser verification**: headless check of CSP, Workers, framed lockout when Chromium/Playwright is installed (else clean `[SKIP]`).
3. **Repo gates & deploy**: Phase 0 (`build/alien-test --only 0`), `alien-fmt --check`, `sync-doc-links.aln --check`, cross-model adversarial review before `origin/main`, live `gh-pages` deploy to `https://alienlang.github.io/alien/playground/`.
