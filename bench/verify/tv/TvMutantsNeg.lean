/-
  TvMutantsNeg.lean -- 12 Universal Whole-Checker Negative Mutant Theorems + 2 Closed Composed Positives

  Zero sorry, standard Lean axioms only (propext, Classical.choice, Quot.sound),
  zero native_decide, Init-only.

  Proves:
  A. TWO closed end-to-end composed positive execution theorems (proving non-vacuity!):
     1. `closed_native_pipeline_refines`: `add3(x,y) = x*3 + y` strength-reduced to
        `(x<<2)-x+y` in AIR-L -> real physical x86-64 MIR registers -> `source_to_mir_sound`
        AND exact concrete execution `add3(10, 12) = [42]`.
     2. `closed_wasm_pipeline_refines`: `add2(x,y) = x + y` compiled to real encoded
        Wasm32 binary bytes -> `source_to_wasm_export_refines` AND exact fresh-instance
        execution `add2(19, 23) = [42]`.
  B. ALL 12 exact Section 6.2 universal whole-checker mutant rejection theorems
     (`∀ wit, checkStage1Mod / checkStage2Mod / checkWasmMod ... wit = false`),
     proved universally over ALL possible witness structures via semantic soundness
     (`checkStage1Mod_eval_eq`, `checkStage2Mod_eval_eq`, `checkWasmMod_eval_eq`):
     - Stage 1 (8): M1, M2, M3, M4, M5, M6, M10, M12b
     - Stage 2 (2): M13, M16
     - Stage 3 (2): M19a (`i64.shr_u` -> `i64.shr_s`), M25 (export wrapper returning 0)
  C. Exact mode-pinned `checkWasmLastErrorBody` negative proofs for all 3 modes (a/b/c).
-/

import TvSemantics
import TvStage1
import TvStage2
import TvWasmDecode
import TvStage3Wasm
import TvCompose

namespace AlienTV

-- ============================================================================
-- A. Closed End-to-End Composed Positive Execution Theorems (Non-Vacuity!)
-- ============================================================================

/-- Positive 1 (Native): Source `add3(x, y) = x*3 + y` -> strength-reduced AIR-L `(x<<2)-x+y` -> physical x86-64 MIR! -/
def posAdd3Src : AirMod :=
  { funcs := [{ name := "add3", params := [0, 1], blks := [{
      blkId := 0, params := [0, 1],
      insts := [{ dst := 2, op := .const64 3 }, { dst := 3, op := .bin .mul 0 2 }, { dst := 4, op := .bin .add 3 1 }],
      term := .ret [4] }] }] }
def posAdd3Opt : AirMod :=
  { funcs := [{ name := "add3", params := [10, 11], blks := [{
      blkId := 0, params := [10, 11],
      insts := [{ dst := 12, op := .const64 2 },
                { dst := 13, op := .bin .shl 10 12 }, { dst := 14, op := .bin .sub 13 10 },
                { dst := 15, op := .bin .add 14 11 }],
      term := .ret [15] }] }] }
def posAdd3Mir : MirMod :=
  { funcs := [{ name := "add3", paramRegs := [7, 6], frameBytes := 8, savedCalleeRegs := [], blks := [{
      blkId := 0, paramRegs := [7, 6],
      insts := [.movReg 0 7, .aluImm .shl 0 0 2 true, .aluBin .sub 0 0 7 true, .aluBin .add 0 0 6 true],
      term := .ret 0 }] }] }
theorem closed_native_pipeline_refines :
    RefinesModH2Mir posAdd3Src posAdd3Mir x64Abi ∧
    MirBehav x64Abi posAdd3Mir "add3" [10, 12] (.fin (.ret [42] [])) := by
  refine ⟨source_to_mir_sound posAdd3Src posAdd3Opt posAdd3Mir x64Abi {} {} (by decide) (by decide), ?_⟩
  refine ⟨1, ?_⟩
  simp [evalMirFnSt, posAdd3Mir, findMirFn?, mirBindEntryArgs, regBindList, regSet, evalMirInsts, x64Abi, evalPureBin,
        tvShl64, tvSub64, tvAdd64]
  decide

/-- Positive 2 (Wasm32): Real encoded Wasm32 module for `add2(x, y) = x + y`! -/
def posWasmLayout : WasmLayoutBounds :=
  { tcSize := 65536, shadowLo := 135168, shadowHi := 1183744, outbuf := 1183744, outbufCap := 1048576,
    lasterr := 2232320, scratch := 2236416, dataBase := 2240512, imageEnd := 2240512, ffiBase := 2240512,
    ffiSize := 4096, hpInit := 2244608, memlim := 8388608, staticRootsLo := 2240512, staticRootsHi := 2240512,
    mutGlobalsLo := 2240512, mutGlobalsHi := 2240512, constGlobalsLo := 2240512, constGlobalsHi := 2240512,
    constFrozenLo := 2240512, constFrozenHi := 2240512 }
def posWasmRoles : GlobalRoleMap :=
  { gHp := 0, gMemlim := 4, gShSp := 3, gInited := 5, gLeafErr := none, gOutLen := 15, gGcStress := 6,
    gGcStressCount := 7, gPromoted := [], gFp := 2, gInEntry := 8, gMemlim1 := 10, gMemlim8 := 13 }
private def ulebBytes (n : Nat) : List UInt8 :=
  if n < 128 then [UInt8.ofNat n] else [UInt8.ofNat ((n % 128) ||| 0x80), UInt8.ofNat (n / 128)]

/-- Build a complete real-wrapped Wasm32 module with 16 Section 6 globals matching `posWasmRoles` & `posWasmLayout`,
    verified `sync_memlim` (fn 0), `reset_state` (fn 1), `restore_state` (fn 2), `__wasm_rt_init` (fn 3),
    `user_main` (fn 4, calls `add2(19, 23)`), real `main () -> i32` wrapper (fn 5, exported as `"main"`),
    and `add2 (i64, i64) -> i64` (fn 6 = `bodyBytes`). ZERO direct-export bypass! -/
def mkMinimalWasmBinary (bodyBytes : List UInt8) : List UInt8 :=
  let prefixBytes : List UInt8 :=
    [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00, 0x01, 0x1b, 0x05, 0x60, 0x00, 0x00, 0x60, 0x06, 0x7e, 0x7e, 0x7e,
      0x7e, 0x7e, 0x7e, 0x00, 0x60, 0x00, 0x01, 0x7e, 0x60, 0x00, 0x01, 0x7f, 0x60, 0x02, 0x7e, 0x7e, 0x01, 0x7e, 0x03,
      0x08, 0x07, 0x00, 0x00, 0x01, 0x00, 0x02, 0x03, 0x04, 0x05, 0x04, 0x01, 0x00, 0x80, 0x01, 0x06, 0x66, 0x10, 0x7e,
      0x01, 0x42, 0x00, 0x0b, 0x7e, 0x01, 0x42, 0x00, 0x0b, 0x7e, 0x01, 0x42, 0x00, 0x0b, 0x7e, 0x01, 0x42, 0x80, 0xa0,
      0xc8, 0x00, 0x0b, 0x7e, 0x01, 0x42, 0x80, 0xe0, 0xff, 0x03, 0x0b, 0x7f, 0x01, 0x41, 0x00, 0x0b, 0x7f, 0x01, 0x41,
      0x00, 0x0b, 0x7e, 0x01, 0x42, 0x00, 0x0b, 0x7f, 0x01, 0x41, 0x00, 0x0b, 0x7e, 0x01, 0x42, 0x00, 0x0b, 0x7e, 0x01,
      0x42, 0xff, 0xdf, 0xff, 0x03, 0x0b, 0x7e, 0x01, 0x42, 0xfe, 0xdf, 0xff, 0x03, 0x0b, 0x7e, 0x01, 0x42, 0xfc, 0xdf,
      0xff, 0x03, 0x0b, 0x7e, 0x01, 0x42, 0xf8, 0xdf, 0xff, 0x03, 0x0b, 0x7e, 0x01, 0x42, 0xf0, 0xdf, 0xff, 0x03, 0x0b,
      0x7f, 0x01, 0x41, 0x00, 0x0b, 0x07, 0x08, 0x01, 0x04, 0x6d, 0x61, 0x69, 0x6e, 0x00, 0x05]
  let f03 : List UInt8 :=
    [0x3d, 0x01, 0x01, 0x7e, 0x3f, 0x00, 0xad, 0x42, 0x10, 0x86, 0x42, 0x80, 0x20, 0x7d, 0x22, 0x00, 0x23, 0x04, 0x52,
      0x04, 0x40, 0x20, 0x00, 0x24, 0x04, 0x23, 0x04, 0x42, 0x01, 0x7d, 0x24, 0x0a, 0x23, 0x04, 0x42, 0x02, 0x7d, 0x24,
      0x0b, 0x23, 0x04, 0x42, 0x04, 0x7d, 0x24, 0x0c, 0x23, 0x04, 0x42, 0x08, 0x7d, 0x24, 0x0d, 0x23, 0x04, 0x42, 0x10,
      0x7d, 0x24, 0x0e, 0x0b, 0x0b, 0x15, 0x00, 0x42, 0x80, 0xa0, 0xc8, 0x00, 0x24, 0x03, 0x42, 0x00, 0x24, 0x02, 0x41,
      0x00, 0x24, 0x0f, 0x41, 0x00, 0x24, 0x08, 0x0b, 0x2b, 0x01, 0x01, 0x7f, 0x20, 0x00, 0x24, 0x03, 0x20, 0x01, 0x24,
      0x02, 0x23, 0x02, 0xa7, 0x22, 0x06, 0x04, 0x40, 0x20, 0x06, 0x41, 0x08, 0x6b, 0x22, 0x06, 0x20, 0x06, 0x28, 0x02,
      0x00, 0x41, 0x03, 0x74, 0x6b, 0x24, 0x0f, 0x05, 0x41, 0x00, 0x24, 0x0f, 0x0b, 0x0b, 0x19, 0x00, 0x23, 0x05, 0x41,
      0x02, 0x4e, 0x04, 0x40, 0x0f, 0x0b, 0x23, 0x05, 0x04, 0x40, 0x00, 0x0b, 0x41, 0x01, 0x24, 0x05, 0x41, 0x02, 0x24,
      0x05, 0x0b]
  let f4 : List UInt8 := [0x08, 0x00, 0x42, 0x13, 0x42, 0x17, 0x10, 0x06, 0x0b]
  let f5 : List UInt8 :=
    [0x56, 0x07, 0x01, 0x7e, 0x01, 0x7e, 0x01, 0x7e, 0x01, 0x7e, 0x01, 0x7e, 0x01, 0x7e, 0x01, 0x7e, 0x10, 0x00, 0x23,
      0x08, 0x04, 0x40, 0x10, 0x01, 0x0b, 0x41, 0x01, 0x24, 0x08, 0x23, 0x03, 0x21, 0x00, 0x23, 0x02, 0x21, 0x01, 0x41,
      0xc0, 0xc3, 0x04, 0x29, 0x03, 0x00, 0x21, 0x02, 0x10, 0x03, 0x10, 0x04, 0x22, 0x06, 0x42, 0x07, 0x83, 0x50, 0x04,
      0x7f, 0x20, 0x06, 0x42, 0x03, 0x87, 0xa7, 0x05, 0x41, 0x00, 0x0b, 0x20, 0x00, 0x20, 0x01, 0x20, 0x03, 0x20, 0x04,
      0x20, 0x02, 0x20, 0x05, 0x10, 0x02, 0x41, 0x00, 0x24, 0x08, 0x0b]
  let f6 := ulebBytes bodyBytes.length ++ bodyBytes; let codeBody := [0x07] ++ f03 ++ f4 ++ f5 ++ f6
  prefixBytes ++ [0x0a] ++ ulebBytes codeBody.length ++ codeBody
private def posMainAirFn : AirFn :=
  { name := "main", params := [], blks := [{ blkId := 0, params := [], insts := [{ dst := 0, op := .const64 19 },
  { dst := 1, op := .const64 23 }, { dst := 2, op := .call "add2" [0, 1] }], term := .ret [2] }] }
def posAdd2Air : AirMod :=
  { funcs := [posMainAirFn,
      { name := "add2", params := [0, 1], blks := [{
        blkId := 0, params := [0, 1], insts := [{ dst := 2, op := .bin .add 0 1 }], term := .ret [2] }] }] }
def posAdd2WasmBytes : List UInt8 :=
  mkMinimalWasmBinary [0x00, 0x20, 0x00, 0x20, 0x01, 0x7c, 0x0b] -- 0 locals, local.get 0, local.get 1, i64.add, end
def posAdd2BT : ByteTree := ByteTree.ofByteList posAdd2WasmBytes
def posAdd2Manifest : TvManifest :=
  { roots := ["main"], needsRuntimeInit := false, initRoot := none,
    allExports := [{ name := "main", kind := 0, funcIdx := 5, paramTypes := [], retTypes := [0x7f] }],
    certifiedExports := [("main", 5, "main")], userFnMap := [("main", 4), ("add2", 6)], lastErrExportIdx := 0,
    exitCodeExportIdx := 0, useLe := false, reuseP := false, transcript := [], wasmLayout := posWasmLayout }
theorem closed_wasm_pipeline_refines :
    WasmRefinesAirH posAdd2Air posAdd2BT posAdd2WasmBytes.length posAdd2Manifest posWasmRoles ∧
    WasmBehav posAdd2BT posAdd2WasmBytes.length 6 [19, 23] (.fin (.ret [42] [])) [] posWasmRoles.gShSp := by
  have hValid : validateWasmModuleFull posAdd2BT posAdd2WasmBytes.length = true := by decide +kernel
  have hRef := source_to_wasm_sound posAdd2Air posAdd2Air posAdd2BT posAdd2WasmBytes.length
    posAdd2Manifest posWasmRoles {} {} hValid (by decide) (by decide +kernel)
  refine ⟨hRef, ?_⟩
  obtain ⟨_, idx, hdec, _, _, _, _, _, _, _, _⟩ := hRef
  refine ⟨idx, 1, hdec, ?_⟩
  have hft : (idx.funcTypes[6]? >>= fun ti => idx.types[ti]?) = some { params := [126, 126], rets := [126] } := by
    have hok : (match decodeWasmModuleOnce posAdd2BT posAdd2WasmBytes.length with
      | some i => decide ((i.funcTypes[6]? >>= fun ti => i.types[ti]?) = some { params := [126, 126], rets := [126] })
      | none => false) = true := by decide +kernel
    rw [hdec] at hok; exact of_decide_eq_true hok
  have hbd : (idx.codes[6]? >>= decodeWasmFuncBody posAdd2BT) =
      some { localTypes := [], insts := [.localGet 0, .localGet 1, .arithOp 0x7c, .endOp] } := by
    have hok : (match decodeWasmModuleOnce posAdd2BT posAdd2WasmBytes.length with
      | some i => decide ((i.codes[6]? >>= decodeWasmFuncBody posAdd2BT) =
          some { localTypes := [], insts := [.localGet 0, .localGet 1, .arithOp 0x7c, .endOp] })
      | none => false) = true := by decide +kernel
    rw [hdec] at hok; exact of_decide_eq_true hok
  simp [evalWasmFuncSt, hft, hbd, initLocals, evalWasmInsts, wasmI32Cmp?, wasmI32Bin?, wasmOpToPureBin?, evalPureBin, tvAdd64]

-- ============================================================================
-- B. ALL 12 Exact Section 6.2 Universal Whole-Checker Negative Mutant Theorems
-- ============================================================================

private theorem evalAirFn_det_obs (mod : AirMod) (nm : String) (args : List Int64) (o1 o2 : Obs) (f1 f2 : Nat)
    (h1 : evalAirFn mod nm args {} f1 = .done o1) (h2 : evalAirFn mod nm args {} f2 = .done o2) : o1 = o2 := by
  have h1' := evalAirFn_mono mod nm args {} o1 f1 (Nat.max f1 f2) (Nat.le_max_left _ _) h1
  have h2' := evalAirFn_mono mod nm args {} o2 f2 (Nat.max f1 f2) (Nat.le_max_right _ _) h2
  rw [h1'] at h2'; cases h2'; rfl
private theorem evalMirFnSt_det_obs (abi : TargetAbi) (mod : MirMod) (nm : String) (args : List Int64)
    (o1 o2 : Obs) (f1 f2 : Nat) (h1 : evalMirFnSt abi mod nm args {} f1 = .done o1)
    (h2 : evalMirFnSt abi mod nm args {} f2 = .done o2) : o1 = o2 := by
  have h1' := (evalMir_mono_aux abi mod f1).2 nm args {} o1 (Nat.max f1 f2) (Nat.le_max_left _ _) h1
  have h2' := (evalMir_mono_aux abi mod f2).2 nm args {} o2 (Nat.max f1 f2) (Nat.le_max_right _ _) h2
  rw [h1'] at h2'; cases h2'; rfl
private theorem evalWasmFuncSt_det_obs (bt : ByteTree) (idx : WasmModuleIndex) (stubs : List (Nat × WasmStubRole))
    (gShSp : Nat) (fidx : Nat) (args : List Int64) (o1 o2 : Obs) (f1 f2 : Nat)
    (h1 : evalWasmFuncSt bt idx stubs gShSp fidx args {} f1 = .done o1)
    (h2 : evalWasmFuncSt bt idx stubs gShSp fidx args {} f2 = .done o2) : o1 = o2 := by
  have h1' := (evalWasm_mono_aux bt idx stubs gShSp f1).2 fidx args {} o1 (Nat.max f1 f2) (Nat.le_max_left _ _) h1
  have h2' := (evalWasm_mono_aux bt idx stubs gShSp f2).2 fidx args {} o2 (Nat.max f1 f2) (Nat.le_max_right _ _) h2
  rw [h1'] at h2'; cases h2'; rfl
private theorem stage1_reject_of_witness (src bad : AirMod) (nm : String) (args : List Int64) (o1 o2 : Obs)
    (hne : o1 ≠ o2) (f1 f2 : Nat)
    (h1 : evalAirFn src nm args {} f1 = .done o1) (h2 : evalAirFn bad nm args {} f2 = .done o2)
    (hnotub : o1 ≠ .ub := by decide) :
    ∀ wit : Stage1Witness, checkStage1Mod src bad wit = false := by
  intro wit; cases hc : checkStage1Mod src bad wit with | false => rfl | true => ?_
  have hsrc : exists f, findFn? src nm = some f := by
    cases hf : findFn? src nm with
    | some f => exact Exists.intro f rfl
    | none => simp [evalAirFn, hf] at h1; exact absurd h1.symm hnotub
  cases (checkStage1Mod_eval_eq src bad wit hc nm args {} o1 hsrc).mp (Exists.intro f1 h1) with
  | intro f' hf' => exact absurd (evalAirFn_det_obs bad nm args o1 o2 f' f2 hf' h2) hne

/-- Stage 2 rejection from one concrete run whose MIR outcome differs from the AIR-L outcome. -/
private theorem stage2_reject_of_witness (opt : AirMod) (bad : MirMod) (abi : TargetAbi) (nm : String)
    (args : List Int64) (o1 o2 : Obs) (hne : Ne o1 o2) (f1 f2 : Nat) (h1 : evalAirFn opt nm args {} f1 = .done o1)
    (h2 : evalMirFnSt abi bad nm args {} f2 = .done o2) : forall wit, checkStage2Mod opt bad abi wit = false := by
  intro wit; cases hc : checkStage2Mod opt bad abi wit with | false => rfl | true => ?_
  cases (checkStage2Mod_eval_eq opt bad abi wit hc nm args {} o1).mp (Exists.intro f1 h1) with
  | intro f' hf' => exact absurd (evalMirFnSt_det_obs abi bad nm args o1 o2 f' f2 hf' h2) hne

/-- Stage 3 rejection from one concrete run of user function `fidx` whose decoded Wasm32 outcome differs
    from the AIR-L outcome. -/
private theorem stage3_reject_of_witness (opt : AirMod) (bt : ByteTree) (len : Nat) (m : TvManifest)
    (g : GlobalRoleMap) (nm : String) (fidx : Nat) (hmem : Membership.mem m.userFnMap (nm, fidx))
    (args : List Int64) (o1 o2 : Obs) (hne : Ne o1 o2) (f1 f2 : Nat)
    (hsome : (decodeWasmModuleOnce bt len).isSome = true) (h1 : evalAirFn opt nm args {} f1 = .done o1)
    (h2 : forall idx, decodeWasmModuleOnce bt len = some idx ->
      evalWasmFuncSt bt idx m.stubRoles g.gShSp fidx args {} f2 = .done o2) :
    forall wit, checkWasmMod opt bt len m g wit = false := by
  intro wit; cases hc : checkWasmMod opt bt len m g wit with | false => rfl | true => ?_
  cases hdec : decodeWasmModuleOnce bt len with | none => rw [hdec] at hsome; cases hsome | some idx => ?_
  cases (checkWasmMod_eval_eq opt bt len m g wit idx hdec hc nm fidx hmem args {} o1).mp (Exists.intro f1 h1) with
  | intro f' hf' => ?_
  exact absurd (evalWasmFuncSt_det_obs bt idx m.stubRoles g.gShSp fidx args o1 o2 f' f2 hf' (h2 idx hdec)) hne

-- M1 (Stage 1): Wrong constant fold `10 + 12` folded to `23` instead of `22`.
def m1Src : AirMod :=
  { funcs := [{ name := "f", params := [], blks := [{
      blkId := 0, params := [],
      insts := [{ dst := 0, op := .const64 10 }, { dst := 1, op := .const64 12 }, { dst := 2, op := .bin .add 0 1 }],
      term := .ret [2] }] }] }
def m1BadOpt : AirMod :=
  { funcs := [{ name := "f", params := [], blks := [{
      blkId := 0, params := [], insts := [{ dst := 0, op := .const64 23 }], term := .ret [0] }] }] }
theorem m1_const_fold_bug_universal :
    ∀ wit : Stage1Witness, checkStage1Mod m1Src m1BadOpt wit = false :=
  stage1_reject_of_witness m1Src m1BadOpt "f" [] (.ret [22] []) (.ret [23] []) (by decide) 1 1
    (by simp [evalAirFn, m1Src, findFn?, envBindList, evalAirInsts, envSet, evalPureBin, tvAdd64, evalVars])
    (by simp [evalAirFn, m1BadOpt, findFn?, envBindList, evalAirInsts, envSet, evalVars])

-- M2 (Stage 1): Unsigned shift `shrU` replaced by signed shift `shrS`.
def m2Src : AirMod :=
  { funcs := [{ name := "f", params := [0], blks := [{
      blkId := 0, params := [0], insts := [{ dst := 1, op := .const64 1 }, { dst := 2, op := .bin .shrU 0 1 }],
      term := .ret [2] }] }] }
def m2BadOpt : AirMod :=
  { funcs := [{ name := "f", params := [0], blks := [{
      blkId := 0, params := [0], insts := [{ dst := 1, op := .const64 1 }, { dst := 2, op := .bin .shrS 0 1 }],
      term := .ret [2] }] }] }
theorem m2_shr_sign_bug_universal :
    ∀ wit : Stage1Witness, checkStage1Mod m2Src m2BadOpt wit = false :=
  stage1_reject_of_witness m2Src m2BadOpt "f" [-2] (.ret [tvShrU64 (-2) 1] []) (.ret [tvShrS64 (-2) 1] [])
    (by decide) 1 1
    (by simp [evalAirFn, m2Src, findFn?, envBindList, evalAirInsts, envSet, evalPureBin, evalVars])
    (by simp [evalAirFn, m2BadOpt, findFn?, envBindList, evalAirInsts, envSet, evalPureBin, evalVars])

-- M3 (Stage 1): Unsound bounds-check elimination on unknown index `x` and length `n`.
def m3Src : AirMod :=
  { funcs := [{ name := "f", params := [0, 1], blks := [{
      blkId := 0, params := [0, 1], insts := [{ dst := 2, op := .checkBounds 0 1 }], term := .ret [2] }] }] }
def m3BadOpt : AirMod :=
  { funcs := [{ name := "f", params := [0, 1], blks := [{
      blkId := 0, params := [0, 1], insts := [], term := .ret [0] }] }] }
theorem m3_bce_unsound_universal :
    ∀ wit : Stage1Witness, checkStage1Mod m3Src m3BadOpt wit = false :=
  stage1_reject_of_witness m3Src m3BadOpt "f" [5, 3] (.trap .boundsFail []) (.ret [5] [])
    (by decide) 1 1
    (by simp [evalAirFn, m3Src, findFn?, envBindList, evalAirInsts, envSet])
    (by simp [evalAirFn, m3BadOpt, findFn?, envBindList, evalAirInsts, envSet, evalVars])

-- M4 (Stage 1): Unsound tag-check elimination on unknown value `x`.
def m4Src : AirMod :=
  { funcs := [{ name := "f", params := [0], blks := [{
      blkId := 0, params := [0], insts := [{ dst := 1, op := .checkTag 0 0 }], term := .ret [1] }] }] }
def m4BadOpt : AirMod :=
  { funcs := [{ name := "f", params := [0], blks := [{ blkId := 0, params := [0], insts := [], term := .ret [0] }] }] }
theorem m4_tag_check_dropped_universal :
    ∀ wit : Stage1Witness, checkStage1Mod m4Src m4BadOpt wit = false :=
  stage1_reject_of_witness m4Src m4BadOpt "f" [1] (.trap .tagFail []) (.ret [1] [])
    (by decide) 1 1
    (by simp [evalAirFn, m4Src, findFn?, envBindList, evalAirInsts, envSet]; decide)
    (by simp [evalAirFn, m4BadOpt, findFn?, envBindList, evalAirInsts, envSet, evalVars])

-- M5 (Stage 1): Side-effecting instruction (`printI64`) dropped by bogus CSE/DCE.
def m5Src : AirMod :=
  { funcs := [{ name := "f", params := [0], blks := [{
      blkId := 0, params := [0], insts := [{ dst := 1, op := .printI64 0 }], term := .ret [1] }] }] }
def m5BadOpt : AirMod :=
  { funcs := [{ name := "f", params := [0], blks := [{ blkId := 0, params := [0], insts := [], term := .ret [0] }] }] }
theorem m5_cse_clobber_universal :
    ∀ wit : Stage1Witness, checkStage1Mod m5Src m5BadOpt wit = false :=
  stage1_reject_of_witness m5Src m5BadOpt "f" [7] (.ret [7] [7]) (.ret [7] [])
    (by decide) 1 1
    (by simp [evalAirFn, m5Src, findFn?, envBindList, evalAirInsts, envSet, evalVars])
    (by simp [evalAirFn, m5BadOpt, findFn?, envBindList, evalAirInsts, envSet, evalVars])

-- M6 (Stage 1): FBIP `reuseInPlace` on an aliased (copied, non-exclusive) buffer!
def m6Src : AirMod :=
  { funcs := [{ name := "f", params := [0], blks := [{
      blkId := 0, params := [0],
      insts := [{ dst := 1, op := .allocFresh 0 }, { dst := 2, op := .copy 1 }, { dst := 3, op := .reuseInPlace 1 0 }],
      term := .ret [3] }] }] }
theorem m6_fbip_alias_universal :
    ∀ wit : Stage1Witness, checkStage1Mod m6Src m6Src wit = false := by
  intro wit
  have hown : checkFnOwnership
      { name := "f", params := [0], blks := [{
          blkId := 0, params := [0],
          insts := [{ dst := 1, op := .allocFresh 0 },
                    { dst := 2, op := .copy 1 }, { dst := 3, op := .reuseInPlace 1 0 }],
          term := .ret [3] }] } = false := by decide
  simp [checkStage1Mod, checkModFnsRefinesFast, checkFnRefinesFast, checkStage1WithWorkersFast, checkFnRefinesWFast, buildAirFnMap_find?, m6Src, hown]

-- M10 (Stage 1): Inverted branch polarity (`br c 1 2` mutated to `br c 2 1`).
def m10Src : AirMod :=
  { funcs := [{ name := "f", params := [0], blks := [{ blkId := 0, params := [0], insts := [], term := .br 0 1 2 },
    { blkId := 1, params := [], insts := [{ dst := 1, op := .const64 11 }], term := .ret [1] },
    { blkId := 2, params := [], insts := [{ dst := 2, op := .const64 22 }], term := .ret [2] }] }] }
def m10BadOpt : AirMod :=
  { funcs := [{ name := "f", params := [0], blks := [{ blkId := 0, params := [0], insts := [], term := .br 0 2 1 },
    { blkId := 1, params := [], insts := [{ dst := 1, op := .const64 11 }], term := .ret [1] },
    { blkId := 2, params := [], insts := [{ dst := 2, op := .const64 22 }], term := .ret [2] }] }] }
theorem m10_wrong_branch_pol_universal :
    ∀ wit : Stage1Witness, checkStage1Mod m10Src m10BadOpt wit = false :=
  stage1_reject_of_witness m10Src m10BadOpt "f" [1] (.ret [11] []) (.ret [22] [])
    (by decide) 2 2
    (by simp [evalAirFn, m10Src, findFn?, envBindList, evalAirInsts, envSet, findBlk?, evalVars])
    (by simp [evalAirFn, m10BadOpt, findFn?, envBindList, evalAirInsts, envSet, findBlk?, evalVars])

-- M12b (Stage 1): Indirect/closure call escaping direct-only v1 scope!
def m12bBad : AirMod :=
  { funcs := [{ name := "f", params := [0], blks := [{
      blkId := 0, params := [0], insts := [{ dst := 1, op := .callIndirect 0 [] }], term := .ret [1] }] }] }
theorem m12b_direct_call_escape_universal :
    ∀ wit : Stage1Witness, checkStage1Mod m12bBad m12bBad wit = false := by
  intro wit; have hd : opIsDirectOnly (AirOp.callIndirect 0 []) = false := rfl
  simp [checkStage1Mod, checkDirectOnlyMod, checkDirectOnlyFn, m12bBad, hd]

-- M13 (Stage 2): Flag-clobbering ALU inserted between `cmpReg` and `jcc`!
def m13Opt : AirMod :=
  { funcs := [{ name := "f", params := [0, 1], blks := [
      { blkId := 0, params := [0, 1], insts := [{ dst := 2, op := .bin .ltS 0 1 }], term := .br 2 1 2 },
      { blkId := 1, params := [], insts := [{ dst := 3, op := .const64 1 }], term := .ret [3] },
      { blkId := 2, params := [], insts := [{ dst := 4, op := .const64 0 }], term := .ret [4] }] }] }
def m13BadMir : MirMod :=
  { funcs := [{ name := "f", paramRegs := [7, 6], frameBytes := 8, savedCalleeRegs := [], blks := [
      { blkId := 0, paramRegs := [7, 6],
        insts := [.cmpReg 7 6, .aluImm .add 0 7 1 true], -- clobbers flags BEFORE jcc!
        term := .jcc .ltS 1 2 },
      { blkId := 1, paramRegs := [], insts := [.movImm 0 1], term := .ret 0 },
      { blkId := 2, paramRegs := [], insts := [.movImm 0 0], term := .ret 0 }] }] }
theorem m13_flag_clobber_universal :
    ∀ wit : Stage2Witness, checkStage2Mod m13Opt m13BadMir x64Abi wit = false := by
  exact stage2_reject_of_witness m13Opt m13BadMir x64Abi "f" [1, 2] (.ret [1] []) .ub (by decide) 2 2
    (by simp [evalAirFn, m13Opt, findFn?, envBindList, evalAirInsts, envSet, evalPureBin, tvLtS64, findBlk?, evalVars])
    (by simp [evalMirFnSt, m13BadMir, findMirFn?, mirBindEntryArgs, regBindList, seedCalleeRegs, seedCalleeRegsWith, regSet,
      evalMirInsts, x64Abi, evalPureBin, tvAdd64])

-- M16 (Stage 2): Cyclic parallel-copy swap clobber `[(7, 6), (6, 7)]`!
def m16Opt : AirMod :=
  { funcs := [{ name := "f", params := [0, 1], blks := [{
      blkId := 0, params := [0, 1], insts := [{ dst := 2, op := .bin .sub 1 0 }], term := .ret [2] }] }] }
def m16BadMir : MirMod :=
  { funcs := [{ name := "f", paramRegs := [7, 6], frameBytes := 8, savedCalleeRegs := [], blks := [{
      blkId := 0, paramRegs := [7, 6], insts := [.parCopy [(7, 6), (6, 7)], .aluBin .sub 0 7 6 true],
      term := .ret 0 }] }] }
theorem m16_parcopy_swap_clobber_universal :
    ∀ wit : Stage2Witness, checkStage2Mod m16Opt m16BadMir x64Abi wit = false := by
  exact stage2_reject_of_witness m16Opt m16BadMir x64Abi "f" [10, 30] (.ret [20] []) (.ret [0] []) (by decide) 1 1
    (by simp [evalAirFn, m16Opt, findFn?, envBindList, evalAirInsts, envSet, evalPureBin, tvSub64, evalVars])
    (by simp [evalMirFnSt, m16BadMir, findMirFn?, mirBindEntryArgs, regBindList, seedCalleeRegs, seedCalleeRegsWith, regSet,
      evalMirInsts, execParCopy, x64Abi, evalPureBin, tvSub64])

-- M19a (Stage 3 Wasm32): `i64.shr_u` (`0x88`) mutated to `i64.shr_s` (`0x87`) in real Wasm32 binary!
def m19aOpt : AirMod :=
  { funcs := [posMainAirFn,
      { name := "add2", params := [0, 1], blks := [{
        blkId := 0, params := [0, 1], insts := [{ dst := 2, op := .bin .shrU 0 1 }], term := .ret [2] }] }] }
def m19aBadBytes : List UInt8 :=
  mkMinimalWasmBinary [0x00, 0x20, 0x00, 0x20, 0x01, 0x87, 0x0b] -- 0x87 = i64.shr_s (BUG!)
def m19aBadBT : ByteTree := ByteTree.ofByteList m19aBadBytes
theorem m19a_wasm_shr_sign_universal :
    ∀ wit : Stage3Witness,
      checkWasmMod m19aOpt m19aBadBT m19aBadBytes.length posAdd2Manifest posWasmRoles wit = false := by
  refine stage3_reject_of_witness m19aOpt m19aBadBT m19aBadBytes.length posAdd2Manifest posWasmRoles "add2" 6
    (by simp [posAdd2Manifest]) [-2, 1] (.ret [tvShrU64 (-2) 1] []) (.ret [tvShrS64 (-2) 1] []) (by decide) 1 1
    (by decide +kernel) (by simp [evalAirFn, m19aOpt, posMainAirFn, findFn?, envBindList, evalAirInsts, envSet, evalPureBin,
      evalVars]) fun idx hdec => ?_
  have hft : (idx.funcTypes[6]? >>= fun ti => idx.types[ti]?) = some { params := [126, 126], rets := [126] } := by
    have hok : (match decodeWasmModuleOnce m19aBadBT m19aBadBytes.length with
      | some i => decide ((i.funcTypes[6]? >>= fun ti => i.types[ti]?) = some { params := [126, 126], rets := [126] })
      | none => false) = true := by decide +kernel
    rw [hdec] at hok; exact of_decide_eq_true hok
  have hbd : (idx.codes[6]? >>= decodeWasmFuncBody m19aBadBT) =
      some { localTypes := [], insts := [.localGet 0, .localGet 1, .arithOp 0x87, .endOp] } := by
    have hok : (match decodeWasmModuleOnce m19aBadBT m19aBadBytes.length with
      | some i => decide ((i.codes[6]? >>= decodeWasmFuncBody m19aBadBT) =
          some { localTypes := [], insts := [.localGet 0, .localGet 1, .arithOp 0x87, .endOp] })
      | none => false) = true := by decide +kernel
    rw [hdec] at hok; exact of_decide_eq_true hok
  simp [evalWasmFuncSt, hft, hbd, initLocals, evalWasmInsts, wasmI32Cmp?, wasmI32Bin?, wasmOpToPureBin?, evalPureBin]

-- M25 (Stage 3 Wasm32): Export wrapper returns constant `0` instead of user `add2` result!
def m25BadBytes : List UInt8 := mkMinimalWasmBinary [0x00, 0x42, 0x00, 0x0b] -- 0 locals, i64.const 0, end (BUG!)
def m25BadBT : ByteTree := ByteTree.ofByteList m25BadBytes
theorem m25_wasm_export_ret0_universal :
    ∀ wit : Stage3Witness,
      checkWasmMod posAdd2Air m25BadBT m25BadBytes.length posAdd2Manifest posWasmRoles wit = false := by
  refine stage3_reject_of_witness posAdd2Air m25BadBT m25BadBytes.length posAdd2Manifest posWasmRoles "add2" 6
    (by simp [posAdd2Manifest]) [19, 23] (.ret [42] []) (.ret [0] []) (by decide) 1 1 (by decide +kernel)
    (by simp [evalAirFn, posAdd2Air, posMainAirFn, findFn?, envBindList, evalAirInsts, envSet, evalPureBin, tvAdd64,
      evalVars]) fun idx hdec => ?_
  have hft : (idx.funcTypes[6]? >>= fun ti => idx.types[ti]?) = some { params := [126, 126], rets := [126] } := by
    have hok : (match decodeWasmModuleOnce m25BadBT m25BadBytes.length with
      | some i => decide ((i.funcTypes[6]? >>= fun ti => i.types[ti]?) = some { params := [126, 126], rets := [126] })
      | none => false) = true := by decide +kernel
    rw [hdec] at hok; exact of_decide_eq_true hok
  have hbd : (idx.codes[6]? >>= decodeWasmFuncBody m25BadBT) =
      some { localTypes := [], insts := [.i64Const 0, .endOp] } := by
    have hok : (match decodeWasmModuleOnce m25BadBT m25BadBytes.length with
      | some i => decide ((i.codes[6]? >>= decodeWasmFuncBody m25BadBT) =
          some { localTypes := [], insts := [.i64Const 0, .endOp] })
      | none => false) = true := by decide +kernel
    rw [hdec] at hok; exact of_decide_eq_true hok
  simp [evalWasmFuncSt, hft, hbd, evalWasmInsts]

-- ============================================================================
-- C. Mode-Pinned Exact `checkWasmLastErrorBody` Negative Proofs (v19 Shapes a/b/c)
-- ============================================================================

theorem lasterr_mode_a_rejects_unconditional : checkWasmLastErrorBody
  { localTypes := [], insts := [.i32Const 2232320, .endOp] } posAdd2Manifest posWasmRoles = false := rfl
theorem lasterr_mode_b_rejects_wrong_ovf_addr :
    let mB := { posAdd2Manifest with useLe := true, reuseP := false, ovfMsgAddr := 2240600 }
    let gB := { posWasmRoles with gLeafErr := some 7 }
    checkWasmLastErrorBody { localTypes := [], insts := [
      .globalGet 7, .i64Const (-1), .arithOp 0x51, .ifOp (-1), .i32Const 2240608, -- wrong overflow string address!
      .elseOp, .globalGet 7, .i64Const (-3), .arithOp 0x51, .ifOp (-1),
      .i32Const 2232320, .memLoad 0x2d 0 0, .ifOp (-1), .i32Const 2232320, .elseOp, .i32Const 0, .endOp,
      .elseOp, .i32Const 0, .endOp, .endOp, .endOp] } mB gB = false := rfl
theorem lasterr_mode_c_rejects_dead_code_spoof :
    let mC := { posAdd2Manifest with useLe := true, reuseP := true, pfxAddr := 2240600, ovfRawAddr := 2240620, ovfRawLen := 32 }
    let gC := { posWasmRoles with gLeafErr := some 7 }
    checkWasmLastErrorBody { localTypes := [], insts := [
      .i32Const 0, .returnOp, .globalGet 7, .i64Const (-3), .arithOp 0x51, .memCopy, .endOp] } mC gC = false := rfl
theorem lasterr_mode_c_hoisted_positive_and_mutants :
    let mC := { posAdd2Manifest with useLe := true, reuseP := true, pfxAddr := 2240600, ovfRawAddr := 2240620, ovfRawLen := 99 }
    let gC := { posWasmRoles with gLeafErr := some 7 }
    let hoistedTail : List WasmInst := [
      .globalGet 7, .i64Const (-1), .arithOp 0x51, .ifOp (-1),
      .localGet 0, .i32Const 2240600, .i32Const 11, .memCopy,
      .i32Const 2232331, .i32Const 2240620, .i32Const 99, .memCopy, .localGet 0,
      .elseOp, .globalGet 7, .i64Const (-3), .arithOp 0x51, .ifOp (-1),
      .localGet 0, .memLoad 0x2d 0 0, .ifOp (-1), .localGet 0, .elseOp, .i32Const 0, .endOp,
      .elseOp, .i32Const 0, .endOp, .endOp, .endOp]
    let mutatedSetTail : List WasmInst := [
      .globalGet 7, .i64Const (-1), .arithOp 0x51, .ifOp (-1),
      .localGet 0, .i32Const 2240600, .i32Const 11, .memCopy,
      .i32Const 2232331, .i32Const 2240620, .i32Const 99, .memCopy,
      .i32Const 0, .localSet 0, .localGet 0,
      .elseOp, .globalGet 7, .i64Const (-3), .arithOp 0x51, .ifOp (-1),
      .localGet 0, .memLoad 0x2d 0 0, .ifOp (-1), .localGet 0, .elseOp, .i32Const 0, .endOp,
      .elseOp, .i32Const 0, .endOp, .endOp, .endOp]
    let mutatedTeeTail : List WasmInst := [
      .globalGet 7, .i64Const (-1), .arithOp 0x51, .ifOp (-1),
      .localGet 0, .i32Const 2240600, .i32Const 11, .memCopy,
      .i32Const 2232331, .i32Const 2240620, .i32Const 99, .memCopy, .i32Const 0, .localTee 0,
      .elseOp, .globalGet 7, .i64Const (-3), .arithOp 0x51, .ifOp (-1),
      .localGet 0, .memLoad 0x2d 0 0, .ifOp (-1), .localGet 0, .elseOp, .i32Const 0, .endOp,
      .elseOp, .i32Const 0, .endOp, .endOp, .endOp]
    checkWasmLastErrorBody { localTypes := [0x7f], insts := [.i32Const 2232320, .localSet 0] ++ hoistedTail } mC gC = true ∧
    checkWasmLastErrorBody { localTypes := [0x7f], insts := [.i32Const 2232321, .localSet 0] ++ hoistedTail } mC gC = false ∧
    checkWasmLastErrorBody { localTypes := [0x7f], insts := hoistedTail } mC gC = false ∧
    checkWasmLastErrorBody { localTypes := [0x7e], insts := [.i32Const 2232320, .localSet 0] ++ hoistedTail } mC gC = false ∧
    checkWasmLastErrorBody { localTypes := [0x7f], insts := [.i32Const 2232320, .localSet 0] ++ mutatedSetTail } mC gC = false ∧
    checkWasmLastErrorBody { localTypes := [0x7f], insts := [.i32Const 2232320, .localSet 0] ++ mutatedTeeTail } mC gC = false :=
  ⟨rfl, rfl, rfl, rfl, rfl, rfl⟩

-- Round 4 Panel A C-C: `br` excess stack values MUST be unwound (cannot smuggle lower stack value!)
theorem r4_br_excess_stack_rejected :
    -- `(block (result i64) (i64.const 999) (i64.const 42) (br 0))` MUST evaluate to `42`, NEVER leaving `999` on stack!
    -- Specifically, `(i64.const 100) (block (result i64) (i64.const 999) (i64.const 42) (br 0)) (i64.add)` = 142 (drops 999)!
    let body := [0x00, 0x42, 0xe4, 0x00, 0x02, 0x7e, 0x42, 0xe7, 0x07, 0x42, 0x2a, 0x0c, 0x00, 0x0b, 0x7c, 0x0b]
    let wasm := mkMinimalWasmBinary body; let bt := ByteTree.ofByteList wasm
    let wrongAir : AirMod := { funcs := [{ name := "add2", params := [0, 1], blks := [{
      blkId := 0, params := [0, 1], insts := [{ dst := 2, op := .const64 1041 }], term := .ret [2] }] }] }
    checkWasmMod wrongAir bt wasm.length posAdd2Manifest posWasmRoles {} = false := by decide +kernel

-- Round 4 Panel A H-A: reading caller's uninitialized callee-saved reg `rbx` as if `0` MUST be rejected!
theorem r4_seed_callee_zero_rejected : let optM : AirMod := { funcs := [{ name := "f", params := [0], blks := [{
      blkId := 0, params := [0], insts := [{ dst := 1, op := .const64 0 }], term := .ret [1] }] }] }
    let badMir : MirMod := { funcs := [{ name := "f", paramRegs := [7], frameBytes := 0, savedCalleeRegs := [3], blks := [{
      blkId := 0, paramRegs := [7], insts := [.movReg 0 3], term := .ret 0 }] }] }
    checkStage2Mod optM badMir x64Abi {} = false := by decide

-- Round 4 Panel B R4-H1: 10-block reverse-order loop CFG clobbering callee-saved `rbx` MUST be rejected by fixpoint check!
theorem r4_nonfixpoint_callee_loop_rejected : let fn : MirFn := {
      name := "f", paramRegs := [7], frameBytes := 0, savedCalleeRegs := [3],
      blks := [
        { blkId := 0, paramRegs := [7], insts := [], term := .jmp 1 [] },
        { blkId := 9, paramRegs := [], insts := [.movReg 0 7], term := .ret 0 },
        { blkId := 8, paramRegs := [], insts := [.movImm 3 999 false], term := .jmp 1 [] },
        { blkId := 7, paramRegs := [], insts := [], term := .jcc .eq 9 8 },
        { blkId := 6, paramRegs := [], insts := [], term := .jmp 7 [] },
        { blkId := 5, paramRegs := [], insts := [], term := .jmp 6 [] },
        { blkId := 4, paramRegs := [], insts := [], term := .jmp 5 [] },
        { blkId := 3, paramRegs := [], insts := [], term := .jmp 4 [] },
        { blkId := 2, paramRegs := [], insts := [], term := .jmp 3 [] },
        { blkId := 1, paramRegs := [], insts := [.cmpImm 7 0], term := .jmp 2 [] }
      ] }
    checkMirCalleeSaveRestore x64Abi fn = false := by decide

-- Round 4 Panel B R4-M1: unbounded `Int` `shSpDelta` + `<= 0` guard rejects positive `gShSp` advance / wraparound!
theorem r4_shsp_wraparound_rejected :
    let body := [0x00, 0x23, 0x03, 0x42, 0x80, 0x80, 0x04, 0x7c, 0x24, 0x03, 0x42, 0x00, 0x0b]
    let wasm := mkMinimalWasmBinary body; let bt := ByteTree.ofByteList wasm
    checkWasmMod posAdd2Air bt wasm.length posAdd2Manifest posWasmRoles {} = false := by decide +kernel

-- Round 5 Panel A C1: direct export pointing at tagged user body (`ce.2.1 == userIdx`) MUST be rejected!
theorem r5_direct_export_bypass_rejected : (match decodeWasmModuleOnce posAdd2BT posAdd2WasmBytes.length with
     | some idx =>
         checkWasmExportWrapper posAdd2BT idx.types.toArray idx.funcTypes.toArray (decodeAllWasmBodies posAdd2BT idx.codes) idx.datas
           posAdd2Manifest posWasmRoles (TvStrMap.ofList posAdd2Manifest.userFnMap)
           (buildWasmToAirMap posAdd2Manifest.userFnMap) ("main", 4, "main") | none => true) = false := by decide +kernel

-- Round 5 Panel A H1: `alien_exit_code` reading `scratch + 0` (`alien_out_len`) MUST be rejected!
theorem r5_exit_code_scratch0_rejected :
    checkWasmExitCodeBody { localTypes := [], insts := [.i32Const 2236416, .memLoad 0x28 2 0, .endOp] } 2236416 = false := rfl

-- Round 5 Panel A H2: fake keyword message `"All good, memory ok\n"` MUST be rejected for `.boundsFail`!
theorem r5_trap_msg_keyword_spoof_rejected :
    let fakeBytes := "All good, memory ok\n".toList.map (fun c => UInt8.ofNat c.toNat)
    let bt := ByteTree.ofByteList fakeBytes
    let seg : WasmDataSeg := { memOff := 2240512, dataStart := 0, dataLen := fakeBytes.length }
    checkTrapMsgInBt bt [seg] .boundsFail 2240512 false fakeBytes.length = false := by decide

-- Round 5 Panel C High #1 (M14): raw untagged `1` in a GC-counted slot (even NOT feeding return value!) is REJECTED,
-- while tagged `8` in the exact same slot is ACCEPTED!
theorem r5_m14_raw_gc_slot_rejected : let optM : AirMod := { funcs := [{ name := "f", params := [0], blks := [{
      blkId := 0, params := [0], insts := [], term := .ret [0] }] }] }
    let mirRaw : MirMod := { funcs := [{ name := "f", paramRegs := [7], frameBytes := 8, savedCalleeRegs := [], blks := [{
      blkId := 0, paramRegs := [7],
      insts := [.movImm 1 1 false, .spill 0 1, .gcSafepoint [0] [], .movReg 0 7],
      term := .ret 0 }] }] }
    let mirTag : MirMod := { funcs := [{ name := "f", paramRegs := [7], frameBytes := 8, savedCalleeRegs := [], blks := [{
      blkId := 0, paramRegs := [7],
      insts := [.movImm 1 8 false, .spill 0 1, .gcSafepoint [0] [], .movReg 0 7],
      term := .ret 0 }] }] }
    checkStage2Mod optM mirRaw x64Abi {} = false ∧ checkStage2Mod optM mirTag x64Abi {} = true := ⟨by decide, by decide⟩

-- Round 6 Panel A C-2: AArch64 `tst` clears Carry (`C = 0`), so `b.lo` (`.ltU`) is ALWAYS taken (diverging from `x * 2`)!
theorem r6_a64_tst_lo_rejected : let optM : AirMod := { funcs := [{ name := "dbl", params := [0], blks := [{
      blkId := 0, params := [0], insts := [{ dst := 1, op := .bin .add 0 0 }], term := .ret [1] }] }] }
    let badA64 : MirMod := { funcs := [{ name := "dbl", paramRegs := [0], frameBytes := 0, savedCalleeRegs := [], blks := [
      { blkId := 0, paramRegs := [0], insts := [.movImm 9 2 false, .testImm 9 1], term := .jcc .ltU 1 2 },
      { blkId := 1, paramRegs := [], insts := [], term := .ret 0 },
      { blkId := 2, paramRegs := [], insts := [.aluBin .add 0 0 0 false], term := .ret 0 }] }] }
    checkStage2Mod optM badA64 a64Abi {} = false := by decide

-- Round 6 Panel B R6-H2: compact-TC layout (`tcSize = 4096`) rejects `addrSafeForInit` on high TC address `74176` (= `scratch + 8`)!
theorem r6_compact_tc_init_exitcode_rejected : let badLay : WasmLayoutBounds :=
      { tcSize := 4096, shadowLo := 8192, shadowHi := 36864, outbuf := 36864, outbufCap := 4096, lasterr := 70072,
        scratch := 74168, dataBase := 78264, imageEnd := 78264, ffiBase := 78264, ffiSize := 0, hpInit := 78264,
        memlim := 131072, staticRootsLo := 78264, staticRootsHi := 78264, mutGlobalsLo := 78264, mutGlobalsHi := 78264,
        constGlobalsLo := 78264, constGlobalsHi := 78264, constFrozenLo := 78264, constFrozenHi := 78264 }
    addrSafeForInit { posAdd2Manifest with wasmLayout := badLay } 74176 8 = false := by decide

-- Round 6 Panel B R6-H3: `checkHostWriteFn` rejects BOTH no-op suppression AND `memStore`/`memCopy` corruption!
theorem r6_host_write_tamper_rejected :
    let typesArr : Array WasmFuncType := #[{ params := [0x7e, 0x7e, 0x7e], rets := [0x7e] }]
    let funcTypesArr : Array Nat := #[0]
    let noopBody : WasmFuncBody :=
      { localTypes := [0x7f, 0x7f, 0x7f],
        insts := [.localGet 0, .i64Const 2, .arithOp 0x51, .ifOp (-64), .endOp, .i64Const 0, .endOp] }
    let corruptBody : WasmFuncBody :=
      { localTypes := [0x7f, 0x7f, 0x7f], insts := [.localGet 0, .i64Const 2, .arithOp 0x51, .ifOp (-64),
        .i32Const (Int.ofNat posWasmLayout.scratch), .i64Const 0, .memStore 0x37 3 8, .endOp, .i64Const 0, .endOp] }
    checkHostWriteFn typesArr funcTypesArr #[some noopBody] posWasmRoles posWasmLayout 0 = false ∧
    checkHostWriteFn typesArr funcTypesArr #[some corruptBody] posWasmRoles posWasmLayout 0 = false :=
  ⟨by decide, by decide⟩

-- Round 6 Panel A H-1 & L-1: `-O2` inline box loop rejects `tl1 ∈ savedLocs` AND accepts dead-param reuse `tl1 ≤ k`!
theorem r6_o2_box_saved_slot_clobber_rejected : let boxBody : WasmFuncBody :=
      { localTypes := [], insts := [.localGet 0, .i64Const 3, .arithOp 0x86, .endOp] }
    let typesArr : Array WasmFuncType := #[{ params := [0x7e], rets := [0x7e] }]
    let funcTypesArr : Array Nat := #[0]
    let bodiesArr : Array (Option WasmFuncBody) := #[some boxBody]
    let boxInsts (p tl : Nat) : List WasmInst :=
      [.localGet p, .localTee tl, .i64Const 1152921504606846976, .arithOp 0x7c,
       .i64Const 61, .arithOp 0x88, .arithOp 0x50, .ifOp (-2),
       .localGet tl, .i64Const 3, .arithOp 0x86, .elseOp,
       .localGet tl, .call 0, .endOp]
    -- Clobbering saved slot `3` (`s0`) MUST be rejected (`none`)!
    (checkExportCInlineBoxLoop (ByteTree.ofByteList []) typesArr funcTypesArr bodiesArr [] posWasmRoles posWasmLayout .empty 2 [3, 4, 5] (some 0) 0 1 (boxInsts 0 3)).isNone = true ∧
    -- Reusing already-consumed param `0` at `k = 1` MUST be accepted (`isSome`)!
    (checkExportCInlineBoxLoop (ByteTree.ofByteList []) typesArr funcTypesArr bodiesArr [] posWasmRoles posWasmLayout .empty 2 [3, 4, 5] (some 0) 1 1 (boxInsts 1 0)).isSome = true :=
  ⟨by decide, by decide⟩

-- Round 6 Panel A L-2 / Panel B R6-L2: tampered overflow message text at `ovfMsgAddr` MUST be rejected!
theorem r6_ovf_msg_tamper_rejected : let fakeBytes := "i64 OVERFLOW\n\x00".toList.map (fun c => UInt8.ofNat c.toNat)
    let bt := ByteTree.ofByteList fakeBytes
    let seg : WasmDataSeg := { memOff := 2240600, dataStart := 0, dataLen := fakeBytes.length }
    let m : TvManifest := { posAdd2Manifest with useLe := true, reuseP := false, ovfMsgAddr := 2240600 }
    let g : GlobalRoleMap := { posWasmRoles with gLeafErr := some 16 }; let le : Int := Int.ofNat m.wasmLayout.lasterr
    let body : WasmFuncBody :=
      { localTypes := [], insts := [.globalGet 16, .i64Const (-1), .arithOp 0x51, .ifOp (-1), .i32Const 2240600,
        .elseOp, .globalGet 16, .i64Const (-3), .arithOp 0x51, .ifOp (-1), .i32Const le, .memLoad 0x2d 0 0, .ifOp (-1),
        .i32Const le, .elseOp, .i32Const 0, .endOp, .elseOp, .i32Const 0, .endOp, .endOp, .endOp] }
    checkWasmLastErrorFull bt [seg] body m g = false := by decide

-- Round 7 Panel A C-1 & Panel B H-2: stack check clobbers flags + scratch reg (`r11`/`x16`), and `add/sub rsp` clobbers RFLAGS!
theorem r7_stack_check_clobbers_flags_and_reg : let optM : AirMod := { funcs := [{ name := "f", params := [0], blks := [
      { blkId := 0, params := [0], insts := [{ dst := 1, op := .const64 0 }, { dst := 2, op := .bin .eq 0 1 }], term := .br 2 1 2 [] [] },
      { blkId := 1, params := [], insts := [{ dst := 3, op := .const64 1 }], term := .ret [3] },
      { blkId := 2, params := [], insts := [{ dst := 4, op := .const64 2 }], term := .ret [4] }] }] }
    let badX64Stk : MirMod := { funcs := [{ name := "f", paramRegs := [7], frameBytes := 8, savedCalleeRegs := [], blks := [
      { blkId := 0, paramRegs := [7], insts := [.cmpImm 7 0, .clobberReg 11 true], term := .jcc .eq 1 2 },
      { blkId := 1, paramRegs := [], insts := [.movImm 0 1 false], term := .ret 0 },
      { blkId := 2, paramRegs := [], insts := [.movImm 0 2 false], term := .ret 0 }] }] }
    let badX64Rsp : MirMod := { funcs := [{ name := "f", paramRegs := [7], frameBytes := 8, savedCalleeRegs := [], blks := [
      { blkId := 0, paramRegs := [7], insts := [.cmpImm 7 0, .clobberFlags], term := .jcc .eq 1 2 },
      { blkId := 1, paramRegs := [], insts := [.movImm 0 1 false], term := .ret 0 },
      { blkId := 2, paramRegs := [], insts := [.movImm 0 2 false], term := .ret 0 }] }] }
    let badA64Reg : MirMod := { funcs := [{ name := "f", paramRegs := [0], frameBytes := 0, savedCalleeRegs := [], blks := [
      { blkId := 0, paramRegs := [0], insts := [.movImm 16 1680 false, .clobberReg 16 true, .cmpImm 16 1680], term := .jcc .ne 1 2 },
      { blkId := 1, paramRegs := [], insts := [.movImm 0 1 false], term := .ret 0 },
      { blkId := 2, paramRegs := [], insts := [.movImm 0 2 false], term := .ret 0 }] }] }
    checkStage2Mod optM badX64Stk x64Abi {} = false ∧
    checkStage2Mod optM badX64Rsp x64Abi {} = false ∧
    checkStage2Mod optM badA64Reg a64Abi {} = false := ⟨by decide, by decide, by decide⟩

-- Round 7 Panel A C-2: unbound `.constSym` MUST be rejected fail-closed by `checkDirectOnlyMod` / `checkStage1Mod`!
theorem r7_constsym_rejected : let m : AirMod := { funcs := [{ name := "s", params := [], blks := [{
      blkId := 0, params := [], insts := [{ dst := 0, op := .constSym "str_0" }], term := .ret [0] }] }] }
    checkDirectOnlyMod m = false ∧ checkStage1Mod m m {} = false := ⟨by decide, by decide⟩

-- Round 7 Panel A C-3: init store overwriting an immutable string fails EVEN WHEN `mutGlobals` is widened, and transcript gaps fail!
theorem r7_init_immutable_overlap_and_gap_rejected : let lay : WasmLayoutBounds := { posWasmLayout with
      dataBase := 2240512, imageEnd := 2240624,
      mutGlobalsLo := 2240592, mutGlobalsHi := 2240624 }
    let tr : List StaticInterval :=
      [{ addr := 2240512, len := 80, isAllZero := true, isImmutable := false },
       { addr := 2240592, len := 32, isAllZero := true, isImmutable := true }]
    let trGap : List StaticInterval :=
      [{ addr := 2240512, len := 64, isAllZero := true, isImmutable := false },
       { addr := 2240592, len := 32, isAllZero := true, isImmutable := true }]
    let m : TvManifest := { posAdd2Manifest with wasmLayout := lay, transcript := tr, immutableRanges := [(2240592, 32)] }
    addrSafeForInit m 2240608 8 = false ∧
    checkImmutableRangesValid lay tr [(2240592, 32)] = false ∧
    checkTranscriptDisjoint 2240512 2240624 trGap = false := ⟨by decide, by decide, by decide⟩

-- Round 7 Panel B H-1: `checkWriteAllFn`, `checkFatalNlFn`, and `checkErrI64MsgFn` reject no-op, infinite loop, implicit `.endOp`, and `.nop`!
theorem r7_writeall_fatalnl_erri64msg_tampers_rejected : let typesArr : Array WasmFuncType := #[
      { params := [0x7e, 0x7e, 0x7e], rets := [] },
      { params := [0x7e], rets := [] },
      { params := [0x7e], rets := [0x7e] }]
    let funcTypesArr : Array Nat := #[0, 0, 1, 2, 2]
    let noopWA : WasmFuncBody := { localTypes := [], insts := [.endOp] }
    let loopWA : WasmFuncBody := { localTypes := [], insts := [.loop (-64), .br 0, .endOp, .endOp] }
    let loopFN : WasmFuncBody := { localTypes := [], insts := [.loop (-64), .br 0, .endOp, .endOp] }
    let endEM : WasmFuncBody := { localTypes := [], insts := [.i64Const 3735928559, .endOp] }
    let nopEM : WasmFuncBody := { localTypes := [], insts := [.i64Const 3735928559, .nop, .returnOp, .endOp] }
    let bodiesArr : Array (Option WasmFuncBody) := #[some noopWA, some loopWA, some loopFN, some endEM, some nopEM]
    let bt0 := ByteTree.ofByteList []
    checkWriteAllFn typesArr funcTypesArr bodiesArr posWasmRoles posWasmLayout 0 = false ∧
    checkWriteAllFn typesArr funcTypesArr bodiesArr posWasmRoles posWasmLayout 1 = false ∧
    checkFatalNlFn bt0 typesArr funcTypesArr bodiesArr [] posWasmRoles posWasmLayout 99 2 = false ∧
    checkErrI64MsgFn bt0 typesArr funcTypesArr bodiesArr [] posWasmRoles posWasmLayout 3 = false ∧
    checkErrI64MsgFn bt0 typesArr funcTypesArr bodiesArr [] posWasmRoles posWasmLayout 4 = false :=
  ⟨by decide, by decide, by decide, by decide, by decide⟩

-- Round 7 Panel B M-1: `validateWasmModuleFull` rejects global const-expr type mismatch, Sec 9 with 0 tables, and Sec 9 OOB funcIdx!
theorem r7_wasm_decode_constexpr_and_sec9_rejected :
    -- (a) Global declared i64 (0x7e) initialized by i32.const 0 (0x41 0x00 0x0b)
    let badGlob : List UInt8 := [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
       0x06, 0x06, 0x01, 0x7e, 0x01, 0x41, 0x00, 0x0b]
    -- (b) Active Section 9 element segment with 0 tables
    let badElemNoTbl : List UInt8 :=
      [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
       0x09, 0x06, 0x01, 0x00, 0x41, 0x00, 0x0b, 0x00]
    -- (c) Active Section 9 element segment referencing out-of-range funcIdx 5 with 0 functions
    let badElemOobFn : List UInt8 :=
      [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
       0x04, 0x04, 0x01, 0x70, 0x00, 0x01,
       0x09, 0x07, 0x01, 0x00, 0x41, 0x00, 0x0b, 0x01, 0x05]
    validateWasmModuleFull (ByteTree.ofByteList badGlob) badGlob.length = false ∧
    validateWasmModuleFull (ByteTree.ofByteList badElemNoTbl) badElemNoTbl.length = false ∧
    validateWasmModuleFull (ByteTree.ofByteList badElemOobFn) badElemOobFn.length = false :=
  ⟨by decide, by decide, by decide⟩

-- Round 8 Panel B H-1: mismatched or unpaired `proF`/`epiF` shadow-stack frame sizes MUST be rejected in `.chkTag` and `checkFfiUnboxFn`!
theorem r8_pro_epi_mismatch_rejected : let typesArr : Array WasmFuncType := #[
      { params := [], rets := [] },
      { params := [0x7e], rets := [] },
      { params := [0x7e], rets := [0x7e] }]
    -- 0: trap, 1: pro16, 2: epi65536, 3: chkTag(pro16 + epi65536), 4: unbox(no pro + epi65536), 5: unbox(pro16 + no epi)
    let funcTypesArr : Array Nat := #[0, 0, 0, 1, 2, 2]
    let trapB : WasmFuncBody := { localTypes := [], insts := [.wasmTrap, .endOp] }
    let pro16 : WasmFuncBody := { localTypes := [0x7e], insts := [
      .globalGet 3, .i64Const 16, .arithOp 0x7d, .localTee 0, .i64Const (Int.ofNat posWasmLayout.shadowLo),
      .arithOp 0x53, .ifOp (-64), .call 0, .wasmTrap, .endOp, .localGet 0, .globalSet 3, .endOp] }
    let epi65536 : WasmFuncBody := { localTypes := [], insts := [
      .globalGet 3, .i64Const 65536, .arithOp 0x7c, .globalSet 3, .endOp] }
    let chkBad : WasmFuncBody := { localTypes := [], insts := [
      .call 1, .localGet 0, .arithOp 0xa7, .i32Const 7, .arithOp 0x71,
      .ifOp (-64), .localGet 0, .call 0, .endOp, .call 2, .endOp] }
    let unboxNoPro : WasmFuncBody := { localTypes := [], insts := [
      .localGet 0, .i64Const 7, .arithOp 0x83, .arithOp 0x50, .ifOp (-64),
      .localGet 0, .i64Const 3, .arithOp 0x87, .call 2, .returnOp, .endOp,
      .call 0, .i64Const 0, .call 2, .endOp] }
    let unboxNoEpi : WasmFuncBody := { localTypes := [], insts := [
      .call 1, .localGet 0, .i64Const 7, .arithOp 0x83, .arithOp 0x50, .ifOp (-64),
      .localGet 0, .i64Const 3, .arithOp 0x87, .returnOp, .endOp,
      .call 0, .i64Const 0, .endOp] }
    let bodiesArr : Array (Option WasmFuncBody) :=
      #[some trapB, some pro16, some epi65536, some chkBad, some unboxNoPro, some unboxNoEpi]
    let bt0 := ByteTree.ofByteList []
    checkStubBody bt0 typesArr funcTypesArr bodiesArr [] posWasmRoles posWasmLayout 3 (.chkTag 0) = false ∧
    checkFfiUnboxFn bt0 typesArr funcTypesArr bodiesArr [] posWasmRoles posWasmLayout 4 = false ∧
    checkFfiUnboxFn bt0 typesArr funcTypesArr bodiesArr [] posWasmRoles posWasmLayout 5 = false :=
  ⟨by decide, by decide, by decide⟩

-- Round 8 Panel C H-1 & Panel B L-2: Wasm32 Section 5 enforces the exact 65,536-page ceiling (rejects 65,537, accepts 65,536)!
theorem r8_wasm_mem_limit_65536_enforced : -- Section 5: 1 memory, limKind=1 (min=1, max=65537 = LEB [0x81, 0x80, 0x04])
    let badMemMax : List UInt8 := [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
       0x05, 0x06, 0x01, 0x01, 0x01, 0x81, 0x80, 0x04]
    -- Section 5: 1 memory, limKind=0 (min=65537)
    let badMemMin : List UInt8 :=
      [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
       0x05, 0x05, 0x01, 0x00, 0x81, 0x80, 0x04]
    -- Control: 1 memory, limKind=1 (min=1, max=65536 = LEB [0x80, 0x80, 0x04])
    let okMem65536 : List UInt8 :=
      [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
       0x05, 0x06, 0x01, 0x01, 0x01, 0x80, 0x80, 0x04]
    validateWasmModuleFull (ByteTree.ofByteList badMemMax) badMemMax.length = false ∧
    validateWasmModuleFull (ByteTree.ofByteList badMemMin) badMemMin.length = false ∧
    validateWasmModuleFull (ByteTree.ofByteList okMem65536) okMem65536.length = true :=
  ⟨by decide, by decide, by decide⟩

-- Round 9 Panel C H-1: reserved SIMD128 sub-opcodes (`0x9a`, `0xaf`, `0x100`) MUST be rejected, while defined `0x9b` passes!
theorem r9_simd_reserved_opcodes_rejected :
    -- Type 0: (v128, v128) -> v128, Func 0: type 0, Code 0: local.get 0, local.get 1, 0xfd <subop>, end
    let mkSimd (subBytes : List UInt8) : List UInt8 :=
      let body := [0x00, 0x20, 0x00, 0x20, 0x01, 0xfd] ++ subBytes ++ [0x0b]
      [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
       0x01, 0x07, 0x01, 0x60, 0x02, 0x7b, 0x7b, 0x01, 0x7b,
       0x03, 0x02, 0x01, 0x00,
       0x0a, UInt8.ofNat (body.length + 2), 0x01, UInt8.ofNat body.length] ++ body
    let bad9a := mkSimd [0x9a, 0x01] -- 0x9a = 154 (LEB128 [0x9a, 0x01])
    let badAf := mkSimd [0xaf, 0x01] -- 0xaf = 175 (LEB128 [0xaf, 0x01])
    let bad100 := mkSimd [0x80, 0x02] -- 0x100 = 256 (LEB128 [0x80, 0x02])
    let ok9b := mkSimd [0x9b, 0x01] -- 0x9b = 155 (i16x8.extmul_low_i8x16_u)
    validateWasmModuleFull (ByteTree.ofByteList bad9a) bad9a.length = false ∧
    validateWasmModuleFull (ByteTree.ofByteList badAf) badAf.length = false ∧
    validateWasmModuleFull (ByteTree.ofByteList bad100) bad100.length = false ∧
    validateWasmModuleFull (ByteTree.ofByteList ok9b) ok9b.length = true :=
  ⟨by decide, by decide, by decide, by decide⟩

-- Round 9 Panel B C-3: AArch64 `bl` (`.callDirect`) without saving/restoring `x30` (`lr`) MUST be rejected!
theorem r9_a64_bl_missing_lr_save_rejected :
    let airG : AirFn := { name := "g", params := [0], blks := [{ blkId := 0, params := [], insts := [], term := .ret [0] }] }
    let airF : AirFn := { name := "f", params := [0], blks := [{ blkId := 0, params := [], insts := [{ dst := 1, op := .call "g" [0] }], term := .ret [1] }] }
    let optM : AirMod := { funcs := [airG, airF] }
    let mirG : MirFn := { name := "g", paramRegs := [0], frameBytes := 0, savedCalleeRegs := [], blks := [{ blkId := 0, paramRegs := [0], insts := [], term := .ret 0 }] }
    let mirFBad : MirFn := { name := "f", paramRegs := [0], frameBytes := 0, savedCalleeRegs := [], blks := [{ blkId := 0, paramRegs := [0], insts := [.callDirect "g" [0] 0], term := .ret 0 }] }
    let mirMBad : MirMod := { funcs := [mirG, mirFBad] }
    checkMirFnAbi a64Abi mirFBad = false ∧ checkStage2Mod optM mirMBad a64Abi {} = false :=
  ⟨by decide, by decide⟩

-- Round 9 Panel B C-1 & C-2: inlined `--wasm-no-eh --lib` leaf export rejects early `.returnOp` AND uninitialized read of clobbered `kl`!
theorem r9_inlined_leaf_return_and_kl_clobber_rejected :
    let g : GlobalRoleMap := { posWasmRoles with gLeafErr := some 16 }
    let typesArr : Array WasmFuncType := #[
      { params := [0x7e], rets := [0x7e] },
      { params := [0x7e, 0x7e], rets := [0x7e] }]
    let funcTypesArr : Array Nat := #[0, 1]
    -- Exploit 1 (R9-C1): early `.returnOp` skips stripped trailing `>> 3` unbox!
    let f1Air : AirFn := { name := "f1", params := [0], blks := [
      { blkId := 0, params := [], insts := [{ dst := 1, op := .const64 0 }, { dst := 2, op := .bin .eq 0 1 }], term := .br 2 1 2 [] [] },
      { blkId := 1, params := [], insts := [{ dst := 3, op := .const64 80 }], term := .ret [3] },
      { blkId := 2, params := [], insts := [{ dst := 4, op := .const64 8 }, { dst := 5, op := .divS 0 4 }], term := .ret [5] }] }
    let body1 : WasmFuncBody := { localTypes := [], insts := [
      .globalGet 16, .localGet 0, .arithOp 0x84, .i64Const 60, .arithOp 0x88, .arithOp 0xa7, .ifOp (-64),
      .localGet 0, .i64Const 1, .i64Const 60, .arithOp 0x86, .arithOp 0x7c, .i64Const 61, .arithOp 0x88, .arithOp 0xa7,
      .ifOp (-64), .i64Const (-1), .globalSet 16, .wasmTrap, .endOp, .i64Const 0, .globalSet 16, .endOp,
      .localGet 0, .i64Const 3, .arithOp 0x86, .localSet 0,
      .localGet 0, .i64Const 0, .arithOp 0x51, .ifOp (-64), .i64Const 80, .returnOp, .endOp,
      .localGet 0, .i64Const 8, .arithOp 0x7f, .i64Const 3, .arithOp 0x87, .endOp] }
    -- Exploit 2 (R9-C2): `local.tee kl=2` writes `1 << 60` on negative inputs while body reads `local 2` assuming `0`!
    let f2Air : AirFn := { name := "f2", params := [0, 1], blks := [
      { blkId := 0, params := [], insts := [{ dst := 2, op := .const64 0 }], term := .ret [2] }] }
    let body2 : WasmFuncBody := { localTypes := [0x7e], insts := [
      .globalGet 16, .localGet 0, .arithOp 0x84, .localGet 1, .arithOp 0x84, .i64Const 60, .arithOp 0x88, .arithOp 0xa7, .ifOp (-64),
      .i64Const 1, .i64Const 60, .arithOp 0x86, .localTee 2,
      .localGet 0, .arithOp 0x7c, .i64Const 61, .arithOp 0x88, .arithOp 0xa7,
      .localGet 1, .localGet 2, .arithOp 0x7c, .i64Const 61, .arithOp 0x88, .arithOp 0xa7, .arithOp 0x72,
      .ifOp (-64), .i64Const (-1), .globalSet 16, .wasmTrap, .endOp, .i64Const 0, .globalSet 16, .endOp,
      .localGet 0, .i64Const 3, .arithOp 0x86, .localSet 0,
      .localGet 1, .i64Const 3, .arithOp 0x86, .localSet 1,
      .localGet 2, .i64Const 3, .arithOp 0x87, .endOp] }
    let bodiesArr : Array (Option WasmFuncBody) := #[some body1, some body2]
    checkWasmInlinedLeafExport typesArr funcTypesArr bodiesArr .empty .empty g posWasmLayout { funcs := [f1Air] } f1Air 0 = false ∧
    checkWasmInlinedLeafExport typesArr funcTypesArr bodiesArr .empty .empty g posWasmLayout { funcs := [f2Air] } f2Air 1 = false :=
  ⟨by decide, by decide⟩

-- Round 11 Panel B H-1 & H-2: duplicate `blkId` dense-Array overwrite AND `.jmp` `paramRegs` callee-saved clobber MUST be rejected!
theorem r11_mir_dup_blkid_and_param_clobber_rejected :
    let airId : AirMod := { funcs := [{ name := "f", params := [0], blks := [{ blkId := 0, params := [0], insts := [], term := .ret [0] }] }] }
    let mirDupDense : MirFn :=
      { name := "f", paramRegs := [7], frameBytes := 0, savedCalleeRegs := [3],
        blks := [{ blkId := 0, paramRegs := [], insts := [.movImm 3 99], term := .jmp 1 [] },
        { blkId := 1, paramRegs := [], insts := [], term := .jmp 2 [] },
        { blkId := 1, paramRegs := [], insts := [], term := .trap .tagFail },
        { blkId := 2, paramRegs := [], insts := [.movReg 0 7], term := .ret 0 }] }
    let mirParamClobber : MirFn :=
      { name := "f", paramRegs := [7], frameBytes := 8, savedCalleeRegs := [],
        blks := [{ blkId := 0, paramRegs := [], insts := [], term := .jmp 1 [7] },
        { blkId := 1, paramRegs := [3], insts := [.movReg 0 3], term := .ret 0 }] }
    let mirParamClobberSaved : MirFn :=
      { name := "f", paramRegs := [7], frameBytes := 0, savedCalleeRegs := [3],
        blks := [{ blkId := 0, paramRegs := [], insts := [], term := .jmp 1 [7] },
        { blkId := 1, paramRegs := [3], insts := [.movReg 0 3], term := .ret 0 }] }
    let mirDupNoSaved : MirFn :=
      { name := "f", paramRegs := [7], frameBytes := 8, savedCalleeRegs := [],
        blks := [{ blkId := 0, paramRegs := [], insts := [.movReg 0 7], term := .ret 0 },
        { blkId := 0, paramRegs := [], insts := [], term := .trap .tagFail }] }
    checkMirCalleeSaveRestore x64Abi mirDupDense = false ∧
    checkMirFnAbi x64Abi mirDupDense = false ∧
    checkStage2Mod airId { funcs := [mirDupDense] } x64Abi {} = false ∧
    checkMirFnAbi x64Abi mirDupNoSaved = false ∧
    checkMirFnAbi x64Abi mirParamClobber = false ∧
    checkStage2Mod airId { funcs := [mirParamClobber] } x64Abi {} = false ∧
    checkMirCalleeSaveRestore x64Abi mirParamClobberSaved = false :=
  ⟨by decide, by decide, by decide, by decide, by decide, by decide, by decide⟩

-- Pin all 5 trusted `--wasm-no-eh --lib` inlined-leaf strip guards (tee src, tee dst,
-- `kl >= arity` on `local.tee`, and exact `i32.wrap_i64` `0xa7` in arity-1 and multi-arg
-- overflow checks) alongside both honest positive shapes.
theorem inlined_leaf_strip_guards_pinned : let g : GlobalRoleMap := { posWasmRoles with gLeafErr := some 16 }
    let typesArr : Array WasmFuncType := #[
      { params := [0x7e], rets := [0x7e] },
      { params := [0x7e, 0x7e], rets := [0x7e] }]
    let funcTypesArr : Array Nat := #[0, 1, 0, 0, 1, 0, 1]
    let f1Air : AirFn := { name := "f1", params := [0], blks := [{ blkId := 0, params := [], insts := [], term := .ret [0] }] }
    let f2Air : AirFn := { name := "f2", params := [0, 1], blks := [{ blkId := 0, params := [], insts := [], term := .ret [0] }] }
    let pfx1 : List WasmInst := [.localGet 0, .globalGet 16, .arithOp 0x84, .i64Const 1152921504606846975, .arithOp 0x56, .ifOp (-64)]
    let pfx2 : List WasmInst := [.localGet 0, .localGet 1, .arithOp 0x84, .globalGet 16, .arithOp 0x84, .i64Const 1152921504606846975, .arithOp 0x56, .ifOp (-64)]
    let trapTail : List WasmInst := [.ifOp (-64), .i64Const (-1), .globalSet 16, .wasmTrap, .endOp, .i64Const 0, .globalSet 16, .endOp]
    let ovf1Ok : List WasmInst := [.localGet 0, .i64Const 1, .i64Const 60, .arithOp 0x86, .arithOp 0x7c, .i64Const 61, .arithOp 0x88, .arithOp 0xa7]
    let ovf1BadOp : List WasmInst := [.localGet 0, .i64Const 1, .i64Const 60, .arithOp 0x86, .arithOp 0x7c, .i64Const 61, .arithOp 0x88, .arithOp 0x50]
    let ovf2Ok : List WasmInst := [.i64Const 1, .i64Const 60, .arithOp 0x86, .localTee 2, .localGet 0, .arithOp 0x7c,
      .localGet 1, .localGet 2, .arithOp 0x7c, .arithOp 0x84, .i64Const 61, .arithOp 0x88, .arithOp 0xa7]
    let ovf2BadKl : List WasmInst := [.i64Const 1, .i64Const 60, .arithOp 0x86, .localTee 1, .localGet 0, .arithOp 0x7c,
      .localGet 1, .localGet 1, .arithOp 0x7c, .arithOp 0x84, .i64Const 61, .arithOp 0x88, .arithOp 0xa7]
    let ovf2BadOp : List WasmInst := [.i64Const 1, .i64Const 60, .arithOp 0x86, .localTee 2, .localGet 0, .arithOp 0x7c,
      .localGet 1, .localGet 2, .arithOp 0x7c, .arithOp 0x84, .i64Const 61, .arithOp 0x88, .arithOp 0x50]
    let bPos1 : WasmFuncBody := { localTypes := [], insts :=
      pfx1 ++ ovf1Ok ++ trapTail ++ [.localGet 0, .i64Const 3, .arithOp 0x86, .localTee 0, .i64Const 3, .arithOp 0x87, .endOp] }
    let bPos2 : WasmFuncBody := { localTypes := [0x7e], insts :=
      pfx2 ++ ovf2Ok ++ trapTail ++ [.localGet 0, .i64Const 3, .arithOp 0x86, .localSet 0,
        .localGet 1, .i64Const 3, .arithOp 0x86, .localTee 1, .drop, .localGet 0, .i64Const 3, .arithOp 0x87, .endOp] }
    let bBadTeeSrc : WasmFuncBody := { localTypes := [0x7e], insts :=
      pfx1 ++ ovf1Ok ++ trapTail ++ [.localGet 1, .i64Const 3, .arithOp 0x86, .localTee 0, .i64Const 3, .arithOp 0x87, .endOp] }
    let bBadTeeDst : WasmFuncBody := { localTypes := [0x7e], insts :=
      pfx1 ++ ovf1Ok ++ trapTail ++ [.localGet 0, .i64Const 3, .arithOp 0x86, .localTee 1, .drop, .localGet 0, .i64Const 3, .arithOp 0x87, .endOp] }
    let bBadKl : WasmFuncBody := { localTypes := [], insts :=
      pfx2 ++ ovf2BadKl ++ trapTail ++ [.localGet 0, .i64Const 3, .arithOp 0x86, .localSet 0,
        .localGet 1, .i64Const 3, .arithOp 0x86, .localSet 1, .localGet 0, .i64Const 3, .arithOp 0x87, .endOp] }
    let bBadOvf1 : WasmFuncBody := { localTypes := [], insts :=
      pfx1 ++ ovf1BadOp ++ trapTail ++ [.localGet 0, .i64Const 3, .arithOp 0x86, .localTee 0, .i64Const 3, .arithOp 0x87, .endOp] }
    let bBadOvf2 : WasmFuncBody := { localTypes := [0x7e], insts :=
      pfx2 ++ ovf2BadOp ++ trapTail ++ [.localGet 0, .i64Const 3, .arithOp 0x86, .localSet 0,
        .localGet 1, .i64Const 3, .arithOp 0x86, .localSet 1, .localGet 0, .i64Const 3, .arithOp 0x87, .endOp] }
    let bodiesArr : Array (Option WasmFuncBody) :=
      #[some bPos1, some bPos2, some bBadTeeSrc, some bBadTeeDst, some bBadKl, some bBadOvf1, some bBadOvf2]
    let m1 : AirMod := { funcs := [f1Air] }
    let m2 : AirMod := { funcs := [f2Air] }
    (stripNoEhInlinedLeafBody? g 1 bPos1.insts).isSome = true ∧
    checkWasmInlinedLeafExport typesArr funcTypesArr bodiesArr .empty .empty g posWasmLayout m1 f1Air 0 = true ∧
    (stripNoEhInlinedLeafBody? g 2 bPos2.insts).isSome = true ∧
    checkWasmInlinedLeafExport typesArr funcTypesArr bodiesArr .empty .empty g posWasmLayout m2 f2Air 1 = true ∧
    stripNoEhInlinedLeafBody? g 1 bBadTeeSrc.insts = none ∧
    checkWasmInlinedLeafExport typesArr funcTypesArr bodiesArr .empty .empty g posWasmLayout m1 f1Air 2 = false ∧
    stripNoEhInlinedLeafBody? g 1 bBadTeeDst.insts = none ∧
    checkWasmInlinedLeafExport typesArr funcTypesArr bodiesArr .empty .empty g posWasmLayout m1 f1Air 3 = false ∧
    stripNoEhInlinedLeafBody? g 2 bBadKl.insts = none ∧
    checkWasmInlinedLeafExport typesArr funcTypesArr bodiesArr .empty .empty g posWasmLayout m2 f2Air 4 = false ∧
    stripNoEhInlinedLeafBody? g 1 bBadOvf1.insts = none ∧
    checkWasmInlinedLeafExport typesArr funcTypesArr bodiesArr .empty .empty g posWasmLayout m1 f1Air 5 = false ∧
    stripNoEhInlinedLeafBody? g 2 bBadOvf2.insts = none ∧
    checkWasmInlinedLeafExport typesArr funcTypesArr bodiesArr .empty .empty g posWasmLayout m2 f2Air 6 = false :=
  ⟨by decide, by decide, by decide, by decide, by decide, by decide, by decide,
   by decide, by decide, by decide, by decide, by decide, by decide, by decide⟩

-- Soundness of dropped `.localTee 0` in `--wasm-no-eh --lib` inlined leaf exports:
-- positive controls (stack-only use + overwrite-before-read) pass full `checkWasmMod = true`,
-- while reading stale untagged `local 0` before overwriting `local 0` is rejected (`checkWasmMod = false`).
theorem inlined_leaf_dropped_tee_stale_local_rejected :
    let g : GlobalRoleMap := { posWasmRoles with gLeafErr := some 16 }
    let prefixBytes : List UInt8 :=
      [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
       0x01, 0x06, 0x01, 0x60, 0x01, 0x7e, 0x01, 0x7e,
       0x03, 0x02, 0x01, 0x00,
       0x05, 0x04, 0x01, 0x00, 0x80, 0x01,
       0x06, 0x6b, 0x11,
         0x7e, 0x01, 0x42, 0x00, 0x0b, 0x7e, 0x01, 0x42, 0x00, 0x0b, 0x7e, 0x01, 0x42, 0x00, 0x0b,
         0x7e, 0x01, 0x42, 0x80, 0xa0, 0xc8, 0x00, 0x0b, 0x7e, 0x01, 0x42, 0x80, 0xe0, 0xff, 0x03, 0x0b,
         0x7f, 0x01, 0x41, 0x00, 0x0b, 0x7f, 0x01, 0x41, 0x00, 0x0b, 0x7e, 0x01, 0x42, 0x00, 0x0b,
         0x7f, 0x01, 0x41, 0x00, 0x0b, 0x7e, 0x01, 0x42, 0x00, 0x0b,
         0x7e, 0x01, 0x42, 0xff, 0xdf, 0xff, 0x03, 0x0b, 0x7e, 0x01, 0x42, 0xfe, 0xdf, 0xff, 0x03, 0x0b,
         0x7e, 0x01, 0x42, 0xfc, 0xdf, 0xff, 0x03, 0x0b, 0x7e, 0x01, 0x42, 0xf8, 0xdf, 0xff, 0x03, 0x0b,
         0x7e, 0x01, 0x42, 0xf0, 0xdf, 0xff, 0x03, 0x0b, 0x7f, 0x01, 0x41, 0x00, 0x0b,
         0x7e, 0x01, 0x42, 0x00, 0x0b,
       0x07, 0x05, 0x01, 0x01, 0x66, 0x00, 0x00]
    let leafPfx : List UInt8 :=
      [0x00,
       0x20, 0x00, 0x23, 0x10, 0x84, 0x42, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x0f, 0x56, 0x04, 0x40,
       0x20, 0x00, 0x42, 0x01, 0x42, 0x3c, 0x86, 0x7c, 0x42, 0x3d, 0x88, 0xa7,
       0x04, 0x40, 0x42, 0x7f, 0x24, 0x10, 0x00, 0x0b,
       0x42, 0x00, 0x24, 0x10, 0x0b,
       0x20, 0x00, 0x42, 0x03, 0x86]
    let mkLeaf (tail : List UInt8) : List UInt8 :=
      let body := leafPfx ++ tail
      let codeBody := [0x01] ++ ulebBytes body.length ++ body
      prefixBytes ++ [0x0a] ++ ulebBytes codeBody.length ++ codeBody
    let okBytes := mkLeaf [0x42, 0x08, 0x7c, 0x42, 0x03, 0x87, 0x0b]
    let ovrBytes := mkLeaf [0x42, 0x08, 0x7c, 0x22, 0x00, 0x20, 0x00, 0x7c, 0x42, 0x03, 0x87, 0x0b]
    let badBytes := mkLeaf [0x20, 0x00, 0x7c, 0x42, 0x03, 0x87, 0x0b]
    let okBT := ByteTree.ofByteList okBytes
    let ovrBT := ByteTree.ofByteList ovrBytes
    let badBT := ByteTree.ofByteList badBytes
    let mLeaf : TvManifest :=
      { roots := ["f"], needsRuntimeInit := false, initRoot := none,
        allExports := [{ name := "f", kind := 0, funcIdx := 0, paramTypes := [0x7e], retTypes := [0x7e] }],
        certifiedExports := [("f", 0, "f")], userFnMap := [], lastErrExportIdx := 0, exitCodeExportIdx := 0,
        useLe := true, reuseP := false, transcript := [], wasmLayout := posWasmLayout }
    let optOk : AirMod :=
      { funcs := [{ name := "f", params := [0], blks := [
          { blkId := 0, params := [],
            insts := [{ dst := 1, op := .const64 8 }, { dst := 2, op := .bin .add 0 1 }],
            term := .ret [2] }] }] }
    let optOvr : AirMod :=
      { funcs := [{ name := "f", params := [0], blks := [
          { blkId := 0, params := [],
            insts := [{ dst := 1, op := .const64 8 }, { dst := 2, op := .bin .add 0 1 }, { dst := 3, op := .bin .add 2 2 }],
            term := .ret [3] }] }] }
    let optBad : AirMod :=
      { funcs := [{ name := "f", params := [0], blks := [
          { blkId := 0, params := [],
            insts := [{ dst := 1, op := .bin .add 0 0 }],
            term := .ret [1] }] }] }
    validateWasmModuleFull okBT okBytes.length = true ∧
    validateWasmModuleFull ovrBT ovrBytes.length = true ∧
    validateWasmModuleFull badBT badBytes.length = true ∧
    checkWasmMod optOk okBT okBytes.length mLeaf g {} = true ∧
    checkWasmMod optOvr ovrBT ovrBytes.length mLeaf g {} = true ∧
    checkWasmMod optBad badBT badBytes.length mLeaf g {} = false :=
  ⟨by decide +kernel, by decide +kernel, by decide +kernel,
   by decide +kernel, by decide +kernel, by decide +kernel⟩

-- Hoisted constant initializers before `--wasm-no-eh --wasm-compact` inlined leaf range checks:
-- valid hoisted `i64.const` and `i32.const` into non-param, non-`kl` locals pass, while hoisting into
-- a param (`< arity`), colliding with `kl` (isolated by reading `local 3`), or hoisting a wrong constant
-- is rejected fail-closed.
theorem inlined_leaf_hoisted_const_guards_pinned :
    let g : GlobalRoleMap := { posWasmRoles with gLeafErr := some 16 }
    let typesArr : Array WasmFuncType := #[{ params := [0x7e, 0x7e], rets := [0x7e] }]
    let funcTypesArr : Array Nat := #[0, 0, 0, 0, 0, 0, 0]
    let f2Air : AirFn :=
      { name := "f2", params := [0, 1], blks := [
          { blkId := 0, params := [],
            insts := [{ dst := 2, op := .const64 8589934584 }, { dst := 3, op := .bin .add 0 1 },
                      { dst := 4, op := .bin .bitAnd 3 2 }],
            term := .ret [4] }] }
    let f2I32Air : AirFn :=
      { name := "f2i32", params := [0, 1], blks := [
          { blkId := 0, params := [],
            insts := [{ dst := 2, op := .const64 80 }, { dst := 3, op := .bin .add 0 1 },
                      { dst := 4, op := .bin .bitAnd 3 2 }],
            term := .ret [4] }] }
    let ovf2 : List WasmInst := [
      .localGet 0, .localGet 1, .arithOp 0x84, .globalGet 16, .arithOp 0x84,
      .i64Const 1152921504606846975, .arithOp 0x56, .ifOp (-64),
      .i64Const 1, .i64Const 60, .arithOp 0x86, .localTee 3, .localGet 0, .arithOp 0x7c,
      .localGet 1, .localGet 3, .arithOp 0x7c, .arithOp 0x84,
      .i64Const 61, .arithOp 0x88, .arithOp 0xa7,
      .ifOp (-64), .i64Const (-1), .globalSet 16, .wasmTrap, .endOp,
      .i64Const 0, .globalSet 16, .endOp,
      .localGet 0, .i64Const 3, .arithOp 0x86, .localSet 0,
      .localGet 1, .i64Const 3, .arithOp 0x86, .localSet 1]
    let tailOk : List WasmInst := [.localGet 0, .localGet 1, .arithOp 0x7c, .localGet 2, .arithOp 0x83,
      .i64Const 3, .arithOp 0x87, .endOp]
    let tailKl : List WasmInst := [.localGet 0, .localGet 1, .arithOp 0x7c, .localGet 3, .arithOp 0x83,
      .i64Const 3, .arithOp 0x87, .endOp]
    let tailI32 (idx : Nat) : List WasmInst :=
      [.localGet 0, .localGet 1, .arithOp 0x7c, .localGet idx, .arithOp 0xad, .arithOp 0x83,
       .i64Const 3, .arithOp 0x87, .endOp]
    let bOk : WasmFuncBody := { localTypes := [0x7e, 0x7e], insts := [.i64Const 8589934584, .localSet 2] ++ ovf2 ++ tailOk }
    let bBadParam : WasmFuncBody := { localTypes := [0x7e, 0x7e], insts := [.i64Const 8589934584, .localSet 0] ++ ovf2 ++ tailOk }
    let bBadKl : WasmFuncBody := { localTypes := [0x7e, 0x7e], insts := [.i64Const 8589934584, .localSet 3] ++ ovf2 ++ tailKl }
    let bI32Ok : WasmFuncBody := { localTypes := [0x7f, 0x7e], insts := [.i32Const 80, .localSet 2] ++ ovf2 ++ tailI32 2 }
    let bI32BadParam : WasmFuncBody := { localTypes := [0x7f, 0x7e], insts := [.i32Const 80, .localSet 0] ++ ovf2 ++ tailI32 2 }
    let bI32BadKl : WasmFuncBody := { localTypes := [0x7f, 0x7e], insts := [.i32Const 80, .localSet 3] ++ ovf2 ++ tailI32 3 }
    let bI32BadVal : WasmFuncBody := { localTypes := [0x7f, 0x7e], insts := [.i32Const 72, .localSet 2] ++ ovf2 ++ tailI32 2 }
    let bodiesArr : Array (Option WasmFuncBody) :=
      #[some bOk, some bBadParam, some bBadKl, some bI32Ok, some bI32BadParam, some bI32BadKl, some bI32BadVal]
    let m2 : AirMod := { funcs := [f2Air] }
    let m2I32 : AirMod := { funcs := [f2I32Air] }
    checkWasmInlinedLeafExport typesArr funcTypesArr bodiesArr .empty .empty g posWasmLayout m2 f2Air 0 = true ∧
    stripNoEhInlinedLeafBody? g 2 bBadParam.insts = none ∧
    checkWasmInlinedLeafExport typesArr funcTypesArr bodiesArr .empty .empty g posWasmLayout m2 f2Air 1 = false ∧
    stripNoEhInlinedLeafBody? g 2 bBadKl.insts = none ∧
    checkWasmInlinedLeafExport typesArr funcTypesArr bodiesArr .empty .empty g posWasmLayout m2 f2Air 2 = false ∧
    checkWasmInlinedLeafExport typesArr funcTypesArr bodiesArr .empty .empty g posWasmLayout m2I32 f2I32Air 3 = true ∧
    stripNoEhInlinedLeafBody? g 2 bI32BadParam.insts = none ∧
    checkWasmInlinedLeafExport typesArr funcTypesArr bodiesArr .empty .empty g posWasmLayout m2I32 f2I32Air 4 = false ∧
    stripNoEhInlinedLeafBody? g 2 bI32BadKl.insts = none ∧
    checkWasmInlinedLeafExport typesArr funcTypesArr bodiesArr .empty .empty g posWasmLayout m2I32 f2I32Air 5 = false ∧
    checkWasmInlinedLeafExport typesArr funcTypesArr bodiesArr .empty .empty g posWasmLayout m2I32 f2I32Air 6 = false :=
  ⟨by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide⟩

-- Matched positive controls + Wasm-type-valid negative mutants for `.returnCall` tail-call
-- shapes (`checkStackTrapTarget`, `checkTrapStubBody`, `checkWriteCstrFn`, `checkFatalNlFn`,
-- `checkFatalStrFn`, `checkStubBody (.chkTag 0)`) and commuted `rt_fatal_nl` shapes:
-- valid `.returnCall` and commuted tails pass, while wrong/unverified callees, mismatched
-- `proF`/`epiF` frame-size byte counts, wrong `fdN3`, and non-newline strings are rejected.
theorem wasm_return_call_and_fatal_nl_guards_pinned :
    let mkAlnStr (s : String) : List UInt8 :=
      let bs := asciiBytes s
      [0, 0, 0, 0, 0, 0, 0, 0, UInt8.ofNat bs.length, 0, 0, 0, 0, 0, 0, 0] ++ bs
    let pfxBytes := mkAlnStr "LispError: "
    let nlBytes := mkAlnStr "\n"
    let badNlBytes := mkAlnStr "x"
    let tagBytes := mkAlnStr "Type error: expected i64, got nil\n"
    let segBytes := pfxBytes ++ nlBytes ++ badNlBytes ++ tagBytes
    let bt := ByteTree.ofByteList segBytes
    let segs : List WasmDataSeg := [
      { memOff := 2240600, dataStart := 0, dataLen := pfxBytes.length },
      { memOff := 2240640, dataStart := pfxBytes.length, dataLen := nlBytes.length },
      { memOff := 2240680, dataStart := pfxBytes.length + nlBytes.length, dataLen := badNlBytes.length },
      { memOff := 2240720, dataStart := pfxBytes.length + nlBytes.length + badNlBytes.length, dataLen := tagBytes.length }]
    let pfxA : Int := 2240602
    let nlA : Int := 2240642
    let badNlA : Int := 2240682
    let tagMsgA : Int := 2240722
    let g := posWasmRoles
    let lay := posWasmLayout
    let typesArr : Array WasmFuncType := #[
      { params := [], rets := [] },                 -- 0
      { params := [0x7e], rets := [] },             -- 1
      { params := [0x7e], rets := [0x7e] },         -- 2
      { params := [0x7e], rets := [0x7f] },         -- 3
      { params := [0x7e, 0x7e], rets := [] },       -- 4
      { params := [0x7e, 0x7e, 0x7e], rets := [0x7e] }, -- 5
      { params := [0x7e, 0x7e, 0x7e], rets := [] }] -- 6
    let funcTypesArr : Array Nat := #[
      0, 0, 0, 0, 0, 0, 0,  -- 0..6
      2, 3, 5, 6, 6,        -- 7..11
      4, 4, 4,              -- 12..14
      1, 1, 1, 1, 1, 1, 1,  -- 15..21
      1, 2,                 -- 22..23
      1, 1, 1,              -- 24..26
      2, 1,                 -- 27..28
      1, 1, 1,              -- 29..31
      1, 1, 1, 1, 1, 1, 1, 1, 1] -- 32..40
    let directTrap : WasmFuncBody := { localTypes := [], insts := [.wasmTrap, .endOp] }
    let noopVoid : WasmFuncBody := { localTypes := [], insts := [.endOp] }
    let trapTailOk : WasmFuncBody := { localTypes := [], insts := [.returnCall 0, .endOp] }
    let trapTailBad : WasmFuncBody := { localTypes := [], insts := [.returnCall 1, .endOp] }
    let pro16 : WasmFuncBody := { localTypes := [0x7e], insts := [
      .globalGet g.gShSp, .i64Const 16, .arithOp 0x7d, .localTee 0, .i64Const (Int.ofNat lay.shadowLo),
      .arithOp 0x53, .ifOp (-64), .call 2, .wasmTrap, .endOp, .localGet 0, .globalSet g.gShSp, .endOp] }
    let epi16 : WasmFuncBody := { localTypes := [], insts := [
      .globalGet g.gShSp, .i64Const 16, .arithOp 0x7c, .globalSet g.gShSp, .endOp] }
    let epi32 : WasmFuncBody := { localTypes := [], insts := [
      .globalGet g.gShSp, .i64Const 32, .arithOp 0x7c, .globalSet g.gShSp, .endOp] }
    let ld8Ok : WasmFuncBody := { localTypes := [], insts := [
      .localGet 0, .i64Const (-4088), .arithOp 0x7c, .localTee 0, .globalGet g.gMemlim8, .arithOp 0x56,
      .ifOp (-64), .call 2, .wasmTrap, .endOp, .localGet 0, .arithOp 0xa7, .memLoad 0x29 3 4096, .endOp] }
    let chk1Ok : WasmFuncBody := { localTypes := [], insts := [
      .localGet 0, .i64Const 4096, .arithOp 0x7d, .globalGet g.gMemlim1, .arithOp 0x56,
      .ifOp (-64), .call 2, .wasmTrap, .endOp, .localGet 0, .arithOp 0xa7, .endOp] }
    let scr := lay.scratch
    let hostWriteOk : WasmFuncBody := { localTypes := [0x7f, 0x7f, 0x7f], insts := (
      [.localGet 0, .i64Const 2, .arithOp 0x51, .ifOp (-64)] ++
      expectedWasmBufAppend lay.lasterr 4095 (scr + 24) true ++
      [.globalGet g.gInited, .i32Const 2, .arithOp 0x46, .ifOp (-64),
       .i32Const 3, .globalSet g.gInited, .endOp, .endOp,
       .localGet 0, .i64Const 3, .arithOp 0x7c, .i64Const 1, .arithOp 0x58, .ifOp (-64),
       .i64Const 2, .localSet 0, .endOp,
       .localGet 0, .i64Const 1, .arithOp 0x7d, .i64Const 1, .arithOp 0x56, .ifOp (-64),
       .i64Const (-9), .returnOp, .endOp] ++
      expectedWasmBufAppend lay.outbuf lay.outbufCap scr false ++
      [.localGet 2, .endOp]) }
    let writeAllOk : WasmFuncBody := { localTypes := [0x7e, 0x7e], insts := [
      .block (-64), .block (-64), .i64Const 0, .localSet 3,
      .loop (-64),
        .localGet 3, .localGet 2, .arithOp 0x59, .brIf 2,
        .localGet 0, .localGet 1, .localGet 3, .arithOp 0x7c,
        .localGet 2, .localGet 3, .arithOp 0x7d,
        .call 9, .localTee 4, .i64Const (-4), .arithOp 0x51, .brIf 0,
        .localGet 4, .i64Const 0, .arithOp 0x57, .brIf 1,
        .localGet 3, .localGet 4, .arithOp 0x7c, .localSet 3,
        .br 0,
      .endOp, .endOp, .endOp, .endOp] }
    let writeAllBad : WasmFuncBody := { localTypes := [], insts := [.endOp] }
    let writeCstrRetCallOk : WasmFuncBody := { localTypes := [0x7e], insts := [
      .localGet 1, .i64Const 2, .arithOp 0x7d, .localTee 1, .call 7, .localSet 2,
      .localGet 0, .localGet 1, .i64Const 16, .arithOp 0x7c, .localGet 2, .returnCall 10, .endOp] }
    let writeCstrRetCallBad : WasmFuncBody := { localTypes := [0x7e], insts := [
      .localGet 1, .i64Const 2, .arithOp 0x7d, .localTee 1, .call 7, .localSet 2,
      .localGet 0, .localGet 1, .i64Const 16, .arithOp 0x7c, .localGet 2, .returnCall 11, .endOp] }
    let writeCstrDummy : WasmFuncBody := { localTypes := [], insts := [.endOp] }
    let fatalNlPfx : List WasmInst := [
      .block (-64), .block (-64),
      .localGet 0, .i64Const 2, .arithOp 0x7d, .localTee 0,
      .call 7, .localTee 1, .i64Const 0, .arithOp 0x57, .brIf 0,
      .localGet 0, .localGet 1, .arithOp 0x7c, .i64Const 15, .arithOp 0x7c,
      .call 8, .memLoad 0x2d 0 0, .i32Const 10, .arithOp 0x46,
      .ifOp (-64), .returnOp, .endOp,
      .br 1,
      .endOp, .endOp]
    let fatalNlRetCallOk : WasmFuncBody := { localTypes := [0x7e], insts :=
      fatalNlPfx ++ [.i64Const nlA, .localSet 0, .i64Const (-3), .localGet 0, .returnCall 12, .endOp] }
    let fatalNlCommCallOk : WasmFuncBody := { localTypes := [0x7e], insts :=
      fatalNlPfx ++ [.i64Const (-3), .i64Const nlA, .call 12, .endOp] }
    let fatalNlCommRetCallOk : WasmFuncBody := { localTypes := [0x7e], insts :=
      fatalNlPfx ++ [.i64Const (-3), .i64Const nlA, .returnCall 12, .endOp] }
    let fatalNlCommBadFd : WasmFuncBody := { localTypes := [0x7e], insts :=
      fatalNlPfx ++ [.i64Const 2, .i64Const nlA, .returnCall 12, .endOp] }
    let fatalNlCommCallBadFd : WasmFuncBody := { localTypes := [0x7e], insts :=
      fatalNlPfx ++ [.i64Const 2, .i64Const nlA, .call 12, .endOp] }
    let fatalNlCommBadCallee : WasmFuncBody := { localTypes := [0x7e], insts :=
      fatalNlPfx ++ [.i64Const (-3), .i64Const nlA, .returnCall 14, .endOp] }
    let fatalNlCommBadNl : WasmFuncBody := { localTypes := [0x7e], insts :=
      fatalNlPfx ++ [.i64Const (-3), .i64Const badNlA, .returnCall 12, .endOp] }
    let fatalNlCallOk : WasmFuncBody := { localTypes := [0x7e], insts :=
      fatalNlPfx ++ [.i64Const nlA, .localSet 0, .i64Const (-3), .localGet 0, .call 12, .endOp] }
    let fatalNlCallBadFd : WasmFuncBody := { localTypes := [0x7e], insts :=
      fatalNlPfx ++ [.i64Const nlA, .localSet 0, .i64Const 2, .localGet 0, .call 12, .endOp] }
    let fatalNlCallBadCallee : WasmFuncBody := { localTypes := [0x7e], insts :=
      fatalNlPfx ++ [.i64Const nlA, .localSet 0, .i64Const (-3), .localGet 0, .call 14, .endOp] }
    let fatalNlCallBadNl : WasmFuncBody := { localTypes := [0x7e], insts :=
      fatalNlPfx ++ [.i64Const badNlA, .localSet 0, .i64Const (-3), .localGet 0, .call 12, .endOp] }
    let fatalNlRetCallBadFd : WasmFuncBody := { localTypes := [0x7e], insts :=
      fatalNlPfx ++ [.i64Const nlA, .localSet 0, .i64Const 2, .localGet 0, .returnCall 12, .endOp] }
    let fatalNlRetCallBadCallee : WasmFuncBody := { localTypes := [0x7e], insts :=
      fatalNlPfx ++ [.i64Const nlA, .localSet 0, .i64Const (-3), .localGet 0, .returnCall 14, .endOp] }
    let fatalNlRetCallBadNl : WasmFuncBody := { localTypes := [0x7e], insts :=
      fatalNlPfx ++ [.i64Const badNlA, .localSet 0, .i64Const (-3), .localGet 0, .returnCall 12, .endOp] }
    let fatalNlCommCallBadCallee : WasmFuncBody := { localTypes := [0x7e], insts :=
      fatalNlPfx ++ [.i64Const (-3), .i64Const nlA, .call 14, .endOp] }
    let fatalNlCommCallBadNl : WasmFuncBody := { localTypes := [0x7e], insts :=
      fatalNlPfx ++ [.i64Const (-3), .i64Const badNlA, .call 12, .endOp] }
    let hostExitOk : WasmFuncBody := { localTypes := [], insts := [
      .i32Const (Int.ofNat (scr + 8)), .localGet 0, .memStore 0x37 3 0, .wasmTrap, .endOp] }
    let hostExitValOk : WasmFuncBody := { localTypes := [], insts := [
      .localGet 0, .call 22, .wasmTrap, .endOp] }
    let mkFatalStr (epiIdx : Nat) : WasmFuncBody := { localTypes := [], insts := [
      .call 4, .call 1, .i64Const 2, .i64Const pfxA, .call 12,
      .i64Const 2, .localGet 0, .call 12, .localGet 0, .call 17,
      .i64Const 1, .call 23, .drop, .returnCall epiIdx, .endOp] }
    let errI64MsgOk : WasmFuncBody := { localTypes := [], insts := [
      .localGet 0, .i64Const 7, .arithOp 0x83, .localTee 0,
      .arithOp 0x50, .ifOp (-64), .i64Const tagMsgA, .returnOp, .endOp,
      .i64Const tagMsgA, .endOp] }
    let tagTrapOk : WasmFuncBody := { localTypes := [], insts := [
      .localGet 0, .call 27, .returnCall 24, .endOp] }
    let mkChkTag (epiIdx : Nat) : WasmFuncBody := { localTypes := [], insts := [
      .call 4, .localGet 0, .arithOp 0xa7, .i32Const 7, .arithOp 0x71,
      .ifOp (-64), .localGet 0, .call 28, .endOp, .returnCall epiIdx, .endOp] }
    let bodiesArr : Array (Option WasmFuncBody) := #[
      some directTrap, some noopVoid, some trapTailOk, some trapTailBad, some pro16, some epi16, some epi32,
      some ld8Ok, some chk1Ok, some hostWriteOk, some writeAllOk, some writeAllBad,
      some writeCstrRetCallOk, some writeCstrRetCallBad, some writeCstrDummy,
      some fatalNlRetCallOk, some fatalNlCommCallOk, some fatalNlCommRetCallOk,
      some fatalNlCommBadFd, some fatalNlCommCallBadFd, some fatalNlCommBadCallee, some fatalNlCommBadNl,
      some hostExitOk, some hostExitValOk,
      some (mkFatalStr 5), some (mkFatalStr 6), some (mkFatalStr 1),
      some errI64MsgOk, some tagTrapOk,
      some (mkChkTag 5), some (mkChkTag 6), some (mkChkTag 1),
      some fatalNlCallOk, some fatalNlCallBadFd, some fatalNlCallBadCallee, some fatalNlCallBadNl,
      some fatalNlRetCallBadFd, some fatalNlRetCallBadCallee, some fatalNlRetCallBadNl,
      some fatalNlCommCallBadCallee, some fatalNlCommCallBadNl]
    -- 1. `checkStackTrapTarget` + `checkTrapStubBody` 1-hop `.returnCall` trampoline
    checkStackTrapTarget bt typesArr funcTypesArr bodiesArr segs g lay 2 = true ∧
    checkStackTrapTarget bt typesArr funcTypesArr bodiesArr segs g lay 3 = false ∧
    checkTrapStubBody bt typesArr funcTypesArr bodiesArr segs g lay .boundsFail 2 = true ∧
    checkTrapStubBody bt typesArr funcTypesArr bodiesArr segs g lay .boundsFail 3 = false ∧
    -- 2. `checkWriteCstrFn` `.returnCall waF`
    checkWriteCstrFn bt typesArr funcTypesArr bodiesArr segs g lay 12 = true ∧
    checkWriteCstrFn bt typesArr funcTypesArr bodiesArr segs g lay 13 = false ∧
    -- 3. `checkFatalNlFn` all 4 arms (non-commuted `.call`, non-commuted `.returnCall`, commuted `.call`,
    --    commuted `.returnCall`): each arm has 1 positive + 3 negative mutants (wrong fdN3, unverified callee, non-nl)
    -- 3a. non-commuted `.call`
    checkFatalNlFn bt typesArr funcTypesArr bodiesArr segs g lay 12 32 = true ∧
    checkFatalNlFn bt typesArr funcTypesArr bodiesArr segs g lay 12 33 = false ∧
    checkFatalNlFn bt typesArr funcTypesArr bodiesArr segs g lay 12 34 = false ∧
    checkFatalNlFn bt typesArr funcTypesArr bodiesArr segs g lay 12 35 = false ∧
    -- 3b. non-commuted `.returnCall`
    checkFatalNlFn bt typesArr funcTypesArr bodiesArr segs g lay 12 15 = true ∧
    checkFatalNlFn bt typesArr funcTypesArr bodiesArr segs g lay 12 36 = false ∧
    checkFatalNlFn bt typesArr funcTypesArr bodiesArr segs g lay 12 37 = false ∧
    checkFatalNlFn bt typesArr funcTypesArr bodiesArr segs g lay 12 38 = false ∧
    -- 3c. commuted `.call`
    checkFatalNlFn bt typesArr funcTypesArr bodiesArr segs g lay 12 16 = true ∧
    checkFatalNlFn bt typesArr funcTypesArr bodiesArr segs g lay 12 19 = false ∧
    checkFatalNlFn bt typesArr funcTypesArr bodiesArr segs g lay 12 39 = false ∧
    checkFatalNlFn bt typesArr funcTypesArr bodiesArr segs g lay 12 40 = false ∧
    -- 3d. commuted `.returnCall`
    checkFatalNlFn bt typesArr funcTypesArr bodiesArr segs g lay 12 17 = true ∧
    checkFatalNlFn bt typesArr funcTypesArr bodiesArr segs g lay 12 18 = false ∧
    checkFatalNlFn bt typesArr funcTypesArr bodiesArr segs g lay 12 20 = false ∧
    checkFatalNlFn bt typesArr funcTypesArr bodiesArr segs g lay 12 21 = false ∧
    -- 4. `checkFatalStrFn` `.returnCall epiF` (matched frame size vs mismatched byte count vs unverified callee)
    checkFatalStrFn bt typesArr funcTypesArr bodiesArr segs g lay 24 = true ∧
    checkFatalStrFn bt typesArr funcTypesArr bodiesArr segs g lay 25 = false ∧
    checkFatalStrFn bt typesArr funcTypesArr bodiesArr segs g lay 26 = false ∧
    -- 5. `checkStubBody (.chkTag 0)` `.returnCall epiF` (matched frame size vs mismatched byte count vs unverified callee)
    checkStubBody bt typesArr funcTypesArr bodiesArr segs g lay 29 (.chkTag 0) = true ∧
    checkStubBody bt typesArr funcTypesArr bodiesArr segs g lay 30 (.chkTag 0) = false ∧
    checkStubBody bt typesArr funcTypesArr bodiesArr segs g lay 31 (.chkTag 0) = false :=
  ⟨by decide +kernel, by decide +kernel, by decide +kernel, by decide +kernel,
   by decide +kernel, by decide +kernel,
   by decide +kernel, by decide +kernel, by decide +kernel, by decide +kernel,
   by decide +kernel, by decide +kernel, by decide +kernel, by decide +kernel,
   by decide +kernel, by decide +kernel, by decide +kernel, by decide +kernel,
   by decide +kernel, by decide +kernel, by decide +kernel, by decide +kernel,
   by decide +kernel, by decide +kernel, by decide +kernel,
   by decide +kernel, by decide +kernel, by decide +kernel⟩

-- Pin all Lean Wasm validator memory-presence, table/elem index, and memory-export checks
-- (with matched positive controls proving `numMems` recording and valid indices pass).
theorem wasm_validator_mem_table_export_guards_pinned :
    let chk (bs : List UInt8) : Bool := validateWasmModuleFull (ByteTree.ofByteList bs) bs.length
    -- Memory presence: store, memory.size, memory.grow, memory.copy, memory.fill, SIMD load/store/lane/zero
    chk [0,97,115,109,1,0,0,0,1,4,1,96,0,0,3,2,1,0,10,11,1,9,0,65,0,65,0,54,2,0,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,4,1,96,0,0,3,2,1,0,5,3,1,0,1,10,11,1,9,0,65,0,65,0,54,2,0,11] = true ∧
    chk [0,97,115,109,1,0,0,0,1,5,1,96,0,1,127,3,2,1,0,10,6,1,4,0,63,0,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,5,1,96,0,1,127,3,2,1,0,5,3,1,0,1,10,6,1,4,0,63,0,11] = true ∧
    chk [0,97,115,109,1,0,0,0,1,5,1,96,0,1,127,3,2,1,0,10,8,1,6,0,65,1,64,0,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,5,1,96,0,1,127,3,2,1,0,5,3,1,0,1,10,8,1,6,0,65,1,64,0,11] = true ∧
    chk [0,97,115,109,1,0,0,0,1,4,1,96,0,0,3,2,1,0,10,14,1,12,0,65,0,65,0,65,0,252,10,0,0,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,4,1,96,0,0,3,2,1,0,5,3,1,0,1,10,14,1,12,0,65,0,65,0,65,0,252,10,0,0,11] = true ∧
    chk [0,97,115,109,1,0,0,0,1,4,1,96,0,0,3,2,1,0,10,13,1,11,0,65,0,65,0,65,0,252,11,0,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,4,1,96,0,0,3,2,1,0,5,3,1,0,1,10,13,1,11,0,65,0,65,0,65,0,252,11,0,11] = true ∧
    chk [0,97,115,109,1,0,0,0,1,5,1,96,0,1,123,3,2,1,0,10,10,1,8,0,65,0,253,0,4,0,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,5,1,96,0,1,123,3,2,1,0,5,3,1,0,1,10,10,1,8,0,65,0,253,0,4,0,11] = true ∧
    chk [0,97,115,109,1,0,0,0,1,5,1,96,1,123,0,3,2,1,0,10,12,1,10,0,65,0,32,0,253,11,4,0,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,5,1,96,1,123,0,3,2,1,0,5,3,1,0,1,10,12,1,10,0,65,0,32,0,253,11,4,0,11] = true ∧
    chk [0,97,115,109,1,0,0,0,1,6,1,96,1,123,1,123,3,2,1,0,10,13,1,11,0,65,0,32,0,253,84,0,0,0,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,6,1,96,1,123,1,123,3,2,1,0,5,3,1,0,1,10,13,1,11,0,65,0,32,0,253,84,0,0,0,11] = true ∧
    chk [0,97,115,109,1,0,0,0,1,5,1,96,0,1,123,3,2,1,0,10,10,1,8,0,65,0,253,93,3,0,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,5,1,96,0,1,123,3,2,1,0,5,3,1,0,1,10,10,1,8,0,65,0,253,93,3,0,11] = true ∧
    -- table.init, table.copy, elem.drop index bounds
    chk [0,97,115,109,1,0,0,0,1,4,1,96,0,0,3,2,1,0,4,4,1,112,0,1,10,14,1,12,0,65,0,65,0,65,0,252,12,0,0,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,4,1,96,0,0,3,2,1,0,4,4,1,112,0,1,9,7,1,0,65,0,11,1,0,10,14,1,12,0,65,0,65,0,65,0,252,12,0,1,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,4,1,96,0,0,3,2,1,0,4,4,1,112,0,1,9,7,1,0,65,0,11,1,0,10,14,1,12,0,65,0,65,0,65,0,252,12,0,0,11] = true ∧
    chk [0,97,115,109,1,0,0,0,1,4,1,96,0,0,3,2,1,0,4,4,1,112,0,1,10,14,1,12,0,65,0,65,0,65,0,252,14,1,0,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,4,1,96,0,0,3,2,1,0,4,4,1,112,0,1,10,14,1,12,0,65,0,65,0,65,0,252,14,0,1,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,4,1,96,0,0,3,2,1,0,4,4,1,112,0,1,10,14,1,12,0,65,0,65,0,65,0,252,14,0,0,11] = true ∧
    chk [0,97,115,109,1,0,0,0,1,4,1,96,0,0,3,2,1,0,10,7,1,5,0,252,13,0,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,4,1,96,0,0,3,2,1,0,4,4,1,112,0,1,9,7,1,0,65,0,11,1,0,10,7,1,5,0,252,13,0,11] = true ∧
    -- Memory export index (missing memory, OOB memory index, and valid 0-page memory export)
    chk [0,97,115,109,1,0,0,0,7,5,1,1,109,2,0] = false ∧
    chk [0,97,115,109,1,0,0,0,5,3,1,0,1,7,5,1,1,109,2,1] = false ∧
    chk [0,97,115,109,1,0,0,0,5,3,1,0,0,7,5,1,1,109,2,0] = true := by decide

-- Pin multi-byte negative blocktype rejection (block/loop/if/try) and externref unannotated select.
theorem wasm_validator_blocktype_and_select_pinned :
    let chk (bs : List UInt8) : Bool := validateWasmModuleFull (ByteTree.ofByteList bs) bs.length
    -- Reject 2-byte and 5-byte negative value-type blocktypes matching V8 / Wasm 2.0 spec
    chk [0,97,115,109,1,0,0,0,1,5,1,96,0,1,127,3,2,1,0,10,13,1,11,0,2,255,255,255,255,127,65,0,11,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,5,1,96,0,1,127,3,2,1,0,10,10,1,8,0,2,255,127,65,0,11,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,5,1,96,0,1,126,3,2,1,0,10,13,1,11,0,3,254,255,255,255,127,66,0,11,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,5,1,96,0,1,125,3,2,1,0,10,24,1,22,0,65,1,4,253,255,255,255,127,67,0,0,0,0,5,67,0,0,0,0,11,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,5,1,96,0,1,124,3,2,1,0,10,30,1,28,0,6,252,255,255,255,127,68,0,0,0,0,0,0,0,0,25,68,0,0,0,0,0,0,0,0,11,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,6,1,96,1,123,1,123,3,2,1,0,10,13,1,11,0,2,251,255,255,255,127,32,0,11,11] = false ∧
    -- Accept 1-byte negative blocktypes and multi-byte non-negative type indices
    chk [0,97,115,109,1,0,0,0,1,5,1,96,0,1,127,3,2,1,0,10,9,1,7,0,2,127,65,0,11,11] = true ∧
    chk [0,97,115,109,1,0,0,0,1,4,1,96,0,0,3,2,1,0,10,7,1,5,0,2,64,11,11] = true ∧
    chk [0,97,115,109,1,0,0,0,1,4,1,96,0,0,3,2,1,0,10,8,1,6,0,2,128,0,11,11] = true ∧
    -- Unannotated select on externref (reachable + unreachable) rejected; typed select accepted
    chk [0,97,115,109,1,0,0,0,1,7,1,96,2,111,111,1,111,3,2,1,0,10,11,1,9,0,32,0,32,1,65,1,27,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,6,1,96,1,111,1,111,3,2,1,0,10,10,1,8,0,0,32,0,65,1,27,11] = false ∧
    chk [0,97,115,109,1,0,0,0,1,7,1,96,2,111,111,1,111,3,2,1,0,10,13,1,11,0,32,0,32,1,65,1,28,1,111,11] = true :=
  by decide

-- Pin Stage 1 fixnum-worker (`Stage1FxWorker`) call-site `low3Zero` check, extra-fn coverage,
-- and deterministic base-case leaf-bypass return value check (positive + 3 negatives).
theorem fx_worker_and_bypass_guards_pinned : let srcF : AirFn := { name := "sumr", params := [0], blks := [
      { blkId := 0, params := [0], insts := [{ dst := 1, op := .checkTag 0 0 }, { dst := 2, op := .const64 0 },
          { dst := 3, op := .bin .leS 1 2 }], term := .br 3 1 2 [] [] },
      { blkId := 1, params := [], insts := [{ dst := 4, op := .const64 0 }], term := .ret [4] },
      { blkId := 2, params := [], insts := [{ dst := 5, op := .const64 8 }, { dst := 6, op := .bin .sub 1 5 },
          { dst := 7, op := .call "sumr" [6] }, { dst := 8, op := .bin .add 1 7 }], term := .ret [8] }] }
    let srcM : AirMod := { funcs := [srcF] }
    let wrapOk : AirFn := { name := "sumr", params := [0], blks := [
      { blkId := 0, params := [0], insts := [{ dst := 1, op := .checkTag 0 0 }, { dst := 2, op := .const64 0 },
          { dst := 3, op := .bin .leS 1 2 }], term := .br 3 1 2 [] [] },
      { blkId := 1, params := [], insts := [{ dst := 4, op := .const64 0 }], term := .ret [4] },
      { blkId := 2, params := [], insts := [{ dst := 5, op := .const64 8 }, { dst := 6, op := .bin .sub 1 5 },
          { dst := 7, op := .call "sumr__fx" [6] }, { dst := 8, op := .bin .add 1 7 }], term := .ret [8] }] }
    -- Negative 1: wrapper calls unchecked `sumr__fx` WITHOUT checking tag of param 0 (unproven low-3-zero arg!)
    let wrapNoTag : AirFn := { name := "sumr", params := [0], blks := [
      { blkId := 0, params := [0], insts := [{ dst := 2, op := .const64 0 },
          { dst := 3, op := .bin .leS 0 2 }], term := .br 3 1 2 [] [] },
      { blkId := 1, params := [], insts := [{ dst := 4, op := .const64 0 }], term := .ret [4] },
      { blkId := 2, params := [], insts := [{ dst := 5, op := .const64 8 }, { dst := 6, op := .bin .sub 0 5 },
          { dst := 7, op := .call "sumr__fx" [6] }, { dst := 8, op := .bin .add 0 7 }], term := .ret [8] }] }
    let wrkOk : AirFn := { name := "sumr__fx", params := [0], blks := [
      { blkId := 0, params := [0], insts := [{ dst := 2, op := .const64 0 },
          { dst := 3, op := .bin .leS 0 2 }], term := .br 3 1 2 [] [] },
      { blkId := 1, params := [], insts := [{ dst := 4, op := .const64 0 }], term := .ret [4] },
      { blkId := 2, params := [], insts := [{ dst := 5, op := .const64 8 }, { dst := 6, op := .bin .sub 0 5 },
          { dst := 9, op := .const64 0 }, { dst := 10, op := .bin .leS 6 9 }], term := .br 10 3 4 [] [] },
      { blkId := 3, params := [], insts := [], term := .ret [0] },
      { blkId := 4, params := [], insts := [{ dst := 7, op := .call "sumr__fx" [6] },
          { dst := 8, op := .bin .add 0 7 }], term := .ret [8] }] }
    -- Negative 2: leaf-bypass base branch returns `0` instead of `n`!
    let wrkBadBypass : AirFn := { name := "sumr__fx", params := [0], blks := [
      { blkId := 0, params := [0], insts := [{ dst := 2, op := .const64 0 },
          { dst := 3, op := .bin .leS 0 2 }], term := .br 3 1 2 [] [] },
      { blkId := 1, params := [], insts := [{ dst := 4, op := .const64 0 }], term := .ret [4] },
      { blkId := 2, params := [], insts := [{ dst := 5, op := .const64 8 }, { dst := 6, op := .bin .sub 0 5 },
          { dst := 9, op := .const64 0 }, { dst := 10, op := .bin .leS 6 9 }], term := .br 10 3 4 [] [] },
      { blkId := 3, params := [], insts := [{ dst := 11, op := .const64 0 }], term := .ret [11] },
      { blkId := 4, params := [], insts := [{ dst := 7, op := .call "sumr__fx" [6] },
          { dst := 8, op := .bin .add 0 7 }], term := .ret [8] }] }
    -- Negative 3: unverified extra function smuggled into `optMod`
    let rogueFn : AirFn := { name := "rogue", params := [], blks := [{ blkId := 0, params := [], insts := [{ dst := 0, op := .const64 99 }], term := .ret [0] }] }
    let wit : Stage1Witness := { fxWorkers := [{ workerName := "sumr__fx", ownerName := "sumr", fixParams := [0] }] }
    checkStage1Mod srcM { funcs := [wrapOk, wrkOk] } wit = true ∧
    checkStage1Mod srcM { funcs := [wrapNoTag, wrkOk] } wit = false ∧
    checkStage1Mod srcM { funcs := [wrapOk, wrkBadBypass] } wit = false ∧
    checkStage1Mod srcM { funcs := [wrapOk, wrkOk, rogueFn] } wit = false :=
  ⟨by decide, by decide, by decide, by decide⟩

-- Pin `symTreeEqModBypass` at 400 chained call effects in front of a bypassed recursive call.
-- `decide +kernel` evaluates the whole `checkStage1Mod` run in the Lean kernel, which enforces the
-- default 200,000-heartbeat budget.
private def mkChainedCalls (k : Nat) (initArg : VarId) : List AirInst :=
  (List.range k).map fun i => { dst := 100 + i, op := .call "g" [if i == 0 then initArg else 99 + i] }
theorem symTreeEqModBypass_linear_scaling_pinned :
    let srcM : AirMod := { funcs := [{ name := "sumr", params := [0], blks := [
      { blkId := 0, params := [0], insts := [{ dst := 1, op := .checkTag 0 0 }, { dst := 2, op := .const64 0 },
          { dst := 3, op := .bin .leS 1 2 }], term := .br 3 1 2 [] [] },
      { blkId := 1, params := [], insts := [{ dst := 4, op := .const64 0 }], term := .ret [4] },
      { blkId := 2, params := [], insts := mkChainedCalls 400 1 ++
          [{ dst := 5, op := .const64 8 }, { dst := 6, op := .bin .sub 1 5 },
           { dst := 7, op := .call "sumr" [6] }, { dst := 8, op := .bin .add 1 7 }], term := .ret [8] }] }] }
    let wrapOk : AirFn := { name := "sumr", params := [0], blks := [
      { blkId := 0, params := [0], insts := [{ dst := 1, op := .checkTag 0 0 }, { dst := 2, op := .const64 0 },
          { dst := 3, op := .bin .leS 1 2 }], term := .br 3 1 2 [] [] },
      { blkId := 1, params := [], insts := [{ dst := 4, op := .const64 0 }], term := .ret [4] },
      { blkId := 2, params := [], insts := mkChainedCalls 400 1 ++
          [{ dst := 5, op := .const64 8 }, { dst := 6, op := .bin .sub 1 5 },
           { dst := 7, op := .call "sumr__fx" [6] }, { dst := 8, op := .bin .add 1 7 }], term := .ret [8] }] }
    let wrkOk : AirFn := { name := "sumr__fx", params := [0], blks := [
      { blkId := 0, params := [0], insts := [{ dst := 2, op := .const64 0 },
          { dst := 3, op := .bin .leS 0 2 }], term := .br 3 1 2 [] [] },
      { blkId := 1, params := [], insts := [{ dst := 4, op := .const64 0 }], term := .ret [4] },
      { blkId := 2, params := [], insts := mkChainedCalls 400 0 ++
          [{ dst := 5, op := .const64 8 }, { dst := 6, op := .bin .sub 0 5 },
           { dst := 9, op := .const64 0 }, { dst := 10, op := .bin .leS 6 9 }], term := .br 10 3 4 [] [] },
      { blkId := 3, params := [], insts := [], term := .ret [0] },
      { blkId := 4, params := [], insts := [{ dst := 7, op := .call "sumr__fx" [6] },
          { dst := 8, op := .bin .add 0 7 }], term := .ret [8] }] }
    let wit : Stage1Witness := { fxWorkers := [{ workerName := "sumr__fx", ownerName := "sumr", fixParams := [0] }] }
    checkStage1Mod srcM { funcs := [wrapOk, wrkOk] } wit = true := by decide +kernel

/-- Gap 3 (`h.check` subtags `i32-vec`=184 + `rt_b_i32_vec_len`):
    - Positive: `checkSubtag v 184` followed by `callRt "rt_b_i32_vec_len" [v]` lowers to a single
      tag-5 check, single header subtag-184 load, and length load (redundant check+load eliminated).
    - Negative 1: mutating lowered subtag `184` (`i32-vec`) -> `136` (`i64-vec`) MUST be rejected (`= false`).
    - Negative 2: dropping the header subtag check (checking only tag 5) MUST be rejected (`= false`). -/
theorem gap3_checksubtag_positive_and_mutants :
    let srcM : AirMod := { funcs := [{ name := "vlen", params := [0], blks := [
      { blkId := 0, params := [0], insts := [
          { dst := 1, op := .checkSubtag 0 184 },
          { dst := 2, op := .callRt "rt_b_i32_vec_len" [1] }], term := .ret [2] }] }] }
    let mkOpt (subtag : Int64) (dropSub : Bool) : AirMod := { funcs := [{ name := "vlen", params := [0], blks := [
      { blkId := 0, params := [0], insts := [
          { dst := 1, op := .const64 7 }, { dst := 2, op := .bin .bitAnd 0 1 },
          { dst := 3, op := .const64 5 }, { dst := 4, op := .bin .eq 2 3 }], term := .br 4 (if dropSub then 2 else 1) 3 },
      { blkId := 1, params := [], insts := [
          { dst := 5, op := .load 0 (-5) 8 }, { dst := 6, op := .const64 248 },
          { dst := 7, op := .bin .bitAnd 5 6 }, { dst := 8, op := .const64 subtag },
          { dst := 9, op := .bin .eq 7 8 }], term := .br 9 2 3 },
      { blkId := 2, params := [], insts := [
          { dst := 10, op := .load 0 3 8 }, { dst := 11, op := .const64 3 },
          { dst := 12, op := .bin .shl 10 11 }], term := .ret [12] },
      { blkId := 3, params := [], insts := [], term := .trap .tagFail }] }] }
    checkStage1Mod srcM (mkOpt 184 false) {} = true ∧
    checkStage1Mod srcM (mkOpt 136 false) {} = false ∧
    checkStage1Mod srcM (mkOpt 184 true) {} = false := by decide

/-- Gap 4 (`l.clz`, `h.is`, and x86-64 sign-flag `sfSet`/`sfClr` for `cmovs`/`cmovns`/`js`/`jns`):
    - Exact `tvClz64` boundary values (`0 -> 64`, `1 -> 63`, `16 -> 59`, `-1 -> 0`, `INT64_MIN -> 0`).
    - Exact `sfSet` vs `ltS` hardware distinction on signed overflow (`cmp INT64_MIN 1`: `SF=0`, `ltS=1`).
    - Stage 1 `rt_b_i64_clz` -> `l.clz` positive + wrong-shift mutant rejected.
    - Stage 1 `isSubtag 184` -> `l.select` positive + wrong-subtag & inverted-polarity mutants rejected.
    - Stage 2 `cmovs`/`cmovns` (`sfSet`/`sfClr` after `testReg x x`) positive + inverted-sign & `cmpReg` `sfSet`-vs-`ltS` overflow mutants rejected. -/
theorem gap4_clz_is_signflag_positive_and_mutants :
    let clzSrc : AirMod := { funcs := [{ name := "f", params := [0], blks := [
      { blkId := 0, params := [0], insts := [
          { dst := 1, op := .checkTag 0 0 },
          { dst := 2, op := .callRt "rt_b_i64_clz" [1] }], term := .ret [2] }] }] }
    let mkClzOpt (sh : Int64) : AirMod := { funcs := [{ name := "f", params := [0], blks := [
      { blkId := 0, params := [0], insts := [
          { dst := 1, op := .const64 7 }, { dst := 2, op := .bin .bitAnd 0 1 },
          { dst := 3, op := .const64 0 }, { dst := 4, op := .bin .eq 2 3 }], term := .br 4 1 2 },
      { blkId := 1, params := [], insts := [
          { dst := 5, op := .const64 3 }, { dst := 6, op := .bin .shrS 0 5 },
          { dst := 7, op := .un .clz 6 }, { dst := 8, op := .const64 sh },
          { dst := 9, op := .bin .shl 7 8 }], term := .ret [9] },
      { blkId := 2, params := [], insts := [], term := .trap .tagFail }] }] }
    let isSrc : AirMod := { funcs := [{ name := "p", params := [0], blks := [
      { blkId := 0, params := [0], insts := [{ dst := 1, op := .isSubtag 0 184 }], term := .br 1 1 2 },
      { blkId := 1, params := [], insts := [{ dst := 2, op := .const64 8 }], term := .ret [2] },
      { blkId := 2, params := [], insts := [{ dst := 3, op := .const64 0 }], term := .ret [3] }] }] }
    let mkIsOpt (subtag tVal fVal : Int64) : AirMod := { funcs := [{ name := "p", params := [0], blks := [
      { blkId := 0, params := [0], insts := [
          { dst := 1, op := .const64 7 }, { dst := 2, op := .bin .bitAnd 0 1 },
          { dst := 3, op := .const64 5 }, { dst := 4, op := .bin .eq 2 3 }], term := .br 4 1 2 },
      { blkId := 1, params := [], insts := [
          { dst := 5, op := .load 0 (-5) 8 }, { dst := 6, op := .const64 248 },
          { dst := 7, op := .bin .bitAnd 5 6 }, { dst := 8, op := .const64 subtag },
          { dst := 9, op := .bin .eq 7 8 }, { dst := 10, op := .const64 tVal },
          { dst := 11, op := .const64 fVal }, { dst := 12, op := .select 9 10 11 }], term := .ret [12] },
      { blkId := 2, params := [], insts := [{ dst := 13, op := .const64 0 }], term := .ret [13] }] }] }
    let sgnOpt : AirMod := { funcs := [{ name := "s", params := [0, 1, 2], blks := [
      { blkId := 0, params := [0, 1, 2], insts := [
          { dst := 3, op := .const64 0 }, { dst := 4, op := .bin .ltS 0 3 },
          { dst := 5, op := .select 4 1 2 }], term := .ret [5] }] }] }
    let mkSgnMir (cop : PureBinOp) (rt rf : RegId) : MirMod := { funcs := [{ name := "s", paramRegs := [7, 6, 2], frameBytes := 8, blks := [
      { blkId := 0, paramRegs := [7, 6, 2], insts := [
          .movReg 0 2, .movReg 97 7, .testReg 7 7,
          .aluImm cop 99 97 0 false, .select 0 99 rt rf], term := .ret 0 }] }] }
    let cmpLtOpt : AirMod := { funcs := [{ name := "c", params := [0, 1], blks := [
      { blkId := 0, params := [0, 1], insts := [{ dst := 2, op := .bin .ltS 0 1 }], term := .br 2 1 2 },
      { blkId := 1, params := [], insts := [{ dst := 3, op := .const64 1 }], term := .ret [3] },
      { blkId := 2, params := [], insts := [{ dst := 4, op := .const64 0 }], term := .ret [4] }] }] }
    let cmpSfBadMir : MirMod := { funcs := [{ name := "c", paramRegs := [7, 6], frameBytes := 8, blks := [
      { blkId := 0, paramRegs := [7, 6], insts := [.cmpReg 7 6], term := .jcc .sfSet 1 2 },
      { blkId := 1, paramRegs := [], insts := [.movImm 0 1 false], term := .ret 0 },
      { blkId := 2, paramRegs := [], insts := [.movImm 0 0 false], term := .ret 0 }] }] }
    tvClz64 0 = 64 ∧ tvClz64 1 = 63 ∧ tvClz64 16 = 59 ∧ tvClz64 (-1) = 0 ∧ tvClz64 (-9223372036854775808) = 0 ∧
    evalPureBin .sfSet (-9223372036854775808) 1 = 0 ∧ evalPureBin .ltS (-9223372036854775808) 1 = 1 ∧
    checkStage1Mod clzSrc (mkClzOpt 3) {} = true ∧
    checkStage1Mod clzSrc (mkClzOpt 2) {} = false ∧
    checkStage1Mod isSrc (mkIsOpt 184 8 0) {} = true ∧
    checkStage1Mod isSrc (mkIsOpt 136 8 0) {} = false ∧
    checkStage1Mod isSrc (mkIsOpt 184 0 8) {} = false ∧
    checkStage2Mod sgnOpt (mkSgnMir .sfSet 6 0) x64Abi {} = true ∧
    checkStage2Mod sgnOpt (mkSgnMir .sfClr 0 6) x64Abi {} = true ∧
    checkStage2Mod sgnOpt (mkSgnMir .sfClr 6 0) x64Abi {} = false ∧
    checkStage2Mod cmpLtOpt cmpSfBadMir x64Abi {} = false := by decide

/-- Gap 5 (Multi-branch `cond` folding -> chained `l.select` + `l.shl` in Stage 1):
    - Positive: 4-branch `cond` (`x == 0 -> 10`, `x == 1 -> 20`, `x < 10 -> 50`, else `60`) folded to
      chained `l.select` + factored `l.shl 3` passes `checkStage1Mod = true`.
    - Negative 1: mutating a single arm constant (`50 -> 51`) MUST be rejected (`= false`).
    - Negative 2: swapping two arm conditions (`0` vs `8`) MUST be rejected (`= false`). -/
theorem gap5_multibranch_cond_positive_and_mutants :
    let srcM : AirMod := { funcs := [{ name := "cls", params := [0], blks := [
      { blkId := 0, params := [0], insts := [{ dst := 1, op := .const64 0 }, { dst := 2, op := .bin .eq 0 1 }], term := .br 2 1 2 },
      { blkId := 1, params := [], insts := [{ dst := 3, op := .const64 80 }], term := .ret [3] },
      { blkId := 2, params := [], insts := [{ dst := 4, op := .const64 8 }, { dst := 5, op := .bin .eq 0 4 }], term := .br 5 3 4 },
      { blkId := 3, params := [], insts := [{ dst := 6, op := .const64 160 }], term := .ret [6] },
      { blkId := 4, params := [], insts := [{ dst := 7, op := .const64 80 }, { dst := 8, op := .bin .ltS 0 7 }], term := .br 8 5 6 },
      { blkId := 5, params := [], insts := [{ dst := 9, op := .const64 400 }], term := .ret [9] },
      { blkId := 6, params := [], insts := [{ dst := 10, op := .const64 480 }], term := .ret [10] }] }] }
    let mkOpt (k0 k1 v50 : Int64) : AirMod := { funcs := [{ name := "cls", params := [0], blks := [
      { blkId := 0, params := [0], insts := [
          { dst := 1, op := .const64 80 }, { dst := 2, op := .bin .ltS 0 1 },
          { dst := 3, op := .const64 v50 }, { dst := 4, op := .const64 60 },
          { dst := 5, op := .select 2 3 4 },
          { dst := 6, op := .const64 k1 }, { dst := 7, op := .bin .eq 0 6 },
          { dst := 8, op := .const64 20 }, { dst := 9, op := .select 7 8 5 },
          { dst := 10, op := .const64 k0 }, { dst := 11, op := .bin .eq 0 10 },
          { dst := 12, op := .const64 10 }, { dst := 13, op := .select 11 12 9 },
          { dst := 14, op := .const64 3 }, { dst := 15, op := .bin .shl 13 14 }], term := .ret [15] }] }] }
    checkStage1Mod srcM (mkOpt 0 8 50) {} = true ∧
    checkStage1Mod srcM (mkOpt 0 8 51) {} = false ∧
    checkStage1Mod srcM (mkOpt 8 0 50) {} = false := by decide
private def mkIsSubtagChain : Nat → VarId → VarId → Nat → List AirInst
  | 0, _, _, _ => []
  | n + 1, nxt, acc, st =>
      { dst := nxt, op := .isSubtag 0 st } ::
      { dst := nxt + 1, op := .bin .add acc nxt } ::
      mkIsSubtagChain n (nxt + 2) (nxt + 1) st
private def mkTvecLenChain : Nat → VarId → VarId → String → List AirInst
  | 0, _, _, _ => []
  | n + 1, nxt, acc, sym =>
      { dst := nxt, op := .callRt sym [0] } ::
      { dst := nxt + 1, op := .bin .add acc nxt } ::
      mkTvecLenChain n (nxt + 2) (nxt + 1) sym
private def mkDistinctLoadChain : Nat → Nat → VarId → VarId → List AirInst
  | 0, _, _, _ => []
  | n + 1, off, nxt, acc =>
      { dst := nxt, op := .load 0 (Int64.ofNat off) 8 } ::
      { dst := nxt + 1, op := .bin .add acc nxt } ::
      mkDistinctLoadChain n (off + 8) (nxt + 2) (nxt + 1)

/-- Round 4 MEDIUM-2 (`O(n)` `.isSubtag` via `.letJoin` + `O(n)` typed-vector length via `.tvecLen`):
    - 16 chained `.isSubtag` ops (`2^16 = 65,536` leaves before -> 16 linear `.letJoin` nodes now) + wrong-subtag mutant rejected.
    - 12 chained `rt_b_i32_vec_len` ops (`3^12 = 531,441` leaves before -> 12 linear `.tvecLen` nodes now) + wrong-rt mutant rejected. -/
theorem r4_m2_isSubtag_tvecLen_linear_scaling :
    let mkIsMod (st : Nat) : AirMod := { funcs := [{ name := "is16", params := [0], blks := [
      { blkId := 0, params := [0], insts := { dst := 1, op := .const64 0 } :: mkIsSubtagChain 16 2 1 st, term := .ret [33] }] }] }
    let mkLenMod (sym : String) : AirMod := { funcs := [{ name := "len12", params := [0], blks := [
      { blkId := 0, params := [0], insts := { dst := 1, op := .const64 0 } :: mkTvecLenChain 12 2 1 sym, term := .ret [25] }] }] }
    checkStage1Mod (mkIsMod 184) (mkIsMod 184) {} = true ∧
    checkStage1Mod (mkIsMod 184) (mkIsMod 136) {} = false ∧
    checkStage1Mod (mkLenMod "rt_b_i32_vec_len") (mkLenMod "rt_b_i32_vec_len") {} = true ∧
    checkStage1Mod (mkLenMod "rt_b_i32_vec_len") (mkLenMod "rt_b_i64_vec_len") {} = false := by decide

private def r4LoadAddr (off : Nat) : SymExpr :=
  normBinFacts [] .add (.slot 0) (.const (Int64.ofNat off))

private def r4LoadTree : Nat -> Nat -> SymTree -> SymTree
  | 0, _, tail => tail
  | n + 1, off, tail => .eff (.load (r4LoadAddr off) 8) (r4LoadTree n (off + 8) tail)

private def r4LoadAcc : Nat -> Nat -> SymExpr -> SymExpr
  | 0, _, acc => acc
  | n + 1, eff, acc => r4LoadAcc n (eff + 1) (normBinFacts [] .add acc (.eff eff))

private theorem r4DirectOnly_loadChain (n off nxt acc : Nat) (tail : List AirInst) :
    (mkDistinctLoadChain n off nxt acc ++ tail).all (fun ins => opIsDirectOnly ins.op) =
    tail.all (fun ins => opIsDirectOnly ins.op) := by
  induction n generalizing off nxt acc with
  | zero => rfl
  | succ n ih => exact ih (off + 8) (nxt + 2) (nxt + 1)

private theorem r4Excl_loadChain (n off nxt acc : Nat) (tail : List AirInst) :
    checkExclusiveList [] (mkDistinctLoadChain n off nxt acc ++ tail) = checkExclusiveList [] tail := by
  induction n generalizing off nxt acc with
  | zero => rfl
  | succ n ih => exact ih (off + 8) (nxt + 2) (nxt + 1)

private theorem r4SymExec_loadChain
    (mod : AirMod) (fn : AirFn) (fnMap : TvStrMap AirFn) (blkMap : NatMap AirBlk)
    (recFn : AirFn -> NatMap AirBlk -> List BlockId -> NatMap SymExpr -> List SymExpr -> Nat ->
      List AirInst -> AirTerm -> Option SymTree)
    (n off nxt acc eff : Nat) (accE : SymExpr) (m : NatMap SymExpr)
    (tail : List AirInst) (term : AirTerm)
    (h0 : m.find? 0 = some (.slot 0))
    (hacc : m.find? acc = some accE)
    (hacc_lt : acc < nxt)
    (h0_lt : 0 < nxt) :
    exists m',
      m'.find? 0 = some (.slot 0) /\
      (forall v, v < nxt -> m'.find? v = m.find? v) /\
      (forall k, k < n -> m'.find? (nxt + 2 * k) = some (.eff (eff + k))) /\
      m'.find? (if n = 0 then acc else nxt + 2 * n - 1) = some (r4LoadAcc n eff accE) /\
      symExecAirInstsAux mod fn fnMap blkMap [] [] recFn m [] eff
          (mkDistinctLoadChain n off nxt acc ++ tail) term =
        (symExecAirInstsAux mod fn fnMap blkMap [] [] recFn m' [] (eff + n) tail term).map
          (r4LoadTree n off) := by
  induction n generalizing off nxt acc eff accE m with
  | zero =>
      refine Exists.intro m (And.intro h0 (And.intro (fun _ _ => rfl)
        (And.intro (fun k hk => absurd hk (Nat.not_lt_zero k)) (And.intro (by simp [r4LoadAcc, hacc]) ?_))))
      simp [mkDistinctLoadChain, r4LoadTree]
  | succ n ih =>
      have hne0 : (0 == nxt) = false := beq_false_of_ne (Nat.ne_of_lt h0_lt)
      have hne0' : (0 == nxt + 1) = false := beq_false_of_ne (Nat.ne_of_lt (Nat.lt_succ_of_lt h0_lt))
      have hne_acc : (acc == nxt) = false := beq_false_of_ne (Nat.ne_of_lt hacc_lt)
      let m1 := m.insert nxt (.eff eff)
      let accE1 := normBinFacts [] .add accE (.eff eff)
      let m2 := m1.insert (nxt + 1) accE1
      have hm1_acc : (m.insert nxt (.eff eff)).find? acc = some accE := by
        simp [NatMap.find?_insert, hne_acc, hacc]
      have hm1_nxt : (m.insert nxt (.eff eff)).find? nxt = some (.eff eff) := by
        simp [NatMap.find?_insert]
      have hm2_0 : m2.find? 0 = some (.slot 0) := by
        simp [m2, m1, NatMap.find?_insert, hne0, hne0', h0]
      have hm2_acc : m2.find? (nxt + 1) = some accE1 := by
        simp [m2, NatMap.find?_insert]
      have hih := ih (off + 8) (nxt + 2) (nxt + 1) (eff + 1) accE1 m2 hm2_0 hm2_acc (by omega) (by omega)
      cases hih with
      | intro m' hm' =>
      have hm'0 := hm'.1
      have hm'lt := hm'.2.1
      have hm'k := hm'.2.2.1
      have hm'acc := hm'.2.2.2.1
      have hstep := hm'.2.2.2.2
      refine Exists.intro m' (And.intro hm'0 (And.intro ?_ (And.intro ?_ (And.intro ?_ ?_))))
      . intro v hv
        rw [hm'lt v (by omega)]
        have hv1 : (v == nxt + 1) = false := beq_false_of_ne (by omega)
        have hv0 : (v == nxt) = false := beq_false_of_ne (by omega)
        simp [m2, m1, NatMap.find?_insert, hv1, hv0]
      . intro k hk
        cases k with
        | zero =>
            rw [hm'lt (nxt + 2 * 0) (by omega)]
            have hneq : (nxt == nxt + 1) = false := beq_false_of_ne (by omega)
            simp [m2, m1, NatMap.find?_insert, hneq]
        | succ k' =>
            have h1 := hm'k k' (by omega)
            have hidx : nxt + 2 + 2 * k' = nxt + 2 * (k' + 1) := by omega
            have heff : eff + 1 + k' = eff + (k' + 1) := by omega
            rw [hidx, heff] at h1
            exact h1
      . cases n with
        | zero => simpa [r4LoadAcc, accE1] using hm'acc
        | succ n' =>
            have h1 : nxt + 2 + 2 * (n' + 1) - 1 = nxt + 2 * (n' + 2) - 1 := by omega
            simpa [r4LoadAcc, accE1, h1] using hm'acc
      . simp only [mkDistinctLoadChain, List.cons_append, symExecAirInstsAux, h0, hm1_acc, hm1_nxt,
          r4LoadAddr, r4LoadTree]
        change Option.map _ (symExecAirInstsAux mod fn fnMap blkMap [] [] recFn m2 [] (eff + 1)
            (mkDistinctLoadChain n (off + 8) (nxt + 2) (nxt + 1) ++ tail) term) = _
        rw [hstep]
        have heff : eff + 1 + n = eff + (n + 1) := by omega
        rw [heff]
        cases symExecAirInstsAux mod fn fnMap blkMap [] [] recFn m' [] (eff + (n + 1)) tail term <;> rfl

private def r4BaseInsts : List AirInst :=
  { dst := 1, op := .const64 0 } :: mkDistinctLoadChain 1024 0 2 1

private def r4SrcBlk : AirBlk :=
  { blkId := 0, params := [0],
    insts := r4BaseInsts ++ [{ dst := 2050, op := .load 0 0 8 }, { dst := 2051, op := .bin .add 2049 2050 }],
    term := .ret [2051] }

private def r4OptBlk (reuseVar : VarId) : AirBlk :=
  { blkId := 0, params := [0],
    insts := r4BaseInsts ++ [{ dst := 2051, op := .bin .add 2049 reuseVar }],
    term := .ret [2051] }

private def r4SrcFn : AirFn := { name := "ld1024", params := [0], blks := [r4SrcBlk] }

private def r4OptFn (reuseVar : VarId) : AirFn := { name := "ld1024", params := [0], blks := [r4OptBlk reuseVar] }

private def r4SrcMod : AirMod := { funcs := [r4SrcFn] }

private def r4OptMod (reuseVar : VarId) : AirMod := { funcs := [r4OptFn reuseVar] }

private def r4SrcTree : SymTree :=
  r4LoadTree 1024 0 (.eff (.load (r4LoadAddr 0) 8)
    (.ret [normBinFacts [] .add (r4LoadAcc 1024 0 (.const 0)) (.eff 1024)]))

private def r4OptTree (effIdx : Nat) : SymTree :=
  r4LoadTree 1024 0 (.ret [normBinFacts [] .add (r4LoadAcc 1024 0 (.const 0)) (.eff effIdx)])

private theorem r4_m3_bypass_pos :
    symTreeEqModBypass r4SrcMod (buildAirFnMap r4SrcMod.funcs) 1 0 [] r4SrcTree (r4OptTree 0) = true := by
  decide +kernel

private theorem r4_m3_bypass_neg :
    symTreeEqModBypass r4SrcMod (buildAirFnMap r4SrcMod.funcs) 1 0 [] r4SrcTree (r4OptTree 1) = false := by
  decide +kernel

private theorem r4SymExprEq_refl (e : SymExpr) : symExprEq e e = true := by
  induction e with
  | const c => simp [symExprEq]
  | slot i => simp [symExprEq]
  | eff i => simp [symExprEq]
  | bin op a b iha ihb => cases op <;> simp [symExprEq, pureBinEq, iha, ihb]
  | un op a iha => cases op <;> simp [symExprEq, pureUnEq, iha]
  | select c t f ihc iht ihf => simp [symExprEq, ihc, iht, ihf]

private theorem r4NormFx_loadTree (n off eff : Nat) (tail : SymTree)
    (ht : normFxWorkerCalls (buildFxWorkerMap []) (eff + n) [] tail = some tail) :
    normFxWorkerCalls (buildFxWorkerMap []) eff [] (r4LoadTree n off tail) =
      some (r4LoadTree n off tail) := by
  induction n generalizing off eff with
  | zero => exact ht
  | succ n ih =>
      simp only [r4LoadTree, normFxWorkerCalls]
      have h1 : eff + 1 + n = eff + (n + 1) := by omega
      rw [ih (off + 8) (eff + 1) (by rw [h1]; exact ht)]
      rfl

private theorem r4RenameCuts_loadTree (n off : Nat) (tail : SymTree)
    (ht : renameSymTreeCuts [] tail = tail) :
    renameSymTreeCuts [] (r4LoadTree n off tail) = r4LoadTree n off tail := by
  induction n generalizing off with
  | zero => exact ht
  | succ n ih =>
      simp only [r4LoadTree, renameSymTreeCuts, ih]

private theorem r4SymExec_src :
    symExecAirTreeFast r4SrcMod r4SrcFn (buildAirFnMap r4SrcMod.funcs) (buildAirBlkMap [r4SrcBlk])
      [] [] 32 (initSymMap [0]) [] 0 r4SrcBlk.insts r4SrcBlk.term = some r4SrcTree := by
  rw [symExecAirTreeFast]
  have hinst : r4SrcBlk.insts = { dst := 1, op := .const64 0 } ::
      (mkDistinctLoadChain 1024 0 2 1 ++
        [{ dst := 2050, op := .load 0 0 8 }, { dst := 2051, op := .bin .add 2049 2050 }]) := rfl
  have hterm : r4SrcBlk.term = .ret [2051] := rfl
  rw [hinst, hterm, symExecAirInstsAux]
  have hch := r4SymExec_loadChain r4SrcMod r4SrcFn (buildAirFnMap r4SrcMod.funcs) (buildAirBlkMap [r4SrcBlk])
    (fun f' bm' c' => symExecAirTreeFast r4SrcMod f' (buildAirFnMap r4SrcMod.funcs) bm' c' [] 31)
    1024 0 2 1 0 (.const 0) ((initSymMap [0]).insert 1 (.const 0))
    [{ dst := 2050, op := .load 0 0 8 }, { dst := 2051, op := .bin .add 2049 2050 }] (.ret [2051])
    (by decide) (by decide) (by omega) (by omega)
  cases hch with
  | intro m' hm' =>
  refine hm'.2.2.2.2.trans ?_
  have hm0 := hm'.1
  have hmacc : m'.find? 2049 = some (r4LoadAcc 1024 0 (.const 0)) := by simpa using hm'.2.2.2.1
  have h1 : (m'.insert 2050 (.eff 1024)).find? 2049 = some (r4LoadAcc 1024 0 (.const 0)) := by
    simp [NatMap.find?_insert, hmacc]
  have h2 : (m'.insert 2050 (.eff 1024)).find? 2050 = some (.eff 1024) := by
    simp [NatMap.find?_insert]
  have h3 : ((m'.insert 2050 (.eff 1024)).insert 2051
      (normBinFacts [] .add (r4LoadAcc 1024 0 (.const 0)) (.eff 1024))).find? 2051 =
      some (normBinFacts [] .add (r4LoadAcc 1024 0 (.const 0)) (.eff 1024)) := by
    simp [NatMap.find?_insert]
  dsimp only [symExecAirInstsAux]
  rw [hm0]
  dsimp only [symExecAirInstsAux]
  rw [h1, h2]
  dsimp only [symExecAirInstsAux, symLookupList]
  rw [h3]
  rfl

private theorem r4SymExec_opt (reuseVar effIdx : Nat) (hidx : reuseVar = 2 + 2 * effIdx) (hlt : effIdx < 1024) :
    symExecAirTreeFast (r4OptMod reuseVar) (r4OptFn reuseVar)
      (buildAirFnMap (r4OptMod reuseVar).funcs) (buildAirBlkMap [r4OptBlk reuseVar]) [] [] 32
      (initSymMap [0]) [] 0 (r4OptBlk reuseVar).insts (r4OptBlk reuseVar).term =
      some (r4OptTree effIdx) := by
  rw [symExecAirTreeFast]
  have hinst : (r4OptBlk reuseVar).insts = { dst := 1, op := .const64 0 } ::
      (mkDistinctLoadChain 1024 0 2 1 ++ [{ dst := 2051, op := .bin .add 2049 reuseVar }]) := rfl
  have hterm : (r4OptBlk reuseVar).term = .ret [2051] := rfl
  rw [hinst, hterm, symExecAirInstsAux]
  have hch := r4SymExec_loadChain (r4OptMod reuseVar) (r4OptFn reuseVar)
    (buildAirFnMap (r4OptMod reuseVar).funcs) (buildAirBlkMap [r4OptBlk reuseVar])
    (fun f' bm' c' => symExecAirTreeFast (r4OptMod reuseVar) f' (buildAirFnMap (r4OptMod reuseVar).funcs)
      bm' c' [] 31)
    1024 0 2 1 0 (.const 0) ((initSymMap [0]).insert 1 (.const 0))
    [{ dst := 2051, op := .bin .add 2049 reuseVar }] (.ret [2051])
    (by decide) (by decide) (by omega) (by omega)
  cases hch with
  | intro m' hm' =>
  refine hm'.2.2.2.2.trans ?_
  have hmacc : m'.find? 2049 = some (r4LoadAcc 1024 0 (.const 0)) := by simpa using hm'.2.2.2.1
  have hmr : m'.find? reuseVar = some (.eff effIdx) := by
    rw [hidx]; simpa using hm'.2.2.1 effIdx hlt
  have h3 : (m'.insert 2051 (normBinFacts [] .add (r4LoadAcc 1024 0 (.const 0)) (.eff effIdx))).find? 2051 =
      some (normBinFacts [] .add (r4LoadAcc 1024 0 (.const 0)) (.eff effIdx)) := by
    simp [NatMap.find?_insert]
  dsimp only [symExecAirInstsAux]
  rw [hmacc, hmr]
  dsimp only [symExecAirInstsAux, symLookupList]
  rw [h3]
  rfl

private theorem r4_m3_check_eq (reuseVar effIdx : Nat) (hidx : reuseVar = 2 + 2 * effIdx) (hlt : effIdx < 1024) :
    checkStage1Mod r4SrcMod (r4OptMod reuseVar) {} =
      symTreeEqModBypass r4SrcMod (buildAirFnMap r4SrcMod.funcs) 1 0 [] r4SrcTree (r4OptTree effIdx) := by
  have hdSrc : checkDirectOnlyMod r4SrcMod = true := by
    simp only [checkDirectOnlyMod, checkDirectOnlyFn, r4SrcMod, r4SrcFn, r4SrcBlk, r4BaseInsts, List.all_cons,
      List.all_nil, List.cons_append, Bool.and_true, r4DirectOnly_loadChain]
    rfl
  have hdOpt : checkDirectOnlyMod (r4OptMod reuseVar) = true := by
    simp only [checkDirectOnlyMod, checkDirectOnlyFn, r4OptMod, r4OptFn, r4OptBlk, r4BaseInsts, List.all_cons,
      List.all_nil, List.cons_append, Bool.and_true, r4DirectOnly_loadChain]
    rfl
  have hoSrc : checkFnOwnership r4SrcFn = true := by
    simp only [checkFnOwnership, checkFnOwnership.go, checkBlkOwnership, r4SrcFn, r4SrcBlk, r4BaseInsts,
      List.cons_append]
    rw [checkExclusiveList]
    simp only [checkExclusiveStep, List.filter_nil]
    rw [r4Excl_loadChain]
    rfl
  have hoOpt : checkFnOwnership (r4OptFn reuseVar) = true := by
    simp only [checkFnOwnership, checkFnOwnership.go, checkBlkOwnership, r4OptFn, r4OptBlk, r4BaseInsts,
      List.cons_append]
    rw [checkExclusiveList]
    simp only [checkExclusiveStep, List.filter_nil]
    rw [r4Excl_loadChain]
    rfl
  have hsymSrc := r4SymExec_src
  have hsymOpt := r4SymExec_opt reuseVar effIdx hidx hlt
  have hneq : symTreeEq r4SrcTree (r4OptTree effIdx) = false := by
    have hgo : forall n off t1 t2, symTreeEq (r4LoadTree n off t1) (r4LoadTree n off t2) = symTreeEq t1 t2 := by
      intro n
      induction n with
      | zero => intro _ _ _; rfl
      | succ n ih =>
          intro off t1 t2
          simp only [r4LoadTree, symTreeEq, symEffEq, r4SymExprEq_refl, beq_self_eq_true, Bool.and_self,
            Bool.true_and, ih]
    exact (hgo 1024 0 _ _).trans rfl
  have hnorm : normFxWorkerCalls (buildFxWorkerMap []) 0 [] (r4OptTree effIdx) = some (r4OptTree effIdx) :=
    r4NormFx_loadTree 1024 0 0 _ rfl
  have hren : renameSymTreeCuts [] (r4OptTree effIdx) = r4OptTree effIdx :=
    r4RenameCuts_loadTree 1024 0 _ rfl
  have hwit : resolveFnS1WitFast (TvStrMap.ofList []) r4SrcFn (r4OptFn reuseVar) = ([], [], 32) := rfl
  have hSrcNm : r4SrcFn.name = "ld1024" := rfl
  have hOptNm : (r4OptFn reuseVar).name = "ld1024" := rfl
  have hSrcPs : r4SrcFn.params = [0] := rfl
  have hOptPs : (r4OptFn reuseVar).params = [0] := rfl
  have hSrcBlks : r4SrcFn.blks = [r4SrcBlk] := rfl
  have hOptBlks : (r4OptFn reuseVar).blks = [r4OptBlk reuseVar] := rfl
  have hfast : checkModFnsRefinesFast r4SrcMod (r4OptMod reuseVar) (buildAirFnMap r4SrcMod.funcs)
      (buildAirFnMap (r4OptMod reuseVar).funcs) (TvStrMap.ofList []) [r4SrcFn] [r4OptFn reuseVar] = false := by
    unfold checkModFnsRefinesFast checkFnRefinesFast
    rw [hwit, hoSrc, hoOpt, hSrcNm, hOptNm, hSrcPs, hOptPs, hSrcBlks, hOptBlks]
    simp only [List.map_nil]
    rw [hsymSrc, hsymOpt]
    dsimp only
    rw [hren, hneq]
    rfl
  have hwrk : checkStage1WithWorkersFast r4SrcMod (r4OptMod reuseVar) (buildAirFnMap r4SrcMod.funcs)
      (buildAirFnMap (r4OptMod reuseVar).funcs) (TvStrMap.ofList []) [] =
      symTreeEqModBypass r4SrcMod (buildAirFnMap r4SrcMod.funcs) 1 0 [] r4SrcTree (r4OptTree effIdx) := by
    have hfmL : (buildAirFnMap (r4OptMod reuseVar).funcs).find? "ld1024" = some (r4OptFn reuseVar) := by
      rw [buildAirFnMap_find?]; rfl
    have hfmH : (buildAirFnMap r4SrcMod.funcs).find? "ld1024" = some r4SrcFn := by
      rw [buildAirFnMap_find?]; rfl
    have hfsH : r4SrcMod.funcs = [r4SrcFn] := rfl
    have hfsL : (r4OptMod reuseVar).funcs = [r4OptFn reuseVar] := rfl
    unfold checkStage1WithWorkersFast
    have hallOpt : (r4OptMod reuseVar).funcs.all (fun fL =>
        ((buildAirFnMap r4SrcMod.funcs).find? fL.name).isSome ||
        ((buildFxWorkerMap []).find? fL.name).isSome) = true := by
      rw [hfsL]
      simp only [List.all_cons, List.all_nil, hOptNm, hfmH, Option.isSome_some, Bool.true_or, Bool.and_true]
    dsimp only
    rw [hallOpt]
    have hstep1 : List.all r4SrcMod.funcs = List.all [r4SrcFn] := congrArg List.all hfsH
    rw [hstep1]
    simp only [List.all_cons, List.all_nil, hSrcNm, hfmL, Bool.and_true]
    unfold checkFnRefinesWFast
    rw [hwit, hoSrc, hoOpt, hSrcNm, hOptNm, hSrcPs, hOptPs, hSrcBlks, hOptBlks]
    simp only [List.map_nil]
    rw [hsymSrc, hsymOpt]
    dsimp only
    rw [hnorm]
    dsimp only
    rw [hren]
    have hv : varsDistinct [0] = true := rfl
    have hp : pairsBijective [] = true := rfl
    have hfn : fnNamesDistinct [] = true := rfl
    rw [hv, hp, hfn]
    simp only [beq_self_eq_true, List.length_cons, List.length_nil, Nat.zero_add,
      Bool.and_true, Bool.true_and, List.all_nil]
  unfold checkStage1Mod
  rw [hdSrc, hdOpt]
  have hfnH : fnNamesDistinct (r4SrcMod.funcs.map (fun f => f.name)) = true := rfl
  have hfnL : fnNamesDistinct ((r4OptMod reuseVar).funcs.map (fun f => f.name)) = true := rfl
  rw [hfnH, hfnL]
  have hfsH : r4SrcMod.funcs = [r4SrcFn] := rfl
  have hfsL : (r4OptMod reuseVar).funcs = [r4OptFn reuseVar] := rfl
  have hEmpty : ({} : Stage1Witness).fxWorkers.isEmpty = true := rfl
  have hWitMap : TvStrMap.ofList (({} : Stage1Witness).fnWits.reverse.map (fun w => (w.fnName, w))) =
      TvStrMap.ofList [] := rfl
  dsimp only
  rw [hWitMap, hEmpty]
  simp only [Bool.true_and, ite_true]
  have hfast' : checkModFnsRefinesFast r4SrcMod (r4OptMod reuseVar) (buildAirFnMap r4SrcMod.funcs)
      (buildAirFnMap (r4OptMod reuseVar).funcs) (TvStrMap.ofList []) r4SrcMod.funcs (r4OptMod reuseVar).funcs =
      false := by
    rw [hfsH, hfsL]; exact hfast
  rw [hfast', hwrk]
  simp only [Bool.false_or]

/-- Round 4 MEDIUM-3 (`O(N log N)` `NatTrie` + deferred `substH`, zero `shiftDropTree`):
    1,024 distinct loads followed by 1 redundant repeat of load #0 in `tH` (eliminated in `tL`),
    plus wrong-replacement negative mutant rejected.
    Proof structure: `r4_m3_check_eq` reduces `checkStage1Mod` to one `symTreeEqModBypass` call on the
    closed trees `r4SrcTree` / `r4OptTree`, using induction over the load chain for symbolic execution
    (`r4SymExec_src`, `r4SymExec_opt`) and the direct-only, ownership, worker-call and cut-renaming passes.
    `decide +kernel` then evaluates that call, including its `NatTrie` load map, over all 1,024 loads
    (`r4_m3_bypass_pos`, `r4_m3_bypass_neg`). -/
theorem r4_m3_redundant_load_1024_scaling :
    let baseInsts := { dst := 1, op := .const64 0 } :: mkDistinctLoadChain 1024 0 2 1
    let lastAcc : VarId := 2049
    let srcM : AirMod := { funcs := [{ name := "ld1024", params := [0], blks := [
      { blkId := 0, params := [0],
        insts := baseInsts ++ [{ dst := 2050, op := .load 0 0 8 }, { dst := 2051, op := .bin .add lastAcc 2050 }],
        term := .ret [2051] }] }] }
    let mkOpt (reuseVar : VarId) : AirMod := { funcs := [{ name := "ld1024", params := [0], blks := [
      { blkId := 0, params := [0],
        insts := baseInsts ++ [{ dst := 2051, op := .bin .add lastAcc reuseVar }],
        term := .ret [2051] }] }] }
    checkStage1Mod srcM (mkOpt 2) {} = true ∧
    checkStage1Mod srcM (mkOpt 4) {} = false := by
  dsimp only
  have h1 : ({ funcs := [{ name := "ld1024", params := [0], blks := [
      { blkId := 0, params := [0],
        insts := ({ dst := 1, op := .const64 0 } :: mkDistinctLoadChain 1024 0 2 1) ++
          [{ dst := 2050, op := .load 0 0 8 }, { dst := 2051, op := .bin .add 2049 2050 }],
        term := .ret [2051] }] }] } : AirMod) = r4SrcMod := rfl
  have h2 : ({ funcs := [{ name := "ld1024", params := [0], blks := [
      { blkId := 0, params := [0],
        insts := ({ dst := 1, op := .const64 0 } :: mkDistinctLoadChain 1024 0 2 1) ++
          [{ dst := 2051, op := .bin .add 2049 2 }],
        term := .ret [2051] }] }] } : AirMod) = r4OptMod 2 := rfl
  have h3 : ({ funcs := [{ name := "ld1024", params := [0], blks := [
      { blkId := 0, params := [0],
        insts := ({ dst := 1, op := .const64 0 } :: mkDistinctLoadChain 1024 0 2 1) ++
          [{ dst := 2051, op := .bin .add 2049 4 }],
        term := .ret [2051] }] }] } : AirMod) = r4OptMod 4 := rfl
  rw [h1, h2, h3]
  exact And.intro
    ((r4_m3_check_eq 2 0 rfl (by omega)).trans r4_m3_bypass_pos)
    ((r4_m3_check_eq 4 1 rfl (by omega)).trans r4_m3_bypass_neg)
private def mkBranchChainH : Nat → Nat → Int64 → Int64 → Int64 → SymTree
  | 0, _, _, _, defVal => .ret [.const defVal]
  | n + 1, i, k0, k1, defVal =>
      let ki := if i == 0 then k0 else if i == 1 then k1 else Int64.ofNat i
      .branch (.bin .eq (.slot 0) (.const ki)) (.ret [.const (Int64.ofNat i)]) (mkBranchChainH n (i + 1) k0 k1 defVal)
private def mkSelectChainL : Nat → Nat → Int64 → SymExpr
  | 0, _, defVal => .const defVal
  | n + 1, i, defVal =>
      .select (.bin .eq (.slot 0) (.const (Int64.ofNat i))) (.const (Int64.ofNat i)) (mkSelectChainL n (i + 1) defVal)
private def mkBranchSelectChain (n : Nat) (k0 k1 badLeaf : Int64) : SymTree × SymTree :=
  (mkBranchChainH n 0 k0 k1 (Int64.ofNat (n + 1)), .ret [mkSelectChainL n 0 badLeaf])

private def r5MkClzMod (sym : String) : AirMod :=
  { funcs := [{ name := "clz12", params := [0], blks := [
    { blkId := 0, params := [0], insts := { dst := 1, op := .const64 0 } :: mkTvecLenChain 12 2 1 sym,
      term := .ret [25] }] }] }

private theorem r5_m1_clz12_pos :
    checkStage1Mod (r5MkClzMod "rt_b_i64_clz") (r5MkClzMod "rt_b_i64_clz") {} = true := by decide

private theorem r5_m1_clz12_neg :
    checkStage1Mod (r5MkClzMod "rt_b_i64_clz") (r5MkClzMod "rt_b_len") {} = false :=
  stage1_reject_of_witness (r5MkClzMod "rt_b_i64_clz") (r5MkClzMod "rt_b_len") "clz12" [0]
    (.ret [6144] []) (.ret [-306244830348511070] []) (by decide) 1 1
    (by simp [evalAirFn, r5MkClzMod, mkTvecLenChain, findFn?, envBindList, evalAirInsts, envSet, evalVars]; decide)
    (by simp [evalAirFn, r5MkClzMod, mkTvecLenChain, findFn?, envBindList, evalAirInsts, envSet, evalVars]; decide)
    (by decide) {}

/-- Round 5 MEDIUM-1 (`O(n)` `rt_b_i64_clz` via single-continuation `SymEff.i64Clz`):
    - 12 chained unknown-tag `rt_b_i64_clz` calls (`2^12 = 4,096` leaves before -> 12 linear `.i64Clz` nodes now)
      plus wrong-rt mutant rejected.
    - Outer-branch tag-proven `.i64Clz` -> pure `l.clz` optimization accepted, wrong-shift mutant rejected. -/
theorem r5_m1_i64Clz_linear_scaling :
    let mkClzMod (sym : String) : AirMod := { funcs := [{ name := "clz12", params := [0], blks := [
      { blkId := 0, params := [0], insts := { dst := 1, op := .const64 0 } :: mkTvecLenChain 12 2 1 sym, term := .ret [25] }] }] }
    let outerSrc : AirMod := { funcs := [{ name := "clz_br", params := [0], blks := [
      { blkId := 0, params := [0], insts := [
          { dst := 1, op := .const64 7 }, { dst := 2, op := .bin .bitAnd 0 1 },
          { dst := 3, op := .const64 0 }, { dst := 4, op := .bin .eq 2 3 }], term := .br 4 1 2 },
      { blkId := 1, params := [], insts := [{ dst := 5, op := .callRt "rt_b_i64_clz" [0] }], term := .ret [5] },
      { blkId := 2, params := [], insts := [{ dst := 6, op := .const64 0 }], term := .ret [6] }] }] }
    let mkOuterOpt (sh : Int64) : AirMod := { funcs := [{ name := "clz_br", params := [0], blks := [
      { blkId := 0, params := [0], insts := [
          { dst := 1, op := .const64 7 }, { dst := 2, op := .bin .bitAnd 0 1 },
          { dst := 3, op := .const64 0 }, { dst := 4, op := .bin .eq 2 3 }], term := .br 4 1 2 },
      { blkId := 1, params := [], insts := [
          { dst := 5, op := .const64 3 }, { dst := 6, op := .bin .shrS 0 5 },
          { dst := 7, op := .un .clz 6 }, { dst := 8, op := .const64 sh },
          { dst := 9, op := .bin .shl 7 8 }], term := .ret [9] },
      { blkId := 2, params := [], insts := [{ dst := 10, op := .const64 0 }], term := .ret [10] }] }] }
    checkStage1Mod (mkClzMod "rt_b_i64_clz") (mkClzMod "rt_b_i64_clz") {} = true ∧
    checkStage1Mod (mkClzMod "rt_b_i64_clz") (mkClzMod "rt_b_len") {} = false ∧
    checkStage1Mod outerSrc (mkOuterOpt 3) {} = true ∧
    checkStage1Mod outerSrc (mkOuterOpt 2) {} = false := by
  dsimp only
  have hc1 : ({ funcs := [{ name := "clz12", params := [0], blks := [
      { blkId := 0, params := [0], insts := { dst := 1, op := .const64 0 } :: mkTvecLenChain 12 2 1 "rt_b_i64_clz",
        term := .ret [25] }] }] } : AirMod) = r5MkClzMod "rt_b_i64_clz" := rfl
  have hc2 : ({ funcs := [{ name := "clz12", params := [0], blks := [
      { blkId := 0, params := [0], insts := { dst := 1, op := .const64 0 } :: mkTvecLenChain 12 2 1 "rt_b_len",
        term := .ret [25] }] }] } : AirMod) = r5MkClzMod "rt_b_len" := rfl
  rw [hc1, hc2]
  exact And.intro r5_m1_clz12_pos (And.intro r5_m1_clz12_neg (by decide))

private theorem r5_m2_pos_1024 :
    symTreeEqModBypass { funcs := [] } (buildAirFnMap []) 1 0 []
      (mkBranchChainH 1024 0 0 1 (Int64.ofNat (1024 + 1))) (.ret [mkSelectChainL 1024 0 1025]) = true := by
  decide +kernel

private theorem r5_m2_bad_1024 :
    symTreeEqModBypass { funcs := [] } (buildAirFnMap []) 1 0 []
      (mkBranchChainH 1024 0 0 1 (Int64.ofNat (1024 + 1))) (.ret [mkSelectChainL 1024 0 1026]) = false := by
  decide +kernel

/-- Round 5 MEDIUM-2 (`O(n)` branch-vs-nested-select chain via `peelSelectTop` + one-time `leafDef` caching):
    - 1,024-branch `cond` tree vs 1,024-deep nested `.select` leaf passes in linear time.
    - Negative mutant 1: corrupting the 1,024th fallback leaf (`1025 -> 1026`) is rejected.
    - Negative mutant 2: swapping conditions `0` and `1` is rejected.
    - Reordered conditions (`branch c1 (branch c0 ...)`) vs `select c0 (select c1 ...)` accepted, wrong arm rejected. -/
theorem r5_m2_branch_vs_select_1024_scaling : let (hPos, lPos) := mkBranchSelectChain 1024 0 1 1025
    let (_, lBadLeaf) := mkBranchSelectChain 1024 0 1 1026
    let (hSwap, _) := mkBranchSelectChain 128 1 0 129
    let (_, lNorm128) := mkBranchSelectChain 128 0 1 129
    let c0 := SymExpr.bin .eq (.slot 0) (.const 0)
    let c1 := SymExpr.bin .eq (.slot 0) (.const 1)
    let hReord : SymTree := .branch c1 (.branch c0 (.ret [.const 10]) (.ret [.const 20]))
                                       (.branch c0 (.ret [.const 30]) (.ret [.const 40]))
    let lReord (v30 : Int64) : SymTree := .ret [.select c0 (.select c1 (.const 10) (.const v30))
                                                           (.select c1 (.const 20) (.const 40))]
    let emptyMod : AirMod := { funcs := [] }
    let emptyFns := buildAirFnMap []
    symTreeEqModBypass emptyMod emptyFns 1 0 [] hPos lPos = true ∧
    symTreeEqModBypass emptyMod emptyFns 1 0 [] hPos lBadLeaf = false ∧
    symTreeEqModBypass emptyMod emptyFns 1 0 [] hSwap lNorm128 = false ∧
    symTreeEqModBypass emptyMod emptyFns 1 0 [] hReord (lReord 30) = true ∧
    symTreeEqModBypass emptyMod emptyFns 1 0 [] hReord (lReord 31) = false := by
  dsimp only [mkBranchSelectChain]
  exact And.intro r5_m2_pos_1024 (And.intro r5_m2_bad_1024 (by decide +kernel))

/-- Build a 256-branch reordered tree where an unmatched outer `.select cu L R` wraps two `n`-branch
    `.select` chains (`L` and `R`) while `tH` tests `c_0..c_{n-1}` first and `cu` at every leaf. -/
private def mkOuterReordChain (n : Nat) (badTail : Bool) : SymTree × SymTree :=
  let cu := SymExpr.bin .eq (.slot 1) (.const 99)
  let rec goH : Nat → SymTree
    | 0 => .branch cu (.ret [.const 9000]) (.ret [.const 9001])
    | k + 1 =>
      let idx := n - (k + 1); let ci := SymExpr.bin .eq (.slot 0) (.const (Int64.ofInt idx))
      .branch ci (.branch cu (.ret [.const (Int64.ofInt idx)]) (.ret [.const (Int64.ofInt (idx + 1000))])) (goH k)
  let rec goL (off : Int) (tail : Int) : Nat → SymExpr
    | 0 => .const (Int64.ofInt tail)
    | k + 1 =>
      let idx := n - (k + 1); let ci := SymExpr.bin .eq (.slot 0) (.const (Int64.ofInt idx))
      .select ci (.const (Int64.ofInt (idx + off))) (goL off tail k)
  (goH n, .ret [.select cu (goL 0 9000 n) (goL 1000 (if badTail then 9002 else 9001) n)])

/-- Build a completely reversed `n`-branch conjunction chain (`c_0..c_{n-1}` in `tH` vs `c_{n-1}..c_0` in `tL`). -/
private def mkRevConjChain (n : Nat) (badLeaf : Bool) (flipLast : Bool) : SymTree × SymTree :=
  let rec goH : Nat → SymTree
    | 0 => .ret [.const 42]
    | k + 1 =>
      let idx := n - (k + 1); let ci := SymExpr.bin .eq (.slot 0) (.const (Int64.ofInt idx))
      .branch ci (goH k) (.ret [.const 0])
  let rec goL : Nat → SymExpr
    | 0 => .const (if badLeaf then 43 else 42)
    | k + 1 =>
      let ci := SymExpr.bin .eq (.slot 0) (.const (Int64.ofInt k))
      if flipLast && k == 0 then .select ci (.const 0) (goL k) else .select ci (goL k) (.const 0)
  (goH n, .ret [goL n])

/-- Helper for Round 7 MEDIUM-1: shared outer condition `c_s` above an `n`-branch reversed conjunction chain. -/
private def mkSharedPrefixRevChain (n : Nat) (corruptLeaf : Bool) (outerDef : Int64) : SymTree × SymTree :=
  let (hInner, lInner) := mkRevConjChain n corruptLeaf false; let cs : SymExpr := .bin .eq (.slot 1) (.const 777)
  let lExpr : SymExpr := match lInner with | .ret [e] => e | _ => .const 0
  (.branch cs hInner (.ret [.const outerDef]), .ret [.select cs lExpr (.const outerDef)])

/-- Helper for Round 7 MEDIUM-2: `.un .zext32`-wrapped `.select` arms under an unmatched outer `.select cu`. -/
private def mkZextWrappedOuterChain (n : Nat) (diffFinal corruptLast : Bool) : SymTree × SymTree :=
  let cu : SymExpr := .bin .eq (.slot 1) (.const 999)
  let leaf := fun (k : Nat) => SymExpr.bin .add (.slot 0) (.const (Int64.ofNat k))
  let rec goH : Nat → SymTree
    | 0 =>
        if diffFinal then .ret [.select cu (.un .zext32 (leaf 0)) (.un .zext32 (leaf 10000))]
        else .ret [.un .zext32 (leaf 0)]
    | k + 1 =>
        let c : SymExpr := .bin .eq (.slot 0) (.const (Int64.ofNat (k + 1)))
        .branch c (.ret [.un .zext32 (leaf (k * 3 + 1))]) (goH k)
  let rec goL : Nat → Nat → SymExpr
    | 0, off => leaf (if corruptLast then off + 999 else off)
    | k + 1, off =>
        let c : SymExpr := .bin .eq (.slot 0) (.const (Int64.ofNat (k + 1))); .select c (leaf (k * 3 + 1)) (goL k off)
  let lA := SymExpr.un .zext32 (goL n 0); let lB := SymExpr.un .zext32 (goL n (if diffFinal then 10000 else 0))
  (goH n, .ret [.select cu lA lB])

/-- Round 6 MEDIUM-1 (`O(n)` / `O(n log n)` reordered branch-vs-select chains):
    - 256-branch tree with unmatched outer `.select cu L R` above `c_0..c_255` passes via depth-bounded `peelSelectTop`
      + O(1) `normSelectPeel` (and rejects corrupted 256th leaf).
    - 256-branch completely reversed conjunction chain (`c_0..c_255` vs `c_255..c_0`) passes via `checkFlatCondChain`
      (and rejects corrupted body leaf AND flipped condition polarity). -/
theorem r6_m1_reordered_branch_vs_select_256_scaling : let (hOut, lOutPos) := mkOuterReordChain 256 false
    let (_, lOutBad) := mkOuterReordChain 256 true
    let (hRev, lRevPos) := mkRevConjChain 256 false false
    let (_, lRevBadLeaf) := mkRevConjChain 256 true false
    let (_, lRevFlip) := mkRevConjChain 256 false true
    let emptyMod : AirMod := { funcs := [] }
    let emptyFns := buildAirFnMap []
    symTreeEqModBypass emptyMod emptyFns 2 0 [] hOut lOutPos = true ∧
    symTreeEqModBypass emptyMod emptyFns 2 0 [] hOut lOutBad = false ∧
    symTreeEqModBypass emptyMod emptyFns 1 0 [] hRev lRevPos = true ∧
    symTreeEqModBypass emptyMod emptyFns 1 0 [] hRev lRevBadLeaf = false ∧
    symTreeEqModBypass emptyMod emptyFns 1 0 [] hRev lRevFlip = false := by decide +kernel

/-- Round 7 MEDIUM-1: shared outer prefix condition(s) above a 128-branch completely reversed conjunction chain
    peel in O(1) and trigger one-shot O(n log n) `checkFlatCondChain` at first divergence (same or distinct outer default,
    and corrupted leaf rejects in O(n log n)). -/
theorem r7_m1_shared_prefix_reversed_chain_128_scaling : let (hPos, lPos) := mkSharedPrefixRevChain 128 false 0
    let (_, lBad) := mkSharedPrefixRevChain 128 true 0
    let (hDiff, lDiff) := mkSharedPrefixRevChain 128 false 999
    let emptyMod : AirMod := { funcs := [] }
    let emptyFns := buildAirFnMap []
    symTreeEqModBypass emptyMod emptyFns 2 0 [] hPos lPos = true ∧
    symTreeEqModBypass emptyMod emptyFns 2 0 [] hPos lBad = false ∧
    symTreeEqModBypass emptyMod emptyFns 2 0 [] hDiff lDiff = true := by decide +kernel

/-- Round 7 MEDIUM-2: `.un .zext32`-wrapped `.select` arms under an unmatched outer `.select cu`
    peel in strict O(n) via `isSmallExpr 4`-guarded `normSelectPeel` (same-arm, distinct-final-leaf, and corrupted-leaf mutant). -/
theorem r7_m2_zext_wrapped_outer_select_128_scaling : let (hSame, lSamePos) := mkZextWrappedOuterChain 128 false false
    let (_, lSameBad) := mkZextWrappedOuterChain 128 false true
    let (hDiff, lDiffPos) := mkZextWrappedOuterChain 128 true false
    let emptyMod : AirMod := { funcs := [] }
    let emptyFns := buildAirFnMap []
    symTreeEqModBypass emptyMod emptyFns 2 0 [] hSame lSamePos = true ∧
    symTreeEqModBypass emptyMod emptyFns 2 0 [] hSame lSameBad = false ∧
    symTreeEqModBypass emptyMod emptyFns 2 0 [] hDiff lDiffPos = true := by decide +kernel

-- ELF64 object-policy checks use actual ET_REL bytes, not manufactured decoded records.
private def elfTestLE (width word : Nat) : List UInt8 :=
  (List.range width).map (fun i => UInt8.ofNat (word >>> (i * 8)))

private def elfTestShdr (name ty flags off size link info align entsize : Nat) : List UInt8 :=
  [(4, name), (4, ty), (8, flags), (8, 0), (8, off), (8, size),
    (4, link), (4, info), (8, align), (8, entsize)].flatMap (fun (w, v) => elfTestLE w v)

private def elfTestSym (name info other shndx size : Nat) : List UInt8 :=
  [(4, name), (1, info), (1, other), (2, shndx), (8, 0), (8, size)].flatMap
    (fun (w, v) => elfTestLE w v)

private def elfTestStrtab (names : List String) : List UInt8 :=
  0 :: names.flatMap (fun name => name.toByteArray.data.toList ++ [0])

/-- The global `leaf` function is entry 1. Optional entry 2 is a global SHN_UNDEF.
    The optional `.data` section is empty, so rejection does not depend on its size. -/
private def elfTestBytes (visibility : Nat) (withUndef withData : Bool) (stackFlags : Nat := 0)
    (withTextRela : Bool := false) (localLeaf : Bool := false) (localUndef : Bool := false) : List UInt8 :=
  let shnum := 6 + (if withData then 1 else 0) + (if withTextRela then 1 else 0)
  let ehdr := [(4, 0x464c457f), (4, 0x010102), (8, 0), (2, 1), (2, 62), (4, 1),
    (8, 0), (8, 0), (8, 320), (4, 0), (2, 64), (2, 0), (2, 0), (2, 64),
    (2, shnum), (2, 4)].flatMap (fun (w, v) => elfTestLE w v)
  let syms := elfTestSym 0 0 0 0 0 ++
    (if localUndef then elfTestSym 6 0 0 0 0 else []) ++
    elfTestSym 1 (if localLeaf then 2 else 0x12) visibility 1 1 ++
    (if withUndef then elfTestSym 6 0x10 0 0 0 else [])
  let shInfo := 1 + (if localLeaf then 1 else 0) + (if localUndef then 1 else 0)
  let strtab := elfTestStrtab ["leaf", "ext"]
  let shstrtab := elfTestStrtab [".text", ".symtab", ".strtab", ".shstrtab", ".note.GNU-stack", ".data", ".rela.text"]
  let payload := ehdr ++ [0xc3] ++ List.replicate 7 0 ++ syms ++
    List.replicate (88 - syms.length) 0 ++ strtab ++ List.replicate (32 - strtab.length) 0 ++ shstrtab
  let rela := elfTestLE 8 0 ++ elfTestLE 8 0x100000002 ++ elfTestLE 8 0 -- R_X86_64_PC32 to `leaf`.
  payload ++ List.replicate (264 - payload.length) 0 ++ rela ++ List.replicate 32 0 ++ List.replicate 64 0 ++
    elfTestShdr 1 1 6 64 (if withTextRela then 8 else 1) 0 0 16 0 ++
    elfTestShdr 7 2 0 72 syms.length 3 shInfo 8 24 ++
    elfTestShdr 15 3 0 160 strtab.length 0 0 1 0 ++
    elfTestShdr 23 3 0 192 shstrtab.length 0 0 1 0 ++
    elfTestShdr 33 1 stackFlags 0 0 0 0 1 0 ++
    (if withData then elfTestShdr 49 1 3 0 0 0 0 1 0 else []) ++
    (if withTextRela then elfTestShdr 55 4 0x40 264 24 2 1 8 24 else [])

private def elfTestExport : Elf64ExportExpect :=
  { cSym := "leaf", airFn := "add3", mirLbl := "leaf", hasLeafFast := false }

private def elfTestSpec (visibility : Nat := 0) (withUndef withData : Bool := false) : Elf64ObjSpec :=
  let leafSym : Elf64SymExpect :=
    { name := "leaf", secName := ".text", symBind := 1, symType := 2, value := 0, size := 1, stOther := visibility }
  let undefSym : Elf64SymExpect :=
    { name := "ext", secName := "", symBind := 1, symType := 0, value := 0, size := 0 }
  { eMachine := 62, textAlign := 16, dataAlign := if withData then 1 else 0, rodataAlign := 0, bssAlign := 0,
    expectedBssSize := 0, expectedTextBT := .leaf 0xc3 1, expectedTextLen := 1,
    expectedDataBT := .leaf 0 0, expectedDataLen := 0, expectedRodataBT := .leaf 0 0, expectedRodataLen := 0,
    globalSyms := if withUndef then [leafSym, undefSym] else [leafSym], verifiedFnSyms := [leafSym],
    textRelocs := [], dataRelocs := [], certifiedExports := [elfTestExport] }

private def checkElfTest (bytes : List UInt8) (spec : Elf64ObjSpec) : Bool :=
  checkElf64ObjBind posAdd3Src posAdd3Mir x64Abi (ByteTree.ofByteList bytes) bytes.length spec

/-- STV_HIDDEN needs both a leaf profile and an explicit opt-in; the expected byte is also pinned. -/
theorem elf_hidden_visibility_profile_gate :
    let bytes := elfTestBytes 2 false false
    checkElfTest bytes (elfTestSpec 2) = false ∧
    checkElfTest bytes { elfTestSpec 2 with allowHiddenVisibility := true } = false ∧
    checkElfTest bytes { elfTestSpec 2 with profile := .freestandingLeaf } = false ∧
    checkElfTest bytes { elfTestSpec 2 with profile := .freestandingLeaf, allowHiddenVisibility := true } = true ∧
    checkElfTest bytes { elfTestSpec 0 with profile := .freestandingLeaf, allowHiddenVisibility := true } = false := by
  decide +kernel

/-- The leaf opt-in covers defined globals, not uncommitted local symbols. -/
theorem elf_hidden_local_symbol_rejected :
    let defaultBytes := elfTestBytes 0 false false 0 false true
    let hiddenBytes := elfTestBytes 2 false false 0 false true
    (decodeElf64RelObj (ByteTree.ofByteList defaultBytes) defaultBytes.length true).isSome = true ∧
    (decodeElf64RelObj (ByteTree.ofByteList hiddenBytes) hiddenBytes.length true).isSome = false := by
  decide +kernel

/-- STV_INTERNAL, STV_PROTECTED and reserved bits fail even with the visibility opt-in. -/
theorem elf_internal_and_protected_visibility_rejected :
    checkElfTest (elfTestBytes 1 false false)
      { elfTestSpec 1 with profile := .freestandingLeaf, allowHiddenVisibility := true } = false ∧
    checkElfTest (elfTestBytes 3 false false)
      { elfTestSpec 3 with profile := .freestandingLeaf, allowHiddenVisibility := true } = false ∧
    checkElfTest (elfTestBytes 6 false false)
      { elfTestSpec 6 with profile := .freestandingLeaf, allowHiddenVisibility := true } = false := by
  decide +kernel

/-- The same exact symbol commitment is accepted by libRt and rejected for a freestanding leaf. -/
theorem elf_freestanding_undefined_external_rejected :
    let bytes := elfTestBytes 0 true false
    let spec := elfTestSpec 0 true false
    checkElfTest bytes spec = true ∧
    checkElfTest bytes { spec with profile := .freestandingLeaf } = false := by
  decide +kernel

/-- A freestanding leaf rejects even a zero-byte .data section. -/
theorem elf_freestanding_data_section_rejected :
    let bytes := elfTestBytes 0 false true
    let spec := elfTestSpec 0 false true
    checkElfTest bytes spec = true ∧
    checkElfTest bytes { spec with profile := .freestandingLeaf } = false := by
  decide +kernel

/-- The stack note flag is checked against actual bytes. -/
theorem elf_freestanding_executable_stack_rejected :
    let spec := { elfTestSpec with profile := .freestandingLeaf }
    checkElfTest (elfTestBytes 0 false false) spec = true ∧
    checkElfTest (elfTestBytes 0 false false 4) spec = false := by
  decide +kernel

/-- A nonempty .rela.text is permitted only when the leaf profile explicitly opts in. -/
theorem elf_freestanding_text_relocations_profile_gate :
    let bytes := elfTestBytes 0 false false 0 true
    let rela : Elf64RelaExpect :=
      { rOffset := 0, symName := "leaf", symSecName := ".text", symValue := 0,
        symType := 2, symBind := 1, rType := 2, rAddend := 0 }
    let base := { elfTestSpec with profile := .freestandingLeaf, expectedTextBT := .leaf 0xc3 8 }
    let spec := { base with expectedTextLen := 8, textRelocs := [rela] }
    checkElfTest bytes spec = false ∧ checkElfTest bytes { spec with allowTextRelocs := true } = true := by
  decide +kernel

private def elfTestSig : ExportAbiSig :=
  { cSym := "leaf", params := List.replicate 9 .i64, retTy := .i64,
    stackWords := 3, onErr := .signed (-1), isFreestanding := false }

/-- Nine integer args need three SysV slots, not the one slot used by AAPCS64. -/
theorem elf_export_abi_wrong_stack_words_rejected :
    checkExportSigs { elfTestSpec with exportSigs := [elfTestSig] } = true ∧
    checkExportSigs { elfTestSpec with exportSigs := [{ elfTestSig with stackWords := 1 }] } = false ∧
    checkExportSigs { elfTestSpec with eMachine := 183, exportSigs := [{ elfTestSig with stackWords := 1 }] } = true := by
  decide

/-- Independent argument banks can both spill at the 16-word limit. -/
theorem elf_export_abi_mixed_banks_and_arity :
    let sig := { elfTestSig with params := List.replicate 7 .i64 ++ List.replicate 9 .f32, stackWords := 2 }
    checkExportSigs { elfTestSpec with exportSigs := [sig] } = true ∧
    checkExportSigs { elfTestSpec with eMachine := 183, exportSigs := [{ sig with stackWords := 1 }] } = true ∧
    checkExportSigs { elfTestSpec with exportSigs := [{ sig with params := .i64 :: sig.params, stackWords := 3 }] } = false ∧
    checkExportSigs { elfTestSpec with exportSigs := [{ sig with params := [.void], stackWords := 0 }] } = false := by
  decide

/-- Each certified public name may be used only once, even after a different key is consumed. -/
theorem elf_export_abi_duplicate_or_unverified_name_rejected :
    let a := "abcdefghijklmnopqrstuvwxyz012345a"
    let b := "abcdefghijklmnopqrstuvwxyz012345b"
    let sigA := { elfTestSig with cSym := a }
    let sigB := { elfTestSig with cSym := b }
    let spec := { elfTestSpec with certifiedExports := [{ elfTestExport with cSym := a }, { elfTestExport with cSym := b }] }
    checkExportSigs { spec with exportSigs := [sigA, sigB] } = true ∧
    checkExportSigs { spec with exportSigs := [sigA, sigB, { sigA with onErr := .signed 0 }] } = false ∧
    checkExportSigs { spec with exportSigs := [{ sigA with cSym := "unverified" }] } = false := by
  decide

/-- The sentinel must match the return class, fit its width and obey the leaf zero-default policy. -/
theorem elf_export_abi_bad_sentinel_or_profile_rejected :
    let leafSpec := { elfTestSpec with profile := .freestandingLeaf }
    let leafSig := { elfTestSig with isFreestanding := true }
    checkExportSigs { elfTestSpec with exportSigs := [{ elfTestSig with onErr := .pointer 0 }] } = false ∧
    checkExportSigs { elfTestSpec with exportSigs := [{ elfTestSig with retTy := .i32, onErr := .signed 2147483648 }] } = false ∧
    checkExportSigs { elfTestSpec with exportSigs := [{ elfTestSig with retTy := .cstr, onErr := .pointer 0 }] } = false ∧
    checkExportSigs { leafSpec with exportSigs := [elfTestSig] } = false ∧
    checkExportSigs { leafSpec with exportSigs := [leafSig] } = false ∧
    checkExportSigs { leafSpec with exportSigs := [{ leafSig with onErr := .signed 0 }] } = true := by
  decide

/-- Non-null STB_LOCAL SHN_UNDEF symbols are rejected unconditionally (closing local-undef smuggling). -/
theorem elf_local_undef_symbol_rejected :
    let localU := elfTestBytes 0 false false 0 false false true
    (decodeElf64RelObj (ByteTree.ofByteList localU) localU.length false).isSome = false ∧
    checkElfTest localU elfTestSpec = false ∧
    checkElfTest localU { elfTestSpec with profile := .freestandingLeaf } = false := by
  decide +kernel

/-- Cross-module `checkElf64ObjBind` enforces exact `ExportAbiSig` parameter arity against AIR-H and MIR. -/
theorem elf_export_abi_arity_mismatch_rejected :
    let bytes := elfTestBytes 0 false false
    let sigOk : ExportAbiSig :=
      { cSym := "leaf", params := [.i64, .i64], retTy := .i64,
        stackWords := 0, onErr := .signed 0, isFreestanding := false }
    checkElfTest bytes { elfTestSpec with exportSigs := [sigOk] } = true ∧
    checkElfTest bytes { elfTestSpec with exportSigs := [elfTestSig] } = false := by
  decide +kernel

/-- Guarded `sync_memlim` prefixes must bind the guard global to the exact pages-cache global updated by `syncF`. -/
theorem wasm_sync_memlim_unrelated_guard_rejected :
    let g : GlobalRoleMap :=
      { gHp := 0, gMemlim := 1, gShSp := 2, gInited := 3, gOutLen := 4,
        gGcStress := 5, gGcStressCount := 6, gFp := 7, gInEntry := 8,
        gMemlim1 := 9, gMemlim8 := 10, gLeafErr := none, gPromoted := [] }
    let typesArr : Array WasmFuncType := #[{ params := [], rets := [] }]
    let funcTypesArr : Array Nat := #[0, 0]
    let core : List WasmInst :=
      [.memSize, .arithOp 0xad, .i64Const 16, .arithOp 0x86, .i64Const 4096, .arithOp 0x7d,
       .localTee 0, .globalGet 1, .arithOp 0x52, .ifOp (-64),
       .localGet 0, .globalSet 1,
       .globalGet 1, .i64Const 1, .arithOp 0x7d, .globalSet 9,
       .globalGet 1, .i64Const 2, .arithOp 0x7d, .globalSet 20,
       .globalGet 1, .i64Const 4, .arithOp 0x7d, .globalSet 21,
       .globalGet 1, .i64Const 8, .arithOp 0x7d, .globalSet 10,
       .globalGet 1, .i64Const 16, .arithOp 0x7d, .globalSet 22]
    let bodiesArr : Array (Option WasmFuncBody) := #[
      some { localTypes := [0x7e], insts := core ++ [.memSize, .globalSet 25, .endOp, .endOp] },
      some { localTypes := [0x7e], insts := core ++ [.endOp, .endOp] }
    ]
    let pfxOk : List WasmInst := [.memSize, .globalGet 25, .arithOp 0x47, .ifOp (-64), .call 0, .endOp]
    let pfxBad : List WasmInst := [.memSize, .globalGet 26, .arithOp 0x47, .ifOp (-64), .call 0, .endOp]
    stripSyncMemlimPrefix? pfxOk = some (some 25, 0, []) ∧
    stripSyncMemlimPrefix? pfxBad = some (some 26, 0, []) ∧
    checkSyncMemlimFn typesArr funcTypesArr bodiesArr g 0 (some 25) = true ∧
    checkSyncMemlimFn typesArr funcTypesArr bodiesArr g 0 (some 26) = false ∧
    checkSyncMemlimFn typesArr funcTypesArr bodiesArr g 1 (some 25) = false ∧
    checkSyncMemlimFn typesArr funcTypesArr bodiesArr g 1 none = true := by
  decide

/-- Panel B M2 negative: aliased width-limit globals (`gl2 = gl4 = gl16 = 20`) and `gpg` aliasing `gl2` are rejected! -/
theorem wasm_sync_memlim_aliased_limits_rejected :
    let g : GlobalRoleMap :=
      { gHp := 0, gMemlim := 4, gShSp := 3, gInited := 5, gLeafErr := some 16,
        gOutLen := 15, gGcStress := 6, gGcStressCount := 7, gPromoted := [] }
    let typesArr : Array WasmFuncType := #[{ params := [], rets := [] }]
    let funcTypesArr : Array Nat := #[0, 0]
    let mkBody (gl2 gl4 gl16 gpg : Nat) : Option WasmFuncBody :=
      some { localTypes := [0x7e], insts :=
        [.memSize, .arithOp 0xad, .i64Const 16, .arithOp 0x86, .i64Const 4096, .arithOp 0x7d,
         .localTee 0, .globalGet 4, .arithOp 0x52, .ifOp (-64),
         .localGet 0, .globalSet 4,
         .globalGet 4, .i64Const 1, .arithOp 0x7d, .globalSet 10,
         .globalGet 4, .i64Const 2, .arithOp 0x7d, .globalSet gl2,
         .globalGet 4, .i64Const 4, .arithOp 0x7d, .globalSet gl4,
         .globalGet 4, .i64Const 8, .arithOp 0x7d, .globalSet 13,
         .globalGet 4, .i64Const 16, .arithOp 0x7d, .globalSet gl16,
         .memSize, .globalSet gpg, .endOp, .endOp] }
    let bodiesArr : Array (Option WasmFuncBody) := #[mkBody 20 20 20 25, mkBody 20 21 22 20]
    let rolesRst : GlobalRoleMap := { posWasmRoles with gMemlim2 := some 11, gMemlim4 := some 12, gMemlim16 := some 14 }
    let mkReset (i : Nat) : Option WasmFuncBody :=
      some { localTypes := [], insts := [.i64Const 1183744, .globalSet 3, .i64Const 0, .globalSet 2,
        .i32Const 0, .globalSet 15, .i64Const 0, .globalSet i, .i32Const 0, .globalSet 8, .endOp] }
    let mkRestore (i : Nat) : Option WasmFuncBody :=
      some { localTypes := [0x7f], insts :=
        [.localGet 0, .globalSet 3, .localGet 1, .globalSet 2,
         .globalGet 2, .arithOp 0xa7, .localTee 6, .ifOp (-64),
         .localGet 6, .i32Const 8, .arithOp 0x6b, .localTee 6,
         .localGet 6, .memLoad 0x28 2 0, .i32Const 3, .arithOp 0x74, .arithOp 0x6b,
         .globalSet 15, .elseOp, .i32Const 0, .globalSet 15, .endOp,
         .i64Const 0, .globalSet i, .endOp] }
    let rTy : Array WasmFuncType := #[{ params := [0x7e, 0x7e, 0x7e, 0x7e, 0x7e, 0x7e], rets := [] }]
    checkSyncMemlimFn typesArr funcTypesArr bodiesArr g 0 (some 25) = false ∧
    checkSyncMemlimFn typesArr funcTypesArr bodiesArr g 1 (some 20) = false ∧
    checkResetStateFn #[⟨[], []⟩] #[0] #[mkReset 11] posAdd2Manifest rolesRst 0 = false ∧
    checkResetStateFn #[⟨[], []⟩] #[0] #[mkReset 12] posAdd2Manifest rolesRst 0 = false ∧
    checkResetStateFn #[⟨[], []⟩] #[0] #[mkReset 14] posAdd2Manifest rolesRst 0 = false ∧
    checkRestoreStateFn rTy #[0] #[mkRestore 11] posAdd2Manifest rolesRst 0 = false ∧
    checkRestoreStateFn rTy #[0] #[mkRestore 12] posAdd2Manifest rolesRst 0 = false ∧
    checkRestoreStateFn rTy #[0] #[mkRestore 14] posAdd2Manifest rolesRst 0 = false := by
  decide

/-- Panel B M1 & H3: Boolean `:on-error t` (`.trueVal`) is accepted on runtime exports (rejected freestanding),
    and `requireFullExportSigs := true` rejects stripped or incomplete `exportSigs`. -/
theorem elf_bool_on_error_true_and_full_sigs_gate :
    let boolSig : ExportAbiSig :=
      { cSym := elfTestSig.cSym, params := [.i64], retTy := .bool, stackWords := 0, onErr := .trueVal, isFreestanding := false }
    let leafSpec : Elf64ObjSpec := { elfTestSpec with profile := .freestandingLeaf }
    checkExportSigs { elfTestSpec with exportSigs := [boolSig], requireFullExportSigs := true } = true ∧
    checkExportSigs { leafSpec with exportSigs := [{ boolSig with isFreestanding := true }] } = false ∧
    checkExportSigs { elfTestSpec with exportSigs := [], requireFullExportSigs := true } = false := by
  decide

#print axioms wasm_sync_memlim_aliased_limits_rejected
#print axioms elf_bool_on_error_true_and_full_sigs_gate

#print axioms elf_hidden_visibility_profile_gate
#print axioms elf_hidden_local_symbol_rejected
#print axioms elf_internal_and_protected_visibility_rejected
#print axioms elf_freestanding_undefined_external_rejected
#print axioms elf_freestanding_data_section_rejected
#print axioms elf_freestanding_executable_stack_rejected
#print axioms elf_freestanding_text_relocations_profile_gate
#print axioms elf_export_abi_wrong_stack_words_rejected
#print axioms elf_export_abi_mixed_banks_and_arity
#print axioms elf_export_abi_duplicate_or_unverified_name_rejected
#print axioms elf_export_abi_bad_sentinel_or_profile_rejected
#print axioms elf_local_undef_symbol_rejected
#print axioms elf_export_abi_arity_mismatch_rejected
#print axioms wasm_sync_memlim_unrelated_guard_rejected

/-- Wave 2B Stage-2 wide-arity (`tcParamCount > 0`) positive acceptance (including calling frame with
    `clearTcArgc` before call and boundary `tcParamCount = 1024`) and 10 isolated soundness mutants:
    wrong TC slot, OOB TC slot, post-clear load, missing `clearTcArgc`, overlapping `.tcStore` at 512
    and partial overlap at 516 before `loadTcParam`, post-clear/post-call load (`mirPostCall`),
    `.callDirect` while `tcInfo` is still active (`mirCallBeforeClear`), short `paramRegs`, and
    isolated `checkMirFnAbi` rejection at `tcParamCount = 1025` (with `1024` accepted). -/
theorem stage2_wide_tc_param_positive_and_mutants :
    let opt8 : AirMod := { funcs := [
      { name := "id", params := [0], blks := [{ blkId := 0, params := [], insts := [], term := .ret [0] }] },
      { name := "w8", params := [0, 1, 2, 3, 4, 5, 6, 7], blks := [{
          blkId := 0, params := [], insts := [{ dst := 8, op := .bin .add 6 7 }], term := .ret [8] }] }] }
    let opt8Call : AirMod := { funcs := [
      { name := "id", params := [0], blks := [{ blkId := 0, params := [], insts := [], term := .ret [0] }] },
      { name := "w8", params := [0, 1, 2, 3, 4, 5, 6, 7], blks := [{
          blkId := 0, params := [],
          insts := [{ dst := 8, op := .call "id" [0] }, { dst := 9, op := .bin .add 6 7 }, { dst := 10, op := .bin .add 8 9 }],
          term := .ret [10] }] }] }
    let mirId : MirFn :=
      { name := "id", paramRegs := [7], frameBytes := 0, savedCalleeRegs := [],
        blks := [{ blkId := 0, paramRegs := [7], insts := [.movReg 0 7], term := .ret 0 }] }
    let mkW8 (pregs : List RegId) (tcCnt : Nat) (ins : List MirInst) : MirMod :=
      { funcs := [mirId,
          { name := "w8", paramRegs := pregs, frameBytes := 0, savedCalleeRegs := [],
            tcParamCount := tcCnt, blks := [{ blkId := 0, paramRegs := pregs, insts := ins, term := .ret 0 }] }] }
    let mkW8Call (ins : List MirInst) : MirMod :=
      { funcs := [mirId,
          { name := "w8", paramRegs := [7, 6, 2, 1, 8, 9], frameBytes := 0, savedCalleeRegs := [3],
            tcParamCount := 2, blks := [{ blkId := 0, paramRegs := [7, 6, 2, 1, 8, 9], insts := ins, term := .ret 0 }] }] }
    let mirOk := mkW8 [7, 6, 2, 1, 8, 9] 2 [.loadTcParam 0 0, .loadTcParam 10 1, .clearTcArgc, .aluBin .add 0 0 10 true]
    let mirCallOk := mkW8Call
      [.spill 0 3, .loadTcParam 3 0, .loadTcParam 10 1, .clearTcArgc, .spill 1 10,
       .callDirect "id" [7] 0, .reload 10 1, .aluBin .add 10 3 10 true, .aluBin .add 0 0 10 true, .reload 3 0]
    let mirPostCall := mkW8Call
      [.spill 0 3, .loadTcParam 3 0, .clearTcArgc,
       .callDirect "id" [7] 0, .loadTcParam 10 1, .aluBin .add 10 3 10 true, .aluBin .add 0 0 10 true, .reload 3 0]
    let mirCallBeforeClear := mkW8Call
      [.spill 0 3, .loadTcParam 3 0, .loadTcParam 10 1, .spill 1 10,
       .callDirect "id" [7] 0, .clearTcArgc, .reload 10 1, .aluBin .add 10 3 10 true, .aluBin .add 0 0 10 true, .reload 3 0]
    let mirWrongSlot := mkW8 [7, 6, 2, 1, 8, 9] 2 [.loadTcParam 0 0, .loadTcParam 10 0, .clearTcArgc, .aluBin .add 0 0 10 true]
    let mirOobSlot := mkW8 [7, 6, 2, 1, 8, 9] 2 [.loadTcParam 0 0, .loadTcParam 10 2, .clearTcArgc, .aluBin .add 0 0 10 true]
    let mirPostClear := mkW8 [7, 6, 2, 1, 8, 9] 2 [.loadTcParam 0 0, .clearTcArgc, .loadTcParam 10 1, .aluBin .add 0 0 10 true]
    let mirMissingClear := mkW8 [7, 6, 2, 1, 8, 9] 2 [.loadTcParam 0 0, .loadTcParam 10 1, .aluBin .add 0 0 10 true]
    let mirOverlapTcStore := mkW8 [7, 6, 2, 1, 8, 9] 2 [.tcStore 512 8 7, .loadTcParam 0 0, .loadTcParam 10 1, .clearTcArgc, .aluBin .add 0 0 10 true]
    let mirOverlapTcPartial := mkW8 [7, 6, 2, 1, 8, 9] 2 [.tcStore 516 8 7, .loadTcParam 0 0, .loadTcParam 10 1, .clearTcArgc, .aluBin .add 0 0 10 true]
    let mirShortRegs := mkW8 [7, 6, 2, 1, 8] 3 [.loadTcParam 0 1, .loadTcParam 10 2, .clearTcArgc, .aluBin .add 0 0 10 true]
    let mirCapOkFn : MirFn :=
      { name := "w1030", paramRegs := [7, 6, 2, 1, 8, 9], frameBytes := 0, savedCalleeRegs := [],
        tcParamCount := 1024, blks := [{ blkId := 0, paramRegs := [7, 6, 2, 1, 8, 9], insts := [.clearTcArgc], term := .ret 0 }] }
    let mirOobTcCountFn : MirFn := { mirCapOkFn with tcParamCount := 1025 }
    let optA10 : AirMod := { funcs := [{ name := "w10", params := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9], blks := [{
        blkId := 0, params := [], insts := [{ dst := 10, op := .bin .sub 8 9 }], term := .ret [10] }] }] }
    let mirA10Ok : MirMod :=
      { funcs := [
          { name := "w10", paramRegs := [0, 1, 2, 3, 4, 5, 6, 7], frameBytes := 0, savedCalleeRegs := [],
            tcParamCount := 2, blks := [
              { blkId := 0, paramRegs := [0, 1, 2, 3, 4, 5, 6, 7],
                insts := [.loadTcParam 8 0, .loadTcParam 9 1, .clearTcArgc, .aluBin .sub 0 8 9 false],
                term := .ret 0 }] }] }
    checkStage2Mod opt8 mirOk x64Abi {} = true ∧
    checkStage2Mod opt8Call mirCallOk x64Abi {} = true ∧
    checkStage2Mod optA10 mirA10Ok a64Abi {} = true ∧
    checkMirFnAbi x64Abi mirCapOkFn = true ∧
    checkStage2Mod opt8 mirWrongSlot x64Abi {} = false ∧
    checkStage2Mod opt8 mirOobSlot x64Abi {} = false ∧
    checkStage2Mod opt8 mirPostClear x64Abi {} = false ∧
    checkStage2Mod opt8 mirMissingClear x64Abi {} = false ∧
    checkStage2Mod opt8 mirOverlapTcStore x64Abi {} = false ∧
    checkStage2Mod opt8 mirOverlapTcPartial x64Abi {} = false ∧
    checkStage2Mod opt8Call mirPostCall x64Abi {} = false ∧
    checkStage2Mod opt8Call mirCallBeforeClear x64Abi {} = false ∧
    checkStage2Mod opt8 mirShortRegs x64Abi {} = false ∧
    checkMirFnAbi x64Abi mirOobTcCountFn = false := by
  decide

#print axioms stage2_wide_tc_param_positive_and_mutants

#print axioms closed_native_pipeline_refines
#print axioms closed_wasm_pipeline_refines
#print axioms m1_const_fold_bug_universal
#print axioms m2_shr_sign_bug_universal
#print axioms m3_bce_unsound_universal
#print axioms m4_tag_check_dropped_universal
#print axioms m5_cse_clobber_universal
#print axioms m6_fbip_alias_universal
#print axioms m10_wrong_branch_pol_universal
#print axioms m12b_direct_call_escape_universal
#print axioms m13_flag_clobber_universal
#print axioms m16_parcopy_swap_clobber_universal
#print axioms m19a_wasm_shr_sign_universal
#print axioms m25_wasm_export_ret0_universal
#print axioms lasterr_mode_a_rejects_unconditional
#print axioms lasterr_mode_b_rejects_wrong_ovf_addr
#print axioms lasterr_mode_c_rejects_dead_code_spoof
#print axioms lasterr_mode_c_hoisted_positive_and_mutants
#print axioms r4_br_excess_stack_rejected
#print axioms r4_seed_callee_zero_rejected
#print axioms r4_nonfixpoint_callee_loop_rejected
#print axioms r4_shsp_wraparound_rejected
#print axioms r5_direct_export_bypass_rejected
#print axioms r5_exit_code_scratch0_rejected
#print axioms r5_trap_msg_keyword_spoof_rejected
#print axioms r5_m14_raw_gc_slot_rejected
#print axioms r6_a64_tst_lo_rejected
#print axioms r6_compact_tc_init_exitcode_rejected
#print axioms r6_host_write_tamper_rejected
#print axioms r6_o2_box_saved_slot_clobber_rejected
#print axioms r6_ovf_msg_tamper_rejected
#print axioms r7_stack_check_clobbers_flags_and_reg
#print axioms r7_constsym_rejected
#print axioms r7_init_immutable_overlap_and_gap_rejected
#print axioms r7_writeall_fatalnl_erri64msg_tampers_rejected
#print axioms r7_wasm_decode_constexpr_and_sec9_rejected
#print axioms r8_pro_epi_mismatch_rejected
#print axioms r8_wasm_mem_limit_65536_enforced
#print axioms r9_simd_reserved_opcodes_rejected
#print axioms r9_a64_bl_missing_lr_save_rejected
#print axioms r9_inlined_leaf_return_and_kl_clobber_rejected
#print axioms r11_mir_dup_blkid_and_param_clobber_rejected
#print axioms inlined_leaf_strip_guards_pinned
#print axioms inlined_leaf_dropped_tee_stale_local_rejected
#print axioms inlined_leaf_hoisted_const_guards_pinned
#print axioms wasm_return_call_and_fatal_nl_guards_pinned
#print axioms wasm_validator_mem_table_export_guards_pinned
#print axioms wasm_validator_blocktype_and_select_pinned
#print axioms fx_worker_and_bypass_guards_pinned
#print axioms symTreeEqModBypass_linear_scaling_pinned
#print axioms gap3_checksubtag_positive_and_mutants
#print axioms gap4_clz_is_signflag_positive_and_mutants
#print axioms gap5_multibranch_cond_positive_and_mutants
#print axioms r4_m2_isSubtag_tvecLen_linear_scaling
#print axioms r4_m3_redundant_load_1024_scaling
#print axioms r5_m1_i64Clz_linear_scaling
#print axioms r5_m2_branch_vs_select_1024_scaling
#print axioms r6_m1_reordered_branch_vs_select_256_scaling
#print axioms r7_m1_shared_prefix_reversed_chain_128_scaling
#print axioms r7_m2_zext_wrapped_outer_select_128_scaling

end AlienTV
