# Expanded TC-Free Leaf C-ABI Exports and Low-Overhead Library Trampolines Design

Status: **Shipped / Archived** (v12 approved; Waves 4A-4G / G2-1..G2-6 on `main`; live docs: [`docs/multi-target.md`](../../multi-target.md), [`docs/cli-and-tooling.md`](../../cli-and-tooling.md)).

## 1. Motivation and Empirical Root Cause

- General-trampoline `--lib --strict-c-abi --strict-types --caps ffi` `(export-c ...)` calls cost `46-49 ns` / `132-141 cyc` (x86-64 Linux `FSGSBASE`: `rdgsbase` + `2x wrgsbase` `~92 cyc` + TLS lookup) vs `~2 ns` for TC-free register-only scalar leaves.
- **1.1 Directional Baseline Hypotheses (Throwaway Microbenchmark Spike):** Zen-4: `~133-141 cyc` `gs:`, `~51-54 cyc` `tc-r15`, `~5-6 cyc` C `-O3` / leaf; reserving `r15` costs `+35.7%` on a 7-param loop, so `--lib-tc=r15` is opt-in. Re-measured on [`bench/leaf_cabi/`](../../../bench/leaf_cabi/).
- **1.2 Nine Mechanically Verified Rejection Causes in Current `origin/main`:** (1) dead `--strict-c-abi` `int` guards; (2) `(l.tc.load i64 sandbox)` in FFI ops; (3) no `l.i64.to.ptr`, `l.load*`/`l.store*`, `<= 64 B` `l.memcpy`; (4) shared `ffcl_*` cold blocks mixing pre-/post-load traps;
  - (5) no carry/overflow/division ops (`l.umulh`, `l.add.c`, `l.sdiv`/`l.udiv`, etc.); (6) `u64 >= 2^60` fallback, no `u64`/`i32`/`u32` returns; (7) callee-saved regs/frames; (8) private `def-` calls; (9) stack args (`7..10`).

## 2. Design Principles and Architectural Scope

- **Zero new AIR opcodes (`+0` AIR-H, `+0` AIR-L):** existing AIR-L/MIR opcodes only; Tier-2 replayable-prefix bailout uses `(trap "leaf_bail")`.
- **Correct-by-construction dual verification:** each clone must pass all three, else it declines to the unchanged general trampoline:
  - (1) unprivileged AIR-L verification (`allow-priv-p = nil`) before backend `("no-tc" "noguard")` attrs attach; (2) independent two-sided translation validator `xa-be-leaf-ub-verify-fn (fn-pre, lfn-unpriv)` re-deriving every rewrite, sort, interval, capability, division witness, return conversion, and replayable-prefix obligation without trusting hints.
  - (3) final post-RA/ISel/peephole MIR verification: frame layout, unwind grammar, zero TC/GC/call leakage, no code motion across bailout cuts.
- **Published equivalence scope:** a fast call is observationally equivalent to `xa_lf_slow_<c-sym>` (return value, semantic traps, `alien_last_error()`, foreign memory effects) whenever the reference attaches successfully and has allocator resources for elided boxing.
- **Exact admission boundary:** Wave 4A removes trampoline overhead only for eligible non-allocating Tier-1 and Tier-2 exports; Wave 4B speeds up all non-leaf/declined exports on all 4 targets, plus opt-in `--lib-tc=r15` on Linux x86-64.

## 3. Wave 4A: Expanded TC-Free Leaf `export-c` Architecture

- **3.1 Unified AIR-L Leaf Pipeline:** x86-64 SysV, Android `tc-r15`, Win64 COFF, AArch64 (Linux/Apple/Android):
  - (1) **Signature gate & representation tags:** one verified tag per parameter (`i64`, `int`, `u64`, `c-ptr`, `i32`, `u32`, `bool`, `f64`); return types `i64`, `int`, `u64`, `c-ptr`, `i32`, `u32`, `bool`, `void`, `f64`. (2) **Optional local helper splicing (`xa-be-leaf-splice-helpers`):** private module-local `def-` helpers spliced into unprivileged `fn-pre`.
  - (3) **Iterative specialization & unboxing (`xa-be-leaf-unbox-air`):** folds sandbox checks under Invariant I1, splits shared `ffcl_*` cold blocks, collapses verified wide-read diamonds (`rt_ffi_read_i64` / `rt_ffi_read_u64_be`, never `rt_ffi_read_i64_fx`) and tautological `-> int` guards, width-safe interval/prefix proofs, Tier 1 vs Tier 2 classification. (4) **Translation validation & MIR emission:** verifies `ref == lfn-unpriv`, attaches `("no-tc" "noguard")`, final MIR verification.
- **3.2 Invariant I1 (`TC[320] != 2`, Counterfactual Equivalence):** every `--lib` entry sets `TC[320] = 3` (never sandbox mode `2`) on the counterfactual slow path, so `(l.tc.load i64 sandbox) == 2` folds to `false` in verified leaf clones (witnessed at slow-body entry by Test #13g on x86-64, Win64, AArch64).
- **3.3 `c-ptr` Contract, Foreign Memory Provenance, Width-Safe Interval Domain, and MIR Allowlists:**
  - **Ordinary foreign-memory & race-free stable-storage C-ABI contract:** every `c-ptr` dereference (`l.load*`/`l.store*`, `l.memcpy`) requires caller-supplied live, sufficiently sized ordinary host memory (non-MMIO, non-volatile, non-atomic) disjoint from the GC heap, TC structs, runtime globals, and leaf frame.
  - Step 3c wide-read collapse (`ffi-read-i64`/`ffi-read-u64-be`, no baseline runtime reread) and `R8e` read-only bailout replays require every accessed foreign byte to stay stable across the call window (no concurrent writes by thread, signal handler, DMA, or shared mapping); pinned by Test #4g and `tests/multi_target/leaf_cabi/leaf_cabi_g2w1.aln`.
  - **Interval domain & MIR allowlists:** models `c-ptr` non-NULL/alignment checks, propagates sound signed/unsigned width-safe intervals without wrapping overflow; final MIR is restricted to verified volatile/framed ALU, load/store, constant `<= 64 B` memcpy, and branch opcodes (`xmm6..xmm15` forbidden on Win64).
- **3.4 Closed Representation Sorts, Representation Tags, Per-`ret` Return Conversion, Translation Validator, and Determinism:** closed parameter tags (`tagged-61-signed`, `tagged-60-unsigned`, `tagged-56-ptr`, `raw-u64-mod`, `raw-f64`, `raw-i32`, `raw-u32`, `raw-bool`), exact per-`ret` C-ABI conversion (including `u64`/`c-ptr` negative rejection), deterministic replay rules (`R1..R18`) in `xa-be-leaf-ub-verify-fn`.
- **3.5 Positive Replayable-Prefix Theorem (Theorem 2 v3) and `(trap "leaf_bail")`:** a Tier-2 leaf may bail out to `xa_lf_slow_<c-sym>` via `(trap "leaf_bail")` only along a proven positive replayable prefix `PRE` (`touched-effect[b] == false`) with zero foreign memory writes, zero irreversible FP/MXCSR/FPSR or observable effects, and incoming C stack argument bytes untouched, except:
  - **Private frame `l.alloca` strict-`PRE` exception:** verified private `'al` stack slots (`1 <= N <= 2048`) accessed via GPR integer loads/stores; scratch is discarded on bailout teardown.
  - **Per-site `R8e` read-only terminal cold-error bailout exception:** read-only GPR integer loads (`i8`/`i16`/`i32`/`i64`) ahead of non-entry terminal cold-error/trap blocks under `wr-touched[b] == false` and the Section 3.3 stable-storage contract (foreign stores, `l.memcpy`, FP/MXCSR ops, unwitnessed division, calls still rejected).
    - Isolated via `ro-err-blks` (AIR) and `.Lleaf_bail_ro_<c-sym>` (MIR) under the 3-state monotone lattice `0 = strict-PRE < 1 = ro-load < 2 = NON_PRE`; pinned by `tests/multi_target/leaf_cabi/leaf_cabi_g2w1.aln`.

### 3.6 Canonical Framed Leaf Layout, Win64 SEH, DWARF CFI, Mach-O, and Tier-2 Save Plan

- **Unified three-symbol contiguous layout across all 4 targets:** (1) global frameless guard `c-sym` checking atomic `rt_lib_leaf_gate == 1` and entry parameter tags (`jne xa_lf_slow_<c-sym>` before clobbering any C arg register), (2) local `STT_FUNC` `xa_lf_fast_<c-sym>`, (3) local `STT_FUNC` `xa_lf_slow_<c-sym>` (extents in non-allocated `.alienlf` metadata).
- **Single checked frame descriptor & Tier-2 raw-arg save plan:** disjoint `arg_save`, callee-saved `<cs_1..k>`, and spill slots (`N <= 4096 B`, `<= 1024 B` for Win64 Tier-2); raw incoming GPR/XMM/FPR args saved before packing; all raw args + `<cs>` restored strictly before raising `rsp`/`sp` on `.Lleaf_bail_<c-sym> -> jmp xa_lf_slow_<c-sym>`.
- **Per-ISA templates:** SysV/Android (`push rbp; mov rbp, rsp; push <cs>; sub rsp, N`, DWARF CFI), Win64 COFF (push-before-sub, SEH `.pdata`/`UNWIND_INFO`, volatile-only XMM temp candidates `(5 4 3 2 1 0)`), AArch64 (`stp x29, x30, [sp, #-16]!; mov x29, sp; sub sp, sp, #N; stp <cs>`, DWARF/Mach-O compact unwind).
- **3.7 Continuation-Aware Wave 4A-2 Module-Local `def-` Helper Splicing:** private `def-` helpers and tail-recursive loops are spliced into `fn-pre` before unboxing and translation validation, so wrapper + loop idioms qualify.
- **3.8 Classifier-Driven Wave 4A-3 Stack-Passed C Arguments (`7..10`):** read directly from caller entry `rsp`/`sp` (`[rbp + 16]` SysV, `[rbp + 48]` Win64, `[x29, #16]` AArch64), not via `TC+512`; up to 10-parameter leaves.

## 4. Wave 4B: General Non-Leaf Trampoline Speedups and Opt-In `--lib-tc=r15`

- **4.1 Wave 4B-0 (Prerequisite) and Wave 4B-1 (All 4 Targets):**
  - **Wave 4B-0 (landed):** balanced `xa-be-x64-tramp-clear-err-onto` in generic `tc-r15` trampolines for exports and static callbacks, fixing `rt_lib_err_active` drift and deleting `xa-be-x64-leaf-patch-r15-err`.
  - **Wave 4B-1 (landed):** skips redundant `wrgsbase`/`ARCH_SET_GS` when `old_gs == tc`; POSIX vs Win64 `rt_lib_enter` fast TLS checks (`pthread_getspecific` / SEH-framed `TlsGetValue`); `mov r15, 7` guarded under `tc-r15`; 4-slot non-reentrant vs 15-slot reentrant TC save paths with inline `TC[70064]` cleanup checks; only classified AArch64 `x0..x7`/`d0..d7` lanes staged.
- **4.2 Wave 4B-2: Opt-In `--lib-tc=r15` Closed Bundle for `x86-64-linux --lib` (Landed):** decouples `xa-tgt-tc-r15-p` from Android; runtime thread start and helpers go through `tc-r15`; `--lib-tc=gs` stays default; incompatible combinations (`!jit`, `--acr --lib`, `--freestanding`, XAO, daemon) rejected fail-closed; a strict `llvm-objdump` static CFG audit (`tests/multi_target/leaf_cabi/leaf_cabi_w4b.aln`) proves zero `%gs` / `wrgsbase` / `arch_prctl(158)` in 100% of `.o` and `.so` functions.
- **4.3 Wave 4B-3: Evaluated and Deferred (ELF Initial-Exec TLS Cache):** `IE` TLS conflicts with `dlopen` shared libraries; TC-free leaves already avoid TLS lookups on eligible hot exports.

## 5. Safety Argument, Verifier Contracts, and Adversarial Test Matrix

- **5.1 Verifier Scope, Memory Safety, and Capability Enforcement:** preserves `--caps ffi`, strict C-ABI checks, stack alignment, nonvolatile registers, DWARF/SEH/Mach-O unwind validity, zero GC rooting hazards (zero allocations in leaf clones).
- **5.2 Adversarial Negative Test Matrix (Mandatory Fail-Closed Verification):** `leaf_cabi_test.aln`, `leaf_cabi_partc_test.aln` and `leaf_cabi_gate_test.aln` in `tests/multi_target/leaf_cabi/` (`leaf_cabi_suites.aln` says which suite runs which group): balanced `tc-r15` callback error clearing, `c-ptr` NULL/bounds/alias faults, post-effect bailout rejection, division-by-zero / `INT64_MIN / -1` traps, Win64 `xmm6..xmm15` 128-bit preservation, DWARF/SEH unwind, counterfactual `TC[320] == 3` witness, `llvm-objdump` GS/syscall mutation kills.

## 6. Benchmark Methodology, Preconditions, and Acceptance Criteria

- **6.1 Exact Kernel Sources, Preconditions, and Qualifying Tiers:** OSS kernels in `bench/leaf_cabi/` (`add1`, `read_u8`, `write_i32`, `pkt_parse`, `u64_mix`, `u64_hash_16`, `buf_diff_32`, `many_regs`, `div_scalar`, allocating baseline), bit-identical vs C `-O3` oracles.
- **6.2 Analytical Targets (Hypotheses, Verified by Wave 4A-1/4A-2/4B Prototypes):** near-C `-O3` parity on Tier-1/Tier-2 leaves (`~1.0x-1.2x` C); `-80+ cyc` on opt-in `--lib-tc=r15` non-leaf calls.
- **6.3 Merge-Blocking Acceptance Criteria and Budget:** each advertised kernel's tier positively qualifies; `.pdata`/DWARF/Mach-O unwind verified; non-allocated `.alienlf` metadata checked; zero `-Os`/default-binary regressions.

## 7. Phased Implementation Wave Plan and Merge-Blocking Gates

- **7.1 Wave 4A-1 Linux x86-64 Verification Scope and Pending Native-Host Sign-offs:** unified AIR-L leaf pipeline, framed leaves, translation validator on Linux x86-64.
- **7.2 Wave 4B Scope, Per-Target Before/After Measurements, and Pending Native-Runner Dispositions:** 4B-0..4B-2 on SysV x86-64, Android `tc-r15`, Win64 COFF, AArch64.
- **7.3 Wave 4C: Leaf C-ABI Coverage Unlocks (Landed):** wide reads, bitwise/shift idioms, framed loops. **7.4 Wave 4D: Zero-Alloc `u64`/`i64` Conversion & Helper-Loop Leaf Unlocks (Landed):** no `u64 >= 2^60` boxing.
- **7.5 Wave 4E: Residual Zero-Alloc Unlocks, 64-Bit `u64` Div/Rem Fast-Path, & Leaf Fast-Entry Alignment (Landed)**.

### 7.7 Wave 4F-3: Win64 Tier-2 Leaf Bailout via the Live `RtlVirtualUnwind` Gate (Landed)

- **Opt-in flag (`--win64-leaf-tier2`):** enables Win64 COFF Tier-2 leaf bailout (default stays fail-closed) with a `1024 B` Tier-2 frame cap (no `op 182` stack probe), `xmm6..xmm15` ban, exact pre-`ret`/`jmp` epilogue grammar, and direct `jmp rel32` (`E9`) bailout to `xa_lf_slow_<c-sym>` outside the fast `.pdata` `[BeginAddress, EndAddress)` range.
- **Live Windows 11 23H2 gate (`bench/leaf_cabi/win64_unwind_live.aln` for `plan`, `check`, `receipt` and `mutate`; `bench/leaf_cabi/win64_unwind_live.py run` on 64-bit Windows):** the live runner single-steps every executed instruction across COFF-mapped and loader-linked DLL images via `RtlLookupFunctionEntry` + `RtlVirtualUnwind` + `RtlUnwindEx` access-violation replay, verifying caller `Rip`/`Rsp`, all 8 nonvolatile GPRs, 128-bit `xmm6..xmm15`, shadow space, TEB `LastError`, zero `TlsGetValue` calls on fast paths, and full native parity. `check` tests that the recorded result is consistent with the plan; it can't test that the result came from a real Windows run, so the receipt's provenance rests on whoever ran `run`.
- **7.8 Untagged Tier-1 Leaves: Raw `c-ptr` Carriers (R11p), Shift-Pair Cancellation (R12), and Induction Descale (R13) (Landed)**; **7.9 Raw Loop-Carried Fixnum Carriers (R14) and Generalized Shift Distribution (R12g) (Landed)** (unboxed across back-edges, `xa-be-leaf-pick-loopraw` variant selection).
- **7.10 Raw-Bool Select Fusion for Let-Bound Compound Bool Phis (R15) (Landed)**; **7.11 Unsigned `u64` Joins of a Signed Read (R3 Under C `-> u64`) (Landed)**; **7.12 Rotated Loop Carriers in the Interval Analysis (Landed)**; **7.13 Return Words of Read Fix.Words (R16) (Landed)**.
- **7.14 Wave G2-1: Per-Site `R8e` Cold-Error Outlining, `<= 2048 B` Stack Scratch (`R5aloop` + `f64-vec`), and Expanded Float/Byte Leaves (Landed)**; **7.15 Wave G2-2: `R3` Dynamic/Loop-Disp Wide Reads, `R5a` `u8-vec` Multi-Byte Words, Wide `.rodata` LUTs, `R5u64` (Landed)**.
- **7.16 Wave G2-3: `R18cse` Pure-Op CSE, Guarded Lockstep `ffi-ptr-add` Induction, `l.cvt.i64.f64`, Dead Caller-Stack Cleanup (Landed)**; **7.17 Wave G2-6: Raw Integer Carriers (`raw-i32-u`/`raw-u32-u`/`raw-i64-61`/`raw-60u`), Shift-Free `R10s`/`R16`, and Narrow Carrier Propagation (Landed)**.

## 8. Review Closure Index

- **8.0a Wave 4A-2 + Wave 4A-1b (B0) Addendum & Round 1/2 Audit Closure (Neon Decision)**: folded into Sections 3 and 7. **8.0 Round 11 Closure Index (Draft v12)**: Round 12 APPROVE (`0C/0H/0M`).
- **8.1 Round 10 Closure Index (Draft v11)**, **8.2 Round 9 Closure Index (Draft v10)**, **8.3 Round 8 Closure Index (Draft v9)**, **8.4 Round 7 Closure Index (Draft v8)**, **8.5 Round 6 Closure Index (Draft v7)**, **8.6 Round 5 Closure Index (Draft v6)**, **8.7 Round 4 Closure Index (Draft v5)**, **8.8 Round 3 Closure Index (Draft v4)**: folded into the specification.
