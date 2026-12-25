# Performance and Benchmarks

Read the [root rules](../../AGENTS.md) and [optimization playbook](../agents/perf.md). Start with real applications, libraries and self-hosting, then microbenchmarks and AWFY.

## Beat Every Matched Baseline

- Target `#1` for every latency, throughput, compile, reload, memory and stripped-size row. The maturity gate is 100% wins or measured ceilings. Never drop losses, weaken rivals, skip safety checks or conflate a faster subset with the full workload. Mark unresolved rows **Active WIP (optimization in progress)**.
- Run `-O2 --check-only --opt-notes --json --opt-notes-fn <fn>` first. Inspect AIR, MIR, emitted instructions and counters next. Fix algorithms, boxing, spills, inlining, bounds checks and vectorization at the general-purpose level. Never recognize a benchmark or patch it with special-case assembly.
- Put `;; @opt-hot` immediately above critical definitions or select them with `--opt-notes-fn`. Gate fixed kernels in the owning suite with `-O2 --check-only --fail-on-opt-fallback` (exit 2 on fallback, no outputs published).
- **Cross-target backend parity:** mirror general intrinsics, peepholes and native lowering on x86-64, AArch64 NEON and Wasm32 SIMD128 together or track an immediate parity change. Test execution and emitted instructions on all three. Follow [translation validation](../agents/tv-for-optimizers.md).
- Stop only at a language requirement or hardware/OS limit. Show the exact cost in disassembly or counters and explain why no general pass can remove it. Focus on core compiler, systems, data, network, media, browser, OS and ML workloads. Pause niche scientific library tuning.

## Price a Regression Before Accepting It

Use `make score-tradeoff` and the [Rational Tradeoff Framework](../tradeoff-framework.md) for every non-Pareto change:

1. Exhaust Pareto wins. Separate profiles, gate expensive passes and eliminate redundant work before pricing a cost.
2. Preserve correctness, verification, determinism, Big-O, protected ceilings and existing leads. Never buy `-O2` speed with `-O0`/`-O1` compile time or `-Os`, mobile, Wasm32 or `hello_*` footprint.
3. Score additive log ratios against each profile's hurdles and caps. Require normalized return of at least 1.00 after weighting scope and debt. Quantify `-O2` speed versus size against `-Os`.
4. Track cumulative drift from effective best across all five debt buckets. At 6% double hurdles until below 2%. Escalate worsening drift reaching 8%.
5. Tier A automatic acceptance requires at least 1.50 normalized return and low debt. Tier B requires three reviewers and `Tradeoff-Rationale:`. Tier C requires scoped `Maintainer-Approval:`. Never waive absolute limits. Include the required `Tradeoff:` and applicable policy, exemption or reconciliation trailers. Scoring never replaces code review.

Compiler self-size ranks below compile and runtime speed. Its [narrow rebaseline policy](compiler.md) never covers emitted user binaries. Enforce strict `+0` budget raises for size-sensitive profiles. Report code, runtime, UI chrome and icons only. Separate demo photos, media and seed data from APK, IPA, Wasm and OS sizes. Compare native binaries to native binaries, not VM bytecode.

## Score the Actual Workload

- [Rattle](../../bench/rattle/README.md): score pure (no `asm fn`) and `asm fn` (AVX2 and AVX-512) side by side in results JSON, README and SVGs. Chase both. The faster arm sets overall status. Use `#1 vs pure Rattle (asm fn floor)` only after exhausting portable SIMD and proving the instruction floor.
- [AlienWeb on AlienOS](../../bench/alien_os/uk_web/README.md): beat Linux AlienWeb across equal reserved core budgets, workloads and cold starts. Run ordinary `.aln` handlers with runtime and GC over AlienOS PAL, TCP/IP and virtio-net in KVM. Keep Typed Alien-S servers separate. Profile OS, drivers and runtime until ahead or a measured hardware or virtualization limit.
- [Native Alien-ML](../agents/ml-gpu.md) only for training, serving, kernels and collectives. No Python, PyTorch, ATen or `torch.compile` interop. Use external stacks only for matched comparisons and numerical parity. Target and benchmark both A100 (`sm_80`) and H100 (`sm_90a`) on authorized hardware, plus Blackwell (B200 or B300) when available. Report missing runs explicitly.

## Keep Evidence Current

- Add each `bench/<suite>/` to the sorted [coverage manifest](../../bench/perf_guard/coverage_manifest.sexp) exactly once. Run `make check-perf-guard-coverage` to check the binding, not just the name. Missing, duplicate and stale entries fail. New suites have [three options](../../bench/perf_guard/README.md#benchmark-coverage-gate-make-check-perf-guard-coverage):
  - Use `catalog` when the guard builds a source in the suite. Identify that tracked source and its budgeted workload. A line count alone is not coverage.
  - Otherwise use `history` for a validated time series or `stdlib-rollup` for a measured suite in the standard library summary. A skipped suite does not qualify.
  - For example, `multicore` uses history. `aarch64` uses a compiled target for size; its native speed measurements still require Arm hardware.
- Distinguish the [configured size tolerances](../../bench/perf_guard/budgets.json) from permission to raise a budget. The per-change gate is tighter than the cumulative default:
  - `size_loc`: 5% per change, 10% cumulative for tracked Alien source lines, including `.aln` and `.als`.
  - `size`: 2% per change, 5% cumulative for emitted binaries, sections and templates.
  - `size_non_aln`: 0.2% per change, 2% cumulative before absolute limits. Keep convertible non-Alien code at zero net growth. Absolute limits override percentages; ratchet savings down.

- On every win rerun the owning suite quietly with matched inputs, threads and warmups. Commit fresh `bench/**/results*.json`, regenerated charts, guides and coordinated README updates together. Never edit generated blocks manually. Ratchet gains with `make check-perf-guard RATCHET=1`. Never widen tolerance or drop a metric to pass.
- Maintain append-only, commit-indexed [history](../../bench/history/README.md) in `bench/history/*.jsonl`. Record on benchmark refresh and performance sweeps. Compare both the previous snapshot and historical best on matched hosts. Update trend charts. Flag any lost lead immediately. Bisect and assign fixes for strict size, memory and allocation rows at 3% (single step or versus all-time best) and for relaxed rows at 5% single step or 8% versus all-time best.
