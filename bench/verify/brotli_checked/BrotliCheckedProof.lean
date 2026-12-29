-- @alien-proof: extracted
/-
  BrotliCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero custom axioms,
  pure typed extraction) formal proofs for `lib/brotli_checked.aln` (RFC 7932 Brotli
  stream, WBITS prefix, meta-block framing, compressed header pre-validator,
  decompression-bomb cap, and canonical uncompressed stream encoder), extracted
  mechanically into `BrotliCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import BrotliCheckedExtracted

namespace BrotliCheckedProof
open AlienPrelude BrotliCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Private Vector, Arithmetic, Bitwise & Witness Buffer Helpers -/

private theorem u8Len_nonneg (xs : List Int) : 0 ≤ aU8VecLenTyped xs := by
  unfold aU8VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _

private theorem i64Len_nonneg (xs : List Int) : 0 ≤ aI64VecLenTyped xs := by
  unfold aI64VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _

private theorem u8Wrap_of_bounds {b : Int} (h0 : 0 ≤ b) (h1 : b ≤ 255) : aU8Wrap b = b := by
  unfold aU8Wrap; omega

private theorem u8Wrap_bounds (b : Int) : 0 ≤ aU8Wrap b ∧ aU8Wrap b ≤ 255 := by
  unfold aU8Wrap; omega

private theorem u8Ref_bounds (xs : List Int) (i : Int) :
    0 ≤ aU8VecRefTyped xs i ∧ aU8VecRefTyped xs i ≤ 255 := by
  unfold aU8VecRefTyped; dsimp only
  split
  · split
    · omega
    · exact u8Wrap_bounds _
  · exact u8Wrap_bounds _

private theorem get_u8_bounds (xs : List Int) (i : Int) :
    0 ≤ brotli_checked_get_u8_typed xs i ∧ brotli_checked_get_u8_typed xs i ≤ 255 := by
  unfold brotli_checked_get_u8_typed; split
  · exact u8Ref_bounds xs i
  · omega

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem u8Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 ≤ i)
    (hi1 : i < aU8VecLenTyped xs) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    aU8VecRefTyped (aU8VecSetTyped xs i v) i = v := by
  rw [show aU8VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aU8VecRefTyped aU8VecSetTyped
  have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some,
             u8Wrap_of_bounds hv0 hv1]

private theorem u8Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 ≤ i) (hj0 : 0 ≤ j)
    (hne : j ≠ i) :
    aU8VecRefTyped (aU8VecSetTyped xs i v) j = aU8VecRefTyped xs j := by
  unfold aU8VecRefTyped aU8VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem put_u8_len (out : List Int) (wp b : Int) :
    aU8VecLenTyped (brotli_checked_put_u8_typed out wp b) = aU8VecLenTyped out := by
  unfold brotli_checked_put_u8_typed; split
  · exact u8Len_set out wp b
  · rfl

private theorem put_u8_ref_same (out : List Int) (wp b : Int) (h0 : 0 ≤ wp)
    (h1 : wp < aU8VecLenTyped out) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    aU8VecRefTyped (brotli_checked_put_u8_typed out wp b) wp = b := by
  unfold brotli_checked_put_u8_typed
  have hcond :
      ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped out))) &&
        (decide (b ≥ 0))) && (decide (b ≤ 255))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hcond, ↓reduceDIte]
  exact u8Ref_set_same out wp b h0 h1 hb0 hb1

private theorem put_u8_ref_ne (out : List Int) (wp j b : Int) (hj : 0 ≤ j) (hne : j ≠ wp) :
    aU8VecRefTyped (brotli_checked_put_u8_typed out wp b) j = aU8VecRefTyped out j := by
  unfold brotli_checked_put_u8_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact u8Ref_set_ne out wp j b (by omega) hj hne
  · rfl

private theorem get_u8_in_bounds (buf : List Int) (i : Int) (h0 : 0 ≤ i)
    (h1 : i < aU8VecLenTyped buf) :
    brotli_checked_get_u8_typed buf i = aU8VecRefTyped buf i := by
  unfold brotli_checked_get_u8_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped buf))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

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
    aI64VecLenTyped (brotli_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold brotli_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (brotli_checked_put_i64_typed mt i v) i = v := by
  unfold brotli_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (brotli_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold brotli_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem get_i64_in_bounds (mt : List Int) (i : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    brotli_checked_get_i64_typed mt i = aI64VecRefTyped mt i := by
  unfold brotli_checked_get_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem meta_rc_in_bounds (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    brotli_checked_brotli_meta_rc_typed mt = aI64VecRefTyped mt 0 := by
  unfold brotli_checked_brotli_meta_rc_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  exact get_i64_in_bounds mt 0 (by omega) (by omega)

private theorem clear_short_meta_loop_len (mt : List Int) (i n rem : Int) (hrem : rem ≥ 0) :
    aI64VecLenTyped (brotli_checked_clear_short_meta_loop_typed mt i n rem hrem) =
      aI64VecLenTyped mt := by
  fun_induction brotli_checked_clear_short_meta_loop_typed mt i n rem hrem
  · rfl
  · rfl
  · rename_i ih; rw [ih, put_i64_len]

private theorem clear_short_meta_loop_ref_lt (mt : List Int) (i n rem j : Int) (hrem : rem ≥ 0)
    (hj0 : 0 ≤ j) (hji : j < i) :
    aI64VecRefTyped (brotli_checked_clear_short_meta_loop_typed mt i n rem hrem) j =
      aI64VecRefTyped mt j := by
  fun_induction brotli_checked_clear_short_meta_loop_typed mt i n rem hrem
  · rfl
  · rfl
  · rename_i ih; rw [ih (by omega), put_i64_ref_ne _ _ _ _ hj0 (by omega)]

private theorem clear_short_meta_loop_ref_range (mt : List Int) (i n rem j : Int) (hrem : rem ≥ 0)
    (hi0 : 0 ≤ i) (hn : n ≤ aI64VecLenTyped mt) (hremn : n - i ≤ rem)
    (hj0 : i ≤ j) (hj1 : j < n) :
    aI64VecRefTyped (brotli_checked_clear_short_meta_loop_typed mt i n rem hrem) j = -1 := by
  fun_induction brotli_checked_clear_short_meta_loop_typed mt i n rem hrem
  · omega
  · omega
  · rename_i mt1 i1 rem1 hrem1 hgt hlt ih
    by_cases hjeq : j = i1
    · subst hjeq
      rw [clear_short_meta_loop_ref_lt _ _ _ _ _ _ (by omega) (by omega)]
      rw [put_i64_ref_same _ _ _ (by omega) (by omega)]
    · exact ih (by omega) (by rw [put_i64_len]; omega) (by omega) (by omega)

private theorem clear_short_meta_len (mt : List Int) :
    aI64VecLenTyped (brotli_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt := by
  unfold brotli_checked_clear_short_meta_typed; dsimp only; split
  · rfl
  · exact clear_short_meta_loop_len mt 0 (aI64VecLenTyped mt) (aI64VecLenTyped mt) _

private theorem clear_short_meta_ref (mt : List Int) (j : Int)
    (hj0 : 0 ≤ j) (hj1 : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (brotli_checked_clear_short_meta_typed mt) j = -1 := by
  unfold brotli_checked_clear_short_meta_typed; dsimp only; split
  · omega
  · exact clear_short_meta_loop_ref_range mt 0 (aI64VecLenTyped mt) (aI64VecLenTyped mt) j _
      (by omega) (by omega) (by omega) hj0 hj1

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (brotli_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold brotli_checked_meta_write_typed; split
  · exact clear_short_meta_len mt
  · repeat rw [put_i64_len]

private theorem meta_fail_len (mt : List Int) (e : Int) :
    aI64VecLenTyped (brotli_checked_meta_fail_typed mt e) = aI64VecLenTyped mt := by
  unfold brotli_checked_meta_fail_typed
  exact meta_write_len mt _ _ _ _ _ _ _ _ _ _

private theorem meta_write_eq_of_args (mt : List Int)
    {a0 b0 a1 b1 a2 b2 a3 b3 a4 b4 a5 b5 a6 b6 a7 b7 a8 b8 a9 b9 : Int}
    (h0 : a0 = b0) (h1 : a1 = b1) (h2 : a2 = b2) (h3 : a3 = b3) (h4 : a4 = b4)
    (h5 : a5 = b5) (h6 : a6 = b6) (h7 : a7 = b7) (h8 : a8 = b8) (h9 : a9 = b9) :
    brotli_checked_meta_write_typed mt a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 =
    brotli_checked_meta_write_typed mt b0 b1 b2 b3 b4 b5 b6 b7 b8 b9 := by
  subst h0 h1 h2 h3 h4 h5 h6 h7 h8 h9; rfl

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (brotli_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold brotli_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_write_get (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    brotli_checked_get_i64_typed
      (brotli_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  rw [get_i64_in_bounds _ i hi0 (by rw [meta_write_len]; omega)]
  exact meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i hi0 hi1

private theorem meta_write_get0 (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    brotli_checked_get_i64_typed (brotli_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) 0 = s0 :=
  meta_write_get mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)

private theorem meta_write_get1 (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    brotli_checked_get_i64_typed (brotli_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) 1 = s1 :=
  meta_write_get mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 1 (by omega) (by omega)

private theorem meta_write_get2 (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    brotli_checked_get_i64_typed (brotli_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) 2 = s2 :=
  meta_write_get mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 2 (by omega) (by omega)

private theorem meta_write_get3 (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    brotli_checked_get_i64_typed (brotli_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) 3 = s3 :=
  meta_write_get mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 3 (by omega) (by omega)

private theorem meta_write_get5 (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    brotli_checked_get_i64_typed (brotli_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) 5 = s5 :=
  meta_write_get mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 5 (by omega) (by omega)

private theorem meta_write_get6 (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    brotli_checked_get_i64_typed (brotli_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) 6 = s6 :=
  meta_write_get mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 6 (by omega) (by omega)

private theorem meta_write_get9 (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    brotli_checked_get_i64_typed (brotli_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) 9 = s9 :=
  meta_write_get mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 9 (by omega) (by omega)

private theorem meta_fail_rc (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    brotli_checked_brotli_meta_rc_typed (brotli_checked_meta_fail_typed mt e) = e := by
  rw [meta_rc_in_bounds _ (by rw [meta_fail_len]; exact hm)]
  unfold brotli_checked_meta_fail_typed
  rw [meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) 0 (by omega) (by omega)]
  rfl

private theorem meta_fail_ref_hi (mt : List Int) (e j : Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (hj1 : 1 ≤ j) (hj10 : j < 10) :
    aI64VecRefTyped (brotli_checked_meta_fail_typed mt e) j = -1 := by
  unfold brotli_checked_meta_fail_typed
  rw [meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) j (by omega) hj10]
  simp only [show j ≠ 0 by omega, ↓reduceIte, ite_self]

private theorem check_span_iff (n pos k : Int) :
    brotli_checked_check_span_typed n pos k = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ k ∧ k ≤ n - pos := by
  unfold brotli_checked_check_span_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]; omega

private theorem fxWrap_of_bounds {n : Int} (h1 : -aFxHalf ≤ n) (h2 : n < aFxHalf) :
    aFxWrap n = n := by
  simp only [aFxWrap, aFxModVal, aFxHalf] at *
  by_cases hn : 0 ≤ n
  · have hm : Int.emod n 2305843009213693952 = n := Int.emod_eq_of_lt hn (by omega)
    rw [hm]; split <;> omega
  · have hm : Int.emod n 2305843009213693952 = n + 2305843009213693952 := by
      have ha : Int.emod (n + 2305843009213693952) 2305843009213693952 =
          Int.emod n 2305843009213693952 := Int.add_emod_right n 2305843009213693952
      rw [← ha]; exact Int.emod_eq_of_lt (by omega) (by omega)
    rw [hm]; split <;> omega

private theorem fxAdd_of_bounds {a b : Int} (ha0 : 0 ≤ a) (hb0 : 0 ≤ b)
    (hab : a + b < aFxHalf) : aFxAddInt a b = a + b := by
  unfold aFxAddInt
  have hwa : aFxWrap a = a := fxWrap_of_bounds (by unfold aFxHalf at *; omega) (by unfold aFxHalf at *; omega)
  have hwb : aFxWrap b = b := fxWrap_of_bounds (by unfold aFxHalf at *; omega) (by unfold aFxHalf at *; omega)
  rw [hwa, hwb]
  exact fxWrap_of_bounds (by unfold aFxHalf at *; omega) hab

private theorem fxSub_of_bounds {a b : Int} (ha0 : 0 ≤ a) (ha1 : a < aFxHalf)
    (hb0 : 0 ≤ b) (hb1 : b ≤ a) : aFxSubInt a b = a - b := by
  unfold aFxSubInt
  have hwa : aFxWrap a = a := fxWrap_of_bounds (by unfold aFxHalf; omega) ha1
  have hwb : aFxWrap b = b := fxWrap_of_bounds (by unfold aFxHalf; omega) (by omega)
  rw [hwa, hwb]
  exact fxWrap_of_bounds (by unfold aFxHalf; omega) (by omega)

private theorem fxShl3_of_bounds {x : Int} (hx0 : 0 ≤ x) (hx1 : x ≤ 144115188075855871) :
    aFxShlInt x 3 = x * 8 := by
  unfold aFxShlInt
  have h3 : aFxWrap 3 = 3 := fxWrap_of_bounds (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)
  have hm : Int.emod x aFxModVal = x := Int.emod_eq_of_lt hx0 (by unfold aFxModVal; omega)
  rw [h3, hm]
  have hs : (Int.emod 3 64).toNat = 3 := by decide
  rw [hs]; dsimp only
  rw [Nat.shiftLeft_eq]
  have hmul : Int.ofNat (x.toNat * 2 ^ 3) = x * 8 := by
    rw [Int.ofNat_eq_natCast, Int.natCast_mul, Int.toNat_of_nonneg hx0]; rfl
  rw [hmul]
  exact fxWrap_of_bounds (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)

private theorem fxShr3_of_bounds {x : Int} (hx0 : 0 ≤ x) (hx1 : x < aFxHalf) :
    aFxShrInt x 3 = x / 8 := by
  unfold aFxShrInt
  have h3 : aFxWrap 3 = 3 := fxWrap_of_bounds (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)
  have hwx : aFxWrap x = x := fxWrap_of_bounds (by unfold aFxHalf; omega) hx1
  rw [h3, hwx]
  have hs : (Int.emod 3 64).toNat = 3 := by decide
  rw [hs]; dsimp only
  have hf : Int.fdiv x ((2 : Int) ^ 3) = x / 8 := by
    simp [Int.fdiv_eq_ediv]
  rw [hf]
  exact fxWrap_of_bounds (by unfold aFxHalf; omega) (by unfold aFxHalf at hx1 ⊢; omega)

private theorem fxAnd7_of_bounds {x : Int} (hx0 : 0 ≤ x) (hx1 : x < aFxHalf) :
    aFxAndInt x 7 = x % 8 := by
  unfold aFxAndInt
  have hmx : Int.emod x aFxModVal = x := Int.emod_eq_of_lt hx0 (by unfold aFxModVal aFxHalf at *; omega)
  have hm7 : Int.emod 7 aFxModVal = 7 := by decide
  rw [hmx, hm7]
  have h7 : (7 : Int).toNat = 2 ^ 3 - 1 := by decide
  rw [h7, Nat.and_two_pow_sub_one_eq_mod]
  have hmod : Int.ofNat (x.toNat % 2 ^ 3) = x % 8 := by
    rw [Int.ofNat_eq_natCast, Int.natCast_emod, Int.toNat_of_nonneg hx0]; rfl
  rw [hmod]
  exact fxWrap_of_bounds (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)

private theorem pow2_int_bounds (k : Nat) (hk : k ≤ 24) :
    1 ≤ (2 : Int) ^ k ∧ (2 : Int) ^ k ≤ 16777216 := by
  have h1 : 1 ≤ 2 ^ k := Nat.one_le_pow k 2 (by omega)
  have h2 : 2 ^ k ≤ 2 ^ 24 := Nat.pow_le_pow_right (by omega) hk
  have hcast : ((2 ^ k : Nat) : Int) = (2 : Int) ^ k := by simp
  rw [← hcast]
  exact ⟨Int.ofNat_le.mpr h1, Int.ofNat_le.mpr (Nat.le_trans h2 (by decide))⟩

private theorem fxShl_small {x s : Int} (hx0 : 0 ≤ x) (hx1 : x ≤ 255)
    (hs0 : 0 ≤ s) (hs1 : s ≤ 24) :
    aFxShlInt x s = x * (2 : Int) ^ s.toNat := by
  unfold aFxShlInt
  have hws : aFxWrap s = s := fxWrap_of_bounds (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)
  have hmx : Int.emod x aFxModVal = x := Int.emod_eq_of_lt hx0 (by unfold aFxModVal; omega)
  have hms : Int.emod s 64 = s := Int.emod_eq_of_lt hs0 (by omega)
  rw [hws, hmx, hms]; dsimp only
  rw [Nat.shiftLeft_eq]
  have ⟨hpow_lo, hpow_hi⟩ := pow2_int_bounds s.toNat (by omega)
  have hmul : Int.ofNat (x.toNat * 2 ^ s.toNat) = x * (2 : Int) ^ s.toNat := by
    rw [Int.ofNat_eq_natCast, Int.natCast_mul, Int.toNat_of_nonneg hx0]; simp
  rw [hmul]
  have hprod_lo : 0 ≤ x * (2 : Int) ^ s.toNat := Int.mul_nonneg hx0 (by omega)
  have hprod_hi : x * (2 : Int) ^ s.toNat ≤ 255 * 16777216 :=
    Int.mul_le_mul hx1 hpow_hi (by omega) (by omega)
  exact fxWrap_of_bounds (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)

private theorem fxAnd_mask_bounds (v : Int) (k : Nat) (hk : k ≤ 24) :
    0 ≤ aFxAndInt v ((2 : Int) ^ k - 1) ∧ aFxAndInt v ((2 : Int) ^ k - 1) < (2 : Int) ^ k := by
  have ⟨hpow_pos, hpow_hi⟩ := pow2_int_bounds k hk
  unfold aFxAndInt
  have hmk : Int.emod ((2 : Int) ^ k - 1) aFxModVal = (2 : Int) ^ k - 1 :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  rw [hmk]
  have hkn : ((2 : Int) ^ k - 1).toNat = 2 ^ k - 1 := by
    have hcast : ((2 ^ k : Nat) : Int) = (2 : Int) ^ k := by simp
    omega
  rw [hkn, Nat.and_two_pow_sub_one_eq_mod]
  have hpow_nat_pos : 0 < 2 ^ k := Nat.one_le_pow k 2 (by omega)
  have hmod_lt : (Int.emod v aFxModVal).toNat % 2 ^ k < 2 ^ k := Nat.mod_lt _ hpow_nat_pos
  have hpn : ((2 ^ k : Nat) : Int) = (2 : Int) ^ k := by simp
  have hmod_int_lt : Int.ofNat ((Int.emod v aFxModVal).toNat % 2 ^ k) < (2 : Int) ^ k := by
    rw [Int.ofNat_eq_natCast, ← hpn]; exact Int.ofNat_lt.mpr hmod_lt
  have hmod_int_nn : 0 ≤ Int.ofNat ((Int.emod v aFxModVal).toNat % 2 ^ k) := by
    rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _
  rw [fxWrap_of_bounds (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)]
  exact ⟨hmod_int_nn, hmod_int_lt⟩

private theorem read_bits_bounds (buf : List Int) (bp nbits : Int)
    (hn1 : 1 ≤ nbits) (hn24 : nbits ≤ 24) :
    0 ≤ brotli_checked_read_bits_typed buf bp nbits ∧
      brotli_checked_read_bits_typed buf bp nbits < (2 : Int) ^ nbits.toNat := by
  unfold brotli_checked_read_bits_typed
  dsimp only
  have hshl1 : aFxShlInt 1 nbits = (2 : Int) ^ nbits.toNat := by
    rw [fxShl_small (by omega) (by omega) (by omega) hn24]; omega
  have ⟨hpow_pos, hpow_hi⟩ := pow2_int_bounds nbits.toNat (by omega)
  have hmask : aFxSubInt (aFxShlInt 1 nbits) 1 = (2 : Int) ^ nbits.toNat - 1 := by
    rw [hshl1]
    exact fxSub_of_bounds (by omega) (by unfold aFxHalf; omega) (by omega) hpow_pos
  rw [hmask]
  exact fxAnd_mask_bounds _ nbits.toNat (by omega)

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
    brotli_checked_get_u8_typed (sparseBuf n f) j = f j.toNat := by
  unfold brotli_checked_get_u8_typed sparseBuf aU8VecLenTyped aU8VecRefTyped aU8Wrap
  have hspec := Classical.choose_spec (sparseBuf_exists n f)
  rw [hspec.1]
  have hcond : ((decide (j ≥ 0)) && (decide (j < Int.ofNat n))) = true := by
    rw [Int.ofNat_eq_natCast]
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hcond, ↓reduceDIte, show ¬ (j < 0) by omega, ↓reduceIte,
             hspec.2 j.toNat (by omega), Option.getD_some]
  omega

private theorem sparseBuf_get_oob (n : Nat) (f : Nat → Int) (j : Int)
    (hoob : j < 0 ∨ (n : Int) ≤ j) :
    brotli_checked_get_u8_typed (sparseBuf n f) j = 0 := by
  unfold brotli_checked_get_u8_typed
  rw [sparseBuf_len]
  have hcond : ((decide (j ≥ 0)) && (decide (j < (n : Int)))) = false := by
    simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [hcond, Bool.false_eq_true, ↓reduceDIte]

private theorem dirtyMeta_exists :
    ∃ xs : List Int, xs.length = 10 := ⟨List.replicate 10 99, by simp⟩

private noncomputable def dirtyMeta : List Int :=
  Classical.choose dirtyMeta_exists

private theorem dirtyMeta_len : aI64VecLenTyped dirtyMeta = 10 := by
  unfold aI64VecLenTyped dirtyMeta
  rw [Classical.choose_spec dirtyMeta_exists]; rfl

/-! ## Section 2: Universal Theorems (1..22) -/

/-- 1. Flag constants (`0, 1, 2, 4, 8, 16`), `brotli-flags-valid?` iff `0 <= flags <= 31`,
    and exact `flag-set?` decoding for known and unknown flag bits. -/
theorem brotli_flag_constants_and_valid_iff (flags bit : Int) :
    brotli_checked_br_flag_none_typed = 0 ∧
    brotli_checked_br_flag_forbid_metadata_typed = 1 ∧
    brotli_checked_br_flag_forbid_compressed_typed = 2 ∧
    brotli_checked_br_flag_forbid_trailing_typed = 4 ∧
    brotli_checked_br_flag_limit_wbits_16_typed = 8 ∧
    brotli_checked_br_flag_require_nonempty_typed = 16 ∧
    (brotli_checked_brotli_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 31) ∧
    (brotli_checked_flag_set_p_typed flags 1 = true ↔ Int.fmod flags 2 = 1) ∧
    (brotli_checked_flag_set_p_typed flags 2 = true ↔ Int.fmod (Int.fdiv flags 2) 2 = 1) ∧
    (brotli_checked_flag_set_p_typed flags 4 = true ↔ Int.fmod (Int.fdiv flags 4) 2 = 1) ∧
    (brotli_checked_flag_set_p_typed flags 8 = true ↔ Int.fmod (Int.fdiv flags 8) 2 = 1) ∧
    (brotli_checked_flag_set_p_typed flags 16 = true ↔ Int.fmod (Int.fdiv flags 16) 2 = 1) ∧
    (bit ≠ 1 → bit ≠ 2 → bit ≠ 4 → bit ≠ 8 → bit ≠ 16 →
      brotli_checked_flag_set_p_typed flags bit = false) := by
  refine ⟨rfl, rfl, rfl, rfl, rfl, rfl, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold brotli_checked_brotli_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
  · unfold brotli_checked_flag_set_p_typed; simp only [↓reduceDIte, decide_eq_true_eq]
  · unfold brotli_checked_flag_set_p_typed
    simp only [show (2 : Int) ≠ 1 by omega, ↓reduceDIte, decide_eq_true_eq]
  · unfold brotli_checked_flag_set_p_typed
    simp only [show (4 : Int) ≠ 1 by omega, show (4 : Int) ≠ 2 by omega, ↓reduceDIte, decide_eq_true_eq]
  · unfold brotli_checked_flag_set_p_typed
    simp only [show (8 : Int) ≠ 1 by omega, show (8 : Int) ≠ 2 by omega,
               show (8 : Int) ≠ 4 by omega, ↓reduceDIte, decide_eq_true_eq]
  · unfold brotli_checked_flag_set_p_typed
    simp only [show (16 : Int) ≠ 1 by omega, show (16 : Int) ≠ 2 by omega,
               show (16 : Int) ≠ 4 by omega, show (16 : Int) ≠ 8 by omega,
               ↓reduceDIte, decide_eq_true_eq]
  · intro h1 h2 h4 h8 h16
    unfold brotli_checked_flag_set_p_typed
    simp only [h1, h2, h4, h8, h16, ↓reduceDIte]

/-- 2. Overflow-free `check-span`, total bounds-checked `get-u8`/`put-u8`/`get-i64`/`put-i64`,
    and `brotli-meta-new` initialization (`10` slots all `-1`, `rc = -1`). -/
theorem brotli_check_span_and_bounds_safety (n pos k i b v : Int) (buf mt : List Int) :
    (brotli_checked_check_span_typed n pos k = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ k ∧ k ≤ n - pos) ∧
    (0 ≤ brotli_checked_get_u8_typed buf i ∧ brotli_checked_get_u8_typed buf i ≤ 255) ∧
    ((i < 0 ∨ aU8VecLenTyped buf ≤ i) → brotli_checked_get_u8_typed buf i = 0) ∧
    aU8VecLenTyped (brotli_checked_put_u8_typed buf i b) = aU8VecLenTyped buf ∧
    ((i < 0 ∨ aU8VecLenTyped buf ≤ i ∨ b < 0 ∨ 255 < b) →
      brotli_checked_put_u8_typed buf i b = buf) ∧
    ((i < 0 ∨ aI64VecLenTyped mt ≤ i) → brotli_checked_get_i64_typed mt i = -1) ∧
    aI64VecLenTyped (brotli_checked_put_i64_typed mt i v) = aI64VecLenTyped mt ∧
    ((i < 0 ∨ aI64VecLenTyped mt ≤ i) → brotli_checked_put_i64_typed mt i v = mt) ∧
    aI64VecLenTyped brotli_checked_brotli_meta_new_typed = 10 ∧
    brotli_checked_brotli_meta_rc_typed brotli_checked_brotli_meta_new_typed = -1 := by
  refine ⟨?_, get_u8_bounds buf i, ?_, put_u8_len buf i b, ?_, ?_,
          put_i64_len mt i v, ?_, rfl, rfl⟩
  · unfold brotli_checked_check_span_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  · intro hoob; unfold brotli_checked_get_u8_typed
    have hc : ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped buf))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
  · intro hoob; unfold brotli_checked_put_u8_typed
    have hc : ((((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped buf))) &&
                (decide (b ≥ 0))) && (decide (b ≤ 255))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
  · intro hoob; unfold brotli_checked_get_i64_typed
    have hc : ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
  · intro hoob; unfold brotli_checked_put_i64_typed
    have hc : ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]

/-- 3. `clear-short-meta` clears every slot `0..len(mt)-1` to `-1` while preserving length;
    `meta-write` and `meta-fail` overwrite all 10 slots cleanly on `len(mt) >= 10` and clear
    short `< 10`-slot buffers without leaving stale values. -/
theorem brotli_clear_short_meta_and_meta_fail (mt : List Int) (e j : Int)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (brotli_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt ∧
    (0 ≤ j → j < aI64VecLenTyped mt →
      aI64VecRefTyped (brotli_checked_clear_short_meta_typed mt) j = -1) ∧
    (aI64VecLenTyped mt < 10 →
      brotli_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 =
        brotli_checked_clear_short_meta_typed mt ∧
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = -1) ∧
    (10 ≤ aI64VecLenTyped mt →
      brotli_checked_brotli_meta_rc_typed (brotli_checked_meta_fail_typed mt e) = e ∧
      (1 ≤ j → j < 10 → aI64VecRefTyped (brotli_checked_meta_fail_typed mt e) j = -1)) := by
  refine ⟨clear_short_meta_len mt, ?_, ?_, ?_⟩
  · intro hj0 hj1
    have hloop_ref : ∀ (m : List Int) (i n rem : Int) (hrem : rem ≥ 0),
        0 ≤ i → n ≤ aI64VecLenTyped m → n - i ≤ rem → i ≤ j → j < n →
        aI64VecRefTyped (brotli_checked_clear_short_meta_loop_typed m i n rem hrem) j = -1 := by
      intro m i n rem hrem
      fun_induction brotli_checked_clear_short_meta_loop_typed m i n rem hrem
      · intro _ _ _ _ _; omega
      · intro _ _ _ _ _; omega
      · rename_i mt1 i1 rem1 hrem1 hgt hlt ih
        intro hi0 hn hremn hji hjn
        by_cases hjeq : j = i1
        · subst hjeq
          rw [clear_short_meta_loop_ref_lt _ _ _ _ _ _ (by omega) (by omega),
              put_i64_ref_same _ _ _ (by omega) (by omega)]
        · exact ih (by omega) (by rw [put_i64_len]; omega) (by omega) (by omega) hjn
    unfold brotli_checked_clear_short_meta_typed; dsimp only; split
    · omega
    · exact hloop_ref mt 0 (aI64VecLenTyped mt) (aI64VecLenTyped mt) _
        (by omega) (by omega) (by omega) hj0 hj1
  · intro hlt
    have hmw : brotli_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 =
        brotli_checked_clear_short_meta_typed mt := by
      unfold brotli_checked_meta_write_typed; simp only [hlt, ↓reduceDIte]
    refine ⟨hmw, ?_⟩
    rw [hmw]; unfold brotli_checked_brotli_meta_rc_typed
    rw [clear_short_meta_len]; simp only [hlt, ↓reduceDIte]
  · intro hge
    refine ⟨meta_fail_rc mt e hge, ?_⟩
    intro hj1 hj10
    unfold brotli_checked_meta_fail_typed
    rw [meta_write_ref mt hge e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) j (by omega) hj10]
    simp only [show j ≠ 0 by omega, ↓reduceIte, ite_self]

/-- 4. Universal argument guard and empty-stream rejection in `brotli-validate-into`:
    any invalid `meta` length, `flags`, `max-wbits`, `max-uncomp`, `max-blocks`, slice span,
    or bit-offset overflow guard returns `meta-fail mt -1`; valid args with `slen = 0` return
    `meta-fail mt -2`. -/
theorem brotli_validate_into_bad_args_and_empty (buf mt : List Int)
    (off slen flags max_wbits max_uncomp max_blocks : Int) :
    ((aI64VecLenTyped mt < 10 ∨
      brotli_checked_brotli_flags_valid_p_typed flags = false ∨
      max_wbits < 10 ∨ max_wbits > 24 ∨ max_uncomp < 0 ∨ max_blocks ≤ 0 ∨
      brotli_checked_check_span_typed (aU8VecLenTyped buf) off slen = false ∨
      off + slen > 144115188075855871) →
      brotli_checked_brotli_validate_into_typed buf off slen flags max_wbits max_uncomp max_blocks mt =
        brotli_checked_meta_fail_typed mt (-1)) ∧
    ((10 ≤ aI64VecLenTyped mt ∧
      brotli_checked_brotli_flags_valid_p_typed flags = true ∧
      10 ≤ max_wbits ∧ max_wbits ≤ 24 ∧ 0 ≤ max_uncomp ∧ 0 < max_blocks ∧
      brotli_checked_check_span_typed (aU8VecLenTyped buf) off 0 = true ∧
      off ≤ 144115188075855871) →
      brotli_checked_brotli_validate_into_typed buf off 0 flags max_wbits max_uncomp max_blocks mt =
        brotli_checked_meta_fail_typed mt (-2) ∧
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_brotli_validate_into_typed buf off 0 flags max_wbits max_uncomp max_blocks mt) = -2) := by
  constructor
  · intro hbad
    unfold brotli_checked_brotli_validate_into_typed
    have hcond :
        (if _h : aI64VecLenTyped mt < 10 then true
         else if _h : !brotli_checked_brotli_flags_valid_p_typed flags then true
         else if _h : max_wbits < 10 then true
         else if _h : max_wbits > 24 then true
         else if _h : max_uncomp < 0 then true
         else if _h : max_blocks ≤ 0 then true
         else if _h : !brotli_checked_check_span_typed (aU8VecLenTyped buf) off slen then true
         else decide (off + slen > 144115188075855871)) = true := by
      rcases hbad with h | h | h | h | h | h | h | h
      · simp only [h, ↓reduceDIte]
      · split; · rfl
        simp only [h, Bool.not_false, ↓reduceDIte]
      · repeat (first | rfl | (split; · rfl) | (rename_i hne; exact absurd h hne))
      · repeat (first | rfl | (split; · rfl) | (rename_i hne; exact absurd h hne))
      · repeat (first | rfl | (split; · rfl) | (rename_i hne; exact absurd h hne))
      · repeat (first | rfl | (split; · rfl) | (rename_i hne; exact absurd h hne))
      · split; · rfl
        split; · rfl
        split; · rfl
        split; · rfl
        split; · rfl
        split; · rfl
        simp only [h, Bool.not_false, ↓reduceDIte]
      · repeat (first | rfl | (split; · rfl) | exact decide_eq_true h)
    simp only [hcond, ↓reduceDIte]
  · intro ⟨hmt, hfl, hwb0, hwb1, hmu, hmb, hsp, hoff⟩
    have hres :
        brotli_checked_brotli_validate_into_typed buf off 0 flags max_wbits max_uncomp max_blocks mt =
          brotli_checked_meta_fail_typed mt (-2) := by
      unfold brotli_checked_brotli_validate_into_typed
      simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hfl, Bool.not_true,
                 show ¬ (max_wbits < 10) by omega, show ¬ (max_wbits > 24) by omega,
                 show ¬ (max_uncomp < 0) by omega, show ¬ (max_blocks ≤ 0) by omega,
                 hsp, show ¬ (off + 0 > 144115188075855871) by omega,
                 decide_false, Bool.false_eq_true, ↓reduceDIte]
    exact ⟨hres, by rw [hres, meta_fail_rc mt _ hmt]⟩

/-- 5. `brotli-valid?` fails closed (`rc = 0`), `brotli-prefix-valid?` accepts `rc >= 0`,
    `brotli-validate` wiring through `brotli-validate-into` + `brotli-meta-new`, and
    `brotli-err-msg` non-empty total table (including `rc = 1`). -/
theorem brotli_valid_p_iff_validate_zero (buf : List Int) (off slen flags rc : Int) :
    (brotli_checked_brotli_valid_p_typed buf off slen flags = true ↔
      brotli_checked_brotli_validate_typed buf off slen flags 24 1073741824 65536 = 0) ∧
    (brotli_checked_brotli_prefix_valid_p_typed buf off slen flags = true ↔
      brotli_checked_brotli_validate_typed buf off slen flags 24 1073741824 65536 ≥ 0) ∧
    brotli_checked_brotli_validate_typed buf off slen flags 24 1073741824 65536 =
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_brotli_validate_into_typed buf off slen flags 24 1073741824 65536
          brotli_checked_brotli_meta_new_typed) ∧
    (0 < (brotli_checked_brotli_err_msg_typed rc).length) ∧
    brotli_checked_brotli_err_msg_typed 1 ≠ brotli_checked_brotli_err_msg_typed 0 ∧
    brotli_checked_brotli_err_msg_typed 0 ≠ brotli_checked_brotli_err_msg_typed (-1) ∧
    brotli_checked_brotli_err_msg_typed (-12) ≠ brotli_checked_brotli_err_msg_typed (-99) ∧
    let msg := brotli_checked_brotli_err_msg_typed
    msg 1 = "brotli: ok (prefix-only: stopped at compressed meta-block)".toUTF8.data.toList ∧
    msg 0 = "brotli: ok".toUTF8.data.toList ∧
    msg (-1) = "brotli: bad args, slice, flags, caps, or short meta".toUTF8.data.toList ∧
    msg (-2) = "brotli: truncated stream or payload".toUTF8.data.toList ∧
    msg (-3) = "brotli: invalid or forbidden WBITS window size".toUTF8.data.toList ∧
    msg (-4) = "brotli: non-canonical MLEN/MSKIPLEN or reserved metadata bit".toUTF8.data.toList ∧
    msg (-5) = "brotli: non-zero byte-alignment padding bits".toUTF8.data.toList ∧
    msg (-6) = "brotli: meta-block count cap exceeded".toUTF8.data.toList ∧
    msg (-7) = "brotli: metadata block forbidden by policy".toUTF8.data.toList ∧
    msg (-8) = "brotli: compressed meta-block forbidden by policy".toUTF8.data.toList ∧
    msg (-9) = "brotli: empty uncompressed stream forbidden by policy".toUTF8.data.toList ∧
    msg (-10) = "brotli: trailing bytes forbidden by policy".toUTF8.data.toList ∧
    msg (-11) = "brotli: uncompressed size cap exceeded (decompression bomb)".toUTF8.data.toList ∧
    msg (-12) = "brotli: invalid encoder arguments or destination too small".toUTF8.data.toList ∧
    msg (-99) = "brotli: unknown error".toUTF8.data.toList := by
  refine ⟨?_, ?_, rfl, ?_, by decide, by decide, by decide, by decide +kernel⟩
  · unfold brotli_checked_brotli_valid_p_typed; simp only [decide_eq_true_eq]
  · unfold brotli_checked_brotli_prefix_valid_p_typed; simp only [decide_eq_true_eq]
  · unfold brotli_checked_brotli_err_msg_typed
    by_cases hp1 : rc = 1; · simp only [hp1, ↓reduceDIte]; decide
    simp only [hp1, ↓reduceDIte]
    by_cases h0 : rc = 0; · simp only [h0, ↓reduceDIte]; decide
    simp only [h0, ↓reduceDIte]
    by_cases h1 : rc = -1; · simp only [h1, ↓reduceDIte]; decide
    simp only [h1, ↓reduceDIte]
    by_cases h2 : rc = -2; · simp only [h2, ↓reduceDIte]; decide
    simp only [h2, ↓reduceDIte]
    by_cases h3 : rc = -3; · simp only [h3, ↓reduceDIte]; decide
    simp only [h3, ↓reduceDIte]
    by_cases h4 : rc = -4; · simp only [h4, ↓reduceDIte]; decide
    simp only [h4, ↓reduceDIte]
    by_cases h5 : rc = -5; · simp only [h5, ↓reduceDIte]; decide
    simp only [h5, ↓reduceDIte]
    by_cases h6 : rc = -6; · simp only [h6, ↓reduceDIte]; decide
    simp only [h6, ↓reduceDIte]
    by_cases h7 : rc = -7; · simp only [h7, ↓reduceDIte]; decide
    simp only [h7, ↓reduceDIte]
    by_cases h8 : rc = -8; · simp only [h8, ↓reduceDIte]; decide
    simp only [h8, ↓reduceDIte]
    by_cases h9 : rc = -9; · simp only [h9, ↓reduceDIte]; decide
    simp only [h9, ↓reduceDIte]
    by_cases h10 : rc = -10; · simp only [h10, ↓reduceDIte]; decide
    simp only [h10, ↓reduceDIte]
    by_cases h11 : rc = -11; · simp only [h11, ↓reduceDIte]; decide
    simp only [h11, ↓reduceDIte]
    by_cases h12 : rc = -12; · simp only [h12, ↓reduceDIte]; decide
    simp only [h12, ↓reduceDIte]; decide

/-- 6. RFC 7932 section 9.1 `WBITS` prefix decoding exact table (`10..24`), reserved code
    `0x11` rejection (`-3`), truncation (`-2`), bit width (`1/4/7`), and range invariant. -/
theorem brotli_wbits_decode_exact_table (buf : List Int) (bp end_bit : Int) :
    ((end_bit - bp < 1) → brotli_checked_decode_wbits_val_typed buf bp end_bit = -2) ∧
    ((1 ≤ end_bit - bp ∧ brotli_checked_read_bits_typed buf bp 1 = 0) →
      brotli_checked_decode_wbits_val_typed buf bp end_bit = 16 ∧
      brotli_checked_decode_wbits_bits_typed buf bp = 1) ∧
    ((4 ≤ end_bit - bp ∧ brotli_checked_read_bits_typed buf bp 1 ≠ 0 ∧
      brotli_checked_read_bits_typed buf (bp + 1) 3 ≠ 0) →
      brotli_checked_decode_wbits_val_typed buf bp end_bit =
        17 + brotli_checked_read_bits_typed buf (bp + 1) 3 ∧
      brotli_checked_decode_wbits_bits_typed buf bp = 4) ∧
    ((7 ≤ end_bit - bp ∧ brotli_checked_read_bits_typed buf bp 1 ≠ 0 ∧
      brotli_checked_read_bits_typed buf (bp + 1) 3 = 0 ∧
      brotli_checked_read_bits_typed buf (bp + 4) 3 = 0) →
      brotli_checked_decode_wbits_val_typed buf bp end_bit = 17 ∧
      brotli_checked_decode_wbits_bits_typed buf bp = 7) ∧
    ((7 ≤ end_bit - bp ∧ brotli_checked_read_bits_typed buf bp 1 ≠ 0 ∧
      brotli_checked_read_bits_typed buf (bp + 1) 3 = 0 ∧
      brotli_checked_read_bits_typed buf (bp + 4) 3 = 1) →
      brotli_checked_decode_wbits_val_typed buf bp end_bit = -3) ∧
    ((7 ≤ end_bit - bp ∧ brotli_checked_read_bits_typed buf bp 1 ≠ 0 ∧
      brotli_checked_read_bits_typed buf (bp + 1) 3 = 0 ∧
      2 ≤ brotli_checked_read_bits_typed buf (bp + 4) 3) →
      brotli_checked_decode_wbits_val_typed buf bp end_bit =
        8 + brotli_checked_read_bits_typed buf (bp + 4) 3 ∧
      brotli_checked_decode_wbits_bits_typed buf bp = 7) ∧
    (0 ≤ brotli_checked_decode_wbits_val_typed buf bp end_bit →
      10 ≤ brotli_checked_decode_wbits_val_typed buf bp end_bit ∧
      brotli_checked_decode_wbits_val_typed buf bp end_bit ≤ 24) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro h; unfold brotli_checked_decode_wbits_val_typed; simp only [h, ↓reduceDIte]
  · intro ⟨h1, hb0⟩
    unfold brotli_checked_decode_wbits_val_typed brotli_checked_decode_wbits_bits_typed
    simp only [show ¬ (end_bit - bp < 1) by omega, hb0, ↓reduceDIte, and_self]
  · intro ⟨h4, hb0, hb1⟩
    unfold brotli_checked_decode_wbits_val_typed brotli_checked_decode_wbits_bits_typed
    simp only [show ¬ (end_bit - bp < 1) by omega, hb0,
               show ¬ (end_bit - bp < 4) by omega, hb1,
               decide_false, Bool.not_false, ↓reduceDIte, and_self]
  · intro ⟨h7, hb0, hb1, hb2⟩
    unfold brotli_checked_decode_wbits_val_typed brotli_checked_decode_wbits_bits_typed
    simp only [show ¬ (end_bit - bp < 1) by omega, hb0,
               show ¬ (end_bit - bp < 4) by omega, hb1,
               decide_true, Bool.not_true, Bool.false_eq_true,
               show ¬ (end_bit - bp < 7) by omega, hb2, ↓reduceDIte, and_self]
  · intro ⟨h7, hb0, hb1, hb2⟩
    unfold brotli_checked_decode_wbits_val_typed
    simp only [show ¬ (end_bit - bp < 1) by omega, hb0,
               show ¬ (end_bit - bp < 4) by omega, hb1,
               decide_true, Bool.not_true, Bool.false_eq_true,
               show ¬ (end_bit - bp < 7) by omega, hb2,
               show (1 : Int) ≠ 0 by omega, ↓reduceDIte]
  · intro ⟨h7, hb0, hb1, hb2⟩
    unfold brotli_checked_decode_wbits_val_typed brotli_checked_decode_wbits_bits_typed
    simp only [show ¬ (end_bit - bp < 1) by omega, hb0,
               show ¬ (end_bit - bp < 4) by omega, hb1,
               decide_true, Bool.not_true, Bool.false_eq_true,
               show ¬ (end_bit - bp < 7) by omega,
               show brotli_checked_read_bits_typed buf (bp + 4) 3 ≠ 0 by omega,
               show brotli_checked_read_bits_typed buf (bp + 4) 3 ≠ 1 by omega,
               ↓reduceDIte, and_self]
  · have hb1 := read_bits_bounds buf (bp + 1) 3 (by omega) (by omega)
    have hb2 := read_bits_bounds buf (bp + 4) 3 (by omega) (by omega)
    have h23 : (2 : Int) ^ (3 : Int).toNat = 8 := by decide
    rw [h23] at hb1 hb2
    unfold brotli_checked_decode_wbits_val_typed
    dsimp only
    split; · omega
    split; · intro _; omega
    split; · omega
    split
    · rename_i hne; simp only [Bool.not_eq_true', decide_eq_false_iff_not] at hne; intro _; omega
    split; · omega
    split; · intro _; omega
    split; · omega
    rename_i hne0 hne1; intro _; omega

/-- 7. Top-level `brotli-validate-into` WBITS policy enforcement: reserved/truncated WBITS
    propagates `wb`, `wb > max-wbits` returns `-3`, and `BR-FLAG-LIMIT-WBITS-16` with
    `wb > 16` returns `-3`. -/
theorem brotli_validate_into_wbits_policy_reject (buf mt : List Int)
    (off slen flags max_wbits max_uncomp max_blocks : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt)
    (hfl : brotli_checked_brotli_flags_valid_p_typed flags = true)
    (hwb0 : 10 ≤ max_wbits) (hwb1 : max_wbits ≤ 24)
    (hmu : 0 ≤ max_uncomp) (hmb : 0 < max_blocks)
    (hsp : brotli_checked_check_span_typed (aU8VecLenTyped buf) off slen = true)
    (hlim : off + slen ≤ 144115188075855871) (hslen : 0 < slen) :
    let wb := brotli_checked_decode_wbits_val_typed buf (aFxShlInt off 3)
                (aFxShlInt (aFxAddInt off slen) 3)
    (wb < 0 →
      brotli_checked_brotli_validate_into_typed buf off slen flags max_wbits max_uncomp max_blocks mt =
        brotli_checked_meta_fail_typed mt wb) ∧
    (0 ≤ wb → wb > max_wbits →
      brotli_checked_brotli_validate_into_typed buf off slen flags max_wbits max_uncomp max_blocks mt =
        brotli_checked_meta_fail_typed mt (-3)) ∧
    (0 ≤ wb → wb ≤ max_wbits →
      brotli_checked_flag_set_p_typed flags brotli_checked_br_flag_limit_wbits_16_typed = true →
      wb > 16 →
      brotli_checked_brotli_validate_into_typed buf off slen flags max_wbits max_uncomp max_blocks mt =
        brotli_checked_meta_fail_typed mt (-3)) := by
  dsimp only
  refine ⟨?_, ?_, ?_⟩
  · intro hneg
    unfold brotli_checked_brotli_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hfl, Bool.not_true,
               show ¬ (max_wbits < 10) by omega, show ¬ (max_wbits > 24) by omega,
               show ¬ (max_uncomp < 0) by omega, show ¬ (max_blocks ≤ 0) by omega,
               hsp, show ¬ (off + slen > 144115188075855871) by omega,
               decide_false, Bool.false_eq_true, show slen ≠ 0 by omega, hneg, ↓reduceDIte]
  · intro hnonneg hgt
    unfold brotli_checked_brotli_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hfl, Bool.not_true,
               show ¬ (max_wbits < 10) by omega, show ¬ (max_wbits > 24) by omega,
               show ¬ (max_uncomp < 0) by omega, show ¬ (max_blocks ≤ 0) by omega,
               hsp, show ¬ (off + slen > 144115188075855871) by omega,
               decide_false, Bool.false_eq_true, show slen ≠ 0 by omega,
               show ¬ (brotli_checked_decode_wbits_val_typed buf (aFxShlInt off 3)
                         (aFxShlInt (aFxAddInt off slen) 3) < 0) by omega,
               hgt, ↓reduceDIte]
  · intro hnonneg hle hlim16 hgt16
    unfold brotli_checked_brotli_validate_into_typed
    have hfl8 : brotli_checked_flag_set_p_typed flags 8 = true := hlim16
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hfl, Bool.not_true,
               show ¬ (max_wbits < 10) by omega, show ¬ (max_wbits > 24) by omega,
               show ¬ (max_uncomp < 0) by omega, show ¬ (max_blocks ≤ 0) by omega,
               hsp, show ¬ (off + slen > 144115188075855871) by omega,
               decide_false, Bool.false_eq_true, show slen ≠ 0 by omega,
               show ¬ (brotli_checked_decode_wbits_val_typed buf (aFxShlInt off 3)
                         (aFxShlInt (aFxAddInt off slen) 3) < 0) by omega,
               show ¬ (brotli_checked_decode_wbits_val_typed buf (aFxShlInt off 3)
                         (aFxShlInt (aFxAddInt off slen) 3) > max_wbits) by omega,
               hfl8, Bool.true_and, decide_eq_true hgt16, ↓reduceDIte]

/-- 8. Exact RFC 7932 byte-alignment zero-padding verification (`align-zero-byte`):
    already-aligned bitpos returns `bitpos / 8`, zero high bits advance to `bitpos / 8 + 1`,
    any non-zero padding bit returns `-5`. -/
theorem brotli_align_zero_byte_exact (buf : List Int) (bitpos : Int)
    (h0 : 0 ≤ bitpos) (h1 : bitpos < aFxHalf) :
    (bitpos % 8 = 0 →
      brotli_checked_align_zero_byte_typed buf bitpos = bitpos / 8) ∧
    (bitpos % 8 ≠ 0 →
      aFxShrInt (brotli_checked_get_u8_typed buf (bitpos / 8)) (bitpos % 8) = 0 →
      brotli_checked_align_zero_byte_typed buf bitpos = bitpos / 8 + 1) ∧
    (bitpos % 8 ≠ 0 →
      aFxShrInt (brotli_checked_get_u8_typed buf (bitpos / 8)) (bitpos % 8) ≠ 0 →
      brotli_checked_align_zero_byte_typed buf bitpos = -5) := by
  have hbp : aFxShrInt bitpos 3 = bitpos / 8 := fxShr3_of_bounds h0 h1
  have hbo : aFxAndInt bitpos 7 = bitpos % 8 := fxAnd7_of_bounds h0 h1
  refine ⟨?_, ?_, ?_⟩
  · intro hm; unfold brotli_checked_align_zero_byte_typed
    simp only [hbp, hbo, hm, ↓reduceDIte]
  · intro hm hz; unfold brotli_checked_align_zero_byte_typed
    simp only [hbp, hbo, hm, hz, ↓reduceDIte]
  · intro hm hnz; unfold brotli_checked_align_zero_byte_typed
    simp only [hbp, hbo, hm, hnz, ↓reduceDIte]

private theorem varu8_oob_cond_iff (buf : List Int) (bp end_bit : Int) :
    ((((decide (bp < 0)) || (decide (end_bit < bp))) ||
      (decide ((Int.fdiv end_bit 8) > aU8VecLenTyped buf))) ||
     ((decide ((Int.fdiv end_bit 8) = aU8VecLenTyped buf)) &&
      (!(decide ((Int.fmod end_bit 8) = 0))))) = true ↔
    (bp < 0 ∨ end_bit < bp ∨ end_bit > 8 * aU8VecLenTyped buf) := by
  simp only [Bool.or_eq_true, Bool.and_eq_true, Bool.not_eq_true',
             decide_eq_true_eq, decide_eq_false_iff_not]
  constructor
  · intro h
    rcases h with ((h1 | h2) | h3) | ⟨h4, h5⟩
    · exact Or.inl h1
    · exact Or.inr (Or.inl h2)
    · by_cases hneg : bp < 0 ∨ end_bit < bp
      · rcases hneg with h1 | h2
        · exact Or.inl h1
        · exact Or.inr (Or.inl h2)
      · have hdiv : Int.fdiv end_bit 8 = end_bit / 8 := Int.fdiv_eq_ediv_of_nonneg end_bit (by omega)
        rw [hdiv] at h3; exact Or.inr (Or.inr (by omega))
    · by_cases hneg : bp < 0 ∨ end_bit < bp
      · rcases hneg with h1 | h2
        · exact Or.inl h1
        · exact Or.inr (Or.inl h2)
      · have hdiv : Int.fdiv end_bit 8 = end_bit / 8 := Int.fdiv_eq_ediv_of_nonneg end_bit (by omega)
        have hmod : Int.fmod end_bit 8 = end_bit % 8 := Int.fmod_eq_emod_of_nonneg end_bit (by omega)
        rw [hdiv] at h4; rw [hmod] at h5; exact Or.inr (Or.inr (by omega))
  · intro h
    rcases h with h1 | h2 | h3
    · exact Or.inl (Or.inl (Or.inl h1))
    · exact Or.inl (Or.inl (Or.inr h2))
    · by_cases hneg : bp < 0 ∨ end_bit < bp
      · rcases hneg with h1 | h2
        · exact Or.inl (Or.inl (Or.inl h1))
        · exact Or.inl (Or.inl (Or.inr h2))
      · have hdiv : Int.fdiv end_bit 8 = end_bit / 8 := Int.fdiv_eq_ediv_of_nonneg end_bit (by omega)
        have hmod : Int.fmod end_bit 8 = end_bit % 8 := Int.fmod_eq_emod_of_nonneg end_bit (by omega)
        rw [hdiv, hmod]
        by_cases hgt : end_bit / 8 > aU8VecLenTyped buf
        · exact Or.inl (Or.inr hgt)
        · exact Or.inr ⟨by omega, by omega⟩

/-- 9. Exact RFC 7932 section 9.2 `DecodeVarLenUint8` (`varu8-val` & `varu8-bits`)
    across ALL 9 cases (`bit0 = 0`, `bit0 = 1 ∧ nbits = 0`, and `bit0 = 1 ∧ nbits = 1..7`):
    explicit out-of-range bit-bound rejection (`bp < 0`, `end_bit < bp`, or
    `end_bit > 8 * len(buf)` -> `-2`), exact decoded value `(2^nbits) + ext + 1`,
    exact bit width `1` or `4 + nbits`, truncation `-2`, and `1..256` range invariant. -/
theorem brotli_varu8_decode_exact (buf : List Int) (bp end_bit : Int) :
    ((bp < 0 ∨ end_bit < bp ∨ end_bit > 8 * aU8VecLenTyped buf) →
      brotli_checked_varu8_val_typed buf bp end_bit = -2) ∧
    ((end_bit - bp < 1) → brotli_checked_varu8_val_typed buf bp end_bit = -2) ∧
    ((0 ≤ bp ∧ end_bit ≤ 8 * aU8VecLenTyped buf ∧
      1 ≤ end_bit - bp ∧ brotli_checked_read_bits_typed buf bp 1 = 0) →
      brotli_checked_varu8_val_typed buf bp end_bit = 1 ∧
      brotli_checked_varu8_bits_typed buf bp = 1) ∧
    ((0 ≤ bp ∧ end_bit ≤ 8 * aU8VecLenTyped buf ∧
      1 ≤ end_bit - bp ∧ end_bit - bp < 4 ∧ brotli_checked_read_bits_typed buf bp 1 ≠ 0) →
      brotli_checked_varu8_val_typed buf bp end_bit = -2) ∧
    ((0 ≤ bp ∧ end_bit ≤ 8 * aU8VecLenTyped buf ∧
      4 ≤ end_bit - bp ∧ brotli_checked_read_bits_typed buf bp 1 ≠ 0 ∧
      brotli_checked_read_bits_typed buf (bp + 1) 3 = 0) →
      brotli_checked_varu8_val_typed buf bp end_bit = 2 ∧
      brotli_checked_varu8_bits_typed buf bp = 4) ∧
    ((0 ≤ bp ∧ end_bit ≤ 8 * aU8VecLenTyped buf ∧
      4 ≤ end_bit - bp ∧ brotli_checked_read_bits_typed buf bp 1 ≠ 0 ∧
      brotli_checked_read_bits_typed buf (bp + 1) 3 ≠ 0 ∧
      end_bit - bp < 4 + brotli_checked_read_bits_typed buf (bp + 1) 3) →
      brotli_checked_varu8_val_typed buf bp end_bit = -2) ∧
    ((0 ≤ bp ∧ end_bit ≤ 8 * aU8VecLenTyped buf ∧
      4 + brotli_checked_read_bits_typed buf (bp + 1) 3 ≤ end_bit - bp ∧
      brotli_checked_read_bits_typed buf bp 1 ≠ 0 ∧
      brotli_checked_read_bits_typed buf (bp + 1) 3 ≠ 0) →
      let n := brotli_checked_read_bits_typed buf (bp + 1) 3
      brotli_checked_varu8_val_typed buf bp end_bit =
        (2 : Int) ^ n.toNat + brotli_checked_read_bits_typed buf (bp + 4) n + 1 ∧
      brotli_checked_varu8_bits_typed buf bp = 4 + n) ∧
    (0 ≤ brotli_checked_varu8_val_typed buf bp end_bit →
      1 ≤ brotli_checked_varu8_val_typed buf bp end_bit ∧
      brotli_checked_varu8_val_typed buf bp end_bit ≤ 256) := by
  have hn := read_bits_bounds buf (bp + 1) 3 (by omega) (by omega)
  have h23 : (2 : Int) ^ (3 : Int).toNat = 8 := by decide
  rw [h23] at hn
  have hoob_false : (0 ≤ bp ∧ bp ≤ end_bit ∧ end_bit ≤ 8 * aU8VecLenTyped buf) →
      ((((decide (bp < 0)) || (decide (end_bit < bp))) ||
        (decide ((Int.fdiv end_bit 8) > aU8VecLenTyped buf))) ||
       ((decide ((Int.fdiv end_bit 8) = aU8VecLenTyped buf)) &&
        (!(decide ((Int.fmod end_bit 8) = 0))))) = false := by
    intro h
    cases hc : ((((decide (bp < 0)) || (decide (end_bit < bp))) ||
      (decide ((Int.fdiv end_bit 8) > aU8VecLenTyped buf))) ||
     ((decide ((Int.fdiv end_bit 8) = aU8VecLenTyped buf)) &&
      (!(decide ((Int.fmod end_bit 8) = 0)))))
    · rfl
    · have hbad := (varu8_oob_cond_iff buf bp end_bit).mp hc
      omega
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro h
    unfold brotli_checked_varu8_val_typed; dsimp only
    have hc := (varu8_oob_cond_iff buf bp end_bit).mpr h
    simp only [hc, ↓reduceDIte]
  · intro h
    unfold brotli_checked_varu8_val_typed; dsimp only
    split
    · rfl
    · simp only [h, ↓reduceDIte]
  · intro ⟨hbp0, heb, h1, hb0⟩
    unfold brotli_checked_varu8_val_typed brotli_checked_varu8_bits_typed; dsimp only
    have hc := hoob_false ⟨hbp0, by omega, heb⟩
    simp only [hc, Bool.false_eq_true, show ¬ (end_bit - bp < 1) by omega, hb0, ↓reduceDIte, and_self]
  · intro ⟨hbp0, heb, h1, h4, hb0⟩
    unfold brotli_checked_varu8_val_typed; dsimp only
    have hc := hoob_false ⟨hbp0, by omega, heb⟩
    simp only [hc, Bool.false_eq_true, show ¬ (end_bit - bp < 1) by omega, hb0, h4, ↓reduceDIte]
  · intro ⟨hbp0, heb, h4, hb0, hn0⟩
    unfold brotli_checked_varu8_val_typed brotli_checked_varu8_bits_typed; dsimp only
    have hc := hoob_false ⟨hbp0, by omega, heb⟩
    simp only [hc, Bool.false_eq_true, show ¬ (end_bit - bp < 1) by omega, hb0,
               show ¬ (end_bit - bp < 4) by omega, hn0, ↓reduceDIte]
    exact ⟨trivial, rfl⟩
  · intro ⟨hbp0, heb, h4, hb0, hne0, htr⟩
    unfold brotli_checked_varu8_val_typed; dsimp only
    have hc := hoob_false ⟨hbp0, by omega, heb⟩
    simp only [hc, Bool.false_eq_true, show ¬ (end_bit - bp < 1) by omega, hb0,
               show ¬ (end_bit - bp < 4) by omega, hne0, htr, ↓reduceDIte]
  · intro ⟨hbp0, heb, hlen, hb0, hne0⟩
    dsimp only
    unfold brotli_checked_varu8_val_typed brotli_checked_varu8_bits_typed; dsimp only
    have hc := hoob_false ⟨hbp0, by omega, heb⟩
    have hshl : aFxShlInt 1 (brotli_checked_read_bits_typed buf (bp + 1) 3) =
        (2 : Int) ^ (brotli_checked_read_bits_typed buf (bp + 1) 3).toNat := by
      rw [fxShl_small (by omega) (by omega) (by omega) (by omega)]; omega
    simp only [hc, Bool.false_eq_true, show ¬ (end_bit - bp < 1) by omega, hb0,
               show ¬ (end_bit - bp < 4) by omega, hne0,
               show ¬ (end_bit - bp < 4 + brotli_checked_read_bits_typed buf (bp + 1) 3) by omega,
               hshl, ↓reduceDIte, and_self]
  · unfold brotli_checked_varu8_val_typed
    dsimp only
    split; · omega
    split; · omega
    split; · intro _; omega
    split; · omega
    split; · intro _; omega
    split; · omega
    rename_i _ _ _ _ hne0 _
    have hn1 : 1 ≤ brotli_checked_read_bits_typed buf (bp + 1) 3 := by omega
    have hn7 : brotli_checked_read_bits_typed buf (bp + 1) 3 ≤ 7 := by omega
    have hshl : aFxShlInt 1 (brotli_checked_read_bits_typed buf (bp + 1) 3) =
        (2 : Int) ^ (brotli_checked_read_bits_typed buf (bp + 1) 3).toNat := by
      rw [fxShl_small (by omega) (by omega) (by omega) (by omega)]; omega
    have hex := read_bits_bounds buf (bp + 4) (brotli_checked_read_bits_typed buf (bp + 1) 3)
                  hn1 (by omega)
    have hpow_lo : 2 ≤ (2 : Int) ^ (brotli_checked_read_bits_typed buf (bp + 1) 3).toNat := by
      have h1 : 2 ^ 1 ≤ 2 ^ (brotli_checked_read_bits_typed buf (bp + 1) 3).toNat :=
        Nat.pow_le_pow_right (by omega) (by omega)
      have hcast : ((2 ^ (brotli_checked_read_bits_typed buf (bp + 1) 3).toNat : Nat) : Int) =
          (2 : Int) ^ (brotli_checked_read_bits_typed buf (bp + 1) 3).toNat := by simp
      rw [← hcast]; exact Int.ofNat_le.mpr h1
    have hpow_hi : (2 : Int) ^ (brotli_checked_read_bits_typed buf (bp + 1) 3).toNat ≤ 128 := by
      have h2 : 2 ^ (brotli_checked_read_bits_typed buf (bp + 1) 3).toNat ≤ 2 ^ 7 :=
        Nat.pow_le_pow_right (by omega) (by omega)
      have hcast : ((2 ^ (brotli_checked_read_bits_typed buf (bp + 1) 3).toNat : Nat) : Int) =
          (2 : Int) ^ (brotli_checked_read_bits_typed buf (bp + 1) 3).toNat := by simp
      rw [← hcast]; exact Int.ofNat_le.mpr (Nat.le_trans h2 (by decide))
    rw [hshl]; intro _; omega

/-- 10. Compressed meta-block header pre-validator (`validate-comp-hdr`) complete branch
    specification: total return domain `{0, -2}` and exact characterization of ALL branches --
    `NBLTYPESL`, `NBLTYPESI`, `NBLTYPESD` (`< 0` propagation and `> 1` cutoffs), the 8-bit
    `NPOSTFIX`/`NDIRECT`/context-mode skip (`-2` on truncation), `NTREESL` (`< 0` and `> 1`
    cutoffs), and `NTREESD` (`< 0` propagation and final remaining-bit check). -/
theorem brotli_validate_comp_hdr_sound (buf : List Int) (bp end_bit : Int) :
    let ntl := brotli_checked_varu8_val_typed buf bp end_bit
    let bp1 := bp + brotli_checked_varu8_bits_typed buf bp
    let nti := brotli_checked_varu8_val_typed buf bp1 end_bit
    let bp2 := bp1 + brotli_checked_varu8_bits_typed buf bp1
    let ntd := brotli_checked_varu8_val_typed buf bp2 end_bit
    let bp3 := bp2 + brotli_checked_varu8_bits_typed buf bp2
    let bp4 := bp3 + 8
    let ntrees_l := brotli_checked_varu8_val_typed buf bp4 end_bit
    let bp5 := bp4 + brotli_checked_varu8_bits_typed buf bp4
    let ntrees_d := brotli_checked_varu8_val_typed buf bp5 end_bit
    let bp6 := bp5 + brotli_checked_varu8_bits_typed buf bp5
    let res := brotli_checked_validate_comp_hdr_typed buf bp end_bit
    (res = 0 ∨ res = -2) ∧
    (ntl < 0 → res = ntl) ∧
    (ntl > 1 → res = if bp1 < end_bit then 0 else -2) ∧
    (ntl = 1 → nti < 0 → res = nti) ∧
    (ntl = 1 → nti > 1 → res = if bp2 < end_bit then 0 else -2) ∧
    (ntl = 1 → nti = 1 → ntd < 0 → res = ntd) ∧
    (ntl = 1 → nti = 1 → ntd > 1 → res = if bp3 < end_bit then 0 else -2) ∧
    (ntl = 1 → nti = 1 → ntd = 1 → end_bit - bp3 < 8 → res = -2) ∧
    (ntl = 1 → nti = 1 → ntd = 1 → 8 ≤ end_bit - bp3 → ntrees_l < 0 → res = ntrees_l) ∧
    (ntl = 1 → nti = 1 → ntd = 1 → 8 ≤ end_bit - bp3 → ntrees_l > 1 →
      res = if bp5 < end_bit then 0 else -2) ∧
    (ntl = 1 → nti = 1 → ntd = 1 → 8 ≤ end_bit - bp3 → ntrees_l = 1 →
      (ntrees_d < 0 → res = ntrees_d) ∧
      (0 ≤ ntrees_d → res = if bp6 < end_bit then 0 else -2)) := by
  dsimp only
  have hvaru8_neg : ∀ p, brotli_checked_varu8_val_typed buf p end_bit < 0 →
      brotli_checked_varu8_val_typed buf p end_bit = -2 := by
    intro p
    unfold brotli_checked_varu8_val_typed; dsimp only
    split; · intro _; rfl
    split; · intro _; rfl
    split; · omega
    split; · intro _; rfl
    split; · omega
    split; · intro _; rfl
    have hn := read_bits_bounds buf (p + 1) 3 (by omega) (by omega)
    have h23 : (2 : Int) ^ (3 : Int).toNat = 8 := by decide
    rw [h23] at hn
    rename_i _ _ _ _ hne0 _
    have hshl : aFxShlInt 1 (brotli_checked_read_bits_typed buf (p + 1) 3) =
        (2 : Int) ^ (brotli_checked_read_bits_typed buf (p + 1) 3).toNat := by
      rw [fxShl_small (by omega) (by omega) (by omega) (by omega)]; omega
    have hex := read_bits_bounds buf (p + 4) (brotli_checked_read_bits_typed buf (p + 1) 3)
                  (by omega) (by omega)
    have ⟨hpow_lo, _⟩ := pow2_int_bounds (brotli_checked_read_bits_typed buf (p + 1) 3).toNat (by omega)
    rw [hshl]; omega
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold brotli_checked_validate_comp_hdr_typed; dsimp only
    by_cases h1 : brotli_checked_varu8_val_typed buf bp end_bit < 0
    · simp only [h1, ↓reduceDIte]; exact Or.inr (hvaru8_neg _ h1)
    simp only [h1, ↓reduceDIte]
    by_cases h2 : brotli_checked_varu8_val_typed buf bp end_bit > 1
    · simp only [h2, ↓reduceDIte]
      by_cases h2b : bp + brotli_checked_varu8_bits_typed buf bp < end_bit
      · simp only [h2b, ↓reduceDIte]; exact Or.inl trivial
      · simp only [h2b, ↓reduceDIte]; exact Or.inr trivial
    simp only [h2, ↓reduceDIte]
    by_cases h3 : brotli_checked_varu8_val_typed buf (bp + brotli_checked_varu8_bits_typed buf bp) end_bit < 0
    · simp only [h3, ↓reduceDIte]; exact Or.inr (hvaru8_neg _ h3)
    simp only [h3, ↓reduceDIte]
    by_cases h4 : brotli_checked_varu8_val_typed buf (bp + brotli_checked_varu8_bits_typed buf bp) end_bit > 1
    · simp only [h4, ↓reduceDIte]
      by_cases h4b : bp + brotli_checked_varu8_bits_typed buf bp +
          brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp) < end_bit
      · simp only [h4b, ↓reduceDIte]; exact Or.inl trivial
      · simp only [h4b, ↓reduceDIte]; exact Or.inr trivial
    simp only [h4, ↓reduceDIte]
    generalize hbp2 : bp + brotli_checked_varu8_bits_typed buf bp +
        brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp) = bp2
    by_cases h5 : brotli_checked_varu8_val_typed buf bp2 end_bit < 0
    · simp only [h5, ↓reduceDIte]; exact Or.inr (hvaru8_neg _ h5)
    simp only [h5, ↓reduceDIte]
    by_cases h6 : brotli_checked_varu8_val_typed buf bp2 end_bit > 1
    · simp only [h6, ↓reduceDIte]
      by_cases h6b : bp2 + brotli_checked_varu8_bits_typed buf bp2 < end_bit
      · simp only [h6b, ↓reduceDIte]; exact Or.inl trivial
      · simp only [h6b, ↓reduceDIte]; exact Or.inr trivial
    simp only [h6, ↓reduceDIte]
    generalize hbp3 : bp2 + brotli_checked_varu8_bits_typed buf bp2 = bp3
    by_cases h7 : end_bit - bp3 < 8
    · simp only [h7, ↓reduceDIte]; exact Or.inr trivial
    simp only [h7, ↓reduceDIte]
    generalize hbp4 : bp3 + 8 = bp4
    by_cases h8 : brotli_checked_varu8_val_typed buf bp4 end_bit < 0
    · simp only [h8, ↓reduceDIte]; exact Or.inr (hvaru8_neg _ h8)
    simp only [h8, ↓reduceDIte]
    by_cases h9 : brotli_checked_varu8_val_typed buf bp4 end_bit > 1
    · simp only [h9, ↓reduceDIte]
      by_cases h9b : bp4 + brotli_checked_varu8_bits_typed buf bp4 < end_bit
      · simp only [h9b, ↓reduceDIte]; exact Or.inl trivial
      · simp only [h9b, ↓reduceDIte]; exact Or.inr trivial
    simp only [h9, ↓reduceDIte]
    generalize hbp5 : bp4 + brotli_checked_varu8_bits_typed buf bp4 = bp5
    by_cases h10 : brotli_checked_varu8_val_typed buf bp5 end_bit < 0
    · simp only [h10, ↓reduceDIte]; exact Or.inr (hvaru8_neg _ h10)
    simp only [h10, ↓reduceDIte]
    by_cases h11 : bp5 + brotli_checked_varu8_bits_typed buf bp5 < end_bit
    · simp only [h11, ↓reduceDIte]; exact Or.inl trivial
    · simp only [h11, ↓reduceDIte]; exact Or.inr trivial
  · intro hlt; unfold brotli_checked_validate_comp_hdr_typed; simp only [hlt, ↓reduceDIte]
  · intro hgt; unfold brotli_checked_validate_comp_hdr_typed
    simp only [show ¬ (brotli_checked_varu8_val_typed buf bp end_bit < 0) by omega, hgt, ↓reduceDIte]
    split <;> rename_i h <;> simp only [h, ↓reduceIte]
  · intro h1 hlt; unfold brotli_checked_validate_comp_hdr_typed
    simp only [h1, show ¬ ((1 : Int) < 0) by omega, show ¬ ((1 : Int) > 1) by omega, hlt, ↓reduceDIte]
  · intro h1 hgt; unfold brotli_checked_validate_comp_hdr_typed
    simp only [h1, show ¬ ((1 : Int) < 0) by omega, show ¬ ((1 : Int) > 1) by omega,
               show ¬ (brotli_checked_varu8_val_typed buf (bp + brotli_checked_varu8_bits_typed buf bp) end_bit < 0) by omega,
               hgt, ↓reduceDIte]
    split <;> simp_all
  · intro h1 h2 hlt; unfold brotli_checked_validate_comp_hdr_typed
    simp only [h1, h2, show ¬ ((1 : Int) < 0) by omega, show ¬ ((1 : Int) > 1) by omega, hlt, ↓reduceDIte]
  · intro h1 h2 hgt; unfold brotli_checked_validate_comp_hdr_typed
    simp only [h1, h2, show ¬ ((1 : Int) < 0) by omega, show ¬ ((1 : Int) > 1) by omega,
               show ¬ (brotli_checked_varu8_val_typed buf (bp + brotli_checked_varu8_bits_typed buf bp +
                 brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp)) end_bit < 0) by omega,
               hgt, ↓reduceDIte]
    split <;> rename_i h <;> simp only [h, ↓reduceIte]
  · intro h1 h2 h3 h8; unfold brotli_checked_validate_comp_hdr_typed
    simp only [h1, h2, h3, show ¬ ((1 : Int) < 0) by omega, show ¬ ((1 : Int) > 1) by omega, h8, ↓reduceDIte]
  · intro h1 h2 h3 h8 hlt; unfold brotli_checked_validate_comp_hdr_typed
    simp only [h1, h2, h3, show ¬ ((1 : Int) < 0) by omega, show ¬ ((1 : Int) > 1) by omega,
               show ¬ (end_bit - (bp + brotli_checked_varu8_bits_typed buf bp +
                 brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp) +
                 brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp +
                   brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp))) < 8) by omega,
               hlt, ↓reduceDIte]
  · intro h1 h2 h3 h8 hgt; unfold brotli_checked_validate_comp_hdr_typed
    simp only [h1, h2, h3, show ¬ ((1 : Int) < 0) by omega, show ¬ ((1 : Int) > 1) by omega,
               show ¬ (end_bit - (bp + brotli_checked_varu8_bits_typed buf bp +
                 brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp) +
                 brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp +
                   brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp))) < 8) by omega,
               show ¬ (brotli_checked_varu8_val_typed buf (bp + brotli_checked_varu8_bits_typed buf bp +
                 brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp) +
                 brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp +
                   brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp)) + 8) end_bit < 0) by omega,
               hgt, ↓reduceDIte]
    split <;> simp_all
  · intro h1 h2 h3 h8 h4
    refine ⟨?_, ?_⟩
    · intro hlt; unfold brotli_checked_validate_comp_hdr_typed
      simp only [h1, h2, h3, h4, show ¬ ((1 : Int) < 0) by omega, show ¬ ((1 : Int) > 1) by omega,
                 show ¬ (end_bit - (bp + brotli_checked_varu8_bits_typed buf bp +
                   brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp) +
                   brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp +
                     brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp))) < 8) by omega,
                 hlt, ↓reduceDIte]
    · intro hge; unfold brotli_checked_validate_comp_hdr_typed
      simp only [h1, h2, h3, h4, show ¬ ((1 : Int) < 0) by omega, show ¬ ((1 : Int) > 1) by omega,
                 show ¬ (end_bit - (bp + brotli_checked_varu8_bits_typed buf bp +
                   brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp) +
                   brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp +
                     brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp))) < 8) by omega,
                 show ¬ (brotli_checked_varu8_val_typed buf (bp + brotli_checked_varu8_bits_typed buf bp +
                   brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp) +
                   brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp +
                     brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp)) + 8 +
                   brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp +
                     brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp) +
                     brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp +
                       brotli_checked_varu8_bits_typed buf (bp + brotli_checked_varu8_bits_typed buf bp)) + 8)) end_bit < 0) by omega,
                 ↓reduceDIte]
      split <;> simp_all

/-- 11. Metadata meta-block parser (`parse-metadata-end`): rejects truncation (`-2`),
    non-zero reserved bit (`-4`), non-canonical zero-extended `MSKIPLEN` (`-4`),
    non-zero alignment padding (`-5`), and truncated metadata payload (`-2`),
    and guarantees `ab + skiplen <= end_v` on acceptance. -/
theorem brotli_parse_metadata_end_canonical_and_pad (buf : List Int) (bp end_v end_bit : Int) :
    ((end_bit - bp < 3) →
      brotli_checked_parse_metadata_end_typed buf bp end_v end_bit = -2) ∧
    ((3 ≤ end_bit - bp ∧ brotli_checked_read_bits_typed buf bp 1 ≠ 0) →
      brotli_checked_parse_metadata_end_typed buf bp end_v end_bit = -4) ∧
    ((3 ≤ end_bit - bp ∧ brotli_checked_read_bits_typed buf bp 1 = 0 ∧
      brotli_checked_read_bits_typed buf (bp + 1) 2 = 0) →
      brotli_checked_parse_metadata_end_typed buf bp end_v end_bit =
        brotli_checked_align_zero_byte_typed buf (bp + 3)) ∧
    ((3 ≤ end_bit - bp ∧ brotli_checked_read_bits_typed buf bp 1 = 0 ∧
      1 < brotli_checked_read_bits_typed buf (bp + 1) 2 ∧
      aFxShlInt (brotli_checked_read_bits_typed buf (bp + 1) 2) 3 ≤ end_bit - (bp + 3) ∧
      aFxShrInt
        (brotli_checked_read_bits_typed buf (bp + 3)
          (aFxShlInt (brotli_checked_read_bits_typed buf (bp + 1) 2) 3))
        (aFxShlInt (aFxSubInt (brotli_checked_read_bits_typed buf (bp + 1) 2) 1) 3) = 0) →
      brotli_checked_parse_metadata_end_typed buf bp end_v end_bit = -4) ∧
    (let mskip := brotli_checked_read_bits_typed buf (bp + 1) 2
     let lbits := aFxShlInt mskip 3
     let raw := brotli_checked_read_bits_typed buf (bp + 3) lbits
     let ab := brotli_checked_align_zero_byte_typed buf (bp + 3 + lbits)
     (3 ≤ end_bit - bp ∧ brotli_checked_read_bits_typed buf bp 1 = 0 ∧
      mskip ≠ 0 ∧ lbits ≤ end_bit - (bp + 3) ∧
      ¬ (mskip > 1 ∧ aFxShrInt raw (aFxShlInt (aFxSubInt mskip 1) 3) = 0) ∧
      0 ≤ ab) →
      (raw + 1 > end_v - ab →
        brotli_checked_parse_metadata_end_typed buf bp end_v end_bit = -2) ∧
      (raw + 1 ≤ end_v - ab →
        brotli_checked_parse_metadata_end_typed buf bp end_v end_bit = ab + (raw + 1) ∧
        ab + (raw + 1) ≤ end_v)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro h; unfold brotli_checked_parse_metadata_end_typed; simp only [h, ↓reduceDIte]
  · intro ⟨h3, hres⟩; unfold brotli_checked_parse_metadata_end_typed
    simp only [show ¬ (end_bit - bp < 3) by omega, hres, decide_false, Bool.not_false, ↓reduceDIte]
  · intro ⟨h3, hres, hms0⟩; unfold brotli_checked_parse_metadata_end_typed
    simp only [show ¬ (end_bit - bp < 3) by omega, hres, decide_true, Bool.not_true,
               Bool.false_eq_true, hms0, ↓reduceDIte]
  · intro ⟨h3, hres, hms1, hlen, htop0⟩; unfold brotli_checked_parse_metadata_end_typed
    simp only [show ¬ (end_bit - bp < 3) by omega, hres, decide_true, Bool.not_true,
               Bool.false_eq_true,
               show brotli_checked_read_bits_typed buf (bp + 1) 2 ≠ 0 by omega,
               show ¬ (end_bit - (bp + 3) < aFxShlInt (brotli_checked_read_bits_typed buf (bp + 1) 2) 3) by omega,
               decide_eq_true hms1, htop0, decide_true, Bool.and_self, ↓reduceDIte]
  · dsimp only
    intro ⟨h3, hres, hms, hlen, hcanon, hab0⟩
    have hnc : ((decide (brotli_checked_read_bits_typed buf (bp + 1) 2 > 1)) &&
        (decide (aFxShrInt
          (brotli_checked_read_bits_typed buf (bp + 3)
            (aFxShlInt (brotli_checked_read_bits_typed buf (bp + 1) 2) 3))
          (aFxShlInt (aFxSubInt (brotli_checked_read_bits_typed buf (bp + 1) 2) 1) 3) = 0))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
      by_cases hgt : brotli_checked_read_bits_typed buf (bp + 1) 2 > 1
      · exact Or.inr (fun hz => hcanon ⟨hgt, hz⟩)
      · exact Or.inl hgt
    constructor
    · intro htr; unfold brotli_checked_parse_metadata_end_typed
      simp only [show ¬ (end_bit - bp < 3) by omega, hres, decide_true, Bool.not_true,
                 Bool.false_eq_true, hms,
                 show ¬ (end_bit - (bp + 3) < aFxShlInt (brotli_checked_read_bits_typed buf (bp + 1) 2) 3) by omega,
                 hnc,
                 show ¬ (brotli_checked_align_zero_byte_typed buf
                   (bp + 3 + aFxShlInt (brotli_checked_read_bits_typed buf (bp + 1) 2) 3) < 0) by omega,
                 htr, ↓reduceDIte]
    · intro hok; unfold brotli_checked_parse_metadata_end_typed
      simp only [show ¬ (end_bit - bp < 3) by omega, hres, decide_true, Bool.not_true,
                 Bool.false_eq_true, hms,
                 show ¬ (end_bit - (bp + 3) < aFxShlInt (brotli_checked_read_bits_typed buf (bp + 1) 2) 3) by omega,
                 hnc,
                 show ¬ (brotli_checked_align_zero_byte_typed buf
                   (bp + 3 + aFxShlInt (brotli_checked_read_bits_typed buf (bp + 1) 2) 3) < 0) by omega,
                 show ¬ (brotli_checked_read_bits_typed buf (bp + 3)
                   (aFxShlInt (brotli_checked_read_bits_typed buf (bp + 1) 2) 3) + 1 >
                   end_v - brotli_checked_align_zero_byte_typed buf
                     (bp + 3 + aFxShlInt (brotli_checked_read_bits_typed buf (bp + 1) 2) 3)) by omega,
                 ↓reduceDIte]
      exact ⟨trivial, by omega⟩

/-- 12. Stream finalizer (`finish-framed`): enforces `BR-FLAG-FORBID-TRAILING` (`-10`),
    `BR-FLAG-REQUIRE-NONEMPTY` (`-9`), and populates all 10 metadata slots on success. -/
theorem brotli_finish_framed_policy_exact (mt : List Int)
    (pos end_v flags wbits end_byte mblks ublks mdblks tot_u : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    ((end_v - end_byte > 0 ∧
      brotli_checked_flag_set_p_typed flags brotli_checked_br_flag_forbid_trailing_typed = true) →
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_finish_framed_typed mt pos end_v flags wbits end_byte mblks ublks mdblks tot_u) = -10) ∧
    ((¬ (end_v - end_byte > 0 ∧
         brotli_checked_flag_set_p_typed flags brotli_checked_br_flag_forbid_trailing_typed = true) ∧
      tot_u = 0 ∧
      brotli_checked_flag_set_p_typed flags brotli_checked_br_flag_require_nonempty_typed = true) →
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_finish_framed_typed mt pos end_v flags wbits end_byte mblks ublks mdblks tot_u) = -9) ∧
    ((¬ (end_v - end_byte > 0 ∧
         brotli_checked_flag_set_p_typed flags brotli_checked_br_flag_forbid_trailing_typed = true) ∧
      ¬ (tot_u = 0 ∧
         brotli_checked_flag_set_p_typed flags brotli_checked_br_flag_require_nonempty_typed = true)) →
      let r := brotli_checked_finish_framed_typed mt pos end_v flags wbits end_byte mblks ublks mdblks tot_u
      brotli_checked_brotli_meta_rc_typed r = 0 ∧
      aI64VecRefTyped r 1 = wbits ∧
      aI64VecRefTyped r 2 = mblks ∧
      aI64VecRefTyped r 3 = ublks ∧
      aI64VecRefTyped r 4 = 0 ∧
      aI64VecRefTyped r 5 = mdblks ∧
      aI64VecRefTyped r 6 = tot_u ∧
      aI64VecRefTyped r 7 = 0 ∧
      aI64VecRefTyped r 8 = end_v - end_byte ∧
      aI64VecRefTyped r 9 = end_byte - pos) := by
  refine ⟨?_, ?_, ?_⟩
  · intro ⟨htr, hfl⟩
    unfold brotli_checked_finish_framed_typed
    have hfl4 : brotli_checked_flag_set_p_typed flags 4 = true := hfl
    simp only [htr, hfl4, ↓reduceDIte]
    rw [meta_fail_rc mt _ hmt]
  · intro ⟨hnt, htot, hfl⟩
    unfold brotli_checked_finish_framed_typed
    have hfl16 : brotli_checked_flag_set_p_typed flags 16 = true := hfl
    have hc1 : (if _h : end_v - end_byte > 0 then brotli_checked_flag_set_p_typed flags 4 else false) = false := by
      split
      · rename_i hgt; cases h : brotli_checked_flag_set_p_typed flags 4
        · rfl
        · exfalso; exact hnt ⟨hgt, h⟩
      · rfl
    simp only [hc1, Bool.false_eq_true, htot, hfl16, ↓reduceDIte]
    rw [meta_fail_rc mt _ hmt]
  · intro ⟨hnt, hne⟩
    dsimp only
    have hmw : brotli_checked_finish_framed_typed mt pos end_v flags wbits end_byte mblks ublks mdblks tot_u =
        brotli_checked_meta_write_typed mt 0 wbits mblks ublks 0 mdblks tot_u 0
          (end_v - end_byte) (end_byte - pos) := by
      unfold brotli_checked_finish_framed_typed
      have hc1 : (if _h : end_v - end_byte > 0 then brotli_checked_flag_set_p_typed flags 4 else false) = false := by
        split
        · rename_i hgt; cases h : brotli_checked_flag_set_p_typed flags 4
          · rfl
          · exfalso; exact hnt ⟨hgt, h⟩
        · rfl
      have hc2 : (if _h : tot_u = 0 then brotli_checked_flag_set_p_typed flags 16 else false) = false := by
        split
        · rename_i h0; cases h : brotli_checked_flag_set_p_typed flags 16
          · rfl
          · exfalso; exact hne ⟨h0, h⟩
        · rfl
      simp only [hc1, hc2, Bool.false_eq_true, ↓reduceDIte]
    rw [hmw, meta_rc_in_bounds _ (by rw [meta_write_len]; exact hmt)]
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    all_goals
      rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ _ (by omega) (by omega)]
      rfl

/-- 13. `step-meta-block` framing: truncated `ISLAST`/`ISLASTEMPTY` (`-2`), `ISLASTEMPTY`
    zero-padding check (`-5`) and delegation to `finish-framed`, and `max-blocks` cap (`-6`). -/
theorem brotli_step_meta_block_islastempty_and_max_blocks (buf mt : List Int)
    (pos end_v end_bit flags max_uncomp max_blocks : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    let bp := brotli_checked_get_i64_typed mt 9
    let mblks := brotli_checked_get_i64_typed mt 2
    ((end_bit - bp < 1) →
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt) = -2) ∧
    ((1 ≤ end_bit - bp ∧ brotli_checked_read_bits_typed buf bp 1 = 1 ∧
      end_bit - (bp + 1) < 1) →
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt) = -2) ∧
    ((2 ≤ end_bit - bp ∧ brotli_checked_read_bits_typed buf bp 1 = 1 ∧
      brotli_checked_read_bits_typed buf (bp + 1) 1 = 1) →
      brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt =
        let ab := brotli_checked_align_zero_byte_typed buf (bp + 2)
        if ab < 0 then brotli_checked_meta_fail_typed mt ab
        else brotli_checked_finish_framed_typed mt pos end_v flags
          (brotli_checked_get_i64_typed mt 1) ab mblks
          (brotli_checked_get_i64_typed mt 3)
          (brotli_checked_get_i64_typed mt 5)
          (brotli_checked_get_i64_typed mt 6)) ∧
    ((1 ≤ end_bit - bp ∧ brotli_checked_read_bits_typed buf bp 1 = 0 ∧
      mblks ≥ max_blocks) →
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt) = -6) := by
  dsimp only
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hlt; unfold brotli_checked_step_meta_block_typed
    simp only [hlt, ↓reduceDIte]; rw [meta_fail_rc mt _ hmt]
  · intro ⟨h1, hl, hlt⟩; unfold brotli_checked_step_meta_block_typed
    simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
               hl, hlt, decide_true, Bool.and_self, ↓reduceDIte]
    rw [meta_fail_rc mt _ hmt]
  · intro ⟨h2, hl, he⟩; unfold brotli_checked_step_meta_block_typed
    simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
               hl, show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 1) < 1) by omega,
               decide_true, decide_false, Bool.and_false, Bool.false_eq_true,
               he, Bool.and_self, ↓reduceDIte]
    have hadd : brotli_checked_get_i64_typed mt 9 + 1 + 1 = brotli_checked_get_i64_typed mt 9 + 2 := by omega
    rw [hadd]
    split
    · rename_i hlt; simp only [hlt, ↓reduceIte]
    · rename_i hge; simp only [hge, ↓reduceIte]
  · intro ⟨h1, hl0, hmax⟩; unfold brotli_checked_step_meta_block_typed
    simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
               hl0, show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and,
               Bool.false_eq_true, hmax, ↓reduceDIte]
    rw [meta_fail_rc mt _ hmt]

/-- 14. `step-meta-block` metadata block (`MNIBBLES == 3`): rejects under
    `BR-FLAG-FORBID-METADATA` (`-7`), propagates `parse-metadata-end` errors, pins all
    `meta[0..9]` slots and advances bitpos to `next_b << 3` on `ISLAST == 0`, and passes
    exact `next_b` and `mdblks + 1` to `finish-framed` on `ISLAST == 1` (`ISLASTEMPTY == 0`). -/
theorem brotli_step_meta_block_metadata_policy (buf mt : List Int)
    (pos end_v end_bit flags max_uncomp max_blocks : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt)
    (hmb : brotli_checked_get_i64_typed mt 2 < max_blocks) :
    let bp := brotli_checked_get_i64_typed mt 9
    let bp3_0 := bp + 3
    let bp3_1 := bp + 4
    (4 ≤ end_bit - bp →
      brotli_checked_read_bits_typed buf bp 1 = 1 →
      brotli_checked_read_bits_typed buf (bp + 1) 1 = 0 →
      brotli_checked_read_bits_typed buf (bp + 2) 2 = 3 →
      brotli_checked_flag_set_p_typed flags brotli_checked_br_flag_forbid_metadata_typed = true →
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt) = -7) ∧
    (3 ≤ end_bit - bp →
      brotli_checked_read_bits_typed buf bp 1 = 0 →
      brotli_checked_read_bits_typed buf (bp + 1) 2 = 3 →
      brotli_checked_flag_set_p_typed flags brotli_checked_br_flag_forbid_metadata_typed = true →
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt) = -7) ∧
    (3 ≤ end_bit - bp →
      brotli_checked_read_bits_typed buf bp 1 = 0 →
      brotli_checked_read_bits_typed buf (bp + 1) 2 = 3 →
      brotli_checked_flag_set_p_typed flags brotli_checked_br_flag_forbid_metadata_typed = false →
      brotli_checked_parse_metadata_end_typed buf bp3_0 end_v end_bit < 0 →
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt) =
        brotli_checked_parse_metadata_end_typed buf bp3_0 end_v end_bit) ∧
    (3 ≤ end_bit - bp →
      brotli_checked_read_bits_typed buf bp 1 = 0 →
      brotli_checked_read_bits_typed buf (bp + 1) 2 = 3 →
      brotli_checked_flag_set_p_typed flags brotli_checked_br_flag_forbid_metadata_typed = false →
      0 ≤ brotli_checked_parse_metadata_end_typed buf bp3_0 end_v end_bit →
      let r := brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt
      brotli_checked_brotli_meta_rc_typed r = 2 ∧
      aI64VecRefTyped r 1 = brotli_checked_get_i64_typed mt 1 ∧
      aI64VecRefTyped r 2 = brotli_checked_get_i64_typed mt 2 + 1 ∧
      aI64VecRefTyped r 3 = brotli_checked_get_i64_typed mt 3 ∧
      aI64VecRefTyped r 4 = 0 ∧
      aI64VecRefTyped r 5 = brotli_checked_get_i64_typed mt 5 + 1 ∧
      aI64VecRefTyped r 6 = brotli_checked_get_i64_typed mt 6 ∧
      aI64VecRefTyped r 7 = 0 ∧
      aI64VecRefTyped r 8 = 0 ∧
      aI64VecRefTyped r 9 = aFxShlInt (brotli_checked_parse_metadata_end_typed buf bp3_0 end_v end_bit) 3) ∧
    (4 ≤ end_bit - bp →
      brotli_checked_read_bits_typed buf bp 1 = 1 →
      brotli_checked_read_bits_typed buf (bp + 1) 1 = 0 →
      brotli_checked_read_bits_typed buf (bp + 2) 2 = 3 →
      brotli_checked_flag_set_p_typed flags brotli_checked_br_flag_forbid_metadata_typed = false →
      0 ≤ brotli_checked_parse_metadata_end_typed buf bp3_1 end_v end_bit →
      brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt =
        brotli_checked_finish_framed_typed mt pos end_v flags
          (brotli_checked_get_i64_typed mt 1)
          (brotli_checked_parse_metadata_end_typed buf bp3_1 end_v end_bit)
          (brotli_checked_get_i64_typed mt 2 + 1)
          (brotli_checked_get_i64_typed mt 3)
          (brotli_checked_get_i64_typed mt 5 + 1)
          (brotli_checked_get_i64_typed mt 6)) := by
  dsimp only
  have hbp3_0 : brotli_checked_get_i64_typed mt 9 + 1 + 2 = brotli_checked_get_i64_typed mt 9 + 3 := by omega
  have hbp2_1 : brotli_checked_get_i64_typed mt 9 + 1 + 1 = brotli_checked_get_i64_typed mt 9 + 2 := by omega
  have hbp3_1 : brotli_checked_get_i64_typed mt 9 + 2 + 2 = brotli_checked_get_i64_typed mt 9 + 4 := by omega
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro h1 hl1 hemp0 hmnc hfl
    have hfl1 : brotli_checked_flag_set_p_typed flags 1 = true := hfl
    unfold brotli_checked_step_meta_block_typed
    simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
               hl1, show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 1) < 1) by omega,
               decide_true, decide_false, Bool.true_and, Bool.and_false, Bool.false_eq_true,
               hemp0, show (0 : Int) ≠ 1 by omega, show ¬ (brotli_checked_get_i64_typed mt 2 ≥ max_blocks) by omega,
               hbp2_1, show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 2) < 2) by omega,
               hmnc, hfl1, ↓reduceDIte, ↓reduceIte]
    rw [meta_fail_rc mt _ hmt]
  · intro h1 hl0 hmnc hfl
    have hfl1 : brotli_checked_flag_set_p_typed flags 1 = true := hfl
    unfold brotli_checked_step_meta_block_typed
    simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
               hl0, show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and,
               Bool.false_eq_true, show ¬ (brotli_checked_get_i64_typed mt 2 ≥ max_blocks) by omega,
               show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 1) < 2) by omega,
               hmnc, hfl1, ↓reduceDIte]
    rw [meta_fail_rc mt _ hmt]
  · intro h1 hl0 hmnc hfl hneg
    have hfl1 : brotli_checked_flag_set_p_typed flags 1 = false := hfl
    unfold brotli_checked_step_meta_block_typed
    simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
               hl0, show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and,
               Bool.false_eq_true, show ¬ (brotli_checked_get_i64_typed mt 2 ≥ max_blocks) by omega,
               show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 1) < 2) by omega,
               hmnc, hfl1, hbp3_0, hneg, ↓reduceDIte]
    rw [meta_fail_rc mt _ hmt]
  · intro h1 hl0 hmnc hfl hok
    have hfl1 : brotli_checked_flag_set_p_typed flags 1 = false := hfl
    have hmw : brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt =
        brotli_checked_meta_write_typed mt 2
          (brotli_checked_get_i64_typed mt 1)
          (brotli_checked_get_i64_typed mt 2 + 1)
          (brotli_checked_get_i64_typed mt 3) 0
          (brotli_checked_get_i64_typed mt 5 + 1)
          (brotli_checked_get_i64_typed mt 6) 0 0
          (aFxShlInt (brotli_checked_parse_metadata_end_typed buf (brotli_checked_get_i64_typed mt 9 + 3) end_v end_bit) 3) := by
      unfold brotli_checked_step_meta_block_typed
      simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
                 hl0, show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and,
                 Bool.false_eq_true, show ¬ (brotli_checked_get_i64_typed mt 2 ≥ max_blocks) by omega,
                 show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 1) < 2) by omega,
                 hmnc, hfl1, hbp3_0,
                 show ¬ (brotli_checked_parse_metadata_end_typed buf (brotli_checked_get_i64_typed mt 9 + 3) end_v end_bit < 0) by omega,
                 ↓reduceDIte]
    rw [hmw, meta_rc_in_bounds _ (by rw [meta_write_len]; exact hmt)]
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    all_goals
      rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ _ (by omega) (by omega)]
      rfl
  · intro h1 hl1 hemp0 hmnc hfl hok
    have hfl1 : brotli_checked_flag_set_p_typed flags 1 = false := hfl
    unfold brotli_checked_step_meta_block_typed
    simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
               hl1, show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 1) < 1) by omega,
               decide_true, decide_false, Bool.true_and, Bool.and_false, Bool.false_eq_true,
               hemp0, show (0 : Int) ≠ 1 by omega, show ¬ (brotli_checked_get_i64_typed mt 2 ≥ max_blocks) by omega,
               hbp2_1, show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 2) < 2) by omega,
               hmnc, hfl1, hbp3_1,
               show ¬ (brotli_checked_parse_metadata_end_typed buf (brotli_checked_get_i64_typed mt 9 + 4) end_v end_bit < 0) by omega,
               ↓reduceDIte, ↓reduceIte]

/-- 15. `step-meta-block` data meta-block `MNIBBLES`/`MLEN` canonicality and overflow-safe
    decompression-bomb cap (`max-uncompressed`): truncated `MLEN` -> `-2`, non-canonical top
    zero nibble (`mn > 4`) -> `-4`, and `raw_ml + 1 > max_uncomp - tot_u` -> `-11`. -/
theorem brotli_step_meta_block_mlen_canonical_and_bomb_cap (buf mt : List Int)
    (pos end_v end_bit flags max_uncomp max_blocks : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt)
    (hmb : brotli_checked_get_i64_typed mt 2 < max_blocks)
    (bp2 : Int)
    (hprefix : let bp := brotli_checked_get_i64_typed mt 9
               (brotli_checked_read_bits_typed buf bp 1 = 0 ∧ bp2 = bp + 1) ∨
               (brotli_checked_read_bits_typed buf bp 1 = 1 ∧
                brotli_checked_read_bits_typed buf (bp + 1) 1 = 0 ∧ bp2 = bp + 1 + 1))
    (hbits : 2 ≤ end_bit - bp2)
    (hmnc : brotli_checked_read_bits_typed buf bp2 2 ≠ 3) :
    let mnc := brotli_checked_read_bits_typed buf bp2 2
    let mn := aFxAddInt 4 mnc
    let mbits := aFxShlInt mn 2
    let bp3 := bp2 + 2
    let raw_ml := brotli_checked_read_bits_typed buf bp3 mbits
    (end_bit - bp3 < mbits →
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt) = -2) ∧
    (mbits ≤ end_bit - bp3 → mn > 4 →
      aFxShrInt raw_ml (aFxShlInt (aFxSubInt mn 1) 2) = 0 →
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt) = -4) ∧
    (mbits ≤ end_bit - bp3 →
      ¬ (mn > 4 ∧ aFxShrInt raw_ml (aFxShlInt (aFxSubInt mn 1) 2) = 0) →
      raw_ml + 1 > max_uncomp - brotli_checked_get_i64_typed mt 6 →
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt) = -11) := by
  dsimp only
  dsimp only at hprefix
  rcases hprefix with ⟨hl, rfl⟩ | ⟨hl, he, rfl⟩
  all_goals
    unfold brotli_checked_step_meta_block_typed
    simp only [hl, show (0 : Int) ≠ 1 by omega,
               show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
               show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 1) < 1) by omega,
               decide_true, decide_false, Bool.and_false, Bool.false_and, Bool.true_and,
               Bool.false_eq_true, ↓reduceDIte]
    try simp only [he, show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_eq_true, ↓reduceDIte]
    simp only [Int.not_le.mpr hmb, Int.not_lt.mpr hbits, hmnc, ↓reduceDIte]
    refine ⟨?_, ?_, ?_⟩
    · intro htr
      simp only [htr, ↓reduceDIte, meta_fail_rc mt _ hmt]
    · intro hlen hmn4 htop0
      simp only [Int.not_lt.mpr hlen, decide_eq_true hmn4, htop0, decide_true, Bool.and_self,
                 ↓reduceDIte, meta_fail_rc mt _ hmt]
    · intro hlen hcan hbomb
      simp only [Int.not_lt.mpr hlen, Bool.and_eq_true, decide_eq_true_eq, hcan, hbomb,
                 ↓reduceDIte, meta_fail_rc mt _ hmt]

/-- 16. `step-meta-block` uncompressed and compressed dispatch:
    uncompressed (`is_uncomp = 1`) enforces zero padding (`-5`), payload bounds (`-2`), and
    on valid continuation pins ALL `meta[0..9]` slots (`rc = 2`, `ublks + 1`, `mdblks` preserved);
    compressed (`is_uncomp = 0`) rejects under `BR-FLAG-FORBID-COMPRESSED` (`-8`) or
    delegates to `validate-comp-hdr`, returning explicit prefix-only status `rc = 1` with ALL
    `meta[1..9]` slots pinned (`wbits`, `mblks + 1`, `ublks`, `1`, `mdblks`, `tot_u + mlen`,
    `1`, `-1`, `-1`). -/
theorem brotli_step_meta_block_uncomp_and_comp_policy (buf mt : List Int)
    (pos end_v end_bit flags max_uncomp max_blocks : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt)
    (h1 : 3 ≤ end_bit - brotli_checked_get_i64_typed mt 9)
    (hl0 : brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9) 1 = 0)
    (hmb : brotli_checked_get_i64_typed mt 2 < max_blocks)
    (hmnc : brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9 + 1) 2 = 0)
    (h16 : 17 ≤ end_bit - (brotli_checked_get_i64_typed mt 9 + 3))
    (hbomb : brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9 + 3) 16 + 1 ≤
             max_uncomp - brotli_checked_get_i64_typed mt 6) :
    let bp4 := brotli_checked_get_i64_typed mt 9 + 19
    let bp5 := brotli_checked_get_i64_typed mt 9 + 20
    let mlen := aFxAddInt (brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9 + 3) 16) 1
    (brotli_checked_read_bits_typed buf bp4 1 = 1 →
      brotli_checked_align_zero_byte_typed buf bp5 < 0 →
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt) =
        brotli_checked_align_zero_byte_typed buf bp5) ∧
    (brotli_checked_read_bits_typed buf bp4 1 = 1 →
      0 ≤ brotli_checked_align_zero_byte_typed buf bp5 →
      mlen > end_v - brotli_checked_align_zero_byte_typed buf bp5 →
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt) = -2) ∧
    (brotli_checked_read_bits_typed buf bp4 1 = 1 →
      0 ≤ brotli_checked_align_zero_byte_typed buf bp5 →
      mlen ≤ end_v - brotli_checked_align_zero_byte_typed buf bp5 →
      let ab := brotli_checked_align_zero_byte_typed buf bp5
      let r := brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt
      brotli_checked_brotli_meta_rc_typed r = 2 ∧
      aI64VecRefTyped r 1 = brotli_checked_get_i64_typed mt 1 ∧
      aI64VecRefTyped r 2 = brotli_checked_get_i64_typed mt 2 + 1 ∧
      aI64VecRefTyped r 3 = brotli_checked_get_i64_typed mt 3 + 1 ∧
      aI64VecRefTyped r 4 = 0 ∧
      aI64VecRefTyped r 5 = brotli_checked_get_i64_typed mt 5 ∧
      aI64VecRefTyped r 6 =
        brotli_checked_get_i64_typed mt 6 +
          (brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9 + 3) 16 + 1) ∧
      aI64VecRefTyped r 7 = 0 ∧
      aI64VecRefTyped r 8 = 0 ∧
      aI64VecRefTyped r 9 = aFxShlInt (aFxAddInt ab mlen) 3) ∧
    (brotli_checked_read_bits_typed buf bp4 1 ≠ 1 →
      brotli_checked_flag_set_p_typed flags brotli_checked_br_flag_forbid_compressed_typed = true →
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt) = -8) ∧
    (brotli_checked_read_bits_typed buf bp4 1 ≠ 1 →
      brotli_checked_flag_set_p_typed flags brotli_checked_br_flag_forbid_compressed_typed = false →
      brotli_checked_validate_comp_hdr_typed buf bp5 end_bit = 0 →
      let r := brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt
      brotli_checked_brotli_meta_rc_typed r = 1 ∧
      aI64VecRefTyped r 1 = brotli_checked_get_i64_typed mt 1 ∧
      aI64VecRefTyped r 2 = brotli_checked_get_i64_typed mt 2 + 1 ∧
      aI64VecRefTyped r 3 = brotli_checked_get_i64_typed mt 3 ∧
      aI64VecRefTyped r 4 = 1 ∧
      aI64VecRefTyped r 5 = brotli_checked_get_i64_typed mt 5 ∧
      aI64VecRefTyped r 6 =
        brotli_checked_get_i64_typed mt 6 +
          (brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9 + 3) 16 + 1) ∧
      aI64VecRefTyped r 7 = 1 ∧
      aI64VecRefTyped r 8 = -1 ∧
      aI64VecRefTyped r 9 = -1) := by
  dsimp only
  have hbp3 : brotli_checked_get_i64_typed mt 9 + 1 + 2 = brotli_checked_get_i64_typed mt 9 + 3 := by omega
  have hmn : aFxAddInt 4 0 = 4 := by decide
  have hmbits : aFxShlInt 4 2 = 16 := by decide
  have hbp4 : brotli_checked_get_i64_typed mt 9 + 3 + 16 = brotli_checked_get_i64_typed mt 9 + 19 := by omega
  have hbp5 : brotli_checked_get_i64_typed mt 9 + 19 + 1 = brotli_checked_get_i64_typed mt 9 + 20 := by omega
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hu hab
    unfold brotli_checked_step_meta_block_typed
    simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
               hl0, show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and,
               Bool.false_eq_true, show ¬ (brotli_checked_get_i64_typed mt 2 ≥ max_blocks) by omega,
               show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 1) < 2) by omega,
               hmnc, show (0 : Int) ≠ 3 by omega, hbp3, hmn, hmbits,
               show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 3) < 16) by omega,
               show ¬ ((4 : Int) > 4) by omega,
               show ¬ (brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9 + 3) 16 + 1 >
                 max_uncomp - brotli_checked_get_i64_typed mt 6) by omega,
               hbp4, decide_true, Bool.true_and,
               show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 19) < 1) by omega,
               hu, hbp5, hab, ↓reduceDIte]
    rw [meta_fail_rc mt _ hmt]
  · intro hu hab htr
    unfold brotli_checked_step_meta_block_typed
    simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
               hl0, show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and,
               Bool.false_eq_true, show ¬ (brotli_checked_get_i64_typed mt 2 ≥ max_blocks) by omega,
               show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 1) < 2) by omega,
               hmnc, show (0 : Int) ≠ 3 by omega, hbp3, hmn, hmbits,
               show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 3) < 16) by omega,
               show ¬ ((4 : Int) > 4) by omega,
               show ¬ (brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9 + 3) 16 + 1 >
                 max_uncomp - brotli_checked_get_i64_typed mt 6) by omega,
               hbp4, decide_true, Bool.true_and,
               show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 19) < 1) by omega,
               hu, hbp5, show ¬ (brotli_checked_align_zero_byte_typed buf (brotli_checked_get_i64_typed mt 9 + 20) < 0) by omega,
               htr, ↓reduceDIte]
    rw [meta_fail_rc mt _ hmt]
  · intro hu hab hok
    have hmw : brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt =
        brotli_checked_meta_write_typed mt 2
          (brotli_checked_get_i64_typed mt 1)
          (brotli_checked_get_i64_typed mt 2 + 1)
          (brotli_checked_get_i64_typed mt 3 + 1) 0
          (brotli_checked_get_i64_typed mt 5)
          (brotli_checked_get_i64_typed mt 6 +
            (brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9 + 3) 16 + 1))
          0 0
          (aFxShlInt (aFxAddInt
            (brotli_checked_align_zero_byte_typed buf (brotli_checked_get_i64_typed mt 9 + 20))
            (aFxAddInt (brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9 + 3) 16) 1)) 3) := by
      unfold brotli_checked_step_meta_block_typed
      simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
                 hl0, show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and,
                 Bool.false_eq_true, show ¬ (brotli_checked_get_i64_typed mt 2 ≥ max_blocks) by omega,
                 show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 1) < 2) by omega,
                 hmnc, show (0 : Int) ≠ 3 by omega, hbp3, hmn, hmbits,
                 show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 3) < 16) by omega,
                 show ¬ ((4 : Int) > 4) by omega,
                 show ¬ (brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9 + 3) 16 + 1 >
                   max_uncomp - brotli_checked_get_i64_typed mt 6) by omega,
                 hbp4, decide_true, Bool.true_and,
                 show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 19) < 1) by omega,
                 hu, hbp5, show ¬ (brotli_checked_align_zero_byte_typed buf (brotli_checked_get_i64_typed mt 9 + 20) < 0) by omega,
                 show ¬ (aFxAddInt (brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9 + 3) 16) 1 >
                   end_v - brotli_checked_align_zero_byte_typed buf (brotli_checked_get_i64_typed mt 9 + 20)) by omega,
                 ↓reduceDIte]
    rw [hmw, meta_rc_in_bounds _ (by rw [meta_write_len]; exact hmt)]
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    all_goals
      rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ _ (by omega) (by omega)]
      rfl
  · intro hnu hfl
    have hfl2 : brotli_checked_flag_set_p_typed flags 2 = true := hfl
    unfold brotli_checked_step_meta_block_typed
    simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
               hl0, show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and,
               Bool.false_eq_true, show ¬ (brotli_checked_get_i64_typed mt 2 ≥ max_blocks) by omega,
               show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 1) < 2) by omega,
               hmnc, show (0 : Int) ≠ 3 by omega, hbp3, hmn, hmbits,
               show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 3) < 16) by omega,
               show ¬ ((4 : Int) > 4) by omega,
               show ¬ (brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9 + 3) 16 + 1 >
                 max_uncomp - brotli_checked_get_i64_typed mt 6) by omega,
               hbp4, decide_true, Bool.true_and,
               show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 19) < 1) by omega,
               hnu, hfl2, ↓reduceDIte]
    rw [meta_fail_rc mt _ hmt]
  · intro hnu hfl hok
    have hfl2 : brotli_checked_flag_set_p_typed flags 2 = false := hfl
    have hmw : brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt =
        brotli_checked_meta_write_typed mt 1
          (brotli_checked_get_i64_typed mt 1)
          (brotli_checked_get_i64_typed mt 2 + 1)
          (brotli_checked_get_i64_typed mt 3) 1
          (brotli_checked_get_i64_typed mt 5)
          (brotli_checked_get_i64_typed mt 6 +
            (brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9 + 3) 16 + 1))
          1 (-1) (-1) := by
      unfold brotli_checked_step_meta_block_typed
      simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
                 hl0, show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and,
                 Bool.false_eq_true, show ¬ (brotli_checked_get_i64_typed mt 2 ≥ max_blocks) by omega,
                 show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 1) < 2) by omega,
                 hmnc, show (0 : Int) ≠ 3 by omega, hbp3, hmn, hmbits,
                 show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 3) < 16) by omega,
                 show ¬ ((4 : Int) > 4) by omega,
                 show ¬ (brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9 + 3) 16 + 1 >
                   max_uncomp - brotli_checked_get_i64_typed mt 6) by omega,
                 hbp4, decide_true, Bool.true_and,
                 show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 19) < 1) by omega,
                 hnu, hfl2, hbp5, hok, show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
    rw [hmw, meta_rc_in_bounds _ (by rw [meta_write_len]; exact hmt)]
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    all_goals
      rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ _ (by omega) (by omega)]
      rfl

/-- 16a. After any canonical 4-, 5- or 6-nibble uncompressed block, the entire
    continuation record is fixed, including metadata accumulated before this block. -/
theorem brotli_uncompressed_continuation_all_widths (buf mt : List Int)
    (pos end_v end_bit flags max_uncomp max_blocks : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) (hmb : brotli_checked_get_i64_typed mt 2 < max_blocks) :
    let bp := brotli_checked_get_i64_typed mt 9
    let mnc := brotli_checked_read_bits_typed buf (bp + 1) 2
    let mn := aFxAddInt 4 mnc
    let width := aFxShlInt mn 2
    let raw := brotli_checked_read_bits_typed buf (bp + 3) width
    let bp4 := bp + 3 + width
    let ab := brotli_checked_align_zero_byte_typed buf (bp4 + 1)
    let mlen := aFxAddInt raw 1
    brotli_checked_read_bits_typed buf bp 1 = 0 →
    (mnc = 0 ∨ mnc = 1 ∨ mnc = 2) → bp4 < end_bit →
    ¬ (mn > 4 ∧ aFxShrInt raw (aFxShlInt (aFxSubInt mn 1) 2) = 0) →
    raw + 1 ≤ max_uncomp - brotli_checked_get_i64_typed mt 6 →
    brotli_checked_read_bits_typed buf bp4 1 = 1 → 0 ≤ ab → mlen ≤ end_v - ab →
    let r := brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt
    brotli_checked_brotli_meta_rc_typed r = 2 ∧
    aI64VecRefTyped r 1 = brotli_checked_get_i64_typed mt 1 ∧
    aI64VecRefTyped r 2 = brotli_checked_get_i64_typed mt 2 + 1 ∧
    aI64VecRefTyped r 3 = brotli_checked_get_i64_typed mt 3 + 1 ∧
    aI64VecRefTyped r 4 = 0 ∧ aI64VecRefTyped r 5 = brotli_checked_get_i64_typed mt 5 ∧
    aI64VecRefTyped r 6 = brotli_checked_get_i64_typed mt 6 + (raw + 1) ∧
    aI64VecRefTyped r 7 = 0 ∧ aI64VecRefTyped r 8 = 0 ∧
    aI64VecRefTyped r 9 = aFxShlInt (aFxAddInt ab mlen) 3 := by
  intro bp mnc mn width raw bp4 ab mlen hl hm hbits hcan hcap hu ha hlen r
  have hw : 0 ≤ width := by
    unfold width mn
    rcases hm with h | h | h <;> rw [h] <;> decide
  have hr : r = brotli_checked_meta_write_typed mt 2 (brotli_checked_get_i64_typed mt 1)
      (brotli_checked_get_i64_typed mt 2 + 1) (brotli_checked_get_i64_typed mt 3 + 1) 0
      (brotli_checked_get_i64_typed mt 5) (brotli_checked_get_i64_typed mt 6 + (raw + 1)) 0 0
      (aFxShlInt (aFxAddInt ab mlen) 3) := by
    unfold r brotli_checked_step_meta_block_typed
    have hn : mnc ≠ 3 := by omega
    have hw' : ¬ (end_bit - (bp + 3) < width) := by omega
    have hb : ¬ (end_bit - bp4 < 1) := by omega
    dsimp only [mlen, ab, bp4, raw, width, mn, mnc] at hn hw' hb hcan hcap hu ha hlen ⊢
    simp only [← show bp = brotli_checked_get_i64_typed mt 9 from rfl,
               show ¬ (end_bit - bp < 1) by omega, hl, show (0 : Int) ≠ 1 by omega,
               decide_false, Bool.false_and, Bool.false_eq_true, Int.not_le.mpr hmb,
               show ¬ (end_bit - (bp + 1) < 2) by omega, show bp + 1 + 2 = bp + 3 by omega,
               hn, hw', Bool.and_eq_true, decide_eq_true_eq, and_false, hcan, Int.not_lt.mpr hcap,
               hb, hu, Int.not_lt.mpr ha, Int.not_lt.mpr hlen, ↓reduceDIte]
  rw [hr, meta_rc_in_bounds _ (by rw [meta_write_len]; exact hmt)]
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  all_goals
    rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ _ (by omega) (by omega)]
    rfl

/-- 16b. Generalized compressed meta-block dispatch covering BOTH `ISLAST = 1` (`bp5 = bp4`,
    NO `ISUNCOMPRESSED` bit!) AND `ISLAST = 0` (`bp5 = bp4 + 1`) across ALL THREE nibble widths
    (`mnc ∈ {0, 1, 2}` -> 4-, 5-, and 6-nibble `MNIBBLES`): rejects with `-8` when
    `BR-FLAG-FORBID-COMPRESSED` is set, propagates `validate-comp-hdr < 0` (`-2`), and returns
    explicit prefix-only status `rc = 1`, `meta[4] = 1`, `meta[6] = tot_u + mlen`,
    `meta[7] = 1`, `meta[8] = -1`, `meta[9] = -1` when `validate-comp-hdr = 0`. -/
theorem brotli_step_meta_block_islast_and_mnibbles_comp_policy (buf mt : List Int)
    (pos end_v end_bit flags max_uncomp max_blocks : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt)
    (hmb : brotli_checked_get_i64_typed mt 2 < max_blocks)
    (hlast_or :
      (brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9) 1 = 1 ∧
       brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9 + 1) 1 = 0) ∨
      brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9) 1 = 0)
    (let_bp2 : Int)
    (hbp2 : let_bp2 = if brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9) 1 = 1
                      then brotli_checked_get_i64_typed mt 9 + 2
                      else brotli_checked_get_i64_typed mt 9 + 1)
    (hmnc_le : brotli_checked_read_bits_typed buf let_bp2 2 = 0 ∨
               brotli_checked_read_bits_typed buf let_bp2 2 = 1 ∨
               brotli_checked_read_bits_typed buf let_bp2 2 = 2)
    (hbits_avail :
      let mnc := brotli_checked_read_bits_typed buf let_bp2 2
      let mbits := (4 + mnc) * 4
      let bp4 := let_bp2 + 2 + mbits
      bp4 + (if brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9) 1 = 1 then 0 else 1) ≤ end_bit)
    (hcan :
      let mnc := brotli_checked_read_bits_typed buf let_bp2 2
      let mn := 4 + mnc
      let mbits := mn * 4
      let raw_ml := brotli_checked_read_bits_typed buf (let_bp2 + 2) mbits
      mn > 4 → aFxShrInt raw_ml (aFxShlInt (aFxSubInt mn 1) 2) ≠ 0)
    (hbomb :
      let mnc := brotli_checked_read_bits_typed buf let_bp2 2
      let mbits := (4 + mnc) * 4
      brotli_checked_read_bits_typed buf (let_bp2 + 2) mbits + 1 ≤
        max_uncomp - brotli_checked_get_i64_typed mt 6)
    (hcomp :
      let mnc := brotli_checked_read_bits_typed buf let_bp2 2
      let bp4 := let_bp2 + 2 + (4 + mnc) * 4
      brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9) 1 = 0 →
      brotli_checked_read_bits_typed buf bp4 1 ≠ 1) :
    let mnc := brotli_checked_read_bits_typed buf let_bp2 2
    let mbits := (4 + mnc) * 4
    let raw_ml := brotli_checked_read_bits_typed buf (let_bp2 + 2) mbits
    let bp4 := let_bp2 + 2 + mbits
    let bp5 := if brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9) 1 = 1
               then bp4 else bp4 + 1
    (brotli_checked_flag_set_p_typed flags brotli_checked_br_flag_forbid_compressed_typed = true →
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt) = -8) ∧
    (brotli_checked_flag_set_p_typed flags brotli_checked_br_flag_forbid_compressed_typed = false →
      brotli_checked_validate_comp_hdr_typed buf bp5 end_bit < 0 →
      brotli_checked_brotli_meta_rc_typed
        (brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt) =
        brotli_checked_validate_comp_hdr_typed buf bp5 end_bit) ∧
    (brotli_checked_flag_set_p_typed flags brotli_checked_br_flag_forbid_compressed_typed = false →
      brotli_checked_validate_comp_hdr_typed buf bp5 end_bit = 0 →
      let r := brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt
      brotli_checked_brotli_meta_rc_typed r = 1 ∧
      aI64VecRefTyped r 1 = brotli_checked_get_i64_typed mt 1 ∧
      aI64VecRefTyped r 2 = brotli_checked_get_i64_typed mt 2 + 1 ∧
      aI64VecRefTyped r 3 = brotli_checked_get_i64_typed mt 3 ∧
      aI64VecRefTyped r 4 = 1 ∧
      aI64VecRefTyped r 5 = brotli_checked_get_i64_typed mt 5 ∧
      aI64VecRefTyped r 6 = brotli_checked_get_i64_typed mt 6 + (raw_ml + 1) ∧
      aI64VecRefTyped r 7 = 1 ∧
      aI64VecRefTyped r 8 = -1 ∧
      aI64VecRefTyped r 9 = -1) := by
  dsimp only at hbits_avail hcan hbomb hcomp ⊢
  have hstep_eq :
      let mnc := brotli_checked_read_bits_typed buf let_bp2 2
      let mbits := (4 + mnc) * 4
      let raw_ml := brotli_checked_read_bits_typed buf (let_bp2 + 2) mbits
      let bp4 := let_bp2 + 2 + mbits
      let bp5 := if brotli_checked_read_bits_typed buf (brotli_checked_get_i64_typed mt 9) 1 = 1
                 then bp4 else bp4 + 1
      brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt =
        if brotli_checked_flag_set_p_typed flags 2 = true then
          brotli_checked_meta_fail_typed mt (-8)
        else
          let crc := brotli_checked_validate_comp_hdr_typed buf bp5 end_bit
          if crc < 0 then brotli_checked_meta_fail_typed mt crc
          else brotli_checked_meta_write_typed mt 1
            (brotli_checked_get_i64_typed mt 1)
            (brotli_checked_get_i64_typed mt 2 + 1)
            (brotli_checked_get_i64_typed mt 3) 1
            (brotli_checked_get_i64_typed mt 5)
            (brotli_checked_get_i64_typed mt 6 + (raw_ml + 1))
            1 (-1) (-1) := by
    dsimp only
    rcases hlast_or with ⟨hl1, hemp0⟩ | hl0
    · -- ISLAST = 1, ISLASTEMPTY = 0, so bp5 = bp4 (NO ISUNCOMPRESSED bit!)
      have hbp2' : let_bp2 = brotli_checked_get_i64_typed mt 9 + 1 + 1 := by
        rw [hbp2]; simp only [hl1, ↓reduceIte]; omega
      rcases hmnc_le with hmnc0 | hmnc1 | hmnc2
      · -- mnc = 0 (4 nibbles, 16 bits)
        rw [hmnc0] at hbits_avail hcan hbomb ⊢
        rw [show ((4 : Int) + 0) * 4 = 16 by omega] at hbomb
        simp only [hl1, ↓reduceIte] at hbits_avail ⊢
        unfold brotli_checked_step_meta_block_typed
        simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
                   hl1, show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 1) < 1) by omega,
                   decide_true, decide_false, Bool.true_and, Bool.and_false, Bool.false_eq_true,
                   hemp0, show (0 : Int) ≠ 1 by omega, show ¬ (brotli_checked_get_i64_typed mt 2 ≥ max_blocks) by omega,
                   ← hbp2', show ¬ (end_bit - let_bp2 < 2) by omega, hmnc0, show (0 : Int) ≠ 3 by omega,
                   show aFxAddInt 4 0 = 4 by decide, show aFxShlInt 4 2 = 16 by decide,
                   show ((4 : Int) + 0) * 4 = 16 by omega,
                   show ¬ (end_bit - (let_bp2 + 2) < 16) by omega,
                   show ¬ ((4 : Int) > 4) by omega,
                   show ¬ (brotli_checked_read_bits_typed buf (let_bp2 + 2) 16 + 1 >
                     max_uncomp - brotli_checked_get_i64_typed mt 6) by omega,
                   show (1 : Int) ≠ 0 by omega, Bool.false_and, ↓reduceDIte, ↓reduceIte]
        by_cases hfl : brotli_checked_flag_set_p_typed flags 2 = true
        · simp only [hfl, ↓reduceDIte, ↓reduceIte]
        · simp only [hfl, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
          by_cases hcrc : brotli_checked_validate_comp_hdr_typed buf (let_bp2 + 2 + 16) end_bit < 0
          · simp only [hcrc, ↓reduceDIte, ↓reduceIte]
          · simp only [hcrc, ↓reduceDIte, ↓reduceIte]
      · -- mnc = 1 (5 nibbles, 20 bits)
        rw [hmnc1] at hbits_avail hcan hbomb ⊢
        rw [show ((4 : Int) + 1) * 4 = 20 by omega] at hcan hbomb
        simp only [hl1, ↓reduceIte] at hbits_avail ⊢
        have hnc : aFxShrInt (brotli_checked_read_bits_typed buf (let_bp2 + 2) 20)
            (aFxShlInt (aFxSubInt 5 1) 2) ≠ 0 := by
          have := hcan (by omega); exact this
        unfold brotli_checked_step_meta_block_typed
        simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
                   hl1, show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 1) < 1) by omega,
                   decide_true, decide_false, Bool.true_and, Bool.and_false, Bool.false_eq_true,
                   hemp0, show (0 : Int) ≠ 1 by omega, show ¬ (brotli_checked_get_i64_typed mt 2 ≥ max_blocks) by omega,
                   ← hbp2', show ¬ (end_bit - let_bp2 < 2) by omega, hmnc1, show (1 : Int) ≠ 3 by omega,
                   show aFxAddInt 4 1 = 5 by decide, show aFxShlInt 5 2 = 20 by decide,
                   show ((4 : Int) + 1) * 4 = 20 by omega,
                   show ¬ (end_bit - (let_bp2 + 2) < 20) by omega,
                   decide_eq_false hnc,
                   show ¬ (brotli_checked_read_bits_typed buf (let_bp2 + 2) 20 + 1 >
                     max_uncomp - brotli_checked_get_i64_typed mt 6) by omega,
                   show (1 : Int) ≠ 0 by omega, Bool.false_and, ↓reduceDIte, ↓reduceIte]
        by_cases hfl : brotli_checked_flag_set_p_typed flags 2 = true
        · simp only [hfl, ↓reduceDIte, ↓reduceIte]
        · simp only [hfl, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
          by_cases hcrc : brotli_checked_validate_comp_hdr_typed buf (let_bp2 + 2 + 20) end_bit < 0
          · simp only [hcrc, ↓reduceDIte, ↓reduceIte]
          · simp only [hcrc, ↓reduceDIte, ↓reduceIte]
      · -- mnc = 2 (6 nibbles, 24 bits)
        rw [hmnc2] at hbits_avail hcan hbomb ⊢
        rw [show ((4 : Int) + 2) * 4 = 24 by omega] at hcan hbomb
        simp only [hl1, ↓reduceIte] at hbits_avail ⊢
        have hnc : aFxShrInt (brotli_checked_read_bits_typed buf (let_bp2 + 2) 24)
            (aFxShlInt (aFxSubInt 6 1) 2) ≠ 0 := by
          have := hcan (by omega); exact this
        unfold brotli_checked_step_meta_block_typed
        simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
                   hl1, show ¬ (end_bit - (brotli_checked_get_i64_typed mt 9 + 1) < 1) by omega,
                   decide_true, decide_false, Bool.true_and, Bool.and_false, Bool.false_eq_true,
                   hemp0, show (0 : Int) ≠ 1 by omega, show ¬ (brotli_checked_get_i64_typed mt 2 ≥ max_blocks) by omega,
                   ← hbp2', show ¬ (end_bit - let_bp2 < 2) by omega, hmnc2, show (2 : Int) ≠ 3 by omega,
                   show aFxAddInt 4 2 = 6 by decide, show aFxShlInt 6 2 = 24 by decide,
                   show ((4 : Int) + 2) * 4 = 24 by omega,
                   show ¬ (end_bit - (let_bp2 + 2) < 24) by omega,
                   decide_eq_false hnc,
                   show ¬ (brotli_checked_read_bits_typed buf (let_bp2 + 2) 24 + 1 >
                     max_uncomp - brotli_checked_get_i64_typed mt 6) by omega,
                   show (1 : Int) ≠ 0 by omega, Bool.false_and, ↓reduceDIte, ↓reduceIte]
        by_cases hfl : brotli_checked_flag_set_p_typed flags 2 = true
        · simp only [hfl, ↓reduceDIte, ↓reduceIte]
        · simp only [hfl, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
          by_cases hcrc : brotli_checked_validate_comp_hdr_typed buf (let_bp2 + 2 + 24) end_bit < 0
          · simp only [hcrc, ↓reduceDIte, ↓reduceIte]
          · simp only [hcrc, ↓reduceDIte, ↓reduceIte]
    · -- ISLAST = 0, ISUNCOMPRESSED = 0, so bp5 = bp4 + 1
      have hbp2' : let_bp2 = brotli_checked_get_i64_typed mt 9 + 1 := by
        rw [hbp2]; simp only [hl0, show (0 : Int) ≠ 1 by omega, ↓reduceIte]
      have hnu := hcomp hl0
      rcases hmnc_le with hmnc0 | hmnc1 | hmnc2
      · -- mnc = 0 (4 nibbles, 16 bits)
        rw [hmnc0] at hbits_avail hcan hbomb hnu ⊢
        rw [show ((4 : Int) + 0) * 4 = 16 by omega] at hbomb hnu
        simp only [hl0, show (0 : Int) ≠ 1 by omega, ↓reduceIte] at hbits_avail ⊢
        unfold brotli_checked_step_meta_block_typed
        simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
                   hl0, show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and, Bool.false_eq_true,
                   show ¬ (brotli_checked_get_i64_typed mt 2 ≥ max_blocks) by omega,
                   ← hbp2', show ¬ (end_bit - let_bp2 < 2) by omega, hmnc0, show (0 : Int) ≠ 3 by omega,
                   show aFxAddInt 4 0 = 4 by decide, show aFxShlInt 4 2 = 16 by decide,
                   show ((4 : Int) + 0) * 4 = 16 by omega,
                   show ¬ (end_bit - (let_bp2 + 2) < 16) by omega,
                   show ¬ ((4 : Int) > 4) by omega,
                   show ¬ (brotli_checked_read_bits_typed buf (let_bp2 + 2) 16 + 1 >
                     max_uncomp - brotli_checked_get_i64_typed mt 6) by omega,
                   decide_true, Bool.true_and,
                   show ¬ (end_bit - (let_bp2 + 2 + 16) < 1) by omega,
                   hnu, ↓reduceDIte, ↓reduceIte]
        by_cases hfl : brotli_checked_flag_set_p_typed flags 2 = true
        · simp only [hfl, ↓reduceDIte, ↓reduceIte]
        · simp only [hfl, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
          by_cases hcrc : brotli_checked_validate_comp_hdr_typed buf (let_bp2 + 2 + 16 + 1) end_bit < 0
          · simp only [hcrc, ↓reduceDIte, ↓reduceIte]
          · simp only [hcrc, ↓reduceDIte, ↓reduceIte]
      · -- mnc = 1 (5 nibbles, 20 bits)
        rw [hmnc1] at hbits_avail hcan hbomb hnu ⊢
        rw [show ((4 : Int) + 1) * 4 = 20 by omega] at hcan hbomb hnu
        simp only [hl0, show (0 : Int) ≠ 1 by omega, ↓reduceIte] at hbits_avail ⊢
        have hnc : aFxShrInt (brotli_checked_read_bits_typed buf (let_bp2 + 2) 20)
            (aFxShlInt (aFxSubInt 5 1) 2) ≠ 0 := by
          have := hcan (by omega); exact this
        unfold brotli_checked_step_meta_block_typed
        simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
                   hl0, show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and, Bool.false_eq_true,
                   show ¬ (brotli_checked_get_i64_typed mt 2 ≥ max_blocks) by omega,
                   ← hbp2', show ¬ (end_bit - let_bp2 < 2) by omega, hmnc1, show (1 : Int) ≠ 3 by omega,
                   show aFxAddInt 4 1 = 5 by decide, show aFxShlInt 5 2 = 20 by decide,
                   show ((4 : Int) + 1) * 4 = 20 by omega,
                   show ¬ (end_bit - (let_bp2 + 2) < 20) by omega,
                   decide_true, Bool.true_and, decide_eq_false hnc, Bool.and_false,
                   show ¬ (brotli_checked_read_bits_typed buf (let_bp2 + 2) 20 + 1 >
                     max_uncomp - brotli_checked_get_i64_typed mt 6) by omega,
                   show ¬ (end_bit - (let_bp2 + 2 + 20) < 1) by omega,
                   hnu, ↓reduceDIte, ↓reduceIte]
        by_cases hfl : brotli_checked_flag_set_p_typed flags 2 = true
        · simp only [hfl, ↓reduceDIte, ↓reduceIte]
        · simp only [hfl, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
          by_cases hcrc : brotli_checked_validate_comp_hdr_typed buf (let_bp2 + 2 + 20 + 1) end_bit < 0
          · simp only [hcrc, ↓reduceDIte, ↓reduceIte]
          · simp only [hcrc, ↓reduceDIte, ↓reduceIte]
      · -- mnc = 2 (6 nibbles, 24 bits)
        rw [hmnc2] at hbits_avail hcan hbomb hnu ⊢
        rw [show ((4 : Int) + 2) * 4 = 24 by omega] at hcan hbomb hnu
        simp only [hl0, show (0 : Int) ≠ 1 by omega, ↓reduceIte] at hbits_avail ⊢
        have hnc : aFxShrInt (brotli_checked_read_bits_typed buf (let_bp2 + 2) 24)
            (aFxShlInt (aFxSubInt 6 1) 2) ≠ 0 := by
          have := hcan (by omega); exact this
        unfold brotli_checked_step_meta_block_typed
        simp only [show ¬ (end_bit - brotli_checked_get_i64_typed mt 9 < 1) by omega,
                   hl0, show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and, Bool.false_eq_true,
                   show ¬ (brotli_checked_get_i64_typed mt 2 ≥ max_blocks) by omega,
                   ← hbp2', show ¬ (end_bit - let_bp2 < 2) by omega, hmnc2, show (2 : Int) ≠ 3 by omega,
                   show aFxAddInt 4 2 = 6 by decide, show aFxShlInt 6 2 = 24 by decide,
                   show ((4 : Int) + 2) * 4 = 24 by omega,
                   show ¬ (end_bit - (let_bp2 + 2) < 24) by omega,
                   decide_true, Bool.true_and, decide_eq_false hnc, Bool.and_false,
                   show ¬ (brotli_checked_read_bits_typed buf (let_bp2 + 2) 24 + 1 >
                     max_uncomp - brotli_checked_get_i64_typed mt 6) by omega,
                   show ¬ (end_bit - (let_bp2 + 2 + 24) < 1) by omega,
                   hnu, ↓reduceDIte, ↓reduceIte]
        by_cases hfl : brotli_checked_flag_set_p_typed flags 2 = true
        · simp only [hfl, ↓reduceDIte, ↓reduceIte]
        · simp only [hfl, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
          by_cases hcrc : brotli_checked_validate_comp_hdr_typed buf (let_bp2 + 2 + 24 + 1) end_bit < 0
          · simp only [hcrc, ↓reduceDIte, ↓reduceIte]
          · simp only [hcrc, ↓reduceDIte, ↓reduceIte]
  dsimp only at hstep_eq
  refine ⟨?_, ?_, ?_⟩
  · intro hfl
    have hfl2 : brotli_checked_flag_set_p_typed flags 2 = true := hfl
    rw [hstep_eq]; simp only [hfl2, ↓reduceIte]; rw [meta_fail_rc mt _ hmt]
  · intro hfl hneg
    have hfl2 : brotli_checked_flag_set_p_typed flags 2 = false := hfl
    rw [hstep_eq]; simp only [hfl2, Bool.false_eq_true, hneg, ↓reduceIte]
    rw [meta_fail_rc mt _ hmt]
  · intro hfl hok
    have hfl2 : brotli_checked_flag_set_p_typed flags 2 = false := hfl
    have hmw : brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_uncomp max_blocks mt =
        brotli_checked_meta_write_typed mt 1
          (brotli_checked_get_i64_typed mt 1)
          (brotli_checked_get_i64_typed mt 2 + 1)
          (brotli_checked_get_i64_typed mt 3) 1
          (brotli_checked_get_i64_typed mt 5)
          (brotli_checked_get_i64_typed mt 6 +
            (brotli_checked_read_bits_typed buf (let_bp2 + 2)
              ((4 + brotli_checked_read_bits_typed buf let_bp2 2) * 4) + 1))
          1 (-1) (-1) := by
      rw [hstep_eq]; simp only [hfl2, Bool.false_eq_true, hok, show ¬ ((0 : Int) < 0) by omega, ↓reduceIte]
    rw [hmw, meta_rc_in_bounds _ (by rw [meta_write_len]; exact hmt)]
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    all_goals
      rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ _ (by omega) (by omega)]
      rfl

private theorem align_zero_byte_bounds (buf : List Int) (bitpos pos end_v : Int)
    (hpos : 0 ≤ pos) (hend : end_v ≤ 144115188075855871)
    (hlo : pos * 8 ≤ bitpos) (hhi : bitpos ≤ end_v * 8)
    (hok : 0 ≤ brotli_checked_align_zero_byte_typed buf bitpos) :
    pos ≤ brotli_checked_align_zero_byte_typed buf bitpos ∧
    brotli_checked_align_zero_byte_typed buf bitpos ≤ end_v := by
  have hlt : bitpos < aFxHalf := by unfold aFxHalf; omega
  have hbp : aFxShrInt bitpos 3 = bitpos / 8 := fxShr3_of_bounds (by omega) hlt
  have hbo : aFxAndInt bitpos 7 = bitpos % 8 := fxAnd7_of_bounds (by omega) hlt
  unfold brotli_checked_align_zero_byte_typed at hok ⊢
  dsimp only at hok ⊢
  rw [hbp, hbo] at hok ⊢
  by_cases h0 : bitpos % 8 = 0
  · simp only [h0, ↓reduceDIte] at hok ⊢; omega
  · simp only [h0, ↓reduceDIte] at hok ⊢
    by_cases hz : aFxShrInt (brotli_checked_get_u8_typed buf (bitpos / 8)) (bitpos % 8) = 0
    · simp only [hz, ↓reduceDIte] at hok ⊢; omega
    · simp only [hz, ↓reduceDIte] at hok; omega

private theorem parse_metadata_end_bounds (buf : List Int) (bp pos end_v : Int)
    (hpos : 0 ≤ pos) (hend : end_v ≤ 144115188075855871)
    (hlo : pos * 8 ≤ bp) (hhi : bp ≤ end_v * 8)
    (hok : 0 ≤ brotli_checked_parse_metadata_end_typed buf bp end_v (end_v * 8)) :
    pos ≤ brotli_checked_parse_metadata_end_typed buf bp end_v (end_v * 8) ∧
    brotli_checked_parse_metadata_end_typed buf bp end_v (end_v * 8) ≤ end_v := by
  unfold brotli_checked_parse_metadata_end_typed at hok ⊢
  dsimp only at hok ⊢
  by_cases h3 : end_v * 8 - bp < 3
  · simp only [h3, ↓reduceDIte] at hok; omega
  simp only [h3, ↓reduceDIte] at hok ⊢
  by_cases hres : (!decide (brotli_checked_read_bits_typed buf bp 1 = 0)) = true
  · simp only [hres, Bool.false_eq_true, ↓reduceDIte] at hok; omega
  simp only [hres, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
  by_cases hms0 : brotli_checked_read_bits_typed buf (bp + 1) 2 = 0
  · simp only [hms0, ↓reduceDIte] at hok ⊢
    exact align_zero_byte_bounds buf (bp + 3) pos end_v hpos hend (by omega) (by omega) hok
  simp only [hms0, ↓reduceDIte] at hok ⊢
  let mskip := brotli_checked_read_bits_typed buf (bp + 1) 2
  let lbits := aFxShlInt mskip 3
  by_cases hlbits : end_v * 8 - (bp + 3) < lbits
  · simp only [hlbits, mskip, lbits, ↓reduceDIte] at hok; omega
  simp only [hlbits, mskip, lbits, ↓reduceDIte] at hok ⊢
  let raw := brotli_checked_read_bits_typed buf (bp + 3) lbits
  by_cases hcanon : (decide (mskip > 1) && decide (aFxShrInt raw (aFxShlInt (aFxSubInt mskip 1) 3) = 0)) = true
  · simp only [hcanon, mskip, lbits, raw, Bool.false_eq_true, ↓reduceDIte] at hok; omega
  simp only [hcanon, mskip, lbits, raw, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
  let ab := brotli_checked_align_zero_byte_typed buf (bp + 3 + lbits)
  by_cases hab0 : ab < 0
  · simp only [hab0, mskip, lbits, raw, ab, ↓reduceDIte] at hok
    dsimp only [ab, lbits, mskip] at hab0; omega
  simp only [hab0, mskip, lbits, raw, ab, ↓reduceDIte] at hok ⊢
  by_cases hskip : raw + 1 > end_v - ab
  · simp only [hskip, mskip, lbits, raw, ab, ↓reduceDIte] at hok; omega
  simp only [hskip, mskip, lbits, raw, ab, ↓reduceDIte] at hok ⊢
  have hms_b := read_bits_bounds buf (bp + 1) 2 (by omega) (by omega)
  have h22 : (2 : Int) ^ (2 : Int).toNat = 4 := by decide
  rw [h22] at hms_b
  have hl_eq : lbits = mskip * 8 := fxShl3_of_bounds (by omega) (by omega)
  have hraw_b := read_bits_bounds buf (bp + 3) lbits (by omega) (by omega)
  have hab_b := align_zero_byte_bounds buf (bp + 3 + lbits) pos end_v hpos hend (by omega) (by omega) (by omega)
  dsimp only [ab, raw, lbits, mskip] at hraw_b hab_b hskip
  exact ⟨by omega, by omega⟩

private theorem finish_framed_span_inv (mt : List Int)
    (pos end_v flags wbits end_byte mblks ublks mdblks tot_u : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) (hlo : pos ≤ end_byte) (hhi : end_byte ≤ end_v) :
    let r := brotli_checked_finish_framed_typed mt pos end_v flags wbits end_byte mblks ublks mdblks tot_u
    10 ≤ aI64VecLenTyped r ∧
    brotli_checked_get_i64_typed r 0 ≠ 2 ∧
    (brotli_checked_get_i64_typed r 0 = 0 →
      0 ≤ aI64VecRefTyped r 9 ∧ aI64VecRefTyped r 9 ≤ end_v - pos ∧
      0 ≤ aI64VecRefTyped r 8 ∧ aI64VecRefTyped r 8 ≤ end_v - pos ∧
      aI64VecRefTyped r 9 + aI64VecRefTyped r 8 = end_v - pos) := by
  dsimp only
  have hfail : ∀ e : Int, e < 0 →
      10 ≤ aI64VecLenTyped (brotli_checked_meta_fail_typed mt e) ∧
      brotli_checked_get_i64_typed (brotli_checked_meta_fail_typed mt e) 0 ≠ 2 ∧
      (brotli_checked_get_i64_typed (brotli_checked_meta_fail_typed mt e) 0 = 0 →
        0 ≤ aI64VecRefTyped (brotli_checked_meta_fail_typed mt e) 9 ∧
        aI64VecRefTyped (brotli_checked_meta_fail_typed mt e) 9 ≤ end_v - pos ∧
        0 ≤ aI64VecRefTyped (brotli_checked_meta_fail_typed mt e) 8 ∧
        aI64VecRefTyped (brotli_checked_meta_fail_typed mt e) 8 ≤ end_v - pos ∧
        aI64VecRefTyped (brotli_checked_meta_fail_typed mt e) 9 +
          aI64VecRefTyped (brotli_checked_meta_fail_typed mt e) 8 = end_v - pos) := by
    intro e he
    refine ⟨by rw [meta_fail_len]; exact hmt, ?_, ?_⟩
    · unfold brotli_checked_meta_fail_typed; rw [meta_write_get0 mt hmt]; omega
    · unfold brotli_checked_meta_fail_typed; rw [meta_write_get0 mt hmt]; omega
  unfold brotli_checked_finish_framed_typed; dsimp only
  by_cases hc1 : (if _h : end_v - end_byte > 0 then brotli_checked_flag_set_p_typed flags 4 else false) = true
  · simp only [hc1, Bool.false_eq_true, ↓reduceDIte]; exact hfail _ (by omega)
  · simp only [hc1, Bool.false_eq_true, ↓reduceDIte]
    by_cases hc2 : (if _h : tot_u = 0 then brotli_checked_flag_set_p_typed flags 16 else false) = true
    · simp only [hc2, Bool.false_eq_true, ↓reduceDIte]; exact hfail _ (by omega)
    · simp only [hc2, Bool.false_eq_true, ↓reduceDIte]
      refine ⟨by rw [meta_write_len]; exact hmt, ?_, ?_⟩
      · rw [meta_write_get0 mt hmt]; omega
      · intro _
        rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ 9 (by omega) (by omega),
            meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ 8 (by omega) (by omega)]
        omega

private theorem finish_framed_span_inv_step (mt : List Int)
    (pos end_v flags wbits end_byte mblks ublks mdblks tot_u : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) (heb_lo : pos ≤ end_byte) (heb_hi : end_byte ≤ end_v) :
    let r := brotli_checked_finish_framed_typed mt pos end_v flags wbits end_byte mblks ublks mdblks tot_u
    10 ≤ aI64VecLenTyped r ∧
    (brotli_checked_get_i64_typed r 0 = 2 →
      pos * 8 ≤ brotli_checked_get_i64_typed r 9 ∧
      brotli_checked_get_i64_typed r 9 ≤ end_v * 8) ∧
    (brotli_checked_get_i64_typed r 0 = 0 →
      0 ≤ aI64VecRefTyped r 9 ∧ aI64VecRefTyped r 9 ≤ end_v - pos ∧
      0 ≤ aI64VecRefTyped r 8 ∧ aI64VecRefTyped r 8 ≤ end_v - pos ∧
      aI64VecRefTyped r 9 + aI64VecRefTyped r 8 = end_v - pos) :=
  let hff := finish_framed_span_inv mt pos end_v flags wbits end_byte mblks ublks mdblks tot_u hmt heb_lo heb_hi
  ⟨hff.1, fun h => False.elim (hff.2.1 h), hff.2.2⟩

private theorem step_meta_block_span_inv (buf mt : List Int)
    (pos end_v flags max_uncomp max_blocks : Int)
    (hpos : 0 ≤ pos) (hpe : pos ≤ end_v) (hend : end_v ≤ 144115188075855871)
    (hmt : 10 ≤ aI64VecLenTyped mt)
    (hbp_lo : pos * 8 ≤ brotli_checked_get_i64_typed mt 9)
    (hbp_hi : brotli_checked_get_i64_typed mt 9 ≤ end_v * 8) :
    let r := brotli_checked_step_meta_block_typed buf pos end_v (end_v * 8) flags max_uncomp max_blocks mt
    10 ≤ aI64VecLenTyped r ∧
    (brotli_checked_get_i64_typed r 0 = 2 →
      pos * 8 ≤ brotli_checked_get_i64_typed r 9 ∧
      brotli_checked_get_i64_typed r 9 ≤ end_v * 8) ∧
    (brotli_checked_get_i64_typed r 0 = 0 →
      0 ≤ aI64VecRefTyped r 9 ∧ aI64VecRefTyped r 9 ≤ end_v - pos ∧
      0 ≤ aI64VecRefTyped r 8 ∧ aI64VecRefTyped r 8 ≤ end_v - pos ∧
      aI64VecRefTyped r 9 + aI64VecRefTyped r 8 = end_v - pos) := by
  have hfail : ∀ e : Int, e < 0 →
      10 ≤ aI64VecLenTyped (brotli_checked_meta_fail_typed mt e) ∧
      (brotli_checked_get_i64_typed (brotli_checked_meta_fail_typed mt e) 0 = 2 →
        pos * 8 ≤ brotli_checked_get_i64_typed (brotli_checked_meta_fail_typed mt e) 9 ∧
        brotli_checked_get_i64_typed (brotli_checked_meta_fail_typed mt e) 9 ≤ end_v * 8) ∧
      (brotli_checked_get_i64_typed (brotli_checked_meta_fail_typed mt e) 0 = 0 →
        0 ≤ aI64VecRefTyped (brotli_checked_meta_fail_typed mt e) 9 ∧
        aI64VecRefTyped (brotli_checked_meta_fail_typed mt e) 9 ≤ end_v - pos ∧
        0 ≤ aI64VecRefTyped (brotli_checked_meta_fail_typed mt e) 8 ∧
        aI64VecRefTyped (brotli_checked_meta_fail_typed mt e) 8 ≤ end_v - pos ∧
        aI64VecRefTyped (brotli_checked_meta_fail_typed mt e) 9 +
          aI64VecRefTyped (brotli_checked_meta_fail_typed mt e) 8 = end_v - pos) := by
    intro e he
    refine ⟨by rw [meta_fail_len]; exact hmt, ?_, ?_⟩
    · unfold brotli_checked_meta_fail_typed; rw [meta_write_get0 mt hmt]; omega
    · unfold brotli_checked_meta_fail_typed; rw [meta_write_get0 mt hmt]; omega
  dsimp only
  unfold brotli_checked_step_meta_block_typed; dsimp only
  let bp := brotli_checked_get_i64_typed mt 9
  by_cases h1 : end_v * 8 - bp < 1
  · simp only [h1, bp, ↓reduceDIte]; exact hfail _ (by omega)
  simp only [h1, bp, ↓reduceDIte]
  let is_last := brotli_checked_read_bits_typed buf bp 1
  by_cases h2 : (decide (is_last = 1) && decide (end_v * 8 - (bp + 1) < 1)) = true
  · simp only [h2, bp, is_last, Bool.false_eq_true, ↓reduceDIte]; exact hfail _ (by omega)
  simp only [h2, bp, is_last, Bool.false_eq_true, ↓reduceDIte]
  let is_empty := if _h : is_last = 1 then brotli_checked_read_bits_typed buf (bp + 1) 1 else 0
  let bp2 := if _h : is_last = 1 then bp + 1 + 1 else bp + 1
  have hbp2_b : pos * 8 ≤ bp2 ∧ bp2 ≤ end_v * 8 := by
    dsimp only [bp2]; split
    · rename_i hl1; simp only [hl1, decide_true, Bool.true_and, decide_eq_true_eq] at h2; omega
    · omega
  by_cases hle : (decide (is_last = 1) && decide (is_empty = 1)) = true
  · simp only [hle, bp, is_last, is_empty, Bool.false_eq_true, ↓reduceDIte]
    by_cases hab : brotli_checked_align_zero_byte_typed buf bp2 < 0
    · simp only [hab, bp, is_last, bp2, Bool.false_eq_true, ↓reduceDIte]; exact hfail _ hab
    simp only [hab, bp, is_last, bp2, Bool.false_eq_true, ↓reduceDIte]
    have hab_b := align_zero_byte_bounds buf bp2 pos end_v hpos hend hbp2_b.1 hbp2_b.2 (by omega)
    exact finish_framed_span_inv_step mt pos end_v flags _ _ _ _ _ _ hmt hab_b.1 hab_b.2
  simp only [hle, bp, is_last, is_empty, Bool.false_eq_true, ↓reduceDIte]
  by_cases hmb : brotli_checked_get_i64_typed mt 2 ≥ max_blocks
  · simp only [hmb, ↓reduceDIte]; exact hfail _ (by omega)
  simp only [hmb, ↓reduceDIte]
  by_cases h3 : end_v * 8 - bp2 < 2
  · simp only [h3, bp, is_last, bp2, ↓reduceDIte]; exact hfail _ (by omega)
  simp only [h3, bp, is_last, bp2, ↓reduceDIte]
  let mnc := brotli_checked_read_bits_typed buf bp2 2
  by_cases hmnc3 : mnc = 3
  · simp only [hmnc3, bp, is_last, bp2, mnc, ↓reduceDIte]
    by_cases hfm : brotli_checked_flag_set_p_typed flags 1 = true
    · simp only [hfm, Bool.false_eq_true, ↓reduceDIte]; exact hfail _ (by omega)
    simp only [hfm, Bool.false_eq_true, ↓reduceDIte]
    let nb := brotli_checked_parse_metadata_end_typed buf (bp2 + 2) end_v (end_v * 8)
    by_cases hnb : nb < 0
    · simp only [hnb, bp, is_last, bp2, nb, Bool.false_eq_true, ↓reduceDIte]; exact hfail _ hnb
    simp only [hnb, bp, is_last, bp2, nb, Bool.false_eq_true, ↓reduceDIte]
    have hnb_b := parse_metadata_end_bounds buf (bp2 + 2) pos end_v hpos hend (by omega) (by omega) (by omega)
    by_cases hl1 : is_last = 1
    · simp only [hl1, bp, is_last, Bool.false_eq_true, ↓reduceDIte]
      simp only [bp2, hl1, bp, is_last, ↓reduceDIte] at hnb_b
      exact finish_framed_span_inv_step mt pos end_v flags _ _ _ _ _ _ hmt hnb_b.1 hnb_b.2
    · simp only [hl1, bp, is_last, Bool.false_eq_true, ↓reduceDIte]
      simp only [bp2, hl1, bp, is_last, ↓reduceDIte] at hnb_b
      refine ⟨by rw [meta_write_len]; exact hmt, ?_, ?_⟩
      · intro _
        rw [meta_write_get9 mt hmt, fxShl3_of_bounds (by omega) (by omega)]
        omega
      · rw [meta_write_get0 mt hmt]; omega
  simp only [hmnc3, bp, is_last, bp2, mnc, ↓reduceDIte]
  have hmnc_b := read_bits_bounds buf bp2 2 (by omega) (by omega)
  have h22 : (2 : Int) ^ (2 : Int).toNat = 4 := by decide
  rw [h22] at hmnc_b
  let mn := aFxAddInt 4 mnc
  have hmn_eq : mn = 4 + mnc := fxAdd_of_bounds (by omega) (by omega) (by unfold aFxHalf; omega)
  let mbits := aFxShlInt mn 2
  have hmb_eq : mbits = (4 + mnc) * 4 := by
    dsimp only [mbits]; rw [hmn_eq, fxShl_small (by omega) (by omega) (by omega) (by omega)]
    have h22' : (2 : Int) ^ (2 : Int).toNat = 4 := by decide
    rw [h22']
  by_cases hmb_ok : end_v * 8 - (bp2 + 2) < mbits
  · simp only [hmb_ok, bp, is_last, bp2, mnc, mn, mbits, ↓reduceDIte]; exact hfail _ (by omega)
  simp only [hmb_ok, bp, is_last, bp2, mnc, mn, mbits, ↓reduceDIte]
  let raw_ml := brotli_checked_read_bits_typed buf (bp2 + 2) mbits
  by_cases hnc : (decide (mn > 4) && decide (aFxShrInt raw_ml (aFxShlInt (aFxSubInt mn 1) 2) = 0)) = true
  · simp only [hnc, bp, is_last, bp2, mnc, mn, mbits, raw_ml, Bool.false_eq_true, ↓reduceDIte]; exact hfail _ (by omega)
  simp only [hnc, bp, is_last, bp2, mnc, mn, mbits, raw_ml, Bool.false_eq_true, ↓reduceDIte]
  by_cases hbomb : raw_ml + 1 > max_uncomp - brotli_checked_get_i64_typed mt 6
  · simp only [hbomb, bp, is_last, bp2, mnc, mn, mbits, raw_ml, Bool.false_eq_true, ↓reduceDIte]; exact hfail _ (by omega)
  simp only [hbomb, bp, is_last, bp2, mnc, mn, mbits, raw_ml, Bool.false_eq_true, ↓reduceDIte]
  by_cases h4 : (decide (is_last = 0) && decide (end_v * 8 - (bp2 + 2 + mbits) < 1)) = true
  · simp only [h4, bp, is_last, bp2, mnc, mn, mbits, Bool.false_eq_true, ↓reduceDIte]; exact hfail _ (by omega)
  simp only [h4, bp, is_last, bp2, mnc, mn, mbits, Bool.false_eq_true, ↓reduceDIte]
  let is_uncomp := if _h : is_last = 1 then 0 else brotli_checked_read_bits_typed buf (bp2 + 2 + mbits) 1
  let bp5 := if _h : is_last = 1 then bp2 + 2 + mbits else bp2 + 2 + mbits + 1
  have hbp5_b : pos * 8 ≤ bp5 ∧ bp5 ≤ end_v * 8 := by
    have hrb_b := read_bits_bounds buf bp 1 (by omega) (by omega)
    have h21 : (2 : Int) ^ (1 : Int).toNat = 2 := by decide
    rw [h21] at hrb_b
    dsimp only [bp5]; split
    · omega
    · rename_i hne1
      have hl0 : is_last = 0 := by omega
      simp only [hl0, decide_true, Bool.true_and, decide_eq_true_eq] at h4
      omega
  by_cases hu : is_uncomp = 1
  · simp only [hu, bp, is_last, bp2, mnc, mn, mbits, is_uncomp, ↓reduceDIte]
    let ab := brotli_checked_align_zero_byte_typed buf bp5
    by_cases hab : ab < 0
    · simp only [hab, bp, is_last, bp2, mnc, mn, mbits, bp5, ab, ↓reduceDIte]; exact hfail _ hab
    simp only [hab, bp, is_last, bp2, mnc, mn, mbits, bp5, ab, ↓reduceDIte]
    let mlen := aFxAddInt raw_ml 1
    by_cases htr : mlen > end_v - ab
    · simp only [htr, bp, is_last, bp2, mnc, mn, mbits, raw_ml, bp5, ab, mlen, Bool.false_eq_true, ↓reduceDIte]; exact hfail _ (by omega)
    simp only [htr, bp, is_last, bp2, mnc, mn, mbits, raw_ml, bp5, ab, mlen, Bool.false_eq_true, ↓reduceDIte]
    have hab_b := align_zero_byte_bounds buf bp5 pos end_v hpos hend hbp5_b.1 hbp5_b.2 (by omega)
    have hraw_b := read_bits_bounds buf (bp2 + 2) mbits (by omega) (by omega)
    have hpow_hi : (2 : Int) ^ mbits.toNat ≤ 16777216 := by
      have ⟨_, hhi⟩ := pow2_int_bounds mbits.toNat (by omega)
      exact hhi
    have hml_eq : mlen = raw_ml + 1 :=
      fxAdd_of_bounds hraw_b.1 (by omega) (by unfold aFxHalf; omega)
    have hnext_eq : aFxAddInt ab mlen = ab + mlen :=
      fxAdd_of_bounds (by omega) (by omega) (by unfold aFxHalf; omega)
    refine ⟨by rw [meta_write_len]; exact hmt, ?_, ?_⟩
    · intro _
      rw [meta_write_get9 mt hmt]
      change pos * 8 ≤ aFxShlInt (aFxAddInt ab mlen) 3 ∧ aFxShlInt (aFxAddInt ab mlen) 3 ≤ end_v * 8
      rw [hnext_eq, fxShl3_of_bounds (by omega) (by omega)]
      omega
    · rw [meta_write_get0 mt hmt]; omega
  · simp only [hu, bp, is_last, bp2, mnc, mn, mbits, is_uncomp, ↓reduceDIte]
    by_cases hfc : brotli_checked_flag_set_p_typed flags 2 = true
    · simp only [hfc, ↓reduceDIte]; exact hfail _ (by omega)
    simp only [hfc, ↓reduceDIte]
    by_cases hcrc : brotli_checked_validate_comp_hdr_typed buf bp5 (end_v * 8) < 0
    · simp only [hcrc, bp, is_last, bp2, mnc, mn, mbits, bp5, ↓reduceDIte]; exact hfail _ hcrc
    simp only [hcrc, bp, is_last, bp2, mnc, mn, mbits, bp5, Bool.false_eq_true, ↓reduceDIte]
    refine ⟨by rw [meta_write_len]; exact hmt, ?_, ?_⟩
    · rw [meta_write_get0 mt hmt]; omega
    · rw [meta_write_get0 mt hmt]; omega

private theorem meta_loop_span_sound (buf : List Int)
    (pos end_v flags max_uncomp max_blocks : Int)
    (hpos : 0 ≤ pos) (hpe : pos ≤ end_v) (hend : end_v ≤ 144115188075855871) :
    ∀ (k : Nat) (mt : List Int),
      10 ≤ aI64VecLenTyped mt →
      pos * 8 ≤ brotli_checked_get_i64_typed mt 9 →
      brotli_checked_get_i64_typed mt 9 ≤ end_v * 8 →
      let r := brotli_checked_meta_loop_typed buf pos end_v (end_v * 8) flags max_uncomp max_blocks (k : Int) mt (by omega)
      10 ≤ aI64VecLenTyped r ∧
      (brotli_checked_brotli_meta_rc_typed r = 0 →
        0 ≤ aI64VecRefTyped r 9 ∧ aI64VecRefTyped r 9 ≤ end_v - pos ∧
        0 ≤ aI64VecRefTyped r 8 ∧ aI64VecRefTyped r 8 ≤ end_v - pos ∧
        aI64VecRefTyped r 9 + aI64VecRefTyped r 8 = end_v - pos) := by
  intro k
  induction k with
  | zero =>
    intro mt hmt _ _
    dsimp only
    rw [brotli_checked_meta_loop_typed]
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    refine ⟨by rw [meta_fail_len]; exact hmt, ?_⟩
    rw [meta_fail_rc mt (-6) hmt]; omega
  | succ k ih =>
    intro mt hmt hlo hhi
    dsimp only
    rw [brotli_checked_meta_loop_typed]
    simp only [show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
    have hstep := step_meta_block_span_inv buf mt pos end_v flags max_uncomp max_blocks
      hpos hpe hend hmt hlo hhi
    by_cases hcont : brotli_checked_get_i64_typed
        (brotli_checked_step_meta_block_typed buf pos end_v (end_v * 8) flags max_uncomp max_blocks mt) 0 = 2
    · simp only [hcont, ↓reduceDIte]
      have hsub : ((k + 1 : Nat) : Int) - 1 = (k : Int) := by omega
      simp only [hsub]
      exact ih _ hstep.1 (hstep.2.1 hcont).1 (hstep.2.1 hcont).2
    · simp only [hcont, ↓reduceDIte]
      refine ⟨hstep.1, ?_⟩
      intro hrc0
      rw [meta_rc_in_bounds _ hstep.1] at hrc0
      exact hstep.2.2 (by rw [get_i64_in_bounds _ 0 (by omega) (by omega)]; exact hrc0)

/-- 17. End-to-end `meta-loop` fuel exhaustion (`-6`), step termination/recursion (internal
    continue sentinel `2`; `rc = 1` terminates immediately), top-level `brotli-validate-into`
    dispatch wiring, and UNIVERSAL span soundness on complete acceptance (`rc = 0`):
    `0 <= consumed_bytes <= slen`, `0 <= trailing_bytes <= slen`, and
    `consumed_bytes + trailing_bytes = slen`. -/
theorem brotli_meta_loop_fuel_and_dispatch_wiring (buf mt : List Int)
    (off slen flags max_wbits max_uncomp max_blocks fuel : Int)
    (hfuel : fuel ≥ 0) :
    (brotli_checked_meta_loop_typed buf off (off + slen) ((off + slen) * 8) flags
      max_uncomp max_blocks 0 mt (by omega) = brotli_checked_meta_fail_typed mt (-6)) ∧
    (0 < fuel →
      let m2 := brotli_checked_step_meta_block_typed buf off (off + slen) ((off + slen) * 8)
                  flags max_uncomp max_blocks mt
      brotli_checked_get_i64_typed m2 0 ≠ 2 →
      brotli_checked_meta_loop_typed buf off (off + slen) ((off + slen) * 8) flags
        max_uncomp max_blocks fuel mt hfuel = m2) ∧
    (∀ (hvalid : 10 ≤ aI64VecLenTyped mt ∧
      brotli_checked_brotli_flags_valid_p_typed flags = true ∧
      10 ≤ max_wbits ∧ max_wbits ≤ 24 ∧ 0 ≤ max_uncomp ∧ 0 < max_blocks ∧
      brotli_checked_check_span_typed (aU8VecLenTyped buf) off slen = true ∧
      off + slen ≤ 144115188075855871 ∧ 0 < slen ∧
      0 ≤ brotli_checked_decode_wbits_val_typed buf (aFxShlInt off 3)
            (aFxShlInt (aFxAddInt off slen) 3) ∧
      brotli_checked_decode_wbits_val_typed buf (aFxShlInt off 3)
            (aFxShlInt (aFxAddInt off slen) 3) ≤ max_wbits ∧
      ¬ (brotli_checked_flag_set_p_typed flags 8 = true ∧
         brotli_checked_decode_wbits_val_typed buf (aFxShlInt off 3)
           (aFxShlInt (aFxAddInt off slen) 3) > 16)),
      let end_v := aFxAddInt off slen
      let start_bit := aFxShlInt off 3
      let end_bit := aFxShlInt end_v 3
      let wb := brotli_checked_decode_wbits_val_typed buf start_bit end_bit
      let bp := start_bit + brotli_checked_decode_wbits_bits_typed buf start_bit
      let f0 := if max_blocks < slen + 2 then max_blocks + 1 else slen + 2
      let m0 := brotli_checked_meta_write_typed mt 2 wb 0 0 0 0 0 0 0 bp
      brotli_checked_brotli_validate_into_typed buf off slen flags max_wbits max_uncomp max_blocks mt =
        brotli_checked_meta_loop_typed buf off end_v end_bit flags max_uncomp max_blocks f0 m0
          (by dsimp only [f0]; split <;> omega)) ∧
    (let r := brotli_checked_brotli_validate_into_typed buf off slen flags max_wbits max_uncomp max_blocks mt
     brotli_checked_brotli_meta_rc_typed r = 0 →
       0 ≤ aI64VecRefTyped r 9 ∧ aI64VecRefTyped r 9 ≤ slen ∧
       0 ≤ aI64VecRefTyped r 8 ∧ aI64VecRefTyped r 8 ≤ slen ∧
       aI64VecRefTyped r 9 + aI64VecRefTyped r 8 = slen) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · unfold brotli_checked_meta_loop_typed; simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
  · intro hpos m2 hne
    rw [brotli_checked_meta_loop_typed]
    simp only [show ¬ (fuel ≤ 0) by omega, ↓reduceDIte]
    dsimp only [m2] at hne ⊢
    simp only [hne, ↓reduceDIte]
  · intro ⟨hmt, hfl, hwb0, hwb1, hmu, hmb, hsp, hlim, hslen, hwb_ge, hwb_le, hwb16⟩
    dsimp only
    unfold brotli_checked_brotli_validate_into_typed
    have h16f : ((brotli_checked_flag_set_p_typed flags 8) &&
        (decide (brotli_checked_decode_wbits_val_typed buf (aFxShlInt off 3)
          (aFxShlInt (aFxAddInt off slen) 3) > 16))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
      cases h : brotli_checked_flag_set_p_typed flags 8
      · exact Or.inl rfl
      · exact Or.inr (fun hgt => hwb16 ⟨h, hgt⟩)
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hfl, Bool.not_true,
               show ¬ (max_wbits < 10) by omega, show ¬ (max_wbits > 24) by omega,
               show ¬ (max_uncomp < 0) by omega, show ¬ (max_blocks ≤ 0) by omega,
               hsp, show ¬ (off + slen > 144115188075855871) by omega,
               decide_false, Bool.false_eq_true, show slen ≠ 0 by omega,
               show ¬ (brotli_checked_decode_wbits_val_typed buf (aFxShlInt off 3)
                         (aFxShlInt (aFxAddInt off slen) 3) < 0) by omega,
               show ¬ (brotli_checked_decode_wbits_val_typed buf (aFxShlInt off 3)
                         (aFxShlInt (aFxAddInt off slen) 3) > max_wbits) by omega,
               h16f, ↓reduceDIte]
    have hmeta_loop_eq : ∀ {f1 f2 : Int} {m1 m2 : List Int} {hf1 : f1 ≥ 0} {hf2 : f2 ≥ 0},
        f1 = f2 → m1 = m2 →
        brotli_checked_meta_loop_typed buf off (aFxAddInt off slen) (aFxShlInt (aFxAddInt off slen) 3)
          flags max_uncomp max_blocks f1 m1 hf1 =
        brotli_checked_meta_loop_typed buf off (aFxAddInt off slen) (aFxShlInt (aFxAddInt off slen) 3)
          flags max_uncomp max_blocks f2 m2 hf2 := by
      intro f1 f2 m1 m2 hf1 hf2 hf hm; subst hf hm; rfl
    split
    · apply hmeta_loop_eq; · omega
      apply meta_write_eq_of_args <;> omega
    · apply hmeta_loop_eq; · omega
      apply meta_write_eq_of_args <;> omega
  · dsimp only
    intro hrc0
    have hbad := brotli_validate_into_bad_args_and_empty buf mt off slen flags max_wbits max_uncomp max_blocks
    by_cases hmt : aI64VecLenTyped mt < 10
    · rw [hbad.1 (Or.inl hmt)] at hrc0
      unfold brotli_checked_brotli_meta_rc_typed at hrc0
      rw [meta_fail_len] at hrc0; simp only [hmt, ↓reduceDIte] at hrc0; omega
    have hmt10 : 10 ≤ aI64VecLenTyped mt := by omega
    by_cases hfl : brotli_checked_brotli_flags_valid_p_typed flags = false
    · rw [hbad.1 (Or.inr (Or.inl hfl)), meta_fail_rc mt (-1) hmt10] at hrc0; omega
    have hfl' : brotli_checked_brotli_flags_valid_p_typed flags = true := by
      cases h : brotli_checked_brotli_flags_valid_p_typed flags <;> simp_all
    by_cases hwb0 : max_wbits < 10
    · rw [hbad.1 (Or.inr (Or.inr (Or.inl hwb0))), meta_fail_rc mt (-1) hmt10] at hrc0; omega
    by_cases hwb1 : max_wbits > 24
    · rw [hbad.1 (Or.inr (Or.inr (Or.inr (Or.inl hwb1)))), meta_fail_rc mt (-1) hmt10] at hrc0; omega
    by_cases hmu : max_uncomp < 0
    · rw [hbad.1 (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl hmu))))), meta_fail_rc mt (-1) hmt10] at hrc0; omega
    by_cases hmb : max_blocks ≤ 0
    · rw [hbad.1 (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl hmb)))))), meta_fail_rc mt (-1) hmt10] at hrc0; omega
    by_cases hsp : brotli_checked_check_span_typed (aU8VecLenTyped buf) off slen = false
    · rw [hbad.1 (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl hsp))))))), meta_fail_rc mt (-1) hmt10] at hrc0; omega
    have hsp' : brotli_checked_check_span_typed (aU8VecLenTyped buf) off slen = true := by
      cases h : brotli_checked_check_span_typed (aU8VecLenTyped buf) off slen <;> simp_all
    have ⟨_, hoff0, _, hslen0, _⟩ := (check_span_iff _ _ _).mp hsp'
    by_cases hlim : off + slen > 144115188075855871
    · rw [hbad.1 (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr hlim))))))), meta_fail_rc mt (-1) hmt10] at hrc0; omega
    by_cases hslen0' : slen = 0
    · subst hslen0'
      have h2 := (hbad.2 ⟨hmt10, hfl', by omega, by omega, by omega, by omega, hsp', by omega⟩).2
      omega
    have hwbp := brotli_validate_into_wbits_policy_reject buf mt off slen flags max_wbits max_uncomp max_blocks
      hmt10 hfl' (by omega) (by omega) (by omega) (by omega) hsp' (by omega) (by omega)
    let wb := brotli_checked_decode_wbits_val_typed buf (aFxShlInt off 3) (aFxShlInt (aFxAddInt off slen) 3)
    by_cases hwb_neg : wb < 0
    · rw [hwbp.1 hwb_neg, meta_fail_rc mt wb hmt10] at hrc0; omega
    by_cases hwb_gt : wb > max_wbits
    · rw [hwbp.2.1 (by omega) hwb_gt, meta_fail_rc mt (-3) hmt10] at hrc0; omega
    by_cases hwb16 : brotli_checked_flag_set_p_typed flags 8 = true ∧ wb > 16
    · rw [hwbp.2.2 (by omega) (by omega) hwb16.1 hwb16.2, meta_fail_rc mt (-3) hmt10] at hrc0; omega
    have hend_eq : aFxAddInt off slen = off + slen :=
      fxAdd_of_bounds hoff0 hslen0 (by unfold aFxHalf; omega)
    have hsb_eq : aFxShlInt off 3 = off * 8 := fxShl3_of_bounds hoff0 (by omega)
    have heb_eq : aFxShlInt (off + slen) 3 = (off + slen) * 8 := fxShl3_of_bounds (by omega) (by omega)
    have hwb_eq : wb = brotli_checked_decode_wbits_val_typed buf (off * 8) ((off + slen) * 8) := by
      dsimp only [wb]; rw [hend_eq, hsb_eq, heb_eq]
    have hwbb_b : 1 ≤ brotli_checked_decode_wbits_bits_typed buf (off * 8) ∧
        off * 8 + brotli_checked_decode_wbits_bits_typed buf (off * 8) ≤ (off + slen) * 8 := by
      have hwb_ge : ¬ brotli_checked_decode_wbits_val_typed buf (off * 8) ((off + slen) * 8) < 0 := by
        rw [← hwb_eq]; exact hwb_neg
      unfold brotli_checked_decode_wbits_val_typed at hwb_ge
      unfold brotli_checked_decode_wbits_bits_typed
      dsimp only at hwb_ge ⊢
      by_cases h1 : (off + slen) * 8 - off * 8 < 1
      · simp only [h1, ↓reduceDIte] at hwb_ge; omega
      by_cases hb0 : brotli_checked_read_bits_typed buf (off * 8) 1 = 0
      · simp only [hb0, ↓reduceDIte]; omega
      by_cases h4 : (off + slen) * 8 - off * 8 < 4
      · simp only [h1, hb0, h4, ↓reduceDIte] at hwb_ge; omega
      by_cases hb1 : (!decide (brotli_checked_read_bits_typed buf (off * 8 + 1) 3 = 0)) = true
      · simp only [hb0, hb1, Bool.false_eq_true, ↓reduceDIte]; omega
      by_cases h7 : (off + slen) * 8 - off * 8 < 7
      · simp only [h1, hb0, h4, hb1, h7, Bool.false_eq_true, ↓reduceDIte] at hwb_ge; omega
      simp only [hb0, hb1, Bool.false_eq_true, ↓reduceDIte]; omega
    let f0 := if _h : max_blocks < slen + 2 then max_blocks + 1 else slen + 2
    have hf0_ge : 0 ≤ f0 := by dsimp only [f0]; split <;> omega
    have hdispatch :
        brotli_checked_brotli_validate_into_typed buf off slen flags max_wbits max_uncomp max_blocks mt =
          brotli_checked_meta_loop_typed buf off (off + slen) ((off + slen) * 8) flags max_uncomp max_blocks f0
            (brotli_checked_meta_write_typed mt 2 wb 0 0 0 0 0 0 0
              (off * 8 + brotli_checked_decode_wbits_bits_typed buf (off * 8)))
            hf0_ge := by
      unfold brotli_checked_brotli_validate_into_typed
      have h16f : ((brotli_checked_flag_set_p_typed flags 8) && (decide (wb > 16))) = false := by
        simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
        cases h : brotli_checked_flag_set_p_typed flags 8
        · exact Or.inl rfl
        · exact Or.inr (fun hgt => hwb16 ⟨h, hgt⟩)
      simp only [hmt, hfl', Bool.not_true, hwb0, hwb1, hmu, hmb, hsp', decide_eq_false hlim,
                 Bool.false_eq_true, hslen0', hend_eq, hsb_eq, heb_eq, ← hwb_eq,
                 hwb_neg, hwb_gt, h16f, ↓reduceDIte]
      have hmeta_loop_eq2 : ∀ {f1 f2 : Int} {m1 m2 : List Int} {hf1 : f1 ≥ 0} {hf2 : f2 ≥ 0},
          f1 = f2 → m1 = m2 →
          brotli_checked_meta_loop_typed buf off (off + slen) ((off + slen) * 8)
            flags max_uncomp max_blocks f1 m1 hf1 =
          brotli_checked_meta_loop_typed buf off (off + slen) ((off + slen) * 8)
            flags max_uncomp max_blocks f2 m2 hf2 := by
        intro f1 f2 m1 m2 hf1 hf2 hf hm; subst hf hm; rfl
      apply hmeta_loop_eq2; · rfl
      apply meta_write_eq_of_args <;> omega
    rw [hdispatch] at hrc0 ⊢
    have hloop := meta_loop_span_sound buf off (off + slen) flags max_uncomp max_blocks
      hoff0 (by omega) (by omega) f0.toNat
      (brotli_checked_meta_write_typed mt 2 wb 0 0 0 0 0 0 0
        (off * 8 + brotli_checked_decode_wbits_bits_typed buf (off * 8)))
      (by rw [meta_write_len]; exact hmt10)
      (by rw [meta_write_get9 mt hmt10]; omega)
      (by rw [meta_write_get9 mt hmt10]; omega)
    have hf0_nat : (f0.toNat : Int) = f0 := by omega
    simp only [hf0_nat] at hloop
    have hres := hloop.2 hrc0
    omega

/-- 18. Canonical uncompressed encoder size (`brotli-encode-uncompressed-size`):
    exact formula for `0`, `1..65536`, `65537..16777216`, multi-chunk `> 16 MiB` across all
    3 tail-header regimes (`rem == 0` -> `tail_hdr = 0`, `1 <= rem <= 1048576` -> `tail_hdr = 3`,
    `rem > 1048576` -> `tail_hdr = 4`), negative rejection (`-12`), and `MAX_FIXNUM`
    (`1152921504606846975`) overflow cap (`-12`). -/
theorem brotli_encode_uncompressed_size_and_fixnum_cap (src_len : Int) :
    (src_len < 0 → brotli_checked_brotli_encode_uncompressed_size_typed src_len = -12) ∧
    brotli_checked_brotli_encode_uncompressed_size_typed 0 = 1 ∧
    (1 ≤ src_len → src_len ≤ 65536 →
      brotli_checked_brotli_encode_uncompressed_size_typed src_len = src_len + 4) ∧
    (65537 ≤ src_len → src_len ≤ 16777216 →
      brotli_checked_brotli_encode_uncompressed_size_typed src_len = src_len + 5) ∧
    (16777217 ≤ src_len → Int.fmod src_len 16777216 = 0 →
      src_len ≤ 1152921504606846975 - (Int.fdiv src_len 16777216 * 4 + 1) →
      brotli_checked_brotli_encode_uncompressed_size_typed src_len =
        src_len + (Int.fdiv src_len 16777216 * 4 + 1)) ∧
    (16777217 ≤ src_len → 1 ≤ Int.fmod src_len 16777216 → Int.fmod src_len 16777216 ≤ 1048576 →
      src_len ≤ 1152921504606846975 - (Int.fdiv src_len 16777216 * 4 + 4) →
      brotli_checked_brotli_encode_uncompressed_size_typed src_len =
        src_len + (Int.fdiv src_len 16777216 * 4 + 4)) ∧
    (16777217 ≤ src_len → 1048576 < Int.fmod src_len 16777216 →
      src_len ≤ 1152921504606846975 - (Int.fdiv src_len 16777216 * 4 + 5) →
      brotli_checked_brotli_encode_uncompressed_size_typed src_len =
        src_len + (Int.fdiv src_len 16777216 * 4 + 5)) ∧
    (src_len ≥ 1152921504606846975 →
      brotli_checked_brotli_encode_uncompressed_size_typed src_len = -12) ∧
    (0 ≤ brotli_checked_brotli_encode_uncompressed_size_typed src_len →
      1 ≤ brotli_checked_brotli_encode_uncompressed_size_typed src_len ∧
      brotli_checked_brotli_encode_uncompressed_size_typed src_len ≤ 1152921504606846975) := by
  refine ⟨?_, rfl, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro h; unfold brotli_checked_brotli_encode_uncompressed_size_typed; simp only [h, ↓reduceDIte]
  · intro h1 h2; unfold brotli_checked_brotli_encode_uncompressed_size_typed
    simp only [show ¬ (src_len < 0) by omega, show src_len ≠ 0 by omega, h2, ↓reduceDIte]
  · intro h1 h2; unfold brotli_checked_brotli_encode_uncompressed_size_typed
    simp only [show ¬ (src_len < 0) by omega, show src_len ≠ 0 by omega,
               show ¬ (src_len ≤ 65536) by omega, h2, ↓reduceDIte]
  · intro h1 hrem hcap; unfold brotli_checked_brotli_encode_uncompressed_size_typed
    simp only [show ¬ (src_len < 0) by omega, show src_len ≠ 0 by omega,
               show ¬ (src_len ≤ 65536) by omega, show ¬ (src_len ≤ 16777216) by omega,
               hrem, Int.add_zero, show ¬ (src_len > 1152921504606846975 - (Int.fdiv src_len 16777216 * 4 + 1)) by omega,
               ↓reduceDIte]
  · intro h1 hrem1 hrem2 hcap; unfold brotli_checked_brotli_encode_uncompressed_size_typed
    simp only [show ¬ (src_len < 0) by omega, show src_len ≠ 0 by omega,
               show ¬ (src_len ≤ 65536) by omega, show ¬ (src_len ≤ 16777216) by omega,
               show Int.fmod src_len 16777216 ≠ 0 by omega, hrem2,
               show Int.fdiv src_len 16777216 * 4 + 3 + 1 = Int.fdiv src_len 16777216 * 4 + 4 by omega,
               show ¬ (src_len > 1152921504606846975 - (Int.fdiv src_len 16777216 * 4 + 4)) by omega,
               ↓reduceDIte]
  · intro h1 hrem hcap; unfold brotli_checked_brotli_encode_uncompressed_size_typed
    simp only [show ¬ (src_len < 0) by omega, show src_len ≠ 0 by omega,
               show ¬ (src_len ≤ 65536) by omega, show ¬ (src_len ≤ 16777216) by omega,
               show Int.fmod src_len 16777216 ≠ 0 by omega,
               show ¬ (Int.fmod src_len 16777216 ≤ 1048576) by omega,
               show Int.fdiv src_len 16777216 * 4 + 4 + 1 = Int.fdiv src_len 16777216 * 4 + 5 by omega,
               show ¬ (src_len > 1152921504606846975 - (Int.fdiv src_len 16777216 * 4 + 5)) by omega,
               ↓reduceDIte]
  · intro hbig; unfold brotli_checked_brotli_encode_uncompressed_size_typed
    simp only [show ¬ (src_len < 0) by omega, show src_len ≠ 0 by omega,
               show ¬ (src_len ≤ 65536) by omega, show ¬ (src_len ≤ 16777216) by omega, ↓reduceDIte]
    have hfd : 0 ≤ Int.fdiv src_len 16777216 := by
      simp only [Int.fdiv_eq_ediv]; split <;> omega
    have htail : 0 ≤ (if _h : Int.fmod src_len 16777216 = 0 then (0 : Int)
                      else if _h : Int.fmod src_len 16777216 ≤ 1048576 then 3 else 4) := by
      split; · omega
      split <;> omega
    have hgt : src_len > 1152921504606846975 -
        (Int.fdiv src_len 16777216 * 4 +
          (if _h : Int.fmod src_len 16777216 = 0 then (0 : Int)
           else if _h : Int.fmod src_len 16777216 ≤ 1048576 then 3 else 4) + 1) := by omega
    simp only [hgt, ↓reduceDIte]
  · unfold brotli_checked_brotli_encode_uncompressed_size_typed; dsimp only
    split; · omega
    split; · intro _; omega
    split; · intro _; omega
    split; · intro _; omega
    rename_i hge0 _ _ hgt16
    have hfd : 0 ≤ Int.fdiv src_len 16777216 := by
      simp only [Int.fdiv_eq_ediv]; split <;> omega
    have htail : 0 ≤ (if _h : Int.fmod src_len 16777216 = 0 then (0 : Int)
                      else if _h : Int.fmod src_len 16777216 ≤ 1048576 then 3 else 4) := by
      split; · omega
      split <;> omega
    by_cases hgt : src_len > 1152921504606846975 -
        (Int.fdiv src_len 16777216 * 4 +
          (if _h : Int.fmod src_len 16777216 = 0 then (0 : Int)
           else if _h : Int.fmod src_len 16777216 ≤ 1048576 then 3 else 4) + 1)
    · simp only [hgt, ↓reduceDIte]; omega
    · simp only [hgt, ↓reduceDIte]; intro _; omega

/-- 19. Encoder preflight (`brotli-encode-uncompressed-check`), untouched `dst` invariant on
    `-12` in `brotli-encode-uncompressed-into`, and allocating wrapper `brotli-encode-uncompressed`. -/
theorem brotli_encode_uncompressed_check_and_untouched_on_err (dst src : List Int)
    (wp src_off src_len : Int) :
    let chk := brotli_checked_brotli_encode_uncompressed_check_typed
                 (aU8VecLenTyped src) src_off src_len (aU8VecLenTyped dst) wp
    ((brotli_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = false ∨
      brotli_checked_brotli_encode_uncompressed_size_typed src_len < 0 ∨
      brotli_checked_check_span_typed (aU8VecLenTyped dst) wp
        (brotli_checked_brotli_encode_uncompressed_size_typed src_len) = false) →
      chk = -12) ∧
    (chk < 0 →
      brotli_checked_brotli_encode_uncompressed_into_typed dst wp src src_off src_len = dst) ∧
    ((brotli_checked_brotli_encode_uncompressed_size_typed src_len < 1 ∨
      brotli_checked_brotli_encode_uncompressed_size_typed src_len > 268435456 ∨
      brotli_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = false) →
      brotli_checked_brotli_encode_uncompressed_typed src src_off src_len = []) ∧
    (let need := brotli_checked_brotli_encode_uncompressed_size_typed src_len
     need ≥ 1 → need ≤ 268435456 →
     brotli_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = true →
     brotli_checked_brotli_encode_uncompressed_typed src src_off src_len =
       brotli_checked_brotli_encode_uncompressed_into_typed (aU8VecMakeTyped need 0) 0 src src_off src_len) := by
  dsimp only
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold brotli_checked_brotli_encode_uncompressed_check_typed
    by_cases hsp : brotli_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = false
    · simp only [hsp, Bool.not_false, ↓reduceDIte]
    have hspt : brotli_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = true := by
      cases h : brotli_checked_check_span_typed (aU8VecLenTyped src) src_off src_len
      · exact absurd h hsp
      · rfl
    simp only [hspt, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rcases hbad with h1 | h2 | h3
    · exact absurd h1 hsp
    · simp only [h2, ↓reduceDIte]
    · by_cases hneg : brotli_checked_brotli_encode_uncompressed_size_typed src_len < 0
      · simp only [hneg, ↓reduceDIte]
      · simp only [hneg, h3, Bool.not_false, ↓reduceDIte]
  · intro hneg
    unfold brotli_checked_brotli_encode_uncompressed_into_typed
    simp only [hneg, ↓reduceDIte]
  · intro hbad
    unfold brotli_checked_brotli_encode_uncompressed_typed
    have hc :
        (if _h : brotli_checked_brotli_encode_uncompressed_size_typed src_len ≥ 1 then
           if _h : brotli_checked_brotli_encode_uncompressed_size_typed src_len ≤ 268435456 then
             brotli_checked_check_span_typed (aU8VecLenTyped src) src_off src_len
           else false
         else false) = false := by
      by_cases h1 : brotli_checked_brotli_encode_uncompressed_size_typed src_len ≥ 1
      · simp only [h1, ↓reduceDIte]
        by_cases h2 : brotli_checked_brotli_encode_uncompressed_size_typed src_len ≤ 268435456
        · simp only [h2, ↓reduceDIte]
          rcases hbad with ha | hb | hc3
          · omega
          · omega
          · exact hc3
        · simp only [h2, ↓reduceDIte]
      · simp only [h1, ↓reduceDIte]
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]; rfl
  · intro hmin hmax hspan
    unfold brotli_checked_brotli_encode_uncompressed_typed
    simp only [hmin, hmax, hspan, ↓reduceDIte]

private theorem copy_u8_loop_len (dst src : List Int) (dp sp rem : Int) (hrem : rem ≥ 0) :
    aU8VecLenTyped (brotli_checked_copy_u8_loop_typed dst dp src sp rem hrem) = aU8VecLenTyped dst := by
  fun_induction brotli_checked_copy_u8_loop_typed dst dp src sp rem hrem
  · rfl
  · rename_i ih; rw [ih, put_u8_len]

private theorem copy_u8_loop_ref_outside (dst src : List Int) (dp sp rem j : Int) (hrem : rem ≥ 0)
    (hj0 : 0 ≤ j) (hout : j < dp ∨ dp + rem ≤ j) :
    aU8VecRefTyped (brotli_checked_copy_u8_loop_typed dst dp src sp rem hrem) j =
      aU8VecRefTyped dst j := by
  fun_induction brotli_checked_copy_u8_loop_typed dst dp src sp rem hrem
  · rfl
  · rename_i dst1 dp1 sp1 rem1 hrem1 hgt ih
    rw [ih (by omega), put_u8_ref_ne _ _ _ _ hj0 (by omega)]

private theorem copy_u8_loop_ref_inside (dst src : List Int) (dp sp rem k : Int) (hrem : rem ≥ 0)
    (hdp0 : 0 ≤ dp) (hdp1 : dp + rem ≤ aU8VecLenTyped dst)
    (hsp0 : 0 ≤ sp) (hsp1 : sp + rem ≤ aU8VecLenTyped src)
    (hk0 : 0 ≤ k) (hk1 : k < rem) :
    aU8VecRefTyped (brotli_checked_copy_u8_loop_typed dst dp src sp rem hrem) (dp + k) =
      aU8VecRefTyped src (sp + k) := by
  fun_induction brotli_checked_copy_u8_loop_typed dst dp src sp rem hrem generalizing k
  · omega
  · rename_i dst1 dp1 sp1 rem1 hrem1 hgt ih
    by_cases hkzero : k = 0
    · subst hkzero
      rw [Int.add_zero, Int.add_zero,
          copy_u8_loop_ref_outside _ _ _ _ _ _ _ hdp0 (Or.inl (by omega))]
      have hb := get_u8_bounds src sp1
      rw [put_u8_ref_same dst1 dp1 (brotli_checked_get_u8_typed src sp1) hdp0 (by omega) hb.1 hb.2]
      exact get_u8_in_bounds src sp1 hsp0 (by omega)
    · have heq1 : dp1 + k = (dp1 + 1) + (k - 1) := by omega
      have heq2 : sp1 + k = (sp1 + 1) + (k - 1) := by omega
      rw [heq1, heq2]
      exact ih (k - 1) (by omega) (by rw [put_u8_len]; omega) (by omega) (by omega)
        (by omega) (by omega)

/-- 20. Universal `copy-u8-loop` exact byte-for-byte copy and frame preservation:
    preserves `dst` length, leaves every index outside `[dp, dp + rem)` untouched, and
    copies exact `src[sp + k]` into `dst[dp + k]` for all `0 <= k < rem`. -/
theorem brotli_copy_u8_loop_exact_and_frame_preservation (dst src : List Int)
    (dp sp rem j k : Int) (hrem : rem ≥ 0) :
    aU8VecLenTyped (brotli_checked_copy_u8_loop_typed dst dp src sp rem hrem) = aU8VecLenTyped dst ∧
    (0 ≤ j → (j < dp ∨ dp + rem ≤ j) →
      aU8VecRefTyped (brotli_checked_copy_u8_loop_typed dst dp src sp rem hrem) j =
        aU8VecRefTyped dst j) ∧
    (0 ≤ dp → dp + rem ≤ aU8VecLenTyped dst →
      0 ≤ sp → sp + rem ≤ aU8VecLenTyped src →
      0 ≤ k → k < rem →
      aU8VecRefTyped (brotli_checked_copy_u8_loop_typed dst dp src sp rem hrem) (dp + k) =
        aU8VecRefTyped src (sp + k)) := by
  refine ⟨copy_u8_loop_len dst src dp sp rem hrem,
          fun hj0 hout => copy_u8_loop_ref_outside dst src dp sp rem j hrem hj0 hout, ?_⟩
  have hinside : ∀ (d s : List Int) (dp0 sp0 rem0 k0 : Int) (hr0 : rem0 ≥ 0),
      0 ≤ dp0 → dp0 + rem0 ≤ aU8VecLenTyped d →
      0 ≤ sp0 → sp0 + rem0 ≤ aU8VecLenTyped s →
      0 ≤ k0 → k0 < rem0 →
      aU8VecRefTyped (brotli_checked_copy_u8_loop_typed d dp0 s sp0 rem0 hr0) (dp0 + k0) =
        aU8VecRefTyped s (sp0 + k0) := by
    intro d s dp0 sp0 rem0 k0 hr0
    fun_induction brotli_checked_copy_u8_loop_typed d dp0 s sp0 rem0 hr0 generalizing k0
    · intro _ _ _ _ _ _; omega
    · rename_i dst1 dp1 sp1 rem1 hrem1 hgt ih
      intro hdp0 hdp1 hsp0 hsp1 hk0 hk1
      by_cases hkzero : k0 = 0
      · subst hkzero
        rw [Int.add_zero, Int.add_zero,
            copy_u8_loop_ref_outside _ _ _ _ _ _ _ hdp0 (Or.inl (by omega))]
        have hb := get_u8_bounds s sp1
        rw [put_u8_ref_same dst1 dp1 (brotli_checked_get_u8_typed s sp1) hdp0 (by omega) hb.1 hb.2]
        exact get_u8_in_bounds s sp1 hsp0 (by omega)
      · have heq1 : dp1 + k0 = (dp1 + 1) + (k0 - 1) := by omega
        have heq2 : sp1 + k0 = (sp1 + 1) + (k0 - 1) := by omega
        rw [heq1, heq2]
        exact ih (k0 - 1) (by omega) (by rw [put_u8_len]; omega) (by omega) (by omega)
          (by omega) (by omega)
  exact hinside dst src dp sp rem k hrem

private theorem fxOr_u8_bounds {a b : Int} (ha0 : 0 ≤ a) (ha1 : a ≤ 255)
    (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    0 ≤ aFxOrInt a b ∧ aFxOrInt a b ≤ 255 := by
  unfold aFxOrInt
  have hma : Int.emod a aFxModVal = a := Int.emod_eq_of_lt ha0 (by unfold aFxModVal; omega)
  have hmb : Int.emod b aFxModVal = b := Int.emod_eq_of_lt hb0 (by unfold aFxModVal; omega)
  rw [hma, hmb]
  have hlt : (a.toNat ||| b.toNat) < 2 ^ 8 := Nat.or_lt_two_pow (by omega) (by omega)
  have hle : Int.ofNat (a.toNat ||| b.toNat) ≤ 255 := by rw [Int.ofNat_eq_natCast]; omega
  have hge : 0 ≤ Int.ofNat (a.toNat ||| b.toNat) := by rw [Int.ofNat_eq_natCast]; omega
  rw [fxWrap_of_bounds (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)]
  exact ⟨hge, hle⟩

private theorem write_first_hdr_len (dst : List Int) (wp clen : Int) :
    aU8VecLenTyped (brotli_checked_write_first_hdr_typed dst wp clen) = aU8VecLenTyped dst := by
  unfold brotli_checked_write_first_hdr_typed; dsimp only
  split
  · repeat rw [put_u8_len]
  · split <;> (repeat rw [put_u8_len])

private theorem write_next_hdr_len (dst : List Int) (wp clen : Int) :
    aU8VecLenTyped (brotli_checked_write_next_hdr_typed dst wp clen) = aU8VecLenTyped dst := by
  unfold brotli_checked_write_next_hdr_typed; dsimp only
  split
  · repeat rw [put_u8_len]
  · split <;> (repeat rw [put_u8_len])

private theorem write_first_hdr_small_outside (dst : List Int) (wp clen j : Int)
    (hcl : clen ≤ 65536) (hj0 : 0 ≤ j) (hout : j < wp ∨ wp + 3 ≤ j) :
    aU8VecRefTyped (brotli_checked_write_first_hdr_typed dst wp clen) j = aU8VecRefTyped dst j := by
  unfold brotli_checked_write_first_hdr_typed
  simp only [hcl, ↓reduceDIte]
  rw [put_u8_ref_ne _ _ _ _ hj0 (by omega),
      put_u8_ref_ne _ _ _ _ hj0 (by omega),
      put_u8_ref_ne _ _ _ _ hj0 (by omega)]

private theorem write_next_hdr_small_outside (dst : List Int) (wp clen j : Int)
    (hcl : clen ≤ 65536) (hj0 : 0 ≤ j) (hout : j < wp ∨ wp + 3 ≤ j) :
    aU8VecRefTyped (brotli_checked_write_next_hdr_typed dst wp clen) j = aU8VecRefTyped dst j := by
  unfold brotli_checked_write_next_hdr_typed
  simp only [hcl, ↓reduceDIte]
  rw [put_u8_ref_ne _ _ _ _ hj0 (by omega),
      put_u8_ref_ne _ _ _ _ hj0 (by omega),
      put_u8_ref_ne _ _ _ _ hj0 (by omega)]

private theorem write_first_hdr_outside (dst : List Int) (wp clen j : Int)
    (hj0 : 0 ≤ j) (hout : j < wp ∨ wp + 4 ≤ j) :
    aU8VecRefTyped (brotli_checked_write_first_hdr_typed dst wp clen) j = aU8VecRefTyped dst j := by
  unfold brotli_checked_write_first_hdr_typed; dsimp only
  split
  · rw [put_u8_ref_ne _ _ _ _ hj0 (by omega), put_u8_ref_ne _ _ _ _ hj0 (by omega),
        put_u8_ref_ne _ _ _ _ hj0 (by omega)]
  · split
    · rw [put_u8_ref_ne _ _ _ _ hj0 (by omega), put_u8_ref_ne _ _ _ _ hj0 (by omega),
          put_u8_ref_ne _ _ _ _ hj0 (by omega), put_u8_ref_ne _ _ _ _ hj0 (by omega)]
    · rw [put_u8_ref_ne _ _ _ _ hj0 (by omega), put_u8_ref_ne _ _ _ _ hj0 (by omega),
          put_u8_ref_ne _ _ _ _ hj0 (by omega), put_u8_ref_ne _ _ _ _ hj0 (by omega)]

private theorem write_next_hdr_outside (dst : List Int) (wp clen j : Int)
    (hj0 : 0 ≤ j) (hout : j < wp ∨ wp + 4 ≤ j) :
    aU8VecRefTyped (brotli_checked_write_next_hdr_typed dst wp clen) j = aU8VecRefTyped dst j := by
  unfold brotli_checked_write_next_hdr_typed; dsimp only
  split
  · rw [put_u8_ref_ne _ _ _ _ hj0 (by omega), put_u8_ref_ne _ _ _ _ hj0 (by omega),
        put_u8_ref_ne _ _ _ _ hj0 (by omega)]
  · split
    · rw [put_u8_ref_ne _ _ _ _ hj0 (by omega), put_u8_ref_ne _ _ _ _ hj0 (by omega),
          put_u8_ref_ne _ _ _ _ hj0 (by omega)]
    · rw [put_u8_ref_ne _ _ _ _ hj0 (by omega), put_u8_ref_ne _ _ _ _ hj0 (by omega),
          put_u8_ref_ne _ _ _ _ hj0 (by omega), put_u8_ref_ne _ _ _ _ hj0 (by omega)]

private theorem write_next_hdr_le1m_outside (dst : List Int) (wp clen j : Int)
    (hcl : clen ≤ 1048576) (hj0 : 0 ≤ j) (hout : j < wp ∨ wp + 3 ≤ j) :
    aU8VecRefTyped (brotli_checked_write_next_hdr_typed dst wp clen) j = aU8VecRefTyped dst j := by
  unfold brotli_checked_write_next_hdr_typed; dsimp only
  split
  · rw [put_u8_ref_ne _ _ _ _ hj0 (by omega), put_u8_ref_ne _ _ _ _ hj0 (by omega),
        put_u8_ref_ne _ _ _ _ hj0 (by omega)]
  · rw [put_u8_ref_ne _ _ _ _ hj0 (by omega), put_u8_ref_ne _ _ _ _ hj0 (by omega),
        put_u8_ref_ne _ _ _ _ hj0 (by omega)]

/-- 21. Universal `write-first-hdr` and `write-next-hdr` exact canonical header bytes across
    ALL 3 nibble widths (`4`, `5`, `6` nibbles) for BOTH first (`WBITS=16`) AND subsequent
    multi-chunk blocks (including exact `ISUNCOMPRESSED = 1` bit for 5- and 6-nibble
    subsequent chunks) and frame/canary preservation at arbitrary `wp`. -/
theorem brotli_write_hdr_exact_bytes_and_canaries (dst : List Int) (wp clen j : Int) :
    aU8VecLenTyped (brotli_checked_write_first_hdr_typed dst wp clen) = aU8VecLenTyped dst ∧
    aU8VecLenTyped (brotli_checked_write_next_hdr_typed dst wp clen) = aU8VecLenTyped dst ∧
    (clen ≤ 65536 → 0 ≤ j → (j < wp ∨ wp + 3 ≤ j) →
      aU8VecRefTyped (brotli_checked_write_first_hdr_typed dst wp clen) j = aU8VecRefTyped dst j ∧
      aU8VecRefTyped (brotli_checked_write_next_hdr_typed dst wp clen) j = aU8VecRefTyped dst j) ∧
    (0 ≤ wp → wp + 3 ≤ aU8VecLenTyped dst → 1 ≤ clen → clen ≤ 65536 →
      let m := aFxSubInt clen 1
      let r1 := brotli_checked_write_first_hdr_typed dst wp clen
      let r2 := brotli_checked_write_next_hdr_typed dst wp clen
      (aU8VecRefTyped r1 wp = aFxShlInt (aFxAndInt m 15) 4 ∧
       aU8VecRefTyped r1 (wp + 1) = aFxAndInt (aFxShrInt m 4) 255 ∧
       aU8VecRefTyped r1 (wp + 2) = aFxOrInt (aFxAndInt (aFxShrInt m 12) 15) 16) ∧
      (aU8VecRefTyped r2 wp = aFxShlInt (aFxAndInt m 31) 3 ∧
       aU8VecRefTyped r2 (wp + 1) = aFxAndInt (aFxShrInt m 5) 255 ∧
       aU8VecRefTyped r2 (wp + 2) = aFxOrInt (aFxAndInt (aFxShrInt m 13) 7) 8)) ∧
    (0 ≤ wp → wp + 4 ≤ aU8VecLenTyped dst → 65537 ≤ clen → clen ≤ 1048576 →
      let m := aFxSubInt clen 1
      let r1 := brotli_checked_write_first_hdr_typed dst wp clen
      let r2 := brotli_checked_write_next_hdr_typed dst wp clen
      (aU8VecRefTyped r1 wp = aFxOrInt 4 (aFxShlInt (aFxAndInt m 15) 4) ∧
       aU8VecRefTyped r1 (wp + 1) = aFxAndInt (aFxShrInt m 4) 255 ∧
       aU8VecRefTyped r1 (wp + 2) = aFxAndInt (aFxShrInt m 12) 255 ∧
       aU8VecRefTyped r1 (wp + 3) = 1) ∧
      (aU8VecRefTyped r2 wp = aFxOrInt 2 (aFxShlInt (aFxAndInt m 31) 3) ∧
       aU8VecRefTyped r2 (wp + 1) = aFxAndInt (aFxShrInt m 5) 255 ∧
       aU8VecRefTyped r2 (wp + 2) = aFxOrInt (aFxAndInt (aFxShrInt m 13) 127) 128)) ∧
    (0 ≤ wp → wp + 4 ≤ aU8VecLenTyped dst → 1048577 ≤ clen →
      let m := aFxSubInt clen 1
      let r1 := brotli_checked_write_first_hdr_typed dst wp clen
      let r2 := brotli_checked_write_next_hdr_typed dst wp clen
      (aU8VecRefTyped r1 wp = aFxOrInt 8 (aFxShlInt (aFxAndInt m 15) 4) ∧
       aU8VecRefTyped r1 (wp + 1) = aFxAndInt (aFxShrInt m 4) 255 ∧
       aU8VecRefTyped r1 (wp + 2) = aFxAndInt (aFxShrInt m 12) 255 ∧
       aU8VecRefTyped r1 (wp + 3) = aFxOrInt (aFxAndInt (aFxShrInt m 20) 15) 16) ∧
      (aU8VecRefTyped r2 wp = aFxOrInt 4 (aFxShlInt (aFxAndInt m 31) 3) ∧
       aU8VecRefTyped r2 (wp + 1) = aFxAndInt (aFxShrInt m 5) 255 ∧
       aU8VecRefTyped r2 (wp + 2) = aFxAndInt (aFxShrInt m 13) 255 ∧
       aU8VecRefTyped r2 (wp + 3) = aFxOrInt (aFxAndInt (aFxShrInt m 21) 7) 8)) := by
  refine ⟨write_first_hdr_len dst wp clen, write_next_hdr_len dst wp clen,
          fun hcl hj0 hout => ⟨write_first_hdr_small_outside dst wp clen j hcl hj0 hout,
                               write_next_hdr_small_outside dst wp clen j hcl hj0 hout⟩,
          ?_, ?_, ?_⟩
  · intro hwp0 hwp3 hc1 hc2; dsimp only; constructor
    · have hm15 : 0 ≤ aFxAndInt (aFxSubInt clen 1) 15 ∧ aFxAndInt (aFxSubInt clen 1) 15 < 16 := by
        simpa only [show (2 : Int) ^ 4 = 16 by decide, show (16 : Int) - 1 = 15 by decide] using
          fxAnd_mask_bounds (aFxSubInt clen 1) 4 (by omega)
      have hb0 : 0 ≤ aFxShlInt (aFxAndInt (aFxSubInt clen 1) 15) 4 ∧
                 aFxShlInt (aFxAndInt (aFxSubInt clen 1) 15) 4 ≤ 255 := by
        rw [fxShl_small hm15.1 (by omega) (by omega) (by omega)]
        have h24' : (2 : Int) ^ (4 : Int).toNat = 16 := by decide
        rw [h24']; omega
      have ⟨hb1a, hb1b⟩ : 0 ≤ aFxAndInt (aFxShrInt (aFxSubInt clen 1) 4) 255 ∧
                 aFxAndInt (aFxShrInt (aFxSubInt clen 1) 4) 255 < 256 := by
        simpa only [show (2 : Int) ^ 8 = 256 by decide, show (256 : Int) - 1 = 255 by decide] using
          fxAnd_mask_bounds (aFxShrInt (aFxSubInt clen 1) 4) 8 (by omega)
      have ⟨hm12a, hm12b⟩ : 0 ≤ aFxAndInt (aFxShrInt (aFxSubInt clen 1) 12) 15 ∧
                  aFxAndInt (aFxShrInt (aFxSubInt clen 1) 12) 15 < 16 := by
        simpa only [show (2 : Int) ^ 4 = 16 by decide, show (16 : Int) - 1 = 15 by decide] using
          fxAnd_mask_bounds (aFxShrInt (aFxSubInt clen 1) 12) 4 (by omega)
      have hb2 := fxOr_u8_bounds (b := 16) hm12a (by omega) (by omega) (by omega)
      unfold brotli_checked_write_first_hdr_typed; simp only [hc2, ↓reduceDIte]
      refine ⟨?_, ?_, ?_⟩
      · rw [put_u8_ref_ne _ _ _ _ hwp0 (by omega), put_u8_ref_ne _ _ _ _ hwp0 (by omega),
            put_u8_ref_same _ _ _ hwp0 (by omega) hb0.1 hb0.2]
      · rw [put_u8_ref_ne _ _ _ _ (by omega) (by omega),
            put_u8_ref_same _ _ _ (by omega) (by rw [put_u8_len]; omega) hb1a (by omega)]
      · rw [put_u8_ref_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len]; omega) hb2.1 hb2.2]
    · have hm31 : 0 ≤ aFxAndInt (aFxSubInt clen 1) 31 ∧ aFxAndInt (aFxSubInt clen 1) 31 < 32 := by
        simpa only [show (2 : Int) ^ 5 = 32 by decide, show (32 : Int) - 1 = 31 by decide] using
          fxAnd_mask_bounds (aFxSubInt clen 1) 5 (by omega)
      have hb0 : 0 ≤ aFxShlInt (aFxAndInt (aFxSubInt clen 1) 31) 3 ∧
                 aFxShlInt (aFxAndInt (aFxSubInt clen 1) 31) 3 ≤ 255 := by
        rw [fxShl_small hm31.1 (by omega) (by omega) (by omega)]
        have h23' : (2 : Int) ^ (3 : Int).toNat = 8 := by decide
        rw [h23']; omega
      have ⟨hb1a, hb1b⟩ : 0 ≤ aFxAndInt (aFxShrInt (aFxSubInt clen 1) 5) 255 ∧
                 aFxAndInt (aFxShrInt (aFxSubInt clen 1) 5) 255 < 256 := by
        simpa only [show (2 : Int) ^ 8 = 256 by decide, show (256 : Int) - 1 = 255 by decide] using
          fxAnd_mask_bounds (aFxShrInt (aFxSubInt clen 1) 5) 8 (by omega)
      have ⟨hm13a, hm13b⟩ : 0 ≤ aFxAndInt (aFxShrInt (aFxSubInt clen 1) 13) 7 ∧
                  aFxAndInt (aFxShrInt (aFxSubInt clen 1) 13) 7 < 8 := by
        simpa only [show (2 : Int) ^ 3 = 8 by decide, show (8 : Int) - 1 = 7 by decide] using
          fxAnd_mask_bounds (aFxShrInt (aFxSubInt clen 1) 13) 3 (by omega)
      have hb2 := fxOr_u8_bounds (b := 8) hm13a (by omega) (by omega) (by omega)
      unfold brotli_checked_write_next_hdr_typed; simp only [hc2, ↓reduceDIte]
      refine ⟨?_, ?_, ?_⟩
      · rw [put_u8_ref_ne _ _ _ _ hwp0 (by omega), put_u8_ref_ne _ _ _ _ hwp0 (by omega),
            put_u8_ref_same _ _ _ hwp0 (by omega) hb0.1 hb0.2]
      · rw [put_u8_ref_ne _ _ _ _ (by omega) (by omega),
            put_u8_ref_same _ _ _ (by omega) (by rw [put_u8_len]; omega) hb1a (by omega)]
      · rw [put_u8_ref_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len]; omega) hb2.1 hb2.2]
  · intro hwp0 hwp4 hc1 hc2; dsimp only; constructor
    · have hm15 : 0 ≤ aFxAndInt (aFxSubInt clen 1) 15 ∧ aFxAndInt (aFxSubInt clen 1) 15 < 16 := by
        simpa only [show (2 : Int) ^ 4 = 16 by decide, show (16 : Int) - 1 = 15 by decide] using
          fxAnd_mask_bounds (aFxSubInt clen 1) 4 (by omega)
      have hsh0 : 0 ≤ aFxShlInt (aFxAndInt (aFxSubInt clen 1) 15) 4 ∧
                  aFxShlInt (aFxAndInt (aFxSubInt clen 1) 15) 4 ≤ 255 := by
        rw [fxShl_small hm15.1 (by omega) (by omega) (by omega)]
        have h24' : (2 : Int) ^ (4 : Int).toNat = 16 := by decide
        rw [h24']; omega
      have hb0 := fxOr_u8_bounds (a := 4) (by omega) (by omega) hsh0.1 hsh0.2
      have ⟨hb1a, hb1b⟩ : 0 ≤ aFxAndInt (aFxShrInt (aFxSubInt clen 1) 4) 255 ∧
                 aFxAndInt (aFxShrInt (aFxSubInt clen 1) 4) 255 < 256 := by
        simpa only [show (2 : Int) ^ 8 = 256 by decide, show (256 : Int) - 1 = 255 by decide] using
          fxAnd_mask_bounds (aFxShrInt (aFxSubInt clen 1) 4) 8 (by omega)
      have ⟨hb2a, hb2b⟩ : 0 ≤ aFxAndInt (aFxShrInt (aFxSubInt clen 1) 12) 255 ∧
                 aFxAndInt (aFxShrInt (aFxSubInt clen 1) 12) 255 < 256 := by
        simpa only [show (2 : Int) ^ 8 = 256 by decide, show (256 : Int) - 1 = 255 by decide] using
          fxAnd_mask_bounds (aFxShrInt (aFxSubInt clen 1) 12) 8 (by omega)
      unfold brotli_checked_write_first_hdr_typed
      simp only [show ¬ (clen ≤ 65536) by omega, hc2, ↓reduceDIte]
      refine ⟨?_, ?_, ?_, ?_⟩
      · rw [put_u8_ref_ne _ _ _ _ hwp0 (by omega), put_u8_ref_ne _ _ _ _ hwp0 (by omega),
            put_u8_ref_ne _ _ _ _ hwp0 (by omega), put_u8_ref_same _ _ _ hwp0 (by omega) hb0.1 hb0.2]
      · rw [put_u8_ref_ne _ _ _ _ (by omega) (by omega), put_u8_ref_ne _ _ _ _ (by omega) (by omega),
            put_u8_ref_same _ _ _ (by omega) (by rw [put_u8_len]; omega) hb1a (by omega)]
      · rw [put_u8_ref_ne _ _ _ _ (by omega) (by omega),
            put_u8_ref_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len]; omega) hb2a (by omega)]
      · rw [put_u8_ref_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len, put_u8_len]; omega) (by omega) (by omega)]
    · have hm31 : 0 ≤ aFxAndInt (aFxSubInt clen 1) 31 ∧ aFxAndInt (aFxSubInt clen 1) 31 < 32 := by
        simpa only [show (2 : Int) ^ 5 = 32 by decide, show (32 : Int) - 1 = 31 by decide] using
          fxAnd_mask_bounds (aFxSubInt clen 1) 5 (by omega)
      have hsh0 : 0 ≤ aFxShlInt (aFxAndInt (aFxSubInt clen 1) 31) 3 ∧
                  aFxShlInt (aFxAndInt (aFxSubInt clen 1) 31) 3 ≤ 255 := by
        rw [fxShl_small hm31.1 (by omega) (by omega) (by omega)]
        have h23' : (2 : Int) ^ (3 : Int).toNat = 8 := by decide
        rw [h23']; omega
      have hb0 := fxOr_u8_bounds (a := 2) (by omega) (by omega) hsh0.1 hsh0.2
      have ⟨hb1a, hb1b⟩ : 0 ≤ aFxAndInt (aFxShrInt (aFxSubInt clen 1) 5) 255 ∧
                 aFxAndInt (aFxShrInt (aFxSubInt clen 1) 5) 255 < 256 := by
        simpa only [show (2 : Int) ^ 8 = 256 by decide, show (256 : Int) - 1 = 255 by decide] using
          fxAnd_mask_bounds (aFxShrInt (aFxSubInt clen 1) 5) 8 (by omega)
      have ⟨hm13a, hm13b⟩ : 0 ≤ aFxAndInt (aFxShrInt (aFxSubInt clen 1) 13) 127 ∧
                  aFxAndInt (aFxShrInt (aFxSubInt clen 1) 13) 127 < 128 := by
        simpa only [show (2 : Int) ^ 7 = 128 by decide, show (128 : Int) - 1 = 127 by decide] using
          fxAnd_mask_bounds (aFxShrInt (aFxSubInt clen 1) 13) 7 (by omega)
      have hb2 := fxOr_u8_bounds (b := 128) hm13a (by omega) (by omega) (by omega)
      unfold brotli_checked_write_next_hdr_typed
      simp only [show ¬ (clen ≤ 65536) by omega, hc2, ↓reduceDIte]
      refine ⟨?_, ?_, ?_⟩
      · rw [put_u8_ref_ne _ _ _ _ hwp0 (by omega), put_u8_ref_ne _ _ _ _ hwp0 (by omega),
            put_u8_ref_same _ _ _ hwp0 (by omega) hb0.1 hb0.2]
      · rw [put_u8_ref_ne _ _ _ _ (by omega) (by omega),
            put_u8_ref_same _ _ _ (by omega) (by rw [put_u8_len]; omega) hb1a (by omega)]
      · rw [put_u8_ref_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len]; omega) hb2.1 hb2.2]
  · intro hwp0 hwp4 hc1; dsimp only; constructor
    · have hm15 : 0 ≤ aFxAndInt (aFxSubInt clen 1) 15 ∧ aFxAndInt (aFxSubInt clen 1) 15 < 16 := by
        simpa only [show (2 : Int) ^ 4 = 16 by decide, show (16 : Int) - 1 = 15 by decide] using
          fxAnd_mask_bounds (aFxSubInt clen 1) 4 (by omega)
      have hsh0 : 0 ≤ aFxShlInt (aFxAndInt (aFxSubInt clen 1) 15) 4 ∧
                  aFxShlInt (aFxAndInt (aFxSubInt clen 1) 15) 4 ≤ 255 := by
        rw [fxShl_small hm15.1 (by omega) (by omega) (by omega)]
        have h24' : (2 : Int) ^ (4 : Int).toNat = 16 := by decide
        rw [h24']; omega
      have hb0 := fxOr_u8_bounds (a := 8) (by omega) (by omega) hsh0.1 hsh0.2
      have ⟨hb1a, hb1b⟩ : 0 ≤ aFxAndInt (aFxShrInt (aFxSubInt clen 1) 4) 255 ∧
                 aFxAndInt (aFxShrInt (aFxSubInt clen 1) 4) 255 < 256 := by
        simpa only [show (2 : Int) ^ 8 = 256 by decide, show (256 : Int) - 1 = 255 by decide] using
          fxAnd_mask_bounds (aFxShrInt (aFxSubInt clen 1) 4) 8 (by omega)
      have ⟨hb2a, hb2b⟩ : 0 ≤ aFxAndInt (aFxShrInt (aFxSubInt clen 1) 12) 255 ∧
                 aFxAndInt (aFxShrInt (aFxSubInt clen 1) 12) 255 < 256 := by
        simpa only [show (2 : Int) ^ 8 = 256 by decide, show (256 : Int) - 1 = 255 by decide] using
          fxAnd_mask_bounds (aFxShrInt (aFxSubInt clen 1) 12) 8 (by omega)
      have ⟨hm20a, hm20b⟩ : 0 ≤ aFxAndInt (aFxShrInt (aFxSubInt clen 1) 20) 15 ∧
                  aFxAndInt (aFxShrInt (aFxSubInt clen 1) 20) 15 < 16 := by
        simpa only [show (2 : Int) ^ 4 = 16 by decide, show (16 : Int) - 1 = 15 by decide] using
          fxAnd_mask_bounds (aFxShrInt (aFxSubInt clen 1) 20) 4 (by omega)
      have hb3 := fxOr_u8_bounds (b := 16) hm20a (by omega) (by omega) (by omega)
      unfold brotli_checked_write_first_hdr_typed
      simp only [show ¬ (clen ≤ 65536) by omega, show ¬ (clen ≤ 1048576) by omega, ↓reduceDIte]
      refine ⟨?_, ?_, ?_, ?_⟩
      · rw [put_u8_ref_ne _ _ _ _ hwp0 (by omega), put_u8_ref_ne _ _ _ _ hwp0 (by omega),
            put_u8_ref_ne _ _ _ _ hwp0 (by omega), put_u8_ref_same _ _ _ hwp0 (by omega) hb0.1 hb0.2]
      · rw [put_u8_ref_ne _ _ _ _ (by omega) (by omega), put_u8_ref_ne _ _ _ _ (by omega) (by omega),
            put_u8_ref_same _ _ _ (by omega) (by rw [put_u8_len]; omega) hb1a (by omega)]
      · rw [put_u8_ref_ne _ _ _ _ (by omega) (by omega),
            put_u8_ref_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len]; omega) hb2a (by omega)]
      · rw [put_u8_ref_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len, put_u8_len]; omega) hb3.1 hb3.2]
    · have hm31 : 0 ≤ aFxAndInt (aFxSubInt clen 1) 31 ∧ aFxAndInt (aFxSubInt clen 1) 31 < 32 := by
        simpa only [show (2 : Int) ^ 5 = 32 by decide, show (32 : Int) - 1 = 31 by decide] using
          fxAnd_mask_bounds (aFxSubInt clen 1) 5 (by omega)
      have hsh0 : 0 ≤ aFxShlInt (aFxAndInt (aFxSubInt clen 1) 31) 3 ∧
                  aFxShlInt (aFxAndInt (aFxSubInt clen 1) 31) 3 ≤ 255 := by
        rw [fxShl_small hm31.1 (by omega) (by omega) (by omega)]
        have h23' : (2 : Int) ^ (3 : Int).toNat = 8 := by decide
        rw [h23']; omega
      have hb0 := fxOr_u8_bounds (a := 4) (by omega) (by omega) hsh0.1 hsh0.2
      have ⟨hb1a, hb1b⟩ : 0 ≤ aFxAndInt (aFxShrInt (aFxSubInt clen 1) 5) 255 ∧
                 aFxAndInt (aFxShrInt (aFxSubInt clen 1) 5) 255 < 256 := by
        simpa only [show (2 : Int) ^ 8 = 256 by decide, show (256 : Int) - 1 = 255 by decide] using
          fxAnd_mask_bounds (aFxShrInt (aFxSubInt clen 1) 5) 8 (by omega)
      have ⟨hb2a, hb2b⟩ : 0 ≤ aFxAndInt (aFxShrInt (aFxSubInt clen 1) 13) 255 ∧
                 aFxAndInt (aFxShrInt (aFxSubInt clen 1) 13) 255 < 256 := by
        simpa only [show (2 : Int) ^ 8 = 256 by decide, show (256 : Int) - 1 = 255 by decide] using
          fxAnd_mask_bounds (aFxShrInt (aFxSubInt clen 1) 13) 8 (by omega)
      have ⟨hm21a, hm21b⟩ : 0 ≤ aFxAndInt (aFxShrInt (aFxSubInt clen 1) 21) 7 ∧
                  aFxAndInt (aFxShrInt (aFxSubInt clen 1) 21) 7 < 8 := by
        simpa only [show (2 : Int) ^ 3 = 8 by decide, show (8 : Int) - 1 = 7 by decide] using
          fxAnd_mask_bounds (aFxShrInt (aFxSubInt clen 1) 21) 3 (by omega)
      have hb3 := fxOr_u8_bounds (b := 8) hm21a (by omega) (by omega) (by omega)
      unfold brotli_checked_write_next_hdr_typed
      simp only [show ¬ (clen ≤ 65536) by omega, show ¬ (clen ≤ 1048576) by omega, ↓reduceDIte]
      refine ⟨?_, ?_, ?_, ?_⟩
      · rw [put_u8_ref_ne _ _ _ _ hwp0 (by omega), put_u8_ref_ne _ _ _ _ hwp0 (by omega),
            put_u8_ref_ne _ _ _ _ hwp0 (by omega), put_u8_ref_same _ _ _ hwp0 (by omega) hb0.1 hb0.2]
      · rw [put_u8_ref_ne _ _ _ _ (by omega) (by omega), put_u8_ref_ne _ _ _ _ (by omega) (by omega),
            put_u8_ref_same _ _ _ (by omega) (by rw [put_u8_len]; omega) hb1a (by omega)]
      · rw [put_u8_ref_ne _ _ _ _ (by omega) (by omega),
            put_u8_ref_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len]; omega) hb2a (by omega)]
      · rw [put_u8_ref_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len, put_u8_len]; omega) hb3.1 hb3.2]

/-- 21a. Every noninitial chunk advances both cursors, including when another
    full chunk follows. The remaining source starts at sp + clen, never sp. -/
theorem brotli_next_chunk_step (dst src : List Int) (wp sp rem : Int) (h : 0 < rem) :
    let clen := if rem > 16777216 then (16777216 : Int) else rem
    let dp := wp + (if clen ≤ 1048576 then 3 else 4)
    let hdr := brotli_checked_write_next_hdr_typed dst wp clen
    let out := brotli_checked_copy_u8_loop_typed hdr dp src sp clen (by unfold clen; split <;> omega)
    brotli_checked_encode_chunks_loop_typed dst wp src sp rem false (by omega) =
      brotli_checked_encode_chunks_loop_typed out (dp + clen) src (sp + clen) (rem - clen) false
        (by unfold clen; split <;> omega) := by
  dsimp only
  rw [brotli_checked_encode_chunks_loop_typed]
  simp only [show ¬ (rem ≤ 0) by omega, Bool.false_eq_true, ↓reduceDIte, dite_eq_ite]

/-- 22. Universal canary preservation and exact byte-for-byte payload identity for
    `brotli-encode-uncompressed-into` at arbitrary `src_off` and arbitrary `wp`:
    untouched prefix/suffix canaries (including `0xAA`), exact `0x06` for empty streams,
    exact 3-byte WBITS=16 header + copied `src[src_off + i]` + `0x03` trailer for any
    `1 <= src_len <= 65536`, AND exact 2-chunk `> 16 MiB` header-length selection
    (`16777217 <= src_len <= 17825792` -> `hlen2 = 3` / 4 or 5 nibbles,
    `17825793 <= src_len <= 33554432` -> `hlen2 = 4` / 6-nibble through `32 MiB`) with
    both payloads, header identity against the writers of Theorem 21, EOF `0x03`,
    and untouched canaries. Tails up to 65536 use four nibbles, not five. -/
theorem brotli_encode_uncompressed_into_universal_canary_and_payload
    (dst src : List Int) (wp src_off src_len j i : Int) :
    let firstChunk := fun (enc : List Int) (hlen : Int) =>
      let hdr := brotli_checked_write_first_hdr_typed dst wp 16777216
      let copied := brotli_checked_copy_u8_loop_typed hdr (wp + 4) src src_off 16777216 (by decide)
      let p := wp + 4 + 16777216
      let next := brotli_checked_write_next_hdr_typed copied p (src_len - 16777216)
      (wp ≤ j → j < wp + 4 → aU8VecRefTyped enc j = aU8VecRefTyped hdr j) ∧
      (0 ≤ i → i < 16777216 → aU8VecRefTyped enc (wp + 4 + i) = aU8VecRefTyped src (src_off + i)) ∧
      (p ≤ j → j < p + hlen → aU8VecRefTyped enc j = aU8VecRefTyped next j)
    ((0 ≤ src_off ∧ src_off ≤ aU8VecLenTyped src ∧ 0 ≤ wp ∧ wp + 1 ≤ aU8VecLenTyped dst) →
      let enc := brotli_checked_brotli_encode_uncompressed_into_typed dst wp src src_off 0
      aU8VecLenTyped enc = aU8VecLenTyped dst ∧
      aU8VecRefTyped enc wp = 6 ∧
      (0 ≤ j → j ≠ wp → aU8VecRefTyped enc j = aU8VecRefTyped dst j)) ∧
    ((0 ≤ src_off ∧ 1 ≤ src_len ∧ src_len ≤ 65536 ∧
      src_off + src_len ≤ aU8VecLenTyped src ∧
      0 ≤ wp ∧ wp + src_len + 4 ≤ aU8VecLenTyped dst) →
      let enc := brotli_checked_brotli_encode_uncompressed_into_typed dst wp src src_off src_len
      let m := aFxSubInt src_len 1
      aU8VecLenTyped enc = aU8VecLenTyped dst ∧
      (0 ≤ j → (j < wp ∨ wp + src_len + 4 ≤ j) →
        aU8VecRefTyped enc j = aU8VecRefTyped dst j) ∧
      aU8VecRefTyped enc wp = aFxShlInt (aFxAndInt m 15) 4 ∧
      aU8VecRefTyped enc (wp + 1) = aFxAndInt (aFxShrInt m 4) 255 ∧
      aU8VecRefTyped enc (wp + 2) = aFxOrInt (aFxAndInt (aFxShrInt m 12) 15) 16 ∧
      (0 ≤ i → i < src_len →
        aU8VecRefTyped enc (wp + 3 + i) = aU8VecRefTyped src (src_off + i)) ∧
      aU8VecRefTyped enc (wp + 3 + src_len) = 3) ∧
    ((0 ≤ src_off ∧ 16777217 ≤ src_len ∧ src_len ≤ 17825792 ∧
      src_off + src_len ≤ aU8VecLenTyped src ∧
      0 ≤ wp ∧ wp + src_len + 8 ≤ aU8VecLenTyped dst) →
      let enc := brotli_checked_brotli_encode_uncompressed_into_typed dst wp src src_off src_len
      aU8VecLenTyped enc = aU8VecLenTyped dst ∧
      (0 ≤ j → (j < wp ∨ wp + src_len + 8 ≤ j) →
        aU8VecRefTyped enc j = aU8VecRefTyped dst j) ∧
      firstChunk enc 3 ∧
      (0 ≤ i → i < src_len - 16777216 →
        aU8VecRefTyped enc (wp + 16777223 + i) = aU8VecRefTyped src (src_off + 16777216 + i)) ∧
      aU8VecRefTyped enc (wp + src_len + 7) = 3) ∧
    ((0 ≤ src_off ∧ 17825793 ≤ src_len ∧ src_len ≤ 33554432 ∧
      src_off + src_len ≤ aU8VecLenTyped src ∧
      0 ≤ wp ∧ wp + src_len + 9 ≤ aU8VecLenTyped dst) →
      let enc := brotli_checked_brotli_encode_uncompressed_into_typed dst wp src src_off src_len
      aU8VecLenTyped enc = aU8VecLenTyped dst ∧
      (0 ≤ j → (j < wp ∨ wp + src_len + 9 ≤ j) →
        aU8VecRefTyped enc j = aU8VecRefTyped dst j) ∧
      firstChunk enc 4 ∧
      (0 ≤ i → i < src_len - 16777216 →
        aU8VecRefTyped enc (wp + 16777224 + i) = aU8VecRefTyped src (src_off + 16777216 + i)) ∧
      aU8VecRefTyped enc (wp + src_len + 8) = 3) := by
  intro firstChunk
  have prefix_of_frame (enc : List Int) (hlen : Int)
      (hs : 0 ≤ src_off) (hs' : src_off + 16777216 ≤ aU8VecLenTyped src)
      (hw : 0 ≤ wp) (hw' : wp + 4 + 16777216 ≤ aU8VecLenTyped dst)
      (hh : 0 ≤ hlen)
      (frame : ∀ k, wp ≤ k → k < wp + 4 + 16777216 + hlen →
        aU8VecRefTyped enc k = aU8VecRefTyped (brotli_checked_write_next_hdr_typed
          (brotli_checked_copy_u8_loop_typed (brotli_checked_write_first_hdr_typed dst wp 16777216)
            (wp + 4) src src_off 16777216 (by decide)) (wp + 4 + 16777216) (src_len - 16777216)) k) :
      firstChunk enc hlen := by
    refine ⟨?_, ?_, fun lo hi => frame j (by omega) hi⟩
    · intro lo hi
      rw [frame j lo (by omega), write_next_hdr_outside _ _ _ _ (by omega) (by omega),
          copy_u8_loop_ref_outside _ _ _ _ _ _ _ (by omega) (by omega)]
    · intro lo hi
      rw [frame _ (by omega) (by omega), write_next_hdr_outside _ _ _ _ (by omega) (by omega)]
      exact copy_u8_loop_ref_inside _ src (wp + 4) src_off 16777216 i (by decide)
        (by omega) (by rw [write_first_hdr_len]; exact hw') hs hs' lo hi
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro ⟨hs0, hs1, hw0, hw1⟩
    have hsp_s : brotli_checked_check_span_typed (aU8VecLenTyped src) src_off 0 = true :=
      (check_span_iff _ _ _).mpr ⟨u8Len_nonneg src, hs0, hs1, by omega, by omega⟩
    have hsp_d : brotli_checked_check_span_typed (aU8VecLenTyped dst) wp 1 = true :=
      (check_span_iff _ _ _).mpr ⟨u8Len_nonneg dst, hw0, by omega, by omega, by omega⟩
    have hchk : brotli_checked_brotli_encode_uncompressed_check_typed
        (aU8VecLenTyped src) src_off 0 (aU8VecLenTyped dst) wp = 1 := by
      unfold brotli_checked_brotli_encode_uncompressed_check_typed
      have hsz : brotli_checked_brotli_encode_uncompressed_size_typed 0 = 1 := rfl
      simp only [hsp_s, Bool.not_true, Bool.false_eq_true, hsz,
                 show ¬ ((1 : Int) < 0) by omega, hsp_d, ↓reduceDIte]
    have henc : brotli_checked_brotli_encode_uncompressed_into_typed dst wp src src_off 0 =
        brotli_checked_put_u8_typed dst wp 6 := by
      unfold brotli_checked_brotli_encode_uncompressed_into_typed
      simp only [hchk, show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte]
    dsimp only
    rw [henc]
    exact ⟨put_u8_len dst wp 6,
           put_u8_ref_same dst wp 6 hw0 (by omega) (by omega) (by omega),
           fun hj0 hne => put_u8_ref_ne dst wp j 6 hj0 hne⟩
  · intro ⟨hs0, hl1, hl2, hs1, hw0, hw1⟩
    have hsz : brotli_checked_brotli_encode_uncompressed_size_typed src_len = src_len + 4 := by
      unfold brotli_checked_brotli_encode_uncompressed_size_typed
      simp only [show ¬ (src_len < 0) by omega, show src_len ≠ 0 by omega, hl2, ↓reduceDIte]
    have hsp_s : brotli_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = true :=
      (check_span_iff _ _ _).mpr ⟨u8Len_nonneg src, hs0, by omega, by omega, by omega⟩
    have hsp_d : brotli_checked_check_span_typed (aU8VecLenTyped dst) wp (src_len + 4) = true :=
      (check_span_iff _ _ _).mpr ⟨u8Len_nonneg dst, hw0, by omega, by omega, by omega⟩
    have hchk : brotli_checked_brotli_encode_uncompressed_check_typed
        (aU8VecLenTyped src) src_off src_len (aU8VecLenTyped dst) wp = src_len + 4 := by
      unfold brotli_checked_brotli_encode_uncompressed_check_typed
      simp only [hsp_s, Bool.not_true, Bool.false_eq_true, hsz,
                 show ¬ (src_len + 4 < 0) by omega, hsp_d, ↓reduceDIte]
    have henc : brotli_checked_brotli_encode_uncompressed_into_typed dst wp src src_off src_len =
        brotli_checked_put_u8_typed
          (brotli_checked_copy_u8_loop_typed
            (brotli_checked_write_first_hdr_typed dst wp src_len)
            (wp + 3) src src_off src_len (by omega))
          (wp + 3 + src_len) 3 := by
      unfold brotli_checked_brotli_encode_uncompressed_into_typed
      simp only [hchk, show ¬ (src_len + 4 < 0) by omega, show src_len ≠ 0 by omega, ↓reduceDIte]
      rw [brotli_checked_encode_chunks_loop_typed]
      simp only [show ¬ (src_len ≤ 0) by omega, show ¬ (src_len > 16777216) by omega,
                 hl2, ↓reduceDIte]
      rw [brotli_checked_encode_chunks_loop_typed]
      simp only [show src_len - src_len ≤ 0 by omega, ↓reduceDIte]
    dsimp only
    rw [henc]
    have hh := ((brotli_write_hdr_exact_bytes_and_canaries dst wp src_len 0).2.2.2.1 hw0 (by omega) hl1 hl2).1
    have hlen1 : aU8VecLenTyped (brotli_checked_write_first_hdr_typed dst wp src_len) =
        aU8VecLenTyped dst := write_first_hdr_len dst wp src_len
    have hlen2 : aU8VecLenTyped (brotli_checked_copy_u8_loop_typed
        (brotli_checked_write_first_hdr_typed dst wp src_len) (wp + 3) src src_off src_len (by omega)) =
        aU8VecLenTyped dst := by
      rw [copy_u8_loop_len, hlen1]
    refine ⟨by rw [put_u8_len, hlen2], ?_, ?_, ?_, ?_, ?_, ?_⟩
    · intro hj0 hout
      rw [put_u8_ref_ne _ _ _ _ hj0 (by omega),
          copy_u8_loop_ref_outside _ _ _ _ _ _ _ hj0 (by omega),
          write_first_hdr_small_outside dst wp src_len j hl2 hj0 (by omega)]
    · rw [put_u8_ref_ne _ _ _ _ hw0 (by omega),
          copy_u8_loop_ref_outside _ _ _ _ _ _ _ hw0 (Or.inl (by omega))]
      exact hh.1
    · rw [put_u8_ref_ne _ _ _ _ (by omega) (by omega),
          copy_u8_loop_ref_outside _ _ _ _ _ _ _ (by omega) (Or.inl (by omega))]
      exact hh.2.1
    · rw [put_u8_ref_ne _ _ _ _ (by omega) (by omega),
          copy_u8_loop_ref_outside _ _ _ _ _ _ _ (by omega) (Or.inl (by omega))]
      exact hh.2.2
    · intro hi0 hi1
      rw [put_u8_ref_ne _ _ _ _ (by omega) (by omega)]
      exact copy_u8_loop_ref_inside _ src (wp + 3) src_off src_len i (by omega)
        (by omega) (by rw [hlen1]; omega) hs0 hs1 hi0 hi1
    · rw [put_u8_ref_same _ (wp + 3 + src_len) _ (by omega) (by rw [hlen2]; omega)
            (by omega) (by omega)]
  · intro ⟨hs0, hl1, hl2, hs1, hw0, hw1⟩
    have hdiv : Int.fdiv src_len 16777216 = 1 := by
      simp only [Int.fdiv_eq_ediv]; split <;> omega
    have hmod : Int.fmod src_len 16777216 = src_len - 16777216 := by
      simp only [Int.fmod_eq_emod]; split <;> omega
    have hsz : brotli_checked_brotli_encode_uncompressed_size_typed src_len = src_len + 8 := by
      have h18 := (brotli_encode_uncompressed_size_and_fixnum_cap src_len).2.2.2.2.2.1
        hl1 (by omega) (by omega) (by rw [hdiv]; omega)
      rw [hdiv] at h18; omega
    have hsp_s : brotli_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = true :=
      (check_span_iff _ _ _).mpr ⟨u8Len_nonneg src, hs0, by omega, by omega, by omega⟩
    have hsp_d : brotli_checked_check_span_typed (aU8VecLenTyped dst) wp (src_len + 8) = true :=
      (check_span_iff _ _ _).mpr ⟨u8Len_nonneg dst, hw0, by omega, by omega, by omega⟩
    have hchk : brotli_checked_brotli_encode_uncompressed_check_typed
        (aU8VecLenTyped src) src_off src_len (aU8VecLenTyped dst) wp = src_len + 8 := by
      unfold brotli_checked_brotli_encode_uncompressed_check_typed
      simp only [hsp_s, Bool.not_true, Bool.false_eq_true, hsz,
                 show ¬ (src_len + 8 < 0) by omega, hsp_d, ↓reduceDIte]
    let d1 := brotli_checked_write_first_hdr_typed dst wp 16777216
    let d2 := brotli_checked_copy_u8_loop_typed d1 (wp + 4) src src_off 16777216 (by omega)
    let rem2 := src_len - 16777216
    let d3 := brotli_checked_write_next_hdr_typed d2 (wp + 4 + 16777216) rem2
    let d4 := brotli_checked_copy_u8_loop_typed d3 (wp + 4 + 16777216 + 3) src (src_off + 16777216) rem2 (by omega)
    have henc : brotli_checked_brotli_encode_uncompressed_into_typed dst wp src src_off src_len =
        brotli_checked_put_u8_typed d4 (wp + 4 + 16777216 + 3 + rem2) 3 := by
      unfold brotli_checked_brotli_encode_uncompressed_into_typed
      simp only [hchk, show ¬ (src_len + 8 < 0) by omega, show src_len ≠ 0 by omega, ↓reduceDIte]
      rw [brotli_checked_encode_chunks_loop_typed]
      simp only [show ¬ (src_len ≤ 0) by omega, show src_len > 16777216 by omega,
                 show ¬ ((16777216 : Int) ≤ 65536) by omega, ↓reduceDIte]
      rw [brotli_checked_encode_chunks_loop_typed]
      simp only [show ¬ (src_len - 16777216 ≤ 0) by omega,
                 show ¬ (src_len - 16777216 > 16777216) by omega,
                 show src_len - 16777216 ≤ 1048576 by omega,
                 Bool.false_eq_true, ↓reduceDIte]
      rw [brotli_checked_encode_chunks_loop_typed]
      simp only [show src_len - 16777216 - (src_len - 16777216) ≤ 0 by omega, ↓reduceDIte]
      rfl
    have hlen1 : aU8VecLenTyped d1 = aU8VecLenTyped dst := write_first_hdr_len dst wp 16777216
    have hlen2 : aU8VecLenTyped d2 = aU8VecLenTyped dst := by rw [copy_u8_loop_len, hlen1]
    have hlen3 : aU8VecLenTyped d3 = aU8VecLenTyped dst := by rw [write_next_hdr_len, hlen2]
    have hlen4 : aU8VecLenTyped d4 = aU8VecLenTyped dst := by rw [copy_u8_loop_len, hlen3]
    dsimp only
    rw [henc]
    refine ⟨by rw [put_u8_len, hlen4], ?_, ?_, ?_, ?_⟩
    · intro hj0 hout
      rw [put_u8_ref_ne _ _ _ _ hj0 (by omega),
          copy_u8_loop_ref_outside _ _ _ _ _ _ _ hj0 (by omega),
          write_next_hdr_le1m_outside d2 (wp + 4 + 16777216) rem2 j (by omega) hj0 (by omega),
          copy_u8_loop_ref_outside _ _ _ _ _ _ _ hj0 (by omega),
          write_first_hdr_outside dst wp 16777216 j hj0 (by omega)]
    · apply prefix_of_frame _ 3 hs0 (by omega) hw0 (by omega) (by omega)
      intro k lo hi
      rw [put_u8_ref_ne _ _ _ _ (by omega) (by omega),
          copy_u8_loop_ref_outside _ _ _ _ _ _ _ (by omega) (by omega)]
    · intro hi0 hi1
      have hidx : wp + 16777223 + i = (wp + 4 + 16777216 + 3) + i := by omega
      rw [hidx, put_u8_ref_ne _ _ _ _ (by omega) (by omega)]
      exact copy_u8_loop_ref_inside d3 src (wp + 4 + 16777216 + 3) (src_off + 16777216) rem2 i
        (by omega) (by omega) (by rw [hlen3]; omega) (by omega) (by omega) hi0 hi1
    · have hidx : wp + src_len + 7 = wp + 4 + 16777216 + 3 + rem2 := by omega
      rw [hidx, put_u8_ref_same d4 _ 3 (by omega) (by rw [hlen4]; omega) (by omega) (by omega)]
  · intro ⟨hs0, hl1, hl2, hs1, hw0, hw1⟩
    have hsz : brotli_checked_brotli_encode_uncompressed_size_typed src_len = src_len + 9 := by
      by_cases h32 : src_len = 33554432
      · subst h32
        have h18 := (brotli_encode_uncompressed_size_and_fixnum_cap 33554432).2.2.2.2.1
          (by omega) (by decide) (by decide)
        rw [h18]; decide
      · have hdiv : Int.fdiv src_len 16777216 = 1 := by
          simp only [Int.fdiv_eq_ediv]; split <;> omega
        have hmod : Int.fmod src_len 16777216 = src_len - 16777216 := by
          simp only [Int.fmod_eq_emod]; split <;> omega
        have h18 := (brotli_encode_uncompressed_size_and_fixnum_cap src_len).2.2.2.2.2.2.1
          (by omega) (by omega) (by rw [hdiv]; omega)
        rw [hdiv] at h18; omega
    have hsp_s : brotli_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = true :=
      (check_span_iff _ _ _).mpr ⟨u8Len_nonneg src, hs0, by omega, by omega, by omega⟩
    have hsp_d : brotli_checked_check_span_typed (aU8VecLenTyped dst) wp (src_len + 9) = true :=
      (check_span_iff _ _ _).mpr ⟨u8Len_nonneg dst, hw0, by omega, by omega, by omega⟩
    have hchk : brotli_checked_brotli_encode_uncompressed_check_typed
        (aU8VecLenTyped src) src_off src_len (aU8VecLenTyped dst) wp = src_len + 9 := by
      unfold brotli_checked_brotli_encode_uncompressed_check_typed
      simp only [hsp_s, Bool.not_true, Bool.false_eq_true, hsz,
                 show ¬ (src_len + 9 < 0) by omega, hsp_d, ↓reduceDIte]
    let d1 := brotli_checked_write_first_hdr_typed dst wp 16777216
    let d2 := brotli_checked_copy_u8_loop_typed d1 (wp + 4) src src_off 16777216 (by omega)
    let rem2 := src_len - 16777216
    let d3 := brotli_checked_write_next_hdr_typed d2 (wp + 4 + 16777216) rem2
    let d4 := brotli_checked_copy_u8_loop_typed d3 (wp + 4 + 16777216 + 4) src (src_off + 16777216) rem2 (by omega)
    have henc : brotli_checked_brotli_encode_uncompressed_into_typed dst wp src src_off src_len =
        brotli_checked_put_u8_typed d4 (wp + 4 + 16777216 + 4 + rem2) 3 := by
      unfold brotli_checked_brotli_encode_uncompressed_into_typed
      simp only [hchk, show ¬ (src_len + 9 < 0) by omega, show src_len ≠ 0 by omega, ↓reduceDIte]
      rw [brotli_checked_encode_chunks_loop_typed]
      simp only [show ¬ (src_len ≤ 0) by omega, show src_len > 16777216 by omega,
                 show ¬ ((16777216 : Int) ≤ 65536) by omega, ↓reduceDIte]
      rw [brotli_checked_encode_chunks_loop_typed]
      simp only [show ¬ (src_len - 16777216 ≤ 0) by omega,
                 show ¬ (src_len - 16777216 > 16777216) by omega,
                 show ¬ (src_len - 16777216 ≤ 1048576) by omega,
                 Bool.false_eq_true, ↓reduceDIte]
      rw [brotli_checked_encode_chunks_loop_typed]
      simp only [show src_len - 16777216 - (src_len - 16777216) ≤ 0 by omega, ↓reduceDIte]
      rfl
    have hlen1 : aU8VecLenTyped d1 = aU8VecLenTyped dst := write_first_hdr_len dst wp 16777216
    have hlen2 : aU8VecLenTyped d2 = aU8VecLenTyped dst := by rw [copy_u8_loop_len, hlen1]
    have hlen3 : aU8VecLenTyped d3 = aU8VecLenTyped dst := by rw [write_next_hdr_len, hlen2]
    have hlen4 : aU8VecLenTyped d4 = aU8VecLenTyped dst := by rw [copy_u8_loop_len, hlen3]
    dsimp only
    rw [henc]
    refine ⟨by rw [put_u8_len, hlen4], ?_, ?_, ?_, ?_⟩
    · intro hj0 hout
      rw [put_u8_ref_ne _ _ _ _ hj0 (by omega),
          copy_u8_loop_ref_outside _ _ _ _ _ _ _ hj0 (by omega),
          write_next_hdr_outside d2 (wp + 4 + 16777216) rem2 j hj0 (by omega),
          copy_u8_loop_ref_outside _ _ _ _ _ _ _ hj0 (by omega),
          write_first_hdr_outside dst wp 16777216 j hj0 (by omega)]
    · apply prefix_of_frame _ 4 hs0 (by omega) hw0 (by omega) (by omega)
      intro k lo hi
      rw [put_u8_ref_ne _ _ _ _ (by omega) (by omega),
          copy_u8_loop_ref_outside _ _ _ _ _ _ _ (by omega) (by omega)]
    · intro hi0 hi1
      have hidx : wp + 16777224 + i = (wp + 4 + 16777216 + 4) + i := by omega
      rw [hidx, put_u8_ref_ne _ _ _ _ (by omega) (by omega)]
      exact copy_u8_loop_ref_inside d3 src (wp + 4 + 16777216 + 4) (src_off + 16777216) rem2 i
        (by omega) (by omega) (by rw [hlen3]; omega) (by omega) (by omega) hi0 hi1
    · have hidx : wp + src_len + 8 = wp + 4 + 16777216 + 4 + rem2 := by omega
      rw [hidx, put_u8_ref_same d4 _ 3 (by omega) (by rw [hlen4]; omega) (by omega) (by omega)]

/-! ## Section 3: Concrete End-to-End Witness Theorems (23..26, `Classical.choose` Buffers) -/

private theorem meta_loop_step_cont (buf mt : List Int) (pos end_v end_bit flags max_u max_b fuel : Int)
    (hfuel : fuel ≥ 0) (hpos : 0 < fuel) (m2 : List Int)
    (hstep : brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_u max_b mt = m2)
    (hrc : brotli_checked_get_i64_typed m2 0 = 2) :
    brotli_checked_meta_loop_typed buf pos end_v end_bit flags max_u max_b fuel mt hfuel =
      brotli_checked_meta_loop_typed buf pos end_v end_bit flags max_u max_b (fuel - 1) m2 (by omega) := by
  rw [brotli_checked_meta_loop_typed]
  simp only [show ¬ (fuel ≤ 0) by omega, hstep, hrc, ↓reduceDIte]

private theorem meta_loop_step_stop (buf mt : List Int) (pos end_v end_bit flags max_u max_b fuel : Int)
    (hfuel : fuel ≥ 0) (hpos : 0 < fuel) (m2 : List Int)
    (hstep : brotli_checked_step_meta_block_typed buf pos end_v end_bit flags max_u max_b mt = m2)
    (hrc : brotli_checked_get_i64_typed m2 0 ≠ 2) :
    brotli_checked_meta_loop_typed buf pos end_v end_bit flags max_u max_b fuel mt hfuel = m2 := by
  rw [brotli_checked_meta_loop_typed]
  simp only [show ¬ (fuel ≤ 0) by omega, hstep, hrc, ↓reduceDIte]

private def w1Bytes (k : Nat) : Int :=
  match k with
  | 0 => 16   -- 0x10: WBITS=16(0), ISLAST=0, mnc=0(4 nibbles), mlen-1 low nibble=1
  | 1 => 0    -- 0x00: mlen-1 middle byte=0
  | 2 => 16   -- 0x10: mlen-1 high nibble=0, ISUNCOMPRESSED=1, 3 zero pad bits
  | 3 => 72   -- 'H'
  | 4 => 105  -- 'i'
  | 5 => 86   -- 0x56: ISLAST=0, mnc=3(metadata), res=0, mskip=1, raw low 2 bits=01
  | 6 => 0    -- 0x00: raw high 6 bits=0, 2 zero pad bits (skiplen=2)
  | 7 => 77   -- 'M'
  | 8 => 68   -- 'D'
  | 9 => 3    -- 0x03: ISLAST=1, ISLASTEMPTY=1, 6 zero pad bits
  | _ => 0

private noncomputable def w1Buf : List Int := sparseBuf 10 w1Bytes

private theorem w1Buf_get (k : Int) (hk0 : 0 ≤ k) (hk1 : k < 10) :
    brotli_checked_get_u8_typed w1Buf k = w1Bytes k.toNat := by
  apply sparseBuf_get 10 w1Bytes k hk0 hk1
  · have hcases : k.toNat = 0 ∨ k.toNat = 1 ∨ k.toNat = 2 ∨ k.toNat = 3 ∨ k.toNat = 4 ∨
                  k.toNat = 5 ∨ k.toNat = 6 ∨ k.toNat = 7 ∨ k.toNat = 8 ∨ k.toNat = 9 := by omega
    rcases hcases with h | h | h | h | h | h | h | h | h | h <;> rw [h] <;> decide
  · have hcases : k.toNat = 0 ∨ k.toNat = 1 ∨ k.toNat = 2 ∨ k.toNat = 3 ∨ k.toNat = 4 ∨
                  k.toNat = 5 ∨ k.toNat = 6 ∨ k.toNat = 7 ∨ k.toNat = 8 ∨ k.toNat = 9 := by omega
    rcases hcases with h | h | h | h | h | h | h | h | h | h <;> rw [h] <;> decide

private theorem w1Buf_get_oob (k : Int) (hoob : k < 0 ∨ 10 ≤ k) :
    brotli_checked_get_u8_typed w1Buf k = 0 := sparseBuf_get_oob 10 w1Bytes k hoob

private theorem w1_read_bits (bp nb : Int) (hbp0 : 0 ≤ bp) (hbp1 : bp < 80) :
    brotli_checked_read_bits_typed w1Buf bp nb =
      let byte_i := aFxShrInt bp 3
      let b0 := if byte_i < 10 then w1Bytes byte_i.toNat else 0
      let b1 := if byte_i + 1 < 10 then w1Bytes (byte_i + 1).toNat else 0
      let b2 := if byte_i + 2 < 10 then w1Bytes (byte_i + 2).toNat else 0
      let b3 := if byte_i + 3 < 10 then w1Bytes (byte_i + 3).toNat else 0
      let w := aFxOrInt b0 (aFxOrInt (aFxShlInt b1 8) (aFxOrInt (aFxShlInt b2 16) (aFxShlInt b3 24)))
      aFxAndInt (aFxShrInt w (aFxAndInt bp 7)) (aFxSubInt (aFxShlInt 1 nb) 1) := by
  unfold brotli_checked_read_bits_typed
  have hbi : 0 ≤ aFxShrInt bp 3 := by
    rw [fxShr3_of_bounds hbp0 (by unfold aFxHalf; omega)]; omega
  dsimp only
  have hg : ∀ x : Int, 0 ≤ x → brotli_checked_get_u8_typed w1Buf x =
      if x < 10 then w1Bytes x.toNat else 0 := by
    intro x hx
    split
    · rename_i hlt; exact w1Buf_get x hx hlt
    · rename_i hge; exact w1Buf_get_oob x (Or.inr (by omega))
  rw [hg _ hbi, hg _ (by omega), hg _ (by omega), hg _ (by omega)]

/-- 23. Concrete end-to-end witness: valid multi-block RFC 7932 stream (uncompressed "Hi" +
    2-byte metadata block + `ISLASTEMPTY` trailer) validated through `brotli-validate-into`
    and `brotli-valid?` (`rc = 0`, exact 10-slot metadata). -/
theorem witness_valid_multi_block_uncomp_metadata_empty :
    let res := brotli_checked_brotli_validate_into_typed w1Buf 0 10 0 24 1024 16 dirtyMeta
    brotli_checked_brotli_meta_rc_typed res = 0 ∧
    aI64VecRefTyped res 1 = 16 ∧
    aI64VecRefTyped res 2 = 2 ∧
    aI64VecRefTyped res 3 = 1 ∧
    aI64VecRefTyped res 4 = 0 ∧
    aI64VecRefTyped res 5 = 1 ∧
    aI64VecRefTyped res 6 = 2 ∧
    aI64VecRefTyped res 7 = 0 ∧
    aI64VecRefTyped res 8 = 0 ∧
    aI64VecRefTyped res 9 = 10 ∧
    brotli_checked_brotli_valid_p_typed w1Buf 0 10 0 = true := by
  have hlen : aU8VecLenTyped w1Buf = 10 := sparseBuf_len 10 w1Bytes
  have hrb0 : brotli_checked_read_bits_typed w1Buf 0 1 = 0 := by
    rw [w1_read_bits 0 1 (by omega) (by omega)]; decide
  have hrb1 : brotli_checked_read_bits_typed w1Buf 1 1 = 0 := by
    rw [w1_read_bits 1 1 (by omega) (by omega)]; decide
  have hrb2 : brotli_checked_read_bits_typed w1Buf 2 2 = 0 := by
    rw [w1_read_bits 2 2 (by omega) (by omega)]; decide
  have hrb4 : brotli_checked_read_bits_typed w1Buf 4 16 = 1 := by
    rw [w1_read_bits 4 16 (by omega) (by omega)]; decide
  have hrb20 : brotli_checked_read_bits_typed w1Buf 20 1 = 1 := by
    rw [w1_read_bits 20 1 (by omega) (by omega)]; decide
  have hab21 : brotli_checked_align_zero_byte_typed w1Buf 21 = 3 := by
    unfold brotli_checked_align_zero_byte_typed; dsimp only
    rw [show aFxShrInt 21 3 = 2 by decide, show aFxAndInt 21 7 = 5 by decide,
        w1Buf_get 2 (by omega) (by omega)]; decide
  have hrb40 : brotli_checked_read_bits_typed w1Buf 40 1 = 0 := by
    rw [w1_read_bits 40 1 (by omega) (by omega)]; decide
  have hrb41 : brotli_checked_read_bits_typed w1Buf 41 2 = 3 := by
    rw [w1_read_bits 41 2 (by omega) (by omega)]; decide
  have hrb43 : brotli_checked_read_bits_typed w1Buf 43 1 = 0 := by
    rw [w1_read_bits 43 1 (by omega) (by omega)]; decide
  have hrb44 : brotli_checked_read_bits_typed w1Buf 44 2 = 1 := by
    rw [w1_read_bits 44 2 (by omega) (by omega)]; decide
  have hrb46 : brotli_checked_read_bits_typed w1Buf 46 8 = 1 := by
    rw [w1_read_bits 46 8 (by omega) (by omega)]; decide
  have hab54 : brotli_checked_align_zero_byte_typed w1Buf 54 = 7 := by
    unfold brotli_checked_align_zero_byte_typed; dsimp only
    rw [show aFxShrInt 54 3 = 6 by decide, show aFxAndInt 54 7 = 6 by decide,
        w1Buf_get 6 (by omega) (by omega)]; decide
  have hmd : brotli_checked_parse_metadata_end_typed w1Buf 43 10 80 = 9 := by
    unfold brotli_checked_parse_metadata_end_typed; dsimp only
    simp only [show ¬ ((80 : Int) - 43 < 3) by omega, hrb43, decide_true, Bool.not_true,
               Bool.false_eq_true, show (43 : Int) + 1 = 44 by omega, hrb44,
               show (1 : Int) ≠ 0 by omega, show (43 : Int) + 3 = 46 by omega,
               show aFxShlInt 1 3 = 8 by decide, show ¬ ((80 : Int) - 46 < 8) by omega,
               hrb46, show ¬ ((1 : Int) > 1) by omega, decide_false, Bool.false_and,
               show (46 : Int) + 8 = 54 by omega, hab54, show ¬ ((7 : Int) < 0) by omega,
               show ¬ ((1 : Int) + 1 > 10 - 7) by omega, ↓reduceDIte]
    rfl
  have hrb72 : brotli_checked_read_bits_typed w1Buf 72 1 = 1 := by
    rw [w1_read_bits 72 1 (by omega) (by omega)]; decide
  have hrb73 : brotli_checked_read_bits_typed w1Buf 73 1 = 1 := by
    rw [w1_read_bits 73 1 (by omega) (by omega)]; decide
  have hab74 : brotli_checked_align_zero_byte_typed w1Buf 74 = 10 := by
    unfold brotli_checked_align_zero_byte_typed; dsimp only
    rw [show aFxShrInt 74 3 = 9 by decide, show aFxAndInt 74 7 = 2 by decide,
        w1Buf_get 9 (by omega) (by omega)]; decide
  have hrun : ∀ (mt : List Int) (max_u max_b : Int),
      10 ≤ aI64VecLenTyped mt → 2 ≤ max_u → 2 ≤ max_b →
      brotli_checked_brotli_validate_into_typed w1Buf 0 10 0 24 max_u max_b mt =
        brotli_checked_meta_write_typed
          (brotli_checked_meta_write_typed
            (brotli_checked_meta_write_typed
              (brotli_checked_meta_write_typed mt 2 16 0 0 0 0 0 0 0 1)
              2 16 1 1 0 0 2 0 0 40)
            2 16 2 1 0 1 2 0 0 72)
          0 16 2 1 0 1 2 0 0 10 := by
    intro mt max_u max_b hm hmu hmb
    have hwb : brotli_checked_decode_wbits_val_typed w1Buf 0 80 = 16 := by
      unfold brotli_checked_decode_wbits_val_typed
      simp only [show ¬ ((80 : Int) - 0 < 1) by omega, hrb0, ↓reduceDIte]
    have hwbb : brotli_checked_decode_wbits_bits_typed w1Buf 0 = 1 := by
      unfold brotli_checked_decode_wbits_bits_typed; simp only [hrb0, ↓reduceDIte]
    have hfl0 : brotli_checked_brotli_flags_valid_p_typed 0 = true := by decide
    have hsp10 : brotli_checked_check_span_typed 10 0 10 = true := by decide
    have hf08 : brotli_checked_flag_set_p_typed 0 8 = false := by decide
    have ha010 : aFxAddInt 0 10 = 10 := by decide
    have hs03 : aFxShlInt 0 3 = 0 := by decide
    have hs103 : aFxShlInt 10 3 = 80 := by decide
    have hdis := (brotli_meta_loop_fuel_and_dispatch_wiring w1Buf mt 0 10 0 24 max_u max_b 0 (by omega)).2.2.1
      ⟨hm, hfl0, by omega, by omega, by omega, by omega, by rw [hlen]; exact hsp10, by omega, by omega,
       by rw [ha010, hs03, hs103, hwb]; omega,
       by rw [ha010, hs03, hs103, hwb]; omega,
       by rw [hf08]; intro h; exact Bool.noConfusion h.1⟩
    rw [hdis]
    simp only [ha010, hs03, hs103, hwb, hwbb, show (0 : Int) + 1 = 1 by omega]
    let f0 := if max_b < 10 + 2 then max_b + 1 else 10 + 2
    have hf0 : 3 ≤ f0 := by dsimp only [f0]; split <;> omega
    let m0 := brotli_checked_meta_write_typed mt 2 16 0 0 0 0 0 0 0 1
    have hm0 : 10 ≤ aI64VecLenTyped m0 := by rw [meta_write_len]; exact hm
    -- Step 1: uncompressed block "Hi"
    have hstep1 : brotli_checked_step_meta_block_typed w1Buf 0 10 80 0 max_u max_b m0 =
        brotli_checked_meta_write_typed m0 2 16 1 1 0 0 2 0 0 40 := by
      unfold brotli_checked_step_meta_block_typed; dsimp only [m0]
      simp only [meta_write_get1 mt hm, meta_write_get2 mt hm, meta_write_get3 mt hm,
                 meta_write_get5 mt hm, meta_write_get6 mt hm, meta_write_get9 mt hm,
                 show ¬ ((80 : Int) - 1 < 1) by omega, hrb1,
                 show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and, Bool.false_eq_true,
                 show ¬ ((0 : Int) ≥ max_b) by omega, show (1 : Int) + 1 = 2 by omega,
                 show ¬ ((80 : Int) - 2 < 2) by omega, hrb2, show (0 : Int) ≠ 3 by omega,
                 show aFxAddInt 4 0 = 4 by decide, show aFxShlInt 4 2 = 16 by decide,
                 show (2 : Int) + 2 = 4 by omega, show ¬ ((80 : Int) - 4 < 16) by omega,
                 hrb4, show ¬ ((4 : Int) > 4) by omega,
                 show ¬ ((2 : Int) > max_u - 0) by omega,
                 show aFxAddInt 1 1 = 2 by decide, show (4 : Int) + 16 = 20 by omega,
                 decide_true, Bool.true_and, show ¬ ((80 : Int) - 20 < 1) by omega,
                 hrb20, show (20 : Int) + 1 = 21 by omega, hab21,
                 show ¬ ((3 : Int) < 0) by omega, show ¬ ((2 : Int) > 10 - 3) by omega,
                 show aFxAddInt 3 2 = 5 by decide, show aFxShlInt 5 3 = 40 by decide,
                 ↓reduceDIte, ↓reduceIte]
      apply meta_write_eq_of_args <;> omega
    let m1 := brotli_checked_meta_write_typed m0 2 16 1 1 0 0 2 0 0 40
    have hm1 : 10 ≤ aI64VecLenTyped m1 := by rw [meta_write_len]; exact hm0
    -- Step 2: metadata block (2 bytes)
    have hstep2 : brotli_checked_step_meta_block_typed w1Buf 0 10 80 0 max_u max_b m1 =
        brotli_checked_meta_write_typed m1 2 16 2 1 0 1 2 0 0 72 := by
      have hf01 : brotli_checked_flag_set_p_typed 0 1 = false := by decide
      unfold brotli_checked_step_meta_block_typed; dsimp only [m1]
      simp only [meta_write_get1 m0 hm0, meta_write_get2 m0 hm0, meta_write_get3 m0 hm0,
                 meta_write_get5 m0 hm0, meta_write_get6 m0 hm0, meta_write_get9 m0 hm0,
                 show ¬ ((80 : Int) - 40 < 1) by omega, hrb40,
                 show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and, Bool.false_eq_true,
                 show ¬ ((1 : Int) ≥ max_b) by omega, show ¬ ((80 : Int) - (40 + 1) < 2) by omega,
                 show (40 : Int) + 1 = 41 by omega, hrb41, hf01,
                 show (41 : Int) + 2 = 43 by omega, hmd, show ¬ ((9 : Int) < 0) by omega,
                 show aFxShlInt 9 3 = 72 by decide, ↓reduceDIte, ↓reduceIte]
      apply meta_write_eq_of_args <;> omega
    let m2 := brotli_checked_meta_write_typed m1 2 16 2 1 0 1 2 0 0 72
    have hm2 : 10 ≤ aI64VecLenTyped m2 := by rw [meta_write_len]; exact hm1
    -- Step 3: ISLASTEMPTY trailer -> finish-framed
    have hstep3 : brotli_checked_step_meta_block_typed w1Buf 0 10 80 0 max_u max_b m2 =
        brotli_checked_meta_write_typed m2 0 16 2 1 0 1 2 0 0 10 := by
      unfold brotli_checked_step_meta_block_typed; dsimp only [m2]
      simp only [meta_write_get1 m1 hm1, meta_write_get2 m1 hm1, meta_write_get3 m1 hm1,
                 meta_write_get5 m1 hm1, meta_write_get6 m1 hm1, meta_write_get9 m1 hm1,
                 show ¬ ((80 : Int) - 72 < 1) by omega, hrb72,
                 show (72 : Int) + 1 = 73 by omega, show ¬ ((80 : Int) - 73 < 1) by omega,
                 decide_true, decide_false, Bool.and_false, Bool.false_eq_true,
                 hrb73, Bool.and_self, show (73 : Int) + 1 = 74 by omega, hab74,
                 show ¬ ((10 : Int) < 0) by omega, ↓reduceDIte, ↓reduceIte]
      unfold brotli_checked_finish_framed_typed
      simp only [show ¬ ((10 : Int) - 10 > 0) by omega, show (2 : Int) ≠ 0 by omega,
                 Bool.false_eq_true, ↓reduceDIte]
      apply meta_write_eq_of_args <;> omega
    have hrc1 : brotli_checked_get_i64_typed m1 0 = 2 := meta_write_get0 m0 hm0 _ _ _ _ _ _ _ _ _ _
    have hrc2 : brotli_checked_get_i64_typed m2 0 = 2 := meta_write_get0 m1 hm1 _ _ _ _ _ _ _ _ _ _
    let m3 := brotli_checked_meta_write_typed m2 0 16 2 1 0 1 2 0 0 10
    have hrc3 : brotli_checked_get_i64_typed m3 0 ≠ 2 := by
      rw [meta_write_get0 m2 hm2]; decide
    rw [meta_loop_step_cont w1Buf m0 0 10 80 0 max_u max_b f0 _ (by omega) m1 hstep1 hrc1,
        meta_loop_step_cont w1Buf m1 0 10 80 0 max_u max_b (f0 - 1) _ (by omega) m2 hstep2 hrc2,
        meta_loop_step_stop w1Buf m2 0 10 80 0 max_u max_b (f0 - 1 - 1) _ (by omega) m3 hstep3 hrc3]
  have hres := hrun dirtyMeta 1024 16 (by rw [dirtyMeta_len]; omega) (by omega) (by omega)
  have hm2 : 10 ≤ aI64VecLenTyped
      (brotli_checked_meta_write_typed
        (brotli_checked_meta_write_typed
          (brotli_checked_meta_write_typed dirtyMeta 2 16 0 0 0 0 0 0 0 1)
          2 16 1 1 0 0 2 0 0 40)
        2 16 2 1 0 1 2 0 0 72) := by
    rw [meta_write_len, meta_write_len, meta_write_len, dirtyMeta_len]; omega
  dsimp only
  rw [hres, meta_rc_in_bounds _ (by rw [meta_write_len]; exact hm2)]
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · rw [meta_write_ref _ hm2 _ _ _ _ _ _ _ _ _ _ 0 (by omega) (by omega)]; rfl
  · rw [meta_write_ref _ hm2 _ _ _ _ _ _ _ _ _ _ 1 (by omega) (by omega)]; rfl
  · rw [meta_write_ref _ hm2 _ _ _ _ _ _ _ _ _ _ 2 (by omega) (by omega)]; rfl
  · rw [meta_write_ref _ hm2 _ _ _ _ _ _ _ _ _ _ 3 (by omega) (by omega)]; rfl
  · rw [meta_write_ref _ hm2 _ _ _ _ _ _ _ _ _ _ 4 (by omega) (by omega)]; rfl
  · rw [meta_write_ref _ hm2 _ _ _ _ _ _ _ _ _ _ 5 (by omega) (by omega)]; rfl
  · rw [meta_write_ref _ hm2 _ _ _ _ _ _ _ _ _ _ 6 (by omega) (by omega)]; rfl
  · rw [meta_write_ref _ hm2 _ _ _ _ _ _ _ _ _ _ 7 (by omega) (by omega)]; rfl
  · rw [meta_write_ref _ hm2 _ _ _ _ _ _ _ _ _ _ 8 (by omega) (by omega)]; rfl
  · rw [meta_write_ref _ hm2 _ _ _ _ _ _ _ _ _ _ 9 (by omega) (by omega)]; rfl
  · unfold brotli_checked_brotli_valid_p_typed brotli_checked_brotli_validate_typed
    have hnew : 10 ≤ aI64VecLenTyped brotli_checked_brotli_meta_new_typed := by decide
    rw [hrun brotli_checked_brotli_meta_new_typed 1073741824 65536 hnew (by omega) (by omega)]
    have hnew2 : 10 ≤ aI64VecLenTyped
        (brotli_checked_meta_write_typed
          (brotli_checked_meta_write_typed
            (brotli_checked_meta_write_typed brotli_checked_brotli_meta_new_typed 2 16 0 0 0 0 0 0 0 1)
            2 16 1 1 0 0 2 0 0 40)
          2 16 2 1 0 1 2 0 0 72) := by
      rw [meta_write_len, meta_write_len, meta_write_len]; exact hnew
    rw [meta_rc_in_bounds _ (by rw [meta_write_len]; exact hnew2),
        meta_write_ref _ hnew2 _ _ _ _ _ _ _ _ _ _ 0 (by omega) (by omega)]
    rfl

private def w2Bytes (k : Nat) : Int :=
  match k with
  | 0 => 2  -- 0x02: WBITS=16(0), ISLAST=1, ISLASTEMPTY=0, mnc=0(4 nibbles), mlen-1=0
  | _ => 0

private noncomputable def w2Buf : List Int := sparseBuf 5 w2Bytes

private theorem w2Buf_get (k : Int) (hk0 : 0 ≤ k) (hk1 : k < 5) :
    brotli_checked_get_u8_typed w2Buf k = w2Bytes k.toNat := by
  apply sparseBuf_get 5 w2Bytes k hk0 hk1
  · have hcases : k.toNat = 0 ∨ k.toNat = 1 ∨ k.toNat = 2 ∨ k.toNat = 3 ∨ k.toNat = 4 := by omega
    rcases hcases with h | h | h | h | h <;> rw [h] <;> decide
  · have hcases : k.toNat = 0 ∨ k.toNat = 1 ∨ k.toNat = 2 ∨ k.toNat = 3 ∨ k.toNat = 4 := by omega
    rcases hcases with h | h | h | h | h <;> rw [h] <;> decide

private theorem w2_read_bits (bp nb : Int) (hbp0 : 0 ≤ bp) (hbp1 : bp < 40) :
    brotli_checked_read_bits_typed w2Buf bp nb =
      let byte_i := aFxShrInt bp 3
      let b0 := if byte_i < 5 then w2Bytes byte_i.toNat else 0
      let b1 := if byte_i + 1 < 5 then w2Bytes (byte_i + 1).toNat else 0
      let b2 := if byte_i + 2 < 5 then w2Bytes (byte_i + 2).toNat else 0
      let b3 := if byte_i + 3 < 5 then w2Bytes (byte_i + 3).toNat else 0
      let w := aFxOrInt b0 (aFxOrInt (aFxShlInt b1 8) (aFxOrInt (aFxShlInt b2 16) (aFxShlInt b3 24)))
      aFxAndInt (aFxShrInt w (aFxAndInt bp 7)) (aFxSubInt (aFxShlInt 1 nb) 1) := by
  unfold brotli_checked_read_bits_typed
  have hbi : 0 ≤ aFxShrInt bp 3 := by
    rw [fxShr3_of_bounds hbp0 (by unfold aFxHalf; omega)]; omega
  dsimp only
  have hg : ∀ x : Int, 0 ≤ x → brotli_checked_get_u8_typed w2Buf x =
      if x < 5 then w2Bytes x.toNat else 0 := by
    intro x hx
    split
    · rename_i hlt; exact w2Buf_get x hx hlt
    · rename_i hge; exact sparseBuf_get_oob 5 w2Bytes x (Or.inr (by omega))
  rw [hg _ hbi, hg _ (by omega), hg _ (by omega), hg _ (by omega)]

private def w2NzBytes (k : Nat) : Int :=
  match k with
  | 0 => 2   -- 0x02: WBITS=16(0), ISLAST=1, ISLASTEMPTY=0, mnc=0(4 nibbles), mlen-1=0
  | 2 => 32  -- 0x20: bit 21 = 1 (NBLTYPESL b0=1, n=0 -> NBLTYPESL=2, bp1=25 < 32)
  | _ => 0

private noncomputable def w2NzBuf : List Int := sparseBuf 4 w2NzBytes

private def w2TrNtBytes (k : Nat) : Int :=
  match k with
  | 0 => 129 -- 0x81: 7-bit WBITS=17 (0b0000001), ISLAST=1 (bit 7)
  | 4 => 128 -- 0x80: bit 39 = 1 (extended NTREESD truncated at end_bit=40 -> -2)
  | _ => 0

private noncomputable def w2TrNtBuf : List Int := sparseBuf 5 w2TrNtBytes

private theorem w2Nz_read_bits (bp nb : Int) (hbp0 : 0 ≤ bp) (hbp1 : bp < 32) :
    brotli_checked_read_bits_typed w2NzBuf bp nb =
      let byte_i := aFxShrInt bp 3
      let b0 := if byte_i < 4 then w2NzBytes byte_i.toNat else 0
      let b1 := if byte_i + 1 < 4 then w2NzBytes (byte_i + 1).toNat else 0
      let b2 := if byte_i + 2 < 4 then w2NzBytes (byte_i + 2).toNat else 0
      let b3 := if byte_i + 3 < 4 then w2NzBytes (byte_i + 3).toNat else 0
      let w := aFxOrInt b0 (aFxOrInt (aFxShlInt b1 8) (aFxOrInt (aFxShlInt b2 16) (aFxShlInt b3 24)))
      aFxAndInt (aFxShrInt w (aFxAndInt bp 7)) (aFxSubInt (aFxShlInt 1 nb) 1) := by
  unfold brotli_checked_read_bits_typed
  have hbi : 0 ≤ aFxShrInt bp 3 := by
    rw [fxShr3_of_bounds hbp0 (by unfold aFxHalf; omega)]; omega
  dsimp only
  have hg : ∀ x : Int, 0 ≤ x → brotli_checked_get_u8_typed w2NzBuf x =
      if x < 4 then w2NzBytes x.toNat else 0 := by
    intro x hx
    split
    · rename_i hlt
      apply sparseBuf_get 4 w2NzBytes x hx hlt
      · have hcases : x.toNat = 0 ∨ x.toNat = 1 ∨ x.toNat = 2 ∨ x.toNat = 3 := by omega
        rcases hcases with h | h | h | h <;> rw [h] <;> decide
      · have hcases : x.toNat = 0 ∨ x.toNat = 1 ∨ x.toNat = 2 ∨ x.toNat = 3 := by omega
        rcases hcases with h | h | h | h <;> rw [h] <;> decide
    · rename_i hge; exact sparseBuf_get_oob 4 w2NzBytes x (Or.inr (by omega))
  rw [hg _ hbi, hg _ (by omega), hg _ (by omega), hg _ (by omega)]

private theorem w2TrNt_read_bits (bp nb : Int) (hbp0 : 0 ≤ bp) (hbp1 : bp < 40) :
    brotli_checked_read_bits_typed w2TrNtBuf bp nb =
      let byte_i := aFxShrInt bp 3
      let b0 := if byte_i < 5 then w2TrNtBytes byte_i.toNat else 0
      let b1 := if byte_i + 1 < 5 then w2TrNtBytes (byte_i + 1).toNat else 0
      let b2 := if byte_i + 2 < 5 then w2TrNtBytes (byte_i + 2).toNat else 0
      let b3 := if byte_i + 3 < 5 then w2TrNtBytes (byte_i + 3).toNat else 0
      let w := aFxOrInt b0 (aFxOrInt (aFxShlInt b1 8) (aFxOrInt (aFxShlInt b2 16) (aFxShlInt b3 24)))
      aFxAndInt (aFxShrInt w (aFxAndInt bp 7)) (aFxSubInt (aFxShlInt 1 nb) 1) := by
  unfold brotli_checked_read_bits_typed
  have hbi : 0 ≤ aFxShrInt bp 3 := by
    rw [fxShr3_of_bounds hbp0 (by unfold aFxHalf; omega)]; omega
  dsimp only
  have hg : ∀ x : Int, 0 ≤ x → brotli_checked_get_u8_typed w2TrNtBuf x =
      if x < 5 then w2TrNtBytes x.toNat else 0 := by
    intro x hx
    split
    · rename_i hlt
      apply sparseBuf_get 5 w2TrNtBytes x hx hlt
      · have hcases : x.toNat = 0 ∨ x.toNat = 1 ∨ x.toNat = 2 ∨ x.toNat = 3 ∨ x.toNat = 4 := by omega
        rcases hcases with h | h | h | h | h <;> rw [h] <;> decide
      · have hcases : x.toNat = 0 ∨ x.toNat = 1 ∨ x.toNat = 2 ∨ x.toNat = 3 ∨ x.toNat = 4 := by omega
        rcases hcases with h | h | h | h | h <;> rw [h] <;> decide
    · rename_i hge; exact sparseBuf_get_oob 5 w2TrNtBytes x (Or.inr (by omega))
  rw [hg _ hbi, hg _ (by omega), hg _ (by omega), hg _ (by omega)]

/-- 24. Concrete end-to-end witness: valid compressed meta-block headers (both all-1s `02 00 00 00 00`
    and non-all-zero `ISLAST = 1` `02 00 20 00` with `NBLTYPESL = 2`) validated through
    `brotli-validate-into` return explicit prefix-only status (`rc = 1`, `compressed_blocks = 1`,
    `prefix_only = 1`, `trailing_bytes = -1`, `consumed_bytes = -1`) under `BR-FLAG-NONE`
    and `-8` under `BR-FLAG-FORBID-COMPRESSED`; truncated `02 00 00 00` (4B) and
    `81 00 00 00 80` (WBITS 17, truncated `NTREESD`) return `-2`. -/
theorem witness_valid_compressed_header_and_forbid_compressed :
    let res_ok := brotli_checked_brotli_validate_into_typed w2Buf 0 5 0 24 1024 16 dirtyMeta
    let res_forbid := brotli_checked_brotli_validate_into_typed w2Buf 0 5
                        brotli_checked_br_flag_forbid_compressed_typed 24 1024 16 dirtyMeta
    let res_nz := brotli_checked_brotli_validate_into_typed w2NzBuf 0 4 0 24 1024 16 dirtyMeta
    let res_tr4 := brotli_checked_brotli_validate_into_typed w2Buf 0 4 0 24 1024 16 dirtyMeta
    let res_trnt := brotli_checked_brotli_validate_into_typed w2TrNtBuf 0 5 0 24 1024 16 dirtyMeta
    brotli_checked_brotli_meta_rc_typed res_ok = 1 ∧
    aI64VecRefTyped res_ok 1 = 16 ∧
    aI64VecRefTyped res_ok 2 = 1 ∧
    aI64VecRefTyped res_ok 4 = 1 ∧
    aI64VecRefTyped res_ok 6 = 1 ∧
    aI64VecRefTyped res_ok 7 = 1 ∧
    aI64VecRefTyped res_ok 8 = -1 ∧
    aI64VecRefTyped res_ok 9 = -1 ∧
    brotli_checked_brotli_meta_rc_typed res_forbid = -8 ∧
    brotli_checked_brotli_meta_rc_typed res_nz = 1 ∧
    brotli_checked_brotli_meta_rc_typed res_tr4 = -2 ∧
    brotli_checked_brotli_meta_rc_typed res_trnt = -2 := by
  have hlen : aU8VecLenTyped w2Buf = 5 := sparseBuf_len 5 w2Bytes
  have hrb0 : brotli_checked_read_bits_typed w2Buf 0 1 = 0 := by
    rw [w2_read_bits 0 1 (by omega) (by omega)]; decide
  have hrb1 : brotli_checked_read_bits_typed w2Buf 1 1 = 1 := by
    rw [w2_read_bits 1 1 (by omega) (by omega)]; decide
  have hrb2 : brotli_checked_read_bits_typed w2Buf 2 1 = 0 := by
    rw [w2_read_bits 2 1 (by omega) (by omega)]; decide
  have hrb3 : brotli_checked_read_bits_typed w2Buf 3 2 = 0 := by
    rw [w2_read_bits 3 2 (by omega) (by omega)]; decide
  have hrb5 : brotli_checked_read_bits_typed w2Buf 5 16 = 0 := by
    rw [w2_read_bits 5 16 (by omega) (by omega)]; decide
  have hrb21 : brotli_checked_read_bits_typed w2Buf 21 1 = 0 := by
    rw [w2_read_bits 21 1 (by omega) (by omega)]; decide
  have hrb22 : brotli_checked_read_bits_typed w2Buf 22 1 = 0 := by
    rw [w2_read_bits 22 1 (by omega) (by omega)]; decide
  have hrb23 : brotli_checked_read_bits_typed w2Buf 23 1 = 0 := by
    rw [w2_read_bits 23 1 (by omega) (by omega)]; decide
  have hrb32 : brotli_checked_read_bits_typed w2Buf 32 1 = 0 := by
    rw [w2_read_bits 32 1 (by omega) (by omega)]; decide
  have hrb33 : brotli_checked_read_bits_typed w2Buf 33 1 = 0 := by
    rw [w2_read_bits 33 1 (by omega) (by omega)]; decide
  have hch : brotli_checked_validate_comp_hdr_typed w2Buf 21 40 = 0 := by
    unfold brotli_checked_validate_comp_hdr_typed
    have hv : ∀ p, (p = 21 ∨ p = 22 ∨ p = 23 ∨ p = 32 ∨ p = 33) →
        brotli_checked_varu8_val_typed w2Buf p 40 = 1 ∧
        brotli_checked_varu8_bits_typed w2Buf p = 1 := by
      intro p hp
      rcases hp with rfl | rfl | rfl | rfl | rfl
      · exact (brotli_varu8_decode_exact w2Buf 21 40).2.2.1 ⟨by omega, by rw [hlen]; omega, by omega, hrb21⟩
      · exact (brotli_varu8_decode_exact w2Buf 22 40).2.2.1 ⟨by omega, by rw [hlen]; omega, by omega, hrb22⟩
      · exact (brotli_varu8_decode_exact w2Buf 23 40).2.2.1 ⟨by omega, by rw [hlen]; omega, by omega, hrb23⟩
      · exact (brotli_varu8_decode_exact w2Buf 32 40).2.2.1 ⟨by omega, by rw [hlen]; omega, by omega, hrb32⟩
      · exact (brotli_varu8_decode_exact w2Buf 33 40).2.2.1 ⟨by omega, by rw [hlen]; omega, by omega, hrb33⟩
    simp only [(hv 21 (by omega)).1, (hv 21 (by omega)).2,
               show (21 : Int) + 1 = 22 by omega,
               (hv 22 (by omega)).1, (hv 22 (by omega)).2,
               show (22 : Int) + 1 = 23 by omega,
               (hv 23 (by omega)).1, (hv 23 (by omega)).2,
               show (23 : Int) + 1 = 24 by omega,
               show ¬ ((40 : Int) - 24 < 8) by omega,
               show (24 : Int) + 8 = 32 by omega,
               (hv 32 (by omega)).1, (hv 32 (by omega)).2,
               show (32 : Int) + 1 = 33 by omega,
               (hv 33 (by omega)).1, (hv 33 (by omega)).2,
               show ¬ ((1 : Int) < 0) by omega, show ¬ ((1 : Int) > 1) by omega,
               show (33 : Int) + 1 < 40 by omega, ↓reduceDIte]
  have hwb : brotli_checked_decode_wbits_val_typed w2Buf 0 40 = 16 := by
    unfold brotli_checked_decode_wbits_val_typed
    simp only [show ¬ ((40 : Int) - 0 < 1) by omega, hrb0, ↓reduceDIte]
  have hwbb : brotli_checked_decode_wbits_bits_typed w2Buf 0 = 1 := by
    unfold brotli_checked_decode_wbits_bits_typed; simp only [hrb0, ↓reduceDIte]
  have hdm : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  let m0 := brotli_checked_meta_write_typed dirtyMeta 2 16 0 0 0 0 0 0 0 1
  have hm0 : 10 ≤ aI64VecLenTyped m0 := by rw [meta_write_len]; exact hdm
  have hg0 : ∀ i, 0 ≤ i → i < 10 → brotli_checked_get_i64_typed m0 i =
      aI64VecRefTyped m0 i := fun i hi0 hi1 => get_i64_in_bounds m0 i hi0 (by omega)
  have hok : brotli_checked_brotli_validate_into_typed w2Buf 0 5 0 24 1024 16 dirtyMeta =
      brotli_checked_meta_write_typed m0 1 16 1 0 1 0 1 1 (-1) (-1) := by
    have hfl0 : brotli_checked_brotli_flags_valid_p_typed 0 = true := by decide
    have hsp5 : brotli_checked_check_span_typed 5 0 5 = true := by decide
    have hf08 : brotli_checked_flag_set_p_typed 0 8 = false := by decide
    have ha05 : aFxAddInt 0 5 = 5 := by decide
    have hs03 : aFxShlInt 0 3 = 0 := by decide
    have hs53 : aFxShlInt 5 3 = 40 := by decide
    have hdis := (brotli_meta_loop_fuel_and_dispatch_wiring w2Buf dirtyMeta 0 5 0 24 1024 16 0 (by omega)).2.2.1
      ⟨hdm, hfl0, by omega, by omega, by omega, by omega, by rw [hlen]; exact hsp5, by omega, by omega,
       by rw [ha05, hs03, hs53, hwb]; omega, by rw [ha05, hs03, hs53, hwb]; omega,
       by rw [hf08]; intro h; exact Bool.noConfusion h.1⟩
    rw [hdis]
    simp only [ha05, hs03, hs53, hwb, hwbb, show (0 : Int) + 1 = 1 by omega,
               show ¬ ((16 : Int) < 5 + 2) by omega, ↓reduceIte]
    have hstep : brotli_checked_step_meta_block_typed w2Buf 0 5 40 0 1024 16 m0 =
        brotli_checked_meta_write_typed m0 1 16 1 0 1 0 1 1 (-1) (-1) := by
      have hf02 : brotli_checked_flag_set_p_typed 0 2 = false := by decide
      unfold brotli_checked_step_meta_block_typed; dsimp only [m0]
      simp only [meta_write_get1 dirtyMeta hdm, meta_write_get2 dirtyMeta hdm,
                 meta_write_get3 dirtyMeta hdm, meta_write_get5 dirtyMeta hdm,
                 meta_write_get6 dirtyMeta hdm, meta_write_get9 dirtyMeta hdm,
                 show ¬ ((40 : Int) - 1 < 1) by omega, hrb1,
                 show (1 : Int) + 1 = 2 by omega, show ¬ ((40 : Int) - 2 < 1) by omega,
                 decide_true, decide_false, Bool.and_false, Bool.false_eq_true,
                 hrb2, show (0 : Int) ≠ 1 by omega, show ¬ ((0 : Int) ≥ 16) by omega,
                 show (2 : Int) + 1 = 3 by omega, show ¬ ((40 : Int) - 3 < 2) by omega,
                 hrb3, show (0 : Int) ≠ 3 by omega, show aFxAddInt 4 0 = 4 by decide,
                 show aFxShlInt 4 2 = 16 by decide, show (3 : Int) + 2 = 5 by omega,
                 show ¬ ((40 : Int) - 5 < 16) by omega, hrb5, show ¬ ((4 : Int) > 4) by omega,
                 show ¬ ((0 : Int) + 1 > 1024 - 0) by omega, show aFxAddInt 0 1 = 1 by decide,
                 show (5 : Int) + 16 = 21 by omega, Bool.false_and, hf02,
                 hch, show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte, ↓reduceIte]
      apply meta_write_eq_of_args <;> omega
    have hrc : brotli_checked_get_i64_typed (brotli_checked_meta_write_typed m0 1 16 1 0 1 0 1 1 (-1) (-1)) 0 ≠ 2 := by
      rw [meta_write_get0 m0 hm0]; decide
    exact meta_loop_step_stop w2Buf m0 0 5 40 0 1024 16 (5 + 2) _ (by omega) _ hstep hrc
  have hforb : brotli_checked_brotli_validate_into_typed w2Buf 0 5 2 24 1024 16 dirtyMeta =
      brotli_checked_meta_fail_typed m0 (-8) := by
    have hfl2 : brotli_checked_brotli_flags_valid_p_typed 2 = true := by decide
    have hsp5 : brotli_checked_check_span_typed 5 0 5 = true := by decide
    have hf28 : brotli_checked_flag_set_p_typed 2 8 = false := by decide
    have ha05 : aFxAddInt 0 5 = 5 := by decide
    have hs03 : aFxShlInt 0 3 = 0 := by decide
    have hs53 : aFxShlInt 5 3 = 40 := by decide
    have hdis := (brotli_meta_loop_fuel_and_dispatch_wiring w2Buf dirtyMeta 0 5 2 24 1024 16 0 (by omega)).2.2.1
      ⟨hdm, hfl2, by omega, by omega, by omega, by omega, by rw [hlen]; exact hsp5, by omega, by omega,
       by rw [ha05, hs03, hs53, hwb]; omega, by rw [ha05, hs03, hs53, hwb]; omega,
       by rw [hf28]; intro h; exact Bool.noConfusion h.1⟩
    rw [hdis]
    simp only [ha05, hs03, hs53, hwb, hwbb, show (0 : Int) + 1 = 1 by omega,
               show ¬ ((16 : Int) < 5 + 2) by omega, ↓reduceIte]
    have hstep : brotli_checked_step_meta_block_typed w2Buf 0 5 40 2 1024 16 m0 =
        brotli_checked_meta_fail_typed m0 (-8) := by
      have hf22 : brotli_checked_flag_set_p_typed 2 2 = true := by decide
      unfold brotli_checked_step_meta_block_typed; dsimp only [m0]
      simp only [meta_write_get1 dirtyMeta hdm, meta_write_get2 dirtyMeta hdm,
                 meta_write_get3 dirtyMeta hdm, meta_write_get5 dirtyMeta hdm,
                 meta_write_get6 dirtyMeta hdm, meta_write_get9 dirtyMeta hdm,
                 show ¬ ((40 : Int) - 1 < 1) by omega, hrb1,
                 show (1 : Int) + 1 = 2 by omega, show ¬ ((40 : Int) - 2 < 1) by omega,
                 decide_true, decide_false, Bool.and_false, Bool.false_eq_true,
                 hrb2, show (0 : Int) ≠ 1 by omega, show ¬ ((0 : Int) ≥ 16) by omega,
                 show (2 : Int) + 1 = 3 by omega, show ¬ ((40 : Int) - 3 < 2) by omega,
                 hrb3, show (0 : Int) ≠ 3 by omega, show aFxAddInt 4 0 = 4 by decide,
                 show aFxShlInt 4 2 = 16 by decide, show (3 : Int) + 2 = 5 by omega,
                 show ¬ ((40 : Int) - 5 < 16) by omega, hrb5, show ¬ ((4 : Int) > 4) by omega,
                 show ¬ ((0 : Int) + 1 > 1024 - 0) by omega, show aFxAddInt 0 1 = 1 by decide,
                 show (5 : Int) + 16 = 21 by omega, show (1 : Int) ≠ 0 by omega, Bool.false_and,
                 hf22, ↓reduceDIte, ↓reduceIte]
    have hrc : brotli_checked_get_i64_typed (brotli_checked_meta_fail_typed m0 (-8)) 0 ≠ 2 := by
      unfold brotli_checked_meta_fail_typed; rw [meta_write_get0 m0 hm0]; decide
    exact meta_loop_step_stop w2Buf m0 0 5 40 2 1024 16 (5 + 2) _ (by omega) _ hstep hrc
  -- Non-all-zero ISLAST = 1 compressed header witness: 02 00 20 00 -> rc = 1
  have hnz_rc : brotli_checked_brotli_meta_rc_typed
      (brotli_checked_brotli_validate_into_typed w2NzBuf 0 4 0 24 1024 16 dirtyMeta) = 1 := by
    have hlnz : aU8VecLenTyped w2NzBuf = 4 := sparseBuf_len 4 w2NzBytes
    have h0 : brotli_checked_read_bits_typed w2NzBuf 0 1 = 0 := by rw [w2Nz_read_bits 0 1 (by omega) (by omega)]; decide
    have h1 : brotli_checked_read_bits_typed w2NzBuf 1 1 = 1 := by rw [w2Nz_read_bits 1 1 (by omega) (by omega)]; decide
    have h2 : brotli_checked_read_bits_typed w2NzBuf 2 1 = 0 := by rw [w2Nz_read_bits 2 1 (by omega) (by omega)]; decide
    have h3 : brotli_checked_read_bits_typed w2NzBuf 3 2 = 0 := by rw [w2Nz_read_bits 3 2 (by omega) (by omega)]; decide
    have h5 : brotli_checked_read_bits_typed w2NzBuf 5 16 = 0 := by rw [w2Nz_read_bits 5 16 (by omega) (by omega)]; decide
    have h21 : brotli_checked_read_bits_typed w2NzBuf 21 1 = 1 := by rw [w2Nz_read_bits 21 1 (by omega) (by omega)]; decide
    have h22 : brotli_checked_read_bits_typed w2NzBuf 22 3 = 0 := by rw [w2Nz_read_bits 22 3 (by omega) (by omega)]; decide
    have hvu : brotli_checked_varu8_val_typed w2NzBuf 21 32 = 2 ∧
        brotli_checked_varu8_bits_typed w2NzBuf 21 = 4 :=
      (brotli_varu8_decode_exact w2NzBuf 21 32).2.2.2.2.1
        ⟨by omega, by rw [hlnz]; omega, by omega, by omega, h22⟩
    have hch_nz : brotli_checked_validate_comp_hdr_typed w2NzBuf 21 32 = 0 := by
      have hs := (brotli_validate_comp_hdr_sound w2NzBuf 21 32).2.2.1 (by rw [hvu.1]; omega)
      rw [hs, hvu.2]; decide
    have hwb_nz : brotli_checked_decode_wbits_val_typed w2NzBuf 0 32 = 16 := by
      unfold brotli_checked_decode_wbits_val_typed
      simp only [show ¬ ((32 : Int) - 0 < 1) by omega, h0, ↓reduceDIte]
    have hwbb_nz : brotli_checked_decode_wbits_bits_typed w2NzBuf 0 = 1 := by
      unfold brotli_checked_decode_wbits_bits_typed; simp only [h0, ↓reduceDIte]
    have hfl0 : brotli_checked_brotli_flags_valid_p_typed 0 = true := by decide
    have hsp4 : brotli_checked_check_span_typed 4 0 4 = true := by decide
    have hf08 : brotli_checked_flag_set_p_typed 0 8 = false := by decide
    have ha04 : aFxAddInt 0 4 = 4 := by decide
    have hs03 : aFxShlInt 0 3 = 0 := by decide
    have hs43 : aFxShlInt 4 3 = 32 := by decide
    have hdis := (brotli_meta_loop_fuel_and_dispatch_wiring w2NzBuf dirtyMeta 0 4 0 24 1024 16 0 (by omega)).2.2.1
      ⟨hdm, hfl0, by omega, by omega, by omega, by omega, by rw [hlnz]; exact hsp4, by omega, by omega,
       by rw [ha04, hs03, hs43, hwb_nz]; omega, by rw [ha04, hs03, hs43, hwb_nz]; omega,
       by rw [hf08]; intro h; exact Bool.noConfusion h.1⟩
    rw [hdis]
    simp only [ha04, hs03, hs43, hwb_nz, hwbb_nz, show (0 : Int) + 1 = 1 by omega,
               show ¬ ((16 : Int) < 4 + 2) by omega, ↓reduceIte]
    have hstep : brotli_checked_step_meta_block_typed w2NzBuf 0 4 32 0 1024 16 m0 =
        brotli_checked_meta_write_typed m0 1 16 1 0 1 0 1 1 (-1) (-1) := by
      have hf02 : brotli_checked_flag_set_p_typed 0 2 = false := by decide
      unfold brotli_checked_step_meta_block_typed; dsimp only [m0]
      simp only [meta_write_get1 dirtyMeta hdm, meta_write_get2 dirtyMeta hdm,
                 meta_write_get3 dirtyMeta hdm, meta_write_get5 dirtyMeta hdm,
                 meta_write_get6 dirtyMeta hdm, meta_write_get9 dirtyMeta hdm,
                 show ¬ ((32 : Int) - 1 < 1) by omega, h1,
                 show (1 : Int) + 1 = 2 by omega, show ¬ ((32 : Int) - 2 < 1) by omega,
                 decide_true, decide_false, Bool.and_false, Bool.false_eq_true,
                 h2, show (0 : Int) ≠ 1 by omega, show ¬ ((0 : Int) ≥ 16) by omega,
                 show (2 : Int) + 1 = 3 by omega, show ¬ ((32 : Int) - 3 < 2) by omega,
                 h3, show (0 : Int) ≠ 3 by omega, show aFxAddInt 4 0 = 4 by decide,
                 show aFxShlInt 4 2 = 16 by decide, show (3 : Int) + 2 = 5 by omega,
                 show ¬ ((32 : Int) - 5 < 16) by omega, h5, show ¬ ((4 : Int) > 4) by omega,
                 show ¬ ((0 : Int) + 1 > 1024 - 0) by omega, show aFxAddInt 0 1 = 1 by decide,
                 show (5 : Int) + 16 = 21 by omega, Bool.false_and, hf02,
                 hch_nz, show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte, ↓reduceIte]
      apply meta_write_eq_of_args <;> omega
    have hrc : brotli_checked_get_i64_typed (brotli_checked_meta_write_typed m0 1 16 1 0 1 0 1 1 (-1) (-1)) 0 ≠ 2 := by
      rw [meta_write_get0 m0 hm0]; decide
    rw [meta_loop_step_stop w2NzBuf m0 0 4 32 0 1024 16 (4 + 2) _ (by omega) _ hstep hrc,
        meta_rc_in_bounds _ (by rw [meta_write_len]; exact hm0),
        meta_write_ref m0 hm0 _ _ _ _ _ _ _ _ _ _ 0 (by omega) (by omega)]
    rfl
  -- Truncated 4-byte 02 00 00 00 -> -2 (catches missing NPOSTFIX..NTREESD truncation check)
  have htr4_rc : brotli_checked_brotli_meta_rc_typed
      (brotli_checked_brotli_validate_into_typed w2Buf 0 4 0 24 1024 16 dirtyMeta) = -2 := by
    have hch_tr4 : brotli_checked_validate_comp_hdr_typed w2Buf 21 32 = -2 := by
      have hv1 : brotli_checked_varu8_val_typed w2Buf 21 32 = 1 ∧ brotli_checked_varu8_bits_typed w2Buf 21 = 1 :=
        (brotli_varu8_decode_exact w2Buf 21 32).2.2.1 ⟨by omega, by rw [hlen]; omega, by omega, hrb21⟩
      have hv2 : brotli_checked_varu8_val_typed w2Buf 22 32 = 1 ∧ brotli_checked_varu8_bits_typed w2Buf 22 = 1 :=
        (brotli_varu8_decode_exact w2Buf 22 32).2.2.1 ⟨by omega, by rw [hlen]; omega, by omega, hrb22⟩
      have hv3 : brotli_checked_varu8_val_typed w2Buf 23 32 = 1 ∧ brotli_checked_varu8_bits_typed w2Buf 23 = 1 :=
        (brotli_varu8_decode_exact w2Buf 23 32).2.2.1 ⟨by omega, by rw [hlen]; omega, by omega, hrb23⟩
      have hv4 : brotli_checked_varu8_val_typed w2Buf 32 32 = -2 :=
        (brotli_varu8_decode_exact w2Buf 32 32).2.1 (by omega)
      have hs := (brotli_validate_comp_hdr_sound w2Buf 21 32).2.2.2.2.2.2.2.2.1
      rw [hv1.1, hv1.2, show (21 : Int) + 1 = 22 by omega,
          hv2.1, hv2.2, show (22 : Int) + 1 = 23 by omega,
          hv3.1, hv3.2, show (23 : Int) + 1 = 24 by omega,
          show (24 : Int) + 8 = 32 by omega, hv4] at hs
      exact hs rfl rfl rfl (by omega) (by omega)
    have hwb4 : brotli_checked_decode_wbits_val_typed w2Buf 0 32 = 16 := by
      unfold brotli_checked_decode_wbits_val_typed
      simp only [show ¬ ((32 : Int) - 0 < 1) by omega, hrb0, ↓reduceDIte]
    have hfl0 : brotli_checked_brotli_flags_valid_p_typed 0 = true := by decide
    have hsp54 : brotli_checked_check_span_typed 5 0 4 = true := by decide
    have hf08 : brotli_checked_flag_set_p_typed 0 8 = false := by decide
    have ha04 : aFxAddInt 0 4 = 4 := by decide
    have hs03 : aFxShlInt 0 3 = 0 := by decide
    have hs43 : aFxShlInt 4 3 = 32 := by decide
    have hdis := (brotli_meta_loop_fuel_and_dispatch_wiring w2Buf dirtyMeta 0 4 0 24 1024 16 0 (by omega)).2.2.1
      ⟨hdm, hfl0, by omega, by omega, by omega, by omega, by rw [hlen]; exact hsp54, by omega, by omega,
       by rw [ha04, hs03, hs43, hwb4]; omega, by rw [ha04, hs03, hs43, hwb4]; omega,
       by rw [hf08]; intro h; exact Bool.noConfusion h.1⟩
    rw [hdis]
    simp only [ha04, hs03, hs43, hwb4, hwbb, show (0 : Int) + 1 = 1 by omega,
               show ¬ ((16 : Int) < 4 + 2) by omega, ↓reduceIte]
    have hstep : brotli_checked_step_meta_block_typed w2Buf 0 4 32 0 1024 16 m0 =
        brotli_checked_meta_fail_typed m0 (-2) := by
      have hf02 : brotli_checked_flag_set_p_typed 0 2 = false := by decide
      unfold brotli_checked_step_meta_block_typed; dsimp only [m0]
      simp only [meta_write_get1 dirtyMeta hdm, meta_write_get2 dirtyMeta hdm,
                 meta_write_get3 dirtyMeta hdm, meta_write_get5 dirtyMeta hdm,
                 meta_write_get6 dirtyMeta hdm, meta_write_get9 dirtyMeta hdm,
                 show ¬ ((32 : Int) - 1 < 1) by omega, hrb1,
                 show (1 : Int) + 1 = 2 by omega, show ¬ ((32 : Int) - 2 < 1) by omega,
                 decide_true, decide_false, Bool.and_false, Bool.false_eq_true,
                 hrb2, show (0 : Int) ≠ 1 by omega, show ¬ ((0 : Int) ≥ 16) by omega,
                 show (2 : Int) + 1 = 3 by omega, show ¬ ((32 : Int) - 3 < 2) by omega,
                 hrb3, show (0 : Int) ≠ 3 by omega, show aFxAddInt 4 0 = 4 by decide,
                 show aFxShlInt 4 2 = 16 by decide, show (3 : Int) + 2 = 5 by omega,
                 show ¬ ((32 : Int) - 5 < 16) by omega, hrb5, show ¬ ((4 : Int) > 4) by omega,
                 show ¬ ((0 : Int) + 1 > 1024 - 0) by omega, show aFxAddInt 0 1 = 1 by decide,
                 show (5 : Int) + 16 = 21 by omega, show (1 : Int) ≠ 0 by omega, Bool.false_and,
                 hf02, hch_tr4, show (-2 : Int) < 0 by omega, ↓reduceDIte, ↓reduceIte]
    have hrc : brotli_checked_get_i64_typed (brotli_checked_meta_fail_typed m0 (-2)) 0 ≠ 2 := by
      unfold brotli_checked_meta_fail_typed; rw [meta_write_get0 m0 hm0]; decide
    rw [meta_loop_step_stop w2Buf m0 0 4 32 0 1024 16 (4 + 2) _ (by omega) _ hstep hrc]
    exact meta_fail_rc m0 (-2) hm0
  -- Truncated NTREESD witness: 81 00 00 00 80 (WBITS=17, ISLAST=1, bit 39 = 1) -> -2
  have htrnt_rc : brotli_checked_brotli_meta_rc_typed
      (brotli_checked_brotli_validate_into_typed w2TrNtBuf 0 5 0 24 1024 16 dirtyMeta) = -2 := by
    have hlnt : aU8VecLenTyped w2TrNtBuf = 5 := sparseBuf_len 5 w2TrNtBytes
    have ht0 : brotli_checked_read_bits_typed w2TrNtBuf 0 1 = 1 := by rw [w2TrNt_read_bits 0 1 (by omega) (by omega)]; decide
    have ht1 : brotli_checked_read_bits_typed w2TrNtBuf 1 3 = 0 := by rw [w2TrNt_read_bits 1 3 (by omega) (by omega)]; decide
    have ht4 : brotli_checked_read_bits_typed w2TrNtBuf 4 3 = 0 := by rw [w2TrNt_read_bits 4 3 (by omega) (by omega)]; decide
    have ht7 : brotli_checked_read_bits_typed w2TrNtBuf 7 1 = 1 := by rw [w2TrNt_read_bits 7 1 (by omega) (by omega)]; decide
    have ht8 : brotli_checked_read_bits_typed w2TrNtBuf 8 1 = 0 := by rw [w2TrNt_read_bits 8 1 (by omega) (by omega)]; decide
    have ht9 : brotli_checked_read_bits_typed w2TrNtBuf 9 2 = 0 := by rw [w2TrNt_read_bits 9 2 (by omega) (by omega)]; decide
    have ht11 : brotli_checked_read_bits_typed w2TrNtBuf 11 16 = 0 := by rw [w2TrNt_read_bits 11 16 (by omega) (by omega)]; decide
    have ht27 : brotli_checked_read_bits_typed w2TrNtBuf 27 1 = 0 := by rw [w2TrNt_read_bits 27 1 (by omega) (by omega)]; decide
    have ht28 : brotli_checked_read_bits_typed w2TrNtBuf 28 1 = 0 := by rw [w2TrNt_read_bits 28 1 (by omega) (by omega)]; decide
    have ht29 : brotli_checked_read_bits_typed w2TrNtBuf 29 1 = 0 := by rw [w2TrNt_read_bits 29 1 (by omega) (by omega)]; decide
    have ht38 : brotli_checked_read_bits_typed w2TrNtBuf 38 1 = 0 := by rw [w2TrNt_read_bits 38 1 (by omega) (by omega)]; decide
    have ht39 : brotli_checked_read_bits_typed w2TrNtBuf 39 1 = 1 := by rw [w2TrNt_read_bits 39 1 (by omega) (by omega)]; decide
    have hch_nt : brotli_checked_validate_comp_hdr_typed w2TrNtBuf 27 40 = -2 := by
      have hv1 : brotli_checked_varu8_val_typed w2TrNtBuf 27 40 = 1 ∧ brotli_checked_varu8_bits_typed w2TrNtBuf 27 = 1 :=
        (brotli_varu8_decode_exact w2TrNtBuf 27 40).2.2.1 ⟨by omega, by rw [hlnt]; omega, by omega, ht27⟩
      have hv2 : brotli_checked_varu8_val_typed w2TrNtBuf 28 40 = 1 ∧ brotli_checked_varu8_bits_typed w2TrNtBuf 28 = 1 :=
        (brotli_varu8_decode_exact w2TrNtBuf 28 40).2.2.1 ⟨by omega, by rw [hlnt]; omega, by omega, ht28⟩
      have hv3 : brotli_checked_varu8_val_typed w2TrNtBuf 29 40 = 1 ∧ brotli_checked_varu8_bits_typed w2TrNtBuf 29 = 1 :=
        (brotli_varu8_decode_exact w2TrNtBuf 29 40).2.2.1 ⟨by omega, by rw [hlnt]; omega, by omega, ht29⟩
      have hv4 : brotli_checked_varu8_val_typed w2TrNtBuf 38 40 = 1 ∧ brotli_checked_varu8_bits_typed w2TrNtBuf 38 = 1 :=
        (brotli_varu8_decode_exact w2TrNtBuf 38 40).2.2.1 ⟨by omega, by rw [hlnt]; omega, by omega, ht38⟩
      have hv5 : brotli_checked_varu8_val_typed w2TrNtBuf 39 40 = -2 :=
        (brotli_varu8_decode_exact w2TrNtBuf 39 40).2.2.2.1 ⟨by omega, by rw [hlnt]; omega, by omega, by omega, by omega⟩
      have hs := (brotli_validate_comp_hdr_sound w2TrNtBuf 27 40).2.2.2.2.2.2.2.2.2.2
      rw [hv1.1, hv1.2, show (27 : Int) + 1 = 28 by omega,
          hv2.1, hv2.2, show (28 : Int) + 1 = 29 by omega,
          hv3.1, hv3.2, show (29 : Int) + 1 = 30 by omega,
          show (30 : Int) + 8 = 38 by omega,
          hv4.1, hv4.2, show (38 : Int) + 1 = 39 by omega, hv5] at hs
      exact (hs rfl rfl rfl (by omega) rfl).1 (by omega)
    have hwb_nt : brotli_checked_decode_wbits_val_typed w2TrNtBuf 0 40 = 17 := by
      unfold brotli_checked_decode_wbits_val_typed
      simp only [show ¬ ((40 : Int) - 0 < 1) by omega, ht0, show (1 : Int) ≠ 0 by omega,
                 show ¬ ((40 : Int) - 0 < 4) by omega, show (0 : Int) + 1 = 1 by omega, ht1,
                 show (0 : Int) + 4 = 4 by omega, decide_true, Bool.not_true, Bool.false_eq_true,
                 show ¬ ((40 : Int) - 0 < 7) by omega, ht4, ↓reduceDIte]
    have hwbb_nt : brotli_checked_decode_wbits_bits_typed w2TrNtBuf 0 = 7 := by
      unfold brotli_checked_decode_wbits_bits_typed
      simp only [ht0, show (1 : Int) ≠ 0 by omega, show (0 : Int) + 1 = 1 by omega, ht1,
                 decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    let m0nt := brotli_checked_meta_write_typed dirtyMeta 2 17 0 0 0 0 0 0 0 7
    have hm0nt : 10 ≤ aI64VecLenTyped m0nt := by rw [meta_write_len]; exact hdm
    have hfl0 : brotli_checked_brotli_flags_valid_p_typed 0 = true := by decide
    have hsp5 : brotli_checked_check_span_typed 5 0 5 = true := by decide
    have hf08 : brotli_checked_flag_set_p_typed 0 8 = false := by decide
    have ha05 : aFxAddInt 0 5 = 5 := by decide
    have hs03 : aFxShlInt 0 3 = 0 := by decide
    have hs53 : aFxShlInt 5 3 = 40 := by decide
    have hdis := (brotli_meta_loop_fuel_and_dispatch_wiring w2TrNtBuf dirtyMeta 0 5 0 24 1024 16 0 (by omega)).2.2.1
      ⟨hdm, hfl0, by omega, by omega, by omega, by omega, by rw [hlnt]; exact hsp5, by omega, by omega,
       by rw [ha05, hs03, hs53, hwb_nt]; omega, by rw [ha05, hs03, hs53, hwb_nt]; omega,
       by rw [hf08]; intro h; exact Bool.noConfusion h.1⟩
    rw [hdis]
    simp only [ha05, hs03, hs53, hwb_nt, hwbb_nt, show (0 : Int) + 7 = 7 by omega,
               show ¬ ((16 : Int) < 5 + 2) by omega, ↓reduceIte]
    have hstep : brotli_checked_step_meta_block_typed w2TrNtBuf 0 5 40 0 1024 16 m0nt =
        brotli_checked_meta_fail_typed m0nt (-2) := by
      have hf02 : brotli_checked_flag_set_p_typed 0 2 = false := by decide
      unfold brotli_checked_step_meta_block_typed; dsimp only [m0nt]
      simp only [meta_write_get1 dirtyMeta hdm, meta_write_get2 dirtyMeta hdm,
                 meta_write_get3 dirtyMeta hdm, meta_write_get5 dirtyMeta hdm,
                 meta_write_get6 dirtyMeta hdm, meta_write_get9 dirtyMeta hdm,
                 show ¬ ((40 : Int) - 7 < 1) by omega, ht7,
                 show (7 : Int) + 1 = 8 by omega, show ¬ ((40 : Int) - 8 < 1) by omega,
                 decide_true, decide_false, Bool.and_false, Bool.false_eq_true,
                 ht8, show (0 : Int) ≠ 1 by omega, show ¬ ((0 : Int) ≥ 16) by omega,
                 show (8 : Int) + 1 = 9 by omega, show ¬ ((40 : Int) - 9 < 2) by omega,
                 ht9, show (0 : Int) ≠ 3 by omega, show aFxAddInt 4 0 = 4 by decide,
                 show aFxShlInt 4 2 = 16 by decide, show (9 : Int) + 2 = 11 by omega,
                 show ¬ ((40 : Int) - 11 < 16) by omega, ht11, show ¬ ((4 : Int) > 4) by omega,
                 show ¬ ((0 : Int) + 1 > 1024 - 0) by omega, show aFxAddInt 0 1 = 1 by decide,
                 show (11 : Int) + 16 = 27 by omega, show (1 : Int) ≠ 0 by omega, Bool.false_and,
                 hf02, hch_nt, show (-2 : Int) < 0 by omega, ↓reduceDIte, ↓reduceIte]
    have hrc : brotli_checked_get_i64_typed (brotli_checked_meta_fail_typed m0nt (-2)) 0 ≠ 2 := by
      unfold brotli_checked_meta_fail_typed; rw [meta_write_get0 m0nt hm0nt]; decide
    rw [meta_loop_step_stop w2TrNtBuf m0nt 0 5 40 0 1024 16 (5 + 2) _ (by omega) _ hstep hrc]
    exact meta_fail_rc m0nt (-2) hm0nt
  dsimp only
  rw [hok, show brotli_checked_br_flag_forbid_compressed_typed = 2 from rfl, hforb,
      meta_rc_in_bounds _ (by rw [meta_write_len]; exact hm0), meta_fail_rc m0 (-8) hm0]
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, rfl, hnz_rc, htr4_rc, htrnt_rc⟩
  all_goals
    rw [meta_write_ref m0 hm0 _ _ _ _ _ _ _ _ _ _ _ (by omega) (by omega)]
    rfl

private def errBuf1 (b0 : Int) (k : Nat) : Int := if k = 0 then b0 else 0
private noncomputable def wResWbitsBuf : List Int := sparseBuf 1 (errBuf1 17)
private noncomputable def wNonCanBuf : List Int := sparseBuf 4 (errBuf1 4)
private noncomputable def wBadPadBuf : List Int := sparseBuf 1 (errBuf1 134)
private noncomputable def wEmptyBrotliBuf : List Int := sparseBuf 1 (errBuf1 6)
private noncomputable def wTrailBuf : List Int := sparseBuf 2 (errBuf1 6)
private noncomputable def wSmallDst : List Int := sparseBuf 3 (fun _ => 170)

private theorem errBuf1_read_bits (n : Nat) (b0 bp nb : Int)
    (hb0 : 0 ≤ b0) (hb1 : b0 < 256) (hbp0 : 0 ≤ bp) (hbp1 : bp < 8 * (n : Int))
    (hn : n ≤ 1000) :
    brotli_checked_read_bits_typed (sparseBuf n (errBuf1 b0)) bp nb =
      let byte_i := aFxShrInt bp 3
      let c0 := if byte_i = 0 ∧ 0 < n then b0 else 0
      aFxAndInt (aFxShrInt c0 (aFxAndInt bp 7)) (aFxSubInt (aFxShlInt 1 nb) 1) := by
  unfold brotli_checked_read_bits_typed
  have hbi : 0 ≤ aFxShrInt bp 3 := by
    rw [fxShr3_of_bounds hbp0 (by unfold aFxHalf; omega)]; omega
  dsimp only
  have hg : ∀ x : Int, 0 ≤ x → brotli_checked_get_u8_typed (sparseBuf n (errBuf1 b0)) x =
      if x = 0 ∧ 0 < n then b0 else 0 := by
    intro x hx
    by_cases hlt : x < (n : Int)
    · rw [sparseBuf_get n (errBuf1 b0) x hx hlt
            (by unfold errBuf1; split <;> omega) (by unfold errBuf1; split <;> omega)]
      unfold errBuf1; split
      · rename_i h0; have hx0 : x = 0 := by omega
        simp only [hx0, show 0 < n by omega, and_self, ↓reduceIte]
      · rename_i hne; have hxne : ¬ (x = 0 ∧ 0 < n) := by omega
        simp only [hxne, ↓reduceIte]
    · rw [sparseBuf_get_oob n (errBuf1 b0) x (Or.inr (by omega))]
      have hxne : ¬ (x = 0 ∧ 0 < n) := by omega
      simp only [hxne, ↓reduceIte]
  rw [hg _ hbi, hg _ (by omega), hg _ (by omega), hg _ (by omega)]
  have h1 : ¬ (aFxShrInt bp 3 + 1 = 0 ∧ 0 < n) := by omega
  have h2 : ¬ (aFxShrInt bp 3 + 2 = 0 ∧ 0 < n) := by omega
  have h3 : ¬ (aFxShrInt bp 3 + 3 = 0 ∧ 0 < n) := by omega
  simp only [h1, h2, h3, ↓reduceIte]
  have hz : aFxOrInt (aFxShlInt 0 8) (aFxOrInt (aFxShlInt 0 16) (aFxShlInt 0 24)) = 0 := by decide
  rw [hz]
  have hor0 : ∀ c : Int, 0 ≤ c → c ≤ 255 → aFxOrInt c 0 = c := by
    intro c hc0 hc1; unfold aFxOrInt
    have hmc : Int.emod c aFxModVal = c := Int.emod_eq_of_lt hc0 (by unfold aFxModVal; omega)
    have hm0 : Int.emod 0 aFxModVal = 0 := by decide
    rw [hmc, hm0]; simp only [Int.toNat_zero, Nat.or_zero]
    rw [Int.ofNat_eq_natCast, Int.toNat_of_nonneg hc0]
    exact fxWrap_of_bounds (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)
  split
  · rw [hor0 b0 hb0 (by omega)]
  · rw [hor0 0 (by omega) (by omega)]

/-- 25. Concrete end-to-end witness covering ALL deterministic error codes `-1` through `-12`
    through `brotli-validate-into` and `brotli-encode-uncompressed-into` (including `-12`
    leaving `dst` completely untouched). -/
theorem witness_all_error_codes_end_to_end :
    -- Truncated ISUNCOMPRESSED, MNIBBLES and MSKIPLEN, respectively.
    brotli_checked_brotli_validate_typed [0x04, 0, 0x10] 0 3 0 24 1073741824 16 = -2 ∧
    brotli_checked_brotli_validate_typed [0x21] 0 1 0 24 1073741824 16 = -2 ∧
    brotli_checked_brotli_validate_typed [0xac] 0 1 0 24 1073741824 16 = -2 ∧
    brotli_checked_brotli_meta_rc_typed
      (brotli_checked_brotli_validate_into_typed w1Buf 0 10 32 24 1024 16 dirtyMeta) = -1 ∧
    brotli_checked_brotli_meta_rc_typed
      (brotli_checked_brotli_validate_into_typed w1Buf 0 0 0 24 1024 16 dirtyMeta) = -2 ∧
    brotli_checked_brotli_meta_rc_typed
      (brotli_checked_brotli_validate_into_typed wResWbitsBuf 0 1 0 24 1024 16 dirtyMeta) = -3 ∧
    brotli_checked_brotli_meta_rc_typed
      (brotli_checked_brotli_validate_into_typed wNonCanBuf 0 4 0 24 1024 16 dirtyMeta) = -4 ∧
    brotli_checked_brotli_meta_rc_typed
      (brotli_checked_brotli_validate_into_typed wBadPadBuf 0 1 0 24 1024 16 dirtyMeta) = -5 ∧
    brotli_checked_brotli_meta_rc_typed
      (brotli_checked_brotli_validate_into_typed w1Buf 0 10 0 24 1024 1 dirtyMeta) = -6 ∧
    brotli_checked_brotli_meta_rc_typed
      (brotli_checked_brotli_validate_into_typed w1Buf 0 10 1 24 1024 16 dirtyMeta) = -7 ∧
    brotli_checked_brotli_meta_rc_typed
      (brotli_checked_brotli_validate_into_typed w2Buf 0 5 2 24 1024 16 dirtyMeta) = -8 ∧
    brotli_checked_brotli_meta_rc_typed
      (brotli_checked_brotli_validate_into_typed wEmptyBrotliBuf 0 1 16 24 1024 16 dirtyMeta) = -9 ∧
    brotli_checked_brotli_meta_rc_typed
      (brotli_checked_brotli_validate_into_typed wTrailBuf 0 2 4 24 1024 16 dirtyMeta) = -10 ∧
    brotli_checked_brotli_meta_rc_typed
      (brotli_checked_brotli_validate_into_typed w1Buf 0 10 0 24 1 16 dirtyMeta) = -11 ∧
    brotli_checked_brotli_encode_uncompressed_check_typed
      (aU8VecLenTyped w1Buf) 0 4 (aU8VecLenTyped wSmallDst) 0 = -12 ∧
    brotli_checked_brotli_encode_uncompressed_into_typed wSmallDst 0 w1Buf 0 4 = wSmallDst := by
  have hdm : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hw1l : aU8VecLenTyped w1Buf = 10 := sparseBuf_len 10 w1Bytes
  refine ⟨by decide +kernel, by decide +kernel, by decide +kernel,
          ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  -- -1: invalid flags = 32
  · rw [(brotli_validate_into_bad_args_and_empty w1Buf dirtyMeta 0 10 32 24 1024 16).1
          (Or.inr (Or.inl (by decide)))]
    exact meta_fail_rc dirtyMeta (-1) hdm
  -- -2: empty slice slen = 0
  · exact ((brotli_validate_into_bad_args_and_empty w1Buf dirtyMeta 0 0 0 24 1024 16).2
      ⟨hdm, by decide, by omega, by omega, by omega, by omega, by rw [hw1l]; decide, by omega⟩).2
  -- -3: reserved WBITS 0x11
  · have hlen : aU8VecLenTyped wResWbitsBuf = 1 := sparseBuf_len 1 (errBuf1 17)
    have hwb : brotli_checked_decode_wbits_val_typed wResWbitsBuf 0 8 = -3 := by
      unfold brotli_checked_decode_wbits_val_typed
      have hb0 : brotli_checked_read_bits_typed wResWbitsBuf 0 1 = 1 := by
        rw [wResWbitsBuf, errBuf1_read_bits 1 17 0 1 (by omega) (by omega) (by omega) (by omega) (by omega)]; decide
      have hb1 : brotli_checked_read_bits_typed wResWbitsBuf 1 3 = 0 := by
        rw [wResWbitsBuf, errBuf1_read_bits 1 17 1 3 (by omega) (by omega) (by omega) (by omega) (by omega)]; decide
      have hb2 : brotli_checked_read_bits_typed wResWbitsBuf 4 3 = 1 := by
        rw [wResWbitsBuf, errBuf1_read_bits 1 17 4 3 (by omega) (by omega) (by omega) (by omega) (by omega)]; decide
      simp only [show ¬ ((8 : Int) - 0 < 1) by omega, hb0, show (1 : Int) ≠ 0 by omega,
                 show ¬ ((8 : Int) - 0 < 4) by omega, show (0 : Int) + 1 = 1 by omega,
                 hb1, decide_true, Bool.not_true, Bool.false_eq_true,
                 show ¬ ((8 : Int) - 0 < 7) by omega, show (0 : Int) + 4 = 4 by omega,
                 hb2, ↓reduceDIte]
    have hres := (brotli_validate_into_wbits_policy_reject wResWbitsBuf dirtyMeta 0 1 0 24 1024 16
      hdm (by decide) (by omega) (by omega) (by omega) (by omega) (by rw [hlen]; decide)
      (by omega) (by omega)).1
    have hwb' : brotli_checked_decode_wbits_val_typed wResWbitsBuf (aFxShlInt 0 3)
        (aFxShlInt (aFxAddInt 0 1) 3) = -3 := by
      simpa only [show aFxShlInt 0 3 = 0 by decide, show aFxAddInt 0 1 = 1 by decide,
                  show aFxShlInt 1 3 = 8 by decide] using hwb
    rw [hres (by omega), hwb']
    exact meta_fail_rc dirtyMeta (-3) hdm
  -- -4: non-canonical MNIBBLES=5 with top nibble 0
  · have hlen : aU8VecLenTyped wNonCanBuf = 4 := sparseBuf_len 4 (errBuf1 4)
    have hb0 : brotli_checked_read_bits_typed wNonCanBuf 0 1 = 0 := by
      rw [wNonCanBuf, errBuf1_read_bits 4 4 0 1 (by omega) (by omega) (by omega) (by omega) (by omega)]; decide
    have hb1 : brotli_checked_read_bits_typed wNonCanBuf 1 1 = 0 := by
      rw [wNonCanBuf, errBuf1_read_bits 4 4 1 1 (by omega) (by omega) (by omega) (by omega) (by omega)]; decide
    have hb2 : brotli_checked_read_bits_typed wNonCanBuf 2 2 = 1 := by
      rw [wNonCanBuf, errBuf1_read_bits 4 4 2 2 (by omega) (by omega) (by omega) (by omega) (by omega)]; decide
    have hb4 : brotli_checked_read_bits_typed wNonCanBuf 4 20 = 0 := by
      rw [wNonCanBuf, errBuf1_read_bits 4 4 4 20 (by omega) (by omega) (by omega) (by omega) (by omega)]; decide
    have hwb : brotli_checked_decode_wbits_val_typed wNonCanBuf 0 32 = 16 := by
      unfold brotli_checked_decode_wbits_val_typed
      simp only [show ¬ ((32 : Int) - 0 < 1) by omega, hb0, ↓reduceDIte]
    have hwbb : brotli_checked_decode_wbits_bits_typed wNonCanBuf 0 = 1 := by
      unfold brotli_checked_decode_wbits_bits_typed; simp only [hb0, ↓reduceDIte]
    have hfl0 : brotli_checked_brotli_flags_valid_p_typed 0 = true := by decide
    have hsp4 : brotli_checked_check_span_typed 4 0 4 = true := by decide
    have hf08 : brotli_checked_flag_set_p_typed 0 8 = false := by decide
    have ha04 : aFxAddInt 0 4 = 4 := by decide
    have hs03 : aFxShlInt 0 3 = 0 := by decide
    have hs43 : aFxShlInt 4 3 = 32 := by decide
    have hdis := (brotli_meta_loop_fuel_and_dispatch_wiring wNonCanBuf dirtyMeta 0 4 0 24 1024 16 0 (by omega)).2.2.1
      ⟨hdm, hfl0, by omega, by omega, by omega, by omega, by rw [hlen]; exact hsp4, by omega, by omega,
       by rw [ha04, hs03, hs43, hwb]; omega, by rw [ha04, hs03, hs43, hwb]; omega,
       by rw [hf08]; intro h; exact Bool.noConfusion h.1⟩
    rw [hdis]
    simp only [ha04, hs03, hs43, hwb, hwbb, show (0 : Int) + 1 = 1 by omega,
               show ¬ ((16 : Int) < 4 + 2) by omega, ↓reduceIte]
    let m0 := brotli_checked_meta_write_typed dirtyMeta 2 16 0 0 0 0 0 0 0 1
    have hm0 : 10 ≤ aI64VecLenTyped m0 := by rw [meta_write_len]; exact hdm
    have hstep : brotli_checked_step_meta_block_typed wNonCanBuf 0 4 32 0 1024 16 m0 =
        brotli_checked_meta_fail_typed m0 (-4) := by
      unfold brotli_checked_step_meta_block_typed; dsimp only [m0]
      simp only [meta_write_get1 dirtyMeta hdm, meta_write_get2 dirtyMeta hdm,
                 meta_write_get3 dirtyMeta hdm, meta_write_get5 dirtyMeta hdm,
                 meta_write_get6 dirtyMeta hdm, meta_write_get9 dirtyMeta hdm,
                 show ¬ ((32 : Int) - 1 < 1) by omega, hb1,
                 show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and, Bool.false_eq_true,
                 show ¬ ((0 : Int) ≥ 16) by omega, show (1 : Int) + 1 = 2 by omega,
                 show ¬ ((32 : Int) - 2 < 2) by omega, hb2, show (1 : Int) ≠ 3 by omega,
                 show aFxAddInt 4 1 = 5 by decide, show aFxShlInt 5 2 = 20 by decide,
                 show (2 : Int) + 2 = 4 by omega, show ¬ ((32 : Int) - 4 < 20) by omega,
                 hb4, show (5 : Int) > 4 by omega, show aFxSubInt 5 1 = 4 by decide,
                 show aFxShlInt 4 2 = 16 by decide, show aFxShrInt 0 16 = 0 by decide,
                 decide_true, Bool.and_self, ↓reduceDIte, ↓reduceIte]
    have hrc : brotli_checked_get_i64_typed (brotli_checked_meta_fail_typed m0 (-4)) 0 ≠ 2 := by
      unfold brotli_checked_meta_fail_typed; rw [meta_write_get0 m0 hm0]; decide
    rw [meta_loop_step_stop wNonCanBuf m0 0 4 32 0 1024 16 (4 + 2) _ (by omega) _ hstep hrc]
    exact meta_fail_rc m0 (-4) hm0
  -- -5: non-zero padding after ISLASTEMPTY (0x86 = 134)
  · have hlen : aU8VecLenTyped wBadPadBuf = 1 := sparseBuf_len 1 (errBuf1 134)
    have hb0 : brotli_checked_read_bits_typed wBadPadBuf 0 1 = 0 := by
      rw [wBadPadBuf, errBuf1_read_bits 1 134 0 1 (by omega) (by omega) (by omega) (by omega) (by omega)]; decide
    have hb1 : brotli_checked_read_bits_typed wBadPadBuf 1 1 = 1 := by
      rw [wBadPadBuf, errBuf1_read_bits 1 134 1 1 (by omega) (by omega) (by omega) (by omega) (by omega)]; decide
    have hb2 : brotli_checked_read_bits_typed wBadPadBuf 2 1 = 1 := by
      rw [wBadPadBuf, errBuf1_read_bits 1 134 2 1 (by omega) (by omega) (by omega) (by omega) (by omega)]; decide
    have hab3 : brotli_checked_align_zero_byte_typed wBadPadBuf 3 = -5 := by
      unfold brotli_checked_align_zero_byte_typed; dsimp only
      rw [show aFxShrInt 3 3 = 0 by decide, show aFxAndInt 3 7 = 3 by decide,
          wBadPadBuf, sparseBuf_get 1 (errBuf1 134) 0 (by omega) (by omega)
            (by decide) (by decide)]
      change (if _h : (3 : Int) = 0 then 0 else if _h : aFxShrInt 134 3 = 0 then 0 + 1 else -5) = -5
      decide
    have hwb : brotli_checked_decode_wbits_val_typed wBadPadBuf 0 8 = 16 := by
      unfold brotli_checked_decode_wbits_val_typed
      simp only [show ¬ ((8 : Int) - 0 < 1) by omega, hb0, ↓reduceDIte]
    have hwbb : brotli_checked_decode_wbits_bits_typed wBadPadBuf 0 = 1 := by
      unfold brotli_checked_decode_wbits_bits_typed; simp only [hb0, ↓reduceDIte]
    have hfl0 : brotli_checked_brotli_flags_valid_p_typed 0 = true := by decide
    have hsp1 : brotli_checked_check_span_typed 1 0 1 = true := by decide
    have hf08 : brotli_checked_flag_set_p_typed 0 8 = false := by decide
    have ha01 : aFxAddInt 0 1 = 1 := by decide
    have hs03 : aFxShlInt 0 3 = 0 := by decide
    have hs13 : aFxShlInt 1 3 = 8 := by decide
    have hdis := (brotli_meta_loop_fuel_and_dispatch_wiring wBadPadBuf dirtyMeta 0 1 0 24 1024 16 0 (by omega)).2.2.1
      ⟨hdm, hfl0, by omega, by omega, by omega, by omega, by rw [hlen]; exact hsp1, by omega, by omega,
       by rw [ha01, hs03, hs13, hwb]; omega, by rw [ha01, hs03, hs13, hwb]; omega,
       by rw [hf08]; intro h; exact Bool.noConfusion h.1⟩
    rw [hdis]
    simp only [ha01, hs03, hs13, hwb, hwbb, show (0 : Int) + 1 = 1 by omega,
               show ¬ ((16 : Int) < 1 + 2) by omega, ↓reduceIte]
    let m0 := brotli_checked_meta_write_typed dirtyMeta 2 16 0 0 0 0 0 0 0 1
    have hm0 : 10 ≤ aI64VecLenTyped m0 := by rw [meta_write_len]; exact hdm
    have hstep : brotli_checked_step_meta_block_typed wBadPadBuf 0 1 8 0 1024 16 m0 =
        brotli_checked_meta_fail_typed m0 (-5) := by
      unfold brotli_checked_step_meta_block_typed; dsimp only [m0]
      simp only [meta_write_get1 dirtyMeta hdm, meta_write_get2 dirtyMeta hdm,
                 meta_write_get3 dirtyMeta hdm, meta_write_get5 dirtyMeta hdm,
                 meta_write_get6 dirtyMeta hdm, meta_write_get9 dirtyMeta hdm,
                 show ¬ ((8 : Int) - 1 < 1) by omega, hb1,
                 show (1 : Int) + 1 = 2 by omega, show ¬ ((8 : Int) - 2 < 1) by omega,
                 decide_true, decide_false, Bool.and_false, Bool.false_eq_true,
                 hb2, Bool.and_self, show (2 : Int) + 1 = 3 by omega, hab3,
                 show (-5 : Int) < 0 by omega, ↓reduceDIte, ↓reduceIte]
    have hrc : brotli_checked_get_i64_typed (brotli_checked_meta_fail_typed m0 (-5)) 0 ≠ 2 := by
      unfold brotli_checked_meta_fail_typed; rw [meta_write_get0 m0 hm0]; decide
    rw [meta_loop_step_stop wBadPadBuf m0 0 1 8 0 1024 16 (1 + 2) _ (by omega) _ hstep hrc]
    exact meta_fail_rc m0 (-5) hm0
  -- -6: max_blocks = 1 on 2-block stream w1Buf
  · have hrb0 : brotli_checked_read_bits_typed w1Buf 0 1 = 0 := by
      rw [w1_read_bits 0 1 (by omega) (by omega)]; decide
    have hrb1 : brotli_checked_read_bits_typed w1Buf 1 1 = 0 := by
      rw [w1_read_bits 1 1 (by omega) (by omega)]; decide
    have hrb2 : brotli_checked_read_bits_typed w1Buf 2 2 = 0 := by
      rw [w1_read_bits 2 2 (by omega) (by omega)]; decide
    have hrb4 : brotli_checked_read_bits_typed w1Buf 4 16 = 1 := by
      rw [w1_read_bits 4 16 (by omega) (by omega)]; decide
    have hrb20 : brotli_checked_read_bits_typed w1Buf 20 1 = 1 := by
      rw [w1_read_bits 20 1 (by omega) (by omega)]; decide
    have hab21 : brotli_checked_align_zero_byte_typed w1Buf 21 = 3 := by
      unfold brotli_checked_align_zero_byte_typed; dsimp only
      rw [show aFxShrInt 21 3 = 2 by decide, show aFxAndInt 21 7 = 5 by decide,
          w1Buf_get 2 (by omega) (by omega)]; decide
    have hrb40 : brotli_checked_read_bits_typed w1Buf 40 1 = 0 := by
      rw [w1_read_bits 40 1 (by omega) (by omega)]; decide
    have hwb : brotli_checked_decode_wbits_val_typed w1Buf 0 80 = 16 := by
      unfold brotli_checked_decode_wbits_val_typed
      simp only [show ¬ ((80 : Int) - 0 < 1) by omega, hrb0, ↓reduceDIte]
    have hwbb : brotli_checked_decode_wbits_bits_typed w1Buf 0 = 1 := by
      unfold brotli_checked_decode_wbits_bits_typed; simp only [hrb0, ↓reduceDIte]
    have hfl0 : brotli_checked_brotli_flags_valid_p_typed 0 = true := by decide
    have hsp10 : brotli_checked_check_span_typed 10 0 10 = true := by decide
    have hf08 : brotli_checked_flag_set_p_typed 0 8 = false := by decide
    have ha010 : aFxAddInt 0 10 = 10 := by decide
    have hs03 : aFxShlInt 0 3 = 0 := by decide
    have hs103 : aFxShlInt 10 3 = 80 := by decide
    have hdis := (brotli_meta_loop_fuel_and_dispatch_wiring w1Buf dirtyMeta 0 10 0 24 1024 1 0 (by omega)).2.2.1
      ⟨hdm, hfl0, by omega, by omega, by omega, by omega, by rw [hw1l]; exact hsp10, by omega, by omega,
       by rw [ha010, hs03, hs103, hwb]; omega, by rw [ha010, hs03, hs103, hwb]; omega,
       by rw [hf08]; intro h; exact Bool.noConfusion h.1⟩
    rw [hdis]
    simp only [ha010, hs03, hs103, hwb, hwbb, show (0 : Int) + 1 = 1 by omega,
               show (1 : Int) < 10 + 2 by omega, ↓reduceIte]
    let m0 := brotli_checked_meta_write_typed dirtyMeta 2 16 0 0 0 0 0 0 0 1
    have hm0 : 10 ≤ aI64VecLenTyped m0 := by rw [meta_write_len]; exact hdm
    let m1 := brotli_checked_meta_write_typed m0 2 16 1 1 0 0 2 0 0 40
    have hm1 : 10 ≤ aI64VecLenTyped m1 := by rw [meta_write_len]; exact hm0
    have hstep1 : brotli_checked_step_meta_block_typed w1Buf 0 10 80 0 1024 1 m0 = m1 := by
      unfold brotli_checked_step_meta_block_typed; dsimp only [m0]
      simp only [meta_write_get1 dirtyMeta hdm, meta_write_get2 dirtyMeta hdm,
                 meta_write_get3 dirtyMeta hdm, meta_write_get5 dirtyMeta hdm,
                 meta_write_get6 dirtyMeta hdm, meta_write_get9 dirtyMeta hdm,
                 show ¬ ((80 : Int) - 1 < 1) by omega, hrb1,
                 show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and, Bool.false_eq_true,
                 show ¬ ((0 : Int) ≥ 1) by omega, show (1 : Int) + 1 = 2 by omega,
                 show ¬ ((80 : Int) - 2 < 2) by omega, hrb2, show (0 : Int) ≠ 3 by omega,
                 show aFxAddInt 4 0 = 4 by decide, show aFxShlInt 4 2 = 16 by decide,
                 show (2 : Int) + 2 = 4 by omega, show ¬ ((80 : Int) - 4 < 16) by omega,
                 hrb4, show ¬ ((4 : Int) > 4) by omega, show ¬ ((1 : Int) + 1 > 1024 - 0) by omega,
                 show aFxAddInt 1 1 = 2 by decide, show (4 : Int) + 16 = 20 by omega,
                 decide_true, Bool.true_and, show ¬ ((80 : Int) - 20 < 1) by omega,
                 hrb20, show (20 : Int) + 1 = 21 by omega, hab21,
                 show ¬ ((3 : Int) < 0) by omega, show ¬ ((2 : Int) > 10 - 3) by omega,
                 show aFxAddInt 3 2 = 5 by decide, show aFxShlInt 5 3 = 40 by decide,
                 ↓reduceDIte, ↓reduceIte]
      apply meta_write_eq_of_args <;> omega
    have hstep2 : brotli_checked_step_meta_block_typed w1Buf 0 10 80 0 1024 1 m1 =
        brotli_checked_meta_fail_typed m1 (-6) := by
      unfold brotli_checked_step_meta_block_typed; dsimp only [m1]
      simp only [meta_write_get1 m0 hm0, meta_write_get2 m0 hm0, meta_write_get3 m0 hm0,
                 meta_write_get5 m0 hm0, meta_write_get6 m0 hm0, meta_write_get9 m0 hm0,
                 show ¬ ((80 : Int) - 40 < 1) by omega, hrb40,
                 show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and, Bool.false_eq_true,
                 show (1 : Int) ≥ 1 by omega, ↓reduceDIte, ↓reduceIte]
    have hrc1 : brotli_checked_get_i64_typed m1 0 = 2 := meta_write_get0 m0 hm0 _ _ _ _ _ _ _ _ _ _
    have hrc2 : brotli_checked_get_i64_typed (brotli_checked_meta_fail_typed m1 (-6)) 0 ≠ 2 := by
      unfold brotli_checked_meta_fail_typed; rw [meta_write_get0 m1 hm1]; decide
    rw [meta_loop_step_cont w1Buf m0 0 10 80 0 1024 1 (1 + 1) _ (by omega) m1 hstep1 hrc1,
        meta_loop_step_stop w1Buf m1 0 10 80 0 1024 1 (1 + 1 - 1) _ (by omega) _ hstep2 hrc2]
    exact meta_fail_rc m1 (-6) hm1
  -- -7: metadata block rejected by BR_FLAG_FORBID_METADATA (flags = 1)
  · have hrb0 : brotli_checked_read_bits_typed w1Buf 0 1 = 0 := by
      rw [w1_read_bits 0 1 (by omega) (by omega)]; decide
    have hrb1 : brotli_checked_read_bits_typed w1Buf 1 1 = 0 := by
      rw [w1_read_bits 1 1 (by omega) (by omega)]; decide
    have hrb2 : brotli_checked_read_bits_typed w1Buf 2 2 = 0 := by
      rw [w1_read_bits 2 2 (by omega) (by omega)]; decide
    have hrb4 : brotli_checked_read_bits_typed w1Buf 4 16 = 1 := by
      rw [w1_read_bits 4 16 (by omega) (by omega)]; decide
    have hrb20 : brotli_checked_read_bits_typed w1Buf 20 1 = 1 := by
      rw [w1_read_bits 20 1 (by omega) (by omega)]; decide
    have hab21 : brotli_checked_align_zero_byte_typed w1Buf 21 = 3 := by
      unfold brotli_checked_align_zero_byte_typed; dsimp only
      rw [show aFxShrInt 21 3 = 2 by decide, show aFxAndInt 21 7 = 5 by decide,
          w1Buf_get 2 (by omega) (by omega)]; decide
    have hrb40 : brotli_checked_read_bits_typed w1Buf 40 1 = 0 := by
      rw [w1_read_bits 40 1 (by omega) (by omega)]; decide
    have hrb41 : brotli_checked_read_bits_typed w1Buf 41 2 = 3 := by
      rw [w1_read_bits 41 2 (by omega) (by omega)]; decide
    have hwb : brotli_checked_decode_wbits_val_typed w1Buf 0 80 = 16 := by
      unfold brotli_checked_decode_wbits_val_typed
      simp only [show ¬ ((80 : Int) - 0 < 1) by omega, hrb0, ↓reduceDIte]
    have hwbb : brotli_checked_decode_wbits_bits_typed w1Buf 0 = 1 := by
      unfold brotli_checked_decode_wbits_bits_typed; simp only [hrb0, ↓reduceDIte]
    have hfl1 : brotli_checked_brotli_flags_valid_p_typed 1 = true := by decide
    have hsp10 : brotli_checked_check_span_typed 10 0 10 = true := by decide
    have hf18 : brotli_checked_flag_set_p_typed 1 8 = false := by decide
    have ha010 : aFxAddInt 0 10 = 10 := by decide
    have hs03 : aFxShlInt 0 3 = 0 := by decide
    have hs103 : aFxShlInt 10 3 = 80 := by decide
    have hdis := (brotli_meta_loop_fuel_and_dispatch_wiring w1Buf dirtyMeta 0 10 1 24 1024 16 0 (by omega)).2.2.1
      ⟨hdm, hfl1, by omega, by omega, by omega, by omega, by rw [hw1l]; exact hsp10, by omega, by omega,
       by rw [ha010, hs03, hs103, hwb]; omega, by rw [ha010, hs03, hs103, hwb]; omega,
       by rw [hf18]; intro h; exact Bool.noConfusion h.1⟩
    rw [hdis]
    simp only [ha010, hs03, hs103, hwb, hwbb, show (0 : Int) + 1 = 1 by omega,
               show ¬ ((16 : Int) < 10 + 2) by omega, ↓reduceIte]
    let m0 := brotli_checked_meta_write_typed dirtyMeta 2 16 0 0 0 0 0 0 0 1
    have hm0 : 10 ≤ aI64VecLenTyped m0 := by rw [meta_write_len]; exact hdm
    let m1 := brotli_checked_meta_write_typed m0 2 16 1 1 0 0 2 0 0 40
    have hm1 : 10 ≤ aI64VecLenTyped m1 := by rw [meta_write_len]; exact hm0
    have hstep1 : brotli_checked_step_meta_block_typed w1Buf 0 10 80 1 1024 16 m0 = m1 := by
      unfold brotli_checked_step_meta_block_typed; dsimp only [m0]
      simp only [meta_write_get1 dirtyMeta hdm, meta_write_get2 dirtyMeta hdm,
                 meta_write_get3 dirtyMeta hdm, meta_write_get5 dirtyMeta hdm,
                 meta_write_get6 dirtyMeta hdm, meta_write_get9 dirtyMeta hdm,
                 show ¬ ((80 : Int) - 1 < 1) by omega, hrb1,
                 show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and, Bool.false_eq_true,
                 show ¬ ((0 : Int) ≥ 16) by omega, show (1 : Int) + 1 = 2 by omega,
                 show ¬ ((80 : Int) - 2 < 2) by omega, hrb2, show (0 : Int) ≠ 3 by omega,
                 show aFxAddInt 4 0 = 4 by decide, show aFxShlInt 4 2 = 16 by decide,
                 show (2 : Int) + 2 = 4 by omega, show ¬ ((80 : Int) - 4 < 16) by omega,
                 hrb4, show ¬ ((4 : Int) > 4) by omega, show ¬ ((1 : Int) + 1 > 1024 - 0) by omega,
                 show aFxAddInt 1 1 = 2 by decide, show (4 : Int) + 16 = 20 by omega,
                 decide_true, Bool.true_and, show ¬ ((80 : Int) - 20 < 1) by omega,
                 hrb20, show (20 : Int) + 1 = 21 by omega, hab21,
                 show ¬ ((3 : Int) < 0) by omega, show ¬ ((2 : Int) > 10 - 3) by omega,
                 show aFxAddInt 3 2 = 5 by decide, show aFxShlInt 5 3 = 40 by decide,
                 ↓reduceDIte, ↓reduceIte]
      apply meta_write_eq_of_args <;> omega
    have hstep2 : brotli_checked_step_meta_block_typed w1Buf 0 10 80 1 1024 16 m1 =
        brotli_checked_meta_fail_typed m1 (-7) := by
      have hf11 : brotli_checked_flag_set_p_typed 1 1 = true := by decide
      unfold brotli_checked_step_meta_block_typed; dsimp only [m1]
      simp only [meta_write_get1 m0 hm0, meta_write_get2 m0 hm0, meta_write_get3 m0 hm0,
                 meta_write_get5 m0 hm0, meta_write_get6 m0 hm0, meta_write_get9 m0 hm0,
                 show ¬ ((80 : Int) - 40 < 1) by omega, hrb40,
                 show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and, Bool.false_eq_true,
                 show ¬ ((1 : Int) ≥ 16) by omega, show (40 : Int) + 1 = 41 by omega,
                 show ¬ ((80 : Int) - 41 < 2) by omega, hrb41, hf11, ↓reduceDIte, ↓reduceIte]
    have hrc1 : brotli_checked_get_i64_typed m1 0 = 2 := meta_write_get0 m0 hm0 _ _ _ _ _ _ _ _ _ _
    have hrc2 : brotli_checked_get_i64_typed (brotli_checked_meta_fail_typed m1 (-7)) 0 ≠ 2 := by
      unfold brotli_checked_meta_fail_typed; rw [meta_write_get0 m1 hm1]; decide
    rw [meta_loop_step_cont w1Buf m0 0 10 80 1 1024 16 (10 + 2) _ (by omega) m1 hstep1 hrc1,
        meta_loop_step_stop w1Buf m1 0 10 80 1 1024 16 (10 + 2 - 1) _ (by omega) _ hstep2 hrc2]
    exact meta_fail_rc m1 (-7) hm1
  -- -8: compressed block rejected by BR_FLAG_FORBID_COMPRESSED (reuses witness 24!)
  · exact witness_valid_compressed_header_and_forbid_compressed.2.2.2.2.2.2.2.2.1
  -- -9: empty stream [0x06] rejected by BR_FLAG_REQUIRE_NONEMPTY (flags = 16)
  · have hlen : aU8VecLenTyped wEmptyBrotliBuf = 1 := sparseBuf_len 1 (errBuf1 6)
    have hb0 : brotli_checked_read_bits_typed wEmptyBrotliBuf 0 1 = 0 := by
      rw [wEmptyBrotliBuf, errBuf1_read_bits 1 6 0 1 (by omega) (by omega) (by omega) (by omega) (by omega)]; decide
    have hb1 : brotli_checked_read_bits_typed wEmptyBrotliBuf 1 1 = 1 := by
      rw [wEmptyBrotliBuf, errBuf1_read_bits 1 6 1 1 (by omega) (by omega) (by omega) (by omega) (by omega)]; decide
    have hb2 : brotli_checked_read_bits_typed wEmptyBrotliBuf 2 1 = 1 := by
      rw [wEmptyBrotliBuf, errBuf1_read_bits 1 6 2 1 (by omega) (by omega) (by omega) (by omega) (by omega)]; decide
    have hab3 : brotli_checked_align_zero_byte_typed wEmptyBrotliBuf 3 = 1 := by
      unfold brotli_checked_align_zero_byte_typed; dsimp only
      rw [show aFxShrInt 3 3 = 0 by decide, show aFxAndInt 3 7 = 3 by decide,
          wEmptyBrotliBuf, sparseBuf_get 1 (errBuf1 6) 0 (by omega) (by omega)
            (by decide) (by decide)]
      change (if _h : (3 : Int) = 0 then 0 else if _h : aFxShrInt 6 3 = 0 then 0 + 1 else -5) = 1
      decide
    have hwb : brotli_checked_decode_wbits_val_typed wEmptyBrotliBuf 0 8 = 16 := by
      unfold brotli_checked_decode_wbits_val_typed
      simp only [show ¬ ((8 : Int) - 0 < 1) by omega, hb0, ↓reduceDIte]
    have hwbb : brotli_checked_decode_wbits_bits_typed wEmptyBrotliBuf 0 = 1 := by
      unfold brotli_checked_decode_wbits_bits_typed; simp only [hb0, ↓reduceDIte]
    have hfl16 : brotli_checked_brotli_flags_valid_p_typed 16 = true := by decide
    have hsp1 : brotli_checked_check_span_typed 1 0 1 = true := by decide
    have hf168 : brotli_checked_flag_set_p_typed 16 8 = false := by decide
    have ha01 : aFxAddInt 0 1 = 1 := by decide
    have hs03 : aFxShlInt 0 3 = 0 := by decide
    have hs13 : aFxShlInt 1 3 = 8 := by decide
    have hdis := (brotli_meta_loop_fuel_and_dispatch_wiring wEmptyBrotliBuf dirtyMeta 0 1 16 24 1024 16 0 (by omega)).2.2.1
      ⟨hdm, hfl16, by omega, by omega, by omega, by omega, by rw [hlen]; exact hsp1, by omega, by omega,
       by rw [ha01, hs03, hs13, hwb]; omega, by rw [ha01, hs03, hs13, hwb]; omega,
       by rw [hf168]; intro h; exact Bool.noConfusion h.1⟩
    rw [hdis]
    simp only [ha01, hs03, hs13, hwb, hwbb, show (0 : Int) + 1 = 1 by omega,
               show ¬ ((16 : Int) < 1 + 2) by omega, ↓reduceIte]
    let m0 := brotli_checked_meta_write_typed dirtyMeta 2 16 0 0 0 0 0 0 0 1
    have hm0 : 10 ≤ aI64VecLenTyped m0 := by rw [meta_write_len]; exact hdm
    have hstep : brotli_checked_step_meta_block_typed wEmptyBrotliBuf 0 1 8 16 1024 16 m0 =
        brotli_checked_meta_fail_typed m0 (-9) := by
      have hf1616 : brotli_checked_flag_set_p_typed 16 16 = true := by decide
      unfold brotli_checked_step_meta_block_typed; dsimp only [m0]
      simp only [meta_write_get1 dirtyMeta hdm, meta_write_get2 dirtyMeta hdm,
                 meta_write_get3 dirtyMeta hdm, meta_write_get5 dirtyMeta hdm,
                 meta_write_get6 dirtyMeta hdm, meta_write_get9 dirtyMeta hdm,
                 show ¬ ((8 : Int) - 1 < 1) by omega, hb1,
                 show (1 : Int) + 1 = 2 by omega, show ¬ ((8 : Int) - 2 < 1) by omega,
                 decide_true, decide_false, Bool.and_false, Bool.false_eq_true,
                 hb2, Bool.and_self, show (2 : Int) + 1 = 3 by omega, hab3,
                 show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte, ↓reduceIte]
      unfold brotli_checked_finish_framed_typed
      simp only [show ¬ ((1 : Int) - 1 > 0) by omega, hf1616,
                 Bool.false_eq_true, ↓reduceDIte]
    have hrc : brotli_checked_get_i64_typed (brotli_checked_meta_fail_typed m0 (-9)) 0 ≠ 2 := by
      unfold brotli_checked_meta_fail_typed; rw [meta_write_get0 m0 hm0]; decide
    rw [meta_loop_step_stop wEmptyBrotliBuf m0 0 1 8 16 1024 16 (1 + 2) _ (by omega) _ hstep hrc]
    exact meta_fail_rc m0 (-9) hm0
  -- -10: trailing byte [0x06, 0x00] rejected by BR_FLAG_FORBID_TRAILING (flags = 4)
  · have hlen : aU8VecLenTyped wTrailBuf = 2 := sparseBuf_len 2 (errBuf1 6)
    have hb0 : brotli_checked_read_bits_typed wTrailBuf 0 1 = 0 := by
      rw [wTrailBuf, errBuf1_read_bits 2 6 0 1 (by omega) (by omega) (by omega) (by omega) (by omega)]; decide
    have hb1 : brotli_checked_read_bits_typed wTrailBuf 1 1 = 1 := by
      rw [wTrailBuf, errBuf1_read_bits 2 6 1 1 (by omega) (by omega) (by omega) (by omega) (by omega)]; decide
    have hb2 : brotli_checked_read_bits_typed wTrailBuf 2 1 = 1 := by
      rw [wTrailBuf, errBuf1_read_bits 2 6 2 1 (by omega) (by omega) (by omega) (by omega) (by omega)]; decide
    have hab3 : brotli_checked_align_zero_byte_typed wTrailBuf 3 = 1 := by
      unfold brotli_checked_align_zero_byte_typed; dsimp only
      rw [show aFxShrInt 3 3 = 0 by decide, show aFxAndInt 3 7 = 3 by decide,
          wTrailBuf, sparseBuf_get 2 (errBuf1 6) 0 (by omega) (by omega)
            (by decide) (by decide)]
      change (if _h : (3 : Int) = 0 then 0 else if _h : aFxShrInt 6 3 = 0 then 0 + 1 else -5) = 1
      decide
    have hwb : brotli_checked_decode_wbits_val_typed wTrailBuf 0 16 = 16 := by
      unfold brotli_checked_decode_wbits_val_typed
      simp only [show ¬ ((16 : Int) - 0 < 1) by omega, hb0, ↓reduceDIte]
    have hwbb : brotli_checked_decode_wbits_bits_typed wTrailBuf 0 = 1 := by
      unfold brotli_checked_decode_wbits_bits_typed; simp only [hb0, ↓reduceDIte]
    have hfl4 : brotli_checked_brotli_flags_valid_p_typed 4 = true := by decide
    have hsp2 : brotli_checked_check_span_typed 2 0 2 = true := by decide
    have hf48 : brotli_checked_flag_set_p_typed 4 8 = false := by decide
    have ha02 : aFxAddInt 0 2 = 2 := by decide
    have hs03 : aFxShlInt 0 3 = 0 := by decide
    have hs23 : aFxShlInt 2 3 = 16 := by decide
    have hdis := (brotli_meta_loop_fuel_and_dispatch_wiring wTrailBuf dirtyMeta 0 2 4 24 1024 16 0 (by omega)).2.2.1
      ⟨hdm, hfl4, by omega, by omega, by omega, by omega, by rw [hlen]; exact hsp2, by omega, by omega,
       by rw [ha02, hs03, hs23, hwb]; omega, by rw [ha02, hs03, hs23, hwb]; omega,
       by rw [hf48]; intro h; exact Bool.noConfusion h.1⟩
    rw [hdis]
    simp only [ha02, hs03, hs23, hwb, hwbb, show (0 : Int) + 1 = 1 by omega,
               show ¬ ((16 : Int) < 2 + 2) by omega, ↓reduceIte]
    let m0 := brotli_checked_meta_write_typed dirtyMeta 2 16 0 0 0 0 0 0 0 1
    have hm0 : 10 ≤ aI64VecLenTyped m0 := by rw [meta_write_len]; exact hdm
    have hstep : brotli_checked_step_meta_block_typed wTrailBuf 0 2 16 4 1024 16 m0 =
        brotli_checked_meta_fail_typed m0 (-10) := by
      have hf44 : brotli_checked_flag_set_p_typed 4 4 = true := by decide
      unfold brotli_checked_step_meta_block_typed; dsimp only [m0]
      simp only [meta_write_get1 dirtyMeta hdm, meta_write_get2 dirtyMeta hdm,
                 meta_write_get3 dirtyMeta hdm, meta_write_get5 dirtyMeta hdm,
                 meta_write_get6 dirtyMeta hdm, meta_write_get9 dirtyMeta hdm,
                 show ¬ ((16 : Int) - 1 < 1) by omega, hb1,
                 show (1 : Int) + 1 = 2 by omega, show ¬ ((16 : Int) - 2 < 1) by omega,
                 decide_true, decide_false, Bool.and_false, Bool.false_eq_true,
                 hb2, Bool.and_self, show (2 : Int) + 1 = 3 by omega, hab3,
                 show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte, ↓reduceIte]
      unfold brotli_checked_finish_framed_typed
      simp only [show (2 : Int) - 1 > 0 by omega, hf44, ↓reduceDIte]
    have hrc : brotli_checked_get_i64_typed (brotli_checked_meta_fail_typed m0 (-10)) 0 ≠ 2 := by
      unfold brotli_checked_meta_fail_typed; rw [meta_write_get0 m0 hm0]; decide
    rw [meta_loop_step_stop wTrailBuf m0 0 2 16 4 1024 16 (2 + 2) _ (by omega) _ hstep hrc]
    exact meta_fail_rc m0 (-10) hm0
  -- -11: decompression bomb cap max_uncomp = 1 on 2-byte uncompressed w1Buf
  · have hrb0 : brotli_checked_read_bits_typed w1Buf 0 1 = 0 := by
      rw [w1_read_bits 0 1 (by omega) (by omega)]; decide
    have hrb1 : brotli_checked_read_bits_typed w1Buf 1 1 = 0 := by
      rw [w1_read_bits 1 1 (by omega) (by omega)]; decide
    have hrb2 : brotli_checked_read_bits_typed w1Buf 2 2 = 0 := by
      rw [w1_read_bits 2 2 (by omega) (by omega)]; decide
    have hrb4 : brotli_checked_read_bits_typed w1Buf 4 16 = 1 := by
      rw [w1_read_bits 4 16 (by omega) (by omega)]; decide
    have hwb : brotli_checked_decode_wbits_val_typed w1Buf 0 80 = 16 := by
      unfold brotli_checked_decode_wbits_val_typed
      simp only [show ¬ ((80 : Int) - 0 < 1) by omega, hrb0, ↓reduceDIte]
    have hwbb : brotli_checked_decode_wbits_bits_typed w1Buf 0 = 1 := by
      unfold brotli_checked_decode_wbits_bits_typed; simp only [hrb0, ↓reduceDIte]
    have hfl0 : brotli_checked_brotli_flags_valid_p_typed 0 = true := by decide
    have hsp10 : brotli_checked_check_span_typed 10 0 10 = true := by decide
    have hf08 : brotli_checked_flag_set_p_typed 0 8 = false := by decide
    have ha010 : aFxAddInt 0 10 = 10 := by decide
    have hs03 : aFxShlInt 0 3 = 0 := by decide
    have hs103 : aFxShlInt 10 3 = 80 := by decide
    have hdis := (brotli_meta_loop_fuel_and_dispatch_wiring w1Buf dirtyMeta 0 10 0 24 1 16 0 (by omega)).2.2.1
      ⟨hdm, hfl0, by omega, by omega, by omega, by omega, by rw [hw1l]; exact hsp10, by omega, by omega,
       by rw [ha010, hs03, hs103, hwb]; omega, by rw [ha010, hs03, hs103, hwb]; omega,
       by rw [hf08]; intro h; exact Bool.noConfusion h.1⟩
    rw [hdis]
    simp only [ha010, hs03, hs103, hwb, hwbb, show (0 : Int) + 1 = 1 by omega,
               show ¬ ((16 : Int) < 10 + 2) by omega, ↓reduceIte]
    let m0 := brotli_checked_meta_write_typed dirtyMeta 2 16 0 0 0 0 0 0 0 1
    have hm0 : 10 ≤ aI64VecLenTyped m0 := by rw [meta_write_len]; exact hdm
    have hstep : brotli_checked_step_meta_block_typed w1Buf 0 10 80 0 1 16 m0 =
        brotli_checked_meta_fail_typed m0 (-11) := by
      unfold brotli_checked_step_meta_block_typed; dsimp only [m0]
      simp only [meta_write_get1 dirtyMeta hdm, meta_write_get2 dirtyMeta hdm,
                 meta_write_get3 dirtyMeta hdm, meta_write_get5 dirtyMeta hdm,
                 meta_write_get6 dirtyMeta hdm, meta_write_get9 dirtyMeta hdm,
                 show ¬ ((80 : Int) - 1 < 1) by omega, hrb1,
                 show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and, Bool.false_eq_true,
                 show ¬ ((0 : Int) ≥ 16) by omega, show (1 : Int) + 1 = 2 by omega,
                 show ¬ ((80 : Int) - 2 < 2) by omega, hrb2, show (0 : Int) ≠ 3 by omega,
                 show aFxAddInt 4 0 = 4 by decide, show aFxShlInt 4 2 = 16 by decide,
                 show (2 : Int) + 2 = 4 by omega, show ¬ ((80 : Int) - 4 < 16) by omega,
                 hrb4, show ¬ ((4 : Int) > 4) by omega, show (2 : Int) > 1 - 0 by omega,
                 ↓reduceDIte, ↓reduceIte]
    have hrc : brotli_checked_get_i64_typed (brotli_checked_meta_fail_typed m0 (-11)) 0 ≠ 2 := by
      unfold brotli_checked_meta_fail_typed; rw [meta_write_get0 m0 hm0]; decide
    rw [meta_loop_step_stop w1Buf m0 0 10 80 0 1 16 (10 + 2) _ (by omega) _ hstep hrc]
    exact meta_fail_rc m0 (-11) hm0
  -- -12: encoder preflight rejects dst too small & leaves dst untouched
  · rw [hw1l, show aU8VecLenTyped wSmallDst = 3 from sparseBuf_len 3 (fun _ => 170)]; decide
  · apply (brotli_encode_uncompressed_check_and_untouched_on_err wSmallDst w1Buf 0 0 4).2.1
    rw [hw1l, show aU8VecLenTyped wSmallDst = 3 from sparseBuf_len 3 (fun _ => 170)]; decide

private def w4SrcBytes (k : Nat) : Int :=
  match k with
  | 0 => 17 | 1 => 34 | 2 => 51
  | 3 => 65 | 4 => 66 | 5 => 67 | 6 => 68  -- "ABCD" at src_off = 3, src_len = 4
  | 7 => 85
  | _ => 0

private noncomputable def w4Src : List Int := sparseBuf 8 w4SrcBytes
private noncomputable def w4Dst : List Int := sparseBuf 16 (fun _ => 170) -- 0xAA canaries

/-- 26. Concrete end-to-end witness: canonical `brotli-encode-uncompressed-into` at non-zero
    `src_off = 3` and non-zero `wp = 5` with `0xAA` prefix/suffix canaries, verifying untouched
    canaries and roundtripping through `brotli-validate-into` under strict flags (`31`, all 5
    policy flags enabled!) returning `rc = 0` with exact metadata. -/
theorem witness_encode_nonzero_off_wp_canaries_roundtrip :
    let enc := brotli_checked_brotli_encode_uncompressed_into_typed w4Dst 5 w4Src 3 4
    let res := brotli_checked_brotli_validate_into_typed enc 5 8 31 24 1024 16 dirtyMeta
    aU8VecLenTyped enc = 16 ∧
    (∀ j : Int, 0 ≤ j → (j < 5 ∨ 13 ≤ j) → j < 16 → aU8VecRefTyped enc j = 170) ∧
    brotli_checked_brotli_meta_rc_typed res = 0 ∧
    aI64VecRefTyped res 1 = 16 ∧
    aI64VecRefTyped res 2 = 1 ∧
    aI64VecRefTyped res 3 = 1 ∧
    aI64VecRefTyped res 4 = 0 ∧
    aI64VecRefTyped res 5 = 0 ∧
    aI64VecRefTyped res 6 = 4 ∧
    aI64VecRefTyped res 7 = 0 ∧
    aI64VecRefTyped res 8 = 0 ∧
    aI64VecRefTyped res 9 = 8 := by
  have hsl : aU8VecLenTyped w4Src = 8 := sparseBuf_len 8 w4SrcBytes
  have hdl : aU8VecLenTyped w4Dst = 16 := sparseBuf_len 16 (fun _ => 170)
  have hdm : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  let enc := brotli_checked_brotli_encode_uncompressed_into_typed w4Dst 5 w4Src 3 4
  have hu := (brotli_encode_uncompressed_into_universal_canary_and_payload w4Dst w4Src 5 3 4 0 0).2.1
    ⟨by omega, by omega, by omega, by rw [hsl]; omega, by omega, by rw [hdl]; omega⟩
  have helen : aU8VecLenTyped enc = 16 := by rw [hu.1, hdl]
  have hcan : ∀ j : Int, 0 ≤ j → (j < 5 ∨ 13 ≤ j) → j < 16 → aU8VecRefTyped enc j = 170 := by
    intro j hj0 hout hj1
    have hj := (brotli_encode_uncompressed_into_universal_canary_and_payload w4Dst w4Src 5 3 4 j 0).2.1
      ⟨by omega, by omega, by omega, by rw [hsl]; omega, by omega, by rw [hdl]; omega⟩
    rw [hj.2.1 hj0 (by omega)]
    have hg := sparseBuf_get 16 (fun _ => 170) j hj0 (by omega) (by omega) (by omega)
    rw [← get_u8_in_bounds w4Dst j hj0 (by rw [hdl]; omega)]
    exact hg
  have he5 : brotli_checked_get_u8_typed enc 5 = 48 := by
    rw [get_u8_in_bounds enc 5 (by omega) (by rw [helen]; omega), hu.2.2.1]; decide
  have he6 : brotli_checked_get_u8_typed enc 6 = 0 := by
    rw [get_u8_in_bounds enc 6 (by omega) (by rw [helen]; omega),
        show (6 : Int) = 5 + 1 by omega, hu.2.2.2.1]; decide
  have he7 : brotli_checked_get_u8_typed enc 7 = 16 := by
    rw [get_u8_in_bounds enc 7 (by omega) (by rw [helen]; omega),
        show (7 : Int) = 5 + 2 by omega, hu.2.2.2.2.1]; decide
  have he8 : brotli_checked_get_u8_typed enc 8 = 65 := by
    have h0 := (brotli_encode_uncompressed_into_universal_canary_and_payload w4Dst w4Src 5 3 4 0 0).2.1
      ⟨by omega, by omega, by omega, by rw [hsl]; omega, by omega, by rw [hdl]; omega⟩
    rw [get_u8_in_bounds enc 8 (by omega) (by rw [helen]; omega),
        show (8 : Int) = 5 + 3 + 0 by omega, h0.2.2.2.2.2.1 (by omega) (by omega),
        show (3 : Int) + 0 = 3 by omega,
        ← get_u8_in_bounds w4Src 3 (by omega) (by rw [hsl]; omega)]
    exact sparseBuf_get 8 w4SrcBytes 3 (by omega) (by omega) (by decide) (by decide)
  have he12 : brotli_checked_get_u8_typed enc 12 = 3 := by
    rw [get_u8_in_bounds enc 12 (by omega) (by rw [helen]; omega),
        show (12 : Int) = 5 + 3 + 4 by omega, hu.2.2.2.2.2.2]
  have he13 : brotli_checked_get_u8_typed enc 13 = 170 := by
    rw [get_u8_in_bounds enc 13 (by omega) (by rw [helen]; omega)]
    exact hcan 13 (by omega) (Or.inr (by omega)) (by omega)
  have he14 : brotli_checked_get_u8_typed enc 14 = 170 := by
    rw [get_u8_in_bounds enc 14 (by omega) (by rw [helen]; omega)]
    exact hcan 14 (by omega) (Or.inr (by omega)) (by omega)
  have he15 : brotli_checked_get_u8_typed enc 15 = 170 := by
    rw [get_u8_in_bounds enc 15 (by omega) (by rw [helen]; omega)]
    exact hcan 15 (by omega) (Or.inr (by omega)) (by omega)
  have hrb40 : brotli_checked_read_bits_typed enc 40 1 = 0 := by
    unfold brotli_checked_read_bits_typed
    simp only [show aFxShrInt 40 3 = 5 by decide, show aFxAndInt 40 7 = 0 by decide,
               show (5 : Int) + 1 = 6 by omega, show (5 : Int) + 2 = 7 by omega,
               show (5 : Int) + 3 = 8 by omega, he5, he6, he7, he8]; decide
  have hrb41 : brotli_checked_read_bits_typed enc 41 1 = 0 := by
    unfold brotli_checked_read_bits_typed
    simp only [show aFxShrInt 41 3 = 5 by decide, show aFxAndInt 41 7 = 1 by decide,
               show (5 : Int) + 1 = 6 by omega, show (5 : Int) + 2 = 7 by omega,
               show (5 : Int) + 3 = 8 by omega, he5, he6, he7, he8]; decide
  have hrb42 : brotli_checked_read_bits_typed enc 42 2 = 0 := by
    unfold brotli_checked_read_bits_typed
    simp only [show aFxShrInt 42 3 = 5 by decide, show aFxAndInt 42 7 = 2 by decide,
               show (5 : Int) + 1 = 6 by omega, show (5 : Int) + 2 = 7 by omega,
               show (5 : Int) + 3 = 8 by omega, he5, he6, he7, he8]; decide
  have hrb44 : brotli_checked_read_bits_typed enc 44 16 = 3 := by
    unfold brotli_checked_read_bits_typed
    simp only [show aFxShrInt 44 3 = 5 by decide, show aFxAndInt 44 7 = 4 by decide,
               show (5 : Int) + 1 = 6 by omega, show (5 : Int) + 2 = 7 by omega,
               show (5 : Int) + 3 = 8 by omega, he5, he6, he7, he8]; decide
  have hrb60 : brotli_checked_read_bits_typed enc 60 1 = 1 := by
    unfold brotli_checked_read_bits_typed
    have he9 : brotli_checked_get_u8_typed enc 9 = 66 := by
      have h1 := (brotli_encode_uncompressed_into_universal_canary_and_payload w4Dst w4Src 5 3 4 0 1).2.1
        ⟨by omega, by omega, by omega, by rw [hsl]; omega, by omega, by rw [hdl]; omega⟩
      rw [get_u8_in_bounds enc 9 (by omega) (by rw [helen]; omega),
          show (9 : Int) = 5 + 3 + 1 by omega, h1.2.2.2.2.2.1 (by omega) (by omega),
          show (3 : Int) + 1 = 4 by omega,
          ← get_u8_in_bounds w4Src 4 (by omega) (by rw [hsl]; omega)]
      exact sparseBuf_get 8 w4SrcBytes 4 (by omega) (by omega) (by decide) (by decide)
    have he10 : brotli_checked_get_u8_typed enc 10 = 67 := by
      have h2 := (brotli_encode_uncompressed_into_universal_canary_and_payload w4Dst w4Src 5 3 4 0 2).2.1
        ⟨by omega, by omega, by omega, by rw [hsl]; omega, by omega, by rw [hdl]; omega⟩
      rw [get_u8_in_bounds enc 10 (by omega) (by rw [helen]; omega),
          show (10 : Int) = 5 + 3 + 2 by omega, h2.2.2.2.2.2.1 (by omega) (by omega),
          show (3 : Int) + 2 = 5 by omega,
          ← get_u8_in_bounds w4Src 5 (by omega) (by rw [hsl]; omega)]
      exact sparseBuf_get 8 w4SrcBytes 5 (by omega) (by omega) (by decide) (by decide)
    simp only [show aFxShrInt 60 3 = 7 by decide, show aFxAndInt 60 7 = 4 by decide,
               show (7 : Int) + 1 = 8 by omega, show (7 : Int) + 2 = 9 by omega,
               show (7 : Int) + 3 = 10 by omega, he7, he8, he9, he10]; decide
  have hab61 : brotli_checked_align_zero_byte_typed enc 61 = 8 := by
    unfold brotli_checked_align_zero_byte_typed; dsimp only
    rw [show aFxShrInt 61 3 = 7 by decide, show aFxAndInt 61 7 = 5 by decide, he7]; decide
  have hrb96 : brotli_checked_read_bits_typed enc 96 1 = 1 := by
    unfold brotli_checked_read_bits_typed
    simp only [show aFxShrInt 96 3 = 12 by decide, show aFxAndInt 96 7 = 0 by decide,
               show (12 : Int) + 1 = 13 by omega, show (12 : Int) + 2 = 14 by omega,
               show (12 : Int) + 3 = 15 by omega, he12, he13, he14, he15]; decide
  have hrb97 : brotli_checked_read_bits_typed enc 97 1 = 1 := by
    unfold brotli_checked_read_bits_typed
    simp only [show aFxShrInt 97 3 = 12 by decide, show aFxAndInt 97 7 = 1 by decide,
               show (12 : Int) + 1 = 13 by omega, show (12 : Int) + 2 = 14 by omega,
               show (12 : Int) + 3 = 15 by omega, he12, he13, he14, he15]; decide
  have hab98 : brotli_checked_align_zero_byte_typed enc 98 = 13 := by
    unfold brotli_checked_align_zero_byte_typed; dsimp only
    rw [show aFxShrInt 98 3 = 12 by decide, show aFxAndInt 98 7 = 2 by decide, he12]; decide
  have hwb : brotli_checked_decode_wbits_val_typed enc 40 104 = 16 := by
    unfold brotli_checked_decode_wbits_val_typed
    simp only [show ¬ ((104 : Int) - 40 < 1) by omega, hrb40, ↓reduceDIte]
  have hwbb : brotli_checked_decode_wbits_bits_typed enc 40 = 1 := by
    unfold brotli_checked_decode_wbits_bits_typed; simp only [hrb40, ↓reduceDIte]
  let m0 := brotli_checked_meta_write_typed dirtyMeta 2 16 0 0 0 0 0 0 0 41
  have hm0 : 10 ≤ aI64VecLenTyped m0 := by rw [meta_write_len]; exact hdm
  let m1 := brotli_checked_meta_write_typed m0 2 16 1 1 0 0 4 0 0 96
  have hm1 : 10 ≤ aI64VecLenTyped m1 := by rw [meta_write_len]; exact hm0
  have hrt : brotli_checked_brotli_validate_into_typed enc 5 8 31 24 1024 16 dirtyMeta =
      brotli_checked_meta_write_typed m1 0 16 1 1 0 0 4 0 0 8 := by
    have hfl31 : brotli_checked_brotli_flags_valid_p_typed 31 = true := by decide
    have hsp16 : brotli_checked_check_span_typed 16 5 8 = true := by decide
    have hf318 : brotli_checked_flag_set_p_typed 31 8 = true := by decide
    have ha58 : aFxAddInt 5 8 = 13 := by decide
    have hs53 : aFxShlInt 5 3 = 40 := by decide
    have hs133 : aFxShlInt 13 3 = 104 := by decide
    unfold brotli_checked_brotli_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped dirtyMeta < 10) by omega, helen, hfl31,
               Bool.not_true, show ¬ ((24 : Int) < 10) by omega, show ¬ ((24 : Int) > 24) by omega,
               show ¬ ((1024 : Int) < 0) by omega, show ¬ ((16 : Int) ≤ 0) by omega,
               hsp16, show ¬ ((5 : Int) + 8 > 144115188075855871) by omega,
               decide_false, Bool.false_eq_true, show (8 : Int) ≠ 0 by omega,
               ha58, hs53, hs133, hwb, show ¬ ((16 : Int) < 0) by omega,
               show ¬ ((16 : Int) > 24) by omega, hf318,
               show ¬ ((16 : Int) > 16) by omega, Bool.and_false, hwbb,
               show (40 : Int) + 1 = 41 by omega,
               show ¬ ((16 : Int) < 8 + 2) by omega, ↓reduceDIte]
    have hstep1 : brotli_checked_step_meta_block_typed enc 5 13 104 31 1024 16 m0 = m1 := by
      unfold brotli_checked_step_meta_block_typed; dsimp only [m0]
      simp only [meta_write_get1 dirtyMeta hdm, meta_write_get2 dirtyMeta hdm,
                 meta_write_get3 dirtyMeta hdm, meta_write_get5 dirtyMeta hdm,
                 meta_write_get6 dirtyMeta hdm, meta_write_get9 dirtyMeta hdm,
                 show ¬ ((104 : Int) - 41 < 1) by omega, hrb41,
                 show (0 : Int) ≠ 1 by omega, decide_false, Bool.false_and, Bool.false_eq_true,
                 show ¬ ((0 : Int) ≥ 16) by omega, show (41 : Int) + 1 = 42 by omega,
                 show ¬ ((104 : Int) - 42 < 2) by omega, hrb42, show (0 : Int) ≠ 3 by omega,
                 show aFxAddInt 4 0 = 4 by decide, show aFxShlInt 4 2 = 16 by decide,
                 show (42 : Int) + 2 = 44 by omega, show ¬ ((104 : Int) - 44 < 16) by omega,
                 hrb44, show ¬ ((4 : Int) > 4) by omega, show ¬ ((3 : Int) + 1 > 1024 - 0) by omega,
                 show aFxAddInt 3 1 = 4 by decide, show (44 : Int) + 16 = 60 by omega,
                 decide_true, Bool.true_and, show ¬ ((104 : Int) - 60 < 1) by omega,
                 hrb60, show (60 : Int) + 1 = 61 by omega, hab61,
                 show ¬ ((8 : Int) < 0) by omega, show ¬ ((4 : Int) > 13 - 8) by omega,
                 show aFxAddInt 8 4 = 12 by decide, show aFxShlInt 12 3 = 96 by decide,
                 ↓reduceDIte, ↓reduceIte]
      apply meta_write_eq_of_args <;> omega
    have hstep2 : brotli_checked_step_meta_block_typed enc 5 13 104 31 1024 16 m1 =
        brotli_checked_meta_write_typed m1 0 16 1 1 0 0 4 0 0 8 := by
      unfold brotli_checked_step_meta_block_typed; dsimp only [m1]
      simp only [meta_write_get1 m0 hm0, meta_write_get2 m0 hm0, meta_write_get3 m0 hm0,
                 meta_write_get5 m0 hm0, meta_write_get6 m0 hm0, meta_write_get9 m0 hm0,
                 show ¬ ((104 : Int) - 96 < 1) by omega, hrb96,
                 show (96 : Int) + 1 = 97 by omega, show ¬ ((104 : Int) - 97 < 1) by omega,
                 decide_true, decide_false, Bool.and_false, Bool.false_eq_true,
                 hrb97, Bool.and_self, show (97 : Int) + 1 = 98 by omega, hab98,
                 show ¬ ((13 : Int) < 0) by omega, ↓reduceDIte, ↓reduceIte]
      unfold brotli_checked_finish_framed_typed
      simp only [show ¬ ((13 : Int) - 13 > 0) by omega, show (4 : Int) ≠ 0 by omega,
                 Bool.false_eq_true, ↓reduceDIte]
      apply meta_write_eq_of_args <;> omega
    have hrc1 : brotli_checked_get_i64_typed m1 0 = 2 := meta_write_get0 m0 hm0 _ _ _ _ _ _ _ _ _ _
    have hrc2 : brotli_checked_get_i64_typed
        (brotli_checked_meta_write_typed m1 0 16 1 1 0 0 4 0 0 8) 0 ≠ 2 := by
      rw [meta_write_get0 m1 hm1]; decide
    rw [meta_loop_step_cont enc m0 5 13 104 31 1024 16 (8 + 2) _ (by omega) m1 hstep1 hrc1,
        meta_loop_step_stop enc m1 5 13 104 31 1024 16 (8 + 2 - 1) _ (by omega) _ hstep2 hrc2]
  dsimp only
  rw [hrt, meta_rc_in_bounds _ (by rw [meta_write_len]; exact hm1)]
  refine ⟨helen, hcan, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  all_goals
    rw [meta_write_ref m1 hm1 _ _ _ _ _ _ _ _ _ _ _ (by omega) (by omega)]
    rfl

/-! ## Section 4: Axiom Audit (1:1 for All 27 Public Theorems) -/

#print axioms brotli_flag_constants_and_valid_iff
#print axioms brotli_check_span_and_bounds_safety
#print axioms brotli_clear_short_meta_and_meta_fail
#print axioms brotli_validate_into_bad_args_and_empty
#print axioms brotli_valid_p_iff_validate_zero
#print axioms brotli_wbits_decode_exact_table
#print axioms brotli_validate_into_wbits_policy_reject
#print axioms brotli_align_zero_byte_exact
#print axioms brotli_varu8_decode_exact
#print axioms brotli_validate_comp_hdr_sound
#print axioms brotli_parse_metadata_end_canonical_and_pad
#print axioms brotli_finish_framed_policy_exact
#print axioms brotli_step_meta_block_islastempty_and_max_blocks
#print axioms brotli_step_meta_block_metadata_policy
#print axioms brotli_step_meta_block_mlen_canonical_and_bomb_cap
#print axioms brotli_step_meta_block_uncomp_and_comp_policy
#print axioms brotli_uncompressed_continuation_all_widths
#print axioms brotli_step_meta_block_islast_and_mnibbles_comp_policy
#print axioms brotli_meta_loop_fuel_and_dispatch_wiring
#print axioms brotli_encode_uncompressed_size_and_fixnum_cap
#print axioms brotli_encode_uncompressed_check_and_untouched_on_err
#print axioms brotli_copy_u8_loop_exact_and_frame_preservation
#print axioms brotli_write_hdr_exact_bytes_and_canaries
#print axioms brotli_next_chunk_step
#print axioms brotli_encode_uncompressed_into_universal_canary_and_payload
#print axioms witness_valid_multi_block_uncomp_metadata_empty
#print axioms witness_valid_compressed_header_and_forbid_compressed
#print axioms witness_all_error_codes_end_to_end
#print axioms witness_encode_nonzero_off_wp_canaries_roundtrip

end BrotliCheckedProof
