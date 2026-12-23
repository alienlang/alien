-- @alien-proof: extracted
/-
  PeCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero gaps, zero custom axioms)
  formal proofs for `lib/pe_checked.aln` (Microsoft PE/COFF PE32 0x10B & PE32+ 0x20B
  Anti-CVE Structural Validator and Canonical Minimal PE32+ Checked Encoder),
  mechanically extracted into `PeCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import PeCheckedExtracted

namespace PeCheckedProof
open AlienPrelude PeCheckedExtracted

set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Core Vector, Byte, Little-Endian & Loop Helpers -/

private theorem u8Len_nonneg (xs : List Int) : 0 ≤ aU8VecLenTyped xs := by
  unfold aU8VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _

private theorem ite_true_eq {α : Sort u} {c : Prop} [Decidable c] {t e : α} (h : c) :
    (if c then t else e) = t := by
  split
  · rfl
  · contradiction

private theorem ite_false_eq {α : Sort u} {c : Prop} [Decidable c] {t e : α} (h : ¬ c) :
    (if c then t else e) = e := by
  split
  · contradiction
  · rfl

private theorem i64Len_nonneg (xs : List Int) : 0 ≤ aI64VecLenTyped xs := by
  unfold aI64VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _

private theorem i64Len_set (xs : List Int) (i v : Int) :
    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
  unfold aI64VecLenTyped aI64VecSetTyped
  dsimp only
  repeat (first | rfl | split | simp)

private theorem i64Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 ≤ i)
    (hi1 : i < aI64VecLenTyped xs) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) i = v := by
  rw [show aI64VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aI64VecRefTyped aI64VecSetTyped
  have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]

private theorem i64Ref_set_ne (xs : List Int) (i j v : Int)
    (hi0 : 0 ≤ i) (hj0 : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) j = aI64VecRefTyped xs j := by
  unfold aI64VecRefTyped aI64VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem put_i64_len (m : List Int) (i v : Int) :
    aI64VecLenTyped (pe_checked_put_i64_typed m i v) = aI64VecLenTyped m := by
  unfold pe_checked_put_i64_typed
  split
  · exact i64Len_set m i v
  · rfl

private theorem put_i64_ref_same (m : List Int) (i v : Int)
    (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped m) :
    aI64VecRefTyped (pe_checked_put_i64_typed m i v) i = v := by
  unfold pe_checked_put_i64_typed
  have hc : ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped m))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hc, ↓reduceDIte]
  exact i64Ref_set_same m i v h0 h1

private theorem put_i64_ref_ne (m : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (pe_checked_put_i64_typed m i v) j = aI64VecRefTyped m j := by
  unfold pe_checked_put_i64_typed
  split
  · rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne m i j v (by omega) hj hne
  · rfl

private theorem meta_write_len_and_slot0 (m : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int)
    (hm : aI64VecLenTyped m ≥ 10) :
    aI64VecLenTyped (pe_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = aI64VecLenTyped m ∧
    aI64VecRefTyped (pe_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) 0 = s0 ∧
    pe_checked_pe_meta_rc_typed (pe_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 := by
  have hnotlt : ¬ (aI64VecLenTyped m < 10) := by omega
  have hlen : aI64VecLenTyped (pe_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = aI64VecLenTyped m := by
    unfold pe_checked_meta_write_typed
    simp only [hnotlt, ↓reduceDIte, put_i64_len]
  have h0 : aI64VecRefTyped (pe_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) 0 = s0 := by
    unfold pe_checked_meta_write_typed
    simp only [hnotlt, ↓reduceDIte]
    repeat (rw [put_i64_ref_ne _ _ 0 _ (by omega) (by omega)])
    exact put_i64_ref_same m 0 s0 (by omega) (by omega)
  refine ⟨hlen, h0, ?_⟩
  unfold pe_checked_pe_meta_rc_typed pe_checked_get_i64_typed
  rw [hlen]
  simp only [hnotlt, ↓reduceDIte]
  have hc : ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped m))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hc, ↓reduceDIte, h0]

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped
  dsimp only
  repeat (first | rfl | split | simp)

private theorem put_u8_len (out : List Int) (wp b : Int) :
    aU8VecLenTyped (pe_checked_put_u8_typed out wp b) = aU8VecLenTyped out := by
  unfold pe_checked_put_u8_typed
  split
  · exact u8Len_set out wp b
  · rfl

private theorem get_u8_put_u8_same (out : List Int) (wp b : Int)
    (hwp0 : 0 ≤ wp) (hwp1 : wp < aU8VecLenTyped out) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    pe_checked_get_u8_typed (pe_checked_put_u8_typed out wp b) wp = b := by
  unfold pe_checked_put_u8_typed pe_checked_get_u8_typed
  have hc1 : ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped out))) &&
               (decide (b ≥ 0))) && (decide (b ≤ 255))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hc1, ↓reduceDIte, u8Len_set]
  have hc2 : ((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped out))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hc2, ↓reduceDIte]
  rw [show aU8VecLenTyped out = (out.length : Int) from Int.ofNat_eq_natCast _] at hwp1
  unfold aU8VecRefTyped aU8VecSetTyped aU8Wrap
  have hlt : wp.toNat < out.length := by omega
  simp only [show ¬ (wp < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]
  omega

private theorem get_u8_put_u8_ne (out : List Int) (wp j b : Int) (hne : j ≠ wp) :
    pe_checked_get_u8_typed (pe_checked_put_u8_typed out wp b) j =
      pe_checked_get_u8_typed out j := by
  unfold pe_checked_put_u8_typed
  split
  · rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    unfold pe_checked_get_u8_typed
    rw [u8Len_set]
    split
    · rename_i hj
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hj
      unfold aU8VecRefTyped aU8VecSetTyped
      simp only [show ¬ (wp < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
                 List.getElem?_set_ne (show wp.toNat ≠ j.toNat by omega)]
    · rfl
  · rfl

private theorem put_le16_len (dst : List Int) (p v : Int) :
    aU8VecLenTyped (pe_checked_put_le16_typed dst p v) = aU8VecLenTyped dst := by
  unfold pe_checked_put_le16_typed
  rw [put_u8_len, put_u8_len]

private theorem put_le32_len (dst : List Int) (p v : Int) :
    aU8VecLenTyped (pe_checked_put_le32_typed dst p v) = aU8VecLenTyped dst := by
  unfold pe_checked_put_le32_typed
  rw [put_u8_len, put_u8_len, put_u8_len, put_u8_len]

private theorem get_u8_put_le16_ne (dst : List Int) (p j v : Int)
    (h0 : j ≠ p) (h1 : j ≠ p + 1) :
    pe_checked_get_u8_typed (pe_checked_put_le16_typed dst p v) j =
      pe_checked_get_u8_typed dst j := by
  unfold pe_checked_put_le16_typed
  rw [get_u8_put_u8_ne _ _ _ _ h1, get_u8_put_u8_ne _ _ _ _ h0]

private theorem get_u8_put_le32_ne (dst : List Int) (p j v : Int)
    (h0 : j ≠ p) (h1 : j ≠ p + 1) (h2 : j ≠ p + 2) (h3 : j ≠ p + 3) :
    pe_checked_get_u8_typed (pe_checked_put_le32_typed dst p v) j =
      pe_checked_get_u8_typed dst j := by
  unfold pe_checked_put_le32_typed
  rw [get_u8_put_u8_ne _ _ _ _ h3, get_u8_put_u8_ne _ _ _ _ h2,
      get_u8_put_u8_ne _ _ _ _ h1, get_u8_put_u8_ne _ _ _ _ h0]

private theorem get_le16_put_u8_ne (dst : List Int) (p q v : Int)
    (h : q + 2 ≤ p ∨ p + 1 ≤ q) :
    pe_checked_get_le16_typed (pe_checked_put_u8_typed dst p v) q =
      pe_checked_get_le16_typed dst q := by
  unfold pe_checked_get_le16_typed
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_le16_put_le16_ne (dst : List Int) (p q v : Int)
    (h : q + 2 ≤ p ∨ p + 2 ≤ q) :
    pe_checked_get_le16_typed (pe_checked_put_le16_typed dst p v) q =
      pe_checked_get_le16_typed dst q := by
  unfold pe_checked_get_le16_typed
  rw [get_u8_put_le16_ne _ _ _ _ (by omega) (by omega),
      get_u8_put_le16_ne _ _ _ _ (by omega) (by omega)]

private theorem get_le16_put_le32_ne (dst : List Int) (p q v : Int)
    (h : q + 2 ≤ p ∨ p + 4 ≤ q) :
    pe_checked_get_le16_typed (pe_checked_put_le32_typed dst p v) q =
      pe_checked_get_le16_typed dst q := by
  unfold pe_checked_get_le16_typed
  rw [get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega),
      get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega)]

private theorem get_le32_put_u8_ne (dst : List Int) (p q v : Int)
    (h : q + 4 ≤ p ∨ p + 1 ≤ q) :
    pe_checked_get_le32_typed (pe_checked_put_u8_typed dst p v) q =
      pe_checked_get_le32_typed dst q := by
  unfold pe_checked_get_le32_typed
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_le32_put_le16_ne (dst : List Int) (p q v : Int)
    (h : q + 4 ≤ p ∨ p + 2 ≤ q) :
    pe_checked_get_le32_typed (pe_checked_put_le16_typed dst p v) q =
      pe_checked_get_le32_typed dst q := by
  unfold pe_checked_get_le32_typed
  rw [get_u8_put_le16_ne _ _ _ _ (by omega) (by omega), get_u8_put_le16_ne _ _ _ _ (by omega) (by omega),
      get_u8_put_le16_ne _ _ _ _ (by omega) (by omega), get_u8_put_le16_ne _ _ _ _ (by omega) (by omega)]

private theorem get_le32_put_le32_ne (dst : List Int) (p q v : Int)
    (h : q + 4 ≤ p ∨ p + 4 ≤ q) :
    pe_checked_get_le32_typed (pe_checked_put_le32_typed dst p v) q =
      pe_checked_get_le32_typed dst q := by
  unfold pe_checked_get_le32_typed
  rw [get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega),
      get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega),
      get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega),
      get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega)]

private theorem get_le16_put_le16_same (dst : List Int) (p v : Int)
    (hp0 : 0 ≤ p) (hp1 : p + 2 ≤ aU8VecLenTyped dst) (hv0 : 0 ≤ v) (hv1 : v < 65536) :
    pe_checked_get_le16_typed (pe_checked_put_le16_typed dst p v) p = v := by
  unfold pe_checked_get_le16_typed pe_checked_put_le16_typed
  have hm0 : 0 ≤ Int.fmod v 256 ∧ Int.fmod v 256 ≤ 255 := by
    simp only [Int.fmod_eq_emod]; omega
  have hm1 : 0 ≤ Int.fmod (Int.fdiv v 256) 256 ∧ Int.fmod (Int.fdiv v 256) 256 ≤ 255 := by
    simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega
  rw [get_u8_put_u8_ne _ (p + 1) p _ (by omega),
      get_u8_put_u8_same dst p _ hp0 (by omega) hm0.1 hm0.2,
      get_u8_put_u8_same _ (p + 1) _ (by omega) (by rw [put_u8_len]; omega) hm1.1 hm1.2]
  simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega

private theorem get_le32_put_le32_same (dst : List Int) (p v : Int)
    (hp0 : 0 ≤ p) (hp1 : p + 4 ≤ aU8VecLenTyped dst) (hv0 : 0 ≤ v) (hv1 : v < 4294967296) :
    pe_checked_get_le32_typed (pe_checked_put_le32_typed dst p v) p = v := by
  unfold pe_checked_get_le32_typed pe_checked_put_le32_typed
  have hm0 : 0 ≤ Int.fmod v 256 ∧ Int.fmod v 256 ≤ 255 := by
    simp only [Int.fmod_eq_emod]; omega
  have hm1 : 0 ≤ Int.fmod (Int.fdiv v 256) 256 ∧ Int.fmod (Int.fdiv v 256) 256 ≤ 255 := by
    simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega
  have hm2 : 0 ≤ Int.fmod (Int.fdiv v 65536) 256 ∧ Int.fmod (Int.fdiv v 65536) 256 ≤ 255 := by
    simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega
  have hm3 : 0 ≤ Int.fmod (Int.fdiv v 16777216) 256 ∧ Int.fmod (Int.fdiv v 16777216) 256 ≤ 255 := by
    simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega
  have h0 : pe_checked_get_u8_typed
      (pe_checked_put_u8_typed
        (pe_checked_put_u8_typed
          (pe_checked_put_u8_typed
            (pe_checked_put_u8_typed dst p (Int.fmod v 256))
            (p + 1) (Int.fmod (Int.fdiv v 256) 256))
          (p + 2) (Int.fmod (Int.fdiv v 65536) 256))
        (p + 3) (Int.fmod (Int.fdiv v 16777216) 256)) p = Int.fmod v 256 := by
    rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_same dst p _ hp0 (by omega) hm0.1 hm0.2]
  have h1 : pe_checked_get_u8_typed
      (pe_checked_put_u8_typed
        (pe_checked_put_u8_typed
          (pe_checked_put_u8_typed
            (pe_checked_put_u8_typed dst p (Int.fmod v 256))
            (p + 1) (Int.fmod (Int.fdiv v 256) 256))
          (p + 2) (Int.fmod (Int.fdiv v 65536) 256))
        (p + 3) (Int.fmod (Int.fdiv v 16777216) 256)) (p + 1) = Int.fmod (Int.fdiv v 256) 256 := by
    rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_same _ (p + 1) _ (by omega) (by rw [put_u8_len]; omega) hm1.1 hm1.2]
  have h2 : pe_checked_get_u8_typed
      (pe_checked_put_u8_typed
        (pe_checked_put_u8_typed
          (pe_checked_put_u8_typed
            (pe_checked_put_u8_typed dst p (Int.fmod v 256))
            (p + 1) (Int.fmod (Int.fdiv v 256) 256))
          (p + 2) (Int.fmod (Int.fdiv v 65536) 256))
        (p + 3) (Int.fmod (Int.fdiv v 16777216) 256)) (p + 2) = Int.fmod (Int.fdiv v 65536) 256 := by
    rw [get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_same _ (p + 2) _ (by omega)
          (by rw [put_u8_len, put_u8_len]; omega) hm2.1 hm2.2]
  have h3 : pe_checked_get_u8_typed
      (pe_checked_put_u8_typed
        (pe_checked_put_u8_typed
          (pe_checked_put_u8_typed
            (pe_checked_put_u8_typed dst p (Int.fmod v 256))
            (p + 1) (Int.fmod (Int.fdiv v 256) 256))
          (p + 2) (Int.fmod (Int.fdiv v 65536) 256))
        (p + 3) (Int.fmod (Int.fdiv v 16777216) 256)) (p + 3) = Int.fmod (Int.fdiv v 16777216) 256 := by
    rw [get_u8_put_u8_same _ (p + 3) _ (by omega)
          (by rw [put_u8_len, put_u8_len, put_u8_len]; omega) hm3.1 hm3.2]
  rw [h0, h1, h2, h3]
  simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega

private theorem zero_range_loop_len (dst : List Int) (wp i n rem : Int) (hrem : rem ≥ 0) :
    aU8VecLenTyped (pe_checked_zero_range_loop_typed dst wp i n rem hrem) =
      aU8VecLenTyped dst := by
  fun_induction pe_checked_zero_range_loop_typed dst wp i n rem hrem with
  | case1 => rfl
  | case2 => rfl
  | case3 dst i rem hrem _ _ ih =>
    rw [ih, put_u8_len]

private theorem zero_range_loop_get_u8 (dst : List Int) (wp i n rem : Int) (hrem : rem ≥ 0)
    (hi0 : 0 ≤ i) (hwp0 : 0 ≤ wp) (hfit : wp + n ≤ aU8VecLenTyped dst)
    (hrem_ge : n - i ≤ rem) (j : Int) :
    pe_checked_get_u8_typed (pe_checked_zero_range_loop_typed dst wp i n rem hrem) j =
      if wp + i ≤ j ∧ j < wp + n then 0 else pe_checked_get_u8_typed dst j := by
  fun_induction pe_checked_zero_range_loop_typed dst wp i n rem hrem with
  | case1 dst i rem hrem hge =>
    simp only [show ¬ (wp + i ≤ j ∧ j < wp + n) by omega, ↓reduceIte]
  | case2 dst i rem hrem hlt hle =>
    simp only [show ¬ (wp + i ≤ j ∧ j < wp + n) by omega, ↓reduceIte]
  | case3 dst i rem hrem hlt hgt ih =>
    have hfit' : wp + n ≤ aU8VecLenTyped (pe_checked_put_u8_typed dst (wp + i) 0) := by
      rw [put_u8_len]; exact hfit
    rw [ih (by omega) hfit' (by omega)]
    by_cases hjeq : j = wp + i
    · subst hjeq
      have h1 : ¬ (wp + (i + 1) ≤ wp + i ∧ wp + i < wp + n) := by omega
      have h2 : wp + i ≤ wp + i ∧ wp + i < wp + n := by omega
      rw [ite_false_eq h1, ite_true_eq h2]
      exact get_u8_put_u8_same dst (wp + i) 0 (by omega) (by omega) (by omega) (by omega)
    · rw [get_u8_put_u8_ne dst (wp + i) j 0 hjeq]
      by_cases hcond : wp + i ≤ j ∧ j < wp + n
      · simp only [hcond, show wp + (i + 1) ≤ j ∧ j < wp + n by omega, ↓reduceIte]
      · simp only [hcond, show ¬ (wp + (i + 1) ≤ j ∧ j < wp + n) by omega, ↓reduceIte]

private theorem copy_u8_loop_len (dst : List Int) (dp : Int) (src : List Int) (sp i n rem : Int)
    (hrem : rem ≥ 0) :
    aU8VecLenTyped (pe_checked_copy_u8_loop_typed dst dp src sp i n rem hrem) =
      aU8VecLenTyped dst := by
  fun_induction pe_checked_copy_u8_loop_typed dst dp src sp i n rem hrem with
  | case1 => rfl
  | case2 => rfl
  | case3 dst i rem hrem _ _ ih =>
    rw [ih, put_u8_len]

private theorem copy_u8_loop_get_u8_outside (dst : List Int) (dp : Int) (src : List Int)
    (sp i n rem : Int) (hrem : rem ≥ 0) (j : Int) (hj : j < dp + i ∨ dp + n ≤ j) :
    pe_checked_get_u8_typed (pe_checked_copy_u8_loop_typed dst dp src sp i n rem hrem) j =
      pe_checked_get_u8_typed dst j := by
  fun_induction pe_checked_copy_u8_loop_typed dst dp src sp i n rem hrem with
  | case1 => rfl
  | case2 => rfl
  | case3 dst i rem hrem hlt hgt ih =>
    rw [ih (by omega)]
    exact get_u8_put_u8_ne dst (dp + i) j _ (by omega)

private theorem clear_short_meta_loop_spec_full (m : List Int) (i rem : Int) (hrem : rem ≥ 0)
    (hi0 : 0 ≤ i) :
    aI64VecLenTyped (pe_checked_clear_short_meta_loop_typed m i rem hrem) =
      aI64VecLenTyped m ∧
    ∀ j : Int, 0 ≤ j → j < aI64VecLenTyped m →
      aI64VecRefTyped (pe_checked_clear_short_meta_loop_typed m i rem hrem) j =
        if i ≤ j ∧ j < i + rem then -1 else aI64VecRefTyped m j := by
  fun_induction pe_checked_clear_short_meta_loop_typed m i rem hrem with
  | case1 m i rem hrem hle =>
    refine ⟨rfl, fun j _ _ => ?_⟩
    simp only [show ¬ (i ≤ j ∧ j < i + rem) by omega, ↓reduceIte]
  | case2 m i rem hrem hgt hge =>
    refine ⟨rfl, fun j _ hj1 => ?_⟩
    simp only [show ¬ (i ≤ j ∧ j < i + rem) by omega, ↓reduceIte]
  | case3 m i rem hrem hgt hlt ih =>
    have hih := ih (by omega)
    refine ⟨by rw [hih.1, put_i64_len], fun j hj0 hj1 => ?_⟩
    have hj1' : j < aI64VecLenTyped (pe_checked_put_i64_typed m i (-1)) := by
      rw [put_i64_len]; exact hj1
    rw [hih.2 j hj0 hj1']
    by_cases hjeq : j = i
    · have hc1 : ¬ (i + 1 ≤ j ∧ j < i + 1 + (rem - 1)) := by omega
      have hc2 : i ≤ j ∧ j < i + rem := by omega
      simp only [hc1, hc2, ↓reduceIte]
      rw [hjeq]
      exact put_i64_ref_same m i (-1) hi0 (by omega)
    · rw [put_i64_ref_ne m i j (-1) hj0 hjeq]
      by_cases hcond : i ≤ j ∧ j < i + rem
      · simp only [hcond, show i + 1 ≤ j ∧ j < i + 1 + (rem - 1) by omega, ↓reduceIte]
      · simp only [hcond, show ¬ (i + 1 ≤ j ∧ j < i + 1 + (rem - 1)) by omega, ↓reduceIte]

/-! ## Section 2: Universal Theorems (Theorems 1..20) -/

/-- Theorem 1: Exact specification of `pe-flags-valid?` (`0 <= flags <= 15`) and `flag-set?`
    for all 4 known flag bits (`1, 2, 4, 8`) and unknown bits, plus binary bit reconstruction. -/
theorem pe_flags_valid_iff_and_bits (flags : Int) :
    (pe_checked_pe_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 15) ∧
    (pe_checked_flag_set_p_typed flags 1 = true ↔ Int.fmod flags 2 = 1) ∧
    (pe_checked_flag_set_p_typed flags 2 = true ↔ Int.fmod (Int.fdiv flags 2) 2 = 1) ∧
    (pe_checked_flag_set_p_typed flags 4 = true ↔ Int.fmod (Int.fdiv flags 4) 2 = 1) ∧
    (pe_checked_flag_set_p_typed flags 8 = true ↔ Int.fmod (Int.fdiv flags 8) 2 = 1) ∧
    (∀ bit : Int, bit ≠ 1 → bit ≠ 2 → bit ≠ 4 → bit ≠ 8 →
      pe_checked_flag_set_p_typed flags bit = false) ∧
    (0 ≤ flags → flags ≤ 15 →
      flags = (if pe_checked_flag_set_p_typed flags 1 then 1 else 0) +
              (if pe_checked_flag_set_p_typed flags 2 then 2 else 0) +
              (if pe_checked_flag_set_p_typed flags 4 then 4 else 0) +
              (if pe_checked_flag_set_p_typed flags 8 then 8 else 0)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold pe_checked_pe_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
  · unfold pe_checked_flag_set_p_typed; simp
  · unfold pe_checked_flag_set_p_typed; simp
  · unfold pe_checked_flag_set_p_typed; simp
  · unfold pe_checked_flag_set_p_typed; simp
  · intro bit h1 h2 h4 h8
    unfold pe_checked_flag_set_p_typed
    simp only [h1, h2, h4, h8, ↓reduceDIte]
  · intro h0 h15
    have hcases : flags = 0 ∨ flags = 1 ∨ flags = 2 ∨ flags = 3 ∨
                  flags = 4 ∨ flags = 5 ∨ flags = 6 ∨ flags = 7 ∨
                  flags = 8 ∨ flags = 9 ∨ flags = 10 ∨ flags = 11 ∨
                  flags = 12 ∨ flags = 13 ∨ flags = 14 ∨ flags = 15 := by omega
    rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                       rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide

/-- Theorem 2: Exact iff specification of `pe-has-magic?` (`"MZ"`, `avail >= 64`,
    `e_lfanew` bounds & 4-byte alignment, `"PE\0\0"` signature). -/
theorem pe_has_magic_iff (buf : List Int) (pos end_v : Int) :
    pe_checked_pe_has_magic_p_typed buf pos end_v = true ↔
      (0 ≤ pos ∧ pos ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf ∧
       end_v - pos ≥ 64 ∧
       pe_checked_get_u8_typed buf pos = 77 ∧
       pe_checked_get_u8_typed buf (pos + 1) = 90 ∧
       let lf := pe_checked_get_le32_typed buf (pos + 60)
       64 ≤ lf ∧ lf < 2147483648 ∧ lf ≤ (end_v - pos) - 24 ∧ Int.fmod lf 4 = 0 ∧
       pe_checked_get_u8_typed buf (pos + lf) = 80 ∧
       pe_checked_get_u8_typed buf (pos + lf + 1) = 69 ∧
       pe_checked_get_u8_typed buf (pos + lf + 2) = 0 ∧
       pe_checked_get_u8_typed buf (pos + lf + 3) = 0) := by
  have hlen0 : 0 ≤ aU8VecLenTyped buf := u8Len_nonneg buf
  dsimp only
  let lf := pe_checked_get_le32_typed buf (pos + 60)
  by_cases hpre : 0 ≤ pos ∧ pos ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf ∧
      end_v - pos ≥ 64 ∧ pe_checked_get_u8_typed buf pos = 77 ∧
      pe_checked_get_u8_typed buf (pos + 1) = 90
  · have hstep : pe_checked_pe_has_magic_p_typed buf pos end_v =
        (if _h : lf ≥ 64 then
           if _h : lf < 2147483648 then
             if _h : lf ≤ end_v - pos - 24 then
               if _h : Int.fmod lf 4 = 0 then pe_checked_pe_sig_ok_p_typed buf (pos + lf)
               else false
             else false
           else false
         else false) := by
      unfold pe_checked_pe_has_magic_p_typed pe_checked_check_bounds_typed
      dsimp only
      have hbt : ((((decide (aU8VecLenTyped buf ≥ 0)) && (decide (pos ≥ 0))) &&
                   (decide (pos ≤ end_v))) && (decide (end_v ≤ aU8VecLenTyped buf))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [hbt, Bool.not_true, Bool.false_eq_true, show ¬ (end_v - pos < 64) by omega,
                 hpre.2.2.2.2.1, hpre.2.2.2.2.2, decide_true, ↓reduceDIte]
      rfl
    rw [hstep]
    by_cases hlf : 64 ≤ lf ∧ lf < 2147483648 ∧ lf ≤ end_v - pos - 24 ∧ Int.fmod lf 4 = 0
    · have hs2 : (if _h : lf ≥ 64 then
           if _h : lf < 2147483648 then
             if _h : lf ≤ end_v - pos - 24 then
               if _h : Int.fmod lf 4 = 0 then pe_checked_pe_sig_ok_p_typed buf (pos + lf)
               else false
             else false
           else false
         else false) = pe_checked_pe_sig_ok_p_typed buf (pos + lf) := by
        simp only [show lf ≥ 64 by omega, hlf.2.1, hlf.2.2.1, hlf.2.2.2, ↓reduceDIte]
      rw [hs2]
      have hsig : pe_checked_pe_sig_ok_p_typed buf (pos + lf) = true ↔
          pe_checked_get_u8_typed buf (pos + lf) = 80 ∧
          pe_checked_get_u8_typed buf (pos + lf + 1) = 69 ∧
          pe_checked_get_u8_typed buf (pos + lf + 2) = 0 ∧
          pe_checked_get_u8_typed buf (pos + lf + 3) = 0 := by
        unfold pe_checked_pe_sig_ok_p_typed
        by_cases p0 : pe_checked_get_u8_typed buf (pos + lf) = 80
        · by_cases p1 : pe_checked_get_u8_typed buf (pos + lf + 1) = 69
          · by_cases p2 : pe_checked_get_u8_typed buf (pos + lf + 2) = 0
            · simp only [p0, p1, p2, ↓reduceDIte, decide_eq_true_eq, true_and]
            · simp only [p0, p1, p2, ↓reduceDIte, Bool.false_eq_true, false_and, and_false]
          · simp only [p0, p1, ↓reduceDIte, Bool.false_eq_true, false_and, and_false]
        · simp only [p0, ↓reduceDIte, Bool.false_eq_true, false_and]
      rw [hsig]
      exact ⟨fun hs => ⟨hpre.1, hpre.2.1, hpre.2.2.1, hpre.2.2.2.1, hpre.2.2.2.2.1,
                         hpre.2.2.2.2.2, hlf.1, hlf.2.1, hlf.2.2.1, hlf.2.2.2,
                         hs.1, hs.2.1, hs.2.2.1, hs.2.2.2⟩,
             fun h => ⟨h.2.2.2.2.2.2.2.2.2.2.1, h.2.2.2.2.2.2.2.2.2.2.2.1,
                       h.2.2.2.2.2.2.2.2.2.2.2.2.1, h.2.2.2.2.2.2.2.2.2.2.2.2.2⟩⟩
    · have hf2 : (if _h : lf ≥ 64 then
           if _h : lf < 2147483648 then
             if _h : lf ≤ end_v - pos - 24 then
               if _h : Int.fmod lf 4 = 0 then pe_checked_pe_sig_ok_p_typed buf (pos + lf)
               else false
             else false
           else false
         else false) = false := by
        by_cases c1 : lf ≥ 64
        · by_cases c2 : lf < 2147483648
          · by_cases c3 : lf ≤ end_v - pos - 24
            · have c4 : Int.fmod lf 4 ≠ 0 := fun h4 => hlf ⟨by omega, c2, c3, h4⟩
              simp only [c1, c2, c3, c4, ↓reduceDIte]
            · simp only [c1, c2, c3, ↓reduceDIte]
          · simp only [c1, c2, ↓reduceDIte]
        · simp only [c1, ↓reduceDIte]
      rw [hf2]
      exact ⟨fun h => (by cases h), fun h => absurd ⟨h.2.2.2.2.2.2.1, h.2.2.2.2.2.2.2.1,
        h.2.2.2.2.2.2.2.2.1, h.2.2.2.2.2.2.2.2.2.1⟩ hlf⟩
  · have hfalse : pe_checked_pe_has_magic_p_typed buf pos end_v = false := by
      unfold pe_checked_pe_has_magic_p_typed pe_checked_check_bounds_typed
      dsimp only
      by_cases hb : 0 ≤ pos ∧ pos ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf
      · have hbt : ((((decide (aU8VecLenTyped buf ≥ 0)) && (decide (pos ≥ 0))) &&
                     (decide (pos ≤ end_v))) && (decide (end_v ≤ aU8VecLenTyped buf))) = true := by
          simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
        simp only [hbt, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        by_cases hav : end_v - pos < 64
        · simp only [hav, ↓reduceDIte]
        · simp only [hav, ↓reduceDIte]
          by_cases hm : pe_checked_get_u8_typed buf pos = 77
          · have hz : pe_checked_get_u8_typed buf (pos + 1) ≠ 90 :=
              fun hz => hpre ⟨hb.1, hb.2.1, hb.2.2, by omega, hm, hz⟩
            simp only [hm, decide_true, Bool.not_true, Bool.false_eq_true, hz, decide_false,
                       Bool.not_false, ↓reduceDIte]
          · simp only [hm, decide_false, Bool.not_false, ↓reduceDIte]
      · have hbf : ((((decide (aU8VecLenTyped buf ≥ 0)) && (decide (pos ≥ 0))) &&
                     (decide (pos ≤ end_v))) && (decide (end_v ≤ aU8VecLenTyped buf))) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hbf, Bool.not_false, ↓reduceDIte]
    rw [hfalse]
    exact ⟨fun h => (by cases h),
           fun h => absurd ⟨h.1, h.2.1, h.2.2.1, h.2.2.2.1, h.2.2.2.2.1, h.2.2.2.2.2.1⟩ hpre⟩

/-- Theorem 3: Exact specification of `pe-meta-new` (10 slots initialized to `-1`)
    and `pe-meta-rc` (`-1` if `< 10` slots, else `meta[0]`). -/
theorem pe_meta_new_and_rc_spec (m : List Int) :
    aI64VecLenTyped pe_checked_pe_meta_new_typed = 10 ∧
    (∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped pe_checked_pe_meta_new_typed j = -1) ∧
    pe_checked_pe_meta_rc_typed m =
      if aI64VecLenTyped m < 10 then -1 else aI64VecRefTyped m 0 := by
  refine ⟨rfl, ?_, ?_⟩
  · intro j hj0 hj1
    have hj_cases : j = 0 ∨ j = 1 ∨ j = 2 ∨ j = 3 ∨ j = 4 ∨
                    j = 5 ∨ j = 6 ∨ j = 7 ∨ j = 8 ∨ j = 9 := by omega
    rcases hj_cases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> rfl
  · unfold pe_checked_pe_meta_rc_typed pe_checked_get_i64_typed
    split
    · rfl
    · rename_i hge
      have hc : ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped m))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [hc, ↓reduceDIte]

/-- Theorem 4: Universal inductive proof that `clear-short-meta` preserves length and clears
    ALL slots `0..len(m)-1` to `-1`, and that `pe-validate-into` on any `< 10`-slot metadata
    buffer clears all slots to `-1` and yields `pe-meta-rc = -1`. -/
theorem pe_clear_short_meta_clears_all_slots (buf : List Int) (pos end_v flags max_secs max_img : Int)
    (m : List Int) :
    aI64VecLenTyped (pe_checked_clear_short_meta_typed m) = aI64VecLenTyped m ∧
    (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped m →
      aI64VecRefTyped (pe_checked_clear_short_meta_typed m) j = -1) ∧
    (aI64VecLenTyped m < 10 →
      let r := pe_checked_pe_validate_into_typed buf pos end_v flags max_secs max_img m
      r = pe_checked_clear_short_meta_typed m ∧
      aI64VecLenTyped r = aI64VecLenTyped m ∧
      (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped m → aI64VecRefTyped r j = -1) ∧
      pe_checked_pe_meta_rc_typed r = -1) := by
  have hlen_nonneg : 0 ≤ aI64VecLenTyped m := i64Len_nonneg m
  have hclr : aI64VecLenTyped (pe_checked_clear_short_meta_typed m) = aI64VecLenTyped m ∧
      ∀ j : Int, 0 ≤ j → j < aI64VecLenTyped m →
        aI64VecRefTyped (pe_checked_clear_short_meta_typed m) j = -1 := by
    unfold pe_checked_clear_short_meta_typed
    dsimp only
    split
    · rename_i hle
      exact ⟨rfl, fun j hj0 hj1 => by omega⟩
    · rename_i hgt
      have hsp := clear_short_meta_loop_spec_full m 0 (aI64VecLenTyped m) hlen_nonneg (by omega)
      refine ⟨hsp.1, fun j hj0 hj1 => ?_⟩
      rw [hsp.2 j hj0 hj1]
      have hc : (0 : Int) ≤ j ∧ j < 0 + aI64VecLenTyped m := by omega
      simp only [hc, and_self, ↓reduceIte]
  refine ⟨hclr.1, hclr.2, ?_⟩
  intro hlt
  have hval : pe_checked_pe_validate_into_typed buf pos end_v flags max_secs max_img m =
      pe_checked_clear_short_meta_typed m := by
    unfold pe_checked_pe_validate_into_typed
    simp only [hlt, ↓reduceDIte]
  refine ⟨hval, by rw [hval, hclr.1], fun j hj0 hj1 => by rw [hval]; exact hclr.2 j hj0 hj1, ?_⟩
  rw [hval]
  unfold pe_checked_pe_meta_rc_typed
  rw [hclr.1]
  simp only [hlt, ↓reduceDIte]

/-- Theorem 5: Universal proof that `meta-fail` preserves length, writes `rc` to slot `0`,
    clears slots `1..9` to `-1`, preserves slots `>= 10`, and yields `pe-meta-rc = rc`
    whenever `len(m) >= 10`. -/
theorem pe_meta_fail_clears_slots_1_to_9 (m : List Int) (rc : Int) (hm : aI64VecLenTyped m ≥ 10) :
    let r := pe_checked_meta_fail_typed m rc
    aI64VecLenTyped r = aI64VecLenTyped m ∧
    aI64VecRefTyped r 0 = rc ∧
    (∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped r j = -1) ∧
    (∀ j : Int, 10 ≤ j → j < aI64VecLenTyped m → aI64VecRefTyped r j = aI64VecRefTyped m j) ∧
    pe_checked_pe_meta_rc_typed r = rc := by
  have hnotlt : ¬ (aI64VecLenTyped m < 10) := by omega
  have hlen : aI64VecLenTyped (pe_checked_meta_fail_typed m rc) = aI64VecLenTyped m := by
    unfold pe_checked_meta_fail_typed pe_checked_meta_write_typed
    simp only [hnotlt, ↓reduceDIte]
    repeat rw [put_i64_len]
  have h0 : aI64VecRefTyped (pe_checked_meta_fail_typed m rc) 0 = rc := by
    unfold pe_checked_meta_fail_typed pe_checked_meta_write_typed
    simp only [hnotlt, ↓reduceDIte]
    repeat (rw [put_i64_ref_ne _ _ 0 _ (by omega) (by omega)])
    exact put_i64_ref_same m 0 rc (by omega) (by omega)
  have h19 : ∀ j : Int, 1 ≤ j → j < 10 →
      aI64VecRefTyped (pe_checked_meta_fail_typed m rc) j = -1 := by
    intro j hj1 hj9
    unfold pe_checked_meta_fail_typed pe_checked_meta_write_typed
    simp only [hnotlt, ↓reduceDIte]
    have hcases : j = 1 ∨ j = 2 ∨ j = 3 ∨ j = 4 ∨ j = 5 ∨ j = 6 ∨ j = 7 ∨ j = 8 ∨ j = 9 := by omega
    rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
    · repeat (rw [put_i64_ref_ne _ _ 1 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 1 (-1) (by omega) (by simp only [put_i64_len]; omega)
    · repeat (rw [put_i64_ref_ne _ _ 2 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 2 (-1) (by omega) (by simp only [put_i64_len]; omega)
    · repeat (rw [put_i64_ref_ne _ _ 3 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 3 (-1) (by omega) (by simp only [put_i64_len]; omega)
    · repeat (rw [put_i64_ref_ne _ _ 4 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 4 (-1) (by omega) (by simp only [put_i64_len]; omega)
    · repeat (rw [put_i64_ref_ne _ _ 5 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 5 (-1) (by omega) (by simp only [put_i64_len]; omega)
    · repeat (rw [put_i64_ref_ne _ _ 6 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 6 (-1) (by omega) (by simp only [put_i64_len]; omega)
    · repeat (rw [put_i64_ref_ne _ _ 7 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 7 (-1) (by omega) (by simp only [put_i64_len]; omega)
    · repeat (rw [put_i64_ref_ne _ _ 8 _ (by omega) (by omega)])
      exact put_i64_ref_same _ 8 (-1) (by omega) (by simp only [put_i64_len]; omega)
    · exact put_i64_ref_same _ 9 (-1) (by omega) (by simp only [put_i64_len]; omega)
  have hge10 : ∀ j : Int, 10 ≤ j → j < aI64VecLenTyped m →
      aI64VecRefTyped (pe_checked_meta_fail_typed m rc) j = aI64VecRefTyped m j := by
    intro j hj10 _
    unfold pe_checked_meta_fail_typed pe_checked_meta_write_typed
    simp only [hnotlt, ↓reduceDIte]
    repeat (rw [put_i64_ref_ne _ _ j _ (by omega) (by omega)])
  have hrc : pe_checked_pe_meta_rc_typed (pe_checked_meta_fail_typed m rc) = rc := by
    rw [(pe_meta_new_and_rc_spec _).2.2, hlen]
    simp only [hnotlt, ↓reduceIte, h0]
  exact ⟨hlen, h0, h19, hge10, hrc⟩

/-- Theorem 6: Universal `-1` bad-args rejection covering every argument and cap check
    (`pos`, `end`, `flags`, `max-sections`, `max-image-bytes`) for both `-into` and `pe-validate`. -/
theorem pe_validate_bad_args_neg1 (buf : List Int) (pos end_v flags max_secs max_img : Int)
    (m : List Int) (hm : aI64VecLenTyped m ≥ 10)
    (hbad : ¬ (0 ≤ pos ∧ pos ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf) ∨
            ¬ (0 ≤ flags ∧ flags ≤ 15) ∨
            max_secs < 1 ∨ max_secs > 96 ∨ max_img < 4096) :
    pe_checked_pe_validate_into_typed buf pos end_v flags max_secs max_img m =
      pe_checked_meta_fail_typed m (-1) ∧
    pe_checked_pe_validate_typed buf pos end_v flags max_secs max_img = -1 := by
  have hcond :
      (if _h : (!(pe_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v)) then true
       else (if _h : (!(pe_checked_pe_flags_valid_p_typed flags)) then true
             else (if _h : max_secs < 1 then true
                   else (if _h : max_secs > 96 then true
                         else (decide (max_img < 4096)))))) = true := by
    unfold pe_checked_check_bounds_typed pe_checked_pe_flags_valid_p_typed
    have hlen0 : 0 ≤ aU8VecLenTyped buf := u8Len_nonneg buf
    rcases hbad with h1 | h2 | h3 | h4 | h5
    · have hb : ((((decide (aU8VecLenTyped buf ≥ 0)) && (decide (pos ≥ 0))) &&
                  (decide (pos ≤ end_v))) && (decide (end_v ≤ aU8VecLenTyped buf))) = false := by
        simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hb, Bool.not_false, ↓reduceDIte]
    · split
      · rfl
      · have hf : ((decide (flags ≥ 0)) && (decide (flags ≤ 15))) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hf, Bool.not_false, ↓reduceDIte]
    · split; · rfl
      split; · rfl
      simp only [h3, ↓reduceDIte]
    · split; · rfl
      split; · rfl
      split; · rfl
      simp only [h4, ↓reduceDIte]
    · split; · rfl
      split; · rfl
      split; · rfl
      split; · rfl
      simp only [decide_eq_true_eq]; exact h5
  have hinto : ∀ m' : List Int, aI64VecLenTyped m' ≥ 10 →
      pe_checked_pe_validate_into_typed buf pos end_v flags max_secs max_img m' =
        pe_checked_meta_fail_typed m' (-1) := by
    intro m' hm'
    unfold pe_checked_pe_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped m' < 10) by omega, ↓reduceDIte, hcond]
  have hnew_len : aI64VecLenTyped pe_checked_pe_meta_new_typed ≥ 10 := by
    rw [(pe_meta_new_and_rc_spec []).1]; omega
  refine ⟨hinto m hm, ?_⟩
  unfold pe_checked_pe_validate_typed
  rw [hinto pe_checked_pe_meta_new_typed hnew_len]
  exact (pe_meta_fail_clears_slots_1_to_9 pe_checked_pe_meta_new_typed (-1) hnew_len).2.2.2.2

/-- Theorem 7: Universal DOS (`-2`), PE signature (`-3`), and COFF header (`-4`) specification
    for `validate-dos-coff`. -/
theorem pe_validate_dos_sig_coff_errors (buf : List Int) (pos avail max_secs : Int) :
    let lf := pe_checked_get_le32_typed buf (pos + 60)
    let coff_off := pos + lf + 4
    let nsects := pe_checked_get_le16_typed buf (coff_off + 2)
    let opt_sz := pe_checked_get_le16_typed buf (coff_off + 16)
    let after_coff := avail - lf - 24
    let rc := pe_checked_validate_dos_coff_typed buf pos avail max_secs
    (rc = -2 ↔ avail < 64 ∨
               pe_checked_get_u8_typed buf pos ≠ 77 ∨
               pe_checked_get_u8_typed buf (pos + 1) ≠ 90 ∨
               lf < 64 ∨ lf ≥ 2147483648 ∨ lf > avail - 24 ∨ Int.fmod lf 4 ≠ 0) ∧
    (rc = -3 ↔ avail ≥ 64 ∧
               pe_checked_get_u8_typed buf pos = 77 ∧
               pe_checked_get_u8_typed buf (pos + 1) = 90 ∧
               64 ≤ lf ∧ lf < 2147483648 ∧ lf ≤ avail - 24 ∧ Int.fmod lf 4 = 0 ∧
               pe_checked_pe_sig_ok_p_typed buf (pos + lf) = false) ∧
    (rc = -4 ↔ avail ≥ 64 ∧
               pe_checked_get_u8_typed buf pos = 77 ∧
               pe_checked_get_u8_typed buf (pos + 1) = 90 ∧
               64 ≤ lf ∧ lf < 2147483648 ∧ lf ≤ avail - 24 ∧ Int.fmod lf 4 = 0 ∧
               pe_checked_pe_sig_ok_p_typed buf (pos + lf) = true ∧
               (nsects = 0 ∨ nsects > max_secs ∨ opt_sz < 96 ∨ opt_sz + nsects * 40 > after_coff)) ∧
    (rc = 0 ↔ avail ≥ 64 ∧
              pe_checked_get_u8_typed buf pos = 77 ∧
              pe_checked_get_u8_typed buf (pos + 1) = 90 ∧
              64 ≤ lf ∧ lf < 2147483648 ∧ lf ≤ avail - 24 ∧ Int.fmod lf 4 = 0 ∧
              pe_checked_pe_sig_ok_p_typed buf (pos + lf) = true ∧
              nsects ≠ 0 ∧ nsects ≤ max_secs ∧ opt_sz ≥ 96 ∧
              opt_sz + nsects * 40 ≤ after_coff) := by
  dsimp only
  unfold pe_checked_validate_dos_coff_typed
  dsimp only
  generalize pe_checked_get_le32_typed buf (pos + 60) = lf
  generalize pe_checked_get_le16_typed buf (pos + lf + 4 + 2) = nsects
  generalize pe_checked_get_le16_typed buf (pos + lf + 4 + 16) = opt_sz
  by_cases hdos : avail ≥ 64 ∧ pe_checked_get_u8_typed buf pos = 77 ∧
      pe_checked_get_u8_typed buf (pos + 1) = 90 ∧
      64 ≤ lf ∧ lf < 2147483648 ∧ lf ≤ avail - 24 ∧ Int.fmod lf 4 = 0
  · cases hsig : pe_checked_pe_sig_ok_p_typed buf (pos + lf)
    · have hlff : ((((decide (lf < 64)) || (decide (lf ≥ 2147483648))) ||
                    (decide (lf > avail - 24))) || (!(decide (Int.fmod lf 4 = 0)))) = false := by
        simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not,
                   decide_eq_true_eq]; omega
      simp only [show ¬ (avail < 64) by omega, hdos.2.1, hdos.2.2.1, decide_true, Bool.not_true,
                 Bool.false_eq_true, hlff, Bool.not_false, ↓reduceDIte]
      refine ⟨⟨fun h => by omega, fun h => by exfalso; rcases h with h | h | h | h | h | h | h <;> omega⟩,
              ⟨fun _ => ⟨hdos.1, trivial, trivial, hdos.2.2.2.1, hdos.2.2.2.2.1,
                         hdos.2.2.2.2.2.1, hdos.2.2.2.2.2.2, trivial⟩, fun _ => trivial⟩,
              ⟨fun h => by omega, fun h => by cases h.2.2.2.2.2.2.2.1⟩,
              ⟨fun h => by omega, fun h => by cases h.2.2.2.2.2.2.2.1⟩⟩
    · have hlff : ((((decide (lf < 64)) || (decide (lf ≥ 2147483648))) ||
                    (decide (lf > avail - 24))) || (!(decide (Int.fmod lf 4 = 0)))) = false := by
        simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not,
                   decide_eq_true_eq]; omega
      by_cases hcoff : nsects ≠ 0 ∧ nsects ≤ max_secs ∧ opt_sz ≥ 96 ∧
          opt_sz + nsects * 40 ≤ avail - lf - 24
      · have hnf : ((decide (nsects = 0)) || (decide (nsects > max_secs))) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [show ¬ (avail < 64) by omega, hdos.2.1, hdos.2.2.1, decide_true, Bool.not_true,
                   Bool.false_eq_true, hlff, hnf, show ¬ (opt_sz < 96) by omega,
                   show ¬ (opt_sz + nsects * 40 > avail - lf - 24) by omega, ↓reduceDIte]
        refine ⟨⟨fun h => by omega, fun h => by exfalso; rcases h with h | h | h | h | h | h | h <;> omega⟩,
                ⟨fun h => by omega, fun h => by cases h.2.2.2.2.2.2.2⟩,
                ⟨fun h => by omega, fun h => by exfalso; rcases h.2.2.2.2.2.2.2.2 with h | h | h | h <;> omega⟩,
                ⟨fun _ => ⟨hdos.1, trivial, trivial, hdos.2.2.2.1, hdos.2.2.2.2.1,
                           hdos.2.2.2.2.2.1, hdos.2.2.2.2.2.2, trivial, hcoff.1, hcoff.2.1,
                           hcoff.2.2.1, hcoff.2.2.2⟩, fun _ => trivial⟩⟩
      · have hres4 : (if _h : (decide (nsects = 0) || decide (nsects > max_secs)) = true then (-4 : Int)
                      else if _h : opt_sz < 96 then -4
                      else if _h : opt_sz + nsects * 40 > avail - lf - 24 then -4 else 0) = -4 := by
          by_cases c1 : nsects = 0 ∨ nsects > max_secs
          · have hnt : ((decide (nsects = 0)) || (decide (nsects > max_secs))) = true := by
              simp only [Bool.or_eq_true, decide_eq_true_eq]; exact c1
            simp only [hnt, ↓reduceDIte]
          · have hnf : ((decide (nsects = 0)) || (decide (nsects > max_secs))) = false := by
              simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
            simp only [hnf, Bool.false_eq_true, ↓reduceDIte]
            by_cases c2 : opt_sz < 96
            · simp only [c2, ↓reduceDIte]
            · have c3 : opt_sz + nsects * 40 > avail - lf - 24 := by omega
              simp only [c2, c3, ↓reduceDIte]
        simp only [show ¬ (avail < 64) by omega, hdos.2.1, hdos.2.2.1, decide_true, Bool.not_true,
                   Bool.false_eq_true, hlff, ↓reduceDIte, hres4]
        refine ⟨⟨fun h => by omega, fun h => by exfalso; rcases h with h | h | h | h | h | h | h <;> omega⟩,
                ⟨fun h => by omega, fun h => by cases h.2.2.2.2.2.2.2⟩,
                ⟨fun _ => ⟨hdos.1, trivial, trivial, hdos.2.2.2.1, hdos.2.2.2.2.1,
                           hdos.2.2.2.2.2.1, hdos.2.2.2.2.2.2, trivial, by omega⟩, fun _ => trivial⟩,
                ⟨fun h => by omega, fun h => by omega⟩⟩
  · have hres2 :
        (if _h : avail < 64 then (-2 : Int)
         else if _h : (if _h : (!decide (pe_checked_get_u8_typed buf pos = 77)) = true then true
                       else !decide (pe_checked_get_u8_typed buf (pos + 1) = 90)) = true then -2
         else if _h : (decide (lf < 64) || decide (lf ≥ 2147483648) ||
                       decide (lf > avail - 24) || !decide (Int.fmod lf 4 = 0)) = true then -2
         else if _h : (!pe_checked_pe_sig_ok_p_typed buf (pos + lf)) = true then -3
         else if _h : (decide (nsects = 0) || decide (nsects > max_secs)) = true then -4
         else if _h : opt_sz < 96 then -4
         else if _h : opt_sz + nsects * 40 > avail - lf - 24 then -4 else 0) = -2 := by
      by_cases c1 : avail < 64
      · simp only [c1, ↓reduceDIte]
      · simp only [c1, ↓reduceDIte]
        by_cases cm : pe_checked_get_u8_typed buf pos = 77
        · by_cases cz : pe_checked_get_u8_typed buf (pos + 1) = 90
          · have hlft : ((((decide (lf < 64)) || (decide (lf ≥ 2147483648))) ||
                          (decide (lf > avail - 24))) || (!(decide (Int.fmod lf 4 = 0)))) = true := by
              simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq,
                         decide_eq_false_iff_not]; omega
            simp only [cm, cz, decide_true, Bool.not_true, Bool.false_eq_true, hlft, ↓reduceDIte]
          · simp only [cm, decide_true, Bool.not_true, Bool.false_eq_true, cz, decide_false,
                       Bool.not_false, ↓reduceDIte]
        · simp only [cm, decide_false, Bool.not_false, ↓reduceDIte]
    rw [hres2]
    refine ⟨⟨fun _ => by omega, fun _ => rfl⟩,
            ⟨fun h => by omega, fun h => by omega⟩,
            ⟨fun h => by omega, fun h => by omega⟩,
            ⟨fun h => by omega, fun h => by omega⟩⟩

/-- Theorem 8: Exact characterization of `pow2-u32?` (`x = 2^k` for `0 <= k <= 31`) and
    `aligned?` (`align > 0` and `x mod align = 0`). -/
theorem pe_pow2_u32_and_aligned_spec (x align : Int) :
    (pe_checked_pow2_u32_p_typed x = true ↔ ∃ k : Nat, k ≤ 31 ∧ x = (2 : Int) ^ k) ∧
    (pe_checked_aligned_p_typed x align = true ↔ align > 0 ∧ Int.fmod x align = 0) := by
  constructor
  · unfold pe_checked_pow2_u32_p_typed
    constructor
    · intro h
      split at h
      · rename_i hd
        rcases hd with (((((((((((((((((((((((((((((((rfl | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl) | rfl)
        · exact ⟨0, by omega, rfl⟩
        · exact ⟨1, by omega, rfl⟩
        · exact ⟨2, by omega, rfl⟩
        · exact ⟨3, by omega, rfl⟩
        · exact ⟨4, by omega, rfl⟩
        · exact ⟨5, by omega, rfl⟩
        · exact ⟨6, by omega, rfl⟩
        · exact ⟨7, by omega, rfl⟩
        · exact ⟨8, by omega, rfl⟩
        · exact ⟨9, by omega, rfl⟩
        · exact ⟨10, by omega, rfl⟩
        · exact ⟨11, by omega, rfl⟩
        · exact ⟨12, by omega, rfl⟩
        · exact ⟨13, by omega, rfl⟩
        · exact ⟨14, by omega, rfl⟩
        · exact ⟨15, by omega, rfl⟩
        · exact ⟨16, by omega, rfl⟩
        · exact ⟨17, by omega, rfl⟩
        · exact ⟨18, by omega, rfl⟩
        · exact ⟨19, by omega, rfl⟩
        · exact ⟨20, by omega, rfl⟩
        · exact ⟨21, by omega, rfl⟩
        · exact ⟨22, by omega, rfl⟩
        · exact ⟨23, by omega, rfl⟩
        · exact ⟨24, by omega, rfl⟩
        · exact ⟨25, by omega, rfl⟩
        · exact ⟨26, by omega, rfl⟩
        · exact ⟨27, by omega, rfl⟩
        · exact ⟨28, by omega, rfl⟩
        · exact ⟨29, by omega, rfl⟩
        · exact ⟨30, by omega, rfl⟩
        · exact ⟨31, by omega, rfl⟩
      · cases h
    · rintro ⟨k, hk, rfl⟩
      have hkcases : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 ∨ k = 5 ∨ k = 6 ∨ k = 7 ∨
                     k = 8 ∨ k = 9 ∨ k = 10 ∨ k = 11 ∨ k = 12 ∨ k = 13 ∨ k = 14 ∨ k = 15 ∨
                     k = 16 ∨ k = 17 ∨ k = 18 ∨ k = 19 ∨ k = 20 ∨ k = 21 ∨ k = 22 ∨ k = 23 ∨
                     k = 24 ∨ k = 25 ∨ k = 26 ∨ k = 27 ∨ k = 28 ∨ k = 29 ∨ k = 30 ∨ k = 31 := by omega
      rcases hkcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                          rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                          rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                          rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  · unfold pe_checked_aligned_p_typed
    split
    · constructor
      · intro h; cases h
      · intro h; omega
    · simp only [decide_eq_true_eq]
      constructor
      · intro h; exact ⟨by omega, h⟩
      · intro h; exact h.2

/-- Theorem 9: Universal Optional Header validation specification (`-4` on PE32+ `opt_sz < 112`,
    `-5` on every PE32/PE32+ optional-header rule, `0` iff all rules pass). -/
theorem pe_validate_opt_hdr_spec (buf : List Int)
    (opt_off opt_sz hdrs_end avail flags max_img : Int) :
    let magic := pe_checked_get_le16_typed buf opt_off
    let p64 := decide (magic = 523)
    let base_sz := if p64 then (112 : Int) else 96
    let entry_rva := pe_checked_get_le32_typed buf (opt_off + 16)
    let sec_align := pe_checked_get_le32_typed buf (opt_off + 32)
    let file_align := pe_checked_get_le32_typed buf (opt_off + 36)
    let sz_image := pe_checked_get_le32_typed buf (opt_off + 56)
    let sz_hdrs := pe_checked_get_le32_typed buf (opt_off + 60)
    let ndirs := pe_checked_get_le32_typed buf (opt_off + if p64 then 108 else 92)
    let rc := pe_checked_validate_opt_hdr_typed buf opt_off opt_sz hdrs_end avail flags max_img
    (rc = -4 ↔ magic = 523 ∧ opt_sz < 112) ∧
    (rc = 0 ↔
      (magic = 267 ∨ magic = 523) ∧
      (magic = 523 → opt_sz ≥ 112) ∧
      (magic = 267 → pe_checked_flag_set_p_typed flags 1 = false) ∧
      512 ≤ file_align ∧ file_align ≤ 65536 ∧ pe_checked_pow2_u32_p_typed file_align = true ∧
      pe_checked_pow2_u32_p_typed sec_align = true ∧
      (if sec_align < 4096 then sec_align = file_align else sec_align ≥ file_align) ∧
      sz_image ≠ 0 ∧ sz_image ≤ max_img ∧ pe_checked_aligned_p_typed sz_image sec_align = true ∧
      hdrs_end ≤ sz_hdrs ∧ sz_hdrs ≤ sz_image ∧ sz_hdrs ≤ avail ∧
      pe_checked_aligned_p_typed sz_hdrs file_align = true ∧
      (entry_rva > 0 → entry_rva < sz_image) ∧
      ndirs ≤ 16 ∧ opt_sz = base_sz + ndirs * 8) ∧
    (rc = 0 ∨ rc = -4 ∨ rc = -5) := by
  dsimp only
  unfold pe_checked_validate_opt_hdr_typed
  dsimp only
  generalize pe_checked_get_le16_typed buf opt_off = magic
  by_cases hmag : magic ≠ 267 ∧ magic ≠ 523
  · have hm1 : ((!(decide (magic = 267))) && (!(decide (magic = 523)))) = true := by
      simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; exact hmag
    simp only [hm1, ↓reduceDIte]
    refine ⟨⟨fun h => by omega, fun h => by omega⟩,
            ⟨fun h => by omega, fun h => by omega⟩,
            Or.inr (Or.inr trivial)⟩
  · have hmag_ok : magic = 267 ∨ magic = 523 := by omega
    have hm0 : ((!(decide (magic = 267))) && (!(decide (magic = 523)))) = false := by
      simp only [Bool.and_eq_false_iff, Bool.not_eq_false', decide_eq_true_eq]; exact hmag_ok
    simp only [hm0, Bool.false_eq_true, ↓reduceDIte]
    by_cases h4 : magic = 523 ∧ opt_sz < 112
    · have h4t : ((decide (magic = 523)) && (decide (opt_sz < 112))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; exact h4
      simp only [h4t, ↓reduceDIte]
      refine ⟨⟨fun _ => h4, fun _ => trivial⟩,
              ⟨fun h => by omega, fun h => by have := h.2.1 h4.1; omega⟩,
              Or.inr (Or.inl trivial)⟩
    · have h4_ok : magic = 523 → opt_sz ≥ 112 := by omega
      have h4f : ((decide (magic = 523)) && (decide (opt_sz < 112))) = false := by
        simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [h4f, Bool.false_eq_true, ↓reduceDIte]
      by_cases hf1 : magic = 267 ∧ pe_checked_flag_set_p_typed flags 1 = true
      · simp only [hf1.1, hf1.2, ↓reduceDIte]
        refine ⟨⟨fun h => by omega, fun h => by omega⟩,
                ⟨fun h => by omega, fun h => by have := h.2.2.1 trivial; cases this⟩,
                Or.inr (Or.inr trivial)⟩
      · have hf1_ok : magic = 267 → pe_checked_flag_set_p_typed flags 1 = false := by
          intro h267
          cases hb : pe_checked_flag_set_p_typed flags 1
          · rfl
          · exact absurd ⟨h267, hb⟩ hf1
        have hf1f : (if _h : magic = 267 then pe_checked_flag_set_p_typed flags 1 else false) = false := by
          by_cases h267 : magic = 267
          · simp only [h267, ↓reduceDIte, hf1_ok h267]
          · simp only [h267, ↓reduceDIte]
        simp only [hf1f, Bool.false_eq_true, ↓reduceDIte]
        generalize pe_checked_get_le32_typed buf (opt_off + 16) = entry_rva
        generalize pe_checked_get_le32_typed buf (opt_off + 32) = sec_align
        generalize pe_checked_get_le32_typed buf (opt_off + 36) = file_align
        generalize pe_checked_get_le32_typed buf (opt_off + 56) = sz_image
        generalize pe_checked_get_le32_typed buf (opt_off + 60) = sz_hdrs
        have hdit1 : (if _h : decide (magic = 523) = true then (108 : Int) else 92) =
            (if decide (magic = 523) = true then 108 else 92) := by
          cases decide (magic = 523) <;> rfl
        have hdit2 : (if _h : decide (magic = 523) = true then (112 : Int) else 96) =
            (if decide (magic = 523) = true then 112 else 96) := by
          cases decide (magic = 523) <;> rfl
        simp only [hdit1, hdit2]
        generalize pe_checked_get_le32_typed buf (opt_off + if decide (magic = 523) = true then 108 else 92) = ndirs
        generalize (if decide (magic = 523) = true then (112 : Int) else 96) = base_sz
        by_cases hfa : 512 ≤ file_align ∧ file_align ≤ 65536 ∧ pe_checked_pow2_u32_p_typed file_align = true
        . have hfaf : (if _h : file_align < 512 then true
                       else if _h : file_align > 65536 then true
                       else !(pe_checked_pow2_u32_p_typed file_align)) = false := by
            simp only [show Not (file_align < 512) by omega, show Not (file_align > 65536) by omega,
                       hfa.2.2, Bool.not_true, dite_false]
          rw [hfaf]
          simp only [Bool.false_eq_true, dite_false]
          by_cases hsa : pe_checked_pow2_u32_p_typed sec_align = true
          · simp only [hsa, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
            by_cases hrel : if sec_align < 4096 then sec_align = file_align else sec_align ≥ file_align
            · have hrelf : (if _h : sec_align < 4096 then !(decide (sec_align = file_align))
                            else decide (sec_align < file_align)) = false := by
                by_cases hlt : sec_align < 4096
                · simp only [hlt, ↓reduceIte] at hrel
                  simp only [hlt, ↓reduceDIte]
                  simp only [hrel, decide_true, Bool.not_true]
                · simp only [hlt, ↓reduceIte] at hrel; simp only [hlt, ↓reduceDIte, decide_eq_false_iff_not]; omega
              simp only [hrelf, Bool.false_eq_true, ↓reduceDIte]
              by_cases hszi : sz_image ≠ 0 ∧ sz_image ≤ max_img ∧ pe_checked_aligned_p_typed sz_image sec_align = true
              · simp only [show ¬ (sz_image = 0) by omega, show ¬ (sz_image > max_img) by omega,
                           hszi.2.2, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
                by_cases hszh : hdrs_end ≤ sz_hdrs ∧ sz_hdrs ≤ sz_image ∧ sz_hdrs ≤ avail ∧
                                pe_checked_aligned_p_typed sz_hdrs file_align = true
                · simp only [show ¬ (sz_hdrs < hdrs_end) by omega, show ¬ (sz_hdrs > sz_image) by omega,
                             show ¬ (sz_hdrs > avail) by omega, hszh.2.2.2, Bool.not_true,
                             Bool.false_eq_true, ↓reduceDIte]
                  by_cases hent : entry_rva > 0 → entry_rva < sz_image
                  · have hentf : ((decide (entry_rva > 0)) && (decide (entry_rva ≥ sz_image))) = false := by
                      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
                    simp only [hentf, Bool.false_eq_true, ↓reduceDIte]
                    by_cases hnd : ndirs ≤ 16 ∧ opt_sz = base_sz + ndirs * 8
                    · have hndf : ((decide (ndirs > 16)) || (!(decide (opt_sz = base_sz + ndirs * 8)))) = false := by
                        simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not,
                                   decide_eq_true_eq]
                        exact ⟨by omega, hnd.2⟩
                      simp only [hndf, Bool.false_eq_true, ↓reduceDIte]
                      refine ⟨⟨fun h => by omega, fun h => by have := h4_ok h.1; omega⟩,
                              (Iff.intro (fun _ => And.intro hmag_ok (And.intro h4_ok (And.intro hf1_ok
                                (And.intro hfa.1 (And.intro hfa.2.1 (And.intro hfa.2.2 (And.intro trivial
                                (And.intro hrel (And.intro hszi.1 (And.intro hszi.2.1 (And.intro trivial
                                (And.intro hszh.1 (And.intro hszh.2.1 (And.intro hszh.2.2.1 (And.intro trivial
                                (And.intro hent (And.intro hnd.1 hnd.2)))))))))))))))))
                               (fun _ => trivial)),
                              Or.inl trivial⟩
                    · have hndt : ((decide (ndirs > 16)) || (!(decide (opt_sz = base_sz + ndirs * 8)))) = true := by
                        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq,
                                   decide_eq_false_iff_not]
                        by_cases h16 : ndirs > 16
                        · exact Or.inl h16
                        · exact Or.inr (fun heq => hnd ⟨by omega, heq⟩)
                      simp only [hndt, ↓reduceDIte]
                      refine ⟨⟨fun h => by omega, fun h => by have := h4_ok h.1; omega⟩,
                              ⟨fun h => by omega, fun h => False.elim (hnd ⟨h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1,
                                                                h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2⟩)⟩,
                              Or.inr (Or.inr trivial)⟩
                  · have hentt : ((decide (entry_rva > 0)) && (decide (entry_rva ≥ sz_image))) = true := by
                      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
                    simp only [hentt, ↓reduceDIte]
                    refine ⟨⟨fun h => by omega, fun h => by have := h4_ok h.1; omega⟩,
                            ⟨fun h => by omega, fun h => False.elim (hent h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1)⟩,
                            Or.inr (Or.inr trivial)⟩
                · have hszht : (if _h : sz_hdrs < hdrs_end then true
                                else if _h : sz_hdrs > sz_image then true
                                else if _h : sz_hdrs > avail then true
                                else !(pe_checked_aligned_p_typed sz_hdrs file_align)) = true := by
                    by_cases c1 : sz_hdrs < hdrs_end; · simp only [c1, ↓reduceDIte]
                    by_cases c2 : sz_hdrs > sz_image; · simp only [c1, c2, ↓reduceDIte]
                    by_cases c3 : sz_hdrs > avail; · simp only [c1, c2, c3, ↓reduceDIte]
                    simp only [c1, c2, c3, ↓reduceDIte]
                    cases hb : pe_checked_aligned_p_typed sz_hdrs file_align
                    · rfl
                    · exact absurd ⟨by omega, by omega, by omega, hb⟩ hszh
                  simp only [hszht, ↓reduceDIte]
                  refine ⟨⟨fun h => by omega, fun h => by have := h4_ok h.1; omega⟩,
                          ⟨fun h => by omega, fun h => False.elim (hszh ⟨h.2.2.2.2.2.2.2.2.2.2.2.1,
                                                             h.2.2.2.2.2.2.2.2.2.2.2.2.1,
                                                             h.2.2.2.2.2.2.2.2.2.2.2.2.2.1,
                                                             h.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1⟩)⟩,
                          Or.inr (Or.inr trivial)⟩
              · have hszit : (if _h : sz_image = 0 then true
                              else if _h : sz_image > max_img then true
                              else !(pe_checked_aligned_p_typed sz_image sec_align)) = true := by
                  by_cases c1 : sz_image = 0; · simp only [c1, ↓reduceDIte]
                  by_cases c2 : sz_image > max_img; · simp only [c1, c2, ↓reduceDIte]
                  simp only [c1, c2, ↓reduceDIte]
                  cases hb : pe_checked_aligned_p_typed sz_image sec_align
                  · rfl
                  · exact absurd ⟨c1, by omega, hb⟩ hszi
                simp only [hszit, ↓reduceDIte]
                refine ⟨⟨fun h => by omega, fun h => by have := h4_ok h.1; omega⟩,
                        ⟨fun h => by omega, fun h => False.elim (hszi ⟨h.2.2.2.2.2.2.2.2.1,
                                                           h.2.2.2.2.2.2.2.2.2.1,
                                                           h.2.2.2.2.2.2.2.2.2.2.1⟩)⟩,
                        Or.inr (Or.inr trivial)⟩
            · have hrelt : (if _h : sec_align < 4096 then !(decide (sec_align = file_align))
                            else decide (sec_align < file_align)) = true := by
                by_cases hlt : sec_align < 4096
                · simp only [hlt, ↓reduceIte] at hrel
                  simp only [hlt, hrel, decide_false, Bool.not_false, ↓reduceDIte]
                · simp only [hlt, ↓reduceIte] at hrel
                  simp only [hlt, ↓reduceDIte, decide_eq_true_eq]; omega
              simp only [hrelt, ↓reduceDIte]
              refine ⟨⟨fun h => by omega, fun h => by have := h4_ok h.1; omega⟩,
                      ⟨fun h => by omega, fun h => False.elim (hrel h.2.2.2.2.2.2.2.1)⟩,
                      Or.inr (Or.inr trivial)⟩
          · have hsaf : pe_checked_pow2_u32_p_typed sec_align = false := by
              cases hb : pe_checked_pow2_u32_p_typed sec_align
              · rfl
              · exact absurd hb hsa
            simp only [hsaf, Bool.not_false, ↓reduceDIte]
            refine ⟨⟨fun h => by omega, fun h => by have := h4_ok h.1; omega⟩,
                    ⟨fun h => by omega, fun h => by cases h.2.2.2.2.2.2.1⟩,
                    Or.inr (Or.inr trivial)⟩
        · have hfat : (if _h : file_align < 512 then true
                       else if _h : file_align > 65536 then true
                       else !(pe_checked_pow2_u32_p_typed file_align)) = true := by
            by_cases c1 : file_align < 512; · simp only [c1, ↓reduceDIte]
            by_cases c2 : file_align > 65536; · simp only [c1, c2, ↓reduceDIte]
            simp only [c1, c2, ↓reduceDIte]
            cases hb : pe_checked_pow2_u32_p_typed file_align
            · rfl
            · exact absurd ⟨by omega, by omega, hb⟩ hfa
          simp only [hfat, ↓reduceDIte]
          refine ⟨⟨fun h => by omega, fun h => by have := h4_ok h.1; omega⟩,
                  ⟨fun h => by omega, fun h => False.elim (hfa ⟨h.2.2.2.1, h.2.2.2.2.1, h.2.2.2.2.2.1⟩)⟩,
                  Or.inr (Or.inr trivial)⟩

/-- Theorem 10: Universal single-section header validation (`-6` alignment/bounds including
    `SizeOfRawData % FileAlignment == 0` and `PointerToRawData == VirtualAddress` when
    `SectionAlignment < 4096`, `-8` W^X policy under `FLAG-FORBID-WX` including
    `SectionAlignment < 4096`, and monotonic `max_raw_end <= avail`). -/
theorem pe_validate_one_sec_and_wx_spec (buf : List Int)
    (so avail flags sec_align file_align sz_image sz_hdrs max_raw : Int)
    (hmax : 0 ≤ max_raw) :
    let vsz := pe_checked_get_le32_typed buf (so + 8)
    let va := pe_checked_get_le32_typed buf (so + 12)
    let rsz := pe_checked_get_le32_typed buf (so + 16)
    let rptr := pe_checked_get_le32_typed buf (so + 20)
    let chars := pe_checked_get_le32_typed buf (so + 36)
    let vspan := pe_checked_max_i64_typed vsz rsz
    let bounds_ok :=
      sz_hdrs ≤ va ∧ pe_checked_aligned_p_typed va sec_align = true ∧ va < sz_image ∧
      vspan ≤ sz_image - va ∧
      (rsz > 0 → sz_hdrs ≤ rptr ∧ pe_checked_aligned_p_typed rptr file_align = true ∧
                 pe_checked_aligned_p_typed rsz file_align = true ∧
                 (sec_align < 4096 → rptr = va) ∧
                 rptr ≤ avail ∧ rsz ≤ avail - rptr)
    let wx_hit :=
      pe_checked_flag_set_p_typed flags 2 = true ∧
      (sec_align < 4096 ∨
       (Int.fmod (Int.fdiv chars 2147483648) 2 = 1 ∧
        Int.fmod (Int.fdiv chars 536870912) 2 = 1))
    let rc := pe_checked_validate_one_sec_typed buf so avail flags
                sec_align file_align sz_image sz_hdrs max_raw
    (rc = -6 ↔ ¬ bounds_ok) ∧
    (rc = -8 ↔ bounds_ok ∧ wx_hit) ∧
    (bounds_ok ∧ ¬ wx_hit →
      rc = (if rsz > 0 then pe_checked_max_i64_typed max_raw (rptr + rsz) else max_raw) ∧
      max_raw ≤ rc ∧ (max_raw ≤ avail → rc ≤ avail)) := by
  dsimp only
  unfold pe_checked_validate_one_sec_typed
  dsimp only
  generalize pe_checked_get_le32_typed buf (so + 8) = vsz
  generalize pe_checked_get_le32_typed buf (so + 12) = va
  generalize pe_checked_get_le32_typed buf (so + 16) = rsz
  generalize pe_checked_get_le32_typed buf (so + 20) = rptr
  generalize pe_checked_get_le32_typed buf (so + 36) = chars
  generalize pe_checked_max_i64_typed vsz rsz = vspan
  by_cases h1 : sz_hdrs ≤ va ∧ pe_checked_aligned_p_typed va sec_align = true ∧ va < sz_image
  · simp only [show ¬ (va < sz_hdrs) by omega, h1.2.1, Bool.not_true,
               show ¬ (va ≥ sz_image) by omega, decide_false, Bool.false_eq_true, ↓reduceDIte]
    by_cases h2 : vspan ≤ sz_image - va
    · simp only [show ¬ (vspan > sz_image - va) by omega, ↓reduceDIte]
      by_cases h3 : rsz > 0 → sz_hdrs ≤ rptr ∧ pe_checked_aligned_p_typed rptr file_align = true ∧
                              pe_checked_aligned_p_typed rsz file_align = true ∧
                              (sec_align < 4096 → rptr = va) ∧
                              rptr ≤ avail ∧ rsz ≤ avail - rptr
      · have h3f : (if _h : rsz > 0 then
                      if _h : rptr < sz_hdrs then true
                      else if _h : !(pe_checked_aligned_p_typed rptr file_align) then true
                      else if _h : !(pe_checked_aligned_p_typed rsz file_align) then true
                      else if _h : ((decide (sec_align < 4096)) && (!(decide (rptr = va)))) then true
                      else if _h : rptr > avail then true
                      else decide (rsz > avail - rptr)
                    else false) = false := by
          by_cases hpos : rsz > 0
          · have ⟨a, b, br, bsa, c, d⟩ := h3 hpos
            have hbsa : ((decide (sec_align < 4096)) && (!(decide (rptr = va)))) = false := by
              by_cases hsa : sec_align < 4096
              · simp [hsa, bsa hsa]
              · simp [hsa]
            simp only [hpos, show ¬ (rptr < sz_hdrs) by omega, b, br, hbsa, Bool.not_true,
                       show ¬ (rptr > avail) by omega, show ¬ (rsz > avail - rptr) by omega,
                       decide_false, Bool.false_eq_true, ↓reduceDIte]
          · simp only [hpos, ↓reduceDIte]
        simp only [h3f, Bool.false_eq_true, ↓reduceDIte]
        have hbounds : sz_hdrs ≤ va ∧ True ∧
            va < sz_image ∧ vspan ≤ sz_image - va ∧
            (rsz > 0 → sz_hdrs ≤ rptr ∧ pe_checked_aligned_p_typed rptr file_align = true ∧
                       pe_checked_aligned_p_typed rsz file_align = true ∧
                       (sec_align < 4096 → rptr = va) ∧
                       rptr ≤ avail ∧ rsz ≤ avail - rptr) :=
          ⟨h1.1, trivial, h1.2.2, h2, h3⟩
        by_cases hwx : pe_checked_flag_set_p_typed flags 2 = true ∧
            (sec_align < 4096 ∨
             (Int.fmod (Int.fdiv chars 2147483648) 2 = 1 ∧
              Int.fmod (Int.fdiv chars 536870912) 2 = 1))
        · have hwxt : ((pe_checked_flag_set_p_typed flags 2) &&
                       ((decide (sec_align < 4096)) ||
                        ((decide (Int.fmod (Int.fdiv chars 2147483648) 2 = 1)) &&
                         (decide (Int.fmod (Int.fdiv chars 536870912) 2 = 1))))) = true := by
            simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]; exact hwx
          simp only [hwxt, ↓reduceDIte]
          refine ⟨⟨fun h => by omega, fun h => absurd hbounds h⟩,
                  ⟨fun _ => ⟨hbounds, hwx⟩, fun _ => trivial⟩,
                  fun h => absurd hwx h.2⟩
        · have hwxf : ((pe_checked_flag_set_p_typed flags 2) &&
                       ((decide (sec_align < 4096)) ||
                        ((decide (Int.fmod (Int.fdiv chars 2147483648) 2 = 1)) &&
                         (decide (Int.fmod (Int.fdiv chars 536870912) 2 = 1))))) = false := by
            cases hwf : pe_checked_flag_set_p_typed flags 2
            · simp
            · by_cases hsa : sec_align < 4096
              · exact absurd ⟨hwf, Or.inl hsa⟩ hwx
              · by_cases hw1 : Int.fmod (Int.fdiv chars 2147483648) 2 = 1
                · by_cases hw2 : Int.fmod (Int.fdiv chars 536870912) 2 = 1
                  · exact absurd ⟨hwf, Or.inr ⟨hw1, hw2⟩⟩ hwx
                  · simp [hsa, hw1, hw2]
                · simp [hsa, hw1]
          simp only [hwxf, Bool.false_eq_true, ↓reduceDIte]
          have hres :
              max_raw ≤ (if _h : rsz > 0 then pe_checked_max_i64_typed max_raw (rptr + rsz) else max_raw) ∧
              (max_raw ≤ avail →
                (if _h : rsz > 0 then pe_checked_max_i64_typed max_raw (rptr + rsz) else max_raw) ≤ avail) := by
            by_cases hpos : rsz > 0
            · have ⟨_, _, _, _, _, hd⟩ := h3 hpos
              simp only [hpos, ↓reduceDIte]
              unfold pe_checked_max_i64_typed
              split
              · exact ⟨by omega, fun h => by omega⟩
              · exact ⟨by omega, fun h => by omega⟩
            · simp only [hpos, ↓reduceDIte]
              exact ⟨by omega, fun h => h⟩
          have hrc_ge : max_raw ≤ (if _h : rsz > 0 then pe_checked_max_i64_typed max_raw (rptr + rsz) else max_raw) := hres.1
          refine ⟨⟨fun h => by omega, fun h => absurd hbounds h⟩,
                  ⟨fun h => by omega, fun h => absurd h.2 hwx⟩,
                  fun _ => ⟨by by_cases hp : rsz > 0 <;> simp [hp], hres.1, hres.2⟩⟩
      · have h3t : (if _h : rsz > 0 then
                      if _h : rptr < sz_hdrs then true
                      else if _h : !(pe_checked_aligned_p_typed rptr file_align) then true
                      else if _h : !(pe_checked_aligned_p_typed rsz file_align) then true
                      else if _h : ((decide (sec_align < 4096)) && (!(decide (rptr = va)))) then true
                      else if _h : rptr > avail then true
                      else decide (rsz > avail - rptr)
                    else false) = true := by
          by_cases hpos : rsz > 0
          · simp only [hpos, ↓reduceDIte]
            by_cases c1 : rptr < sz_hdrs; · simp only [c1, ↓reduceDIte]
            by_cases c2 : pe_checked_aligned_p_typed rptr file_align = true
            · simp only [c1, c2, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
              by_cases c2r : pe_checked_aligned_p_typed rsz file_align = true
              · simp only [c2r, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
                by_cases c2s : sec_align < 4096 ∧ rptr ≠ va
                · have hc2st : ((decide (sec_align < 4096)) && (!(decide (rptr = va)))) = true := by
                    simp [c2s.1, c2s.2]
                  simp only [hc2st, ↓reduceDIte]
                · have hc2sf : ((decide (sec_align < 4096)) && (!(decide (rptr = va)))) = false := by
                    by_cases hsa : sec_align < 4096
                    · by_cases heq : rptr = va
                      · simp [hsa, heq]
                      · exact absurd ⟨hsa, heq⟩ c2s
                    · simp [hsa]
                  simp only [hc2sf, Bool.false_eq_true, ↓reduceDIte]
                  by_cases c3 : rptr > avail; · simp only [c3, ↓reduceDIte]
                  simp only [c3, ↓reduceDIte, decide_eq_true_eq]
                  by_cases c4 : rsz > avail - rptr
                  · exact c4
                  · exfalso
                    refine h3 (fun _ => ⟨by omega, c2, c2r, ?_, by omega, by omega⟩)
                    intro hsa
                    by_cases heq : rptr = va
                    · exact heq
                    · exact absurd ⟨hsa, heq⟩ c2s
              · have c2rf : pe_checked_aligned_p_typed rsz file_align = false := by
                  cases hb : pe_checked_aligned_p_typed rsz file_align
                  · rfl
                  · exact absurd hb c2r
                simp only [c2rf, Bool.not_false, ↓reduceDIte]
            · have c2f : pe_checked_aligned_p_typed rptr file_align = false := by
                cases hb : pe_checked_aligned_p_typed rptr file_align
                · rfl
                · exact absurd hb c2
              simp only [c1, c2f, Bool.not_false, ↓reduceDIte]
          · exfalso; exact h3 (fun hp => absurd hp hpos)
        simp only [h3t, ↓reduceDIte]
        refine ⟨⟨fun _ h => h3 h.2.2.2.2, fun _ => trivial⟩,
                ⟨fun h => by omega, fun h => False.elim (h3 h.1.2.2.2.2)⟩,
                fun h => absurd h.1.2.2.2.2 h3⟩
    · simp only [show vspan > sz_image - va by omega, ↓reduceDIte]
      refine ⟨⟨fun _ h => h2 h.2.2.2.1, fun _ => trivial⟩,
              ⟨fun h => by omega, fun h => False.elim (h2 h.1.2.2.2.1)⟩,
              fun h => absurd h.1.2.2.2.1 h2⟩
  · have h1t : (if _h : va < sz_hdrs then true
                else if _h : !(pe_checked_aligned_p_typed va sec_align) then true
                else decide (va ≥ sz_image)) = true := by
      by_cases c1 : va < sz_hdrs; · simp only [c1, ↓reduceDIte]
      by_cases c2 : pe_checked_aligned_p_typed va sec_align = true
      · simp only [c1, c2, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, decide_eq_true_eq]
        by_cases c3 : va ≥ sz_image
        · exact c3
        · exfalso; exact h1 ⟨by omega, c2, by omega⟩
      · have c2f : pe_checked_aligned_p_typed va sec_align = false := by
          cases hb : pe_checked_aligned_p_typed va sec_align
          · rfl
          · exact absurd hb c2
        simp only [c1, c2f, Bool.not_false, ↓reduceDIte]
    simp only [h1t, ↓reduceDIte]
    refine ⟨⟨fun _ h => h1 ⟨h.1, h.2.1, h.2.2.1⟩, fun _ => trivial⟩,
            ⟨fun h => by omega, fun h => False.elim (h1 ⟨h.1.1, h.1.2.1, h.1.2.2.1⟩)⟩,
            fun h => absurd ⟨h.1.1, h.1.2.1, h.1.2.2.1⟩ h1⟩

private theorem scan_secs_loop_sound_aux (buf : List Int)
    (sec_off i nsects avail flags sec_align file_align sz_image sz_hdrs max_raw rem : Int)
    (hrem : rem ≥ 0) (hmax0 : 0 ≤ max_raw) (hmax1 : max_raw ≤ avail) (hrem_ge : nsects - i ≤ rem) :
    let rc := pe_checked_scan_secs_loop_typed buf sec_off i nsects avail flags
                sec_align file_align sz_image sz_hdrs max_raw rem hrem
    (rc ≥ 0 → max_raw ≤ rc ∧ rc ≤ avail ∧
      ∀ k : Int, i ≤ k → k < nsects →
        ∃ m : Int, 0 ≤ m ∧ m ≤ avail ∧
          pe_checked_validate_one_sec_typed buf (sec_off + k * 40) avail flags
            sec_align file_align sz_image sz_hdrs m ≥ 0) ∧
    (rc < 0 → rc = -6 ∨ rc = -8) := by
  fun_induction pe_checked_scan_secs_loop_typed buf sec_off i nsects avail flags
      sec_align file_align sz_image sz_hdrs max_raw rem hrem with
  | case1 i max_raw rem hrem hge =>
    exact ⟨fun _ => ⟨by omega, hmax1, fun k hk1 hk2 => by omega⟩, fun h => by omega⟩
  | case2 i max_raw rem hrem hlt hle =>
    omega
  | case3 i max_raw rem hrem hlt hgt rc hrc_neg =>
    have hsp := pe_validate_one_sec_and_wx_spec buf (sec_off + i * 40) avail flags
      sec_align file_align sz_image sz_hdrs max_raw hmax0
    dsimp only at hsp
    have hrc68 : rc = -6 ∨ rc = -8 := by
      by_cases hb : sz_hdrs ≤ pe_checked_get_le32_typed buf (sec_off + i * 40 + 12) ∧
          pe_checked_aligned_p_typed (pe_checked_get_le32_typed buf (sec_off + i * 40 + 12)) sec_align = true ∧
          pe_checked_get_le32_typed buf (sec_off + i * 40 + 12) < sz_image ∧
          pe_checked_max_i64_typed (pe_checked_get_le32_typed buf (sec_off + i * 40 + 8))
            (pe_checked_get_le32_typed buf (sec_off + i * 40 + 16)) ≤
            sz_image - pe_checked_get_le32_typed buf (sec_off + i * 40 + 12) ∧
          (pe_checked_get_le32_typed buf (sec_off + i * 40 + 16) > 0 →
            sz_hdrs ≤ pe_checked_get_le32_typed buf (sec_off + i * 40 + 20) ∧
            pe_checked_aligned_p_typed (pe_checked_get_le32_typed buf (sec_off + i * 40 + 20)) file_align = true ∧
            pe_checked_aligned_p_typed (pe_checked_get_le32_typed buf (sec_off + i * 40 + 16)) file_align = true ∧
            (sec_align < 4096 → pe_checked_get_le32_typed buf (sec_off + i * 40 + 20) = pe_checked_get_le32_typed buf (sec_off + i * 40 + 12)) ∧
            pe_checked_get_le32_typed buf (sec_off + i * 40 + 20) ≤ avail ∧
            pe_checked_get_le32_typed buf (sec_off + i * 40 + 16) ≤ avail - pe_checked_get_le32_typed buf (sec_off + i * 40 + 20))
      · by_cases hwx : pe_checked_flag_set_p_typed flags 2 = true ∧
            (sec_align < 4096 ∨
             (Int.fmod (Int.fdiv (pe_checked_get_le32_typed buf (sec_off + i * 40 + 36)) 2147483648) 2 = 1 ∧
              Int.fmod (Int.fdiv (pe_checked_get_le32_typed buf (sec_off + i * 40 + 36)) 536870912) 2 = 1))
        · exact Or.inr (hsp.2.1.mpr ⟨hb, hwx⟩)
        · have hok := hsp.2.2 ⟨hb, hwx⟩
          omega
      · exact Or.inl (hsp.1.mpr hb)
    exact ⟨fun h => by omega, fun _ => hrc68⟩
  | case4 i max_raw rem hrem hlt hgt rc hrc_nonneg ih =>
    have hsp := pe_validate_one_sec_and_wx_spec buf (sec_off + i * 40) avail flags
      sec_align file_align sz_image sz_hdrs max_raw hmax0
    dsimp only at hsp
    have hstep_bounds : max_raw ≤ rc ∧ rc ≤ avail := by
      by_cases hb : sz_hdrs ≤ pe_checked_get_le32_typed buf (sec_off + i * 40 + 12) ∧
          pe_checked_aligned_p_typed (pe_checked_get_le32_typed buf (sec_off + i * 40 + 12)) sec_align = true ∧
          pe_checked_get_le32_typed buf (sec_off + i * 40 + 12) < sz_image ∧
          pe_checked_max_i64_typed (pe_checked_get_le32_typed buf (sec_off + i * 40 + 8))
            (pe_checked_get_le32_typed buf (sec_off + i * 40 + 16)) ≤
            sz_image - pe_checked_get_le32_typed buf (sec_off + i * 40 + 12) ∧
          (pe_checked_get_le32_typed buf (sec_off + i * 40 + 16) > 0 →
            sz_hdrs ≤ pe_checked_get_le32_typed buf (sec_off + i * 40 + 20) ∧
            pe_checked_aligned_p_typed (pe_checked_get_le32_typed buf (sec_off + i * 40 + 20)) file_align = true ∧
            pe_checked_aligned_p_typed (pe_checked_get_le32_typed buf (sec_off + i * 40 + 16)) file_align = true ∧
            (sec_align < 4096 → pe_checked_get_le32_typed buf (sec_off + i * 40 + 20) = pe_checked_get_le32_typed buf (sec_off + i * 40 + 12)) ∧
            pe_checked_get_le32_typed buf (sec_off + i * 40 + 20) ≤ avail ∧
            pe_checked_get_le32_typed buf (sec_off + i * 40 + 16) ≤ avail - pe_checked_get_le32_typed buf (sec_off + i * 40 + 20))
      · by_cases hwx : pe_checked_flag_set_p_typed flags 2 = true ∧
            (sec_align < 4096 ∨
             (Int.fmod (Int.fdiv (pe_checked_get_le32_typed buf (sec_off + i * 40 + 36)) 2147483648) 2 = 1 ∧
              Int.fmod (Int.fdiv (pe_checked_get_le32_typed buf (sec_off + i * 40 + 36)) 536870912) 2 = 1))
        · have := hsp.2.1.mpr ⟨hb, hwx⟩; omega
        · have hok := hsp.2.2 ⟨hb, hwx⟩; exact ⟨hok.2.1, hok.2.2 hmax1⟩
      · have := hsp.1.mpr hb; omega
    have hih := ih (by omega) hstep_bounds.2 (by omega)
    refine ⟨fun hge => ?_, hih.2⟩
    have ⟨hlo, hhi, hall⟩ := hih.1 hge
    refine ⟨by omega, hhi, fun k hk1 hk2 => ?_⟩
    by_cases hki : k = i
    · subst hki; exact ⟨max_raw, hmax0, hmax1, by omega⟩
    · exact hall k (by omega) hk2

/-- Theorem 11: Universal inductive soundness of `scan-secs`: when `rc >= 0`, `sz_hdrs <= rc <= avail`
    and every section `0 <= k < nsects` passes bounds/alignment and W^X checks; when `rc < 0`,
    `rc = -6` or `rc = -8`. -/
theorem pe_scan_secs_loop_sound (buf : List Int)
    (sec_off nsects avail flags sec_align file_align sz_image sz_hdrs : Int)
    (hsz0 : 0 ≤ sz_hdrs) (hsz1 : sz_hdrs ≤ avail) :
    let rc := pe_checked_scan_secs_typed buf sec_off nsects avail flags
                sec_align file_align sz_image sz_hdrs
    (rc ≥ 0 → sz_hdrs ≤ rc ∧ rc ≤ avail ∧
      ∀ k : Int, 0 ≤ k → k < nsects →
        ∃ m : Int, 0 ≤ m ∧ m ≤ avail ∧
          pe_checked_validate_one_sec_typed buf (sec_off + k * 40) avail flags
            sec_align file_align sz_image sz_hdrs m ≥ 0) ∧
    (rc < 0 → rc = -6 ∨ rc = -8) := by
  dsimp only
  unfold pe_checked_scan_secs_typed
  by_cases hn : nsects ≤ 0
  · simp only [hn, ↓reduceDIte]
    exact ⟨fun _ => ⟨by omega, hsz1, fun k hk0 hk1 => by omega⟩, fun h => by omega⟩
  · simp only [hn, ↓reduceDIte]
    exact scan_secs_loop_sound_aux buf sec_off 0 nsects avail flags
      sec_align file_align sz_image sz_hdrs sz_hdrs nsects (by omega) hsz0 hsz1 (by omega)

private theorem overlap_inner_loop_sound (buf : List Int) (sec_off si j nsects rem : Int)
    (hrem : rem ≥ 0) (hrem_ge : nsects - j ≤ rem) :
    let rc := pe_checked_overlap_inner_loop_typed buf sec_off si j nsects rem hrem
    (rc = 0 ↔ ∀ k : Int, j ≤ k → k < nsects →
      pe_checked_secs_overlap_p_typed buf si (sec_off + k * 40) = false) ∧
    (rc = -10 ↔ ∃ k : Int, j ≤ k ∧ k < nsects ∧
      pe_checked_secs_overlap_p_typed buf si (sec_off + k * 40) = true) ∧
    (rc = 0 ∨ rc = -10) := by
  fun_induction pe_checked_overlap_inner_loop_typed buf sec_off si j nsects rem hrem with
  | case1 j rem hrem hge =>
    exact ⟨⟨fun _ k hk1 hk2 => by omega, fun _ => rfl⟩,
           ⟨fun h => by omega, fun ⟨k, hk1, hk2, _⟩ => by omega⟩,
           Or.inl rfl⟩
  | case2 j rem hrem hlt hle =>
    omega
  | case3 j rem hrem hlt hgt hov =>
    refine ⟨⟨fun h => by omega, fun hall => by have := hall j (by omega) (by omega); rw [hov] at this; cases this⟩,
            ⟨fun _ => ⟨j, by omega, by omega, hov⟩, fun _ => rfl⟩,
            Or.inr rfl⟩
  | case4 j rem hrem hlt hgt hnov ih =>
    have hnovf : pe_checked_secs_overlap_p_typed buf si (sec_off + j * 40) = false := by
      cases hb : pe_checked_secs_overlap_p_typed buf si (sec_off + j * 40)
      · rfl
      · exact absurd hb hnov
    have ⟨h0, h10, hor⟩ := ih (by omega)
    refine ⟨⟨fun hz k hk1 hk2 => ?_, fun hall => h0.mpr (fun k hk1 hk2 => hall k (by omega) hk2)⟩,
            ⟨fun hm => let ⟨k, hk1, hk2, ho⟩ := h10.mp hm; ⟨k, by omega, hk2, ho⟩,
             fun ⟨k, hk1, hk2, ho⟩ => h10.mpr ?_⟩,
            hor⟩
    · by_cases hkj : k = j
      · subst hkj; exact hnovf
      · exact h0.mp hz k (by omega) hk2
    · by_cases hkj : k = j
      · subst hkj; rw [hnovf] at ho; cases ho
      · exact ⟨k, by omega, hk2, ho⟩

private theorem overlap_outer_loop_sound (buf : List Int) (sec_off i nsects rem : Int)
    (hrem : rem ≥ 0) (hi0 : 0 ≤ i) (hrem_ge : nsects - i ≤ rem) :
    let rc := pe_checked_overlap_outer_loop_typed buf sec_off i nsects rem hrem
    (rc = 0 ↔ ∀ a b : Int, i ≤ a → a < b → b < nsects →
      pe_checked_secs_overlap_p_typed buf (sec_off + a * 40) (sec_off + b * 40) = false) ∧
    (rc = -10 ↔ ∃ a b : Int, i ≤ a ∧ a < b ∧ b < nsects ∧
      pe_checked_secs_overlap_p_typed buf (sec_off + a * 40) (sec_off + b * 40) = true) ∧
    (rc = 0 ∨ rc = -10) := by
  fun_induction pe_checked_overlap_outer_loop_typed buf sec_off i nsects rem hrem with
  | case1 i rem hrem hge =>
    exact ⟨⟨fun _ a b h1 h2 h3 => by omega, fun _ => rfl⟩,
           ⟨fun h => by omega, fun ⟨a, b, h1, h2, h3, _⟩ => by omega⟩,
           Or.inl rfl⟩
  | case2 i rem hrem hlt hle =>
    omega
  | case3 i rem hrem hlt hgt rc hrc_neg =>
    have hn_pos : nsects > 0 := by omega
    have hrem_in : (if _h : nsects > 0 then nsects else 0) = nsects := by simp only [hn_pos, ↓reduceDIte]
    have hin := overlap_inner_loop_sound buf sec_off (sec_off + i * 40) (i + 1) nsects
      (if _h : nsects > 0 then nsects else 0) (by omega) (by rw [hrem_in]; omega)
    dsimp only at hin
    have hm10 : rc = -10 := by
      rcases hin.2.2 with h0 | h10
      · omega
      · exact h10
    have ⟨k, hk1, hk2, hkov⟩ := hin.2.1.mp hm10
    refine ⟨⟨fun h => by omega, fun hall => by
              have := hall i k (by omega) (by omega) hk2; rw [hkov] at this; cases this⟩,
            ⟨fun _ => ⟨i, k, by omega, by omega, hk2, hkov⟩, fun _ => hm10⟩,
            Or.inr hm10⟩
  | case4 i rem hrem hlt hgt rc hrc_nonneg ih =>
    have hn_pos : nsects > 0 := by omega
    have hrem_in : (if _h : nsects > 0 then nsects else 0) = nsects := by simp only [hn_pos, ↓reduceDIte]
    have hin := overlap_inner_loop_sound buf sec_off (sec_off + i * 40) (i + 1) nsects
      (if _h : nsects > 0 then nsects else 0) (by omega) (by rw [hrem_in]; omega)
    dsimp only at hin
    have h0in : rc = 0 := by
      rcases hin.2.2 with h0 | h10
      · exact h0
      · omega
    have hno_i := hin.1.mp h0in
    have ⟨h0, h10, hor⟩ := ih (by omega) (by omega)
    refine ⟨⟨fun hz a b h1 h2 h3 => ?_, fun hall => h0.mpr (fun a b h1 h2 h3 => hall a b (by omega) h2 h3)⟩,
            ⟨fun hm => let ⟨a, b, h1, h2, h3, ho⟩ := h10.mp hm; ⟨a, b, by omega, h2, h3, ho⟩,
             fun ⟨a, b, h1, h2, h3, ho⟩ => h10.mpr ?_⟩,
            hor⟩
    · by_cases hai : a = i
      · subst hai; exact hno_i b (by omega) h3
      · exact h0.mp hz a b (by omega) h2 h3
    · by_cases hai : a = i
      · subst hai; have := hno_i b (by omega) h3; rw [this] at ho; cases ho
      · exact ⟨a, b, by omega, h2, h3, ho⟩

/-- Theorem 12: Exact characterization of `secs-overlap?` (virtual or raw range overlap) and
    universal pairwise soundness of `check-overlaps` (`0` iff all distinct pairs are disjoint,
    `-10` iff some pair overlaps). -/
theorem pe_secs_overlap_and_check_overlaps_sound (buf : List Int) (si sj sec_off nsects : Int) :
    (pe_checked_secs_overlap_p_typed buf si sj = true ↔
      let vsz_i := pe_checked_get_le32_typed buf (si + 8)
      let va_i := pe_checked_get_le32_typed buf (si + 12)
      let rsz_i := pe_checked_get_le32_typed buf (si + 16)
      let rptr_i := pe_checked_get_le32_typed buf (si + 20)
      let vspan_i := pe_checked_max_i64_typed vsz_i rsz_i
      let vsz_j := pe_checked_get_le32_typed buf (sj + 8)
      let va_j := pe_checked_get_le32_typed buf (sj + 12)
      let rsz_j := pe_checked_get_le32_typed buf (sj + 16)
      let rptr_j := pe_checked_get_le32_typed buf (sj + 20)
      let vspan_j := pe_checked_max_i64_typed vsz_j rsz_j
      (vspan_i > 0 ∧ vspan_j > 0 ∧ va_i < va_j + vspan_j ∧ va_j < va_i + vspan_i) ∨
      (rsz_i > 0 ∧ rsz_j > 0 ∧ rptr_i < rptr_j + rsz_j ∧ rptr_j < rptr_i + rsz_i)) ∧
    (pe_checked_check_overlaps_typed buf sec_off nsects = 0 ↔
      ∀ a b : Int, 0 ≤ a → a < b → b < nsects →
        pe_checked_secs_overlap_p_typed buf (sec_off + a * 40) (sec_off + b * 40) = false) ∧
    (pe_checked_check_overlaps_typed buf sec_off nsects = -10 ↔
      ∃ a b : Int, 0 ≤ a ∧ a < b ∧ b < nsects ∧
        pe_checked_secs_overlap_p_typed buf (sec_off + a * 40) (sec_off + b * 40) = true) ∧
    (pe_checked_check_overlaps_typed buf sec_off nsects = 0 ∨
     pe_checked_check_overlaps_typed buf sec_off nsects = -10) := by
  refine ⟨?_, ?_⟩
  · unfold pe_checked_secs_overlap_p_typed
    dsimp only
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, and_assoc]
  · unfold pe_checked_check_overlaps_typed
    by_cases hn : nsects ≤ 1
    · simp only [hn, ↓reduceDIte]
      exact ⟨⟨fun _ a b h1 h2 h3 => by omega, fun _ => trivial⟩,
             ⟨fun h => by omega, fun ⟨a, b, h1, h2, h3, _⟩ => by omega⟩,
             Or.inl trivial⟩
    · simp only [hn, ↓reduceDIte]
      exact overlap_outer_loop_sound buf sec_off 0 nsects nsects (by omega) (by omega) (by omega)

private theorem align8_props (x : Int) (hx : 0 ≤ x) :
    x ≤ pe_checked_align8_typed x ∧
    pe_checked_align8_typed x < x + 8 ∧
    Int.fmod (pe_checked_align8_typed x) 8 = 0 := by
  unfold pe_checked_align8_typed
  simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]
  omega

private theorem all_zero_loop_iff (buf : List Int) (base rem : Int) (hrem : rem ≥ 0) :
    pe_checked_all_zero_loop_typed buf base rem hrem = true ↔
      ∀ i : Int, 0 ≤ i → i < rem → pe_checked_get_u8_typed buf (base + i) = 0 := by
  fun_induction pe_checked_all_zero_loop_typed buf base rem hrem with
  | case1 base rem hrem hle =>
    exact ⟨fun _ i hi1 hi2 => by omega, fun _ => rfl⟩
  | case2 base rem hrem hgt hnz =>
    simp only [Bool.not_eq_true', decide_eq_false_iff_not] at hnz
    refine ⟨fun h => Bool.noConfusion h, fun hall => ?_⟩
    have h0 := hall 0 (by omega) (by omega)
    rw [show base + 0 = base by omega] at h0
    exact absurd h0 hnz
  | case3 base rem hrem hgt hz ih =>
    simp only [Bool.not_eq_true', decide_eq_false_iff_not, Classical.not_not] at hz
    constructor
    · intro h i hi1 hi2
      by_cases hi0 : i = 0
      · subst hi0; rw [show base + 0 = base by omega]; exact hz
      · have hrest := ih.mp h (i - 1) (by omega) (by omega)
        rw [show base + 1 + (i - 1) = base + i by omega] at hrest
        exact hrest
    · intro hall
      refine ih.mpr (fun i hi1 hi2 => ?_)
      have h := hall (i + 1) (by omega) (by omega)
      rw [show base + (i + 1) = base + 1 + i by omega] at h
      exact h

/-- Inductive helper: `scan-win-certs-loop` succeeding implies exact 8-byte-aligned coverage of `[cur..cert_end)`. -/
private theorem scan_win_certs_loop_aligned (buf : List Int) (cur cert_end rem : Int)
    (hrem : 0 ≤ rem) (hcur : 0 ≤ cur)
    (hok : pe_checked_scan_win_certs_loop_typed buf cur cert_end rem hrem = true) :
    cur ≤ cert_end ∧ Int.fmod (cert_end - cur) 8 = 0 := by
  obtain ⟨k, rfl⟩ : ∃ k : Nat, rem = (k : Int) := ⟨rem.toNat, by omega⟩
  induction k generalizing cur with
  | zero =>
    rw [pe_checked_scan_win_certs_loop_typed] at hok
    by_cases heq : cur = cert_end
    · subst heq; exact ⟨by omega, by simp [Int.fmod_eq_emod]⟩
    · simp only [heq, ↓reduceDIte, show ((0 : Nat) : Int) ≤ 0 by omega] at hok
      exact absurd hok (by decide)
  | succ k ih =>
    rw [pe_checked_scan_win_certs_loop_typed] at hok
    by_cases heq : cur = cert_end
    · subst heq; exact ⟨by omega, by simp [Int.fmod_eq_emod]⟩
    · simp only [heq, ↓reduceDIte, show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega] at hok
      have hnxt_ge : ¬ (pe_checked_win_cert_step_typed buf cur cert_end < 0) := by
        intro hlt
        simp only [hlt, ↓reduceDIte] at hok
        exact absurd hok (by decide)
      simp only [hnxt_ge, ↓reduceDIte] at hok
      have hstep : pe_checked_win_cert_step_typed buf cur cert_end ≠ -1 := by omega
      have hal_step :
          let nxt := pe_checked_win_cert_step_typed buf cur cert_end
          cur + 8 ≤ nxt ∧ nxt ≤ cert_end ∧ Int.fmod (nxt - cur) 8 = 0 := by
        dsimp only
        unfold pe_checked_win_cert_step_typed at hstep ⊢
        dsimp only at hstep ⊢
        generalize pe_checked_get_le32_typed buf cur = dw_len at hstep ⊢
        generalize pe_checked_get_le16_typed buf (cur + 4) = w_rev at hstep ⊢
        generalize pe_checked_get_le16_typed buf (cur + 6) = w_type at hstep ⊢
        by_cases h1 : ((decide (cur > cert_end)) || (decide (cert_end - cur < 8))) = true
        · simp only [h1, ↓reduceDIte] at hstep; exact absurd rfl hstep
        · have h1f : ((decide (cur > cert_end)) || (decide (cert_end - cur < 8))) = false := by
            cases hb : ((decide (cur > cert_end)) || (decide (cert_end - cur < 8)))
            · rfl
            · exact absurd hb h1
          simp only [h1f, Bool.false_eq_true, ↓reduceDIte] at hstep ⊢
          by_cases h2 : (if _h : dw_len < 8 then true
                         else if _h : dw_len > cert_end - cur then true
                         else if _h : !(pe_checked_win_cert_rev_ok_p_typed w_rev) then true
                         else !(pe_checked_win_cert_type_ok_p_typed w_type)) = true
          · simp only [h2, ↓reduceDIte] at hstep; exact absurd rfl hstep
          · have h2f : (if _h : dw_len < 8 then true
                        else if _h : dw_len > cert_end - cur then true
                        else if _h : !(pe_checked_win_cert_rev_ok_p_typed w_rev) then true
                        else !(pe_checked_win_cert_type_ok_p_typed w_type)) = false := by
              cases hb : (if _h : dw_len < 8 then true
                          else if _h : dw_len > cert_end - cur then true
                          else if _h : !(pe_checked_win_cert_rev_ok_p_typed w_rev) then true
                          else !(pe_checked_win_cert_type_ok_p_typed w_type))
              · rfl
              · exact absurd hb h2
            simp only [h2f, Bool.false_eq_true, ↓reduceDIte] at hstep ⊢
            have hdw8 : 8 ≤ dw_len := by
              by_cases hlt : dw_len < 8
              · simp only [hlt, ↓reduceDIte] at h2f
                exact absurd h2f (by decide)
              · omega
            have hal := align8_props dw_len (by omega)
            by_cases h3 : cur + pe_checked_align8_typed dw_len ≤ cert_end
            · simp only [h3, ↓reduceDIte] at hstep ⊢
              cases hz : pe_checked_all_zero_p_typed buf (cur + dw_len) (cur + pe_checked_align8_typed dw_len - (cur + dw_len))
              · simp only [hz, Bool.false_eq_true, ↓reduceDIte] at hstep
                exact absurd rfl hstep
              · simp only [hz, ↓reduceDIte]
                refine ⟨by omega, h3, ?_⟩
                rw [show cur + pe_checked_align8_typed dw_len - cur = pe_checked_align8_typed dw_len by omega]
                exact hal.2.2
            · simp only [h3, Bool.false_eq_true, ↓reduceDIte] at hstep
              exact absurd rfl hstep
      have hrem_eq : ((k + 1 : Nat) : Int) - 1 = (k : Int) := by omega
      have hok' : pe_checked_scan_win_certs_loop_typed buf (pe_checked_win_cert_step_typed buf cur cert_end) cert_end (k : Int) (by omega) = true := by
        simpa only [hrem_eq] using hok
      have ⟨hle, hmod⟩ := ih (pe_checked_win_cert_step_typed buf cur cert_end) (by omega) (by omega) hok'
      refine ⟨by omega, ?_⟩
      have h1 := hal_step.2.2
      simp only [Int.fmod_eq_emod] at h1 hmod ⊢
      omega

/-- Theorem 13a: Universal `align8` and `WIN_CERTIFICATE` record framing
    specification (`all-zero?`, `win-cert-rev-ok?`, `win-cert-type-ok?`, `win-cert-step`,
    and `scan-win-certs` minimum 8-byte size + exact 8-byte-aligned coverage). -/
theorem pe_scan_win_certs_spec (buf : List Int) (x base n rev ct cur cert_end off sz : Int) :
    (0 ≤ x → x ≤ pe_checked_align8_typed x ∧ pe_checked_align8_typed x < x + 8 ∧
             Int.fmod (pe_checked_align8_typed x) 8 = 0) ∧
    (pe_checked_all_zero_p_typed buf base n = true ↔
      ∀ i : Int, 0 ≤ i → i < n → pe_checked_get_u8_typed buf (base + i) = 0) ∧
    (pe_checked_win_cert_rev_ok_p_typed rev = true ↔ rev = 256 ∨ rev = 512) ∧
    (pe_checked_win_cert_type_ok_p_typed ct = true ↔ ct = 1 ∨ ct = 2 ∨ ct = 3 ∨ ct = 9) ∧
    (sz < 8 → pe_checked_scan_win_certs_typed buf off sz = false) ∧
    (0 ≤ cur →
      let dw_len := pe_checked_get_le32_typed buf cur
      let w_rev := pe_checked_get_le16_typed buf (cur + 4)
      let w_type := pe_checked_get_le16_typed buf (cur + 6)
      let rec_end := cur + dw_len
      let next_al := cur + pe_checked_align8_typed dw_len
      let ok := cur ≤ cert_end ∧ 8 ≤ cert_end - cur ∧
                8 ≤ dw_len ∧ dw_len ≤ cert_end - cur ∧
                (w_rev = 256 ∨ w_rev = 512) ∧
                (w_type = 1 ∨ w_type = 2 ∨ w_type = 3 ∨ w_type = 9) ∧
                next_al ≤ cert_end ∧
                pe_checked_all_zero_p_typed buf rec_end (next_al - rec_end) = true
      (pe_checked_win_cert_step_typed buf cur cert_end = -1 ↔ ¬ ok) ∧
      (ok → pe_checked_win_cert_step_typed buf cur cert_end = next_al ∧
            cur + 8 ≤ next_al ∧ next_al ≤ cert_end ∧ Int.fmod (next_al - cur) 8 = 0)) ∧
    (0 ≤ off → pe_checked_scan_win_certs_typed buf off sz = true → 8 ≤ sz ∧ Int.fmod sz 8 = 0) := by
  refine ⟨align8_props x, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold pe_checked_all_zero_p_typed
    by_cases hn : n ≤ 0
    · simp only [hn, ↓reduceDIte]
      exact ⟨fun _ i hi1 hi2 => by omega, fun _ => trivial⟩
    · simp only [hn, ↓reduceDIte]
      exact all_zero_loop_iff buf base n (by omega)
  · unfold pe_checked_win_cert_rev_ok_p_typed
    simp only [Bool.or_eq_true, decide_eq_true_eq]
  · unfold pe_checked_win_cert_type_ok_p_typed
    simp only [Bool.or_eq_true, decide_eq_true_eq]
    constructor
    · intro h; rcases h with ((h | h) | h) | h <;> simp [h]
    · intro h; rcases h with h | h | h | h <;> simp [h]
  · intro hlt
    unfold pe_checked_scan_win_certs_typed
    simp only [hlt, ↓reduceDIte]
  · intro hcur0
    dsimp only
    unfold pe_checked_win_cert_step_typed
    dsimp only
    generalize pe_checked_get_le32_typed buf cur = dw_len
    generalize pe_checked_get_le16_typed buf (cur + 4) = w_rev
    generalize pe_checked_get_le16_typed buf (cur + 6) = w_type
    by_cases h1 : cur ≤ cert_end ∧ 8 ≤ cert_end - cur
    · have h1f : ((decide (cur > cert_end)) || (decide (cert_end - cur < 8))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [h1f, Bool.false_eq_true, ↓reduceDIte]
      by_cases h2 : 8 ≤ dw_len ∧ dw_len ≤ cert_end - cur ∧
                    (w_rev = 256 ∨ w_rev = 512) ∧
                    (w_type = 1 ∨ w_type = 2 ∨ w_type = 3 ∨ w_type = 9)
      · have hrev : pe_checked_win_cert_rev_ok_p_typed w_rev = true := by
          unfold pe_checked_win_cert_rev_ok_p_typed
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h2.2.2.1
        have htyp : pe_checked_win_cert_type_ok_p_typed w_type = true := by
          unfold pe_checked_win_cert_type_ok_p_typed
          simp only [Bool.or_eq_true, decide_eq_true_eq]
          rcases h2.2.2.2 with h | h | h | h <;> simp [h]
        simp only [show ¬ (dw_len < 8) by omega, show ¬ (dw_len > cert_end - cur) by omega,
                   hrev, htyp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        have hal := align8_props dw_len (by omega)
        by_cases h3 : cur + pe_checked_align8_typed dw_len ≤ cert_end
        · simp only [h3, ↓reduceDIte]
          cases hz : pe_checked_all_zero_p_typed buf (cur + dw_len)
              (cur + pe_checked_align8_typed dw_len - (cur + dw_len))
          · simp only [Bool.false_eq_true, ↓reduceDIte]
            exact ⟨⟨fun _ h => False.elim h.2.2.2.2.2.2.2, fun _ => trivial⟩,
                   fun h => False.elim h.2.2.2.2.2.2.2⟩
          · simp only [↓reduceDIte]
            refine ⟨⟨fun h => by omega,
                     fun h => absurd ⟨h1.1, h1.2, h2.1, h2.2.1, h2.2.2.1, h2.2.2.2, trivial, trivial⟩ h⟩,
                    fun _ => ⟨trivial, by omega, trivial, ?_⟩⟩
            rw [show cur + pe_checked_align8_typed dw_len - cur = pe_checked_align8_typed dw_len by omega]
            exact hal.2.2
        · simp only [h3, Bool.false_eq_true, ↓reduceDIte]
          exact ⟨⟨fun _ h => False.elim h.2.2.2.2.2.2.1, fun _ => trivial⟩,
                 fun h => False.elim h.2.2.2.2.2.2.1⟩
      · have h2t : (if _h : dw_len < 8 then true
                    else if _h : dw_len > cert_end - cur then true
                    else if _h : !(pe_checked_win_cert_rev_ok_p_typed w_rev) then true
                    else !(pe_checked_win_cert_type_ok_p_typed w_type)) = true := by
          by_cases c1 : dw_len < 8; · simp only [c1, ↓reduceDIte]
          by_cases c2 : dw_len > cert_end - cur; · simp only [c1, c2, ↓reduceDIte]
          by_cases c3 : pe_checked_win_cert_rev_ok_p_typed w_rev = true
          · simp only [c1, c2, c3, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
            cases c4 : pe_checked_win_cert_type_ok_p_typed w_type
            · rfl
            · exfalso
              unfold pe_checked_win_cert_rev_ok_p_typed at c3
              unfold pe_checked_win_cert_type_ok_p_typed at c4
              simp only [Bool.or_eq_true, decide_eq_true_eq] at c3 c4
              have hc4 : w_type = 1 ∨ w_type = 2 ∨ w_type = 3 ∨ w_type = 9 := by
                rcases c4 with ((h | h) | h) | h <;> simp [h]
              exact h2 ⟨by omega, by omega, c3, hc4⟩
          · have c3f : pe_checked_win_cert_rev_ok_p_typed w_rev = false := by
              cases hb : pe_checked_win_cert_rev_ok_p_typed w_rev
              · rfl
              · exact absurd hb c3
            simp only [c1, c2, c3f, Bool.not_false, ↓reduceDIte]
        simp only [h2t, ↓reduceDIte]
        exact ⟨⟨fun _ h => h2 ⟨h.2.2.1, h.2.2.2.1, h.2.2.2.2.1, h.2.2.2.2.2.1⟩, fun _ => trivial⟩,
               fun h => absurd ⟨h.2.2.1, h.2.2.2.1, h.2.2.2.2.1, h.2.2.2.2.2.1⟩ h2⟩
    · have h1t : ((decide (cur > cert_end)) || (decide (cert_end - cur < 8))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [h1t, ↓reduceDIte]
      exact ⟨⟨fun _ h => h1 ⟨h.1, h.2.1⟩, fun _ => trivial⟩,
             fun h => absurd ⟨h.1, h.2.1⟩ h1⟩
  · intro hoff hok
    unfold pe_checked_scan_win_certs_typed at hok
    by_cases hlt : sz < 8
    · simp only [hlt, ↓reduceDIte] at hok; exact absurd hok (by decide)
    · simp only [hlt, ↓reduceDIte] at hok
      have ⟨_, hmod⟩ := scan_win_certs_loop_aligned buf off (off + sz) (Int.fdiv sz 8)
        (by rw [Int.fdiv_eq_ediv]; omega) hoff hok
      rw [show off + sz - off = sz by omega] at hmod
      exact ⟨by omega, hmod⟩

/-- Theorem 13b: Universal single Data Directory entry validator (`-7` for Certificate Table
    `d = 4` contiguity/alignment/zero-pad/`WIN_CERTIFICATE` framing and non-cert `d != 4`
    `rva != 0` / image bounds). -/
theorem pe_validate_one_ddir_spec (buf : List Int)
    (pos dd_off d avail sz_image max_raw : Int) (hmax0 : 0 ≤ max_raw) (hmax1 : max_raw ≤ avail) :
    let rva := pe_checked_get_le32_typed buf (dd_off + d * 8)
    let sz := pe_checked_get_le32_typed buf (dd_off + d * 8 + 4)
    let rc := pe_checked_validate_one_ddir_typed buf pos dd_off d avail sz_image max_raw
    let bad := sz ≠ 0 ∧
      (if d = 4 then
         rva ≠ pe_checked_align8_typed max_raw ∨ rva > avail ∨ sz > avail - rva ∨
         pe_checked_all_zero_p_typed buf (pos + max_raw) (rva - max_raw) = false ∨
         pe_checked_scan_win_certs_typed buf (pos + rva) sz = false
       else rva = 0 ∨ rva > sz_image ∨ sz > sz_image - rva)
    (rc = -7 ↔ bad) ∧
    (¬ bad → rc = (if sz ≠ 0 ∧ d = 4 then rva + sz else max_raw) ∧ max_raw ≤ rc ∧ rc ≤ avail) := by
  dsimp only
  unfold pe_checked_validate_one_ddir_typed
  dsimp only
  generalize pe_checked_get_le32_typed buf (dd_off + d * 8) = rva
  generalize pe_checked_get_le32_typed buf (dd_off + d * 8 + 4) = sz
  by_cases hsz0 : sz = 0
  · simp only [hsz0, ↓reduceDIte, ne_eq, not_true_eq_false, false_and, ↓reduceIte]
    exact ⟨⟨fun h => by omega, fun h => False.elim h⟩, fun _ => ⟨trivial, by omega, hmax1⟩⟩
  · simp only [hsz0, ↓reduceDIte]
    by_cases hd4 : d = 4
    · simp only [hd4, ↓reduceDIte, ↓reduceIte]
      have hal := align8_props max_raw hmax0
      by_cases hbad : rva ≠ pe_checked_align8_typed max_raw ∨ rva > avail ∨ sz > avail - rva ∨
          pe_checked_all_zero_p_typed buf (pos + max_raw) (rva - max_raw) = false ∨
          pe_checked_scan_win_certs_typed buf (pos + rva) sz = false
      · have hbt : (if _h : !(decide (rva = pe_checked_align8_typed max_raw)) then true
                    else if _h : rva > avail then true
                    else if _h : sz > avail - rva then true
                    else if _h : !(pe_checked_all_zero_p_typed buf (pos + max_raw) (rva - max_raw)) then true
                    else !(pe_checked_scan_win_certs_typed buf (pos + rva) sz)) = true := by
          by_cases c1 : rva = pe_checked_align8_typed max_raw
          · simp only [c1, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
            by_cases c2 : pe_checked_align8_typed max_raw > avail; · simp only [c2, ↓reduceDIte]
            by_cases c3 : sz > avail - pe_checked_align8_typed max_raw; · simp only [c2, c3, ↓reduceDIte]
            simp only [c2, c3, ↓reduceDIte]
            cases c4 : pe_checked_all_zero_p_typed buf (pos + max_raw) (pe_checked_align8_typed max_raw - max_raw)
            · simp
            · simp only [Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
              cases c5 : pe_checked_scan_win_certs_typed buf (pos + pe_checked_align8_typed max_raw) sz
              · rfl
              · exfalso; rw [c1] at hbad; rcases hbad with h | h | h | h | h
                · exact h rfl
                · exact c2 h
                · exact c3 h
                · rw [c4] at h; exact Bool.noConfusion h
                · rw [c5] at h; exact Bool.noConfusion h
          · simp only [c1, decide_false, Bool.not_false, ↓reduceDIte]
        simp only [hbt, ↓reduceDIte]
        exact ⟨⟨fun _ => ⟨hsz0, hbad⟩, fun _ => trivial⟩, fun h => absurd ⟨hsz0, hbad⟩ h⟩
      · have c1 : rva = pe_checked_align8_typed max_raw := by
          by_cases h : rva = pe_checked_align8_typed max_raw
          · exact h
          · exact absurd (Or.inl h) hbad
        have c2 : rva ≤ avail := by
          by_cases h : rva > avail
          · exact absurd (Or.inr (Or.inl h)) hbad
          · omega
        have c3 : sz ≤ avail - rva := by
          by_cases h : sz > avail - rva
          · exact absurd (Or.inr (Or.inr (Or.inl h))) hbad
          · omega
        have c4 : pe_checked_all_zero_p_typed buf (pos + max_raw) (rva - max_raw) = true := by
          cases hb : pe_checked_all_zero_p_typed buf (pos + max_raw) (rva - max_raw)
          · exact absurd (Or.inr (Or.inr (Or.inr (Or.inl hb)))) hbad
          · rfl
        have c5 : pe_checked_scan_win_certs_typed buf (pos + rva) sz = true := by
          cases hb : pe_checked_scan_win_certs_typed buf (pos + rva) sz
          · exact absurd (Or.inr (Or.inr (Or.inr (Or.inr hb)))) hbad
          · rfl
        have hsz8 : 8 ≤ sz := by
          by_cases hlt : sz < 8
          · have hf := (pe_scan_win_certs_spec buf 0 0 0 0 0 0 0 (pos + rva) sz).2.2.2.2.1 hlt
            rw [hf] at c5; exact Bool.noConfusion c5
          · omega
        have hbf : (if _h : !(decide (rva = pe_checked_align8_typed max_raw)) then true
                    else if _h : rva > avail then true
                    else if _h : sz > avail - rva then true
                    else if _h : !(pe_checked_all_zero_p_typed buf (pos + max_raw) (rva - max_raw)) then true
                    else !(pe_checked_scan_win_certs_typed buf (pos + rva) sz)) = false := by
          rw [c4, c5]
          simp only [c1, decide_true, show ¬ (pe_checked_align8_typed max_raw > avail) by omega,
                     show ¬ (sz > avail - pe_checked_align8_typed max_raw) by omega,
                     Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        simp only [hbf, Bool.false_eq_true, ↓reduceDIte]
        exact ⟨⟨fun h => by omega, fun h => absurd h.2 hbad⟩,
               fun _ => ⟨by simp [hsz0], by omega, by omega⟩⟩
    · simp only [hd4, ↓reduceDIte, ↓reduceIte]
      by_cases hbad : rva = 0 ∨ rva > sz_image ∨ sz > sz_image - rva
      · have hbt : (((decide (rva = 0)) || (decide (rva > sz_image))) || (decide (sz > sz_image - rva))) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]
          rcases hbad with h | h | h <;> simp [h]
        simp only [hbt, ↓reduceDIte]
        exact ⟨⟨fun _ => ⟨hsz0, hbad⟩, fun _ => trivial⟩, fun h => absurd ⟨hsz0, hbad⟩ h⟩
      · have hbf : (((decide (rva = 0)) || (decide (rva > sz_image))) || (decide (sz > sz_image - rva))) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]
          exact ⟨⟨fun h => hbad (Or.inl h), fun h => hbad (Or.inr (Or.inl h))⟩,
                 fun h => hbad (Or.inr (Or.inr h))⟩
        simp only [hbf, Bool.false_eq_true, ↓reduceDIte]
        exact ⟨⟨fun h => by omega, fun h => absurd h.2 hbad⟩,
               fun _ => ⟨by simp [hd4], by omega, hmax1⟩⟩

private theorem scan_ddirs_loop_sound_aux (buf : List Int)
    (pos dd_off d ndirs avail sz_image max_raw rem : Int)
    (hrem : rem ≥ 0) (hmax0 : 0 ≤ max_raw) (hmax1 : max_raw ≤ avail) (hrem_ge : ndirs - d ≤ rem) :
    let rc := pe_checked_scan_ddirs_loop_typed buf pos dd_off d ndirs avail sz_image max_raw rem hrem
    (rc = -7 ↔ ∃ k : Int, d ≤ k ∧ k < ndirs ∧
      let rva := pe_checked_get_le32_typed buf (dd_off + k * 8)
      let sz := pe_checked_get_le32_typed buf (dd_off + k * 8 + 4)
      sz ≠ 0 ∧ (if k = 4 then
                  rva ≠ pe_checked_align8_typed max_raw ∨ rva > avail ∨ sz > avail - rva ∨
                  pe_checked_all_zero_p_typed buf (pos + max_raw) (rva - max_raw) = false ∨
                  pe_checked_scan_win_certs_typed buf (pos + rva) sz = false
                else rva = 0 ∨ rva > sz_image ∨ sz > sz_image - rva)) ∧
    (rc ≥ 0 → max_raw ≤ rc ∧ rc ≤ avail) ∧
    (rc ≥ 0 ∨ rc = -7) := by
  fun_induction pe_checked_scan_ddirs_loop_typed buf pos dd_off d ndirs avail sz_image max_raw rem hrem with
  | case1 d max_raw rem hrem hge =>
    exact ⟨⟨fun h => by omega, fun ⟨k, h1, h2, _⟩ => by omega⟩,
           fun _ => ⟨by omega, hmax1⟩, Or.inl hmax0⟩
  | case2 d max_raw rem hrem hlt hle =>
    omega
  | case3 d max_raw rem hrem hlt hgt rc hneg =>
    have h1 := pe_validate_one_ddir_spec buf pos dd_off d avail sz_image max_raw hmax0 hmax1
    dsimp only at h1
    have hrc7 : rc = -7 := by
      by_cases hb : pe_checked_get_le32_typed buf (dd_off + d * 8 + 4) ≠ 0 ∧
        (if d = 4 then
           pe_checked_get_le32_typed buf (dd_off + d * 8) ≠ pe_checked_align8_typed max_raw ∨
           pe_checked_get_le32_typed buf (dd_off + d * 8) > avail ∨
           pe_checked_get_le32_typed buf (dd_off + d * 8 + 4) > avail - pe_checked_get_le32_typed buf (dd_off + d * 8) ∨
           pe_checked_all_zero_p_typed buf (pos + max_raw) (pe_checked_get_le32_typed buf (dd_off + d * 8) - max_raw) = false ∨
           pe_checked_scan_win_certs_typed buf (pos + pe_checked_get_le32_typed buf (dd_off + d * 8)) (pe_checked_get_le32_typed buf (dd_off + d * 8 + 4)) = false
         else pe_checked_get_le32_typed buf (dd_off + d * 8) = 0 ∨
              pe_checked_get_le32_typed buf (dd_off + d * 8) > sz_image ∨
              pe_checked_get_le32_typed buf (dd_off + d * 8 + 4) > sz_image - pe_checked_get_le32_typed buf (dd_off + d * 8))
      · exact h1.1.mpr hb
      · have ⟨_, hge, _⟩ := h1.2 hb; omega
    have hbad := h1.1.mp hrc7
    dsimp only
    rw [hrc7]
    exact ⟨⟨fun _ => ⟨d, by omega, by omega, hbad⟩, fun _ => rfl⟩,
           fun h => by omega, Or.inr rfl⟩
  | case4 d max_raw rem hrem hlt hgt rc hnn ih =>
    have h1 := pe_validate_one_ddir_spec buf pos dd_off d avail sz_image max_raw hmax0 hmax1
    dsimp only at h1
    have hnotbad : ¬ (pe_checked_get_le32_typed buf (dd_off + d * 8 + 4) ≠ 0 ∧
      (if d = 4 then
         pe_checked_get_le32_typed buf (dd_off + d * 8) ≠ pe_checked_align8_typed max_raw ∨
         pe_checked_get_le32_typed buf (dd_off + d * 8) > avail ∨
         pe_checked_get_le32_typed buf (dd_off + d * 8 + 4) > avail - pe_checked_get_le32_typed buf (dd_off + d * 8) ∨
         pe_checked_all_zero_p_typed buf (pos + max_raw) (pe_checked_get_le32_typed buf (dd_off + d * 8) - max_raw) = false ∨
         pe_checked_scan_win_certs_typed buf (pos + pe_checked_get_le32_typed buf (dd_off + d * 8)) (pe_checked_get_le32_typed buf (dd_off + d * 8 + 4)) = false
       else pe_checked_get_le32_typed buf (dd_off + d * 8) = 0 ∨
            pe_checked_get_le32_typed buf (dd_off + d * 8) > sz_image ∨
            pe_checked_get_le32_typed buf (dd_off + d * 8 + 4) > sz_image - pe_checked_get_le32_typed buf (dd_off + d * 8))) := by
      intro hb; have h7 := h1.1.mpr hb; omega
    have ⟨hrc_eq, hge, hle⟩ := h1.2 hnotbad
    have ⟨h7, hpos, hor⟩ := ih (by omega) hle (by omega)
    refine ⟨⟨?_, ?_⟩, fun h => let ⟨a, b⟩ := hpos h; ⟨by omega, b⟩, hor⟩
    · intro hm
      have ⟨k, hk1, hk2, hszne, hb⟩ := h7.mp hm
      by_cases hk4 : k = 4
      · subst hk4
        have hdne4 : d ≠ 4 := by omega
        have hrc_same : rc = max_raw := hrc_eq.trans (by simp [hdne4])
        rw [hrc_same] at hb
        exact ⟨4, by omega, hk2, hszne, hb⟩
      · simp only [hk4, ↓reduceIte] at hb
        exact ⟨k, by omega, hk2, hszne, by simp only [hk4, ↓reduceIte]; exact hb⟩
    · intro ⟨k, hk1, hk2, hszne, hb⟩
      by_cases hkd : k = d
      · subst hkd; exact absurd ⟨hszne, hb⟩ hnotbad
      · refine h7.mpr ⟨k, by omega, hk2, hszne, ?_⟩
        by_cases hk4 : k = 4
        · subst hk4
          have hdne4 : d ≠ 4 := by omega
          have hrc_same : rc = max_raw := hrc_eq.trans (by simp [hdne4])
          rw [hrc_same]; exact hb
        · simp only [hk4, ↓reduceIte] at hb ⊢; exact hb

/-- Theorem 13: Universal inductive soundness of `scan-ddirs`: Certificate Table (`d = 4`)
    enforces `off == align8(max_raw)` with zero pad bytes in `[max_raw..off)`, `off + sz <= avail`,
    and exact 8-byte-aligned `WIN_CERTIFICATE` coverage, while all other directories (`d != 4`)
    enforce `rva != 0` and `rva + sz <= sz_image`. -/
theorem pe_scan_ddirs_sound (buf : List Int)
    (pos dd_off ndirs avail sz_image max_raw : Int)
    (hmax0 : 0 ≤ max_raw) (hmax1 : max_raw ≤ avail) :
    let rc := pe_checked_scan_ddirs_typed buf pos dd_off ndirs avail sz_image max_raw
    (rc = -7 ↔ ∃ k : Int, 0 ≤ k ∧ k < ndirs ∧
      let rva := pe_checked_get_le32_typed buf (dd_off + k * 8)
      let sz := pe_checked_get_le32_typed buf (dd_off + k * 8 + 4)
      sz ≠ 0 ∧ (if k = 4 then
                  rva ≠ pe_checked_align8_typed max_raw ∨ rva > avail ∨ sz > avail - rva ∨
                  pe_checked_all_zero_p_typed buf (pos + max_raw) (rva - max_raw) = false ∨
                  pe_checked_scan_win_certs_typed buf (pos + rva) sz = false
                else rva = 0 ∨ rva > sz_image ∨ sz > sz_image - rva)) ∧
    (rc ≥ 0 → max_raw ≤ rc ∧ rc ≤ avail) ∧
    (rc ≥ 0 ∨ rc = -7) ∧
    (rc ≥ 0 → 0 ≤ pos → 4 < ndirs →
      let sz4 := pe_checked_get_le32_typed buf (dd_off + 4 * 8 + 4)
      sz4 ≠ 0 → 8 ≤ sz4 ∧ Int.fmod sz4 8 = 0) := by
  dsimp only
  have hcore :
      let rc := pe_checked_scan_ddirs_typed buf pos dd_off ndirs avail sz_image max_raw
      (rc = -7 ↔ ∃ k : Int, 0 ≤ k ∧ k < ndirs ∧
        let rva := pe_checked_get_le32_typed buf (dd_off + k * 8)
        let sz := pe_checked_get_le32_typed buf (dd_off + k * 8 + 4)
        sz ≠ 0 ∧ (if k = 4 then
                    rva ≠ pe_checked_align8_typed max_raw ∨ rva > avail ∨ sz > avail - rva ∨
                    pe_checked_all_zero_p_typed buf (pos + max_raw) (rva - max_raw) = false ∨
                    pe_checked_scan_win_certs_typed buf (pos + rva) sz = false
                  else rva = 0 ∨ rva > sz_image ∨ sz > sz_image - rva)) ∧
      (rc ≥ 0 → max_raw ≤ rc ∧ rc ≤ avail) ∧
      (rc ≥ 0 ∨ rc = -7) := by
    dsimp only
    unfold pe_checked_scan_ddirs_typed
    by_cases hn : ndirs ≤ 0
    · simp only [hn, ↓reduceDIte]
      exact ⟨⟨fun h => by omega, fun ⟨k, hk1, hk2, _⟩ => by omega⟩,
             fun _ => ⟨by omega, hmax1⟩, Or.inl hmax0⟩
    · simp only [hn, ↓reduceDIte]
      exact scan_ddirs_loop_sound_aux buf pos dd_off 0 ndirs avail sz_image max_raw ndirs
        (by omega) hmax0 hmax1 (by omega)
  refine ⟨hcore.1, hcore.2.1, hcore.2.2, ?_⟩
  intro hge hpos hnd4 hsz4
  have hne7 : pe_checked_scan_ddirs_typed buf pos dd_off ndirs avail sz_image max_raw ≠ -7 := by omega
  have hrva_eq : pe_checked_get_le32_typed buf (dd_off + 4 * 8) = pe_checked_align8_typed max_raw := by
    by_cases heq : pe_checked_get_le32_typed buf (dd_off + 4 * 8) = pe_checked_align8_typed max_raw
    · exact heq
    · exfalso
      exact hne7 (hcore.1.mpr ⟨4, by omega, hnd4, hsz4, by simp only [↓reduceIte]; exact Or.inl heq⟩)
  have hcert_ok : pe_checked_scan_win_certs_typed buf
      (pos + pe_checked_get_le32_typed buf (dd_off + 4 * 8))
      (pe_checked_get_le32_typed buf (dd_off + 4 * 8 + 4)) = true := by
    cases hb : pe_checked_scan_win_certs_typed buf
        (pos + pe_checked_get_le32_typed buf (dd_off + 4 * 8))
        (pe_checked_get_le32_typed buf (dd_off + 4 * 8 + 4))
    · exfalso
      exact hne7 (hcore.1.mpr ⟨4, by omega, hnd4, hsz4,
        by simp only [↓reduceIte]; exact Or.inr (Or.inr (Or.inr (Or.inr hb)))⟩)
    · rfl
  have hal := align8_props max_raw hmax0
  exact (pe_scan_win_certs_spec buf 0 0 0 0 0 0 0
    (pos + pe_checked_get_le32_typed buf (dd_off + 4 * 8))
    (pe_checked_get_le32_typed buf (dd_off + 4 * 8 + 4))).2.2.2.2.2.2
    (by omega) hcert_ok

/-- Theorem 14: Universal NX+ASLR (`-9`, `FLAG-REQUIRE-NX-ASLR`, including COFF
    `IMAGE_FILE_RELOCS_STRIPPED` `0x0001`) and trailing overlay (`-11`, `FLAG-FORBID-OVERLAY`)
    policy specification on `validate-pe-body`, plus exact 10-slot metadata write on success. -/
theorem pe_nx_aslr_and_overlay_policy_spec (buf : List Int) (pos avail flags lf : Int)
    (m : List Int) (hm : aI64VecLenTyped m ≥ 10) :
    let coff_off := pos + lf + 4
    let machine := pe_checked_get_le16_typed buf coff_off
    let nsects := pe_checked_get_le16_typed buf (coff_off + 2)
    let opt_sz := pe_checked_get_le16_typed buf (coff_off + 16)
    let coff_chars := pe_checked_get_le16_typed buf (coff_off + 18)
    let opt_off := pos + lf + 24
    let p64 := decide (pe_checked_get_le16_typed buf opt_off = 523)
    let base_sz : Int := if p64 then 112 else 96
    let entry_rva := pe_checked_get_le32_typed buf (opt_off + 16)
    let sec_align := pe_checked_get_le32_typed buf (opt_off + 32)
    let file_align := pe_checked_get_le32_typed buf (opt_off + 36)
    let sz_image := pe_checked_get_le32_typed buf (opt_off + 56)
    let sz_hdrs := pe_checked_get_le32_typed buf (opt_off + 60)
    let dll_chars := pe_checked_get_le16_typed buf (opt_off + 70)
    let ndirs := pe_checked_get_le32_typed buf (opt_off + if p64 then 108 else 92)
    let sec_off := opt_off + opt_sz
    let sec_rc := pe_checked_scan_secs_typed buf sec_off nsects avail flags
                    sec_align file_align sz_image sz_hdrs
    let ov_rc := pe_checked_check_overlaps_typed buf sec_off nsects
    let dd_rc := pe_checked_scan_ddirs_typed buf pos (opt_off + base_sz) ndirs
                   avail sz_image sec_rc
    let nx_aslr_fail := pe_checked_flag_set_p_typed flags 4 = true ∧
      (Int.fmod coff_chars 2 = 1 ∨
       Int.fmod (Int.fdiv dll_chars 64) 2 ≠ 1 ∨
       Int.fmod (Int.fdiv dll_chars 256) 2 ≠ 1)
    let overlay_fail := pe_checked_flag_set_p_typed flags 8 = true ∧ dd_rc < avail
    sec_rc ≥ 0 → ov_rc ≥ 0 → dd_rc ≥ 0 →
      (nx_aslr_fail →
        pe_checked_validate_pe_body_typed buf pos avail flags lf m =
          pe_checked_meta_fail_typed m (-9)) ∧
      (¬ nx_aslr_fail → overlay_fail →
        pe_checked_validate_pe_body_typed buf pos avail flags lf m =
          pe_checked_meta_fail_typed m (-11)) ∧
      (¬ nx_aslr_fail → ¬ overlay_fail →
        pe_checked_validate_pe_body_typed buf pos avail flags lf m =
          pe_checked_meta_write_typed m avail (if p64 then 1 else 0) machine nsects
            entry_rva sz_image sz_hdrs dll_chars dd_rc lf) := by
  dsimp only
  intro hsec hov hdd
  unfold pe_checked_validate_pe_body_typed
  dsimp only
  have hdit1 : (if _h : decide (pe_checked_get_le16_typed buf (pos + lf + 24) = 523) = true then (112 : Int) else 96) =
      (if decide (pe_checked_get_le16_typed buf (pos + lf + 24) = 523) = true then 112 else 96) := by
    cases decide (pe_checked_get_le16_typed buf (pos + lf + 24) = 523) <;> rfl
  have hdit2 : (if _h : decide (pe_checked_get_le16_typed buf (pos + lf + 24) = 523) = true then (108 : Int) else 92) =
      (if decide (pe_checked_get_le16_typed buf (pos + lf + 24) = 523) = true then 108 else 92) := by
    cases decide (pe_checked_get_le16_typed buf (pos + lf + 24) = 523) <;> rfl
  have hdit3 : (if _h : decide (pe_checked_get_le16_typed buf (pos + lf + 24) = 523) = true then (1 : Int) else 0) =
      (if decide (pe_checked_get_le16_typed buf (pos + lf + 24) = 523) = true then 1 else 0) := by
    cases decide (pe_checked_get_le16_typed buf (pos + lf + 24) = 523) <;> rfl
  simp only [hdit1, hdit2, hdit3]
  generalize pe_checked_scan_secs_typed buf (pos + lf + 24 + pe_checked_get_le16_typed buf (pos + lf + 4 + 16))
    (pe_checked_get_le16_typed buf (pos + lf + 4 + 2)) avail flags
    (pe_checked_get_le32_typed buf (pos + lf + 24 + 32))
    (pe_checked_get_le32_typed buf (pos + lf + 24 + 36))
    (pe_checked_get_le32_typed buf (pos + lf + 24 + 56))
    (pe_checked_get_le32_typed buf (pos + lf + 24 + 60)) = sec_rc at hsec hdd ⊢
  generalize pe_checked_check_overlaps_typed buf (pos + lf + 24 + pe_checked_get_le16_typed buf (pos + lf + 4 + 16))
    (pe_checked_get_le16_typed buf (pos + lf + 4 + 2)) = ov_rc at hov ⊢
  generalize pe_checked_scan_ddirs_typed buf pos
    (pos + lf + 24 + if decide (pe_checked_get_le16_typed buf (pos + lf + 24) = 523) = true then 112 else 96)
    (pe_checked_get_le32_typed buf (pos + lf + 24 + if decide (pe_checked_get_le16_typed buf (pos + lf + 24) = 523) = true then 108 else 92))
    avail (pe_checked_get_le32_typed buf (pos + lf + 24 + 56)) sec_rc = dd_rc at hdd ⊢
  generalize pe_checked_get_le16_typed buf (pos + lf + 4 + 18) = coff_chars
  generalize pe_checked_get_le16_typed buf (pos + lf + 24 + 70) = dll_chars
  simp only [show ¬ (sec_rc < 0) by omega, show ¬ (ov_rc < 0) by omega, show ¬ (dd_rc < 0) by omega, ↓reduceDIte]
  refine ⟨?_, ?_, ?_⟩
  · intro hnx
    have hnxt : ((pe_checked_flag_set_p_typed flags 4) &&
        (((decide (Int.fmod coff_chars 2 = 1)) ||
          (!(decide (Int.fmod (Int.fdiv dll_chars 64) 2 = 1)))) ||
         (!(decide (Int.fmod (Int.fdiv dll_chars 256) 2 = 1))))) = true := by
      simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
                 decide_eq_true_eq, decide_eq_false_iff_not]
      refine ⟨hnx.1, ?_⟩
      rcases hnx.2 with h | h | h
      · exact Or.inl (Or.inl h)
      · exact Or.inl (Or.inr h)
      · exact Or.inr h
    simp only [hnxt, ↓reduceDIte]
  · intro hnonx hovf
    have hnxf : ((pe_checked_flag_set_p_typed flags 4) &&
        (((decide (Int.fmod coff_chars 2 = 1)) ||
          (!(decide (Int.fmod (Int.fdiv dll_chars 64) 2 = 1)))) ||
         (!(decide (Int.fmod (Int.fdiv dll_chars 256) 2 = 1))))) = false := by
      cases hb : pe_checked_flag_set_p_typed flags 4
      · simp
      · by_cases c0 : Int.fmod coff_chars 2 = 1
        · exact absurd ⟨hb, Or.inl c0⟩ hnonx
        · by_cases c1 : Int.fmod (Int.fdiv dll_chars 64) 2 = 1
          · by_cases c2 : Int.fmod (Int.fdiv dll_chars 256) 2 = 1
            · simp [c0, c1, c2]
            · exact absurd ⟨hb, Or.inr (Or.inr c2)⟩ hnonx
          · exact absurd ⟨hb, Or.inr (Or.inl c1)⟩ hnonx
    have hovt : ((pe_checked_flag_set_p_typed flags 8) && (decide (dd_rc < avail))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; exact hovf
    simp only [hnxf, Bool.false_eq_true, hovt, ↓reduceDIte]
  · intro hnonx hnoov
    have hnxf : ((pe_checked_flag_set_p_typed flags 4) &&
        (((decide (Int.fmod coff_chars 2 = 1)) ||
          (!(decide (Int.fmod (Int.fdiv dll_chars 64) 2 = 1)))) ||
         (!(decide (Int.fmod (Int.fdiv dll_chars 256) 2 = 1))))) = false := by
      cases hb : pe_checked_flag_set_p_typed flags 4
      · simp
      · by_cases c0 : Int.fmod coff_chars 2 = 1
        · exact absurd ⟨hb, Or.inl c0⟩ hnonx
        · by_cases c1 : Int.fmod (Int.fdiv dll_chars 64) 2 = 1
          · by_cases c2 : Int.fmod (Int.fdiv dll_chars 256) 2 = 1
            · simp [c0, c1, c2]
            · exact absurd ⟨hb, Or.inr (Or.inr c2)⟩ hnonx
          · exact absurd ⟨hb, Or.inr (Or.inl c1)⟩ hnonx
    have hovf : ((pe_checked_flag_set_p_typed flags 8) && (decide (dd_rc < avail))) = false := by
      cases hb : pe_checked_flag_set_p_typed flags 8
      · simp
      · by_cases c1 : dd_rc < avail
        · exact absurd ⟨hb, c1⟩ hnoov
        · simp [c1]
    simp only [hnxf, hovf, Bool.false_eq_true, ↓reduceDIte]

/-- Theorem 15: Exact wrapper equivalence for `pe-validate` and `pe-valid?`, plus soundness:
    whenever `pe-valid?` is true, `pe-validate = end - pos >= 64` and `pe-has-magic?` holds. -/
theorem pe_validate_wrapper_equiv (buf : List Int) (pos end_v flags max_secs max_img : Int) :
    pe_checked_pe_validate_typed buf pos end_v flags max_secs max_img =
      pe_checked_pe_meta_rc_typed
        (pe_checked_pe_validate_into_typed buf pos end_v flags max_secs max_img
          pe_checked_pe_meta_new_typed) ∧
    (pe_checked_pe_valid_p_typed buf pos end_v flags max_secs max_img = true ↔
      pe_checked_pe_validate_typed buf pos end_v flags max_secs max_img > 0) ∧
    (pe_checked_pe_valid_p_typed buf pos end_v flags max_secs max_img = true →
      pe_checked_pe_validate_typed buf pos end_v flags max_secs max_img = end_v - pos ∧
      end_v - pos ≥ 64 ∧
      pe_checked_pe_has_magic_p_typed buf pos end_v = true) := by
  refine ⟨rfl, by unfold pe_checked_pe_valid_p_typed; simp only [decide_eq_true_eq], ?_⟩
  intro hv
  unfold pe_checked_pe_valid_p_typed at hv
  simp only [decide_eq_true_eq] at hv
  have hnew_len : aI64VecLenTyped pe_checked_pe_meta_new_typed ≥ 10 := by
    rw [(pe_meta_new_and_rc_spec []).1]; omega
  by_cases hargs : 0 ≤ pos ∧ pos ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf ∧
      0 ≤ flags ∧ flags ≤ 15 ∧ 1 ≤ max_secs ∧ max_secs ≤ 96 ∧ 4096 ≤ max_img
  · have harg_f :
        (if _h : (!(pe_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v)) then true
         else if _h : (!(pe_checked_pe_flags_valid_p_typed flags)) then true
         else if _h : max_secs < 1 then true
         else if _h : max_secs > 96 then true
         else decide (max_img < 4096)) = false := by
      have hlen0 : 0 ≤ aU8VecLenTyped buf := u8Len_nonneg buf
      unfold pe_checked_check_bounds_typed pe_checked_pe_flags_valid_p_typed
      have hb : ((((decide (aU8VecLenTyped buf ≥ 0)) && (decide (pos ≥ 0))) &&
                  (decide (pos ≤ end_v))) && (decide (end_v ≤ aU8VecLenTyped buf))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      have hf : ((decide (flags ≥ 0)) && (decide (flags ≤ 15))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [hb, hf, Bool.not_true, Bool.false_eq_true, show ¬ (max_secs < 1) by omega,
                 show ¬ (max_secs > 96) by omega, show ¬ (max_img < 4096) by omega,
                 decide_false, ↓reduceDIte]
    have hdc := pe_validate_dos_sig_coff_errors buf pos (end_v - pos) max_secs
    dsimp only at hdc
    by_cases hdc0 : pe_checked_validate_dos_coff_typed buf pos (end_v - pos) max_secs = 0
    · have hdos_ok := hdc.2.2.2.mp hdc0
      have hmagic : pe_checked_pe_has_magic_p_typed buf pos end_v = true := by
        rw [pe_has_magic_iff]
        have hsig_ok := hdos_ok.2.2.2.2.2.2.2.1
        unfold pe_checked_pe_sig_ok_p_typed at hsig_ok
        by_cases p0 : pe_checked_get_u8_typed buf (pos + pe_checked_get_le32_typed buf (pos + 60)) = 80
        · by_cases p1 : pe_checked_get_u8_typed buf (pos + pe_checked_get_le32_typed buf (pos + 60) + 1) = 69
          · by_cases p2 : pe_checked_get_u8_typed buf (pos + pe_checked_get_le32_typed buf (pos + 60) + 2) = 0
            · simp only [p0, p1, p2, ↓reduceDIte, decide_eq_true_eq] at hsig_ok
              exact ⟨hargs.1, hargs.2.1, hargs.2.2.1, hdos_ok.1, hdos_ok.2.1, hdos_ok.2.2.1,
                     hdos_ok.2.2.2.1, hdos_ok.2.2.2.2.1, hdos_ok.2.2.2.2.2.1,
                     hdos_ok.2.2.2.2.2.2.1, p0, p1, p2, hsig_ok⟩
            · simp only [p0, p1, p2, ↓reduceDIte] at hsig_ok; cases hsig_ok
          · simp only [p0, p1, ↓reduceDIte] at hsig_ok; cases hsig_ok
        · simp only [p0, ↓reduceDIte] at hsig_ok; cases hsig_ok
      have heq_avail : pe_checked_pe_validate_typed buf pos end_v flags max_secs max_img = end_v - pos := by
        unfold pe_checked_pe_validate_typed pe_checked_pe_validate_into_typed at hv ⊢
        simp only [show ¬ (aI64VecLenTyped pe_checked_pe_meta_new_typed < 10) by omega,
                   harg_f, Bool.false_eq_true, hdc0, show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte] at hv ⊢
        generalize pe_checked_get_le32_typed buf (pos + 60) = lf at hv ⊢
        generalize pe_checked_validate_opt_hdr_typed buf (pos + lf + 24)
          (pe_checked_get_le16_typed buf (pos + lf + 4 + 16))
          (lf + 24 + pe_checked_get_le16_typed buf (pos + lf + 4 + 16) +
           pe_checked_get_le16_typed buf (pos + lf + 4 + 2) * 40)
          (end_v - pos) flags max_img = opt_rc at hv ⊢
        by_cases hopt : opt_rc < 0
        · simp only [hopt, ↓reduceDIte] at hv
          rw [(pe_meta_fail_clears_slots_1_to_9 pe_checked_pe_meta_new_typed opt_rc hnew_len).2.2.2.2] at hv
          omega
        · simp only [hopt, ↓reduceDIte] at hv ⊢
          unfold pe_checked_validate_pe_body_typed at hv ⊢
          dsimp only at hv ⊢
          generalize pe_checked_scan_secs_typed buf (pos + lf + 24 + pe_checked_get_le16_typed buf (pos + lf + 4 + 16))
            (pe_checked_get_le16_typed buf (pos + lf + 4 + 2)) (end_v - pos) flags
            (pe_checked_get_le32_typed buf (pos + lf + 24 + 32))
            (pe_checked_get_le32_typed buf (pos + lf + 24 + 36))
            (pe_checked_get_le32_typed buf (pos + lf + 24 + 56))
            (pe_checked_get_le32_typed buf (pos + lf + 24 + 60)) = sec_rc at hv ⊢
          by_cases h1 : sec_rc < 0
          · simp only [h1, ↓reduceDIte] at hv
            rw [(pe_meta_fail_clears_slots_1_to_9 pe_checked_pe_meta_new_typed sec_rc hnew_len).2.2.2.2] at hv
            omega
          · simp only [h1, ↓reduceDIte] at hv ⊢
            generalize pe_checked_check_overlaps_typed buf (pos + lf + 24 + pe_checked_get_le16_typed buf (pos + lf + 4 + 16))
              (pe_checked_get_le16_typed buf (pos + lf + 4 + 2)) = ov_rc at hv ⊢
            by_cases h2 : ov_rc < 0
            · simp only [h2, ↓reduceDIte] at hv
              rw [(pe_meta_fail_clears_slots_1_to_9 pe_checked_pe_meta_new_typed ov_rc hnew_len).2.2.2.2] at hv
              omega
            · simp only [h2, ↓reduceDIte] at hv ⊢
              generalize pe_checked_scan_ddirs_typed buf pos
                (pos + lf + 24 + if _h : decide (pe_checked_get_le16_typed buf (pos + lf + 24) = 523) = true then 112 else 96)
                (pe_checked_get_le32_typed buf (pos + lf + 24 + if _h : decide (pe_checked_get_le16_typed buf (pos + lf + 24) = 523) = true then 108 else 92))
                (end_v - pos) (pe_checked_get_le32_typed buf (pos + lf + 24 + 56)) sec_rc = dd_rc at hv ⊢
              by_cases h3 : dd_rc < 0
              · simp only [h3, ↓reduceDIte] at hv
                rw [(pe_meta_fail_clears_slots_1_to_9 pe_checked_pe_meta_new_typed dd_rc hnew_len).2.2.2.2] at hv
                omega
              · simp only [h3, ↓reduceDIte] at hv ⊢
                generalize ((pe_checked_flag_set_p_typed flags 4) &&
                  (((decide (Int.fmod (pe_checked_get_le16_typed buf (pos + lf + 4 + 18)) 2 = 1)) ||
                    (!(decide (Int.fmod (Int.fdiv (pe_checked_get_le16_typed buf (pos + lf + 24 + 70)) 64) 2 = 1)))) ||
                   (!(decide (Int.fmod (Int.fdiv (pe_checked_get_le16_typed buf (pos + lf + 24 + 70)) 256) 2 = 1))))) = bnx at hv ⊢
                cases bnx
                · simp only [Bool.false_eq_true, ↓reduceDIte] at hv ⊢
                  generalize ((pe_checked_flag_set_p_typed flags 8) && (decide (dd_rc < end_v - pos))) = bov at hv ⊢
                  cases bov
                  · simp only [Bool.false_eq_true, ↓reduceDIte] at hv ⊢
                    rw [(meta_write_len_and_slot0 pe_checked_pe_meta_new_typed (end_v - pos) _ _ _ _ _ _ _ _ _ hnew_len).2.2]
                  · simp only [↓reduceDIte] at hv
                    rw [(pe_meta_fail_clears_slots_1_to_9 pe_checked_pe_meta_new_typed (-11) hnew_len).2.2.2.2] at hv
                    omega
                · simp only [↓reduceDIte] at hv
                  rw [(pe_meta_fail_clears_slots_1_to_9 pe_checked_pe_meta_new_typed (-9) hnew_len).2.2.2.2] at hv
                  omega
      exact ⟨heq_avail, hdos_ok.1, hmagic⟩
    · have hdc_neg : pe_checked_validate_dos_coff_typed buf pos (end_v - pos) max_secs < 0 := by
        have hspec := pe_validate_dos_sig_coff_errors buf pos (end_v - pos) max_secs
        dsimp only at hspec
        by_cases c1 : end_v - pos < 64 ∨ pe_checked_get_u8_typed buf pos ≠ 77 ∨
            pe_checked_get_u8_typed buf (pos + 1) ≠ 90 ∨
            pe_checked_get_le32_typed buf (pos + 60) < 64 ∨
            pe_checked_get_le32_typed buf (pos + 60) ≥ 2147483648 ∨
            pe_checked_get_le32_typed buf (pos + 60) > end_v - pos - 24 ∨
            Int.fmod (pe_checked_get_le32_typed buf (pos + 60)) 4 ≠ 0
        · have := hspec.1.mpr c1; omega
        · cases hs : pe_checked_pe_sig_ok_p_typed buf (pos + pe_checked_get_le32_typed buf (pos + 60))
          · have := hspec.2.1.mpr ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega, hs⟩; omega
          · by_cases c4 : pe_checked_get_le16_typed buf (pos + pe_checked_get_le32_typed buf (pos + 60) + 4 + 2) = 0 ∨
                pe_checked_get_le16_typed buf (pos + pe_checked_get_le32_typed buf (pos + 60) + 4 + 2) > max_secs ∨
                pe_checked_get_le16_typed buf (pos + pe_checked_get_le32_typed buf (pos + 60) + 4 + 16) < 96 ∨
                pe_checked_get_le16_typed buf (pos + pe_checked_get_le32_typed buf (pos + 60) + 4 + 16) +
                  pe_checked_get_le16_typed buf (pos + pe_checked_get_le32_typed buf (pos + 60) + 4 + 2) * 40 >
                  end_v - pos - pe_checked_get_le32_typed buf (pos + 60) - 24
            · have := hspec.2.2.1.mpr ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega, hs, c4⟩; omega
            · have := hspec.2.2.2.mpr ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega, hs,
                by omega, by omega, by omega, by omega⟩; exact absurd this hdc0
      exfalso
      unfold pe_checked_pe_validate_typed pe_checked_pe_validate_into_typed at hv
      simp only [show ¬ (aI64VecLenTyped pe_checked_pe_meta_new_typed < 10) by omega,
                 harg_f, Bool.false_eq_true, hdc_neg, ↓reduceDIte] at hv
      rw [(pe_meta_fail_clears_slots_1_to_9 pe_checked_pe_meta_new_typed _ hnew_len).2.2.2.2] at hv
      omega
  · exfalso
    have hbad := (pe_validate_bad_args_neg1 buf pos end_v flags max_secs max_img
      pe_checked_pe_meta_new_typed hnew_len (by omega)).2
    omega

/-- Theorem 16: Exact specifications of `pe-encode-min64-size` (`1024` vs `-1`) and
    `pe-encode-min64-check` (`1024`, `-1`, `-12`). -/
theorem pe_encode_min64_size_and_check_spec (machine code_len dst_len wp : Int) :
    pe_checked_pe_encode_min64_size_typed code_len =
      (if 1 ≤ code_len ∧ code_len ≤ 512 then 1024 else -1) ∧
    (pe_checked_pe_encode_min64_check_typed machine code_len dst_len wp = -1 ↔
      (machine ≠ 34404 ∧ machine ≠ 43620) ∨ code_len < 1 ∨ code_len > 512 ∨
      dst_len < 0 ∨ wp < 0 ∨ wp > dst_len) ∧
    (pe_checked_pe_encode_min64_check_typed machine code_len dst_len wp = -12 ↔
      (machine = 34404 ∨ machine = 43620) ∧ 1 ≤ code_len ∧ code_len ≤ 512 ∧
      0 ≤ dst_len ∧ 0 ≤ wp ∧ wp ≤ dst_len ∧ dst_len - wp < 1024) ∧
    (pe_checked_pe_encode_min64_check_typed machine code_len dst_len wp = 1024 ↔
      (machine = 34404 ∨ machine = 43620) ∧ 1 ≤ code_len ∧ code_len ≤ 512 ∧
      0 ≤ dst_len ∧ 0 ≤ wp ∧ wp ≤ dst_len ∧ dst_len - wp ≥ 1024) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · unfold pe_checked_pe_encode_min64_size_typed
    by_cases h : 1 ≤ code_len ∧ code_len ≤ 512
    · have ht : ((decide (code_len ≥ 1)) && (decide (code_len ≤ 512))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      rw [ite_true_eq h]
      simp only [ht, ↓reduceDIte]
    · have hf : ((decide (code_len ≥ 1)) && (decide (code_len ≤ 512))) = false := by
        simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
      rw [ite_false_eq h]
      simp only [hf, Bool.false_eq_true, ↓reduceDIte]
  · unfold pe_checked_pe_encode_min64_check_typed pe_checked_valid_min64_machine_p_typed
    by_cases hbad : (machine ≠ 34404 ∧ machine ≠ 43620) ∨ code_len < 1 ∨ code_len > 512 ∨
        dst_len < 0 ∨ wp < 0 ∨ wp > dst_len
    · have ht : ((((((!((decide (machine = 34404)) || (decide (machine = 43620)))) ||
                     (decide (code_len < 1))) || (decide (code_len > 512))) ||
                   (decide (dst_len < 0))) || (decide (wp < 0))) || (decide (wp > dst_len))) = true := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', Bool.or_eq_false_iff,
                   decide_eq_true_eq, decide_eq_false_iff_not]; omega
      simp only [ht, ↓reduceDIte]
      exact ⟨fun _ => hbad, fun _ => trivial⟩
    · have hf : ((((((!((decide (machine = 34404)) || (decide (machine = 43620)))) ||
                     (decide (code_len < 1))) || (decide (code_len > 512))) ||
                   (decide (dst_len < 0))) || (decide (wp < 0))) || (decide (wp > dst_len))) = false := by
        simp only [Bool.or_eq_false_iff, Bool.not_eq_false', Bool.or_eq_true,
                   decide_eq_true_eq, decide_eq_false_iff_not]; omega
      simp only [hf, Bool.false_eq_true, ↓reduceDIte]
      split <;> exact ⟨fun h => by omega, fun h => absurd h hbad⟩
  · unfold pe_checked_pe_encode_min64_check_typed pe_checked_valid_min64_machine_p_typed
    by_cases hok : (machine = 34404 ∨ machine = 43620) ∧ 1 ≤ code_len ∧ code_len ≤ 512 ∧
        0 ≤ dst_len ∧ 0 ≤ wp ∧ wp ≤ dst_len
    · have hf : ((((((!((decide (machine = 34404)) || (decide (machine = 43620)))) ||
                     (decide (code_len < 1))) || (decide (code_len > 512))) ||
                   (decide (dst_len < 0))) || (decide (wp < 0))) || (decide (wp > dst_len))) = false := by
        simp only [Bool.or_eq_false_iff, Bool.not_eq_false', Bool.or_eq_true,
                   decide_eq_true_eq, decide_eq_false_iff_not]; omega
      simp only [hf, Bool.false_eq_true, ↓reduceDIte]
      split
      · exact ⟨fun _ => ⟨hok.1, hok.2.1, hok.2.2.1, hok.2.2.2.1, hok.2.2.2.2.1, hok.2.2.2.2.2, by assumption⟩,
               fun _ => rfl⟩
      · exact ⟨fun h => by omega, fun h => by omega⟩
    · have ht : ((((((!((decide (machine = 34404)) || (decide (machine = 43620)))) ||
                     (decide (code_len < 1))) || (decide (code_len > 512))) ||
                   (decide (dst_len < 0))) || (decide (wp < 0))) || (decide (wp > dst_len))) = true := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', Bool.or_eq_false_iff,
                   decide_eq_true_eq, decide_eq_false_iff_not]; omega
      simp only [ht, ↓reduceDIte]
      exact ⟨fun h => by omega, fun h => absurd ⟨h.1, h.2.1, h.2.2.1, h.2.2.2.1, h.2.2.2.2.1, h.2.2.2.2.2.1⟩ hok⟩
  · unfold pe_checked_pe_encode_min64_check_typed pe_checked_valid_min64_machine_p_typed
    by_cases hok : (machine = 34404 ∨ machine = 43620) ∧ 1 ≤ code_len ∧ code_len ≤ 512 ∧
        0 ≤ dst_len ∧ 0 ≤ wp ∧ wp ≤ dst_len
    · have hf : ((((((!((decide (machine = 34404)) || (decide (machine = 43620)))) ||
                     (decide (code_len < 1))) || (decide (code_len > 512))) ||
                   (decide (dst_len < 0))) || (decide (wp < 0))) || (decide (wp > dst_len))) = false := by
        simp only [Bool.or_eq_false_iff, Bool.not_eq_false', Bool.or_eq_true,
                   decide_eq_true_eq, decide_eq_false_iff_not]; omega
      simp only [hf, Bool.false_eq_true, ↓reduceDIte]
      split
      · exact ⟨fun h => by omega, fun h => by omega⟩
      · exact ⟨fun _ => ⟨hok.1, hok.2.1, hok.2.2.1, hok.2.2.2.1, hok.2.2.2.2.1, hok.2.2.2.2.2, by omega⟩,
               fun _ => rfl⟩
    · have ht : ((((((!((decide (machine = 34404)) || (decide (machine = 43620)))) ||
                     (decide (code_len < 1))) || (decide (code_len > 512))) ||
                   (decide (dst_len < 0))) || (decide (wp < 0))) || (decide (wp > dst_len))) = true := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', Bool.or_eq_false_iff,
                   decide_eq_true_eq, decide_eq_false_iff_not]; omega
      simp only [ht, ↓reduceDIte]
      exact ⟨fun h => by omega, fun h => absurd ⟨h.1, h.2.1, h.2.2.1, h.2.2.2.1, h.2.2.2.2.1, h.2.2.2.2.2.1⟩ hok⟩

/-- Theorem 17: Universal error-leaves-`dst`-untouched guarantee for `pe-encode-min64-into`
    on any invalid argument (`-1`, including bad `code` span) or undersized `dst` (`-12`). -/
theorem pe_encode_min64_into_error_leaves_dst_untouched
    (machine : Int) (code : List Int) (code_pos code_len : Int) (dst : List Int) (wp : Int)
    (herr : pe_checked_check_span_typed (aU8VecLenTyped code) code_pos code_len = false ∨
            pe_checked_pe_encode_min64_check_typed machine code_len (aU8VecLenTyped dst) wp < 0) :
    pe_checked_pe_encode_min64_into_typed machine code code_pos code_len dst wp = dst := by
  unfold pe_checked_pe_encode_min64_into_typed
  rcases herr with h1 | h2
  · simp only [h1, Bool.not_false, ↓reduceDIte]
  · by_cases hs : pe_checked_check_span_typed (aU8VecLenTyped code) code_pos code_len = false
    · simp only [hs, Bool.not_false, ↓reduceDIte]
    · have hst : pe_checked_check_span_typed (aU8VecLenTyped code) code_pos code_len = true := by
        cases hb : pe_checked_check_span_typed (aU8VecLenTyped code) code_pos code_len
        · exact absurd hb hs
        · rfl
      simp only [hst, Bool.not_true, Bool.false_eq_true, h2, decide_true, ↓reduceDIte]

private theorem write_min64_dos_coff_spec (d : List Int) (wp machine : Int)
    (hwp0 : 0 ≤ wp) (hwp1 : wp + 1024 ≤ aU8VecLenTyped d)
    (hmach : 0 ≤ machine ∧ machine < 65536)
    (hzero : ∀ j : Int, wp ≤ j → j < wp + 1024 → pe_checked_get_u8_typed d j = 0) :
    let d1 := pe_checked_write_min64_dos_coff_typed d wp machine
    aU8VecLenTyped d1 = aU8VecLenTyped d ∧
    pe_checked_get_u8_typed d1 wp = 77 ∧
    pe_checked_get_u8_typed d1 (wp + 1) = 90 ∧
    pe_checked_pe_sig_ok_p_typed d1 (wp + 64) = true ∧
    pe_checked_get_le16_typed d1 (wp + 68) = machine ∧
    pe_checked_get_le16_typed d1 (wp + 70) = 1 ∧
    pe_checked_get_le16_typed d1 (wp + 84) = 240 ∧
    pe_checked_get_le16_typed d1 (wp + 86) = 34 ∧
    (∀ j : Int, wp + 88 ≤ j → j < wp + 1024 → pe_checked_get_u8_typed d1 j = 0) := by
  dsimp only
  have hlen : aU8VecLenTyped (pe_checked_write_min64_dos_coff_typed d wp machine) = aU8VecLenTyped d := by
    unfold pe_checked_write_min64_dos_coff_typed; dsimp only
    simp only [put_le16_len, put_le32_len, put_u8_len]
  refine And.intro hlen (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ ?_)))))))
  · unfold pe_checked_write_min64_dos_coff_typed; dsimp only
    rw [get_u8_put_le16_ne _ _ _ _ (by omega) (by omega), get_u8_put_le16_ne _ _ _ _ (by omega) (by omega),
        get_u8_put_le16_ne _ _ _ _ (by omega) (by omega), get_u8_put_le16_ne _ _ _ _ (by omega) (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same d wp 77 hwp0 (by omega) (by omega) (by omega)
  · unfold pe_checked_write_min64_dos_coff_typed; dsimp only
    rw [get_u8_put_le16_ne _ _ _ _ (by omega) (by omega), get_u8_put_le16_ne _ _ _ _ (by omega) (by omega),
        get_u8_put_le16_ne _ _ _ _ (by omega) (by omega), get_u8_put_le16_ne _ _ _ _ (by omega) (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega)]
    exact get_u8_put_u8_same _ (wp + 1) 90 (by omega) (by rw [put_u8_len]; omega) (by omega) (by omega)
  · unfold pe_checked_pe_sig_ok_p_typed
    have h64 : pe_checked_get_u8_typed (pe_checked_write_min64_dos_coff_typed d wp machine) (wp + 64) = 80 := by
      unfold pe_checked_write_min64_dos_coff_typed; dsimp only
      rw [get_u8_put_le16_ne _ _ _ _ (by omega) (by omega), get_u8_put_le16_ne _ _ _ _ (by omega) (by omega),
          get_u8_put_le16_ne _ _ _ _ (by omega) (by omega), get_u8_put_le16_ne _ _ _ _ (by omega) (by omega),
          get_u8_put_u8_ne _ _ _ _ (by omega)]
      exact get_u8_put_u8_same _ (wp + 64) 80 (by omega)
        (by simp only [put_le32_len, put_u8_len]; omega) (by omega) (by omega)
    have h65 : pe_checked_get_u8_typed (pe_checked_write_min64_dos_coff_typed d wp machine) (wp + 64 + 1) = 69 := by
      unfold pe_checked_write_min64_dos_coff_typed; dsimp only
      rw [get_u8_put_le16_ne _ _ _ _ (by omega) (by omega), get_u8_put_le16_ne _ _ _ _ (by omega) (by omega),
          get_u8_put_le16_ne _ _ _ _ (by omega) (by omega), get_u8_put_le16_ne _ _ _ _ (by omega) (by omega)]
      rw [show wp + 64 + 1 = wp + 65 by omega]
      exact get_u8_put_u8_same _ (wp + 65) 69 (by omega)
        (by simp only [put_le32_len, put_u8_len]; omega) (by omega) (by omega)
    have h66 : pe_checked_get_u8_typed (pe_checked_write_min64_dos_coff_typed d wp machine) (wp + 64 + 2) = 0 := by
      unfold pe_checked_write_min64_dos_coff_typed; dsimp only
      rw [get_u8_put_le16_ne _ _ _ _ (by omega) (by omega), get_u8_put_le16_ne _ _ _ _ (by omega) (by omega),
          get_u8_put_le16_ne _ _ _ _ (by omega) (by omega), get_u8_put_le16_ne _ _ _ _ (by omega) (by omega),
          get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
          get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega),
          get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]
      exact hzero _ (by omega) (by omega)
    have h67 : pe_checked_get_u8_typed (pe_checked_write_min64_dos_coff_typed d wp machine) (wp + 64 + 3) = 0 := by
      unfold pe_checked_write_min64_dos_coff_typed; dsimp only
      rw [get_u8_put_le16_ne _ _ _ _ (by omega) (by omega), get_u8_put_le16_ne _ _ _ _ (by omega) (by omega),
          get_u8_put_le16_ne _ _ _ _ (by omega) (by omega), get_u8_put_le16_ne _ _ _ _ (by omega) (by omega),
          get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
          get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega),
          get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]
      exact hzero _ (by omega) (by omega)
    simp only [h64, h65, h66, h67, ↓reduceDIte, decide_true]
  · unfold pe_checked_write_min64_dos_coff_typed; dsimp only
    rw [get_le16_put_le16_ne _ _ _ _ (by omega), get_le16_put_le16_ne _ _ _ _ (by omega),
        get_le16_put_le16_ne _ _ _ _ (by omega)]
    exact get_le16_put_le16_same _ (wp + 68) machine (by omega)
      (by simp only [put_le16_len, put_le32_len, put_u8_len]; omega) hmach.1 hmach.2
  · unfold pe_checked_write_min64_dos_coff_typed; dsimp only
    rw [get_le16_put_le16_ne _ _ _ _ (by omega), get_le16_put_le16_ne _ _ _ _ (by omega)]
    exact get_le16_put_le16_same _ (wp + 70) 1 (by omega)
      (by simp only [put_le16_len, put_le32_len, put_u8_len]; omega) (by omega) (by omega)
  · unfold pe_checked_write_min64_dos_coff_typed; dsimp only
    rw [get_le16_put_le16_ne _ _ _ _ (by omega)]
    exact get_le16_put_le16_same _ (wp + 84) 240 (by omega)
      (by simp only [put_le16_len, put_le32_len, put_u8_len]; omega) (by omega) (by omega)
  · unfold pe_checked_write_min64_dos_coff_typed; dsimp only
    exact get_le16_put_le16_same _ (wp + 86) 34 (by omega)
      (by simp only [put_le16_len, put_le32_len, put_u8_len]; omega) (by omega) (by omega)
  · intro j hj0 hj1
    unfold pe_checked_write_min64_dos_coff_typed; dsimp only
    rw [get_u8_put_le16_ne _ _ _ _ (by omega) (by omega), get_u8_put_le16_ne _ _ _ _ (by omega) (by omega),
        get_u8_put_le16_ne _ _ _ _ (by omega) (by omega), get_u8_put_le16_ne _ _ _ _ (by omega) (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact hzero j (by omega) hj1

private theorem write_min64_opt_spec (d1 : List Int) (wp : Int)
    (hwp0 : 0 ≤ wp) (hwp1 : wp + 1024 ≤ aU8VecLenTyped d1)
    (hzero : ∀ j : Int, wp + 88 ≤ j → j < wp + 1024 → pe_checked_get_u8_typed d1 j = 0) :
    let d2 := pe_checked_write_min64_opt_typed d1 wp
    aU8VecLenTyped d2 = aU8VecLenTyped d1 ∧
    (∀ j : Int, j < wp + 88 → pe_checked_get_u8_typed d2 j = pe_checked_get_u8_typed d1 j) ∧
    pe_checked_get_le32_typed d2 (wp + 104) = 4096 ∧
    pe_checked_get_le32_typed d2 (wp + 120) = 4096 ∧
    pe_checked_get_le32_typed d2 (wp + 124) = 512 ∧
    pe_checked_get_le32_typed d2 (wp + 144) = 8192 ∧
    pe_checked_get_le32_typed d2 (wp + 148) = 512 ∧
    pe_checked_get_le32_typed d2 (wp + 196) = 16 ∧
    (∀ j : Int, wp + 200 ≤ j → j < wp + 328 → pe_checked_get_u8_typed d2 j = 0) := by
  dsimp only
  have hlen : aU8VecLenTyped (pe_checked_write_min64_opt_typed d1 wp) = aU8VecLenTyped d1 := by
    unfold pe_checked_write_min64_opt_typed; dsimp only
    simp only [put_le16_len, put_le32_len, put_u8_len]
  refine And.intro hlen (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ ?_)))))))
  · intro j hj
    unfold pe_checked_write_min64_opt_typed; dsimp only
    repeat first | rw [get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega)]
                 | rw [get_u8_put_le16_ne _ _ _ _ (by omega) (by omega)]
                 | rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
  · unfold pe_checked_write_min64_opt_typed; dsimp only
    repeat first | rw [get_le32_put_le32_ne _ _ _ _ (by omega)]
                 | rw [get_le32_put_le16_ne _ _ _ _ (by omega)]
    exact get_le32_put_le32_same _ (wp + 104) 4096 (by omega)
      (by simp only [put_le32_len, put_le16_len, put_u8_len]; omega) (by omega) (by omega)
  · unfold pe_checked_write_min64_opt_typed; dsimp only
    repeat first | rw [get_le32_put_le32_ne _ _ _ _ (by omega)]
                 | rw [get_le32_put_le16_ne _ _ _ _ (by omega)]
    exact get_le32_put_le32_same _ (wp + 120) 4096 (by omega)
      (by simp only [put_le32_len, put_le16_len, put_u8_len]; omega) (by omega) (by omega)
  · unfold pe_checked_write_min64_opt_typed; dsimp only
    repeat first | rw [get_le32_put_le32_ne _ _ _ _ (by omega)]
                 | rw [get_le32_put_le16_ne _ _ _ _ (by omega)]
    exact get_le32_put_le32_same _ (wp + 124) 512 (by omega)
      (by simp only [put_le32_len, put_le16_len, put_u8_len]; omega) (by omega) (by omega)
  · unfold pe_checked_write_min64_opt_typed; dsimp only
    repeat first | rw [get_le32_put_le32_ne _ _ _ _ (by omega)]
                 | rw [get_le32_put_le16_ne _ _ _ _ (by omega)]
    exact get_le32_put_le32_same _ (wp + 144) 8192 (by omega)
      (by simp only [put_le32_len, put_le16_len, put_u8_len]; omega) (by omega) (by omega)
  · unfold pe_checked_write_min64_opt_typed; dsimp only
    repeat first | rw [get_le32_put_le32_ne _ _ _ _ (by omega)]
                 | rw [get_le32_put_le16_ne _ _ _ _ (by omega)]
    exact get_le32_put_le32_same _ (wp + 148) 512 (by omega)
      (by simp only [put_le32_len, put_le16_len, put_u8_len]; omega) (by omega) (by omega)
  · unfold pe_checked_write_min64_opt_typed; dsimp only
    exact get_le32_put_le32_same _ (wp + 196) 16 (by omega)
      (by simp only [put_le32_len, put_le16_len, put_u8_len]; omega) (by omega) (by omega)
  · intro j hj0 hj1
    unfold pe_checked_write_min64_opt_typed; dsimp only
    repeat first | rw [get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega)]
                 | rw [get_u8_put_le16_ne _ _ _ _ (by omega) (by omega)]
                 | rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact hzero j (by omega) (by omega)

private theorem write_min64_text_sec_spec (d2 : List Int) (wp code_len : Int)
    (hwp0 : 0 ≤ wp) (hwp1 : wp + 1024 ≤ aU8VecLenTyped d2) (hclen : 1 ≤ code_len ∧ code_len ≤ 512) :
    let d3 := pe_checked_write_min64_text_sec_typed d2 wp code_len
    aU8VecLenTyped d3 = aU8VecLenTyped d2 ∧
    (∀ j : Int, j < wp + 328 → pe_checked_get_u8_typed d3 j = pe_checked_get_u8_typed d2 j) ∧
    pe_checked_get_le32_typed d3 (wp + 336) = code_len ∧
    pe_checked_get_le32_typed d3 (wp + 340) = 4096 ∧
    pe_checked_get_le32_typed d3 (wp + 344) = 512 ∧
    pe_checked_get_le32_typed d3 (wp + 348) = 512 := by
  dsimp only
  have hlen : aU8VecLenTyped (pe_checked_write_min64_text_sec_typed d2 wp code_len) = aU8VecLenTyped d2 := by
    unfold pe_checked_write_min64_text_sec_typed; dsimp only
    simp only [put_le32_len, put_u8_len]
  refine And.intro hlen (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ ?_))))
  · intro j hj
    unfold pe_checked_write_min64_text_sec_typed; dsimp only
    repeat first | rw [get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega)]
                 | rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
  · unfold pe_checked_write_min64_text_sec_typed; dsimp only
    repeat rw [get_le32_put_le32_ne _ _ _ _ (by omega)]
    exact get_le32_put_le32_same _ (wp + 336) code_len (by omega)
      (by simp only [put_u8_len]; omega) (by omega) (by omega)
  · unfold pe_checked_write_min64_text_sec_typed; dsimp only
    repeat rw [get_le32_put_le32_ne _ _ _ _ (by omega)]
    exact get_le32_put_le32_same _ (wp + 340) 4096 (by omega)
      (by simp only [put_le32_len, put_u8_len]; omega) (by omega) (by omega)
  · unfold pe_checked_write_min64_text_sec_typed; dsimp only
    repeat rw [get_le32_put_le32_ne _ _ _ _ (by omega)]
    exact get_le32_put_le32_same _ (wp + 344) 512 (by omega)
      (by simp only [put_le32_len, put_u8_len]; omega) (by omega) (by omega)
  · unfold pe_checked_write_min64_text_sec_typed; dsimp only
    repeat rw [get_le32_put_le32_ne _ _ _ _ (by omega)]
    exact get_le32_put_le32_same _ (wp + 348) 512 (by omega)
      (by simp only [put_le32_len, put_u8_len]; omega) (by omega) (by omega)

/-- Theorem 18: Universal encode-then-validate round-trip for `pe-encode-min64-into` covering
    BOTH AMD64 (`0x8664 = 34404`) and ARM64 (`0xAA64 = 43620`), ANY valid `code` slice
    (`1 <= code_len <= 512`), ANY `dst` buffer & offset `wp` with `>= 1024` bytes available,
    ANY valid `flags` (`0..15`, including `flags = 15` with all 4 security checks active!),
    ANY `max_secs` (`1..96`), and ANY `max_img >= 8192`. -/
theorem pe_encode_min64_into_roundtrip_universal
    (machine : Int) (code : List Int) (code_pos code_len : Int)
    (dst : List Int) (wp flags max_secs max_img : Int) (m : List Int)
    (hmach : machine = 34404 ∨ machine = 43620)
    (hspan : pe_checked_check_span_typed (aU8VecLenTyped code) code_pos code_len = true)
    (hclen : 1 ≤ code_len ∧ code_len ≤ 512)
    (hwp0 : 0 ≤ wp) (hwp1 : wp + 1024 ≤ aU8VecLenTyped dst)
    (hflags : 0 ≤ flags ∧ flags ≤ 15)
    (hmsec : 1 ≤ max_secs ∧ max_secs ≤ 96)
    (hmimg : 8192 ≤ max_img)
    (hm : aI64VecLenTyped m ≥ 10) :
    let out := pe_checked_pe_encode_min64_into_typed machine code code_pos code_len dst wp
    let res := pe_checked_pe_validate_into_typed out wp (wp + 1024) flags max_secs max_img m
    aU8VecLenTyped out = aU8VecLenTyped dst ∧
    pe_checked_pe_has_magic_p_typed out wp (wp + 1024) = true ∧
    pe_checked_pe_validate_typed out wp (wp + 1024) flags max_secs max_img = 1024 ∧
    pe_checked_pe_valid_p_typed out wp (wp + 1024) flags max_secs max_img = true ∧
    res = pe_checked_meta_write_typed m 1024 1 machine 1 4096 8192 512 33120 1024 64 := by
  have hdst_nn : 0 ≤ aU8VecLenTyped dst := u8Len_nonneg dst
  have hchk : pe_checked_pe_encode_min64_check_typed machine code_len (aU8VecLenTyped dst) wp = 1024 :=
    (pe_encode_min64_size_and_check_spec machine code_len (aU8VecLenTyped dst) wp).2.2.2.mpr
      ⟨hmach, hclen.1, hclen.2, hdst_nn, hwp0, by omega, by omega⟩
  have hout_eq : pe_checked_pe_encode_min64_into_typed machine code code_pos code_len dst wp =
      pe_checked_copy_u8_loop_typed
        (pe_checked_write_min64_text_sec_typed
          (pe_checked_write_min64_opt_typed
            (pe_checked_write_min64_dos_coff_typed
              (pe_checked_zero_range_loop_typed dst wp 0 1024 1024 (by omega))
              wp machine)
            wp)
          wp code_len)
        (wp + 512) code code_pos 0 code_len code_len (by omega) := by
    unfold pe_checked_pe_encode_min64_into_typed
    simp only [hspan, Bool.not_true, Bool.false_eq_true, hchk,
               show ¬ ((1024 : Int) < 0) by omega, decide_false, ↓reduceDIte]
  dsimp only
  rw [hout_eq]
  generalize hd0_def : pe_checked_zero_range_loop_typed dst wp 0 1024 1024 (by omega) = d0
  have hd0_len : aU8VecLenTyped d0 = aU8VecLenTyped dst := by
    rw [← hd0_def]; exact zero_range_loop_len dst wp 0 1024 1024 (by omega)
  have hd0_zero : ∀ j : Int, wp ≤ j → j < wp + 1024 → pe_checked_get_u8_typed d0 j = 0 := by
    intro j hj0 hj1; rw [← hd0_def]
    rw [zero_range_loop_get_u8 dst wp 0 1024 1024 (by omega) (by omega) hwp0 hwp1 (by omega) j]
    exact ite_true_eq (by omega)
  have hs1 := write_min64_dos_coff_spec d0 wp machine hwp0 (by rw [hd0_len]; exact hwp1) (by omega) hd0_zero
  dsimp only at hs1
  generalize hd1_def : pe_checked_write_min64_dos_coff_typed d0 wp machine = d1 at hs1 ⊢
  have hs2 := write_min64_opt_spec d1 wp hwp0 (by rw [hs1.1, hd0_len]; exact hwp1) hs1.2.2.2.2.2.2.2.2
  dsimp only at hs2
  generalize hd2_def : pe_checked_write_min64_opt_typed d1 wp = d2 at hs2 ⊢
  have hs3 := write_min64_text_sec_spec d2 wp code_len hwp0 (by rw [hs2.1, hs1.1, hd0_len]; exact hwp1) hclen
  dsimp only at hs3
  generalize hd3_def : pe_checked_write_min64_text_sec_typed d2 wp code_len = d3 at hs3 ⊢
  generalize hout_def : pe_checked_copy_u8_loop_typed d3 (wp + 512) code code_pos 0 code_len code_len (by omega) = out
  have hout_len : aU8VecLenTyped out = aU8VecLenTyped dst := by
    rw [← hout_def, copy_u8_loop_len, hs3.1, hs2.1, hs1.1, hd0_len]
  have hout_lt512 : ∀ j : Int, j < wp + 512 →
      pe_checked_get_u8_typed out j = pe_checked_get_u8_typed d3 j := by
    intro j hj; rw [← hout_def]
    exact copy_u8_loop_get_u8_outside d3 (wp + 512) code code_pos 0 code_len code_len (by omega) j (Or.inl (by omega))
  have hout_lt328 : ∀ j : Int, j < wp + 328 →
      pe_checked_get_u8_typed out j = pe_checked_get_u8_typed d2 j := fun j hj => by
    rw [hout_lt512 j (by omega), hs3.2.1 j hj]
  have hout_lt88 : ∀ j : Int, j < wp + 88 →
      pe_checked_get_u8_typed out j = pe_checked_get_u8_typed d1 j := fun j hj => by
    rw [hout_lt328 j (by omega), hs2.2.1 j hj]
  have hb_mz0 : pe_checked_get_u8_typed out wp = 77 := by rw [hout_lt88 _ (by omega)]; exact hs1.2.1
  have hb_mz1 : pe_checked_get_u8_typed out (wp + 1) = 90 := by rw [hout_lt88 _ (by omega)]; exact hs1.2.2.1
  have hb_lf : pe_checked_get_le32_typed out (wp + 60) = 64 := by
    have hd1_lf : pe_checked_get_le32_typed d1 (wp + 60) = 64 := by
      rw [<- hd1_def]; unfold pe_checked_write_min64_dos_coff_typed; dsimp only
      rw [get_le32_put_le16_ne _ _ _ _ (by omega), get_le32_put_le16_ne _ _ _ _ (by omega),
          get_le32_put_le16_ne _ _ _ _ (by omega), get_le32_put_le16_ne _ _ _ _ (by omega),
          get_le32_put_u8_ne _ _ _ _ (by omega), get_le32_put_u8_ne _ _ _ _ (by omega)]
      rw [get_le32_put_le32_same _ (wp + 60) _ (by omega)
        (by simp only [put_u8_len, hd0_len]; omega) (by omega) (by omega)]
    unfold pe_checked_get_le32_typed
    rw [hout_lt88 _ (by omega), hout_lt88 _ (by omega), hout_lt88 _ (by omega), hout_lt88 _ (by omega)]
    exact hd1_lf
  have hb_sig : pe_checked_pe_sig_ok_p_typed out (wp + 64) = true := by
    unfold pe_checked_pe_sig_ok_p_typed
    rw [hout_lt88 _ (by omega), hout_lt88 _ (by omega), hout_lt88 _ (by omega), hout_lt88 _ (by omega)]
    exact hs1.2.2.2.1
  have hb_mach : pe_checked_get_le16_typed out (wp + 64 + 4) = machine := by
    rw [show wp + 64 + 4 = wp + 68 by omega]
    unfold pe_checked_get_le16_typed
    rw [hout_lt88 _ (by omega), hout_lt88 _ (by omega)]
    exact hs1.2.2.2.2.1
  have hb_nsects : pe_checked_get_le16_typed out (wp + 64 + 4 + 2) = 1 := by
    rw [show wp + 64 + 4 + 2 = wp + 70 by omega]
    unfold pe_checked_get_le16_typed
    rw [hout_lt88 _ (by omega), hout_lt88 _ (by omega)]
    exact hs1.2.2.2.2.2.1
  have hb_optsz : pe_checked_get_le16_typed out (wp + 64 + 4 + 16) = 240 := by
    rw [show wp + 64 + 4 + 16 = wp + 84 by omega]
    unfold pe_checked_get_le16_typed
    rw [hout_lt88 _ (by omega), hout_lt88 _ (by omega)]
    exact hs1.2.2.2.2.2.2.1
  have hb_coff_chars : pe_checked_get_le16_typed out (wp + 64 + 4 + 18) = 34 := by
    rw [show wp + 64 + 4 + 18 = wp + 86 by omega]
    unfold pe_checked_get_le16_typed
    rw [hout_lt88 _ (by omega), hout_lt88 _ (by omega)]
    exact hs1.2.2.2.2.2.2.2.1
  have hb_magic : pe_checked_get_le16_typed out (wp + 64 + 24) = 523 := by
    have hd2_mag : pe_checked_get_le16_typed d2 (wp + 88) = 523 := by
      rw [<- hd2_def]; unfold pe_checked_write_min64_opt_typed; dsimp only
      repeat first | rw [get_le16_put_le32_ne _ _ _ _ (by omega)]
                   | rw [get_le16_put_le16_ne _ _ _ _ (by omega)]
                   | rw [get_le16_put_u8_ne _ _ _ _ (by omega)]
      rw [get_le16_put_le16_same d1 (wp + 88) _ (by omega)
        (by rw [hs1.1, hd0_len]; omega) (by omega) (by omega)]
    rw [show wp + 64 + 24 = wp + 88 by omega]
    unfold pe_checked_get_le16_typed
    rw [hout_lt328 _ (by omega), hout_lt328 _ (by omega)]
    exact hd2_mag
  have hb_entry : pe_checked_get_le32_typed out (wp + 64 + 24 + 16) = 4096 := by
    rw [show wp + 64 + 24 + 16 = wp + 104 by omega]
    unfold pe_checked_get_le32_typed
    rw [hout_lt328 _ (by omega), hout_lt328 _ (by omega), hout_lt328 _ (by omega), hout_lt328 _ (by omega)]
    exact hs2.2.2.1
  have hb_salign : pe_checked_get_le32_typed out (wp + 64 + 24 + 32) = 4096 := by
    rw [show wp + 64 + 24 + 32 = wp + 120 by omega]
    unfold pe_checked_get_le32_typed
    rw [hout_lt328 _ (by omega), hout_lt328 _ (by omega), hout_lt328 _ (by omega), hout_lt328 _ (by omega)]
    exact hs2.2.2.2.1
  have hb_falign : pe_checked_get_le32_typed out (wp + 64 + 24 + 36) = 512 := by
    rw [show wp + 64 + 24 + 36 = wp + 124 by omega]
    unfold pe_checked_get_le32_typed
    rw [hout_lt328 _ (by omega), hout_lt328 _ (by omega), hout_lt328 _ (by omega), hout_lt328 _ (by omega)]
    exact hs2.2.2.2.2.1
  have hb_szimg : pe_checked_get_le32_typed out (wp + 64 + 24 + 56) = 8192 := by
    rw [show wp + 64 + 24 + 56 = wp + 144 by omega]
    unfold pe_checked_get_le32_typed
    rw [hout_lt328 _ (by omega), hout_lt328 _ (by omega), hout_lt328 _ (by omega), hout_lt328 _ (by omega)]
    exact hs2.2.2.2.2.2.1
  have hb_szhdr : pe_checked_get_le32_typed out (wp + 64 + 24 + 60) = 512 := by
    rw [show wp + 64 + 24 + 60 = wp + 148 by omega]
    unfold pe_checked_get_le32_typed
    rw [hout_lt328 _ (by omega), hout_lt328 _ (by omega), hout_lt328 _ (by omega), hout_lt328 _ (by omega)]
    exact hs2.2.2.2.2.2.2.1
  have hb_dll : pe_checked_get_le16_typed out (wp + 64 + 24 + 70) = 33120 := by
    have hd2_dll : pe_checked_get_le16_typed d2 (wp + 158) = 33120 := by
      rw [<- hd2_def]; unfold pe_checked_write_min64_opt_typed; dsimp only
      rw [get_le16_put_le32_ne _ _ _ _ (by omega)]
      rw [get_le16_put_le16_same _ (wp + 158) _ (by omega)
        (by simp only [put_le32_len, put_le16_len, put_u8_len, hs1.1, hd0_len]; omega) (by omega) (by omega)]
    rw [show wp + 64 + 24 + 70 = wp + 158 by omega]
    unfold pe_checked_get_le16_typed
    rw [hout_lt328 _ (by omega), hout_lt328 _ (by omega)]
    exact hd2_dll
  have hb_ndirs : pe_checked_get_le32_typed out (wp + 64 + 24 + 108) = 16 := by
    rw [show wp + 64 + 24 + 108 = wp + 196 by omega]
    unfold pe_checked_get_le32_typed
    rw [hout_lt328 _ (by omega), hout_lt328 _ (by omega), hout_lt328 _ (by omega), hout_lt328 _ (by omega)]
    exact hs2.2.2.2.2.2.2.2.1
  have hb_vsz : pe_checked_get_le32_typed out (wp + 328 + 8) = code_len := by
    rw [show wp + 328 + 8 = wp + 336 by omega]
    unfold pe_checked_get_le32_typed
    rw [hout_lt512 _ (by omega), hout_lt512 _ (by omega), hout_lt512 _ (by omega), hout_lt512 _ (by omega)]
    exact hs3.2.2.1
  have hb_va : pe_checked_get_le32_typed out (wp + 328 + 12) = 4096 := by
    rw [show wp + 328 + 12 = wp + 340 by omega]
    unfold pe_checked_get_le32_typed
    rw [hout_lt512 _ (by omega), hout_lt512 _ (by omega), hout_lt512 _ (by omega), hout_lt512 _ (by omega)]
    exact hs3.2.2.2.1
  have hb_rsz : pe_checked_get_le32_typed out (wp + 328 + 16) = 512 := by
    rw [show wp + 328 + 16 = wp + 344 by omega]
    unfold pe_checked_get_le32_typed
    rw [hout_lt512 _ (by omega), hout_lt512 _ (by omega), hout_lt512 _ (by omega), hout_lt512 _ (by omega)]
    exact hs3.2.2.2.2.1
  have hb_rptr : pe_checked_get_le32_typed out (wp + 328 + 20) = 512 := by
    rw [show wp + 328 + 20 = wp + 348 by omega]
    unfold pe_checked_get_le32_typed
    rw [hout_lt512 _ (by omega), hout_lt512 _ (by omega), hout_lt512 _ (by omega), hout_lt512 _ (by omega)]
    exact hs3.2.2.2.2.2
  have hb_chars : pe_checked_get_le32_typed out (wp + 328 + 36) = 1610612768 := by
    have hd3_chars : pe_checked_get_le32_typed d3 (wp + 364) = 1610612768 := by
      rw [<- hd3_def]; unfold pe_checked_write_min64_text_sec_typed; dsimp only
      rw [get_le32_put_le32_same _ (wp + 364) _ (by omega)
        (by simp only [put_le32_len, put_u8_len, hs2.1, hs1.1, hd0_len]; omega) (by omega) (by omega)]
    rw [show wp + 328 + 36 = wp + 364 by omega]
    unfold pe_checked_get_le32_typed
    rw [hout_lt512 _ (by omega), hout_lt512 _ (by omega), hout_lt512 _ (by omega), hout_lt512 _ (by omega)]
    exact hd3_chars
  have hdd_zero : ∀ k : Int, 0 ≤ k → k < 16 →
      pe_checked_get_le32_typed out (wp + 200 + k * 8 + 4) = 0 := by
    intro k hk0 hk1
    unfold pe_checked_get_le32_typed
    rw [hout_lt328 _ (by omega), hout_lt328 _ (by omega), hout_lt328 _ (by omega), hout_lt328 _ (by omega),
        hs2.2.2.2.2.2.2.2.2 _ (by omega) (by omega), hs2.2.2.2.2.2.2.2.2 _ (by omega) (by omega),
        hs2.2.2.2.2.2.2.2.2 _ (by omega) (by omega), hs2.2.2.2.2.2.2.2.2 _ (by omega) (by omega)]
    rfl
  have hdd1 : pe_checked_scan_ddirs_typed out wp (wp + 200) 16 1024 8192 1024 = 1024 := by
    have hsp := pe_scan_ddirs_sound out wp (wp + 200) 16 1024 8192 1024 (by omega) (by omega)
    dsimp only at hsp
    have hne7 : pe_checked_scan_ddirs_typed out wp (wp + 200) 16 1024 8192 1024 ≠ -7 := by
      intro h7
      have ⟨k, hk0, hk1, hszne, _⟩ := hsp.1.mp h7
      exact hszne (hdd_zero k hk0 hk1)
    rcases hsp.2.2.1 with hge | h7
    · have ⟨hlo, hhi⟩ := hsp.2.1 hge; omega
    · exact absurd h7 hne7
  have hval_any : ∀ m' : List Int, aI64VecLenTyped m' ≥ 10 →
      pe_checked_pe_validate_into_typed out wp (wp + 1024) flags max_secs max_img m' =
        pe_checked_meta_write_typed m' 1024 1 machine 1 4096 8192 512 33120 1024 64 := by
    intro m' hm'
    have hdc0 : pe_checked_validate_dos_coff_typed out wp 1024 max_secs = 0 :=
      (pe_validate_dos_sig_coff_errors out wp 1024 max_secs).2.2.2.mpr
        ⟨by omega, hb_mz0, hb_mz1, by rw [hb_lf]; omega, by rw [hb_lf]; omega,
         by rw [hb_lf]; omega, by rw [hb_lf]; rfl, by rw [hb_lf]; exact hb_sig,
         by rw [hb_lf, hb_nsects]; omega, by rw [hb_lf, hb_nsects]; omega,
         by rw [hb_lf, hb_optsz]; omega, by rw [hb_lf, hb_optsz, hb_nsects]; omega⟩
    have hopt0 : pe_checked_validate_opt_hdr_typed out (wp + 64 + 24) 240 368 1024 flags max_img = 0 := by
      refine (pe_validate_opt_hdr_spec out (wp + 64 + 24) 240 368 1024 flags max_img).2.1.mpr ?_
      rw [hb_magic]
      simp only [decide_true, ↓reduceIte]
      rw [hb_entry, hb_salign, hb_falign, hb_szimg, hb_szhdr, hb_ndirs]
      refine ⟨Or.inr trivial, fun _ => by omega, fun h => by omega, by omega, by omega, by decide,
              by decide, by decide, by omega, hmimg, by decide, by omega, by omega, by omega,
              by decide, fun _ => by omega, by omega, by omega⟩
    have hsec1 : pe_checked_scan_secs_typed out (wp + 328) 1 1024 flags 4096 512 8192 512 = 1024 := by
      unfold pe_checked_scan_secs_typed
      simp only [show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte]
      rw [pe_checked_scan_secs_loop_typed]
      simp only [show ¬ ((0 : Int) ≥ 1) by omega, show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte]
      have hone : pe_checked_validate_one_sec_typed out (wp + 328 + 0 * 40) 1024 flags 4096 512 8192 512 512 = 1024 := by
        rw [show wp + 328 + 0 * 40 = wp + 328 by omega]
        unfold pe_checked_validate_one_sec_typed
        dsimp only
        rw [hb_vsz, hb_va, hb_rsz, hb_rptr, hb_chars]
        have hvsp : pe_checked_max_i64_typed code_len 512 = 512 := by
          unfold pe_checked_max_i64_typed; simp only [show ¬ (code_len > 512) by omega, ↓reduceDIte]
        rw [hvsp]
        have hwx0 : (Int.fmod (Int.fdiv (1610612768 : Int) 2147483648) 2 = 1) = False := by decide
        simp only [show ¬ ((4096 : Int) < 512) by omega, show pe_checked_aligned_p_typed 4096 4096 = true by decide,
                   Bool.not_true, show ¬ ((4096 : Int) ≥ 8192) by omega, show ¬ ((512 : Int) > 8192 - 4096) by omega,
                   show (512 : Int) > 0 by omega, show ¬ ((512 : Int) < 512) by omega,
                   show pe_checked_aligned_p_typed 512 512 = true by decide,
                   show ¬ ((4096 : Int) < 4096) by omega,
                   show ¬ ((512 : Int) > 1024) by omega, show ¬ ((512 : Int) > 1024 - 512) by omega,
                   hwx0, decide_false, Bool.and_false, Bool.false_and, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
        decide
      rw [hone]
      simp only [show ¬ ((1024 : Int) < 0) by omega, ↓reduceDIte]
      rw [pe_checked_scan_secs_loop_typed]
      simp only [show (0 : Int) + 1 ≥ 1 by omega, ↓reduceDIte]
    have hov0 : pe_checked_check_overlaps_typed out (wp + 328) 1 = 0 := by
      unfold pe_checked_check_overlaps_typed
      simp only [show (1 : Int) ≤ 1 by omega, ↓reduceDIte]
    unfold pe_checked_pe_validate_into_typed
    have harg_f :
        (if _h : (!(pe_checked_check_bounds_typed (aU8VecLenTyped out) wp (wp + 1024))) then true
         else if _h : (!(pe_checked_pe_flags_valid_p_typed flags)) then true
         else if _h : max_secs < 1 then true
         else if _h : max_secs > 96 then true
         else decide (max_img < 4096)) = false := by
      unfold pe_checked_check_bounds_typed pe_checked_pe_flags_valid_p_typed
      rw [hout_len]
      have hb : ((((decide (aU8VecLenTyped dst ≥ 0)) && (decide (wp ≥ 0))) &&
                  (decide (wp ≤ wp + 1024))) && (decide (wp + 1024 ≤ aU8VecLenTyped dst))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      have hf : ((decide (flags ≥ 0)) && (decide (flags ≤ 15))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [hb, hf, Bool.not_true, Bool.false_eq_true, show ¬ (max_secs < 1) by omega,
                 show ¬ (max_secs > 96) by omega, show ¬ (max_img < 4096) by omega,
                 decide_false, ↓reduceDIte]
    simp only [show ¬ (aI64VecLenTyped m' < 10) by omega, harg_f, Bool.false_eq_true,
               show wp + 1024 - wp = 1024 by omega, hdc0, show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
    rw [hb_lf, hb_nsects, hb_optsz]
    rw [show 64 + 24 + 240 + 1 * 40 = (368 : Int) by omega, hopt0]
    simp only [show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
    unfold pe_checked_validate_pe_body_typed
    dsimp only
    rw [hb_mach, hb_nsects, hb_optsz, hb_coff_chars, hb_magic]
    simp only [decide_true, ↓reduceDIte]
    rw [hb_entry, hb_salign, hb_falign, hb_szimg, hb_szhdr, hb_dll, hb_ndirs]
    rw [show wp + 64 + 24 + 240 = wp + 328 by omega, hsec1,
        show wp + 64 + 24 + 112 = wp + 200 by omega]
    simp only [show ¬ ((1024 : Int) < 0) by omega, ↓reduceDIte]
    rw [hov0]
    simp only [show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
    rw [hdd1]
    have hcc0 : (Int.fmod (34 : Int) 2 = 1) = False := by decide
    have hnx0 : (Int.fmod (Int.fdiv (33120 : Int) 64) 2 = 1) = True := by decide
    have hnx1 : (Int.fmod (Int.fdiv (33120 : Int) 256) 2 = 1) = True := by decide
    simp only [show ¬ ((1024 : Int) < 0) by omega, hcc0, hnx0, hnx1, decide_true, decide_false, Bool.not_true,
               Bool.or_self, Bool.and_false, show ¬ ((1024 : Int) < 1024) by omega,
               Bool.false_eq_true, ↓reduceDIte]
  have hres_m := hval_any m hm
  have hnew_len : aI64VecLenTyped pe_checked_pe_meta_new_typed ≥ 10 := by
    rw [(pe_meta_new_and_rc_spec []).1]; omega
  have hval_rc : pe_checked_pe_validate_typed out wp (wp + 1024) flags max_secs max_img = 1024 := by
    unfold pe_checked_pe_validate_typed
    rw [hval_any pe_checked_pe_meta_new_typed hnew_len]
    exact (meta_write_len_and_slot0 pe_checked_pe_meta_new_typed 1024 1 machine 1 4096 8192 512 33120 1024 64 hnew_len).2.2
  have hvalid : pe_checked_pe_valid_p_typed out wp (wp + 1024) flags max_secs max_img = true := by
    unfold pe_checked_pe_valid_p_typed; rw [hval_rc]; decide
  have hmag : pe_checked_pe_has_magic_p_typed out wp (wp + 1024) = true :=
    ((pe_validate_wrapper_equiv out wp (wp + 1024) flags max_secs max_img).2.2 hvalid).2.2
  exact ⟨hout_len, hmag, hval_rc, hvalid, hres_m⟩

/-- Theorem 19: Complete specification of `pe-err-msg` for every error code `-1..-12`
    (all non-empty and pairwise distinct) plus the universal `"pe: ok"` fallback. -/
theorem pe_err_msg_complete_spec (r : Int) :
    pe_checked_pe_err_msg_typed (-1) = [112, 101, 58, 32, 98, 97, 100, 32, 97, 114, 103, 115, 44, 32, 98, 111, 117, 110, 100, 115, 44, 32, 102, 108, 97, 103, 115, 44, 32, 99, 97, 112, 115, 44, 32, 111, 114, 32, 109, 101, 116, 97] ∧
    pe_checked_pe_err_msg_typed (-2) = [112, 101, 58, 32, 116, 114, 117, 110, 99, 97, 116, 101, 100, 32, 111, 114, 32, 105, 110, 118, 97, 108, 105, 100, 32, 68, 79, 83, 32, 77, 90, 32, 104, 101, 97, 100, 101, 114, 32, 111, 114, 32, 101, 95, 108, 102, 97, 110, 101, 119] ∧
    pe_checked_pe_err_msg_typed (-3) = [112, 101, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 80, 69, 32, 115, 105, 103, 110, 97, 116, 117, 114, 101] ∧
    pe_checked_pe_err_msg_typed (-4) = [112, 101, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 67, 79, 70, 70, 32, 102, 105, 108, 101, 32, 104, 101, 97, 100, 101, 114, 32, 111, 114, 32, 115, 101, 99, 116, 105, 111, 110, 32, 116, 97, 98, 108, 101, 32, 98, 111, 117, 110, 100, 115] ∧
    pe_checked_pe_err_msg_typed (-5) = [112, 101, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 80, 69, 51, 50, 47, 80, 69, 51, 50, 43, 32, 111, 112, 116, 105, 111, 110, 97, 108, 32, 104, 101, 97, 100, 101, 114] ∧
    pe_checked_pe_err_msg_typed (-6) = [112, 101, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 115, 101, 99, 116, 105, 111, 110, 32, 104, 101, 97, 100, 101, 114, 32, 97, 108, 105, 103, 110, 109, 101, 110, 116, 32, 111, 114, 32, 98, 111, 117, 110, 100, 115] ∧
    pe_checked_pe_err_msg_typed (-7) = [112, 101, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 100, 97, 116, 97, 32, 100, 105, 114, 101, 99, 116, 111, 114, 121, 32, 98, 111, 117, 110, 100, 115] ∧
    pe_checked_pe_err_msg_typed (-8) = [112, 101, 58, 32, 87, 43, 88, 32, 115, 101, 99, 116, 105, 111, 110, 32, 102, 111, 114, 98, 105, 100, 100, 101, 110, 32, 117, 110, 100, 101, 114, 32, 70, 76, 65, 71, 45, 70, 79, 82, 66, 73, 68, 45, 87, 88] ∧
    pe_checked_pe_err_msg_typed (-9) = [112, 101, 58, 32, 109, 105, 115, 115, 105, 110, 103, 32, 78, 88, 32, 111, 114, 32, 65, 83, 76, 82, 32, 117, 110, 100, 101, 114, 32, 70, 76, 65, 71, 45, 82, 69, 81, 85, 73, 82, 69, 45, 78, 88, 45, 65, 83, 76, 82] ∧
    pe_checked_pe_err_msg_typed (-10) = [112, 101, 58, 32, 111, 118, 101, 114, 108, 97, 112, 112, 105, 110, 103, 32, 115, 101, 99, 116, 105, 111, 110, 32, 118, 105, 114, 116, 117, 97, 108, 32, 111, 114, 32, 114, 97, 119, 32, 114, 97, 110, 103, 101, 115] ∧
    pe_checked_pe_err_msg_typed (-11) = [112, 101, 58, 32, 116, 114, 97, 105, 108, 105, 110, 103, 32, 111, 118, 101, 114, 108, 97, 121, 32, 102, 111, 114, 98, 105, 100, 100, 101, 110, 32, 117, 110, 100, 101, 114, 32, 70, 76, 65, 71, 45, 70, 79, 82, 66, 73, 68, 45, 79, 86, 69, 82, 76, 65, 89] ∧
    pe_checked_pe_err_msg_typed (-12) = [112, 101, 58, 32, 101, 110, 99, 111, 100, 101, 114, 32, 100, 101, 115, 116, 105, 110, 97, 116, 105, 111, 110, 32, 98, 117, 102, 102, 101, 114, 32, 116, 111, 111, 32, 115, 109, 97, 108, 108] ∧
    ((r < -12 ∨ r ≥ 0) → pe_checked_pe_err_msg_typed r = [112, 101, 58, 32, 111, 107]) := by
  refine ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, ?_⟩
  intro hr
  unfold pe_checked_pe_err_msg_typed
  simp only [show r ≠ -1 by omega, show r ≠ -2 by omega, show r ≠ -3 by omega,
             show r ≠ -4 by omega, show r ≠ -5 by omega, show r ≠ -6 by omega,
             show r ≠ -7 by omega, show r ≠ -8 by omega, show r ≠ -9 by omega,
             show r ≠ -10 by omega, show r ≠ -11 by omega, show r ≠ -12 by omega, ↓reduceDIte]

/-- Theorem 20: Universal end-to-end positive composition theorem for `pe-validate-into`,
    `pe-validate`, and `pe-valid?` when all validation stages pass. -/
theorem pe_validate_into_complete_success_spec
    (buf : List Int) (pos end_v flags max_secs max_img : Int) (m : List Int)
    (hm : aI64VecLenTyped m ≥ 10)
    (hbounds : 0 ≤ pos ∧ pos ≤ end_v ∧ end_v ≤ aU8VecLenTyped buf)
    (hflags : 0 ≤ flags ∧ flags ≤ 15)
    (hmsec : 1 ≤ max_secs ∧ max_secs ≤ 96)
    (hmimg : 4096 ≤ max_img)
    (hdc : pe_checked_validate_dos_coff_typed buf pos (end_v - pos) max_secs = 0)
    (hopt : let lf := pe_checked_get_le32_typed buf (pos + 60)
            let coff_off := pos + lf + 4
            let nsects := pe_checked_get_le16_typed buf (coff_off + 2)
            let opt_sz := pe_checked_get_le16_typed buf (coff_off + 16)
            pe_checked_validate_opt_hdr_typed buf (pos + lf + 24) opt_sz
              (lf + 24 + opt_sz + nsects * 40) (end_v - pos) flags max_img = 0)
    (hsec : let lf := pe_checked_get_le32_typed buf (pos + 60)
            let coff_off := pos + lf + 4
            let opt_off := pos + lf + 24
            pe_checked_scan_secs_typed buf (opt_off + pe_checked_get_le16_typed buf (coff_off + 16))
              (pe_checked_get_le16_typed buf (coff_off + 2)) (end_v - pos) flags
              (pe_checked_get_le32_typed buf (opt_off + 32))
              (pe_checked_get_le32_typed buf (opt_off + 36))
              (pe_checked_get_le32_typed buf (opt_off + 56))
              (pe_checked_get_le32_typed buf (opt_off + 60)) ≥ 0)
    (hov : let lf := pe_checked_get_le32_typed buf (pos + 60)
           let coff_off := pos + lf + 4
           let opt_off := pos + lf + 24
           pe_checked_check_overlaps_typed buf (opt_off + pe_checked_get_le16_typed buf (coff_off + 16))
             (pe_checked_get_le16_typed buf (coff_off + 2)) ≥ 0)
    (hdd : let lf := pe_checked_get_le32_typed buf (pos + 60)
           let coff_off := pos + lf + 4
           let opt_off := pos + lf + 24
           let p64 := decide (pe_checked_get_le16_typed buf opt_off = 523)
           let sec_rc := pe_checked_scan_secs_typed buf (opt_off + pe_checked_get_le16_typed buf (coff_off + 16))
             (pe_checked_get_le16_typed buf (coff_off + 2)) (end_v - pos) flags
             (pe_checked_get_le32_typed buf (opt_off + 32))
             (pe_checked_get_le32_typed buf (opt_off + 36))
             (pe_checked_get_le32_typed buf (opt_off + 56))
             (pe_checked_get_le32_typed buf (opt_off + 60))
           pe_checked_scan_ddirs_typed buf pos (opt_off + if p64 then 112 else 96)
             (pe_checked_get_le32_typed buf (opt_off + if p64 then 108 else 92))
             (end_v - pos) (pe_checked_get_le32_typed buf (opt_off + 56)) sec_rc ≥ 0)
    (hnx : let lf := pe_checked_get_le32_typed buf (pos + 60)
           let coff_chars := pe_checked_get_le16_typed buf (pos + lf + 4 + 18)
           let dll_chars := pe_checked_get_le16_typed buf (pos + lf + 24 + 70)
           ¬ (pe_checked_flag_set_p_typed flags 4 = true ∧
              (Int.fmod coff_chars 2 = 1 ∨
               Int.fmod (Int.fdiv dll_chars 64) 2 ≠ 1 ∨
               Int.fmod (Int.fdiv dll_chars 256) 2 ≠ 1)))
    (hnov : let lf := pe_checked_get_le32_typed buf (pos + 60)
            let coff_off := pos + lf + 4
            let opt_off := pos + lf + 24
            let p64 := decide (pe_checked_get_le16_typed buf opt_off = 523)
            let sec_rc := pe_checked_scan_secs_typed buf (opt_off + pe_checked_get_le16_typed buf (coff_off + 16))
              (pe_checked_get_le16_typed buf (coff_off + 2)) (end_v - pos) flags
              (pe_checked_get_le32_typed buf (opt_off + 32))
              (pe_checked_get_le32_typed buf (opt_off + 36))
              (pe_checked_get_le32_typed buf (opt_off + 56))
              (pe_checked_get_le32_typed buf (opt_off + 60))
            let dd_rc := pe_checked_scan_ddirs_typed buf pos (opt_off + if p64 then 112 else 96)
              (pe_checked_get_le32_typed buf (opt_off + if p64 then 108 else 92))
              (end_v - pos) (pe_checked_get_le32_typed buf (opt_off + 56)) sec_rc
            ¬ (pe_checked_flag_set_p_typed flags 8 = true ∧ dd_rc < end_v - pos)) :
    pe_checked_pe_validate_typed buf pos end_v flags max_secs max_img = end_v - pos ∧
    pe_checked_pe_valid_p_typed buf pos end_v flags max_secs max_img = true ∧
    aI64VecRefTyped (pe_checked_pe_validate_into_typed buf pos end_v flags max_secs max_img m) 0 = end_v - pos := by
  have hlen0 : 0 ≤ aU8VecLenTyped buf := u8Len_nonneg buf
  have harg_f :
      (if _h : (!(pe_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v)) then true
       else if _h : (!(pe_checked_pe_flags_valid_p_typed flags)) then true
       else if _h : max_secs < 1 then true
       else if _h : max_secs > 96 then true
       else decide (max_img < 4096)) = false := by
    unfold pe_checked_check_bounds_typed pe_checked_pe_flags_valid_p_typed
    have hb : ((((decide (aU8VecLenTyped buf ≥ 0)) && (decide (pos ≥ 0))) &&
                (decide (pos ≤ end_v))) && (decide (end_v ≤ aU8VecLenTyped buf))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hf : ((decide (flags ≥ 0)) && (decide (flags ≤ 15))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [hb, hf, Bool.not_true, Bool.false_eq_true, show ¬ (max_secs < 1) by omega,
               show ¬ (max_secs > 96) by omega, show ¬ (max_img < 4096) by omega,
               decide_false, ↓reduceDIte]
  have hinto_eq : ∀ m' : List Int, aI64VecLenTyped m' ≥ 10 →
      pe_checked_pe_validate_into_typed buf pos end_v flags max_secs max_img m' =
        pe_checked_validate_pe_body_typed buf pos (end_v - pos) flags
          (pe_checked_get_le32_typed buf (pos + 60)) m' := by
    intro m' hm'
    unfold pe_checked_pe_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped m' < 10) by omega, harg_f, Bool.false_eq_true,
               hdc, show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
    rw [hopt]
    simp only [show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
  have hslot0 : ∀ m' : List Int, aI64VecLenTyped m' ≥ 10 →
      aI64VecRefTyped (pe_checked_pe_validate_into_typed buf pos end_v flags max_secs max_img m') 0 = end_v - pos ∧
      aI64VecLenTyped (pe_checked_pe_validate_into_typed buf pos end_v flags max_secs max_img m') = aI64VecLenTyped m' := by
    intro m' hm'
    rw [hinto_eq m' hm']
    have hbd := (pe_nx_aslr_and_overlay_policy_spec buf pos (end_v - pos) flags
      (pe_checked_get_le32_typed buf (pos + 60)) m' hm' hsec hov hdd).2.2 hnx hnov
    rw [hbd]
    unfold pe_checked_meta_write_typed
    simp only [show ¬ (aI64VecLenTyped m' < 10) by omega, ↓reduceDIte]
    constructor
    · repeat (rw [put_i64_ref_ne _ _ 0 _ (by omega) (by omega)])
      exact put_i64_ref_same m' 0 (end_v - pos) (by omega) (by omega)
    · repeat rw [put_i64_len]
  have hnew_len : aI64VecLenTyped pe_checked_pe_meta_new_typed ≥ 10 := by
    rw [(pe_meta_new_and_rc_spec []).1]; omega
  have hval : pe_checked_pe_validate_typed buf pos end_v flags max_secs max_img = end_v - pos := by
    unfold pe_checked_pe_validate_typed
    rw [(pe_meta_new_and_rc_spec _).2.2, (hslot0 pe_checked_pe_meta_new_typed hnew_len).2]
    simp only [show ¬ (aI64VecLenTyped pe_checked_pe_meta_new_typed < 10) by omega, ↓reduceIte]
    exact (hslot0 pe_checked_pe_meta_new_typed hnew_len).1
  have hav64 : end_v - pos ≥ 64 :=
    ((pe_validate_dos_sig_coff_errors buf pos (end_v - pos) max_secs).2.2.2.mp hdc).1
  refine ⟨hval, ?_, (hslot0 m hm).1⟩
  unfold pe_checked_pe_valid_p_typed
  rw [hval]
  simp only [decide_eq_true_eq]; omega

/-! ## Section 3: Concrete Witness Theorems (Theorems 21..26, `Classical.choose` Buffers) -/

private theorem sparseBuf_exists (n : Nat) (f : Nat → Int) :
    ∃ l : List Int, l.length = n ∧ ∀ j : Nat, j < n → l[j]? = some (f j) :=
  ⟨(List.range n).map f, by rw [List.length_map, List.length_range],
   fun j hj => by rw [List.getElem?_map, List.getElem?_range hj, Option.map_some]⟩

private noncomputable def sparseBuf (n : Nat) (f : Nat → Int) : List Int :=
  Classical.choose (sparseBuf_exists n f)

private theorem sparseBuf_len (n : Nat) (f : Nat → Int) :
    aU8VecLenTyped (sparseBuf n f) = (n : Int) := by
  unfold aU8VecLenTyped sparseBuf
  rw [(Classical.choose_spec (sparseBuf_exists n f)).1]; rfl

private theorem sparseBuf_get (n : Nat) (f : Nat → Int) (j : Int)
    (hj0 : 0 ≤ j) (hj1 : j < (n : Int))
    (hf0 : 0 ≤ f j.toNat) (hf1 : f j.toNat < 256) :
    pe_checked_get_u8_typed (sparseBuf n f) j = f j.toNat := by
  unfold pe_checked_get_u8_typed sparseBuf aU8VecLenTyped aU8VecRefTyped aU8Wrap
  have hspec := Classical.choose_spec (sparseBuf_exists n f)
  rw [hspec.1]
  have hlt : j.toNat < n := by omega
  simp only [show ((decide (j ≥ 0)) && (decide (j < Int.ofNat n))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq, Int.ofNat_eq_natCast]; omega,
             ↓reduceDIte, show ¬ (j < 0) by omega, ↓reduceIte,
             hspec.2 j.toNat hlt, Option.getD_some]
  omega

private theorem sparseBuf_get_le16 (n : Nat) (f : Nat → Int) (p : Nat)
    (hp : p + 2 ≤ n)
    (hf0 : 0 ≤ f p ∧ f p < 256) (hf1 : 0 ≤ f (p + 1) ∧ f (p + 1) < 256) :
    pe_checked_get_le16_typed (sparseBuf n f) (p : Int) = f p + f (p + 1) * 256 := by
  unfold pe_checked_get_le16_typed
  have hp1 : (p : Int) + 1 = ((p + 1 : Nat) : Int) := by omega
  have hg0 := sparseBuf_get n f (p : Int) (by omega) (by omega)
    (by rw [Int.toNat_natCast]; exact hf0.1) (by rw [Int.toNat_natCast]; exact hf0.2)
  have hg1 := sparseBuf_get n f ((p + 1 : Nat) : Int) (by omega) (by omega)
    (by rw [Int.toNat_natCast]; exact hf1.1) (by rw [Int.toNat_natCast]; exact hf1.2)
  rw [Int.toNat_natCast] at hg0 hg1
  rw [hp1, hg0, hg1]

private theorem sparseBuf_get_le32 (n : Nat) (f : Nat → Int) (p : Nat)
    (hp : p + 4 ≤ n)
    (hf0 : 0 ≤ f p ∧ f p < 256) (hf1 : 0 ≤ f (p + 1) ∧ f (p + 1) < 256)
    (hf2 : 0 ≤ f (p + 2) ∧ f (p + 2) < 256) (hf3 : 0 ≤ f (p + 3) ∧ f (p + 3) < 256) :
    pe_checked_get_le32_typed (sparseBuf n f) (p : Int) =
      (f p + f (p + 1) * 256) + (f (p + 2) * 65536 + f (p + 3) * 16777216) := by
  unfold pe_checked_get_le32_typed
  have hp1 : (p : Int) + 1 = ((p + 1 : Nat) : Int) := by omega
  have hp2 : (p : Int) + 2 = ((p + 2 : Nat) : Int) := by omega
  have hp3 : (p : Int) + 3 = ((p + 3 : Nat) : Int) := by omega
  have hg0 := sparseBuf_get n f (p : Int) (by omega) (by omega)
    (by rw [Int.toNat_natCast]; exact hf0.1) (by rw [Int.toNat_natCast]; exact hf0.2)
  have hg1 := sparseBuf_get n f ((p + 1 : Nat) : Int) (by omega) (by omega)
    (by rw [Int.toNat_natCast]; exact hf1.1) (by rw [Int.toNat_natCast]; exact hf1.2)
  have hg2 := sparseBuf_get n f ((p + 2 : Nat) : Int) (by omega) (by omega)
    (by rw [Int.toNat_natCast]; exact hf2.1) (by rw [Int.toNat_natCast]; exact hf2.2)
  have hg3 := sparseBuf_get n f ((p + 3 : Nat) : Int) (by omega) (by omega)
    (by rw [Int.toNat_natCast]; exact hf3.1) (by rw [Int.toNat_natCast]; exact hf3.2)
  rw [Int.toNat_natCast] at hg0 hg1 hg2 hg3
  rw [hp1, hp2, hp3, hg0, hg1, hg2, hg3]

private theorem witness_dst1024_exists :
    ∃ l : List Int, l.length = 1024 ∧ ∀ j : Nat, j < 1024 → l[j]? = some 0 :=
  sparseBuf_exists 1024 (fun _ => 0)

private noncomputable def witness_dst1024 : List Int :=
  Classical.choose witness_dst1024_exists

private theorem witness_dst1024_len : aU8VecLenTyped witness_dst1024 = 1024 := by
  unfold aU8VecLenTyped witness_dst1024
  rw [(Classical.choose_spec witness_dst1024_exists).1]; rfl

private theorem witness_dst512_exists :
    ∃ l : List Int, l.length = 512 ∧ ∀ j : Nat, j < 512 → l[j]? = some 170 :=
  sparseBuf_exists 512 (fun _ => 170)

private noncomputable def witness_dst512 : List Int :=
  Classical.choose witness_dst512_exists

private theorem witness_dst512_len : aU8VecLenTyped witness_dst512 = 512 := by
  unfold aU8VecLenTyped witness_dst512
  rw [(Classical.choose_spec witness_dst512_exists).1]; rfl

private theorem witness_code_amd64_exists :
    ∃ l : List Int, l.length = 4 ∧ l = [195, 144, 144, 144] :=
  ⟨[195, 144, 144, 144], rfl, rfl⟩

private noncomputable def witness_code_amd64 : List Int :=
  Classical.choose witness_code_amd64_exists

private theorem witness_code_amd64_len : aU8VecLenTyped witness_code_amd64 = 4 := by
  unfold aU8VecLenTyped witness_code_amd64
  rw [(Classical.choose_spec witness_code_amd64_exists).1]; rfl

private theorem witness_dirtyMeta_exists :
    ∃ l : List Int, l.length = 10 ∧ ∀ j : Nat, j < 10 → l[j]? = some 99 :=
  sparseBuf_exists 10 (fun _ => 99)

private noncomputable def witness_dirtyMeta : List Int :=
  Classical.choose witness_dirtyMeta_exists

private theorem witness_dirtyMeta_len : aI64VecLenTyped witness_dirtyMeta = 10 := by
  unfold aI64VecLenTyped witness_dirtyMeta
  rw [(Classical.choose_spec witness_dirtyMeta_exists).1]; rfl

/-- Helper byte function for a minimal 1024-byte PE image with customizable key fields. -/
private def peTemplateByte (isPe32 : Bool) (optSz : Int) (fAlign : Int) (sAlign : Int)
    (dllChars : Int) (secChars : Int) (nsects : Int) (sec1Va : Int) (sec1Rptr : Int)
    (certOff : Int) (certSz : Int) (expRva : Int) (expSz : Int) (k : Nat) : Int :=
  if k = 0 then 77
  else if k = 1 then 90
  else if k = 60 then 64
  else if k = 64 then 80
  else if k = 65 then 69
  else if k = 68 then 100
  else if k = 69 then 134
  else if k = 70 then nsects % 256
  else if k = 84 then optSz % 256
  else if k = 85 then (optSz / 256) % 256
  else if k = 88 then if isPe32 then 11 else 11
  else if k = 89 then if isPe32 then 1 else 2
  else if k = 104 then 0
  else if k = 105 then 16
  else if k = 120 then sAlign % 256
  else if k = 121 then (sAlign / 256) % 256
  else if k = 124 then fAlign % 256
  else if k = 125 then (fAlign / 256) % 256
  else if k = 144 then 0
  else if k = 145 then 32
  else if k = 148 then 0
  else if k = 149 then 2
  else if k = 158 then dllChars % 256
  else if k = 159 then (dllChars / 256) % 256
  else if k = 180 then if isPe32 then 16 else 0
  else if k = 196 then if isPe32 then 0 else 16
  else if k = 200 then expRva % 256
  else if k = 201 then (expRva / 256) % 256
  else if k = 204 then expSz % 256
  else if k = 205 then (expSz / 256) % 256
  else if k = 232 then certOff % 256
  else if k = 233 then (certOff / 256) % 256
  else if k = 236 then certSz % 256
  else if k = 237 then (certSz / 256) % 256
  else if k = 312 + 8 then if isPe32 then 4 else 0
  else if k = 312 + 13 then if isPe32 then 16 else 0
  else if k = 312 + 17 then if isPe32 then 2 else 0
  else if k = 312 + 21 then if isPe32 then 2 else 0
  else if k = 328 + 8 then if isPe32 then 0 else 4
  else if k = 328 + 13 then if isPe32 then 0 else 16
  else if k = 328 + 17 then if isPe32 then 0 else 2
  else if k = 328 + 21 then if isPe32 then 0 else 2
  else if k = 328 + 36 then if isPe32 then 0 else secChars % 256
  else if k = 328 + 37 then if isPe32 then 0 else (secChars / 256) % 256
  else if k = 328 + 38 then if isPe32 then 0 else (secChars / 65536) % 256
  else if k = 328 + 39 then if isPe32 then 0 else (secChars / 16777216) % 256
  else if k = 368 + 8 then if isPe32 then 0 else 4
  else if k = 368 + 12 then if isPe32 then 0 else sec1Va % 256
  else if k = 368 + 13 then if isPe32 then 0 else (sec1Va / 256) % 256
  else if k = 368 + 16 then if isPe32 then 0 else 0
  else if k = 368 + 17 then if isPe32 then 0 else 2
  else if k = 368 + 20 then if isPe32 then 0 else sec1Rptr % 256
  else if k = 368 + 21 then if isPe32 then 0 else (sec1Rptr / 256) % 256
  else 0

/-- Theorem 21: Concrete witnesses for error codes `-1` (bad args, flags, caps, short meta),
    `-2` (truncated DOS / bad MZ / bad e_lfanew), `-3` (bad PE signature), and `-4` (COFF errors). -/
theorem witness_err_neg1_to_neg4_args_dos_sig_coff :
    let z64 := sparseBuf 64 (fun _ => 0)
    let badSig := sparseBuf 128 (fun k => if k = 0 then 77 else if k = 1 then 90 else if k = 60 then 64 else 0)
    let badCoff := sparseBuf 128 (fun k => if k = 0 then 77 else if k = 1 then 90 else if k = 60 then 64
                                           else if k = 64 then 80 else if k = 65 then 69 else 0)
    pe_checked_pe_validate_typed z64 (-1) 64 0 16 65536 = -1 ∧
    pe_checked_pe_validate_typed z64 0 64 16 16 65536 = -1 ∧
    pe_checked_pe_validate_typed z64 0 64 0 0 65536 = -1 ∧
    pe_checked_pe_validate_typed z64 0 64 0 97 65536 = -1 ∧
    pe_checked_pe_validate_typed z64 0 64 0 16 4095 = -1 ∧
    pe_checked_pe_meta_rc_typed (pe_checked_pe_validate_into_typed z64 0 64 0 16 65536 [7, 8, 9]) = -1 ∧
    pe_checked_pe_validate_typed z64 0 32 0 16 65536 = -2 ∧
    pe_checked_pe_validate_typed z64 0 64 0 16 65536 = -2 ∧
    pe_checked_pe_validate_typed badSig 0 128 0 16 65536 = -3 ∧
    pe_checked_pe_validate_typed badCoff 0 128 0 16 65536 = -4 := by
  dsimp only
  have hlen64 : aU8VecLenTyped (sparseBuf 64 (fun _ => 0)) = 64 := sparseBuf_len 64 _
  have hlen128s : aU8VecLenTyped (sparseBuf 128 (fun k => if k = 0 then 77 else if k = 1 then 90 else if k = 60 then 64 else 0)) = 128 := sparseBuf_len 128 _
  have hlen128c : aU8VecLenTyped (sparseBuf 128 (fun k => if k = 0 then 77 else if k = 1 then 90 else if k = 60 then 64 else if k = 64 then 80 else if k = 65 then 69 else 0)) = 128 := sparseBuf_len 128 _
  have hnew_len : aI64VecLenTyped pe_checked_pe_meta_new_typed ≥ 10 := by rw [(pe_meta_new_and_rc_spec []).1]; omega
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · exact (pe_validate_bad_args_neg1 _ (-1) 64 0 16 65536 pe_checked_pe_meta_new_typed hnew_len (by omega)).2
  · exact (pe_validate_bad_args_neg1 _ 0 64 16 16 65536 pe_checked_pe_meta_new_typed hnew_len (by omega)).2
  · exact (pe_validate_bad_args_neg1 _ 0 64 0 0 65536 pe_checked_pe_meta_new_typed hnew_len (by omega)).2
  · exact (pe_validate_bad_args_neg1 _ 0 64 0 97 65536 pe_checked_pe_meta_new_typed hnew_len (by omega)).2
  · exact (pe_validate_bad_args_neg1 _ 0 64 0 16 4095 pe_checked_pe_meta_new_typed hnew_len (by omega)).2
  · exact ((pe_clear_short_meta_clears_all_slots _ 0 64 0 16 65536 [7, 8, 9]).2.2 (by decide)).2.2.2
  · unfold pe_checked_pe_validate_typed pe_checked_pe_validate_into_typed
    rw [hlen64]
    have hdc : pe_checked_validate_dos_coff_typed (sparseBuf 64 (fun _ => 0)) 0 32 16 = -2 :=
      (pe_validate_dos_sig_coff_errors _ 0 32 16).1.mpr (Or.inl (by omega))
    simp only [show ¬ (aI64VecLenTyped pe_checked_pe_meta_new_typed < 10) by omega,
               show pe_checked_check_bounds_typed 64 0 32 = true by decide,
               show pe_checked_pe_flags_valid_p_typed 0 = true by decide,
               Bool.not_true, Bool.false_eq_true, show ¬ ((16 : Int) < 1) by omega,
               show ¬ ((16 : Int) > 96) by omega, show ¬ ((65536 : Int) < 4096) by omega,
               decide_false, show (32 : Int) - 0 = 32 by omega, hdc, show (-2 : Int) < 0 by omega, ↓reduceDIte]
    rw [(pe_meta_fail_clears_slots_1_to_9 pe_checked_pe_meta_new_typed (-2) hnew_len).2.2.2.2]
  · unfold pe_checked_pe_validate_typed pe_checked_pe_validate_into_typed
    rw [hlen64]
    have hb0 : pe_checked_get_u8_typed (sparseBuf 64 (fun _ => 0)) 0 = 0 :=
      sparseBuf_get 64 (fun _ => 0) 0 (by omega) (by omega) (by omega) (by omega)
    have hdc : pe_checked_validate_dos_coff_typed (sparseBuf 64 (fun _ => 0)) 0 64 16 = -2 :=
      (pe_validate_dos_sig_coff_errors _ 0 64 16).1.mpr (Or.inr (Or.inl (by rw [hb0]; omega)))
    simp only [show ¬ (aI64VecLenTyped pe_checked_pe_meta_new_typed < 10) by omega,
               show pe_checked_check_bounds_typed 64 0 64 = true by decide,
               show pe_checked_pe_flags_valid_p_typed 0 = true by decide,
               Bool.not_true, Bool.false_eq_true, show ¬ ((16 : Int) < 1) by omega,
               show ¬ ((16 : Int) > 96) by omega, show ¬ ((65536 : Int) < 4096) by omega,
               decide_false, show (64 : Int) - 0 = 64 by omega, hdc, show (-2 : Int) < 0 by omega, ↓reduceDIte]
    rw [(pe_meta_fail_clears_slots_1_to_9 pe_checked_pe_meta_new_typed (-2) hnew_len).2.2.2.2]
  · let f : Nat → Int := fun k => if k = 0 then 77 else if k = 1 then 90 else if k = 60 then 64 else 0
    change pe_checked_pe_validate_typed (sparseBuf 128 f) 0 128 0 16 65536 = -3
    unfold pe_checked_pe_validate_typed pe_checked_pe_validate_into_typed
    rw [sparseBuf_len 128 f]
    have h0 : pe_checked_get_u8_typed (sparseBuf 128 f) 0 = 77 := sparseBuf_get 128 f 0 (by omega) (by omega) (by decide) (by decide)
    have h1 : pe_checked_get_u8_typed (sparseBuf 128 f) 1 = 90 := sparseBuf_get 128 f 1 (by omega) (by omega) (by decide) (by decide)
    have hlf : pe_checked_get_le32_typed (sparseBuf 128 f) 60 = 64 :=
      (sparseBuf_get_le32 128 f 60 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have h64 : pe_checked_get_u8_typed (sparseBuf 128 f) 64 = 0 := sparseBuf_get 128 f 64 (by omega) (by omega) (by decide) (by decide)
    have hsig : pe_checked_pe_sig_ok_p_typed (sparseBuf 128 f) (0 + 64) = false := by
      unfold pe_checked_pe_sig_ok_p_typed; rw [show (0 : Int) + 64 = 64 by omega, h64]; decide
    have hdc : pe_checked_validate_dos_coff_typed (sparseBuf 128 f) 0 128 16 = -3 :=
      (pe_validate_dos_sig_coff_errors (sparseBuf 128 f) 0 128 16).2.1.mpr
        ⟨by omega, h0, h1, by rw [show (0 : Int) + 60 = 60 by omega, hlf]; omega,
         by rw [show (0 : Int) + 60 = 60 by omega, hlf]; omega,
         by rw [show (0 : Int) + 60 = 60 by omega, hlf]; omega,
         by rw [show (0 : Int) + 60 = 60 by omega, hlf]; rfl,
         by rw [show (0 : Int) + 60 = 60 by omega, hlf]; exact hsig⟩
    simp only [show ¬ (aI64VecLenTyped pe_checked_pe_meta_new_typed < 10) by omega,
               show pe_checked_check_bounds_typed (Nat.cast (128 : Nat)) 0 128 = true by decide,
               show pe_checked_pe_flags_valid_p_typed 0 = true by decide,
               Bool.not_true, Bool.false_eq_true, show ¬ ((16 : Int) < 1) by omega,
               show ¬ ((16 : Int) > 96) by omega, show ¬ ((65536 : Int) < 4096) by omega,
               decide_false, show (128 : Int) - 0 = 128 by omega, hdc, show (-3 : Int) < 0 by omega, ↓reduceDIte]
    rw [(pe_meta_fail_clears_slots_1_to_9 pe_checked_pe_meta_new_typed (-3) hnew_len).2.2.2.2]
  · let f : Nat → Int := fun k => if k = 0 then 77 else if k = 1 then 90 else if k = 60 then 64
                                  else if k = 64 then 80 else if k = 65 then 69 else 0
    change pe_checked_pe_validate_typed (sparseBuf 128 f) 0 128 0 16 65536 = -4
    unfold pe_checked_pe_validate_typed pe_checked_pe_validate_into_typed
    rw [sparseBuf_len 128 f]
    have h0 : pe_checked_get_u8_typed (sparseBuf 128 f) 0 = 77 := sparseBuf_get 128 f 0 (by omega) (by omega) (by decide) (by decide)
    have h1 : pe_checked_get_u8_typed (sparseBuf 128 f) 1 = 90 := sparseBuf_get 128 f 1 (by omega) (by omega) (by decide) (by decide)
    have hlf : pe_checked_get_le32_typed (sparseBuf 128 f) 60 = 64 :=
      (sparseBuf_get_le32 128 f 60 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hsig : pe_checked_pe_sig_ok_p_typed (sparseBuf 128 f) 64 = true := by
      unfold pe_checked_pe_sig_ok_p_typed
      have s0 := sparseBuf_get 128 f 64 (by omega) (by omega) (by decide) (by decide)
      have s1 := sparseBuf_get 128 f 65 (by omega) (by omega) (by decide) (by decide)
      have s2 := sparseBuf_get 128 f 66 (by omega) (by omega) (by decide) (by decide)
      have s3 := sparseBuf_get 128 f 67 (by omega) (by omega) (by decide) (by decide)
      simp only [show (64 : Int) + 1 = 65 by omega, show (64 : Int) + 2 = 66 by omega,
                 show (64 : Int) + 3 = 67 by omega, s0, s1, s2, s3, ↓reduceDIte]; decide
    have hns : pe_checked_get_le16_typed (sparseBuf 128 f) 70 = 0 :=
      (sparseBuf_get_le16 128 f 70 (by omega) (by decide) (by decide)).trans (by decide)
    have hdc : pe_checked_validate_dos_coff_typed (sparseBuf 128 f) 0 128 16 = -4 :=
      (pe_validate_dos_sig_coff_errors (sparseBuf 128 f) 0 128 16).2.2.1.mpr
        ⟨by omega, h0, h1, by rw [show (0 : Int) + 60 = 60 by omega, hlf]; omega,
         by rw [show (0 : Int) + 60 = 60 by omega, hlf]; omega,
         by rw [show (0 : Int) + 60 = 60 by omega, hlf]; omega,
         by rw [show (0 : Int) + 60 = 60 by omega, hlf]; rfl,
         by rw [show (0 : Int) + 60 = 60 by omega, hlf]; exact hsig,
         Or.inl (by rw [show (0 : Int) + 60 = 60 by omega, hlf, show (0 : Int) + 64 + 4 + 2 = 70 by omega, hns])⟩
    simp only [show ¬ (aI64VecLenTyped pe_checked_pe_meta_new_typed < 10) by omega,
               show pe_checked_check_bounds_typed (Nat.cast (128 : Nat)) 0 128 = true by decide,
               show pe_checked_pe_flags_valid_p_typed 0 = true by decide,
               Bool.not_true, Bool.false_eq_true, show ¬ ((16 : Int) < 1) by omega,
               show ¬ ((16 : Int) > 96) by omega, show ¬ ((65536 : Int) < 4096) by omega,
               decide_false, show (128 : Int) - 0 = 128 by omega, hdc, show (-4 : Int) < 0 by omega, ↓reduceDIte]
    rw [(pe_meta_fail_clears_slots_1_to_9 pe_checked_pe_meta_new_typed (-4) hnew_len).2.2.2.2]

/-- Theorem 22: Concrete witnesses for `-5` Optional Header validation: PE32 (`0x10B`) rejected
    under `FLAG-REQUIRE-PE32PLUS` (`flags = 1`) and accepted under `flags = 0`, plus non-pow2
    `FileAlignment = 768` rejected with `-5`. -/
theorem witness_err_neg5_opt_hdr_pe32_and_pe32plus :
    let pe32Buf := sparseBuf 1024 (peTemplateByte true 224 512 4096 33120 1610612768 1 0 0 0 0 0 0)
    let badFaBuf := sparseBuf 1024 (peTemplateByte false 240 768 4096 33120 1610612768 1 0 0 0 0 0 0)
    pe_checked_validate_opt_hdr_typed pe32Buf 88 224 352 1024 1 65536 = -5 ∧
    pe_checked_validate_opt_hdr_typed pe32Buf 88 224 352 1024 0 65536 = 0 ∧
    pe_checked_validate_opt_hdr_typed badFaBuf 88 240 368 1024 0 65536 = -5 := by
  dsimp only
  let f32 := peTemplateByte true 224 512 4096 33120 1610612768 1 0 0 0 0 0 0
  let ffa := peTemplateByte false 240 768 4096 33120 1610612768 1 0 0 0 0 0 0
  have h32_mag : pe_checked_get_le16_typed (sparseBuf 1024 f32) 88 = 267 :=
    (sparseBuf_get_le16 1024 f32 88 (by omega) (by decide) (by decide)).trans (by decide)
  have h32_ent : pe_checked_get_le32_typed (sparseBuf 1024 f32) 104 = 4096 :=
    (sparseBuf_get_le32 1024 f32 104 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
  have h32_sa : pe_checked_get_le32_typed (sparseBuf 1024 f32) 120 = 4096 :=
    (sparseBuf_get_le32 1024 f32 120 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
  have h32_fa : pe_checked_get_le32_typed (sparseBuf 1024 f32) 124 = 512 :=
    (sparseBuf_get_le32 1024 f32 124 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
  have h32_si : pe_checked_get_le32_typed (sparseBuf 1024 f32) 144 = 8192 :=
    (sparseBuf_get_le32 1024 f32 144 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
  have h32_sh : pe_checked_get_le32_typed (sparseBuf 1024 f32) 148 = 512 :=
    (sparseBuf_get_le32 1024 f32 148 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
  have h32_nd : pe_checked_get_le32_typed (sparseBuf 1024 f32) 180 = 16 :=
    (sparseBuf_get_le32 1024 f32 180 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
  have hfa_mag : pe_checked_get_le16_typed (sparseBuf 1024 ffa) 88 = 523 :=
    (sparseBuf_get_le16 1024 ffa 88 (by omega) (by decide) (by decide)).trans (by decide)
  have hfa_fa : pe_checked_get_le32_typed (sparseBuf 1024 ffa) 124 = 768 :=
    (sparseBuf_get_le32 1024 ffa 124 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
  refine ⟨?_, ?_, ?_⟩
  · unfold pe_checked_validate_opt_hdr_typed; dsimp only; rw [h32_mag]; decide
  · refine (pe_validate_opt_hdr_spec (sparseBuf 1024 f32) 88 224 352 1024 0 65536).2.1.mpr ?_
    rw [h32_mag]; simp only [show ¬ ((267 : Int) = 523) by omega, decide_false, Bool.false_eq_true, ↓reduceIte]
    rw [show (88 : Int) + 16 = 104 by omega, show (88 : Int) + 32 = 120 by omega,
        show (88 : Int) + 36 = 124 by omega, show (88 : Int) + 56 = 144 by omega,
        show (88 : Int) + 60 = 148 by omega, show (88 : Int) + 92 = 180 by omega,
        h32_ent, h32_sa, h32_fa, h32_si, h32_sh, h32_nd]
    refine ⟨Or.inl trivial, fun h => by omega, fun _ => rfl, by omega, by omega, by decide,
            by decide, by decide, by omega, by omega, by decide, by omega, by omega, by omega,
            by decide, fun _ => by omega, by omega, by omega⟩
  . unfold pe_checked_validate_opt_hdr_typed; dsimp only
    rw [hfa_mag, show (88 : Int) + 36 = 124 by omega, hfa_fa]
    simp only [show Not ((523 : Int) = 267) by omega, show Not ((240 : Int) < 112) by omega,
               show Not ((768 : Int) < 512) by omega, show Not ((768 : Int) > 65536) by omega,
               show pe_checked_pow2_u32_p_typed 768 = false by decide,
               decide_true, decide_false, Bool.not_true, Bool.not_false,
               Bool.and_false, Bool.false_and, Bool.false_eq_true, dite_false, dite_true]

/-- Theorem 23: Concrete witnesses for `-6` section header bounds/alignment and `-7` Data Directory
    bounds (Certificate Table `d = 4` file-offset bounds vs RVA directory `d = 0` image bounds). -/
theorem witness_err_neg6_and_neg7_sec_and_ddirs :
    let badSecBuf := sparseBuf 1024 (fun _ => 0)
    let badCertBuf := sparseBuf 1024 (peTemplateByte false 240 512 4096 33120 1610612768 1 0 0 256 64 0 0)
    let badRvaBuf := sparseBuf 1024 (peTemplateByte false 240 512 4096 33120 1610612768 1 0 0 0 0 8192 64)
    pe_checked_validate_one_sec_typed badSecBuf 328 1024 0 4096 512 8192 512 512 = -6 ∧
    pe_checked_scan_ddirs_typed badCertBuf 0 200 16 1024 8192 1024 = -7 ∧
    pe_checked_scan_ddirs_typed badRvaBuf 0 200 16 1024 8192 1024 = -7 := by
  dsimp only
  refine ⟨?_, ?_, ?_⟩
  · unfold pe_checked_validate_one_sec_typed
    have hva : pe_checked_get_le32_typed (sparseBuf 1024 (fun _ => 0)) (328 + 12) = 0 := by
      have := sparseBuf_get_le32 1024 (fun _ => 0) 340 (by omega) (by decide) (by decide) (by decide) (by decide); simpa using this
    dsimp only; rw [hva]; decide
  · let fc := peTemplateByte false 240 512 4096 33120 1610612768 1 0 0 256 64 0 0
    refine (pe_scan_ddirs_sound (sparseBuf 1024 fc) 0 200 16 1024 8192 1024 (by omega) (by omega)).1.mpr ?_
    refine ⟨4, by omega, by omega, ?_⟩
    have hoff : pe_checked_get_le32_typed (sparseBuf 1024 fc) (200 + 4 * 8) = 256 :=
      (sparseBuf_get_le32 1024 fc 232 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hsz : pe_checked_get_le32_typed (sparseBuf 1024 fc) (200 + 4 * 8 + 4) = 64 :=
      (sparseBuf_get_le32 1024 fc 236 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    dsimp only; rw [hoff, hsz]; simp only [↓reduceIte]; exact ⟨by omega, Or.inl (by decide)⟩
  · let fr := peTemplateByte false 240 512 4096 33120 1610612768 1 0 0 0 0 8192 64
    refine (pe_scan_ddirs_sound (sparseBuf 1024 fr) 0 200 16 1024 8192 1024 (by omega) (by omega)).1.mpr ?_
    refine ⟨0, by omega, by omega, ?_⟩
    have hrva : pe_checked_get_le32_typed (sparseBuf 1024 fr) (200 + 0 * 8) = 8192 :=
      (sparseBuf_get_le32 1024 fr 200 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hsz : pe_checked_get_le32_typed (sparseBuf 1024 fr) (200 + 0 * 8 + 4) = 64 :=
      (sparseBuf_get_le32 1024 fr 204 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    dsimp only; rw [hrva, hsz]; simp only [show ¬ ((0 : Int) = 4) by omega, ↓reduceIte]; omega

/-- Theorem 24: Concrete witnesses for security policies `-8` (W^X under `FLAG-FORBID-WX`),
    `-9` (NX+ASLR under `FLAG-REQUIRE-NX-ASLR`), `-10` (overlapping virtual & raw sections),
    and `-11` (trailing overlay under `FLAG-FORBID-OVERLAY`). -/
theorem witness_err_neg8_to_neg11_security_policies :
    let wxBuf := sparseBuf 1024 (peTemplateByte false 240 512 4096 33120 3758096416 1 0 0 0 0 0 0)
    let ovVirtBuf := sparseBuf 1024 (peTemplateByte false 240 512 4096 33120 1610612768 2 4096 1024 0 0 0 0)
    let ovRawBuf := sparseBuf 1024 (peTemplateByte false 240 512 4096 33120 1610612768 2 8192 512 0 0 0 0)
    let noNxBuf := sparseBuf 1024 (peTemplateByte false 240 512 4096 64 1610612768 1 0 0 0 0 0 0)
    let overlayBuf := sparseBuf 1536 (peTemplateByte false 240 512 4096 33120 1610612768 1 0 0 0 0 0 0)
    pe_checked_validate_one_sec_typed wxBuf 328 1024 2 4096 512 8192 512 512 = -8 ∧
    pe_checked_check_overlaps_typed ovVirtBuf 328 2 = -10 ∧
    pe_checked_check_overlaps_typed ovRawBuf 328 2 = -10 ∧
    pe_checked_pe_meta_rc_typed (pe_checked_validate_pe_body_typed noNxBuf 0 1024 4 64 pe_checked_pe_meta_new_typed) = -9 ∧
    pe_checked_pe_meta_rc_typed (pe_checked_validate_pe_body_typed overlayBuf 0 1536 8 64 pe_checked_pe_meta_new_typed) = -11 := by
  dsimp only
  have hnew_len : aI64VecLenTyped pe_checked_pe_meta_new_typed ≥ 10 := by rw [(pe_meta_new_and_rc_spec []).1]; omega
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · let fw := peTemplateByte false 240 512 4096 33120 3758096416 1 0 0 0 0 0 0
    refine (pe_validate_one_sec_and_wx_spec (sparseBuf 1024 fw) 328 1024 2 4096 512 8192 512 512 (by omega)).2.1.mpr ?_
    have hvsz : pe_checked_get_le32_typed (sparseBuf 1024 fw) (328 + 8) = 4 :=
      (sparseBuf_get_le32 1024 fw 336 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hva : pe_checked_get_le32_typed (sparseBuf 1024 fw) (328 + 12) = 4096 :=
      (sparseBuf_get_le32 1024 fw 340 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hrsz : pe_checked_get_le32_typed (sparseBuf 1024 fw) (328 + 16) = 512 :=
      (sparseBuf_get_le32 1024 fw 344 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hrptr : pe_checked_get_le32_typed (sparseBuf 1024 fw) (328 + 20) = 512 :=
      (sparseBuf_get_le32 1024 fw 348 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hch : pe_checked_get_le32_typed (sparseBuf 1024 fw) (328 + 36) = 3758096416 :=
      (sparseBuf_get_le32 1024 fw 364 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    rw [hvsz, hva, hrsz, hrptr, hch]
    exact ⟨⟨by omega, by decide, by omega, by decide,
            fun _ => ⟨by omega, by decide, by decide, fun h => by omega, by omega, by omega⟩⟩,
           by decide, Or.inr ⟨by decide, by decide⟩⟩
  · let fv := peTemplateByte false 240 512 4096 33120 1610612768 2 4096 1024 0 0 0 0
    refine (pe_secs_overlap_and_check_overlaps_sound (sparseBuf 1024 fv) 328 368 328 2).2.2.1.mpr ?_
    refine ⟨0, 1, by omega, by omega, by omega, ?_⟩
    rw [show (328 : Int) + 0 * 40 = 328 by omega, show (328 : Int) + 1 * 40 = 368 by omega]
    refine (pe_secs_overlap_and_check_overlaps_sound (sparseBuf 1024 fv) 328 368 328 2).1.mpr ?_
    have hv0 : pe_checked_get_le32_typed (sparseBuf 1024 fv) (328 + 8) = 4 :=
      (sparseBuf_get_le32 1024 fv 336 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have ha0 : pe_checked_get_le32_typed (sparseBuf 1024 fv) (328 + 12) = 4096 :=
      (sparseBuf_get_le32 1024 fv 340 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hr0 : pe_checked_get_le32_typed (sparseBuf 1024 fv) (328 + 16) = 512 :=
      (sparseBuf_get_le32 1024 fv 344 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hv1 : pe_checked_get_le32_typed (sparseBuf 1024 fv) (368 + 8) = 4 :=
      (sparseBuf_get_le32 1024 fv 376 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have ha1 : pe_checked_get_le32_typed (sparseBuf 1024 fv) (368 + 12) = 4096 :=
      (sparseBuf_get_le32 1024 fv 380 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hr1 : pe_checked_get_le32_typed (sparseBuf 1024 fv) (368 + 16) = 512 :=
      (sparseBuf_get_le32 1024 fv 384 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    dsimp only; rw [hv0, ha0, hr0, hv1, ha1, hr1]; exact Or.inl (by decide)
  · let fr := peTemplateByte false 240 512 4096 33120 1610612768 2 8192 512 0 0 0 0
    refine (pe_secs_overlap_and_check_overlaps_sound (sparseBuf 1024 fr) 328 368 328 2).2.2.1.mpr ?_
    refine ⟨0, 1, by omega, by omega, by omega, ?_⟩
    rw [show (328 : Int) + 0 * 40 = 328 by omega, show (328 : Int) + 1 * 40 = 368 by omega]
    refine (pe_secs_overlap_and_check_overlaps_sound (sparseBuf 1024 fr) 328 368 328 2).1.mpr ?_
    have hr0 : pe_checked_get_le32_typed (sparseBuf 1024 fr) (328 + 16) = 512 :=
      (sparseBuf_get_le32 1024 fr 344 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hp0 : pe_checked_get_le32_typed (sparseBuf 1024 fr) (328 + 20) = 512 :=
      (sparseBuf_get_le32 1024 fr 348 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hr1 : pe_checked_get_le32_typed (sparseBuf 1024 fr) (368 + 16) = 512 :=
      (sparseBuf_get_le32 1024 fr 384 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hp1 : pe_checked_get_le32_typed (sparseBuf 1024 fr) (368 + 20) = 512 :=
      (sparseBuf_get_le32 1024 fr 388 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    dsimp only; rw [hr0, hp0, hr1, hp1]; exact Or.inr (by decide)
  · let fn := peTemplateByte false 240 512 4096 64 1610612768 1 0 0 0 0 0 0
    have hns : pe_checked_get_le16_typed (sparseBuf 1024 fn) (0 + 64 + 4 + 2) = 1 :=
      (sparseBuf_get_le16 1024 fn 70 (by omega) (by decide) (by decide)).trans (by decide)
    have hos : pe_checked_get_le16_typed (sparseBuf 1024 fn) (0 + 64 + 4 + 16) = 240 :=
      (sparseBuf_get_le16 1024 fn 84 (by omega) (by decide) (by decide)).trans (by decide)
    have hmag : pe_checked_get_le16_typed (sparseBuf 1024 fn) (0 + 64 + 24) = 523 :=
      (sparseBuf_get_le16 1024 fn 88 (by omega) (by decide) (by decide)).trans (by decide)
    have hsa : pe_checked_get_le32_typed (sparseBuf 1024 fn) (0 + 64 + 24 + 32) = 4096 :=
      (sparseBuf_get_le32 1024 fn 120 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hfa : pe_checked_get_le32_typed (sparseBuf 1024 fn) (0 + 64 + 24 + 36) = 512 :=
      (sparseBuf_get_le32 1024 fn 124 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hsi : pe_checked_get_le32_typed (sparseBuf 1024 fn) (0 + 64 + 24 + 56) = 8192 :=
      (sparseBuf_get_le32 1024 fn 144 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hsh : pe_checked_get_le32_typed (sparseBuf 1024 fn) (0 + 64 + 24 + 60) = 512 :=
      (sparseBuf_get_le32 1024 fn 148 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hdll : pe_checked_get_le16_typed (sparseBuf 1024 fn) (0 + 64 + 24 + 70) = 64 :=
      (sparseBuf_get_le16 1024 fn 158 (by omega) (by decide) (by decide)).trans (by decide)
    have hnd : pe_checked_get_le32_typed (sparseBuf 1024 fn) (0 + 64 + 24 + 108) = 16 :=
      (sparseBuf_get_le32 1024 fn 196 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hsec : pe_checked_scan_secs_typed (sparseBuf 1024 fn) 328 1 1024 4 4096 512 8192 512 = 1024 := by
      have hv : pe_checked_get_le32_typed (sparseBuf 1024 fn) 336 = 4 :=
        (sparseBuf_get_le32 1024 fn 336 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
      have ha : pe_checked_get_le32_typed (sparseBuf 1024 fn) 340 = 4096 :=
        (sparseBuf_get_le32 1024 fn 340 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
      have hr : pe_checked_get_le32_typed (sparseBuf 1024 fn) 344 = 512 :=
        (sparseBuf_get_le32 1024 fn 344 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
      have hp : pe_checked_get_le32_typed (sparseBuf 1024 fn) 348 = 512 :=
        (sparseBuf_get_le32 1024 fn 348 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
      have hc : pe_checked_get_le32_typed (sparseBuf 1024 fn) 364 = 1610612768 :=
        (sparseBuf_get_le32 1024 fn 364 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
      unfold pe_checked_scan_secs_typed; simp only [show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte]
      rw [pe_checked_scan_secs_loop_typed]; simp only [show ¬ ((0 : Int) ≥ 1) by omega, show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte]
      have h1 : pe_checked_validate_one_sec_typed (sparseBuf 1024 fn) (328 + 0 * 40) 1024 4 4096 512 8192 512 512 = 1024 := by
        unfold pe_checked_validate_one_sec_typed; dsimp only
        rw [show (328 : Int) + 0 * 40 + 8 = 336 by omega, show (328 : Int) + 0 * 40 + 12 = 340 by omega,
            show (328 : Int) + 0 * 40 + 16 = 344 by omega, show (328 : Int) + 0 * 40 + 20 = 348 by omega,
            show (328 : Int) + 0 * 40 + 36 = 364 by omega, hv, ha, hr, hp, hc]
        decide
      rw [h1]; simp only [show ¬ ((1024 : Int) < 0) by omega, ↓reduceDIte]
      rw [pe_checked_scan_secs_loop_typed]; simp only [show (0 : Int) + 1 ≥ 1 by omega, ↓reduceDIte]
    have hdd : pe_checked_scan_ddirs_typed (sparseBuf 1024 fn) 0 200 16 1024 8192 1024 = 1024 := by
      have hsp := pe_scan_ddirs_sound (sparseBuf 1024 fn) 0 200 16 1024 8192 1024 (by omega) (by omega)
      dsimp only at hsp
      have hne7 : pe_checked_scan_ddirs_typed (sparseBuf 1024 fn) 0 200 16 1024 8192 1024 ≠ -7 := by
        intro h7; have ⟨k, hk0, hk1, hszne, _⟩ := hsp.1.mp h7
        have hk_cases : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 ∨ k = 5 ∨ k = 6 ∨ k = 7 ∨
                        k = 8 ∨ k = 9 ∨ k = 10 ∨ k = 11 ∨ k = 12 ∨ k = 13 ∨ k = 14 ∨ k = 15 := by omega
        have hkz : pe_checked_get_le32_typed (sparseBuf 1024 fn) (200 + k * 8 + 4) = 0 := by
          rcases hk_cases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                               rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
          all_goals exact (sparseBuf_get_le32 1024 fn _ (by decide) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
        exact hszne hkz
      rcases hsp.2.2 with hge | h7
      · have ⟨a, b⟩ := hsp.2.1 hge; omega
      · exact absurd h7 hne7
    have hbd_eq : pe_checked_validate_pe_body_typed (sparseBuf 1024 fn) 0 1024 4 64 pe_checked_pe_meta_new_typed =
        pe_checked_meta_fail_typed pe_checked_pe_meta_new_typed (-9) := by
      have hspec := pe_nx_aslr_and_overlay_policy_spec (sparseBuf 1024 fn) 0 1024 4 64
        pe_checked_pe_meta_new_typed hnew_len
      dsimp only at hspec
      rw [hns, hos, hmag] at hspec
      simp only [decide_true, ↓reduceIte] at hspec
      rw [hsa, hfa, hsi, hsh, hdll, hnd, show (0 : Int) + 64 + 24 + 240 = 328 by omega,
          show (0 : Int) + 64 + 24 + 112 = 200 by omega, hsec, hdd] at hspec
      exact (hspec (by omega) (by decide) (by omega)).1 ⟨by decide, Or.inr (Or.inr (by decide))⟩
    rw [hbd_eq]
    exact (pe_meta_fail_clears_slots_1_to_9 pe_checked_pe_meta_new_typed (-9) hnew_len).2.2.2.2
  · let fo := peTemplateByte false 240 512 4096 33120 1610612768 1 0 0 0 0 0 0
    have hns : pe_checked_get_le16_typed (sparseBuf 1536 fo) (0 + 64 + 4 + 2) = 1 :=
      (sparseBuf_get_le16 1536 fo 70 (by omega) (by decide) (by decide)).trans (by decide)
    have hos : pe_checked_get_le16_typed (sparseBuf 1536 fo) (0 + 64 + 4 + 16) = 240 :=
      (sparseBuf_get_le16 1536 fo 84 (by omega) (by decide) (by decide)).trans (by decide)
    have hmag : pe_checked_get_le16_typed (sparseBuf 1536 fo) (0 + 64 + 24) = 523 :=
      (sparseBuf_get_le16 1536 fo 88 (by omega) (by decide) (by decide)).trans (by decide)
    have hsa : pe_checked_get_le32_typed (sparseBuf 1536 fo) (0 + 64 + 24 + 32) = 4096 :=
      (sparseBuf_get_le32 1536 fo 120 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hfa : pe_checked_get_le32_typed (sparseBuf 1536 fo) (0 + 64 + 24 + 36) = 512 :=
      (sparseBuf_get_le32 1536 fo 124 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hsi : pe_checked_get_le32_typed (sparseBuf 1536 fo) (0 + 64 + 24 + 56) = 8192 :=
      (sparseBuf_get_le32 1536 fo 144 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hsh : pe_checked_get_le32_typed (sparseBuf 1536 fo) (0 + 64 + 24 + 60) = 512 :=
      (sparseBuf_get_le32 1536 fo 148 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hdll : pe_checked_get_le16_typed (sparseBuf 1536 fo) (0 + 64 + 24 + 70) = 33120 :=
      (sparseBuf_get_le16 1536 fo 158 (by omega) (by decide) (by decide)).trans (by decide)
    have hnd : pe_checked_get_le32_typed (sparseBuf 1536 fo) (0 + 64 + 24 + 108) = 16 :=
      (sparseBuf_get_le32 1536 fo 196 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
    have hsec : pe_checked_scan_secs_typed (sparseBuf 1536 fo) 328 1 1536 8 4096 512 8192 512 = 1024 := by
      have hv : pe_checked_get_le32_typed (sparseBuf 1536 fo) 336 = 4 :=
        (sparseBuf_get_le32 1536 fo 336 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
      have ha : pe_checked_get_le32_typed (sparseBuf 1536 fo) 340 = 4096 :=
        (sparseBuf_get_le32 1536 fo 340 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
      have hr : pe_checked_get_le32_typed (sparseBuf 1536 fo) 344 = 512 :=
        (sparseBuf_get_le32 1536 fo 344 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
      have hp : pe_checked_get_le32_typed (sparseBuf 1536 fo) 348 = 512 :=
        (sparseBuf_get_le32 1536 fo 348 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
      have hc : pe_checked_get_le32_typed (sparseBuf 1536 fo) 364 = 1610612768 :=
        (sparseBuf_get_le32 1536 fo 364 (by omega) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
      unfold pe_checked_scan_secs_typed; simp only [show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte]
      rw [pe_checked_scan_secs_loop_typed]; simp only [show ¬ ((0 : Int) ≥ 1) by omega, show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte]
      have h1 : pe_checked_validate_one_sec_typed (sparseBuf 1536 fo) (328 + 0 * 40) 1536 8 4096 512 8192 512 512 = 1024 := by
        unfold pe_checked_validate_one_sec_typed; dsimp only
        rw [show (328 : Int) + 0 * 40 + 8 = 336 by omega, show (328 : Int) + 0 * 40 + 12 = 340 by omega,
            show (328 : Int) + 0 * 40 + 16 = 344 by omega, show (328 : Int) + 0 * 40 + 20 = 348 by omega,
            show (328 : Int) + 0 * 40 + 36 = 364 by omega, hv, ha, hr, hp, hc]
        decide
      rw [h1]; simp only [show ¬ ((1024 : Int) < 0) by omega, ↓reduceDIte]
      rw [pe_checked_scan_secs_loop_typed]; simp only [show (0 : Int) + 1 ≥ 1 by omega, ↓reduceDIte]
    have hdd : pe_checked_scan_ddirs_typed (sparseBuf 1536 fo) 0 200 16 1536 8192 1024 = 1024 := by
      have hkz_all : ∀ k : Int, 0 ≤ k → k < 16 → pe_checked_get_le32_typed (sparseBuf 1536 fo) (200 + k * 8 + 4) = 0 := by
        intro k hk0 hk1
        have hk_cases : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 ∨ k = 5 ∨ k = 6 ∨ k = 7 ∨
                        k = 8 ∨ k = 9 ∨ k = 10 ∨ k = 11 ∨ k = 12 ∨ k = 13 ∨ k = 14 ∨ k = 15 := by omega
        rcases hk_cases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                             rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
        all_goals exact (sparseBuf_get_le32 1536 fo _ (by decide) (by decide) (by decide) (by decide) (by decide)).trans (by decide)
      unfold pe_checked_scan_ddirs_typed; simp only [show ¬ ((16 : Int) ≤ 0) by omega, ↓reduceDIte]
      have hstep : ∀ n : Nat, ∀ d' : Int, 0 ≤ d' → 16 - d' ≤ (n : Int) →
          pe_checked_scan_ddirs_loop_typed (sparseBuf 1536 fo) 0 200 d' 16 1536 8192 1024 (n : Int) (by omega) = 1024 := by
        intro n; induction n with
        | zero => intro d' hd' hle; rw [pe_checked_scan_ddirs_loop_typed]; simp only [show d' ≥ 16 by omega, ↓reduceDIte]
        | succ n' ih =>
          intro d' hd' hle
          by_cases hge : d' ≥ 16
          · rw [pe_checked_scan_ddirs_loop_typed]; simp only [hge, ↓reduceDIte]
          · rw [pe_checked_scan_ddirs_loop_typed]
            simp only [hge, show ¬ (((n' + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
            have h1 : pe_checked_validate_one_ddir_typed (sparseBuf 1536 fo) 0 200 d' 1536 8192 1024 = 1024 := by
              unfold pe_checked_validate_one_ddir_typed; dsimp only
              simp only [hkz_all d' hd' (by omega), ↓reduceDIte]
            rw [h1]
            simp only [show ¬ ((1024 : Int) < 0) by omega, ↓reduceDIte, show ((n' + 1 : Nat) : Int) - 1 = (n' : Int) by omega]
            exact ih (d' + 1) (by omega) (by omega)
      exact hstep 16 0 (by omega) (by omega)
    have hbd_eq : pe_checked_validate_pe_body_typed (sparseBuf 1536 fo) 0 1536 8 64 pe_checked_pe_meta_new_typed =
        pe_checked_meta_fail_typed pe_checked_pe_meta_new_typed (-11) := by
      have hspec := pe_nx_aslr_and_overlay_policy_spec (sparseBuf 1536 fo) 0 1536 8 64
        pe_checked_pe_meta_new_typed hnew_len
      dsimp only at hspec
      rw [hns, hos, hmag] at hspec
      simp only [decide_true, ↓reduceIte] at hspec
      rw [hsa, hfa, hsi, hsh, hdll, hnd, show (0 : Int) + 64 + 24 + 240 = 328 by omega,
          show (0 : Int) + 64 + 24 + 112 = 200 by omega, hsec, hdd] at hspec
      exact (hspec (by omega) (by decide) (by omega)).2.1 (fun h => by exact Bool.noConfusion h.1) ⟨by decide, by omega⟩
    rw [hbd_eq]
    exact (pe_meta_fail_clears_slots_1_to_9 pe_checked_pe_meta_new_typed (-11) hnew_len).2.2.2.2

/-- Theorem 25: Concrete witnesses for `pe-encode-min64-size`, `pe-encode-min64-check` (`-1`, `-12`,
    `1024`), `pe-encode-min64-into` error-leaves-`dst`-untouched on `-1` and `-12`, and BOTH
    AMD64 (`0x8664 = 34404`) and ARM64 (`0xAA64 = 43620`) encode-then-validate round-trips
    under `flags = 15` (all 4 security flags enabled!). -/
theorem witness_encode_roundtrip_amd64_arm64_and_neg12 :
    pe_checked_pe_encode_min64_size_typed 4 = 1024 ∧
    pe_checked_pe_encode_min64_size_typed 0 = -1 ∧
    pe_checked_pe_encode_min64_check_typed 332 4 1024 0 = -1 ∧
    pe_checked_pe_encode_min64_check_typed 34404 4 512 0 = -12 ∧
    pe_checked_pe_encode_min64_check_typed 34404 4 1024 0 = 1024 ∧
    pe_checked_pe_encode_min64_check_typed 43620 4 1024 0 = 1024 ∧
    pe_checked_pe_encode_min64_into_typed 332 witness_code_amd64 0 4 witness_dst1024 0 = witness_dst1024 ∧
    pe_checked_pe_encode_min64_into_typed 34404 witness_code_amd64 0 4 witness_dst512 0 = witness_dst512 ∧
    (let amd := pe_checked_pe_encode_min64_into_typed 34404 witness_code_amd64 0 4 witness_dst1024 0
     pe_checked_pe_has_magic_p_typed amd 0 1024 = true ∧
     pe_checked_pe_validate_typed amd 0 1024 15 16 65536 = 1024 ∧
     pe_checked_pe_valid_p_typed amd 0 1024 15 16 65536 = true ∧
     pe_checked_pe_validate_into_typed amd 0 1024 15 16 65536 witness_dirtyMeta =
       pe_checked_meta_write_typed witness_dirtyMeta 1024 1 34404 1 4096 8192 512 33120 1024 64) ∧
    (let arm := pe_checked_pe_encode_min64_into_typed 43620 witness_code_amd64 0 4 witness_dst1024 0
     pe_checked_pe_has_magic_p_typed arm 0 1024 = true ∧
     pe_checked_pe_validate_typed arm 0 1024 15 16 65536 = 1024 ∧
     pe_checked_pe_valid_p_typed arm 0 1024 15 16 65536 = true ∧
     pe_checked_pe_validate_into_typed arm 0 1024 15 16 65536 witness_dirtyMeta =
       pe_checked_meta_write_typed witness_dirtyMeta 1024 1 43620 1 4096 8192 512 33120 1024 64) := by
  have hspan : pe_checked_check_span_typed (aU8VecLenTyped witness_code_amd64) 0 4 = true := by
    rw [witness_code_amd64_len]; decide
  have hamd := pe_encode_min64_into_roundtrip_universal 34404 witness_code_amd64 0 4 witness_dst1024
    0 15 16 65536 witness_dirtyMeta (Or.inl rfl) hspan (by omega) (by omega)
    (by rw [witness_dst1024_len]; omega) (by omega) (by omega) (by omega)
    (by rw [witness_dirtyMeta_len]; omega)
  have harm := pe_encode_min64_into_roundtrip_universal 43620 witness_code_amd64 0 4 witness_dst1024
    0 15 16 65536 witness_dirtyMeta (Or.inr rfl) hspan (by omega) (by omega)
    (by rw [witness_dst1024_len]; omega) (by omega) (by omega) (by omega)
    (by rw [witness_dirtyMeta_len]; omega)
  dsimp only at hamd harm
  refine ⟨rfl, rfl, rfl, rfl, rfl, rfl, ?_, ?_,
          ⟨hamd.2.1, hamd.2.2.1, hamd.2.2.2.1, hamd.2.2.2.2⟩,
          ⟨harm.2.1, harm.2.2.1, harm.2.2.2.1, harm.2.2.2.2⟩⟩
  · exact pe_encode_min64_into_error_leaves_dst_untouched 332 witness_code_amd64 0 4 witness_dst1024 0
      (Or.inr (by rw [witness_dst1024_len]; decide))
  · exact pe_encode_min64_into_error_leaves_dst_untouched 34404 witness_code_amd64 0 4 witness_dst512 0
      (Or.inr (by rw [witness_dst512_len]; decide))

/-- Theorem 26: Concrete verification of all 16 valid flag combinations (`0..15`), out-of-range
    flags (`-1`, `16`), and non-empty distinct error messages for `-1..-12` plus `"pe: ok"`. -/
theorem witness_all_flags_0_to_15_and_err_msgs :
    pe_checked_pe_flags_valid_p_typed (-1) = false ∧
    pe_checked_pe_flags_valid_p_typed 0 = true ∧
    pe_checked_pe_flags_valid_p_typed 1 = true ∧
    pe_checked_pe_flags_valid_p_typed 2 = true ∧
    pe_checked_pe_flags_valid_p_typed 3 = true ∧
    pe_checked_pe_flags_valid_p_typed 4 = true ∧
    pe_checked_pe_flags_valid_p_typed 5 = true ∧
    pe_checked_pe_flags_valid_p_typed 6 = true ∧
    pe_checked_pe_flags_valid_p_typed 7 = true ∧
    pe_checked_pe_flags_valid_p_typed 8 = true ∧
    pe_checked_pe_flags_valid_p_typed 9 = true ∧
    pe_checked_pe_flags_valid_p_typed 10 = true ∧
    pe_checked_pe_flags_valid_p_typed 11 = true ∧
    pe_checked_pe_flags_valid_p_typed 12 = true ∧
    pe_checked_pe_flags_valid_p_typed 13 = true ∧
    pe_checked_pe_flags_valid_p_typed 14 = true ∧
    pe_checked_pe_flags_valid_p_typed 15 = true ∧
    pe_checked_pe_flags_valid_p_typed 16 = false ∧
    (pe_checked_pe_err_msg_typed (-1)).length > 0 ∧
    (pe_checked_pe_err_msg_typed (-2)).length > 0 ∧
    (pe_checked_pe_err_msg_typed (-3)).length > 0 ∧
    (pe_checked_pe_err_msg_typed (-4)).length > 0 ∧
    (pe_checked_pe_err_msg_typed (-5)).length > 0 ∧
    (pe_checked_pe_err_msg_typed (-6)).length > 0 ∧
    (pe_checked_pe_err_msg_typed (-7)).length > 0 ∧
    (pe_checked_pe_err_msg_typed (-8)).length > 0 ∧
    (pe_checked_pe_err_msg_typed (-9)).length > 0 ∧
    (pe_checked_pe_err_msg_typed (-10)).length > 0 ∧
    (pe_checked_pe_err_msg_typed (-11)).length > 0 ∧
    (pe_checked_pe_err_msg_typed (-12)).length > 0 ∧
    pe_checked_pe_err_msg_typed 0 = [112, 101, 58, 32, 111, 107] := by
  decide

/-! ## Section 4: Axiom Audit for Every Public Theorem (28 / 28) -/

#print axioms pe_flags_valid_iff_and_bits
#print axioms pe_has_magic_iff
#print axioms pe_meta_new_and_rc_spec
#print axioms pe_clear_short_meta_clears_all_slots
#print axioms pe_meta_fail_clears_slots_1_to_9
#print axioms pe_validate_bad_args_neg1
#print axioms pe_validate_dos_sig_coff_errors
#print axioms pe_pow2_u32_and_aligned_spec
#print axioms pe_validate_opt_hdr_spec
#print axioms pe_validate_one_sec_and_wx_spec
#print axioms pe_scan_secs_loop_sound
#print axioms pe_secs_overlap_and_check_overlaps_sound
#print axioms pe_scan_win_certs_spec
#print axioms pe_validate_one_ddir_spec
#print axioms pe_scan_ddirs_sound
#print axioms pe_nx_aslr_and_overlay_policy_spec
#print axioms pe_validate_wrapper_equiv
#print axioms pe_encode_min64_size_and_check_spec
#print axioms pe_encode_min64_into_error_leaves_dst_untouched
#print axioms pe_encode_min64_into_roundtrip_universal
#print axioms pe_err_msg_complete_spec
#print axioms pe_validate_into_complete_success_spec
#print axioms witness_err_neg1_to_neg4_args_dos_sig_coff
#print axioms witness_err_neg5_opt_hdr_pe32_and_pe32plus
#print axioms witness_err_neg6_and_neg7_sec_and_ddirs
#print axioms witness_err_neg8_to_neg11_security_policies
#print axioms witness_encode_roundtrip_amd64_arm64_and_neg12
#print axioms witness_all_flags_0_to_15_and_err_msgs

end PeCheckedProof
