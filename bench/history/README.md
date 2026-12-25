# Alien Longitudinal Benchmark History Ledger

Append-only, commit-indexed JSONL benchmark time series and automated regression detection for Alien, implemented in Pure Alien ([`tools/scripts/history/bench_history.aln`](../../tools/scripts/history/bench_history.aln), [`tools/scripts/history/bench_history_a64.aln`](../../tools/scripts/history/bench_history_a64.aln) and [`tools/scripts/history/bench_history_debt.aln`](../../tools/scripts/history/bench_history_debt.aln)).

## Commands

- **Backfill from git history:**
  - `./build/alien-run --lib-dir lib tools/scripts/history/bench_history.aln --backfill [--root <dir>] [--force]`
  - Acquires `bench/history/.bench_history.lock`, walks git history chronologically (`git log --diff-filter=AMCR --reverse`) using batched `git cat-file --batch` reads, sorts all three ledgers stably by `(ts_utc, git_log_index)`, deduplicates consecutive identical metric snapshots (never dropping rows carrying non-empty `policy_resets`), records `policy_resets` on `budgets_backfill` rows only for metrics with a newly added `raises[]` entry whose ceiling value matches the actual current value in `budgets.json`, preserves existing `live_run` rows in `perf_guard.jsonl` (unless `--force`), preserves existing [`aarch64_*` rows](#real-hardware-aarch64_-suites) in `suites_summary.jsonl` whenever that ledger validates (git history cannot rebuild them; their recorded order is kept), and writes all three JSONL ledgers.
  - Fails closed (exit `2`, leaving existing ledgers untouched) if `--root` is not a valid git repository, `git log` or `git cat-file` fails/returns missing blobs, an existing ledger fails full Schema v1 validation (unless `--force`), the repository is shallow (unless `--force`), or the backfill would shrink a non-empty existing ledger (unless `--force`).
- **Record current `HEAD` snapshots (idempotent append-only):**
  - `make record-bench-history` (runs `./build/alien-run --lib-dir lib tools/scripts/history/bench_history.aln --record [--root <dir>] [--allow-dirty] [--allow-over-cap] [--perf-guard-json <path>]`)
  - Verifies `--root` is a valid git repository with a 40-hex `HEAD` first (exit `2` otherwise), acquires an exclusive lockfile (`bench/history/.bench_history.lock` via `O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW`), and refuses uncommitted changes in tracked `bench/` JSON files by default (exit `2`) unless `--allow-dirty` is passed (which marks newly appended records with `"dirty": true`).
  - Performs a linear `O(N)` read/dedup scan over existing ledgers (enforcing non-decreasing `ts_utc` and skipping duplicate `(commit, suite)` / `(source, commit)` rows or unchanged metric payloads), followed by an `O(1)` append-only `fd-open(..., O_RDWR|O_CREAT|O_APPEND|O_NOFOLLOW)` write (prepending `\n` if a non-empty ledger lacks a trailing LF) without rewriting prior historical bytes.
  - Pass `--perf-guard-json <path>` to ingest a live `alien-perf-guard-report/v2` (`rows[]`) run with `"source": "live_run"` instead of reading `bench/perf_guard/budgets.json` (`"source": "budgets_backfill"`). Fails closed (exit `2`, before appending any ledger bytes) if `--perf-guard-json` is not a valid `alien-perf-guard-report/v2` document, yields `0` metrics, lacks required provenance (`git_sha` matching `HEAD`, `status != "ERROR"`, `mode != "quick"`, `perf == true`, and any explicitly provided `parent_shas` matching `git rev-list --parents -n 1 HEAD` verbatim, including rejecting explicit `[]` on a non-root `HEAD`), or fails pre-append Debt-Bank validation. When `parent_shas` is omitted from the report, `--record` resolves each true Git parent to itself if recorded in `perf_guard.jsonl` or else to its nearest recorded `schema: 2` git ancestor (emitting `[]` only as the bootstrap anchor on an empty `schema: 2` ledger), so unmeasured or refused intermediate commits never stall later recordings. Pre-append Debt-Bank validation enforces the exact Layer 4 `ESCALATE_DEBT_CAP` predicate (`proj_drift >= ln(1.08)` AND `proj_drift > max_parent_pre_drift`) unless `"debt_cap_waived": true` is present in the report or `--allow-over-cap` is passed (so post-merge monitors can persist an already-landed breach on `main` and surface `cap_breached: true` via `--check`). For `schema: 2` `live_run` rows, new commits are deduplicated strictly on commit SHA (never dropped on identical metric signatures) so DAG `parent_shas` continuity stays unbroken. Note on Wave 2/3 trust boundary: local `--record` validates structural/git/mathematical invariants but self-declared `migrate`/`rebase`/`merge_bridge`/`debt_cap_waived` fields and hand-edited JSONL `parent_shas` remain local attestations until Wave 3 isolated CI authenticates them against external review records and out-of-band storage.
- **Check for regressions:**
  - `make check-bench-regressions` (runs `./build/alien-run --lib-dir lib tools/scripts/history/bench_history.aln --check`)
  - Optional flags: `--json` (structured RFC 8259 output), `--strict` / `--fail-on-best-drift` / `--check-all-time` (also exit non-zero on open all-time-best drifts), `--report-only` (always exit `0` after printing the full report).
- **Print full historical trajectory and regression log:**
  - `./build/alien-run --lib-dir lib tools/scripts/history/bench_history.aln --summary [--root <dir>]`

## Canonical JSONL Schema v1

Every line in all three files is a compact RFC 8259 JSON object sorted chronologically by `ts_utc`, sharing a uniform envelope so chart generators and CI monitors can parse every ledger consistently:

- **Shared envelope fields:**
  - `schema`: integer schema version (`1`).
  - `kind`: ledger kind (`"core_compile"`, `"suites_summary"`, or `"perf_guard"`).
  - `ts_utc`: UTC ISO-8601 commit timestamp (`YYYY-MM-DDTHH:MM:SSZ`).
  - `sha`: 10-character abbreviated commit hash.
  - `commit`: full 40-character commit hash.
  - `host_profile`: short normalized CPU or host tag (`"AMD EPYC-Genoa"`, `"Intel Xeon 8339HC"`, `"x86_64_192cpu"`, `"x86_64_16cpu"`, `"x86_64"`, or `"unknown"`).
  - `best`: JSON object mapping tracked headline metric names to their running all-time-best values on the same `host_profile` (highest for speedup ratios, lowest for timings, instruction counts, and binary sizes).
  - `delta_vs_prev_pct`: JSON object with signed percentage deltas `((cur - prev) / prev) * 100.0` against the immediate predecessor on the same `host_profile` (for lower-is-better compile/size metrics, positive means slower or larger and negative means faster or smaller; for higher-is-better ratios, negative means slower and positive means faster).
  - `delta_vs_best_pct`: JSON object with signed percentage deltas against `best` on the same `host_profile`.
- **Absent metrics:** Optional fields absent from a historical snapshot are omitted rather than emitted as `null`.

### 1. [`core_compile.jsonl`](core_compile.jsonl)

- **Source:** [`bench/results.json`](../results.json) (7-language Mini-Alien compile-time, binary-size, and runtime suite).
- **Additional fields:**
  - `subject`: sanitized single-line commit subject.
  - Cold compile timings (milliseconds, median): `alien_o1_ms`, `alien_o2_ms`, `go_ms`, `c_o0_ms`, `c_o2_ms`, `rust_o_ms`.
  - Self-hosted compiler link timing (seconds): `stage2_self_s`.
  - Speedup ratios (`> 1.0` means Alien is faster): `o1_vs_go_ratio` (`go_ms / alien_o1_ms`), `o2_vs_go_ratio` (`go_ms / alien_o2_ms`).
  - Native binary sizes (bytes): `alien_o1_bytes`, `alien_o2_bytes`.
  - `runtime_ms`: object with `parse_audit_ms`, `eval_symbolic_ms`, `parallel_batch_ms`, `live_codegen_ms`.
  - `runtime_ratios`: object with per-workload and geometric-mean speedup ratios (`parse_audit_vs_c`, `parse_audit_vs_go`, `eval_symbolic_vs_c`, `eval_symbolic_vs_rust`, `parallel_batch_vs_c`, `parallel_batch_vs_go`, `live_codegen_vs_node`, `live_codegen_vs_c`, `geomean_vs_c`, `geomean_vs_go`, `geomean_vs_rust`).
  - Running `best` / `delta_*` keys: `alien_o1_ms`, `alien_o2_ms`, `o1_vs_go_ratio`, `stage2_self_s`, `runtime_geomean_vs_c`.

### 2. [`suites_summary.jsonl`](suites_summary.jsonl)

- **Sources:** [`bench/awfy/results.json`](../awfy/results.json), [`bench/stdlib_summary.json`](../stdlib_summary.json), [`bench/acr/conc_bench/results.json`](../acr/conc_bench/results.json), and [`bench/rattle/results.json`](../rattle/results.json).
- **Additional fields:**
  - `suite`: `"awfy"`, `"stdlib"`, `"acr"`, `"rattle"`, or a real-hardware [`aarch64_*` suite](#real-hardware-aarch64_-suites).
  - `subject`: sanitized single-line commit subject.
  - **`awfy`:** `geomean_vs_clang`, `geomean_vs_cpp`, `geomean_vs_gcc` (when present), `geomean_vs_rust`, `geomean_vs_go`, `geomean_vs_node`, `geomean_vs_bun`, `geomean_vs_ocaml`, `wins_vs_clang`, `wins_vs_cpp`, `wins_vs_rust`, `total`, and `per_bench` (map of benchmark name to speedup ratio vs Clang). Running `best` / `delta_*` keys: `geomean_vs_clang`, `geomean_vs_rust`.
  - **`stdlib`:** `suites_count`, `suites_wins`, `suites_total`, `workloads_wins`, `workloads_total`, `geomean_vs_best_native`, `geomean_vs_c`, `geomean_vs_rust`, `geomean_vs_go`, `geomean_vs_node`, `geomean_vs_python`. Running `best` / `delta_*` keys: `geomean_vs_best_native`, `geomean_vs_c`, `geomean_vs_rust`.
  - **`acr`:** `alien_vs_go`, `alien_vs_erl`, `alien_vs_c` (geometric means across comparable workloads), `wins`, `total`, and `workloads` (`pingpong_ns`, `ring_ns`, `fanout_ms`, `fanout_kb_per_actor`, `churn_us`, `http_ka_rps`, `http_ka_varied_rps`). Running `best` / `delta_*` keys: `alien_vs_go`, `alien_vs_erl`.
  - **`rattle`:** `awfy_geomean_vs_rattle`, `awfy_geomean_vs_gcc`, `awfy_geomean_vs_clang`, `awfy_geomean_vs_rust`, `wins`, `ties`, `losses`, `total`, `self_compile_ratio` (`rattle_stage5_s / alien_stage3_s`), `alien_stage3_s`, `rattle_stage5_s`. Running `best` / `delta_*` keys: `awfy_geomean_vs_rattle`, `self_compile_ratio`.

#### Real-hardware `aarch64_*` suites

Hardware runs such as `aarch64_multicore` (T=1/4/8 scaling) are appended to `suites_summary.jsonl` by hand: `--record` and `--backfill` never generate them. Use an `aarch64_` suite name for every real-hardware AArch64 result, so it cannot join an x86-64 series.

- **Series isolation:** one series per `(suite, host_profile, platform)`, shown as `suite@host_profile/platform`. Nothing is compared across series: no previous row, no all-time best, no `#1` flip. In particular:
  - `aarch64-apple-darwin` (for example `"Apple M4 Pro (Virtual)"`), `aarch64-linux` (for example `"CPU implementer 0x41 part 0xd4f"`) and `x86-64-linux` never share a baseline.
  - A virtual and a bare-metal CPU string are different hosts.
  - CPU strings are compared trimmed and without regard to ASCII case.
- **Platform:** the optional `target` field (`aarch64-apple-darwin` or `aarch64-linux`). Without it, an `Apple ` host_profile means `aarch64-apple-darwin` and a `CPU implementer ` one means `aarch64-linux` (the two forms [`mc_matrix.aln`](../aarch64/mc_matrix.aln) records); any other host has no platform suffix.
- **Row fields:** the shared envelope (with empty `best` / `delta_*` objects) plus:
  - `arch` = `"aarch64"`, `qemu` = `false`, and empty `skips` (`0`, `[]`, `{}` or `false`).
  - `host_profile` naming the AArch64 CPU (not blank, `unknown`, `arm`, `aarch64`, `arm64` or an x86 CPU, in any case).
  - `workloads`: a non-empty map of workload name to a non-empty map of positive numbers that are finite as `f64`. An optional `total` must equal the workload count.
- **Metric names** carry their unit and direction, with no `.`:
  - `*_ms`, `*_us`, `*_ns`: timings, lower is better.
  - `*_bytes`, `*_kb`: lower is better, strict 3% policy.
  - `*_rps`, `*_per_s`, `*_mbps`, `*_gbps`: higher is better.
  - `*_vs_tN` (such as `t8_vs_t1`): self-scaling ratio, higher is better, never a rival flip.
  - Other `*_vs_*` or `vs_*`: rival ratio, higher is better, `P0` on falling below `1.0`.
- **Checks:** a malformed row fails `--check` and `--summary` with exit `2`. Timings and ratios use the 5% single-step and 8% all-time-best policy; `--summary` prints one line per series plus its historical step findings. A workload or metric missing from the newest row is not reported.
- **Ordering:** `ts_utc` is the measured commit's time, so insert a late run at its chronological position.
- **Source documents:** validate raw results with [`validate_results_a64.aln`](../aarch64/validate_results_a64.aln) first. Cross-language comparisons also pass `--mode rival`, which requires `alien` and native `c` arms in every workload and SHA-256 parity across all arms. It rejects `native` other than `true` or a `target` other than `aarch64` or `aarch64-*` (arm, workload or root), and a `c` arm whose `language` is not C.

### 3. [`perf_guard.jsonl`](perf_guard.jsonl)

- **Source:** [`bench/perf_guard/budgets.json`](../perf_guard/budgets.json) (`"source": "budgets_backfill"`) and live Perf-Guard runs via `--perf-guard-json <path>` (`"source": "live_run"`).
- **Additional fields:**
  - `source`: `"budgets_backfill"`, `"live_run"`, or `"cohort_bridge"`.
  - `host_full`: raw profile `host` string from `budgets.json` (preferring the AMD EPYC-Genoa profile when multiple profiles exist).
  - `workload_sha`: deterministic 12-character lowercase hex SHA-256 computed in Pure Alien over the lexicographically sorted `key=val\n` entries of `budgets.json`'s `"workloads"` object (excluding `tools/scripts/perf_guard/catalog.aln`; `"legacy"` when `"workloads"` is absent or empty). Empty, whitespace-only, or non-string `workload_sha` values are rejected fail-closed. For `--perf-guard-json` (`live_run`, emitted as `schema: 2`), preserves explicit `"workload_sha"` / `"workload_shas"` when provided, otherwise computes per-metric `"workload_shas"` mapped strictly to each metric's own workload file(s) (`"self"` for `compiler_size` and `stage2_self`, never hashing `catalog.aln` into unrelated metrics), and propagates `"git_dirty": true` into `"dirty": true` plus optional cohort/transition metadata (`stage2_rss_mode`, `pc_lib_os_rss_solo`, `stage2_rss_ratchet_ok`, `host_toolchain_sha`, `workload_shas`, `parent_shas`, `transitions`, `reconciled`).
  - `compile_insns`: dynamically extracted map of all `compile.<stem>.insns` keys (including `hello_o0_x64`, `deltablue_o0_x64`, `symbolic_lisp_*`, `stage2_self`, etc.).
  - `compile_wall_us`: dynamically extracted map of all `compile.<stem>.wall_us` keys.
  - `sizes`: dynamically extracted map of all `size.*.{bytes,loc,text,tu_bytes}` keys (preserving `0` values for zero-capped metrics such as `size.tests_non_aln.loc`).
  - `mem`: dynamically extracted map of all deterministic `mem.*_kb` keys (`max_rss_kb`, `peak_hwm_kb`, `steady_rss_kb`, `private_dirty_kb`, `post_exit_rss_kb`, `idle_rss_kb`, `mid_rss_kb`), excluding non-deterministic parallel RSS (`mem.deltablue_o2_x64_par.max_rss_kb`).
  - `runtime_insns`: dynamically extracted map of all `runtime.*.insns` / `run.*.insns` keys.
  - `alloc_bytes`: dynamically extracted map of all `mem.*.{alloc_bytes,peak_live_bytes}` / `alloc.*.bytes` keys (excluding `.gc_count`).
  - `policy_resets`: optional list of metric IDs on `budgets_backfill` rows with a newly added `raises[]` entry (order-independent per-entry set diff) whose ceiling value matches the actual current metric value in `budgets.json`; resets the metric's `budgets_backfill` baseline and running `best` without affecting `live_run` series (which never honor `policy_resets`). `live_run` and `budgets_backfill` are checked and summarized as separate series (`perf_guard:live_run` vs `perf_guard:budgets_backfill`): `perf_guard:live_run` gates both single-step regressions (`new_step`) and all-time-best drifts (`open_best`), while `perf_guard:budgets_backfill` gates single-step regressions (`new_step`) on unapproved ceiling jumps and treats pre-existing historical `budgets_backfill` all-time-best ceiling diffs as non-gating informational ceiling history.
  - Running `best` / `delta_*` keys: `mini_o1_x64_insns`, `mini_o2_x64_insns`, `deltablue_o2_x64_insns`, `richards_o2_x64_insns`, `stage2_self_insns`, `compiler_bytes`.

## Regression Policy & Exit Codes

`bench_history.aln --check` evaluates the latest snapshot in every series against both its immediate predecessor (`new_step_regressions`) and its historical all-time best (`open_all_time_drifts`) using unrounded full-precision IEEE-754 `f64` math (rounding only for display formatting):

- **Host-profile awareness:** Performance timings, instruction counts, and RSS compare within matching `host_profile` cohorts, emitting an explicit `host_profile_changes` notice when a series moves across CPUs instead of false-alarming on raw hardware differences. Host-independent binary sizes compare across all snapshots, and `#1` rival-ratio flips are evaluated independently across immediate predecessors even when a same-host P1 also occurs.
- **`P0` severity:**
  - Any `#1` rival-ratio metric (including individual AWFY `per_bench` benchmarks) flipping from `>= 1.0` to `< 1.0` (trailing a rival, enforced both within-host and cross-host).
  - Any `>= 10.0%` regression on a headline metric or a deterministic fast-dev `-O0` / `-O1` compile metric (`alien_o1_ms`, `o1_vs_go_ratio`, `compile_insns.*_o0_*`, `compile_insns.*_o1_*`).
- **`P1` severity:**
  - Strict 3% size/RSS policy (single-step and cumulative vs all-time best): `-Os` (`_os_`/`_os.`), non-`-O2` mobile (`*_a64`), Wasm32 (`*_wasm32`), `size.app_*`, `size.hello_*`, `size.tests_non_aln.loc` (including `0 -> >0` zero-cap breaches), `mem.*`, and `alloc.*` / `alloc_bytes`.
  - Relaxed 5% single-step / 8% all-time-best policy: compiler-host `size.compiler.*`, `size.src.loc`, `size.lib.loc`, `size.rt_templates.bytes`, `-O2` speed binaries (`*_o2_*`), deterministic `perf_guard` instruction/branch counters (`compile_insns.*`, `compile.*.branches`, `runtime.*.insns`, `tools.*.insns`), and all `core_compile` / `suites_summary` performance/ratio metrics.
- **`INFO` severity (non-gating observability):**
  - `--record` persists `compile_wall_us.*` alongside deterministic `compile_insns.*`, `runtime.*.insns`, `size.*`, `mem.*`, and `alloc_bytes` (it does not persist `runtime.*.cycles` or `*.median_us`). On `perf_guard.jsonl`, `--check` classifies `compile_wall_us.*` and any dotted volatile wall/PMU suffix keys (`*.wall_us`, `*.median_us`, `*.cycles`, `*.branch_misses`, `*.*_ps`, `*.ps_per_call`, `*.*_ps_per_call`) as non-gating `[INFO]` for both step (`volatile_step_jitter_ge_5pct`) and all-time-best (`volatile_best_drift_ge_8pct`) findings in human output and `--json` (`new_step_info` / `open_best_info`), never triggering non-zero `--check` exit codes or `FAIL_P0`/`FAIL_P1` status when deterministic metrics are clean; `--summary` reports historical step `INFO` counts in human-readable output only (no `--json` and no all-time-best `INFO`).
- **Exit status:**
  - Default (`--check`): exits `1` when any `P0` or `P1` finding appears in `new_step_regressions`, and `0` otherwise (still printing all `open_all_time_drifts` for visibility).
  - Strict (`--check --strict` or `--check --fail-on-best-drift` / `--check --check-all-time`): exits `1` when any `P0` or `P1` finding appears in either `new_step_regressions` or `open_all_time_drifts`.
  - Non-gating (`--check --report-only`): prints the complete report (or `--json` payload) and exits `0`.
  - Fail-closed (`2`): invalid CLI flags, missing `--root`, missing/empty/corrupt required ledger, Schema v1 violation, dirty working tree on `--record` without `--allow-dirty`, or non-git/shallow/shrinking `--backfill`.

## Shared 5-Bucket Hysteretic Debt-Bank (`schema: 1`)

`bench_history.aln --check --json` emits a top-level `"debt_bank"` object (`schema: 1`), and human `--check` prints a 1-section Debt-Bank status summary, implementing Layer 4 of [`docs/tradeoff-framework.md`](../../docs/tradeoff-framework.md) in `O(input size)` time (`O(N)` for bounded per-row `applied_rebase_ids` sets):

- **Trusted baselines, DAG replay & cohort scoping:** Consumes strictly `schema: 2`, clean (`dirty != true`), `stage2_rss_ratchet_ok != false`, `source: "live_run"` and `source: "cohort_bridge"` records; `schema: 1` rows, `source: "budgets_backfill"`, `"dirty": true`, and `"stage2_rss_ratchet_ok": false` rows are excluded from Debt-Bank baselines (with skipped 1-parent `schema: 2` rows carrying parent state forward and skipped 2-parent merges conservatively reconciling both parents' `zero_locked` OR, `pay_down_mode` OR, and `eff_best` min by commit SHA, failing closed on mismatched `workload_sha` or dual distinct rebases). Emits `"debt_source": "history_jsonl"` when eligible clean `schema: 2` records exist, or `"debt_source": "fallback"` otherwise. Cohort keys follow `(host_profile, stage2_rss_mode, pc_lib_os_rss_solo, host_toolchain_sha)`; unbridged cohort switches on `live_run` rows fail closed until an intervening complete, `workload_sha`-matched `source: "cohort_bridge"` record anchored strictly on the exact same tree (`commit == last_active_commit`), with `from_cohort == active_cohort` and distinct target cohort (`eff_best_new = exp(ln(new_val) - pre_drift_old)`), bridges all tracked metrics and updates `by-commit[last_active_commit]`. `workload_sha` is scoped per metric (`"self"` for `compiler_size`/`stage2_self`), and unauthenticated `workload_sha` changes on existing metrics fail closed without an explicit `op: "migrate"` transition carrying measured `old_base` and `new_base` (on 2-parent merges, normalizing each parent independently against the merge's selected `workload_sha`). Committed states are indexed by unique `commit` SHA (duplicate `live_run` commits or duplicate `(commit, to_cohort)` bridges fail closed): every `schema: 2` `live_run` row requires explicit `parent_shas` (`[]` allowed only on the first row, unknown parent SHAs always fail closed, `reconciled` rejected on `len < 2`, length `2` merges require a complete monotone `reconciled` snapshot covering all tracked metrics' `eff_best`/`zero_locked`/`workload_sha(s)`, all 5 buckets' `pay_down_mode`, and exact `applied_rebase_ids` parent union, and length `> 2` octopus merges fail closed). `op: "rebase"` requires a non-empty trimmed `rebase_id` with immutable per-`(metric, rebase_id)` finite `ratio > 1.0`, deduplicated against pre-commit `rebase_id`s; whenever distinct rebases from both merge parents touch the same metric, an explicit `op: "merge_bridge"` transition carrying measured `base_val`/`retained_val` (or `retained_ratio`) bounded by the combined parent rebases is required (fail closed otherwise).
- **Top-level fields:** `schema` (`1`), `debt_source` (`"history_jsonl"` or `"fallback"`), `host_profile`, `stage2_rss_mode`, `pc_lib_os_rss_solo`, `host_toolchain_sha`, `cap_pct` (`8.0`), `pay_down_enter_pct` (`6.0`), `pay_down_exit_pct` (`2.0`), `pay_down_mode` (`true` iff any bucket is in Pay-Down Mode), `cap_breached` (`true` iff any bucket breached `>= 8.0%`), `max_drift_pct` (max `drift_pct` across all 5 buckets), `metrics` (per-metric map with `bucket`, `workload_sha`, `eff_best`, `zero_locked`, `current`, `log_drift`, `drift_pct`), and `buckets` (plus `"red_line_violation": true` and `"error"` when `--check --report-only` encounters a historical `zero_locked` breach).
- **5 deterministic buckets (matching `docs/tradeoff-framework.md` & `budgets.json`):**
  - `o2_compile_time`: all 57 non-`-O0`/`-O1` `compile.*.insns` metrics (excluding Rule 3 fast-dev `-O0`/`-O1` compiles).
  - `compiler_size`: strictly the 3 compiled artifacts (`size.compiler.bytes`, `size.compiler.text`, `size.rt_templates.bytes`; excludes all `.loc` rows).
  - `o2_emitted_size`: all 37 emitted non-`-Os` x86-64/Win64 `.bytes` plus tracked `-O2` x86-64 `.text` metrics (excluding Rule 2b `-Os`/mobile/Wasm32/`hello_*` binaries).
  - `peak_rss`: all 21 deterministic `mem.*_kb` metrics (excluding `mem.deltablue_o2_x64_par.max_rss_kb`).
  - `gc_alloc`: all `mem.*.{alloc_bytes,peak_live_bytes}` metrics (excluding `.gc_count`; `positive -> 0` or `0 -> 0` sets `zero_locked: true`, and any subsequent `0 -> positive` fails closed).
- **Per-bucket fields, fail-closed integrity & hysteresis:** `worst_metric`, `eff_best`, `current`, `log_drift` (`max(0.0, ln(current) - ln(eff_best))`, overflow-safe without forming `current / eff_best`), `drift_pct` (`(exp(log_drift) - 1.0) * 100.0`), `utilization_pct` (`100.0 * log_drift / ln(1.08)`), `hurdle_multiplier` (`2.0` when `pay_down_mode` is `true`, else `1.0`), `pay_down_mode` (enters at `>= 6.0%`, exits only once `< 2.0%`, retaining last known metric state across partial `--quick`/`--only` rows), and `cap_breached` (`log_drift >= ln(1.08)`). Any `<= 0`, non-numeric, or non-finite value on positive-only buckets (`o2_compile_time`, `compiler_size`, `o2_emitted_size`, `peak_rss`), negative/non-numeric value on `gc_alloc`, or empty/whitespace `workload_sha` fails closed with exit `2`.
