# Overlapping-Lap Vector Tails, Alias-Guarded Cell Register Promotion, and Heuristic-vs-Checked-Emitter Verification Split

Status: approved and implemented (unanimous 3-reviewer design review `APPROVE`, `0C / 0H / 0M` on v6; single-source `-O1`/`-O2 --strict-types` [`lib/algorithms_mods/codec_emit.aln`](../../../lib/algorithms_mods/codec_emit.aln) compiled with full byte-for-byte `lz4/block-decompress` round-trip at 8 MiB AND all 22 roots extracted via `--expand-macros` + `alien-lean` and kernel-checked on pinned Lean 4.36.0: `EXTRACT_RC=0`, `LEAN_436_RC=0`, 0 errors, 0 warnings, 0 `sorryAx`).

*Attribution: the three clean-room patterns (overlapping-lap vector tails, alias-guarded cell register promotion, heuristic-vs-checked-emitter proof split) were inspired by `anthropics/rattle` (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0); all Alien code, AIR transformations, libraries, tests, and Lean 4 proofs are 100% clean-room with zero copied source.*

## Revision History (v5 to v6)

- v6 folds all review fixes into the normative text: single-source extraction + byte-for-byte round-trip spike (`-O1 --strict-types`, `--expand-macros --lib-dir lib`; Section 5.2), affine writers and the atomic Zstd transition replacing unguarded `zstd-step-r1/r2/r3` steppers (Section 5.2), the authoritative mutant list (`M1` through `M14`, Section 5.3), the `v.fma` overlap exclusion (Section 3.2), and the `xa-be-a64-fq-pre-id` return contract (Section 3.4).

## 1. Executive Summary & Goals

General-purpose, size-disciplined improvements to the AIR-L loop optimizer, SIMD backends (x86-64 SSE2/AVX2/AVX-512, AArch64 NEON, `wasm32` SIMD128), and opt-in codec verification:

- **Pillar 1 (Section 3):** for idempotent write-only elementwise loops (Path 1A `map`, Path 1B direct-IV single-latch `slp`, both excluding `v.fma`) with `N >= W`, replace the scalar remainder (`N % W` elements) with one overlapping final vector lap over `[L - W*S, L)`, keeping the 2-block hot loop (`vhdr_W -> vbody_W -> vhdr_W`) unchanged.
- **Pillar 2 (Section 4):** version call/safepoint/trap-free mode-0 counted loops over packed typed vectors behind `val_bits(a) != val_bits(b)` disjointness, full-span bounds, and untagged writability guards; Mode RO hoists invariant read-only cells, Mode RMW keeps mutable cells in registers and writes back once per logical exit edge.
- **Pillar 3 (Section 5):** a pure (`--caps none --strict-types`) affine `!u8-vec` LZ4 emitter and Zstd stepper (`lib/algorithms_mods/codec_emit.aln`, [`bench/verify/codec/`](../../../bench/verify/codec/)) whose **22-root** core extracts to typed Lean 4 (zero `[AValModel]` fallbacks), separating unproved `i32-vec` plan heuristics from a proved emitter: `lz4WireDecode(checked_emit_lz4_u8(src, plan, n_toks)) = some src` for every `src` within the 66,844,990-byte LZ4 block input cap and every `plan`.

### Non-Goals & Strict Invariants

- **Zero AIR Opcode Growth:** only existing AIR-L instructions (`v.load`, `v.store`, `v.broadcast`, `v.zeroupper`, `l.add`, `l.sub`, `l.sub.ovf`, `l.add.ovf`, `l.shl`, `l.sar`, `l.lt`, `l.le`, `l.ge`, `l.gt`, `l.ne`, `l.eq`, `l.and`, `l.or`, `l.select`, `l.val.bits`, `l.fix.word`, `l.cvt.f32.f64`, `l.cpu.has`, `l.load`, `l.store`, `l.loadx`, `l.storex`, `call.rt`), verified by [`src/air/xa_air_verify.aln`](../../../src/air/xa_air_verify.aln).
- **Budget & Size Discipline:** neutral or better user code size (`ninsts(vbody_W) <= 16`; tight Pillar 2 loop/size/trip budgets); `0` Perf-Guard failures and `0` budget raises in [`bench/perf_guard/budgets.json`](../../../bench/perf_guard/budgets.json) (`compile_insns`, `size.compiler.bytes`, `size.compiler.text`, `size.src.loc`); `src/*.aln` files `<= 3,000` LOC, functions `<= 150` LOC (target `<= 80-100`); final numbers are measured in Wave 2/4.
- **Stage-0 & Cross-Target Parity:** Stage-0 compiler code (`def`, `let`/`let*`, `cond`, `if`, `->>`, zero non-tail self-recursion, `xa-` namespace); `NO_CACHE=1` byte-for-byte Stage-2 == Stage-3; `-O1 == -O2 == GC64K` value and trap parity on x86-64, AArch64, `wasm32` (SIMD128 and `--wasm-no-simd`); full ACR (`--acr`) preemption and revocation safety.
- **Out of scope:** raw `ptr` alias-guarded promotion (needs privileged-module scoping or a verified `(cap ffi)` `l.ptr.to.i64` design plus unsigned 64-bit pointer-interval proofs); overlap for any Section 3.1 exclusion (incl. `v.fma`, Section 3.2); Zstd windows above `2^30` bytes (`1 GiB`) and external dictionary repeat-offset history.

## 2. Architecture & Compiler Pipeline Placement

### 2.1 AIR-L Loop Pipeline Order

`-O2` order inside `xa-air-opt-loop-phases-on`:

1. Nested fact propagation (`xa-air-opt-loop-prop-facts-fx`).
2. Counted-loop affine BCE + writability hoisting (`bce`), then `xa-air-opt-l-fn-core` and `xa-word-l-bce-sar-fn` if `bce` changed the function.
3. **NEW: early `f64` accumulator unboxing + `cell-prom`**, gated on `(not (or sz-p no-vec (xa-air-opt-licm-tag-p attrs "wasm-compact") (xa-air-opt-licm-tag-p attrs "acr-preempt")))` (explicit, never inherited):
   - `xa-air-opt-lv-unbox-f64-fn` runs once (records `"ubx"` in `done` so `xa-air-opt-loop-vec-phase` skips it); on change run `xa-air-opt-l-fn-core`, `ubx-cnt` = `1`. Both `--pwf` unboxed and polymorphic boxed-`f64` loops are `l.alloc`-free before `cell-prom`, and unboxing-only rewrites are NEVER discarded by `xa-air-opt-loop-fn`.
   - `xa-air-opt-cp-phase` with its own `cp-cnt` and fresh `fx = (xa-air-opt-loop-fcx fn)` whenever `fn` changed; `cp-cnt > 0` runs `xa-air-opt-l-fn-core`. `ubx-cnt` + `cp-cnt` add to the phase change count WITHOUT setting `vd` (no rewrite discarded, `mbce` not suppressed).
4. SIMD vectorization (`xa-air-opt-loop-vec-phase-all-on`, skipped when `no-vec`) with **Overlapping-Lap Vector Tails** on eligible Path 1A/1B loops, then `xa-air-opt-l-fn-core` when `vd`.
5. `mbce` (skipped when `vd`), `wbce` (skipping `lv-wfh`, `lv-bce-fh`, `lv-cp-fh`), `lsr`, `unroll` (skipped when `wasm-compact`).

### 2.2 Module Layout & File-Size Headroom

- All touched files stay `<= 3,000` LOC (`src/xa_air_opt_vec_alias.aln` 2,993, `src/air/opt/xa_air_opt_loop_vec.aln` 2,992, `src/air/opt/xa_air_opt_loop_slp.aln` 2,990, `src/air/opt/xa_air_opt_r6.aln` 2,999, `src/air/opt/xa_air_opt_loop.aln` 2,995, `src/comp/types/xa_comp_rec.aln` 2,987, `src/be/a64/xa_be_a64_api_a.aln` 2,982, `src/be/a64/xa_be_a64_api_b.aln` 2,690).
- **New [`src/xa_air_opt_vec_alias.aln`](../../../src/xa_air_opt_vec_alias.aln):** overlap predicates and 1-block tail builders (`xa-air-opt-lv-ovl-*`, shared by Path 1A/1B); cell promotion analysis, allowlist, retained-access span checker, guard builder, exit write-back cloning, phase driver (`xa-air-opt-cp-*`).
- **Hooks:** [`src/air/opt/xa_air_opt_loop_vec.aln`](../../../src/air/opt/xa_air_opt_loop_vec.aln) (2,999 LOC): `xa-air-opt-lv-emit-map-w2`, `xa-air-opt-lv-emit-map-dual` (`chk256` before `pre_256`, pass `ml`). [`src/air/opt/xa_air_opt_loop_slp.aln`](../../../src/air/opt/xa_air_opt_loop_slp.aln) (2,990 LOC): `xa-air-opt-lv-s-try`, `xa-air-opt-lv-u-d1`, `xa-air-opt-lv-u-arm`, `xa-air-opt-lv-u-build`, `xa-air-opt-lv-u-dual`.
  - [`src/air/opt/xa_air_opt_r6.aln`](../../../src/air/opt/xa_air_opt_r6.aln) (2,999 LOC): pass `ml` into `xa-air-opt-lv-map-avx512` AND `xa-air-opt-lv-u-avx512` so post-D1 `chk512` computes `lim_512 = ml - W512*S` via plain `l.sub` (`xa-air-opt-lv-ovl-sub`) with valid SSA dominance; hosts `xa-air-ptw-finish-wdisp` and `xa-air-ptw-rev-reach` (partial PTW `lv-wfh` cleanup).
  - [`src/air/opt/xa_air_opt_loop.aln`](../../../src/air/opt/xa_air_opt_loop.aln) (2,996 LOC): export `xa-air-opt-loop-lcssa`; `"lv-cp-fh"` in BCE/WBCE/domtree skip checks; `ubx + cell-prom` in `xa-air-opt-loop-phases-on`. [`src/air/opt/xa_air_opt_pwf.aln`](../../../src/air/opt/xa_air_opt_pwf.aln): `"lv-cp-fh"` alongside `"lv-wfh"` in `xa-air-pwf-versioned-p`.
  - [`src/be/a64/xa_be_a64_api_b.aln`](../../../src/be/a64/xa_be_a64_api_b.aln): `'overlap` 256-bit recognizer/rewriter and `xa-be-a64-fq-*`, dispatched from `xa-be-a64-w256-one-sel` and `xa-be-a64-w256-apply-cfg` in [`src/be/a64/xa_be_a64_api_a.aln`](../../../src/be/a64/xa_be_a64_api_a.aln).
- Sync `COMPILER_MODULES` in all six Phase-0-checked locations:
  - `Makefile`, [`tools/xa_cli.aln`](../../../tools/xa_cli.aln), [`tools/self_test/xa_st_core.aln`](../../../tools/self_test/xa_st_core.aln), [`tools/xa_run_tests.aln`](../../../tools/xa_run_tests.aln), [`tests/air/run_air_m5b_selftest.aln`](../../../tests/air/run_air_m5b_selftest.aln), [`tests/alien_s/run_alien_s_num_selftest.aln`](../../../tests/alien_s/run_alien_s_num_selftest.aln); verify with `./build/alien-test --only 0` and `./tools/scripts/sync-doc-links.aln --check`.

## 3. Pillar 1: Overlapping-Lap Vector Tails

### 3.1 Motivation & Scope Across Vectorizers

- Today vectorized loops exit `vhdr_W -> vbody_W -> vhdr_W` to scalar `H` for `N % W` elements (up to 63 bytes on AVX-512 `u8-vec`, 31 on AVX2, 15 on SSE2/NEON/`wasm32` SIMD128); in dual/triple-width maps with `W128 <= N < W256` on AVX2, `sel256` enters `vhdr256`, runs 0 iterations, pays `v.zeroupper`, and falls to scalar `H`, bypassing the 128-bit arm.
- One 1-shot overlapping-lap tail serves both write-only paths (no duplicated copy/fill matchers):
  - **Path 1A (Map Vectorizer):** `xa-air-opt-lv-emit-map-w2`, `xa-air-opt-lv-emit-map-dual`, `xa-air-opt-lv-map-avx512` for `'bin`, `'axpy`, `'mmt`, `'sh`, non-`'self` `'u8-sat`/`'u8-rng` (not `'fused` / `v.fma`).
  - **Path 1B (Direct-IV Single-Latch Write-Only SLP `s-try`):** `xa-air-opt-lv-s-try` -> `xa-air-opt-lv-u-build` / `xa-air-opt-lv-u-dual` / `xa-air-opt-lv-u-avx512`: `copy`, `fill`, widened `f32` copy (keeping SLP's `v.add x -0.0f` sNaN quieting), contiguous direct-IV multi-op maps without `v.fma`, at 128/256/512 bits.
- **Excluded (exact baseline scalar tail):** reductions (Families 1, 2, 4, 4b, 5), `'self` RMW maps, `'i32t`, `ovf-k != nil`, `'fused` (`v.fma` / `'fmsub`) and SLP plans with `v.fma`, `no-w2` (`i64` `v.mul`), two-latch unrolled `u-try`, SLP guarded stores (`need-g` / `imeta != nil` / `vbst != nil`), SLP shifted streams (`idx = i + c`, `c != 0`), multi-store groups to one SSA destination, bodies over 16 AIR instructions, potentially NaN-producing FP on `wasm32` (`"tgt-wasm"`).

### 3.2 Fail-Closed Eligibility Predicate (`xa-air-opt-lv-overlap-ok-p`)

An arm at width `W` is eligible **iff all hold**:

- **Original IV, unit stride, mode-0 strict `<`:** on the original record `iv0` (`xa-air-opt-loop-iv`, never only SLP's synthetic IV): `step = (vec-ref iv0 5)` is `8` if `pval` (`(vec-ref iv0 2)`) else `1`; `incl = nil`, `k = 0`, `eq = nil`. Direct (`i < n`, `iv[11] = nil`) and inverted base-case-first (`(if (fx>= i n) done ...)` / `(if (fx<= n i) done ...)`, `iv[11] = t`) loops both qualify.
- **Single write per element, write-only, disjoint:** at most **one store per destination per iteration** at `idx == i` (`c == 0`); destination bases `dst_a` MUST be distinct across store groups (reject `dst[i] = a[i]; dst[i + 1] = b[i]`) and MUST NOT be read (`'self` / `lds`). Dispatch MUST guard `(l.ne (l.val.bits dst_a) (l.val.bits src_j))` for every distinct source, plus pairwise `(l.ne (l.val.bits dst_a) (l.val.bits dst_b))` for multiple same-kind Path 1B destinations.
  - `rt_w1d_vec_writable` proves mutable storage (nursery or uniquely-owned old-gen/refcounted; `sandbox != 2`); with `dst_a != src_j` and single-threaded call/safepoint-free execution, rewriting lanes `[L/S - W, xv/S)` with identical values is unobservable (`src_j` = each distinct source).
- **Path 1B:** reject `need-g` (`imeta != nil` / `vbst != nil`; `vbody_W` is one unguarded block, no `v.movemask` exit); EVERY stream has zero constant offset (`idx == i`; reject `src[i + c]`, `c != 0`), so each footprint `[b0/S, ml/S)` is covered by D1/D2's `0 <= b0` and `(ml - 1)/S < len(v)`.
- **Tag alignment when `pval`:** `(b0 & 7) == 0` via the header IV `"fix"` fact, guarded in `xa-air-opt-lv-ovl-align-chks`; `dblk`/`D1` emit `(l.eq (l.and ml 7) 0)` and `(l.eq (l.and b0 7) 0)`.
  - Overflow-checked `lim_128 = ml - W128*S` (or `lim_256 = ml - 2*W128*S` with `m = 2` for `f64`/`i64` dual-width SLP, keeping `n = 1..3` in the BCE scalar loop and skipping `chk256` on AVX2/AArch64/Wasm32), `0 <= b0 <= lim`, `lim >= 0` (negative constant bounds prune arms); `0 <= b0 <= ml - m*W128*S` implies `ml >= W128*S >= 2 > 0`, so `chk256`/`chk512` compute `ml - W*S` with overflow-free plain `l.sub`.
- **Size & FP determinism:** `xa-air-v-ninsts(vbody_W) <= 16`; zero `ovf-k`, accumulators, `'i32t`, `'fused` (`v.fma` / `'fmsub`), SLP `v.fma`, `no-w2`, `"acr-preempt"`.
  - x86-64/AArch64: `xa-be-x64-v-fast-fma` (`src/be/x64/xa_be_x64_isel_b.aln`) emits `vfmadd132` (`dx == ax`), `vfmadd213` (`dx == bx`), `vfmadd231` (`dx == cx`) preserving `(a, b, c)` NaN payload priority, but overlap keeps excluding `v.fma`. Eligible FP ops (`v.add`, `v.sub`, `v.mul`, `v.div`, `v.min`, `v.max`, `v.sqrt`) never swap operands on FP lanes (`xa-be-x64-v-fast-binop`; fixed order on NEON), so `vbody_W`, `vtail_body_W`, and scalar results are bit-identical.
  - `wasm32` (`"tgt-wasm"`): overlap only for integer ops (`i64`, `i32`, `u8`) and bit-preserving `f64` copy/fill; NaN-producing FP (incl. widened `f32` `v.add x -0.0f`) keeps the scalar tail (no reliance on engine-specific canonical NaNs).

### 3.3 Canonical 2-Block Hot Loop + Branchless 1-Block Overlapping-Lap CFG & Formal Proof

The hot loop keeps continuation test `(l.lt xv lim_W)`; the **branchless 1-block** cold tail `_vtb` (`vtail_body_W`) runs the final lap at `lim_W`, recomputes `ml_end = lim_W + W*S` and `iv_end` locally (no `ml` threading; `xa-air-opt-l-sr-binop` may fold `(ml - W*S) + W*S` to `ml` on plain `l.sub` arms), emits `(v.zeroupper)` for `W in {W256, W512}`, and jumps to `H`.

`N = k*W`: `vbody_W` runs `k - 1` iterations, `_vtb` the last chunk (no redundant store, tail branch, or misprediction); `N = k*W + r` (`1 <= r < W`): `k` iterations, `_vtb` overlaps `[L - W*S, L)`.

```
dispatch (dblk for Path 1A; D1+D2 for Path 1B):
  Path 1A: b0 >= 0, lim_128 = ml - W128*S < ml, b0 <= lim_128, lim_128 >= 0, ml + S > ml,
           [if pval: (ml & 7) == 0 and (b0 & 7) == 0], writability, bounds, disjointness, scalar guards
  Path 1B: m = 2 for dual-width f64/i64 (w128 <= 2) else 1;
           lim_m = l.sub.ovf(ml, m*W128*S), !ovf, b0 >= 0, b0 <= lim_m, lim_m >= 0,
           [if pval: (ml & 7) == 0 and (b0 & 7) == 0], D2 writability/bounds/disjointness
  br ok -> tier_entry, false -> H(dps)
tier_entry (dual/triple width; ml is defined in dblk/D1 and dominates all tiers):
  [sel512 (lv-avx512): br (l.cpu.has avx512vl-dq) -> chk512 else sel256]
  [chk512: lim_512 = l.sub(ml, W512*S); br (lim_512 >= 0 && b0 <= lim_512) -> pre_512 else sel256]
  sel256 (lv-avx2): br (l.cpu.has avx2-fma) -> (chk256 if m == 1 else pre_256) else pre_128
  [chk256 (omitted when Path 1B uses m = 2): lim_256 = l.sub(ml, W256*S);
   br (lim_256 >= 0 && b0 <= lim_256) -> pre_256 else pre_128]
arm at width W (W in {W128, W256, W512}; precondition: 0 <= b0 <= lim_W = ml - W*S):
  pre_W(): broadcast invariant scalars at width W; jump vhdr_W(vh_args)
  vhdr_W(hvars...) [attr: loop-header, optional lv-wfh]:
    xv = (if pval (l.val.bits iv) iv); c = (l.lt xv lim_W); br c -> vbody_W(), false -> vtail_body_W()
  vbody_W(): ;; Path 1A: xa-air-opt-lv-byte-off(xv, iv, sc, boff) + vector body; 1B: xa-air-opt-lv-u-run + xa-air-opt-lv-slp-groups with header iv
    iv_next = xa-air-opt-lv-step-iv(xv, iv, W); jump vhdr_W(hvars[iv := iv_next])
  vtail_body_W(): ;; Path 1A: xa-air-opt-lv-byte-off(lim_W, iv, sc, boff) + exact same vector body
    ;; Path 1B: iv_lim = (if pval (l.fix.word lim_W) lim_W); xa-air-opt-lv-u-run + xa-air-opt-lv-slp-groups with iv bound to iv_lim
    ml_end = (l.add lim_W (W * S)); iv_end = (if pval (l.fix.word ml_end) ml_end)
    [v.zeroupper if W in {W256, W512}]; jump H(hvars[iv := iv_end])
```

**Formal Bounds, Physical Byte-Span & Termination Proof:**

- **Byte offsets:** 1A `xa-air-opt-lv-byte-off` maps `idx in {xv, lim_W}` (`i = idx / S`) to `boff + i*sc` (`sc = 8`: `boff + idx` if `pval`, `boff + (idx << 3)` untagged; `sc = 4`: `boff + (idx >> 1)` / `boff + (idx << 2)`; `sc = 1`: `boff + (idx >> 3)` / `boff + idx`); 1B re-instantiates `xa-air-opt-lv-u-run` + `xa-air-opt-lv-slp-groups` with `iv := (if pval (l.fix.word lim_W) lim_W)`, giving `boff + (lim_W/S)*sc` per stream.
  - Accesses span `[boff + i*sc, boff + (i + W)*sc)` (`16`/`32`/`64` bytes); AArch64/Wasm32 2x128-bit halves cover `[boff + i*sc, boff + i*sc + 16)` and `[boff + i*sc + 16, boff + i*sc + 32)`, zero overhang.
- **Path 1A (`dblk`):** proves `0 <= b0 <= lim_128 = ml - W128*S < ml`, `lim_128 >= 0`, `ml + S > ml`, `(ml & (S - 1)) == 0`, `(b0 & (S - 1)) == 0`, `(ml - 1)/S < len(v)` for every `v`; `l4 = l.sub(ml, W256*S)` is computed in `dblk` but consumed only on admitted paths (`ml >= W128*S >= 2 > 0`); rejected inputs (e.g. `INT64_MIN`) branch to `H` first.
- **Path 1B (`D1`):** `lim_m = l.sub.ovf(ml, m*W128*S)` does not overflow, `0 <= b0 <= lim_m`, `lim_m >= 0`, alignment as 1A; D2 proves `0 <= b0/S` and `(ml - 1)/S < len(v)` via `xs = (ml - W128*S) + (W128 - 1)*S = ml - S`. No `ml + S > ml` check: `vbody_W` runs only when `xv < lim_W = ml - W*S` (so `xv + W*S < ml <= INT64_MAX`), and `_vtb` gets `ml_end = lim_W + W*S = ml <= INT64_MAX` without forming `ml + S`.
- **`chk256`/`chk512`:** dominated by `dblk`/`D1` (`ml >= W128*S >= 2 > 0`, `W*S <= 512`), so `l.sub(ml, W*S) >= -510 > INT64_MIN`; `lim_W >= 0 && b0 <= lim_W` prunes unreachable wider arms on constant/IPA-specialized bounds.
- **`vtail_body_W`:** `ml_end = lim_W + W*S = (ml - W*S) + W*S = ml` exactly (8-byte aligned when `pval`), so `iv_end = (if pval (l.fix.word ml_end) ml_end)` is a valid fixnum equal to `ml`; `[lim_W/S, lim_W/S + W) = [ml/S - W, ml/S)` satisfies `0 <= b0/S <= ml/S - W` and `ml/S <= len(v)`.
- **Coverage & termination:** `N = k*W` (`k >= 1`): `vbody_W` covers `[b0/S, (ml - W*S)/S)`, exits at `xv == lim_W`, `_vtb` covers `[ml/S - W, ml/S)` (zero overlap). `N = k*W + r` (`k >= 1, 1 <= r < W`): `vbody_W` covers `[b0/S, b0/S + k*W)`, exits at `lim_W < xv < ml`, and `[b0/S, xv/S) U [ml/S - W, ml/S) = [b0/S, ml/S)`. At `H(hvars[iv := iv_end])` direct (`ml < ml` = false) and inverted (`ml >= ml` / `ml <= ml` = true) guards exit with 0 scalar iterations and exact LCSSA/PWF state.

### 3.4 Opcode-by-Target Width Support Matrix & Multi-Target Lowering

- **x86-64 (SSE2 `W128`, AVX2 `W256`, AVX-512 `W512`):** existing CPUID/OSXSAVE/XGETBV gates (`l.cpu.has avx512vl-dq`, `l.cpu.has avx2-fma`); `_vtb` emits `v.zeroupper` on `W256`/`W512` only. Spill fallback (`src/be/x64/xa_be_x64_api_b.aln`) strips `lv-avx512`, then `lv-avx2` via `xa-air-opt-lv-avx2-strip-fn` (`sel256` -> `jump pre_128` for map/SLP/u8 loops, or the scalar loop for `xa-lvf` f32-pass loops with `min_dc >= w256`); fast RA bypasses wide allocation.
  - MIR passes (`xa-be-x64-opts-a` AVX upgrade, `xa-be-x64-opts-a2` backedge) see the canonical loop.
- **AArch64 NEON (`W128` + `W256` 2x128-bit via `xa-be-a64-neon-w256-fn`):** strips `lv-avx512`; `xa-be-a64-w256-one-sel-ovl` (`src/be/a64/xa_be_a64_api_b.aln`) extends `xa-be-a64-w256-one-sel` to baseline AND overlap shapes:
  - 0..4 short-circuit `chk256` blocks (`sel256 -> chk1 -> [ll0#and2 -> ...] -> (p4, t2)`), incl. `m = 2` direct selects (0 `chk` blocks), `ll0#and2`-split 2-block chains, and `R1-u` per-edge `_r1u_*` unboxing trampolines to the same 128-bit `loop-header`.
  - Normal exits (`vhdr_256` `loop-header` + `br` `--false--> _vtb` with `v.zeroupper`, `jump H`) and constant-folded 1-shot tails (`N == W256`: folded block keeps `loop-header` or merges into `pre_256`, carries 256-bit ops + `v.zeroupper`, ends `jump H`).
  - `xa-be-a64-w256-drop-vzu` strips only `v.zeroupper` from `_vtb` (keeping 256-bit ops and `ml_end`/`iv_end`); `xa-be-a64-w256-walk-rpo` splits `vbody_256` and `_vtb` into 2x128-bit (`off`, `off + 16`). Ops rejected by `xa-be-a64-w256-inst-ok-p` (`'sh`, `'u8-sat`, `'u8-rng`) use the 128-bit overlap arm; `no-w2` and `v.fma` stay excluded.
  - **`f32` sNaN quieting:** `xa-be-a64-fq-pre-id` checks the **returned hoist target** (not `(car ps)`) and returns **`b` (current block ID, never `-1`)** when `b`'s sole predecessor has multiple outside predecessors (`preds(_vtb) = {vhdr_W}`, `preds(vhdr_W) = {pre_W, vbody_W}`) OR the target carries `"loop-header"`; `(vec-ref blocks pid)` in `xa-be-a64-fq-apply` stays valid, `vbody_W -> pre_W` hoisting is kept, and `-0.0f` quieting stays in cold `_vtb`.
- **`wasm32` SIMD128 (`xa-be-wasm-w256-fn`):** delegates to `xa-be-a64-neon-w256-fn` for ops accepted by `src/be/wasm/xa_be_wasm_vec_b.aln` (`v.add`/`v.sub`/`v.mul`/`v.min`/`v.max`/`v.and`/`v.or`/`v.xor` per lane; `v.div`/`v.sqrt` FP only; `--wasm-no-simd` skips vectorization); overlap limited per Section 3.2.
  - The loop keeps `le == lh + 1` and `vbody_W` ending in `jump vhdr_W`, so `xa-be-wasm-vlh-one-loop` still hoists bounds checks; within [`src/be/wasm/xa_be_wasm_cfg.aln`](../../../src/be/wasm/xa_be_wasm_cfg.aln)-accepted functions the region has single-entry header `vhdr_W` (zero irreducible cycles, zero `br_table` fallback under structured lowering).

## 4. Pillar 2: Alias-Guarded Cell Register Promotion

### 4.1 Motivation & Scope

- With several same-kind packed vectors (`acc[0] = acc[0] + v` beside `out[i] = v * 2.0`, or `out[i] = coeff[0] * x[i] + coeff[1]`), LICM's disjoint-subtag write mask (`xa-air-licm-wmask-blks`, `src/comp/types/xa_comp_vecn.aln`) cannot prove `&acc != &out` or `&coeff != &out`: `coeff[0]`/`coeff[1]` reload every iteration (AND block SIMD) and `acc[0]` hits load-hit-store stalls.
- **Wave-2 scope (fail-closed, verifier-clean):** every memory access in `lp[1]` MUST target a dispatch-dominating loop-invariant `val` with a dispatch-dominating packed-vector `kind` fact (`f64-vec`, `f32-vec`, `i64-vec`, `i32-vec`, `u8-vec`); any raw `ptr` memory instruction rejects the loop (no mixed `val`/`ptr` aliasing, no privileged `l.ptr.to.i64` (flag `1024`, forbidden in user/`--lib` modules by `src/air/xa_air_verify.aln`), and `val_bits(a) != val_bits(b)` proves payload disjointness).
  - Mode-0 strict `<` unit-stride upward IVs only: `step = 8` (`pval = t`) or `1` (`pval = nil`), `incl = nil`, `k = 0`, `eq = nil`; single-latch natural loop `lp` with `<= 8` blocks, `<= 64` instructions; `<= 2` promoted loops per function; `max_cells = 2` cells per loop.
  - Profitability: Mode RO needs `trip >= 2` (`0 <= b0`, `b0 + S < ml`, overflow-checked), Mode RMW `trip >= 4` (`0 <= b0`, `b0 + 3*S < ml`, overflow-checked); promote only when a cell access actually conflicts with a same-kind memory op in `lp[1]` (never re-version loops LICM already hoisted).

### 4.2 Strict Positive Instruction Allowlist & Retained-Access Full-Span Proof

Reject `lp` if ANY instruction or terminator in `lp[1]` is off this allowlist:

- **Terminators:** `jump`, `br` (reject `switch`, `ret`, `trap`, `tailcall*`).
- **Pure non-memory:** integer/FP ALU, comparisons, bitwise, shifts, conversions, bitcasts, `l.select`, `l.val.bits`, `l.fix.word`, vector ALU (`v.*` except `v.load`/`v.store`); `l.sdiv`, `l.udiv`, `l.srem`, `l.urem` ONLY with a constant divisor `d >= 1` (not `0`, `-1`, or variable).
  - Everything else is rejected: `call`, `call.rt`, `call.ext`, `call.u`, `call.clo`, `call.ind`, `l.alloc*`, `l.alloca`, `l.memcpy`, `l.memset`, `l.store.wb`, `l.cas`, `l.xchg`, `l.xadd`, `l.load.acq`, `l.load.sc`, `l.load.vol`, `l.store.rel`, `l.store.sc`, `l.store.vol`, `l.fence`, `l.tc.store`, `l.sys`, `h.arena.*`, `h.catch.*`, `h.mv.call`, `trap`, `l.isa`.
- **Memory (promoted AND retained; full-span non-faulting proof mandatory):** every `l.load`, `l.loadx`, `l.store`, `l.storex` MUST target a **dispatch-dominating loop-invariant `val`** `b` with a **dispatch-dominating packed-vector `kind` fact**, exact type match (`store operand type == load result type == ety`, `sc` matching `kind`), and MUST fall into ONE certifiable span class (any `v.load`/`v.store`, non-IV indexed `loadx`/`storex`, or uncertifiable offset FAILS CLOSED):
  1. **Immutable length load:** `(l.load i64 b 3)` (always in-bounds; never aliases payload offsets `>= 11`).
  2. **Constant payload cell:** `(l.load|l.store ety b K)`, `K >= 11`, `((K - 11) mod sc) == 0`; dispatch checks `0 <= (K - 11)/sc < len(b)` (invariant `l.loadx`/`l.storex` with `disp = 11`, `scale = sc`: `0 <= idx < len(b)`).
  3. **Direct mode-0 IV-indexed scalar:** `(l.loadx|l.storex ety b idx sc 11)` with `idx` the untagged IV `i = xv/S`; dispatch checks `0 <= b0` and `(ml - 1)/S < len(b)` (as `xa-air-opt-lv-chk-len`).
  - Every retained access is proved in-bounds for all `i in [b0/S, ml/S)` at `dblk`, so none can fault mid-loop or cross its object. A promoted `base` is used in `lp[1]` only by matching cell loads/stores, offset-`3` length loads, and `l.val.bits` (zero escaping uses).

### 4.3 Mode RO & Mode RMW Guard Construction, Logical-Exit Write-Back & ACR Safety

- **Mode RO:** cell `(base, off_spec, ety, kind, sc)` has `>= 1` invariant load, `0` stores, and some store in `lp[1]` hits a same-kind base `other_j` (`other_j != base`).
  - `dblk` guards: (1) `trip >= 2` + Section 4.2 span checks; (2) `0 <= elem_idx < len(base)` per cell, ALWAYS emitted (never assumed from `lv-bce-fh`), so the preheader `load(base, off_spec)` cannot fault even for conditional loads; (3) `(l.ne (l.val.bits base) (l.val.bits other_j))` per distinct same-kind stored base (RO cells on one base share one `base != other_j` guard).
  - Fast clone: load `v_c` once in `fast_pre`, substitute matching loads, run `xa-air-opt-l-fn-core`; `xa-air-opt-loop-vec-phase-all-on` then vectorizes `ro-coeff` with overlap tails.
- **Mode RMW:** cell(s) on `base` have `>= 1` store and **every** payload access to `base` in `lp[1]` is a promoted cell (offset-`3` length loads excepted); two cells on one base MUST have distinct constant `K_0, K_1 >= 11`, `((K_i - 11) mod sc) == 0`, `|K_0 - K_1| >= sc`. `dblk` guards:
  1. `trip >= 4` + Section 4.2 span checks.
  2. `0 <= elem_idx < len(base)` per cell AND writability via `xa-air-opt-lv-map-wr-chks`'s probe builder (`sandbox != 2` and `rt_w1d_vec_writable((l.sub (l.val.bits base) 5))`, the **untagged object address**).
  3. `(l.ne (l.val.bits base) (l.val.bits other_j))` for **every** distinct same-kind base touched by ANY load OR store in `lp[1]`, plus `(l.ne (l.val.bits base_0) (l.val.bits base_1))` for two promoted bases.
- **RMW clone & write-back:** run exported `xa-air-opt-loop-lcssa` FIRST (`'no`, e.g. an unrepairable shared join, fails closed and skips the loop); apply its replacements and forward repaired edge args; clone **ONLY `(lp[1] . lp[2])`** (NEVER post-loop blocks from `xa-air-opt-loop-domtree`); `fast_pre` loads `v0 = load(base, off_spec)` once.
  - Thread `(v_cell ety)` through fast header and body; per block in program order delete matching loads (use `cur_val`) and stores (`cur_val := new_v`), repairing live-outs via LCSSA.
  - If a store to `(base, off_spec)` runs unconditionally on iteration 0 (single-block body, or store block dominates the latch with no earlier exit), write back unconditionally; else thread a 1-bit `b1` `dirty` param (init `0`, `dirty := 1` per store) and guard with `br dirty -> cp_wb_do_k, false -> t(orig_args)`, so an untaken conditional store (e.g. in `if/else`) writes nothing.
  - Redirect **every** fast-clone exit edge `(b_clone -> t)` (`b in lp[1]`, `t not in lp[1]`) to landing block `cp_wb_k`, which stores `(base, off_spec, cur_val_at_b)` then jumps to uncloned `t(orig_args)`.
- **ACR revocation & markers:** a hoisted RMW `rt_w1d_vec_writable` probe stamps `dblk` `"lv-wdisp"` (keeping `br ok -> fast, false -> orig_H` through cleanup) and the fast header `"lv-cp-fh"` + `"lv-wfh"` (no duplicate `"lv-wfh"` when versioning BCE fast clone `H_lf0`); Mode RO stamps `"lv-cp-fh"`; `"lv-cp-fh"` joins the BCE/WBCE/domtree/PWF skip lists. Direct and inverted base-case-first mode-0 loops are eligible.
  - `xa-air-opt-loop-unforce-fn` revokes the fast clone whenever ACR revocation runs; `xa-air-ptw-elide-lv-wdisp` (`src/comp/types/xa_comp_rec.aln`) on `<fn>__pwf` proven-unique twins elides proven probes and strips stale `"lv-wfh"` from all blocks when no `"lv-wdisp"` remains, or (partial nested elision, `xa-air-ptw-finish-wdisp`) from every block reachable from entry after cutting retained `"lv-wdisp"` true edges (keeping false edges and `h.catch.enter` / `h.case` successors).
- **IEEE-754:** `f64`/`f32` cells move raw SSA values, zero conversions (preserving `-0.0` and NaN payloads).

## 5. Pillar 3: Heuristic-vs-Checked-Emitter Proof Split Pattern

### 5.1 Design Philosophy

Fast planners (hash chains, lazy/optimal matching, skip acceleration, SIMD match search) churn and resist verification, so ALL safety and round-trip guarantees live in a small pure (`--caps none --strict-types`, O(1) stack on `wasm32`), **true-O(N) affine `!u8-vec`**, Lean-4.36.0-extracted emitter (`lib/algorithms_mods/codec_emit.aln`, `bench/verify/codec/`):

- **Untrusted planner (zero proof burden):** e.g. `plan-lz4-greedy` in `lib/algorithms_mods/codec_emit.aln` ([`lib/compressors_mods/lz4_encode.aln`](../../../lib/compressors_mods/lz4_encode.aln) untouched) emits a flat **`i32-vec`** of `(lit-len, dist, match-len)` triples (`3 * n_toks` slots, 12 bytes/token); lanes in `[-2^31, 2^31 - 1]` sit inside the 61-bit fixnum domain `[-2^60, 2^60 - 1]` (**zero BigInt allocation, zero narrowing traps**).
- **Extracted validator & serializer:** ALL 22 validation, exact-size, in-place `u8-vec-set` LZ4 serialization, and atomic Zstd functions extract via `./build/alien-lean` into [`bench/verify/codec/CodecEmitExtracted.lean`](../../../bench/verify/codec/CodecEmitExtracted.lean); production calls ONLY extracted functions (zero unextracted bypass).
- **O(N) in-place ownership:** writers (`lz4-write-*` incl. `lz4-write-lits`, `lz4-emit-lit-only-u8`, `checked-emit-lz4-u8`) take and return affine **`!u8-vec`**, threading the fresh `(u8-vec-make sz 0)` buffer linearly so `u8-vec-set` lowers to `rt_fbip_u8_vec_set` (`src/xa_air_rt_w1_data_pvec.aln`) and PWF-hoisted `l.storex i8`.
  - In standard (`sandbox == 0`) and `sandbox == 3` modes without outer arenas, `rt_w1d_vec_writable` (`src/air/rt/xa_air_rt_w1_data.aln`) returns `1` for fresh nursery, old-gen, and unique large (`rc == 1`, `hdr & 4 != 0`) objects: O(1) writes, zero copies (measured pre-v4: 8 MiB in 7 ms, > 1.1 GB/s).
  - Under `sandbox == 1`/`2` or non-nursery arenas (native x86-64/AArch64; single-threaded Wasm32 allows old-space scalar packed-vector writes under `with-arena`), old-gen mutation is disabled and fallback copying applies; linear scaling is scoped to standard/non-sandbox mode.

### 5.2 Empirically Verified 22-Root Extraction Manifest & API (`lib/algorithms_mods/codec_emit.aln`)

**Compilation & Drift Invariant (`O4-1`):** `lib/algorithms_mods/codec_emit.aln` MUST compile cleanly under `./build/alien -O1`, `-O2`, and `--strict-types` (affine uniqueness checker; annotate every intermediate `!u8-vec` `let*` binding, e.g. `((o1 !u8-vec) ...)`, `((next-out !u8-vec) ...)`), and the drift-checked Lean 4.36.0 extraction MUST come from that exact compiling source (Gate 8).

All **22 roots** (incl. the `ZstdSeqStep` ADT; private `def-` workers stay behind public `checked-emit-lz4-block` in the same file) were expanded, extracted, and kernel-checked on the **pinned Lean 4.36.0 toolchain** (`leanprover/lean4:v4.36.0`, `lean +leanprover/lean4:v4.36.0`).

The same file's LZ4 path ran under `./build/alien -O1 --strict-types` and `-O2 --strict-types` (8 MiB literal-only emission `8 ms`, match-plan validation + emission `11 ms` at `-O2`, fail-closed byte-for-byte `0 <= i < n` round-trip via live `lz4/block-decompress`), using `set -euo pipefail`:

```
./build/alien --expand-macros --file lib/algorithms_mods/codec_emit.aln --lib-dir lib --out <expanded.aln>
./build/alien-lean --file <expanded.aln> --roots <22 roots> --out bench/verify/codec/CodecEmitExtracted.lean
# Verified on pinned toolchain: EXTRACT_RC=0
lean +leanprover/lean4:v4.36.0 bench/verify/codec/CodecEmitExtracted.lean
# Verified on pinned toolchain: LEAN_436_RC=0 (0 errors, 0 warnings, 0 sorryAx, 22/22 _typed defs, 0 [AValModel])
```

Bounds use overflow-free subtraction/division (`0 <= pos <= n`, `0 <= lit-len <= n - pos`, `0 <= ml <= n - mpos`, `0 <= n-toks <= plen / 3`, `n-toks * 3 == plen`); every `u8-vec-ref`/`i32-vec-ref`/`u8-vec-set` has a bare-symbol in-bounds guard directly enclosing it; the 10 low-level loop/writer workers are **private (`def-`)** so callers cannot bypass the input cap.

Loop contract (roots 6, 11, 15): `(requires (and (>= idx 0) (<= idx n-toks))) (decreases (- n-toks idx))`; rem contract (roots 4, 12, 13): `(requires (>= rem 0)) (decreases rem)`.

- **Generic Token-Plan Checker (7 extracted `_typed` roots: 6 public `def`, 1 private `def-`):**
  1. `valid-bounds? (max-win min-match max-match max-out : i64) -> bool`: `1 <= max-win <= 2^30`, `1 <= min-match <= max-match <= 2^30`, `0 <= max-out <= 2^30`.
  2. `check-lit-span (n pos lit-len : i64) -> bool`: `n >= 0`, `0 <= pos <= n`, `0 <= lit-len <= n - pos`.
  3. `check-match-meta (n pos dist ml max-win min-match max-match : i64) -> bool`: `n >= 0`, `0 <= pos <= n`, `1 <= dist <= pos`, `dist <= max-win`, `min-match <= ml <= max-match`, `ml <= n - pos`.
  4. `bytes-match-at? (src : u8-vec) (pos dist rem : i64) -> bool`: tail-recursive `src[pos + k] == src[pos + k - dist]` for `0 <= k < rem` (overlapping RLE `1 <= dist < rem` native).
  5. `check-seq-token (src : u8-vec) (pos lit-len dist ml max-win min-match max-match : i64) -> i64`: `check-lit-span (u8-vec-len src) pos lit-len`; `ml == 0` requires `dist == 0`, returns `pos + lit-len`; else `check-match-meta`, `ml >= 0`, `bytes-match-at?`, returns `pos + lit-len + ml`; `-1` on failure.
  6. `validate-plan-loop` (private `def-`): reads `(ll, dist, ml)` from `plan : i32-vec`; non-final progress `not (ll == 0 && ml == 0)`; with `lz4-mode = true`, no mid-plan `ml == 0` and final `ml == 0 && dist == 0`; validates via `check-seq-token`; requires `pos == n` at the end.
  7. `checked-plan-valid? (src : u8-vec) (plan : i32-vec) (n-toks max-win min-match max-match max-out : i64) -> bool`: `valid-bounds?`, `0 <= n-toks <= plen / 3`, `n-toks * 3 == plen` (zero ignored trailing slots), `u8-vec-len(src) <= max-out`, `validate-plan-loop ... == u8-vec-len(src)`.
- **LZ4 Wire-Validity & True-O(N) Affine `!u8-vec` Preallocated Wire Serializer (10 extracted `_typed` roots: 1 public `def`, 9 private `def-`):**
  8. `lz4-plan-valid? (src : u8-vec) (plan : i32-vec) (n-toks : i64) -> bool` (public): EVERY [`lib/compressors_mods/lz4.aln`](../../../lib/compressors_mods/lz4.aln) block rule: `n <= 66,844,990`, `n-toks >= 1`, `n-toks * 3 == plen`, terminal `last-dist == 0 && last-ml == 0`; `n-toks == 1` -> `last-ll == n`; `n-toks >= 2` -> `last-ll >= 5`, `prev-ml >= 4`, `prev-ml <= n - last-ll`, `last-ll + prev-ml >= 12`, `validate-plan-loop ... 65535 4 66844990 t == n`.
  9. `lz4-ext-bytes`: `if rem < 0 then 0 else rem / 255 + 1`. 10. `lz4-seq-size`: exact wire size of `(ll, ml)`. 11. `lz4-plan-size-loop`: exact total size in one O(`n_toks`) pass.
  12. `lz4-write-ext ((out !u8-vec) (wp i64) (rem i64)) -> !u8-vec`: `255` extension bytes + final `< 255` byte. 13. `lz4-write-lits ((out !u8-vec) (wp i64) (src u8-vec) (pos i64) (rem i64)) -> !u8-vec`: copies `src[pos .. pos + rem)`.
  14. `lz4-write-seq ((out !u8-vec) (wp i64) (src u8-vec) (pos i64) (ll i64) (dist i64) (ml i64)) -> !u8-vec`: token, literal-length extensions, literals, little-endian offset `(dist mod 256, dist / 256)` (`(lo, hi)`), match-length extensions, from `wp`.
  15. `lz4-write-plan-loop ((out !u8-vec) (wp i64) (src u8-vec) (plan i32-vec) (idx i64) (n-toks i64) (pos i64)) -> !u8-vec`: advances `wp` by `lz4-seq-size ll ml` per token, O(N), zero reallocations.
  16. `lz4-emit-lit-only-u8 ((src u8-vec)) -> !u8-vec`: preallocates `sz = lz4-seq-size n 0` via `(u8-vec-make sz 0)`, writes a 1-token literal-only block (`[0x00]` for empty `src`; `(u8-vec-make 0 0)` ONLY if `n > 66,844,990`).
  17. `checked-emit-lz4-u8 ((src u8-vec) (plan i32-vec) (n-toks i64)) -> !u8-vec`: enforces `(<= (u8-vec-len src) 66844990)` (empty `(u8-vec-make 0 0)` ONLY out of cap); if `n-toks >= 1 && lz4-plan-valid? src plan n-toks`, preallocates `sz = lz4-plan-size-loop` and runs `lz4-write-plan-loop`, else `lz4-emit-lit-only-u8 src`.
  - **Public wrapper:** `(checked-emit-lz4-block (src u8-vec) (plan i32-vec) (n-toks i64)) -> (res/Result u8-vec str)` is the **sole exported LZ4 block emitter**: `(res/Err "codec_emit: input exceeds 66844990-byte LZ4 block cap")` when `(> (u8-vec-len src) 66844990)`, else `(res/Ok (checked-emit-lz4-u8 src plan n-toks))`; plus a string adapter for `lz4/block-decompress` (`block-decompress`) and unproved `(plan-lz4-greedy (src u8-vec)) -> (values i32-vec i64)`.
- **Zstd RFC 8878 Repeat-Offset Sequence Contract & Atomic Checked Transition (5 extracted `_typed` public roots + ADT `ZstdSeqStep`, leaving [`lib/compressors_mods/zstd_seq.aln`](../../../lib/compressors_mods/zstd_seq.aln) untouched):** `(data ZstdSeqStep (ZstdSeqStep (pos i64) (r1 i64) (r2 i64) (r3 i64)))`
  18. `zstd-resolve-dist (ll off-val r1 r2 r3 : i64) -> i64`: RFC 8878 Section 3.1.1.5 `Offset_Value` (`off-val <= 0 -> 0`; `off-val > 3 -> off-val - 3`; `ll > 0 -> (1: r1, 2: r2, 3: r3)`; `ll == 0 -> (1: r2, 2: r3, 3: r1 - 1)`). 19. `zstd-next-r1`, 20. `zstd-next-r2`, 21. `zstd-next-r3`: RFC 8878 repeat-offset updates.
  22. `zstd-check-and-step-repeat (src : u8-vec) (pos ll off-val ml r1 r2 r3 win rem-blk rem-lits : i64) -> ZstdSeqStep`, one **atomic** transition: `1 <= win <= 2^30`; `blk-cap = min(win, 131072)` (as [`lib/compressors_mods/zstd.aln`](../../../lib/compressors_mods/zstd.aln)); `1 <= rem-blk <= blk-cap`, `0 <= rem-lits <= rem-blk` (trailing literals `rem-lits` reserved as in `lib/compressors_mods/zstd_seq.aln`); `r1, r2, r3 >= 1`; `1 <= off-val <= 1073741827` (`2^30` max distance `off-val - 3`).
      - Plus `check-lit-span n pos ll`, `ll <= rem-lits`, `dist = zstd-resolve-dist`, `check-match-meta n mpos dist ml win 3 blk-cap`, `ml <= rem-blk - rem-lits` (keeping `0 <= rem-lits' = rem-lits - ll <= rem-blk' = rem-blk - ll - ml <= blk-cap`, i.e. `0 <= rem-lits' <= rem-blk' <= blk-cap`), `bytes-match-at?`.
      - Accept -> `(ZstdSeqStep (+ mpos ml) (zstd-next-r1 ...) (zstd-next-r2 ...) (zstd-next-r3 ...))`; ANY rejection -> `(ZstdSeqStep -1 r1 r2 r3)`, history unchanged (initial `(1, 4, 8)`, carried across compressed blocks; external dictionaries and windows `> 2^30` excluded).

### 5.3 Lean 4.36.0 Formal Proof & 14-Mutant Semantic Gate Plan (`bench/verify/codec/`)

[`bench/verify/codec/CodecEmitProof.lean`](../../../bench/verify/codec/CodecEmitProof.lean) is `Init`-only, `0 sorry` / `0 sorryAx`, 100% `#print axioms` audited via `./bench/verify/run_verify.aln`, drift-checked by [`check-lean-extraction.aln --suite codec`](../../../bench/verify/check-lean-extraction.aln) (like [`check-lean-extraction.aln --suite zstd`](../../../bench/verify/check-lean-extraction.aln)), and wired into `Makefile` (`verify-codec` and `verify:`):

- **Core (explicit `0 <= b < 256` and `aIn61` hypotheses):** `extracted_check_lit_span_iff`, `extracted_check_match_meta_iff`.
  - `extracted_bytes_match_periodic_exact` (given `0 <= pos`, `1 <= dist <= pos`, `0 <= rem`, `pos + rem <= src.length`, `codec_emit_bytes_match_at_p_typed src pos dist rem = true`: `src[pos + k] = src[pos + k - dist]` for `0 <= k < rem`, and by strong induction on `k`, `copyMatchBytewise` reproduces `src[0..pos + rem)` incl. overlapping RLE `1 <= dist < rem`).
  - `extracted_check_seq_token_preserves_prefix`: every accepted `(lit-len, dist, ml)` extends `src[0..pos)` to exactly `src[0..pos')`, `pos <= pos' <= src.length`.
- **Wire-level LZ4 (on the extracted serializer):**
  - `extracted_lz4_size_exact_and_bounded`: for `src.length <= 66,844,990` (bytes `0..255`) and any `lz4-plan-valid?` plan (and `lz4-emit-lit-only-u8`), `1 <= sz <= src.length + src.length / 255 + 2 <= 67,107,129 < 67,108,864`, AND every `wp` in `lz4-write-plan-loop` / `lz4-write-seq` stays in `[0, sz)` (all `lz4-write-*` defensive guards unreachable; ZERO silent drops).
  - `lz4_wire_roundtrip_exact` (Master Wire Theorem): pure decoder `lz4WireDecode : List Int -> Option (List Int)` matching `lib/compressors_mods/lz4.aln` (token nibbles, `255` extension loops, offset `lo + 256 * hi`, `dist >= 1`, `dist <= out.length`, `last >= 0 -> lastLit >= 5 && n - lastMatchStart >= 12`, periodic bytewise copy).
    - Proved on `codec_emit_checked_emit_lz4_u8_typed`, for EVERY `src : List Int` with `src.length <= 66,844,990` and `forall b in src, 0 <= b /\ b <= 255`, and EVERY `plan : List Int`, `n_toks : Int`:
    - `lz4WireDecode (codec_emit_checked_emit_lz4_u8_typed src plan n_toks) = some src`.
  - `extracted_lz4_write_ext_255_nonzero`: `codec_emit_lz4_write_ext_typed [42, 42] 0 255 = [255, 0]` (`[42, 42] -> [255, 0]`, terminating `0` over nonzero memory). `AVal`/fuel `aval_check_lit_span_no_wrap`: `codec_emit_check_lit_span` rejects `pos = 10, lit-len = 2^60 - 1` under 61-bit `aFxWrap`.
  - Live bridge: `checked-emit-lz4-block` vs live `lz4/block-decompress` on 1,000+ adversarial fuzz cases (`255`/`270`/`525` extensions, empty input, 1..20 byte inputs, max `65535` distance, RLE distances `1..7`).
- **Zstd:** `extracted_zstd_atomic_step_rfc8878` on `codec_emit_zstd_check_and_step_repeat_typed`: if `res.pos >= 0`, `dist` and `(res.r1, res.r2, res.r3)` follow RFC 8878 Section 3.1.1.5 for `ll > 0` and `ll == 0`, `res.r1, res.r2, res.r3 >= 1`, `ll + ml + (rem_lits - ll) <= rem_blk <= min(win, 131072)` (invariant `0 <= rem_lits' <= rem_blk' <= min(win, 131072)`), output matches `src[0..res.pos)`; if `res.pos < 0`, `res.pos = -1` AND `(res.r1, res.r2, res.r3) = (r1, r2, r3)`.
  - `extracted_zstd_resolve_dist_nonpos_zero`: `off_val <= 0 -> zstd_resolve_dist_typed ll off_val r1 r2 r3 = 0`.
  - `extracted_bad_tokens_rejected`: `dist = 0` with `ml > 0` (sentinel `dist = 0, ml = 0` stays valid), `dist > pos`, `dist > max-win`, `ml > n - pos`, `ml < 0`, `off-val <= 0`, `ll == 0, off-val == 3, r1 == 1`, `win = 1024, rem-blk = 1024, rem-lits = 1, ll = 1, ml = 1024` (1 byte over `min(win, 131072)`), a single-byte RLE-period mismatch, LZ4 `< 5` final literals / `< 12` last match start.
- **15-Mutant Constructive Refutation Gate ([`bench/verify/codec/test-codec-mutants.aln`](../../../bench/verify/codec/test-codec-mutants.aln)):** each mutant is patched into a scratch `lib/algorithms_mods/codec_emit.aln`, **re-extracted through `./build/alien-lean`** (single root), and must BOTH break its control theorem (`rc != 0`) AND pass a constructive Lean 4.36.0 refutation witness (`Refute.lean`, `rc == 0`; no equivalent mutants). 14 `_typed` theorem-killed mutants:
  - `M1`/`M2`/`M3` (`check-match-meta`): `(>= dist 1)` -> `(>= dist 0)`, `(<= dist pos)` -> `(<= dist (+ pos 1))`, `(<= dist max-win)` -> `(<= dist (+ max-win 1))`. `M5` (`checked-plan-valid?`): `(= (* n-toks 3) plen)` -> `(<= (* n-toks 3) plen)`. `M6` (`bytes-match-at?`): `(<= rem 1)` instead of `(<= rem 0)`.
  - `M7` (`validate-plan-loop`): non-final `(0, 0, 0)` tokens via `(<= (+ idx 1) n-toks)` instead of `(= (+ idx 1) n-toks)`. `M8`/`M9` (`lz4-plan-valid?`): `last-ll >= 5` -> `last-ll >= 4`; `last-ll + prev-ml >= 12` -> `>= 11`. `M10` (`lz4-write-seq`): offset bytes `(hi, lo)`.
  - `M11` (`lz4-write-ext`): continuation `254` instead of `255` when `rem >= 255`, killed by `lz4_wire_roundtrip_exact` at `rem = 255` (never masked by zero-filled preallocation; terminating-zero overwrite proved by `extracted_lz4_write_ext_255_nonzero`).
  - `M12` (`zstd-check-and-step-repeat`): `blk-cap = min(win, 131072)` -> constant `131072`, killed by `win = 1024, rem-blk = 1025, rem-lits = 1, pos = 0, ll = 1, ml = 3, off-val = 4`, history `(1, 4, 8)`, 4 identical source bytes (original rejects on `rem-blk <= blk-cap`; mutant accepts with `pos = 4`).
  - `M13` (`zstd-resolve-dist`): `off-val <= 0` -> `off-val < 0` (killed by `extracted_zstd_resolve_dist_nonpos_zero`). `M14`: `ml <= rem-blk - rem-lits` -> `ml <= rem-blk` (killed by `win = 1024, rem-blk = 1024, rem-lits = 1, pos = 0, ll = 1, ml = 1024`).
  - `M15` (`zstd-resolve-dist`): swap `ll == 0` cases (`off-val == 1 -> r2` / `off-val == 2 -> r3`), killed by the independent RFC 8878 Section 3.1.1.5 spec `rfc8878Dist` (`extracted_zstd_resolve_dist_rfc8878` & `extracted_zstd_atomic_step_rfc8878`).
  - Dual-oracle 61-bit wrap mutant `M4` (`check-lit-span`): `(<= lit-len (- n pos))` -> `(<= (fx+ pos lit-len) n)`; killed by (1) `aval_check_lit_span_no_wrap`, (2) a `Refute.lean` witness, AND (3) running it at `-O2 --strict-types` on `pos = 10, lit-len = 2^60 - 1` (runtime wraparound acceptance vs original rejection).

## 6. Verification, Adversarial Fuzzing & Benchmark Methodology

### 6.1 Separate Verification Gates & Adversarial Correctness Matrix

Each gate runs and reports separately:

- **Gate 1 (Stage-0 Sync & Size Ratchet):** `./build/alien-test --only 0` (6-list module sync, `<= 3,000` LOC/file, `<= 150` LOC/fn, init-prefix cap). **Gate 2 (Fresh Stage-2 == Stage-3 Fixed Point):** `NO_CACHE=1 make compiler` (byte-identical checksums, no cached binary).
- **Gate 3 (Post-Rewrite AIR Verification):** `--verify-ir` (`src/air/xa_air_verify.aln`) on every fixture and the self-build (zero privileged user ops, exact SSA dominance and types). **Gate 4 (Native Post-RA MIR Verification):** `build/alien-ir-verify` (100% on x86-64 and AArch64).
- **Gate 5 (Multi-Target Runtime & Engine Validation):** `-O1 == -O2 == GC64K` value, bit, and trap parity on x86-64, AArch64 (`qemu-aarch64`), `wasm32` (`node`, SIMD128 AND `--wasm-no-simd`).
- **Gate 6 (ACR Revocation & Preemption Tests: Two Distinct Checks):** **6a (Positive Revocation Unit Test):** a non-ACR Mode RMW `cell-prom` fixture FIRST shows reachable `"lv-wdisp"`/`"lv-wfh"` blocks plus fast write-back, THEN direct [`xa-air-opt-loop-unforce-fn`](../../../src/air/opt/xa_air_opt_loop.aln) leaves ONLY the checked fallback loop (zero reachable `"lv-wfh"`). **6b (End-to-End ACR Build & Run):** `starter_api.aln --acr`.
- **Gate 7 (Positive & Negative Transformation Assertions, [`tests/compiler/simd/h4_vec_tails_alias_test.aln`](../../../tests/compiler/simd/h4_vec_tails_alias_test.aln)):** AIR-L, opcode, and `--opt-notes` assertions:
  - `_vtb` on direct (`fx<`) and inverted (`fx>=`, `fx<=`) Path 1A/1B loops over `f64`/`f32`/`i64`/`i32`/`u8`; constant-bound pruning (`N = -1, 1, 3, 5, 16, 20, 32`) with zero negative vector offsets; `ALIEN_NO_AVX512` / `ALIEN_NO_AVX2` fallback parity.
  - AArch64 NEON (`fadd.2d`, `eor.16b`) and Wasm32 SIMD128 (`v128.xor` included, `f64x2.add` FP-overlap excluded) 2x128-bit legalization, zero `a64_w256_*` / `wasm_w256_*` bailouts on broadcast-free, dynamic-`n` (`fx<`/`fx>=`/`fx<=`, `--bin` on AArch64 so bailout notes are non-vacuous), constant-bound, and `N == W256` 1-shot kernels (`f64 n=4`, `i64 n=4`, `f32 n=8`, `u8 fill n=32`, `u8 map n=32`).
    - Same-block `(off, off+16)` pairs on AArch64 `.o` entry + `__pwf` twins, paired `(off, off+16)` `v128.load`/`v128.store` memargs in the Wasm32 Code Section, full-stdout parity (explicit `[SKIP]` without `qemu-aarch64` or `node`).
  - Raw-byte NaN payload and `-0.0` parity at `N = W + 1` (`N = 3, 5, 9, 17`); negative `v.fma` exclusion. Mode RO `ro-coeff` (`fx<`/`fx>=`/`fx<=`) hoists `coeff[0]`, `coeff[1]` AND unlocks SIMD + `_vtb`.
  - Mode RMW `cell-accum`, `cell-accum2`, `cell-cond`, `cell-early` (`fx<`/`fx>=`, colon-quoted names): `"lv-wdisp"`/`"lv-wfh"` stamps, exit write-backs, dirty guards, `__pwf` probe elision, partial PTW elision + ACR revocation (`xa-air-opt-ptw-partial-rev-checks` in [`tests/compiler/selftest/xa_air_selftest.aln`](../../../tests/compiler/selftest/xa_air_selftest.aln)). Unboxing-only fixture: early `xa-air-opt-lv-unbox-f64-fn` changes survive when neither `cell-prom` nor SIMD fires.
  - Negatives (`'self` RMW, shifted `src[i + 1]`, `i32` overflow maps, `v.fma`, `i64` `v.mul`, `wasm32` FP overlap, aliased `ro-coeff-alias v1 x1 v1` / `cell-accum-alias x1 x1 x1`) keep `-O1 == -O2` bit-for-bit over `N = 0..131` (x86-64 GC64K, `--acr`, `qemu-aarch64`, `node` with/without SIMD128).
- **Gate 8 (Lean 4.36.0 Formal Verification, 15-Mutant Constructive Refutation Gate, Compiler Uniqueness & O(N) Zero-Copy Allocation Gate):** `make verify-codec` + `make verify-zstd` + 1,000+ adversarial LZ4 planner fuzz cases against live `lz4/block-decompress`.
  - `verify-codec`: clean `-O1`/`-O2`/`--strict-types` compile incl. affine uniqueness; pinned Lean 4.36.0 `0 sorry` extraction from that source; 100% `#print axioms`; drift check; the Section 5.3 mutants incl. `M15` and `M4`, each killed by control-oracle rejection AND a refutation witness; linear O(N) wall-clock scaling AND GC allocation/copy-count assertions, literal-only and match-plan, at `64 KiB` / `1 MiB` / `8 MiB` in standard non-sandbox mode.
- **Gate 9 (Docs & Hygiene):** `./tools/scripts/sync-doc-links.aln --check`, `make check-test-hygiene`, zero internal hostnames/paths, verified attribution URL (`https://github.com/anthropics/rattle`).

### 6.2 Real-World Perf-Guard First & Ablated Benchmark Protocol

- **Baseline:** SHA `77c87f85f6` (`origin/main`), identical `-O2` flags, pinned dedicated x86-64 host (report CPU, OS, SSE2/AVX2/AVX-512), quiet window, warm steady state (separate Node `wasm32` JIT warmup), paired interleaved ABBA reporting median, IQR/spread, ratio (never min), out-of-tree temporary harness.
- **Row Group 1 (Real-World Perf-Guard & Compiler Health, Reported FIRST):** `make check-perf-guard`: `0` FAIL, `0` budget raises (`compile_insns` within 5% ceiling, `runtime_insns`, `size.compiler.bytes`, `size.compiler.text`, `size.src.loc`, stripped binary bytes, compile RSS).
- **Row Group 2 (Ablation Matrix: Baseline vs Pillar 1 Only vs Pillar 2 Only vs Pillar 1+2 Combined):** maps and Path 1B copy/fill at `N = 0, 1, 3, 5, 7, 15, 17, 31, 33, 63, 65, 127, 255, 1000` on `u8-vec`, `f64-vec`, `f32-vec`, `i32-vec`, `i64-vec`, incl. worst-case lap traffic (`N = W + 1`, e.g. `N = 65` on `W = 64`), short-trip/aliased fallback (`N = 0, 1, 3`), and `N = 65536`.
  - `cell-accum` and `ro-coeff` on fast and aliased paths; per-function `.text` (x86-64, AArch64) and `.wasm` (raw, gzipped) bytes; `qemu-aarch64` numbers are instruction counts, never native wall-clock.
  - **Phase-2 Follow-Up Baseline (`37a5a71ca2`) & Documented Microarchitectural Tradeoff** (Zen 4):
    - Real-world apps Pareto-positive or neutral (`dom_jpeg` `-0.140%` insns / `-0.179%` branches, `dom_png` `-0.013%` / `-0.049%`, `dom_fft`/`dom_html5`/`pg_sci` within `+/-0.013%`, `-Os`/Wasm32 `+0 B`); constant-`n` non-aligned `f64 (fx>=)` loops win (`n = 15`: `-29.1%` insns, `-17%` to `-25%` cycles; `n = 31`: `-27.1%`, `-13.6%`), as do runtime-`n` calls without immediate tail readback (`d[0]` readback at `n = 15`: `-22%` cycles).
  - **Documented Non-Pareto Cases:** runtime-`n` non-aligned calls immediately reading `d[n-1]` (`n = 15`: `+13%` to `+20%` cycles, store-to-load forwarding stalls `ls_bad_status2.stli_other` `0.62M -> 2.47M`).
    - Synthetic `+1` ramp `sweep128` (`n = 1..128`): cycles up on `AVX-512` (`-11.29%` insns / `-12.57%` branches, `+14%` to `+20%` cycles), `AVX2` (`-1.84%` / `+3.13%`, `+9%` to `+12%`), `SSE2` (`-1.05%` / `-1.79%`, `+9%` to `+12%`), correlating with `ex_ret_brn_misp`.
    - Both effects pre-exist on `origin/main` for `fx<` loops, where the 1-block tail (vs Phase-1's 4-block tail) cuts `-8.7%` to `-8.9%` insns and `-2.7%` to `-8.4%` cycles.
- **Row Group 3 (Pillar 3 Checked Codec Emitter Benchmarks):** MB/s, ratio, peak `i32-vec` plan memory, validation vs serialization overhead, fallback latency, GC allocation/copy counts, O(N) scaling (`64 KiB` vs `1 MiB` vs `8 MiB`) of `checked-emit-lz4-block` + `plan-lz4-greedy` on `64 B`, `4 KiB`, `64 KiB`, `1 MiB`, `8 MiB` inputs (compressible and incompressible).

### 6.3 Implementation Wave Plan

- **Wave 1 (Design & Unanimous Approval):** unanimous 3-way review (`0C/0H/0M`), land `docs/designs/compiler/alien-vec-tails-alias-design.md`. **Wave 2 (Pillar 1 + Pillar 2 Compiler Implementation):** `src/xa_air_opt_vec_alias.aln` + hooks (`xa_air_opt_loop_vec.aln`, `xa_air_opt_loop_slp.aln`, `xa_air_opt_r6.aln`, `xa_air_opt_loop.aln`, `xa_air_opt_pwf.aln`, `xa_be_a64_api_a.aln`, `xa_be_a64_api_b.aln`); Gates 1-7 + `make check-perf-guard`.
- **Wave 3 (Pillar 3 Checked Emitter + Lean 4.36.0 Proofs):** `lib/algorithms_mods/codec_emit.aln` + `bench/verify/codec/` (Sections 5.2-5.3); Gate 8. **Wave 4 (Ablated Benchmarks, 3-LLM Adversarial Code Audit & Landing):** Section 6.2 benchmarks and size audit, 3-LLM code audit (`0C/0H/0M`), Gates 1-9, [`src/`](../../../src/) push-lock, land on `origin/main`.
