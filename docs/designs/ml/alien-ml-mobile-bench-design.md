# Alien ML Mobile Benchmark Verdict Protocol (Design)

- **Status**: Approved (v19, 2026-12-10; amended v19.1 `BP-43` for exact key-level `K` -and-metric-scoped `(corpus, models)` pin digests in `bench/ml_mobile/bench_pins.aln` ). Split from [`alien-ml-mobile-design.md`](alien-ml-mobile-design.md) (approved v38) under [`design-review.md`](../../design-review.md) Section 2, with non-core platform spikes (`B-54`, `B-9`, Apple compression/ObjC/Mach-O/sandbox, Android reclaim noise floor,
  Chrome Linux cgroup diagnostics) tracked in their respective benchmark waves.
- **Scope**: Normative verdict rules, exact finite-sample statistics, replayable schema delta (`ampk-bench-v13`), and checker fixtures turning raw v38 Section 11 measurements into verdicts, headlines, and required-row completions.
- **Out of scope**: Measurement mechanics, arms, timing boundaries, and release matrix (remain in v38 Section 11).

## 1. Invariant

No verdict, headline, or v38 Section 1 goal claim may be published unless it passes `bench/ml_mobile/gen_charts.aln --check` under this v19 protocol; unverified results remain raw measurements only.

## 2. Resolution of the Four Open Questions (v1 -> v19)

1. **Quality-gate statistics (Section 3.2):** Deterministic pinned fixed-suite noninferiority (`ml_mobile_gate_v1`, zero population claim), offset-invariant binary64 NLL, exact integer/rational top-1 agreement gates, canonical ascending-index reductions, JSON-valid non-finite/abort encoding, 100% replayable sidecars (`pos_nll_file`, `pos_top1_file`, `Q_par` token parity, `whisper_utterances_file`, `vision_scores[100]` ), 37-field
   two-part `R -> Q` uniqueness binding with write-once archive governance, designated control `pareto-*-gap` routing to Step 2 `insufficient`, and Step 0 ExecuTorch delegate qualification.
2. **Prefill & TTFT quality evidence (Section 3.2):** Measured directly on timed batched prefill at row `L - 1` across `M_pre = 512` prompts (`L + 1` tokens) storing `prefill_positions[512]` plus sampled, delivered, and pinned continuation token IDs for replayable callback parity.
3. **Paging & memory-compression screens (Section 3.3):** Unconditional non-HugeTLB PMD ceiling `F_around = max(page_size, pmd_size_bytes)` on Linux/Android warm timing (`has_file_backed_weights == true`) and `soft_faults == 0` on Apple; strict separation of kernel HWM `charged_peak` vs `rss_peak` (`peak[i] > at_pre_open[i]`), mandatory OS file-reclaim screening whenever `mapped_model_during_trial == true` (`proc-vmstat` or private
   `0600` /`st_nlink == 1` `cgroup-v2`; Apple `mapped_model_during_trial` `rss_peak` fails closed in v13), Apple transient-compression telemetry, and two-part post-open voluntary eviction & VMA auditing.
4. **Shader-cache evidence (Section 3.4):** Shader-free (`"n/a"`) satisfies both empty & warm cold-TTFT; no `MTL_SHADER_CACHE_DISABLE`; per-rep reset logs + pairwise-disjoint linked calibration runs bound to canonical RFC 8785 JCS `engine_sha256` normalized binary manifests (ELF/Mach-O/Wasm/isolated `python3 -I -S -B` ); honest `process-cold-unknown` /`primed-hit-unverified` -> `insufficient`; provenance-verified signed-delta
   `R1_empty` /`R1_warm` calibration.

## 3. Normative Rules

All canonical hashes and byte-equality checks use **RFC 8785 JCS** implemented purely in `bench/ml_mobile/gen_charts.aln`. Every non-`null`, non-`"n/a"` integer field ending in `_ns`, `_bytes`, `_bytes_delta`, or `_pages` (plus `metal_framework_alloc_events`) MUST be encoded as a canonical base-10 ASCII string (`"0"` or `[1-9][0-9]*`, optional leading `"-"` on signed deltas) so 64-bit integer identity stays bit-exact above `2^53 - 1`.

### 3.1 Pairing Keys, Derived Exclusions, and Required-Row Ledger

- **Per-family rows:** Each verdict compares `(A, C)` on one metric (`win`, `loss`, `tie`, `insufficient`) across separate rows per metric family (`decode`, `prefill`/`ttft_warm`, `ttft_open_{empty,warm}_cache`, `memory`, `whisper`, `vision`; `cold_start` is raw diagnostic only).
- **Step 0 shared pairing keys:** Same `model.source_sha256` (`source_artifact_sha256` + `kv_type` on format-matched), canonical `models.json` `(source_sha256, prompt_tokens, mode)` workload pin, engine-kind `kv_capacity_tokens` pin (exact match required on memory; engine-kind pin on timing, e.g. `ceil_multiple(prompt+gen, 256)` for `mlx-lm` /`mlx-swift`), matching `prompt_tokens` /`gen_tokens`, comparison class, physical `device`
  (`name`, `chip`, `os`, `os_build`, `browser`, `browser_build` ), `session_id`, and matching `pair_ids` (`>= 1`; `even r_planned >= 10` enforced in Step 2 so small sessions never suppress Step 1 AMPK quality `loss` ).
- **Placement derivation (both `matched` and `best`):** Independently derived `placement_mismatched` from effective affinity and QoS excludes ALL timing metrics (static requested mismatch in Step 0, runtime deviation in Step 2) and blocks ALL headlines/required-row completions (`session_eligible = false`, `active_headline = false`), even on memory verdicts.
- **Matched vs Best rows:**
  - `config = "matched"` : binds `matched_to_row_id = A.row_id`; derives `runtime_repack = (repack == "on")` and `matched_residency = (A.has_file_backed_weights == C.has_file_backed_weights)`. Static requested differences checked in Step 0; runtime deviations checked in Step 2. Exclusions: `backend` /`kv_type`/`threads` -> all; `weights_mode` /`repack`/`residency` -> cold-TTFT & memory; `kv_capacity_tokens` -> memory only. Non-empty
    `effective_differing` demotes to paired system row.
  - `config = "best"`: binds `paired_ampk_row_id = A.row_id`; delegated ExecuTorch rows must link a Step-0 `qualified` `delegate_probes[]` entry with honest `delegate_exec_scope` (`"delegate-policy-opaque"` for Core ML policies; `"delegated-subgraph-hardware"` + `delegated_op_coverage` for QNN `HTP`/Vulkan `GPU`/`MPS`).
- **Unique `row_id` & ledger:** Encodes full execution tuple; missing/blocked/excluded/stale/placement-mismatched/`insufficient` required rows stay `incomplete` until completed by an active passing cohort in `bench/ml_mobile/cohorts_<platform>.json` (covering all required `K \ {schedule}` decode schedules) or maintainer waiver.

### 3.2 Quality Gate (Deterministic Fixed-Suite Noninferiority)

- **Two-part 37-field `R -> Q` binding:** Every speed & memory verdict binds `R` to `Q` via 24 verbatim shared execution fields (`execution_identity_24`, incl. `threads`, `runtime_params_sha256`, `device.*`, `engine_sha256`, `exec_artifact_sha256`) plus 13 per-suite workload fields uniquely fixing `quality_key(Q)`:
  - LLM `decode` -> `Q_dec` (`decode-noninferiority`) + write-once `Q_par` (`pipelined-token-parity`, `64 * gen_tokens` `u32` LE sidecars) for `mlx-lm`/`mlx-swift` `pipelined`; `prefill`/`ttft_*` -> `Q_pre`; LLM `memory` -> both `Q_dec` (+ `Q_par`) and `Q_pre`.
  - Whisper -> `Q_whisp` (`natural-stop`, pinned `decoder_core_settings_id` & `decoder_settings_id`); Vision -> `Q_vis` (`vision`, pinned `fp32_vision_ref_sha256`).
  - Write-once archive governance in `cohorts_<platform>.json` (`quality_archived`) prevents post-hoc quality-run selection.
- **Fixed-suite binary64 & exact-rational math (`ml_mobile_gate_v1`, `bench/ml_mobile/corpus.json`):**
  - Canonical ascending index order for all logit/mean reductions; offset-invariant NLL `(m - logits[target]) + log(sum exp(logits - m))`; lowest-index `argmax` tie-break; JSON-valid failure encoding via `pos_nll_file` (`f64[8064]`, `NaN` on error) and `pos_top1_file` (`u32[8064]`, `0xFFFFFFFF` on error).
  - Non-near-tie set `S_nnt` (`fp32_top2_gap >= 0.1`); exact integer/rational top-1 gate `den * (agree_nnt(A) - agree_nnt(C)) >= -num * n_nnt` eliminating binary64 rounding edge cases.
  - Sanity/finiteness attribution: both fail or `C`-only fails -> Step 2 `insufficient`; `C` passes and `A` fails -> Step 1 `loss`.
- **LLM thresholds (`M = 64` x `126` = `8,064` decode pos; `M_pre = 512` prefill pos, callback-bound `prefill_sampled_tok_id == top1_id`):**
  - Format-matched defaults (locked post A/A pilot via `max(default, 3 * spread)`): decode top-1 `-1%` (`{1,100}`), `delta_nll <= log(1.01)`, excerpt `<= log(1.05)`, single pos `<= 4.0` nats; prefill top-1 `-1.5%` (`{3,200}`), `delta_nll <= log(1.015)`, single prompt `<= 2.0` nats.
  - System margins: decode top-1 `-3%`, `delta_nll <= log(1.05)`, excerpt `<= log(1.12)`, pos `<= 6.0`; prefill top-1 `-4%`, `delta_nll <= log(1.06)`, prompt `<= 4.0`. Designated same-backend `llama.cpp` control routes format-only misses to Step 2 `insufficient` (`pareto-format-gap`), never `win`.
- **Whisper, Vision & ExecuTorch delegate gates:**
  - Whisper (`whisper_utterances_file`, pinned normalizer & `whisper_ref_max_edits`): comparator sanity `10*(edits_C - edits_ref) <= W_ref`; format-matched `200*(edits_A - edits_ref) <= W_ref` (exact `0.5` pp); system `100*(edits_A - edits_C) <= W_ref` with designated `fallback_ref_row_id` separating `loss` from Step 2 `pareto-fallback-gap` / `pareto-system-gap`.
  - Vision (`vision_scores[100]`): `C` sanity `mean_cosine >= 0.95`; AMPK `>= 0.999` (`Q8_0`) / `>= 0.9999` (`F16`) and `min_cosine >= 0.99` / `0.999`.
  - ExecuTorch delegates: qualified in Step 0 against pinned XNNPACK CPU export on decode & prefill (`top1 >= -1%`, `delta_nll <= log(1.02)`, excerpt `<= log(1.05)`, pos `<= 4.0`, prompt `<= 2.0`).

### 3.3 Paging & Memory-Compression Contamination Screen

- **Quiet-host, warmup & outer bracketing:** 10 s pre-session quiet-host check (`< 5%` CPU); counters taken on every measured rep `1..R` outside timed callbacks; per-family warmup (`decode`: full pass + verified reset; `prefill`/`ttft_warm`: 1-token warmup + reset; `ttft_open_*`: 0 warmups).
- **File-backing classification:** Separates active post-open `has_file_backed_weights` from trial-wide `mapped_model_during_trial` (`!verified_zero_model_file_maps`).
- **Warm timing screen (arm-aware):** Hard triggers on overflow, major faults, page-ins, decompressions, swap-ins, swap/compression deltas, or Linux `pagemap` weight transitions. Soft-fault screen (`has_file_backed_weights == true` only): Apple `soft_faults > 0`; Linux/Android rejects any HugeTLB VMA (`VmFlags` `ht` or `KernelPageSize > pmd_size_bytes` ) and triggers at `soft_faults * F_around >= 0.01 * W_unique` (same backing) or
  `>= 0.002 * W_unique` (mixed backing). `C` contaminated forbids `win`; `A` -only contaminated still permits conservative `win` or `loss`.
- **Memory peak screen (strict both-arms-clean, no soft-fault proxy):**
  - `charged_peak`: real Apple kernel HWM (`ri_interval_max_phys_footprint` with verified pre-open reset, `ri_lifetime_max_phys_footprint`, or `ledger_phys_footprint_peak`; never instantaneous `ri_phys_footprint`), requiring `peak[i] > at_pre_open[i]` and clean compression (`task_vm_info` `rev >= 5`, `rev >= 6` swapins, transient compression screen).
  - `rss_peak` : genuine HWM (`VmHWM`/`ru_maxrss`, `peak[i] > at_pre_open[i]` ). When `mapped_model_during_trial == true`, additionally requires verified OS file-reclaim cleanliness (`pgsteal_file == pgscan_file == refault_file == 0` via host `proc-vmstat` or private `0600` /`st_nlink == 1` `cgroup-v2` with `cachestat` /`mincore`; `reclaim_source == "none"` fails closed -> `insufficient` ) and post-open `endpoint_vma_unchanged` + Linux
    `pagemap` (`evicted_weight_pages == 0`).
  - Two-part voluntary eviction audit: static symbol audit + runtime `ampk_weight_evict_syscalls == 0`, `endpoint_vma_unchanged == true`, and `ampk_hot_alloc_events == 0` (CPU; Metal reports `metal_framework_alloc_events` separately); comparator harness audited for `harness_evict_syscalls == 0`.

### 3.4 Shader-Cache Evidence (Cold Metal & Delegate Rows)

- Shader-free (`"n/a"`) arms satisfy both empty and warm cold-TTFT; `MTL_SHADER_CACHE_DISABLE` forbidden; resets use documented OS mechanisms (`ios-reinstall`, `macos-cache-dir-clear`, `android-cache-dir-clear`).
- Per-rep `build_ms[i]` measured through first token callback + timestamps + `reset_exec_ok[R]` + cache-dir booleans + pairwise-disjoint linked calibration runs (`warm_calib_runs[]`, `empty_calib_runs[]`) matching exact `engine_sha256` & effective config.
- `empty-verified` requires `build_ms[i] >= 3.0 * warm_median_ms` and `>= +5.0 ms`; `warm-verified` requires prior `prime_run_row_id`, `empty_median >= 3.0 * warm_median` (`+5.0 ms`), and `build_ms[i] <= 2.0 * warm_median + 2.0 ms`. Opaque shared daemon caches stay `process-cold-unknown` / `primed-hit-unverified` (`insufficient`).
- Signed-delta `R1_empty`/`R1_warm` residue calibration uses `>= 5` disjoint fresh-process provenance records strictly disjoint from the gate run.

### 3.5 Exact Finite-Sample Statistics, Monotonic Cohort State Machine, & Outcome Precedence

- **Balanced pairs & ratios:** Even `r_planned >= 10`, alternating `AC`/`CA`, `thermal_drift == false`, `session_drift == false` (`max(m1/m2, m2/m1) <= 1.05`), `decode_uncertainty <= 0.05`. Paired ratios oriented so `r > 1` favors AMPK (`win_ratio = median(r_win)`, `loss_ratio = median(r_loss)`).
- **Exact order-statistic band (`ci_method = "exact-order-stat"`):** Largest `k >= 1` with `2 * sum_{j=0}^{k-1} C(R, j) / 2^R <= 0.05` (`R = 10 -> k = 2`, `[r_(k), r_(R+1-k)]`). Reported as "order-statistic band" (no single-session independence claim); headline wins require multi-session cohorts.
- **Per-platform append-only cohort state machine (`cohorts_<platform>.json` + `archive_<platform>/`):**
  - Hash-chained RFC 8785 JCS log (`prev_entry_sha256`, `entry_sha256` ) with 7 write-once event types: `quality_archived`, `cohort_registered` (fast-forward pushed to `origin/main` before start, `s_planned >= 2 + j(X)` anti-retry discipline), `session_started` (with `run_nonce` ), `session_terminal` (strictly chronological), `cohort_voided` (0 starts -> absorbing `"void_pre_warmup"` ), `cohort_withdrawn` (absorbing `"fail"` ), and
    maintainer-signed `integrity_repair` (sets `repair_invalidated = true` without mutating settled statuses and fails affected open cohorts).
  - Checker-derived claim key `K` (including `C.quant`, `C.weights_mode`, `runtime_repack(C)`; conditional `kv_capacity_tokens` on memory and `A.weights_mode` on `matched`) + execution-consumed `exec_artifact_sha256` (`.ampk`, `.gguf` allowlisted KV families, `.ggml`, directory-format JCS manifest, `.pte`) enforcing the identical-engine lock against retried failed cohorts.
  - Strictly absorbing inductive transitions (`"void_pre_warmup"`, `"fail"`, `"pass"`) with predecessor hold; active headline requires `X_latest` (latest non-void, non-`K`-stale-`pass` cohort via `bench_pins.aln` digests) to be `"pass"`, not `repair_invalidated`, byte-equal to `archive_<platform>/`, fresh (`status == "measured"`), and passing all required free-running schedules on `K_base = K \ {schedule}` for LLM `decode`.
- **Strict outcome precedence:**
  - **Step 0:** Schema, pairing, static matched differences, and ExecuTorch delegate qualification (`insufficient` on fail).
  - **Step 1:** AMPK quality failure after verifying ref & `C` quality (`loss`).
  - **Step 2:** `pareto-*-gap`, `C`/both quality failure, `Q_par` mismatch, runtime deviations, paging/memory/shader-cache insufficiency, drift, or incomplete pairs (`insufficient`).
  - **Step 3:** Arm-aware timing contamination + order-statistic verdict: `loss` (`loss_ratio <= 1/1.02` & `loss_band[1] < 1.0`), `win` (`win_ratio >= 1.02` & `win_band[0] > 1.0` & `C` clean), `tie` (both clean, neither), else `insufficient`.

## 4. Normative Schema Delta (`ampk-bench-v13`) & Checker Fixtures

Implemented purely in `bench/ml_mobile/gen_charts.aln` (`--check` wired into `make test-ml-mobile`):

- **Schema delta over `ampk-bench-v12` :** Adds `cohorts_registry_head_sha256`; canonical `engine_sha256` normalized binary manifests (ELF minus debug/build-id, Mach-O minus UUID/sig preserving entitlements, Wasm minus custom sections + JS harness, and isolated `python3 -I -S -B -X pycache_prefix` with startup audit hook & native read confinement); base-10 string encoding on all `_ns` /`_bytes`/`_bytes_delta`/`_pages` fields;
  `weights_mode = "wasm-linear"`, `exec_artifact_sha256`, `runtime_params_sha256`, `charged_counter_kind` /`rss_counter_kind`, `*_at_pre_open_bytes[R]`, `browser_process_scope`, and removes v1 Bernstein/bootstrap fields.
- **Deterministic replay & fixtures:** `gen_charts.aln --check` replays every quality gate, pairing exclusion, order-statistic band, cohort transition, paging/reclaim/shader-cache matrix, and Light/Dark `386`-wide responsive SVG readability check (`docs/assets/bench/ml/ml-mobile-*.svg`).
