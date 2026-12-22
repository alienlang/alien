-- @alien-proof: extracted
/-
  PngCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/png_checked.aln` (RFC 2083 / ISO 15948 PNG Image Header & Chunk
  Anti-CVE Validator, Branchless IEEE CRC-32, and Minimal 1x1 RGBA8 Encoder),
  extracted mechanically into `PngCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import PngCheckedExtracted

namespace PngCheckedProof
open AlienPrelude PngCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Private Vector & `AVal` Extraction Helpers -/

private theorem bool_eq_true_of_ne_false {b : Bool} (h : b ≠ false) : b = true := by
  cases b with | false => exact False.elim (h rfl) | true => rfl

private theorem in61_of_bounds {n : Int} (hlo : -1152921504606846976 ≤ n)
    (hhi : n ≤ 1152921504606846975) : aIn61 (AVal.int n) = true := by
  simp only [aIn61, decide_eq_true_eq]; exact ⟨hlo, hhi⟩

private theorem bounds_of_in61 {n : Int} (h : aIn61 (AVal.int n) = true) :
    -1152921504606846976 ≤ n ∧ n ≤ 1152921504606846975 := by
  simp only [aIn61, decide_eq_true_eq] at h; exact h

private theorem aGuard_true {v : AVal} : aGuard true v = v := rfl

private theorem aGuardTy_true [AValModel] {x v : AVal} : aGuardTy true x v = v := rfl

private theorem aGuardTy_i64vec [AValModel] {v : AVal} {xs : List Int} (hv : v = AVal.i64vec xs) :
    aGuardTy (aIsI64Vec v) v v = AVal.i64vec xs := by
  subst hv; rfl

private theorem aRet61_int (n : Int) (hlo : -1152921504606846976 ≤ n)
    (hhi : n ≤ 1152921504606846975) : aRet61 (AVal.int n) = AVal.int n := by
  simp only [aRet61, in61_of_bounds hlo hhi, ↓reduceIte]

private theorem aTruth_or_true {a b : AVal} (h : aTruth a = true) :
    aTruth (if aTruth a = true then a else b) = true := by
  rw [h]; simp only [↓reduceIte, h]

private theorem aTruth_or_false {a b : AVal} (h : aTruth a = false) :
    aTruth (if aTruth a = true then a else b) = aTruth b := by
  rw [h]; rfl

private theorem aTruth_or_bool_true {b : Bool} {y : AVal} (h : b = true) :
    aTruth (if b = true then aBool b else y) = true := by
  subst h; rfl

private theorem aTruth_or_bool_false {b : Bool} {y : AVal} (h : b = false) :
    aTruth (if b = true then aBool b else y) = aTruth y := by
  subst h; rfl

private theorem i64Len_set (xs : List Int) (i v : Int) :
    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem i64Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 ≤ i)
    (hi1 : i < aI64VecLenTyped xs) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) i = v := by
  rw [show aI64VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aI64VecRefTyped aI64VecSetTyped
  have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]

private theorem i64Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 ≤ i) (hj0 : 0 ≤ j)
    (hne : j ≠ i) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) j = aI64VecRefTyped xs j := by
  unfold aI64VecRefTyped aI64VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem put_i64_len (mt : List Int) (i v : Int) :
    aI64VecLenTyped (png_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold png_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (png_checked_put_i64_typed mt i v) i = v := by
  unfold png_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (png_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold png_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (png_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold png_checked_meta_write_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (png_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold png_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem get_u8_bounds (buf : List Int) (i : Int) :
    0 ≤ png_checked_get_u8_typed buf i ∧ png_checked_get_u8_typed buf i ≤ 255 := by
  unfold png_checked_get_u8_typed
  split
  · unfold aU8VecRefTyped aU8Wrap; dsimp only; split <;> (try split) <;> omega
  · omega

private theorem get_be32_bounds (buf : List Int) (p : Int) :
    0 ≤ png_checked_get_be32_typed buf p ∧ png_checked_get_be32_typed buf p ≤ 4294967295 := by
  unfold png_checked_get_be32_typed
  have h0 := get_u8_bounds buf p
  have h1 := get_u8_bounds buf (p + 1)
  have h2 := get_u8_bounds buf (p + 2)
  have h3 := get_u8_bounds buf (p + 3)
  omega

private theorem aCaseHit_int [AValModel] (a b : Int) :
    aCaseHit (AVal.int a) [AVal.int b] = aBool (decide (a = b)) := by
  unfold aCaseHit aHasNaN aHasDataTagIntCmp aValEq
  simp only [Bool.false_or, Bool.false_eq_true, ↓reduceIte, beq_iff_eq]; rfl

private theorem aval_check_bounds [AValModel] (n pos end_ : Int)
    (hn : aIn61 (AVal.int n) = true) (hp : aIn61 (AVal.int pos) = true)
    (he : aIn61 (AVal.int end_) = true) :
    png_checked_check_bounds (AVal.int n) (AVal.int pos) (AVal.int end_) =
      aBool (png_checked_check_bounds_typed n pos end_) := by
  unfold png_checked_check_bounds png_checked_check_bounds_typed
  simp only [hn, hp, he, aGuard_true, aGe, aLe, aTruth_aBool]
  by_cases h1 : n ≥ 0
  · by_cases h2 : pos ≥ 0
    · by_cases h3 : pos ≤ end_
      · simp only [h1, h2, h3, decide_true, ↓reduceIte, Bool.true_and]
      · simp only [h1, h2, h3, decide_true, decide_false, Bool.false_eq_true, ↓reduceIte, Bool.true_and, Bool.false_and, aBool]
    · simp only [h1, h2, decide_true, decide_false, Bool.false_eq_true, ↓reduceIte, Bool.true_and, Bool.false_and, aBool]
  · simp only [h1, decide_false, Bool.false_eq_true, ↓reduceIte, Bool.false_and, aBool]

private theorem aval_check_span [AValModel] (n pos k : Int)
    (hn : aIn61 (AVal.int n) = true) (hp : aIn61 (AVal.int pos) = true)
    (hk : aIn61 (AVal.int k) = true) :
    png_checked_check_span (AVal.int n) (AVal.int pos) (AVal.int k) =
      aBool (png_checked_check_span_typed n pos k) := by
  unfold png_checked_check_span png_checked_check_span_typed
  simp only [hn, hp, hk, aGuard_true, aGe, aLe, aSub, aTruth_aBool]
  by_cases h1 : n ≥ 0
  · by_cases h2 : pos ≥ 0
    · by_cases h3 : pos ≤ n
      · by_cases h4 : k ≥ 0
        · simp only [h1, h2, h3, h4, decide_true, ↓reduceIte, Bool.true_and]
        · simp only [h1, h2, h3, h4, decide_true, decide_false, Bool.false_eq_true, ↓reduceIte, Bool.true_and, Bool.false_and, aBool]
      · simp only [h1, h2, h3, decide_true, decide_false, Bool.false_eq_true, ↓reduceIte, Bool.true_and, Bool.false_and, aBool]
    · simp only [h1, h2, decide_true, decide_false, Bool.false_eq_true, ↓reduceIte, Bool.true_and, Bool.false_and, aBool]
  · simp only [h1, decide_false, Bool.false_eq_true, ↓reduceIte, Bool.false_and, aBool]

private theorem aval_flags_valid [AValModel] (flags : Int)
    (hf : aIn61 (AVal.int flags) = true) :
    png_checked_png_flags_valid_p (AVal.int flags) =
      aBool (png_checked_png_flags_valid_p_typed flags) := by
  unfold png_checked_png_flags_valid_p png_checked_png_flags_valid_p_typed
  simp only [hf, aGuard_true, aGe, aLe, aTruth_aBool]
  by_cases h1 : flags ≥ 0
  · simp only [h1, decide_true, ↓reduceIte, Bool.true_and]
  · simp only [h1, decide_false, Bool.false_eq_true, ↓reduceIte, Bool.false_and, aBool]

private theorem aval_flag_set [AValModel] (flags bit : Int)
    (hf : aIn61 (AVal.int flags) = true) (hb : aIn61 (AVal.int bit) = true) :
    png_checked_flag_set_p (AVal.int flags) (AVal.int bit) =
      aBool (png_checked_flag_set_p_typed flags bit) := by
  unfold png_checked_flag_set_p png_checked_flag_set_p_typed
  simp only [hf, hb, aGuard_true, aCaseHit_int, aTruth_aBool]
  by_cases h1 : bit = 1
  · subst h1; simp only [decide_true, ↓reduceIte, ↓reduceDIte, aMod, show ((2 : Int) == 0) = false by decide, Bool.false_eq_true, aNumEq]
  · by_cases h2 : bit = 2
    · subst h2; simp only [show ¬ ((2 : Int) = 1) by omega, decide_false, decide_true, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aDiv, aMod, show ((2 : Int) == 0) = false by decide, aNumEq]
    · by_cases h4 : bit = 4
      · subst h4; simp only [show ¬ ((4 : Int) = 1) by omega, show ¬ ((4 : Int) = 2) by omega, decide_false, decide_true, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aDiv, aMod, show ((4 : Int) == 0) = false by decide, show ((2 : Int) == 0) = false by decide, aNumEq]
      · by_cases h8 : bit = 8
        · subst h8; simp only [show ¬ ((8 : Int) = 1) by omega, show ¬ ((8 : Int) = 2) by omega, show ¬ ((8 : Int) = 4) by omega, decide_false, decide_true, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aDiv, aMod, show ((8 : Int) == 0) = false by decide, show ((2 : Int) == 0) = false by decide, aNumEq]
        · by_cases h16 : bit = 16
          · subst h16; simp only [show ¬ ((16 : Int) = 1) by omega, show ¬ ((16 : Int) = 2) by omega, show ¬ ((16 : Int) = 4) by omega, show ¬ ((16 : Int) = 8) by omega, decide_false, decide_true, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aDiv, aMod, show ((16 : Int) == 0) = false by decide, show ((2 : Int) == 0) = false by decide, aNumEq]
          · simp only [h1, h2, h4, h8, h16, decide_false, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aBool]

private theorem aval_get_u8 [AValModel] (buf : List Int) (i : Int)
    (hi : aIn61 (AVal.int i) = true) :
    png_checked_get_u8 (AVal.u8vec buf) (AVal.int i) =
      AVal.int (png_checked_get_u8_typed buf i) := by
  unfold png_checked_get_u8 png_checked_get_u8_typed
  simp only [aIsU8Vec, aGuardTy_true, hi, aGuard_true, aGe, aLt, aU8VecLen, aTruth_aBool]
  have hlen : aU8VecLenTyped buf = (buf.length : Int) := Int.ofNat_eq_natCast _
  by_cases h0 : i ≥ 0
  · by_cases h1 : i < (buf.length : Int)
    · have hlt : i.toNat < buf.length := by omega
      have hv : buf[i.toNat]? = some (buf[i.toNat]'hlt) := List.getElem?_eq_getElem hlt
      have hcond : ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped buf))) = true := by
        rw [hlen]; simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨h0, h1⟩
      rw [hcond]
      simp only [h0, h1, decide_true, ↓reduceIte, aTruth_aBool, ↓reduceDIte,
                 aU8VecRef, aU8VecRefTyped, show ¬ (i < 0) by omega, hv, Option.getD_some]
      have hw : 0 ≤ aU8Wrap (buf[i.toNat]'hlt) ∧ aU8Wrap (buf[i.toNat]'hlt) ≤ 255 := by
        unfold aU8Wrap; omega
      exact aRet61_int (aU8Wrap (buf[i.toNat]'hlt)) (by omega) (by omega)
    · have hcond : ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped buf))) = false := by
        rw [hlen]; simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; exact Or.inr h1
      rw [hcond]
      simp only [h0, h1, decide_true, decide_false, ↓reduceIte, aTruth_aBool,
                 Bool.false_eq_true, ↓reduceDIte]
      exact aRet61_int 0 (by omega) (by omega)
  · have hcond : ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped buf))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; exact Or.inl h0
    rw [hcond]
    simp only [h0, decide_false, Bool.false_eq_true, ↓reduceIte, aTruth, ↓reduceDIte]
    exact aRet61_int 0 (by omega) (by omega)

private theorem aval_get_be32 [AValModel] (buf : List Int) (p : Int)
    (hp : aIn61 (AVal.int p) = true) (hp3 : p + 3 ≤ 1152921504606846975) :
    png_checked_get_be32 (AVal.u8vec buf) (AVal.int p) =
      AVal.int (png_checked_get_be32_typed buf p) := by
  have hb := bounds_of_in61 hp
  have hp1 : aIn61 (AVal.int (p + 1)) = true := in61_of_bounds (by omega) (by omega)
  have hp2 : aIn61 (AVal.int (p + 2)) = true := in61_of_bounds (by omega) (by omega)
  have hp3' : aIn61 (AVal.int (p + 3)) = true := in61_of_bounds (by omega) (by omega)
  unfold png_checked_get_be32
  simp only [aIsU8Vec, aGuardTy_true, hp, aGuard_true, aAdd,
             aval_get_u8 buf p hp, aval_get_u8 buf (p + 1) hp1,
             aval_get_u8 buf (p + 2) hp2, aval_get_u8 buf (p + 3) hp3', aMul]
  change aRet61 (AVal.int (png_checked_get_be32_typed buf p)) =
    AVal.int (png_checked_get_be32_typed buf p)
  have hbe := get_be32_bounds buf p
  exact aRet61_int (png_checked_get_be32_typed buf p) (by omega) (by omega)

private theorem aBool_or_step (a b : Bool) :
    (if a = true then aBool a else aBool b) = aBool (a || b) := by
  cases a <;> cases b <;> rfl

private theorem aval_ct_bd_valid [AValModel] (ct bd : Int)
    (hct : aIn61 (AVal.int ct) = true) (hbd : aIn61 (AVal.int bd) = true) :
    png_checked_png_ct_bd_valid_p (AVal.int ct) (AVal.int bd) =
      aBool (png_checked_png_ct_bd_valid_p_typed ct bd) := by
  unfold png_checked_png_ct_bd_valid_p png_checked_png_ct_bd_valid_p_typed
  simp only [hct, hbd, aGuard_true, aCaseHit_int, aNumEq, aTruth_aBool]
  by_cases h0 : ct = 0
  · subst h0; simp only [decide_true, ↓reduceIte, ↓reduceDIte, aBool_or_step, Bool.or_assoc]
  · by_cases h2 : ct = 2
    · subst h2; simp only [show ¬ ((2 : Int) = 0) by omega, decide_false, decide_true, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aBool_or_step]
    · by_cases h3 : ct = 3
      · subst h3; simp only [show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 2) by omega, decide_false, decide_true, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aBool_or_step, Bool.or_assoc]
      · by_cases h4 : ct = 4
        · subst h4; simp only [show ¬ ((4 : Int) = 0) by omega, show ¬ ((4 : Int) = 2) by omega, show ¬ ((4 : Int) = 3) by omega, decide_false, decide_true, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aBool_or_step]
        · by_cases h6 : ct = 6
          · subst h6; simp only [show ¬ ((6 : Int) = 0) by omega, show ¬ ((6 : Int) = 2) by omega, show ¬ ((6 : Int) = 3) by omega, show ¬ ((6 : Int) = 4) by omega, decide_false, decide_true, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aBool_or_step]
          · simp only [h0, h2, h3, h4, h6, decide_false, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aBool]

private theorem aval_png_bpp [AValModel] (ct bd : Int)
    (hct : aIn61 (AVal.int ct) = true) (hbd : aIn61 (AVal.int bd) = true) :
    png_checked_png_bpp (AVal.int ct) (AVal.int bd) =
      AVal.int (png_checked_png_bpp_typed ct bd) := by
  unfold png_checked_png_bpp png_checked_png_bpp_typed
  simp only [hct, hbd, aGuard_true, aval_ct_bd_valid ct bd hct hbd, aNot, aTruth_aBool]
  by_cases hv : png_checked_png_ct_bd_valid_p_typed ct bd = true
  · simp only [hv, Bool.not_true, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte]
    unfold png_checked_png_ct_bd_valid_p_typed at hv
    by_cases h0 : ct = 0
    · subst h0
      simp only [↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq] at hv
      have hbd16 : 1 ≤ bd ∧ bd ≤ 16 := by omega
      simp only [aCaseHit_int, decide_true, aTruth_aBool, ↓reduceIte, ↓reduceDIte]
      exact aRet61_int bd (by omega) (by omega)
    · by_cases h2 : ct = 2
      · subst h2
        simp only [show ¬ ((2 : Int) = 0) by omega, ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq] at hv
        have hbd16 : 8 ≤ bd ∧ bd ≤ 16 := by omega
        simp only [aCaseHit_int, show ¬ ((2 : Int) = 0) by omega, decide_false, decide_true,
                   Bool.false_eq_true, aTruth_aBool, ↓reduceIte, ↓reduceDIte, aMul]
        exact aRet61_int (3 * bd) (by omega) (by omega)
      · by_cases h3 : ct = 3
        · subst h3
          simp only [show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte,
                     Bool.or_eq_true, decide_eq_true_eq] at hv
          have hbd8 : 1 ≤ bd ∧ bd ≤ 8 := by omega
          simp only [aCaseHit_int, show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 2) by omega,
                     decide_false, decide_true, Bool.false_eq_true, aTruth_aBool, ↓reduceIte, ↓reduceDIte]
          exact aRet61_int bd (by omega) (by omega)
        · by_cases h4 : ct = 4
          · subst h4
            simp only [show ¬ ((4 : Int) = 0) by omega, show ¬ ((4 : Int) = 2) by omega,
                       show ¬ ((4 : Int) = 3) by omega, ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq] at hv
            have hbd16 : 8 ≤ bd ∧ bd ≤ 16 := by omega
            simp only [aCaseHit_int, show ¬ ((4 : Int) = 0) by omega, show ¬ ((4 : Int) = 2) by omega,
                       show ¬ ((4 : Int) = 3) by omega, decide_false, decide_true, Bool.false_eq_true,
                       aTruth_aBool, ↓reduceIte, ↓reduceDIte, aMul]
            exact aRet61_int (2 * bd) (by omega) (by omega)
          · by_cases h6 : ct = 6
            · subst h6
              simp only [show ¬ ((6 : Int) = 0) by omega, show ¬ ((6 : Int) = 2) by omega,
                         show ¬ ((6 : Int) = 3) by omega, show ¬ ((6 : Int) = 4) by omega,
                         ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq] at hv
              have hbd16 : 8 ≤ bd ∧ bd ≤ 16 := by omega
              simp only [aCaseHit_int, show ¬ ((6 : Int) = 0) by omega, show ¬ ((6 : Int) = 2) by omega,
                         show ¬ ((6 : Int) = 3) by omega, show ¬ ((6 : Int) = 4) by omega,
                         decide_false, decide_true, Bool.false_eq_true, aTruth_aBool, ↓reduceIte, ↓reduceDIte, aMul]
              exact aRet61_int (4 * bd) (by omega) (by omega)
            · simp only [h0, h2, h3, h4, h6, ↓reduceDIte, Bool.false_eq_true] at hv
  · simp only [hv, Bool.not_false, ↓reduceIte, ↓reduceDIte]
    exact aRet61_int (-1) (by omega) (by omega)

private theorem aval_put_i64 [AValModel] (mt : List Int) (i v : Int)
    (hi : aIn61 (AVal.int i) = true) (hv : aIn61 (AVal.int v) = true) :
    png_checked_put_i64 (AVal.i64vec mt) (AVal.int i) (AVal.int v) =
      AVal.i64vec (png_checked_put_i64_typed mt i v) := by
  unfold png_checked_put_i64 png_checked_put_i64_typed
  simp only [aIsI64Vec, aGuardTy_true, hi, hv, aGuard_true]
  apply aGuardTy_i64vec
  simp only [aGe, aLt, aI64VecLen, aTruth_aBool]
  have hlen : aI64VecLenTyped mt = (mt.length : Int) := Int.ofNat_eq_natCast _
  by_cases h0 : i ≥ 0
  · by_cases h1 : i < (mt.length : Int)
    · have hcond : ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true := by
        rw [hlen]; simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨h0, h1⟩
      rw [hcond]
      simp only [h0, h1, decide_true, ↓reduceIte, aTruth_aBool, ↓reduceDIte,
                 aI64VecSet, aI64VecSetTyped, show ¬ (i < 0) by omega,
                 show ¬ (i ≥ Int.ofNat mt.length) by rw [Int.ofNat_eq_natCast]; omega,
                 decide_false, Bool.or_false, Bool.false_eq_true]
    · have hcond : ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = false := by
        rw [hlen]; simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; exact Or.inr h1
      rw [hcond]
      simp only [h0, h1, decide_true, decide_false, ↓reduceIte, aTruth_aBool,
                 Bool.false_eq_true, ↓reduceDIte]
  · have hcond : ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; exact Or.inl h0
    rw [hcond]
    simp only [h0, decide_false, Bool.false_eq_true, ↓reduceIte, aTruth, ↓reduceDIte]

private theorem aval_meta_write [AValModel] (mt : List Int)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int)
    (h0 : aIn61 (AVal.int s0) = true) (h1 : aIn61 (AVal.int s1) = true)
    (h2 : aIn61 (AVal.int s2) = true) (h3 : aIn61 (AVal.int s3) = true)
    (h4 : aIn61 (AVal.int s4) = true) (h5 : aIn61 (AVal.int s5) = true)
    (h6 : aIn61 (AVal.int s6) = true) (h7 : aIn61 (AVal.int s7) = true)
    (h8 : aIn61 (AVal.int s8) = true) (h9 : aIn61 (AVal.int s9) = true) :
    png_checked_meta_write (AVal.i64vec mt) (AVal.int s0) (AVal.int s1) (AVal.int s2)
      (AVal.int s3) (AVal.int s4) (AVal.int s5) (AVal.int s6) (AVal.int s7)
      (AVal.int s8) (AVal.int s9) =
      AVal.i64vec (png_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) := by
  unfold png_checked_meta_write png_checked_meta_write_typed
  simp only [aIsI64Vec, aGuardTy_true, h0, h1, h2, h3, h4, h5, h6, h7, h8, h9, aGuard_true]
  apply aGuardTy_i64vec
  simp only [aLt, aI64VecLen, aI64VecLenTyped, Int.ofNat_eq_natCast, aTruth_aBool]
  by_cases hlt : (mt.length : Int) < 10
  · simp only [hlt, decide_true, ↓reduceIte, ↓reduceDIte]
  · simp only [hlt, decide_false, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte]
    rw [aval_put_i64 _ 0 s0 (by decide) h0, aval_put_i64 _ 1 s1 (by decide) h1,
        aval_put_i64 _ 2 s2 (by decide) h2, aval_put_i64 _ 3 s3 (by decide) h3,
        aval_put_i64 _ 4 s4 (by decide) h4, aval_put_i64 _ 5 s5 (by decide) h5,
        aval_put_i64 _ 6 s6 (by decide) h6, aval_put_i64 _ 7 s7 (by decide) h7,
        aval_put_i64 _ 8 s8 (by decide) h8, aval_put_i64 _ 9 s9 (by decide) h9]

private theorem aval_meta_fail [AValModel] (mt : List Int) (err : Int)
    (herr : aIn61 (AVal.int err) = true) :
    png_checked_meta_fail (AVal.i64vec mt) (AVal.int err) =
      AVal.i64vec (png_checked_meta_fail_typed mt err) := by
  unfold png_checked_meta_fail png_checked_meta_fail_typed
  simp only [aIsI64Vec, aGuardTy_true, herr, aGuard_true]
  apply aGuardTy_i64vec
  rw [aval_meta_write _ _ _ _ _ _ _ _ _ _ _ herr (by decide) (by decide) (by decide)
        (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]

private theorem aval_has_sig [AValModel] (buf : List Int) (pos end_ : Int)
    (hbuf : aIn61 (AVal.int (buf.length : Int)) = true)
    (hp : aIn61 (AVal.int pos) = true) (he : aIn61 (AVal.int end_) = true)
    (hp7 : pos + 7 ≤ 1152921504606846975) :
    png_checked_png_has_sig_p (AVal.u8vec buf) (AVal.int pos) (AVal.int end_) =
      aBool (png_checked_png_has_sig_p_typed buf pos end_) := by
  have hb := bounds_of_in61 hp
  have hp1 : aIn61 (AVal.int (pos + 1)) = true := in61_of_bounds (by omega) (by omega)
  have hp2 : aIn61 (AVal.int (pos + 2)) = true := in61_of_bounds (by omega) (by omega)
  have hp3 : aIn61 (AVal.int (pos + 3)) = true := in61_of_bounds (by omega) (by omega)
  have hp4 : aIn61 (AVal.int (pos + 4)) = true := in61_of_bounds (by omega) (by omega)
  have hp5 : aIn61 (AVal.int (pos + 5)) = true := in61_of_bounds (by omega) (by omega)
  have hp6 : aIn61 (AVal.int (pos + 6)) = true := in61_of_bounds (by omega) (by omega)
  have hp7' : aIn61 (AVal.int (pos + 7)) = true := in61_of_bounds (by omega) (by omega)
  unfold png_checked_png_has_sig_p png_checked_png_has_sig_p_typed
  simp only [aIsU8Vec, aGuardTy_true, hp, he, aGuard_true, aU8VecLen, aU8VecLenTyped,
             Int.ofNat_eq_natCast, aval_check_bounds (buf.length : Int) pos end_ hbuf hp he,
             aTruth_aBool, aSub, aGe, aAdd, aNumEq,
             aval_get_u8 buf pos hp, aval_get_u8 buf (pos + 1) hp1,
             aval_get_u8 buf (pos + 2) hp2, aval_get_u8 buf (pos + 3) hp3,
             aval_get_u8 buf (pos + 4) hp4, aval_get_u8 buf (pos + 5) hp5,
             aval_get_u8 buf (pos + 6) hp6, aval_get_u8 buf (pos + 7) hp7']
  by_cases hcb : png_checked_check_bounds_typed (buf.length : Int) pos end_ = true
  · simp only [hcb, ↓reduceIte, ↓reduceDIte]
    by_cases h8 : end_ - pos ≥ 8
    · simp only [h8, decide_true, ↓reduceIte, ↓reduceDIte]
      by_cases b0 : png_checked_get_u8_typed buf pos = 137
      · simp only [b0, decide_true, ↓reduceIte, ↓reduceDIte]
        by_cases b1 : png_checked_get_u8_typed buf (pos + 1) = 80
        · simp only [b1, decide_true, ↓reduceIte, ↓reduceDIte]
          by_cases b2 : png_checked_get_u8_typed buf (pos + 2) = 78
          · simp only [b2, decide_true, ↓reduceIte, ↓reduceDIte]
            by_cases b3 : png_checked_get_u8_typed buf (pos + 3) = 71
            · simp only [b3, decide_true, ↓reduceIte, ↓reduceDIte]
              by_cases b4 : png_checked_get_u8_typed buf (pos + 4) = 13
              · simp only [b4, decide_true, ↓reduceIte, ↓reduceDIte]
                by_cases b5 : png_checked_get_u8_typed buf (pos + 5) = 10
                · simp only [b5, decide_true, ↓reduceIte, ↓reduceDIte]
                  by_cases b6 : png_checked_get_u8_typed buf (pos + 6) = 26
                  · simp only [b6, decide_true, ↓reduceIte, ↓reduceDIte]
                  · simp only [b6, decide_false, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aBool]
                · simp only [b5, decide_false, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aBool]
              · simp only [b4, decide_false, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aBool]
            · simp only [b3, decide_false, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aBool]
          · simp only [b2, decide_false, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aBool]
        · simp only [b1, decide_false, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aBool]
      · simp only [b0, decide_false, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aBool]
    · simp only [h8, decide_false, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aBool]
  · simp only [hcb, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aBool]

/-! ## Section 2: Pass 1 Universal Structural Theorems (Flags, 61-Bit, Meta, Sig, Chunk Frame, IHDR) -/

/-- Universal Theorem 1: exact specification of `png-flags-valid?` (`0 <= flags <= 31`) and
    strict IEEE CRC-32 default-on / override policy (`FLAG-SKIP-CRC=8`, `FLAG-VERIFY-CRC=16`). -/
theorem png_flags_and_crc_policy_exact (flags : Int) :
    (png_checked_png_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 31) ∧
    (png_checked_png_crc_enabled_p_typed flags = true ↔
      png_checked_flag_set_p_typed flags 16 = true ∨ png_checked_flag_set_p_typed flags 8 = false) ∧
    png_checked_png_crc_enabled_p_typed 0 = true ∧
    png_checked_png_crc_enabled_p_typed 8 = false ∧
    png_checked_png_crc_enabled_p_typed 16 = true ∧
    png_checked_png_crc_enabled_p_typed 24 = true := by
  refine ⟨?_, ?_, by decide, by decide, by decide, by decide⟩
  · simp only [png_checked_png_flags_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq]
  · unfold png_checked_png_crc_enabled_p_typed
    cases h16 : png_checked_flag_set_p_typed flags 16 <;>
      cases h8 : png_checked_flag_set_p_typed flags 8 <;> simp

/-- Universal Theorem 2: 61-bit fixnum range safety (`<= 2^60 - 1`), total byte / BE32 bounds,
    and overflow-free `check-bounds` / `check-span` characterizations. -/
theorem png_fixnum61_and_be32_bounds_safe (buf : List Int) (n pos end_ k i p : Int) :
    png_checked_max_fixnum_typed = 1152921504606846975 ∧
    aIn61 (AVal.int png_checked_max_fixnum_typed) = true ∧
    (0 ≤ png_checked_get_u8_typed buf i ∧ png_checked_get_u8_typed buf i ≤ 255) ∧
    (0 ≤ png_checked_get_be32_typed buf p ∧ png_checked_get_be32_typed buf p ≤ 4294967295) ∧
    (png_checked_check_bounds_typed n pos end_ = true ↔ 0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ n) ∧
    (png_checked_check_span_typed n pos k = true ↔ 0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ k ∧ k ≤ n - pos) := by
  refine ⟨rfl, by decide, get_u8_bounds buf i, get_be32_bounds buf p, ?_, ?_⟩
  · unfold png_checked_check_bounds_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega
  · unfold png_checked_check_span_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega

/-- Universal Theorem 3: undersized `meta` (`len < 10`) safety and reuse overwrite / error-clearing
    hygiene. Undersized `meta` is left completely untouched (`png-meta-rc = -1`), while full-size
    `meta` (`len >= 10`) preserves length, overwrites all 10 slots independently of stale contents,
    and clears slots `1..9` to `-1` on every `meta-fail`. -/
theorem png_meta_undersized_and_reuse_hygiene [AValModel]
    (mt : List Int) (err s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    (aI64VecLenTyped mt < 10 →
      png_checked_png_meta_rc_typed mt = -1 ∧
      png_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 = mt ∧
      png_checked_meta_fail_typed mt err = mt) ∧
    (∀ (fuel : Nat) (buf : List Int) (pos end_ flags md mp mdb mc mi ma : Int),
      aI64VecLenTyped mt < 10 →
      aIn61 (AVal.int pos) = true → aIn61 (AVal.int end_) = true → aIn61 (AVal.int flags) = true →
      aIn61 (AVal.int md) = true → aIn61 (AVal.int mp) = true → aIn61 (AVal.int mdb) = true →
      aIn61 (AVal.int mc) = true → aIn61 (AVal.int mi) = true → aIn61 (AVal.int ma) = true →
      png_checked_png_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int md) (AVal.int mp) (AVal.int mdb)
        (AVal.int mc) (AVal.int mi) (AVal.int ma) (AVal.i64vec mt) = AVal.i64vec mt) ∧
    aI64VecLenTyped (png_checked_meta_fail_typed mt err) = aI64VecLenTyped mt ∧
    (10 ≤ aI64VecLenTyped mt →
      png_checked_png_meta_rc_typed (png_checked_meta_fail_typed mt err) = err ∧
      aI64VecRefTyped (png_checked_meta_fail_typed mt err) 0 = err ∧
      (∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped (png_checked_meta_fail_typed mt err) j = -1) ∧
      (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 → ∀ j : Int, 0 ≤ j → j < 10 →
        aI64VecRefTyped (png_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j =
        aI64VecRefTyped (png_checked_meta_write_typed mt2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j)) := by
  have hflen : aI64VecLenTyped (png_checked_meta_fail_typed mt err) = aI64VecLenTyped mt := by
    unfold png_checked_meta_fail_typed; exact meta_write_len mt _ _ _ _ _ _ _ _ _ _
  refine ⟨?_, ?_, hflen, ?_⟩
  · intro hlt
    refine ⟨?_, ?_, ?_⟩
    · unfold png_checked_png_meta_rc_typed; simp only [hlt, ↓reduceDIte]
    · unfold png_checked_meta_write_typed; simp only [hlt, ↓reduceDIte]
    · unfold png_checked_meta_fail_typed png_checked_meta_write_typed; simp only [hlt, ↓reduceDIte]
  · intro fuel buf pos end_ flags md mp mdb mc mi ma hlt hp he hf hmd hmp hmdb hmc hmi hma
    unfold png_checked_png_validate_into
    simp only [aIsU8Vec, aIsI64Vec, aGuardTy_true, hp, he, hf, hmd, hmp, hmdb, hmc, hmi, hma, aGuard_true]
    apply aGuardTy_i64vec
    have hlt' : (mt.length : Int) < 10 := by
      unfold aI64VecLenTyped at hlt; rw [Int.ofNat_eq_natCast] at hlt; exact hlt
    simp only [aI64VecLen, aLt, hlt', decide_true, aTruth_aBool, ↓reduceIte]
  · intro hge
    have href : ∀ j : Int, 0 ≤ j → j < 10 →
        aI64VecRefTyped (png_checked_meta_fail_typed mt err) j = if j = 0 then err else -1 := by
      intro j hj0 hj1
      unfold png_checked_meta_fail_typed
      rw [meta_write_ref mt hge _ _ _ _ _ _ _ _ _ _ j hj0 hj1]
      split
      · rfl
      · repeat (first | rfl | split)
    have h0 := href 0 (by omega) (by omega)
    refine ⟨?_, by simpa using h0, fun j hj1 hj10 => by
      have hj := href j (by omega) hj10
      simp only [show j ≠ 0 by omega, ↓reduceIte] at hj; exact hj,
      fun mt2 hge2 j hj0 hj10 => by
        rw [meta_write_ref mt hge s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 j hj0 hj10,
            meta_write_ref mt2 hge2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 j hj0 hj10]⟩
    unfold png_checked_png_meta_rc_typed png_checked_get_i64_typed
    rw [hflen]
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
               show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
    simpa using h0

/-- Universal Theorem 4: invalid bounds/flags/caps fail closed with `-1` (`meta-fail`), and
    any missing/truncated/mismatched 8-byte PNG signature (`89 50 4E 47 0D 0A 1A 0A`) fails
    closed with `-2` (`meta-fail`) across all buffers and fuel values. -/
theorem png_validate_bad_args_and_magic_sig_rejected [AValModel]
    (fuel : Nat) (buf mt : List Int) (pos end_ flags md mp mdb mc mi ma : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt)
    (hbuf : aIn61 (AVal.int (buf.length : Int)) = true)
    (hp : aIn61 (AVal.int pos) = true) (he : aIn61 (AVal.int end_) = true)
    (hf : aIn61 (AVal.int flags) = true)
    (hmd : aIn61 (AVal.int md) = true) (hmp : aIn61 (AVal.int mp) = true)
    (hmdb : aIn61 (AVal.int mdb) = true) (hmc : aIn61 (AVal.int mc) = true)
    (hmi : aIn61 (AVal.int mi) = true) (hma : aIn61 (AVal.int ma) = true) :
    ((pos < 0 ∨ end_ < pos ∨ end_ > (buf.length : Int) ∨ flags < 0 ∨ flags > 31 ∨
      md < 0 ∨ mp < 0 ∨ mdb < 0 ∨ mc < 0 ∨ mi < 0 ∨ ma < 0) →
      png_checked_png_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int md) (AVal.int mp) (AVal.int mdb)
        (AVal.int mc) (AVal.int mi) (AVal.int ma) (AVal.i64vec mt) =
        AVal.i64vec (png_checked_meta_fail_typed mt (-1))) ∧
    (0 ≤ pos → pos ≤ end_ → end_ ≤ (buf.length : Int) → 0 ≤ flags → flags ≤ 31 →
     0 ≤ md → 0 ≤ mp → 0 ≤ mdb → 0 ≤ mc → 0 ≤ mi → 0 ≤ ma →
     pos + 7 ≤ 1152921504606846975 →
     (end_ - pos < 8 ∨
      png_checked_get_u8_typed buf pos ≠ 137 ∨
      png_checked_get_u8_typed buf (pos + 1) ≠ 80 ∨
      png_checked_get_u8_typed buf (pos + 2) ≠ 78 ∨
      png_checked_get_u8_typed buf (pos + 3) ≠ 71 ∨
      png_checked_get_u8_typed buf (pos + 4) ≠ 13 ∨
      png_checked_get_u8_typed buf (pos + 5) ≠ 10 ∨
      png_checked_get_u8_typed buf (pos + 6) ≠ 26 ∨
      png_checked_get_u8_typed buf (pos + 7) ≠ 10) →
      png_checked_png_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int md) (AVal.int mp) (AVal.int mdb)
        (AVal.int mc) (AVal.int mi) (AVal.int ma) (AVal.i64vec mt) =
        AVal.i64vec (png_checked_meta_fail_typed mt (-2))) := by
  have hmt_ge : ¬ ((mt.length : Int) < 10) := by
    unfold aI64VecLenTyped at hmt; rw [Int.ofNat_eq_natCast] at hmt; omega
  have hlen_nn : 0 ≤ (buf.length : Int) := Int.natCast_nonneg _
  have hmt_lt_f : aTruth (aLt (aI64VecLen (AVal.i64vec mt)) (AVal.int 10)) = false := by
    simp only [aI64VecLen, aLt, hmt_ge, decide_false, aTruth_aBool]
  constructor
  · intro hbad
    unfold png_checked_png_validate_into
    simp only [aIsU8Vec, aIsI64Vec, aGuardTy_true, hp, he, hf, hmd, hmp, hmdb, hmc, hmi, hma, aGuard_true]
    apply aGuardTy_i64vec
    rw [hmt_lt_f]; simp only [Bool.false_eq_true, ↓reduceIte]
    have hcond :
        aTruth
          (let __xal_or := aNot (png_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_))
           if aTruth __xal_or then __xal_or
           else let __xal_or := aNot (png_checked_png_flags_valid_p (AVal.int flags))
                if aTruth __xal_or then __xal_or
                else let __xal_or := aLt (AVal.int md) (AVal.int 0)
                     if aTruth __xal_or then __xal_or
                     else let __xal_or := aLt (AVal.int mp) (AVal.int 0)
                          if aTruth __xal_or then __xal_or
                          else let __xal_or := aLt (AVal.int mdb) (AVal.int 0)
                               if aTruth __xal_or then __xal_or
                               else let __xal_or := aLt (AVal.int mc) (AVal.int 0)
                                    if aTruth __xal_or then __xal_or
                                    else let __xal_or := aLt (AVal.int mi) (AVal.int 0)
                                         if aTruth __xal_or then __xal_or
                                         else aLt (AVal.int ma) (AVal.int 0)) = true := by
      dsimp only
      simp only [aU8VecLen, aval_check_bounds (buf.length : Int) pos end_ hbuf hp he,
                 aval_flags_valid flags hf, aNot, aLt, aTruth_aBool]
      by_cases h1 : png_checked_check_bounds_typed (buf.length : Int) pos end_ = false
      · apply aTruth_or_bool_true; simp only [h1, Bool.not_false]
      · have h1t : png_checked_check_bounds_typed (buf.length : Int) pos end_ = true :=
          bool_eq_true_of_ne_false h1
        rw [aTruth_or_bool_false (by simp only [h1t, Bool.not_true])]
        by_cases h2 : png_checked_png_flags_valid_p_typed flags = false
        · apply aTruth_or_bool_true; simp only [h2, Bool.not_false]
        · have h2t : png_checked_png_flags_valid_p_typed flags = true :=
            bool_eq_true_of_ne_false h2
          rw [aTruth_or_bool_false (by simp only [h2t, Bool.not_true])]
          unfold png_checked_check_bounds_typed at h1t
          unfold png_checked_png_flags_valid_p_typed at h2t
          simp only [Bool.and_eq_true, decide_eq_true_eq] at h1t h2t
          by_cases h3 : md < 0
          · apply aTruth_or_bool_true; simp only [h3, decide_true]
          · rw [aTruth_or_bool_false (by simp only [h3, decide_false])]
            by_cases h4 : mp < 0
            · apply aTruth_or_bool_true; simp only [h4, decide_true]
            · rw [aTruth_or_bool_false (by simp only [h4, decide_false])]
              by_cases h5 : mdb < 0
              · apply aTruth_or_bool_true; simp only [h5, decide_true]
              · rw [aTruth_or_bool_false (by simp only [h5, decide_false])]
                by_cases h6 : mc < 0
                · apply aTruth_or_bool_true; simp only [h6, decide_true]
                · rw [aTruth_or_bool_false (by simp only [h6, decide_false])]
                  by_cases h7 : mi < 0
                  · apply aTruth_or_bool_true; simp only [h7, decide_true]
                  · rw [aTruth_or_bool_false (by simp only [h7, decide_false])]
                    have h8 : ma < 0 := by omega
                    simp only [h8, decide_true, aTruth_aBool]
    rw [hcond]; simp only [↓reduceIte]
    exact aval_meta_fail mt (-1) (by decide)
  · intro hp0 hpe he1 hf0 hf1 hmd0 hmp0 hmdb0 hmc0 hmi0 hma0 hp7 hnosig
    have hcb : png_checked_check_bounds_typed (buf.length : Int) pos end_ = true := by
      unfold png_checked_check_bounds_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : png_checked_png_flags_valid_p_typed flags = true := by
      unfold png_checked_png_flags_valid_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hsig_f : png_checked_png_has_sig_p_typed buf pos end_ = false := by
      unfold png_checked_png_has_sig_p_typed
      simp only [aU8VecLenTyped, Int.ofNat_eq_natCast, hcb, ↓reduceDIte]
      by_cases h8 : end_ - pos ≥ 8
      · simp only [h8, ↓reduceDIte]
        by_cases b0 : png_checked_get_u8_typed buf pos = 137
        · simp only [b0, ↓reduceDIte]
          by_cases b1 : png_checked_get_u8_typed buf (pos + 1) = 80
          · simp only [b1, ↓reduceDIte]
            by_cases b2 : png_checked_get_u8_typed buf (pos + 2) = 78
            · simp only [b2, ↓reduceDIte]
              by_cases b3 : png_checked_get_u8_typed buf (pos + 3) = 71
              · simp only [b3, ↓reduceDIte]
                by_cases b4 : png_checked_get_u8_typed buf (pos + 4) = 13
                · simp only [b4, ↓reduceDIte]
                  by_cases b5 : png_checked_get_u8_typed buf (pos + 5) = 10
                  · simp only [b5, ↓reduceDIte]
                    by_cases b6 : png_checked_get_u8_typed buf (pos + 6) = 26
                    · simp only [b6, ↓reduceDIte, decide_eq_false_iff_not]; omega
                    · simp only [b6, ↓reduceDIte]
                  · simp only [b5, ↓reduceDIte]
                · simp only [b4, ↓reduceDIte]
              · simp only [b3, ↓reduceDIte]
            · simp only [b2, ↓reduceDIte]
          · simp only [b1, ↓reduceDIte]
        · simp only [b0, ↓reduceDIte]
      · simp only [h8, ↓reduceDIte]
    have hcond_f :
        aTruth
          (let __xal_or := aNot (png_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_))
           if aTruth __xal_or then __xal_or
           else let __xal_or := aNot (png_checked_png_flags_valid_p (AVal.int flags))
                if aTruth __xal_or then __xal_or
                else let __xal_or := aLt (AVal.int md) (AVal.int 0)
                     if aTruth __xal_or then __xal_or
                     else let __xal_or := aLt (AVal.int mp) (AVal.int 0)
                          if aTruth __xal_or then __xal_or
                          else let __xal_or := aLt (AVal.int mdb) (AVal.int 0)
                               if aTruth __xal_or then __xal_or
                               else let __xal_or := aLt (AVal.int mc) (AVal.int 0)
                                    if aTruth __xal_or then __xal_or
                                    else let __xal_or := aLt (AVal.int mi) (AVal.int 0)
                                         if aTruth __xal_or then __xal_or
                                         else aLt (AVal.int ma) (AVal.int 0)) = false := by
      simp only [aU8VecLen, aval_check_bounds (buf.length : Int) pos end_ hbuf hp he,
                 aval_flags_valid flags hf, hcb, hfv, aNot, aLt, Bool.not_true,
                 show ¬ (md < 0) by omega, show ¬ (mp < 0) by omega, show ¬ (mdb < 0) by omega,
                 show ¬ (mc < 0) by omega, show ¬ (mi < 0) by omega, show ¬ (ma < 0) by omega,
                 decide_false, aTruth_aBool, Bool.false_eq_true, ↓reduceIte]
    have hsig_t : aTruth (aNot (png_checked_png_has_sig_p (AVal.u8vec buf) (AVal.int pos) (AVal.int end_))) = true := by
      rw [aval_has_sig buf pos end_ hbuf hp he hp7, hsig_f]; rfl
    unfold png_checked_png_validate_into
    simp only [aIsU8Vec, aIsI64Vec, aGuardTy_true, hp, he, hf, hmd, hmp, hmdb, hmc, hmi, hma, aGuard_true]
    apply aGuardTy_i64vec
    rw [hmt_lt_f]; simp only [Bool.false_eq_true, ↓reduceIte]
    rw [hcond_f]; simp only [Bool.false_eq_true, ↓reduceIte]
    rw [hsig_t]; simp only [↓reduceIte]
    exact aval_meta_fail mt (-2) (by decide)

/-- Universal Theorem 5: chunk framing anti-CVE checks in `check-chunk-frame` and `ascii-alpha?`:
    header truncation `< 12` bytes -> `-4`, length `> 2^31 - 1` -> `-3`, any non-ASCII-letter
    type byte -> `-3`, payload/CRC span truncation `clen > (end - cur) - 12` -> `-4`. -/
theorem png_chunk_frame_len_alpha_and_trunc_rejected
    (buf : List Int) (cur end_ flags b : Int) :
    (png_checked_ascii_alpha_p_typed b = true ↔ (65 ≤ b ∧ b ≤ 90) ∨ (97 ≤ b ∧ b ≤ 122)) ∧
    (end_ - cur < 12 → png_checked_check_chunk_frame_typed buf cur end_ flags = -4) ∧
    (12 ≤ end_ - cur → png_checked_get_be32_typed buf cur > 2147483647 →
      png_checked_check_chunk_frame_typed buf cur end_ flags = -3) ∧
    (12 ≤ end_ - cur → png_checked_get_be32_typed buf cur ≤ 2147483647 →
      (png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 4)) = false ∨
       png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 5)) = false ∨
       png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 6)) = false ∨
       png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 7)) = false) →
      png_checked_check_chunk_frame_typed buf cur end_ flags = -3) ∧
    (12 ≤ end_ - cur → png_checked_get_be32_typed buf cur ≤ 2147483647 →
      png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 4)) = true →
      png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 5)) = true →
      png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 6)) = true →
      png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 7)) = true →
      png_checked_get_be32_typed buf cur > (end_ - cur) - 12 →
      png_checked_check_chunk_frame_typed buf cur end_ flags = -4) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · unfold png_checked_ascii_alpha_p_typed
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  · intro hlt
    unfold png_checked_check_chunk_frame_typed; simp only [hlt, ↓reduceDIte]
  · intro hge hlen
    unfold png_checked_check_chunk_frame_typed
    simp only [show ¬ (end_ - cur < 12) by omega, hlen, ↓reduceDIte]
  · intro hge hlen hbad
    unfold png_checked_check_chunk_frame_typed
    simp only [show ¬ (end_ - cur < 12) by omega,
               show ¬ (png_checked_get_be32_typed buf cur > 2147483647) by omega, ↓reduceDIte]
    have ha : (if _h : png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 4)) = true then
                 if _h : png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 5)) = true then
                   if _h : png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 6)) = true then
                     png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 7))
                   else false else false else false) = false := by
      rcases hbad with h | h | h | h
      · simp only [h, Bool.false_eq_true, ↓reduceDIte]
      · split
        · simp only [h, Bool.false_eq_true, ↓reduceDIte]
        · rfl
      · split
        · split
          · simp only [h, Bool.false_eq_true, ↓reduceDIte]
          · rfl
        · rfl
      · split
        · split
          · split
            · exact h
            · rfl
          · rfl
        · rfl
    rw [ha]; rfl
  · intro hge hlen h0 h1 h2 h3 htrunc
    unfold png_checked_check_chunk_frame_typed
    simp only [show ¬ (end_ - cur < 12) by omega,
               show ¬ (png_checked_get_be32_typed buf cur > 2147483647) by omega,
               h0, h1, h2, h3, Bool.not_true, Bool.false_eq_true, htrunc, ↓reduceDIte]

/-- Universal Theorem 6: RFC 2083 s11.2.2 exhaustive `(color-type, bit-depth)` validity matrix,
    exact `png-bpp` formula (`1..64` iff valid, `-1` iff invalid), and standalone `IHDR` length
    `!= 13` structural rejection (`-6`). -/
theorem png_ct_bd_exhaustive_matrix_and_bpp [AValModel] (ct bd : Int) :
    (png_checked_png_ct_bd_valid_p_typed ct bd = true ↔
      (ct = 0 ∧ (bd = 1 ∨ bd = 2 ∨ bd = 4 ∨ bd = 8 ∨ bd = 16)) ∨
      (ct = 2 ∧ (bd = 8 ∨ bd = 16)) ∨
      (ct = 3 ∧ (bd = 1 ∨ bd = 2 ∨ bd = 4 ∨ bd = 8)) ∨
      (ct = 4 ∧ (bd = 8 ∨ bd = 16)) ∨
      (ct = 6 ∧ (bd = 8 ∨ bd = 16))) ∧
    (png_checked_png_ct_bd_valid_p_typed ct bd = false → png_checked_png_bpp_typed ct bd = -1) ∧
    (png_checked_png_ct_bd_valid_p_typed ct bd = true →
      1 ≤ png_checked_png_bpp_typed ct bd ∧ png_checked_png_bpp_typed ct bd ≤ 64 ∧
      png_checked_png_bpp_typed ct bd =
        if ct = 0 ∨ ct = 3 then bd else if ct = 2 then 3 * bd else if ct = 4 then 2 * bd else 4 * bd) ∧
    (∀ (buf mt : List Int) (off clen flags md mp mdb : Int),
      10 ≤ aI64VecLenTyped mt →
      aIn61 (AVal.int (buf.length : Int)) = true →
      aIn61 (AVal.int off) = true → aIn61 (AVal.int clen) = true → aIn61 (AVal.int flags) = true →
      aIn61 (AVal.int md) = true → aIn61 (AVal.int mp) = true → aIn61 (AVal.int mdb) = true →
      0 ≤ off → off ≤ (buf.length : Int) → 0 ≤ clen → clen ≤ (buf.length : Int) - off →
      0 ≤ flags → flags ≤ 31 → 0 ≤ md → 0 ≤ mp → 0 ≤ mdb →
      clen ≠ 13 →
      png_checked_png_parse_ihdr_into (AVal.u8vec buf) (AVal.int off) (AVal.int clen)
        (AVal.int flags) (AVal.int md) (AVal.int mp) (AVal.int mdb) (AVal.i64vec mt) =
        AVal.i64vec (png_checked_meta_fail_typed mt (-6))) := by
  have hmat : png_checked_png_ct_bd_valid_p_typed ct bd = true ↔
      (ct = 0 ∧ (bd = 1 ∨ bd = 2 ∨ bd = 4 ∨ bd = 8 ∨ bd = 16)) ∨
      (ct = 2 ∧ (bd = 8 ∨ bd = 16)) ∨
      (ct = 3 ∧ (bd = 1 ∨ bd = 2 ∨ bd = 4 ∨ bd = 8)) ∨
      (ct = 4 ∧ (bd = 8 ∨ bd = 16)) ∨
      (ct = 6 ∧ (bd = 8 ∨ bd = 16)) := by
    unfold png_checked_png_ct_bd_valid_p_typed
    by_cases h0 : ct = 0
    · subst h0; simp only [↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq]
      constructor
      · intro h; left; refine ⟨trivial, ?_⟩; omega
      · rintro (⟨_, h⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩) <;> (try contradiction) <;> omega
    · by_cases h2 : ct = 2
      · subst h2; simp only [show ¬ ((2 : Int) = 0) by omega, ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq]
        constructor
        · intro h; right; left; exact ⟨trivial, h⟩
        · rintro (⟨h, _⟩ | ⟨_, h⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩) <;> (try contradiction) <;> omega
      · by_cases h3 : ct = 3
        · subst h3; simp only [show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 2) by omega,
                               ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq]
          constructor
          · intro h; right; right; left; refine ⟨trivial, ?_⟩; omega
          · rintro (⟨h, _⟩ | ⟨h, _⟩ | ⟨_, h⟩ | ⟨h, _⟩ | ⟨h, _⟩) <;> (try contradiction) <;> omega
        · by_cases h4 : ct = 4
          · subst h4; simp only [show ¬ ((4 : Int) = 0) by omega, show ¬ ((4 : Int) = 2) by omega,
                                 show ¬ ((4 : Int) = 3) by omega, ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq]
            constructor
            · intro h; right; right; right; left; exact ⟨trivial, h⟩
            · rintro (⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨_, h⟩ | ⟨h, _⟩) <;> (try contradiction) <;> omega
          · by_cases h6 : ct = 6
            · subst h6; simp only [show ¬ ((6 : Int) = 0) by omega, show ¬ ((6 : Int) = 2) by omega,
                                   show ¬ ((6 : Int) = 3) by omega, show ¬ ((6 : Int) = 4) by omega,
                                   ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq]
              constructor
              · intro h; right; right; right; right; exact ⟨trivial, h⟩
              · rintro (⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨_, h⟩) <;> (try contradiction) <;> omega
            · simp only [h0, h2, h3, h4, h6, ↓reduceDIte, Bool.false_eq_true]
              constructor
              · intro h; exact False.elim h
              · rintro (⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩) <;> contradiction
  refine ⟨hmat, ?_, ?_, ?_⟩
  · intro hinv; unfold png_checked_png_bpp_typed; simp only [hinv, Bool.not_false, ↓reduceDIte]
  · intro hv
    have hm := hmat.mp hv
    unfold png_checked_png_bpp_typed
    simp only [hv, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rcases hm with ⟨rfl, hbd⟩ | ⟨rfl, hbd⟩ | ⟨rfl, hbd⟩ | ⟨rfl, hbd⟩ | ⟨rfl, hbd⟩
    · simp only [↓reduceDIte, true_or, ↓reduceIte]; exact ⟨by omega, by omega, trivial⟩
    · simp only [show ¬ ((2 : Int) = 0) by omega, show ¬ ((2 : Int) = 3) by omega,
                 ↓reduceDIte, or_self, ↓reduceIte]; exact ⟨by omega, by omega, trivial⟩
    · simp only [show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 2) by omega,
                 ↓reduceDIte, or_true, ↓reduceIte]; exact ⟨by omega, by omega, trivial⟩
    · simp only [show ¬ ((4 : Int) = 0) by omega, show ¬ ((4 : Int) = 2) by omega,
                 show ¬ ((4 : Int) = 3) by omega, ↓reduceDIte, or_self, ↓reduceIte]; exact ⟨by omega, by omega, trivial⟩
    · simp only [show ¬ ((6 : Int) = 0) by omega, show ¬ ((6 : Int) = 2) by omega,
                 show ¬ ((6 : Int) = 3) by omega, show ¬ ((6 : Int) = 4) by omega,
                 ↓reduceDIte, or_self, ↓reduceIte]; exact ⟨by omega, by omega, trivial⟩
  · intro buf mt off clen flags md mp mdb hmt hbuf hoff hclen hf hmd hmp hmdb
      ho0 ho1 hc0 hc1 hf0 hf1 hmd0 hmp0 hmdb0 hne13
    have hmt_ge : ¬ ((mt.length : Int) < 10) := by
      unfold aI64VecLenTyped at hmt; rw [Int.ofNat_eq_natCast] at hmt; omega
    have hsp : png_checked_check_span_typed (buf.length : Int) off clen = true := by
      unfold png_checked_check_span_typed
      have : 0 ≤ (buf.length : Int) := Int.natCast_nonneg _
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : png_checked_png_flags_valid_p_typed flags = true := by
      unfold png_checked_png_flags_valid_p_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    unfold png_checked_png_parse_ihdr_into
    simp only [aIsU8Vec, aIsI64Vec, aGuardTy_true, hoff, hclen, hf, hmd, hmp, hmdb, aGuard_true]
    apply aGuardTy_i64vec
    simp only [aI64VecLen, aU8VecLen, aLt, aNot, aNumEq, hmt_ge, decide_false, aTruth_aBool,
               Bool.false_eq_true, ↓reduceIte,
               aval_check_span (buf.length : Int) off clen hbuf hoff hclen,
               aval_flags_valid flags hf, hsp, hfv, Bool.not_true,
               show ¬ (md < 0) by omega, show ¬ (mp < 0) by omega, show ¬ (mdb < 0) by omega,
               show ¬ (clen = 13) from hne13, Bool.not_false]
    exact aval_meta_fail mt (-6) (by decide)

/-- Universal Theorem 7: overflow-free decoded scanline byte calculation `png-decoded-bytes`:
    rejects invalid dimensions or `(ct, bd)` with `-1`, rejects 61-bit fixnum overflow bombs
    (`h > max_fixnum / row_bytes`) with `-1`, and otherwise returns the exact positive byte
    count `h * (1 + (w * bpp + 7) / 8)` strictly within `[1, 2^60 - 1]`. -/
theorem png_decoded_bytes_overflow_free_safe [AValModel] (w h ct bd : Int)
    (hw : aIn61 (AVal.int w) = true) (hh : aIn61 (AVal.int h) = true)
    (hct : aIn61 (AVal.int ct) = true) (hbd : aIn61 (AVal.int bd) = true) :
    ((w < 1 ∨ w > 2147483647 ∨ h < 1 ∨ h > 2147483647 ∨
      png_checked_png_ct_bd_valid_p_typed ct bd = false) →
      png_checked_png_decoded_bytes (AVal.int w) (AVal.int h) (AVal.int ct) (AVal.int bd) =
        AVal.int (-1)) ∧
    (1 ≤ w → w ≤ 2147483647 → 1 ≤ h → h ≤ 2147483647 →
     png_checked_png_ct_bd_valid_p_typed ct bd = true →
      let bpp := png_checked_png_bpp_typed ct bd
      let row_bytes := 1 + Int.fdiv (w * bpp + 7) 8
      (h > Int.fdiv 1152921504606846975 row_bytes →
        png_checked_png_decoded_bytes (AVal.int w) (AVal.int h) (AVal.int ct) (AVal.int bd) =
          AVal.int (-1)) ∧
      (h ≤ Int.fdiv 1152921504606846975 row_bytes →
        png_checked_png_decoded_bytes (AVal.int w) (AVal.int h) (AVal.int ct) (AVal.int bd) =
          AVal.int (h * row_bytes) ∧
        1 ≤ h * row_bytes ∧ h * row_bytes ≤ 1152921504606846975)) := by
  have hbpp_aval := aval_png_bpp ct bd hct hbd
  constructor
  · intro hbad
    unfold png_checked_png_decoded_bytes
    simp only [hw, hh, hct, hbd, aGuard_true, hbpp_aval]
    have hor :
        aTruth
          (let __xal_or := aLt (AVal.int w) (AVal.int 1)
           if aTruth __xal_or then __xal_or
           else let __xal_or := aGt (AVal.int w) (AVal.int 2147483647)
                if aTruth __xal_or then __xal_or
                else let __xal_or := aLt (AVal.int h) (AVal.int 1)
                     if aTruth __xal_or then __xal_or
                     else let __xal_or := aGt (AVal.int h) (AVal.int 2147483647)
                          if aTruth __xal_or then __xal_or
                          else aLt (AVal.int (png_checked_png_bpp_typed ct bd)) (AVal.int 1)) = true := by
      dsimp only; simp only [aLt, aGt, aTruth_aBool]
      by_cases h1 : w < 1
      · apply aTruth_or_bool_true; simp only [h1, decide_true]
      · rw [aTruth_or_bool_false (by simp only [h1, decide_false])]
        by_cases h2 : w > 2147483647
        · apply aTruth_or_bool_true; simp only [h2, decide_true]
        · rw [aTruth_or_bool_false (by simp only [h2, decide_false])]
          by_cases h3 : h < 1
          · apply aTruth_or_bool_true; simp only [h3, decide_true]
          · rw [aTruth_or_bool_false (by simp only [h3, decide_false])]
            by_cases h4 : h > 2147483647
            · apply aTruth_or_bool_true; simp only [h4, decide_true]
            · rw [aTruth_or_bool_false (by simp only [h4, decide_false])]
              have hinv : png_checked_png_ct_bd_valid_p_typed ct bd = false := by
                rcases hbad with h' | h' | h' | h' | h'
                · omega
                · omega
                · omega
                · omega
                · exact h'
              have hneg := (png_ct_bd_exhaustive_matrix_and_bpp ct bd).2.1 hinv
              simp only [hneg, show (-1 : Int) < 1 by omega, decide_true, aTruth_aBool]
    rw [hor]; simp only [↓reduceIte]
    exact aRet61_int (-1) (by omega) (by omega)
  · intro hw1 hw2 hh1 hh2 hvalid
    have hbpp_b := (png_ct_bd_exhaustive_matrix_and_bpp ct bd).2.2.1 hvalid
    dsimp only
    let row_bytes : Int := 1 + Int.fdiv (w * png_checked_png_bpp_typed ct bd + 7) 8
    have hwb : 1 ≤ w * png_checked_png_bpp_typed ct bd := Int.mul_pos (by omega) (by omega)
    have hrb_ge : 2 ≤ row_bytes := by
      change 2 ≤ 1 + Int.fdiv (w * png_checked_png_bpp_typed ct bd + 7) 8
      have hf : Int.fdiv (w * png_checked_png_bpp_typed ct bd + 7) 8 =
          (w * png_checked_png_bpp_typed ct bd + 7) / 8 := by
        rw [Int.fdiv_eq_ediv]; simp [show (0 : Int) ≤ 8 by omega]
      omega
    have hrb_nz : (row_bytes == 0) = false := by
      simp only [beq_eq_false_iff_ne]; omega
    have hmax : png_checked_max_fixnum = AVal.int 1152921504606846975 := by decide
    have hunfold :
        png_checked_png_decoded_bytes (AVal.int w) (AVal.int h) (AVal.int ct) (AVal.int bd) =
          aRet61 (if decide (h > Int.fdiv 1152921504606846975 row_bytes) = true
                  then AVal.int (-1) else AVal.int (h * row_bytes)) := by
      unfold png_checked_png_decoded_bytes
      simp only [hw, hh, hct, hbd, aGuard_true, hbpp_aval, hmax,
                 aLt, aGt, aMul, aAdd, aDiv, aTruth_aBool,
                 show ¬ (w < 1) by omega, show ¬ (w > 2147483647) by omega,
                 show ¬ (h < 1) by omega, show ¬ (h > 2147483647) by omega,
                 show ¬ (png_checked_png_bpp_typed ct bd < 1) by omega,
                 decide_false, Bool.false_eq_true, ↓reduceIte,
                 show ((8 : Int) == 0) = false by decide]
      change aRet61 (if aTruth (match AVal.int h, if (row_bytes == 0) = true then AVal.err "div0"
                                else AVal.int (Int.fdiv 1152921504606846975 row_bytes) with
                                | AVal.int a, AVal.int b => aBool (decide (a > b))
                                | AVal.float a, AVal.float b => aBool (decide (Float.ofBits b < Float.ofBits a))
                                | _, _ => AVal.err "type") = true
                     then AVal.int (-1) else AVal.int (h * row_bytes)) = _
      rw [hrb_nz]; simp only [Bool.false_eq_true, ↓reduceIte, aTruth_aBool]
    rw [hunfold]
    constructor
    · intro hov
      have hov' : h > Int.fdiv 1152921504606846975 row_bytes := hov
      simp only [hov', decide_true, ↓reduceIte]
      exact aRet61_int (-1) (by omega) (by omega)
    · intro hle
      have hle' : h ≤ Int.fdiv 1152921504606846975 row_bytes := hle
      have hprod_pos : 1 ≤ h * row_bytes := by
        have := Int.mul_le_mul hh1 (show 1 ≤ row_bytes by omega) (by omega) (by omega)
        omega
      have hprod_le : h * row_bytes ≤ 1152921504606846975 := by
        have hf : Int.fdiv 1152921504606846975 row_bytes = 1152921504606846975 / row_bytes := by
          rw [Int.fdiv_eq_ediv]; simp [show (0 : Int) ≤ row_bytes by omega]
        rw [hf] at hle'
        have hmul := Int.mul_le_mul_of_nonneg_right hle' (show 0 ≤ row_bytes by omega)
        have hq : (1152921504606846975 / row_bytes) * row_bytes ≤ 1152921504606846975 := by
          have hmod := Int.emod_nonneg 1152921504606846975 (show row_bytes ≠ 0 by omega)
          have hdiv := Int.emod_add_mul_ediv 1152921504606846975 row_bytes
          rw [Int.mul_comm] at hdiv
          omega
        omega
      refine ⟨?_, hprod_pos, hprod_le⟩
      simp only [show ¬ (h > Int.fdiv 1152921504606846975 row_bytes) by omega,
                 decide_false, Bool.false_eq_true, ↓reduceIte]
      exact aRet61_int (h * row_bytes) (by omega) hprod_le

/-- Universal Theorem 8: `parse-ihdr-core` anti-CVE bomb & field enforcement (`-7`):
    rejects zero/overflow dims, `w > max_dim`, `h > max_dim`, overflow-free pixel bombs
    (`h > max_pixels / w`), invalid `(ct, bd)`, non-zero compression/filter methods,
    invalid or forbidden Adam7 interlace (`FLAG-FORBID-INTERLACE = 2`), and decoded-bytes
    bombs (`dec < 1` or `dec > max_decoded_bytes`) with `meta-fail mt (-7)`. -/
theorem png_ihdr_pixel_and_decoded_bomb_caps [AValModel]
    (buf mt : List Int) (off flags md mp mdb : Int)
    (hoff : aIn61 (AVal.int off) = true) (hoff12 : off + 12 ≤ 1152921504606846975)
    (hf : aIn61 (AVal.int flags) = true)
    (hmd : aIn61 (AVal.int md) = true) (hmp : aIn61 (AVal.int mp) = true)
    (hmdb : aIn61 (AVal.int mdb) = true) :
    let w := png_checked_get_be32_typed buf off
    let h := png_checked_get_be32_typed buf (off + 4)
    let bd := png_checked_get_u8_typed buf (off + 8)
    let ct := png_checked_get_u8_typed buf (off + 9)
    let cm := png_checked_get_u8_typed buf (off + 10)
    let fm := png_checked_get_u8_typed buf (off + 11)
    let im := png_checked_get_u8_typed buf (off + 12)
    ((w < 1 ∨ w > 2147483647 ∨ h < 1 ∨ h > 2147483647) ∨
     (1 ≤ w ∧ (w > md ∨ h > md ∨ h > Int.fdiv mp w)) ∨
     (png_checked_png_ct_bd_valid_p_typed ct bd = false ∨ cm ≠ 0 ∨ fm ≠ 0) ∨
     ((im ≠ 0 ∧ im ≠ 1) ∨ (im = 1 ∧ png_checked_flag_set_p_typed flags 2 = true)) ∨
     (1 ≤ w ∧ w ≤ 2147483647 ∧ 1 ≤ h ∧ h ≤ 2147483647 ∧
      png_checked_png_ct_bd_valid_p_typed ct bd = true ∧
      let rb := 1 + Int.fdiv (w * png_checked_png_bpp_typed ct bd + 7) 8
      (h > Int.fdiv 1152921504606846975 rb ∨ h * rb > mdb))) →
    png_checked_parse_ihdr_core (AVal.u8vec buf) (AVal.int off) (AVal.int flags)
      (AVal.int md) (AVal.int mp) (AVal.int mdb) (AVal.i64vec mt) =
      AVal.i64vec (png_checked_meta_fail_typed mt (-7)) := by
  have hb := bounds_of_in61 hoff
  have hoff4 : aIn61 (AVal.int (off + 4)) = true := in61_of_bounds (by omega) (by omega)
  have hoff8 : aIn61 (AVal.int (off + 8)) = true := in61_of_bounds (by omega) (by omega)
  have hoff9 : aIn61 (AVal.int (off + 9)) = true := in61_of_bounds (by omega) (by omega)
  have hoff10 : aIn61 (AVal.int (off + 10)) = true := in61_of_bounds (by omega) (by omega)
  have hoff11 : aIn61 (AVal.int (off + 11)) = true := in61_of_bounds (by omega) (by omega)
  have hoff12' : aIn61 (AVal.int (off + 12)) = true := in61_of_bounds (by omega) (by omega)
  dsimp only
  have hw_b := get_be32_bounds buf off
  have hh_b := get_be32_bounds buf (off + 4)
  have hbd_b := get_u8_bounds buf (off + 8)
  have hct_b := get_u8_bounds buf (off + 9)
  have hw61 : aIn61 (AVal.int (png_checked_get_be32_typed buf off)) = true :=
    in61_of_bounds (by omega) (by omega)
  have hh61 : aIn61 (AVal.int (png_checked_get_be32_typed buf (off + 4))) = true :=
    in61_of_bounds (by omega) (by omega)
  have hbd61 : aIn61 (AVal.int (png_checked_get_u8_typed buf (off + 8))) = true :=
    in61_of_bounds (by omega) (by omega)
  have hct61 : aIn61 (AVal.int (png_checked_get_u8_typed buf (off + 9))) = true :=
    in61_of_bounds (by omega) (by omega)
  intro hbad
  unfold png_checked_parse_ihdr_core
  simp only [aIsU8Vec, aIsI64Vec, aGuardTy_true, hoff, hf, hmd, hmp, hmdb, aGuard_true]
  apply aGuardTy_i64vec
  simp only [aAdd, aval_get_be32 buf off hoff (by omega),
             aval_get_be32 buf (off + 4) hoff4 (by omega),
             aval_get_u8 buf (off + 8) hoff8, aval_get_u8 buf (off + 9) hoff9,
             aval_get_u8 buf (off + 10) hoff10, aval_get_u8 buf (off + 11) hoff11,
             aval_get_u8 buf (off + 12) hoff12',
             aval_meta_fail mt (-7) (by decide)]
  generalize hw_eq : png_checked_get_be32_typed buf off = w at hw_b hw61 hbad ⊢
  generalize hh_eq : png_checked_get_be32_typed buf (off + 4) = h at hh_b hh61 hbad ⊢
  generalize hbd_eq : png_checked_get_u8_typed buf (off + 8) = bd at hbd_b hbd61 hbad ⊢
  generalize hct_eq : png_checked_get_u8_typed buf (off + 9) = ct at hct_b hct61 hbad ⊢
  generalize hcm_eq : png_checked_get_u8_typed buf (off + 10) = cm at hbad ⊢
  generalize hfm_eq : png_checked_get_u8_typed buf (off + 11) = fm at hbad ⊢
  generalize him_eq : png_checked_get_u8_typed buf (off + 12) = im at hbad ⊢
  by_cases hc1 : w < 1 ∨ w > 2147483647 ∨ h < 1 ∨ h > 2147483647
  · have ht1 : aTruth (let __xal_or := aLt (AVal.int w) (AVal.int 1); if aTruth __xal_or then __xal_or else let __xal_or := aGt (AVal.int w) (AVal.int 2147483647); if aTruth __xal_or then __xal_or else let __xal_or := aLt (AVal.int h) (AVal.int 1); if aTruth __xal_or then __xal_or else aGt (AVal.int h) (AVal.int 2147483647)) = true := by
      dsimp only; simp only [aLt, aGt, aTruth_aBool]
      by_cases p1 : w < 1
      · apply aTruth_or_bool_true; simp only [p1, decide_true]
      · rw [aTruth_or_bool_false (by simp only [p1, decide_false])]
        by_cases p2 : w > 2147483647
        · apply aTruth_or_bool_true; simp only [p2, decide_true]
        · rw [aTruth_or_bool_false (by simp only [p2, decide_false])]
          by_cases p3 : h < 1
          · apply aTruth_or_bool_true; simp only [p3, decide_true]
          · rw [aTruth_or_bool_false (by simp only [p3, decide_false])]
            have p4 : h > 2147483647 := by omega
            simp only [p4, decide_true, aTruth_aBool]
    rw [ht1]; rfl
  · have hf1 : aTruth (let __xal_or := aLt (AVal.int w) (AVal.int 1); if aTruth __xal_or then __xal_or else let __xal_or := aGt (AVal.int w) (AVal.int 2147483647); if aTruth __xal_or then __xal_or else let __xal_or := aLt (AVal.int h) (AVal.int 1); if aTruth __xal_or then __xal_or else aGt (AVal.int h) (AVal.int 2147483647)) = false := by
      simp only [aLt, aGt, show ¬ (w < 1) by omega, show ¬ (w > 2147483647) by omega,
                 show ¬ (h < 1) by omega, show ¬ (h > 2147483647) by omega,
                 decide_false, aTruth_aBool, Bool.false_eq_true, ↓reduceIte]
    rw [hf1]; simp only [Bool.false_eq_true, ↓reduceIte]
    have hwnz : (w == 0) = false := by simp only [beq_eq_false_iff_ne]; omega
    by_cases hc2 : w > md ∨ h > md ∨ h > Int.fdiv mp w
    · have ht2 : aTruth (let __xal_or := aGt (AVal.int w) (AVal.int md); if aTruth __xal_or then __xal_or else let __xal_or := aGt (AVal.int h) (AVal.int md); if aTruth __xal_or then __xal_or else aGt (AVal.int h) (aDiv (AVal.int mp) (AVal.int w))) = true := by
        dsimp only; simp only [aDiv, hwnz, Bool.false_eq_true, ↓reduceIte, aGt, aTruth_aBool]
        by_cases p1 : w > md
        · apply aTruth_or_bool_true; simp only [p1, decide_true]
        · rw [aTruth_or_bool_false (by simp only [p1, decide_false])]
          by_cases p2 : h > md
          · apply aTruth_or_bool_true; simp only [p2, decide_true]
          · rw [aTruth_or_bool_false (by simp only [p2, decide_false])]
            have p3 : h > Int.fdiv mp w := by omega
            simp only [p3, decide_true, aTruth_aBool]
      rw [ht2]; rfl
    · have hf2 : aTruth (let __xal_or := aGt (AVal.int w) (AVal.int md); if aTruth __xal_or then __xal_or else let __xal_or := aGt (AVal.int h) (AVal.int md); if aTruth __xal_or then __xal_or else aGt (AVal.int h) (aDiv (AVal.int mp) (AVal.int w))) = false := by
        simp only [aDiv, hwnz, Bool.false_eq_true, ↓reduceIte, aGt,
                   show ¬ (w > md) by omega, show ¬ (h > md) by omega,
                   show ¬ (h > Int.fdiv mp w) by omega, decide_false, aTruth_aBool]
      rw [hf2]; simp only [Bool.false_eq_true, ↓reduceIte]
      by_cases hc3 : png_checked_png_ct_bd_valid_p_typed ct bd = false ∨ cm ≠ 0 ∨ fm ≠ 0
      · have ht3 : aTruth (let __xal_or := aNot (png_checked_png_ct_bd_valid_p (AVal.int ct) (AVal.int bd)); if aTruth __xal_or then __xal_or else let __xal_or := aNot (aNumEq (AVal.int cm) (AVal.int 0)); if aTruth __xal_or then __xal_or else aNot (aNumEq (AVal.int fm) (AVal.int 0))) = true := by
          dsimp only; rw [aval_ct_bd_valid ct bd hct61 hbd61]
          simp only [aNot, aNumEq, aTruth_aBool]
          by_cases p1 : png_checked_png_ct_bd_valid_p_typed ct bd = false
          · apply aTruth_or_bool_true; simp only [p1, Bool.not_false]
          · have p1t : png_checked_png_ct_bd_valid_p_typed ct bd = true :=
              bool_eq_true_of_ne_false p1
            rw [aTruth_or_bool_false (by simp only [p1t, Bool.not_true])]
            by_cases p2 : cm = 0
            · rw [aTruth_or_bool_false (by simp only [p2, decide_true, Bool.not_true])]
              have p3 : fm ≠ 0 := by rcases hc3 with h3 | h3 | h3 <;> (try contradiction); exact h3
              simp only [p3, decide_false, Bool.not_false, aTruth_aBool]
            · apply aTruth_or_bool_true; simp only [p2, decide_false, Bool.not_false]
        rw [ht3]; rfl
      · have hctv : png_checked_png_ct_bd_valid_p_typed ct bd = true := by
          cases hcv : png_checked_png_ct_bd_valid_p_typed ct bd
          · exact False.elim (hc3 (Or.inl hcv))
          · rfl
        have hcm0 : cm = 0 := by
          by_cases h' : cm = 0
          · exact h'
          · exact False.elim (hc3 (Or.inr (Or.inl h')))
        have hfm0 : fm = 0 := by
          by_cases h' : fm = 0
          · exact h'
          · exact False.elim (hc3 (Or.inr (Or.inr h')))
        have hf3 : aTruth (let __xal_or := aNot (png_checked_png_ct_bd_valid_p (AVal.int ct) (AVal.int bd)); if aTruth __xal_or then __xal_or else let __xal_or := aNot (aNumEq (AVal.int cm) (AVal.int 0)); if aTruth __xal_or then __xal_or else aNot (aNumEq (AVal.int fm) (AVal.int 0))) = false := by
          rw [aval_ct_bd_valid ct bd hct61 hbd61]
          simp only [hctv, hcm0, hfm0, aNot, aNumEq, decide_true, Bool.not_true, aTruth_aBool,
                     Bool.false_eq_true, ↓reduceIte]
        rw [hf3]; simp only [Bool.false_eq_true, ↓reduceIte]
        by_cases hc4 : (im ≠ 0 ∧ im ≠ 1) ∨ (im = 1 ∧ png_checked_flag_set_p_typed flags 2 = true)
        · have ht4 : aTruth (let __xal_or := if aTruth (aNot (aNumEq (AVal.int im) (AVal.int 0))) then aNot (aNumEq (AVal.int im) (AVal.int 1)) else AVal.nil; if aTruth __xal_or then __xal_or else if aTruth (aNumEq (AVal.int im) (AVal.int 1)) then png_checked_flag_set_p (AVal.int flags) (AVal.int 2) else AVal.nil) = true := by
            rw [aval_flag_set flags 2 hf (by decide)]
            rcases hc4 with ⟨hi0, hi1⟩ | ⟨hi1, hf2⟩
            · simp only [hi0, hi1, aNot, aNumEq, decide_false, Bool.not_false, aTruth_aBool, ↓reduceIte]
            · simp only [hi1, hf2, aNot, aNumEq, decide_true, show ¬ ((1 : Int) = 0) by omega,
                         decide_false, Bool.not_false, Bool.not_true, aTruth_aBool,
                         Bool.false_eq_true, ↓reduceIte]
          rw [ht4]; rfl
        · have hf4 : aTruth (let __xal_or := if aTruth (aNot (aNumEq (AVal.int im) (AVal.int 0))) then aNot (aNumEq (AVal.int im) (AVal.int 1)) else AVal.nil; if aTruth __xal_or then __xal_or else if aTruth (aNumEq (AVal.int im) (AVal.int 1)) then png_checked_flag_set_p (AVal.int flags) (AVal.int 2) else AVal.nil) = false := by
            rw [aval_flag_set flags 2 hf (by decide)]
            by_cases hi0 : im = 0
            · subst hi0; rfl
            · have hi1 : im = 1 := by
                by_cases h' : im = 1
                · exact h'
                · exact False.elim (hc4 (Or.inl ⟨hi0, h'⟩))
              have hf2n : png_checked_flag_set_p_typed flags 2 = false := by
                cases hfs : png_checked_flag_set_p_typed flags 2
                · rfl
                · exact False.elim (hc4 (Or.inr ⟨hi1, hfs⟩))
              simp only [hi1, hf2n, aNot, aNumEq, decide_true, show ¬ ((1 : Int) = 0) by omega,
                         decide_false, Bool.not_false, Bool.not_true, aTruth_aBool,
                         Bool.false_eq_true, ↓reduceIte]
          rw [hf4]; simp only [Bool.false_eq_true, ↓reduceIte]
          have hdec_bad :
              let rb := 1 + Int.fdiv (w * png_checked_png_bpp_typed ct bd + 7) 8
              h > Int.fdiv 1152921504606846975 rb ∨ h * rb > mdb := by
            rcases hbad with h1 | h2 | h3 | h4 | ⟨_, _, _, _, _, h5⟩
            · exact False.elim (hc1 h1)
            · exact False.elim (hc2 h2.2)
            · exact False.elim (hc3 h3)
            · exact False.elim (hc4 h4)
            · exact h5
          dsimp only at hdec_bad
          have hdb := (png_decoded_bytes_overflow_free_safe w h ct bd hw61 hh61 hct61 hbd61).2
            (by omega) (by omega) (by omega) (by omega) hctv
          dsimp only at hdb
          by_cases hov : h > Int.fdiv 1152921504606846975 (1 + Int.fdiv (w * png_checked_png_bpp_typed ct bd + 7) 8)
          · rw [hdb.1 hov]
            simp only [aLt, show (-1 : Int) < 1 by omega, decide_true, aTruth_aBool, ↓reduceIte]
          · have hdb2 := hdb.2 (by omega)
            rw [hdb2.1]
            have hgt : h * (1 + Int.fdiv (w * png_checked_png_bpp_typed ct bd + 7) 8) > mdb := by
              rcases hdec_bad with h1 | h2
              · exact False.elim (hov h1)
              · exact h2
            simp only [aLt, aGt,
                       show ¬ (h * (1 + Int.fdiv (w * png_checked_png_bpp_typed ct bd + 7) 8) < 1) by omega,
                       hgt, decide_false, decide_true, aTruth_aBool, Bool.false_eq_true, ↓reduceIte]

/-! ## Section 3: Pass 2 Universal Algebraic & Protocol Invariants (PLTE, tRNS, Critical, DoS, Wrappers, Encoder) -/

/-- Universal Theorem 9: RFC 2083 `PLTE` palette rules (`-8`):
    (1) Color types `0` (grayscale) and `4` (grayscale+alpha), duplicate `PLTE`, `PLTE` after `IDAT`,
        and `PLTE` after `tRNS` are universally rejected with `-8`;
    (2) Length `< 3`, `> 768`, or `clen % 3 != 0` is universally rejected with `-8`;
    (3) For indexed color (`ct = 3`), `clen / 3 > 2^bd` (`indexed-max-plte bd`) is rejected with `-8`;
    (4) Otherwise `check-plte` returns exact palette entry count `clen / 3` in `[1, 256]`. -/
theorem png_plte_rules_and_prohibitions
    (ct bd clen idat_state plte_entries : Int) (has_trns : Bool) :
    (png_checked_indexed_max_plte_typed 1 = 2 ∧ png_checked_indexed_max_plte_typed 2 = 4 ∧
     png_checked_indexed_max_plte_typed 4 = 16 ∧ png_checked_indexed_max_plte_typed 8 = 256) ∧
    ((ct = 0 ∨ ct = 4 ∨ plte_entries > 0 ∨ idat_state > 0 ∨ has_trns = true) →
      png_checked_check_plte_typed ct bd clen idat_state plte_entries has_trns = -8) ∧
    ((clen < 3 ∨ clen > 768 ∨ Int.fmod clen 3 ≠ 0) →
      png_checked_check_plte_typed ct bd clen idat_state plte_entries has_trns = -8) ∧
    (ct = 3 → Int.fdiv clen 3 > png_checked_indexed_max_plte_typed bd →
      png_checked_check_plte_typed ct bd clen idat_state plte_entries has_trns = -8) ∧
    (ct ≠ 0 → ct ≠ 4 → plte_entries ≤ 0 → idat_state ≤ 0 → has_trns = false →
     3 ≤ clen → clen ≤ 768 → Int.fmod clen 3 = 0 →
     (ct = 3 → Int.fdiv clen 3 ≤ png_checked_indexed_max_plte_typed bd) →
      png_checked_check_plte_typed ct bd clen idat_state plte_entries has_trns = Int.fdiv clen 3 ∧
      1 ≤ Int.fdiv clen 3 ∧ Int.fdiv clen 3 ≤ 256) := by
  refine ⟨⟨rfl, rfl, rfl, rfl⟩, ?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold png_checked_check_plte_typed
    have hc : (((((decide (ct = 0)) || (decide (ct = 4))) || (decide (plte_entries > 0))) ||
                (decide (idat_state > 0))) || has_trns) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hbad with h | h | h | h | h <;> simp [h]
    simp only [hc, ↓reduceDIte]
  · intro hlen
    unfold png_checked_check_plte_typed
    split
    · rfl
    · have hc : (((decide (clen < 3)) || (decide (clen > 768))) ||
                 (!(decide (Int.fmod clen 3 = 0)))) = true := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]
        rcases hlen with h | h | h
        · left; left; exact h
        · left; right; exact h
        · right; exact h
      simp only [hc, ↓reduceDIte]
  · intro hct3 hgt
    unfold png_checked_check_plte_typed
    split
    · rfl
    · split
      · rfl
      · simp only [hct3, ↓reduceDIte, hgt, decide_true]
  · intro hc0 hc4 hp0 hi0 hnt hlo hhi hmod hidx
    unfold png_checked_check_plte_typed
    have h1 : (((((decide (ct = 0)) || (decide (ct = 4))) || (decide (plte_entries > 0))) ||
                (decide (idat_state > 0))) || has_trns) = false := by
      subst hnt
      simp only [Bool.or_false, Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have h2 : (((decide (clen < 3)) || (decide (clen > 768))) ||
               (!(decide (Int.fmod clen 3 = 0)))) = false := by
      simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq]
      exact ⟨⟨by omega, by omega⟩, hmod⟩
    have h3 : (if _h : ct = 3 then decide (Int.fdiv clen 3 > png_checked_indexed_max_plte_typed bd)
               else false) = false := by
      by_cases hct3 : ct = 3
      · simp only [hct3, ↓reduceDIte, decide_eq_false_iff_not]; have := hidx hct3; omega
      · simp only [hct3, ↓reduceDIte]
    have hdiv : Int.fdiv clen 3 = clen / 3 := by
      rw [Int.fdiv_eq_ediv]; simp [show (0 : Int) ≤ 3 by omega]
    simp only [h1, h2, h3, Bool.false_eq_true, ↓reduceDIte]
    refine ⟨trivial, ?_, ?_⟩ <;> (rw [hdiv]; omega)

/-- Universal Theorem 10: RFC 2083 `tRNS` transparency rules (`-8`):
    (1) Duplicate `tRNS`, `tRNS` after `IDAT`, and alpha color types `4` and `6` are universally `-8`;
    (2) `ct = 0` accepts iff `clen = 2`, `ct = 2` accepts iff `clen = 6`, `ct = 3` accepts iff
        `plte_entries > 0` and `1 <= clen <= plte_entries`, and all other color types return `-8`. -/
theorem png_trns_rules_and_prohibitions
    (ct clen idat_state plte_entries : Int) (has_trns : Bool) :
    ((has_trns = true ∨ idat_state > 0 ∨ ct = 4 ∨ ct = 6) →
      png_checked_check_trns_typed ct clen idat_state plte_entries has_trns = -8) ∧
    (has_trns = false → idat_state ≤ 0 →
      (ct = 0 → png_checked_check_trns_typed 0 clen idat_state plte_entries false =
                  if clen = 2 then 0 else -8) ∧
      (ct = 2 → png_checked_check_trns_typed 2 clen idat_state plte_entries false =
                  if clen = 6 then 0 else -8) ∧
      (ct = 3 → png_checked_check_trns_typed 3 clen idat_state plte_entries false =
                  if plte_entries > 0 ∧ 1 ≤ clen ∧ clen ≤ plte_entries then 0 else -8) ∧
      (ct ≠ 0 → ct ≠ 2 → ct ≠ 3 →
        png_checked_check_trns_typed ct clen idat_state plte_entries false = -8)) := by
  constructor
  · intro hbad
    unfold png_checked_check_trns_typed
    have hc : (((has_trns || (decide (idat_state > 0))) || (decide (ct = 4))) || (decide (ct = 6))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hbad with h | h | h | h <;> simp [h]
    simp only [hc, ↓reduceDIte]
  · intro hnt hi0
    subst hnt
    refine ⟨?_, ?_, ?_, ?_⟩
    · intro _
      unfold png_checked_check_trns_typed
      have h1 : (((false || (decide (idat_state > 0))) || (decide ((0 : Int) = 4))) || (decide ((0 : Int) = 6))) = false := by
        simp only [Bool.false_or, Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [h1, Bool.false_eq_true, ↓reduceDIte]
      by_cases h2 : clen = 2 <;> simp only [h2, ↓reduceDIte, ↓reduceIte]
    · intro _
      unfold png_checked_check_trns_typed
      have h1 : (((false || (decide (idat_state > 0))) || (decide ((2 : Int) = 4))) || (decide ((2 : Int) = 6))) = false := by
        simp only [Bool.false_or, Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [h1, Bool.false_eq_true, show ¬ ((2 : Int) = 0) by omega, ↓reduceDIte]
      by_cases h6 : clen = 6 <;> simp only [h6, ↓reduceDIte, ↓reduceIte]
    · intro _
      unfold png_checked_check_trns_typed
      have h1 : (((false || (decide (idat_state > 0))) || (decide ((3 : Int) = 4))) || (decide ((3 : Int) = 6))) = false := by
        simp only [Bool.false_or, Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [h1, Bool.false_eq_true, show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte]
      by_cases hok : plte_entries > 0 ∧ 1 ≤ clen ∧ clen ≤ plte_entries
      · have hbt : (((decide (plte_entries > 0)) && (decide (clen ≥ 1))) && (decide (clen ≤ plte_entries))) = true := by
          simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
        rw [hbt]; simp only [hok, true_and, ↓reduceDIte, ↓reduceIte]
      · have hbf : (((decide (plte_entries > 0)) && (decide (clen ≥ 1))) && (decide (clen ≤ plte_entries))) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        rw [hbf]; simp only [hok, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    · intro h0 h2 h3
      unfold png_checked_check_trns_typed
      split
      · rfl
      · simp only [h0, h2, h3, ↓reduceDIte]

private theorem fxand32_upper_zero (b : Int) (hlo : 65 ≤ b) (hhi : b ≤ 90) :
    aFxAndInt b 32 = 0 := by
  have hb : b = 65 ∨ b = 66 ∨ b = 67 ∨ b = 68 ∨ b = 69 ∨ b = 70 ∨ b = 71 ∨ b = 72 ∨ b = 73 ∨
      b = 74 ∨ b = 75 ∨ b = 76 ∨ b = 77 ∨ b = 78 ∨ b = 79 ∨ b = 80 ∨ b = 81 ∨ b = 82 ∨ b = 83 ∨
      b = 84 ∨ b = 85 ∨ b = 86 ∨ b = 87 ∨ b = 88 ∨ b = 89 ∨ b = 90 := by omega
  rcases hb with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
    rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide

private theorem fxand32_lower_32 (b : Int) (hlo : 97 ≤ b) (hhi : b ≤ 122) :
    aFxAndInt b 32 = 32 := by
  have hb : b = 97 ∨ b = 98 ∨ b = 99 ∨ b = 100 ∨ b = 101 ∨ b = 102 ∨ b = 103 ∨ b = 104 ∨ b = 105 ∨
      b = 106 ∨ b = 107 ∨ b = 108 ∨ b = 109 ∨ b = 110 ∨ b = 111 ∨ b = 112 ∨ b = 113 ∨ b = 114 ∨
      b = 115 ∨ b = 116 ∨ b = 117 ∨ b = 118 ∨ b = 119 ∨ b = 120 ∨ b = 121 ∨ b = 122 := by omega
  rcases hb with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
    rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide

/-- Universal Theorem 11: duplicate `IHDR` (`-6`) and unknown critical chunk (`-9`) rejection:
    for ANY unknown chunk tag (outside `{IHDR, PLTE, tRNS, iCCP, zTXt, iTXt}`),
    `(t0 & 32) == 0` (including every uppercase ASCII first letter `'A'..'Z'`) is universally
    rejected with `-9`, while `(t0 & 32) != 0` (including every lowercase `'a'..'z'`) returns `0`. -/
theorem png_unknown_critical_and_dup_ihdr_rejected
    (tag t0 clen flags ct bd max_anc idat_state plte_entries : Int) (has_trns : Bool) :
    png_checked_check_other_chunk_typed 1229472850 t0 clen flags ct bd max_anc
      idat_state plte_entries has_trns = -6 ∧
    (tag ≠ 1229472850 → tag ≠ 1347179589 → tag ≠ 1951551059 →
     tag ≠ 1766015824 → tag ≠ 2052348020 → tag ≠ 1767135348 →
      (aFxAndInt t0 32 = 0 →
        png_checked_check_other_chunk_typed tag t0 clen flags ct bd max_anc
          idat_state plte_entries has_trns = -9) ∧
      (65 ≤ t0 → t0 ≤ 90 →
        png_checked_check_other_chunk_typed tag t0 clen flags ct bd max_anc
          idat_state plte_entries has_trns = -9) ∧
      (aFxAndInt t0 32 ≠ 0 →
        png_checked_check_other_chunk_typed tag t0 clen flags ct bd max_anc
          idat_state plte_entries has_trns = 0) ∧
      (97 ≤ t0 → t0 ≤ 122 →
        png_checked_check_other_chunk_typed tag t0 clen flags ct bd max_anc
          idat_state plte_entries has_trns = 0)) := by
  constructor
  · unfold png_checked_check_other_chunk_typed; rfl
  · intro h1 h2 h3 h4 h5 h6
    have hnb : png_checked_ancillary_bomb_tag_p_typed tag = false := by
      unfold png_checked_ancillary_bomb_tag_p_typed
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; exact ⟨⟨h4, h5⟩, h6⟩
    have hbase : png_checked_check_other_chunk_typed tag t0 clen flags ct bd max_anc
        idat_state plte_entries has_trns = if aFxAndInt t0 32 = 0 then -9 else 0 := by
      unfold png_checked_check_other_chunk_typed
      simp only [h1, h2, h3, hnb, Bool.false_eq_true, ↓reduceDIte]
      by_cases hz : aFxAndInt t0 32 = 0 <;> simp only [hz, ↓reduceDIte, ↓reduceIte]
    rw [hbase]
    refine ⟨fun hz => by simp only [hz, ↓reduceIte],
            fun hlo hhi => by simp only [fxand32_upper_zero t0 hlo hhi, ↓reduceIte],
            fun hnz => by simp only [hnz, ↓reduceIte],
            fun hlo hhi => by
              have h32 := fxand32_lower_32 t0 hlo hhi
              simp only [show aFxAndInt t0 32 ≠ 0 by omega, ↓reduceIte]⟩

/-- Universal Theorem 12: ancillary decompression-bomb caps (`-11` for `iCCP`/`zTXt`/`iTXt`) and
    DoS caps (`-10` for `max-chunks` and `max-idat-bytes`). -/
theorem png_ancillary_bomb_and_dos_caps_rejected [AValModel]
    (tag t0 clen flags ct bd max_anc idat_state plte_entries : Int) (has_trns : Bool) :
    (png_checked_ancillary_bomb_tag_p_typed tag = true ↔
      tag = 1766015824 ∨ tag = 2052348020 ∨ tag = 1767135348) ∧
    (png_checked_ancillary_bomb_tag_p_typed tag = true →
      png_checked_check_other_chunk_typed tag t0 clen flags ct bd max_anc
        idat_state plte_entries has_trns =
        if png_checked_flag_set_p_typed flags 4 = true ∨ clen > max_anc then -11 else 0) ∧
    (∀ (buf mt : List Int) (cur end_ mc mi ma chunks is_ ib pe rem : Int) (ht : Bool) (hrem : rem ≥ 0),
      cur < end_ → rem > 0 → end_ - cur ≥ 12 → chunks ≥ mc →
      png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc mi ma
        chunks is_ ib pe ht mt rem hrem = png_checked_meta_fail_typed mt (-10)) ∧
    (∀ (fuel : Nat) (buf mt : List Int) (pos end_ md mp mdb mi ma : Int),
      10 ≤ aI64VecLenTyped mt →
      aIn61 (AVal.int (buf.length : Int)) = true →
      aIn61 (AVal.int pos) = true → aIn61 (AVal.int end_) = true → aIn61 (AVal.int flags) = true →
      aIn61 (AVal.int md) = true → aIn61 (AVal.int mp) = true → aIn61 (AVal.int mdb) = true →
      aIn61 (AVal.int mi) = true → aIn61 (AVal.int ma) = true →
      0 ≤ pos → pos + 20 ≤ end_ → end_ ≤ (buf.length : Int) → 0 ≤ flags → flags ≤ 31 →
      0 ≤ md → 0 ≤ mp → 0 ≤ mdb → 0 ≤ mi → 0 ≤ ma →
      pos + 7 ≤ 1152921504606846975 →
      png_checked_png_has_sig_p_typed buf pos end_ = true →
      png_checked_png_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int md) (AVal.int mp) (AVal.int mdb)
        (AVal.int 0) (AVal.int mi) (AVal.int ma) (AVal.i64vec mt) =
        AVal.i64vec (png_checked_meta_fail_typed mt (-10))) := by
  have hbt : png_checked_ancillary_bomb_tag_p_typed tag = true ↔
      tag = 1766015824 ∨ tag = 2052348020 ∨ tag = 1767135348 := by
    unfold png_checked_ancillary_bomb_tag_p_typed
    simp only [Bool.or_eq_true, decide_eq_true_eq]
    constructor <;> intro h <;> omega
  refine ⟨hbt, ?_, ?_, ?_⟩
  · intro hb
    have htag := hbt.mp hb
    unfold png_checked_check_other_chunk_typed
    simp only [show tag ≠ 1229472850 by omega, show tag ≠ 1347179589 by omega,
               show tag ≠ 1951551059 by omega, hb, ↓reduceDIte]
    by_cases hkill : png_checked_flag_set_p_typed flags 4 = true ∨ clen > max_anc
    · have hc : (png_checked_flag_set_p_typed flags 4 || decide (clen > max_anc)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hkill
      simp only [hc, hkill, ↓reduceDIte, ↓reduceIte]
    · have hc : (png_checked_flag_set_p_typed flags 4 || decide (clen > max_anc)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]
        exact ⟨by cases h : png_checked_flag_set_p_typed flags 4
                  · rfl
                  · exact False.elim (hkill (Or.inl h)),
               fun hgt => hkill (Or.inr hgt)⟩
      simp only [hc, hkill, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
  · intro buf mt cur end_ mc mi ma chunks is_ ib pe rem ht hrem h1 h2 h3 h4
    unfold png_checked_scan_chunks_loop_typed
    simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
               show ¬ (end_ - cur < 12) by omega, h4, ↓reduceDIte]
  · intro fuel buf mt pos end_ md mp mdb mi ma hmt hbuf hp he hf hmd hmp hmdb hmi hma
      hp0 hpe20 he1 hf0 hf1 hmd0 hmp0 hmdb0 hmi0 hma0 hp7 hsig
    have hmt_ge : ¬ ((mt.length : Int) < 10) := by
      unfold aI64VecLenTyped at hmt; rw [Int.ofNat_eq_natCast] at hmt; omega
    have hlen_nn : 0 ≤ (buf.length : Int) := Int.natCast_nonneg _
    have hcb : png_checked_check_bounds_typed (buf.length : Int) pos end_ = true := by
      unfold png_checked_check_bounds_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : png_checked_png_flags_valid_p_typed flags = true := by
      unfold png_checked_png_flags_valid_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hmt_lt_f : aTruth (aLt (aI64VecLen (AVal.i64vec mt)) (AVal.int 10)) = false := by
      simp only [aI64VecLen, aLt, hmt_ge, decide_false, aTruth_aBool]
    have hcond_f :
        aTruth
          (let __xal_or := aNot (png_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_))
           if aTruth __xal_or then __xal_or
           else let __xal_or := aNot (png_checked_png_flags_valid_p (AVal.int flags))
                if aTruth __xal_or then __xal_or
                else let __xal_or := aLt (AVal.int md) (AVal.int 0)
                     if aTruth __xal_or then __xal_or
                     else let __xal_or := aLt (AVal.int mp) (AVal.int 0)
                          if aTruth __xal_or then __xal_or
                          else let __xal_or := aLt (AVal.int mdb) (AVal.int 0)
                               if aTruth __xal_or then __xal_or
                               else let __xal_or := aLt (AVal.int 0) (AVal.int 0)
                                    if aTruth __xal_or then __xal_or
                                    else let __xal_or := aLt (AVal.int mi) (AVal.int 0)
                                         if aTruth __xal_or then __xal_or
                                         else aLt (AVal.int ma) (AVal.int 0)) = false := by
      simp only [aU8VecLen, aval_check_bounds (buf.length : Int) pos end_ hbuf hp he,
                 aval_flags_valid flags hf, hcb, hfv, aNot, aLt, Bool.not_true,
                 show ¬ (md < 0) by omega, show ¬ (mp < 0) by omega, show ¬ (mdb < 0) by omega,
                 show ¬ ((0 : Int) < 0) by omega, show ¬ (mi < 0) by omega, show ¬ (ma < 0) by omega,
                 decide_false, aTruth_aBool, Bool.false_eq_true, ↓reduceIte]
    have hsig_f : aTruth (aNot (png_checked_png_has_sig_p (AVal.u8vec buf) (AVal.int pos) (AVal.int end_))) = false := by
      rw [aval_has_sig buf pos end_ hbuf hp he hp7, hsig]; rfl
    have hp0_ge : aTruth (aLt (aSub (AVal.int end_) (aAdd (AVal.int pos) (AVal.int 8))) (AVal.int 12)) = false := by
      simp only [aAdd, aSub, aLt, show ¬ (end_ - (pos + 8) < 12) by omega, decide_false, aTruth_aBool]
    unfold png_checked_png_validate_into
    simp only [aIsU8Vec, aIsI64Vec, aGuardTy_true, hp, he, hf, hmd, hmp, hmdb,
               show aIn61 (AVal.int 0) = true by decide, hmi, hma, aGuard_true]
    apply aGuardTy_i64vec
    rw [hmt_lt_f]; simp only [Bool.false_eq_true, ↓reduceIte]
    rw [hcond_f]; simp only [Bool.false_eq_true, ↓reduceIte]
    rw [hsig_f]; simp only [Bool.false_eq_true, ↓reduceIte]
    rw [hp0_ge]; simp only [Bool.false_eq_true, ↓reduceIte, aLe, show (0 : Int) ≤ 0 by omega,
                            decide_true, aTruth_aBool]
    exact aval_meta_fail mt (-10) (by decide)

private theorem check_other_chunk_mono (tag t0 clen flags ct bd ma1 ma2 is_ pe : Int) (ht : Bool)
    (hle : ma1 ≤ ma2)
    (hok : 0 ≤ png_checked_check_other_chunk_typed tag t0 clen flags ct bd ma1 is_ pe ht) :
    png_checked_check_other_chunk_typed tag t0 clen flags ct bd ma2 is_ pe ht =
      png_checked_check_other_chunk_typed tag t0 clen flags ct bd ma1 is_ pe ht := by
  unfold png_checked_check_other_chunk_typed at hok ⊢
  by_cases h1 : tag = 1229472850
  · simp only [h1, ↓reduceDIte]
  · simp only [h1, ↓reduceDIte] at hok ⊢
    by_cases h2 : tag = 1347179589
    · simp only [h2, ↓reduceDIte]
    · simp only [h2, ↓reduceDIte] at hok ⊢
      by_cases h3 : tag = 1951551059
      · simp only [h3, ↓reduceDIte]
      · simp only [h3, ↓reduceDIte] at hok ⊢
        by_cases hb : png_checked_ancillary_bomb_tag_p_typed tag = true
        · simp only [hb, ↓reduceDIte] at hok ⊢
          by_cases hk1 : (png_checked_flag_set_p_typed flags 4 || decide (clen > ma1)) = true
          · simp only [hk1, ↓reduceDIte] at hok; omega
          · have hk1f : (png_checked_flag_set_p_typed flags 4 || decide (clen > ma1)) = false :=
              Bool.eq_false_iff.mpr hk1
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hk1f
            have hk2f : (png_checked_flag_set_p_typed flags 4 || decide (clen > ma2)) = false := by
              simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; exact ⟨hk1f.1, by omega⟩
            simp only [hk1, hk2f, Bool.false_eq_true, ↓reduceDIte]
        · simp only [hb, Bool.false_eq_true, ↓reduceDIte]

private theorem meta_fail_rc_typed (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    png_checked_png_meta_rc_typed (png_checked_meta_fail_typed mt e) = e := by
  have hlen : aI64VecLenTyped (png_checked_meta_fail_typed mt e) = aI64VecLenTyped mt :=
    meta_write_len mt e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)
  unfold png_checked_png_meta_rc_typed png_checked_get_i64_typed
  rw [hlen]
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
  have h0 := meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) 0 (by omega) (by omega)
  exact h0

/-- Universal Theorem 13: full chunk-scanner DoS cap monotonicity across `max-chunks`,
    `max-idat-bytes`, and `max-ancillary-bytes`: if `scan-chunks-start` succeeds (`rc >= 0`)
    under tighter caps `(mc1, mi1, ma1)`, it produces the EXACT same metadata vector under
    any looser caps `(mc2, mi2, ma2)` (contrapositively, tightening caps never accepts a rejected stream). -/
theorem png_scan_chunks_dos_cap_monotonicity
    (buf mt : List Int) (p1 end_ flags ct bd mc1 mc2 mi1 mi2 ma1 ma2 : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) (hmc : mc1 ≤ mc2) (hmi : mi1 ≤ mi2) (hma : ma1 ≤ ma2)
    (hok : 0 ≤ png_checked_png_meta_rc_typed
      (png_checked_scan_chunks_start_typed buf p1 end_ flags ct bd mc1 mi1 ma1 mt)) :
    png_checked_scan_chunks_start_typed buf p1 end_ flags ct bd mc2 mi2 ma2 mt =
      png_checked_scan_chunks_start_typed buf p1 end_ flags ct bd mc1 mi1 ma1 mt := by
  have scan_chunks_mono_nat : ∀ (k : Nat)
      (buf mt : List Int) (cur end_ flags ct bd mc1 mc2 mi1 mi2 ma1 ma2 chunks is_ ib pe : Int)
      (ht : Bool),
      10 ≤ aI64VecLenTyped mt → mc1 ≤ mc2 → mi1 ≤ mi2 → ma1 ≤ ma2 →
      0 ≤ png_checked_png_meta_rc_typed
            (png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc1 mi1 ma1
              chunks is_ ib pe ht mt (↑k) (by omega)) →
      png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc2 mi2 ma2
        chunks is_ ib pe ht mt (↑k) (by omega) =
      png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc1 mi1 ma1
        chunks is_ ib pe ht mt (↑k) (by omega) := by
    intro k
    have hrc_fail := meta_fail_rc_typed
    induction k with
    | zero =>
      intro buf mt cur end_ flags ct bd mc1 mc2 mi1 mi2 ma1 ma2 chunks is_ ib pe ht hm _ _ _ hok
      unfold png_checked_scan_chunks_loop_typed at hok ⊢
      by_cases hc : cur ≥ end_
      · simp only [hc, ↓reduceDIte]
      · simp only [hc, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    | succ m ih =>
      intro buf mt cur end_ flags ct bd mc1 mc2 mi1 mi2 ma1 ma2 chunks is_ ib pe ht hm hmc hmi hma hok
      conv at hok => arg 2; arg 1; unfold png_checked_scan_chunks_loop_typed
      conv => lhs; unfold png_checked_scan_chunks_loop_typed
      conv => rhs; unfold png_checked_scan_chunks_loop_typed
      simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega,
                 ↓reduceDIte] at hok ⊢
      by_cases h1 : cur ≥ end_
      · simp only [h1, ↓reduceDIte]
      · simp only [h1, ↓reduceDIte] at hok ⊢
        by_cases h2 : end_ - cur < 12
        · simp only [h2, ↓reduceDIte]
        · simp only [h2, ↓reduceDIte] at hok ⊢
          by_cases h3 : chunks ≥ mc1
          · simp only [h3, ↓reduceDIte, hrc_fail mt (-10) hm] at hok; omega
          · simp only [h3, ↓reduceDIte] at hok
            simp only [h3, show ¬ (chunks ≥ mc2) by omega, ↓reduceDIte]
            by_cases h4 : png_checked_check_chunk_frame_typed buf cur end_ flags < 0
            · simp only [h4, ↓reduceDIte]
            · simp only [h4, ↓reduceDIte] at hok ⊢
              by_cases h5 : png_checked_get_be32_typed buf (cur + 4) = 1229278788
              · simp only [h5, ↓reduceDIte]
              · simp only [h5, ↓reduceDIte] at hok ⊢
                by_cases h6 : png_checked_get_be32_typed buf (cur + 4) = 1229209940
                · simp only [h6, ↓reduceDIte] at hok ⊢
                  by_cases h7 : ((decide (is_ = 2)) || ((decide (ct = 3)) && (decide (pe = 0)))) = true
                  · simp only [h7, ↓reduceDIte]
                  · simp only [h7, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
                    by_cases h8 : png_checked_check_chunk_frame_typed buf cur end_ flags > mi1 - ib
                    · simp only [h8, ↓reduceDIte, hrc_fail mt (-10) hm] at hok; omega
                    · simp only [h8, ↓reduceDIte] at hok
                      simp only [h8, show ¬ (png_checked_check_chunk_frame_typed buf cur end_ flags > mi2 - ib) by omega,
                                 ↓reduceDIte]
                      exact ih buf mt _ end_ flags ct bd mc1 mc2 mi1 mi2 ma1 ma2 (chunks + 1) 1 _ pe ht
                        hm hmc hmi hma hok
                · simp only [h6, ↓reduceDIte] at hok ⊢
                  by_cases h9 : png_checked_check_other_chunk_typed
                      (png_checked_get_be32_typed buf (cur + 4))
                      (png_checked_get_u8_typed buf (cur + 4))
                      (png_checked_check_chunk_frame_typed buf cur end_ flags)
                      flags ct bd ma1 (if _h : is_ = 1 then 2 else is_) pe ht < 0
                  · simp only [h9, ↓reduceDIte, hrc_fail mt _ hm] at hok; omega
                  · have hmono := check_other_chunk_mono
                      (png_checked_get_be32_typed buf (cur + 4))
                      (png_checked_get_u8_typed buf (cur + 4))
                      (png_checked_check_chunk_frame_typed buf cur end_ flags)
                      flags ct bd ma1 ma2 (if _h : is_ = 1 then 2 else is_) pe ht hma (by omega)
                    rw [hmono]
                    simp only [h9, ↓reduceDIte] at hok ⊢
                    exact ih buf mt _ end_ flags ct bd mc1 mc2 mi1 mi2 ma1 ma2 (chunks + 1)
                      (if _h : is_ = 1 then 2 else is_) ib _ _ hm hmc hmi hma hok
  unfold png_checked_scan_chunks_start_typed at hok ⊢
  by_cases hbad : ((decide (p1 < 0)) || (decide (p1 > end_))) = true
  · simp only [hbad, ↓reduceDIte]
  · have hbf : ((decide (p1 < 0)) || (decide (p1 > end_))) = false := Bool.eq_false_iff.mpr hbad
    simp only [hbf, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
    have hnn : 0 ≤ (end_ - p1) + 1 := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hbf; omega
    obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le hnn
    have hres := scan_chunks_mono_nat k buf mt p1 end_ flags ct bd mc1 mc2 mi1 mi2 ma1 ma2 1 0 0 0 false
      hmt hmc hmi hma (by simpa only [hk] using hok)
    simpa only [hk] using hres

/-- Universal Theorem 14: wrapper propagation (`png-validate`, `png-valid?`, `png-validate-checked`)
    directly from `png-validate-into` across arbitrary buffers, limits, and fuel. -/
theorem png_validate_wrapper_propagation [AValModel]
    (fuel : Nat) (buf : List Int) (pos end_ flags md mp mdb mc mi ma r : Int)
    (hp : aIn61 (AVal.int pos) = true) (he : aIn61 (AVal.int end_) = true)
    (hf : aIn61 (AVal.int flags) = true)
    (hmd : aIn61 (AVal.int md) = true) (hmp : aIn61 (AVal.int mp) = true)
    (hmdb : aIn61 (AVal.int mdb) = true) (hmc : aIn61 (AVal.int mc) = true)
    (hmi : aIn61 (AVal.int mi) = true) (hma : aIn61 (AVal.int ma) = true)
    (hr61 : aIn61 (AVal.int r) = true)
    (hrc : png_checked_png_meta_rc
      (png_checked_png_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int md) (AVal.int mp) (AVal.int mdb)
        (AVal.int mc) (AVal.int mi) (AVal.int ma) png_checked_png_meta_new) = AVal.int r) :
    png_checked_png_validate fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
      (AVal.int flags) (AVal.int md) (AVal.int mp) (AVal.int mdb)
      (AVal.int mc) (AVal.int mi) (AVal.int ma) = AVal.int r ∧
    png_checked_png_valid_p fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
      (AVal.int flags) (AVal.int md) (AVal.int mp) (AVal.int mdb)
      (AVal.int mc) (AVal.int mi) (AVal.int ma) = aBool (decide (r > 0)) ∧
    png_checked_png_validate_checked fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
      (AVal.int flags) (AVal.int md) (AVal.int mp) (AVal.int mdb)
      (AVal.int mc) (AVal.int mi) (AVal.int ma) =
      if r > 0 then AVal.vec [AVal.err "__data_13:result/result:result/ok", AVal.int r]
      else AVal.vec [AVal.err "__data_13:result/result:result/err", png_checked_png_err_msg (AVal.int r)] := by
  have hv : png_checked_png_validate fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
      (AVal.int flags) (AVal.int md) (AVal.int mp) (AVal.int mdb)
      (AVal.int mc) (AVal.int mi) (AVal.int ma) = AVal.int r := by
    unfold png_checked_png_validate
    simp only [aIsU8Vec, aGuardTy_true, hp, he, hf, hmd, hmp, hmdb, hmc, hmi, hma, aGuard_true,
               hrc, aRet61, hr61, ↓reduceIte]
  refine ⟨hv, ?_, ?_⟩
  · unfold png_checked_png_valid_p
    simp only [aIsU8Vec, aGuardTy_true, hp, he, hf, hmd, hmp, hmdb, hmc, hmi, hma, aGuard_true, hv, aGt]
  · unfold png_checked_png_validate_checked
    simp only [aIsU8Vec, aGuardTy_true, hp, he, hf, hmd, hmp, hmdb, hmc, hmi, hma, aGuard_true, hv, aGt, aTruth_aBool]
    by_cases hpos : r > 0
    · simp only [hpos, decide_true, ↓reduceIte]; rfl
    · simp only [hpos, decide_false, Bool.false_eq_true, ↓reduceIte]; rfl

/-- Universal Theorem 15: minimal 1x1 RGBA8 encoder size (`73`), exact pre-check specification
    (`-1` bad channels/bounds, `-13` undersized `dst`, `73` ok), and universal `dst`-unchanged
    guarantee on every error (`-1` or `-13`) in `png-encode-1x1-rgba-into`. -/
theorem png_encode_1x1_rgba_error_leaves_dst_untouched
    (r g b a dst_len dst_off : Int) (dst : List Int) :
    png_checked_png_encode_1x1_rgba_size_typed = 73 ∧
    ((r < 0 ∨ r > 255 ∨ g < 0 ∨ g > 255 ∨ b < 0 ∨ b > 255 ∨ a < 0 ∨ a > 255 ∨
      dst_len < 0 ∨ dst_off < 0 ∨ dst_off > dst_len) →
      png_checked_png_encode_1x1_rgba_check_typed r g b a dst_len dst_off = -1) ∧
    (0 ≤ r → r ≤ 255 → 0 ≤ g → g ≤ 255 → 0 ≤ b → b ≤ 255 → 0 ≤ a → a ≤ 255 →
     0 ≤ dst_len → 0 ≤ dst_off → dst_off ≤ dst_len → dst_len - dst_off < 73 →
      png_checked_png_encode_1x1_rgba_check_typed r g b a dst_len dst_off = -13) ∧
    (0 ≤ r → r ≤ 255 → 0 ≤ g → g ≤ 255 → 0 ≤ b → b ≤ 255 → 0 ≤ a → a ≤ 255 →
     0 ≤ dst_len → 0 ≤ dst_off → dst_off ≤ dst_len → 73 ≤ dst_len - dst_off →
      png_checked_png_encode_1x1_rgba_check_typed r g b a dst_len dst_off = 73) ∧
    (png_checked_png_encode_1x1_rgba_check_typed r g b a (aU8VecLenTyped dst) dst_off < 0 →
      png_checked_png_encode_1x1_rgba_into_typed r g b a dst dst_off = dst) ∧
    (aU8VecLenTyped dst - dst_off < 73 →
      png_checked_png_encode_1x1_rgba_into_typed r g b a dst dst_off = dst) := by
  have hcheck_neg1 :
      (r < 0 ∨ r > 255 ∨ g < 0 ∨ g > 255 ∨ b < 0 ∨ b > 255 ∨ a < 0 ∨ a > 255 ∨
       dst_len < 0 ∨ dst_off < 0 ∨ dst_off > dst_len) →
      png_checked_png_encode_1x1_rgba_check_typed r g b a dst_len dst_off = -1 := by
    intro hbad
    unfold png_checked_png_encode_1x1_rgba_check_typed
    have hc : (((((((((((decide (r < 0)) || (decide (r > 255))) || (decide (g < 0))) ||
              (decide (g > 255))) || (decide (b < 0))) || (decide (b > 255))) ||
              (decide (a < 0))) || (decide (a > 255))) || (decide (dst_len < 0))) ||
              (decide (dst_off < 0))) || (decide (dst_off > dst_len))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hbad with h | h | h | h | h | h | h | h | h | h | h <;> omega
    simp only [hc, ↓reduceDIte]
  have hcheck_neg13 :
      0 ≤ r → r ≤ 255 → 0 ≤ g → g ≤ 255 → 0 ≤ b → b ≤ 255 → 0 ≤ a → a ≤ 255 →
      0 ≤ dst_len → 0 ≤ dst_off → dst_off ≤ dst_len → dst_len - dst_off < 73 →
      png_checked_png_encode_1x1_rgba_check_typed r g b a dst_len dst_off = -13 := by
    intro hr0 hr1 hg0 hg1 hb0 hb1 ha0 ha1 hl0 ho0 hol hlt
    unfold png_checked_png_encode_1x1_rgba_check_typed
    have hc : (((((((((((decide (r < 0)) || (decide (r > 255))) || (decide (g < 0))) ||
              (decide (g > 255))) || (decide (b < 0))) || (decide (b > 255))) ||
              (decide (a < 0))) || (decide (a > 255))) || (decide (dst_len < 0))) ||
              (decide (dst_off < 0))) || (decide (dst_off > dst_len))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, hlt, ↓reduceDIte]
  have hcheck_ok :
      0 ≤ r → r ≤ 255 → 0 ≤ g → g ≤ 255 → 0 ≤ b → b ≤ 255 → 0 ≤ a → a ≤ 255 →
      0 ≤ dst_len → 0 ≤ dst_off → dst_off ≤ dst_len → 73 ≤ dst_len - dst_off →
      png_checked_png_encode_1x1_rgba_check_typed r g b a dst_len dst_off = 73 := by
    intro hr0 hr1 hg0 hg1 hb0 hb1 ha0 ha1 hl0 ho0 hol hge
    unfold png_checked_png_encode_1x1_rgba_check_typed
    have hc : (((((((((((decide (r < 0)) || (decide (r > 255))) || (decide (g < 0))) ||
              (decide (g > 255))) || (decide (b < 0))) || (decide (b > 255))) ||
              (decide (a < 0))) || (decide (a > 255))) || (decide (dst_len < 0))) ||
              (decide (dst_off < 0))) || (decide (dst_off > dst_len))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, show ¬ (dst_len - dst_off < 73) by omega, ↓reduceDIte]
  refine ⟨rfl, hcheck_neg1, hcheck_neg13, hcheck_ok, ?_, ?_⟩
  · intro hneg
    unfold png_checked_png_encode_1x1_rgba_into_typed
    simp only [hneg, ↓reduceDIte]
  · intro hshort
    have hneg : png_checked_png_encode_1x1_rgba_check_typed r g b a (aU8VecLenTyped dst) dst_off < 0 := by
      unfold png_checked_png_encode_1x1_rgba_check_typed
      split <;> omega
    unfold png_checked_png_encode_1x1_rgba_into_typed
    simp only [hneg, ↓reduceDIte]

/-! ## Section 4: Pass 3 Concrete End-to-End Witnesses (All 13 Error Codes `-1..-13`, Anti-CVE Attacks & Round-Trip)
    Note: Theorems 16..25 below are concrete end-to-end witnesses pinning exact error codes and
    round-trip outputs on constructed byte streams (distinct from universal Theorems 1..15 above). -/

private theorem aval_crc_enabled [AValModel] (flags : Int) (hf : aIn61 (AVal.int flags) = true) :
    png_checked_png_crc_enabled_p (AVal.int flags) = aBool (png_checked_png_crc_enabled_p_typed flags) := by
  unfold png_checked_png_crc_enabled_p png_checked_png_crc_enabled_p_typed
  simp only [hf, aGuard_true, aval_flag_set flags 16 hf (by decide), aval_flag_set flags 8 hf (by decide),
             aNot, aTruth_aBool]
  cases png_checked_flag_set_p_typed flags 16 <;> cases png_checked_flag_set_p_typed flags 8 <;> rfl

private theorem aval_ascii_alpha [AValModel] (b : Int) (hb : aIn61 (AVal.int b) = true) :
    png_checked_ascii_alpha_p (AVal.int b) = aBool (png_checked_ascii_alpha_p_typed b) := by
  unfold png_checked_ascii_alpha_p png_checked_ascii_alpha_p_typed
  simp only [hb, aGuard_true, aGe, aLe, aTruth_aBool]
  by_cases h1 : b ≥ 65 <;> by_cases h2 : b ≤ 90 <;> by_cases h3 : b ≥ 97 <;> by_cases h4 : b ≤ 122 <;>
    simp only [h1, h2, h3, h4, decide_true, decide_false, Bool.true_and, Bool.false_and,
               Bool.true_or, Bool.false_or, Bool.false_eq_true, ↓reduceIte, aTruth_aBool, aTruth, aBool]

private theorem aval_get_i64 [AValModel] (mt : List Int) (i : Int)
    (hi : aIn61 (AVal.int i) = true) (h0 : 0 ≤ i) (h1 : i < (mt.length : Int))
    (v : Int) (hv : mt[i.toNat]? = some v) (hv61 : aIn61 (AVal.int v) = true) :
    png_checked_get_i64 (AVal.i64vec mt) (AVal.int i) = AVal.int v := by
  unfold png_checked_get_i64
  simp only [aIsI64Vec, aGuardTy_true, hi, aGuard_true, aGe, aLt, aI64VecLen,
             show i ≥ 0 by omega, h1, decide_true, aTruth_aBool, ↓reduceIte,
             aI64VecRef, show ¬ (i < 0) by omega, hv, aRet61, hv61]

private theorem aval_png_meta_rc_ok [AValModel] (mt : List Int) (h10 : 10 ≤ (mt.length : Int))
    (v : Int) (hv : mt[0]? = some v) (hv61 : aIn61 (AVal.int v) = true) :
    png_checked_png_meta_rc (AVal.i64vec mt) = AVal.int v := by
  unfold png_checked_png_meta_rc
  simp only [aIsI64Vec, aGuardTy_true, aI64VecLen, aLt, show ¬ ((mt.length : Int) < 10) by omega,
             decide_false, aTruth_aBool, Bool.false_eq_true, ↓reduceIte]
  rw [aval_get_i64 mt 0 (by decide) (by omega) (by omega) v hv hv61]
  simp only [aRet61, hv61, ↓reduceIte]

private theorem aval_meta_finish [AValModel] (mt : List Int)
    (np ch ib pe : Int) (ht : Bool)
    (hnp : aIn61 (AVal.int np) = true) (hch : aIn61 (AVal.int ch) = true)
    (hib : aIn61 (AVal.int ib) = true) (hpe : aIn61 (AVal.int pe) = true)
    (hp9 : aIn61 (AVal.int (pe + if ht then 1024 else 0)) = true) :
    png_checked_meta_finish (AVal.i64vec mt) (AVal.int np) (AVal.int ch) (AVal.int ib)
      (AVal.int pe) (aBool ht) =
      AVal.i64vec (png_checked_meta_finish_typed mt np ch ib pe ht) := by
  unfold png_checked_meta_finish png_checked_meta_finish_typed
  simp only [aIsI64Vec, aGuardTy_true, hnp, hch, hib, hpe, aGuard_true]
  apply aGuardTy_i64vec
  simp only [aI64VecLen, aI64VecLenTyped, Int.ofNat_eq_natCast, aLt, aTruth_aBool]
  by_cases hlt : (mt.length : Int) < 10
  · simp only [hlt, decide_true, ↓reduceIte, ↓reduceDIte]
  · simp only [hlt, decide_false, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte]
    have h9 : aAdd (AVal.int pe) (if ht = true then AVal.int 1024 else AVal.int 0) =
        AVal.int (pe + if ht = true then 1024 else 0) := by cases ht <;> rfl
    rw [h9, aval_put_i64 _ 0 np (by decide) hnp, aval_put_i64 _ 7 ch (by decide) hch,
        aval_put_i64 _ 8 ib (by decide) hib, aval_put_i64 _ 9 _ (by decide) hp9]
    cases ht <;> rfl

/-- Universal Theorem 16: IEEE 802.3 CRC-32 out-of-bounds `-1`, exact 8-bit GF(2) reflected
    basis constants for `0xEDB88320`, exact `"IEND"` and `""` CRC-32 vectors, and universal
    `check-chunk-frame` CRC-32 mismatch (`-5`) vs match / `FLAG-SKIP-CRC` acceptance. -/
theorem png_crc32_and_frame_mismatch_exact (buf : List Int) (pos clen cur end_ flags : Int) :
    (png_checked_check_span_typed (aU8VecLenTyped buf) pos clen = false →
      png_checked_png_crc32_typed buf pos clen = -1) ∧
    (png_checked_crc32_step_byte_typed 0 1 = 1996959894 ∧
     png_checked_crc32_step_byte_typed 0 2 = 3993919788 ∧
     png_checked_crc32_step_byte_typed 0 4 = 124634137 ∧
     png_checked_crc32_step_byte_typed 0 8 = 249268274 ∧
     png_checked_crc32_step_byte_typed 0 16 = 498536548 ∧
     png_checked_crc32_step_byte_typed 0 32 = 997073096 ∧
     png_checked_crc32_step_byte_typed 0 64 = 1994146192 ∧
     png_checked_crc32_step_byte_typed 0 128 = 3988292384) ∧
    png_checked_png_crc32_typed [] 0 0 = 0 ∧
    png_checked_png_crc32_typed [73, 69, 78, 68] 0 4 = 2923585666 ∧
    png_checked_crc32_iend_typed = 2923585666 ∧
    (12 ≤ end_ - cur →
     let flen := png_checked_get_be32_typed buf cur
     flen ≤ 2147483647 →
     png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 4)) = true →
     png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 5)) = true →
     png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 6)) = true →
     png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 7)) = true →
     flen ≤ (end_ - cur) - 12 →
     (png_checked_png_crc_enabled_p_typed flags = true →
      png_checked_png_crc32_typed buf (cur + 4) (4 + flen) ≠
        png_checked_get_be32_typed buf (cur + 8 + flen) →
      png_checked_check_chunk_frame_typed buf cur end_ flags = -5) ∧
     ((png_checked_png_crc_enabled_p_typed flags = false ∨
       png_checked_png_crc32_typed buf (cur + 4) (4 + flen) =
         png_checked_get_be32_typed buf (cur + 8 + flen)) →
      png_checked_check_chunk_frame_typed buf cur end_ flags = flen)) := by
  have hs0 : png_checked_crc32_step_byte_typed 4294967295 73 = 587065670 := by decide
  have hs1 : png_checked_crc32_step_byte_typed 587065670 69 = 2569776211 := by decide
  have hs2 : png_checked_crc32_step_byte_typed 2569776211 78 = 1671382901 := by decide
  have hs3 : png_checked_crc32_step_byte_typed 1671382901 68 = 1371381629 := by decide
  have hfin : aFxXorInt 1371381629 4294967295 = 2923585666 := by decide
  have hfin0 : aFxXorInt 4294967295 4294967295 = 0 := by decide
  refine ⟨?_, ⟨by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide⟩,
          ?_, ?_, ?_, ?_⟩
  · intro hsp
    unfold png_checked_png_crc32_typed
    simp only [hsp, Bool.not_false, ↓reduceDIte]
  · unfold png_checked_png_crc32_typed
    simp only [show png_checked_check_span_typed (aU8VecLenTyped []) 0 0 = true by decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte, Int.add_zero]
    unfold png_checked_crc32_loop_typed
    simp only [show (0 : Int) ≥ 0 by omega, ↓reduceDIte, hfin0]
  · unfold png_checked_png_crc32_typed
    simp only [show png_checked_check_span_typed (aU8VecLenTyped [73, 69, 78, 68]) 0 4 = true by decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte, Int.zero_add]
    unfold png_checked_crc32_loop_typed; simp only [show ¬ ((0 : Int) ≥ 4) by omega, show ¬ ((4 : Int) ≤ 0) by omega, ↓reduceDIte]
    simp only [show png_checked_get_u8_typed [73, 69, 78, 68] 0 = 73 by decide, hs0,
               show (0 : Int) + 1 = 1 by rfl, show (4 : Int) - 1 = 3 by rfl]
    unfold png_checked_crc32_loop_typed; simp only [show ¬ ((1 : Int) ≥ 4) by omega, show ¬ ((3 : Int) ≤ 0) by omega, ↓reduceDIte]
    simp only [show png_checked_get_u8_typed [73, 69, 78, 68] 1 = 69 by decide, hs1,
               show (1 : Int) + 1 = 2 by rfl, show (3 : Int) - 1 = 2 by rfl]
    unfold png_checked_crc32_loop_typed; simp only [show ¬ ((2 : Int) ≥ 4) by omega, show ¬ ((2 : Int) ≤ 0) by omega, ↓reduceDIte]
    simp only [show png_checked_get_u8_typed [73, 69, 78, 68] 2 = 78 by decide, hs2,
               show (2 : Int) + 1 = 3 by rfl, show (2 : Int) - 1 = 1 by rfl]
    unfold png_checked_crc32_loop_typed; simp only [show ¬ ((3 : Int) ≥ 4) by omega, show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte]
    simp only [show png_checked_get_u8_typed [73, 69, 78, 68] 3 = 68 by decide, hs3,
               show (3 : Int) + 1 = 4 by rfl, show (1 : Int) - 1 = 0 by rfl]
    unfold png_checked_crc32_loop_typed; simp only [show (4 : Int) ≥ 4 by omega, ↓reduceDIte, hfin]
  · unfold png_checked_crc32_iend_typed png_checked_crc32_be32_typed
    rw [show aFxAndInt (aFxShrInt 1229278788 24) 255 = 73 by decide,
        show aFxAndInt (aFxShrInt 1229278788 16) 255 = 69 by decide,
        show aFxAndInt (aFxShrInt 1229278788 8) 255 = 78 by decide,
        show aFxAndInt 1229278788 255 = 68 by decide, hs0, hs1, hs2, hs3, hfin]
  · intro h12 flen hhi ha0 ha1 ha2 ha3 hfit
    have hbase : png_checked_check_chunk_frame_typed buf cur end_ flags =
        if png_checked_png_crc_enabled_p_typed flags = true ∧
           png_checked_png_crc32_typed buf (cur + 4) (4 + flen) ≠
             png_checked_get_be32_typed buf (cur + 8 + flen) then -5 else flen := by
      unfold png_checked_check_chunk_frame_typed
      have h12f : ¬ (end_ - cur < 12) := by omega
      have hhif : ¬ (flen > 2147483647) := by omega
      have hfitf : ¬ (flen > (end_ - cur) - 12) := by omega
      simp only [h12f, ↓reduceDIte]
      change (if _h : flen > 2147483647 then -3
              else if _h : (!(if _h : png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 4)) = true then
                                if _h : png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 5)) = true then
                                  if _h : png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 6)) = true then
                                    png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 7))
                                  else false else false else false)) = true then -3
              else if _h : flen > (end_ - cur) - 12 then -4
              else if _h : (if _h : png_checked_png_crc_enabled_p_typed flags = true then
                              !(decide (png_checked_png_crc32_typed buf (cur + 4) (4 + flen) =
                                        png_checked_get_be32_typed buf (cur + 8 + flen)))
                            else false) = true then -5
              else flen) = _
      simp only [hhif, ha0, ha1, ha2, ha3, Bool.not_true, Bool.false_eq_true, hfitf, ↓reduceDIte]
      by_cases he : png_checked_png_crc_enabled_p_typed flags = true
      · by_cases hne : png_checked_png_crc32_typed buf (cur + 4) (4 + flen) =
            png_checked_get_be32_typed buf (cur + 8 + flen)
        · simp only [he, hne, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
          split
          · rename_i h; exact absurd rfl h.2
          · rfl
        · simp only [he, hne, decide_false, Bool.not_false, ↓reduceDIte]
          split
          · rfl
          · rename_i h; exact absurd ⟨trivial, hne⟩ h
      · simp only [he, false_and, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    constructor
    · intro he hne; rw [hbase]
      split
      · rfl
      · rename_i h; exact absurd ⟨he, hne⟩ h
    · intro hok; rw [hbase]
      split
      · rename_i h
        rcases hok with hdis | heq
        · rw [hdis] at h; exact absurd h.1 (by decide)
        · exact absurd heq h.2
      · rfl

/-- Universal Theorem 17: post-IHDR chunk scanner rules (`scan-chunks-loop`) and first-chunk
    IHDR placement/length enforcement (`png-validate-into`): missing IEND at EOF (`-4`),
    non-empty IEND or missing IDAT (`-8`), trailing bytes after IEND (`-12` vs `FLAG-ALLOW-TRAILING`),
    non-consecutive IDAT or indexed `ct = 3` without PLTE (`-8`), cumulative `max-idat-bytes`
    DoS cap (`-10`), and first chunk not `IHDR` or `len != 13` (`-6`). -/
theorem png_scan_chunks_iend_idat_and_trailing_rules [AValModel]
    (fuel : Nat) (buf mt : List Int) (cur end_ flags ct bd mc mi ma chunks is_ ib pe rem : Int)
    (ht : Bool)
    (hcur : aIn61 (AVal.int cur) = true) (hend : aIn61 (AVal.int end_) = true)
    (hf : aIn61 (AVal.int flags) = true) (hct : aIn61 (AVal.int ct) = true)
    (hbd : aIn61 (AVal.int bd) = true) (hmc : aIn61 (AVal.int mc) = true)
    (hmi : aIn61 (AVal.int mi) = true) (hma : aIn61 (AVal.int ma) = true)
    (hch : aIn61 (AVal.int chunks) = true) (his : aIn61 (AVal.int is_) = true)
    (hib : aIn61 (AVal.int ib) = true) (hpe : aIn61 (AVal.int pe) = true)
    (hrem : aIn61 (AVal.int rem) = true) :
    (cur ≥ end_ →
      png_checked_scan_chunks_loop (fuel + 1) (AVal.u8vec buf) (AVal.int cur) (AVal.int end_)
        (AVal.int flags) (AVal.int ct) (AVal.int bd) (AVal.int mc) (AVal.int mi) (AVal.int ma)
        (AVal.int chunks) (AVal.int is_) (AVal.int ib) (AVal.int pe) (aBool ht) (AVal.i64vec mt)
        (AVal.int rem) = AVal.i64vec (png_checked_meta_fail_typed mt (-4))) ∧
    (∀ clen : Int, cur < end_ → rem > 0 → end_ - cur ≥ 12 → chunks < mc →
      cur + 7 ≤ 1152921504606846975 → 0 ≤ clen →
      png_checked_check_chunk_frame fuel (AVal.u8vec buf) (AVal.int cur) (AVal.int end_) (AVal.int flags) = AVal.int clen →
      png_checked_get_be32_typed buf (cur + 4) = 1229278788 →
      ((clen ≠ 0 ∨ is_ = 0) →
        png_checked_scan_chunks_loop (fuel + 1) (AVal.u8vec buf) (AVal.int cur) (AVal.int end_)
          (AVal.int flags) (AVal.int ct) (AVal.int bd) (AVal.int mc) (AVal.int mi) (AVal.int ma)
          (AVal.int chunks) (AVal.int is_) (AVal.int ib) (AVal.int pe) (aBool ht) (AVal.i64vec mt)
          (AVal.int rem) = AVal.i64vec (png_checked_meta_fail_typed mt (-8))) ∧
      (clen = 0 → is_ ≠ 0 → png_checked_flag_set_p_typed flags 1 = false → cur + 12 < end_ →
        png_checked_scan_chunks_loop (fuel + 1) (AVal.u8vec buf) (AVal.int cur) (AVal.int end_)
          (AVal.int flags) (AVal.int ct) (AVal.int bd) (AVal.int mc) (AVal.int mi) (AVal.int ma)
          (AVal.int chunks) (AVal.int is_) (AVal.int ib) (AVal.int pe) (aBool ht) (AVal.i64vec mt)
          (AVal.int rem) = AVal.i64vec (png_checked_meta_fail_typed mt (-12))) ∧
      (clen = 0 → is_ ≠ 0 → (png_checked_flag_set_p_typed flags 1 = true ∨ cur + 12 ≥ end_) →
        aIn61 (AVal.int (cur + 12)) = true → aIn61 (AVal.int (chunks + 1)) = true →
        aIn61 (AVal.int (pe + if ht then 1024 else 0)) = true →
        png_checked_scan_chunks_loop (fuel + 1) (AVal.u8vec buf) (AVal.int cur) (AVal.int end_)
          (AVal.int flags) (AVal.int ct) (AVal.int bd) (AVal.int mc) (AVal.int mi) (AVal.int ma)
          (AVal.int chunks) (AVal.int is_) (AVal.int ib) (AVal.int pe) (aBool ht) (AVal.i64vec mt)
          (AVal.int rem) = AVal.i64vec (png_checked_meta_finish_typed mt (cur + 12) (chunks + 1) ib pe ht))) ∧
    (∀ clen : Int, cur < end_ → rem > 0 → end_ - cur ≥ 12 → chunks < mc →
      cur + 7 ≤ 1152921504606846975 → 0 ≤ clen →
      png_checked_check_chunk_frame fuel (AVal.u8vec buf) (AVal.int cur) (AVal.int end_) (AVal.int flags) = AVal.int clen →
      png_checked_get_be32_typed buf (cur + 4) = 1229209940 →
      ((is_ = 2 ∨ (ct = 3 ∧ pe = 0)) →
        png_checked_scan_chunks_loop (fuel + 1) (AVal.u8vec buf) (AVal.int cur) (AVal.int end_)
          (AVal.int flags) (AVal.int ct) (AVal.int bd) (AVal.int mc) (AVal.int mi) (AVal.int ma)
          (AVal.int chunks) (AVal.int is_) (AVal.int ib) (AVal.int pe) (aBool ht) (AVal.i64vec mt)
          (AVal.int rem) = AVal.i64vec (png_checked_meta_fail_typed mt (-8))) ∧
      (is_ ≠ 2 → ¬(ct = 3 ∧ pe = 0) → clen > mi - ib →
        png_checked_scan_chunks_loop (fuel + 1) (AVal.u8vec buf) (AVal.int cur) (AVal.int end_)
          (AVal.int flags) (AVal.int ct) (AVal.int bd) (AVal.int mc) (AVal.int mi) (AVal.int ma)
          (AVal.int chunks) (AVal.int is_) (AVal.int ib) (AVal.int pe) (aBool ht) (AVal.i64vec mt)
          (AVal.int rem) = AVal.i64vec (png_checked_meta_fail_typed mt (-10)))) ∧
    (∀ (pos md mp mdb clen : Int),
      10 ≤ (mt.length : Int) → aIn61 (AVal.int (buf.length : Int)) = true →
      aIn61 (AVal.int pos) = true → aIn61 (AVal.int md) = true →
      aIn61 (AVal.int mp) = true → aIn61 (AVal.int mdb) = true →
      0 ≤ pos → pos ≤ end_ → end_ ≤ (buf.length : Int) → 0 ≤ flags → flags ≤ 31 →
      0 ≤ md → 0 ≤ mp → 0 ≤ mdb → 1 ≤ mc → 0 ≤ mi → 0 ≤ ma →
      pos + 25 ≤ 1152921504606846975 →
      png_checked_png_has_sig_p_typed buf pos end_ = true →
      12 ≤ end_ - (pos + 8) → 0 ≤ clen →
      png_checked_check_chunk_frame fuel (AVal.u8vec buf) (AVal.int (pos + 8)) (AVal.int end_) (AVal.int flags) = AVal.int clen →
      (png_checked_get_be32_typed buf (pos + 12) ≠ 1229472850 ∨ clen ≠ 13) →
      png_checked_png_validate_into fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int end_)
        (AVal.int flags) (AVal.int md) (AVal.int mp) (AVal.int mdb)
        (AVal.int mc) (AVal.int mi) (AVal.int ma) (AVal.i64vec mt) =
        AVal.i64vec (png_checked_meta_fail_typed mt (-6))) := by
  have hcb := bounds_of_in61 hcur
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hge
    unfold png_checked_scan_chunks_loop
    simp only [aIsU8Vec, aIsI64Vec, aGuardTy_true, hcur, hend, hf, hct, hbd, hmc, hmi, hma,
               hch, his, hib, hpe, hrem, aGuard_true]
    apply aGuardTy_i64vec
    simp only [aGe, hge, decide_true, aTruth_aBool, ↓reduceIte]
    exact aval_meta_fail mt (-4) (by decide)
  · intro clen hlt hrp h12 hcm hc7 hc0 hframe htag
    have hc4 : aIn61 (AVal.int (cur + 4)) = true := in61_of_bounds (by omega) (by omega)
    refine ⟨?_, ?_, ?_⟩
    · intro hbad
      unfold png_checked_scan_chunks_loop
      simp only [aIsU8Vec, aIsI64Vec, aGuardTy_true, hcur, hend, hf, hct, hbd, hmc, hmi, hma,
                 hch, his, hib, hpe, hrem, aGuard_true]
      apply aGuardTy_i64vec
      simp only [aGe, aLe, aSub, aLt, aAdd, show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
                 show ¬ (end_ - cur < 12) by omega, show ¬ (chunks ≥ mc) by omega,
                 hframe, show ¬ (clen < 0) by omega, decide_false, aTruth_aBool, Bool.false_eq_true, ↓reduceIte,
                 aval_get_u8 buf (cur + 4) hc4, aval_get_be32 buf (cur + 4) hc4 (by omega), htag,
                 aNumEq, decide_true, aNot, aBool_or_step]
      have h8t : (!decide (clen = 0) || decide (is_ = 0)) = true := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]; exact hbad
      simp only [h8t, ↓reduceIte]; exact aval_meta_fail mt (-8) (by decide)
    · intro hcl0 hisnz hf1 htr
      subst hcl0
      unfold png_checked_scan_chunks_loop
      simp only [aIsU8Vec, aIsI64Vec, aGuardTy_true, hcur, hend, hf, hct, hbd, hmc, hmi, hma,
                 hch, his, hib, hpe, hrem, aGuard_true]
      apply aGuardTy_i64vec
      simp only [aGe, aLe, aSub, aLt, aAdd, show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
                 show ¬ (end_ - cur < 12) by omega, show ¬ (chunks ≥ mc) by omega,
                 hframe, show ¬ ((0 : Int) < 0) by omega, decide_false, aTruth_aBool, Bool.false_eq_true, ↓reduceIte,
                 aval_get_u8 buf (cur + 4) hc4, aval_get_be32 buf (cur + 4) hc4 (by omega), htag,
                 aNumEq, decide_true, aNot, Bool.not_true, hisnz,
                 aval_flag_set flags 1 hf (by decide), hf1, Bool.not_false, Int.add_zero, htr]
      exact aval_meta_fail mt (-12) (by decide)
    · intro hcl0 hisnz hallow hnp61 hnc61 hp9
      subst hcl0
      unfold png_checked_scan_chunks_loop
      simp only [aIsU8Vec, aIsI64Vec, aGuardTy_true, hcur, hend, hf, hct, hbd, hmc, hmi, hma,
                 hch, his, hib, hpe, hrem, aGuard_true]
      apply aGuardTy_i64vec
      simp only [aGe, aLe, aSub, aLt, aAdd, show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
                 show ¬ (end_ - cur < 12) by omega, show ¬ (chunks ≥ mc) by omega,
                 hframe, show ¬ ((0 : Int) < 0) by omega, decide_false, aTruth_aBool, Bool.false_eq_true, ↓reduceIte,
                 aval_get_u8 buf (cur + 4) hc4, aval_get_be32 buf (cur + 4) hc4 (by omega), htag,
                 aNumEq, decide_true, aNot, Bool.not_true, hisnz,
                 aval_flag_set flags 1 hf (by decide), Int.add_zero]
      have hno12 : aTruth (if (!png_checked_flag_set_p_typed flags 1) = true then aBool (decide (cur + 12 < end_)) else AVal.nil) = false := by
        rcases hallow with h1 | h2
        · simp only [h1, Bool.not_true, Bool.false_eq_true, ↓reduceIte, aTruth]
        · cases png_checked_flag_set_p_typed flags 1
          · simp only [Bool.not_false, ↓reduceIte, show ¬ (cur + 12 < end_) by omega, decide_false, aTruth_aBool]
          · simp only [Bool.not_true, Bool.false_eq_true, ↓reduceIte, aTruth]
      rw [hno12]; simp only [Bool.false_eq_true, ↓reduceIte]
      exact aval_meta_finish mt (cur + 12) (chunks + 1) ib pe ht hnp61 hnc61 hib hpe hp9
  · intro clen hlt hrp h12 hcm hc7 hc0 hframe htag
    have hc4 : aIn61 (AVal.int (cur + 4)) = true := in61_of_bounds (by omega) (by omega)
    refine ⟨?_, ?_⟩
    · intro hbad
      unfold png_checked_scan_chunks_loop
      simp only [aIsU8Vec, aIsI64Vec, aGuardTy_true, hcur, hend, hf, hct, hbd, hmc, hmi, hma,
                 hch, his, hib, hpe, hrem, aGuard_true]
      apply aGuardTy_i64vec
      simp only [aGe, aLe, aSub, aLt, aAdd, show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
                 show ¬ (end_ - cur < 12) by omega, show ¬ (chunks ≥ mc) by omega,
                 hframe, show ¬ (clen < 0) by omega, decide_false, aTruth_aBool, Bool.false_eq_true, ↓reduceIte,
                 aval_get_u8 buf (cur + 4) hc4, aval_get_be32 buf (cur + 4) hc4 (by omega), htag,
                 aNumEq, show ¬ ((1229209940 : Int) = 1229278788) by omega, decide_true]
      have h8t : aTruth (if decide (is_ = 2) = true then aBool (decide (is_ = 2))
          else if decide (ct = 3) = true then aBool (decide (pe = 0)) else AVal.nil) = true := by
        rcases hbad with h1 | ⟨h1, h2⟩
        · simp only [h1, decide_true, aTruth_aBool, ↓reduceIte]
        · by_cases h2' : is_ = 2
          · simp only [h2', decide_true, aTruth_aBool, ↓reduceIte]
          · simp only [h2', h1, h2, decide_false, decide_true, aTruth_aBool, Bool.false_eq_true, ↓reduceIte]
      rw [h8t]; simp only [↓reduceIte]; exact aval_meta_fail mt (-8) (by decide)
    · intro hne2 hnot3 hgt
      unfold png_checked_scan_chunks_loop
      simp only [aIsU8Vec, aIsI64Vec, aGuardTy_true, hcur, hend, hf, hct, hbd, hmc, hmi, hma,
                 hch, his, hib, hpe, hrem, aGuard_true]
      apply aGuardTy_i64vec
      simp only [aGe, aLe, aSub, aLt, aAdd, aGt, show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
                 show ¬ (end_ - cur < 12) by omega, show ¬ (chunks ≥ mc) by omega,
                 hframe, show ¬ (clen < 0) by omega, decide_false, aTruth_aBool, Bool.false_eq_true, ↓reduceIte,
                 aval_get_u8 buf (cur + 4) hc4, aval_get_be32 buf (cur + 4) hc4 (by omega), htag,
                 aNumEq, show ¬ ((1229209940 : Int) = 1229278788) by omega, decide_true, hne2]
      have h8f : aTruth (if decide (ct = 3) = true then aBool (decide (pe = 0)) else AVal.nil) = false := by
        by_cases hct3 : ct = 3
        · have hpe0 : pe ≠ 0 := fun h => hnot3 ⟨hct3, h⟩
          simp only [hct3, hpe0, decide_true, decide_false, ↓reduceIte, aTruth_aBool]
        · simp only [hct3, decide_false, Bool.false_eq_true, ↓reduceIte, aTruth]
      rw [h8f]; simp only [Bool.false_eq_true, ↓reduceIte, hgt, decide_true]
      exact aval_meta_fail mt (-10) (by decide)
  · intro pos md mp mdb clen hmt hbuf hp hmd hmp hmdb hp0 hpe he1 hf0 hf1 hmd0 hmp0 hmdb0 hmc1 hmi0 hma0
      hp25 hsig h12 hcl0 hframe hbad6
    have hcb : png_checked_check_bounds_typed (buf.length : Int) pos end_ = true := by
      unfold png_checked_check_bounds_typed
      have : 0 ≤ (buf.length : Int) := Int.natCast_nonneg _
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : png_checked_png_flags_valid_p_typed flags = true := by
      unfold png_checked_png_flags_valid_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hmt_lt_f : aTruth (aLt (aI64VecLen (AVal.i64vec mt)) (AVal.int 10)) = false := by
      simp only [aI64VecLen, aLt, show ¬ ((mt.length : Int) < 10) by omega, decide_false, aTruth_aBool]
    have hcond_f :
        aTruth
          (let __xal_or := aNot (png_checked_check_bounds (aU8VecLen (AVal.u8vec buf)) (AVal.int pos) (AVal.int end_))
           if aTruth __xal_or then __xal_or
           else let __xal_or := aNot (png_checked_png_flags_valid_p (AVal.int flags))
                if aTruth __xal_or then __xal_or
                else let __xal_or := aLt (AVal.int md) (AVal.int 0)
                     if aTruth __xal_or then __xal_or
                     else let __xal_or := aLt (AVal.int mp) (AVal.int 0)
                          if aTruth __xal_or then __xal_or
                          else let __xal_or := aLt (AVal.int mdb) (AVal.int 0)
                               if aTruth __xal_or then __xal_or
                               else let __xal_or := aLt (AVal.int mc) (AVal.int 0)
                                    if aTruth __xal_or then __xal_or
                                    else let __xal_or := aLt (AVal.int mi) (AVal.int 0)
                                         if aTruth __xal_or then __xal_or
                                         else aLt (AVal.int ma) (AVal.int 0)) = false := by
      simp only [aU8VecLen, aval_check_bounds (buf.length : Int) pos end_ hbuf hp hend,
                 aval_flags_valid flags hf, hcb, hfv, aNot, aLt, Bool.not_true,
                 show ¬ (md < 0) by omega, show ¬ (mp < 0) by omega, show ¬ (mdb < 0) by omega,
                 show ¬ (mc < 0) by omega, show ¬ (mi < 0) by omega, show ¬ (ma < 0) by omega,
                 decide_false, aTruth_aBool, Bool.false_eq_true, ↓reduceIte]
    have hsig_f : aTruth (aNot (png_checked_png_has_sig_p (AVal.u8vec buf) (AVal.int pos) (AVal.int end_))) = false := by
      rw [aval_has_sig buf pos end_ hbuf hp hend (by omega), hsig]; rfl
    have hp12 : aIn61 (AVal.int (pos + 8 + 4)) = true := in61_of_bounds (by omega) (by omega)
    unfold png_checked_png_validate_into
    simp only [aIsU8Vec, aIsI64Vec, aGuardTy_true, hp, hend, hf, hmd, hmp, hmdb, hmc, hmi, hma, aGuard_true]
    apply aGuardTy_i64vec
    rw [hmt_lt_f]; simp only [Bool.false_eq_true, ↓reduceIte]
    rw [hcond_f]; simp only [Bool.false_eq_true, ↓reduceIte]
    rw [hsig_f]; simp only [Bool.false_eq_true, ↓reduceIte]
    have h12f : aTruth (aLt (aSub (AVal.int end_) (aAdd (AVal.int pos) (AVal.int 8))) (AVal.int 12)) = false := by
      simp only [aAdd, aSub, aLt, show ¬ (end_ - (pos + 8) < 12) by omega, decide_false, aTruth_aBool]
    have hmcf : aTruth (aLe (AVal.int mc) (AVal.int 0)) = false := by
      simp only [aLe, show ¬ (mc ≤ 0) by omega, decide_false, aTruth_aBool]
    rw [h12f]; simp only [Bool.false_eq_true, ↓reduceIte]
    rw [hmcf]; simp only [Bool.false_eq_true, ↓reduceIte, aAdd, hframe, aLt, show ¬ (clen < 0) by omega,
                          decide_false, aTruth_aBool]
    have htag_eq : png_checked_get_be32 (AVal.u8vec buf) (AVal.int (pos + 8 + 4)) =
        AVal.int (png_checked_get_be32_typed buf (pos + 12)) := by
      rw [aval_get_be32 buf (pos + 8 + 4) hp12 (by omega), show pos + 8 + 4 = pos + 12 by omega]
    rw [htag_eq]
    have h6t : aTruth (let __xal_or := aNot (aNumEq (AVal.int (png_checked_get_be32_typed buf (pos + 12))) (AVal.int 1229472850));
        if aTruth __xal_or then __xal_or else aNot (aNumEq (AVal.int clen) (AVal.int 13))) = true := by
      dsimp only; simp only [aNot, aNumEq, aTruth_aBool, aBool_or_step]
      have hb : (!decide (png_checked_get_be32_typed buf (pos + 12) = 1229472850) || !decide (clen = 13)) = true := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; exact hbad6
      rw [hb]
    rw [h6t]; simp only [↓reduceIte]; exact aval_meta_fail mt (-6) (by decide)

set_option maxRecDepth 4096 in
/-- Concrete Witness Theorem 18: minimal 1x1 RGBA8 encoder writes all 73 bytes cleanly over a
    `0xAA`-filled (`170`) buffer (including every `0x00`/`0xFF` byte, exact PNG signature, IHDR,
    IDAT zlib/DEFLATE/pixel/Adler-32, IEND, and IEEE CRC-32 values) and preserves `0xAA` prefix
    canary bytes when encoding at non-zero `dst_off = 7`. -/
theorem png_encode_1x1_rgba_roundtrip_and_0xAA_hygiene :
    let enc := png_checked_png_encode_1x1_rgba_into_typed 255 128 64 200 (List.replicate 73 170) 0
    let enc_off := png_checked_png_encode_1x1_rgba_into_typed 255 128 64 200 (List.replicate 80 170) 7
    enc.length = 73 ∧
    png_checked_png_has_sig_p_typed enc 0 73 = true ∧
    png_checked_get_be32_typed enc 8 = 13 ∧
    png_checked_get_be32_typed enc 12 = 1229472850 ∧
    png_checked_get_be32_typed enc 16 = 1 ∧
    png_checked_get_be32_typed enc 20 = 1 ∧
    png_checked_get_u8_typed enc 24 = 8 ∧
    png_checked_get_u8_typed enc 25 = 6 ∧
    png_checked_get_u8_typed enc 26 = 0 ∧
    png_checked_get_u8_typed enc 27 = 0 ∧
    png_checked_get_u8_typed enc 28 = 0 ∧
    png_checked_get_be32_typed enc 29 = 521520265 ∧
    png_checked_get_be32_typed enc 33 = 16 ∧
    png_checked_get_be32_typed enc 37 = 1229209940 ∧
    png_checked_get_u8_typed enc 41 = 120 ∧
    png_checked_get_u8_typed enc 42 = 1 ∧
    png_checked_get_u8_typed enc 45 = 0 ∧
    png_checked_get_u8_typed enc 46 = 250 ∧
    png_checked_get_u8_typed enc 47 = 255 ∧
    png_checked_get_u8_typed enc 48 = 0 ∧
    png_checked_get_u8_typed enc 49 = 255 ∧
    png_checked_get_u8_typed enc 50 = 128 ∧
    png_checked_get_u8_typed enc 51 = 64 ∧
    png_checked_get_u8_typed enc 52 = 200 ∧
    png_checked_get_be32_typed enc 53 = 113836680 ∧
    png_checked_get_be32_typed enc 57 = 127187364 ∧
    png_checked_get_be32_typed enc 61 = 0 ∧
    png_checked_get_be32_typed enc 65 = 1229278788 ∧
    png_checked_get_be32_typed enc 69 = 2923585666 ∧
    png_checked_get_u8_typed enc_off 0 = 170 ∧
    png_checked_get_u8_typed enc_off 6 = 170 ∧
    png_checked_png_has_sig_p_typed enc_off 7 80 = true := by
  have hihdr : png_checked_crc32_ihdr_1x1_rgba_typed = 521520265 := by
    unfold png_checked_crc32_ihdr_1x1_rgba_typed png_checked_crc32_be32_typed
    simp only [show aFxAndInt (aFxShrInt 1229472850 24) 255 = 73 by decide,
               show aFxAndInt (aFxShrInt 1229472850 16) 255 = 72 by decide,
               show aFxAndInt (aFxShrInt 1229472850 8) 255 = 68 by decide,
               show aFxAndInt 1229472850 255 = 82 by decide,
               show aFxAndInt (aFxShrInt 1 24) 255 = 0 by decide,
               show aFxAndInt (aFxShrInt 1 16) 255 = 0 by decide,
               show aFxAndInt (aFxShrInt 1 8) 255 = 0 by decide,
               show aFxAndInt 1 255 = 1 by decide]
    rw [show png_checked_crc32_step_byte_typed 4294967295 73 = 587065670 by decide,
        show png_checked_crc32_step_byte_typed 587065670 72 = 3885682926 by decide,
        show png_checked_crc32_step_byte_typed 3885682926 68 = 920965158 by decide,
        show png_checked_crc32_step_byte_typed 920965158 82 = 1465799157 by decide,
        show png_checked_crc32_step_byte_typed 1465799157 0 = 3447740610 by decide,
        show png_checked_crc32_step_byte_typed 3447740610 0 = 1973887940 by decide,
        show png_checked_crc32_step_byte_typed 1973887940 0 = 2625413514 by decide,
        show png_checked_crc32_step_byte_typed 2625413514 1 = 2062951945 by decide,
        show png_checked_crc32_step_byte_typed 2062951945 0 = 2040942210 by decide,
        show png_checked_crc32_step_byte_typed 2040942210 0 = 63915074 by decide,
        show png_checked_crc32_step_byte_typed 63915074 0 = 2563895288 by decide,
        show png_checked_crc32_step_byte_typed 2563895288 1 = 3304692567 by decide,
        show png_checked_crc32_step_byte_typed 3304692567 8 = 4212176382 by decide,
        show png_checked_crc32_step_byte_typed 4212176382 6 = 3013438107 by decide,
        show png_checked_crc32_step_byte_typed 3013438107 0 = 1735317414 by decide,
        show png_checked_crc32_step_byte_typed 1735317414 0 = 1070753802 by decide,
        show png_checked_crc32_step_byte_typed 1070753802 0 = 3773447030 by decide]
    decide
  have hidat : png_checked_crc32_idat_1x1_rgba_typed 255 128 64 200 113836680 = 127187364 := by
    unfold png_checked_crc32_idat_1x1_rgba_typed png_checked_crc32_be32_typed
    simp only [show aFxAndInt (aFxShrInt 1229209940 24) 255 = 73 by decide,
               show aFxAndInt (aFxShrInt 1229209940 16) 255 = 68 by decide,
               show aFxAndInt (aFxShrInt 1229209940 8) 255 = 65 by decide,
               show aFxAndInt 1229209940 255 = 84 by decide,
               show aFxAndInt (aFxShrInt 113836680 24) 255 = 6 by decide,
               show aFxAndInt (aFxShrInt 113836680 16) 255 = 201 by decide,
               show aFxAndInt (aFxShrInt 113836680 8) 255 = 2 by decide,
               show aFxAndInt 113836680 255 = 136 by decide]
    rw [show png_checked_crc32_step_byte_typed 4294967295 73 = 587065670 by decide,
        show png_checked_crc32_step_byte_typed 587065670 68 = 3995901125 by decide,
        show png_checked_crc32_step_byte_typed 3995901125 65 = 3929762725 by decide,
        show png_checked_crc32_step_byte_typed 3929762725 84 = 3394304481 by decide,
        show png_checked_crc32_step_byte_typed 3394304481 120 = 2300148505 by decide,
        show png_checked_crc32_step_byte_typed 2300148505 1 = 333807917 by decide,
        show png_checked_crc32_step_byte_typed 333807917 1 = 852199778 by decide,
        show png_checked_crc32_step_byte_typed 852199778 5 = 3554951026 by decide,
        show png_checked_crc32_step_byte_typed 3554951026 0 = 3201889327 by decide,
        show png_checked_crc32_step_byte_typed 3201889327 250 = 4127719087 by decide,
        show png_checked_crc32_step_byte_typed 4127719087 255 = 1805473290 by decide,
        show png_checked_crc32_step_byte_typed 1805473290 0 = 3770577992 by decide,
        show png_checked_crc32_step_byte_typed 3770577992 255 = 1441110107 by decide,
        show png_checked_crc32_step_byte_typed 1441110107 128 = 290778820 by decide,
        show png_checked_crc32_step_byte_typed 290778820 64 = 3938718679 by decide,
        show png_checked_crc32_step_byte_typed 3938718679 200 = 2380450278 by decide,
        show png_checked_crc32_step_byte_typed 2380450278 6 = 2693202097 by decide,
        show png_checked_crc32_step_byte_typed 2693202097 201 = 1585348110 by decide,
        show png_checked_crc32_step_byte_typed 1585348110 2 = 166212181 by decide,
        show png_checked_crc32_step_byte_typed 166212181 136 = 4167779931 by decide]
    decide
  have hiend : png_checked_crc32_iend_typed = 2923585666 :=
    (png_crc32_and_frame_mismatch_exact [] 0 0 0 0 0).2.2.2.2.1
  have hd0 : png_checked_write_sig_and_ihdr_typed (List.replicate 73 170) 0 =
      [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1,
       8, 6, 0, 0, 0, 31, 21, 196, 137] ++ List.replicate 40 170 := by
    unfold png_checked_write_sig_and_ihdr_typed; rw [hihdr]; rfl
  have henc : png_checked_png_encode_1x1_rgba_into_typed 255 128 64 200 (List.replicate 73 170) 0 =
      [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1,
       8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 16, 73, 68, 65, 84, 120, 1, 1, 5, 0, 250, 255,
       0, 255, 128, 64, 200, 6, 201, 2, 136, 7, 148, 185, 164, 0, 0, 0, 0, 73, 69, 78, 68,
       174, 66, 96, 130] := by
    unfold png_checked_png_encode_1x1_rgba_into_typed
    simp only [show png_checked_png_encode_1x1_rgba_check_typed 255 128 64 200
                 (aU8VecLenTyped (List.replicate 73 170)) 0 = 73 by decide,
               show ¬ ((73 : Int) < 0) by omega, ↓reduceDIte, hd0]
    unfold png_checked_write_idat_and_iend_typed
    simp only [hiend, show 1 + 255 + 128 + 64 + 200 = (648 : Int) by decide,
               show 5 + 4 * 255 + 3 * 128 + 2 * 64 + 200 = (1737 : Int) by decide,
               show 1737 * 65536 + 648 = (113836680 : Int) by decide, hidat]
    rfl
  have hd0_off : png_checked_write_sig_and_ihdr_typed (List.replicate 80 170) 7 =
      List.replicate 7 170 ++ [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82,
       0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137] ++ List.replicate 40 170 := by
    unfold png_checked_write_sig_and_ihdr_typed; rw [hihdr]; rfl
  have henc_off : png_checked_png_encode_1x1_rgba_into_typed 255 128 64 200 (List.replicate 80 170) 7 =
      List.replicate 7 170 ++ [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82,
       0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 16, 73, 68, 65, 84,
       120, 1, 1, 5, 0, 250, 255, 0, 255, 128, 64, 200, 6, 201, 2, 136, 7, 148, 185, 164,
       0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130] := by
    unfold png_checked_png_encode_1x1_rgba_into_typed
    simp only [show png_checked_png_encode_1x1_rgba_check_typed 255 128 64 200
                 (aU8VecLenTyped (List.replicate 80 170)) 7 = 73 by decide,
               show ¬ ((73 : Int) < 0) by omega, ↓reduceDIte, hd0_off]
    unfold png_checked_write_idat_and_iend_typed
    simp only [hiend, show 1 + 255 + 128 + 64 + 200 = (648 : Int) by decide,
               show 5 + 4 * 255 + 3 * 128 + 2 * 64 + 200 = (1737 : Int) by decide,
               show 1737 * 65536 + 648 = (113836680 : Int) by decide, hidat]
    rfl
  dsimp only; rw [henc, henc_off]; decide

end PngCheckedProof
