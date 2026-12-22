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

/-- Untrusted witness entry for a compiler-split unchecked fixnum worker (e.g. `<fn>__fx`),
    whose owner link, fixnum parameter preconditions, and call-site invariants are all
    independently machine-checked by `checkStage1Mod`. -/
structure Stage1FxWorker where
  workerName : String
  ownerName : String
  fixParams : List Nat := []
  deriving Repr, BEq, DecidableEq

/-- Module-level Stage 1 witness. -/
structure Stage1Witness where
  fnNames : List String := []
  fnWits : List Stage1FnWitness := []
  fxWorkers : List Stage1FxWorker := []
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

/-! ### Verified Fixnum-Worker Call Normalization & Deterministic Base-Case Leaf Bypass -/

private theorem tvStrMap_find?_insert_eq {α : Type} (m : TvStrMap α) (k q : String) (v : α) :
    (m.insert k v).find? q = if q == k then some v else m.find? q := by
  simp only [TvStrMap.insert, TvStrMap.find?, NatMap.find?_insert]
  by_cases hqk : q = k
  · subst hqk; simp
  · have hqkb : (q == k) = false := beq_false_of_ne hqk
    simp only [hqkb, Bool.false_eq_true, ite_false]
    by_cases hh : (tvStrHash10 q == tvStrHash10 k) = true
    · simp only [hh, ite_true]
      have hheq : tvStrHash10 q = tvStrHash10 k := beq_iff_eq.mp hh
      rw [← hheq]
      cases hm : m.buckets.find? (tvStrHash10 q) with
      | none =>
          have hkq : (k == q) = false := beq_false_of_ne (Ne.symm hqk)
          simp [Option.getD, hkq]
      | some ps =>
          simp only [Option.getD_some, List.find?_cons]
          have hkq : (k == q) = false := beq_false_of_ne (Ne.symm hqk)
          simp only [hkq]
          have hfilt : (ps.filter (fun p => p.1 != k)).find? (fun p => p.1 == q) =
              ps.find? (fun p => p.1 == q) := by
            clear hm
            induction ps with
            | nil => rfl
            | cons p rest ih =>
                simp only [List.filter_cons, List.find?_cons]
                by_cases hpk : p.1 = k
                · have hpq : (p.1 == q) = false := by rw [hpk]; exact hkq
                  have hpkb : (p.1 != k) = false := by simp [hpk]
                  simp [hpkb, hpq, ih]
                · have hpkb : (p.1 != k) = true := bne_iff_ne.mpr hpk
                  simp only [hpkb, ite_true, List.find?_cons]
                  cases (p.1 == q) <;> simp [ih]
          rw [hfilt]
    · have hhf : (tvStrHash10 q == tvStrHash10 k) = false := Bool.eq_false_iff.mpr hh
      simp [hhf]

def buildFxWorkerMap : List Stage1FxWorker → TvStrMap Stage1FxWorker
  | [] => {}
  | w :: rest => (buildFxWorkerMap rest).insert w.workerName w

private theorem buildFxWorkerMap_find? (ws : List Stage1FxWorker) (nm : String) :
    (buildFxWorkerMap ws).find? nm = ws.find? (fun w => w.workerName == nm) := by
  induction ws with
  | nil => rfl
  | cons w rest ih =>
      simp only [buildFxWorkerMap, tvStrMap_find?_insert_eq, List.find?_cons]
      by_cases h : nm = w.workerName
      · subst h; simp
      · have h1 : (nm == w.workerName) = false := beq_false_of_ne h
        have h2 : (w.workerName == nm) = false := beq_false_of_ne (Ne.symm h)
        simp [h1, h2, ih]

private def Low3Args (fixParams : List Nat) (args : List Int64) : Prop :=
  ∀ i, i ∈ fixParams → ∃ v, args[i]? = some v ∧ (v &&& 7) = 0

private def exprFreshEffs (effIdx : Nat) : SymExpr → Bool
  | .const _ => true
  | .slot _ => true
  | .eff j => j < effIdx
  | .un _ a => exprFreshEffs effIdx a
  | .bin _ a b => exprFreshEffs effIdx a && exprFreshEffs effIdx b
  | .select c t f => exprFreshEffs effIdx c && exprFreshEffs effIdx t && exprFreshEffs effIdx f

private theorem exprFreshEffs_sound (effIdx : Nat) : ∀ e, exprFreshEffs effIdx e = true → FreshEffs effIdx e
  | .const _, _ => trivial
  | .slot _, _ => trivial
  | .eff j, h => by simpa [exprFreshEffs, FreshEffs] using h
  | .un _ a, h => exprFreshEffs_sound effIdx a h
  | .bin _ a b, h => by
      simp only [exprFreshEffs, Bool.and_eq_true] at h
      exact ⟨exprFreshEffs_sound effIdx a h.1, exprFreshEffs_sound effIdx b h.2⟩
  | .select c t f, h => by
      simp only [exprFreshEffs, Bool.and_eq_true] at h
      exact ⟨exprFreshEffs_sound effIdx c h.1.1, exprFreshEffs_sound effIdx t h.1.2, exprFreshEffs_sound effIdx f h.2⟩

private def exprDefined (nParams effIdx : Nat) : SymExpr → Bool
  | .const _ => true
  | .slot i => i < nParams
  | .eff j => j < effIdx
  | .un _ a => exprDefined nParams effIdx a
  | .bin _ a b => exprDefined nParams effIdx a && exprDefined nParams effIdx b
  | .select c t f => exprDefined nParams effIdx c && exprDefined nParams effIdx t && exprDefined nParams effIdx f

private theorem exprDefined_fresh (nParams effIdx : Nat) : ∀ e, exprDefined nParams effIdx e = true → FreshEffs effIdx e
  | .const _, _ => trivial
  | .slot _, _ => trivial
  | .eff j, h => by simpa [exprDefined, FreshEffs] using h
  | .un _ a, h => exprDefined_fresh nParams effIdx a h
  | .bin _ a b, h => by
      simp only [exprDefined, Bool.and_eq_true] at h
      exact ⟨exprDefined_fresh nParams effIdx a h.1, exprDefined_fresh nParams effIdx b h.2⟩
  | .select c t f, h => by
      simp only [exprDefined, Bool.and_eq_true] at h
      exact ⟨exprDefined_fresh nParams effIdx c h.1.1, exprDefined_fresh nParams effIdx t h.1.2, exprDefined_fresh nParams effIdx f h.2⟩

private theorem exprDefined_eval (slots effEnv : Nat → Option Int64) (nParams effIdx : Nat)
    (hs : ∀ i, i < nParams → (slots i).isSome = true)
    (he : ∀ j, j < effIdx → (effEnv j).isSome = true) :
    ∀ e, exprDefined nParams effIdx e = true → ∃ v, evalSym slots effEnv e = some v
  | .const k, _ => ⟨k, rfl⟩
  | .slot i, h => by
      have hi : i < nParams := by simpa [exprDefined] using h
      have hsi := hs i hi
      cases hsv : slots i with
      | none => simp [hsv] at hsi
      | some v => exact ⟨v, by simp [evalSym, hsv]⟩
  | .eff j, h => by
      have hj : j < effIdx := by simpa [exprDefined] using h
      have hej := he j hj
      cases hev : effEnv j with
      | none => simp [hev] at hej
      | some v => exact ⟨v, by simp [evalSym, hev]⟩
  | .un op a, h => by
      obtain ⟨va, hva⟩ := exprDefined_eval slots effEnv nParams effIdx hs he a h
      exact ⟨evalPureUn op va, by simp [evalSym, hva]⟩
  | .bin op a b, h => by
      simp only [exprDefined, Bool.and_eq_true] at h
      obtain ⟨va, hva⟩ := exprDefined_eval slots effEnv nParams effIdx hs he a h.1
      obtain ⟨vb, hvb⟩ := exprDefined_eval slots effEnv nParams effIdx hs he b h.2
      exact ⟨evalPureBin op va vb, by simp [evalSym, hva, hvb]⟩
  | .select c t f, h => by
      simp only [exprDefined, Bool.and_eq_true] at h
      obtain ⟨vc, hvc⟩ := exprDefined_eval slots effEnv nParams effIdx hs he c h.1.1
      obtain ⟨vt, hvt⟩ := exprDefined_eval slots effEnv nParams effIdx hs he t h.1.2
      obtain ⟨vf, hvf⟩ := exprDefined_eval slots effEnv nParams effIdx hs he f h.2
      exact ⟨if vc != 0 then vt else vf, by simp [evalSym, hvc, hvt, hvf]⟩

private theorem exprDefined_list_eval (slots effEnv : Nat → Option Int64) (nParams effIdx : Nat)
    (hs : ∀ i, i < nParams → (slots i).isSome = true)
    (he : ∀ j, j < effIdx → (effEnv j).isSome = true)
    (es : List SymExpr) (hd : es.all (exprDefined nParams effIdx) = true) :
    ∃ vs, es.mapM (evalSym slots effEnv) = some vs ∧ vs.length = es.length := by
  induction es with
  | nil => exact ⟨[], rfl, rfl⟩
  | cons e rest ih =>
      simp only [List.all_cons, Bool.and_eq_true] at hd
      obtain ⟨v, hv⟩ := exprDefined_eval slots effEnv nParams effIdx hs he e hd.1
      obtain ⟨vs, hvs, hlen⟩ := ih hd.2
      exact ⟨v :: vs, by simp [List.mapM_cons, hv, hvs], by simp [hlen]⟩

private theorem evalSym_update_fresh (slots effEnv : Nat → Option Int64) (k : Nat) (v : Int64) :
    ∀ e, FreshEffs k e →
      evalSym slots (fun j => if j == k then some v else effEnv j) e = evalSym slots effEnv e
  | .const _, _ => rfl
  | .slot _, _ => rfl
  | .eff j, h => by
      have hne : (j == k) = false := beq_false_of_ne (Nat.ne_of_lt h)
      simp [evalSym, hne]
  | .un _ a, h => by simp only [evalSym, evalSym_update_fresh slots effEnv k v a h]
  | .bin _ a b, h => by
      simp only [evalSym, evalSym_update_fresh slots effEnv k v a h.1, evalSym_update_fresh slots effEnv k v b h.2]
  | .select c t f, h => by
      simp only [evalSym, evalSym_update_fresh slots effEnv k v c h.1,
        evalSym_update_fresh slots effEnv k v t h.2.1, evalSym_update_fresh slots effEnv k v f h.2.2]

private theorem low3FactsHold_update (slots effEnv : Nat → Option Int64) (k : Nat) (v : Int64)
    (facts : List SymExpr) (hf : Low3FactsHold slots effEnv facts) (hfr : ∀ e, e ∈ facts → FreshEffs k e) :
    Low3FactsHold slots (fun j => if j == k then some v else effEnv j) facts := by
  intro e hm
  obtain ⟨ev, hev, h0⟩ := hf e hm
  exact ⟨ev, (evalSym_update_fresh slots effEnv k v e (hfr e hm)).trans hev, h0⟩

private theorem effEnv_update_def (effEnv : Nat → Option Int64) (k : Nat) (v : Int64)
    (he : ∀ j, j < k → (effEnv j).isSome = true) :
    ∀ j, j < k + 1 → (if j == k then some v else effEnv j).isSome = true := by
  intro j hj
  by_cases hjk : j = k
  · subst hjk; simp
  · have hne : (j == k) = false := beq_false_of_ne hjk
    simp only [hne, Bool.false_eq_true, ite_false]
    exact he j (by omega)

private def extractAnd7Tree? : SymExpr → Option SymExpr
  | .bin .bitAnd x (.const k) => if k == 7 then some x else none
  | .bin .bitAnd (.const k) x => if k == 7 then some x else none
  | _ => none

private theorem extractAnd7Tree_sound (slots effEnv : Nat → Option Int64) (a x : SymExpr)
    (hext : extractAnd7Tree? a = some x) (hz : evalSym slots effEnv a = some 0) :
    ∃ v, evalSym slots effEnv x = some v ∧ (v &&& 7) = 0 := by
  unfold extractAnd7Tree? at hext
  split at hext
  · rename_i x0 k
    split at hext
    · rename_i hk; cases hext; have hk7 := beq_iff_eq.mp hk; subst hk7
      simp only [evalSym] at hz
      cases hx : evalSym slots effEnv x with
      | none => simp [hx] at hz
      | some vx => simp only [hx, evalPureBin, tvAnd64, Option.some.injEq] at hz; exact ⟨vx, rfl, hz⟩
    · cases hext
  · rename_i _ k x0
    split at hext
    · rename_i hk; cases hext; have hk7 := beq_iff_eq.mp hk; subst hk7
      simp only [evalSym] at hz
      cases hx : evalSym slots effEnv x with
      | none => simp [hx] at hz
      | some vx =>
          simp only [hx, evalPureBin, tvAnd64, Option.some.injEq] at hz
          have hcomm : (vx &&& 7) = (7 &&& vx) := Int64.toBitVec_inj.mp (BitVec.and_comm _ _)
          exact ⟨vx, rfl, hcomm.trans hz⟩
    · cases hext
  · cases hext

private def addTreeBranchFacts (effIdx : Nat) (cond : SymExpr) (taken : Bool) (facts : List SymExpr) : List SymExpr :=
  if !taken then
    match extractAnd7Tree? cond with
    | some x => if exprFreshEffs effIdx x then x :: facts else facts
    | none => (addCondFacts cond false facts).filter (exprFreshEffs effIdx)
  else (addCondFacts cond true facts).filter (exprFreshEffs effIdx)

private theorem addTreeBranchFacts_sound (slots effEnv : Nat → Option Int64) (effIdx : Nat)
    (cond : SymExpr) (cv : Int64) (taken : Bool) (facts : List SymExpr)
    (hf : Low3FactsHold slots effEnv facts)
    (hc : evalSym slots effEnv cond = some cv)
    (ht : (cv != 0) = taken) :
    Low3FactsHold slots effEnv (addTreeBranchFacts effIdx cond taken facts) := by
  have hFilt : ∀ t, (cv != 0) = t → Low3FactsHold slots effEnv ((addCondFacts cond t facts).filter (exprFreshEffs effIdx)) := by
    intro t htt e he
    exact addCondFacts_sound slots effEnv cond cv t facts hf hc htt e (List.mem_filter.mp he).1
  unfold addTreeBranchFacts
  cases taken with
  | true => simp only [Bool.not_true, Bool.false_eq_true, ite_false]; exact hFilt true ht
  | false =>
      simp only [Bool.not_false, ite_true]
      cases hext : extractAnd7Tree? cond with
      | none => exact hFilt false ht
      | some x =>
          have hcv0 : cv = 0 := by
            by_cases h0 : cv = 0
            · exact h0
            · have : (cv != 0) = true := bne_iff_ne.mpr h0; rw [this] at ht; cases ht
          subst hcv0
          cases hfx : exprFreshEffs effIdx x with
          | false => simp only [hfx, Bool.false_eq_true, ite_false]; exact hf
          | true =>
              simp only [hfx, ite_true]
              intro e he; cases he with
              | head => exact extractAnd7Tree_sound slots effEnv cond x hext hc
              | tail _ hm => exact hf e hm

private theorem addTreeBranchFacts_fresh (effIdx : Nat) (cond : SymExpr) (taken : Bool) (facts : List SymExpr)
    (hfr : ∀ e, e ∈ facts → FreshEffs effIdx e) :
    ∀ e, e ∈ addTreeBranchFacts effIdx cond taken facts → FreshEffs effIdx e := by
  unfold addTreeBranchFacts
  cases taken with
  | true =>
      intro e he; simp only [Bool.not_true, Bool.false_eq_true, ite_false, List.mem_filter] at he
      exact exprFreshEffs_sound effIdx e he.2
  | false =>
      intro e he; simp only [Bool.not_false, ite_true] at he
      cases hext : extractAnd7Tree? cond with
      | none =>
          simp only [hext, List.mem_filter] at he; exact exprFreshEffs_sound effIdx e he.2
      | some x =>
          simp only [hext] at he
          cases hfx : exprFreshEffs effIdx x with
          | false => simp only [hfx, Bool.false_eq_true, ite_false] at he; exact hfr e he
          | true =>
              simp only [hfx, ite_true] at he
              cases he with
              | head => exact exprFreshEffs_sound effIdx _ hfx
              | tail _ hm => exact hfr e hm

private def substSymExprEff (k : Nat) (rep : SymExpr) : SymExpr → SymExpr
  | .const c => .const c
  | .slot i => .slot i
  | .eff j => if j == k then rep else .eff j
  | .un op a => normUn op (substSymExprEff k rep a)
  | .bin op a b => normBin op (substSymExprEff k rep a) (substSymExprEff k rep b)
  | .select c t f => .select (substSymExprEff k rep c) (substSymExprEff k rep t) (substSymExprEff k rep f)

private def pureContDefined (nParams effIdx : Nat) : SymTree → Bool
  | .ret vs => vs.all (exprDefined nParams effIdx)
  | .trap _ => true
  | .jmp _ as => as.all (exprDefined nParams effIdx)
  | .tailcall _ as => as.all (exprDefined nParams effIdx)
  | .branch c t f => exprDefined nParams effIdx c && pureContDefined nParams effIdx t && pureContDefined nParams effIdx f
  | _ => false

private def substSymTreeEff (k : Nat) (rep : SymExpr) : SymTree → SymTree
  | .ret vs => .ret (vs.map (substSymExprEff k rep))
  | .trap tk => .trap tk
  | .tailcall c as => .tailcall c (as.map (substSymExprEff k rep))
  | .jmp b as => .jmp b (as.map (substSymExprEff k rep))
  | .branch c t f => .branch (substSymExprEff k rep c) (substSymTreeEff k rep t) (substSymTreeEff k rep f)
  | t => t

private theorem evalSym_substSymExprEff_def (slots effEnv : Nat → Option Int64)
    (nParams k : Nat) (rep : SymExpr) (v : Int64)
    (hs : ∀ i, i < nParams → (slots i).isSome = true)
    (he : ∀ j, j < k → (effEnv j).isSome = true)
    (hrep : evalSym slots effEnv rep = some v) :
    ∀ e, exprDefined nParams (k + 1) e = true →
      ∃ val, evalSym slots (fun j => if j == k then some v else effEnv j) e = some val ∧
             evalSym slots effEnv (substSymExprEff k rep e) = some val
  | .const c, _ => ⟨c, rfl, rfl⟩
  | .slot i, h => by
      have hi : i < nParams := by simpa [exprDefined] using h
      have hsi := hs i hi
      cases hsv : slots i with
      | none => simp [hsv] at hsi
      | some w => exact ⟨w, by simp [evalSym, hsv], by simp [substSymExprEff, evalSym, hsv]⟩
  | .eff j, h => by
      have hj : j < k + 1 := by simpa [exprDefined] using h
      by_cases hjk : j = k
      · subst hjk; exact ⟨v, by simp [evalSym], by simp [substSymExprEff, hrep]⟩
      · have hne : (j == k) = false := beq_false_of_ne hjk
        have hej := he j (by omega)
        cases hev : effEnv j with
        | none => simp [hev] at hej
        | some w => exact ⟨w, by simp [evalSym, hne, hev], by simp [substSymExprEff, hne, evalSym, hev]⟩
  | .un op a, h => by
      obtain ⟨va, h1, h2⟩ := evalSym_substSymExprEff_def slots effEnv nParams k rep v hs he hrep a h
      exact ⟨evalPureUn op va, by rw [evalSym, h1]; rfl, evalSym_normUn slots effEnv op _ va h2⟩
  | .bin op a b, h => by
      simp only [exprDefined, Bool.and_eq_true] at h
      obtain ⟨va, ha1, ha2⟩ := evalSym_substSymExprEff_def slots effEnv nParams k rep v hs he hrep a h.1
      obtain ⟨vb, hb1, hb2⟩ := evalSym_substSymExprEff_def slots effEnv nParams k rep v hs he hrep b h.2
      exact ⟨evalPureBin op va vb, by rw [evalSym, ha1, hb1], evalSym_normBin slots effEnv op _ _ va vb ha2 hb2⟩
  | .select c t f, h => by
      simp only [exprDefined, Bool.and_eq_true] at h
      obtain ⟨vc, hc1, hc2⟩ := evalSym_substSymExprEff_def slots effEnv nParams k rep v hs he hrep c h.1.1
      obtain ⟨vt, ht1, ht2⟩ := evalSym_substSymExprEff_def slots effEnv nParams k rep v hs he hrep t h.1.2
      obtain ⟨vf, hf1, hf2⟩ := evalSym_substSymExprEff_def slots effEnv nParams k rep v hs he hrep f h.2
      exact ⟨if vc != 0 then vt else vf, by rw [evalSym, hc1, ht1, hf1], by rw [substSymExprEff, evalSym, hc2, ht2, hf2]⟩

private theorem list_mapM_subst_def (slots effEnv : Nat → Option Int64)
    (nParams k : Nat) (rep : SymExpr) (v : Int64)
    (hs : ∀ i, i < nParams → (slots i).isSome = true)
    (he : ∀ j, j < k → (effEnv j).isSome = true)
    (hrep : evalSym slots effEnv rep = some v)
    (es : List SymExpr) (hd : es.all (exprDefined nParams (k + 1)) = true) :
    es.mapM (evalSym slots (fun j => if j == k then some v else effEnv j)) =
    (es.map (substSymExprEff k rep)).mapM (evalSym slots effEnv) := by
  induction es with
  | nil => rfl
  | cons e rest ih =>
      simp only [List.all_cons, Bool.and_eq_true] at hd
      obtain ⟨val, h1, h2⟩ := evalSym_substSymExprEff_def slots effEnv nParams k rep v hs he hrep e hd.1
      simp only [List.map_cons, List.mapM_cons, h1, h2, ih hd.2]

private theorem evalSymTree_substSymTreeEff
    (onCall : String → List Int64 → AirState → Nat → EvalRes)
    (onCut : BlockId → List Int64 → AirState → Nat → EvalRes)
    (slots effEnv : Nat → Option Int64) (nParams k : Nat) (rep : SymExpr) (v : Int64)
    (hs : ∀ i, i < nParams → (slots i).isSome = true)
    (he : ∀ j, j < k → (effEnv j).isSome = true)
    (hrep : evalSym slots effEnv rep = some v)
    (cont : SymTree) (hd : pureContDefined nParams (k + 1) cont = true) (st : AirState) (fuel : Nat) :
    evalSymTree onCall onCut slots (k + 1) (fun j => if j == k then some v else effEnv j) cont st fuel =
    evalSymTree onCall onCut slots k effEnv (substSymTreeEff k rep cont) st fuel := by
  induction cont with
  | ret vs =>
      simp only [pureContDefined] at hd
      simp only [substSymTreeEff, evalSymTree, list_mapM_subst_def slots effEnv nParams k rep v hs he hrep vs hd]
  | trap tk => rfl
  | tailcall c as =>
      simp only [pureContDefined] at hd
      cases fuel <;> simp only [substSymTreeEff, evalSymTree, list_mapM_subst_def slots effEnv nParams k rep v hs he hrep as hd]
  | jmp b as =>
      simp only [pureContDefined] at hd
      cases fuel <;> simp only [substSymTreeEff, evalSymTree, list_mapM_subst_def slots effEnv nParams k rep v hs he hrep as hd]
  | branch c t f iht ihf =>
      simp only [pureContDefined, Bool.and_eq_true] at hd
      obtain ⟨vc, hc1, hc2⟩ := evalSym_substSymExprEff_def slots effEnv nParams k rep v hs he hrep c hd.1.1
      simp only [substSymTreeEff, evalSymTree, hc1, hc2]
      by_cases hnz : (vc != 0)
      · simp only [hnz, ite_true]; exact iht hd.1.2
      · simp only [hnz]; exact ihf hd.2
  | eff _ _ | letJoin _ _ => simp [pureContDefined] at hd

private theorem list_mapM_getElem? {α β : Type} (f : α → Option β) (xs : List α) (ys : List β)
    (hm : xs.mapM f = some ys) (i : Nat) (x : α) (hx : xs[i]? = some x) :
    ∃ y, ys[i]? = some y ∧ f x = some y := by
  induction xs generalizing ys i with
  | nil => simp at hx
  | cons a rest ih =>
      simp only [List.mapM_cons] at hm
      cases ha : f a with
      | none => simp [ha] at hm
      | some b =>
          cases hr : rest.mapM f with
          | none => simp [ha, hr] at hm
          | some bs =>
              simp only [ha, hr, Option.pure_def, Option.bind_eq_bind, Option.bind_some, Option.some.injEq] at hm
              subst hm
              cases i with
              | zero => simp at hx; subst hx; exact ⟨b, rfl, ha⟩
              | succ i' => exact ih bs hr i' (by simpa using hx)

/-- Check and normalize every call/tailcall to a registered fixnum worker `w -> w.ownerName`,
    ONLY when every `i ∈ w.fixParams` is provably `exprLow3Zero facts args[i]`. Fails closed (`none`) otherwise! -/
def normFxWorkerCalls (wMap : TvStrMap Stage1FxWorker) : Nat → List SymExpr → SymTree → Option SymTree
  | _, _, .ret vs => some (.ret vs)
  | _, _, .trap k => some (.trap k)
  | _, _, .jmp cid as => some (.jmp cid as)
  | _, facts, .tailcall callee as =>
      match wMap.find? callee with
      | some w =>
          if w.fixParams.all (fun i => match as[i]? with | some e => exprLow3Zero facts e | none => false)
          then some (.tailcall w.ownerName as)
          else none
      | none => some (.tailcall callee as)
  | effIdx, facts, .branch c t f =>
      match normFxWorkerCalls wMap effIdx (addTreeBranchFacts effIdx c true facts) t,
            normFxWorkerCalls wMap effIdx (addTreeBranchFacts effIdx c false facts) f with
      | some t', some f' => some (.branch c t' f')
      | _, _ => none
  | effIdx, facts, .letJoin l c =>
      match normFxWorkerCalls wMap effIdx facts l, normFxWorkerCalls wMap (effIdx + 1) facts c with
      | some l', some c' => some (.letJoin l' c')
      | _, _ => none
  | effIdx, facts, .eff e next =>
      match e with
      | .call callee as =>
          match wMap.find? callee with
          | some w =>
              if w.fixParams.all (fun i => match as[i]? with | some e => exprLow3Zero facts e | none => false)
              then (normFxWorkerCalls wMap (effIdx + 1) facts next).map (.eff (.call w.ownerName as))
              else none
          | none => (normFxWorkerCalls wMap (effIdx + 1) facts next).map (.eff (.call callee as))
      | .checkTag ev tag =>
          let facts' := if tag == 0 && exprFreshEffs effIdx ev then ev :: facts else facts
          (normFxWorkerCalls wMap (effIdx + 1) facts' next).map (.eff e)
      | _ => (normFxWorkerCalls wMap (effIdx + 1) facts next).map (.eff e)

private theorem low3Args_of_check (slots effEnv : Nat → Option Int64) (facts : List SymExpr)
    (hf : Low3FactsHold slots effEnv facts) (fixPs : List Nat) (as : List SymExpr) (vs : List Int64)
    (hmap : as.mapM (evalSym slots effEnv) = some vs)
    (hchk : fixPs.all (fun i => match as[i]? with | some e => exprLow3Zero facts e | none => false) = true) :
    Low3Args fixPs vs := by
  intro i hi
  simp only [List.all_eq_true] at hchk
  have hci := hchk i hi
  cases ha : as[i]? with
  | none => simp [ha] at hci
  | some e =>
      simp only [ha] at hci
      obtain ⟨v, hv, hev⟩ := list_mapM_getElem? (evalSym slots effEnv) as vs hmap i e ha
      exact ⟨v, hv, exprLow3Zero_sound slots effEnv facts hf e v hev hci⟩

private theorem checkTag0_facts (slots effEnv : Nat → Option Int64) (effIdx tag : Nat) (ev : SymExpr) (vv : Int64)
    (facts : List SymExpr) (hfa : Low3FactsHold slots effEnv facts) (hfr : ∀ e, e ∈ facts → FreshEffs effIdx e)
    (hv : evalSym slots effEnv ev = some vv) (htag : ((vv.toUInt64 &&& 7).toNat != tag) = false) :
    Low3FactsHold slots effEnv (if tag == 0 && exprFreshEffs effIdx ev then ev :: facts else facts) ∧
    (∀ x, x ∈ (if tag == 0 && exprFreshEffs effIdx ev then ev :: facts else facts) → FreshEffs effIdx x) := by
  cases hcond : (tag == 0 && exprFreshEffs effIdx ev) with
  | false => simp only [Bool.false_eq_true, ite_false]; exact ⟨hfa, hfr⟩
  | true =>
      simp only [ite_true]
      simp only [Bool.and_eq_true, beq_iff_eq] at hcond
      have ht0 : tag = 0 := hcond.1; subst ht0
      have hlow0 : (vv &&& 7) = 0 := by
        have hn0 : (vv.toUInt64 &&& 7).toNat = 0 := by
          by_cases h0 : (vv.toUInt64 &&& 7).toNat = 0
          · exact h0
          · have : ((vv.toUInt64 &&& 7).toNat != 0) = true := bne_iff_ne.mpr h0; rw [this] at htag; cases htag
        apply Int64.toBitVec_inj.mp; apply BitVec.eq_of_toNat_eq
        exact hn0
      refine ⟨fun x hx => by cases hx with | head => exact ⟨vv, hv, hlow0⟩ | tail _ hm => exact hfa x hm,
              fun x hx => by cases hx with | head => exact exprFreshEffs_sound effIdx ev hcond.2 | tail _ hm => exact hfr x hm⟩

private theorem evalSymTree_eff_noncall
    (e : SymEff) (hne1 : ∀ c as, e ≠ .call c as) (hne2 : ∀ ev t, e ≠ .checkTag ev t)
    (onCall1 onCall2 : String → List Int64 → AirState → Nat → EvalRes)
    (onCut : BlockId → List Int64 → AirState → Nat → EvalRes)
    (slots effEnv : Nat → Option Int64) (effIdx : Nat) (next1 next2 : SymTree) (st : AirState) (o : Obs) (f1 : Nat)
    (hstep : ∀ v st', evalSymTree onCall1 onCut slots (effIdx + 1) (fun j => if j == effIdx then some v else effEnv j) next1 st' f1 = .done o →
      ∃ f2, evalSymTree onCall2 onCut slots (effIdx + 1) (fun j => if j == effIdx then some v else effEnv j) next2 st' f2 = .done o)
    (hev : evalSymTree onCall1 onCut slots effIdx effEnv (.eff e next1) st f1 = .done o) :
    ∃ f2, evalSymTree onCall2 onCut slots effIdx effEnv (.eff e next2) st f2 = .done o := by
  cases e with
  | call c as => exact absurd rfl (hne1 c as)
  | checkTag ev t => exact absurd rfl (hne2 ev t)
  | divS ea eb =>
      simp only [evalSymTree] at hev ⊢
      cases ha : evalSym slots effEnv ea <;> cases hb : evalSym slots effEnv eb <;> simp only [ha, hb] at hev ⊢
      all_goals try exact ⟨0, hev⟩
      rename_i va vb; cases hz : (vb == 0) <;> simp only [hz, Bool.false_eq_true, ite_false, ite_true] at hev ⊢
      · exact hstep _ _ hev
      · exact ⟨0, hev⟩
  | remS ea eb =>
      simp only [evalSymTree] at hev ⊢
      cases ha : evalSym slots effEnv ea <;> cases hb : evalSym slots effEnv eb <;> simp only [ha, hb] at hev ⊢
      all_goals try exact ⟨0, hev⟩
      rename_i va vb; cases hz : (vb == 0) <;> simp only [hz, Bool.false_eq_true, ite_false, ite_true] at hev ⊢
      · exact hstep _ _ hev
      · exact ⟨0, hev⟩
  | checkBounds ei el =>
      simp only [evalSymTree] at hev ⊢
      cases hi : evalSym slots effEnv ei <;> cases hl : evalSym slots effEnv el <;> simp only [hi, hl] at hev ⊢
      all_goals try exact ⟨0, hev⟩
      rename_i vi vl; cases hb : (decide (vi.toInt < 0) || decide (vi.toInt ≥ vl.toInt)) <;> simp only [hb, Bool.false_eq_true, ite_false, ite_true] at hev ⊢
      · exact hstep _ _ hev
      · exact ⟨0, hev⟩
  | load ea w =>
      simp only [evalSymTree] at hev ⊢
      cases ha : evalSym slots effEnv ea <;> simp only [ha] at hev ⊢
      · exact ⟨0, hev⟩
      · exact hstep _ _ hev
  | store ea ev w =>
      simp only [evalSymTree] at hev ⊢
      cases ha : evalSym slots effEnv ea <;> cases hv : evalSym slots effEnv ev <;> simp only [ha, hv] at hev ⊢
      all_goals try exact ⟨0, hev⟩
      exact hstep _ _ hev
  | callRt sym eargs =>
      simp only [evalSymTree] at hev ⊢
      cases hm : eargs.mapM (evalSym slots effEnv) <;> simp only [hm] at hev ⊢
      · exact ⟨0, hev⟩
      · exact hstep _ _ hev
  | printI64 ev =>
      simp only [evalSymTree] at hev ⊢
      cases hv : evalSym slots effEnv ev <;> simp only [hv] at hev ⊢
      · exact ⟨0, hev⟩
      · exact hstep _ _ hev
  | allocFresh ev =>
      simp only [evalSymTree] at hev ⊢
      cases hv : evalSym slots effEnv ev <;> simp only [hv] at hev ⊢
      · exact ⟨0, hev⟩
      · exact hstep _ _ hev
  | reuseInPlace eb _ =>
      simp only [evalSymTree] at hev ⊢
      cases hb : evalSym slots effEnv eb <;> simp only [hb] at hev ⊢
      · exact ⟨0, hev⟩
      · exact hstep _ _ hev

private theorem evalSymTree_normFxWorkerCalls_dir
    (ws : List Stage1FxWorker) (fwd : Bool)
    (onCall1 onCall2 : String → List Int64 → AirState → Nat → EvalRes)
    (onCut : BlockId → List Int64 → AirState → Nat → EvalRes)
    (hMono2 : ∀ nm as st o f1 f2, f1 ≤ f2 → onCall2 nm as st f1 = .done o → onCall2 nm as st f2 = .done o)
    (hMonoCut : ∀ c as st o f1 f2, f1 ≤ f2 → onCut c as st f1 = .done o → onCut c as st f2 = .done o)
    (hReg : ∀ nm as st o f1, ws.find? (fun w => w.workerName == nm) = none →
      onCall1 nm as st f1 = .done o → ∃ f2, onCall2 nm as st f2 = .done o)
    (hWrk : ∀ w as st o f1, ws.find? (fun x => x.workerName == w.workerName) = some w →
      Low3Args w.fixParams as →
      onCall1 (if fwd then w.workerName else w.ownerName) as st f1 = .done o →
      ∃ f2, onCall2 (if fwd then w.ownerName else w.workerName) as st f2 = .done o)
    (tL : SymTree) :
    ∀ slots effIdx effEnv facts tL' st o f1,
      Low3FactsHold slots effEnv facts →
      (∀ e, e ∈ facts → FreshEffs effIdx e) →
      normFxWorkerCalls (buildFxWorkerMap ws) effIdx facts tL = some tL' →
      evalSymTree onCall1 onCut slots effIdx effEnv (if fwd then tL else tL') st f1 = .done o →
      ∃ f2, evalSymTree onCall2 onCut slots effIdx effEnv (if fwd then tL' else tL) st f2 = .done o := by
  induction tL with
  | ret vs =>
      intro slots effIdx effEnv facts tL' st o f1 _ _ hn hev
      simp [normFxWorkerCalls] at hn; subst hn; cases fwd <;> exact ⟨f1, hev⟩
  | trap k =>
      intro slots effIdx effEnv facts tL' st o f1 _ _ hn hev
      simp [normFxWorkerCalls] at hn; subst hn; cases fwd <;> exact ⟨f1, hev⟩
  | jmp cid as =>
      intro slots effIdx effEnv facts tL' st o f1 _ _ hn hev
      simp [normFxWorkerCalls] at hn; subst hn; cases fwd <;> exact ⟨f1, hev⟩
  | tailcall callee as =>
      intro slots effIdx effEnv facts tL' st o f1 hfa _ hn hev
      simp only [normFxWorkerCalls, buildFxWorkerMap_find?] at hn
      cases hfw : ws.find? (fun w => w.workerName == callee) with
      | none =>
          simp only [hfw, Option.some.injEq] at hn; subst hn
          cases f1 with
          | zero => cases fwd <;> simp [evalSymTree] at hev
          | succ f1' =>
              cases fwd <;> simp only [ite_true, Bool.false_eq_true, ite_false] at hev ⊢
              · cases hmap : as.mapM (evalSym slots effEnv) with
                | none => simp [evalSymTree, hmap] at hev; exact ⟨1, by simp [evalSymTree, hmap, hev]⟩
                | some vs =>
                    simp only [evalSymTree, hmap] at hev
                    obtain ⟨f2, hf2⟩ := hReg callee vs st o f1' hfw hev
                    exact ⟨f2 + 1, by simp [evalSymTree, hmap, hf2]⟩
              · cases hmap : as.mapM (evalSym slots effEnv) with
                | none => simp [evalSymTree, hmap] at hev; exact ⟨1, by simp [evalSymTree, hmap, hev]⟩
                | some vs =>
                    simp only [evalSymTree, hmap] at hev
                    obtain ⟨f2, hf2⟩ := hReg callee vs st o f1' hfw hev
                    exact ⟨f2 + 1, by simp [evalSymTree, hmap, hf2]⟩
      | some w =>
          simp only [hfw] at hn
          cases hchk : w.fixParams.all (fun i => match as[i]? with | some e => exprLow3Zero facts e | none => false) with
          | false => simp [hchk] at hn
          | true =>
              simp only [hchk, ite_true, Option.some.injEq] at hn; subst hn
              have hwn : w.workerName = callee := beq_iff_eq.mp (List.find?_some (p := fun (x : Stage1FxWorker) => x.workerName == callee) hfw)
              subst hwn
              cases f1 with
              | zero => cases fwd <;> simp [evalSymTree] at hev
              | succ f1' =>
                  cases fwd with
                  | true =>
                      simp only [ite_true] at hev ⊢
                      cases hmap : as.mapM (evalSym slots effEnv) with
                      | none => simp [evalSymTree, hmap] at hev; exact ⟨1, by simp [evalSymTree, hmap, hev]⟩
                      | some vs =>
                          simp only [evalSymTree, hmap] at hev
                          obtain ⟨f2, hf2⟩ := hWrk w vs st o f1' hfw (low3Args_of_check slots effEnv facts hfa w.fixParams as vs hmap hchk) hev
                          simp only [ite_true] at hf2
                          exact ⟨f2 + 1, by simp [evalSymTree, hmap, hf2]⟩
                  | false =>
                      simp only [Bool.false_eq_true, ite_false] at hev ⊢
                      cases hmap : as.mapM (evalSym slots effEnv) with
                      | none => simp [evalSymTree, hmap] at hev; exact ⟨1, by simp [evalSymTree, hmap, hev]⟩
                      | some vs =>
                          simp only [evalSymTree, hmap] at hev
                          obtain ⟨f2, hf2⟩ := hWrk w vs st o f1' hfw (low3Args_of_check slots effEnv facts hfa w.fixParams as vs hmap hchk) hev
                          simp only [Bool.false_eq_true, ite_false] at hf2
                          exact ⟨f2 + 1, by simp [evalSymTree, hmap, hf2]⟩
  | branch c t f iht ihf =>
      intro slots effIdx effEnv facts tL' st o f1 hfa hfr hn hev
      simp only [normFxWorkerCalls] at hn
      cases hnt : normFxWorkerCalls (buildFxWorkerMap ws) effIdx (addTreeBranchFacts effIdx c true facts) t with
      | none => simp [hnt] at hn
      | some t' =>
          cases hnf : normFxWorkerCalls (buildFxWorkerMap ws) effIdx (addTreeBranchFacts effIdx c false facts) f with
          | none => simp [hnt, hnf] at hn
          | some f' =>
              simp only [hnt, hnf, Option.some.injEq] at hn; subst hn
              have hif1 : (if fwd then SymTree.branch c t f else SymTree.branch c t' f') = SymTree.branch c (if fwd then t else t') (if fwd then f else f') := by
                cases fwd <;> rfl
              have hif2 : (if fwd then SymTree.branch c t' f' else SymTree.branch c t f) = SymTree.branch c (if fwd then t' else t) (if fwd then f' else f) := by
                cases fwd <;> rfl
              rw [hif1] at hev; rw [hif2]
              simp only [evalSymTree] at hev ⊢
              cases hc : evalSym slots effEnv c with
              | none => simp [hc] at hev; exact ⟨0, by simp [hev]⟩
              | some cv =>
                  simp only [hc] at hev ⊢
                  by_cases hnz : (cv != 0) = true
                  · simp only [hnz, ite_true] at hev ⊢
                    exact iht slots effIdx effEnv _ t' st o f1
                      (addTreeBranchFacts_sound slots effEnv effIdx c cv true facts hfa hc hnz)
                      (addTreeBranchFacts_fresh effIdx c true facts hfr) hnt hev
                  · have hnzf : (cv != 0) = false := Bool.eq_false_iff.mpr hnz
                    simp only [hnzf, Bool.false_eq_true, ite_false] at hev ⊢
                    exact ihf slots effIdx effEnv _ f' st o f1
                      (addTreeBranchFacts_sound slots effEnv effIdx c cv false facts hfa hc hnzf)
                      (addTreeBranchFacts_fresh effIdx c false facts hfr) hnf hev
  | letJoin l c ihl ihc =>
      intro slots effIdx effEnv facts tL' st o f1 hfa hfr hn hev
      simp only [normFxWorkerCalls] at hn
      cases hnl : normFxWorkerCalls (buildFxWorkerMap ws) effIdx facts l with
      | none => simp [hnl] at hn
      | some l' =>
          cases hnc : normFxWorkerCalls (buildFxWorkerMap ws) (effIdx + 1) facts c with
          | none => simp [hnl, hnc] at hn
          | some c' =>
              simp only [hnl, hnc, Option.some.injEq] at hn; subst hn
              have hif1 : (if fwd then SymTree.letJoin l c else SymTree.letJoin l' c') = SymTree.letJoin (if fwd then l else l') (if fwd then c else c') := by cases fwd <;> rfl
              have hif2 : (if fwd then SymTree.letJoin l' c' else SymTree.letJoin l c) = SymTree.letJoin (if fwd then l' else l) (if fwd then c' else c) := by cases fwd <;> rfl
              rw [hif1] at hev; rw [hif2]
              simp only [evalSymTree] at hev
              cases hl : evalSymTree onCall1 onCut slots effIdx effEnv (if fwd then l else l') st f1 with
              | timeout => simp [hl] at hev
              | done ol =>
                  obtain ⟨fl, hfl⟩ := ihl slots effIdx effEnv facts l' st ol f1 hfa hfr hnl hl
                  simp only [hl] at hev
                  cases ol with
                  | ub | trap _ _ => cases hev; exact ⟨fl, by simp [evalSymTree, hfl]⟩
                  | ret rvs _ =>
                      cases rvs with
                      | nil => cases hev; exact ⟨fl, by simp [evalSymTree, hfl]⟩
                      | cons v rs =>
                          cases rs with
                          | cons _ _ => cases hev; exact ⟨fl, by simp [evalSymTree, hfl]⟩
                          | nil =>
                              obtain ⟨fc, hfc⟩ := ihc slots (effIdx + 1) (fun j => if j == effIdx then some v else effEnv j) facts c' st o f1
                                (low3FactsHold_update slots effEnv effIdx v facts hfa hfr)
                                (fun e hm => freshEffs_mono (Nat.le_succ _) (hfr e hm)) hnc hev
                              let fm := Nat.max fl fc
                              have hflm := evalSymTree_mono onCall2 onCut hMono2 hMonoCut _ slots effEnv effIdx st _ fl fm (Nat.le_max_left _ _) hfl
                              have hfcm := evalSymTree_mono onCall2 onCut hMono2 hMonoCut _ slots _ (effIdx + 1) st o fc fm (Nat.le_max_right _ _) hfc
                              exact ⟨fm, by rw [evalSymTree, hflm]; exact hfcm⟩
  | eff e next ih =>
      intro slots effIdx effEnv facts tL' st o f1 hfa hfr hn hev
      cases e with
      | call callee as =>
          simp only [normFxWorkerCalls, buildFxWorkerMap_find?] at hn
          cases hfw : ws.find? (fun w => w.workerName == callee) with
          | none =>
              simp only [hfw] at hn
              cases hnx : normFxWorkerCalls (buildFxWorkerMap ws) (effIdx + 1) facts next with
              | none => simp [hnx] at hn
              | some next' =>
                  simp only [hnx, Option.map_some, Option.some.injEq] at hn; subst hn
                  have hif1 : (if fwd then SymTree.eff (.call callee as) next else SymTree.eff (.call callee as) next') =
                      SymTree.eff (.call callee as) (if fwd then next else next') := by cases fwd <;> rfl
                  have hif2 : (if fwd then SymTree.eff (.call callee as) next' else SymTree.eff (.call callee as) next) =
                      SymTree.eff (.call callee as) (if fwd then next' else next) := by cases fwd <;> rfl
                  rw [hif1] at hev; rw [hif2]
                  cases f1 with
                  | zero => simp [evalSymTree] at hev
                  | succ f1' =>
                      simp only [evalSymTree] at hev
                      cases hmap : as.mapM (evalSym slots effEnv) with
                      | none => simp [hmap] at hev; exact ⟨1, by simp [evalSymTree, hmap, hev]⟩
                      | some vs =>
                          simp only [hmap] at hev
                          cases hc : onCall1 callee vs st f1' with
                          | timeout => simp [hc] at hev
                          | done co =>
                              obtain ⟨fc, hfc⟩ := hReg callee vs st co f1' hfw hc
                              simp only [hc] at hev
                              cases co with
                              | ub | trap _ _ => cases hev; exact ⟨fc + 1, by simp [evalSymTree, hmap, hfc]⟩
                              | ret rvs tr' =>
                                  cases rvs with
                                  | nil => cases hev; exact ⟨fc + 1, by simp [evalSymTree, hmap, hfc]⟩
                                  | cons rv rt =>
                                      cases rt with
                                      | cons _ _ => cases hev; exact ⟨fc + 1, by simp [evalSymTree, hmap, hfc]⟩
                                      | nil =>
                                          obtain ⟨fn2, hfn2⟩ := ih slots (effIdx + 1) (fun j => if j == effIdx then some rv else effEnv j) facts next'
                                            { st with trace := tr' } o f1'
                                            (low3FactsHold_update slots effEnv effIdx rv facts hfa hfr)
                                            (fun x hx => freshEffs_mono (Nat.le_succ _) (hfr x hx)) hnx hev
                                          let fm := Nat.max fc fn2
                                          have hfcm := hMono2 callee vs st _ fc fm (Nat.le_max_left _ _) hfc
                                          have hfnm := evalSymTree_mono onCall2 onCut hMono2 hMonoCut _ slots _ (effIdx + 1) _ o fn2 fm (Nat.le_max_right _ _) hfn2
                                          exact ⟨fm + 1, by rw [evalSymTree]; dsimp only; rw [hmap]; dsimp only; rw [hfcm]; exact hfnm⟩
          | some w =>
              simp only [hfw] at hn
              cases hchk : w.fixParams.all (fun i => match as[i]? with | some e => exprLow3Zero facts e | none => false) with
              | false => simp [hchk] at hn
              | true =>
                  simp only [hchk, ite_true] at hn
                  cases hnx : normFxWorkerCalls (buildFxWorkerMap ws) (effIdx + 1) facts next with
                  | none => simp [hnx] at hn
                  | some next' =>
                      simp only [hnx, Option.map_some, Option.some.injEq] at hn; subst hn
                      have hwn : w.workerName = callee := beq_iff_eq.mp (List.find?_some (p := fun (x : Stage1FxWorker) => x.workerName == callee) hfw)
                      subst hwn
                      have hif1 : (if fwd then SymTree.eff (.call w.workerName as) next else SymTree.eff (.call w.ownerName as) next') =
                          SymTree.eff (.call (if fwd then w.workerName else w.ownerName) as) (if fwd then next else next') := by cases fwd <;> rfl
                      have hif2 : (if fwd then SymTree.eff (.call w.ownerName as) next' else SymTree.eff (.call w.workerName as) next) =
                          SymTree.eff (.call (if fwd then w.ownerName else w.workerName) as) (if fwd then next' else next) := by cases fwd <;> rfl
                      rw [hif1] at hev; rw [hif2]
                      cases f1 with
                      | zero => simp [evalSymTree] at hev
                      | succ f1' =>
                          simp only [evalSymTree] at hev
                          cases hmap : as.mapM (evalSym slots effEnv) with
                          | none => simp [hmap] at hev; exact ⟨1, by simp [evalSymTree, hmap, hev]⟩
                          | some vs =>
                              simp only [hmap] at hev
                              cases hc : onCall1 (if fwd then w.workerName else w.ownerName) vs st f1' with
                              | timeout => simp [hc] at hev
                              | done co =>
                                  obtain ⟨fc, hfc⟩ := hWrk w vs st co f1' hfw (low3Args_of_check slots effEnv facts hfa w.fixParams as vs hmap hchk) hc
                                  simp only [hc] at hev
                                  cases co with
                                  | ub | trap _ _ => cases hev; exact ⟨fc + 1, by simp [evalSymTree, hmap, hfc]⟩
                                  | ret rvs tr' =>
                                      cases rvs with
                                      | nil => cases hev; exact ⟨fc + 1, by simp [evalSymTree, hmap, hfc]⟩
                                      | cons rv rt =>
                                          cases rt with
                                          | cons _ _ => cases hev; exact ⟨fc + 1, by simp [evalSymTree, hmap, hfc]⟩
                                          | nil =>
                                              obtain ⟨fn2, hfn2⟩ := ih slots (effIdx + 1) (fun j => if j == effIdx then some rv else effEnv j) facts next'
                                                { st with trace := tr' } o f1'
                                                (low3FactsHold_update slots effEnv effIdx rv facts hfa hfr)
                                                (fun x hx => freshEffs_mono (Nat.le_succ _) (hfr x hx)) hnx hev
                                              let fm := Nat.max fc fn2
                                              have hfcm := hMono2 (if fwd then w.ownerName else w.workerName) vs st _ fc fm (Nat.le_max_left _ _) hfc
                                              have hfnm := evalSymTree_mono onCall2 onCut hMono2 hMonoCut _ slots _ (effIdx + 1) _ o fn2 fm (Nat.le_max_right _ _) hfn2
                                              exact ⟨fm + 1, by rw [evalSymTree]; dsimp only; rw [hmap]; dsimp only; rw [hfcm]; exact hfnm⟩
      | checkTag ev tag =>
          unfold normFxWorkerCalls at hn; dsimp only at hn
          cases hnx : normFxWorkerCalls (buildFxWorkerMap ws) (effIdx + 1) (if tag == 0 && exprFreshEffs effIdx ev then ev :: facts else facts) next with
          | none => rw [hnx] at hn; cases hn
          | some next' =>
              rw [hnx] at hn; cases hn
              have hif1 : (if fwd then SymTree.eff (.checkTag ev tag) next else SymTree.eff (.checkTag ev tag) next') =
                  SymTree.eff (.checkTag ev tag) (if fwd then next else next') := by cases fwd <;> rfl
              have hif2 : (if fwd then SymTree.eff (.checkTag ev tag) next' else SymTree.eff (.checkTag ev tag) next) =
                  SymTree.eff (.checkTag ev tag) (if fwd then next' else next) := by cases fwd <;> rfl
              rw [hif1] at hev; rw [hif2]
              simp only [evalSymTree] at hev ⊢
              cases hv : evalSym slots effEnv ev with
              | none => simp only [hv] at hev ⊢; exact ⟨0, hev⟩
              | some vv =>
                  simp only [hv] at hev ⊢
                  cases htag : ((vv.toUInt64 &&& 7).toNat != tag) with
                  | true => simp only [htag, ite_true] at hev ⊢; exact ⟨0, hev⟩
                  | false =>
                      simp only [htag, Bool.false_eq_true, ite_false] at hev ⊢
                      obtain ⟨hfa1, hfr1⟩ := checkTag0_facts slots effEnv effIdx tag ev vv facts hfa hfr hv htag
                      exact ih slots (effIdx + 1) (fun j => if j == effIdx then some vv else effEnv j) _ next' st o f1
                        (low3FactsHold_update slots effEnv effIdx vv _ hfa1 hfr1)
                        (fun x hx => freshEffs_mono (Nat.le_succ _) (hfr1 x hx)) hnx hev
      | divS _ _ | remS _ _ | checkBounds _ _ | load _ _ | store _ _ _ | callRt _ _ | printI64 _ | allocFresh _ | reuseInPlace _ _ =>
          simp only [normFxWorkerCalls] at hn
          cases hnx : normFxWorkerCalls (buildFxWorkerMap ws) (effIdx + 1) facts next with
          | none => simp [hnx] at hn
          | some next' =>
              simp only [hnx, Option.map_some, Option.some.injEq] at hn; subst hn
              have hStep : ∀ (e0 : SymEff), (∀ c as, e0 ≠ .call c as) → (∀ ev t, e0 ≠ .checkTag ev t) →
                  evalSymTree onCall1 onCut slots effIdx effEnv (if fwd then SymTree.eff e0 next else SymTree.eff e0 next') st f1 = .done o →
                  ∃ f2, evalSymTree onCall2 onCut slots effIdx effEnv (if fwd then SymTree.eff e0 next' else SymTree.eff e0 next) st f2 = .done o := by
                intro e0 h1 h2 hev0
                have hif1 : (if fwd then SymTree.eff e0 next else SymTree.eff e0 next') = SymTree.eff e0 (if fwd then next else next') := by cases fwd <;> rfl
                have hif2 : (if fwd then SymTree.eff e0 next' else SymTree.eff e0 next) = SymTree.eff e0 (if fwd then next' else next) := by cases fwd <;> rfl
                rw [hif1] at hev0; rw [hif2]
                exact evalSymTree_eff_noncall e0 h1 h2 onCall1 onCall2 onCut slots effEnv effIdx _ _ st o f1
                  (fun v st' hevn => ih slots (effIdx + 1) (fun j => if j == effIdx then some v else effEnv j) facts next' st' o f1
                    (low3FactsHold_update slots effEnv effIdx v facts hfa hfr)
                    (fun x hx => freshEffs_mono (Nat.le_succ _) (hfr x hx)) hnx hevn) hev0
              exact hStep _ (by intro _ _ h; cases h) (by intro _ _ h; cases h) hev

private def extractBypassRet? (c : SymExpr) (taken : Bool) : SymTree → Option SymExpr
  | .ret [rv] => some rv
  | .branch c' tBr fBr =>
      if symExprEq c' c then
        match (if taken then tBr else fBr) with
        | .ret [rv] => some rv
        | _ => none
      else none
  | _ => none

private def checkBypassArm (srcMod : AirMod) (fnMapH : TvStrMap AirFn) (nParams effIdx : Nat)
    (facts : List SymExpr) (callee : String) (eargs : List SymExpr) (cont : SymTree)
    (c : SymExpr) (taken : Bool) (baseBr : SymTree) : Bool :=
  pureContDefined nParams (effIdx + 1) cont &&
  exprDefined nParams effIdx c &&
  eargs.all (exprDefined nParams effIdx) &&
  match fnMapH.find? callee with
  | some cf =>
      varsDistinct cf.params &&
      match cf.blks, symBindParams .empty cf.params eargs with
      | cb0 :: _, some cm0 =>
          match symExecAirTreeFast srcMod cf fnMapH (buildAirBlkMap cf.blks) [] [] 16 cm0
                  (addTreeBranchFacts effIdx c taken facts) effIdx cb0.insts cb0.term with
          | some ctree =>
              match extractBypassRet? c taken ctree with
              | some rv => exprDefined nParams effIdx rv && symTreeEq (substSymTreeEff effIdx rv cont) baseBr
              | none => false
          | none => false
      | _, _ => false
  | none => false

/-- Fold pure single-value returning branch diamonds (`branch c (ret [e1]) (ret [e2])`) bottom-up into
    `ret [normSelect c e1 e2]` whenever `c`, `e1`, and `e2` are guaranteed defined (sound multi-branch `cond` folding!). -/
def foldPureBranchTree (nParams : Nat) : Nat → SymTree → SymTree
  | effIdx, .branch c t f =>
      let t' := foldPureBranchTree nParams effIdx t
      let f' := foldPureBranchTree nParams effIdx f
      match t', f' with
      | .ret [e1], .ret [e2] =>
          if exprDefined nParams effIdx c && exprDefined nParams effIdx e1 && exprDefined nParams effIdx e2 then
            .ret [normSelect c e1 e2]
          else .branch c t' f'
      | _, _ => .branch c t' f'
  | effIdx, .eff e next => .eff e (foldPureBranchTree nParams (effIdx + 1) next)
  | effIdx, .letJoin l cont => .letJoin l (foldPureBranchTree nParams (effIdx + 1) cont)
  | _, t => t

/-- Core `SymTree` equality modulo 1-step deterministic base-case leaf bypass on `srcMod` calls!
    Compares leaves directly without per-level `symTreeEq` rescans so bypass checking runs in O(size) linear time. -/
def symTreeEqModBypassCore (srcMod : AirMod) (fnMapH : TvStrMap AirFn) (nParams : Nat) :
    Nat → List SymExpr → SymTree → SymTree → Bool
  | effIdx, facts, tH, tL =>
      match tH, tL with
      | .ret vs1, .ret vs2 => symExprListEq vs1 vs2
      | .trap k1, .trap k2 => trapKindEq k1 k2
      | .tailcall c1 as1, .tailcall c2 as2 => c1 == c2 && symExprListEq as1 as2
      | .jmp b1 as1, .jmp b2 as2 => b1 == b2 && symExprListEq as1 as2
      | .branch c1 a1 b1, .branch c2 a2 b2 =>
          symExprEq c1 c2 &&
          symTreeEqModBypassCore srcMod fnMapH nParams effIdx (addTreeBranchFacts effIdx c1 true facts) a1 a2 &&
          symTreeEqModBypassCore srcMod fnMapH nParams effIdx (addTreeBranchFacts effIdx c1 false facts) b1 b2
      | .eff e1 n1, .eff e2 n2 =>
          symEffEq e1 e2 &&
          let facts' := match e1 with
            | .checkTag ev 0 => if exprFreshEffs effIdx ev then ev :: facts else facts
            | _ => facts
          symTreeEqModBypassCore srcMod fnMapH nParams (effIdx + 1) facts' n1 n2
      | .letJoin l1 c1, .letJoin l2 c2 =>
          symTreeEq l1 l2 && symTreeEqModBypassCore srcMod fnMapH nParams (effIdx + 1) facts c1 c2
      | .eff (.call callee eargs) cont, .branch c t1 t2 =>
          (symTreeEq tH t2 && checkBypassArm srcMod fnMapH nParams effIdx facts callee eargs cont c true t1) ||
          (symTreeEq tH t1 && checkBypassArm srcMod fnMapH nParams effIdx facts callee eargs cont c false t2)
      | _, _ => false

/-- Verified `SymTree` equality modulo pure branch-to-select folding and 1-step deterministic base-case leaf bypass. -/
def symTreeEqModBypass (srcMod : AirMod) (fnMapH : TvStrMap AirFn) (nParams : Nat)
    (effIdx : Nat) (facts : List SymExpr) (tH tL : SymTree) : Bool :=
  symTreeEqModBypassCore srcMod fnMapH nParams effIdx facts tH tL ||
  symTreeEqModBypassCore srcMod fnMapH nParams effIdx facts
    (foldPureBranchTree nParams effIdx tH) (foldPureBranchTree nParams effIdx tL)

private theorem symBindParams_agrees_local (slots effEnv : Nat → Option Int64)
    (ps : List VarId) (es : List SymExpr) (vals : List Int64) (m m' : NatMap SymExpr) (env env' : AirEnv)
    (hag : SymAgrees slots effEnv m env)
    (hm : es.mapM (evalSym slots effEnv) = some vals)
    (hsb : symBindParams m ps es = some m')
    (heb : envBindList env ps vals = some env') :
    SymAgrees slots effEnv m' env' := by
  induction ps generalizing es vals m env with
  | nil =>
      cases es with
      | nil =>
          cases vals with
          | nil => simp [symBindParams] at hsb; simp [envBindList] at heb; subst hsb; subst heb; exact hag
          | cons _ _ => simp [List.mapM_nil] at hm
      | cons _ _ => simp [symBindParams] at hsb
  | cons p ps ih =>
      cases es with
      | nil => simp [symBindParams] at hsb
      | cons e es' =>
          simp only [List.mapM_cons] at hm
          cases he : evalSym slots effEnv e with
          | none => simp [he] at hm
          | some v =>
              cases hms : es'.mapM (evalSym slots effEnv) with
              | none => simp [he, hms] at hm
              | some vs =>
                  simp only [he, hms, Option.pure_def, Option.bind_eq_bind, Option.bind_some, Option.some.injEq] at hm
                  subst hm
                  simp only [symBindParams] at hsb
                  simp only [envBindList] at heb
                  have hag' : SymAgrees slots effEnv (m.insert p e) (envSet env p v) := by
                    intro x e' hfind
                    rw [NatMap.find?_insert] at hfind
                    by_cases hxp : x = p
                    · subst hxp; simp only [beq_self_eq_true, ite_true, Option.some.injEq] at hfind; subst hfind
                      exact ⟨v, he, by simp [envSet]⟩
                    · have hne : (x == p) = false := beq_false_of_ne hxp
                      simp only [hne, Bool.false_eq_true, ite_false] at hfind
                      obtain ⟨w, hw1, hw2⟩ := hag x e' hfind
                      exact ⟨w, hw1, by simp [envSet, hne, hw2]⟩
                  exact ih es' vs (m.insert p e) (envSet env p v) hag' hms hsb heb

private theorem checkBypassArm_eval_call
    (srcMod : AirMod) (slots effEnv : Nat → Option Int64) (nParams effIdx : Nat)
    (facts : List SymExpr) (callee : String) (eargs : List SymExpr) (cont : SymTree)
    (c : SymExpr) (cv : Int64) (taken : Bool) (baseBr : SymTree) (st : AirState)
    (hs : ∀ i, i < nParams → (slots i).isSome = true)
    (he : ∀ j, j < effIdx → (effEnv j).isSome = true)
    (hfa : Low3FactsHold slots effEnv facts)
    (hfr : ∀ e, e ∈ facts → FreshEffs effIdx e)
    (hc : evalSym slots effEnv c = some cv)
    (ht : (cv != 0) = taken)
    (hba : checkBypassArm srcMod (buildAirFnMap srcMod.funcs) nParams effIdx facts callee eargs cont c taken baseBr = true) :
    ∃ vs rv v fc,
      eargs.mapM (evalSym slots effEnv) = some vs ∧
      evalSym slots effEnv rv = some v ∧
      baseBr = substSymTreeEff effIdx rv cont ∧
      pureContDefined nParams (effIdx + 1) cont = true ∧
      evalAirFn srcMod callee vs st fc = .done (.ret [v] st.trace) := by
  simp only [checkBypassArm, buildAirFnMap_find?, Bool.and_eq_true] at hba
  obtain ⟨⟨⟨hcont, _⟩, heargs⟩, hcf⟩ := hba
  obtain ⟨vs, hmap, hlen⟩ := exprDefined_list_eval slots effEnv nParams effIdx hs he eargs heargs
  cases hf : srcMod.funcs.find? (fun f => f.name == callee) with
  | none => simp [hf] at hcf
  | some cf =>
      simp only [hf, Bool.and_eq_true] at hcf
      obtain ⟨_, hblks⟩ := hcf
      cases hcb : cf.blks with
      | nil => simp [hcb] at hblks
      | cons cb0 _ =>
          cases hsb : symBindParams .empty cf.params eargs with
          | none => simp [hcb, hsb] at hblks
          | some cm0 =>
              simp only [hcb, hsb] at hblks
              rw [← hcb] at hblks
              cases hct : symExecAirTreeFast srcMod cf (buildAirFnMap srcMod.funcs) (buildAirBlkMap cf.blks) [] [] 16 cm0
                  (addTreeBranchFacts effIdx c taken facts) effIdx cb0.insts cb0.term with
              | none => rw [hct] at hblks; cases hblks
              | some ctree =>
                  rw [hct] at hblks; dsimp only at hblks
                  cases hret : extractBypassRet? c taken ctree with
                  | none => simp [hret] at hblks
                  | some rv =>
                      simp only [hret, Bool.and_eq_true] at hblks
                      obtain ⟨hrvDef, hBaseEq⟩ := hblks
                      obtain ⟨v, hv⟩ := exprDefined_eval slots effEnv nParams effIdx hs he rv hrvDef
                      have hplen : cf.params.length = vs.length := (symBindParams_len .empty cm0 cf.params eargs hsb).trans hlen.symm
                      cases heb : envBindList emptyEnv cf.params vs with
                      | none =>
                          have his := envBindList_isSome_iff emptyEnv cf.params vs
                          rw [heb, hplen] at his; simp at his
                      | some envC =>
                          have hag : SymAgrees slots effEnv cm0 envC :=
                            symBindParams_agrees_local slots effEnv cf.params eargs vs .empty cm0 emptyEnv envC
                              (fun _ _ hf0 => by cases hf0) hmap hsb heb
                          have hcmFr : MapFresh effIdx cm0 :=
                            symBindParams_fresh effIdx cf.params eargs .empty cm0 (fun _ _ hf0 => by cases hf0)
                              (fun e hm => exprDefined_fresh nParams effIdx e ((List.all_eq_true.mp heargs) e hm)) hsb
                          have hfa' := addTreeBranchFacts_sound slots effEnv effIdx c cv taken facts hfa hc ht
                          have hfr' := addTreeBranchFacts_fresh effIdx c taken facts hfr
                          have hct' : symExecAirTree srcMod cf [] [] 16 cm0 (addTreeBranchFacts effIdx c taken facts) effIdx cb0.insts cb0.term = some ctree := hct
                          obtain ⟨hSnd, _⟩ := symExecAirTree_sound srcMod 16 cf [] [] cm0 _ effIdx cb0.insts cb0.term ctree slots effEnv envC st
                            hag hcmFr hfa' hfr' hct'
                          obtain ⟨_, hBwd⟩ := hSnd (fun _ _ _ _ => .timeout) (fun _ _ _ _ => .timeout)
                            (fun _ _ _ _ _ _ _ h => by cases h) (fun _ _ _ _ _ _ _ h => by cases h)
                          have hEvalC : evalSymTree (fun _ _ _ _ => .timeout) (fun _ _ _ _ => .timeout) slots effIdx effEnv ctree st 0 = .done (.ret [v] st.trace) := by
                            cases ctree with
                            | ret rvs =>
                                cases rvs with
                                | nil => simp [extractBypassRet?] at hret
                                | cons r0 rs =>
                                    cases rs with
                                    | cons _ _ => simp [extractBypassRet?] at hret
                                    | nil =>
                                        simp only [extractBypassRet?, Option.some.injEq] at hret; subst hret
                                        simp [evalSymTree, List.mapM_cons, List.mapM_nil, hv]
                            | branch c' tBr fBr =>
                                simp only [extractBypassRet?] at hret
                                split at hret
                                · rename_i hceq
                                  have hce := symExprEq_eq c' c hceq; subst hce
                                  cases taken with
                                  | true =>
                                      simp only [ite_true] at hret
                                      cases tBr with
                                      | ret rvs =>
                                          cases rvs with
                                          | nil => simp at hret
                                          | cons r0 rs =>
                                              cases rs with
                                              | cons _ _ => simp at hret
                                              | nil =>
                                                  simp only [Option.some.injEq] at hret; subst hret
                                                  simp [evalSymTree, List.mapM_cons, List.mapM_nil, hc, ht, hv]
                                      | _ => simp at hret
                                  | false =>
                                      simp only [Bool.false_eq_true, ite_false] at hret
                                      cases fBr with
                                      | ret rvs =>
                                          cases rvs with
                                          | nil => simp at hret
                                          | cons r0 rs =>
                                              cases rs with
                                              | cons _ _ => simp at hret
                                              | nil =>
                                                  simp only [Option.some.injEq] at hret; subst hret
                                                  simp [evalSymTree, List.mapM_cons, List.mapM_nil, hc, ht, hv]
                                      | _ => simp at hret
                                · cases hret
                            | _ => simp [extractBypassRet?] at hret
                          obtain ⟨fc, hfc⟩ := hBwd (.ret [v] st.trace) 0
                            (fun _ _ _ _ _ _ h => by cases h) (fun _ _ _ _ _ _ _ _ _ _ _ _ h => by cases h) hEvalC
                          exact ⟨vs, rv, v, fc, hmap, hv, (symTreeEq_eq _ _ hBaseEq).symm, hcont,
                            by simp only [evalAirFn, findFn?, hf, hcb, heb]; exact hfc⟩

private theorem symEffEq_eq_local (a b : SymEff) (h : symEffEq a b = true) : a = b := by
  have ht : symTreeEq (.eff a (.trap .tagFail)) (.eff b (.trap .tagFail)) = true := by
    simp [symTreeEq, trapKindEq, h]
  have := symTreeEq_eq _ _ ht
  injection this

private theorem evalAirFn_det_local (mod : AirMod) (nm : String) (args : List Int64) (st : AirState)
    (o1 o2 : Obs) (f1 f2 : Nat)
    (h1 : evalAirFn mod nm args st f1 = .done o1) (h2 : evalAirFn mod nm args st f2 = .done o2) : o1 = o2 := by
  have hm1 := (evalAir_mono_aux f1).2 mod nm args st o1 (Nat.max f1 f2) (Nat.le_max_left _ _) h1
  have hm2 := (evalAir_mono_aux f2).2 mod nm args st o2 (Nat.max f1 f2) (Nat.le_max_right _ _) h2
  rw [hm1] at hm2; cases hm2; rfl

private theorem evalSymTree_foldPureBranchTree
    (onCall : String → List Int64 → AirState → Nat → EvalRes)
    (onCut : BlockId → List Int64 → AirState → Nat → EvalRes)
    (nParams : Nat) (t : SymTree) :
    ∀ slots effIdx effEnv st fuel,
      (∀ i, i < nParams → (slots i).isSome = true) →
      (∀ j, j < effIdx → (effEnv j).isSome = true) →
      evalSymTree onCall onCut slots effIdx effEnv (foldPureBranchTree nParams effIdx t) st fuel =
      evalSymTree onCall onCut slots effIdx effEnv t st fuel := by
  induction t with
  | ret _ | trap _ | tailcall _ _ | jmp _ _ => intros; rfl
  | branch c a b iha ihb =>
      intro slots effIdx effEnv st fuel hs he
      simp only [foldPureBranchTree]
      generalize ha' : foldPureBranchTree nParams effIdx a = a'
      generalize hb' : foldPureBranchTree nParams effIdx b = b'
      have hEa : evalSymTree onCall onCut slots effIdx effEnv a' st fuel =
          evalSymTree onCall onCut slots effIdx effEnv a st fuel := ha' ▸ iha slots effIdx effEnv st fuel hs he
      have hEb : evalSymTree onCall onCut slots effIdx effEnv b' st fuel =
          evalSymTree onCall onCut slots effIdx effEnv b st fuel := hb' ▸ ihb slots effIdx effEnv st fuel hs he
      have hFallback : evalSymTree onCall onCut slots effIdx effEnv (.branch c a' b') st fuel =
          evalSymTree onCall onCut slots effIdx effEnv (.branch c a b) st fuel := by
        simp only [evalSymTree]; cases evalSym slots effEnv c with
        | none => rfl | some vc => cases (vc != 0) <;> simp [hEa, hEb]
      cases a' with
      | ret es1 =>
          cases es1 with
          | cons e1 r1 =>
              cases r1 with
              | nil =>
                  cases b' with
                  | ret es2 =>
                      cases es2 with
                      | cons e2 r2 =>
                          cases r2 with
                          | nil =>
                              dsimp only
                              split
                              · rename_i hdef
                                simp only [Bool.and_eq_true] at hdef
                                obtain ⟨⟨hdc, hd1⟩, hd2⟩ := hdef
                                obtain ⟨vc, hvc⟩ := exprDefined_eval slots effEnv nParams effIdx hs he c hdc
                                obtain ⟨v1, hv1⟩ := exprDefined_eval slots effEnv nParams effIdx hs he e1 hd1
                                obtain ⟨v2, hv2⟩ := exprDefined_eval slots effEnv nParams effIdx hs he e2 hd2
                                simp only [evalSymTree, List.mapM_cons, List.mapM_nil,
                                  evalSym_normSelect slots effEnv c e1 e2 vc v1 v2 hvc hv1 hv2, hvc,
                                  Option.pure_def, Option.bind_eq_bind, Option.bind_some]
                                rw [← hEa, ← hEb]
                                simp only [evalSymTree, List.mapM_cons, List.mapM_nil, hv1, hv2,
                                  Option.pure_def, Option.bind_eq_bind, Option.bind_some]
                                cases (vc != 0) <;> rfl
                              · exact hFallback
                          | cons _ _ => exact hFallback
                      | nil => exact hFallback
                  | _ => exact hFallback
              | cons _ _ => exact hFallback
          | nil => exact hFallback
      | _ => exact hFallback
  | eff e next ihn =>
      intro slots effIdx effEnv st fuel hs he
      simp only [foldPureBranchTree]
      cases e with
      | call callee as =>
          cases fuel with
          | zero => rfl
          | succ f' =>
              simp only [evalSymTree]
              cases hmap : as.mapM (evalSym slots effEnv) with
              | none => rfl
              | some vs =>
                  simp only
                  cases hc : onCall callee vs st f' with
                  | timeout => rfl
                  | done co =>
                      cases co with
                      | ub | trap _ _ => rfl
                      | ret rvs tr' =>
                          cases rvs with
                          | nil => rfl
                          | cons rv rt =>
                              cases rt with
                              | cons _ _ => rfl
                              | nil => exact ihn slots (effIdx + 1) _ _ f' hs (effEnv_update_def effEnv effIdx rv he)
      | divS ea eb | remS ea eb =>
          simp only [evalSymTree]
          cases evalSym slots effEnv ea <;> cases evalSym slots effEnv eb <;> try rfl
          dsimp only; split <;> try rfl
          exact ihn slots (effIdx + 1) _ _ fuel hs (effEnv_update_def effEnv effIdx _ he)
      | checkBounds ei el =>
          simp only [evalSymTree]
          cases evalSym slots effEnv ei <;> cases evalSym slots effEnv el <;> try rfl
          dsimp only; split <;> try rfl
          exact ihn slots (effIdx + 1) _ _ fuel hs (effEnv_update_def effEnv effIdx _ he)
      | checkTag ev tg =>
          simp only [evalSymTree]
          cases evalSym slots effEnv ev with
          | none => rfl
          | some vv =>
              dsimp only; split <;> try rfl
              exact ihn slots (effIdx + 1) _ _ fuel hs (effEnv_update_def effEnv effIdx vv he)
      | load ea w =>
          simp only [evalSymTree]
          cases evalSym slots effEnv ea with
          | none => rfl
          | some va => exact ihn slots (effIdx + 1) _ _ fuel hs (effEnv_update_def effEnv effIdx _ he)
      | store ea ev w =>
          simp only [evalSymTree]
          cases evalSym slots effEnv ea <;> cases evalSym slots effEnv ev <;> try rfl
          exact ihn slots (effIdx + 1) _ _ fuel hs (effEnv_update_def effEnv effIdx _ he)
      | callRt sym as =>
          simp only [evalSymTree]
          cases as.mapM (evalSym slots effEnv) with
          | none => rfl
          | some vs => exact ihn slots (effIdx + 1) _ _ fuel hs (effEnv_update_def effEnv effIdx _ he)
      | printI64 ev | allocFresh ev =>
          simp only [evalSymTree]
          cases evalSym slots effEnv ev with
          | none => rfl
          | some vv => exact ihn slots (effIdx + 1) _ _ fuel hs (effEnv_update_def effEnv effIdx _ he)
      | reuseInPlace eb _ =>
          simp only [evalSymTree]
          cases heb : evalSym slots effEnv eb with
          | none => rfl
          | some vb => simp only; exact ihn slots (effIdx + 1) _ _ fuel hs (effEnv_update_def effEnv effIdx vb he)
  | letJoin l cont _ ihc =>
      intro slots effIdx effEnv st fuel hs he
      simp only [foldPureBranchTree, evalSymTree]
      cases evalSymTree onCall onCut slots effIdx effEnv l st fuel with
      | timeout => rfl
      | done lo =>
          cases lo with
          | ub | trap _ _ => rfl
          | ret rvs tr' =>
              cases rvs with
              | nil => rfl
              | cons rv rt =>
                  cases rt with
                  | cons _ _ => rfl
                  | nil => exact ihc slots (effIdx + 1) _ _ fuel hs (effEnv_update_def effEnv effIdx rv he)

private theorem evalSymTree_symTreeEqModBypassCore_dir
    (srcMod : AirMod) (fwd : Bool)
    (onCall : String → List Int64 → AirState → Nat → EvalRes)
    (onCut : BlockId → List Int64 → AirState → Nat → EvalRes)
    (hMonoCall : ∀ nm as st o f1 f2, f1 ≤ f2 → onCall nm as st f1 = .done o → onCall nm as st f2 = .done o)
    (hMonoCut : ∀ c as st o f1 f2, f1 ≤ f2 → onCut c as st f1 = .done o → onCut c as st f2 = .done o)
    (hCallSub : ∀ nm as st o f, onCall nm as st f = .done o → ∃ f1, evalAirFn srcMod nm as st f1 = .done o)
    (hCallSup : fwd = false → ∀ nm as st o f1, evalAirFn srcMod nm as st f1 = .done o → ∃ f, onCall nm as st f = .done o)
    (nParams : Nat) (tH : SymTree) :
    ∀ tL slots effIdx effEnv facts st o f1,
      (∀ i, i < nParams → (slots i).isSome = true) →
      (∀ j, j < effIdx → (effEnv j).isSome = true) →
      Low3FactsHold slots effEnv facts →
      (∀ e, e ∈ facts → FreshEffs effIdx e) →
      symTreeEqModBypassCore srcMod (buildAirFnMap srcMod.funcs) nParams effIdx facts tH tL = true →
      evalSymTree onCall onCut slots effIdx effEnv (if fwd then tH else tL) st f1 = .done o →
      ∃ f2, evalSymTree onCall onCut slots effIdx effEnv (if fwd then tL else tH) st f2 = .done o := by
  induction tH with
  | ret vs1 =>
      intro tL slots effIdx effEnv facts st o f1 _ _ _ _ hbp hev
      unfold symTreeEqModBypassCore at hbp
      cases tL with
      | ret vs2 => have h := symTreeEq_eq (.ret vs1) (.ret vs2) hbp; rw [h] at hev ⊢; cases fwd <;> exact ⟨f1, hev⟩
      | _ => simp at hbp
  | trap k1 =>
      intro tL slots effIdx effEnv facts st o f1 _ _ _ _ hbp hev
      unfold symTreeEqModBypassCore at hbp
      cases tL with
      | trap k2 => have h := symTreeEq_eq (.trap k1) (.trap k2) hbp; rw [h] at hev ⊢; cases fwd <;> exact ⟨f1, hev⟩
      | _ => simp at hbp
  | tailcall c1 as1 =>
      intro tL slots effIdx effEnv facts st o f1 _ _ _ _ hbp hev
      unfold symTreeEqModBypassCore at hbp
      cases tL with
      | tailcall c2 as2 => have h := symTreeEq_eq (.tailcall c1 as1) (.tailcall c2 as2) hbp; rw [h] at hev ⊢; cases fwd <;> exact ⟨f1, hev⟩
      | _ => simp at hbp
  | jmp b1 as1 =>
      intro tL slots effIdx effEnv facts st o f1 _ _ _ _ hbp hev
      unfold symTreeEqModBypassCore at hbp
      cases tL with
      | jmp b2 as2 => have h := symTreeEq_eq (.jmp b1 as1) (.jmp b2 as2) hbp; rw [h] at hev ⊢; cases fwd <;> exact ⟨f1, hev⟩
      | _ => simp at hbp
  | branch c1 a1 b1 iha ihb =>
      intro tL slots effIdx effEnv facts st o f1 hs he hfa hfr hbp hev
      unfold symTreeEqModBypassCore at hbp
      cases tL with
      | branch c2 a2 b2 =>
          simp only [Bool.and_eq_true] at hbp
          have hce := symExprEq_eq c1 c2 hbp.1.1; subst hce
          have hif1 : (if fwd then SymTree.branch c1 a1 b1 else SymTree.branch c1 a2 b2) = SymTree.branch c1 (if fwd then a1 else a2) (if fwd then b1 else b2) := by cases fwd <;> rfl
          have hif2 : (if fwd then SymTree.branch c1 a2 b2 else SymTree.branch c1 a1 b1) = SymTree.branch c1 (if fwd then a2 else a1) (if fwd then b2 else b1) := by cases fwd <;> rfl
          rw [hif1] at hev; rw [hif2]
          simp only [evalSymTree] at hev ⊢
          cases hc : evalSym slots effEnv c1 with
          | none => simp [hc] at hev; exact ⟨0, by simp [hev]⟩
          | some cv =>
              simp only [hc] at hev ⊢
              by_cases hnz : (cv != 0) = true
              · simp only [hnz, ite_true] at hev ⊢
                exact iha a2 slots effIdx effEnv _ st o f1 hs he
                  (addTreeBranchFacts_sound slots effEnv effIdx c1 cv true facts hfa hc hnz)
                  (addTreeBranchFacts_fresh effIdx c1 true facts hfr) hbp.1.2 hev
              · have hnzf : (cv != 0) = false := Bool.eq_false_iff.mpr hnz
                simp only [hnzf, Bool.false_eq_true, ite_false] at hev ⊢
                exact ihb b2 slots effIdx effEnv _ st o f1 hs he
                  (addTreeBranchFacts_sound slots effEnv effIdx c1 cv false facts hfa hc hnzf)
                  (addTreeBranchFacts_fresh effIdx c1 false facts hfr) hbp.2 hev
      | _ => simp at hbp
  | letJoin l1 c1 _ ihc =>
      intro tL slots effIdx effEnv facts st o f1 hs he hfa hfr hbp hev
      unfold symTreeEqModBypassCore at hbp
      cases tL with
      | letJoin l2 c2 =>
          simp only [Bool.and_eq_true] at hbp
          have hle := symTreeEq_eq l1 l2 hbp.1; subst hle
          have hif1 : (if fwd then SymTree.letJoin l1 c1 else SymTree.letJoin l1 c2) = SymTree.letJoin l1 (if fwd then c1 else c2) := by cases fwd <;> rfl
          have hif2 : (if fwd then SymTree.letJoin l1 c2 else SymTree.letJoin l1 c1) = SymTree.letJoin l1 (if fwd then c2 else c1) := by cases fwd <;> rfl
          rw [hif1] at hev; rw [hif2]
          simp only [evalSymTree] at hev
          cases hl : evalSymTree onCall onCut slots effIdx effEnv l1 st f1 with
          | timeout => simp [hl] at hev
          | done ol =>
              simp only [hl] at hev
              cases ol with
              | ub | trap _ _ => cases hev; exact ⟨f1, by simp [evalSymTree, hl]⟩
              | ret rvs _ =>
                  cases rvs with
                  | nil => cases hev; exact ⟨f1, by simp [evalSymTree, hl]⟩
                  | cons v rs =>
                      cases rs with
                      | cons _ _ => cases hev; exact ⟨f1, by simp [evalSymTree, hl]⟩
                      | nil =>
                          obtain ⟨fc, hfc⟩ := ihc c2 slots (effIdx + 1) (fun j => if j == effIdx then some v else effEnv j) facts st o f1 hs
                            (effEnv_update_def effEnv effIdx v he)
                            (low3FactsHold_update slots effEnv effIdx v facts hfa hfr)
                            (fun x hx => freshEffs_mono (Nat.le_succ _) (hfr x hx)) hbp.2 hev
                          let fm := Nat.max f1 fc
                          have hlm := evalSymTree_mono onCall onCut hMonoCall hMonoCut l1 slots effEnv effIdx st _ f1 fm (Nat.le_max_left _ _) hl
                          have hcm := evalSymTree_mono onCall onCut hMonoCall hMonoCut _ slots _ (effIdx + 1) st o fc fm (Nat.le_max_right _ _) hfc
                          exact ⟨fm, by rw [evalSymTree, hlm]; exact hcm⟩
      | _ => simp at hbp
  | eff e1 n1 ihn =>
      intro tL slots effIdx effEnv facts st o f1 hs he hfa hfr hbp hev
      unfold symTreeEqModBypassCore at hbp
      cases tL with
      | eff e2 n2 =>
          simp only [Bool.and_eq_true] at hbp
          have hee := symEffEq_eq_local e1 e2 hbp.1; subst hee
          have hif1 : (if fwd then SymTree.eff e1 n1 else SymTree.eff e1 n2) = SymTree.eff e1 (if fwd then n1 else n2) := by cases fwd <;> rfl
          have hif2 : (if fwd then SymTree.eff e1 n2 else SymTree.eff e1 n1) = SymTree.eff e1 (if fwd then n2 else n1) := by cases fwd <;> rfl
          rw [hif1] at hev; rw [hif2]
          cases e1 with
          | call callee as =>
              cases f1 with
              | zero => simp [evalSymTree] at hev
              | succ f1' =>
                  simp only [evalSymTree] at hev
                  cases hmap : as.mapM (evalSym slots effEnv) with
                  | none => simp [hmap] at hev; exact ⟨1, by simp [evalSymTree, hmap, hev]⟩
                  | some vs =>
                      simp only [hmap] at hev
                      cases hc : onCall callee vs st f1' with
                      | timeout => simp [hc] at hev
                      | done co =>
                          simp only [hc] at hev
                          cases co with
                          | ub | trap _ _ => cases hev; exact ⟨f1' + 1, by simp [evalSymTree, hmap, hc]⟩
                          | ret rvs tr' =>
                              cases rvs with
                              | nil => cases hev; exact ⟨f1' + 1, by simp [evalSymTree, hmap, hc]⟩
                              | cons rv rt =>
                                  cases rt with
                                  | cons _ _ => cases hev; exact ⟨f1' + 1, by simp [evalSymTree, hmap, hc]⟩
                                  | nil =>
                                      obtain ⟨fn2, hfn2⟩ := ihn n2 slots (effIdx + 1) (fun j => if j == effIdx then some rv else effEnv j) facts
                                        { st with trace := tr' } o f1' hs
                                        (effEnv_update_def effEnv effIdx rv he)
                                        (low3FactsHold_update slots effEnv effIdx rv facts hfa hfr)
                                        (fun x hx => freshEffs_mono (Nat.le_succ _) (hfr x hx)) hbp.2 hev
                                      let fm := Nat.max f1' fn2
                                      have hcm := hMonoCall callee vs st _ f1' fm (Nat.le_max_left _ _) hc
                                      have hnm := evalSymTree_mono onCall onCut hMonoCall hMonoCut _ slots _ (effIdx + 1) _ o fn2 fm (Nat.le_max_right _ _) hfn2
                                      exact ⟨fm + 1, by rw [evalSymTree]; dsimp only; rw [hmap]; dsimp only; rw [hcm]; exact hnm⟩
          | checkTag ev tag =>
              simp only [evalSymTree] at hev ⊢
              cases hv : evalSym slots effEnv ev with
              | none => simp only [hv] at hev ⊢; exact ⟨0, hev⟩
              | some vv =>
                  simp only [hv] at hev ⊢
                  cases htag : ((vv.toUInt64 &&& 7).toNat != tag) with
                  | true => simp only [htag, ite_true] at hev ⊢; exact ⟨0, hev⟩
                  | false =>
                      simp only [htag, Bool.false_eq_true, ite_false] at hev ⊢
                      cases tag with
                      | zero =>
                          obtain ⟨hfa1, hfr1⟩ := checkTag0_facts slots effEnv effIdx 0 ev vv facts hfa hfr hv htag
                          exact ihn n2 slots (effIdx + 1) (fun j => if j == effIdx then some vv else effEnv j) _ st o f1 hs
                            (effEnv_update_def effEnv effIdx vv he)
                            (low3FactsHold_update slots effEnv effIdx vv _ hfa1 hfr1)
                            (fun x hx => freshEffs_mono (Nat.le_succ _) (hfr1 x hx)) hbp.2 hev
                      | succ _ =>
                          exact ihn n2 slots (effIdx + 1) (fun j => if j == effIdx then some vv else effEnv j) facts st o f1 hs
                            (effEnv_update_def effEnv effIdx vv he)
                            (low3FactsHold_update slots effEnv effIdx vv facts hfa hfr)
                            (fun x hx => freshEffs_mono (Nat.le_succ _) (hfr x hx)) hbp.2 hev
          | divS _ _ | remS _ _ | checkBounds _ _ | load _ _ | store _ _ _ | callRt _ _ | printI64 _ | allocFresh _ | reuseInPlace _ _ =>
              exact evalSymTree_eff_noncall _ (by intro _ _ h; cases h) (by intro _ _ h; cases h) onCall onCall onCut
                slots effEnv effIdx _ _ st o f1
                (fun v st' hevn => ihn n2 slots (effIdx + 1) (fun j => if j == effIdx then some v else effEnv j) facts st' o f1 hs
                  (effEnv_update_def effEnv effIdx v he)
                  (low3FactsHold_update slots effEnv effIdx v facts hfa hfr)
                  (fun x hx => freshEffs_mono (Nat.le_succ _) (hfr x hx)) hbp.2 hevn) hev
      | branch c t1 t2 =>
          cases e1 with
          | call callee eargs =>
              have hOneArm : ∀ (taken : Bool) (baseBr recBr : SymTree),
                  symTreeEq (.eff (.call callee eargs) n1) recBr = true →
                  checkBypassArm srcMod (buildAirFnMap srcMod.funcs) nParams effIdx facts callee eargs n1 c taken baseBr = true →
                  ∀ cv, evalSym slots effEnv c = some cv →
                  evalSymTree onCall onCut slots effIdx effEnv
                    (if fwd then .eff (.call callee eargs) n1 else (if (cv != 0) == taken then baseBr else recBr)) st f1 = .done o →
                  ∃ f2, evalSymTree onCall onCut slots effIdx effEnv
                    (if fwd then (if (cv != 0) == taken then baseBr else recBr) else .eff (.call callee eargs) n1) st f2 = .done o := by
                intro taken baseBr recBr hrec hba cv hc hev0
                have hreq := symTreeEq_eq _ _ hrec; subst hreq
                by_cases hhit : ((cv != 0) == taken) = true
                · have htk : (cv != 0) = taken := beq_iff_eq.mp hhit
                  obtain ⟨vs, rv, v, fc, hmap, hrv, hbase, hcont, hcall⟩ :=
                    checkBypassArm_eval_call srcMod slots effEnv nParams effIdx facts callee eargs n1 c cv taken baseBr st hs he hfa hfr hc htk hba
                  subst hbase
                  cases fwd with
                  | true =>
                      simp only [hhit, ite_true] at hev0 ⊢
                      cases f1 with
                      | zero => simp [evalSymTree] at hev0
                      | succ f1' =>
                          simp only [evalSymTree, hmap] at hev0
                          cases hco : onCall callee vs st f1' with
                          | timeout => simp [hco] at hev0
                          | done co =>
                              obtain ⟨fc', hfc'⟩ := hCallSub callee vs st co f1' hco
                              have hcoEq : co = .ret [v] st.trace := evalAirFn_det_local srcMod callee vs st co (.ret [v] st.trace) fc' fc hfc' hcall
                              subst hcoEq
                              simp only [hco] at hev0
                              have hst : { st with trace := st.trace } = st := by cases st; rfl
                              rw [hst, evalSymTree_substSymTreeEff onCall onCut slots effEnv nParams effIdx rv v hs he hrv n1 hcont st f1'] at hev0
                              exact ⟨f1', hev0⟩
                  | false =>
                      simp only [hhit, ite_true, Bool.false_eq_true, ite_false] at hev0 ⊢
                      obtain ⟨fc', hfc'⟩ := hCallSup rfl callee vs st (.ret [v] st.trace) fc hcall
                      rw [← evalSymTree_substSymTreeEff onCall onCut slots effEnv nParams effIdx rv v hs he hrv n1 hcont st f1] at hev0
                      let fm := Nat.max fc' f1
                      have hcm := hMonoCall callee vs st (.ret [v] st.trace) fc' fm (Nat.le_max_left _ _) hfc'
                      have hnm := evalSymTree_mono onCall onCut hMonoCall hMonoCut n1 slots _ (effIdx + 1) st o f1 fm (Nat.le_max_right _ _) hev0
                      have hst : { st with trace := st.trace } = st := by cases st; rfl
                      exact ⟨fm + 1, by rw [evalSymTree]; dsimp only; rw [hmap]; dsimp only; rw [hcm]; dsimp only; rw [hst]; exact hnm⟩
                · have hhf : ((cv != 0) == taken) = false := Bool.eq_false_iff.mpr hhit
                  cases fwd <;> simp only [hhf, Bool.false_eq_true, ite_false, ite_true] at hev0 ⊢ <;> exact ⟨f1, hev0⟩
              simp only [Bool.or_eq_true, Bool.and_eq_true] at hbp
              rcases hbp with ⟨hrec, hba⟩ | ⟨hrec, hba⟩
              · have hcDef : exprDefined nParams effIdx c = true := by
                  simp only [checkBypassArm, Bool.and_eq_true] at hba; exact hba.1.1.2
                obtain ⟨cv, hc⟩ := exprDefined_eval slots effEnv nParams effIdx hs he c hcDef
                have hbrEq : ∀ (f : Nat), evalSymTree onCall onCut slots effIdx effEnv (.branch c t1 t2) st f =
                    evalSymTree onCall onCut slots effIdx effEnv (if (cv != 0) == true then t1 else t2) st f := by
                  intro f; simp only [evalSymTree, hc]; cases (cv != 0) <;> rfl
                cases fwd with
                | true =>
                    simp only [ite_true] at hev ⊢
                    obtain ⟨f2, hf2⟩ := hOneArm true t1 t2 hrec hba cv hc hev
                    exact ⟨f2, (hbrEq f2).trans hf2⟩
                | false =>
                    simp only [Bool.false_eq_true, ite_false] at hev ⊢
                    rw [hbrEq f1] at hev
                    exact hOneArm true t1 t2 hrec hba cv hc hev
              · have hcDef : exprDefined nParams effIdx c = true := by
                  simp only [checkBypassArm, Bool.and_eq_true] at hba; exact hba.1.1.2
                obtain ⟨cv, hc⟩ := exprDefined_eval slots effEnv nParams effIdx hs he c hcDef
                have hbrEq : ∀ (f : Nat), evalSymTree onCall onCut slots effIdx effEnv (.branch c t1 t2) st f =
                    evalSymTree onCall onCut slots effIdx effEnv (if (cv != 0) == false then t2 else t1) st f := by
                  intro f; simp only [evalSymTree, hc]; cases (cv != 0) <;> rfl
                cases fwd with
                | true =>
                    simp only [ite_true] at hev ⊢
                    obtain ⟨f2, hf2⟩ := hOneArm false t2 t1 hrec hba cv hc hev
                    exact ⟨f2, (hbrEq f2).trans hf2⟩
                | false =>
                    simp only [Bool.false_eq_true, ite_false] at hev ⊢
                    rw [hbrEq f1] at hev
                    exact hOneArm false t2 t1 hrec hba cv hc hev
          | _ => simp at hbp
      | _ => simp at hbp

private theorem evalSymTree_symTreeEqModBypass_dir
    (srcMod : AirMod) (fwd : Bool)
    (onCall : String → List Int64 → AirState → Nat → EvalRes)
    (onCut : BlockId → List Int64 → AirState → Nat → EvalRes)
    (hMonoCall : ∀ nm as st o f1 f2, f1 ≤ f2 → onCall nm as st f1 = .done o → onCall nm as st f2 = .done o)
    (hMonoCut : ∀ c as st o f1 f2, f1 ≤ f2 → onCut c as st f1 = .done o → onCut c as st f2 = .done o)
    (hCallSub : ∀ nm as st o f, onCall nm as st f = .done o → ∃ f1, evalAirFn srcMod nm as st f1 = .done o)
    (hCallSup : fwd = false → ∀ nm as st o f1, evalAirFn srcMod nm as st f1 = .done o → ∃ f, onCall nm as st f = .done o)
    (nParams : Nat) (tH tL : SymTree) (slots : Nat → Option Int64) (effIdx : Nat) (effEnv : Nat → Option Int64)
    (facts : List SymExpr) (st : AirState) (o : Obs) (f1 : Nat)
    (hs : ∀ i, i < nParams → (slots i).isSome = true)
    (he : ∀ j, j < effIdx → (effEnv j).isSome = true)
    (hfa : Low3FactsHold slots effEnv facts)
    (hfr : ∀ e, e ∈ facts → FreshEffs effIdx e)
    (hbp : symTreeEqModBypass srcMod (buildAirFnMap srcMod.funcs) nParams effIdx facts tH tL = true)
    (hev : evalSymTree onCall onCut slots effIdx effEnv (if fwd then tH else tL) st f1 = .done o) :
    ∃ f2, evalSymTree onCall onCut slots effIdx effEnv (if fwd then tL else tH) st f2 = .done o := by
  unfold symTreeEqModBypass at hbp
  rcases Bool.or_eq_true_iff.mp hbp with hDir | hFold
  · exact evalSymTree_symTreeEqModBypassCore_dir srcMod fwd onCall onCut hMonoCall hMonoCut hCallSub hCallSup
      nParams tH tL slots effIdx effEnv facts st o f1 hs he hfa hfr hDir hev
  · have hev' : evalSymTree onCall onCut slots effIdx effEnv
        (if fwd then foldPureBranchTree nParams effIdx tH else foldPureBranchTree nParams effIdx tL) st f1 = .done o := by
      cases fwd
      · simp only [Bool.false_eq_true, ite_false] at hev ⊢
        rw [evalSymTree_foldPureBranchTree onCall onCut nParams tL slots effIdx effEnv st f1 hs he]; exact hev
      · simp only [ite_true] at hev ⊢
        rw [evalSymTree_foldPureBranchTree onCall onCut nParams tH slots effIdx effEnv st f1 hs he]; exact hev
    obtain ⟨f2, hf2⟩ := evalSymTree_symTreeEqModBypassCore_dir srcMod fwd onCall onCut hMonoCall hMonoCut hCallSub hCallSup
      nParams (foldPureBranchTree nParams effIdx tH) (foldPureBranchTree nParams effIdx tL)
      slots effIdx effEnv facts st o f1 hs he hfa hfr hFold hev'
    refine ⟨f2, ?_⟩
    cases fwd
    · simp only [Bool.false_eq_true, ite_false] at hf2 ⊢
      rw [← evalSymTree_foldPureBranchTree onCall onCut nParams tH slots effIdx effEnv st f2 hs he]; exact hf2
    · simp only [ite_true] at hf2 ⊢
      rw [← evalSymTree_foldPureBranchTree onCall onCut nParams tL slots effIdx effEnv st f2 hs he]; exact hf2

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

/-- Check one cutpoint pair `(cH, cL)` with fixnum-worker call normalization & leaf bypass. -/
def checkCutPairRefinesWFast (srcMod optMod : AirMod) (fnH fnL : AirFn)
    (bmH bmL : NatMap AirBlk) (fnMapH fnMapL : TvStrMap AirFn) (wMap : TvStrMap Stage1FxWorker)
    (cutsH cutsL : List BlockId) (revMap : List (BlockId × BlockId))
    (inlined : List String) (depth : Nat) (cH cL : BlockId) : Bool :=
  match bmH.find? cH, bmL.find? cL with
  | some bH, some bL =>
      bH.params.length == bL.params.length &&
      varsDistinct bH.params && varsDistinct bL.params &&
      match symExecAirTreeFast srcMod fnH fnMapH bmH cutsH inlined depth (initSymMap bH.params) [] 0 bH.insts bH.term,
            symExecAirTreeFast optMod fnL fnMapL bmL cutsL [] depth (initSymMap bL.params) [] 0 bL.insts bL.term with
      | some tH, some tL =>
          match normFxWorkerCalls wMap 0 [] tL with
          | some tL1 => symTreeEqModBypass srcMod fnMapH bH.params.length 0 [] tH (renameSymTreeCuts revMap tL1)
          | none => false
      | _, _ => false
  | _, _ => false

/-- Check one source function `(fnH, fnL)` with fixnum-worker call normalization & leaf bypass. -/
def checkFnRefinesWFast (srcMod optMod : AirMod) (fnMapH fnMapL : TvStrMap AirFn)
    (witMap : TvStrMap Stage1FnWitness) (wMap : TvStrMap Stage1FxWorker) (fnH fnL : AirFn) : Bool :=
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
          match normFxWorkerCalls wMap 0 [] tL with
          | some tL1 =>
              symTreeEqModBypass srcMod fnMapH fnH.params.length 0 [] tH (renameSymTreeCuts revMap tL1) &&
              cps.all (fun p => checkCutPairRefinesWFast srcMod optMod fnH fnL bmH bmL fnMapH fnMapL wMap cutsH cutsL revMap inlined depth p.1 p.2)
          | none => false
      | _, _ => false
  | _, _ => false

/-- Check one split unchecked fixnum worker `w` (`fnH = owner`, `fnL = worker`) under `low3Facts = w.fixParams.map .slot`. -/
def checkFxWorkerRefinesFast (srcMod optMod : AirMod) (fnMapH fnMapL : TvStrMap AirFn)
    (witMap : TvStrMap Stage1FnWitness) (wMap : TvStrMap Stage1FxWorker)
    (w : Stage1FxWorker) (fnH fnL : AirFn) : Bool :=
  let bmH := buildAirBlkMap fnH.blks
  let bmL := buildAirBlkMap fnL.blks
  let (_, inlined, depth) := resolveFnS1WitFast witMap fnH fnL
  let facts0 := w.fixParams.map SymExpr.slot
  w.fixParams.all (fun i => i < fnH.params.length) &&
  fnH.params.length == fnL.params.length &&
  varsDistinct fnH.params && varsDistinct fnL.params &&
  checkFnOwnership fnH &&
  checkFnOwnership fnL &&
  match fnH.blks, fnL.blks with
  | bH0 :: _, bL0 :: _ =>
      match symExecAirTreeFast srcMod fnH fnMapH bmH [] inlined depth (initSymMap fnH.params) facts0 0 bH0.insts bH0.term,
            symExecAirTreeFast optMod fnL fnMapL bmL [] [] depth (initSymMap fnL.params) facts0 0 bL0.insts bL0.term with
      | some tH, some tL =>
          match normFxWorkerCalls wMap 0 facts0 tL with
          | some tL1 => symTreeEqModBypass srcMod fnMapH fnH.params.length 0 facts0 tH tL1
          | none => false
      | _, _ => false
  | _, _ => false

def checkStage1WithWorkersFast (srcMod optMod : AirMod) (fnMapH fnMapL : TvStrMap AirFn)
    (witMap : TvStrMap Stage1FnWitness) (ws : List Stage1FxWorker) : Bool :=
  let wMap := buildFxWorkerMap ws
  fnNamesDistinct (ws.map (·.workerName)) &&
  srcMod.funcs.all (fun fH =>
    match fnMapL.find? fH.name with
    | some fL => checkFnRefinesWFast srcMod optMod fnMapH fnMapL witMap wMap fH fL
    | none => false) &&
  ws.all (fun w =>
    (fnMapH.find? w.workerName).isNone &&
    match fnMapH.find? w.ownerName, fnMapL.find? w.workerName with
    | some fH, some fL => checkFxWorkerRefinesFast srcMod optMod fnMapH fnMapL witMap wMap w fH fL
    | _, _ => false) &&
  optMod.funcs.all (fun fL => (fnMapH.find? fL.name).isSome || (wMap.find? fL.name).isSome)

/-- Top-level Stage 1 Translation Validation Checker (`AIR-H -> AIR-L`), O(F log F) indexed! -/
def checkStage1Mod (srcMod optMod : AirMod) (wit : Stage1Witness) : Bool :=
  let fnMapH := buildAirFnMap srcMod.funcs
  let fnMapL := buildAirFnMap optMod.funcs
  let witMap := TvStrMap.ofList (wit.fnWits.reverse.map (fun w => (w.fnName, w)))
  checkDirectOnlyMod srcMod &&
  checkDirectOnlyMod optMod &&
  fnNamesDistinct (srcMod.funcs.map (·.name)) &&
  fnNamesDistinct (optMod.funcs.map (·.name)) &&
  if wit.fxWorkers.isEmpty then
    checkModFnsRefinesFast srcMod optMod fnMapH fnMapL witMap srcMod.funcs optMod.funcs
  else
    checkStage1WithWorkersFast srcMod optMod fnMapH fnMapL witMap wit.fxWorkers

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

private theorem checkModFns_eval_eq (srcMod optMod : AirMod) (wit : Stage1Witness)
    (hMod : checkModFnsRefines srcMod optMod wit srcMod.funcs optMod.funcs = true) :
    ∀ (fnName : String) (args : List Int64) (st : AirState) (o : Obs),
      (∃ f1, evalAirFn srcMod fnName args st f1 = .done o) ↔
      (∃ f2, evalAirFn optMod fnName args st f2 = .done o) := by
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

private theorem slots_def_of_len (args : List Int64) (n : Nat) (hlen : args.length = n) :
    ∀ i, i < n → (args[i]?).isSome = true := by
  intro i hi
  have : i < args.length := hlen.symm ▸ hi
  simp [this]

private theorem low3Facts_of_low3Args (fixPs : List Nat) (args : List Int64) (h : Low3Args fixPs args) :
    Low3FactsHold (fun i => args[i]?) (fun _ => none) (fixPs.map SymExpr.slot) ∧
    (∀ e, e ∈ fixPs.map SymExpr.slot → FreshEffs 0 e) := by
  constructor
  · intro e he
    rw [List.mem_map] at he
    obtain ⟨i, hi, rfl⟩ := he
    obtain ⟨v, hv, h0⟩ := h i hi
    exact ⟨v, by simp [evalSym, hv], h0⟩
  · intro e he
    rw [List.mem_map] at he
    obtain ⟨_, _, rfl⟩ := he; trivial

private theorem checkStage1WithWorkers_eval_eq (srcMod optMod : AirMod) (wit : Stage1Witness)
    (hW : checkStage1WithWorkersFast srcMod optMod (buildAirFnMap srcMod.funcs) (buildAirFnMap optMod.funcs)
      (TvStrMap.ofList (wit.fnWits.reverse.map (fun w => (w.fnName, w)))) wit.fxWorkers = true) :
    ∀ (fnName : String) (args : List Int64) (st : AirState) (o : Obs),
      (∃ f, findFn? srcMod fnName = some f) →
      ((∃ f1, evalAirFn srcMod fnName args st f1 = .done o) ↔
       (∃ f2, evalAirFn optMod fnName args st f2 = .done o)) := by
  let witMap := TvStrMap.ofList (wit.fnWits.reverse.map (fun w => (w.fnName, w)))
  let wMap := buildFxWorkerMap wit.fxWorkers
  have hParts : (∀ fH, fH ∈ srcMod.funcs →
      ∃ fL, findFn? optMod fH.name = some fL ∧
        checkFnRefinesWFast srcMod optMod (buildAirFnMap srcMod.funcs) (buildAirFnMap optMod.funcs) witMap wMap fH fL = true) ∧
    (∀ w, w ∈ wit.fxWorkers →
      findFn? srcMod w.workerName = none ∧
      ∃ fH fL, findFn? srcMod w.ownerName = some fH ∧ findFn? optMod w.workerName = some fL ∧
        checkFxWorkerRefinesFast srcMod optMod (buildAirFnMap srcMod.funcs) (buildAirFnMap optMod.funcs) witMap wMap w fH fL = true) ∧
    (∀ fL, fL ∈ optMod.funcs →
      (findFn? srcMod fL.name).isSome = true ∨ (wit.fxWorkers.find? (fun w => w.workerName == fL.name)).isSome = true) := by
    simp only [checkStage1WithWorkersFast, Bool.and_eq_true, List.all_eq_true] at hW
    obtain ⟨⟨⟨_, hSrcAll⟩, hWrkAll⟩, hOptAll⟩ := hW
    refine ⟨?_, ?_, ?_⟩
    · intro fH hm
      have h1 := hSrcAll fH hm
      rw [buildAirFnMap_find?] at h1
      cases hfL : optMod.funcs.find? (fun f => f.name == fH.name) with
      | none => simp [hfL] at h1
      | some fL => simp only [hfL] at h1; exact ⟨fL, hfL, h1⟩
    · intro w hm
      have h1 := hWrkAll w hm
      simp only [buildAirFnMap_find?] at h1
      have hnone : findFn? srcMod w.workerName = none := by
        cases hf : findFn? srcMod w.workerName with
        | none => rfl
        | some _ => change srcMod.funcs.find? (fun f => f.name == w.workerName) = some _ at hf; simp [hf] at h1
      cases hfH : srcMod.funcs.find? (fun f => f.name == w.ownerName) with
      | none => simp [hfH] at h1
      | some fH =>
          cases hfL : optMod.funcs.find? (fun f => f.name == w.workerName) with
          | none => simp [hfH, hfL] at h1
          | some fL => simp only [hfH, hfL] at h1; exact ⟨hnone, fH, fL, hfH, hfL, h1.2⟩
    · intro fL hm
      have h1 := hOptAll fL hm
      simp only [buildAirFnMap_find?, buildFxWorkerMap_find?, Bool.or_eq_true] at h1
      exact h1
  obtain ⟨hSrcAll, hWrkAll, hOptAll⟩ := hParts
  have hFindSrcPair : ∀ nm fH, findFn? srcMod nm = some fH →
      ∃ fL, findFn? optMod nm = some fL ∧
        checkFnRefinesWFast srcMod optMod (buildAirFnMap srcMod.funcs) (buildAirFnMap optMod.funcs) witMap wMap fH fL = true := by
    intro nm fH hfH
    have hm := List.mem_of_find?_eq_some hfH
    have hnm : fH.name = nm := beq_iff_eq.mp (List.find?_some (p := fun (f : AirFn) => f.name == nm) hfH)
    subst hnm; exact hSrcAll fH hm
  have hFindNonWrk : ∀ nm, wit.fxWorkers.find? (fun w => w.workerName == nm) = none →
      findFn? srcMod nm = none → findFn? optMod nm = none := by
    intro nm hnw hns
    cases hfL : findFn? optMod nm with
    | none => rfl
    | some fL =>
        have hm := List.mem_of_find?_eq_some hfL
        have hnm : fL.name = nm := beq_iff_eq.mp (List.find?_some (p := fun (f : AirFn) => f.name == nm) hfL)
        subst hnm
        rcases hOptAll fL hm with hs | hw
        · rw [hns] at hs; cases hs
        · rw [hnw] at hw; cases hw
  -- Forward strong induction on `f1`
  have hFwdW : ∀ f1,
      (∀ nm args st o, wit.fxWorkers.find? (fun w => w.workerName == nm) = none →
        evalAirFn srcMod nm args st f1 = .done o → ∃ f2, evalAirFn optMod nm args st f2 = .done o) ∧
      (∀ w args st o, wit.fxWorkers.find? (fun x => x.workerName == w.workerName) = some w →
        Low3Args w.fixParams args →
        evalAirFn srcMod w.ownerName args st f1 = .done o → ∃ f2, evalAirFn optMod w.workerName args st f2 = .done o) ∧
      (∀ fH fL cH cL bH bL e0H eH args st o,
        checkFnRefinesWFast srcMod optMod (buildAirFnMap srcMod.funcs) (buildAirFnMap optMod.funcs) witMap wMap fH fL = true →
        (cH, cL) ∈ (resolveFnS1WitFast witMap fH fL).1 →
        findBlk? fH cH = some bH → findBlk? fL cL = some bL →
        envBindList e0H bH.params args = some eH →
        evalAirInsts srcMod fH bH.insts bH.term eH st f1 = .done o →
        ∀ e0L eL, envBindList e0L bL.params args = some eL →
        ∃ f2, evalAirInsts optMod fL bL.insts bL.term eL st f2 = .done o) := by
    intro f1
    refine Nat.strongRecOn f1 ?_
    intro f1 ih
    let srcCallOr : String → List Int64 → AirState → Nat → EvalRes := fun nm as st' _ =>
      letI := Classical.propDecidable
      if h : ∃ o', ∃ f', f' < f1 ∧ evalAirFn srcMod nm as st' f' = .done o'
      then .done (Classical.choose h) else .timeout
    have hSrcOr_of : ∀ nm as st' o' f', f' < f1 → evalAirFn srcMod nm as st' f' = .done o' →
        srcCallOr nm as st' 0 = .done o' := by
      intro nm as st' o' f' hlt hev
      have hex : ∃ o2, ∃ f2, f2 < f1 ∧ evalAirFn srcMod nm as st' f2 = .done o2 := ⟨o', f', hlt, hev⟩
      simp only [srcCallOr]
      split
      · rename_i h; obtain ⟨f2, _, hf2⟩ := Classical.choose_spec h
        exact congrArg EvalRes.done (evalAirFn_det_local srcMod nm as st' _ o' f2 f' hf2 hev)
      · rename_i h; exact absurd hex h
    have hSrcOr_elim : ∀ nm as st' o' f, srcCallOr nm as st' f = .done o' →
        ∃ f', f' < f1 ∧ evalAirFn srcMod nm as st' f' = .done o' := by
      intro nm as st' o' f h
      simp only [srcCallOr] at h
      split at h
      · rename_i hex; simp only [EvalRes.done.injEq] at h; subst h; exact Classical.choose_spec hex
      · cases h
    have hRegF : ∀ nm as st' o' f, wit.fxWorkers.find? (fun w => w.workerName == nm) = none →
        srcCallOr nm as st' f = .done o' → ∃ f2, evalAirFn optMod nm as st' f2 = .done o' := by
      intro nm as st' o' f hnw h
      obtain ⟨f', hlt, hev⟩ := hSrcOr_elim nm as st' o' f h
      exact (ih f' hlt).1 nm as st' o' hnw hev
    have hWrkF : ∀ w as st' o' f, wit.fxWorkers.find? (fun x => x.workerName == w.workerName) = some w →
        Low3Args w.fixParams as →
        srcCallOr w.ownerName as st' f = .done o' → ∃ f2, evalAirFn optMod w.workerName as st' f2 = .done o' := by
      intro w as st' o' f hfw hlow h
      obtain ⟨f', hlt, hev⟩ := hSrcOr_elim w.ownerName as st' o' f h
      exact (ih f' hlt).2.1 w as st' o' hfw hlow hev
    have hRunBlkW : ∀ (fH fL : AirFn) (bH bL : AirBlk) (psH psL : List VarId) (e0H eH e0L eL : AirEnv) (args : List Int64) (st : AirState) (o : Obs),
        checkFnRefinesWFast srcMod optMod (buildAirFnMap srcMod.funcs) (buildAirFnMap optMod.funcs) witMap wMap fH fL = true →
        varsDistinct psH = true → varsDistinct psL = true →
        envBindList e0H psH args = some eH → envBindList e0L psL args = some eL →
        (let (cps, inl, dep) := resolveFnS1WitFast witMap fH fL
         match symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap psH) [] 0 bH.insts bH.term,
               symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap psL) [] 0 bL.insts bL.term with
         | some tH, some tL =>
             match normFxWorkerCalls wMap 0 [] tL with
             | some tL1 => symTreeEqModBypass srcMod (buildAirFnMap srcMod.funcs) psH.length 0 [] tH (renameSymTreeCuts (cps.map (fun p => (p.2, p.1))) tL1) = true
             | none => False
         | _, _ => False) →
        evalAirInsts srcMod fH bH.insts bH.term eH st f1 = .done o →
        ∃ f2, evalAirInsts optMod fL bL.insts bL.term eL st f2 = .done o := by
      intro fH fL bH bL psH psL e0H eH e0L eL args st o hfn hdistH hdistL hbindH hbindL hRel h1
      have hfn0 := hfn
      simp only [checkFnRefinesWFast, Bool.and_eq_true] at hfn
      obtain ⟨⟨⟨⟨⟨⟨⟨_, _⟩, _⟩, _⟩, hbij⟩, _⟩, _⟩, hblks⟩ := hfn
      generalize hrw : resolveFnS1WitFast witMap fH fL = rw at hbij hblks hRel
      rcases rw with ⟨cps, inl, dep⟩
      cases hfHb : fH.blks <;> cases hfLb : fL.blks <;> simp only [hfHb, hfLb] at hblks
      all_goals try contradiction
      rw [← hfHb, ← hfLb] at hblks
      cases hsh0 : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap fH.blks) (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 _ _ with
      | none => rw [hsh0] at hblks; cases hblks
      | some _ =>
          cases hsl0 : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap fL.blks) (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 _ _ with
          | none => rw [hsh0, hsl0] at hblks; cases hblks
          | some _ =>
              rw [hsh0, hsl0] at hblks; dsimp only at hblks
              cases hn0 : normFxWorkerCalls wMap 0 [] _ with
              | none => rw [hn0] at hblks; cases hblks
              | some _ =>
                  rw [hn0] at hblks; simp only [Bool.and_eq_true, List.all_eq_true] at hblks
                  dsimp only at hRel
                  cases htH : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap psH) [] 0 bH.insts bH.term with
                  | none => rw [htH] at hRel; exact False.elim hRel
                  | some tH =>
                      cases htL : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap psL) [] 0 bL.insts bL.term with
                      | none => rw [htH, htL] at hRel; exact False.elim hRel
                      | some tL =>
                          rw [htH, htL] at hRel; dsimp only at hRel
                          cases hntL : normFxWorkerCalls wMap 0 [] tL with
                          | none => rw [hntL] at hRel; exact False.elim hRel
                          | some tL1 =>
                              rw [hntL] at hRel; dsimp only at hRel
                              let revMap := cps.map (fun p => (p.2, p.1))
                              let onCutH : BlockId → List Int64 → AirState → Nat → EvalRes := fun cid as st' f' =>
                                match cps.find? (fun p => p.1 == cid) with
                                | some (_, cL') => cutOracle optMod fL cL' as st' f'
                                | none => .timeout
                              let onCutL : BlockId → List Int64 → AirState → Nat → EvalRes := fun cid as st' f' =>
                                if (cps.map Prod.snd).contains cid then cutOracle optMod fL cid as st' f' else onCutH cid as st' f'
                              have honHMono : ∀ c as st' o' fa fb, fa ≤ fb → onCutH c as st' fa = .done o' → onCutH c as st' fb = .done o' := fun _ _ _ _ _ _ _ h => h
                              have honLMono : ∀ c as st' o' fa fb, fa ≤ fb → onCutL c as st' fa = .done o' → onCutL c as st' fb = .done o' := fun _ _ _ _ _ _ _ h => h
                              obtain ⟨hSndH, _⟩ := symExecAirTree_sound srcMod dep fH (cps.map Prod.fst) inl
                                (initSymMap psH) [] 0 bH.insts bH.term tH (fun i => args[i]?) (fun _ => none) eH st
                                (initSymMap_agrees_any e0H psH args eH hdistH hbindH) (initSymMap_fresh psH)
                                (fun _ hm => by cases hm) (fun _ hm => by cases hm) htH
                              obtain ⟨hFH, _⟩ := hSndH srcCallOr onCutH (fun _ _ _ _ _ _ _ h => h) honHMono
                              have hCutFwd : ∀ c b as e1 e1' st' o' f', (cps.map Prod.fst).contains c = true → findBlk? fH c = some b →
                                  envBindList e1 b.params as = some e1' → f' < f1 →
                                  evalAirInsts srcMod fH b.insts b.term e1' st' f' = .done o' → ∃ f2, onCutH c as st' f2 = .done o' := by
                                intro c b as e1 e1' st' o' f' hcm hfb hbe hlt hev
                                obtain ⟨cL', hcm', hfindC⟩ := pairsBijective_lookup_fst hbij hcm
                                have hcp' := hblks.2 (c, cL') hcm'
                                change fH.blks.find? (fun b0 => b0.blkId == c) = some b at hfb
                                simp only [checkCutPairRefinesWFast, buildAirBlkMap_find?, hfb] at hcp'
                                cases hfbL : findBlk? fL cL' with
                                | none => change fL.blks.find? (fun b => b.blkId == cL') = none at hfbL; simp [hfbL] at hcp'
                                | some bL' =>
                                    change fL.blks.find? (fun b => b.blkId == cL') = some bL' at hfbL
                                    simp only [hfbL, Bool.and_eq_true, beq_iff_eq] at hcp'
                                    have hlenB : bL'.params.length = as.length := by
                                      rw [← hcp'.1.1.1]; have his := envBindList_isSome_iff e1 b.params as
                                      rw [hbe] at his; exact beq_iff_eq.mp his.symm
                                    cases hbeL0 : envBindList emptyEnv bL'.params as with
                                    | none => have his := envBindList_isSome_iff emptyEnv bL'.params as; rw [hbeL0, hlenB] at his; simp at his
                                    | some eL0 =>
                                        have hall : ∀ b0 e2 e2', findBlk? fL cL' = some b0 → envBindList e2 b0.params as = some e2' →
                                            ∃ f2, evalAirInsts optMod fL b0.insts b0.term e2' st' f2 = .done o' := by
                                          intro b0 e2 e2' hfb0 hbe0
                                          change fL.blks.find? (fun b => b.blkId == cL') = some b0 at hfb0
                                          rw [hfbL] at hfb0; cases hfb0
                                          exact (ih f' hlt).2.2 fH fL c cL' b bL' e1 e1' as st' o' hfn0 (by rw [hrw]; exact hcm') hfb hfbL hbe hev e2 e2' hbe0
                                        exact ⟨0, by simp only [onCutH, hfindC]; exact cutOracle_of_all optMod fL cL' bL' as emptyEnv eL0 st' o' hfbL hbeL0 hall⟩
                              obtain ⟨ft1, hft1⟩ := hFH o f1 (fun nm as st' o' f' hlt hev => ⟨0, hSrcOr_of nm as st' o' f' hlt hev⟩) hCutFwd h1
                              have hlenA : args.length = psH.length := by
                                have his := envBindList_isSome_iff e0H psH args; rw [hbindH] at his; exact (beq_iff_eq.mp his.symm).symm
                              obtain ⟨ft2, hft2⟩ := evalSymTree_symTreeEqModBypass_dir srcMod true srcCallOr onCutH
                                (fun _ _ _ _ _ _ _ h => h) honHMono
                                (fun nm as st' o' f h => let ⟨f', _, hev⟩ := hSrcOr_elim nm as st' o' f h; ⟨f', hev⟩)
                                (fun h => by cases h) psH.length tH (renameSymTreeCuts revMap tL1)
                                (fun i => args[i]?) 0 (fun _ => none) [] st o ft1
                                (slots_def_of_len args psH.length hlenA) (fun _ hj => by omega) (fun _ hm => by cases hm) (fun _ hm => by cases hm) hRel hft1
                              simp only [ite_true] at hft2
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
                                    simp only [onCutL, hms, ite_true, revMap] at hfindR ⊢; rw [hfindR]; simp only [onCutH, hfindC]
                              rw [evalSymTree_rename_eq srcCallOr onCutH onCutL revMap hCutRen tL1] at hft2
                              obtain ⟨ft3, hft3⟩ := evalSymTree_normFxWorkerCalls_dir wit.fxWorkers false srcCallOr (evalAirFn optMod) onCutL
                                (evalAirFn_mono optMod) honLMono hRegF hWrkF tL (fun i => args[i]?) 0 (fun _ => none) [] tL1 st o ft2
                                (fun _ hm => by cases hm) (fun _ hm => by cases hm) hntL hft2
                              simp only [Bool.false_eq_true, ite_false] at hft3
                              obtain ⟨hSndL, _⟩ := symExecAirTree_sound optMod dep fL (cps.map Prod.snd) []
                                (initSymMap psL) [] 0 bL.insts bL.term tL (fun i => args[i]?) (fun _ => none) eL st
                                (initSymMap_agrees_any e0L psL args eL hdistL hbindL) (initSymMap_fresh psL)
                                (fun _ hm => by cases hm) (fun _ hm => by cases hm) htL
                              obtain ⟨_, hBL⟩ := hSndL (evalAirFn optMod) onCutL (evalAirFn_mono optMod) honLMono
                              exact hBL o ft3 (fun nm as st' o' f' _ h => ⟨f', h⟩)
                                (fun c b as e1 e1' st' o' f' hcm hfb hbe _ hc => by
                                  simp only [onCutL, hcm, ite_true] at hc
                                  exact cutOracle_elim optMod fL c b as e1 e1' st' o' f' hfb hbe hc) hft3
    refine ⟨?_, ?_, ?_⟩
    · intro nm args st o hnw h1
      simp only [evalAirFn] at h1
      cases hfH : findFn? srcMod nm with
      | none =>
          simp only [hfH] at h1
          have hfL := hFindNonWrk nm hnw hfH
          exact ⟨0, by simp only [evalAirFn, hfL]; exact h1⟩
      | some fH =>
          obtain ⟨fL, hfL, hfn⟩ := hFindSrcPair nm fH hfH
          have hfn0 := hfn
          simp only [checkFnRefinesWFast, Bool.and_eq_true, beq_iff_eq] at hfn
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
                      | none => have his := envBindList_isSome_iff emptyEnv fL.params args; rw [hbindL, hlen] at his; simp at his
                      | some eL0 =>
                          have hRel : (let (cps, inl, dep) := resolveFnS1WitFast witMap fH fL
                              match symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 bH0.insts bH0.term,
                                    symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 bL0.insts bL0.term with
                              | some tH, some tL =>
                                  match normFxWorkerCalls wMap 0 [] tL with
                                  | some tL1 => symTreeEqModBypass srcMod (buildAirFnMap srcMod.funcs) fH.params.length 0 [] tH (renameSymTreeCuts (cps.map (fun p => (p.2, p.1))) tL1) = true
                                  | none => False
                              | _, _ => False) := by
                            simp only [hfHb, hfLb] at hblks
                            rw [← hfHb, ← hfLb] at hblks
                            generalize resolveFnS1WitFast witMap fH fL = rw at hblks ⊢; rcases rw with ⟨cps, inl, dep⟩; dsimp only at hblks ⊢
                            cases ht1 : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap fH.blks) (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 bH0.insts bH0.term with
                            | none => rw [ht1] at hblks; cases hblks
                            | some t1 =>
                                cases ht2 : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap fL.blks) (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 bL0.insts bL0.term with
                                | none => rw [ht1, ht2] at hblks; cases hblks
                                | some t2 =>
                                    rw [ht1, ht2] at hblks; dsimp only at hblks
                                    have ht1' : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 bH0.insts bH0.term = some t1 := ht1
                                    have ht2' : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 bL0.insts bL0.term = some t2 := ht2
                                    rw [ht1', ht2']; dsimp only
                                    cases hn : normFxWorkerCalls wMap 0 [] t2 with
                                    | none => rw [hn] at hblks; cases hblks
                                    | some tL1 => rw [hn] at hblks; simp only [Bool.and_eq_true] at hblks; exact hblks.1
                          obtain ⟨f2, hf2⟩ := hRunBlkW fH fL bH0 bL0 fH.params fL.params emptyEnv eH0 emptyEnv eL0 args st o hfn0 hdistH hdistL hbindH hbindL hRel h1
                          exact ⟨f2, by simp only [evalAirFn, hfL, hfLb, hbindL]; exact hf2⟩
    · intro w args st o hfw hlow h1
      have hwm := List.mem_of_find?_eq_some hfw
      obtain ⟨_, fH, fL, hfH, hfL, hchkW⟩ := hWrkAll w hwm
      simp only [checkFxWorkerRefinesFast, Bool.and_eq_true, beq_iff_eq] at hchkW
      obtain ⟨⟨⟨⟨⟨⟨_, hplen⟩, hdistH⟩, hdistL⟩, _⟩, _⟩, hblks⟩ := hchkW
      generalize resolveFnS1WitFast witMap fH fL = rw at hblks; rcases rw with ⟨_, inl, dep⟩
      cases hfHb : fH.blks with
      | nil => simp [hfHb] at hblks
      | cons bH0 _ =>
          cases hfLb : fL.blks with
          | nil => simp [hfHb, hfLb] at hblks
          | cons bL0 _ =>
              simp only [evalAirFn, hfH, hfHb] at h1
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
                  have hlenL : fL.params.length = args.length := by
                    rw [← hplen]; have his := envBindList_isSome_iff emptyEnv fH.params args
                    rw [hbindH] at his; exact beq_iff_eq.mp his.symm
                  have hlenH : args.length = fH.params.length := by
                    have his := envBindList_isSome_iff emptyEnv fH.params args; rw [hbindH] at his; exact (beq_iff_eq.mp his.symm).symm
                  cases hbindL : envBindList emptyEnv fL.params args with
                  | none => have his := envBindList_isSome_iff emptyEnv fL.params args; rw [hbindL, hlenL] at his; simp at his
                  | some eL0 =>
                      simp only [hfHb, hfLb] at hblks; rw [← hfHb, ← hfLb] at hblks
                      cases htH : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap fH.blks) [] inl dep (initSymMap fH.params) (w.fixParams.map SymExpr.slot) 0 bH0.insts bH0.term with
                      | none => rw [htH] at hblks; cases hblks
                      | some tH =>
                          cases htL : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap fL.blks) [] [] dep (initSymMap fL.params) (w.fixParams.map SymExpr.slot) 0 bL0.insts bL0.term with
                          | none => rw [htH, htL] at hblks; cases hblks
                          | some tL =>
                              rw [htH, htL] at hblks; dsimp only at hblks
                              cases hntL : normFxWorkerCalls wMap 0 (w.fixParams.map SymExpr.slot) tL with
                              | none => rw [hntL] at hblks; cases hblks
                              | some tL1 =>
                                  rw [hntL] at hblks; dsimp only at hblks
                                  obtain ⟨hfa0, hfr0⟩ := low3Facts_of_low3Args w.fixParams args hlow
                                  let noCut : BlockId → List Int64 → AirState → Nat → EvalRes := fun _ _ _ _ => .timeout
                                  obtain ⟨hSndH, _⟩ := symExecAirTree_sound srcMod dep fH [] inl
                                    (initSymMap fH.params) (w.fixParams.map SymExpr.slot) 0 bH0.insts bH0.term tH (fun i => args[i]?) (fun _ => none) eH0 st
                                    (initSymMap_agrees_any emptyEnv fH.params args eH0 hdistH hbindH) (initSymMap_fresh fH.params) hfa0 hfr0 htH
                                  obtain ⟨hFH, _⟩ := hSndH srcCallOr noCut (fun _ _ _ _ _ _ _ h => h) (fun _ _ _ _ _ _ _ h => h)
                                  obtain ⟨ft1, hft1⟩ := hFH o f1 (fun nm as st' o' f' hlt hev => ⟨0, hSrcOr_of nm as st' o' f' hlt hev⟩) (fun _ _ _ _ _ _ _ _ hc => by simp at hc) h1
                                  obtain ⟨ft2, hft2⟩ := evalSymTree_symTreeEqModBypass_dir srcMod true srcCallOr noCut
                                    (fun _ _ _ _ _ _ _ h => h) (fun _ _ _ _ _ _ _ h => h)
                                    (fun nm as st' o' f h => let ⟨f', _, hev⟩ := hSrcOr_elim nm as st' o' f h; ⟨f', hev⟩)
                                    (fun h => by cases h) fH.params.length tH tL1 (fun i => args[i]?) 0 (fun _ => none) (w.fixParams.map SymExpr.slot) st o ft1
                                    (slots_def_of_len args fH.params.length hlenH) (fun _ hj => by omega) hfa0 hfr0 hblks hft1
                                  simp only [ite_true] at hft2
                                  obtain ⟨ft3, hft3⟩ := evalSymTree_normFxWorkerCalls_dir wit.fxWorkers false srcCallOr (evalAirFn optMod) noCut
                                    (evalAirFn_mono optMod) (fun _ _ _ _ _ _ _ h => h) hRegF hWrkF tL (fun i => args[i]?) 0 (fun _ => none) (w.fixParams.map SymExpr.slot) tL1 st o ft2
                                    hfa0 hfr0 hntL hft2
                                  simp only [Bool.false_eq_true, ite_false] at hft3
                                  obtain ⟨hSndL, _⟩ := symExecAirTree_sound optMod dep fL [] []
                                    (initSymMap fL.params) (w.fixParams.map SymExpr.slot) 0 bL0.insts bL0.term tL (fun i => args[i]?) (fun _ => none) eL0 st
                                    (initSymMap_agrees_any emptyEnv fL.params args eL0 hdistL hbindL) (initSymMap_fresh fL.params) hfa0 hfr0 htL
                                  obtain ⟨_, hBL⟩ := hSndL (evalAirFn optMod) noCut (evalAirFn_mono optMod) (fun _ _ _ _ _ _ _ h => h)
                                  obtain ⟨f2, hf2⟩ := hBL o ft3 (fun nm as st' o' f' _ h => ⟨f', h⟩) (fun _ _ _ _ _ _ _ _ hc => by simp at hc) hft3
                                  exact ⟨f2, by simp only [evalAirFn, hfL, hfLb, hbindL]; exact hf2⟩
    · intro fH fL cH cL bH bL e0H eH args st o hfn hmem hbH hbL hbindH h1 e0L eL hbindL
      have hfn0 := hfn
      simp only [checkFnRefinesWFast, Bool.and_eq_true] at hfn
      obtain ⟨_, hblks⟩ := hfn
      have hcp : varsDistinct bH.params = true ∧ varsDistinct bL.params = true ∧
          (let (cps, inl, dep) := resolveFnS1WitFast witMap fH fL
           match symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap bH.params) [] 0 bH.insts bH.term,
                 symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap bL.params) [] 0 bL.insts bL.term with
           | some tH, some tL =>
               match normFxWorkerCalls wMap 0 [] tL with
               | some tL1 => symTreeEqModBypass srcMod (buildAirFnMap srcMod.funcs) bH.params.length 0 [] tH (renameSymTreeCuts (cps.map (fun p => (p.2, p.1))) tL1) = true
               | none => False
           | _, _ => False) := by
        generalize resolveFnS1WitFast witMap fH fL = rw at hmem hblks ⊢; rcases rw with ⟨cps, inl, dep⟩
        cases hfHb : fH.blks <;> cases hfLb : fL.blks <;> simp only [hfHb, hfLb] at hblks
        all_goals try contradiction
        cases ht1 : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap ( _ :: _ )) (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 _ _ with
        | none => rw [ht1] at hblks; cases hblks
        | some _ =>
            cases ht2 : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap ( _ :: _ )) (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 _ _ with
            | none => rw [ht1, ht2] at hblks; cases hblks
            | some _ =>
                rw [ht1, ht2] at hblks; dsimp only at hblks
                cases hn0 : normFxWorkerCalls wMap 0 [] _ with
                | none => rw [hn0] at hblks; cases hblks
                | some _ =>
                    rw [hn0] at hblks; simp only [Bool.and_eq_true, List.all_eq_true] at hblks
                    have hc := hblks.2 (cH, cL) hmem
                    rw [← hfHb, ← hfLb] at hc
                    change fH.blks.find? (fun b => b.blkId == cH) = some bH at hbH
                    change fL.blks.find? (fun b => b.blkId == cL) = some bL at hbL
                    simp only [checkCutPairRefinesWFast, buildAirBlkMap_find?, hbH, hbL, Bool.and_eq_true] at hc
                    refine ⟨hc.1.1.2, hc.1.2, ?_⟩
                    dsimp only
                    cases h1' : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap fH.blks) (cps.map Prod.fst) inl dep (initSymMap bH.params) [] 0 bH.insts bH.term with
                    | none => rw [h1'] at hc; cases hc.2
                    | some t1 =>
                        cases h2' : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap fL.blks) (cps.map Prod.snd) [] dep (initSymMap bL.params) [] 0 bL.insts bL.term with
                        | none => rw [h1', h2'] at hc; cases hc.2
                        | some t2 =>
                            rw [h1', h2'] at hc; dsimp only at hc
                            have h1t : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap bH.params) [] 0 bH.insts bH.term = some t1 := h1'
                            have h2t : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap bL.params) [] 0 bL.insts bL.term = some t2 := h2'
                            rw [h1t, h2t]; dsimp only
                            cases hn' : normFxWorkerCalls wMap 0 [] t2 with
                            | none => rw [hn'] at hc; cases hc.2
                            | some tL1 => rw [hn'] at hc; exact hc.2
      exact hRunBlkW fH fL bH bL bH.params bL.params e0H eH e0L eL args st o hfn0 hcp.1 hcp.2.1 hbindH hbindL hcp.2.2 h1
  -- Backward strong induction on `f2`
  have hBwdW : ∀ f2,
      (∀ nm args st o, wit.fxWorkers.find? (fun w => w.workerName == nm) = none →
        evalAirFn optMod nm args st f2 = .done o → ∃ f1, evalAirFn srcMod nm args st f1 = .done o) ∧
      (∀ w args st o, wit.fxWorkers.find? (fun x => x.workerName == w.workerName) = some w →
        Low3Args w.fixParams args →
        evalAirFn optMod w.workerName args st f2 = .done o → ∃ f1, evalAirFn srcMod w.ownerName args st f1 = .done o) ∧
      (∀ fH fL cH cL bH bL e0L eL args st o,
        checkFnRefinesWFast srcMod optMod (buildAirFnMap srcMod.funcs) (buildAirFnMap optMod.funcs) witMap wMap fH fL = true →
        (cH, cL) ∈ (resolveFnS1WitFast witMap fH fL).1 →
        findBlk? fH cH = some bH → findBlk? fL cL = some bL →
        envBindList e0L bL.params args = some eL →
        evalAirInsts optMod fL bL.insts bL.term eL st f2 = .done o →
        ∀ e0H eH, envBindList e0H bH.params args = some eH →
        ∃ f1, evalAirInsts srcMod fH bH.insts bH.term eH st f1 = .done o) := by
    intro f2
    refine Nat.strongRecOn f2 ?_
    intro f2 ih
    let optCallOr : String → List Int64 → AirState → Nat → EvalRes := fun nm as st' _ =>
      letI := Classical.propDecidable
      if h : ∃ o', ∃ f', f' < f2 ∧ evalAirFn optMod nm as st' f' = .done o'
      then .done (Classical.choose h) else .timeout
    have hOptOr_of : ∀ nm as st' o' f', f' < f2 → evalAirFn optMod nm as st' f' = .done o' →
        optCallOr nm as st' 0 = .done o' := by
      intro nm as st' o' f' hlt hev
      have hex : ∃ o2, ∃ f3, f3 < f2 ∧ evalAirFn optMod nm as st' f3 = .done o2 := ⟨o', f', hlt, hev⟩
      simp only [optCallOr]
      split
      · rename_i h; obtain ⟨f3, _, hf3⟩ := Classical.choose_spec h
        exact congrArg EvalRes.done (evalAirFn_det_local optMod nm as st' _ o' f3 f' hf3 hev)
      · rename_i h; exact absurd hex h
    have hOptOr_elim : ∀ nm as st' o' f, optCallOr nm as st' f = .done o' →
        ∃ f', f' < f2 ∧ evalAirFn optMod nm as st' f' = .done o' := by
      intro nm as st' o' f h
      simp only [optCallOr] at h
      split at h
      · rename_i hex; simp only [EvalRes.done.injEq] at h; subst h; exact Classical.choose_spec hex
      · cases h
    have hRegB : ∀ nm as st' o' f, wit.fxWorkers.find? (fun w => w.workerName == nm) = none →
        optCallOr nm as st' f = .done o' → ∃ f1, evalAirFn srcMod nm as st' f1 = .done o' := by
      intro nm as st' o' f hnw h
      obtain ⟨f', hlt, hev⟩ := hOptOr_elim nm as st' o' f h
      exact (ih f' hlt).1 nm as st' o' hnw hev
    have hWrkB : ∀ w as st' o' f, wit.fxWorkers.find? (fun x => x.workerName == w.workerName) = some w →
        Low3Args w.fixParams as →
        optCallOr w.workerName as st' f = .done o' → ∃ f1, evalAirFn srcMod w.ownerName as st' f1 = .done o' := by
      intro w as st' o' f hfw hlow h
      obtain ⟨f', hlt, hev⟩ := hOptOr_elim w.workerName as st' o' f h
      exact (ih f' hlt).2.1 w as st' o' hfw hlow hev
    have hRunBlkWB : ∀ (fH fL : AirFn) (bH bL : AirBlk) (psH psL : List VarId) (e0H eH e0L eL : AirEnv) (args : List Int64) (st : AirState) (o : Obs),
        checkFnRefinesWFast srcMod optMod (buildAirFnMap srcMod.funcs) (buildAirFnMap optMod.funcs) witMap wMap fH fL = true →
        varsDistinct psH = true → varsDistinct psL = true →
        envBindList e0H psH args = some eH → envBindList e0L psL args = some eL →
        (let (cps, inl, dep) := resolveFnS1WitFast witMap fH fL
         match symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap psH) [] 0 bH.insts bH.term,
               symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap psL) [] 0 bL.insts bL.term with
         | some tH, some tL =>
             match normFxWorkerCalls wMap 0 [] tL with
             | some tL1 => symTreeEqModBypass srcMod (buildAirFnMap srcMod.funcs) psH.length 0 [] tH (renameSymTreeCuts (cps.map (fun p => (p.2, p.1))) tL1) = true
             | none => False
         | _, _ => False) →
        evalAirInsts optMod fL bL.insts bL.term eL st f2 = .done o →
        ∃ f1, evalAirInsts srcMod fH bH.insts bH.term eH st f1 = .done o := by
      intro fH fL bH bL psH psL e0H eH e0L eL args st o hfn hdistH hdistL hbindH hbindL hRel h2
      have hfn0 := hfn
      simp only [checkFnRefinesWFast, Bool.and_eq_true] at hfn
      obtain ⟨⟨⟨⟨⟨⟨⟨_, _⟩, _⟩, _⟩, hbij⟩, _⟩, _⟩, hblks⟩ := hfn
      generalize hrw : resolveFnS1WitFast witMap fH fL = rw at hbij hblks hRel
      rcases rw with ⟨cps, inl, dep⟩
      cases hfHb : fH.blks <;> cases hfLb : fL.blks <;> simp only [hfHb, hfLb] at hblks
      all_goals try contradiction
      rw [← hfHb, ← hfLb] at hblks
      cases hsh0 : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap fH.blks) (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 _ _ with
      | none => rw [hsh0] at hblks; cases hblks
      | some _ =>
          cases hsl0 : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap fL.blks) (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 _ _ with
          | none => rw [hsh0, hsl0] at hblks; cases hblks
          | some _ =>
              rw [hsh0, hsl0] at hblks; dsimp only at hblks
              cases hn0 : normFxWorkerCalls wMap 0 [] _ with
              | none => rw [hn0] at hblks; cases hblks
              | some _ =>
                  rw [hn0] at hblks; simp only [Bool.and_eq_true, List.all_eq_true] at hblks
                  dsimp only at hRel
                  cases htH : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap psH) [] 0 bH.insts bH.term with
                  | none => rw [htH] at hRel; exact False.elim hRel
                  | some tH =>
                      cases htL : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap psL) [] 0 bL.insts bL.term with
                      | none => rw [htH, htL] at hRel; exact False.elim hRel
                      | some tL =>
                          rw [htH, htL] at hRel; dsimp only at hRel
                          cases hntL : normFxWorkerCalls wMap 0 [] tL with
                          | none => rw [hntL] at hRel; exact False.elim hRel
                          | some tL1 =>
                              rw [hntL] at hRel; dsimp only at hRel
                              let revMap := cps.map (fun p => (p.2, p.1))
                              let onCutH : BlockId → List Int64 → AirState → Nat → EvalRes := cutOracle srcMod fH
                              let onCutL : BlockId → List Int64 → AirState → Nat → EvalRes := fun cid as st' f' =>
                                match revMap.find? (fun p => p.1 == cid) with
                                | some (_, cH') => cutOracle srcMod fH cH' as st' f'
                                | none => cutOracle srcMod fH cid as st' f'
                              have honHMono : ∀ c as st' o' fa fb, fa ≤ fb → onCutH c as st' fa = .done o' → onCutH c as st' fb = .done o' := fun _ _ _ _ _ _ _ h => h
                              have honLMono : ∀ c as st' o' fa fb, fa ≤ fb → onCutL c as st' fa = .done o' → onCutL c as st' fb = .done o' := fun _ _ _ _ _ _ _ h => h
                              obtain ⟨hSndL, _⟩ := symExecAirTree_sound optMod dep fL (cps.map Prod.snd) []
                                (initSymMap psL) [] 0 bL.insts bL.term tL (fun i => args[i]?) (fun _ => none) eL st
                                (initSymMap_agrees_any e0L psL args eL hdistL hbindL) (initSymMap_fresh psL)
                                (fun _ hm => by cases hm) (fun _ hm => by cases hm) htL
                              obtain ⟨hFL, _⟩ := hSndL optCallOr onCutL (fun _ _ _ _ _ _ _ h => h) honLMono
                              have hCutBwd : ∀ c b as e1 e1' st' o' f', (cps.map Prod.snd).contains c = true → findBlk? fL c = some b →
                                  envBindList e1 b.params as = some e1' → f' < f2 →
                                  evalAirInsts optMod fL b.insts b.term e1' st' f' = .done o' → ∃ f1, onCutL c as st' f1 = .done o' := by
                                intro c b as e1 e1' st' o' f' hcm hfb hbe hlt hev
                                obtain ⟨cH', hcm', hfindR⟩ := pairsBijective_lookup_snd hbij hcm
                                have hcp' := hblks.2 (cH', c) hcm'
                                change fL.blks.find? (fun b0 => b0.blkId == c) = some b at hfb
                                simp only [checkCutPairRefinesWFast, buildAirBlkMap_find?, hfb] at hcp'
                                cases hfbH : findBlk? fH cH' with
                                | none => change fH.blks.find? (fun b => b.blkId == cH') = none at hfbH; simp [hfbH] at hcp'
                                | some bH' =>
                                    change fH.blks.find? (fun b => b.blkId == cH') = some bH' at hfbH
                                    simp only [hfbH, Bool.and_eq_true, beq_iff_eq] at hcp'
                                    have hlenB : bH'.params.length = as.length := by
                                      rw [hcp'.1.1.1]; have his := envBindList_isSome_iff e1 b.params as
                                      rw [hbe] at his; exact beq_iff_eq.mp his.symm
                                    cases hbeH0 : envBindList emptyEnv bH'.params as with
                                    | none => have his := envBindList_isSome_iff emptyEnv bH'.params as; rw [hbeH0, hlenB] at his; simp at his
                                    | some eH0 =>
                                        have hall : ∀ b0 e2 e2', findBlk? fH cH' = some b0 → envBindList e2 b0.params as = some e2' →
                                            ∃ f1, evalAirInsts srcMod fH b0.insts b0.term e2' st' f1 = .done o' := by
                                          intro b0 e2 e2' hfb0 hbe0
                                          change fH.blks.find? (fun b => b.blkId == cH') = some b0 at hfb0
                                          rw [hfbH] at hfb0; cases hfb0
                                          exact (ih f' hlt).2.2 fH fL cH' c bH' b e1 e1' as st' o' hfn0 (by rw [hrw]; exact hcm') hfbH hfb hbe hev e2 e2' hbe0
                                        exact ⟨0, by simp only [onCutL, revMap] at hfindR ⊢; rw [hfindR]; exact cutOracle_of_all srcMod fH cH' bH' as emptyEnv eH0 st' o' hfbH hbeH0 hall⟩
                              obtain ⟨ft1, hft1⟩ := hFL o f2 (fun nm as st' o' f' hlt hev => ⟨0, hOptOr_of nm as st' o' f' hlt hev⟩) hCutBwd h2
                              obtain ⟨ft2, hft2⟩ := evalSymTree_normFxWorkerCalls_dir wit.fxWorkers true optCallOr (evalAirFn srcMod) onCutL
                                (evalAirFn_mono srcMod) honLMono hRegB hWrkB tL (fun i => args[i]?) 0 (fun _ => none) [] tL1 st o ft1
                                (fun _ hm => by cases hm) (fun _ hm => by cases hm) hntL hft1
                              simp only [ite_true] at hft2
                              have hCutRen : ∀ cid as st' f',
                                  onCutH (match revMap.find? (fun p => p.1 == cid) with | some (_, c') => c' | none => cid) as st' f' =
                                  onCutL cid as st' f' := by
                                intro cid as st' f'; simp only [onCutL, onCutH]; cases revMap.find? (fun p => p.1 == cid) <;> rfl
                              rw [← evalSymTree_rename_eq (evalAirFn srcMod) onCutH onCutL revMap hCutRen tL1] at hft2
                              have hlenA : args.length = psH.length := by
                                have his := envBindList_isSome_iff e0H psH args; rw [hbindH] at his; exact (beq_iff_eq.mp his.symm).symm
                              obtain ⟨ft3, hft3⟩ := evalSymTree_symTreeEqModBypass_dir srcMod false (evalAirFn srcMod) onCutH
                                (evalAirFn_mono srcMod) honHMono
                                (fun _ _ _ _ f h => ⟨f, h⟩) (fun _ _ _ _ _ f h => ⟨f, h⟩)
                                psH.length tH (renameSymTreeCuts revMap tL1) (fun i => args[i]?) 0 (fun _ => none) [] st o ft2
                                (slots_def_of_len args psH.length hlenA) (fun _ hj => by omega) (fun _ hm => by cases hm) (fun _ hm => by cases hm) hRel hft2
                              simp only [Bool.false_eq_true, ite_false] at hft3
                              obtain ⟨hSndH, _⟩ := symExecAirTree_sound srcMod dep fH (cps.map Prod.fst) inl
                                (initSymMap psH) [] 0 bH.insts bH.term tH (fun i => args[i]?) (fun _ => none) eH st
                                (initSymMap_agrees_any e0H psH args eH hdistH hbindH) (initSymMap_fresh psH)
                                (fun _ hm => by cases hm) (fun _ hm => by cases hm) htH
                              obtain ⟨_, hBH⟩ := hSndH (evalAirFn srcMod) onCutH (evalAirFn_mono srcMod) honHMono
                              exact hBH o ft3 (fun nm as st' o' f' _ h => ⟨f', h⟩)
                                (fun c b as e1 e1' st' o' f' _ hfb hbe _ hc => cutOracle_elim srcMod fH c b as e1 e1' st' o' f' hfb hbe hc) hft3
    refine ⟨?_, ?_, ?_⟩
    · intro nm args st o hnw h2
      simp only [evalAirFn] at h2
      cases hfH : findFn? srcMod nm with
      | none =>
          have hfL := hFindNonWrk nm hnw hfH
          simp only [hfL] at h2
          exact ⟨0, by simp only [evalAirFn, hfH]; exact h2⟩
      | some fH =>
          obtain ⟨fL, hfL, hfn⟩ := hFindSrcPair nm fH hfH
          have hfn0 := hfn
          simp only [checkFnRefinesWFast, Bool.and_eq_true, beq_iff_eq] at hfn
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
                      | none => have his := envBindList_isSome_iff emptyEnv fH.params args; rw [hbindH, hlen] at his; simp at his
                      | some eH0 =>
                          have hRel : (let (cps, inl, dep) := resolveFnS1WitFast witMap fH fL
                              match symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 bH0.insts bH0.term,
                                    symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 bL0.insts bL0.term with
                              | some tH, some tL =>
                                  match normFxWorkerCalls wMap 0 [] tL with
                                  | some tL1 => symTreeEqModBypass srcMod (buildAirFnMap srcMod.funcs) fH.params.length 0 [] tH (renameSymTreeCuts (cps.map (fun p => (p.2, p.1))) tL1) = true
                                  | none => False
                              | _, _ => False) := by
                            simp only [hfHb, hfLb] at hblks
                            rw [← hfHb, ← hfLb] at hblks
                            generalize resolveFnS1WitFast witMap fH fL = rw at hblks ⊢; rcases rw with ⟨cps, inl, dep⟩; dsimp only at hblks ⊢
                            cases ht1 : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap fH.blks) (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 bH0.insts bH0.term with
                            | none => rw [ht1] at hblks; cases hblks
                            | some t1 =>
                                cases ht2 : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap fL.blks) (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 bL0.insts bL0.term with
                                | none => rw [ht1, ht2] at hblks; cases hblks
                                | some t2 =>
                                    rw [ht1, ht2] at hblks; dsimp only at hblks
                                    have ht1' : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 bH0.insts bH0.term = some t1 := ht1
                                    have ht2' : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 bL0.insts bL0.term = some t2 := ht2
                                    rw [ht1', ht2']; dsimp only
                                    cases hn : normFxWorkerCalls wMap 0 [] t2 with
                                    | none => rw [hn] at hblks; cases hblks
                                    | some tL1 => rw [hn] at hblks; simp only [Bool.and_eq_true] at hblks; exact hblks.1
                          obtain ⟨f1, hf1⟩ := hRunBlkWB fH fL bH0 bL0 fH.params fL.params emptyEnv eH0 emptyEnv eL0 args st o hfn0 hdistH hdistL hbindH hbindL hRel h2
                          exact ⟨f1, by simp only [evalAirFn, hfH, hfHb, hbindH]; exact hf1⟩
    · intro w args st o hfw hlow h2
      have hwm := List.mem_of_find?_eq_some hfw
      obtain ⟨_, fH, fL, hfH, hfL, hchkW⟩ := hWrkAll w hwm
      simp only [checkFxWorkerRefinesFast, Bool.and_eq_true, beq_iff_eq] at hchkW
      obtain ⟨⟨⟨⟨⟨⟨_, hplen⟩, hdistH⟩, hdistL⟩, _⟩, _⟩, hblks⟩ := hchkW
      generalize resolveFnS1WitFast witMap fH fL = rw at hblks; rcases rw with ⟨_, inl, dep⟩
      cases hfHb : fH.blks with
      | nil => simp [hfHb] at hblks
      | cons bH0 _ =>
          cases hfLb : fL.blks with
          | nil => simp [hfHb, hfLb] at hblks
          | cons bL0 _ =>
              simp only [evalAirFn, hfL, hfLb] at h2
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
                  have hlenH : fH.params.length = args.length := by
                    rw [hplen]; have his := envBindList_isSome_iff emptyEnv fL.params args
                    rw [hbindL] at his; exact beq_iff_eq.mp his.symm
                  cases hbindH : envBindList emptyEnv fH.params args with
                  | none => have his := envBindList_isSome_iff emptyEnv fH.params args; rw [hbindH, hlenH] at his; simp at his
                  | some eH0 =>
                      simp only [hfHb, hfLb] at hblks; rw [← hfHb, ← hfLb] at hblks
                      cases htH : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap fH.blks) [] inl dep (initSymMap fH.params) (w.fixParams.map SymExpr.slot) 0 bH0.insts bH0.term with
                      | none => rw [htH] at hblks; cases hblks
                      | some tH =>
                          cases htL : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap fL.blks) [] [] dep (initSymMap fL.params) (w.fixParams.map SymExpr.slot) 0 bL0.insts bL0.term with
                          | none => rw [htH, htL] at hblks; cases hblks
                          | some tL =>
                              rw [htH, htL] at hblks; dsimp only at hblks
                              cases hntL : normFxWorkerCalls wMap 0 (w.fixParams.map SymExpr.slot) tL with
                              | none => rw [hntL] at hblks; cases hblks
                              | some tL1 =>
                                  rw [hntL] at hblks; dsimp only at hblks
                                  obtain ⟨hfa0, hfr0⟩ := low3Facts_of_low3Args w.fixParams args hlow
                                  let noCut : BlockId → List Int64 → AirState → Nat → EvalRes := fun _ _ _ _ => .timeout
                                  obtain ⟨hSndL, _⟩ := symExecAirTree_sound optMod dep fL [] []
                                    (initSymMap fL.params) (w.fixParams.map SymExpr.slot) 0 bL0.insts bL0.term tL (fun i => args[i]?) (fun _ => none) eL0 st
                                    (initSymMap_agrees_any emptyEnv fL.params args eL0 hdistL hbindL) (initSymMap_fresh fL.params) hfa0 hfr0 htL
                                  obtain ⟨hFL, _⟩ := hSndL optCallOr noCut (fun _ _ _ _ _ _ _ h => h) (fun _ _ _ _ _ _ _ h => h)
                                  obtain ⟨ft1, hft1⟩ := hFL o f2 (fun nm as st' o' f' hlt hev => ⟨0, hOptOr_of nm as st' o' f' hlt hev⟩) (fun _ _ _ _ _ _ _ _ hc => by simp at hc) h2
                                  obtain ⟨ft2, hft2⟩ := evalSymTree_normFxWorkerCalls_dir wit.fxWorkers true optCallOr (evalAirFn srcMod) noCut
                                    (evalAirFn_mono srcMod) (fun _ _ _ _ _ _ _ h => h) hRegB hWrkB tL (fun i => args[i]?) 0 (fun _ => none) (w.fixParams.map SymExpr.slot) tL1 st o ft1
                                    hfa0 hfr0 hntL hft1
                                  simp only [ite_true] at hft2
                                  obtain ⟨ft3, hft3⟩ := evalSymTree_symTreeEqModBypass_dir srcMod false (evalAirFn srcMod) noCut
                                    (evalAirFn_mono srcMod) (fun _ _ _ _ _ _ _ h => h)
                                    (fun _ _ _ _ f h => ⟨f, h⟩) (fun _ _ _ _ _ f h => ⟨f, h⟩)
                                    fH.params.length tH tL1 (fun i => args[i]?) 0 (fun _ => none) (w.fixParams.map SymExpr.slot) st o ft2
                                    (slots_def_of_len args fH.params.length hlenH.symm) (fun _ hj => by omega) hfa0 hfr0 hblks hft2
                                  simp only [Bool.false_eq_true, ite_false] at hft3
                                  obtain ⟨hSndH, _⟩ := symExecAirTree_sound srcMod dep fH [] inl
                                    (initSymMap fH.params) (w.fixParams.map SymExpr.slot) 0 bH0.insts bH0.term tH (fun i => args[i]?) (fun _ => none) eH0 st
                                    (initSymMap_agrees_any emptyEnv fH.params args eH0 hdistH hbindH) (initSymMap_fresh fH.params) hfa0 hfr0 htH
                                  obtain ⟨_, hBH⟩ := hSndH (evalAirFn srcMod) noCut (evalAirFn_mono srcMod) (fun _ _ _ _ _ _ _ h => h)
                                  obtain ⟨f1, hf1⟩ := hBH o ft3 (fun nm as st' o' f' _ h => ⟨f', h⟩) (fun _ _ _ _ _ _ _ _ hc => by simp at hc) hft3
                                  exact ⟨f1, by simp only [evalAirFn, hfH, hfHb, hbindH]; exact hf1⟩
    · intro fH fL cH cL bH bL e0L eL args st o hfn hmem hbH hbL hbindL h2 e0H eH hbindH
      have hfn0 := hfn
      simp only [checkFnRefinesWFast, Bool.and_eq_true] at hfn
      obtain ⟨_, hblks⟩ := hfn
      have hcp : varsDistinct bH.params = true ∧ varsDistinct bL.params = true ∧
          (let (cps, inl, dep) := resolveFnS1WitFast witMap fH fL
           match symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap bH.params) [] 0 bH.insts bH.term,
                 symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap bL.params) [] 0 bL.insts bL.term with
           | some tH, some tL =>
               match normFxWorkerCalls wMap 0 [] tL with
               | some tL1 => symTreeEqModBypass srcMod (buildAirFnMap srcMod.funcs) bH.params.length 0 [] tH (renameSymTreeCuts (cps.map (fun p => (p.2, p.1))) tL1) = true
               | none => False
           | _, _ => False) := by
        generalize resolveFnS1WitFast witMap fH fL = rw at hmem hblks ⊢; rcases rw with ⟨cps, inl, dep⟩
        cases hfHb : fH.blks <;> cases hfLb : fL.blks <;> simp only [hfHb, hfLb] at hblks
        all_goals try contradiction
        cases ht1 : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap ( _ :: _ )) (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 _ _ with
        | none => rw [ht1] at hblks; cases hblks
        | some _ =>
            cases ht2 : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap ( _ :: _ )) (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 _ _ with
            | none => rw [ht1, ht2] at hblks; cases hblks
            | some _ =>
                rw [ht1, ht2] at hblks; dsimp only at hblks
                cases hn0 : normFxWorkerCalls wMap 0 [] _ with
                | none => rw [hn0] at hblks; cases hblks
                | some _ =>
                    rw [hn0] at hblks; simp only [Bool.and_eq_true, List.all_eq_true] at hblks
                    have hc := hblks.2 (cH, cL) hmem
                    rw [← hfHb, ← hfLb] at hc
                    change fH.blks.find? (fun b => b.blkId == cH) = some bH at hbH
                    change fL.blks.find? (fun b => b.blkId == cL) = some bL at hbL
                    simp only [checkCutPairRefinesWFast, buildAirBlkMap_find?, hbH, hbL, Bool.and_eq_true] at hc
                    refine ⟨hc.1.1.2, hc.1.2, ?_⟩
                    dsimp only
                    cases h1' : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap fH.blks) (cps.map Prod.fst) inl dep (initSymMap bH.params) [] 0 bH.insts bH.term with
                    | none => rw [h1'] at hc; cases hc.2
                    | some t1 =>
                        cases h2' : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap fL.blks) (cps.map Prod.snd) [] dep (initSymMap bL.params) [] 0 bL.insts bL.term with
                        | none => rw [h1', h2'] at hc; cases hc.2
                        | some t2 =>
                            rw [h1', h2'] at hc; dsimp only at hc
                            have h1t : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap bH.params) [] 0 bH.insts bH.term = some t1 := h1'
                            have h2t : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap bL.params) [] 0 bL.insts bL.term = some t2 := h2'
                            rw [h1t, h2t]; dsimp only
                            cases hn' : normFxWorkerCalls wMap 0 [] t2 with
                            | none => rw [hn'] at hc; cases hc.2
                            | some tL1 => rw [hn'] at hc; exact hc.2
      exact hRunBlkWB fH fL bH bL bH.params bL.params e0H eH e0L eL args st o hfn0 hcp.1 hcp.2.1 hbindH hbindL hcp.2.2 h2
  intro fnName args st o hsrc
  have hnw : wit.fxWorkers.find? (fun w => w.workerName == fnName) = none := by
    cases hfw : wit.fxWorkers.find? (fun w => w.workerName == fnName) with
    | none => rfl
    | some w =>
        have hwm := List.mem_of_find?_eq_some hfw
        have hwn : w.workerName = fnName := beq_iff_eq.mp (List.find?_some (p := fun (x : Stage1FxWorker) => x.workerName == fnName) hfw)
        obtain ⟨hnone, _⟩ := hWrkAll w hwm
        rw [hwn] at hnone
        obtain ⟨f, hf⟩ := hsrc; rw [hnone] at hf; cases hf
  exact ⟨fun ⟨f1, h1⟩ => (hFwdW f1).1 fnName args st o hnw h1,
         fun ⟨f2, h2⟩ => (hBwdW f2).1 fnName args st o hnw h2⟩

/-- Complete two-way finite simulation for every source function between `srcMod` and `optMod`
    whenever `checkStage1Mod = true` (0 sorry!). -/
theorem checkStage1Mod_eval_eq (srcMod optMod : AirMod) (wit : Stage1Witness)
    (hchk : checkStage1Mod srcMod optMod wit = true) :
    ∀ (fnName : String) (args : List Int64) (st : AirState) (o : Obs),
      (∃ f, findFn? srcMod fnName = some f) →
      ((∃ f1, evalAirFn srcMod fnName args st f1 = .done o) ↔
       (∃ f2, evalAirFn optMod fnName args st f2 = .done o)) := by
  intro fnName args st o hsrc
  simp only [checkStage1Mod, Bool.and_eq_true] at hchk
  cases hw : wit.fxWorkers.isEmpty with
  | true =>
      have hMod : checkModFnsRefines srcMod optMod wit srcMod.funcs optMod.funcs = true := by
        have h2 := hchk.2; simp only [hw, ite_true, checkModFnsRefinesFast_eq] at h2; exact h2
      exact checkModFns_eval_eq srcMod optMod wit hMod fnName args st o
  | false =>
      have hW := hchk.2; simp only [hw, Bool.false_eq_true, ite_false] at hW
      exact checkStage1WithWorkers_eval_eq srcMod optMod wit hW fnName args st o hsrc

/-- Stage 1 Refinement Soundness Theorem (`checkStage1Mod = true -> RefinesModH2L`, 0 sorry!). -/
theorem checkStage1Mod_sound (srcMod optMod : AirMod) (wit : Stage1Witness)
    (hchk : checkStage1Mod srcMod optMod wit = true) :
    RefinesModH2L srcMod optMod := by
  intro fnName args tgtObs hsrc hNotUb hTgt
  have heq := checkStage1Mod_eval_eq srcMod optMod wit hchk fnName args {}
  refine ⟨tgtObs, ?_, ?_⟩
  · cases tgtObs with
    | fin o => exact (heq o hsrc).mpr hTgt
    | diverge =>
        intro f1
        cases hr : evalAirFn srcMod fnName args {} f1 with
        | timeout => rfl
        | done o =>
            obtain ⟨f2, hf2⟩ := (heq o hsrc).mp ⟨f1, hr⟩
            have h2 := hTgt f2
            rw [hf2] at h2; contradiction
  · cases tgtObs with
    | diverge => trivial
    | fin o =>
        cases o with
        | ub => exact absurd ((heq .ub hsrc).mpr hTgt) hNotUb
        | ret _ _ => exact ⟨rfl, rfl⟩
        | trap _ _ => exact ⟨rfl, rfl⟩

#print axioms checkStage1Mod_eval_eq
#print axioms checkStage1Mod_sound

/-! ### Call-Closed Subset Stage 1 Checker (`checkStage1ModSubset`) for Dead-Function Shaking -/

/-- Check that every direct `call` instruction callee in `optMod` that exists in `srcMod` also survives in `optMod`. -/
def checkAirInstCallsInOpt (fnMapH fnMapL : TvStrMap AirFn) (ins : AirInst) : Bool :=
  match ins.op with
  | .call c _ => if (fnMapH.find? c).isSome then (fnMapL.find? c).isSome else true
  | _ => true

/-- Check that every `tailcall` terminator callee in `optMod` that exists in `srcMod` also survives in `optMod`. -/
def checkAirTermCallsInOpt (fnMapH fnMapL : TvStrMap AirFn) (t : AirTerm) : Bool :=
  match t with
  | .tailcall c _ => if (fnMapH.find? c).isSome then (fnMapL.find? c).isSome else true
  | _ => true

/-- Call-closure check for shaken `optMod`: every `call`/`tailcall` callee `c` inside `optMod.funcs`
    with `(findFn? srcMod c).isSome` also satisfies `(findFn? optMod c).isSome`. -/
def checkOptCallsInOpt (srcMod optMod : AirMod) : Bool :=
  let fnMapH := buildAirFnMap srcMod.funcs
  let fnMapL := buildAirFnMap optMod.funcs
  optMod.funcs.all (fun fL =>
    fL.blks.all (fun b =>
      b.insts.all (checkAirInstCallsInOpt fnMapH fnMapL) &&
      checkAirTermCallsInOpt fnMapH fnMapL b.term))

def checkStage1SubsetFast (srcMod optMod : AirMod) (fnMapH fnMapL : TvStrMap AirFn)
    (witMap : TvStrMap Stage1FnWitness) (ws : List Stage1FxWorker) : Bool :=
  let wMap := buildFxWorkerMap ws
  fnNamesDistinct (ws.map (·.workerName)) &&
  ws.all (fun w =>
    (fnMapH.find? w.workerName).isNone &&
    match fnMapH.find? w.ownerName, fnMapL.find? w.workerName with
    | some fH, some fL => checkFxWorkerRefinesFast srcMod optMod fnMapH fnMapL witMap wMap w fH fL
    | _, _ => false) &&
  optMod.funcs.all (fun fL =>
    match wMap.find? fL.name with
    | some _ => true
    | none =>
        match fnMapH.find? fL.name with
        | some fH => checkFnRefinesWFast srcMod optMod fnMapH fnMapL witMap wMap fH fL
        | none => false)

/-- Top-level Subset Stage 1 Translation Validation Checker (`AIR-H -> shaken AIR-L`), supporting
    dead-function shaking after `-O2` inlining (O(F log F) indexed!). -/
def checkStage1ModSubset (srcMod optMod : AirMod) (wit : Stage1Witness) : Bool :=
  let fnMapH := buildAirFnMap srcMod.funcs
  let fnMapL := buildAirFnMap optMod.funcs
  let witMap := TvStrMap.ofList (wit.fnWits.reverse.map (fun w => (w.fnName, w)))
  checkDirectOnlyMod srcMod &&
  checkDirectOnlyMod optMod &&
  fnNamesDistinct (srcMod.funcs.map (·.name)) &&
  fnNamesDistinct (optMod.funcs.map (·.name)) &&
  checkOptCallsInOpt srcMod optMod &&
  checkStage1SubsetFast srcMod optMod fnMapH fnMapL witMap wit.fxWorkers

private def SymTreeCallsIn (P : String → Prop) : SymTree → Prop
  | .ret _ => True
  | .trap _ => True
  | .jmp _ _ => True
  | .tailcall c _ => P c
  | .eff e next => (match e with | .call c _ => P c | _ => True) ∧ SymTreeCallsIn P next
  | .branch _ t f => SymTreeCallsIn P t ∧ SymTreeCallsIn P f
  | .letJoin l c => SymTreeCallsIn P l ∧ SymTreeCallsIn P c

private theorem symTreeCallsIn_normIte {P : String → Prop} (c : SymExpr) {t f : SymTree}
    (ht : SymTreeCallsIn P t) (hf : SymTreeCallsIn P f) :
    SymTreeCallsIn P (normIte c t f) := by
  unfold normIte
  split
  · split <;> assumption
  all_goals first
    | (split <;> first | exact ⟨hf, ht⟩ | exact ⟨ht, hf⟩)
    | exact ⟨hf, ht⟩
    | exact ⟨ht, hf⟩

private theorem symExecAirRoArm_calls_in {P : String → Prop} (m : NatMap SymExpr) (facts : List SymExpr)
    (nextEff : Nat) (retVar : VarId) (insts : List AirInst) (arm : SymTree)
    (h : symExecAirRoArm m facts nextEff retVar insts = some arm) :
    SymTreeCallsIn P arm := by
  induction insts generalizing m nextEff arm with
  | nil =>
      dsimp only [symExecAirRoArm] at h
      cases hf : m.find? retVar with
      | none => rw [hf] at h; cases h
      | some _ => rw [hf] at h; cases h; trivial
  | cons ins rest ih =>
      dsimp only [symExecAirRoArm] at h
      cases hop : ins.op <;> rw [hop] at h <;> dsimp only at h
      all_goals try cases h
      · exact ih _ _ _ h
      · exact ih _ _ _ h
      · cases hf : m.find? _ <;> rw [hf] at h
        · cases h
        · exact ih _ _ _ h
      · cases hf1 : m.find? _ <;> rw [hf1] at h
        · cases h
        · cases hf2 : m.find? _ <;> rw [hf2] at h
          · cases h
          · exact ih _ _ _ h
      · cases hf : m.find? _ <;> rw [hf] at h
        · cases h
        · exact ih _ _ _ h
      · cases hf1 : m.find? _ <;> rw [hf1] at h
        · cases h
        · cases hf2 : m.find? _ <;> rw [hf2] at h
          · cases h
          · cases hf3 : m.find? _ <;> rw [hf3] at h
            · cases h
            · exact ih _ _ _ h
      · cases hf : m.find? _ <;> rw [hf] at h
        · cases h
        · dsimp only at h
          cases hr : symExecAirRoArm _ _ _ _ _ <;> rw [hr] at h
          · cases h
          · cases h; exact ⟨trivial, ih _ _ _ hr⟩
      · cases hf1 : m.find? _ <;> rw [hf1] at h
        · cases h
        · cases hf2 : m.find? _ <;> rw [hf2] at h
          · cases h
          · dsimp only at h
            cases hr : symExecAirRoArm _ _ _ _ _ <;> rw [hr] at h
            · cases h
            · cases h; exact ⟨trivial, ih _ _ _ hr⟩
      · cases hf1 : m.find? _ <;> rw [hf1] at h
        · cases h
        · cases hf2 : m.find? _ <;> rw [hf2] at h
          · cases h
          · dsimp only at h
            split at h
            · split at h
              · cases hr : symExecAirRoArm _ _ _ _ _ <;> rw [hr] at h
                · cases h
                · cases h; exact ⟨trivial, ih _ _ _ hr⟩
              · cases h
            · cases h
      · exact ih _ _ _ h

private theorem findAirRoJoin_calls_in {P : String → Prop} {fn : AirFn}
    {cuts : List BlockId} {m : NatMap SymExpr} {facts : List SymExpr} {nextEff : Nat}
    {ec : SymExpr} {tb fb : BlockId} {bt bf jBlk : AirBlk} {tArgs fArgs : List VarId}
    {jp : VarId} {armT armF : SymTree}
    (hbt : bt ∈ fn.blks) (hbf : bf ∈ fn.blks)
    (h : findAirRoJoin (buildAirBlkMap fn.blks) cuts m facts nextEff ec tb fb bt bf tArgs fArgs = some (jBlk, jp, armT, armF)) :
    SymTreeCallsIn P armT ∧ SymTreeCallsIn P armF ∧ jBlk ∈ fn.blks := by
  unfold findAirRoJoin at h
  split at h
  · cases h
  · split at h
    · split at h
      · rename_i j1 rt j2 rf
        split at h
        · split at h
          · rename_i jb hj
            split at h
            · rename_i p
              split at h
              · rename_i a1 a2 ha1 ha2
                cases h
                rw [buildAirBlkMap_find?] at hj
                exact ⟨symExecAirRoArm_calls_in _ _ _ _ _ _ ha1,
                       symExecAirRoArm_calls_in _ _ _ _ _ _ ha2,
                       List.mem_of_find?_eq_some hj⟩
              · cases h
            · cases h
          · cases h
        · cases h
      · cases h
    · split at h
      · split at h
        · rename_i j1 rt rf p
          split at h
          · split at h
            · rename_i a1 ef ha1 _
              cases h
              exact ⟨symExecAirRoArm_calls_in _ _ _ _ _ _ ha1, trivial, hbf⟩
            · cases h
          · cases h
        · cases h
      · split at h
        · split at h
          · rename_i rt p j2 rf
            split at h
            · split at h
              · rename_i et a2 _ ha2
                cases h
                exact ⟨trivial, symExecAirRoArm_calls_in _ _ _ _ _ _ ha2, hbt⟩
              · cases h
            · cases h
          · cases h
        · cases h

private theorem symExecAirTree_noInline_calls_in {P : String → Prop} (mod : AirMod) (fn : AirFn)
    (hFn : ∀ b, b ∈ fn.blks →
      (∀ ins, ins ∈ b.insts → match ins.op with | .call c _ => P c | _ => True) ∧
      (match b.term with | .tailcall c _ => P c | _ => True)) :
    ∀ (depth : Nat) (cuts : List BlockId) (m : NatMap SymExpr) (facts : List SymExpr) (nextEff : Nat)
      (insts : List AirInst) (term : AirTerm) (tree : SymTree),
      (∀ ins, ins ∈ insts → match ins.op with | .call c _ => P c | _ => True) →
      (match term with | .tailcall c _ => P c | _ => True) →
      symExecAirTree mod fn cuts [] depth m facts nextEff insts term = some tree →
      SymTreeCallsIn P tree := by
  intro depth
  induction depth with
  | zero => intro _ _ _ _ _ _ _ _ _ h; simp [symExecAirTree, symExecAirTreeFast] at h
  | succ depth ihD =>
      intro cuts m facts nextEff insts
      induction insts generalizing m facts nextEff with
      | nil =>
          intro term tree _ hT h
          unfold symExecAirTree symExecAirTreeFast symExecAirInstsAux at h; dsimp only at h
          cases term with
          | ret vs =>
              dsimp only at h
              cases hv : symLookupList m vs <;> rw [hv] at h
              · cases h
              · cases h; trivial
          | trap k => dsimp only at h; cases h; trivial
          | tailcall callee args =>
              dsimp only at h
              cases hv : symLookupList m args <;> rw [hv] at h
              · cases h
              · simp only [List.contains_nil, Bool.false_eq_true, ite_false, Option.some.injEq] at h
                subst h; exact hT
          | jmp tgt args =>
              dsimp only at h
              cases hv : symLookupList m args <;> rw [hv] at h
              · cases h
              · cases hb : (buildAirBlkMap fn.blks).find? tgt <;> rw [hb] at h
                · cases h
                · dsimp only at h
                  split at h
                  · split at h
                    · cases h; trivial
                    · cases h
                  · cases hs : symBindParams m _ _ <;> rw [hs] at h
                    · cases h
                    · rw [buildAirBlkMap_find?] at hb
                      have hbm := hFn _ (List.mem_of_find?_eq_some hb)
                      exact ihD cuts _ facts nextEff _ _ tree hbm.1 hbm.2 h
          | br cond tb fb tArgs fArgs =>
              dsimp only at h
              cases hc : m.find? cond <;> rw [hc] at h
              · cases h
              · cases hbt : (buildAirBlkMap fn.blks).find? tb <;> rw [hbt] at h
                · cases h
                · rename_i bt
                  cases hbf : (buildAirBlkMap fn.blks).find? fb <;> rw [hbf] at h
                  · cases h
                  · rename_i bf
                    dsimp only at h
                    rw [buildAirBlkMap_find?] at hbt hbf
                    have hbtM := List.mem_of_find?_eq_some hbt
                    have hbfM := List.mem_of_find?_eq_some hbf
                    split at h
                    · cases h; trivial
                    · split at h
                      · rename_i jId jBlk mergedArgs hmr
                        split at h
                        · cases h; trivial
                        · cases hs : symBindParams m jBlk.params mergedArgs <;> rw [hs] at h
                          · cases h
                          · have hjMem : jBlk ∈ fn.blks := by
                              split at hmr
                              · split at hmr
                                · split at hmr
                                  · split at hmr
                                    · rename_i jb _ _ hjb _ _
                                      split at hmr
                                      · cases hmr; rw [buildAirBlkMap_find?] at hjb; exact List.mem_of_find?_eq_some hjb
                                      · cases hmr
                                    · cases hmr
                                  · cases hmr
                                · cases hmr
                              · cases hmr
                            have hjm := hFn jBlk hjMem
                            exact ihD cuts _ facts nextEff _ _ tree hjm.1 hjm.2 h
                      · cases hro : findAirRoJoin (buildAirBlkMap fn.blks) cuts m facts nextEff _ tb fb bt bf tArgs fArgs with
                        | some res =>
                            rw [hro] at h; dsimp only at h
                            rcases res with ⟨jBlk, jp, armT, armF⟩
                            obtain ⟨haT, haF, hjMem⟩ := findAirRoJoin_calls_in hbtM hbfM hro
                            cases hrec : symExecAirTreeFast mod fn (buildAirFnMap mod.funcs) (buildAirBlkMap fn.blks) cuts [] depth _ facts (nextEff + 1) jBlk.insts jBlk.term with
                            | none => rw [hrec] at h; cases h
                            | some ctree =>
                                rw [hrec] at h; cases h
                                have hjm := hFn jBlk hjMem
                                exact ⟨symTreeCallsIn_normIte _ haT haF, ihD cuts _ facts (nextEff + 1) _ _ ctree hjm.1 hjm.2 hrec⟩
                        | none =>
                            rw [hro] at h; dsimp only at h
                            split at h
                            · rename_i mT mF _ _
                              cases htR : (if cuts.contains tb && tArgs.isEmpty && bt.params.isEmpty then some (.jmp tb [])
                                  else symExecAirTreeFast mod fn (buildAirFnMap mod.funcs) (buildAirBlkMap fn.blks) cuts [] depth mT (addCondFacts _ true facts) nextEff bt.insts bt.term) with
                              | none => rw [htR] at h; cases h
                              | some tt =>
                                  cases hfR : (if cuts.contains fb && fArgs.isEmpty && bf.params.isEmpty then some (.jmp fb [])
                                      else symExecAirTreeFast mod fn (buildAirFnMap mod.funcs) (buildAirBlkMap fn.blks) cuts [] depth mF (addCondFacts _ false facts) nextEff bf.insts bf.term) with
                                  | none => rw [htR, hfR] at h; cases h
                                  | some ft =>
                                      rw [htR, hfR] at h; cases h
                                      have htt : SymTreeCallsIn P tt := by
                                        split at htR
                                        · cases htR; trivial
                                        · exact ihD cuts mT _ nextEff _ _ tt (hFn _ hbtM).1 (hFn _ hbtM).2 htR
                                      have hft : SymTreeCallsIn P ft := by
                                        split at hfR
                                        · cases hfR; trivial
                                        · exact ihD cuts mF _ nextEff _ _ ft (hFn _ hbfM).1 (hFn _ hbfM).2 hfR
                                      exact symTreeCallsIn_normIte _ htt hft
                            · cases h
      | cons ins rest ih =>
          intro term tree hI hT h
          have hIns := hI ins (List.mem_cons_self ..)
          have hRest : ∀ x, x ∈ rest → match x.op with | .call c _ => P c | _ => True :=
            fun x hx => hI x (List.mem_cons_of_mem _ hx)
          unfold symExecAirTree symExecAirTreeFast symExecAirInstsAux at h; dsimp only at h
          cases hop : ins.op <;> rw [hop] at h hIns <;> dsimp only at h hIns
          · exact ih _ facts nextEff term tree hRest hT h
          · exact ih _ facts nextEff term tree hRest hT h
          · cases hf : m.find? _ <;> rw [hf] at h
            · cases h
            · exact ih _ facts nextEff term tree hRest hT h
          · cases hf1 : m.find? _ <;> rw [hf1] at h
            · cases h
            · cases hf2 : m.find? _ <;> rw [hf2] at h
              · cases h
              · exact ih _ facts nextEff term tree hRest hT h
          · cases hf : m.find? _ <;> rw [hf] at h
            · cases h
            · exact ih _ facts nextEff term tree hRest hT h
          · cases hf1 : m.find? _ <;> rw [hf1] at h
            · cases h
            · cases hf2 : m.find? _ <;> rw [hf2] at h
              · cases h
              · cases hf3 : m.find? _ <;> rw [hf3] at h
                · cases h
                · exact ih _ facts nextEff term tree hRest hT h
          · cases hf1 : m.find? _ <;> rw [hf1] at h
            · cases h
            · cases hf2 : m.find? _ <;> rw [hf2] at h
              · cases h
              · dsimp only at h
                cases hr : symExecAirInstsAux mod fn _ _ cuts [] _ _ facts (nextEff + 1) rest term with
                | none => rw [hr] at h; cases h
                | some cont => rw [hr] at h; cases h; exact ⟨trivial, ih _ facts (nextEff + 1) term cont hRest hT hr⟩
          · cases hf1 : m.find? _ <;> rw [hf1] at h
            · cases h
            · cases hf2 : m.find? _ <;> rw [hf2] at h
              · cases h
              · dsimp only at h
                cases hr : symExecAirInstsAux mod fn _ _ cuts [] _ _ facts (nextEff + 1) rest term with
                | none => rw [hr] at h; cases h
                | some cont => rw [hr] at h; cases h; exact ⟨trivial, ih _ facts (nextEff + 1) term cont hRest hT hr⟩
          · cases hf1 : m.find? _ <;> rw [hf1] at h
            · cases h
            · cases hf2 : m.find? _ <;> rw [hf2] at h
              · cases h
              · dsimp only at h
                split at h
                · exact ih _ facts nextEff term tree hRest hT h
                · cases hr : symExecAirInstsAux mod fn _ _ cuts [] _ _ facts (nextEff + 1) rest term with
                  | none => rw [hr] at h; cases h
                  | some cont => rw [hr] at h; cases h; exact ⟨trivial, ih _ facts (nextEff + 1) term cont hRest hT hr⟩
          · split at h
            · cases h
            · cases hf : m.find? _ <;> rw [hf] at h
              · cases h
              · dsimp only at h
                cases hr : symExecAirInstsAux mod fn _ _ cuts [] _ _ _ nextEff rest term with
                | none => rw [hr] at h; cases h
                | some cont => rw [hr] at h; cases h; exact symTreeCallsIn_normIte _ (ih _ _ nextEff term cont hRest hT hr) trivial
          · cases hf : m.find? _ <;> rw [hf] at h
            · cases h
            · dsimp only at h
              cases hr : symExecAirInstsAux mod fn _ _ cuts [] _ _ facts (nextEff + 1) rest term with
              | none => rw [hr] at h; cases h
              | some cont => rw [hr] at h; cases h; exact ⟨trivial, ih _ facts (nextEff + 1) term cont hRest hT hr⟩
          · cases hf1 : m.find? _ <;> rw [hf1] at h
            · cases h
            · cases hf2 : m.find? _ <;> rw [hf2] at h
              · cases h
              · dsimp only at h
                cases hr : symExecAirInstsAux mod fn _ _ cuts [] _ _ facts (nextEff + 1) rest term with
                | none => rw [hr] at h; cases h
                | some cont => rw [hr] at h; cases h; exact ⟨trivial, ih _ facts (nextEff + 1) term cont hRest hT hr⟩
          · cases hf1 : m.find? _ <;> rw [hf1] at h
            · cases h
            · cases hf2 : m.find? _ <;> rw [hf2] at h
              · cases h
              · dsimp only at h
                cases hr : symExecAirInstsAux mod fn _ _ cuts [] _ _ facts (nextEff + 1) rest term with
                | none => rw [hr] at h; cases h
                | some cont => rw [hr] at h; cases h; exact ⟨trivial, ih _ facts (nextEff + 1) term cont hRest hT hr⟩
          · cases hv : symLookupList m _ <;> rw [hv] at h
            · cases h
            · dsimp only at h
              simp only [List.contains_nil, Bool.false_eq_true, ite_false] at h
              cases hr : symExecAirInstsAux mod fn _ _ cuts [] _ _ facts (nextEff + 1) rest term with
              | none => rw [hr] at h; cases h
              | some cont => rw [hr] at h; cases h; exact ⟨hIns, ih _ facts (nextEff + 1) term cont hRest hT hr⟩
          · cases hv : symLookupList m _ <;> rw [hv] at h
            · cases h
            · dsimp only at h
              split at h
              · split at h
                · cases hr : symExecAirInstsAux mod fn _ _ cuts [] _ _ facts (nextEff + 1) rest term with
                  | none => rw [hr] at h; cases h
                  | some cont => rw [hr] at h; cases h; exact ⟨trivial, ih _ facts (nextEff + 1) term cont hRest hT hr⟩
                · cases hr : symExecAirInstsAux mod fn _ _ cuts [] _ _ facts (nextEff + 1) rest term with
                  | none => rw [hr] at h; cases h
                  | some cont => rw [hr] at h; cases h; exact ⟨trivial, ih _ facts (nextEff + 1) term cont hRest hT hr⟩
                · cases hr1 : symExecAirInstsAux mod fn _ _ cuts [] _ _ facts (nextEff + 1) rest term with
                  | none => rw [hr1] at h; cases h
                  | some cL =>
                      cases hr2 : symExecAirInstsAux mod fn _ _ cuts [] _ _ facts (nextEff + 1) rest term with
                      | none => rw [hr1, hr2] at h; cases h
                      | some cR =>
                          rw [hr1, hr2] at h; cases h
                          exact symTreeCallsIn_normIte _
                            ⟨trivial, ih _ facts (nextEff + 1) term cL hRest hT hr1⟩
                            ⟨trivial, ih _ facts (nextEff + 1) term cR hRest hT hr2⟩
              · cases hr : symExecAirInstsAux mod fn _ _ cuts [] _ _ facts (nextEff + 1) rest term with
                | none => rw [hr] at h; cases h
                | some cont => rw [hr] at h; cases h; exact ⟨trivial, ih _ facts (nextEff + 1) term cont hRest hT hr⟩
          · cases hf1 : m.find? _ <;> rw [hf1] at h
            · cases h
            · cases hf2 : m.find? _ <;> rw [hf2] at h
              · cases h
              · dsimp only at h
                cases hr : symExecAirInstsAux mod fn _ _ cuts [] _ _ facts (nextEff + 1) rest term with
                | none => rw [hr] at h; cases h
                | some cont =>
                    rw [hr] at h; cases h
                    have hc := ih _ facts (nextEff + 1) term cont hRest hT hr
                    exact symTreeCallsIn_normIte _ ⟨trivial, hc⟩ (symTreeCallsIn_normIte _ ⟨trivial, hc⟩ trivial)
          · cases h
          · cases h
          · cases hf : m.find? _ <;> rw [hf] at h
            · cases h
            · dsimp only at h
              cases hr : symExecAirInstsAux mod fn _ _ cuts [] _ _ facts (nextEff + 1) rest term with
              | none => rw [hr] at h; cases h
              | some cont => rw [hr] at h; cases h; exact ⟨trivial, ih _ facts (nextEff + 1) term cont hRest hT hr⟩
          · cases hf : m.find? _ <;> rw [hf] at h
            · cases h
            · dsimp only at h
              cases hr : symExecAirInstsAux mod fn _ _ cuts [] _ _ facts (nextEff + 1) rest term with
              | none => rw [hr] at h; cases h
              | some cont => rw [hr] at h; cases h; exact ⟨trivial, ih _ facts (nextEff + 1) term cont hRest hT hr⟩
          · cases hf1 : m.find? _ <;> rw [hf1] at h
            · cases h
            · cases hf2 : m.find? _ <;> rw [hf2] at h
              · cases h
              · dsimp only at h
                cases hr : symExecAirInstsAux mod fn _ _ cuts [] _ _ facts (nextEff + 1) rest term with
                | none => rw [hr] at h; cases h
                | some cont => rw [hr] at h; cases h; exact ⟨trivial, ih _ facts (nextEff + 1) term cont hRest hT hr⟩
          · exact ih _ facts nextEff term tree hRest hT h

private theorem evalSymTree_normFxWorkerCalls_dir_calls
    {P : String → Prop}
    (ws : List Stage1FxWorker) (fwd : Bool)
    (onCall1 onCall2 : String → List Int64 → AirState → Nat → EvalRes)
    (onCut : BlockId → List Int64 → AirState → Nat → EvalRes)
    (hMono2 : ∀ nm as st o f1 f2, f1 ≤ f2 → onCall2 nm as st f1 = .done o → onCall2 nm as st f2 = .done o)
    (hMonoCut : ∀ c as st o f1 f2, f1 ≤ f2 → onCut c as st f1 = .done o → onCut c as st f2 = .done o)
    (hReg : ∀ nm as st o f1, ws.find? (fun w => w.workerName == nm) = none → P nm →
      onCall1 nm as st f1 = .done o → ∃ f2, onCall2 nm as st f2 = .done o)
    (hWrk : ∀ w as st o f1, ws.find? (fun x => x.workerName == w.workerName) = some w →
      Low3Args w.fixParams as →
      onCall1 (if fwd then w.workerName else w.ownerName) as st f1 = .done o →
      ∃ f2, onCall2 (if fwd then w.ownerName else w.workerName) as st f2 = .done o)
    (tL : SymTree) :
    ∀ slots effIdx effEnv facts tL' st o f1,
      SymTreeCallsIn P tL →
      Low3FactsHold slots effEnv facts →
      (∀ e, e ∈ facts → FreshEffs effIdx e) →
      normFxWorkerCalls (buildFxWorkerMap ws) effIdx facts tL = some tL' →
      evalSymTree onCall1 onCut slots effIdx effEnv (if fwd then tL else tL') st f1 = .done o →
      ∃ f2, evalSymTree onCall2 onCut slots effIdx effEnv (if fwd then tL' else tL) st f2 = .done o := by
  induction tL with
  | ret vs =>
      intro slots effIdx effEnv facts tL' st o f1 _ _ _ hn hev
      simp [normFxWorkerCalls] at hn; subst hn; cases fwd <;> exact ⟨f1, hev⟩
  | trap k =>
      intro slots effIdx effEnv facts tL' st o f1 _ _ _ hn hev
      simp [normFxWorkerCalls] at hn; subst hn; cases fwd <;> exact ⟨f1, hev⟩
  | jmp cid as =>
      intro slots effIdx effEnv facts tL' st o f1 _ _ _ hn hev
      simp [normFxWorkerCalls] at hn; subst hn; cases fwd <;> exact ⟨f1, hev⟩
  | tailcall callee as =>
      intro slots effIdx effEnv facts tL' st o f1 hC hfa _ hn hev
      simp only [normFxWorkerCalls, buildFxWorkerMap_find?] at hn
      cases hfw : ws.find? (fun w => w.workerName == callee) with
      | none =>
          simp only [hfw, Option.some.injEq] at hn; subst hn
          cases f1 with
          | zero => cases fwd <;> simp [evalSymTree] at hev
          | succ f1' =>
              cases fwd <;> simp only [ite_true, Bool.false_eq_true, ite_false] at hev ⊢
              · cases hmap : as.mapM (evalSym slots effEnv) with
                | none => simp [evalSymTree, hmap] at hev; exact ⟨1, by simp [evalSymTree, hmap, hev]⟩
                | some vs =>
                    simp only [evalSymTree, hmap] at hev
                    obtain ⟨f2, hf2⟩ := hReg callee vs st o f1' hfw hC hev
                    exact ⟨f2 + 1, by simp [evalSymTree, hmap, hf2]⟩
              · cases hmap : as.mapM (evalSym slots effEnv) with
                | none => simp [evalSymTree, hmap] at hev; exact ⟨1, by simp [evalSymTree, hmap, hev]⟩
                | some vs =>
                    simp only [evalSymTree, hmap] at hev
                    obtain ⟨f2, hf2⟩ := hReg callee vs st o f1' hfw hC hev
                    exact ⟨f2 + 1, by simp [evalSymTree, hmap, hf2]⟩
      | some w =>
          simp only [hfw] at hn
          cases hchk : w.fixParams.all (fun i => match as[i]? with | some e => exprLow3Zero facts e | none => false) with
          | false => simp [hchk] at hn
          | true =>
              simp only [hchk, ite_true, Option.some.injEq] at hn; subst hn
              have hwn : w.workerName = callee := beq_iff_eq.mp (List.find?_some (p := fun (x : Stage1FxWorker) => x.workerName == callee) hfw)
              subst hwn
              cases f1 with
              | zero => cases fwd <;> simp [evalSymTree] at hev
              | succ f1' =>
                  cases fwd with
                  | true =>
                      simp only [ite_true] at hev ⊢
                      cases hmap : as.mapM (evalSym slots effEnv) with
                      | none => simp [evalSymTree, hmap] at hev; exact ⟨1, by simp [evalSymTree, hmap, hev]⟩
                      | some vs =>
                          simp only [evalSymTree, hmap] at hev
                          obtain ⟨f2, hf2⟩ := hWrk w vs st o f1' hfw (low3Args_of_check slots effEnv facts hfa w.fixParams as vs hmap hchk) hev
                          simp only [ite_true] at hf2
                          exact ⟨f2 + 1, by simp [evalSymTree, hmap, hf2]⟩
                  | false =>
                      simp only [Bool.false_eq_true, ite_false] at hev ⊢
                      cases hmap : as.mapM (evalSym slots effEnv) with
                      | none => simp [evalSymTree, hmap] at hev; exact ⟨1, by simp [evalSymTree, hmap, hev]⟩
                      | some vs =>
                          simp only [evalSymTree, hmap] at hev
                          obtain ⟨f2, hf2⟩ := hWrk w vs st o f1' hfw (low3Args_of_check slots effEnv facts hfa w.fixParams as vs hmap hchk) hev
                          simp only [Bool.false_eq_true, ite_false] at hf2
                          exact ⟨f2 + 1, by simp [evalSymTree, hmap, hf2]⟩
  | branch c t f iht ihf =>
      intro slots effIdx effEnv facts tL' st o f1 hC hfa hfr hn hev
      simp only [normFxWorkerCalls] at hn
      cases hnt : normFxWorkerCalls (buildFxWorkerMap ws) effIdx (addTreeBranchFacts effIdx c true facts) t with
      | none => simp [hnt] at hn
      | some t' =>
          cases hnf : normFxWorkerCalls (buildFxWorkerMap ws) effIdx (addTreeBranchFacts effIdx c false facts) f with
          | none => simp [hnt, hnf] at hn
          | some f' =>
              simp only [hnt, hnf, Option.some.injEq] at hn; subst hn
              have hif1 : (if fwd then SymTree.branch c t f else SymTree.branch c t' f') = SymTree.branch c (if fwd then t else t') (if fwd then f else f') := by
                cases fwd <;> rfl
              have hif2 : (if fwd then SymTree.branch c t' f' else SymTree.branch c t f) = SymTree.branch c (if fwd then t' else t) (if fwd then f' else f) := by
                cases fwd <;> rfl
              rw [hif1] at hev; rw [hif2]
              simp only [evalSymTree] at hev ⊢
              cases hc : evalSym slots effEnv c with
              | none => simp [hc] at hev; exact ⟨0, by simp [hev]⟩
              | some cv =>
                  simp only [hc] at hev ⊢
                  by_cases hnz : (cv != 0) = true
                  · simp only [hnz, ite_true] at hev ⊢
                    exact iht slots effIdx effEnv _ t' st o f1 hC.1
                      (addTreeBranchFacts_sound slots effEnv effIdx c cv true facts hfa hc hnz)
                      (addTreeBranchFacts_fresh effIdx c true facts hfr) hnt hev
                  · have hnzf : (cv != 0) = false := Bool.eq_false_iff.mpr hnz
                    simp only [hnzf, Bool.false_eq_true, ite_false] at hev ⊢
                    exact ihf slots effIdx effEnv _ f' st o f1 hC.2
                      (addTreeBranchFacts_sound slots effEnv effIdx c cv false facts hfa hc hnzf)
                      (addTreeBranchFacts_fresh effIdx c false facts hfr) hnf hev
  | letJoin l c ihl ihc =>
      intro slots effIdx effEnv facts tL' st o f1 hC hfa hfr hn hev
      simp only [normFxWorkerCalls] at hn
      cases hnl : normFxWorkerCalls (buildFxWorkerMap ws) effIdx facts l with
      | none => simp [hnl] at hn
      | some l' =>
          cases hnc : normFxWorkerCalls (buildFxWorkerMap ws) (effIdx + 1) facts c with
          | none => simp [hnl, hnc] at hn
          | some c' =>
              simp only [hnl, hnc, Option.some.injEq] at hn; subst hn
              have hif1 : (if fwd then SymTree.letJoin l c else SymTree.letJoin l' c') = SymTree.letJoin (if fwd then l else l') (if fwd then c else c') := by cases fwd <;> rfl
              have hif2 : (if fwd then SymTree.letJoin l' c' else SymTree.letJoin l c) = SymTree.letJoin (if fwd then l' else l) (if fwd then c' else c) := by cases fwd <;> rfl
              rw [hif1] at hev; rw [hif2]
              simp only [evalSymTree] at hev
              cases hl : evalSymTree onCall1 onCut slots effIdx effEnv (if fwd then l else l') st f1 with
              | timeout => simp [hl] at hev
              | done ol =>
                  obtain ⟨fl, hfl⟩ := ihl slots effIdx effEnv facts l' st ol f1 hC.1 hfa hfr hnl hl
                  simp only [hl] at hev
                  cases ol with
                  | ub | trap _ _ => cases hev; exact ⟨fl, by simp [evalSymTree, hfl]⟩
                  | ret rvs _ =>
                      cases rvs with
                      | nil => cases hev; exact ⟨fl, by simp [evalSymTree, hfl]⟩
                      | cons v rs =>
                          cases rs with
                          | cons _ _ => cases hev; exact ⟨fl, by simp [evalSymTree, hfl]⟩
                          | nil =>
                              obtain ⟨fc, hfc⟩ := ihc slots (effIdx + 1) (fun j => if j == effIdx then some v else effEnv j) facts c' st o f1 hC.2
                                (low3FactsHold_update slots effEnv effIdx v facts hfa hfr)
                                (fun e hm => freshEffs_mono (Nat.le_succ _) (hfr e hm)) hnc hev
                              let fm := Nat.max fl fc
                              have hflm := evalSymTree_mono onCall2 onCut hMono2 hMonoCut _ slots effEnv effIdx st _ fl fm (Nat.le_max_left _ _) hfl
                              have hfcm := evalSymTree_mono onCall2 onCut hMono2 hMonoCut _ slots _ (effIdx + 1) st o fc fm (Nat.le_max_right _ _) hfc
                              exact ⟨fm, by rw [evalSymTree, hflm]; exact hfcm⟩
  | eff e next ih =>
      intro slots effIdx effEnv facts tL' st o f1 hC hfa hfr hn hev
      cases e with
      | call callee as =>
          simp only [normFxWorkerCalls, buildFxWorkerMap_find?] at hn
          cases hfw : ws.find? (fun w => w.workerName == callee) with
          | none =>
              simp only [hfw] at hn
              cases hnx : normFxWorkerCalls (buildFxWorkerMap ws) (effIdx + 1) facts next with
              | none => simp [hnx] at hn
              | some next' =>
                  simp only [hnx, Option.map_some, Option.some.injEq] at hn; subst hn
                  have hif1 : (if fwd then SymTree.eff (.call callee as) next else SymTree.eff (.call callee as) next') =
                      SymTree.eff (.call callee as) (if fwd then next else next') := by cases fwd <;> rfl
                  have hif2 : (if fwd then SymTree.eff (.call callee as) next' else SymTree.eff (.call callee as) next) =
                      SymTree.eff (.call callee as) (if fwd then next' else next) := by cases fwd <;> rfl
                  rw [hif1] at hev; rw [hif2]
                  cases f1 with
                  | zero => simp [evalSymTree] at hev
                  | succ f1' =>
                      simp only [evalSymTree] at hev
                      cases hmap : as.mapM (evalSym slots effEnv) with
                      | none => simp [hmap] at hev; exact ⟨1, by simp [evalSymTree, hmap, hev]⟩
                      | some vs =>
                          simp only [hmap] at hev
                          cases hc : onCall1 callee vs st f1' with
                          | timeout => simp [hc] at hev
                          | done co =>
                              obtain ⟨fc, hfc⟩ := hReg callee vs st co f1' hfw hC.1 hc
                              simp only [hc] at hev
                              cases co with
                              | ub | trap _ _ => cases hev; exact ⟨fc + 1, by simp [evalSymTree, hmap, hfc]⟩
                              | ret rvs tr' =>
                                  cases rvs with
                                  | nil => cases hev; exact ⟨fc + 1, by simp [evalSymTree, hmap, hfc]⟩
                                  | cons rv rt =>
                                      cases rt with
                                      | cons _ _ => cases hev; exact ⟨fc + 1, by simp [evalSymTree, hmap, hfc]⟩
                                      | nil =>
                                          obtain ⟨fn2, hfn2⟩ := ih slots (effIdx + 1) (fun j => if j == effIdx then some rv else effEnv j) facts next'
                                            { st with trace := tr' } o f1' hC.2
                                            (low3FactsHold_update slots effEnv effIdx rv facts hfa hfr)
                                            (fun x hx => freshEffs_mono (Nat.le_succ _) (hfr x hx)) hnx hev
                                          let fm := Nat.max fc fn2
                                          have hfcm := hMono2 callee vs st _ fc fm (Nat.le_max_left _ _) hfc
                                          have hfnm := evalSymTree_mono onCall2 onCut hMono2 hMonoCut _ slots _ (effIdx + 1) _ o fn2 fm (Nat.le_max_right _ _) hfn2
                                          exact ⟨fm + 1, by rw [evalSymTree]; dsimp only; rw [hmap]; dsimp only; rw [hfcm]; exact hfnm⟩
          | some w =>
              simp only [hfw] at hn
              cases hchk : w.fixParams.all (fun i => match as[i]? with | some e => exprLow3Zero facts e | none => false) with
              | false => simp [hchk] at hn
              | true =>
                  simp only [hchk, ite_true] at hn
                  cases hnx : normFxWorkerCalls (buildFxWorkerMap ws) (effIdx + 1) facts next with
                  | none => simp [hnx] at hn
                  | some next' =>
                      simp only [hnx, Option.map_some, Option.some.injEq] at hn; subst hn
                      have hwn : w.workerName = callee := beq_iff_eq.mp (List.find?_some (p := fun (x : Stage1FxWorker) => x.workerName == callee) hfw)
                      subst hwn
                      have hif1 : (if fwd then SymTree.eff (.call w.workerName as) next else SymTree.eff (.call w.ownerName as) next') =
                          SymTree.eff (.call (if fwd then w.workerName else w.ownerName) as) (if fwd then next else next') := by cases fwd <;> rfl
                      have hif2 : (if fwd then SymTree.eff (.call w.ownerName as) next' else SymTree.eff (.call w.workerName as) next) =
                          SymTree.eff (.call (if fwd then w.ownerName else w.workerName) as) (if fwd then next' else next) := by cases fwd <;> rfl
                      rw [hif1] at hev; rw [hif2]
                      cases f1 with
                      | zero => simp [evalSymTree] at hev
                      | succ f1' =>
                          simp only [evalSymTree] at hev
                          cases hmap : as.mapM (evalSym slots effEnv) with
                          | none => simp [hmap] at hev; exact ⟨1, by simp [evalSymTree, hmap, hev]⟩
                          | some vs =>
                              simp only [hmap] at hev
                              cases hc : onCall1 (if fwd then w.workerName else w.ownerName) vs st f1' with
                              | timeout => simp [hc] at hev
                              | done co =>
                                  obtain ⟨fc, hfc⟩ := hWrk w vs st co f1' hfw (low3Args_of_check slots effEnv facts hfa w.fixParams as vs hmap hchk) hc
                                  simp only [hc] at hev
                                  cases co with
                                  | ub | trap _ _ => cases hev; exact ⟨fc + 1, by simp [evalSymTree, hmap, hfc]⟩
                                  | ret rvs tr' =>
                                      cases rvs with
                                      | nil => cases hev; exact ⟨fc + 1, by simp [evalSymTree, hmap, hfc]⟩
                                      | cons rv rt =>
                                          cases rt with
                                          | cons _ _ => cases hev; exact ⟨fc + 1, by simp [evalSymTree, hmap, hfc]⟩
                                          | nil =>
                                              obtain ⟨fn2, hfn2⟩ := ih slots (effIdx + 1) (fun j => if j == effIdx then some rv else effEnv j) facts next'
                                                { st with trace := tr' } o f1' hC.2
                                                (low3FactsHold_update slots effEnv effIdx rv facts hfa hfr)
                                                (fun x hx => freshEffs_mono (Nat.le_succ _) (hfr x hx)) hnx hev
                                              let fm := Nat.max fc fn2
                                              have hfcm := hMono2 (if fwd then w.ownerName else w.workerName) vs st _ fc fm (Nat.le_max_left _ _) hfc
                                              have hfnm := evalSymTree_mono onCall2 onCut hMono2 hMonoCut _ slots _ (effIdx + 1) _ o fn2 fm (Nat.le_max_right _ _) hfn2
                                              exact ⟨fm + 1, by rw [evalSymTree]; dsimp only; rw [hmap]; dsimp only; rw [hfcm]; exact hfnm⟩
      | checkTag ev tag =>
          unfold normFxWorkerCalls at hn; dsimp only at hn
          cases hnx : normFxWorkerCalls (buildFxWorkerMap ws) (effIdx + 1) (if tag == 0 && exprFreshEffs effIdx ev then ev :: facts else facts) next with
          | none => rw [hnx] at hn; cases hn
          | some next' =>
              rw [hnx] at hn; cases hn
              have hif1 : (if fwd then SymTree.eff (.checkTag ev tag) next else SymTree.eff (.checkTag ev tag) next') =
                  SymTree.eff (.checkTag ev tag) (if fwd then next else next') := by cases fwd <;> rfl
              have hif2 : (if fwd then SymTree.eff (.checkTag ev tag) next' else SymTree.eff (.checkTag ev tag) next) =
                  SymTree.eff (.checkTag ev tag) (if fwd then next' else next) := by cases fwd <;> rfl
              rw [hif1] at hev; rw [hif2]
              simp only [evalSymTree] at hev ⊢
              cases hv : evalSym slots effEnv ev with
              | none => simp only [hv] at hev ⊢; exact ⟨0, hev⟩
              | some vv =>
                  simp only [hv] at hev ⊢
                  cases htag : ((vv.toUInt64 &&& 7).toNat != tag) with
                  | true => simp only [htag, ite_true] at hev ⊢; exact ⟨0, hev⟩
                  | false =>
                      simp only [htag, Bool.false_eq_true, ite_false] at hev ⊢
                      obtain ⟨hfa1, hfr1⟩ := checkTag0_facts slots effEnv effIdx tag ev vv facts hfa hfr hv htag
                      exact ih slots (effIdx + 1) (fun j => if j == effIdx then some vv else effEnv j) _ next' st o f1 hC.2
                        (low3FactsHold_update slots effEnv effIdx vv _ hfa1 hfr1)
                        (fun x hx => freshEffs_mono (Nat.le_succ _) (hfr1 x hx)) hnx hev
      | divS _ _ | remS _ _ | checkBounds _ _ | load _ _ | store _ _ _ | callRt _ _ | printI64 _ | allocFresh _ | reuseInPlace _ _ =>
          simp only [normFxWorkerCalls] at hn
          cases hnx : normFxWorkerCalls (buildFxWorkerMap ws) (effIdx + 1) facts next with
          | none => simp [hnx] at hn
          | some next' =>
              simp only [hnx, Option.map_some, Option.some.injEq] at hn; subst hn
              have hStep : ∀ (e0 : SymEff), (∀ c as, e0 ≠ .call c as) → (∀ ev t, e0 ≠ .checkTag ev t) →
                  evalSymTree onCall1 onCut slots effIdx effEnv (if fwd then SymTree.eff e0 next else SymTree.eff e0 next') st f1 = .done o →
                  ∃ f2, evalSymTree onCall2 onCut slots effIdx effEnv (if fwd then SymTree.eff e0 next' else SymTree.eff e0 next) st f2 = .done o := by
                intro e0 h1 h2 hev0
                have hif1 : (if fwd then SymTree.eff e0 next else SymTree.eff e0 next') = SymTree.eff e0 (if fwd then next else next') := by cases fwd <;> rfl
                have hif2 : (if fwd then SymTree.eff e0 next' else SymTree.eff e0 next) = SymTree.eff e0 (if fwd then next' else next) := by cases fwd <;> rfl
                rw [hif1] at hev0; rw [hif2]
                exact evalSymTree_eff_noncall e0 h1 h2 onCall1 onCall2 onCut slots effEnv effIdx _ _ st o f1
                  (fun v st' hevn => ih slots (effIdx + 1) (fun j => if j == effIdx then some v else effEnv j) facts next' st' o f1 hC.2
                    (low3FactsHold_update slots effEnv effIdx v facts hfa hfr)
                    (fun x hx => freshEffs_mono (Nat.le_succ _) (hfr x hx)) hnx hevn) hev0
              exact hStep _ (by intro _ _ h; cases h) (by intro _ _ h; cases h) hev

set_option maxHeartbeats 1600000 in
/-- Complete two-way finite simulation for every surviving function in both `srcMod` and `optMod`
    whenever `checkStage1ModSubset = true` (supports dead-function shaking after inlining, 0 sorry!). -/
theorem checkStage1ModSubset_eval_eq (srcMod optMod : AirMod) (wit : Stage1Witness)
    (h : checkStage1ModSubset srcMod optMod wit = true) :
    ∀ fnName args st o,
      (∃ fH, findFn? srcMod fnName = some fH) →
      (∃ fL, findFn? optMod fnName = some fL) →
      ((∃ f1, evalAirFn srcMod fnName args st f1 = .done o) ↔
       (∃ f2, evalAirFn optMod fnName args st f2 = .done o)) := by
  let witMap := TvStrMap.ofList (wit.fnWits.reverse.map (fun w => (w.fnName, w)))
  let wMap := buildFxWorkerMap wit.fxWorkers
  let ClosedOpt : String → Prop := fun nm => findFn? optMod nm = none → findFn? srcMod nm = none
  simp only [checkStage1ModSubset, Bool.and_eq_true] at h
  obtain ⟨⟨_, hCalls⟩, hSub⟩ := h
  have hClosedFn : ∀ fL, fL ∈ optMod.funcs →
      ∀ b, b ∈ fL.blks →
        (∀ ins, ins ∈ b.insts → match ins.op with | .call c _ => ClosedOpt c | _ => True) ∧
        (match b.term with | .tailcall c _ => ClosedOpt c | _ => True) := by
    simp only [checkOptCallsInOpt, List.all_eq_true, Bool.and_eq_true] at hCalls
    intro fL hfL b hb
    have hbOk := hCalls fL hfL b hb
    constructor
    · intro ins hins
      have hiOk := hbOk.1 ins hins
      cases hop : ins.op with
      | call c _ =>
          simp only [checkAirInstCallsInOpt, hop, buildAirFnMap_find?] at hiOk
          intro hno
          cases hs : findFn? srcMod c with
          | none => rfl
          | some fH =>
              change srcMod.funcs.find? (fun f => f.name == c) = some fH at hs
              change optMod.funcs.find? (fun f => f.name == c) = none at hno
              simp [hs, hno] at hiOk
      | _ => trivial
    · have htOk := hbOk.2
      cases ht : b.term with
      | tailcall c _ =>
          simp only [checkAirTermCallsInOpt, ht, buildAirFnMap_find?] at htOk
          intro hno
          cases hs : findFn? srcMod c with
          | none => rfl
          | some fH =>
              change srcMod.funcs.find? (fun f => f.name == c) = some fH at hs
              change optMod.funcs.find? (fun f => f.name == c) = none at hno
              simp [hs, hno] at htOk
      | _ => trivial
  have hParts :
      (∀ w, w ∈ wit.fxWorkers →
        findFn? srcMod w.workerName = none ∧
        ∃ fH fL, findFn? srcMod w.ownerName = some fH ∧ findFn? optMod w.workerName = some fL ∧
          checkFxWorkerRefinesFast srcMod optMod (buildAirFnMap srcMod.funcs) (buildAirFnMap optMod.funcs) witMap wMap w fH fL = true) ∧
      (∀ fL, fL ∈ optMod.funcs →
        wit.fxWorkers.find? (fun w => w.workerName == fL.name) = none →
        ∃ fH, findFn? srcMod fL.name = some fH ∧
          checkFnRefinesWFast srcMod optMod (buildAirFnMap srcMod.funcs) (buildAirFnMap optMod.funcs) witMap wMap fH fL = true) := by
    simp only [checkStage1SubsetFast, Bool.and_eq_true, List.all_eq_true] at hSub
    obtain ⟨⟨_, hWrkAll⟩, hOptAll⟩ := hSub
    refine ⟨?_, ?_⟩
    · intro w hm
      have h1 := hWrkAll w hm
      simp only [buildAirFnMap_find?] at h1
      have hnone : findFn? srcMod w.workerName = none := by
        cases hf : findFn? srcMod w.workerName with
        | none => rfl
        | some _ => change srcMod.funcs.find? (fun f => f.name == w.workerName) = some _ at hf; simp [hf] at h1
      cases hfH : srcMod.funcs.find? (fun f => f.name == w.ownerName) with
      | none => simp [hfH] at h1
      | some fH =>
          cases hfL : optMod.funcs.find? (fun f => f.name == w.workerName) with
          | none => simp [hfH, hfL] at h1
          | some fL => simp only [hfH, hfL] at h1; exact ⟨hnone, fH, fL, hfH, hfL, h1.2⟩
    · intro fL hm hnw
      have h1 := hOptAll fL hm
      simp only [buildFxWorkerMap_find?, hnw, buildAirFnMap_find?] at h1
      cases hfH : srcMod.funcs.find? (fun f => f.name == fL.name) with
      | none => simp [hfH] at h1
      | some fH => simp only [hfH] at h1; exact ⟨fH, hfH, h1⟩
  obtain ⟨hWrkAll, hOptAll⟩ := hParts
  have hFindOptPair : ∀ nm fL, findFn? optMod nm = some fL →
      wit.fxWorkers.find? (fun w => w.workerName == nm) = none →
      ∃ fH, findFn? srcMod nm = some fH ∧
        checkFnRefinesWFast srcMod optMod (buildAirFnMap srcMod.funcs) (buildAirFnMap optMod.funcs) witMap wMap fH fL = true := by
    intro nm fL hfL hnw
    have hm := List.mem_of_find?_eq_some hfL
    have hnm : fL.name = nm := beq_iff_eq.mp (List.find?_some (p := fun (f : AirFn) => f.name == nm) hfL)
    subst hnm; exact hOptAll fL hm hnw
  -- Forward strong induction on `f1`
  have hFwdW : ∀ f1,
      (∀ nm args st o, wit.fxWorkers.find? (fun w => w.workerName == nm) = none → ClosedOpt nm →
        evalAirFn srcMod nm args st f1 = .done o → ∃ f2, evalAirFn optMod nm args st f2 = .done o) ∧
      (∀ w args st o, wit.fxWorkers.find? (fun x => x.workerName == w.workerName) = some w →
        Low3Args w.fixParams args →
        evalAirFn srcMod w.ownerName args st f1 = .done o → ∃ f2, evalAirFn optMod w.workerName args st f2 = .done o) ∧
      (∀ fH fL cH cL bH bL e0H eH args st o,
        fL ∈ optMod.funcs →
        checkFnRefinesWFast srcMod optMod (buildAirFnMap srcMod.funcs) (buildAirFnMap optMod.funcs) witMap wMap fH fL = true →
        (cH, cL) ∈ (resolveFnS1WitFast witMap fH fL).1 →
        findBlk? fH cH = some bH → findBlk? fL cL = some bL →
        envBindList e0H bH.params args = some eH →
        evalAirInsts srcMod fH bH.insts bH.term eH st f1 = .done o →
        ∀ e0L eL, envBindList e0L bL.params args = some eL →
        ∃ f2, evalAirInsts optMod fL bL.insts bL.term eL st f2 = .done o) := by
    intro f1
    refine Nat.strongRecOn f1 ?_
    intro f1 ih
    let srcCallOr : String → List Int64 → AirState → Nat → EvalRes := fun nm as st' _ =>
      letI := Classical.propDecidable
      if h : ∃ o', ∃ f', f' < f1 ∧ evalAirFn srcMod nm as st' f' = .done o'
      then .done (Classical.choose h) else .timeout
    have hSrcOr_of : ∀ nm as st' o' f', f' < f1 → evalAirFn srcMod nm as st' f' = .done o' →
        srcCallOr nm as st' 0 = .done o' := by
      intro nm as st' o' f' hlt hev
      have hex : ∃ o2, ∃ f2, f2 < f1 ∧ evalAirFn srcMod nm as st' f2 = .done o2 := ⟨o', f', hlt, hev⟩
      simp only [srcCallOr]
      split
      · rename_i h0; obtain ⟨f2, _, hf2⟩ := Classical.choose_spec h0
        exact congrArg EvalRes.done (evalAirFn_det_local srcMod nm as st' _ o' f2 f' hf2 hev)
      · rename_i h0; exact absurd hex h0
    have hSrcOr_elim : ∀ nm as st' o' f, srcCallOr nm as st' f = .done o' →
        ∃ f', f' < f1 ∧ evalAirFn srcMod nm as st' f' = .done o' := by
      intro nm as st' o' f h0
      simp only [srcCallOr] at h0
      split at h0
      · rename_i hex; simp only [EvalRes.done.injEq] at h0; subst h0; exact Classical.choose_spec hex
      · cases h0
    have hRegF : ∀ nm as st' o' f, wit.fxWorkers.find? (fun w => w.workerName == nm) = none → ClosedOpt nm →
        srcCallOr nm as st' f = .done o' → ∃ f2, evalAirFn optMod nm as st' f2 = .done o' := by
      intro nm as st' o' f hnw hcl h0
      obtain ⟨f', hlt, hev⟩ := hSrcOr_elim nm as st' o' f h0
      exact (ih f' hlt).1 nm as st' o' hnw hcl hev
    have hWrkF : ∀ w as st' o' f, wit.fxWorkers.find? (fun x => x.workerName == w.workerName) = some w →
        Low3Args w.fixParams as →
        srcCallOr w.ownerName as st' f = .done o' → ∃ f2, evalAirFn optMod w.workerName as st' f2 = .done o' := by
      intro w as st' o' f hfw hlow h0
      obtain ⟨f', hlt, hev⟩ := hSrcOr_elim w.ownerName as st' o' f h0
      exact (ih f' hlt).2.1 w as st' o' hfw hlow hev
    have hRunBlkW : ∀ (fH fL : AirFn) (bH bL : AirBlk) (psH psL : List VarId) (e0H eH e0L eL : AirEnv) (args : List Int64) (st : AirState) (o : Obs),
        fL ∈ optMod.funcs → bL ∈ fL.blks →
        checkFnRefinesWFast srcMod optMod (buildAirFnMap srcMod.funcs) (buildAirFnMap optMod.funcs) witMap wMap fH fL = true →
        varsDistinct psH = true → varsDistinct psL = true →
        envBindList e0H psH args = some eH → envBindList e0L psL args = some eL →
        (let (cps, inl, dep) := resolveFnS1WitFast witMap fH fL
         match symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap psH) [] 0 bH.insts bH.term,
               symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap psL) [] 0 bL.insts bL.term with
         | some tH, some tL =>
             match normFxWorkerCalls wMap 0 [] tL with
             | some tL1 => symTreeEqModBypass srcMod (buildAirFnMap srcMod.funcs) psH.length 0 [] tH (renameSymTreeCuts (cps.map (fun p => (p.2, p.1))) tL1) = true
             | none => False
         | _, _ => False) →
        evalAirInsts srcMod fH bH.insts bH.term eH st f1 = .done o →
        ∃ f2, evalAirInsts optMod fL bL.insts bL.term eL st f2 = .done o := by
      intro fH fL bH bL psH psL e0H eH e0L eL args st o hfLm hbLm hfn hdistH hdistL hbindH hbindL hRel h1
      have hfn0 := hfn
      simp only [checkFnRefinesWFast, Bool.and_eq_true] at hfn
      obtain ⟨⟨⟨⟨⟨⟨⟨_, _⟩, _⟩, _⟩, hbij⟩, _⟩, _⟩, hblks⟩ := hfn
      generalize hrw : resolveFnS1WitFast witMap fH fL = rw at hbij hblks hRel
      rcases rw with ⟨cps, inl, dep⟩
      cases hfHb : fH.blks <;> cases hfLb : fL.blks <;> simp only [hfHb, hfLb] at hblks
      all_goals try contradiction
      rw [← hfHb, ← hfLb] at hblks
      cases hsh0 : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap fH.blks) (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 _ _ with
      | none => rw [hsh0] at hblks; cases hblks
      | some _ =>
          cases hsl0 : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap fL.blks) (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 _ _ with
          | none => rw [hsh0, hsl0] at hblks; cases hblks
          | some _ =>
              rw [hsh0, hsl0] at hblks; dsimp only at hblks
              cases hn0 : normFxWorkerCalls wMap 0 [] _ with
              | none => rw [hn0] at hblks; cases hblks
              | some _ =>
                  rw [hn0] at hblks; simp only [Bool.and_eq_true, List.all_eq_true] at hblks
                  dsimp only at hRel
                  cases htH : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap psH) [] 0 bH.insts bH.term with
                  | none => rw [htH] at hRel; exact False.elim hRel
                  | some tH =>
                      cases htL : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap psL) [] 0 bL.insts bL.term with
                      | none => rw [htH, htL] at hRel; exact False.elim hRel
                      | some tL =>
                          rw [htH, htL] at hRel; dsimp only at hRel
                          cases hntL : normFxWorkerCalls wMap 0 [] tL with
                          | none => rw [hntL] at hRel; exact False.elim hRel
                          | some tL1 =>
                              rw [hntL] at hRel; dsimp only at hRel
                              let revMap := cps.map (fun p => (p.2, p.1))
                              let onCutH : BlockId → List Int64 → AirState → Nat → EvalRes := fun cid as st' f' =>
                                match cps.find? (fun p => p.1 == cid) with
                                | some (_, cL') => cutOracle optMod fL cL' as st' f'
                                | none => .timeout
                              let onCutL : BlockId → List Int64 → AirState → Nat → EvalRes := fun cid as st' f' =>
                                if (cps.map Prod.snd).contains cid then cutOracle optMod fL cid as st' f' else onCutH cid as st' f'
                              have honHMono : ∀ c as st' o' fa fb, fa ≤ fb → onCutH c as st' fa = .done o' → onCutH c as st' fb = .done o' := fun _ _ _ _ _ _ _ h0 => h0
                              have honLMono : ∀ c as st' o' fa fb, fa ≤ fb → onCutL c as st' fa = .done o' → onCutL c as st' fb = .done o' := fun _ _ _ _ _ _ _ h0 => h0
                              obtain ⟨hSndH, _⟩ := symExecAirTree_sound srcMod dep fH (cps.map Prod.fst) inl
                                (initSymMap psH) [] 0 bH.insts bH.term tH (fun i => args[i]?) (fun _ => none) eH st
                                (initSymMap_agrees_any e0H psH args eH hdistH hbindH) (initSymMap_fresh psH)
                                (fun _ hm => by cases hm) (fun _ hm => by cases hm) htH
                              obtain ⟨hFH, _⟩ := hSndH srcCallOr onCutH (fun _ _ _ _ _ _ _ h0 => h0) honHMono
                              have hCutFwd : ∀ c b as e1 e1' st' o' f', (cps.map Prod.fst).contains c = true → findBlk? fH c = some b →
                                  envBindList e1 b.params as = some e1' → f' < f1 →
                                  evalAirInsts srcMod fH b.insts b.term e1' st' f' = .done o' → ∃ f2, onCutH c as st' f2 = .done o' := by
                                intro c b as e1 e1' st' o' f' hcm hfb hbe hlt hev
                                obtain ⟨cL', hcm', hfindC⟩ := pairsBijective_lookup_fst hbij hcm
                                have hcp' := hblks.2 (c, cL') hcm'
                                change fH.blks.find? (fun b0 => b0.blkId == c) = some b at hfb
                                simp only [checkCutPairRefinesWFast, buildAirBlkMap_find?, hfb] at hcp'
                                cases hfbL : findBlk? fL cL' with
                                | none => change fL.blks.find? (fun b => b.blkId == cL') = none at hfbL; simp [hfbL] at hcp'
                                | some bL' =>
                                    change fL.blks.find? (fun b => b.blkId == cL') = some bL' at hfbL
                                    simp only [hfbL, Bool.and_eq_true, beq_iff_eq] at hcp'
                                    have hlenB : bL'.params.length = as.length := by
                                      rw [← hcp'.1.1.1]; have his := envBindList_isSome_iff e1 b.params as
                                      rw [hbe] at his; exact beq_iff_eq.mp his.symm
                                    cases hbeL0 : envBindList emptyEnv bL'.params as with
                                    | none => have his := envBindList_isSome_iff emptyEnv bL'.params as; rw [hbeL0, hlenB] at his; simp at his
                                    | some eL0 =>
                                        have hall : ∀ b0 e2 e2', findBlk? fL cL' = some b0 → envBindList e2 b0.params as = some e2' →
                                            ∃ f2, evalAirInsts optMod fL b0.insts b0.term e2' st' f2 = .done o' := by
                                          intro b0 e2 e2' hfb0 hbe0
                                          change fL.blks.find? (fun b => b.blkId == cL') = some b0 at hfb0
                                          rw [hfbL] at hfb0; cases hfb0
                                          exact (ih f' hlt).2.2 fH fL c cL' b bL' e1 e1' as st' o' hfLm hfn0 (by rw [hrw]; exact hcm') hfb hfbL hbe hev e2 e2' hbe0
                                        exact ⟨0, by simp only [onCutH, hfindC]; exact cutOracle_of_all optMod fL cL' bL' as emptyEnv eL0 st' o' hfbL hbeL0 hall⟩
                              obtain ⟨ft1, hft1⟩ := hFH o f1 (fun nm as st' o' f' hlt hev => ⟨0, hSrcOr_of nm as st' o' f' hlt hev⟩) hCutFwd h1
                              have hlenA : args.length = psH.length := by
                                have his := envBindList_isSome_iff e0H psH args; rw [hbindH] at his; exact (beq_iff_eq.mp his.symm).symm
                              obtain ⟨ft2, hft2⟩ := evalSymTree_symTreeEqModBypass_dir srcMod true srcCallOr onCutH
                                (fun _ _ _ _ _ _ _ h0 => h0) honHMono
                                (fun nm as st' o' f h0 => let ⟨f', _, hev⟩ := hSrcOr_elim nm as st' o' f h0; ⟨f', hev⟩)
                                (fun h0 => by cases h0) psH.length tH (renameSymTreeCuts revMap tL1)
                                (fun i => args[i]?) 0 (fun _ => none) [] st o ft1
                                (slots_def_of_len args psH.length hlenA) (fun _ hj => by omega) (fun _ hm => by cases hm) (fun _ hm => by cases hm) hRel hft1
                              simp only [ite_true] at hft2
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
                                    simp only [onCutL, hms, ite_true, revMap] at hfindR ⊢; rw [hfindR]; simp only [onCutH, hfindC]
                              rw [evalSymTree_rename_eq srcCallOr onCutH onCutL revMap hCutRen tL1] at hft2
                              have htLCalls : SymTreeCallsIn ClosedOpt tL :=
                                symExecAirTree_noInline_calls_in optMod fL (hClosedFn fL hfLm) dep (cps.map Prod.snd)
                                  (initSymMap psL) [] 0 bL.insts bL.term tL (hClosedFn fL hfLm bL hbLm).1 (hClosedFn fL hfLm bL hbLm).2 htL
                              obtain ⟨ft3, hft3⟩ := evalSymTree_normFxWorkerCalls_dir_calls wit.fxWorkers false srcCallOr (evalAirFn optMod) onCutL
                                (evalAirFn_mono optMod) honLMono hRegF hWrkF tL (fun i => args[i]?) 0 (fun _ => none) [] tL1 st o ft2
                                htLCalls (fun _ hm => by cases hm) (fun _ hm => by cases hm) hntL hft2
                              simp only [Bool.false_eq_true, ite_false] at hft3
                              obtain ⟨hSndL, _⟩ := symExecAirTree_sound optMod dep fL (cps.map Prod.snd) []
                                (initSymMap psL) [] 0 bL.insts bL.term tL (fun i => args[i]?) (fun _ => none) eL st
                                (initSymMap_agrees_any e0L psL args eL hdistL hbindL) (initSymMap_fresh psL)
                                (fun _ hm => by cases hm) (fun _ hm => by cases hm) htL
                              obtain ⟨_, hBL⟩ := hSndL (evalAirFn optMod) onCutL (evalAirFn_mono optMod) honLMono
                              exact hBL o ft3 (fun nm as st' o' f' _ h0 => ⟨f', h0⟩)
                                (fun c b as e1 e1' st' o' f' hcm hfb hbe _ hc => by
                                  simp only [onCutL, hcm, ite_true] at hc
                                  exact cutOracle_elim optMod fL c b as e1 e1' st' o' f' hfb hbe hc) hft3
    refine ⟨?_, ?_, ?_⟩
    · intro nm args st o hnw hcl h1
      simp only [evalAirFn] at h1
      cases hfL : findFn? optMod nm with
      | none =>
          have hfH := hcl hfL
          simp only [hfH] at h1
          exact ⟨0, by simp only [evalAirFn, hfL]; exact h1⟩
      | some fL =>
          obtain ⟨fH, hfH, hfn⟩ := hFindOptPair nm fL hfL hnw
          have hfLm := List.mem_of_find?_eq_some hfL
          have hfn0 := hfn
          simp only [checkFnRefinesWFast, Bool.and_eq_true, beq_iff_eq] at hfn
          obtain ⟨⟨⟨⟨⟨⟨⟨_, hplen⟩, hdistH⟩, hdistL⟩, _⟩, _⟩, _⟩, hblks⟩ := hfn
          cases hfHb : fH.blks with
          | nil => simp [hfHb] at hblks
          | cons bH0 _ =>
              cases hfLb : fL.blks with
              | nil => simp [hfHb, hfLb] at hblks
              | cons bL0 _ =>
                  have hbL0m : bL0 ∈ fL.blks := by rw [hfLb]; exact List.mem_cons_self ..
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
                      | none => have his := envBindList_isSome_iff emptyEnv fL.params args; rw [hbindL, hlen] at his; simp at his
                      | some eL0 =>
                          have hRel : (let (cps, inl, dep) := resolveFnS1WitFast witMap fH fL
                              match symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 bH0.insts bH0.term,
                                    symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 bL0.insts bL0.term with
                              | some tH, some tL =>
                                  match normFxWorkerCalls wMap 0 [] tL with
                                  | some tL1 => symTreeEqModBypass srcMod (buildAirFnMap srcMod.funcs) fH.params.length 0 [] tH (renameSymTreeCuts (cps.map (fun p => (p.2, p.1))) tL1) = true
                                  | none => False
                              | _, _ => False) := by
                            simp only [hfHb, hfLb] at hblks
                            rw [← hfHb, ← hfLb] at hblks
                            generalize resolveFnS1WitFast witMap fH fL = rw at hblks ⊢; rcases rw with ⟨cps, inl, dep⟩; dsimp only at hblks ⊢
                            cases ht1 : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap fH.blks) (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 bH0.insts bH0.term with
                            | none => rw [ht1] at hblks; cases hblks
                            | some t1 =>
                                cases ht2 : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap fL.blks) (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 bL0.insts bL0.term with
                                | none => rw [ht1, ht2] at hblks; cases hblks
                                | some t2 =>
                                    rw [ht1, ht2] at hblks; dsimp only at hblks
                                    have ht1' : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 bH0.insts bH0.term = some t1 := ht1
                                    have ht2' : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 bL0.insts bL0.term = some t2 := ht2
                                    rw [ht1', ht2']; dsimp only
                                    cases hn : normFxWorkerCalls wMap 0 [] t2 with
                                    | none => rw [hn] at hblks; cases hblks
                                    | some tL1 => rw [hn] at hblks; simp only [Bool.and_eq_true] at hblks; exact hblks.1
                          obtain ⟨f2, hf2⟩ := hRunBlkW fH fL bH0 bL0 fH.params fL.params emptyEnv eH0 emptyEnv eL0 args st o hfLm hbL0m hfn0 hdistH hdistL hbindH hbindL hRel h1
                          exact ⟨f2, by simp only [evalAirFn, hfL, hfLb, hbindL]; exact hf2⟩
    · intro w args st o hfw hlow h1
      have hwm := List.mem_of_find?_eq_some hfw
      obtain ⟨_, fH, fL, hfH, hfL, hchkW⟩ := hWrkAll w hwm
      have hfLm := List.mem_of_find?_eq_some hfL
      simp only [checkFxWorkerRefinesFast, Bool.and_eq_true, beq_iff_eq] at hchkW
      obtain ⟨⟨⟨⟨⟨⟨_, hplen⟩, hdistH⟩, hdistL⟩, _⟩, _⟩, hblks⟩ := hchkW
      generalize resolveFnS1WitFast witMap fH fL = rw at hblks; rcases rw with ⟨_, inl, dep⟩
      cases hfHb : fH.blks with
      | nil => simp [hfHb] at hblks
      | cons bH0 _ =>
          cases hfLb : fL.blks with
          | nil => simp [hfHb, hfLb] at hblks
          | cons bL0 _ =>
              have hbL0m : bL0 ∈ fL.blks := by rw [hfLb]; exact List.mem_cons_self ..
              simp only [evalAirFn, hfH, hfHb] at h1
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
                  have hlenL : fL.params.length = args.length := by
                    rw [← hplen]; have his := envBindList_isSome_iff emptyEnv fH.params args
                    rw [hbindH] at his; exact beq_iff_eq.mp his.symm
                  cases hbindL : envBindList emptyEnv fL.params args with
                  | none => have his := envBindList_isSome_iff emptyEnv fL.params args; rw [hbindL, hlenL] at his; simp at his
                  | some eL0 =>
                      simp only [hfHb, hfLb] at hblks; rw [← hfHb, ← hfLb] at hblks
                      cases htH : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap fH.blks) [] inl dep (initSymMap fH.params) (w.fixParams.map SymExpr.slot) 0 bH0.insts bH0.term with
                      | none => rw [htH] at hblks; cases hblks
                      | some tH =>
                          cases htL : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap fL.blks) [] [] dep (initSymMap fL.params) (w.fixParams.map SymExpr.slot) 0 bL0.insts bL0.term with
                          | none => rw [htH, htL] at hblks; cases hblks
                          | some tL =>
                              rw [htH, htL] at hblks; dsimp only at hblks
                              cases hntL : normFxWorkerCalls wMap 0 (w.fixParams.map SymExpr.slot) tL with
                              | none => rw [hntL] at hblks; cases hblks
                              | some tL1 =>
                                  rw [hntL] at hblks; dsimp only at hblks
                                  obtain ⟨hfa0, hfr0⟩ := low3Facts_of_low3Args w.fixParams args hlow
                                  let noCut : BlockId → List Int64 → AirState → Nat → EvalRes := fun _ _ _ _ => .timeout
                                  obtain ⟨hSndH, _⟩ := symExecAirTree_sound srcMod dep fH [] inl
                                    (initSymMap fH.params) (w.fixParams.map SymExpr.slot) 0 bH0.insts bH0.term tH (fun i => args[i]?) (fun _ => none) eH0 st
                                    (initSymMap_agrees_any emptyEnv fH.params args eH0 hdistH hbindH) (initSymMap_fresh fH.params) hfa0 hfr0 htH
                                  obtain ⟨hFH, _⟩ := hSndH srcCallOr noCut (fun _ _ _ _ _ _ _ h0 => h0) (fun _ _ _ _ _ _ _ h0 => h0)
                                  obtain ⟨ft1, hft1⟩ := hFH o f1 (fun nm as st' o' f' hlt hev => ⟨0, hSrcOr_of nm as st' o' f' hlt hev⟩) (fun _ _ _ _ _ _ _ _ hc => by simp at hc) h1
                                  have hlenH : args.length = fH.params.length := by
                                    have his := envBindList_isSome_iff emptyEnv fH.params args; rw [hbindH] at his; exact (beq_iff_eq.mp his.symm).symm
                                  obtain ⟨ft2, hft2⟩ := evalSymTree_symTreeEqModBypass_dir srcMod true srcCallOr noCut
                                    (fun _ _ _ _ _ _ _ h0 => h0) (fun _ _ _ _ _ _ _ h0 => h0)
                                    (fun nm as st' o' f h0 => let ⟨f', _, hev⟩ := hSrcOr_elim nm as st' o' f h0; ⟨f', hev⟩)
                                    (fun h0 => by cases h0) fH.params.length tH tL1 (fun i => args[i]?) 0 (fun _ => none) (w.fixParams.map SymExpr.slot) st o ft1
                                    (slots_def_of_len args fH.params.length hlenH) (fun _ hj => by omega) hfa0 hfr0 hblks hft1
                                  simp only [ite_true] at hft2
                                  have htLCalls : SymTreeCallsIn ClosedOpt tL :=
                                    symExecAirTree_noInline_calls_in optMod fL (hClosedFn fL hfLm) dep []
                                      (initSymMap fL.params) (w.fixParams.map SymExpr.slot) 0 bL0.insts bL0.term tL (hClosedFn fL hfLm bL0 hbL0m).1 (hClosedFn fL hfLm bL0 hbL0m).2 htL
                                  obtain ⟨ft3, hft3⟩ := evalSymTree_normFxWorkerCalls_dir_calls wit.fxWorkers false srcCallOr (evalAirFn optMod) noCut
                                    (evalAirFn_mono optMod) (fun _ _ _ _ _ _ _ h0 => h0) hRegF hWrkF tL (fun i => args[i]?) 0 (fun _ => none) (w.fixParams.map SymExpr.slot) tL1 st o ft2
                                    htLCalls hfa0 hfr0 hntL hft2
                                  simp only [Bool.false_eq_true, ite_false] at hft3
                                  obtain ⟨hSndL, _⟩ := symExecAirTree_sound optMod dep fL [] []
                                    (initSymMap fL.params) (w.fixParams.map SymExpr.slot) 0 bL0.insts bL0.term tL (fun i => args[i]?) (fun _ => none) eL0 st
                                    (initSymMap_agrees_any emptyEnv fL.params args eL0 hdistL hbindL) (initSymMap_fresh fL.params) hfa0 hfr0 htL
                                  obtain ⟨_, hBL⟩ := hSndL (evalAirFn optMod) noCut (evalAirFn_mono optMod) (fun _ _ _ _ _ _ _ h0 => h0)
                                  obtain ⟨f2, hf2⟩ := hBL o ft3 (fun nm as st' o' f' _ h0 => ⟨f', h0⟩) (fun _ _ _ _ _ _ _ _ hc => by simp at hc) hft3
                                  exact ⟨f2, by simp only [evalAirFn, hfL, hfLb, hbindL]; exact hf2⟩
    · intro fH fL cH cL bH bL e0H eH args st o hfLm hfn hmem hbH hbL hbindH h1 e0L eL hbindL
      have hbLm : bL ∈ fL.blks := List.mem_of_find?_eq_some hbL
      have hfn0 := hfn
      simp only [checkFnRefinesWFast, Bool.and_eq_true] at hfn
      obtain ⟨_, hblks⟩ := hfn
      have hcp : varsDistinct bH.params = true ∧ varsDistinct bL.params = true ∧
          (let (cps, inl, dep) := resolveFnS1WitFast witMap fH fL
           match symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap bH.params) [] 0 bH.insts bH.term,
                 symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap bL.params) [] 0 bL.insts bL.term with
           | some tH, some tL =>
               match normFxWorkerCalls wMap 0 [] tL with
               | some tL1 => symTreeEqModBypass srcMod (buildAirFnMap srcMod.funcs) bH.params.length 0 [] tH (renameSymTreeCuts (cps.map (fun p => (p.2, p.1))) tL1) = true
               | none => False
           | _, _ => False) := by
        generalize resolveFnS1WitFast witMap fH fL = rw at hmem hblks ⊢; rcases rw with ⟨cps, inl, dep⟩
        cases hfHb : fH.blks <;> cases hfLb : fL.blks <;> simp only [hfHb, hfLb] at hblks
        all_goals try contradiction
        cases ht1 : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap ( _ :: _ )) (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 _ _ with
        | none => rw [ht1] at hblks; cases hblks
        | some _ =>
            cases ht2 : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap ( _ :: _ )) (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 _ _ with
            | none => rw [ht1, ht2] at hblks; cases hblks
            | some _ =>
                rw [ht1, ht2] at hblks; dsimp only at hblks
                cases hn0 : normFxWorkerCalls wMap 0 [] _ with
                | none => rw [hn0] at hblks; cases hblks
                | some _ =>
                    rw [hn0] at hblks; simp only [Bool.and_eq_true, List.all_eq_true] at hblks
                    have hc := hblks.2 (cH, cL) hmem
                    rw [← hfHb, ← hfLb] at hc
                    change fH.blks.find? (fun b => b.blkId == cH) = some bH at hbH
                    change fL.blks.find? (fun b => b.blkId == cL) = some bL at hbL
                    simp only [checkCutPairRefinesWFast, buildAirBlkMap_find?, hbH, hbL, Bool.and_eq_true] at hc
                    refine ⟨hc.1.1.2, hc.1.2, ?_⟩
                    dsimp only
                    cases h1' : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap fH.blks) (cps.map Prod.fst) inl dep (initSymMap bH.params) [] 0 bH.insts bH.term with
                    | none => rw [h1'] at hc; cases hc.2
                    | some t1 =>
                        cases h2' : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap fL.blks) (cps.map Prod.snd) [] dep (initSymMap bL.params) [] 0 bL.insts bL.term with
                        | none => rw [h1', h2'] at hc; cases hc.2
                        | some t2 =>
                            rw [h1', h2'] at hc; dsimp only at hc
                            have h1t : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap bH.params) [] 0 bH.insts bH.term = some t1 := h1'
                            have h2t : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap bL.params) [] 0 bL.insts bL.term = some t2 := h2'
                            rw [h1t, h2t]; dsimp only
                            cases hn' : normFxWorkerCalls wMap 0 [] t2 with
                            | none => rw [hn'] at hc; cases hc.2
                            | some tL1 => rw [hn'] at hc; exact hc.2
      exact hRunBlkW fH fL bH bL bH.params bL.params e0H eH e0L eL args st o hfLm hbLm hfn0 hcp.1 hcp.2.1 hbindH hbindL hcp.2.2 h1
  -- Backward strong induction on `f2`
  have hBwdW : ∀ f2,
      (∀ nm args st o, wit.fxWorkers.find? (fun w => w.workerName == nm) = none → ClosedOpt nm →
        evalAirFn optMod nm args st f2 = .done o → ∃ f1, evalAirFn srcMod nm args st f1 = .done o) ∧
      (∀ w args st o, wit.fxWorkers.find? (fun x => x.workerName == w.workerName) = some w →
        Low3Args w.fixParams args →
        evalAirFn optMod w.workerName args st f2 = .done o → ∃ f1, evalAirFn srcMod w.ownerName args st f1 = .done o) ∧
      (∀ fH fL cH cL bH bL e0L eL args st o,
        fL ∈ optMod.funcs →
        checkFnRefinesWFast srcMod optMod (buildAirFnMap srcMod.funcs) (buildAirFnMap optMod.funcs) witMap wMap fH fL = true →
        (cH, cL) ∈ (resolveFnS1WitFast witMap fH fL).1 →
        findBlk? fH cH = some bH → findBlk? fL cL = some bL →
        envBindList e0L bL.params args = some eL →
        evalAirInsts optMod fL bL.insts bL.term eL st f2 = .done o →
        ∀ e0H eH, envBindList e0H bH.params args = some eH →
        ∃ f1, evalAirInsts srcMod fH bH.insts bH.term eH st f1 = .done o) := by
    intro f2
    refine Nat.strongRecOn f2 ?_
    intro f2 ih
    let optCallOr : String → List Int64 → AirState → Nat → EvalRes := fun nm as st' _ =>
      letI := Classical.propDecidable
      if h : ∃ o', ∃ f', f' < f2 ∧ evalAirFn optMod nm as st' f' = .done o'
      then .done (Classical.choose h) else .timeout
    have hOptOr_of : ∀ nm as st' o' f', f' < f2 → evalAirFn optMod nm as st' f' = .done o' →
        optCallOr nm as st' 0 = .done o' := by
      intro nm as st' o' f' hlt hev
      have hex : ∃ o2, ∃ f3, f3 < f2 ∧ evalAirFn optMod nm as st' f3 = .done o2 := ⟨o', f', hlt, hev⟩
      simp only [optCallOr]
      split
      · rename_i h0; obtain ⟨f3, _, hf3⟩ := Classical.choose_spec h0
        exact congrArg EvalRes.done (evalAirFn_det_local optMod nm as st' _ o' f3 f' hf3 hev)
      · rename_i h0; exact absurd hex h0
    have hOptOr_elim : ∀ nm as st' o' f, optCallOr nm as st' f = .done o' →
        ∃ f', f' < f2 ∧ evalAirFn optMod nm as st' f' = .done o' := by
      intro nm as st' o' f h0
      simp only [optCallOr] at h0
      split at h0
      · rename_i hex; simp only [EvalRes.done.injEq] at h0; subst h0; exact Classical.choose_spec hex
      · cases h0
    have hRegB : ∀ nm as st' o' f, wit.fxWorkers.find? (fun w => w.workerName == nm) = none → ClosedOpt nm →
        optCallOr nm as st' f = .done o' → ∃ f1, evalAirFn srcMod nm as st' f1 = .done o' := by
      intro nm as st' o' f hnw hcl h0
      obtain ⟨f', hlt, hev⟩ := hOptOr_elim nm as st' o' f h0
      exact (ih f' hlt).1 nm as st' o' hnw hcl hev
    have hWrkB : ∀ w as st' o' f, wit.fxWorkers.find? (fun x => x.workerName == w.workerName) = some w →
        Low3Args w.fixParams as →
        optCallOr w.workerName as st' f = .done o' → ∃ f1, evalAirFn srcMod w.ownerName as st' f1 = .done o' := by
      intro w as st' o' f hfw hlow h0
      obtain ⟨f', hlt, hev⟩ := hOptOr_elim w.workerName as st' o' f h0
      exact (ih f' hlt).2.1 w as st' o' hfw hlow hev
    have hRunBlkWB : ∀ (fH fL : AirFn) (bH bL : AirBlk) (psH psL : List VarId) (e0H eH e0L eL : AirEnv) (args : List Int64) (st : AirState) (o : Obs),
        fL ∈ optMod.funcs → bL ∈ fL.blks →
        checkFnRefinesWFast srcMod optMod (buildAirFnMap srcMod.funcs) (buildAirFnMap optMod.funcs) witMap wMap fH fL = true →
        varsDistinct psH = true → varsDistinct psL = true →
        envBindList e0H psH args = some eH → envBindList e0L psL args = some eL →
        (let (cps, inl, dep) := resolveFnS1WitFast witMap fH fL
         match symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap psH) [] 0 bH.insts bH.term,
               symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap psL) [] 0 bL.insts bL.term with
         | some tH, some tL =>
             match normFxWorkerCalls wMap 0 [] tL with
             | some tL1 => symTreeEqModBypass srcMod (buildAirFnMap srcMod.funcs) psH.length 0 [] tH (renameSymTreeCuts (cps.map (fun p => (p.2, p.1))) tL1) = true
             | none => False
         | _, _ => False) →
        evalAirInsts optMod fL bL.insts bL.term eL st f2 = .done o →
        ∃ f1, evalAirInsts srcMod fH bH.insts bH.term eH st f1 = .done o := by
      intro fH fL bH bL psH psL e0H eH e0L eL args st o hfLm hbLm hfn hdistH hdistL hbindH hbindL hRel h2
      have hfn0 := hfn
      simp only [checkFnRefinesWFast, Bool.and_eq_true] at hfn
      obtain ⟨⟨⟨⟨⟨⟨⟨_, _⟩, _⟩, _⟩, hbij⟩, _⟩, _⟩, hblks⟩ := hfn
      generalize hrw : resolveFnS1WitFast witMap fH fL = rw at hbij hblks hRel
      rcases rw with ⟨cps, inl, dep⟩
      cases hfHb : fH.blks <;> cases hfLb : fL.blks <;> simp only [hfHb, hfLb] at hblks
      all_goals try contradiction
      rw [← hfHb, ← hfLb] at hblks
      cases hsh0 : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap fH.blks) (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 _ _ with
      | none => rw [hsh0] at hblks; cases hblks
      | some _ =>
          cases hsl0 : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap fL.blks) (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 _ _ with
          | none => rw [hsh0, hsl0] at hblks; cases hblks
          | some _ =>
              rw [hsh0, hsl0] at hblks; dsimp only at hblks
              cases hn0 : normFxWorkerCalls wMap 0 [] _ with
              | none => rw [hn0] at hblks; cases hblks
              | some _ =>
                  rw [hn0] at hblks; simp only [Bool.and_eq_true, List.all_eq_true] at hblks
                  dsimp only at hRel
                  cases htH : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap psH) [] 0 bH.insts bH.term with
                  | none => rw [htH] at hRel; exact False.elim hRel
                  | some tH =>
                      cases htL : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap psL) [] 0 bL.insts bL.term with
                      | none => rw [htH, htL] at hRel; exact False.elim hRel
                      | some tL =>
                          rw [htH, htL] at hRel; dsimp only at hRel
                          cases hntL : normFxWorkerCalls wMap 0 [] tL with
                          | none => rw [hntL] at hRel; exact False.elim hRel
                          | some tL1 =>
                              rw [hntL] at hRel; dsimp only at hRel
                              let revMap := cps.map (fun p => (p.2, p.1))
                              let onCutH : BlockId → List Int64 → AirState → Nat → EvalRes := cutOracle srcMod fH
                              let onCutL : BlockId → List Int64 → AirState → Nat → EvalRes := fun cid as st' f' =>
                                match revMap.find? (fun p => p.1 == cid) with
                                | some (_, cH') => cutOracle srcMod fH cH' as st' f'
                                | none => cutOracle srcMod fH cid as st' f'
                              have honHMono : ∀ c as st' o' fa fb, fa ≤ fb → onCutH c as st' fa = .done o' → onCutH c as st' fb = .done o' := fun _ _ _ _ _ _ _ h0 => h0
                              have honLMono : ∀ c as st' o' fa fb, fa ≤ fb → onCutL c as st' fa = .done o' → onCutL c as st' fb = .done o' := fun _ _ _ _ _ _ _ h0 => h0
                              obtain ⟨hSndL, _⟩ := symExecAirTree_sound optMod dep fL (cps.map Prod.snd) []
                                (initSymMap psL) [] 0 bL.insts bL.term tL (fun i => args[i]?) (fun _ => none) eL st
                                (initSymMap_agrees_any e0L psL args eL hdistL hbindL) (initSymMap_fresh psL)
                                (fun _ hm => by cases hm) (fun _ hm => by cases hm) htL
                              obtain ⟨hFL, _⟩ := hSndL optCallOr onCutL (fun _ _ _ _ _ _ _ h0 => h0) honLMono
                              have hCutBwd : ∀ c b as e1 e1' st' o' f', (cps.map Prod.snd).contains c = true → findBlk? fL c = some b →
                                  envBindList e1 b.params as = some e1' → f' < f2 →
                                  evalAirInsts optMod fL b.insts b.term e1' st' f' = .done o' → ∃ f1, onCutL c as st' f1 = .done o' := by
                                intro c b as e1 e1' st' o' f' hcm hfb hbe hlt hev
                                obtain ⟨cH', hcm', hfindR⟩ := pairsBijective_lookup_snd hbij hcm
                                have hcp' := hblks.2 (cH', c) hcm'
                                change fL.blks.find? (fun b0 => b0.blkId == c) = some b at hfb
                                simp only [checkCutPairRefinesWFast, buildAirBlkMap_find?, hfb] at hcp'
                                cases hfbH : findBlk? fH cH' with
                                | none => change fH.blks.find? (fun b => b.blkId == cH') = none at hfbH; simp [hfbH] at hcp'
                                | some bH' =>
                                    change fH.blks.find? (fun b => b.blkId == cH') = some bH' at hfbH
                                    simp only [hfbH, Bool.and_eq_true, beq_iff_eq] at hcp'
                                    have hlenB : bH'.params.length = as.length := by
                                      rw [hcp'.1.1.1]; have his := envBindList_isSome_iff e1 b.params as
                                      rw [hbe] at his; exact beq_iff_eq.mp his.symm
                                    cases hbeH0 : envBindList emptyEnv bH'.params as with
                                    | none => have his := envBindList_isSome_iff emptyEnv bH'.params as; rw [hbeH0, hlenB] at his; simp at his
                                    | some eH0 =>
                                        have hall : ∀ b0 e2 e2', findBlk? fH cH' = some b0 → envBindList e2 b0.params as = some e2' →
                                            ∃ f1, evalAirInsts srcMod fH b0.insts b0.term e2' st' f1 = .done o' := by
                                          intro b0 e2 e2' hfb0 hbe0
                                          change fH.blks.find? (fun b => b.blkId == cH') = some b0 at hfb0
                                          rw [hfbH] at hfb0; cases hfb0
                                          exact (ih f' hlt).2.2 fH fL cH' c bH' b e1 e1' as st' o' hfLm hfn0 (by rw [hrw]; exact hcm') hfbH hfb hbe hev e2 e2' hbe0
                                        exact ⟨0, by simp only [onCutL, revMap, hfindR]; exact cutOracle_of_all srcMod fH cH' bH' as emptyEnv eH0 st' o' hfbH hbeH0 hall⟩
                              obtain ⟨ft1, hft1⟩ := hFL o f2 (fun nm as st' o' f' hlt hev => ⟨0, hOptOr_of nm as st' o' f' hlt hev⟩) hCutBwd h2
                              have htLCalls : SymTreeCallsIn ClosedOpt tL :=
                                symExecAirTree_noInline_calls_in optMod fL (hClosedFn fL hfLm) dep (cps.map Prod.snd)
                                  (initSymMap psL) [] 0 bL.insts bL.term tL (hClosedFn fL hfLm bL hbLm).1 (hClosedFn fL hfLm bL hbLm).2 htL
                              obtain ⟨ft2, hft2⟩ := evalSymTree_normFxWorkerCalls_dir_calls wit.fxWorkers true optCallOr (evalAirFn srcMod) onCutL
                                (evalAirFn_mono srcMod) honLMono hRegB hWrkB tL (fun i => args[i]?) 0 (fun _ => none) [] tL1 st o ft1
                                htLCalls (fun _ hm => by cases hm) (fun _ hm => by cases hm) hntL hft1
                              simp only [ite_true] at hft2
                              have hCutRen : ∀ cid as st' f',
                                  onCutH (match revMap.find? (fun p => p.1 == cid) with | some (_, c') => c' | none => cid) as st' f' =
                                  onCutL cid as st' f' := fun cid as st' f' => by
                                    simp only [onCutH, onCutL]; cases revMap.find? (fun p => p.1 == cid) <;> rfl
                              rw [← evalSymTree_rename_eq (evalAirFn srcMod) onCutH onCutL revMap hCutRen tL1] at hft2
                              have hlenA : args.length = psH.length := by
                                have his := envBindList_isSome_iff e0H psH args; rw [hbindH] at his; exact (beq_iff_eq.mp his.symm).symm
                              obtain ⟨ft3, hft3⟩ := evalSymTree_symTreeEqModBypass_dir srcMod false (evalAirFn srcMod) onCutH
                                (evalAirFn_mono srcMod) honHMono
                                (fun _ _ _ _ f h0 => ⟨f, h0⟩) (fun _ _ _ _ _ f h0 => ⟨f, h0⟩)
                                psH.length tH (renameSymTreeCuts revMap tL1)
                                (fun i => args[i]?) 0 (fun _ => none) [] st o ft2
                                (slots_def_of_len args psH.length hlenA) (fun _ hj => by omega) (fun _ hm => by cases hm) (fun _ hm => by cases hm) hRel hft2
                              simp only [Bool.false_eq_true, ite_false] at hft3
                              obtain ⟨hSndH, _⟩ := symExecAirTree_sound srcMod dep fH (cps.map Prod.fst) inl
                                (initSymMap psH) [] 0 bH.insts bH.term tH (fun i => args[i]?) (fun _ => none) eH st
                                (initSymMap_agrees_any e0H psH args eH hdistH hbindH) (initSymMap_fresh psH)
                                (fun _ hm => by cases hm) (fun _ hm => by cases hm) htH
                              obtain ⟨_, hBH⟩ := hSndH (evalAirFn srcMod) onCutH (evalAirFn_mono srcMod) honHMono
                              exact hBH o ft3 (fun nm as st' o' f' _ h0 => ⟨f', h0⟩)
                                (fun c b as e1 e1' st' o' f' _ hfb hbe _ hc => cutOracle_elim srcMod fH c b as e1 e1' st' o' f' hfb hbe hc) hft3
    refine ⟨?_, ?_, ?_⟩
    · intro nm args st o hnw hcl h2
      simp only [evalAirFn] at h2
      cases hfL : findFn? optMod nm with
      | none =>
          simp only [hfL] at h2
          have hfH := hcl hfL
          exact ⟨0, by simp only [evalAirFn, hfH]; exact h2⟩
      | some fL =>
          obtain ⟨fH, hfH, hfn⟩ := hFindOptPair nm fL hfL hnw
          have hfLm := List.mem_of_find?_eq_some hfL
          have hfn0 := hfn
          simp only [checkFnRefinesWFast, Bool.and_eq_true, beq_iff_eq] at hfn
          obtain ⟨⟨⟨⟨⟨⟨⟨_, hplen⟩, hdistH⟩, hdistL⟩, _⟩, _⟩, _⟩, hblks⟩ := hfn
          cases hfHb : fH.blks with
          | nil => simp [hfHb] at hblks
          | cons bH0 _ =>
              cases hfLb : fL.blks with
              | nil => simp [hfHb, hfLb] at hblks
              | cons bL0 _ =>
                  have hbL0m : bL0 ∈ fL.blks := by rw [hfLb]; exact List.mem_cons_self ..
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
                      | none => have his := envBindList_isSome_iff emptyEnv fH.params args; rw [hbindH, hlen] at his; simp at his
                      | some eH0 =>
                          have hRel : (let (cps, inl, dep) := resolveFnS1WitFast witMap fH fL
                              match symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 bH0.insts bH0.term,
                                    symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 bL0.insts bL0.term with
                              | some tH, some tL =>
                                  match normFxWorkerCalls wMap 0 [] tL with
                                  | some tL1 => symTreeEqModBypass srcMod (buildAirFnMap srcMod.funcs) fH.params.length 0 [] tH (renameSymTreeCuts (cps.map (fun p => (p.2, p.1))) tL1) = true
                                  | none => False
                              | _, _ => False) := by
                            simp only [hfHb, hfLb] at hblks
                            rw [← hfHb, ← hfLb] at hblks
                            generalize resolveFnS1WitFast witMap fH fL = rw at hblks ⊢; rcases rw with ⟨cps, inl, dep⟩; dsimp only at hblks ⊢
                            cases ht1 : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap fH.blks) (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 bH0.insts bH0.term with
                            | none => rw [ht1] at hblks; cases hblks
                            | some t1 =>
                                cases ht2 : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap fL.blks) (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 bL0.insts bL0.term with
                                | none => rw [ht1, ht2] at hblks; cases hblks
                                | some t2 =>
                                    rw [ht1, ht2] at hblks; dsimp only at hblks
                                    have ht1' : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 bH0.insts bH0.term = some t1 := ht1
                                    have ht2' : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 bL0.insts bL0.term = some t2 := ht2
                                    rw [ht1', ht2']; dsimp only
                                    cases hn : normFxWorkerCalls wMap 0 [] t2 with
                                    | none => rw [hn] at hblks; cases hblks
                                    | some tL1 => rw [hn] at hblks; simp only [Bool.and_eq_true] at hblks; exact hblks.1
                          obtain ⟨f1, hf1⟩ := hRunBlkWB fH fL bH0 bL0 fH.params fL.params emptyEnv eH0 emptyEnv eL0 args st o hfLm hbL0m hfn0 hdistH hdistL hbindH hbindL hRel h2
                          exact ⟨f1, by simp only [evalAirFn, hfH, hfHb, hbindH]; exact hf1⟩
    · intro w args st o hfw hlow h2
      have hwm := List.mem_of_find?_eq_some hfw
      obtain ⟨_, fH, fL, hfH, hfL, hchkW⟩ := hWrkAll w hwm
      have hfLm := List.mem_of_find?_eq_some hfL
      simp only [checkFxWorkerRefinesFast, Bool.and_eq_true, beq_iff_eq] at hchkW
      obtain ⟨⟨⟨⟨⟨⟨_, hplen⟩, hdistH⟩, hdistL⟩, _⟩, _⟩, hblks⟩ := hchkW
      generalize resolveFnS1WitFast witMap fH fL = rw at hblks; rcases rw with ⟨_, inl, dep⟩
      cases hfHb : fH.blks with
      | nil => simp [hfHb] at hblks
      | cons bH0 _ =>
          cases hfLb : fL.blks with
          | nil => simp [hfHb, hfLb] at hblks
          | cons bL0 _ =>
              have hbL0m : bL0 ∈ fL.blks := by rw [hfLb]; exact List.mem_cons_self ..
              simp only [evalAirFn, hfL, hfLb] at h2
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
                  have hlenH : fH.params.length = args.length := by
                    rw [hplen]; have his := envBindList_isSome_iff emptyEnv fL.params args
                    rw [hbindL] at his; exact beq_iff_eq.mp his.symm
                  cases hbindH : envBindList emptyEnv fH.params args with
                  | none => have his := envBindList_isSome_iff emptyEnv fH.params args; rw [hbindH, hlenH] at his; simp at his
                  | some eH0 =>
                      simp only [hfHb, hfLb] at hblks; rw [← hfHb, ← hfLb] at hblks
                      cases htH : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap fH.blks) [] inl dep (initSymMap fH.params) (w.fixParams.map SymExpr.slot) 0 bH0.insts bH0.term with
                      | none => rw [htH] at hblks; cases hblks
                      | some tH =>
                          cases htL : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap fL.blks) [] [] dep (initSymMap fL.params) (w.fixParams.map SymExpr.slot) 0 bL0.insts bL0.term with
                          | none => rw [htH, htL] at hblks; cases hblks
                          | some tL =>
                              rw [htH, htL] at hblks; dsimp only at hblks
                              cases hntL : normFxWorkerCalls wMap 0 (w.fixParams.map SymExpr.slot) tL with
                              | none => rw [hntL] at hblks; cases hblks
                              | some tL1 =>
                                  rw [hntL] at hblks; dsimp only at hblks
                                  obtain ⟨hfa0, hfr0⟩ := low3Facts_of_low3Args w.fixParams args hlow
                                  let noCut : BlockId → List Int64 → AirState → Nat → EvalRes := fun _ _ _ _ => .timeout
                                  obtain ⟨hSndL, _⟩ := symExecAirTree_sound optMod dep fL [] []
                                    (initSymMap fL.params) (w.fixParams.map SymExpr.slot) 0 bL0.insts bL0.term tL (fun i => args[i]?) (fun _ => none) eL0 st
                                    (initSymMap_agrees_any emptyEnv fL.params args eL0 hdistL hbindL) (initSymMap_fresh fL.params) hfa0 hfr0 htL
                                  obtain ⟨hFL, _⟩ := hSndL optCallOr noCut (fun _ _ _ _ _ _ _ h0 => h0) (fun _ _ _ _ _ _ _ h0 => h0)
                                  obtain ⟨ft1, hft1⟩ := hFL o f2 (fun nm as st' o' f' hlt hev => ⟨0, hOptOr_of nm as st' o' f' hlt hev⟩) (fun _ _ _ _ _ _ _ _ hc => by simp at hc) h2
                                  have htLCalls : SymTreeCallsIn ClosedOpt tL :=
                                    symExecAirTree_noInline_calls_in optMod fL (hClosedFn fL hfLm) dep []
                                      (initSymMap fL.params) (w.fixParams.map SymExpr.slot) 0 bL0.insts bL0.term tL (hClosedFn fL hfLm bL0 hbL0m).1 (hClosedFn fL hfLm bL0 hbL0m).2 htL
                                  obtain ⟨ft2, hft2⟩ := evalSymTree_normFxWorkerCalls_dir_calls wit.fxWorkers true optCallOr (evalAirFn srcMod) noCut
                                    (evalAirFn_mono srcMod) (fun _ _ _ _ _ _ _ h0 => h0) hRegB hWrkB tL (fun i => args[i]?) 0 (fun _ => none) (w.fixParams.map SymExpr.slot) tL1 st o ft1
                                    htLCalls hfa0 hfr0 hntL hft1
                                  simp only [ite_true] at hft2
                                  obtain ⟨ft3, hft3⟩ := evalSymTree_symTreeEqModBypass_dir srcMod false (evalAirFn srcMod) noCut
                                    (evalAirFn_mono srcMod) (fun _ _ _ _ _ _ _ h0 => h0)
                                    (fun _ _ _ _ f h0 => ⟨f, h0⟩) (fun _ _ _ _ _ f h0 => ⟨f, h0⟩)
                                    fH.params.length tH tL1 (fun i => args[i]?) 0 (fun _ => none) (w.fixParams.map SymExpr.slot) st o ft2
                                    (slots_def_of_len args fH.params.length hlenH.symm) (fun _ hj => by omega) hfa0 hfr0 hblks hft2
                                  simp only [Bool.false_eq_true, ite_false] at hft3
                                  obtain ⟨hSndH, _⟩ := symExecAirTree_sound srcMod dep fH [] inl
                                    (initSymMap fH.params) (w.fixParams.map SymExpr.slot) 0 bH0.insts bH0.term tH (fun i => args[i]?) (fun _ => none) eH0 st
                                    (initSymMap_agrees_any emptyEnv fH.params args eH0 hdistH hbindH) (initSymMap_fresh fH.params) hfa0 hfr0 htH
                                  obtain ⟨_, hBH⟩ := hSndH (evalAirFn srcMod) noCut (evalAirFn_mono srcMod) (fun _ _ _ _ _ _ _ h0 => h0)
                                  obtain ⟨f1, hf1⟩ := hBH o ft3 (fun nm as st' o' f' _ h0 => ⟨f', h0⟩) (fun _ _ _ _ _ _ _ _ hc => by simp at hc) hft3
                                  exact ⟨f1, by simp only [evalAirFn, hfH, hfHb, hbindH]; exact hf1⟩
    · intro fH fL cH cL bH bL e0L eL args st o hfLm hfn hmem hbH hbL hbindL h2 e0H eH hbindH
      have hbLm : bL ∈ fL.blks := List.mem_of_find?_eq_some hbL
      have hfn0 := hfn
      simp only [checkFnRefinesWFast, Bool.and_eq_true] at hfn
      obtain ⟨_, hblks⟩ := hfn
      have hcp : varsDistinct bH.params = true ∧ varsDistinct bL.params = true ∧
          (let (cps, inl, dep) := resolveFnS1WitFast witMap fH fL
           match symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap bH.params) [] 0 bH.insts bH.term,
                 symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap bL.params) [] 0 bL.insts bL.term with
           | some tH, some tL =>
               match normFxWorkerCalls wMap 0 [] tL with
               | some tL1 => symTreeEqModBypass srcMod (buildAirFnMap srcMod.funcs) bH.params.length 0 [] tH (renameSymTreeCuts (cps.map (fun p => (p.2, p.1))) tL1) = true
               | none => False
           | _, _ => False) := by
        generalize resolveFnS1WitFast witMap fH fL = rw at hmem hblks ⊢; rcases rw with ⟨cps, inl, dep⟩
        cases hfHb : fH.blks <;> cases hfLb : fL.blks <;> simp only [hfHb, hfLb] at hblks
        all_goals try contradiction
        cases ht1 : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap ( _ :: _ )) (cps.map Prod.fst) inl dep (initSymMap fH.params) [] 0 _ _ with
        | none => rw [ht1] at hblks; cases hblks
        | some _ =>
            cases ht2 : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap ( _ :: _ )) (cps.map Prod.snd) [] dep (initSymMap fL.params) [] 0 _ _ with
            | none => rw [ht1, ht2] at hblks; cases hblks
            | some _ =>
                rw [ht1, ht2] at hblks; dsimp only at hblks
                cases hn0 : normFxWorkerCalls wMap 0 [] _ with
                | none => rw [hn0] at hblks; cases hblks
                | some _ =>
                    rw [hn0] at hblks; simp only [Bool.and_eq_true, List.all_eq_true] at hblks
                    have hc := hblks.2 (cH, cL) hmem
                    rw [← hfHb, ← hfLb] at hc
                    change fH.blks.find? (fun b => b.blkId == cH) = some bH at hbH
                    change fL.blks.find? (fun b => b.blkId == cL) = some bL at hbL
                    simp only [checkCutPairRefinesWFast, buildAirBlkMap_find?, hbH, hbL, Bool.and_eq_true] at hc
                    refine ⟨hc.1.1.2, hc.1.2, ?_⟩
                    dsimp only
                    cases h1' : symExecAirTreeFast srcMod fH (buildAirFnMap srcMod.funcs) (buildAirBlkMap fH.blks) (cps.map Prod.fst) inl dep (initSymMap bH.params) [] 0 bH.insts bH.term with
                    | none => rw [h1'] at hc; cases hc.2
                    | some t1 =>
                        cases h2' : symExecAirTreeFast optMod fL (buildAirFnMap optMod.funcs) (buildAirBlkMap fL.blks) (cps.map Prod.snd) [] dep (initSymMap bL.params) [] 0 bL.insts bL.term with
                        | none => rw [h1', h2'] at hc; cases hc.2
                        | some t2 =>
                            rw [h1', h2'] at hc; dsimp only at hc
                            have h1t : symExecAirTree srcMod fH (cps.map Prod.fst) inl dep (initSymMap bH.params) [] 0 bH.insts bH.term = some t1 := h1'
                            have h2t : symExecAirTree optMod fL (cps.map Prod.snd) [] dep (initSymMap bL.params) [] 0 bL.insts bL.term = some t2 := h2'
                            rw [h1t, h2t]; dsimp only
                            cases hn' : normFxWorkerCalls wMap 0 [] t2 with
                            | none => rw [hn'] at hc; cases hc.2
                            | some tL1 => rw [hn'] at hc; exact hc.2
      exact hRunBlkWB fH fL bH bL bH.params bL.params e0H eH e0L eL args st o hfLm hbLm hfn0 hcp.1 hcp.2.1 hbindH hbindL hcp.2.2 h2
  intro fnName args st o hsrc hopt
  have hcl : ClosedOpt fnName := by
    intro hno; obtain ⟨fL, hfL⟩ := hopt; rw [hfL] at hno; cases hno
  have hnw : wit.fxWorkers.find? (fun w => w.workerName == fnName) = none := by
    cases hfw : wit.fxWorkers.find? (fun w => w.workerName == fnName) with
    | none => rfl
    | some w =>
        have hwm := List.mem_of_find?_eq_some hfw
        have hwn : w.workerName = fnName := beq_iff_eq.mp (List.find?_some (p := fun (x : Stage1FxWorker) => x.workerName == fnName) hfw)
        obtain ⟨hnone, _⟩ := hWrkAll w hwm
        rw [hwn] at hnone
        obtain ⟨f, hf⟩ := hsrc; rw [hnone] at hf; cases hf
  exact ⟨fun ⟨f1, h1⟩ => (hFwdW f1).1 fnName args st o hnw hcl h1,
         fun ⟨f2, h2⟩ => (hBwdW f2).1 fnName args st o hnw hcl h2⟩

#print axioms checkStage1ModSubset_eval_eq

end AlienTV
