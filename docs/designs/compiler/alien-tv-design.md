# Alien Translation Validation (`--verify-compile`) Design

**Status:** Approved v19 (unanimous 3-LLM adversarial design review: `0C/0H/0M/0L`; target baseline `origin/main` `2f70e5ea82`).
**Proof Checker:** Lean 4.36.0 (`Init`-only, `0 sorry`, standard Lean core axioms `propext`/`Classical.choice`/`Quot.sound` only, zero `native_decide` / `Lean.ofReduceBool` / `Lean.trustCompiler`).
**Scope:** Per-compilation, fail-closed translation validation across Stage 1 (Unoptimized AIR-H -> Optimized AIR-H -> AIR-L), Stage 2 (AIR-L -> Native MIR + RA), and Stage 3 (End-to-End Wasm32 `.wasm` Binary Certificate) across `x86_64-linux`, `aarch64-linux`, and `wasm32-unknown-unknown`.

---

## 0. Executive Summary & Architectural Decisions

Builds a fail-closed, CompCert-style proof-carrying translation validation pipeline (`build/alien --verify-compile`) on top of Alien's existing verifier infrastructure (`alien-ir-verify`, `bench/verify/`):

- **D1. Lean 4.36.0 kernel checkers + trusted goal binder + untrusted witness data:** Soundness-critical checks (`TvSemantics`, `TvStage1`, `TvStage2`, `TvWasmDecode`, `TvStage3Wasm`, `TvCompose` ) execute inside the Lean 4 kernel (`:= rfl` / `by decide +kernel`); untrusted synthesizers (`tools/tv/tv_witness_s{1,2,3}.aln`) emit strictly bounded S-expression data `(tv-wit-v1 ...)`; component-split trusted drivers (`alien_tv_driver.aln`,
  `tv_snap_conv.aln`, `tv_native_bind.aln`, all `<= 3,000` LOC) assemble `<stem>.tv.lean`, pin `tv_cert_main` and `#print axioms tv_cert_main`, verify against pre-compiled `.olean` s, and atomically publish `<out>` via `sys-rename`.
- **D2. Materialized verified production route (`-O1`/`-O2`) + canonical `-O1` reference fork:** Supports `-O1` (default) and `-O2` (rejects `-O0` with exit `2`); runs Alien's materialized `--verify-ir` route (`0.0%` runtime overhead, `sha256(verify_ir) == sha256(verify_compile)`) against canonical unoptimized target-configured `-O1` AIR-H reference `hmod_src`.
- **D3. Unconditional Wasm32 binary certificate (`WasmRefinesAirH`):** Stage 3 decodes raw `.wasm` bytes inside Lean via a balanced 256-byte GMP `Nat` `ByteTree` (`O(log B)` reads), checks full module structure/instantiability/globals/exports/stubs, and discharges `WasmRefinesAirH` unconditionally via `source_to_wasm_sound` (`0 sorry`, zero `WasmRuntimeSpec` hypothesis).
- **D4. Honest target-specific native boundaries:** x86-64 verifies post-`xa-norm-insts` + post-`xa-x64-compact-tc-stores` MIR plus `alien-ir-verify --image` + per-function congruent-VA GAS/`objdump` + static-data grounding; AArch64 verifies through pre-`qs-guard` post-RA MIR (`source_to_mir_sound`, `NATIVE_BINARY_BINDING=MIR_ONLY_A64_TCB`).
- **D5. Zero emitted-code overhead & size-ratchet discipline:** Zero TV work on normal builds; total `src/` hooks `<= +232` LOC (measured `+226` LOC), every file `<= 3,000` LOC, every function `<= 150` LOC.

---

## 1. Exact Trusted Computing Base (TCB) Model

- **Removed from the TCB (per-compilation verified):** AST `-O2` optimizer (`src/xa_comp_o2*.aln`), AIR-H -> AIR-L lowering (`src/xa_air_lower_h2l*.aln`), all direct-call AIR-H/AIR-L optimization passes (`src/xa_air_opt*.aln`), native ISel/RA/spilling/parallel-copies/x86-64 compaction/AArch64 `sp-rel-deep-slots` & `dedup-trap-stubs`, Wasm32 user lowering/stackification/SCFG/bounds guards/shadow-stack frames & `__wasm_*` stubs, and all
  untrusted witness data.
- **Explicitly remaining in the TCB (reported in every `--verify-compile` output):**
  - As-compiled toolchain binaries (`build/alien`, `alien-run`, `alien-ir-verify`) & CLI allowlist/staging code.
  - Alien frontend (macro expansion, type/uniqueness/escape checks, AST -> `-O1` AIR-H reference) + `<= +232` LOC snapshot hooks.
  - Trusted driver suite (`tools/tv/{alien_tv_driver,tv_snap_conv,tv_native_bind}.aln` + `tv_wasm_validate.aln` + `bench/verify/run_verify.aln`, full transitive import closure machine-pinned by `build/alien-tv --check-tcb-closure --strict`), with `setsid` process-group isolation, `0700` `snap-dir`, `O_EXCL|O_NOFOLLOW`, and in-memory `.olean` SHA-256 pinning.
  - Lean 4.36.0 toolchain (`sh/find-lean` + `safe-exe-p` / `--tv-lean` + `--tv-lean-sha256`) & semantic model fidelity (gated by `tv_diff_fidelity_test.aln`).
  - x86-64 `alien-ir-verify --image` + GAS/`as`/`ld`/`objdump` + startup `_start`/`xa_init_program`; AArch64 post-capture `qs-guard`/encoding/linking; runtime library (`src/xa_air_rt_*.aln`), excluded prelude functions, arenas, OOM/stack exhaustion, and side channels.
  - Threat model (v1): a same-UID benign host with stable parent directories and immutable inputs during a run. `build/alien` and the witness synthesizers run as same-UID processes without a kernel sandbox, so resisting a trojanized binary with same-UID `ptrace`/filesystem authority needs a separate UID, container, or sandbox that cannot write `snap-dir` or attach to the driver; witness data stays untrusted for proof soundness.

---

## 2. CLI Allowlist, Staging Pipeline & Fail-Closed Contract

- **Strict positive allowlist (exit `2` on unsupported routes before touching output):**
  - Targets & outputs: `x86_64-linux` / `aarch64-linux` (`--bin` / `--out-elf`; native `--lib` rejected in v1); `wasm32-unknown-unknown` (`--out-obj <path.wasm>` with optional `--lib`).
  - Flags: `-O1` (default), `-O2`, `--file`, `--lib-dir`, `--caps`, `--strict-types`, `--wasm-{no-eh,strip,compact,stack-size}`; TV flags `--verify-compile`, repeatable `--verify-compile-fn <name>` (adds mandatory `manifest.initRoot = some top_fn` when `has-top = t` ), `--verify-compile-stage <all|1|2|3>` (`1/2/3` are `DIAGNOSTIC_NO_PUBLISH` ), `--tv-emit-cert <dir>` (fresh disjoint `0700` dir), `--tv-lean`, `--tv-lean-sha256`,
    `--tv-timeout <secs>` (default `60` s per subprocess).
  - Fail-closed direct-only & no-closure-escape classifier across `hmod_src`, `optMod`, native MIR, and decoded Wasm32 (rejecting `h.clo.new`, `xclo_*`, `call.clo`, `tailcall.clo`, `h.mv.call`, `call_indirect`, `return_call_indirect`, `table.*`, and unreachable/unverified direct callees).
- **Same-filesystem staging & verified production hooks (`--verify-ir --verify-ir-tv-dir <dir>`):**
  - Private `0700` `STAGE_DIR` beside `<out>` via `xac-build-staging-dir` (mode restored under restrictive umasks).
  - Canonical `-O1` `hmod_src` reference forks on x86-64 (`xa-air-m4b-elf-from-prep`), AArch64 (`xa-be-a64-build-elf-from-air-opts`), and Wasm32 (`xa-obj-prep-lmod-fpc`), verified byte-identical to independent canonical `-O1` reference dumps.
  - Passive production backend capture on x86-64 (post-compaction `user-irs`, `xa-stream-finish-elf-parts`), AArch64 (`ev-p = nil` pre-`qs-guard` MIR), and Wasm32 (`tv_wasm_meta.sexp`, `g-remap`, `data-all`, `daliases`), preserving `sha256(verify_ir) == sha256(verify_compile)`.
- **Verification & atomic publication:** Read candidate + snapshots once into memory -> synthesize `(tv-wit-v1 ...)` -> construct & audit `<stem>.tv.lean` via `run_verify.aln` + `lean --stdin` -> target post-checks (`tv_wasm_validate.aln`, x86-64 `--image` + congruent-VA `objdump` /`as`/`ld` + static-data check, AArch64 `--legacy-dump` ) -> write `STAGE_DIR/publish.bin` (`O_CREAT|O_EXCL|O_NOFOLLOW`), verify `sha256 == cand_sha256`,
  `fdatasync`, `chmod 0755`, atomic `sys-rename`.

---

## 3. Stage 1: Unoptimized AIR-H -> Optimized AIR-H -> AIR-L (`TvSemantics.lean`, `TvStage1.lean`)

- **Operational semantics & 5-class provenance (`TvSemantics.lean`):**
  - 64-bit tagged words (tags `0..7`, 61-bit fixnum `n <<< 3`, `nil = 7`); `TvHeap` tracking full allocated object extents, element kinds, and regions (`nursery`, `old_writable`, `frozen_rodata`, `shared_leaf`).
  - Exhaustive 5-class memory provenance partition: (1) heap / immutable `rodata` literals, (2) active frame / shadow stack, (3) bounded user TC allowlist, (4) address-grounded read-only startup cells (`xbig_*`, `xsym_*`, `rt_val_t`, `rt_val_empty_str`), (5) Wasm wrapper-protocol cells (`outbuf`/`lasterr`/`scratch`, forbidden in user bodies); all other accesses step to `StepRes.ub`.
  - Full-interval representation-checked heap reads, stores, write barriers (`l.store.wb` outside arenas), and unified bulk-memory checks (`memory.copy`/`fill`, `__wasm_memcpy`/`memset`); exact trap vs UB distinction across all 13 AIR trap kinds; provenance-tracked raw-pointer ops; shared middle judgment `AirLBehav` with per-machine legal GC relocation schedules and non-deterministic `rt_w1d_vec_writable`.
  - Total manifest coverage of typed `rodataImage` (Kinds A & B) and `startupCells`; `True` entry preconditions on public/escaping roots (`def`); Lean-proved 4-rule semantic ownership calculus `Exclusive(obj, otherLiveRefs)` fed from trusted `inventory.sexp` `!T` annotations; case-wise `ObsRel` preserving exact `TrapKind`, traces, and divergence.
- **Block-level cutpoint simulation (`TvStage1.lean`):** Paired witness graph `|V_pair| <= 4 * |V_src|` with global well-founded stuttering rank `mu`, topologically ordered `BinTree SymExpr` DAG, proven-sound `EqStep`/`FactProof` rules, and master theorem `checkStage1Mod_sound : checkStage1Mod ... = true -> RefinesModH2L manifest srcMod optMod fnMap` (`0 sorry`).

---

## 4. Stage 2: AIR-L -> Native MIR & Register Allocation (`TvStage2.lean`)

- **Target-faithful TV-MIR semantics:** Fixed `TargetAbi` tables for x86-64 (`6` arg regs, root regs `rbx` /`r14`/`r15`, pinned `r12 = hp`, `r13 = hl`, `RFLAGS` ) and AArch64 (`x0..x7`, root regs `x19..x22`, pinned `x27 = hp`, `x26 = hl`, `x28 = tc`, `NZCV` ). Bounded v1 TC write allowlist (`[512, 8704)`), concrete acyclic caller frame chain across `FrameMode.{frameless,standard,nhr}` (`0 <= curGcCount <= allocGcSlots < 65536`;
  x86-64 NHR `0x5A5A5A00 | (q12 << 4) | q13` ), refining the exact shared `AirLBehav` judgment.
- **Verified Stage 2 checker (`checkStage2Mod`):** Symbolic block simulation over post-compaction x86-64 MIR and pre-`qs-guard` AArch64 MIR checking direct-only control transfers, normal & cold safepoints (flags `256`/`257`), parallel copies, and `RFLAGS`/`NZCV` producers -> master theorem `checkStage2Mod_sound : checkStage2Mod ... = true -> RefinesL2Mir abi fnLblMap optMod mirMod` (`0 sorry`).
- **Native machine-code & static-data binding (`tools/tv/tv_native_bind.aln`):** On x86-64, runs `alien-ir-verify --image`, per-function congruent-VA GAS/`as`/`ld`/`objdump` checking the closed 3-rewrite encoder set (branch relaxation, `leave` fusion, alignment NOPs), and total reachable user static-data grounding across 4 classes (`xstr_*` full object layout, C-strings & 40 B `xclo_*`, jump-table target VAs, startup-initialized
  slots). On AArch64, runs `alien-ir-verify --arch aarch64 --legacy-dump`.

---

## 5. Stage 3: End-to-End Wasm32 Binary Certificate (`TvWasmDecode.lean`, `TvStage3Wasm.lean`, `TvCompose.lean`)

- **Balanced `ByteTree` & decoder (`TvWasmDecode.lean`):** 256-byte LE GMP `Nat` leaves (`O(log B)` reads; spike verified `27,233 B` `-O2` `.wasm` in `1.02-1.35 s` ). Validates exact magic/version, canonical section order, zero imports, absent Start, Section 3/10 count equality, active Element/Data bounds, post-shaking `GlobalRoleMap` (`checkGlobalRolesSection6`), and exact `__wasm_*` stub roles (`TvWasmDecode` + embedded
  `tools/tv/tv_wasm_validate.aln` ).
- **Manifest memory, frames & observation-bound ABI (`TvStage3Wasm.lean`):**
  - Verifies disjoint end-exclusive linear-memory regions (`4096 + tcSize <= shadow_lo < shadow_hi <= outbuf < lasterr < scratch < data_base <= ffi_base`), immutable `rodataImage` physical tiling & sparse Section 11 reconstruction, exact `(addr - 4096) >=u $memlim4k` bounds polarity, and mode-safe user TC write bounds (`[512, tcSize - 128)`).
  - Models gate-parameterized Wasm GC scanner (`0 < nsl < 65536`, `$g_tsb == $fp - 8*(N + 1)`), inline prologue `memory.fill`, all 3 outlined frame variants (Variant A `__wasm_pro*`, Variant B `__wasm_pro0*`, Variant C SSP-only `__wasm_pro_{nat,ssp384}*`), single- and multi-slot shadow stubs (`__wasm_r012`/`__wasm_w012`), and TC/global roots.
  - Enforces exact bidirectional Section 7 export schema (`allExports`, non-empty `certifiedExports`, mode-pinned `alien_last_error`/`alien_exit_code`), sequenced `runtime_init ; initRoot ; export`, and all 3 `export-c` wrapper routes (MCU leaf-zero, outlined-leaf, generic/mixed).
- **Composition (`TvCompose.lean`):** `source_to_wasm_sound` composes `validateWasmModuleFull`, Stage 1 as `checkStage1Mod || checkStage1ModSubset`, and `checkWasmMod` into unconditional `WasmRefinesAirH` (`0 sorry`, zero custom axioms). The subset leg covers helpers the dead-twin pass pruned after inlining them everywhere, and it's sound for this conclusion because `checkWasmMod_sound` proves every `userFnMap` and `certifiedExports` function survives in the optimized module. The driver separately checks the concatenated program's `(export-c ...)` declarations, dependencies included, against the compiler metadata, since neither checker can see an export dropped from AIR-L, metadata and binary alike. `source_to_mir_sound` composes Stages 1 and 2 for native targets, where executables still take the strict checker only.

---

## 6. 51-Fixture Single-Mutation Negative Gate & Differential Fidelity Gate

- **Anti-cheating rules & Gate A vs Gate B split:** One fixed target, one mutation, one positive partner, one distinguishing observation per ID. Gate A (`tv_suite_test.aln` + `TvMutantsNeg.lean` ) requires `100%` kill on all 51 scored negatives (without publishing `<out>` ), plus 12 universal Lean `forall wit, check ... = false` theorems. Gate B (`tests/tv/run_tv_negatives.aln`, `GB1..GB4` ) independently validates concrete
  runtime-premise fidelity.
- **Frozen 51-fixture Gate A catalog (`18 + 12 + 9 + 1 + 3 + 8 = 51`):**
  - Stage 1 semantic (`18`: `M1..M12b`, `M27a`, `M28`, `M31`, `M32`): BCE upper/neg-index, tag shift, signedness, shift-combine, `sar`/`shr`, `sext`/`zext`, dropped `h.check`/entry guard, swapped `br`, TCO arg swap, folded offset, FBIP `rodata`/alias write, floored `fx.div`, reordered store, divergence collapse/insertion.
  - Stage 2 native MIR/RA/GC (`12`: `M13..M18c`, `M29a..d`): missing GC spill, raw in GC slot, clobbered `rbx`, parallel-copy swap, wrong reload offset, shrunk/NHR/oversized `[rbp - 8]`, `RFLAGS`/`NZCV` clobber, missing post-safepoint / cold-safepoint reload.
  - Stage 3 Wasm32 semantic (`9`: `M19a..M23`, `M25`): `shr_u`, missing `div_s` guard, swapped local, wrong offset, missing bounds guard, wrong `nsl`, missing caller reload, wrong `br` depth, discarded wrapper return.
  - Invalid witness (`1`: `M27b` `k = 64`), malformed Wasm structure/instantiability (`3`: `M33a..c`), and provenance/data-binding/compaction (`8`: `M24a..c`, `M26a..b`, `M30a..b`, `M34`).
- **Differential fidelity gate (`tests/tv/tv_diff_fidelity_test.aln`):** `58` boundary vectors comparing `TvSemantics`, `TvStage2`, and `TvStage3Wasm` against live compiled binaries across x86-64, AArch64 (`qemu-aarch64`), and Wasm32 (`node`).

---

## 7. Real-Kernel Pilots & Performance Discipline

- **4 certified pilot groups (`--caps none --strict-types`, `-O2`):**
  1. FIPS 203 ML-KEM (`lib/crypto_mlkem_ntt.aln`: `montgomery-reduce`, `barrett-reduce`, `fqmul`, `compress-d`, `decompress-d`) across x86-64, AArch64 MIR, Wasm32 `--lib`.
  2. FIPS 197 Bitsliced AES (`lib/crypto_aes_ct.aln`: `aes-ct-sub-word`, 113-gate Boyar-Peralta circuit) across all 3 targets.
  3. Zstd FSE (`lib/compressors_mods/zstd_fse.aln`: Tier A scalar `fse-{symbol,width,base}` across all 3 targets; Tier B `str`-taking `reverse-end`/`bits-at` on native).
  4. Whole-module standalone kernels (`tests/tv/run_tv_pilots.aln`: `K1` recursive sum, `K2` poly pack, `K3` branch/select mix, `K4` Wasm32 `--wasm-compact`/EH/BCE/load-diamond suite, `Scale-70` 70-function scaling kernel).
- **Performance discipline:** `0.0%` emitted `-O1`/`-O2` runtime overhead; `<= 0.5%` default compile-time delta without `--verify-compile`; `< 3 s` target Lean 4.36.0 check latency per scalar pilot.

---

## 8. File/LOC Budget & Phased Implementation Waves

- **Reconciled budget (all files `<= 3,000` LOC, fns `<= 150` LOC, `max-waivers = 0`):**
  - `src/`: `+226 <= +232` net LOC (`xa_comp_mod_mir` `+117`, `xa_be_a64_tramp` `+54`, `xa_comp_mod_obj` `+17`, `xa_comp_mod_m4b_b` `+17`, `xa_be_a64_prog_b` `+14`, `xa_obj_wasm` `+5`, `xa_be_wasm` `+2`; `+0` in `xa_comp_o2`, `xa_comp_mod_mprelude`, `xa_be_wasm_vec`, `xa_dwarf*`).
  - `tools/`: CLI `+51` LOC; trusted TV drivers (`alien_tv_driver` `864`, `tv_snap_conv` `2,343`, `tv_native_bind` `1,333`, `tv_wasm_validate` `771`) + untrusted `tv_witness_s{1,2,3}.aln`.
  - `bench/verify/`: 7 `Init`-only Lean modules (`134` public / `321` total theorems, `0 sorry`) + `run_verify.aln` (`+76`) + `Makefile` (`+66`: `verify-tv`, `test-tv`, `build/alien-tv`).
- **4-wave plan:** Wave 1 (Lean checkers/proofs + `rv-tv-modules` + fidelity gate) -> Wave 2 (`src/` hooks + staging driver + witnesses + byte-parity gate) -> Wave 3 (4 pilot groups + 51-mutant Gate A + Gate B + repo gates) -> Wave 4 (unanimous 3-LLM audit + docs sync).

---

## 9. Security, Hygiene, Complexity & Non-Goals

- **OSS hygiene & complexity:** `STRICT_IP_HITS = 0`; quasi-linear Lean kernel (`O((B_meta + B_dec + B_data) log B + (S + A + #gaps) log S + (I_pair + E_pair) log N)`) and driver (`O(B + B_lit + (S + A) log S + K log K)`) bounds.
- **v1 non-goals:** Formal verification of frontend, toolchain binaries, runtime library `rt_*`, or AArch64 encoding/`qs-guard`; closure creation/escape & indirect calls (`call.clo`/`call_indirect`/`xa-try`/`pmap*`); `-O0`, native `--lib`, `--lib-prefix`, `--wasm-{embedded,no-simd,no-tail-call}`, `with-arena`, general heap-alias analysis beyond `!T`, IEEE FP rounding, OOM/stack limits, and constant-time side channels.
