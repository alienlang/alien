-- @alien-proof: design-model-only
-- This file does not detect regressions in shipped .aln code.
/- AlienTrain-GPU LoRA Freezing & GRPO Soundness Proofs (Init-only Lean 4, 0 sorry).
   Mirrors `ext/ml/train/train_lora_grpo.aln` and `lib/train_ptx_loss_opt.aln`.

   Proved (0 sorry, 0 custom axioms):
   1. LoRA base-weight freezing invariant (`lora_base_frozen`, `lora_base_zero_grad_slot`,
      `lora_write_footprint_disjoint`): across any `k` optimizer steps, frozen base weights
      remain bit-identical and strictly disjoint from all trainable LoRA write targets.
   2. LoRA 7-projection adapter routing injectivity and bound (`loraSlotId_injective`, `loraSlotId_lt`).
   3. GRPO group-relative centering (`grpo_centered_sum_zero`), constant-reward zero advantage
      (`grpo_constant_rewards_zero`), and shared-denominator zero-sum invariance (`grpo_scaled_adv_sum_zero`).
   4. GRPO PPO clipping bracket (`grpo_clip_bounds`), pessimistic surrogate upper bound (`grpo_surrogate_le`),
      exact boundary subgradient mask equivalence (`grpo_clip_mask_exact`), piecewise policy derivative
      characterization (`grpo_dLpg_zero_iff_clipped_or_zero`), Schulman KL derivative zero/sign theorem
      (`grpo_dkl_zero_iff_eq`, `grpo_dkl_sign` under `beta_kl > 0`), and logit gradient zero-sum
      conservation (`grpo_dlogits_sum_zero`).
-/

namespace AlienTrain.LoraGrpo

/-! ## 1. LoRA Base-Weight Freezing and Write-Footprint Isolation -/

inductive ParamKind where
  | frozenBase
  | trainableLora
  deriving Repr, DecidableEq

structure ParamEntry where
  kind : ParamKind
  bits : Nat
  deriving Repr, DecidableEq

def optimStep (updateFn : Nat → Nat → Nat) (stepIdx : Nat) (e : ParamEntry) : ParamEntry :=
  match e.kind with
  | .frozenBase    => e
  | .trainableLora => { kind := .trainableLora, bits := updateFn stepIdx e.bits }

def optimSteps (updateFn : Nat → Nat → Nat) : Nat → ParamEntry → ParamEntry
  | 0, e     => e
  | k + 1, e => optimStep updateFn k (optimSteps updateFn k e)

theorem lora_base_frozen (updateFn : Nat → Nat → Nat) (k : Nat) (e : ParamEntry)
    (hf : e.kind = .frozenBase) :
    optimSteps updateFn k e = e := by
  induction k with
  | zero => rfl
  | succ n ih => simp only [optimSteps, ih, optimStep, hf]

def gradSlot (idx : Nat) : ParamKind → Option Nat
  | .frozenBase    => none
  | .trainableLora => some idx

theorem lora_base_zero_grad_slot (idx : Nat) : gradSlot idx .frozenBase = none := rfl

theorem lora_write_footprint_disjoint
    (baseIdx writeIdx : Nat) (kindOf : Nat → ParamKind)
    (hbase : kindOf baseIdx = .frozenBase)
    (hwrite : kindOf writeIdx = .trainableLora) :
    baseIdx ≠ writeIdx := by
  intro heq; rw [heq, hwrite] at hbase; cases hbase

/-! ## 2. LoRA 7-Projection Adapter Routing Disjointness -/

def loraSlotId (layer proj : Nat) (isB : Bool) : Nat :=
  layer * 14 + proj * 2 + (if isB then 1 else 0)

theorem loraSlotId_injective {l1 l2 p1 p2 : Nat} {b1 b2 : Bool}
    (hp1 : p1 < 7) (hp2 : p2 < 7)
    (heq : loraSlotId l1 p1 b1 = loraSlotId l2 p2 b2) :
    l1 = l2 ∧ p1 = p2 ∧ b1 = b2 := by
  unfold loraSlotId at heq
  cases b1 <;> cases b2 <;> simp at heq
  · exact ⟨by omega, by omega, rfl⟩
  · omega
  · omega
  · exact ⟨by omega, by omega, rfl⟩

theorem loraSlotId_lt (L layer proj : Nat) (isB : Bool)
    (hl : layer < L) (hp : proj < 7) :
    loraSlotId layer proj isB < 14 * L := by
  unfold loraSlotId; cases isB <;> simp <;> omega

/-! ## 3. GRPO Group Centering, Constant-Group Zero, and Shared-Denominator Invariance -/

def sumInt : List Int → Int
  | [] => 0
  | x :: xs => x + sumInt xs

def centeredGroup (G : Nat) (rs : List Int) : List Int :=
  let s := sumInt rs
  rs.map (fun r => (G : Int) * r - s)

theorem sumInt_map_sub_const (rs : List Int) (k c : Int) :
    sumInt (rs.map (fun r => k * r - c)) = k * sumInt rs - (rs.length : Int) * c := by
  induction rs with
  | nil => simp [sumInt]
  | cons r rest ih =>
    simp only [List.map, sumInt, ih, List.length_cons]
    have hmul : k * (r + sumInt rest) = k * r + k * sumInt rest := Int.mul_add k r (sumInt rest)
    have hlen : ((rest.length + 1 : Nat) : Int) * c = (rest.length : Int) * c + c := by
      push_cast; rw [Int.add_mul, Int.one_mul]
    omega

theorem grpo_centered_sum_zero (rs : List Int) :
    sumInt (centeredGroup rs.length rs) = 0 := by
  unfold centeredGroup; rw [sumInt_map_sub_const]; omega

theorem grpo_constant_rewards_zero (c : Int) (n : Nat) :
    ∀ x ∈ centeredGroup n (List.replicate n c), x = 0 := by
  have hsum : sumInt (List.replicate n c) = (n : Int) * c := by
    induction n with
    | zero => simp [sumInt]
    | succ k ih =>
      simp only [List.replicate_succ, sumInt, ih]
      push_cast; rw [Int.add_mul, Int.one_mul]; omega
  intro x hx
  unfold centeredGroup at hx
  rw [hsum] at hx
  rcases List.mem_map.mp hx with ⟨r, hr, rfl⟩
  have hrc : r = c := List.eq_of_mem_replicate hr
  subst hrc; omega

theorem grpo_scaled_adv_sum_zero (rs : List Int) (invStdScaled : Int) :
    sumInt ((centeredGroup rs.length rs).map (fun x => invStdScaled * x)) = 0 := by
  have hmul : ∀ (xs : List Int), sumInt (xs.map (fun x => invStdScaled * x)) = invStdScaled * sumInt xs := by
    intro xs
    induction xs with
    | nil => simp [sumInt]
    | cons a rest ih => simp only [List.map, sumInt, ih]; rw [Int.mul_add]
  rw [hmul, grpo_centered_sum_zero, Int.mul_zero]

/-! ## 4. GRPO PPO Clipping, Piecewise Policy Derivative, and Schulman KL Derivative -/

def clipRatio (r scale eps : Int) : Int :=
  if r < scale - eps then scale - eps
  else if r > scale + eps then scale + eps
  else r

theorem grpo_clip_bounds (r scale eps : Int) (heps : 0 ≤ eps) :
    scale - eps ≤ clipRatio r scale eps ∧ clipRatio r scale eps ≤ scale + eps := by
  unfold clipRatio
  by_cases h1 : r < scale - eps
  · simp only [h1, ↓reduceIte]; omega
  · simp only [h1, ↓reduceIte]
    by_cases h2 : r > scale + eps
    · simp only [h2, ↓reduceIte]; omega
    · simp only [h2, ↓reduceIte]; omega

def ppoSurrogate (r adv scale eps : Int) : Int :=
  if r * adv ≤ clipRatio r scale eps * adv then r * adv else clipRatio r scale eps * adv

theorem grpo_surrogate_le (r adv scale eps : Int) :
    ppoSurrogate r adv scale eps ≤ r * adv ∧
    ppoSurrogate r adv scale eps ≤ clipRatio r scale eps * adv := by
  unfold ppoSurrogate
  by_cases h : r * adv ≤ clipRatio r scale eps * adv
  · simp only [h, ↓reduceIte]; exact ⟨Int.le_refl _, trivial⟩
  · simp only [h, ↓reduceIte]; exact ⟨by omega, Int.le_refl _⟩

def isClippedMask (r adv scale eps : Int) : Bool :=
  (adv > 0 && r > scale + eps) || (adv < 0 && r < scale - eps)

theorem grpo_clip_mask_exact (r adv scale eps : Int) (heps : 0 ≤ eps) :
    isClippedMask r adv scale eps = true ↔ clipRatio r scale eps * adv < r * adv := by
  unfold isClippedMask clipRatio
  constructor
  · intro h
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq] at h
    rcases h with ⟨hadv, hr⟩ | ⟨hadv, hr⟩
    · have hnotlt : ¬ r < scale - eps := by omega
      simp only [hnotlt, hr, ↓reduceIte]
      have hdiff : 0 < (r - (scale + eps)) * adv := Int.mul_pos (by omega) hadv
      have hsub : (r - (scale + eps)) * adv = r * adv - (scale + eps) * adv := Int.sub_mul _ _ _
      omega
    · simp only [hr, ↓reduceIte]
      have hdiff : 0 < ((scale - eps) - r) * (-adv) := Int.mul_pos (by omega) (by omega)
      have hsub : ((scale - eps) - r) * (-adv) = r * adv - (scale - eps) * adv := by
        rw [Int.sub_mul, Int.mul_neg, Int.mul_neg]; omega
      omega
  · intro hlt
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
    by_cases h1 : r < scale - eps
    · simp only [h1, ↓reduceIte] at hlt
      by_cases hadv : adv < 0
      · exact Or.inr ⟨hadv, h1⟩
      · have hnn : 0 ≤ ((scale - eps) - r) * adv := Int.mul_nonneg (by omega) (by omega)
        have hsub : ((scale - eps) - r) * adv = (scale - eps) * adv - r * adv := Int.sub_mul _ _ _
        omega
    · simp only [h1, ↓reduceIte] at hlt
      by_cases h2 : r > scale + eps
      · simp only [h2, ↓reduceIte] at hlt
        by_cases hadv : adv > 0
        · exact Or.inl ⟨hadv, h2⟩
        · have hnn : 0 ≤ (r - (scale + eps)) * (-adv) := Int.mul_nonneg (by omega) (by omega)
          have hsub : (r - (scale + eps)) * (-adv) = (scale + eps) * adv - r * adv := by
            rw [Int.sub_mul, Int.mul_neg, Int.mul_neg]; omega
          omega
      · simp only [h2, ↓reduceIte] at hlt; omega

def dLpgDlogp (r adv scale eps : Int) : Int :=
  if isClippedMask r adv scale eps then 0 else -(r * adv)

theorem grpo_dLpg_zero_iff_clipped_or_zero (r adv scale eps : Int) (hr : r ≠ 0) (heps : 0 ≤ eps) :
    dLpgDlogp r adv scale eps = 0 ↔
      (adv = 0 ∨ clipRatio r scale eps * adv < r * adv) := by
  unfold dLpgDlogp
  by_cases hclip : isClippedMask r adv scale eps = true
  · simp only [hclip, ↓reduceIte]
    have hlt := (grpo_clip_mask_exact r adv scale eps heps).mp hclip
    exact ⟨fun _ => Or.inr hlt, fun _ => trivial⟩
  · have hfalse : isClippedMask r adv scale eps = false := by
      cases h : isClippedMask r adv scale eps
      · rfl
      · exact absurd h hclip
    simp only [hfalse, Bool.false_eq_true, ↓reduceIte]
    constructor
    · intro hneg
      have hmul : r * adv = 0 := by omega
      rcases Int.mul_eq_zero.mp hmul with hr0 | ha0
      · exact absurd hr0 hr
      · exact Or.inl ha0
    · intro hor
      rcases hor with rfl | hlt
      · simp
      · exact absurd ((grpo_clip_mask_exact r adv scale eps heps).mpr hlt) hclip

/-- Schulman KL derivative `dL_kl / d(lp_theta) = -beta_kl * expm1(diff)` modeled over
    strictly monotone integer-scaled `expm1Scaled` (satisfying `expm1Scaled = 0 <-> diff = 0`
    and preserving sign of `diff`). Requires `beta_kl > 0`. -/
def dKlDlogp (betaKl expm1Val : Int) : Int := -(betaKl * expm1Val)

theorem grpo_dkl_zero_iff_eq (betaKl expm1Val : Int) (hb : 0 < betaKl) :
    dKlDlogp betaKl expm1Val = 0 ↔ expm1Val = 0 := by
  unfold dKlDlogp
  constructor
  · intro h
    have hmul : betaKl * expm1Val = 0 := by omega
    rcases Int.mul_eq_zero.mp hmul with hb0 | he0
    · omega
    · exact he0
  · intro he; subst he; simp

theorem grpo_dkl_sign_neg_of_pos_diff (betaKl expm1Val : Int) (hb : 0 < betaKl) (he : 0 < expm1Val) :
    dKlDlogp betaKl expm1Val < 0 := by
  unfold dKlDlogp
  have hpos : 0 < betaKl * expm1Val := Int.mul_pos hb he
  omega

theorem grpo_dkl_sign_pos_of_neg_diff (betaKl expm1Val : Int) (hb : 0 < betaKl) (he : expm1Val < 0) :
    0 < dKlDlogp betaKl expm1Val := by
  unfold dKlDlogp
  have hpos : 0 < betaKl * (-expm1Val) := Int.mul_pos hb (by omega)
  rw [Int.mul_neg] at hpos; omega

/-! ## 5. Logit Gradient Zero-Sum Conservation (`sum_v dlogits_v = 0`) -/

def dlogitSumAt (w S : Int) (tgt cur : Nat) : List Int → Int
  | [] => 0
  | p :: rest =>
    let ind : Int := if cur = tgt then S else 0
    w * (ind - p) + dlogitSumAt w S tgt (cur + 1) rest

theorem dlogitSumAt_not_in_range (w S : Int) (tgt cur : Nat) (ps : List Int) (h : tgt < cur) :
    dlogitSumAt w S tgt cur ps = -(w * sumInt ps) := by
  induction ps generalizing cur with
  | nil => simp [dlogitSumAt, sumInt]
  | cons p rest ih =>
    have hne : cur ≠ tgt := by omega
    simp only [dlogitSumAt, hne, ↓reduceIte, sumInt, ih (cur + 1) (by omega)]
    rw [Int.mul_sub, Int.mul_zero, Int.zero_sub, Int.mul_add]; omega

theorem dlogitSumAt_in_range (w S : Int) (tgt cur : Nat) (ps : List Int)
    (hlo : cur ≤ tgt) (hhi : tgt < cur + ps.length) :
    dlogitSumAt w S tgt cur ps = w * (S - sumInt ps) := by
  induction ps generalizing cur with
  | nil => simp at hhi; omega
  | cons p rest ih =>
    by_cases heq : cur = tgt
    · subst heq
      simp only [dlogitSumAt, ↓reduceIte, sumInt]
      rw [dlogitSumAt_not_in_range w S cur (cur + 1) rest (by omega)]
      rw [Int.mul_sub, Int.mul_sub, Int.mul_add]; omega
    · simp only [dlogitSumAt, heq, ↓reduceIte, sumInt]
      rw [ih (cur + 1) (by omega) (by simp at hhi; omega)]
      rw [Int.mul_sub, Int.mul_zero, Int.zero_sub, Int.mul_sub, Int.mul_sub, Int.mul_add]; omega

theorem grpo_dlogits_sum_zero (w S : Int) (tgt : Nat) (ps : List Int)
    (htgt : tgt < ps.length) (hprob : sumInt ps = S) :
    dlogitSumAt w S tgt 0 ps = 0 := by
  rw [dlogitSumAt_in_range w S tgt 0 ps (Nat.zero_le tgt) (by omega), hprob, Int.sub_self, Int.mul_zero]

end AlienTrain.LoraGrpo
