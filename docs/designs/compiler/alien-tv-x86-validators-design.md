# Alien TV: Lean 4 x86-64 Subset Semantics (H1) & Rideau-Leroy / Origin-Map Validators (H2) Design

**Status:** Approved (v16, post-Round-15 decision per [`docs/design-review.md`](../../design-review.md); baseline `origin/main` `fb25380eb2`).
**Proof Checker:** Lean 4.36.0 (`Init`-only, `0 sorry`, standard core axioms `propext`, `Classical.choice`, `Quot.sound` only, zero `native_decide` / metaprogramming).
**Scope (`+0` LOC in `src/`, `0 B` user-binary delta, `0` Perf-Guard raises):**

- **H1 (`bench/verify/tv/x86/`):** Clean-room executable x86-64 subset syntax, canonical decoder/encoder, silicon-accurate `hw`-parameterized bit-definedness semantics (`LA48`), closed ELF64 validator, and Layer-3A/3B bridges closing the binutils/GAS/`src/ir/xa_ir_asm_enc.aln` TCB gap.
- **H2 (`bench/verify/tv/` + `tools/ir_verify/`):** Clean-room untrusted-search + proved-check standalone validators for register allocation (`check_alloc`, Rideau-Leroy) and CFG reshaping (`check_reshape`, origin-map + stuttering rank + DAG).
- **Attribution:** Clean-room design inspired by CompCert, Rideau-Leroy, and `anthropics/rattle`; zero external code copied.

---

## 0. Executive Summary & Architectural Decisions

Core Translation Validation ([`alien-tv-design.md`](alien-tv-design.md)) proves `AIR-H -> AIR-L -> Native MIR` and Wasm32 Stage-3 (`TvWasmDecode.lean`), leaving two gaps on Linux x86-64: (1) trusting GNU binutils (`as`/`ld`/`objcopy`/`objdump`/`nm`/`readelf`) and GAS formatting, and (2) tight 1-to-1 coupling to RA and CFG passes. Five decisions close both:

- **D1. Two-layer x86-64 Stage-3 (`X64Mir.lean` + `X64Bridge.lean`):**
  - Introduces concrete numeric `X64MirMod` matching `(rt-air-v1 ...)` (`108` Tier-1 opcodes + `9` layout/data pseudo-ops).
  - **Layer 3A (`checkX64ElfStage3`):** Decodes raw ELF64 bytes from a verified `ByteTree`, proves canonicality, closed packed ELF64 layout (`LA48`), Tier-1 user bodies + grounded runtime/startup closure, and non-empty static `LauncherCoverage` (`routeA`/`routeB`/`routeC`).
  - **Layer 3B (`source_to_x64_elf_sound`):** Bridges the certified pure-scalar/direct-call/guarded-div fragment of `X64MirMod` to `TvStage2.MirMod` over `ObsRel` (`AirLauncherObs` / `ProjProcObs`), emitting `X64_LEAN_ELF_FULL_TCB` (or `X64_LEAN_ELF_STAGE3A_TCB` outside Layer 3B).
- **D2. Byte-distinguishable canonical codec & `hw` silicon semantics:** `X64Inst` carries zero MIR provenance; both round-trip theorems (`decode_encode_roundtrip`, `encode_decode_canonical`) are proved; `stepX64 hw` tracks bit-granular `Val64 { val, defMask }`, six `Option Bool` flags, and hardware faults strictly disjoint from Alien `.rtTrap`.
- **D3. Standalone relocation-aware `check_alloc`:** Proved Lean (`TvCheckAlloc.lean`) + native (`tools/ir_verify/xa_irv_validators.aln`) pair validator over `(tv-alloc-pair-v1 ...)` covering exact GPR signatures (`.normalTc` `<= 8` x86-64 / `<= 12` AArch64, `.rawMv` `<= 4` / `<= 8`; `.noTc` excluded in v1).
- **D4. Standalone same-IR `check_reshape`:** Validates `AirMod -> AirMod` over `(tv-reshape-pair-v1 ...)` with shared `dataEnv`, exact typed callable interfaces, `SymDag` hash-consing for pure ops, ordered stateful result projections `occProj(k, j)`, stuttering rank, and non-vacuous `checkReshapeEdge`.
- **D5. Zero `src/` bloat & per-wave wiring:** Every standalone wave wires Lean theorem elaboration, `#print axioms`, and tests into `bench/verify/run_verify.aln`, `Makefile`, and `make check-test-hygiene`.

---

## 1. Exact Trusted Computing Base (TCB) Impact

- **Removed from the x86-64 Stage-3 TCB by H1/H2:** GNU binutils (`as`, `ld`, `objcopy`, `objdump`, `nm`, `readelf` -- never launched on Lean ELF routes, audited via sealed `execve` /`execveat`), GAS listing formatter and `verify-x64-gas-congruent`, direct encoder/relaxer/fusions/ELF emitter ([`src/ir/xa_ir_asm_enc.aln`](../../../src/ir/xa_ir_asm_enc.aln)), and all untrusted RA/CFG heuristics and witnesses (`AllocWitness`, `blockInitGc`
  , `ReshapeWitness` ).
- **Remaining explicitly in the TCB:**
  - Lean 4.36.0 kernel & `Init`-only prelude (`0 sorry`, core axioms only).
  - Physical x86-64 `LA48` fidelity of `X64Sem`/`X64Elf` (empirically gated by the Section 5 differential silicon gate) and declared `prof <= hw` CPU profile (`POPCNT`/`BMI1`/`BMI2`).
  - Relocation-aware `X64RuntimeContract`, `ProjProcObs`, `AirLauncherObs`, and the explicitly enumerated byte- + `@LBL`-grounded runtime/startup closure.
  - Trusted TV drivers (`tools/tv/{alien_tv_driver,tv_snap_conv,tv_native_bind,tv_x64_cert}.aln`: atomic staging, read-once hashing, `.olean` pinning, route-specific `tv_cert_main` goal pinning), frontend/snapshot capture, and v1 out-of-subset ops (`SIMD`, FP, `rt_tail_guard`, `rt_b_xa_try`, `rt_err_val`, `call-r`, variadic roots, OOM/stack exhaustion beyond `StackSufficient`).
  - Route split: on `X64_LEAN_ELF_STAGE3A_TCB` the driver's `certMirMod`/`certX64Mir` correspondence (and function maps) stays trusted; on `X64_LEAN_ELF_FULL_TCB` Layer 3B checks that lifting in Lean (Section 4).

---

## 2. H1 Architecture: Clean-Room Lean 4.36.0 x86-64 Model (`bench/verify/tv/x86/`)

### 2.1 Module Structure (`Init`-Only Lean 4.36.0)

- `X64Syntax.lean`: `Reg64 := Fin 16`, 16 `CondCode` nibbles, widths `W8..W64`, `MemAddr` (`baseDisp`, `sibDisp`, `absDisp32`, `ripRel`, `gsAbs`), `CpuProfile`/`CpuFeatures`.
- `X64Decode.lean`: Verified balanced 256-byte GMP `Nat` `ByteTree` (`ByteTree.wf`, `O(log B)` reads), total prefix-free canonical `decodeInst`.
- `X64Encode.lean`: Canonical `encodeInst` matching `src/ir/xa_ir_asm_enc.aln` + `decode_encode_roundtrip` and `encode_decode_canonical`.
- `X64Sem.lean`: Concrete `hw`-parameterized `Val64`/`X64Flags`/`X64Mem`/`X64HwFault`/`X64StepRes`, `stepX64 hw`, `tzcnt_profile_invariant`, and 9 fusion/narrowing/compaction/NOP equivalence theorems.
- `X64Elf.lean`: Closed packed ELF64 validator (`parseElf64Packed`), RX/RW page mapping, `.bss` zero-fill, 24-byte `xa_exports_table` + `BTBL2` + `@LBL` grounding, 3-class RW manifest (`rwConst`, `rwInitOnce` = `rwInitCpu` + `rwInitConst`, `rwRuntimeMut`).
- `X64Mir.lean`: Concrete `X64MirMod` (108 Tier-1 opcodes + 9 pseudo-ops), `X64HelperAbi`, `ProjProcObs`/`AirLauncherObs`, `ValidPCs`, `FrameState`, and split `(stackInit, extraSafe : SafePrefixTree)`.
- `X64Bridge.lean`: Layer-3A `checkX64ElfStage3_sound` and Layer-3B `source_to_x64_elf_sound`.
- `X64MutantsNeg.lean`: 65 atomic planted-fault mutant proofs (`0 sorry`).

### 2.2 Exact Tier-1 Certified Instruction Subset (108 MIR Opcodes + 5 Fusions + 2 Narrowings + 1 TC-Store Compaction + Canonical NOPs)

Matches `xa-op-id` (`src/ir/xa_ir_asm.aln`) and `xa-enc-inst-raw` (`src/ir/xa_ir_asm_enc.aln:423`):

- **108 Tier-1 opcodes:** Moves (`30`), Address (`5`: `lea*` ), 64-bit ALU/Cmp/Test (`27`, incl. `cmpRM64` and closed 5-op `alu-idx-mr` op `190` ), 32-bit Zero-Ext ALU/Div (`11`), Shifts/Rotates/Bit-Ops/BMI2 (`18`, incl. `popcnt`, `bsf`, `bsr`, `tzcnt`, `bt`, `shlx` /`shrx`/`sarx`), Control/Cond (`11`: `jcc`, `jmp`, `call`, `ret`, `jmp-r`, `pause`, `cmovcc`, `setcc`; `call-r` decoded & rejected in Tier-1), Stack (`3`: `push`, `pop`,
  `push-i` ), GS TC (`3`: `mov-rgs`, `mov-gsr`, `mov-gsi64` ).
- **9 pseudo-ops:** `label`, `quad-data`, `quad-label`, `ascii`, `zero-bytes`, `align{8,16,32,64}`.
- **5 streaming fusions (resolved in `X64Bridge`):** `leave` (`0xC9`), `and32-ri` (`128 <= imm <= 2^31-1`), `lea-tag` (`addend 1..6`, dead `RFlags`), `rip-cmp` (exact one `r11` operand, dead `r11`), `stk-guard` (`gs:[504]`, dead `r11`).
- **2 narrowings, 1 compaction, 10 NOPs:** `test8` (`0 <= imm <= 127`), `mov-ri` 32-bit zero/sign narrowings, `xa-x64-compact-tc-stores` (`mov-gsi64 -> mov-gsr` after proven constant/self-`xor`), and 1..10-byte canonical Intel NOPs.

### 2.3 Canonical Codec Rules, Concrete `hw` Silicon Semantics & Proved Equivalences

- **Strict grammar (`X64Decode`/`X64Encode`):** Rejects `> 15 B`, duplicate prefixes, misordered `REX`, non-canonical SIB, un-REXed `AH..BH` (`4..7` without REX), and matches forced `REX = 0x40` canonicality. Proves `decode_encode_roundtrip` and `encode_decode_canonical`.
- **Silicon semantics (`X64Sem`):** Bit-granular `Val64` (bit-precise `and` /`test` zero-bit masking, partial 8-bit lane writes, self-zeroing `xor r, r` ); 6 `Option Bool` flags; `LA48` canonicality (`#SS` on stack, `#GP` on data, `#PF` on permissions, `#DE` on div error, `#UD` on missing `POPCNT` /`BMI2`); `tzcnt_profile_invariant` under per-lane `StateEqOn` for Window 1 (dominating nonzero + flag kill) and Window 2 (`dst != s` +
  `test s, s; cmove` ); edge-established `mem[VA(rt_has_bmi2)] != 0` BMI2 admission; 9 proved equivalence theorems (`sem_leave_eq_mov_pop` through `sem_nop_advances_pc` ).

### 2.4 Closed Packed ELF64 Validator (`X64Elf.lean`), Stock Startup Grounding & Stage-3 Bridge (`X64Mir.lean`, `X64Bridge.lean`)

- **Closed ELF64:** Primary 2-PHDR (`code_off = 192`, RX `0x400000` + RW `page_align(text_end)`, zero header/inter-segment pads, `e_entry == VA(_start)`) plus closed 3-PHDR `ALIEN_AIR_1` `PT_NOTE` variant (`code_off = 288`).
- **Static `LauncherCoverage` & two-pass `ParsedCliInvocation`:** Fails closed unless at least one of `routeA` (arity-0 single-result `xa-cli-main`), `routeB` (fixed arity `0..1030`, non-forbidden Pass-1 token, fits `131,072 B` Linux `argv` envelope with `RLIMIT_STACK >= 512 KiB`, `envp = {}`), or `routeC` (grounded `initRoot` `__air_top_init[_N]`) is statically realizable.
- **Startup, positive store authorization & walker-safe `FrameState`:**
  - Grounds `_start` -> CPU detectors -> `rt_intern_t_only` -> Tier-1 `xa_init_program` -> per-alias freeze (`rt_freeze_{const_globals,noop,soft_init}`) -> post-init dispatch, plus 24-byte `xa_exports_table` and bounded `BTBL2`.
  - Every `writesMem` user store must positively authorize to (1) owned stack frame, (2) certified heap pointer, or (3) closed plain-overwrite AOT TC allowlist (`{[200,208), [216,264), [512,8704), [70016,70032)}`, forbidding `op 190` RMW and proving `tc[296] == tc[304] == 0`).
  - Edge-established `u64(idx_eff) < span` jump-table bounds (`jmp-r`, `rwConst` `xjtbl_m` ); closed `ValidPCs` forbidding jumps inside fusions; balanced `.unframed <-> .framed` + `.trapTail` `FrameState` recognizing both `mov [rbp-8], n` and `push-i n`; universal 4-region root safety (`stackInit`, `rootRegs`, `tcMvSafe`, `extraSafe : SafePrefixTree` with `O(log(2 + 1024))` updates) and per-helper 16-byte alignment (`stkDepth % 16 ==
    8`).
- **Terminal-provenance `ProjProcObs` & sequenced `AirLauncherObs`:** Separates `.userOrPostlude` vs `.trapDiag` writes, models exact `RouteBFormatter` aliases (`.generic`/`.nopair`/`.scalar`), states world premises (`MarshallingCompletes`, `IoWritesTerminateAndSucceed`, `PostludeAndTrapComplete`), and proves Layer-3A `checkX64ElfStage3_sound` and Layer-3B `source_to_x64_elf_sound`.

---

## 3. H2 Architecture: Untrusted-Search + Proved-Check Validators (`check_alloc` & `check_reshape`)

### 3.1 H2-A: Standalone Relocation-Aware Rideau-Leroy Register Allocation Validator (`check_alloc`)

- **Files:** `bench/verify/tv/TvCheckAlloc.lean`, `TvCheckAllocNeg.lean` (`36` mutants), `tools/ir_verify/xa_irv_validators.aln`.
- **ABI, provenance & 3-tier register rules:**
  - Exact `TargetAbiGc` (`x64AbiGc` / `a64AbiGc`) with verifier-owned `allocatableRegs`, `scratchRegs` (`[r11]` x86-64, `[x16, x17]` AArch64), `rootRegs`, `heapRegs`, `fpReg`, `lrReg`, and closed `.tcSlot` write boundary (`{232..256} U {512..8704}`).
  - Global monotone AIR P1 `derivedSet` provenance (tracking `l.addr`/`l.alloc`, `l.ptr.to.i64`, unproved `l.val.bits`, `select`, phi edges) + backward live-through P1 check at every collecting safepoint.
  - Distinct `pairedDestOk` (no scratch regs) vs `editDestOk` (permits scratch regs for moves/spills/reloads) with `killLoc(scratchRegs)` at every paired op, call, terminator, and block boundary; leaf-only `nhrMode` enforcement.
- **State, edge entailment & soundness:**
  - Dual-indexed pruning `EqSet` (`byVar`/`byLoc`), `SlotKind` (`.unknown | .valSafe | .rawVal`) over exact traced domain `M_slots` (`SlotTree` balanced binary tree in Lean; mutable `!vec` in Alien), deterministically derived entry `SlotTree` (no forged inactive leaves), direct in-place demanded-equation edge lookup, `physRank` stuttering measure, full-bank TC clobbering + unscanned `.gcSlot` `.unknown` invalidation across calls, and
    target-exact `.normalTc` /`.rawMv` return postconditions.
  - Proves `checkAllocMod_sound : checkAllocMod ... = true -> AllocEquivTwoWay vregMod physMod abi` (`0 sorry`).

### 3.2 H2-B: Same-IR Origin-Map + Stuttering-Rank CFG Validator (`check_reshape`)

- **Files:** `bench/verify/tv/TvCheckReshape.lean`, `TvCheckReshapeNeg.lean` (`24` mutants), `tools/ir_verify/xa_irv_validators.aln`.
- **Core checks & soundness:**
  - Validates shared `dataEnv`, exact typed callable interfaces (`paramTypes`/`retTypes`), and full operation keys (incl. `tailcall` `ret-guard`).
  - Seeding via `origin`, `ren`, `rank`, `inv` (`PathFact` indexed in `SymDag` `factIdx`); pure structural hash-consing separated strictly from ordered stateful result projections `occProj(k, j)` (preventing alias collapse and lane swaps).
  - Unified non-vacuous `checkReshapeEdge` (`.stay` for 0-step pure stuttering blocks with strict `rank(bT') < rank(bT)`; `.step` for 1..`maxThread` acyclic progress blocks with `SymTree` matching, truthiness-exact branch polarity, and exact `(TrapKind, OptValRel)`).
  - Proves `checkReshapeMod_eval_eq : checkReshapeMod ... = true -> AirModEquivTwoWay srcMod optMod`, composable with Stage 1 and Stage 2.

### 3.3 Native Pure-Alien Gate in `tools/ir_verify/` (`xa_irv_validators.aln`)

Adds `--check-alloc[-pair]` and `--check-reshape[-pair]` to `tools/xa_ir_verify.aln` (`<= 3,000` LOC cap, `xa_irv_selftest.aln` untouched) with unit + mutant coverage in `tests/ir_verify/xa_irv_tests_validators.aln` wired into `build/alien-ir-verify --self-test`.

---

## 4. Integration With Core TV, Production Verdicts & Trusted Driver Budget

- **Wave 0 prerequisite:** Core TV (`bench/verify/tv/`, `tools/tv/`, frozen `ObsRel`) lands before Waves 2B, 3B, and 4.
- **Three production verdicts (Wave 4, `+0` `src/` LOC), with fail-closed launcher coverage:** if `routeTable` has no route (`routeA = none /\ routeB = [] /\ routeC = none`, e.g. `--verify-compile-fn f` beside an uncertified `xa-cli-main`, or an arity-0 `xa-cli-main` with an unsupported multi-value return), `--verify-compile` fails closed instead of emitting a vacuous or unpinned process-level verdict.
  - `X64_LEAN_ELF_FULL_TCB`: all certified roots lie in Layer 3B's scalar/direct-call/guarded-div fragment, `LauncherCoverageNonempty` holds with static `certRouteTable`, zero binutils.
    Pinned `tv_cert_main` goal (Lean ASCII; `<=` renders profile inclusion `certProf` within `hw`), with the explicit `StackSufficient` premise:
    ```lean
    theorem tv_cert_main :
        parseElf64Packed certElfBT = some certImg /\
        LauncherCoverageNonempty certImg certSymTbl certDataSpec certManifest.initRoot certRoots certRouteTable /\
        (forall (hw : CpuFeatures) (R : X64RuntimeOracle),
          CpuFeatures.le certProf hw ->
          X64RuntimeContract certImg certSymTbl certDataSpec certManifest.initRoot certRouteTable hw R ->
          StackSufficient certSrcMod certImg ->
          X64ElfRefinesAirH certManifest certRouteTable certSrcMod certImg certSymTbl certDataSpec certProf hw R)
    ```
  - `X64_LEAN_ELF_STAGE3A_TCB`: Tier-1 roots outside Layer 3B (calling `rt_*` or allocating) with `LauncherCoverageNonempty` over static `certRouteTable`, zero binutils. Pinned goal matching the parent `RefinesModH2Mir` interface ([`alien-tv-design.md`](alien-tv-design.md) Section 5, `TvCompose.lean`):
    ```lean
    theorem tv_cert_main :
        parseElf64Packed certElfBT = some certImg /\
        LauncherCoverageNonempty certImg certSymTbl certDataSpec certManifest.initRoot certRoots certRouteTable /\
        RefinesModH2Mir certManifest x64Abi certFnMap certFnLblMap certSrcMod certMirMod /\
        (forall (hw : CpuFeatures) (R : X64RuntimeOracle),
          CpuFeatures.le certProf hw ->
          X64RuntimeContract certImg certSymTbl certDataSpec certManifest.initRoot certRouteTable hw R ->
          X64ElfBisimMir certImg certSymTbl certRouteTable certProf hw R certX64Mir)
    ```
  - **Route-specific trust:** on Stage 3A, the `tv_snap_conv`/`tv_x64_cert` correspondence between `certMirMod` and `certX64Mir` (and their function maps) over the single provenance-pinned `tv_x64_rt_air.sexp` dump is a TRUSTED driver step, recorded as such in `tv-report-v1`. On the full route, Layer 3B checks that lifting inside Lean (`source_to_x64_elf_sound`), removing it from the TCB.
  - `X64_GAS_AND_IRV_IMAGE`: legacy fallback selected strictly upfront for out-of-Tier-1 opcodes (SSE2/AVX2/AVX-512 SIMD, FP); a rejected or inconclusive Lean check NEVER downgrades into fallback success.
- **Atomic publication & goal pinning:** Keeps core TV's read-once staging + pre-rename SHA-256 guard (`alien_tv_driver.aln`).
  `check-cert-goal-pinned` pins every model, `certManifest.initRoot`, function map, profile, `certRouteTable`, two-pass `ParsedCliInvocation`, sequenced `AirLauncherObs`, `ProjProcObs`, `flattenFdBytes`, `MarshallingCompletes`/`IoWritesTerminateAndSucceed`/`PostludeAndTrapComplete`, and the staged ELF64 `ByteTree` by exact structural goal matching, printing all premises in `tv-report-v1`.
- **Driver budget:** `tools/tv/tv_x64_cert.aln` (`350-500` LOC) + targeted updates to `alien_tv_driver.aln` (`+45`), `tv_snap_conv.aln` (`+25`), `tv_native_bind.aln` (`+55`: explicit `.olean` list, no-binutils skip on H1 routes, goal pinning).

---

## 5. Complexity Bounds, Differential Silicon Gate & Atomic Mutant Matrix

- **Big-O bounds (all quasi-linear, verified by scaling sweeps):**
  - H1: `ByteTree.wf` `O(|nodes| + B)`, lookup `O(log B)`, symbol trie `O(K_sym)`, CFG/flag/`FrameState` worklists `O((I + E) log B_cfg)`, `SafePrefixTree` TC writes `O(log(2 + extra_argc_max))` worst-case.
  - H2-A: Lean `SlotTree` `O(log(2 + M_slots))` point / `O(M_slots)` merge; Alien `!vec` `O(1)` point / `O(M_slots)` merge with direct in-place edge checks.
  - H2-B: `O((|Src| + |Tgt| + |Wit| + W_ops) * log N)` with `maxThread <= 8`, `L_br <= 16`.
- **Differential silicon, real-ELF & sealed no-binutils gate (`tests/tv/tv_x86_model_test.aln`, wired unconditionally into `make verify-tv-x86` as the `pinned-model` harness for `X64{Syntax,Decode,Encode,Sem,Bridge}.lean`):**
  - 108-opcode model codec round-trip proofs (`decode_encode_roundtrip` / `encode_decode_canonical` across all 108 Tier-1 opcodes, including `cmpRM64` across all 7 encoding forms), 52 pos / 8 neg REX/ModR/M/SIB edge-case matrix + `alien-ir-verify --check-encoder` + `objdump` parity, and live `xa-emit-elf-packed` compiler-vs-model byte parity (Leg 1B across all 7 `cmpRM64` forms + `ret`, plus 3 byte-mutation, swapped-operand, equality, and nonzero-displacement controls); 44 concrete silicon execution vectors (30 EFLAGS); Route A/B/C CLI, formatter-alias, trap-provenance, and startup helper fidelity controls.
  - Wave 2A real unmodified Alien ELF64 + `(rt-air-v1 ...)` Layer-3A pilots (`k_scalar_arith`, `k_scalar_loop_div`, ML-KEM, AES, Zstd, dual Route B+C, `k_vec_alloc_gc`, `k_fbip_vec_inc`).
  - Wave 4 immutable sealed-environment `execve`/`execveat` allowlist audit verifying zero binutils (`as`/`readelf`/alias/`#!` disallowed-interpreter controls) on both Lean ELF routes.
- **125 strictly atomic planted-fault mutants (1 mutation + 1 positive partner each):**
  - **65 H1 (`XM1..XM39` in `X64MutantsNeg.lean` ):** opcode/shift/cc/REX/ModRM/SIB/overlong/rel8/rel32/call-VA, illegal fusions (`leave`/`and32`/`lea-tag`/`rip-cmp`/`stk-guard`), undefined flags, W+X/padding/`xstr`/`xjtbl`/`BTBL2`/`PT_NOTE`, un-REXed 8-bit, `test8`, `@LBL` reloc, `tzcnt` windows,
    frame/header/BMI2/`rt_err_val`/TC-write/stale-slot/`blockInitGc`/`syscall`/`initRoot`/variadic/4-region-root/Route-B/RMW/compaction/marshalling faults.
  - **36 H2-A (`AM1..AM22` in `TvCheckAllocNeg.lean`):** swap clobber, 2-addr clobber, callee-saved, `.val`/`.raw` slot mismatch, remat, flags, `.valSafe`/root/MV-root joins, stale loop/MV equations, opcode mismatch, forged entry/edge/stutter, P1 `l.addr`/`l.val.bits` live-through, x86/AArch64 MV markers, overflow clear, 2-GC stale slot, `nhrMode`, `.tcSlot` boundary, pinned/scratch regs, forged entry `SlotTree`.
  - **24 H2-B (`RM1..RM20b` in `TvCheckReshapeNeg.lean` ):** rank cycle, collapsed loop, mis-threaded branch, polarity flip, dropped trap/effect, invalid GVN, live-in overwrite, 0-step self-loop, bitwise `~` polarity, forged entry/non-injective `ren` /successor `inv`, swapped `br` origins, trap payload, allocation alias, empty `.stay` /`.step` `ren`, swapped call returns, callable interface, `.step` arity, `dataEnv`, `tailcall`
    `ret-guard`.

---

## 6. Realistic File/LOC Budget, Latency Targets & Implementation Waves

- **Budget (`+0` `src/` LOC, zero waivers):** H1 Lean 8 files `4,450-6,000` LOC; H2 Lean 4 files `2,950-4,450` LOC; `xa_irv_validators.aln` `650-900` + tests `400-550` + `xa_ir_verify.aln` `+55` (`xa_irv_selftest.aln` untouched); `tools/tv/` `+475..625`; `tv_x86_model_test.aln` `500-700`. Warm `.olean` Lean check latency target `< 5 s`.
- **Waves:**
  - **Wave 1 (standalone):** H1 core Lean modules (`X64{Syntax,Decode,Encode,Sem,Elf,Mir}`), codec/equivalence proofs, `#print axioms` wiring, latency spike.
  - **Wave 2A (standalone):** Layer-3A `X64Bridge`, 65 `XM*` + `cmpRM64` mutants, 108-opcode model codec + live compiler/model byte parity (`7 cmpRM64` forms + `ret`) & unmodified real-ELF Layer-3A gate (`pinned-model` for `X64{Syntax,Decode,Encode,Sem,Bridge}.lean`).
  - **Wave 3A (standalone):** H2-A `TvCheckAlloc` + 36 `AM*` mutants + native `xa_irv_validators.aln` (`--check-alloc`, `--check-reshape`).
  - **Wave 0 (prerequisite):** Core TV freeze (`bench/verify/tv/`, `tools/tv/`, `ObsRel`).
  - **Waves 2B & 3B (post-Wave-0):** Layer-3B `source_to_x64_elf_sound` and Lean `TvCheckReshape` + 24 `RM*` mutants.
  - **Wave 4 (post-Wave-0):** `--verify-compile` integration (`tv_x64_cert.aln`), sealed no-binutils audit, full `make verify-tv` + hygiene + 3-LLM audit.
