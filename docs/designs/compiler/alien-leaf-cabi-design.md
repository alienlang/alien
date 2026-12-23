# Expanded TC-Free Leaf C-ABI Exports and Low-Overhead Library Trampolines Design

Status: **Shipped / Archived Historical Design Record** (v12 unanimously approved across Opus, Sol, and Neon, plus Waves 4A-4G / G2-1..G2-6 landed on `main`; see live user documentation in [`docs/multi-target.md`](../../multi-target.md) and [`docs/cli-and-tooling.md`](../../cli-and-tooling.md)).

---

## 1. Motivation and Empirical Root Cause

Alien's `--lib` object mode exports functions to C/C++ via `(export-c ...)`. Pure register-only scalar exports already took a TC-free leaf entry (`~2 ns`), whereas most real `--lib --strict-c-abi --strict-types --caps ffi` exports (packet parsers, varint codecs, checksums, buffer scanners, table lookups) fell back to the general trampoline (`46-49 ns` / `132-141 cyc` on x86-64 Linux with `FSGSBASE` due to `rdgsbase` + `2x wrgsbase` round-trip costing `~92 cyc` plus TLS lookup).

### 1.1 Directional Baseline Hypotheses (Throwaway Microbenchmark Spike)

Initial Zen-4 Linux microbenchmarking decomposed general-trampoline overhead (`~133-141 cyc` for `gs:` vs `~51-54 cyc` for `tc-r15` vs `~5-6 cyc` for C `-O3` / TC-free leaf), also quantifying the long-loop register-pressure trade-off of reserving `r15` (`+35.7%` on a 7-param loop, motivating TC-free leaves as the primary win and keeping `--lib-tc=r15` opt-in). All acceptance measurements were re-run on committed sources in [`bench/leaf_cabi/`](../../../bench/leaf_cabi/).

### 1.2 Nine Mechanically Verified Rejection Causes in Current `origin/main`

Nine bottlenecks previously declined leaf qualification: (1) dead `--strict-c-abi` `int` entry guards, (2) `(l.tc.load i64 sandbox)` in inline FFI ops, (3) missing foreign memory ops (`l.i64.to.ptr`, `l.load*`/`l.store*`, `<= 64 B` `l.memcpy`), (4) shared `ffcl_*` cold blocks mixing pre-load and post-load traps, (5) missing `u64`/carry/overflow/division ops (`l.umulh`, `l.add.c`, `l.sdiv`/`l.udiv`, etc.), (6) `u64 >= 2^60` fallback and missing `u64`/`i32`/`u32` return types, (7) rejection of callee-saved registers and stack frames, (8) rejection of private `def-` loop/helper calls, and (9) stack-passed C arguments (`7..10`).

---

## 2. Design Principles and Architectural Scope

- **Zero new AIR opcodes (`+0` AIR-H, `+0` AIR-L):** reuses existing AIR-L and target MIR opcodes; Tier-2 replayable-prefix bailout uses `(trap "leaf_bail")`.
- **Correct-by-construction dual verification:** every synthesized clone passes (1) unprivileged AIR-L verification (`allow-priv-p = nil`) before attaching backend `("no-tc" "noguard")` attrs, (2) independent two-sided translation validator `xa-be-leaf-ub-verify-fn (fn-pre, lfn-unpriv)` re-deriving every rewrite, sort, interval, capability, division witness, return conversion, and replayable-prefix obligation without trusting hints, and (3) final post-RA/ISel/peephole MIR verification confirming frame layout, unwind grammar, zero TC/GC/call leakage, and no code motion across bailout cuts. Any failure declines cleanly to the unchanged general trampoline.
- **Published equivalence scope:** a fast call is observationally equivalent to `xa_lf_slow_<c-sym>` (return value, semantic traps, `alien_last_error()`, foreign memory effects) whenever the reference attaches successfully and has allocator resources for elided boxing.
- **Exact admission boundary:** Wave 4A eliminates trampoline overhead strictly for eligible non-allocating Tier-1 and Tier-2 exports; Wave 4B accelerates all non-leaf/declined exports across all 4 targets plus opt-in `--lib-tc=r15` on Linux x86-64.

---

## 3. Wave 4A: Expanded TC-Free Leaf `export-c` Architecture

### 3.1 Unified AIR-L Leaf Pipeline

Across x86-64 SysV, Android `tc-r15`, Win64 COFF, and AArch64 (Linux/Apple/Android):
1. **Signature gate & representation tags:** assigns each parameter (`i64`, `int`, `u64`, `c-ptr`, `i32`, `u32`, `bool`, `f64`) one verified tag and validates return types (`i64`, `int`, `u64`, `c-ptr`, `i32`, `u32`, `bool`, `void`, `f64`).
2. **Optional local helper splicing (`xa-be-leaf-splice-helpers`):** splices private module-local `def-` helpers into unprivileged `fn-pre`.
3. **Iterative specialization & unboxing (`xa-be-leaf-unbox-air`):** folds sandbox checks under Invariant I1, splits shared `ffcl_*` cold blocks, collapses verified wide-read diamonds (`rt_ffi_read_i64` / `rt_ffi_read_u64_be`, never `rt_ffi_read_i64_fx`) and tautological `-> int` guards, runs width-safe interval/prefix proofs, and classifies Tier 1 vs Tier 2.
4. **Translation validation & MIR emission:** verifies `ref == lfn-unpriv`, attaches `("no-tc" "noguard")`, and runs final MIR verification.

### 3.2 Invariant I1 (`TC[320] != 2`, Counterfactual Equivalence)

Because every `--lib` entry initializes `TC[320] = 3` (never sandbox mode `2`) on the counterfactual slow path, `(l.tc.load i64 sandbox) == 2` folds safely to `false` inside verified leaf clones (witnessed live at slow-body entry by Test #13g across x86-64, Win64, and AArch64).

### 3.3 `c-ptr` Contract, Foreign Memory Provenance, Width-Safe Interval Domain, and MIR Allowlists

- **Ordinary foreign-memory & race-free stable-storage C-ABI contract:** every `c-ptr` dereference (`l.load*`/`l.store*`, `l.memcpy`) requires caller-supplied live, sufficiently sized ordinary host memory (non-MMIO, non-volatile, non-atomic) disjoint from Alien's GC heap, TC structs, runtime globals, and leaf frame. Both Step 3c wide-read collapse (`ffi-read-i64`/`ffi-read-u64-be`, avoiding the baseline runtime reread) and `R8e` read-only bailout replays require every accessed foreign byte to remain stable across the call window (no concurrent writes from another thread, signal handler, DMA, or shared mapping), pinned by Test #4g and `tests/multi_target/leaf_cabi_g2w1.aln`.
- **Interval domain & MIR allowlists:** models `c-ptr` non-NULL/alignment checks, propagates sound signed/unsigned width-safe intervals without wrapping overflow, and restricts final MIR strictly to verified volatile/framed ALU, load/store, constant `<= 64 B` memcpy, and branch opcodes (forbidding `xmm6..xmm15` on Win64).

### 3.4 Closed Representation Sorts, Representation Tags, Per-`ret` Return Conversion, Translation Validator, and Determinism

Defines closed parameter tags (`tagged-61-signed`, `tagged-60-unsigned`, `tagged-56-ptr`, `raw-u64-mod`, `raw-f64`, `raw-i32`, `raw-u32`, `raw-bool`), exact per-`ret` C-ABI conversion rules (including `u64`/`c-ptr` negative rejection), and deterministic replay rules (`R1..R18`) inside `xa-be-leaf-ub-verify-fn`.

### 3.5 Positive Replayable-Prefix Theorem (Theorem 2 v3) and `(trap "leaf_bail")`

A Tier-2 leaf may bail out to `xa_lf_slow_<c-sym>` via `(trap "leaf_bail")` strictly along a proven positive replayable prefix `PRE` (`touched-effect[b] == false`) performing zero foreign memory writes, zero irreversible FP/MXCSR/FPSR or observable effects, and preserving all incoming C stack argument bytes untouched, with two narrow verified exceptions:
- **Private frame `l.alloca` strict-`PRE` exception:** verified private `'al` stack slots (`1 <= N <= 2048`) accessed via GPR integer loads/stores whose scratch storage is discarded cleanly on bailout teardown.
- **Per-site `R8e` read-only terminal cold-error bailout exception:** admits read-only GPR integer loads (`i8`/`i16`/`i32`/`i64`) ahead of non-entry terminal cold-error/trap blocks under `wr-touched[b] == false` and Section 3.3's ordinary stable-storage contract (still rejecting foreign stores, `l.memcpy`, FP/MXCSR ops, unwitnessed division, and calls). Isolated in AIR via `ro-err-blks` and in MIR via `.Lleaf_bail_ro_<c-sym>` under the 3-state monotone lattice `0 = strict-PRE < 1 = ro-load < 2 = NON_PRE`, pinned by `tests/multi_target/leaf_cabi_g2w1.aln`.

### 3.6 Canonical Framed Leaf Layout, Win64 SEH, DWARF CFI, Mach-O, and Tier-2 Save Plan

- **Unified three-symbol contiguous layout across all 4 targets:** (1) global frameless guard `c-sym` checking atomic `rt_lib_leaf_gate == 1` and entry parameter tags (`jne xa_lf_slow_<c-sym>` before clobbering any C arg register), (2) local `STT_FUNC` `xa_lf_fast_<c-sym>`, and (3) local `STT_FUNC` `xa_lf_slow_<c-sym>` (extents recorded in non-allocated `.alienlf` metadata).
- **Single checked frame descriptor & Tier-2 raw-arg save plan:** allocates disjoint `arg_save`, callee-saved `<cs_1..k>`, and spill slots (`N <= 4096 B`, lowered to `<= 1024 B` for Win64 Tier-2); saves raw incoming GPR/XMM/FPR args before packing and restores all raw args + `<cs>` strictly before raising `rsp`/`sp` on `.Lleaf_bail_<c-sym> -> jmp xa_lf_slow_<c-sym>`.
- **Per-ISA templates:** SysV/Android (`push rbp; mov rbp, rsp; push <cs>; sub rsp, N`, DWARF CFI), Win64 COFF (push-before-sub, SEH `.pdata`/`UNWIND_INFO`, volatile-only XMM temp candidates `(5 4 3 2 1 0)`), and AArch64 (`stp x29, x30, [sp, #-16]!; mov x29, sp; sub sp, sp, #N; stp <cs>`, DWARF/Mach-O compact unwind).

### 3.7 Continuation-Aware Wave 4A-2 Module-Local `def-` Helper Splicing

Splices private module-local `def-` helpers and tail-recursive loops directly into `fn-pre` prior to unboxing and translation validation so wrapper + loop idioms qualify as TC-free leaves.

### 3.8 Classifier-Driven Wave 4A-3 Stack-Passed C Arguments (`7..10`)

Reads stack-passed C arguments directly from caller entry `rsp`/`sp` (`[rbp + 16]` on SysV, `[rbp + 48]` on Win64, `[x29, #16]` on AArch64) instead of routing through `TC+512`, enabling up to 10-parameter TC-free leaves.

---

## 4. Wave 4B: General Non-Leaf Trampoline Speedups and Opt-In `--lib-tc=r15`

### 4.1 Wave 4B-0 (Prerequisite) and Wave 4B-1 (All 4 Targets)

- **Wave 4B-0 (landed):** emits balanced `xa-be-x64-tramp-clear-err-onto` inside generic `tc-r15` trampolines for both exports and static callbacks, fixing `rt_lib_err_active` drift and deleting `xa-be-x64-leaf-patch-r15-err`.
- **Wave 4B-1 (landed):** skips redundant `wrgsbase`/`ARCH_SET_GS` when `old_gs == tc`, splits POSIX vs Win64 `rt_lib_enter` fast TLS checks (`pthread_getspecific` / SEH-framed `TlsGetValue`), guards `mov r15, 7` under `tc-r15`, uses 4-slot non-reentrant vs 15-slot reentrant TC save paths with inline `TC[70064]` cleanup checks, and stages only classified AArch64 `x0..x7`/`d0..d7` lanes.

### 4.2 Wave 4B-2: Opt-In `--lib-tc=r15` Closed Bundle for `x86-64-linux --lib` (Landed)

Decouples `xa-tgt-tc-r15-p` from Android, routes runtime thread start and helpers through `tc-r15` while keeping `--lib-tc=gs` default, rejects incompatible flag combinations (`!jit`, `--acr --lib`, `--freestanding`, XAO, daemon) fail-closed, and passes a strict `llvm-objdump` static CFG audit (`tests/multi_target/leaf_cabi_w4b.aln`) proving zero `%gs` / `wrgsbase` / `arch_prctl(158)` instructions across 100% of `.o` and `.so` functions.

### 4.3 Wave 4B-3: Evaluated and Deferred (ELF Initial-Exec TLS Cache)

Deferred because `IE` TLS conflicts with `dlopen` shared libraries and TC-free leaves already remove TLS lookups on eligible hot exports.

---

## 5. Safety Argument, Verifier Contracts, and Adversarial Test Matrix

### 5.1 Verifier Scope, Memory Safety, and Capability Enforcement

Preserves `--caps ffi`, strict C-ABI checks, stack-alignment, nonvolatile register preservation, DWARF/SEH/Mach-O unwind validity, and zero GC rooting hazards (zero allocations inside leaf clones).

### 5.2 Adversarial Negative Test Matrix (Mandatory Fail-Closed Verification)

Enforced by `tests/multi_target/leaf_cabi_test.aln` and `tests/multi_target/leaf_cabi_w4b.aln`: covers balanced `tc-r15` callback error clearing, `c-ptr` NULL/bounds/alias faults, post-effect bailout rejection, division-by-zero / `INT64_MIN / -1` traps, Win64 `xmm6..xmm15` 128-bit preservation, DWARF/SEH unwind checks, counterfactual `TC[320] == 3` witness, and `llvm-objdump` GS/syscall mutation kills.

---

## 6. Benchmark Methodology, Preconditions, and Acceptance Criteria

### 6.1 Exact Kernel Sources, Preconditions, and Qualifying Tiers

Committed OSS kernels in [`bench/leaf_cabi/`](../../../bench/leaf_cabi/) (`add1`, `read_u8`, `write_i32`, `pkt_parse`, `u64_mix`, `u64_hash_16`, `buf_diff_32`, `many_regs`, `div_scalar`, allocating baseline) with bit-identical C `-O3` oracle checks.

### 6.2 Analytical Targets (Hypotheses, Verified by Wave 4A-1/4A-2/4B Prototypes)

Targeted near-C `-O3` parity on Tier-1/Tier-2 leaves (`~1.0x-1.2x` C) and `-80+ cyc` reductions on opt-in `--lib-tc=r15` non-leaf calls.

### 6.3 Merge-Blocking Acceptance Criteria and Budget

Requires positive qualification of each advertised kernel's tier, `.pdata`/DWARF/Mach-O unwind verification, non-allocated `.alienlf` metadata checks, and zero `-Os`/default-binary regressions.

---

## 7. Phased Implementation Wave Plan and Merge-Blocking Gates

### 7.1 Wave 4A-1 Linux x86-64 Verification Scope and Pending Native-Host Sign-offs

Landed unified AIR-L leaf pipeline, framed leaves, and translation validator on Linux x86-64.

### 7.2 Wave 4B Scope, Per-Target Before/After Measurements, and Pending Native-Runner Dispositions

Landed Waves 4B-0, 4B-1, and 4B-2 across SysV x86-64, Android `tc-r15`, Win64 COFF, and AArch64.

### 7.3 Wave 4C: Leaf C-ABI Coverage Unlocks (Landed)

Expanded Tier-1/Tier-2 leaf coverage across wide reads, bitwise/shift idioms, and framed loops.

### 7.4 Wave 4D: Zero-Alloc `u64`/`i64` Conversion & Helper-Loop Leaf Unlocks (Landed)

Removed `u64 >= 2^60` boxing barriers and unlocked spliced private helper loops.

### 7.5 Wave 4E: Residual Zero-Alloc Unlocks, 64-Bit `u64` Div/Rem Fast-Path, & Leaf Fast-Entry Alignment (Landed)

Added 64-bit `u64` div/rem fast paths and aligned leaf fast entries.

### 7.7 Wave 4F-3: Win64 Tier-2 Leaf Bailout via the Live `RtlVirtualUnwind` Gate (Landed)

- **Opt-in flag (`--win64-leaf-tier2`):** enables Win64 COFF Tier-2 leaf bailout (default stays fail-closed) with a `1024 B` Tier-2 frame cap (no `op 182` stack probe), `xmm6..xmm15` ban, exact pre-`ret`/`jmp` epilogue grammar, and direct `jmp rel32` (`E9`) bailout to `xa_lf_slow_<c-sym>` outside the fast `.pdata` `[BeginAddress, EndAddress)` range.
- **Live Windows 11 23H2 gate (`bench/leaf_cabi/win64_unwind_live.py`):** single-stepped every executed instruction across COFF-mapped and loader-linked DLL images via `RtlLookupFunctionEntry` + `RtlVirtualUnwind` + `RtlUnwindEx` access-violation replay, verifying caller `Rip`/`Rsp`, all 8 nonvolatile GPRs, 128-bit `xmm6..xmm15`, shadow space, TEB `LastError`, zero `TlsGetValue` calls on fast paths, and full native parity.

### 7.8 Untagged Tier-1 Leaves: Raw `c-ptr` Carriers (R11p), Shift-Pair Cancellation (R12), and Induction Descale (R13) (Landed)

Eliminated fixnum tagging overhead on loop-carried raw `c-ptr` and integer induction variables.

### 7.9 Raw Loop-Carried Fixnum Carriers (R14) and Generalized Shift Distribution (R12g) (Landed)

Kept loop-carried fixnum variables unboxed across back-edges with machine-level variant selection (`xa-be-leaf-pick-loopraw`).

### 7.10 Raw-Bool Select Fusion for Let-Bound Compound Bool Phis (R15) (Landed)

Fused compound boolean phis directly into raw-bool selects without intermediate boxing.

### 7.11 Unsigned `u64` Joins of a Signed Read (R3 Under C `-> u64`) (Landed)

Enabled `R3` wide-read diamond collapse for unsigned `-> u64` C return joins.

### 7.12 Rotated Loop Carriers in the Interval Analysis (Landed)

Extended leaf interval proofs to cover rotated loop-carrier phis.

### 7.13 Return Words of Read Fix.Words (R16) (Landed)

Avoided redundant re-tagging when returning read fixnum words directly.

### 7.14 Wave G2-1: Per-Site `R8e` Cold-Error Outlining, `<= 2048 B` Stack Scratch (`R5aloop` + `f64-vec`), and Expanded Float/Byte Leaves (Landed)

Added per-site cold-error outlining (`R8e`) and bounded `<= 2048 B` stack scratch buffers for leaf kernels.

### 7.15 Wave G2-2: `R3` Dynamic/Loop-Disp Wide Reads, `R5a` `u8-vec` Multi-Byte Words, Wide `.rodata` LUTs, `R5u64` (Landed)

Extended leaf support to dynamic/loop-displaced wide reads, multi-byte `u8-vec` words, and `.rodata` lookup tables.

### 7.16 Wave G2-3: `R18cse` Pure-Op CSE, Guarded Lockstep `ffi-ptr-add` Induction, `l.cvt.i64.f64`, Dead Caller-Stack Cleanup (Landed)

Added pure-op CSE (`R18cse`), lockstep `ffi-ptr-add` pointer induction, and `l.cvt.i64.f64` leaf lowering.

### 7.17 Wave G2-6: Raw Integer Carriers (`raw-i32-u`/`raw-u32-u`/`raw-i64-61`/`raw-60u`), Shift-Free `R10s`/`R16`, and Narrow Carrier Propagation (Landed)

Eliminated shift/mask pairs via raw narrow/60-bit/61-bit integer carrier propagation across leaf loops.

---

## 8. Review Closure Index

### 8.0a Wave 4A-2 + Wave 4A-1b (B0) Addendum & Round 1/2 Audit Closure (Neon Decision)

Archived: folded into Sections 3 and 7 above.

### 8.0 Round 11 Closure Index (Draft v12)

Archived: unanimous Round 12 APPROVE (Opus, Sol, Neon; `0C/0H/0M`) folded into specification above.

### 8.1 Round 10 Closure Index (Draft v11)

Archived: folded into specification above.

### 8.2 Round 9 Closure Index (Draft v10)

Archived: folded into specification above.

### 8.3 Round 8 Closure Index (Draft v9)

Archived: folded into specification above.

### 8.4 Round 7 Closure Index (Draft v8)

Archived: folded into specification above.

### 8.5 Round 6 Closure Index (Draft v7)

Archived: folded into specification above.

### 8.6 Round 5 Closure Index (Draft v6)

Archived: folded into specification above.

### 8.7 Round 4 Closure Index (Draft v5)

Archived: folded into specification above.

### 8.8 Round 3 Closure Index (Draft v4)

Archived: folded into specification above.
