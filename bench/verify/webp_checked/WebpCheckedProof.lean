-- @alien-proof: extracted
/-
  WebpCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero custom axioms,
  pure typed extraction) formal proofs for `lib/webp_checked.aln` (RFC 9649 WebP
  RIFF/VP8/VP8L/VP8X/ANIM/ANMF/ALPH Anti-CVE Checked Validator and Canonical 1x1 VP8L
  RGBA Encoder), extracted mechanically into `WebpCheckedExtracted.lean` (39/39 typed roots).
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import WebpCheckedExtracted

namespace WebpCheckedProof
open AlienPrelude WebpCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Private Vector, Arithmetic & Bitwise Helpers (Pure Typed Extraction) -/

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
    aI64VecLenTyped (webp_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold webp_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (webp_checked_put_i64_typed mt i v) i = v := by
  unfold webp_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (webp_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold webp_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem get_i64_in_bounds (mt : List Int) (i : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    webp_checked_get_i64_typed mt i = aI64VecRefTyped mt i := by
  unfold webp_checked_get_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem meta_rc_in_bounds (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    webp_checked_webp_meta_rc_typed mt = aI64VecRefTyped mt 0 := by
  unfold webp_checked_webp_meta_rc_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  exact get_i64_in_bounds mt 0 (by omega) (by omega)

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (webp_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold webp_checked_meta_write_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_fail_len (mt : List Int) (e : Int) :
    aI64VecLenTyped (webp_checked_meta_fail_typed mt e) = aI64VecLenTyped mt := by
  unfold webp_checked_meta_fail_typed
  exact meta_write_len mt _ _ _ _ _ _ _ _ _ _

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (webp_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold webp_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_write_rc (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    webp_checked_webp_meta_rc_typed
      (webp_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 := by
  rw [meta_rc_in_bounds _ (by rw [meta_write_len]; omega)]
  exact meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)

private theorem meta_fail_rc_typed (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) = e := by
  unfold webp_checked_meta_fail_typed
  exact meta_write_rc mt hm _ _ _ _ _ _ _ _ _ _

private theorem meta_fail_ref_tail (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (j : Int) (hj1 : 1 ≤ j) (hj10 : j < 10) :
    aI64VecRefTyped (webp_checked_meta_fail_typed mt e) j = -1 := by
  unfold webp_checked_meta_fail_typed
  rw [meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) j (by omega) hj10]
  have hcases : j = 9 ∨ j = 8 ∨ j = 7 ∨ j = 6 ∨ j = 5 ∨ j = 4 ∨ j = 3 ∨ j = 2 ∨ j = 1 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> rfl

private theorem clear_short_meta_loop_len (mt : List Int) (i rem : Int) (hrem : rem ≥ 0) :
    aI64VecLenTyped (webp_checked_clear_short_meta_loop_typed mt i rem hrem) = aI64VecLenTyped mt := by
  fun_induction webp_checked_clear_short_meta_loop_typed mt i rem hrem
  · rfl
  · rfl
  · rename_i ih
    rw [ih, put_i64_len]

private theorem clear_short_meta_loop_ref (mt : List Int) (i rem : Int) (hrem : rem ≥ 0) (j : Int)
    (hi0 : 0 ≤ i) (hj0 : i ≤ j) (hj1 : j < i + rem) (hjn : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (webp_checked_clear_short_meta_loop_typed mt i rem hrem) j = -1 := by
  fun_induction webp_checked_clear_short_meta_loop_typed mt i rem hrem generalizing j
  · omega
  · omega
  · rename_i mt1 i1 rem1 hrem1 _ _ ih
    by_cases hjeq : j = i1
    · subst hjeq
      have hne_loop : ∀ (m : List Int) (i2 r2 : Int) (hr2 : r2 ≥ 0) (k : Int),
          0 ≤ k → k < i2 →
          aI64VecRefTyped (webp_checked_clear_short_meta_loop_typed m i2 r2 hr2) k =
            aI64VecRefTyped m k := by
        intro m i2 r2 hr2
        fun_induction webp_checked_clear_short_meta_loop_typed m i2 r2 hr2
        · intro k _ _; rfl
        · intro k _ _; rfl
        · rename_i m3 i3 r3 hr3 _ _ ih3
          intro k hk0 hklt
          rw [ih3 k hk0 (by omega), put_i64_ref_ne _ _ _ _ hk0 (by omega)]
      rw [hne_loop _ _ _ _ j (by omega) (by omega)]
      exact put_i64_ref_same mt1 j (-1) (by omega) (by omega)
    · exact ih j (by omega) (by omega) (by omega) (by rw [put_i64_len]; omega)

private theorem clear_short_meta_len (mt : List Int) :
    aI64VecLenTyped (webp_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt := by
  unfold webp_checked_clear_short_meta_typed; dsimp only; split
  · rfl
  · exact clear_short_meta_loop_len mt 0 (aI64VecLenTyped mt) (by omega)

private theorem clear_short_meta_ref (mt : List Int) (j : Int)
    (hj0 : 0 ≤ j) (hj1 : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (webp_checked_clear_short_meta_typed mt) j = -1 := by
  unfold webp_checked_clear_short_meta_typed; dsimp only
  simp only [show ¬ (aI64VecLenTyped mt ≤ 0) by omega, ↓reduceDIte]
  exact clear_short_meta_loop_ref mt 0 (aI64VecLenTyped mt) (by omega) j (by omega) hj0 (by omega) hj1

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem put_u8_len (xs : List Int) (i v : Int) :
    aU8VecLenTyped (webp_checked_put_u8_typed xs i v) = aU8VecLenTyped xs := by
  unfold webp_checked_put_u8_typed; split
  · exact u8Len_set xs i v
  · rfl

private theorem put_le32_len (xs : List Int) (p v : Int) :
    aU8VecLenTyped (webp_checked_put_le32_typed xs p v) = aU8VecLenTyped xs := by
  unfold webp_checked_put_le32_typed; repeat rw [put_u8_len]

private theorem get_u8_put_u8_same (xs : List Int) (i v : Int)
    (hi0 : 0 ≤ i) (hi1 : i < aU8VecLenTyped xs) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    webp_checked_get_u8_typed (webp_checked_put_u8_typed xs i v) i = v := by
  unfold webp_checked_get_u8_typed webp_checked_put_u8_typed
  have hcond : ((((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) &&
                 (decide (v ≥ 0))) && (decide (v ≤ 255))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hcond, ↓reduceDIte]
  rw [u8Len_set]
  have hcond2 : ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hcond2, ↓reduceDIte]
  rw [show aU8VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aU8VecRefTyped aU8VecSetTyped aU8Wrap
  have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]
  omega

private theorem get_u8_put_u8_ne (xs : List Int) (i j v : Int) (hne : j ≠ i) :
    webp_checked_get_u8_typed (webp_checked_put_u8_typed xs i v) j = webp_checked_get_u8_typed xs j := by
  unfold webp_checked_put_u8_typed
  split
  · rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    unfold webp_checked_get_u8_typed
    rw [u8Len_set]
    split
    · rename_i hj
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hj
      unfold aU8VecRefTyped aU8VecSetTyped
      simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
                 List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]
    · rfl
  · rfl

private theorem get_u8_put_le32_ne (xs : List Int) (p j v : Int)
    (h0 : j ≠ p) (h1 : j ≠ p + 1) (h2 : j ≠ p + 2) (h3 : j ≠ p + 3) :
    webp_checked_get_u8_typed (webp_checked_put_le32_typed xs p v) j = webp_checked_get_u8_typed xs j := by
  unfold webp_checked_put_le32_typed
  rw [get_u8_put_u8_ne _ _ _ _ h3, get_u8_put_u8_ne _ _ _ _ h2,
      get_u8_put_u8_ne _ _ _ _ h1, get_u8_put_u8_ne _ _ _ _ h0]

private theorem get_le32_put_le32_ne (xs : List Int) (p q v : Int) (hdisj : q + 3 < p ∨ p + 3 < q) :
    webp_checked_get_le32_typed (webp_checked_put_le32_typed xs p v) q =
      webp_checked_get_le32_typed xs q := by
  unfold webp_checked_get_le32_typed
  rw [get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega),
      get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega),
      get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega),
      get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega)]

private theorem get_le32_put_u8_ne (xs : List Int) (i q v : Int) (hdisj : i < q ∨ q + 3 < i) :
    webp_checked_get_le32_typed (webp_checked_put_u8_typed xs i v) q =
      webp_checked_get_le32_typed xs q := by
  unfold webp_checked_get_le32_typed
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_u8_nonneg_le255 (xs : List Int) (i : Int) :
    0 ≤ webp_checked_get_u8_typed xs i ∧ webp_checked_get_u8_typed xs i ≤ 255 := by
  unfold webp_checked_get_u8_typed
  split
  · unfold aU8VecRefTyped aU8Wrap; dsimp only; split <;> omega
  · omega

private theorem get_le24_nonneg (xs : List Int) (p : Int) :
    0 ≤ webp_checked_get_le24_typed xs p := by
  unfold webp_checked_get_le24_typed
  have h0 := get_u8_nonneg_le255 xs p
  have h1 := get_u8_nonneg_le255 xs (p + 1)
  have h2 := get_u8_nonneg_le255 xs (p + 2)
  omega

private theorem div_pos_exact (num den : Int) (hden : 0 < den) :
    webp_checked_div_pos_typed num den = num.fdiv den := by
  unfold webp_checked_div_pos_typed
  simp only [show ¬ (den ≤ 0) by omega, ↓reduceDIte]

private theorem div_pos_nonpos (num den : Int) (hden : den ≤ 0) :
    webp_checked_div_pos_typed num den = 0 := by
  unfold webp_checked_div_pos_typed
  simp only [hden, ↓reduceDIte]

private theorem div_pos_mul_le_iff (a b cap : Int) (ha : 0 < a) (hb : 0 ≤ b) (hcap : 0 ≤ cap) :
    b ≤ webp_checked_div_pos_typed cap a ↔ a * b ≤ cap := by
  rw [div_pos_exact cap a ha, Int.fdiv_eq_ediv_of_nonneg cap (by omega)]
  constructor
  · intro h
    have hmul : a * b ≤ a * (cap / a) := Int.mul_le_mul_of_nonneg_left h (by omega)
    have hdiv : a * (cap / a) ≤ cap := by
      have hmod := Int.emod_nonneg cap (by omega : a ≠ 0)
      have heq := Int.mul_ediv_add_emod cap a
      omega
    omega
  · intro h
    have hlt : ¬ (cap / a < b) := by
      intro hlt
      have h1 : cap / a + 1 ≤ b := by omega
      have h2 : a * (cap / a + 1) ≤ a * b := Int.mul_le_mul_of_nonneg_left h1 (by omega)
      have h3 : cap < a * (cap / a + 1) := by
        have hmod := Int.emod_lt_of_pos cap ha
        have heq := Int.mul_ediv_add_emod cap a
        have hdist : a * (cap / a + 1) = a * (cap / a) + a := by rw [Int.mul_add, Int.mul_one]
        omega
      omega
    omega

/-! ## Section 2: Universal Theorems (1..19) -/

/-- Universal Theorem 1: exactness of `webp-flags-valid?`, `check-bounds`, and `flag-set?`. -/
theorem webp_flags_and_bounds_exact_universal (n pos end_ flags : Int) :
    (webp_checked_webp_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 31) ∧
    (webp_checked_check_bounds_typed n pos end_ = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ n) ∧
    (webp_checked_flag_set_p_typed 0 1 = false ∧
     webp_checked_flag_set_p_typed 1 1 = true ∧
     webp_checked_flag_set_p_typed 2 2 = true ∧
     webp_checked_flag_set_p_typed 4 4 = true ∧
     webp_checked_flag_set_p_typed 8 8 = true ∧
     webp_checked_flag_set_p_typed 16 16 = true ∧
     webp_checked_flag_set_p_typed flags 32 = false) := by
  refine ⟨?_, ?_, ?_⟩
  · unfold webp_checked_webp_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
  · unfold webp_checked_check_bounds_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
    constructor <;> intro h <;> omega
  · refine ⟨by decide, by decide, by decide, by decide, by decide, by decide, ?_⟩
    unfold webp_checked_flag_set_p_typed
    simp only [show ¬ ((32 : Int) = 1) by omega, show ¬ ((32 : Int) = 2) by omega,
               show ¬ ((32 : Int) = 4) by omega, show ¬ ((32 : Int) = 8) by omega,
               show ¬ ((32 : Int) = 16) by omega, ↓reduceDIte]

/-- Universal Theorem 2: `webp-meta-new` has length 10 initialized to `-1`, `webp-meta-rc`
    enforces the 10-slot threshold, undersized `0..9`-slot `meta` buffers have every available
    slot cleared to `-1` by `clear-short-meta` and `webp-validate-into`, and 10-slot reuse
    with `meta-fail` overwrites `meta[0]` with `err` and clears all stale slots `meta[1..9]` to `-1`. -/
theorem webp_meta_undersized_and_reuse_hygiene_universal
    (buf mt : List Int) (pos end_ flags md mp mf mtp mc err : Int) :
    aI64VecLenTyped webp_checked_webp_meta_new_typed = 10 ∧
    (∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped webp_checked_webp_meta_new_typed j = -1) ∧
    (aI64VecLenTyped mt < 10 → webp_checked_webp_meta_rc_typed mt = -1) ∧
    (aI64VecLenTyped mt < 10 →
      let res := webp_checked_webp_validate_into_typed buf pos end_ flags md mp mf mtp mc mt
      aI64VecLenTyped res = aI64VecLenTyped mt ∧
      (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped mt → aI64VecRefTyped res j = -1) ∧
      webp_checked_webp_meta_rc_typed res = -1) ∧
    (10 ≤ aI64VecLenTyped mt →
      let failed := webp_checked_meta_fail_typed mt err
      aI64VecLenTyped failed = aI64VecLenTyped mt ∧
      webp_checked_webp_meta_rc_typed failed = err ∧
      (∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped failed j = -1)) := by
  refine ⟨by decide, ?_, ?_, ?_, ?_⟩
  · intro j hj0 hj10
    have hcases : j = 9 ∨ j = 8 ∨ j = 7 ∨ j = 6 ∨ j = 5 ∨ j = 4 ∨ j = 3 ∨ j = 2 ∨ j = 1 ∨ j = 0 := by omega
    rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  · intro hlt
    unfold webp_checked_webp_meta_rc_typed
    simp only [hlt, ↓reduceDIte]
  · intro hlt
    dsimp only
    unfold webp_checked_webp_validate_into_typed
    simp only [hlt, ↓reduceDIte]
    refine ⟨clear_short_meta_len mt, fun j hj0 hj1 => clear_short_meta_ref mt j hj0 hj1, ?_⟩
    unfold webp_checked_webp_meta_rc_typed
    rw [clear_short_meta_len]
    simp only [hlt, ↓reduceDIte]
  · intro hge
    dsimp only
    refine And.intro (meta_fail_len mt err) (And.intro (meta_fail_rc_typed mt err hge) (fun j hj1 hj10 => ?_))
    unfold webp_checked_meta_fail_typed
    rw [meta_write_ref mt hge err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) j (by omega) hj10]
    have hcases : j = 9 \/ j = 8 \/ j = 7 \/ j = 6 \/ j = 5 \/ j = 4 \/ j = 3 \/ j = 2 \/ j = 1 := by omega
    rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> rfl

/-- Universal Theorem 3: exact `-1` rejection for invalid args/bounds/flags/caps, exact `-2`
    rejection for missing `"RIFF"`/`"WEBP"` magic, `< 20` B truncation, `riff_size < 12`,
    `riff_size > 4294967286` (`2^32 - 10` per RFC 9649 s2.1), or `riff_size > avail - 8`, and
    `-10` rejection when `max_chunks < 1`. -/
theorem webp_validate_bad_args_and_magic_universal
    (buf mt : List Int) (pos end_ flags md mp mf mtp mc : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    (webp_checked_webp_has_magic_p_typed buf pos end_ = true ↔
      0 ≤ aU8VecLenTyped buf ∧ 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf ∧
      20 ≤ end_ - pos ∧
      webp_checked_get_le32_typed buf pos = 1179011410 ∧
      webp_checked_get_le32_typed buf (pos + 8) = 1346520407 ∧
      12 ≤ webp_checked_get_le32_typed buf (pos + 4) ∧
      webp_checked_get_le32_typed buf (pos + 4) ≤ 4294967286 ∧
      webp_checked_get_le32_typed buf (pos + 4) ≤ (end_ - pos) - 8) ∧
    ((¬ (0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf) ∨
      flags < 0 ∨ flags > 31 ∨ md < 0 ∨ mp < 0 ∨ mf < 0 ∨ mtp < 0 ∨ mc < 0) →
      webp_checked_webp_meta_rc_typed
        (webp_checked_webp_validate_into_typed buf pos end_ flags md mp mf mtp mc mt) = -1) ∧
    ((0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf ∧
      0 ≤ flags ∧ flags ≤ 31 ∧ 0 ≤ md ∧ 0 ≤ mp ∧ 0 ≤ mf ∧ 0 ≤ mtp ∧ 0 ≤ mc ∧
      webp_checked_webp_has_magic_p_typed buf pos end_ = false) →
      webp_checked_webp_meta_rc_typed
        (webp_checked_webp_validate_into_typed buf pos end_ flags md mp mf mtp mc mt) = -2) ∧
    ((0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf ∧
      0 ≤ flags ∧ flags ≤ 31 ∧ 0 ≤ md ∧ 0 ≤ mp ∧ 0 ≤ mf ∧ 0 ≤ mtp ∧ mc = 0 ∧
      webp_checked_webp_has_magic_p_typed buf pos end_ = true) →
      webp_checked_webp_meta_rc_typed
        (webp_checked_webp_validate_into_typed buf pos end_ flags md mp mf mtp mc mt) = -10) := by
  have hlen_nonneg : 0 ≤ aU8VecLenTyped buf := by
    unfold aU8VecLenTyped; exact Int.natCast_nonneg buf.length
  refine ⟨?_, ?_, ?_, ?_⟩
  · unfold webp_checked_webp_has_magic_p_typed webp_checked_check_bounds_typed
    by_cases hcb : (((((decide (aU8VecLenTyped buf ≥ 0)) && (decide (pos ≥ 0))) &&
                     (decide (pos ≤ end_))) && (decide (end_ ≤ aU8VecLenTyped buf))) = true)
    · have hcb' : 0 ≤ aU8VecLenTyped buf ∧ 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf := by
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hcb; omega
      simp only [hcb, Bool.not_true, Bool.false_or]
      by_cases h20 : end_ - pos < 20
      · simp only [h20, decide_true, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega
      · simp only [h20, decide_false, Bool.false_eq_true, ↓reduceDIte]
        constructor
        · intro h
          split at h
          · split at h
            · split at h
              · split at h
                · simp only [decide_eq_true_eq] at h; omega
                · cases h
              · cases h
            · cases h
          · cases h
        · intro h
          simp only [h.2.2.2.2.2.1, h.2.2.2.2.2.2.1,
                     show webp_checked_get_le32_typed buf (pos + 4) ≥ 12 by omega,
                     show webp_checked_get_le32_typed buf (pos + 4) ≤ 4294967286 by omega,
                     ↓reduceDIte, decide_eq_true_eq]; omega
    · simp only [Bool.not_eq_true] at hcb
      have hcb' : ¬ (0 ≤ aU8VecLenTyped buf ∧ 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf) := by
        intro h; apply Bool.false_ne_true; rw [← hcb]
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [hcb, Bool.not_false, Bool.true_or, ↓reduceDIte, Bool.false_eq_true, false_iff]
      intro h; exact hcb' ⟨h.1, h.2.1, h.2.2.1, h.2.2.2.1⟩
  · intro hbad
    unfold webp_checked_webp_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
    have hcond : (if _h : (!webp_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
      else if _h : (!webp_checked_webp_flags_valid_p_typed flags) = true then true
      else if _h : md < 0 then true
      else if _h : mp < 0 then true
      else if _h : mf < 0 then true
      else if _h : mtp < 0 then true
      else decide (mc < 0)) = true := by
      unfold webp_checked_check_bounds_typed webp_checked_webp_flags_valid_p_typed
      rcases hbad with hcb | hfl | hfl | hmd | hmp | hmf | hmtp | hmc
      · have : (((((decide (aU8VecLenTyped buf ≥ 0)) && (decide (pos ≥ 0))) &&
                   (decide (pos ≤ end_))) && (decide (end_ ≤ aU8VecLenTyped buf))) = false) := by
          cases h : (((((decide (aU8VecLenTyped buf ≥ 0)) && (decide (pos ≥ 0))) &&
                       (decide (pos ≤ end_))) && (decide (end_ ≤ aU8VecLenTyped buf))))
          · rfl
          · simp only [Bool.and_eq_true, decide_eq_true_eq] at h; omega
        simp only [this, Bool.not_false, ↓reduceDIte]
      · split; · rfl
        have : ((decide (flags ≥ 0)) && (decide (flags ≤ 31))) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [this, Bool.not_false, ↓reduceDIte]
      · split; · rfl
        have : ((decide (flags ≥ 0)) && (decide (flags ≤ 31))) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [this, Bool.not_false, ↓reduceDIte]
      · split; · rfl
        split; · rfl
        simp only [hmd, ↓reduceDIte]
      · split; · rfl
        split; · rfl
        split; · rfl
        simp only [hmp, ↓reduceDIte]
      · split; · rfl
        split; · rfl
        split; · rfl
        split; · rfl
        simp only [hmf, ↓reduceDIte]
      · split; · rfl
        split; · rfl
        split; · rfl
        split; · rfl
        split; · rfl
        simp only [hmtp, ↓reduceDIte]
      · split; · rfl
        split; · rfl
        split; · rfl
        split; · rfl
        split; · rfl
        split; · rfl
        simp only [decide_eq_true_eq]; omega
    simp only [hcond, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-1) hmt]
  · intro ⟨h0, h1, h2, hf0, hf1, hmd, hmp, hmf, hmtp, hmc, hnomag⟩
    unfold webp_checked_webp_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
    have hcb : webp_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
      unfold webp_checked_check_bounds_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : webp_checked_webp_flags_valid_p_typed flags = true := by
      unfold webp_checked_webp_flags_valid_p_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [hcb, hfv, Bool.not_true, Bool.false_eq_true,
               show ¬ (md < 0) by omega, show ¬ (mp < 0) by omega, show ¬ (mf < 0) by omega,
               show ¬ (mtp < 0) by omega, show decide (mc < 0) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               hnomag, Bool.not_false, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-2) hmt]
  · intro ⟨h0, h1, h2, hf0, hf1, hmd, hmp, hmf, hmtp, hmc, hmag⟩
    unfold webp_checked_webp_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
    have hcb : webp_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
      unfold webp_checked_check_bounds_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : webp_checked_webp_flags_valid_p_typed flags = true := by
      unfold webp_checked_webp_flags_valid_p_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [hcb, hfv, Bool.not_true, Bool.false_eq_true,
               show ¬ (md < 0) by omega, show ¬ (mp < 0) by omega, show ¬ (mf < 0) by omega,
               show ¬ (mtp < 0) by omega, show decide (mc < 0) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               hmag, show mc < 1 by omega, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-10) hmt]

/-- Universal Theorem 4: chunk header framing (`step-chunk-next`), oversized `chunk_size`,
    odd-size 1-byte pad alignment, `FLAG-STRICT-PAD` non-zero pad byte rejection, and unknown
    FourCC rejection under `FLAG-FORBID-UNKNOWN` (`-3`). -/
theorem webp_chunk_framing_pad_and_unknown_universal
    (buf mt : List Int) (cur limit flags sz : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    ((sz < 0 ∨ sz > (limit - cur) - 8) →
      webp_checked_step_chunk_next_typed buf cur limit flags sz = -3) ∧
    ((0 ≤ sz ∧ sz ≤ (limit - cur) - 8 ∧ Int.fmod sz 2 = 0) →
      webp_checked_step_chunk_next_typed buf cur limit flags sz = (cur + 8) + sz) ∧
    ((0 ≤ sz ∧ sz = (limit - cur) - 8 ∧ Int.fmod sz 2 = 1) →
      webp_checked_step_chunk_next_typed buf cur limit flags sz = -3) ∧
    ((0 ≤ sz ∧ sz + 1 ≤ (limit - cur) - 8 ∧ Int.fmod sz 2 = 1 ∧
      webp_checked_flag_set_p_typed flags 2 = true ∧
      webp_checked_get_u8_typed buf ((cur + 8) + sz) ≠ 0) →
      webp_checked_step_chunk_next_typed buf cur limit flags sz = -3) ∧
    ((0 ≤ sz ∧ sz + 1 ≤ (limit - cur) - 8 ∧ Int.fmod sz 2 = 1 ∧
      (webp_checked_flag_set_p_typed flags 2 = false ∨
       webp_checked_get_u8_typed buf ((cur + 8) + sz) = 0)) →
      webp_checked_step_chunk_next_typed buf cur limit flags sz = ((cur + 8) + sz) + 1) ∧
    (∀ (cw ch mf mtp mc st frames c1 tpx fseen : Int),
      let tag := webp_checked_get_le32_typed buf cur
      let csz := webp_checked_get_le32_typed buf (cur + 4)
      let nxt := webp_checked_step_chunk_next_typed buf cur limit flags csz
      0 ≤ nxt →
      aFxAndInt st 512 = 0 →
      tag ≠ 1480085590 → tag ≠ 1346585417 → tag ≠ 1179211845 → tag ≠ 542133592 →
      tag ≠ 1296649793 → tag ≠ 1179471425 → tag ≠ 1213221953 → tag ≠ 540561494 →
      tag ≠ 1278758998 →
      webp_checked_flag_set_p_typed flags 4 = true →
      webp_checked_webp_meta_rc_typed
        (webp_checked_handle_vp8x_chunk_typed buf cur limit flags cw ch mf mtp mc st
          frames c1 tpx fseen mt) = -3) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro h
    unfold webp_checked_step_chunk_next_typed; dsimp only
    have hc : ((decide (sz < 0)) || (decide (sz > (limit - cur) - 8))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte]
  · intro ⟨h0, h1, hev⟩
    unfold webp_checked_step_chunk_next_typed; dsimp only
    have hc : ((decide (sz < 0)) || (decide (sz > (limit - cur) - 8))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, show ¬ (Int.fmod sz 2 = 1) by omega, ↓reduceDIte]
  · intro ⟨h0, h1, hodd⟩
    unfold webp_checked_step_chunk_next_typed; dsimp only
    have hc : ((decide (sz < 0)) || (decide (sz > (limit - cur) - 8))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, hodd, show (limit - cur) - 8 < sz + 1 by omega, ↓reduceDIte]
  · intro ⟨h0, h1, hodd, hstrict, hnz⟩
    unfold webp_checked_step_chunk_next_typed; dsimp only
    have hc : ((decide (sz < 0)) || (decide (sz > (limit - cur) - 8))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, hodd, show ¬ ((limit - cur) - 8 < sz + 1) by omega,
               hstrict, show (!decide (webp_checked_get_u8_typed buf ((cur + 8) + sz) = 0)) = true by
                 simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hnz,
               ↓reduceDIte]
  · intro ⟨h0, h1, hodd, hok⟩
    unfold webp_checked_step_chunk_next_typed; dsimp only
    have hc : ((decide (sz < 0)) || (decide (sz > (limit - cur) - 8))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, hodd, show ¬ ((limit - cur) - 8 < sz + 1) by omega, ↓reduceDIte]
    rcases hok with hno | hzero
    · simp only [hno, Bool.false_eq_true, ↓reduceDIte]
    · cases hs : webp_checked_flag_set_p_typed flags 2
      · simp only [Bool.false_eq_true, ↓reduceDIte]
      · simp only [hzero, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  · intro cw ch mf mtp mc st frames c1 tpx fseen
    dsimp only
    intro hnxt hst h1 h2 h3 h4 h5 h6 h7 h8 h9 hforbid
    unfold webp_checked_handle_vp8x_chunk_typed; dsimp only
    simp only [show ¬ (webp_checked_step_chunk_next_typed buf cur limit flags
                 (webp_checked_get_le32_typed buf (cur + 4)) < 0) by omega,
               hst, decide_true, Bool.not_true, Bool.false_and, Bool.false_eq_true,
               h1, h2, h3, h4, h5, h6,
               show (decide (webp_checked_get_le32_typed buf cur = 1213221953) ||
                     decide (webp_checked_get_le32_typed buf cur = 540561494) ||
                     decide (webp_checked_get_le32_typed buf cur = 1278758998)) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; exact ⟨⟨h7, h8⟩, h9⟩,
               hforbid, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-3) hmt]

/-- Universal Theorem 5: chunk-count storm DoS cap (`-10`) in both `walk-vp8x-loop` and
    `scan-anmf-loop` whenever `chunks >= max_chunks` before EOF. -/
theorem webp_chunk_storm_dos_cap_universal
    (buf mt : List Int) (cur limit end_ flags cw ch mf mtp mc st frames chunks tpx fseen rem : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) (hrem : rem ≥ 0)
    (hneq : cur ≠ limit) (hpos : 0 < rem) (h8 : 8 ≤ limit - cur) (hcap : chunks ≥ mc) :
    webp_checked_webp_meta_rc_typed
      (webp_checked_walk_vp8x_loop_typed buf cur limit end_ flags cw ch mf mtp mc
        st frames chunks tpx fseen mt rem hrem) = -10 ∧
    (∀ (vp8x_alpha seen_img alph_st : Int),
      webp_checked_webp_meta_rc_typed
        (webp_checked_scan_anmf_loop_typed buf cur limit flags vp8x_alpha cw ch mc
          chunks seen_img alph_st fseen mt rem hrem) = -10) := by
  constructor
  · unfold webp_checked_walk_vp8x_loop_typed
    simp only [hneq, show ¬ (rem ≤ 0) by omega, show ¬ (limit - cur < 8) by omega, hcap, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-10) hmt]
  · intro vp8x_alpha seen_img alph_st
    unfold webp_checked_scan_anmf_loop_typed
    simp only [hneq, show ¬ (rem ≤ 0) by omega, show ¬ (limit - cur < 8) by omega, hcap, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-10) hmt]

/-- Universal Theorem 6: `VP8 ` keyframe bitstream header validator (`vp8-parse-wh`):
    exact `-4` rejection on `< 10` B, non-keyframe (`ftype != 0`), `version > 3`, `show_frame == 0`,
    `first_part_size > sz - 10`, bad `0x9D 0x01 0x2A` start code, or `w/h == 0`, and exact
    packed `w * 32768 + h` (`> 0`) on valid headers. -/
theorem webp_vp8_header_universal (buf : List Int) (data sz : Int) :
    (sz < 10 → webp_checked_vp8_parse_wh_typed buf data sz = -4) ∧
    (let tag := webp_checked_get_le24_typed buf data
     let ftype := aFxAndInt tag 1
     let ver := aFxAndInt (aFxShrInt tag 1) 7
     let showf := aFxAndInt (aFxShrInt tag 4) 1
     let p0 := aFxShrInt tag 5
     let w := aFxAndInt (webp_checked_get_le16_typed buf (data + 6)) 16383
     let h := aFxAndInt (webp_checked_get_le16_typed buf (data + 8)) 16383
     ((ftype ≠ 0 ∨ ver > 3 ∨ showf = 0 ∨ p0 > sz - 10) →
       webp_checked_vp8_parse_wh_typed buf data sz = -4) ∧
     ((webp_checked_get_u8_typed buf (data + 3) ≠ 157 ∨
       webp_checked_get_u8_typed buf (data + 4) ≠ 1 ∨
       webp_checked_get_u8_typed buf (data + 5) ≠ 42) →
       webp_checked_vp8_parse_wh_typed buf data sz = -4) ∧
     ((w = 0 ∨ h = 0) → webp_checked_vp8_parse_wh_typed buf data sz = -4) ∧
     ((10 ≤ sz ∧ ftype = 0 ∧ ver ≤ 3 ∧ showf ≠ 0 ∧ p0 ≤ sz - 10 ∧
       webp_checked_get_u8_typed buf (data + 3) = 157 ∧
       webp_checked_get_u8_typed buf (data + 4) = 1 ∧
       webp_checked_get_u8_typed buf (data + 5) = 42 ∧
       0 < w ∧ 0 < h) →
       webp_checked_vp8_parse_wh_typed buf data sz = w * 32768 + h ∧
       0 < webp_checked_vp8_parse_wh_typed buf data sz)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hlt; unfold webp_checked_vp8_parse_wh_typed; simp only [hlt, ↓reduceDIte]
  · intro hbad
    unfold webp_checked_vp8_parse_wh_typed
    by_cases hlt : sz < 10
    · simp only [hlt, ↓reduceDIte]
    · simp only [hlt, ↓reduceDIte]
      have hc : (((!decide (aFxAndInt (webp_checked_get_le24_typed buf data) 1 = 0)) ||
                  decide (aFxAndInt (aFxShrInt (webp_checked_get_le24_typed buf data) 1) 7 > 3) ||
                  decide (aFxAndInt (aFxShrInt (webp_checked_get_le24_typed buf data) 4) 1 = 0) ||
                  decide (aFxShrInt (webp_checked_get_le24_typed buf data) 5 > sz - 10)) = true) := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
        rcases hbad with h | h | h | h
        · exact Or.inl (Or.inl (Or.inl h))
        · exact Or.inl (Or.inl (Or.inr h))
        · exact Or.inl (Or.inr h)
        · exact Or.inr h
      simp only [hc, ↓reduceDIte]
  · intro hbad
    unfold webp_checked_vp8_parse_wh_typed
    split; · rfl
    dsimp only; split; · rfl
    have hc : (if _h : (!decide (webp_checked_get_u8_typed buf (data + 3) = 157)) = true then true
      else if _h : (!decide (webp_checked_get_u8_typed buf (data + 4) = 1)) = true then true
      else !decide (webp_checked_get_u8_typed buf (data + 5) = 42)) = true := by
      rcases hbad with h | h | h
      · simp only [decide_eq_false_iff_not.mpr h, Bool.not_false, ↓reduceDIte]
      · split; · rfl
        simp only [decide_eq_false_iff_not.mpr h, Bool.not_false, ↓reduceDIte]
      · split; · rfl
        split; · rfl
        simp only [decide_eq_false_iff_not.mpr h, Bool.not_false]
    simp only [hc, ↓reduceDIte]
  · intro hbad
    unfold webp_checked_vp8_parse_wh_typed
    have hc : (decide (aFxAndInt (webp_checked_get_le16_typed buf (data + 6)) 16383 = 0) ||
               decide (aFxAndInt (webp_checked_get_le16_typed buf (data + 8)) 16383 = 0)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
    by_cases h1 : sz < 10
    · simp only [h1, ↓reduceDIte]
    · simp only [h1, ↓reduceDIte]
      by_cases h2 : (((!decide (aFxAndInt (webp_checked_get_le24_typed buf data) 1 = 0)) ||
                      decide (aFxAndInt (aFxShrInt (webp_checked_get_le24_typed buf data) 1) 7 > 3) ||
                      decide (aFxAndInt (aFxShrInt (webp_checked_get_le24_typed buf data) 4) 1 = 0) ||
                      decide (aFxShrInt (webp_checked_get_le24_typed buf data) 5 > sz - 10)) = true)
      · simp only [h2, ↓reduceDIte]
      · simp only [h2, ↓reduceDIte]
        by_cases h3 : (if _h : (!decide (webp_checked_get_u8_typed buf (data + 3) = 157)) = true then true
                       else if _h : (!decide (webp_checked_get_u8_typed buf (data + 4) = 1)) = true then true
                       else !decide (webp_checked_get_u8_typed buf (data + 5) = 42)) = true
        · simp only [h3, Bool.false_eq_true, ↓reduceDIte]
        · simp only [h3, hc, Bool.false_eq_true, ↓reduceDIte]
  · intro ⟨hsz, hft, hver, hsh, hp0, hb3, hb4, hb5, hw, hh⟩
    unfold webp_checked_vp8_parse_wh_typed
    simp only [show ¬ (sz < 10) by omega, hft, decide_true, Bool.not_true,
               show decide (aFxAndInt (aFxShrInt (webp_checked_get_le24_typed buf data) 1) 7 > 3) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               show decide (aFxAndInt (aFxShrInt (webp_checked_get_le24_typed buf data) 4) 1 = 0) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               show decide (aFxShrInt (webp_checked_get_le24_typed buf data) 5 > sz - 10) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               Bool.false_or, Bool.false_eq_true, hb3, hb4, hb5,
               show decide (aFxAndInt (webp_checked_get_le16_typed buf (data + 6)) 16383 = 0) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               show decide (aFxAndInt (webp_checked_get_le16_typed buf (data + 8)) 16383 = 0) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               ↓reduceDIte]
    exact ⟨trivial, by omega⟩

/-- Universal Theorem 7: `VP8L` lossless bitstream header validator (`vp8l-parse-wha`):
    exact `-5` rejection on `< 5` B, signature byte `!= 0x2F` (`47`), or reserved 3-bit version
    `!= 0`, and exact packed `(a * 1073741824) + (w * 32768) + h` on valid headers. -/
theorem webp_vp8l_header_universal (buf : List Int) (data sz : Int) :
    ((sz < 5 ∨ webp_checked_get_u8_typed buf data ≠ 47) →
      webp_checked_vp8l_parse_wha_typed buf data sz = -5) ∧
    (let hd := webp_checked_get_le32_typed buf (data + 1)
     let ver := aFxShrInt hd 29
     let w := aFxAndInt hd 16383 + 1
     let h := aFxAndInt (aFxShrInt hd 14) 16383 + 1
     let a := aFxAndInt (aFxShrInt hd 28) 1
     (ver ≠ 0 → webp_checked_vp8l_parse_wha_typed buf data sz = -5) ∧
     ((5 ≤ sz ∧ webp_checked_get_u8_typed buf data = 47 ∧ ver = 0) →
       webp_checked_vp8l_parse_wha_typed buf data sz = a * 1073741824 + w * 32768 + h)) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hbad
    unfold webp_checked_vp8l_parse_wha_typed
    have hc : (if _h : sz < 5 then true else !decide (webp_checked_get_u8_typed buf data = 47)) = true := by
      rcases hbad with h | h
      · simp only [h, ↓reduceDIte]
      · split; · rfl
        simp only [decide_eq_false_iff_not.mpr h, Bool.not_false]
    simp only [hc, ↓reduceDIte]
  · intro hver
    unfold webp_checked_vp8l_parse_wha_typed
    split; · rfl
    simp only [decide_eq_false_iff_not.mpr hver, Bool.not_false, ↓reduceDIte]
    split <;> rfl
  · intro ⟨hsz, hsig, hver⟩
    unfold webp_checked_vp8l_parse_wha_typed
    simp only [show ¬ (sz < 5) by omega, hsig, decide_true, Bool.not_true,
               Bool.false_eq_true, hver, ↓reduceDIte]

/-- Universal Theorem 8: simple `VP8 `/`VP8L` container (`validate-simple`):
    extra chunks (`nxt != riff_end`) -> `-6`, bitstream header error -> `res`, trailing bytes
    (`riff_end < end`) without `FLAG-ALLOW-TRAILING` -> `-11`, and valid acceptance -> `rc = riff_end`
    with exact `format_kind`, `w`, `h`, `frame_count = 1`, `chunk_count = 1`, `total_pixels = w * h`. -/
theorem webp_simple_container_trailing_and_extra_universal
    (buf mt : List Int) (kind data sz nxt riff_end end_ flags md mp mf mtp fseen : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    (nxt ≠ riff_end →
      webp_checked_webp_meta_rc_typed
        (webp_checked_validate_simple_typed buf kind data sz nxt riff_end end_ flags md mp mf mtp fseen mt) = -6) ∧
    (let res := if kind = 1 then webp_checked_vp8_parse_wh_typed buf data sz
                else webp_checked_vp8l_parse_wha_typed buf data sz
     let w := if kind = 1 then aFxShrInt res 15 else aFxAndInt (aFxShrInt res 15) 32767
     let h := aFxAndInt res 32767
     (nxt = riff_end → res < 0 →
       webp_checked_webp_meta_rc_typed
         (webp_checked_validate_simple_typed buf kind data sz nxt riff_end end_ flags md mp mf mtp fseen mt) = res) ∧
     (nxt = riff_end → 0 ≤ res → w ≤ md → h ≤ md →
      h ≤ webp_checked_div_pos_typed mp w → 1 ≤ mf →
      h ≤ webp_checked_div_pos_typed mtp w →
      webp_checked_flag_set_p_typed flags 1 = false → riff_end < end_ →
       webp_checked_webp_meta_rc_typed
         (webp_checked_validate_simple_typed buf kind data sz nxt riff_end end_ flags md mp mf mtp fseen mt) = -11) ∧
     (nxt = riff_end → 0 ≤ res → w ≤ md → h ≤ md →
      h ≤ webp_checked_div_pos_typed mp w → 1 ≤ mf →
      h ≤ webp_checked_div_pos_typed mtp w →
      (webp_checked_flag_set_p_typed flags 1 = true ∨ end_ ≤ riff_end) →
       webp_checked_webp_meta_rc_typed
         (webp_checked_validate_simple_typed buf kind data sz nxt riff_end end_ flags md mp mf mtp fseen mt) = riff_end)) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hne
    unfold webp_checked_validate_simple_typed
    simp only [decide_eq_false_iff_not.mpr hne, Bool.not_false, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-6) hmt]
  · intro heq hneg
    unfold webp_checked_validate_simple_typed
    simp only [heq, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    by_cases hk : kind = 1
    · simp only [hk, ↓reduceIte, ↓reduceDIte] at hneg ⊢
      simp only [hneg, ↓reduceDIte]
      exact meta_fail_rc_typed mt _ hmt
    · simp only [hk, ↓reduceIte, ↓reduceDIte] at hneg ⊢
      simp only [hneg, ↓reduceDIte]
      exact meta_fail_rc_typed mt _ hmt
  · intro heq hres hw hh hmp hmf hmtp hnotrail hlt
    unfold webp_checked_validate_simple_typed
    simp only [heq, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    by_cases hk : kind = 1
    · simp only [hk, ↓reduceIte, ↓reduceDIte] at hres hw hh hmp hmtp ⊢
      simp only [show ¬ (webp_checked_vp8_parse_wh_typed buf data sz < 0) by omega,
                 show ¬ (aFxShrInt (webp_checked_vp8_parse_wh_typed buf data sz) 15 > md) by omega,
                 show ¬ (aFxAndInt (webp_checked_vp8_parse_wh_typed buf data sz) 32767 > md) by omega,
                 show ¬ (aFxAndInt (webp_checked_vp8_parse_wh_typed buf data sz) 32767 >
                         webp_checked_div_pos_typed mp (aFxShrInt (webp_checked_vp8_parse_wh_typed buf data sz) 15)) by omega,
                 show ¬ (mf < 1) by omega,
                 show decide (aFxAndInt (webp_checked_vp8_parse_wh_typed buf data sz) 32767 >
                         webp_checked_div_pos_typed mtp (aFxShrInt (webp_checked_vp8_parse_wh_typed buf data sz) 15)) = false by
                   simp only [decide_eq_false_iff_not]; omega,
                 hnotrail, Bool.not_false, show decide (riff_end < end_) = true by
                   simp only [decide_eq_true_eq]; omega,
                 Bool.true_and, Bool.false_eq_true, ↓reduceDIte]
      rw [meta_fail_rc_typed mt (-11) hmt]
    · simp only [hk, ↓reduceIte, ↓reduceDIte] at hres hw hh hmp hmtp ⊢
      simp only [show ¬ (webp_checked_vp8l_parse_wha_typed buf data sz < 0) by omega,
                 show ¬ (aFxAndInt (aFxShrInt (webp_checked_vp8l_parse_wha_typed buf data sz) 15) 32767 > md) by omega,
                 show ¬ (aFxAndInt (webp_checked_vp8l_parse_wha_typed buf data sz) 32767 > md) by omega,
                 show ¬ (aFxAndInt (webp_checked_vp8l_parse_wha_typed buf data sz) 32767 >
                         webp_checked_div_pos_typed mp (aFxAndInt (aFxShrInt (webp_checked_vp8l_parse_wha_typed buf data sz) 15) 32767)) by omega,
                 show ¬ (mf < 1) by omega,
                 show decide (aFxAndInt (webp_checked_vp8l_parse_wha_typed buf data sz) 32767 >
                         webp_checked_div_pos_typed mtp (aFxAndInt (aFxShrInt (webp_checked_vp8l_parse_wha_typed buf data sz) 15) 32767)) = false by
                   simp only [decide_eq_false_iff_not]; omega,
                 hnotrail, Bool.not_false, show decide (riff_end < end_) = true by
                   simp only [decide_eq_true_eq]; omega,
                 Bool.true_and, Bool.false_eq_true, ↓reduceDIte]
      rw [meta_fail_rc_typed mt (-11) hmt]
  · intro heq hres hw hh hmp hmf hmtp htrail
    unfold webp_checked_validate_simple_typed
    simp only [heq, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    have hnot_trail : ((!webp_checked_flag_set_p_typed flags 1) && decide (riff_end < end_)) = false := by
      rcases htrail with h | h
      · simp only [h, Bool.not_true, Bool.false_and]
      · simp only [show decide (riff_end < end_) = false by simp only [decide_eq_false_iff_not]; omega,
                   Bool.and_false]
    by_cases hk : kind = 1
    · simp only [hk, ↓reduceIte, ↓reduceDIte] at hres hw hh hmp hmtp ⊢
      simp only [show ¬ (webp_checked_vp8_parse_wh_typed buf data sz < 0) by omega,
                 show ¬ (aFxShrInt (webp_checked_vp8_parse_wh_typed buf data sz) 15 > md) by omega,
                 show ¬ (aFxAndInt (webp_checked_vp8_parse_wh_typed buf data sz) 32767 > md) by omega,
                 show ¬ (aFxAndInt (webp_checked_vp8_parse_wh_typed buf data sz) 32767 >
                         webp_checked_div_pos_typed mp (aFxShrInt (webp_checked_vp8_parse_wh_typed buf data sz) 15)) by omega,
                 show ¬ (mf < 1) by omega,
                 show decide (aFxAndInt (webp_checked_vp8_parse_wh_typed buf data sz) 32767 >
                         webp_checked_div_pos_typed mtp (aFxShrInt (webp_checked_vp8_parse_wh_typed buf data sz) 15)) = false by
                   simp only [decide_eq_false_iff_not]; omega,
                 hnot_trail, Bool.false_eq_true, ↓reduceDIte]
      exact meta_write_rc mt hmt riff_end _ _ _ _ _ _ _ _ _
    · simp only [hk, ↓reduceIte, ↓reduceDIte] at hres hw hh hmp hmtp ⊢
      simp only [show ¬ (webp_checked_vp8l_parse_wha_typed buf data sz < 0) by omega,
                 show ¬ (aFxAndInt (aFxShrInt (webp_checked_vp8l_parse_wha_typed buf data sz) 15) 32767 > md) by omega,
                 show ¬ (aFxAndInt (webp_checked_vp8l_parse_wha_typed buf data sz) 32767 > md) by omega,
                 show ¬ (aFxAndInt (webp_checked_vp8l_parse_wha_typed buf data sz) 32767 >
                         webp_checked_div_pos_typed mp (aFxAndInt (aFxShrInt (webp_checked_vp8l_parse_wha_typed buf data sz) 15) 32767)) by omega,
                 show ¬ (mf < 1) by omega,
                 show decide (aFxAndInt (webp_checked_vp8l_parse_wha_typed buf data sz) 32767 >
                         webp_checked_div_pos_typed mtp (aFxAndInt (aFxShrInt (webp_checked_vp8l_parse_wha_typed buf data sz) 15) 32767)) = false by
                   simp only [decide_eq_false_iff_not]; omega,
                 hnot_trail, Bool.false_eq_true, ↓reduceDIte]
      exact meta_write_rc mt hmt riff_end _ _ _ _ _ _ _ _ _

/-- Universal Theorem 9: `VP8X` header validation (`validate-vp8x`) and duplicate `VP8X` rejection:
    `sz != 10`, reserved bits non-zero, RFC 9649 s2.7 overflow-free 61-bit `cw * ch > 2^32 - 1`
    (equivalently `ch > div-pos 4294967295 cw`), and duplicate `VP8X` chunk all return `-6`. -/
theorem webp_vp8x_header_and_dup_universal
    (buf mt : List Int) (data sz nxt riff_end end_ flags md mp mf mtp mc fseen : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    (sz ≠ 10 →
      webp_checked_webp_meta_rc_typed
        (webp_checked_validate_vp8x_typed buf data sz nxt riff_end end_ flags md mp mf mtp mc fseen mt) = -6) ∧
    (let fl := webp_checked_get_u8_typed buf data
     let rsv := aFxAndInt fl 193 + webp_checked_get_u8_typed buf (data + 1) +
                webp_checked_get_u8_typed buf (data + 2) + webp_checked_get_u8_typed buf (data + 3)
     let cw := webp_checked_get_le24_typed buf (data + 4) + 1
     let ch := webp_checked_get_le24_typed buf (data + 7) + 1
     (1 ≤ cw ∧ 1 ≤ ch) ∧
     (rsv ≠ 0 →
       webp_checked_webp_meta_rc_typed
         (webp_checked_validate_vp8x_typed buf data sz nxt riff_end end_ flags md mp mf mtp mc fseen mt) = -6) ∧
     (cw * ch > 4294967295 →
       webp_checked_webp_meta_rc_typed
         (webp_checked_validate_vp8x_typed buf data sz nxt riff_end end_ flags md mp mf mtp mc fseen mt) = -6)) ∧
    (∀ (cur cw ch st frames c1 tpx : Int),
      0 ≤ webp_checked_step_chunk_next_typed buf cur riff_end flags (webp_checked_get_le32_typed buf (cur + 4)) →
      aFxAndInt st 512 = 0 →
      webp_checked_get_le32_typed buf cur = 1480085590 →
      webp_checked_webp_meta_rc_typed
        (webp_checked_handle_vp8x_chunk_typed buf cur riff_end flags cw ch mf mtp mc st frames c1 tpx fseen mt) = -6) := by
  have hcw : 1 ≤ webp_checked_get_le24_typed buf (data + 4) + 1 := by
    have := get_le24_nonneg buf (data + 4); omega
  have hch : 1 ≤ webp_checked_get_le24_typed buf (data + 7) + 1 := by
    have := get_le24_nonneg buf (data + 7); omega
  refine ⟨?_, ⟨⟨hcw, hch⟩, ?_, ?_⟩, ?_⟩
  · intro hne
    unfold webp_checked_validate_vp8x_typed
    simp only [decide_eq_false_iff_not.mpr hne, Bool.not_false, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-6) hmt]
  · intro hrsv
    unfold webp_checked_validate_vp8x_typed
    split; · rw [meta_fail_rc_typed mt (-6) hmt]
    dsimp only
    simp only [decide_eq_false_iff_not.mpr hrsv, Bool.not_false, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-6) hmt]
  · intro hbig
    unfold webp_checked_validate_vp8x_typed
    split; · rw [meta_fail_rc_typed mt (-6) hmt]
    dsimp only
    split; · rw [meta_fail_rc_typed mt (-6) hmt]
    have hgt : webp_checked_get_le24_typed buf (data + 7) + 1 >
        webp_checked_div_pos_typed 4294967295 (webp_checked_get_le24_typed buf (data + 4) + 1) := by
      have hiff := div_pos_mul_le_iff
        (webp_checked_get_le24_typed buf (data + 4) + 1)
        (webp_checked_get_le24_typed buf (data + 7) + 1)
        4294967295 (by omega) (by omega) (by omega)
      omega
    simp only [hgt, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-6) hmt]
  · intro cur cw ch st frames c1 tpx hnxt hst htag
    unfold webp_checked_handle_vp8x_chunk_typed; dsimp only
    simp only [show ¬ (webp_checked_step_chunk_next_typed buf cur riff_end flags
                 (webp_checked_get_le32_typed buf (cur + 4)) < 0) by omega,
               hst, decide_true, Bool.not_true, Bool.false_and, Bool.false_eq_true,
               htag, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-6) hmt]

/-- Universal Theorem 10: `VP8X` policy flags (`FLAG-FORBID-ANIMATION`, `FLAG-FORBID-METADATA` -> `-7`),
    `finish-vp8x` flag/chunk consistency (dangling `ALPH`, missing `ICCP`/`EXIF`/`XMP`/`ANIM`/`ANMF`/still
    bitstream -> `-7`), and `finish-vp8x` trailing bytes (`-11` unless `FLAG-ALLOW-TRAILING`). -/
theorem webp_vp8x_policy_and_flag_consistency_universal
    (buf mt : List Int) (data nxt riff_end end_ flags md mp mf mtp mc fseen : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    (let fl := webp_checked_get_u8_typed buf data
     let rsv := aFxAndInt fl 193 + webp_checked_get_u8_typed buf (data + 1) +
                webp_checked_get_u8_typed buf (data + 2) + webp_checked_get_u8_typed buf (data + 3)
     let cw := webp_checked_get_le24_typed buf (data + 4) + 1
     let ch := webp_checked_get_le24_typed buf (data + 7) + 1
     (rsv = 0 → ch ≤ webp_checked_div_pos_typed 4294967295 cw →
      cw ≤ md → ch ≤ md → ch ≤ webp_checked_div_pos_typed mp cw →
      ((webp_checked_flag_set_p_typed flags 8 = true ∧ aFxAndInt fl 2 ≠ 0) ∨
       (webp_checked_flag_set_p_typed flags 16 = true ∧ aFxAndInt fl 44 ≠ 0)) →
      webp_checked_webp_meta_rc_typed
        (webp_checked_validate_vp8x_typed buf data 10 nxt riff_end end_ flags md mp mf mtp mc fseen mt) = -7)) ∧
    (∀ (cw ch st frames chunks tpx : Int),
      ((aFxAndInt st 512 ≠ 0) ∨
       (aFxAndInt st 1 ≠ 0 ∧ aFxAndInt st 32 = 0) ∨
       (aFxAndInt st 4 ≠ 0 ∧ aFxAndInt st 64 = 0) ∨
       (aFxAndInt st 8 ≠ 0 ∧ aFxAndInt st 128 = 0) ∨
       (aFxAndInt st 16 ≠ 0 ∧ (aFxAndInt st 256 = 0 ∨ frames < 1)) ∨
       (aFxAndInt st 16 = 0 ∧ aFxAndInt st 6144 = 0) ∨
       (aFxAndInt st 16 = 0 ∧ aFxAndInt st 2 ≠ 0 ∧ aFxAndInt st 2048 ≠ 0 ∧ aFxAndInt st 1024 = 0)) →
      webp_checked_webp_meta_rc_typed
        (webp_checked_finish_vp8x_typed riff_end end_ flags cw ch st frames chunks tpx fseen mt) = -7) ∧
    (∀ (cw ch st frames chunks tpx : Int),
      aFxAndInt st 512 = 0 →
      (aFxAndInt st 1 = 0 ∨ aFxAndInt st 32 ≠ 0) →
      (aFxAndInt st 4 = 0 ∨ aFxAndInt st 64 ≠ 0) →
      (aFxAndInt st 8 = 0 ∨ aFxAndInt st 128 ≠ 0) →
      (aFxAndInt st 16 = 0 ∨ (aFxAndInt st 256 ≠ 0 ∧ 1 ≤ frames)) →
      (aFxAndInt st 16 ≠ 0 ∨ aFxAndInt st 6144 ≠ 0) →
      (aFxAndInt st 16 ≠ 0 ∨ aFxAndInt st 2 = 0 ∨ aFxAndInt st 2048 = 0 ∨ aFxAndInt st 1024 ≠ 0) →
      webp_checked_flag_set_p_typed flags 1 = false → riff_end < end_ →
      webp_checked_webp_meta_rc_typed
        (webp_checked_finish_vp8x_typed riff_end end_ flags cw ch st frames chunks tpx fseen mt) = -11) := by
  refine ⟨?_, ?_, ?_⟩
  · dsimp only
    intro hrsv h4g hcw hch hmp hpol
    unfold webp_checked_validate_vp8x_typed
    simp only [decide_true, Bool.not_true, Bool.false_eq_true, hrsv,
               show ¬ (webp_checked_get_le24_typed buf (data + 7) + 1 >
                       webp_checked_div_pos_typed 4294967295 (webp_checked_get_le24_typed buf (data + 4) + 1)) by omega,
               show ¬ (webp_checked_get_le24_typed buf (data + 4) + 1 > md) by omega,
               show ¬ (webp_checked_get_le24_typed buf (data + 7) + 1 > md) by omega,
               show decide (webp_checked_get_le24_typed buf (data + 7) + 1 >
                       webp_checked_div_pos_typed mp (webp_checked_get_le24_typed buf (data + 4) + 1)) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               ↓reduceDIte]
    rcases hpol with ⟨hf8, ha2⟩ | ⟨hf16, ha44⟩
    · simp only [hf8, decide_eq_false_iff_not.mpr ha2, Bool.not_false, Bool.true_and, ↓reduceDIte]
      rw [meta_fail_rc_typed mt (-7) hmt]
    · split
      · rw [meta_fail_rc_typed mt (-7) hmt]
      · simp only [hf16, decide_eq_false_iff_not.mpr ha44, Bool.not_false, Bool.true_and, ↓reduceDIte]
        rw [meta_fail_rc_typed mt (-7) hmt]
  · intro cw ch st frames chunks tpx hbad
    unfold webp_checked_finish_vp8x_typed
    generalize hv512 : aFxAndInt st 512 = v512 at hbad ⊢
    generalize hv1 : aFxAndInt st 1 = v1 at hbad ⊢
    generalize hv32 : aFxAndInt st 32 = v32 at hbad ⊢
    generalize hv4 : aFxAndInt st 4 = v4 at hbad ⊢
    generalize hv64 : aFxAndInt st 64 = v64 at hbad ⊢
    generalize hv8 : aFxAndInt st 8 = v8 at hbad ⊢
    generalize hv128 : aFxAndInt st 128 = v128 at hbad ⊢
    generalize hv16 : aFxAndInt st 16 = v16 at hbad ⊢
    generalize hv256 : aFxAndInt st 256 = v256 at hbad ⊢
    generalize hv6144 : aFxAndInt st 6144 = v6144 at hbad ⊢
    generalize hv2 : aFxAndInt st 2 = v2 at hbad ⊢
    generalize hv2048 : aFxAndInt st 2048 = v2048 at hbad ⊢
    generalize hv1024 : aFxAndInt st 1024 = v1024 at hbad ⊢
    dsimp only
    by_cases h512 : (!decide (v512 = 0)) = true
    · simp only [h512, ↓reduceDIte]; rw [meta_fail_rc_typed mt (-7) hmt]
    simp only [h512, ↓reduceDIte]
    by_cases hc1 : ((!decide (v1 = 0)) && decide (v32 = 0)) = true
    · simp only [hc1, ↓reduceDIte]; exact meta_fail_rc_typed mt (-7) hmt
    simp only [hc1, ↓reduceDIte]
    by_cases hc4 : ((!decide (v4 = 0)) && decide (v64 = 0)) = true
    · simp only [hc4, ↓reduceDIte]; exact meta_fail_rc_typed mt (-7) hmt
    simp only [hc4, ↓reduceDIte]
    by_cases hc8 : ((!decide (v8 = 0)) && decide (v128 = 0)) = true
    · simp only [hc8, ↓reduceDIte]; exact meta_fail_rc_typed mt (-7) hmt
    simp only [hc8, ↓reduceDIte]
    by_cases hc16a : ((!decide (v16 = 0)) && (decide (v256 = 0) || decide (frames < 1))) = true
    · simp only [hc16a, ↓reduceDIte]; exact meta_fail_rc_typed mt (-7) hmt
    simp only [hc16a, ↓reduceDIte]
    by_cases hc16s : ((!!decide (v16 = 0)) && decide (v6144 = 0)) = true
    · simp only [hc16s, ↓reduceDIte]; exact meta_fail_rc_typed mt (-7) hmt
    simp only [hc16s, ↓reduceDIte]
    have hc16al : ((!!decide (v16 = 0)) && (!decide (v2 = 0)) && (!decide (v2048 = 0)) && decide (v1024 = 0)) = true := by
      simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
                 decide_eq_false_iff_not, decide_eq_true_eq, not_and, not_or] at h512 hc1 hc4 hc8 hc16a hc16s
      rcases hbad with h | ⟨ha, hb⟩ | ⟨ha, hb⟩ | ⟨ha, hb⟩ | ⟨ha, hb⟩ | ⟨ha, hb⟩ | ⟨ha, hb, hc, hd⟩
      · exact absurd h h512
      · exact absurd hb (hc1 ha)
      · exact absurd hb (hc4 ha)
      · exact absurd hb (hc8 ha)
      · exact absurd hb (by intro h; rcases h with h | h; exact (hc16a ha).1 h; exact (hc16a ha).2 h)
      · exact absurd hb (hc16s (by simp only [ha, decide_true, Bool.not_true]))
      · simp only [ha, decide_true, Bool.not_true, Bool.not_false,
                   decide_eq_false_iff_not.mpr hb, decide_eq_false_iff_not.mpr hc, hd, Bool.true_and]
    simp only [hc16al, ↓reduceDIte]
    exact meta_fail_rc_typed mt (-7) hmt
  · intro cw ch st frames chunks tpx h512 h1 h4 h8 h16a h16s h16al hnotrail hlt
    unfold webp_checked_finish_vp8x_typed
    generalize hv512 : aFxAndInt st 512 = v512 at h512 ⊢
    generalize hv1 : aFxAndInt st 1 = v1 at h1 ⊢
    generalize hv32 : aFxAndInt st 32 = v32 at h1 ⊢
    generalize hv4 : aFxAndInt st 4 = v4 at h4 ⊢
    generalize hv64 : aFxAndInt st 64 = v64 at h4 ⊢
    generalize hv8 : aFxAndInt st 8 = v8 at h8 ⊢
    generalize hv128 : aFxAndInt st 128 = v128 at h8 ⊢
    generalize hv16 : aFxAndInt st 16 = v16 at h16a h16s h16al ⊢
    generalize hv256 : aFxAndInt st 256 = v256 at h16a ⊢
    generalize hv6144 : aFxAndInt st 6144 = v6144 at h16s ⊢
    generalize hv2 : aFxAndInt st 2 = v2 at h16al ⊢
    generalize hv2048 : aFxAndInt st 2048 = v2048 at h16al ⊢
    generalize hv1024 : aFxAndInt st 1024 = v1024 at h16al ⊢
    dsimp only
    have hc1 : ((!decide (v1 = 0)) && decide (v32 = 0)) = false := by
      rcases h1 with h | h
      · simp only [h, decide_true, Bool.not_true, Bool.false_and]
      · simp only [decide_eq_false_iff_not.mpr h, Bool.and_false]
    have hc4 : ((!decide (v4 = 0)) && decide (v64 = 0)) = false := by
      rcases h4 with h | h
      · simp only [h, decide_true, Bool.not_true, Bool.false_and]
      · simp only [decide_eq_false_iff_not.mpr h, Bool.and_false]
    have hc8 : ((!decide (v8 = 0)) && decide (v128 = 0)) = false := by
      rcases h8 with h | h
      · simp only [h, decide_true, Bool.not_true, Bool.false_and]
      · simp only [decide_eq_false_iff_not.mpr h, Bool.and_false]
    have hc16a : ((!decide (v16 = 0)) && (decide (v256 = 0) || decide (frames < 1))) = false := by
      rcases h16a with h | ⟨h256, hf1⟩
      · simp only [h, decide_true, Bool.not_true, Bool.false_and]
      · simp only [decide_eq_false_iff_not.mpr h256,
                   show decide (frames < 1) = false by simp only [decide_eq_false_iff_not]; omega,
                   Bool.false_or, Bool.and_false]
    have hc16s : ((!!decide (v16 = 0)) && decide (v6144 = 0)) = false := by
      rcases h16s with h | h
      · simp only [decide_eq_false_iff_not.mpr h, Bool.not_false, Bool.not_true, Bool.false_and]
      · simp only [decide_eq_false_iff_not.mpr h, Bool.and_false]
    have hc16al : ((!!decide (v16 = 0)) && (!decide (v2 = 0)) && (!decide (v2048 = 0)) && decide (v1024 = 0)) = false := by
      rcases h16al with h | h | h | h
      · simp only [decide_eq_false_iff_not.mpr h, Bool.not_false, Bool.not_true, Bool.false_and]
      · simp only [h, decide_true, Bool.not_true, Bool.and_false, Bool.false_and]
      · simp only [h, decide_true, Bool.not_true, Bool.and_false, Bool.false_and]
      · simp only [decide_eq_false_iff_not.mpr h, Bool.and_false]
    simp only [h512, decide_true, Bool.not_true, hc1, hc4, hc8, hc16a, hc16s, hc16al,
               hnotrail, Bool.not_false,
               show decide (riff_end < end_) = true by simp only [decide_eq_true_eq]; omega,
               Bool.true_and, Bool.false_eq_true, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-11) hmt]

/-- Universal Theorem 11: `VP8X` chunk ordering and still bitstream rules:
    dangling `ALPH` followed by non-`VP8 `, `ICCP`/`EXIF`/`XMP` order/dup/metadata-forbid,
    `ANMF` without `ANIM`, `ALPH` without alpha flag, and `VP8`/`VP8L` canvas/alpha mismatches
    all return `-7`. -/
theorem webp_vp8x_chunk_order_and_still_rules_universal
    (buf mt : List Int) (cur riff_end flags cw ch mf mtp mc st frames c1 tpx fseen : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt)
    (hnxt : 0 ≤ webp_checked_step_chunk_next_typed buf cur riff_end flags
              (webp_checked_get_le32_typed buf (cur + 4))) :
    (aFxAndInt st 512 ≠ 0 → webp_checked_get_le32_typed buf cur ≠ 540561494 →
      webp_checked_webp_meta_rc_typed
        (webp_checked_handle_vp8x_chunk_typed buf cur riff_end flags cw ch mf mtp mc st frames c1 tpx fseen mt) = -7) ∧
    (aFxAndInt st 512 = 0 → webp_checked_get_le32_typed buf cur = 1346585417 →
      (webp_checked_flag_set_p_typed flags 16 = true ∨ aFxAndInt st 1 = 0 ∨
       aFxAndInt st 288 ≠ 0 ∨ aFxAndInt st 7168 ≠ 0 ∨ frames > 0) →
      webp_checked_webp_meta_rc_typed
        (webp_checked_handle_vp8x_chunk_typed buf cur riff_end flags cw ch mf mtp mc st frames c1 tpx fseen mt) = -7) ∧
    (aFxAndInt st 512 = 0 → webp_checked_get_le32_typed buf cur = 1179211845 →
      (webp_checked_flag_set_p_typed flags 16 = true ∨ aFxAndInt st 4 = 0 ∨ aFxAndInt st 64 ≠ 0) →
      webp_checked_webp_meta_rc_typed
        (webp_checked_handle_vp8x_chunk_typed buf cur riff_end flags cw ch mf mtp mc st frames c1 tpx fseen mt) = -7) ∧
    (aFxAndInt st 512 = 0 → webp_checked_get_le32_typed buf cur = 542133592 →
      (webp_checked_flag_set_p_typed flags 16 = true ∨ aFxAndInt st 8 = 0 ∨ aFxAndInt st 128 ≠ 0) →
      webp_checked_webp_meta_rc_typed
        (webp_checked_handle_vp8x_chunk_typed buf cur riff_end flags cw ch mf mtp mc st frames c1 tpx fseen mt) = -7) ∧
    (aFxAndInt st 512 = 0 → webp_checked_get_le32_typed buf cur = 1179471425 →
      (aFxAndInt st 16 = 0 ∨ aFxAndInt st 256 = 0) →
      webp_checked_webp_meta_rc_typed
        (webp_checked_handle_vp8x_chunk_typed buf cur riff_end flags cw ch mf mtp mc st frames c1 tpx fseen mt) = -7) ∧
    (∀ (data sz : Int),
      (aFxAndInt st 16 ≠ 0 ∨ aFxAndInt st 2 = 0 ∨ aFxAndInt st 1024 ≠ 0 ∨ aFxAndInt st 6144 ≠ 0) →
      webp_checked_webp_meta_rc_typed
        (webp_checked_handle_vp8x_still_typed buf 1213221953 data sz cw ch mf mtp st frames tpx fseen mt) = -7) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro h512 hne
    unfold webp_checked_handle_vp8x_chunk_typed; dsimp only
    simp only [show ¬ (webp_checked_step_chunk_next_typed buf cur riff_end flags
                 (webp_checked_get_le32_typed buf (cur + 4)) < 0) by omega,
               decide_eq_false_iff_not.mpr h512, decide_eq_false_iff_not.mpr hne,
               Bool.not_false, Bool.true_and, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-7) hmt]
  · intro h512 htag hbad
    unfold webp_checked_handle_vp8x_chunk_typed; dsimp only
    simp only [show ¬ (webp_checked_step_chunk_next_typed buf cur riff_end flags
                 (webp_checked_get_le32_typed buf (cur + 4)) < 0) by omega,
               h512, decide_true, Bool.not_true, Bool.false_and, Bool.false_eq_true,
               htag, show ¬ ((1346585417 : Int) = 1480085590) by omega, ↓reduceDIte]
    have hc : (webp_checked_flag_set_p_typed flags 16 || decide (aFxAndInt st 1 = 0) ||
               !decide (aFxAndInt st 288 = 0) || !decide (aFxAndInt st 7168 = 0) ||
               decide (frames > 0)) = true := by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
      rcases hbad with h | h | h | h | h
      · exact Or.inl (Or.inl (Or.inl (Or.inl h)))
      · exact Or.inl (Or.inl (Or.inl (Or.inr h)))
      · exact Or.inl (Or.inl (Or.inr h))
      · exact Or.inl (Or.inr h)
      · exact Or.inr h
    simp only [hc, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-7) hmt]
  · intro h512 htag hbad
    unfold webp_checked_handle_vp8x_chunk_typed; dsimp only
    simp only [show ¬ (webp_checked_step_chunk_next_typed buf cur riff_end flags
                 (webp_checked_get_le32_typed buf (cur + 4)) < 0) by omega,
               h512, decide_true, Bool.not_true, Bool.false_and, Bool.false_eq_true,
               htag, show ¬ ((1179211845 : Int) = 1480085590) by omega,
               show ¬ ((1179211845 : Int) = 1346585417) by omega, ↓reduceDIte]
    have hc : (webp_checked_flag_set_p_typed flags 16 || decide (aFxAndInt st 4 = 0) ||
               !decide (aFxAndInt st 64 = 0)) = true := by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
      rcases hbad with h | h | h
      · exact Or.inl (Or.inl h)
      · exact Or.inl (Or.inr h)
      · exact Or.inr h
    simp only [hc, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-7) hmt]
  · intro h512 htag hbad
    unfold webp_checked_handle_vp8x_chunk_typed; dsimp only
    simp only [show ¬ (webp_checked_step_chunk_next_typed buf cur riff_end flags
                 (webp_checked_get_le32_typed buf (cur + 4)) < 0) by omega,
               h512, decide_true, Bool.not_true, Bool.false_and, Bool.false_eq_true,
               htag, show ¬ ((542133592 : Int) = 1480085590) by omega,
               show ¬ ((542133592 : Int) = 1346585417) by omega,
               show ¬ ((542133592 : Int) = 1179211845) by omega, ↓reduceDIte]
    have hc : (webp_checked_flag_set_p_typed flags 16 || decide (aFxAndInt st 8 = 0) ||
               !decide (aFxAndInt st 128 = 0)) = true := by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
      rcases hbad with h | h | h
      · exact Or.inl (Or.inl h)
      · exact Or.inl (Or.inr h)
      · exact Or.inr h
    simp only [hc, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-7) hmt]
  · intro h512 htag hbad
    unfold webp_checked_handle_vp8x_chunk_typed; dsimp only
    simp only [show ¬ (webp_checked_step_chunk_next_typed buf cur riff_end flags
                 (webp_checked_get_le32_typed buf (cur + 4)) < 0) by omega,
               h512, decide_true, Bool.not_true, Bool.false_and, Bool.false_eq_true,
               htag, show ¬ ((1179471425 : Int) = 1480085590) by omega,
               show ¬ ((1179471425 : Int) = 1346585417) by omega,
               show ¬ ((1179471425 : Int) = 1179211845) by omega,
               show ¬ ((1179471425 : Int) = 542133592) by omega,
               show ¬ ((1179471425 : Int) = 1296649793) by omega, ↓reduceDIte]
    have hc : (decide (aFxAndInt st 16 = 0) || decide (aFxAndInt st 256 = 0)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
    simp only [hc, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-7) hmt]
  · intro data sz hbad
    unfold webp_checked_handle_vp8x_still_typed
    simp only [↓reduceDIte]
    have hc : ((!decide (aFxAndInt st 16 = 0)) || decide (aFxAndInt st 2 = 0) ||
               !decide (aFxAndInt st 1024 = 0) || !decide (aFxAndInt st 6144 = 0)) = true := by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
      rcases hbad with h | h | h | h
      · exact Or.inl (Or.inl (Or.inl h))
      · exact Or.inl (Or.inl (Or.inr h))
      · exact Or.inl (Or.inr h)
      · exact Or.inr h
    simp only [hc, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-7) hmt]

/-- Universal Theorem 12: `ANIM` chunk validation (`len != 6`, duplicate, or after frames -> `-8`;
    without `ANIM` flag -> `-7`) and `ALPH` header/reserved/compression/raw-size validation
    (`alph-hdr-ok?`). -/
theorem webp_anim_and_alph_rules_universal
    (buf mt : List Int) (cur riff_end flags cw ch mf mtp mc st frames c1 tpx fseen data sz w h : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    (0 ≤ webp_checked_step_chunk_next_typed buf cur riff_end flags (webp_checked_get_le32_typed buf (cur + 4)) →
     aFxAndInt st 512 = 0 →
     webp_checked_get_le32_typed buf cur = 1296649793 →
     (aFxAndInt st 16 = 0 →
       webp_checked_webp_meta_rc_typed
         (webp_checked_handle_vp8x_chunk_typed buf cur riff_end flags cw ch mf mtp mc st frames c1 tpx fseen mt) = -7) ∧
     (aFxAndInt st 16 ≠ 0 →
      (aFxAndInt st 256 ≠ 0 ∨ frames > 0 ∨ webp_checked_get_le32_typed buf (cur + 4) ≠ 6) →
       webp_checked_webp_meta_rc_typed
         (webp_checked_handle_vp8x_chunk_typed buf cur riff_end flags cw ch mf mtp mc st frames c1 tpx fseen mt) = -8)) ∧
    (sz < 1 → webp_checked_alph_hdr_ok_p_typed buf data sz w h = false) ∧
    (let hdr := webp_checked_get_u8_typed buf data
     let rsv := aFxAndInt (aFxShrInt hdr 6) 3
     let pre := aFxAndInt (aFxShrInt hdr 4) 3
     let comp := aFxAndInt hdr 3
     ((rsv ≠ 0 ∨ pre > 1 ∨ comp > 1) →
       webp_checked_alph_hdr_ok_p_typed buf data sz w h = false) ∧
     ((1 ≤ sz ∧ rsv = 0 ∧ pre ≤ 1 ∧ comp = 0) →
       (webp_checked_alph_hdr_ok_p_typed buf data sz w h = true ↔
         0 < w ∧ 0 < h ∧ sz - 1 = w * h)) ∧
     ((1 ≤ sz ∧ rsv = 0 ∧ pre ≤ 1 ∧ comp = 1) →
       (webp_checked_alph_hdr_ok_p_typed buf data sz w h = true ↔ 2 ≤ sz))) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hnxt h512 htag
    constructor
    · intro h16
      unfold webp_checked_handle_vp8x_chunk_typed; dsimp only
      simp only [show ¬ (webp_checked_step_chunk_next_typed buf cur riff_end flags
                   (webp_checked_get_le32_typed buf (cur + 4)) < 0) by omega,
                 h512, decide_true, Bool.not_true, Bool.false_and, Bool.false_eq_true,
                 htag, show ¬ ((1296649793 : Int) = 1480085590) by omega,
                 show ¬ ((1296649793 : Int) = 1346585417) by omega,
                 show ¬ ((1296649793 : Int) = 1179211845) by omega,
                 show ¬ ((1296649793 : Int) = 542133592) by omega,
                 h16, ↓reduceDIte]
      rw [meta_fail_rc_typed mt (-7) hmt]
    · intro h16 hbad
      unfold webp_checked_handle_vp8x_chunk_typed; dsimp only
      simp only [show ¬ (webp_checked_step_chunk_next_typed buf cur riff_end flags
                   (webp_checked_get_le32_typed buf (cur + 4)) < 0) by omega,
                 h512, decide_true, Bool.not_true, Bool.false_and, Bool.false_eq_true,
                 htag, show ¬ ((1296649793 : Int) = 1480085590) by omega,
                 show ¬ ((1296649793 : Int) = 1346585417) by omega,
                 show ¬ ((1296649793 : Int) = 1179211845) by omega,
                 show ¬ ((1296649793 : Int) = 542133592) by omega,
                 h16, ↓reduceDIte]
      have hc : ((!decide (aFxAndInt st 256 = 0)) || decide (frames > 0) ||
                 !decide (webp_checked_get_le32_typed buf (cur + 4) = 6)) = true := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
        rcases hbad with h1 | h2 | h3
        · exact Or.inl (Or.inl h1)
        · exact Or.inl (Or.inr h2)
        · exact Or.inr h3
      simp only [hc, ↓reduceDIte]
      rw [meta_fail_rc_typed mt (-8) hmt]
  · intro hlt; unfold webp_checked_alph_hdr_ok_p_typed; simp only [hlt, ↓reduceDIte]
  · intro hbad
    unfold webp_checked_alph_hdr_ok_p_typed
    split; · rfl
    dsimp only
    have hc : ((!decide (aFxAndInt (aFxShrInt (webp_checked_get_u8_typed buf data) 6) 3 = 0)) ||
               decide (aFxAndInt (aFxShrInt (webp_checked_get_u8_typed buf data) 4) 3 > 1) ||
               decide (aFxAndInt (webp_checked_get_u8_typed buf data) 3 > 1)) = true := by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
      rcases hbad with h1 | h2 | h3
      · exact Or.inl (Or.inl h1)
      · exact Or.inl (Or.inr h2)
      · exact Or.inr h3
    simp only [hc, ↓reduceDIte]
  · intro ⟨hsz, hrsv, hpre, hcomp⟩
    unfold webp_checked_alph_hdr_ok_p_typed
    simp only [show ¬ (sz < 1) by omega, hrsv, decide_true, Bool.not_true,
               show decide (aFxAndInt (aFxShrInt (webp_checked_get_u8_typed buf data) 4) 3 > 1) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               hcomp, show decide ((0 : Int) > 1) = false by decide,
               Bool.false_or, Bool.false_eq_true, ↓reduceDIte,
               Bool.and_eq_true, decide_eq_true_eq]
    constructor <;> intro hh <;> omega
  · intro ⟨hsz, hrsv, hpre, hcomp⟩
    unfold webp_checked_alph_hdr_ok_p_typed
    simp only [show ¬ (sz < 1) by omega, hrsv, decide_true, Bool.not_true,
               show decide (aFxAndInt (aFxShrInt (webp_checked_get_u8_typed buf data) 4) 3 > 1) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               hcomp, show decide ((1 : Int) > 1) = false by decide,
               show ¬ ((1 : Int) = 0) by omega,
               Bool.false_or, Bool.false_eq_true, ↓reduceDIte, decide_eq_true_eq]

/-- Universal Theorem 13: `ANMF` header and sub-frame canvas containment (`handle-anmf-chunk`):
    `sz < 16`, reserved flag bits `aFxAndInt af 252 != 0`, and sub-frame canvas escape
    (`x*2 + fw > cw ∨ y*2 + fh > ch`) return `-8`; `frames >= max_frames` or total-pixel cap
    overflow return `-9`. -/
theorem webp_anmf_header_and_canvas_containment_universal
    (buf mt : List Int) (data sz flags vp8x_alpha cw ch mf mtp mc frames chunks tpx fseen : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    (sz < 16 →
      webp_checked_webp_meta_rc_typed
        (webp_checked_handle_anmf_chunk_typed buf data sz flags vp8x_alpha cw ch mf mtp mc frames chunks tpx fseen mt) = -8) ∧
    (let fx := webp_checked_get_le24_typed buf data * 2
     let fy := webp_checked_get_le24_typed buf (data + 3) * 2
     let fw := webp_checked_get_le24_typed buf (data + 6) + 1
     let fh := webp_checked_get_le24_typed buf (data + 9) + 1
     let af := webp_checked_get_u8_typed buf (data + 15)
     (1 ≤ fw ∧ 1 ≤ fh) ∧
     (aFxAndInt af 252 ≠ 0 →
       webp_checked_webp_meta_rc_typed
         (webp_checked_handle_anmf_chunk_typed buf data sz flags vp8x_alpha cw ch mf mtp mc frames chunks tpx fseen mt) = -8) ∧
     ((fx + fw > cw ∨ fy + fh > ch) →
       webp_checked_webp_meta_rc_typed
         (webp_checked_handle_anmf_chunk_typed buf data sz flags vp8x_alpha cw ch mf mtp mc frames chunks tpx fseen mt) = -8) ∧
     ((16 ≤ sz ∧ aFxAndInt af 252 = 0 ∧ fx + fw ≤ cw ∧ fy + fh ≤ ch ∧
       (frames ≥ mf ∨ fh > webp_checked_div_pos_typed (mtp - tpx) fw)) →
       webp_checked_webp_meta_rc_typed
         (webp_checked_handle_anmf_chunk_typed buf data sz flags vp8x_alpha cw ch mf mtp mc frames chunks tpx fseen mt) = -9)) := by
  have hfw : 1 ≤ webp_checked_get_le24_typed buf (data + 6) + 1 := by
    have := get_le24_nonneg buf (data + 6); omega
  have hfh : 1 ≤ webp_checked_get_le24_typed buf (data + 9) + 1 := by
    have := get_le24_nonneg buf (data + 9); omega
  refine ⟨?_, ⟨hfw, hfh⟩, ?_, ?_, ?_⟩
  · intro hlt
    unfold webp_checked_handle_anmf_chunk_typed
    simp only [hlt, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-8) hmt]
  · intro haf
    unfold webp_checked_handle_anmf_chunk_typed
    split; · rw [meta_fail_rc_typed mt (-8) hmt]
    dsimp only
    simp only [decide_eq_false_iff_not.mpr haf, Bool.not_false, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-8) hmt]
  · intro hesc
    unfold webp_checked_handle_anmf_chunk_typed
    split; · rw [meta_fail_rc_typed mt (-8) hmt]
    dsimp only
    split; · rw [meta_fail_rc_typed mt (-8) hmt]
    have hc : (decide (webp_checked_get_le24_typed buf data * 2 +
                       (webp_checked_get_le24_typed buf (data + 6) + 1) > cw) ||
               decide (webp_checked_get_le24_typed buf (data + 3) * 2 +
                       (webp_checked_get_le24_typed buf (data + 9) + 1) > ch)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hesc
    simp only [hc, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-8) hmt]
  · intro ⟨hsz, haf, hcx, hcy, hcap⟩
    unfold webp_checked_handle_anmf_chunk_typed
    simp only [show ¬ (sz < 16) by omega, haf, decide_true, Bool.not_true,
               show decide (webp_checked_get_le24_typed buf data * 2 +
                            (webp_checked_get_le24_typed buf (data + 6) + 1) > cw) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               show decide (webp_checked_get_le24_typed buf (data + 3) * 2 +
                            (webp_checked_get_le24_typed buf (data + 9) + 1) > ch) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
    rcases hcap with hfr | hpx
    · simp only [hfr, ↓reduceDIte]; rw [meta_fail_rc_typed mt (-9) hmt]
    · by_cases hfr : frames ≥ mf
      · simp only [hfr, ↓reduceDIte]; rw [meta_fail_rc_typed mt (-9) hmt]
      · simp only [hfr, hpx, ↓reduceDIte]; rw [meta_fail_rc_typed mt (-9) hmt]

/-- Universal Theorem 14: nested `ANMF` sub-chunk validation (`handle-anmf-sub` & `scan-anmf-loop`):
    oversized/bad pad sub-chunk -> `-3`, dangling `ALPH` followed by non-`VP8 `, nested `ALPH` or
    `VP8L(alpha_is_used=1)` with `VP8X` alpha=0 -> `-7`, known top-level FourCCs (`VP8X`/`ICCP`/
    `ANIM`/`ANMF`/`EXIF`/`XMP `) inside `ANMF` -> `-8` regardless of `FLAG-FORBID-UNKNOWN`,
    invalid/duplicate or dimension-mismatched nested `ALPH`/`VP8`/`VP8L` -> `-8`, EOF without
    image or with dangling `ALPH` -> `-8`, and truncated `< 8` B sub-chunk -> `-3`. -/
theorem webp_anmf_nested_bitstream_rules_universal
    (buf mt : List Int) (cur aend flags vp8x_alpha fw fh seen_img alph_st fseen mc chunks rem : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) (hrem : rem ≥ 0) :
    (webp_checked_step_chunk_next_typed buf cur aend flags (webp_checked_get_le32_typed buf (cur + 4)) < 0 →
      webp_checked_webp_meta_rc_typed
        (webp_checked_handle_anmf_sub_typed buf cur aend flags vp8x_alpha fw fh seen_img alph_st fseen mt) = -3) ∧
    (0 ≤ webp_checked_step_chunk_next_typed buf cur aend flags (webp_checked_get_le32_typed buf (cur + 4)) →
     alph_st = 1 → webp_checked_get_le32_typed buf cur ≠ 540561494 →
      webp_checked_webp_meta_rc_typed
        (webp_checked_handle_anmf_sub_typed buf cur aend flags vp8x_alpha fw fh seen_img alph_st fseen mt) = -8) ∧
    (0 ≤ webp_checked_step_chunk_next_typed buf cur aend flags (webp_checked_get_le32_typed buf (cur + 4)) →
     alph_st ≠ 1 → webp_checked_get_le32_typed buf cur = 1213221953 → vp8x_alpha = 0 →
      webp_checked_webp_meta_rc_typed
        (webp_checked_handle_anmf_sub_typed buf cur aend flags vp8x_alpha fw fh seen_img alph_st fseen mt) = -7) ∧
    (0 ≤ webp_checked_step_chunk_next_typed buf cur aend flags (webp_checked_get_le32_typed buf (cur + 4)) →
     webp_checked_get_le32_typed buf cur = 540561494 →
     let wh := webp_checked_vp8_parse_wh_typed buf (cur + 8) (webp_checked_get_le32_typed buf (cur + 4))
     (seen_img ≠ 0 ∨ wh < 0 ∨ aFxShrInt wh 15 ≠ fw ∨ aFxAndInt wh 32767 ≠ fh) →
      webp_checked_webp_meta_rc_typed
        (webp_checked_handle_anmf_sub_typed buf cur aend flags vp8x_alpha fw fh seen_img alph_st fseen mt) = -8) ∧
    (0 ≤ webp_checked_step_chunk_next_typed buf cur aend flags (webp_checked_get_le32_typed buf (cur + 4)) →
     webp_checked_get_le32_typed buf cur = 1278758998 →
     seen_img = 0 → alph_st = 0 →
     let wha := webp_checked_vp8l_parse_wha_typed buf (cur + 8) (webp_checked_get_le32_typed buf (cur + 4))
     0 ≤ wha → aFxAndInt (aFxShrInt wha 15) 32767 = fw → aFxAndInt wha 32767 = fh →
     aFxShrInt wha 30 = 1 → vp8x_alpha = 0 →
      webp_checked_webp_meta_rc_typed
        (webp_checked_handle_anmf_sub_typed buf cur aend flags vp8x_alpha fw fh seen_img alph_st fseen mt) = -7) ∧
    (0 ≤ webp_checked_step_chunk_next_typed buf cur aend flags (webp_checked_get_le32_typed buf (cur + 4)) →
     alph_st ≠ 1 →
     (webp_checked_get_le32_typed buf cur = 1480085590 ∨
      webp_checked_get_le32_typed buf cur = 1346585417 ∨
      webp_checked_get_le32_typed buf cur = 1296649793 ∨
      webp_checked_get_le32_typed buf cur = 1179471425 ∨
      webp_checked_get_le32_typed buf cur = 1179211845 ∨
      webp_checked_get_le32_typed buf cur = 542133592) →
      webp_checked_webp_meta_rc_typed
        (webp_checked_handle_anmf_sub_typed buf cur aend flags vp8x_alpha fw fh seen_img alph_st fseen mt) = -8) ∧
    (cur = aend → (alph_st = 1 ∨ seen_img = 0) →
      webp_checked_webp_meta_rc_typed
        (webp_checked_scan_anmf_loop_typed buf cur aend flags vp8x_alpha fw fh mc chunks seen_img alph_st fseen mt rem hrem) = -8) ∧
    (cur ≠ aend → 0 < rem → aend - cur < 8 →
      webp_checked_webp_meta_rc_typed
        (webp_checked_scan_anmf_loop_typed buf cur aend flags vp8x_alpha fw fh mc chunks seen_img alph_st fseen mt rem hrem) = -3) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hneg
    unfold webp_checked_handle_anmf_sub_typed; dsimp only
    simp only [hneg, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-3) hmt]
  · intro hnxt ha1 hne
    unfold webp_checked_handle_anmf_sub_typed; dsimp only
    simp only [show ¬ (webp_checked_step_chunk_next_typed buf cur aend flags
                 (webp_checked_get_le32_typed buf (cur + 4)) < 0) by omega,
               ha1, decide_true, decide_eq_false_iff_not.mpr hne, Bool.not_false,
               Bool.true_and, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-8) hmt]
  · intro hnxt ha1 htag halpha0
    unfold webp_checked_handle_anmf_sub_typed; dsimp only
    simp only [show ¬ (webp_checked_step_chunk_next_typed buf cur aend flags
                 (webp_checked_get_le32_typed buf (cur + 4)) < 0) by omega,
               decide_eq_false_iff_not.mpr ha1, Bool.false_and, Bool.false_eq_true,
               htag, halpha0, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-7) hmt]
  · intro hnxt htag
    dsimp only
    intro hbad
    unfold webp_checked_handle_anmf_sub_typed; dsimp only
    simp only [show ¬ (webp_checked_step_chunk_next_typed buf cur aend flags
                 (webp_checked_get_le32_typed buf (cur + 4)) < 0) by omega,
               htag, decide_true, Bool.not_true, Bool.and_false, Bool.false_eq_true,
               show ¬ ((540561494 : Int) = 1213221953) by omega, ↓reduceDIte]
    have hc : ((!decide (seen_img = 0)) ||
               decide (webp_checked_vp8_parse_wh_typed buf (cur + 8) (webp_checked_get_le32_typed buf (cur + 4)) < 0) ||
               !decide (aFxShrInt (webp_checked_vp8_parse_wh_typed buf (cur + 8) (webp_checked_get_le32_typed buf (cur + 4))) 15 = fw) ||
               !decide (aFxAndInt (webp_checked_vp8_parse_wh_typed buf (cur + 8) (webp_checked_get_le32_typed buf (cur + 4))) 32767 = fh)) = true := by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
      rcases hbad with h1 | h2 | h3 | h4
      · exact Or.inl (Or.inl (Or.inl h1))
      · exact Or.inl (Or.inl (Or.inr h2))
      · exact Or.inl (Or.inr h3)
      · exact Or.inr h4
    simp only [hc, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-8) hmt]
  · intro hnxt htag hsi halph
    dsimp only
    intro hwha hfw hfh ha1 hva0
    unfold webp_checked_handle_anmf_sub_typed; dsimp only
    simp only [show ¬ (webp_checked_step_chunk_next_typed buf cur aend flags
                 (webp_checked_get_le32_typed buf (cur + 4)) < 0) by omega,
               halph, show ¬ ((0 : Int) = 1) by omega, decide_false, Bool.false_and,
               Bool.false_eq_true, htag,
               show ¬ ((1278758998 : Int) = 1213221953) by omega,
               show ¬ ((1278758998 : Int) = 540561494) by omega,
               hsi, decide_true, Bool.not_true,
               show ¬ (webp_checked_vp8l_parse_wha_typed buf (cur + 8)
                         (webp_checked_get_le32_typed buf (cur + 4)) < 0) by omega,
               hfw, hfh, Bool.false_or, ha1, hva0, Bool.true_and, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-7) hmt]
  · intro hnxt ha1 htop
    unfold webp_checked_handle_anmf_sub_typed; dsimp only
    have hne1 : webp_checked_get_le32_typed buf cur ≠ 1213221953 := by omega
    have hne2 : webp_checked_get_le32_typed buf cur ≠ 540561494 := by omega
    have hne3 : webp_checked_get_le32_typed buf cur ≠ 1278758998 := by omega
    have hcond : (decide (webp_checked_get_le32_typed buf cur = 1480085590) ||
                  decide (webp_checked_get_le32_typed buf cur = 1346585417) ||
                  decide (webp_checked_get_le32_typed buf cur = 1296649793) ||
                  decide (webp_checked_get_le32_typed buf cur = 1179471425) ||
                  decide (webp_checked_get_le32_typed buf cur = 1179211845) ||
                  decide (webp_checked_get_le32_typed buf cur = 542133592)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases htop with h | h | h | h | h | h
      · exact Or.inl (Or.inl (Or.inl (Or.inl (Or.inl h))))
      · exact Or.inl (Or.inl (Or.inl (Or.inl (Or.inr h))))
      · exact Or.inl (Or.inl (Or.inl (Or.inr h)))
      · exact Or.inl (Or.inl (Or.inr h))
      · exact Or.inl (Or.inr h)
      · exact Or.inr h
    simp only [show ¬ (webp_checked_step_chunk_next_typed buf cur aend flags
                 (webp_checked_get_le32_typed buf (cur + 4)) < 0) by omega,
               decide_eq_false_iff_not.mpr ha1, Bool.false_and, Bool.false_eq_true,
               hne1, hne2, hne3, hcond, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-8) hmt]
  · intro heq hbad
    unfold webp_checked_scan_anmf_loop_typed
    simp only [heq, ↓reduceDIte]
    have hc : (decide (alph_st = 1) || decide (seen_img = 0)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
    simp only [hc, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-8) hmt]
  · intro hne hpos hlt
    unfold webp_checked_scan_anmf_loop_typed
    simp only [hne, show ¬ (rem ≤ 0) by omega, hlt, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-3) hmt]

/-- Universal Theorem 15: overflow-free 61-bit dimension, pixel, total-pixel, and frame
    bomb caps (`-9`) via `div-pos` exact multiplication equivalence across `validate-vp8x`,
    `handle-vp8x-still`, and `handle-anmf-chunk`. -/
theorem webp_bomb_caps_overflow_free_universal
    (buf mt : List Int) (data sz nxt riff_end end_ flags md mp mf mtp mc fseen : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt)
    (hmp0 : 0 ≤ mp) (hmtp0 : 0 ≤ mtp) :
    (∀ (a b cap : Int), 0 < a → 0 ≤ b → 0 ≤ cap →
      (b > webp_checked_div_pos_typed cap a ↔ a * b > cap)) ∧
    (let fl := webp_checked_get_u8_typed buf data
     let rsv := aFxAndInt fl 193 + webp_checked_get_u8_typed buf (data + 1) +
                webp_checked_get_u8_typed buf (data + 2) + webp_checked_get_u8_typed buf (data + 3)
     let cw := webp_checked_get_le24_typed buf (data + 4) + 1
     let ch := webp_checked_get_le24_typed buf (data + 7) + 1
     (rsv = 0 → cw * ch ≤ 4294967295 →
      (cw > md ∨ ch > md ∨ cw * ch > mp) →
      webp_checked_webp_meta_rc_typed
        (webp_checked_validate_vp8x_typed buf data 10 nxt riff_end end_ flags md mp mf mtp mc fseen mt) = -9)) ∧
    (∀ (cw ch st frames tpx : Int),
      0 < cw → 0 < ch →
      aFxAndInt st 16 = 0 → aFxAndInt st 6144 = 0 →
      let wh := webp_checked_vp8_parse_wh_typed buf data sz
      0 ≤ wh → aFxShrInt wh 15 = cw → aFxAndInt wh 32767 = ch →
      (mf < 1 ∨ cw * ch > mtp) →
      webp_checked_webp_meta_rc_typed
        (webp_checked_handle_vp8x_still_typed buf 540561494 data sz cw ch mf mtp st frames tpx fseen mt) = -9) := by
  have hgt_iff : ∀ (a b cap : Int), 0 < a → 0 ≤ b → 0 ≤ cap →
      (b > webp_checked_div_pos_typed cap a ↔ a * b > cap) := by
    intro a b cap ha hb hcap
    have hle := div_pos_mul_le_iff a b cap ha hb hcap
    omega
  refine ⟨hgt_iff, ?_, ?_⟩
  · dsimp only
    intro hrsv h4g hbomb
    have hcw : 0 < webp_checked_get_le24_typed buf (data + 4) + 1 := by
      have := get_le24_nonneg buf (data + 4); omega
    have hch : 0 ≤ webp_checked_get_le24_typed buf (data + 7) + 1 := by
      have := get_le24_nonneg buf (data + 7); omega
    have h4g' : ¬ (webp_checked_get_le24_typed buf (data + 7) + 1 >
        webp_checked_div_pos_typed 4294967295 (webp_checked_get_le24_typed buf (data + 4) + 1)) := by
      rw [hgt_iff _ _ _ hcw hch (by omega)]; omega
    unfold webp_checked_validate_vp8x_typed
    simp only [decide_true, Bool.not_true, Bool.false_eq_true, hrsv, h4g', ↓reduceDIte]
    have hc : (if _h : webp_checked_get_le24_typed buf (data + 4) + 1 > md then true
      else if _h : webp_checked_get_le24_typed buf (data + 7) + 1 > md then true
      else decide (webp_checked_get_le24_typed buf (data + 7) + 1 >
                   webp_checked_div_pos_typed mp (webp_checked_get_le24_typed buf (data + 4) + 1))) = true := by
      rcases hbomb with h1 | h2 | h3
      · simp only [h1, ↓reduceDIte]
      · split; · rfl
        simp only [h2, ↓reduceDIte]
      · split; · rfl
        split; · rfl
        simp only [decide_eq_true_eq]
        exact (hgt_iff _ _ _ hcw hch hmp0).mpr h3
    simp only [hc, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-9) hmt]
  · intro cw ch st frames tpx hcw hch h16 h6144
    dsimp only
    intro hwh hwx hhy hbomb
    unfold webp_checked_handle_vp8x_still_typed
    simp only [show ¬ ((540561494 : Int) = 1213221953) by omega, h16, h6144, decide_true,
               Bool.not_true, Bool.false_or, Bool.false_eq_true,
               show ¬ (webp_checked_vp8_parse_wh_typed buf data sz < 0) by omega,
               hwx, hhy, ↓reduceDIte]
    have hc : (if _h : mf < 1 then true
               else decide (ch > webp_checked_div_pos_typed mtp cw)) = true := by
      rcases hbomb with h1 | h2
      · simp only [h1, ↓reduceDIte]
      · split; · rfl
        simp only [decide_eq_true_eq]
        exact (hgt_iff cw ch mtp hcw (by omega) hmtp0).mpr h2
    simp only [hc, ↓reduceDIte]
    rw [meta_fail_rc_typed mt (-9) hmt]

/-! ### Private Error-Hygiene & Meta-Independence Invariants -/

private def MetaHygiene (res : List Int) (mt : List Int) : Prop :=
  aI64VecLenTyped res = aI64VecLenTyped mt ∧
  (10 ≤ aI64VecLenTyped mt →
    webp_checked_webp_meta_rc_typed res < 0 →
    ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1)

private theorem meta_fail_hygiene (mt : List Int) (e : Int) :
    MetaHygiene (webp_checked_meta_fail_typed mt e) mt :=
  ⟨meta_fail_len mt e, fun hmt _ j hj1 hj10 => meta_fail_ref_tail mt e hmt j hj1 hj10⟩

private theorem meta_write_hygiene_nonneg (mt : List Int)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) (hs0 : 0 ≤ s0) :
    MetaHygiene (webp_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) mt :=
  ⟨meta_write_len mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9, fun hmt hlt => by
    rw [meta_write_rc mt hmt] at hlt; omega⟩

private theorem put_i64_rc_nonneg_hygiene (mt : List Int) (s0 : Int) (hs0 : 0 ≤ s0)
    (k1 v1 k2 v2 k3 v3 : Int) (hk1 : k1 ≠ 0) (hk2 : k2 ≠ 0) (hk3 : k3 ≠ 0) :
    MetaHygiene
      (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed (webp_checked_put_i64_typed mt 0 s0) k1 v1) k2 v2) k3 v3)
      mt := by
  refine ⟨by repeat rw [put_i64_len], fun hmt hlt => ?_⟩
  rw [meta_rc_in_bounds _ (by simp only [put_i64_len]; omega)] at hlt
  rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega),
      put_i64_ref_ne _ _ _ _ (by omega) (by omega),
      put_i64_ref_ne _ _ _ _ (by omega) (by omega),
      put_i64_ref_same _ _ _ (by omega) (by omega)] at hlt
  omega

private theorem handle_anmf_sub_inv
    (buf mt : List Int) (cur aend flags vp8x_alpha fw fh seen_img alph_st fseen : Int) :
    let res := webp_checked_handle_anmf_sub_typed buf cur aend flags vp8x_alpha fw fh seen_img alph_st fseen mt
    MetaHygiene res mt ∧
    (10 ≤ aI64VecLenTyped mt → ∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
      let res2 := webp_checked_handle_anmf_sub_typed buf cur aend flags vp8x_alpha fw fh seen_img alph_st fseen mt2
      webp_checked_webp_meta_rc_typed res = webp_checked_webp_meta_rc_typed res2 ∧
      (webp_checked_webp_meta_rc_typed res < 0 →
        ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped res j = aI64VecRefTyped res2 j) ∧
      (0 ≤ webp_checked_webp_meta_rc_typed res →
        aI64VecRefTyped res 1 = aI64VecRefTyped res2 1 ∧
        aI64VecRefTyped res 2 = aI64VecRefTyped res2 2 ∧
        aI64VecRefTyped res 9 = aI64VecRefTyped res2 9)) := by
  dsimp only
  unfold webp_checked_handle_anmf_sub_typed; dsimp only
  have hfail : ∀ e : Int,
      MetaHygiene (webp_checked_meta_fail_typed mt e) mt ∧
      (10 ≤ aI64VecLenTyped mt → ∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
        webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) =
          webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt2 e) ∧
        (webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) < 0 →
          ∀ j : Int, 0 ≤ j → j < 10 →
            aI64VecRefTyped (webp_checked_meta_fail_typed mt e) j =
            aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) j) ∧
        (0 ≤ webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) →
          aI64VecRefTyped (webp_checked_meta_fail_typed mt e) 1 =
            aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) 1 ∧
          aI64VecRefTyped (webp_checked_meta_fail_typed mt e) 2 =
            aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) 2 ∧
          aI64VecRefTyped (webp_checked_meta_fail_typed mt e) 9 =
            aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) 9)) := by
    intro e
    refine ⟨meta_fail_hygiene mt e, fun hmt mt2 hmt2 => ⟨?_, ?_, ?_⟩⟩
    · rw [meta_fail_rc_typed mt e hmt, meta_fail_rc_typed mt2 e hmt2]
    · intro _ j hj0 hj10
      unfold webp_checked_meta_fail_typed
      rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
          meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
    · intro _
      unfold webp_checked_meta_fail_typed
      refine ⟨?_, ?_, ?_⟩
      all_goals
        rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ _ (by omega) (by omega),
            meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ _ (by omega) (by omega)]
  have hok : ∀ (s0 s1 s2 s9 : Int), 0 ≤ s0 →
      MetaHygiene (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed mt 0 s0) 1 s1) 2 s2) 9 s9) mt ∧
      (10 ≤ aI64VecLenTyped mt → ∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
        let r1 := webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed (webp_checked_put_i64_typed mt 0 s0) 1 s1) 2 s2) 9 s9
        let r2 := webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed (webp_checked_put_i64_typed mt2 0 s0) 1 s1) 2 s2) 9 s9
        webp_checked_webp_meta_rc_typed r1 = webp_checked_webp_meta_rc_typed r2 ∧
        (webp_checked_webp_meta_rc_typed r1 < 0 →
          ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped r1 j = aI64VecRefTyped r2 j) ∧
        (0 ≤ webp_checked_webp_meta_rc_typed r1 →
          aI64VecRefTyped r1 1 = aI64VecRefTyped r2 1 ∧
          aI64VecRefTyped r1 2 = aI64VecRefTyped r2 2 ∧
          aI64VecRefTyped r1 9 = aI64VecRefTyped r2 9)) := by
    intro s0 s1 s2 s9 hs0
    refine ⟨put_i64_rc_nonneg_hygiene mt s0 hs0 1 s1 2 s2 9 s9 (by omega) (by omega) (by omega),
            fun hmt mt2 hmt2 => ?_⟩
    dsimp only
    have hrc1 : webp_checked_webp_meta_rc_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed (webp_checked_put_i64_typed mt 0 s0) 1 s1) 2 s2) 9 s9) = s0 := by
      rw [meta_rc_in_bounds _ (by simp only [put_i64_len]; omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by omega)]
    have hrc2 : webp_checked_webp_meta_rc_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed (webp_checked_put_i64_typed mt2 0 s0) 1 s1) 2 s2) 9 s9) = s0 := by
      rw [meta_rc_in_bounds _ (by simp only [put_i64_len]; omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by omega)]
    refine ⟨by rw [hrc1, hrc2], fun hlt => by omega, fun _ => ⟨?_, ?_, ?_⟩⟩
    · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by rw [put_i64_len]; omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by rw [put_i64_len]; omega)]
    · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    · rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega),
          put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
  generalize hnxt_v : webp_checked_step_chunk_next_typed buf cur aend flags (webp_checked_get_le32_typed buf (cur + 4)) = nxt_v
  generalize hfs1_v : (if _h : (webp_checked_get_le32_typed buf (cur + 4)).fmod 2 = 1 then aFxOrInt fseen 64 else fseen) = fs1_v
  by_cases h0 : nxt_v < 0
  · simp only [h0, ↓reduceDIte]; exact hfail (-3)
  simp only [h0, ↓reduceDIte]
  by_cases h1 : (decide (alph_st = 1) && !decide (webp_checked_get_le32_typed buf cur = 540561494)) = true
  · simp only [h1, ↓reduceDIte]; exact hfail (-8)
  simp only [h1, Bool.false_eq_true, ↓reduceDIte]
  by_cases h2 : webp_checked_get_le32_typed buf cur = 1213221953
  · simp only [h2, ↓reduceDIte]
    by_cases h2a : vp8x_alpha = 0
    · simp only [h2a, ↓reduceDIte]; exact hfail (-7)
    simp only [h2a, ↓reduceDIte]
    by_cases h2b : (if _h : (!decide (alph_st = 0)) = true then true
                    else if _h : (!decide (seen_img = 0)) = true then true
                    else !webp_checked_alph_hdr_ok_p_typed buf (cur + 8) (webp_checked_get_le32_typed buf (cur + 4)) fw fh) = true
    · simp only [h2b, ↓reduceDIte]; exact hfail (-8)
    · simp only [h2b, Bool.false_eq_true, ↓reduceDIte]; exact hok nxt_v 0 1 (aFxOrInt fs1_v 2) (by omega)
  simp only [h2, ↓reduceDIte]
  by_cases h3 : webp_checked_get_le32_typed buf cur = 540561494
  · simp only [h3, ↓reduceDIte]
    generalize hwh : webp_checked_vp8_parse_wh_typed buf (cur + 8) (webp_checked_get_le32_typed buf (cur + 4)) = wh
    by_cases h3b : ((!decide (seen_img = 0)) || decide (wh < 0) ||
                    !decide (aFxShrInt wh 15 = fw) || !decide (aFxAndInt wh 32767 = fh)) = true
    · simp only [h3b, ↓reduceDIte]; exact hfail (-8)
    · simp only [h3b, Bool.false_eq_true, ↓reduceDIte]
      exact hok nxt_v 1 (if _h : alph_st = 1 then 2 else 0) fs1_v (by omega)
  simp only [h3, ↓reduceDIte]
  by_cases h4 : webp_checked_get_le32_typed buf cur = 1278758998
  · simp only [h4, ↓reduceDIte]
    generalize hwha : webp_checked_vp8l_parse_wha_typed buf (cur + 8) (webp_checked_get_le32_typed buf (cur + 4)) = wha
    by_cases h4b : ((!decide (seen_img = 0)) || (!decide (alph_st = 0)) || decide (wha < 0) ||
                    !decide (aFxAndInt (aFxShrInt wha 15) 32767 = fw) ||
                    !decide (aFxAndInt wha 32767 = fh)) = true
    · simp only [h4b, ↓reduceDIte]; exact hfail (-8)
    simp only [h4b, Bool.false_eq_true, ↓reduceDIte]
    by_cases h4c : (decide (aFxShrInt wha 30 = 1) && decide (vp8x_alpha = 0)) = true
    · simp only [h4c, ↓reduceDIte]; exact hfail (-7)
    · simp only [h4c, Bool.false_eq_true, ↓reduceDIte]; exact hok nxt_v 2 0 fs1_v (by omega)
  simp only [h4, ↓reduceDIte]
  by_cases h4t : (decide (webp_checked_get_le32_typed buf cur = 1480085590) ||
                  decide (webp_checked_get_le32_typed buf cur = 1346585417) ||
                  decide (webp_checked_get_le32_typed buf cur = 1296649793) ||
                  decide (webp_checked_get_le32_typed buf cur = 1179471425) ||
                  decide (webp_checked_get_le32_typed buf cur = 1179211845) ||
                  decide (webp_checked_get_le32_typed buf cur = 542133592)) = true
  · simp only [h4t, ↓reduceDIte]; exact hfail (-8)
  simp only [h4t, Bool.false_eq_true, ↓reduceDIte]
  by_cases h5 : webp_checked_flag_set_p_typed flags 4 = true
  · simp only [h5, ↓reduceDIte]; exact hfail (-3)
  · simp only [h5, Bool.false_eq_true, ↓reduceDIte]; exact hok nxt_v seen_img alph_st (aFxOrInt fs1_v 32) (by omega)

private theorem scan_anmf_loop_inv
    (buf : List Int) (cur aend flags vp8x_alpha fw fh mc chunks seen_img alph_st fseen : Int)
    (mt : List Int) (rem : Int) (hrem : rem ≥ 0) :
    let res := webp_checked_scan_anmf_loop_typed buf cur aend flags vp8x_alpha fw fh mc chunks seen_img alph_st fseen mt rem hrem
    MetaHygiene res mt ∧
    (10 ≤ aI64VecLenTyped mt → ∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
      let res2 := webp_checked_scan_anmf_loop_typed buf cur aend flags vp8x_alpha fw fh mc chunks seen_img alph_st fseen mt2 rem hrem
      webp_checked_webp_meta_rc_typed res = webp_checked_webp_meta_rc_typed res2 ∧
      (webp_checked_webp_meta_rc_typed res < 0 →
        ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped res j = aI64VecRefTyped res2 j) ∧
      (0 ≤ webp_checked_webp_meta_rc_typed res →
        aI64VecRefTyped res 5 = aI64VecRefTyped res2 5 ∧
        aI64VecRefTyped res 9 = aI64VecRefTyped res2 9)) := by
  fun_induction webp_checked_scan_anmf_loop_typed buf cur aend flags vp8x_alpha fw fh mc chunks seen_img alph_st fseen mt rem hrem
  · rename_i chunks1 seen1 alph1 fseen1 mt1 rem1 _ hbad
    refine ⟨meta_fail_hygiene mt1 (-8), fun hmt mt2 hmt2 => ?_⟩
    unfold webp_checked_scan_anmf_loop_typed
    simp only [hbad, ↓reduceDIte]
    refine ⟨by rw [meta_fail_rc_typed mt1 (-8) hmt, meta_fail_rc_typed mt2 (-8) hmt2],
            fun _ j hj0 hj10 => by
              unfold webp_checked_meta_fail_typed
              rw [meta_write_ref mt1 hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
                  meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10],
            fun hge => by rw [meta_fail_rc_typed mt1 (-8) hmt] at hge; omega⟩
  · rename_i chunks1 seen1 alph1 fseen1 mt1 rem1 _ hok
    refine ⟨⟨by repeat rw [put_i64_len], fun hmt hlt => by
      rw [meta_rc_in_bounds _ (by simp only [put_i64_len]; omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by omega)] at hlt; omega⟩, fun hmt mt2 hmt2 => ?_⟩
    unfold webp_checked_scan_anmf_loop_typed
    simp only [hok, Bool.false_eq_true, ↓reduceDIte]
    have hrc1 : webp_checked_webp_meta_rc_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed mt1 0 0) 5 chunks1) 9 fseen1) = 0 := by
      rw [meta_rc_in_bounds _ (by simp only [put_i64_len]; omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by omega)]
    have hrc2 : webp_checked_webp_meta_rc_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed mt2 0 0) 5 chunks1) 9 fseen1) = 0 := by
      rw [meta_rc_in_bounds _ (by simp only [put_i64_len]; omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by omega)]
    refine ⟨by rw [hrc1, hrc2], fun hlt => by omega, fun _ => ⟨?_, ?_⟩⟩
    · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by rw [put_i64_len]; omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by rw [put_i64_len]; omega)]
    · rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega),
          put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
  · rename_i cur1 chunks1 seen1 alph1 fseen1 mt1 rem1 _ hne hle
    refine ⟨meta_fail_hygiene mt1 (-3), fun hmt mt2 hmt2 => ?_⟩
    unfold webp_checked_scan_anmf_loop_typed
    simp only [hne, hle, ↓reduceDIte]
    refine ⟨by rw [meta_fail_rc_typed mt1 (-3) hmt, meta_fail_rc_typed mt2 (-3) hmt2],
            fun _ j hj0 hj10 => by
              unfold webp_checked_meta_fail_typed
              rw [meta_write_ref mt1 hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
                  meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10],
            fun hge => by rw [meta_fail_rc_typed mt1 (-3) hmt] at hge; omega⟩
  · rename_i cur1 chunks1 seen1 alph1 fseen1 mt1 rem1 _ hne hgt hlt8
    refine ⟨meta_fail_hygiene mt1 (-3), fun hmt mt2 hmt2 => ?_⟩
    unfold webp_checked_scan_anmf_loop_typed
    simp only [hne, hgt, hlt8, ↓reduceDIte]
    refine ⟨by rw [meta_fail_rc_typed mt1 (-3) hmt, meta_fail_rc_typed mt2 (-3) hmt2],
            fun _ j hj0 hj10 => by
              unfold webp_checked_meta_fail_typed
              rw [meta_write_ref mt1 hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
                  meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10],
            fun hge => by rw [meta_fail_rc_typed mt1 (-3) hmt] at hge; omega⟩
  · rename_i cur1 chunks1 seen1 alph1 fseen1 mt1 rem1 _ hne hgt hge8 hcap
    refine ⟨meta_fail_hygiene mt1 (-10), fun hmt mt2 hmt2 => ?_⟩
    unfold webp_checked_scan_anmf_loop_typed
    simp only [hne, hgt, hge8, hcap, ↓reduceDIte]
    refine ⟨by rw [meta_fail_rc_typed mt1 (-10) hmt, meta_fail_rc_typed mt2 (-10) hmt2],
            fun _ j hj0 hj10 => by
              unfold webp_checked_meta_fail_typed
              rw [meta_write_ref mt1 hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
                  meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10],
            fun hge => by rw [meta_fail_rc_typed mt1 (-10) hmt] at hge; omega⟩
  · rename_i cur1 chunks1 seen1 alph1 fseen1 mt1 rem1 _ hne hgt hge8 hncap m1 nxt hneg
    have hsub := handle_anmf_sub_inv buf mt1 cur1 aend flags vp8x_alpha fw fh seen1 alph1 fseen1
    refine ⟨hsub.1, fun hmt mt2 hmt2 => ?_⟩
    have hsub2 := hsub.2 hmt mt2 hmt2
    have hneg' : webp_checked_webp_meta_rc_typed
        (webp_checked_handle_anmf_sub_typed buf cur1 aend flags vp8x_alpha fw fh seen1 alph1 fseen1 mt1) < 0 := hneg
    have hneg2 : webp_checked_webp_meta_rc_typed
        (webp_checked_handle_anmf_sub_typed buf cur1 aend flags vp8x_alpha fw fh seen1 alph1 fseen1 mt2) < 0 := by
      rw [← hsub2.1]; exact hneg'
    unfold webp_checked_scan_anmf_loop_typed
    simp only [hne, hgt, hge8, hncap, hneg2, ↓reduceDIte]
    exact ⟨hsub2.1, fun _ => hsub2.2.1 hneg', fun hge => by change 0 ≤ webp_checked_webp_meta_rc_typed (webp_checked_handle_anmf_sub_typed buf cur1 aend flags vp8x_alpha fw fh seen1 alph1 fseen1 mt1) at hge; omega⟩
  · rename_i cur1 chunks1 seen1 alph1 fseen1 mt1 rem1 _ hne hgt hge8 hncap m1 nxt hpos _ _ _ ni na nfs ih
    have hsub := handle_anmf_sub_inv buf mt1 cur1 aend flags vp8x_alpha fw fh seen1 alph1 fseen1
    refine ⟨⟨by rw [ih.1.1, hsub.1.1], fun hmt => ih.1.2 (by rw [hsub.1.1]; omega)⟩, fun hmt mt2 hmt2 => ?_⟩
    have hsub2 := hsub.2 hmt mt2 hmt2
    have hpos' : ¬ (webp_checked_webp_meta_rc_typed
        (webp_checked_handle_anmf_sub_typed buf cur1 aend flags vp8x_alpha fw fh seen1 alph1 fseen1 mt1) < 0) := hpos
    have hpos2 : ¬ (webp_checked_webp_meta_rc_typed
        (webp_checked_handle_anmf_sub_typed buf cur1 aend flags vp8x_alpha fw fh seen1 alph1 fseen1 mt2) < 0) := by
      rw [← hsub2.1]; exact hpos'
    have hm1_len : 10 ≤ aI64VecLenTyped m1 := by rw [hsub.1.1]; omega
    have hm2_len : 10 ≤ aI64VecLenTyped (webp_checked_handle_anmf_sub_typed buf cur1 aend flags vp8x_alpha fw fh seen1 alph1 fseen1 mt2) := by
      rw [(handle_anmf_sub_inv buf mt2 cur1 aend flags vp8x_alpha fw fh seen1 alph1 fseen1).1.1]; omega
    have hslots := hsub2.2.2 (by omega)
    have hih := ih.2 hm1_len (webp_checked_handle_anmf_sub_typed buf cur1 aend flags vp8x_alpha fw fh seen1 alph1 fseen1 mt2) hm2_len
    have hget1 : webp_checked_get_i64_typed m1 1 =
        webp_checked_get_i64_typed (webp_checked_handle_anmf_sub_typed buf cur1 aend flags vp8x_alpha fw fh seen1 alph1 fseen1 mt2) 1 := by
      rw [get_i64_in_bounds _ 1 (by omega) (by omega), get_i64_in_bounds _ 1 (by omega) (by omega)]; exact hslots.1
    have hget2 : webp_checked_get_i64_typed m1 2 =
        webp_checked_get_i64_typed (webp_checked_handle_anmf_sub_typed buf cur1 aend flags vp8x_alpha fw fh seen1 alph1 fseen1 mt2) 2 := by
      rw [get_i64_in_bounds _ 2 (by omega) (by omega), get_i64_in_bounds _ 2 (by omega) (by omega)]; exact hslots.2.1
    have hget9 : webp_checked_get_i64_typed m1 9 =
        webp_checked_get_i64_typed (webp_checked_handle_anmf_sub_typed buf cur1 aend flags vp8x_alpha fw fh seen1 alph1 fseen1 mt2) 9 := by
      rw [get_i64_in_bounds _ 9 (by omega) (by omega), get_i64_in_bounds _ 9 (by omega) (by omega)]; exact hslots.2.2
    have hstep2 : webp_checked_scan_anmf_loop_typed buf cur1 aend flags vp8x_alpha fw fh mc chunks1 seen1 alph1 fseen1 mt2 rem1 ‹_› =
        webp_checked_scan_anmf_loop_typed buf nxt aend flags vp8x_alpha fw fh mc (chunks1 + 1) ni na nfs
          (webp_checked_handle_anmf_sub_typed buf cur1 aend flags vp8x_alpha fw fh seen1 alph1 fseen1 mt2) (rem1 - 1) (by omega) := by
      conv => lhs; rw [webp_checked_scan_anmf_loop_typed]
      simp only [hne, hgt, hge8, hncap, hpos2, hpos', ← hsub2.1, ← hget1, ← hget2, ← hget9, ↓reduceDIte]
      rfl
    dsimp only
    rw [hstep2]
    exact hih

private theorem handle_anmf_chunk_inv
    (buf mt : List Int) (data sz flags vp8x_alpha cw ch mf mtp mc frames chunks tpx fseen : Int) :
    let res := webp_checked_handle_anmf_chunk_typed buf data sz flags vp8x_alpha cw ch mf mtp mc frames chunks tpx fseen mt
    MetaHygiene res mt ∧
    (10 ≤ aI64VecLenTyped mt → ∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
      let res2 := webp_checked_handle_anmf_chunk_typed buf data sz flags vp8x_alpha cw ch mf mtp mc frames chunks tpx fseen mt2
      webp_checked_webp_meta_rc_typed res = webp_checked_webp_meta_rc_typed res2 ∧
      (webp_checked_webp_meta_rc_typed res < 0 →
        ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped res j = aI64VecRefTyped res2 j) ∧
      (0 ≤ webp_checked_webp_meta_rc_typed res →
        aI64VecRefTyped res 4 = aI64VecRefTyped res2 4 ∧
        aI64VecRefTyped res 5 = aI64VecRefTyped res2 5 ∧
        aI64VecRefTyped res 6 = aI64VecRefTyped res2 6 ∧
        aI64VecRefTyped res 9 = aI64VecRefTyped res2 9)) := by
  dsimp only
  unfold webp_checked_handle_anmf_chunk_typed
  have hfail : ∀ e : Int,
      MetaHygiene (webp_checked_meta_fail_typed mt e) mt ∧
      (10 ≤ aI64VecLenTyped mt → ∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
        webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) =
          webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt2 e) ∧
        (webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) < 0 →
          ∀ j : Int, 0 ≤ j → j < 10 →
            aI64VecRefTyped (webp_checked_meta_fail_typed mt e) j =
            aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) j) ∧
        (0 ≤ webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) →
          aI64VecRefTyped (webp_checked_meta_fail_typed mt e) 4 = aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) 4 ∧
          aI64VecRefTyped (webp_checked_meta_fail_typed mt e) 5 = aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) 5 ∧
          aI64VecRefTyped (webp_checked_meta_fail_typed mt e) 6 = aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) 6 ∧
          aI64VecRefTyped (webp_checked_meta_fail_typed mt e) 9 = aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) 9)) := by
    intro e
    refine ⟨meta_fail_hygiene mt e, fun hmt mt2 hmt2 =>
      ⟨by rw [meta_fail_rc_typed mt e hmt, meta_fail_rc_typed mt2 e hmt2],
       fun _ j hj0 hj10 => by
         unfold webp_checked_meta_fail_typed
         rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
             meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10],
       fun _ => by
         unfold webp_checked_meta_fail_typed
         refine ⟨?_, ?_, ?_, ?_⟩
         all_goals
           rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ _ (by omega) (by omega),
               meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ _ (by omega) (by omega)]⟩⟩
  by_cases h0 : sz < 16
  · simp only [h0, ↓reduceDIte]; exact hfail (-8)
  simp only [h0, ↓reduceDIte]
  by_cases h1 : (!decide (aFxAndInt (webp_checked_get_u8_typed buf (data + 15)) 252 = 0)) = true
  · simp only [h1, ↓reduceDIte]; exact hfail (-8)
  simp only [h1, Bool.false_eq_true, ↓reduceDIte]
  by_cases h2 : (decide (webp_checked_get_le24_typed buf data * 2 + (webp_checked_get_le24_typed buf (data + 6) + 1) > cw) ||
                 decide (webp_checked_get_le24_typed buf (data + 3) * 2 + (webp_checked_get_le24_typed buf (data + 9) + 1) > ch)) = true
  · simp only [h2, ↓reduceDIte]; exact hfail (-8)
  simp only [h2, Bool.false_eq_true, ↓reduceDIte]
  by_cases h3 : frames ≥ mf
  · simp only [h3, ↓reduceDIte]; exact hfail (-9)
  simp only [h3, ↓reduceDIte]
  by_cases h4 : webp_checked_get_le24_typed buf (data + 9) + 1 >
      webp_checked_div_pos_typed (mtp - tpx) (webp_checked_get_le24_typed buf (data + 6) + 1)
  · simp only [h4, ↓reduceDIte]; exact hfail (-9)
  simp only [h4, ↓reduceDIte]
  by_cases h5 : data + 16 > data + sz
  · simp only [h5, ↓reduceDIte]; exact hfail (-3)
  simp only [h5, ↓reduceDIte]
  have hsc := scan_anmf_loop_inv buf (data + 16) (data + sz) flags vp8x_alpha
    (webp_checked_get_le24_typed buf (data + 6) + 1) (webp_checked_get_le24_typed buf (data + 9) + 1)
    mc chunks 0 0 fseen mt ((data + sz - (data + 16)) + 1) (by omega)
  by_cases hneg : webp_checked_webp_meta_rc_typed
      (webp_checked_scan_anmf_loop_typed buf (data + 16) (data + sz) flags vp8x_alpha
        (webp_checked_get_le24_typed buf (data + 6) + 1) (webp_checked_get_le24_typed buf (data + 9) + 1)
        mc chunks 0 0 fseen mt ((data + sz - (data + 16)) + 1) (by omega)) < 0
  · simp only [hneg, ↓reduceDIte]
    refine ⟨hsc.1, fun hmt mt2 hmt2 => ?_⟩
    have hsc2 := hsc.2 hmt mt2 hmt2
    simp only [show webp_checked_webp_meta_rc_typed
      (webp_checked_scan_anmf_loop_typed buf (data + 16) (data + sz) flags vp8x_alpha
        (webp_checked_get_le24_typed buf (data + 6) + 1) (webp_checked_get_le24_typed buf (data + 9) + 1)
        mc chunks 0 0 fseen mt2 ((data + sz - (data + 16)) + 1) (by omega)) < 0 by omega, ↓reduceDIte]
    exact ⟨hsc2.1, fun _ => hsc2.2.1 hneg, fun hge => by omega⟩
  · simp only [hneg, ↓reduceDIte]
    refine ⟨⟨by simp only [put_i64_len]; exact hsc.1.1, fun hmt hlt => ?_⟩, fun hmt mt2 hmt2 => ?_⟩
    · rw [meta_rc_in_bounds _ (by simp only [put_i64_len]; rw [hsc.1.1]; omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          ← meta_rc_in_bounds _ (by rw [hsc.1.1]; omega)] at hlt
      omega
    · have hsc2 := hsc.2 hmt mt2 hmt2
      have hlen1 : 10 ≤ aI64VecLenTyped (webp_checked_scan_anmf_loop_typed buf (data + 16) (data + sz) flags vp8x_alpha
        (webp_checked_get_le24_typed buf (data + 6) + 1) (webp_checked_get_le24_typed buf (data + 9) + 1)
        mc chunks 0 0 fseen mt ((data + sz - (data + 16)) + 1) (by omega)) := by rw [hsc.1.1]; omega
      have hlen2 : 10 ≤ aI64VecLenTyped (webp_checked_scan_anmf_loop_typed buf (data + 16) (data + sz) flags vp8x_alpha
        (webp_checked_get_le24_typed buf (data + 6) + 1) (webp_checked_get_le24_typed buf (data + 9) + 1)
        mc chunks 0 0 fseen mt2 ((data + sz - (data + 16)) + 1) (by omega)) := by
        rw [(scan_anmf_loop_inv buf (data + 16) (data + sz) flags vp8x_alpha
          (webp_checked_get_le24_typed buf (data + 6) + 1) (webp_checked_get_le24_typed buf (data + 9) + 1)
          mc chunks 0 0 fseen mt2 ((data + sz - (data + 16)) + 1) (by omega)).1.1]; omega
      simp only [show ¬ (webp_checked_webp_meta_rc_typed
        (webp_checked_scan_anmf_loop_typed buf (data + 16) (data + sz) flags vp8x_alpha
          (webp_checked_get_le24_typed buf (data + 6) + 1) (webp_checked_get_le24_typed buf (data + 9) + 1)
          mc chunks 0 0 fseen mt2 ((data + sz - (data + 16)) + 1) (by omega)) < 0) by omega, ↓reduceDIte]
      have hrc1 : webp_checked_webp_meta_rc_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_scan_anmf_loop_typed buf (data + 16) (data + sz) flags vp8x_alpha
            (webp_checked_get_le24_typed buf (data + 6) + 1) (webp_checked_get_le24_typed buf (data + 9) + 1)
            mc chunks 0 0 fseen mt ((data + sz - (data + 16)) + 1) (by omega)) 4 (frames + 1)) 6
          (tpx + (webp_checked_get_le24_typed buf (data + 6) + 1) * (webp_checked_get_le24_typed buf (data + 9) + 1))) =
          webp_checked_webp_meta_rc_typed (webp_checked_scan_anmf_loop_typed buf (data + 16) (data + sz) flags vp8x_alpha
            (webp_checked_get_le24_typed buf (data + 6) + 1) (webp_checked_get_le24_typed buf (data + 9) + 1)
            mc chunks 0 0 fseen mt ((data + sz - (data + 16)) + 1) (by omega)) := by
        rw [meta_rc_in_bounds _ (by simp only [put_i64_len]; omega),
            put_i64_ref_ne _ _ _ _ (by omega) (by omega),
            put_i64_ref_ne _ _ _ _ (by omega) (by omega),
            ← meta_rc_in_bounds _ hlen1]
      have hrc2 : webp_checked_webp_meta_rc_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_scan_anmf_loop_typed buf (data + 16) (data + sz) flags vp8x_alpha
            (webp_checked_get_le24_typed buf (data + 6) + 1) (webp_checked_get_le24_typed buf (data + 9) + 1)
            mc chunks 0 0 fseen mt2 ((data + sz - (data + 16)) + 1) (by omega)) 4 (frames + 1)) 6
          (tpx + (webp_checked_get_le24_typed buf (data + 6) + 1) * (webp_checked_get_le24_typed buf (data + 9) + 1))) =
          webp_checked_webp_meta_rc_typed (webp_checked_scan_anmf_loop_typed buf (data + 16) (data + sz) flags vp8x_alpha
            (webp_checked_get_le24_typed buf (data + 6) + 1) (webp_checked_get_le24_typed buf (data + 9) + 1)
            mc chunks 0 0 fseen mt2 ((data + sz - (data + 16)) + 1) (by omega)) := by
        rw [meta_rc_in_bounds _ (by simp only [put_i64_len]; omega),
            put_i64_ref_ne _ _ _ _ (by omega) (by omega),
            put_i64_ref_ne _ _ _ _ (by omega) (by omega),
            ← meta_rc_in_bounds _ hlen2]
      have hsl := hsc2.2.2 (by omega)
      refine ⟨by rw [hrc1, hrc2]; exact hsc2.1, fun hlt => by rw [hrc1] at hlt; omega, fun _ => ⟨?_, ?_, ?_, ?_⟩⟩
      · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_same _ _ _ (by omega) (by omega),
            put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_same _ _ _ (by omega) (by omega)]
      · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
            put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega)]
        exact hsl.1
      · rw [put_i64_ref_same _ _ _ (by omega) (by rw [put_i64_len]; omega),
            put_i64_ref_same _ _ _ (by omega) (by rw [put_i64_len]; omega)]
      · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
            put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega)]
        exact hsl.2

private theorem aFxWrap_small (n : Nat) (hn : n < 8192) :
    aFxWrap (Int.ofNat n) = Int.ofNat n := by
  unfold aFxWrap aFxModVal aFxHalf
  rw [Int.ofNat_eq_natCast]
  have h1 : Int.emod (n : Int) 2305843009213693952 = (n : Int) :=
    Int.emod_eq_of_lt (by omega) (by omega)
  dsimp only
  rw [h1]
  simp only [show ¬ ((n : Int) ≥ 1152921504606846976) by omega, ↓reduceIte]

private theorem aFxOrInt_small (a b : Int) (ha0 : 0 ≤ a) (ha1 : a < 8192)
    (hb0 : 0 ≤ b) (hb1 : b < 8192) :
    0 ≤ aFxOrInt a b ∧ aFxOrInt a b < 8192 := by
  unfold aFxOrInt
  have hmodA : Int.emod a aFxModVal = a := by
    unfold aFxModVal; exact Int.emod_eq_of_lt ha0 (by omega)
  have hmodB : Int.emod b aFxModVal = b := by
    unfold aFxModVal; exact Int.emod_eq_of_lt hb0 (by omega)
  rw [hmodA, hmodB]
  have hlt : (a.toNat ||| b.toNat) < 8192 :=
    Nat.or_lt_two_pow (n := 13) (by omega) (by omega)
  rw [aFxWrap_small _ hlt, Int.ofNat_eq_natCast]
  omega

private theorem aFxAndInt_small_left (a b : Int) (ha0 : 0 ≤ a) (ha1 : a < 8192) :
    0 ≤ aFxAndInt a b ∧ aFxAndInt a b < 8192 := by
  unfold aFxAndInt
  have hmodA : Int.emod a aFxModVal = a := by
    unfold aFxModVal; exact Int.emod_eq_of_lt ha0 (by omega)
  rw [hmodA]
  have hlt : (a.toNat &&& (Int.emod b aFxModVal).toNat) < 8192 :=
    Nat.lt_of_le_of_lt Nat.and_le_left (by omega)
  rw [aFxWrap_small _ hlt, Int.ofNat_eq_natCast]
  omega

private theorem handle_vp8x_still_inv
    (buf mt : List Int) (tag data sz cw ch mf mtp st frames tpx fseen : Int)
    (hst0 : 0 ≤ st) (hst1 : st < 8192) :
    let res := webp_checked_handle_vp8x_still_typed buf tag data sz cw ch mf mtp st frames tpx fseen mt
    aI64VecLenTyped res = aI64VecLenTyped mt ∧
    (10 ≤ aI64VecLenTyped mt →
      (webp_checked_webp_meta_rc_typed res < 0 →
        ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1) ∧
      (0 ≤ webp_checked_webp_meta_rc_typed res → webp_checked_webp_meta_rc_typed res < 8192) ∧
      (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
        let res2 := webp_checked_handle_vp8x_still_typed buf tag data sz cw ch mf mtp st frames tpx fseen mt2
        webp_checked_webp_meta_rc_typed res = webp_checked_webp_meta_rc_typed res2 ∧
        (webp_checked_webp_meta_rc_typed res < 0 →
          ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped res j = aI64VecRefTyped res2 j) ∧
        (0 ≤ webp_checked_webp_meta_rc_typed res →
          aI64VecRefTyped res 4 = aI64VecRefTyped res2 4 ∧
          aI64VecRefTyped res 6 = aI64VecRefTyped res2 6 ∧
          aI64VecRefTyped res 9 = aI64VecRefTyped res2 9))) := by
  dsimp only
  have hfail : ∀ e : Int, e < 0 →
      aI64VecLenTyped (webp_checked_meta_fail_typed mt e) = aI64VecLenTyped mt ∧
      (10 ≤ aI64VecLenTyped mt →
        (webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) < 0 →
          ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped (webp_checked_meta_fail_typed mt e) j = -1) ∧
        (0 ≤ webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) →
          webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) < 8192) ∧
        (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
          webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) =
            webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt2 e) ∧
          (webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) < 0 →
            ∀ j : Int, 0 ≤ j → j < 10 →
              aI64VecRefTyped (webp_checked_meta_fail_typed mt e) j =
              aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) j) ∧
          (0 ≤ webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) →
            aI64VecRefTyped (webp_checked_meta_fail_typed mt e) 4 = aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) 4 ∧
            aI64VecRefTyped (webp_checked_meta_fail_typed mt e) 6 = aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) 6 ∧
            aI64VecRefTyped (webp_checked_meta_fail_typed mt e) 9 = aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) 9))) := by
    intro e he
    refine ⟨meta_fail_len mt e, fun hmt => ⟨fun _ j hj1 hj10 => meta_fail_ref_tail mt e hmt j hj1 hj10,
      fun hge => by rw [meta_fail_rc_typed mt e hmt] at hge; omega,
      fun mt2 hmt2 => ⟨by rw [meta_fail_rc_typed mt e hmt, meta_fail_rc_typed mt2 e hmt2],
        fun _ j hj0 hj10 => by
          unfold webp_checked_meta_fail_typed
          rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
              meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10],
        fun hge => by rw [meta_fail_rc_typed mt e hmt] at hge; omega⟩⟩⟩
  have hok : ∀ (s0 s4 s6 s9 : Int), 0 ≤ s0 → s0 < 8192 →
      let r1 := webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed mt 0 s0) 4 s4) 6 s6) 9 s9
      aI64VecLenTyped r1 = aI64VecLenTyped mt ∧
      (10 ≤ aI64VecLenTyped mt →
        (webp_checked_webp_meta_rc_typed r1 < 0 →
          ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped r1 j = -1) ∧
        (0 ≤ webp_checked_webp_meta_rc_typed r1 → webp_checked_webp_meta_rc_typed r1 < 8192) ∧
        (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
          let r2 := webp_checked_put_i64_typed (webp_checked_put_i64_typed
            (webp_checked_put_i64_typed (webp_checked_put_i64_typed mt2 0 s0) 4 s4) 6 s6) 9 s9
          webp_checked_webp_meta_rc_typed r1 = webp_checked_webp_meta_rc_typed r2 ∧
          (webp_checked_webp_meta_rc_typed r1 < 0 →
            ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped r1 j = aI64VecRefTyped r2 j) ∧
          (0 ≤ webp_checked_webp_meta_rc_typed r1 →
            aI64VecRefTyped r1 4 = aI64VecRefTyped r2 4 ∧
            aI64VecRefTyped r1 6 = aI64VecRefTyped r2 6 ∧
            aI64VecRefTyped r1 9 = aI64VecRefTyped r2 9))) := by
    intro s0 s4 s6 s9 hs0 hs1
    dsimp only
    have hhy := put_i64_rc_nonneg_hygiene mt s0 hs0 4 s4 6 s6 9 s9 (by omega) (by omega) (by omega)
    refine ⟨hhy.1, fun hmt => ?_⟩
    have hrc1 : webp_checked_webp_meta_rc_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed mt 0 s0) 4 s4) 6 s6) 9 s9) = s0 := by
      rw [meta_rc_in_bounds _ (by simp only [put_i64_len]; omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_same _ _ _ (by omega) (by omega)]
    refine ⟨hhy.2 hmt, fun _ => by rw [hrc1]; exact hs1, fun mt2 hmt2 => ?_⟩
    have hrc2 : webp_checked_webp_meta_rc_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed mt2 0 s0) 4 s4) 6 s6) 9 s9) = s0 := by
      rw [meta_rc_in_bounds _ (by simp only [put_i64_len]; omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_same _ _ _ (by omega) (by omega)]
    refine ⟨by rw [hrc1, hrc2], fun hlt => by omega, fun _ => ⟨?_, ?_, ?_⟩⟩
    · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by rw [put_i64_len]; omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by rw [put_i64_len]; omega)]
    · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    · rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega),
          put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
  unfold webp_checked_handle_vp8x_still_typed
  by_cases ht1 : tag = 1213221953
  · simp only [ht1, ↓reduceDIte]
    by_cases h1 : (((!decide (aFxAndInt st 16 = 0)) || decide (aFxAndInt st 2 = 0) ||
                    !decide (aFxAndInt st 1024 = 0) || !decide (aFxAndInt st 6144 = 0)) = true)
    · simp only [h1, ↓reduceDIte]; exact hfail (-7) (by omega)
    simp only [h1, ↓reduceDIte]
    by_cases h2 : (!webp_checked_alph_hdr_ok_p_typed buf data sz cw ch) = true
    · simp only [h2, ↓reduceDIte]; exact hfail (-8) (by omega)
    simp only [h2, ↓reduceDIte]
    have hsm := aFxOrInt_small st 1536 hst0 hst1 (by omega) (by omega)
    exact hok _ frames tpx _ hsm.1 hsm.2
  simp only [ht1, ↓reduceDIte]
  by_cases ht2 : tag = 540561494
  · simp only [ht2, ↓reduceDIte]
    by_cases h1 : ((!decide (aFxAndInt st 16 = 0)) || !decide (aFxAndInt st 6144 = 0)) = true
    · simp only [h1, ↓reduceDIte]; exact hfail (-7) (by omega)
    simp only [h1, Bool.false_eq_true, ↓reduceDIte]
    by_cases h2 : webp_checked_vp8_parse_wh_typed buf data sz < 0
    · simp only [h2, ↓reduceDIte]; exact hfail (-4) (by omega)
    simp only [h2, ↓reduceDIte]
    by_cases h3 : ((!decide (aFxShrInt (webp_checked_vp8_parse_wh_typed buf data sz) 15 = cw)) ||
                   !decide (aFxAndInt (webp_checked_vp8_parse_wh_typed buf data sz) 32767 = ch)) = true
    · simp only [h3, ↓reduceDIte]; exact hfail (-7) (by omega)
    simp only [h3, Bool.false_eq_true, ↓reduceDIte]
    by_cases h4 : (if _h : mf < 1 then true else decide (ch > webp_checked_div_pos_typed mtp cw)) = true
    · simp only [h4, ↓reduceDIte]; exact hfail (-9) (by omega)
    simp only [h4, Bool.false_eq_true, ↓reduceDIte]
    have hand := aFxAndInt_small_left st (-513) hst0 hst1
    have hsm := aFxOrInt_small (aFxAndInt st (-513)) 2048 hand.1 hand.2 (by omega) (by omega)
    exact hok (aFxOrInt (aFxAndInt st (-513)) 2048) _ (cw * ch) fseen hsm.1 hsm.2
  simp only [ht2, ↓reduceDIte]
  by_cases h1 : ((!decide (aFxAndInt st 16 = 0)) || !decide (aFxAndInt st 6144 = 0) ||
                 !decide (aFxAndInt st 1024 = 0)) = true
  · simp only [h1, ↓reduceDIte]; exact hfail (-7) (by omega)
  simp only [h1, Bool.false_eq_true, ↓reduceDIte]
  by_cases h2 : webp_checked_vp8l_parse_wha_typed buf data sz < 0
  · simp only [h2, ↓reduceDIte]; exact hfail (-5) (by omega)
  simp only [h2, ↓reduceDIte]
  by_cases h3 : ((!decide (aFxAndInt (aFxShrInt (webp_checked_vp8l_parse_wha_typed buf data sz) 15) 32767 = cw)) ||
                 !decide (aFxAndInt (webp_checked_vp8l_parse_wha_typed buf data sz) 32767 = ch)) = true
  · simp only [h3, ↓reduceDIte]; exact hfail (-7) (by omega)
  simp only [h3, Bool.false_eq_true, ↓reduceDIte]
  by_cases h4 : (decide (aFxShrInt (webp_checked_vp8l_parse_wha_typed buf data sz) 30 = 1) &&
                 decide (aFxAndInt st 2 = 0)) = true
  · simp only [h4, ↓reduceDIte]; exact hfail (-7) (by omega)
  simp only [h4, Bool.false_eq_true, ↓reduceDIte]
  by_cases h5 : (if _h : mf < 1 then true else decide (ch > webp_checked_div_pos_typed mtp cw)) = true
  · simp only [h5, ↓reduceDIte]; exact hfail (-9) (by omega)
  simp only [h5, Bool.false_eq_true, ↓reduceDIte]
  have hsm := aFxOrInt_small st 4096 hst0 hst1 (by omega) (by omega)
  exact hok (aFxOrInt st 4096) 1 (cw * ch) fseen hsm.1 hsm.2

private theorem handle_vp8x_chunk_inv
    (buf mt : List Int) (cur riff_end flags cw ch mf mtp mc st frames c1 tpx fseen : Int)
    (hst0 : 0 ≤ st) (hst1 : st < 8192) :
    let res := webp_checked_handle_vp8x_chunk_typed buf cur riff_end flags cw ch mf mtp mc st frames c1 tpx fseen mt
    aI64VecLenTyped res = aI64VecLenTyped mt ∧
    (10 ≤ aI64VecLenTyped mt →
      (webp_checked_webp_meta_rc_typed res < 0 →
        ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1) ∧
      (0 ≤ webp_checked_webp_meta_rc_typed res →
        0 ≤ aI64VecRefTyped res 3 ∧ aI64VecRefTyped res 3 < 8192) ∧
      (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
        let res2 := webp_checked_handle_vp8x_chunk_typed buf cur riff_end flags cw ch mf mtp mc st frames c1 tpx fseen mt2
        webp_checked_webp_meta_rc_typed res = webp_checked_webp_meta_rc_typed res2 ∧
        (webp_checked_webp_meta_rc_typed res < 0 →
          ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped res j = aI64VecRefTyped res2 j) ∧
        (0 ≤ webp_checked_webp_meta_rc_typed res →
          aI64VecRefTyped res 3 = aI64VecRefTyped res2 3 ∧
          aI64VecRefTyped res 4 = aI64VecRefTyped res2 4 ∧
          aI64VecRefTyped res 5 = aI64VecRefTyped res2 5 ∧
          aI64VecRefTyped res 6 = aI64VecRefTyped res2 6 ∧
          aI64VecRefTyped res 9 = aI64VecRefTyped res2 9))) := by
  dsimp only
  have hfail : ∀ e : Int, e < 0 →
      aI64VecLenTyped (webp_checked_meta_fail_typed mt e) = aI64VecLenTyped mt ∧
      (10 ≤ aI64VecLenTyped mt →
        (webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) < 0 →
          ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped (webp_checked_meta_fail_typed mt e) j = -1) ∧
        (0 ≤ webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) →
          0 ≤ aI64VecRefTyped (webp_checked_meta_fail_typed mt e) 3 ∧
          aI64VecRefTyped (webp_checked_meta_fail_typed mt e) 3 < 8192) ∧
        (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
          webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) =
            webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt2 e) ∧
          (webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) < 0 →
            ∀ j : Int, 0 ≤ j → j < 10 →
              aI64VecRefTyped (webp_checked_meta_fail_typed mt e) j =
              aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) j) ∧
          (0 ≤ webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) →
            aI64VecRefTyped (webp_checked_meta_fail_typed mt e) 3 = aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) 3 ∧
            aI64VecRefTyped (webp_checked_meta_fail_typed mt e) 4 = aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) 4 ∧
            aI64VecRefTyped (webp_checked_meta_fail_typed mt e) 5 = aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) 5 ∧
            aI64VecRefTyped (webp_checked_meta_fail_typed mt e) 6 = aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) 6 ∧
            aI64VecRefTyped (webp_checked_meta_fail_typed mt e) 9 = aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) 9))) := by
    intro e he
    refine ⟨meta_fail_len mt e, fun hmt => ⟨fun _ j hj1 hj10 => meta_fail_ref_tail mt e hmt j hj1 hj10,
      fun hge => by rw [meta_fail_rc_typed mt e hmt] at hge; omega,
      fun mt2 hmt2 => ⟨by rw [meta_fail_rc_typed mt e hmt, meta_fail_rc_typed mt2 e hmt2],
        fun _ j hj0 hj10 => by
          unfold webp_checked_meta_fail_typed
          rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
              meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10],
        fun hge => by rw [meta_fail_rc_typed mt e hmt] at hge; omega⟩⟩⟩
  have hok6 : ∀ (s0 s3 s4 s5 s6 s9 : Int), 0 ≤ s0 → 0 ≤ s3 → s3 < 8192 →
      let r1 := webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed mt 0 s0) 3 s3) 4 s4) 5 s5) 6 s6) 9 s9
      aI64VecLenTyped r1 = aI64VecLenTyped mt ∧
      (10 ≤ aI64VecLenTyped mt →
        (webp_checked_webp_meta_rc_typed r1 < 0 →
          ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped r1 j = -1) ∧
        (0 ≤ webp_checked_webp_meta_rc_typed r1 →
          0 ≤ aI64VecRefTyped r1 3 ∧ aI64VecRefTyped r1 3 < 8192) ∧
        (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
          let r2 := webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
            (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed mt2 0 s0) 3 s3) 4 s4) 5 s5) 6 s6) 9 s9
          webp_checked_webp_meta_rc_typed r1 = webp_checked_webp_meta_rc_typed r2 ∧
          (webp_checked_webp_meta_rc_typed r1 < 0 →
            ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped r1 j = aI64VecRefTyped r2 j) ∧
          (0 ≤ webp_checked_webp_meta_rc_typed r1 →
            aI64VecRefTyped r1 3 = aI64VecRefTyped r2 3 ∧
            aI64VecRefTyped r1 4 = aI64VecRefTyped r2 4 ∧
            aI64VecRefTyped r1 5 = aI64VecRefTyped r2 5 ∧
            aI64VecRefTyped r1 6 = aI64VecRefTyped r2 6 ∧
            aI64VecRefTyped r1 9 = aI64VecRefTyped r2 9))) := by
    intro s0 s3 s4 s5 s6 s9 hs0 hs3a hs3b
    dsimp only
    refine ⟨by repeat rw [put_i64_len], fun hmt => ?_⟩
    have hrc : ∀ m : List Int, 10 ≤ aI64VecLenTyped m →
        webp_checked_webp_meta_rc_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
            (webp_checked_put_i64_typed m 0 s0) 3 s3) 4 s4) 5 s5) 6 s6) 9 s9) = s0 := by
      intro m hm
      rw [meta_rc_in_bounds _ (by simp only [put_i64_len]; omega)]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by omega)]
    have href3 : ∀ m : List Int, 10 ≤ aI64VecLenTyped m →
        aI64VecRefTyped (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
            (webp_checked_put_i64_typed m 0 s0) 3 s3) 4 s4) 5 s5) 6 s6) 9 s9) 3 = s3 := by
      intro m hm
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    refine ⟨fun hlt => by rw [hrc mt hmt] at hlt; omega,
            fun _ => by rw [href3 mt hmt]; exact ⟨hs3a, hs3b⟩,
            fun mt2 hmt2 => ⟨by rw [hrc mt hmt, hrc mt2 hmt2], fun hlt => by rw [hrc mt hmt] at hlt; omega, fun _ => ⟨?_, ?_, ?_, ?_, ?_⟩⟩⟩
    · rw [href3 mt hmt, href3 mt2 hmt2]
    · repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    · repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega),
          put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    · rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega),
          put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
  unfold webp_checked_handle_vp8x_chunk_typed; dsimp only
  generalize hnxt_v : webp_checked_step_chunk_next_typed buf cur riff_end flags (webp_checked_get_le32_typed buf (cur + 4)) = nxt_v
  generalize hfs1_v : (if _h : (webp_checked_get_le32_typed buf (cur + 4)).fmod 2 = 1 then aFxOrInt fseen 64 else fseen) = fs1_v
  by_cases h0 : nxt_v < 0
  · simp only [h0, ↓reduceDIte]; exact hfail (-3) (by omega)
  simp only [h0, ↓reduceDIte]
  by_cases h1 : ((!decide (aFxAndInt st 512 = 0)) && !decide (webp_checked_get_le32_typed buf cur = 540561494)) = true
  · simp only [h1, ↓reduceDIte]; exact hfail (-7) (by omega)
  simp only [h1, Bool.false_eq_true, ↓reduceDIte]
  by_cases h2 : webp_checked_get_le32_typed buf cur = 1480085590
  · simp only [h2, ↓reduceDIte]; exact hfail (-6) (by omega)
  simp only [h2, ↓reduceDIte]
  by_cases h3 : webp_checked_get_le32_typed buf cur = 1346585417
  · simp only [h3, ↓reduceDIte]
    by_cases h3b : (webp_checked_flag_set_p_typed flags 16 || decide (aFxAndInt st 1 = 0) ||
                    !decide (aFxAndInt st 288 = 0) || !decide (aFxAndInt st 7168 = 0) || decide (frames > 0)) = true
    · simp only [h3b, ↓reduceDIte]; exact hfail (-7) (by omega)
    simp only [h3b, Bool.false_eq_true, ↓reduceDIte]
    have hsm := aFxOrInt_small st 32 hst0 hst1 (by omega) (by omega)
    exact hok6 nxt_v (aFxOrInt st 32) frames c1 tpx (aFxOrInt fs1_v 1) (by omega) hsm.1 hsm.2
  simp only [h3, ↓reduceDIte]
  by_cases h4 : webp_checked_get_le32_typed buf cur = 1179211845
  · simp only [h4, ↓reduceDIte]
    by_cases h4b : (webp_checked_flag_set_p_typed flags 16 || decide (aFxAndInt st 4 = 0) ||
                    !decide (aFxAndInt st 64 = 0)) = true
    · simp only [h4b, ↓reduceDIte]; exact hfail (-7) (by omega)
    simp only [h4b, Bool.false_eq_true, ↓reduceDIte]
    have hsm := aFxOrInt_small st 64 hst0 hst1 (by omega) (by omega)
    exact hok6 nxt_v (aFxOrInt st 64) frames c1 tpx (aFxOrInt fs1_v 4) (by omega) hsm.1 hsm.2
  simp only [h4, ↓reduceDIte]
  by_cases h5 : webp_checked_get_le32_typed buf cur = 542133592
  · simp only [h5, ↓reduceDIte]
    by_cases h5b : (webp_checked_flag_set_p_typed flags 16 || decide (aFxAndInt st 8 = 0) ||
                    !decide (aFxAndInt st 128 = 0)) = true
    · simp only [h5b, ↓reduceDIte]; exact hfail (-7) (by omega)
    simp only [h5b, Bool.false_eq_true, ↓reduceDIte]
    have hsm := aFxOrInt_small st 128 hst0 hst1 (by omega) (by omega)
    exact hok6 nxt_v (aFxOrInt st 128) frames c1 tpx (aFxOrInt fs1_v 8) (by omega) hsm.1 hsm.2
  simp only [h5, ↓reduceDIte]
  by_cases h6 : webp_checked_get_le32_typed buf cur = 1296649793
  · simp only [h6, ↓reduceDIte]
    by_cases h6a : aFxAndInt st 16 = 0
    · simp only [h6a, ↓reduceDIte]; exact hfail (-7) (by omega)
    simp only [h6a, ↓reduceDIte]
    by_cases h6b : ((!decide (aFxAndInt st 256 = 0)) || decide (frames > 0) ||
                    !decide (webp_checked_get_le32_typed buf (cur + 4) = 6)) = true
    · simp only [h6b, ↓reduceDIte]; exact hfail (-8) (by omega)
    simp only [h6b, Bool.false_eq_true, ↓reduceDIte]
    have hsm := aFxOrInt_small st 256 hst0 hst1 (by omega) (by omega)
    exact hok6 nxt_v (aFxOrInt st 256) frames c1 tpx _ (by omega) hsm.1 hsm.2
  simp only [h6, ↓reduceDIte]
  by_cases h7 : webp_checked_get_le32_typed buf cur = 1179471425
  · simp only [h7, ↓reduceDIte]
    by_cases h7a : (decide (aFxAndInt st 16 = 0) || decide (aFxAndInt st 256 = 0)) = true
    · simp only [h7a, ↓reduceDIte]; exact hfail (-7) (by omega)
    simp only [h7a, Bool.false_eq_true, ↓reduceDIte]
    generalize hva : (if _h : aFxAndInt st 2 = 0 then (0 : Int) else 1) = va
    have han := handle_anmf_chunk_inv buf mt (cur + 8) (webp_checked_get_le32_typed buf (cur + 4)) flags va cw ch mf mtp mc frames c1 tpx fs1_v
    by_cases h7b : webp_checked_webp_meta_rc_typed
        (webp_checked_handle_anmf_chunk_typed buf (cur + 8) (webp_checked_get_le32_typed buf (cur + 4)) flags va cw ch mf mtp mc frames c1 tpx fs1_v mt) < 0
    · simp only [h7b, ↓reduceDIte]
      refine ⟨han.1.1, fun hmt => ⟨fun _ => han.1.2 hmt h7b, fun hge => by omega, fun mt2 hmt2 => ?_⟩⟩
      have han2 := han.2 hmt mt2 hmt2
      simp only [show webp_checked_webp_meta_rc_typed
        (webp_checked_handle_anmf_chunk_typed buf (cur + 8) (webp_checked_get_le32_typed buf (cur + 4)) flags va cw ch mf mtp mc frames c1 tpx fs1_v mt2) < 0 by omega,
        ↓reduceDIte]
      exact ⟨han2.1, fun _ => han2.2.1 h7b, fun hge => by omega⟩
    · simp only [h7b, ↓reduceDIte]
      refine ⟨by simp only [put_i64_len]; exact han.1.1, fun hmt => ?_⟩
      have hlen1 : 10 ≤ aI64VecLenTyped (webp_checked_handle_anmf_chunk_typed buf (cur + 8)
        (webp_checked_get_le32_typed buf (cur + 4)) flags va cw ch mf mtp mc frames c1 tpx fs1_v mt) := by rw [han.1.1]; omega
      have hrc1 : webp_checked_webp_meta_rc_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_handle_anmf_chunk_typed buf (cur + 8) (webp_checked_get_le32_typed buf (cur + 4))
            flags va cw ch mf mtp mc frames c1 tpx fs1_v mt) 0 nxt_v) 3 st) = nxt_v := by
        rw [meta_rc_in_bounds _ (by simp only [put_i64_len]; omega),
            put_i64_ref_ne _ _ _ _ (by omega) (by omega),
            put_i64_ref_same _ _ _ (by omega) (by omega)]
      refine ⟨fun hlt => by rw [hrc1] at hlt; omega,
              fun _ => by rw [put_i64_ref_same _ _ _ (by omega) (by rw [put_i64_len]; omega)]; exact ⟨hst0, hst1⟩,
              fun mt2 hmt2 => ?_⟩
      have han2 := han.2 hmt mt2 hmt2
      have hlen2 : 10 ≤ aI64VecLenTyped (webp_checked_handle_anmf_chunk_typed buf (cur + 8)
        (webp_checked_get_le32_typed buf (cur + 4)) flags va cw ch mf mtp mc frames c1 tpx fs1_v mt2) := by
        rw [(handle_anmf_chunk_inv buf mt2 (cur + 8) (webp_checked_get_le32_typed buf (cur + 4))
          flags va cw ch mf mtp mc frames c1 tpx fs1_v).1.1]; omega
      simp only [show ¬ (webp_checked_webp_meta_rc_typed
        (webp_checked_handle_anmf_chunk_typed buf (cur + 8) (webp_checked_get_le32_typed buf (cur + 4))
          flags va cw ch mf mtp mc frames c1 tpx fs1_v mt2) < 0) by omega, ↓reduceDIte]
      have hrc2 : webp_checked_webp_meta_rc_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_handle_anmf_chunk_typed buf (cur + 8) (webp_checked_get_le32_typed buf (cur + 4))
            flags va cw ch mf mtp mc frames c1 tpx fs1_v mt2) 0 nxt_v) 3 st) = nxt_v := by
        rw [meta_rc_in_bounds _ (by simp only [put_i64_len]; omega),
            put_i64_ref_ne _ _ _ _ (by omega) (by omega),
            put_i64_ref_same _ _ _ (by omega) (by omega)]
      have hsl := han2.2.2 (by omega)
      refine ⟨by rw [hrc1, hrc2], fun hlt => by rw [hrc1] at hlt; omega, fun _ => ⟨?_, ?_, ?_, ?_, ?_⟩⟩
      · rw [put_i64_ref_same _ _ _ (by omega) (by rw [put_i64_len]; omega),
            put_i64_ref_same _ _ _ (by omega) (by rw [put_i64_len]; omega)]
      · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
            put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega)]
        exact hsl.1
      · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
            put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega)]
        exact hsl.2.1
      · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
            put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega)]
        exact hsl.2.2.1
      · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
            put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega)]
        exact hsl.2.2.2
  simp only [h7, ↓reduceDIte]
  by_cases h8 : (decide (webp_checked_get_le32_typed buf cur = 1213221953) ||
                 decide (webp_checked_get_le32_typed buf cur = 540561494) ||
                 decide (webp_checked_get_le32_typed buf cur = 1278758998)) = true
  · simp only [h8, ↓reduceDIte]
    have hst_inv := handle_vp8x_still_inv buf mt (webp_checked_get_le32_typed buf cur) (cur + 8)
      (webp_checked_get_le32_typed buf (cur + 4)) cw ch mf mtp st frames tpx fs1_v hst0 hst1
    by_cases h8b : webp_checked_webp_meta_rc_typed
        (webp_checked_handle_vp8x_still_typed buf (webp_checked_get_le32_typed buf cur) (cur + 8)
          (webp_checked_get_le32_typed buf (cur + 4)) cw ch mf mtp st frames tpx fs1_v mt) < 0
    · simp only [h8b, ↓reduceDIte]
      refine ⟨hst_inv.1, fun hmt => ⟨fun _ => (hst_inv.2 hmt).1 h8b, fun hge => by omega, fun mt2 hmt2 => ?_⟩⟩
      have hs2 := (hst_inv.2 hmt).2.2 mt2 hmt2
      simp only [show webp_checked_webp_meta_rc_typed
        (webp_checked_handle_vp8x_still_typed buf (webp_checked_get_le32_typed buf cur) (cur + 8)
          (webp_checked_get_le32_typed buf (cur + 4)) cw ch mf mtp st frames tpx fs1_v mt2) < 0 by omega,
        ↓reduceDIte]
      exact ⟨hs2.1, fun _ => hs2.2.1 h8b, fun hge => by omega⟩
    · simp only [h8b, ↓reduceDIte]
      refine ⟨by simp only [put_i64_len]; exact hst_inv.1, fun hmt => ?_⟩
      have hlen1 : 10 ≤ aI64VecLenTyped (webp_checked_handle_vp8x_still_typed buf (webp_checked_get_le32_typed buf cur)
        (cur + 8) (webp_checked_get_le32_typed buf (cur + 4)) cw ch mf mtp st frames tpx fs1_v mt) := by rw [hst_inv.1]; omega
      have hrc1 : webp_checked_webp_meta_rc_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_handle_vp8x_still_typed buf (webp_checked_get_le32_typed buf cur) (cur + 8)
            (webp_checked_get_le32_typed buf (cur + 4)) cw ch mf mtp st frames tpx fs1_v mt) 0 nxt_v) 3
          (webp_checked_webp_meta_rc_typed (webp_checked_handle_vp8x_still_typed buf (webp_checked_get_le32_typed buf cur)
            (cur + 8) (webp_checked_get_le32_typed buf (cur + 4)) cw ch mf mtp st frames tpx fs1_v mt))) 5 c1) = nxt_v := by
        rw [meta_rc_in_bounds _ (by simp only [put_i64_len]; omega),
            put_i64_ref_ne _ _ _ _ (by omega) (by omega),
            put_i64_ref_ne _ _ _ _ (by omega) (by omega),
            put_i64_ref_same _ _ _ (by omega) (by omega)]
      have hnst_lt : webp_checked_webp_meta_rc_typed (webp_checked_handle_vp8x_still_typed buf
        (webp_checked_get_le32_typed buf cur) (cur + 8) (webp_checked_get_le32_typed buf (cur + 4))
        cw ch mf mtp st frames tpx fs1_v mt) < 8192 := (hst_inv.2 hmt).2.1 (by omega)
      refine ⟨fun hlt => by rw [hrc1] at hlt; omega,
              fun _ => by
                rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega),
                    put_i64_ref_same _ _ _ (by omega) (by rw [put_i64_len]; omega)]
                exact ⟨by omega, hnst_lt⟩,
              fun mt2 hmt2 => ?_⟩
      have hs2 := (hst_inv.2 hmt).2.2 mt2 hmt2
      have hlen2 : 10 ≤ aI64VecLenTyped (webp_checked_handle_vp8x_still_typed buf (webp_checked_get_le32_typed buf cur)
        (cur + 8) (webp_checked_get_le32_typed buf (cur + 4)) cw ch mf mtp st frames tpx fs1_v mt2) := by
        rw [(handle_vp8x_still_inv buf mt2 (webp_checked_get_le32_typed buf cur) (cur + 8)
          (webp_checked_get_le32_typed buf (cur + 4)) cw ch mf mtp st frames tpx fs1_v hst0 hst1).1]; omega
      simp only [show ¬ (webp_checked_webp_meta_rc_typed
        (webp_checked_handle_vp8x_still_typed buf (webp_checked_get_le32_typed buf cur) (cur + 8)
          (webp_checked_get_le32_typed buf (cur + 4)) cw ch mf mtp st frames tpx fs1_v mt2) < 0) by omega,
        ↓reduceDIte]
      have hrc2 : webp_checked_webp_meta_rc_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_handle_vp8x_still_typed buf (webp_checked_get_le32_typed buf cur) (cur + 8)
            (webp_checked_get_le32_typed buf (cur + 4)) cw ch mf mtp st frames tpx fs1_v mt2) 0 nxt_v) 3
          (webp_checked_webp_meta_rc_typed (webp_checked_handle_vp8x_still_typed buf (webp_checked_get_le32_typed buf cur)
            (cur + 8) (webp_checked_get_le32_typed buf (cur + 4)) cw ch mf mtp st frames tpx fs1_v mt2))) 5 c1) = nxt_v := by
        rw [meta_rc_in_bounds _ (by simp only [put_i64_len]; omega),
            put_i64_ref_ne _ _ _ _ (by omega) (by omega),
            put_i64_ref_ne _ _ _ _ (by omega) (by omega),
            put_i64_ref_same _ _ _ (by omega) (by omega)]
      have hsl := hs2.2.2 (by omega)
      refine ⟨by rw [hrc1, hrc2], fun hlt => by rw [hrc1] at hlt; omega, fun _ => ⟨?_, ?_, ?_, ?_, ?_⟩⟩
      · rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_same _ _ _ (by omega) (by rw [put_i64_len]; omega),
            put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_same _ _ _ (by omega) (by rw [put_i64_len]; omega)]
        exact hs2.1
      · repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
        exact hsl.1
      · rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega),
            put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
      · repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
        exact hsl.2.1
      · repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
        exact hsl.2.2
  simp only [h8, Bool.false_eq_true, ↓reduceDIte]
  by_cases h9 : webp_checked_flag_set_p_typed flags 4 = true
  · simp only [h9, ↓reduceDIte]; exact hfail (-3) (by omega)
  · simp only [h9, Bool.false_eq_true, ↓reduceDIte]; exact hok6 nxt_v st frames c1 tpx (aFxOrInt fs1_v 32) (by omega) hst0 hst1

private theorem finish_vp8x_inv
    (riff_end end_ flags cw ch st frames chunks tpx fseen : Int) (mt : List Int)
    (hre : 20 ≤ riff_end) :
    let res := webp_checked_finish_vp8x_typed riff_end end_ flags cw ch st frames chunks tpx fseen mt
    aI64VecLenTyped res = aI64VecLenTyped mt ∧
    (10 ≤ aI64VecLenTyped mt →
      (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
        let res2 := webp_checked_finish_vp8x_typed riff_end end_ flags cw ch st frames chunks tpx fseen mt2
        ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped res j = aI64VecRefTyped res2 j) ∧
      (webp_checked_webp_meta_rc_typed res < 0 →
        ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1) ∧
      (0 ≤ webp_checked_webp_meta_rc_typed res → 20 ≤ webp_checked_webp_meta_rc_typed res)) := by
  dsimp only
  unfold webp_checked_finish_vp8x_typed
  generalize hv2 : aFxAndInt st 2 = v2
  generalize hv512 : aFxAndInt st 512 = v512
  generalize hv1 : aFxAndInt st 1 = v1
  generalize hv32 : aFxAndInt st 32 = v32
  generalize hv4 : aFxAndInt st 4 = v4
  generalize hv64 : aFxAndInt st 64 = v64
  generalize hv8 : aFxAndInt st 8 = v8
  generalize hv128 : aFxAndInt st 128 = v128
  generalize hv16 : aFxAndInt st 16 = v16
  generalize hv256 : aFxAndInt st 256 = v256
  generalize hv6144 : aFxAndInt st 6144 = v6144
  dsimp only
  have hfail : ∀ e : Int, e < 0 →
      aI64VecLenTyped (webp_checked_meta_fail_typed mt e) = aI64VecLenTyped mt ∧
      (10 ≤ aI64VecLenTyped mt →
        (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
          ∀ j : Int, 0 ≤ j → j < 10 →
            aI64VecRefTyped (webp_checked_meta_fail_typed mt e) j =
            aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) j) ∧
        (webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) < 0 →
          ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped (webp_checked_meta_fail_typed mt e) j = -1) ∧
        (0 ≤ webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) →
          20 ≤ webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e))) := by
    intro e he
    refine ⟨meta_fail_len mt e, fun hmt => ⟨fun mt2 hmt2 j hj0 hj10 => by
      unfold webp_checked_meta_fail_typed
      rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
          meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10],
      fun _ j hj1 hj10 => meta_fail_ref_tail mt e hmt j hj1 hj10,
      fun hge => by rw [meta_fail_rc_typed mt e hmt] at hge; omega⟩⟩
  by_cases h1 : (!decide (v512 = 0)) = true; · simp only [h1, ↓reduceDIte]; exact hfail (-7) (by omega)
  simp only [h1, Bool.false_eq_true, ↓reduceDIte]
  by_cases h2 : ((!decide (v1 = 0)) && decide (v32 = 0)) = true; · simp only [h2, ↓reduceDIte]; exact hfail (-7) (by omega)
  simp only [h2, Bool.false_eq_true, ↓reduceDIte]
  by_cases h3 : ((!decide (v4 = 0)) && decide (v64 = 0)) = true; · simp only [h3, ↓reduceDIte]; exact hfail (-7) (by omega)
  simp only [h3, Bool.false_eq_true, ↓reduceDIte]
  by_cases h4 : ((!decide (v8 = 0)) && decide (v128 = 0)) = true; · simp only [h4, ↓reduceDIte]; exact hfail (-7) (by omega)
  simp only [h4, Bool.false_eq_true, ↓reduceDIte]
  by_cases h5 : ((!decide (v16 = 0)) && (decide (v256 = 0) || decide (frames < 1))) = true; · simp only [h5, ↓reduceDIte]; exact hfail (-7) (by omega)
  simp only [h5, Bool.false_eq_true, ↓reduceDIte]
  by_cases h6 : ((!!decide (v16 = 0)) && decide (v6144 = 0)) = true; · simp only [h6, ↓reduceDIte]; exact hfail (-7) (by omega)
  simp only [h6, Bool.false_eq_true, ↓reduceDIte]
  by_cases h6a : ((!!decide (v16 = 0)) && (!decide (v2 = 0)) && (!decide (aFxAndInt st 2048 = 0)) && decide (aFxAndInt st 1024 = 0)) = true; · simp only [h6a, ↓reduceDIte]; exact hfail (-7) (by omega)
  simp only [h6a, Bool.false_eq_true, ↓reduceDIte]
  by_cases h7 : ((!webp_checked_flag_set_p_typed flags 1) && decide (riff_end < end_)) = true; · simp only [h7, ↓reduceDIte]; exact hfail (-11) (by omega)
  simp only [h7, Bool.false_eq_true, ↓reduceDIte]
  refine ⟨meta_write_len mt _ _ _ _ _ _ _ _ _ _, fun hmt => ⟨fun mt2 hmt2 j hj0 hj10 => ?_, ?_, ?_⟩⟩
  · rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
        meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
  · intro hlt; rw [meta_write_rc mt hmt] at hlt; omega
  · intro _; rw [meta_write_rc mt hmt]; exact hre

private theorem walk_vp8x_loop_inv
    (buf : List Int) (cur riff_end end_ flags cw ch mf mtp mc st frames chunks tpx fseen : Int)
    (mt : List Int) (rem : Int) (hrem : rem ≥ 0)
    (hre : 20 ≤ riff_end) (hst0 : 0 ≤ st) (hst1 : st < 8192) :
    let res := webp_checked_walk_vp8x_loop_typed buf cur riff_end end_ flags cw ch mf mtp mc st frames chunks tpx fseen mt rem hrem
    aI64VecLenTyped res = aI64VecLenTyped mt ∧
    (10 ≤ aI64VecLenTyped mt →
      (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
        let res2 := webp_checked_walk_vp8x_loop_typed buf cur riff_end end_ flags cw ch mf mtp mc st frames chunks tpx fseen mt2 rem hrem
        ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped res j = aI64VecRefTyped res2 j) ∧
      (webp_checked_webp_meta_rc_typed res < 0 →
        ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1) ∧
      (0 ≤ webp_checked_webp_meta_rc_typed res → 20 ≤ webp_checked_webp_meta_rc_typed res)) := by
  fun_induction webp_checked_walk_vp8x_loop_typed buf cur riff_end end_ flags cw ch mf mtp mc st frames chunks tpx fseen mt rem hrem
  · rename_i st1 fr1 ck1 tpx1 fs1 mt1 rem1 _
    have hf := finish_vp8x_inv riff_end end_ flags cw ch st1 fr1 ck1 tpx1 fs1 mt1 hre
    refine ⟨hf.1, fun hmt => ⟨fun mt2 hmt2 j hj0 hj10 => ?_, (hf.2 hmt).2.1, (hf.2 hmt).2.2⟩⟩
    unfold webp_checked_walk_vp8x_loop_typed
    simp only [↓reduceDIte]
    exact (hf.2 hmt).1 mt2 hmt2 j hj0 hj10
  · rename_i cur1 st1 fr1 ck1 tpx1 fs1 mt1 rem1 _ hne hle
    refine ⟨meta_fail_len mt1 (-3), fun hmt => ⟨fun mt2 hmt2 j hj0 hj10 => ?_,
      fun _ j hj1 hj10 => meta_fail_ref_tail mt1 (-3) hmt j hj1 hj10,
      fun hge => by rw [meta_fail_rc_typed mt1 (-3) hmt] at hge; omega⟩⟩
    unfold webp_checked_walk_vp8x_loop_typed
    simp only [hne, hle, ↓reduceDIte]
    unfold webp_checked_meta_fail_typed
    rw [meta_write_ref mt1 hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
        meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
  · rename_i cur1 st1 fr1 ck1 tpx1 fs1 mt1 rem1 _ hne hgt hlt8
    refine ⟨meta_fail_len mt1 (-3), fun hmt => ⟨fun mt2 hmt2 j hj0 hj10 => ?_,
      fun _ j hj1 hj10 => meta_fail_ref_tail mt1 (-3) hmt j hj1 hj10,
      fun hge => by rw [meta_fail_rc_typed mt1 (-3) hmt] at hge; omega⟩⟩
    unfold webp_checked_walk_vp8x_loop_typed
    simp only [hne, hgt, hlt8, ↓reduceDIte]
    unfold webp_checked_meta_fail_typed
    rw [meta_write_ref mt1 hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
        meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
  · rename_i cur1 st1 fr1 ck1 tpx1 fs1 mt1 rem1 _ hne hgt hge8 hcap
    refine ⟨meta_fail_len mt1 (-10), fun hmt => ⟨fun mt2 hmt2 j hj0 hj10 => ?_,
      fun _ j hj1 hj10 => meta_fail_ref_tail mt1 (-10) hmt j hj1 hj10,
      fun hge => by rw [meta_fail_rc_typed mt1 (-10) hmt] at hge; omega⟩⟩
    unfold webp_checked_walk_vp8x_loop_typed
    simp only [hne, hgt, hge8, hcap, ↓reduceDIte]
    unfold webp_checked_meta_fail_typed
    rw [meta_write_ref mt1 hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
        meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
  · rename_i cur1 st1 fr1 ck1 tpx1 fs1 mt1 rem1 _ hne hgt hge8 hncap m1 nxt hneg
    have hck := handle_vp8x_chunk_inv buf mt1 cur1 riff_end flags cw ch mf mtp mc st1 fr1 (ck1 + 1) tpx1 fs1 hst0 hst1
    have hneg' : webp_checked_webp_meta_rc_typed
        (webp_checked_handle_vp8x_chunk_typed buf cur1 riff_end flags cw ch mf mtp mc st1 fr1 (ck1 + 1) tpx1 fs1 mt1) < 0 := hneg
    refine ⟨hck.1, fun hmt => ⟨fun mt2 hmt2 j hj0 hj10 => ?_, (hck.2 hmt).1, fun hge => by
      change 0 ≤ webp_checked_webp_meta_rc_typed (webp_checked_handle_vp8x_chunk_typed buf cur1 riff_end flags cw ch mf mtp mc st1 fr1 (ck1 + 1) tpx1 fs1 mt1) at hge; omega⟩⟩
    have hck2 := (hck.2 hmt).2.2 mt2 hmt2
    have hneg2 : webp_checked_webp_meta_rc_typed
        (webp_checked_handle_vp8x_chunk_typed buf cur1 riff_end flags cw ch mf mtp mc st1 fr1 (ck1 + 1) tpx1 fs1 mt2) < 0 := by
      rw [← hck2.1]; exact hneg'
    unfold webp_checked_walk_vp8x_loop_typed
    simp only [hne, hgt, hge8, hncap, hneg2, ↓reduceDIte]
    exact hck2.2.1 hneg' j hj0 hj10
  · rename_i cur1 st1 fr1 ck1 tpx1 fs1 mt1 rem1 _ hne hgt hge8 hncap m1 nxt hpos _ _ _ _ _ nst nf nc npx nfs ih
    have hck := handle_vp8x_chunk_inv buf mt1 cur1 riff_end flags cw ch mf mtp mc st1 fr1 (ck1 + 1) tpx1 fs1 hst0 hst1
    have hpos' : ¬ (webp_checked_webp_meta_rc_typed
        (webp_checked_handle_vp8x_chunk_typed buf cur1 riff_end flags cw ch mf mtp mc st1 fr1 (ck1 + 1) tpx1 fs1 mt1) < 0) := hpos
    by_cases hmt_ge : 10 ≤ aI64VecLenTyped mt1
    · have hm1_len : 10 ≤ aI64VecLenTyped m1 := by rw [hck.1]; omega
      have hst_new : 0 ≤ nst ∧ nst < 8192 := by
        show 0 ≤ webp_checked_get_i64_typed m1 3 ∧ webp_checked_get_i64_typed m1 3 < 8192
        rw [get_i64_in_bounds _ 3 (by omega) (by omega)]
        exact (hck.2 hmt_ge).2.1 (by omega)
      have hih := ih hst_new.1 hst_new.2
      refine ⟨by rw [hih.1, hck.1], fun hmt => ⟨fun mt2 hmt2 j hj0 hj10 => ?_, (hih.2 hm1_len).2.1, (hih.2 hm1_len).2.2⟩⟩
      have hck2 := (hck.2 hmt).2.2 mt2 hmt2
      have hpos2 : ¬ (webp_checked_webp_meta_rc_typed
          (webp_checked_handle_vp8x_chunk_typed buf cur1 riff_end flags cw ch mf mtp mc st1 fr1 (ck1 + 1) tpx1 fs1 mt2) < 0) := by
        rw [← hck2.1]; exact hpos'
      have hm2_len : 10 ≤ aI64VecLenTyped (webp_checked_handle_vp8x_chunk_typed buf cur1 riff_end flags cw ch mf mtp mc st1 fr1 (ck1 + 1) tpx1 fs1 mt2) := by
        rw [(handle_vp8x_chunk_inv buf mt2 cur1 riff_end flags cw ch mf mtp mc st1 fr1 (ck1 + 1) tpx1 fs1 hst0 hst1).1]; omega
      have hsl := hck2.2.2 (by omega)
      have hg3 : webp_checked_get_i64_typed m1 3 =
          webp_checked_get_i64_typed (webp_checked_handle_vp8x_chunk_typed buf cur1 riff_end flags cw ch mf mtp mc st1 fr1 (ck1 + 1) tpx1 fs1 mt2) 3 := by
        rw [get_i64_in_bounds _ 3 (by omega) (by omega), get_i64_in_bounds _ 3 (by omega) (by omega)]; exact hsl.1
      have hg4 : webp_checked_get_i64_typed m1 4 =
          webp_checked_get_i64_typed (webp_checked_handle_vp8x_chunk_typed buf cur1 riff_end flags cw ch mf mtp mc st1 fr1 (ck1 + 1) tpx1 fs1 mt2) 4 := by
        rw [get_i64_in_bounds _ 4 (by omega) (by omega), get_i64_in_bounds _ 4 (by omega) (by omega)]; exact hsl.2.1
      have hg5 : webp_checked_get_i64_typed m1 5 =
          webp_checked_get_i64_typed (webp_checked_handle_vp8x_chunk_typed buf cur1 riff_end flags cw ch mf mtp mc st1 fr1 (ck1 + 1) tpx1 fs1 mt2) 5 := by
        rw [get_i64_in_bounds _ 5 (by omega) (by omega), get_i64_in_bounds _ 5 (by omega) (by omega)]; exact hsl.2.2.1
      have hg6 : webp_checked_get_i64_typed m1 6 =
          webp_checked_get_i64_typed (webp_checked_handle_vp8x_chunk_typed buf cur1 riff_end flags cw ch mf mtp mc st1 fr1 (ck1 + 1) tpx1 fs1 mt2) 6 := by
        rw [get_i64_in_bounds _ 6 (by omega) (by omega), get_i64_in_bounds _ 6 (by omega) (by omega)]; exact hsl.2.2.2.1
      have hg9 : webp_checked_get_i64_typed m1 9 =
          webp_checked_get_i64_typed (webp_checked_handle_vp8x_chunk_typed buf cur1 riff_end flags cw ch mf mtp mc st1 fr1 (ck1 + 1) tpx1 fs1 mt2) 9 := by
        rw [get_i64_in_bounds _ 9 (by omega) (by omega), get_i64_in_bounds _ 9 (by omega) (by omega)]; exact hsl.2.2.2.2
      have hstep2 : webp_checked_walk_vp8x_loop_typed buf cur1 riff_end end_ flags cw ch mf mtp mc st1 fr1 ck1 tpx1 fs1 mt2 rem1 ‹_› =
          webp_checked_walk_vp8x_loop_typed buf nxt riff_end end_ flags cw ch mf mtp mc nst nf nc npx nfs
            (webp_checked_handle_vp8x_chunk_typed buf cur1 riff_end flags cw ch mf mtp mc st1 fr1 (ck1 + 1) tpx1 fs1 mt2)
            (rem1 - 1) (by omega) := by
        conv => lhs; rw [webp_checked_walk_vp8x_loop_typed]
        simp only [hne, hgt, hge8, hncap, hpos2, hpos', ← hck2.1, ← hg3, ← hg4, ← hg5, ← hg6, ← hg9, ↓reduceDIte]
        rfl
      rw [hstep2]
      exact (hih.2 hm1_len).1 _ hm2_len j hj0 hj10
    · exfalso
      have hrc_neg : webp_checked_webp_meta_rc_typed m1 = -1 := by
        unfold webp_checked_webp_meta_rc_typed
        rw [hck.1]
        simp only [show aI64VecLenTyped mt1 < 10 by omega, ↓reduceDIte]
      omega

private theorem validate_simple_inv
    (buf mt : List Int) (kind data sz nxt riff_end end_ flags md mp mf mtp fseen : Int)
    (hre : 20 ≤ riff_end) :
    let res := webp_checked_validate_simple_typed buf kind data sz nxt riff_end end_ flags md mp mf mtp fseen mt
    aI64VecLenTyped res = aI64VecLenTyped mt ∧
    (10 ≤ aI64VecLenTyped mt →
      (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
        let res2 := webp_checked_validate_simple_typed buf kind data sz nxt riff_end end_ flags md mp mf mtp fseen mt2
        ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped res j = aI64VecRefTyped res2 j) ∧
      (webp_checked_webp_meta_rc_typed res < 0 →
        ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1) ∧
      (0 ≤ webp_checked_webp_meta_rc_typed res → 20 ≤ webp_checked_webp_meta_rc_typed res)) := by
  dsimp only
  unfold webp_checked_validate_simple_typed
  have hfail : ∀ e : Int, e < 0 →
      aI64VecLenTyped (webp_checked_meta_fail_typed mt e) = aI64VecLenTyped mt ∧
      (10 ≤ aI64VecLenTyped mt →
        (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
          ∀ j : Int, 0 ≤ j → j < 10 →
            aI64VecRefTyped (webp_checked_meta_fail_typed mt e) j =
            aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) j) ∧
        (webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) < 0 →
          ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped (webp_checked_meta_fail_typed mt e) j = -1) ∧
        (0 ≤ webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) →
          20 ≤ webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e))) := by
    intro e he
    refine ⟨meta_fail_len mt e, fun hmt => ⟨fun mt2 hmt2 j hj0 hj10 => by
      unfold webp_checked_meta_fail_typed
      rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
          meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10],
      fun _ j hj1 hj10 => meta_fail_ref_tail mt e hmt j hj1 hj10,
      fun hge => by rw [meta_fail_rc_typed mt e hmt] at hge; omega⟩⟩
  by_cases h0 : (!decide (nxt = riff_end)) = true
  · simp only [h0, ↓reduceDIte]; exact hfail (-6) (by omega)
  simp only [h0, Bool.false_eq_true, ↓reduceDIte]
  generalize hres : (if _h : kind = 1 then webp_checked_vp8_parse_wh_typed buf data sz else webp_checked_vp8l_parse_wha_typed buf data sz) = res
  by_cases h1 : res < 0
  · simp only [h1, ↓reduceDIte]; exact hfail res h1
  simp only [h1, ↓reduceDIte]
  by_cases h2 : (if _h : (if _h : kind = 1 then aFxShrInt res 15 else aFxAndInt (aFxShrInt res 15) 32767) > md then true
    else if _h : aFxAndInt res 32767 > md then true
    else if _h : aFxAndInt res 32767 > webp_checked_div_pos_typed mp (if _h : kind = 1 then aFxShrInt res 15 else aFxAndInt (aFxShrInt res 15) 32767) then true
    else if _h : mf < 1 then true
    else decide (aFxAndInt res 32767 > webp_checked_div_pos_typed mtp (if _h : kind = 1 then aFxShrInt res 15 else aFxAndInt (aFxShrInt res 15) 32767))) = true
  · simp only [h2, ↓reduceDIte]; exact hfail (-9) (by omega)
  simp only [h2, Bool.false_eq_true, ↓reduceDIte]
  by_cases h3 : ((!webp_checked_flag_set_p_typed flags 1) && decide (riff_end < end_)) = true
  · simp only [h3, ↓reduceDIte]; exact hfail (-11) (by omega)
  simp only [h3, Bool.false_eq_true, ↓reduceDIte]
  refine ⟨meta_write_len mt _ _ _ _ _ _ _ _ _ _, fun hmt => ⟨fun mt2 hmt2 j hj0 hj10 => ?_, ?_, ?_⟩⟩
  · rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
        meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
  · intro hlt; rw [meta_write_rc mt hmt] at hlt; omega
  · intro _; rw [meta_write_rc mt hmt]; exact hre

private theorem validate_vp8x_inv
    (buf mt : List Int) (data sz nxt riff_end end_ flags md mp mf mtp mc fseen : Int)
    (hre : 20 ≤ riff_end) :
    let res := webp_checked_validate_vp8x_typed buf data sz nxt riff_end end_ flags md mp mf mtp mc fseen mt
    aI64VecLenTyped res = aI64VecLenTyped mt ∧
    (10 ≤ aI64VecLenTyped mt →
      (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
        let res2 := webp_checked_validate_vp8x_typed buf data sz nxt riff_end end_ flags md mp mf mtp mc fseen mt2
        ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped res j = aI64VecRefTyped res2 j) ∧
      (webp_checked_webp_meta_rc_typed res < 0 →
        ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1) ∧
      (0 ≤ webp_checked_webp_meta_rc_typed res → 20 ≤ webp_checked_webp_meta_rc_typed res)) := by
  dsimp only
  unfold webp_checked_validate_vp8x_typed
  have hfail : ∀ e : Int, e < 0 →
      aI64VecLenTyped (webp_checked_meta_fail_typed mt e) = aI64VecLenTyped mt ∧
      (10 ≤ aI64VecLenTyped mt →
        (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
          ∀ j : Int, 0 ≤ j → j < 10 →
            aI64VecRefTyped (webp_checked_meta_fail_typed mt e) j =
            aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) j) ∧
        (webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) < 0 →
          ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped (webp_checked_meta_fail_typed mt e) j = -1) ∧
        (0 ≤ webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) →
          20 ≤ webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e))) := by
    intro e he
    refine ⟨meta_fail_len mt e, fun hmt => ⟨fun mt2 hmt2 j hj0 hj10 => by
      unfold webp_checked_meta_fail_typed
      rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
          meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10],
      fun _ j hj1 hj10 => meta_fail_ref_tail mt e hmt j hj1 hj10,
      fun hge => by rw [meta_fail_rc_typed mt e hmt] at hge; omega⟩⟩
  by_cases h0 : (!decide (sz = 10)) = true; · simp only [h0, ↓reduceDIte]; exact hfail (-6) (by omega)
  simp only [h0, ↓reduceDIte]
  by_cases h1 : (!decide (aFxAndInt (webp_checked_get_u8_typed buf data) 193 +
    webp_checked_get_u8_typed buf (data + 1) + webp_checked_get_u8_typed buf (data + 2) +
    webp_checked_get_u8_typed buf (data + 3) = 0)) = true
  · simp only [h1, ↓reduceDIte]; exact hfail (-6) (by omega)
  simp only [h1, ↓reduceDIte]
  by_cases h2 : webp_checked_get_le24_typed buf (data + 7) + 1 >
      webp_checked_div_pos_typed 4294967295 (webp_checked_get_le24_typed buf (data + 4) + 1)
  · simp only [h2, ↓reduceDIte]; exact hfail (-6) (by omega)
  simp only [h2, ↓reduceDIte]
  by_cases h3 : (if _h : webp_checked_get_le24_typed buf (data + 4) + 1 > md then true
    else if _h : webp_checked_get_le24_typed buf (data + 7) + 1 > md then true
    else decide (webp_checked_get_le24_typed buf (data + 7) + 1 >
      webp_checked_div_pos_typed mp (webp_checked_get_le24_typed buf (data + 4) + 1))) = true
  · simp only [h3, ↓reduceDIte]; exact hfail (-9) (by omega)
  simp only [h3, ↓reduceDIte]
  by_cases h4 : (webp_checked_flag_set_p_typed flags 8 &&
    !decide (aFxAndInt (webp_checked_get_u8_typed buf data) 2 = 0)) = true
  · simp only [h4, ↓reduceDIte]; exact hfail (-7) (by omega)
  simp only [h4, ↓reduceDIte]
  by_cases h5 : (webp_checked_flag_set_p_typed flags 16 &&
    !decide (aFxAndInt (webp_checked_get_u8_typed buf data) 44 = 0)) = true
  · simp only [h5, ↓reduceDIte]; exact hfail (-7) (by omega)
  simp only [h5, ↓reduceDIte]
  by_cases h6 : nxt > riff_end
  · simp only [h6, ↓reduceDIte]; exact hfail (-3) (by omega)
  simp only [h6, ↓reduceDIte]
  have hst0 : 0 ≤ (if _h : aFxAndInt (webp_checked_get_u8_typed buf data) 32 = 0 then (0 : Int) else 1) +
      (if _h : aFxAndInt (webp_checked_get_u8_typed buf data) 16 = 0 then 0 else 2) +
      (if _h : aFxAndInt (webp_checked_get_u8_typed buf data) 8 = 0 then 0 else 4) +
      (if _h : aFxAndInt (webp_checked_get_u8_typed buf data) 4 = 0 then 0 else 8) +
      (if _h : aFxAndInt (webp_checked_get_u8_typed buf data) 2 = 0 then 0 else 16) := by
    repeat (first | omega | split)
  have hst1 : (if _h : aFxAndInt (webp_checked_get_u8_typed buf data) 32 = 0 then (0 : Int) else 1) +
      (if _h : aFxAndInt (webp_checked_get_u8_typed buf data) 16 = 0 then 0 else 2) +
      (if _h : aFxAndInt (webp_checked_get_u8_typed buf data) 8 = 0 then 0 else 4) +
      (if _h : aFxAndInt (webp_checked_get_u8_typed buf data) 4 = 0 then 0 else 8) +
      (if _h : aFxAndInt (webp_checked_get_u8_typed buf data) 2 = 0 then 0 else 16) < 8192 := by
    repeat (first | omega | split)
  exact walk_vp8x_loop_inv buf nxt riff_end end_ flags
    (webp_checked_get_le24_typed buf (data + 4) + 1) (webp_checked_get_le24_typed buf (data + 7) + 1)
    mf mtp mc _ 0 1 0 fseen mt ((riff_end - nxt) + 1) (by omega) hre hst0 hst1

/-- Universal Theorem 16: end-to-end `webp-validate-into` error-clearing and reuse-hygiene
    invariant across ALL inputs and ALL full-size metadata buffers (`len >= 10`):
    length is preserved, all 10 output slots are independent of stale input contents,
    every error (`rc < 0`) clears slots `1..9` to `-1`, and every non-negative `rc` satisfies
    `rc >= 20` (so `rc >= 0` iff `rc > 0`). -/
theorem webp_validate_into_error_hygiene_universal
    (buf mt : List Int) (pos end_ flags md mp mf mtp mc : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    let res := webp_checked_webp_validate_into_typed buf pos end_ flags md mp mf mtp mc mt
    aI64VecLenTyped res = aI64VecLenTyped mt ∧
    (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
      let res2 := webp_checked_webp_validate_into_typed buf pos end_ flags md mp mf mtp mc mt2
      ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped res j = aI64VecRefTyped res2 j) ∧
    (webp_checked_webp_meta_rc_typed res < 0 →
      ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1) ∧
    (webp_checked_webp_meta_rc_typed res ≥ 0 → webp_checked_webp_meta_rc_typed res ≥ 20) := by
  dsimp only
  unfold webp_checked_webp_validate_into_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hfail : ∀ e : Int, e < 0 →
      aI64VecLenTyped (webp_checked_meta_fail_typed mt e) = aI64VecLenTyped mt ∧
      (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
        ∀ j : Int, 0 ≤ j → j < 10 →
          aI64VecRefTyped (webp_checked_meta_fail_typed mt e) j =
          aI64VecRefTyped (webp_checked_meta_fail_typed mt2 e) j) ∧
      (webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) < 0 →
        ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped (webp_checked_meta_fail_typed mt e) j = -1) ∧
      (webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) ≥ 0 →
        webp_checked_webp_meta_rc_typed (webp_checked_meta_fail_typed mt e) ≥ 20) := by
    intro e he
    refine ⟨meta_fail_len mt e, fun mt2 hmt2 j hj0 hj10 => by
      unfold webp_checked_meta_fail_typed
      rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
          meta_write_ref mt2 hmt2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10],
      fun _ j hj1 hj10 => by
        unfold webp_checked_meta_fail_typed
        rw [meta_write_ref mt hmt e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) j (by omega) hj10]
        have hcases : j = 9 \/ j = 8 \/ j = 7 \/ j = 6 \/ j = 5 \/ j = 4 \/ j = 3 \/ j = 2 \/ j = 1 := by omega
        rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> rfl,
      fun hge => by rw [meta_fail_rc_typed mt e hmt] at hge; omega⟩
  by_cases hbad : (if _h : (!webp_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
    else if _h : (!webp_checked_webp_flags_valid_p_typed flags) = true then true
    else if _h : md < 0 then true
    else if _h : mp < 0 then true
    else if _h : mf < 0 then true
    else if _h : mtp < 0 then true
    else decide (mc < 0)) = true
  · simp only [hbad, ↓reduceDIte]
    have hf := hfail (-1) (by omega)
    refine ⟨hf.1, fun mt2 hmt2 j hj0 hj10 => ?_, hf.2.2.1, hf.2.2.2⟩
    simp only [show ¬ (aI64VecLenTyped mt2 < 10) by omega, hbad, ↓reduceDIte]
    exact hf.2.1 mt2 hmt2 j hj0 hj10
  simp only [hbad, Bool.false_eq_true, dite_true, dite_false]
  cases hmag : webp_checked_webp_has_magic_p_typed buf pos end_
  · simp only [Bool.not_false, ↓reduceDIte]
    refine And.intro (by with_reducible refine (hfail _ ?_).1; omega)
      (And.intro (fun mt2 hmt2 j hj0 hj10 => ?_)
        (And.intro (by with_reducible refine (hfail _ ?_).2.2.1; omega)
                   (by with_reducible refine (hfail _ ?_).2.2.2; omega)))
    simp only [show Not (aI64VecLenTyped mt2 < 10) by omega, hbad, Bool.false_eq_true, hmag, Bool.not_false, dite_true, dite_false]
    with_reducible refine (hfail _ ?_).2.1 mt2 hmt2 j hj0 hj10; omega
  simp only [Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  by_cases hmc : mc < 1
  · simp only [hmc, ↓reduceDIte]
    have hf := hfail (-10) (by omega)
    refine ⟨hf.1, fun mt2 hmt2 j hj0 hj10 => ?_, hf.2.2.1, hf.2.2.2⟩
    simp only [show ¬ (aI64VecLenTyped mt2 < 10) by omega, hbad, hmag, Bool.not_true, Bool.false_eq_true, hmc, ↓reduceDIte]
    exact hf.2.1 mt2 hmt2 j hj0 hj10
  simp only [hmc, ↓reduceDIte]
  have hre : 20 ≤ (pos + 8) + webp_checked_get_le32_typed buf (pos + 4) := by
    have hm := (webp_validate_bad_args_and_magic_universal buf mt pos end_ flags md mp mf mtp mc hmt).1.mp hmag
    omega
  by_cases hnxt : webp_checked_step_chunk_next_typed buf (pos + 12)
      ((pos + 8) + webp_checked_get_le32_typed buf (pos + 4)) flags
      (webp_checked_get_le32_typed buf ((pos + 12) + 4)) < 0
  · simp only [hnxt, ↓reduceDIte]
    have hf := hfail (-3) (by omega)
    refine ⟨hf.1, fun mt2 hmt2 j hj0 hj10 => ?_, hf.2.2.1, hf.2.2.2⟩
    simp only [show ¬ (aI64VecLenTyped mt2 < 10) by omega, hbad, hmag, Bool.not_true, Bool.false_eq_true, hmc, hnxt, ↓reduceDIte]
    exact hf.2.1 mt2 hmt2 j hj0 hj10
  simp only [hnxt, ↓reduceDIte]
  by_cases ht1 : webp_checked_get_le32_typed buf (pos + 12) = 540561494
  · simp only [ht1, ↓reduceDIte]
    have hi := validate_simple_inv buf mt 1 ((pos + 12) + 8)
      (webp_checked_get_le32_typed buf ((pos + 12) + 4))
      (webp_checked_step_chunk_next_typed buf (pos + 12) ((pos + 8) + webp_checked_get_le32_typed buf (pos + 4))
        flags (webp_checked_get_le32_typed buf ((pos + 12) + 4)))
      ((pos + 8) + webp_checked_get_le32_typed buf (pos + 4)) end_ flags md mp mf mtp
      (if _h : (webp_checked_get_le32_typed buf ((pos + 12) + 4)).fmod 2 = 1 then 64 else 0) hre
    refine ⟨hi.1, fun mt2 hmt2 j hj0 hj10 => ?_, (hi.2 hmt).2.1, (hi.2 hmt).2.2⟩
    simp only [show ¬ (aI64VecLenTyped mt2 < 10) by omega, hbad, hmag, Bool.not_true, Bool.false_eq_true, hmc, hnxt, ht1, ↓reduceDIte]
    exact (hi.2 hmt).1 mt2 hmt2 j hj0 hj10
  simp only [ht1, ↓reduceDIte]
  by_cases ht2 : webp_checked_get_le32_typed buf (pos + 12) = 1278758998
  · simp only [ht2, ↓reduceDIte]
    have hi := validate_simple_inv buf mt 2 ((pos + 12) + 8)
      (webp_checked_get_le32_typed buf ((pos + 12) + 4))
      (webp_checked_step_chunk_next_typed buf (pos + 12) ((pos + 8) + webp_checked_get_le32_typed buf (pos + 4))
        flags (webp_checked_get_le32_typed buf ((pos + 12) + 4)))
      ((pos + 8) + webp_checked_get_le32_typed buf (pos + 4)) end_ flags md mp mf mtp
      (if _h : (webp_checked_get_le32_typed buf ((pos + 12) + 4)).fmod 2 = 1 then 64 else 0) hre
    refine ⟨hi.1, fun mt2 hmt2 j hj0 hj10 => ?_, (hi.2 hmt).2.1, (hi.2 hmt).2.2⟩
    simp only [show ¬ (aI64VecLenTyped mt2 < 10) by omega, hbad, hmag, Bool.not_true, Bool.false_eq_true, hmc, hnxt, ht1, ht2, ↓reduceDIte]
    exact (hi.2 hmt).1 mt2 hmt2 j hj0 hj10
  simp only [ht2, ↓reduceDIte]
  by_cases ht3 : webp_checked_get_le32_typed buf (pos + 12) = 1480085590
  · simp only [ht3, ↓reduceDIte]
    have hi := validate_vp8x_inv buf mt ((pos + 12) + 8)
      (webp_checked_get_le32_typed buf ((pos + 12) + 4))
      (webp_checked_step_chunk_next_typed buf (pos + 12) ((pos + 8) + webp_checked_get_le32_typed buf (pos + 4))
        flags (webp_checked_get_le32_typed buf ((pos + 12) + 4)))
      ((pos + 8) + webp_checked_get_le32_typed buf (pos + 4)) end_ flags md mp mf mtp mc
      (if _h : (webp_checked_get_le32_typed buf ((pos + 12) + 4)).fmod 2 = 1 then 64 else 0) hre
    refine ⟨hi.1, fun mt2 hmt2 j hj0 hj10 => ?_, (hi.2 hmt).2.1, (hi.2 hmt).2.2⟩
    simp only [show ¬ (aI64VecLenTyped mt2 < 10) by omega, hbad, hmag, Bool.not_true, Bool.false_eq_true, hmc, hnxt, ht1, ht2, ht3, ↓reduceDIte]
    exact (hi.2 hmt).1 mt2 hmt2 j hj0 hj10
  simp only [ht3, ↓reduceDIte]
  have hf := hfail (-3) (by omega)
  refine ⟨hf.1, fun mt2 hmt2 j hj0 hj10 => ?_, hf.2.2.1, hf.2.2.2⟩
  simp only [show ¬ (aI64VecLenTyped mt2 < 10) by omega, hbad, hmag, Bool.not_true, Bool.false_eq_true, hmc, hnxt, ht1, ht2, ht3, ↓reduceDIte]
  exact hf.2.1 mt2 hmt2 j hj0 hj10

/-- Universal Theorem 17: exact agreement between `webp-valid?`, `webp-validate`, and
    `webp-validate-into` for any full-size `meta` (`len >= 10`), and exact equivalence
    `webp-valid? = true <-> rc > 0` (`<-> rc >= 0`). -/
theorem webp_valid_iff_rc_pos_universal
    (buf mt : List Int) (pos end_ flags md mp mf mtp mc : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    let rc_into := webp_checked_webp_meta_rc_typed
      (webp_checked_webp_validate_into_typed buf pos end_ flags md mp mf mtp mc mt)
    let rc := webp_checked_webp_validate_typed buf pos end_ flags md mp mf mtp mc
    rc_into = rc ∧
    (webp_checked_webp_valid_p_typed buf pos end_ flags md mp mf mtp mc = true ↔ rc > 0) ∧
    (webp_checked_webp_valid_p_typed buf pos end_ flags md mp mf mtp mc = true ↔ rc ≥ 0) ∧
    (webp_checked_webp_valid_p_typed buf pos end_ flags md mp mf mtp mc = true ↔ rc_into > 0) := by
  dsimp only
  have hnew_len : 10 ≤ aI64VecLenTyped webp_checked_webp_meta_new_typed := by decide
  have hinv := webp_validate_into_error_hygiene_universal buf mt pos end_ flags md mp mf mtp mc hmt
  have hinv_new := webp_validate_into_error_hygiene_universal buf webp_checked_webp_meta_new_typed
    pos end_ flags md mp mf mtp mc hnew_len
  have hrc_eq : webp_checked_webp_meta_rc_typed
      (webp_checked_webp_validate_into_typed buf pos end_ flags md mp mf mtp mc mt) =
      webp_checked_webp_validate_typed buf pos end_ flags md mp mf mtp mc := by
    unfold webp_checked_webp_validate_typed
    rw [meta_rc_in_bounds _ (by rw [hinv.1]; omega),
        meta_rc_in_bounds _ (by rw [hinv_new.1]; omega)]
    exact hinv.2.1 webp_checked_webp_meta_new_typed hnew_len 0 (by omega) (by omega)
  have hgt_iff : webp_checked_webp_valid_p_typed buf pos end_ flags md mp mf mtp mc = true ↔
      webp_checked_webp_validate_typed buf pos end_ flags md mp mf mtp mc > 0 := by
    unfold webp_checked_webp_valid_p_typed
    simp only [decide_eq_true_eq]
  have hge_iff : webp_checked_webp_validate_typed buf pos end_ flags md mp mf mtp mc > 0 ↔
      webp_checked_webp_validate_typed buf pos end_ flags md mp mf mtp mc ≥ 0 := by
    constructor
    · intro h; omega
    · intro h; have h20 := hinv_new.2.2.2 h; omega
  refine ⟨hrc_eq, hgt_iff, hgt_iff.trans hge_iff, ?_⟩
  rw [hrc_eq]; exact hgt_iff

/-- Universal Theorem 18: `webp-encode-vp8l-1x1-size = 32` and exactness of
    `webp-encode-vp8l-1x1-check` (`-1` on invalid RGBA or bounds, `-12` on undersized `dst`,
    `32` on valid args and capacity). -/
theorem webp_encode_vp8l_1x1_size_and_check_universal (r g b a dst_len wp : Int) :
    webp_checked_webp_encode_vp8l_1x1_size_typed = 32 ∧
    ((r < 0 ∨ r > 255 ∨ g < 0 ∨ g > 255 ∨ b < 0 ∨ b > 255 ∨ a < 0 ∨ a > 255 ∨
      dst_len < 0 ∨ wp < 0 ∨ wp > dst_len) →
      webp_checked_webp_encode_vp8l_1x1_check_typed r g b a dst_len wp = -1) ∧
    ((0 ≤ r ∧ r ≤ 255 ∧ 0 ≤ g ∧ g ≤ 255 ∧ 0 ≤ b ∧ b ≤ 255 ∧ 0 ≤ a ∧ a ≤ 255 ∧
      0 ≤ dst_len ∧ 0 ≤ wp ∧ wp ≤ dst_len ∧ dst_len - wp < 32) →
      webp_checked_webp_encode_vp8l_1x1_check_typed r g b a dst_len wp = -12) ∧
    ((0 ≤ r ∧ r ≤ 255 ∧ 0 ≤ g ∧ g ≤ 255 ∧ 0 ≤ b ∧ b ≤ 255 ∧ 0 ≤ a ∧ a ≤ 255 ∧
      0 ≤ dst_len ∧ 0 ≤ wp ∧ wp ≤ dst_len ∧ 32 ≤ dst_len - wp) →
      webp_checked_webp_encode_vp8l_1x1_check_typed r g b a dst_len wp = 32) := by
  refine ⟨rfl, ?_, ?_, ?_⟩
  · intro hbad
    unfold webp_checked_webp_encode_vp8l_1x1_check_typed webp_checked_u8_ok_p_typed
    have hc : (if _h : (!(decide (r ≥ 0) && decide (r ≤ 255))) = true then true
      else if _h : (!(decide (g ≥ 0) && decide (g ≤ 255))) = true then true
      else if _h : (!(decide (b ≥ 0) && decide (b ≤ 255))) = true then true
      else if _h : (!(decide (a ≥ 0) && decide (a ≤ 255))) = true then true
      else if _h : dst_len < 0 then true
      else if _h : wp < 0 then true
      else decide (wp > dst_len)) = true := by
      rcases hbad with h | h | h | h | h | h | h | h | h | h | h
      · simp only [show (decide (r ≥ 0) && decide (r ≤ 255)) = false by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.not_false, ↓reduceDIte]
      · simp only [show (decide (r ≥ 0) && decide (r ≤ 255)) = false by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.not_false, ↓reduceDIte]
      · split
        · rfl
        · simp only [show (decide (g ≥ 0) && decide (g ≤ 255)) = false by
            simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.not_false, ↓reduceDIte]
      · split
        · rfl
        · simp only [show (decide (g ≥ 0) && decide (g ≤ 255)) = false by
            simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.not_false, ↓reduceDIte]
      · split; · rfl
        split; · rfl
        simp only [show (decide (b ≥ 0) && decide (b ≤ 255)) = false by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.not_false, ↓reduceDIte]
      · split; · rfl
        split; · rfl
        simp only [show (decide (b ≥ 0) && decide (b ≤ 255)) = false by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.not_false, ↓reduceDIte]
      · split; · rfl
        split; · rfl
        split; · rfl
        simp only [show (decide (a ≥ 0) && decide (a ≤ 255)) = false by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.not_false, ↓reduceDIte]
      · split; · rfl
        split; · rfl
        split; · rfl
        simp only [show (decide (a ≥ 0) && decide (a ≤ 255)) = false by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.not_false, ↓reduceDIte]
      · split; · rfl
        split; · rfl
        split; · rfl
        split; · rfl
        simp only [h, ↓reduceDIte]
      · split; · rfl
        split; · rfl
        split; · rfl
        split; · rfl
        split; · rfl
        simp only [h, ↓reduceDIte]
      · split; · rfl
        split; · rfl
        split; · rfl
        split; · rfl
        split; · rfl
        split; · rfl
        simp only [decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte]
  · intro ⟨hr0, hr1, hg0, hg1, hb0, hb1, ha0, ha1, hd0, hw0, hwd, hsmall⟩
    unfold webp_checked_webp_encode_vp8l_1x1_check_typed webp_checked_u8_ok_p_typed
    simp only [show (decide (r ≥ 0) && decide (r ≤ 255)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               show (decide (g ≥ 0) && decide (g ≤ 255)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               show (decide (b ≥ 0) && decide (b ≤ 255)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               show (decide (a ≥ 0) && decide (a ≤ 255)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               Bool.not_true, Bool.false_eq_true,
               show ¬ (dst_len < 0) by omega, show ¬ (wp < 0) by omega,
               show decide (wp > dst_len) = false by simp only [decide_eq_false_iff_not]; omega,
               hsmall, ↓reduceDIte]
  · intro ⟨hr0, hr1, hg0, hg1, hb0, hb1, ha0, ha1, hd0, hw0, hwd, hcap⟩
    unfold webp_checked_webp_encode_vp8l_1x1_check_typed webp_checked_u8_ok_p_typed
    simp only [show (decide (r ≥ 0) && decide (r ≤ 255)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               show (decide (g ≥ 0) && decide (g ≤ 255)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               show (decide (b ≥ 0) && decide (b ≤ 255)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               show (decide (a ≥ 0) && decide (a ≤ 255)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               Bool.not_true, Bool.false_eq_true,
               show ¬ (dst_len < 0) by omega, show ¬ (wp < 0) by omega,
               show decide (wp > dst_len) = false by simp only [decide_eq_false_iff_not]; omega,
               show ¬ (dst_len - wp < 32) by omega, ↓reduceDIte]

/-- Universal Theorem 19: `webp-encode-vp8l-1x1-into` preserves `dst` length for all inputs
    and leaves `dst` completely untouched on `-1` (invalid RGBA/bounds) or `-12` (undersized `dst`). -/
theorem webp_encode_vp8l_1x1_error_leaves_dst_untouched_universal
    (r g b a wp : Int) (dst : List Int) :
    aU8VecLenTyped (webp_checked_webp_encode_vp8l_1x1_into_typed r g b a dst wp) =
      aU8VecLenTyped dst ∧
    (webp_checked_webp_encode_vp8l_1x1_check_typed r g b a (aU8VecLenTyped dst) wp < 0 →
      webp_checked_webp_encode_vp8l_1x1_into_typed r g b a dst wp = dst) := by
  constructor
  · unfold webp_checked_webp_encode_vp8l_1x1_into_typed
    split
    · rfl
    · dsimp only
      repeat (first | rw [put_u8_len] | rw [put_le32_len])
  · intro hneg
    unfold webp_checked_webp_encode_vp8l_1x1_into_typed
    simp only [hneg, ↓reduceDIte]

/-! ## Section 3: Concrete End-to-End Witness Theorems (20..23) -/

private theorem sparseBuf_exists (n : Nat) (f : Nat → Int) :
    ∃ xs : List Int, xs.length = n ∧ ∀ k : Nat, k < n → xs[k]? = some (f k) :=
  ⟨List.ofFn (fun i : Fin n => f i.val), by simp, fun k hk => by simp [hk]⟩

private noncomputable def sparseBuf (n : Nat) (f : Nat → Int) : List Int :=
  Classical.choose (sparseBuf_exists n f)

private theorem sparseBuf_len (n : Nat) (f : Nat → Int) :
    aU8VecLenTyped (sparseBuf n f) = (n : Int) := by
  unfold aU8VecLenTyped sparseBuf
  rw [(Classical.choose_spec (sparseBuf_exists n f)).1]; rfl

private theorem sparseBuf_get (n : Nat) (f : Nat → Int) (j : Int)
    (hj0 : 0 ≤ j) (hj1 : j < (n : Int)) (hf0 : 0 ≤ f j.toNat) (hf1 : f j.toNat < 256) :
    webp_checked_get_u8_typed (sparseBuf n f) j = f j.toNat := by
  unfold webp_checked_get_u8_typed sparseBuf aU8VecLenTyped aU8VecRefTyped aU8Wrap
  have hspec := Classical.choose_spec (sparseBuf_exists n f)
  rw [hspec.1]
  have hcond : ((decide (j ≥ 0)) && (decide (j < Int.ofNat n))) = true := by
    rw [Int.ofNat_eq_natCast]
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hcond, ↓reduceDIte, show ¬ (j < 0) by omega, ↓reduceIte,
             hspec.2 j.toNat (by omega), Option.getD_some]
  omega

private theorem sparseBuf_get_le16 (n : Nat) (f : Nat → Int) (p : Nat)
    (hp : p + 1 < n) (hf0 : 0 ≤ f p ∧ f p < 256) (hf1 : 0 ≤ f (p + 1) ∧ f (p + 1) < 256) :
    webp_checked_get_le16_typed (sparseBuf n f) (p : Int) = f p + f (p + 1) * 256 := by
  unfold webp_checked_get_le16_typed
  have hp1 : ((p : Int) + 1) = ((p + 1 : Nat) : Int) := by omega
  rw [hp1,
      sparseBuf_get n f (p : Int) (by omega) (by omega) (by simpa using hf0.1) (by simpa using hf0.2),
      sparseBuf_get n f ((p + 1 : Nat) : Int) (by omega) (by omega) (by simpa using hf1.1) (by simpa using hf1.2)]
  rfl

private theorem sparseBuf_get_le24 (n : Nat) (f : Nat → Int) (p : Nat)
    (hp : p + 2 < n)
    (hf0 : 0 ≤ f p ∧ f p < 256) (hf1 : 0 ≤ f (p + 1) ∧ f (p + 1) < 256)
    (hf2 : 0 ≤ f (p + 2) ∧ f (p + 2) < 256) :
    webp_checked_get_le24_typed (sparseBuf n f) (p : Int) =
      (f p + f (p + 1) * 256) + f (p + 2) * 65536 := by
  unfold webp_checked_get_le24_typed
  have hp1 : ((p : Int) + 1) = ((p + 1 : Nat) : Int) := by omega
  have hp2 : ((p : Int) + 2) = ((p + 2 : Nat) : Int) := by omega
  rw [hp1, hp2,
      sparseBuf_get n f (p : Int) (by omega) (by omega) (by simpa using hf0.1) (by simpa using hf0.2),
      sparseBuf_get n f ((p + 1 : Nat) : Int) (by omega) (by omega) (by simpa using hf1.1) (by simpa using hf1.2),
      sparseBuf_get n f ((p + 2 : Nat) : Int) (by omega) (by omega)
        (by rw [Int.toNat_natCast]; exact hf2.1) (by rw [Int.toNat_natCast]; exact hf2.2)]
  rfl

private theorem sparseBuf_get_le32 (n : Nat) (f : Nat → Int) (p : Nat)
    (hp : p + 3 < n)
    (hf0 : 0 ≤ f p ∧ f p < 256) (hf1 : 0 ≤ f (p + 1) ∧ f (p + 1) < 256)
    (hf2 : 0 ≤ f (p + 2) ∧ f (p + 2) < 256) (hf3 : 0 ≤ f (p + 3) ∧ f (p + 3) < 256) :
    webp_checked_get_le32_typed (sparseBuf n f) (p : Int) =
      ((f p + f (p + 1) * 256) + f (p + 2) * 65536) + f (p + 3) * 16777216 := by
  unfold webp_checked_get_le32_typed
  have hp1 : ((p : Int) + 1) = ((p + 1 : Nat) : Int) := by omega
  have hp2 : ((p : Int) + 2) = ((p + 2 : Nat) : Int) := by omega
  have hp3 : ((p : Int) + 3) = ((p + 3 : Nat) : Int) := by omega
  rw [hp1, hp2, hp3,
      sparseBuf_get n f (p : Int) (by omega) (by omega) (by simpa using hf0.1) (by simpa using hf0.2),
      sparseBuf_get n f ((p + 1 : Nat) : Int) (by omega) (by omega) (by simpa using hf1.1) (by simpa using hf1.2),
      sparseBuf_get n f ((p + 2 : Nat) : Int) (by omega) (by omega)
        (by rw [Int.toNat_natCast]; exact hf2.1) (by rw [Int.toNat_natCast]; exact hf2.2),
      sparseBuf_get n f ((p + 3 : Nat) : Int) (by omega) (by omega)
        (by rw [Int.toNat_natCast]; exact hf3.1) (by rw [Int.toNat_natCast]; exact hf3.2)]
  rfl

private theorem dirtyMeta_exists :
    ∃ xs : List Int, xs.length = 10 ∧ ∀ k : Nat, k < 10 → xs[k]? = some 170 :=
  sparseBuf_exists 10 (fun _ => 170)

private noncomputable def dirtyMeta : List Int :=
  Classical.choose dirtyMeta_exists

private theorem dirtyMeta_len : aI64VecLenTyped dirtyMeta = 10 := by
  unfold aI64VecLenTyped dirtyMeta
  rw [(Classical.choose_spec dirtyMeta_exists).1]; rfl

private theorem get_le32_put_le32_same_const (xs : List Int) (p v b0 b1 b2 b3 : Int)
    (hp0 : 0 ≤ p) (hp3 : p + 3 < aU8VecLenTyped xs)
    (hb0 : aFxAndInt v 255 = b0) (hb1 : aFxAndInt (aFxShrInt v 8) 255 = b1)
    (hb2 : aFxAndInt (aFxShrInt v 16) 255 = b2) (hb3 : aFxAndInt (aFxShrInt v 24) 255 = b3)
    (hr0 : 0 ≤ b0 ∧ b0 ≤ 255) (hr1 : 0 ≤ b1 ∧ b1 ≤ 255)
    (hr2 : 0 ≤ b2 ∧ b2 ≤ 255) (hr3 : 0 ≤ b3 ∧ b3 ≤ 255) :
    webp_checked_get_le32_typed (webp_checked_put_le32_typed xs p v) p =
      ((b0 + b1 * 256) + b2 * 65536) + b3 * 16777216 := by
  unfold webp_checked_get_le32_typed webp_checked_put_le32_typed
  rw [hb0, hb1, hb2, hb3]
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_same _ _ _ (by omega) (by omega) hr0.1 hr0.2,
      get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len]; omega) hr1.1 hr1.2,
      get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_same _ _ _ (by omega) (by simp only [put_u8_len]; omega) hr2.1 hr2.2,
      get_u8_put_u8_same _ _ _ (by omega) (by simp only [put_u8_len]; omega) hr3.1 hr3.2]

private noncomputable def witnessEncDst : List Int :=
  sparseBuf 32 (fun _ => 170)

/-- Witness Theorem 20: canonical `webp-encode-vp8l-1x1-into` -> `webp-validate-into` round-trip
    for opaque RGBA `(255, 128, 64, 255)` (`has_alpha = 0`) and transparent RGBA `(10, 20, 30, 128)`
    (`has_alpha = 1`), both accepted with `rc = 32`, `format_kind = 2`, `1x1`, and exact 10-slot metadata. -/
theorem witness_encode_vp8l_1x1_roundtrip :
    let enc_op := webp_checked_webp_encode_vp8l_1x1_into_typed 255 128 64 255 witnessEncDst 0
    let enc_tr := webp_checked_webp_encode_vp8l_1x1_into_typed 10 20 30 128 witnessEncDst 0
    let res_op := webp_checked_webp_validate_into_typed enc_op 0 32 0 16384 16777216 100 16777216 64 dirtyMeta
    let res_tr := webp_checked_webp_validate_into_typed enc_tr 0 32 0 16384 16777216 100 16777216 64 dirtyMeta
    webp_checked_webp_meta_rc_typed res_op = 32 ∧
    aI64VecRefTyped res_op 1 = 2 ∧
    aI64VecRefTyped res_op 2 = 1 ∧
    aI64VecRefTyped res_op 3 = 1 ∧
    aI64VecRefTyped res_op 4 = 1 ∧
    aI64VecRefTyped res_op 5 = 1 ∧
    aI64VecRefTyped res_op 6 = 1 ∧
    aI64VecRefTyped res_op 7 = 0 ∧
    aI64VecRefTyped res_op 8 = 32 ∧
    aI64VecRefTyped res_op 9 = 0 ∧
    webp_checked_webp_valid_p_typed enc_op 0 32 0 16384 16777216 100 16777216 64 = true ∧
    webp_checked_webp_meta_rc_typed res_tr = 32 ∧
    aI64VecRefTyped res_tr 1 = 2 ∧
    aI64VecRefTyped res_tr 7 = 1 ∧
    webp_checked_webp_valid_p_typed enc_tr 0 32 0 16384 16777216 100 16777216 64 = true := by
  dsimp only
  have hdst_len : aU8VecLenTyped witnessEncDst = 32 := sparseBuf_len 32 (fun _ => 170)
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hround : ∀ (r g b a : Int),
      0 ≤ r → r ≤ 255 → 0 ≤ g → g ≤ 255 → 0 ≤ b → b ≤ 255 → 0 ≤ a → a ≤ 255 →
      let enc := webp_checked_webp_encode_vp8l_1x1_into_typed r g b a witnessEncDst 0
      webp_checked_webp_validate_into_typed enc 0 32 0 16384 16777216 100 16777216 64 dirtyMeta =
        webp_checked_meta_write_typed dirtyMeta 32 2 1 1 1 1 1 (if a = 255 then 0 else 1) 32 0 := by
    intro r g b a hr0 hr1 hg0 hg1 hb0 hb1 ha0 ha1
    dsimp only
    have hchk : webp_checked_webp_encode_vp8l_1x1_check_typed r g b a (aU8VecLenTyped witnessEncDst) 0 = 32 := by
      rw [hdst_len]
      exact (webp_encode_vp8l_1x1_size_and_check_universal r g b a 32 0).2.2.2
        ⟨hr0, hr1, hg0, hg1, hb0, hb1, ha0, ha1, by omega, by omega, by omega, by omega⟩
    have henc_len : aU8VecLenTyped (webp_checked_webp_encode_vp8l_1x1_into_typed r g b a witnessEncDst 0) = 32 := by
      rw [(webp_encode_vp8l_1x1_error_leaves_dst_untouched_universal r g b a 0 witnessEncDst).1, hdst_len]
    have hunf : webp_checked_webp_encode_vp8l_1x1_into_typed r g b a witnessEncDst 0 =
        webp_checked_put_u8_typed (webp_checked_put_u8_typed (webp_checked_put_u8_typed
          (webp_checked_put_u8_typed (webp_checked_put_u8_typed (webp_checked_put_u8_typed
            (webp_checked_put_u8_typed
              (webp_checked_put_le32_typed (webp_checked_put_u8_typed
                (webp_checked_put_le32_typed (webp_checked_put_le32_typed
                  (webp_checked_put_le32_typed (webp_checked_put_le32_typed
                    (webp_checked_put_le32_typed witnessEncDst 0 1179011410)
                    (0 + 4) 24) (0 + 8) 1346520407)
                  (0 + 12) 1278758998) (0 + 16) 12)
                (0 + 20) 47) (0 + 21) (if _h : a = 255 then 0 else 268435456))
              (0 + 25) (40 + aFxAndInt g 3 * 64)) (0 + 26) (aFxShrInt g 2 + 64))
            (0 + 27) (1 + aFxAndInt r 127 * 2)) (0 + 28) (aFxShrInt r 7 + 10 + aFxAndInt b 15 * 16))
          (0 + 29) (aFxShrInt b 4 + 80 + aFxAndInt a 1 * 128)) (0 + 30) (aFxShrInt a 1 + 128)) (0 + 31) 0 := by
      unfold webp_checked_webp_encode_vp8l_1x1_into_typed
      rw [hchk]
      simp only [show ¬ ((32 : Int) < 0) by omega, ↓reduceDIte]
    have h0 : webp_checked_get_le32_typed (webp_checked_webp_encode_vp8l_1x1_into_typed r g b a witnessEncDst 0) 0 = 1179011410 := by
      rw [hunf]
      repeat (first | rw [get_le32_put_u8_ne _ _ _ _ (by omega)] | rw [get_le32_put_le32_ne _ _ _ _ (by omega)])
      exact get_le32_put_le32_same_const witnessEncDst 0 1179011410 82 73 70 70 (by omega) (by rw [hdst_len]; omega)
        (by decide) (by decide) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)
    have h4 : webp_checked_get_le32_typed (webp_checked_webp_encode_vp8l_1x1_into_typed r g b a witnessEncDst 0) 4 = 24 := by
      rw [hunf]
      repeat (first | rw [get_le32_put_u8_ne _ _ _ _ (by omega)] | rw [get_le32_put_le32_ne _ _ _ _ (by omega)])
      exact get_le32_put_le32_same_const _ 4 24 24 0 0 0 (by omega) (by rw [put_le32_len, hdst_len]; omega)
        (by decide) (by decide) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)
    have h8 : webp_checked_get_le32_typed (webp_checked_webp_encode_vp8l_1x1_into_typed r g b a witnessEncDst 0) 8 = 1346520407 := by
      rw [hunf]
      repeat (first | rw [get_le32_put_u8_ne _ _ _ _ (by omega)] | rw [get_le32_put_le32_ne _ _ _ _ (by omega)])
      exact get_le32_put_le32_same_const _ 8 1346520407 87 69 66 80 (by omega) (by simp only [put_le32_len, hdst_len]; omega)
        (by decide) (by decide) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)
    have h12 : webp_checked_get_le32_typed (webp_checked_webp_encode_vp8l_1x1_into_typed r g b a witnessEncDst 0) 12 = 1278758998 := by
      rw [hunf]
      repeat (first | rw [get_le32_put_u8_ne _ _ _ _ (by omega)] | rw [get_le32_put_le32_ne _ _ _ _ (by omega)])
      exact get_le32_put_le32_same_const _ 12 1278758998 86 80 56 76 (by omega) (by simp only [put_le32_len, hdst_len]; omega)
        (by decide) (by decide) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)
    have h16 : webp_checked_get_le32_typed (webp_checked_webp_encode_vp8l_1x1_into_typed r g b a witnessEncDst 0) 16 = 12 := by
      rw [hunf]
      repeat (first | rw [get_le32_put_u8_ne _ _ _ _ (by omega)] | rw [get_le32_put_le32_ne _ _ _ _ (by omega)])
      exact get_le32_put_le32_same_const _ 16 12 12 0 0 0 (by omega) (by simp only [put_le32_len, hdst_len]; omega)
        (by decide) (by decide) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)
    have h20 : webp_checked_get_u8_typed (webp_checked_webp_encode_vp8l_1x1_into_typed r g b a witnessEncDst 0) 20 = 47 := by
      rw [hunf]
      repeat (first | rw [get_u8_put_u8_ne _ _ _ _ (by omega)] | rw [get_u8_put_le32_ne _ _ _ _ (by omega) (by omega) (by omega) (by omega)])
      exact get_u8_put_u8_same _ 20 47 (by omega) (by simp only [put_le32_len, hdst_len]; omega) (by omega) (by omega)
    have h21 : webp_checked_get_le32_typed (webp_checked_webp_encode_vp8l_1x1_into_typed r g b a witnessEncDst 0) 21 =
        if a = 255 then 0 else 268435456 := by
      rw [hunf]
      repeat (rw [get_le32_put_u8_ne _ _ _ _ (by omega)])
      by_cases ha : a = 255
      · simp only [ha, ↓reduceDIte, ↓reduceIte]
        exact get_le32_put_le32_same_const _ 21 0 0 0 0 0 (by omega) (by simp only [put_u8_len, put_le32_len, hdst_len]; omega)
          (by decide) (by decide) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)
      · simp only [ha, ↓reduceDIte, ↓reduceIte]
        exact get_le32_put_le32_same_const _ 21 268435456 0 0 0 16 (by omega) (by simp only [put_u8_len, put_le32_len, hdst_len]; omega)
          (by decide) (by decide) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)
    have hmag : webp_checked_webp_has_magic_p_typed (webp_checked_webp_encode_vp8l_1x1_into_typed r g b a witnessEncDst 0) 0 32 = true := by
      unfold webp_checked_webp_has_magic_p_typed webp_checked_check_bounds_typed
      rw [henc_len, h0, show (0 + 8 : Int) = 8 by omega, h8, show (0 + 4 : Int) = 4 by omega, h4]; decide
    have hstep : webp_checked_step_chunk_next_typed (webp_checked_webp_encode_vp8l_1x1_into_typed r g b a witnessEncDst 0) 12 32 0 12 = 32 := by
      unfold webp_checked_step_chunk_next_typed; simp only [show ((decide ((12 : Int) < 0)) || (decide ((12 : Int) > (32 - 12) - 8))) = false by decide,
        show ¬ (Int.fmod 12 2 = 1) by decide, Bool.false_eq_true, ↓reduceDIte]; omega
    have hvp8l : webp_checked_vp8l_parse_wha_typed (webp_checked_webp_encode_vp8l_1x1_into_typed r g b a witnessEncDst 0) 20 12 =
        if a = 255 then 32769 else 1073774593 := by
      unfold webp_checked_vp8l_parse_wha_typed
      rw [h20, show (20 + 1 : Int) = 21 by omega, h21]
      by_cases ha : a = 255 <;> simp only [ha, ↓reduceIte] <;> decide
    unfold webp_checked_webp_validate_into_typed
    rw [dirtyMeta_len, henc_len, hmag]
    simp only [show ¬ ((10 : Int) < 10) by omega, show webp_checked_check_bounds_typed 32 0 32 = true by decide,
               show webp_checked_webp_flags_valid_p_typed 0 = true by decide,
               Bool.not_true, Bool.false_eq_true, show ¬ ((16384 : Int) < 0) by omega,
               show ¬ ((16777216 : Int) < 0) by omega, show ¬ ((100 : Int) < 0) by omega,
               show ¬ ((64 : Int) < 0) by omega, show ¬ ((64 : Int) < 1) by omega,
               show (0 + 4 : Int) = 4 by omega, h4, show (0 + 8 + 24 : Int) = 32 by omega,
               show (0 + 12 : Int) = 12 by omega, h12, show (12 + 4 : Int) = 16 by omega, h16,
               hstep, show (12 + 8 : Int) = 20 by omega,
               show ¬ ((32 : Int) < 0) by omega, show ¬ ((1278758998 : Int) = 540561494) by omega,
               show (Int.fmod 12 2 = 1) = False by decide, ↓reduceDIte]
    unfold webp_checked_validate_simple_typed
    simp only [show ¬ ((2 : Int) = 1) by omega, hvp8l, ↓reduceDIte]
    by_cases ha : a = 255
    · simp only [ha, ↓reduceIte, show aFxAndInt (aFxShrInt 32769 15) 32767 = 1 by decide,
                 show aFxAndInt 32769 32767 = 1 by decide, show aFxShrInt 32769 30 = 0 by decide,
                 show ¬ ((32769 : Int) < 0) by omega, show ¬ ((1 : Int) > 16384) by omega,
                 show ¬ ((1 : Int) > webp_checked_div_pos_typed 16777216 1) by decide,
                 show ¬ ((100 : Int) < 1) by omega, show ¬ ((32 : Int) < 32) by omega,
                 show (1 * 1 : Int) = 1 by omega, decide_true, decide_false,
                 Bool.not_true, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]
    · simp only [ha, ↓reduceIte, show aFxAndInt (aFxShrInt 1073774593 15) 32767 = 1 by decide,
                 show aFxAndInt 1073774593 32767 = 1 by decide, show aFxShrInt 1073774593 30 = 1 by decide,
                 show ¬ ((1073774593 : Int) < 0) by omega, show ¬ ((1 : Int) > 16384) by omega,
                 show ¬ ((1 : Int) > webp_checked_div_pos_typed 16777216 1) by decide,
                 show ¬ ((100 : Int) < 1) by omega, show ¬ ((32 : Int) < 32) by omega,
                 show (1 * 1 : Int) = 1 by omega, decide_true, decide_false,
                 Bool.not_true, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]
  have hop := hround 255 128 64 255 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  have htr := hround 10 20 30 128 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  simp only [↓reduceIte, show ¬ ((128 : Int) = 255) by omega] at hop htr
  have hrc_op : webp_checked_webp_meta_rc_typed
      (webp_checked_webp_validate_into_typed
        (webp_checked_webp_encode_vp8l_1x1_into_typed 255 128 64 255 witnessEncDst 0)
        0 32 0 16384 16777216 100 16777216 64 dirtyMeta) = 32 := by
    rw [hop]; exact meta_write_rc dirtyMeta hge10 32 2 1 1 1 1 1 0 32 0
  have hrc_tr : webp_checked_webp_meta_rc_typed
      (webp_checked_webp_validate_into_typed
        (webp_checked_webp_encode_vp8l_1x1_into_typed 10 20 30 128 witnessEncDst 0)
        0 32 0 16384 16777216 100 16777216 64 dirtyMeta) = 32 := by
    rw [htr]; exact meta_write_rc dirtyMeta hge10 32 2 1 1 1 1 1 1 32 0
  have hval_op : webp_checked_webp_valid_p_typed
      (webp_checked_webp_encode_vp8l_1x1_into_typed 255 128 64 255 witnessEncDst 0)
      0 32 0 16384 16777216 100 16777216 64 = true := by
    exact ((webp_valid_iff_rc_pos_universal _ dirtyMeta 0 32 0 16384 16777216 100 16777216 64 hge10).2.2.2).mpr
      (by rw [hrc_op]; omega)
  have hval_tr : webp_checked_webp_valid_p_typed
      (webp_checked_webp_encode_vp8l_1x1_into_typed 10 20 30 128 witnessEncDst 0)
      0 32 0 16384 16777216 100 16777216 64 = true := by
    exact ((webp_valid_iff_rc_pos_universal _ dirtyMeta 0 32 0 16384 16777216 100 16777216 64 hge10).2.2.2).mpr
      (by rw [hrc_tr]; omega)
  refine ⟨hrc_op, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hval_op, hrc_tr, ?_, ?_, hval_tr⟩
  · rw [hop, meta_write_ref dirtyMeta hge10 32 2 1 1 1 1 1 0 32 0 1 (by omega) (by omega)]; rfl
  · rw [hop, meta_write_ref dirtyMeta hge10 32 2 1 1 1 1 1 0 32 0 2 (by omega) (by omega)]; rfl
  · rw [hop, meta_write_ref dirtyMeta hge10 32 2 1 1 1 1 1 0 32 0 3 (by omega) (by omega)]; rfl
  · rw [hop, meta_write_ref dirtyMeta hge10 32 2 1 1 1 1 1 0 32 0 4 (by omega) (by omega)]; rfl
  · rw [hop, meta_write_ref dirtyMeta hge10 32 2 1 1 1 1 1 0 32 0 5 (by omega) (by omega)]; rfl
  · rw [hop, meta_write_ref dirtyMeta hge10 32 2 1 1 1 1 1 0 32 0 6 (by omega) (by omega)]; rfl
  · rw [hop, meta_write_ref dirtyMeta hge10 32 2 1 1 1 1 1 0 32 0 7 (by omega) (by omega)]; rfl
  · rw [hop, meta_write_ref dirtyMeta hge10 32 2 1 1 1 1 1 0 32 0 8 (by omega) (by omega)]; rfl
  · rw [hop, meta_write_ref dirtyMeta hge10 32 2 1 1 1 1 1 0 32 0 9 (by omega) (by omega)]; rfl
  · rw [htr, meta_write_ref dirtyMeta hge10 32 2 1 1 1 1 1 1 32 0 1 (by omega) (by omega)]; rfl
  · rw [htr, meta_write_ref dirtyMeta hge10 32 2 1 1 1 1 1 1 32 0 7 (by omega) (by omega)]; rfl

private def simpleVp8Byte : Nat → Int
  | 0 => 82  | 1 => 73  | 2 => 70  | 3 => 70     -- "RIFF"
  | 4 => 22  | 5 => 0   | 6 => 0   | 7 => 0      -- riff_size = 22 (total 30)
  | 8 => 87  | 9 => 69  | 10 => 66 | 11 => 80    -- "WEBP"
  | 12 => 86 | 13 => 80 | 14 => 56 | 15 => 32    -- "VP8 "
  | 16 => 10 | 17 => 0  | 18 => 0  | 19 => 0     -- sz = 10
  | 20 => 16 | 21 => 0  | 22 => 0                -- keyframe, ver=0, show=1, p0=0
  | 23 => 157 | 24 => 1 | 25 => 42               -- 0x9D 0x01 0x2A start code
  | 26 => 4  | 27 => 0                           -- w = 4
  | 28 => 2  | 29 => 0                           -- h = 2
  | _ => 0

private noncomputable def witnessSimpleVp8Buf : List Int :=
  sparseBuf 30 simpleVp8Byte

/-- Witness Theorem 21: valid simple lossy `VP8 ` 4x2 WebP (30 B) is accepted with
    `rc = 30`, `format_kind = 1`, and exact 10-slot metadata `[30, 1, 4, 2, 1, 1, 8, 0, 30, 0]`. -/
theorem witness_simple_vp8_accepted :
    let res := webp_checked_webp_validate_into_typed witnessSimpleVp8Buf 0 30 0 16384 16777216 100 16777216 64 dirtyMeta
    webp_checked_webp_meta_rc_typed res = 30 ∧
    aI64VecRefTyped res 1 = 1 ∧
    aI64VecRefTyped res 2 = 4 ∧
    aI64VecRefTyped res 3 = 2 ∧
    aI64VecRefTyped res 4 = 1 ∧
    aI64VecRefTyped res 5 = 1 ∧
    aI64VecRefTyped res 6 = 8 ∧
    aI64VecRefTyped res 7 = 0 ∧
    aI64VecRefTyped res 8 = 30 ∧
    aI64VecRefTyped res 9 = 0 ∧
    webp_checked_webp_valid_p_typed witnessSimpleVp8Buf 0 30 0 16384 16777216 100 16777216 64 = true := by
  dsimp only
  have hlen : aU8VecLenTyped witnessSimpleVp8Buf = 30 := sparseBuf_len 30 simpleVp8Byte
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have h0 : webp_checked_get_le32_typed witnessSimpleVp8Buf 0 = 1179011410 :=
    sparseBuf_get_le32 30 simpleVp8Byte 0 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h4 : webp_checked_get_le32_typed witnessSimpleVp8Buf 4 = 22 :=
    sparseBuf_get_le32 30 simpleVp8Byte 4 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h8 : webp_checked_get_le32_typed witnessSimpleVp8Buf 8 = 1346520407 :=
    sparseBuf_get_le32 30 simpleVp8Byte 8 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h12 : webp_checked_get_le32_typed witnessSimpleVp8Buf 12 = 540561494 :=
    sparseBuf_get_le32 30 simpleVp8Byte 12 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h16 : webp_checked_get_le32_typed witnessSimpleVp8Buf 16 = 10 :=
    sparseBuf_get_le32 30 simpleVp8Byte 16 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h20 : webp_checked_get_le24_typed witnessSimpleVp8Buf 20 = 16 :=
    sparseBuf_get_le24 30 simpleVp8Byte 20 (by omega) (by decide) (by decide) (by decide)
  have h23 : webp_checked_get_u8_typed witnessSimpleVp8Buf 23 = 157 :=
    sparseBuf_get 30 simpleVp8Byte 23 (by omega) (by omega) (by decide) (by decide)
  have h24 : webp_checked_get_u8_typed witnessSimpleVp8Buf 24 = 1 :=
    sparseBuf_get 30 simpleVp8Byte 24 (by omega) (by omega) (by decide) (by decide)
  have h25 : webp_checked_get_u8_typed witnessSimpleVp8Buf 25 = 42 :=
    sparseBuf_get 30 simpleVp8Byte 25 (by omega) (by omega) (by decide) (by decide)
  have h26 : webp_checked_get_le16_typed witnessSimpleVp8Buf 26 = 4 :=
    sparseBuf_get_le16 30 simpleVp8Byte 26 (by omega) (by decide) (by decide)
  have h28 : webp_checked_get_le16_typed witnessSimpleVp8Buf 28 = 2 :=
    sparseBuf_get_le16 30 simpleVp8Byte 28 (by omega) (by decide) (by decide)
  have hmag : webp_checked_webp_has_magic_p_typed witnessSimpleVp8Buf 0 30 = true := by
    unfold webp_checked_webp_has_magic_p_typed webp_checked_check_bounds_typed
    rw [hlen, h0, show (0 + 8 : Int) = 8 by omega, h8, show (0 + 4 : Int) = 4 by omega, h4]; decide
  have hvp8 : webp_checked_vp8_parse_wh_typed witnessSimpleVp8Buf 20 10 = 131074 := by
    unfold webp_checked_vp8_parse_wh_typed
    rw [h20, show (20 + 3 : Int) = 23 by omega, h23, show (20 + 4 : Int) = 24 by omega, h24,
        show (20 + 5 : Int) = 25 by omega, h25, show (20 + 6 : Int) = 26 by omega, h26,
        show (20 + 8 : Int) = 28 by omega, h28]; decide
  have hres : webp_checked_webp_validate_into_typed witnessSimpleVp8Buf 0 30 0 16384 16777216 100 16777216 64 dirtyMeta =
      webp_checked_meta_write_typed dirtyMeta 30 1 4 2 1 1 8 0 30 0 := by
    unfold webp_checked_webp_validate_into_typed
    rw [dirtyMeta_len, hlen, hmag]
    simp only [show ¬ ((10 : Int) < 10) by omega, show webp_checked_check_bounds_typed 30 0 30 = true by decide,
               show webp_checked_webp_flags_valid_p_typed 0 = true by decide,
               Bool.not_true, Bool.false_eq_true, show ¬ ((16384 : Int) < 0) by omega,
               show ¬ ((16777216 : Int) < 0) by omega, show ¬ ((100 : Int) < 0) by omega,
               show ¬ ((64 : Int) < 0) by omega, show ¬ ((64 : Int) < 1) by omega,
               show (0 + 4 : Int) = 4 by omega, h4, show (0 + 8 + 22 : Int) = 30 by omega,
               show (0 + 12 : Int) = 12 by omega, h12, show (12 + 4 : Int) = 16 by omega, h16,
               show webp_checked_step_chunk_next_typed witnessSimpleVp8Buf 12 30 0 10 = 30 by decide,
               show (12 + 8 : Int) = 20 by omega, show ¬ ((30 : Int) < 0) by omega,
               show (Int.fmod 10 2 = 1) = False by decide, ↓reduceDIte]
    unfold webp_checked_validate_simple_typed
    simp only [hvp8, show aFxShrInt 131074 15 = 4 by decide, show aFxAndInt 131074 32767 = 2 by decide,
               show ¬ ((131074 : Int) < 0) by omega, show ¬ ((4 : Int) > 16384) by omega,
               show ¬ ((2 : Int) > 16384) by omega,
               show ¬ ((2 : Int) > webp_checked_div_pos_typed 16777216 4) by decide,
               show ¬ ((100 : Int) < 1) by omega, show ¬ ((30 : Int) < 30) by omega,
               show (4 * 2 : Int) = 8 by omega, decide_true, decide_false,
               Bool.not_true, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]
  have hrc : webp_checked_webp_meta_rc_typed
      (webp_checked_webp_validate_into_typed witnessSimpleVp8Buf 0 30 0 16384 16777216 100 16777216 64 dirtyMeta) = 30 := by
    rw [hres]; exact meta_write_rc dirtyMeta hge10 30 1 4 2 1 1 8 0 30 0
  have hval : webp_checked_webp_valid_p_typed witnessSimpleVp8Buf 0 30 0 16384 16777216 100 16777216 64 = true :=
    ((webp_valid_iff_rc_pos_universal witnessSimpleVp8Buf dirtyMeta 0 30 0 16384 16777216 100 16777216 64 hge10).2.2.2).mpr
      (by rw [hrc]; omega)
  refine ⟨hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hval⟩
  all_goals
    rw [hres, meta_write_ref dirtyMeta hge10 30 1 4 2 1 1 8 0 30 0 _ (by omega) (by omega)]; rfl

private def vp8xStillAlphByte : Nat → Int
  | 0 => 82  | 1 => 73  | 2 => 70  | 3 => 70     -- "RIFF"
  | 4 => 54  | 5 => 0   | 6 => 0   | 7 => 0      -- riff_size = 54 (total 62)
  | 8 => 87  | 9 => 69  | 10 => 66 | 11 => 80    -- "WEBP"
  | 12 => 86 | 13 => 80 | 14 => 56 | 15 => 88    -- "VP8X"
  | 16 => 10 | 17 => 0  | 18 => 0  | 19 => 0     -- sz = 10
  | 20 => 16                                      -- alpha flag (0x10)
  | 24 => 1  | 25 => 0  | 26 => 0                -- cw - 1 = 1 -> cw = 2
  | 27 => 1  | 28 => 0  | 29 => 0                -- ch - 1 = 1 -> ch = 2
  | 30 => 65 | 31 => 76 | 32 => 80 | 33 => 72    -- "ALPH"
  | 34 => 5  | 35 => 0  | 36 => 0  | 37 => 0     -- sz = 5 (odd + 1B zero pad at 43 -> next 44)
  | 38 => 0                                       -- raw uncompressed alpha (4 bytes = 2*2)
  | 44 => 86 | 45 => 80 | 46 => 56 | 47 => 32    -- "VP8 "
  | 48 => 10 | 49 => 0  | 50 => 0  | 51 => 0     -- sz = 10
  | 52 => 16 | 53 => 0  | 54 => 0                -- keyframe, ver=0, show=1, p0=0
  | 55 => 157 | 56 => 1 | 57 => 42               -- 0x9D 0x01 0x2A
  | 58 => 2  | 59 => 0                           -- w = 2
  | 60 => 2  | 61 => 0                           -- h = 2
  | _ => 0

private noncomputable def witnessVp8xStillAlphBuf : List Int :=
  sparseBuf 62 vp8xStillAlphByte

/-- Witness Theorem 22: valid extended still `VP8X` + odd-padded `ALPH` + `VP8 ` 2x2 WebP (62 B)
    is accepted even under `FLAG-STRICT-PAD` (`flags = 2`) with `rc = 62`, `format_kind = 3`,
    `has_alpha = 1`, and exact 10-slot metadata `[62, 3, 2, 2, 1, 3, 4, 1, 62, 66]`. -/
theorem witness_vp8x_still_alph_vp8_accepted :
    let res := webp_checked_webp_validate_into_typed witnessVp8xStillAlphBuf 0 62 2 16384 16777216 100 16777216 64 dirtyMeta
    webp_checked_webp_meta_rc_typed res = 62 ∧
    aI64VecRefTyped res 1 = 3 ∧
    aI64VecRefTyped res 2 = 2 ∧
    aI64VecRefTyped res 3 = 2 ∧
    aI64VecRefTyped res 4 = 1 ∧
    aI64VecRefTyped res 5 = 3 ∧
    aI64VecRefTyped res 6 = 4 ∧
    aI64VecRefTyped res 7 = 1 ∧
    aI64VecRefTyped res 8 = 62 ∧
    aI64VecRefTyped res 9 = 66 ∧
    webp_checked_webp_valid_p_typed witnessVp8xStillAlphBuf 0 62 2 16384 16777216 100 16777216 64 = true := by
  dsimp only
  have hlen : aU8VecLenTyped witnessVp8xStillAlphBuf = 62 := sparseBuf_len 62 vp8xStillAlphByte
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have h0 : webp_checked_get_le32_typed witnessVp8xStillAlphBuf 0 = 1179011410 :=
    sparseBuf_get_le32 62 vp8xStillAlphByte 0 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h4 : webp_checked_get_le32_typed witnessVp8xStillAlphBuf 4 = 54 :=
    sparseBuf_get_le32 62 vp8xStillAlphByte 4 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h8 : webp_checked_get_le32_typed witnessVp8xStillAlphBuf 8 = 1346520407 :=
    sparseBuf_get_le32 62 vp8xStillAlphByte 8 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h12 : webp_checked_get_le32_typed witnessVp8xStillAlphBuf 12 = 1480085590 :=
    sparseBuf_get_le32 62 vp8xStillAlphByte 12 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h16 : webp_checked_get_le32_typed witnessVp8xStillAlphBuf 16 = 10 :=
    sparseBuf_get_le32 62 vp8xStillAlphByte 16 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h20 : webp_checked_get_u8_typed witnessVp8xStillAlphBuf 20 = 16 :=
    sparseBuf_get 62 vp8xStillAlphByte 20 (by omega) (by omega) (by decide) (by decide)
  have h21 : webp_checked_get_u8_typed witnessVp8xStillAlphBuf 21 = 0 :=
    sparseBuf_get 62 vp8xStillAlphByte 21 (by omega) (by omega) (by decide) (by decide)
  have h22 : webp_checked_get_u8_typed witnessVp8xStillAlphBuf 22 = 0 :=
    sparseBuf_get 62 vp8xStillAlphByte 22 (by omega) (by omega) (by decide) (by decide)
  have h23 : webp_checked_get_u8_typed witnessVp8xStillAlphBuf 23 = 0 :=
    sparseBuf_get 62 vp8xStillAlphByte 23 (by omega) (by omega) (by decide) (by decide)
  have h24 : webp_checked_get_le24_typed witnessVp8xStillAlphBuf 24 = 1 :=
    sparseBuf_get_le24 62 vp8xStillAlphByte 24 (by omega) (by decide) (by decide) (by decide)
  have h27 : webp_checked_get_le24_typed witnessVp8xStillAlphBuf 27 = 1 :=
    sparseBuf_get_le24 62 vp8xStillAlphByte 27 (by omega) (by decide) (by decide) (by decide)
  have h30 : webp_checked_get_le32_typed witnessVp8xStillAlphBuf 30 = 1213221953 :=
    sparseBuf_get_le32 62 vp8xStillAlphByte 30 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h34 : webp_checked_get_le32_typed witnessVp8xStillAlphBuf 34 = 5 :=
    sparseBuf_get_le32 62 vp8xStillAlphByte 34 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h38 : webp_checked_get_u8_typed witnessVp8xStillAlphBuf 38 = 0 :=
    sparseBuf_get 62 vp8xStillAlphByte 38 (by omega) (by omega) (by decide) (by decide)
  have h43 : webp_checked_get_u8_typed witnessVp8xStillAlphBuf 43 = 0 :=
    sparseBuf_get 62 vp8xStillAlphByte 43 (by omega) (by omega) (by decide) (by decide)
  have h44 : webp_checked_get_le32_typed witnessVp8xStillAlphBuf 44 = 540561494 :=
    sparseBuf_get_le32 62 vp8xStillAlphByte 44 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h48 : webp_checked_get_le32_typed witnessVp8xStillAlphBuf 48 = 10 :=
    sparseBuf_get_le32 62 vp8xStillAlphByte 48 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h52 : webp_checked_get_le24_typed witnessVp8xStillAlphBuf 52 = 16 :=
    sparseBuf_get_le24 62 vp8xStillAlphByte 52 (by omega) (by decide) (by decide) (by decide)
  have h55 : webp_checked_get_u8_typed witnessVp8xStillAlphBuf 55 = 157 :=
    sparseBuf_get 62 vp8xStillAlphByte 55 (by omega) (by omega) (by decide) (by decide)
  have h56 : webp_checked_get_u8_typed witnessVp8xStillAlphBuf 56 = 1 :=
    sparseBuf_get 62 vp8xStillAlphByte 56 (by omega) (by omega) (by decide) (by decide)
  have h57 : webp_checked_get_u8_typed witnessVp8xStillAlphBuf 57 = 42 :=
    sparseBuf_get 62 vp8xStillAlphByte 57 (by omega) (by omega) (by decide) (by decide)
  have h58 : webp_checked_get_le16_typed witnessVp8xStillAlphBuf 58 = 2 :=
    sparseBuf_get_le16 62 vp8xStillAlphByte 58 (by omega) (by decide) (by decide)
  have h60 : webp_checked_get_le16_typed witnessVp8xStillAlphBuf 60 = 2 :=
    sparseBuf_get_le16 62 vp8xStillAlphByte 60 (by omega) (by decide) (by decide)
  have hmag : webp_checked_webp_has_magic_p_typed witnessVp8xStillAlphBuf 0 62 = true := by
    unfold webp_checked_webp_has_magic_p_typed webp_checked_check_bounds_typed
    rw [hlen, h0, show (0 + 8 : Int) = 8 by omega, h8, show (0 + 4 : Int) = 4 by omega, h4]; decide
  have hstep1 : webp_checked_step_chunk_next_typed witnessVp8xStillAlphBuf 30 62 2 5 = 44 := by
    unfold webp_checked_step_chunk_next_typed
    rw [show ((30 + 8) + 5 : Int) = 43 by omega, h43]; decide
  have halph : webp_checked_alph_hdr_ok_p_typed witnessVp8xStillAlphBuf 38 5 2 2 = true := by
    unfold webp_checked_alph_hdr_ok_p_typed; rw [h38]; decide
  have hvp8 : webp_checked_vp8_parse_wh_typed witnessVp8xStillAlphBuf 52 10 = 65538 := by
    unfold webp_checked_vp8_parse_wh_typed
    rw [h52, show (52 + 3 : Int) = 55 by omega, h55, show (52 + 4 : Int) = 56 by omega, h56,
        show (52 + 5 : Int) = 57 by omega, h57, show (52 + 6 : Int) = 58 by omega, h58,
        show (52 + 8 : Int) = 60 by omega, h60]; decide
  have hck1 : webp_checked_handle_vp8x_chunk_typed witnessVp8xStillAlphBuf 30 62 2 2 2 100 16777216 64 2 0 2 0 0 dirtyMeta =
      webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed dirtyMeta 0 1538) 4 0) 6 0) 9 66) 0 44) 3 1538) 5 2 := by
    unfold webp_checked_handle_vp8x_chunk_typed
    rw [h30, show (30 + 4 : Int) = 34 by omega, h34]; dsimp only
    rw [hstep1, show (30 + 8 : Int) = 38 by omega]
    simp only [show ¬ ((44 : Int) < 0) by omega, show (aFxAndInt 2 512 = 0) = True by decide,
               show ¬ ((1213221953 : Int) = 1480085590) by omega,
               show ¬ ((1213221953 : Int) = 1346585417) by omega,
               show ¬ ((1213221953 : Int) = 1179211845) by omega,
               show ¬ ((1213221953 : Int) = 542133592) by omega,
               show ¬ ((1213221953 : Int) = 1296649793) by omega,
               show ¬ ((1213221953 : Int) = 1179471425) by omega,
               show (Int.fmod 5 2 = 1) = True by decide,
               show aFxOrInt 0 64 = 64 by decide,
               decide_true, Bool.not_true, Bool.false_and, Bool.true_or, Bool.false_eq_true, ↓reduceDIte]
    unfold webp_checked_handle_vp8x_still_typed
    rw [halph]
    simp only [show ((!decide (aFxAndInt 2 16 = 0)) || decide (aFxAndInt 2 2 = 0) ||
                     !decide (aFxAndInt 2 1024 = 0) || !decide (aFxAndInt 2 6144 = 0)) = false by decide,
               show aFxOrInt 2 1536 = 1538 by decide, show aFxOrInt 64 2 = 66 by decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    have hrc1 : webp_checked_webp_meta_rc_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed dirtyMeta 0 1538) 4 0) 6 0) 9 66) = 1538 := by
      rw [meta_rc_in_bounds _ (by simp only [put_i64_len]; omega)]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by omega)]
    rw [hrc1]
    simp only [show ¬ ((1538 : Int) < 0) by omega, ↓reduceDIte]
  have hck2 : ∀ m1 : List Int, 10 ≤ aI64VecLenTyped m1 →
      webp_checked_handle_vp8x_chunk_typed witnessVp8xStillAlphBuf 44 62 2 2 2 100 16777216 64 1538 0 3 0 66 m1 =
      webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed m1 0 3074) 4 1) 6 4) 9 66) 0 62) 3 3074) 5 3 := by
    intro m1 hm1
    unfold webp_checked_handle_vp8x_chunk_typed
    rw [h44, show (44 + 4 : Int) = 48 by omega, h48]; dsimp only
    rw [show webp_checked_step_chunk_next_typed witnessVp8xStillAlphBuf 44 62 2 10 = 62 by decide,
        show (44 + 8 : Int) = 52 by omega]
    simp only [show ¬ ((62 : Int) < 0) by omega,
               show ((!decide (aFxAndInt 1538 512 = 0)) && !decide ((540561494 : Int) = 540561494)) = false by decide,
               show ¬ ((540561494 : Int) = 1480085590) by omega,
               show ¬ ((540561494 : Int) = 1346585417) by omega,
               show ¬ ((540561494 : Int) = 1179211845) by omega,
               show ¬ ((540561494 : Int) = 542133592) by omega,
               show ¬ ((540561494 : Int) = 1296649793) by omega,
               show ¬ ((540561494 : Int) = 1179471425) by omega,
               show (decide ((540561494 : Int) = 1213221953) || decide ((540561494 : Int) = 540561494) ||
                     decide ((540561494 : Int) = 1278758998)) = true by decide,
               show (Int.fmod 10 2 = 1) = False by decide, Bool.false_eq_true, ↓reduceDIte]
    unfold webp_checked_handle_vp8x_still_typed
    rw [hvp8]
    simp only [show ¬ ((540561494 : Int) = 1213221953) by omega,
               show ((!decide (aFxAndInt 1538 16 = 0)) || !decide (aFxAndInt 1538 6144 = 0)) = false by decide,
               show ¬ ((65538 : Int) < 0) by omega,
               show ((!decide (aFxShrInt 65538 15 = 2)) || !decide (aFxAndInt 65538 32767 = 2)) = false by decide,
               show (if _h : (100 : Int) < 1 then true else decide ((2 : Int) > webp_checked_div_pos_typed 16777216 2)) = false by decide,
               show aFxOrInt (aFxAndInt 1538 (-513)) 2048 = 3074 by decide,
               show (2 * 2 : Int) = 4 by omega, Bool.false_eq_true, ↓reduceDIte]
    have hrc2 : webp_checked_webp_meta_rc_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed m1 0 3074) 4 1) 6 4) 9 66) = 3074 := by
      rw [meta_rc_in_bounds _ (by simp only [put_i64_len]; omega)]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by omega)]
    rw [hrc2]
    simp only [show ¬ ((3074 : Int) < 0) by omega, decide_true, decide_false,
               Bool.not_true, Bool.and_false, Bool.false_or, Bool.true_or, Bool.false_eq_true, ↓reduceDIte]
  have hres : webp_checked_webp_validate_into_typed witnessVp8xStillAlphBuf 0 62 2 16384 16777216 100 16777216 64 dirtyMeta =
      webp_checked_meta_write_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
            (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
              (webp_checked_put_i64_typed (webp_checked_put_i64_typed dirtyMeta 0 1538) 4 0) 6 0) 9 66) 0 44) 3 1538) 5 2)
          0 3074) 4 1) 6 4) 9 66) 0 62) 3 3074) 5 3) 62 3 2 2 1 3 4 1 62 66 := by
    unfold webp_checked_webp_validate_into_typed
    rw [dirtyMeta_len, hlen, hmag]
    simp only [show ¬ ((10 : Int) < 10) by omega, show webp_checked_check_bounds_typed 62 0 62 = true by decide,
               show webp_checked_webp_flags_valid_p_typed 2 = true by decide,
               decide_true, decide_false, Bool.not_true, Bool.false_eq_true, show ¬ ((16384 : Int) < 0) by omega,
               show ¬ ((16777216 : Int) < 0) by omega, show ¬ ((100 : Int) < 0) by omega,
               show ¬ ((64 : Int) < 0) by omega, show ¬ ((64 : Int) < 1) by omega,
               show (0 + 4 : Int) = 4 by omega, h4, show (0 + 8 + 54 : Int) = 62 by omega,
               show (0 + 12 : Int) = 12 by omega, h12, show (12 + 4 : Int) = 16 by omega, h16,
               show webp_checked_step_chunk_next_typed witnessVp8xStillAlphBuf 12 62 2 10 = 30 by decide,
               show (12 + 8 : Int) = 20 by omega, show ¬ ((30 : Int) < 0) by omega,
               show ¬ ((1480085590 : Int) = 540561494) by omega,
               show ¬ ((1480085590 : Int) = 1278758998) by omega,
               show (Int.fmod 10 2 = 1) = False by decide, ↓reduceDIte]
    unfold webp_checked_validate_vp8x_typed
    rw [h20, show (20 + 1 : Int) = 21 by omega, h21, show (20 + 2 : Int) = 22 by omega, h22,
        show (20 + 3 : Int) = 23 by omega, h23, show (20 + 4 : Int) = 24 by omega, h24,
        show (20 + 7 : Int) = 27 by omega, h27]
    simp only [show (decide ((10 : Int) = 10)) = true by decide,
               show (aFxAndInt 16 193 + 0 + 0 + 0 : Int) = 0 by decide,
               show (1 + 1 : Int) = 2 by omega,
               show ¬ ((2 : Int) > webp_checked_div_pos_typed 4294967295 2) by decide,
               show (if _h : (2 : Int) > 16384 then true else if _h : (2 : Int) > 16384 then true
                     else decide ((2 : Int) > webp_checked_div_pos_typed 16777216 2)) = false by decide,
               show (webp_checked_flag_set_p_typed 2 8 && !decide (aFxAndInt 16 2 = 0)) = false by decide,
               show (webp_checked_flag_set_p_typed 2 16 && !decide (aFxAndInt 16 44 = 0)) = false by decide,
               show ¬ ((30 : Int) > 62) by omega,
               show ((((if _h : aFxAndInt 16 32 = 0 then (0 : Int) else 1) +
                       (if _h : aFxAndInt 16 16 = 0 then 0 else 2)) +
                      (if _h : aFxAndInt 16 8 = 0 then 0 else 4)) +
                     (if _h : aFxAndInt 16 4 = 0 then 0 else 8)) +
                    (if _h : aFxAndInt 16 2 = 0 then 0 else 16) = 2 by decide,
               show (62 - 30 + 1 : Int) = 33 by omega,
               decide_true, decide_false, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    -- Step 1: ALPH at cur = 30 -> cur = 44
    unfold webp_checked_walk_vp8x_loop_typed
    simp only [show ¬ ((30 : Int) = 62) by omega, show ¬ ((33 : Int) ≤ 0) by omega,
               show ¬ ((62 - 30 : Int) < 8) by omega, show ¬ ((1 : Int) ≥ 64) by omega,
               show (1 + 1 : Int) = 2 by omega, ↓reduceDIte]
    rw [hck1]
    let m1 := webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed dirtyMeta 0 1538) 4 0) 6 0) 9 66) 0 44) 3 1538) 5 2
    let m2 := webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed m1 0 3074) 4 1) 6 4) 9 66) 0 62) 3 3074) 5 3
    have hm1_len : 10 ≤ aI64VecLenTyped m1 := by simp only [m1, put_i64_len]; exact hge10
    have hm1_0 : webp_checked_webp_meta_rc_typed m1 = 44 := by
      rw [meta_rc_in_bounds _ hm1_len]; dsimp only [m1]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm1_3 : webp_checked_get_i64_typed m1 3 = 1538 := by
      rw [get_i64_in_bounds _ 3 (by omega) (by omega)]; dsimp only [m1]
      rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm1_4 : webp_checked_get_i64_typed m1 4 = 0 := by
      rw [get_i64_in_bounds _ 4 (by omega) (by omega)]; dsimp only [m1]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm1_5 : webp_checked_get_i64_typed m1 5 = 2 := by
      rw [get_i64_in_bounds _ 5 (by omega) (by omega)]; dsimp only [m1]
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm1_6 : webp_checked_get_i64_typed m1 6 = 0 := by
      rw [get_i64_in_bounds _ 6 (by omega) (by omega)]; dsimp only [m1]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm1_9 : webp_checked_get_i64_typed m1 9 = 66 := by
      rw [get_i64_in_bounds _ 9 (by omega) (by omega)]; dsimp only [m1]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    rw [hm1_0, hm1_3, hm1_4, hm1_5, hm1_6, hm1_9]
    simp only [show ¬ ((44 : Int) < 0) by omega, show (33 - 1 : Int) = 32 by omega, ↓reduceDIte]
    -- Step 2: VP8 at cur = 44 -> cur = 62
    unfold webp_checked_walk_vp8x_loop_typed
    simp only [show ¬ ((44 : Int) = 62) by omega, show ¬ ((32 : Int) ≤ 0) by omega,
               show ¬ ((62 - 44 : Int) < 8) by omega, show ¬ ((2 : Int) ≥ 64) by omega,
               show (2 + 1 : Int) = 3 by omega, ↓reduceDIte]
    rw [hck2 m1 hm1_len]
    have hm2_len : 10 ≤ aI64VecLenTyped m2 := by simp only [m2, put_i64_len]; exact hm1_len
    have hm2_0 : webp_checked_webp_meta_rc_typed m2 = 62 := by
      rw [meta_rc_in_bounds _ hm2_len]; dsimp only [m2]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm2_3 : webp_checked_get_i64_typed m2 3 = 3074 := by
      rw [get_i64_in_bounds _ 3 (by omega) (by omega)]; dsimp only [m2]
      rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm2_4 : webp_checked_get_i64_typed m2 4 = 1 := by
      rw [get_i64_in_bounds _ 4 (by omega) (by omega)]; dsimp only [m2]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm2_5 : webp_checked_get_i64_typed m2 5 = 3 := by
      rw [get_i64_in_bounds _ 5 (by omega) (by omega)]; dsimp only [m2]
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm2_6 : webp_checked_get_i64_typed m2 6 = 4 := by
      rw [get_i64_in_bounds _ 6 (by omega) (by omega)]; dsimp only [m2]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm2_9 : webp_checked_get_i64_typed m2 9 = 66 := by
      rw [get_i64_in_bounds _ 9 (by omega) (by omega)]; dsimp only [m2]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    rw [hm2_0, hm2_3, hm2_4, hm2_5, hm2_6, hm2_9]
    simp only [show ¬ ((62 : Int) < 0) by omega, ↓reduceDIte]
    -- Step 3: EOF at cur = 62
    unfold webp_checked_walk_vp8x_loop_typed
    simp only [↓reduceDIte]
    unfold webp_checked_finish_vp8x_typed
    simp only [show aFxAndInt 3074 2 = 2 by decide, show aFxAndInt 3074 16 = 0 by decide,
               show aFxAndInt 3074 512 = 0 by decide, show aFxAndInt 3074 1 = 0 by decide,
               show aFxAndInt 3074 4 = 0 by decide, show aFxAndInt 3074 8 = 0 by decide,
               show aFxAndInt 3074 6144 = 2048 by decide,
               show aFxAndInt 3074 2048 = 2048 by decide, show aFxAndInt 3074 1024 = 1024 by decide,
               show ¬ ((2 : Int) = 0) by omega, show ¬ ((62 : Int) < 62) by omega,
               show ¬ ((2048 : Int) = 0) by omega, show ¬ ((1024 : Int) = 0) by omega,
               decide_true, decide_false, Bool.not_true, Bool.not_false, Bool.false_and,
               Bool.and_false, Bool.false_eq_true, ↓reduceDIte]
    with_reducible rfl
  have hm_len : 10 ≤ aI64VecLenTyped (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
            (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
              (webp_checked_put_i64_typed (webp_checked_put_i64_typed dirtyMeta 0 1538) 4 0) 6 0) 9 66) 0 44) 3 1538) 5 2)
          0 3074) 4 1) 6 4) 9 66) 0 62) 3 3074) 5 3) := by simp only [put_i64_len]; exact hge10
  have hrc : webp_checked_webp_meta_rc_typed
      (webp_checked_webp_validate_into_typed witnessVp8xStillAlphBuf 0 62 2 16384 16777216 100 16777216 64 dirtyMeta) = 62 := by
    rw [hres]; exact meta_write_rc _ hm_len 62 3 2 2 1 3 4 1 62 66
  have hval : webp_checked_webp_valid_p_typed witnessVp8xStillAlphBuf 0 62 2 16384 16777216 100 16777216 64 = true :=
    ((webp_valid_iff_rc_pos_universal witnessVp8xStillAlphBuf dirtyMeta 0 62 2 16384 16777216 100 16777216 64 hge10).2.2.2).mpr
      (by rw [hrc]; omega)
  refine ⟨hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hval⟩
  all_goals
    rw [hres, meta_write_ref _ hm_len 62 3 2 2 1 3 4 1 62 66 _ (by omega) (by omega)]; rfl

private def vp8xAnimAnmfByte : Nat → Int
  | 0 => 82  | 1 => 73  | 2 => 70  | 3 => 70     -- "RIFF"
  | 4 => 74  | 5 => 0   | 6 => 0   | 7 => 0      -- riff_size = 74 (total 82)
  | 8 => 87  | 9 => 69  | 10 => 66 | 11 => 80    -- "WEBP"
  | 12 => 86 | 13 => 80 | 14 => 56 | 15 => 88    -- "VP8X"
  | 16 => 10 | 17 => 0  | 18 => 0  | 19 => 0     -- sz = 10
  | 20 => 2                                       -- ANIM flag (0x02)
  | 24 => 1  | 25 => 0  | 26 => 0                -- cw - 1 = 1 -> cw = 2
  | 27 => 1  | 28 => 0  | 29 => 0                -- ch - 1 = 1 -> ch = 2
  | 30 => 65 | 31 => 78 | 32 => 73 | 33 => 77    -- "ANIM"
  | 34 => 6  | 35 => 0  | 36 => 0  | 37 => 0     -- sz = 6 -> next 44
  | 44 => 65 | 45 => 78 | 46 => 77 | 47 => 70    -- "ANMF"
  | 48 => 30 | 49 => 0  | 50 => 0  | 51 => 0     -- sz = 30 -> next 82
  | 58 => 1  | 59 => 0  | 60 => 0                -- fw - 1 = 1 -> fw = 2
  | 61 => 1  | 62 => 0  | 63 => 0                -- fh - 1 = 1 -> fh = 2
  | 68 => 86 | 69 => 80 | 70 => 56 | 71 => 76    -- nested "VP8L"
  | 72 => 5  | 73 => 0  | 74 => 0  | 75 => 0     -- sz = 5 (odd + 1B zero pad at 81 -> next 82)
  | 76 => 47                                      -- 0x2F signature
  | 77 => 1  | 78 => 64 | 79 => 0  | 80 => 0     -- hd = 16385 -> w=2, h=2, a=0, ver=0
  | _ => 0

private noncomputable def witnessVp8xAnimAnmfBuf : List Int :=
  sparseBuf 82 vp8xAnimAnmfByte

/-- Witness Theorem 23: valid animated `VP8X` + `ANIM` + `ANMF` (nested `VP8L`, 2x2 canvas) WebP
    (82 B) is accepted with `rc = 82`, `format_kind = 4`, `frame_count = 1`, and exact 10-slot
    metadata `[82, 4, 2, 2, 1, 4, 4, 0, 82, 80]`. -/
theorem witness_vp8x_anim_anmf_vp8l_accepted :
    let res := webp_checked_webp_validate_into_typed witnessVp8xAnimAnmfBuf 0 82 0 16384 16777216 100 16777216 64 dirtyMeta
    webp_checked_webp_meta_rc_typed res = 82 ∧
    aI64VecRefTyped res 1 = 4 ∧
    aI64VecRefTyped res 2 = 2 ∧
    aI64VecRefTyped res 3 = 2 ∧
    aI64VecRefTyped res 4 = 1 ∧
    aI64VecRefTyped res 5 = 4 ∧
    aI64VecRefTyped res 6 = 4 ∧
    aI64VecRefTyped res 7 = 0 ∧
    aI64VecRefTyped res 8 = 82 ∧
    aI64VecRefTyped res 9 = 80 ∧
    webp_checked_webp_valid_p_typed witnessVp8xAnimAnmfBuf 0 82 0 16384 16777216 100 16777216 64 = true := by
  dsimp only
  have hlen : aU8VecLenTyped witnessVp8xAnimAnmfBuf = 82 := sparseBuf_len 82 vp8xAnimAnmfByte
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have h0 : webp_checked_get_le32_typed witnessVp8xAnimAnmfBuf 0 = 1179011410 :=
    sparseBuf_get_le32 82 vp8xAnimAnmfByte 0 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h4 : webp_checked_get_le32_typed witnessVp8xAnimAnmfBuf 4 = 74 :=
    sparseBuf_get_le32 82 vp8xAnimAnmfByte 4 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h8 : webp_checked_get_le32_typed witnessVp8xAnimAnmfBuf 8 = 1346520407 :=
    sparseBuf_get_le32 82 vp8xAnimAnmfByte 8 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h12 : webp_checked_get_le32_typed witnessVp8xAnimAnmfBuf 12 = 1480085590 :=
    sparseBuf_get_le32 82 vp8xAnimAnmfByte 12 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h16 : webp_checked_get_le32_typed witnessVp8xAnimAnmfBuf 16 = 10 :=
    sparseBuf_get_le32 82 vp8xAnimAnmfByte 16 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h20 : webp_checked_get_u8_typed witnessVp8xAnimAnmfBuf 20 = 2 :=
    sparseBuf_get 82 vp8xAnimAnmfByte 20 (by omega) (by omega) (by decide) (by decide)
  have h21 : webp_checked_get_u8_typed witnessVp8xAnimAnmfBuf 21 = 0 :=
    sparseBuf_get 82 vp8xAnimAnmfByte 21 (by omega) (by omega) (by decide) (by decide)
  have h22 : webp_checked_get_u8_typed witnessVp8xAnimAnmfBuf 22 = 0 :=
    sparseBuf_get 82 vp8xAnimAnmfByte 22 (by omega) (by omega) (by decide) (by decide)
  have h23 : webp_checked_get_u8_typed witnessVp8xAnimAnmfBuf 23 = 0 :=
    sparseBuf_get 82 vp8xAnimAnmfByte 23 (by omega) (by omega) (by decide) (by decide)
  have h24 : webp_checked_get_le24_typed witnessVp8xAnimAnmfBuf 24 = 1 :=
    sparseBuf_get_le24 82 vp8xAnimAnmfByte 24 (by omega) (by decide) (by decide) (by decide)
  have h27 : webp_checked_get_le24_typed witnessVp8xAnimAnmfBuf 27 = 1 :=
    sparseBuf_get_le24 82 vp8xAnimAnmfByte 27 (by omega) (by decide) (by decide) (by decide)
  have h30 : webp_checked_get_le32_typed witnessVp8xAnimAnmfBuf 30 = 1296649793 :=
    sparseBuf_get_le32 82 vp8xAnimAnmfByte 30 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h34 : webp_checked_get_le32_typed witnessVp8xAnimAnmfBuf 34 = 6 :=
    sparseBuf_get_le32 82 vp8xAnimAnmfByte 34 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h44 : webp_checked_get_le32_typed witnessVp8xAnimAnmfBuf 44 = 1179471425 :=
    sparseBuf_get_le32 82 vp8xAnimAnmfByte 44 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h48 : webp_checked_get_le32_typed witnessVp8xAnimAnmfBuf 48 = 30 :=
    sparseBuf_get_le32 82 vp8xAnimAnmfByte 48 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h52 : webp_checked_get_le24_typed witnessVp8xAnimAnmfBuf 52 = 0 :=
    sparseBuf_get_le24 82 vp8xAnimAnmfByte 52 (by omega) (by decide) (by decide) (by decide)
  have h55 : webp_checked_get_le24_typed witnessVp8xAnimAnmfBuf 55 = 0 :=
    sparseBuf_get_le24 82 vp8xAnimAnmfByte 55 (by omega) (by decide) (by decide) (by decide)
  have h58 : webp_checked_get_le24_typed witnessVp8xAnimAnmfBuf 58 = 1 :=
    sparseBuf_get_le24 82 vp8xAnimAnmfByte 58 (by omega) (by decide) (by decide) (by decide)
  have h61 : webp_checked_get_le24_typed witnessVp8xAnimAnmfBuf 61 = 1 :=
    sparseBuf_get_le24 82 vp8xAnimAnmfByte 61 (by omega) (by decide) (by decide) (by decide)
  have h67 : webp_checked_get_u8_typed witnessVp8xAnimAnmfBuf 67 = 0 :=
    sparseBuf_get 82 vp8xAnimAnmfByte 67 (by omega) (by omega) (by decide) (by decide)
  have h68 : webp_checked_get_le32_typed witnessVp8xAnimAnmfBuf 68 = 1278758998 :=
    sparseBuf_get_le32 82 vp8xAnimAnmfByte 68 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h72 : webp_checked_get_le32_typed witnessVp8xAnimAnmfBuf 72 = 5 :=
    sparseBuf_get_le32 82 vp8xAnimAnmfByte 72 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h76 : webp_checked_get_u8_typed witnessVp8xAnimAnmfBuf 76 = 47 :=
    sparseBuf_get 82 vp8xAnimAnmfByte 76 (by omega) (by omega) (by decide) (by decide)
  have h77 : webp_checked_get_le32_typed witnessVp8xAnimAnmfBuf 77 = 16385 :=
    sparseBuf_get_le32 82 vp8xAnimAnmfByte 77 (by omega) (by decide) (by decide) (by decide) (by decide)
  have hmag : webp_checked_webp_has_magic_p_typed witnessVp8xAnimAnmfBuf 0 82 = true := by
    unfold webp_checked_webp_has_magic_p_typed webp_checked_check_bounds_typed
    rw [hlen, h0, show (0 + 8 : Int) = 8 by omega, h8, show (0 + 4 : Int) = 4 by omega, h4]; decide
  have hvp8l : webp_checked_vp8l_parse_wha_typed witnessVp8xAnimAnmfBuf 76 5 = 65538 := by
    unfold webp_checked_vp8l_parse_wha_typed
    rw [h76, show (76 + 1 : Int) = 77 by omega, h77]; decide
  have hck1 : webp_checked_handle_vp8x_chunk_typed witnessVp8xAnimAnmfBuf 30 82 0 2 2 100 16777216 64 16 0 2 0 0 dirtyMeta =
      webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          dirtyMeta 0 44) 3 272) 4 0) 5 2) 6 0) 9 16 := by
    unfold webp_checked_handle_vp8x_chunk_typed
    rw [h30, show (30 + 4 : Int) = 34 by omega, h34]; dsimp only
    rw [show webp_checked_step_chunk_next_typed witnessVp8xAnimAnmfBuf 30 82 0 6 = 44 by decide]
    simp only [show ¬ ((44 : Int) < 0) by omega,
               show ((!decide (aFxAndInt 16 512 = 0)) && !decide ((1296649793 : Int) = 540561494)) = false by decide,
               show ¬ ((1296649793 : Int) = 1480085590) by omega,
               show ¬ ((1296649793 : Int) = 1346585417) by omega,
               show ¬ ((1296649793 : Int) = 1179211845) by omega,
               show ¬ ((1296649793 : Int) = 542133592) by omega,
               show ¬ (aFxAndInt 16 16 = 0) by decide,
               show ((!decide (aFxAndInt 16 256 = 0)) || decide ((0 : Int) > 0) || !decide ((6 : Int) = 6)) = false by decide,
               show (Int.fmod 6 2 = 1) = False by decide,
               show aFxOrInt 16 256 = 272 by decide, show aFxOrInt 0 16 = 16 by decide,
               show aFxAndInt 16 256 = 0 by decide, show ¬ ((0 : Int) > 0) by omega,
               decide_true, decide_false, Bool.not_true, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
  have hsub : ∀ m1 : List Int,
      webp_checked_handle_anmf_sub_typed witnessVp8xAnimAnmfBuf 68 82 0 0 2 2 0 0 16 m1 =
      webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed m1 0 82) 1 2) 2 0) 9 80 := by
    intro m1
    unfold webp_checked_handle_anmf_sub_typed
    rw [h68, show (68 + 4 : Int) = 72 by omega, h72]; dsimp only
    rw [show webp_checked_step_chunk_next_typed witnessVp8xAnimAnmfBuf 68 82 0 5 = 82 by decide,
        show (68 + 8 : Int) = 76 by omega]
    simp only [show ¬ ((82 : Int) < 0) by omega,
               show (decide ((0 : Int) = 1) && !decide ((1278758998 : Int) = 540561494)) = false by decide,
               show ¬ ((1278758998 : Int) = 1213221953) by omega,
               show ¬ ((1278758998 : Int) = 540561494) by omega,
               hvp8l,
               show ((!decide ((0 : Int) = 0)) || (!decide ((0 : Int) = 0)) || decide ((65538 : Int) < 0) ||
                     !decide (aFxAndInt (aFxShrInt 65538 15) 32767 = 2) ||
                     !decide (aFxAndInt 65538 32767 = 2)) = false by decide,
               show (Int.fmod 5 2 = 1) = True by decide,
               show aFxOrInt 16 64 = 80 by decide,
               show aFxAndInt (aFxShrInt 65538 15) 32767 = 2 by decide,
               show aFxAndInt 65538 32767 = 2 by decide,
               show aFxShrInt 65538 30 = 0 by decide,
               show ¬ ((0 : Int) = 1) by omega, show ¬ ((65538 : Int) < 0) by omega,
               decide_true, decide_false, Bool.not_true, Bool.not_false, Bool.false_and,
               Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
  have hck2 : ∀ m1 : List Int, 10 ≤ aI64VecLenTyped m1 →
      webp_checked_handle_vp8x_chunk_typed witnessVp8xAnimAnmfBuf 44 82 0 2 2 100 16777216 64 272 0 3 0 16 m1 =
      webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
            (webp_checked_put_i64_typed (webp_checked_put_i64_typed m1 0 82) 1 2) 2 0) 9 80)
          0 0) 5 4) 9 80) 4 1) 6 4) 0 82) 3 272 := by
    intro m1 hm1
    unfold webp_checked_handle_vp8x_chunk_typed
    rw [h44, show (44 + 4 : Int) = 48 by omega, h48]; dsimp only
    rw [show webp_checked_step_chunk_next_typed witnessVp8xAnimAnmfBuf 44 82 0 30 = 82 by decide,
        show (44 + 8 : Int) = 52 by omega]
    simp only [show ¬ ((82 : Int) < 0) by omega,
               show ((!decide (aFxAndInt 272 512 = 0)) && !decide ((1179471425 : Int) = 540561494)) = false by decide,
               show ¬ ((1179471425 : Int) = 1480085590) by omega,
               show ¬ ((1179471425 : Int) = 1346585417) by omega,
               show ¬ ((1179471425 : Int) = 1179211845) by omega,
               show ¬ ((1179471425 : Int) = 542133592) by omega,
               show ¬ ((1179471425 : Int) = 1296649793) by omega,
               show (decide (aFxAndInt 272 16 = 0) || decide (aFxAndInt 272 256 = 0)) = false by decide,
               show aFxAndInt 272 2 = 0 by decide,
               show (Int.fmod 30 2 = 1) = False by decide, Bool.false_eq_true, ↓reduceDIte]
    unfold webp_checked_handle_anmf_chunk_typed
    rw [h52, show (52 + 3 : Int) = 55 by omega, h55, show (52 + 6 : Int) = 58 by omega, h58,
        show (52 + 9 : Int) = 61 by omega, h61, show (52 + 15 : Int) = 67 by omega, h67]
    simp only [show ¬ ((30 : Int) < 16) by omega, show (aFxAndInt 0 252 = 0) = True by decide,
               show (0 * 2 : Int) = 0 by omega, show (1 + 1 : Int) = 2 by omega,
               show (0 + 2 : Int) = 2 by omega, show ¬ ((2 : Int) > 2) by omega,
               show ¬ ((0 : Int) ≥ 100) by omega,
               show ¬ ((2 : Int) > webp_checked_div_pos_typed (16777216 - 0) 2) by decide,
               show (52 + 16 : Int) = 68 by omega, show (52 + 30 : Int) = 82 by omega,
               show ¬ ((68 : Int) > 82) by omega, show (82 - 68 + 1 : Int) = 15 by omega,
               decide_true, decide_false, Bool.not_true, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
    -- Nested ANMF scan step 1: VP8L at 68 -> 82
    unfold webp_checked_scan_anmf_loop_typed
    simp only [show ¬ ((68 : Int) = 82) by omega, show ¬ ((15 : Int) ≤ 0) by omega,
               show ¬ ((82 - 68 : Int) < 8) by omega, show ¬ ((3 : Int) ≥ 64) by omega,
               hsub m1, ↓reduceDIte]
    have hs_len : 10 ≤ aI64VecLenTyped (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed m1 0 82) 1 2) 2 0) 9 80) := by
      simp only [put_i64_len]; exact hm1
    have hs0 : webp_checked_webp_meta_rc_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed m1 0 82) 1 2) 2 0) 9 80) = 82 := by
      rw [meta_rc_in_bounds _ hs_len]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by omega)]
    have hs1 : webp_checked_get_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed m1 0 82) 1 2) 2 0) 9 80) 1 = 2 := by
      rw [get_i64_in_bounds _ 1 (by omega) (by omega)]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hs2 : webp_checked_get_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed m1 0 82) 1 2) 2 0) 9 80) 2 = 0 := by
      rw [get_i64_in_bounds _ 2 (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hs9 : webp_checked_get_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed m1 0 82) 1 2) 2 0) 9 80) 9 = 80 := by
      rw [get_i64_in_bounds _ 9 (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    rw [hs0, hs1, hs2, hs9]
    simp only [show ¬ ((82 : Int) < 0) by omega, show (3 + 1 : Int) = 4 by omega, ↓reduceDIte]
    -- Nested ANMF scan step 2: EOF at 82
    unfold webp_checked_scan_anmf_loop_typed
    simp only [show (decide ((0 : Int) = 1) || decide ((2 : Int) = 0)) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    let ma := webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed m1 0 82) 1 2) 2 0) 9 80) 0 0) 5 4) 9 80
    have hrc_an : webp_checked_webp_meta_rc_typed ma = 0 := by
      rw [meta_rc_in_bounds _ (by simp only [ma, put_i64_len]; exact hm1)]; dsimp only [ma]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    rw [hrc_an]
    simp only [show ¬ ((0 : Int) < 0) by omega, show (0 + 1 : Int) = 1 by omega,
               show (0 + 2 * 2 : Int) = 4 by omega, ↓reduceDIte]
    have hrc_out : webp_checked_webp_meta_rc_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed ma 4 1) 6 4) = 0 := by
      rw [meta_rc_in_bounds _ (by simp only [ma, put_i64_len]; exact hm1)]
      rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega), put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          ← meta_rc_in_bounds _ (by simp only [ma, put_i64_len]; exact hm1), hrc_an]
    rw [hrc_out]
    simp only [show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
  have hres : webp_checked_webp_validate_into_typed witnessVp8xAnimAnmfBuf 0 82 0 16384 16777216 100 16777216 64 dirtyMeta =
      webp_checked_meta_write_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
            (webp_checked_put_i64_typed (webp_checked_put_i64_typed
              (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
                (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
                  dirtyMeta 0 44) 3 272) 4 0) 5 2) 6 0) 9 16)
              0 82) 1 2) 2 0) 9 80) 0 0) 5 4) 9 80) 4 1) 6 4) 0 82) 3 272)
        82 4 2 2 1 4 4 0 82 80 := by
    unfold webp_checked_webp_validate_into_typed
    rw [dirtyMeta_len, hlen, hmag]
    simp only [show ¬ ((10 : Int) < 10) by omega, show webp_checked_check_bounds_typed 82 0 82 = true by decide,
               show webp_checked_webp_flags_valid_p_typed 0 = true by decide,
               decide_true, decide_false, Bool.not_true, Bool.false_eq_true, show ¬ ((16384 : Int) < 0) by omega,
               show ¬ ((16777216 : Int) < 0) by omega, show ¬ ((100 : Int) < 0) by omega,
               show ¬ ((64 : Int) < 0) by omega, show ¬ ((64 : Int) < 1) by omega,
               show (0 + 4 : Int) = 4 by omega, h4, show (0 + 8 + 74 : Int) = 82 by omega,
               show (0 + 12 : Int) = 12 by omega, h12, show (12 + 4 : Int) = 16 by omega, h16,
               show webp_checked_step_chunk_next_typed witnessVp8xAnimAnmfBuf 12 82 0 10 = 30 by decide,
               show (12 + 8 : Int) = 20 by omega, show ¬ ((30 : Int) < 0) by omega,
               show ¬ ((1480085590 : Int) = 540561494) by omega,
               show ¬ ((1480085590 : Int) = 1278758998) by omega,
               show (Int.fmod 10 2 = 1) = False by decide, ↓reduceDIte]
    unfold webp_checked_validate_vp8x_typed
    rw [h20, show (20 + 1 : Int) = 21 by omega, h21, show (20 + 2 : Int) = 22 by omega, h22,
        show (20 + 3 : Int) = 23 by omega, h23, show (20 + 4 : Int) = 24 by omega, h24,
        show (20 + 7 : Int) = 27 by omega, h27]
    simp only [show (decide ((10 : Int) = 10)) = true by decide,
               show (aFxAndInt 2 193 + 0 + 0 + 0 : Int) = 0 by decide,
               show (1 + 1 : Int) = 2 by omega,
               show ¬ ((2 : Int) > webp_checked_div_pos_typed 4294967295 2) by decide,
               show (if _h : (2 : Int) > 16384 then true else if _h : (2 : Int) > 16384 then true
                     else decide ((2 : Int) > webp_checked_div_pos_typed 16777216 2)) = false by decide,
               show (webp_checked_flag_set_p_typed 0 8 && !decide (aFxAndInt 2 2 = 0)) = false by decide,
               show (webp_checked_flag_set_p_typed 0 16 && !decide (aFxAndInt 2 44 = 0)) = false by decide,
               show ¬ ((30 : Int) > 82) by omega,
               show ((((if _h : aFxAndInt 2 32 = 0 then (0 : Int) else 1) +
                       (if _h : aFxAndInt 2 16 = 0 then 0 else 2)) +
                      (if _h : aFxAndInt 2 8 = 0 then 0 else 4)) +
                     (if _h : aFxAndInt 2 4 = 0 then 0 else 8)) +
                    (if _h : aFxAndInt 2 2 = 0 then 0 else 16) = 16 by decide,
               show (82 - 30 + 1 : Int) = 53 by omega,
               decide_true, decide_false, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    -- Step 1: ANIM at 30 -> 44
    unfold webp_checked_walk_vp8x_loop_typed
    simp only [show ¬ ((30 : Int) = 82) by omega, show ¬ ((53 : Int) ≤ 0) by omega,
               show ¬ ((82 - 30 : Int) < 8) by omega, show ¬ ((1 : Int) ≥ 64) by omega,
               show (1 + 1 : Int) = 2 by omega, ↓reduceDIte]
    rw [hck1]
    let m1 := webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          dirtyMeta 0 44) 3 272) 4 0) 5 2) 6 0) 9 16
    let m2 := webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
            (webp_checked_put_i64_typed (webp_checked_put_i64_typed m1 0 82) 1 2) 2 0) 9 80)
          0 0) 5 4) 9 80) 4 1) 6 4) 0 82) 3 272
    have hm1_len : 10 ≤ aI64VecLenTyped m1 := by simp only [m1, put_i64_len]; exact hge10
    have hm1_0 : webp_checked_webp_meta_rc_typed m1 = 44 := by
      rw [meta_rc_in_bounds _ hm1_len]; dsimp only [m1]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by omega)]
    have hm1_3 : webp_checked_get_i64_typed m1 3 = 272 := by
      rw [get_i64_in_bounds _ 3 (by omega) (by omega)]; dsimp only [m1]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm1_4 : webp_checked_get_i64_typed m1 4 = 0 := by
      rw [get_i64_in_bounds _ 4 (by omega) (by omega)]; dsimp only [m1]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm1_5 : webp_checked_get_i64_typed m1 5 = 2 := by
      rw [get_i64_in_bounds _ 5 (by omega) (by omega)]; dsimp only [m1]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm1_6 : webp_checked_get_i64_typed m1 6 = 0 := by
      rw [get_i64_in_bounds _ 6 (by omega) (by omega)]; dsimp only [m1]
      rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm1_9 : webp_checked_get_i64_typed m1 9 = 16 := by
      rw [get_i64_in_bounds _ 9 (by omega) (by omega)]; dsimp only [m1]
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    rw [hm1_0, hm1_3, hm1_4, hm1_5, hm1_6, hm1_9]
    simp only [show ¬ ((44 : Int) < 0) by omega, show (53 - 1 : Int) = 52 by omega, ↓reduceDIte]
    -- Step 2: ANMF at 44 -> 82
    unfold webp_checked_walk_vp8x_loop_typed
    simp only [show ¬ ((44 : Int) = 82) by omega, show ¬ ((52 : Int) ≤ 0) by omega,
               show ¬ ((82 - 44 : Int) < 8) by omega, show ¬ ((2 : Int) ≥ 64) by omega,
               show (2 + 1 : Int) = 3 by omega, ↓reduceDIte]
    rw [hck2 m1 hm1_len]
    have hm2_len : 10 ≤ aI64VecLenTyped m2 := by simp only [m2, put_i64_len]; exact hm1_len
    have hm2_0 : webp_checked_webp_meta_rc_typed m2 = 82 := by
      rw [meta_rc_in_bounds _ hm2_len]; dsimp only [m2]
      rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega),
          put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm2_3 : webp_checked_get_i64_typed m2 3 = 272 := by
      rw [get_i64_in_bounds _ 3 (by omega) (by omega)]; dsimp only [m2]
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm2_4 : webp_checked_get_i64_typed m2 4 = 1 := by
      rw [get_i64_in_bounds _ 4 (by omega) (by omega)]; dsimp only [m2]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm2_5 : webp_checked_get_i64_typed m2 5 = 4 := by
      rw [get_i64_in_bounds _ 5 (by omega) (by omega)]; dsimp only [m2]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm2_6 : webp_checked_get_i64_typed m2 6 = 4 := by
      rw [get_i64_in_bounds _ 6 (by omega) (by omega)]; dsimp only [m2]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    have hm2_9 : webp_checked_get_i64_typed m2 9 = 80 := by
      rw [get_i64_in_bounds _ 9 (by omega) (by omega)]; dsimp only [m2]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by simp only [put_i64_len]; omega)]
    rw [hm2_0, hm2_3, hm2_4, hm2_5, hm2_6, hm2_9]
    simp only [show ¬ ((82 : Int) < 0) by omega, ↓reduceDIte]
    -- Step 3: EOF at 82
    unfold webp_checked_walk_vp8x_loop_typed
    simp only [↓reduceDIte]
    unfold webp_checked_finish_vp8x_typed
    simp only [show aFxAndInt 272 2 = 0 by decide, show aFxAndInt 272 16 = 16 by decide,
               show aFxAndInt 272 512 = 0 by decide, show aFxAndInt 272 1 = 0 by decide,
               show aFxAndInt 272 4 = 0 by decide, show aFxAndInt 272 8 = 0 by decide,
               show aFxAndInt 272 256 = 256 by decide,
               show ¬ ((16 : Int) = 0) by omega, show ¬ ((256 : Int) = 0) by omega,
               show ¬ ((1 : Int) < 1) by omega, show ¬ ((82 : Int) < 82) by omega,
               decide_true, decide_false, Bool.not_true, Bool.not_false, Bool.false_and,
               Bool.false_or, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]
    with_reducible rfl
  have hm_len : 10 ≤ aI64VecLenTyped (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
        (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
          (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
            (webp_checked_put_i64_typed (webp_checked_put_i64_typed
              (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
                (webp_checked_put_i64_typed (webp_checked_put_i64_typed (webp_checked_put_i64_typed
                  dirtyMeta 0 44) 3 272) 4 0) 5 2) 6 0) 9 16)
              0 82) 1 2) 2 0) 9 80) 0 0) 5 4) 9 80) 4 1) 6 4) 0 82) 3 272) := by simp only [put_i64_len]; exact hge10
  have hrc : webp_checked_webp_meta_rc_typed
      (webp_checked_webp_validate_into_typed witnessVp8xAnimAnmfBuf 0 82 0 16384 16777216 100 16777216 64 dirtyMeta) = 82 := by
    rw [hres]; exact meta_write_rc _ hm_len 82 4 2 2 1 4 4 0 82 80
  have hval : webp_checked_webp_valid_p_typed witnessVp8xAnimAnmfBuf 0 82 0 16384 16777216 100 16777216 64 = true :=
    ((webp_valid_iff_rc_pos_universal witnessVp8xAnimAnmfBuf dirtyMeta 0 82 0 16384 16777216 100 16777216 64 hge10).2.2.2).mpr
      (by rw [hrc]; omega)
  refine ⟨hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hval⟩
  all_goals
    rw [hres, meta_write_ref _ hm_len 82 4 2 2 1 4 4 0 82 80 _ (by omega) (by omega)]; rfl

end WebpCheckedProof

#print axioms WebpCheckedProof.webp_flags_and_bounds_exact_universal
#print axioms WebpCheckedProof.webp_meta_undersized_and_reuse_hygiene_universal
#print axioms WebpCheckedProof.webp_validate_bad_args_and_magic_universal
#print axioms WebpCheckedProof.webp_chunk_framing_pad_and_unknown_universal
#print axioms WebpCheckedProof.webp_chunk_storm_dos_cap_universal
#print axioms WebpCheckedProof.webp_vp8_header_universal
#print axioms WebpCheckedProof.webp_vp8l_header_universal
#print axioms WebpCheckedProof.webp_simple_container_trailing_and_extra_universal
#print axioms WebpCheckedProof.webp_vp8x_header_and_dup_universal
#print axioms WebpCheckedProof.webp_vp8x_policy_and_flag_consistency_universal
#print axioms WebpCheckedProof.webp_vp8x_chunk_order_and_still_rules_universal
#print axioms WebpCheckedProof.webp_anim_and_alph_rules_universal
#print axioms WebpCheckedProof.webp_anmf_header_and_canvas_containment_universal
#print axioms WebpCheckedProof.webp_anmf_nested_bitstream_rules_universal
#print axioms WebpCheckedProof.webp_bomb_caps_overflow_free_universal
#print axioms WebpCheckedProof.webp_validate_into_error_hygiene_universal
#print axioms WebpCheckedProof.webp_valid_iff_rc_pos_universal
#print axioms WebpCheckedProof.webp_encode_vp8l_1x1_size_and_check_universal
#print axioms WebpCheckedProof.webp_encode_vp8l_1x1_error_leaves_dst_untouched_universal
#print axioms WebpCheckedProof.witness_encode_vp8l_1x1_roundtrip
#print axioms WebpCheckedProof.witness_simple_vp8_accepted
#print axioms WebpCheckedProof.witness_vp8x_still_alph_vp8_accepted
#print axioms WebpCheckedProof.witness_vp8x_anim_anmf_vp8l_accepted
