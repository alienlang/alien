# Alien Longitudinal Benchmark History Ledger

Append-only, commit-indexed JSONL benchmark time series and automated regression detection for Alien, implemented in Pure Alien ([`tools/scripts/bench_history.aln`](../../tools/scripts/bench_history.aln)).

## Commands

- **Backfill from git history:**
  - `./build/alien-run --lib-dir lib tools/scripts/bench_history.aln --backfill [--root <dir>] [--force]`
  - Acquires `bench/history/.bench_history.lock`, walks git history chronologically (`git log --diff-filter=AMCR --reverse`) using batched `git cat-file --batch` reads, sorts all three ledgers stably by `(ts_utc, git_log_index)`, deduplicates consecutive identical metric snapshots (never dropping rows carrying non-empty `policy_resets`), records `policy_resets` on `budgets_backfill` rows only for metrics with a newly added `raises[]` entry whose ceiling value matches the actual current value in `budgets.json`, preserves existing `live_run` rows in `perf_guard.jsonl` (unless `--force`), and writes all three JSONL ledgers.
  - Fails closed (exit `2`, leaving existing ledgers untouched) if `--root` is not a valid git repository, `git log` or `git cat-file` fails/returns missing blobs, an existing ledger fails full Schema v1 validation (unless `--force`), the repository is shallow (unless `--force`), or the backfill would shrink a non-empty existing ledger (unless `--force`).
- **Record current `HEAD` snapshots (idempotent append-only):**
  - `make record-bench-history` (runs `./build/alien-run --lib-dir lib tools/scripts/bench_history.aln --record [--root <dir>] [--allow-dirty] [--perf-guard-json <path>]`)
  - Verifies `--root` is a valid git repository with a 40-hex `HEAD` first (exit `2` otherwise), acquires an exclusive lockfile (`bench/history/.bench_history.lock` via `O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW`), and refuses uncommitted changes in tracked `bench/` JSON files by default (exit `2`) unless `--allow-dirty` is passed (which marks newly appended records with `"dirty": true`).
  - Performs a linear `O(N)` read/dedup scan over existing ledgers (enforcing non-decreasing `ts_utc` and skipping duplicate `(commit, suite)` / `(source, commit)` rows or unchanged metric payloads), followed by an `O(1)` append-only `fd-open(..., O_RDWR|O_CREAT|O_APPEND|O_NOFOLLOW)` write (prepending `\n` if a non-empty ledger lacks a trailing LF) without rewriting prior historical bytes.
  - Pass `--perf-guard-json <path>` to ingest a live `alien-perf-guard-report/v2` (`rows[]`) run with `"source": "live_run"` instead of reading `bench/perf_guard/budgets.json` (`"source": "budgets_backfill"`). Fails closed (exit `2`) if `--perf-guard-json` is not a valid `alien-perf-guard-report/v2` document or yields `0` metrics.
- **Check for regressions:**
  - `make check-bench-regressions` (runs `./build/alien-run --lib-dir lib tools/scripts/bench_history.aln --check`)
  - Optional flags: `--json` (structured RFC 8259 output), `--strict` / `--fail-on-best-drift` / `--check-all-time` (also exit non-zero on open all-time-best drifts), `--report-only` (always exit `0` after printing the full report).
- **Print full historical trajectory and regression log:**
  - `./build/alien-run --lib-dir lib tools/scripts/bench_history.aln --summary [--root <dir>]`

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
  - `suite`: `"awfy"`, `"stdlib"`, `"acr"`, or `"rattle"`.
  - `subject`: sanitized single-line commit subject.
  - **`awfy`:** `geomean_vs_clang`, `geomean_vs_cpp`, `geomean_vs_gcc` (when present), `geomean_vs_rust`, `geomean_vs_go`, `geomean_vs_node`, `geomean_vs_bun`, `geomean_vs_ocaml`, `wins_vs_clang`, `wins_vs_cpp`, `wins_vs_rust`, `total`, and `per_bench` (map of benchmark name to speedup ratio vs Clang). Running `best` / `delta_*` keys: `geomean_vs_clang`, `geomean_vs_rust`.
  - **`stdlib`:** `suites_count`, `suites_wins`, `suites_total`, `workloads_wins`, `workloads_total`, `geomean_vs_best_native`, `geomean_vs_c`, `geomean_vs_rust`, `geomean_vs_go`, `geomean_vs_node`, `geomean_vs_python`. Running `best` / `delta_*` keys: `geomean_vs_best_native`, `geomean_vs_c`, `geomean_vs_rust`.
  - **`acr`:** `alien_vs_go`, `alien_vs_erl`, `alien_vs_c` (geometric means across comparable workloads), `wins`, `total`, and `workloads` (`pingpong_ns`, `ring_ns`, `fanout_ms`, `fanout_kb_per_actor`, `churn_us`, `http_ka_rps`, `http_ka_varied_rps`). Running `best` / `delta_*` keys: `alien_vs_go`, `alien_vs_erl`.
  - **`rattle`:** `awfy_geomean_vs_rattle`, `awfy_geomean_vs_gcc`, `awfy_geomean_vs_clang`, `awfy_geomean_vs_rust`, `wins`, `ties`, `losses`, `total`, `self_compile_ratio` (`rattle_stage5_s / alien_stage3_s`), `alien_stage3_s`, `rattle_stage5_s`. Running `best` / `delta_*` keys: `awfy_geomean_vs_rattle`, `self_compile_ratio`.

### 3. [`perf_guard.jsonl`](perf_guard.jsonl)

- **Source:** [`bench/perf_guard/budgets.json`](../perf_guard/budgets.json) (`"source": "budgets_backfill"`) and live Perf-Guard runs via `--perf-guard-json <path>` (`"source": "live_run"`).
- **Additional fields:**
  - `source`: `"budgets_backfill"` or `"live_run"`.
  - `host_full`: raw profile `host` string from `budgets.json` (preferring the AMD EPYC-Genoa profile when multiple profiles exist).
  - `compile_insns`: dynamically extracted map of all `compile.<stem>.insns` keys (including `hello_o0_x64`, `deltablue_o0_x64`, `symbolic_lisp_*`, `stage2_self`, etc.).
  - `compile_wall_us`: dynamically extracted map of all `compile.<stem>.wall_us` keys.
  - `sizes`: dynamically extracted map of all `size.*.{bytes,loc,text,tu_bytes}` keys (preserving `0` values for zero-capped metrics such as `size.tests_non_aln.loc`).
  - `mem`: dynamically extracted map of all `mem.*.{max_rss_kb,peak_hwm_kb}` keys (including `mem.media_os_a64.max_rss_kb`).
  - `runtime_insns`: dynamically extracted map of all `runtime.*.insns` / `run.*.insns` keys.
  - `alloc_bytes`: dynamically extracted map of all `mem.*.alloc_bytes` / `alloc.*.bytes` keys.
  - `policy_resets`: optional list of metric IDs on `budgets_backfill` rows with a newly added `raises[]` entry (order-independent per-entry set diff) whose ceiling value matches the actual current metric value in `budgets.json`; resets the metric's `budgets_backfill` baseline and running `best` without affecting `live_run` series (which never honor `policy_resets`). `live_run` and `budgets_backfill` are checked and summarized as separate series (`perf_guard:live_run` vs `perf_guard:budgets_backfill`): `perf_guard:live_run` gates both single-step regressions (`new_step`) and all-time-best drifts (`open_best`), while `perf_guard:budgets_backfill` gates single-step regressions (`new_step`) on unapproved ceiling jumps and treats pre-existing historical `budgets_backfill` all-time-best ceiling diffs as non-gating informational ceiling history.
  - Running `best` / `delta_*` keys: `mini_o1_x64_insns`, `mini_o2_x64_insns`, `deltablue_o2_x64_insns`, `richards_o2_x64_insns`, `stage2_self_insns`, `compiler_bytes`.

## Regression Policy & Exit Codes

`bench_history.aln --check` evaluates the latest snapshot in every series against both its immediate predecessor (`new_step_regressions`) and its historical all-time best (`open_all_time_drifts`) using unrounded full-precision IEEE-754 `f64` math (rounding only for display formatting):

- **Host-profile awareness:** Performance timings, instruction counts, and RSS compare within matching `host_profile` cohorts, emitting an explicit `host_profile_changes` notice when a series moves across CPUs instead of false-alarming on raw hardware differences. Host-independent binary sizes compare across all snapshots, and `#1` rival-ratio flips are evaluated independently across immediate predecessors even when a same-host P1 also occurs.
- **`P0` severity:**
  - Any `#1` rival-ratio metric (including individual AWFY `per_bench` benchmarks) flipping from `>= 1.0` to `< 1.0` (trailing a rival, enforced both within-host and cross-host).
  - Any `>= 10.0%` regression on a headline metric or a fast-dev `-O0` / `-O1` compile metric (`alien_o1_ms`, `o1_vs_go_ratio`, `*_o0_*`, `*_o1_*`).
- **`P1` severity:**
  - Strict 3% size/RSS policy (single-step and cumulative vs all-time best): `-Os` (`_os_`/`_os.`), non-`-O2` mobile (`*_a64`), Wasm32 (`*_wasm32`), `size.app_*`, `size.hello_*`, `size.tests_non_aln.loc` (including `0 -> >0` zero-cap breaches), `mem.*`, and `alloc.*`.
  - Relaxed 5% single-step / 8% all-time-best policy: compiler-host `size.compiler.*`, `size.src.loc`, `size.lib.loc`, `size.rt_templates.bytes`, `-O2` speed binaries (`*_o2_*`), and all other performance/ratio metrics.
- **Exit status:**
  - Default (`--check`): exits `1` when any `P0` or `P1` finding appears in `new_step_regressions`, and `0` otherwise (still printing all `open_all_time_drifts` for visibility).
  - Strict (`--check --strict` or `--check --fail-on-best-drift` / `--check --check-all-time`): exits `1` when any `P0` or `P1` finding appears in either `new_step_regressions` or `open_all_time_drifts`.
  - Non-gating (`--check --report-only`): prints the complete report (or `--json` payload) and exits `0`.
  - Fail-closed (`2`): invalid CLI flags, missing `--root`, missing/empty/corrupt required ledger, Schema v1 violation, dirty working tree on `--record` without `--allow-dirty`, or non-git/shallow/shrinking `--backfill`.
