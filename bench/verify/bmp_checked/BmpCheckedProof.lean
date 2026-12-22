-- @alien-proof: extracted
/-
  BmpCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero custom axioms,
  pure typed extraction) formal proofs for `lib/bmp_checked.aln` (Windows/OS2 BMP +
  RLE4/RLE8 Anti-CVE Validator and Canonical 24-Bit BI_RGB Encoder), extracted
  mechanically into `BmpCheckedExtracted.lean` (50/50 typed roots).
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import BmpCheckedExtracted

namespace BmpCheckedProof
open AlienPrelude BmpCheckedExtracted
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
    aI64VecLenTyped (bmp_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold bmp_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (bmp_checked_put_i64_typed mt i v) i = v := by
  unfold bmp_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (bmp_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold bmp_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem clear_short_meta_loop_len (mt : List Int) (i rem : Int) (hrem : rem ≥ 0) :
    aI64VecLenTyped (bmp_checked_clear_short_meta_loop_typed mt i rem hrem) =
      aI64VecLenTyped mt := by
  induction hn : rem.toNat generalizing mt i rem with
  | zero =>
    unfold bmp_checked_clear_short_meta_loop_typed
    simp only [show rem ≤ 0 by omega, ↓reduceDIte]
  | succ k ih =>
    unfold bmp_checked_clear_short_meta_loop_typed
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
    rw [ih (bmp_checked_put_i64_typed mt i (-1)) (i + 1) (rem - 1) (by omega) (by omega)]
    exact put_i64_len mt i (-1)

private theorem clear_short_meta_loop_ref (mt : List Int) (i rem j : Int) (hrem : rem ≥ 0)
    (hi0 : 0 ≤ i) (hj0 : 0 ≤ j) (hj1 : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (bmp_checked_clear_short_meta_loop_typed mt i rem hrem) j =
      if i ≤ j ∧ j < i + rem then -1 else aI64VecRefTyped mt j := by
  induction hn : rem.toNat generalizing mt i rem with
  | zero =>
    unfold bmp_checked_clear_short_meta_loop_typed
    simp only [show rem ≤ 0 by omega, ↓reduceDIte, show ¬ (i ≤ j ∧ j < i + rem) by omega, ↓reduceIte]
  | succ k ih =>
    unfold bmp_checked_clear_short_meta_loop_typed
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
    rw [ih (bmp_checked_put_i64_typed mt i (-1)) (i + 1) (rem - 1) (by omega) (by omega)
          (by rw [put_i64_len]; exact hj1) (by omega)]
    by_cases hji : j = i
    · subst hji
      simp only [show ¬ (j + 1 ≤ j ∧ j < j + 1 + (rem - 1)) by omega,
                 show j ≤ j ∧ j < j + rem by omega, ↓reduceIte]
      exact put_i64_ref_same mt j (-1) hj0 hj1
    · by_cases hin : i + 1 ≤ j ∧ j < i + 1 + (rem - 1)
      · simp only [hin, and_self, show i ≤ j ∧ j < i + rem by omega, ↓reduceIte]
      · simp only [hin, show ¬ (i ≤ j ∧ j < i + rem) by omega, ↓reduceIte]
        exact put_i64_ref_ne mt i j (-1) hj0 hji

private theorem clear_short_meta_len (mt : List Int) :
    aI64VecLenTyped (bmp_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt := by
  unfold bmp_checked_clear_short_meta_typed; dsimp only
  split
  · rfl
  · exact clear_short_meta_loop_len mt 0 (aI64VecLenTyped mt) (by omega)

private theorem clear_short_meta_all_neg1 (mt : List Int) (j : Int)
    (hj0 : 0 ≤ j) (hj1 : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (bmp_checked_clear_short_meta_typed mt) j = -1 := by
  unfold bmp_checked_clear_short_meta_typed; dsimp only
  have hpos : ¬ (aI64VecLenTyped mt ≤ 0) := by omega
  simp only [hpos, ↓reduceDIte]
  rw [clear_short_meta_loop_ref mt 0 (aI64VecLenTyped mt) j (by omega) (by omega) hj0 hj1]
  simp only [show (0 : Int) ≤ j ∧ j < 0 + aI64VecLenTyped mt by omega, and_self, ↓reduceIte]

private theorem dite_true_iff {p : Prop} [Decidable p] {b : Bool} :
    (if _ : p then b else false) = true ↔ p ∧ b = true := by
  split <;> simp_all

private theorem dite_or_true_iff {p : Prop} [Decidable p] {b : Bool} :
    (if _ : p then true else b) = true ↔ p ∨ b = true := by
  split <;> simp_all

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (bmp_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold bmp_checked_meta_write_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (bmp_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold bmp_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_write_get_i64 (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    bmp_checked_get_i64_typed (bmp_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold bmp_checked_get_i64_typed
  rw [meta_write_len]
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i hi0 hi1

private theorem meta_write_rc (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    bmp_checked_bmp_meta_rc_typed
      (bmp_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 := by
  have hlen := meta_write_len mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9
  unfold bmp_checked_bmp_meta_rc_typed
  rw [hlen]
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  exact meta_write_get_i64 mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)

private theorem meta_fail_rc_typed (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    bmp_checked_bmp_meta_rc_typed (bmp_checked_meta_fail_typed mt e) = e := by
  unfold bmp_checked_meta_fail_typed
  exact meta_write_rc mt hm _ _ _ _ _ _ _ _ _ _

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem put_u8_len (xs : List Int) (i v : Int) :
    aU8VecLenTyped (bmp_checked_put_u8_typed xs i v) = aU8VecLenTyped xs := by
  unfold bmp_checked_put_u8_typed; split
  · exact u8Len_set xs i v
  · rfl

private theorem put_u16le_len (xs : List Int) (p v : Int) :
    aU8VecLenTyped (bmp_checked_put_u16le_typed xs p v) = aU8VecLenTyped xs := by
  unfold bmp_checked_put_u16le_typed; repeat rw [put_u8_len]

private theorem put_u32le_len (xs : List Int) (p v : Int) :
    aU8VecLenTyped (bmp_checked_put_u32le_typed xs p v) = aU8VecLenTyped xs := by
  unfold bmp_checked_put_u32le_typed; repeat rw [put_u8_len]

private theorem write_bmp24_header_len (dst : List Int) (wp w h img total : Int) :
    aU8VecLenTyped (bmp_checked_write_bmp24_header_typed dst wp w h img total) = aU8VecLenTyped dst := by
  unfold bmp_checked_write_bmp24_header_typed
  dsimp only
  repeat (first | rw [put_u32le_len] | rw [put_u16le_len] | rw [put_u8_len])

private theorem write_zero_pad_len (dst : List Int) (dp rem : Int) (hrem : rem ≥ 0) :
    aU8VecLenTyped (bmp_checked_write_zero_pad_typed dst dp rem hrem) = aU8VecLenTyped dst := by
  fun_induction bmp_checked_write_zero_pad_typed dst dp rem hrem
  · rfl
  · rename_i ih
    rw [ih, put_u8_len]

private theorem write_bgr_row_len (rgb : List Int) (sp : Int) (dst : List Int) (dp rem : Int)
    (hrem : rem ≥ 0) :
    aU8VecLenTyped (bmp_checked_write_bgr_row_typed rgb sp dst dp rem hrem) = aU8VecLenTyped dst := by
  fun_induction bmp_checked_write_bgr_row_typed rgb sp dst dp rem hrem
  · rfl
  · rename_i ih
    rw [ih, put_u8_len, put_u8_len, put_u8_len]

private theorem write_bmp24_rows_len (rgb : List Int) (rgb_off w row_bytes pad : Int)
    (dst : List Int) (dp rem : Int) (hrem : rem ≥ 0) :
    aU8VecLenTyped (bmp_checked_write_bmp24_rows_typed rgb rgb_off w row_bytes pad dst dp rem hrem) =
      aU8VecLenTyped dst := by
  fun_induction bmp_checked_write_bmp24_rows_typed rgb rgb_off w row_bytes pad dst dp rem hrem
  · rfl
  · rename_i ih
    rw [ih, write_zero_pad_len, write_bgr_row_len]

private theorem get_u8_bounds (buf : List Int) (i : Int) :
    0 ≤ bmp_checked_get_u8_typed buf i ∧ bmp_checked_get_u8_typed buf i ≤ 255 := by
  unfold bmp_checked_get_u8_typed
  split
  · unfold aU8VecRefTyped aU8Wrap; dsimp only; split <;> (try split) <;> omega
  · omega

private theorem get_u16le_bounds (buf : List Int) (p : Int) :
    0 ≤ bmp_checked_get_u16le_typed buf p ∧ bmp_checked_get_u16le_typed buf p ≤ 65535 := by
  unfold bmp_checked_get_u16le_typed
  have h0 := get_u8_bounds buf p
  have h1 := get_u8_bounds buf (p + 1)
  omega

private theorem get_u32le_bounds (buf : List Int) (p : Int) :
    0 ≤ bmp_checked_get_u32le_typed buf p ∧ bmp_checked_get_u32le_typed buf p ≤ 4294967295 := by
  unfold bmp_checked_get_u32le_typed
  have h0 := get_u8_bounds buf p
  have h1 := get_u8_bounds buf (p + 1)
  have h2 := get_u8_bounds buf (p + 2)
  have h3 := get_u8_bounds buf (p + 3)
  omega

private theorem get_i32le_bounds (buf : List Int) (p : Int) :
    -2147483648 ≤ bmp_checked_get_i32le_typed buf p ∧ bmp_checked_get_i32le_typed buf p ≤ 2147483647 := by
  unfold bmp_checked_get_i32le_typed; dsimp only
  have hu := get_u32le_bounds buf p
  split <;> omega

/-! ## Section 2: Universal Structural & Anti-CVE Theorems (Theorems 1..18) -/

/-- Universal Theorem 1: exact specification of `bmp-flags-valid?` (`0 <= flags <= 3`),
    `flag-set?` for bits `{1, 2}`, overflow-free `check-bounds`/`check-span`,
    and total byte/U16LE/U32LE/I32LE load bounds. -/
theorem bmp_flags_and_bounds_exact_universal (buf : List Int) (flags bit n pos end_ k i p : Int) :
    (bmp_checked_bmp_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 3) ∧
    (bmp_checked_flag_set_p_typed flags 1 = true ↔ Int.fmod flags 2 = 1) ∧
    (bmp_checked_flag_set_p_typed flags 2 = true ↔ Int.fmod (Int.fdiv flags 2) 2 = 1) ∧
    (bit ≠ 1 → bit ≠ 2 → bmp_checked_flag_set_p_typed flags bit = false) ∧
    (bmp_checked_check_bounds_typed n pos end_ = true ↔ 0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ n) ∧
    (bmp_checked_check_span_typed n pos k = true ↔ 0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ k ∧ k ≤ n - pos) ∧
    (0 ≤ bmp_checked_get_u8_typed buf i ∧ bmp_checked_get_u8_typed buf i ≤ 255) ∧
    (0 ≤ bmp_checked_get_u16le_typed buf p ∧ bmp_checked_get_u16le_typed buf p ≤ 65535) ∧
    (0 ≤ bmp_checked_get_u32le_typed buf p ∧ bmp_checked_get_u32le_typed buf p ≤ 4294967295) ∧
    (-2147483648 ≤ bmp_checked_get_i32le_typed buf p ∧ bmp_checked_get_i32le_typed buf p ≤ 2147483647) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, get_u8_bounds buf i, get_u16le_bounds buf p,
          get_u32le_bounds buf p, get_i32le_bounds buf p⟩
  · simp only [bmp_checked_bmp_flags_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq]
  · unfold bmp_checked_flag_set_p_typed; simp
  · unfold bmp_checked_flag_set_p_typed; simp
  · intro h1 h2; unfold bmp_checked_flag_set_p_typed; simp only [h1, h2, ↓reduceDIte]
  · unfold bmp_checked_check_bounds_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega
  · unfold bmp_checked_check_span_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega

/-- Universal Theorem 2: undersized `meta` (`len < 10`) safety across `bmp-meta-rc`,
    `bmp-parse-header-into`, and `bmp-validate-into`, `bmp-meta-new` length 10, and reuse
    hygiene (`meta-fail` clears all slots `1..9` to `-1` and `meta-write` overwrites all 10
    slots independently of stale contents). -/
theorem bmp_meta_undersized_and_reuse_hygiene_universal
    (mt : List Int) (err s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped bmp_checked_bmp_meta_new_typed = 10 ∧
    bmp_checked_bmp_meta_rc_typed bmp_checked_bmp_meta_new_typed = -1 ∧
    (aI64VecLenTyped mt < 10 →
      bmp_checked_bmp_meta_rc_typed mt = -1 ∧
      bmp_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 = mt ∧
      bmp_checked_meta_fail_typed mt err = mt) ∧
    (∀ (buf : List Int) (pos end_ flags md mp mb : Int),
      aI64VecLenTyped mt < 10 →
      bmp_checked_bmp_parse_header_into_typed buf pos end_ flags md mp mb mt =
        bmp_checked_clear_short_meta_typed mt ∧
      bmp_checked_bmp_validate_into_typed buf pos end_ flags md mp mb mt =
        bmp_checked_clear_short_meta_typed mt ∧
      aI64VecLenTyped (bmp_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt ∧
      bmp_checked_bmp_meta_rc_typed (bmp_checked_clear_short_meta_typed mt) = -1 ∧
      (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped mt →
        aI64VecRefTyped (bmp_checked_clear_short_meta_typed mt) j = -1)) ∧
    aI64VecLenTyped (bmp_checked_meta_fail_typed mt err) = aI64VecLenTyped mt ∧
    (10 ≤ aI64VecLenTyped mt →
      bmp_checked_bmp_meta_rc_typed (bmp_checked_meta_fail_typed mt err) = err ∧
      aI64VecRefTyped (bmp_checked_meta_fail_typed mt err) 0 = err ∧
      (∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped (bmp_checked_meta_fail_typed mt err) j = -1) ∧
      (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 → ∀ j : Int, 0 ≤ j → j < 10 →
        aI64VecRefTyped (bmp_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j =
        aI64VecRefTyped (bmp_checked_meta_write_typed mt2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j)) := by
  have hflen : aI64VecLenTyped (bmp_checked_meta_fail_typed mt err) = aI64VecLenTyped mt := by
    unfold bmp_checked_meta_fail_typed; exact meta_write_len mt _ _ _ _ _ _ _ _ _ _
  refine ⟨by decide, by decide, ?_, ?_, hflen, ?_⟩
  · intro hlt
    refine ⟨?_, ?_, ?_⟩
    · unfold bmp_checked_bmp_meta_rc_typed; simp only [hlt, ↓reduceDIte]
    · unfold bmp_checked_meta_write_typed; simp only [hlt, ↓reduceDIte]
    · unfold bmp_checked_meta_fail_typed bmp_checked_meta_write_typed; simp only [hlt, ↓reduceDIte]
  · intro buf pos end_ flags md mp mb hlt
    have hp : bmp_checked_bmp_parse_header_into_typed buf pos end_ flags md mp mb mt =
        bmp_checked_clear_short_meta_typed mt := by
      unfold bmp_checked_bmp_parse_header_into_typed; simp only [hlt, ↓reduceDIte]
    have hclen := clear_short_meta_len mt
    have hrc : bmp_checked_bmp_meta_rc_typed (bmp_checked_clear_short_meta_typed mt) = -1 := by
      unfold bmp_checked_bmp_meta_rc_typed; rw [hclen]; simp only [hlt, ↓reduceDIte]
    refine ⟨hp, ?_, hclen, hrc, fun j hj0 hj1 => clear_short_meta_all_neg1 mt j hj0 hj1⟩
    unfold bmp_checked_bmp_validate_into_typed
    simp only [hp, hrc, show (-1 : Int) < 0 by omega, ↓reduceDIte]
  · intro hge
    have href : ∀ j : Int, 0 ≤ j → j < 10 →
        aI64VecRefTyped (bmp_checked_meta_fail_typed mt err) j = if j = 0 then err else -1 := by
      intro j hj0 hj1
      unfold bmp_checked_meta_fail_typed
      rw [meta_write_ref mt hge _ _ _ _ _ _ _ _ _ _ j hj0 hj1]
      split
      · rfl
      · repeat (first | rfl | split)
    have h0 := href 0 (by omega) (by omega)
    refine ⟨meta_fail_rc_typed mt err hge, by simpa using h0, fun j hj1 hj10 => by
      have hj := href j (by omega) hj10
      simp only [show j ≠ 0 by omega, ↓reduceIte] at hj; exact hj,
      fun mt2 hge2 j hj0 hj10 => by
        rw [meta_write_ref mt hge s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 j hj0 hj10,
            meta_write_ref mt2 hge2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 j hj0 hj10]⟩

/-- Universal Theorem 3: invalid bounds/flags/caps fail closed with `-1` (`meta-fail`), and
    any missing/truncated/mismatched BITMAPFILEHEADER (`< 14 B`, bad `"BM"` magic, `< 26 B`,
    `bfSize < 26`, or `bfSize > avail`) fails closed with `-2` in both `bmp-parse-header-into`
    and `bmp-validate-into`. -/
theorem bmp_header_bad_args_magic_and_bfsize_universal
    (buf mt : List Int) (pos end_ flags md mp mb : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    ((pos < 0 ∨ end_ < pos ∨ end_ > aU8VecLenTyped buf ∨ flags < 0 ∨ flags > 3 ∨
      md < 0 ∨ mp < 0 ∨ mb < 0) →
      bmp_checked_bmp_parse_header_into_typed buf pos end_ flags md mp mb mt =
        bmp_checked_meta_fail_typed mt (-1) ∧
      bmp_checked_bmp_validate_into_typed buf pos end_ flags md mp mb mt =
        bmp_checked_meta_fail_typed mt (-1)) ∧
    (0 ≤ pos → pos ≤ end_ → end_ ≤ aU8VecLenTyped buf → 0 ≤ flags → flags ≤ 3 →
     0 ≤ md → 0 ≤ mp → 0 ≤ mb →
     (end_ - pos < 26 ∨
      bmp_checked_get_u8_typed buf pos ≠ 66 ∨
      bmp_checked_get_u8_typed buf (pos + 1) ≠ 77 ∨
      bmp_checked_get_u32le_typed buf (pos + 2) < 26 ∨
      bmp_checked_get_u32le_typed buf (pos + 2) > end_ - pos) →
      bmp_checked_bmp_parse_header_into_typed buf pos end_ flags md mp mb mt =
        bmp_checked_meta_fail_typed mt (-2) ∧
      bmp_checked_bmp_validate_into_typed buf pos end_ flags md mp mb mt =
        bmp_checked_meta_fail_typed mt (-2)) := by
  have hlen_nn : 0 ≤ aU8VecLenTyped buf := by
    unfold aU8VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _
  have hprop : ∀ e : Int, e < 0 →
      bmp_checked_bmp_parse_header_into_typed buf pos end_ flags md mp mb mt =
        bmp_checked_meta_fail_typed mt e →
      bmp_checked_bmp_validate_into_typed buf pos end_ flags md mp mb mt =
        bmp_checked_meta_fail_typed mt e := by
    intro e he hp
    unfold bmp_checked_bmp_validate_into_typed
    simp only [hp, meta_fail_rc_typed mt e hmt, he, ↓reduceDIte]
  constructor
  · intro hbad
    have hp : bmp_checked_bmp_parse_header_into_typed buf pos end_ flags md mp mb mt =
        bmp_checked_meta_fail_typed mt (-1) := by
      unfold bmp_checked_bmp_parse_header_into_typed
      simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
      have hcond : (if _h : (!bmp_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
        else if _h : (!bmp_checked_bmp_flags_valid_p_typed flags) = true then true
        else if _h : md < 0 then true
        else if _h : mp < 0 then true
        else decide (mb < 0)) = true := by
        unfold bmp_checked_check_bounds_typed bmp_checked_bmp_flags_valid_p_typed
        by_cases hb : pos < 0 ∨ end_ < pos ∨ end_ > aU8VecLenTyped buf
        · have hcb : ((((decide (aU8VecLenTyped buf ≥ 0)) && (decide (pos ≥ 0))) &&
                       (decide (pos ≤ end_))) && (decide (end_ ≤ aU8VecLenTyped buf))) = false := by
            simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
          simp only [hcb, Bool.not_false, ↓reduceDIte]
        · by_cases hf : flags < 0 ∨ flags > 3
          · have hfl : ((decide (flags ≥ 0)) && (decide (flags ≤ 3))) = false := by
              simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
            simp only [hfl, Bool.not_false, ↓reduceDIte]; split <;> rfl
          · repeat (first | (split; rfl) | (split; omega) | (simp only [decide_eq_true_eq]; omega))
      simp only [hcond, ↓reduceDIte]
    exact ⟨hp, hprop (-1) (by omega) hp⟩
  · intro hp0 hpe he hf0 hf1 hmd hmp hmb hbad
    have hcb : bmp_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
      unfold bmp_checked_check_bounds_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfl : bmp_checked_bmp_flags_valid_p_typed flags = true := by
      unfold bmp_checked_bmp_flags_valid_p_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hp : bmp_checked_bmp_parse_header_into_typed buf pos end_ flags md mp mb mt =
        bmp_checked_meta_fail_typed mt (-2) := by
      unfold bmp_checked_bmp_parse_header_into_typed
      simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfl, Bool.not_true,
                 Bool.false_eq_true, show ¬ (md < 0) by omega, show ¬ (mp < 0) by omega,
                 show ¬ (mb < 0) by omega, decide_false, ↓reduceDIte]
      by_cases h14 : end_ - pos < 14
      · simp only [h14, ↓reduceDIte]
      · simp only [h14, ↓reduceDIte]
        by_cases hsig : bmp_checked_bmp_has_sig_p_typed buf pos end_ = false
        · simp only [hsig, Bool.not_false, ↓reduceDIte]
        · have hsig_t : bmp_checked_bmp_has_sig_p_typed buf pos end_ = true := by
            cases h : bmp_checked_bmp_has_sig_p_typed buf pos end_ <;> simp_all
          have hbm : bmp_checked_get_u8_typed buf pos = 66 ∧
              bmp_checked_get_u8_typed buf (pos + 1) = 77 := by
            unfold bmp_checked_bmp_has_sig_p_typed at hsig_t
            simp only [hcb, show end_ - pos ≥ 2 by omega, ↓reduceDIte] at hsig_t
            split at hsig_t
            · simp only [decide_eq_true_eq] at hsig_t; exact ⟨by assumption, hsig_t⟩
            · cases hsig_t
          have hbf : bmp_checked_get_u32le_typed buf (pos + 2) < 26 ∨
              bmp_checked_get_u32le_typed buf (pos + 2) > end_ - pos := by omega
          have hbfc : ((decide (bmp_checked_get_u32le_typed buf (pos + 2) < 26)) ||
                       (decide (bmp_checked_get_u32le_typed buf (pos + 2) > end_ - pos))) = true := by
            simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbf
          simp only [hsig_t, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, hbfc]
    exact ⟨hp, hprop (-2) (by omega) hp⟩

/-- Universal Theorem 4: exact DIB `biSize` membership `{12, 40, 52, 56, 108, 124}`,
    `FLAG-STRICT-RESERVED` non-zero `bfReserved1/2` rejection (`-3`), and unsupported or
    truncated DIB header (`14 + biSize > bfSize`) rejection (`-3`). -/
theorem bmp_strict_reserved_and_dib_size_universal
    (buf mt : List Int) (pos end_ flags md mp mb bi_size : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    (bmp_checked_bmp_dib_size_valid_p_typed bi_size = true ↔
      bi_size = 12 ∨ bi_size = 40 ∨ bi_size = 52 ∨ bi_size = 56 ∨ bi_size = 108 ∨ bi_size = 124) ∧
    (bmp_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true →
     bmp_checked_bmp_flags_valid_p_typed flags = true →
     0 ≤ md → 0 ≤ mp → 0 ≤ mb →
     end_ - pos ≥ 14 →
     bmp_checked_bmp_has_sig_p_typed buf pos end_ = true →
     26 ≤ bmp_checked_get_u32le_typed buf (pos + 2) →
     bmp_checked_get_u32le_typed buf (pos + 2) ≤ end_ - pos →
     ((bmp_checked_flag_set_p_typed flags 2 = true ∧
        (bmp_checked_get_u16le_typed buf (pos + 6) ≠ 0 ∨
         bmp_checked_get_u16le_typed buf (pos + 8) ≠ 0)) ∨
      bmp_checked_bmp_dib_size_valid_p_typed (bmp_checked_get_u32le_typed buf (pos + 14)) = false ∨
      14 + bmp_checked_get_u32le_typed buf (pos + 14) > bmp_checked_get_u32le_typed buf (pos + 2)) →
      bmp_checked_bmp_parse_header_into_typed buf pos end_ flags md mp mb mt =
        bmp_checked_meta_fail_typed mt (-3) ∧
      bmp_checked_bmp_validate_into_typed buf pos end_ flags md mp mb mt =
        bmp_checked_meta_fail_typed mt (-3)) := by
  constructor
  · unfold bmp_checked_bmp_dib_size_valid_p_typed
    simp only [Bool.or_eq_true, decide_eq_true_eq]
    constructor <;> intro h <;> omega
  · intro hcb hfl hmd hmp hmb h14 hsig hbf0 hbf1 hbad
    have hp : bmp_checked_bmp_parse_header_into_typed buf pos end_ flags md mp mb mt =
        bmp_checked_meta_fail_typed mt (-3) := by
      unfold bmp_checked_bmp_parse_header_into_typed
      have hbfok : ((decide (bmp_checked_get_u32le_typed buf (pos + 2) < 26)) ||
                    (decide (bmp_checked_get_u32le_typed buf (pos + 2) > end_ - pos))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfl, Bool.not_true,
                 Bool.false_eq_true, show ¬ (md < 0) by omega, show ¬ (mp < 0) by omega,
                 show ¬ (mb < 0) by omega, decide_false, show ¬ (end_ - pos < 14) by omega,
                 hsig, hbfok, ↓reduceDIte]
      by_cases hres : (bmp_checked_flag_set_p_typed flags 2 &&
          (!decide (bmp_checked_get_u16le_typed buf (pos + 6) = 0) ||
           !decide (bmp_checked_get_u16le_typed buf (pos + 8) = 0))) = true
      · simp only [hres, ↓reduceDIte]
      · simp only [hres, Bool.false_eq_true, ↓reduceDIte]
        have hdib : ((!bmp_checked_bmp_dib_size_valid_p_typed
                      (bmp_checked_get_u32le_typed buf (pos + 14))) ||
                     decide (14 + bmp_checked_get_u32le_typed buf (pos + 14) >
                             bmp_checked_get_u32le_typed buf (pos + 2))) = true := by
          simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq]
          rcases hbad with ⟨hf2, hnz⟩ | hinv | htr
          · exfalso; apply hres
            simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]
            exact ⟨hf2, hnz⟩
          · exact Or.inl hinv
          · exact Or.inr htr
        simp only [hdib, ↓reduceDIte]
    refine ⟨hp, ?_⟩
    unfold bmp_checked_bmp_validate_into_typed
    simp only [hp, meta_fail_rc_typed mt (-3) hmt, show (-3 : Int) < 0 by omega, ↓reduceDIte]

/-- Universal Theorem 5: dimensions and INT_MIN (`-2147483648`) negation-overflow CVE guard
    (`-4`): OS/2 `w < 1 ∨ h < 1`, Windows `w <= 0 ∨ h == 0 ∨ h == -2147483648`, and
    `w > max-dim ∨ abs_h > max-dim` all fail closed with `-4`. -/
theorem bmp_dimensions_and_int_min_cve_guard_universal
    (buf mt : List Int) (pos bf_size bf_off bi_size w abs_h top_down planes bpp comp img_size
      clr_used md mp mb : Int) :
    ((bmp_checked_get_u16le_typed buf (pos + 18) < 1 ∨
      bmp_checked_get_u16le_typed buf (pos + 20) < 1) →
      bmp_checked_parse_dib_header_typed buf pos bf_size bf_off 12 md mp mb mt =
        bmp_checked_meta_fail_typed mt (-4)) ∧
    (bi_size ≠ 12 →
     (bmp_checked_get_i32le_typed buf (pos + 18) ≤ 0 ∨
      bmp_checked_get_i32le_typed buf (pos + 22) = 0 ∨
      bmp_checked_get_i32le_typed buf (pos + 22) = -2147483648) →
      bmp_checked_parse_dib_header_typed buf pos bf_size bf_off bi_size md mp mb mt =
        bmp_checked_meta_fail_typed mt (-4)) ∧
    ((w > md ∨ abs_h > md) →
      bmp_checked_parse_header_fields_typed buf pos bf_size bf_off bi_size w abs_h top_down
        planes bpp comp img_size clr_used md mp mb mt =
        bmp_checked_meta_fail_typed mt (-4)) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hbad
    unfold bmp_checked_parse_dib_header_typed
    have hc : ((decide (bmp_checked_get_u16le_typed buf (pos + 18) < 1)) ||
               (decide (bmp_checked_get_u16le_typed buf (pos + 20) < 1))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
    simp only [↓reduceDIte, hc]
  · intro hne hbad
    unfold bmp_checked_parse_dib_header_typed
    have hc : (((decide (bmp_checked_get_i32le_typed buf (pos + 18) ≤ 0)) ||
                (decide (bmp_checked_get_i32le_typed buf (pos + 22) = 0))) ||
               (decide (bmp_checked_get_i32le_typed buf (pos + 22) = -2147483648))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hne, ↓reduceDIte, hc]
  · intro hbad
    unfold bmp_checked_parse_header_fields_typed
    have hc : ((decide (w > md)) || (decide (abs_h > md))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
    simp only [hc, ↓reduceDIte]

/-- Universal Theorem 6: exact format validation (`-5`): `bpp-valid?` for OS/2 (`12`) vs
    Windows (`>= 40`), `bitfields-masks-valid?` (non-zero, pairwise disjoint, 16-bit range
    when `bpp = 16`), and `check-format` across `planes`, `bpp`, `BI_RGB`, `BI_RLE8`,
    `BI_RLE4`, `BI_BITFIELDS`, and unknown compressions. -/
theorem bmp_format_planes_bpp_comp_bitfields_universal
    (buf : List Int) (pos bf_size bi_size planes bpp comp top_down : Int) :
    (bmp_checked_bpp_valid_p_typed 12 bpp = true ↔ bpp = 1 ∨ bpp = 4 ∨ bpp = 8 ∨ bpp = 24) ∧
    (bi_size ≠ 12 → (bmp_checked_bpp_valid_p_typed bi_size bpp = true ↔
      bpp = 1 ∨ bpp = 4 ∨ bpp = 8 ∨ bpp = 16 ∨ bpp = 24 ∨ bpp = 32)) ∧
    (∀ m : Int, bmp_checked_mask_contiguous_p_typed m = true ↔
      m > 0 ∧ aFxAndInt (aFxAddInt m (aFxAndInt m (aFxSubInt 0 m))) m = 0) ∧
    (bmp_checked_bitfields_masks_valid_p_typed buf pos bf_size bi_size bpp = true ↔
      (if bi_size ≥ 56 then 70 else 66) ≤ bf_size ∧
      let rm := bmp_checked_get_u32le_typed buf (pos + 54)
      let gm := bmp_checked_get_u32le_typed buf (pos + 58)
      let bm := bmp_checked_get_u32le_typed buf (pos + 62)
      let am := if bi_size ≥ 56 then bmp_checked_get_u32le_typed buf (pos + 66) else 0
      let max_m := if bpp = 32 then 4294967295 else 65535
      bmp_checked_mask_contiguous_p_typed rm = true ∧
      bmp_checked_mask_contiguous_p_typed gm = true ∧
      bmp_checked_mask_contiguous_p_typed bm = true ∧
      rm ≤ max_m ∧ gm ≤ max_m ∧ bm ≤ max_m ∧
      aFxAndInt rm gm = 0 ∧ aFxAndInt rm bm = 0 ∧ aFxAndInt gm bm = 0 ∧
      (am = 0 ∨
        (bmp_checked_mask_contiguous_p_typed am = true ∧
         am ≤ max_m ∧
         aFxAndInt am (aFxOrInt (aFxOrInt rm gm) bm) = 0))) ∧
    ((planes ≠ 1 ∨ bmp_checked_bpp_valid_p_typed bi_size bpp = false) →
      bmp_checked_check_format_typed buf pos bf_size bi_size planes bpp comp top_down = -5) ∧
    (planes = 1 → bmp_checked_bpp_valid_p_typed bi_size bpp = true →
      bmp_checked_check_format_typed buf pos bf_size bi_size planes bpp comp top_down =
        if comp = 0 then 0
        else if comp = 1 then (if bpp = 8 ∧ top_down = 0 then 0 else -5)
        else if comp = 2 then (if bpp = 4 ∧ top_down = 0 then 0 else -5)
        else if comp = 3 then
          (if bi_size ≥ 40 ∧ (bpp = 16 ∨ bpp = 32) ∧
              bmp_checked_bitfields_masks_valid_p_typed buf pos bf_size bi_size bpp = true
           then 0 else -5)
        else -5) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold bmp_checked_bpp_valid_p_typed
    simp only [↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq]
    constructor <;> intro h <;> omega
  · intro hne
    unfold bmp_checked_bpp_valid_p_typed
    simp only [hne, ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq]
    constructor <;> intro h <;> omega
  · intro m
    unfold bmp_checked_mask_contiguous_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
  · dsimp only
    unfold bmp_checked_bitfields_masks_valid_p_typed
    have hneed_eq : (if _h : bi_size ≥ 56 then (70 : Int) else 66) = (if bi_size ≥ 56 then 70 else 66) := by
      split <;> simp_all
    have ham_eq : (if _h : bi_size ≥ 56 then bmp_checked_get_u32le_typed buf (pos + 66) else 0) =
        (if bi_size ≥ 56 then bmp_checked_get_u32le_typed buf (pos + 66) else 0) := by
      split <;> simp_all
    have hmax_eq : (if _h : bpp = 32 then (4294967295 : Int) else 65535) =
        (if bpp = 32 then 4294967295 else 65535) := by
      split <;> simp_all
    dsimp only; rw [hneed_eq]
    by_cases hneed : (if bi_size ≥ 56 then (70 : Int) else 66) > bf_size
    · simp only [hneed, ↓reduceDIte, Bool.false_eq_true, false_iff]; omega
    · simp only [hneed, ↓reduceDIte, ham_eq, hmax_eq, dite_true_iff, dite_or_true_iff,
                 Bool.and_eq_true, decide_eq_true_eq, and_assoc]
      constructor
      · intro h; exact ⟨by omega, h⟩
      · intro ⟨_, h⟩; exact h
  · intro hbad
    unfold bmp_checked_check_format_typed
    rcases hbad with hp | hb
    · simp only [hp, decide_false, Bool.not_false, ↓reduceDIte]
    · by_cases hp : planes = 1
      · simp only [hp, decide_true, Bool.not_true, Bool.false_eq_true, hb, Bool.not_false, ↓reduceDIte]
      · simp only [hp, decide_false, Bool.not_false, ↓reduceDIte]
  · intro hp hb
    unfold bmp_checked_check_format_typed
    simp only [hp, decide_true, Bool.not_true, Bool.false_eq_true, hb, ↓reduceDIte]
    by_cases hc0 : comp = 0
    · simp only [hc0, ↓reduceDIte, ↓reduceIte]
    · simp only [hc0, ↓reduceDIte, ↓reduceIte]
      by_cases hc1 : comp = 1
      · simp only [hc1, ↓reduceDIte, ↓reduceIte]
        by_cases h8 : bpp = 8 ∧ top_down = 0
        · simp only [h8, and_self, decide_true, Bool.and_true, ↓reduceDIte, ↓reduceIte]
        · have h8f : (decide (bpp = 8) && decide (top_down = 0)) = false := by
            simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
          simp only [h8, h8f, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
      · simp only [hc1, ↓reduceDIte, ↓reduceIte]
        by_cases hc2 : comp = 2
        · simp only [hc2, ↓reduceDIte, ↓reduceIte]
          by_cases h4 : bpp = 4 ∧ top_down = 0
          · simp only [h4, and_self, decide_true, Bool.and_true, ↓reduceDIte, ↓reduceIte]
          · have h4f : (decide (bpp = 4) && decide (top_down = 0)) = false := by
              simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
            simp only [h4, h4f, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
        · simp only [hc2, ↓reduceDIte, ↓reduceIte]
          by_cases hc3 : comp = 3
          · simp only [hc3, ↓reduceDIte, ↓reduceIte]
            by_cases h40 : bi_size ≥ 40
            · simp only [h40, true_and, ↓reduceDIte]
              by_cases hb1632 : bpp = 16 ∨ bpp = 32
              · have hb_t : (decide (bpp = 16) || decide (bpp = 32)) = true := by
                  simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hb1632
                simp only [hb_t, hb1632, true_and, ↓reduceDIte]
                cases bmp_checked_bitfields_masks_valid_p_typed buf pos bf_size bi_size bpp <;> simp
              · have hb_f : (decide (bpp = 16) || decide (bpp = 32)) = false := by
                  simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
                simp only [hb_f, hb1632, false_and, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
            · simp only [h40, false_and, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
          · simp only [hc3, ↓reduceDIte, ↓reduceIte]

/-- Universal Theorem 7: exact palette entry cap and `bfOffBits` bounds (`-6`) in
    `max-palette-entries` and `check-palette-and-offset`. -/
theorem bmp_palette_and_bfoffbits_bounds_universal
    (bi_size bpp comp clr_used bf_off bf_size : Int) :
    (bmp_checked_max_palette_entries_typed bpp =
      if bpp = 1 then 2 else if bpp = 4 then 16 else if bpp = 8 then 256 else 0) ∧
    (let pal_entry_sz := if bi_size = 12 then 3 else 4
     let extra_masks := if bi_size = 40 ∧ comp = 3 then 12 else 0
     let pal_off := 14 + bi_size + extra_masks
     let max_pal := bmp_checked_max_palette_entries_typed bpp
     let pal_entries := if bpp ≤ 8 ∧ clr_used = 0 then max_pal else clr_used
     let min_off := pal_off + pal_entries * pal_entry_sz
     bmp_checked_check_palette_and_offset_typed bi_size bpp comp clr_used bf_off bf_size =
       if (bpp ≤ 8 ∧ clr_used > max_pal) ∨ (bpp > 8 ∧ clr_used > 256) ∨
          bf_off < min_off ∨ bf_off > bf_size
       then -6 else 0) := by
  constructor
  · unfold bmp_checked_max_palette_entries_typed
    by_cases h1 : bpp = 1; · simp [h1]
    by_cases h4 : bpp = 4; · simp [h1, h4]
    by_cases h8 : bpp = 8; · simp [h1, h4, h8]
    simp [h1, h4, h8]
  · dsimp only
    unfold bmp_checked_check_palette_and_offset_typed; dsimp only
    have hpe : (if _h : bi_size = 12 then (3 : Int) else 4) = (if bi_size = 12 then 3 else 4) := by
      by_cases h : bi_size = 12 <;> simp [h]
    have hem : (if _h : (decide (bi_size = 40) && decide (comp = 3)) = true then (12 : Int) else 0) =
        (if bi_size = 40 ∧ comp = 3 then 12 else 0) := by
      by_cases h : bi_size = 40 ∧ comp = 3
      · simp [h]
      · have hf : (decide (bi_size = 40) && decide (comp = 3)) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        simp [h, hf]
    simp only [hpe, hem]
    by_cases h1 : bpp ≤ 8 ∧ clr_used > bmp_checked_max_palette_entries_typed bpp
    · have hc1 : (decide (bpp ≤ 8) && decide (clr_used > bmp_checked_max_palette_entries_typed bpp)) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; exact h1
      rw [hc1]
      simp only [h1, and_self, true_or, ↓reduceDIte, ↓reduceIte]
    · have hc1 : (decide (bpp ≤ 8) && decide (clr_used > bmp_checked_max_palette_entries_typed bpp)) = false := by
        simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hc1, h1, false_or, Bool.false_eq_true, ↓reduceDIte]
      by_cases h2 : bpp > 8 ∧ clr_used > 256
      · have hc2 : (decide (bpp > 8) && decide (clr_used > 256)) = true := by
          simp only [Bool.and_eq_true, decide_eq_true_eq]; exact h2
        rw [hc2]
        simp only [h2, and_self, true_or, ↓reduceDIte, ↓reduceIte]
      · have hc2 : (decide (bpp > 8) && decide (clr_used > 256)) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hc2, h2, false_or, Bool.false_eq_true, ↓reduceDIte]
        have hpal : (if _h : (decide (bpp ≤ 8) && decide (clr_used = 0)) = true
                     then bmp_checked_max_palette_entries_typed bpp else clr_used) =
            (if bpp ≤ 8 ∧ clr_used = 0 then bmp_checked_max_palette_entries_typed bpp else clr_used) := by
          by_cases hp : bpp ≤ 8 ∧ clr_used = 0
          · simp [hp]
          · have hpf : (decide (bpp ≤ 8) && decide (clr_used = 0)) = false := by
              simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
            simp [hp, hpf]
        simp only [hpal]
        by_cases h3 : bf_off < 14 + bi_size + (if bi_size = 40 ∧ comp = 3 then 12 else 0) +
            (if bpp ≤ 8 ∧ clr_used = 0 then bmp_checked_max_palette_entries_typed bpp else clr_used) *
            (if bi_size = 12 then 3 else 4) ∨ bf_off > bf_size
        · have hc3 : (decide (bf_off < 14 + bi_size + (if bi_size = 40 ∧ comp = 3 then 12 else 0) +
            (if bpp ≤ 8 ∧ clr_used = 0 then bmp_checked_max_palette_entries_typed bpp else clr_used) *
            (if bi_size = 12 then 3 else 4)) || decide (bf_off > bf_size)) = true := by
            simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h3
          simp only [hc3, h3, ↓reduceDIte, ↓reduceIte]
        · have hc3 : (decide (bf_off < 14 + bi_size + (if bi_size = 40 ∧ comp = 3 then 12 else 0) +
            (if bpp ≤ 8 ∧ clr_used = 0 then bmp_checked_max_palette_entries_typed bpp else clr_used) *
            (if bi_size = 12 then 3 else 4)) || decide (bf_off > bf_size)) = false := by
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
          simp only [hc3, h3, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

/-- Universal Theorem 8: 61-bit overflow-safe `bmp-row-stride` (`((w * bpp + 31) / 32) * 4`)
    and `bmp-decoded-bytes` (`w * h * 4 <= max_fixnum`). -/
theorem bmp_row_stride_and_decoded_bytes_overflow_safe_universal (w h bpp : Int) :
    (bmp_checked_bmp_row_stride_typed w bpp =
      if w < 1 ∨ w > 2147483647 ∨ bpp < 1 ∨ bpp > 32 then -1
      else Int.fdiv (w * bpp + 31) 32 * 4) ∧
    (1 ≤ w → w ≤ 2147483647 → 1 ≤ bpp → bpp ≤ 32 →
      4 ≤ bmp_checked_bmp_row_stride_typed w bpp ∧
      bmp_checked_bmp_row_stride_typed w bpp % 4 = 0) ∧
    (bmp_checked_bmp_decoded_bytes_typed w h =
      if w < 1 ∨ w > 2147483647 ∨ h < 1 ∨ h > 2147483647 ∨
         h > bmp_checked_div_pos_typed (bmp_checked_div_pos_typed bmp_checked_max_fixnum_typed 4) w
      then -1
      else w * h * 4) ∧
    (bmp_checked_bmp_decoded_bytes_typed w h ≥ 0 →
      4 ≤ bmp_checked_bmp_decoded_bytes_typed w h ∧
      bmp_checked_bmp_decoded_bytes_typed w h ≤ bmp_checked_max_fixnum_typed) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · unfold bmp_checked_bmp_row_stride_typed
    by_cases hbad : w < 1 ∨ w > 2147483647 ∨ bpp < 1 ∨ bpp > 32
    · have hc : ((((decide (w < 1)) || (decide (w > 2147483647))) || (decide (bpp < 1))) ||
                 (decide (bpp > 32))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [hc, hbad, ↓reduceDIte, ↓reduceIte]
    · have hc : ((((decide (w < 1)) || (decide (w > 2147483647))) || (decide (bpp < 1))) ||
                 (decide (bpp > 32))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hc, hbad, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
  · intro hw1 hw2 hb1 hb2
    unfold bmp_checked_bmp_row_stride_typed
    have hc : ((((decide (w < 1)) || (decide (w > 2147483647))) || (decide (bpp < 1))) ||
               (decide (bpp > 32))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    have hmul : 1 ≤ w * bpp := Int.mul_pos (by omega) (by omega)
    have hdiv : 1 ≤ Int.fdiv (w * bpp + 31) 32 := by
      rw [Int.fdiv_eq_ediv]; omega
    omega
  · unfold bmp_checked_bmp_decoded_bytes_typed
    by_cases h1 : w < 1 ∨ w > 2147483647 ∨ h < 1 ∨ h > 2147483647
    · have hc : ((((decide (w < 1)) || (decide (w > 2147483647))) || (decide (h < 1))) ||
                 (decide (h > 2147483647))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [hc, ↓reduceDIte, show w < 1 ∨ w > 2147483647 ∨ h < 1 ∨ h > 2147483647 ∨
        h > bmp_checked_div_pos_typed (bmp_checked_div_pos_typed bmp_checked_max_fixnum_typed 4) w by omega,
        ↓reduceIte]
    · have hc : ((((decide (w < 1)) || (decide (w > 2147483647))) || (decide (h < 1))) ||
                 (decide (h > 2147483647))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hc, Bool.false_eq_true, ↓reduceDIte]
      by_cases h2 : h > bmp_checked_div_pos_typed (bmp_checked_div_pos_typed bmp_checked_max_fixnum_typed 4) w
      · simp only [h2, or_true, ↓reduceDIte, ↓reduceIte]
      · simp only [h2, or_false, h1, ↓reduceDIte, ↓reduceIte]
  · intro hnn
    unfold bmp_checked_bmp_decoded_bytes_typed at hnn ⊢
    split at hnn
    · omega
    · rename_i h1
      simp only [Bool.not_eq_true, Bool.or_eq_false_iff, decide_eq_false_iff_not] at h1
      split at hnn
      · omega
      · rename_i h2
        have hw1 : 1 ≤ w := by omega
        have hh1 : 1 ≤ h := by omega
        have hwh1 : 1 ≤ w * h := Int.mul_pos (by omega) (by omega)
        have hdiv_eq : bmp_checked_div_pos_typed (bmp_checked_div_pos_typed bmp_checked_max_fixnum_typed 4) w =
            (288230376151711743 : Int) / w := by
          unfold bmp_checked_div_pos_typed bmp_checked_max_fixnum_typed
          simp only [show ¬ ((4 : Int) ≤ 0) by omega, show ¬ (w ≤ 0) by omega, ↓reduceDIte]
          have h4 : Int.fdiv 1152921504606846975 4 = 288230376151711743 := by decide
          rw [h4, Int.fdiv_eq_ediv]
          simp only [show (0 : Int) ≤ w by omega, true_or, ↓reduceIte, Int.sub_zero]
        have hle_div : h ≤ (288230376151711743 : Int) / w := by
          have : h ≤ bmp_checked_div_pos_typed (bmp_checked_div_pos_typed bmp_checked_max_fixnum_typed 4) w := by omega
          rwa [hdiv_eq] at this
        have hwh_le : w * h ≤ 288230376151711743 := by
          have h1' : w * h ≤ w * ((288230376151711743 : Int) / w) :=
            Int.mul_le_mul_of_nonneg_left hle_div (by omega)
          have h2' : w * ((288230376151711743 : Int) / w) ≤ 288230376151711743 := by
            have hrem := Int.mul_ediv_add_emod 288230376151711743 w
            have hmod_nn : 0 ≤ (288230376151711743 : Int) % w := Int.emod_nonneg _ (by omega)
            omega
          omega
        have h1f : ((((decide (w < 1)) || (decide (w > 2147483647))) || (decide (h < 1))) ||
                    (decide (h > 2147483647))) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        rw [h1f]
        simp only [Bool.false_eq_true, h2, ↓reduceDIte]
        unfold bmp_checked_max_fixnum_typed
        omega

/-- Universal Theorem 9: bomb caps (`-7`), `biSizeImage` desync (`-10`), and exact 10-slot
    metadata write in `parse-header-fields`. -/
theorem bmp_bomb_caps_and_bisizeimage_desync_universal
    (buf mt : List Int) (pos bf_size bf_off bi_size w abs_h top_down planes bpp comp img_size
      clr_used md mp mb : Int)
    (hdim : w ≤ md ∧ abs_h ≤ md)
    (hfmt : 0 ≤ bmp_checked_check_format_typed buf pos bf_size bi_size planes bpp comp top_down)
    (hpal : 0 ≤ bmp_checked_check_palette_and_offset_typed bi_size bpp comp clr_used bf_off bf_size) :
    let stride := bmp_checked_bmp_row_stride_typed w bpp
    let dec := bmp_checked_bmp_decoded_bytes_typed w abs_h
    ((stride < 4 ∨ dec < 4 ∨
      abs_h > bmp_checked_div_pos_typed bmp_checked_max_fixnum_typed stride ∨
      abs_h > bmp_checked_div_pos_typed mp w ∨
      dec > mb) →
      bmp_checked_parse_header_fields_typed buf pos bf_size bf_off bi_size w abs_h top_down
        planes bpp comp img_size clr_used md mp mb mt =
        bmp_checked_meta_fail_typed mt (-7)) ∧
    (4 ≤ stride → 4 ≤ dec →
     abs_h ≤ bmp_checked_div_pos_typed bmp_checked_max_fixnum_typed stride →
     abs_h ≤ bmp_checked_div_pos_typed mp w →
     dec ≤ mb →
      bmp_checked_parse_header_fields_typed buf pos bf_size bf_off bi_size w abs_h top_down
        planes bpp comp img_size clr_used md mp mb mt =
        if img_size > bf_size - bf_off ∨
           ((comp = 0 ∨ comp = 3) ∧ img_size > 0 ∧ img_size < stride * abs_h)
        then bmp_checked_meta_fail_typed mt (-10)
        else bmp_checked_meta_write_typed mt (pos + bf_size) w abs_h bpp comp top_down
               bf_off stride dec (pos + bf_size)) := by
  dsimp only
  have hdim_f : ((decide (w > md)) || (decide (abs_h > md))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  constructor
  · intro hbomb
    unfold bmp_checked_parse_header_fields_typed
    simp only [hdim_f, Bool.false_eq_true, show ¬ (bmp_checked_check_format_typed buf pos bf_size bi_size planes bpp comp top_down < 0) by omega,
               show ¬ (bmp_checked_check_palette_and_offset_typed bi_size bpp comp clr_used bf_off bf_size < 0) by omega,
               ↓reduceDIte]
    by_cases h4 : bmp_checked_bmp_row_stride_typed w bpp < 4 ∨
        bmp_checked_bmp_decoded_bytes_typed w abs_h < 4
    · have hc4 : (decide (bmp_checked_bmp_row_stride_typed w bpp < 4) ||
                  decide (bmp_checked_bmp_decoded_bytes_typed w abs_h < 4)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h4
      simp only [hc4, ↓reduceDIte]
    · have hc4 : (decide (bmp_checked_bmp_row_stride_typed w bpp < 4) ||
                  decide (bmp_checked_bmp_decoded_bytes_typed w abs_h < 4)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hc4, Bool.false_eq_true, ↓reduceDIte]
      have hcap : (if _h : abs_h > bmp_checked_div_pos_typed bmp_checked_max_fixnum_typed
                      (bmp_checked_bmp_row_stride_typed w bpp) then true
        else if _h : abs_h > bmp_checked_div_pos_typed mp w then true
        else decide (bmp_checked_bmp_decoded_bytes_typed w abs_h > mb)) = true := by
        repeat (first | (split; rfl) | (split; omega) | (simp only [decide_eq_true_eq]; omega))
      simp only [hcap, ↓reduceDIte]
  · intro hs4 hd4 hfix hpx hdec
    unfold bmp_checked_parse_header_fields_typed
    have hc4 : (decide (bmp_checked_bmp_row_stride_typed w bpp < 4) ||
                decide (bmp_checked_bmp_decoded_bytes_typed w abs_h < 4)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hdim_f, Bool.false_eq_true, show ¬ (bmp_checked_check_format_typed buf pos bf_size bi_size planes bpp comp top_down < 0) by omega,
               show ¬ (bmp_checked_check_palette_and_offset_typed bi_size bpp comp clr_used bf_off bf_size < 0) by omega,
               hc4, show ¬ (abs_h > bmp_checked_div_pos_typed bmp_checked_max_fixnum_typed
                             (bmp_checked_bmp_row_stride_typed w bpp)) by omega,
               show ¬ (abs_h > bmp_checked_div_pos_typed mp w) by omega,
               show ¬ (bmp_checked_bmp_decoded_bytes_typed w abs_h > mb) by omega,
               decide_false, ↓reduceDIte]
    by_cases hdes : img_size > bf_size - bf_off ∨
        ((comp = 0 ∨ comp = 3) ∧ img_size > 0 ∧
         img_size < bmp_checked_bmp_row_stride_typed w bpp * abs_h)
    · have hcd : (decide (img_size > bf_size - bf_off) ||
                  (((decide (comp = 0) || decide (comp = 3)) && decide (img_size > 0)) &&
                   decide (img_size < bmp_checked_bmp_row_stride_typed w bpp * abs_h))) = true := by
        simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
        rcases hdes with h1 | ⟨h2, h3, h4⟩
        · exact Or.inl h1
        · exact Or.inr ⟨⟨h2, h3⟩, h4⟩
      simp only [hcd, hdes, ↓reduceDIte, ↓reduceIte]
    · have hcd : (decide (img_size > bf_size - bf_off) ||
                  (((decide (comp = 0) || decide (comp = 3)) && decide (img_size > 0)) &&
                   decide (img_size < bmp_checked_bmp_row_stride_typed w bpp * abs_h))) = false := by
        simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hcd, hdes, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

/-- Universal Theorem 10: post-header validation in `bmp-validate-into`: truncated
    uncompressed pixel array (`-8`), invalid RLE8/RLE4 stream (`-9`), trailing bytes without
    `FLAG-ALLOW-TRAILING` (`-12`), and acceptance when all checks pass. -/
theorem bmp_validate_uncompressed_truncation_and_trailing_universal
    (buf mt : List Int) (pos end_ flags md mp mb : Int)
    (hm1_ok : 0 ≤ bmp_checked_bmp_meta_rc_typed
      (bmp_checked_bmp_parse_header_into_typed buf pos end_ flags md mp mb mt)) :
    let m1 := bmp_checked_bmp_parse_header_into_typed buf pos end_ flags md mp mb mt
    let w := bmp_checked_get_i64_typed m1 1
    let abs_h := bmp_checked_get_i64_typed m1 2
    let bpp := bmp_checked_get_i64_typed m1 3
    let comp := bmp_checked_get_i64_typed m1 4
    let bf_off := bmp_checked_get_i64_typed m1 6
    let stride := bmp_checked_get_i64_typed m1 7
    let cend := bmp_checked_get_i64_typed m1 9
    let img_size := bmp_checked_get_u32le_typed buf (pos + 34)
    let clr_used := bmp_checked_get_u32le_typed buf (pos + 46)
    let rle_end := if img_size > 0 then pos + (bf_off + img_size) else cend
    let pal_entries := if clr_used > 0 then clr_used else if bpp = 8 then 256 else 16
    (((comp = 0 ∨ comp = 3) ∧ (cend - pos) - bf_off < stride * abs_h) →
      bmp_checked_bmp_validate_into_typed buf pos end_ flags md mp mb mt =
        bmp_checked_meta_fail_typed m1 (-8)) ∧
    (¬ ((comp = 0 ∨ comp = 3) ∧ (cend - pos) - bf_off < stride * abs_h) →
     ((comp = 1 ∨ comp = 2) ∧
      bmp_checked_rle_validate_typed buf (pos + bf_off) rle_end w abs_h (decide (comp = 2)) pal_entries < 0) →
      bmp_checked_bmp_validate_into_typed buf pos end_ flags md mp mb mt =
        bmp_checked_meta_fail_typed m1 (-9)) ∧
    (¬ ((comp = 0 ∨ comp = 3) ∧ (cend - pos) - bf_off < stride * abs_h) →
     ¬ ((comp = 1 ∨ comp = 2) ∧
        bmp_checked_rle_validate_typed buf (pos + bf_off) rle_end w abs_h (decide (comp = 2)) pal_entries < 0) →
     bmp_checked_bmp_validate_into_typed buf pos end_ flags md mp mb mt =
       if bmp_checked_flag_set_p_typed flags 1 = false ∧ cend < end_
       then bmp_checked_meta_fail_typed m1 (-12)
       else m1) := by
  dsimp only
  generalize hm1_def : bmp_checked_bmp_parse_header_into_typed buf pos end_ flags md mp mb mt = m1 at *
  have hrc_nl : ¬ (bmp_checked_bmp_meta_rc_typed m1 < 0) := by omega
  have hrend_eq :
      (if _h : bmp_checked_get_u32le_typed buf (pos + 34) > 0 then
          pos + (bmp_checked_get_i64_typed m1 6 + bmp_checked_get_u32le_typed buf (pos + 34))
        else bmp_checked_get_i64_typed m1 9) =
      (if bmp_checked_get_u32le_typed buf (pos + 34) > 0 then
          pos + (bmp_checked_get_i64_typed m1 6 + bmp_checked_get_u32le_typed buf (pos + 34))
        else bmp_checked_get_i64_typed m1 9) := by
    by_cases h : bmp_checked_get_u32le_typed buf (pos + 34) > 0 <;> simp only [h, ↓reduceDIte, ↓reduceIte]
  have hpal_eq :
      (if _h : bmp_checked_get_u32le_typed buf (pos + 46) > 0 then bmp_checked_get_u32le_typed buf (pos + 46)
        else if _h : bmp_checked_get_i64_typed m1 3 = 8 then 256 else 16) =
      (if bmp_checked_get_u32le_typed buf (pos + 46) > 0 then bmp_checked_get_u32le_typed buf (pos + 46)
        else if bmp_checked_get_i64_typed m1 3 = 8 then 256 else 16) := by
    by_cases h1 : bmp_checked_get_u32le_typed buf (pos + 46) > 0
    · simp only [h1, ↓reduceDIte, ↓reduceIte]
    · by_cases h2 : bmp_checked_get_i64_typed m1 3 = 8 <;> simp only [h1, h2, ↓reduceDIte, ↓reduceIte]
  refine ⟨?_, ?_, ?_⟩
  · intro htrunc
    unfold bmp_checked_bmp_validate_into_typed; dsimp only; rw [hm1_def]
    have h8 : (((decide (bmp_checked_get_i64_typed m1 4 = 0)) || (decide (bmp_checked_get_i64_typed m1 4 = 3))) &&
               (decide ((bmp_checked_get_i64_typed m1 9 - pos) - bmp_checked_get_i64_typed m1 6 <
                        bmp_checked_get_i64_typed m1 7 * bmp_checked_get_i64_typed m1 2))) = true := by
      simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]; exact htrunc
    simp only [hrc_nl, h8, ↓reduceDIte]
  · intro hnot8 hrle9
    unfold bmp_checked_bmp_validate_into_typed; dsimp only; rw [hm1_def]
    have h8f : (((decide (bmp_checked_get_i64_typed m1 4 = 0)) || (decide (bmp_checked_get_i64_typed m1 4 = 3))) &&
                (decide ((bmp_checked_get_i64_typed m1 9 - pos) - bmp_checked_get_i64_typed m1 6 <
                         bmp_checked_get_i64_typed m1 7 * bmp_checked_get_i64_typed m1 2))) = false := by
      simp only [Bool.and_eq_false_iff, Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have h9c : (decide (bmp_checked_get_i64_typed m1 4 = 1) || decide (bmp_checked_get_i64_typed m1 4 = 2)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hrle9.1
    simp only [hrc_nl, h8f, Bool.false_eq_true, h9c, ↓reduceDIte]
    rw [hrend_eq, hpal_eq]
    simp only [decide_eq_true hrle9.2, ↓reduceDIte]
  · intro hnot8 hnot9
    unfold bmp_checked_bmp_validate_into_typed; dsimp only; rw [hm1_def]
    have h8f : (((decide (bmp_checked_get_i64_typed m1 4 = 0)) || (decide (bmp_checked_get_i64_typed m1 4 = 3))) &&
                (decide ((bmp_checked_get_i64_typed m1 9 - pos) - bmp_checked_get_i64_typed m1 6 <
                         bmp_checked_get_i64_typed m1 7 * bmp_checked_get_i64_typed m1 2))) = false := by
      simp only [Bool.and_eq_false_iff, Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have h9f : (if _h : (decide (bmp_checked_get_i64_typed m1 4 = 1) || decide (bmp_checked_get_i64_typed m1 4 = 2)) = true
                then
                  let img_size := bmp_checked_get_u32le_typed buf (pos + 34)
                  let clr_used := bmp_checked_get_u32le_typed buf (pos + 46)
                  let rle_end := if _h : img_size > 0 then pos + (bmp_checked_get_i64_typed m1 6 + img_size)
                    else bmp_checked_get_i64_typed m1 9
                  let pal_entries := if _h : clr_used > 0 then clr_used
                    else if _h : bmp_checked_get_i64_typed m1 3 = 8 then 256 else 16
                  decide (bmp_checked_rle_validate_typed buf (pos + bmp_checked_get_i64_typed m1 6) rle_end
                    (bmp_checked_get_i64_typed m1 1) (bmp_checked_get_i64_typed m1 2)
                    (decide (bmp_checked_get_i64_typed m1 4 = 2)) pal_entries < 0)
                else false) = false := by
      split
      · rename_i h12; simp only [Bool.or_eq_true, decide_eq_true_eq] at h12
        dsimp only; rw [hrend_eq, hpal_eq]
        simp only [decide_eq_false_iff_not]; intro hlt; exact hnot9 ⟨h12, hlt⟩
      · rfl
    simp only [hrc_nl, h8f, h9f, Bool.false_eq_true, ↓reduceDIte]
    cases hf : bmp_checked_flag_set_p_typed flags 1
    · by_cases hlt : bmp_checked_get_i64_typed m1 9 < end_
      · simp [hlt]
      · simp [hlt]
    · simp

/-- Universal Theorem 11: RLE8/RLE4 anti-CVE entry guard, missing EOB / truncated 2-byte
    command rejection (`-9`), and exact EOB (`0x00 0x01`) acceptance (`0`). -/
theorem bmp_rle_eob_and_truncation_universal
    (buf : List Int) (start p limit w h pal_entries x y rem : Int) (is_rle4 : Bool) (hrem : rem ≥ 0) :
    ((start < 0 ∨ start > limit ∨ pal_entries ≤ 0) →
      bmp_checked_rle_validate_typed buf start limit w h is_rle4 pal_entries = -9) ∧
    ((rem ≤ 0 ∨ p + 2 > limit) →
      bmp_checked_rle_validate_loop_typed buf p limit w h is_rle4 pal_entries x y rem hrem = -9) ∧
    (rem > 0 → p + 2 ≤ limit →
     bmp_checked_get_u8_typed buf p = 0 →
     bmp_checked_get_u8_typed buf (p + 1) = 1 →
      bmp_checked_rle_validate_loop_typed buf p limit w h is_rle4 pal_entries x y rem hrem = 0) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hbad
    unfold bmp_checked_rle_validate_typed
    have hc : (((decide (start < 0) || decide (start > limit)) || decide (pal_entries ≤ 0))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; rcases hbad with h1 | h2 | h3 <;> omega
    simp only [hc, ↓reduceDIte]
  · intro hbad
    unfold bmp_checked_rle_validate_loop_typed
    rcases hbad with hr | hp
    · simp only [hr, ↓reduceDIte]
    · by_cases hr : rem ≤ 0
      · simp only [hr, ↓reduceDIte]
      · simp only [hr, hp, ↓reduceDIte]
  · intro hr hp hcnt hval
    unfold bmp_checked_rle_validate_loop_typed
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (p + 2 > limit) by omega,
               hcnt, show ¬ ((0 : Int) > 0) by omega, hval, ↓reduceDIte]

/-- Universal Theorem 12: RLE8/RLE4 encoded run (`cnt > 0`) and EOL (`0x00 0x00`) anti-CVE
    step invariants: OOB run (`y >= h ∨ x + cnt > w`), OOB palette index (`hi >= pal_entries` or
    RLE4 `cnt > 1 ∧ lo >= pal_entries`), and OOB EOL (`y >= h`) fail closed with `-9`, while
    in-bounds commands advance the cursor cleanly. -/
theorem bmp_rle_run_and_eol_oob_universal
    (buf : List Int) (p limit w h pal_entries x y rem : Int) (is_rle4 : Bool) (hrem : rem ≥ 0)
    (hremp : rem > 0) (hp : p + 2 ≤ limit) :
    let cnt := bmp_checked_get_u8_typed buf p
    let val := bmp_checked_get_u8_typed buf (p + 1)
    let hi := if is_rle4 = true then Int.fdiv val 16 else val
    let lo := if is_rle4 = true then Int.fmod val 16 else val
    (cnt > 0 → (y ≥ h ∨ x + cnt > w ∨ hi ≥ pal_entries ∨ (is_rle4 = true ∧ cnt > 1 ∧ lo ≥ pal_entries)) →
      bmp_checked_rle_validate_loop_typed buf p limit w h is_rle4 pal_entries x y rem hrem = -9) ∧
    (cnt > 0 → y < h → x + cnt ≤ w → hi < pal_entries → ¬ (is_rle4 = true ∧ cnt > 1 ∧ lo ≥ pal_entries) →
      bmp_checked_rle_validate_loop_typed buf p limit w h is_rle4 pal_entries x y rem hrem =
        bmp_checked_rle_validate_loop_typed buf (p + 2) limit w h is_rle4 pal_entries (x + cnt) y (rem - 1) (by omega)) ∧
    (cnt = 0 → val = 0 → y ≥ h →
      bmp_checked_rle_validate_loop_typed buf p limit w h is_rle4 pal_entries x y rem hrem = -9) ∧
    (cnt = 0 → val = 0 → y < h →
      bmp_checked_rle_validate_loop_typed buf p limit w h is_rle4 pal_entries x y rem hrem =
        bmp_checked_rle_validate_loop_typed buf (p + 2) limit w h is_rle4 pal_entries 0 (y + 1) (rem - 1) (by omega)) := by
  dsimp only
  have hhi_eq : (if _h : is_rle4 = true then Int.fdiv (bmp_checked_get_u8_typed buf (p + 1)) 16
                 else bmp_checked_get_u8_typed buf (p + 1)) =
      (if is_rle4 = true then Int.fdiv (bmp_checked_get_u8_typed buf (p + 1)) 16
       else bmp_checked_get_u8_typed buf (p + 1)) := by cases is_rle4 <;> rfl
  have hlo_eq : (if _h : is_rle4 = true then Int.fmod (bmp_checked_get_u8_typed buf (p + 1)) 16
                 else bmp_checked_get_u8_typed buf (p + 1)) =
      (if is_rle4 = true then Int.fmod (bmp_checked_get_u8_typed buf (p + 1)) 16
       else bmp_checked_get_u8_typed buf (p + 1)) := by cases is_rle4 <;> rfl
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hcnt hoob
    unfold bmp_checked_rle_validate_loop_typed
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (p + 2 > limit) by omega, hcnt, ↓reduceDIte, hhi_eq, hlo_eq]
    have hc : ((((decide (y ≥ h) || decide (x + bmp_checked_get_u8_typed buf p > w)) ||
                 decide ((if is_rle4 = true then Int.fdiv (bmp_checked_get_u8_typed buf (p + 1)) 16
                          else bmp_checked_get_u8_typed buf (p + 1)) ≥ pal_entries)) ||
                ((is_rle4 && decide (bmp_checked_get_u8_typed buf p > 1)) &&
                 decide ((if is_rle4 = true then Int.fmod (bmp_checked_get_u8_typed buf (p + 1)) 16
                          else bmp_checked_get_u8_typed buf (p + 1)) ≥ pal_entries)))) = true := by
      simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
      rcases hoob with h1 | h2 | h3 | ⟨h4a, h4b, h4c⟩
      · exact Or.inl (Or.inl (Or.inl h1))
      · exact Or.inl (Or.inl (Or.inr h2))
      · exact Or.inl (Or.inr h3)
      · exact Or.inr ⟨⟨h4a, h4b⟩, h4c⟩
    simp only [hc, ↓reduceDIte]
  · intro hcnt hy hx hhi hlo
    conv => lhs; rw [bmp_checked_rle_validate_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (p + 2 > limit) by omega, hcnt, ↓reduceDIte, hhi_eq, hlo_eq]
    have hc : ((((decide (y ≥ h) || decide (x + bmp_checked_get_u8_typed buf p > w)) ||
                 decide ((if is_rle4 = true then Int.fdiv (bmp_checked_get_u8_typed buf (p + 1)) 16
                          else bmp_checked_get_u8_typed buf (p + 1)) ≥ pal_entries)) ||
                ((is_rle4 && decide (bmp_checked_get_u8_typed buf p > 1)) &&
                 decide ((if is_rle4 = true then Int.fmod (bmp_checked_get_u8_typed buf (p + 1)) 16
                          else bmp_checked_get_u8_typed buf (p + 1)) ≥ pal_entries)))) = false := by
      simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, decide_eq_false_iff_not]
      refine ⟨⟨⟨by omega, by omega⟩, by omega⟩, ?_⟩
      cases is_rle4
      · exact Or.inl (Or.inl rfl)
      · by_cases hc1 : bmp_checked_get_u8_typed buf p > 1
        · exact Or.inr (fun hge => hlo ⟨rfl, hc1, hge⟩)
        · exact Or.inl (Or.inr hc1)
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
  · intro hcnt hval hy
    unfold bmp_checked_rle_validate_loop_typed
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (p + 2 > limit) by omega,
               hcnt, show ¬ ((0 : Int) > 0) by omega, hval, show ¬ ((0 : Int) = 1) by omega,
               hy, ↓reduceDIte]
  · intro hcnt hval hy
    conv => lhs; rw [bmp_checked_rle_validate_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (p + 2 > limit) by omega,
               hcnt, show ¬ ((0 : Int) > 0) by omega, hval, show ¬ ((0 : Int) = 1) by omega,
               show ¬ (y ≥ h) by omega, ↓reduceDIte]

/-- Universal Theorem 13: RLE8/RLE4 delta escape (`0x00 0x02 dx dy`) anti-CVE step invariants:
    truncated delta (`p + 4 > limit`) or OOB target (`x + dx >= w ∨ y + dy >= h`) fails closed
    with `-9`, while an in-bounds delta advances `(p + 4, x + dx, y + dy, rem - 1)`. -/
theorem bmp_rle_delta_escape_oob_universal
    (buf : List Int) (p limit w h pal_entries x y rem : Int) (is_rle4 : Bool) (hrem : rem ≥ 0)
    (hremp : rem > 0) (hp : p + 2 ≤ limit)
    (hcnt : bmp_checked_get_u8_typed buf p = 0)
    (hval : bmp_checked_get_u8_typed buf (p + 1) = 2) :
    let dx := bmp_checked_get_u8_typed buf (p + 2)
    let dy := bmp_checked_get_u8_typed buf (p + 3)
    ((p + 4 > limit ∨ x + dx ≥ w ∨ y + dy ≥ h) →
      bmp_checked_rle_validate_loop_typed buf p limit w h is_rle4 pal_entries x y rem hrem = -9) ∧
    (p + 4 ≤ limit → x + dx < w → y + dy < h →
      bmp_checked_rle_validate_loop_typed buf p limit w h is_rle4 pal_entries x y rem hrem =
        bmp_checked_rle_validate_loop_typed buf (p + 4) limit w h is_rle4 pal_entries (x + dx) (y + dy) (rem - 1) (by omega)) := by
  dsimp only
  constructor
  · intro hbad
    unfold bmp_checked_rle_validate_loop_typed
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (p + 2 > limit) by omega,
               hcnt, show ¬ ((0 : Int) > 0) by omega, hval,
               show ¬ ((2 : Int) = 1) by omega, show ¬ ((2 : Int) = 0) by omega, ↓reduceDIte]
    by_cases htr : p + 2 + 2 > limit
    · simp only [htr, ↓reduceDIte]
    · have hoob : (decide (x + bmp_checked_get_u8_typed buf (p + 2) ≥ w) ||
                   decide (y + bmp_checked_get_u8_typed buf (p + 2 + 1) ≥ h)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq, show p + 2 + 1 = p + 3 by omega]; omega
      simp only [htr, hoob, ↓reduceDIte]
  · intro h4 hdx hdy
    conv => lhs; rw [bmp_checked_rle_validate_loop_typed]
    have hok : (decide (x + bmp_checked_get_u8_typed buf (p + 2) ≥ w) ||
                decide (y + bmp_checked_get_u8_typed buf (p + 3) ≥ h)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (p + 2 > limit) by omega,
               hcnt, show ¬ ((0 : Int) > 0) by omega, hval,
               show ¬ ((2 : Int) = 1) by omega, show ¬ ((2 : Int) = 0) by omega,
               show p + 2 + 1 = p + 3 by omega, show p + 2 + 2 = p + 4 by omega,
               show ¬ (p + 4 > limit) by omega, hok, Bool.false_eq_true, ↓reduceDIte]

private theorem rle_abs_pal_ok_oob_false
    (buf : List Int) (q i pal rem : Int) (is_rle4 : Bool) (hrem : rem ≥ 0)
    (k : Int) (hk0 : i ≤ k) (hk1 : k < i + rem)
    (hbad : (if is_rle4 = true then
        if Int.fmod k 2 = 0 then Int.fdiv (bmp_checked_get_u8_typed buf (q + Int.fdiv k 2)) 16
        else Int.fmod (bmp_checked_get_u8_typed buf (q + Int.fdiv k 2)) 16
      else bmp_checked_get_u8_typed buf (q + k)) ≥ pal) :
    bmp_checked_rle_abs_pal_ok_p_typed buf q i is_rle4 pal rem hrem = false := by
  induction hn : rem.toNat generalizing i rem with
  | zero => omega
  | succ m ih =>
    unfold bmp_checked_rle_abs_pal_ok_p_typed
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
    by_cases hki : k = i
    · subst hki
      cases is_rle4
      · simp only [Bool.false_eq_true, ↓reduceIte, ↓reduceDIte] at hbad ⊢
        simp only [show ¬ (bmp_checked_get_u8_typed buf (q + k) < pal) by omega, ↓reduceDIte]
      · simp only [↓reduceIte, ↓reduceDIte] at hbad ⊢
        by_cases hmod : Int.fmod k 2 = 0
        · simp only [hmod, ↓reduceIte, ↓reduceDIte] at hbad ⊢
          simp only [show ¬ (Int.fdiv (bmp_checked_get_u8_typed buf (q + Int.fdiv k 2)) 16 < pal) by omega, ↓reduceDIte]
        · simp only [hmod, ↓reduceIte, ↓reduceDIte] at hbad ⊢
          simp only [show ¬ (Int.fmod (bmp_checked_get_u8_typed buf (q + Int.fdiv k 2)) 16 < pal) by omega, ↓reduceDIte]
    · rw [ih (i + 1) (rem - 1) (by omega) (by omega) (by omega) (by omega)]
      simp only [dite_eq_ite, ite_self]

/-- Universal Theorem 14: RLE8/RLE4 absolute mode (`cnt = 0, val >= 3`) anti-CVE step
    invariants: truncated padded literal span (`p + 2 + padded > limit`), OOB horizontal /
    vertical cursor (`y >= h ∨ x + val > w`), or OOB palette index at ANY literal index
    `0 <= k < val` (both RLE8 byte literals and RLE4 even/odd nibbles, proved universally
    by induction on `bmp_checked_rle_abs_pal_ok_p_typed`) fails closed with `-9`,
    while an in-bounds absolute run advances `(p + 2 + padded, x + val, y, rem - 1)`. -/
theorem bmp_rle_absolute_mode_oob_universal
    (buf : List Int) (p limit w h pal_entries x y rem : Int) (is_rle4 : Bool) (hrem : rem ≥ 0)
    (hremp : rem > 0) (hp : p + 2 ≤ limit)
    (hcnt : bmp_checked_get_u8_typed buf p = 0)
    (hval : bmp_checked_get_u8_typed buf (p + 1) ≥ 3) :
    let val := bmp_checked_get_u8_typed buf (p + 1)
    let raw := if is_rle4 = true then Int.fdiv (val + 1) 2 else val
    let padded := raw + Int.fmod raw 2
    let q2 := p + 2 + padded
    ((q2 > limit ∨ y ≥ h ∨ x + val > w ∨
      bmp_checked_rle_abs_pal_ok_p_typed buf (p + 2) 0 is_rle4 pal_entries val (by omega) = false) →
      bmp_checked_rle_validate_loop_typed buf p limit w h is_rle4 pal_entries x y rem hrem = -9) ∧
    (q2 ≤ limit → y < h → x + val ≤ w →
     bmp_checked_rle_abs_pal_ok_p_typed buf (p + 2) 0 is_rle4 pal_entries val (by omega) = true →
      bmp_checked_rle_validate_loop_typed buf p limit w h is_rle4 pal_entries x y rem hrem =
        bmp_checked_rle_validate_loop_typed buf q2 limit w h is_rle4 pal_entries (x + val) y (rem - 1) (by omega)) ∧
    (∀ k : Int, 0 ≤ k → k < val → is_rle4 = false →
      bmp_checked_get_u8_typed buf (p + 2 + k) ≥ pal_entries →
      bmp_checked_rle_abs_pal_ok_p_typed buf (p + 2) 0 false pal_entries val (by omega) = false ∧
      bmp_checked_rle_validate_loop_typed buf p limit w h false pal_entries x y rem hrem = -9) ∧
    (∀ k : Int, 0 ≤ k → k < val → is_rle4 = true →
      (let b := bmp_checked_get_u8_typed buf (p + 2 + Int.fdiv k 2)
       (if Int.fmod k 2 = 0 then Int.fdiv b 16 else Int.fmod b 16) ≥ pal_entries) →
      bmp_checked_rle_abs_pal_ok_p_typed buf (p + 2) 0 true pal_entries val (by omega) = false ∧
      bmp_checked_rle_validate_loop_typed buf p limit w h true pal_entries x y rem hrem = -9) := by
  dsimp only
  have hraw_eq : (if _h : is_rle4 = true then Int.fdiv (bmp_checked_get_u8_typed buf (p + 1) + 1) 2
                  else bmp_checked_get_u8_typed buf (p + 1)) =
      (if is_rle4 = true then Int.fdiv (bmp_checked_get_u8_typed buf (p + 1) + 1) 2
       else bmp_checked_get_u8_typed buf (p + 1)) := by
    cases is_rle4 <;> rfl
  have hval_nonneg : ¬ (bmp_checked_get_u8_typed buf (p + 1) < 0) := by omega
  have hfail :
      (p + 2 + ((if is_rle4 = true then Int.fdiv (bmp_checked_get_u8_typed buf (p + 1) + 1) 2
                 else bmp_checked_get_u8_typed buf (p + 1)) +
                Int.fmod (if is_rle4 = true then Int.fdiv (bmp_checked_get_u8_typed buf (p + 1) + 1) 2
                          else bmp_checked_get_u8_typed buf (p + 1)) 2) > limit ∨
       y ≥ h ∨ x + bmp_checked_get_u8_typed buf (p + 1) > w ∨
       bmp_checked_rle_abs_pal_ok_p_typed buf (p + 2) 0 is_rle4 pal_entries
         (bmp_checked_get_u8_typed buf (p + 1)) (by omega) = false) →
      bmp_checked_rle_validate_loop_typed buf p limit w h is_rle4 pal_entries x y rem hrem = -9 := by
    intro hbad
    unfold bmp_checked_rle_validate_loop_typed
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (p + 2 > limit) by omega,
               hcnt, show ¬ ((0 : Int) > 0) by omega,
               show ¬ (bmp_checked_get_u8_typed buf (p + 1) = 1) by omega,
               show ¬ (bmp_checked_get_u8_typed buf (p + 1) = 0) by omega,
               show ¬ (bmp_checked_get_u8_typed buf (p + 1) = 2) by omega,
               hval_nonneg, ↓reduceDIte, hraw_eq]
    by_cases h1 : p + 2 + ((if is_rle4 = true then Int.fdiv (bmp_checked_get_u8_typed buf (p + 1) + 1) 2
                            else bmp_checked_get_u8_typed buf (p + 1)) +
                           Int.fmod (if is_rle4 = true then Int.fdiv (bmp_checked_get_u8_typed buf (p + 1) + 1) 2
                                     else bmp_checked_get_u8_typed buf (p + 1)) 2) > limit
    · simp only [h1, ↓reduceDIte]
    · by_cases h2 : y ≥ h
      · simp only [h1, h2, ↓reduceDIte]
      · by_cases h3 : x + bmp_checked_get_u8_typed buf (p + 1) > w
        · simp only [h1, h2, h3, ↓reduceDIte]
        · have h4 : bmp_checked_rle_abs_pal_ok_p_typed buf (p + 2) 0 is_rle4 pal_entries
              (bmp_checked_get_u8_typed buf (p + 1)) (by omega) = false := by
            rcases hbad with ha | hb | hc | hd
            · exact False.elim (h1 ha)
            · exact False.elim (h2 hb)
            · exact False.elim (h3 hc)
            · exact hd
          simp only [h1, h2, h3, h4, Bool.not_false, ↓reduceDIte]
  refine ⟨hfail, ?_, ?_, ?_⟩
  · intro hq2 hy hx hpal
    conv => lhs; rw [bmp_checked_rle_validate_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (p + 2 > limit) by omega,
               hcnt, show ¬ ((0 : Int) > 0) by omega,
               show ¬ (bmp_checked_get_u8_typed buf (p + 1) = 1) by omega,
               show ¬ (bmp_checked_get_u8_typed buf (p + 1) = 0) by omega,
               show ¬ (bmp_checked_get_u8_typed buf (p + 1) = 2) by omega,
               hval_nonneg, hraw_eq,
               show ¬ (p + 2 + ((if is_rle4 = true then Int.fdiv (bmp_checked_get_u8_typed buf (p + 1) + 1) 2
                                 else bmp_checked_get_u8_typed buf (p + 1)) +
                                Int.fmod (if is_rle4 = true then Int.fdiv (bmp_checked_get_u8_typed buf (p + 1) + 1) 2
                                          else bmp_checked_get_u8_typed buf (p + 1)) 2) > limit) by omega,
               show ¬ (y ≥ h) by omega, show ¬ (x + bmp_checked_get_u8_typed buf (p + 1) > w) by omega,
               hpal, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  · intro k hk0 hk1 hrle8 hbad
    subst hrle8
    have hpal_f : bmp_checked_rle_abs_pal_ok_p_typed buf (p + 2) 0 false pal_entries
        (bmp_checked_get_u8_typed buf (p + 1)) (by omega) = false :=
      rle_abs_pal_ok_oob_false buf (p + 2) 0 pal_entries (bmp_checked_get_u8_typed buf (p + 1))
        false (by omega) k hk0 (by omega) hbad
    exact ⟨hpal_f, hfail (Or.inr (Or.inr (Or.inr hpal_f)))⟩
  · intro k hk0 hk1 hrle4 hbad
    subst hrle4
    have hpal_f : bmp_checked_rle_abs_pal_ok_p_typed buf (p + 2) 0 true pal_entries
        (bmp_checked_get_u8_typed buf (p + 1)) (by omega) = false :=
      rle_abs_pal_ok_oob_false buf (p + 2) 0 pal_entries (bmp_checked_get_u8_typed buf (p + 1))
        true (by omega) k hk0 (by omega) hbad
    exact ⟨hpal_f, hfail (Or.inr (Or.inr (Or.inr hpal_f)))⟩

private def ValidMetaSlots (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) : Prop :=
  (s0 < 0 → s1 = -1 ∧ s2 = -1 ∧ s3 = -1 ∧ s4 = -1 ∧ s5 = -1 ∧ s6 = -1 ∧ s7 = -1 ∧ s8 = -1 ∧ s9 = -1) ∧
  (s0 ≥ 0 → s0 ≥ 26)

private theorem validMetaSlots_fail (e : Int) (he : e < 0) :
    ValidMetaSlots e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) :=
  ⟨fun _ => ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩, fun h => by omega⟩

private theorem parse_header_fields_canonical
    (buf : List Int) (pos bf_size bf_off bi_size w abs_h top_down planes bpp comp img_size
      clr_used md mp mb : Int)
    (hpos : 0 ≤ pos) (hbf : 26 ≤ bf_size) :
    ∃ s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int,
      ValidMetaSlots s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 ∧
      ∀ mt : List Int,
        bmp_checked_parse_header_fields_typed buf pos bf_size bf_off bi_size w abs_h
          top_down planes bpp comp img_size clr_used md mp mb mt =
        bmp_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 := by
  by_cases h1 : (decide (w > md) || decide (abs_h > md)) = true
  · refine ⟨-4, -1, -1, -1, -1, -1, -1, -1, -1, -1, validMetaSlots_fail (-4) (by omega), fun mt => ?_⟩
    unfold bmp_checked_parse_header_fields_typed; simp only [h1, Bool.false_eq_true, reduceDIte]
    unfold bmp_checked_meta_fail_typed; with_reducible rfl
  · by_cases h2 : bmp_checked_check_format_typed buf pos bf_size bi_size planes bpp comp top_down < 0
    · refine ⟨-5, -1, -1, -1, -1, -1, -1, -1, -1, -1, validMetaSlots_fail (-5) (by omega), fun mt => ?_⟩
      unfold bmp_checked_parse_header_fields_typed; simp only [h1, h2, Bool.false_eq_true, reduceDIte]
      unfold bmp_checked_meta_fail_typed; with_reducible rfl
    · by_cases h3 : bmp_checked_check_palette_and_offset_typed bi_size bpp comp clr_used bf_off bf_size < 0
      · refine ⟨-6, -1, -1, -1, -1, -1, -1, -1, -1, -1, validMetaSlots_fail (-6) (by omega), fun mt => ?_⟩
        unfold bmp_checked_parse_header_fields_typed; simp only [h1, h2, h3, Bool.false_eq_true, reduceDIte]
        unfold bmp_checked_meta_fail_typed; with_reducible rfl
      · by_cases h4 : (decide (bmp_checked_bmp_row_stride_typed w bpp < 4) ||
                       decide (bmp_checked_bmp_decoded_bytes_typed w abs_h < 4)) = true
        · refine ⟨-7, -1, -1, -1, -1, -1, -1, -1, -1, -1, validMetaSlots_fail (-7) (by omega), fun mt => ?_⟩
          unfold bmp_checked_parse_header_fields_typed; dsimp only
          simp only [h1, h2, h3, h4, Bool.false_eq_true, reduceDIte]
          unfold bmp_checked_meta_fail_typed; with_reducible rfl
        · by_cases h5 : (if _h : abs_h > bmp_checked_div_pos_typed bmp_checked_max_fixnum_typed
                            (bmp_checked_bmp_row_stride_typed w bpp) then true
              else if _h : abs_h > bmp_checked_div_pos_typed mp w then true
              else decide (bmp_checked_bmp_decoded_bytes_typed w abs_h > mb)) = true
          · refine ⟨-7, -1, -1, -1, -1, -1, -1, -1, -1, -1, validMetaSlots_fail (-7) (by omega), fun mt => ?_⟩
            unfold bmp_checked_parse_header_fields_typed; dsimp only
            simp only [h1, h2, h3, h4, h5, Bool.false_eq_true, reduceDIte]
            unfold bmp_checked_meta_fail_typed; with_reducible rfl
          · by_cases h6 : (decide (img_size > bf_size - bf_off) ||
                ((decide (comp = 0) || decide (comp = 3)) && decide (img_size > 0)) &&
                decide (img_size < bmp_checked_bmp_row_stride_typed w bpp * abs_h)) = true
            · refine ⟨-10, -1, -1, -1, -1, -1, -1, -1, -1, -1, validMetaSlots_fail (-10) (by omega), fun mt => ?_⟩
              unfold bmp_checked_parse_header_fields_typed; dsimp only
              simp only [h1, h2, h3, h4, h5, h6, Bool.false_eq_true, reduceDIte]
              unfold bmp_checked_meta_fail_typed; with_reducible rfl
            · refine ⟨pos + bf_size, w, abs_h, bpp, comp, top_down, bf_off,
                      bmp_checked_bmp_row_stride_typed w bpp,
                      bmp_checked_bmp_decoded_bytes_typed w abs_h, pos + bf_size,
                      ⟨fun hlt => by omega, fun _ => by omega⟩, fun mt => ?_⟩
              unfold bmp_checked_parse_header_fields_typed; dsimp only
              simp only [h1, h2, h3, h4, h5, h6, Bool.false_eq_true, ↓reduceDIte]

private theorem parse_header_into_canonical
    (buf : List Int) (pos end_ flags md mp mb : Int) :
    ∃ s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int,
      ValidMetaSlots s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 ∧
      ∀ mt : List Int, 10 ≤ aI64VecLenTyped mt →
        bmp_checked_bmp_parse_header_into_typed buf pos end_ flags md mp mb mt =
        bmp_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 := by
  by_cases h1 : (if _h : (!bmp_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
    else if _h : (!bmp_checked_bmp_flags_valid_p_typed flags) = true then true
    else if _h : md < 0 then true
    else if _h : mp < 0 then true
    else decide (mb < 0)) = true
  · refine ⟨-1, -1, -1, -1, -1, -1, -1, -1, -1, -1, validMetaSlots_fail (-1) (by omega), fun mt hm => ?_⟩
    unfold bmp_checked_bmp_parse_header_into_typed
    simp only [show Not (aI64VecLenTyped mt < 10) by omega, h1, Bool.false_eq_true, reduceDIte]
    unfold bmp_checked_meta_fail_typed; with_reducible rfl
  · have hpos_nn : 0 ≤ pos := by
      cases hcb : bmp_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_
      · exfalso; apply h1; simp only [hcb, Bool.not_false, ↓reduceDIte]
      · unfold bmp_checked_check_bounds_typed at hcb
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hcb; omega
    by_cases h2 : (if _h : end_ - pos < 14 then true else !bmp_checked_bmp_has_sig_p_typed buf pos end_) = true
    · refine ⟨-2, -1, -1, -1, -1, -1, -1, -1, -1, -1, validMetaSlots_fail (-2) (by omega), fun mt hm => ?_⟩
      unfold bmp_checked_bmp_parse_header_into_typed
      simp only [show Not (aI64VecLenTyped mt < 10) by omega, h1, h2, Bool.false_eq_true, reduceDIte]
      unfold bmp_checked_meta_fail_typed; with_reducible rfl
    · by_cases h3 : (decide (bmp_checked_get_u32le_typed buf (pos + 2) < 26) ||
                     decide (bmp_checked_get_u32le_typed buf (pos + 2) > end_ - pos)) = true
      · refine ⟨-2, -1, -1, -1, -1, -1, -1, -1, -1, -1, validMetaSlots_fail (-2) (by omega), fun mt hm => ?_⟩
        unfold bmp_checked_bmp_parse_header_into_typed; dsimp only
        simp only [show Not (aI64VecLenTyped mt < 10) by omega, h1, h2, h3, Bool.false_eq_true, reduceDIte]
        unfold bmp_checked_meta_fail_typed; with_reducible rfl
      · have hbf26 : 26 ≤ bmp_checked_get_u32le_typed buf (pos + 2) := by
          simp only [Bool.not_eq_true, Bool.or_eq_false_iff, decide_eq_false_iff_not] at h3; omega
        by_cases h4 : (bmp_checked_flag_set_p_typed flags 2 &&
                       (!decide (bmp_checked_get_u16le_typed buf (pos + 6) = 0) ||
                        !decide (bmp_checked_get_u16le_typed buf (pos + 8) = 0))) = true
        · refine ⟨-3, -1, -1, -1, -1, -1, -1, -1, -1, -1, validMetaSlots_fail (-3) (by omega), fun mt hm => ?_⟩
          unfold bmp_checked_bmp_parse_header_into_typed; dsimp only
          simp only [show Not (aI64VecLenTyped mt < 10) by omega, h1, h2, h3, h4, Bool.false_eq_true, reduceDIte]
          unfold bmp_checked_meta_fail_typed; with_reducible rfl
        · by_cases h5 : (!bmp_checked_bmp_dib_size_valid_p_typed (bmp_checked_get_u32le_typed buf (pos + 14)) ||
                         decide (14 + bmp_checked_get_u32le_typed buf (pos + 14) >
                                 bmp_checked_get_u32le_typed buf (pos + 2))) = true
          · refine ⟨-3, -1, -1, -1, -1, -1, -1, -1, -1, -1, validMetaSlots_fail (-3) (by omega), fun mt hm => ?_⟩
            unfold bmp_checked_bmp_parse_header_into_typed; dsimp only
            simp only [show Not (aI64VecLenTyped mt < 10) by omega, h1, h2, h3, h4, h5, Bool.false_eq_true, reduceDIte]
            unfold bmp_checked_meta_fail_typed; with_reducible rfl
          · by_cases h12 : bmp_checked_get_u32le_typed buf (pos + 14) = 12
            · by_cases hdim12 : (decide (bmp_checked_get_u16le_typed buf (pos + 18) < 1) ||
                                 decide (bmp_checked_get_u16le_typed buf (pos + 20) < 1)) = true
              · refine ⟨-4, -1, -1, -1, -1, -1, -1, -1, -1, -1, validMetaSlots_fail (-4) (by omega), fun mt hm => ?_⟩
                unfold bmp_checked_bmp_parse_header_into_typed bmp_checked_parse_dib_header_typed; dsimp only
                simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, h1, h2, h3, h4, h5, Bool.false_eq_true, ↓reduceDIte]
                simp only [h12, hdim12, Bool.false_eq_true, reduceDIte]
                unfold bmp_checked_meta_fail_typed; with_reducible rfl
              · rcases parse_header_fields_canonical buf pos
                  (bmp_checked_get_u32le_typed buf (pos + 2))
                  (bmp_checked_get_u32le_typed buf (pos + 10)) 12
                  (bmp_checked_get_u16le_typed buf (pos + 18))
                  (bmp_checked_get_u16le_typed buf (pos + 20)) 0
                  (bmp_checked_get_u16le_typed buf (pos + 22))
                  (bmp_checked_get_u16le_typed buf (pos + 24)) 0 0 0 md mp mb hpos_nn hbf26 with
                  ⟨s0, s1, s2, s3, s4, s5, s6, s7, s8, s9, hval, hfn⟩
                refine ⟨s0, s1, s2, s3, s4, s5, s6, s7, s8, s9, hval, fun mt hm => ?_⟩
                unfold bmp_checked_bmp_parse_header_into_typed bmp_checked_parse_dib_header_typed; dsimp only
                simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, h1, h2, h3, h4, h5, Bool.false_eq_true, ↓reduceDIte]
                simp only [h12, hdim12, Bool.false_eq_true, ↓reduceDIte]
                exact hfn mt
            · by_cases hdimw : ((decide (bmp_checked_get_i32le_typed buf (pos + 18) ≤ 0) ||
                                 decide (bmp_checked_get_i32le_typed buf (pos + 22) = 0)) ||
                                decide (bmp_checked_get_i32le_typed buf (pos + 22) = -2147483648)) = true
              · refine ⟨-4, -1, -1, -1, -1, -1, -1, -1, -1, -1, validMetaSlots_fail (-4) (by omega), fun mt hm => ?_⟩
                unfold bmp_checked_bmp_parse_header_into_typed bmp_checked_parse_dib_header_typed; dsimp only
                simp only [show Not (aI64VecLenTyped mt < 10) by omega, h1, h2, h3, h4, h5, h12, hdimw, Bool.false_eq_true, reduceDIte]
                unfold bmp_checked_meta_fail_typed; with_reducible rfl
              · rcases parse_header_fields_canonical buf pos
                  (bmp_checked_get_u32le_typed buf (pos + 2))
                  (bmp_checked_get_u32le_typed buf (pos + 10))
                  (bmp_checked_get_u32le_typed buf (pos + 14))
                  (bmp_checked_get_i32le_typed buf (pos + 18))
                  (if _h : bmp_checked_get_i32le_typed buf (pos + 22) < 0 then
                    0 - bmp_checked_get_i32le_typed buf (pos + 22)
                   else bmp_checked_get_i32le_typed buf (pos + 22))
                  (if _h : bmp_checked_get_i32le_typed buf (pos + 22) < 0 then 1 else 0)
                  (bmp_checked_get_u16le_typed buf (pos + 26))
                  (bmp_checked_get_u16le_typed buf (pos + 28))
                  (bmp_checked_get_u32le_typed buf (pos + 30))
                  (bmp_checked_get_u32le_typed buf (pos + 34))
                  (bmp_checked_get_u32le_typed buf (pos + 46)) md mp mb hpos_nn hbf26 with
                  ⟨s0, s1, s2, s3, s4, s5, s6, s7, s8, s9, hval, hfn⟩
                refine ⟨s0, s1, s2, s3, s4, s5, s6, s7, s8, s9, hval, fun mt hm => ?_⟩
                unfold bmp_checked_bmp_parse_header_into_typed bmp_checked_parse_dib_header_typed; dsimp only
                simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, h1, h2, h3, h4, h5, h12, hdimw, ↓reduceDIte]
                exact hfn mt

/-- Universal Theorem 15: end-to-end `bmp-validate-into` error-clearing and reuse-hygiene
    invariant across ALL inputs and ALL full-size metadata buffers (`len >= 10`):
    length is always preserved, all 10 output slots are independent of stale input contents,
    every error (`rc < 0`) clears slots `1..9` to `-1`, and every non-negative `rc` satisfies
    `rc >= 26` (so `rc >= 0` iff `rc > 0`). -/
theorem bmp_validate_into_error_hygiene_universal
    (buf mt : List Int) (pos end_ flags md mp mb : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    let res := bmp_checked_bmp_validate_into_typed buf pos end_ flags md mp mb mt
    aI64VecLenTyped res = aI64VecLenTyped mt ∧
    (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
      let res2 := bmp_checked_bmp_validate_into_typed buf pos end_ flags md mp mb mt2
      ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped res j = aI64VecRefTyped res2 j) ∧
    (bmp_checked_bmp_meta_rc_typed res < 0 →
      ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1) ∧
    (bmp_checked_bmp_meta_rc_typed res ≥ 0 → bmp_checked_bmp_meta_rc_typed res ≥ 26) := by
  dsimp only
  have hcan :
      ∃ s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int,
        ValidMetaSlots s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 ∧
        ∀ m : List Int, 10 ≤ aI64VecLenTyped m →
          let res := bmp_checked_bmp_validate_into_typed buf pos end_ flags md mp mb m
          aI64VecLenTyped res = aI64VecLenTyped m ∧
          bmp_checked_bmp_meta_rc_typed res = s0 ∧
          (∀ j : Int, 0 ≤ j → j < 10 →
            aI64VecRefTyped res j =
            if j = 0 then s0 else if j = 1 then s1 else if j = 2 then s2 else if j = 3 then s3
            else if j = 4 then s4 else if j = 5 then s5 else if j = 6 then s6 else if j = 7 then s7
            else if j = 8 then s8 else s9) := by
    rcases parse_header_into_canonical buf pos end_ flags md mp mb with
      ⟨s0, s1, s2, s3, s4, s5, s6, s7, s8, s9, hval, hfn⟩
    have hfail_out : ∀ (e : Int), e < 0 → ∀ (m : List Int), 10 ≤ aI64VecLenTyped m →
        let m1 := bmp_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9
        aI64VecLenTyped (bmp_checked_meta_fail_typed m1 e) = aI64VecLenTyped m ∧
        bmp_checked_bmp_meta_rc_typed (bmp_checked_meta_fail_typed m1 e) = e ∧
        (∀ j : Int, 0 ≤ j → j < 10 →
          aI64VecRefTyped (bmp_checked_meta_fail_typed m1 e) j =
          if j = 0 then e else if j = 1 then -1 else if j = 2 then -1 else if j = 3 then -1
          else if j = 4 then -1 else if j = 5 then -1 else if j = 6 then -1 else if j = 7 then -1
          else if j = 8 then -1 else -1) := by
      intro e _ m hm
      have hm1 : 10 ≤ aI64VecLenTyped (bmp_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) := by
        rw [meta_write_len]; exact hm
      refine ⟨by unfold bmp_checked_meta_fail_typed; rw [meta_write_len, meta_write_len],
              meta_fail_rc_typed _ e hm1, fun j hj0 hj10 => ?_⟩
      unfold bmp_checked_meta_fail_typed
      exact meta_write_ref _ hm1 _ _ _ _ _ _ _ _ _ _ j hj0 hj10
    have hget : ∀ (m : List Int), 10 ≤ aI64VecLenTyped m →
        let m1 := bmp_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9
        bmp_checked_get_i64_typed m1 1 = s1 ∧
        bmp_checked_get_i64_typed m1 2 = s2 ∧
        bmp_checked_get_i64_typed m1 3 = s3 ∧
        bmp_checked_get_i64_typed m1 4 = s4 ∧
        bmp_checked_get_i64_typed m1 6 = s6 ∧
        bmp_checked_get_i64_typed m1 7 = s7 ∧
        bmp_checked_get_i64_typed m1 9 = s9 := by
      intro m hm
      refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
      all_goals rw [meta_write_get_i64 m hm _ _ _ _ _ _ _ _ _ _ _ (by omega) (by omega)]; rfl
    by_cases hrc : s0 < 0
    · refine ⟨s0, s1, s2, s3, s4, s5, s6, s7, s8, s9, hval, fun m hm => ?_⟩
      dsimp only; unfold bmp_checked_bmp_validate_into_typed; dsimp only
      rw [hfn m hm, meta_write_rc m hm]
      simp only [hrc, ↓reduceDIte]
      exact ⟨meta_write_len m _ _ _ _ _ _ _ _ _ _, meta_write_rc m hm _ _ _ _ _ _ _ _ _ _,
             fun j hj0 hj10 => meta_write_ref m hm _ _ _ _ _ _ _ _ _ _ j hj0 hj10⟩
    · by_cases h8 : ((decide (s4 = 0) || decide (s4 = 3)) && decide (s9 - pos - s6 < s7 * s2)) = true
      · refine ⟨-8, -1, -1, -1, -1, -1, -1, -1, -1, -1, validMetaSlots_fail (-8) (by omega), fun m hm => ?_⟩
        have ⟨hg1, hg2, hg3, hg4, hg6, hg7, hg9⟩ := hget m hm
        dsimp only; unfold bmp_checked_bmp_validate_into_typed; dsimp only
        rw [hfn m hm, meta_write_rc m hm, hg1, hg2, hg3, hg4, hg6, hg7, hg9]
        simp only [hrc, h8, Bool.false_eq_true, reduceDIte]
        with_reducible exact hfail_out (-8) (by omega) m hm
      · by_cases h9 : (if _h : (decide (s4 = 1) || decide (s4 = 2)) = true then
            let img_size := bmp_checked_get_u32le_typed buf (pos + 34)
            let clr_used := bmp_checked_get_u32le_typed buf (pos + 46)
            let rle_end := if _h : img_size > 0 then pos + (s6 + img_size) else s9
            let pal_entries := if _h : clr_used > 0 then clr_used else if _h : s3 = 8 then 256 else 16
            decide (bmp_checked_rle_validate_typed buf (pos + s6) rle_end s1 s2 (decide (s4 = 2)) pal_entries < 0)
            else false) = true
        · refine ⟨-9, -1, -1, -1, -1, -1, -1, -1, -1, -1, validMetaSlots_fail (-9) (by omega), fun m hm => ?_⟩
          have ⟨hg1, hg2, hg3, hg4, hg6, hg7, hg9⟩ := hget m hm
          dsimp only; unfold bmp_checked_bmp_validate_into_typed; dsimp only
          rw [hfn m hm, meta_write_rc m hm, hg1, hg2, hg3, hg4, hg6, hg7, hg9]
          simp only [hrc, h8, h9, Bool.false_eq_true, reduceDIte]
          with_reducible exact hfail_out (-9) (by omega) m hm
        · by_cases h12 : (!bmp_checked_flag_set_p_typed flags 1 && decide (s9 < end_)) = true
          · refine ⟨-12, -1, -1, -1, -1, -1, -1, -1, -1, -1, validMetaSlots_fail (-12) (by omega), fun m hm => ?_⟩
            have ⟨hg1, hg2, hg3, hg4, hg6, hg7, hg9⟩ := hget m hm
            dsimp only; unfold bmp_checked_bmp_validate_into_typed; dsimp only
            rw [hfn m hm, meta_write_rc m hm, hg1, hg2, hg3, hg4, hg6, hg7, hg9]
            simp only [hrc, h8, h9, h12, Bool.false_eq_true, reduceDIte]
            with_reducible exact hfail_out (-12) (by omega) m hm
          · refine ⟨s0, s1, s2, s3, s4, s5, s6, s7, s8, s9, hval, fun m hm => ?_⟩
            have ⟨hg1, hg2, hg3, hg4, hg6, hg7, hg9⟩ := hget m hm
            dsimp only; unfold bmp_checked_bmp_validate_into_typed; dsimp only
            rw [hfn m hm, meta_write_rc m hm, hg1, hg2, hg3, hg4, hg6, hg7, hg9]
            simp only [hrc, h8, h9, h12, Bool.false_eq_true, reduceDIte]
            with_reducible
              exact And.intro (meta_write_len m _ _ _ _ _ _ _ _ _ _)
                (And.intro (meta_write_rc m hm _ _ _ _ _ _ _ _ _ _)
                  (fun j hj0 hj10 => meta_write_ref m hm _ _ _ _ _ _ _ _ _ _ j hj0 hj10))
  rcases hcan with
    ⟨s0, s1, s2, s3, s4, s5, s6, s7, s8, s9, hval, hfn⟩
  have hm := hfn mt hmt
  refine ⟨hm.1, fun mt2 hm2 j hj0 hj10 => ?_, fun hlt j hj1 hj10 => ?_, fun hge => ?_⟩
  · have hm' := hfn mt2 hm2
    rw [hm.2.2 j hj0 hj10, hm'.2.2 j hj0 hj10]
  · rw [hm.2.1] at hlt
    have ⟨hs1, hs2, hs3, hs4, hs5, hs6, hs7, hs8, hs9⟩ := hval.1 hlt
    rw [hm.2.2 j (by omega) hj10]
    have hcases : j = 1 ∨ j = 2 ∨ j = 3 ∨ j = 4 ∨ j = 5 ∨ j = 6 ∨ j = 7 ∨ j = 8 ∨ j = 9 := by omega
    rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> simp [hs1, hs2, hs3, hs4, hs5, hs6, hs7, hs8, hs9]
  · rw [hm.2.1] at hge ⊢
    exact hval.2 hge

/-- Universal Theorem 16: exact agreement between `bmp-valid?`, `bmp-validate`, and
    `bmp-validate-into` for any full-size `meta` (`len >= 10`), and exact equivalence
    `bmp-valid? = true <-> rc >= 0` (`<-> rc > 0`). -/
theorem bmp_valid_iff_rc_nonneg_universal
    (buf mt : List Int) (pos end_ flags md mp mb : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    let rc_into := bmp_checked_bmp_meta_rc_typed
      (bmp_checked_bmp_validate_into_typed buf pos end_ flags md mp mb mt)
    let rc := bmp_checked_bmp_validate_typed buf pos end_ flags md mp mb
    rc_into = rc ∧
    (bmp_checked_bmp_valid_p_typed buf pos end_ flags md mp mb = true ↔ rc > 0) ∧
    (bmp_checked_bmp_valid_p_typed buf pos end_ flags md mp mb = true ↔ rc ≥ 0) ∧
    (bmp_checked_bmp_valid_p_typed buf pos end_ flags md mp mb = true ↔ rc_into ≥ 0) := by
  dsimp only
  have hnew_len : 10 ≤ aI64VecLenTyped bmp_checked_bmp_meta_new_typed := by decide
  have hinv := bmp_validate_into_error_hygiene_universal buf mt pos end_ flags md mp mb hmt
  have hinv_new := bmp_validate_into_error_hygiene_universal buf bmp_checked_bmp_meta_new_typed
    pos end_ flags md mp mb hnew_len
  have hrc_eq : bmp_checked_bmp_meta_rc_typed
      (bmp_checked_bmp_validate_into_typed buf pos end_ flags md mp mb mt) =
      bmp_checked_bmp_validate_typed buf pos end_ flags md mp mb := by
    unfold bmp_checked_bmp_validate_typed bmp_checked_bmp_meta_rc_typed bmp_checked_get_i64_typed
    rw [hinv.1, hinv_new.1]
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega,
               show ¬ (aI64VecLenTyped bmp_checked_bmp_meta_new_typed < 10) by omega,
               show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               show ((decide ((0 : Int) ≥ 0)) &&
                     (decide ((0 : Int) < aI64VecLenTyped bmp_checked_bmp_meta_new_typed))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               ↓reduceDIte]
    exact hinv.2.1 bmp_checked_bmp_meta_new_typed hnew_len 0 (by omega) (by omega)
  have hgt_iff : bmp_checked_bmp_valid_p_typed buf pos end_ flags md mp mb = true ↔
      bmp_checked_bmp_validate_typed buf pos end_ flags md mp mb > 0 := by
    unfold bmp_checked_bmp_valid_p_typed
    split <;> simp_all
  have hge_iff : bmp_checked_bmp_validate_typed buf pos end_ flags md mp mb > 0 ↔
      bmp_checked_bmp_validate_typed buf pos end_ flags md mp mb ≥ 0 := by
    constructor
    · intro h; omega
    · intro h
      have h26 := hinv_new.2.2.2 h
      omega
  refine ⟨hrc_eq, hgt_iff, hgt_iff.trans hge_iff, ?_⟩
  rw [hrc_eq]; exact hgt_iff.trans hge_iff

/-- Universal Theorem 17: exact specification of `bmp-encode-rgb24-size` (overflow-free u32
    `bfSize` check) and `bmp-encode-rgb24-check` (`-1` on invalid args/src, `-11` on
    undersized `dst`, exact `total >= 58` otherwise). -/
theorem bmp_encode_rgb24_size_and_check_universal
    (w h : Int) (rgb : List Int) (rgb_off dst_len wp : Int) :
    (let stride := Int.fdiv (w * 3 + 3) 4 * 4
     bmp_checked_bmp_encode_rgb24_size_typed w h =
      if w < 1 ∨ w > 2147483647 ∨ h < 1 ∨ h > 2147483647 ∨
         h > bmp_checked_div_pos_typed (4294967295 - 54) stride
      then -1
      else 54 + stride * h) ∧
    (let total := bmp_checked_bmp_encode_rgb24_size_typed w h
     ((total < 0 ∨
       bmp_checked_check_span_typed (aU8VecLenTyped rgb) rgb_off (w * h * 3) = false ∨
       dst_len < 0 ∨ wp < 0 ∨ wp > dst_len) →
       bmp_checked_bmp_encode_rgb24_check_typed w h rgb rgb_off dst_len wp = -1) ∧
     (total ≥ 0 →
      bmp_checked_check_span_typed (aU8VecLenTyped rgb) rgb_off (w * h * 3) = true →
      0 ≤ dst_len → 0 ≤ wp → wp ≤ dst_len →
       bmp_checked_bmp_encode_rgb24_check_typed w h rgb rgb_off dst_len wp =
         if dst_len - wp < total then -11 else total)) := by
  constructor
  · dsimp only
    unfold bmp_checked_bmp_encode_rgb24_size_typed
    by_cases hbad : w < 1 ∨ w > 2147483647 ∨ h < 1 ∨ h > 2147483647
    · have hc : ((((decide (w < 1)) || (decide (w > 2147483647))) || (decide (h < 1))) ||
                 (decide (h > 2147483647))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [hc, ↓reduceDIte, show w < 1 ∨ w > 2147483647 ∨ h < 1 ∨ h > 2147483647 ∨
        h > bmp_checked_div_pos_typed (4294967295 - 54) (Int.fdiv (w * 3 + 3) 4 * 4) by omega,
        ↓reduceIte]
    · have hc : ((((decide (w < 1)) || (decide (w > 2147483647))) || (decide (h < 1))) ||
                 (decide (h > 2147483647))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hc, Bool.false_eq_true, ↓reduceDIte]
      by_cases hovf : h > bmp_checked_div_pos_typed (4294967295 - 54) (Int.fdiv (w * 3 + 3) 4 * 4)
      · simp only [hovf, or_true, ↓reduceDIte, ↓reduceIte]
      · simp only [hovf, or_false, hbad, ↓reduceDIte, ↓reduceIte]
  · dsimp only
    constructor
    · intro hbad
      unfold bmp_checked_bmp_encode_rgb24_check_typed; dsimp only
      by_cases ht : bmp_checked_bmp_encode_rgb24_size_typed w h < 0
      · simp only [ht, ↓reduceDIte]
      · have hcond : ((((!bmp_checked_check_span_typed (aU8VecLenTyped rgb) rgb_off (w * h * 3)) ||
                         (decide (dst_len < 0))) || (decide (wp < 0))) || (decide (wp > dst_len))) = true := by
          simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq]
          rcases hbad with h0 | h1 | h2 | h3 | h4
          · omega
          · exact Or.inl (Or.inl (Or.inl h1))
          · exact Or.inl (Or.inl (Or.inr h2))
          · exact Or.inl (Or.inr h3)
          · exact Or.inr h4
        simp only [ht, hcond, ↓reduceDIte]
    · intro htot hsp hdl hwp hwd
      unfold bmp_checked_bmp_encode_rgb24_check_typed; dsimp only
      have hcond : ((((!bmp_checked_check_span_typed (aU8VecLenTyped rgb) rgb_off (w * h * 3)) ||
                       (decide (dst_len < 0))) || (decide (wp < 0))) || (decide (wp > dst_len))) = false := by
        simp only [hsp, Bool.not_true, Bool.false_or, Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [show ¬ (bmp_checked_bmp_encode_rgb24_size_typed w h < 0) by omega,
                 hcond, Bool.false_eq_true, ↓reduceDIte]
      by_cases hcap : dst_len - wp < bmp_checked_bmp_encode_rgb24_size_typed w h
      · simp only [hcap, ↓reduceDIte, ↓reduceIte]
      · simp only [hcap, ↓reduceDIte, ↓reduceIte]

/-- Universal Theorem 18: `bmp-encode-rgb24-into` leaves `dst` completely untouched on EVERY
    invalid-argument (`-1`) or destination-capacity (`-11`) error, and always preserves
    `aU8VecLenTyped dst`. -/
theorem bmp_encode_rgb24_error_leaves_dst_untouched_universal
    (w h : Int) (rgb : List Int) (rgb_off : Int) (dst : List Int) (wp : Int) :
    (bmp_checked_bmp_encode_rgb24_check_typed w h rgb rgb_off (aU8VecLenTyped dst) wp < 0 →
      bmp_checked_bmp_encode_rgb24_into_typed w h rgb rgb_off dst wp = dst) ∧
    aU8VecLenTyped (bmp_checked_bmp_encode_rgb24_into_typed w h rgb rgb_off dst wp) =
      aU8VecLenTyped dst := by
  constructor
  · intro herr
    unfold bmp_checked_bmp_encode_rgb24_into_typed; dsimp only
    simp only [herr, ↓reduceDIte]
  · unfold bmp_checked_bmp_encode_rgb24_into_typed; dsimp only
    split
    · rfl
    · unfold bmp_checked_write_bmp24_rows_start_typed
      split
      · exact write_bmp24_header_len dst wp w h _ _
      · rw [write_bmp24_rows_len, write_bmp24_header_len]

/-! ## Section 3: Concrete End-to-End Witness Theorems (Theorems 19..22, `Classical.choose` Buffers) -/

private theorem aFxAndInt_255_bounds (v : Int) :
    0 ≤ aFxAndInt v 255 ∧ aFxAndInt v 255 ≤ 255 := by
  unfold aFxAndInt aFxWrap aFxModVal aFxHalf
  have h1 : (Int.emod 255 2305843009213693952).toNat = 255 := by decide
  have hle : (Int.emod v 2305843009213693952).toNat &&& (Int.emod 255 2305843009213693952).toNat ≤ 255 := by
    rw [h1]; exact Nat.and_le_right
  rw [Int.ofNat_eq_natCast]
  have hm : Int.emod (((Int.emod v 2305843009213693952).toNat &&& (Int.emod 255 2305843009213693952).toNat : Nat) : Int)
      2305843009213693952 =
      (((Int.emod v 2305843009213693952).toNat &&& (Int.emod 255 2305843009213693952).toNat : Nat) : Int) :=
    Int.emod_eq_of_lt (by omega) (by omega)
  dsimp only; rw [hm]; split <;> omega

private theorem get_u8_put_u8_same (xs : List Int) (i v : Int)
    (hi0 : 0 ≤ i) (hi1 : i < aU8VecLenTyped xs) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    bmp_checked_get_u8_typed (bmp_checked_put_u8_typed xs i v) i = v := by
  unfold bmp_checked_get_u8_typed bmp_checked_put_u8_typed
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
    bmp_checked_get_u8_typed (bmp_checked_put_u8_typed xs i v) j = bmp_checked_get_u8_typed xs j := by
  unfold bmp_checked_put_u8_typed
  split
  · rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    unfold bmp_checked_get_u8_typed
    rw [u8Len_set]
    split
    · rename_i hj
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hj
      unfold aU8VecRefTyped aU8VecSetTyped
      simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
                 List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]
    · rfl
  · rfl

private theorem get_u8_put_u16le_disjoint (xs : List Int) (p j v : Int)
    (hdisj : j < p ∨ p + 2 ≤ j) :
    bmp_checked_get_u8_typed (bmp_checked_put_u16le_typed xs p v) j =
      bmp_checked_get_u8_typed xs j := by
  unfold bmp_checked_put_u16le_typed
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_u8_put_u32le_disjoint (xs : List Int) (p j v : Int)
    (hdisj : j < p ∨ p + 4 ≤ j) :
    bmp_checked_get_u8_typed (bmp_checked_put_u32le_typed xs p v) j =
      bmp_checked_get_u8_typed xs j := by
  unfold bmp_checked_put_u32le_typed
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_u8_write_zero_pad_lt (dst : List Int) (dp rem j : Int)
    (hrem : rem ≥ 0) (hj : j < dp) :
    bmp_checked_get_u8_typed (bmp_checked_write_zero_pad_typed dst dp rem hrem) j =
      bmp_checked_get_u8_typed dst j := by
  fun_induction bmp_checked_write_zero_pad_typed dst dp rem hrem
  · rfl
  · rename_i ih
    rw [ih (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_u8_write_bgr_row_lt (rgb : List Int) (sp : Int) (dst : List Int)
    (dp rem j : Int) (hrem : rem ≥ 0) (hj : j < dp) :
    bmp_checked_get_u8_typed (bmp_checked_write_bgr_row_typed rgb sp dst dp rem hrem) j =
      bmp_checked_get_u8_typed dst j := by
  fun_induction bmp_checked_write_bgr_row_typed rgb sp dst dp rem hrem
  · rfl
  · rename_i ih
    rw [ih (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_u8_write_bmp24_rows_lt (rgb : List Int) (rgb_off w row_bytes pad : Int)
    (dst : List Int) (dp rem j : Int) (hrem : rem ≥ 0) (hrb : 0 ≤ row_bytes) (hpad : 0 ≤ pad)
    (hj : j < dp) :
    bmp_checked_get_u8_typed
      (bmp_checked_write_bmp24_rows_typed rgb rgb_off w row_bytes pad dst dp rem hrem) j =
      bmp_checked_get_u8_typed dst j := by
  fun_induction bmp_checked_write_bmp24_rows_typed rgb rgb_off w row_bytes pad dst dp rem hrem
  · rfl
  · rename_i ih
    rw [ih (by omega),
        get_u8_write_zero_pad_lt _ _ _ _ _ (by omega),
        get_u8_write_bgr_row_lt _ _ _ _ _ _ _ (by omega)]

private theorem get_u16le_put_u16le_same (xs : List Int) (p v : Int)
    (hp0 : 0 ≤ p) (hp1 : p + 2 ≤ aU8VecLenTyped xs)
    (hbyte : aFxAndInt v 255 + aFxAndInt (aFxShrInt v 8) 255 * 256 = v) :
    bmp_checked_get_u16le_typed (bmp_checked_put_u16le_typed xs p v) p = v := by
  unfold bmp_checked_get_u16le_typed bmp_checked_put_u16le_typed
  have hb0 := aFxAndInt_255_bounds v
  have hb1 := aFxAndInt_255_bounds (aFxShrInt v 8)
  rw [get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_same _ _ _ (by omega) (by omega) hb0.1 hb0.2,
      get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len]; omega) hb1.1 hb1.2]
  exact hbyte

private theorem get_u32le_put_u32le_same (xs : List Int) (p v : Int)
    (hp0 : 0 ≤ p) (hp1 : p + 4 ≤ aU8VecLenTyped xs)
    (hbyte : aFxAndInt v 255 + aFxAndInt (aFxShrInt v 8) 255 * 256 +
      (aFxAndInt (aFxShrInt v 16) 255 * 65536 + aFxAndInt (aFxShrInt v 24) 255 * 16777216) = v) :
    bmp_checked_get_u32le_typed (bmp_checked_put_u32le_typed xs p v) p = v := by
  unfold bmp_checked_get_u32le_typed bmp_checked_put_u32le_typed
  have hb0 := aFxAndInt_255_bounds v
  have hb1 := aFxAndInt_255_bounds (aFxShrInt v 8)
  have hb2 := aFxAndInt_255_bounds (aFxShrInt v 16)
  have hb3 := aFxAndInt_255_bounds (aFxShrInt v 24)
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_same _ _ _ (by omega) (by omega) hb0.1 hb0.2,
      get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len]; omega) hb1.1 hb1.2,
      get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len]; omega) hb2.1 hb2.2,
      get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len, put_u8_len]; omega) hb3.1 hb3.2]
  exact hbyte

private theorem get_u16le_put_u16le_disjoint (xs : List Int) (p q v : Int) (h : q + 2 ≤ p ∨ p + 2 ≤ q) :
    bmp_checked_get_u16le_typed (bmp_checked_put_u16le_typed xs p v) q = bmp_checked_get_u16le_typed xs q := by
  unfold bmp_checked_get_u16le_typed
  rw [get_u8_put_u16le_disjoint _ _ _ _ (by omega), get_u8_put_u16le_disjoint _ _ _ _ (by omega)]

private theorem get_u16le_put_u32le_disjoint (xs : List Int) (p q v : Int) (h : q + 2 ≤ p ∨ p + 4 ≤ q) :
    bmp_checked_get_u16le_typed (bmp_checked_put_u32le_typed xs p v) q = bmp_checked_get_u16le_typed xs q := by
  unfold bmp_checked_get_u16le_typed
  rw [get_u8_put_u32le_disjoint _ _ _ _ (by omega), get_u8_put_u32le_disjoint _ _ _ _ (by omega)]

private theorem get_u32le_put_u16le_disjoint (xs : List Int) (p q v : Int) (h : q + 4 ≤ p ∨ p + 2 ≤ q) :
    bmp_checked_get_u32le_typed (bmp_checked_put_u16le_typed xs p v) q = bmp_checked_get_u32le_typed xs q := by
  unfold bmp_checked_get_u32le_typed
  rw [get_u8_put_u16le_disjoint _ _ _ _ (by omega), get_u8_put_u16le_disjoint _ _ _ _ (by omega),
      get_u8_put_u16le_disjoint _ _ _ _ (by omega), get_u8_put_u16le_disjoint _ _ _ _ (by omega)]

private theorem get_u32le_put_u32le_disjoint (xs : List Int) (p q v : Int) (h : q + 4 ≤ p ∨ p + 4 ≤ q) :
    bmp_checked_get_u32le_typed (bmp_checked_put_u32le_typed xs p v) q = bmp_checked_get_u32le_typed xs q := by
  unfold bmp_checked_get_u32le_typed
  rw [get_u8_put_u32le_disjoint _ _ _ _ (by omega), get_u8_put_u32le_disjoint _ _ _ _ (by omega),
      get_u8_put_u32le_disjoint _ _ _ _ (by omega), get_u8_put_u32le_disjoint _ _ _ _ (by omega)]

private theorem get_u16le_write_bmp24_rows_lt (rgb : List Int) (rgb_off w row_bytes pad : Int)
    (dst : List Int) (dp rem q : Int) (hrem : rem ≥ 0) (hrb : 0 ≤ row_bytes) (hpad : 0 ≤ pad)
    (hq : q + 2 ≤ dp) :
    bmp_checked_get_u16le_typed
      (bmp_checked_write_bmp24_rows_typed rgb rgb_off w row_bytes pad dst dp rem hrem) q =
      bmp_checked_get_u16le_typed dst q := by
  unfold bmp_checked_get_u16le_typed
  rw [get_u8_write_bmp24_rows_lt _ _ _ _ _ _ _ _ _ hrem hrb hpad (by omega),
      get_u8_write_bmp24_rows_lt _ _ _ _ _ _ _ _ _ hrem hrb hpad (by omega)]

private theorem get_u32le_write_bmp24_rows_lt (rgb : List Int) (rgb_off w row_bytes pad : Int)
    (dst : List Int) (dp rem q : Int) (hrem : rem ≥ 0) (hrb : 0 ≤ row_bytes) (hpad : 0 ≤ pad)
    (hq : q + 4 ≤ dp) :
    bmp_checked_get_u32le_typed
      (bmp_checked_write_bmp24_rows_typed rgb rgb_off w row_bytes pad dst dp rem hrem) q =
      bmp_checked_get_u32le_typed dst q := by
  unfold bmp_checked_get_u32le_typed
  rw [get_u8_write_bmp24_rows_lt _ _ _ _ _ _ _ _ _ hrem hrb hpad (by omega),
      get_u8_write_bmp24_rows_lt _ _ _ _ _ _ _ _ _ hrem hrb hpad (by omega),
      get_u8_write_bmp24_rows_lt _ _ _ _ _ _ _ _ _ hrem hrb hpad (by omega),
      get_u8_write_bmp24_rows_lt _ _ _ _ _ _ _ _ _ hrem hrb hpad (by omega)]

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
    bmp_checked_get_u8_typed (sparseBuf n f) j = f j.toNat := by
  unfold bmp_checked_get_u8_typed sparseBuf aU8VecLenTyped aU8VecRefTyped aU8Wrap
  have hspec := Classical.choose_spec (sparseBuf_exists n f)
  rw [hspec.1]
  have hlt : j.toNat < n := by omega
  simp only [show ((decide (j ≥ 0)) && (decide (j < Int.ofNat n))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq, Int.ofNat_eq_natCast]; omega,
             ↓reduceDIte, show ¬ (j < 0) by omega, ↓reduceIte,
             hspec.2 j.toNat hlt, Option.getD_some]
  omega

private theorem sparseBuf_get_u16le (n : Nat) (f : Nat → Int) (p : Nat)
    (hp : p + 2 ≤ n)
    (hf0 : 0 ≤ f p ∧ f p < 256) (hf1 : 0 ≤ f (p + 1) ∧ f (p + 1) < 256) :
    bmp_checked_get_u16le_typed (sparseBuf n f) (p : Int) = f p + f (p + 1) * 256 := by
  unfold bmp_checked_get_u16le_typed
  have hp1 : (p : Int) + 1 = ((p + 1 : Nat) : Int) := by omega
  rw [hp1,
      sparseBuf_get n f (p : Int) (by omega) (by omega) (by simpa using hf0.1) (by simpa using hf0.2),
      sparseBuf_get n f ((p + 1 : Nat) : Int) (by omega) (by omega) (by simpa using hf1.1) (by simpa using hf1.2)]
  simp

private theorem sparseBuf_get_u32le (n : Nat) (f : Nat → Int) (p : Nat)
    (hp : p + 4 ≤ n)
    (hf0 : 0 ≤ f p ∧ f p < 256) (hf1 : 0 ≤ f (p + 1) ∧ f (p + 1) < 256)
    (hf2 : 0 ≤ f (p + 2) ∧ f (p + 2) < 256) (hf3 : 0 ≤ f (p + 3) ∧ f (p + 3) < 256) :
    bmp_checked_get_u32le_typed (sparseBuf n f) (p : Int) =
      (f p + f (p + 1) * 256) + (f (p + 2) * 65536 + f (p + 3) * 16777216) := by
  unfold bmp_checked_get_u32le_typed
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

private theorem dirtyMeta_exists :
    ∃ l : List Int, l.length = 10 ∧ ∀ j : Nat, j < 10 → l[j]? = some 170 :=
  sparseBuf_exists 10 (fun _ => 170)

private noncomputable def dirtyMeta : List Int :=
  Classical.choose dirtyMeta_exists

private theorem dirtyMeta_len : aI64VecLenTyped dirtyMeta = 10 := by
  unfold aI64VecLenTyped dirtyMeta
  rw [(Classical.choose_spec dirtyMeta_exists).1]; rfl

private noncomputable def witnessSrcRgb24 : List Int :=
  sparseBuf 6 (fun i => match i with | 0 => 10 | 1 => 20 | 2 => 30 | 3 => 40 | 4 => 50 | _ => 60)

private noncomputable def witnessDst62 : List Int :=
  sparseBuf 62 (fun _ => 170)

/-- Witness Theorem 19: canonical `bmp-encode-rgb24-into` (`w = 2, h = 1`, `stride = 8`,
    `total = 62 B`) round-trips through `bmp-validate-into` over a `0xAA`-dirtied `meta` with
    `rc = 62`, exact 10-slot metadata `[62, 2, 1, 24, 0, 0, 54, 8, 8, 62]`, and `bmp-valid? = true`. -/
theorem witness_encode_rgb24_roundtrip :
    let enc := bmp_checked_bmp_encode_rgb24_into_typed 2 1 witnessSrcRgb24 0 witnessDst62 0
    let res := bmp_checked_bmp_validate_into_typed enc 0 62 0 1024 1048576 4194304 dirtyMeta
    bmp_checked_bmp_encode_rgb24_check_typed 2 1 witnessSrcRgb24 0 (aU8VecLenTyped witnessDst62) 0 = 62 ∧
    aU8VecLenTyped enc = 62 ∧
    bmp_checked_bmp_meta_rc_typed res = 62 ∧
    aI64VecRefTyped res 0 = 62 ∧
    aI64VecRefTyped res 1 = 2 ∧
    aI64VecRefTyped res 2 = 1 ∧
    aI64VecRefTyped res 3 = 24 ∧
    aI64VecRefTyped res 4 = 0 ∧
    aI64VecRefTyped res 5 = 0 ∧
    aI64VecRefTyped res 6 = 54 ∧
    aI64VecRefTyped res 7 = 8 ∧
    aI64VecRefTyped res 8 = 8 ∧
    aI64VecRefTyped res 9 = 62 ∧
    bmp_checked_bmp_valid_p_typed enc 0 62 0 1024 1048576 4194304 = true := by
  dsimp only
  have hsrc_len : aU8VecLenTyped witnessSrcRgb24 = 6 := sparseBuf_len 6 _
  have hdst_len : aU8VecLenTyped witnessDst62 = 62 := sparseBuf_len 62 _
  have hchk : bmp_checked_bmp_encode_rgb24_check_typed 2 1 witnessSrcRgb24 0
      (aU8VecLenTyped witnessDst62) 0 = 62 := by
    unfold bmp_checked_bmp_encode_rgb24_check_typed; rw [hsrc_len, hdst_len]; decide
  let enc := bmp_checked_bmp_encode_rgb24_into_typed 2 1 witnessSrcRgb24 0 witnessDst62 0
  have henc_eq : enc =
      bmp_checked_write_bmp24_rows_typed witnessSrcRgb24 0 2 6 2
        (bmp_checked_write_bmp24_header_typed witnessDst62 0 2 1 8 62) 54 1 (by omega) := by
    show bmp_checked_bmp_encode_rgb24_into_typed 2 1 witnessSrcRgb24 0 witnessDst62 0 = _
    unfold bmp_checked_bmp_encode_rgb24_into_typed
    simp only [hchk, show ¬ ((62 : Int) < 0) by omega, ↓reduceDIte]
    rfl
  have henc_len : aU8VecLenTyped enc = 62 := by
    rw [henc_eq, write_bmp24_rows_len, write_bmp24_header_len, hdst_len]
  have hb0 : bmp_checked_get_u8_typed enc 0 = 66 := by
    rw [henc_eq, get_u8_write_bmp24_rows_lt _ _ _ _ _ _ _ _ _ _ (by omega) (by omega) (by omega)]
    unfold bmp_checked_write_bmp24_header_typed; dsimp only
    repeat (first | rw [get_u8_put_u32le_disjoint _ _ _ _ (by omega)]
                  | rw [get_u8_put_u16le_disjoint _ _ _ _ (by omega)])
    rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same _ _ _ (by omega) (by rw [hdst_len]; omega) (by omega) (by omega)
  have hb1 : bmp_checked_get_u8_typed enc 1 = 77 := by
    rw [henc_eq, get_u8_write_bmp24_rows_lt _ _ _ _ _ _ _ _ _ _ (by omega) (by omega) (by omega)]
    unfold bmp_checked_write_bmp24_header_typed; dsimp only
    repeat (first | rw [get_u8_put_u32le_disjoint _ _ _ _ (by omega)]
                  | rw [get_u8_put_u16le_disjoint _ _ _ _ (by omega)])
    exact get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len, hdst_len]; omega) (by omega) (by omega)
  have h2 : bmp_checked_get_u32le_typed enc 2 = 62 := by
    rw [henc_eq, get_u32le_write_bmp24_rows_lt _ _ _ _ _ _ _ _ _ _ (by omega) (by omega) (by omega)]
    unfold bmp_checked_write_bmp24_header_typed; dsimp only
    repeat (first | rw [get_u32le_put_u32le_disjoint _ _ _ _ (by omega)]
                  | rw [get_u32le_put_u16le_disjoint _ _ _ _ (by omega)])
    exact get_u32le_put_u32le_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len, hdst_len]; omega) (by decide)
  have h10 : bmp_checked_get_u32le_typed enc 10 = 54 := by
    rw [henc_eq, get_u32le_write_bmp24_rows_lt _ _ _ _ _ _ _ _ _ _ (by omega) (by omega) (by omega)]
    unfold bmp_checked_write_bmp24_header_typed; dsimp only
    repeat (first | rw [get_u32le_put_u32le_disjoint _ _ _ _ (by omega)]
                  | rw [get_u32le_put_u16le_disjoint _ _ _ _ (by omega)])
    exact get_u32le_put_u32le_same _ _ _ (by omega) (by (repeat (first | rw [put_u32le_len] | rw [put_u8_len])); rw [hdst_len]; omega) (by decide)
  have h14 : bmp_checked_get_u32le_typed enc 14 = 40 := by
    rw [henc_eq, get_u32le_write_bmp24_rows_lt _ _ _ _ _ _ _ _ _ _ (by omega) (by omega) (by omega)]
    unfold bmp_checked_write_bmp24_header_typed; dsimp only
    repeat (first | rw [get_u32le_put_u32le_disjoint _ _ _ _ (by omega)]
                  | rw [get_u32le_put_u16le_disjoint _ _ _ _ (by omega)])
    exact get_u32le_put_u32le_same _ _ _ (by omega) (by (repeat (first | rw [put_u32le_len] | rw [put_u8_len])); rw [hdst_len]; omega) (by decide)
  have h18 : bmp_checked_get_u32le_typed enc 18 = 2 := by
    rw [henc_eq, get_u32le_write_bmp24_rows_lt _ _ _ _ _ _ _ _ _ _ (by omega) (by omega) (by omega)]
    unfold bmp_checked_write_bmp24_header_typed; dsimp only
    repeat (first | rw [get_u32le_put_u32le_disjoint _ _ _ _ (by omega)]
                  | rw [get_u32le_put_u16le_disjoint _ _ _ _ (by omega)])
    exact get_u32le_put_u32le_same _ _ _ (by omega) (by (repeat (first | rw [put_u32le_len] | rw [put_u8_len])); rw [hdst_len]; omega) (by decide)
  have h22 : bmp_checked_get_u32le_typed enc 22 = 1 := by
    rw [henc_eq, get_u32le_write_bmp24_rows_lt _ _ _ _ _ _ _ _ _ _ (by omega) (by omega) (by omega)]
    unfold bmp_checked_write_bmp24_header_typed; dsimp only
    repeat (first | rw [get_u32le_put_u32le_disjoint _ _ _ _ (by omega)]
                  | rw [get_u32le_put_u16le_disjoint _ _ _ _ (by omega)])
    exact get_u32le_put_u32le_same _ _ _ (by omega) (by (repeat (first | rw [put_u32le_len] | rw [put_u8_len])); rw [hdst_len]; omega) (by decide)
  have h26 : bmp_checked_get_u16le_typed enc 26 = 1 := by
    rw [henc_eq, get_u16le_write_bmp24_rows_lt _ _ _ _ _ _ _ _ _ _ (by omega) (by omega) (by omega)]
    unfold bmp_checked_write_bmp24_header_typed; dsimp only
    repeat (first | rw [get_u16le_put_u32le_disjoint _ _ _ _ (by omega)]
                  | rw [get_u16le_put_u16le_disjoint _ _ _ _ (by omega)])
    exact get_u16le_put_u16le_same _ _ _ (by omega) (by (repeat (first | rw [put_u32le_len] | rw [put_u8_len])); rw [hdst_len]; omega) (by decide)
  have h28 : bmp_checked_get_u16le_typed enc 28 = 24 := by
    rw [henc_eq, get_u16le_write_bmp24_rows_lt _ _ _ _ _ _ _ _ _ _ (by omega) (by omega) (by omega)]
    unfold bmp_checked_write_bmp24_header_typed; dsimp only
    repeat (first | rw [get_u16le_put_u32le_disjoint _ _ _ _ (by omega)]
                  | rw [get_u16le_put_u16le_disjoint _ _ _ _ (by omega)])
    exact get_u16le_put_u16le_same _ _ _ (by omega) (by (repeat (first | rw [put_u32le_len] | rw [put_u16le_len] | rw [put_u8_len])); rw [hdst_len]; omega) (by decide)
  have h30 : bmp_checked_get_u32le_typed enc 30 = 0 := by
    rw [henc_eq, get_u32le_write_bmp24_rows_lt _ _ _ _ _ _ _ _ _ _ (by omega) (by omega) (by omega)]
    unfold bmp_checked_write_bmp24_header_typed; dsimp only
    repeat (first | rw [get_u32le_put_u32le_disjoint _ _ _ _ (by omega)]
                  | rw [get_u32le_put_u16le_disjoint _ _ _ _ (by omega)])
    exact get_u32le_put_u32le_same _ _ _ (by omega) (by (repeat (first | rw [put_u32le_len] | rw [put_u16le_len] | rw [put_u8_len])); rw [hdst_len]; omega) (by decide)
  have h34 : bmp_checked_get_u32le_typed enc 34 = 8 := by
    rw [henc_eq, get_u32le_write_bmp24_rows_lt _ _ _ _ _ _ _ _ _ _ (by omega) (by omega) (by omega)]
    unfold bmp_checked_write_bmp24_header_typed; dsimp only
    repeat (first | rw [get_u32le_put_u32le_disjoint _ _ _ _ (by omega)]
                  | rw [get_u32le_put_u16le_disjoint _ _ _ _ (by omega)])
    exact get_u32le_put_u32le_same _ _ _ (by omega) (by (repeat (first | rw [put_u32le_len] | rw [put_u16le_len] | rw [put_u8_len])); rw [hdst_len]; omega) (by decide)
  have h46 : bmp_checked_get_u32le_typed enc 46 = 0 := by
    rw [henc_eq, get_u32le_write_bmp24_rows_lt _ _ _ _ _ _ _ _ _ _ (by omega) (by omega) (by omega)]
    unfold bmp_checked_write_bmp24_header_typed; dsimp only
    repeat (first | rw [get_u32le_put_u32le_disjoint _ _ _ _ (by omega)]
                  | rw [get_u32le_put_u16le_disjoint _ _ _ _ (by omega)])
    exact get_u32le_put_u32le_same _ _ _ (by omega) (by (repeat (first | rw [put_u32le_len] | rw [put_u16le_len] | rw [put_u8_len])); rw [hdst_len]; omega) (by decide)
  have hi18 : bmp_checked_get_i32le_typed enc 18 = 2 := by
    unfold bmp_checked_get_i32le_typed; rw [h18]; decide
  have hi22 : bmp_checked_get_i32le_typed enc 22 = 1 := by
    unfold bmp_checked_get_i32le_typed; rw [h22]; decide
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hhdr : bmp_checked_bmp_parse_header_into_typed enc 0 62 0 1024 1048576 4194304 dirtyMeta =
      bmp_checked_meta_write_typed dirtyMeta 62 2 1 24 0 0 54 8 8 62 := by
    unfold bmp_checked_bmp_parse_header_into_typed bmp_checked_parse_dib_header_typed
      bmp_checked_parse_header_fields_typed bmp_checked_check_format_typed
      bmp_checked_check_palette_and_offset_typed bmp_checked_bmp_has_sig_p_typed
    simp only [dirtyMeta_len, henc_len, hb0, show (0 + 1 : Int) = 1 by omega, hb1,
               show (0 + 2 : Int) = 2 by omega, h2, show (0 + 10 : Int) = 10 by omega, h10,
               show (0 + 14 : Int) = 14 by omega, h14, show (0 + 18 : Int) = 18 by omega, hi18,
               show (0 + 22 : Int) = 22 by omega, hi22, show (0 + 26 : Int) = 26 by omega, h26,
               show (0 + 28 : Int) = 28 by omega, h28, show (0 + 30 : Int) = 30 by omega, h30,
               show (0 + 34 : Int) = 34 by omega, h34, show (0 + 46 : Int) = 46 by omega, h46]
    simp only [show ¬ ((10 : Int) < 10) by omega,
               show bmp_checked_check_bounds_typed 62 0 62 = true by decide,
               show bmp_checked_bmp_flags_valid_p_typed 0 = true by decide,
               show bmp_checked_flag_set_p_typed 0 2 = false by decide,
               show bmp_checked_bmp_dib_size_valid_p_typed 40 = true by decide,
               show bmp_checked_bpp_valid_p_typed 40 24 = true by decide,
               show bmp_checked_max_palette_entries_typed 24 = 0 by decide,
               show bmp_checked_bmp_row_stride_typed 2 24 = 8 by decide,
               show bmp_checked_bmp_decoded_bytes_typed 2 1 = 8 by decide,
               show bmp_checked_div_pos_typed bmp_checked_max_fixnum_typed 8 = 144115188075855871 by decide,
               show bmp_checked_div_pos_typed 1048576 2 = 524288 by decide]
    simp
  have hres : bmp_checked_bmp_validate_into_typed enc 0 62 0 1024 1048576 4194304 dirtyMeta =
      bmp_checked_meta_write_typed dirtyMeta 62 2 1 24 0 0 54 8 8 62 := by
    unfold bmp_checked_bmp_validate_into_typed; dsimp only
    rw [hhdr, meta_write_rc dirtyMeta hge10,
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 1 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 2 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 4 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 6 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 7 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 9 (by omega) (by omega)]
    simp
  have hrc : bmp_checked_bmp_meta_rc_typed
      (bmp_checked_bmp_validate_into_typed enc 0 62 0 1024 1048576 4194304 dirtyMeta) = 62 := by
    rw [hres]; exact meta_write_rc dirtyMeta hge10 62 2 1 24 0 0 54 8 8 62
  have hvalid : bmp_checked_bmp_valid_p_typed enc 0 62 0 1024 1048576 4194304 = true :=
    (bmp_valid_iff_rc_nonneg_universal enc dirtyMeta 0 62 0 1024 1048576 4194304 hge10).2.2.2.mpr
      (by rw [hrc]; omega)
  refine ⟨hchk, henc_len, hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hvalid⟩
  all_goals
    rw [hres, meta_write_ref dirtyMeta hge10 62 2 1 24 0 0 54 8 8 62 _ (by omega) (by omega)]
    rfl

private def bmp32V4Byte (i : Nat) : Int :=
  match i with
  | 0 => 66  | 1 => 77                          -- "BM"
  | 2 => 126 | 3 => 0   | 4 => 0   | 5 => 0     -- bfSize = 126
  | 10 => 122 | 11 => 0 | 12 => 0  | 13 => 0    -- bfOffBits = 122 (14 + 108)
  | 14 => 108 | 15 => 0 | 16 => 0  | 17 => 0    -- biSize = 108 (BITMAPV4HEADER)
  | 18 => 1  | 19 => 0  | 20 => 0  | 21 => 0    -- w = 1
  | 22 => 1  | 23 => 0  | 24 => 0  | 25 => 0    -- h = 1
  | 26 => 1  | 27 => 0                          -- planes = 1
  | 28 => 32 | 29 => 0                          -- bpp = 32
  | 30 => 3  | 31 => 0  | 32 => 0  | 33 => 0    -- comp = 3 (BI_BITFIELDS)
  | 34 => 4  | 35 => 0  | 36 => 0  | 37 => 0    -- biSizeImage = 4
  | 54 => 0  | 55 => 0  | 56 => 255 | 57 => 0   -- rm = 0x00FF0000
  | 58 => 0  | 59 => 255 | 60 => 0 | 61 => 0    -- gm = 0x0000FF00
  | 62 => 255 | 63 => 0 | 64 => 0  | 65 => 0    -- bm = 0x000000FF
  | _ => 0

private noncomputable def witnessBmp32V4Buf : List Int :=
  sparseBuf 126 bmp32V4Byte

/-- Witness Theorem 20: valid 32-bit V4 BMP (`biSize = 108`, `BI_BITFIELDS = 3`, disjoint
    RGB masks `0x00FF0000`/`0x0000FF00`/`0x000000FF`, `bfOffBits = 122`, `bfSize = 126`) is
    accepted under `FLAG-STRICT-RESERVED` (`flags = 2`) with `rc = 126`, exact 10-slot
    metadata `[126, 1, 1, 32, 3, 0, 122, 4, 4, 126]`, and `bmp-valid? = true`. -/
theorem witness_bmp32_v4_bitfields_accepted :
    let res := bmp_checked_bmp_validate_into_typed witnessBmp32V4Buf 0 126 2 1024 1048576 4194304 dirtyMeta
    bmp_checked_bmp_meta_rc_typed res = 126 ∧
    aI64VecRefTyped res 0 = 126 ∧
    aI64VecRefTyped res 1 = 1 ∧
    aI64VecRefTyped res 2 = 1 ∧
    aI64VecRefTyped res 3 = 32 ∧
    aI64VecRefTyped res 4 = 3 ∧
    aI64VecRefTyped res 5 = 0 ∧
    aI64VecRefTyped res 6 = 122 ∧
    aI64VecRefTyped res 7 = 4 ∧
    aI64VecRefTyped res 8 = 4 ∧
    aI64VecRefTyped res 9 = 126 ∧
    bmp_checked_bmp_valid_p_typed witnessBmp32V4Buf 0 126 2 1024 1048576 4194304 = true := by
  dsimp only
  have hlen : aU8VecLenTyped witnessBmp32V4Buf = 126 := sparseBuf_len 126 bmp32V4Byte
  have hb0 : bmp_checked_get_u8_typed witnessBmp32V4Buf 0 = 66 :=
    sparseBuf_get 126 bmp32V4Byte 0 (by omega) (by omega) (by decide) (by decide)
  have hb1 : bmp_checked_get_u8_typed witnessBmp32V4Buf 1 = 77 :=
    sparseBuf_get 126 bmp32V4Byte 1 (by omega) (by omega) (by decide) (by decide)
  have h2 : bmp_checked_get_u32le_typed witnessBmp32V4Buf 2 = 126 :=
    sparseBuf_get_u32le 126 bmp32V4Byte 2 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h6 : bmp_checked_get_u16le_typed witnessBmp32V4Buf 6 = 0 :=
    sparseBuf_get_u16le 126 bmp32V4Byte 6 (by omega) (by decide) (by decide)
  have h8 : bmp_checked_get_u16le_typed witnessBmp32V4Buf 8 = 0 :=
    sparseBuf_get_u16le 126 bmp32V4Byte 8 (by omega) (by decide) (by decide)
  have h10 : bmp_checked_get_u32le_typed witnessBmp32V4Buf 10 = 122 :=
    sparseBuf_get_u32le 126 bmp32V4Byte 10 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h14 : bmp_checked_get_u32le_typed witnessBmp32V4Buf 14 = 108 :=
    sparseBuf_get_u32le 126 bmp32V4Byte 14 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h18 : bmp_checked_get_u32le_typed witnessBmp32V4Buf 18 = 1 :=
    sparseBuf_get_u32le 126 bmp32V4Byte 18 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h22 : bmp_checked_get_u32le_typed witnessBmp32V4Buf 22 = 1 :=
    sparseBuf_get_u32le 126 bmp32V4Byte 22 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h26 : bmp_checked_get_u16le_typed witnessBmp32V4Buf 26 = 1 :=
    sparseBuf_get_u16le 126 bmp32V4Byte 26 (by omega) (by decide) (by decide)
  have h28 : bmp_checked_get_u16le_typed witnessBmp32V4Buf 28 = 32 :=
    sparseBuf_get_u16le 126 bmp32V4Byte 28 (by omega) (by decide) (by decide)
  have h30 : bmp_checked_get_u32le_typed witnessBmp32V4Buf 30 = 3 :=
    sparseBuf_get_u32le 126 bmp32V4Byte 30 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h34 : bmp_checked_get_u32le_typed witnessBmp32V4Buf 34 = 4 :=
    sparseBuf_get_u32le 126 bmp32V4Byte 34 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h46 : bmp_checked_get_u32le_typed witnessBmp32V4Buf 46 = 0 :=
    sparseBuf_get_u32le 126 bmp32V4Byte 46 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h54 : bmp_checked_get_u32le_typed witnessBmp32V4Buf 54 = 16711680 :=
    sparseBuf_get_u32le 126 bmp32V4Byte 54 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h58 : bmp_checked_get_u32le_typed witnessBmp32V4Buf 58 = 65280 :=
    sparseBuf_get_u32le 126 bmp32V4Byte 58 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h62 : bmp_checked_get_u32le_typed witnessBmp32V4Buf 62 = 255 :=
    sparseBuf_get_u32le 126 bmp32V4Byte 62 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h66 : bmp_checked_get_u32le_typed witnessBmp32V4Buf 66 = 0 :=
    sparseBuf_get_u32le 126 bmp32V4Byte 66 (by omega) (by decide) (by decide) (by decide) (by decide)
  have hi18 : bmp_checked_get_i32le_typed witnessBmp32V4Buf 18 = 1 := by
    unfold bmp_checked_get_i32le_typed; rw [h18]; decide
  have hi22 : bmp_checked_get_i32le_typed witnessBmp32V4Buf 22 = 1 := by
    unfold bmp_checked_get_i32le_typed; rw [h22]; decide
  have hbfm : bmp_checked_bitfields_masks_valid_p_typed witnessBmp32V4Buf 0 126 108 32 = true := by
    unfold bmp_checked_bitfields_masks_valid_p_typed
    simp only [show (0 + 54 : Int) = 54 by omega, h54,
               show (0 + 58 : Int) = 58 by omega, h58,
               show (0 + 62 : Int) = 62 by omega, h62,
               show (0 + 66 : Int) = 66 by omega, h66]; decide
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hhdr : bmp_checked_bmp_parse_header_into_typed witnessBmp32V4Buf 0 126 2 1024 1048576 4194304 dirtyMeta =
      bmp_checked_meta_write_typed dirtyMeta 126 1 1 32 3 0 122 4 4 126 := by
    unfold bmp_checked_bmp_parse_header_into_typed bmp_checked_parse_dib_header_typed
      bmp_checked_parse_header_fields_typed bmp_checked_check_format_typed
      bmp_checked_check_palette_and_offset_typed bmp_checked_bmp_has_sig_p_typed
    simp only [dirtyMeta_len, hlen, hb0, show (0 + 1 : Int) = 1 by omega, hb1,
               show (0 + 2 : Int) = 2 by omega, h2, show (0 + 6 : Int) = 6 by omega, h6,
               show (0 + 8 : Int) = 8 by omega, h8, show (0 + 10 : Int) = 10 by omega, h10,
               show (0 + 14 : Int) = 14 by omega, h14, show (0 + 18 : Int) = 18 by omega, hi18,
               show (0 + 22 : Int) = 22 by omega, hi22, show (0 + 26 : Int) = 26 by omega, h26,
               show (0 + 28 : Int) = 28 by omega, h28, show (0 + 30 : Int) = 30 by omega, h30,
               show (0 + 34 : Int) = 34 by omega, h34, show (0 + 46 : Int) = 46 by omega, h46,
               hbfm]
    simp only [show ¬ ((10 : Int) < 10) by omega,
               show bmp_checked_check_bounds_typed 126 0 126 = true by decide,
               show bmp_checked_bmp_flags_valid_p_typed 2 = true by decide,
               show bmp_checked_flag_set_p_typed 2 2 = true by decide,
               show bmp_checked_bmp_dib_size_valid_p_typed 108 = true by decide,
               show bmp_checked_bpp_valid_p_typed 108 32 = true by decide,
               show bmp_checked_max_palette_entries_typed 32 = 0 by decide,
               show bmp_checked_bmp_row_stride_typed 1 32 = 4 by decide,
               show bmp_checked_bmp_decoded_bytes_typed 1 1 = 4 by decide,
               show bmp_checked_div_pos_typed bmp_checked_max_fixnum_typed 4 = 288230376151711743 by decide,
               show bmp_checked_div_pos_typed 1048576 1 = 1048576 by decide]
    simp
  have hres : bmp_checked_bmp_validate_into_typed witnessBmp32V4Buf 0 126 2 1024 1048576 4194304 dirtyMeta =
      bmp_checked_meta_write_typed dirtyMeta 126 1 1 32 3 0 122 4 4 126 := by
    unfold bmp_checked_bmp_validate_into_typed; dsimp only
    rw [hhdr, meta_write_rc dirtyMeta hge10,
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 1 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 2 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 4 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 6 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 7 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 9 (by omega) (by omega)]
    simp
  have hrc : bmp_checked_bmp_meta_rc_typed
      (bmp_checked_bmp_validate_into_typed witnessBmp32V4Buf 0 126 2 1024 1048576 4194304 dirtyMeta) = 126 := by
    rw [hres]; exact meta_write_rc dirtyMeta hge10 126 1 1 32 3 0 122 4 4 126
  have hvalid : bmp_checked_bmp_valid_p_typed witnessBmp32V4Buf 0 126 2 1024 1048576 4194304 = true :=
    (bmp_valid_iff_rc_nonneg_universal witnessBmp32V4Buf dirtyMeta 0 126 2 1024 1048576 4194304 hge10).2.2.2.mpr
      (by rw [hrc]; omega)
  refine ⟨hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hvalid⟩
  all_goals
    rw [hres, meta_write_ref dirtyMeta hge10 126 1 1 32 3 0 122 4 4 126 _ (by omega) (by omega)]
    rfl

private def rle8Byte (i : Nat) : Int :=
  match i with
  | 0 => 66  | 1 => 77                          -- "BM"
  | 2 => 74  | 3 => 0   | 4 => 0   | 5 => 0     -- bfSize = 74
  | 10 => 62 | 11 => 0  | 12 => 0  | 13 => 0    -- bfOffBits = 62 (14 + 40 + 8)
  | 14 => 40 | 15 => 0  | 16 => 0  | 17 => 0    -- biSize = 40
  | 18 => 4  | 19 => 0  | 20 => 0  | 21 => 0    -- w = 4
  | 22 => 2  | 23 => 0  | 24 => 0  | 25 => 0    -- h = 2
  | 26 => 1  | 27 => 0                          -- planes = 1
  | 28 => 8  | 29 => 0                          -- bpp = 8
  | 30 => 1  | 31 => 0  | 32 => 0  | 33 => 0    -- comp = 1 (BI_RLE8)
  | 34 => 12 | 35 => 0  | 36 => 0  | 37 => 0    -- biSizeImage = 12
  | 46 => 2  | 47 => 0  | 48 => 0  | 49 => 0    -- clr_used = 2
  | 62 => 4  | 63 => 1                          -- RLE8 encoded run: 4 pixels of color 1
  | 64 => 0  | 65 => 0                          -- RLE8 EOL
  | 66 => 0  | 67 => 3                          -- RLE8 absolute mode: 3 pixels (padded to 4 B)
  | 68 => 0  | 69 => 1  | 70 => 0  | 71 => 0    -- 3 literals + 1 pad byte
  | 72 => 0  | 73 => 1                          -- RLE8 EOB
  | _ => 0

private noncomputable def witnessRle8Buf : List Int :=
  sparseBuf 74 rle8Byte

/-- Witness Theorem 21: valid 8-bit `BI_RLE8` BMP (`w = 4, h = 2`, 2-entry palette, encoded
    run + EOL + padded absolute mode + EOB, `74 B` total) is accepted with `rc = 74`, exact
    10-slot metadata `[74, 4, 2, 8, 1, 0, 62, 4, 32, 74]`, and `bmp-valid? = true`. -/
theorem witness_rle8_stream_accepted :
    let res := bmp_checked_bmp_validate_into_typed witnessRle8Buf 0 74 0 1024 1048576 4194304 dirtyMeta
    bmp_checked_rle_validate_typed witnessRle8Buf 62 74 4 2 false 2 = 0 ∧
    bmp_checked_bmp_meta_rc_typed res = 74 ∧
    aI64VecRefTyped res 0 = 74 ∧
    aI64VecRefTyped res 1 = 4 ∧
    aI64VecRefTyped res 2 = 2 ∧
    aI64VecRefTyped res 3 = 8 ∧
    aI64VecRefTyped res 4 = 1 ∧
    aI64VecRefTyped res 5 = 0 ∧
    aI64VecRefTyped res 6 = 62 ∧
    aI64VecRefTyped res 7 = 4 ∧
    aI64VecRefTyped res 8 = 32 ∧
    aI64VecRefTyped res 9 = 74 ∧
    bmp_checked_bmp_valid_p_typed witnessRle8Buf 0 74 0 1024 1048576 4194304 = true := by
  dsimp only
  have hlen : aU8VecLenTyped witnessRle8Buf = 74 := sparseBuf_len 74 rle8Byte
  have hb0 : bmp_checked_get_u8_typed witnessRle8Buf 0 = 66 :=
    sparseBuf_get 74 rle8Byte 0 (by omega) (by omega) (by decide) (by decide)
  have hb1 : bmp_checked_get_u8_typed witnessRle8Buf 1 = 77 :=
    sparseBuf_get 74 rle8Byte 1 (by omega) (by omega) (by decide) (by decide)
  have h2 : bmp_checked_get_u32le_typed witnessRle8Buf 2 = 74 :=
    sparseBuf_get_u32le 74 rle8Byte 2 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h10 : bmp_checked_get_u32le_typed witnessRle8Buf 10 = 62 :=
    sparseBuf_get_u32le 74 rle8Byte 10 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h14 : bmp_checked_get_u32le_typed witnessRle8Buf 14 = 40 :=
    sparseBuf_get_u32le 74 rle8Byte 14 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h18 : bmp_checked_get_u32le_typed witnessRle8Buf 18 = 4 :=
    sparseBuf_get_u32le 74 rle8Byte 18 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h22 : bmp_checked_get_u32le_typed witnessRle8Buf 22 = 2 :=
    sparseBuf_get_u32le 74 rle8Byte 22 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h26 : bmp_checked_get_u16le_typed witnessRle8Buf 26 = 1 :=
    sparseBuf_get_u16le 74 rle8Byte 26 (by omega) (by decide) (by decide)
  have h28 : bmp_checked_get_u16le_typed witnessRle8Buf 28 = 8 :=
    sparseBuf_get_u16le 74 rle8Byte 28 (by omega) (by decide) (by decide)
  have h30 : bmp_checked_get_u32le_typed witnessRle8Buf 30 = 1 :=
    sparseBuf_get_u32le 74 rle8Byte 30 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h34 : bmp_checked_get_u32le_typed witnessRle8Buf 34 = 12 :=
    sparseBuf_get_u32le 74 rle8Byte 34 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h46 : bmp_checked_get_u32le_typed witnessRle8Buf 46 = 2 :=
    sparseBuf_get_u32le 74 rle8Byte 46 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h62 : bmp_checked_get_u8_typed witnessRle8Buf 62 = 4 :=
    sparseBuf_get 74 rle8Byte 62 (by omega) (by omega) (by decide) (by decide)
  have h63 : bmp_checked_get_u8_typed witnessRle8Buf 63 = 1 :=
    sparseBuf_get 74 rle8Byte 63 (by omega) (by omega) (by decide) (by decide)
  have h64 : bmp_checked_get_u8_typed witnessRle8Buf 64 = 0 :=
    sparseBuf_get 74 rle8Byte 64 (by omega) (by omega) (by decide) (by decide)
  have h65 : bmp_checked_get_u8_typed witnessRle8Buf 65 = 0 :=
    sparseBuf_get 74 rle8Byte 65 (by omega) (by omega) (by decide) (by decide)
  have h63 : bmp_checked_get_u8_typed witnessRle8Buf 63 = 1 :=
    sparseBuf_get 74 rle8Byte 63 (by omega) (by omega) (by decide) (by decide)
  have h66 : bmp_checked_get_u8_typed witnessRle8Buf 66 = 0 :=
    sparseBuf_get 74 rle8Byte 66 (by omega) (by omega) (by decide) (by decide)
  have h67 : bmp_checked_get_u8_typed witnessRle8Buf 67 = 3 :=
    sparseBuf_get 74 rle8Byte 67 (by omega) (by omega) (by decide) (by decide)
  have h68 : bmp_checked_get_u8_typed witnessRle8Buf 68 = 0 :=
    sparseBuf_get 74 rle8Byte 68 (by omega) (by omega) (by decide) (by decide)
  have h69 : bmp_checked_get_u8_typed witnessRle8Buf 69 = 1 :=
    sparseBuf_get 74 rle8Byte 69 (by omega) (by omega) (by decide) (by decide)
  have h70 : bmp_checked_get_u8_typed witnessRle8Buf 70 = 0 :=
    sparseBuf_get 74 rle8Byte 70 (by omega) (by omega) (by decide) (by decide)
  have h72 : bmp_checked_get_u8_typed witnessRle8Buf 72 = 0 :=
    sparseBuf_get 74 rle8Byte 72 (by omega) (by omega) (by decide) (by decide)
  have h73 : bmp_checked_get_u8_typed witnessRle8Buf 73 = 1 :=
    sparseBuf_get 74 rle8Byte 73 (by omega) (by omega) (by decide) (by decide)
  have habs8 : bmp_checked_rle_abs_pal_ok_p_typed witnessRle8Buf 68 0 false 2 3 (by omega) = true := by
    unfold bmp_checked_rle_abs_pal_ok_p_typed
    simp only [show ¬ ((3 : Int) ≤ 0) by omega, Bool.false_eq_true, show (68 + 0 : Int) = 68 by omega,
               h68, show (0 : Int) < 2 by omega, ↓reduceDIte]
    unfold bmp_checked_rle_abs_pal_ok_p_typed
    simp only [show (3 - 1 : Int) = 2 by omega, show ¬ ((2 : Int) ≤ 0) by omega, Bool.false_eq_true,
               show (0 + 1 : Int) = 1 by omega, show (68 + 1 : Int) = 69 by omega,
               h69, show (1 : Int) < 2 by omega, ↓reduceDIte]
    unfold bmp_checked_rle_abs_pal_ok_p_typed
    simp only [show (2 - 1 : Int) = 1 by omega, show ¬ ((1 : Int) ≤ 0) by omega, Bool.false_eq_true,
               show (1 + 1 : Int) = 2 by omega, show (68 + 2 : Int) = 70 by omega,
               h70, show (0 : Int) < 2 by omega, ↓reduceDIte]
    unfold bmp_checked_rle_abs_pal_ok_p_typed
    simp only [show (1 - 1 : Int) = 0 by omega, show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
  have hrle : bmp_checked_rle_validate_typed witnessRle8Buf 62 74 4 2 false 2 = 0 := by
    unfold bmp_checked_rle_validate_typed
    simp only [show (((decide ((62 : Int) < 0) || decide ((62 : Int) > 74)) || decide ((2 : Int) ≤ 0))) = false by decide,
               Bool.false_eq_true, show (74 - 62 + 1 : Int) = 13 by omega, ↓reduceDIte]
    -- Step 1: encoded run (4, 1) at p = 62 -> (64, x = 4, y = 0, rem = 12)
    rw [(bmp_rle_run_and_eol_oob_universal witnessRle8Buf 62 74 4 2 2 0 0 13 false (by omega) (by omega) (by omega)).2.1
          (by rw [h62]; omega) (by omega) (by rw [h62]; omega)
          (by rw [show (62 + 1 : Int) = 63 by omega, h63]; decide) (by simp)]
    simp only [show (62 + 2 : Int) = 64 by omega, h62, show (0 + 4 : Int) = 4 by omega, show (13 - 1 : Int) = 12 by omega]
    -- Step 2: EOL (0, 0) at p = 64 -> (66, x = 0, y = 1, rem = 11)
    rw [(bmp_rle_run_and_eol_oob_universal witnessRle8Buf 64 74 4 2 2 4 0 12 false (by omega) (by omega) (by omega)).2.2.2
          h64 (by rw [show (64 + 1 : Int) = 65 by omega]; exact h65) (by omega)]
    simp only [show (64 + 2 : Int) = 66 by omega, show (0 + 1 : Int) = 1 by omega, show (12 - 1 : Int) = 11 by omega]
    -- Step 3: absolute mode (0, 3) at p = 66 -> raw = 3, padded = 4, q2 = 72, x = 3, y = 1, rem = 10
    rw [(bmp_rle_absolute_mode_oob_universal witnessRle8Buf 66 74 4 2 2 0 1 11 false (by omega) (by omega) (by omega)
          h66 (by rw [show (66 + 1 : Int) = 67 by omega, h67]; omega)).2.1
          (by rw [show (66 + 1 : Int) = 67 by omega, h67]; decide) (by omega)
          (by rw [show (66 + 1 : Int) = 67 by omega, h67]; omega)
          (by simp only [show (66 + 1 : Int) = 67 by omega, h67, show (66 + 2 : Int) = 68 by omega]; exact habs8)]
    simp only [show (66 + 1 : Int) = 67 by omega, h67, Bool.false_eq_true, ↓reduceIte,
               show (66 + 2 + (3 + Int.fmod 3 2) : Int) = 72 by decide,
               show (0 + 3 : Int) = 3 by omega, show (11 - 1 : Int) = 10 by omega]
    -- Step 4: EOB (0, 1) at p = 72 -> 0
    exact (bmp_rle_eob_and_truncation_universal witnessRle8Buf 62 72 74 4 2 2 3 1 10 false (by omega)).2.2
      (by omega) (by omega) h72 (by rw [show (72 + 1 : Int) = 73 by omega]; exact h73)
  have hi18 : bmp_checked_get_i32le_typed witnessRle8Buf 18 = 4 := by
    unfold bmp_checked_get_i32le_typed; rw [h18]; decide
  have hi22 : bmp_checked_get_i32le_typed witnessRle8Buf 22 = 2 := by
    unfold bmp_checked_get_i32le_typed; rw [h22]; decide
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hhdr : bmp_checked_bmp_parse_header_into_typed witnessRle8Buf 0 74 0 1024 1048576 4194304 dirtyMeta =
      bmp_checked_meta_write_typed dirtyMeta 74 4 2 8 1 0 62 4 32 74 := by
    unfold bmp_checked_bmp_parse_header_into_typed bmp_checked_parse_dib_header_typed
      bmp_checked_parse_header_fields_typed bmp_checked_check_format_typed
      bmp_checked_check_palette_and_offset_typed bmp_checked_bmp_has_sig_p_typed
    simp only [dirtyMeta_len, hlen, hb0, show (0 + 1 : Int) = 1 by omega, hb1,
               show (0 + 2 : Int) = 2 by omega, h2, show (0 + 10 : Int) = 10 by omega, h10,
               show (0 + 14 : Int) = 14 by omega, h14, show (0 + 18 : Int) = 18 by omega, hi18,
               show (0 + 22 : Int) = 22 by omega, hi22, show (0 + 26 : Int) = 26 by omega, h26,
               show (0 + 28 : Int) = 28 by omega, h28, show (0 + 30 : Int) = 30 by omega, h30,
               show (0 + 34 : Int) = 34 by omega, h34, show (0 + 46 : Int) = 46 by omega, h46]
    simp only [show ¬ ((10 : Int) < 10) by omega,
               show bmp_checked_check_bounds_typed 74 0 74 = true by decide,
               show bmp_checked_bmp_flags_valid_p_typed 0 = true by decide,
               show bmp_checked_flag_set_p_typed 0 2 = false by decide,
               show bmp_checked_bmp_dib_size_valid_p_typed 40 = true by decide,
               show bmp_checked_bpp_valid_p_typed 40 8 = true by decide,
               show bmp_checked_max_palette_entries_typed 8 = 256 by decide,
               show bmp_checked_bmp_row_stride_typed 4 8 = 4 by decide,
               show bmp_checked_bmp_decoded_bytes_typed 4 2 = 32 by decide,
               show bmp_checked_div_pos_typed bmp_checked_max_fixnum_typed 4 = 288230376151711743 by decide,
               show bmp_checked_div_pos_typed 1048576 4 = 262144 by decide]
    simp
  have hres : bmp_checked_bmp_validate_into_typed witnessRle8Buf 0 74 0 1024 1048576 4194304 dirtyMeta =
      bmp_checked_meta_write_typed dirtyMeta 74 4 2 8 1 0 62 4 32 74 := by
    unfold bmp_checked_bmp_validate_into_typed; dsimp only
    rw [hhdr, meta_write_rc dirtyMeta hge10,
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 1 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 2 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 3 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 4 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 6 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 7 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 9 (by omega) (by omega)]
    simp only [Int.reduceEq, ↓reduceIte, decide_false, decide_true,
               show (0 + 34 : Int) = 34 by omega, h34, show (0 + 46 : Int) = 46 by omega, h46,
               show (0 + 62 : Int) = 62 by omega, show (0 + (62 + 12) : Int) = 74 by omega]
    simp only [show (12 : Int) > 0 by omega, show (2 : Int) > 0 by omega, ↓reduceDIte]
    rw [hrle]; simp
  have hrc : bmp_checked_bmp_meta_rc_typed
      (bmp_checked_bmp_validate_into_typed witnessRle8Buf 0 74 0 1024 1048576 4194304 dirtyMeta) = 74 := by
    rw [hres]; exact meta_write_rc dirtyMeta hge10 74 4 2 8 1 0 62 4 32 74
  have hvalid : bmp_checked_bmp_valid_p_typed witnessRle8Buf 0 74 0 1024 1048576 4194304 = true :=
    (bmp_valid_iff_rc_nonneg_universal witnessRle8Buf dirtyMeta 0 74 0 1024 1048576 4194304 hge10).2.2.2.mpr
      (by rw [hrc]; omega)
  refine ⟨hrle, hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hvalid⟩
  all_goals
    rw [hres, meta_write_ref dirtyMeta hge10 74 4 2 8 1 0 62 4 32 74 _ (by omega) (by omega)]
    rfl

private def rle4Byte (i : Nat) : Int :=
  match i with
  | 0 => 66  | 1 => 77                          -- "BM"
  | 2 => 72  | 3 => 0   | 4 => 0   | 5 => 0     -- bfSize = 72
  | 10 => 62 | 11 => 0  | 12 => 0  | 13 => 0    -- bfOffBits = 62 (14 + 40 + 8)
  | 14 => 40 | 15 => 0  | 16 => 0  | 17 => 0    -- biSize = 40
  | 18 => 4  | 19 => 0  | 20 => 0  | 21 => 0    -- w = 4
  | 22 => 2  | 23 => 0  | 24 => 0  | 25 => 0    -- h = 2
  | 26 => 1  | 27 => 0                          -- planes = 1
  | 28 => 4  | 29 => 0                          -- bpp = 4
  | 30 => 2  | 31 => 0  | 32 => 0  | 33 => 0    -- comp = 2 (BI_RLE4)
  | 34 => 10 | 35 => 0  | 36 => 0  | 37 => 0    -- biSizeImage = 10
  | 46 => 2  | 47 => 0  | 48 => 0  | 49 => 0    -- clr_used = 2
  | 62 => 4  | 63 => 16                         -- RLE4 encoded run: 4 pixels (nibbles 1, 0)
  | 64 => 0  | 65 => 0                          -- RLE4 EOL
  | 66 => 0  | 67 => 3                          -- RLE4 absolute mode: 3 pixels (raw = 2, padded = 2 B)
  | 68 => 16 | 69 => 0                          -- 2 bytes carrying 3 nibble literals
  | 70 => 0  | 71 => 1                          -- RLE4 EOB
  | _ => 0

private noncomputable def witnessRle4Buf : List Int :=
  sparseBuf 72 rle4Byte

/-- Witness Theorem 22: valid 4-bit `BI_RLE4` BMP (`w = 4, h = 2`, 2-entry palette, encoded
    run + EOL + nibble-packed absolute mode + EOB, `72 B` total) is accepted with `rc = 72`,
    exact 10-slot metadata `[72, 4, 2, 4, 2, 0, 62, 4, 32, 72]`, and `bmp-valid? = true`. -/
theorem witness_rle4_stream_accepted :
    let res := bmp_checked_bmp_validate_into_typed witnessRle4Buf 0 72 0 1024 1048576 4194304 dirtyMeta
    bmp_checked_rle_validate_typed witnessRle4Buf 62 72 4 2 true 2 = 0 ∧
    bmp_checked_bmp_meta_rc_typed res = 72 ∧
    aI64VecRefTyped res 0 = 72 ∧
    aI64VecRefTyped res 1 = 4 ∧
    aI64VecRefTyped res 2 = 2 ∧
    aI64VecRefTyped res 3 = 4 ∧
    aI64VecRefTyped res 4 = 2 ∧
    aI64VecRefTyped res 5 = 0 ∧
    aI64VecRefTyped res 6 = 62 ∧
    aI64VecRefTyped res 7 = 4 ∧
    aI64VecRefTyped res 8 = 32 ∧
    aI64VecRefTyped res 9 = 72 ∧
    bmp_checked_bmp_valid_p_typed witnessRle4Buf 0 72 0 1024 1048576 4194304 = true := by
  dsimp only
  have hlen : aU8VecLenTyped witnessRle4Buf = 72 := sparseBuf_len 72 rle4Byte
  have hb0 : bmp_checked_get_u8_typed witnessRle4Buf 0 = 66 :=
    sparseBuf_get 72 rle4Byte 0 (by omega) (by omega) (by decide) (by decide)
  have hb1 : bmp_checked_get_u8_typed witnessRle4Buf 1 = 77 :=
    sparseBuf_get 72 rle4Byte 1 (by omega) (by omega) (by decide) (by decide)
  have h2 : bmp_checked_get_u32le_typed witnessRle4Buf 2 = 72 :=
    sparseBuf_get_u32le 72 rle4Byte 2 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h10 : bmp_checked_get_u32le_typed witnessRle4Buf 10 = 62 :=
    sparseBuf_get_u32le 72 rle4Byte 10 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h14 : bmp_checked_get_u32le_typed witnessRle4Buf 14 = 40 :=
    sparseBuf_get_u32le 72 rle4Byte 14 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h18 : bmp_checked_get_u32le_typed witnessRle4Buf 18 = 4 :=
    sparseBuf_get_u32le 72 rle4Byte 18 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h22 : bmp_checked_get_u32le_typed witnessRle4Buf 22 = 2 :=
    sparseBuf_get_u32le 72 rle4Byte 22 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h26 : bmp_checked_get_u16le_typed witnessRle4Buf 26 = 1 :=
    sparseBuf_get_u16le 72 rle4Byte 26 (by omega) (by decide) (by decide)
  have h28 : bmp_checked_get_u16le_typed witnessRle4Buf 28 = 4 :=
    sparseBuf_get_u16le 72 rle4Byte 28 (by omega) (by decide) (by decide)
  have h30 : bmp_checked_get_u32le_typed witnessRle4Buf 30 = 2 :=
    sparseBuf_get_u32le 72 rle4Byte 30 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h34 : bmp_checked_get_u32le_typed witnessRle4Buf 34 = 10 :=
    sparseBuf_get_u32le 72 rle4Byte 34 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h46 : bmp_checked_get_u32le_typed witnessRle4Buf 46 = 2 :=
    sparseBuf_get_u32le 72 rle4Byte 46 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h62 : bmp_checked_get_u8_typed witnessRle4Buf 62 = 4 :=
    sparseBuf_get 72 rle4Byte 62 (by omega) (by omega) (by decide) (by decide)
  have h63 : bmp_checked_get_u8_typed witnessRle4Buf 63 = 16 :=
    sparseBuf_get 72 rle4Byte 63 (by omega) (by omega) (by decide) (by decide)
  have h64 : bmp_checked_get_u8_typed witnessRle4Buf 64 = 0 :=
    sparseBuf_get 72 rle4Byte 64 (by omega) (by omega) (by decide) (by decide)
  have h65 : bmp_checked_get_u8_typed witnessRle4Buf 65 = 0 :=
    sparseBuf_get 72 rle4Byte 65 (by omega) (by omega) (by decide) (by decide)
  have h66 : bmp_checked_get_u8_typed witnessRle4Buf 66 = 0 :=
    sparseBuf_get 72 rle4Byte 66 (by omega) (by omega) (by decide) (by decide)
  have h67 : bmp_checked_get_u8_typed witnessRle4Buf 67 = 3 :=
    sparseBuf_get 72 rle4Byte 67 (by omega) (by omega) (by decide) (by decide)
  have h68 : bmp_checked_get_u8_typed witnessRle4Buf 68 = 16 :=
    sparseBuf_get 72 rle4Byte 68 (by omega) (by omega) (by decide) (by decide)
  have h69 : bmp_checked_get_u8_typed witnessRle4Buf 69 = 0 :=
    sparseBuf_get 72 rle4Byte 69 (by omega) (by omega) (by decide) (by decide)
  have h70 : bmp_checked_get_u8_typed witnessRle4Buf 70 = 0 :=
    sparseBuf_get 72 rle4Byte 70 (by omega) (by omega) (by decide) (by decide)
  have h71 : bmp_checked_get_u8_typed witnessRle4Buf 71 = 1 :=
    sparseBuf_get 72 rle4Byte 71 (by omega) (by omega) (by decide) (by decide)
  have habs4 : bmp_checked_rle_abs_pal_ok_p_typed witnessRle4Buf 68 0 true 2 3 (by omega) = true := by
    unfold bmp_checked_rle_abs_pal_ok_p_typed
    simp only [show ¬ ((3 : Int) ≤ 0) by omega, show (68 + Int.fdiv 0 2 : Int) = 68 by decide,
               h68, show Int.fmod (0 : Int) 2 = 0 by decide, show Int.fdiv (16 : Int) 16 < 2 by decide, ↓reduceDIte]
    unfold bmp_checked_rle_abs_pal_ok_p_typed
    simp only [show (3 - 1 : Int) = 2 by omega, show ¬ ((2 : Int) ≤ 0) by omega,
               show (0 + 1 : Int) = 1 by omega, show (68 + Int.fdiv 1 2 : Int) = 68 by decide,
               h68, show ¬ (Int.fmod (1 : Int) 2 = 0) by decide, show Int.fmod (16 : Int) 16 < 2 by decide, ↓reduceDIte]
    unfold bmp_checked_rle_abs_pal_ok_p_typed
    simp only [show (2 - 1 : Int) = 1 by omega, show ¬ ((1 : Int) ≤ 0) by omega,
               show (1 + 1 : Int) = 2 by omega, show (68 + Int.fdiv 2 2 : Int) = 69 by decide,
               h69, show Int.fmod (2 : Int) 2 = 0 by decide, show Int.fdiv (0 : Int) 16 < 2 by decide, ↓reduceDIte]
    unfold bmp_checked_rle_abs_pal_ok_p_typed
    simp only [show (1 - 1 : Int) = 0 by omega, show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
  have hrle : bmp_checked_rle_validate_typed witnessRle4Buf 62 72 4 2 true 2 = 0 := by
    unfold bmp_checked_rle_validate_typed
    simp only [show (((decide ((62 : Int) < 0) || decide ((62 : Int) > 72)) || decide ((2 : Int) ≤ 0))) = false by decide,
               Bool.false_eq_true, show (72 - 62 + 1 : Int) = 11 by omega, ↓reduceDIte]
    -- Step 1: encoded run (4, 16) at p = 62 -> (64, x = 4, y = 0, rem = 10)
    rw [(bmp_rle_run_and_eol_oob_universal witnessRle4Buf 62 72 4 2 2 0 0 11 true (by omega) (by omega) (by omega)).2.1
          (by rw [h62]; omega) (by omega) (by rw [h62]; omega)
          (by rw [show (62 + 1 : Int) = 63 by omega, h63]; decide)
          (by rw [h62, show (62 + 1 : Int) = 63 by omega, h63]; decide)]
    simp only [show (62 + 2 : Int) = 64 by omega, h62, show (0 + 4 : Int) = 4 by omega, show (11 - 1 : Int) = 10 by omega]
    -- Step 2: EOL (0, 0) at p = 64 -> (66, x = 0, y = 1, rem = 9)
    rw [(bmp_rle_run_and_eol_oob_universal witnessRle4Buf 64 72 4 2 2 4 0 10 true (by omega) (by omega) (by omega)).2.2.2
          h64 (by rw [show (64 + 1 : Int) = 65 by omega]; exact h65) (by omega)]
    simp only [show (64 + 2 : Int) = 66 by omega, show (0 + 1 : Int) = 1 by omega, show (10 - 1 : Int) = 9 by omega]
    -- Step 3: absolute mode (0, 3) at p = 66 -> raw = 2, padded = 2, q2 = 70, x = 3, y = 1, rem = 8
    rw [(bmp_rle_absolute_mode_oob_universal witnessRle4Buf 66 72 4 2 2 0 1 9 true (by omega) (by omega) (by omega)
          h66 (by rw [show (66 + 1 : Int) = 67 by omega, h67]; omega)).2.1
          (by rw [show (66 + 1 : Int) = 67 by omega, h67]; decide) (by omega)
          (by rw [show (66 + 1 : Int) = 67 by omega, h67]; omega)
          (by simp only [show (66 + 1 : Int) = 67 by omega, h67, show (66 + 2 : Int) = 68 by omega]; exact habs4)]
    simp only [show (66 + 1 : Int) = 67 by omega, h67, ↓reduceIte,
               show (66 + 2 + (Int.fdiv (3 + 1) 2 + Int.fmod (Int.fdiv (3 + 1) 2) 2) : Int) = 70 by decide,
               show (0 + 3 : Int) = 3 by omega, show (9 - 1 : Int) = 8 by omega]
    -- Step 4: EOB (0, 1) at p = 70 -> 0
    exact (bmp_rle_eob_and_truncation_universal witnessRle4Buf 62 70 72 4 2 2 3 1 8 true (by omega)).2.2
      (by omega) (by omega) h70 (by rw [show (70 + 1 : Int) = 71 by omega]; exact h71)
  have hi18 : bmp_checked_get_i32le_typed witnessRle4Buf 18 = 4 := by
    unfold bmp_checked_get_i32le_typed; rw [h18]; decide
  have hi22 : bmp_checked_get_i32le_typed witnessRle4Buf 22 = 2 := by
    unfold bmp_checked_get_i32le_typed; rw [h22]; decide
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hhdr : bmp_checked_bmp_parse_header_into_typed witnessRle4Buf 0 72 0 1024 1048576 4194304 dirtyMeta =
      bmp_checked_meta_write_typed dirtyMeta 72 4 2 4 2 0 62 4 32 72 := by
    unfold bmp_checked_bmp_parse_header_into_typed bmp_checked_parse_dib_header_typed
      bmp_checked_parse_header_fields_typed bmp_checked_check_format_typed
      bmp_checked_check_palette_and_offset_typed bmp_checked_bmp_has_sig_p_typed
    simp only [dirtyMeta_len, hlen, hb0, show (0 + 1 : Int) = 1 by omega, hb1,
               show (0 + 2 : Int) = 2 by omega, h2, show (0 + 10 : Int) = 10 by omega, h10,
               show (0 + 14 : Int) = 14 by omega, h14, show (0 + 18 : Int) = 18 by omega, hi18,
               show (0 + 22 : Int) = 22 by omega, hi22, show (0 + 26 : Int) = 26 by omega, h26,
               show (0 + 28 : Int) = 28 by omega, h28, show (0 + 30 : Int) = 30 by omega, h30,
               show (0 + 34 : Int) = 34 by omega, h34, show (0 + 46 : Int) = 46 by omega, h46]
    simp only [show ¬ ((10 : Int) < 10) by omega,
               show bmp_checked_check_bounds_typed 72 0 72 = true by decide,
               show bmp_checked_bmp_flags_valid_p_typed 0 = true by decide,
               show bmp_checked_flag_set_p_typed 0 2 = false by decide,
               show bmp_checked_bmp_dib_size_valid_p_typed 40 = true by decide,
               show bmp_checked_bpp_valid_p_typed 40 4 = true by decide,
               show bmp_checked_max_palette_entries_typed 4 = 16 by decide,
               show bmp_checked_bmp_row_stride_typed 4 4 = 4 by decide,
               show bmp_checked_bmp_decoded_bytes_typed 4 2 = 32 by decide,
               show bmp_checked_div_pos_typed bmp_checked_max_fixnum_typed 4 = 288230376151711743 by decide,
               show bmp_checked_div_pos_typed 1048576 4 = 262144 by decide]
    simp
  have hres : bmp_checked_bmp_validate_into_typed witnessRle4Buf 0 72 0 1024 1048576 4194304 dirtyMeta =
      bmp_checked_meta_write_typed dirtyMeta 72 4 2 4 2 0 62 4 32 72 := by
    unfold bmp_checked_bmp_validate_into_typed; dsimp only
    rw [hhdr, meta_write_rc dirtyMeta hge10,
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 1 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 2 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 3 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 4 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 6 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 7 (by omega) (by omega),
        meta_write_get_i64 dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 9 (by omega) (by omega)]
    simp only [Int.reduceEq, ↓reduceIte, decide_false, decide_true,
               show (0 + 34 : Int) = 34 by omega, h34, show (0 + 46 : Int) = 46 by omega, h46,
               show (0 + 62 : Int) = 62 by omega, show (0 + (62 + 10) : Int) = 72 by omega]
    simp only [show (10 : Int) > 0 by omega, show (2 : Int) > 0 by omega, ↓reduceDIte]
    rw [hrle]; simp
  have hrc : bmp_checked_bmp_meta_rc_typed
      (bmp_checked_bmp_validate_into_typed witnessRle4Buf 0 72 0 1024 1048576 4194304 dirtyMeta) = 72 := by
    rw [hres]; exact meta_write_rc dirtyMeta hge10 72 4 2 4 2 0 62 4 32 72
  have hvalid : bmp_checked_bmp_valid_p_typed witnessRle4Buf 0 72 0 1024 1048576 4194304 = true :=
    (bmp_valid_iff_rc_nonneg_universal witnessRle4Buf dirtyMeta 0 72 0 1024 1048576 4194304 hge10).2.2.2.mpr
      (by rw [hrc]; omega)
  refine ⟨hrle, hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hvalid⟩
  all_goals
    rw [hres, meta_write_ref dirtyMeta hge10 72 4 2 4 2 0 62 4 32 72 _ (by omega) (by omega)]
    rfl

end BmpCheckedProof

#print axioms BmpCheckedProof.bmp_flags_and_bounds_exact_universal
#print axioms BmpCheckedProof.bmp_meta_undersized_and_reuse_hygiene_universal
#print axioms BmpCheckedProof.bmp_header_bad_args_magic_and_bfsize_universal
#print axioms BmpCheckedProof.bmp_strict_reserved_and_dib_size_universal
#print axioms BmpCheckedProof.bmp_dimensions_and_int_min_cve_guard_universal
#print axioms BmpCheckedProof.bmp_format_planes_bpp_comp_bitfields_universal
#print axioms BmpCheckedProof.bmp_palette_and_bfoffbits_bounds_universal
#print axioms BmpCheckedProof.bmp_row_stride_and_decoded_bytes_overflow_safe_universal
#print axioms BmpCheckedProof.bmp_bomb_caps_and_bisizeimage_desync_universal
#print axioms BmpCheckedProof.bmp_validate_uncompressed_truncation_and_trailing_universal
#print axioms BmpCheckedProof.bmp_rle_eob_and_truncation_universal
#print axioms BmpCheckedProof.bmp_rle_run_and_eol_oob_universal
#print axioms BmpCheckedProof.bmp_rle_delta_escape_oob_universal
#print axioms BmpCheckedProof.bmp_rle_absolute_mode_oob_universal
#print axioms BmpCheckedProof.bmp_validate_into_error_hygiene_universal
#print axioms BmpCheckedProof.bmp_valid_iff_rc_nonneg_universal
#print axioms BmpCheckedProof.bmp_encode_rgb24_size_and_check_universal
#print axioms BmpCheckedProof.bmp_encode_rgb24_error_leaves_dst_untouched_universal
#print axioms BmpCheckedProof.witness_encode_rgb24_roundtrip
#print axioms BmpCheckedProof.witness_bmp32_v4_bitfields_accepted
#print axioms BmpCheckedProof.witness_rle8_stream_accepted
#print axioms BmpCheckedProof.witness_rle4_stream_accepted
