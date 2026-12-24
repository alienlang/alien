# AIR Pareto Program: Waves 13 and 14 (Multi-Target AIR and Compiler Pareto Frontier)

Status: **Historical Design Record (Partially Shipped)**. On `main`: `W13-A..W13-D`, `W14-B` trap pads, inline AArch64 LSE (`--a64-lse` / `--no-a64-lse`). Unshipped: `--a64-lse=auto` outline atomics (`W14-D` Section 12.1), AArch64 PAC/BTI (`W14-D` Sections 12.2-12.3). Compacted v20 spec.

Related: [AIR](../../air.md), [Wave-T21](wave-t21-design.md), [Debug Info](../../debug-info.md), [Multi-Target](../../multi-target.md), [Refactoring Plan](refactoring-plan.md).

## Table of Contents

Wave 13 tracks: Sections 5-8; Wave 14 tracks: Sections 9-12.

## 0. Decision Summary

- **G1-G3 (Budgets, Size, Parallelism):** cumulative AIR growth `<= +6%` (target), `<= +8` new portable opcodes; `<= 3,000` LOC/file, `<= 150` LOC/fn (`0` waivers); byte-identical scaffolding commits (`W13-0`, `W14-0`) open each wave for disjoint parallel tracks (Section 4).

## 1. Ground Truth

- **1.1 AIR size and opcode baseline:** `c2fbd5a`: 69 `src/xa_air_*.aln` files (140,085 LOC), `src/air/xa_air.aln` (2,259 LOC), 197 portable opcodes, 12 fact forms, 185 `COMPILER_MODULES` (165 core + 20 ACR).
- **1.2 Cold safepoints today:** x86-64 had flag-256 cold safepoints; AArch64 only `l.alloc` flag-257 lowering.
- **1.3 Calls, multi-value and f64 ABI today:** dynamic multi-value returns write `mv-count`/`mv-marker` TC slots (kept by `W13-B`).
- **1.4 Facts and Wave-T21:** Wave-T21 Pillar B (borrows) and Pillar C (`xa-air-lin-eval-stk` H2L linear normalizer) were live (reuse: Section 7.1).
- **1.5 Vectors and floats:** portable SIMD `v.add`/`v.mul`/`v.div`/`v.sqrt` on x86-64 AVX2/SSE2, AArch64 NEON, Wasm32 SIMD128.
- **1.6 Parallel driver, binary size, debug info, atomics:** targets: `-O2` parallel threshold (`128`), per-site duplicate cold trap pads, ELF-only `-g`, LL/SC-only AArch64 atomics.
- **1.7 Baseline drift since `934136e` and live main updates:** reconciled against `3467bbe` and `c2fbd5a` (`v.div`/`v.sqrt`, Pillar C, `xa_air_opt_loop_bw.aln`).

## 2. Guardrails and the AIR Budget

- **2.1 AIR Opcode and LOC Budget Table:** exactly 5 new portable opcodes (Section 8.1; `197 -> 202`) and 2 AIR-H fact forms (`len-lin`, `shape`; `12 -> 14`), under the `+6%` cumulative AIR LOC target.
- **2.2 Every touched file, owner and headroom:** one owning track per file in `src/xa_air_*.aln`, `src/xa_be_*.aln`, `tools/ir_verify/`, `tools/xao_linker/`; caps per Section 0.
- **2.3 Stage-0, R0 and IP hygiene:** new compiler modules (`src/be/wasm/xa_be_wasm_vec.aln`) are Stage-0 compliant (`def`, `let`/`let*`, `->>`, `cond`, zero non-tail self-recursion, `Stage-2 == Stage-3` fixed point), synced across all 6 `COMPILER_MODULES` lists, pure ASCII, zero private identifiers.

## 3. Cross-Cutting Invariants

- **3.1 GC rooting (AIR 6.2):** every live GC `val` across any safepoint (incl. AArch64 flag-256 cold calls, `raw-mv` calls) stays in a counted frame slot or callee-saved root register (`x19..x22` on AArch64, `rbx`/`r13..r15` on x86-64).
- **3.2 Verification:** `alien-ir-verify` covers all new opcodes, facts, AArch64 cold safepoints, frameless trap pads, PAC/BTI prologue/epilogue rules.
- **3.3 Semantics parity:** exact `-O1 == -O2 == GC64K` parity of values, exceptions, IEEE-754 float/FP16 rounding on x86-64, AArch64, Wasm32.
- **3.4 Backtrace and unwind contract (BT):** frameless trap pads (`W14-B`) and outline atomic calls (`W14-D`) keep exact backtrace symbols and unwind frames.

## 4. Track Ownership and Scaffolding

- **4.1 Scaffolding commits:** byte-identical `W13-0`/`W14-0` pre-register all new modules, opcodes, fact forms, flags, hooks.
- **4.2 Wave 13 ownership (pairwise disjoint after W13-0):** `W13-A`, `W13-B`, `W13-C`, `W13-D` own Sections 5-8; `W13-D` also owns `xa_be_wasm_vec.aln`.
- **4.3 Wave 14 ownership (pairwise disjoint after W14-0):** `W14-A`, `W14-B`, `W14-C`, `W14-D` own Sections 9-12.
- **4.4 Integration (W13-Z, W14-Z):** re-run `Stage-2 == Stage-3`, `make check`, multi-target tests, Perf-Guard gates.

## 5. Track W13-A: AArch64 Cold Safepoints

- **5.1 Scope:** direct cold-block safepoint calls (`call`, `call.u`, `call.rt` with MIR safepoint bit `1` still set after `xa-be-a64-nhr-demote-call`) get MIR flag `256`, plus loop-exit call marking; Phase A1 excludes `nogc`, `call.clo`, `handler`/`h.catch.enter`/`h.arena.enter`, sandbox, and `--acr`.
- **5.2 MIR construction:** `xa-be-a64-mir-cold-call` sets flag `256`, dropping the clobber set, when `xa-be-a64-cold-csp-ok-p` holds; `xa-be-a64-build-frame-with-scan` forces a counted frame whenever any flag-256 plan holds a `val` entry.
- **5.3 Register, slot and emission protocol (AArch64):** roots in `x19..x22` stay in registers; volatile live `val`s spill to counted GC save slots around the cold call.
- **5.4 GC root and safepoint proof:** `--gc-size 65536` moving-GC stress: every live `val` across a flag-256 call is scanned and relocated.
- **5.5 Verifier rules and dump binding:** `alien-ir-verify --arch aarch64` checks every flag-256 cold safepoint against emitted code (versioned dump binding).
- **5.6 Tests:** unit, differential, moving-GC, negative verifier tests; AArch64 Linux, Apple, Android.
- **5.7 Acceptance gates:** zero GC rooting failures, verified cold-path spill removal, zero x86-64/Wasm32 regressions.

## 6. Track W13-B: Unboxed Multi-Value and Extended f64 ABI

- **6.1 Raw multi-value returns (B1):** direct-only statically typed `(attrs closed-world raw-mv)` protocol (`rets = (R1..Rk)`, `Ri in {val, i64, f64}`, `2 <= k <= 8`), only via direct `call.u`/`tailcall.u` with identical tail-call rep vectors; zero `mv-count`/`mv-marker` TC writes.
  - GPR lanes: 4 on x86-64, 8 on AArch64; FP lanes: 8 on SysV/AArch64, 6 on Win64; native multi-value on Wasm32.
- **6.2 Extended raw f64 parameters (B2):** unboxed `f64` params in Tier-1 register lanes and framed-callee Tier-2 ABI (closed-world `def-`).
- **6.3 Box-at-sink for audited cold sinks (B3):** `f64` boxing deferred to audited cold error/escape sinks.
- **6.4 Raw-f64 struct accessors across modules (B4):** cross-module unboxed `f64` field loads/stores given known layout metadata.
- **6.5 IPA return-SROA with f64 fields (B5):** returned structs with raw `f64` fields decompose into `raw-mv` FP return lanes.
- **6.6 GC and parity proof:** boxed vs unboxed value/NaN parity and GC root safety on all targets (`-O1 == -O2 == GC64K`).
- **6.7 Tests and gates:** multi-value tail calls, Win64 6-XMM limit, `--trace`/`--check-contracts` opt-out, `no-tc` dynamic-path guards.

## 7. Track W13-C: First-Class AIR-H Type and Refinement Facts

- **7.1 Integration with Wave-T21:** builds on [Wave-T21 Section 2.6](wave-t21-design.md#26-collection-layout-and-erasure) and [Section 4.7](wave-t21-design.md#47-guard-derived-bounds-check-elimination). Newtypes stay erased before AIR (`C-N1` asserts zero `nt:` strings in AIR); borrows remain `(attr bmask B)`.
  - `len-lin` reuses the Pillar C normalizer (`xa-air-lin-eval-stk`, `xa-air-lin-add-term`, `xa-air-lin-sub`, `xa-air-lin-ok-p`, `|n| <= 268,435,454`) via `xa-air-wproof-lin-canon`, feeding H2L BCE strictly after certification.
- **7.2 Fact schema:** zero new opcodes; `(len-lin K (C PEER) ...)` (`|K| < 2^40`, `Ci <= 2^16`, `<= 4` terms) and `(shape NAME)`.
- **7.3 Producers and consumers:** typecheck/H2L emit candidate facts; H2L BCE and shape specialization consume ONLY facts certified by the module-wide checker.
- **7.4 Unchecked entries for exported functions (C3):** dual entry (checked public entry -> unchecked internal worker) only for facts proven at every internal call site.
- **7.5 Proof discipline and verifier rules:** **Facts are never proof:** the module-wide certifier runs on final AIR-H before chunk partitioning and rejects any uncertified or forged fact (`wproof` revalidation + negative verifier tests).
- **7.6 Tests and gates:** normalizer bounds, forged-fact rejection, dual-entry dispatch, `-O1 == -O2` parity.

## 8. Track W13-D: Portable Vector FMA, Dot and FP16

- **8.1 Opcodes (exact definitions):** 5 portable opcodes plus x86-64 MIR opcodes `215..226`:
  - **`v.sdot`:** `(v.sdot acc a b)` where `acc : (vec i32 4)` and `a`, `b` are both `(vec i16 8)` (`m = 2`) or both `(vec i8 16)` (`m = 4`); lane `j = acc[j] + sum_{k<m} a[mj+k]*b[mj+k]` modulo `2^32` with exact products.
  - **`v.f16.widen` / `l.f16.widen`:** exact binary16 -> binary32 widening (`H in {0, 1}` selects lanes `4H..4H+3` of `(vec i16 8)` -> `(vec f32 4)`); NaN preserves its sign and payload (shifted left by 13) with the quiet bit set.
  - **`v.f16.narrow` / `l.f16.narrow`:** binary32 -> binary16 narrowing (`lo`, `hi : (vec f32 4)` -> `(vec i16 8)`), round-to-nearest-even, overflow to infinity, subnormals kept, canonicalizing every NaN to `0x7e00`.
- **8.2 IEEE contract:** exact IEEE-754 binary16 round-to-nearest-even (`FPCR.AHP = 0`, `FPCR.FZ16 = 0`, x86-64 `vcvtps2ph` imm `0`), NaN rules per Section 8.1, integer-only soft fallback helpers, per-target FMA single-rounding / NaN propagation contracts (`l.fma`, `l.fmsub`, `v.fma`).
- **8.3 Lowering table:** x86-64 AVX2/FMA/F16C/AVX-VNNI, scalar/SSE2 fallbacks gated by runtime CPUID; AArch64 NEON `SDOT`/`FMLA`/`FCVTL`/`FCVTN`; Wasm32 SIMD128 (`src/be/wasm/xa_be_wasm_vec.aln`).
- **8.4 Vectorizer recognition:** auto-vectorizes inner int8 dot-product and FP16 widen/narrow loops.
- **8.5 Builtins and tools:** scalar/vector FP16 and dot builtins in compiler, `alien-eval`, `alien-air-eval`, `alien-ir-verify`.
- **8.6 AArch64 FEAT_FP16 peephole:** fuses `v.f16.widen` + FP arithmetic + `v.f16.narrow` when `FEAT_FP16`.
- **8.7 Tests and gates:** exhaustive 65,536-value IEEE binary16 round-trip parity on x86-64, AArch64 (`qemu-aarch64`), Wasm32 (`node`), plus `v.sdot` differential tests.

## 9. Track W14-A: Parallel O2 and Frontend Hot Path

- **9.1 Parallel finish threshold:** `-O2` parallel threshold `128 -> 64` functions.
- **9.2 Work-balanced H/L buckets and determinism:** LPT buckets for parallel AIR-H/AIR-L lowering; byte-identical output across worker counts.
- **9.3 IPA return-SROA cap:** return-SROA candidate scan bounded by block count (no superlinear compile time).
- **9.4 Frontend hot path:** faster frontend scans and symbol lookups (semantics unchanged).

## 10. Track W14-B: Shared Cold Trap Pads

- **10.1 Intra-function trap merge (all targets):** same-kind duplicate cold trap blocks merge at the end of `xa-air-opt-l-fn`.
- **10.2 Frameless trap pads (x86-64 SysV and AArch64; not Win64):** per-chunk shared frameless pads: verified pad ABI, kept noreturn sentinel, sentinel-PC unwind attribution; off on Win64 to preserve SEH epilogue grammar.
- **10.3 Gates:** `-Os`/`-O2` `.text` reductions, exact backtrace line/function parity, `alien-ir-verify` pad checks.

## 11. Track W14-C: Cross-Target Debug Info

- **11.1 Model and targets:** one finalized `layout-v1` address/range model drives `-g` DWARF/CodeView/Wasm for Android ELF64, Apple Mach-O, Win64 COFF, and `wasm32`; `0 B` delta without `-g`.
- **11.2 Gates:** valid debug sections (`readelf`/`dwarfdump`/Wasm name & DWARF) and byte-identical non-`-g` output.

## 12. Track W14-D: AArch64 LSE and PAC BTI Hardening

- **12.1 LSE and outline atomics:**
  - **Shipped (`main`):** compile-time inline LSE vs LL/SC atomics (`src/be/a64/xa_be_a64_isel_b.aln`, `src/xa_comp_mod_obj.aln`, `src/comp/xa_comp_mod_freestanding.aln`) via `--a64-lse` / `--no-a64-lse` (plus target defaults such as Apple A12+ floor); the live CLI rejects `--a64-lse=auto`.
  - **Design / Unshipped (`--a64-lse=auto` outline atomics):** runtime-dispatched helpers called via real `bl` (`bl rt_a64_{cas,ldadd,swp}_al_{4,8}` for 4- and 8-byte `l.cas`/`l.xadd`/`l.xchg`; 1- and 2-byte forms stay inline LL/SC), modeled as non-safepoint all-caller-saved calls in AArch64 MIR/RA.
- **12.2 Branch protection:** **Design / Unshipped.** Opt-in `--a64-branch-protection=none|pac-ret|bti|standard` HINT-space AArch64 PAC (`paciasp`/`autiasp`) and BTI (`bti c`/`bti j`) prologue/epilogue, return-address state model (`U`, `S(sp0)`, `D`, `B(x17)`), CFI `DW_CFA_AARCH64_negate_ra_state`, and landing pads. Until then `tools/ir_verify/xa_irv_a64.aln` (`xav-a64-priv-op-p`) rejects PAC/BTI mnemonics.
- **12.3 Verifier rules (`tools/ir_verify/xa_irv_a64_bp.aln`):** **Design / Unshipped.** `BP-1..BP-3` module checking HINT placement, return-address signing state joins, and BTI landing pads on every indirect branch target once Section 12.2 ships.
- **12.4 Tests and gates:** shipped: `--a64-lse` / `--no-a64-lse` concurrency and encoding checks under `qemu-aarch64`; planned: `--a64-lse=auto` concurrency tests, negative PAC/BTI verifier mutation tests.

## 13. Consolidated Test and Gate Matrix

`Stage-2 == Stage-3` fixed point, `make check`, `make test-lib`, `alien-ir-verify`, AArch64/Wasm32 differential tests, Perf-Guard budgets.

## 14. Documentation Updates

`docs/air.md`, [`docs/internals.md`](../../internals.md), `docs/multi-target.md`, `docs/debug-info.md` (linked above), [`docs/cli-and-tooling.md`](../../cli-and-tooling.md).

## 15. Non-Goals, Risks and Rejected Alternatives

Rejected: trusting unverified AIR facts, `mv-count` pollution of `raw-mv` paths, Win64 frameless trap pads, opcode sprawl beyond the `+20%` guardrail.

## 16. Open Questions for Review

Archived: all resolved before v20 sign-off.

## 17. Review Resolution Ledger (R1 to R19)

R1-R19 findings (flag-storage binding, block-anchored witnesses, `W13-A..W14-D` verifier contracts, baseline drift through `c2fbd5a`) are folded in above.
