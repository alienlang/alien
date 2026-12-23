# AIR Pareto Program: Waves 13 and 14 (Multi-Target AIR and Compiler Pareto Frontier)

Status: **IMPLEMENTED (Wave 13 tracks W13-A through W13-D plus Wave 14 shared cold trap pads and AArch64 LSE landed on `main`; historical v20 design specification retained for reference)**. It is the implementation specification for
eight parallel tracks (four in Wave 13, four in Wave 14) plus one scaffolding commit per wave. v2 resolved every
finding of the two R1 adversarial design reviews, v3 every finding of the two R2 reviews, v4 every finding of the
two R3 reviews, v5 every finding of the two R4 reviews (reviewer A approved with no findings), v6 every finding
of the two R5 reviews, v7 every finding of the two R6 reviews (reviewer A approved with one nit), v8 every finding of the two R7
reviews (reviewer A approved with no findings), v9 every finding of the two R8 reviews, v10 every finding of the two R9 reviews (reviewer A approved), v11 every finding of the two R10 reviews (reviewer A approved with no findings), v12 every finding of the two R11 reviews (reviewer A approved with no findings), v13 every finding of the two R12 reviews (reviewer A approved with no findings), v14 every finding of the two R13 reviews (reviewer A approved with no findings), v15 every finding of the two R14 reviews (reviewer B confirmed the jump-table finding resolved), v16 every finding of the two R15 reviews (both confirmed the R14 label bypasses closed), v17 every finding of the two R16 reviews (reviewer A approved with no findings), v18 every finding of the two R17 reviews (reviewer B confirmed the detector entry and self-recursion findings resolved), v19 every finding of the two R18 reviews (reviewer A approved with no findings; reviewer B raised no CRITICAL or HIGH finding), and v20 every finding of the two R19 reviews (reviewer A approved with no findings; reviewer B raised one MEDIUM and one LOW finding plus one wording nit). Section 17
maps each finding of every round to the section that resolves it.

Design baseline: R1 and R2 were checked against `origin/main` at `c5753d2` (which includes the Wave-T21 Pillar B
merge `0e759e2`), R3 to R5 against `f1697bc`. v6 re-checked every cited site and every line count against
`origin/main` at **`4eddf5d`**, which adds 53 commits, among them the Wave-T21 Pillar C landing `9f39139`, the
`v.div` / `v.sqrt` opcodes `7c9d84e` and the `lib/**` flattening `6978992` (Section 1.7 lists the deltas that matter
here). Line counts are `wc -l` at `4eddf5d`. Code sites are named by function; line numbers are given only where they
help a reviewer find a site and may drift. v7 re-checked the same against **`1e7523e`** (43 more commits, among them
`#621` `a0033de`, which adds the Stage-0 module `src/xa_air_opt_loop_bw.aln`); every count and line number below is
at `1e7523e`.

Targets in scope: Linux (`x86-64-linux`, `aarch64-linux`), Apple (`aarch64-apple-darwin`, `aarch64-apple-ios`,
`aarch64-apple-ios-sim`), Android (`aarch64-linux-android`, `x86-64-linux-android`), WebAssembly (`wasm32-wasi`,
`wasm32-unknown-unknown`) and Win64 (`x86-64-pc-windows-msvc`, kept intact: every change is either a no-op there or
explicitly deferred for Win64 and gated by the existing Win64 tests).

Related specifications: [AIR](../../air.md) (the IR contract this program extends), [Wave-T21 Design](wave-t21-design.md)
(newtypes, borrows, linear lengths, closed-world `dyn`), [Debug Info](../../debug-info.md), [Multi-Target Guide](../../multi-target.md),
[Refactoring Plan](refactoring-plan.md) (Wave R0 size policy).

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

- **G1:**
  - **Item:** AIR growth
  - **Decision:** Hard cap `+20%` (`+28,017` LOC, `+39` opcodes); target `<= +6%` (`<= 8,000` net LOC in `src/xa_air_*.aln`, enforced **cumulatively from the program base through W14-Z**, `<= +8` new portable opcodes, so `<= 205`). This plan estimates **+4,081 net LOC (+2.91%)** and spends **+5 portable AIR opcodes (197 to 202, +2.5%)**. x86-64 MIR opcodes `0..209` are used on `origin/main`; W13-D reserves **`215..226`** (or the replacement block of Section 1.7). LOC numbers are estimates until the measured ledger of Section 2.1 replaces them.
- **G2:**
  - **Item:** Size policy
  - **Decision:** Every touched file stays `<= 3,000` LOC and every definition `<= 150` LOC. One new Stage-0 module (`src/xa_be_wasm_vec.aln`), four new `tools/ir_verify` shards, one new `tools/xao_linker` shard, zero `tools/size_ratchet.sexp` edits. Every file a track touches is listed with its headroom (Section 2.2).
- **G3:**
  - **Item:** Parallelism
  - **Decision:** Each wave opens with one byte-identical scaffolding commit (W13-0, W14-0) that pre-registers every module, shard, opcode, fact form, flag, builtin name and cross-track hook, and moves the shared code clusters named in Section 4.1. After it the four tracks of a wave edit pairwise-disjoint file sets.
- **A:**
  - **Item:** W13-A
  - **Decision:** Port cold-block **direct safepoint** calls (`call`, `call.u`, `call.rt` whose MIR safepoint bit is still set after `xa-be-a64-nhr-demote-call`) to MIR flag `256` on AArch64, plus loop-exit call marking. `nogc` calls, `call.clo`, catch, handler, arena, NHR-demoted, sandbox and ACR cases stay on the ordinary path in A1. A **mandatory, versioned** AArch64 dump (`xa-air-a64-mir-dump-v2`) binds every lowering path of every AIR-L instruction (hot ranges in the blocks, cold ranges in the appended out-of-line tail), every definition (by instruction and result position) and every use to machine instruction ranges and operands through checked, connected lowering patterns, so `alien-ir-verify --arch aarch64` derives the expected cold-site inventory, safepoint status and live-across set from the bound AIR function itself (both directions: every site is an eligible call and every eligible call is a site) and checks value provenance through stores, reloads and joins over the exact GC-slot footprint `[x29 - 8*(N+1), x29 - 8)`.
- **B:**
  - **Item:** W13-B
  - **Decision:** A **direct-only, statically typed raw multi-value protocol** for closed-world `def-` (separate from the dynamic `mv-count` / `mv-marker` protocol), a Tier-1 register extension and a framed-callee Tier-2 stack convention (SysV and AArch64; no Tier-2 tail calls, no Win64 Tier 2), all driven by **one signature-derived layout helper** `xa-air-int-arg-layout` that returns the exact argument **and** result layout to every MIR builder (call-result defs included), splitter, RA preference, tail-demotion and verifier consumer, and preserves every legacy path (typed FP/SIMD `extra-args` overflow included) unchanged. Box-at-sink materializes at the sink use only. Cross-object raw-f64 workers resolve only through verified direct-call relocations to a hidden global alias pinned to the verified provider object, checked against an emitter-produced ABI descriptor with ordered reps. Zero AIR opcodes.
- **C:**
  - **Item:** W13-C
  - **Decision:** Two fact forms, `(len-lin K (C PEER) ...)` and `(shape NAME)`, zero opcodes, no newtype fact. **Facts are never proof.** A module certifier runs **module-wide on final AIR-H before any chunk partitioning** and publishes a certificate table that the single H2L funnel `xa-air-h2l-fn-with-data` checks on **every** production path; chunk-local lowering paths are taken only by modules without proposals. Parameter-fact folds live only in a demotable twin with the checked partner's exact reps. Certified AIR-L call sites carry the reserved `(wproof ...)` clause, bound to exact operand SSA IDs and witness predicates, rejected in any parsed input and revalidated after AIR-L by re-deriving the same fact on the same operands. Full `len-lin` reuses the landed Wave-T21 Pillar C arithmetic and, as its explicit follow-on, supersedes three named T21 4.7 rules.
- **D:**
  - **Item:** W13-D
  - **Decision:** Five new portable opcodes: `v.sdot`, `v.f16.widen`, `v.f16.narrow`, `l.f16.widen`, `l.f16.narrow`, and twelve x86-64 MIR opcodes `215..226`. Runtime kernels whose feature test is in a caller get a computed, checked interprocedural precondition. Exact **integer-only** soft FMA for binary64 and binary32, dedicated `rt_fmsub_soft_*` helpers (no `l.fneg` + FMA), legalization restricted by lane type and width, and an explicit shaker implication so helpers survive tree shaking and template generation. Pinned NaN, signed-zero, subnormal and FP environment (including `FPCR.AHP = 0`, `FZ16 = 0`). Replacing the unfused SSE2 fallback is a deliberate contract upgrade. Fusion is never implicit.
- **E:**
  - **Item:** W14-A
  - **Decision:** `-O2` parallel finish threshold `128 -> 64`, LPT-balanced H/L buckets, a block cap at the return-SROA candidate site only, an independent compiler worker-count control for determinism tests, and `--time-phases`.
- **F:**
  - **Item:** W14-B
  - **Decision:** One AIR-L trap-merge pass at the end of `xa-air-opt-l-fn` (all targets), plus per-chunk frameless trap pads on x86-64 SysV and AArch64 with a verified pad ABI, a kept noreturn sentinel, **sentinel-PC unwind rows inside the calling function**, exact per-PC CFA and register rows at every pad instruction, and a bounded structural (template plus stack-depth) authorization of the deliberately misaligned x86-64 pad entry. Win64 keeps today's inline trap framing.
- **H:**
  - **Item:** W14-C
  - **Decision:** `-g` for Android ELF64, Apple Mach-O, Win64 COFF and `wasm32`, from one shared finalized address/range model built from a concrete `layout-v1` handoff by each container writer. Zero byte change without `-g`.
- **I:**
  - **Item:** W14-D
  - **Decision:** `--a64-lse=auto` outline atomics for 4- and 8-byte `l.cas` (two results), `l.xadd`, `l.xchg` (`f64` and `f32` included) as real `bl` calls with exact helper signatures, modeled as calls in the AArch64 MIR builder, with the LL/SC fallback keeping today's `dmb ish` exit; 1- and 2-byte forms stay inline LL/SC. `--a64-branch-protection=none|pac-ret|bti|standard` with a per-edge return-address state model that also covers the `rt_strip_ra` `x30` borrow; functions with a non-local resume target stay unsigned in Phase 1. Default `none`; initially rejected for Apple arm64e, `--acr`, JIT and `--lib` modes.

---

## 1. Ground Truth

### 1.1 AIR size and opcode baseline

- `src/xa_air_*.aln`: **69 files, 140,085 LOC** at `1e7523e` (138,603 in 68 files at `4eddf5d`, 137,641 at
  `f1697bc`, 137,457 at `c5753d2`; largest:
  `xa_air_lower_mod.aln` 2,998, `xa_air_rt_w1_data.aln` 2,998, `xa_air_opt_airl_a.aln` 2,987,
  `xa_air_lower_h2l_flow.aln` 2,980, `xa_air_opt_airh.aln` 2,975, `xa_air_rt_w1_data_bytes.aln` 2,968). The glob counts the generated x86-64 template
  shards `xa_air_rt_x64_tmpl_*.aln` (exempt from the file cap but counted here).
- `src/xa_air.aln` (2,259 LOC, not matched by the glob) owns the operation table (`xa-air-op-info` and its partitions),
  the fact validator `xa-air-fact-valid-p` and the thread-context slot table `xa-air-tc-slot-info`. The budget reports
  its growth in a separate column.
- The operation table names **197 portable opcodes**: distinct `(equal op "...")` spellings across the partitions,
  counting the duplicated `h.catch-ret` arm once (195 at `f1697bc`; `v.div` and `v.sqrt` landed at `7c9d84e`).
- Facts: 12 forms (`kind`, `tag`, `fix`, `range`, `len-of`, `len-is`, `len-class`, `nonzero`, `immutable`, `unique`,
  `young`, `noescape`).
- `COMPILER_MODULES` (single Makefile line) has **185 entries (165 core + 20 ACR)**; Wave-T21 Pillar B landed inside the
  existing `src/xa_comp_borrow.aln` and added no module, Pillar C added `src/xa_comp_vecn_lin.aln` and
  `src/xa_comp_vecn_unify.aln` (182 at `f1697bc`, 184 at `4eddf5d`), and `#621` added
  `src/xa_air_opt_loop_bw.aln` (straight-line bounds-check window coalescing, called from `xa-air-opt-l-fn`).
  Parity is enforced with `xat-compiler-modules` (`tools/self_test/xa_st_core.aln`), `xac-compiler-modules` (`tools/xa_cli.aln`, entries spelled
  `"xa_be_wasm_isel.aln"`), `xrt-compiler-modules` (`tools/xa_run_tests.aln`, entries spelled
  `"src/xa_be_wasm_isel.aln"`), `tests/air/run_air_m5b_selftest.aln` and `tests/alien_s/run_alien_s_num_selftest.aln`. Caps in
  `tools/size_ratchet.sexp`: `(src-file 3000) (tools-file 3000) (fn 150)`, `(max-waivers 0)`.

### 1.2 Cold safepoints today

- MIR flag bits (`src/xa_air_ra.aln`): `1` safepoint, `2` call, `256` cold safepoint.
- x86-64: plain `l.alloc` is a cold safepoint (MIR flag `256`); calls in `cold` blocks become cold safepoints in
  `xa-be-x64-mir-cold-call` (`src/xa_be_x64.aln`), which requires the call bit `2` (not the safepoint bit, so x86-64
  also converts `nogc` calls and `call.clo`), excluded by
  `xa-be-x64-cold-csp-ok-p` in functions with a `handler` block, `h.catch.enter` or `h.arena.enter`, and in
  no-heap-regs functions. Loop-exit call blocks are marked `cold` by `xa-air-ra-xc-mark-exit-calls`
  (`src/xa_air_ra.aln`), which returns early unless the target name is `"x86-64"` and `r12` is pinned (an x86-64 NHR
  function uses the `xa-air-ra-target-x64-for-nhr` twin descriptor that unpins `r12`/`r13`).
- AArch64 has no NHR twin descriptor: `xa-air-ra-target-a64` always pins `x26 x27 x28 x29 x30 sp x18`. NHR on AArch64 is
  a per-call property: `xa-be-a64-nhr-demote-call` (`src/xa_be_a64_peep.aln`) clears the safepoint bit `1` of a direct
  `call`/`call.u` whose callee is in the module NHR map. Frames are counted or uncounted (`xa-be-a64-fr-counted-p`);
  only a counted frame writes the GC slot count at `[x29 - 8]`.
- **Counted prologue stores** (`xa-be-a64-save-counted-gc`, `src/xa_be_a64_isel_a.aln:246`): one
  `stp Rt1, Rt2, [x29, #-16]` writes slot 0 (`[x29 - 16]`) and the count header (`[x29 - 8]`) together. `Rt1` is `7`
  (`nil`) or the entry value of the first saved callee-saved root register (R4); `Rt2` holds the count. Further `stp`
  / `str` stores write the remaining saved roots and `7` into slots `1..N-1`. These are the only legal header writes.
- **AArch64 GC slot layout** (`xa-be-a64-gc-slot-off`, `src/xa_be_a64_abi.aln`): slot `s` is the word at
  `x29 - 16 - 8*s` for `s in [0, N)`. The word at `[x29 - 8]` is the count header, not a slot. The scanned words
  therefore start at `x29 - 8*(N+1)` (lowest, `s = N-1`) and end at `x29 - 16` (highest, `s = 0`), so the scanned
  **byte footprint is `[x29 - 8*(N+1), x29 - 8)`**.
- **AArch64 already has cold-safepoint `l.alloc`.** `xa-be-a64-mir-inst-op` builds `l.alloc` with flag `257`.
  `xa-be-a64-emit-alloc-const-fast` emits the `x27`/`x26` bump with an out-of-line `rt_alloc` path. Its save helpers
  (`src/xa_be_a64_isel_a.aln`) come in two layers: `xa-be-a64-emit-csp-saves-cold-onto`, `-reloads-cold-onto` and
  `-scrub-gc-cold-onto` take an explicit accumulator, and the wrappers `xa-be-a64-emit-csp-saves-cold` /
  `-restores-cold` append to **`(nth 1 st)`, the out-of-line slow-path accumulator** used by `l.alloc`. Saves use X/D
  stores, scrubbing uses `movz x16, #7` then one store per GC slot, and `x17` materializes far offsets. These facts make
  the existing allocation path a starting point. They do not prove that calls are correct.
- AArch64 call lowering is the `c` arm of `xa-be-a64-lower-inst-op` (`src/xa_be_a64_isel_b.aln`), with the internal call
  helpers `xa-be-a64-emit-recv-results-ex`, `-recv-results`, `-emit-argv-ptr`, `-args-all-gpr-p`, `-emit-call-clo-ex`,
  `-emit-call-clo`, `-emit-call-rt-ex` and `-emit-call-rt` at the top of the same file. `call.clo` has **two** machine
  paths only when `xa-be-a64-emit-call-clo-ex` takes its fast branch, `(argc <= 8 && |dsts| <= 1 && all GPR args)`
  (`src/xa_be_a64_isel_b.aln:54`): an inline tag and arity dispatch (`cmp` / `b.ne` on the tag, then `cbnz` on the
  fixed arity when `argc = 0` or `cmp` / `b.ne` against `argc` otherwise) with a direct `blr x16` to the closure
  code, and an out-of-line `rt_call_clo` path with scanned argv staging that ends in `b` back to the join label.
  Otherwise it emits **one** inline path: argv staging and `bl rt_call_clo`, with no `blr` and no dispatch.
- **Out-of-line code layout.** `xa-be-a64-emit-fn-body-ex` assembles the final instruction list as the hot stream
  followed by the whole out-of-line accumulator `(nth 1 st)` (`src/xa_be_a64_api_b.aln:1076`), so every out-of-line
  path (the `call.clo` slow path, the `rt_alloc` path of `l.alloc`, the `rt_div_zero` trap of the divide family
  `l.sdiv` / `l.udiv` / `l.srem` / `l.urem` emitted
  through `xa-be-a64-emit-trap-call-cold`) sits in one **cold tail** after all hot blocks, away from the hot code of
  the instruction that branches to it.
- `alien-ir-verify --arch aarch64` (`tools/ir_verify/xa_irv_a64.aln`, 2,988 LOC) consumes
  `(xa-air-a64-mir-dump <mode> <air-h> <air-l> <mir-fns>)`, produced by `xa-dump-air-a64-fns-loop`
  (`src/xa_comp_mod_mprelude.aln`), with one entry `(fn-lbl n-gc tot-bytes noguard insts [jtbls])` per function. AIR and
  machine lists are checked separately; nothing binds an AIR call position or its save plan to a machine instruction.
  It recognizes `bl rt_err_*` as a noreturn trap only when the next instruction is `(brk 0)` (`next-brk`).
- Other dump producers and readers that any root change must migrate: the Typed Alien-S producer
  `xa-dump-air-a64-s-mir-to` (`src/xa_comp_mod_mprelude.aln:2157`) writes the literal root `xa-air-a64-mir-dump` with
  `nil` AIR-H and AIR-L modules; the constant-time reader `xcb-split-dump` (`tools/ir_verify/xa_irv_ct.aln:1156`) and
  the ELF binder `xav-elf-bind-form` (`tools/ir_verify/xa_irv_elf_bind.aln:178`) accept only the exact `-v1` root
  names with 5 elements.

### 1.3 Calls, multi-value and f64 ABI today

- `xa-be-x64-emit-ret` (`src/xa_be_x64_term.aln`) partitions typed results: FP/SIMD into `xmm0..xmm7` (limit
  `xa-be-x64-fp-ret-count-ok-p`, `<= 8` on **every** x86-64 target including Win64), GPR into `rax rdx rcx r8`, GPR
  results 4..7 into the scanned TC `mv-roots` (`gs:[232..256]`). With zero or one **GPR** result it clears `mv-marker`
  (`gs:[224]`) unless `no-tc-p`. With two or more GPR results it stores the **GPR count** (not the typed arity) in
  `mv-count` (`gs:[216]`) and the frame marker in `mv-marker`, **without** a `no-tc-p` guard. `xa-be-a64-emit-ret`
  (`src/xa_be_a64_term.aln`) mirrors it with `x0..x7`, `d0..d7` and `[x28 + 216/224]`. A `(values i64 f64)` return
  therefore publishes no dynamic two-value result today.
- Receivers: `xa-be-a64-emit-mv-gpr-recv-core` (`src/xa_be_a64_isel_a.aln`) checks `mv-marker` and clamps missing lanes
  to `nil` for two or more GPR results; x86-64 does the same in `xa-be-x64-emit-recv-mv-extra-4plus`.
- Prologue order on both targets (`xa-be-x64-emit-prologue-opts`, `xa-be-a64-emit-prologue-opts`): entry label and
  aliases, **stack guard, sandbox fuel tick**, then frame push and `sub sp`, then counted GC slot setup. Incoming
  parameters (including TC `extra-args`) are bound later, in `xa-be-x64-emit-entry-params` /
  `xa-be-a64-emit-entry-params` (`src/xa_be_*_isel_a.aln`).
- Frame sizing and trimming that any new outgoing stack area must respect: `xa-be-x64-build-frame-opts`
  (`src/xa_be_x64.aln`), `xa-be-a64-build-frame-with-scan` (`src/xa_be_a64_abi.aln`), `xa-be-x64-trim-frame`,
  `xa-be-x64-rcs-can-strip-frame-p`, `xa-be-x64-compact-raw-frame` (`src/xa_be_x64_opts_b.aln`),
  `xa-be-a64-trim-frame`, `xa-be-a64-rcs-can-strip-frame-p` (`src/xa_be_a64_api_a.aln`) and
  `xa-be-a64-elide-pure-leaf-frame` (`src/xa_be_a64_peep.aln`).
- **The "first 8 FP arguments" rule is hard-coded at nine sites**, not taken from the register list: the MIR use
  builders (`src/xa_be_x64.aln:2012`, `src/xa_be_a64_abi.aln:1526`), the MIR def builders for call results
  (`src/xa_be_x64.aln:2094`, `src/xa_be_a64_abi.aln:1558`), the entry splitters (`xa-be-x64-entry-param-split`,
  `src/xa_be_x64_isel_a.aln:315`; `xa-be-a64-entry-param-split`, `src/xa_be_a64_isel_a.aln:371`), the call splitters
  (`xa-be-x64-split-call-args`, `src/xa_be_x64_isel_a.aln:2058`; `xa-be-a64-split-call-args`,
  `src/xa_be_a64_isel_a.aln:1896`), and the RA preference map `xa-air-ra-param-prefs`
  (`src/xa_air_ra_alloc.aln:1125`). Each tests `(fx< fidx 8)` and indexes the 8-entry target FP list; FP positions
  from 9 on go to the TC `extra-args` area. Lengthening the register list alone changes none of them. Two more
  copies sit in the generic RA bridge of `src/xa_air_ra.aln` (`xa-air-ra-bridge-build-uses-raw` `:1041`,
  `xa-air-ra-bridge-build-defs` `:1083`), which no production backend calls.
- The call-result def builder `xa-be-x64-mir-build-call-defs` (`src/xa_be_x64.aln:2106`) receives only the
  destination IDs, the rep map, the target and the call bit; it never sees the callee signature.
- The legacy overflow is **typed**: `xa-be-a64-entry-param-split` (`src/xa_be_a64_isel_a.aln:371`) sends FP and SIMD
  positions beyond 8 to `extra-args` slots with their rep kind (`gpr`, `fp`, `simd`; a SIMD value takes two
  consecutive slots, bounded by `xa-be-a64-extra-arg-slot-ok-p`), as used by existing typed runtime routines.
- Win64 C calls reserve 32 bytes of home space (`call.ext.raw` lowering, `src/xa_be_x64_isel_a.aln`); on Win64
  `xmm6..xmm15` are callee-saved for C.
- The unboxed `f64` internal convention ([AIR 7.2](../../air.md#72-entries-and-representations)) makes at most the first 8
  qualifying `f64` positions raw (6 on Win64); later ones stay boxed. A parameter with any non-unboxed use stays boxed.
- Dual entries (`src/xa_air_lower_dual.aln`, 662 LOC) give exported `f64` functions a raw worker
  `__air_lam_<name>_f64`; they are off for `.xao` units. Raw-f64 struct (kind 120) reads allocate a new box.
- IPA return-SROA (`xa-air-ipa-ret-sroa`, `src/xa_air_opt_ipa.aln`) clones single-shape fresh-aggregate returners with
  `1..4` GPR-class fields through the shared predicate `xa-air-ipa-callee-ok-p` (callee `<= 600` instructions, no
  forbidden attribute, which already rejects `entry`), `<= 24` clones per module.
- XIF1: `xa-xao-iface-core` (`src/xa_comp_mod_iface.aln`) emits source-derived `T`/`M`/`S` records; the XAO linker
  authenticates interface and object artifacts in separate jobs (`tools/xao_linker/xa_xao_interfaces.aln`, 2,939 LOC).
  Nothing today ties an interface record to a symbol in a specific object. The linker resolves each relocation either
  to a unit-local code offset or, failing that, to an interned external symbol name (`xal-intern-rels-loop`,
  `tools/xao_linker/xa_xao_objects.aln:1103`); an object-local symbol of one unit is never visible to another.
  `xal-build-obj-full` calls the same loop for the `text-rel32` and the `cdata-rel64` lists with one shared symbol
  map, so an interned name does not say whether it came from a direct call, a RIP-relative address or a data word,
  and the defining object is chosen later by name (duplicate global definitions are rejected by
  `xal-check-dup-syms`, `tools/xao_linker/xa_xao_build.aln:1887`). Packed XAO7 / XAO8 inputs are decoded with their
  relocation tables already packed (`tools/xao_linker/xa_xao_objects.aln:1484`) and never pass through that loop; both
  kinds of object meet only at the patch loops of `tools/xao_linker/xa_xao_elf.aln` (`:1860`, `:1885`, `:1950`).
  A packed object keeps only **global** text definitions (`text-defs-bin`, `tools/xao_linker/xa_xao_objects.aln:983`),
  and its `BTBL` rows carry closure and name references (`tools/xao_linker/xa_xao_elf.aln:1498`), so neither is a
  verified start for every function. Each packed AArch64 text relocation carries its kind in bits 29 to 31 (0
  `CALL26`, 1 `JUMP26`, 2 `ADR21`, 3 `ABS64`), and `xal-patch-text-a64-loop` (`:1885`) writes the branch opcode from
  that kind (`bl` for 0, `b` for 1), not from the input word.
- `wasm32` uses typed operands and native multi-value results (`tests/multi_target/p12_wasm32_opt_w2_test.aln`).

### 1.4 Facts and Wave-T21

- `(len-is K)` and `(len-class ID)` are attached to `def-` parameters by `src/xa_air_lower_mod.aln` from the `-O2`
  analysis, for entry parameters **and** the `body_0` loop block-parameter copies of self-tail-recursive functions, and
  consumed only inside H2L by `xa-air-h2l-bce-param-fact-list` (`src/xa_air_lower_h2l_flow.aln`).
- `h.refine` is lowered as a move on every backend (for example in `xa-be-a64-lower-inst-op`): it states a fact, it
  does not check one. The static struct-write seal ([internals](../../internals.md)) has documented gradual, higher-order and
  `--no-typecheck` gaps.
- **Wave-T21 status at `1e7523e`**: Pillar B (read-only `!T` / `&T` borrows inside pure `par-let`, `xa-borp-*` in
  `src/xa_comp_borrow.aln`) is **implemented** and changes no AIR opcode or fact (borrows still reach AIR only as
  `(attr bmask B)` on direct AIR-H calls, dropped on H to L). Pillar D (closed-world `(dyn Trait)` elimination) landed
  at `8082f4f` **in the proof tools only** (`tools/verify/xa_verify_t21.aln`, zero `src/` edits), so it changes no AIR
  and nothing in W13-C. **Pillar C is implemented** (`9f39139`): linear length types in `src/xa_comp_vecn_lin.aln` and
  `src/xa_comp_vecn_unify.aln` (compound descriptors `#L:`), and guard-derived bounds-check elimination inside
  `src/xa_air_lower_h2l_flow.aln` (`xa-air-h2l-bce-cmp-fact` and the module-private `xa-air-lin-*` helpers, which
  keep exact linear relations in H2L-local ` lin:` state); the planned `src/xa_air_lower_h2l_lin.aln` was not created,
  and Pillar C adds no AIR opcode and no fact form. Pillar A is **not implemented** (`xa_comp_newtype` and
  `xa_comp_nt_erase` do not exist). T21 fixes three rules that W13-C must respect: newtypes are erased before AIR ([T21 2.6](wave-t21-design.md#26-collection-layout-and-erasure));
  length relations are learned only on guard success edges inside H2L, are "never published as entry facts or AIR
  facts", and the inter-procedural `lins` relation is deferred ([T21 4.7](wave-t21-design.md#47-guard-derived-bounds-check-elimination));
  and `src/xa_air_opt_airl_b.aln` copies facts without renaming peer names.
- T21 linear terms use literal coefficients only; a product of two variables such as `(* R C)` is outside its grammar.

### 1.5 Vectors and floats

- Existing vector ops: `v.load v.store v.add v.sub v.mul v.min v.max v.or v.and v.xor v.fma v.broadcast v.cmpeq
  v.cmpgt v.movemask v.reduce v.widen v.extract v.zeroupper`. `wasm32` fails closed on non-16-byte vectors.
- `l.fma`, `l.fmsub` and `v.fma` are produced today **only by runtime Alien-S v2 code** (the `fm_`, `fms_` and `vf_`
  forms of `src/xa_air_rt.aln`); neither the vectorizer nor any user builtin produces them, and no user-code producer
  emits a 32-byte vector at all. The only 32-byte FP `v.fma` sites are `*_avx` runtime kernels
  (`src/xa_air_rt_pal_ffi.aln`, `src/xa_air_rt_w1_data*.aln`) whose `rt_has_avx2_fma` test is in a **caller**, not in
  the kernel: `rt_pal_f64_dot_avx` (`src/xa_air_rt_pal_ffi.aln:940`) is tail-called after a load-and-compare of
  `rt_has_avx2_fma` in `rt_ffi_f64_dot_ptr_u` (`:1456`, `:1467`) and called from the Win64 body of
  `rt_pal_f64_dot_norm_avx`, which is itself called only under the same test (`:1493`, `:1506`). They are lane-typed (`f64` or `f32`) on x86-64 and
  AArch64; `v.fma` on integer lanes is lowered by exact lane emulation (`xa-be-x64-emit-v-lane-op`,
  `src/xa_be_x64_isel_b.aln:1143`).
- x86-64 FMA: `vfmadd231` behind `rt_has_avx2_fma` (`xa-be-x64-emit-hw-fma-core-ex`); a 16-byte packed FMA uses the
  256-bit form plus `vzeroupper`; the register-resident 32-byte path `xa-be-x64-v-fast-fma` (`:1592`) emits
  `vfmadd231`/`vfmadd213` with no check. `l.fmsub` is lowered today by flipping the sign bit of `b` (`neg-b-p`, an
  `xorps` that also flips a NaN `b`) and then `vfmadd231`. Without FMA3 the call-free inline fallback
  `xa-be-x64-emit-soft-fma-ex` is **unfused** (`mulsd` then `addsd`), and for `f32` it widens to `f64`, multiplies
  exactly, adds in `f64` and narrows (double rounding). The `l.fma` / `l.fmsub` dispatch sits in
  `src/xa_be_x64_term.aln` (the `c0 = 108, c2 = 102` arm) and MIR gives these ops no call clobbers.
- `docs/air.md` is internally inconsistent here: its 5.3 table says `l.fma` is "always fused" (`docs/air.md:379`),
  while the `l.fmsub` row (`:382`) documents the unfused SSE2 fallback "matching `l.fma`", which is what the code
  does. W13-D changes the contract (Section 8.2); it does not merely implement an existing one.
- `wasm32`: the production backend defines a **local** routine `rt_wasm_fma` in `src/xa_be_wasm.aln` (Dekker
  TwoProduct plus TwoSum; it falls back to unfused `a*b + c` when an intermediate is non-finite, so it is not exact on
  every input), and `f32` goes through it with one final narrowing (double rounding). The `host.fma` import exists only
  in the SIMD test fixture of the same file.
- `l.cpu.has` exists (CPUID-based on x86-64, clobbers `rax rcx rdx`); startup flags `rt_has_avx2_fma`, `rt_has_sha_ni`,
  `rt_has_sse42` are registered in `src/xa_air_rt_link.aln`, set by `m4b_detect_cpu_features`
  (`src/xa_comp_mod_tramp.aln:266`, with `m4b_detect_sse42` in `src/xa_ir_asm.aln`) and allocated as data words in
  `xa-air-m4b-rt-data` (`src/xa_comp_mod_mir.aln:883`). The x86-64 MIR verifier lets user MIR read feature flags
  RIP-relatively only from an allowlist (`xav-amir-rrip-raw-lbl-p`, `tools/ir_verify/xa_irv_mir.aln:48`:
  `rt_has_avx2_fma`, `rt_has_fsgsbase`, `xpc_*`).
- Runtime tree shaking (`xa-air-rt-shake-fn-refs-inst`, `src/xa_air_rt_link.aln`) already maps ops to the runtime
  routines they imply (`l.alloc` to `rt_alloc`, `l.sdiv` to `rt_div_zero`). In the fused M4b worker it scans each
  function right after `xa-air-opt-l-fn` (`src/xa_comp_mod_m4b.aln:636`), i.e. **before** instruction selection, so a
  `call.rt` introduced during MIR construction would not be seen by the shaker.
- x86-64 MIR opcode numbers (`src/xa_ir_asm.aln` name table, `src/xa_ir_asm_enc.aln` encoder,
  `tools/ir_verify/xa_irv_core.aln` and `xa_irv_ct.aln` def/use tables) are dense small integers. `0..209` are used
  at `1e7523e` (`207 = bswap64`, and `208 = divpd-xx`, `209 = sqrtpd-xx`, landed with `v.div` / `v.sqrt` at `7c9d84e`).
- `tools/ir_verify/xa_irv_encoder.aln` `elf_vs_gas` compares the disassembly of a fixed **x86-64** corpus with GNU `as`
  output; it checks neither new opcode bytes nor AArch64 nor WASM.
- No packed `f16` kind exists; FP16 is storage-only in `lib/ml` code (`lib/ml/bin_codec.aln`, `lib/ml/ckpt.aln`; canonical quiet NaN `0x7e00`).

### 1.6 Parallel driver, binary size, debug info, atomics

- **Every production H2L path goes through one funnel**, `xa-air-h2l-fn-with-data`
  (`src/xa_air_lower_h2l_flow.aln:2877`). Its callers are the module path `xa-air-h2l-mod` and six per-function paths
  that run AIR-H optimization and H2L back to back: the fused M4b lower loop (`src/xa_comp_mod_m4b.aln:584`), the fused
  M4b stream loop (`:631`), the verifying parallel loop `xa-air-par-vhl-list` (`src/xa_comp_mod_mir.aln:628`),
  `xa-air-opt-hl-fns-loop` (`src/xa_comp_mod_mprelude.aln:1652`) and its parallel chunk, and the AArch64 fused chunk
  loop (`src/xa_be_a64_api_b.aln:2678`). The ACR pass (`src/xa_acr_pass.aln:1226`) also calls
  `xa-air-par-vhl-list`. `xa-air-opt-h-fn-dk` lives in `src/xa_air_opt_sroa.aln:2775`.
- **Three worker kinds lower chunk-locally.** `xa-air-m4b-par-fused-chunk` (`src/xa_comp_mod_m4b.aln:1370`, x86-64,
  started when `par-fused-p` holds in `xa-compile-air-m4b-cmod-elf-plan`), `xa-be-a64-par-fused-chunk`
  (`src/xa_be_a64_api_b.aln:2709`, started from `xa-be-a64-build-elf-from-cmod-tgt`, `src/xa_be_a64_prog_b.aln:736`)
  and `xa-air-m4b-par-vhl-chunk` (`src/xa_comp_mod_m4b.aln:1578`, which calls `xa-air-par-vhl-list`; started when
  `par-p` holds in `xa-air-m4b-stage1-user-mt-opts` and in the ACR drivers `src/xa_acr_compile.aln:383` and
  `src/xa_acr_pass.aln:1321`) receive AST `chunk-defs`, lower them to AIR-H **inside the worker** and build
  `data-kinds` from the chunk's own data, so no module-wide AIR-H exists on those paths before partitioning. The
  module-wide AIR-H paths are `xa-air-h2l-mod`, `xa-air-opt-hl-fns` (before its 8-way split) and
  `xa-air-m4b-finish-hmod-par` (before its LPT partition, `src/xa_comp_mod_m4b.aln:2120`).
- **Fused worker loops.** `xa-air-m4b-par-fused-lower-loop` (`:580`) runs AIR-H opt, H2L, AIR-L opt and shaking;
  the separate `xa-air-m4b-par-fused-be-loop` (`:606`) runs `xa-be-x64-compile-fn-with-facts-nhr` (instruction
  selection, RA and emission in one call), the peephole and streaming; `xa-air-m4b-par-fused-stream-loop` (`:626`,
  chunks above 32 functions) does all of it per function.
- AArch64 atomics: `xa-be-a64-emit-atomic` (`src/xa_be_a64_isel_b.aln:804`) and the LSE table `xa-be-a64-lse-op`
  (`:677`) cover 1-, 2-, 4- and 8-byte accesses (`b1`/`i8`, `i16`, `i32`/`f32`, and `i64`/`f64`/`val`/`ptr`, the
  default arm) and always select the `al` (acquire-release) form whatever the AIR ordering. The inline LL/SC path
  ends both its success and its CAS-failure (`clrex`) exits at one label followed by **`dmb ish`**
  (`src/xa_be_a64_isel_b.aln:913`); the inline LSE path has no barrier. `f32` and `f64` operands move between FP and
  general registers with `fmov` (`:864` and the matching result arm). `l.cas` has one or two results
  (`xa_air_verify.aln:1209`). The AArch64 MIR builder (`xa-be-a64-mir-inst-op`, `src/xa_be_a64_abi.aln:1613`) gives
  atomic `l.*` ops plain defs, no call flag and no clobber set.
  The export-C trampolines receive the LSE choice from `src/xa_comp_mod_obj.aln` (`xa-obj-a64-emit-tramps-indexed`).
- Non-local resume: `rt_unwind_return` (`src/xa_be_a64_prog_a.aln:2289`) reloads the catch record, restores another
  frame's `sp` / `x29` and branches to its continuation; it never returns through the frames it skips.
- `xa-air-m4b-o2-inline-single-pass` (`src/xa_comp_mod_m4b.aln`) finishes in parallel only when at least **128**
  functions remain; it is reached only when the inline plan is nonempty (`xa-compile-air-m4b-cmod-elf-chk`, `:2330`).
  With an empty plan, `xa-compile-air-m4b-cmod-elf-plan` uses fused parallel chunks at 64. `xa-air-choose-nchunks`
  takes the function count **and** `pre-jit-p`, which says whether the **compiled program** needs the unified JIT
  runtime (`xa-air-m4b-pre-jit-p`, `:1819`: it defines a JIT host entry point or calls a JIT builtin; the H-module path
  also counts full-runtime builtin-closure references), not whether the compiler runs AOT or as a daemon. `xa-air-opt-hl-fns` (`src/xa_comp_mod_mprelude.aln`) splits into 8
  contiguous slices at `>= 24` functions; `xa-air-m4b-lower-defs-par` already uses LPT. The compiler's `pmap-vec` worker
  count has no dedicated control; `ALIEN_TEST_JOBS` only controls the test runner.
- Trap sites: `xa-be-x64-emit-trap-call` emits `call rt_err_K; ud2` (plus `push rbp; mov rbp, rsp` when frameless);
  `xa-be-a64-emit-trap-call` emits `bl rt_err_K; brk #0` (plus `stp x29, x30, [sp, #-16]!; mov x29, sp`). The noreturn
  set (`xa-be-x64-noreturn-rt-p`) also contains `rt_prim_oob`, `rt_prim_oob_val`, `rt_div_zero`, `rt_fatal_str`,
  `rt_gc_oom`, `rt_sb_stack_err`, `rt_b_error` and `rt_sandbox_fuel_err`.
- Backtraces: `rt_print_backtrace` (`src/xa_air_rt_core.aln`) walks `[fp] = prev_fp, [fp + 8] = ret_addr`, loads each
  return address into an ordinary value and resolves it with `rt_bt_scan_any`, which picks the **closest preceding
  start** in the `BTBL` table, with table barriers.
- AIR-L pipeline entry: `xa-air-opt-l-fn` (`src/xa_air_opt_airl_b.aln`) runs the writable-flag pass
  (`xa-air-opt-pwf-fn`) last on the final CFG.
- Mach-O (`src/xa_obj_macho.aln`) always sets `MH_SUBSECTIONS_VIA_SYMBOLS`, splits `__text` into atoms at non-`L`
  symbols and synthesizes `ARM64_RELOC_BRANCH26` relocations for branches between atoms.
- COFF (`src/xa_obj_coff.aln`, 531 LOC) writes exactly six sections (`20 + 6*40 = 260` header bytes) with fixed section
  and symbol indices used by `.xdata` / `.pdata` relocations, and no long-name string table entries for sections.
- DWARF (`src/xa_dwarf.aln`): compile units use version 4 with **8-byte addresses** hard-coded. `xa-dwarf-obj-add`
  (`src/xa_dwarf_obj.aln`) parses a specific ELF layout. CFI is derived by walking machine code (`src/xa_dwarf_cfi.aln`).
  `-g` is accepted only for `x86-64-linux` and `aarch64-linux`.
- AArch64 feature probing: static Linux and Android executables call `a64_detect_cpu_features` (`src/xa_be_a64_prog_a.aln`,
  zero libc, reads `AT_HWCAP` from the initial-stack `auxv`). `--lib` builds never run `_start`; their one-time
  initialization is `rt_lib_do_init` (`src/xa_air_rt_pal_lib.aln`, 0 to 2 init lock). LSE is a compile-time choice
  (`--a64-lse` / `--no-a64-lse` / `ALIEN_A64_LSE`, auto-on for macOS, iOS simulator and iOS `--minos >= 26`).
- No PAC or BTI instruction is emitted anywhere. ACR context switches (`src/xa_acr_a64_switch.aln`) use a 160-byte
  frame (`stp-pre 29 30 31 -20` / `ldp-post 29 30 31 20`), switch `sp` between green threads, and seed fresh threads with
  an unsigned `&rt_acr_a64_ctx_trampoline` at `[sp + 8]`. The closure-call veneer in `src/xa_be_a64_prog_a.aln`
  branches with `br x10`.
- `xa-vecn-parse` (`src/xa_comp_vecn.aln:171`) accepts a `(vec T N)` length as an integer literal, a symbolic length
  parameter or (since Pillar C) a compound linear form, so `(vec f64 (+ N 1))` is valid source.
- First-class builtin registration spans `src/xa_comp_mac.aln` (name to arity, `rt_b_*` and `rt_clo_*`),
  `src/xa_air_lower.aln` (AIR-H name map), the H2L inline lowering, the runtime routine, `src/xa_air_rt_link.aln`
  (whose `xa-air-rt-bclo-table` is already split on main into `xa-air-rt-bclo-table-a` and `-b`) and the evaluators
  (`tools/air_eval/xa_air_eval_builtins.aln`, `tools/eval/xa_eval_builtins.aln`).

### 1.7 Baseline drift since `c5753d2` and live main updates

- **`c5753d2` to `f1697bc`** (R3 to R5 baseline): AIR glob 137,457 -> 137,641 LOC (`+184`). IPA return-SROA code moved
  from `src/xa_air_opt_sroa.aln` (3,000 -> 2,595) to `src/xa_air_opt_ipa.aln` (1,355 -> 1,847);
  `src/xa_air_opt_selftest.aln` 2,683 -> 2,768; `src/xa_air_opt.aln` 2,942 -> 2,954. Wave-T21 Pillar D landed in the
  proof tools only.
- **`f1697bc` to `4eddf5d`** (v6 baseline, 53 commits): AIR glob 137,641 -> 138,603 LOC (`+962`); `src/xa_air.aln`
  2,256 -> 2,259 and portable opcodes 195 -> 197 (`v.div`, `v.sqrt`, `7c9d84e`). **Wave-T21 Pillar C** landed
  (`9f39139`, Section 1.4): `src/xa_air_lower_h2l_flow.aln` grew 2,752 -> 2,980, so W13-C now adds only calls there
  and puts its bodies in `src/xa_air_lower_tvec.aln` (Section 2.2), and `COMPILER_MODULES` grew 182 -> 184. The same
  commit split `xa-air-rt-bclo-table` into `-a` / `-b` halves, so the W13-0 split is dropped from the ledger. The
  `lib/**` flattening (`6978992`) moved every former experimental library path to `lib/`; this document cites only
  the new paths. Every other touched file's new size is in Section 2.2.
- **`4eddf5d` to `1e7523e`** (v7 baseline, 43 commits): AIR glob 68 -> 69 files, 138,603 -> 140,085 LOC (`+1,482`:
  the new `src/xa_air_opt_loop_bw.aln` 1,470, `src/xa_air_rt_w1_sys_gc_b.aln` `+11`, `src/xa_air_opt_airl_b.aln`
  2,965 -> 2,966 for the one `xa-air-opt-bw-fn` call in `xa-air-opt-l-fn`); `COMPILER_MODULES` 184 -> 185;
  `src/xa_air.aln` and the 197 portable opcodes unchanged; no x86-64 MIR opcode added. Touched non-AIR files that
  moved: `tools/ir_verify/xa_irv_mir.aln` 2,256 -> 2,489 (`xav-amir-rrip-raw-lbl-p` now at `:48`),
  `tools/ir_verify/xa_irv_mir_step.aln` 1,994 -> 2,159, `tools/ir_verify/xa_irv_ct.aln` (`xcb-split-dump` now at
  `:1156`), `src/xa_comp_mac.aln` 2,536 -> 2,538 and `src/xa_acr_pass.aln` 1,775 -> 1,885 (ACR foreign-pointer
  rematerialization, `54a6eda`; its `xa-air-par-vhl-list` and chunk call sites are now at `:1226` and `:1321`).
- **x86-64 MIR opcodes**: `0..209` are used on main (`207 = bswap64`, `208 = divpd-xx`, `209 = sqrtpd-xx`), and
  `210..214` are claimed on `origin/main` (`210` / `211` the SIB vector load and store, `212..214` the AVX2 `v4f64`
  work). W13-0 therefore reserved the next free contiguous block, **`215..226`** (Section 2.1), and every new x86-64
  MIR opcode of this program lives there.
- W13-0 is cut from an `origin/main` at or after `1e7523e` (at `c5753d2` the file `src/xa_air_opt_sroa.aln` was exactly
  at the 3,000-line cap and could not take the W13-0 `h-final` guard, and before `9f39139` the Pillar C sizes of
  Section 2.2 do not hold).

---

## 2. Guardrails and the AIR Budget

### 2.1 AIR Opcode and LOC Budget Table

Rules:

- "AIR LOC" is the net `wc -l` change of the 69-file `src/xa_air_*.aln` glob. `src/xa_air.aln` has its own column.
- The table below is an **estimate**. Each track's acceptance includes a **measured** ledger generated from
  `git diff --numstat <wave-base>..<track-head>` over every touched path, split into three columns: AIR handwritten,
  AIR generated (template shards), other handwritten. The wave integration commits regenerate the ledger from the
  **program base** (the parent of W13-0) to the final integrated tree, after every coordination, extraction and
  regeneration commit: W13-Z measures `program-base..W13-Z`, W14-Z measures `program-base..W14-Z` (never
  `W14-0..W14-Z` alone), and the `8,000` ceiling, the per-track ceilings and the opcode caps are enforced on that
  cumulative result. A track's own gate also checks `program-base..track-head` so a late Wave-14 track cannot spend
  the headroom Wave 13 already used.
- A track that would exceed its ceiling stops and requests a transfer; only the wave owner releases the reserve.
  Simplifications are negative entries and acceptance items of their track.

Summary:

- Portable AIR opcodes: **197 -> 202** (`+5`, `+2.5%`). Planning cap `+8` (`<= 205`); hard cap `+20%` = `+39`
  (`<= 236`). Facts: 12 -> 14 (no opcode).
- x86-64 MIR opcodes (backend-private, not AIR): **`215..226`** (`+12`, all W13-D, reserved by W13-0; if Section 1.7
  moves the block, every reference in this document, including the Section 13 gate, means the replacement block). No
  other track adds an x86-64 MIR opcode. AArch64 MIR uses symbolic forms and WASM uses its own opcode space (Section 8.3).
- Net AIR LOC (estimate): **+4,081** (`+2.91%` of 140,085): +3,859 in Wave 13 and +222 in Wave 14; of this, +74 is the
  estimated growth of generated template shards (unmeasured until `make templates`). Planned ceiling **8,000**
  (`+5.71%`), cumulative from the program base; hard cap `+28,017` (`+20%`, rounded down).
- `src/xa_air.aln`: `+42` (2,259 -> 2,301), all in W13-0. Including it, the program estimate is +4,123.

<details>
<summary>Opcode ledger (portable AIR opcodes and x86-64 MIR opcodes)</summary>

- **`v.sdot`:**
  - **Track:** W13-D
  - **Level / shape:** L, 3 args, eff 0
- **`v.f16.widen`:**
  - **Track:** W13-D
  - **Level / shape:** L, 2 args, eff 0
- **`v.f16.narrow`:**
  - **Track:** W13-D
  - **Level / shape:** L, 2 args, eff 0
- **`l.f16.widen`:**
  - **Track:** W13-D
  - **Level / shape:** L, 1 arg, eff 0
- **`l.f16.narrow`:**
  - **Track:** W13-D
  - **Level / shape:** L, 1 arg, eff 0

x86-64 MIR opcodes (W13-0 registers the names in `src/xa_ir_asm.aln`, encoders reject them until W13-D):

- **215:**
  - **MIR name:** `vfnmadd231sd-xxx`
  - **Use:** `l.fmsub` f64 hot path
- **216:**
  - **MIR name:** `vfnmadd231ss-xxx`
  - **Use:** `l.fmsub` f32 hot path
- **217:**
  - **MIR name:** `pmaddwd-xx`
  - **Use:** `v.sdot`
- **218:**
  - **MIR name:** `punpcklbw-xx`
  - **Use:** `v.sdot` i8 widening
- **219:**
  - **MIR name:** `punpckhbw-xx`
  - **Use:** `v.sdot` i8 widening
- **220:**
  - **MIR name:** `psraw-xi`
  - **Use:** `v.sdot` i8 sign extension
- **221:**
  - **MIR name:** `shufps-xxi`
  - **Use:** `v.sdot` i8 lane regrouping
- **222:**
  - **MIR name:** `packssdw-xx`
  - **Use:** FP16 NaN mask packing
- **223:**
  - **MIR name:** `cmpps-xxi`
  - **Use:** FP16 NaN mask (`unord`, imm 3)
- **224:**
  - **MIR name:** `pandn-xx`
  - **Use:** FP16 NaN blend
- **225:**
  - **MIR name:** `vcvtph2ps-xx`
  - **Use:** F16C widen
- **226:**
  - **MIR name:** `vcvtps2ph-xxi`
  - **Use:** F16C narrow

Considered and **not** added (reusing existing ops instead): `v.fma.f64x2` / `v.fma.f32x4` (existing `v.fma` is
lane-typed), `v.f16.load` / `v.f16.store` (existing `v.load` / `v.store` on `(vec i16 8)`), `v.fadd.8h` and other
native half arithmetic (a backend peephole, Section 8.6), a multi-value `ret.u` (existing typed `ret`), any cold-call
marker (existing MIR flag `256`), any outline-atomic op (existing `l.cas` / `l.xadd` / `l.xchg`), any trap-pad op
(existing `trap`), any feature-test op (existing `l.cpu.has` and startup flags), any PAC-strip op (a runtime leaf,
Section 12.2).

</details>

<details>
<summary>LOC ledger (every AIR addition and simplification, estimate)</summary>

- **W13-0:**
  - **File:** `src/xa_air_verify.aln`
  - **Change:** inert typing of the 5 new ops
  - **Net:** +40
- **W13-0:**
  - **File:** `src/xa_air_lower.aln`
  - **Change:** inert AIR-H name-map entries for the 4 builtins
  - **Net:** +4
- **W13-0:**
  - **File:** `src/xa_air_lower_tvec.aln`
  - **Change:** stubs `xa-air-l-worker-drop-guards`, `xa-air-wproof-certify-fns`, `xa-air-wproof-l-check`, `xa-air-wproof-module-proposals-p`
  - **Net:** +15
- **W13-0:**
  - **File:** `src/xa_air_lower_dual.aln`
  - **Change:** stub `xa-air-int-arg-layout` / `xa-air-int-arg-slot` / `xa-air-int-ret-slot` returning today's argument and result layouts
  - **Net:** +35
- **W13-0:**
  - **File:** `src/xa_air_lower_h2l_flow.aln`
  - **Change:** one `xa-air-wproof-certify-fns` call in `xa-air-h2l-mod` (item 9)
  - **Net:** +1
- **W13-0:**
  - **File:** `src/xa_air_ra_alloc.aln`
  - **Change:** `xa-air-ra-param-prefs` asks `xa-air-int-arg-slot` instead of `(fx< fidx 8)`
  - **Net:** +2
- **W13-0:**
  - **File:** `src/xa_air_opt_sroa.aln`
  - **Change:** `xa-air-opt-h-fn-dk` returns an `h-final` function unchanged
  - **Net:** +2
- **W13-0:**
  - **File:** `src/xa_air_fmt.aln`
  - **Change:** the trailing-clause parser rejects the reserved `(wproof ...)`, `(abi ...)`, `(fma3)` and `(f16c)` clauses, and both it and the function-attribute parser `xa-air-parse-fn-attrs-loop` reject `(wproof-body ...)`, `(fpre ...)` and `h-final`, in any input
  - **Net:** +12
- **W13-0:**
  - **File:** `src/xa_air.aln` (separate column)
  - **Change:** 5 op-table arms, `len-lin` and `shape` arms of `xa-air-fact-valid-p` / `xa-air-fact-dyn-p` (including the `shape` dyn-check), `xa-air-fact-peer-p`
  - **Net:** (+42)
- **W13-A:**
  - **File:** `src/xa_air_ra.aln`
  - **Change:** `xa-air-ra-tgt-cold-calls-p`, AArch64 gate of `xa-air-ra-xc-mark-exit-calls`
  - **Net:** +45
- **W13-A:**
  - **File:** `src/xa_air_ra.aln`
  - **Change:** simplification: the two `"x86-64"` plus pinned-`r12` tests collapse into the predicate
  - **Net:** -8
- **W13-A:**
  - **File:** `src/xa_air_ra_emit.aln`
  - **Change:** post-RA plan checks for AArch64 classes, GC-bit preservation, counted-frame and scratch-lifetime rules, negatives
  - **Net:** +160
- **W13-B:**
  - **File:** `src/xa_air_lower_dual.aln`
  - **Change:** raw-mv eligibility, Tier-1/Tier-2 positions, box-at-sink allowlist, accessor freshness, worker finalization
  - **Net:** +620
- **W13-B:**
  - **File:** `src/xa_air_lower_dual.aln`
  - **Change:** simplification: one freshness classifier replaces two fresh-form lists
  - **Net:** -45
- **W13-B:**
  - **File:** `src/xa_air_lower_dual.aln`
  - **Change:** call to the shared guard-elision helper of W13-C
  - **Net:** +10
- **W13-B:**
  - **File:** `src/xa_air_lower_dual.aln`
  - **Change:** real `xa-air-int-arg-layout` (Tier 1, Tier 2, tail demotion, result layout) and `xa-air-dual-abi-desc` with ordered reps
  - **Net:** +80
- **W13-B:**
  - **File:** `src/xa_air_opt_ipa.aln`
  - **Change:** ret-SROA `f64` and mixed fields, kind 120
  - **Net:** +340
- **W13-B:**
  - **File:** `src/xa_air_opt_ipa.aln`
  - **Change:** simplification: field-class switch becomes a rep-kind table
  - **Net:** -30
- **W13-B:**
  - **File:** `src/xa_air_lower_h2l.aln`
  - **Change:** box-at-sink lowering at the sink use
  - **Net:** +60
- **W13-B:**
  - **File:** `src/xa_air_selftest.aln`
  - **Change:** ABI selftests, sink audit test
  - **Net:** +150
- **W13-C:**
  - **File:** `src/xa_air_verify.aln`
  - **Change:** structural hooks for C-F1..C-F4, C-N1 and the AIR-L C-U2 check
  - **Net:** +30
- **W13-C:**
  - **File:** `src/xa_air_lower_h2l_flow.aln`
  - **Change:** calls only: the `len-lin` / `shape` consumer arms, the certificate gate at the top of `xa-air-h2l-fn-with-data` and the twin lowering each call a body in `lower_tvec`; reused `xa-air-lin-*` helpers change from `def-` to `def` (0 lines)
  - **Net:** +20
- **W13-C:**
  - **File:** `src/xa_air_lower_h2l_flow.aln`
  - **Change:** simplification: `len-is` / `len-class` arms desugar into the `len-lin` arm
  - **Net:** -35
- **W13-C:**
  - **File:** `src/xa_air_lower_tvec.aln`
  - **Change:** consumer bodies (`len-lin` over the Pillar C arithmetic, `shape` kind seeding), certificate-gate body, `wproof` emission on retargeted sites, twin-lowering body
  - **Net:** +155
- **W13-C:**
  - **File:** `src/xa_air_lower_tvec.aln`
  - **Change:** twin entry-fact list `(wproof-body twin (entry ...))` and the exact W3 entailment check against it (fact and peer map)
  - **Net:** +25
- **W13-C:**
  - **File:** `src/xa_air_lower_tvec.aln`
  - **Change:** proof checker (witnesses, kills, SCC seeds), worker construction, guard-elision helper, fact attachment, peer-drop helper
  - **Net:** +472
- **W13-C:**
  - **File:** `src/xa_air_lower_tvec.aln`
  - **Change:** `xa-air-wproof-certify-fns` (final AIR-H, fingerprints, certificate table)
  - **Net:** +60
- **W13-C:**
  - **File:** `src/xa_air_lower_tvec.aln`
  - **Change:** `xa-air-wproof-lin-canon` (peer renaming and term sort over the Pillar C normal form), certifier `lenof` map, certifiable-subset bound check
  - **Net:** +18
- **W13-C:**
  - **File:** `src/xa_air_lower_tvec.aln`
  - **Change:** `xa-air-wproof-l-check` (AIR-L revalidation or demotion), `xa-air-wproof-rename`
  - **Net:** +80
- **W13-C:**
  - **File:** `src/xa_air_lower_tvec.aln`
  - **Change:** W2 predicate re-derivation table `xa-air-wproof-l-guard-pats`, twin construction, same-rep demotion target selection, `xa-air-wproof-module-proposals-p`
  - **Net:** +90
- **W13-C:**
  - **File:** `src/xa_air_lower_mod.aln`
  - **Change:** moves fact attachment to `lower_tvec`, keeps a hook
  - **Net:** -35
- **W13-C:**
  - **File:** `src/xa_air_lower.aln`
  - **Change:** guard-elision hook
  - **Net:** +12
- **W13-C:**
  - **File:** `src/xa_air_opt_airl_b.aln`
  - **Change:** one call to the peer-drop helper on copy, one call to `xa-air-wproof-l-check` as the last step of `xa-air-opt-l-fn`
  - **Net:** +5
- **W13-C:**
  - **File:** `src/xa_air_fmt.aln`
  - **Change:** print and parse of 2 fact forms
  - **Net:** +20
- **W13-C:**
  - **File:** `src/xa_air_opt_selftest.aln`
  - **Change:** fact and proof-checker selftests, forged-fact negatives (larger corpora in `tests/regress/w/w13c_*`)
  - **Net:** +160
- **W13-D:**
  - **File:** `src/xa_air_opt_loop_vec.aln`
  - **Change:** `v.fma` from `l.fma`, `v.sdot` and FP16 families
  - **Net:** +380
- **W13-D:**
  - **File:** `src/xa_air_opt_loop_slp.aln`
  - **Change:** SLP `v.fma` lanes (independent lanes only)
  - **Net:** +120
- **W13-D:**
  - **File:** `src/xa_air_rt.aln`
  - **Change:** Alien-S v2 forms for the 5 ops
  - **Net:** +60
- **W13-D:**
  - **File:** `src/xa_air_rt_w1_num.aln`
  - **Change:** integer-only FMA core, `rt_fma_soft_*` / `rt_fmsub_soft_*` scalar and vector-in-memory forms, FP16 scalar and vector helpers, builtin routines
  - **Net:** +520
- **W13-D:**
  - **File:** `src/xa_air_lower_h2l_ops.aln`
  - **Change:** `f64-fma` / `f32-fma`, `--fp-contract=fast` contraction
  - **Net:** +70
- **W13-D:**
  - **File:** `src/xa_air_rt_link.aln`
  - **Change:** `rt_has_f16c` flag and soft-FMA / builtin closure registration (second table half)
  - **Net:** +12
- **W13-D:**
  - **File:** `src/xa_air_rt_link.aln`
  - **Change:** `xa-air-fpx-soft-helper` selection table and its shaker implication arm
  - **Net:** +25
- **W13-D:**
  - **File:** `src/xa_air_rt_link.aln`
  - **Change:** memoized whole-runtime `xa-air-rt-fpre-table`
  - **Net:** +12
- **W13-D:**
  - **File:** `src/xa_air_rt_x64_tmpl.aln`
  - **Change:** template reader parses `(fpre NAME avx2-fma)` records into the index, `xa-air-m4b-tmpl-fpre-p`
  - **Net:** +20
- **W13-D:**
  - **File:** `src/xa_air_rt_x64_tmpl_num.aln` (generated)
  - **Change:** regenerated shard (estimate, measured at regeneration)
  - **Net:** +60
- **W13-D:**
  - **File:** `src/xa_air_rt_x64_tmpl_*.aln` (generated)
  - **Change:** computed `(fpre avx2-fma)` precondition records of the `*_avx` kernels
  - **Net:** +10
- **W14-A:**
  - **File:** `src/xa_air_opt_ipa.aln`
  - **Change:** exported-callee block cap at the ret-SROA candidate site
  - **Net:** +40
- **W14-A:**
  - **File:** `src/xa_air_rt_w2_par_pool.aln`
  - **Change:** explicit worker-count override read once at pool init
  - **Net:** +10
- **W14-B:**
  - **File:** `src/xa_air_opt_pwf.aln`
  - **Change:** `xa-air-opt-trap-merge-fn`
  - **Net:** +140
- **W14-B:**
  - **File:** `src/xa_air_opt_airl_b.aln`
  - **Change:** one call at the end of `xa-air-opt-l-fn`
  - **Net:** +2
- **W14-D:**
  - **File:** `src/xa_air_rt_pal_lib.aln`
  - **Change:** `rt_has_lse` in `rt_lib_do_init`
  - **Net:** +12
- **W14-D:**
  - **File:** `src/xa_air_rt_link.aln`
  - **Change:** `rt_has_lse` registration
  - **Net:** +6
- **W14-D:**
  - **File:** `src/xa_air_rt_core.aln`
  - **Change:** `rt_print_backtrace` strips each loaded return address through `rt_strip_ra`
  - **Net:** +8
- **W14-D:**
  - **File:** `src/xa_air_rt_x64_tmpl_core.aln` (generated)
  - **Change:** regenerated shard (estimate)
  - **Net:** +4
- **W14-C:**
  - **File:** none
  - **Change:** none
  - **Net:** 0
- **Total:**
  - **File:** 69-file glob
  - **Net:** **+4,081**

Per-track estimates: W13-0 +111, W13-A +197, W13-B +1,185, W13-C +1,077, W13-D +1,289, W14-A +50, W14-B +142,
W14-C 0, W14-D +30.

Per-track ceilings (sum 8,000, cumulative from the program base): W13-0 150, W13-A 600, W13-B 2,400, W13-C 1,600,
W13-D 2,200, W14-A 200, W14-B 400, W14-C 0, W14-D 150, reserve 300.

</details>

### 2.2 Every touched file, owner and headroom

Projected sizes include every track that touches the file across both waves. Files projected above 2,950 carry an
explicit fallback: new helpers go to the listed overflow file and the hot file receives only a call. Every changed
definition must stay `<= 150` LOC; a definition already within 10 lines of the cap is split mechanically in the
scaffolding commit before anyone adds to it (`xa-air-rt-bclo-table` is already split on main, and W13-D adds only to
`xa-air-rt-bclo-table-b`, 89 lines). Each track's measured ledger lists every changed
definition with its before and after length.

<details>
<summary>AIR files (glob plus <code>src/xa_air.aln</code>)</summary>

- **`src/xa_air.aln`:**
  - **Owners:** W13-0
  - **Now -> projected:** 2,259 -> 2,301
- **`src/xa_air_verify.aln`:**
  - **Owners:** W13-0, W13-C
  - **Now -> projected:** 2,802 -> 2,872
- **`src/xa_air_ra.aln`:**
  - **Owners:** W13-A
  - **Now -> projected:** 2,621 -> 2,658
- **`src/xa_air_ra_emit.aln`:**
  - **Owners:** W13-A
  - **Now -> projected:** 2,737 -> 2,897
- **`src/xa_air_ra_alloc.aln`:**
  - **Owners:** W13-0 (one call)
  - **Now -> projected:** 2,914 -> 2,916
- **`src/xa_air_opt_sroa.aln`:**
  - **Owners:** W13-0 (one guard)
  - **Now -> projected:** 2,595 -> 2,597
- **`src/xa_air_lower_dual.aln`:**
  - **Owners:** W13-0, W13-B
  - **Now -> projected:** 662 -> 1,362
- **`src/xa_air_opt_ipa.aln`:**
  - **Owners:** W13-B, W14-A
  - **Now -> projected:** 1,847 -> 2,197
- **`src/xa_air_lower_h2l.aln`:**
  - **Owners:** W13-B
  - **Now -> projected:** 1,535 -> 1,595
- **`src/xa_air_selftest.aln`:**
  - **Owners:** W13-B
  - **Now -> projected:** 2,721 -> 2,871
- **`src/xa_air_lower_h2l_flow.aln`:**
  - **Owners:** W13-0 (one certifier call), W13-C
  - **Now -> projected:** 2,980 -> 2,966 (calls only; every W13-C body goes to `lower_tvec`)
- **`src/xa_air_lower_tvec.aln`:**
  - **Owners:** W13-0, W13-C (overflow)
  - **Now -> projected:** 402 -> 1,317
- **`src/xa_air_lower_mod.aln`:**
  - **Owners:** W13-C
  - **Now -> projected:** 2,998 -> 2,963
- **`src/xa_air_lower.aln`:**
  - **Owners:** W13-0, W13-C
  - **Now -> projected:** 2,815 -> 2,831
- **`src/xa_air_opt_airl_b.aln`:**
  - **Owners:** W13-C, W14-B
  - **Now -> projected:** 2,966 -> 2,973 (calls only; helpers in `lower_tvec` / `opt_pwf`)
- **`src/xa_air_fmt.aln`:**
  - **Owners:** W13-0, W13-C
  - **Now -> projected:** 1,640 -> 1,672
- **`src/xa_air_opt_selftest.aln`:**
  - **Owners:** W13-C
  - **Now -> projected:** 2,768 -> 2,928 (further corpora go to `tests/regress/w/w13c_*`)
- **`src/xa_air_opt_loop_vec.aln`:**
  - **Owners:** W13-D
  - **Now -> projected:** 2,439 -> 2,819
- **`src/xa_air_opt_loop_slp.aln`:**
  - **Owners:** W13-D
  - **Now -> projected:** 1,682 -> 1,802
- **`src/xa_air_rt.aln`:**
  - **Owners:** W13-D
  - **Now -> projected:** 2,568 -> 2,628
- **`src/xa_air_rt_w1_num.aln`:**
  - **Owners:** W13-D
  - **Now -> projected:** 1,917 -> 2,437
- **`src/xa_air_lower_h2l_ops.aln`:**
  - **Owners:** W13-D
  - **Now -> projected:** 2,306 -> 2,376
- **`src/xa_air_rt_link.aln`:**
  - **Owners:** W13-D, W14-D
  - **Now -> projected:** 2,057 -> 2,112
- **`src/xa_air_rt_x64_tmpl.aln`:**
  - **Owners:** W13-D (hand-written reader)
  - **Now -> projected:** 572 -> 592
- **`src/xa_air_rt_x64_tmpl_num.aln`:**
  - **Owners:** generated
  - **Now -> projected:** 160 -> about 220
- **`src/xa_air_rt_x64_tmpl_core.aln`:**
  - **Owners:** generated
  - **Now -> projected:** 140 -> about 144
- **`src/xa_air_rt_core.aln`:**
  - **Owners:** W14-D
  - **Now -> projected:** 1,908 -> 1,916
- **`src/xa_air_rt_pal_lib.aln`:**
  - **Owners:** W14-D
  - **Now -> projected:** 1,672 -> 1,684
- **`src/xa_air_rt_w2_par_pool.aln`:**
  - **Owners:** W14-A
  - **Now -> projected:** 2,526 -> 2,536
- **`src/xa_air_opt_pwf.aln`:**
  - **Owners:** W14-B
  - **Now -> projected:** 2,069 -> 2,209

</details>

<details>
<summary>Backend, object, DWARF and compiler driver files</summary>

- **`src/xa_be_x64.aln`:**
  - **Owners:** W13-0, W13-D (overflow)
  - **Now -> projected:** 2,447 -> about 2,815 (FP legalization, `fpre` precondition fixpoint, `rt-air-v1` dump section with its `stub`, `roots`, `drefs`, `data-args` and `data-objs` records, moved `l.fma` dispatch, frame-hook and layout-slot calls)
- **`src/xa_be_x64_isel_a.aln`:**
  - **Owners:** W13-0, W13-B
  - **Now -> projected:** 2,990 -> `<= 2,998` (net `<= +8` including the W13-0 layout-slot calls; bodies in `xa_be_x64_leaf.aln`)
- **`src/xa_be_x64_isel_b.aln`:**
  - **Owners:** W13-D
  - **Now -> projected:** 2,973 -> `<= 2,988` (dispatch arms only; bodies in `xa_be_x64.aln`)
- **`src/xa_be_x64_term.aln`:**
  - **Owners:** W13-0, W13-B, W14-B
  - **Now -> projected:** 2,863 -> about 2,934 (overflow: `xa_be_x64_leaf.aln`)
- **`src/xa_be_x64_leaf.aln`:**
  - **Owners:** W13-0, W13-B, W14-B
  - **Now -> projected:** 1,278 -> about 1,831 (including the x86-64 `-v2` binding records)
- **`src/xa_be_x64_opts_b.aln`:**
  - **Owners:** W13-0 (hook calls only)
  - **Now -> projected:** 2,936 -> 2,942
- **`src/xa_be_a64_abi.aln`:**
  - **Owners:** W13-0, W13-A (overflow), W14-D (atomic MIR call model only)
  - **Now -> projected:** 2,186 -> about 2,625
- **`src/xa_be_a64_isel_a.aln`:**
  - **Owners:** W13-0, W13-B, W14-D
  - **Now -> projected:** 2,229 -> about 2,700
- **`src/xa_be_a64_isel_b.aln`:**
  - **Owners:** W13-0, W13-D, W14-D
  - **Now -> projected:** 2,545 -> about 2,635 (call cluster moved out, D lowering in, W14-D outline-atomic selection)
- **`src/xa_be_a64_term.aln`:**
  - **Owners:** W13-B, W14-B
  - **Now -> projected:** 2,891 -> about 2,936 (pad bodies in `xa_be_a64_peep.aln`)
- **`src/xa_be_a64_peep.aln`:**
  - **Owners:** W13-0, W14-B
  - **Now -> projected:** 645 -> about 850
- **`src/xa_be_a64_api_a.aln`:**
  - **Owners:** W13-0, W14-0, W14-D
  - **Now -> projected:** 1,817 -> about 1,970
- **`src/xa_be_a64_api_b.aln`:**
  - **Owners:** W13-0 (one call), W14-D
  - **Now -> projected:** 2,812 -> about 2,854
- **`src/xa_be_a64_prog_a.aln`:**
  - **Owners:** W14-D
  - **Now -> projected:** 2,874 -> about 2,915 (`rt_has_lse`, `rt_strip_ra`, `br x16` veneer)
- **`src/xa_be_a64_prog_b.aln`:**
  - **Owners:** W13-0 (proposal routing, one condition), W14-0 (region timer hook), W14-D (overflow)
  - **Now -> projected:** 2,418 -> about 2,775 (outline-atomic helpers)
- **`src/xa_be_a64_asm_b.aln`:**
  - **Owners:** W13-D, W14-D
  - **Now -> projected:** 1,569 -> about 1,670
- **`src/xa_be_a64_elf.aln`:**
  - **Owners:** W14-D
  - **Now -> projected:** 2,531 -> about 2,611
- **`src/xa_be_a64_selftest_b.aln`:**
  - **Owners:** W13-A
  - **Now -> projected:** 1,751 -> about 1,900
- **`src/xa_be_wasm.aln`:**
  - **Owners:** W13-D, W14-C (source-row map through `xa-obj-wasm-pp-shake`)
  - **Now -> projected:** 2,977 -> `<= 2,977` after W13-D (`rt_wasm_fma` forwards to the exact routine; fixture updated), `<= 2,992` after W14-C
- **`src/xa_be_wasm_isel.aln`:**
  - **Owners:** W13-D, W14-C (`-g` source-row markers at instruction and terminator emission)
  - **Now -> projected:** 2,875 -> about 2,298 after W13-D (SIMD moved out), `<= 2,323` after W14-C
- **`src/xa_be_wasm_vec.aln`:**
  - **Owners:** W13-0 (stub), W13-D
  - **Now -> projected:** new -> about 820
- **`src/xa_ir_asm_enc.aln`:**
  - **Owners:** W13-D
  - **Now -> projected:** 2,868 -> `<= 2,948` (`+80` cap)
- **`src/xa_ir_asm.aln`:**
  - **Owners:** W13-0 (12 names), W13-D
  - **Now -> projected:** 2,774 -> about 2,819 (name table, def/use lists, GAS printer for `215..226`)
- **`src/xa_obj_elf.aln`:**
  - **Owners:** W14-D
  - **Now -> projected:** 893 -> about 953
- **`src/xa_obj_macho.aln`:**
  - **Owners:** W14-C
  - **Now -> projected:** 998 -> about 1,250
- **`src/xa_obj_coff.aln`:**
  - **Owners:** W14-C
  - **Now -> projected:** 531 -> about 730
- **`src/xa_obj_wasm.aln`:**
  - **Owners:** W14-C
  - **Now -> projected:** 1,200 -> about 1,350
- **`src/xa_dwarf.aln`:**
  - **Owners:** W14-C
  - **Now -> projected:** 1,187 -> about 1,270
- **`src/xa_dwarf_cfi.aln`:**
  - **Owners:** W14-C
  - **Now -> projected:** 1,042 -> about 1,160
- **`src/xa_dwarf_obj.aln`:**
  - **Owners:** W14-0, W14-C
  - **Now -> projected:** 419 -> about 580
- **`src/xa_dwarf_a64.aln`, `src/xa_dwarf_stmt.aln`:**
  - **Owners:** W14-C
  - **Now -> projected:** 119 -> 140, 526 -> 546
- **`src/xa_acr_a64_switch.aln`:**
  - **Owners:** W14-D (landing pads only)
  - **Now -> projected:** 435 -> 441
- **`src/xa_acr_compile_a64.aln`:**
  - **Owners:** W14-D
  - **Now -> projected:** 1,420 -> 1,425
- **`src/xa_acr_compile.aln`, `src/xa_acr_pass.aln`:**
  - **Owners:** W13-0 (proposal routing, one condition each)
  - **Now -> projected:** 1,459 -> 1,460, 1,885 -> 1,886
- **`src/xa_comp_mod_iface.aln`:**
  - **Owners:** W13-C
  - **Now -> projected:** 2,112 -> about 2,284 (`abi-entry` writer and reader, stale-record rebuild)
- **`src/xa_comp_mod_mprelude.aln`:**
  - **Owners:** W13-0, W14-A
  - **Now -> projected:** 2,169 -> about 2,250 (dump roots and evidence hooks, Typed Alien-S dump head, certifier hooks, timers)
- **`src/xa_comp_mod_m4b.aln`:**
  - **Owners:** W13-0 (certifier hooks, proposal routing), W14-0, W14-A
  - **Now -> projected:** 2,516 -> about 2,595
- **`src/xa_comp_mod_mir.aln`:**
  - **Owners:** W13-D
  - **Now -> projected:** 1,075 -> about 1,084 (`rt_has_f16c` data word; `xa-air-par-rt-compile-one` passes the whole-runtime `fpre` table)
- **`src/xa_comp_mod_tramp.aln`:**
  - **Owners:** W13-D
  - **Now -> projected:** 2,566 -> about 2,580 (`rt_has_f16c` in `m4b_detect_cpu_features`)
- **`src/xa_comp_mod_obj.aln`:**
  - **Owners:** W14-0 (debug-context threading), W14-D
  - **Now -> projected:** 1,467 -> about 1,498 (debug options passed to the writers before the object is written; `--a64-lse=auto` and branch-protection dispatch to the export-C trampolines)
- **`src/xa_comp_mod_xao.aln`:**
  - **Owners:** W13-0, W14-A
  - **Now -> projected:** 1,950 -> about 1,975 (`--fp-contract` key, `abi-desc` and stale-rebuild hooks, timer)
- **`src/xa_comp_mac.aln`:**
  - **Owners:** W13-0, W13-D
  - **Now -> projected:** 2,538 -> about 2,550
- **`src/xa_comp_word.aln`:**
  - **Owners:** W13-D
  - **Now -> projected:** 824 -> about 864
- **`src/xa_comp_o2.aln`:**
  - **Owners:** W13-B
  - **Now -> projected:** 2,628 -> about 2,688
- **`src/xa_comp_types*.aln`, `src/xa_comp_caps*.aln`, `src/xa_comp_mac*.aln`:**
  - **Owners:** W14-A
  - **Now -> projected:** net `<= 0` in any file above 2,700

</details>

<details>
<summary>Tools, build lists and tests</summary>

- **`Makefile`:**
  - **Owners:** W13-0, W14-0
  - **Now -> projected:** `COMPILER_MODULES` +1, `IR_VERIFY_MODULES` +4, `XAO_LINKER_MODULES` +1
- **`tools/self_test/xa_st_core.aln`, `tools/xa_cli.aln`, `tools/xa_run_tests.aln`:**
  - **Owners:** W13-0
  - **Now -> projected:** +0..1 each (module lists)
- **`tests/air/run_air_m5b_selftest.aln`, `tests/alien_s/run_alien_s_num_selftest.aln`:**
  - **Owners:** W13-0
  - **Now -> projected:** +1 each
- **`tools/alien_cli/xa_cli_core.aln`:**
  - **Owners:** W13-0, W14-0
  - **Now -> projected:** 1,814 -> about 1,840
- **`tools/alien_cli/xa_cli_compile.aln`:**
  - **Owners:** W14-0, W14-A
  - **Now -> projected:** 2,026 -> about 2,056
- **`tools/alien_cli/xa_cli_daemon_jit.aln`:**
  - **Owners:** W14-A
  - **Now -> projected:** 1,125 -> about 1,135
- **`tools/xa_ir_verify.aln`:**
  - **Owners:** W13-0
  - **Now -> projected:** 309 -> about 317 (`--legacy-dump` and `--image <exe>` parsed into the verifier configuration; inert until A and D)
- **`tools/ir_verify/xa_irv_a64.aln`:**
  - **Owners:** W13-0, W14-0 (hooks only)
  - **Now -> projected:** 2,988 -> `<= 2,997` (evidence hook, Tier-2 hook, v2 root, BP and pad hooks)
- **`tools/ir_verify/xa_irv_a64_csp.aln`:**
  - **Owners:** W13-0 (stub), W13-A
  - **Now -> projected:** new -> about 1,480 (evidence parser, per-path hot and cold range tiling, lowering-pattern table with connected-pattern and result-position checks, AIR-L liveness and eligibility, provenance dataflow)
- **`tools/ir_verify/xa_irv_a64_tier2.aln`:**
  - **Owners:** W13-0 (stub), W13-B
  - **Now -> projected:** new -> about 350
- **`tools/ir_verify/xa_irv_air.aln`:**
  - **Owners:** W13-D
  - **Now -> projected:** 2,264 -> about 2,302 (independent typing of the 5 new ops)
- **`tools/ir_verify/xa_irv_core.aln`, `tools/ir_verify/xa_irv_ct.aln`:**
  - **Owners:** W13-0 (`ct`: `-v2` root migration), W13-D
  - **Now -> projected:** 1,474 -> about 1,850 (including the `fpre` closed-entry-set check over every tiled routine and stub with its byte-offset machine CFG, flag-guard reaching definitions and the least closure `P'`, the image-rooted closure, its target relation T1 to T3, the full executable-segment tiling and the data-word scan), 1,227 -> about 1,256 (def/use and constant-time classes of `215..226`)
- **`tools/ir_verify/xa_irv_mir.aln`:**
  - **Owners:** W13-0 (`xav-mir-dump-root-info`, `xav-mir-dump-strip-ev`), W13-D (`rt_has_f16c` allowlist)
  - **Now -> projected:** 2,489 -> about 2,523
- **`tools/ir_verify/xa_irv_elf_bind.aln`:**
  - **Owners:** W13-0 (`-v2` root migration; the linked-image layout helper `xav-elf-image-layout` over the generalized `xav-elf-load2-p` with separate `p_filesz` / `p_memsz`, and `xav-elf-jmap` exported as `def` for the `--image` jump-table binding; `xav-elf-packed-layout` is unchanged)
  - **Now -> projected:** 201 -> about 240
- **`tools/ir_verify/xa_irv_a64_bp.aln`:**
  - **Owners:** W14-0 (stub), W14-D
  - **Now -> projected:** new -> about 550
- **`tools/ir_verify/xa_irv_pads.aln`:**
  - **Owners:** W14-0 (stub), W14-B
  - **Now -> projected:** new -> about 380
- **`tools/ir_verify/xa_irv_mir_step.aln`:**
  - **Owners:** W13-B
  - **Now -> projected:** 2,159 -> about 2,545 (x86-64 lowering-pattern table, binding checks and Tier-2 rules; overflow: `xa_irv_a64_tier2.aln` for shared helpers)
- **`tools/ir_verify/xa_irv_mir_policy.aln`:**
  - **Owners:** W14-0
  - **Now -> projected:** 1,939 -> 1,942
- **`tools/ir_verify/xa_irv_tests_a64.aln`:**
  - **Owners:** W13-A
  - **Now -> projected:** 2,436 -> about 2,640
- **`tools/ir_verify/xa_irv_encoder.aln`:**
  - **Owners:** W13-D
  - **Now -> projected:** 875 -> about 1,031
- **`tools/xao_linker/xa_xao_interfaces.aln`:**
  - **Owners:** W13-0 (hook only)
  - **Now -> projected:** 2,939 -> 2,942
- **`tools/xao_linker/xa_xao_elf.aln`:**
  - **Owners:** W13-0 (hook only)
  - **Now -> projected:** 2,660 -> about 2,665 (`xal-verify-abi-rels` delegates the whole check, with every object and the target, to the shard)
- **`tools/xao_linker/xa_xao_abi_entry.aln`:**
  - **Owners:** W13-0 (stub), W13-C
  - **Now -> projected:** new -> about 480 (including the whole-`.text` linear decode with its exact guarantee and the AArch64 kind check)
- **`tools/air_eval/xa_air_eval_core.aln`:**
  - **Owners:** W13-C (`--check-facts`)
  - **Now -> projected:** 2,130 -> about 2,210
- **`tools/air_eval/xa_air_eval_exec.aln`, `tools/air_eval/xa_air_eval_builtins.aln`:**
  - **Owners:** W13-D
  - **Now -> projected:** 1,563 -> about 1,763, 2,782 -> `<= 2,850`
- **`tools/eval/xa_eval_builtins.aln`:**
  - **Owners:** W13-D
  - **Now -> projected:** 2,088 -> about 2,150
- **`tools/render/*`:**
  - **Owners:** W13-D (mapping tables only)
  - **Now -> projected:** `<= +40` per file
- **`tests/air_m4b_gen_templates.aln`:**
  - **Owners:** W13-D
  - **Now -> projected:** 942 -> about 962 (whole-runtime `fpre` table in the plan context, per-member records)
- **`tests/compiler/w13*_*`, `tests/multi_target/w13*_*`, `tests/regress/w/w13c_*`, `tests/compiler/w14a_*`, `tests/multi_target/w14*_*`:**
  - **Owners:** owning track
  - **Now -> projected:** new files

</details>

### 2.3 Stage-0, R0 and IP hygiene

- **One new compiler module**, `src/xa_be_wasm_vec.aln`: `src/xa_be_wasm_isel.aln` (2,875) and `src/xa_be_wasm.aln`
  (2,977) cannot absorb five new SIMD128 lowerings. W13-D moves the existing `v.*` lowering (about 600 LOC, from the
  `"v.fma"` dispatch arm and `xa-be-wasm-emit-vfma`) verbatim and adds the new ops there. Registration (W13-0): insert
  `be_wasm_vec.aln` immediately after `be_wasm_isel.aln` in `COMPILER_MODULES`, and at the same position in
  `xat-compiler-modules` (`"xa_be_wasm_vec"`), `xac-compiler-modules` (`"xa_be_wasm_vec.aln"`), `xrt-compiler-modules`
  (`"src/xa_be_wasm_vec.aln"`), `tests/air/run_air_m5b_selftest.aln` and `tests/alien_s/run_alien_s_num_selftest.aln`. Counts:
  185 -> 186 (166 core + 20 ACR); Wave-T21 Pillar C's two modules and `#621`'s `src/xa_air_opt_loop_bw.aln` are
  already counted. If T21 Pillar A lands first, its two modules keep their T21 positions and the counts become 188
  (168 core + 20 ACR); W13-0 rebases its insertion
  only.
- **New tool shards** (not compiler modules): `tools/ir_verify/xa_irv_a64_csp.aln` and `xa_irv_a64_tier2.aln`
  (W13-0), `xa_irv_a64_bp.aln` and `xa_irv_pads.aln` (W14-0) in `IR_VERIFY_MODULES` after `a64.aln`, in that
  order; `tools/xao_linker/xa_xao_abi_entry.aln` (W13-0) in `XAO_LINKER_MODULES` before `xa_xao_interfaces.aln`.
- **Stage-0 rules** for every edit in `src/xa_*.aln`: `def`, `let`/`let*`, `->>`, `cond`, no non-tail direct
  self-recursion, `xa-` prefix, no sibling collisions; re-assemble `src/xa_compiler_all.aln` and verify the
  Stage-2 == Stage-3 fixed point after each track and after integration.
- **Zero external dependencies**: every encoder, object writer and DWARF section is produced natively. Optional host
  tools (`qemu-aarch64`, `llvm-dwarfdump`, `wasm-tools`, `node`, `lldb`, `gdb`, `dsymutil`, `as`, `objdump`) only
  cross-check and print `[SKIP] <check>: <tool> not found` when absent; a skip is never a pass.
- **OSS-only**: every mechanism has a public open-source counterpart (GCC / Clang `-mbranch-protection`,
  `-moutline-atomics`, `-ffp-contract`, DWARF 5, WebAssembly tool conventions); no private names, paths, hosts or
  datasets appear in code, tests or docs.

---

## 3. Cross-Cutting Invariants

Every track restates the subset it touches and adds regression coverage for it.

### 3.1 GC rooting (AIR 6.2)

- **R1**: at every safepoint, every live `val` is in a GC slot or a root register. A cold safepoint satisfies R1 on its
  slow path only, through the save plan; the hot path contains no safepoint.
- **R2**: GC slots and root registers hold GC-safe words. No path added by this program places a raw value in a GC
  slot, `mv-roots`, `extra-args` or any scanned TC word; the `raw-f64-v2` layout never produces an `extra` entry for a
  raw value. The existing typed FP/SIMD `extra-args` overflow of legacy conventions (Section 1.3) is unchanged and
  keeps its current contract. On AArch64 "GC slot" means the byte footprint `[x29 - 8*(N+1), x29 - 8)` of a counted
  frame.
- **R3**: after a safepoint, `val`s are reloaded from their slots.
- **R4**: a frame that writes a root register saves the caller's value into a GC slot.
- **P1**: no `ptr` derived from a `val` or `l.alloc` is live across any safepoint, cold or not.

### 3.2 Verification

- `xa-air-verify-mod` checks every new op and fact form; the W13-C proof checker (Section 7.5) checks guard drops on
  AIR-H and the single H2L funnel refuses uncertified folds. `alien-ir-verify` checks offline MIR for x86-64 and
  `--arch aarch64` with negative corpora for each new rule; from W13-A/B on, compiler dumps use the versioned `-v2`
  roots with **mandatory** per-function evidence (Section 5.5), and the gates never pass `--legacy-dump`.
- The post-RA checker `xa-air-ra-check-result` re-verifies hole-aware crossing and save plans on both targets. The
  post-RA checker and the machine verifier have **separate** negative tests: a fault injected after RA must be caught by
  the machine verifier even when the post-RA checker is bypassed.

### 3.3 Semantics parity

- `-O1 == -O2 == GC64K` for values **and** errors, on x86-64 natively and AArch64 natively or under `qemu-aarch64`.
- IEEE-754: no pass changes the rounding of any float result unless the user asked for it (`f64-fma`, `f32-fma`,
  `--fp-contract=fast`), and then identically at `-O1` and `-O2`. The one documented compatibility change is the
  deliberate contract upgrade of Section 8.2 (existing runtime `l.fma` / `l.fmsub` / `v.fma` users on non-FMA3 x86-64
  hosts become correctly fused; `l.fmsub` with a NaN `b` on x86-64 keeps that NaN's sign).
- `--pure`, `--caps` and sandbox compiles: sandbox JIT compiles keep the `O(N)` allocator and skip every new
  optimization; caps containment is re-checked after optimization.

### 3.4 Backtrace and unwind contract (BT)

AOT backtraces come from the `BTBL` table (closest preceding start, with barriers) and the `x29`/`rbp` frame-record
chain.

- **BT-1**: every return address a runtime error walker reads lies inside the text range of the function that executed
  the call. Cold code is emitted inside the owning function's range; W14-B pads never appear as a return address and are
  covered by a `BTBL` barrier entry so a profiler sample inside a pad resolves to `[alien-rt]`, not to the preceding
  function.
- **BT-2**: the frame-record chain seen by `rt_err_*` and `rt_b_error` is identical to today's for every trap site,
  frameless leaves included.
- **BT-3**: symbol names (`.symtab`, `BTBL`, `-g` subprogram names, `<name>.lambda<N>`) and the mapping from each PC to
  its owning function name do not depend on chunking, scheduling or worker count.
- **BT-4**: with `-g`, a source row is never attributed to a merged trap site from another row.
- **BT-5**: under PAC (W14-D) the backtrace walker strips every loaded return address through `rt_strip_ra`
  (Section 12.2) before lookup, and every CFI program describes the return-address state and the register holding
  the return address at every PC (including the `x17` borrow of `rt_strip_ra`).
- **BT-6**: with `-g`, a CFI unwinder that starts inside `rt_err_*` reached through a W14-B pad recovers the faulting
  function `F` and then its caller `G` with the correct CFA and return address, because `F`'s FDE carries a
  sentinel-PC row (Section 10.2). An unwinder that starts at **any** PC inside a pad (an asynchronous sample)
  recovers `G` with the correct CFA, return address and frame pointer from the pad's per-PC rows; it shows `F` too
  once the pad's frame record is complete (Section 10.2 row tables).

Gate (every track): the backtrace text of the trap corpus (`tests/multi_target/bt_inline_frames_test.aln` plus each
track's trapping fixtures) is byte-identical before and after the track at `-O1` and `-O2` on x86-64 and AArch64, on
**linked** executables.

---

## 4. Track Ownership and Scaffolding

### 4.1 Scaffolding commits

**W13-0** (coordinator; output byte-identical to the wave base on the full corpus, because nothing produces the new
ops, facts, records or flags yet):

1. Module and shard registration: stub `src/xa_be_wasm_vec.aln` (docblock plus `xa-be-wasm-vec-ready-p`) in all six
   lists; stub `tools/ir_verify/xa_irv_a64_csp.aln` (`xav-a64-csp-check` returning ok, A) and stub
   `tools/ir_verify/xa_irv_a64_tier2.aln` (`xav-a64-tier2-check` returning ok, **B**), each with a one-line hook in
   `xav-a64-verify-fn-cfg` (`tools/ir_verify/xa_irv_a64.aln:2820`) that passes it the parsed function entry, its
   instruction vector and CFG, and the dump's AIR-L module; stub `tools/xao_linker/xa_xao_abi_entry.aln`
   (`xa-xao-abi-entry-check` and `xa-xao-abi-entry-rel-ok-p` returning ok, plus the whole link pass
   `xa-xao-abi-entry-verify-links`, C) with a one-line hook in `xa_xao_interfaces.aln`; `xal-verify-abi-rels`
   (`tools/xao_linker/xa_xao_elf.aln`, beside `xal-verify-uniq-links`) hands every linked object (fresh or decoded
   from XAO7 / XAO8) and the target to `xa-xao-abi-entry-verify-links`, which pins every `__air_w_` definition to its
   one defining object (the owners map) and asks `xa-xao-abi-entry-rel-ok-p` about every relocation against such a
   name with all objects, the target and the owners at hand (Section 7.4), so C never edits `xa_xao_elf.aln` or
   `xa_xao_build.aln`. The object format is unchanged (no new XAO line, slot or magic): the x86-64 check of Section 7.4
   decodes each object's whole `.text` itself, so every object stays a byte-identical `XAO7` / `XAO8`.
2. Op table and facts: the five op-table arms (`xa-air-op-info-v`, `xa-air-op-info-l-fl`), their verifier typing, the
   `len-lin` and `shape` arms of `xa-air-fact-valid-p` / `xa-air-fact-dyn-p`, and `xa-air-fact-peer-p`. Every backend
   rejects the new ops with the existing `Unsupported AIR-L instruction` error until W13-D lands.
3. AArch64 call split: move the `c` arm of `xa-be-a64-lower-inst-op` verbatim into `xa-be-a64-lower-inst-op-c` in
   `src/xa_be_a64_abi.aln` (A), and move the internal call-helper cluster (`xa-be-a64-emit-recv-results-ex` through
   `xa-be-a64-emit-call-rt`, about 130 LOC at the top of `src/xa_be_a64_isel_b.aln`) verbatim into
   `src/xa_be_a64_isel_a.aln` (B). `xa-be-a64-lower-inst-op-c` reaches argument staging and result reception only
   through `xa-be-a64-call-stage-args` and `xa-be-a64-call-recv` (B-owned, today's behavior), so A owns the save/reload
   wrapping and B owns the argument and result protocol.
4. x86-64 FMA split: move the `l.fma` / `l.fmsub` arm out of `src/xa_be_x64_term.aln` into
   `xa-be-x64-lower-fma-op` in `src/xa_be_x64.aln` (D), leaving a one-line call, so W13-D never edits the B-owned term
   file.
5. ABI hooks: add the single layout helper `xa-air-int-arg-layout` and its accessor `xa-air-int-arg-slot`
   (`src/xa_air_lower_dual.aln`, B; Section 6.2) returning exactly today's argument **and** result layouts (typed
   `(extra E RK)` overflow included), and replace the nine hard-coded `(fx< fidx 8)` sites of Section 1.3 (both MIR
   use builders, both MIR def builders, both entry splitters, both call splitters and `xa-air-ra-param-prefs`) with
   one call each. Every call-side consumer receives the layout computed from the **call instruction itself** (its
   `(abi ...)` clause, Section 6.2, or today's convention when it has none); `xa-be-x64-mir-build-call-defs` and its
   AArch64 twin gain one `lay` parameter that `xa-be-*-mir-inst-op` computes from `ins`; entry consumers receive the
   layout computed from the function header. So B never edits the A-owned `src/xa_be_a64_abi.aln`, the D-owned
   `src/xa_be_x64.aln` or `src/xa_air_ra_alloc.aln`. The two RA-bridge copies in `src/xa_air_ra.aln` (Section 1.3)
   are not production consumers and keep today's rule. Add frame hooks
   `xa-be-x64-tier2-out-bytes` / `xa-be-a64-tier2-out-bytes` and `xa-be-*-tier2-in-p` (both returning today's value: 0
   and nil) in the same B-owned files. The hooks are called from `xa-be-x64-build-frame-opts`,
   `xa-be-a64-build-frame-with-scan`, both `trim-frame`s, `xa-be-x64-compact-raw-frame`, both
   `rcs-can-strip-frame-p`s and `xa-be-a64-elide-pure-leaf-frame`, so the outgoing Tier-2 area is reserved and never
   trimmed, and a Tier-2 callee is never made frameless, without B editing A-, D- or coordinator-owned frame code.
6. Dump hooks: `xa-dump-air-a64-fns-loop` (`src/xa_comp_mod_mprelude.aln:2083`) appends
   `(xa-be-a64-mir-dump-ev ...)` to each entry and `xa-dump-air-a64-mir-sexp-core` takes its root symbol from
   `xa-be-a64-mir-dump-root`; both live in `src/xa_be_a64_abi.aln` (A). `xa-be-a64-mir-dump-ev` combines the A-owned
   `csp-v1` section with the B-owned `xa-be-a64-tier2-dump-ev` (`src/xa_be_a64_isel_a.aln`). The x86-64
   `xa-dump-air-mir-fns-loop` (`:1987`) gets the same pair (`xa-be-x64-mir-dump-root`, `xa-be-x64-tier2-dump-ev`,
   B-owned in `src/xa_be_x64_leaf.aln`), plus one call to `xa-be-x64-mir-dump-rt-air` (stub in `src/xa_be_x64.aln`,
   D, returning no element) in `xa-dump-air-mir-sexp-core` (`:2016`), which W13-D implements to append the
   `(rt-air-v1 ...)` section (every linked runtime routine, every non-AIR code stub, the selector's roots and the
   code-pointer data words) to **every** x86-64 `-v2` dump whose user module references any runtime routine,
   ordinary user-module dumps included (Section 8.2).
   In W13-0 the roots are today's names and the evidence functions return no
   element, so dumps are byte-identical; `xav-a64-verify-fn-cfg` and the x86-64 reader accept a 7th element, which
   becomes mandatory as soon as a track switches its root to `-v2` (Section 5.5). The Typed Alien-S producer
   (`src/xa_comp_mod_mprelude.aln:2157`) takes its header from the A-owned `xa-be-a64-mir-dump-head (mode air-h
   air-l)` instead of the literal string, and passes its verified `lmod` as `air-l` (today's helper prints `nil nil`, so
   the bytes are unchanged; A's version prints the `-v2` root and the module). The other `-v1` readers move to one
   shared helper in `tools/ir_verify/xa_irv_mir.aln`: `xav-mir-dump-root-info` maps a root to `(arch version)` for
   `xa-air-mir-dump`, `xa-air-a64-mir-dump` and both `-v2` names, and `xav-mir-dump-strip-ev` drops the evidence
   element before an entry reaches a model that does not use it. `xcb-split-dump` (`tools/ir_verify/xa_irv_ct.aln:1156`)
   and `xav-elf-bind-form` (`tools/ir_verify/xa_irv_elf_bind.aln:178`) call them, and both reject a `-v2` entry that
   lacks the evidence element. The `alien-ir-verify` driver (`tools/xa_ir_verify.aln`) parses `--legacy-dump` and
   `--image <exe>` into its configuration (unused until W13-A and W13-D). W13-0 also lands the linked-image layout
   helper `xav-elf-image-layout` (Section 8.2), the verifier table `xav-x64-lower-edges` with its added and removed
   edge rows, and its selftest `tests/compiler/w13_x64_edge_table_test.aln`.
7. Shared guard elision: `xa-air-l-worker-drop-guards` stub in `src/xa_air_lower_tvec.aln` (C) returning the
   function unchanged, called from `src/xa_air_lower_dual.aln` (B) where `__air_lam_<name>_f64` is built.
8. Flags and builtins: `--fp-contract=fast|off` (hidden, forwarded to `cmod`, recorded in the XAO and cache keys in
   `src/xa_comp_mod_xao.aln`), and the `f64-fma`, `f32-fma`, `f16-bits->f32`, `f32->f16-bits` names in
   `src/xa_comp_mac.aln` and the AIR-H name map of `src/xa_air_lower.aln`, all answering "not available in this build".
   (`xa-air-rt-bclo-table` is already split on main; W13-D appends to `xa-air-rt-bclo-table-b`.)
9. Certifier hooks (Section 7.5), always **module-wide and before any partitioning**, never inside a worker: one call
   to `xa-air-wproof-certify-fns` (stub in `src/xa_air_lower_tvec.aln`, C, returning its functions and `data-kinds`
   unchanged) on the full function list in `xa-air-h2l-mod`, in `xa-air-opt-hl-fns` before its 8-way split
   (`src/xa_comp_mod_mprelude.aln`) and in `xa-air-m4b-finish-hmod-par` before `xa-air-split-top-fn` and the LPT
   partition (`src/xa_comp_mod_m4b.aln`). **Proposal routing**: the three chunk-local worker kinds (Section 1.6) are
   started only when `(xa-air-wproof-module-proposals-p cmod0)` (stub returning nil, C) is false: one added
   condition each in `par-fused-p` of `xa-compile-air-m4b-cmod-elf-plan` and `par-p` of
   `xa-air-m4b-stage1-user-mt-opts` (`src/xa_comp_mod_m4b.aln`), in `xa-be-a64-build-elf-from-cmod-tgt`
   (`src/xa_be_a64_prog_b.aln:736`), and in the `par-p` tests of `src/xa_acr_compile.aln` and
   `src/xa_acr_pass.aln`. When it is true, the x86-64 fused path lowers every def module-wide with the existing
   `xa-air-m4b-lower-defs-par` and continues through `xa-air-m4b-finish-hmod-par` (the route the `-O2` inline path
   already uses), and every other path takes its existing sequential module branch. With the stub, every module keeps
   today's route (byte identity). A chunk worker therefore never sees a certificate table: its funnel runs with no
   table, so every fact is inert and no site is retargeted. `xa-air-opt-h-fn-dk` (`src/xa_air_opt_sroa.aln:2775`) returns a
   function carrying the internal `h-final` attribute unchanged. (The AIR-L revalidation call at the end of
   `xa-air-opt-l-fn` is added by C, which owns `src/xa_air_opt_airl_b.aln`.)
10. x86-64 MIR opcode reservation: the twelve names `215..226` of Section 2.1 enter the `src/xa_ir_asm.aln` name
    table; the encoder, GAS printer and `tools/ir_verify` def/use tables reject them until W13-D. Every other opcode
    without an arm (an unassigned id such as `227`, or a negative one) fails closed in the sizer, encoder and GAS
    printer too (`xa-x64-mir-unknown-err`): their catch-all arms no longer size it as 3 bytes, encode it as `idiv`
    and print `imul`, so a W13-D opcode that misses an arm stops the build instead of encoding silently.
11. Reserved clauses and attributes, in **both** AIR parsers: the trailing-clause parser `xa-air-parse-clauses-loop`
    (`src/xa_air_fmt.aln:333`) rejects `(wproof ...)`, `(wproof-body ...)`, `(abi ...)`, `(fma3)`, `(f16c)` and
    `(fpre ...)`, and the function-attribute parser `xa-air-parse-fn-attrs-loop` (`src/xa_air_fmt.aln:1079`), which
    otherwise preserves any list-valued or symbol attribute verbatim, rejects `(wproof-body ...)`, `(fpre ...)` and
    the internal `h-final` before its generic arms; both report `air-parse: reserved (<name> ...) clause` in every
    parsed input, and the printer prints them (dumps only).
12. XAO hooks in `src/xa_comp_mod_xao.aln`, called by both XAO unit compilers (x86-64 in `src/xa_comp_mod_iface.aln`,
    AArch64 in `src/xa_comp_mod_xao.aln`): `xa-xao-abi-desc-emit` receives the formatted object and returns it
    extended by B's `xa-air-dual-abi-desc` (`src/xa_air_lower_dual.aln`, stub returning the object unchanged), and
    `xa-xao-abi-entry-stale-rebuild`, applied in `xa-xao-unpack-extforms` to the interface items every unit compiles
    against, delegates to C's `xa-xif-abi-entry-stale-items` (`src/xa_comp_mod_iface.aln`, stub keeping every item),
    which drops each stale `abi-entry` record so the rebuilt importer calls the checked entry. `--fp-contract` reaches
    the XAO path too: `alien-link --fp-contract=fast|off` adds the `+fp-contract=fast` build-mode suffix (part of the
    compiler cache key) and forwards the flag after `--`, and `xa-xao-cmod-fp-contract` records
    `xa-xao-fp-contract-key` in the unit's `cmod` (slot 11 of its compiler flags, read by `xa-cmod-fp-contract-key`);
    the default `off` changes no key and no byte.

**W14-0** (coordinator, byte-identical):

1. CLI: `--time-phases`, `--a64-branch-protection=`, `--a64-lse=auto` parsed and forwarded; the `-g` target gate in
   `xac-debug-info-err` and `xa-dwarf-obj-cli-post` delegates to `xa-dwarf-target-supported-p`
   (`src/xa_dwarf_obj.aln`, initially the current two-target set).
2. Replace every literal AArch64 frame-record push and pop (`stp-pre 29 30 31 -2` / `ldp-post 29 30 31 2`) in
   `src/xa_be_a64*.aln` with `xa-be-a64-frame-push` / `xa-be-a64-frame-pop` (`src/xa_be_a64_api_a.aln`, today's bytes).
   **`src/xa_acr_a64_switch.aln` is excluded**: its 160-byte switch frame keeps raw, unsigned `x30` handling (Section
   12.2).
3. Create and register `tools/ir_verify/xa_irv_a64_bp.aln` and `tools/ir_verify/xa_irv_pads.aln` with stub predicates
   and one hook each in `xa_irv_a64.aln` (including the `xav-a64-trap-lbl-p` extension point for pad labels) and
   `xa_irv_mir_policy.aln`.
4. Per-chunk hook `xa-be-trap-pads-flush` (stub returning no code) at the end of x86-64 and AArch64 chunk emission
   (`src/xa_comp_mod_m4b.aln` and the AArch64 program builder), implemented by W14-B in its own files. One
   `xa-time-phase-region` call (stub, implemented by W14-A in `src/xa_comp_mod_mprelude.aln`) around the AArch64
   fused `pmap-vec` region of `xa-be-a64-build-elf-from-cmod-tgt` (`src/xa_be_a64_prog_b.aln`).
5. Frame summary: replace the planned boolean with a per-PC return-address state list (`ra-states`, empty by default)
   that W14-D fills and W14-C's CFI writer reads. Pads publish two record kinds at flush that W14-C reads:
   `(pad SYM START SIZE PER-PC-ROWS)` for the pad body and `(pad-site FN-SYM ROW-START ROW-END CFA-OFF RA-OFF FP-OFF)`
   for the sentinel-PC row inside each calling function (Section 10.2).
6. Debug layout handoff: `xa-dwarf-layout-publish` (stub in `src/xa_dwarf_obj.aln`, C) with the `layout-v1` schema of
   Section 11.1, called by nobody yet. Producer side: `xa-compile-air-obj-cli` (`src/xa_comp_mod_obj.aln:1062`) builds
   a debug context `dbg` from the parsed `-g` options with `xa-dwarf-obj-cli-pre` (stub returning nil, C) **before**
   compiling, and threads it as one extra argument through `xa-compile-air-obj-opts-stash` and `xa-obj-finish-isa`
   to the Mach-O, COFF and WASM writer entry points (ignored while nil). `xa-dwarf-obj-cli-post` keeps the ELF
   read-back path only. Byte identity holds because `dbg` is nil in W14-0.

### 4.2 Wave 13 ownership (pairwise disjoint after W13-0)

- **W13-A**: `src/xa_air_ra.aln`, `src/xa_air_ra_emit.aln`, `src/xa_be_a64_abi.aln`, `src/xa_be_a64_selftest_b.aln`,
  `tools/ir_verify/xa_irv_a64_csp.aln`, `tools/ir_verify/xa_irv_tests_a64.aln`, `tests/compiler/w13a_*`,
  `tests/multi_target/w13a_*`. Overflow file: `src/xa_be_a64_abi.aln`.
- **W13-B**: `src/xa_air_lower_dual.aln`, `src/xa_air_opt_ipa.aln`, `src/xa_air_lower_h2l.aln`,
  `src/xa_air_selftest.aln`, `src/xa_be_x64_isel_a.aln`, `src/xa_be_x64_term.aln`, `src/xa_be_x64_leaf.aln`,
  `src/xa_be_a64_isel_a.aln`, `src/xa_be_a64_term.aln`, `src/xa_comp_o2.aln`, `tools/ir_verify/xa_irv_mir_step.aln`
  (x86-64 Tier-2 rules), `tools/ir_verify/xa_irv_a64_tier2.aln` (AArch64 Tier-2 rules, reached through the W13-0 hook
  in `xa_irv_a64.aln`), `tests/compiler/w13b_*`, `tests/multi_target/w13b_*`. Overflow files:
  `src/xa_be_x64_leaf.aln`, `src/xa_air_lower_dual.aln`.
- **W13-C**: `src/xa_air_verify.aln`, `src/xa_air_fmt.aln`, `src/xa_air_lower.aln`, `src/xa_air_lower_mod.aln`,
  `src/xa_air_lower_tvec.aln`, `src/xa_air_lower_h2l_flow.aln`, `src/xa_air_opt_airl_b.aln`,
  `src/xa_air_opt_selftest.aln`, `src/xa_comp_mod_iface.aln`, `tools/xao_linker/xa_xao_abi_entry.aln`,
  `tools/air_eval/xa_air_eval_core.aln`, `tests/compiler/w13c_*`, `tests/regress/w/w13c_*`. Overflow file:
  `src/xa_air_lower_tvec.aln`. W13-C does **not** edit `src/xa_air.aln` (all of its fact-table arms are in W13-0).
- **W13-D**: `src/xa_air_opt_loop_vec.aln`, `src/xa_air_opt_loop_slp.aln`, `src/xa_air_rt.aln`,
  `src/xa_air_rt_w1_num.aln`, `src/xa_air_lower_h2l_ops.aln`, `src/xa_air_rt_link.aln`, `src/xa_be_x64.aln`,
  `src/xa_be_x64_isel_b.aln`, `src/xa_be_a64_isel_b.aln`, `src/xa_be_a64_asm_b.aln`, `src/xa_ir_asm_enc.aln`,
  `src/xa_ir_asm.aln` (names, def/use lists, GAS printer of `215..226`), `src/xa_comp_mod_tramp.aln`
  (`rt_has_f16c` detection), `src/xa_comp_mod_mir.aln` (`rt_has_f16c` data word),
  `src/xa_be_wasm.aln`, `src/xa_be_wasm_isel.aln`, `src/xa_be_wasm_vec.aln`, `src/xa_comp_mac.aln`,
  `src/xa_comp_word.aln`, `tools/ir_verify/xa_irv_encoder.aln`, `tools/ir_verify/xa_irv_air.aln` (independent AIR
  typing of the five ops), `tools/ir_verify/xa_irv_core.aln` and `tools/ir_verify/xa_irv_ct.aln` (MIR def/use and
  constant-time classes of `215..226`), `tools/ir_verify/xa_irv_mir.aln` (adds `rt_has_f16c` to
  `xav-amir-rrip-raw-lbl-p`, so user MIR that tests the new flag RIP-relatively verifies),
  `tools/air_eval/xa_air_eval_exec.aln`,
  `tools/air_eval/xa_air_eval_builtins.aln`, `tools/eval/xa_eval_builtins.aln`, `tools/render/*` (mapping tables
  only), generated template shards, the template generator `tests/air_m4b_gen_templates.aln` and the template reader
  `src/xa_air_rt_x64_tmpl.aln` (whole-runtime `fpre` table handoff, Section 8.2), `tests/compiler/w13d_*`.
  Overflow files: `src/xa_be_x64.aln`, `src/xa_be_wasm_vec.aln`.

Integration dependencies (not file conflicts): B4 and C3 share the XIF1 `abi-entry` schema whose reader and writer C
owns. B owns worker emission and the emitter-produced ABI descriptor (`xa-air-dual-abi-desc`, through the W13-0 XAO
hook); C owns the record, the link-time check and the stale-importer rebuild (Section 7.4); the end-to-end
cross-object test is a joint W13-Z item. B calls C's guard-elision helper through the W13-0 hook. A's dump evidence
function calls B's `tier2-v1` producer through the W13-0 hook.

### 4.3 Wave 14 ownership (pairwise disjoint after W14-0)

- **W14-A**: `src/xa_comp_mod_m4b.aln`, `src/xa_comp_mod_mprelude.aln`, `src/xa_comp_mod_xao.aln` (timer only),
  `src/xa_air_opt_ipa.aln`, `src/xa_air_rt_w2_par_pool.aln`, `src/xa_comp_types*.aln`, `src/xa_comp_caps*.aln`,
  `src/xa_comp_mac*.aln` (hot-path fixes only), `tools/alien_cli/xa_cli_compile.aln`,
  `tools/alien_cli/xa_cli_daemon_jit.aln`, `tests/compiler/w14a_*`.
- **W14-B**: `src/xa_air_opt_pwf.aln`, `src/xa_air_opt_airl_b.aln` (one call), `src/xa_be_x64_term.aln`,
  `src/xa_be_x64_leaf.aln`, `src/xa_be_a64_term.aln`, `src/xa_be_a64_peep.aln`, `tools/ir_verify/xa_irv_pads.aln`,
  `tests/multi_target/w14b_*`.
- **W14-C**: `src/xa_dwarf.aln`, `src/xa_dwarf_cfi.aln`, `src/xa_dwarf_obj.aln`, `src/xa_dwarf_a64.aln`,
  `src/xa_dwarf_stmt.aln`, `src/xa_obj_macho.aln`, `src/xa_obj_coff.aln`, `src/xa_obj_wasm.aln`,
  `src/xa_be_wasm.aln` (source-row map handed to the writer, Section 11.1), `src/xa_be_wasm_isel.aln` (`-g`
  source-row markers in `xa-be-wasm-emit-insts` and `xa-be-wasm-emit-blk`, Section 11.1), `tests/multi_target/w14c_*`.
- **W14-D**: `src/xa_be_a64_abi.aln` (MIR call model of outlined atomics and their `-v2` dump evidence, Section
  12.1), `src/xa_be_a64_api_a.aln`, `src/xa_be_a64_api_b.aln`, `src/xa_be_a64_isel_a.aln` (prologue and epilogue),
  `src/xa_be_a64_isel_b.aln` (atomic lowering and LSE selection), `src/xa_comp_mod_obj.aln` (object CLI dispatch and
  export-C trampoline options), `src/xa_be_a64_prog_a.aln`, `src/xa_be_a64_prog_b.aln`, `src/xa_be_a64_asm_b.aln`,
  `src/xa_be_a64_elf.aln`, `src/xa_obj_elf.aln`, `src/xa_acr_a64_switch.aln` (landing pads only),
  `src/xa_acr_compile_a64.aln`,
  `src/xa_air_rt_pal_lib.aln`, `src/xa_air_rt_link.aln`, `src/xa_air_rt_core.aln`, generated template shards,
  `tools/ir_verify/xa_irv_a64_bp.aln`, `tests/multi_target/w14d_*`.

### 4.4 Integration (W13-Z, W14-Z)

The coordinator merges tracks in the order A, C, B, D (Wave 13) and A, B, C, D (Wave 14), runs `make assemble`,
`make templates`, `make check`, the fixed point, Phase 0 (`xat-phase0-size-lint`, `xat-phase0-modlist-sync`) and Lean on
the integrated tree, regenerates the cumulative measured ledger from the program base (Section 2.1), applies the
documentation deltas of Section 14 (no track edits `docs/`), and runs the mandatory merge adversarial review over the
combined tree.

---

## 5. Track W13-A: AArch64 Cold Safepoints

Zero new AIR opcodes, zero new AIR facts.

### 5.1 Scope

Phase A1 (this wave) converts only what the existing x86-64 mechanism and the AArch64 `l.alloc` path already cover:

1. **Direct cold-block safepoint calls on AArch64**: `call`, `call.u` and `call.rt` in a `cold` block become MIR
   flag-256 cold safepoints with no clobber set **only when their MIR safepoint bit `1` is still set after
   `xa-be-a64-nhr-demote-call`**. A1 therefore converts safepoint calls only, and R1 applies to every converted call.
   A call whose safepoint bit is clear, whether because the callee is `nogc` (bit never set) or because
   `xa-be-a64-nhr-demote-call` cleared it, **stays an ordinary call in A1** (x86-64 converts such calls today; on
   AArch64 that is A2 work with its own negatives).
2. **Loop-exit call marking on AArch64**: `xa-air-ra-xc-mark-exit-calls` runs for `aarch64` targets.
3. **Verifier**: `alien-ir-verify --arch aarch64` and the shared post-RA checker validate every cold safepoint against
   the actual machine code through a versioned dump binding (Section 5.5).
4. `l.alloc` keeps its existing flag-`257` lowering; A1 adds regression coverage on Apple and Android descriptors.

Stays on the ordinary path in A1, each to be admitted later only with its own proof and negatives: `nogc` calls,
`call.clo` (both its direct `blr` path and its `rt_call_clo` scanned-argv path, including the closure environment's
rooting across the handoff), functions with `handler`, `h.catch.enter` or `h.arena.enter`, NHR-demoted calls, sandbox
compiles, and `--acr` compiles.

### 5.2 MIR construction

- `xa-be-a64-lower-inst-op-c` (moved by W13-0) receives the block's cold bit through the MIR walk mask exactly as the
  x86-64 walk does (bit 1024 cold, 4096 keep-ordinary). `xa-be-a64-mir-cold-call` (in `src/xa_be_a64_abi.aln`) sets
  flag 256 and drops the clobber set when all hold: the op is `call`, `call.u` or `call.rt`; the call bit `2` is set;
  flag 256 is not yet set; the safepoint bit `1` is set after `xa-be-a64-nhr-demote-call` has run on the instruction
  (so neither a `nogc` call nor an NHR-demoted call qualifies); the function passes
  `xa-be-a64-cold-csp-ok-p` (no `handler`, `h.catch.enter` or `h.arena.enter`); and the compile is neither sandboxed
  nor `--acr`.
- **Counted frame.** If any flag-256 plan of a function holds a `val` entry, `xa-be-a64-build-frame-with-scan` forces a
  counted frame with `N` covering every GC save slot the plans use. Being framed with a saved LR is not enough.
- **Target predicate.** `xa-air-ra-tgt-cold-calls-p` (`src/xa_air_ra.aln`) is true for x86-64 when `r12` is pinned
  (today's condition, which excludes the x86-64 NHR twin descriptors) and for `aarch64`. On AArch64 a pinned-`x26` test
  would be vacuous because `xa-air-ra-target-a64` always pins `x26`/`x27`; the AArch64 NHR exclusion is per call (the
  safepoint-bit condition above) and per frame (the counted-frame rule), so loop-exit marking can never produce a
  GC-slot write into an uncounted frame: an exit block whose call is NHR-demoted stays an ordinary call even when the
  block is marked cold.
- **Not** converted: `call.ext` / `call.ext.raw` (real C ABI clobbers; FFI frames change `x26`/`x27`/TC state),
  `tailcall*` (terminators), and every case listed as ordinary in 5.1.

### 5.3 Register, slot and emission protocol (AArch64)

- **`x19..x22` (root):**
  - **Live across a cold safepoint:** `val`
  - **Protocol:** none (callee-saved, R4)
- **`x23..x25`, `d8..d15` low 64:**
  - **Live across a cold safepoint:** raw / `f64`
  - **Protocol:** none (callee-saved)
- **`x0..x15` holding `val`:**
  - **Live across a cold safepoint:** `val`
  - **Protocol:** store to a counted GC save slot, reload, scrub to `nil` (7)
- **`x0..x15` holding raw:**
  - **Live across a cold safepoint:** `i64` / `b1`
  - **Protocol:** store to a raw save slot, reload
- **`d0..d7`, `d16..d29`:**
  - **Live across a cold safepoint:** float
  - **Protocol:** `str d` / `ldr d` to a raw save slot
- **any `q` value:**
  - **Live across a cold safepoint:** vector
  - **Protocol:** never crosses: the RA keeps today's rule that SIMD values spill around calls
- **`x16`, `x17`:**
  - **Live across a cold safepoint:** never live across a call or block edge
  - **Protocol:** address and scrub temps
- **`x18`:**
  - **Live across a cold safepoint:** never used
  - **Protocol:** untouched
- **`x30`:**
  - **Live across a cold safepoint:** return address
  - **Protocol:** saved in the frame record

**Stream.** A call in a `cold` block is emitted inline in that block, so `xa-be-a64-lower-inst-op-c` passes the
**main stream `(nth 0 st)`** as the accumulator of `xa-be-a64-emit-csp-saves-cold-onto`, `-reloads-cold-onto` and
`-scrub-gc-cold-onto`, mirroring x86-64 `xa-be-x64-emit-csp-*-in nil`. It never uses the wrappers
`xa-be-a64-emit-csp-saves-cold` / `-restores-cold`, which append to the `l.alloc` out-of-line accumulator
`(nth 1 st)`.

Emission order on the cold path of one call:

1. **Saves**: `xa-be-a64-emit-csp-saves-cold-onto` for the plan at the call's linear position, before any argument
   move. The plan contains only intervals live **across** the call; an argument whose last use is this call is not in
   the plan.
2. **Argument staging** (`xa-be-a64-call-stage-args`): register parallel copy into `x0..x7` / `d0..d7` and
   `extra-args` stores into the scanned TC area. Between the first staging move and the `bl` no safepoint exists, and
   every staged `val` argument is reachable from a staging register or a scanned TC word when the callee starts (the
   callee roots its own parameters).
3. **Call** `bl` (direct) with `mv-marker` handling unchanged.
4. **Result capture**: `xa-be-a64-call-recv` moves every result out of its ABI source register (`x0..`, `d0..`) into its
   destination **before** any reload. A destination never equals a saved register (they interfere).
5. **Reloads** then **scrub** (`movz x16, #7` once, one store per written GC slot; offsets outside `stur` range use
   `xa-be-a64-emit-store-off-onto` with `x17`).

### 5.4 GC root and safepoint proof

Let `S` be a cold safepoint at linear position `p` of function `F`, `L` the set of vregs live across `p`, and `N` the
counted slot count of `F`.

1. **Hot path**: the call is only on the cold path; the hot path has no safepoint at `p`.
2. **R1 at `p`** (safepoint calls only): every `v in L` with rep `val` is in a root register (preserved by the callee's
   R4) or in a caller-saved register `r` with plan entry `(v r g)`, `g < N`; step 1 stored `r` to the word at
   `x29 - 16 - 8*g` before the `bl`. Dying arguments are rooted by the callee from step 2 on.
3. **R2**: the GC slot footprint is `[x29 - 8*(N+1), x29 - 8)`. The prologue nil-fills it; a slot holds a tagged `val`
   only between step 1 and step 5 and is reset to `nil` in step 5. Raw save slots lie in the raw area, outside the
   footprint and outside the count header `[x29 - 8, x29)`.
4. **R3**: the collector updates `g` in place; step 5 reloads `r` from `g` after result capture.
5. **P1**: the planner never saves a `ptr`; the verifier re-checks it.
6. **Unwind**: catch, handler and arena functions are excluded, so no non-local exit skips step 5; `rt_b_error` and
   `rt_err_*` are noreturn.

### 5.5 Verifier rules and dump binding

**Mandatory versioned dump.** From W13-A on, `xa-be-a64-mir-dump-root` returns `xa-air-a64-mir-dump-v2`. In a `-v2`
dump **every** function entry has exactly 7 elements, the 7th being the evidence element, even when it is empty:

```text
(ev 1
  (csp-v1 N-COUNTED PROLOGUE-END                         ; index of the last counted-GC prologue store
    (imap (AIR-BLK AIR-IDX PATH MACH-START MACH-END) ...)  ; every lowering path of every AIR-L instruction ->
                                                         ; half-open machine range (hot or cold, below)
    (def (AIR-VID ((PATH MACH-IDX RES-POS) ...) LOC) ...)  ; every AIR-L value: one defining anchor per lowering
                                                         ; path whose obligation defines it (per receive arm
                                                         ; for a receive-anchored result), (instruction, result
                                                         ; position); `dead` for a value with no AIR-L use
    (use (AIR-BLK AIR-IDX OPND ((PATH MACH-IDX) ...) LOC) ...)  ; every operand use: the read per lowering path
                                                         ; whose obligation reads OPND
    (calls (BL-INDEX ORIGIN SP-BIT) ...)                 ; every machine bl/blr; ORIGIN (air BLK IDX PATH)
                                                         ; or (rt KIND)
    (site BL-INDEX (plan (VREG AIR-VID REG CLASS SLOT) ...)) ...)  ; one per flag-256 call; CLASS val | raw | fp
  (tier2-v1 ...))                                        ; Section 6.2, produced by B
```

- `BL-INDEX` and `MACH-IDX` index the entry's final instruction vector (the vector the verifier walks). The AIR-L
  module is the dump's own (passed to the shard by the W13-0 hook).
- **Per-path ranges, hot and cold.** The final vector is the prologue, then the **hot body** (the blocks in emitted
  order), then the **cold tail**, the out-of-line accumulator that `xa-be-a64-emit-fn-body-ex` appends after every hot
  block (`src/xa_be_a64_api_b.aln:1076`). `PATH` names one lowering path of the AIR instruction in the verifier's
  **lowering-pattern table** `xav-a64-csp-lower-roles` (below). A **hot** path (`main` for single-path lowerings,
  `fast` for the dispatching `call.clo`) has exactly one hot range per AIR instruction, and the hot ranges tile each
  block's machine code in AIR instruction order (terminator last), agreeing with the machine CFG's labels at block
  boundaries; RA glue (moves, spills, reloads, the parallel copy) belongs to the hot range of the AIR instruction it
  precedes. A **cold** path (`slow` for the dispatching `call.clo`; `(rt-cold K)`, `K = 0, 1, ...`, for the out-of-line
  paths of `l.alloc`, of the divide family `l.sdiv` / `l.udiv` / `l.srem` / `l.urem` and of every other op the
  table lists with one) has exactly one cold range per path the
  table requires, and the cold ranges tile the cold tail exactly (no gap, no overlap, no instruction outside a
  range). Each cold range begins with a label that is targeted by at least one branch inside its **owning** hot range
  (the hot range of the same AIR instruction) and by no branch from anywhere else, never falls through into the next
  range, and ends either in an unconditional `b` to a label inside its owning hot range or in a noreturn trap (`bl` of
  a noreturn routine followed by `brk #0`). The stack-guard and fuel slow paths, if the emitter places them in the
  tail, are cold ranges owned by the pseudo-instruction `(prologue)` and may contain only `(rt guard)` and
  `(rt poll)` calls.
- `(rt KIND)` names a backend-introduced call: `trap` (`bl rt_err_*` or another noreturn routine followed by
  `brk #0`), `trap-user` (the forwarding trap call below), `alloc` (the out-of-line `rt_alloc` of an `l.alloc`),
  `guard` (the stack-guard slow path) and `poll`; each is accepted only at an instruction matching that kind's machine
  shape inside a hot or cold range owned by the matching AIR instruction (or by `(prologue)` for `guard` and `poll`).
  The trap kinds are:

  - **`(rt trap)`:**
    - **Machine shape:** `bl` of a noreturn-set routine, then `brk #0`
    - **Admitted owner:** any table trap path (`noreturn`)
  - **`(rt trap-user)`:**
    - **Machine shape:** `bl rt_b_error`, then the forwarding epilogue
    - **Admitted owner:** hot `main` of `trap user` only

  `(rt trap-user)` is a **checked forwarding-trap origin**: it is accepted only for the single `bl rt_b_error` of
  the hot `main` range of an AIR `trap` terminator whose kind operand is `user` (`src/xa_be_a64_term.aln:1478`),
  only when that `bl` is preceded in the range by the argv staging, `movz x0, #argc` and the argv pointer in `x1`,
  and only when it is followed by the stage-slot scrub and the `xa-be-a64-emit-mv-fwd-epilogue` sequence of the
  `forward` exit below (no `brk #0`). The rejection covers **backend-introduced** calls only: a `(rt ...)`-origin
  `bl rt_b_error` anywhere else, a `(rt trap-user)` origin on any other `bl` or in any other owner (an `i64` bounds
  trap, a cold range, `(prologue)`), and a `(rt trap)` origin on the `trap user` call (whose shape has no `brk #0`)
  are rejected by A-CSP-1. An **explicit AIR call** to `rt_b_error` is not a backend call and validates normally
  through its `(air BLK IDX main)` origin under the A-CSP-1 bijection: for example the runtime routine
  `rt_w1s_pl_err` calls it through `call-void` (`src/xa_air_rt_w1_sys_gc_b.aln:2306`, lowered by
  `src/xa_air_rt.aln:1438` to an AIR `call`).
- **Path obligations.** For every (AIR instruction, path) pair the table also fixes an obligation
  `(EXIT RESULTS READS)`, evaluated under the same predicate; A-CSP-0 checks each path against its own obligation,
  never against the obligation of another path:
  - `EXIT` is one of exactly three machine exits, matching the three live AArch64 lowerings:
    - `rejoin`: the range continues into the next AIR instruction or ends in `b` to a label inside its owning hot
      range; every hot range of a non-terminator is `rejoin`;
    - `noreturn`: the range ends in `bl` of a routine in the verifier's noreturn set (`rt_div_zero`, `rt_err_*`,
      `rt_prim_oob*`, the other `rt_*` trap routines of the table) immediately followed by `brk #0`, and no branch
      leaves it;
    - `forward`: the `trap user` lowering of `src/xa_be_a64_term.aln:1478`, exactly argv staging, `movz x0, #argc`,
      the argv pointer in `x1`, `bl rt_b_error`, the stage-slot scrub (`movz x16, #7` plus one store per staged
      slot, `xa-be-a64-scrub-stage-slots`) and the forwarding epilogue of `xa-be-a64-emit-mv-fwd-epilogue`
      (`src/xa_be_a64_term.aln:275`: `ldr x16, [x28, #224]`, `cmp x16, x29`, `b.ne .Lmvfw_`, the marker
      forward `ldr x16, [x29]` / `str x16, [x28, #224]`, the label, the profiling exit, the function epilogue and
      `ret`), with no `brk` and no branch out of the range other than the `b.ne` to its own `.Lmvfw_` label.
      `forward` is admitted only on the hot `main` path of a `trap` terminator whose kind is `user`.

    The verifier reads `EXIT` from the machine code and requires it to equal the table's: a `noreturn` path whose
    range rejoins or forwards, a `rejoin` path of a non-terminator that ends in a trap or a `ret`, a `forward` path that ends in
    `brk #0`, or a `forward` exit on anything but `trap user`, is rejected.
  - `RESULTS` is the set of result positions the path must define: all of them on a `rejoin` path and **none on a
    `noreturn` or `forward` path**. A value has exactly one anchor on every path whose `RESULTS` contains its position (one per
    receive arm for a receive-anchored result, below) and **no anchor on any other path**; an anchor bound inside a
    `noreturn` or `forward` range is rejected.
  - `READS` is the set of operand positions the path's own range consumes, and only those: a `use` has one read on
    every path whose `READS` contains `OPND` and none on any other path.
  - **Noreturn cold paths.** The `rt_div_zero` path of each registered divide opcode `l.sdiv`, `l.udiv`, `l.srem`
    and `l.urem` (one lowering, `xa-be-a64-emit-divrem`, `src/xa_be_a64_isel_a.aln:855`: the
    `.La_divz_` label, the frameless `stp x29, x30, [sp, #-16]!` / `mov x29, sp` pair when the frame is frameless,
    `bl rt_div_zero`, `brk #0`, all emitted through `xa-be-a64-emit-trap-call-cold`) has obligation
    `(noreturn {} {})`: it defines no quotient or remainder and reads neither operand. The only operand the trap
    decision consumes, the divisor, is read by the `cbz` that branches into the trap range; that `cbz` lies in the
    `main` range, whose obligation is `(rejoin {0} {0 1})` (the dividend bound to the `Rn` and the divisor to the
    `Rm` of the `sdiv` / `udiv`, the `cbz` a required guard read of the same divisor token under the
    connected-pattern rule, and the result anchored at the pattern's last write of the destination: the divide, the
    `msub` of `l.srem` / `l.urem`, or the sign extension of a sub-64-bit result). Every other cold-tail trap the table lists has the same `(noreturn {} {})` obligation (the
    `rt_err_catch_depth` trap of `h.catch.enter`, `src/xa_be_a64_isel_b.aln:416`, reads only thread-context words).
    An AIR `trap` terminator (bounds `rt_prim_oob*`, type `rt_err_*`, `user` through `rt_b_error`,
    `src/xa_be_a64_term.aln:1478`) defines no value: its single hot `main` path has `RESULTS = {}` and `READS` equal
    to exactly the operands it stages as trap arguments (empty for an argument-free trap). Its obligation is
    `(noreturn {} READS)` for the bounds and type kinds (`bl` plus `brk #0`) and `(forward {} READS)` for `user`
    (the forwarding epilogue after `bl rt_b_error`).
- The verifier rejects a `-v2` dump in which any entry lacks the 7th element, has an unknown `ev` version, or lacks
  either section. A `-v1` root is accepted only with `--legacy-dump`, which no gate passes; it exists for historical
  fixtures, which W13-A regenerates where they are compiler output.

**The evidence is a claim, never proof.** The shard `xa_irv_a64_csp.aln` runs an abstract interpretation over the
machine CFG in which every register and every frame word (`x29`-relative) holds a **value token**: `val(v)` for the
AIR-L value `v` whose checked `def` wrote it, the instruction index for an unbound token-creating instruction (address
arithmetic, scratch), `entry(r)` for a register's entry value, `entry-slot(J)` for an incoming Tier-2 word,
`nil7` for the prologue fill, or `clobbered`. Moves, stores and loads **copy** tokens (stores copy the source token
into the written words, loads copy the word's token into the destination), **except** at a checked `def`, which writes
`val(v)` into `LOC` whatever its opcode (so a checked copy-only definition, below, re-tokens); every other instruction
creates a fresh token in each register it writes; `bl`/`blr` set every AAPCS64 caller-saved register (`x0..x18`,
`x30`, `d0..d7`, `d16..d31`, all `q` upper halves) to `clobbered` except the result registers of the call's layout
(which a dynamic multi-value receive turns into `mvret(c, k)` tokens for `k >= 1`, below); a
join of differing tokens yields `clobbered`. Because tokens of bound values are named by the AIR value and not by the
instruction, the two lowering paths of one `call.clo` both write `val(v)` into the result register and their join at
the common label keeps `val(v)`. Everything the rules require is derived from the bound AIR-L function and the
machine code; the evidence only supplies the binding, and every binding is checked in both directions.

**Checked lowering relationships.** Membership in an AIR instruction's machine range is necessary but never
sufficient. The verifier's own table `xav-a64-csp-lower-roles` (`tools/ir_verify/xa_irv_a64_csp.aln`, A) maps each
AIR-L opcode class, **under a predicate the verifier evaluates on the dumped AIR-L instruction**, to its exact set of
lowering paths (hot and cold) and, per path, to a **lowering pattern**: the admissible machine opcodes and operand
roles of (a) each result `k` and (b) each operand `i`, and the data links that connect them:

- *Value ops* (`l.add`, `l.load`, `l.cmp`, `v.*`, ...): result `k` is written by the destination field (`Rd` / `Rt` /
  `Vd`) of an instruction in the op's opcode set (for `l.add`: `add`, `adds`, `sub` with a negated immediate,
  `madd`; for `l.load`: the `ldr` / `ldur` family of the result width); operand `i` is read by the source field the
  table assigns to that position (`Rn` / `Rm` / `Ra`, the stored `Rt` of `str` for `l.store` operand 0, the base
  `Rn` for its address operand). A def bound to an address computation, a reload, a scratch move or the wrong
  field of the right instruction is rejected.
- *Calls*: result `k` is written by the call instruction itself into the `k`-th result register of the call's
  recomputed layout; operand `i` is read either by the staging instruction that writes argument position `i` of
  the layout (`mov` / `fmov` into its register, `str` into its Tier-2 slot, or `str` into its `rt_call_clo` argv
  stage slot on the slow path) or, when RA already placed it there, by the call instruction reading that register.
  The machine call sites per AIR call are fixed by the table: `call`, `call.u`, `call.rt`: exactly one `bl` (path
  `main`) to the callee symbol; **`call.clo` is conditional on the exact predicate of
  `xa-be-a64-emit-call-clo-ex`** (`src/xa_be_a64_isel_b.aln:54`), `argc <= 8 && |dsts| <= 1 && all GPR args`, which the
  verifier evaluates on the dumped instruction (`argc` = operands after the closure, `|dsts|` = destinations, an
  argument is GPR unless its AIR-L type has rep kind `fp` or `simd`, an untyped operand counting as `val`):
  - *predicate true, two paths*: hot path `fast` = the tag dispatch (`and`, `cmp x17, #4`, `b.ne` to the cold
    label), the fixed-arity load `ldur x17, [x16, #12]` and its dispatch, which is **`cbnz x17` to the cold label
    when `argc = 0`** and `cmp x17, #argc` then `b.ne` to the cold label when `argc > 0`, the fixed-register
    argument setup, then exactly one `blr x16` after `ldur x16, [x9, #4]`, the join label and result reception; cold
    path `slow` = one cold range holding the argv staging, exactly one `bl rt_call_clo`, the stage scrub and `b` to
    the join label inside the `fast` range;
  - *predicate false, one path*: hot path `main` = optional `str xzr, [x28, #224]` (when the destinations need
    multi-value reception), argv staging, exactly one inline `bl rt_call_clo`, the stage scrub and result reception,
    with **no** `blr`, no `ldur x16, [x9, #4]`, no dispatch branch and no cold range.

  A dump whose path set differs from the predicate's (two paths for an `argc = 9`, multi-value or `f64`-argument
  `call.clo`, or one path for a qualifying one) is rejected. `call.ext*`:
  exactly the `blr` / `bl` of its C ABI sequence; **`l.cas` / `l.xadd` / `l.xchg` (the `l.atomic.*` family) of 4 or 8
  bytes under `--a64-lse=auto`: exactly one `bl rt_a64_{cas,ldadd,swp}_al_{4,8}` whose name matches the op and
  width (Section 12.1)**, with the fixed argument and result registers of that helper; every other op: no
  AIR-origin call (a backend call inside one of its ranges, such as the `rt_alloc` call in the `(rt-cold 0)` range
  of `l.alloc` or the `rt_div_zero` trap in the cold range of an `l.sdiv` / `l.udiv` / `l.srem` / `l.urem`, carries
  an `(rt KIND)` origin).
  A multi-path op has one anchor per path in its `def` entries and one read per path in its `use` entries **as its
  path obligations require**, each checked on its own path (for `call.clo` with two paths, both `rejoin`, the result
  anchors are the `blr x16` and the `bl rt_call_clo`, each writing `x0`, joined at the join label as `val(v)`).
- *Dynamic multi-value results (receive anchors).* A call with two or more GPR destinations that is not a W13-B
  static `raw-mv` call (whose results the call itself writes, Section 6.1), such as a single-path multi-value
  `call.clo` or a direct `call` with 9 results, is received by `xa-be-a64-emit-mv-gpr-recv-core`
  (`src/xa_be_a64_isel_a.aln:2114`; catch handlers use the same core, `src/xa_be_a64_term.aln:1541`), and the
  pattern anchors each result where that receiver produces it:
  - GPR result 0 and every FP / SIMD result: on the call instruction, `(bl|blr, k, x0 | dJ)`, as for one result.
  - GPR results `k >= 1` are **receive-anchored**. The call gives `x1..x7` the token `mvret(c, k)`, which no `use`
    may read and no anchor may name; the anchor is the checked receive operation that turns it into the value, one
    per receive arm, and the arms join at the receiver's done label, so the join keeps `val(v)`:
    - *branchless receiver* (2 to 8 lanes, no lane `>= 8` live): after `ldp x17, x16, [x28, #216]` (count and
      marker), `cmp x16, x29` and `movz x16, #7`, each live lane `k` has one `ccmp x17, #k, #4, eq` (first live
      lane) or `..., gt` (later lanes, `xa-be-a64-clamp-mv-ccmp-loop`) and its anchor
      `csel Xk, Xk, x16, gt`, which must read `mvret(c, k)` in `Rn`, the nil token in `Rm` and the flags of its own
      `ccmp`; the parallel copy after it only copies tokens;
    - *branching receiver* (a lane `>= 8` live): on the marker arm (`ldr x16, [x28, #224]`, `cmp x16, x29`,
      `b.ne .Lmvsng_`, then the count `ldr x17, [x28, #216]` saved to `tmp1`) lane `k` in `1..7` anchors at
      `csel Xk, Xk, x16, gt` after its `cmp x17, #k` (`xa-be-a64-clamp-mv-regs-loop`), and lane `k >= 8` anchors at
      the `ldr` from `[x28, #232 + 8*(k-8)]` after the reloaded-count test `cmp x16, #k` / `b.le` of
      `xa-be-a64-emit-recv-mv-extra-8plus` (`:2050`) and at the `nil` materialization of that test's `.Lmv8n_` arm;
      on the single-value arm `.Lmvsng_` every live lane `k >= 1` anchors at its `nil` materialization
      (`xa-be-a64-emit-recv-fill-nil-xlocs`, `:2006`);
    - **`nil` materialization and the load lane follow the destination kind**, exactly as
      `xa-be-a64-store-const-xloc` (`src/xa_be_a64_abi.aln:1429`) and `xa-be-a64-store-gpr` emit them: for a
      `(gpr . r)` destination the anchor is the register write `movz Xr, #7` (or the `mov` of the constant
      materialization) with `LOC = Xr`; for a `mem` destination the anchor is the frame store (`str` / `stur` of
      `x16`, after `movz x16, #7`, to `[x29 + off]`, or the `x17`-addressed `str` of the far-offset sequence) with
      `LOC` the frame word. Likewise a lane `k >= 8` anchors at `ldr Xr, [x28, #232 + 8*(k-8)]` for a register
      destination and at the `str` / `stur` of `x16` after `ldr x16, [x28, #232 + 8*(k-8)]` for a frame
      destination. Either form is accepted per arm, independently on each arm, provided the anchor writes the lane's
      allocated destination `LOC` and its source token is the nil token (`movz` / `mov` of `#7`) or the TC word
      load; a `movz` to a register other than the lane's destination, or a store to another frame word, is
      rejected;
    - a lane the receiver skips (live flag clear) binds to `dead`, accepted only for a value with no AIR-L use.
  - The marker and count loads, their compares and the `movz x16, #7` are required guard members of the connected
    pattern. A lane bound to the call, to a parallel-copy move after its `csel`, to a `csel` whose condition is not
    `gt` or whose flags come from another lane's compare, or a receiver arm without the lane's anchor, is rejected
    (A-CSP-0).
- *Result positions*: a `def` anchor is the pair **`(MACH-IDX, RES-POS)`** with location `LOC`, not the bare
  instruction. `RES-POS` is the result index `k` of the AIR instruction and `LOC` must be the destination the pattern
  assigns to result `k` in that machine instruction: the single destination field for value ops (`RES-POS = 0` only),
  the `k`-th result register of the recomputed layout for a call, and for an outlined two-result `l.cas`
  `(bl, 0, x0)` for the old value and `(bl, 1, x1)` for the success bit (Section 12.1). Two values may therefore
  share a machine instruction only through distinct result positions with distinct locations that the pattern
  assigns to that instruction.
- *Connected patterns*: inside each (instruction, path) range the verifier builds the def-use graph of the fresh
  tokens created in that range (RA glue only copies tokens and is transparent). The pattern requires (1) that every
  bound operand read of operand `i` reach, through that graph, every result anchor that the pattern makes depend on
  `i` (for value ops every result depends on every operand; for calls the bound argument read places its token in
  the layout register or slot that the call reads; for `l.store` the stored and address operands reach the store),
  and (2) that every non-glue instruction of the range lie on such a chain from a bound operand read or an immediate
  materialization to a result anchor, a store, a branch or a call the pattern requires. An instruction in a
  multi-instruction range that is on no chain is **disconnected** and rejected, so a valid `add` whose bound operand
  reads feed it cannot coexist with an unrelated `add` that carries the result binding.
- *Checked copy-only definitions*: a `def` may be a copy (move or load) **only** where the table marks the value
  `copy-def`: a register parameter (the entry state `entry(r)` of its layout register, or the entry move that reads
  it); a **Tier-2 parameter, whose `def` is the `ldr Xd` / `ldr Dd` from `[x29 + 16 + 8J]` with `J` the parameter's
  recomputed layout slot, reading `entry-slot(J)`** (Section 6.2); and an op the table lists as copy-lowerable
  (same-class `l.bitcast`, `l.mov`), whose def must read `val(u)` of its own operand `u`. Every other `def` is a
  token-creating instruction of the op's opcode set. A copy-def at any other source (another slot, another
  register, another value's token) is rejected.

The bindings are then checked in both directions:

- **A-CSP-0 binding**: `imap` has exactly one entry per (AIR-L instruction, lowering path) that the pattern table
  requires for the dumped function under its predicates, the hot ranges tile the hot body block by block in AIR
  order, agreeing with the machine CFG's labels at block boundaries, and the cold ranges tile the cold tail with the
  entry, ownership and exit rules above; `def` has exactly one entry per AIR-L value (parameters bind to their entry
  copy or Tier-2 load, inside the prologue-to-first-instruction range; a parameter or a skipped receive lane with no
  AIR-L use may bind to `dead`), with exactly one anchor `(MACH-IDX, RES-POS)` on each lowering path of its defining
  instruction whose `RESULTS` contains its position (one per receive arm for a receive-anchored result) and none on
  any other path, so a `noreturn` or `forward` path carries none, each in that path's range, with `RES-POS` equal to the value's
  result index in the AIR instruction, and matching the result role of the pattern (a token-creating instruction of
  the op's opcode set writing `LOC` in the field the pattern assigns to that result position, a checked receive
  operation, or a checked copy-def); `use` has exactly one entry per AIR-L operand use of a value, with one
  `MACH-IDX` on each lowering path of the using instruction whose `READS` contains `OPND` and none on any other
  path, each in that path's range and matching the operand role
  for operand index `OPND`, and the token read there in that field must be `val(v)` on every incoming path; and every
  range satisfies the connected-pattern rule. No two values share a `def` anchor `(MACH-IDX, RES-POS)`, two anchors on
  one `MACH-IDX` must carry distinct result positions and distinct locations the pattern assigns to that
  instruction, and no machine read serves two `use` entries of different operands. A machine read of a GC or
  raw slot outside a `use` or a recorded save/reload/scrub is rejected (Section A-CSP-6). Deleting or forging any
  record makes a value, an operand or an instruction unbound, or makes a bound read see a wrong token.
- **A-CSP-1 call inventory**: the `(air BLK IDX PATH)` origins of `calls` are in bijection with the pairs (AIR call
  origin, lowering path) that the lowering-pattern table requires for the dumped AIR-L function: one per path of each
  `call`, `call.u`, `call.rt`, `call.ext*` and `call.clo` (two for a `call.clo` whose predicate holds, `fast` in its
  hot range and `slow` in its cold range, both mapped to the same AIR index; one, `main`, otherwise) and one per
  outlined 4- or 8-byte `l.cas` / `l.xadd` / `l.xchg`; each machine call lies in the range of its AIR instruction
  for its path, with the table's opcode and target symbol; every other `bl`/`blr` has a
  valid `(rt KIND)` origin, `KIND` one of `trap`, `trap-user`, `alloc`, `guard` and `poll`, each matching its
  machine shape and owner exactly as the trap table above fixes them (so the `bl rt_b_error` of a `trap user` is
  accepted exactly as `(rt trap-user)` in its own `main` range, and the noreturn `bl` of every other trap exactly
  as `(rt trap)`). **`SP-BIT` is recomputed, not read**: the verifier derives
  each AIR call's safepoint status from the dumped AIR-L with its own copy of the rules (call kind; the callee's
  `nogc` attribute in the module or the verifier's runtime routine table; the NHR rule of
  `xa-be-a64-nhr-demote-call` applied to the dumped module) and requires the recorded bit to equal it.
  **Eligible-site set, both directions**: an AIR call is eligible exactly when it is a `call`, `call.u` or
  `call.rt`, its recomputed safepoint status is set, its AIR block is cold (it carries the `cold` attribute or is a
  loop-exit call block by the verifier's own copy of `xa-air-ra-xc-mark-exit-calls` over the AIR-L CFG, minus the
  keep-ordinary cases that function computes), the function has no
  `handler`, `h.catch.enter` or `h.arena.enter`, and the dump mode is neither sandbox nor `--acr`. Conversion is
  deterministic, so the verifier requires `site -> eligible AIR call` **and** `eligible AIR call -> site`: every
  `site` is the `bl` of an eligible call, and every eligible call's `bl` has exactly one `site`. Deleting a `site`
  record (with or without its machine saves) is therefore always rejected.
- **A-CSP-2 completeness from AIR liveness**: for each AIR call `c` the verifier computes, on the dumped AIR-L CFG,
  the set `L(c)` of AIR values defined before `c` and used after it (ordinary SSA liveness, independent of the
  machine tokens, so a call's clobbers cannot hide a value). For every `v in L(c)` with AIR-L type `val` (the rep is
  read from AIR-L, never from the evidence): on every path to `c`'s `bl`, `v`'s `def` token is held in a GC slot
  `< N-COUNTED` or a root register `x19..x22` at the `bl` when `c` is a safepoint, or survives the `bl` in a
  callee-saved register or a raw/GC slot otherwise; for raw values a callee-saved register or a raw slot. No `ptr`
  and no `q` value is in `L(c)` of a safepoint call. For a `site`, the `plan` must equal exactly the set of
  `v in L(c)` whose token is in a caller-saved register just before the saves, with `VREG`/`AIR-VID` matching `def`.
  The post-RA checker (`src/xa_air_ra_emit.aln`) independently re-derives the same sets from the RA result;
  `N-COUNTED` must equal the entry's `n-gc` with the frame counted.
- **A-CSP-3 R1 by provenance**: at a site's `bl`, the slot word of every `val` entry of `L(c)` that is not in a root
  register holds that value's `def` token on every incoming path (a missing or overwritten save is caught even when
  the plan entry is also deleted, because A-CSP-2 requires the plan from `L(c)`).
- **A-CSP-4 R2 by bytes, scoped**:
  - *Prologue region* (from the frame push to `PROLOGUE-END`, which must contain no `bl`, `blr` or branch): stores
    into `[x29 - 8*(N+1), x29)` are allowed only as the shapes of `xa-be-a64-save-counted-gc`
    (`src/xa_be_a64_isel_a.aln:246`): the one `stp Rt1, Rt2, [x29, #-16]` writing slot 0 and the count header
    together, with `Rt2` holding the constant `N-COUNTED` and `Rt1` holding `7` or the entry token of a callee-saved
    root register; and stores of `7` or of root-register entry tokens into slot words `1..N-1`.
  - *Everywhere after `PROLOGUE-END`*: no store may write any byte of the count header `[x29 - 8, x29)`, and no
    store whose bytes overlap the slot footprint `[x29 - 8*(N+1), x29 - 8)` (slots `1..N-1` at
    `[x29 - 8*(N+1), x29 - 16)` and slot 0 at `[x29 - 16, x29 - 8)`; single, paired, pre/post indexed, or through an
    address materialized in `x16`/`x17` from `x29`) may be an `str d`/`str q`, a partial (`w`, `h`, `b`) store or a
    store of a token whose bound AIR value is not `val`, other than the scrub value `7`.
  - *Cold paths*: every slot written between a site's cold-block entry and its `bl` is rewritten with `7` on every
    path from the reload to the cold block's exit.
- **A-CSP-5 reload after capture**: every use of a `v in L(c)` after `c` reads `v`'s `def` token (A-CSP-0), so a
  missing reload or a reload from the wrong slot is a bound read of a wrong token; at the cold path's rejoin the
  token of every value live there equals its hot-edge token; ABI result registers may be read only by result
  capture; no reload writes a register before every result sourced from it has been captured.
- **A-CSP-6 scratch lifetimes and slot reads**: `x16`/`x17` tokens are defined and consumed inside one range (one
  path of one AIR instruction, or one recorded save/reload/scrub sequence); between a definition and its last use
  there is no `bl`/`blr` (the consuming `blr x16` of a `call.clo` `fast` path excepted), no block boundary and no
  branch other than a dispatch branch of the same pattern to its own cold range, whose code reads neither register
  before redefining it; every load from a raw frame slot reads a word
  stored on every path since the prologue, and every load from a GC slot outside the epilogue reads a word stored on
  every path since `PROLOGUE-END`.

**Tests for the footprint**: the bottom slot (`s = N-1`, word `x29 - 8*(N+1)`) and the top slot (`s = 0`, word
`x29 - 16`) are attacked with raw `str d` stores at `N = 1` and at `N = 5`; a non-prologue store to the count header
`[x29 - 8]` is a separate negative; the legal prologue `stp` of every shape of `xa-be-a64-save-counted-gc`
(`k-roots = 0` with `N = 7` and `N != 7`, odd and even `k-roots`, `k-roots = 4`) is a positive.

### 5.6 Tests

Positive (`tests/compiler/w13a_a64_cold_call_test.aln`, natively on AArch64 or under `qemu-aarch64`, `[SKIP]`
otherwise, for `aarch64-linux`, `aarch64-apple-darwin` (object plus MIR dump) and `aarch64-linux-android`):

- an `f64` loop variable crossing a packed setter's FBIP fallback stays in `d16..d29` (zero stack references in the
  loop body);
- a loop result consumed after a runtime call keeps its register (loop-exit marking);
- `val` and raw values live across a cold `call.rt` and `call.u`, with a forced GC in the callee (`GC64K`), produce the
  same values and errors at `-O1` and `-O2`; a cold call whose result source register `x0` also held a saved value;
- binding positives (`-v2` dump accepted): a function with an ordinary qualifying `call.clo` (`argc = 2`) whose
  result is used after the join, bound through two `calls` records (`fast` `blr x16` in its hot range, `slow`
  `bl rt_call_clo` in its cold range) and two-path `def` / `use` entries, and the same with `argc = 0` (`cbnz` arity
  dispatch); **single-path `call.clo`**: one with `argc = 9`, one multi-value `call.clo` with two used destinations and
  one with an `f64` argument, each bound through one `main` hot range holding the inline `bl rt_call_clo` and no cold
  range; in the multi-value one result 0 anchors at `(bl rt_call_clo, 0, x0)` and result 1 at the branchless
  receiver's `csel x1, x1, x16, gt`, never at the call; **branching receive**: a direct `call` with 9 used GPR
  results whose lanes `1..7` anchor at their `csel`s on the marker arm and at their `nil` materializations on the
  `.Lmvsng_` arm, and whose lane 8 anchors at the `ldr` from `[x28, #232]` and at the `nil` materialization of its
  `.Lmv8n_` arm, run twice: once with every live lane allocated to a register (each `nil` arm a `movz Xr, #7`, lane
  8 a direct `ldr Xr`) and once under register pressure that spills lanes 3 and 8 to frame slots (their `nil` arms
  a `movz x16, #7` plus `str` / `stur`, lane 8 an `ldr x16` plus `str`), both accepted; **forwarding trap**: a
  `trap user` with two arguments whose `main` path stages both, calls `rt_b_error` and ends in the forwarding
  epilogue and `ret`, required to pass **both** the A-CSP-0 path-obligation check (`EXIT = forward`,
  `RESULTS = {}`, `READS = {1 2}`) **and** the A-CSP-1 call inventory (its one `calls` record is
  `(BL-INDEX (rt trap-user) SP-BIT)` on the `bl rt_b_error` inside the terminator's `main` range, and the function has no
  other unaccounted `bl`); **AIR-origin `rt_b_error`**: a function containing an explicit AIR `call rt_b_error`
  (the `rt_w1s_pl_err` shape) whose `bl rt_b_error` carries `(air BLK IDX main)`, accepted by A-CSP-1, and the same
  call relabeled `(rt trap-user)` (rejected: owner is no `trap user` terminator);
  **noreturn trap path**: for each of `l.sdiv`, `l.udiv`, `l.srem` and `l.urem`, an instance whose result anchors
  only on `main` (the `sdiv` / `udiv`, or the `msub` for the remainders), whose dividend and divisor
  reads are bound only on `main` (the divisor also read by the `cbz` guard), and whose `rt_div_zero` cold range
  carries no `def` anchor and no `use` read, and the same with a frameless function (the cold `stp` / `mov` pair
  before `bl rt_div_zero`); **multi-block cold tails**: a function with an `l.alloc` in its first block, a qualifying
  `call.clo` in a later block and an `l.sdiv` in a third, whose three cold ranges (`(rt-cold 0)` of `l.alloc`,
  `slow` of `call.clo`, the `rt_div_zero` trap range of `l.sdiv`) tile the appended cold tail, each entered only from its own
  hot range; **two-result CAS**: a fixture `-v2` entry with an outlined 8-byte `l.cas` whose old value binds to
  `(bl, 0, x0)` and whose success bit binds to `(bl, 1, x1)` (W13-A ships it as a fixture because the producer lands
  in W14-D; Section 12.1 adds the compiler-produced positive); a Tier-2 callee whose parameter `def` is its `ldr` from
  `[x29 + 16 + 8J]` (checked copy-def); a same-class `l.bitcast` lowered as `fmov`.

Negative (each rejected by the named rule, separately for the post-RA checker and the machine verifier):

- evidence deletion: delete the whole 7th element of one entry (malformed `-v2` entry); delete only `csp-v1`; rename
  the root to `-v1` without `--legacy-dump` (rejected); delete one `imap`, `def`, `use` or `calls` record (A-CSP-0/1:
  unbound instruction, value, operand or call); delete one plan entry (A-CSP-2);
- **record and machine deletion together** (the evidence record **and** every machine access it describes): delete a
  `site` record together with all of its saves, reloads and scrub stores, leaving an ordinary-looking `bl`
  (A-CSP-1: the eligible call has no site; A-CSP-2/3: a `val` of `L(c)` is held only in a caller-saved register);
  delete a plan entry with its save, its reload and the `use` records of the reloaded value (A-CSP-0: the bound uses
  of `v` are missing; restoring them reads `clobbered`); delete one `use` record and the machine read it describes
  (A-CSP-0: the AIR operand use is unbound); delete the `def` of a value live across a call together with the
  machine instruction (A-CSP-0);
- forgery: bind a `val` value's `def` to an instruction of another AIR instruction's range (A-CSP-0); bind an
  `l.add` result to the address computation or a reload **inside its own range** (A-CSP-0, role mismatch); bind a
  `use` to the right register read by the wrong operand field (`Rm` for operand 0) or by a scratch move in the range
  (A-CSP-0, role mismatch); bind a Tier-2 parameter's copy-def to a load from the wrong slot `J + 1` (A-CSP-0);
  delete the `slow` `calls` record of a `call.clo`, or map its `bl rt_call_clo` to `(rt alloc)` (A-CSP-1); map a
  `call.clo` `fast` path to a `bl` to another symbol (A-CSP-1, opcode and target mismatch); record two paths for an
  `argc = 9` or multi-value `call.clo`, or one `main` path for a qualifying one (A-CSP-0/1, predicate mismatch);
  accept a `cmp` / `b.ne` arity dispatch for `argc = 0` (A-CSP-0, pattern mismatch); a cold range not targeted from
  its owning hot range, one targeted from another instruction's hot range, one that falls through into the next
  range, and a gap or an overlap in the cold tail (A-CSP-0, tiling); an `l.add` range holding a second, unrelated
  `add` that carries the result binding while the bound operand reads feed the first (A-CSP-0, disconnected); bind
  two values to the same `(MACH-IDX, RES-POS)`, or bind the CAS success bit to `(bl, 0, x0)` (A-CSP-0, result
  position); claim
  `SP-BIT = 0` for a safepoint call (A-CSP-1, recomputed); give a non-eligible call a `site` (A-CSP-1); point a
  `site` at another `bl` (A-CSP-1); shift an `imap` range so a hot call appears in a cold block's range (A-CSP-0/1);
  label a backend `bl` of an AIR call as `(rt trap)` (A-CSP-1, shape mismatch);
- path obligations: bind a quotient anchor, or a dividend or divisor `use`, inside the `rt_div_zero` range of an
  `l.sdiv` or `l.urem` (A-CSP-0: the `noreturn` path defines and reads nothing); declare that trap path `rejoin`
  or `forward`, or declare a cold range that ends in `b` back to its owner `noreturn` (A-CSP-0: `EXIT` mismatch);
  declare a `trap user` path `noreturn`, append `brk #0` after its `bl rt_b_error`, drop its forwarding epilogue's
  `ret`, or claim `forward` for an `i64` bounds trap (A-CSP-0: `EXIT` mismatch); record the `trap user` call as
  `(rt trap)`, record an `i64` bounds trap's `bl rt_prim_oob` or an `l.sdiv` `bl rt_div_zero` as
  `(rt trap-user)`, or delete the `trap user` `calls` record (A-CSP-1: origin shape, owner or bijection); bind a `nil` arm anchor to a
  `movz` into a register other than the lane's destination, or to a store into a frame word other than its
  destination slot (A-CSP-0, receive anchors); bind result 1 of a
  dynamic multi-value call to the `bl` (A-CSP-0: `mvret` token), to the parallel-copy move after its `csel`, or to
  a `csel` that consumes another lane's flags; omit the `.Lmvsng_` arm anchor of a live lane, or bind a `use` that
  reads `x1` before its `csel` (A-CSP-0, receive anchors);
- machine faults: save a `val` into a raw slot (A-CSP-2); drop the `nil` scrub (A-CSP-4); `str d` into the bottom and
  the top GC slot at `N = 1` and `N = 5` (A-CSP-4); a non-prologue store to `[x29 - 8]` (A-CSP-4); a prologue `stp`
  whose `Rt2` is not the count (A-CSP-4); reload from the wrong slot (A-CSP-5 join mismatch); reload before capturing
  `x0` (A-CSP-5); a raw reload with no store on one path (A-CSP-6); mark a call in a function with `h.catch.enter`
  (A-CSP-1); mark a `call.ext`, `call.clo` or `nogc` call (A-CSP-1); keep `x16` live across the `bl` (A-CSP-6); an
  uncounted frame with a `val` plan entry (A-CSP-2).

Adversarial fixtures: an arena exit inside a loop whose exit block has a cold call (stays ordinary), two cold calls in
one cold block sharing slots, a cold call with 8 results and `extra-args`, an NHR-demoted exit call and a `nogc` cold
`call.rt` (both stay ordinary).

### 5.7 Acceptance gates

- `make check`, Stage-2 == Stage-3, Lean unchanged; `-O1 == -O2 == GC64K` on the AArch64 corpus.
- `xa-air-ra-loop-stats` over the `--emit-air-l` corpus (`tests/compiler/p11_ra_loop_opt_test.aln`,
  `bench/f64_inline_bench.aln`, packed-setter kernels): no function regresses its loop-weighted move cost; hot-loop
  stack-slot references drop by at least 20% summed over functions that have a converted call.
- Native AArch64 runtime (`[SKIP]` without a host): geomean speedup `>= 5%` on the affected kernels, no kernel slower
  than noise (2%). `.text` growth `<= 0.5%` on every AArch64 target. BT gate on linked executables.

---

## 6. Track W13-B: Unboxed Multi-Value and Extended f64 ABI

Zero new AIR opcodes. Every change applies only to closed-world callees (`def-` not exported, never a first-class
value, never address-taken) or to finalized dual-entry workers; every public entry keeps today's boxed convention.

### 6.1 Raw multi-value returns (B1)

**Protocol.** Raw multi-value (raw-mv) is a **direct-only, statically typed** protocol, separate from the dynamic
`mv-count` / `mv-marker` protocol:

- A raw-mv function carries `(attrs closed-world raw-mv)` and an exact ordered rep vector `rets = (R1 .. Rk)`,
  `Ri in {val, i64, f64}`, `2 <= k <= 8`. Every `ret` carries exactly `k` operands of those reps.
- It is reached only by direct `call.u` / `tailcall.u` whose destinations have the same ordered reps. It is never the
  target of `h.mv.call`, `call.clo`, `funcall`, `apply`, an indirect call, a catch region that forwards multiple values,
  an export, `--lib`, the JIT host or a C entry.
- **Tail edges**: a raw-mv function may tail-call only a raw-mv callee with an identical rep vector, and every function
  that tail-calls a raw-mv callee is itself raw-mv with that vector (greatest fixpoint, demoting whole functions).
- **No dynamic words**: a raw-mv `ret` writes neither `mv-count` nor `mv-marker`. Because no dynamic receiver can
  observe a raw-mv return (previous rules), a stale marker is never read as this function's result. A direct caller
  passes `raw-mv-p = t` to `xa-be-x64-emit-recv-*` / `xa-be-a64-emit-recv-results-ex` and
  `xa-be-a64-emit-mv-gpr-recv-core`, which then skip the marker check and the `nil` clamp.
- **Dynamic path fix**: independently of raw-mv, the `ng >= 2` branch of both `emit-ret`s gains the `no-tc-p` guard that
  the `ng = 0/1` branches already have (a `no-tc` function never writes `gs:[216/224]` / `[x28 + 216/224]`), with a
  regression test.

**Eligibility.**

- `val` lanes: any value. `f64` lanes: each lane individually proven fresh (as for single raw `f64` returns); a lane
  without a freshness proof stays `val`.
- `i64` lanes: only with a representation and range proof (a `fix` fact, a fixnum-range `range` fact, or a value
  produced by fixed-width `l.*` integer ops), never from an annotation alone, so BigInt promotion and overflow errors
  are unchanged.
- Off under `--trace`, `--no-typecheck`, `--profile*`, `--check-contracts`, sandboxes and `.xao` units.

**Register table.**

- **x86-64 SysV, Android:**
  - **GPR lanes (`val`, `i64`):** `rax rdx rcx r8` (max 4)
  - **FP lanes (`f64`):** `xmm0..xmm7` (max 8)
- **Win64:**
  - **GPR lanes (`val`, `i64`):** `rax rdx rcx r8` (max 4)
  - **FP lanes (`f64`):** `xmm0..xmm5` (max 6; `xmm6`/`xmm7` are non-volatile)
- **AArch64 (all):**
  - **GPR lanes (`val`, `i64`):** `x0..x7` (max 8)
  - **FP lanes (`f64`):** `d0..d7` (max 8)
- **`wasm32`:**
  - **GPR lanes (`val`, `i64`):** native multi-value (unchanged)
  - **FP lanes (`f64`):** native

The total arity is still `k <= 8`. A function exceeding a row is demoted whole. Raw-mv never uses `mv-roots`, so on
x86-64 at most 4 GPR lanes exist. The Win64 limit is enforced by a target-aware `xa-be-x64-raw-mv-fp-limit` used by the
eligibility analysis and asserted in `emit-ret`; the existing dynamic-protocol limit `xa-be-x64-fp-ret-count-ok-p` is
unchanged for existing code.

**IR schema** (no new syntax):

```lisp
(func parts ((n i64) (x f64)) -> (i64 f64) (attrs closed-world raw-mv)
  (block entry ((n i64) (x f64))
    (= (a i64) (l.add n (i 3)))
    (= (b f64) (l.fadd x (l.bitcast (type f64) (i #x3FD0000000000000))))
    (ret a b)))
;; caller
(= ((i i64) (y f64)) (call.u (sym parts) n x))
```

**GC.** Between the callee's `ret` and the caller's result capture there is no safepoint. Each `val` lane is a
caller-side vreg defined at the call position, so the RA roots it before the next safepoint (R1). The verifier checks
that every raw-mv call's destinations match the callee's rep vector in order.

**Arena exit.** `h.arena.exit` over a raw-mv result evacuates the `val` positions of the ordered rep vector, in order;
`i64` and `f64` positions need no evacuation. Freshness of each `f64` lane is re-proved after the arena exit.

### 6.2 Extended raw f64 parameters (B2)

Today positions 9 and later (7 on Win64) are boxed.

- **Tier 1 (all targets except Win64)**: extra caller-saved FP registers outside every C ABI argument list. x86-64
  SysV and Android: `xmm8..xmm14` (positions 9..15; `xmm15` stays reserved). AArch64: `d16..d23` (positions 9..16).
  Lengthening the register list is **not** enough (Section 1.3): every consumer obtains positions from the single
  layout helper below.
- **Tier 2 (x86-64 SysV and Android, AArch64)**: positions 16..32 (SysV) or 17..32 (AArch64) in a caller-owned raw
  stack area; boxed from 33.
- **Win64**: unchanged in this wave (positions 1..6 raw, 7 and later boxed). Tier 2 on Win64 is deferred until a
  verified frame diagram covers the 32-byte home space, the private spill area and the emitted SEH unwind codes, and an
  actual Win64 unwind test passes.
- **`wasm32`**: typed parameters, no ceiling, unchanged.

**One signature-derived layout, arguments and results.** `xa-air-int-arg-layout` (`src/xa_air_lower_dual.aln`, B;
stub from W13-0) maps `(target, convention, ordered param reps, ordered result reps)` to a pair of vectors:

- **arguments**, one entry per position: `(gpr I)`, `(fp REG)` (ABI or Tier-1 register), `(tier2 J)`,
  `(extra E RK)` (TC `extra-args` slot `E` with today's typed rep kind `RK in {gpr, fp, simd}`, a `simd` entry
  occupying slots `E` and `E+1`, bounded by `xa-be-*-extra-arg-slot-ok-p`) or `(boxed)`, plus the summary
  `(n-fp-reg . m-tier2)`;
- **results**, one entry per result position: `(gpr R)` (`rax rdx rcx r8` / `x0..x7`), `(fp REG)` (`xmm0..` /
  `d0..`, within the 6.1 table) or `(mv-root K)` (today's dynamic protocol, GPR results 4..7 on x86-64).

`xa-air-int-arg-slot` and `xa-air-int-ret-slot` read one position. The `convention` is `raw-f64-v2` only for a direct
`call.u` / `tailcall.u` / entry of a closed-world `def-` or a finalized dual-entry worker whose callee signature
carries it, and `raw-mv` results only for the 6.1 protocol. Every other convention (`call.rt`, `call.ext*`,
`call.clo`, boxed public entries, runtime routines, C and `export-c` entries, closures, `funcall` / `apply`) maps to
today's layouts exactly, including the typed FP/SIMD overflow of `xa-be-a64-entry-param-split`
(`src/xa_be_a64_isel_a.aln:371`) and its x86-64 twin, so those paths stay byte-identical; a W13-0 selftest compares
the stub against the current splitters for every legacy shape (GPR, FP and SIMD overflow, mixed order, the
1024-slot limit).

**How the layout reaches each consumer.** A consumer never looks the callee up by name. H2L attaches the reserved clause
`(abi CONVS (params REP ...) (rets REP ...))` to a direct call whose callee signature carries `raw-f64-v2` **or**
`raw-mv` (or both), where `CONVS` is exactly the callee's nonempty subset `(raw-f64-v2)`, `(raw-mv)` or
`(raw-f64-v2 raw-mv)` (taken from the module signature table, or for an imported worker from its verified `abi-entry`).
A standalone `raw-mv` callee with ordinary parameters therefore still gets the clause, so its callers use the raw-mv
result half of the layout (no marker check, no `nil` clamp, the 6.1 register table) while the argument half stays
today's convention. The clause is rejected in parsed input (W13-0 item 11), and `xa-air-verify-mod` checks it against
the callee's own header where the callee is in the module (a call to a `raw-mv` callee without the clause, or with a
`CONVS` that differs from the callee's attributes, is rejected). Call-side consumers compute the layout from the call
instruction alone (its clause, or today's convention without one); entry-side consumers (entry splitters, `emit-ret`, RA
preferences, frame hooks) compute it from the function header (`raw-f64-v2` / `raw-mv` attributes and the typed params
and rets). The helper is the only source of positions for:

- MIR constraints: the use builders (`src/xa_be_x64.aln:2012`, `src/xa_be_a64_abi.aln:1526`) and the call-result def
  builders `xa-be-x64-mir-build-call-defs` (`src/xa_be_x64.aln:2106`, whose loop is at `:2094`) and its AArch64 twin
  (`:1558`), which W13-0 extends with one `lay` parameter computed from `ins` by `xa-be-*-mir-inst-op`, so result
  constraints come from the result half of the layout;
- argument staging and entry copies: both call splitters and both entry splitters (`src/xa_be_*_isel_a.aln`);
- RA preferences: `xa-air-ra-param-prefs` (`src/xa_air_ra_alloc.aln:1125`);
- frame sizing: `xa-be-*-tier2-out-bytes` and `xa-be-*-tier2-in-p` sum the `(tier2 J)` entries of the call sites and
  of the function's own signature;
- tail demotion and eligibility in `src/xa_air_lower_dual.aln` (a callee whose layout has `m-tier2 > 0` is demoted
  when a non-self guaranteed tail call reaches it, by recomputing its layout with Tier 2 disabled);
- verification: the post-RA checker and `xa-air-verify-mod` call the same helper; the `tier2-v1` dump evidence records
  the helper's output, which the offline verifiers (`xa_irv_mir_step.aln`, `xa_irv_a64_tier2.aln`) recompute with
  their own independent copy of the rule from the dumped AIR-L signature and compare entry for entry.

W13-0 performs the nine call-site replacements with the stub returning today's layout; W13-B then changes only the
helper's body and its own files. A Phase-0 grep in `tests/compiler/w13b_layout_sites_test.aln` asserts that no
`(fx< fidx 8)` or `(fx< fidx 6)` remains in `src/xa_be_*.aln` or `src/xa_air_ra_alloc.aln`. The grep deliberately
excludes `src/xa_air_ra.aln`, whose two RA-bridge copies (`:1041`, `:1083`) serve RA unit tests only and keep today's
rule; the test asserts instead that no production backend calls `xa-air-ra-bridge-build-uses-raw` or
`xa-air-ra-bridge-build-defs`.

**Tier-2 frame diagrams** (addresses grow upward; one Tier-2 slot `j` is 8 bytes; `m` is the callee's Tier-2 count):

```text
x86-64 SysV caller at the call            callee after `push rbp; mov rbp, rsp`
  [rbp + 8], [rbp]   caller record          [rbp + 16 + 8j]  Tier-2 slot j (caller's [rsp + 8j])
  GC slots, raw area, spills                [rbp + 8]        return address into caller
  [rsp + 8j]         Tier-2 out slot j      [rbp]            saved rbp
  [rsp]              Tier-2 out slot 0      below: callee GC slots, raw area, spills
  (rsp is 16-byte aligned before `call`; the out area is the lowest part of the caller frame)

AArch64 caller at the bl                    callee after `stp x29, x30, [sp, #-16]!; mov x29, sp`
  GC slots, raw area, spills                [x29 + 16 + 8j]  Tier-2 slot j (caller's [sp + 8j])
  [sp + 8j]          Tier-2 out slot j      [x29 + 8]        saved x30
  [sp]               Tier-2 out slot 0      [x29]            saved x29
```

Rules:

- **Reservation.** The caller's frame builder adds `xa-be-*-tier2-out-bytes` (16-byte rounded maximum over its Tier-2
  call sites) at the bottom of the frame, as unscanned raw area. `trim-frame`, `compact-raw-frame` and
  `elide-pure-leaf-frame` never shrink it; `rcs-can-strip-frame-p` returns nil for a function with Tier-2 call sites.
  The area is disjoint from GC slots, `extra-args`, scanned TC storage and (on any future Win64 variant) home space.
- **Framed callees only.** A function with incoming Tier-2 slots is always framed (`xa-be-*-tier2-in-p`), so its loads
  are always `[rbp + 16 + 8j]` / `[x29 + 16 + 8j]`.
- **Entry order** (both targets, all entry paths): label and aliases; stack guard; sandbox fuel tick; frame push and
  `sub sp`; counted GC slot setup; then `xa-be-*-emit-entry-params` copies each Tier-2 slot into its RA location,
  **before** `rt_acr_poll` and before any call in the body. The stack guard and fuel tick precede the copy, but they
  read and write nothing in the caller's area and their slow paths are noreturn traps, so no path observes the area
  before the copy. Dual-entry wrappers call their worker with the same layout.
- **Call order.** The caller first evaluates every argument into its RA location; then stores Tier-2 values to
  `[sp + 8j]` using only the reserved scratch (`r11` / `x16`) for memory-to-memory moves, reading sources that are never
  out slots; then performs the Tier-1 and ABI-register parallel copy with `xa-air-ra-resolve-parcopy`. Tier-2 stores
  never clobber a Tier-1 source, so the two copies need no joint cycle breaking. No push or `sp` change happens between
  the first Tier-2 store and the call.
- **Tail calls.** A function with Tier-2 positions is never the target of a non-self guaranteed tail call: such a call
  demotes the callee's Tier-2 positions to boxed (closed world, all sites are known). Self tail calls are loop jumps and
  qualify. Tier-2 writes into the caller's incoming area are deferred to a later wave.
- **Dump evidence** (`tier2-v1`, produced by B's `xa-be-*-tier2-dump-ev`, mandatory in every `-v2` entry):

  ```text
  (tier2-v1 (sig (params REP ...) (rets REP ...) CONV)     ; this function's dumped signature and convention
            (layout (POS REP CLASS LOC) ...) M-IN OUT-BYTES  ; xa-air-int-arg-layout output for the signature
            (entry-copy START END (J AIR-VID MACH-IDX LOC) ...)  ; per incoming slot: the load and its destination
            (calls (BL-INDEX CALLEE M-CALL (J AIR-VID MACH-IDX) ...) ...))  ; per Tier-2 site: slot -> arg, store
  ```

  Values, uses and calls are bound through the `csp-v1` `imap` / `def` / `use` / `calls` records of the same entry
  (Section 5.5, A-CSP-0 and A-CSP-1). The x86-64 `-v2` entry carries the same `imap` / `def` / `use` / `calls`
  binding records (no `site` records), produced by B in `xa-be-x64-tier2-dump-ev`, and `xa_irv_mir_step.aln` checks
  them against its own x86-64 lowering-pattern table (same rules as Section 5.5: per-path hot and cold ranges,
  `(MACH-IDX, RES-POS)` anchors, result and operand fields per opcode class, connected patterns, call paths, and the
  Tier-2 `copy-def` load from `[rbp + 16 + 8J]`).

- **Verifier** (`xa_irv_mir_step.aln` for x86-64, `xa_irv_a64_tier2.aln` for AArch64, both B-owned and both using the
  value-token dataflow and the bindings of Section 5.5). The **required** Tier-2 accesses are derived from the bound
  AIR function, independently of the records:
  - *Layouts*: the verifier recomputes the function's layout from its dumped AIR-L header and every call's layout
    from the call instruction (its `(abi ...)` clause checked against the callee's dumped header), with its own copy
    of the rule, and requires `layout`, `M-IN`, each `M-CALL` and `OUT-BYTES` (equal to the frame's reserved bottom
    area) to match.
  - *Call inventory, both directions*: every AIR call whose recomputed layout has `m-tier2 > 0` has exactly one
    `calls` record at its bound `bl`, and every `calls` record is such a call.
  - *One reaching store per required argument*: for each such call and each slot `J < M-CALL`, exactly one store to
    `[sp + 8J]` reaches the `bl` on every path, it lies between the last argument evaluation and the `bl` with `sp`
    equal to its post-prologue value, it is the `MACH-IDX` recorded for `J`, and the token it stores is the `def`
    token of the AIR operand that the layout assigns to slot `J` (so a permuted, stale or missing argument is
    caught).
  - *One copy per live incoming parameter*: for each Tier-2 parameter that has at least one AIR-L use, exactly one
    load from `[fp + 16 + 8J]` exists, inside `entry-copy`, which lies after the prologue and before the first
    `bl`/`blr` or `rt_acr_poll`. That load **is** the parameter's `def`: a checked copy-only definition (Section 5.5,
    lowering-pattern table, `copy-def` for a `(tier2 J)` parameter) that reads `entry-slot(J)` with `J` the recomputed
    layout slot and writes `val(p)`, so it is admitted although a load is otherwise a token copy, and every bound use
    of the parameter must read `val(p)`. A dead parameter needs no copy and binds to `dead`.
  - No other instruction reads `[fp + 16, fp + 16 + 8*M-IN)` or writes `[sp, sp + 8*M-CALL)`.

  Deleting `tier2-v1`, one `calls` record or one `entry-copy` row is rejected, and so is deleting the record
  **together with** every store or load it describes (the derived inventory still requires them), as is a record
  that disagrees with the recomputed layout.

### 6.3 Box-at-sink for audited cold sinks (B3)

- **Rule.** A use counts as unboxed only when it is in a `cold` block that ends in `trap`, `unreachable` or a call to a
  noreturn error routine, **and** the use is an argument of a routine in the audited sink table
  `xa-air-dual-b3-sinks` (`src/xa_air_lower_dual.aln`).
- **Audited sinks.** A routine enters the table only when a selftest (`src/xa_air_selftest.aln`) shows, from its AIR
  body, that it never stores the argument into the heap, never returns it, and only formats it into a fresh string
  (for example the `rt_err_*` kinds whose message formats a numeric operand, enumerated at track start). The generic
  numeric slow paths (`rt_add2` family), `rt_b_error` with a user value, `eq`, `cons`, stores, user calls and `values`
  are not sinks.
- **Placement at the sink use.** H2L emits `h.f64.box` **immediately before the sink instruction** (the audited
  `call.rt` or the trap that consumes the value), with no instruction between the box and its use, never at block
  entry. Lifting the allocation to the top of the block would move an allocation, and a possible OOM error, ahead of
  the block's other instructions (argument computations, other allocations, earlier error calls); placing it at the
  use moves nothing. The box exists only on the failing path and is rooted like any `val` from its creation; every
  other value live across the box allocation is rooted by the ordinary R1 rules. A selftest checks that each B3 box
  is the instruction directly preceding its single use.

### 6.4 Raw-f64 struct accessors across modules (B4)

- **Freshness.** A read of a raw slot of a raw-f64 struct (kind 120) allocates a new box, so it is fresh; every
  generated accessor `<s>-<field>` of an `f64` field qualifies for a dual entry with raw worker
  `__air_lam_<s>-<field>_f64`.
- **Separate compilation.** B4 enables dual entries for `.xao` units only through the bound XIF1 `abi-entry` record of
  Section 7.4. A worker is published only after it is finalized (emitted, present in the object's symbol table, verified
  by `xa-air-verify-mod`), under its hidden global alias, together with the emitter-produced `abi-desc` that B
  writes from the actual layout, ordered reps and guard set of the emitted code; cross-object references resolve as
  in Section 7.4 and never through an object-local symbol.
- **Gate.** Allocation per accessor call drops from 16 B to 0 B (TC `gc-bytes-alloc`,
  `tests/multi_target/w13b_accessor_xmod_test.aln`), in whole-program and `--xao-cache` builds, and a stale provider
  falls back to the boxed wrapper with the same values.

### 6.5 IPA return-SROA with f64 fields (B5)

`xa-air-ipa-ret-sroa` accepts raw-f64 structs (kind 120) and boxed structs whose fields are proven `f64` (fresh per
lane) or GPR class, within the B1 register table: total fields `<= 8`, GPR fields `<= 4` on x86-64 (`<= 8` on AArch64),
FP fields `<= 8` (`<= 6` on Win64). The clone's returns become the raw-mv rep vector of 6.1. Limits stay `<= 600`
instructions and `<= 24` clones per module.

### 6.6 GC and parity proof

- Raw lanes live only in non-GC registers or raw slots; raw-mv never touches `mv-roots`, `mv-count` or `mv-marker`.
- Tier-2 slots lie in the unscanned raw area of the caller and hold no pointers, so no GC scans or moves them; the
  callee copies them before its first poll or call.
- Public entries are unchanged, so `--call`, `--lib`, JIT, closures, `funcall` and `apply` raise exactly today's errors.

### 6.7 Tests and gates

- Fixtures: 2..8 lanes mixing `i64`/`f64`/`val` (including `(values i64 f64)`); a `val` lane surviving a forced GC
  after the call; 9, 15, 16, 17, 32 and 33 `f64` parameters per target with mixed GPR/FP overflow; both entry shapes
  (direct worker and dual-entry wrapper); a stack-guard failure in a Tier-2 callee; a forced GC in a Tier-2 callee; a
  Tier-2 callee tail-called from another function (must demote); recursion through a closure (must demote); a `no-tc`
  function returning two GPR values (no TC write); box-at-sink with an audited sink and with a non-sink that stores the
  parameter (stays boxed); a B3 sink block whose sink call is preceded by another allocation and another error call
  (the box is created after both); the ninth, sixteenth and seventeenth raw lane each checked at the MIR constraint,
  the entry copy and the call staging (all three agree with the layout helper); a `call.rt`, a `call.clo` and a
  boxed public entry with 12 `f64` arguments (byte-identical to the wave base); a standalone `raw-mv` callee with
  ordinary (boxed) parameters returning `(i64 f64)`, whose call carries `(abi (raw-mv) ...)` and whose caller's
  result constraints come from the raw-mv result layout (no marker check).
- Negative verifier faults: a call to a `raw-mv` callee with the `(abi ...)` clause removed or with `CONVS` naming
  `raw-f64-v2` only (rejected by `xa-air-verify-mod`); a Tier-2 parameter whose bound `def` loads slot `J + 1`; a raw
  `i64` stored to `gs:[232]`; a Tier-2 load outside `entry-copy`; a Tier-2 store after the call; a Tier-2 store with
  `sp` moved; a Tier-2 store of the wrong argument token; a raw-mv call whose destination reps are permuted; deletion of
  `tier2-v1`, of one `calls` record and of one `entry-copy` row; deletion of one `calls` record **together with** its
  Tier-2 stores, and of one `entry-copy` row **together with** its load (both rejected by the derived inventory); a
  second store to the same out slot on one path; a `layout` record that disagrees with the recomputed layout; a
  call-result def constraint that disagrees with the result layout; each fault on both x86-64 and AArch64. Positive
  legacy fixtures: an AArch64 runtime routine with 10 `f64` and 2 SIMD parameters (typed `extra-args` overflow) is
  byte-identical to the wave base.
- Gates: 0 B/call allocation for every raw-mv and Tier-1/Tier-2 fixture; `-O1 == -O2 == GC64K` on x86-64 and AArch64;
  on Win64 the only output change is raw-mv functions within the Win64 row (parameter conventions byte-identical;
  `tests/multi_target/win64_coff_test.aln`, `win64_simd_spill_r16_test.aln`, a Win64 MIR dump);
  `bench/f64_inline_bench.aln` and the `p12` wasm test unchanged or faster.

---

## 7. Track W13-C: First-Class AIR-H Type and Refinement Facts

Zero new opcodes. Two new fact forms. No newtype fact. **A fact is a claim; only the proof checker of 7.5 may turn a
claim into a dropped guard.**

### 7.1 Integration with Wave-T21

- **Newtypes**: T21 Pillar A (not implemented) erases every newtype before AIR. W13-C adds no newtype fact and one
  defensive assertion (C-N1: no `nt:` string in any `attr`, fact or `h.const` type).
- **Borrows**: T21 Pillar B (implemented at `0e759e2`) needs nothing from W13-C; `(attr bmask B)` stays the only borrow
  annotation and is dropped on H to L as today.
- **Fixed lengths `(vec T N)`**: T21 Pillar C (**implemented** at `9f39139`, Section 1.4) keeps relations on guard
  success edges inside H2L (H2L-local ` lin:` state) and publishes no entry or AIR facts. Publishing `len-lin` on
  parameters is an **explicit amendment** of the T21 4.7 proof boundary and is therefore a **follow-on of T21 Pillar
  C**, which W13-C now builds on directly:
  - **Reuse contract: the pure normalizer, not the BCE state.** Pillar C's H2L code has two layers, and W13-C
    reuses them for different jobs:
    - *Pure linear-expression normalizer* (used for every W13-C equality, witness and peer check):
      `xa-air-lin-eval-stk` (`src/xa_air_lower_h2l_flow.aln:2322`) resolves an AIR-H operand through `h.add`,
      `h.sub`, `h.mul` by a literal and `rt_b_add` / `rt_b_sub` / `rt_b_mul` into the exact normal form
      `(c0 . ((root . c) ...))`, returning `nil` past its limits; `xa-air-lin-add-term` (`:2295`) merges a term,
      cancels zeros and enforces the bounds; `xa-air-lin-sub` (`:2373`) forms an exact difference; and
      `xa-air-lin-ok-p` (`:2291`) is the constant and coefficient bound. These functions read their inputs and
      return a value; they update no state. W13-C changes these four, and `xa-air-lin-record-ge` for the consumer
      below, from `def-` to `def` (zero lines; W13-C owns the file) and adds one wrapper, `xa-air-wproof-lin-canon` (`src/xa_air_lower_tvec.aln`), that renames
      roots through the site's peer map (callee parameter index to caller operand, or to parameter index for a
      twin's entry list), then sorts the terms by root, because `xa-air-lin-add-term` keeps insertion order and the
      same relation can otherwise arrive in two term orders. The certifier builds the `lenof` map that
      `xa-air-lin-eval-stk` reads from the final AIR-H length reads with H2L's own classification
      (`xa-air-h2l-vs-desc` and `xa-air-h2l-vs-tag-kt`, the rule of the H2L scan) and an identity `subst`. Two facts
      are equal exactly when their canonical forms are equal (same `c0`, same sorted `(root . c)` list), which is the
      comparison the W3 check and the `wproof` revalidation of Section 7.5 use.
    - *Local BCE state* (used only by the H2L consumer, never as evidence): `xa-air-lin-cmp-fact` (`:2428`) and
      `xa-air-lin-record-ge` (`:2406`) **update** the H2L-local ` lin:` / `B|` bound state from a guard's success
      edge and keep only the single-positive-term consequences they can use for bounds-check elimination; they
      return no normalized equality and no peer map, so W13-C never calls them to decide a fact. After
      certification the `len-lin` consumer arm seeds that state from a certified fact exactly as a true
      `h.num.eq` guard does (`xa-air-lin-record-ge` of both differences), so Pillar C's existing BCE then consumes it.
    Every `len-lin` witness must be an exact non-wrapping relation in that arithmetic; no second solver is written.
  - **Arithmetic bounds versus the fact schema.** Pillar C's normalizer is narrower than the `len-lin` wire schema
    of Section 7.2 (`|K| < 2^40`, `Ci <= 2^16`, at most 4 terms). The landed evaluator `xa-air-lin-eval-stk`
    (`src/xa_air_lower_h2l_flow.aln:2322`) computes in exact promoting arithmetic and applies `xa-air-lin-ok-p`
    (`|n| <= 268,435,454`, a non-`f64` number) to exactly these quantities, and to no others:
    - at a constant leaf with literal `k` and current scale `sc`: the literal `k` itself and the **updated
      constant accumulator** `c0 + sc*k` (the product `sc*k` is not checked on its own);
    - at a resolved length root: the **updated coefficient** `c + sc` of an existing term, inside
      `xa-air-lin-add-term` (`:2295`), which also caps the list at 16 terms (a new root enters with coefficient
      `sc`, which was already checked when its stack item was pushed; the initial scale is 1);
    - at an `h.sub` / `rt_b_sub`: the negated scale `-sc` pushed for the subtrahend (the minuend inherits `sc`;
      `h.add` pushes `sc` for both operands, unchecked because it is inherited);
    - at an `h.mul` / `rt_b_mul` by a literal `m`: the literal `m` and the new scale `sc*m`;
    - and `xa-air-lin-sub` (`:2373`) checks the difference constant `c0a - c0b - cshift` and each negated subtrahend
      coefficient `-c` (`xa-air-lin-sub-ts`, `:2366`), merging through the same `c + sc` check.

    A normal form has at most 16 terms, and an evaluation stops (`nil`) past depth 8 or 32 steps. W13-C adds **no**
    stricter subset and checks no further intermediate: its arithmetic acceptance is exactly the live evaluator's,
    plus the schema bounds on the final canonical `K` and `Ci` below. A selftest pins this: `x + (2^28 - 2)` and a
    witness `(-200000000) + 3 * 100000000 + x` (the negative literal evaluated first, so the accumulator stays in
    range although `sc*k = 3 * 10^8` alone exceeds the bound) are both accepted by the normalizer,
    while a literal `2^28` or an accumulator `c0 + sc*k` of `2^28 - 1` is not. W13-C certifies only the
    **intersection**: a fact whose `K` or any `Ci` fails
    `xa-air-lin-ok-p`, or whose witness expression the normalizer cannot evaluate, is never certified, so it stays
    inert (dyn-checkable under `--check-facts`, never folding a guard). The attachment producer applies the same
    test and drops such a proposal; a canonical witness form with more than 4 peer terms cannot be written as a
    `len-lin` fact and certifies nothing. The certifier and the W3 check therefore compare facts **after** that
    normalization, by equal `K`, equal coefficients and the exact peer map (Section 7.5), so W13-C decides no
    relation that Pillar C cannot already decide inside one function; it only carries certified relations across
    closed-world calls. `(shape S)` is independent of T21.
- **Which T21 rules the follow-on keeps, extends or supersedes.** T21 decision C5 and rule S-C1
  ([T21 4.7](wave-t21-design.md#47-guard-derived-bounds-check-elimination)) are not "still true" under W13-C; the
  follow-on changes them explicitly, and only for certified `len-lin` facts:
  - **Superseded (parameter relations)**: "nothing is published as an entry fact [or] an AIR parameter fact". W13-C
    publishes `len-lin` on closed-world `def-` entry parameters and `body_0` loop parameters, as **AIR-H** facts only,
    each inert until certified.
  - **Superseded (cross-call publication)**: "nothing is published ... across a call boundary" and "the
    inter-procedural `lins` relation is deferred". The SCC certifier of 7.5 is exactly that inter-procedural step:
    a relation crosses a call only when every entering site carries a W1/W2 witness.
  - **Extended (backedge witnesses)**: "kept only if every back edge passes the same dominating SSA value". For a
    certified `body_0` parameter fact, a back edge may also pass a **different** value that has its own stable W1, W2
    or W3 witness for the same fact (Section 7.5 seed rule); for every uncertified relation the T21 rule stands.
  - **Kept unchanged**: relations are learned only from executed guards or constructors, never from declarations
    (W1/W2/W3 have no declaration case); only exact non-wrapping generic arithmetic (`h.add`, `rt_b_add`, ...),
    never `h.fx.*`; literal coefficients only; newtype erasure before AIR; and all relational state is consumed in H2L,
    so AIR-L never sees a relation. T21's file rule (no edit to `src/xa_air_opt_{airh,airl_a,airl_b,loop,ipa}.aln`)
    governs T21's own Pillar C; W13-C's 3-line defensive peer-drop in `src/xa_air_opt_airl_b.aln` is outside it.
- **Stripping**: `len-lin` and every peer fact are consumed in H2L and **removed before AIR-L** (C-F2), so AIR-L never
  sees a relation, and `src/xa_air_opt_airl_b.aln` needs only the defensive peer-drop for the existing `len-of` form.
- **`(dyn Trait)`**: packs stay `(kind vec)`; closed-world `dyn` reasoning stays in the proof tools.

### 7.2 Fact schema

```text
fact ::= ... existing forms ...
       | (len-lin K)                       ; claim: len(x) = K, K >= 0       (len-is K still parsed)
       | (len-lin K (C1 P1) ... (Cn Pn))   ; claim: len(x) = K + sum Ci*len(Pi)  (1 <= n <= 4, Ci >= 1)
       | (shape NAME)                      ; claim: x is a struct NAME: tag 5, exact header word, slot 0 = struct symbol
```

- Placement: function entry parameters, and the `body_0` loop block parameters of a self-tail-recursive function (as
  `src/xa_air_lower_mod.aln` already does for `len-is` / `len-class`). Peers `Pi` are parameters of the same function
  (or the corresponding `body_0` parameters).
- Budgets: at most 4 terms, `|K| < 2^40`, `Ci <= 2^16`; a fact over budget is dropped at attachment. This is the
  parse and validation schema; certification additionally requires the Pillar C arithmetic bound
  `xa-air-lin-ok-p` on `K` and every `Ci` (Section 7.1), and a valid fact outside it stays inert.
- `len-is K` and `len-class ID` stay valid input and are desugared on import.
- Dyn-checkable: `shape` yes (header load plus compare), `len-lin` yes (exact arithmetic in `--check-facts`).

### 7.3 Producers and consumers

- **Producer** (`xa-air-l-attach-param-facts`, moved to `src/xa_air_lower_tvec.aln`): for a closed-world `def-`,
  propose a fact on a parameter when every call site **witnesses** it in the sense of 7.5. The producer may be wrong; the
  checker decides.
- **Consumer**: `xa-air-h2l-bce-param-fact-list` gains a `len-lin` arm and a `shape` arm that seeds the H2L kind map.
  **A consumer may fold a guard only for facts the certificate table certifies for this function** (Section 7.5; the
  funnel gate marks them with an internal `(cert K)` wrapper that is never parsed from input, never serialized to XIF1
  and stripped with the fact). Uncertified facts are inert.

### 7.4 Unchecked entries for exported functions (C3)

- **Problem.** An exported function with struct, ADT or kind parameter guards runs them at entry even when a direct
  caller proved them.
- **Design.** Generalize the dual-entry worker: the worker drops a guard only when the checker certifies it at **every**
  direct `call.u` / `tailcall.u` site. The guard-dropping worker is `__air_u_<name>` (the reps of `<name>`) when no
  `f64` worker exists; otherwise it is `__air_lamu_<name>_f64`, with exactly the raw reps of the raw-only worker
  `__air_lam_<name>_f64`, which keeps every guard and is its demotion partner (7.5). Guards are dropped through the
  shared helper `xa-air-l-worker-drop-guards` (`src/xa_air_lower_tvec.aln`, C), called by B from
  `src/xa_air_lower_dual.aln`.
- **Closed entry set.** A worker's own symbol (`__air_u_<name>`, `__air_lam_<name>_f64`, `__air_lamu_<name>_f64`) is
  local to its object. A
  worker published for cross-object use additionally gets exactly one **hidden global alias** at the same address
  (below). Neither name is ever exported, in `xa_exports_table` as an entry, a `--lib` or C export, address-taken
  (`l.sym.addr`, `l.addr`, any data or `cdata` relocation), a closure target, or reachable from `funcall`, `apply`,
  `dyn` thunks, `--lib`, the JIT host or `export-c`. Every such path uses the checked wrapper. The verifier rejects any
  other reference to a worker symbol (C-U2), and the linker accepts the alias only as the target of a verified
  direct-call relocation (link check below). This is the only global symbol W13 adds, and it is not visible outside
  the XAO link.
- **XIF1 record** (C owns reader and writer in `src/xa_comp_mod_iface.aln`; the link check in
  `tools/xao_linker/xa_xao_abi_entry.aln`):

```text
(abi-entry "<name>" "<worker-sym>"
  (abi 1) (target "<triple>") (opts "<semantic-options-fingerprint>")
  (obj "<sha256 of the provider object payload>")
  (worker-kind raw-f64 | unchecked | raw-f64+unchecked)
  (params REP ...) (rets REP ...) (dropped-guards (I FACT) ...))
REP ::= val | i64 | f64
```

- **Binding.** One record per finalized worker; a raw-only worker and a guard-dropping worker of the same function are
  distinct records with distinct symbols, so their guard sets never conflate. Records are published only after the
  worker is emitted and its symbol exists in the provider object, and are covered by the existing interface HMAC.
- **Consumption.** An importer uses the worker only if `abi` is supported, `target` and `opts` equal its own, and the
  checker certifies every `dropped-guards` entry at the call site; otherwise it calls the checked `<name>`.
- **Cross-object resolution.** A same-object reference to a worker is an ordinary unit-local relocation against the
  object-local symbol. A cross-object reference cannot resolve to an object-local symbol (`xal-intern-rels-loop`,
  `tools/xao_linker/xa_xao_objects.aln:1103`), so a published worker also defines the hidden global alias
  `__air_w_<h16>_<name>` (a global text definition of the provider), where `<h16>` is the first 16 hex digits of the
  SHA-256 of the canonical record bytes **without** the `obj` field (provider module identity, `name`, `abi`,
  `target`, `opts`, `worker-kind`, `params`, `rets`, `dropped-guards`). The alias is the record's `worker-sym`.
  Two W13-0 hooks make the use and the definition checkable:
  - **On the final consumed relocation stream.** The check runs where the linker consumes relocations, not where one
    producer packs them: the packed `text-rel32` and `cdata-rel64` tables of **every** linked object, whether the
    object was built in memory by the packer (`xal-intern-rels-loop`, `tools/xao_linker/xa_xao_objects.aln:1103`) or
    decoded from a packed XAO7 / XAO8 file (`tools/xao_linker/xa_xao_objects.aln:1484`, which never passes through
    `xal-intern-rels-loop`), reach the patch loops `xal-patch-text-loop`, `xal-patch-text-a64-loop` and
    `xal-patch-cdata-loop` (`tools/xao_linker/xa_xao_elf.aln:1860`, `:1885`, `:1950`) as `rbin`. W13-0 adds one
    pass `xal-verify-abi-rels` beside the existing `xal-verify-uniq-links` (`tools/xao_linker/xa_xao_elf.aln`), which
    delegates to the shard's per-object pass `xa-xao-abi-entry-obj-rels` over the same `rbin` and symbol names; it sends every
    relocation against a `__air_w_` name, with its kind, object, offset and symbol, to `xa-xao-abi-entry-rel-ok-p`,
    and the link stops before any patch loop runs if it fails. `xal-intern-rels-loop` is unchanged. A relocation
    from a packed input therefore meets exactly the same check as one from a fresh object.
  - **Direct-call shape at a verified instruction boundary.** `xa-xao-abi-entry-rel-ok-p` accepts only a
    `text-rel32` relocation that lies in a **decoded instruction**:
    - *AArch64*: the packed relocation kind (bits 29 to 31 of the packed offset word, Section 1.3) must be `CALL26`
      (0) or `JUMP26` (1), because `xal-patch-text-a64-loop` (`tools/xao_linker/xa_xao_elf.aln:1885`) writes the
      opcode from that kind; the 4-aligned word at the relocation (every AArch64 instruction is one aligned word)
      must decode as `bl` for `CALL26` and as `b` for `JUMP26`. An `ADR21` or `ABS64` kind, or a kind that disagrees
      with the word, is rejected, so the instruction the patch loop writes is exactly the one the check accepted.
    - *x86-64, one linear decode of `.text` from offset 0.* Decoding never starts from an object-supplied offset of
      any kind: a packed object keeps only global text definitions and its `BTBL` rows name closures (Section 1.3),
      so the nearest symbol can lie in another function or inside an instruction, and any object-supplied list of
      code and data regions would let the object choose where decoding resumes after a declared data hole. The
      shard therefore decodes the whole section itself and checks only what the bytes determine (the exact
      guarantee below). Separately, and not as something the linker proves, the **pure-code `.text` invariant** is
      an **emitter property**: the x86-64 emitter places no data in `.text`. It holds on `origin/main`: dense-switch jump
      tables are 8-byte label words emitted into the data stream (`xa-be-x64-emit-jtbl-data`,
      `src/xa_be_x64_term.aln:585`, opcode `47` through `xa-cmod-emit-data`), as are static `f64` boxes, raw strings and
      packed literal words (`xa-be-x64-emit-static-f64-box`, `-emit-raw-str-data`, `-emit-byte-list-data` and
      `xa-be-x64-load-const-reg`, `src/xa_be_x64.aln:1570` to `:1801`) and the standalone anchor slots
      (`xa-obj-x64-sa-anchor-data`, `src/xa_comp_mod_obj.aln:476`); the only raw words that instruction selection puts
      into the text stream are the opcode-`46` quads of `src/xa_be_x64_isel_b.aln:1572` to `:1714`, each a complete
      VEX instruction followed by the 3-byte `nop` `0F 1F 00` (`xa-be-x64-vpcmpgtb-q64` and its siblings, `:146`);
      and text alignment uses `align16`, which pads with `nop`s (`xa-push-nops-raw`, opcode `51`). The ELF and XAO
      writers (`src/xa_obj_elf.aln`, `src/xa_comp_mod_xao.aln`) keep `.text`, `.data` and `.bss` as separate
      payloads. Before any relocation of an x86-64 object that carries an `__air_w_` relocation is examined, and for
      the provider object that defines the referenced alias, the shard:
      1. decodes the **whole** `.text` linearly with its own length decoder, from offset 0 to exactly `|text|`: no
         unknown, invalid (for example `FF /7`) or truncated encoding, no instruction crossing the section end, no
         byte outside a decoded instruction (the decoder has no skip mechanism, so no object can declare a region
         that is exempt from decoding; `nop`, multi-byte `nop`, `int3` and `ud2` decode as ordinary instructions,
         and so does any byte string that happens to be a valid instruction sequence);
      2. requires every text definition of the object (global, and for a fresh object also local), the alias
         `__air_w_<h16>_<name>` in the provider included, to start on a decoded instruction boundary;
      3. requires every `text-rel32` field of the object to lie wholly inside one decoded instruction, as its
         trailing displacement or immediate (so no relocation field straddles or splits an instruction);
      4. maps a relocation at `off` against an `__air_w_` name to the decoded instruction containing `off`, which
         must begin exactly at `off - 1`, be the 5-byte `E8` / `E9` `rel32` form and have its displacement at exactly
         `[off, off + 4)`.
      An object that fails any step is rejected for `__air_w_` use (the importer then takes the stale-record path
      below and calls the checked `<name>`), whatever its container (fresh, packed `XAO7` or packed `XAO8`). An
      `E8` / `E9` byte inside another instruction (an immediate or displacement byte of `mov r64, imm64`, say) is
      never a boundary of the linear decode and is rejected, and a forged global symbol placed at such a byte fails
      step 2. No object field can declare a region the decoder skips.

      **Exact guarantee.** Steps 1 to 4 prove exactly this: `[0, |text|)` is **one uninterrupted linear decode**
      (a single chain of valid, non-overlapping instructions, each starting where the previous one ends, the first
      at offset 0 and the last ending at `|text|`); every text definition starts on a boundary of that chain;
      every `text-rel32` field lies wholly inside the trailing displacement or immediate of one instruction of the
      chain; and every `__air_w_` field is the `rel32` of a chain instruction that is an `E8` / `E9` beginning at
      `off - 1`. Since every definition is a chain boundary and the chain is the unique linear parse from each of
      them, the bytes the linker patches are the displacement of a direct `call` / `jmp` of the decode that starts
      at every definition. The check does **not** prove that
      `.text` holds no inline data: a byte string that itself decodes as instructions at the chain position (eight
      `0x90` `nop` bytes, say) is indistinguishable from padding and is accepted, and that is sound, because the
      guarantee above concerns only how the patched bytes execute. **Checked boundaries versus control-flow targets.** The boundaries steps
      2 to 4 check are exactly the text **definitions** (symbols) and the **relocation fields**; they do not
      enumerate control-flow targets. An intra-section branch or `call rel32` displacement that the emitter resolved
      before packing, a jump-table or closure-table word in data, and a return address are not checked to land on
      a chain boundary, and the guarantee makes no claim about execution entering `.text` anywhere but at a
      definition; that every such target is an instruction start is again an emitter property (labels are
      instruction boundaries of the MIR stream), not a linker guarantee. A data word is rejected exactly when it breaks
      the chain: it contains an invalid or truncated encoding (step 1), or the instructions it decodes into
      overrun a later definition or relocation field (steps 2 to 4). The pure-code `.text` invariant above remains
      an emitter property, established from the closed text-stream opcode set and covered by the encoder selftest
      below; it is not a claim the linker check proves. The
      shard's length decoder is cross-checked in W13-0 by a selftest that encodes every x86-64 MIR opcode the
      encoder `src/xa_ir_asm_enc.aln` accepts (`0..211`, and from W13-D `215..226`), every opcode-`46` quad shape
      and every `align16` padding length, and requires the decoded lengths to tile the encoded bytes exactly.
      **Emitter rule, distinct from the linker check: a future emitter change that places any intentional inline
      data in `.text`**, whether or not those bytes happen to decode as valid x86-64 instructions, must first add a
      verified layout metadata form (for example a jump-table form) whose every byte range is bounded by the decoded
      indirect jump that reads it; landing inline `.text` data without that metadata violates the pure-code
      invariant even when the linker accepts the bytes. The linker check is unchanged by this rule: it proves only
      the exact linear-decode guarantee above, rejecting non-decoding data at step 1 (or steps 2 to 4) and
      accepting data that happens to decode.
    - A `cdata-rel64`, RIP-relative `lea` / load, or indirect form is rejected on both targets.
    - Byte identity: the check reads objects and writes nothing, and the object format is unchanged (no new XAO
      line, slot or magic), so every object is byte-identical to the wave base.
  - `xa-xao-abi-entry-verify-links` (`tools/xao_linker/xa_xao_abi_entry.aln`) records the defining object of every
    `__air_w_` definition and rejects a second definition (no COMDAT merge applies to the prefix). Resolution is therefore **pinned**: at link the shard requires the recorded owner of
    the name to be the provider object whose payload hash is the record's `obj`, so a name-equal definition in any
    other object can never satisfy the reference.
- **Emitter-produced ABI descriptor.** B's `xa-air-dual-abi-desc`, called through the W13-0 hook
  `xa-xao-abi-desc-emit` (`src/xa_comp_mod_xao.aln`), writes into the provider object one
  `(abi-desc "<worker-sym>" (params (POS REP CLASS LOC) ...) (rets (POS REP CLASS LOC) ...) (dropped-guards (I FACT) ...))`
  derived from the **emitted** function: its actual ordered parameter and result reps (`val`, `i64` or `f64` per
  position, so `(gpr I)` holding a `val` and `(gpr I)` holding a raw `i64` are distinct), the argument and result
  halves of its `xa-air-int-arg-layout` result, and the guard set that `xa-air-l-worker-drop-guards` removed. The
  descriptor is part of the hashed object payload.
- **Link check** (`tools/xao_linker/xa_xao_abi_entry.aln`, C). For a `__air_w_` relocation the shard requires: the
  importer recorded the hash of exactly one `abi-entry` record beside the reference; that record's `obj` equals the
  payload hash of the linked provider object, and that object is the recorded owner of `worker-sym`; the relocation
  passed `xa-xao-abi-entry-rel-ok-p` (direct call or jump in text); the provider carries an `abi-desc` for
  `worker-sym`; the descriptor's ordered reps, layout classes and locations, result layout and dropped guards equal
  the record's `params`, `rets` and `dropped-guards` position for position (checked against the layout recomputed
  from `params` and `rets` with the linker's own copy of the rule); and `<h16>` equals the hash recomputed from the
  record. Any `__air_w_` reference without a matching record, from an object without an importer record (a C object,
  say), from data or through an address, to a provider without the descriptor, or resolved to any object other than
  the recorded provider is rejected.
- **Publication and rebuild ownership.** Publication: B emits the worker, its hidden global alias and `abi-desc`; C writes
  the `abi-entry` record in `src/xa_comp_mod_iface.aln` only after the object exists, so the record's `obj` is final.
  Stale importer: on any mismatch the link stops with `stale abi-entry for <name>; rebuild <importer>`, and C's
  `xa-xao-abi-entry-stale-rebuild` (through the W13-0 hook in `src/xa_comp_mod_xao.aln`) rebuilds the importer once
  under `--xao-cache` **with the record disabled**, so the rebuilt importer calls the checked `<name>`; a second
  mismatch is a hard error. No mismatch is ever linked, and the fallback never depends on the stale record.

### 7.5 Proof discipline and verifier rules

**Certification point: before every production H2L consumer.** Calling the checker from `xa-air-verify-mod` is not
enough, because six production paths run AIR-H optimization and H2L per function without a module verifier between
them (Section 1.6, including the fused M4b loops at `src/xa_comp_mod_m4b.aln:584` and `:631`). The design therefore
puts the enforcement in the one funnel they all share and makes certification a precondition of any fold:

0. **Module-wide, before partitioning.** A certificate is only meaningful over the whole module: a fact on `f`
   needs every site that enters `f`'s SCC, and those sites may sit in any chunk. The certifier therefore runs only on
   a complete module function list, at the W13-0 hooks of item 9 (Section 4.1), **before** any chunk split, slice
   split or LPT partition, never inside a worker. A path that lowers AST definitions inside chunk workers (Section
   1.6) never certifies: it is started only for modules on which `xa-air-wproof-module-proposals-p` is false, its
   workers' funnel sees no table, and no cross-chunk (or any) worker elision or parameter fold happens there.
   `xa-air-wproof-module-proposals-p` is a sound over-approximation computed from the scanned module before
   lowering: true when the `-O2` `bcetbl` is nonempty, when any closed-world `def-` has a parameter with a struct,
   ADT or kind guard, or when any exported function has such a guard. A false negative cannot cause a wrong fold
   (no table means inert facts); it only loses the optimization, which the 7.6 coverage gate detects.
1. **Certify on final AIR-H.** `xa-air-wproof-certify-fns (fns data-kinds)` (C) is called by those hooks on the
   full module list (and in `xa-air-h2l-mod`). When no function carries a proposed `len-lin` / `shape` fact or a
   worker candidate it returns its inputs unchanged (byte identity). Otherwise it first runs `xa-air-opt-h-fn-dk` on
   every function (in parallel through the existing `pmap-vec` driver, per-function and deterministic), marks each
   result `h-final` (so the loop's own `xa-air-opt-h-fn-dk` call returns it unchanged), runs the SCC certifier below
   on these final AIR-H bodies, and returns the functions plus `data-kinds` extended with one reserved entry (a key
   that is not a legal data name) holding the **certificate table**: per function, the SHA-256 fingerprint of its
   canonical final AIR-H text, its certified facts, its certified call sites and the callers whose sites justified
   each fact.
2. **Gate in the funnel.** The first step of `xa-air-h2l-fn-with-data` (`src/xa_air_lower_h2l_flow.aln:2877`, C;
   one call there, with the body `xa-air-wproof-gate` in `src/xa_air_lower_tvec.aln`) looks the function up in that
   table. With no table (no proposals in the module), every fact is inert and no site
   is retargeted to a worker, so the checked code is produced. With an entry whose fingerprint differs from the
   fingerprint of the funnel's actual input, compilation stops with the internal error
   `wproof: <fn> changed after certification` (never a silent fallback, because a callee lowered in another worker
   may already rely on this function's sites). With a table but no entry for this function, its own facts are inert,
   and if it contains a direct call to a function with certified facts or to a worker, compilation stops with the
   same error. The drivers bind both results of `xa-air-wproof-certify-fns` (functions and extended `data-kinds`). Because every production path passes `data-kinds` to the funnel, the gate covers all
   of them by construction, including any future caller of the funnel.
3. **Folds and retargets only under the gate.** H2L consumers fold a guard only for a fact the table certifies for
   this function, and H2L alone retargets a certified `call.u` / `tailcall.u` from `<name>` to the worker, attaching
   the `wproof` clause below.
4. **Parameter folds only in a demotable twin.** A guard, bounds check or memory-access check that H2L removes on
   the strength of a certified **entry-parameter** fact (`len-lin` including the desugared `len-is` / `len-class`,
   `shape`) is removed only in a twin body, never in `<name>` itself. The funnel lowers such a function twice: the
   checked `<name>` with every such fact inert (all guards and bounds checks kept), and the folded twin
   (`__air_u_<name>`, or `__air_lamu_<name>_f64` beside an `f64` worker), with **exactly** the ordered parameter and
   result reps of its checked partner (`<name>`, or `__air_lam_<name>_f64`). Every site that reaches the twin is a retargeted `wproof` site, so if any AIR-L pass weakens a
   caller's witness, the site is demoted to `<name>` (whose body still performs the removed check) instead of
   reaching code that relies on the lost fact: the proof that justifies every removed callee check is re-established
   at every site that can reach it, or the site never reaches it. Facts on `body_0` loop parameters whose witnesses
   lie entirely inside the function (its own entry guard or constructor, and its own backedges) fold in place,
   because no call site is involved. A twin is built only when it removes at least one check; the extra checked body
   is measured by the `.text` gate of 7.6.

**Witness grammar.** For an argument value `v` at a call site and a claimed fact `F`, the AIR-H checker
(`xa-air-wproof-*`, `src/xa_air_lower_tvec.aln`, run by `xa-air-wproof-certify-fns` and, as a redundant check, by
`xa-air-verify-mod` on AIR-H) accepts only:

- **W1 constructor/layout witness**: `v` is the result of `h.struct.new` of struct `S` (for `shape S`), or of a vector
  constructor, literal or a discharged Pillar C length law whose length is the claimed expression (for `len-lin`).
- **W2 runtime-guard witness**: `v` reaches the site only along the success edge of an emitted check that tests `F`
  itself (an `h.check` or guard sequence that survives to machine code). `h.refine`, type annotations, declared
  parameter types, user-written facts, `--no-typecheck` inputs and another worker's assumed facts are **never**
  witnesses.
- **W3 certified parameter**: `v` is a parameter of the calling function whose fact `F` is itself certified, subject to
  the seed rule below. For an **entry** parameter the site must lie in a twin body and the forwarded fact must follow
  from that twin's **verified entry facts and peer map** (below), never from the twin tag alone; a `body_0` loop
  parameter whose fact is certified from witnesses inside the function (its own entry guard or constructor and its
  own backedges) is a local fact and may serve as W3 in either body.

**W3 scope: checked bodies never retain entry-parameter W3 retargets.** The funnel tags each lowered body with the
internal function attribute `(wproof-body checked)` (`<name>`, `__air_lam_<name>_f64`) or
`(wproof-body twin (entry (I FACT) ...))` (`__air_u_<name>`, `__air_lamu_<name>_f64`), reserved against parsed input
in **both** AIR parsers: the trailing-clause parser `xa-air-parse-clauses-loop` (`src/xa_air_fmt.aln:333`) and the
function-attribute parser `xa-air-parse-fn-attrs-loop` (`src/xa_air_fmt.aln:1079`), which would otherwise keep a
list-valued attribute verbatim (W13-0 item 11). The twin's **entry list** names, per entry parameter index `I`, the
exact normalized fact `FACT` (peers named by parameter index) that the twin's folds rely on: the funnel writes it
from the certificate table entry of `<name>` (for a published worker it must also equal the `dropped-guards` of its
`abi-desc`, which every importer site certifies, Section 7.4), and it is **not a free claim**:
`xa-air-wproof-l-check` and the `xa-air-verify-mod` backstop require every `wproof` site that targets a twin to carry,
in its own clause, a witness for **each** `(I FACT)` of the target's entry list on the operand it passes at position
`I` (peers mapped through the same operand positions), so the list holds on every edge into the twin. In a checked body every entry-parameter fact is inert (item 4), so its parameters carry no assumed fact:
H2L retargets a site in a checked body to a twin **only** on an independent W1 or W2 witness inside that body (or a
local `body_0` W3), and a site whose only witness is an entry-parameter W3 calls the checked callee. Only a twin body,
which is entered solely through sites that establish its entry facts, may keep outgoing entry-parameter W3
retargets. Soundness is by induction over edges into twins: every edge into a twin is either a revalidated W1/W2 (or
local `body_0` W3) site, where the fact holds locally, or an entry-parameter W3 site inside a twin whose own entry
facts hold by the induction hypothesis; demoting any site sends it to a checked body, which never forwards an entry
fact through W3. In a mutually recursive SCC `{f, g}` where `__air_u_f` passes its parameter to `__air_u_g` by W3,
demoting the external site to checked `f` therefore reaches checked `g`, never `__air_u_g`. Certification (the seed
rule) is unchanged; the restriction only removes retargets from checked bodies.

**Stability (kill rules).** A witness for `v` holds at the site only if, on every path from the witness to the site,
no instruction can invalidate it:

- `shape`: killed by any store that may write the header or slot 0 of a value that may alias `v` (unknown index,
  index 0, raw stores, `__xa_raw_*` writes), any call or `call.rt` whose effect mask includes `write` on heap memory,
  and any join or backedge where one incoming value lacks the witness.
- `len-lin`: killed by any operation that may change the length of `v` or of a peer (FBIP reuse ops, in-place push,
  `h.vec.set.reuse`, unknown `call.rt` with `write`), by any join or backedge where an incoming value or peer differs and
  lacks its own witness, and by any arithmetic witness that may wrap.
- Aliasing is conservative: two `val`s may alias unless one is a fresh allocation not yet escaped.

**Seed rule (recursion).** Certification is computed per strongly connected component of the closed-world call graph.
A fact on a parameter of an SCC member is certified only if every call site **entering the SCC from outside** has a W1
or W2 witness, and every call site **inside** the SCC has a W1, W2 or stable W3 witness. A cycle with no checked entry
certifies nothing. `body_0` backedges must pass the same value or a stable witness.

**Rules.**

- **C-F1** placement: `len-lin` and `shape` only on entry parameters and `body_0` loop parameters; peers are parameters
  of the same function or loop.
- **C-F2** stripping: no peer fact and no `len-lin` survives into AIR-L; no `(cert ...)` wrapper appears in input,
  output or XIF1.
- **C-F3** `shape` names a struct in the module's struct metadata or an imported one.
- **C-F4** certification: every guard folded by an H2L consumer and every guard dropped by a worker is justified by a
  certified fact (checked on AIR-H, before H2L erases constructors and checks).
- **C-U1** sites: every `call.u` / `tailcall.u` to a guard-dropping worker carries, on AIR-H, a certified witness for
  each dropped guard of the worker, by the grammar above.
- **C-U2** entry closure (AIR-H and AIR-L): worker symbols are referenced only by `call.u` / `tailcall.u` sites that C-U1
  certified on AIR-H and that carry a valid `wproof` clause (below); no address, closure, export or table references a
  worker.
- **C-N1** no `nt:` string survives.

**The `wproof` clause on AIR-L.** A retargeted site carries

```text
(wproof CERT-ID (ops V1 ... Vk)                       ; exact AIR-L SSA ids of the certified operands, in order
        (wit (I KIND BLK EDGE-OR-DEF FACT) ...))      ; per dropped guard I: W1 def, W2 guard + success edge, W3 param;
                                                      ; FACT is the exact fact the witness must establish on ops
```

- **Reserved against input.** `wproof` (and the W13-D `fma3` / `f16c` markers) are reserved trailing clauses. The
  compiler's AIR parser `xa-air-parse-clauses-loop` rejects them in every input it parses (any AIR text fed to the
  compiler, including re-fed `--emit-air-l` output, and `alien-air-eval`) with
  `air-parse: reserved (wproof ...) clause` (W13-0 item 11). Only the H2L funnel creates the clause in memory, from a
  certificate table entry. The printer emits it for dumps; `alien-ir-verify` reads it there only as an untrusted claim
  that it re-derives from the dumped AIR-H and AIR-L.
- **Preservation or demotion.** No AIR-L pass may change what a `wproof` names. The helper
  `xa-air-wproof-preserve-p (old new)` accepts a rewrite of a `wproof` site only when its operands are the same SSA
  values (an SSA renumbering applies the same rename map to `ops` and `wit` through `xa-air-wproof-rename`), it stays
  in the same block or in a clone whose every predecessor path still passes the recorded witness block and edge,
  and it is not moved across any instruction with a heap `write` effect, a call, an allocation, a trap or a join.
  Any other rewrite (substituting an operand, even one of the same type and the same callee; hoisting or sinking
  across a guard or a potential kill; tail duplication into a new predecessor set) must **demote** the site.
- **Representation-correct demotion.** Demotion retargets the site to the checked partner **with the same ordered
  parameter and result reps** and drops the clause; operands and results are untouched, so no adapter is needed:
  - an `unchecked` twin (`__air_u_<name>`) demotes to `<name>` (identical reps by construction, item 4);
  - a `raw-f64+unchecked` worker demotes to the raw-only, guard-keeping worker `__air_lam_<name>_f64`, which has the
    same raw reps; a `raw-f64+unchecked` worker is created **only together with** that raw-only partner;
  - a raw site is never retargeted to the boxed `<name>`: if no same-rep partner exists (an internal invariant
    violation), `xa-air-wproof-l-check` stops with `wproof: no same-rep demotion target for <fn>` instead of
    retargeting. `xa-air-verify-mod` checks every call's operand and destination reps against its target's header,
    so a rep-mismatched retarget is also rejected by the backstop.
- **Revalidation.** `xa-air-wproof-l-check`, the last step of `xa-air-opt-l-fn` (after `xa-air-opt-pwf-fn` and, from
  W14-B, after the trap merge), re-checks every surviving clause on the final AIR-L: each `ops` entry is the site's
  actual operand; for W1 the operand's definition is the recorded allocation with its header and slot-0 stores (for
  `shape`) or length store (for `len-lin`) in the same block; for **W2** the recorded guard block still ends in a
  conditional branch whose condition, re-derived from the final AIR-L instructions of that block through the fixed
  pattern table `xa-air-wproof-l-guard-pats` (exactly the AIR-L shapes H2L emits for a `shape` check: tag test, header
  load and compare against the struct symbol of `S`; and for a length relation: length loads of the operand and each
  peer and a compare against `K + sum Ci*len(Pi)`), **establishes the same fact `F` on the same SSA operand and peers
  named in `ops`** on the recorded success edge, and that edge dominates the site (dominance alone is never enough: a
  surviving branch that tests another value, another struct, another constant or the opposite polarity fails); for W3
  the operand is the recorded entry or `body_0` parameter, not rebound, and **for an entry parameter** the function
  carries `(wproof-body twin (entry ...))` and the clause's `FACT` follows from that entry list exactly: with `p` the
  forwarded caller parameter and each callee peer `Qi` of `FACT` mapped through the site's operand positions to the
  caller operand passed there, every such peer operand must itself be an unrebound entry parameter `Pi` of the
  caller, and the entry list must contain `p` with a fact equal to `FACT` after that renaming and the Pillar C
  normalization (same struct for `shape`; for `len-lin`, equal `xa-air-wproof-lin-canon` forms, Section 7.1: same `K`,
  same coefficients and the same peer parameters).
  An entry-parameter W3 clause in a checked body, in a body with no `wproof-body` tag, or whose relation, constant,
  coefficient or peer map differs from the twin's entry fact (a twin entered with `len(p) = len(q) + 1` claiming
  `len(p) = len(q) + 2`, or the right relation with the peer taken from another parameter) fails; and on every path from the witness point to the site no instruction kills the fact under the AIR-L effect
  masks of 7.5. A failing clause is demoted, and `xa-air-verify-mod` repeats the same check on AIR-L as a backstop that
  rejects instead of demoting.

Until a function's checker run succeeds, its callers keep calling the checked entry.

### 7.6 Tests and gates

- Fixtures (`tests/regress/w/w13c_*`), each with two expectations: at the wave base (Pillar C alone, whose relations
  stay inside one function, so a closed-world callee loop keeps its checks) and with W13-C (certified cross-call
  facts):
  - SpMV row loop: zero in-loop bounds checks with W13-C (coefficient 1), checks kept in the callee at the wave base.
    The **untyped** fixture uses no length types: an exported `spmv` takes plain `i64-vec` row pointers and an
    `f64-vec` result and checks the relation at runtime,
    `(if (= (len rowptr) (+ (len y) 1)) (spmv-rows rowptr y 0) (error ...))` with the generic `=` and `+`, before
    calling the closed-world `def-` loop `spmv-rows`; the success edge of that guard is the W2 witness of
    `(len-lin 1 (1 y))` on `rowptr`. A companion AIR-H fixture `tests/regress/w13c_spmv_airh.air` feeds the same
    relation to the certifier directly, and a **typed** twin spells the type `(vec i64 (+ N 1))`, valid source since
    Pillar C (`xa-vecn-parse`, `src/xa_comp_vecn.aln:171`).
  - FEM assembly over `(vec f64 (* 3 N))`: zero in-loop checks in the callee with W13-C; checks kept at the wave base.
  - Blocked GEMV over a `(vec f32 (* 4 C))` tile and a `(vec f32 C)` vector (affine, literal coefficient 4): zero
    in-loop checks in the callee with W13-C; checks kept at the wave base. (A `(* R C)` product is outside the T21
    grammar and is a negative fixture: checks kept in both.)
  - Each with a hand-written twin passing unindexed vectors that keeps its checks.
- Negative: a forged `shape` fact in input AIR (no `h.check`, only `h.refine`): guard kept and C-F4 rejects a forced
  fold; a failed cast path reaching the site; a mutation of slot 0 between check and call (killed); a recursive cycle
  with no checked entry (nothing certified); a `--no-typecheck` caller (checked entry); a caller that passes a different
  vector at one site (fact not certified); a peer fact copied by inlining (C-F2); a `call.u` without a witness (C-U1); a
  worker address taken through `l.sym.addr` (C-U2); a `tailcall.u` to a worker without a witness (C-U1); an exported
  struct function called through `funcall` with a wrong struct (today's error); a C caller of `export-c` with a wrong
  tag (fail closed); stale, missing and mismatched `abi-entry` records, distinct guard sets for raw and unchecked
  workers, mixed compiler versions and options (checked fallback or link rejection, never a linked mismatch).
- Negative (`wproof` and the funnel):
  - **same-target operand substitution**: an AIR-L rewrite that replaces a certified operand by another value of the
    same type passed to the same worker (demoted by `xa-air-wproof-preserve-p`; with the demotion disabled, rejected
    by `xa-air-wproof-l-check` and by `xa-air-verify-mod`);
  - **motion across a kill**: a certified `call.u` hoisted above a store to slot 0 of an alias, and one sunk below an
    unknown `call.rt` with `write` (demoted; rejected with demotion disabled);
  - **motion across the guard**: a W2 site hoisted above its own successful check (rejected);
  - **weakened guard, edge still dominating**: an AIR-L rewrite that keeps the witness block and its dominating
    success edge but changes the branch to test a different value, a different struct symbol, a different length
    constant or the opposite polarity (demoted by the `xa-air-wproof-l-guard-pats` re-derivation; rejected with
    demotion disabled);
  - **callee fold reached after demotion**: a caller whose witness is weakened after certification calls a callee
    whose twin removed a bounds check; the site is demoted to `<name>`, and an out-of-range input raises today's
    bounds error at `-O1` and `-O2`;
  - **demotion across an SCC edge**: mutually recursive closed-world `f` and `g` whose only external site enters `f`
    with a W2 witness, where `__air_u_f` passes its parameter to `__air_u_g` by W3 and `__air_u_g` dropped a bounds
    check; an AIR-L rewrite weakens the external witness so the site is demoted to checked `f`. The test asserts that
    checked `f` calls checked `g` (no `wproof` clause and no reference to `__air_u_g` in the checked body), that an
    out-of-range input raises today's bounds error inside `g` at `-O1` and `-O2`, and that a forged AIR-L in which
    checked `f` keeps a W3 `wproof` call to `__air_u_g` is demoted by `xa-air-wproof-l-check` and, with demotion
    disabled, rejected by `xa-air-verify-mod`; `(wproof-body ...)` in parsed input is a parse error both as a trailing
    clause and inside a function's `(attrs ...)` (and so are `(fpre ...)` and `h-final` there);
  - **W3 fact and peer binding**: a twin entered with `(len-lin 1 (1 q))` on `p` whose outgoing W3 clause forwards
    `(len-lin 2 (1 q))`, one that forwards the right relation but maps the peer to another parameter `r`, one whose
    peer operand is a rebound local rather than the entry parameter, and a forged AIR-L twin whose entry list claims
    a fact that one incoming site does not witness (each demoted by `xa-air-wproof-l-check`; with demotion disabled,
    rejected by `xa-air-verify-mod`), against a positive whose forwarded fact equals the entry fact after renaming;
  - **representation-correct demotion**: a `raw-f64+unchecked` site demoted on AIR-L lands on the raw-only
    `__air_lam_<name>_f64` with unchanged raw operands and results (values and `GC64K` parity); a forced retarget of
    a raw site to the boxed `<name>` is rejected by `xa-air-verify-mod`;
  - **forged raw input**: AIR-L text containing `(wproof ...)` given to the compiler and `alien-air-eval` (parse
    error); a dump whose `wproof` clause names a guard that does not dominate the site, given to `alien-ir-verify`
    (rejected on re-derivation); AIR-L text calling `__air_u_<name>` with no clause (C-U2);
  - **fused paths**: the same forged-fact module compiled through each of the six per-function paths of Section 1.6
    (`-O2` fused M4b lower and stream loops, the verifying parallel loop, both `mprelude` loops, AArch64 fused
    chunks) produces the checked code; an injected AIR-H change after certification stops with
    `wproof: <fn> changed after certification` on every module-wide path;
  - **cross-chunk**: a 64- and a 160-function module whose certified callee and its only caller are placed in
    different chunks: with proposals the module is routed to the module-wide path (asserted by the test-only trace
    `ALIEN_WPROOF_TRACE=1`, which prints `wproof: route=module`) and the fact is certified; with routing forced off (test-only `ALIEN_WPROOF_FORCE_CHUNK=1`) every
    chunk worker produces the checked code and no `wproof` site exists; a caller added after certification (a
    lifted lambda) stops with the changed-after-certification error;
  - **relocation stream**: an importer delivered as a packed XAO7 and as a packed XAO8 file whose `__air_w_`
    relocation sits in data or on a RIP-relative `lea` (rejected by `xa-xao-abi-entry-obj-rels`, exactly as for a fresh
    object); an x86-64 text relocation whose preceding byte is `E8` but which lies inside the immediate of a
    `mov r64, imm64` (rejected: no boundary of the linear decode at `off - 1`), also with a forged global symbol that
    starts exactly at that `E8` byte (rejected: the symbol is not on a decoded boundary); an importer whose `.text`
    holds 8 injected data bytes `FF FF FF FF FF FF FF FF` between two functions, once with the relocation before and
    once after the data (rejected by step 1: `FF` with ModRM `FF` is the invalid encoding `FF /7`, met exactly at
    the boundary where the preceding function ends); an importer whose `.text` holds the 3 injected non-code bytes
    `0F 1F 80` immediately before a function whose first instruction is the `E8` `__air_w_` call (rejected by steps
    2 to 4: ModRM `80` selects a 32-bit displacement, so the decoder reads `0F 1F 80 xx xx xx xx` as one 7-byte
    `nop` whose 4 displacement bytes are the `E8` and the first **three** bytes of the call's `rel32`; the
    function's definition at the `E8` lies strictly inside that `nop` (step 2), the 4-byte relocation field
    `[off, off + 4)` **straddles** the `nop`'s end, three bytes inside it and the last byte outside (step 3), and
    no instruction begins at `off - 1` (step 4); decoding resumes at the last `rel32` byte, so step 1 may reject
    first, depending on that byte, which the fixture does not rely on); the same importer
    with 8 injected `0x90` bytes (accepted: the chain stays uninterrupted and every definition and relocation stays
    on its boundary, which is exactly the stated guarantee); a provider whose alias `__air_w_<h16>_<name>` starts inside an
    instruction (rejected); the same valid importer delivered fresh, as packed `XAO7` and as packed `XAO8` whose
    relocation is a real `E8` call (accepted in all three containers); the decoder selftest over every encoder opcode,
    opcode-`46` quad and `align16` padding length; AArch64 relocations against `__air_w_` whose packed kind is `ADR21` or `ABS64` at a
    `bl` word, and `JUMP26` at a `bl` word or `CALL26` at a `b` word (rejected: kind check);
  - **cross-object**: a C object referencing `__air_w_<h16>_<name>`; an importer whose record hash matches but whose
    provider `abi-desc` lists a different dropped-guard set or a permuted layout; a provider without `abi-desc`
    (all rejected at link); a rebuilt importer after a stale record (calls the checked entry).
- Gates: entry instruction count of the exported 2-struct fixture drops by at least 25 MIR instructions on the direct
  path; `-O1 == -O2 == GC64K`; `--check-facts` differential runs clean; Pillar C's `t21c_bce_*` gates
  (`tests/compiler/t21c_bce_airl_test.aln`) stay green, and so do Pillar A's `t21a_air_identity_*` gates once it lands. **Coverage**: every `-O2` corpus kernel whose in-loop
  bounds checks the existing `len-is` / `len-class` facts remove today keeps zero in-loop checks on its retargeted
  hot path; `.text` growth from twins `<= 1%` on the `-O2` corpus; modules with proposals on the AArch64 fused size
  class report their route change and its compile-time cost (W14-A timers).

---

## 8. Track W13-D: Portable Vector FMA, Dot and FP16

### 8.1 Opcodes (exact definitions)

- **`v.sdot`:**
  - **Form:** `(v.sdot acc a b)`
  - **Semantics:** `acc : (vec i32 4)`; `a`, `b` both `(vec i16 8)` or both `(vec i8 16)`. Lane `j` = `acc[j] + sum_{k<m} a[mj+k]*b[mj+k]` modulo `2^32`, `m = 2` (i16) or `4` (i8), products exact.
- **`v.f16.widen`:**
  - **Form:** `(v.f16.widen x (i H))`
  - **Semantics:** `x : (vec i16 8)` of binary16 patterns; `H in {0, 1}` selects lanes `4H..4H+3`; result `(vec f32 4)`, exact. NaN keeps its sign and payload (shifted left by 13) with the quiet bit set.
- **`v.f16.narrow`:**
  - **Form:** `(v.f16.narrow lo hi)`
  - **Semantics:** `lo`, `hi : (vec f32 4)`; result `(vec i16 8)`, lanes `0..3` from `lo`, `4..7` from `hi`; round to nearest even, overflow to infinity, subnormals kept, every NaN becomes `0x7e00`.
- **`l.f16.widen`:**
  - **Form:** `(l.f16.widen h)`
  - **Semantics:** low 16 bits of `h : i64` as binary16; result `f32`, as one lane of `v.f16.widen`.
- **`l.f16.narrow`:**
  - **Form:** `(l.f16.narrow x)`
  - **Semantics:** `x : f32`; result `i64` in `0..65535`, as one lane of `v.f16.narrow`.

FP16 loads and stores are `v.load` / `v.store` of `(vec i16 8)` from `u8-vec` storage.

### 8.2 IEEE contract

**Environment.** Alien code runs with round-to-nearest-even, no flush-to-zero and no denormals-are-zero
(MXCSR `RC = 0, FTZ = 0, DAZ = 0`; FPCR `RMode = RN, FZ = 0, DN = 0`, `AH = 0` where FEAT_AFP exists). Half-precision
conversions are additionally pinned to **`FPCR.AHP = 0`** (IEEE binary16, not the Arm alternative half format, which
has no infinities or NaNs) and **`FPCR.FZ16 = 0`** where FEAT_FP16 exists (binary16 subnormals are neither flushed on
input nor on output); on x86-64, `vcvtps2ph` is always encoded with immediate `0` (bit 2 clear, so the rounding mode
comes from the immediate, RNE, and not from `MXCSR.RC`). The runtime never writes MXCSR or FPCR. `export-c` entries,
FFI callbacks and `--lib` entries do not reset the environment: a foreign caller that changes it is outside the
contract (documented in `docs/air.md`). The soft routines use **integer instructions only** (Section below), so they
read no FP environment and their results stay contract-correct even then. Exception flags are not part of the
contract.

**Rounding and special values** (every `l.fma`, `l.fmsub`, `v.fma` lane, `f64` and `f32`):

- One rounding of the exact `a*b + c` (`c - a*b` for `fmsub`), with full gradual underflow, overflow to infinity, IEEE
  signed-zero rules (exact zero sum is `+0` unless both addends are `-0`; product sign is the XOR of the factor signs,
  inverted for `fmsub`). Worked check: `fmsub(2, 3, 10) = 10 - 6 = 4` (never `16`).
- `inf * 0 (+ c)` and `inf - inf` are invalid and produce a NaN.
- **NaN results** are quiet. Which input NaN propagates, and the sign and payload of an invalid-operation default NaN,
  follow a **per-target table** that equals the native instruction this target emits:
  - x86-64 `vfmadd231` / `vfnmadd231` (observed NaN selection order: `a`, then `b`, then accumulator `c`, without
    signaling priority; default NaN `0xFFF8...` / `0xFFC00000`). The negation of `vfnmadd231` applies to the product, not to a NaN
    operand, so an input NaN keeps its sign. Today's `l.fmsub` lowering flips the sign bit of `b` first (`neg-b-p`,
    Section 1.5), which also flips a NaN `b`; W13-D replaces it by `vfnmadd231sd/ss` (MIR `215`, `216`).
  - AArch64 `fmadd` / `fmla` (`FPProcessNaNs3` order addend, op1, op2, signaling before quiet; default NaN
    `0x7FF8...` / `0x7FC00000`, including `0 * inf + qNaN`). `l.fmsub` is `fmsub Dd, Dn = a, Dm = b, Da = c`; the Arm
    pseudocode applies `FPNeg` to `Dn` **before** NaN processing when `FPCR.AH = 0`, so a NaN `a` comes out with its
    sign flipped. The table records that, and the evaluators model it for `--target aarch64`; AArch64 never calls a
    soft helper (FMA is ARMv8.0 baseline).
  - `wasm32`: always the positive canonical NaN.

  The soft routines take the table of their target, so on one target scalar, vector, hardware and soft results are
  bit-identical, which keeps `-O1 == -O2` and makes fallback hosts agree with FMA3 hosts. Each table row is confirmed
  against hardware at track start by the NaN vectors of 8.7; a host that disagrees changes the table, never the
  hardware lowering. Cross-target differential checks compare NaN-ness only for these ops.

**Exact soft FMA, integer only** (`src/xa_air_rt_w1_num.aln`):

- One core `rt_fmx_soft_core` parameterized by format (binary64: 53-bit significand, 11-bit exponent; binary32:
  24-bit, 8-bit) and by a **negate-product** bit. Steps: classify and handle NaN, infinity and zero inputs first (by
  the target's NaN table, with the NaN operands passed through bit-for-bit, so negation never touches a NaN); unpack
  sign, exponent and significand (subnormals normalized with `l.clz`); form the exact product (binary64: 106 bits with
  `l.mul` + `l.umulh`; binary32: 48 bits with one `l.mul`) with sign `sa XOR sb XOR neg`; align the addend in a
  3-word (binary64) or 2-word (binary32) accumulator, shifting out into a sticky bit only bits strictly below the final
  rounding position; add or subtract with carry/borrow; normalize with `l.clz`; if the result exponent is below the
  normal range, shift right to the subnormal position collecting sticky; round to nearest even from guard, round and
  sticky; handle overflow and the exact-zero sign. No FP instruction executes, so MXCSR and FPCR are irrelevant.
- Wrappers: `rt_fma_soft_f64`, `rt_fma_soft_f32` (neg = 0) and **`rt_fmsub_soft_f64`, `rt_fmsub_soft_f32`**
  (neg = 1, computing `c - a*b` in one rounding). `l.fmsub` is **never** lowered as `l.fneg a` (or `b`) followed by
  `rt_fma_soft_*`: a sign flip of a NaN operand would contradict the x86-64 table, where `vfnmadd231` keeps it.
- The R2 binary32 design (binary64 TwoSum plus round-to-odd with directed jamming) is withdrawn: it executed FP
  instructions and a final narrowing, so it depended on the FP environment. A double-rounding trap is
  `a = 1 + 2^-11`, `b = 1 - 2^-13`, `c = -2^-80`. The product is at the midpoint below `1 + 3*2^-13`.
  The correct binary32 result is `1 + 3*2^-13 - 2^-23`; rounding through binary64 loses the negative addend and rounds up.
- Vector forms `rt_fma_soft_v2f64` / `rt_fma_soft_v4f32` take a pointer to a 48-byte raw scratch holding `a`, `b`, `c`
  and overwrite the first 16 bytes with the result, applying the scalar core per lane in lane order.
- FP16 helpers (integer only): `rt_f16_widen_s`, `rt_f16_narrow_s` (scalar) and `rt_f16_widen_v` (16-byte scratch plus
  the half selector `H`), `rt_f16_narrow_v` (32-byte scratch), used by the x86-64 no-F16C fallback and by `wasm32`.
- All soft routines are `nogc`, allocate nothing and contain no FMA or FP16 op themselves.

**Legalization, restricted by lane type and width.** `xa-be-x64-legalize-fpx` (`src/xa_be_x64.aln`, D) runs on every
x86-64 function's final AIR-L before MIR construction (production compiles and `make templates` alike):

- **`l.fma`, `l.fmsub`:**
  - **Lane type and width:** scalar `f64`, `f32`
  - **Action:** split on `rt_has_avx2_fma`: hot op with `(fma3)`, cold `call.rt` of the selected helper
- **`v.fma`:**
  - **Lane type and width:** `(vec f64 2)`, `(vec f32 4)`
  - **Action:** split: hot op with `(fma3)`, cold `l.alloca 48`, three `v.store`, `call.rt rt_fma_soft_v2f64` / `_v4f32`, one `v.load`
- **`v.fma`:**
  - **Lane type and width:** integer lanes, any width
  - **Action:** **untouched**: today's exact lane emulation (`xa-be-x64-emit-v-lane-op`), no rounding involved
- **`v.fma`:**
  - **Lane type and width:** 32-byte FP (`(vec f64 4)`, `(vec f32 8)`)
  - **Action:** **untouched**: today's `vfmadd231` / `vfmadd213` path; the op must be covered by a **feature proof**: either its block is dominated by the true edge of a `rt_has_avx2_fma` test in the same function, or the function carries the computed precondition `(fpre avx2-fma)` (below); otherwise the legalization stops with an internal error
- **`v.fma`:**
  - **Lane type and width:** any other FP width
  - **Action:** scalarized into per-lane `l.fma`, each then split as above
- **`v.f16.widen`, `v.f16.narrow`, `l.f16.*`:**
  - **Lane type and width:** as defined in 8.1
  - **Action:** split on `rt_has_f16c`: hot op with `(f16c)`, cold `call.rt` of the FP16 helper via scratch

- **Checked interprocedural feature precondition.** The runtime `*_avx` kernels (Section 1.5) test
  `rt_has_avx2_fma` in a caller, so a same-function rule alone would reject `rt_pal_f64_dot_avx`. A **feature
  test** is a conditional branch on `(!= (load i64 (l.sym.addr F) 0) 0)` or on `l.cpu.has` of the same feature, the
  exact shapes the runtime sources use; its true edge proves feature `F`. `xa-be-x64-fpx-preconds` computes, over
  the **whole runtime module**, the greatest set `P` of functions such that each `f in P` has an
  unproven 32-byte FP `v.fma` (or calls a member of `P` outside a proven region), and **every** call and tail call to
  `f` in the module is dominated by a true edge of an `rt_has_avx2_fma` test or is made from another member of `P`;
  `f` must also have no address-taken, closure, export, table or `--lib` reference. Members get the internal
  attribute `(fpre avx2-fma)`, which is never written in source and is rejected in parsed input (W13-0 item 11). A
  function that needs the precondition but has an unproven caller is an internal error, so no unguarded path can
  reach a 32-byte FP FMA. The legalization of a user module rejects any `call.rt` / `tailcall.rt` to a member that
  is not dominated by a test. With this rule `rt_pal_f64_dot_avx` (tail-called from `rt_ffi_f64_dot_ptr_u` under
  the test, called from the Win64 body of `rt_pal_f64_dot_norm_avx`, itself a member) and every other `*_avx` kernel
  keep byte-identical machine code. The precondition is target-independent data; AArch64 lowers these kernels
  through its NEON `impl` and ignores it.
- **Whole-runtime handoff to template and live compilation** (W13-D owns `tests/air_m4b_gen_templates.aln` and the
  template reader `src/xa_air_rt_x64_tmpl.aln` for this purpose). Runtime routines are compiled one at a time on
  both paths (`xa-air-m4b-gen-live`, `tests/air_m4b_gen_templates.aln:96`, and `xa-air-par-rt-compile-one`,
  `src/xa_comp_mod_mir.aln:225`), so neither may compute `P` locally. Instead:
  - `xa-air-rt-fpre-table` (`src/xa_air_rt_link.aln`, beside `xa-air-rt-full-raw-and-lbl-map`) runs
    `xa-be-x64-fpx-preconds` **once** over the complete lowered runtime module of the x86-64 target and memoizes the
    resulting set per compiler build;
  - the generator's plan `xa-air-m4b-gen-regions` (`tests/air_m4b_gen_templates.aln:796`) adds that table to its
    context vector (a new slot after the bclo table), and `xa-air-m4b-gen-live` passes it to
    `xa-air-par-rt-compile-one`, which hands it to the per-routine legalization, so each routine is legalized with
    the whole-runtime set; the generator also writes one `(fpre NAME avx2-fma)` record per member into the GENERATED
    region of the member's shard;
  - the template reader parses those records into the template index (`xa-air-m4b-tmpl-fpre-p index name`), and
    the live path (`xa-air-par-rt-lower-compile-loop`) passes the same memoized table to every routine it compiles
    without a template;
  - `make templates-check` and a selftest require the shard-recorded set to equal `xa-air-rt-fpre-table`, so a stale
    or forged shard record cannot diverge from the live computation.
- The dispatch flag is loaded once per function into a vreg (not `l.cpu.has`). The cold successor is a real `call.rt`
  of a `nogc` routine with its real caller-saved clobber set and normal frame alignment; on x86-64 it is eligible for
  the existing cold-block safepoint conversion (call bit `2`), so values in caller-saved registers are saved only on
  the fallback path. The hot path keeps zero clobbers. The inline call-free `xa-be-x64-emit-soft-fma-ex` and the
  `neg-b-p` sign flip are deleted.
- **Hot markers are reserved.** `(fma3)` and `(f16c)` are set only by the legalization; the AIR parser rejects them in
  any input (W13-0 item 11), and x86-64 instruction selection lowers an `l.fma`, `l.fmsub`, 16-byte FP `v.fma` or FP16
  op only when it carries its marker (an unmarked one is an internal error, so no op can bypass the dispatch). The
  x86-64 MIR verifier (`tools/ir_verify/xa_irv_core.aln`, D) requires every `vfmadd*`, `vfnmadd*`, `vcvtph2ps` and
  `vcvtps2ph` to be dominated by the true edge of a test of its feature flag, or (for `vfmadd*` only) to lie in a
  function whose dumped AIR-L carries `(fpre avx2-fma)` (on an `--image`-bound dump both are decided by the
  byte-grounded closed entry set below: the guard on the byte-offset machine CFG, the attribute through its rule
  (c)). It then establishes the **closed entry set** itself, never
  from missing edges in a user-module dump (the normal x86-64 dump, `xa-dump-air-mir-sexp-core`,
  `src/xa_comp_mod_mprelude.aln:2016`, holds user functions only), and never from routine names alone:
  - **Mandatory runtime evidence.** Every x86-64 `-v2` dump whose user module references any runtime routine
    (a call, tail call or address reference in its machine code or data tables, including the `call.rt` of a
    legalization fallback), ordinary user-module dumps included, carries a `(rt-air-v1 ...)` section; the verifier
    rejects such a dump without it. Presence is keyed on **any** runtime reference, not on an `fpre` attribute
    being present, so omitting the section, or every `fpre` routine, cannot evade the check. The section describes
    **every byte of executable code the link places outside the user functions**:
    - one record per runtime routine **linked into the image** (the selected set, which for the template path is the
      kept set of `xa-air-m4b-select-rt-tmpl`, `src/xa_comp_mod_m4b.aln:1503`, a superset of the reachable closure),
      `(rt NAME (sel tmpl | live) AIR-SHA MACH-SHA (edges (call|tail|cjmp|addr CALLEE) ...) AIR-L-BODY MACH-INSTS)`,
      where `MACH-INSTS` is the **selected** machine code (the template the link uses, or the live-compiled body
      for a routine without a template), exactly as the image receives it;
    - one record per non-AIR code stub the link places, `(stub NAME KIND MACH-INSTS)` with `KIND` `tramp` (the
      startup and runtime trampolines of `src/xa_comp_mod_tramp.aln`: `_start` from
      `xa-air-m4b-tramp-start-prefix-ir`, which calls `rt_sigaction_ign_pipe`, `rt_init_main_stk`,
      `m4b_detect_cpu_features`, `rt_cli_env_telemetry` and `rt_intern_buf`, `:157` onward, and the CLI-helper,
      closure, try/unwind and parallel-sandbox trampolines of the same file), `veneer` or `export-c`; the verifier
      accepts only stub names its own table assigns to that kind;
    - the root set the selector used, `(roots (core NAME ...) (static NAME ...))`: the core roots of
      `xa-air-rt-shake-core-roots` (`src/xa_air_rt_link.aln:915`), the error roots of `xa-air-m4b-tmpl-err-roots`
      and the static roots passed to the selector (for example `rt_sandbox_worker_main`);
    - the image's code-pointer data words, `(drefs (DATA-ADDR TARGET-ITEM TARGET-ADDR) ...)`: every closure-table,
      `xa_exports_table`, `BTBL`, jump-table and other data word the link relocates to a code address, in **exactly
      the three-field schema of the scan set `S`** below (the data word's image address, the tiled item whose
      `[start, end)` contains the word's value, and that value), so `drefs = S` is a comparison of like records;
    - the static RW data layout, `(data-args BCLO-REFS JIT-SYMS)` (the arguments of `xa-air-m4b-rt-data-opts`) and
      `(data-objs (SYM BASE SIZE) ...)`, which the verifier re-derives and binds to the data segment bytes (Flag
      storage binding, under Machine feature guard below).
  - **Bodies and edges bound to the selected code.** The verifier recomputes `AIR-SHA` from `AIR-L-BODY` and
    `MACH-SHA` from its own trusted re-encoding of `MACH-INSTS` (as `xa_irv_elf_bind.aln` does, the encoder is
    trusted and the dump producer is not); it re-derives the edge set from the AIR-L body (direct calls, tail calls,
    and `l.sym.addr` / `l.addr` of a tiled code item) **and** from the image-bound machine bytes and requires the recorded `edges` to equal
    the machine edges `M(f)` exactly and the callee **targets** of `M(f)` to equal those of the AIR edges `A(f)`
    (the target relation T1 to T3 below; edge kinds and multiplicities are compared only between `edges` and
    `M(f)`). An edge is `(KIND CALLEE)` with `KIND` one of `call` (`call rel32`), `tail`
    (`jmp rel32`), `cjmp` (a conditional `jcc rel32` to a runtime label, for example the `je rt_unwind_return` of a
    multi-value `h.catch-ret` or the `jbe rt_sb_stack_err` of a stack guard) and `addr` (a RIP-relative `lea` / load
    of a runtime label); the `rt` record grammar above carries all four kinds, and the
    closed entry set below treats all four as transfers into `P'`. The machine side `M(f)` is **decoded from the
    image bytes** of `f`'s tiled item (closed entry set, below), which equal the trusted re-encoding of the
    **final** emitted instruction vector of `f`, after every x86-64 post-emission rewrite (the shrink-wrap pass
    `xa-be-x64-sh-*` and the per-push guard rebuild `xa-be-x64-gs-rebuild`, `src/xa_be_x64_api.aln:872`, which
    re-places `jbe rt_sb_stack_err` before each frame push), and after the runtime tail-call rewrite described below. The AIR side is

    ```text
    edges(o) = (E(o) \ R(o)) U Syn(o)        for each AIR-L instruction or terminator occurrence o of f
    A(f)     = (U over o of edges(o)) U FnEdges(f)
    ```

    computed **per occurrence, never by function-wide set subtraction**: `E(o)` is the explicit AIR edge set of the
    single occurrence `o`, `Syn(o)` its **backend-added edges** and `R(o)` its **backend-removed edges**, both taken
    from the verifier's own copy of the x86-64 lowering, the table `xav-x64-lower-edges`, whose rows are keyed by (op
    or terminator kind, the backend's own predicate on the dumped occurrence) and give an `add` set and a `remove` set;
    `FnEdges(f)` holds the function-level edges owned by no occurrence (prologue, loop-header and epilogue
    emissions). **Code-item domain**: `A(f)` and `M(f)` range over the same targets, the tiled code items (user
    functions, `rt` routines and stubs). An `l.sym.addr` / `l.addr` contributes `(addr g)` to `E(o)` only when `g`
    names a tiled code item; a symbol of the data segment (a feature flag such as `rt_has_avx2_fma` or
    `rt_has_fsgsbase`, `rt_cli_envp`, a constant or string) contributes no edge on either side, exactly as the
    machine graph below emits no edge for a RIP-relative data reference. **Self-target policy, identical on both
    sides**: `f` itself is an ordinary target of `A(f)` and `M(f)`, under one rule keyed on the transfer kind, never
    on whether the target lies in another item. A direct non-tail self call (`call` / `call.u` naming `f`, lowered
    by `xa-be-x64-lower-call-op` to `call` of `f`'s own label, `src/xa_be_x64_isel_b.aln:2945`, also in its
    shrink-wrap fast-path copy, `src/xa_be_x64_opts_b.aln:1236`) contributes `(call f)`, and an `l.sym.addr` /
    `l.addr` of `f` contributes `(addr f)`, exactly as for any other callee. A self **tail** call never reaches the
    backend as a transfer to `f`: `xa-air-l-finish-args-call-fn` (`src/xa_air_lower_plan.aln:869`, the `self-p`
    arm) lowers an effective-tail self call of matching arity to an AIR `jump` to the function's own self-target
    block (`entry`, or `body_0` after parameter guards, `xa-air-l-s1-self-jump`), which is an intra-function CFG
    edge with no `E(o)` entry, and the backend lowers it to an intra-item `jmp` / `jcc` (no `M(f)` edge, below). A
    residual `tailcall` / `tailcall.u` whose callee is `f` itself (an arity-mismatched or post-optimization self
    tail call) is lowered by `src/xa_be_x64_term.aln:1518` to the epilogue and `jmp` to `f`'s own label, that is
    `jmp start(f)`, an intra-item successor, so its row removes `(tail f)` and adds nothing (likewise an unguarded
    fixed-arity `tailcall.rt` naming `f`, whose `jmp rt-name` is `jmp start(f)`, `:1572`); with a `ret-guard` it is
    realized as `lea r11, start(f)` plus `jmp rt_tail_guard` (`:1529`), so the guarded row below gives `(addr f)`
    and `(tail rt_tail_guard)` as for any other `F`. A self `call` therefore names `f` on both sides, and a self
    tail call names it on neither (or as `addr` on both), so T1 and T2 agree on every honest recursive function. A removal at one occurrence therefore never cancels the same edge emitted by another: a function with
    an inlined one-destination `call.rt rt_w1d_in_nursery` **and** a non-inlined two-destination one keeps `(call
    rt_w1d_in_nursery)` in `A(f)`, from the second occurrence. The rows:
    - **Added edges** (`Syn`), every runtime call, jump, conditional jump or address the lowering emits that the
      instruction does not name: the `rt_div_zero` trap of `l.sdiv`, `l.udiv`, `l.srem` and `l.urem`
      (`xa-be-x64-emit-divrem`, `src/xa_be_x64_isel_a.aln:818`, `call` through `xa-be-x64-emit-trap-call-cold`);
      the cold `rt_alloc` slow paths of `l.alloc` and the batched nursery checks (`:1752`, `:1869`) and
      `rt_alloc_clo` (`:2034`); `rt_rem_slot` (`:1647`, `:1948`, `:1972`); `rt_call_clo` of `call.clo` (`:2450`,
      `:2467`) and of a closure tail call (`src/xa_be_x64_term.aln:431`); `rt_tail_guard` / `rt_tail_guard_chk` of
      a guarded closure tail call (`:418`, `:437`), of a guarded `tailcall` / `tailcall.u` (`:1531`) and of a guarded
      `tailcall.rt` (`:1566`, `:1579`); `rt_arena_enter`, `rt_arena_exit` and `rt_arena_exit_mv` of the arena ops
      (`src/xa_be_x64_isel_b.aln:2926`, `:43`, `:58`); `rt_err_catch_depth` of `h.catch.enter` (`:84`); the trap
      routine of each `trap` kind (`xa-be-x64-trap-label` table, `src/xa_be_x64_term.aln:1458`, including the
      `rt_err_i64_val` of the `i64` kind and `rt_b_error` of `user`, `:1668`); **`call rt_err_type` of
      `unreachable`** (`:1541`); **`h.catch-ret`** (`xa-be-x64-lower-term-catch-ret`): `tail rt_unwind_return`
      with 0 or 1 values (`:1589`, `:1594`), and with 2 or more values `cjmp rt_unwind_return` (`:1609`) plus
      `call rt_arena_unwind_to` (`:1624`); the prologue's `cjmp rt_sb_stack_err` stack guard (in its emitted and
      in its `xa-be-x64-gs-rebuild` re-placed form; a frame above 4 KiB that fits `i32` adds a second
      `cjmp rt_sb_stack_err`, and a frame **above `i32`** emits `tail rt_sb_stack_err` instead, `:175`) and the
      `cjmp rt_sandbox_fuel_err` prologue fuel check (`src/xa_be_x64_isel_a.aln:129` to `:175`); the sandbox
      **loop-header** fuel tick of `xa-be-x64-emit-sb-fuel-loop` (`:133` to `:144`, emitted for every
      `loop-header` block of a sandboxed non-`noguard` function by `src/xa_be_x64_term.aln:2367`): `cjmp
      rt_sandbox_fuel_err` in a frameless function and, in a **framed** one, a cold-stub `call
      rt_sandbox_fuel_err` (`:143`); all of these are in `FnEdges(f)`, owned by the function, not by an instruction.
      The CPU-feature reads of `rt_has_fsgsbase` and `rt_has_avx2_fma` (`:2796`, `:2824`,
      `src/xa_be_x64_isel_b.aln:1128`) are **not** edges: both are data words (`src/xa_air_rt_pal.aln:66`,
      `src/xa_comp_mod_mir.aln:883`), so they appear in neither `A(f)` nor `M(f)` and are entries of the static
      scan's data-symbol list below; the address of every guard flag is bound from bytes by the canonical detector
      match (closed entry set), never by T1 to T3.
    - **Removed and rekinded edges** (`R`, with the replacement in `Syn`): a `call.rt` to `rt_w1d_in_nursery` or
      `rt_w1d_vec_writable` with one argument and one destination is **inlined** as the nursery-window or
      writability test (`xa-be-x64-emit-call-rt`, `src/xa_be_x64_isel_a.aln:2583`, arms at `:2591` and `:2593`),
      and the same probe fused with its `l.eq` / `l.ne 0` and `br` (`xa-be-x64-lower-fused-wr-br`, the predicate at
      `src/xa_be_x64_term.aln:1317`) is lowered to direct jumps, so its explicit `call` edge is removed and nothing
      replaces it; an unguarded `tailcall` / `tailcall.u` whose callee is `f` itself, and an unguarded fixed-arity
      `tailcall.rt` whose callee is `f` itself (`xa-be-x64-lower-term-tailcall-rt` emits the epilogue and `jmp
      rt-name` when there is no tail guard, `src/xa_be_x64_term.aln:1572`), removes its `(tail f)` and adds
      nothing (its `jmp start(f)` is an intra-item successor, self-target policy above); a guarded `tailcall` /
      `tailcall.u` (self or not) and a guarded fixed-arity `tailcall.rt` realize the explicit
      `tail F` as `addr F` (the `lea r11, F`) plus `tail rt_tail_guard`, and a variadic `tailcall.rt` realizes it
      as `call F` followed by the forwarding epilogue or by `call rt_tail_guard_chk` (`xa-be-x64-lower-term-tailcall-rt`, `:1545`), so the
      `tail F` is removed and the realized kinds added. A removal applies only under the row's exact predicate and
      only to its own occurrence: a `call.rt rt_w1d_in_nursery` with two destinations keeps its `call` edge.
    - **Post-isel runtime tail-call rewrite** (machine-side, not an AIR row): the production peephole
      `xa-be-x64-peephole-sv` (`src/xa_be_x64_opts_b.aln:246`) runs `xa-be-x64-steady-peep`
      (`src/xa_be_x64_api.aln:692`), whose `xa-be-x64-rt-tailcall` (`:716`) turns `call F; [mov qword gs:[224], 0];
      <restores>; mov rsp, rbp; pop rbp; ret` into `<restores>; mov rsp, rbp; pop rbp; jmp F` for `F` in
      `xa-be-x64-peep-rt-sv-p` (`src/xa_be_x64_peep.aln:697`), so a `(call F)` of `A(f)` appears in `M(f)` as
      `(tail F)` (pinned on `rt_str_range_to_sym` by the existing unit selftest,
      `src/xa_be_x64_selftest_a.aln:690`). The rewrite keeps the callee and changes only the edge kind, so the
      target relation below admits it with no rule of its own.

    **Target relation.** The machine and AIR edge sets are compared by callee target, and the recorded `edges` by
    full edge:

    ```text
    Targets(X) = { CALLEE | (KIND CALLEE) in X }
    (T1)  Targets(M(f)) subset of Targets(A(f))    no callee that the AIR-L and xav-x64-lower-edges do not name
    (T2)  Targets(A(f)) subset of Targets(M(f))    no named callee vanishes from the machine code entirely
    (T3)  recorded edges = M(f)                    verbatim, kinds included
    ```

    `M(f)` is decoded from `f`'s image bytes (closed entry set, below), never from label names. T1 is the
    backend-completeness check the `fpre` rules rely on: every inter-routine transfer or address in the bytes of `f`
    goes to a callee the verifier's own model of `f` predicts, so the backend synthesized no undocumented callee. T2
    keeps the R10 machine-side negative (an `unreachable` whose only `call rt_err_type` became `int3`). T3 binds the
    dump's `edges` to the bytes. **Scope, stated plainly**: 8.2 is the `(fpre avx2-fma)` ISA-precondition verifier,
    not a general translation validator. The relation certifies callee sets; it does not certify the kind,
    multiplicity or placement of the edges to one callee, nor functional equivalence. Deleting one of two `call.rt
    F`, moving a rewritten `jmp F` to the other arm of a branch, or replacing a non-tail `call F` by a `jmp F`, for a
    helper `F` outside `P'` (for example `rt_str_range_to_sym`), leaves both target sets equal and is accepted by this
    check: it cannot violate the ISA precondition, and functional correctness of such code is the job of the
    backend's own tests and of the corpus selftests, not of this verifier. This is an **intentional scope
    refinement** (adopted in v15, confirmed in v16; Sections 15 and 17): occurrence-level certification of non-`P'`
    `call` versus `tail` equivalence (the `xa-be-x64-rt-tailcall` rewrite) is replaced by byte-grounded
    `(fpre avx2-fma)` ISA-precondition soundness plus the T1 to T3 target-set completeness, with zero label trust;
    so deleting an explicit `tail F` while a rewritten `jmp F` remains, the wrong-arm rewrite and an extra
    non-teardown `jmp F`, for `F` outside `P'`, are accepted by design. Any edit that creates an unguarded path to
    a routine of `P'` is rejected by the closed entry set below, which reads only decoded bytes and the byte-offset
    control-flow graph.

    **Withdrawn (R14).** v11 to v14 tried to certify `call` versus `tail` per occurrence (a surplus count `k(F)`,
    the owning-occurrence witness `Wit(f)`, and block-anchored ownership B1 to B8 with a recorded block-label base).
    Every form read block or stub labels to place a site, and labels in `MACH-INSTS` emit **zero bytes**: renaming a
    block label to a non-block one, shifting the base, or inserting a fake `.Lsw_*` stub label moved a site between
    regions without changing one image byte. That machinery, its record field and its fixtures are removed. No rule
    of 8.2 reads a label name to decide a callee, an edge kind, guard dominance or membership in `P'`.

    **Production passes under the relation.** `xa-be-x64-rt-tailcall` and `xa-be-x64-crf-rewrite`
    (`src/xa_be_x64_opts_b.aln:2234`) change an edge's kind; `xa-be-x64-dup-ret-jumps`
    (`src/xa_be_x64_opts_a.aln:2115`), shrink-wrap's direct-stub and `.Lswm_` mini-frame copies
    (`xa-be-x64-sw-rewrite-pfx`, `opts_b:1187`) and `xa-be-x64-fix-ext-jcc` (`opts_b:1394`) copy an existing edge;
    `xa-be-x64-drop-dead-blks` (`opts_a:1695`) and `xa-be-x64-peep-skip-dead-to-lbl` (`src/xa_be_x64_peep.aln:480`)
    delete unreachable code. None adds a callee, so T1 holds on every production lowering, and no pass-specific
    count is needed. A dead-code deletion that removes the **only** machine edge to a callee of `A(f)` fails T2 and
    is **rejected, never accepted**; the zero-rejection corpus half of the selftest below surfaces any such case as a
    failing selftest, never as a silently weakened relation. An inlined one-destination `call.rt
    rt_w1d_in_nursery` is not such a case: its removal row takes `(call rt_w1d_in_nursery)` out of `edges(o)` at that
    occurrence only, and the mixed-site function keeps the callee from its other occurrence.

    A machine callee outside `Targets(A(f))`, a callee of `A(f)` absent from `M(f)`, a recorded `edges` that differs
    from `M(f)` in any edge or kind, and a removal claimed for an instruction whose predicate does not hold are all
    rejected. **Completeness over every supported lowering, not over listed rows.** A W13-0 selftest
    (`tests/compiler/w13_x64_edge_table_test.aln`) requires T1, T2 and T3 above for every function of (1) a generated
    corpus with one instance of **every arm** of the x86-64 instruction dispatcher `xa-be-x64-lower-inst`
    (`src/xa_be_x64_isel_b.aln:1985`, through all its `xa-be-x64-lower-inst-op-*` sub-dispatchers) and of the
    terminator dispatcher `xa-be-x64-lower-term` (`src/xa_be_x64_term.aln:1473`), enumerated from the dispatchers'
    own `opstr` arms and, for every arm with a predicate, one instance on each side of it (the `call.clo` arity and
    variadic paths, guarded and unguarded tail calls, 0, 1 and N `h.catch-ret` values, every `trap` kind, the
    inlined and non-inlined `call.rt` shapes, sandboxed and plain prologues, frames of at most 4 KiB, above 4 KiB
    within `i32` and above `i32`), plus explicit **non-arm fixtures** that dispatcher enumeration does not reach: a
    **mixed-site** function with both a one-destination (inlined) and a two-destination (called) `call.rt
    rt_w1d_in_nursery`, whose `A(f)` must contain `(call rt_w1d_in_nursery)`, and **sandboxed loop-header** functions,
    one frameless (`cjmp rt_sandbox_fuel_err`) and one framed (cold `call rt_sandbox_fuel_err`), and a
    **runtime tail-call** fixture compiled through the production `xa-be-x64-peephole-sv` (a framed function whose
    result is `(sym (slice s i j))`, the fused `rt_str_range_to_sym` call), whose final vector must end in `jmp
    rt_str_range_to_sym` with no `call rt_str_range_to_sym`, with `(call rt_str_range_to_sym)` in `A(f)` and
    `(tail rt_str_range_to_sym)` in `M(f)` and the recorded `edges`, and the **target-relation and machine-guard**
    fixtures of 8.7 (with `M(f)`, `A(f)`, their target sets, the entry nodes, the guarded points and `P'` of each
    honest form asserted); (2) every runtime routine the template
    path links (`make templates` output); and (3) the `tests/` and `examples/` corpora at `-O1` and `-O2`. A
    second, static half scans `src/xa_be_x64_isel_a.aln`, `src/xa_be_x64_isel_b.aln`, `src/xa_be_x64_term.aln` and
    `src/xa_be_x64_api.aln` for every `"rt_` string literal and requires each to be an `add` or `remove` entry of
    some row, or a member of the table's declared non-edge list (names compared, never emitted: the syscall name
    `rt_sigaction` of `isel_b:2079`, the `nogc` / `nhr` whitelists of `api:1698` to `:1794`, the noreturn-label
    predicate `xa-be-x64-gcd-noreturn-lbl-p` of `api:1407` and the guard matcher `xa-be-x64-chk-guard-at-p` of
    `term:2764`; the JIT-only `rt_w2s_jit_init_freeze` call of `xa-be-x64-jit-init-program-ir`, `api:2633`, which
    no linked M4b image contains) or of its **data-symbol list** (RW data words the lowering reads through a
    RIP-relative operand, never code-item edges: `rt_has_fsgsbase` of `isel_a:2796` and `:2824`, `rt_has_avx2_fma`
    of `isel_b:1128`, and W13-D's `rt_has_f16c`), so a new runtime emission in the backend fails the selftest until the table
    gains its row. Stub edges come from the stub's machine code only.
  - **Roots and closure from the image, not from the user module alone.** The verifier seeds the closure with (1)
    the stub that starts at the image's ELF entry point `e_entry`, which must be `_start`; (2) every edge of every
    stub; (3) every edge of every user function; (4) the core, error and static roots, compared with the verifier's
    own copy of `xa-air-rt-shake-core-roots` and `xa-air-m4b-tmpl-err-roots` (the recorded lists may only add
    static roots, never omit a core or error root); and (5) the target item of every word of the data-word scan set `S` (below), which the recorded `drefs` must equal. It closes the set
    under the bound machine edges and requires every routine of the closure to have an `rt` record, so a reachable
    routine cannot be missing from the section.
  - **Full executable code tiling.** The machine code is bound to the image that runs: the gates of Section 13
    verify every such dump together with its linked executable (`--image`). From the image's own ELF program
    headers, never from the dump, the verifier derives the layout. The existing packed-layout parser cannot be
    reused for a linked image: `xav-elf-packed-layout` (`tools/ir_verify/xa_irv_elf_bind.aln:25`) requires
    `data-size % 8 == 0` and calls `xav-elf-load-p` (`:15`), which requires `p_filesz == p_memsz` on both loads,
    while the production writer `xa-stream-finish-elf-parts` (`src/xa_ir_asm_enc.aln:2064`) moves the runtime
    `zero-bytes` buffers into BSS (`xa-rt-bss-split`) and emits the RW load as
    `(xa-push-elf-phdr-raw 6 dataoff datavaddr datasz dmemsz h1)` (`:2094`) with `dmemsz > datasz` whenever the
    runtime or the user module has BSS, and `datasz` is not 8-aligned in general (hence `bssbase = datasz +
    align8-pad(datasz)`, `:2081`). W13-0 therefore adds, in `xa_irv_elf_bind.aln`, the **linked-image layout
    helper** `xav-elf-image-layout` over a generalized `xav-elf-load2-p (s ph flags off filesz memsz)` (the body
    of `xav-elf-load-p` with the `p_filesz` check at `ph + 32` against `filesz` and the `p_memsz` check at
    `ph + 40` against `memsz`; `xav-elf-load-p` becomes the `filesz = memsz` call of it, so the packed binder is
    unchanged). `xav-elf-image-layout` returns `#(text-end data-off data-filesz data-memsz entry)` or a zero tuple
    (unsupported layout), and requires:
    - the ELF identity checks of `xav-elf-packed-layout` (magic, class, data, version, `ET_EXEC`, `e_machine`,
      `e_phoff = 64`, `e_ehsize`, `e_phentsize = 56`, `e_phnum = 2`, no section headers), except that `e_entry` is
      read, not fixed, and, being a virtual address, must lie in `[vbase + text_off, vbase + text_end)` (the live
      `_start` at file offset 192 gives `e_entry = 0x4000c0`); the file-offset range `[text_off, text_end)` below is
      used only for byte tiling and indexing;
    - the RX load at `ph = 64`: `xav-elf-load2-p s 64 5 0 codeend codeend`, so `p_offset = 0`,
      `p_filesz == p_memsz == codeend` with `codeend = text-end > 192`;
    - the RW load at `ph = 120`: `data-off = page-align(codeend)`, `data-filesz = len(s) - data-off >= 0` with **no**
      `% 8` requirement, `data-memsz = p_memsz >= data-filesz` (a 32-bit value, read through `xav-elf-small64`), and
      `xav-elf-load2-p s 120 6 data-off data-filesz data-memsz`;
    - the file ends exactly at `data-off + data-filesz` (the writer's `totbytes`), and the bytes `[codeend,
      data-off)` are the writer's zero padding.

    The live writer maps the single `PF_R | PF_X` `PT_LOAD` from **file offset 0** (`xa-push-elf-phdr-raw 5 0
    vbase codeend codeend`, `src/xa_ir_asm_enc.aln:2093`), so the executable segment `[0, codeend)` holds the
    canonical ELF64 header and program headers before any code: `[0, 64)` the ELF header, `[64, 176)` the two
    `Elf64_Phdr`s and `[176, 192)` zero padding, with code starting at `text_off = 192` (`xa-elf-code-off`, the
    offset the binder already compares from, `tools/ir_verify/xa_irv_elf_bind.aln:45`). The verifier therefore
    splits the segment:
    - **header prefix `[0, text_off)`**: validated, not tiled. It must equal, byte for byte, the canonical
      192-byte header the verifier itself rebuilds from the parsed layout (`e_ident`, `e_type = ET_EXEC`,
      `e_machine`, the parsed `e_entry`, `e_phoff = 64`, `e_phnum = 2`, the RX entry with `codeend` / `codeend`,
      the RW entry with the exact parsed `data-filesz` as `p_filesz` and the exact parsed `data-memsz` as
      `p_memsz`, and 16 zero bytes), and no branch, call, `drefs` word, scanned data word or entry point may target
      a virtual address in `[vbase, vbase + text_off)`. The 3-PHDR AIR-JIT-note layout (`text_off = 288`, `xa-elf-air-jit-code-off`) is not
      accepted by `xav-elf-image-layout` (`e_phnum` must be 2), so such an image fails closed rather than being
      tiled from the wrong offset;
    - **code interval `[text_off, text_end)`** (`text_end = codeend`, read from the RX `p_filesz` at offset 96):
      the user functions, the `rt` records and the `stub` records, each at the placement recorded in the dump's
      label table (a virtual address `va`, tiled at file offset `va - vbase`), must **tile this interval exactly**: placements pairwise disjoint, each on a re-encoded
      instruction boundary, and every byte between two consecutive items a decoded alignment `nop` or `int3` that
      is no branch, call or reference target, with no gap of more than 15 bytes and nothing before the first item
      or after the last other than such padding. The tiling never starts at offset 0 and never covers the header
      prefix.

    Each item's image bytes must equal its re-encoded bytes with each relocation field resolved to the image
    address of the target it names. An executable byte of `[text_off, text_end)` outside every verified item, an item placed in a non-executable segment, a stub with an unknown
    name or kind, or an `e_entry` that is not `_start` is rejected. A dump carrying `rt-air-v1` presented without its
    image fails closed (rejected, never a pass). A dump that keeps every routine name but omits an unguarded edge,
    omits a routine or a stub, or substitutes a body, therefore disagrees with the bytes of the image.
  - **Jump tables bound to their indirect jumps (preserved).** The existing binder's jump-table binding is kept, not
    replaced by the scan: for every function (user function or `rt` routine) whose MIR entry carries a jump-table
    manifest `(BASE T0 ... T(N-1))` of `N` slots, three existing checks are required together, each for what it
    actually proves:
    - **CFG successors**: `xav-elf-jmap` (`tools/ir_verify/xa_irv_elf_bind.aln:134`) through the MIR verifier's
      `xav-amir-build-jtbl-map` (`tools/ir_verify/xa_irv_mir_step.aln:1497`) maps the table label to its target
      block set. Its resolver `xav-amir-resolve-jtbl-tgts` (`:1482`) **deduplicates** block IDs, so this map binds
      only the successor set of the indirect jump, never slot order or multiplicity.
    - **Dispatch and bounds**: the MIR policy check finds the table load of each indirect jump
      (`xav-amir-jtbl-load-site`, `tools/ir_verify/xa_irv_mir_policy.aln:195`) and proves the index upper bound at
      that load at most the manifest span (`xav-amir-jtbl-bounds-err`, `:215`), so every executed dispatch reads a
      slot `0 <= index < N`.
    - **Ordered slot bytes**: the image words are bound from the **original ordered manifest**, exactly as the
      packed binder re-encodes table bytes (`xav-elf-slots-rev`, `tools/ir_verify/xa_irv_elf_bind.aln:81`, which
      keeps manifest order and duplicated targets): the base, resolved through the dump's label table, must lie in
      the file-backed `[data_vaddr, data_vaddr + data-filesz)` (virtual-address coordinates, **Coordinates** in
      the flag storage binding below), be 8-aligned and leave `8 * N` bytes of file-backed
      data; tables are pairwise disjoint; and for every `0 <= i < N` the word at `base + 8*i` must equal the image
      address of block `Ti`, duplicates included.

    A reordered, shifted or retargeted table is rejected by this binding alone. A **truncated** table is rejected
    exactly when the truncation violates one of these five facts: (1) a retained slot word that differs from its
    manifest block's address (ordered slot bytes); (2) a base or `8 * N'` span outside the file-backed data
    (extent); (3) a proven index bound above the shortened span `N'` (dispatch and bounds); (4) an **unclaimed
    target label**, an `xjta_*` / `xjtd_*` target label of the function that no retained slot `0` to `N' - 1` of
    any manifest claims, rejected by `xav-amir-check-unclaimed-jtbl-lbls` (called at
    `tools/ir_verify/xa_irv_mir_step.aln:1886`), or a failure of any other unchanged MIR CFG check on the
    shortened manifest; (5) a recorded `drefs` that no longer equals the scan set `S`. Nothing stronger is
    claimed: on a masked direct-register dispatch, where `xa-be-x64-switch-masked-p`
    (`src/xa_be_x64_term.aln:655`) omits the full-span `cmp; jae` guard and `xav-amir-jtbl-bounds-err`
    (`tools/ir_verify/xa_irv_mir_policy.aln:215`) accepts any proven bound `B <= span`, a manifest shortened from
    `N` to `N'` with `B <= N' < N` that violates none of the five is accepted. Fact (4) acts on its own: dropping the only slot naming a label is rejected even when facts (1) to (3) and (5) hold, and the
    indirect jump's successors are the deduplicated retained targets that `xav-amir-build-jtbl-map` binds. That is sound, not a gap: every executed
    dispatch reads a slot `< B <= N'`, each of which is bound slot for slot, and the dropped slot words are code
    addresses outside every bound extent, so (as below) they are only closure roots recorded in `drefs`, never
    slots of an accepted jump table. The binding does not
    prove an exact extent beyond `N`, and none is claimed. A word at `base + 8*N` or later may be the first slot of an
    adjacent bound table (tables are pairwise disjoint, so a second table can start exactly at `base + 8*N`), and
    is then bound as that table's slot by its own manifest. A code-address word there that lies **outside every
    bound table's extent** is in `S`, so the `drefs = S` completeness cross-check below rejects it unless `drefs`
    records it, and even then it is no slot of any bound table, only adds a closure root and is never accepted as a
    jump table; bytes past `base + 8*N` are in any case unreachable through this table's dispatch, whose index is
    proven `< N`.
  - **Data-word scan, independently authoritative and the completeness cross-check.** The code-pointer tables
    (closure tables, `xa_exports_table`, `BTBL`, dense-switch jump tables and every other data word the link
    relocates to a code address) are not taken from the dump. The verifier scans **every** 8-byte-aligned word of
    **every** non-executable `PT_LOAD` segment of the image, that is the words read from file offset `data_off + 8j` for
    `8j < (data-filesz & ~7)` (the file-backed RW bytes, which hold the RO and RW data and all those tables; the
    at most 7 trailing bytes of an unaligned `data-filesz` form no whole word, and the zero-filled BSS tail
    `[data-filesz, data-memsz)` holds no initial word), and compares each word with the address range
    `[start, end)` of **every** tiled item (user function, `rt` routine, stub), not only with `P'`. The set `S` of
    `(DATA-ADDR TARGET-ITEM TARGET-ADDR)` it finds this way, with `S.DATA-ADDR = data_vaddr + 8j` the **virtual
    address** of the word read from file offset `data_off + 8j` (so it compares directly with the virtual jump-table
    extents below, and item ranges `[start, end)` and `TARGET-ADDR` are virtual addresses too), is the authority:
    - the recorded `drefs`, in the same three-field schema, must equal `S` exactly (the producer runs the same scan
      over the linked image), so a table word the dump omits, an extra `drefs` entry with no such word, or a
      `drefs` entry whose target item or address differs from the word is rejected;
    - **cross-check with the bound tables**: every slot word of every bound jump table is in `S` with `TARGET-ITEM`
      its owning function and `TARGET-ADDR` its bound target block, and every member of `S` whose `DATA-ADDR`
      lies inside a bound table's extent is that table's slot; a member of `S` outside every bound table must be a
      word of a closure, export or `BTBL` table or another relocated data word, and is never accepted as a jump
      table, so a forged table with no indirect jump only adds roots;
    - every `TARGET-ITEM` of `S` is added to the closure roots (step (5) above seeds from `S`, never from the
      recorded list), so a routine reached only through a table is in the closure and needs an `rt` record;
    - a word whose value falls inside the header prefix `[vbase, vbase + text_off)` or inside an alignment gap is
      rejected, and a word whose `TARGET-ITEM` is a member of `P'` is rejected by (b) below.

    Every code-pointer word the x86-64 data stream emits is 8-byte aligned (jump-table label words through
    `xa-be-x64-emit-jtbl-data`, closure, export and `BTBL` tables as 8-byte words of the separate data payload), so the aligned scan covers
    every table entry. A coincidental integer equal to a code address is treated as a reference, which only adds a
    root, or rejects the image when the address is in `P'`: the conservative direction. Code addresses created at run
    time come from an `l.sym.addr` / RIP-relative `lea` in tiled code and are already machine edges, so table
    completeness and closure roots are established from the image bytes alone.
  - **Closed entry set over the image, byte-grounded.** Over all tiled code (user functions, every `rt` routine and
    every stub, the whole executable code of the image) the checker computes `P'` from the image bytes alone. Every
    rule below reads only the bytes of `[text_off, text_end)` and of the data segment (bound by the tiling above:
    each item's bytes equal its trusted re-encoding with every relocation field resolved), the dump's AIR-L bodies
    (for `A(f)` and rule (c) only) and the verifier's own tables. Label names emit zero bytes and decide nothing: an
    item is its byte interval `[start, end)`, and its record name only keys its AIR-L body and table lookups.
    - **Machine graph `M`.** The verifier decodes every instruction of every item from its bytes, through its
      trusted re-encoding: each `MACH-INSTS` instruction, encoded at its image offset, equals the image bytes
      there, so its operation, length and operands are those of the bytes, and only the resolved values of its
      relocation fields (bytes) give targets, never the label names they were written with. An instruction
      with a `rel8` / `rel32` field has the target `next-address + rel`, and a RIP-relative operand the address
      `next-address + disp32`. A target inside the same item is an intra-item successor; a target inside another
      item is an inter-item edge of `M(f)`, `(call g)` for `call rel32`, `(tail g)` for `jmp rel8` / `rel32`,
      `(cjmp g)` for `jcc` and `(addr g)` for a RIP-relative `lea` or load. **Self targets** follow the self-target
      policy above: a `call rel32` to `start(f)` from inside `f` is the edge `(call f)` and a RIP-relative `lea` of
      `start(f)` is `(addr f)`, as for another item; a `jmp` / `jcc` to any offset of `f`, `start(f)` included (a
      loop back-edge to an `entry` block at offset 0, or the `jmp start(f)` of a residual unguarded self
      `tailcall`), is an intra-item successor and no edge; a `call rel32` to a nonzero offset of `f` is rejected (the
      AOT backend emits none; the `.Ljit_ven_*` veneer calls are JIT-only). A RIP-relative target in the data
      segment `[data_vaddr, data_vaddr + data-memsz)` (`data_vaddr = vbase + data_off`) is a **data reference**, no edge of `M(f)` (so `M(f)` and `A(f)`
      share the code-item domain); it is used only by the feature-guard and flag-store rules below. A `call`,
      `tail` or `cjmp` whose target is not `g`'s `start`, and any target in the header prefix or an alignment gap,
      is rejected. The **machine
      CFG** of `f` has one node per decoded instruction offset and edges for fallthrough (none after `jmp`, `ret`,
      `ud2` or `int3`), for intra-item `jmp` / `jcc` targets and, for an indirect `jmp` that is a bound jump-table
      dispatch, for its bound slot targets (the ordered slot words of the image, binding above). Its **entry nodes**
      are `start`, every offset of `f` other than `start` named by a RIP-relative address of any instruction (in `f`
      or in another item), and every offset named by a word of `S` outside every bound jump table. An instruction
      whose fallthrough leaves the item (directly or through padding `nop`s) gives a closure-only edge `(fall g)` to
      the next item; it joins the `P'` closure but not `M(f)`, so it is not compared with `edges` or `A(f)` (a
      production item falls off its end only after a noreturn `call`; if such a point is unguarded and the next item
      is in `P'`, the dump is rejected, never accepted).
    - **Machine feature guard.** A feature-true edge for flag `G` (`rt_has_avx2_fma` for the FMA instructions
      `vfmadd*` and `vfnmadd*`, `rt_has_f16c` for `vcvtph2ps` and `vcvtps2ph`) is the successor of a `jcc` on which `G != 0` holds, where the
      `jcc` consumes the flags of `cmp [rip + G], 0`, or of `test r, r` / `cmp r, 0` whose register `r` has, on every
      machine CFG path from every entry node of `f`, the reaching definition `mov r, [rip + G]`, through register
      copies and `[rbp - d]` spill stores and reloads with no other write to `r` or to the slot in between. `G` is
      identified by the operand's resolved RIP-relative address, equal to the flag word's data address, never by a
      label. A form the analysis cannot resolve, including a flag value live across an entry node, is no guard (fail
      closed). The flag addresses come from bytes, never from the label table: the verifier holds a canonical copy
      of the detection routine `m4b_detect_cpu_features` (`src/xa_comp_mod_tramp.aln:267`, with the W13-D
      `rt_has_f16c` block of 8.3) and requires the item reached by the canonical `call` of the `_start` item at
      `e_entry` (for a `--lib` image, of its `rt_lib_do_init` path; Feature gating in 8.3) to match it exactly:
      - **Pinned bytes and CFG**: the item's length and every byte equal the canonical encoding outside the open
        fields below. In particular every internal control-flow displacement (the `rel8` / `rel32` of each `jcc`
        and `jmp` to `.Lm4b_cpu_chk_shani`, `.Lm4b_cpu_done`, `.Lm4b_cpu_set_shani`, `.Lm4b_shani_env_lp`,
        `.Lm4b_shani_env_cmp`, `.Lm4b_shani_env_hit` and the F16C block's labels) has its exact canonical value,
        so the detector's machine CFG is the canonical one and each set-to-1 block (`mov eax, 1` then the flag
        store, `:294`) is reachable from offset 0 only through its CPUID / `XGETBV` checks.
      - **Open fields, each resolved to its canonical word**: only (1) the RIP-relative `disp32` operands, namely
        the zero and set-to-1 stores of `rt_has_avx2_fma`, `rt_has_sha_ni` and `rt_has_f16c`, the `rt_cli_envp`
        load and the `m4b_env_no_shani` `lea`; every resolved address lies in the RW data segment
        `[data_vaddr, data_vaddr + data-memsz)`, never in the code segment `[vbase, vbase + text_end)`; each flag is an 8-aligned word wholly inside
        it (and bound to its own reserved file-backed data object, **Flag storage binding** below), and the three flag words are pairwise disjoint and overlap neither `rt_cli_envp` nor the bytes of
        `m4b_env_no_shani`; and (2) the `rel32` of the leading `call m4b_detect_sse42`, an inter-item edge that
        must target the `start` of the `m4b_detect_sse42` stub item.
      - **Offset-0 entry only, for incoming references**: every **incoming** reference whose target lies inside the
        detector item, namely a `call`, `jmp` or `jcc` decoded in **another** item, a fall-off from the preceding
        item, a RIP-relative `lea` or other RIP-relative address operand in any item (the detector's own bytes
        included), and every data word (of `S`, of `drefs` or of a bound jump-table slot), must equal its `start`;
        one aimed at any nonzero offset of it is rejected. The detector's **own intra-item** `jmp` / `jcc` edges are
        exempt, because the pinned-bytes rule above already fixes each of them to its canonical displacement: the
        first `jcc` to the interior `.Lm4b_cpu_done`, the checks that branch to `.Lm4b_cpu_chk_shani`
        (`src/xa_comp_mod_tramp.aln:278` onward) and the SHA-NI and F16C blocks' local labels are canonical CFG edges,
        not entries. The general rule already rejects an interior inter-item `call` / `tail` / `cjmp` target; this
        extends the rejection to `addr` edges and data words, which elsewhere only create entry nodes, so no entry
        into the detector skips a check.

      Each `G`'s address is read from the resolved RIP-relative field of the set-to-1 store that writes that
      flag's CPUID / `XGETBV` result. Each flag word must be zero in the image's initial bytes, which are file-backed
      (binding below).

      **Flag storage binding (reserved, non-aliasing).** The detector's relocations only say where the flags are;
      the verifier separately requires each `G` to be storage reserved for that flag alone, so a detector field
      aimed at an interior word of another buffer is rejected even when the word is aligned and zero:
      - **Coordinates**: every address in this binding and in the exclusive-write rules below, namely each `G`,
        each `BASE`, each manifest interval and every RIP-relative, data-word, `cdata` and immediate value it is
        compared with, is a **virtual address**. The linker maps the RW segment at `data_vaddr = vbase +
        data_off` (`datavaddr`, `src/xa_ir_asm_enc.aln:2070`, `vbase = 0x400000` at `:2065`) and the RX segment
        from file offset 0 at `vbase`, so the file-backed RW data is `[data_vaddr, data_vaddr + data-filesz)`,
        the zero-filled BSS tail is `[data_vaddr + data-filesz, data_vaddr + data-memsz)` and the code interval is
        `[vbase + text_off, vbase + text_end)`. A virtual address `va` is translated to a file offset, `va -
        data_vaddr + data_off` for data (`va - vbase` for code), **only** when the checker indexes image bytes (to
        read a flag's initial zero word or compare re-encoded data bytes); no range check compares a virtual
        address with a file offset.
      - **File-backed only**: `[G, G + 8)` lies inside the file-backed RW bytes `[data_vaddr, data_vaddr +
        data-filesz)`, never in the zero-filled BSS tail `[data_vaddr + data-filesz, data_vaddr + data-memsz)`, where
        `xa-rt-bss-split` (`src/xa_ir_asm_enc.aln:2045`) relocates the large zero buffers of
        `xa-rt-bss-buffer-p` (`:2015`), such as the mmap slot table `rt_mmap_tab` (`src/xa_comp_mod_mir.aln:1036`)
        whose slot words `rt_b_fd_mmap_ro` legitimately sets to `1` through `rt_w1u_slot_addr`
        (`src/xa_air_rt_w1_uring.aln:33`, `:72`). Both flags are file-backed today: `rt_has_avx2_fma` is the
        `(label) (quad-data 0)` pair of `xa-rt-data-q` (`src/xa_comp_mod_mir.aln:883`, `src/xa_ir_asm.aln:551`) in
        `xa-air-m4b-rt-data-scalars`, never a BSS buffer, and W13-D adds `(xa-rt-data-q "rt_has_f16c" 0)` next to
        it.
      - **Static data layout manifest**: the `rt-air-v1` section carries `(data-objs (SYM BASE SIZE) ...)`, one
        entry per label of the RW data stream (the runtime data IR of `xa-air-m4b-rt-data-opts`,
        `src/xa_comp_mod_mir.aln:994`, with its scalars, strings, closure tables and JIT symbol table, then the
        user module's data, both passed to `xa-stream-finish-elf-parts`, `src/xa_ir_asm_enc.aln:2064`, plus one
        entry `(xa_bss_base BASE bsssize)` for the user BSS that function binds at `:2084`), `SIZE`
        being the bytes the stream emits from that label to the next label or its end (0 for a marker label such
        as `rt_static_roots_start`), **plus one derived entry `(SYM BASE SIZE)` for every relocated runtime BSS
        buffer**: each label that `xa-rt-bss-split` (`xa-rt-bss-split-loop`, `src/xa_ir_asm_enc.aln:2031`)
        removes from the file-backed stream together with its `zero-bytes` run (one of `xa-rt-bss-buffer-p`,
        `:2015`, for example `rt_mmap_tab`, `rt_uring_tab`, `rt_unix_fd_tab` or `rt_pal_futex_table`) has
        `SIZE` equal to its original zero-run length `n` (8208 for `rt_mmap_tab`, `src/xa_comp_mod_mir.aln:1036`)
        and `BASE` equal to its final bound address `data_vaddr + rt-bss-base + off`, where `off` is its offset in
        the relocated run and `rt-bss-base` is the 16-aligned end of the user BSS (`:2082`), exactly as
        `xa-rt-bss-bind-labels` binds it (`:2049`, `:2083`). So every object an honest reference can name, whether
        file-backed, the user BSS or a relocated runtime buffer, has its own entry. The manifest is not trusted: the verifier, which holds the trusted data
        generator and layout exactly as it holds the trusted encoder, regenerates the runtime data IR from the
        dumped `data-args` (`bclo-refs` / `jit-syms`), lays out runtime and user data (the latter from the dump's
        user MIR data forms) with its copies of
        `xa-rt-bss-split` and `xa-pass1-data`, requires the re-encoded file-backed bytes to equal the image's
        file bytes `[data_off, data_off + data-filesz)` (the file-offset translation of `[data_vaddr, data_vaddr +
        data-filesz)`) and the BSS extent, relocated runtime buffers included, to end at `data_vaddr +
        data-memsz`, and requires `data-objs` to equal the derived list. It then checks that the nonempty
        intervals `[BASE, BASE + SIZE)` are pairwise disjoint and inside `[data_vaddr, data_vaddr + data-memsz)`,
        that each `G` is exactly the `BASE` of the
        dedicated entry `(rt_has_avx2_fma G 8)` or `(rt_has_f16c G 8)` (so it is no interior word of another
        object, and no other object meets `[G, G + 8)`), and that no marker-delimited range that a runtime helper
        walks as one object, in particular the GC static-root range `[rt_static_roots_start,
        rt_static_roots_end)` (`src/xa_comp_mod_mir.aln:998`, `:1009`, which the scalars at `:1043` follow),
        contains a flag word.
      - **Every RW data reference names a non-flag object**: every RIP-relative operand of every tiled item that
        resolves into the data segment, and every data word or `cdata` relocation whose value does, lies inside
        some object's `[BASE, BASE + SIZE)` or is the end `BASE + SIZE` of a nonempty one; it may lie in a flag
        object only as one of the permitted read forms below or a detector store. So every base address that
        code obtains for an RW buffer or table, through `lea`, `l.sym.addr` or a data word, is the address of an
        object disjoint from both flag words.
      **Exclusive writes, byte-grounded.** Outside the detector item the only permitted references to the 8-byte
      word `[G, G + 8)` of `rt_has_avx2_fma` or of `rt_has_f16c` are RIP-relative **reads**: `mov r, [rip + G]`,
      `cmp [rip + G], imm` and `test [rip + G], r` (or `imm`). The checker rejects the image on any of:
      - a RIP-relative memory operand whose accessed bytes overlap `[G, G + 8)` in an instruction that writes
        memory (`mov [rip + d], r` / `imm`, read-modify-write ALU forms, `xchg`, `lock`-prefixed forms, `setcc` /
        SSE / AVX stores);
      - a RIP-relative `lea` (address take) in any item, the detector included, whose resolved address lies in
        `[G, G + 8)`;
      - **any immediate-bearing instruction** of `MACH-INSTS`, checked on **every** immediate operand of every
        decoded instruction in every item, whose 64-bit effective immediate lies in `[G, G + 8)` (a coincidental
        integer is rejected too, the conservative direction). The effective immediate is the value the CPU uses:
        for the immediate-load `mov` (`mov-ri`, in every encoding `xa-movri-size` / `xa-enc-movri-raw` select,
        `src/xa_ir_asm_enc.aln:134`, `:841`) it is the zero-extended `imm32` of the 5- or 6-byte `mov r32, imm32`
        that the encoder uses for any `u32` value (which covers every static address, since the image is linked at
        `vbase = 0x400000`, `:1385`, `:2065`), the sign-extended `imm32` of the 7-byte `mov r64, imm32` and the
        full `imm64` of the 10-byte `mov r64, imm64`; for `push-i` (`xa-enc-pushi-raw`, `:592`, sized by `xa-pushi-size`, `:131`),
        `imul-rri` (`xa-enc-imulrri-raw`, `:612`), the ALU and `cmp` `r, imm` forms (`xa-aluri-size`, `:155`), `test-ri` (`:1121`; its compact form for `0..127`, `xa-enc-testri8-raw`, is an 8-bit unsigned `test r8, imm8`
        that does not sign-extend, its other form a sign-extended `imm32`), the
        memory-immediate stores `mov-mi64` (`:1052`) and the GS / TC immediate stores (`:1093`, `:2513`) it is
        the sign-extended `imm8` or `imm32`, and for a shift count the zero-extended `imm8`. The permitted read
        forms `cmp [rip + G], imm` and `test [rip + G], imm` are checked too: their displacement may name `G`,
        their immediate may not;
      - an aligned 8-byte word of any non-executable segment (RW or RO, file-backed, the word set `S` scans) or a
        `cdata` relocation whose value lies in `[G, G + 8)` (a coincidental integer is rejected too: the
        conservative direction).

      So no instruction (through a RIP-relative operand or any immediate) or data word **directly names** a flag address except as the displacement of a read or of a
      detector store, and each flag word is a reserved file-backed object that no other object or reference
      overlaps. An address computed by arithmetic (for example `mov eax, G - 8` then `add rax, 8`) is a
      register-indirect address and falls under the trust boundary below, never under this byte check.

      The live sources already satisfy this for `rt_has_avx2_fma`: every reader is either the backend's own `mov
      r11, [rip + rt_has_avx2_fma]` (`src/xa_be_x64_isel_b.aln:1128`) or the Alien-S idiom `(load i64 (i64->ptr
      (sym-addr "rt_has_avx2_fma")) 0)` (for example `src/xa_air_rt_pal_ffi.aln:1456`,
      `src/xa_air_rt_w1_data_pvec.aln:672`; all 29 `sym-addr "rt_has_avx2_fma"` sites in `src/` have this form),
      whose `l.sym.addr` reaches only offset-0 loads and is never stored, passed, offset or written through; no source takes the flag's address in any other way, and
      `rt_has_f16c` does not yet exist (W13-D adds it with the same read idiom). This is unlike `rt_has_fsgsbase`,
      which `rt_pal_init_fsgsbase` writes through `store-rel` of its `sym-addr` (`src/xa_air_rt_pal.aln:139`), but
      which is no FMA / F16C guard flag and is outside this rule. Because the `l.sym.addr` arm emits `lea r, [rip +
      G]` (`src/xa_be_x64_isel_b.aln:2742`) and only the optional peephole `lea-rip + mov-rm -> mov-rrip`
      (`src/xa_be_x64_peep.aln:778`) folds it, W13-D makes the fold unconditional for these two flags,
      matched on the exact AIR-L def-use chain the Alien-S idiom produces. `sym-addr` emits `l.sym.addr` with an
      `i64` result (`src/xa_air_rt.aln:1954`, checked by `src/xa_air_verify.aln:1624`), `i64->ptr` emits a separate
      `l.i64.to.ptr` (`src/xa_air_rt.aln:975`, lowered by x86-64 to a register move,
      `src/xa_be_x64_isel_b.aln:2052`), and the `load` is an `l.load` of `i64` at offset 0 from that `ptr`. Before
      selection the x86-64 isel builds the use lists of each function and accepts an `l.sym.addr` of
      `rt_has_avx2_fma` or `rt_has_f16c` only when **every** use of its result is an `l.i64.to.ptr` and **every**
      use of each such `l.i64.to.ptr` result is the base of an offset-0 `i64` `l.load`; several casts or several
      loads are allowed (a routine with two flag reads, such as `rt_ffi_f64_dot_ptr_u` at
      `src/xa_air_rt_pal_ffi.aln:1456` and `:1467`, may share one `l.sym.addr` or one cast once they are
      CSE'd). It then emits no `lea` and no move for the `l.sym.addr` and the casts and lowers each such load to
      `mov r, [rip + G]`. Any other use of either intermediate (a store, `store-rel` or atomic base, a nonzero
      offset, a non-`i64` load, arithmetic, a comparison, a call, return or block argument, a phi) is a compile-time
      error. An unfolded form is never accepted by the image check (fail closed); the guard analysis above
      recognizes only the folded read forms anyway.

      **Trust boundary for register-indirect stores.** A register-indirect store (`mov [r + d], ...` and the other
      non-RIP-relative memory writes) whose address was computed from something other than a flag address cannot
      be resolved from the bytes, so this check does not decide it; it relies on the following, stated rather than
      proved here. (1) **Unprivileged code** cannot form a pointer to a static data word: `l.sym.addr` and
      `l.i64.to.ptr` carry the privileged-op flag (`src/xa_air.aln:1022`, `:972`), which `xa-air-v` rejects outside
      privileged modules (`src/xa_air_verify.aln:2465`), the only exception being `l.i64.to.ptr` under an explicit
      `(cap ffi)`, whose raw-pointer writes are outside every Alien memory-safety claim, this one included; in user
      MIR, the x86-64 MIR verifier allows RIP-relative stores (`mov-ripr`) only to `xpc_*` profiling counters
      (`tools/ir_verify/xa_irv_mir.aln:495`) and confines frame, thread-context and GC-slot writes
      (`tools/ir_verify/xa_irv_mir_step.aln:158` to `:170`). The MIR verifier does **not** prove that every
      register-indirect store targets a typed heap, frame or slice object (a store through an untracked pointer is
      allowed and reloads untracked, `tools/ir_verify/xa_irv_mir.aln:2348`), and this design does not claim it
      does. (2) **Privileged runtime code** that does raw-pointer arithmetic on other static symbols (for example
      `(+ (sym-addr "rt_pal_futex_table") (shl idx 7))`, `src/xa_air_rt_pal.aln:892`) is in the trusted computing
      base: its AIR-L bodies are bound to the image by `AIR-SHA` / `MACH-SHA`, but their in-bounds discipline is
      assumed, not verified. Stated precisely, the **write-isolation assumption** is: verified Alien code and the
      trusted runtime helpers write static data only within the `[BASE, BASE + SIZE)` of the `data-objs` object
      (or marker-delimited range) whose base address they obtained, never out of bounds into a disjoint object, and
      user code forms no static address by arithmetic. The binding above makes this sufficient: every obtainable
      base names a non-flag object, and each flag word is its own object, disjoint from all of them (an in-bounds
      slot write such as `rt_b_fd_mmap_ro`'s store of `1` into `rt_mmap_tab` stays inside a BSS object, which no
      flag can be). Under that boundary no write other than the detector's set-to-1 and zero stores ever reaches a
      guard flag word. A program point is **guarded for `G`** iff
      every machine CFG path from every entry node of `f` to it passes through a feature-true edge for `G`.
    - **Sets.** `P0` is the set of items with a decoded **W13-D FMA or F16C instruction** (`vfmadd*`, `vfnmadd*`,
      `vcvtph2ps`, `vcvtps2ph`, exactly the instructions that `xa-be-x64-fpx-preconds`, the hot markers and the MIR
      verifier rule above govern) at a point not guarded for its flag (`rt_has_avx2_fma` for `vfmadd*` and
      `vfnmadd*`, `rt_has_f16c` for the F16C pair). No other instruction seeds `P0`: a non-FMA VEX `ymm` AVX or
      AVX2 operation (`vaddpd`, `vpxor` and the like) is gated by its routine's existing dispatch (the
      `rt_has_avx2_fma` test in the callers of the `rt_w1x_*_avx` kernels such as `rt_w1x_f64_add_avx`,
      `src/xa_air_rt_w1_data.aln:1038`; `rt_w1d_aead_hw_flags` / `rt_w1d_pqc_hw_flags` for
      `rt_aead_chacha20_avx2`, `rt_ntt_avx2`, `rt_pqmul_avx2` and `rt_keccak4x_hw`,
      `src/xa_air_rt_w1_data_aead.aln:673`, `:725`, `:1438`, `:1572`), which carries no `(fpre avx2-fma)` and is
      outside this verifier's claim, so an image that calls such a routine is not pulled into `P'`. `P'` is the least set containing `P0` and every item `f`
      with an edge `(call g)`, `(tail g)`, `(cjmp g)`, `(addr g)` or `(fall g)`, `g` in `P'`, at a point of `f` not
      guarded for `rt_has_avx2_fma`. Both are computed on the decoded bytes and the machine CFG only.
    - **Rules**, each rejecting the dump on violation:
      - (a) **No root in `P'`**: neither the item at `e_entry` (`_start`), nor any stub, user function, core,
        error or static root, exported, `export-c` or `--lib` entry, or routine of `xa_exports_table`. No stub
        contains a `vfmadd*`, `vfnmadd*`, `vcvtph2ps` or `vcvtps2ph`, and every F16C instruction is guarded for
        `rt_has_f16c` in its own item (an `(fpre ...)` attribute never excuses it).
      - (b) **No data word into `P'`**: no word of `S` (every aligned word of every non-executable segment) has
        its `TARGET-ITEM` in `P'`, and no `addr` edge of any item, guarded or not, and no `cdata` relocation
        targets an item of `P'` (an address escapes every guard).
      - (c) **Annotations cover the bytes**: every item of `P'` is an `rt` record whose AIR-L declaration carries
        `(fpre avx2-fma)`, so the AIR-L attributes are a sound superset of the image's real ISA requirements. An
        attribute on an item outside `P'` excuses nothing, because no rule reads it as an excuse.
      - (d) **Backend completeness and helper separation**: T1, T2 and T3 hold for every user function and `rt`
        record; no item outside `P'` has an unguarded `call`, `tail`, `cjmp`, `addr` or `fall` edge to an item of
        `P'` (true by the least closure, and checked); and `P'` contains no member of `RtSv`, the verifier's copy of
        `xa-be-x64-peep-rt-sv-p` (`src/xa_be_x64_peep.aln:697`; a selftest requires the copy and the live
        predicate to agree on every runtime routine name of the template set), so the runtime tail-call rewrite
        never rekinds an edge into `P'`.

    **Why this is sound.** Execution starts at `e_entry`, outside `P'` (a). Control enters an item only through a
    decoded inter-item `call`, `jmp` or `jcc` to its `start`, by falling off the previous item, by an indirect
    transfer to an address materialized from an `addr` edge or a data word (none names an item of `P'`, rule (b)),
    or by a `ret` to a return point of a caller already running. So on every execution the first entry into `P'`
    crosses a decoded edge from an item outside `P'`, which by the least-closure definition sits at a point guarded
    for `rt_has_avx2_fma`: the flag was observed nonzero on that path, and the flag only ever holds 0 or the value
    detection computed from CPUID and `XGETBV`, so AVX2, FMA, OSXSAVE and the XCR0 YMM state hold for the rest of
    the run (the detector's bytes and CFG are canonical and enterable at offset 0 only by incoming references, so no
    path through it writes a nonzero flag without its checks; outside it no instruction writes, and no `lea`,
    immediate-load `mov` or data word names, either FMA / F16C flag word, each flag word is its own reserved
    file-backed `data-objs` object that no obtainable base address names, and register-indirect stores reach it only
    across the stated write-isolation trust boundary, Machine feature guard above). A `vfmadd*`, `vfnmadd*`, `vcvtph2ps` or `vcvtps2ph` outside `P'` is guarded for its
    flag in its own item; non-FMA AVX and AVX2 instructions are outside the claim (Sets above). Because
    the tiling leaves no executable byte uninspected, no hidden caller or address reference exists outside this
    graph; a forged or missing attribute, a hidden caller in a stub, an omitted edge or an exported member is
    rejected. Labels never enter the argument: renaming, removing or inserting a zero-byte label (a block label, a
    `.Lsw_*` stub label or a jump-table label) changes no decoded instruction, target address, entry node or flag
    reaching definition, so it changes no rule result. What the argument does not give, and 8.2 does not claim, is
    functional equivalence between the AIR-L and the machine code beyond T1 to T3.
- **Helper selection before shaking and template generation.** One table, `xa-air-fpx-soft-helper (op lane-type
  width)` in `src/xa_air_rt_link.aln`, selects the helper for every row above; the legalization uses it, and a new arm
  of `xa-air-rt-shake-fn-refs-inst` maps the same ops to the same helpers. The shaker scans AIR-L before instruction
  selection (Section 1.5), so the helpers a later legalization calls are already in the root set. The arm is
  unconditional (it does not depend on the target), which keeps a few hundred bytes of helpers alive on AArch64 when a
  module contains an FMA or FP16 op; the AArch64 `.text` gate of 8.7 measures it. `make templates` compiles runtime
  routines through the same legalization, and the shard generator takes each template's dependency list from the
  legalized AIR-L. A selftest asserts, for every `(op, lane-type, width)`, that the legalization's helper is in the
  shaken set and in the dependency list of every template routine containing that op.

**Compatibility: a deliberate contract upgrade.** Today the contract is inconsistent: `docs/air.md:379` says `l.fma`
is "always fused", while `docs/air.md:382` documents, and the code implements, an unfused SSE2 fallback for
`l.fmsub` "matching `l.fma`" on x86-64 hosts without FMA3. W13-D makes "always fused, one rounding" true on every
target and W13-Z rewrites both rows. Observable changes (all in runtime routines, the only producers of these ops):
non-FMA3 x86-64 hosts change from unfused (and, for `f32`, double-rounded) results to correctly fused ones, matching
FMA3 hosts and AArch64; FMA3 x86-64 hosts change only for `l.fmsub` with a NaN `b`, whose sign is now kept;
`wasm32` changes on inputs where the compensated `rt_wasm_fma` was inexact. There is no versioned legacy mode.

**Contraction is opt-in.** The vectorizer and SLP emit `v.fma` from scalar `l.fma`. With the default
`--fp-contract=off`, a separate multiply and add or subtract never fuses. Explicit `(f64-fma a b c)` and
`(f32-fma a b c)` (arguments rounded to `f32` first) always lower to `l.fma`. With `--fp-contract=fast`, H2L
contracts eligible single-use products in `a*b + c` and `c - a*b` before level-specific passes, so `-O1` and `-O2`
agree. Vectorized subtraction keeps exact scalar `l.fmsub` per lane in portable AIR. AArch64 combines contiguous
lane stores into packed `fmls` when all three inputs match across lanes and no scalar result escapes. This preserves
the AArch64 scalar NaN order without rewriting a multiplicand in AIR. XAO and other caches key `fast` separately.

**Reductions.** A loop-carried FMA recurrence (`acc = fma(a[i], b[i], acc)`) is vectorized only if the vector code
performs the scalar recurrence in its original order (it is otherwise left scalar). The existing fixed-order reduction
families stay as they are for non-FMA reductions. Independent FMA lanes (maps, SLP) are always eligible.

**FP16 arithmetic.** There is no AIR FP16 arithmetic. `widen`, `f32` `+ - * / sqrt`, `narrow` is the correctly rounded
binary16 operation because `24 >= 2*11 + 2`; FMA is excluded.

### 8.3 Lowering table

<details>
<summary>Per-target lowering</summary>

- **`l.fma` f64, f32:**
  - **x86-64:** `vfmadd231sd/ss` (hot, `(fma3)`), `rt_fma_soft_f64/f32` (cold)
  - **AArch64:** `fmadd d` / `s` (ARMv8.0 baseline)
  - **`wasm32`:** `rt_fma_soft_f64/f32` (exact, replaces the compensated `rt_wasm_fma` and the `f32` double rounding)
- **`l.fmsub` f64, f32:**
  - **x86-64:** `vfnmadd231sd/ss` (MIR `215`/`216`, hot), `rt_fmsub_soft_f64/f32` (cold)
  - **AArch64:** `fmsub d` / `s`, `Dn = a`
  - **`wasm32`:** `rt_fmsub_soft_f64/f32`
- **`v.fma` f64x2 / f32x4:**
  - **x86-64:** today's FMA3 form (hot, `(fma3)`), `rt_fma_soft_v2f64/v4f32` via scratch (cold)
  - **AArch64:** `fmla v.2d` / `v.4s`
  - **`wasm32`:** per-lane `rt_fma_soft_*`; `relaxed_madd` never used
- **`v.fma` integer lanes, 32-byte FP:**
  - **x86-64:** unchanged (Section 8.2 legalization table)
  - **AArch64:** unchanged
  - **`wasm32`:** unchanged (`wasm32` already rejects non-16-byte vectors)
- **`v.sdot` i16:**
  - **x86-64:** `pmaddwd t, a, b` (MIR `217`) + `paddd dst, acc, t`
  - **AArch64:** `smull p0.4s, a.4h, b.4h`; `smull2 p1.4s, a.8h, b.8h`; `addp r.4s, p0.4s, p1.4s`; `add dst.4s, acc.4s, r.4s`
  - **`wasm32`:** `i32x4.dot_i16x8_s` + `i32x4.add`
- **`v.sdot` i8:**
  - **x86-64:** Section 8.3 sequence S8-X
  - **AArch64:** `sdot dst.4s, a.16b, b.16b` (dst tied to `acc`) with `+dotprod`, else sequence S8-A
  - **`wasm32`:** Section 8.3 sequence S8-W
- **`v.f16.widen`:**
  - **x86-64:** F16C: `vcvtph2ps` (MIR `225`) on the selected 64-bit half (`pshufd 0xEE` first for `H = 1`); else cold `rt_f16_widen_v`
  - **AArch64:** `fcvtl` / `fcvtl2`
  - **`wasm32`:** `rt_f16_widen_v`
- **`v.f16.narrow`:**
  - **x86-64:** F16C: `vcvtps2ph t0, lo, 0`, `vcvtps2ph t1, hi, 0` (MIR `226`, each yields 4 lanes in the low 64 bits), `punpcklqdq t0, t1`, then NaN canonicalization: `cmpps m0, lo, lo, 3` / `cmpps m1, hi, hi, 3` (MIR `223`, unordered), `packssdw m0, m1` (MIR `222`), `pand c, m0, k7e00`, `pandn m0, t0` (MIR `224`), `por dst, c, m0`; else cold `rt_f16_narrow_v`
  - **AArch64:** `fcvtn` + `fcvtn2` + `fcmeq`/`bsl` NaN canonicalization
  - **`wasm32`:** `rt_f16_narrow_v`
- **`l.f16.widen` / `l.f16.narrow`:**
  - **x86-64:** F16C one-lane form (hot, `(f16c)`), cold `rt_f16_widen_s` / `rt_f16_narrow_s`
  - **AArch64:** `fcvt s, h` / `fcvt h, s` + NaN fixup
  - **`wasm32`:** `rt_f16_widen_s` / `rt_f16_narrow_s`

</details>

**Complete signed-byte dot sequences.** Lane `j` of `v.sdot` i8 is `acc[j] + sum_{k=4j}^{4j+3} a[k]*b[k]`; all
three sequences (S8-A, S8-X, S8-W) reduce all four products of each lane and add `acc`, so `a = b = 0` yields
exactly `acc`.

```text
S8-A  (AArch64 without +dotprod; t0..t7, r are early-clobber vector temps disjoint from acc, a, b)
  sxtl   t0.8h, a.8b          ; a[0..7]  -> i16
  sxtl2  t1.8h, a.16b         ; a[8..15] -> i16
  sxtl   t2.8h, b.8b
  sxtl2  t3.8h, b.16b
  smull  t4.4s, t0.4h, t2.4h  ; products k = 0..3   (exact in i32)
  smull2 t5.4s, t0.8h, t2.8h  ; k = 4..7
  smull  t6.4s, t1.4h, t3.4h  ; k = 8..11
  smull2 t7.4s, t1.8h, t3.8h  ; k = 12..15
  addp   t4.4s, t4.4s, t5.4s  ; stage 1: pairs (0,1) (2,3) (4,5) (6,7)
  addp   t6.4s, t6.4s, t7.4s  ; stage 1: pairs (8,9) (10,11) (12,13) (14,15)
  addp   r.4s,  t4.4s, t6.4s  ; stage 2: lanes (0..3) (4..7) (8..11) (12..15)
  add    dst.4s, acc.4s, r.4s ; accumulate; dst may share acc's register

S8-X  (x86-64 SSE2; t0..t3 are temps disjoint from acc, a, b)
  movdqa t0, a ; punpcklbw t0, t0 ; psraw t0, 8      ; a[0..7]  sign-extended to i16 (MIR 218, 220)
  movdqa t1, a ; punpckhbw t1, t1 ; psraw t1, 8      ; a[8..15]                       (MIR 219, 220)
  movdqa t2, b ; punpcklbw t2, t2 ; psraw t2, 8
  movdqa t3, b ; punpckhbw t3, t3 ; psraw t3, 8
  pmaddwd t0, t2                                    ; i32 lanes: pairs (0,1) (2,3) (4,5) (6,7)   (MIR 217)
  pmaddwd t1, t3                                    ; pairs (8,9) (10,11) (12,13) (14,15)
  movdqa t2, t0 ; shufps t2, t1, 0x88               ; [p0 p2 q0 q2]                              (MIR 221)
  shufps t0, t1, 0xDD                               ; [p1 p3 q1 q3]
  paddd  t0, t2                                     ; lanes (0..3) (4..7) (8..11) (12..15)
  paddd  t0, acc ; movdqa dst, t0                   ; accumulate

S8-W  (wasm32 SIMD128; locals al, ah, bl, bh, dl, dh, ev, od are v128)
  al = i16x8.extend_low_i8x16_s a   ; ah = i16x8.extend_high_i8x16_s a     ; a[0..7], a[8..15] -> i16
  bl = i16x8.extend_low_i8x16_s b   ; bh = i16x8.extend_high_i8x16_s b
  dl = i32x4.dot_i16x8_s al bl                      ; [p0 p1 p2 p3] = pair sums (0,1) (2,3) (4,5) (6,7)
  dh = i32x4.dot_i16x8_s ah bh                      ; [q0 q1 q2 q3] = pair sums (8,9) (10,11) (12,13) (14,15)
  ev = i8x16.shuffle 0 1 2 3 8 9 10 11 16 17 18 19 24 25 26 27 dl dh       ; [p0 p2 q0 q2] (even pair sums)
  od = i8x16.shuffle 4 5 6 7 12 13 14 15 20 21 22 23 28 29 30 31 dl dh     ; [p1 p3 q1 q3] (odd pair sums)
  dst = i32x4.add acc (i32x4.add ev od)             ; lanes (0..3) (4..7) (8..11) (12..15), then accumulate
```

In each `i8x16.shuffle` the 16 immediates index the 32 bytes of `dl` (0..15) followed by `dh` (16..31), so the even
mask takes 32-bit lanes 0 and 2 of each input and the odd mask lanes 1 and 3; writing the eight pair sums in order
as `s = [p0 p1 p2 p3 q0 q1 q2 q3]`, lane `j` of `ev + od` is exactly `s[2j] + s[2j+1]`, the four products
`4j..4j+3`. This is the same
regrouping as S8-X's `shufps 0x88` / `0xDD`. Every product of two sign-extended bytes and every pair sum fits in
`i32` exactly, the additions wrap modulo `2^32` like the definition, and `a = b = 0` yields `acc`.

The R2 `pshufd + paddd` x86-64 regrouping was incomplete (`pshufd` permutes one register and cannot combine the two
`pmaddwd` results); `shufps` with immediates `0x88` and `0xDD` performs the cross-register regrouping. `shufps` moves
32-bit lanes without interpreting them, so integer lanes are bit-exact.

**Feature gating.**

- `rt_has_f16c` (registered in `src/xa_air_rt_link.aln`) is set at startup only when CPUID.1:ECX has **AVX** (bit 28),
  **OSXSAVE** (bit 27) and **F16C** (bit 29), and `XGETBV(0)` reports XMM and YMM state enabled (`XCR0 & 6 = 6`), the
  same check as `rt_has_avx2_fma`. It is initialized on every startup path that initializes `rt_has_avx2_fma`
  (executable `_start`, `rt_lib_do_init` for `--lib`, and the JIT host's runtime), with a conservative default of 0.
  `ALIEN_FORCE_NO_FMA3=1` and `ALIEN_FORCE_NO_F16C=1` (test-only) force the fallback paths on capable hosts.
- AArch64 `+dotprod` (exposed as the compile-time CLI flag `--a64-dotprod` / `--no-a64-dotprod`) and `+fp16` (scalar half arithmetic, the 8.6 peephole) are compile-time features,
  **off by default on every target** in this wave; neither an Apple target string nor an Android API level is treated
  as a feature proof. `fcvtl`/`fcvtn` and scalar `fcvt` between half and single are ARMv8.0 baseline and need no
  feature. Half conversions run under the pinned `FPCR.AHP = 0`, `FZ16 = 0`, `FZ = 0`, RN environment above; the
  runtime never writes FPCR, and the startup self-test of 8.7 detects a host or foreign caller that left `AHP` or
  `FZ16` set.
- `rt_has_f16c` detection is added to `m4b_detect_cpu_features` (`src/xa_comp_mod_tramp.aln:266`), its data word to
  `xa-air-m4b-rt-data` (`src/xa_comp_mod_mir.aln:883`), its name to the x86-64 MIR verifier's RIP-relative
  feature-flag allowlist `xav-amir-rrip-raw-lbl-p` (`tools/ir_verify/xa_irv_mir.aln:48`; a negative checks that a
  RIP-relative read of an unlisted `rt_has_*` word is still rejected), and the GAS printer and name table of `src/xa_ir_asm.aln`
  learn MIR `215..226`. W13-D enumerates at track start every caller of `m4b_detect_cpu_features` (the executable
  `_start` path at `src/xa_comp_mod_tramp.aln:159` and every `--lib` and JIT host initialization that sets
  `rt_has_avx2_fma`) and adds a forced-off test per path.

### 8.4 Vectorizer recognition

- **FMA maps** (family 3 and SLP): a scalar `l.fma` with loads and invariants as operands becomes `v.fma` lane for lane,
  operand order preserved. Loop-carried FMA recurrences follow the reduction rule of 8.2.
- **Int8 / int16 dot** (family 4 / family 4b in `src/xa_air_opt_loop_vec_u8.aln`): an `i64`/`val`-accumulated signed-byte
  (`(b ^ 128) - 128`, `l.sext`, `(b << 56) >> 56`) or masked-u7 (`b & m`, `0 <= m <= 127`) dot over unit-stride or
  invariant-offset `u8-vec` loads becomes 16-wide `v.sdot` behind an explicit preheader trip-count guard (`tc <= 524,272`
  bytes = `32,767` vector iterations, bounding every `i32` lane by `2,147,418,112 < 2^31` so `v.sdot` never wraps) with
  `i64` horizontal reduction into `acc0` and scalar remainder fallback; longer trips and unproved patterns stay scalar.
- **FP16 conversion maps**: `(l.f16.narrow (expr of l.f16.widen loads))` loops become the vector form, 8 lanes per
  step, with the scalar loop as remainder.
- Writability, disjointness, sandbox and ACR rules are the existing ones of AIR 10.

### 8.5 Builtins and tools

- Builtins `f64-fma`, `f32-fma`, `f16-bits->f32`, `f32->f16-bits` (pure, `--caps none`) follow the full first-class
  registration path: names in `src/xa_comp_mac.aln` (arity, `rt_b_*`, `rt_clo_*`) and `src/xa_comp_word.aln`, AIR-H
  map in `src/xa_air_lower.aln` (W13-0), H2L inline lowering in `src/xa_air_lower_h2l_ops.aln`, `rt_b_*` / `rt_clo_*`
  routines in `src/xa_air_rt_w1_num.aln`, closure registration in the second half of `xa-air-rt-bclo-table`, and both
  evaluators (`tools/air_eval/xa_air_eval_builtins.aln`, `tools/eval/xa_eval_builtins.aln`).
- `alien-eval` and `alien-air-eval` implement the five ops and the builtins with the same soft-FMA and integer FP16 code
  and the `wasm32` NaN table, so the differential fuzzer compares NaN-ness for FMA and bits for everything else.
- `alien-render`: Rust `f64::mul_add`, C++ `std::fma`, Go `math.FMA`, Python `math.fma` (3.13+); TypeScript gets the
  exact soft routine as a helper. `alien-verify` / `alien-lean` fail closed on the float builtins.

### 8.6 AArch64 FEAT_FP16 peephole

With `+fp16` (opt-in), the peephole rewrites `fcvtl x2 -> fadd/fsub/fmul/fdiv .4s x2 -> fcvtn x2` chains whose
intermediate `f32` values have no other use into one `.8h` op, bit-identical by 8.2 except NaN payloads; the
`v.f16.narrow` canonicalization is kept after the native op, so NaN results stay `0x7e00`.

### 8.7 Tests and gates

- **FP16**: all 65,536 binary16 patterns through `widen` alone (bits compared against an integer reference, so NaN
  payload errors are not hidden by the round trip) and through `widen` then `narrow`; `narrow` over every binary32
  boundary class plus 10^7 random patterns; the 2^32 sweep as an optional slow test; on every target and both
  evaluators, with and without forced no-F16C.
- **`v.sdot`**: each lowering tested as a complete computation (signed lanes and accumulator together): all 65,536
  `i8 x i8` pairs in every lane position, i16 extremes including the `(-32768)*(-32768)*2 = 2^31` wrap, accumulator
  wrap, `a = b = 0` with a nonzero `acc` (result equals `acc`) and with `dst` tied to `acc`, a lane pattern that is
  wrong under a one-stage reduction (`a[k] = 1` only for `k = 4j+2`), a pattern that is wrong if a shuffle mask is
  applied to one input only (`a[k] = 1` only for `k in {2, 3, 10, 11}`), 10^7 random. **S8-W masks**: a pure
  exchange of the even and odd masks is semantically equivalent (`ev + od` is commutative), so no value test can
  detect it and none is claimed; the encoded bytes of both `i8x16.shuffle` immediates are checked exactly against
  `0 1 2 3 8 9 10 11 16 17 18 19 24 25 26 27` and `4 5 6 7 12 13 14 15 20 21 22 23 28 29 30 31`. A mask that permutes
  lanes (for example `[p0 q0 p2 q2]` or `[p2 p0 q2 q0]` instead of `[p0 p2 q0 q2]`) is caught by an asymmetric
  vector: `b[k] = 1`, `a[k] = k + 1` (distinct pair sums in every lane) with `acc = 0`, checked lane by lane and
  through the lane-indexed weighted sum `sum_j (j + 1) * dst[j]`, which changes under any lane permutation;
  S8-A runs under `qemu-aarch64 -cpu cortex-a53` (no `dotprod`), S8-X on every x86-64 host, and S8-W under `node`
  (`[SKIP]` without it).
- **FMA**: `fmsub(2, 3, 10) = 4` for `f64` and `f32`, scalar and vector, hardware and soft; the 8.2 binary32
  counterexample; NaN-sign vectors for `l.fmsub` with a NaN in each of `a`, `b`, `c` (both signs, signaling and
  quiet) against each target's table, including the AArch64 `FPNeg`-of-`Dn` row and the x86-64 kept-sign row; a
  binary32 soft FMA run with `MXCSR.RC` set to round-toward-zero and `FTZ = 1` (integer-only routines give the same
  bits); published hard cases (double-rounding traps, exact cancellation, signed
  zeros, subnormal results, overflow); every NaN combination of `a`, `b`, `c` (signaling and quiet, both signs) against
  the per-target table and against hardware where present; 10^7 random triples soft vs hardware (`[SKIP]` without FMA3
  or an AArch64 host); forced fallback on FMA3 hosts.
- **Encoders**: exact-byte fixtures for every new x86-64 MIR opcode `215..226` (`vfnmadd231sd/ss`, `pmaddwd`,
  `punpcklbw/hbw`, `psraw` imm, `shufps` imm, `packssdw`, `cmpps` imm, `pandn`, `vcvtph2ps`, `vcvtps2ph` imm) including
  `xmm8..xmm15` REX.R/REX.B, VEX.R/VEX.B and `vvvv` extended registers, added to `xa_irv_encoder.aln` fixtures and the
  `elf_vs_gas` corpus (`[SKIP]` without `as`/`objdump`), plus a negative that MIR numbers `208`/`209` are not reused;
  exact-byte AArch64 fixtures for `sdot`, `sxtl/sxtl2`, `smull/smull2` (`.4s` and `.8h`), `addp .4s`, `fcvtl/l2`,
  `fcvtn/n2`, scalar `fcvt`, `fmadd s` and `fmsub s/d`,
  cross-checked with `llvm-mc` or GNU `as` for AArch64 when present (`[SKIP]` otherwise); WASM modules containing every
  new lowering validated with `wasm-tools validate` and executed under `node` (`[SKIP]` without them), plus the native
  `wasm32` E2E tests.
- **Verifier tables**: effect and operand tables for the five ops in `xa-air-verify-mod`, the GAS printer and
  `alien-ir-verify` (`xa_irv_air.aln`, x86-64 and AArch64), each with a negative (wrong lane type, wrong arity); a
  `vfmadd*` / `vcvtps2ph` not dominated by its feature test (rejected by `xa_irv_core.aln`); an unmarked `l.fma`
  reaching x86-64 isel (internal error); `(fma3)` / `(f16c)` in parsed input (parse error).
- **Legalization scope**: integer-lane `v.fma` and 32-byte FP `v.fma` compile byte-identically to the wave base, in
  particular every `*_avx` kernel (`rt_pal_f64_dot_avx`, `rt_pal_f64_dot_norm_avx`, the `rt_w1x_*_avx` family), which
  receives `(fpre avx2-fma)` from the interprocedural rule and whose shard bytes outside the precondition records are
  unchanged; negatives: a 32-byte FP `v.fma` in a function with one caller that skips the test (internal error), a
  member whose address is taken (internal error), a user-module `call.rt` to a member outside a test region
  (rejected), `(fpre avx2-fma)` in parsed input (parse error) and forged in a MIR dump (rejected by
  `xa_irv_core.aln`); **whole-runtime handoff**: the generator and the live path legalize `rt_pal_f64_dot_avx`
  one routine at a time with the memoized whole-runtime table (its bytes are identical on both paths), a shard whose
  `(fpre ...)` record set differs from `xa-air-rt-fpre-table` fails `make templates-check`; **closed entry set**: a
  dump whose `rt-air-v1` section omits the caller `rt_ffi_f64_dot_ptr_u` (closure mismatch), a dump in which a
  runtime routine calls a member outside a test region, and a dump in which a member is listed as exported (each
  rejected by `xa_irv_core.aln`); an ordinary user-module dump whose user code calls `rt_ffi_f64_dot_ptr_u` with no
  `rt-air-v1` section (rejected: mandatory evidence missing); a dump that keeps every routine name but drops one
  call edge from a routine's AIR-L body only (rejected: AIR, machine and recorded edges differ), and one that edits
  the AIR-L body and the machine code of `rt_ffi_f64_dot_ptr_u` consistently to remove the `rt_has_avx2_fma` test
  (rejected: the bytes differ from the linked image); the same valid dump without `--image` (fails closed); a
  positive user program that reaches `rt_pal_f64_dot_avx` through `rt_ffi_f64_dot_ptr_u`, verified with its image,
  whose user functions, `rt` routines and `_start` / trampoline stubs tile the whole code interval `[192, text_end)` of the executable segment; **full-image
  tiling** negatives (each rejected): an image with one extra executable range covered by no record (an
  uninspected routine that calls a member without a test), a dump that omits the `_start` stub or one trampoline
  stub, a stub with an unknown name, a `_start` that is not at `e_entry`, a dump whose `roots` omit a core root of
  `xa-air-rt-shake-core-roots` together with that routine's `rt` record, a trampoline stub forged to call a member
  outside a test region, a data word holding a member's address with no `drefs` entry (found by the
  data-word scan), a jump-table or closure-table word pointing into a non-member runtime routine that is omitted
  from `drefs` together with that routine's `rt` record (rejected: `drefs != S`, and the scan-rooted routine has no
  record), a `drefs` entry with no matching data word, a header-prefix byte changed (`e_phoff` or the padding), a
  data word pointing into the header prefix, a `call` emitted into the header prefix's address range, an image in
  the 3-PHDR note layout (fails closed), and a machine edge to `rt_div_zero` in a function with no divide op, or an
  `l.sdiv` whose `rt_div_zero` edge is missing from the recorded `edges` (rejected: backend-synthesized edge
  mismatch); the positive above also asserts that the 192-byte header prefix is validated and not tiled and that
  its `l.sdiv` / `l.alloc` synthesized edges match; **linked-image layout**: a positive production-linked
  executable (`xa-stream-finish-elf-parts`) with a nonempty BSS tail (runtime `zero-bytes` buffers and a user BSS,
  so the RW `p_memsz > p_filesz`) whose `p_filesz` is **not** a multiple of 8 (a final odd-length string in the
  data payload), accepted by `xav-elf-image-layout`, with its rebuilt 192-byte header prefix carrying the exact
  parsed `p_filesz` / `p_memsz`, its last partial data word excluded from `S`, and the same image still rejected
  by the unchanged packed binder `xav-elf-packed-layout`; negatives (each independently invalid, never an in-range
  header edit that the parser would read back and rebuild identically): an RW `p_memsz < p_filesz` and an RX
  `p_memsz != p_filesz` (rejected by `xav-elf-image-layout`), a tampered header field outside the parsed sizes
  (`e_phoff`, an RW `p_flags` or `p_vaddr`, or a nonzero padding byte; rejected by the layout checks or, failing those,
  because the header prefix differs from the canonical rebuilt one), an RX `p_filesz = p_memsz` enlarged by 16 bytes within the same page, so the RX segment
  carries the writer's zero padding past the last tiled item (rejected: the added executable bytes lie outside every
  tiled item and are no alignment padding), and trailing file bytes after
  `data_off + p_filesz` (rejected: file length); **jump-table binding**: a dense `switch` whose table is
  verified slot for slot against its indirect jump (positive), and the same image with two slots swapped, one slot
  retargeted to another block of the same function and the table base shifted by 8 (each rejected by the ordered
  binding), plus three separate single-fault negatives: (a) an **image-only slot mutation**, the original manifest
  and `drefs` kept and one slot word of the image rewritten to another block's address (rejected by the ordered
  manifest byte check; the changed word also makes `drefs != S`); (b) a **`drefs`-only omission**, the original
  image bytes and manifest kept and one slot's entry dropped from `drefs` (the binding passes; rejected by `drefs =
  S`); (c) a **bounds negative**, the manifest shortened from `N` to `N - 1` slots with image and `drefs`
  unchanged (its dropped last slot repeats the target label of an earlier slot, so every `xjta_*` / `xjtd_*` label
  stays claimed), on a dispatch through the general `xa-be-x64-emit-switch-jtbl-tmp` path or an unmasked
  direct-register one, whose emitted `cmp idx, N; jae` guard proves the bound `N > N - 1` (never a masked
  direct-register dispatch, where `xa-be-x64-switch-masked-p`, `src/xa_be_x64_term.aln:655`, omits the guard and
  the mask's smaller bound could fit the shortened span); the binding and `S` pass, and it is rejected by
  `xav-amir-jtbl-bounds-err`; a table whose manifest repeats a target block (positive: bound slot for slot,
  duplicates included, though the successor map deduplicates), two adjacent tables with the second starting at
  `base + 8*N` (positive: each word bound by its own manifest), and a code-address word appended at `base + 8*N`
  outside every bound extent with `drefs` unchanged (rejected: `drefs != S`);
  **runtime tail call (target relation)**: the production-pipeline `rt_str_range_to_sym` fixture of 8.2 (positive: `Targets(M(f)) = Targets(A(f))` holds
  `rt_str_range_to_sym`, the recorded `edges` equal `M(f)` with `(tail rt_str_range_to_sym)`, and
  `rt_str_range_to_sym` is not in `P'`), with positive variants the relation must keep accepting: a **return-suffix
  copy** (`xa-be-x64-dup-ret-jumps` copies a shared `Bret` into both arms and `xa-be-x64-rt-tailcall` rewrites only
  the copy preceded by `call F`), the same with the rewritten arm laid out as fallthrough so its block label is
  dropped, a **shrink-wrap mini-frame** (an `rt_`-named `noguard` routine whose `.Lswm_` copy re-emits a checked
  fast `call` of an `RtSv` routine), a non-tail call whose result is used before the return (no rewrite, `(call
  ...)` in `M(f)`), and an explicit unguarded `tailcall.rt rt_str_range_to_sym` beside a rewritten call; and its
  tampered forms, each with `MACH-INSTS` and the image edited together: the final `jmp rt_str_range_to_sym`
  retargeted to a runtime routine `X` that `A(f)` does not name, with `(tail X)` also written into `edges`
  (rejected by T1: undocumented callee), the recorded `edges` keeping the stale `(call rt_str_range_to_sym)`
  where `M(f)` has `(tail rt_str_range_to_sym)` (rejected by T3), and the recorded `edges` omitting the tail edge
  (rejected by T3); plus one **documented-scope** fixture pinning the 8.2 scope statement: on a framed function
  with a directly returned `call.rt rt_str_range_to_sym` on one arm and an ordinary return on the other, the
  rewrite moved to the other arm, a non-tail `call rt_str_range_to_sym` deleted and every block label renamed,
  with `edges` edited to `M(f)`, is **accepted** by this verifier (target sets equal, `rt_str_range_to_sym` not in
  `P'`, no path into `P'` changed), and the test asserts that acceptance, so the suite fails if the claim and the
  rule ever diverge; **machine guard and `P'`**, around `K = rt_pal_f64_dot_avx` (in `P'`) and its guarded caller
  `rt_ffi_f64_dot_ptr_u`, each negative with `MACH-INSTS`, the image and `edges` edited consistently (so T3
  holds) and `K` added to the AIR-L of the edited function where T1 needs it, so only the guard rules decide:
  the honest image (positive: `K` in `P'`, its `tail K` from `rt_ffi_f64_dot_ptr_u` guarded, no root in `P'`), a
  legalized `l.fma` whose flag is loaded once into a register, spilled and reloaded before its `jcc` (positive:
  the reload's reaching definition is `mov r, [rip + rt_has_avx2_fma]`); (e) an **unguarded `jmp K`** inserted in
  `rt_ffi_f64_dot_ptr_u` before its flag test (rejected: the item joins `P'` without `(fpre avx2-fma)`, rule (c),
  and its user caller joins `P'`, rule (a)); (f) an **unguarded branch beside a guarded one**, a function whose
  flag-true arm calls `K` and whose other arm also calls `K`, the arms then merging (rejected: the second call
  point has a CFG path that avoids every feature-true edge, although the first is guarded); (g) **label
  immunity**, form (e) with every block label renamed to a fresh non-block label and a fake `(0 ".Lsw_fake")` inserted directly before the unguarded `jmp K`, zero image bytes changed (rejected
  exactly as (e), with the same `M`, entry nodes, guarded points and `P'` asserted equal to (e)'s); (h) **guard
  forgery**, the `cmp` before the `jcc` retargeted in `MACH-INSTS` and the image to `rt_has_sha_ni` (another
  word the detection routine writes) with the dump's label table renaming that word `rt_has_avx2_fma` (rejected:
  the guard's resolved address differs from the address the canonical AVX2+FMA store writes, so there is no
  guard), and a RIP-relative store to `rt_has_avx2_fma` inserted in a user function (rejected: flag written outside
  the detection table); (i) **mid-routine entry**, a `call` to an interior offset of `rt_ffi_f64_dot_ptr_u` past
  its flag test (rejected: transfer target is not the item's `start`), and a closure-table data word naming that
  offset (rejected: the offset becomes an entry node, the guarded `tail K` is no longer guarded, the item joins
  `P'` without `(fpre avx2-fma)`); (j) an **undocumented callee** `X`, not in `Targets(A(f))`, injected as a `call
  X` into a function's machine code, the image and `edges` (rejected by T1); (k) **tampered `edges`**, one edge
  present in `M(f)` omitted, and a stale `(call F)` kept where `M(f)` has `(tail F)` (each rejected by T3); (l) an
  **unmarked member**, `(fpre avx2-fma)` removed from `K`'s AIR-L with `AIR-SHA` recomputed (rejected by (c)); and
  (m) an `RtSv` routine given an unguarded `vfmadd231pd ymm` and a forged `(fpre avx2-fma)` (rejected by (d): `P'`
  meets `RtSv`); (n) **detector branch tamper**, one internal `jcc` displacement of `m4b_detect_cpu_features`
  rewritten in `MACH-INSTS` and the image to jump from its first CPUID check straight to the `rt_has_avx2_fma`
  set-to-1 block, every opcode and the instruction sequence unchanged (rejected: the displacement differs from its
  pinned canonical value); (o) **detector interior entry**, a closure-table data word added to `S` and `drefs`
  naming the offset of that set-to-1 block inside `m4b_detect_cpu_features` (rejected: a data word targets a
  nonzero detector offset), and its RIP-relative `lea` variant in a user function (rejected the same way); the
  **honest-detector positive** beside (n) and (o), the unmodified canonical `m4b_detect_cpu_features` (with the
  W13-D F16C block) reached by the canonical `call` of `_start` (accepted: its own intra-item `jcc` to
  `.Lm4b_cpu_done` and to `.Lm4b_cpu_chk_shani` and every other pinned internal edge are exempt from the offset-0
  rule, the only incoming references are the `_start` `call` and nothing else, and the test asserts both flag
  addresses are bound from its set-to-1 stores); (p) **flag address take**, a user function given `lea rax, [rip +
  rt_has_avx2_fma]` followed by `mov qword [rax], 1` with `MACH-INSTS`, the image and `edges` edited consistently
  and no RIP-relative store to the word anywhere (rejected: a RIP-relative `lea` outside the read forms resolves
  into `[G, G + 8)`), its **immediate variant** `mov eax, G` (the 5-byte zero-extending `mov-ri` that
  `xa-movri-size` selects for a `u32` value) followed by `mov qword [rax], 1` on the standard `vbase = 0x400000`
  live image (rejected: an immediate-load `mov` loads a value in `[G, G + 8)`), with the 10-byte `mov rax, imm64`
  form specified as a **verifier unit test** rather than a patched live image (on a `0x400000` image the trusted
  encoder emits the short form for the same low `G`, so hand-patched `movabs` bytes would fail re-encoding first,
  `src/xa_ir_asm_enc.aln:841`): the unit test drives the immediate check on a synthetic layout with `vbase >=
  2^32`, so `G` fits neither `u32` nor `i32`, `xa-movri-size` legitimately selects the 10-byte `movabs`, the
  trusted re-encoding of the item reproduces its bytes and passes, and only then the flag check rejects the
  `imm64` in `[G, G + 8)`; a **`push-i` variant** `push G` (the 5-byte `0x68 imm32`, sign-extended) then `pop
  rax; mov qword [rax], 1` on the live image and an **ALU variant** `cmp rax, G` (sign-extended `imm32`) whose
  only effect is naming `G` (each rejected: an effective immediate lies in `[G, G + 8)`), and its data-word
  variant, an 8-byte word of the RW data segment holding `rt_has_f16c`'s address (rejected: a data word resolves
  into the flag word), plus the compile-time negatives that an `l.sym.addr` of `rt_has_avx2_fma` whose result, or
  whose `l.i64.to.ptr` cast's result, has any use other than the cast and an offset-0 `i64` `l.load` (a
  `store i64` through the cast, an offset-8 load, and the `l.sym.addr` result passed to `+`) is refused by the
  `l.sym.addr` lowering; (q) the **non-tail self-recursion positive**, a framed user function `fib`-shaped `f` whose two
  non-tail `call f` sites are lowered to `call start(f)` and whose tail-position self call becomes an AIR `jump` to
  its self-target block (accepted: `(call f)` is in both `A(f)` and `M(f)`, the back-edge `jmp` is an intra-item
  successor on the machine side and no edge on the AIR side, so T1 to T3 hold), with a variant whose residual
  unguarded `tailcall f` is realized as `jmp start(f)` (accepted: its `(tail f)` is removed by its row and the
  `jmp` is intra-item), a runtime-routine variant whose unguarded fixed-arity self `tailcall.rt` is realized as
  `jmp start(f)` (accepted the same way), and a negative where a `call` aimed at a nonzero offset of `f` is injected
  (rejected); (r) **flag storage aliasing**, the detector's `rt_has_avx2_fma` set-to-1 and zero-store `disp32`
  fields (with `MACH-INSTS`, the image, the dump's label table and `data-objs` edited to match) aimed at the first
  slot word `rt_mmap_tab + 8` of the BSS mmap slot table (rejected: `[G, G + 8)` is not file-backed and is no
  flag entry's `BASE`), the same aimed at the zero interior word `m4b_bench_ts0 + 8` of a file-backed 16-byte
  object (rejected: `G` is not the `BASE` of a dedicated 8-byte flag entry, and with a forged `data-objs` that
  splits `m4b_bench_ts0` to make it one, rejected because `data-objs` differs from the verifier's derived layout),
  and a forged `data-objs` whose `rt_has_avx2_fma` entry has `SIZE` 16 so that it overlaps `rt_has_sha_ni`
  (rejected by the derived-layout equality and by disjointness); the **relocated-BSS reference positive**, an
  honest program calling `fd-mmap-ro` so that the image links `rt_b_fd_mmap_ro`, `rt_w1u_slot_addr` and
  `rt_w1u_unlock`, whose `(sym-addr "rt_mmap_tab")` (`src/xa_air_rt_w1_uring.aln:29`, `:35`) lowers to `lea r,
  [rip + rt_mmap_tab]` (accepted: the derived `data-objs` holds the entry `(rt_mmap_tab BASE 8208)` with `BASE =
  data_vaddr + rt-bss-base + off` in the BSS tail, bound after the user BSS, the `lea` resolves exactly to that
  `BASE`, the `+ 8` and slot offsets are register arithmetic under the trust boundary, and the test asserts the
  entry is present and disjoint from both flag entries), with its negative, the same image with the
  `rt_mmap_tab` entry deleted from the dumped `data-objs` (rejected solely because `data-objs` differs from the
  derived list; no secondary `lea` rejection is claimed, since `rt_mmap_tab` immediately follows `rt_proc_tab`, so
  its `BASE` is the one-past-end address of `rt_proc_tab` that 8.2 permits); (s) **unconditional fold positive**,
  `rt_ffi_f64_dot_ptr_u` (`src/xa_air_rt_pal_ffi.aln:1441`, two flag reads) compiled with the optional
  `lea-rip + mov-rm -> mov-rrip` peephole (`src/xa_be_x64_peep.aln:778`) disabled by a test-only switch, both with
  its two `l.sym.addr` / `l.i64.to.ptr` / `l.load` chains as emitted and with them CSE'd to one shared
  `l.sym.addr` (accepted: the final instruction vector reads the flag only through `mov r, [rip +
  rt_has_avx2_fma]`, it contains no `lea` of the flag, and the image passes the exclusive-write and data-reference
  checks); and the **non-FMA AVX2 positives**, an image whose user code reaches `rt_w1x_f64_add_avx` through its existing
  `rt_has_avx2_fma` dispatch and one that reaches `rt_aead_chacha20_avx2` under `rt_w1d_aead_hw_flags` (accepted:
  their `vaddpd` / `vpxor` `ymm` instructions seed no `P0`, neither routine nor any caller is in `P'`, and the test
  asserts `P0` and `P'` empty of both); **masked jump-table truncation**: a masked direct-register dispatch
  whose proven bound is `B < N`, whose manifest **repeats target labels across slots** so that slots `0` to
  `B - 2` already name every `xjta_*` / `xjtd_*` target label of the function (each label stays claimed by a
  retained slot under both truncations, so `xav-amir-check-unclaimed-jtbl-lbls`,
  `tools/ir_verify/xa_irv_mir_step.aln:1886`, and the successor map pass and the bounds check is the only
  variable), its manifest shortened to `N' = B` with the retained slots, image and `drefs` unchanged (positive, as
  8.2 states), and shortened to `N' = B - 1` (rejected by `xav-amir-jtbl-bounds-err` alone);
  **edge add and remove**: an
  `unreachable` whose `rt_err_type` call is missing from the recorded `edges`, an `h.catch-ret`
  with 2 values whose `cjmp rt_unwind_return` or `call rt_arena_unwind_to` is omitted, a function with an inlined
  one-destination `call.rt rt_w1d_in_nursery` whose recorded `edges` still contain the `call`, and the same
  `call.rt` with two destinations recorded as inlined, a mixed-site function (one inlined one-destination and one
  called two-destination `call.rt rt_w1d_in_nursery`) whose recorded `edges` drop `(call rt_w1d_in_nursery)`, and a
  framed sandboxed loop-header function whose cold `call rt_sandbox_fuel_err` is omitted from `edges`, plus a frame
  above `i32` whose `tail rt_sb_stack_err` is omitted from `edges` (each edits only the recorded `edges`, with AIR-L
  and machine code unchanged, so T1 and T2 still hold and each is rejected by T3, recorded `edges != M(f)`;
  their honest forms are positives), and a machine-side counterpart, the `unreachable`'s
  `call rt_err_type` replaced by `int3` in both `MACH-INSTS` and the image with `edges` edited to match (rejected
  by T2: the only machine edge to a callee of `A(f)` is gone), plus the positive selftest
  `tests/compiler/w13_x64_edge_table_test.aln` over every dispatcher arm and the static `"rt_` literal scan; an
  8-byte `(vec f32 2)`
  `v.fma` is scalarized and correctly fused under forced no-FMA3.
- **Shaking and templates**: the selftest of 8.2 (helper in the shaken set and template dependency list for every
  row); a `--lib` and an executable build that use `f64-fma` only through a runtime routine link and run under
  `ALIEN_FORCE_NO_FMA3=1`.
- **FP16 environment**: a startup self-test converts `0x0001`, `0x03ff`, `0x7c00` and `0x7e00` through `fcvtl` and
  `fcvtn` (and `vcvtph2ps` / `vcvtps2ph` on F16C hosts) and compares bits, which fails if `AHP` or `FZ16` were set.
- **Parity**: default builds produce byte-identical outputs on the float corpus on FMA3 and AArch64 hosts before and
  after W13-D; `--fp-contract=fast` gives `-O1 == -O2`.
- **Performance** (native hosts, `[SKIP]` otherwise): int8 GEMV `>= 2x` over scalar on AArch64 with `+dotprod`, `>= 1.5x`
  on x86-64 SSE2; FP16 bulk conversion `>= 4x` over the `lib/ml` path; no regression on `bench/mini_alien.*`.

---

## 9. Track W14-A: Parallel O2 and Frontend Hot Path

No AIR opcode; `+50` AIR LOC.

### 9.1 Parallel finish threshold

- `xa-air-m4b-o2-inline-single-pass`: the threshold `128` becomes `64`. Chunk count still comes from
  `xa-air-choose-nchunks (n unified-jit-p)`, which depends on the function count and the unified-JIT mode, never on the
  number of cores or workers.

### 9.2 Work-balanced H/L buckets and determinism

- `xa-air-opt-hl-split-loop` is replaced by LPT over AIR-H instruction counts (`xa-air-lpt-partition`), tasks
  `(index . fn)`, ties by index; `xa-air-opt-hl-merge-loop` restores module order by index, so later stages see the
  same function list.
- **Worker control.** W14-A adds `ALIEN_PAR_WORKERS=N`, read once when the `pmap-vec` pool initializes
  (`src/xa_air_rt_w2_par_pool.aln`), which caps the compiler process's workers independently of `ALIEN_TEST_JOBS`.
- **Determinism gate (BT-3)**: build the corpus with `ALIEN_PAR_WORKERS=1`, 2 and 8, twice each, in both unified-JIT
  modes. Compare (a) the set of symbol names, (b) the mapping from every PC to its owning function name (from `BTBL`
  and `.symtab`), and (c) object bytes. Raw `BTBL` addresses are compared only between builds with identical layout.

### 9.3 IPA return-SROA cap

- The block cap (exported, visible callee with more than 90 blocks is not cloned) is placed in the ret-SROA candidate
  predicate inside `xa-air-ipa-ret-sroa`, **not** in the shared `xa-air-ipa-callee-ok-p`, so HOF specialization and
  other callers are unaffected. `entry` callees are already rejected by the shared forbidden-attribute predicate.
- Gate: a fixture first demonstrates an eligible visible callee that ret-SROA clones today; then compile time of the
  affected modules drops, `.text` does not grow, and the `p12` IPA fixture runtime is unchanged.

### 9.4 Frontend hot path

- `--time-phases` prints one line per phase to stderr (`reader`, `macro`, `types`, `caps`, `uniq`, `o2-ast`, `lower`,
  `air-h`, `h2l`, `air-l`, `codegen`, `stream`, `xao`) with wall milliseconds from a monotonic clock. `codegen` is one
  call of `xa-be-*-compile-fn-*`, which performs instruction selection, RA and emission together on every path, so
  no path can split it; `stream` is the peephole, quote rewrite and streaming of `xa-par-stream-fn`. Timer hooks live in
  `src/xa_comp_mod_mprelude.aln` (frontend and AIR phases), `src/xa_comp_mod_m4b.aln` (fused worker phases, `codegen`, `stream`), `src/xa_comp_mod_xao.aln`
  (XAO), and the CLI and daemon request paths (`tools/alien_cli/xa_cli_compile.aln`,
  `tools/alien_cli/xa_cli_daemon_jit.aln`). The flag never changes output bytes.
- **Wall versus summed worker time.** Each line has two columns. `wall` is coordinator-thread elapsed time between the
  phase's start and end barriers; it is defined only for phases that run as a separate stage. `sum` is the sum over
  all workers of the per-function monotonic intervals measured around each phase call inside the worker. The x86-64
  fused workers have two shapes (Section 1.6): for chunks of at most 32 functions, `xa-air-m4b-par-fused-lower-loop`
  (`src/xa_comp_mod_m4b.aln:580`) measures `air-h`, `h2l` and `air-l`, and the separate
  `xa-air-m4b-par-fused-be-loop` (`:606`) measures `codegen` and `stream`; for larger chunks
  `xa-air-m4b-par-fused-stream-loop` (`:626`) measures all five around the same calls. Those five lines report
  `sum` only and `wall = -`, and one extra line `fused` reports the wall time of the whole parallel region plus its
  worker count and chunk count. The AArch64 fused chunks (`src/xa_be_a64_api_b.aln`) are not instrumented per phase
  in this wave; the W14-0 region hook gives them the `fused` line only. A sequential build reports `wall = sum`. Per-function intervals are accumulated in worker-local
  counters and merged once at the join, so timing adds no shared writes.
- **Path assertion.** `--time-phases` also prints `o2-path=inline|plan inline-plan=<n> o2-finish=par|seq
  chunks=<n> jit=<0|1>`. `o2-path=inline` means the nonempty-inline-plan branch of
  `xa-compile-air-m4b-cmod-elf-chk` (`src/xa_comp_mod_m4b.aln:2330`) reached `xa-air-m4b-o2-inline-single-pass`, the
  only path whose threshold changes; with an empty plan the other branch already goes parallel at 64. `jit` is
  `pre-jit-p`, the compiled program's own need for the unified JIT runtime (Section 1.6), not the compiler's AOT or
  daemon mode. The gate fixture (`tests/compiler/w14a_par_finish_test.aln`) is built with private inline candidates
  and asserts `o2-path=inline` with `inline-plan >= 1` on **both** revisions (wave base and track head), then
  `o2-finish=par` at 64 and 127 remaining functions and `o2-finish=seq` at 63 on the track head (`seq` at 64 and 127
  on the wave base), for `jit=0` (a program with no JIT host entry point, JIT builtin or full-runtime closure
  reference) and `jit=1` (the same program plus one unshadowed JIT builtin call that `xa-air-m4b-pre-jit-p` detects), each compiled both by `cmod` AOT and through
  the daemon, so a measured speedup is attributed to the threshold change only when the path actually switched.
- Method: profile `lib/fvm_euler1d.aln` (baseline re-measured at track start, macro cache warm, cold reported
  separately) and fix the top costs: build-once maps instead of repeated list scans, memoized per-definition type
  environments, fewer string-keyed lookups in unification, skipping caps rescans of unchanged imports.
- **Memoization keys** include the module identity, the semantic-options fingerprint, the definition and the type
  environment generation; a memo hit never changes which error is reported first (error precedence is preserved and
  tested with multi-error fixtures). Diagnostics stay byte-identical (`tests/regress`).
- Gates: frontend (`reader` through `uniq`) on `fvm_euler1d` `<= 150 ms` milestone, `<= 50 ms` target, both as
  measured results (cold and warm) before any claim; whole-repo `make test` compile time not slower; `-O2` wall time
  (the `fused` wall line plus sequential phases) `>= 15%` lower on modules with 64 to 127 functions, in each mode in
  which the path assertion shows the switch.

---

## 10. Track W14-B: Shared Cold Trap Pads

No AIR opcode; `+142` AIR LOC.

### 10.1 Intra-function trap merge (all targets)

`xa-air-opt-trap-merge-fn` (`src/xa_air_opt_pwf.aln`) runs at a real pass boundary: the last step of `xa-air-opt-l-fn`
(`src/xa_air_opt_airl_b.aln`), after `xa-air-opt-pwf-fn` on the final CFG, at `-O1` and `-O2`, skipped in sandbox
compiles. Two `cold` blocks ending in `trap KIND args` merge when they have the same kind, no block parameters, no
instructions other than pure constants feeding the trap arguments, identical argument operands, the same `(src ID)` row
under `-g` (BT-4, so debug rows are preserved), and neither is a `handler` block, a target of an abnormal (catch) edge
or address-taken. Predecessor edges, including `switch` table entries, retarget to the survivor. Traps are never
reordered (AIR 5.4). On `wasm32` the merged block is an ordinary multi-predecessor block handled by the backend's
existing structured CFG lowering; no `br_if` placement is assumed.

### 10.2 Frameless trap pads (x86-64 SysV and AArch64; not Win64)

Win64 keeps today's inline trap framing, because its frames are described by SEH unwind codes.

**Eligibility** per site: the function is frameless and the site's machine state equals the function's entry state (no
push, no `sp` adjustment, return address at `[rsp]` / in `x30`); the trap kind is in the audited pad whitelist (the
`rt_err_*` kinds whose arguments are already in their registers; `rt_prim_oob`, `rt_prim_oob_val`, `rt_div_zero`,
`rt_sb_stack_err`, `rt_sandbox_fuel_err`, `rt_fatal_str`, `rt_gc_oom` and `rt_b_error` stay inline until each is audited
individually); on AArch64 `x8` is dead at the site and `x30` still holds its entry value (so the caller-side
`mov x8, x30` transfers the return address into `G`). Everything else keeps the inline sequence.

**Pad ABI.**

```text
x86-64 site in frameless F:   call xa_xpad_<chunk>_<K> ; ud2      (rsp = 8 mod 16 before the call)
pad:  pop  r11                ; r11 = address of the ud2 in F (r11 is reserved, never live)
      push rbp                ; G's rbp below F's return address into G
      mov  rbp, rsp           ; frame record (G's rbp, return into G), as the inline sequence builds
      push r11                ; return address of the coming jump = the ud2 in F
      jmp  rt_err_<K>         ; rt_err sees rsp = 8 mod 16 and a return address inside F

AArch64 site in frameless F:  mov x8, x30 ; bl xa_xpad_<chunk>_<K> ; brk #0
pad:  stp x29, x8, [sp, #-16]! ; mov x29, sp ; b rt_err_<K>         (x30 = address of the brk in F)
```

- **Noreturn sentinel.** Every pad call site and every framed `rt_err_*` site keeps its trailing `ud2` / `brk #0`. The
  return address is therefore always inside `F` (BT-1), and the existing `next-brk` recognition in
  `tools/ir_verify/xa_irv_a64.aln` keeps working; `xa_irv_pads.aln` extends `xav-a64-trap-lbl-p` (W14-0 hook) to pad
  symbols.
- **Walk proof**: the walker sees `rt_err` -> record with a return address in `F` -> record with a return address into
  `G` -> `G`'s records, exactly the inline sequence's chain (BT-2).
- **Symbols, atoms and reach.** Pads are emitted after the chunk's last function by `xa-be-trap-pads-flush`, each under a
  non-`L` local text symbol `xa_xpad_<chunk>_<K>` (deterministic, BT-3), with a `BTBL` barrier entry. Calls to pads are
  symbol references: on Mach-O each pad is its own atom root under `MH_SUBSECTIONS_VIA_SYMBOLS` and every `bl` to it is
  an `ARM64_RELOC_BRANCH26` relocation (the existing synthesis), so `ld64 -dead_strip` keeps every referenced pad and
  relocates it; on ELF and XAO pads are local `STT_FUNC` symbols of the same text section as their callers, within
  `bl`/`rel32` reach (chunks are far below 128 MiB), never cross-object, so no veneer is involved.
- **CFI inside the pad: exact per-PC rows (async-safe).** Each pad publishes `(pad SYM START SIZE PER-PC-ROWS)`
  (W14-0 item 5); with `-g`, W14-C emits a pad FDE with one row per instruction. The rows recover the CFA and **every**
  register an unwinder needs at every pad PC, so unwinding is correct from any PC, synchronous or asynchronous (a
  signal or profiler sample inside the pad), not only from `rt_err_*`. `F` is frameless at the site and saved nothing,
  so before the pad has built the frame that `F`'s sentinel row describes, the rows unwind **directly to `G`**
  (skipping `F`, which loses only `F`'s name in such a backtrace and no register state); from the instruction after
  that frame is complete they unwind into `F` at the sentinel, whose row (below) then leads to `G`. Let `S` be `F`'s
  entry `rsp` / `sp` (where `[S]` / `x8` holds the return address into `G`):

  - **`pop r11`:**
    - **`rsp`:** `S - 8`
    - **CFA:** `rsp + 16`
    - **Return address:** `[CFA - 8]` (into `G`)
    - **Other rules:** `rbp` same value; `r11` undefined
  - **`push rbp`:**
    - **`rsp`:** `S`
    - **CFA:** `rsp + 8`
    - **Return address:** `[CFA - 8]` (into `G`)
    - **Other rules:** `rbp` same value; `r11` undefined (holds the `ud2` address, never used)
  - **`mov rbp, rsp`:**
    - **`rsp`:** `S - 8`
    - **CFA:** `rsp + 16`
    - **Return address:** `[CFA - 8]` (into `G`)
    - **Other rules:** `rbp` at `[CFA - 16]`; `r11` undefined
  - **`push r11`:**
    - **`rsp`:** `S - 8`
    - **CFA:** `rbp + 16`
    - **Return address:** `[CFA - 8]` (into `G`)
    - **Other rules:** `rbp` at `[CFA - 16]`; `r11` undefined
  - **`jmp rt_err_K`:**
    - **`rsp`:** `S - 16`
    - **CFA:** `rsp + 8`
    - **Return address:** `[CFA - 8]` (the `ud2` in `F`)
    - **Other rules:** `rbp` same value (`F`'s sentinel row restores `G`'s)

  - **`stp x29, x8, [sp, #-16]!`:**
    - **`sp`:** `S`
    - **CFA:** `sp + 0`
    - **Return address:** register `x8` (into `G`): `DW_CFA_register x30, x8`
    - **Other rules:** `x29` same value
  - **`mov x29, sp`:**
    - **`sp`:** `S - 16`
    - **CFA:** `sp + 0`
    - **Return address:** register `x30` (the `brk` in `F`): `DW_CFA_same_value x30`
    - **Other rules:** `x29` same value
  - **`b rt_err_K`:**
    - **`sp`:** `S - 16`
    - **CFA:** `sp + 0`
    - **Return address:** register `x30` (the `brk` in `F`)
    - **Other rules:** `x29` same value (`F`'s sentinel row restores `G`'s)

  In the last rows the unwound `rsp` is `S - 8` (x86-64) and the unwound `sp` is `S - 16` (AArch64), which are
  exactly the states `F`'s sentinel row assumes, the same states an unwinder reaches when it leaves `rt_err_*`. The
  rows are the contract; the in-tree replay of 10.2 checks them at **every** pad PC, not only from `rt_err_*`.
- **CFI at the sentinel inside `F` (sentinel-PC rows).** A pad FDE alone is not enough: the return address that
  `rt_err_*` presents is the sentinel **inside `F`**, so an unwinder leaving `rt_err_*` selects a row of `F`'s FDE, and
  `F`'s ordinary frameless row (`CFA = rsp + 8`, return address at `[rsp]`) is wrong there. At that point the stack
  holds what the pad built:
  - x86-64: `rsp` (after unwinding `rt_err_*`) points at the saved `rbp` of `G`, and the return address into `G` is at
    `[rsp + 8]`. The row is `CFA = rsp + 16`, return address at `CFA - 8`, `rbp` saved at `CFA - 16`.
  - AArch64: `sp` points at the pair `(x29 of G, x8 = return into G)` stored by the pad's `stp`. The row is
    `CFA = sp + 16`, `x30` at `CFA - 8`, `x29` at `CFA - 16`.

  Unwinders look up a return address minus one, which lies inside the `call` / `bl`. The row therefore starts at the
  **last byte of the call instruction** (`call_end - 1`, never an instruction boundary, so a profiler sample taken at
  the call itself still selects the ordinary row) and ends after the sentinel; the next row restores `F`'s ordinary
  state. W14-B publishes one `(pad-site FN-SYM ROW-START ROW-END CFA-OFF RA-OFF FP-OFF)` record per pad call site at
  flush, and W14-C's CFI writer inserts the row into `F`'s FDE (with `DW_CFA_remember_state` /
  `DW_CFA_restore_state` around it). Without `-g` no DWARF CFI exists and the runtime walker uses the frame-pointer
  chain, which the pad builds exactly as the inline sequence does (BT-2).
- **Bounded structural authorization of the misaligned x86-64 pad entry.** The call into a pad executes at
  `rsp = 8 mod 16` (the frameless entry state of `F`), which today's call-frame policy (`tools/ir_verify/
  xa_irv_mir_policy.aln`, which requires `rsp = 0 mod 16` before a `call`) rejects. W14-B adds, through the W14-0 hook,
  one exception granted by **structure, not by name**. A `call T` at `rsp = 8 mod 16` is accepted only if all hold:
  (1) `T` is defined in the same chunk object and its body is byte-for-byte the 5-instruction template
  `pop r11; push rbp; mov rbp, rsp; push r11; jmp rel32 R`; (2) the stack-depth dataflow over that template, started
  at `T`'s entry with `rsp = 0 mod 16`, reaches the `jmp` at `rsp = 8 mod 16` (the ABI entry alignment of `R`) with the
  frame record `[rsp + 8] = rbp of G`, `[rsp + 16] = return into G`; (3) `R` is in the existing noreturn table the
  verifier already uses for `call rt_err_K; ud2` sites; (4) the call is immediately followed by `ud2`; (5) `F` is
  frameless and the stack-depth dataflow places the site at depth 0 (entry state); (6) `r11` is not live at the site.
  Any other misaligned call stays a policy violation, whatever its target's name. AArch64 needs no exception (`bl`
  does not move `sp`).
- **PAC.** Pads store an unsigned return address on a noreturn path that is never authenticated; pads are disabled under
  `pac-ret` until W14-D's per-edge model covers them (Section 12.2).
- **Verifier** (`tools/ir_verify/xa_irv_pads.aln`): a call to a pad symbol is accepted only when the pad body is
  byte-for-byte one of the sequences above with a whitelisted `rt_err_*` target, the caller is frameless, the site state
  equals the entry state (stack-depth dataflow), the call is followed by the sentinel, and (AArch64) `x8` is dead
  before the transfer. **AArch64 caller-side transfer**: `x8` being dead is not enough, because both unwind routes
  depend on `x8` holding `F`'s incoming `x30`. Instruction adjacency alone is not enough either, because a CFG edge
  can enter at the `bl` and skip the move. The shard therefore runs a **forward value-token dataflow** over `F`'s
  machine CFG from its entry (tokens as in Section 5.5: `entry(r)` for entry values, a fresh token for every other
  write, `clobbered` after any `bl` / `blr` for the caller-saved set and `x30`, and `clobbered` at a join of differing
  tokens) and requires **`x8 = entry(x30)` on every incoming CFG edge of every `bl xa_xpad_*`**: the fallthrough edge
  from the preceding instruction and every branch, conditional branch, jump-table entry or label alias that
  resolves to the `bl`'s address. The emitter's shape (the instruction immediately before the `bl` is exactly
  `mov x8, x30`, `orr x8, xzr, x30`, executed while `x30 = entry(x30)`) is required as well, but it is the dataflow,
  not the adjacency, that admits the site: a branch straight to the `bl` from a point where `x8` holds anything else
  (or `x30` no longer holds its entry value when the move ran) is rejected, so after the transfer `x8` is the return
  address into `G` on every path that reaches the pad. With `-g` the shard also replays CFI on the linked image: for
  each pad site it starts the symbolic execution **before `mov x8, x30`** (AArch64) or before the `call` (x86-64)
  in `F`'s entry state, executes the transfer, the call and the pad, and, **at every pad PC** and at `rt_err_*`'s
  entry, applies the rows found there (and then `F`'s row at `return address - 1` whenever the recovered return
  address lies in `F`), and requires the recovered CFA, return address and `rbp` / `x29` to equal `G`'s frame, the
  return into `G` and `G`'s frame pointer. With several incoming edges the replay runs once per edge. Negatives: an AArch64 pad site with `mov x8, x30`
  deleted (`x8` is still dead, so only the transfer rule and the replay catch it), with `mov x8, x30` replaced by
  `mov x8, x9`, with an instruction inserted between the `mov` and the `bl`, with a `bl` earlier in `F` that clobbers
  `x30` before the transfer, and a **direct-to-`bl`** site: the `mov x8, x30; bl xa_xpad_*; brk #0` sequence intact,
  plus a conditional branch elsewhere in `F` whose target label resolves to the `bl` itself while `x8` holds another
  value (rejected: `x8 != entry(x30)` on that incoming edge); each rejected, against a positive where two trap
  sites of `F` each own a complete transfer.

### 10.3 Gates

- `.text` reduction on the mobile corpus (AlienPic MVC mobile library, AlienDB `embed_lite_c` arm64 and
  `embed_lite_wasm`, AlienDW-Lite wasm, the Android AAR sample) for `aarch64-apple-ios`, `aarch64-linux-android` and
  `wasm32`: the track lands only with `>= 5%` measured; the measured value goes into docs.
- **Post-link gates**: backtrace text of the trap corpus identical on linked executables (x86-64, AArch64 native or
  `qemu-aarch64`); the in-tree CFI replay of `xa_irv_pads.aln` over every pad site of the linked `-g` corpus (no
  external tool); `gdb` / `lldb` `bt` from a breakpoint in `rt_err_*` reached through a pad shows `F` then `G` with
  `G`'s correct frame (`[SKIP]` without a debugger), on x86-64 and AArch64; `stepi` through every pad instruction
  with `bt` and `info frame` at each step shows `G` (and `F` from the last row on) with `G`'s correct CFA, return
  address and frame pointer (`[SKIP]` without a debugger); a linked Mach-O built with `-dead_strip`
  from multiple objects traps through pads correctly (`[SKIP]` without an Apple linker); `gdb` / `lldb` `bt` through a
  pad with `-g` where present; zero runtime regression beyond 2% on `bench/mini_alien.*` and the mobile benches; `-g`
  line tables unchanged for the trap corpus.

---

## 11. Track W14-C: Cross-Target Debug Info

No AIR change. Zero bytes change without `-g`.

### 11.1 Model and targets

- **Shared model.** A finalized address/range model `xa-dwarf-model` is built after final layout: functions (start,
  size, source name), line rows at final PCs, per-PC CFA and return-address states (from the frame summary, pads and
  W14-D `ra-states`). Container-specific writers consume the model; none parses another container's layout. The
  existing ELF path (`xa-dwarf-obj-add`) becomes the ELF writer of the model.
- **Concrete emitter layout handoff.** The model is never reconstructed from a written file except on the existing
  ELF path. Inputs come from two places, both already produced for ELF `-g` today: (a) the backend's per-function
  label table, `(src ID)` line rows at label-relative offsets, and the frame summary (`ra-states`, pad and pad-site
  records of W14-0 item 5); (b) each container writer's **final** placement, which only the writer knows. Each writer
  calls `xa-dwarf-layout-publish` (W14-0 item 6) at the point where its section offsets are final and before it
  serializes, with

  ```text
  (layout-v1 CONTAINER ADDR-SIZE
    (sect NAME INDEX)                              ; container section identities
    (fn SYM SECT OFF SIZE) ...                     ; final offset of every function label
    (pad SYM SECT OFF SIZE) ...)                   ; final offset of every W14-B pad
  ```

  `xa-dwarf-model` joins (a) and (b) by symbol. The call sites are: the Mach-O writer after atom splitting and
  `BRANCH26` synthesis (`src/xa_obj_macho.aln`), the COFF writer after section layout and before `.pdata` emission
  (`src/xa_obj_coff.aln`), and the WASM writer after the Code section bodies are encoded (`src/xa_obj_wasm.aln`, where
  `OFF` is the Code-payload offset of the body after its size field); all three are W14-C files. Android ELF64 is
  produced by the same ELF writers as Linux, so it uses the existing `xa-dwarf-obj-add` path unchanged. A writer that
  does not call the hook makes `-g` fail closed for its target (`xa-dwarf-target-supported-p` checks it).
- **Producer-side handoff.** The writers can only publish what reaches them before they serialize:
  - *Object CLI*: today `xa-compile-air-obj-cli` (`src/xa_comp_mod_obj.aln:1062`) writes the object and only then
    hands the debug options to `xa-dwarf-obj-cli-post`, which re-reads an ELF. From W14-0 item 6 the debug context
    `dbg` (comp dir, source list, prefix maps, runtime root) is built **before** compilation and threaded through
    `xa-compile-air-obj-opts-stash` and `xa-obj-finish-isa` to the Mach-O, COFF and WASM writer entry points, which
    append the debug sections before writing; only ELF targets keep the read-back post-pass. W14-C fills
    `xa-dwarf-obj-cli-pre`; W14-D, which owns `src/xa_comp_mod_obj.aln` in Wave 14, does not touch the threading.
  - *WASM*: instruction selection emits each body as a forward list of instruction bytes plus `(tbr)` placeholders,
    instructions through `xa-be-wasm-emit-insts` (`src/xa_be_wasm_isel.aln:2447`) and each block's terminator
    separately through `xa-be-wasm-lower-term`, called from the block emitter `xa-be-wasm-emit-blk`
    (`src/xa_be_wasm_isel.aln:2438`); the body post-pass of `src/xa_obj_wasm.aln:459`
    (section 5: exact decoding, local-copy propagation, `local.set x; local.get x` to `local.tee x` or nothing, `(tbr)`
    to `br_if` with trap-wrapper blocks inserted around the body) then deletes, combines and inserts instructions;
    `xa-be-wasm-finish-funcs` (`src/xa_be_wasm.aln:2308`) assembles the function records, and
    `xa-obj-wasm-pp-shake` (`src/xa_obj_wasm.aln:960`) drops unreachable functions and renumbers calls, exports and
    table slots before `xa-obj-wasm-emit` encodes the final module (`src/xa_be_wasm.aln:2657`). Rows recorded after
    the post-pass could no longer be mapped, and byte offsets taken before renumbering are wrong (LEB widths change).
    W14-C therefore captures rows **at emission** and carries them through every rewrite:
    1. **Capture at instruction selection, instructions and terminators.** Under `-g` only, a zero-width marker
       `(srow ID)` is pushed into the body list immediately before the first byte emitted for each AIR instruction
       **and each terminator** that carries a source ID: `xa-be-wasm-emit-insts` does it per instruction (`(src ID)`
       clause), and `xa-be-wasm-emit-blk` does it before calling `xa-be-wasm-lower-term` for a terminator whose
       `xa-air-term-src` is set (the terminator source ID that AIR prints at `src/xa_air_fmt.aln:1514`), so a
       source-tagged `ret`, `jump`, `br`, `switch`, `tailcall*` or `trap` keeps its row; the `unreachable` emitted for a
       block with no terminator has no source ID and gets no marker. W14-C owns both edits in `src/xa_be_wasm_isel.aln`
       (Wave 14). Without `-g` no marker exists, so bytes are unchanged.
       **Which PC a row denotes.** A row denotes the **first instruction emitted by the lowering** of its AIR
       instruction or terminator, never its final opcode. For the terminators that is: for `ret`
       (`xa-be-wasm-emit-ret`, `src/xa_be_wasm_isel.aln:1929`) the first instruction of the primary-value push
       (`xa-be-wasm-op`, typically a `local.get`), or the `i64.const 7` of a value-less `ret`, which precedes the
       `$mv` stores, the `i32.const` / `global.set $mvn` pair, the epilogue (or the outlined `call __wasm_epi1`) and the
       final `return`; for `br` (`xa-be-wasm-emit-br`, `:1905`) the first instruction of the condition push, before the
       `br_if` of the forward-skip form or the `if` / `else` / `end` of the arm form; for `jump` the first edge-copy
       instruction or, when there is none, its `br`; for `switch` (`xa-be-wasm-emit-switch`, `:2069`) the first
       instruction of the first arm's scrutinee push in its compare chain (`local.get`, key constant, `i64.eq`, `if`,
       edge, `end` per arm, then the default edge); for `tailcall*` and `trap` the first argument push or, without
       arguments, the call. `br_table` is never a terminator lowering: it appears only in the function-level
       block-loop dispatcher `xa-be-wasm-emit-dispatch` (`:2495`), which has no source ID and gets no row. `(tbr)` is
       the bounds-trap placeholder of `xa-be-wasm-oob-br` (`:326`) inside instruction lowerings, never a `br`
       lowering; a row lands on the `br_if` that replaces it only when that `(tbr)` is the first item of a source-tagged
       instruction. A lowering that emits nothing (a fallthrough `jump` with no edge copies, a pure move) gets no row:
       the emitter compares the body list before and after the lowering and drops the marker when it is unchanged,
       so no row can attach to the next block's first instruction.
    2. **Preserve or remap through the body post-pass.** The decoder of `src/xa_obj_wasm.aln` section 5 accepts
       `(srow ID)` like `(tbr)` as a non-instruction item and attaches it to the next decoded instruction. When the
       peephole deletes that instruction (a propagated `local.set`, a `local.get` folded into `local.tee`, or both
       halves of a sole-read `local.set x; local.get x` pair), the marker
       moves to the next surviving instruction of the same body; when it combines two instructions, the combined
       instruction keeps the earliest marker of the pair; a marker left at the end of a body is dropped (no code
       follows it). Instructions the trap rewrite inserts (wrapper `block` / `end`, the trap call block, shifted
       branch labels) carry no marker of their own, and the `br_if` replacing a `(tbr)` keeps the marker attached to
       the `(tbr)`. At the end of the post-pass the markers are removed from the byte stream and turned into
       `(row ID ORDINAL)` entries over the final post-pass instruction list, which becomes the `srcrows` entry that
       `xa-be-wasm-finish-funcs` adds to the function record.
    3. **Through shaking and encoding.** `xa-obj-wasm-pp-shake` drops the rows of dropped functions and keeps the
       ordinals of the others (renumbering rewrites operands only, which the shake asserts by comparing per-body
       instruction counts); the spec hands the rows to the writer as `(cons 'srcrows ...)`, and ordinals become
       Code-payload offsets only after the writer has encoded every body.
    A selftest compiles a body in which the post-pass deletes, combines and wraps the instructions carrying rows and
    checks every surviving row against an independent decode of the final Code section. A second fixture puts rows
    on terminators only, in a function whose body the trap rewrite wraps (an earlier instruction contains a
    `(tbr)` bounds check) and that follows a function `xa-obj-wasm-pp-shake` drops, and checks each terminator row
    against the actual emitted sequence:
    - a source-tagged single-result `ret` whose row lands on the first instruction of its value push, before the
      `$mvn` store, the epilogue and `return` (never on `return`); a **tee** variant whose value `local.get x`
      follows an unmarked `local.set x` and whose local `x` has a **second, later read** (a `local.get x` in another block of the
      function), so the read count of `x` is 2 and `xa-obj-wasm-pp-rw-get`
      (`src/xa_obj_wasm.aln:744`) takes its `local.tee` arm: the post-pass combines the pair into `local.tee x` and
      the row lands on that `local.tee` (the fixture asserts the opcode `0x22` at the row's offset); a **sole-read**
      variant in which that `local.get x` is the only read of `x` and `x` has no alias, so the same helper takes its
      sole-read arm (its **second** `cond` clause, the first one reached with `v == pend`; the first clause handles
      `v != pend`) and deletes **both** the `local.set x` and the `local.get x`, leaving the producer's value on the
      stack: the row, attached to the deleted `local.get`, is remapped onto the next surviving instruction of the
      body (the `$mvn` store's first instruction), and the fixture asserts that no `local.set`, `local.tee` or
      `local.get` of `x` survives and that the row's offset is that surviving instruction's; and a framed variant with the outlined `call __wasm_epi1; return`, whose row lands on the value push;
    - a `br` in the forward-skip form whose row lands on its condition push, not on the `br_if`, and a `br` in the
      arm form whose row lands on its condition push, not on the `if`;
    - a dense `switch` (four arms) whose row lands on the first scrutinee push of its compare chain, not on any
      `i64.eq` or `if`, and a function with a backward edge whose dispatcher `br_table` carries no row;
    - a fallthrough `jump` with no edge copies, which produces no row (and no row on the next block's first
      instruction).
    Every expected position is computed from the independent decode of the final module, after wrapping, the
    `local.tee` fold, the sole-read deletion and shaking, so a row placed before the post-pass at the right instruction and carried
    correctly lands on exactly that instruction's final Code-payload offset. Headroom: `src/xa_be_wasm_isel.aln` `<= +25` in
    Wave 14 (to `<= 2,323` after W13-D's move), `src/xa_be_wasm.aln` `<= +15`
    (to `<= 2,992`), `src/xa_obj_wasm.aln` within its 1,350 projection.
- **Address size.** `src/xa_dwarf.aln` takes `address_size` as a parameter: 4 for `wasm32`, 8 otherwise, applied to the
  CU header, `DW_FORM_addr`, `DW_LNE_set_address`, `.debug_aranges` tuples and range lists.

- **Android ELF64 (`aarch64`, `x86-64`):**
  - **Container:** ELF sections, as Linux
  - **References:** `R_AARCH64_ABS64/ABS32`, `R_X86_64_64/32`
- **Apple (`darwin`, `ios`, `ios-sim`):**
  - **Container:** `__DWARF` segment, `__debug_*`, `S_ATTR_DEBUG`
  - **References:** `ARM64_RELOC_UNSIGNED` for addresses; cross-debug offsets are plain section offsets
- **Win64:**
  - **Container:** COFF `.debug_*` sections appended after the existing six
  - **References:** `IMAGE_REL_AMD64_ADDR64` (addresses), `IMAGE_REL_AMD64_SECREL` (cross-section offsets)
- **`wasm32`:**
  - **Container:** custom sections `.debug_*` after the `name` section
  - **References:** code-section offsets from the final module layout; no relocations

- **COFF details.** The `.debug_*` sections are appended **after** the existing six, so `.text`, `.data`, `.bss`,
  `.xdata` and `.pdata` keep their section numbers and the fixed symbol indices that the `.pdata` / `.xdata` relocations
  use stay valid; new section symbols are appended after the existing symbols. Every debug section name is longer than 8
  bytes, so it is written as `/<offset>` into the COFF string table. `IMAGE_REL_AMD64_SECREL` covers `DW_FORM_strp`,
  `DW_AT_stmt_list`, `debug_abbrev_offset`, the aranges `debug_info_offset` and the `.debug_frame` CIE pointer;
  `IMAGE_SCN_MEM_DISCARDABLE` is set. Windows unwinding stays **SEH only** (`.pdata` / `.xdata` unchanged and
  independent of DWARF); `.debug_frame` serves debuggers only.
- **WASM details.** Addresses are offsets within the Code section payload, taken from the final encoded bodies (local
  declarations and LEB widths included): a function's `DW_AT_low_pc` is the offset of its body after the size field,
  and each line row is the offset of its instruction. No CFI on `wasm32`.
- **Mach-O details.** `ld64` drops `__DWARF` and records an `N_OSO` debug map; `dsymutil` builds a `.dSYM`.
- `--debug-prefix-map` applies to every container; `--acr` objects keep rejecting `-g`. CodeView / PDB is a non-goal.

### 11.2 Gates

- Per object: `llvm-dwarfdump --verify` clean (necessary, not sufficient; `[SKIP]` if absent).
- **Linked consumers** (each `[SKIP]` without its tools): Android `--lib` `.so` linked and verified, and breakpoints on
  device when `adb` is present; Apple multi-object link with `-dead_strip`, `dsymutil`, `llvm-dwarfdump --verify` on the
  `.dSYM` and `lldb` breakpoint by name; Win64 link with an LLD or MinGW linker, `llvm-dwarfdump --verify` on the image
  and an actual SEH unwind of a trap under a Windows runtime or `wine`; `wasm32` `wasm-tools validate`, instantiation in
  `node`, and `llvm-dwarfdump --lookup` resolving each function's code offset to its name and line.
- Byte-identical outputs without `-g` on all ten targets; `-g` outputs deterministic across runs and worker counts.
- `macho_deadstrip_test.aln`, `win64_coff_test.aln`, `wasm32_e2e_test.aln` and the Android tests stay green with and
  without `-g`.

---

## 12. Track W14-D: AArch64 LSE and PAC BTI Hardening

No AIR opcode; `+30` AIR LOC.

### 12.1 LSE and outline atomics

- Existing compile-time selection (AIR 8) is unchanged and remains the default.
- **Ordering.** Today both AArch64 paths use the acquire-release form for every AIR ordering (`xa-be-a64-lse-op` always
  selects `casal` / `ldaddal` / `swpal`, and the LL/SC path `ldaxr` / `stlxr`; W14-D re-confirms the LL/SC path at
  track start). The outline helpers keep exactly that: one `al` variant per operation and width serves `rlx`, `acq`,
  `rel`, `acqrel` and `sc`. An `sc` RMW is the same acq-rel RMW as today; code that needs a StoreLoad fence still
  writes `fence.sc` (AIR 8). No ordering is weakened, so no helper per ordering is needed.
- **Width coverage.** Under `--a64-lse=auto`:
  - **4- and 8-byte** forms (`i32`, `f32` and `i64`, `f64`, `val`, `ptr`, exactly the `-w` and default `-x` arms of
    `xa-be-a64-lse-op`) of `l.cas`, `l.xadd` and `l.xchg` become real calls `bl rt_a64_{cas,ldadd,swp}_al_{4,8}` (six
    helpers).
  - **1- and 2-byte** forms (`b1`, `i8`, `i16`) **stay inline** as today's LL/SC loops (`ldaxrb`/`stlxrb`,
    `ldaxrh`/`stlxrh`), which are correct on every ARMv8 core; `auto` never emits a sub-word LSE instruction.
- **Exact helper signatures** (`src/xa_be_a64_prog_b.aln`):

  ```text
  rt_a64_cas_al_{4,8}    in:  x0 = expected, x1 = desired, x2 = address
                         out: x0 = old value (4-byte: zero-extended w load, as the inline sequence produces)
                              x1 = success (1 if old == expected at the access width, else 0)
  rt_a64_ldadd_al_{4,8}  in:  x0 = addend, x1 = address      out: x0 = old value
  rt_a64_swp_al_{4,8}    in:  x0 = new value, x1 = address   out: x0 = old value
  all bodies: clobber only x16, x17, x30 and NZCV; nogc; no safepoint; no stack use
  callers:    assume the full AAPCS64 caller-saved clobber set (conservative contract below)
  ```

  The caller forms `address = base + offset` in `x2` / `x1`. A two-result `l.cas` (`xa_air_verify.aln:1209`) takes its
  second result from `x1`; a one-result `l.cas` ignores it. **Caller-side rep conversion** is exactly today's inline
  conversion: `f32` / `f64` operands are moved into the argument registers with `fmov w, s` / `fmov x, d`
  (`fmov-xs` / `fmov-xd`, as at `src/xa_be_a64_isel_b.aln:864`), a `b1` never reaches a helper, and the old-value
  result is moved back with `fmov s, w` / `fmov d, x0` (`fmov-sx` / `fmov-dx`) into the destination's AIR rep, so
  `f32` / `f64` destinations hold the same bits as with the inline sequence; `val`, `ptr`, `i32` and `i64` results
  are used as returned (4-byte results zero-extended, as `ldaxr w` / `casal w` produce). The success bit is computed inside the helper by the same
  width-exact compare the inline sequence uses, so a 4-byte `f32` CAS compares bits, not values. A function containing
  one is non-leaf (framed, LR saved).
- **Conservative all-caller-saved clobber contract.** The helper bodies clobber only `x16`, `x17`, `x30` and NZCV, but
  no consumer relies on that narrower set. MIR models each outlined `bl` as an ordinary **non-safepoint call** that
  clobbers **every AAPCS64 caller-saved register** (`x0..x18`, `x30`, `d0..d7`, `d16..d31`, all `q` upper halves),
  which is exactly what RA already does for any call position: call bit `2` puts the instruction into the call set of
  RA liveness (`src/xa_air_ra_live.aln:1500`), and `xa-air-ra-build-clob-map` (`src/xa_air_ra_alloc.aln:528`) treats
  every call position as clobbering all caller-saved registers whatever explicit list accompanies it. Choosing the
  conservative contract adds zero RA code (no partial-clobber call class) and costs only saves of values that the
  helper would in fact have preserved, on a path that already pays a call. The narrower set is a helper-body property
  checked separately (an exact-byte selftest of each helper body and the BP-2 / CFI replay of the helpers), never a
  modeling assumption. **Owner of the MIR model**: W14-D, in the AArch64 MIR builder `xa-be-a64-mir-inst-op`
  (`src/xa_be_a64_abi.aln:1613`), which today gives atomic `l.*` ops plain defs: under `--a64-lse=auto` a 4- or
  8-byte atomic gets the call bit `2` (never the safepoint bit; the helpers are `nogc`), fixed uses in `x0..x2` and
  fixed defs in `x0` / `x1`, and no explicit clobber list (the call position implies all caller-saved), so RA never
  keeps a value in any caller-saved register across the `bl`. `xa-be-a64-emit-atomic` then emits only the moves and
  the `bl`. A selftest and `alien-ir-verify --arch aarch64` negatives (a value live in `x16`, and one live in `x3`,
  across an outlined atomic) cover the model.
- **Authorized call origin in the `-v2` dump.** The outlined `bl` originates from an AIR `l.cas` / `l.xadd` /
  `l.xchg` instruction (the `l.atomic.*` family), which Section 5.5 admits as an AIR call origin: the lowering-pattern
  table of `xa_irv_a64_csp.aln` (implemented by W13-A in Wave 13, before any producer exists, with a fixture-only
  positive) requires exactly one `bl rt_a64_{cas,ldadd,swp}_al_{4,8}` matching the op and width in the instruction's
  range, recorded as `calls` origin `(air BLK IDX main)` with `SP-BIT = 0` (recomputed: the helpers are in the
  verifier's `nogc` runtime routine table), binds its operands to the moves into `x0..x2` and its results to the
  `bl` through two distinct anchors, `(bl, 0, x0)` for the old value and `(bl, 1, x1)` for the success bit (anchor
  identity is instruction plus result position, Section 5.5, so a two-result CAS is legal), and applies A-CSP-2 with the call's all-caller-saved clobbers. W14-D's MIR dump
  evidence for atomic sites (in `src/xa_be_a64_abi.aln`, which W14-D owns for this purpose in Wave 14) therefore
  passes the same unified `-v2` gate as every other function, and a 1- or 2-byte atomic with a `bl`, or a helper
  name that does not match the op or width, is rejected (A-CSP-1).
- Helper bodies are the two existing inline sequences, unchanged in their memory-ordering instructions: if
  `rt_has_lse`, the `al` LSE instruction (`casal` and a width-exact compare for the success bit, `ldaddal`, `swpal`)
  with no barrier, as `xa-be-a64-emit-atomic-lse` emits today; otherwise the LL/SC loop of `xa-be-a64-emit-atomic`
  (`ldaxr`, compare, `b.ne` to the failure exit, `stlxr`, `cbnz` retry; the failure exit executes `clrex`), whose
  success and failure exits meet at one label followed by **`dmb ish`** before the return, exactly as the inline
  path's common exit (`src/xa_be_a64_isel_b.aln:913`), so a failed CAS still executes the barrier. Explicit
  `fence.sc` stays where AIR 8 requires a full fence.
- **Selection site.** The choice is made in `xa-be-a64-emit-atomic` (`src/xa_be_a64_isel_b.aln:804`) and the export-C
  trampolines receive it from `src/xa_comp_mod_obj.aln` (`xa-obj-a64-emit-tramps-indexed`); both files are W14-D's.
- **Feature initialization** (written once before any second thread exists): static Linux and Android executables set
  `rt_has_lse` in `a64_detect_cpu_features` from `AT_HWCAP` bit 8 (`HWCAP_ATOMICS`); `--lib` and Android `.so` builds
  set it in `rt_lib_do_init` (under the existing 0 to 2 init lock) from `getauxval(AT_HWCAP)`; the JIT uses the host
  runtime's initialized value; Apple macOS, iOS Simulator, and iOS `--minos >= 26` (A12+ floor) use inline LSE (while iOS `< 26` stays on ARMv8.0 LL/SC for A9/A9X and A10/A10X iPadOS compatibility), so `auto` emits no
  helper there. `rt_has_lse` is registered in `src/xa_air_rt_link.aln`.
- Gate: identical results on the concurrency suite under `qemu-aarch64 -cpu cortex-a53` and `-cpu max`, statically
  linked and as a `--lib` `.so` (`[SKIP]` without qemu); per-width fixtures for `b1`, `i8`, `i16` (inline, no `bl`),
  `i32`, `f32`, `i64`, `f64`, `val`, `ptr` (helper call; `f32` / `f64` results bit-identical to the inline sequence,
  including a NaN payload and `-0.0`), an exact-byte check that the LL/SC helper body ends both exits in `dmb ish`
  and that a failed CAS executes it, a two-result `l.cas` whose success result is consumed on both outcomes (its compiler-produced `-v2` dump passes
  the unified `alien-ir-verify --arch aarch64` gate with both results anchored on the same `bl`; binding the success
  bit to `(bl, 0, x0)` or both results to one position is rejected), an
  `f32` CAS of `-0.0` against `+0.0` (bitwise mismatch, success 0) and a NaN against the same NaN bits (success 1);
  contended-mailbox benchmark no slower than LL/SC on v8.0 and within 2% of forced LSE on v8.1.

### 12.2 Branch protection

`--a64-branch-protection=none|pac-ret|bti|standard` (`standard` = `pac-ret` + `bti`), default `none`. Only HINT-space
instructions are emitted, so binaries run unchanged on ARMv8.0. **Initially rejected** (compile error naming the mode)
for Apple arm64e ABIs, `--acr`, JIT compiles and `--lib` / Android `.so`, until each passes its own ABI and link audit.
Apple non-arm64e and Linux/Android executables are in scope.

- **`paciasp`:**
  - **Encoding:** `0xD503233F`
  - **Placement:** immediately before every frame-record push in a signed function
- **`autiasp`:**
  - **Encoding:** `0xD50323BF`
  - **Placement:** immediately after every frame-record pop, before the return or tail transfer
- **`bti c`:**
  - **Encoding:** `0xD503245F`
  - **Placement:** first instruction of every function entry reachable by `blr` or `br x16`/`x17`
- **`bti j`:**
  - **Encoding:** `0xD503249F`
  - **Placement:** every target of a `br` through a jump table or a non-`x16`/`x17` register, every resume target

**Return-address state model.** For each signed function, W14-D computes a state per machine CFG edge:
`U` (x30 holds the plain return address), `S(sp0)` (x30 holds the address signed with modifier `sp0`), `D` (x30 is
dead or clobbered and the signed copy is in the frame record), and `B(x17)` (the plain return address is **borrowed**
into `x17` while `x30` holds data). Transitions: `paciasp`: `U -> S(sp)`; frame push: `S -> D`; `bl`/`blr`: `D -> D`;
frame pop: `D -> S(sp0)`; `autiasp`: `S(sp0) -> U`, requiring the current `sp` to equal `sp0`; `mov x17, x30`:
`U -> U'` (both hold the return address); `mov x30, <reg != x17>`: `U' -> B(x17)`; `mov x30, x17`: `B(x17) -> U`.
`ret`, tail `b` and tail `br` require `U`; joins require equal states. In `B(x17)` no `bl`, `blr`, branch, `ret`,
write to `x17`, store of `x30` or block boundary may occur, and the only HINT allowed is `xpaclri` (it operates on the
data in `x30`); the state is legal only in a frameless unsigned leaf. This is exactly `rt_strip_ra`
(`mov x17, x30; mov x30, x0; xpaclri; mov x0, x30; mov x30, x17; ret`), which the model and BP-2 therefore check
instead of exempting by name. Shrink-wrapped paths
(`xa-be-a64-cold-call-sw`), mini-frames and trap framing are covered by the same dataflow rather than by literal
pattern matching. Leaf functions that never store `x30` are unsigned.

- **Tail calls**: the epilogue authenticates before `b`/`br`; the callee signs with the caller's original `sp`.
- **Indirect branches**: every indirect tail call and closure-code branch uses `br x16` (BTYPE 01, accepted by `bti c`);
  the closure-call veneer's `br x10` in `src/xa_be_a64_prog_a.aln` becomes `mov x16, x10; br x16`. Jump-table dispatch
  targets carry `bti j`. Function entries carry `bti c` first (followed by `paciasp` when signed), so correctness never
  depends on the `SCTLR_EL1.BT` treatment of `paciasp` as an implicit landing pad.
- **Landing pads** are verified against the branch class of every indirect branch that can reach them (BP-3): `blr` and
  `br x16`/`x17` targets start with `bti c` (or `bti j` for `br x16`/`x17` jump tables), other `br` targets with
  `bti j`. Catch handlers entered by `rt_unwind_return`, `xa-try` and sandbox resume points, FFI callback trampolines,
  thread entry stubs, outline-atomic helpers and `export-c` entries start with the matching pad.
- **ACR**: `src/xa_acr_a64_switch.aln` is not converted (W14-0 item 2 excludes it): its 160-byte frame keeps raw,
  unsigned `x30` and the trampoline seed stays unsigned. Since `--acr` is rejected under branch protection in this wave,
  only `bti c` pads are added to `rt_acr_a64_ctx_switch` and `rt_acr_a64_ctx_trampoline` (no-ops otherwise).
- **Non-local exits (Phase 1: resume frames stay unsigned).** `rt_unwind_return` (`src/xa_be_a64_prog_a.aln:2289`)
  restores another frame's `sp` / `x29` from the catch record and branches to its continuation; it is not a return
  and not a tail edge, so it neither requires `U` nor authenticates anything, and the frames it skips are discarded
  without their signed return addresses ever being used. Re-entering a **signed** frame in the middle would require
  proving that the restored `sp` equals that frame's signing `sp0` on every resume path, which Phase 1 does not do.
  Instead, under `pac-ret` / `standard`, every function that contains a non-local resume target (an `h.catch.enter`
  continuation, an `xa-try` resume point, a sandbox resume label) is emitted **unsigned** (no `paciasp`/`autiasp`; its
  frame record holds the plain `x30`; its state model runs with `U`/`D` only), keeps `bti` landing pads, and its resume
  labels start with `bti j`. `rt_unwind_return` and the other program-builder runtime routines are unsigned in
  Phase 1. BP-2 checks both rules: no `paciasp` in a function with a resume label, and every resume label is reached
  only from the recorded `rt_unwind_return` / sandbox branch and starts with `bti j`. Signing such functions is a
  Phase 2 item with its own `sp`-restoration proof.
- **Backtraces (BT-5)**: `rt_print_backtrace` (`src/xa_air_rt_core.aln`) passes each loaded return address through
  `rt_strip_ra` before `rt_bt_scan_any`. `xpaclri` strips only `x30`, so `rt_strip_ra` is a frameless leaf provided by
  the AArch64 program builder (`src/xa_be_a64_prog_a.aln`): `mov x17, x30; mov x30, x0; xpaclri; mov x0, x30;
  mov x30, x17; ret` (HINT-space, a no-op strip on ARMv8.0). On x86-64 and `wasm32`, and on AArch64 under `none`, its
  portable Alien-S v2 body returns its argument unchanged. Template shards are regenerated.
- **CFI**: W14-C emits `DW_CFA_AARCH64_negate_ra_state` (`0x2d`) at every `U <-> S` transition (after `paciasp` and
  after `autiasp`), using `DW_CFA_remember_state` / `DW_CFA_restore_state` around mid-function epilogues so the
  following code keeps the signed state; CFI comes from the per-PC `ra-states`, not from a per-function boolean.
  **Return-register rule for `B(x17)`**: `negate_ra_state` describes signing only, so the borrow gets its own rows.
  `rt_strip_ra` is a frameless leaf (`CFA = sp + 0` at every PC). After `mov x17, x30` (state `U'`) the return
  address is still in `x30` (CIE default). After `mov x30, x0` (entering `B(x17)`) the row is
  **`DW_CFA_register x30, x17`**: the return address is recovered from `x17`. After `mov x30, x17` (back to `U`) the
  row is `DW_CFA_same_value x30`. The `ra-states` entry `B(x17)` maps to exactly that `DW_CFA_register` row, and BP-2's
  restriction that `x17` is not written in `B(x17)` keeps the row true at every PC of the window. The same
  `ra-states` to CFI mapping applies to any other `B(x17)` window the dataflow admits (none other is emitted in
  Phase 1).
- **ELF**: `.note.gnu.property` with `GNU_PROPERTY_AARCH64_FEATURE_1_AND` (BTI bit 1, PAC bit 2) and `PT_GNU_PROPERTY`
  are emitted only when **every** linked text object (user chunks, runtime templates, outline helpers, veneers,
  trampolines, pads) was produced under the same mode; otherwise the link omits the note and prints a warning. JIT pages
  are mapped without `PROT_BTI`.
- **Apple**: non-arm64e targets accept the flag and emit the same HINT instructions (not enforced by the platform);
  arm64e is rejected. **Android**: executables carry the note; AAR / `.so` builds are rejected until audited.

### 12.3 Verifier rules (`tools/ir_verify/xa_irv_a64_bp.aln`)

- **BP-1** HINT encodings appear only at the placements of the table; any other `hint` is rejected.
- **BP-2** return-address states: the dataflow of 12.2 succeeds on every edge (joins agree, `autiasp` at the signing
  `sp`, `ret`/tail transfers only in `U`, no write to `x30` in `S` other than `autiasp`, no `stp`/`ldp` of `x30` outside
  the frame-record push and pop, `B(x17)` only under its restrictions), and a function with a non-local resume target
  contains no `paciasp` / `autiasp`.
- **BP-3** landing pads: every indirect branch's target set (function entries, jump tables, resume labels) starts with a
  pad accepted by that branch class; every indirect tail call and closure branch uses `x16` or `x17`.
- **BP-4** under `none`, no PAC or BTI instruction appears (byte identity).

### 12.4 Tests and gates

- Positive: the AArch64 corpus under `--a64-branch-protection=standard` passes natively or under `qemu-aarch64 -cpu max`
  (BTI and PAC enforced for static binaries with the note) and under `-cpu cortex-a53`.
- Negative (must fault under `-cpu max`): overwrite a saved signed return address; branch indirectly to an entry without
  a pad; `br x10` to a `bti c` entry (fault proves the veneer rewrite is required); each BP rule with one injected
  fault, including a `bl` inside `rt_strip_ra`'s `B(x17)` window, a write to `x17` there, and a `paciasp` injected into
  a function with a catch resume label (BP-2); each rejected mode (`--acr`, `--lib`, JIT, arm64e) produces its compile
  error.
- CFI: with `-g`, the replay of `rt_strip_ra` at each of its PCs recovers the return address from `x30`, then from
  `x17` (`DW_CFA_register x30, x17`) inside `B(x17)`, then from `x30` again; a negative that drops the
  `DW_CFA_register` row is rejected by the CFI replay.
- Positive: a `xa-try` / catch fixture that unwinds through two signed frames into an unsigned catch frame and then
  returns normally through its caller under `-cpu max`; a backtrace through `rt_strip_ra` under `pac-ret`.
- Backtraces identical with and without PAC (BT-5); `-g` unwinding through signed frames in `gdb` / `lldb` where
  present.
- Overhead `<= 1%` runtime on `bench/mini_alien.*` and `<= 1.5%` `.text`; `none` builds byte-identical to W14-0.

---

## 13. Consolidated Test and Gate Matrix

Every track runs the gates below on its branch and again after integration. Missing optional tools print `[SKIP]`
lines that appear in the summary; they never count as PASS.

- **`make check` (or `build/alien-runner all`):**
  - **Applies to:** all
  - **Pass condition:** green
- **Stage-2 == Stage-3:**
  - **Applies to:** all `src/` edits
  - **Pass condition:** byte-identical
- **`-O1 == -O2 == GC64K`:**
  - **Applies to:** all
  - **Pass condition:** identical values and errors, x86-64 and AArch64
- **`alien-ir-verify` x86-64 and `--arch aarch64`:**
  - **Applies to:** A, B, C, D, W14-B, W14-D
  - **Pass condition:** corpus clean on `-v2` dumps with mandatory evidence (never `--legacy-dump`); every x86-64 dump that references a runtime routine carries `rt-air-v1` and is verified with its linked executable (`--image`); every negative, including whole-extension and single-entry deletions, rejected by its named rule, separately for post-RA checker and machine verifier
- **Certification coverage:**
  - **Applies to:** C
  - **Pass condition:** the forged-fact fixtures produce the checked code on all six per-function H2L paths and `xa-air-h2l-mod`; changed-after-certification stops on every module-wide path; chunk-local workers never see a table; modules with proposals take the module-wide route
- **Post-RA checker:**
  - **Applies to:** A, B
  - **Pass condition:** clean
- **BT gate (Section 3.4):**
  - **Applies to:** all
  - **Pass condition:** backtrace text identical on linked executables
- **Size policy (Phase 0):**
  - **Applies to:** all
  - **Pass condition:** green, no ratchet edit, every changed definition listed with its length
- **AIR budget (Section 2.1):**
  - **Applies to:** all
  - **Pass condition:** measured `program-base..head` ledger within the track ceiling and within 8,000 cumulatively through W14-Z; portable opcode count `<= 205`; x86-64 MIR opcodes only in the block W13-0 reserved (`215..226`, or the replacement block recorded in Sections 1.7 and 2.1; the gate reads the block from the W13-0 ledger entry, never a hard-coded range)
- **`make templates-check`:**
  - **Applies to:** any change reaching x86-64 runtime lowering
  - **Pass condition:** fresh; the shard `(fpre ...)` record set equals `xa-air-rt-fpre-table`
- **Lean 4 (`make verify`):**
  - **Applies to:** all
  - **Pass condition:** unchanged counts, `0 sorry`, `0 sorryAx`
- **Encoders:**
  - **Applies to:** D, W14-D
  - **Pass condition:** exact-byte x86-64 and AArch64 fixtures; `elf_vs_gas` (x86-64), AArch64 assembler cross-check and WASM validation as available
- **Win64:**
  - **Applies to:** B, D, W14-B, W14-C
  - **Pass condition:** `win64_coff_test.aln`, `win64_simd_spill_r16_test.aln` green; W14-C linked unwind gate
- **Benchmarks:**
  - **Applies to:** A, B, C, D, W14-A, W14-B, W14-D
  - **Pass condition:** owning suites rerun; docs updated by `make update-bench-docs` at integration

---

## 14. Documentation Updates

Applied by the integration commits (W13-Z, W14-Z), never by tracks:

- `docs/air.md`: 4.2 (two fact forms, module-wide certification before partitioning and proposal routing, the H2L
  funnel gate, demotable twins, `wproof` with predicate re-derivation, same-rep demotion, peer rules), 5.2 and 5.3
  (five opcodes; the `l.fma` row at `:379` and the `l.fmsub` row at `:382` both rewritten to "fused, one rounding,
  every target" as the documented contract upgrade; NaN tables including the `fmsub` rows; FP16 semantics; FP
  environment with `AHP` / `FZ16`; the computed `(fpre avx2-fma)` precondition), 6.3 (AArch64 cold-block safepoint
  calls, `nogc` calls ordinary, GC slot footprint, `-v2` dump evidence with AIR-to-machine binding), 7.1 and 7.2 (raw-mv protocol, the single layout helper, Tier-1/Tier-2 with frame diagrams,
  unchecked workers, the reserved `(abi ...)` call clause, argument and result layouts, hidden global aliases
  pinned to the provider and `abi-desc` with ordered reps), 8 (outline atomics: widths including `f64`, helper
  signatures, `al` ordering, the LL/SC `dmb ish` exit), 10 (trap merge), 11 (pads, sentinel-PC rows, the structural misaligned-entry rule, PAC/BTI state
  model with `B(x17)`, unsigned resume frames), 12 (new verifier rules).
- `docs/api-reference.md`: `f64-fma`, `f32-fma`, `f16-bits->f32`, `f32->f16-bits`.
- `docs/cli-and-tooling.md`: `--fp-contract`, `--time-phases` (including the `wall` / `sum` / `fused` columns and the
  `o2-finish` line), `--a64-lse=auto`, `--a64-branch-protection`, `--a64-features`, `-g` target list,
  `ALIEN_PAR_WORKERS`, `alien-ir-verify --legacy-dump`, `--image` (header-prefix validation and full code-interval tiling) and the `-v2`
  dump roots (with `rt-air-v1` and its `stub` records), and the exact linear-decode guarantee the XAO linker
  checks for `__air_w_` relocations (one uninterrupted decode of `.text` with checked definition and relocation
  boundaries; the pure-code `.text` invariant is documented as an emitter property, not a linker check).
- `docs/debug-info.md`, `docs/multi-target.md`, `docs/internals.md` (module count 186 or 188, Known Issues, including
  the non-FMA3 compatibility note), `docs/benchmarks.md` and `README.md` (measured numbers only).
- `docs/README.md` links this document (added together with v2).

---

## 15. Non-Goals, Risks and Rejected Alternatives

Non-goals: 256-bit or scalable (SVE) AIR vectors; AVX-512 FP16 arithmetic; native FP16 arithmetic opcodes; relaxed
SIMD; arm64e ABI; CodeView/PDB; statement-level lines beyond x86-64 static ELF; changing any public calling convention;
Win64 Tier-2 and Tier-2 tail calls (deferred).

Risks:

- **Fact soundness (W13-C).** An uncertified fact that folds a guard miscompiles silently. Mitigations: facts are inert
  claims; only the AIR-H checker certifies them, from W1/W2 witnesses with kill rules and SCC seeds; closed worker entry
  sets; forged-fact negatives; `--check-facts` differential runs.
- **Tier-2 slots and ACR (W13-B).** A preemption poll before the copy-in would expose the caller's area to a switch; the
  copy-in runs before `rt_acr_poll`, and the ACR machine-CFG verifier gains a check that no poll or call precedes it.
- **Soft FMA cost (W13-D).** Fallback hosts pay a call per FMA; this only affects pre-FMA3 x86-64 hosts and is the price
  of the upgraded "always fused" contract.
- **Certification cost (W13-C).** A module with proposed facts runs AIR-H optimization for all functions before the
  fused loops (the loops then skip it), which removes some streaming overlap, is routed off the chunk-local lowering
  paths (on AArch64 to the sequential module path), and carries a checked twin per folded function; the W14-A
  timers and the 7.6 `.text` gate measure it, and a module without proposals is unchanged.
- **Pads and profilers (W14-B).** A sampling profiler can land inside a pad; the `BTBL` barrier and `-g` FDEs resolve it.
- **Frontend target (W14-A).** `<= 50 ms` is a target, not a measured result; the milestone gate is `<= 150 ms`.

Rejected:

- A newtype AIR fact (duplicates T21 erasure, describes erased state).
- Trusting `h.refine`, type annotations or imported facts as proof (Section 7.5).
- Raw `f64` arguments in the TC `extra-args` area (GC-scanned, violates R2) or in a new TC area (adds a slot every ACR
  context switch and every verifier must model).
- Reusing the dynamic `mv-count` / `mv-marker` words for raw multi-value (they count GPR lanes only and are observable by
  dynamic receivers).
- A preserve-all trampoline around the soft FMA call (hides a call from MIR and RA, and needs dynamic stack alignment in
  every frameless leaf).
- Unconditional low-bit setting for binary32 FMA (misrounds, Section 8.2), and the R2 binary64 TwoSum plus
  round-to-odd binary32 FMA (correct under RN64 but dependent on the FP environment; replaced by the integer core).
- Lowering the soft `l.fmsub` as `l.fneg` plus `rt_fma_soft_*` (flips a NaN operand's sign, contradicting the x86-64
  NaN table).
- A symbol-name whitelist for the misaligned x86-64 pad call (replaced by the template plus stack-depth rule,
  Section 10.2), and pad-local FDEs without sentinel-PC rows in the caller (wrong CFA when unwinding out of
  `rt_err_*`).
- Running the W13-C certifier only from `xa-air-verify-mod` (does not cover the fused per-function H2L paths), or
  chunk-locally inside a worker (cannot see callers in other chunks), and trusting a `wproof` clause from parsed
  input.
- Folding a callee's checks in place on a parameter fact (a caller whose witness is later weakened would have no
  checked target to demote to), and demoting a raw site to a boxed entry without adapting reps.
- A same-function-only feature-test rule for 32-byte FP `v.fma` (rejects the existing `*_avx` kernels, whose test is in
  a caller), and an unchecked hand-written feature attribute (replaced by the computed, caller-checked `fpre`).
- Revalidating a W2 witness by edge dominance alone (a rewritten branch may test another value or fact).
- Optional dump evidence (cannot distinguish "nothing to spill" from "site and saves deleted").
- One contiguous machine range per AIR instruction (cannot describe the appended AArch64 cold tail), unconditional
  two-path `call.clo` bindings (reject the single-path lowering), def anchors by bare instruction index (forbid a
  two-result CAS) and role checks without connected patterns (accept a disconnected defining instruction).
- Trusting a W3 clause because its body carries the twin tag (a twin could forward a relation its entry never
  proved), and reserving internal attributes in only one of the two AIR parsers.
- Starting the x86-64 relocation decode at the nearest object symbol (unverified starts), and an AArch64 opcode check
  that ignores the packed relocation kind the patch loop actually uses.
- Certifying non-`P'` `call` versus `tail` equivalence per occurrence in the `(fpre avx2-fma)` verifier (R11 to R15:
  every surplus-count, witness and block-ownership form read zero-byte labels and was bypassable). v15 and v16
  intentionally refine the scope to byte-grounded ISA-precondition soundness plus T1 to T3 target-set completeness
  (Section 8.2): zero label trust and full image-byte soundness for every `P'`, FMA and F16C invariant, with
  functional equivalence of non-`P'` call-versus-tail placement left to the backend tests and corpus selftests.
- Seeding `P0` from every VEX `ymm` AVX / AVX2 instruction (R15): it would reject the non-FMA `rt_w1x_*_avx`
  kernels and the AEAD / PQC AVX2 leaves, which are gated by other flags and carry no `(fpre avx2-fma)`.
- Keying `rt-air-v1` on an `fpre` attribute being present, or binding it by routine names only (a dump can omit the
  section or an unguarded edge while keeping every name).
- An object-supplied x86-64 `code` / `data` region table (R6): exact decoding inside each declared region does not
  establish where decoding may resume after a declared data hole, and hashing the object payload does not make the
  object's own claim evidence; the single linear decode of the whole `.text` from offset 0 needs no claim.
- Binding `--image` to the routine ranges a dump lists (R6): an omitted executable range would never be inspected, so
  the check could not claim every caller and address reference; the code interval `[text_off, text_end)` of the image's
  executable segment is tiled instead (its canonical ELF header prefix is validated, not tiled), rooted from `e_entry`, the stubs, the selector's roots and the code-pointer data words.
- Requiring a result anchor and every operand read on every lowering path (R6): a noreturn trap path defines no
  result and reads no operand, and a dynamic multi-value receiver produces lanes `>= 1` after the call; path
  obligations state what each path must define and read.
- Admitting an AArch64 pad transfer by instruction adjacency alone (a branch can enter at the `bl`).
- Implicit FMA contraction at `-O2` (breaks `-O1 == -O2`).
- Shared cross-function trap stubs reached by `jmp` (lose the faulting function in `BTBL`).
- `retaa`/`retab` and `xpaci` (not HINT space, fault on ARMv8.0).
- Signing inside the ACR switch routine (the switch changes `sp` between green threads, so `sp`-modified signatures
  cannot be authenticated on the other side).
- A `v.fadd.f16` opcode family (FP16 arithmetic is exactly expressible through widen, `f32` op, narrow).

---

## 16. Open Questions for Review

1. Should `--a64-branch-protection=standard` become the default for `aarch64-linux` executables once the W14-D gates
   hold for one release?
2. Should `+dotprod` and `+fp16` gain a runtime-dispatched variant (`HWCAP_ASIMDDP`, `HWCAP_FPHP`) for runtime routines,
   given that compile-time defaults stay off?
3. Should the XIF1 `abi-entry` record also carry `noalloc` / `total` summaries (AIR 13, open question 2), now that one
   bound record kind exists?
4. Should W14-D Phase 2 sign functions with non-local resume targets (proving `sp` restoration on every resume path),
   or keep them unsigned permanently?

---

## 17. Review Resolution Ledger (R1 to R19)

Two independent reviews were received in each round: reviewer A (R1 findings A1 to A16, R2 findings RA1 to RA4, R3 one
LOW note, RA5; R4 approval with no findings; R5 one finding, numbered RB1 (R5) because it reopens RB1; R6 approval
with one nit; R7 approval with no findings; R8 one HIGH finding and one nit; R9 approval with two implementation notes; R10, R11, R12 and R13 approval with no findings; R14 two HIGH findings, numbered by the R2 ID they reopen; R15 one HIGH and one MEDIUM finding plus one nit; R16 approval with no findings; R17 one MEDIUM finding and two LOW notes; R18 and R19 approval with no findings) and reviewer B (R1 findings B1 to B16 plus one LOW list, B17; R2 findings RB1 to RB12; R3, R4 and R5
seven items each, R6 and R7 five items each, R8 three items, R9 five items, R10 two HIGH findings (plus three confirmations) R11 one HIGH and one MEDIUM finding, R12 one HIGH and one MEDIUM finding, R13 one HIGH and one MEDIUM finding, R14 one HIGH finding plus one confirmation, R15 two HIGH findings and one MEDIUM finding, R16 one HIGH and two MEDIUM findings, R17 one HIGH and one MEDIUM finding plus two confirmations, R18 two MEDIUM findings and one LOW note, and R19 one MEDIUM and one LOW finding plus one wording nit, numbered by the R2 IDs they reopen). R1 findings were checked against the cited
code at `c5753d2`, R2 to R5 findings at `f1697bc`, R6 findings at `4eddf5d`, R7 to R19 findings at `1e7523e`; v6 re-checked every cited site and count
at `4eddf5d` and v7 to v20 at `1e7523e`. The newest tables come first. Each older row records the
resolution of its round; where a later round found it partial, the later row names the change that supersedes it.

<details>
<summary>R19 reviewer A findings (approval, no findings)</summary>

- **(none):**
  - **Severity:** n/a
  - **Resolution:** Reviewer A approved v19 with 0 CRITICAL, 0 HIGH, 0 MEDIUM and 0 LOW findings; v20 changes only the reviewer B items below.

</details>

<details>
<summary>R19 reviewer B findings (1 MEDIUM, 1 LOW, 1 nit; relocated-BSS manifest and every-immediate rule confirmed resolved)</summary>

- **RB5/RB6 (R19, B, VA vs file offset across 8.2):**
  - **Severity:** MEDIUM
  - **Resolution:** The ELF layout check states `e_entry` in virtual-address coordinates: it must lie in `[vbase + text_off, vbase + text_end)` (`_start` at file offset 192 gives `0x4000c0`), and `[text_off, text_end)` is reserved for file-byte tiling and indexing; dumped placements are virtual addresses tiled at `va - vbase`, and header-prefix targets are stated as `[vbase, vbase + text_off)`. The data scan defines `S.DATA-ADDR = data_vaddr + 8j`, the virtual address of the word read from file offset `data_off + 8j`, so it compares directly with the virtual jump-table extents (8.2).
- **RB5/RB6 (R19, B, deleted-entry negative):**
  - **Severity:** LOW
  - **Resolution:** In 8.7 (r), derived-list equality is the sole expected rejection for deleting `(rt_mmap_tab BASE 8208)` from `data-objs`; the secondary `lea` claim is removed, since `rt_mmap_tab` immediately follows `rt_proc_tab` (`src/xa_comp_mod_mir.aln:1036`, packed consecutively by `src/xa_ir_asm_enc.aln:2031`) and the `lea` lands at its permitted one-past-end address.
- **RB5/RB6 (R19, B, `test-ri` wording):**
  - **Severity:** nit
  - **Resolution:** 8.2 states that the compact `test-ri` form for `0..127` (`xa-enc-testri8-raw`) is an 8-bit unsigned `test r8, imm8` that does not sign-extend, its other form a sign-extended `imm32`; the numeric comparison is unchanged.

</details>

<details>
<summary>R18 reviewer A findings (approval, no findings)</summary>

- **(none):**
  - **Severity:** n/a
  - **Resolution:** Reviewer A approved v18 with 0 CRITICAL, 0 HIGH, 0 MEDIUM and 0 LOW findings; v19 changes only the three reviewer B items below.

</details>

<details>
<summary>R18 reviewer B findings (2 MEDIUM, 1 LOW; fold chain, self `tailcall.rt`, detector entry and write-isolation boundary confirmed resolved)</summary>

- **RB5/RB6 (R18, B, relocated runtime BSS in `data-objs`):**
  - **Severity:** MEDIUM
  - **Resolution:** The rebuilt `data-objs` manifest (8.2) adds one derived `(SYM BASE SIZE)` entry for **every** runtime buffer that `xa-rt-bss-split` (`src/xa_ir_asm_enc.aln:2031`) relocates out of the file-backed stream, with `SIZE` its original zero-run length and `BASE` the final bound address `data_vaddr + rt-bss-base + off` that `xa-rt-bss-bind-labels` assigns after the user BSS (`:2049`, `:2082`, `:2083`), so honest references such as `rt_w1u_slot_addr`'s `sym-addr "rt_mmap_tab"` (`src/xa_air_rt_w1_uring.aln:35`) name a listed object. 8.7 (r) gains the relocated-BSS reference positive (an `fd-mmap-ro` program, accepted with the entry `(rt_mmap_tab BASE 8208)`) and its deleted-entry negative.
- **RB5/RB6 (R18, B, virtual-address coordinates):**
  - **Severity:** MEDIUM
  - **Resolution:** A **Coordinates** rule (8.2) states that `G`, every `BASE`, every manifest interval and every RIP-relative, data-word, `cdata` and immediate value are virtual addresses: file-backed RW data `[data_vaddr, data_vaddr + data-filesz)`, BSS `[data_vaddr + data-filesz, data_vaddr + data-memsz)`, with `data_vaddr = vbase + data_off` (`src/xa_ir_asm_enc.aln:2070`); `va - data_vaddr + data_off` (or `va - vbase` for code) is used only to index image bytes. The detector open-field range, the data-reference segment and the jump-table base range are restated in the same coordinates.
- **RB5/RB6 (R18, B, every immediate form):**
  - **Severity:** LOW
  - **Resolution:** The exclusive-write check rejects **any** immediate operand of any decoded instruction whose 64-bit effective immediate lies in `[G, G + 8)`: all three `mov-ri` widths (zero-extended `imm32`, sign-extended `imm32`, full `imm64`), `push-i` (`:592`), `imul-rri` (`:612`), ALU / `cmp` `r, imm` (`:155`), `test-ri` (`:1121`), `mov-mi64` (`:1052`), the GS / TC immediate stores (`:1093`, `:2513`) and shift counts, including the immediate of a permitted `cmp` / `test [rip + G], imm` read. Fixture (p) keeps the `mov eax, G` variant on the standard `0x400000` image and specifies the `mov rax, imm64` variant as a verifier unit test with synthetic `vbase >= 2^32` (so `xa-movri-size` legitimately selects `movabs`, re-encoding passes, and the flag check then rejects), plus `push-i` and `cmp rax, G` variants.
- **RB5/RB6 (R18, B, confirmations):**
  - **Severity:** n/a
  - **Resolution:** The `l.sym.addr` -> `l.i64.to.ptr` -> offset-0 `l.load` fold chain, the self `tailcall.rt` row, the incoming-only detector entry and the stated write-isolation trust boundary were confirmed resolved; no change.

</details>

<details>
<summary>R17 reviewer A findings (1 MEDIUM, 2 LOW; R16 detector entry and self-recursion confirmed resolved)</summary>

- **RB5/RB6 (R17, A, `mov-ri` bypass):**
  - **Severity:** MEDIUM
  - **Resolution:** Supersedes the `mov r64, imm64` bullet of R16: the exclusive-write check rejects every immediate-load `mov` (`mov-ri` in each encoding `xa-movri-size` / `xa-enc-movri-raw` select, `src/xa_ir_asm_enc.aln:134`, `:841`: zero-extending `mov r32, imm32`, which carries every static address of an image linked at `vbase = 0x400000`, `:1385`, `:2065`; sign-extending `mov r64, imm32`; `mov r64, imm64`) whose loaded value lies in `[G, G + 8)`. Negative (p) gains the `mov eax, G; mov qword [rax], 1` and `mov rax, imm64` variants. The claim is narrowed to "no instruction or data word directly names a flag"; an arithmetically computed address is stated to fall under the trust boundary (8.2, 8.7).
- **RB5/RB6 (R17, A, fold through the cast):**
  - **Severity:** LOW
  - **Resolution:** The unconditional fold matches `l.sym.addr` -> `l.i64.to.ptr` -> offset-0 `i64` `l.load`, allowing several casts and loads (merged with reviewer B item 2 below).
- **RB5/RB6 (R17, A, self `tailcall.rt`):**
  - **Severity:** LOW
  - **Resolution:** The `R` row and the self-target policy also cover an unguarded fixed-arity self `tailcall.rt`, lowered to `jmp start(f)` (`src/xa_be_x64_term.aln:1572`): its `(tail f)` is removed and nothing added. Fixture (q) gains a runtime-routine variant (8.2, 8.7).

</details>

<details>
<summary>R17 reviewer B findings (1 HIGH, 1 MEDIUM; detector entry and self-recursion confirmed resolved)</summary>

- **RB5/RB6 (R17, B, reserved flag storage):**
  - **Severity:** HIGH
  - **Resolution:** **Flag storage binding** (8.2): each `G` must lie in the file-backed RW bytes `[data_off, data_off + data-filesz)`, never in the BSS tail where `xa-rt-bss-split` (`src/xa_ir_asm_enc.aln:2045`) places the zero buffers of `xa-rt-bss-buffer-p` (`:2015`). The reviewer's "mmap slot table" is `rt_mmap_tab` (`src/xa_comp_mod_mir.aln:1036`, slots written through `rt_w1u_slot_addr`, `src/xa_air_rt_w1_uring.aln:33`, `:72`). The dump carries `data-args` and `data-objs (SYM BASE SIZE)`; the verifier regenerates the runtime data IR with the trusted `xa-air-m4b-rt-data-opts` (`src/xa_comp_mod_mir.aln:994`), lays it out with `xa-rt-bss-split` / `xa-pass1-data`, binds the result to the data bytes and requires `data-objs` to equal it. It checks pairwise disjointness and `G` = `BASE` of the dedicated `(rt_has_avx2_fma G 8)` / `(rt_has_f16c G 8)` entry, and that no walked marker range (GC static roots, `:998` to `:1009`) contains a flag. Every RIP-relative operand, data word and `cdata` value into RW data must name a non-flag object, apart from the permitted reads. The write-isolation assumption is stated exactly: verified code and trusted helpers write only within the object whose base they obtained, and user code forms no static address by arithmetic. New negative (r): detector fields aimed at `rt_mmap_tab + 8` (BSS), at the interior word `m4b_bench_ts0 + 8` (file-backed, also with a forged split `data-objs`), and an oversized flag entry, all rejected (8.2, 8.7).
- **RB5/RB6 (R17, B, fold chain):**
  - **Severity:** MEDIUM
  - **Resolution:** The isel fold is specified on the live def-use chain: `l.sym.addr` (`i64`, `src/xa_air_rt.aln:1954`, `src/xa_air_verify.aln:1624`), every use an `l.i64.to.ptr` (`src/xa_air_rt.aln:975`, a move on x86-64, `src/xa_be_x64_isel_b.aln:2052`), and every use of each cast the base of an offset-0 `i64` `l.load`. Shared intermediates after CSE are allowed (`rt_ffi_f64_dot_ptr_u`, `src/xa_air_rt_pal_ffi.aln:1456`, `:1467`), any other use of either intermediate is a compile-time error, and all 29 live `sym-addr "rt_has_avx2_fma"` sites have the form. New positive (s): `rt_ffi_f64_dot_ptr_u` compiled with the optional peephole disabled, both unshared and CSE'd, yields only `mov r, [rip + rt_has_avx2_fma]` with no `lea`. Compile-time negatives in (p) now cover misuse of the cast too (8.2, 8.7).
- **RB5/RB6 (R17, B, confirmations):**
  - **Severity:** n/a
  - **Resolution:** Incoming-only detector entry and the non-tail self-recursion policy were confirmed resolved; no change.

</details>

<details>
<summary>R16 reviewer A findings (approval, no findings)</summary>

- **(none):**
  - **Severity:** n/a
  - **Resolution:** Reviewer A approved v16 with 0 CRITICAL, 0 HIGH, 0 MEDIUM and 0 LOW findings; v17 changes only the three reviewer B items below.

</details>

<details>
<summary>R16 reviewer B findings (1 HIGH, 2 MEDIUM; all four R15 items confirmed resolved or accepted as scope)</summary>

- **RB5/RB6 (R16, B, flag write exclusivity):**
  - **Severity:** HIGH
  - **Resolution:** Outside the detector the only permitted references to the 8-byte words of `rt_has_avx2_fma` and `rt_has_f16c` are RIP-relative reads (`mov` / `cmp` / `test`); a RIP-relative write overlapping the word, a RIP-relative `lea` (in any item), a `mov r64, imm64` or an RW / RO data word or `cdata` relocation resolving into `[G, G + 8)` is rejected. Checked live: every `rt_has_avx2_fma` reader is the backend's `mov r11, [rip + G]` (`src/xa_be_x64_isel_b.aln:1128`) or the Alien-S offset-0 `(load i64 (i64->ptr (sym-addr ...)) 0)` idiom, never stored, offset or written through, and `rt_has_fsgsbase` (written via `store-rel`, `src/xa_air_rt_pal.aln:139`) is no FMA / F16C guard flag; W13-D makes the `l.sym.addr` arm fold that idiom to `mov r, [rip + G]` unconditionally and refuse any other use. The register-indirect trust boundary is stated precisely: unprivileged AIR cannot form a static-data pointer (`l.sym.addr` / `l.i64.to.ptr` are privileged ops, `src/xa_air.aln:1022`, `:972`, except `l.i64.to.ptr` under `(cap ffi)`), user MIR may `mov-ripr` only to `xpc_*` counters; the MIR verifier is **not** claimed to prove that register-indirect stores hit typed objects (it does not, `tools/ir_verify/xa_irv_mir.aln:2348`), and privileged runtime raw-pointer arithmetic is trusted. New negative (p): `lea rax, [rip + rt_has_avx2_fma]; mov qword [rax], 1` and a data word holding `rt_has_f16c`'s address, both rejected (8.2, 8.7).
- **RB5/RB6 (R16, B, detector offset-0 rule):**
  - **Severity:** MEDIUM
  - **Resolution:** The offset-0 rule now covers only incoming references: `call` / `jmp` / `jcc` from other items, fall-off, RIP-relative address operands (including `lea`) and `S` / `drefs` / jump-table data words; the detector's own pinned intra-item `jmp` / `jcc` edges (`.Lm4b_cpu_done`, `.Lm4b_cpu_chk_shani`, `src/xa_comp_mod_tramp.aln:278` onward, and the SHA-NI and F16C blocks) are exempt, and an honest-detector acceptance positive sits beside (n) and (o) (8.2, 8.7).
- **RB5/RB6 (R16, B, self-recursion):**
  - **Severity:** MEDIUM
  - **Resolution:** One self-target policy on both `A(f)` and `M(f)`: a direct self `call` / `call.u` (`call` of `f`'s label, `src/xa_be_x64_isel_b.aln:2945`) is `(call f)` on both sides, an `l.sym.addr` / `lea` of `start(f)` is `(addr f)`; a matching-arity effective-tail self call is an AIR `jump` to the self-target block (`src/xa_air_lower_plan.aln:869`) and an intra-item `jmp` / `jcc` (no edge on either side), a residual unguarded self `tailcall` lowers to `jmp start(f)` (`src/xa_be_x64_term.aln:1518`), an intra-item successor whose `(tail f)` its row removes, and a guarded one gives `(addr f)` plus `(tail rt_tail_guard)` as for any callee; an intra-item `call` to a nonzero offset is rejected. New positive (q): non-tail recursive `f` with a self-tail back-edge and a residual `tailcall f` variant, plus an interior-`call` negative (8.2, 8.7).

</details>

<details>
<summary>R15 reviewer A findings (1 HIGH, 1 MEDIUM, 1 nit; R14 label bypasses confirmed resolved)</summary>

- **RB5/RB6 (R15, A, `P0` scope):**
  - **Severity:** HIGH
  - **Resolution:** `P0` is seeded only by the W13-D FMA and F16C instructions `vfmadd*`, `vfnmadd*`, `vcvtph2ps` and `vcvtps2ph`, matching `xa-be-x64-fpx-preconds` and the MIR verifier rule; the machine feature guard maps `vfmadd*` / `vfnmadd*` to `rt_has_avx2_fma` and the F16C pair to `rt_has_f16c`. Non-FMA VEX `ymm` AVX / AVX2 code (`rt_w1x_*_avx` such as `rt_w1x_f64_add_avx`, and the AEAD / PQC leaves `rt_aead_chacha20_avx2`, `rt_ntt_avx2`, `rt_pqmul_avx2`, `rt_keccak4x_hw` gated by `rt_w1d_aead_hw_flags` / `rt_w1d_pqc_hw_flags`) is outside the claim and seeds nothing; 8.7 adds the non-FMA AVX2 positives asserting both absent from `P0` and `P'`; Section 15 records the rejected broad seeding (8.2, 8.7, 15).
- **RB5/RB6 (R15, A, data `addr` edges):**
  - **Severity:** MEDIUM
  - **Resolution:** `A(f)` and `M(f)` share the code-item domain: an `l.sym.addr` / `l.addr` gives `(addr g)` only for a tiled code item, the `addr rt_has_fsgsbase` / `addr rt_has_avx2_fma` rows are removed from `Syn`, a RIP-relative data-segment target is a data reference and no `M(f)` edge, and the flags move to the static `"rt_` scan's new data-symbol list (guard flags are bound from bytes by the canonical detector match), so an honest guarded or `call.ext` function passes T2 (8.2).
- **Nit (R15, A):**
  - **Severity:** LOW
  - **Resolution:** The leftover "block-label base shifted" phrase is removed from 8.7 fixture (g).

</details>

<details>
<summary>R15 reviewer B findings (2 HIGH, 1 MEDIUM)</summary>

- **RB5/RB6 (R15, B, edge scope):**
  - **Severity:** HIGH
  - **Resolution:** Confirmed as an intentional scope refinement, not a regression: the `(fpre avx2-fma)` verifier certifies byte-grounded ISA-precondition soundness plus T1 to T3 target-set completeness with zero label trust; non-`P'` call-versus-tail functional equivalence (the `xa-be-x64-rt-tailcall` rewrite, a deleted explicit `tail F` beside a remaining `jmp F`, the wrong-arm rewrite) is explicitly out of scope and pinned by the accepted documented-scope fixture; T2 keeps the R10 last-reference rejection. Recorded in 8.2 (scope paragraph) and Section 15 (rejected alternatives).
- **RB5/RB6 (R15, B, detector):**
  - **Severity:** HIGH
  - **Resolution:** The canonical `m4b_detect_cpu_features` match pins the item's length and every byte outside the open fields, including every internal `rel8` / `rel32` branch displacement, so its CFG is canonical and each set-to-1 block is reachable only through its CPUID / `XGETBV` checks; only the RIP-relative `disp32` fields (each resolving into the RW data segment, flag words 8-aligned, pairwise disjoint and overlapping neither `rt_cli_envp` nor `m4b_env_no_shani`) and the inter-item `call m4b_detect_sse42` are open; every transfer, `addr` edge, `S` / `drefs` word or jump-table slot into the detector must target offset 0. 8.7 adds (n) the internal-branch tamper to the set-to-1 block and (o) an `S` word (and a `lea`) naming an interior detector offset, both rejected (8.2, 8.7).
- **RB5/RB6 (R15, B, flag reads):**
  - **Severity:** MEDIUM
  - **Resolution:** Same resolution as the R15 A data-`addr` row: both sides compare only code-item targets (8.2).

</details>

<details>
<summary>R14 reviewer A findings (2 HIGH)</summary>

- **RB5/RB6 (R14, A, non-block labels):**
  - **Severity:** HIGH
  - **Resolution:** Withdrawn mechanism, not patched: block-anchored ownership (B1 to B8), its region partition and the `(blbl BASE)` record field are removed from 8.2 and from the `src/xa_be_x64.aln` row of 2.2 (the about 2,815 LOC estimate is unchanged; the field was a few lines of it). Labels in `MACH-INSTS` emit zero bytes, so no rule may read them; `(fpre avx2-fma)` soundness is now proved over the image bytes alone (8.2, closed entry set): `M(f)` is decoded from each tiled item's bytes with targets resolved from `rel` / `disp32` fields, guard dominance is evaluated on the byte-offset machine CFG with entry nodes at every materialized interior address, the guard's flag address is read from the canonical detection routine's store, `P0` and the least closure `P'` are computed over decoded edges (plus closure-only fall-off edges), and the rules are (a) no root in `P'`, (b) no data word or address into `P'`, (c) `P'` within the AIR-L `(fpre avx2-fma)` set, (d) T1 `Targets(M(f)) subset of Targets(A(f))`, T2 the converse, T3 recorded `edges = M(f)`, and `P'` disjoint from `RtSv`. The renamed-label branch swap is accepted only where it cannot reach `P'` (documented scope: 8.2 is the ISA-precondition verifier, not a translation validator), and its label-renamed unguarded-`jmp K` form is rejected exactly as the unrenamed one (8.2, 8.7).
- **RB5/RB6 (R14, A, stub labels):**
  - **Severity:** HIGH
  - **Resolution:** Same resolution: no stub region exists any more, so a fake `.Lsw_*` label cannot move a site; an unguarded `jmp` into `P'` is rejected by the byte-level guard and closure whatever labels surround it, and an extra `jmp F` to a helper outside `P'` is within the documented scope (target sets unchanged). The label-immunity fixture (g) of 8.7 inserts `(0 ".Lsw_fake")` before an unguarded `jmp K` and asserts the same `M`, entry nodes, guarded points and `P'` as without it (8.2, 8.7).

</details>

<details>
<summary>R14 reviewer B findings (1 HIGH; jump-table finding confirmed resolved)</summary>

- **RB5/RB6 (R14, edges):**
  - **Severity:** HIGH
  - **Resolution:** Resolved by the R14 A rows above: the renamed-label wrong-branch rewrite, the extra `.Lsw_*` jump licensed by an explicit tail elsewhere, and B7's acceptance of a deleted explicit tail all concern `call` versus `tail` placement for `rt_str_range_to_sym`, a helper that is never in `P'` (rule (d)); 8.2 now states that callee placement, kind and multiplicity are outside the verifier's claim, pins that scope with an asserted documented-scope fixture, and rejects every variant that creates an unguarded path into `P'`. T2 restores the R10 machine-side rejection of a callee that vanishes entirely (the `int3` fixture), so no previously rejected callee deletion is newly accepted. The R13 tampered `rt_str_range_to_sym` negatives that only changed the teardown shape or retargeted to another callee of `A(f)` are replaced by T1 and T3 negatives (8.2, 8.7).
- **RB5/RB6 (R14, jump tables):**
  - **Severity:** Closed
  - **Resolution:** Confirmed resolved by the reviewer (five-fact truncation rule and the masked fixture); unchanged.

</details>

<details>
<summary>R13 reviewer A (APPROVE, no findings)</summary>

- **None (R13, A):**
  - **Severity:** None
  - **Resolution:** Approved with 0 CRITICAL, 0 HIGH, 0 MEDIUM and 0 LOW findings; no change required.

</details>

<details>
<summary>R13 reviewer B findings (1 HIGH, 1 MEDIUM)</summary>

- **RB5/RB6 (R13, edges):**
  - **Severity:** HIGH
  - **Resolution:** Function-wide round-robin pairing (`Wit(f)`, W1 to W4) is replaced by **block-anchored ownership** (8.2): the final vector is partitioned into regions at the surviving live block labels `(0 BASE + b)` (`xa-be-x64-lower-blks-loop`, `src/xa_be_x64_term.aln:2362`, `xa-be-x64-block-label`, `:2511`, base from `xa-be-x64-reserve-blk-lbls`, `:2504`, recorded as a checked `(blbl BASE)` field), each region owning its head block plus the label-less fallthrough successors (dropped labels are fallthrough merges, `xa-be-x64-lv-split`, `src/xa_be_x64_opts_a.aln:259`), with shrink-wrap `.Lsw_*` / `.Lswm_*` stub regions owning none and the label naming checked against the AIR-L CFG. Per region and `F`: non-teardown jumps `<= e + x` (explicit tails owned by the region, plus bare explicit tails `xa-be-x64-fix-ext-jcc` may copy), all jumps `<= e + x + c` (one eligible call per block), every eligible call matched to its own region's `call F` or teardown site, unanchorable sites and doubly owned occurrences fail closed (B1 to B8). Verified that `xa-be-x64-dup-ret-jumps` copies the return suffix in place into the caller block (`opts_a:2124`) and `xa-be-x64-rt-tailcall` rewrites the call in place (`src/xa_be_x64_api.aln:725`), so a valid rewrite stays in its own block; shrink-wrap runs after the peephole (`api:1353`, `:1357`) and its `.Lswm_` copy of a checked fast call is emitted as `call F` (`src/xa_be_x64_opts_b.aln:1236`), so no production pass yields two rewrite sites for one call. The R13 attacks fail B3 and B5 (eligible call deleted in `B1`, teardown jump in `B2`) and B2 or B3 (extra non-teardown jump beside an explicit tail and a valid rewrite, `Exp != {}`); the duplicated-rewrite positive is replaced by the return-suffix-copy positive (with a dropped-label variant) and a shrink-wrap mini-frame positive, and both R13 negatives, a label-swap variant and the combined form are added (8.2, 8.7).
- **RB5/RB6 (R13, jump tables):**
  - **Severity:** MEDIUM
  - **Resolution:** The truncation sentence of 8.2 now lists five facts, rejected exactly when one is violated: ordered slot bytes, extent, dispatch bounds, **unclaimed target labels** (`xav-amir-check-unclaimed-jtbl-lbls`, `tools/ir_verify/xa_irv_mir_step.aln:1886`) or any other unchanged MIR CFG check, and `drefs = S`; acceptance is stated as violating none of the five, so the list and its qualification agree.

</details>

<details>
<summary>R12 reviewer A (APPROVE, no findings)</summary>

- **None (R12, A):**
  - **Severity:** None
  - **Resolution:** Approved with 0 CRITICAL, 0 HIGH, 0 MEDIUM and 0 LOW findings; no change required.

</details>

<details>
<summary>R12 reviewer B findings (1 HIGH, 1 MEDIUM)</summary>

- **RB5/RB6 (R12, edges):**
  - **Severity:** HIGH
  - **Resolution:** The surplus count `k(F) = rM(F) - tA(F)` is replaced by a verifier-built **owning-occurrence witness** `Wit(f)` of tuples `(rt-tc-rew mi blk idx F)`: each tuple links a teardown-shaped `jmp F` site `mi` to a **tail-return-eligible** AIR-L `call` / `call.rt F` occurrence (one destination, only `l.copy` / `l.nop` before `ret`, directly or through one `br` to a return block, the `xa-be-x64-dup-ret-jumps` shape that `xa-be-x64-rt-tailcall`, `src/xa_be_x64_api.aln:716`, matches), N-to-1 allowed (W1). With no explicit AIR `(tail F)`, every `jmp F` must be a witnessed site, so an unowned non-teardown `jmp F` is never excused (W2); a missing `(call F)` is excused only when every AIR-L call of `F` is eligible and owns a shaped site (W3). Attack A (non-tail call deleted, surplus teardown jump elsewhere) fails W3, attack B (extra non-teardown jump beside a valid rewrite) fails W2; the witness is built by the verifier because the x86-64 record has no `imap`, and residual reshaped cases fail closed under the zero-rejection corpus selftest. Both negatives and a duplicated-rewrite positive added (8.2, 8.7).
- **RB5/RB6 (R12, jump tables):**
  - **Severity:** MEDIUM
  - **Resolution:** Masked-dispatch truncation acceptance is qualified on every unchanged MIR CFG check, citing `xav-amir-check-unclaimed-jtbl-lbls` (`tools/ir_verify/xa_irv_mir_step.aln:1886`): each `xjta_*` / `xjtd_*` label must stay claimed by a retained slot. The `N' = B` positive, the `N' = B - 1` negative and the (c) bounds negative repeat target labels across slots so every label stays claimed, isolating `xav-amir-jtbl-bounds-err` (8.2, 8.7).

</details>

<details>
<summary>R11 reviewer A (APPROVE, no findings)</summary>

- **None (R11, A):**
  - **Severity:** None
  - **Resolution:** Approved with 0 CRITICAL, 0 HIGH, 0 MEDIUM and 0 LOW findings; no change required.

</details>

<details>
<summary>R11 reviewer B findings (1 HIGH, 1 MEDIUM; every other rule confirmed closed)</summary>

- **RB5/RB6 (R11, edges):**
  - **Severity:** HIGH
  - **Resolution:** The function-wide set excuse is replaced by per-callee, per-occurrence ownership: with `tA(F)` the explicit `(tail F)` AIR occurrences, `rM(F)` the teardown-shaped `jmp F` sites (the `xa-be-x64-rt-tailcall` result shape, `src/xa_be_x64_api.aln:716`) and `k(F) = rM(F) - tA(F)`, `F` is in `Tl(f)` only when `k(F) >= 1`, so a missing `(call F)` is excused only by a shaped site left after every explicit tail owns one. The mixed-site case (non-tail `call.rt F` in `B1` deleted, explicit `tailcall.rt F` in `B2` kept) gives `k = 0` and is rejected unconditionally. Block-scoped matching and call-side conservation are shown unavailable or unsound for valid code (no x86-64 `imap`; `xa-be-x64-dup-ret-jumps`, shrink-wrap mini-frame call copies, dead-block deletion), every pass that copies or deletes a call or jump is shown not to change `rM`, and the residual reshaped cases fail closed under the zero-rejection corpus selftest. Mixed-site negative and positives added (8.2, 8.7).
- **RB5/RB6 (R11, tables):**
  - **Severity:** MEDIUM
  - **Resolution:** The truncation guarantee is narrowed to truncations that violate the ordered slot bytes, the file-backed extent or the proven dispatch bound; a masked dispatch (`src/xa_be_x64_term.aln:655`, no full-span guard) with proven bound `B <= N' < N` accepts a manifest shortened to `N'` with matching retained slots and `drefs = S`, which is stated as sound; masked truncation positive (`N' = B`) and negative (`N' = B - 1`) added (8.2, 8.7).
- **All other R11 items:**
  - **Severity:** Closed
  - **Resolution:** Confirmed resolved by the reviewer; unchanged.

</details>

<details>
<summary>R10 reviewer A (APPROVE, no findings)</summary>

- **None (R10, A):**
  - **Severity:** None
  - **Resolution:** Approved with 0 CRITICAL, 0 HIGH, 0 MEDIUM and 0 LOW findings; no change required.

</details>

<details>
<summary>R10 reviewer B findings (2 HIGH; RB1, ELF/BSS and RB3/RB4 confirmed resolved)</summary>

- **RB5/RB6 (R10, edges):**
  - **Severity:** HIGH
  - **Resolution:** The post-isel runtime tail-call rewrite (`xa-be-x64-rt-tailcall`, `src/xa_be_x64_api.aln:716`, run by `xa-be-x64-steady-peep`, `:692`, from the production `xa-be-x64-peephole-sv`, `src/xa_be_x64_opts_b.aln:246`) is modelled on the final vector: a `jmp F` is a rewritten site only for `F` in the verifier's copy of `xa-be-x64-peep-rt-sv-p` (`src/xa_be_x64_peep.aln:697`), directly after the exact `xa-be-x64-rtc-epi` teardown shape, in a function passing the observable steady-peep gates; `M(f)` and `A(f)` are compared by two inclusions that admit `(tail F)` only where `A(f)` calls `F` and excuse a missing `(call F)` only by that `(tail F)`, so no forbidden tail is admitted and no callee is dropped; recorded `edges` must equal `M(f)` (final kinds). A production-pipeline `rt_str_range_to_sym` positive and three tampered negatives are added, and the recorded-`edges`-only negatives are relabelled `recorded edges != M(f)`, with a separate machine-side `M(f) != A(f)` negative (8.2, 8.7).
- **RB5/RB6 (R10, tables):**
  - **Severity:** HIGH
  - **Resolution:** The jump-table negatives are split into three single-fault fixtures: image-only slot mutation (ordered manifest byte check), `drefs`-only omission (`drefs = S`) and a shortened manifest on a guarded dispatch whose proven bound `N` exceeds `N - 1`, never a masked direct-register dispatch (`src/xa_be_x64_term.aln:655`) (`xav-amir-jtbl-bounds-err`); the extent wording is restricted to words outside **every** bound table's extent, with an adjacent-table positive (8.2, 8.7).
- **RB1, RB5/RB6 (BSS), RB3/RB4 (R10):**
  - **Severity:** Closed
  - **Resolution:** Confirmed resolved by the reviewer; unchanged.

</details>

<details>
<summary>R9 reviewer A (APPROVE, two implementation notes)</summary>

- **Notes (R9, A):**
  - **Severity:** LOW
  - **Resolution:** Both implementation notes coincide with reviewer B's RB5/RB6 (R9) edge and jump-table items and are resolved by the same changes (8.2, 8.7).

</details>

<details>
<summary>R9 reviewer B findings (3 HIGH, 2 MEDIUM)</summary>

- **RB5/RB6 (R9, edges):**
  - **Severity:** HIGH
  - **Resolution:** `A(f)` is a per-occurrence union, `edges(o) = (E(o) \ R(o)) U Syn(o)`, `A(f) = (U edges(o)) U FnEdges(f)`, so a removal at one occurrence never cancels another occurrence's edge; `xav-x64-lower-edges` adds the framed sandbox loop-header cold `call rt_sandbox_fuel_err` (`src/xa_be_x64_isel_a.aln:133` to `:144`, emitted by `src/xa_be_x64_term.aln:2367`) and the above-`i32` frame guard `tail rt_sb_stack_err` (`:175`); the selftest adds mixed-site `call.rt rt_w1d_in_nursery`, frameless and framed loop-header and three frame-size fixtures (8.2, 8.7).
- **RB5/RB6 (R9, tables):**
  - **Severity:** HIGH
  - **Resolution:** Jump-table verification names what each check proves: `xav-elf-jmap` / `xav-amir-build-jtbl-map` bind only the deduplicated successor set (`xav-amir-resolve-jtbl-tgts`, `tools/ir_verify/xa_irv_mir_step.aln:1482`); the MIR policy load-site and bounds checks (`tools/ir_verify/xa_irv_mir_policy.aln:195`, `:215`) prove `index < N`; slot bytes `base + 8*i`, `0 <= i < N`, are bound from the original ordered manifest with duplicates (`xav-elf-slots-rev`, `tools/ir_verify/xa_irv_elf_bind.aln:81`). No exact extent is claimed: an appended code word is caught by `drefs = S` and is never a slot, non-code bytes past `base + 8*N` are unreachable; duplicate, appended-word and over-bound fixtures (8.2, 8.7).
- **RB1 (R9):**
  - **Severity:** HIGH
  - **Resolution:** The `(rt trap-user)` rejection covers backend-introduced `(rt ...)` calls only; an explicit AIR call to `rt_b_error` (`rt_w1s_pl_err`, `src/xa_air_rt_w1_sys_gc_b.aln:2306`, `call-void` lowered to an AIR `call` by `src/xa_air_rt.aln:1438`) validates through `(air BLK IDX main)`, with a positive and a relabel negative (5.5, 5.6).
- **RB5/RB6 (R9, BSS):**
  - **Severity:** MEDIUM
  - **Resolution:** The self-rebuilding in-range `p_memsz` negative is replaced by independently invalid ones: RW `p_memsz < p_filesz`, RX `p_memsz != p_filesz`, a tampered non-size header field or padding byte, an RX segment enlarged over untiled bytes, and trailing file bytes (8.7).
- **RB3/RB4 (R9):**
  - **Severity:** MEDIUM
  - **Resolution:** §7.4 restores the emitter rule for **any** intentional inline `.text` data, decoding or not (verified layout metadata first), kept distinct from the linker's linear-decode guarantee (7.4).

</details>

<details>
<summary>R8 reviewer A findings (1 HIGH, 1 nit)</summary>

- **RB5/RB6 (R8, A):**
  - **Severity:** HIGH
  - **Resolution:** `--image` no longer reuses `xav-elf-packed-layout` / `xav-elf-load-p` (`tools/ir_verify/xa_irv_elf_bind.aln:25`, `:15`), which require `p_filesz == p_memsz` and `data-size % 8 == 0` and so reject every production-linked image with BSS; W13-0 adds `xav-elf-image-layout` over the generalized `xav-elf-load2-p` (separate `filesz` and `memsz`): the RX load needs `p_filesz == p_memsz == codeend`, the RW load allows `p_memsz >= p_filesz` with no alignment requirement, the scan covers the aligned words of `[data_off, data_off + (p_filesz & ~7))` and the rebuilt 192-byte header prefix carries the exact parsed `p_filesz` / `p_memsz`; a positive with a nonempty BSS tail and an unaligned `p_filesz`, plus layout negatives (2.2, 4.1, 8.2, 8.7).
- **Nit (R8, A):**
  - **Severity:** LOW
  - **Resolution:** The sole-read arm of `xa-obj-wasm-pp-rw-get` is described as its second `cond` clause (the first one with `v == pend`) (11.1).

</details>

<details>
<summary>R8 reviewer B findings (2 HIGH, 1 MEDIUM; RB9/RB11 and Pillar C closed)</summary>

- **RB1 (R8):**
  - **Severity:** HIGH
  - **Resolution:** A checked forwarding-trap origin `(rt trap-user)` joins the `(rt KIND)` set and the A-CSP-1 inventory, with a trap table separating it from `(rt trap)`: it is accepted only on the single `bl rt_b_error` of the hot `main` range of a `trap user` terminator (`src/xa_be_a64_term.aln:1478`), preceded by the argv staging and followed by the scrub and the forwarding epilogue; the `trap user` positive must pass both the `EXIT = forward` check and A-CSP-1, with origin-swap and deletion negatives (5.5, 5.6).
- **RB3/RB4 (R8):**
  - **Severity:** MEDIUM
  - **Resolution:** §7.4 no longer says the linker establishes the pure-code invariant from the bytes or that step 1 admits no inline data: the pure-code `.text` invariant is an emitter property throughout, the linker check claims only the exact linear-decode guarantee, and the checked boundaries (definitions and relocation fields) are distinguished from control-flow targets, which steps 1 to 4 do not enumerate; the `0F 1F 80` negative now states that the 7-byte `nop` consumes the `E8` and three `rel32` bytes, so the 4-byte relocation straddles its end (7.4, 7.6, 14, 15).
- **RB5/RB6 (R8):**
  - **Severity:** HIGH
  - **Resolution:** Parser: as RB5/RB6 (R8, A). Tables: the existing binder's jump-table binding is preserved (`xav-elf-jmap`, `tools/ir_verify/xa_irv_elf_bind.aln:134`, through `xav-amir-build-jtbl-map`: base, extent and ordered slots bound to the indirect jump, then slot-for-slot equality with the image words) and the scan `S` is its completeness cross-check over every non-executable segment; `drefs` uses the same three-field schema `(DATA-ADDR TARGET-ITEM TARGET-ADDR)` as `S`. Edges: `A(f) = (E(f) \ R(f)) + Syn(f)` against `M(f)` read from the final instruction vector, with edge kinds `call`, `tail`, `cjmp` and `addr`; the table `xav-x64-lower-edges` adds `unreachable -> rt_err_type`, `h.catch-ret -> rt_unwind_return` (tail, or `cjmp` plus `rt_arena_unwind_to` with 2 or more values), every guard, trap and prologue transfer, and removes the inlined one-destination `call.rt rt_w1d_in_nursery` / `rt_w1d_vec_writable` (`src/xa_be_x64_isel_a.aln:2583`, fused form at `src/xa_be_x64_term.aln:1317`) and the rekinded guarded and variadic tail calls; the selftest runs over every arm of both x86-64 dispatchers on both sides of each predicate, the runtime templates and the corpus, plus a static scan of every `"rt_` literal in the four backend files (2.2, 4.1, 8.2, 8.7).

</details>

<details>
<summary>R7 reviewer A findings (approval, no findings)</summary>

Reviewer A approved v7 with no CRITICAL, HIGH, MEDIUM or LOW finding. v8 keeps every rule it approved; the R7
reviewer B resolutions below only add the missing exits, receive forms, guarantees and fixtures.

</details>

<details>
<summary>R7 reviewer B findings (3 HIGH, 2 MEDIUM)</summary>

- **RB1 (R7):**
  - **Severity:** HIGH
  - **Resolution:** `EXIT` now has exactly three values matching the live AArch64 lowerings: `rejoin`, `noreturn` (`bl` of a noreturn `rt_*` routine plus `brk #0`) and `forward`, the `trap user` lowering of `src/xa_be_a64_term.aln:1478` (`bl rt_b_error`, the stage-slot scrub and the `xa-be-a64-emit-mv-fwd-epilogue` forwarding epilogue ending in `ret`, `:275`), admitted only on the `main` path of `trap user`, with `RESULTS = {}`; the nonexistent `l.div` / `l.rem` names are replaced by the registered `l.sdiv`, `l.udiv`, `l.srem` and `l.urem` (one lowering, `xa-be-a64-emit-divrem`), with a positive for each; every `nil` arm of a dynamic multi-value receive (`.Lmv8n_`, `.Lmvsng_`) and the lane `k >= 8` load anchor at either a register write (`movz` / `mov`, or a direct `ldr Xr`) or a frame store (`str` / `stur` of `x16`), as `xa-be-a64-store-const-xloc` (`src/xa_be_a64_abi.aln:1429`) emits, with register-allocated and spilled positives and `forward`, wrong-register and wrong-slot negatives (5.5, 5.6).
- **RB3/RB4 (R7):**
  - **Severity:** HIGH
  - **Resolution:** The x86-64 `__air_w_` check now states its exact guarantee: `[0, |text|)` is one uninterrupted linear decode, every definition starts on a boundary of it, every relocation field lies inside the trailing field of one decoded instruction and every `__air_w_` field is the `rel32` of an `E8` / `E9` at `off - 1`; the overstated claim that any inline data word fails is dropped (eight `0x90` bytes are accepted, which is sound for the patched bytes), and the pure-code invariant is kept as an emitter property; the inline-data negatives inject `FF FF FF FF FF FF FF FF` (invalid `FF /7`, step 1) and `0F 1F 80` before an `E8` call (a 7-byte `nop` swallows the definition and the relocation, steps 2 to 4), and an 8-byte `nop` positive pins the boundary (7.4, 7.6).
- **RB5/RB6 (R7):**
  - **Severity:** HIGH
  - **Resolution:** The `--image` check validates the canonical ELF header prefix `[0, text_off)` (64-byte header, two `Phdr`s, 16 zero bytes; `text_off = 192`, `xa-elf-code-off`) of the RX segment that the writer maps from file offset 0 (`src/xa_ir_asm_enc.aln:2093`, `tools/ir_verify/xa_irv_elf_bind.aln:45`) and tiles only `[text_off, text_end)`; the 3-PHDR note layout fails closed; the data-word scan over every 8-byte-aligned word of every non-executable segment against every tiled item's `[start, end)` is the authority: `drefs` must equal its result, its targets seed the closure, words into the header prefix or a gap are rejected and words into `P'` are rejected; AIR-side edges include the backend-synthesized runtime edges of the closed table `xav-x64-synth-edges` (`rt_div_zero` of the divide family at `src/xa_be_x64_isel_a.aln:816`, `rt_alloc` slow paths, `rt_call_clo`, tail guards, arena calls, trap routines, prologue guards), checked against the backend by a selftest, with omitted-table-word, header and synthesized-edge negatives (8.2, 8.7).
- **RB9/RB11 (R7):**
  - **Severity:** MEDIUM
  - **Resolution:** The terminator-row fixture's `local.tee` variant gives `x` a second read so `xa-obj-wasm-pp-rw-get` (`src/xa_obj_wasm.aln:744`) must fold the pair into `local.tee x` (opcode `0x22` asserted at the row); a separate sole-read variant, in which the peephole deletes both `local.set x` and `local.get x`, checks that the row is remapped onto the next surviving instruction (11.1).
- **Pillar C (R7):**
  - **Severity:** MEDIUM
  - **Resolution:** 7.1 lists the exact quantities `xa-air-lin-eval-stk` (`src/xa_air_lower_h2l_flow.aln:2322`) checks with `xa-air-lin-ok-p`: the literal `k` and the updated accumulator `c0 + sc*k` (never `sc*k` alone), the updated coefficient `c + sc` in `xa-air-lin-add-term`, the negated scale of a subtraction, the multiplier literal and `sc*m`, and the difference constant and negated coefficients of `xa-air-lin-sub`; W13-C adds no stricter subset, pinned by an accept and reject selftest (7.1).

</details>

<details>
<summary>R6 reviewer A findings (approval, 1 nit)</summary>

- **Nit (R6, A):**
  - **Severity:** LOW
  - **Resolution:** The R5 rebase row now states the W13-C projection of `src/xa_air_lower_h2l_flow.aln` as `2,980 -> 2,966`, matching Section 2.2 (17).

</details>

<details>
<summary>R6 reviewer B findings (3 HIGH, 2 MEDIUM)</summary>

- **RB1 (R6):**
  - **Severity:** HIGH
  - **Resolution:** Path obligations `(EXIT RESULTS READS)` per (instruction, path), with `EXIT` read from the machine code: a `noreturn` path (the `rt_div_zero` range of `l.sdiv`, `src/xa_be_a64_isel_a.aln:855`, other cold-tail traps, the AIR `trap` terminator) carries no result anchor and only the operand reads its range consumes (none for `l.sdiv`, whose divisor is read by the `cbz` guard on `main`); a dynamic multi-value receive anchors result 0 and FP results at the call and GPR lanes `>= 1` at the checked receive operations of `xa-be-a64-emit-mv-gpr-recv-core` (`:2114`): the `csel ..., gt` of the branchless and branching receivers, the `[x28 + 232 + 8*(k-8)]` loads and the `nil` stores of the `.Lmv8n_` and `.Lmvsng_` arms, with `mvret` tokens that no use or anchor may name; `l.sdiv`, multi-value `call.clo` and 9-result positives and anchor, `EXIT` and receive negatives (5.5, 5.6, 15).
- **RB3/RB4 (R6):**
  - **Severity:** HIGH
  - **Resolution:** The object-supplied `TEXT_REGION` table and the `XAO9` form are withdrawn. The x86-64 check relies on the pure-code `.text` invariant, verified on `origin/main` (jump tables, `f64` boxes, strings and literal words go to the data stream; the only raw text words are complete VEX instructions padded with `nop`; `align16` pads with `nop`s), and enforces it itself: the whole `.text` of the importer and of the provider is decoded linearly from offset 0 to its end, every text definition (the alias included) and every relocation field must fall on or inside decoded instructions, and an `__air_w_` relocation must be the `rel32` of an `E8` / `E9` at a decoded boundary; zero data regions are admitted; a decoder selftest covers every encoder opcode; inline-data, forged-symbol and container negatives (2.2, 4.1, 7.4, 7.6, 14, 15).
- **RB5/RB6 (R6):**
  - **Severity:** HIGH
  - **Resolution:** `rt-air-v1` describes every linked runtime routine (the selector's kept set), every non-AIR code stub (`_start` and the trampolines of `src/xa_comp_mod_tramp.aln`, `:157`), the selector's core, error and static roots (`src/xa_comp_mod_m4b.aln:1503`, `xa-air-rt-shake-core-roots`) and the code-pointer data words; the verifier seeds the closure from `e_entry`, every stub, every user function, the roots and the data words, tiles every executable `PF_X` segment of the image exactly (padding only `nop` / `int3`), scans every aligned data word for member addresses, and computes `P'` and the caller and address rules over all tiled code, so no executable byte is uninspected; tiling, stub, root and data-word negatives (4.1, 8.2, 8.7, 14, 15).
- **RB9/RB11 (R6):**
  - **Severity:** MEDIUM
  - **Resolution:** A row denotes the first instruction emitted by the lowering of its instruction or terminator (`ret` value push, `xa-be-wasm-emit-ret` `src/xa_be_wasm_isel.aln:1929`; `br` condition push; `switch` first scrutinee push of the compare chain, `:2069`; `jump` first edge copy or `br`); `br_table` belongs only to the function-level dispatcher (`:2495`, no row); `(tbr)` is the bounds-trap placeholder; an empty lowering gets no row; the terminator fixture tests those sequences through the `local.tee` fold, trap wrapping and shaking (11.1).
- **Baseline (R6):**
  - **Severity:** MEDIUM
  - **Resolution:** Rebased on `1e7523e`: 185 modules (`#621` adds `src/xa_air_opt_loop_bw.aln`), 186 after W13-0; 69 AIR files, 140,085 LOC; ledger +4,081 (+2.91%, `+18` for `xa-air-wproof-lin-canon`), hard cap `+28,017`; moved line numbers and sizes refreshed; `docs/README.md` lists Pillars B, C and D as landed. Section 7.1 separates the pure Pillar C normalizer (`xa-air-lin-eval-stk`, `-add-term`, `-sub`, `-ok-p`, plus the canonical sort of `xa-air-wproof-lin-canon`) used for W3 equality and peer checks from the local BCE updaters `xa-air-lin-cmp-fact` (`:2428`) and `-record-ge`, which only the consumer uses to seed bounds from a certified fact; W13-C certifies only the intersection of the `len-lin` schema with the `xa-air-lin-ok-p` bound and the normalizer's term, depth and step limits (header, 1, 2.1, 2.2, 2.3, 7.1, 7.2, 7.5, 14).

</details>

<details>
<summary>R5 reviewer A findings (1 HIGH)</summary>

- **RB1 (R5, A):**
  - **Severity:** HIGH
  - **Resolution:** `imap` records per-path half-open ranges `(AIR-BLK AIR-IDX PATH MACH-START MACH-END)`: hot ranges tile each block in AIR order, cold ranges (`slow`, `(rt-cold K)`) tile the appended cold tail of `xa-be-a64-emit-fn-body-ex` (`src/xa_be_a64_api_b.aln:1076`), each entered only by a branch from its owning hot range and ending in `b` back to it or in a noreturn trap; `(rt KIND)` calls may sit in hot or cold ranges of their owner; the `call.clo` entry is conditional on the exact predicate `argc <= 8 && |dsts| <= 1 && all GPR args` (`src/xa_be_a64_isel_b.aln:54`): `fast` (hot `blr x16`, `cbnz` arity dispatch for `argc = 0`, `cmp` / `b.ne` otherwise) plus `slow` (cold `bl rt_call_clo`) when true, one `main` inline `bl rt_call_clo` when false; positives for `argc = 9`, multi-value and `f64`-argument single-path `call.clo` and a multi-block function with `l.alloc`, `call.clo` and `l.sdiv` cold ranges; predicate and tiling negatives (1.2, 5.5, 5.6).

</details>

<details>
<summary>R5 reviewer B findings (2 CRITICAL, 4 HIGH, 1 MEDIUM)</summary>

- **RB1 (R5):**
  - **Severity:** CRITICAL
  - **Resolution:** Connected lowering patterns: inside each (instruction, path) range every bound operand read must reach every result anchor that depends on it through the range's fresh-token graph, and every non-glue instruction must lie on such a chain, so a disconnected defining instruction is rejected; the conditional `call.clo` predicate, `cbnz` dispatch for `argc = 0` and single-path lowering as in RB1 (R5, A); A-CSP-6 admits the `call.clo` dispatch's scratch use; independent AIR liveness, the two-way site inventory and checked Tier-2 copy-def unchanged (5.5, 5.6, 6.2).
- **RB2 (R5):**
  - **Severity:** CRITICAL
  - **Resolution:** Twins carry `(wproof-body twin (entry (I FACT) ...))`, written from the certificate table and backed by a witness for each entry fact on every incoming `wproof` site; an entry-parameter W3 clause passes only when its fact equals the twin's entry fact on that parameter after peer renaming through the site's operand positions and Pillar C normalization (same struct, `K`, coefficients and peer parameters), never on the tag alone; `(wproof-body ...)`, `(fpre ...)` and `h-final` reserved in the function-attribute parser `xa-air-parse-fn-attrs-loop` (`src/xa_air_fmt.aln:1079`) as well as the trailing-clause parser (`:333`); fact, peer and forged-entry negatives (2.1, 4.1 item 11, 7.5, 7.6).
- **RB3/RB4 (R5):**
  - **Severity:** HIGH
  - **Resolution:** x86-64 decoding starts only at an emitter-produced code-boundary table (`TEXT_REGION code|data` lines, `XAO9` slot 27) that the shard validates against the object bytes (starts at 0, sorted, tiles `[0, |text|)`, every `code` region decodes exactly to its end, every symbol on a boundary) before mapping a relocation to its containing region; objects with `__air_w_` relocations and no table are rejected; AArch64 also requires the packed kind `CALL26` / `JUMP26` (`tools/xao_linker/xa_xao_elf.aln:1885`) to match the decoded `bl` / `b`; forged-region, missing-table and kind negatives (1.3, 2.2, 4.1 items 1 and 12, 7.4, 7.6).
- **RB5/RB6 (R5):**
  - **Severity:** HIGH
  - **Resolution:** `rt-air-v1` is mandatory in every x86-64 `-v2` dump whose user module references any runtime routine (ordinary user-module dumps from `src/xa_comp_mod_mprelude.aln:2016` included) and holds the runtime call closure with each routine's AIR-L body, selected machine code, `AIR-SHA`, `MACH-SHA` and edges; the verifier re-derives AIR and machine edges, recomputes the closure, and binds every routine's re-encoded bytes to the linked image (`--image`, fail closed without it); `P'` is computed over the image's code; omitted-section, dropped-edge and consistently forged body negatives (4.1 item 6, 8.2, 8.7, 13).
- **RB7 (R5):**
  - **Severity:** HIGH
  - **Resolution:** Forward value-token dataflow requires `x8 = entry(x30)` on every incoming CFG edge of every `bl xa_xpad_*` (fallthrough, branches, jump-table entries, label aliases); adjacency of `mov x8, x30` is still required but never sufficient; CFI replay per incoming edge; direct-to-`bl` negative (10.2).
- **RB8 (R5):**
  - **Severity:** HIGH
  - **Resolution:** `def` anchors are `(MACH-IDX, RES-POS)` with the pattern's location for that result position, so an outlined two-result `l.cas` binds `(bl, 0, x0)` and `(bl, 1, x1)`; a fixture positive in W13-A and a compiler-produced two-result CAS through the unified `-v2` gate in W14-D; wrong-position negatives (5.5, 5.6, 12.1).
- **RB9/RB11 (R5):**
  - **Severity:** MEDIUM
  - **Resolution:** WASM rows are also captured at terminator emission in `xa-be-wasm-emit-blk` (`src/xa_be_wasm_isel.aln:2438`) from `xa-air-term-src` (printed at `src/xa_air_fmt.aln:1514`); a terminator-only fixture checks final Code offsets of `return`, `br_if` and `br_table` rows through peephole folding, trap wrapping and shaking; headroom `<= +25` (2.2, 4.3, 11.1).
- **Rebase:**
  - **Severity:** n/a
  - **Resolution:** Rebased on `4eddf5d`: 184 modules (Pillar C added two), 197 opcodes, 138,603 AIR LOC; W13-C moves its `src/xa_air_lower_h2l_flow.aln` bodies to `lower_tvec` (2,980 -> 2,966), reuses the landed Pillar C arithmetic, drops the already-landed `bclo-table` split; ledger +4,063 (+2.93%), opcodes 197 -> 202; every `lib/` path uses the flattened layout (header, 1, 2.1, 2.2, 2.3, 7.1, 7.6).

</details>

<details>
<summary>R4 reviewer A (approved; 0 findings)</summary>

Reviewer A approved v4 without findings. The v5 changes below only add checks, tests and ownership; none relaxes a
rule that review relied on.

</details>

<details>
<summary>R4 reviewer B findings (2 CRITICAL, 4 HIGH, 1 MEDIUM)</summary>

- **RB1 (R4):**
  - **Severity:** CRITICAL
  - **Resolution:** Checked lowering relationships: the verifier's own lowering-role table `xav-a64-csp-lower-roles` binds each `def` / `use` to the opcode and operand field that implement the AIR result or operand index, not merely to an instruction in the range; tokens of bound values are named `val(v)`; multi-path origins: one `call.clo` maps both its `fast` `blr x16` and its `slow` `bl rt_call_clo` (`src/xa_be_a64_isel_b.aln:80`) to the same AIR index, with per-path `def` / `use`; checked copy-only definitions for register parameters, same-class `l.bitcast` / `l.mov` and the Tier-2 `ldr` from `[fp + 16 + 8J]`, which is the parameter's `def`; x86-64 uses its own role table; positives and role-mismatch negatives (5.5, 5.6, 6.2, 6.7).
- **RB2 (R4):**
  - **Severity:** CRITICAL
  - **Resolution:** Checked bodies never retain entry-parameter W3 retargets: bodies are tagged `(wproof-body checked)` or `(wproof-body twin)` (reserved in input), a checked body retargets only on an independent local W1/W2 (or local `body_0` W3) witness, and revalidation fails an entry-parameter W3 clause outside a twin; induction over edges into twins; SCC-edge demotion negative for mutually recursive `f` / `g` (4.1 item 11, 7.5, 7.6).
- **RB3/RB4 (R4):**
  - **Severity:** HIGH
  - **Resolution:** The `(abi CONVS ...)` clause attaches whenever the callee carries `raw-f64-v2` **or** `raw-mv`, including a standalone `raw-mv` callee with ordinary parameters, and is checked against the callee header; the `__air_w_` relocation check moved to `xal-check-obj-abi-rels` over the final packed relocation tables of every linked object (fresh or decoded from XAO7 / XAO8, `tools/xao_linker/xa_xao_objects.aln:1484`), beside `xal-check-obj-uniq-rels` (`tools/xao_linker/xa_xao_elf.aln:2327`) before the patch loops; x86-64 requires a decoded instruction boundary at `off - 1` from the containing function start; packed-input and false-`E8` negatives (1.3, 2.2, 4.1 item 1, 6.2, 6.7, 7.4, 7.6).
- **RB5/RB6 (R4):**
  - **Severity:** HIGH
  - **Resolution:** Memoized whole-runtime `xa-air-rt-fpre-table` carried into the generator plan (`tests/air_m4b_gen_templates.aln:96`, `:796`), per-routine legalization and the live path; shard `(fpre ...)` records parsed by the template reader and checked by `make templates-check`; W13-D owns the generator and reader; the offline checker establishes the closed entry set over a mandatory whole-runtime `rt-air-v1` dump section (routine set equal to the label table, internal symbols, no address references, every caller checked); S8-W: exact-byte check of both masks, a pure mask exchange stated as semantically equivalent, and an asymmetric lane-weighted vector for lane permutations (2.1, 2.2, 4.1 item 6, 4.2, 8.2, 8.7, 13).
- **RB7 (R4):**
  - **Severity:** HIGH
  - **Resolution:** AArch64 pad verifier requires `mov x8, x30` immediately before the pad `bl`, with `x30` still `entry(x30)` there; CFI replay starts before the transfer; negatives delete or alter the `mov` and clobber `x30` earlier (10.2).
- **RB8 (R4):**
  - **Severity:** HIGH
  - **Resolution:** Conservative all-caller-saved clobber contract for outlined atomics, matching call bit `2` in `src/xa_air_ra_live.aln:1500` and `xa-air-ra-build-clob-map` (`src/xa_air_ra_alloc.aln:528`) with zero RA change; the narrower helper set is a body property only; `l.cas` / `l.xadd` / `l.xchg` (4 and 8 bytes) admitted as AIR call origins of `csp-v1` with fixed helper names, so W14-D passes the unified `-v2` gate (4.3, 5.5, 12.1).
- **RB9/RB11 (R4):**
  - **Severity:** MEDIUM
  - **Resolution:** WASM source rows are captured at instruction selection (`xa-be-wasm-emit-insts`, `src/xa_be_wasm_isel.aln:2447`, W14-C-owned in Wave 14 with `<= +20` headroom) as zero-width `(srow ID)` markers, preserved or remapped through the body post-pass of `src/xa_obj_wasm.aln:459` (delete, combine, trap wrapper), turned into ordinals after it, and carried through `pp-shake` to the writer (2.2, 4.3, 11.1).

</details>

<details>
<summary>R3 reviewer A findings (approved; 0 CRITICAL, 0 HIGH, 0 MEDIUM, 1 LOW)</summary>

- **RA5:**
  - **Severity:** LOW
  - **Resolution:** The W13-B Phase-0 grep is scoped to `src/xa_be_*.aln` and `src/xa_air_ra_alloc.aln`; the two RA-bridge copies in `src/xa_air_ra.aln:1041,1083` serve RA unit tests only, keep today's rule and are covered by an assertion that no production backend calls them (1.3, 4.1 item 5, 6.2).

</details>

<details>
<summary>R3 reviewer B findings (2 CRITICAL, 4 HIGH, 1 MEDIUM)</summary>

- **RB1 (R3):**
  - **Severity:** CRITICAL
  - **Resolution:** `csp-v1` binds every AIR-L instruction (`imap`), value (`def`), operand use (`use`) and machine call (`calls` with an AIR or runtime origin) to machine indices and operands (A-CSP-0); safepoint status, the eligible cold-site set (both `site -> eligible call` and `eligible call -> site`) and the live-across sets are derived from the bound AIR-L function, not from the claim (A-CSP-1, A-CSP-2); Tier 2 derives its call inventory both ways, requires one reaching store per required argument and one copy per live incoming parameter; negatives delete each record together with every machine access it describes (5.5, 5.6, 6.2, 6.7).
- **RB2 (R3):**
  - **Severity:** CRITICAL
  - **Resolution:** Certification only on a complete module list before any split or partition, never in a worker; the three chunk-local worker kinds (x86-64 and AArch64 fused chunks, `xa-air-m4b-par-vhl-chunk`, ACR drivers) run only for modules without proposals and otherwise route to module-wide paths; W2 revalidation re-derives the same fact on the same operands from the surviving branch through `xa-air-wproof-l-guard-pats`; parameter-fact folds happen only in a demotable twin with identical reps; demotion is representation-correct (raw-only partner for `raw-f64+unchecked`, fail closed otherwise) (1.6, 4.1 item 9, 7.5, 7.6, 13, 15).
- **RB3/RB4 (R3):**
  - **Severity:** HIGH
  - **Resolution:** `xa-air-int-arg-layout` returns argument **and** result layouts; call-side consumers, including `xa-be-x64-mir-build-call-defs` (`src/xa_be_x64.aln:2106`) and its AArch64 twin, get the layout from the call instruction's reserved `(abi ...)` clause; legacy typed FP/SIMD `(extra E RK)` overflow of `src/xa_be_a64_isel_a.aln:371` preserved and selftested; R2 rule scoped accordingly; `abi-desc` carries ordered `(POS REP CLASS LOC)` params and rets; `xal-intern-rels-loop` (`:1103`) knows the relocation kind and accepts `__air_w_` only on a decoded direct call or jump in text; `xal-dup-syms-bin` records the owner and resolution is pinned to the verified provider; 7.4 reconciles object-local worker symbols with the one hidden global alias (1.3, 3.1, 4.1 items 1 and 5, 6.2, 6.4, 7.4).
- **RB5/RB6 (R3):**
  - **Severity:** HIGH
  - **Resolution:** A computed, caller-checked interprocedural precondition `(fpre avx2-fma)` over the runtime module covers `rt_pal_f64_dot_avx` (`:940`, tested at `:1456` in its caller) and every other `*_avx` kernel, keeps their bytes identical, is reserved in parsed input and re-checked by the MIR verifier; full WASM sequence S8-W with both `i8x16.shuffle` masks (even `0 1 2 3 8 9 10 11 16 17 18 19 24 25 26 27`, odd `4 5 6 7 12 13 14 15 20 21 22 23 28 29 30 31`) and a mask-swap test vector (1.5, 8.2, 8.3, 8.7, 15).
- **RB7 (R3):**
  - **Severity:** HIGH
  - **Resolution:** Exact per-PC pad rows for x86-64 and AArch64 (CFA, return-address location or register, `rbp` / `x29`, `r11` undefined), correct from every pad PC including asynchronous samples: before the pad's frame record exists the rows unwind directly to `G`, afterwards into `F`'s sentinel row; CFI replay and `stepi` debugger gates at every pad PC (3.4 BT-6, 10.2, 10.3).
- **RB8 (R3):**
  - **Severity:** HIGH
  - **Resolution:** LL/SC helper bodies keep the common-exit `dmb ish` (failure included, `src/xa_be_a64_isel_b.aln:913`); `f64` (and `ptr`) in the 8-byte helpers; caller-side `fmov` conversion in both directions; MIR call model in `src/xa_be_a64_abi.aln:1613` owned by W14-D; `rt_strip_ra` CFI rows `DW_CFA_register x30, x17` inside `B(x17)` and `same_value` after it (1.6, 3.4 BT-5, 4.3, 12.1, 12.2, 12.4).
- **RB9/RB11 (R3):**
  - **Severity:** MEDIUM
  - **Resolution:** Owners and hooks: W14-D for the AArch64 atomic MIR builder; W13-D for the `rt_has_f16c` entry of `tools/ir_verify/xa_irv_mir.aln:49`; W13-0 for the `-v2` migration of `xa_irv_ct.aln:1154`, `xa_irv_elf_bind.aln:178` and the Typed Alien-S producer at `src/xa_comp_mod_mprelude.aln:2157`; W14-0 threads the debug context through the object CLI before writing (`src/xa_comp_mod_obj.aln:1062`); W14-C owns the WASM source-row map through `xa-obj-wasm-pp-shake` (`src/xa_be_wasm.aln`); timers split the fused lower loop from the backend loop (`codegen`, `stream`), the threshold fixture asserts the nonempty-inline-plan branch (`:2330`) on both revisions, `jit` is defined as `pre-jit-p`; the Section 13 gate follows any replacement opcode block (1.2, 1.5, 1.6, 2.1, 2.2, 4.1, 4.2, 4.3, 9.4, 11.1, 13).

</details>

<details>
<summary>R2 reviewer A findings (0 CRITICAL, 0 HIGH, 1 MEDIUM, 3 LOW)</summary>

- **RA1:**
  - **Severity:** MEDIUM
  - **Resolution:** New B-owned shard `tools/ir_verify/xa_irv_a64_tier2.aln` with a W13-0 hook in `xav-a64-verify-fn-cfg`; B owns the AArch64 Tier-2 rules and the `tier2-v1` evidence (2.2, 2.3, 4.1 items 1 and 6, 4.2, 6.2).
- **RA2:**
  - **Severity:** LOW
  - **Resolution:** All `src/xa_air.aln` arms, including the `shape` dyn-check, are in W13-0 (`+42`); W13-C does not touch the file (2.1, 2.2, 4.2).
- **RA3:**
  - **Severity:** LOW
  - **Resolution:** A1 converts only calls whose safepoint bit is still set after `xa-be-a64-nhr-demote-call`; `nogc` and NHR-demoted calls stay ordinary (0, 5.1, 5.2, 5.5 A-CSP-1).
- **RA4:**
  - **Severity:** LOW
  - **Resolution:** Dedicated `rt_fmsub_soft_*` with a negate-product bit; never `l.fneg` plus FMA; hot path `vfnmadd231` (8.2, 8.3, 15).

</details>

<details>
<summary>R2 reviewer B findings (2 CRITICAL, 6 HIGH, 3 MEDIUM, 1 LOW)</summary>

- **RB1:**
  - **Severity:** CRITICAL
  - **Resolution:** Mandatory `-v2` dump roots with a 7-element entry; `csp-v1` carries `blkmap`, a `live` record for every `bl` with AIR value ids, sites and plans bound to machine indices; `tier2-v1` carries signature, layout, entry copies and per-call slot maps; value-token provenance through stores, reloads and joins; reps checked against AIR-L; whole-extension and single-entry deletion negatives; A-CSP-4 scoped so the counted prologue `stp` of `xa-be-a64-save-counted-gc` is legal and every later header or raw footprint store is rejected (4.1, 5.5, 5.6, 6.2, 6.7).
- **RB2:**
  - **Severity:** CRITICAL
  - **Resolution:** Certification on final AIR-H before every production H2L path, enforced in the single funnel `xa-air-h2l-fn-with-data` through a certificate table in `data-kinds` with fingerprints (fused M4b included); reserved `wproof` clause bound to operand SSA ids and witness blocks/edges, rejected in parsed input; AIR-L preservation-or-demotion rule and final revalidation; negatives for same-target substitution, motion across a kill or guard, forged input, every path (1.6, 4.1 items 9 and 11, 7.5, 7.6).
- **RB3:**
  - **Severity:** HIGH
  - **Resolution:** One layout helper `xa-air-int-arg-layout` replaces the nine hard-coded `(fx< fidx 8)` sites (both MIR use and def builders, both entry and call splitters, RA preferences) and drives frame sizing, tail demotion and verification; runtime, C, closure and boxed entries keep today's layout (1.3, 4.1 item 5, 6.2, 6.7).
- **RB4:**
  - **Severity:** HIGH
  - **Resolution:** Provider-scoped hidden global worker symbols `__air_w_<h16>_<name>`; emitter-produced `abi-desc` checked position by position against the record at link; linker hook in `xal-intern-rels-loop`; publication (B, C) and stale-importer rebuild with the record disabled (C) owned explicitly; B3 boxes materialize immediately before the sink use (6.3, 6.4, 7.4, 7.6).
- **RB5:**
  - **Severity:** HIGH
  - **Resolution:** Legalization table by lane type and width (integer lanes and 32-byte FP untouched, other FP widths scalarized); `rt_fmsub_soft_*` and `fmsub(2, 3, 10) = 4`; integer-only binary32 and binary64 core, TwoSum design withdrawn; explicit contract upgrade of `docs/air.md:379` / `:382`; one helper-selection table shared by legalization and the shaker; reserved hot markers with a dominance check (1.5, 8.2, 8.7, 14, 15).
- **RB6:**
  - **Severity:** HIGH
  - **Resolution:** Complete S8-A (`sxtl`/`sxtl2`, four `smull`/`smull2`, two `addp` stages, `add acc`) and S8-X (`shufps` regrouping, accumulate); zero-input and one-stage-trap test vectors; `FPCR.AHP = 0`, `FZ16 = 0` pinned with a startup self-test (8.2, 8.3, 8.7).
- **RB7:**
  - **Severity:** HIGH
  - **Resolution:** `pad-site` records and sentinel-PC rows in `F`'s FDE starting at `call_end - 1`; structural (template plus stack-depth) authorization of the misaligned x86-64 pad call; in-tree CFI replay and debugger gates through `F` into `G` (3.4 BT-6, 4.1 W14-0 item 5, 10.2, 10.3, 15).
- **RB8:**
  - **Severity:** HIGH
  - **Resolution:** Outline helpers only for 4- and 8-byte forms with exact signatures (two-result CAS success in `x1`, width-exact compare, `al` ordering for every AIR ordering as today); 1- and 2-byte forms inline; `B(x17)` state for `rt_strip_ra`; functions with non-local resume targets unsigned in Phase 1, checked by BP-2 (1.6, 12.1, 12.2, 12.3, 12.4).
- **RB9:**
  - **Severity:** MEDIUM
  - **Resolution:** Owners and hooks for `src/xa_comp_mod_tramp.aln`, `src/xa_comp_mod_mir.aln`, `src/xa_ir_asm.aln`, `tools/ir_verify/xa_irv_air.aln`, `xa_irv_core.aln`, `xa_irv_ct.aln` (W13-D), `src/xa_be_a64_isel_b.aln`, `src/xa_comp_mod_obj.aln` (W14-D); `layout-v1` handoff from each container writer; the 8,000 ceiling measured from the program base through W14-Z (2.1, 2.2, 4.1, 4.2, 4.3, 4.4, 8.3, 11.1).
- **RB10:**
  - **Severity:** MEDIUM
  - **Resolution:** 7.1 names the T21 4.7 / C5 rules W13-C supersedes (parameter relations, cross-call publication), extends (backedge witnesses) and keeps; T21-absent SpMV fixture is baseline-valid source with a runtime relation plus an AIR-H fixture (1.6, 7.1, 7.6).
- **RB11:**
  - **Severity:** MEDIUM
  - **Resolution:** `wall` / `sum` / `fused` timer columns for the fused M4b workers; `o2-finish` path assertion at 63, 64 and 127 functions in both unified-JIT modes (9.4).
- **RB12:**
  - **Severity:** LOW
  - **Resolution:** Contract change stated as such; `nogc` admission resolved as in RA3 (1.5, 3.3, 5.1, 8.2).
- **Live:**
  - **Severity:** n/a
  - **Resolution:** x86-64 MIR opcodes `0..214` are claimed on `origin/main`; W13-D reserves `215..226` in W13-0 (1.5, 1.7, 2.1, 4.1 item 10, 8.3, 8.7).

</details>

<details>
<summary>R1 reviewer A findings</summary>

- **A1:**
  - **Severity:** CRITICAL
  - **Resolution:** Tier-2 copy-in moved to `emit-entry-params` after frame setup and before `rt_acr_poll`; Tier-2 tail calls deferred (callee demoted); verifier rules restated (6.2).
- **A2:**
  - **Severity:** CRITICAL
  - **Resolution:** W13-0 frame hooks in build/trim/compact/strip/elide paths; AArch64 arg/recv cluster moved to B-owned `isel_a` (4.1 items 3 and 5, 6.2).
- **A3:**
  - **Severity:** CRITICAL
  - **Resolution:** Fallback is a real `call.rt` in a cold block from an AIR-L legalization, not an isel-hidden call; `l.fma` dispatch moved out of `xa_be_x64_term.aln` (4.1 item 4, 8.2). Preserve-all trampoline rejected (15).
- **A4:**
  - **Severity:** CRITICAL
  - **Resolution:** `src/xa_acr_a64_switch.aln` excluded from W14-0 item 2; only `bti c` pads; `--acr` rejected under branch protection (4.1, 12.2).
- **A5:**
  - **Severity:** CRITICAL
  - **Resolution:** `rt_strip_ra` leaf (`x30` swap around `xpaclri`), called from `rt_print_backtrace`; `xa_air_rt_core.aln` and its shard in W14-D scope and budget (2.1, 4.3, 12.2).
- **A6:**
  - **Severity:** HIGH
  - **Resolution:** Facts allowed on `body_0` loop parameters; C-U1 runs on AIR-H with witnesses; shared guard-elision helper called by B (4.1 item 7, 7.2, 7.4, 7.5).
- **A7:**
  - **Severity:** HIGH
  - **Resolution:** Verified that AArch64 always pins `x26`/`x27` (a pinned test is vacuous); NHR exclusion made per call (safepoint bit after `nhr-demote-call`) and per frame (counted-frame rule) (1.2, 5.2).
- **A8:**
  - **Severity:** HIGH
  - **Resolution:** Pads are non-`L` atom roots called through `BRANCH26`; sentinel `brk #0` / `ud2` kept everywhere; `xav-a64-trap-lbl-p` hook (10.2).
- **A9:**
  - **Severity:** HIGH
  - **Resolution:** `address_size` parameter (4 for `wasm32`); COFF sections appended after the six with `/<offset>` names and `SECREL` (11.1).
- **A10:**
  - **Severity:** HIGH
  - **Resolution:** `rt_has_lse` set in `a64_detect_cpu_features` and `rt_lib_do_init`, registered in `xa_air_rt_link.aln` (12.1).
- **A11:**
  - **Severity:** HIGH
  - **Resolution:** `xa_be_wasm.aln` and `xa_air_rt_link.aln` added to W13-D; `f32` `l.fma` on all three backends (2.2, 4.2, 8.3).
- **A12:**
  - **Severity:** MEDIUM
  - **Resolution:** `no-tc-p` guard on `ng >= 2`; `raw-mv-p` receive flag; Win64 `<= 6` FP lanes (6.1).
- **A13:**
  - **Severity:** MEDIUM
  - **Resolution:** Main stream `(nth 0 st)` for call saves, never the `(nth 1 st)` wrappers (1.2, 5.3).
- **A14:**
  - **Severity:** MEDIUM
  - **Resolution:** `src/xa_be_x64_term.aln` in the headroom table with overflow `xa_be_x64_leaf.aln` (2.2).
- **A15:**
  - **Severity:** LOW
  - **Resolution:** Two `vcvtps2ph` plus `punpcklqdq` plus NaN blend; extended-register encoder fixtures (8.3, 8.7).
- **A16:**
  - **Severity:** LOW
  - **Resolution:** Opcodes `195 -> 200`, cap `<= 203` (0, 1.1, 2.1, 13).

</details>

<details>
<summary>R1 reviewer B findings</summary>

- **B1:**
  - **Severity:** CRITICAL
  - **Resolution:** GC footprint `[x29 - 8*(N+1), x29 - 8)` (words `x29 - 8*(N+1)` to `x29 - 16`, header at `x29 - 8`); byte-overlap check of all store forms; bottom/top slot tests at `N = 1, 5` (1.2, 3.1, 5.4, 5.5).
- **B2:**
  - **Severity:** CRITICAL
  - **Resolution:** Witness grammar W1/W2/W3, `h.refine` and annotations never proof, kill rules, SCC seed rule, `tailcall.u`, closed worker entry set, forged-fact negatives (7.3 to 7.6).
- **B3:**
  - **Severity:** HIGH
  - **Resolution:** A1 limited to direct calls with GC bit preserved; closure, catch, arena, NHR, sandbox, ACR ordinary; staging, result capture before reload, scratch dataflow, counted frame (5.1 to 5.5).
- **B4:**
  - **Severity:** HIGH
  - **Resolution:** Versioned `csp-v1` dump binding AIR sites, signatures, `N` and plans to `bl` indices; verifier re-derives and checks real stores, loads and paths; separate negatives (4.1 item 6, 5.5, 3.2).
- **B5:**
  - **Severity:** HIGH
  - **Resolution:** Direct-only typed raw-mv protocol, no dynamic words, ordered reps on every edge, arena evacuation by position, per-lane freshness, Win64 `xmm0..5`, B5 limits reconciled, `i64` needs a range proof (6.1, 6.5).
- **B6:**
  - **Severity:** HIGH
  - **Resolution:** Target frame diagrams, entry and call ordering, parallel-copy schedule, reservation, Win64 and Tier-2 tail calls deferred, mixed overflow, both entry shapes, guard failure, forced GC tests (6.2, 6.7).
- **B7:**
  - **Severity:** HIGH
  - **Resolution:** `abi-entry` bound to object hash, symbol, ABI version, target, options and worker kind; link shard; checked fallback or rebuild; B3 restricted to audited sinks; numeric family excluded (6.3, 7.4).
- **B8:**
  - **Severity:** HIGH
  - **Resolution:** Integer-significand f64 algorithm; directed jamming by residual sign with the reviewer's counterexample as a test; NaN tables, signed zero, subnormals, FP environment, FFI; scalar recurrences; documented compatibility change (8.2, 8.7).
- **B9:**
  - **Severity:** HIGH
  - **Resolution:** Fallback exposed to MIR/RA; F16C needs AVX, OSXSAVE, XCR0 and F16C on every init path; AArch64 features off by default; WASM baseline corrected; encoder matrices for x86-64, AArch64 and WASM; complete `sdot` and widen-only FP16 tests (1.5, 8.2, 8.3, 8.7).
- **B10:**
  - **Severity:** HIGH
  - **Resolution:** Win64 keeps inline traps; pad ABI and sentinel; per-trap and per-state eligibility; Mach-O atoms and relocations; ELF/XAO reach; per-PC CFI; real pass boundary; exceptional edges; debug rows; WASM structured lowering; post-link gates (10.1 to 10.3).
- **B11:**
  - **Severity:** HIGH
  - **Resolution:** Outline atomics as `bl` with signatures, clobbers, ordering and init paths; per-edge RA-state model; `br x10` rewrite; class-checked pads; loaded-PC stripping; CFI after sign and auth; property note on full coverage; Apple arm64e, ACR, JIT and `--lib` rejected (12.1 to 12.4).
- **B12:**
  - **Severity:** MEDIUM
  - **Resolution:** Baseline re-measured at `c5753d2` (68 files, 137,457 LOC; 195 opcodes; cap 39); ledger includes `rt_link`, `rt_core`, `rt_pal_lib`, `opt_airl_b`, shards; measured three-column cumulative ledger (1.1, 2.1).
- **B13:**
  - **Severity:** MEDIUM
  - **Resolution:** `len-lin` is a T21 Pillar C follow-on and an explicit proof-boundary amendment; strip before AIR-L; affine fixtures with T21-present and T21-absent expectations; `(* R C)` as a negative (7.1, 7.6).
- **B14:**
  - **Severity:** MEDIUM
  - **Resolution:** Coordination extractions in W13-0/W14-0; every-file table with owners and headroom; `bclo-table` split; extra shards explicit; Phase 0 and fixed point on the integrated tree (2.2, 2.3, 4).
- **B15:**
  - **Severity:** MEDIUM
  - **Resolution:** `ALIEN_PAR_WORKERS` control; name and PC-to-owner comparison; cap at the ret-SROA site with an eligible-callee fixture; context-keyed memoization, error precedence, timer hooks outside `mprelude` (9.1 to 9.4).
- **B16:**
  - **Severity:** MEDIUM
  - **Resolution:** Shared finalized model into container writers; SEH independent; linked consumer gates for Android, Apple, Win64 and WASM; WASM final-layout offsets; pad and RA-state coordinates exposed (4.1 W14-0 item 5, 11).
- **B17:**
  - **Severity:** LOW
  - **Resolution:** Indexed in `docs/README.md`; BTBL, WASM FMA and builtin registration baselines corrected; exact gates per target with `[SKIP]` (1.5, 1.6, 8.5, 13, 14).

</details>
