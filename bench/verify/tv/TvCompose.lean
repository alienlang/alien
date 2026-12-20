/-
  TvCompose.lean -- End-to-End Transitive Refinement Composition (Source AIR-H -> Native MIR & Wasm32)

  Zero sorry, standard Lean axioms only (propext, Classical.choice, Quot.sound),
  zero native_decide, Init-only.

  Proves TRUE end-to-end transitive refinement (zero `.timeout => true` shortcuts,
  zero implication-only stubs):
  - `source_to_mir_sound`: `AirBehav srcMod` <-> `MirBehav abi mirMod` (`RefinesModH2Mir`).
  - `source_to_wasm_sound`: `AirBehav srcMod` <-> fresh-instance `WasmBehav bt len` (`WasmRefinesAirH`).
  - `source_to_wasm_export_refines`: per-export end-to-end source-to-Wasm32 refinement theorem.
-/

import TvSemantics
import TvStage1
import TvStage2
import TvWasmDecode
import TvStage3Wasm

namespace AlienTV

/-- Direct end-to-end refinement relation between Source AIR-H and Physical Native MIR,
    universal over ALL initial states `ast : AirState` (matching `WasmRefinesAirH`, Panel A M-2!). -/
def RefinesModH2Mir (srcMod : AirMod) (mirMod : MirMod) (abi : TargetAbi) : Prop :=
  ∀ ast fnName args tgtObs,
    (∃ f, findFn? srcMod fnName = some f) →
    ¬ AirBehavAt ast srcMod fnName args (.fin .ub) →
    MirBehavAt ast abi mirMod fnName args tgtObs →
    ∃ srcObs, AirBehavAt ast srcMod fnName args srcObs ∧ ObsRefines tgtObs srcObs

/-- Direct end-to-end unconditional, NON-VACUOUS certification between Source AIR-H and Wasm32 Binary
    (ZERO `WasmRuntimeSpec` premise, universal over ALL `ast : AirState`, binds Section 6 globals,
    verifies ALL user exports, wrapper helpers, stub bodies, and target-function refinement unconditionally!). -/
def WasmRefinesAirH (srcMod : AirMod) (bt : ByteTree) (len : Nat) (m : TvManifest) (g : GlobalRoleMap) : Prop :=
  validateWasmModuleFull bt len = true ∧
  ∃ idx,
    decodeWasmModuleOnce bt len = some idx ∧
    checkWasmLayoutDisjoint m.wasmLayout = true ∧
    checkWasmExportSchema idx m = true ∧
    checkAllUserExportsCertified idx m = true ∧
    (checkGlobalRoleMapInjective g idx.globals.length && checkGlobalRolesSection6 idx m.wasmLayout g) = true ∧
    checkWasmStaticState bt idx m.wasmLayout m.transcript m.immutableRanges = true ∧
    (∀ p, p ∈ m.stubRoles → checkStubBody bt idx.types.toArray idx.funcTypes.toArray (decodeAllWasmBodies bt idx.codes) idx.datas g m.wasmLayout p.1 p.2 = true) ∧
    (∀ fnName userIdx, (fnName, userIdx) ∈ m.userFnMap →
      ∀ ast args tgtObs,
        ¬ AirBehavAt ast srcMod fnName args (.fin .ub) →
        WasmBehavAt ast bt len userIdx args tgtObs m.stubRoles g.gShSp →
        ∃ srcObs, AirBehavAt ast srcMod fnName args srcObs ∧ ObsRefines tgtObs srcObs) ∧
    (∀ ce, ce ∈ m.certifiedExports →
      (checkWasmExportWrapper bt idx.types.toArray idx.funcTypes.toArray (decodeAllWasmBodies bt idx.codes) idx.datas m g
         (TvStrMap.ofList m.userFnMap) (buildWasmToAirMap m.userFnMap) ce = true ∧
       ∃ userIdx, (ce.2.2, userIdx) ∈ m.userFnMap ∧
         ∀ ast args tgtObs,
           ¬ AirBehavAt ast srcMod ce.2.2 args (.fin .ub) →
           WasmBehavAt ast bt len userIdx args tgtObs m.stubRoles g.gShSp →
           ∃ srcObs, AirBehavAt ast srcMod ce.2.2 args srcObs ∧ ObsRefines tgtObs srcObs) ∨
      (∃ body kl? innerInsts ar,
         ((decodeAllWasmBodies bt idx.codes)[ce.2.1]?).join = some body ∧
         stripNoEhInlinedLeafBody? g ar body.insts = some (kl?, innerInsts) ∧
         checkInlinedLeafPureSingleExit 1 innerInsts = true ∧
         ∀ ast args initKl tgtObs,
           args.length = ar →
           (∀ v, v ∈ args → tvAnd64 v 7 = 0) →
           ¬ AirBehavAt ast srcMod ce.2.2 args (.fin .ub) →
           WasmInlinedBehavAt ast bt len innerInsts body.localTypes.length kl? initKl args tgtObs m.stubRoles g.gShSp →
           ∃ srcObs, AirBehavAt ast srcMod ce.2.2 args srcObs ∧ ObsRefines tgtObs srcObs))

/-- End-to-End Native Translation Validation Theorem (`Source AIR-H -> Opt AIR-L -> Physical MIR`). -/
theorem source_to_mir_sound
    (srcMod optMod : AirMod) (mirMod : MirMod) (abi : TargetAbi)
    (w1 : Stage1Witness) (w2 : Stage2Witness)
    (h1 : checkStage1Mod srcMod optMod w1 = true)
    (h2 : checkStage2Mod optMod mirMod abi w2 = true) :
    RefinesModH2Mir srcMod mirMod abi := by
  intro ast fnName args tgtObs hsrc hNotUb hTgt
  have heq : ∀ o, (∃ f1, evalAirFn srcMod fnName args ast f1 = .done o) ↔
                  (∃ f2, evalMirFnSt abi mirMod fnName args ast f2 = .done o) := fun o =>
    (checkStage1Mod_eval_eq srcMod optMod w1 h1 fnName args ast o hsrc).trans
    (checkStage2Mod_eval_eq optMod mirMod abi w2 h2 fnName args ast o)
  refine ⟨tgtObs, ?_, ?_⟩
  · cases tgtObs with
    | fin o => exact (heq o).mpr hTgt
    | diverge =>
        intro f1
        cases hr : evalAirFn srcMod fnName args ast f1 with
        | timeout => rfl
        | done o =>
            obtain ⟨f2, hf2⟩ := (heq o).mp ⟨f1, hr⟩
            have := hTgt f2; rw [hf2] at this; contradiction
  · cases tgtObs with
    | diverge => trivial
    | fin o =>
        cases o with
        | ub => exact absurd ((heq .ub).mpr hTgt) hNotUb
        | ret _ _ => exact ⟨rfl, rfl⟩
        | trap _ _ => exact ⟨rfl, rfl⟩

/-- Unconditional End-to-End Wasm32 Translation Validation Theorem (`Source AIR-H -> Opt AIR-L -> Wasm32 Binary`,
    ZERO `WasmRuntimeSpec` premise!). -/
theorem source_to_wasm_sound
    (srcMod optMod : AirMod) (bt : ByteTree) (len : Nat) (m : TvManifest) (g : GlobalRoleMap)
    (w1 : Stage1Witness) (w3 : Stage3Witness)
    (hValid : validateWasmModuleFull bt len = true)
    (h1 : checkStage1Mod srcMod optMod w1 = true)
    (h3 : checkWasmMod optMod bt len m g w3 = true) :
    WasmRefinesAirH srcMod bt len m g := by
  have hCert3 := checkWasmMod_sound optMod bt len m g w3 hValid h3
  obtain ⟨hVal, idx, hDec, hLay, hExp, hAllUsr, hGlob, hStat, hStubs, hUserL, hWrapL⟩ := hCert3
  have liftRef : ∀ fnName fidx ast args tgtObs,
      (¬ AirBehavAt ast optMod fnName args (.fin .ub) →
        WasmBehavAt ast bt len fidx args tgtObs m.stubRoles g.gShSp →
        ∃ midObs, AirBehavAt ast optMod fnName args midObs ∧ ObsRefines tgtObs midObs) →
      ¬ AirBehavAt ast srcMod fnName args (.fin .ub) →
      WasmBehavAt ast bt len fidx args tgtObs m.stubRoles g.gShSp →
      ∃ srcObs, AirBehavAt ast srcMod fnName args srcObs ∧ ObsRefines tgtObs srcObs := by
    intro fnName fidx ast args tgtObs hL hNotUbH hTgt
    have hsrc : ∃ f, findFn? srcMod fnName = some f := by
      cases hf : findFn? srcMod fnName with
      | some f => exact ⟨f, rfl⟩
      | none => exact absurd ⟨0, by simp [evalAirFn, hf]⟩ hNotUbH
    have heq1 : ∀ o, (∃ f1, evalAirFn srcMod fnName args ast f1 = .done o) ↔
                     (∃ f2, evalAirFn optMod fnName args ast f2 = .done o) := fun o =>
      checkStage1Mod_eval_eq srcMod optMod w1 h1 fnName args ast o hsrc
    have hNotUbL : ¬ AirBehavAt ast optMod fnName args (.fin .ub) := fun hub => hNotUbH ((heq1 .ub).mpr hub)
    obtain ⟨midObs, hMid, hObs⟩ := hL hNotUbL hTgt
    refine ⟨midObs, ?_, hObs⟩
    cases midObs with
    | fin o => exact (heq1 o).mpr hMid
    | diverge =>
        intro f1
        cases hr : evalAirFn srcMod fnName args ast f1 with
        | timeout => rfl
        | done o =>
            obtain ⟨f2, hf2⟩ := (heq1 o).mp ⟨f1, hr⟩
            have := hMid f2; rw [hf2] at this; contradiction
  refine ⟨hVal, idx, hDec, hLay, hExp, hAllUsr, hGlob, hStat, hStubs, ?_, ?_⟩
  · intro fnName userIdx hmem ast args tgtObs hNotUbH hTgt
    exact liftRef fnName userIdx ast args tgtObs (hUserL fnName userIdx hmem ast args tgtObs) hNotUbH hTgt
  · intro ce hce
    rcases hWrapL ce hce with ⟨hW, userIdx, hmu, hRef⟩ | ⟨body, kl?, innerInsts, ar, hbod, hStr, hPure, hInlRef⟩
    · exact Or.inl ⟨hW, userIdx, hmu, fun ast args tgtObs hNotUbH hTgt =>
        liftRef ce.2.2 userIdx ast args tgtObs (hRef ast args tgtObs) hNotUbH hTgt⟩
    · refine Or.inr ⟨body, kl?, innerInsts, ar, hbod, hStr, hPure, ?_⟩
      intro ast args initKl tgtObs hAr hLow3 hNotUbH hTgt
      have hsrc : ∃ f, findFn? srcMod ce.2.2 = some f := by
        cases hf : findFn? srcMod ce.2.2 with
        | some f => exact ⟨f, rfl⟩
        | none => exact absurd ⟨0, by simp [evalAirFn, hf]⟩ hNotUbH
      have heq1 : ∀ o, (∃ f1, evalAirFn srcMod ce.2.2 args ast f1 = .done o) ↔
                       (∃ f2, evalAirFn optMod ce.2.2 args ast f2 = .done o) := fun o =>
        checkStage1Mod_eval_eq srcMod optMod w1 h1 ce.2.2 args ast o hsrc
      have hNotUbL : ¬ AirBehavAt ast optMod ce.2.2 args (.fin .ub) := fun hub => hNotUbH ((heq1 .ub).mpr hub)
      obtain ⟨midObs, hMid, hObs⟩ := hInlRef ast args initKl tgtObs hAr hLow3 hNotUbL hTgt
      refine ⟨midObs, ?_, hObs⟩
      cases midObs with
      | fin o => exact (heq1 o).mpr hMid
      | diverge =>
          intro f1
          cases hr : evalAirFn srcMod ce.2.2 args ast f1 with
          | timeout => rfl
          | done o =>
              obtain ⟨f2, hf2⟩ := (heq1 o).mp ⟨f1, hr⟩
              have := hMid f2; rw [hf2] at this; contradiction

/-- Per-export end-to-end corollary directly invoked by per-compile Wasm32 certificates (ZERO `WasmRuntimeSpec`!). -/
theorem source_to_wasm_export_refines
    (srcMod optMod : AirMod) (bt : ByteTree) (len : Nat) (m : TvManifest) (g : GlobalRoleMap)
    (w1 : Stage1Witness) (w3 : Stage3Witness)
    (hValid : validateWasmModuleFull bt len = true)
    (h1 : checkStage1Mod srcMod optMod w1 = true)
    (h3 : checkWasmMod optMod bt len m g w3 = true)
    (ce : String × Nat × String) (hce : ce ∈ m.certifiedExports) :
    ∃ idx,
      decodeWasmModuleOnce bt len = some idx ∧
      ((∃ userIdx,
          (ce.2.2, userIdx) ∈ m.userFnMap ∧
          checkWasmExportWrapper bt idx.types.toArray idx.funcTypes.toArray (decodeAllWasmBodies bt idx.codes) idx.datas m g
            (TvStrMap.ofList m.userFnMap) (buildWasmToAirMap m.userFnMap) ce = true ∧
          (∀ ast args tgtObs,
            ¬ AirBehavAt ast srcMod ce.2.2 args (.fin .ub) →
            WasmBehavAt ast bt len userIdx args tgtObs m.stubRoles g.gShSp →
            ∃ srcObs, AirBehavAt ast srcMod ce.2.2 args srcObs ∧ ObsRefines tgtObs srcObs)) ∨
       (∃ body kl? innerInsts ar,
          ((decodeAllWasmBodies bt idx.codes)[ce.2.1]?).join = some body ∧
          stripNoEhInlinedLeafBody? g ar body.insts = some (kl?, innerInsts) ∧
          checkInlinedLeafPureSingleExit 1 innerInsts = true ∧
          (∀ ast args initKl tgtObs,
            args.length = ar →
            (∀ v, v ∈ args → tvAnd64 v 7 = 0) →
            ¬ AirBehavAt ast srcMod ce.2.2 args (.fin .ub) →
            WasmInlinedBehavAt ast bt len innerInsts body.localTypes.length kl? initKl args tgtObs m.stubRoles g.gShSp →
            ∃ srcObs, AirBehavAt ast srcMod ce.2.2 args srcObs ∧ ObsRefines tgtObs srcObs))) := by
  obtain ⟨_, idx, hDec, _, _, _, _, _, _, _, hWrap⟩ :=
    source_to_wasm_sound srcMod optMod bt len m g w1 w3 hValid h1 h3
  rcases hWrap ce hce with ⟨hW, userIdx, hmu, hRef⟩ | hInl
  · exact ⟨idx, hDec, Or.inl ⟨userIdx, hmu, hW, hRef⟩⟩
  · exact ⟨idx, hDec, Or.inr hInl⟩

#print axioms source_to_mir_sound
#print axioms source_to_wasm_sound
#print axioms source_to_wasm_export_refines

end AlienTV
