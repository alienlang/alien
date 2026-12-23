# AIR Pareto Program: Waves 13 and 14 (Multi-Target AIR and Compiler Pareto Frontier)

Status: **Historical Design Record (Partially Shipped)** (IMPLEMENTED: Wave 13 tracks `W13-A..W13-D` plus Wave 14 shared cold trap pads (`W14-B`) and compile-time inline AArch64 LSE (`--a64-lse` / `--no-a64-lse`) landed on `main`; `--a64-lse=auto` outline-atomic helpers (`W14-D` Section 12.1) and AArch64 PAC/BTI branch protection (`W14-D` Sections 12.2-12.3) remain unshipped design scope; historical v20 specification compacted for reference).

Related specifications: [AIR](../../air.md), [Wave-T21 Design](wave-t21-design.md), [Debug Info](../../debug-info.md), [Multi-Target Guide](../../multi-target.md), [Refactoring Plan](refactoring-plan.md).

## Table of Contents

- [0. Decision Summary](#0-decision-summary)
- [1. Ground Truth](#1-ground-truth)
- [2. Guardrails and the AIR Budget](#2-guardrails-and-the-air-budget)
- [3. Cross-Cutting Invariants](#3-cross-cutting-invariants)
- [4. Track Ownership and Scaffolding](#4-track-ownership-and-scaffolding)
- [5. Track W13-A: AArch64 Cold Safepoints](#5-track-w13-a-aarch64-cold-safepoints)
- [6. Track W13-B: Unboxed Multi-Value and Extended f64 ABI](#6-track-w13-b-unboxed-multi-value-and-extended-f64-abi)
- [7. Track W13-C: First-Class AIR-H Type and Refinement Facts](#7-track-w13-c-first-class-air-h-type-and-refinement-facts)
- [8. Track W13-D: Portable Vector FMA, Dot and FP16](#8-track-w13-d-portable-vector-fma-dot-and-fp16)
- [9. Track W14-A: Parallel O2 and Frontend Hot Path](#9-track-w14-a-parallel-o2-and-frontend-hot-path)
- [10. Track W14-B: Shared Cold Trap Pads](#10-track-w14-b-shared-cold-trap-pads)
- [11. Track W14-C: Cross-Target Debug Info](#11-track-w14-c-cross-target-debug-info)
- [12. Track W14-D: AArch64 LSE and PAC BTI Hardening](#12-track-w14-d-aarch64-lse-and-pac-bti-hardening)
- [13. Consolidated Test and Gate Matrix](#13-consolidated-test-and-gate-matrix)
- [14. Documentation Updates](#14-documentation-updates)
- [15. Non-Goals, Risks and Rejected Alternatives](#15-non-goals-risks-and-rejected-alternatives)
- [16. Open Questions for Review](#16-open-questions-for-review)
- [17. Review Resolution Ledger (R1 to R19)](#17-review-resolution-ledger-r1-to-r19)

---

## 0. Decision Summary

- **G1-G3 (Budgets, Size, Parallelism):** cumulative AIR growth capped (`<= +6%` target, `<= +8` new portable opcodes), strict `<= 3,000` LOC/file and `<= 150` LOC/fn caps (`0` waivers), byte-identical scaffolding commits (`W13-0`, `W14-0`) opening each wave for disjoint parallel tracks.
- **W13-A:** AArch64 cold-block direct safepoint calls (`call`, `call.u`, `call.rt` with MIR flag `256` after NHR demotion) + loop-exit call marking + `alien-ir-verify --arch aarch64` dump-bound verification.
- **W13-B:** direct-only statically typed raw multi-value returns (`raw-mv`, `2 <= k <= 8`) for closed-world `def-`, extended raw `f64` parameter ABI (Tier 1 register + Tier 2 framed), audited box-at-sink, cross-module raw-`f64` struct accessors, and IPA return-SROA with `f64` fields.
- **W13-C:** two AIR-H fact forms (`(len-lin K (C PEER) ...)` and `(shape NAME)`), zero new opcodes, module-wide certifier before chunk partitioning (facts are never trusted without proof), building directly on [Wave-T21 Section 2.6](wave-t21-design.md#26-collection-layout-and-erasure) and [Section 4.7](wave-t21-design.md#47-guard-derived-bounds-check-elimination).
- **W13-D:** five portable opcodes (`v.sdot`, `v.f16.widen`, `v.f16.narrow`, `l.f16.widen`, `l.f16.narrow`) plus x86-64 MIR opcodes `215..226`, IEEE FP16/FMA contracts, AArch64 `FEAT_FP16` peepholes, and Wasm32 SIMD128 lowering (`src/xa_be_wasm_vec.aln`).
- **W14-A:** `-O2` parallel finish threshold `128 -> 64`, LPT-balanced H/L buckets, return-SROA block cap, deterministic worker-count testing, and frontend hot-path speedups.
- **W14-B:** intra-function AIR-L trap merging (all targets) + per-chunk frameless trap pads on x86-64 SysV and AArch64 with sentinel-PC unwind parity (not Win64).
- **W14-C:** `-g` cross-target debug info for Android ELF64, Apple Mach-O, Win64 COFF, and `wasm32` from one shared finalized `layout-v1` model (`0 B` delta without `-g`).
- **W14-D:** `--a64-lse=auto` outline atomics (`l.cas`, `l.xadd`, `l.xchg`) as real `bl` calls + AArch64 PAC/BTI branch protection (`tools/ir_verify/xa_irv_a64_bp.aln`).

---

## 1. Ground Truth

### 1.1 AIR size and opcode baseline

Baseline at `1e7523e`: 69 `src/xa_air_*.aln` files (140,085 LOC), `src/xa_air.aln` (2,259 LOC), 197 portable opcodes, 12 fact forms, and 185 `COMPILER_MODULES` (165 core + 20 ACR).

### 1.2 Cold safepoints today

x86-64 already supported flag-256 cold safepoints; AArch64 only supported `l.alloc` flag-257 lowering prior to `W13-A`.

### 1.3 Calls, multi-value and f64 ABI today

Dynamic multi-value returns wrote `mv-count`/`mv-marker` into TC slots; `W13-B` adds direct statically typed `raw-mv` returns for closed-world `def-` callees without touching dynamic paths.

### 1.4 Facts and Wave-T21

Wave-T21 Pillar B (borrows) and Pillar C (`xa-air-lin-eval-stk` H2L linear normalizer) were live on `main`; `W13-C` reuses the pure normalizer for certified module-wide `len-lin` facts while keeping newtypes erased before AIR.

### 1.5 Vectors and floats

Built on existing `v.add`/`v.mul`/`v.div`/`v.sqrt` portable SIMD opcodes across x86-64 AVX2/SSE2, AArch64 NEON, and Wasm32 SIMD128.

### 1.6 Parallel driver, binary size, debug info, atomics

Identified `-O2` parallel threshold (`128`), duplicate per-site cold trap pads, ELF-only `-g` coverage, and LL/SC-only AArch64 atomics as the Wave 14 targets.

### 1.7 Baseline drift since `c5753d2` and live main updates

Reconciled against `4eddf5d` and `1e7523e` (`v.div`/`v.sqrt`, Pillar C, `xa_air_opt_loop_bw.aln`) prior to Wave 13 launch.

---

## 2. Guardrails and the AIR Budget

### 2.1 AIR Opcode and LOC Budget Table

Added strictly 5 portable opcodes (`v.sdot`, `v.f16.widen`, `v.f16.narrow`, `l.f16.widen`, `l.f16.narrow`, `197 -> 202`) and 2 AIR-H fact forms (`len-lin`, `shape`, `12 -> 14`), staying well under the `+6%` cumulative AIR LOC target.

### 2.2 Every touched file, owner and headroom

Assigned single-track ownership across `src/xa_air_*.aln`, `src/xa_be_*.aln`, `tools/ir_verify/`, and `tools/xao_linker/`, keeping every file `<= 3,000` LOC and every function `<= 150` LOC (`0` waivers).

### 2.3 Stage-0, R0 and IP hygiene

All new compiler modules (`src/xa_be_wasm_vec.aln`) obey Stage-0 compliance (`def`, `let`/`let*`, `->>`, `cond`, zero non-tail self-recursion, `Stage-2 == Stage-3` fixed point), synced across all 6 `COMPILER_MODULES` lists, pure ASCII, zero private identifiers.

---

## 3. Cross-Cutting Invariants

### 3.1 GC rooting (AIR 6.2)

Every live GC `val` across any safepoint (including AArch64 flag-256 cold calls and `raw-mv` calls) remains in a counted frame slot or callee-saved root register (`x19..x22` on AArch64, `rbx`/`r13..r15` on x86-64).

### 3.2 Verification

Extended `alien-ir-verify` across all new opcodes, facts, AArch64 cold safepoints, frameless trap pads, and PAC/BTI prologue/epilogue rules.

### 3.3 Semantics parity

Preserves exact `-O1 == -O2 == GC64K` parity on values, exceptions, and IEEE-754 float/FP16 rounding across x86-64, AArch64, and Wasm32.

### 3.4 Backtrace and unwind contract (BT)

Frameless trap pads (`W14-B`) and outline atomic calls (`W14-D`) preserve exact backtrace symbol attribution and stack-unwinding frames.

---

## 4. Track Ownership and Scaffolding

### 4.1 Scaffolding commits

Byte-identical `W13-0` and `W14-0` scaffolding commits pre-registered all new modules, opcodes, fact forms, flags, and hooks before parallel tracks branched.

### 4.2 Wave 13 ownership (pairwise disjoint after W13-0)

Disjoint ownership across `W13-A` (AArch64 cold safepoints), `W13-B` (raw-mv & f64 ABI), `W13-C` (AIR-H facts & certifier), and `W13-D` (vector FMA/dot/FP16 + `xa_be_wasm_vec.aln`).

### 4.3 Wave 14 ownership (pairwise disjoint after W14-0)

Disjoint ownership across `W14-A` (parallel `-O2`), `W14-B` (shared cold trap pads), `W14-C` (cross-target `-g`), and `W14-D` (AArch64 LSE + PAC/BTI).

### 4.4 Integration (W13-Z, W14-Z)

Consolidated integration commits re-ran `Stage-2 == Stage-3`, `make check`, multi-target tests, and Perf-Guard gates.

---

## 5. Track W13-A: AArch64 Cold Safepoints

### 5.1 Scope

Converts direct cold-block safepoint calls (`call`, `call.u`, `call.rt` with MIR safepoint bit `1` still set after `xa-be-a64-nhr-demote-call`) to MIR flag `256` on AArch64 and enables loop-exit call marking; excludes `nogc`, `call.clo`, `handler`/`h.catch.enter`/`h.arena.enter`, sandbox, and `--acr` in Phase A1.

### 5.2 MIR construction

`xa-be-a64-mir-cold-call` sets flag `256` and drops the clobber set when `xa-be-a64-cold-csp-ok-p` holds; `xa-be-a64-build-frame-with-scan` forces a counted frame whenever any flag-256 plan holds a `val` entry.

### 5.3 Register, slot and emission protocol (AArch64)

Callee-saved roots (`x19..x22`) stay in registers; volatile live `val`s spill into counted GC save slots around the cold call and reload after return.

### 5.4 GC root and safepoint proof

Verified under `--gc-size 65536` moving-GC stress tests that every live `val` across a flag-256 call is scanned and updated on relocation.

### 5.5 Verifier rules and dump binding

`alien-ir-verify --arch aarch64` validates every flag-256 cold safepoint against emitted machine code via versioned dump binding.

### 5.6 Tests

Unit, differential, moving-GC, and negative verifier tests across AArch64 Linux, Apple, and Android descriptors.

### 5.7 Acceptance gates

Zero GC rooting failures, verified cold-path spill elimination, and zero regressions on x86-64/Wasm32.

---

## 6. Track W13-B: Unboxed Multi-Value and Extended f64 ABI

### 6.1 Raw multi-value returns (B1)

Direct-only statically typed `(attrs closed-world raw-mv)` protocol (`rets = (R1..Rk)`, `Ri in {val, i64, f64}`, `2 <= k <= 8`), reached solely via direct `call.u`/`tailcall.u` with identical tail-call rep vectors and zero `mv-count`/`mv-marker` TC writes (GPR lanes: 4 on x86-64, 8 on AArch64; FP lanes: 8 on SysV/AArch64, 6 on Win64; native multi-value on Wasm32).

### 6.2 Extended raw f64 parameters (B2)

Extends unboxed `f64` parameter passing across Tier-1 register lanes and framed-callee Tier-2 ABI for closed-world `def-` functions.

### 6.3 Box-at-sink for audited cold sinks (B3)

Delays `f64` boxing to audited cold error/escape sinks rather than boxing on hot loop paths.

### 6.4 Raw-f64 struct accessors across modules (B4)

Enables cross-module unboxed `f64` struct field loads and stores when layout metadata is known.

### 6.5 IPA return-SROA with f64 fields (B5)

Extends IPA return-SROA to decompose returned structs containing raw `f64` fields directly into `raw-mv` FP return lanes.

### 6.6 GC and parity proof

Guarantees exact boxed vs unboxed value/NaN parity and GC root safety across all targets (`-O1 == -O2 == GC64K`).

### 6.7 Tests and gates

Covers multi-value tail calls, Win64 6-XMM limit, `--trace`/`--check-contracts` opt-out, and `no-tc` dynamic-path guards.

---

## 7. Track W13-C: First-Class AIR-H Type and Refinement Facts

### 7.1 Integration with Wave-T21

Newtypes stay erased before AIR (`C-N1` asserts zero `nt:` strings in AIR); borrows remain `(attr bmask B)`; `len-lin` reuses Wave-T21 Pillar C's pure normalizer (`xa-air-lin-eval-stk`, `xa-air-lin-add-term`, `xa-air-lin-sub`, `xa-air-lin-ok-p`, `|n| <= 268,435,454`) via `xa-air-wproof-lin-canon` to feed H2L BCE strictly after certification.

### 7.2 Fact schema

Adds two fact forms: `(len-lin K (C PEER) ...)` (`|K| < 2^40`, `Ci <= 2^16`, `<= 4` terms) and `(shape NAME)`.

### 7.3 Producers and consumers

Typecheck/H2L producers emit candidate facts; H2L BCE and shape specialization consume ONLY facts certified by the module-wide proof checker.

### 7.4 Unchecked entries for exported functions (C3)

Generates dual-entry workers (checked public entry -> unchecked internal worker) only for facts proven at every internal call site.

### 7.5 Proof discipline and verifier rules

**Facts are never proof:** module-wide certifier runs on final AIR-H before chunk partitioning and rejects any uncertified or forged fact (`wproof` revalidation + negative verifier tests).

### 7.6 Tests and gates

Covers normalizer arithmetic edge bounds, forged-fact rejection, dual-entry worker dispatch, and `-O1 == -O2` parity.

---

## 8. Track W13-D: Portable Vector FMA, Dot and FP16

### 8.1 Opcodes (exact definitions)

Adds 5 portable opcodes plus x86-64 MIR opcodes `215..226`:
- **`v.sdot`:** `(v.sdot acc a b)` where `acc : (vec i32 4)` and `a`, `b` are both `(vec i16 8)` (`m = 2`) or both `(vec i8 16)` (`m = 4`); lane `j = acc[j] + sum_{k<m} a[mj+k]*b[mj+k]` modulo `2^32` with exact products.
- **`v.f16.widen` / `l.f16.widen`:** exact binary16 -> binary32 widening (`H in {0, 1}` selects lanes `4H..4H+3` of `(vec i16 8)` -> `(vec f32 4)`); NaN preserves its sign and payload (shifted left by 13) with the quiet bit set.
- **`v.f16.narrow` / `l.f16.narrow`:** binary32 -> binary16 narrowing (`lo`, `hi : (vec f32 4)` -> `(vec i16 8)`), round-to-nearest-even, overflow to infinity, subnormals kept, canonicalizing every NaN to `0x7e00`.

### 8.2 IEEE contract

Defines exact IEEE-754 binary16 round-to-nearest-even (`FPCR.AHP = 0`, `FPCR.FZ16 = 0`, x86-64 `vcvtps2ph` imm `0`), exact widened NaN sign/payload preservation vs narrowed NaN canonicalization to `0x7e00`, integer-only soft fallback helpers, and per-target FMA single-rounding / NaN propagation contracts (`l.fma`, `l.fmsub`, `v.fma`) across all targets.

### 8.3 Lowering table

Maps opcodes cleanly across x86-64 (AVX2/FMA/F16C/AVX-VNNI with scalar/SSE2 fallbacks gated by runtime CPUID feature flags), AArch64 (NEON `SDOT`/`FMLA`/`FCVTL`/`FCVTN`), and Wasm32 SIMD128 (`src/xa_be_wasm_vec.aln`).

### 8.4 Vectorizer recognition

Auto-vectorizes inner int8 dot-product and FP16 widen/narrow loops into the portable vector opcodes.

### 8.5 Builtins and tools

Exposes scalar/vector FP16 and dot builtins consistently across compiler, `alien-eval`, `alien-air-eval`, and `alien-ir-verify`.

### 8.6 AArch64 FEAT_FP16 peephole

Fuses `v.f16.widen` + FP arithmetic + `v.f16.narrow` cleanly on AArch64 targets supporting `FEAT_FP16`.

### 8.7 Tests and gates

Exhaustive 65,536-value IEEE binary16 round-trip parity across x86-64, AArch64 (`qemu-aarch64`), and Wasm32 (`node`), plus `v.sdot` differential tests.

---

## 9. Track W14-A: Parallel O2 and Frontend Hot Path

### 9.1 Parallel finish threshold

Lowered `-O2` parallel worker threshold from `128` to `64` functions.

### 9.2 Work-balanced H/L buckets and determinism

Longest-Processing-Time (LPT) bucket scheduling for parallel AIR-H/AIR-L lowering with byte-identical output verified across varying worker counts.

### 9.3 IPA return-SROA cap

Bounded return-SROA candidate inspection by block count to eliminate superlinear compile-time spikes on huge functions.

### 9.4 Frontend hot path

Optimized hot frontend scans and symbol lookups without altering language semantics.

---

## 10. Track W14-B: Shared Cold Trap Pads

### 10.1 Intra-function trap merge (all targets)

Merges duplicate cold trap blocks of identical trap kind at the end of `xa-air-opt-l-fn` across all targets.

### 10.2 Frameless trap pads (x86-64 SysV and AArch64; not Win64)

Shares per-chunk frameless trap pads with a verified pad ABI, kept noreturn sentinel, and sentinel-PC unwind attribution (explicitly disabled on Win64 to preserve SEH epilogue grammar).

### 10.3 Gates

Verifies `-Os` and `-O2` `.text` size reductions, exact backtrace line/function parity, and `alien-ir-verify` pad checks.

---

## 11. Track W14-C: Cross-Target Debug Info

### 11.1 Model and targets

Unified finalized `layout-v1` address/range model driving `-g` DWARF/CodeView/Wasm debug emission across Android ELF64, Apple Mach-O, Win64 COFF, and `wasm32` with `0 B` delta when `-g` is absent.

### 11.2 Gates

Verifies debug section validity (`readelf`/`dwarfdump`/Wasm name & DWARF sections) and byte-identical non-`-g` output.

---

## 12. Track W14-D: AArch64 LSE and PAC BTI Hardening

### 12.1 LSE and outline atomics

- **Shipped (`main`):** compile-time inline AArch64 LSE vs LL/SC atomic selection (`src/xa_be_a64_isel_b.aln`, `src/xa_comp_mod_obj.aln`, `src/xa_comp_mod_freestanding.aln`) controlled by `--a64-lse` / `--no-a64-lse` (plus target defaults such as Apple A12+ floor); live CLI rejects `--a64-lse=auto`.
- **Design / Unshipped (`--a64-lse=auto` outline atomics):** proposed runtime-dispatched outline atomic helpers (`bl rt_a64_{cas,ldadd,swp}_al_{4,8}` for 4- and 8-byte `l.cas`/`l.xadd`/`l.xchg`, leaving 1- and 2-byte forms inline LL/SC, modeled conservatively as non-safepoint all-caller-saved calls in AArch64 MIR/RA). Not yet implemented on `main`.

### 12.2 Branch protection

**Status: Design / Unshipped.** Planned opt-in `--a64-branch-protection=none|pac-ret|bti|standard` HINT-space AArch64 PAC (`paciasp`/`autiasp`) and BTI (`bti c`/`bti j`) prologue/epilogue, return-address state model (`U`, `S(sp0)`, `D`, `B(x17)`), CFI `DW_CFA_AARCH64_negate_ra_state`, and landing-pad design. Not yet implemented: `tools/ir_verify/xa_irv_a64.aln` (`xav-a64-priv-op-p`) continues to reject PAC/BTI mnemonics until this sub-track ships.

### 12.3 Verifier rules (`tools/ir_verify/xa_irv_a64_bp.aln`)

**Status: Design / Unshipped.** Planned `BP-1..BP-3` verifier module (not yet created on `main`) to check HINT placement, return-address signing state joins, and BTI landing pads on every indirect branch target once Section 12.2 ships.

### 12.4 Tests and gates

Covers shipped compile-time inline `--a64-lse` / `--no-a64-lse` AArch64 concurrency and encoding checks under `qemu-aarch64` (plus planned `--a64-lse=auto` outline-atomic concurrency tests and negative PAC/BTI verifier mutation tests once those unshipped sub-tracks land).

---

## 13. Consolidated Test and Gate Matrix

Enforced via `Stage-2 == Stage-3` bootstrap fixed point, `make check`, `make test-lib`, `alien-ir-verify`, cross-target AArch64/Wasm32 differential tests, and Perf-Guard budgets.

---

## 14. Documentation Updates

Live documentation updated across [`docs/air.md`](../../air.md), [`docs/internals.md`](../../internals.md), [`docs/multi-target.md`](../../multi-target.md), [`docs/debug-info.md`](../../debug-info.md), and [`docs/cli-and-tooling.md`](../../cli-and-tooling.md).

---

## 15. Non-Goals, Risks and Rejected Alternatives

Explicitly rejected unverified trust in AIR facts, dynamic `mv-count` pollution of `raw-mv` paths, Win64 frameless trap pads, and speculative IR opcode sprawl beyond the `+20%` guardrail.

---

## 16. Open Questions for Review

Archived: all pre-implementation review questions were resolved before v20 sign-off and Wave 13/14 landing.

---

## 17. Review Resolution Ledger (R1 to R19)

Archived: Rounds 1 through 19 tripartite adversarial review findings (covering flag-storage binding, block-anchored witnesses, `W13-A..W14-D` verifier contracts, and baseline drift updates through `1e7523e`) were folded into the final specification above and implemented on `main`. Full round-by-round history remains in git history prior to Wave D compaction.
