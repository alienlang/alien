-- @alien-proof: design-model-only
-- This file does not detect regressions in shipped .aln code.
/-
  AlienDW-GPU Formal Verification: Static Arena Manifest & Region Disjointness
  Pure Lean 4 (Init-only, 0 sorry, 0 native_decide, -DwarningAsError=true).
-/
namespace AlienDwGpu.Arena

def alignUp (x a : Nat) : Nat :=
  if a == 0 then x else ((x + a - 1) / a) * a

def alignUp256 (x : Nat) : Nat :=
  ((x + 255) / 256) * 256

def nextPow2Aux : Nat → Nat → Nat → Nat
  | 0, _, p => p
  | fuel + 1, x, p => if p ≥ x then p else nextPow2Aux fuel x (p * 2)

def nextPow2 (x : Nat) : Nat :=
  if x ≤ 1 then 1 else nextPow2Aux 64 x 1

def maxN (a b : Nat) : Nat := if a ≥ b then a else b

def DW_PLAN_MAX_CTAS : Nat := 512
def DW_PLAN_MAX_GRAPH_CTAS : Nat := 512
def DW_PLAN_MAX_DENSE_SMEM : Nat := 212992
def DW_PLAN_AGG_ENTRY_BYTES : Nat := 224
def DW_PLAN_Q1_CTA_BYTES : Nat := 384
def DW_PLAN_Q9_CTA_BYTES : Nat := 2800
def DW_PLAN_FILTER_TILE : Nat := 4096
def DW_PLAN_SORT_TILE_MIN : Nat := 4096
def DW_PLAN_IVF_COARSE_SPLIT_N : Nat := 8
def DW_PLAN_IVF_MAX_TRAIN_N : Nat := 262144
def DW_PLAN_CTRL_BYTES : Nat := 2048

def dtypeBytes (dt : Nat) : Nat :=
  match dt with
  | 9 | 10 | 11 => 1
  | 7 | 8 => 2
  | 1 | 2 | 5 => 4
  | 3 | 4 | 6 => 8
  | _ => 0

structure Region where
  off : Nat
  sz : Nat
  deriving Repr, DecidableEq

def disjoint (r1 r2 : Region) : Prop :=
  r1.off + r1.sz ≤ r2.off ∨ r2.off + r2.sz ≤ r1.off

def withinSlab (r : Region) (total : Nat) : Prop :=
  r.off + r.sz ≤ total

structure DwCfg where
  maxColSlots : Nat
  maxRowsPerSlot : Nat
  maxColElemBytes : Nat
  maxHashTables : Nat
  maxHashPartitions : Nat
  maxHashKeyBytes : Nat
  maxGroups : Nat
  maxVecN : Nat
  maxVecD : Nat
  vecDtype : Nat
  maxQueries : Nat
  maxK : Nat
  maxR : Nat
  maxNlist : Nat
  maxMSub : Nat
  maxGraphDeg : Nat
  maxUpperLevels : Nat
  maxUpperNodes : Nat
  maxUpperEdges : Nat
  maxGraphVisitedCap : Nat
  maxItopk : Nat
  maxSearchWidth : Nat
  rerankFp32Enabled : Nat
  ivfpqBuildEnabled : Nat
  maxBuildRows : List Nat
  deriving Repr

structure DwPlan where
  offR0 : Nat
  szR0 : Nat
  offR1 : Nat
  szR1 : Nat
  offR2 : Nat
  szR2 : Nat
  offR3 : Nat
  szR3 : Nat
  offR4 : Nat
  szR4 : Nat
  slotDataBytes : Nat
  slotValidBytes : Nat
  szFilterWork : Nat
  szSortWork : Nat
  szJoinWork : Nat
  szAggWork : Nat
  szTpchWork : Nat
  szVecWork : Nat
  totalSlabBytes : Nat
  deriving Repr, DecidableEq

def addAl (acc elems eb : Nat) : Nat :=
  acc + alignUp256 (elems * eb)

def computeR1Aux (kb P : Nat) : List Nat → Nat → Nat → Nat × Nat
  | [], sz, mb => (sz, mb)
  | b :: rest, sz, mb =>
    let mb' := maxN mb b
    if b == 0 then
      computeR1Aux kb P rest sz mb'
    else
      let slots := 4 * b + 17 * P
      let szT := alignUp256 (slots * kb) + 2 * alignUp256 (slots * 4) +
                 alignUp256 (b * 4) + 2 * alignUp256 ((P + 1) * 4)
      computeR1Aux kb P rest (sz + szT) mb'

def computeR2 (c : DwCfg) : Nat :=
  if c.vecDtype == 0 then 0
  else
    let eb := dtypeBytes c.vecDtype
    if eb == 0 then 0
    else
      let dPad := alignUp c.maxVecD (16 / eb)
      let dF32 := alignUp c.maxVecD 4
      let sQ :=
        if c.maxQueries > 0 && c.maxK > 0 then
          alignUp256 (c.maxQueries * dPad * eb) +
          (if c.rerankFp32Enabled != 0 then alignUp256 (c.maxQueries * dF32 * 4) else 0) +
          2 * alignUp256 (c.maxQueries * 4) + alignUp256 (c.maxQueries * 8) +
          2 * alignUp256 (c.maxQueries * c.maxK * 4)
        else 0
      let sB :=
        if c.maxVecN > 0 then
          alignUp256 (c.maxVecN * dPad * eb) +
          (if c.rerankFp32Enabled != 0 then alignUp256 (c.maxVecN * dF32 * 4) else 0) +
          2 * alignUp256 (c.maxVecN * 4) + alignUp256 (c.maxVecN * 8)
        else 0
      let sI :=
        if c.maxNlist > 0 then
          let nIvf := c.maxVecN + 31 * c.maxNlist
          alignUp256 (c.maxNlist * dF32 * 4) + alignUp256 (256 * c.maxVecD * 4) +
          alignUp256 ((c.maxNlist + 1) * 4) + alignUp256 (c.maxNlist * 4) +
          alignUp256 (nIvf * c.maxMSub) + alignUp256 (nIvf * 4)
        else 0
      let sG :=
        if c.maxGraphDeg > 0 && c.maxVecN > 0 then
          let baseG := alignUp256 (c.maxVecN * c.maxGraphDeg * 4)
          let upG :=
            if c.maxUpperNodes > 0 then
              alignUp256 ((c.maxUpperLevels + 1) * 4) +
              alignUp256 ((c.maxUpperNodes + 1) * 4) +
              alignUp256 (c.maxUpperEdges * 4) +
              2 * alignUp256 (c.maxUpperNodes * 4)
            else 0
          baseG + upG
        else 0
      sQ + sB + sI + sG

def computeVecWork (c : DwCfg) : Nat :=
  if c.vecDtype == 0 then 0
  else
    let dF32 := alignUp c.maxVecD 4
    let rEx := if c.rerankFp32Enabled != 0 then c.maxR else c.maxK
    let szEx :=
      if c.maxQueries > 0 && rEx > 0 then
        alignUp256 (c.maxQueries * 64 * rEx * 8) + alignUp256 (c.maxQueries * rEx * 8)
      else 0
    let bitB := ((c.maxVecN + 31) / 32) * 4 + 64
    let szIvfImp := if c.maxNlist > 0 then alignUp256 bitB else 0
    let szIvfQ :=
      if c.maxNlist > 0 && c.maxQueries > 0 then
        let q256 := c.maxQueries * 256
        let sBase := alignUp256 (q256 * 8)
        let sC := alignUp256 (q256 * DW_PLAN_IVF_COARSE_SPLIT_N * 8)
        let s24 :=
          alignUp256 (q256 * 12) + alignUp256 ((c.maxNlist + 1) * 4) +
          alignUp256 (q256 * c.maxR * 8) + alignUp256 (c.maxQueries * c.maxR * 8) +
          alignUp256 (DW_PLAN_MAX_CTAS * 256 * c.maxMSub * 4) +
          alignUp256 bitB
        sBase + maxN sC s24
      else 0
    let szIvf := maxN szIvfImp szIvfQ
    let szBld :=
      if c.ivfpqBuildEnabled != 0 && c.maxNlist > 0 then
        let nl256 := maxN c.maxNlist 256
        let pa :=
          alignUp256 (DW_PLAN_IVF_MAX_TRAIN_N * dF32 * 4) +
          alignUp256 (DW_PLAN_IVF_MAX_TRAIN_N * 4) +
          alignUp256 (nl256 * dF32 * 4) + alignUp256 (nl256 * 4)
        let pcd := alignUp256 (c.maxVecN * 4) + alignUp256 ((c.maxNlist + 1) * 4)
        maxN pa pcd
      else 0
    let szGr :=
      if c.maxGraphDeg > 0 then
        let cand := c.maxItopk + c.maxSearchWidth * c.maxGraphDeg
        alignUp256 (DW_PLAN_MAX_GRAPH_CTAS * c.maxGraphVisitedCap * 8) +
        alignUp256 (DW_PLAN_MAX_GRAPH_CTAS * cand * 8) +
        alignUp256 (DW_PLAN_MAX_GRAPH_CTAS * c.maxItopk * 8)
      else 0
    maxN (maxN szEx szIvf) (maxN szBld szGr)

def computePlan (c : DwCfg) : DwPlan :=
  let mr := c.maxRowsPerSlot
  let slotData := alignUp256 (mr * c.maxColElemBytes + 64)
  let slotValid := alignUp256 (((mr + 31) / 32) * 4 + 64)
  let szR0 := c.maxColSlots * (slotData + slotValid)
  let (szR1, mb) := computeR1Aux c.maxHashKeyBytes c.maxHashPartitions
                      (c.maxBuildRows.take c.maxHashTables) 0 0
  let szR2 := computeR2 c
  let szR3 := DW_PLAN_CTRL_BYTES
  let ft := (mr + DW_PLAN_FILTER_TILE - 1) / DW_PLAN_FILTER_TILE
  let st := (mr + DW_PLAN_SORT_TILE_MIN - 1) / DW_PLAN_SORT_TILE_MIN
  let szF := alignUp256 ((ft + 1) * 4) + 2 * alignUp256 ((ft + 1) * 8)
  let szLb8 := alignUp256 (st * 256 * 4) + 2 * alignUp256 (st * 256 * 8)
  let szH11 := alignUp256 (st * 2048 * 4)
  let szS := 5 * alignUp256 (mr * 8) + alignUp256 (8 * 2048 * 8) + maxN szLb8 szH11
  let szJ := alignUp256 (mb * 16) + alignUp256 (mr * 16) + alignUp256 (mr * 4) +
             szF + maxN szS (alignUp256 (mr * 8))
  let sA1 := alignUp256 (DW_PLAN_MAX_CTAS * DW_PLAN_MAX_DENSE_SMEM)
  let gCap := nextPow2 (maxN 16 (2 * c.maxGroups))
  let sA2 := alignUp256 ((gCap + 1) * DW_PLAN_AGG_ENTRY_BYTES) +
             alignUp256 (mr * 16) + alignUp256 ((c.maxHashPartitions + 1) * 4) + szS
  let szA := maxN sA1 sA2
  let sQ1 := alignUp256 (DW_PLAN_MAX_CTAS * DW_PLAN_Q1_CTA_BYTES)
  let sQ9 := alignUp256 (DW_PLAN_MAX_CTAS * DW_PLAN_Q9_CTA_BYTES)
  let sQd := alignUp256 (mr * 4) + alignUp256 (mr * 8) + szS
  let sCb := alignUp256 (1024 * 16) + szA
  let szT := maxN (maxN sQ1 sQ9) (maxN sQd sCb)
  let szV := computeVecWork c
  let szR4 := maxN (maxN (maxN szF szS) (maxN szJ szA)) (maxN szT szV)
  let offR0 := 0
  let offR1 := offR0 + szR0
  let offR2 := offR1 + szR1
  let offR3 := offR2 + szR2
  let offR4 := offR3 + szR3
  let total := offR4 + szR4
  { offR0, szR0, offR1, szR1, offR2, szR2, offR3, szR3, offR4, szR4,
    slotDataBytes := slotData, slotValidBytes := slotValid,
    szFilterWork := szF, szSortWork := szS, szJoinWork := szJ,
    szAggWork := szA, szTpchWork := szT, szVecWork := szV,
    totalSlabBytes := total }

theorem alignUp256_aligned (x : Nat) : alignUp256 x % 256 = 0 := by
  unfold alignUp256
  omega

theorem alignUp256_ge (x : Nat) : x ≤ alignUp256 x := by
  unfold alignUp256
  omega

theorem alignUp256_mono (a b : Nat) (h : a ≤ b) : alignUp256 a ≤ alignUp256 b := by
  unfold alignUp256
  omega

theorem carveRegions_disjoint (c : DwCfg) :
    let p := computePlan c
    let r0 : Region := ⟨p.offR0, p.szR0⟩
    let r1 : Region := ⟨p.offR1, p.szR1⟩
    let r2 : Region := ⟨p.offR2, p.szR2⟩
    let r3 : Region := ⟨p.offR3, p.szR3⟩
    let r4 : Region := ⟨p.offR4, p.szR4⟩
    disjoint r0 r1 ∧ disjoint r0 r2 ∧ disjoint r0 r3 ∧ disjoint r0 r4 ∧
    disjoint r1 r2 ∧ disjoint r1 r3 ∧ disjoint r1 r4 ∧
    disjoint r2 r3 ∧ disjoint r2 r4 ∧ disjoint r3 r4 ∧
    withinSlab r0 p.totalSlabBytes ∧ withinSlab r1 p.totalSlabBytes ∧
    withinSlab r2 p.totalSlabBytes ∧ withinSlab r3 p.totalSlabBytes ∧
    withinSlab r4 p.totalSlabBytes := by
  dsimp [computePlan, disjoint, withinSlab]
  omega

theorem arena_u64_no_overflow (total budget : Nat)
    (h1 : total ≤ budget) (h2 : budget < 2 ^ 64) : total < 2 ^ 64 := by
  omega

theorem cta_slice_in_bounds (cta gridDim stride carved : Nat)
    (hCta : cta < gridDim) (hGrid : gridDim ≤ DW_PLAN_MAX_CTAS)
    (hFit : DW_PLAN_MAX_CTAS * stride ≤ carved) :
    (cta + 1) * stride ≤ carved := by
  have h1 : cta + 1 ≤ DW_PLAN_MAX_CTAS := by omega
  have h2 : (cta + 1) * stride ≤ DW_PLAN_MAX_CTAS * stride := Nat.mul_le_mul_right stride h1
  omega

theorem r0_slots_disjoint (i j slotBytes : Nat) (hne : i ≠ j) :
    disjoint ⟨i * slotBytes, slotBytes⟩ ⟨j * slotBytes, slotBytes⟩ := by
  unfold disjoint
  rcases Nat.lt_or_gt_of_ne hne with hlt | hgt
  · left
    have h1 : i + 1 ≤ j := hlt
    have h2 : (i + 1) * slotBytes ≤ j * slotBytes := Nat.mul_le_mul_right slotBytes h1
    rw [Nat.add_mul, Nat.one_mul] at h2
    exact h2
  · right
    have h1 : j + 1 ≤ i := hgt
    have h2 : (j + 1) * slotBytes ≤ i * slotBytes := Nat.mul_le_mul_right slotBytes h1
    rw [Nat.add_mul, Nat.one_mul] at h2
    exact h2

theorem maxN_ge_left (a b : Nat) : a ≤ maxN a b := by
  unfold maxN; split <;> omega

theorem maxN_ge_right (a b : Nat) : b ≤ maxN a b := by
  unfold maxN; split <;> omega

theorem r4_work_covers_all (c : DwCfg) :
    let p := computePlan c
    p.szFilterWork ≤ p.szR4 ∧ p.szSortWork ≤ p.szR4 ∧
    p.szJoinWork ≤ p.szR4 ∧ p.szAggWork ≤ p.szR4 ∧
    p.szTpchWork ≤ p.szR4 ∧ p.szVecWork ≤ p.szR4 := by
  dsimp only [computePlan]
  have h1 := maxN_ge_left
  have h2 := maxN_ge_right
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · exact Nat.le_trans (h1 _ _) (Nat.le_trans (h1 _ _) (h1 _ _))
  · exact Nat.le_trans (h2 _ _) (Nat.le_trans (h1 _ _) (h1 _ _))
  · exact Nat.le_trans (h1 _ _) (Nat.le_trans (h2 _ _) (h1 _ _))
  · exact Nat.le_trans (h2 _ _) (Nat.le_trans (h2 _ _) (h1 _ _))
  · exact Nat.le_trans (h1 _ _) (h2 _ _)
  · exact Nat.le_trans (h2 _ _) (h2 _ _)

end AlienDwGpu.Arena
