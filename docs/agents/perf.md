# Performance, Benchmarking & Optimization Playbook

Read [`AGENTS.md`](../../AGENTS.md) for universal invariants, then follow this playbook for any runtime, stdlib, compiler-optimization, or benchmark workstream.

## 1. The `#1` Performance Mandate & Proven-Ceiling Discipline

- **Aim for `#1` on Every Benchmark:** Every compiler, runtime, standard-library, and pillar metric (latency, throughput, compile/hot-reload time, peak RSS/VRAM, and stripped binary size) targets `#1` against every matched baseline (C/C++/Rust/Go/Erlang/Python/JS, PyTorch/vLLM/SGLang, PostgreSQL/SQLite/DuckDB, OpenSSL, JUCE/WebRTC, Chromium/WebKit, Flutter/React Native). Never settle for "close enough" or uninvestigated losses.
- **Zero Compiler-Gap Tolerance:** Never leave Alien trailing a baseline because of a missing AIR/MIR pass, register-allocation spill, calling-convention boxing, inlining limit, bounds-check gap, or backend lowering gap. The ONLY acceptable reason to trail an unsafe baseline is a **disassembly- or hardware-counter-proven language-design cost** (immutability, GC/write barrier, unprovable safety check) or **hardware/OS physical ceiling** (HBM/PCIe bandwidth, hardware ISA throughput, kernel syscall floor). Demonstrate via disassembly and measured counters why no general-purpose compiler pass can remove the cost, record the exact measured ceiling in the benchmark report, and never game benchmarks by weakening baselines, skipping verification or safety invariants, or dropping losing rows.
- **Never Hide Losses; Label Unclosed Gaps Honestly:** Never drop losing benchmark rows or weaken baselines. Mark every unclosed trailing row **`Active WIP (optimization in progress)`** until closed or proven at a physical/language ceiling; reserve permanent ceiling/tradeoff phrasing strictly for counter- and disassembly-proven ceilings.

## 2. Step-1 Triage: `--opt-notes` & Fail-Closed Hot-Kernel Gates

Always diagnose slow or trailing `-O2` kernels with `--opt-notes` BEFORE manually reading raw AIR/MIR or disassembly ([`docs/ALIEN-OPT-NOTES-DESIGN.md`](../ALIEN-OPT-NOTES-DESIGN.md)):

```bash
# Inspect structured bailouts across all 8 -O2 passes (0 B binary overhead)
build/alien --lib-dir lib --file <entry.aln> -O2 --check-only \
  --opt-notes --json --opt-notes-fn <fn>

# Filter to specific passes: sroa,ipa,licm,loop_vec,loop_slp,bw,pwf,wide_simd
build/alien --lib-dir lib --file <entry.aln> -O2 --check-only \
  --opt-notes --opt-notes-pass loop_vec,loop_slp,sroa --opt-notes-fn <fn>
```

- **Lock In Every Fixed Hot Kernel:** Annotate critical functions with `;; @opt-hot` (immediately above `def`/`def-`/`defun`/`defun-local`) or target them via `--opt-notes-fn`, and enforce `-O2 --check-only --fail-on-opt-fallback` (exit code `2`; staged build outputs are discarded, so nothing is published) in [`tests/opt_notes_hot_kernels_test.aln`](../../tests/opt_notes_hot_kernels_test.aln) or the owning package suite (`tests/run_pkg_test.aln`).

## 3. Landed `-O2` Vectorization & Alias Promotion Capabilities

- **Overlapping-Lap Vector Tails (`-O2`, [`docs/ALIEN-VEC-TAILS-ALIAS-DESIGN.md`](../ALIEN-VEC-TAILS-ALIAS-DESIGN.md)):** [`src/xa_air_opt_vec_alias.aln`](../../src/xa_air_opt_vec_alias.aln) replaces scalar remainder loops with 1-shot overlapping vector tails (`_vt`/`_vtb`) on eligible guarded write-only elementwise `map` and single-latch `slp` loops across x86-64 (SSE2/AVX2/AVX-512), AArch64 NEON, and Wasm32 SIMD128 (map overlap tails exclude Wasm `f32`/`f64`, fused ops, and other ineligible forms). Triage loop-vectorization bailouts with `--opt-notes`, then inspect emitted AIR-L (`--emit-air-l`) or target disassembly to confirm an overlap tail was emitted.
- **Alias-Guarded Cell Register Promotion (`-O2`, [`docs/ALIEN-VEC-TAILS-ALIAS-DESIGN.md`](../ALIEN-VEC-TAILS-ALIAS-DESIGN.md)):** Eligible counted loops over packed typed vectors (`f64-vec`, `f32-vec`, `i64-vec`, `i32-vec`, `u8-vec`) emit runtime pointer-disjointness versioning (`cp_dj`/`_cpw`/`lv-cp-fh`), promoting read-only invariant cells (Mode RO, unlocking SIMD vectorization and overlap tails) and mutable loop-carried accumulators (Mode RMW, writing back once per logical exit edge). Write clean typed loops over packed vectors so the pass fires without manual scalar hoisting.
- **Approved Design (Not Yet Implemented on `main`): Proof-Safe PGO ([`docs/ALIEN-PGO-DESIGN.md`](../ALIEN-PGO-DESIGN.md)):** Specifies the planned fail-closed `ALNPGO1` text profile & `alien --profile-json` ingestion (`--pgo-profile`, `--pgo-emit-marks`, `--pgo-anchor`, `tools/scripts/alien-pgo-profile.aln`, the design calls for adding and wiring `tests/pgo_profile_test.aln` into `tools/xa_run_tests.aln`). Proposed CLI flags and tools are NOT yet shipped on `main`; when implementing or integrating PGO, preserve its strict invariants: immutable `cmod` slot 13 sidecar (zero mutation of `air-fn-attrs`/`air-blk-attrs`/`mfn`), fail-closed input with zero output publication, byte-identical inactive builds (`0 B` delta), and explicit v1 exclusion from `--verify-compile`.

## 4. Reuse High-Throughput Pure Primitives First

Before writing custom hot parsers, hash tables, or math loops, reuse Alien's verified cross-target building blocks:

- **SIMD16 SwissTable Probing:** [`lib/swiss_map.aln`](../../lib/swiss_map.aln) and inline `u8-vec-eq16-mask` / `u8-vec-msb16-mask` across x86-64, AArch64 NEON, and Wasm32 SIMD128.
- **Correctly Rounded Pure `f32` Math:** [`lib/f32_math.aln`](../../lib/f32_math.aln) and inline `f64->f32-bits` / `f32-bits->f64` bit casts.
- **10 Lean-Verified Checked Wire Codecs:** `lib/{wasm,hpack,dns,ws,asn1,quic,tls13,http2,cbor,proto}_checked.aln` plus any newly landed `lib/*_checked.aln` (preferring allocation-free APIs such as `-into` where provided at untrusted boundaries), plus [`lib/codec_emit.aln`](../../lib/codec_emit.aln) (`make verify-codec`) for checked span helpers and heuristic-vs-checked-emitter splits.
- **Zero-GC Core Idioms:** Mark module-private helpers `def-` (closed-world unboxed `f64` calls, inter-procedural BCE, DCE), use affine `!T` unique containers (`!vec`, `!map`, `!i64-vec`, `!f64-vec`) for in-place FBIP updates, `(with-arena ...)` for short-lived parse/transform allocations, zero-alloc `slice`/`bytes-*`/`string-eq-at`, and pure `par-let`/`pmap-vec`/`pfold` for multicore scaling.
- **General-Purpose Passes & Cross-Target Parity:** Always land general-purpose IR/AIR/RA/BCE/LICM/SIMD optimizations rather than benchmark-specific hacks, and mirror new general-purpose backend lowerings across `x86-64`, `AArch64 NEON`, and `Wasm32 SIMD128`.

## 5. Tradeoff Framework & Live Perf-Guard Gates

- **Rational Non-Pareto Tradeoff Policy ([`docs/TRADEOFF-FRAMEWORK.md`](../TRADEOFF-FRAMEWORK.md)):** Apply the approved Wave 1 five-layer policy manually to every non-Pareto change: clear Layer 1 Pareto purification first (eliminate all `O(N^2)` compiler walks, redundant CFG/HAMT rebuilds, ungated prescans, and avoidable allocations), respect Layer 2 non-negotiable red lines, satisfy Layer 3's material runtime-win floor, and avoid boiling-frog drift. Automated Layer 4 Debt Bank scoring (`bench/perf_guard/tradeoff.json`) is a planned Wave 2 deliverable and is not yet live in `bench/perf_guard/`.
- **Live Perf-Guard Gates ([`bench/perf_guard/README.md`](../../bench/perf_guard/README.md), [`tools/scripts/check_perf_guard.aln`](../../tools/scripts/check_perf_guard.aln)):**
  - Run `make check-perf-guard-quick` before pushing any `src/`, `tools/`, `lib/`, or runtime change; run full `make check-perf-guard` before landing compiler, optimizer, backend, runtime, or stdlib hot-path changes. A non-zero exit blocks pushing like a failing test.
  - Lead perf reports and ratchet commits with real-world application/library rows (AlienPic, AlienBrowser, AlienDB, AlienWeb, media, crypto, ML, self-hosted compiler), then microbenchmarks and AWFY.
  - Default ceilings: compile instructions `<= +5%`, runtime instructions `<= +3%`, binary/code/source sizes `<= +2%`, memory/RSS/GC allocation `<= +5%`; zero-tolerance invariants (`0` violations): no W+X segments, no executable stack, fully static outputs, `src/*.aln <= 3,000` LOC, and byte-identical Stage-2 == Stage-3 fixed point.
  - Enforced non-`.aln` & compile ratchets: `abs_limit_bytes = 1` on `size.ext_ml_{h,cu,c}.loc`, strict `+0` (`abs_limit_bytes = 0`) on `size.tools_non_aln.loc` (`tools/**/*.{py,sh,c,h,js,mjs,cjs,ts,mts,cts,cpp,cc,hpp}`) and `size.tests_non_aln.loc`, downward-only `size.ext_{ml.tu_bytes,touch.loc,db_mobile.loc,ml_mobile.loc,other.loc}` and `compile.*` budgets.
  - Whenever your change makes anything faster or smaller, run `make check-perf-guard RATCHET=1` and commit the tightened `bench/perf_guard/budgets.json` in the same commit. Raise a budget only by hand in a reviewed commit naming the metric, measured cost, and justification; never widen `tolerance_bp`, delete a metric, or change a guard workload without re-baselining it in the same commit. Gate self-tests, debug tables, and target-specific passes out of `hello -O1`.

## 6. Rigorous Benchmark Fairness & Mandatory Same-Commit Refresh

- **Clean Measurement Protocol:** Measure on a quiet host (`uptime` well below core count), pin single-core runs with `taskset -c <core>`, run warmup iterations, interleave arms (`A,B / B,A`), record cold and warm timings plus peak RSS and stripped binary size, verify exact bit-for-bit or documented numerical parity across every arm, and score pure vs `asm`/SIMD modes side by side where applicable.
- **Required Pre-Push Benchmark Matrix:** Whenever landing compiler, runtime, optimizer, ACR concurrency, Alien-ML, or benchmark performance changes (or modifying `bench/mini_alien.*`, `bench/acr/conc_bench/*`, or `bench/ml/*`), run ALL THREE core suites before committing and pushing (plus `make verify` whenever verification/Lean metrics change, and the owning `bench/<pillar>/` suite for pillar perf wins):
  - `make bench` (full 7-language Mini-Alien run including `node`)
  - `./bench/acr/conc_bench/run_conc_bench.sh` (6-language ACR concurrency including `node`, writing canonical `bench/acr/conc_bench/results.json`)
  - `./bench/ml/run_bench.aln --threads 8 --iters 20 --warmup 5 --out-json bench/ml/results.json --with-infer` (matched 8-thread CPU baselines)
- **Automatic Doc/SVG Sync (`UPDATE_BENCH_DOCS`):** `./tools/scripts/update-bench-docs.aln` runs automatically when `UPDATE_BENCH_DOCS` is effectively `1` (default) after a full `make bench` run, after `./bench/acr/conc_bench/run_conc_bench.sh` when `node` ran and wrote canonical `bench/acr/conc_bench/results.json`, and after `make verify`; `./bench/ml/run_bench.aln` runs it whenever `UPDATE_BENCH_DOCS` is not `0` and `--out-json` succeeds at `<repo>/bench/ml/results.json` (printing a skip message otherwise). Never hand-edit `<!-- BENCH:*:START/END -->` blocks or generated SVGs; commit the fresh `bench/**/results*.json`, regenerated SVGs (`make update-bench-docs` + `./tools/scripts/update-bench-docs.aln --check`), and synced companion prose (`docs/benchmarks.md`, `docs/concurrency-guide.md`, `docs/ACR.md`, owning `docs/*-GUIDE.md`, `bench/*/README.md`) in the **same commit or PR**, routing human-written `README.md` headline and body prose updates through the documentation maintainer.
