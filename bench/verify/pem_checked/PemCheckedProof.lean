-- @alien-proof: extracted
/-
  PemCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/pem_checked.aln` (RFC 7468 Strict PEM Validator, Non-Malleable
  Standard Base64 Decoder & Canonical 64-Col Encoder), extracted mechanically into
  `PemCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import PemCheckedExtracted

namespace PemCheckedProof
open AlienPrelude PemCheckedExtracted
section Universal
variable [AValModel]
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Universal Base64, Flags, Undersized-Meta & Overwrite Independence -/

private theorem i64Len_set (xs : List Int) (i v : Int) :
    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem i64Len_make (n v : Int) (hn : 0 ≤ n) :
    aI64VecLenTyped (aI64VecMakeTyped n v) = n := by
  unfold aI64VecLenTyped aI64VecMakeTyped
  simp only [show ¬ (n < 0) by omega, ↓reduceIte, List.length_replicate, Int.ofNat_eq_natCast]; omega

private theorem i64Ref_make (n v i : Int) (hn : 0 ≤ n) (hi0 : 0 ≤ i) (hi1 : i < n) :
    aI64VecRefTyped (aI64VecMakeTyped n v) i = v := by
  unfold aI64VecRefTyped aI64VecMakeTyped
  have hlt : i.toNat < n.toNat := by omega
  simp only [show ¬ (n < 0) by omega, show ¬ (i < 0) by omega, ↓reduceIte,
             List.getElem?_replicate, hlt, ↓reduceIte, Option.getD_some]

private theorem i64Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 ≤ i)
    (hi1 : i < aI64VecLenTyped xs) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) i = v := by
  rw [show aI64VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aI64VecRefTyped aI64VecSetTyped; have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]

private theorem i64Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 ≤ i) (hj0 : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) j = aI64VecRefTyped xs j := by
  unfold aI64VecRefTyped aI64VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem put_i64_len (mt : List Int) (i v : Int) :
    aI64VecLenTyped (pem_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold pem_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_eq (mt : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped mt) :
    pem_checked_put_i64_typed mt i v = aI64VecSetTyped mt i v := by
  unfold pem_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (pem_checked_put_i64_typed mt i v) i = v := by
  rw [put_i64_eq mt i v h0 h1]; exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (pem_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold pem_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (pem_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold pem_checked_meta_write_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_fail_len (mt : List Int) (err : Int) :
    aI64VecLenTyped (pem_checked_meta_fail_typed mt err) = aI64VecLenTyped mt := by
  unfold pem_checked_meta_fail_typed
  exact meta_write_len mt err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) (i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (pem_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold pem_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_write_rc (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    pem_checked_pem_meta_rc_typed (pem_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 := by
  unfold pem_checked_pem_meta_rc_typed pem_checked_get_i64_typed
  rw [meta_write_len]
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
  simpa using meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)

private theorem meta_fail_rc (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt) (err : Int) :
    pem_checked_pem_meta_rc_typed (pem_checked_meta_fail_typed mt err) = err := by
  unfold pem_checked_meta_fail_typed
  exact meta_write_rc mt hm err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)

private theorem meta_write_indep (mt1 mt2 : List Int)
    (hm1 : 10 ≤ aI64VecLenTyped mt1) (hm2 : 10 ≤ aI64VecLenTyped mt2)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (pem_checked_meta_write_typed mt1 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    aI64VecRefTyped (pem_checked_meta_write_typed mt2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i := by
  rw [meta_write_ref mt1 hm1 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i hi0 hi1,
      meta_write_ref mt2 hm2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i hi0 hi1]

private theorem meta_fail_indep (mt1 mt2 : List Int)
    (hm1 : 10 ≤ aI64VecLenTyped mt1) (hm2 : 10 ≤ aI64VecLenTyped mt2)
    (err i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (pem_checked_meta_fail_typed mt1 err) i =
    aI64VecRefTyped (pem_checked_meta_fail_typed mt2 err) i := by
  unfold pem_checked_meta_fail_typed
  exact meta_write_indep mt1 mt2 hm1 hm2 err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) i hi0 hi1


/-! ### AVal-Level Meta & Body-Scan Helpers (Mechanical `AVal` Extraction) -/

private theorem aTruth_aBool_true : aTruth (aBool true) = true := rfl
private theorem aTruth_aBool_false : aTruth (aBool false) = false := rfl
private theorem aGuardTy_true (x v : AVal) : aGuardTy true x v = v := rfl
private theorem aIsU8Vec_u8vec (xs : List Int) : aIsU8Vec (AVal.u8vec xs) = true := rfl
private theorem aIsI64Vec_i64vec (xs : List Int) : aIsI64Vec (AVal.i64vec xs) = true := rfl

private theorem put_i64_av_eq (mt : List Int) (i v : Int)
    (hi : aIn61 (AVal.int i) = true) (hv : aIn61 (AVal.int v) = true)
    (h0 : 0 ≤ i) (h1 : i < (mt.length : Int)) :
    pem_checked_put_i64 (AVal.i64vec mt) (AVal.int i) (AVal.int v) =
      AVal.i64vec (mt.set i.toNat v) := by
  have h1' : ¬ (i ≥ Int.ofNat mt.length) := by rw [Int.ofNat_eq_natCast]; omega
  unfold pem_checked_put_i64
  simp only [aIsI64Vec, hi, hv, aGuardTy, aGuard, aI64VecLen, aGe, aLt,
             show (i ≥ 0) = true by simp; omega,
             show (i < (mt.length : Int)) = true by simp; omega,
             decide_true, aTruth_aBool_true, ↓reduceIte,
             aI64VecSet, show ¬ (i < 0) by omega, h1', decide_false, Bool.or_self, Bool.false_eq_true]

private theorem meta_write_av_eq (mt : List Int) (hm : 10 ≤ mt.length)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int)
    (h0 : aIn61 (AVal.int s0) = true) (h1 : aIn61 (AVal.int s1) = true)
    (h2 : aIn61 (AVal.int s2) = true) (h3 : aIn61 (AVal.int s3) = true)
    (h4 : aIn61 (AVal.int s4) = true) (h5 : aIn61 (AVal.int s5) = true)
    (h6 : aIn61 (AVal.int s6) = true) (h7 : aIn61 (AVal.int s7) = true)
    (h8 : aIn61 (AVal.int s8) = true) (h9 : aIn61 (AVal.int s9) = true) :
    ∃ mt', pem_checked_meta_write (AVal.i64vec mt) (AVal.int s0) (AVal.int s1) (AVal.int s2)
        (AVal.int s3) (AVal.int s4) (AVal.int s5) (AVal.int s6) (AVal.int s7) (AVal.int s8) (AVal.int s9) =
      AVal.i64vec mt' ∧
      mt'.length = mt.length ∧
      (∀ i : Int, 0 ≤ i → i < 10 →
        aI64VecRef (AVal.i64vec mt') (AVal.int i) =
        AVal.int (if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
                  else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
                  else if i = 8 then s8 else s9)) := by
  have hk : ∀ k : Int, 0 ≤ k → k < 10 → aIn61 (AVal.int k) = true := by
    intro k hk0 hk1; simp only [aIn61, decide_eq_true_eq]; omega
  unfold pem_checked_meta_write
  simp only [aIsI64Vec, h0, h1, h2, h3, h4, h5, h6, h7, h8, h9, aGuardTy, aGuard,
             aI64VecLen, aLt, show ¬ ((mt.length : Int) < 10) by omega,
             decide_false, aTruth_aBool_false, ↓reduceIte]
  rw [put_i64_av_eq mt 0 s0 (hk 0 (by omega) (by omega)) h0 (by omega) (by omega)]
  rw [put_i64_av_eq _ 1 s1 (hk 1 (by omega) (by omega)) h1 (by omega) (by simp; omega)]
  rw [put_i64_av_eq _ 2 s2 (hk 2 (by omega) (by omega)) h2 (by omega) (by simp; omega)]
  rw [put_i64_av_eq _ 3 s3 (hk 3 (by omega) (by omega)) h3 (by omega) (by simp; omega)]
  rw [put_i64_av_eq _ 4 s4 (hk 4 (by omega) (by omega)) h4 (by omega) (by simp; omega)]
  rw [put_i64_av_eq _ 5 s5 (hk 5 (by omega) (by omega)) h5 (by omega) (by simp; omega)]
  rw [put_i64_av_eq _ 6 s6 (hk 6 (by omega) (by omega)) h6 (by omega) (by simp; omega)]
  rw [put_i64_av_eq _ 7 s7 (hk 7 (by omega) (by omega)) h7 (by omega) (by simp; omega)]
  rw [put_i64_av_eq _ 8 s8 (hk 8 (by omega) (by omega)) h8 (by omega) (by simp; omega)]
  rw [put_i64_av_eq _ 9 s9 (hk 9 (by omega) (by omega)) h9 (by omega) (by simp; omega)]
  refine ⟨_, rfl, by simp, ?_⟩
  intro i hi0 hi1
  simp only [aI64VecRef, show ¬ (i < 0) by omega, ↓reduceIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [List.getElem?_set_ne (by omega)])
    rw [List.getElem?_set_self (by simp; omega)]
    rfl

private def metaEq (v1 v2 : AVal) : Prop :=
  v1 = v2 ∨
  (aIsI64Vec v1 = true ∧ aIsI64Vec v2 = true ∧
   (∀ i : Int, 0 ≤ i → i < 10 → aI64VecRef v1 (AVal.int i) = aI64VecRef v2 (AVal.int i)) ∧
   pem_checked_pem_meta_rc v1 = pem_checked_pem_meta_rc v2)

private theorem metaEq_refl (v : AVal) : metaEq v v := Or.inl rfl

private theorem metaEq_elim {v1 v2 : AVal} (h : metaEq v1 v2) :
    (∀ i : Int, 0 ≤ i → i < 10 → aI64VecRef v1 (AVal.int i) = aI64VecRef v2 (AVal.int i)) ∧
    pem_checked_pem_meta_rc v1 = pem_checked_pem_meta_rc v2 := by
  rcases h with rfl | ⟨_, _, href, hrc⟩
  · exact ⟨fun _ _ _ => rfl, rfl⟩
  · exact ⟨href, hrc⟩

private theorem metaEq_guard (b : Bool) (v1 v2 : AVal) (h : metaEq v1 v2) :
    metaEq (aGuard b v1) (aGuard b v2) := by
  cases b
  · simp only [aGuard, Bool.false_eq_true, ↓reduceIte]; exact Or.inl rfl
  · simp only [aGuard, ↓reduceIte]; exact h

private theorem metaEq_ite (c : Prop) [Decidable c] (t1 t2 e1 e2 : AVal)
    (ht : c → metaEq t1 t2) (he : ¬ c → metaEq e1 e2) :
    metaEq (if c then t1 else e1) (if c then t2 else e2) := by
  by_cases hc : c
  · simp only [hc, ↓reduceIte]; exact ht hc
  · simp only [hc, ↓reduceIte]; exact he hc

private theorem metaEq_guardTy {v1 v2 : AVal} (h : metaEq v1 v2) :
    metaEq (aGuardTy (aIsI64Vec v1) v1 v1) (aGuardTy (aIsI64Vec v2) v2 v2) := by
  rcases h with rfl | ⟨h1, h2, href, hrc⟩
  · exact Or.inl rfl
  · simp only [aGuardTy, h1, h2, ↓reduceIte]
    exact Or.inr ⟨h1, h2, href, hrc⟩

private theorem meta_write_av_indep (mt1 mt2 : List Int) (hm1 : 10 ≤ mt1.length) (hm2 : 10 ≤ mt2.length)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : AVal) :
    metaEq (pem_checked_meta_write (AVal.i64vec mt1) s0 s1 s2 s3 s4 s5 s6 s7 s8 s9)
           (pem_checked_meta_write (AVal.i64vec mt2) s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) := by
  by_cases h : aIn61 s0 = true ∧ aIn61 s1 = true ∧ aIn61 s2 = true ∧ aIn61 s3 = true ∧ aIn61 s4 = true ∧
               aIn61 s5 = true ∧ aIn61 s6 = true ∧ aIn61 s7 = true ∧ aIn61 s8 = true ∧ aIn61 s9 = true
  · rcases h with ⟨h0, h1, h2, h3, h4, h5, h6, h7, h8, h9⟩
    cases s0 with | int n0 => ?_ | _ => simp [aIn61] at h0
    cases s1 with | int n1 => ?_ | _ => simp [aIn61] at h1
    cases s2 with | int n2 => ?_ | _ => simp [aIn61] at h2
    cases s3 with | int n3 => ?_ | _ => simp [aIn61] at h3
    cases s4 with | int n4 => ?_ | _ => simp [aIn61] at h4
    cases s5 with | int n5 => ?_ | _ => simp [aIn61] at h5
    cases s6 with | int n6 => ?_ | _ => simp [aIn61] at h6
    cases s7 with | int n7 => ?_ | _ => simp [aIn61] at h7
    cases s8 with | int n8 => ?_ | _ => simp [aIn61] at h8
    cases s9 with | int n9 => ?_ | _ => simp [aIn61] at h9
    obtain ⟨m1, heq1, hlen1, href1⟩ := meta_write_av_eq mt1 hm1 n0 n1 n2 n3 n4 n5 n6 n7 n8 n9 h0 h1 h2 h3 h4 h5 h6 h7 h8 h9
    obtain ⟨m2, heq2, hlen2, href2⟩ := meta_write_av_eq mt2 hm2 n0 n1 n2 n3 n4 n5 n6 n7 n8 n9 h0 h1 h2 h3 h4 h5 h6 h7 h8 h9
    rw [heq1, heq2]
    refine Or.inr ⟨rfl, rfl, fun i hi0 hi1 => by rw [href1 i hi0 hi1, href2 i hi0 hi1], ?_⟩
    unfold pem_checked_pem_meta_rc pem_checked_get_i64
    have href01 := href1 0 (by omega) (by omega)
    have href02 := href2 0 (by omega) (by omega)
    simp only [aIsI64Vec, aGuardTy, aGuard, aI64VecLen, aLt, aGe,
               show ¬ ((m1.length : Int) < 10) by omega, show ¬ ((m2.length : Int) < 10) by omega,
               show ((0 : Int) < (m1.length : Int)) by omega, show ((0 : Int) < (m2.length : Int)) by omega,
               show ((0 : Int) ≥ 0) by omega,
               show aIn61 (AVal.int 0) = true by decide,
               decide_true, decide_false, aTruth_aBool_true, aTruth_aBool_false,
               href01, href02, Bool.false_eq_true, ↓reduceIte]
  · refine Or.inl ?_
    unfold pem_checked_meta_write
    simp only [aIsI64Vec, aGuardTy, ↓reduceIte]
    by_cases h0 : aIn61 s0 = true <;> simp only [h0, aGuard, Bool.false_eq_true, ↓reduceIte]
    by_cases h1 : aIn61 s1 = true <;> simp only [h1, aGuard, Bool.false_eq_true, ↓reduceIte]
    by_cases h2 : aIn61 s2 = true <;> simp only [h2, aGuard, Bool.false_eq_true, ↓reduceIte]
    by_cases h3 : aIn61 s3 = true <;> simp only [h3, aGuard, Bool.false_eq_true, ↓reduceIte]
    by_cases h4 : aIn61 s4 = true <;> simp only [h4, aGuard, Bool.false_eq_true, ↓reduceIte]
    by_cases h5 : aIn61 s5 = true <;> simp only [h5, aGuard, Bool.false_eq_true, ↓reduceIte]
    by_cases h6 : aIn61 s6 = true <;> simp only [h6, aGuard, Bool.false_eq_true, ↓reduceIte]
    by_cases h7 : aIn61 s7 = true <;> simp only [h7, aGuard, Bool.false_eq_true, ↓reduceIte]
    by_cases h8 : aIn61 s8 = true <;> simp only [h8, aGuard, Bool.false_eq_true, ↓reduceIte]
    by_cases h9 : aIn61 s9 = true <;> simp only [h9, aGuard, Bool.false_eq_true, ↓reduceIte]
    exact absurd ⟨h0, h1, h2, h3, h4, h5, h6, h7, h8, h9⟩ h

private theorem meta_fail_av_indep (mt1 mt2 : List Int) (hm1 : 10 ≤ mt1.length) (hm2 : 10 ≤ mt2.length)
    (err : AVal) :
    metaEq (pem_checked_meta_fail (AVal.i64vec mt1) err)
           (pem_checked_meta_fail (AVal.i64vec mt2) err) := by
  unfold pem_checked_meta_fail
  simp only [aIsI64Vec, aGuardTy, aGuard, ↓reduceIte]
  by_cases herr : aIn61 err = true
  · simp only [herr, ↓reduceIte]
    exact metaEq_guardTy (meta_write_av_indep mt1 mt2 hm1 hm2 err (AVal.int (-1)) (AVal.int (-1))
      (AVal.int (-1)) (AVal.int (-1)) (AVal.int (-1)) (AVal.int (-1)) (AVal.int (-1)) (AVal.int (-1)) (AVal.int (-1)))
  · simp only [herr, ↓reduceIte]; exact Or.inl rfl

private theorem meta_fail_av_rc (mt : List Int) (hm : 10 ≤ mt.length) (err : Int)
    (herr : aIn61 (AVal.int err) = true) :
    pem_checked_pem_meta_rc (pem_checked_meta_fail (AVal.i64vec mt) (AVal.int err)) = AVal.int err := by
  have hneg : aIn61 (AVal.int (-1)) = true := by decide
  obtain ⟨m, heq, hlen, href⟩ := meta_write_av_eq mt hm err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) herr hneg hneg hneg hneg hneg hneg hneg hneg hneg
  unfold pem_checked_meta_fail
  simp only [aIsI64Vec, herr, aGuardTy, aGuard, heq, ↓reduceIte]
  unfold pem_checked_pem_meta_rc pem_checked_get_i64
  have href0 := href 0 (by omega) (by omega)
  simp only [aIsI64Vec, aGuardTy, aGuard, aI64VecLen, aLt, aGe,
             show ¬ ((m.length : Int) < 10) by omega,
             show ((0 : Int) < (m.length : Int)) by omega,
             show ((0 : Int) ≥ 0) by omega,
             show aIn61 (AVal.int 0) = true by decide,
             decide_true, decide_false, aTruth_aBool_true, aTruth_aBool_false,
             href0, aRet61, herr, Bool.false_eq_true, ↓reduceIte]

private theorem meta_fail_av_isI64Vec (mt : List Int) (hm : 10 ≤ mt.length) (err : Int)
    (herr : aIn61 (AVal.int err) = true) :
    aIsI64Vec (pem_checked_meta_fail (AVal.i64vec mt) (AVal.int err)) = true := by
  have hneg : aIn61 (AVal.int (-1)) = true := by decide
  obtain ⟨m, heq, _, _⟩ := meta_write_av_eq mt hm err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) herr hneg hneg hneg hneg hneg hneg hneg hneg hneg
  unfold pem_checked_meta_fail
  simp only [aIsI64Vec, herr, aGuardTy, aGuard, heq, ↓reduceIte]

private theorem scan_body_into_av_indep (fuel : Nat) :
    ∀ (buf : List Int) (cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev rem : AVal)
      (mt1 mt2 : List Int) (_hm1 : 10 ≤ mt1.length) (_hm2 : 10 ≤ mt2.length),
    metaEq (pem_checked_scan_body_into fuel (AVal.u8vec buf) cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev (AVal.i64vec mt1) rem)
           (pem_checked_scan_body_into fuel (AVal.u8vec buf) cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev (AVal.i64vec mt2) rem) := by
  induction fuel with
  | zero =>
    intros; unfold pem_checked_scan_body_into; exact Or.inl rfl
  | succ f ih =>
    intro buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev rem mt1 mt2 hm1 hm2
    unfold pem_checked_scan_body_into
    simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, aGuardTy_true]
    repeat apply metaEq_guard
    apply metaEq_guardTy
    apply metaEq_ite; · intro _; exact meta_fail_av_indep mt1 mt2 hm1 hm2 _
    intro _
    apply metaEq_ite; · intro _; exact meta_fail_av_indep mt1 mt2 hm1 hm2 _
    intro _
    apply metaEq_ite
    · intro _
      apply metaEq_ite; · intro _; exact meta_fail_av_indep mt1 mt2 hm1 hm2 _
      intro _
      apply metaEq_ite; · intro _; exact meta_fail_av_indep mt1 mt2 hm1 hm2 _
      intro _; exact meta_write_av_indep mt1 mt2 hm1 hm2 _ _ _ _ _ _ _ _ _ _
    intro _
    apply metaEq_ite; · intro _; exact meta_fail_av_indep mt1 mt2 hm1 hm2 _
    intro _
    apply metaEq_ite; · intro _; exact meta_fail_av_indep mt1 mt2 hm1 hm2 _
    intro _; exact ih buf _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ mt1 mt2 hm1 hm2

private theorem meta_new_av_eq :
    pem_checked_pem_meta_new = AVal.i64vec (List.replicate 10 (-1)) := by
  unfold pem_checked_pem_meta_new
  simp only [aI64VecMake, aIsI64Vec, aGuardTy, show ¬ ((10 : Int) < 0) by omega, ↓reduceIte]
  rfl

/-- Universal metadata constructor invariant: `pem-meta-new` allocates 10 slots all set to `-1`,
    with `pem-meta-rc = -1`. -/
theorem pem_meta_new_exact :
    aI64VecLenTyped pem_checked_pem_meta_new_typed = 10 ∧
    (∀ i : Int, 0 ≤ i → i < 10 → aI64VecRefTyped pem_checked_pem_meta_new_typed i = -1) ∧
    pem_checked_pem_meta_rc_typed pem_checked_pem_meta_new_typed = -1 := by
  refine ⟨?_, ?_, ?_⟩
  · unfold pem_checked_pem_meta_new_typed; exact i64Len_make 10 (-1) (by omega)
  · intro i hi0 hi1; unfold pem_checked_pem_meta_new_typed; exact i64Ref_make 10 (-1) i (by omega) hi0 hi1
  · unfold pem_checked_pem_meta_rc_typed pem_checked_get_i64_typed pem_checked_pem_meta_new_typed
    rw [i64Len_make 10 (-1) (by omega)]
    simp only [show ¬ ((10 : Int) < 10) by omega, ↓reduceDIte,
               show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < 10))) = true by decide]
    exact i64Ref_make 10 (-1) 0 (by omega) (by omega) (by omega)

/-- Universal Standard Base64 (RFC 4648 §4) bijection between `[0..63]` and the 64-byte ASCII
    alphabet (`A-Z`, `a-z`, `0-9`, `+`, `/`), plus universal `-1` rejection of every non-alphabet
    byte and `0` fallback for out-of-range values. -/
theorem pem_b64_std_bijection_universal :
    (∀ v : Int, 0 ≤ v → v ≤ 63 →
      pem_checked_b64_std_val_typed (pem_checked_b64_std_char_typed v) = v) ∧
    (∀ b : Int, pem_checked_b64_std_val_typed b ≥ 0 →
      pem_checked_b64_std_val_typed b ≤ 63 ∧
      pem_checked_b64_std_char_typed (pem_checked_b64_std_val_typed b) = b) ∧
    (∀ b : Int, ¬ (65 ≤ b ∧ b ≤ 90) → ¬ (97 ≤ b ∧ b ≤ 122) → ¬ (48 ≤ b ∧ b ≤ 57) →
      b ≠ 43 → b ≠ 47 → pem_checked_b64_std_val_typed b = -1) ∧
    (∀ v : Int, (v < 0 ∨ v > 63) → pem_checked_b64_std_char_typed v = 0) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro v hv0 hv1
    unfold pem_checked_b64_std_char_typed pem_checked_b64_std_val_typed
    by_cases h1 : v ≤ 25
    · simp only [show ((decide (v ≥ 0)) && (decide (v ≤ 25))) = true by
                   simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                 ↓reduceDIte,
                 show ((decide (v + 65 ≥ 65)) && (decide (v + 65 ≤ 90))) = true by
                   simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]; omega
    · by_cases h2 : v ≤ 51
      · simp only [show ((decide (v ≥ 0)) && (decide (v ≤ 25))) = false by
                     simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                   show ((decide (v ≥ 26)) && (decide (v ≤ 51))) = true by
                     simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                   Bool.false_eq_true, ↓reduceDIte,
                   show ((decide (v + 71 ≥ 65)) && (decide (v + 71 ≤ 90))) = false by
                     simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                   show ((decide (v + 71 ≥ 97)) && (decide (v + 71 ≤ 122))) = true by
                     simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]; omega
      · by_cases h3 : v ≤ 61
        · simp only [show ((decide (v ≥ 0)) && (decide (v ≤ 25))) = false by
                       simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                     show ((decide (v ≥ 26)) && (decide (v ≤ 51))) = false by
                       simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                     show ((decide (v ≥ 52)) && (decide (v ≤ 61))) = true by
                       simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                     Bool.false_eq_true, ↓reduceDIte,
                     show ((decide (v - 4 ≥ 65)) && (decide (v - 4 ≤ 90))) = false by
                       simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                     show ((decide (v - 4 ≥ 97)) && (decide (v - 4 ≤ 122))) = false by
                       simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                     show ((decide (v - 4 ≥ 48)) && (decide (v - 4 ≤ 57))) = true by
                       simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]; omega
        · have hv62 : v = 62 ∨ v = 63 := by omega
          rcases hv62 with rfl | rfl <;> decide
  · intro b hb
    unfold pem_checked_b64_std_val_typed at hb ⊢
    unfold pem_checked_b64_std_char_typed
    by_cases h1 : 65 ≤ b ∧ b ≤ 90
    · simp only [show ((decide (b ≥ 65)) && (decide (b ≤ 90))) = true by
                   simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte,
                 show ((decide (b - 65 ≥ 0)) && (decide (b - 65 ≤ 25))) = true by
                   simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]; omega
    · by_cases h2 : 97 ≤ b ∧ b ≤ 122
      · simp only [show ((decide (b ≥ 65)) && (decide (b ≤ 90))) = false by
                     simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                   show ((decide (b ≥ 97)) && (decide (b ≤ 122))) = true by
                     simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                   Bool.false_eq_true, ↓reduceDIte,
                   show ((decide (b - 71 ≥ 0)) && (decide (b - 71 ≤ 25))) = false by
                     simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                   show ((decide (b - 71 ≥ 26)) && (decide (b - 71 ≤ 51))) = true by
                     simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]; omega
      · by_cases h3 : 48 ≤ b ∧ b ≤ 57
        · simp only [show ((decide (b ≥ 65)) && (decide (b ≤ 90))) = false by
                       simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                     show ((decide (b ≥ 97)) && (decide (b ≤ 122))) = false by
                       simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                     show ((decide (b ≥ 48)) && (decide (b ≤ 57))) = true by
                       simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                     Bool.false_eq_true, ↓reduceDIte,
                     show ((decide (b + 4 ≥ 0)) && (decide (b + 4 ≤ 25))) = false by
                       simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                     show ((decide (b + 4 ≥ 26)) && (decide (b + 4 ≤ 51))) = false by
                       simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                     show ((decide (b + 4 ≥ 52)) && (decide (b + 4 ≤ 61))) = true by
                       simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]; omega
        · by_cases h4 : b = 43
          · subst h4; decide
          · by_cases h5 : b = 47
            · subst h5; decide
            · simp only [show ((decide (b ≥ 65)) && (decide (b ≤ 90))) = false by
                           simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                         show ((decide (b ≥ 97)) && (decide (b ≤ 122))) = false by
                           simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                         show ((decide (b ≥ 48)) && (decide (b ≤ 57))) = false by
                           simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                         h4, h5, Bool.false_eq_true, ↓reduceDIte] at hb
              omega
  · intro b h1 h2 h3 h4 h5
    unfold pem_checked_b64_std_val_typed
    simp only [show ((decide (b ≥ 65)) && (decide (b ≤ 90))) = false by
                 simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
               show ((decide (b ≥ 97)) && (decide (b ≤ 122))) = false by
                 simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
               show ((decide (b ≥ 48)) && (decide (b ≤ 57))) = false by
                 simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
               h4, h5, Bool.false_eq_true, ↓reduceDIte]
  · intro v hv
    unfold pem_checked_b64_std_char_typed
    simp only [show ((decide (v ≥ 0)) && (decide (v ≤ 25))) = false by
                 simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
               show ((decide (v ≥ 26)) && (decide (v ≤ 51))) = false by
                 simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
               show ((decide (v ≥ 52)) && (decide (v ≤ 61))) = false by
                 simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
               show ¬ (v = 62) by omega, show ¬ (v = 63) by omega,
               Bool.false_eq_true, ↓reduceDIte]

/-- Universal non-malleable Base64 trailing-bit impossibility (RFC 4648 §3.5 / RFC 7468):
    - Every 1-pad quantum (`qpos = 3, pad = 0`) with `(c2 &&& 3) ≠ 0` (`Int.fmod c2 4 ≠ 0`)
      is rejected with `-10` (`b64-pad-bits-ok? = false`, `b64-step-pad = -10`, `b64-line-step = -10`).
    - Every 2-pad quantum (`qpos = 2, pad = 0`) with `(c1 &&& 15) ≠ 0` (`Int.fmod c1 16 ≠ 0`)
      is rejected with `-10` (`b64-pad-bits-ok? = false`, `b64-step-pad = -10`, `b64-line-step = -10`).
    - Zero trailing bits are accepted (`12` for 1-pad, `7` for 2-pad). -/
theorem pem_b64_trailing_bits_impossibility_universal :
    (∀ c2 : Int, 0 ≤ c2 → c2 ≤ 63 → Int.fmod c2 4 ≠ 0 →
      pem_checked_b64_pad_bits_ok_p_typed 1 c2 = false ∧
      pem_checked_b64_step_pad_typed 3 0 c2 = -10 ∧
      ∀ (buf : List Int) (i end_ cap flags : Int),
        pem_checked_get_u8_typed buf i = 61 →
        pem_checked_b64_line_step_typed buf i end_ cap flags (3 + c2 * 16) = -10) ∧
    (∀ c1 : Int, 0 ≤ c1 → c1 ≤ 63 → Int.fmod c1 16 ≠ 0 →
      pem_checked_b64_pad_bits_ok_p_typed 2 c1 = false ∧
      pem_checked_b64_step_pad_typed 2 0 c1 = -10 ∧
      ∀ (buf : List Int) (i end_ cap flags : Int),
        pem_checked_get_u8_typed buf i = 61 →
        pem_checked_b64_line_step_typed buf i end_ cap flags (2 + c1 * 16) = -10) ∧
    (∀ c2 : Int, 0 ≤ c2 → c2 ≤ 63 → Int.fmod c2 4 = 0 →
      pem_checked_b64_pad_bits_ok_p_typed 1 c2 = true ∧
      pem_checked_b64_step_pad_typed 3 0 c2 = 12) ∧
    (∀ c1 : Int, 0 ≤ c1 → c1 ≤ 63 → Int.fmod c1 16 = 0 →
      pem_checked_b64_pad_bits_ok_p_typed 2 c1 = true ∧
      pem_checked_b64_step_pad_typed 2 0 c1 = 7) ∧
    (∀ pad prev : Int, (prev < 0 ∨ prev > 63) →
      pem_checked_b64_pad_bits_ok_p_typed pad prev = false) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro c2 h0 h63 hmod
    have hok : pem_checked_b64_pad_bits_ok_p_typed 1 c2 = false := by
      unfold pem_checked_b64_pad_bits_ok_p_typed
      simp only [show ((decide (c2 < 0)) || (decide (c2 > 63))) = false by
                   simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                 Bool.false_eq_true, ↓reduceDIte, decide_eq_false_iff_not]
      exact hmod
    have hstep : pem_checked_b64_step_pad_typed 3 0 c2 = -10 := by
      unfold pem_checked_b64_step_pad_typed; simp [hok]; exact fun _ _ => hmod
    refine ⟨hok, hstep, ?_⟩
    intro buf i end_ cap flags hb
    unfold pem_checked_b64_line_step_typed
    have hq : Int.fmod (3 + c2 * 16) 4 = 3 := by simp only [Int.fmod_eq_emod]; omega
    have hp : Int.fmod (Int.fdiv (3 + c2 * 16) 4) 4 = 0 := by
      simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega
    have hprev : Int.fdiv (3 + c2 * 16) 16 = c2 := by simp only [Int.fdiv_eq_ediv]; omega
    simp only [hb, show pem_checked_b64_std_val_typed 61 = -1 by decide, hq, hp, hprev,
               show ¬ ((-1 : Int) ≥ 0) by omega, show ¬ ((61 : Int) = 10) by omega,
               show ¬ ((61 : Int) = 13) by omega, ↓reduceDIte]
    exact hstep
  · intro c1 h0 h63 hmod
    have hok : pem_checked_b64_pad_bits_ok_p_typed 2 c1 = false := by
      unfold pem_checked_b64_pad_bits_ok_p_typed
      simp only [show ((decide (c1 < 0)) || (decide (c1 > 63))) = false by
                   simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                 show ¬ ((2 : Int) = 1) by omega, Bool.false_eq_true, ↓reduceDIte, decide_eq_false_iff_not]
      exact hmod
    have hstep : pem_checked_b64_step_pad_typed 2 0 c1 = -10 := by
      unfold pem_checked_b64_step_pad_typed; simp [hok]; exact fun _ _ => hmod
    refine ⟨hok, hstep, ?_⟩
    intro buf i end_ cap flags hb
    unfold pem_checked_b64_line_step_typed
    have hq : Int.fmod (2 + c1 * 16) 4 = 2 := by simp only [Int.fmod_eq_emod]; omega
    have hp : Int.fmod (Int.fdiv (2 + c1 * 16) 4) 4 = 0 := by
      simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega
    have hprev : Int.fdiv (2 + c1 * 16) 16 = c1 := by simp only [Int.fdiv_eq_ediv]; omega
    simp only [hb, show pem_checked_b64_std_val_typed 61 = -1 by decide, hq, hp, hprev,
               show ¬ ((-1 : Int) ≥ 0) by omega, show ¬ ((61 : Int) = 10) by omega,
               show ¬ ((61 : Int) = 13) by omega, ↓reduceDIte]
    exact hstep
  · intro c2 h0 h63 hmod
    have hok : pem_checked_b64_pad_bits_ok_p_typed 1 c2 = true := by
      unfold pem_checked_b64_pad_bits_ok_p_typed
      simp only [show ((decide (c2 < 0)) || (decide (c2 > 63))) = false by
                   simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                 Bool.false_eq_true, ↓reduceDIte, decide_eq_true_eq]
      exact hmod
    refine ⟨hok, ?_⟩
    unfold pem_checked_b64_step_pad_typed; simp [hok]; exact ⟨h0, h63, hmod⟩
  · intro c1 h0 h63 hmod
    have hok : pem_checked_b64_pad_bits_ok_p_typed 2 c1 = true := by
      unfold pem_checked_b64_pad_bits_ok_p_typed
      simp only [show ((decide (c1 < 0)) || (decide (c1 > 63))) = false by
                   simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                 show ¬ ((2 : Int) = 1) by omega, Bool.false_eq_true, ↓reduceDIte, decide_eq_true_eq]
      exact hmod
    refine ⟨hok, ?_⟩
    unfold pem_checked_b64_step_pad_typed; simp [hok]; exact ⟨h0, h63, hmod⟩
  · intro pad prev hout
    unfold pem_checked_b64_pad_bits_ok_p_typed
    simp only [show ((decide (prev < 0)) || (decide (prev > 63))) = true by
                 simp only [Bool.or_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

/-- Universal `flags` range validation: `pem-flags-valid?` holds iff `0 ≤ flags ≤ 15`, and any
    out-of-range `flags` (`< 0` or `> 15`) universally returns `-1` in both `pem-validate-into`
    and `pem-validate`. -/
theorem pem_flags_bounds_universal :
    (∀ flags : Int, pem_checked_pem_flags_valid_p_typed flags = true ↔ (0 ≤ flags ∧ flags ≤ 15)) ∧
    (∀ (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der : Int) (mt : List Int),
      aIn61 (AVal.int pos) = true → aIn61 (AVal.int end_) = true →
      aIn61 (AVal.int flags) = true → aIn61 (AVal.int mask) = true →
      aIn61 (AVal.int max_pem) = true → aIn61 (AVal.int max_der) = true →
      (flags < 0 ∨ flags > 15) → 10 ≤ mt.length →
      pem_checked_pem_meta_rc
        (pem_checked_pem_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
          (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) (AVal.i64vec mt)) = AVal.int (-1)) ∧
    (∀ (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der : Int),
      aIn61 (AVal.int pos) = true → aIn61 (AVal.int end_) = true →
      aIn61 (AVal.int flags) = true → aIn61 (AVal.int mask) = true →
      aIn61 (AVal.int max_pem) = true → aIn61 (AVal.int max_der) = true →
      (flags < 0 ∨ flags > 15) →
      pem_checked_pem_validate fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) = AVal.int (-1)) := by
  refine ⟨?_, ?_, ?_⟩
  · intro flags; unfold pem_checked_pem_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]
  · intro fuel buf pos end_ flags mask max_pem max_der mt hpos hend hfl hmk hmp hmd hbad hmt
    have hinv : pem_checked_pem_flags_valid_p (AVal.int flags) = AVal.nil := by
      unfold pem_checked_pem_flags_valid_p
      simp only [hfl, aGuard, aGe, aLe, ↓reduceIte]
      rcases hbad with hlt | hgt
      · simp only [show ¬ (flags ≥ 0) by omega, decide_false, aTruth_aBool_false, Bool.false_eq_true, ↓reduceIte]
      · by_cases h0 : flags ≥ 0
        · simp only [h0, decide_true, aTruth_aBool_true, show ¬ (flags ≤ 15) by omega, decide_false, ↓reduceIte]; rfl
        · simp only [h0, decide_false, aTruth_aBool_false, Bool.false_eq_true, ↓reduceIte]
    have htr_not_nil : aTruth (aNot AVal.nil) = true := rfl
    have hfb : pem_checked_pem_find_begin fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int max_pem) (AVal.int max_der) = AVal.int (-1) := by
      unfold pem_checked_pem_find_begin
      simp only [aIsU8Vec_u8vec, hpos, hend, hfl, hmp, hmd, aGuardTy_true, aGuard, ↓reduceIte]
      rw [hinv]
      generalize aNot (pem_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_)) = xcb
      by_cases hcb : aTruth xcb = true
      · simp only [hcb, ↓reduceIte]; rfl
      · simp only [hcb, htr_not_nil, Bool.false_eq_true, ↓reduceIte]; rfl
    unfold pem_checked_pem_validate_into
    simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy_true, aGuard,
               aI64VecLen, aLt, show ¬ ((mt.length : Int) < 10) by omega,
               decide_false, aTruth_aBool_false, Bool.false_eq_true, ↓reduceIte, hfb,
               show ((-1 : Int) < 0) by omega, decide_true, aTruth_aBool_true]
    rw [meta_fail_av_isI64Vec mt hmt (-1) (by decide), aGuardTy_true, meta_fail_av_rc mt hmt (-1) (by decide)]
  · intro fuel buf pos end_ flags mask max_pem max_der hpos hend hfl hmk hmp hmd hbad
    have hinv : pem_checked_pem_flags_valid_p (AVal.int flags) = AVal.nil := by
      unfold pem_checked_pem_flags_valid_p
      simp only [hfl, aGuard, aGe, aLe, ↓reduceIte]
      rcases hbad with hlt | hgt
      · simp only [show ¬ (flags ≥ 0) by omega, decide_false, aTruth_aBool_false, Bool.false_eq_true, ↓reduceIte]
      · by_cases h0 : flags ≥ 0
        · simp only [h0, decide_true, aTruth_aBool_true, show ¬ (flags ≤ 15) by omega, decide_false, ↓reduceIte]; rfl
        · simp only [h0, decide_false, aTruth_aBool_false, Bool.false_eq_true, ↓reduceIte]
    have htr_not_nil : aTruth (aNot AVal.nil) = true := rfl
    unfold pem_checked_pem_validate
    simp only [aIsU8Vec_u8vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy_true, aGuard, ↓reduceIte]
    rw [hinv]
    generalize aNot (pem_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_)) = xcb
    by_cases hcb : aTruth xcb = true
    · simp only [hcb, ↓reduceIte]; rfl
    · simp only [hcb, htr_not_nil, Bool.false_eq_true, ↓reduceIte]; rfl


/-- Universal undersized-meta fail-closed guarantee: if `mt.length < 10`, `pem-validate-into`
    leaves `mt` untouched and `pem-meta-rc` returns `-1`. -/
theorem pem_validate_into_undersized_meta_universal
    (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der : Int) (mt : List Int)
    (hpos : aIn61 (AVal.int pos) = true) (hend : aIn61 (AVal.int end_) = true)
    (hfl : aIn61 (AVal.int flags) = true) (hmk : aIn61 (AVal.int mask) = true)
    (hmp : aIn61 (AVal.int max_pem) = true) (hmd : aIn61 (AVal.int max_der) = true)
    (hsmall : mt.length < 10) :
    pem_checked_pem_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
      (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) (AVal.i64vec mt) =
      AVal.i64vec mt ∧
    pem_checked_pem_meta_rc
      (pem_checked_pem_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) (AVal.i64vec mt)) =
      AVal.int (-1) := by
  have heq :
      pem_checked_pem_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) (AVal.i64vec mt) =
      AVal.i64vec mt := by
    unfold pem_checked_pem_validate_into
    simp only [aIsU8Vec, aIsI64Vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy, aGuard,
               aI64VecLen, aLt, show (mt.length : Int) < 10 by omega,
               decide_true, aTruth_aBool_true, ↓reduceIte]
  refine ⟨heq, ?_⟩
  rw [heq]; unfold pem_checked_pem_meta_rc
  simp only [aIsI64Vec, aGuardTy, aI64VecLen, aLt, show (mt.length : Int) < 10 by omega,
             decide_true, aTruth_aBool_true, aRet61, show aIn61 (AVal.int (-1)) = true by decide, ↓reduceIte]

private theorem validate_into_av_indep (fuel : Nat)
    (buf : List Int) (pos end_ flags mask max_pem max_der : AVal) (mt1 mt2 : List Int)
    (hm1 : 10 ≤ mt1.length) (hm2 : 10 ≤ mt2.length) :
    (∀ i : Int, 0 ≤ i → i < 10 →
      aI64VecRef (pem_checked_pem_validate_into fuel (AVal.u8vec buf) pos end_ flags mask max_pem max_der (AVal.i64vec mt1)) (AVal.int i) =
      aI64VecRef (pem_checked_pem_validate_into fuel (AVal.u8vec buf) pos end_ flags mask max_pem max_der (AVal.i64vec mt2)) (AVal.int i)) ∧
    pem_checked_pem_meta_rc (pem_checked_pem_validate_into fuel (AVal.u8vec buf) pos end_ flags mask max_pem max_der (AVal.i64vec mt1)) =
    pem_checked_pem_meta_rc (pem_checked_pem_validate_into fuel (AVal.u8vec buf) pos end_ flags mask max_pem max_der (AVal.i64vec mt2)) := by
  apply metaEq_elim
  unfold pem_checked_pem_validate_into
  simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, aGuardTy_true, aI64VecLen, aLt,
             show ¬ ((mt1.length : Int) < 10) by omega, show ¬ ((mt2.length : Int) < 10) by omega,
             decide_false, aTruth_aBool_false, Bool.false_eq_true, ↓reduceIte]
  repeat apply metaEq_guard
  apply metaEq_guardTy
  apply metaEq_ite; · intro _; exact meta_fail_av_indep mt1 mt2 hm1 hm2 _
  intro _
  apply metaEq_ite; · intro _; exact meta_fail_av_indep mt1 mt2 hm1 hm2 _
  intro _
  unfold pem_checked_scan_body_meta
  simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, aGuardTy_true]
  repeat apply metaEq_guard
  apply metaEq_guardTy
  apply metaEq_ite
  · intro _; exact meta_fail_av_indep mt1 mt2 hm1 hm2 _
  · intro _
    unfold pem_checked_scan_body_into_run
    simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, aGuardTy_true]
    repeat apply metaEq_guard
    apply metaEq_guardTy
    apply metaEq_ite
    · intro _; exact meta_fail_av_indep mt1 mt2 hm1 hm2 _
    · intro _; exact scan_body_into_av_indep fuel buf _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ mt1 mt2 hm1 hm2

/-- Universal reused-meta overwrite independence: for any two metadata buffers `mt1, mt2` of
    length `≥ 10`, `pem-validate-into` writes identical values to all 10 slots `[0..9]`
    regardless of any stale prior contents. -/
theorem pem_validate_into_reused_overwrite_universal
    (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der : AVal) (mt1 mt2 : List Int)
    (hm1 : 10 ≤ mt1.length) (hm2 : 10 ≤ mt2.length) :
    ∀ i : Int, 0 ≤ i → i < 10 →
      aI64VecRef (pem_checked_pem_validate_into fuel (AVal.u8vec buf) pos end_ flags mask max_pem max_der (AVal.i64vec mt1)) (AVal.int i) =
      aI64VecRef (pem_checked_pem_validate_into fuel (AVal.u8vec buf) pos end_ flags mask max_pem max_der (AVal.i64vec mt2)) (AVal.int i) :=
  (validate_into_av_indep fuel buf pos end_ flags mask max_pem max_der mt1 mt2 hm1 hm2).1

/-- Universal wrapper propagation: `pem-validate` agrees with `pem-meta-rc (pem-validate-into ...)`
    for any `mt` of length `≥ 10`, `pem-valid?` equals `aGt (pem-validate ...) 0`, and
    `pem-validate-checked` wraps positive `r` in `result/ok r` and non-positive `r` in
    `result/err (pem-err-msg r)`. -/
theorem pem_wrapper_propagation_universal
    (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der : Int)
    (hpos : aIn61 (AVal.int pos) = true) (hend : aIn61 (AVal.int end_) = true)
    (hfl : aIn61 (AVal.int flags) = true) (hmk : aIn61 (AVal.int mask) = true)
    (hmp : aIn61 (AVal.int max_pem) = true) (hmd : aIn61 (AVal.int max_der) = true) :
    (∀ mt : List Int, 10 ≤ mt.length →
      pem_checked_pem_validate fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) =
      aRet61 (pem_checked_pem_meta_rc
        (pem_checked_pem_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
          (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) (AVal.i64vec mt)))) ∧
    pem_checked_pem_valid_p fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
      (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) =
      aGt (pem_checked_pem_validate fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
            (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der)) (AVal.int 0) ∧
    (let r := pem_checked_pem_validate fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
                (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der)
     (aTruth (aGt r (AVal.int 0)) = true →
       pem_checked_pem_validate_checked fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
         (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) =
       AVal.vec [AVal.err "__data_13:result/result:result/ok", r]) ∧
     (aTruth (aGt r (AVal.int 0)) = false →
       pem_checked_pem_validate_checked fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
         (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) =
       AVal.vec [AVal.err "__data_13:result/result:result/err", pem_checked_pem_err_msg r])) := by
  refine ⟨?_, ?_, ?_⟩
  · intro mt hmt
    have hrc_eq := (validate_into_av_indep fuel buf (AVal.int pos) (AVal.int end_)
      (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der)
      (List.replicate 10 (-1)) mt (by simp) hmt).2
    rw [← meta_new_av_eq] at hrc_eq
    rw [← hrc_eq]
    unfold pem_checked_pem_validate
    simp only [aIsU8Vec_u8vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy_true, aGuard, ↓reduceIte]
    by_cases h1 : aTruth (let __xal_or := aNot (pem_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_)); if aTruth __xal_or then __xal_or else let __xal_or := aNot (pem_checked_pem_flags_valid_p (AVal.int flags)); if aTruth __xal_or then __xal_or else let __xal_or := aLt (AVal.int max_pem) (AVal.int 0); if aTruth __xal_or then __xal_or else aLt (AVal.int max_der) (AVal.int 0)) = true
    · have hfb : pem_checked_pem_find_begin fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
          (AVal.int flags) (AVal.int max_pem) (AVal.int max_der) = AVal.int (-1) := by
        unfold pem_checked_pem_find_begin
        simp only [aIsU8Vec_u8vec, hpos, hend, hfl, hmp, hmd, aGuardTy_true, aGuard, h1, ↓reduceIte]; rfl
      rw [h1]; simp only [↓reduceIte]
      unfold pem_checked_pem_validate_into
      rw [meta_new_av_eq]
      simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy_true, aGuard,
                 aI64VecLen, show aTruth (aLt (AVal.int (List.replicate 10 (-1 : Int)).length) (AVal.int 10)) = false by decide,
                 Bool.false_eq_true, ↓reduceIte]
      rw [hfb]
      simp only [aLt, show ((-1 : Int) < 0) by omega, decide_true, aTruth_aBool_true, ↓reduceIte]
      rw [meta_fail_av_isI64Vec _ (by simp) (-1) (by decide), aGuardTy_true, meta_fail_av_rc _ (by simp) (-1) (by decide)]
    · simp only [h1, ↓reduceIte]
      by_cases h2 : aTruth (if aTruth (aNot (pem_checked_flag_set_p (AVal.int flags) (AVal.int 2))) then aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem) else AVal.nil) = true
      · have hfb : pem_checked_pem_find_begin fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
            (AVal.int flags) (AVal.int max_pem) (AVal.int max_der) = AVal.int (-13) := by
          unfold pem_checked_pem_find_begin
          simp only [aIsU8Vec_u8vec, hpos, hend, hfl, hmp, hmd, aGuardTy_true, aGuard, h1, h2, ↓reduceIte]; rfl
        rw [h2]; simp only [↓reduceIte]
        unfold pem_checked_pem_validate_into
        rw [meta_new_av_eq]
        simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy_true, aGuard,
                   aI64VecLen, show aTruth (aLt (AVal.int (List.replicate 10 (-1 : Int)).length) (AVal.int 10)) = false by decide,
                   Bool.false_eq_true, ↓reduceIte]
        rw [hfb]
        simp only [aLt, show ((-13 : Int) < 0) by omega, decide_true, aTruth_aBool_true, ↓reduceIte]
        rw [meta_fail_av_isI64Vec _ (by simp) (-13) (by decide), aGuardTy_true, meta_fail_av_rc _ (by simp) (-13) (by decide)]
      · simp only [h2, Bool.false_eq_true, ↓reduceIte]
  · unfold pem_checked_pem_valid_p
    simp only [aIsU8Vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy, aGuard, ↓reduceIte]
  · dsimp only
    constructor
    · intro hgt
      unfold pem_checked_pem_validate_checked
      simp only [aIsU8Vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy, aGuard, hgt, ↓reduceIte]
      have hok : aIsDataTag "__data_13:result/result:result/ok"
          (AVal.vec [AVal.err "__data_13:result/result:result/ok",
            pem_checked_pem_validate fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
              (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der)]) = true := rfl
      simp only [hok, Bool.true_or, ↓reduceIte]
    · intro hng
      unfold pem_checked_pem_validate_checked
      simp only [aIsU8Vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy, aGuard, hng, Bool.false_eq_true, ↓reduceIte]
      have herr : aIsDataTag "__data_13:result/result:result/err"
          (AVal.vec [AVal.err "__data_13:result/result:result/err",
            pem_checked_pem_err_msg (pem_checked_pem_validate fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
              (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der))]) = true := rfl
      simp only [herr, Bool.or_true, ↓reduceIte]
/-! ## Section 2: Universal Label, Cap, 61-Bit Fixnum Safety & Error-Unchanged `dst` -/

/-- Universal BEGIN/END label-mismatch impossibility (`-7`):
    Whenever an END boundary line is syntactically well-formed (`≥ 15` bytes, `-----END ` prefix,
    `-----` suffix, valid RFC 7468 label) and `pem-bytes-eq?` returns `false` (in particular,
    whenever the BEGIN and END label lengths differ), `validate-end-line` universally returns `-7`. -/
theorem pem_label_mismatch_impossibility_universal
    (buf : List Int) (cur le end_ ls label_end st b64_cnt flags max_der : Int)
    (hlen : le - cur ≥ 15)
    (hpre : pem_checked_has_end_prefix_p_typed buf cur le = true)
    (hsuf : pem_checked_has_5_hyphens_p_typed buf (le - 5) le = true)
    (hlv : pem_checked_pem_label_valid_p_typed buf (cur + 9) (le - 5) = true) :
    (pem_checked_pem_bytes_eq_p_typed buf ls label_end (cur + 9) (le - 5) = false →
      pem_checked_validate_end_line_typed buf cur le end_ ls label_end st b64_cnt flags max_der = -7) ∧
    (label_end - ls ≠ (le - 5) - (cur + 9) →
      pem_checked_validate_end_line_typed buf cur le end_ ls label_end st b64_cnt flags max_der = -7) := by
  have h1 : ∀ hneq : pem_checked_pem_bytes_eq_p_typed buf ls label_end (cur + 9) (le - 5) = false,
      pem_checked_validate_end_line_typed buf cur le end_ ls label_end st b64_cnt flags max_der = -7 := by
    intro hneq
    unfold pem_checked_validate_end_line_typed
    simp only [show ¬ (le - cur < 15) by omega, hpre, hsuf, hlv, hneq,
               Bool.not_true, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
  refine ⟨h1, ?_⟩
  intro hlen_ne
  apply h1
  unfold pem_checked_pem_bytes_eq_p_typed
  have hor : (((((((decide (ls < 0) || decide (cur + 9 < 0)) || decide (ls > label_end)) ||
      decide (cur + 9 > le - 5)) || decide (label_end > aU8VecLenTyped buf)) ||
      decide (le - 5 > aU8VecLenTyped buf)) || !decide (label_end - ls = le - 5 - (cur + 9)))) = true := by
    simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]
    exact Or.inr hlen_ne
  simp only [hor, ↓reduceDIte]

private theorem ite_aval_in_1_9 {c : Prop} [Decidable c] {a b : AVal}
    (ha : ∃ lid : Int, a = AVal.int lid ∧ 1 ≤ lid ∧ lid ≤ 9)
    (hb : ∃ lid : Int, b = AVal.int lid ∧ 1 ≤ lid ∧ lid ≤ 9) :
    ∃ lid : Int, (if c then a else b) = AVal.int lid ∧ 1 ≤ lid ∧ lid ≤ 9 := by
  by_cases hc : c <;> simp only [hc, ↓reduceIte] <;> assumption

/-- Universal RFC 7468 label classifier (`1..9` / `-5`) and allowlist-mask rejection (`-8`):
    - Invalid labels always classify to `-5`; valid labels always classify into `[1..9]`.
    - `pem-label-mask` maps `1..9` to single-bit powers `1, 2, 4, 8, 16, 32, 64, 128, 256` and
      all other IDs to `0`.
    - Negative masks and out-of-range IDs are always rejected; `mask = 0` rejects every ID;
      `mask = 511` (`MASK-ALL`) accepts every ID in `[1..9]`; each singleton mask `pem-label-mask lid`
      accepts `lid` and rejects every other ID.
    - In `pem-validate-into` / `pem-validate`, when a valid BEGIN label's ID is disallowed by
      `mask` (and earlier bounds/flags/cap/header checks pass), the validator returns `-8`. -/
theorem pem_label_allowlist_and_classifier_universal :
    (∀ (fuel : Nat) (buf : List Int) (ls le : Int),
      aIn61 (AVal.int ls) = true → aIn61 (AVal.int le) = true →
      aTruth (pem_checked_pem_label_valid_p fuel (AVal.u8vec buf) (AVal.int ls) (AVal.int le)) = false →
      pem_checked_pem_classify_label fuel (AVal.u8vec buf) (AVal.int ls) (AVal.int le) = AVal.int (-5)) ∧
    (∀ (fuel : Nat) (buf : List Int) (ls le : Int),
      aIn61 (AVal.int ls) = true → aIn61 (AVal.int le) = true →
      aTruth (pem_checked_pem_label_valid_p fuel (AVal.u8vec buf) (AVal.int ls) (AVal.int le)) = true →
      ∃ lid : Int,
        pem_checked_pem_classify_label fuel (AVal.u8vec buf) (AVal.int ls) (AVal.int le) = AVal.int lid ∧
        1 ≤ lid ∧ lid ≤ 9) ∧
    (∀ (mask lid : Int), (mask < 0 ∨ lid < 1 ∨ lid > 9) →
      pem_checked_pem_label_allowed_p_typed mask lid = false) ∧
    (∀ lid : Int, pem_checked_pem_label_allowed_p_typed 0 lid = false) ∧
    (∀ lid : Int, 1 ≤ lid → lid ≤ 9 →
      pem_checked_pem_label_allowed_p_typed 511 lid = true ∧
      pem_checked_pem_label_allowed_p_typed (pem_checked_pem_label_mask_typed lid) lid = true ∧
      ∀ lid2 : Int, lid2 ≠ lid →
        pem_checked_pem_label_allowed_p_typed (pem_checked_pem_label_mask_typed lid) lid2 = false) ∧
    (∀ (buf : List Int) (pos end_ : Int),
      (pem_checked_get_u8_typed buf pos = 32 ∨ pem_checked_get_u8_typed buf pos = 45) →
      pem_checked_pem_label_valid_p_typed buf pos end_ = false) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro fuel buf ls le hls hle hinv
    have hnot : aTruth (aNot (pem_checked_pem_label_valid_p fuel (AVal.u8vec buf) (AVal.int ls) (AVal.int le))) = true := by
      cases h : pem_checked_pem_label_valid_p fuel (AVal.u8vec buf) (AVal.int ls) (AVal.int le)
      all_goals (rw [h] at hinv; simp [aTruth, aNot] at hinv ⊢)
    unfold pem_checked_pem_classify_label
    simp only [aIsU8Vec_u8vec, hls, hle, aGuardTy_true, aGuard, hnot, ↓reduceIte, aRet61]
    rfl
  · intro fuel buf ls le hls hle hval
    have hnot : aTruth (aNot (pem_checked_pem_label_valid_p fuel (AVal.u8vec buf) (AVal.int ls) (AVal.int le))) = false := by
      cases h : pem_checked_pem_label_valid_p fuel (AVal.u8vec buf) (AVal.int ls) (AVal.int le)
      all_goals (rw [h] at hval; simp [aTruth, aNot] at hval ⊢)
    unfold pem_checked_pem_classify_label
    simp only [aIsU8Vec_u8vec, hls, hle, aGuardTy_true, aGuard, hnot, Bool.false_eq_true, ↓reduceIte]
    have hbody : ∃ lid : Int,
        (let __xal_var_n := aSub (AVal.int le) (AVal.int ls);
         if aTruth (if aTruth (aNumEq __xal_var_n (AVal.int 11)) then pem_checked_match_cert_p fuel (AVal.u8vec buf) (AVal.int ls) else AVal.nil) then AVal.int 1
         else if aTruth (if aTruth (aNumEq __xal_var_n (AVal.int 11)) then pem_checked_match_priv_key_p fuel (AVal.u8vec buf) (AVal.int ls) else AVal.nil) then AVal.int 2
         else if aTruth (if aTruth (aNumEq __xal_var_n (AVal.int 10)) then pem_checked_match_str_p fuel (AVal.u8vec buf) (AVal.int ls) (AVal.str [80, 85, 66, 76, 73, 67, 32, 75, 69, 89]) (AVal.int 10) else AVal.nil) then AVal.int 3
         else if aTruth (if aTruth (aNumEq __xal_var_n (AVal.int 19)) then pem_checked_match_str_p fuel (AVal.u8vec buf) (AVal.int ls) (AVal.str [67, 69, 82, 84, 73, 70, 73, 67, 65, 84, 69, 32, 82, 69, 81, 85, 69, 83, 84]) (AVal.int 19) else AVal.nil) then AVal.int 4
         else if aTruth (if aTruth (aNumEq __xal_var_n (AVal.int 8)) then pem_checked_match_str_p fuel (AVal.u8vec buf) (AVal.int ls) (AVal.str [88, 53, 48, 57, 32, 67, 82, 76]) (AVal.int 8) else AVal.nil) then AVal.int 5
         else if aTruth (if aTruth (aNumEq __xal_var_n (AVal.int 21)) then pem_checked_match_str_p fuel (AVal.u8vec buf) (AVal.int ls) (AVal.str [69, 78, 67, 82, 89, 80, 84, 69, 68, 32, 80, 82, 73, 86, 65, 84, 69, 32, 75, 69, 89]) (AVal.int 21) else AVal.nil) then AVal.int 6
         else if aTruth (if aTruth (aNumEq __xal_var_n (AVal.int 15)) then pem_checked_match_str_p fuel (AVal.u8vec buf) (AVal.int ls) (AVal.str [82, 83, 65, 32, 80, 82, 73, 86, 65, 84, 69, 32, 75, 69, 89]) (AVal.int 15) else AVal.nil) then AVal.int 7
         else if aTruth (if aTruth (aNumEq __xal_var_n (AVal.int 14)) then pem_checked_match_str_p fuel (AVal.u8vec buf) (AVal.int ls) (AVal.str [69, 67, 32, 80, 82, 73, 86, 65, 84, 69, 32, 75, 69, 89]) (AVal.int 14) else AVal.nil) then AVal.int 8
         else AVal.int 9) = AVal.int lid ∧ 1 ≤ lid ∧ lid ≤ 9 := by
      dsimp only
      repeat (first | exact ⟨_, rfl, by omega, by omega⟩ | apply ite_aval_in_1_9)
    rcases hbody with ⟨lid, hlid, h1, h9⟩
    refine ⟨lid, ?_, h1, h9⟩
    rw [hlid]
    simp only [aRet61, show aIn61 (AVal.int lid) = true by simp only [aIn61, decide_eq_true_eq]; omega, ↓reduceIte]
  · intro mask lid hbad
    unfold pem_checked_pem_label_allowed_p_typed pem_checked_pem_label_mask_typed
    by_cases hm : mask < 0
    · simp only [hm, decide_true, Bool.true_or, ↓reduceDIte]
    · have hne : lid ≠ 1 ∧ lid ≠ 2 ∧ lid ≠ 3 ∧ lid ≠ 4 ∧ lid ≠ 5 ∧ lid ≠ 6 ∧ lid ≠ 7 ∧ lid ≠ 8 ∧ lid ≠ 9 := by omega
      simp only [hne.1, hne.2.1, hne.2.2.1, hne.2.2.2.1, hne.2.2.2.2.1,
                 hne.2.2.2.2.2.1, hne.2.2.2.2.2.2.1, hne.2.2.2.2.2.2.2.1, hne.2.2.2.2.2.2.2.2,
                 show (0 : Int) ≤ 0 by omega, decide_true, Bool.or_true, ↓reduceDIte]
  · intro lid
    unfold pem_checked_pem_label_allowed_p_typed pem_checked_pem_label_mask_typed
    by_cases h1 : lid = 1
    · subst h1; decide
    · by_cases h2 : lid = 2
      · subst h2; decide
      · by_cases h3 : lid = 3
        · subst h3; decide
        · by_cases h4 : lid = 4
          · subst h4; decide
          · by_cases h5 : lid = 5
            · subst h5; decide
            · by_cases h6 : lid = 6
              · subst h6; decide
              · by_cases h7 : lid = 7
                · subst h7; decide
                · by_cases h8 : lid = 8
                  · subst h8; decide
                  · by_cases h9 : lid = 9
                    · subst h9; decide
                    · simp only [h1, h2, h3, h4, h5, h6, h7, h8, h9,
                                 show (0 : Int) ≤ 0 by omega, decide_true, Bool.or_true, ↓reduceDIte]
  · intro lid h1 h9
    have hcases : lid = 1 ∨ lid = 2 ∨ lid = 3 ∨ lid = 4 ∨ lid = 5 ∨ lid = 6 ∨ lid = 7 ∨ lid = 8 ∨ lid = 9 := by omega
    rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
    all_goals
      refine ⟨by decide, by decide, ?_⟩
      intro lid2 hne
      by_cases c1 : lid2 = 1; · (subst c1; first | contradiction | decide)
      · by_cases c2 : lid2 = 2; · (subst c2; first | contradiction | decide)
        · by_cases c3 : lid2 = 3; · (subst c3; first | contradiction | decide)
          · by_cases c4 : lid2 = 4; · (subst c4; first | contradiction | decide)
            · by_cases c5 : lid2 = 5; · (subst c5; first | contradiction | decide)
              · by_cases c6 : lid2 = 6; · (subst c6; first | contradiction | decide)
                · by_cases c7 : lid2 = 7; · (subst c7; first | contradiction | decide)
                  · by_cases c8 : lid2 = 8; · (subst c8; first | contradiction | decide)
                    · by_cases c9 : lid2 = 9; · (subst c9; first | contradiction | decide)
                      · unfold pem_checked_pem_label_allowed_p_typed pem_checked_pem_label_mask_typed
                        simp only [c1, c2, c3, c4, c5, c6, c7, c8, c9,
                                   show (0 : Int) ≤ 0 by omega, decide_true, Bool.or_true, ↓reduceDIte]
  · intro buf pos end_ hsep
    unfold pem_checked_pem_label_valid_p_typed
    have hcond :
        (if _h : pos < 0 then true else if _h : end_ < 0 then true else if _h : pos ≥ end_ then true
         else if _h : end_ > aU8VecLenTyped buf then true else if _h : end_ - pos > 64 then true
         else if _h : pem_checked_get_u8_typed buf pos = 32 then true
         else decide (pem_checked_get_u8_typed buf pos = 45)) = true := by
      rcases hsep with h32 | h45
      · simp only [h32, ↓reduceDIte]; repeat (first | rfl | split)
      · simp only [h45, decide_true, ↓reduceDIte]; repeat (first | rfl | split)
    simp only [hcond, ↓reduceDIte]


/-- Universal label-allowlist rejection (`-8`) in `pem-validate`: whenever all prefix checks
    succeed and `pem-label-allowed? mask lid = false`, `pem-validate` universally returns `-8`. -/
theorem pem_validate_label_disallowed_universal
    (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der : Int)
    (hpos : aIn61 (AVal.int pos) = true) (hend : aIn61 (AVal.int end_) = true)
    (hfl : aIn61 (AVal.int flags) = true) (hmk : aIn61 (AVal.int mask) = true)
    (hmp : aIn61 (AVal.int max_pem) = true) (hmd : aIn61 (AVal.int max_der) = true)
    (hbad : aTruth (let __xal_or := aNot (pem_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_));
                    if aTruth __xal_or then __xal_or else
                    let __xal_or := aNot (pem_checked_pem_flags_valid_p (AVal.int flags));
                    if aTruth __xal_or then __xal_or else
                    let __xal_or := aLt (AVal.int max_pem) (AVal.int 0);
                    if aTruth __xal_or then __xal_or else aLt (AVal.int max_der) (AVal.int 0)) = false)
    (hpost : aTruth (if aTruth (aNot (pem_checked_flag_set_p (AVal.int flags) (AVal.int 2)))
                     then aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem) else AVal.nil) = false)
    (hne : aTruth (aNumEq (AVal.int pos) (AVal.int end_)) = false)
    (hcap_ne : let cap := if aTruth (aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem))
                          then aAdd (AVal.int pos) (AVal.int max_pem) else AVal.int end_
               aTruth (aNumEq (AVal.int pos) cap) = false)
    (hbs : let cap := if aTruth (aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem))
                      then aAdd (AVal.int pos) (AVal.int max_pem) else AVal.int end_
           let bs := if aTruth (pem_checked_flag_set_p (AVal.int flags) (AVal.int 1))
                     then pem_checked_find_begin fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_) cap (AVal.int flags)
                     else AVal.int pos
           aTruth (aLt bs (AVal.int 0)) = false)
    (hble : let cap := if aTruth (aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem))
                       then aAdd (AVal.int pos) (AVal.int max_pem) else AVal.int end_
            let bs := if aTruth (pem_checked_flag_set_p (AVal.int flags) (AVal.int 1))
                      then pem_checked_find_begin fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_) cap (AVal.int flags)
                      else AVal.int pos
            let ble := pem_checked_scan_line_end fuel (AVal.u8vec buf) bs (AVal.int end_) cap (AVal.int flags)
            aTruth (aLt ble (AVal.int 0)) = false ∧
            aTruth (aNot (pem_checked_has_begin_prefix_p (AVal.u8vec buf) bs ble)) = false ∧
            aTruth (let __xal_or := aLt (aSub ble bs) (AVal.int 17);
                    if aTruth __xal_or then __xal_or else aNot (pem_checked_has_5_hyphens_p (AVal.u8vec buf) (aSub ble (AVal.int 5)) ble)) = false ∧
            let lid := pem_checked_pem_classify_label fuel (AVal.u8vec buf) (aAdd bs (AVal.int 11)) (aSub ble (AVal.int 5))
            aTruth (aLt lid (AVal.int 0)) = false ∧
            aTruth (aNot (pem_checked_pem_label_allowed_p (AVal.int mask) lid)) = true) :
    pem_checked_pem_validate fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
      (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) = AVal.int (-8) := by
  unfold pem_checked_pem_validate pem_checked_pem_validate_into
  rw [meta_new_av_eq]
  rcases hble with ⟨hble0, hpre, hsuf, hlid0, hdis⟩
  simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy_true, aGuard,
             aI64VecLen, show aTruth (aLt (AVal.int (List.replicate 10 (-1 : Int)).length) (AVal.int 10)) = false by decide,
             Bool.false_eq_true, ↓reduceIte]
  rw [hbad, hpost]
  simp only [Bool.false_eq_true, ↓reduceIte]
  have hfb : pem_checked_pem_find_begin fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
      (AVal.int flags) (AVal.int max_pem) (AVal.int max_der) =
      aRet61 (if aTruth (pem_checked_flag_set_p (AVal.int flags) (AVal.int 1)) = true
              then pem_checked_find_begin fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
                (if aTruth (aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem)) = true
                 then aAdd (AVal.int pos) (AVal.int max_pem) else AVal.int end_)
                (AVal.int flags)
              else AVal.int pos) := by
    unfold pem_checked_pem_find_begin
    simp only [aIsU8Vec_u8vec, hpos, hend, hfl, hmp, hmd, aGuardTy_true, aGuard, hbad, hpost, hne,
               Bool.false_eq_true, ↓reduceIte]
    dsimp only at hcap_ne ⊢
    rw [hcap_ne]; simp only [Bool.false_eq_true, ↓reduceIte]
  have hbs61 : aIn61 (if aTruth (pem_checked_flag_set_p (AVal.int flags) (AVal.int 1)) = true
      then pem_checked_find_begin fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (if aTruth (aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem)) = true
         then aAdd (AVal.int pos) (AVal.int max_pem) else AVal.int end_)
        (AVal.int flags)
      else AVal.int pos) = true := by
    cases hb : aIn61 (if aTruth (pem_checked_flag_set_p (AVal.int flags) (AVal.int 1)) = true
        then pem_checked_find_begin fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
          (if aTruth (aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem)) = true
           then aAdd (AVal.int pos) (AVal.int max_pem) else AVal.int end_)
          (AVal.int flags)
        else AVal.int pos)
    · cases fuel with
      | zero => unfold pem_checked_scan_line_end at hble0; simp [aLt, aTruth] at hble0
      | succ f' =>
        unfold pem_checked_scan_line_end at hble0
        rw [hb] at hble0
        simp only [aIsU8Vec_u8vec, aGuardTy_true, aGuard, Bool.false_eq_true, ↓reduceIte, aLt, aTruth] at hble0
        cases hble0
    · rfl
  have hcap61 : aIn61 (if aTruth (aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem)) = true
      then aAdd (AVal.int pos) (AVal.int max_pem) else AVal.int end_) = true := by
    cases hc : aIn61 (if aTruth (aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem)) = true
        then aAdd (AVal.int pos) (AVal.int max_pem) else AVal.int end_)
    · cases fuel with
      | zero => unfold pem_checked_scan_line_end at hble0; simp [aLt, aTruth] at hble0
      | succ f' =>
        unfold pem_checked_scan_line_end at hble0
        rw [hbs61, hc] at hble0
        simp only [aIsU8Vec_u8vec, hend, aGuardTy_true, aGuard, Bool.false_eq_true, ↓reduceIte, aLt, aTruth] at hble0
        cases hble0
    · rfl
  rw [hfb]
  simp only [aRet61, hbs61, ↓reduceIte]
  dsimp only at hbs hble0 hpre hsuf hlid0 hdis ⊢
  rw [hbs]
  simp only [Bool.false_eq_true, ↓reduceIte]
  have hvbl : pem_checked_validate_begin_line fuel (AVal.u8vec buf)
      (if aTruth (pem_checked_flag_set_p (AVal.int flags) (AVal.int 1)) = true
       then pem_checked_find_begin fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
         (if aTruth (aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem)) = true
          then aAdd (AVal.int pos) (AVal.int max_pem) else AVal.int end_)
         (AVal.int flags)
       else AVal.int pos)
      (AVal.int end_)
      (if aTruth (aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem)) = true
       then aAdd (AVal.int pos) (AVal.int max_pem) else AVal.int end_)
      (AVal.int flags) (AVal.int mask) = AVal.int (-8) := by
    unfold pem_checked_validate_begin_line
    simp only [aIsU8Vec_u8vec, hbs61, hend, hcap61, hfl, hmk, aGuardTy_true, aGuard,
               hble0, hpre, hsuf, hlid0, hdis, Bool.false_eq_true, ↓reduceIte]
    rfl
  rw [hvbl]
  simp only [aLt, show ((-8 : Int) < 0) by omega, decide_true, aTruth_aBool_true, ↓reduceIte]
  rw [meta_fail_av_isI64Vec _ (by simp) (-8) (by decide), aGuardTy_true, meta_fail_av_rc _ (by simp) (-8) (by decide)]
  simp only [aRet61, show aIn61 (AVal.int (-8)) = true by decide, ↓reduceIte]

/-- Universal 61-bit fixnum range safety (`max-fixnum = 1152921504606846975`) on `add-bounded`,
    `b64-decoded-len`, and `pem-encode-size`:
    - None of the three functions can ever overflow `max-fixnum`.
    - `add-bounded` returns `-1` iff `a < 0 ∨ b < 0 ∨ a + b > max-fixnum`.
    - `b64-decoded-len` returns `-1` on invalid lengths/pads and at/above the `max-fixnum` boundary.
    - `pem-encode-size` returns `-1` on invalid label/DER lengths and explicitly returns `-1` at
      `der_len = max-fixnum` (`1152921504606846975`), never overflowing. -/
theorem pem_61bit_fixnum_range_safety_universal :
    pem_checked_max_fixnum_typed = 1152921504606846975 ∧
    (∀ a b : Int,
      pem_checked_add_bounded_typed a b ≤ pem_checked_max_fixnum_typed ∧
      ((a < 0 ∨ b < 0 ∨ a + b > pem_checked_max_fixnum_typed) →
        pem_checked_add_bounded_typed a b = -1) ∧
      (0 ≤ a → 0 ≤ b → a + b ≤ pem_checked_max_fixnum_typed →
        pem_checked_add_bounded_typed a b = a + b)) ∧
    (∀ b64_len pad : Int,
      pem_checked_b64_decoded_len_typed b64_len pad ≤ pem_checked_max_fixnum_typed ∧
      ((b64_len < 4 ∨ b64_len > pem_checked_max_fixnum_typed ∨
        Int.fmod b64_len 4 ≠ 0 ∨ pad < 0 ∨ pad > 2) →
        pem_checked_b64_decoded_len_typed b64_len pad = -1)) ∧
    (∀ pad : Int,
      pem_checked_b64_decoded_len_typed pem_checked_max_fixnum_typed pad = -1 ∧
      pem_checked_b64_decoded_len_typed (pem_checked_max_fixnum_typed + 1) pad = -1) ∧
    (∀ label_len der_len : Int,
      pem_checked_pem_encode_size_typed label_len der_len ≤ pem_checked_max_fixnum_typed ∧
      ((label_len < 1 ∨ label_len > 64 ∨ der_len < 1 ∨ der_len > pem_checked_max_fixnum_typed) →
        pem_checked_pem_encode_size_typed label_len der_len = -1)) ∧
    (∀ label_len : Int,
      pem_checked_pem_encode_size_typed label_len pem_checked_max_fixnum_typed = -1) := by
  have hadd : ∀ a b : Int,
      pem_checked_add_bounded_typed a b ≤ pem_checked_max_fixnum_typed ∧
      ((a < 0 ∨ b < 0 ∨ a + b > pem_checked_max_fixnum_typed) →
        pem_checked_add_bounded_typed a b = -1) ∧
      (0 ≤ a → 0 ≤ b → a + b ≤ pem_checked_max_fixnum_typed →
        pem_checked_add_bounded_typed a b = a + b) := by
    intro a b
    unfold pem_checked_add_bounded_typed pem_checked_max_fixnum_typed
    by_cases ha : a < 0
    · simp only [ha, ↓reduceDIte]; refine ⟨by omega, fun _ => trivial, fun h _ _ => by omega⟩
    · by_cases hb : b < 0
      · simp only [ha, hb, ↓reduceDIte]; refine ⟨by omega, fun _ => trivial, fun _ h _ => by omega⟩
      · by_cases hov : a > 1152921504606846975 - b
        · simp only [ha, hb, show decide (a > 1152921504606846975 - b) = true by
                       simp only [decide_eq_true_eq]; omega, ↓reduceDIte]
          refine ⟨by omega, fun _ => trivial, fun _ _ h => by omega⟩
        · simp only [ha, hb, show decide (a > 1152921504606846975 - b) = false by
                       simp only [decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]
          refine ⟨by omega, fun h => by rcases h with h | h | h <;> first | contradiction | omega, fun _ _ _ => trivial⟩
  have hb64 : ∀ b64_len pad : Int,
      pem_checked_b64_decoded_len_typed b64_len pad ≤ pem_checked_max_fixnum_typed ∧
      ((b64_len < 4 ∨ b64_len > pem_checked_max_fixnum_typed ∨
        Int.fmod b64_len 4 ≠ 0 ∨ pad < 0 ∨ pad > 2) →
        pem_checked_b64_decoded_len_typed b64_len pad = -1) := by
    intro b64_len pad
    unfold pem_checked_b64_decoded_len_typed pem_checked_max_fixnum_typed
    by_cases h1 : b64_len < 4
    · simp only [h1, ↓reduceDIte]; exact ⟨by omega, fun _ => trivial⟩
    · by_cases h2 : b64_len > 1152921504606846975
      · simp only [h1, h2, ↓reduceDIte]; exact ⟨by omega, fun _ => trivial⟩
      · by_cases h3 : (!decide (Int.fmod b64_len 4 = 0)) = true
        · simp only [h1, h2, h3, ↓reduceDIte]; exact ⟨by omega, fun _ => trivial⟩
        · by_cases h4 : pad < 0
          · simp only [h1, h2, h3, h4, Bool.false_eq_true, ↓reduceDIte]; exact ⟨by omega, fun _ => trivial⟩
          · by_cases h5 : pad > 2
            · simp only [h1, h2, h3, h4, show decide (pad > 2) = true by
                           simp only [decide_eq_true_eq]; omega, Bool.false_eq_true, ↓reduceDIte]
              exact ⟨by omega, fun _ => trivial⟩
            · simp only [h1, h2, h3, h4, show decide (pad > 2) = false by
                           simp only [decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]
              simp only [Bool.not_eq_true', decide_eq_false_iff_not, Decidable.not_not] at h3
              constructor
              · simp only [Int.fdiv_eq_ediv]; omega
              · intro hbad; rcases hbad with h | h | h | h | h
                · contradiction
                · contradiction
                · exact absurd h3 h
                · contradiction
                · omega
  refine ⟨rfl, hadd, hb64, ?_, ?_, ?_⟩
  · intro pad
    exact ⟨(hb64 pem_checked_max_fixnum_typed pad).2 (Or.inr (Or.inr (Or.inl (by decide)))),
           (hb64 (pem_checked_max_fixnum_typed + 1) pad).2 (Or.inr (Or.inl (by unfold pem_checked_max_fixnum_typed; omega)))⟩
  · intro label_len der_len
    unfold pem_checked_pem_encode_size_typed
    by_cases h1 : label_len < 1
    · simp only [h1, ↓reduceDIte]; exact ⟨by unfold pem_checked_max_fixnum_typed; omega, fun _ => trivial⟩
    · by_cases h2 : label_len > 64
      · simp only [h1, h2, ↓reduceDIte]; exact ⟨by unfold pem_checked_max_fixnum_typed; omega, fun _ => trivial⟩
      · by_cases h3 : der_len < 1
        · simp only [h1, h2, h3, ↓reduceDIte]; exact ⟨by unfold pem_checked_max_fixnum_typed; omega, fun _ => trivial⟩
        · by_cases h4 : der_len > pem_checked_max_fixnum_typed
          · simp only [h1, h2, h3, show decide (der_len > pem_checked_max_fixnum_typed) = true by
                         simp only [decide_eq_true_eq]; omega, ↓reduceDIte]
            exact ⟨by unfold pem_checked_max_fixnum_typed; omega, fun _ => trivial⟩
          · simp only [h1, h2, h3, show decide (der_len > pem_checked_max_fixnum_typed) = false by
                         simp only [decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]
            constructor
            · generalize (if _h : Int.fmod der_len 3 = 0 then Int.fdiv der_len 3 else Int.fdiv der_len 3 + 1) = groups
              by_cases hg : groups > Int.fdiv pem_checked_max_fixnum_typed 4
              · simp only [hg, ↓reduceDIte]; unfold pem_checked_max_fixnum_typed; omega
              · simp only [hg, ↓reduceDIte]; exact (hadd _ _).1
            · intro hbad; rcases hbad with h | h | h | h <;> first | contradiction | omega
  · intro label_len
    unfold pem_checked_pem_encode_size_typed pem_checked_max_fixnum_typed
    by_cases h1 : label_len < 1
    · simp only [h1, ↓reduceDIte]
    · by_cases h2 : label_len > 64
      · simp only [h1, h2, ↓reduceDIte]
      · simp only [h1, h2, show ¬ ((1152921504606846975 : Int) < 1) by omega,
                   show decide ((1152921504606846975 : Int) > 1152921504606846975) = false by decide,
                   Bool.false_eq_true, ↓reduceDIte]
        have hgt : (if _h : Int.fmod 1152921504606846975 3 = 0 then Int.fdiv 1152921504606846975 3
                    else Int.fdiv 1152921504606846975 3 + 1) > Int.fdiv 1152921504606846975 4 := by decide
        simp only [hgt, ↓reduceDIte]

/-- Universal resource-cap monotonicity (`-13`):
    - Whenever `FLAG-ALLOW-POST-TEXT` (`bit 2`) is clear and `end_ - pos > max_pem`, `pem-validate`
      universally returns `-13`.
    - Whenever `max_pem = 0` and `pos < end_`, `pem-validate` universally returns `-13`.
    - In `validate-end-line`, tightening `max_der1 ≤ max_der2` preserves `-13` cap rejection
      monotonically.
    - In `scan-body-into`, any `-----` boundary split across `cap < end_` (`has-5-hyphens?` false
      within `cap` and true within `end_`) returns `pem-meta-rc = -13`. -/
theorem pem_cap_monotonicity_universal :
    (∀ (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der : Int),
      aIn61 (AVal.int pos) = true → aIn61 (AVal.int end_) = true →
      aIn61 (AVal.int flags) = true → aIn61 (AVal.int mask) = true →
      aIn61 (AVal.int max_pem) = true → aIn61 (AVal.int max_der) = true →
      aTruth (pem_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_)) = true →
      aTruth (pem_checked_pem_flags_valid_p (AVal.int flags)) = true →
      0 ≤ max_pem → 0 ≤ max_der →
      pem_checked_flag_set_p (AVal.int flags) (AVal.int 2) = AVal.nil →
      end_ - pos > max_pem →
      pem_checked_pem_validate fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) = AVal.int (-13)) ∧
    (∀ (fuel : Nat) (buf : List Int) (pos end_ flags mask max_der : Int),
      aIn61 (AVal.int pos) = true → aIn61 (AVal.int end_) = true →
      aIn61 (AVal.int flags) = true → aIn61 (AVal.int mask) = true →
      aIn61 (AVal.int max_der) = true →
      aTruth (pem_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_)) = true →
      aTruth (pem_checked_pem_flags_valid_p (AVal.int flags)) = true →
      0 ≤ max_der → pos < end_ →
      pem_checked_pem_validate fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int mask) (AVal.int 0) (AVal.int max_der) = AVal.int (-13)) ∧
    (∀ (buf : List Int) (cur le end_ ls label_end st b64_cnt flags max_der1 max_der2 : Int),
      max_der1 ≤ max_der2 →
      pem_checked_validate_end_line_typed buf cur le end_ ls label_end st b64_cnt flags max_der2 = -13 →
      pem_checked_validate_end_line_typed buf cur le end_ ls label_end st b64_cnt flags max_der1 = -13) ∧
    (∀ (fuel : Nat) (buf : List Int) (cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev rem : Int)
      (mt : List Int),
      aIn61 (AVal.int cur) = true → aIn61 (AVal.int end_) = true → aIn61 (AVal.int cap) = true →
      aIn61 (AVal.int flags) = true → aIn61 (AVal.int max_der) = true → aIn61 (AVal.int bs) = true →
      aIn61 (AVal.int lid) = true → aIn61 (AVal.int ls) = true → aIn61 (AVal.int le_) = true →
      aIn61 (AVal.int body_s) = true → aIn61 (AVal.int st) = true → aIn61 (AVal.int cnt) = true →
      aIn61 (AVal.int lines) = true → aIn61 (AVal.int prev) = true → aIn61 (AVal.int rem) = true →
      10 ≤ mt.length → cur < cap → cap < end_ → rem > 0 →
      pem_checked_has_5_hyphens_p (AVal.u8vec buf) (AVal.int cur) (AVal.int cap) = AVal.nil →
      aTruth (pem_checked_has_5_hyphens_p (AVal.u8vec buf) (AVal.int cur) (AVal.int end_)) = true →
      pem_checked_pem_meta_rc
        (pem_checked_scan_body_into (fuel + 2) (AVal.u8vec buf) (AVal.int cur) (AVal.int end_)
          (AVal.int cap) (AVal.int flags) (AVal.int max_der) (AVal.int bs) (AVal.int lid)
          (AVal.int ls) (AVal.int le_) (AVal.int body_s) (AVal.int st) (AVal.int cnt)
          (AVal.int lines) (AVal.int prev) (AVal.i64vec mt) (AVal.int rem)) = AVal.int (-13)) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro fuel buf pos end_ flags mask max_pem max_der hpos hend hfl hmk hmp hmd hcb hfv hmp0 hmd0 hnf2 hgt
    have htr_t : aTruth (AVal.sym "t") = true := rfl
    have hnot_cb : aTruth (aNot (pem_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_))) = false := by
      cases h : pem_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_)
      all_goals (try rw [h] at hcb; try simp [aTruth, aNot] at hcb ⊢)
    have hnot_fl : aTruth (aNot (pem_checked_pem_flags_valid_p (AVal.int flags))) = false := by
      cases h : pem_checked_pem_flags_valid_p (AVal.int flags)
      all_goals (try rw [h] at hfv; try simp [aTruth, aNot] at hfv ⊢)
    unfold pem_checked_pem_validate
    simp only [aIsU8Vec_u8vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy_true, aGuard, ↓reduceIte]
    rw [hnot_cb, hnot_fl, hnf2]
    simp only [aNot, aSub, aLt, aGt, show ¬ (max_pem < 0) by omega, show ¬ (max_der < 0) by omega,
               show end_ - pos > max_pem by omega,
               decide_true, decide_false, aTruth_aBool_true, aTruth_aBool_false, htr_t, Bool.false_eq_true, ↓reduceIte]
    rfl
  · intro fuel buf pos end_ flags mask max_der hpos hend hfl hmk hmd hcb hfv hmd0 hlt
    have hnot_cb : aTruth (aNot (pem_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_))) = false := by
      cases h : pem_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_)
      all_goals (try rw [h] at hcb; try simp [aTruth, aNot] at hcb ⊢)
    have hnot_fl : aTruth (aNot (pem_checked_pem_flags_valid_p (AVal.int flags))) = false := by
      cases h : pem_checked_pem_flags_valid_p (AVal.int flags)
      all_goals (try rw [h] at hfv; try simp [aTruth, aNot] at hfv ⊢)
    have h0_61 : aIn61 (AVal.int 0) = true := by decide
    unfold pem_checked_pem_validate
    simp only [aIsU8Vec_u8vec, hpos, hend, hfl, hmk, h0_61, hmd, aGuardTy_true, aGuard, ↓reduceIte]
    rw [hnot_cb, hnot_fl]
    simp only [aSub, aLt, aGt, show ¬ ((0 : Int) < 0) by omega, show ¬ (max_der < 0) by omega,
               show end_ - pos > 0 by omega,
               decide_true, decide_false, aTruth_aBool_true, aTruth_aBool_false, Bool.false_eq_true, ↓reduceIte]
    by_cases hf2 : aTruth (aNot (pem_checked_flag_set_p (AVal.int flags) (AVal.int 2))) = true
    · simp only [hf2, aTruth_aBool_true, ↓reduceIte]; rfl
    · simp only [hf2, Bool.false_eq_true, show aTruth AVal.nil = false by rfl, ↓reduceIte]
      unfold pem_checked_pem_validate_into
      rw [meta_new_av_eq]
      have hfb : pem_checked_pem_find_begin fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
          (AVal.int flags) (AVal.int 0) (AVal.int max_der) = AVal.int (-13) := by
        unfold pem_checked_pem_find_begin
        simp only [aIsU8Vec_u8vec, hpos, hend, hfl, h0_61, hmd, aGuardTy_true, aGuard, ↓reduceIte]
        rw [hnot_cb, hnot_fl]
        simp only [hf2, aSub, aAdd, aLt, aGt, aNumEq, Int.add_zero,
                   show ¬ ((0 : Int) < 0) by omega, show ¬ (max_der < 0) by omega,
                   show ¬ (pos = end_) by omega, show end_ - pos > 0 by omega,
                   decide_true, decide_false, aTruth_aBool_true, aTruth_aBool_false,
                   show aTruth AVal.nil = false by rfl, Bool.false_eq_true, ↓reduceIte]; rfl
      simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, hpos, hend, hfl, hmk, h0_61, hmd, aGuardTy_true, aGuard,
                 aI64VecLen, show aTruth (aLt (AVal.int (List.replicate 10 (-1 : Int)).length) (AVal.int 10)) = false by decide,
                 Bool.false_eq_true, ↓reduceIte]
      rw [hfb]
      simp only [aLt, show ((-13 : Int) < 0) by omega, decide_true, aTruth_aBool_true, ↓reduceIte]
      rw [meta_fail_av_isI64Vec _ (by simp) (-13) (by decide), aGuardTy_true, meta_fail_av_rc _ (by simp) (-13) (by decide)]
      rfl
  · intro buf cur le end_ ls label_end st b64_cnt flags max_der1 max_der2 hle h13
    unfold pem_checked_validate_end_line_typed at h13 ⊢
    by_cases c1 : (if _h : le - cur < 15 then true else if _h : (!pem_checked_has_end_prefix_p_typed buf cur le) = true then true else if _h : (!pem_checked_has_5_hyphens_p_typed buf (le - 5) le) = true then true else !pem_checked_pem_label_valid_p_typed buf (cur + 9) (le - 5)) = true
    · simp only [c1, ↓reduceDIte] at h13; omega
    · simp only [c1, Bool.false_eq_true, ↓reduceDIte] at h13 ⊢
      by_cases c2 : (!pem_checked_pem_bytes_eq_p_typed buf ls label_end (cur + 9) (le - 5)) = true
      · simp only [c2, ↓reduceDIte] at h13; omega
      · simp only [c2, Bool.false_eq_true, ↓reduceDIte] at h13 ⊢
        by_cases c3 : (decide (b64_cnt ≤ 0) || !decide (Int.fmod st 4 = 0)) = true
        · simp only [c3, ↓reduceDIte] at h13; omega
        · simp only [c3, Bool.false_eq_true, ↓reduceDIte] at h13 ⊢
          generalize pem_checked_b64_decoded_len_typed b64_cnt
            (if _h : Int.fmod (Int.fdiv st 4) 4 = 0 then 0
             else if _h : Int.fmod (Int.fdiv st 4) 4 = 3 then 1
             else if _h : Int.fmod (Int.fdiv st 4) 4 = 2 then 2 else -1) = dlen at h13 ⊢
          by_cases c4 : dlen < 1
          · simp only [c4, ↓reduceDIte] at h13; omega
          · simp only [c4, ↓reduceDIte] at h13 ⊢
            by_cases c5 : dlen > max_der2
            · simp only [show dlen > max_der1 by omega, ↓reduceDIte]
            · simp only [c5, ↓reduceDIte] at h13
              by_cases c6 : ((!pem_checked_flag_set_p_typed flags 2) && decide (pem_checked_line_next_typed buf le end_ < end_)) = true
              · simp only [c6, ↓reduceDIte] at h13; omega
              · simp only [c6, Bool.false_eq_true, ↓reduceDIte] at h13; omega
  · intro fuel buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev rem mt
      hcur hend hcap hfl hmd hbs hlid hls hle hbod hst hcnt hlin hprv hrem hmt hlt hce hpos h5c h5e
    have hstep : pem_checked_scan_body_step (fuel + 1) (AVal.u8vec buf) (AVal.int cur) (AVal.int end_)
        (AVal.int cap) (AVal.int flags) (AVal.int st) (AVal.int prev) = AVal.int (-13) := by
      unfold pem_checked_scan_body_step
      simp only [aIsU8Vec_u8vec, hcur, hend, hcap, hfl, hst, hprv, aGuardTy_true, aGuard,
                 aLt, hce, h5e, decide_true, aTruth_aBool_true, aRet61, show aIn61 (AVal.int (-13)) = true by decide, ↓reduceIte]
    unfold pem_checked_scan_body_into
    simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, hcur, hend, hcap, hfl, hmd, hbs, hlid, hls, hle, hbod, hst,
               hcnt, hlin, hprv, hrem, aGuardTy_true, aGuard, aGe, aLe, aLt,
               show ¬ (cur ≥ cap) by omega, show ¬ (rem ≤ 0) by omega, h5c, hstep,
               show ((-13 : Int) < 0) by omega,
               decide_true, decide_false, aTruth_aBool_true, aTruth_aBool_false, Bool.false_eq_true,
               show aTruth AVal.nil = false by rfl, ↓reduceIte]
    rw [meta_fail_av_isI64Vec mt hmt (-13) (by decide)]
    simp only [aGuardTy_true, meta_fail_av_rc mt hmt (-13) (by decide)]

/-- Universal error-unchanged destination safety on `pem-encode-into`: whenever `pem-encode-check`
    returns `< 0` (invalid label, bad span, empty DER, overflow, or insufficient `dst` space),
    `pem-encode-into` returns `dst` completely unchanged. -/
theorem pem_encode_into_error_unchanged_universal
    (fuel : Nat) (label der : List Int) (der_pos der_len : Int) (dst : List Int) (dst_off : Int)
    (hdp : aIn61 (AVal.int der_pos) = true) (hdl : aIn61 (AVal.int der_len) = true)
    (hdo : aIn61 (AVal.int dst_off) = true)
    (herr : aTruth (aLt (pem_checked_pem_encode_check fuel (AVal.u8vec label) (AVal.u8vec der)
                          (AVal.int der_pos) (AVal.int der_len) (aU8VecLen (AVal.u8vec dst))
                          (AVal.int dst_off)) (AVal.int 0)) = true) :
    pem_checked_pem_encode_into fuel (AVal.u8vec label) (AVal.u8vec der)
      (AVal.int der_pos) (AVal.int der_len) (AVal.u8vec dst) (AVal.int dst_off) = AVal.u8vec dst := by
  unfold pem_checked_pem_encode_into
  simp only [aIsU8Vec, hdp, hdl, hdo, aGuardTy, aGuard, herr, ↓reduceIte]

private theorem aGuard_eq_i64vec {b : Bool} {v : AVal} {xs : List Int}
    (h : aGuard b v = AVal.i64vec xs) : b = true ∧ v = AVal.i64vec xs := by
  cases b
  · simp only [aGuard, Bool.false_eq_true, ↓reduceIte] at h; cases h
  · simp only [aGuard, ↓reduceIte] at h; exact ⟨rfl, h⟩

private theorem aGuardTy_i64vec_eq {v : AVal} {xs : List Int}
    (hno_forge : ∀ w, aIsI64Vec (aUnmodelled "type" w) = false)
    (h : aGuardTy (aIsI64Vec v) v v = AVal.i64vec xs) : v = AVal.i64vec xs := by
  cases hb : aIsI64Vec v
  · simp only [aGuardTy, hb, Bool.false_eq_true, ↓reduceIte] at h
    have hf := hno_forge (AVal.pair v v)
    rw [h] at hf; simp [aIsI64Vec] at hf
  · simp only [aGuardTy, hb, ↓reduceIte] at h; exact h

private theorem line_next_av_nonneg (buf : List Int) (le end_ : Int) (hle : 0 ≤ le) (hend : 0 ≤ end_)
    (hle61 : aIn61 (AVal.int le) = true) (hend61 : aIn61 (AVal.int end_) = true) :
    ∀ n : Int, pem_checked_line_next (AVal.u8vec buf) (AVal.int le) (AVal.int end_) = AVal.int n → 0 ≤ n := by
  intro n heq
  unfold pem_checked_line_next at heq
  simp only [aIsU8Vec_u8vec, hle61, hend61, aGuardTy_true, aGuard, ↓reduceIte] at heq
  have hveq : ∀ x : AVal, aRet61 x = AVal.int n → x = AVal.int n := by
    intro x hx; unfold aRet61 at hx
    by_cases h : aIn61 x = true
    · simp only [h, ↓reduceIte] at hx; exact hx
    · simp only [h, Bool.false_eq_true, ↓reduceIte] at hx; cases hx
  have hv := hveq _ heq
  by_cases c1 : aTruth (aGe (AVal.int le) (AVal.int end_)) = true
  · simp only [c1, ↓reduceIte] at hv; cases hv; exact hend
  · simp only [c1, Bool.false_eq_true, ↓reduceIte] at hv
    by_cases c2 : aTruth (aNumEq (pem_checked_get_u8 (AVal.u8vec buf) (AVal.int le)) (AVal.int 10)) = true
    · simp only [c2, ↓reduceIte, aAdd] at hv; cases hv; omega
    · simp only [c2, Bool.false_eq_true, ↓reduceIte] at hv
      by_cases c3 : aTruth (aNumEq (pem_checked_get_u8 (AVal.u8vec buf) (AVal.int le)) (AVal.int 13)) = true
      · simp only [c3, ↓reduceIte, aAdd] at hv; cases hv; omega
      · simp only [c3, Bool.false_eq_true, ↓reduceIte] at hv; cases hv; exact hle

private theorem scan_body_decode_err_neg_av (fuel : Nat) :
    ∀ (buf : List Int) (cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev : AVal)
      (tail_l dst_avail rem : Int) (mt : List Int) (m_out : List Int),
      10 ≤ mt.length →
      aIn61 (AVal.int dst_avail) = true →
      (∀ e : Int, end_ = AVal.int e → 0 ≤ e) →
      0 ≤ tail_l → (0 ≤ rem → tail_l + rem < aFxHalf) → (rem < 0 → tail_l < aFxHalf) →
      (∀ w, aIsI64Vec (aUnmodelled "type" w) = false) →
      pem_checked_scan_body_into fuel (AVal.u8vec buf) cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev (AVal.i64vec mt) (AVal.int rem) = AVal.i64vec m_out →
      (aTruth (aLt (pem_checked_pem_meta_rc (AVal.i64vec m_out)) (AVal.int 0)) = true ∨
       aTruth (aLt (pem_checked_get_i64 (AVal.i64vec m_out) (AVal.int 6)) (AVal.int 1)) = true ∨
       aTruth (aGt (pem_checked_get_i64 (AVal.i64vec m_out) (AVal.int 6)) (AVal.int dst_avail)) = true) →
      pem_checked_scan_body_decode fuel (AVal.u8vec buf) cur end_ cap flags max_der ls le_ (AVal.int tail_l) st cnt prev (AVal.int dst_avail) (AVal.int rem) = AVal.int (-1) := by
  induction fuel with
  | zero =>
    intro _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ heq _
    unfold pem_checked_scan_body_into at heq; cases heq
  | succ f ih =>
    intro buf cur end_ cap flags max_der bs lid ls le_ body_s st cnt lines prev tail_l dst_avail rem mt m_out
      hmt hda61 hend_nn htl0 htl_pos htl_neg hno_forge heq herr
    have htl61 : aIn61 (AVal.int tail_l) = true := by
      simp only [aIn61, decide_eq_true_eq]
      by_cases hr : 0 ≤ rem
      · have := htl_pos hr; simp only [aFxHalf] at this; omega
      · have := htl_neg (by omega); simp only [aFxHalf] at this; omega
    unfold pem_checked_scan_body_into at heq
    simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, aGuardTy_true] at heq
    obtain ⟨hcur61, heq⟩ := aGuard_eq_i64vec heq
    obtain ⟨hend61, heq⟩ := aGuard_eq_i64vec heq
    obtain ⟨hcap61, heq⟩ := aGuard_eq_i64vec heq
    obtain ⟨hfl61, heq⟩ := aGuard_eq_i64vec heq
    obtain ⟨hmd61, heq⟩ := aGuard_eq_i64vec heq
    obtain ⟨hbs61, heq⟩ := aGuard_eq_i64vec heq
    obtain ⟨hlid61, heq⟩ := aGuard_eq_i64vec heq
    obtain ⟨hls61, heq⟩ := aGuard_eq_i64vec heq
    obtain ⟨hle61, heq⟩ := aGuard_eq_i64vec heq
    obtain ⟨hbod61, heq⟩ := aGuard_eq_i64vec heq
    obtain ⟨hst61, heq⟩ := aGuard_eq_i64vec heq
    obtain ⟨hcnt61, heq⟩ := aGuard_eq_i64vec heq
    obtain ⟨hlin61, heq⟩ := aGuard_eq_i64vec heq
    obtain ⟨hprv61, heq⟩ := aGuard_eq_i64vec heq
    obtain ⟨hrem61, heq⟩ := aGuard_eq_i64vec heq
    have heq := aGuardTy_i64vec_eq hno_forge heq
    unfold pem_checked_scan_body_decode
    simp only [aIsU8Vec_u8vec, hcur61, hend61, hcap61, hfl61, hmd61, hls61, hle61,
               htl61, hst61, hcnt61, hprv61, hda61, hrem61, aGuardTy_true, aGuard, ↓reduceIte]
    by_cases c1 : aTruth (aGe cur cap) = true
    · simp only [c1, ↓reduceIte]; rfl
    · simp only [c1, Bool.false_eq_true, ↓reduceIte] at heq ⊢
      by_cases c2 : aTruth (aLe (AVal.int rem) (AVal.int 0)) = true
      · simp only [c2, ↓reduceIte]; rfl
      · simp only [c2, Bool.false_eq_true, ↓reduceIte] at heq ⊢
        have hrem_pos : 0 < rem := by
          by_cases hr : rem ≤ 0
          · simp only [aLe, hr, decide_true, aTruth_aBool_true] at c2; exact absurd trivial c2
          · omega
        by_cases c3 : aTruth (pem_checked_has_5_hyphens_p (AVal.u8vec buf) cur cap) = true
        · simp only [c3, ↓reduceIte] at heq ⊢
          generalize hle_eq : pem_checked_scan_line_end f (AVal.u8vec buf) cur end_ cap flags = le at heq ⊢
          by_cases c4 : aTruth (aLt le (AVal.int 0)) = true
          · simp only [c4, ↓reduceIte]; rfl
          · simp only [c4, Bool.false_eq_true, ↓reduceIte] at heq ⊢
            generalize hd_eq : pem_checked_validate_end_line f (AVal.u8vec buf) cur le end_ ls le_ st cnt flags max_der = dlen at heq ⊢
            by_cases c5 : aTruth (aLt dlen (AVal.int 0)) = true
            · cases dlen with
              | int d =>
                have hdlt0 : d < 0 := by
                  by_cases h : d < 0
                  · exact h
                  · simp only [aLt, h, decide_false, aTruth_aBool_false] at c5; cases c5
                simp only [aLt, show d < 1 by omega, decide_true, aTruth_aBool_true, ↓reduceIte]; rfl
              | _ =>
                simp only [aLt, show aTruth (AVal.err "type") = true by rfl, ↓reduceIte]; rfl
            · simp only [c5, Bool.false_eq_true, ↓reduceIte] at heq
              cases dlen with
              | int d =>
                by_cases hbad : aTruth (let __xal_or := aLt (AVal.int d) (AVal.int 1); if aTruth __xal_or then __xal_or else aGt (AVal.int d) (AVal.int dst_avail)) = true
                · simp only [hbad, ↓reduceIte]; rfl
                · exfalso
                  have hd1 : 1 ≤ d ∧ d ≤ dst_avail := by
                    by_cases hlt1 : d < 1
                    · simp only [aLt, hlt1, decide_true, aTruth_aBool_true, ↓reduceIte] at hbad; exact absurd trivial hbad
                    · simp only [aLt, hlt1, decide_false, aTruth_aBool_false, Bool.false_eq_true, ↓reduceIte] at hbad
                      by_cases hgt : d > dst_avail
                      · simp only [aGt, hgt, decide_true, aTruth_aBool_true, ↓reduceIte] at hbad; exact absurd trivial hbad
                      · omega
                  have hle_nn : ∃ le_n : Int, le = AVal.int le_n ∧ 0 ≤ le_n := by
                    cases le with
                    | int le_n =>
                      have : ¬ (le_n < 0) := by
                        intro hlt; simp only [aLt, hlt, decide_true, aTruth_aBool_true] at c4; exact c4 trivial
                      exact ⟨le_n, rfl, by omega⟩
                    | _ => simp only [aLt, show aTruth (AVal.err "type") = true by rfl] at c4; exact absurd trivial c4
                  obtain ⟨le_n, rfl, hle_n0⟩ := hle_nn
                  cases end_ with
                  | int end_n =>
                    have hend_n0 : 0 ≤ end_n := hend_nn end_n rfl
                    have heq_orig := heq
                    unfold pem_checked_meta_write at heq
                    simp only [aIsI64Vec_i64vec, aGuardTy_true] at heq
                    obtain ⟨hele61, heq⟩ := aGuard_eq_i64vec heq
                    obtain ⟨_, heq⟩ := aGuard_eq_i64vec heq
                    obtain ⟨_, heq⟩ := aGuard_eq_i64vec heq
                    obtain ⟨_, heq⟩ := aGuard_eq_i64vec heq
                    obtain ⟨_, heq⟩ := aGuard_eq_i64vec heq
                    obtain ⟨_, heq⟩ := aGuard_eq_i64vec heq
                    obtain ⟨hd61, heq⟩ := aGuard_eq_i64vec heq
                    obtain ⟨_, heq⟩ := aGuard_eq_i64vec heq
                    obtain ⟨_, heq⟩ := aGuard_eq_i64vec heq
                    obtain ⟨_, _⟩ := aGuard_eq_i64vec heq
                    cases hele_v : pem_checked_line_next (AVal.u8vec buf) (AVal.int le_n) (AVal.int end_n) with
                    | int ele_n =>
                      rw [hele_v] at hele61
                      have hle_n61 : aIn61 (AVal.int le_n) = true := by
                        unfold pem_checked_line_next at hele_v
                        simp only [aIsU8Vec_u8vec, aGuardTy_true] at hele_v
                        cases hb : aIn61 (AVal.int le_n)
                        · simp only [hb, aGuard, Bool.false_eq_true, ↓reduceIte] at hele_v; cases hele_v
                        · rfl
                      have hele_n0 : 0 ≤ ele_n := line_next_av_nonneg buf le_n end_n hle_n0 hend_n0 hle_n61 hend61 ele_n hele_v
                      cases lid with | int lid_n => ?_ | _ => simp [aIn61] at hlid61
                      cases ls with | int ls_n => ?_ | _ => simp [aIn61] at hls61
                      cases le_ with | int le__n => ?_ | _ => simp [aIn61] at hle61
                      cases body_s with | int bod_n => ?_ | _ => simp [aIn61] at hbod61
                      cases cur with | int cur_n => ?_ | _ => simp [aIn61] at hcur61
                      cases lines with | int lin_n => ?_ | _ => simp [aIn61] at hlin61
                      cases bs with | int bs_n => ?_ | _ => simp [aIn61] at hbs61
                      obtain ⟨mw, hmw_eq, hmw_len, hmw_ref⟩ := meta_write_av_eq mt hmt ele_n lid_n ls_n le__n bod_n cur_n d lin_n bs_n ele_n hele61 hlid61 hls61 hle61 hbod61 hcur61 hd61 hlin61 hbs61 hele61
                      rw [hele_v] at heq_orig
                      rw [hmw_eq] at heq_orig; cases heq_orig
                      have hrc_eq : pem_checked_pem_meta_rc (AVal.i64vec m_out) = AVal.int ele_n := by
                        unfold pem_checked_pem_meta_rc pem_checked_get_i64
                        have href0 : aI64VecRef (AVal.i64vec m_out) (AVal.int 0) = AVal.int ele_n := by
                          simpa using hmw_ref 0 (by omega) (by omega)
                        simp only [aIsI64Vec_i64vec, aGuardTy_true, aGuard, aI64VecLen, aLt, aGe,
                                   show ¬ ((m_out.length : Int) < 10) by omega,
                                   show ((0 : Int) < (m_out.length : Int)) by omega,
                                   show ((0 : Int) ≥ 0) by omega,
                                   show aIn61 (AVal.int 0) = true by decide,
                                   decide_true, decide_false, aTruth_aBool_true, aTruth_aBool_false,
                                   href0, aRet61, hele61, Bool.false_eq_true, ↓reduceIte]
                      have hs6_eq : pem_checked_get_i64 (AVal.i64vec m_out) (AVal.int 6) = AVal.int d := by
                        unfold pem_checked_get_i64
                        have href6 : aI64VecRef (AVal.i64vec m_out) (AVal.int 6) = AVal.int d := by
                          simpa using hmw_ref 6 (by omega) (by omega)
                        simp only [aIsI64Vec_i64vec, aGuardTy_true, aGuard, aI64VecLen, aLt, aGe,
                                   show ((6 : Int) < (m_out.length : Int)) by omega,
                                   show ((6 : Int) ≥ 0) by omega,
                                   show aIn61 (AVal.int 6) = true by decide,
                                   decide_true, aTruth_aBool_true, href6, aRet61, hd61, ↓reduceIte]
                      rw [hrc_eq, hs6_eq] at herr
                      rcases herr with hneg | hlt1 | hbig
                      · simp only [aLt, show ¬ (ele_n < 0) by omega, decide_false, aTruth_aBool_false] at hneg; cases hneg
                      · simp only [aLt, show ¬ (d < 1) by omega, decide_false, aTruth_aBool_false] at hlt1; cases hlt1
                      · simp only [aGt, show ¬ (d > dst_avail) by omega, decide_false, aTruth_aBool_false] at hbig; cases hbig
                    | _ => rw [hele_v] at hele61; simp [aIn61] at hele61
                  | _ => simp [aIn61] at hend61
              | _ =>
                simp only [aLt, show aTruth (AVal.err "type") = true by rfl, ↓reduceIte]; rfl
        · simp only [c3, Bool.false_eq_true, ↓reduceIte] at heq ⊢
          generalize hpk_eq : pem_checked_scan_body_step f (AVal.u8vec buf) cur end_ cap flags st prev = pk at heq ⊢
          by_cases c4 : aTruth (aLt pk (AVal.int 0)) = true
          · simp only [c4, ↓reduceIte]; rfl
          · simp only [c4, Bool.false_eq_true, ↓reduceIte] at heq ⊢
            by_cases c5 : aTruth (aGt (aSub (aMul (AVal.int 3) (aDiv (aAdd cnt (aSub (aDiv pk (AVal.int 1024)) cur)) (AVal.int 4))) (AVal.int 2)) max_der) = true
            · simp only [c5, ↓reduceIte]; rfl
            · simp only [c5, Bool.false_eq_true, ↓reduceIte] at heq ⊢
              have hih := ih buf (pem_checked_line_next (AVal.u8vec buf) (aDiv pk (AVal.int 1024)) end_)
                end_ cap flags max_der bs lid ls le_ body_s
                (aMod pk (AVal.int 1024)) (aAdd cnt (aSub (aDiv pk (AVal.int 1024)) cur))
                (aAdd lines (AVal.int 1)) (aSub (aDiv pk (AVal.int 1024)) cur)
                (tail_l + 1) dst_avail (rem - 1) mt m_out
                hmt hda61 hend_nn (by omega)
                (fun _ => by have := htl_pos (by omega); omega)
                (fun _ => by omega) hno_forge heq herr
              have hadd_tl : aAdd (AVal.int tail_l) (AVal.int 1) = AVal.int (tail_l + 1) := rfl
              have hsub_rm : aSub (AVal.int rem) (AVal.int 1) = AVal.int (rem - 1) := rfl
              rw [hadd_tl, hsub_rm, hih]; rfl

/-- Universal error-unchanged destination safety on `pem-decode-into` and exact capacity guard
    on `pem-decode-check`:
    - Whenever `pem-decode-check` returns `< 0` (covering ALL 13 error codes `-1..-13`, bad
      bounds/flags/caps, non-zero trailing pad bits `-10` including after 64-col lines, and
      insufficient `dst` capacity `-1`) on any terminating `pem-validate-into` execution,
      `pem-decode-into` returns `dst` completely unchanged.
    - Whenever validation succeeds (`rc ≥ 0`) and `dlen > dst_len - dst_off`, `pem-decode-check`
      universally returns `-1`. -/
theorem pem_decode_into_error_unchanged_universal :
    (∀ (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der : Int)
       (dst : List Int) (dst_off : Int) (m_out : List Int),
      aIn61 (AVal.int pos) = true → aIn61 (AVal.int end_) = true →
      aIn61 (AVal.int flags) = true → aIn61 (AVal.int mask) = true →
      aIn61 (AVal.int max_pem) = true → aIn61 (AVal.int max_der) = true →
      aIn61 (AVal.int dst_off) = true →
      aIn61 (aU8VecLen (AVal.u8vec buf)) = true →
      aIn61 (aU8VecLen (AVal.u8vec dst)) = true →
      (∀ w, aIsI64Vec (aUnmodelled "type" w) = false) →
      pem_checked_pem_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der)
        pem_checked_pem_meta_new = AVal.i64vec m_out →
      aTruth (aLt (pem_checked_pem_decode_check fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
                    (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der)
                    (aU8VecLen (AVal.u8vec dst)) (AVal.int dst_off)) (AVal.int 0)) = true →
      pem_checked_pem_decode_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der)
        (AVal.u8vec dst) (AVal.int dst_off) = AVal.u8vec dst) ∧
    (∀ (fuel : Nat) (buf : List Int) (pos end_ flags mask max_pem max_der dst_len dst_off : Int),
      aIn61 (AVal.int pos) = true → aIn61 (AVal.int end_) = true →
      aIn61 (AVal.int flags) = true → aIn61 (AVal.int mask) = true →
      aIn61 (AVal.int max_pem) = true → aIn61 (AVal.int max_der) = true →
      aIn61 (AVal.int dst_len) = true → aIn61 (AVal.int dst_off) = true →
      0 ≤ dst_off → dst_off ≤ dst_len →
      let m := pem_checked_pem_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
                 (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der) pem_checked_pem_meta_new
      aTruth (aLt (pem_checked_pem_meta_rc m) (AVal.int 0)) = false →
      aTruth (aGt (pem_checked_get_i64 m (AVal.int 6)) (AVal.int (dst_len - dst_off))) = true →
      pem_checked_pem_decode_check fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int mask) (AVal.int max_pem) (AVal.int max_der)
        (AVal.int dst_len) (AVal.int dst_off) = AVal.int (-1)) := by
  refine ⟨?_, ?_⟩
  · intro fuel buf pos end_ flags mask max_pem max_der dst dst_off m_out
      hpos hend hfl hmk hmp hmd hdo hbl hdl hno_forge hm_eq herr
    unfold pem_checked_pem_decode_into
    simp only [aIsU8Vec_u8vec, hpos, hend, hfl, hmk, hmp, hmd, hdo, aGuardTy_true, aGuard, ↓reduceIte]
    by_cases hd_bad : dst_off < 0 ∨ dst_off > (dst.length : Int)
    · rcases hd_bad with hlt | hgt
      · have hdo_lt : aTruth (aLt (AVal.int dst_off) (AVal.int 0)) = true := by
          simp only [aLt, hlt, decide_true, aTruth_aBool_true]
        simp only [hdo_lt, ↓reduceIte, aIsU8Vec_u8vec, aGuardTy_true]
      · have hdo_gt : aTruth (aGt (AVal.int dst_off) (aU8VecLen (AVal.u8vec dst))) = true := by
          simp only [aGt, aU8VecLen, hgt, decide_true, aTruth_aBool_true]
        by_cases c1 : aTruth (aLt (AVal.int dst_off) (AVal.int 0)) = true
        · simp only [c1, ↓reduceIte, aIsU8Vec_u8vec, aGuardTy_true]
        · simp only [c1, hdo_gt, Bool.false_eq_true, ↓reduceIte, aIsU8Vec_u8vec, aGuardTy_true]
    · have hdo_ok : 0 ≤ dst_off ∧ dst_off ≤ (dst.length : Int) := by omega
      have hfail_or_big :
          aTruth (aLt (pem_checked_pem_meta_rc (AVal.i64vec m_out)) (AVal.int 0)) = true ∨
          aTruth (aLt (pem_checked_get_i64 (AVal.i64vec m_out) (AVal.int 6)) (AVal.int 1)) = true ∨
          aTruth (aGt (pem_checked_get_i64 (AVal.i64vec m_out) (AVal.int 6)) (AVal.int ((dst.length : Int) - dst_off))) = true := by
        unfold pem_checked_pem_decode_check at herr
        have h1 : aTruth (aLt (aU8VecLen (AVal.u8vec dst)) (AVal.int 0)) = false := by
          simp only [aU8VecLen, aLt, show ¬ ((dst.length : Int) < 0) by omega, decide_false, aTruth_aBool_false]
        have h2 : aTruth (aLt (AVal.int dst_off) (AVal.int 0)) = false := by
          simp only [aLt, show ¬ (dst_off < 0) by omega, decide_false, aTruth_aBool_false]
        have h3 : aTruth (aGt (AVal.int dst_off) (aU8VecLen (AVal.u8vec dst))) = false := by
          simp only [aU8VecLen, aGt, show ¬ (dst_off > (dst.length : Int)) by omega, decide_false, aTruth_aBool_false]
        simp only [aIsU8Vec_u8vec, hpos, hend, hfl, hmk, hmp, hmd, hdl, hdo, aGuardTy_true, aGuard,
                   h1, h2, h3, Bool.false_eq_true, ↓reduceIte, hm_eq] at herr
        by_cases hrc : aTruth (aLt (pem_checked_pem_meta_rc (AVal.i64vec m_out)) (AVal.int 0)) = true
        · exact Or.inl hrc
        · simp only [hrc, Bool.false_eq_true, ↓reduceIte] at herr
          have hsub_dst : aSub (aU8VecLen (AVal.u8vec dst)) (AVal.int dst_off) = AVal.int ((dst.length : Int) - dst_off) := rfl
          rw [hsub_dst] at herr
          by_cases hbig : aTruth (aGt (pem_checked_get_i64 (AVal.i64vec m_out) (AVal.int 6)) (AVal.int ((dst.length : Int) - dst_off))) = true
          · exact Or.inr (Or.inr hbig)
          · simp only [hbig, Bool.false_eq_true, ↓reduceIte] at herr
            refine Or.inr (Or.inl ?_)
            cases hd6 : pem_checked_get_i64 (AVal.i64vec m_out) (AVal.int 6)
            all_goals (rw [hd6] at herr)
            · simp only [aLt, show aTruth (AVal.err "type") = true by rfl]
            · rename_i d6
              have hret_d6 : aIn61 (AVal.int d6) = true := by
                have hd6_in : aIn61 (pem_checked_get_i64 (AVal.i64vec m_out) (AVal.int 6)) = true ∨
                    pem_checked_get_i64 (AVal.i64vec m_out) (AVal.int 6) = AVal.err "i64-range" := by
                  unfold pem_checked_get_i64
                  simp only [aIsI64Vec_i64vec, show aIn61 (AVal.int 6) = true by decide, aGuardTy_true, aGuard, ↓reduceIte]
                  unfold aRet61
                  by_cases hi : aIn61 (if aTruth (if aTruth (aGe (AVal.int 6) (AVal.int 0)) then aLt (AVal.int 6) (aI64VecLen (AVal.i64vec m_out)) else AVal.nil) = true then aI64VecRef (AVal.i64vec m_out) (AVal.int 6) else AVal.int (-1)) = true
                  · simp only [hi, ↓reduceIte]; exact Or.inl trivial
                  · simp only [hi, Bool.false_eq_true, ↓reduceIte]; exact Or.inr trivial
                rw [hd6] at hd6_in
                rcases hd6_in with h1 | h2
                · exact h1
                · cases h2
              simp only [aRet61, hret_d6, ↓reduceIte] at herr
              by_cases hneg6 : d6 < 0
              · simp only [aLt, show d6 < 1 by omega, decide_true, aTruth_aBool_true]
              · simp only [aLt, hneg6, decide_false, aTruth_aBool_false] at herr; cases herr
            all_goals simp only [aLt, show aTruth (AVal.err "type") = true by rfl]
      have hd_lt : aTruth (aLt (AVal.int dst_off) (AVal.int 0)) = false := by
        simp only [aLt, show ¬ (dst_off < 0) by omega, decide_false, aTruth_aBool_false]
      have hd_gt : aTruth (aGt (AVal.int dst_off) (aU8VecLen (AVal.u8vec dst))) = false := by
        simp only [aGt, aU8VecLen, show ¬ (dst_off > (dst.length : Int)) by omega, decide_false, aTruth_aBool_false]
      simp only [hd_lt, hd_gt, Bool.false_eq_true, ↓reduceIte]
      unfold pem_checked_pem_validate_into at hm_eq
      rw [meta_new_av_eq] at hm_eq
      simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, hpos, hend, hfl, hmk, hmp, hmd, aGuardTy_true, aGuard,
                 aI64VecLen, show aTruth (aLt (AVal.int (List.replicate 10 (-1 : Int)).length) (AVal.int 10)) = false by decide,
                 Bool.false_eq_true, ↓reduceIte] at hm_eq
      have hm_eq := aGuardTy_i64vec_eq hno_forge hm_eq
      generalize hbs_eq : pem_checked_pem_find_begin fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_) (AVal.int flags) (AVal.int max_pem) (AVal.int max_der) = bs at hm_eq ⊢
      by_cases c1 : aTruth (aLt bs (AVal.int 0)) = true
      · simp only [c1, ↓reduceIte, aIsU8Vec_u8vec, aGuardTy_true]
      · simp only [c1, Bool.false_eq_true, ↓reduceIte] at hm_eq ⊢
        have hend0 : 0 ≤ end_ := by
          unfold pem_checked_pem_find_begin at hbs_eq
          simp only [aIsU8Vec_u8vec, hpos, hend, hfl, hmp, hmd, aGuardTy_true, aGuard, ↓reduceIte] at hbs_eq
          by_cases hcb : aTruth (aNot (pem_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_))) = true
          · simp only [hcb, ↓reduceIte] at hbs_eq
            rw [← hbs_eq] at c1; simp [aRet61, aIn61, aLt, aTruth_aBool_true] at c1
          · unfold pem_checked_check_bounds at hcb
            simp only [hbl, hpos, hend, aGuard, aGe, aLe, ↓reduceIte] at hcb
            by_cases h1 : (buf.length : Int) ≥ 0
            · by_cases h2 : pos ≥ 0
              · by_cases h3 : pos ≤ end_
                · omega
                · simp only [h1, h2, h3, decide_true, decide_false, aTruth_aBool_true, aTruth_aBool_false, Bool.false_eq_true, ↓reduceIte, aNot, aTruth] at hcb; exact absurd rfl hcb
              · simp only [h1, h2, decide_true, decide_false, aTruth_aBool_true, aTruth_aBool_false, Bool.false_eq_true, ↓reduceIte, aNot, aTruth] at hcb; exact absurd rfl hcb
            · omega
        generalize hcap_eq : (if aTruth (aGt (aSub (AVal.int end_) (AVal.int pos)) (AVal.int max_pem)) then aAdd (AVal.int pos) (AVal.int max_pem) else AVal.int end_) = cap at hm_eq ⊢
        generalize hble_eq : pem_checked_validate_begin_line fuel (AVal.u8vec buf) bs (AVal.int end_) cap (AVal.int flags) (AVal.int mask) = ble at hm_eq ⊢
        by_cases c2 : aTruth (aLt ble (AVal.int 0)) = true
        · simp only [c2, ↓reduceIte, aIsU8Vec_u8vec, aGuardTy_true]
        · simp only [c2, Bool.false_eq_true, ↓reduceIte] at hm_eq ⊢
          unfold pem_checked_scan_body_meta at hm_eq
          simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, aGuardTy_true] at hm_eq
          obtain ⟨hbod61, hm_eq⟩ := aGuard_eq_i64vec hm_eq
          obtain ⟨hend61', hm_eq⟩ := aGuard_eq_i64vec hm_eq
          obtain ⟨hcap61, hm_eq⟩ := aGuard_eq_i64vec hm_eq
          obtain ⟨hfl61', hm_eq⟩ := aGuard_eq_i64vec hm_eq
          obtain ⟨hmd61', hm_eq⟩ := aGuard_eq_i64vec hm_eq
          obtain ⟨hbs61, hm_eq⟩ := aGuard_eq_i64vec hm_eq
          obtain ⟨hlid61, hm_eq⟩ := aGuard_eq_i64vec hm_eq
          obtain ⟨hls61, hm_eq⟩ := aGuard_eq_i64vec hm_eq
          obtain ⟨hle61, hm_eq⟩ := aGuard_eq_i64vec hm_eq
          have hm_eq := aGuardTy_i64vec_eq hno_forge hm_eq
          unfold pem_checked_scan_body_decode_start
          simp only [aIsU8Vec_u8vec, hbod61, hend61', hcap61, hfl61', hmd61', hls61, hle61, hdo, aGuardTy_true, aGuard, ↓reduceIte]
          by_cases c3 : aTruth (aGt (pem_checked_line_next (AVal.u8vec buf) ble (AVal.int end_)) cap) = true
          · simp only [c3, ↓reduceIte, aIsU8Vec_u8vec, aGuardTy_true]
          · simp only [c3, hd_lt, hd_gt, Bool.false_eq_true, ↓reduceIte] at hm_eq ⊢
            generalize hfend_eq : pem_checked_skip_full64 fuel (AVal.u8vec buf) pem_checked_b64_lut_str (pem_checked_line_next (AVal.u8vec buf) ble (AVal.int end_)) cap (AVal.int max_der) = fend at hm_eq ⊢
            unfold pem_checked_scan_body_into_run at hm_eq
            simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, aGuardTy_true] at hm_eq
            obtain ⟨hfend61, hm_eq⟩ := aGuard_eq_i64vec hm_eq
            obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
            obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
            obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
            obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
            obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
            obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
            obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
            obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
            obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
            obtain ⟨hst61, hm_eq⟩ := aGuard_eq_i64vec hm_eq
            obtain ⟨hcnt61, hm_eq⟩ := aGuard_eq_i64vec hm_eq
            obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
            obtain ⟨hprv61, hm_eq⟩ := aGuard_eq_i64vec hm_eq
            have hm_eq := aGuardTy_i64vec_eq hno_forge hm_eq
            have hda61 : aIn61 (AVal.int ((dst.length : Int) - dst_off)) = true := by
              simp only [aU8VecLen, aIn61, decide_eq_true_eq] at hdl hdo ⊢; omega
            have hsub_da : aSub (aU8VecLen (AVal.u8vec dst)) (AVal.int dst_off) = AVal.int ((dst.length : Int) - dst_off) := rfl
            unfold pem_checked_scan_body_decode_run
            rw [hsub_da]
            simp only [aIsU8Vec_u8vec, hfend61, hend61', hcap61, hfl61', hmd61', hls61, hle61, hst61, hcnt61, hprv61, hda61, aGuardTy_true, aGuard, ↓reduceIte]
            by_cases c4 : aTruth (aGt fend cap) = true
            · simp only [c4, aRet61, show aIn61 (AVal.int (-1)) = true by decide, aLt, show ((-1 : Int) < 0) by omega, decide_true, aTruth_aBool_true, ↓reduceIte, aIsU8Vec_u8vec, aGuardTy_true]
            · simp only [c4, Bool.false_eq_true, ↓reduceIte] at hm_eq ⊢
              have hrem_int : ∃ r0 : Int, aAdd (aSub cap fend) (AVal.int 1) = AVal.int r0 ∧ aIn61 (AVal.int r0) = true := by
                cases fuel with
                | zero => unfold pem_checked_scan_body_into at hm_eq; cases hm_eq
                | succ f' =>
                  unfold pem_checked_scan_body_into at hm_eq
                  simp only [aIsU8Vec_u8vec, aIsI64Vec_i64vec, aGuardTy_true] at hm_eq
                  obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
                  obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
                  obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
                  obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
                  obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
                  obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
                  obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
                  obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
                  obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
                  obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
                  obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
                  obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
                  obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
                  obtain ⟨_, hm_eq⟩ := aGuard_eq_i64vec hm_eq
                  obtain ⟨hr61, _⟩ := aGuard_eq_i64vec hm_eq
                  cases hr : aAdd (aSub cap fend) (AVal.int 1) with
                  | int r0 => rw [hr] at hr61; exact ⟨r0, rfl, hr61⟩
                  | _ => rw [hr] at hr61; simp [aIn61] at hr61
              obtain ⟨r0, hr0_eq, hr0_61⟩ := hrem_int
              have hr0_lt : r0 < aFxHalf := by simp only [aIn61, decide_eq_true_eq] at hr0_61; simp only [aFxHalf]; omega
              rw [hr0_eq] at hm_eq ⊢
              have hdec := scan_body_decode_err_neg_av fuel buf fend (AVal.int end_) cap
                (AVal.int flags) (AVal.int max_der) bs (pem_checked_pem_classify_label fuel (AVal.u8vec buf) (aAdd bs (AVal.int 11)) (aSub ble (AVal.int 5)))
                (aAdd bs (AVal.int 11)) (aSub ble (AVal.int 5))
                (pem_checked_line_next (AVal.u8vec buf) ble (AVal.int end_))
                (if aTruth (aFxGt (aFxDiv (aFxSub fend (pem_checked_line_next (AVal.u8vec buf) ble (AVal.int end_))) (AVal.int 65)) (AVal.int 0)) then aFxShl (aCharCodeAt pem_checked_b64_lut_str (pem_checked_get_u8 (AVal.u8vec buf) (aFxSub fend (AVal.int 2)))) (AVal.int 4) else AVal.int 0)
                (aFxShl (aFxDiv (aFxSub fend (pem_checked_line_next (AVal.u8vec buf) ble (AVal.int end_))) (AVal.int 65)) (AVal.int 6))
                (aFxDiv (aFxSub fend (pem_checked_line_next (AVal.u8vec buf) ble (AVal.int end_))) (AVal.int 65))
                (if aTruth (aFxGt (aFxDiv (aFxSub fend (pem_checked_line_next (AVal.u8vec buf) ble (AVal.int end_))) (AVal.int 65)) (AVal.int 0)) then AVal.int 64 else AVal.int (-1))
                0 ((dst.length : Int) - dst_off) r0 (List.replicate 10 (-1)) m_out
                (by simp) hda61
                (fun e he => by cases he; exact hend0) (by omega)
                (fun _ => by omega) (fun _ => by simp [aFxHalf]) hno_forge hm_eq hfail_or_big
              rw [hdec]
              simp only [aRet61, show aIn61 (AVal.int (-1)) = true by decide, aLt, show ((-1 : Int) < 0) by omega, decide_true, aTruth_aBool_true, ↓reduceIte, aIsU8Vec_u8vec, aGuardTy_true]
  · intro fuel buf pos end_ flags mask max_pem max_der dst_len dst_off
      hpos hend hfl hmk hmp hmd hdl hdo hdo0 hdle
    dsimp only
    intro hrc hbig
    unfold pem_checked_pem_decode_check
    have h1 : aTruth (aLt (AVal.int dst_len) (AVal.int 0)) = false := by
      simp only [aLt, show ¬ (dst_len < 0) by omega, decide_false, aTruth_aBool_false]
    have h2 : aTruth (aLt (AVal.int dst_off) (AVal.int 0)) = false := by
      simp only [aLt, show ¬ (dst_off < 0) by omega, decide_false, aTruth_aBool_false]
    have h3 : aTruth (aGt (AVal.int dst_off) (AVal.int dst_len)) = false := by
      simp only [aGt, show ¬ (dst_off > dst_len) by omega, decide_false, aTruth_aBool_false]
    simp only [aIsU8Vec_u8vec, hpos, hend, hfl, hmk, hmp, hmd, hdl, hdo, aGuardTy_true, aGuard,
               aSub, h1, h2, h3, hrc, hbig, Bool.false_eq_true, ↓reduceIte]
    rfl

/-! ## Section 2B: Universal Termination & Fuel-Independence Proofs for All 6 Fast-Path Loops -/

private theorem isFix_of_bounds (x : Int) (hlo : -1152921504606846976 ≤ x) (hhi : x ≤ 1152921504606846975) :
    aIsFix x = true := by
  simp only [aIsFix, aFxHalf, Bool.and_eq_true, decide_eq_true_eq]; omega

private theorem in61_of_isFix (x : Int) (hx : aIsFix x = true) : aIn61 (AVal.int x) = true := by
  simp only [aIsFix, aFxHalf, Bool.and_eq_true, decide_eq_true_eq] at hx
  simp only [aIn61, decide_eq_true_eq]; omega

private theorem fxAdd_in61 (a b : Int) (ha : aIsFix a = true) (hb : aIsFix b = true)
    (hlo : -1152921504606846976 ≤ a + b) (hhi : a + b ≤ 1152921504606846975) :
    aFxAdd (AVal.int a) (AVal.int b) = AVal.int (a + b) := by
  have ha' : -aFxHalf ≤ a ∧ a < aFxHalf := by
    simp only [aIsFix, aFxHalf, Bool.and_eq_true, decide_eq_true_eq] at ha; omega
  have hb' : -aFxHalf ≤ b ∧ b < aFxHalf := by
    simp only [aIsFix, aFxHalf, Bool.and_eq_true, decide_eq_true_eq] at hb; omega
  simp only [aFxAdd, ha, hb, Bool.and_self, ↓reduceIte, aFxAddInt]
  rw [aFxWrap_of_bounds ha'.1 ha'.2, aFxWrap_of_bounds hb'.1 hb'.2,
      aFxWrap_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega)]

private theorem isFix_fxWrap (n : Int) : aIsFix (aFxWrap n) = true := by
  have h1 : 0 ≤ Int.emod n 2305843009213693952 :=
    Int.emod_nonneg n (show (2305843009213693952 : Int) ≠ 0 by omega)
  have h2 : Int.emod n 2305843009213693952 < 2305843009213693952 :=
    Int.emod_lt_of_pos n (show (0 : Int) < 2305843009213693952 by omega)
  simp only [aFxWrap, aIsFix, aFxHalf, aFxModVal, Bool.and_eq_true, decide_eq_true_eq]
  split <;> omega

private theorem fxAdd_isFix (a b : Int) (ha : aIsFix a = true) (hb : aIsFix b = true) :
    ∃ c : Int, aFxAdd (AVal.int a) (AVal.int b) = AVal.int c ∧ aIsFix c = true := by
  refine ⟨aFxAddInt a b, ?_, isFix_fxWrap (aFxWrap a + aFxWrap b)⟩
  simp only [aFxAdd, ha, hb, Bool.and_self, ↓reduceIte]

/-- Universal termination & fuel-independence for `match-str-loop`:
    for every `0 ≤ i`, `0 ≤ rem` with `i + rem ≤ max_fixnum`, any fuel `≥ rem + 1` yields the
    exact same result (never exhausts fuel). -/
theorem pem_match_str_loop_terminates_universal (buf : List Int) (p : Int) (s : List UInt8)
    (hp : aIsFix p = true) :
    ∀ (k : Nat) (i rem : Int),
      0 ≤ i → 0 ≤ rem → i + rem ≤ 1152921504606846975 → rem.toNat ≤ k →
      ∀ (f1 f2 : Nat), rem.toNat + 1 ≤ f1 → rem.toNat + 1 ≤ f2 →
      pem_checked_match_str_loop f1 (AVal.u8vec buf) (AVal.int p) (AVal.str s) (AVal.int i) (AVal.int rem) =
      pem_checked_match_str_loop f2 (AVal.u8vec buf) (AVal.int p) (AVal.str s) (AVal.int i) (AVal.int rem) := by
  intro k
  induction k with
  | zero =>
    intro i rem hi hrem hsum hle f1 f2 hf1 hf2
    obtain ⟨f1', rfl⟩ : ∃ m, f1 = m + 1 := ⟨f1 - 1, by omega⟩
    obtain ⟨f2', rfl⟩ : ∃ m, f2 = m + 1 := ⟨f2 - 1, by omega⟩
    have hrem0 : rem = 0 := by omega
    subst hrem0
    unfold pem_checked_match_str_loop
    have hi_fix : aIn61 (AVal.int i) = true := in61_of_isFix i (isFix_of_bounds i (by omega) (by omega))
    have h0_fix : aIn61 (AVal.int 0) = true := in61_of_isFix 0 (isFix_of_bounds 0 (by omega) (by omega))
    simp only [aIsU8Vec, aIsStr, in61_of_isFix p hp, hi_fix, h0_fix, aGuardTy, aGuard, aLe,
               show (0 : Int) ≤ 0 by omega, decide_true, aTruth_aBool_true, ↓reduceIte]
  | succ k ih =>
    intro i rem hi hrem hsum hle f1 f2 hf1 hf2
    obtain ⟨f1', rfl⟩ : ∃ m, f1 = m + 1 := ⟨f1 - 1, by omega⟩
    obtain ⟨f2', rfl⟩ : ∃ m, f2 = m + 1 := ⟨f2 - 1, by omega⟩
    unfold pem_checked_match_str_loop
    have hi_fix : aIn61 (AVal.int i) = true := in61_of_isFix i (isFix_of_bounds i (by omega) (by omega))
    have hr_fix : aIn61 (AVal.int rem) = true := in61_of_isFix rem (isFix_of_bounds rem (by omega) (by omega))
    simp only [aIsU8Vec, aIsStr, in61_of_isFix p hp, hi_fix, hr_fix, aGuardTy, aGuard, aLe]
    by_cases h0 : rem ≤ 0
    · simp only [h0, decide_true, aTruth_aBool_true, ↓reduceIte]
    · simp only [h0, decide_false, aTruth_aBool_false, Bool.false_eq_true, ↓reduceIte]
      split
      · rfl
      · simp only [aAdd, aSub]
        exact ih (i + 1) (rem - 1) (by omega) (by omega) (by omega) (by omega) f1' f2' (by omega) (by omega)

/-- Universal termination & fuel-independence for `val-line64-ok?`:
    for every `0 ≤ i ≤ end64 ≤ max_fixnum - 16`, any fuel `≥ (end64 - i) + 1` yields the
    exact same result (never exhausts fuel). -/
theorem pem_val_line64_ok_terminates_universal (buf : List Int) (tbl : List UInt8) (end64 : Int)
    (hend0 : 0 ≤ end64) (hend : end64 ≤ 1152921504606846975 - 16) :
    ∀ (k : Nat) (i : Int),
      0 ≤ i → i ≤ end64 + 16 → (end64 - i).toNat ≤ k →
      ∀ (f1 f2 : Nat), (end64 - i).toNat + 1 ≤ f1 → (end64 - i).toNat + 1 ≤ f2 →
      pem_checked_val_line64_ok_p f1 (AVal.u8vec buf) (AVal.str tbl) (AVal.int i) (AVal.int end64) =
      pem_checked_val_line64_ok_p f2 (AVal.u8vec buf) (AVal.str tbl) (AVal.int i) (AVal.int end64) := by
  intro k
  induction k with
  | zero =>
    intro i hi hile hle f1 f2 hf1 hf2
    obtain ⟨f1', rfl⟩ : ∃ m, f1 = m + 1 := ⟨f1 - 1, by omega⟩
    obtain ⟨f2', rfl⟩ : ∃ m, f2 = m + 1 := ⟨f2 - 1, by omega⟩
    have hge : i ≥ end64 := by omega
    have hi_f : aIsFix i = true := isFix_of_bounds i (by omega) (by omega)
    have he_f : aIsFix end64 = true := isFix_of_bounds end64 (by omega) (by omega)
    unfold pem_checked_val_line64_ok_p
    simp only [aIsU8Vec, aIsStr, in61_of_isFix i hi_f, in61_of_isFix end64 he_f, aGuardTy, aGuard,
               aFxGe, hi_f, he_f, Bool.and_self, ↓reduceIte, hge, decide_true, aTruth_aBool_true]
  | succ k ih =>
    intro i hi hile hle f1 f2 hf1 hf2
    obtain ⟨f1', rfl⟩ : ∃ m, f1 = m + 1 := ⟨f1 - 1, by omega⟩
    obtain ⟨f2', rfl⟩ : ∃ m, f2 = m + 1 := ⟨f2 - 1, by omega⟩
    have hi_f : aIsFix i = true := isFix_of_bounds i (by omega) (by omega)
    have he_f : aIsFix end64 = true := isFix_of_bounds end64 (by omega) (by omega)
    unfold pem_checked_val_line64_ok_p
    simp only [aIsU8Vec, aIsStr, in61_of_isFix i hi_f, in61_of_isFix end64 he_f, aGuardTy, aGuard,
               aFxGe, hi_f, he_f, Bool.and_self, ↓reduceIte]
    by_cases hge : i ≥ end64
    · simp only [hge, decide_true, aTruth_aBool_true, ↓reduceIte]
    · simp only [hge, decide_false, aTruth_aBool_false, Bool.false_eq_true, ↓reduceIte]
      split
      · have h16_f : aIsFix 16 = true := isFix_of_bounds 16 (by omega) (by omega)
        rw [fxAdd_in61 i 16 hi_f h16_f (by omega) (by omega)]
        exact ih (i + 16) (by omega) (by omega) (by omega) f1' f2' (by omega) (by omega)
      · rfl

/-- Universal termination & fuel-independence for `val-lines64-loop`:
    for every `0 ≤ cur ≤ lim ≤ max_fixnum - 65`, any fuel `≥ (lim - cur) + 65` yields the
    exact same result (never exhausts fuel, including the nested `val-line64-ok?` call). -/
theorem pem_val_lines64_loop_terminates_universal (buf : List Int) (tbl : List UInt8) (lim : Int)
    (hlim0 : 0 ≤ lim) (hlim : lim ≤ 1152921504606846975 - 65) :
    ∀ (k : Nat) (cur : Int),
      0 ≤ cur → cur ≤ lim → (lim - cur).toNat ≤ k →
      ∀ (f1 f2 : Nat), (lim - cur).toNat + 65 ≤ f1 → (lim - cur).toNat + 65 ≤ f2 →
      pem_checked_val_lines64_loop f1 (AVal.u8vec buf) (AVal.str tbl) (AVal.int cur) (AVal.int lim) =
      pem_checked_val_lines64_loop f2 (AVal.u8vec buf) (AVal.str tbl) (AVal.int cur) (AVal.int lim) := by
  intro k
  induction k with
  | zero =>
    intro cur hc hcle hle f1 f2 hf1 hf2
    obtain ⟨f1', rfl⟩ : ∃ m, f1 = m + 1 := ⟨f1 - 1, by omega⟩
    obtain ⟨f2', rfl⟩ : ∃ m, f2 = m + 1 := ⟨f2 - 1, by omega⟩
    have hc_f : aIsFix cur = true := isFix_of_bounds cur (by omega) (by omega)
    have hl_f : aIsFix lim = true := isFix_of_bounds lim (by omega) (by omega)
    have h65_f : aIsFix 65 = true := isFix_of_bounds 65 (by omega) (by omega)
    have hc65_f : aIsFix (cur + 65) = true := isFix_of_bounds (cur + 65) (by omega) (by omega)
    unfold pem_checked_val_lines64_loop
    simp only [aIsU8Vec, aIsStr, in61_of_isFix cur hc_f, in61_of_isFix lim hl_f, aGuardTy, aGuard]
    rw [fxAdd_in61 cur 65 hc_f h65_f (by omega) (by omega)]
    simp only [aFxGt, hc65_f, hl_f, Bool.and_self, ↓reduceIte,
               show cur + 65 > lim by omega, decide_true, aTruth_aBool_true]
  | succ k ih =>
    intro cur hc hcle hle f1 f2 hf1 hf2
    obtain ⟨f1', rfl⟩ : ∃ m, f1 = m + 1 := ⟨f1 - 1, by omega⟩
    obtain ⟨f2', rfl⟩ : ∃ m, f2 = m + 1 := ⟨f2 - 1, by omega⟩
    have hc_f : aIsFix cur = true := isFix_of_bounds cur (by omega) (by omega)
    have hl_f : aIsFix lim = true := isFix_of_bounds lim (by omega) (by omega)
    have h65_f : aIsFix 65 = true := isFix_of_bounds 65 (by omega) (by omega)
    have h64_f : aIsFix 64 = true := isFix_of_bounds 64 (by omega) (by omega)
    have hc65_f : aIsFix (cur + 65) = true := isFix_of_bounds (cur + 65) (by omega) (by omega)
    unfold pem_checked_val_lines64_loop
    simp only [aIsU8Vec, aIsStr, in61_of_isFix cur hc_f, in61_of_isFix lim hl_f, aGuardTy, aGuard]
    rw [fxAdd_in61 cur 65 hc_f h65_f (by omega) (by omega)]
    simp only [aFxGt, hc65_f, hl_f, Bool.and_self, ↓reduceIte]
    by_cases hgt : cur + 65 > lim
    · simp only [hgt, decide_true, aTruth_aBool_true, ↓reduceIte]
    · simp only [hgt, decide_false, aTruth_aBool_false, Bool.false_eq_true, ↓reduceIte]
      rw [fxAdd_in61 cur 64 hc_f h64_f (by omega) (by omega)]
      have hline : pem_checked_val_line64_ok_p f1' (AVal.u8vec buf) (AVal.str tbl) (AVal.int cur) (AVal.int (cur + 64)) =
          pem_checked_val_line64_ok_p f2' (AVal.u8vec buf) (AVal.str tbl) (AVal.int cur) (AVal.int (cur + 64)) :=
        pem_val_line64_ok_terminates_universal buf tbl (cur + 64) (by omega) (by omega) 64 cur
          hc (by omega) (by omega) f1' f2' (by omega) (by omega)
      rw [hline]
      congr 1
      split
      · split
        · exact ih (cur + 65) (by omega) (by omega) (by omega) f1' f2' (by omega) (by omega)
        · rfl
      · rfl

/-- Universal termination & fuel-independence for `dec4-flat`:
    for every `0 ≤ i ≤ lim ≤ max_fixnum - 5`, any fuel `≥ (lim - i) + 1` yields the
    exact same result (never exhausts fuel). -/
theorem pem_dec4_flat_terminates_universal (buf : List Int) (tbl : List UInt8) (lim : Int)
    (hlim0 : 0 ≤ lim) (hlim : lim ≤ 1152921504606846975 - 5) :
    ∀ (k : Nat) (i : Int) (dst : AVal) (dp col : Int),
      0 ≤ i → i ≤ lim + 1 → (lim - i).toNat ≤ k → aIsFix dp = true → aIsFix col = true →
      ∀ (f1 f2 : Nat), (lim - i).toNat + 1 ≤ f1 → (lim - i).toNat + 1 ≤ f2 →
      pem_checked_dec4_flat f1 (AVal.u8vec buf) (AVal.str tbl) (AVal.int i) (AVal.int lim) dst (AVal.int dp) (AVal.int col) =
      pem_checked_dec4_flat f2 (AVal.u8vec buf) (AVal.str tbl) (AVal.int i) (AVal.int lim) dst (AVal.int dp) (AVal.int col) := by
  intro k
  induction k with
  | zero =>
    intro i dst dp col hi hile hle hdp hcol f1 f2 hf1 hf2
    obtain ⟨f1', rfl⟩ : ∃ m, f1 = m + 1 := ⟨f1 - 1, by omega⟩
    obtain ⟨f2', rfl⟩ : ∃ m, f2 = m + 1 := ⟨f2 - 1, by omega⟩
    have hi_f : aIsFix i = true := isFix_of_bounds i (by omega) (by omega)
    have hl_f : aIsFix lim = true := isFix_of_bounds lim (by omega) (by omega)
    have h4_f : aIsFix 4 = true := isFix_of_bounds 4 (by omega) (by omega)
    have hi4_f : aIsFix (i + 4) = true := isFix_of_bounds (i + 4) (by omega) (by omega)
    unfold pem_checked_dec4_flat
    rw [fxAdd_in61 i 4 hi_f h4_f (by omega) (by omega)]
    simp only [aFxGt, hi4_f, hl_f, Bool.and_self, ↓reduceIte,
               show i + 4 > lim by omega, decide_true, aTruth_aBool_true]
  | succ k ih =>
    intro i dst dp col hi hile hle hdp hcol f1 f2 hf1 hf2
    obtain ⟨f1', rfl⟩ : ∃ m, f1 = m + 1 := ⟨f1 - 1, by omega⟩
    obtain ⟨f2', rfl⟩ : ∃ m, f2 = m + 1 := ⟨f2 - 1, by omega⟩
    have hi_f : aIsFix i = true := isFix_of_bounds i (by omega) (by omega)
    have hl_f : aIsFix lim = true := isFix_of_bounds lim (by omega) (by omega)
    have h4_f : aIsFix 4 = true := isFix_of_bounds 4 (by omega) (by omega)
    have h3_f : aIsFix 3 = true := isFix_of_bounds 3 (by omega) (by omega)
    have h1_f : aIsFix 1 = true := isFix_of_bounds 1 (by omega) (by omega)
    have h0_f : aIsFix 0 = true := isFix_of_bounds 0 (by omega) (by omega)
    have hm1_f : aIsFix (-1) = true := isFix_of_bounds (-1) (by omega) (by omega)
    have hi4_f : aIsFix (i + 4) = true := isFix_of_bounds (i + 4) (by omega) (by omega)
    unfold pem_checked_dec4_flat
    rw [fxAdd_in61 i 4 hi_f h4_f (by omega) (by omega)]
    simp only [aFxGt, hi4_f, hl_f, Bool.and_self, ↓reduceIte]
    by_cases hgt : i + 4 > lim
    · simp only [hgt, decide_true, aTruth_aBool_true, ↓reduceIte]
    · simp only [hgt, decide_false, aTruth_aBool_false, Bool.false_eq_true, ↓reduceIte]
      obtain ⟨dp', hdp_eq, hdp'_f⟩ := fxAdd_isFix dp 3 hdp h3_f
      rw [hdp_eq]
      have hstep :
          (if aTruth (aFxEq (AVal.int col) (AVal.int 60)) then
             pem_checked_dec4_flat f1' (AVal.u8vec buf) (AVal.str tbl) (aFxAdd (AVal.int (i + 4)) (AVal.int 1)) (AVal.int lim)
               (aU8VecSetU32 dst (AVal.int dp) (pem_checked_dec_u32_at (AVal.u8vec buf) (AVal.str tbl) (AVal.int i)))
               (AVal.int dp') (AVal.int 0)
           else
             pem_checked_dec4_flat f1' (AVal.u8vec buf) (AVal.str tbl) (AVal.int (i + 4)) (AVal.int lim)
               (aU8VecSetU32 dst (AVal.int dp) (pem_checked_dec_u32_at (AVal.u8vec buf) (AVal.str tbl) (AVal.int i)))
               (AVal.int dp') (if aTruth (aFxGe (AVal.int col) (AVal.int 0)) then aFxAdd (AVal.int col) (AVal.int 4) else AVal.int (-1))) =
          (if aTruth (aFxEq (AVal.int col) (AVal.int 60)) then
             pem_checked_dec4_flat f2' (AVal.u8vec buf) (AVal.str tbl) (aFxAdd (AVal.int (i + 4)) (AVal.int 1)) (AVal.int lim)
               (aU8VecSetU32 dst (AVal.int dp) (pem_checked_dec_u32_at (AVal.u8vec buf) (AVal.str tbl) (AVal.int i)))
               (AVal.int dp') (AVal.int 0)
           else
             pem_checked_dec4_flat f2' (AVal.u8vec buf) (AVal.str tbl) (AVal.int (i + 4)) (AVal.int lim)
               (aU8VecSetU32 dst (AVal.int dp) (pem_checked_dec_u32_at (AVal.u8vec buf) (AVal.str tbl) (AVal.int i)))
               (AVal.int dp') (if aTruth (aFxGe (AVal.int col) (AVal.int 0)) then aFxAdd (AVal.int col) (AVal.int 4) else AVal.int (-1))) := by
        split
        · rw [fxAdd_in61 (i + 4) 1 hi4_f h1_f (by omega) (by omega)]
          exact ih (i + 4 + 1) _ dp' 0 (by omega) (by omega) (by omega) hdp'_f h0_f f1' f2' (by omega) (by omega)
        · split
          · obtain ⟨col', hcol_eq, hcol'_f⟩ := fxAdd_isFix col 4 hcol h4_f
            rw [hcol_eq]
            exact ih (i + 4) _ dp' col' (by omega) (by omega) (by omega) hdp'_f hcol'_f f1' f2' (by omega) (by omega)
          · exact ih (i + 4) _ dp' (-1) (by omega) (by omega) (by omega) hdp'_f hm1_f f1' f2' (by omega) (by omega)
      rw [hstep]

/-- Universal termination & fuel-independence for `copy-str-loop`:
    for every `0 ≤ i ≤ n ≤ max_fixnum - 1`, any fuel `≥ (n - i) + 1` yields the
    exact same result (never exhausts fuel). -/
theorem pem_copy_str_loop_terminates_universal (s : List UInt8) (n : Int)
    (hn0 : 0 ≤ n) (hn : n ≤ 1152921504606846975 - 1) :
    ∀ (k : Nat) (i : Int) (dst : AVal) (wp : Int),
      0 ≤ i → i ≤ n → (n - i).toNat ≤ k → aIsFix wp = true →
      ∀ (f1 f2 : Nat), (n - i).toNat + 1 ≤ f1 → (n - i).toNat + 1 ≤ f2 →
      pem_checked_copy_str_loop f1 (AVal.str s) (AVal.int i) (AVal.int n) dst (AVal.int wp) =
      pem_checked_copy_str_loop f2 (AVal.str s) (AVal.int i) (AVal.int n) dst (AVal.int wp) := by
  intro k
  induction k with
  | zero =>
    intro i dst wp hi hile hle hwp f1 f2 hf1 hf2
    obtain ⟨f1', rfl⟩ : ∃ m, f1 = m + 1 := ⟨f1 - 1, by omega⟩
    obtain ⟨f2', rfl⟩ : ∃ m, f2 = m + 1 := ⟨f2 - 1, by omega⟩
    have hi_f : aIsFix i = true := isFix_of_bounds i (by omega) (by omega)
    have hn_f : aIsFix n = true := isFix_of_bounds n (by omega) (by omega)
    unfold pem_checked_copy_str_loop
    simp only [aFxGe, hi_f, hn_f, Bool.and_self, ↓reduceIte,
               show i ≥ n by omega, decide_true, aTruth_aBool_true]
  | succ k ih =>
    intro i dst wp hi hile hle hwp f1 f2 hf1 hf2
    obtain ⟨f1', rfl⟩ : ∃ m, f1 = m + 1 := ⟨f1 - 1, by omega⟩
    obtain ⟨f2', rfl⟩ : ∃ m, f2 = m + 1 := ⟨f2 - 1, by omega⟩
    have hi_f : aIsFix i = true := isFix_of_bounds i (by omega) (by omega)
    have hn_f : aIsFix n = true := isFix_of_bounds n (by omega) (by omega)
    have h1_f : aIsFix 1 = true := isFix_of_bounds 1 (by omega) (by omega)
    unfold pem_checked_copy_str_loop
    simp only [aFxGe, hi_f, hn_f, Bool.and_self, ↓reduceIte]
    by_cases hge : i ≥ n
    · simp only [hge, decide_true, aTruth_aBool_true, ↓reduceIte]
    · simp only [hge, decide_false, aTruth_aBool_false, Bool.false_eq_true, ↓reduceIte]
      rw [fxAdd_in61 i 1 hi_f h1_f (by omega) (by omega)]
      obtain ⟨wp', hwp_eq, hwp'_f⟩ := fxAdd_isFix wp 1 hwp h1_f
      rw [hwp_eq]
      have hstep := ih (i + 1)
        (pem_checked_put_u8 dst (AVal.int wp) (aCharCodeAt (AVal.str s) (AVal.int i)))
        wp' (by omega) (by omega) (by omega) hwp'_f f1' f2' (by omega) (by omega)
      rw [hstep]

/-- Universal termination & fuel-independence for `enc3-flat`:
    for every `0 ≤ sp ≤ fse ≤ max_fixnum - 3`, any fuel `≥ (fse - sp) + 1` yields the
    exact same result (never exhausts fuel). -/
theorem pem_enc3_flat_terminates_universal (der : List Int) (alpha : List UInt8) (fse : Int)
    (hfse0 : 0 ≤ fse) (hfse : fse ≤ 1152921504606846975 - 3) :
    ∀ (k : Nat) (sp : Int) (dst : AVal) (dp col : Int),
      0 ≤ sp → sp ≤ fse → (fse - sp).toNat ≤ k → aIsFix dp = true → aIsFix col = true →
      ∀ (f1 f2 : Nat), (fse - sp).toNat + 1 ≤ f1 → (fse - sp).toNat + 1 ≤ f2 →
      pem_checked_enc3_flat f1 (AVal.u8vec der) (AVal.str alpha) (AVal.int sp) (AVal.int fse) dst (AVal.int dp) (AVal.int col) =
      pem_checked_enc3_flat f2 (AVal.u8vec der) (AVal.str alpha) (AVal.int sp) (AVal.int fse) dst (AVal.int dp) (AVal.int col) := by
  intro k
  induction k with
  | zero =>
    intro sp dst dp col hsp hsple hle hdp hcol f1 f2 hf1 hf2
    obtain ⟨f1', rfl⟩ : ∃ m, f1 = m + 1 := ⟨f1 - 1, by omega⟩
    obtain ⟨f2', rfl⟩ : ∃ m, f2 = m + 1 := ⟨f2 - 1, by omega⟩
    have hsp_f : aIsFix sp = true := isFix_of_bounds sp (by omega) (by omega)
    have hfse_f : aIsFix fse = true := isFix_of_bounds fse (by omega) (by omega)
    have h3_f : aIsFix 3 = true := isFix_of_bounds 3 (by omega) (by omega)
    have hsp3_f : aIsFix (sp + 3) = true := isFix_of_bounds (sp + 3) (by omega) (by omega)
    unfold pem_checked_enc3_flat
    rw [fxAdd_in61 sp 3 hsp_f h3_f (by omega) (by omega)]
    simp only [aFxGt, hsp3_f, hfse_f, Bool.and_self, ↓reduceIte,
               show sp + 3 > fse by omega, decide_true, aTruth_aBool_true]
  | succ k ih =>
    intro sp dst dp col hsp hsple hle hdp hcol f1 f2 hf1 hf2
    obtain ⟨f1', rfl⟩ : ∃ m, f1 = m + 1 := ⟨f1 - 1, by omega⟩
    obtain ⟨f2', rfl⟩ : ∃ m, f2 = m + 1 := ⟨f2 - 1, by omega⟩
    have hsp_f : aIsFix sp = true := isFix_of_bounds sp (by omega) (by omega)
    have hfse_f : aIsFix fse = true := isFix_of_bounds fse (by omega) (by omega)
    have h3_f : aIsFix 3 = true := isFix_of_bounds 3 (by omega) (by omega)
    have h4_f : aIsFix 4 = true := isFix_of_bounds 4 (by omega) (by omega)
    have h5_f : aIsFix 5 = true := isFix_of_bounds 5 (by omega) (by omega)
    have h0_f : aIsFix 0 = true := isFix_of_bounds 0 (by omega) (by omega)
    have hsp3_f : aIsFix (sp + 3) = true := isFix_of_bounds (sp + 3) (by omega) (by omega)
    unfold pem_checked_enc3_flat
    rw [fxAdd_in61 sp 3 hsp_f h3_f (by omega) (by omega)]
    simp only [aFxGt, hsp3_f, hfse_f, Bool.and_self, ↓reduceIte]
    by_cases hgt : sp + 3 > fse
    · simp only [hgt, decide_true, aTruth_aBool_true, ↓reduceIte]
    · simp only [hgt, decide_false, aTruth_aBool_false, Bool.false_eq_true, ↓reduceIte]
      have hstep :
          (if aTruth (aFxEq (AVal.int col) (AVal.int 60)) then
             pem_checked_enc3_flat f1' (AVal.u8vec der) (AVal.str alpha) (AVal.int (sp + 3)) (AVal.int fse)
               (aU8VecSetU32 (aU8VecSetU32 dst (AVal.int dp) (pem_checked_enc_u32_at (AVal.u8vec der) (AVal.str alpha) (AVal.int sp))) (aFxAdd (AVal.int dp) (AVal.int 4)) (AVal.int 10))
               (aFxAdd (AVal.int dp) (AVal.int 5)) (AVal.int 0)
           else
             pem_checked_enc3_flat f1' (AVal.u8vec der) (AVal.str alpha) (AVal.int (sp + 3)) (AVal.int fse)
               (aU8VecSetU32 dst (AVal.int dp) (pem_checked_enc_u32_at (AVal.u8vec der) (AVal.str alpha) (AVal.int sp)))
               (aFxAdd (AVal.int dp) (AVal.int 4)) (aFxAdd (AVal.int col) (AVal.int 4))) =
          (if aTruth (aFxEq (AVal.int col) (AVal.int 60)) then
             pem_checked_enc3_flat f2' (AVal.u8vec der) (AVal.str alpha) (AVal.int (sp + 3)) (AVal.int fse)
               (aU8VecSetU32 (aU8VecSetU32 dst (AVal.int dp) (pem_checked_enc_u32_at (AVal.u8vec der) (AVal.str alpha) (AVal.int sp))) (aFxAdd (AVal.int dp) (AVal.int 4)) (AVal.int 10))
               (aFxAdd (AVal.int dp) (AVal.int 5)) (AVal.int 0)
           else
             pem_checked_enc3_flat f2' (AVal.u8vec der) (AVal.str alpha) (AVal.int (sp + 3)) (AVal.int fse)
               (aU8VecSetU32 dst (AVal.int dp) (pem_checked_enc_u32_at (AVal.u8vec der) (AVal.str alpha) (AVal.int sp)))
               (aFxAdd (AVal.int dp) (AVal.int 4)) (aFxAdd (AVal.int col) (AVal.int 4))) := by
        split
        · obtain ⟨dp5, hdp5_eq, hdp5_f⟩ := fxAdd_isFix dp 5 hdp h5_f
          rw [hdp5_eq]
          exact ih (sp + 3) _ dp5 0 (by omega) (by omega) (by omega) hdp5_f h0_f f1' f2' (by omega) (by omega)
        · obtain ⟨dp4, hdp4_eq, hdp4_f⟩ := fxAdd_isFix dp 4 hdp h4_f
          obtain ⟨col4, hcol4_eq, hcol4_f⟩ := fxAdd_isFix col 4 hcol h4_f
          rw [hdp4_eq, hcol4_eq]
          exact ih (sp + 3) _ dp4 col4 (by omega) (by omega) (by omega) hdp4_f hcol4_f f1' f2' (by omega) (by omega)
      rw [hstep]

/-! ## Section 3: Concrete End-to-End Witnesses (Including 64-Col SWAR+LUT Fast Paths) -/

end Universal

section Witnesses

private def withModel (f : [AValModel] → AVal) : AVal :=
  @f ⟨fun _ _ => AVal.nil, fun _ => false, fun _ _ => false⟩

private def strBytes (s : String) : List Int :=
  s.toList.map (fun c => Int.ofNat c.toNat)

private def strU8 (s : String) : AVal := AVal.u8vec (strBytes s)

private def vLen (s : String) : AVal := AVal.int (strBytes s).length

/-- Concrete end-to-end witnesses pinning ALL 13 PEM error codes (`-1..-13`) on `pem-validate`:
    `-1` bad flags, `-2` empty EOF, `-3` disallowed pre-text, `-4` bare CR / NUL / CRLF under
    `FLAG-REQUIRE-LF-ONLY`, `-5` malformed BEGIN label, `-6` malformed END boundary,
    `-7` BEGIN/END label mismatch, `-8` label disallowed by mask, `-9` invalid Base64 syntax,
    `-10` non-zero trailing pad bits (`1-pad` and `2-pad`), `-11` non-canonical line length under
    `FLAG-REQUIRE-CANONICAL-64`, `-12` disallowed post-text, `-13` `max-pem` and `max-der` caps. -/
theorem pem_all_13_error_codes_pinned_witnesses :
    let okPem := "-----BEGIN A-----\nAQID\n-----END A-----\n"
    let certPem := "-----BEGIN CERTIFICATE-----\nAQID\n-----END CERTIFICATE-----\n"
    let prePem := "x\n-----BEGIN A-----\nAQID\n-----END A-----\n"
    let crPem := "-----BEGIN A-----\rAQID\n-----END A-----\n"
    let crlfPem := "-----BEGIN A-----\r\nAQID\r\n-----END A-----\r\n"
    let badBegin := "-----BEGIN a-----\nAQID\n-----END a-----\n"
    let badLeadHyph := "-----BEGIN -A-----\nAQID\n-----END -A-----\n"
    let badDblHyph := "-----BEGIN A--B-----\nAQID\n-----END A--B-----\n"
    let badEnd := "-----BEGIN A-----\nAQID\n-----END A----\n"
    let mismatch := "-----BEGIN A-----\nAQID\n-----END B-----\n"
    let badB64 := "-----BEGIN A-----\nAQ!D\n-----END A-----\n"
    let badPad2 := "-----BEGIN A-----\nAR==\n-----END A-----\n"
    let badPad1 := "-----BEGIN A-----\nAAB=\n-----END A-----\n"
    let nonCan64 := "-----BEGIN A-----\nAQID\nBA==\n-----END A-----\n"
    let postPem := "-----BEGIN A-----\nAQID\n-----END A-----\nx\n"
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 okPem) (AVal.int 0) (vLen okPem) (AVal.int 16) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-1) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 okPem) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-2) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 prePem) (AVal.int 0) (vLen prePem) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-3) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 crPem) (AVal.int 0) (vLen crPem) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-4) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 crlfPem) (AVal.int 0) (vLen crlfPem) (AVal.int 4) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-4) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 badBegin) (AVal.int 0) (vLen badBegin) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-5) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 badLeadHyph) (AVal.int 0) (vLen badLeadHyph) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-5) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 badDblHyph) (AVal.int 0) (vLen badDblHyph) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-5) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 badEnd) (AVal.int 0) (vLen badEnd) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-6) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 mismatch) (AVal.int 0) (vLen mismatch) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-7) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 certPem) (AVal.int 0) (vLen certPem) (AVal.int 0) (AVal.int 2) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-8) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 badB64) (AVal.int 0) (vLen badB64) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-9) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 badPad2) (AVal.int 0) (vLen badPad2) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-10) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 badPad1) (AVal.int 0) (vLen badPad1) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-10) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 nonCan64) (AVal.int 0) (vLen nonCan64) (AVal.int 8) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-11) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 postPem) (AVal.int 0) (vLen postPem) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-12) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 okPem) (AVal.int 0) (vLen okPem) (AVal.int 0) (AVal.int 511) (AVal.int 10) (AVal.int 4096)) = AVal.int (-13) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 okPem) (AVal.int 0) (vLen okPem) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 2)) = AVal.int (-13) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 certPem) (AVal.int 0) (vLen certPem) (AVal.int 2) (AVal.int 511) (AVal.int 35) (AVal.int 1000)) = AVal.int (-13) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 certPem) (AVal.int 0) (vLen certPem) (AVal.int 2) (AVal.int 511) (AVal.int 36) (AVal.int 1000)) = AVal.int (-13) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 certPem) (AVal.int 0) (vLen certPem) (AVal.int 2) (AVal.int 511) (AVal.int 38) (AVal.int 1000)) = AVal.int (-13) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 okPem) (AVal.int 0) (vLen okPem) (AVal.int 2) (AVal.int 511) (AVal.int 0) (AVal.int 4096)) = AVal.int (-13) := by
  decide +kernel

set_option maxRecDepth 2048 in
/-- Concrete end-to-end witnesses pinning all 9 RFC 7468 label classifications (`1..9`),
    canonical 64-col LF & CRLF acceptance (exercising `val-lines64-loop`), `FLAG-ALLOW-PRE-TEXT` (`1`),
    `FLAG-ALLOW-POST-TEXT` (`2`) multi-PEM chain stepping, `FLAG-REQUIRE-LF-ONLY` (`4`), and
    `FLAG-REQUIRE-CANONICAL-64` (`8`). -/
theorem pem_rfc7468_labels_and_flags_witnesses :
    let l1 := strU8 "CERTIFICATE"
    let l2 := strU8 "PRIVATE KEY"
    let l3 := strU8 "PUBLIC KEY"
    let l4 := strU8 "CERTIFICATE REQUEST"
    let l5 := strU8 "X509 CRL"
    let l6 := strU8 "ENCRYPTED PRIVATE KEY"
    let l7 := strU8 "RSA PRIVATE KEY"
    let l8 := strU8 "EC PRIVATE KEY"
    let l9 := strU8 "CUSTOM LABEL"
    let lHyph := strU8 "A-B"
    let hyphPem := "-----BEGIN A-B-----\nAQID\n-----END A-B-----\n"
    let crlfPem := "-----BEGIN A-----\r\nAQID\r\n-----END A-----\r\n"
    let prePem := "x\n-----BEGIN A-----\nAQID\n-----END A-----\n"
    let chain := "-----BEGIN A-----\nAQ==\n-----END A-----\n-----BEGIN B-----\nAg==\n-----END B-----\n"
    let b64_64 := "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA\nAQ==\n"
    let can64 := "-----BEGIN A-----\n" ++ b64_64 ++ "-----END A-----\n"
    let nxt1 := withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 chain) (AVal.int 0) (vLen chain) (AVal.int 2) (AVal.int 511) (AVal.int 4096) (AVal.int 4096))
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 l1 (AVal.int 0) (vLen "CERTIFICATE")) = AVal.int 1 ∧
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 l2 (AVal.int 0) (vLen "PRIVATE KEY")) = AVal.int 2 ∧
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 l3 (AVal.int 0) (vLen "PUBLIC KEY")) = AVal.int 3 ∧
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 l4 (AVal.int 0) (vLen "CERTIFICATE REQUEST")) = AVal.int 4 ∧
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 l5 (AVal.int 0) (vLen "X509 CRL")) = AVal.int 5 ∧
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 l6 (AVal.int 0) (vLen "ENCRYPTED PRIVATE KEY")) = AVal.int 6 ∧
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 l7 (AVal.int 0) (vLen "RSA PRIVATE KEY")) = AVal.int 7 ∧
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 l8 (AVal.int 0) (vLen "EC PRIVATE KEY")) = AVal.int 8 ∧
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 l9 (AVal.int 0) (vLen "CUSTOM LABEL")) = AVal.int 9 ∧
    withModel (fun [AValModel] => pem_checked_pem_classify_label 200 lHyph (AVal.int 0) (vLen "A-B")) = AVal.int 9 ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 hyphPem) (AVal.int 0) (vLen hyphPem) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = vLen hyphPem ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 crlfPem) (AVal.int 0) (vLen crlfPem) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = vLen crlfPem ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 prePem) (AVal.int 0) (vLen prePem) (AVal.int 1) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = vLen prePem ∧
    nxt1 = AVal.int 39 ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 chain) nxt1 (vLen chain) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = vLen chain ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 can64) (AVal.int 0) (vLen can64) (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = vLen can64 := by
  decide +kernel

/-- Concrete end-to-end witnesses pinning exact `pem-decode-into` byte recovery for 1-byte (`==`),
    2-byte (`=`), 3-byte (unpadded), single-line CRLF, and CRLF-delimited multi-line PEM payloads,
    plus untouched destination on decode error. -/
theorem pem_decode_into_byte_recovery_witnesses :
    let p1 := "-----BEGIN A-----\nAQ==\n-----END A-----\n"
    let p2 := "-----BEGIN A-----\nAQI=\n-----END A-----\n"
    let p3 := "-----BEGIN A-----\nAQID\n-----END A-----\n"
    let p3crlf := "-----BEGIN A-----\r\nAQID\r\n-----END A-----\r\n"
    let p5 := "-----BEGIN A-----\r\nAQID\r\nBAU=\r\n-----END A-----\r\n"
    let bad := "-----BEGIN A-----\nAR==\n-----END A-----\n"
    withModel (fun [AValModel] => pem_checked_pem_decode_check 200 (strU8 p1) (AVal.int 0) (vLen p1) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.int 1) (AVal.int 0)) = AVal.int 1 ∧
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 (strU8 p1) (AVal.int 0) (vLen p1) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec [0]) (AVal.int 0)) = AVal.u8vec [1] ∧
    withModel (fun [AValModel] => pem_checked_pem_decode_check 200 (strU8 p2) (AVal.int 0) (vLen p2) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.int 2) (AVal.int 0)) = AVal.int 2 ∧
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 (strU8 p2) (AVal.int 0) (vLen p2) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec [0, 0]) (AVal.int 0)) = AVal.u8vec [1, 2] ∧
    withModel (fun [AValModel] => pem_checked_pem_decode_check 200 (strU8 p3) (AVal.int 0) (vLen p3) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.int 3) (AVal.int 0)) = AVal.int 3 ∧
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 (strU8 p3) (AVal.int 0) (vLen p3) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec [0, 0, 0]) (AVal.int 0)) = AVal.u8vec [1, 2, 3] ∧
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 (strU8 p3crlf) (AVal.int 0) (vLen p3crlf) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec [0, 0, 0]) (AVal.int 0)) = AVal.u8vec [1, 2, 3] ∧
    withModel (fun [AValModel] => pem_checked_pem_decode_check 200 (strU8 p5) (AVal.int 0) (vLen p5) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.int 5) (AVal.int 0)) = AVal.int 5 ∧
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 (strU8 p5) (AVal.int 0) (vLen p5) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec [0, 0, 0, 0, 0]) (AVal.int 0)) = AVal.u8vec [1, 2, 3, 4, 5] ∧
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 (strU8 bad) (AVal.int 0) (vLen bad) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec [9, 9, 9]) (AVal.int 0)) = AVal.u8vec [9, 9, 9] ∧
    withModel (fun [AValModel] => pem_checked_pem_decode_check 200 (strU8 p1) (AVal.int 0) (vLen p1) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.int 1) (AVal.int (-1))) = AVal.int (-1) ∧
    withModel (fun [AValModel] => pem_checked_pem_decode_check 200 (strU8 p1) (AVal.int 0) (vLen p1) (AVal.int 0) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.int 1) (AVal.int 2)) = AVal.int (-1) := by
  decide +kernel

set_option maxRecDepth 2048 in
/-- Concrete end-to-end roundtrip witnesses pinning `pem-encode-into -> pem-validate-into ->
    pem-decode-into` for 1-byte (`==`), 2-byte (`=`), 3-byte (unpadded), and 53-byte (48 + 5 B
    = 64-col line 1 + 8-char line 2, genuinely exercising ALL packed fast-path helpers:
    `enc3-flat`, `enc-u32-at`, `val-lines64-loop`, `val-u32-at`, `dec4-flat`, and `dec-u32-at`)
    DER payloads under `flags = 12`. -/
theorem pem_encode_validate_decode_roundtrip_witnesses :
    let lbl := strU8 "A"
    let d1 : List Int := [48]
    let d2 : List Int := [48, 0]
    let d3 : List Int := [48, 1, 255]
    let d53 : List Int := List.replicate 48 65 ++ [1, 2, 3, 4, 5]
    let n1 := pem_checked_pem_encode_size_typed 1 1
    let n2 := pem_checked_pem_encode_size_typed 1 2
    let n3 := pem_checked_pem_encode_size_typed 1 3
    let n53 := pem_checked_pem_encode_size_typed 1 53
    let e1 := withModel (fun [AValModel] => pem_checked_pem_encode_into 200 lbl (AVal.u8vec d1) (AVal.int 0) (AVal.int 1) (AVal.u8vec (List.replicate n1.toNat 0)) (AVal.int 0))
    let e2 := withModel (fun [AValModel] => pem_checked_pem_encode_into 200 lbl (AVal.u8vec d2) (AVal.int 0) (AVal.int 2) (AVal.u8vec (List.replicate n2.toNat 0)) (AVal.int 0))
    let e3 := withModel (fun [AValModel] => pem_checked_pem_encode_into 200 lbl (AVal.u8vec d3) (AVal.int 0) (AVal.int 3) (AVal.u8vec (List.replicate n3.toNat 0)) (AVal.int 0))
    let e53 := withModel (fun [AValModel] => pem_checked_pem_encode_into 200 lbl (AVal.u8vec d53) (AVal.int 0) (AVal.int 53) (AVal.u8vec (List.replicate n53.toNat 0)) (AVal.int 0))
    let m3 := withModel (fun [AValModel] => pem_checked_pem_validate_into 200 e3 (AVal.int 0) (AVal.int n3) (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) pem_checked_pem_meta_new)
    withModel (fun [AValModel] => pem_checked_pem_validate 200 e1 (AVal.int 0) (AVal.int n1) (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int n1 ∧
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 e1 (AVal.int 0) (AVal.int n1) (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec (List.replicate 1 0)) (AVal.int 0)) = AVal.u8vec d1 ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 e2 (AVal.int 0) (AVal.int n2) (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int n2 ∧
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 e2 (AVal.int 0) (AVal.int n2) (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec (List.replicate 2 0)) (AVal.int 0)) = AVal.u8vec d2 ∧
    withModel (fun [AValModel] => pem_checked_pem_meta_rc m3) = AVal.int n3 ∧
    withModel (fun [AValModel] => pem_checked_get_i64 m3 (AVal.int 1)) = AVal.int 9 ∧
    withModel (fun [AValModel] => pem_checked_get_i64 m3 (AVal.int 6)) = AVal.int 3 ∧
    withModel (fun [AValModel] => pem_checked_get_i64 m3 (AVal.int 7)) = AVal.int 1 ∧
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 e3 (AVal.int 0) (AVal.int n3) (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec (List.replicate 3 0)) (AVal.int 0)) = AVal.u8vec d3 ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 e53 (AVal.int 0) (AVal.int n53) (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int n53 ∧
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 e53 (AVal.int 0) (AVal.int n53) (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec (List.replicate 53 0)) (AVal.int 0)) = AVal.u8vec d53 := by
  decide +kernel

set_option maxRecDepth 2048 in
/-- Concrete end-to-end fast-path edge-case witnesses pinning:
    - `AAC=` (1-pad non-zero trailing bit after a 64-col line -> `-10`),
    - `AI==` (2-pad non-zero trailing bit after a 64-col line -> `-10`),
    - `skip-full64` respecting `max-der = 45` on full 64-col line followed by 68-col line (`-13`, not `-11`),
    - `val-lines64-loop` rejecting 69 `'A'`s (missing LF at offset 64 -> `-11`),
    - `val-line64-ok?` rejecting illegal `'!'` at offset 60 inside a 64-col line (`-9`),
    - `val-line64-ok?` rejecting TWO invalid `'@'` bytes inside the same 4B word (pos `0,1`, `-9`, proving `fxor` bitwise OR never cancels),
    - `pem-decode-into` leaving `dst` untouched on fast-path `-10` after a 64-col line. -/
theorem pem_fast_path_edge_cases_witnesses :
    let line64 := "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA\n"
    let line68 := "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA\n"
    let line69 := "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA\n"
    let line64Bad := "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA!AAA\n"
    let line64Bad2 := "@@AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA\n"
    let pad1After64 := "-----BEGIN A-----\n" ++ line64 ++ "AAC=\n-----END A-----\n"
    let pad2After64 := "-----BEGIN A-----\n" ++ line64 ++ "AI==\n-----END A-----\n"
    let cap64Then68 := "-----BEGIN A-----\n" ++ line64 ++ line68 ++ "-----END A-----\n"
    let forged69 := "-----BEGIN A-----\n" ++ line69 ++ "-----END A-----\n"
    let badOff60 := "-----BEGIN A-----\n" ++ line64Bad ++ "-----END A-----\n"
    let bad2 := "-----BEGIN A-----\n" ++ line64Bad2 ++ "-----END A-----\n"
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 pad1After64) (AVal.int 0) (vLen pad1After64) (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-10) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 pad2After64) (AVal.int 0) (vLen pad2After64) (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-10) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 cap64Then68) (AVal.int 0) (vLen cap64Then68) (AVal.int 8) (AVal.int 511) (AVal.int 4096) (AVal.int 45)) = AVal.int (-13) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 forged69) (AVal.int 0) (vLen forged69) (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-11) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 badOff60) (AVal.int 0) (vLen badOff60) (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-9) ∧
    withModel (fun [AValModel] => pem_checked_pem_validate 200 (strU8 bad2) (AVal.int 0) (vLen bad2) (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096)) = AVal.int (-9) ∧
    withModel (fun [AValModel] => pem_checked_pem_decode_into 200 (strU8 pad1After64) (AVal.int 0) (vLen pad1After64) (AVal.int 12) (AVal.int 511) (AVal.int 4096) (AVal.int 4096) (AVal.u8vec [7, 7, 7]) (AVal.int 0)) = AVal.u8vec [7, 7, 7] := by
  decide +kernel


end Witnesses

/-! ## Complete Axiom Audit (100% of Public Theorems) -/

#print axioms pem_meta_new_exact
#print axioms pem_b64_std_bijection_universal
#print axioms pem_b64_trailing_bits_impossibility_universal
#print axioms pem_flags_bounds_universal
#print axioms pem_validate_into_undersized_meta_universal
#print axioms pem_validate_into_reused_overwrite_universal
#print axioms pem_wrapper_propagation_universal
#print axioms pem_label_mismatch_impossibility_universal
#print axioms pem_label_allowlist_and_classifier_universal
#print axioms pem_validate_label_disallowed_universal
#print axioms pem_61bit_fixnum_range_safety_universal
#print axioms pem_cap_monotonicity_universal
#print axioms pem_encode_into_error_unchanged_universal
#print axioms pem_decode_into_error_unchanged_universal
#print axioms pem_match_str_loop_terminates_universal
#print axioms pem_val_line64_ok_terminates_universal
#print axioms pem_val_lines64_loop_terminates_universal
#print axioms pem_dec4_flat_terminates_universal
#print axioms pem_copy_str_loop_terminates_universal
#print axioms pem_enc3_flat_terminates_universal
#print axioms pem_all_13_error_codes_pinned_witnesses
#print axioms pem_rfc7468_labels_and_flags_witnesses
#print axioms pem_decode_into_byte_recovery_witnesses
#print axioms pem_encode_validate_decode_roundtrip_witnesses
#print axioms pem_fast_path_edge_cases_witnesses

end PemCheckedProof
