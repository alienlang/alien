-- @alien-proof: design-spec
-- Abstract AOSEJ2 v2.6 restart-closure, torn-write budget, and commit-order protocol proofs (EJ1..EJ8).
/-
  OsFsFlashJournalSafety.lean -- Mechanized Lean 4.36.0 abstract protocol proofs (EJ1..EJ8) for
  AlienOS HW-HAL Flash Journal AOSEJ2 v2.6 and AlienFS Hardware Storage Approved v4.13.

  Honest scope: mechanizes the abstract AOSEJ2 v2.6 restart-closure (over arbitrary finite-length
  traces), four-segment floor (covering both terminal media failure into `device_failed_segs` AND
  durable retirement commits into `durRetired`), recovery-gated E1/E2 monotonicity, exact torn-extent
  set accounting, two-phase AOSW1 promotion / genesis-writer disjointness, and physical-block-ID-bound
  wipe non-forgery (Init-only, 0 sorry, 0 user axioms, 0 native_decide, -DwarningAsError=true,
  100% #print axioms). Paired with extracted Root 22..25 proofs in OsDevAccessSafety.lean (H21..H24)
  and the concrete runtime conformance / fault-injection suite in tests/run_alienfs_hw_storage_test.aln
  + bench/verify/os/run_flash_journal_model_check.aln.
-/

import Init

namespace OsFsFlashJournalSafety

/- ===========================================================================
   Section 1: AOSEJ2 v2.6 Handshake, Protected Set P, Selection & Lineage Model
   =========================================================================== -/

structure LaneRec where
  snapOk : Bool
  startOk : Bool
  confirmOk : Bool
  activeOk : Bool
  liveOk : Bool
  deriving DecidableEq, Repr

/-- Abstract state of one journal pool segment carrying exact record-ID and inventory-ID lists. -/
structure SegState where
  segId : Nat
  lineage : Nat
  snapSeq : Nat
  isFormat : Bool
  ackedRecs : List Nat
  uStore : List Nat
  rPool : List Nat
  mediaHistory : Bool
  laneA : LaneRec
  laneB : LaneRec
  deriving DecidableEq, Repr

def subsetList (a b : List Nat) : Prop := ∀ x, x ∈ a → x ∈ b

def corruptLane (s : SegState) (hitB : Bool) : SegState :=
  let dead : LaneRec := ⟨false, false, false, false, false⟩
  if hitB then { s with laneB := dead } else { s with laneA := dead }

def decayOneCopy (s : SegState) (hitB : Bool) (field : Nat) : SegState :=
  let dec (l : LaneRec) : LaneRec :=
    match field with
    | 0 => { l with snapOk := false }
    | 1 => { l with startOk := false }
    | 2 => { l with confirmOk := false }
    | 3 => { l with activeOk := false }
    | _ => { l with liveOk := false }
  if hitB then { s with laneB := dec s.laneB } else { s with laneA := dec s.laneA }

def writerActivated (s : SegState) : Prop :=
  s.laneA.snapOk = true ∧ s.laneA.startOk = true ∧ s.laneA.confirmOk = true ∧ s.laneA.activeOk = true ∧
  s.laneB.snapOk = true ∧ s.laneB.startOk = true ∧ s.laneB.confirmOk = true ∧ s.laneB.activeOk = true

def writerLive (s : SegState) : Prop :=
  writerActivated s ∧ s.laneA.liveOk = true ∧ s.laneB.liveOk = true

def isStarted (s : SegState) : Bool :=
  (s.laneA.snapOk || s.laneB.snapOk) &&
  (s.laneA.startOk || s.laneB.startOk) &&
  (s.laneA.confirmOk || s.laneB.confirmOk)

def hasActive (s : SegState) : Bool :=
  isStarted s && (s.laneA.activeOk || s.laneB.activeOk)

def hasLive (s : SegState) : Bool :=
  isStarted s && (s.laneA.liveOk || s.laneB.liveOk)

/-- EJ1: A writer-live segment survives ANY single-lane whole-block fault or single-copy decay
    remaining started with >= 1 ACTIVE copy and >= 1 LIVE copy. -/
theorem EJ1_handshake_and_single_fault_survival (s : SegState) (hitB : Bool) (field : Nat)
    (hwl : writerLive s) :
    (isStarted (corruptLane s hitB) = true ∧
     hasActive (corruptLane s hitB) = true ∧
     hasLive (corruptLane s hitB) = true) ∧
    (isStarted (decayOneCopy s hitB field) = true ∧
     hasActive (decayOneCopy s hitB field) = true ∧
     hasLive (decayOneCopy s hitB field) = true) := by
  obtain ⟨⟨ha0, ha1, ha2, ha3, hb0, hb1, hb2, hb3⟩, ha4, hb4⟩ := hwl
  constructor
  · cases hitB <;> simp [corruptLane, isStarted, hasActive, hasLive, ha0, ha1, ha2, ha3, ha4, hb0, hb1, hb2, hb3, hb4]
  · cases hitB <;>
    (match field with
     | 0 | 1 | 2 | 3 | _ + 4 =>
       simp [decayOneCopy, isStarted, hasActive, hasLive, ha0, ha1, ha2, ha3, ha4, hb0, hb1, hb2, hb3, hb4])

/- ===========================================================================
   Section 2: Arbitrary-Finite-Trace Restart-Closure & Four-Segment Floor
   =========================================================================== -/

/-- Pool state under the explicit per-lineage single-fault budget (NOT reset on same-lineage rotations;
    reset ONLY when a new authorized FORMAT lineage establishes its effective fence F_eff). -/
structure PoolState where
  nj : Nat
  durRetired : List Nat
  devFailed : List Nat
  segs : List SegState
  winLineage : Nat
  fEffSeq : Nat
  fEffUStore : List Nat
  fEffRPool : List Nat
  fEffHistory : Bool
  fenceSeq : Nat
  fenceRecs : List Nat
  faultUsed : Bool
  mountedRw : Bool
  errRoLatched : Bool
  hasPendingHandle : Bool
  deriving DecidableEq, Repr

def pickBest (pred : SegState → Bool) (xs : List SegState) : Option SegState :=
  xs.foldl (fun acc s =>
    if pred s then
      match acc with
      | none => some s
      | some b => if s.snapSeq > b.snapSeq then some s else some b
    else acc) none

def selectK (segs : List SegState) : Option SegState := pickBest isStarted segs
def selectM (segs : List SegState) : Option SegState := pickBest hasLive segs

def inProtectedP (segs : List SegState) (segId : Nat) : Bool :=
  let kOpt := selectK segs
  let mOpt := selectM segs
  let mSeq := match mOpt with | some m => m.snapSeq | none => 0
  let isK := match kOpt with | some k => k.segId == segId | none => false
  let isM := match mOpt with | some m => m.segId == segId | none => false
  let isNewAct := segs.any (fun s => s.segId == segId && hasActive s && s.snapSeq > mSeq)
  isK || isM || isNewAct

def effectiveUsable (nj : Nat) (durRet devFail : List Nat) : Nat :=
  (List.range nj).foldl (fun acc i =>
    if durRet.contains i || devFail.contains i then acc else acc + 1) 0

def addUnique (xs : List Nat) (v : Nat) : List Nat :=
  if xs.contains v then xs else v :: xs

/-- Transition helper: terminal media failure on a pool segment (Step-1/Step-2/handshake/hygiene/cleanup/active-append)
    inserting into `device_failed_segs`; latches ERR_RO and denies mountedRw/handle if usable drops < 4. -/
def applyTermFail (st : PoolState) (badSeg : Nat) : PoolState :=
  let df' := addUnique st.devFailed badSeg
  let below := effectiveUsable st.nj st.durRetired df' < 4
  { st with
    devFailed := df'
    mountedRw := if below then false else st.mountedRw
    hasPendingHandle := if below then false else st.hasPendingHandle
    errRoLatched := if below then true else st.errRoLatched }

/-- Transition helper: durable retirement commit at promotion/rotation moving `devFailed ++ newRet` into
    `durRetired` and enforcing the >= 4 usable-segment floor (latches ERR_RO if < 4). -/
def applyCommitRetired (st : PoolState) (newRet : List Nat) : PoolState :=
  let dr' := st.durRetired ++ st.devFailed ++ newRet
  let below := effectiveUsable st.nj dr' [] < 4
  { st with
    durRetired := dr'
    devFailed := []
    mountedRw := if below then false else true
    hasPendingHandle := false
    errRoLatched := if below then true else st.errRoLatched }

def PoolInv (st : PoolState) : Prop :=
  st.nj ≥ 4 ∧
  st.fEffSeq ≤ st.fenceSeq ∧
  (∃ w ∈ st.segs,
      hasLive w = true ∧
      w.lineage = st.winLineage ∧
      w.snapSeq ≥ st.fenceSeq ∧
      subsetList st.fenceRecs w.ackedRecs ∧
      subsetList st.fEffUStore w.uStore ∧
      subsetList st.fEffRPool w.rPool ∧
      (st.fEffHistory = true → w.mediaHistory = true)) ∧
  (∀ s ∈ st.segs, isStarted s = true → s.snapSeq ≥ st.fenceSeq →
      s.lineage = st.winLineage ∧
      subsetList st.fenceRecs s.ackedRecs ∧
      subsetList st.fEffUStore s.uStore ∧
      subsetList st.fEffRPool s.rPool ∧
      (st.fEffHistory = true → s.mediaHistory = true)) ∧
  (st.faultUsed = false → ∀ s ∈ st.segs, hasLive s = true → s.snapSeq ≥ st.fenceSeq → writerLive s) ∧
  (effectiveUsable st.nj st.durRetired st.devFailed < 4 →
      st.mountedRw = false ∧ st.hasPendingHandle = false)

def fullLaneRec : LaneRec := ⟨true, true, true, true, true⟩
def fmtCutLaneRec : LaneRec := ⟨true, true, false, false, false⟩

def applyWriterLive (st : PoolState) (tgtId newSeq : Nat) (newRecs newBad newRet : List Nat) (hist : Bool) : PoolState :=
  let tSeg : SegState := ⟨tgtId, st.winLineage, newSeq, false,
                          newRecs ++ st.fenceRecs, newBad ++ st.fEffUStore,
                          newRet ++ st.fEffRPool, st.fEffHistory || hist, fullLaneRec, fullLaneRec⟩
  { st with
    segs := tSeg :: st.segs.filter (fun s => s.segId != tgtId)
    fenceSeq := newSeq
    fenceRecs := newRecs ++ st.fenceRecs }

def applyMarginalCut (st : PoolState) (tgtId newSeq : Nat) (lA lB : LaneRec) (newRecs : List Nat) : PoolState :=
  let uSeg : SegState := ⟨tgtId, st.winLineage, newSeq, false,
                          newRecs ++ st.fenceRecs, st.fEffUStore, st.fEffRPool,
                          st.fEffHistory, lA, lB⟩
  { st with segs := uSeg :: st.segs.filter (fun s => s.segId != tgtId) }

def applyFmtCut (st : PoolState) (tgtId newLin : Nat) (extraBad extraRet : List Nat) : PoolState :=
  let fmtSeg : SegState := ⟨tgtId, newLin, st.fenceSeq + 1, true, [],
                            extraBad ++ st.fEffUStore, extraRet ++ st.fEffRPool,
                            true, fmtCutLaneRec, fmtCutLaneRec⟩
  { st with segs := fmtSeg :: st.segs.filter (fun s => s.segId != tgtId) }

def applyFmtEff (st : PoolState) (tgtId newLin newSeq : Nat) (extraBad extraRet : List Nat) (hist : Bool) : PoolState :=
  let u' := extraBad ++ st.fEffUStore
  let r' := extraRet ++ st.fEffRPool
  let h' := st.fEffHistory || hist
  let fSeg : SegState := ⟨tgtId, newLin, newSeq, true, [], u', r', h', fullLaneRec, fullLaneRec⟩
  { st with
    segs := fSeg :: st.segs.filter (fun s => s.segId != tgtId)
    winLineage := newLin
    fEffSeq := newSeq
    fEffUStore := u'
    fEffRPool := r'
    fEffHistory := h'
    fenceSeq := newSeq
    fenceRecs := []
    faultUsed := false }

/-- Transitions of AOSEJ2 v2.6 under the per-lineage single-fault budget (NOT reset on same-lineage
    rotations; includes both whole-lane fault and single-copy decay, durable retirement commits into
    `durRetired`, terminal media failures into `devFailed`, and FORMAT cut/resume into `F_eff`). -/
inductive PoolStep : PoolState → PoolState → Prop where
  | step1EraseOutsideP (st : PoolState) (target : Nat)
      (hfloor : effectiveUsable st.nj st.durRetired st.devFailed ≥ 4)
      (hout : inProtectedP st.segs target = false) :
      PoolStep st { st with segs := st.segs.filter (fun s => s.segId != target) }
  | writerLiveSuccessor (st : PoolState) (tgtId newSeq : Nat) (newRecs newBad newRet : List Nat) (hist : Bool)
      (hfloor : effectiveUsable st.nj st.durRetired st.devFailed ≥ 4)
      (hseq : newSeq > st.fenceSeq)
      (hfresh : ∀ s ∈ st.segs, isStarted s = true → s.snapSeq < newSeq) :
      PoolStep st (applyWriterLive st tgtId newSeq newRecs newBad newRet hist)
  | marginalCut (st : PoolState) (tgtId newSeq : Nat) (lA lB : LaneRec) (newRecs : List Nat)
      (hfloor : effectiveUsable st.nj st.durRetired st.devFailed ≥ 4)
      (hseq : newSeq > st.fenceSeq)
      (hnotLive : lA.liveOk = false ∧ lB.liveOk = false)
      (hnoClob : inProtectedP st.segs tgtId = false) :
      PoolStep st (applyMarginalCut st tgtId newSeq lA lB newRecs)
  /-- Cut during FORMAT CONFIRM in a NEW lineage `newLin > st.winLineage` (un-activated; before LIVE).
      Only a subsequent `formatEffectiveFence` (resumed ROTATE in `newLin`) makes `newLin` writer-live. -/
  | formatCutConfirm (st : PoolState) (tgtId newLin : Nat) (extraBad extraRet : List Nat)
      (hfloor : effectiveUsable st.nj st.durRetired st.devFailed ≥ 4)
      (hlin : newLin > st.winLineage)
      (hnoClob : inProtectedP st.segs tgtId = false) :
      PoolStep st (applyFmtCut st tgtId newLin extraBad extraRet)
  /-- Effective FORMAT lineage fence F_eff (direct FORMAT completing LIVE OR first writer-live resumed
      ROTATE descendant in `newLin`), obligatorily carrying prior `U_store`, `R_pool`, and sticky `mediaHistory`. -/
  | formatEffectiveFence (st : PoolState) (tgtId newLin newSeq : Nat) (extraBad extraRet : List Nat) (hist : Bool)
      (hfloor : effectiveUsable st.nj st.durRetired st.devFailed ≥ 4)
      (hnewLin : newLin > st.winLineage)
      (hseq : newSeq > st.fenceSeq)
      (hfresh : ∀ s ∈ st.segs, isStarted s = true → s.snapSeq < newSeq) :
      PoolStep st (applyFmtEff st tgtId newLin newSeq extraBad extraRet hist)
  | step3HygieneErase (st : PoolState) (oldId : Nat)
      (hpruned : ∀ s ∈ st.segs, s.segId = oldId → s.snapSeq < st.fenceSeq) :
      PoolStep st { st with segs := st.segs.filter (fun s => s.segId != oldId) }
  | singleLaneFault (st : PoolState) (sid : Nat) (hitB : Bool)
      (hbudget : st.faultUsed = false) :
      PoolStep st { st with
        segs := st.segs.map (fun s => if s.segId == sid then corruptLane s hitB else s)
        faultUsed := true }
  | singleCopyDecay (st : PoolState) (sid : Nat) (hitB : Bool) (field : Nat)
      (hbudget : st.faultUsed = false) :
      PoolStep st { st with
        segs := st.segs.map (fun s => if s.segId == sid then decayOneCopy s hitB field else s)
        faultUsed := true }
  | marginalVanish (st : PoolState) (sid : Nat)
      (hnotLive : ∀ s ∈ st.segs, s.segId = sid → hasLive s = false) :
      PoolStep st { st with segs := st.segs.filter (fun s => s.segId != sid) }
  | terminalMediaFail (st : PoolState) (badSeg : Nat) :
      PoolStep st (applyTermFail st badSeg)
  | promoteCommitRetired (st : PoolState) (newRet : List Nat) :
      PoolStep st (applyCommitRetired st newRet)
  | fullPRefusal (st : PoolState) :
      PoolStep st { st with mountedRw := false, hasPendingHandle := false, errRoLatched := true }

inductive Reachable (init : PoolState) : PoolState → Prop where
  | refl : Reachable init init
  | step {s1 s2 : PoolState} : Reachable init s1 → PoolStep s1 s2 → Reachable init s2

private theorem subset_refl (a : List Nat) : subsetList a a := fun _ hx => hx
private theorem subset_append_right (a b : List Nat) : subsetList b (a ++ b) :=
  fun _ hx => List.mem_append_right a hx

private theorem pickBest_fold_ge (pred : SegState → Bool) (xs : List SegState) (acc : Option SegState)
    (hacc : ∀ b, acc = some b → pred b = true) :
    (∀ b, xs.foldl (fun a s => if pred s then match a with | none => some s | some cur => if s.snapSeq > cur.snapSeq then some s else some cur else a) acc = some b →
      pred b = true ∧ (b ∈ xs ∨ acc = some b) ∧
      (∀ s ∈ xs, pred s = true → b.snapSeq ≥ s.snapSeq) ∧
      (∀ a0, acc = some a0 → b.snapSeq ≥ a0.snapSeq)) := by
  induction xs generalizing acc with
  | nil =>
    intro b hb; simp only [List.foldl_nil] at hb
    refine ⟨hacc b hb, Or.inr hb, ?_, ?_⟩
    · intro s hs; cases hs
    · intro a0 ha; rw [ha] at hb; cases hb; omega
  | cons x xs ih =>
    intro b hb; simp only [List.foldl_cons] at hb
    by_cases hp : pred x = true
    · simp only [hp, ↓reduceIte] at hb
      cases haccEq : acc with
      | none =>
        rw [haccEq] at hb
        have hstep := ih (some x) (by intro z hz; cases hz; exact hp) b hb
        refine ⟨hstep.1, ?_, ?_, ?_⟩
        · rcases hstep.2.1 with hm | heq
          · exact Or.inl (List.mem_cons_of_mem x hm)
          · cases heq; exact Or.inl List.mem_cons_self
        · intro s hs hps
          rcases List.mem_cons.mp hs with rfl | htail
          · exact hstep.2.2.2 s rfl
          · exact hstep.2.2.1 s htail hps
        · intro a0 ha; cases ha
      | some cur =>
        rw [haccEq] at hb
        by_cases hgt : x.snapSeq > cur.snapSeq
        · simp only [hgt, ↓reduceIte] at hb
          have hstep := ih (some x) (by intro z hz; cases hz; exact hp) b hb
          refine ⟨hstep.1, ?_, ?_, ?_⟩
          · rcases hstep.2.1 with hm | heq
            · exact Or.inl (List.mem_cons_of_mem x hm)
            · cases heq; exact Or.inl List.mem_cons_self
          · intro s hs hps
            rcases List.mem_cons.mp hs with rfl | htail
            · exact hstep.2.2.2 s rfl
            · exact hstep.2.2.1 s htail hps
          · intro a0 ha; cases ha; have := hstep.2.2.2 x rfl; omega
        · simp only [hgt, ↓reduceIte] at hb
          have hstep := ih (some cur) (by intro z hz; cases hz; exact hacc cur haccEq) b hb
          refine ⟨hstep.1, ?_, ?_, ?_⟩
          · rcases hstep.2.1 with hm | heq
            · exact Or.inl (List.mem_cons_of_mem x hm)
            · cases heq; exact Or.inr rfl
          · intro s hs hps
            rcases List.mem_cons.mp hs with rfl | htail
            · have := hstep.2.2.2 cur rfl; omega
            · exact hstep.2.2.1 s htail hps
          · intro a0 ha; cases ha; exact hstep.2.2.2 cur rfl
    · have hpf : pred x = false := by cases hx : pred x <;> simp_all
      simp only [hpf, Bool.false_eq_true, ↓reduceIte] at hb
      have hstep := ih acc hacc b hb
      refine ⟨hstep.1, ?_, ?_, hstep.2.2.2⟩
      · rcases hstep.2.1 with hm | heq
        · exact Or.inl (List.mem_cons_of_mem x hm)
        · exact Or.inr heq
      · intro s hs hps
        rcases List.mem_cons.mp hs with rfl | htail
        · simp [hpf] at hps
        · exact hstep.2.2.1 s htail hps

private theorem pickBest_some_of_mem (pred : SegState → Bool) (xs : List SegState) (w : SegState)
    (hw : w ∈ xs) (hpw : pred w = true) :
    ∃ b, pickBest pred xs = some b ∧ pred b = true ∧ b ∈ xs ∧ b.snapSeq ≥ w.snapSeq := by
  have hne : ∀ (l : List SegState) (acc : Option SegState),
      (acc.isSome = true ∨ ∃ z ∈ l, pred z = true) →
      (l.foldl (fun a s => if pred s then match a with | none => some s | some cur => if s.snapSeq > cur.snapSeq then some s else some cur else a) acc).isSome = true := by
    intro l
    induction l with
    | nil =>
      intro acc h
      rcases h with h1 | ⟨_, hz, _⟩
      · simpa using h1
      · cases hz
    | cons x xs ih =>
      intro acc h; simp only [List.foldl_cons]
      by_cases hx : pred x = true
      · simp only [hx, ↓reduceIte]; apply ih; left
        cases acc with
        | none => rfl
        | some cur => by_cases hgt : x.snapSeq > cur.snapSeq <;> simp [hgt]
      · have hxf : pred x = false := by cases hpx : pred x <;> simp_all
        simp only [hxf, Bool.false_eq_true, ↓reduceIte]; apply ih
        rcases h with h1 | ⟨z, hz, hpz⟩
        · exact Or.inl h1
        · rcases List.mem_cons.mp hz with rfl | htail
          · simp [hxf] at hpz
          · exact Or.inr ⟨z, htail, hpz⟩
  have his := hne xs none (Or.inr ⟨w, hw, hpw⟩)
  cases hpb : pickBest pred xs with
  | none => unfold pickBest at hpb; rw [hpb] at his; simp at his
  | some b =>
    have hf := pickBest_fold_ge pred xs none (by intro _ h; cases h) b hpb
    refine ⟨b, rfl, hf.1, ?_, hf.2.2.1 w hw hpw⟩
    rcases hf.2.1 with hm | hno
    · exact hm
    · cases hno

private theorem hasLive_imp_isStarted (s : SegState) (hl : hasLive s = true) : isStarted s = true := by
  unfold hasLive at hl; simp only [Bool.and_eq_true] at hl; exact hl.1

private theorem hasLive_imp_inP (segs : List SegState) (w : SegState)
    (hw : w ∈ segs) (hl : hasLive w = true) :
    ∃ m ∈ segs, hasLive m = true ∧ m.snapSeq ≥ w.snapSeq ∧ inProtectedP segs m.segId = true := by
  obtain ⟨m, hmEq, hml, hmMem, hmGe⟩ := pickBest_some_of_mem hasLive segs w hw hl
  refine ⟨m, hmMem, hml, hmGe, ?_⟩
  unfold inProtectedP selectM; rw [hmEq]; simp

private theorem corruptLane_started_imp {s : SegState} {hitB : Bool}
    (h : isStarted (corruptLane s hitB) = true) : isStarted s = true := by
  cases hitB <;> simp_all [corruptLane, isStarted]

private theorem decayOneCopy_started_imp {s : SegState} {hitB : Bool} {field : Nat}
    (h : isStarted (decayOneCopy s hitB field) = true) : isStarted s = true := by
  cases hitB <;>
    (match field with
     | 0 | 1 | 2 | 3 | _ + 4 =>
       simp_all [decayOneCopy, isStarted])

private theorem pool_step_preserves_inv {s1 s2 : PoolState} (hi : PoolInv s1) (hs : PoolStep s1 s2) :
    PoolInv s2 := by
  obtain ⟨hnj, hle, ⟨w, hwMem, hwl, hwLin, hwSeq, hwRecs, hwU, hwR, hwH⟩, hall, hliveWl, hfl⟩ := hi
  cases hs with
  | step1EraseOutsideP target _ hout =>
    dsimp only [PoolInv]
    obtain ⟨m, hmMem, hml, hmGe, hmInP⟩ := hasLive_imp_inP s1.segs w hwMem hwl
    have hne : m.segId ≠ target := by intro heq; subst heq; rw [hmInP] at hout; cases hout
    have hms := hall m hmMem (hasLive_imp_isStarted m hml) (by omega)
    refine ⟨hnj, hle, ?_, ?_, ?_, hfl⟩
    · exact ⟨m, List.mem_filter.mpr ⟨hmMem, by simp [hne]⟩, hml, hms.1, by omega, hms.2.1, hms.2.2.1, hms.2.2.2.1, hms.2.2.2.2⟩
    · intro s hsMem hst hsq; exact hall s (List.mem_filter.mp hsMem).1 hst hsq
    · intro hfu s hsMem hsl hsq; exact hliveWl hfu s (List.mem_filter.mp hsMem).1 hsl hsq
  | writerLiveSuccessor tgtId newSeq newRecs newBad newRet hist _ hseq hfresh =>
    dsimp only [PoolInv, applyWriterLive, fullLaneRec]
    refine ⟨hnj, by omega, ?_, ?_, ?_, hfl⟩
    · refine ⟨_, List.mem_cons_self, rfl, rfl, Nat.le_refl _, subset_refl _, subset_append_right _ _, subset_append_right _ _, ?_⟩
      intro hh; simp [hh]
    · intro s hsMem hst hsq
      rcases List.mem_cons.mp hsMem with rfl | htail
      · refine ⟨rfl, subset_refl _, subset_append_right _ _, subset_append_right _ _, ?_⟩
        intro hh; simp [hh]
      · have hlt := hfresh s (List.mem_filter.mp htail).1 hst; omega
    · intro _ s hsMem hsl hsq
      rcases List.mem_cons.mp hsMem with rfl | htail
      · exact ⟨⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩, rfl, rfl⟩
      · have hlt := hfresh s (List.mem_filter.mp htail).1 (hasLive_imp_isStarted s hsl); omega
  | marginalCut tgtId newSeq lA lB newRecs _ _ hnotLive hnoClob =>
    dsimp only [PoolInv, applyMarginalCut]
    obtain ⟨m, hmMem, hml, hmGe, hmInP⟩ := hasLive_imp_inP s1.segs w hwMem hwl
    have hne : m.segId ≠ tgtId := by intro heq; rw [← heq, hmInP] at hnoClob; cases hnoClob
    have hms := hall m hmMem (hasLive_imp_isStarted m hml) (by omega)
    refine ⟨hnj, hle, ?_, ?_, ?_, hfl⟩
    · exact ⟨m, List.mem_cons_of_mem _ (List.mem_filter.mpr ⟨hmMem, by simp [hne]⟩),
             hml, hms.1, by omega, hms.2.1, hms.2.2.1, hms.2.2.2.1, hms.2.2.2.2⟩
    · intro s hsMem hst hsq
      rcases List.mem_cons.mp hsMem with rfl | htail
      · exact ⟨rfl, subset_append_right _ _, subset_refl _, subset_refl _, fun h => h⟩
      · exact hall s (List.mem_filter.mp htail).1 hst hsq
    · intro hfu s hsMem hsl hsq
      rcases List.mem_cons.mp hsMem with rfl | htail
      · simp [hasLive, hnotLive.1, hnotLive.2] at hsl
      · exact hliveWl hfu s (List.mem_filter.mp htail).1 hsl hsq
  | formatCutConfirm tgtId newLin extraBad extraRet _ _ hnoClob =>
    dsimp only [PoolInv, applyFmtCut, fmtCutLaneRec]
    obtain ⟨m, hmMem, hml, hmGe, hmInP⟩ := hasLive_imp_inP s1.segs w hwMem hwl
    have hne : m.segId ≠ tgtId := by intro heq; rw [← heq, hmInP] at hnoClob; cases hnoClob
    have hms := hall m hmMem (hasLive_imp_isStarted m hml) (by omega)
    refine ⟨hnj, hle, ?_, ?_, ?_, hfl⟩
    · exact ⟨m, List.mem_cons_of_mem _ (List.mem_filter.mpr ⟨hmMem, by simp [hne]⟩),
             hml, hms.1, by omega, hms.2.1, hms.2.2.1, hms.2.2.2.1, hms.2.2.2.2⟩
    · intro s hsMem hst hsq
      rcases List.mem_cons.mp hsMem with rfl | htail
      · simp [isStarted] at hst
      · exact hall s (List.mem_filter.mp htail).1 hst hsq
    · intro hfu s hsMem hsl hsq
      rcases List.mem_cons.mp hsMem with rfl | htail
      · simp [hasLive, isStarted] at hsl
      · exact hliveWl hfu s (List.mem_filter.mp htail).1 hsl hsq
  | formatEffectiveFence tgtId newLin newSeq extraBad extraRet hist _ _ hfSeq hfresh =>
    dsimp only [PoolInv, applyFmtEff, fullLaneRec]
    refine ⟨hnj, by omega, ?_, ?_, ?_, hfl⟩
    · exact ⟨_, List.mem_cons_self, rfl, rfl, Nat.le_refl _, subset_refl _, subset_refl _, subset_refl _, fun h => h⟩
    · intro s hsMem hst hsq
      rcases List.mem_cons.mp hsMem with rfl | htail
      · exact ⟨rfl, subset_refl _, subset_refl _, subset_refl _, fun h => h⟩
      · have hlt := hfresh s (List.mem_filter.mp htail).1 hst; omega
    · intro _ s hsMem hsl hsq
      rcases List.mem_cons.mp hsMem with rfl | htail
      · exact ⟨⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩, rfl, rfl⟩
      · have hlt := hfresh s (List.mem_filter.mp htail).1 (hasLive_imp_isStarted s hsl); omega
  | step3HygieneErase oldId hpruned =>
    dsimp only [PoolInv]
    have hne : w.segId ≠ oldId := by intro heq; have hlt := hpruned w hwMem heq; omega
    refine ⟨hnj, hle, ?_, ?_, ?_, hfl⟩
    · exact ⟨w, List.mem_filter.mpr ⟨hwMem, by simp [hne]⟩, hwl, hwLin, hwSeq, hwRecs, hwU, hwR, hwH⟩
    · intro s hsMem hst hsq; exact hall s (List.mem_filter.mp hsMem).1 hst hsq
    · intro hfu s hsMem hsl hsq; exact hliveWl hfu s (List.mem_filter.mp hsMem).1 hsl hsq
  | singleLaneFault sid hitB hbudget =>
    dsimp only [PoolInv]
    refine ⟨hnj, hle, ?_, ?_, (by intro hc; cases hc), hfl⟩
    · by_cases heq : w.segId = sid
      · have hwwl := hliveWl hbudget w hwMem hwl hwSeq
        have hsurv := (EJ1_handshake_and_single_fault_survival w hitB 0 hwwl).1.2.2
        refine ⟨corruptLane w hitB, List.mem_map.mpr ⟨w, hwMem, by simp [heq]⟩, hsurv, ?_, ?_, ?_, ?_, ?_, ?_⟩
        · cases hitB <;> simpa [corruptLane] using hwLin
        · cases hitB <;> simpa [corruptLane] using hwSeq
        · cases hitB <;> simpa [corruptLane] using hwRecs
        · cases hitB <;> simpa [corruptLane] using hwU
        · cases hitB <;> simpa [corruptLane] using hwR
        · cases hitB <;> simpa [corruptLane] using hwH
      · exact ⟨w, List.mem_map.mpr ⟨w, hwMem, by simp [heq]⟩, hwl, hwLin, hwSeq, hwRecs, hwU, hwR, hwH⟩
    · intro s hsMem hst hsq
      rcases List.mem_map.mp hsMem with ⟨s0, hs0Mem, hs0Eq⟩
      by_cases heq : s0.segId = sid
      · simp only [heq, beq_self_eq_true, ↓reduceIte] at hs0Eq; subst hs0Eq
        have hsq0 : s0.snapSeq ≥ s1.fenceSeq := by cases hitB <;> simpa [corruptLane] using hsq
        have hst0 := corruptLane_started_imp hst
        have h0 := hall s0 hs0Mem hst0 hsq0
        cases hitB <;> simpa [corruptLane] using h0
      · have hbf : (s0.segId == sid) = false := beq_false_of_ne heq
        simp only [hbf, Bool.false_eq_true, ↓reduceIte] at hs0Eq; subst hs0Eq
        exact hall s0 hs0Mem hst hsq
  | singleCopyDecay sid hitB field hbudget =>
    dsimp only [PoolInv]
    refine ⟨hnj, hle, ?_, ?_, (by intro hc; cases hc), hfl⟩
    · by_cases heq : w.segId = sid
      · have hwwl := hliveWl hbudget w hwMem hwl hwSeq
        have hsurv := (EJ1_handshake_and_single_fault_survival w hitB field hwwl).2.2.2
        refine ⟨decayOneCopy w hitB field, List.mem_map.mpr ⟨w, hwMem, by simp [heq]⟩, hsurv, ?_, ?_, ?_, ?_, ?_, ?_⟩
        · cases hitB <;> simpa [decayOneCopy] using hwLin
        · cases hitB <;> simpa [decayOneCopy] using hwSeq
        · cases hitB <;> simpa [decayOneCopy] using hwRecs
        · cases hitB <;> simpa [decayOneCopy] using hwU
        · cases hitB <;> simpa [decayOneCopy] using hwR
        · cases hitB <;> simpa [decayOneCopy] using hwH
      · exact ⟨w, List.mem_map.mpr ⟨w, hwMem, by simp [heq]⟩, hwl, hwLin, hwSeq, hwRecs, hwU, hwR, hwH⟩
    · intro s hsMem hst hsq
      rcases List.mem_map.mp hsMem with ⟨s0, hs0Mem, hs0Eq⟩
      by_cases heq : s0.segId = sid
      · simp only [heq, beq_self_eq_true, ↓reduceIte] at hs0Eq; subst hs0Eq
        have hsq0 : s0.snapSeq ≥ s1.fenceSeq := by cases hitB <;> simpa [decayOneCopy] using hsq
        have hst0 := decayOneCopy_started_imp hst
        have h0 := hall s0 hs0Mem hst0 hsq0
        cases hitB <;> simpa [decayOneCopy] using h0
      · have hbf : (s0.segId == sid) = false := beq_false_of_ne heq
        simp only [hbf, Bool.false_eq_true, ↓reduceIte] at hs0Eq; subst hs0Eq
        exact hall s0 hs0Mem hst hsq
  | marginalVanish sid hnotLive =>
    dsimp only [PoolInv]
    have hne : w.segId ≠ sid := by intro heq; have hf := hnotLive w hwMem heq; rw [hwl] at hf; cases hf
    refine ⟨hnj, hle, ?_, ?_, ?_, hfl⟩
    · exact ⟨w, List.mem_filter.mpr ⟨hwMem, by simp [hne]⟩, hwl, hwLin, hwSeq, hwRecs, hwU, hwR, hwH⟩
    · intro s hsMem hst hsq; exact hall s (List.mem_filter.mp hsMem).1 hst hsq
    · intro hfu s hsMem hsl hsq; exact hliveWl hfu s (List.mem_filter.mp hsMem).1 hsl hsq
  | terminalMediaFail badSeg =>
    dsimp only [PoolInv]
    refine ⟨hnj, hle, ⟨w, hwMem, hwl, hwLin, hwSeq, hwRecs, hwU, hwR, hwH⟩, hall, hliveWl, ?_⟩
    intro hlt; simp only [applyTermFail] at hlt ⊢; simp [hlt]
  | promoteCommitRetired newRet =>
    dsimp only [PoolInv]
    refine ⟨hnj, hle, ⟨w, hwMem, hwl, hwLin, hwSeq, hwRecs, hwU, hwR, hwH⟩, hall, hliveWl, ?_⟩
    intro hlt; dsimp only [applyCommitRetired] at hlt ⊢; simp only [hlt, ↓reduceIte, and_self]
  | fullPRefusal =>
    dsimp only [PoolInv]
    refine ⟨hnj, hle, ⟨w, hwMem, hwl, hwLin, hwSeq, hwRecs, hwU, hwR, hwH⟩, hall, hliveWl, ?_⟩
    intro _; exact ⟨rfl, rfl⟩

/-- EJ2: Arbitrary-finite-trace restart-closure and FORMAT fence exclusion under the strict per-lineage
    single-fault budget (NOT reset across same-lineage rotations). For ANY finite trace starting from a
    valid `init`, selection (`selectK`) ALWAYS picks a winner `W` in `st.winLineage` with `W.snapSeq ≥ st.fenceSeq`
    preserving EVERY exact acted-on record ID in `st.fenceRecs`, AND excluding superseded pre-FORMAT lineages
    while preserving EVERY exact bad-block ID in `st.fEffUStore`, retired-segment ID in `st.fEffRPool`,
    and sticky `st.fEffHistory`. -/
theorem EJ2_unbounded_restart_closure_no_rollback (init st : PoolState)
    (hinit : PoolInv init) (hreach : Reachable init st) :
    ∃ win, selectK st.segs = some win ∧
      win.lineage = st.winLineage ∧
      win.snapSeq ≥ st.fenceSeq ∧
      win.snapSeq ≥ st.fEffSeq ∧
      subsetList st.fenceRecs win.ackedRecs ∧
      subsetList st.fEffUStore win.uStore ∧
      subsetList st.fEffRPool win.rPool ∧
      (st.fEffHistory = true → win.mediaHistory = true) := by
  have hinv : PoolInv st := by
    induction hreach with
    | refl => exact hinit
    | step _ hstep ih => exact pool_step_preserves_inv ih hstep
  obtain ⟨_, hle, ⟨w, hwMem, hwl, _, hwSeq, _, _, _, _⟩, hall, _, _⟩ := hinv
  obtain ⟨win, hwinEq, hwinSt, hwinMem, hwinGe⟩ :=
    pickBest_some_of_mem isStarted st.segs w hwMem (hasLive_imp_isStarted w hwl)
  have hgeFence : win.snapSeq ≥ st.fenceSeq := by omega
  have hprops := hall win hwinMem hwinSt hgeFence
  exact ⟨win, hwinEq, hprops.1, hgeFence, by omega, hprops.2.1, hprops.2.2.1, hprops.2.2.2.1, hprops.2.2.2.2⟩

/-- EJ3: Non-vacuous four-segment floor and terminal read-only latch directly over BOTH actual transitions:
    (a) Reachable invariant: whenever `durRetired ++ devFailed` drops `effectiveUsable < 4`, `mountedRw = false`
        and `hasPendingHandle = false`.
    (b) `terminalMediaFail` transition (`applyTermFail`): actually reaches a state via `PoolStep.terminalMediaFail`
        where crossing `< 4` sets `mountedRw = false`, `hasPendingHandle = false`, `errRoLatched = true`, and
        preserves all acknowledged records in `selectK`.
    (c) `promoteCommitRetired` transition (`applyCommitRetired`): durably committing retirements into `durRetired`
        when crossing `< 4` reaches a state via `PoolStep.promoteCommitRetired` with `mountedRw = false`,
        `hasPendingHandle = false`, `errRoLatched = true`, and all acknowledged records preserved. -/
theorem EJ3_four_segment_floor_and_terminal_ro (init st : PoolState)
    (hinit : PoolInv init) (hreach : Reachable init st) :
    (effectiveUsable st.nj st.durRetired st.devFailed < 4 →
      st.mountedRw = false ∧ st.hasPendingHandle = false) ∧
    (∀ badSeg,
      let st' := applyTermFail st badSeg
      Reachable init st' ∧
      (effectiveUsable st'.nj st'.durRetired st'.devFailed < 4 →
        st'.mountedRw = false ∧ st'.hasPendingHandle = false ∧ st'.errRoLatched = true ∧
        ∃ win, selectK st'.segs = some win ∧ subsetList st.fenceRecs win.ackedRecs)) ∧
    (∀ newRet,
      let st' := applyCommitRetired st newRet
      Reachable init st' ∧
      (effectiveUsable st'.nj st'.durRetired st'.devFailed < 4 →
        st'.mountedRw = false ∧ st'.hasPendingHandle = false ∧ st'.errRoLatched = true ∧
        ∃ win, selectK st'.segs = some win ∧ subsetList st.fenceRecs win.ackedRecs)) := by
  have hinv : PoolInv st := by
    induction hreach with
    | refl => exact hinit
    | step _ hstep ih => exact pool_step_preserves_inv ih hstep
  refine ⟨hinv.2.2.2.2.2, ?_, ?_⟩
  · intro badSeg
    have hr' : Reachable init (applyTermFail st badSeg) := Reachable.step hreach (PoolStep.terminalMediaFail st badSeg)
    refine ⟨hr', ?_⟩
    intro hlt
    simp only [applyTermFail] at hlt ⊢
    have hlt' : effectiveUsable st.nj st.durRetired (addUnique st.devFailed badSeg) < 4 := hlt
    have hej2 := EJ2_unbounded_restart_closure_no_rollback init st hinit hreach
    rcases hej2 with ⟨win, hwinEq, _, _, _, hrecs, _, _, _⟩
    exact ⟨by simp [hlt'], by simp [hlt'], by simp [hlt'], win, hwinEq, hrecs⟩
  · intro newRet
    have hr' : Reachable init (applyCommitRetired st newRet) := Reachable.step hreach (PoolStep.promoteCommitRetired st newRet)
    refine ⟨hr', ?_⟩
    intro hlt
    dsimp only [applyCommitRetired] at hlt ⊢
    have hej2 := EJ2_unbounded_restart_closure_no_rollback init st hinit hreach
    rcases hej2 with ⟨win, hwinEq, _, _, _, hrecs, _, _, _⟩
    exact ⟨by simp only [hlt, ↓reduceIte], rfl, by simp only [hlt, ↓reduceIte], win, hwinEq, hrecs⟩

/- ===========================================================================
   Section 3: Recovery-Gated E1, E2 Blank-Cert Monotonicity & Exact Torn-Set Bounds
   =========================================================================== -/

inductive BlkPhysState where
  | fresh | openBlk | pendingErase | bad
  deriving DecidableEq, Repr

structure BlkCertState where
  physState : BlkPhysState
  certFrom : Nat
  unitsPerBlk : Nat
  metaEraseGen : Nat
  hasOpenProg : Bool
  tornCount : Nat
  deriving DecidableEq, Repr

def writeAvailableE1 (b : BlkCertState) : Bool :=
  match b.physState with
  | .fresh => b.certFrom == 0 && b.unitsPerBlk ≥ 1
  | .openBlk => b.certFrom ≥ 1 && b.certFrom ≤ b.unitsPerBlk && b.unitsPerBlk ≥ 1
  | .pendingErase => false
  | .bad => false

def blankCertE2 (b : BlkCertState) (unitIdx : Nat) : Bool :=
  writeAvailableE1 b && decide (b.certFrom ≤ unitIdx ∧ unitIdx < b.unitsPerBlk)

def applyProg (b : BlkCertState) (progEnd : Nat) : Option BlkCertState :=
  if writeAvailableE1 b && !b.hasOpenProg && progEnd > b.certFrom && progEnd ≤ b.unitsPerBlk then
    some { b with physState := .openBlk, certFrom := progEnd, hasOpenProg := true }
  else none

inductive TermKind where | verified | failed deriving DecidableEq, Repr

def applyTerminal (b : BlkCertState) (k : TermKind) : Option BlkCertState :=
  if b.hasOpenProg then
    let tc := match k with | .verified => b.tornCount | .failed => b.tornCount + 1
    some { b with hasOpenProg := false, tornCount := tc }
  else none

def u32Max : Nat := 4294967295

def applyDone (b : BlkCertState) (isMetaBlk : Bool) : Option BlkCertState :=
  if b.physState == .pendingErase && !b.hasOpenProg && (!isMetaBlk || b.metaEraseGen < u32Max) then
    some { b with
      physState := .fresh
      certFrom := 0
      metaEraseGen := if isMetaBlk then b.metaEraseGen + 1 else b.metaEraseGen
      tornCount := 0 }
  else none

/-- EJ4: Recovery-gated E1 & E2 blank-cert monotonicity, single-terminal reservation closure,
    and wrap-free +1 metadata erase_gen advancement on DONE. -/
theorem EJ4_recovery_gated_e1_and_e2_blank_cert (b b' : BlkCertState) (progEnd u : Nat)
    (k1 k2 : TermKind) (isMeta : Bool) :
    (b.physState = .pendingErase ∨ b.physState = .bad → blankCertE2 b u = false) ∧
    (applyProg b progEnd = some b' →
      b'.certFrom = progEnd ∧ b'.certFrom > b.certFrom ∧
      (u < progEnd → blankCertE2 b' u = false)) ∧
    (∀ b1, applyTerminal b k1 = some b1 → applyTerminal b1 k2 = none) ∧
    (applyDone b isMeta = some b' →
      b'.physState = .fresh ∧ b'.certFrom = 0 ∧ b'.tornCount = 0 ∧
      (b.unitsPerBlk ≥ 1 → writeAvailableE1 b' = true) ∧
      (isMeta = true → b.metaEraseGen < u32Max ∧ b'.metaEraseGen = b.metaEraseGen + 1 ∧ b'.metaEraseGen ≤ u32Max)) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hpb; rcases hpb with h1 | h2
    · simp [blankCertE2, writeAvailableE1, h1]
    · simp [blankCertE2, writeAvailableE1, h2]
  · intro hp; unfold applyProg at hp
    split at hp
    · rename_i hcond; cases hp
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hcond
      refine ⟨rfl, hcond.1.2, ?_⟩
      intro hu; simp only [blankCertE2, Bool.and_eq_false_iff, decide_eq_false_iff_not]; right; omega
    · cases hp
  · intro b1 ht; unfold applyTerminal at ht ⊢
    split at ht
    · cases ht; rfl
    · cases ht
  · intro hd; unfold applyDone at hd
    split at hd
    · rename_i hcond; cases hd
      simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true', beq_iff_eq, decide_eq_true_eq] at hcond
      refine ⟨rfl, rfl, rfl, ?_, ?_⟩
      · intro hu; simp [writeAvailableE1, hu]
      · intro hm; rw [hm] at hcond
        rcases hcond.2 with hbot | hlt
        · exact absurd hbot (by decide)
        · exact ⟨hlt, by simp [hm], by simp [hm]; omega⟩
    · cases hd

/-- Torn-extent entry carrying owning logical block ID and unit range ID. -/
structure TornEntry where
  blk : Nat
  extId : Nat
  deriving DecidableEq, Repr

def tornPressureAdmit (nTorn b : Nat) (isPromoOrReclaim : Bool) : Bool :=
  decide (1 ≤ b ∧ b ≤ 5 ∧ nTorn + b ≤ (if isPromoOrReclaim then 64 else 32))

/-- Exact post-recovery torn set: removes ONLY torn entries belonging to `doneBlk`, leaving every other block intact. -/
def clearDoneTornSet (pre : List TornEntry) (doneBlk : Nat) : List TornEntry :=
  pre.filter (fun e => e.blk != doneBlk)

def clearedForBlk (pre : List TornEntry) (doneBlk : Nat) : List TornEntry :=
  pre.filter (fun e => e.blk == doneBlk)

private theorem filter_partition_len (xs : List TornEntry) (blk : Nat) :
    (clearDoneTornSet xs blk).length + (clearedForBlk xs blk).length = xs.length := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    unfold clearDoneTornSet clearedForBlk at ih ⊢
    by_cases h : x.blk = blk
    · simp only [List.filter_cons, h, bne_self_eq_false, beq_self_eq_true, Bool.false_eq_true, ↓reduceIte, List.length_cons]
      omega
    · have hb : (x.blk == blk) = false := beq_false_of_ne h
      have hbn : (x.blk != blk) = true := by simp [bne, hb]
      simp only [List.filter_cons, hb, hbn, Bool.false_eq_true, ↓reduceIte, List.length_cons]
      omega

/-- EJ5: Torn-pressure bounds (<= 32 ordinary, <= 64 promotion/reclaim, k_max = 5) AND exact set-level
    post-recovery torn accounting (only `doneBlk` entries removed, all other blocks preserved, exact count sum). -/
theorem EJ5_torn_pressure_bounds_and_post_recovery_count (pre : List TornEntry) (doneBlk b : Nat) (isPromo : Bool) :
    (tornPressureAdmit pre.length b isPromo = true →
      1 ≤ b ∧ b ≤ 5 ∧
      (isPromo = false → pre.length + b ≤ 32) ∧
      (isPromo = true → pre.length + b ≤ 64)) ∧
    ((clearDoneTornSet pre doneBlk).length + (clearedForBlk pre doneBlk).length = pre.length ∧
     (∀ e, e ∈ clearDoneTornSet pre doneBlk ↔ (e ∈ pre ∧ e.blk ≠ doneBlk))) := by
  constructor
  · intro h; unfold tornPressureAdmit at h; simp only [decide_eq_true_eq] at h
    refine ⟨h.1, h.2.1, ?_, ?_⟩
    · intro hf; rw [hf] at h; simpa using h.2.2
    · intro ht; rw [ht] at h; simpa using h.2.2
  · refine ⟨filter_partition_len pre doneBlk, ?_⟩
    intro e
    simp [clearDoneTornSet, List.mem_filter, bne_iff_ne]

/- ===========================================================================
   Section 4: Two-Phase AOSW1 Promotion, Genesis Disjointness & Physical Wipe
   =========================================================================== -/

inductive FsRow where | row1 | row2 | row3 | row4 deriving DecidableEq, Repr
inductive WriterKind where | noneW | mountedRw | genesisOnly deriving DecidableEq, Repr
inductive FlashCmdOp where | readOp | dataProgramOp | eraseOp | invalidateProgramOp deriving DecidableEq, Repr

structure PromoPhase2Check where
  fsRow : FsRow
  handleValid : Bool
  tokenAttachMatch : Bool
  postEpochMatch : Bool
  notErrRoLatched : Bool
  nvReconciled : Bool
  slotListMatch : Bool
  semanticDigestMatch : Bool
  unaffectedEq : Bool
  logMapEq : Bool
  preTorn : List TornEntry
  doneBlk : Nat
  postTorn : List TornEntry
  preRetired : List Nat
  priorDevFailed : List Nat
  step12Failed : List Nat
  step3Retired : List Nat
  postRetired : List Nat
  postUsable : Nat
  deriving DecidableEq, Repr

def setEq (a b : List Nat) : Bool :=
  a.all (fun x => b.contains x) && b.all (fun x => a.contains x)

def expectedPostRetired (c : PromoPhase2Check) : List Nat :=
  c.preRetired ++ c.priorDevFailed ++ c.step12Failed ++ c.step3Retired

def publishAuthorityOk (c : PromoPhase2Check) : Bool :=
  (c.fsRow == .row2 || c.fsRow == .row3) &&
  c.handleValid && c.tokenAttachMatch && c.postEpochMatch &&
  c.notErrRoLatched && c.nvReconciled &&
  c.slotListMatch && c.semanticDigestMatch && c.unaffectedEq &&
  c.logMapEq && decide (c.postTorn = clearDoneTornSet c.preTorn c.doneBlk) &&
  decide (c.postUsable ≥ 4) &&
  setEq c.postRetired (expectedPostRetired c)

def keyBlockWriteAdmit (w : WriterKind) (op : FlashCmdOp) (touchesKeyBlk : Bool)
    (isProvBlankFresh : Bool) (hasSessionErasePermit : Bool) (hasActiveIntentTarget : Bool) : Bool :=
  if !touchesKeyBlk then
    (w == .mountedRw || w == .genesisOnly)
  else
    match op with
    | .readOp => true
    | .eraseOp => w == .mountedRw
    | .invalidateProgramOp => w == .mountedRw && hasActiveIntentTarget
    | .dataProgramOp =>
      match w with
      | .noneW => false
      | .genesisOnly => isProvBlankFresh
      | .mountedRw => !isProvBlankFresh && hasSessionErasePermit

/-- EJ6: Two-phase AOSW1 promotion enforces complete allowed successor relation (exact postTorn set,
    idempotent postRetired union, logMapEq, unaffectedEq, live token/attach/NV), Row 1/4 admit zero writes,
    and GenesisOnly is strictly disjoint from MountedRw at the common key-block data-PROGRAM boundary
    while op=4 INVALIDATE-PROGRAM binds strictly to active INTENT. -/
theorem EJ6_two_phase_promotion_unaffected_equiv_and_genesis_disjoint (c : PromoPhase2Check)
    (hasPermit hasIntent : Bool) :
    (c.fsRow = .row1 ∨ c.fsRow = .row4 → publishAuthorityOk c = false) ∧
    (publishAuthorityOk c = true →
      (c.fsRow = .row2 ∨ c.fsRow = .row3) ∧
      c.handleValid = true ∧ c.tokenAttachMatch = true ∧ c.postEpochMatch = true ∧
      c.notErrRoLatched = true ∧ c.nvReconciled = true ∧
      c.slotListMatch = true ∧ c.semanticDigestMatch = true ∧ c.unaffectedEq = true ∧
      c.logMapEq = true ∧ c.postTorn = clearDoneTornSet c.preTorn c.doneBlk ∧ c.postUsable ≥ 4 ∧
      (∀ x, c.postRetired.contains x = (expectedPostRetired c).contains x)) ∧
    (keyBlockWriteAdmit .mountedRw .dataProgramOp true true hasPermit hasIntent = false) ∧
    (keyBlockWriteAdmit .mountedRw .dataProgramOp true false false hasIntent = false) ∧
    (keyBlockWriteAdmit .mountedRw .invalidateProgramOp true true hasPermit false = false ∧
     keyBlockWriteAdmit .mountedRw .invalidateProgramOp true true false true = true) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hrow; rcases hrow with h1 | h4
    · simp [publishAuthorityOk, h1]
    · simp [publishAuthorityOk, h4]
  · intro hok
    unfold publishAuthorityOk setEq at hok
    simp only [Bool.and_eq_true, Bool.or_eq_true, beq_iff_eq, decide_eq_true_eq, List.all_eq_true] at hok
    obtain ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨hrow, h1⟩, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩, h8⟩, h9⟩, h10⟩, h11⟩, hsub1, hsub2⟩ := hok
    refine ⟨hrow, h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, ?_⟩
    intro x
    cases hx1 : c.postRetired.contains x <;> cases hx2 : (expectedPostRetired c).contains x
    · rfl
    · have := hsub2 x (List.contains_iff_mem.mp hx2); rw [hx1] at this; cases this
    · have := hsub1 x (List.contains_iff_mem.mp hx1); rw [hx2] at this; cases this
    · rfl
  · simp [keyBlockWriteAdmit]
  · simp [keyBlockWriteAdmit]
  · simp [keyBlockWriteAdmit]

/-- Physical wipe evidence explicitly carrying verified physical erase DONE events `(physBlk, newGen)`. -/
structure WipeEvidence where
  prePhys2 : Nat
  preGen2 : Nat
  postPhys2 : Nat
  postGen2 : Nat
  prePhys3 : Nat
  preGen3 : Nat
  postPhys3 : Nat
  postGen3 : Nat
  eraseDoneLog : List (Nat × Nat)  -- durable physical DONE(physBlk, newGen) completions in same store gen
  sameStoreGen : Bool
  retainsErased : Bool
  historyUnclean : Bool
  readsAllFF : Bool
  deriving DecidableEq, Repr

def physicalWipeCertified (w : WipeEvidence) : Bool :=
  w.sameStoreGen &&
  w.eraseDoneLog.contains (w.prePhys2, w.postGen2) &&
  w.eraseDoneLog.contains (w.prePhys3, w.postGen3) &&
  decide (w.postGen2 > w.preGen2) &&
  decide (w.postGen3 > w.preGen3) &&
  !w.retainsErased && !w.historyUnclean

/-- EJ7: Physical wipe certification non-forgery bound directly to pre-wipe physical block IDs:
    requires durable physical DONE records on BOTH exact pre-wipe physical blocks `(prePhys2, prePhys3)`
    with strict erase_gen advancement, same store generation, !retainsErased, and !historyUnclean.
    Remapping to spare `(postPhys2 ≠ prePhys2)` without erasing `prePhys2`, erased-looking all-0xFF reads,
    or a new journal_uuid NEVER certifies physical wipe. -/
theorem EJ7_physical_wipe_non_forgery (w : WipeEvidence) :
    (physicalWipeCertified w = true →
      w.sameStoreGen = true ∧
      (w.prePhys2, w.postGen2) ∈ w.eraseDoneLog ∧
      (w.prePhys3, w.postGen3) ∈ w.eraseDoneLog ∧
      w.postGen2 > w.preGen2 ∧ w.postGen3 > w.preGen3 ∧
      w.retainsErased = false ∧ w.historyUnclean = false) ∧
    (¬ ((w.prePhys2, w.postGen2) ∈ w.eraseDoneLog) ∨
     ¬ ((w.prePhys3, w.postGen3) ∈ w.eraseDoneLog) ∨
     w.sameStoreGen = false ∨ w.retainsErased = true ∨ w.historyUnclean = true →
      physicalWipeCertified w = false) := by
  constructor
  · intro h; unfold physicalWipeCertified at h
    simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, List.contains_iff_mem] at h
    exact ⟨h.1.1.1.1.1.1, h.1.1.1.1.1.2, h.1.1.1.1.2, h.1.1.1.2, h.1.1.2, h.1.2, h.2⟩
  · intro hbad; unfold physicalWipeCertified
    rcases hbad with h | h | h | h | h
    · have hf : w.eraseDoneLog.contains (w.prePhys2, w.postGen2) = false := by
        cases hc : w.eraseDoneLog.contains (w.prePhys2, w.postGen2)
        · rfl
        · exact absurd (List.contains_iff_mem.mp hc) h
      simp only [hf, Bool.and_false, Bool.false_and]
    · have hf : w.eraseDoneLog.contains (w.prePhys3, w.postGen3) = false := by
        cases hc : w.eraseDoneLog.contains (w.prePhys3, w.postGen3)
        · rfl
        · exact absurd (List.contains_iff_mem.mp hc) h
      simp only [hf, Bool.and_false, Bool.false_and]
    · simp [h]
    · simp [h]
    · simp [h]

/- ===========================================================================
   Section 5: EJ8 -- Constructive Non-Vacuity & Refutation Witnesses
   =========================================================================== -/

private def fullLane : LaneRec := ⟨true, true, true, true, true⟩
private def mkLiveSeg (id lin seq : Nat) (recs u r : List Nat) (hist isFmt : Bool) : SegState :=
  ⟨id, lin, seq, isFmt, recs, u, r, hist, fullLane, fullLane⟩

/-- Mounted writable 4-segment initial pool (`mountedRw = true`, `errRoLatched = false`). -/
private def initPool4 : PoolState :=
  let s0 := mkLiveSeg 0 1 10 [100] [7] [] false false
  ⟨4, [], [], [s0], 1, 10, [7], [], false, 10, [100], false, true, false, false⟩

/-- EJ8: Constructive non-vacuity and refutation witnesses across all major protocol paths:
    1. Reachable normal promotion carrying exact record ID `142` + Step-3 brownout pruning (`|P| = 1`).
    2. Reachable cut-during-CONFIRM FORMAT in NEW lineage 2 -> resumed ROTATE `F_eff` in lineage 2
       preserving carried `U_store` (`7 ∈ uStore`) and sticky `mediaHistory`.
    3. Reachable `applyTermFail` transition from a MOUNTED (`mountedRw = true`) 4-seg pool dropping
       `effectiveUsable` to 3, clearing `mountedRw := false`, and latching `errRoLatched := true`.
    4. Reachable `applyCommitRetired` transition durably committing retirement `[3]` into `durRetired`.
    5. Phase-2 idempotent post-state retired union + exact `postTorn` match accepted, while substituted
       torn set / unexplained extra retirement / `logMapEq = false` refused.
    6. Ordinary key-block write after authorized DONE & op=4 under active INTENT accepted; provisioning-blank FRESH refused.
    7. Remap to spare `(10, 2)` with `readsAllFF = true` (without erasing `prePhys2 = 2`) refused as physical wipe,
       while dual physical DONE `(2, 2)` and `(3, 2)` certifies physical wipe. -/
theorem EJ8_constructive_non_vacuity_and_refutation_witnesses :
    (∃ st1, Reachable initPool4 st1 ∧
      ∃ w, selectK st1.segs = some w ∧ 142 ∈ w.ackedRecs ∧ 100 ∈ w.ackedRecs ∧
      inProtectedP st1.segs 0 = false ∧ inProtectedP st1.segs 1 = true) ∧
    (∃ st2, Reachable initPool4 st2 ∧
      ∃ w, selectK st2.segs = some w ∧ w.lineage = 2 ∧ w.mediaHistory = true ∧ 7 ∈ w.uStore ∧ 9 ∈ w.uStore) ∧
    (∃ st3, Reachable initPool4 st3 ∧
      initPool4.mountedRw = true ∧ st3.mountedRw = false ∧ st3.errRoLatched = true ∧
      effectiveUsable st3.nj st3.durRetired st3.devFailed = 3) ∧
    (∃ st4, Reachable initPool4 st4 ∧
      st4.durRetired = [3] ∧ st4.mountedRw = false ∧ st4.errRoLatched = true) ∧
    (publishAuthorityOk ⟨.row2, true, true, true, true, true, true, true, true, true,
       [⟨4, 1⟩, ⟨5, 2⟩], 4, [⟨5, 2⟩], [2], [2, 0], [], [], [0, 2], 4⟩ = true ∧
     publishAuthorityOk ⟨.row2, true, true, true, true, true, true, true, true, true,
       [⟨4, 1⟩, ⟨5, 2⟩], 4, [⟨6, 9⟩], [2], [2, 0], [], [], [0, 2], 4⟩ = false ∧
     publishAuthorityOk ⟨.row2, true, true, true, true, true, true, true, true, true,
       [⟨4, 1⟩, ⟨5, 2⟩], 4, [⟨5, 2⟩], [2], [2, 0], [], [], [0, 2, 3], 4⟩ = false) ∧
    (keyBlockWriteAdmit .mountedRw .dataProgramOp true false true false = true ∧
     keyBlockWriteAdmit .mountedRw .dataProgramOp true true false false = false ∧
     keyBlockWriteAdmit .mountedRw .invalidateProgramOp true true false true = true ∧
     keyBlockWriteAdmit .genesisOnly .dataProgramOp true true false false = true) ∧
    (physicalWipeCertified ⟨2, 1, 10, 2, 3, 1, 3, 2, [(10, 2), (3, 2)], true, false, false, true⟩ = false ∧
     physicalWipeCertified ⟨2, 1, 2, 2, 3, 1, 3, 2, [(2, 2), (3, 2)], true, false, false, true⟩ = true) := by
  refine ⟨?_, ?_, ?_, ?_, by decide, by decide, by decide⟩
  · -- Witness 1: writerLiveSuccessor carrying [142, 100] + Step-3 hygiene pruning seg 0
    let stA := applyWriterLive initPool4 1 20 [142] [] [] false
    have h1 : PoolStep initPool4 stA :=
      PoolStep.writerLiveSuccessor initPool4 1 20 [142] [] [] false (by decide) (by decide)
        (by
          intro s hs _
          rcases List.mem_cons.mp hs with rfl | hn
          · decide
          · cases hn)
    have h2 := PoolStep.step3HygieneErase stA 0 (by
      intro s hs hid
      rcases List.mem_cons.mp hs with rfl | ht
      · simp at hid
      · rcases List.mem_cons.mp ht with rfl | hn
        · decide
        · cases hn)
    refine ⟨_, Reachable.step (Reachable.step Reachable.refl h1) h2,
            mkLiveSeg 1 1 20 [142, 100] [7] [] false false, rfl, by decide, by decide, rfl, rfl⟩
  · -- Witness 2: cut-during-CONFIRM FORMAT in NEW lineage 2 -> resumed ROTATE F_eff in lineage 2
    let stCut := applyFmtCut initPool4 1 2 [9] []
    have hcut : PoolStep initPool4 stCut :=
      PoolStep.formatCutConfirm initPool4 1 2 [9] [] (by decide) (by decide) (by decide)
    have hf := PoolStep.formatEffectiveFence stCut 2 2 30 [9] [1] true (by decide) (by decide) (by decide)
      (by
        intro s hs hst
        rcases List.mem_cons.mp hs with rfl | ht
        · simp [isStarted, fmtCutLaneRec] at hst
        · rcases List.mem_cons.mp ht with rfl | hn
          · decide
          · cases hn)
    refine ⟨_, Reachable.step (Reachable.step Reachable.refl hcut) hf,
            mkLiveSeg 2 2 30 [] [9, 7] [1] true true, rfl, rfl, rfl, by decide, by decide⟩
  · -- Witness 3: mountedRw=true -> applyTermFail drops usable 4->3, sets mountedRw=false & errRoLatched=true
    have hm := PoolStep.terminalMediaFail initPool4 3
    exact ⟨applyTermFail initPool4 3, Reachable.step Reachable.refl hm, rfl, rfl, rfl, by decide⟩
  · -- Witness 4: mountedRw=true -> applyCommitRetired durably commits [3] into durRetired & latches ERR_RO
    have hc := PoolStep.promoteCommitRetired initPool4 [3]
    exact ⟨applyCommitRetired initPool4 [3], Reachable.step Reachable.refl hc, rfl, rfl, rfl⟩

end OsFsFlashJournalSafety

#print axioms OsFsFlashJournalSafety.EJ1_handshake_and_single_fault_survival
#print axioms OsFsFlashJournalSafety.EJ2_unbounded_restart_closure_no_rollback
#print axioms OsFsFlashJournalSafety.EJ3_four_segment_floor_and_terminal_ro
#print axioms OsFsFlashJournalSafety.EJ4_recovery_gated_e1_and_e2_blank_cert
#print axioms OsFsFlashJournalSafety.EJ5_torn_pressure_bounds_and_post_recovery_count
#print axioms OsFsFlashJournalSafety.EJ6_two_phase_promotion_unaffected_equiv_and_genesis_disjoint
#print axioms OsFsFlashJournalSafety.EJ7_physical_wipe_non_forgery
#print axioms OsFsFlashJournalSafety.EJ8_constructive_non_vacuity_and_refutation_witnesses
