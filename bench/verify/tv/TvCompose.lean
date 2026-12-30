-- @alien-proof: design-model-only
-- This file does not detect regressions in shipped .aln code.
-- Tests under tests/tv/ run its definitions on real compiler output. That is a separate check, not one made here.
/-
  TvCompose.lean -- End-to-End Transitive Refinement Composition (Source AIR-H -> Native MIR & Wasm32)

  Zero sorry, standard Lean axioms only (propext, Classical.choice, Quot.sound),
  zero native_decide, Init-only.

  Proves TRUE end-to-end transitive refinement (zero `.timeout => true` shortcuts,
  zero implication-only stubs):
  - `source_to_mir_sound`: `AirBehav srcMod` <-> `MirBehav abi mirMod` (`RefinesModH2Mir`).
  - `source_to_wasm_sound`: `AirBehav srcMod` <-> fresh-instance `WasmBehav bt len` (`WasmRefinesAirH`).
  - `source_to_wasm_export_refines`: per-export end-to-end source-to-Wasm32 refinement theorem.
  - `source_to_mir_elf_committed_sound`: `AirBehav srcMod` <-> `MirBehav abi mirMod` + ELF64 `ET_REL` `.o` commitment (`MirRefinesAirH_ElfCommitted`).
-/

import TvSemantics
import TvStage1
import TvStage2
import TvWasmDecode
import TvStage3Wasm
import TvElfObj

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

/-- A diverging run transports back along `done`-equivalent fuel-indexed evaluators. -/
private theorem diverge_of_done_iff {E1 E2 : Nat -> EvalRes}
    (heq : forall o, (exists f, E1 f = .done o) <-> exists f, E2 f = .done o) (h : forall f, E2 f = .timeout) :
    forall f, E1 f = .timeout := by
  intro f1; cases hr : E1 f1 with
  | timeout => rfl
  | done o => cases (heq o).mp (Exists.intro f1 hr) with | intro f2 hf2 => cases hf2.symm.trans (h f2)

/-- Every target observation other than `.fin .ub` refines itself. -/
private theorem obsRefines_self (obs : ExtObs) (h : Ne obs (.fin .ub)) : ObsRefines obs obs := by
  cases obs with
  | diverge => trivial
  | fin o => cases o with
    | ub => exact absurd rfl h
    | ret _ _ => exact And.intro rfl rfl
    | trap _ _ => exact And.intro rfl rfl

/-- A source run that is not `ub` names an existing function. -/
private theorem findFn_of_not_ub {ast : AirState} {mod : AirMod} {fn : String} {args : List Int64}
    (h : Not (AirBehavAt ast mod fn args (.fin .ub))) : exists f, findFn? mod fn = some f := by
  cases hf : findFn? mod fn with
  | some f => exact Exists.intro f rfl
  | none => exact absurd (Exists.intro 0 (by simp [evalAirFn, hf])) h

/-- End-to-End Native Translation Validation Theorem (`Source AIR-H -> Opt AIR-L -> Physical MIR`). -/
theorem source_to_mir_sound (srcMod optMod : AirMod) (mirMod : MirMod) (abi : TargetAbi)
    (w1 : Stage1Witness) (w2 : Stage2Witness) (h1 : checkStage1Mod srcMod optMod w1 = true)
    (h2 : checkStage2Mod optMod mirMod abi w2 = true) : RefinesModH2Mir srcMod mirMod abi := by
  intro ast fnName args tgtObs hsrc hNotUb hTgt
  have heq : forall o, (exists f1, evalAirFn srcMod fnName args ast f1 = .done o) <->
      (exists f2, evalMirFnSt abi mirMod fnName args ast f2 = .done o) := fun o =>
    (checkStage1Mod_eval_eq srcMod optMod w1 h1 fnName args ast o hsrc).trans
      (checkStage2Mod_eval_eq optMod mirMod abi w2 h2 fnName args ast o)
  refine Exists.intro tgtObs (And.intro ?_ (obsRefines_self tgtObs fun hu => ?_))
  . cases tgtObs with
    | fin o => exact (heq o).mpr hTgt
    | diverge => exact diverge_of_done_iff heq hTgt
  subst hu; exact hNotUb ((heq .ub).mpr hTgt)

/-- Unconditional End-to-End Wasm32 Translation Validation Theorem (`Source AIR-H -> Opt AIR-L -> Wasm32 Binary`,
    ZERO `WasmRuntimeSpec` premise!). Stage 1 may pass either the strict checker, which needs every source
    function to survive, or the call-closed subset checker, which allows dead inlined helpers to be pruned.
    The conclusion is the same either way, because `WasmRefinesAirH` only claims `userFnMap` and
    `certifiedExports` functions, and `checkWasmMod_sound` proves every one of those survives in `optMod`. -/
theorem source_to_wasm_sound (srcMod optMod : AirMod) (bt : ByteTree) (len : Nat) (m : TvManifest) (g : GlobalRoleMap)
    (w1 : Stage1Witness) (w3 : Stage3Witness) (hValid : validateWasmModuleFull bt len = true)
    (h1 : (checkStage1Mod srcMod optMod w1 || checkStage1ModSubset srcMod optMod w1) = true)
    (h3 : checkWasmMod optMod bt len m g w3 = true) :
    WasmRefinesAirH srcMod bt len m g := by
  have hCert3 := checkWasmMod_sound optMod bt len m g w3 hValid h3
  obtain ⟨hVal, idx, hDec, hLay, hExp, hAllUsr, hGlob, hStat, hStubs, hUserIn, hCeIn, hUserL, hWrapL⟩ := hCert3
  have liftRef : forall fnName, (exists f, findFn? optMod fnName = some f) ->
      forall ast args (tgtObs : ExtObs), Not (AirBehavAt ast srcMod fnName args (.fin .ub)) ->
      (Not (AirBehavAt ast optMod fnName args (.fin .ub)) ->
        exists midObs, AirBehavAt ast optMod fnName args midObs /\ ObsRefines tgtObs midObs) ->
      exists srcObs, AirBehavAt ast srcMod fnName args srcObs /\ ObsRefines tgtObs srcObs := by
    intro fnName hopt ast args tgtObs hNotUbH hL
    have heq1 : forall o, (exists f1, evalAirFn srcMod fnName args ast f1 = .done o) <->
        (exists f2, evalAirFn optMod fnName args ast f2 = .done o) := by
      intro o
      have h1' := h1; simp only [Bool.or_eq_true] at h1'
      rcases h1' with hs | hs
      . exact checkStage1Mod_eval_eq srcMod optMod w1 hs fnName args ast o (findFn_of_not_ub hNotUbH)
      . exact checkStage1ModSubset_eval_eq srcMod optMod w1 hs fnName args ast o
          (findFn_of_not_ub hNotUbH) hopt
    cases hL (fun hub => hNotUbH ((heq1 .ub).mpr hub)) with | intro midObs hm => ?_
    refine Exists.intro midObs (And.intro ?_ hm.2)
    cases midObs with
    | fin o => exact (heq1 o).mpr hm.1
    | diverge => exact diverge_of_done_iff heq1 hm.1
  refine ⟨hVal, idx, hDec, hLay, hExp, hAllUsr, hGlob, hStat, hStubs, ?_, ?_⟩
  . intro fnName userIdx hmem ast args tgtObs hNotUbH hTgt
    exact liftRef fnName (hUserIn fnName userIdx hmem) ast args tgtObs hNotUbH
      fun h => hUserL fnName userIdx hmem ast args tgtObs h hTgt
  . intro ce hce
    rcases hWrapL ce hce with ⟨hW, userIdx, hmu, hRef⟩ | ⟨body, kl?, innerInsts, ar, hbod, hStr, hPure, hInlRef⟩
    . exact Or.inl (And.intro hW (Exists.intro userIdx (And.intro hmu fun ast args tgtObs hNotUbH hTgt =>
        liftRef ce.2.2 (hCeIn ce hce) ast args tgtObs hNotUbH fun h => hRef ast args tgtObs h hTgt)))
    · refine Or.inr ⟨body, kl?, innerInsts, ar, hbod, hStr, hPure, ?_⟩
      intro ast args initKl tgtObs hAr hLow3 hNotUbH hTgt
      exact liftRef ce.2.2 (hCeIn ce hce) ast args tgtObs hNotUbH
        fun h => hInlRef ast args initKl tgtObs hAr hLow3 h hTgt

/-- Per-export end-to-end corollary directly invoked by per-compile Wasm32 certificates (ZERO `WasmRuntimeSpec`!). -/
theorem source_to_wasm_export_refines
    (srcMod optMod : AirMod) (bt : ByteTree) (len : Nat) (m : TvManifest) (g : GlobalRoleMap)
    (w1 : Stage1Witness) (w3 : Stage3Witness) (hValid : validateWasmModuleFull bt len = true)
    (h1 : (checkStage1Mod srcMod optMod w1 || checkStage1ModSubset srcMod optMod w1) = true)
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

/-- Combined Native MIR Semantic Refinement and ELF64 `ET_REL` `.o` Cryptographic Commitment:
    - Lean 4.36.0 proves: (1) Source AIR-H <-> Shaken AIR-L semantic equivalence (`checkStage1ModSubset`),
      (2) Shaken AIR-L <-> Physical Native MIR semantic equivalence (`checkStage2Mod` -> `MirBehavAt`), and
      (3) exact ELF64 `ET_REL` structural, policy, section-byte, symbol, and relocation commitment (`checkElf64ObjBind`),
      including optional ABI signature commitments and the selected ELF object profile.
    - Trust boundary: machine-code correspondence between `mirMod` and `spec.expectedTextBT`/`.data`/`.rodata`/
      export stubs is independently verified by the TCB binary binder (`tv_elf_obj_bind.aln` + `tv_elf_obj_arch.aln`
      + GNU binutils / AArch64 word verifier) prior to constructing `spec`. -/
def MirRefinesAirH_ElfCommitted (srcMod : AirMod) (mirMod : MirMod) (abi : TargetAbi)
    (bt : ByteTree) (len : Nat) (spec : Elf64ObjSpec) : Prop :=
  checkElf64ObjBind srcMod mirMod abi bt len spec = true ∧
  (∃ dec, decodeElf64RelObj bt len spec.hiddenVisibilityAllowed = some dec ∧ dec.eMachine = spec.eMachine ∧
    (spec.profile = .freestandingLeaf → dec.FreestandingLeaf spec.allowTextRelocs)) ∧
  (∀ ast fnName args tgtObs,
    (∃ fH, findFn? srcMod fnName = some fH) →
    (∃ fM, findMirFn? mirMod fnName = some fM) →
    ¬ AirBehavAt ast srcMod fnName args (.fin .ub) →
    MirBehavAt ast abi mirMod fnName args tgtObs →
    ∃ srcObs, AirBehavAt ast srcMod fnName args srcObs ∧ ObsRefines tgtObs srcObs) ∧
  (∀ ce, ce ∈ spec.certifiedExports →
    (∃ fH, findFn? srcMod ce.airFn = some fH) ∧
    (∃ fM, findMirFn? mirMod ce.airFn = some fM) ∧
    (∀ ast args tgtObs,
      ¬ AirBehavAt ast srcMod ce.airFn args (.fin .ub) →
      MirBehavAt ast abi mirMod ce.airFn args tgtObs →
      ∃ srcObs, AirBehavAt ast srcMod ce.airFn args srcObs ∧ ObsRefines tgtObs srcObs)) ∧
  ExportSigsValid spec

/-- A committed ABI signature names an export whose AIR-H and MIR arities match the signature and whose
    MIR behavior refines its AIR-H function. ABI types and sentinels remain validated metadata, not a Lean proof
    of the machine-code calling sequence (which is checked by the TCB native binder). -/
theorem MirRefinesAirH_ElfCommitted.export_abi
    {srcMod : AirMod} {mirMod : MirMod} {abi : TargetAbi}
    {bt : ByteTree} {len : Nat} {spec : Elf64ObjSpec}
    (h : MirRefinesAirH_ElfCommitted srcMod mirMod abi bt len spec)
    (sig : ExportAbiSig) (hSig : sig ∈ spec.exportSigs) :
    sig.ValidFor spec.eMachine spec.profile ∧
    ∃ ce ∈ spec.certifiedExports, ce.cSym = sig.cSym ∧
      (∃ fH ∈ srcMod.funcs, fH.name = ce.airFn ∧ fH.params.length = sig.params.length) ∧
      (∃ fM ∈ mirMod.funcs, fM.name = ce.airFn ∧ fM.arity = sig.params.length) ∧
      ∀ ast args tgtObs,
        ¬ AirBehavAt ast srcMod ce.airFn args (.fin .ub) →
        MirBehavAt ast abi mirMod ce.airFn args tgtObs →
        ∃ srcObs, AirBehavAt ast srcMod ce.airFn args srcObs ∧ ObsRefines tgtObs srcObs := by
  obtain ⟨hObj, _, _, hExports, hSigs⟩ := h
  obtain ⟨hValid, _, _, _⟩ := hSigs.2.2 sig hSig
  obtain ⟨ce, hCe, hName, hAirAr, hMirAr⟩ :=
    checkElf64ObjBind_export_sig_arity srcMod mirMod abi bt len spec hObj sig hSig
  exact ⟨hValid, ce, hCe, hName, hAirAr, hMirAr, (hExports ce hCe).2.2⟩

/-- Extract the section, undefined-symbol, relocation and NX facts for a committed leaf. -/
theorem MirRefinesAirH_ElfCommitted.freestanding_leaf
    {srcMod : AirMod} {mirMod : MirMod} {abi : TargetAbi}
    {bt : ByteTree} {len : Nat} {spec : Elf64ObjSpec}
    (h : MirRefinesAirH_ElfCommitted srcMod mirMod abi bt len spec)
    (hLeaf : spec.profile = .freestandingLeaf) :
    ∃ dec, decodeElf64RelObj bt len spec.hiddenVisibilityAllowed = some dec ∧
      dec.eMachine = spec.eMachine ∧ dec.FreestandingLeaf spec.allowTextRelocs := by
  obtain ⟨dec, hDec, hMachine, hProfile⟩ := h.2.1
  exact ⟨dec, hDec, hMachine, hProfile hLeaf⟩

private theorem checkModMirRefinesFast_findMir_imp_findAir
    (optMod : AirMod) (abi : TargetAbi) (fnMapL : TvStrMap AirFn) (witMap : TvStrMap Stage2FnWitness)
    (fsL : List AirFn) (fsM : List MirFn) (nm : String)
    (h : checkModMirRefinesFast optMod abi fnMapL witMap fsL fsM = true) :
    (∃ fM, fsM.find? (fun f => f.name == nm) = some fM) →
    ∃ fL, fsL.find? (fun f => f.name == nm) = some fL := by
  induction fsL generalizing fsM with
  | nil =>
      cases fsM with
      | nil => intro ⟨_, hf⟩; simp at hf
      | cons _ _ => simp [checkModMirRefinesFast] at h
  | cons fL rL ih =>
      cases fsM with
      | nil => simp [checkModMirRefinesFast] at h
      | cons fM rM =>
          simp only [checkModMirRefinesFast, Bool.and_eq_true] at h
          have hnm : fL.name = fM.name := by
            have hf := h.1; simp only [checkMirFnRefinesFast, Bool.and_eq_true, beq_iff_eq] at hf
            exact hf.1.1.1.1.1.1.1
          intro ⟨g, hg⟩
          simp only [List.find?_cons] at hg |-; cases heq : (fM.name == nm) with
          | true =>
              have heqL : (fL.name == nm) = true := by rw [hnm]; exact heq
              exact ⟨fL, by simp [heqL]⟩
          | false =>
              simp only [heq] at hg; have heqL : (fL.name == nm) = false := by rw [hnm]; exact heq
              simp only [heqL]
              exact ih rM h.2 ⟨g, hg⟩
private theorem checkStage2Mod_findMir_imp_findAir
    (optMod : AirMod) (mirMod : MirMod) (abi : TargetAbi) (w2 : Stage2Witness) (nm : String)
    (h2 : checkStage2Mod optMod mirMod abi w2 = true) (hM : exists fM, findMirFn? mirMod nm = some fM) :
    ∃ fL, findFn? optMod nm = some fL := by
  simp only [checkStage2Mod, Bool.and_eq_true] at h2
  exact checkModMirRefinesFast_findMir_imp_findAir optMod abi _ _ optMod.funcs mirMod.funcs nm h2.2 hM

/-- Composed ELF64 `.o` Translation Validation Theorem:
    proves Source AIR-H -> Shaken AIR-L -> Physical MIR semantic refinement together with
    strict ELF64 `ET_REL` structural and byte-level commitment (`checkElf64ObjBind`). -/
theorem source_to_mir_elf_committed_sound (srcMod optMod : AirMod) (mirMod : MirMod) (abi : TargetAbi)
    (bt : ByteTree) (len : Nat) (spec : Elf64ObjSpec) (w1 : Stage1Witness) (w2 : Stage2Witness)
    (h1 : checkStage1ModSubset srcMod optMod w1 = true) (h2 : checkStage2Mod optMod mirMod abi w2 = true)
    (hObj : checkElf64ObjBind srcMod mirMod abi bt len spec = true) :
    MirRefinesAirH_ElfCommitted srcMod mirMod abi bt len spec := by
  have hRefFn : forall ast fnName args tgtObs, (exists fH, findFn? srcMod fnName = some fH) ->
      (exists fM, findMirFn? mirMod fnName = some fM) -> Not (AirBehavAt ast srcMod fnName args (.fin .ub)) ->
      MirBehavAt ast abi mirMod fnName args tgtObs ->
      exists srcObs, AirBehavAt ast srcMod fnName args srcObs /\ ObsRefines tgtObs srcObs := by
    intro ast fnName args tgtObs hsrc hmir hNotUb hTgt
    have hopt := checkStage2Mod_findMir_imp_findAir optMod mirMod abi w2 fnName h2 hmir
    have heq : forall o, (exists f1, evalAirFn srcMod fnName args ast f1 = .done o) <->
        (exists f2, evalMirFnSt abi mirMod fnName args ast f2 = .done o) := fun o =>
      (checkStage1ModSubset_eval_eq srcMod optMod w1 h1 fnName args ast o hsrc hopt).trans
        (checkStage2Mod_eval_eq optMod mirMod abi w2 h2 fnName args ast o)
    refine Exists.intro tgtObs (And.intro ?_ (obsRefines_self tgtObs fun hu => ?_))
    . cases tgtObs with
      | fin o => exact (heq o).mpr hTgt
      | diverge => exact diverge_of_done_iff heq hTgt
    subst hu; exact hNotUb ((heq .ub).mpr hTgt)
  obtain ⟨hSigs, hDecode⟩ := checkElf64ObjSpec_sound abi bt len spec (Bool.and_eq_true_iff.mp hObj).1
  refine ⟨hObj, hDecode, hRefFn, ?_, hSigs⟩
  intro ce hce
  obtain ⟨hsrc, hmir⟩ := checkElf64ObjBind_export_in_mods srcMod mirMod abi bt len spec hObj ce hce
  exact ⟨hsrc, hmir, fun ast args tgtObs hNotUb hTgt => hRefFn ast ce.airFn args tgtObs hsrc hmir hNotUb hTgt⟩

#print axioms source_to_mir_sound
#print axioms source_to_wasm_sound
#print axioms source_to_wasm_export_refines
#print axioms MirRefinesAirH_ElfCommitted.export_abi
#print axioms MirRefinesAirH_ElfCommitted.freestanding_leaf
#print axioms source_to_mir_elf_committed_sound

end AlienTV
