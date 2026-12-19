/-
  TvStage1.lean -- Verified Stage 1 Translation Validation Checker (AIR-H -> AIR-L)

  Zero sorry, standard Lean axioms only (propext, Classical.choice, Quot.sound),
  zero native_decide, Init-only.

  Verifies AIR-H -> AIR-L lowering & optimization (`-O1` / `-O2`) via full
  cutpoint-based acyclic CFG symbolic decision-tree simulation (`SymTree`):
  - Multi-block dominator-tree SSA (`jmp` and `br` edge args),
  - Exact `h.check` -> `ite ((v &&& 7) == tag) cont (.trap .tagFail)` expansion,
  - Exact `h.str.byte` negative-index normalizing lowering,
  - Low-3-zero branch-fact algebra (`(x >>> 3) * (c <<< 3) = x * c`),
  - Witness-guided non-recursive function inlining (`bindSymTree`),
  - CFG-aware exclusive ownership (`checkFnOwnership`) & direct-only scope,
  - Complete two-way soundness theorem `checkStage1Mod_eval_eq` & `checkStage1Mod_sound`
    preserving BOTH finite return/trap observations AND non-vacuous divergence!
-/

import TvSemantics

namespace AlienTV

/-- Per-function Stage 1 witness data (untrusted; every cutpoint and inline is independently verified!). -/
structure Stage1FnWitness where
  fnName : String
  cutpoints : List (BlockId × BlockId) := []
  inlinedCallees : List String := []
  maxDepth : Nat := 32
  deriving Repr, BEq, DecidableEq

/-- Module-level Stage 1 witness. -/
structure Stage1Witness where
  fnNames : List String := []
  fnWits : List Stage1FnWitness := []
  deriving Repr, BEq, DecidableEq

/-- O(B log B) `NatMap`-backed automatic loop-back-edge cutpoint discovery. -/
def collectBackEdgeTargets (blks : List AirBlk) : List BlockId :=
  let rec go (seen accM : NatMap Unit) (acc : List BlockId) : List AirBlk → List BlockId
    | [] => acc
    | b :: rest =>
        let seen' := seen.insert b.blkId ()
        let addIf (t : BlockId) (p : NatMap Unit × List BlockId) : NatMap Unit × List BlockId :=
          match seen'.find? t, p.1.find? t with
          | some _, none => (p.1.insert t (), t :: p.2)
          | _, _ => p
        let (accM', acc') :=
          match b.term with
          | .jmp t _ => addIf t (accM, acc)
          | .br _ tb fb _ _ => addIf fb (addIf tb (accM, acc))
          | _ => (accM, acc)
        go seen' accM' acc' rest
  go .empty .empty [] blks

/-- O(C log C) `NatMap`-backed bijectivity check via `varsDistinct`. -/
def pairsBijective (cps : List (BlockId × BlockId)) : Bool :=
  varsDistinct (cps.map Prod.fst) && varsDistinct (cps.map Prod.snd)

private theorem pairsBijective_cons (a b : BlockId) (rest : List (BlockId × BlockId))
    (h : pairsBijective ((a, b) :: rest) = true) :
    rest.any (fun p => p.1 == a || p.2 == b) = false ∧ pairsBijective rest = true := by
  simp only [pairsBijective, List.map_cons, Bool.and_eq_true] at h ⊢
  obtain ⟨ha, hd1⟩ := varsDistinct_cons a (rest.map Prod.fst) h.1
  obtain ⟨hb, hd2⟩ := varsDistinct_cons b (rest.map Prod.snd) h.2
  refine ⟨?_, hd1, hd2⟩
  clear h hd1 hd2
  induction rest with
  | nil => rfl
  | cons p ps ih =>
      simp only [List.map_cons, List.contains_cons, Bool.or_eq_false_iff] at ha hb
      simp only [List.any_cons, Bool.or_eq_false_iff]
      have h1 : (p.1 == a) = false := by
        cases hpa : (p.1 == a) with
        | false => rfl
        | true => have := beq_iff_eq.mp hpa; subst this; simp at ha
      have h2 : (p.2 == b) = false := by
        cases hpb : (p.2 == b) with
        | false => rfl
        | true => have := beq_iff_eq.mp hpb; subst this; simp at hb
      exact ⟨⟨h1, h2⟩, ih ha.2 hb.2⟩

/-- Check one cutpoint pair `(cH, cL)` for symbolic decision-tree equality under cutpoint renaming (O(log B) indexed!). -/
def checkCutPairRefinesFast (srcMod optMod : AirMod) (fnH fnL : AirFn)
    (bmH bmL : NatMap AirBlk) (fnMapH fnMapL : TvStrMap AirFn)
    (cutsH cutsL : List BlockId) (revMap : List (BlockId × BlockId))
    (inlined : List String) (depth : Nat) (cH cL : BlockId) : Bool :=
  match bmH.find? cH, bmL.find? cL with
  | some bH, some bL =>
      bH.params.length == bL.params.length &&
      varsDistinct bH.params && varsDistinct bL.params &&
      match symExecAirTreeFast srcMod fnH fnMapH bmH cutsH inlined depth (initSymMap bH.params) [] 0 bH.insts bH.term,
            symExecAirTreeFast optMod fnL fnMapL bmL cutsL [] depth (initSymMap bL.params) [] 0 bL.insts bL.term with
      | some tH, some tL => symTreeEq tH (renameSymTreeCuts revMap tL)
      | _, _ => false
  | _, _ => false

def checkCutPairRefines (srcMod optMod : AirMod) (fnH fnL : AirFn)
    (cutsH cutsL : List BlockId) (revMap : List (BlockId × BlockId))
    (inlined : List String) (depth : Nat) (cH cL : BlockId) : Bool :=
  match findBlk? fnH cH, findBlk? fnL cL with
  | some bH, some bL =>
      bH.params.length == bL.params.length &&
      varsDistinct bH.params && varsDistinct bL.params &&
      match symExecAirTree srcMod fnH cutsH inlined depth (initSymMap bH.params) [] 0 bH.insts bH.term,
            symExecAirTree optMod fnL cutsL [] depth (initSymMap bL.params) [] 0 bL.insts bL.term with
      | some tH, some tL => symTreeEq tH (renameSymTreeCuts revMap tL)
      | _, _ => false
  | _, _ => false

private theorem checkCutPairRefinesFast_eq (srcMod optMod : AirMod) (fnH fnL : AirFn)
    (cutsH cutsL : List BlockId) (revMap : List (BlockId × BlockId))
    (inlined : List String) (depth : Nat) (cH cL : BlockId) :
    checkCutPairRefinesFast srcMod optMod fnH fnL (buildAirBlkMap fnH.blks) (buildAirBlkMap fnL.blks)
      (buildAirFnMap srcMod.funcs) (buildAirFnMap optMod.funcs) cutsH cutsL revMap inlined depth cH cL =
    checkCutPairRefines srcMod optMod fnH fnL cutsH cutsL revMap inlined depth cH cL := by
  simp only [checkCutPairRefinesFast, checkCutPairRefines, buildAirBlkMap_find?, findBlk?, symExecAirTree]

/-- Resolve effective cutpoint pairs, inlined callees, and depth for `(fnH, fnL)` via O(log F) `witMap` lookup. -/
def resolveFnS1WitFast (witMap : TvStrMap Stage1FnWitness) (fnH fnL : AirFn) :
    List (BlockId × BlockId) × List String × Nat :=
  let bmL := buildAirBlkMap fnL.blks
  match witMap.find? fnH.name with
  | some fw =>
      let cps :=
        if fw.cutpoints.isEmpty then
          (collectBackEdgeTargets fnH.blks).filterMap (fun cid =>
            if (bmL.find? cid).isSome then some (cid, cid) else none)
        else fw.cutpoints
      (cps, fw.inlinedCallees, fw.maxDepth)
  | none =>
      let cps :=
        (collectBackEdgeTargets fnH.blks).filterMap (fun cid =>
          if (bmL.find? cid).isSome then some (cid, cid) else none)
      (cps, [], 32)

/-- Resolve effective cutpoint pairs, inlined callees, and depth for `(fnH, fnL)`. -/
def resolveFnS1Wit (wit : Stage1Witness) (fnH fnL : AirFn) :
    List (BlockId × BlockId) × List String × Nat :=
  resolveFnS1WitFast (TvStrMap.ofList (wit.fnWits.reverse.map (fun w => (w.fnName, w)))) fnH fnL

/-- Check one pair of functions `(fnH, fnL)` reusing prebuilt O(log F) module maps (`fnMapH`, `fnMapL`, `witMap`)! -/
def checkFnRefinesFast (srcMod optMod : AirMod) (fnMapH fnMapL : TvStrMap AirFn)
    (witMap : TvStrMap Stage1FnWitness) (fnH fnL : AirFn) : Bool :=
  let bmH := buildAirBlkMap fnH.blks
  let bmL := buildAirBlkMap fnL.blks
  let (cps, inlined, depth) := resolveFnS1WitFast witMap fnH fnL
  let cutsH := cps.map Prod.fst
  let cutsL := cps.map Prod.snd
  let revMap := cps.map (fun p => (p.2, p.1))
  fnH.name == fnL.name &&
  fnH.params.length == fnL.params.length &&
  varsDistinct fnH.params && varsDistinct fnL.params &&
  pairsBijective cps &&
  checkFnOwnership fnH &&
  checkFnOwnership fnL &&
  match fnH.blks, fnL.blks with
  | bH0 :: _, bL0 :: _ =>
      match symExecAirTreeFast srcMod fnH fnMapH bmH cutsH inlined depth (initSymMap fnH.params) [] 0 bH0.insts bH0.term,
            symExecAirTreeFast optMod fnL fnMapL bmL cutsL [] depth (initSymMap fnL.params) [] 0 bL0.insts bL0.term with
      | some tH, some tL =>
          symTreeEq tH (renameSymTreeCuts revMap tL) &&
          cps.all (fun p => checkCutPairRefinesFast srcMod optMod fnH fnL bmH bmL fnMapH fnMapL cutsH cutsL revMap inlined depth p.1 p.2)
      | _, _ => false
  | _, _ => false

/-- Check one pair of functions `(fnH, fnL)` via cutpoint `SymTree` equivalence (O(B log B) indexed!). -/
def checkFnRefines (srcMod optMod : AirMod) (wit : Stage1Witness) (fnH fnL : AirFn) : Bool :=
  checkFnRefinesFast srcMod optMod (buildAirFnMap srcMod.funcs) (buildAirFnMap optMod.funcs)
    (TvStrMap.ofList (wit.fnWits.reverse.map (fun w => (w.fnName, w)))) fnH fnL

private theorem checkFnRefines_eq (srcMod optMod : AirMod) (wit : Stage1Witness) (fnH fnL : AirFn) :
    checkFnRefines srcMod optMod wit fnH fnL =
      let (cps, inlined, depth) := resolveFnS1Wit wit fnH fnL
      let cutsH := cps.map Prod.fst
      let cutsL := cps.map Prod.snd
      let revMap := cps.map (fun p => (p.2, p.1))
      fnH.name == fnL.name &&
      fnH.params.length == fnL.params.length &&
      varsDistinct fnH.params && varsDistinct fnL.params &&
      pairsBijective cps &&
      checkFnOwnership fnH &&
      checkFnOwnership fnL &&
      match fnH.blks, fnL.blks with
      | bH0 :: _, bL0 :: _ =>
          match symExecAirTree srcMod fnH cutsH inlined depth (initSymMap fnH.params) [] 0 bH0.insts bH0.term,
                symExecAirTree optMod fnL cutsL [] depth (initSymMap fnL.params) [] 0 bL0.insts bL0.term with
          | some tH, some tL =>
              symTreeEq tH (renameSymTreeCuts revMap tL) &&
              cps.all (fun p => checkCutPairRefines srcMod optMod fnH fnL cutsH cutsL revMap inlined depth p.1 p.2)
          | _, _ => false
      | _, _ => false := by
  unfold checkFnRefines checkFnRefinesFast resolveFnS1Wit; dsimp only
  simp only [checkCutPairRefinesFast_eq]; rfl

def checkModFnsRefinesFast (srcMod optMod : AirMod) (fnMapH fnMapL : TvStrMap AirFn)
    (witMap : TvStrMap Stage1FnWitness) : List AirFn → List AirFn → Bool
  | [], [] => true
  | fH :: rH, fL :: rL =>
      checkFnRefinesFast srcMod optMod fnMapH fnMapL witMap fH fL &&
      checkModFnsRefinesFast srcMod optMod fnMapH fnMapL witMap rH rL
  | _, _ => false

def checkModFnsRefines (srcMod optMod : AirMod) (wit : Stage1Witness) : List AirFn → List AirFn → Bool
  | [], [] => true
  | fH :: rH, fL :: rL => checkFnRefines srcMod optMod wit fH fL && checkModFnsRefines srcMod optMod wit rH rL
  | _, _ => false

private theorem checkModFnsRefinesFast_eq (srcMod optMod : AirMod) (wit : Stage1Witness) (fsH fsL : List AirFn) :
    checkModFnsRefinesFast srcMod optMod (buildAirFnMap srcMod.funcs) (buildAirFnMap optMod.funcs)
      (TvStrMap.ofList (wit.fnWits.reverse.map (fun w => (w.fnName, w)))) fsH fsL =
    checkModFnsRefines srcMod optMod wit fsH fsL := by
  induction fsH generalizing fsL with
  | nil => cases fsL <;> rfl
  | cons fH rH ih =>
      cases fsL with
      | nil => rfl
      | cons fL rL => simp only [checkModFnsRefinesFast, checkModFnsRefines, checkFnRefines, ih]

/-- Top-level Stage 1 Translation Validation Checker (`AIR-H -> AIR-L`), O(F log F) indexed! -/
def checkStage1Mod (srcMod optMod : AirMod) (wit : Stage1Witness) : Bool :=
  let fnMapH := buildAirFnMap srcMod.funcs
  let fnMapL := buildAirFnMap optMod.funcs
  let witMap := TvStrMap.ofList (wit.fnWits.reverse.map (fun w => (w.fnName, w)))
  checkDirectOnlyMod srcMod &&
  checkDirectOnlyMod optMod &&
  fnNamesDistinct (srcMod.funcs.map (·.name)) &&
  fnNamesDistinct (optMod.funcs.map (·.name)) &&
  checkModFnsRefinesFast srcMod optMod fnMapH fnMapL witMap srcMod.funcs optMod.funcs

/-! ### Complete Two-Way Soundness Proof of `checkStage1Mod` (0 sorry, standard axioms only!) -/

private theorem checkModFns_find_pair (srcMod optMod : AirMod) (wit : Stage1Witness)
    (fsH fsL : List AirFn) (nm : String)
    (h : checkModFnsRefines srcMod optMod wit fsH fsL = true) :
    (∀ fH, fsH.find? (fun f => f.name == nm) = some fH →
      ∃ fL, fsL.find? (fun f => f.name == nm) = some fL ∧ checkFnRefines srcMod optMod wit fH fL = true) ∧
    (∀ fL, fsL.find? (fun f => f.name == nm) = some fL →
      ∃ fH, fsH.find? (fun f => f.name == nm) = some fH ∧ checkFnRefines srcMod optMod wit fH fL = true) := by
  induction fsH generalizing fsL with
  | nil =>
      cases fsL with
      | nil => exact ⟨fun _ hf => by simp at hf, fun _ hf => by simp at hf⟩
      | cons _ _ => simp [checkModFnsRefines] at h
  | cons fH rH ih =>
      cases fsL with
      | nil => simp [checkModFnsRefines] at h
      | cons fL rL =>
          simp only [checkModFnsRefines, Bool.and_eq_true] at h
          have hnm : fH.name = fL.name := by
            have := h.1; simp only [checkFnRefines_eq, Bool.and_eq_true] at this
            exact beq_iff_eq.mp this.1.1.1.1.1.1.1
          obtain ⟨ih1, ih2⟩ := ih rL h.2
          constructor
          · intro g hg
            simp only [List.find?_cons] at hg ⊢
            cases heq : (fH.name == nm)
            · simp only [heq] at hg
              have heqL : (fL.name == nm) = false := by rw [← hnm]; exact heq
              simp only [heqL]; exact ih1 g hg
            · simp only [heq, Option.some.injEq] at hg; subst hg
              have heqL : (fL.name == nm) = true := by rw [← hnm]; exact heq
              exact ⟨fL, by simp [heqL], h.1⟩
          · intro g hg
            simp only [List.find?_cons] at hg ⊢
            cases heq : (fL.name == nm)
            · simp only [heq] at hg
              have heqH : (fH.name == nm) = false := by rw [hnm]; exact heq
              simp only [heqH]; exact ih2 g hg
            · simp only [heq, Option.some.injEq] at hg; subst hg
              have heqH : (fH.name == nm) = true := by rw [hnm]; exact heq
              exact ⟨fH, by simp [heqH], h.1⟩

private theorem pairsBijective_find_fst {cps : List (BlockId × BlockId)} (hb : pairsBijective cps = true)
    {cH cL : BlockId} (hmem : (cH, cL) ∈ cps) :
    cps.find? (fun p => p.1 == cH) = some (cH, cL) := by
  induction cps with
  | nil => cases hmem
  | cons q qs ih =>
      have hb := pairsBijective_cons q.1 q.2 qs hb
      cases hmem with
      | head => simp
      | tail _ hmt =>
          have hne : (q.1 == cH) = false := by
            by_cases he : q.1 == cH
            · have h1 : qs.any (fun r => r.1 == q.1 || r.2 == q.2) = true := by
                rw [List.any_eq_true]; exact ⟨(cH, cL), hmt, by simp [(beq_iff_eq.mp he).symm]⟩
              rw [hb.1] at h1; contradiction
            · exact Bool.eq_false_iff.mpr he
          simp only [List.find?_cons, hne]; exact ih hb.2 hmt

private theorem pairsBijective_find_snd {cps : List (BlockId × BlockId)} (hb : pairsBijective cps = true)
    {cH cL : BlockId} (hmem : (cH, cL) ∈ cps) :
    (cps.map (fun p => (p.2, p.1))).find? (fun p => p.1 == cL) = some (cL, cH) := by
  induction cps with
  | nil => cases hmem
  | cons q qs ih =>
      have hb := pairsBijective_cons q.1 q.2 qs hb
      cases hmem with
      | head => simp
      | tail _ hmt =>
          have hne : (q.2 == cL) = false := by
            by_cases he : q.2 == cL
            · have h1 : qs.any (fun r => r.1 == q.1 || r.2 == q.2) = true := by
                rw [List.any_eq_true]; exact ⟨(cH, cL), hmt, by simp [(beq_iff_eq.mp he).symm]⟩
              rw [hb.1] at h1; contradiction
            · exact Bool.eq_false_iff.mpr he
          simp only [List.map_cons, List.find?_cons, hne]; exact ih hb.2 hmt

private theorem pairsBijective_lookup_fst {cps : List (BlockId × BlockId)} (hb : pairsBijective cps = true)
    {cH : BlockId} (hmem : (cps.map Prod.fst).contains cH = true) :
    ∃ cL, (cH, cL) ∈ cps ∧ cps.find? (fun p => p.1 == cH) = some (cH, cL) := by
  rw [List.contains_iff_exists_mem_beq] at hmem
  obtain ⟨x, hx, hxe⟩ := hmem
  rw [List.mem_map] at hx
  obtain ⟨p, hpm, hpx⟩ := hx
  have h1 : p.1 = cH := hpx.trans (beq_iff_eq.mp hxe).symm
  have hpm' : (cH, p.2) ∈ cps := by cases p; dsimp at h1; subst h1; exact hpm
  exact ⟨p.2, hpm', pairsBijective_find_fst hb hpm'⟩

private theorem pairsBijective_lookup_snd {cps : List (BlockId × BlockId)} (hb : pairsBijective cps = true)
    {cL : BlockId} (hmem : (cps.map Prod.snd).contains cL = true) :
    ∃ cH, (cH, cL) ∈ cps ∧ (cps.map (fun p => (p.2, p.1))).find? (fun p => p.1 == cL) = some (cL, cH) := by
  rw [List.contains_iff_exists_mem_beq] at hmem
  obtain ⟨x, hx, hxe⟩ := hmem
  rw [List.mem_map] at hx
  obtain ⟨p, hpm, hpx⟩ := hx
  have h2 : p.2 = cL := hpx.trans (beq_iff_eq.mp hxe).symm
  have hpm' : (p.1, cL) ∈ cps := by cases p; dsimp at h2; subst h2; exact hpm
  exact ⟨p.1, hpm', pairsBijective_find_snd hb hpm'⟩

private theorem evalAirInsts_det (mod : AirMod) (fn : AirFn) (insts : List AirInst) (term : AirTerm)
    (env : AirEnv) (st : AirState) (o1 o2 : Obs) (f1 f2 : Nat)
    (h1 : evalAirInsts mod fn insts term env st f1 = .done o1)
    (h2 : evalAirInsts mod fn insts term env st f2 = .done o2) : o1 = o2 := by
  let fm := Nat.max f1 f2
  have hm1 := (evalAir_mono_aux f1).1 mod fn insts term env st o1 fm (Nat.le_max_left _ _) h1
  have hm2 := (evalAir_mono_aux f2).1 mod fn insts term env st o2 fm (Nat.le_max_right _ _) h2
  rw [hm1] at hm2; cases hm2; rfl

private theorem evalSymTree_rename_eq
    (onCall : String → List Int64 → AirState → Nat → EvalRes)
    (onCutH onCutL : BlockId → List Int64 → AirState → Nat → EvalRes)
    (cmap : List (BlockId × BlockId))
    (hCutEq : ∀ cid as st f,
      onCutH (match cmap.find? (fun p => p.1 == cid) with | some (_, c') => c' | none => cid) as st f =
      onCutL cid as st f)
    (t : SymTree) :
    ∀ slots effIdx effEnv st fuel,
      evalSymTree onCall onCutH slots effIdx effEnv (renameSymTreeCuts cmap t) st fuel =
      evalSymTree onCall onCutL slots effIdx effEnv t st fuel := by
  induction t with
  | ret _ | trap _ | tailcall _ _ => intro _ _ _ _ _; rfl
  | jmp cid es =>
      intro slots effIdx effEnv st fuel
      simp only [renameSymTreeCuts]
      cases hmap : cmap.find? (fun p => p.1 == cid) with
      | none =>
          cases fuel with
          | zero => simp [evalSymTree]
          | succ f' =>
              simp only [evalSymTree]
              cases es.mapM (evalSym slots effEnv) with
              | none => rfl
              | some vs => have := hCutEq cid vs st f'; simp [hmap] at this; exact this
      | some p =>
          cases fuel with
          | zero => simp [evalSymTree]
          | succ f' =>
              simp only [evalSymTree]
              cases es.mapM (evalSym slots effEnv) with
              | none => rfl
              | some vs => have := hCutEq cid vs st f'; simp [hmap] at this; exact this
  | branch c tb fb iht ihf =>
      intro slots effIdx effEnv st fuel
      simp only [renameSymTreeCuts, evalSymTree]
      cases evalSym slots effEnv c with
      | none => rfl
      | some cv =>
          by_cases hnz : (cv != 0)
          · simp only [hnz, ite_true]; exact iht _ _ _ _ _
          · simp only [hnz]; exact ihf _ _ _ _ _
  | letJoin lhs cont ihl ihc =>
      intro slots effIdx effEnv st fuel
      simp only [renameSymTreeCuts, evalSymTree]
      rw [ihl]
      cases evalSymTree onCall onCutL slots effIdx effEnv lhs st fuel with
      | timeout => rfl
      | done ol =>
          cases ol with
          | ub | trap _ _ => rfl
          | ret rvs _ =>
              cases rvs with
              | nil => rfl
              | cons v rs =>
                  cases rs with
                  | nil => exact ihc _ _ _ _ _
                  | cons _ _ => rfl
  | eff e next ih =>
      intro slots effIdx effEnv st fuel
      simp only [renameSymTreeCuts, evalSymTree]
      cases e with
      | divS ea eb =>
          dsimp only; cases evalSym slots effEnv ea <;> cases evalSym slots effEnv eb <;> dsimp only <;> try rfl
          rename_i va vb; cases h : (vb == 0)
          · simp only [Bool.false_eq_true, ite_false]; exact ih _ _ _ _ _
          · rfl
      | remS ea eb =>
          dsimp only; cases evalSym slots effEnv ea <;> cases evalSym slots effEnv eb <;> dsimp only <;> try rfl
          rename_i va vb; cases h : (vb == 0)
          · simp only [Bool.false_eq_true, ite_false]; exact ih _ _ _ _ _
          · rfl
      | checkBounds ei el =>
          dsimp only; cases evalSym slots effEnv ei <;> cases evalSym slots effEnv el <;> dsimp only <;> try rfl
          rename_i vi vl; cases h : (decide (vi.toInt < 0) || decide (vi.toInt ≥ vl.toInt))
          · simp only [Bool.false_eq_true, ite_false]; exact ih _ _ _ _ _
          · rfl
      | checkTag ev tag =>
          dsimp only; cases evalSym slots effEnv ev <;> dsimp only <;> try rfl
          rename_i vv; cases h : ((vv.toUInt64 &&& 7).toNat != tag)
          · simp only [Bool.false_eq_true, ite_false]; exact ih _ _ _ _ _
          · rfl
      | load ea w =>
          dsimp only; cases evalSym slots effEnv ea <;> dsimp only <;> try rfl
          exact ih _ _ _ _ _
      | store ea ev w =>
          dsimp only; cases evalSym slots effEnv ea <;> cases evalSym slots effEnv ev <;> dsimp only <;> try rfl
          exact ih _ _ _ _ _
      | call callee eargs =>
          dsimp only
          cases fuel with
          | zero => rfl
          | succ f' =>
              cases List.mapM (evalSym slots effEnv) eargs with
              | none => rfl
              | some vs =>
                  dsimp only
                  cases onCall callee vs st f' with
                  | timeout => rfl
                  | done co =>
                      cases co with
                      | ub | trap _ _ => rfl
                      | ret rvs tr' =>
                          cases rvs with
                          | nil => rfl
                          | cons rv rt =>
                              cases rt with
                              | nil => exact ih _ _ _ _ _
                              | cons _ _ => rfl
      | callRt sym eargs =>
          dsimp only
          cases List.mapM (evalSym slots effEnv) eargs with
          | none => rfl
          | some _ => exact ih _ _ _ _ _
      | printI64 ev | allocFresh ev | reuseInPlace ev _ =>
          dsimp only; cases evalSym slots effEnv ev <;> dsimp only <;> try rfl
          exact ih _ _ _ _ _

/-- Universal environment-independent cutpoint oracle for clean two-way simulation! -/
private noncomputable def cutOracle (mod : AirMod) (fn : AirFn)
    (cid : BlockId) (as : List Int64) (st : AirState) (_ : Nat) : EvalRes :=
  letI := Classical.propDecidable
  if h : ∃ o, ∀ b e0 e', findBlk? fn cid = some b → envBindList e0 b.params as = some e' →
      ∃ f, evalAirInsts mod fn b.insts b.term e' st f = .done o
  then .done (Classical.choose h)
  else .timeout

private theorem cutOracle_mono (mod : AirMod) (fn : AirFn) (cid : BlockId) (as : List Int64) (st : AirState)
    (o : Obs) (f1 f2 : Nat) (_ : f1 ≤ f2) (h : cutOracle mod fn cid as st f1 = .done o) :
    cutOracle mod fn cid as st f2 = .done o := h

private theorem cutOracle_of_all (mod : AirMod) (fn : AirFn) (cid : BlockId) (b : AirBlk)
    (as : List Int64) (e0 e' : AirEnv) (st : AirState) (o : Obs)
    (hfb : findBlk? fn cid = some b) (hbe : envBindList e0 b.params as = some e')
    (hall : ∀ b0 e1 e2, findBlk? fn cid = some b0 → envBindList e1 b0.params as = some e2 →
      ∃ f, evalAirInsts mod fn b0.insts b0.term e2 st f = .done o) :
    cutOracle mod fn cid as st 0 = .done o := by
  have hex : ∃ o', ∀ b0 e1 e2, findBlk? fn cid = some b0 → envBindList e1 b0.params as = some e2 →
      ∃ f, evalAirInsts mod fn b0.insts b0.term e2 st f = .done o' := ⟨o, hall⟩
  unfold cutOracle
  split
  · rename_i h
    congr 1
    obtain ⟨f1, hf1⟩ := Classical.choose_spec h b e0 e' hfb hbe
    obtain ⟨f2, hf2⟩ := hall b e0 e' hfb hbe
    exact evalAirInsts_det mod fn b.insts b.term e' st _ o f1 f2 hf1 hf2
  · rename_i h; exact absurd hex h

private theorem cutOracle_elim (mod : AirMod) (fn : AirFn) (cid : BlockId) (b : AirBlk)
    (as : List Int64) (e0 e' : AirEnv) (st : AirState) (o : Obs) (f : Nat)
    (hfb : findBlk? fn cid = some b) (hbe : envBindList e0 b.params as = some e')
    (ho : cutOracle mod fn cid as st f = .done o) :
    ∃ f', evalAirInsts mod fn b.insts b.term e' st f' = .done o := by
  simp only [cutOracle] at ho
  split at ho
  · rename_i hex
    simp only [EvalRes.done.injEq] at ho; subst ho
    exact Classical.choose_spec hex b e0 e' hfb hbe
  · cases ho

/-- Complete two-way finite simulation between `srcMod` and `optMod` whenever `checkStage1Mod = true` (0 sorry!). -/
theorem checkStage1Mod_eval_eq (srcMod optMod : AirMod) (wit : Stage1Witness)
    (hchk : checkStage1Mod srcMod optMod wit = true) :
    ∀ (fnName : String) (args : List Int64) (st : AirState) (o : Obs),
      (∃ f1, evalAirFn srcMod fnName args st f1 = .done o) ↔
      (∃ f2, evalAirFn optMod fnName args st f2 = .done o) := by
  have hMod : checkModFnsRefines srcMod optMod wit srcMod.funcs optMod.funcs = true := by
    simp only [checkStage1Mod, checkModFnsRefinesFast_eq, Bool.and_eq_true] at hchk; exact hchk.2
  -- Generic one-step helper parameterized by `(A, B)` pairs!
  have hFwdAll : ∀ f1,
      (∀ fnName args st o, evalAirFn srcMod fnName args st f1 = .done o →
        ∃ f2, evalAirFn optMod fnName args st f2 = .done o) ∧
      (∀ fH fL cH cL bH bL e0H eH args st o,
        checkFnRefines srcMod optMod wit fH fL = true →
        (cH, cL) ∈ (resolveFnS1Wit wit fH fL).1 →
        findBlk? fH cH = some bH → findBlk? fL cL = some bL →
        envBindList e0H bH.params args = some eH →
        evalAirInsts srcMod fH bH.insts bH.term eH st f1 = .done o →
        ∀ e0L eL, envBindList e0L bL.params args = some eL →
        ∃ f2, evalAirInsts optMod fL bL.insts bL.term eL st f2 = .done o) := by
    intro f1
    refine Nat.strongRecOn f1 ?_
    intro f1 ih
    have hRunBlk : ∀ (fH fL : AirFn) (bH bL : AirBlk) (psH psL : List VarId) (e0H eH e0L eL : AirEnv) (args : List Int64) (st : AirState) (o : Obs),
        checkFnRefines srcMod optMod wit fH fL = true →
        varsDistinct psH = true → varsDistinct psL = true →
        envBindList e0H psH args = some eH → envBindList e0L psL args = some eL →
        (let (cps, inl, dep) := resolveFnS1Wit wit fH fL
         match symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap psH) [] 0 bH.insts bH.term,
               symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap psL) [] 0 bL.insts bL.term with
         | some tH, some tL => tH = renameSymTreeCuts (cps.map (fun p => (p.2, p.1))) tL
         | _, _ => False) →
        evalAirInsts srcMod fH bH.insts bH.term eH st f1 = .done o →
        ∃ f2, evalAirInsts optMod fL bL.insts bL.term eL st f2 = .done o := by
      intro fH fL bH bL psH psL e0H eH e0L eL args st o hfn hdistH hdistL hbindH hbindL hEqT h1
      have hfn0 := hfn
      simp only [checkFnRefines_eq, Bool.and_eq_true] at hfn
      obtain ⟨⟨⟨⟨⟨⟨⟨_, _⟩, _⟩, _⟩, hbij⟩, _⟩, _⟩, hblks⟩ := hfn
      generalize hrw : resolveFnS1Wit wit fH fL = rw at hbij hblks hEqT
      rcases rw with ⟨cps, inl, dep⟩
      cases hfHb : fH.blks <;> cases hfLb : fL.blks <;> simp only [hfHb, hfLb] at hblks
      all_goals try contradiction
      cases hsh0 : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 _ _ with
      | none => rw [hsh0] at hblks; cases hblks
      | some _ =>
          cases hsl0 : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 _ _ with
          | none => rw [hsh0, hsl0] at hblks; cases hblks
          | some _ =>
              rw [hsh0, hsl0] at hblks; simp only [Bool.and_eq_true, List.all_eq_true] at hblks
              dsimp only at hEqT
              cases htH : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap psH) [] 0 bH.insts bH.term with
              | none => rw [htH] at hEqT; exact False.elim hEqT
              | some tH =>
                  cases htL : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap psL) [] 0 bL.insts bL.term with
                  | none => rw [htH, htL] at hEqT; exact False.elim hEqT
                  | some tL =>
                      rw [htH, htL] at hEqT; dsimp only at hEqT
                      let revMap := cps.map (fun p => (p.2, p.1))
                      let onCutH : BlockId → List Int64 → AirState → Nat → EvalRes := fun cid as st' f' =>
                        match cps.find? (fun p => p.1 == cid) with
                        | some (_, cL') => cutOracle optMod fL cL' as st' f'
                        | none => .timeout
                      let onCutL : BlockId → List Int64 → AirState → Nat → EvalRes := fun cid as st' f' =>
                        if (cps.map Prod.snd).contains cid then cutOracle optMod fL cid as st' f' else onCutH cid as st' f'
                      have honHMono : ∀ c as st' o' fa fb, fa ≤ fb → onCutH c as st' fa = .done o' → onCutH c as st' fb = .done o' :=
                        fun _ _ _ _ _ _ _ h => h
                      have honLMono : ∀ c as st' o' fa fb, fa ≤ fb → onCutL c as st' fa = .done o' → onCutL c as st' fb = .done o' :=
                        fun _ _ _ _ _ _ _ h => h
                      obtain ⟨hSndH, _⟩ := symExecAirTree_sound srcMod dep fH (cps.map Prod.fst) inl
                        (initSymMap psH) [] 0 bH.insts bH.term tH (fun i => args[i]?) (fun _ => none) eH st
                        (initSymMap_agrees_any e0H psH args eH hdistH hbindH) (initSymMap_fresh psH)
                        (fun _ hm => by cases hm) (fun _ hm => by cases hm) htH
                      obtain ⟨hFH, _⟩ := hSndH (evalAirFn optMod) onCutH (evalAirFn_mono optMod) honHMono
                      have hCutFwd : ∀ c b as e1 e1' st' o' f', (cps.map Prod.fst).contains c = true → findBlk? fH c = some b →
                          envBindList e1 b.params as = some e1' → f' < f1 →
                          evalAirInsts srcMod fH b.insts b.term e1' st' f' = .done o' → ∃ f2, onCutH c as st' f2 = .done o' := by
                        intro c b as e1 e1' st' o' f' hcm hfb hbe hlt hev
                        obtain ⟨cL', hcm', hfindC⟩ := pairsBijective_lookup_fst hbij hcm
                        have hcp' := hblks.2 (c, cL') hcm'
                        simp only [checkCutPairRefines, hfb] at hcp'
                        cases hfbL : findBlk? fL cL' with
                        | none => simp [hfbL] at hcp'
                        | some bL' =>
                            simp only [hfbL, Bool.and_eq_true, beq_iff_eq] at hcp'
                            have hlenB : bL'.params.length = as.length := by
                              rw [← hcp'.1.1.1]; have his := envBindList_isSome_iff e1 b.params as
                              rw [hbe] at his; exact beq_iff_eq.mp his.symm
                            cases hbeL0 : envBindList emptyEnv bL'.params as with
                            | none =>
                                have his := envBindList_isSome_iff emptyEnv bL'.params as
                                rw [hbeL0, hlenB] at his; simp at his
                            | some eL0 =>
                                have hall : ∀ b0 e2 e2', findBlk? fL cL' = some b0 → envBindList e2 b0.params as = some e2' →
                                    ∃ f2, evalAirInsts optMod fL b0.insts b0.term e2' st' f2 = .done o' := by
                                  intro b0 e2 e2' hfb0 hbe0
                                  rw [hfbL] at hfb0; cases hfb0
                                  exact (ih f' hlt).2 fH fL c cL' b bL' e1 e1' as st' o' hfn0 (by rw [hrw]; exact hcm') hfb hfbL hbe hev e2 e2' hbe0
                                exact ⟨0, by simp only [onCutH, hfindC]; exact cutOracle_of_all optMod fL cL' bL' as emptyEnv eL0 st' o' hfbL hbeL0 hall⟩
                      obtain ⟨ft, hft⟩ := hFH o f1 (fun nm as st' o' f' hlt => (ih f' hlt).1 nm as st' o') hCutFwd h1
                      rw [hEqT] at hft
                      have hCutRen : ∀ cid as st' f',
                          onCutH (match revMap.find? (fun p => p.1 == cid) with | some (_, c') => c' | none => cid) as st' f' =
                          onCutL cid as st' f' := by
                        intro cid as st' f'
                        cases hms : (cps.map Prod.snd).contains cid with
                        | false =>
                            have hnone : revMap.find? (fun p => p.1 == cid) = none := by
                              cases hf : revMap.find? (fun p => p.1 == cid) with
                              | none => rfl
                              | some p =>
                                  have hm0 := List.mem_of_find?_eq_some hf
                                  have hpe : p.1 = cid := beq_iff_eq.mp (List.find?_some (p := fun (q : BlockId × BlockId) => q.1 == cid) hf)
                                  simp only [revMap, List.mem_map] at hm0
                                  obtain ⟨q, hqm, hqp⟩ := hm0
                                  have hq2 : q.2 = cid := by cases hqp; exact hpe
                                  have hcon : (cps.map Prod.snd).contains cid = true := by
                                    rw [List.contains_iff_exists_mem_beq]; exact ⟨q.2, List.mem_map_of_mem hqm, by simp [hq2]⟩
                                  rw [hms] at hcon; contradiction
                            simp only [onCutL, hms, Bool.false_eq_true, ite_false, hnone]
                        | true =>
                            obtain ⟨cH', hcm', hfindR⟩ := pairsBijective_lookup_snd hbij hms
                            have hfindC := pairsBijective_find_fst hbij hcm'
                            simp only [onCutL, hms, ite_true, revMap] at hfindR ⊢
                            rw [hfindR]; simp only [onCutH, hfindC]
                      rw [evalSymTree_rename_eq (evalAirFn optMod) onCutH onCutL revMap hCutRen tL] at hft
                      obtain ⟨hSndL, _⟩ := symExecAirTree_sound optMod dep fL (cps.map Prod.snd) []
                        (initSymMap psL) [] 0 bL.insts bL.term tL (fun i => args[i]?) (fun _ => none) eL st
                        (initSymMap_agrees_any e0L psL args eL hdistL hbindL) (initSymMap_fresh psL)
                        (fun _ hm => by cases hm) (fun _ hm => by cases hm) htL
                      obtain ⟨_, hBL⟩ := hSndL (evalAirFn optMod) onCutL (evalAirFn_mono optMod) honLMono
                      exact hBL o ft (fun nm as st' o' f' _ h => ⟨f', h⟩)
                        (fun c b as e1 e1' st' o' f' hcm hfb hbe _ hc => by
                          simp only [onCutL, hcm, ite_true] at hc
                          exact cutOracle_elim optMod fL c b as e1 e1' st' o' f' hfb hbe hc) hft
    refine ⟨?_, ?_⟩
    · intro fnName args st o h1
      simp only [evalAirFn] at h1
      cases hfH : findFn? srcMod fnName with
      | none =>
          simp only [hfH] at h1
          cases hfL : findFn? optMod fnName with
          | none => exact ⟨0, by simp only [evalAirFn, hfL]; exact h1⟩
          | some fL =>
              obtain ⟨fH, hfH', _⟩ := (checkModFns_find_pair srcMod optMod wit srcMod.funcs optMod.funcs fnName hMod).2 fL hfL
              change findFn? srcMod fnName = some fH at hfH'
              rw [hfH] at hfH'; cases hfH'
      | some fH =>
          obtain ⟨fL, hfL0, hfn⟩ := (checkModFns_find_pair srcMod optMod wit srcMod.funcs optMod.funcs fnName hMod).1 fH hfH
          have hfL : findFn? optMod fnName = some fL := hfL0
          have hfn0 := hfn
          simp only [checkFnRefines_eq, Bool.and_eq_true, beq_iff_eq] at hfn
          obtain ⟨⟨⟨⟨⟨⟨⟨_, hplen⟩, hdistH⟩, hdistL⟩, _⟩, _⟩, _⟩, hblks⟩ := hfn
          cases hfHb : fH.blks with
          | nil => simp [hfHb] at hblks
          | cons bH0 _ =>
              cases hfLb : fL.blks with
              | nil => simp [hfHb, hfLb] at hblks
              | cons bL0 _ =>
                  simp only [hfH, hfHb] at h1
                  cases hbindH : envBindList emptyEnv fH.params args with
                  | none =>
                      simp only [hbindH] at h1
                      have hne : fL.params.length ≠ args.length := by
                        rw [← hplen]; have his := envBindList_isSome_iff emptyEnv fH.params args
                        rw [hbindH] at his; simp at his; exact his
                      have hbindL : envBindList emptyEnv fL.params args = none := by
                        cases hb : envBindList emptyEnv fL.params args with
                        | none => rfl
                        | some _ => have his := envBindList_isSome_iff emptyEnv fL.params args; rw [hb] at his; exact absurd (beq_iff_eq.mp his.symm) hne
                      exact ⟨0, by simp only [evalAirFn, hfL, hfLb, hbindL]; exact h1⟩
                  | some eH0 =>
                      simp only [hbindH] at h1
                      have hlen : fL.params.length = args.length := by
                        rw [← hplen]; have his := envBindList_isSome_iff emptyEnv fH.params args
                        rw [hbindH] at his; exact beq_iff_eq.mp his.symm
                      cases hbindL : envBindList emptyEnv fL.params args with
                      | none =>
                          have his := envBindList_isSome_iff emptyEnv fL.params args
                          rw [hbindL, hlen] at his; simp at his
                      | some eL0 =>
                          have hEqT : (let (cps, inl, dep) := resolveFnS1Wit wit fH fL
                              match symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 bH0.insts bH0.term,
                                    symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 bL0.insts bL0.term with
                              | some tH, some tL => tH = renameSymTreeCuts (cps.map (fun p => (p.2, p.1))) tL
                              | _, _ => False) := by
                            simp only [hfHb, hfLb] at hblks
                            generalize resolveFnS1Wit wit fH fL = rw at hblks ⊢; rcases rw with ⟨cps, inl, dep⟩; dsimp only at hblks ⊢
                            cases ht1 : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 bH0.insts bH0.term with
                            | none => simp [ht1] at hblks
                            | some t1 =>
                                cases ht2 : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 bL0.insts bL0.term with
                                | none => simp [ht1, ht2] at hblks
                                | some t2 => simp only [ht1, ht2, Bool.and_eq_true] at hblks; exact symTreeEq_eq _ _ hblks.1
                          obtain ⟨f2, hf2⟩ := hRunBlk fH fL bH0 bL0 fH.params fL.params emptyEnv eH0 emptyEnv eL0 args st o hfn0 hdistH hdistL hbindH hbindL hEqT h1
                          exact ⟨f2, by simp only [evalAirFn, hfL, hfLb, hbindL]; exact hf2⟩
    · intro fH fL cH cL bH bL e0H eH args st o hfn hmem hbH hbL hbindH h1 e0L eL hbindL
      have hfn0 := hfn
      simp only [checkFnRefines_eq, Bool.and_eq_true] at hfn
      obtain ⟨_, hblks⟩ := hfn
      have hcp : varsDistinct bH.params = true ∧ varsDistinct bL.params = true ∧
          (let (cps, inl, dep) := resolveFnS1Wit wit fH fL
           match symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap bH.params) [] 0 bH.insts bH.term,
                 symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap bL.params) [] 0 bL.insts bL.term with
           | some tH, some tL => tH = renameSymTreeCuts (cps.map (fun p => (p.2, p.1))) tL
           | _, _ => False) := by
        generalize resolveFnS1Wit wit fH fL = rw at hmem hblks ⊢; rcases rw with ⟨cps, inl, dep⟩
        cases hfHb : fH.blks <;> cases hfLb : fL.blks <;> simp only [hfHb, hfLb] at hblks
        all_goals try contradiction
        cases ht1 : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 _ _ with
        | none => rw [ht1] at hblks; cases hblks
        | some _ =>
            cases ht2 : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 _ _ with
            | none => rw [ht1, ht2] at hblks; cases hblks
            | some _ =>
                rw [ht1, ht2] at hblks; simp only [Bool.and_eq_true, List.all_eq_true] at hblks
                have hc := hblks.2 (cH, cL) hmem
                simp only [checkCutPairRefines, hbH, hbL, Bool.and_eq_true] at hc
                refine ⟨hc.1.1.2, hc.1.2, ?_⟩
                dsimp only
                cases h1' : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap bH.params) [] 0 bH.insts bH.term with
                | none => rw [h1'] at hc; cases hc.2
                | some t1 =>
                    cases h2' : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap bL.params) [] 0 bL.insts bL.term with
                    | none => rw [h1', h2'] at hc; cases hc.2
                    | some t2 => rw [h1', h2'] at hc; exact symTreeEq_eq _ _ hc.2
      exact hRunBlk fH fL bH bL bH.params bL.params e0H eH e0L eL args st o hfn0 hcp.1 hcp.2.1 hbindH hbindL hcp.2.2 h1
  -- Prove backward simulation (`optMod -> srcMod`) by strong induction on `f2` (exact mirror!):
  have hBwdAll : ∀ f2,
      (∀ fnName args st o, evalAirFn optMod fnName args st f2 = .done o →
        ∃ f1, evalAirFn srcMod fnName args st f1 = .done o) ∧
      (∀ fH fL cH cL bH bL e0L eL args st o,
        checkFnRefines srcMod optMod wit fH fL = true →
        (cH, cL) ∈ (resolveFnS1Wit wit fH fL).1 →
        findBlk? fH cH = some bH → findBlk? fL cL = some bL →
        envBindList e0L bL.params args = some eL →
        evalAirInsts optMod fL bL.insts bL.term eL st f2 = .done o →
        ∀ e0H eH, envBindList e0H bH.params args = some eH →
        ∃ f1, evalAirInsts srcMod fH bH.insts bH.term eH st f1 = .done o) := by
    intro f2
    refine Nat.strongRecOn f2 ?_
    intro f2 ih
    have hRunBlkB : ∀ (fH fL : AirFn) (bH bL : AirBlk) (psH psL : List VarId) (e0H eH e0L eL : AirEnv) (args : List Int64) (st : AirState) (o : Obs),
        checkFnRefines srcMod optMod wit fH fL = true →
        varsDistinct psH = true → varsDistinct psL = true →
        envBindList e0H psH args = some eH → envBindList e0L psL args = some eL →
        (let (cps, inl, dep) := resolveFnS1Wit wit fH fL
         match symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap psH) [] 0 bH.insts bH.term,
               symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap psL) [] 0 bL.insts bL.term with
         | some tH, some tL => tH = renameSymTreeCuts (cps.map (fun p => (p.2, p.1))) tL
         | _, _ => False) →
        evalAirInsts optMod fL bL.insts bL.term eL st f2 = .done o →
        ∃ f1, evalAirInsts srcMod fH bH.insts bH.term eH st f1 = .done o := by
      intro fH fL bH bL psH psL e0H eH e0L eL args st o hfn hdistH hdistL hbindH hbindL hEqT h2
      have hfn0 := hfn
      simp only [checkFnRefines_eq, Bool.and_eq_true] at hfn
      obtain ⟨⟨⟨⟨⟨⟨⟨_, _⟩, _⟩, _⟩, hbij⟩, _⟩, _⟩, hblks⟩ := hfn
      generalize hrw : resolveFnS1Wit wit fH fL = rw at hbij hblks hEqT
      rcases rw with ⟨cps, inl, dep⟩
      cases hfHb : fH.blks <;> cases hfLb : fL.blks <;> simp only [hfHb, hfLb] at hblks
      all_goals try contradiction
      cases hsh0 : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 _ _ with
      | none => rw [hsh0] at hblks; cases hblks
      | some _ =>
          cases hsl0 : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 _ _ with
          | none => rw [hsh0, hsl0] at hblks; cases hblks
          | some _ =>
              rw [hsh0, hsl0] at hblks; simp only [Bool.and_eq_true, List.all_eq_true] at hblks
              dsimp only at hEqT
              cases htH : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap psH) [] 0 bH.insts bH.term with
              | none => rw [htH] at hEqT; exact False.elim hEqT
              | some tH =>
                  cases htL : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap psL) [] 0 bL.insts bL.term with
                  | none => rw [htH, htL] at hEqT; exact False.elim hEqT
                  | some tL =>
                      rw [htH, htL] at hEqT; dsimp only at hEqT
                      let revMap := cps.map (fun p => (p.2, p.1))
                      let onCutH : BlockId → List Int64 → AirState → Nat → EvalRes := cutOracle srcMod fH
                      let onCutL : BlockId → List Int64 → AirState → Nat → EvalRes := fun cid as st' f' =>
                        match revMap.find? (fun p => p.1 == cid) with
                        | some (_, cH') => cutOracle srcMod fH cH' as st' f'
                        | none => cutOracle srcMod fH cid as st' f'
                      have honHMono : ∀ c as st' o' fa fb, fa ≤ fb → onCutH c as st' fa = .done o' → onCutH c as st' fb = .done o' :=
                        fun _ _ _ _ _ _ _ h => h
                      have honLMono : ∀ c as st' o' fa fb, fa ≤ fb → onCutL c as st' fa = .done o' → onCutL c as st' fb = .done o' :=
                        fun _ _ _ _ _ _ _ h => h
                      obtain ⟨hSndL, _⟩ := symExecAirTree_sound optMod dep fL (cps.map Prod.snd) []
                        (initSymMap psL) [] 0 bL.insts bL.term tL (fun i => args[i]?) (fun _ => none) eL st
                        (initSymMap_agrees_any e0L psL args eL hdistL hbindL) (initSymMap_fresh psL)
                        (fun _ hm => by cases hm) (fun _ hm => by cases hm) htL
                      obtain ⟨hFL, _⟩ := hSndL (evalAirFn srcMod) onCutL (evalAirFn_mono srcMod) honLMono
                      have hCutBwd : ∀ c b as e1 e1' st' o' f', (cps.map Prod.snd).contains c = true → findBlk? fL c = some b →
                          envBindList e1 b.params as = some e1' → f' < f2 →
                          evalAirInsts optMod fL b.insts b.term e1' st' f' = .done o' → ∃ f1, onCutL c as st' f1 = .done o' := by
                        intro c b as e1 e1' st' o' f' hcm hfb hbe hlt hev
                        obtain ⟨cH', hcm', hfindR⟩ := pairsBijective_lookup_snd hbij hcm
                        have hcp' := hblks.2 (cH', c) hcm'
                        simp only [checkCutPairRefines, hfb] at hcp'
                        cases hfbH : findBlk? fH cH' with
                        | none => simp [hfbH] at hcp'
                        | some bH' =>
                            simp only [hfbH, Bool.and_eq_true, beq_iff_eq] at hcp'
                            have hlenB : bH'.params.length = as.length := by
                              rw [hcp'.1.1.1]; have his := envBindList_isSome_iff e1 b.params as
                              rw [hbe] at his; exact beq_iff_eq.mp his.symm
                            cases hbeH0 : envBindList emptyEnv bH'.params as with
                            | none =>
                                have his := envBindList_isSome_iff emptyEnv bH'.params as
                                rw [hbeH0, hlenB] at his; simp at his
                            | some eH0 =>
                                have hall : ∀ b0 e2 e2', findBlk? fH cH' = some b0 → envBindList e2 b0.params as = some e2' →
                                    ∃ f1, evalAirInsts srcMod fH b0.insts b0.term e2' st' f1 = .done o' := by
                                  intro b0 e2 e2' hfb0 hbe0
                                  rw [hfbH] at hfb0; cases hfb0
                                  exact (ih f' hlt).2 fH fL cH' c bH' b e1 e1' as st' o' hfn0 (by rw [hrw]; exact hcm') hfbH hfb hbe hev e2 e2' hbe0
                                exact ⟨0, by simp only [onCutL, revMap] at hfindR ⊢; rw [hfindR]; exact cutOracle_of_all srcMod fH cH' bH' as emptyEnv eH0 st' o' hfbH hbeH0 hall⟩
                      obtain ⟨ft, hft⟩ := hFL o f2 (fun nm as st' o' f' hlt => (ih f' hlt).1 nm as st' o') hCutBwd h2
                      have hCutRen : ∀ cid as st' f',
                          onCutH (match revMap.find? (fun p => p.1 == cid) with | some (_, c') => c' | none => cid) as st' f' =
                          onCutL cid as st' f' := by
                        intro cid as st' f'; simp only [onCutL, onCutH]; cases revMap.find? (fun p => p.1 == cid) <;> rfl
                      rw [← evalSymTree_rename_eq (evalAirFn srcMod) onCutH onCutL revMap hCutRen tL, ← hEqT] at hft
                      obtain ⟨hSndH, _⟩ := symExecAirTree_sound srcMod dep fH (cps.map Prod.fst) inl
                        (initSymMap psH) [] 0 bH.insts bH.term tH (fun i => args[i]?) (fun _ => none) eH st
                        (initSymMap_agrees_any e0H psH args eH hdistH hbindH) (initSymMap_fresh psH)
                        (fun _ hm => by cases hm) (fun _ hm => by cases hm) htH
                      obtain ⟨_, hBH⟩ := hSndH (evalAirFn srcMod) onCutH (evalAirFn_mono srcMod) honHMono
                      exact hBH o ft (fun nm as st' o' f' _ h => ⟨f', h⟩)
                        (fun c b as e1 e1' st' o' f' _ hfb hbe _ hc => cutOracle_elim srcMod fH c b as e1 e1' st' o' f' hfb hbe hc) hft
    refine ⟨?_, ?_⟩
    · intro fnName args st o h2
      simp only [evalAirFn] at h2
      cases hfL : findFn? optMod fnName with
      | none =>
          simp only [hfL] at h2
          cases hfH : findFn? srcMod fnName with
          | none => exact ⟨0, by simp only [evalAirFn, hfH]; exact h2⟩
          | some fH =>
              obtain ⟨fL, hfL', _⟩ := (checkModFns_find_pair srcMod optMod wit srcMod.funcs optMod.funcs fnName hMod).1 fH hfH
              change findFn? optMod fnName = some fL at hfL'
              rw [hfL] at hfL'; cases hfL'
      | some fL =>
          obtain ⟨fH, hfH0, hfn⟩ := (checkModFns_find_pair srcMod optMod wit srcMod.funcs optMod.funcs fnName hMod).2 fL hfL
          have hfH : findFn? srcMod fnName = some fH := hfH0
          have hfn0 := hfn
          simp only [checkFnRefines_eq, Bool.and_eq_true, beq_iff_eq] at hfn
          obtain ⟨⟨⟨⟨⟨⟨⟨_, hplen⟩, hdistH⟩, hdistL⟩, _⟩, _⟩, _⟩, hblks⟩ := hfn
          cases hfHb : fH.blks with
          | nil => simp [hfHb] at hblks
          | cons bH0 _ =>
              cases hfLb : fL.blks with
              | nil => simp [hfHb, hfLb] at hblks
              | cons bL0 _ =>
                  simp only [hfL, hfLb] at h2
                  cases hbindL : envBindList emptyEnv fL.params args with
                  | none =>
                      simp only [hbindL] at h2
                      have hne : fH.params.length ≠ args.length := by
                        rw [hplen]; have his := envBindList_isSome_iff emptyEnv fL.params args
                        rw [hbindL] at his; simp at his; exact his
                      have hbindH : envBindList emptyEnv fH.params args = none := by
                        cases hb : envBindList emptyEnv fH.params args with
                        | none => rfl
                        | some _ => have his := envBindList_isSome_iff emptyEnv fH.params args; rw [hb] at his; exact absurd (beq_iff_eq.mp his.symm) hne
                      exact ⟨0, by simp only [evalAirFn, hfH, hfHb, hbindH]; exact h2⟩
                  | some eL0 =>
                      simp only [hbindL] at h2
                      have hlen : fH.params.length = args.length := by
                        rw [hplen]; have his := envBindList_isSome_iff emptyEnv fL.params args
                        rw [hbindL] at his; exact beq_iff_eq.mp his.symm
                      cases hbindH : envBindList emptyEnv fH.params args with
                      | none =>
                          have his := envBindList_isSome_iff emptyEnv fH.params args
                          rw [hbindH, hlen] at his; simp at his
                      | some eH0 =>
                          have hEqT : (let (cps, inl, dep) := resolveFnS1Wit wit fH fL
                              match symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 bH0.insts bH0.term,
                                    symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 bL0.insts bL0.term with
                              | some tH, some tL => tH = renameSymTreeCuts (cps.map (fun p => (p.2, p.1))) tL
                              | _, _ => False) := by
                            simp only [hfHb, hfLb] at hblks
                            generalize resolveFnS1Wit wit fH fL = rw at hblks ⊢; rcases rw with ⟨cps, inl, dep⟩; dsimp only at hblks ⊢
                            cases ht1 : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 bH0.insts bH0.term with
                            | none => simp [ht1] at hblks
                            | some t1 =>
                                cases ht2 : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 bL0.insts bL0.term with
                                | none => simp [ht1, ht2] at hblks
                                | some t2 => simp only [ht1, ht2, Bool.and_eq_true] at hblks; exact symTreeEq_eq _ _ hblks.1
                          obtain ⟨f1, hf1⟩ := hRunBlkB fH fL bH0 bL0 fH.params fL.params emptyEnv eH0 emptyEnv eL0 args st o hfn0 hdistH hdistL hbindH hbindL hEqT h2
                          exact ⟨f1, by simp only [evalAirFn, hfH, hfHb, hbindH]; exact hf1⟩
    · intro fH fL cH cL bH bL e0L eL args st o hfn hmem hbH hbL hbindL h2 e0H eH hbindH
      have hfn0 := hfn
      simp only [checkFnRefines_eq, Bool.and_eq_true] at hfn
      obtain ⟨_, hblks⟩ := hfn
      have hcp : varsDistinct bH.params = true ∧ varsDistinct bL.params = true ∧
          (let (cps, inl, dep) := resolveFnS1Wit wit fH fL
           match symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap bH.params) [] 0 bH.insts bH.term,
                 symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap bL.params) [] 0 bL.insts bL.term with
           | some tH, some tL => tH = renameSymTreeCuts (cps.map (fun p => (p.2, p.1))) tL
           | _, _ => False) := by
        generalize resolveFnS1Wit wit fH fL = rw at hmem hblks ⊢; rcases rw with ⟨cps, inl, dep⟩
        cases hfHb : fH.blks <;> cases hfLb : fL.blks <;> simp only [hfHb, hfLb] at hblks
        all_goals try contradiction
        cases ht1 : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 _ _ with
        | none => rw [ht1] at hblks; cases hblks
        | some _ =>
            cases ht2 : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 _ _ with
            | none => rw [ht1, ht2] at hblks; cases hblks
            | some _ =>
                rw [ht1, ht2] at hblks; simp only [Bool.and_eq_true, List.all_eq_true] at hblks
                have hc := hblks.2 (cH, cL) hmem
                simp only [checkCutPairRefines, hbH, hbL, Bool.and_eq_true] at hc
                refine ⟨hc.1.1.2, hc.1.2, ?_⟩
                dsimp only
                cases h1' : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap bH.params) [] 0 bH.insts bH.term with
                | none => rw [h1'] at hc; cases hc.2
                | some t1 =>
                    cases h2' : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap bL.params) [] 0 bL.insts bL.term with
                    | none => rw [h1', h2'] at hc; cases hc.2
                    | some t2 => rw [h1', h2'] at hc; exact symTreeEq_eq _ _ hc.2
      exact hRunBlkB fH fL bH bL bH.params bL.params e0H eH e0L eL args st o hfn0 hcp.1 hcp.2.1 hbindH hbindL hcp.2.2 h2
  intro fnName args st o
  exact ⟨fun ⟨f1, h1⟩ => (hFwdAll f1).1 fnName args st o h1,
         fun ⟨f2, h2⟩ => (hBwdAll f2).1 fnName args st o h2⟩

/-- Stage 1 Refinement Soundness Theorem (`checkStage1Mod = true -> RefinesModH2L`, 0 sorry!). -/
theorem checkStage1Mod_sound (srcMod optMod : AirMod) (wit : Stage1Witness)
    (hchk : checkStage1Mod srcMod optMod wit = true) :
    RefinesModH2L srcMod optMod := by
  intro fnName args tgtObs _ hNotUb hTgt
  have heq := checkStage1Mod_eval_eq srcMod optMod wit hchk fnName args {}
  refine ⟨tgtObs, ?_, ?_⟩
  · cases tgtObs with
    | fin o => exact (heq o).mpr hTgt
    | diverge =>
        intro f1
        cases hr : evalAirFn srcMod fnName args {} f1 with
        | timeout => rfl
        | done o =>
            obtain ⟨f2, hf2⟩ := (heq o).mp ⟨f1, hr⟩
            have h2 := hTgt f2
            rw [hf2] at h2; contradiction
  · cases tgtObs with
    | diverge => trivial
    | fin o =>
        cases o with
        | ub => exact absurd ((heq .ub).mpr hTgt) hNotUb
        | ret _ _ => exact ⟨rfl, rfl⟩
        | trap _ _ => exact ⟨rfl, rfl⟩

#print axioms checkStage1Mod_eval_eq
#print axioms checkStage1Mod_sound

end AlienTV
