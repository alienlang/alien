-- @alien-proof: extracted
/-
  XzCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero custom axioms,
  pure typed extraction) formal proofs for `lib/xz_checked.aln` (XZ v1.0.4 Stream
  Header/Footer, Exact IEEE CRC-32, Block/LZMA2 Filter Chain, Index & Stream Padding
  Anti-CVE Checked Codec + Canonical Uncompressed-LZMA2 Single-Block Encoder),
  extracted mechanically into `XzCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import XzCheckedExtracted

namespace XzCheckedProof
open AlienPrelude XzCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Private Vector, Metadata & Bitwise Helpers (Pure Typed Extraction) -/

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
    aI64VecLenTyped (xz_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold xz_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (xz_checked_put_i64_typed mt i v) i = v := by
  unfold xz_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (xz_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold xz_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem clear_short_meta_len (mt : List Int) (i rem : Int) (hrem : rem ≥ 0) :
    aI64VecLenTyped (xz_checked_clear_short_meta_typed mt i rem hrem) = aI64VecLenTyped mt := by
  fun_induction xz_checked_clear_short_meta_typed mt i rem hrem
  · rfl
  · rfl
  · rename_i ih
    rw [ih, put_i64_len]

private theorem clear_short_meta_ref_lt (mt : List Int) (i rem : Int) (hrem : rem ≥ 0) (j : Int)
    (hj0 : 0 ≤ j) (hjlt : j < i) :
    aI64VecRefTyped (xz_checked_clear_short_meta_typed mt i rem hrem) j = aI64VecRefTyped mt j := by
  fun_induction xz_checked_clear_short_meta_typed mt i rem hrem
  · rfl
  · rfl
  · rename_i m1 i1 r1 hr1 hnotle hnotge ih
    rw [ih (by omega), put_i64_ref_ne _ _ _ _ hj0 (by omega)]

private theorem clear_short_meta_ref_range (mt : List Int) (i rem : Int) (hrem : rem ≥ 0) :
    ∀ (j : Int), 0 ≤ i → i ≤ j → j < i + rem → j < aI64VecLenTyped mt →
    aI64VecRefTyped (xz_checked_clear_short_meta_typed mt i rem hrem) j = -1 := by
  fun_induction xz_checked_clear_short_meta_typed mt i rem hrem
  · intro j _ _ _ _; omega
  · intro j _ _ _ _; omega
  · rename_i mt1 i1 r1 hr1 hnotle hnotge ih
    intro j hi0 hji hjrem hjlen
    by_cases hjeq : j = i1
    · rw [hjeq, clear_short_meta_ref_lt _ _ _ _ i1 hi0 (by omega)]
      exact put_i64_ref_same mt1 i1 (-1) hi0 (by omega)
    · exact ih j (by omega) (by omega) (by omega) (by rw [put_i64_len]; omega)

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (xz_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold xz_checked_meta_write_typed; dsimp only; split
  · exact clear_short_meta_len mt 0 _ _
  · repeat rw [put_i64_len]

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (xz_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold xz_checked_meta_write_typed; dsimp only
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_write_rc (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    xz_checked_xz_meta_rc_typed
      (xz_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 := by
  have hlen := meta_write_len mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9
  unfold xz_checked_xz_meta_rc_typed xz_checked_get_i64_typed
  rw [hlen]
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
  exact meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)

private theorem meta_fail_len (mt : List Int) (e : Int) :
    aI64VecLenTyped (xz_checked_meta_fail_typed mt e) = aI64VecLenTyped mt :=
  meta_write_len mt e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)

private theorem meta_fail_rc (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    xz_checked_xz_meta_rc_typed (xz_checked_meta_fail_typed mt e) = e :=
  meta_write_rc mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)

private theorem meta_fail_ref_tail (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (i : Int) (hi1 : 1 ≤ i) (hi9 : i < 10) :
    aI64VecRefTyped (xz_checked_meta_fail_typed mt e) i = -1 := by
  unfold xz_checked_meta_fail_typed
  rw [meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) i (by omega) hi9]
  repeat (split <;> try omega) <;> rfl

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem put_u8_len (xs : List Int) (i v : Int) :
    aU8VecLenTyped (xz_checked_put_u8_typed xs i v) = aU8VecLenTyped xs := by
  unfold xz_checked_put_u8_typed; split
  · exact u8Len_set xs i v
  · rfl

private theorem put_le32_len (xs : List Int) (p v : Int) :
    aU8VecLenTyped (xz_checked_put_le32_typed xs p v) = aU8VecLenTyped xs := by
  unfold xz_checked_put_le32_typed; repeat rw [put_u8_len]

private theorem put_be16_len (xs : List Int) (p v : Int) :
    aU8VecLenTyped (xz_checked_put_be16_typed xs p v) = aU8VecLenTyped xs := by
  unfold xz_checked_put_be16_typed; repeat rw [put_u8_len]

private theorem put_pad_zeros_len (xs : List Int) (wp k : Int) :
    aU8VecLenTyped (xz_checked_put_pad_zeros_typed xs wp k) = aU8VecLenTyped xs := by
  unfold xz_checked_put_pad_zeros_typed
  split
  · exact put_u8_len xs wp 0
  · split
    · repeat rw [put_u8_len]
    · split
      · repeat rw [put_u8_len]
      · rfl

private theorem write_xz_headers_len (dst : List Int) (wp : Int) :
    aU8VecLenTyped (xz_checked_write_xz_headers_typed dst wp) = aU8VecLenTyped dst := by
  unfold xz_checked_write_xz_headers_typed; dsimp only
  repeat (first | rw [put_le32_len] | rw [put_u8_len])

private theorem put_vli_loop_len (dst : List Int) (wp v rem : Int) (hrem : rem ≥ 0) :
    aU8VecLenTyped (xz_checked_put_vli_loop_typed dst wp v rem hrem) = aU8VecLenTyped dst := by
  fun_induction xz_checked_put_vli_loop_typed dst wp v rem hrem
  · rfl
  · exact put_u8_len _ _ _
  · rename_i ih
    rw [ih, put_u8_len]

private theorem copy_u8_loop_len (dst : List Int) (doff : Int) (src : List Int) (soff i n rem : Int)
    (hrem : rem ≥ 0) :
    aU8VecLenTyped (xz_checked_copy_u8_loop_typed dst doff src soff i n rem hrem) = aU8VecLenTyped dst := by
  fun_induction xz_checked_copy_u8_loop_typed dst doff src soff i n rem hrem
  · rfl
  · rfl
  · rename_i ih
    rw [ih, put_u8_len]

private theorem write_lzma2_raw_loop_len (dst : List Int) (wp : Int) (src : List Int)
    (soff left : Int) (first : Bool) (rem : Int) (hrem : rem ≥ 0) :
    aU8VecLenTyped (xz_checked_write_lzma2_raw_loop_typed dst wp src soff left first rem hrem) =
      aU8VecLenTyped dst := by
  fun_induction xz_checked_write_lzma2_raw_loop_typed dst wp src soff left first rem hrem
  · exact put_u8_len _ _ _
  · exact put_u8_len _ _ _
  · rename_i ih
    rw [ih, copy_u8_loop_len, put_be16_len, put_u8_len]

private theorem get_u8_bounds (buf : List Int) (i : Int) :
    0 ≤ xz_checked_get_u8_typed buf i ∧ xz_checked_get_u8_typed buf i ≤ 255 := by
  unfold xz_checked_get_u8_typed
  split
  · unfold aU8VecRefTyped aU8Wrap; dsimp only; split <;> (try split) <;> omega
  · omega

private theorem fxWrap_of_bounds {n : Int} (h1 : -aFxHalf ≤ n) (h2 : n < aFxHalf) :
    aFxWrap n = n := by
  unfold aFxWrap
  simp only [aFxHalf, aFxModVal] at h1 h2 ⊢
  by_cases hn : 0 ≤ n
  · have hmod : Int.emod n 2305843009213693952 = n := Int.emod_eq_of_lt hn (by omega)
    rw [hmod]
    simp only [show ¬ (n ≥ 1152921504606846976) by omega, ↓reduceIte]
  · have hmod : Int.emod n 2305843009213693952 = n + 2305843009213693952 := by
      change n % 2305843009213693952 = n + 2305843009213693952; omega
    rw [hmod]
    simp only [show n + 2305843009213693952 ≥ 1152921504606846976 by omega, ↓reduceIte]
    omega

private theorem aFxAndInt_mask_bounds (x m : Int) (hm0 : 0 ≤ m) (hm1 : m < 4294967296) :
    0 ≤ aFxAndInt x m ∧ aFxAndInt x m < 4294967296 := by
  unfold aFxAndInt
  have hmod_m : Int.emod m aFxModVal = m :=
    Int.emod_eq_of_lt hm0 (by simp only [aFxModVal]; omega)
  have hand_le : ((Int.emod x aFxModVal).toNat &&& (Int.emod m aFxModVal).toNat) < 2 ^ 32 := by
    rw [hmod_m]
    exact Nat.and_lt_two_pow _ (show m.toNat < 2 ^ 32 by omega)
  have hlo : -aFxHalf ≤ Int.ofNat ((Int.emod x aFxModVal).toNat &&& (Int.emod m aFxModVal).toNat) := by
    simp only [aFxHalf, Int.ofNat_eq_natCast]; omega
  have hhi : Int.ofNat ((Int.emod x aFxModVal).toNat &&& (Int.emod m aFxModVal).toNat) < aFxHalf := by
    simp only [aFxHalf, Int.ofNat_eq_natCast]; omega
  rw [fxWrap_of_bounds hlo hhi]
  simp only [Int.ofNat_eq_natCast]; omega

private theorem aFxXorInt_u32_bounds (a b : Int)
    (ha0 : 0 ≤ a) (ha1 : a < 4294967296) (hb0 : 0 ≤ b) (hb1 : b < 4294967296) :
    0 ≤ aFxXorInt a b ∧ aFxXorInt a b < 4294967296 := by
  unfold aFxXorInt
  have ha_mod : Int.emod a aFxModVal = a :=
    Int.emod_eq_of_lt ha0 (by simp only [aFxModVal]; omega)
  have hb_mod : Int.emod b aFxModVal = b :=
    Int.emod_eq_of_lt hb0 (by simp only [aFxModVal]; omega)
  have hxor_lt : ((Int.emod a aFxModVal).toNat ^^^ (Int.emod b aFxModVal).toNat) < 2 ^ 32 := by
    rw [ha_mod, hb_mod]
    exact Nat.xor_lt_two_pow (by omega) (by omega)
  have hlo : -aFxHalf ≤ Int.ofNat ((Int.emod a aFxModVal).toNat ^^^ (Int.emod b aFxModVal).toNat) := by
    simp only [aFxHalf, Int.ofNat_eq_natCast]; omega
  have hhi : Int.ofNat ((Int.emod a aFxModVal).toNat ^^^ (Int.emod b aFxModVal).toNat) < aFxHalf := by
    simp only [aFxHalf, Int.ofNat_eq_natCast]; omega
  rw [fxWrap_of_bounds hlo hhi]
  simp only [Int.ofNat_eq_natCast]; omega

private theorem aFxShrInt_u32_8_bounds (c : Int) (hc0 : 0 ≤ c) (hc1 : c < 4294967296) :
    0 ≤ aFxShrInt c 8 ∧ aFxShrInt c 8 < 4294967296 := by
  unfold aFxShrInt; dsimp only
  have hw8 : aFxWrap 8 = 8 := fxWrap_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega)
  have hwc : aFxWrap c = c := fxWrap_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega)
  rw [hw8, hwc]
  have hs : (Int.emod 8 64).toNat = 8 := by decide
  rw [hs]
  have hdiv0 : 0 ≤ Int.fdiv c ((2 : Int) ^ 8) := by
    rw [Int.fdiv_eq_ediv]; omega
  have hdiv1 : Int.fdiv c ((2 : Int) ^ 8) < 4294967296 := by
    rw [Int.fdiv_eq_ediv]; omega
  rw [fxWrap_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega)]
  exact ⟨hdiv0, hdiv1⟩

private theorem aFxAndInt_3_eq_emod (x : Int) :
    aFxAndInt x 3 = x % 4 := by
  unfold aFxAndInt
  have hm : (Int.emod 3 aFxModVal).toNat = 3 := by decide
  rw [hm]
  have hnat : ((Int.emod x aFxModVal).toNat &&& 3) = (Int.emod x aFxModVal).toNat % 4 :=
    Nat.and_two_pow_sub_one_eq_mod _ 2
  rw [hnat]
  have hmod_lt : (Int.emod x aFxModVal).toNat % 4 < 4 := Nat.mod_lt _ (by omega)
  rw [fxWrap_of_bounds (by simp only [aFxHalf, Int.ofNat_eq_natCast]; omega)
                       (by simp only [aFxHalf, Int.ofNat_eq_natCast]; omega)]
  have hx0 : 0 ≤ Int.emod x aFxModVal := Int.emod_nonneg x (by simp only [aFxModVal]; omega)
  have hdiv4 : (4 : Int) ∣ aFxModVal := by decide
  have hmod4 : Int.emod (Int.emod x aFxModVal) 4 = x % 4 := Int.emod_emod_of_dvd x hdiv4
  simp only [Int.ofNat_eq_natCast]
  rw [Int.natCast_emod, Int.toNat_of_nonneg hx0]
  exact hmod4

private theorem pad4_len_exact (x : Int) :
    xz_checked_pad4_len_typed x = (4 - x % 4) % 4 ∧
    0 ≤ xz_checked_pad4_len_typed x ∧
    xz_checked_pad4_len_typed x ≤ 3 ∧
    (x + xz_checked_pad4_len_typed x) % 4 = 0 := by
  unfold xz_checked_pad4_len_typed
  rw [aFxAndInt_3_eq_emod, aFxAndInt_3_eq_emod]
  have hxm0 : 0 ≤ x % 4 := Int.emod_nonneg x (by omega)
  have hxm1 : x % 4 < 4 := Int.emod_lt_of_pos x (by omega)
  have hsub : aFxSubInt 4 (x % 4) = 4 - x % 4 := by
    unfold aFxSubInt
    have hw4 : aFxWrap 4 = 4 := fxWrap_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega)
    have hwx : aFxWrap (x % 4) = x % 4 := fxWrap_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega)
    rw [hw4, hwx, fxWrap_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega)]
  rw [hsub]
  refine ⟨rfl, by omega, by omega, by omega⟩

/-! ## Section 2: Universal Theorems (Theorems 1..19) -/

/-- Universal Theorem 1: `xz-flags-valid?`, `check-bounds`, `check-span`, and `pad4-len`
    match their exact arithmetic specifications across all integers. -/
theorem xz_flags_and_bounds_exact_universal (flags n pos end_v k x : Int) :
    (xz_checked_xz_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 7) ∧
    (xz_checked_check_bounds_typed n pos end_v = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ end_v ∧ end_v ≤ n) ∧
    (xz_checked_check_span_typed n pos k = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ k ∧ k ≤ n - pos) ∧
    (0 ≤ xz_checked_pad4_len_typed x ∧ xz_checked_pad4_len_typed x ≤ 3 ∧
      (x + xz_checked_pad4_len_typed x) % 4 = 0 ∧
      (xz_checked_pad4_len_typed x = 0 ↔ x % 4 = 0)) := by
  have hp := pad4_len_exact x
  refine ⟨?_, ?_, ?_, ⟨hp.2.1, hp.2.2.1, hp.2.2.2, ?_⟩⟩
  · unfold xz_checked_xz_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; try omega
  · unfold xz_checked_check_bounds_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; try omega
  · unfold xz_checked_check_span_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; try omega
  · rw [hp.1]; omega

/-- Universal Theorem 2: `xz-meta-new` allocates 10 slots initialized to `-1`; `xz-meta-rc`
    enforces the 10-slot threshold; undersized `0..9`-slot `meta` has every available slot
    cleared to `-1` by `meta-fail`/`clear-short-meta`; and 10-slot `meta-fail` overwrites
    `meta[0] = err` and scrubs all stale slots `meta[1..9]` to `-1`. -/
theorem xz_meta_undersized_and_reuse_hygiene_universal (mt : List Int) (err j : Int) :
    aI64VecLenTyped xz_checked_xz_meta_new_typed = 10 ∧
    (0 ≤ j → j < 10 → aI64VecRefTyped xz_checked_xz_meta_new_typed j = -1) ∧
    (aI64VecLenTyped mt < 10 → xz_checked_xz_meta_rc_typed mt = -1) ∧
    (10 ≤ aI64VecLenTyped mt → xz_checked_xz_meta_rc_typed mt = aI64VecRefTyped mt 0) ∧
    (aI64VecLenTyped mt < 10 →
      aI64VecLenTyped (xz_checked_meta_fail_typed mt err) = aI64VecLenTyped mt ∧
      (0 ≤ j → j < aI64VecLenTyped mt → aI64VecRefTyped (xz_checked_meta_fail_typed mt err) j = -1)) ∧
    (10 ≤ aI64VecLenTyped mt →
      aI64VecLenTyped (xz_checked_meta_fail_typed mt err) = aI64VecLenTyped mt ∧
      xz_checked_xz_meta_rc_typed (xz_checked_meta_fail_typed mt err) = err ∧
      (1 ≤ j → j < 10 → aI64VecRefTyped (xz_checked_meta_fail_typed mt err) j = -1)) := by
  refine ⟨by decide, ?_, ?_, ?_, ?_, ?_⟩
  · intro hj0 hj1
    have hcases : j = 0 ∨ j = 1 ∨ j = 2 ∨ j = 3 ∨ j = 4 ∨ j = 5 ∨ j = 6 ∨ j = 7 ∨ j = 8 ∨ j = 9 := by omega
    rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  · intro hlt
    unfold xz_checked_xz_meta_rc_typed
    simp only [hlt, ↓reduceDIte]
  · intro hge
    unfold xz_checked_xz_meta_rc_typed xz_checked_get_i64_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
               show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
  · intro hlt
    refine ⟨meta_fail_len mt err, ?_⟩
    intro hj0 hjlen
    unfold xz_checked_meta_fail_typed xz_checked_meta_write_typed; dsimp only
    have hnonneg : 0 ≤ aI64VecLenTyped mt := by
      simp only [aI64VecLenTyped, Int.ofNat_eq_natCast]; omega
    simp only [hlt, ↓reduceDIte, show ¬ (aI64VecLenTyped mt < 0) by omega]
    exact clear_short_meta_ref_range mt 0 (aI64VecLenTyped mt) (by omega) j (by omega) hj0 (by omega) hjlen
  · intro hge
    refine ⟨meta_fail_len mt err, meta_fail_rc mt err hge, ?_⟩
    intro hj1 hj9
    exact meta_fail_ref_tail mt err hge j hj1 hj9

/-- Universal Theorem 3: `xz-validate-into` rejects undersized `< 10`-slot `meta`,
    out-of-bounds `[pos, end)`, invalid `flags`, or negative bomb caps with `-1`, and
    rejects `< 32 B` truncation with `-2`; `check-stream-header` rejects any mismatch on
    the 6-byte XZ Header Magic (`FD 37 7A 58 5A 00`) with `-2`. -/
theorem xz_validate_bad_args_truncation_and_header_magic_universal
    (buf mt : List Int) (pos end_v flags max_b max_u max_d : Int) :
    (aI64VecLenTyped mt < 10 →
      xz_checked_xz_validate_into_typed buf pos end_v flags max_b max_u max_d mt =
        xz_checked_meta_fail_typed mt (-1)) ∧
    ((xz_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = false ∨
      xz_checked_xz_flags_valid_p_typed flags = false ∨
      max_b < 0 ∨ max_u < 0 ∨ max_d < 0) →
      xz_checked_xz_validate_into_typed buf pos end_v flags max_b max_u max_d mt =
        xz_checked_meta_fail_typed mt (-1)) ∧
    (10 ≤ aI64VecLenTyped mt →
      xz_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true →
      xz_checked_xz_flags_valid_p_typed flags = true →
      0 ≤ max_b → 0 ≤ max_u → 0 ≤ max_d →
      end_v - pos < 32 →
      xz_checked_xz_validate_into_typed buf pos end_v flags max_b max_u max_d mt =
        xz_checked_meta_fail_typed mt (-2)) ∧
    ((xz_checked_get_u8_typed buf pos ≠ 253 ∨
      xz_checked_get_u8_typed buf (pos + 1) ≠ 55 ∨
      xz_checked_get_u8_typed buf (pos + 2) ≠ 122 ∨
      xz_checked_get_u8_typed buf (pos + 3) ≠ 88 ∨
      xz_checked_get_u8_typed buf (pos + 4) ≠ 90 ∨
      xz_checked_get_u8_typed buf (pos + 5) ≠ 0) →
      xz_checked_check_stream_header_typed buf pos flags = -2) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hlt
    unfold xz_checked_xz_validate_into_typed
    simp only [hlt, ↓reduceDIte]
  · intro hbad
    unfold xz_checked_xz_validate_into_typed
    by_cases hlt : aI64VecLenTyped mt < 10
    · simp only [hlt, ↓reduceDIte]
    · simp only [hlt, ↓reduceDIte]
      rcases hbad with hb | hf | h1 | h2 | h3
      · simp only [hb, Bool.not_false, ↓reduceDIte]
      · by_cases hcb : xz_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true
        · simp only [hcb, Bool.not_true, Bool.false_eq_true, hf, Bool.not_false, ↓reduceDIte]
        · simp only [Bool.eq_false_iff.mpr hcb, Bool.not_false, ↓reduceDIte]
      · by_cases hcb : xz_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true
        · by_cases hfv : xz_checked_xz_flags_valid_p_typed flags = true
          · simp only [hcb, hfv, Bool.not_true, Bool.false_eq_true, h1, ↓reduceDIte]
          · simp only [hcb, Bool.eq_false_iff.mpr hfv, Bool.not_true, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
        · simp only [Bool.eq_false_iff.mpr hcb, Bool.not_false, ↓reduceDIte]
      · by_cases hcb : xz_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true
        · by_cases hfv : xz_checked_xz_flags_valid_p_typed flags = true
          · by_cases hb0 : max_b < 0
            · simp only [hcb, hfv, hb0, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
            · simp only [hcb, hfv, hb0, h2, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
          · simp only [hcb, Bool.eq_false_iff.mpr hfv, Bool.not_true, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
        · simp only [Bool.eq_false_iff.mpr hcb, Bool.not_false, ↓reduceDIte]
      · by_cases hcb : xz_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true
        · by_cases hfv : xz_checked_xz_flags_valid_p_typed flags = true
          · by_cases hb0 : max_b < 0
            · simp only [hcb, hfv, hb0, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
            · by_cases hu0 : max_u < 0
              · simp only [hcb, hfv, hb0, hu0, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
              · simp only [hcb, hfv, hb0, hu0, Bool.not_true, Bool.false_eq_true, decide_eq_true h3, ↓reduceDIte]
          · simp only [hcb, Bool.eq_false_iff.mpr hfv, Bool.not_true, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
        · simp only [Bool.eq_false_iff.mpr hcb, Bool.not_false, ↓reduceDIte]
  · intro hge hcb hfv hb0 hu0 hd0 htrunc
    unfold xz_checked_xz_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfv,
               show ¬ (max_b < 0) by omega, show ¬ (max_u < 0) by omega,
               show ¬ (max_d < 0) by omega, Bool.not_true, Bool.false_eq_true,
               decide_false, htrunc, ↓reduceDIte]
  · intro hbad
    unfold xz_checked_check_stream_header_typed
    rcases hbad with h0 | h1 | h2 | h3 | h4 | h5
    · simp only [h0, ↓reduceDIte, Bool.not_false]
    · by_cases e0 : xz_checked_get_u8_typed buf pos = 253
      · simp only [e0, h1, ↓reduceDIte, Bool.not_false]
      · simp only [e0, ↓reduceDIte, Bool.not_false]
    · by_cases e0 : xz_checked_get_u8_typed buf pos = 253
      · by_cases e1 : xz_checked_get_u8_typed buf (pos + 1) = 55
        · simp only [e0, e1, h2, ↓reduceDIte, Bool.not_false]
        · simp only [e0, e1, ↓reduceDIte, Bool.not_false]
      · simp only [e0, ↓reduceDIte, Bool.not_false]
    · by_cases e0 : xz_checked_get_u8_typed buf pos = 253
      · by_cases e1 : xz_checked_get_u8_typed buf (pos + 1) = 55
        · by_cases e2 : xz_checked_get_u8_typed buf (pos + 2) = 122
          · simp only [e0, e1, e2, h3, ↓reduceDIte, Bool.not_false]
          · simp only [e0, e1, e2, ↓reduceDIte, Bool.not_false]
        · simp only [e0, e1, ↓reduceDIte, Bool.not_false]
      · simp only [e0, ↓reduceDIte, Bool.not_false]
    · by_cases e0 : xz_checked_get_u8_typed buf pos = 253
      · by_cases e1 : xz_checked_get_u8_typed buf (pos + 1) = 55
        · by_cases e2 : xz_checked_get_u8_typed buf (pos + 2) = 122
          · by_cases e3 : xz_checked_get_u8_typed buf (pos + 3) = 88
            · simp only [e0, e1, e2, e3, h4, ↓reduceDIte, Bool.not_false]
            · simp only [e0, e1, e2, e3, ↓reduceDIte, Bool.not_false]
          · simp only [e0, e1, e2, ↓reduceDIte, Bool.not_false]
        · simp only [e0, e1, ↓reduceDIte, Bool.not_false]
      · simp only [e0, ↓reduceDIte, Bool.not_false]
    · by_cases e0 : xz_checked_get_u8_typed buf pos = 253
      · by_cases e1 : xz_checked_get_u8_typed buf (pos + 1) = 55
        · by_cases e2 : xz_checked_get_u8_typed buf (pos + 2) = 122
          · by_cases e3 : xz_checked_get_u8_typed buf (pos + 3) = 88
            · by_cases e4 : xz_checked_get_u8_typed buf (pos + 4) = 90
              · simp only [e0, e1, e2, e3, e4, decide_eq_false h5, Bool.not_false, ↓reduceDIte]
              · simp only [e0, e1, e2, e3, e4, ↓reduceDIte, Bool.not_false]
            · simp only [e0, e1, e2, e3, ↓reduceDIte, Bool.not_false]
          · simp only [e0, e1, e2, ↓reduceDIte, Bool.not_false]
        · simp only [e0, e1, ↓reduceDIte, Bool.not_false]
      · simp only [e0, ↓reduceDIte, Bool.not_false]

/-- Universal Theorem 4: `xz-check-size` maps `{0, 1, 4, 10}` to `{0, 4, 8, 32}` and all
    other IDs to `-1`; `check-stream-header` rejects reserved header flag bits, unsupported
    Check Types, and Header CRC-32 mismatches with `-3`, rejects Check Type `0` under
    `FLAG-REQUIRE-CHECK` (`flags & 2 != 0`) with `-10`, and otherwise returns `check_type`. -/
theorem xz_stream_header_flags_crc_and_require_check_universal
    (buf : List Int) (pos flags ct : Int) :
    (xz_checked_xz_check_size_typed ct =
      if ct = 0 then 0 else if ct = 1 then 4 else if ct = 4 then 8 else if ct = 10 then 32 else -1) ∧
    (xz_checked_get_u8_typed buf pos = 253 →
     xz_checked_get_u8_typed buf (pos + 1) = 55 →
     xz_checked_get_u8_typed buf (pos + 2) = 122 →
     xz_checked_get_u8_typed buf (pos + 3) = 88 →
     xz_checked_get_u8_typed buf (pos + 4) = 90 →
     xz_checked_get_u8_typed buf (pos + 5) = 0 →
     ((xz_checked_get_u8_typed buf (pos + 6) ≠ 0 ∨
       aFxAndInt (xz_checked_get_u8_typed buf (pos + 7)) 240 ≠ 0 ∨
       xz_checked_xz_check_size_typed (xz_checked_get_u8_typed buf (pos + 7)) < 0 ∨
       xz_checked_xz_crc32_typed buf (pos + 6) 2 ≠ xz_checked_get_le32_typed buf (pos + 8)) →
      xz_checked_check_stream_header_typed buf pos flags = -3) ∧
     (xz_checked_get_u8_typed buf (pos + 6) = 0 →
      aFxAndInt (xz_checked_get_u8_typed buf (pos + 7)) 240 = 0 →
      0 ≤ xz_checked_xz_check_size_typed (xz_checked_get_u8_typed buf (pos + 7)) →
      xz_checked_xz_crc32_typed buf (pos + 6) 2 = xz_checked_get_le32_typed buf (pos + 8) →
      (xz_checked_get_u8_typed buf (pos + 7) = 0 ∧ aFxAndInt flags 2 ≠ 0 →
        xz_checked_check_stream_header_typed buf pos flags = -10) ∧
      (¬ (xz_checked_get_u8_typed buf (pos + 7) = 0 ∧ aFxAndInt flags 2 ≠ 0) →
        xz_checked_check_stream_header_typed buf pos flags = xz_checked_get_u8_typed buf (pos + 7)))) := by
  refine ⟨by unfold xz_checked_xz_check_size_typed; repeat (split <;> rfl), ?_⟩
  intro h0 h1 h2 h3 h4 h5
  refine ⟨?_, ?_⟩
  · intro hbad
    unfold xz_checked_check_stream_header_typed
    simp only [h0, h1, h2, h3, h4, h5, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rcases hbad with hf0 | hf1 | hcs | hcrc
    · simp only [decide_eq_false hf0, Bool.not_false, ↓reduceDIte]
    · by_cases ef0 : xz_checked_get_u8_typed buf (pos + 6) = 0
      · simp only [ef0, decide_true, Bool.not_true, Bool.false_eq_true,
                   decide_eq_false hf1, Bool.not_false, ↓reduceDIte]
      · simp only [decide_eq_false ef0, Bool.not_false, ↓reduceDIte]
    · by_cases ef0 : xz_checked_get_u8_typed buf (pos + 6) = 0
      · by_cases ef1 : aFxAndInt (xz_checked_get_u8_typed buf (pos + 7)) 240 = 0
        · simp only [ef0, ef1, decide_true, Bool.not_true, Bool.false_eq_true,
                     decide_eq_true hcs, ↓reduceDIte]
        · simp only [ef0, decide_true, Bool.not_true, Bool.false_eq_true,
                     decide_eq_false ef1, Bool.not_false, ↓reduceDIte]
      · simp only [decide_eq_false ef0, Bool.not_false, ↓reduceDIte]
    · by_cases ef0 : xz_checked_get_u8_typed buf (pos + 6) = 0
      · by_cases ef1 : aFxAndInt (xz_checked_get_u8_typed buf (pos + 7)) 240 = 0
        · by_cases ecs : xz_checked_xz_check_size_typed (xz_checked_get_u8_typed buf (pos + 7)) < 0
          · simp only [ef0, ef1, decide_true, Bool.not_true, Bool.false_eq_true,
                       decide_eq_true ecs, ↓reduceDIte]
          · simp only [ef0, ef1, decide_true, Bool.not_true, Bool.false_eq_true,
                       decide_eq_false ecs, decide_eq_false hcrc, Bool.not_false, ↓reduceDIte]
        · simp only [ef0, decide_true, Bool.not_true, Bool.false_eq_true,
                     decide_eq_false ef1, Bool.not_false, ↓reduceDIte]
      · simp only [decide_eq_false ef0, Bool.not_false, ↓reduceDIte]
  · intro hf0 hf1 hcs hcrc
    refine ⟨?_, ?_⟩
    · intro ⟨hnone, hreq⟩
      unfold xz_checked_check_stream_header_typed
      simp only [h0, h1, h2, h3, h4, h5, hf0, hcrc, hnone,
                 show aFxAndInt 0 240 = 0 by decide,
                 show ¬ (xz_checked_xz_check_size_typed 0 < 0) by decide,
                 decide_true, decide_false, Bool.not_true, Bool.false_eq_true,
                 decide_eq_false hreq, Bool.not_false, Bool.true_and, ↓reduceDIte]
    · intro hok
      unfold xz_checked_check_stream_header_typed
      simp only [h0, h1, h2, h3, h4, h5, hf0, hf1, hcrc,
                 show ¬ (xz_checked_xz_check_size_typed (xz_checked_get_u8_typed buf (pos + 7)) < 0) by omega,
                 decide_true, decide_false, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      have hcond : ((decide (xz_checked_get_u8_typed buf (pos + 7) = 0)) &&
                    !(decide (aFxAndInt flags 2 = 0))) = false := by
        by_cases h7 : xz_checked_get_u8_typed buf (pos + 7) = 0
        · by_cases hf2 : aFxAndInt flags 2 = 0
          · simp only [h7, hf2, decide_true, Bool.not_true, Bool.and_false]
          · exfalso; exact hok ⟨h7, hf2⟩
        · simp only [decide_eq_false h7, Bool.false_and]
      simp only [hcond, Bool.false_eq_true, ↓reduceDIte]

/-- Universal Theorem 5: `xz-validate-header-into` rejects bad args with `-1`, `< 12 B`
    with `-2`, propagates `check-stream-header` errors via `meta-fail`, and on success
    writes `[pos+12, ct, 0, 0, 0, 0, 0, check_size ct, 0, 0]`. -/
theorem xz_validate_header_into_exact_universal
    (buf mt : List Int) (pos end_v flags : Int) :
    (aI64VecLenTyped mt < 10 →
      xz_checked_xz_validate_header_into_typed buf pos end_v flags mt =
        xz_checked_meta_fail_typed mt (-1)) ∧
    (10 ≤ aI64VecLenTyped mt →
      (xz_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = false ∨
       xz_checked_xz_flags_valid_p_typed flags = false) →
      xz_checked_xz_validate_header_into_typed buf pos end_v flags mt =
        xz_checked_meta_fail_typed mt (-1)) ∧
    (10 ≤ aI64VecLenTyped mt →
      xz_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true →
      xz_checked_xz_flags_valid_p_typed flags = true →
      end_v - pos < 12 →
      xz_checked_xz_validate_header_into_typed buf pos end_v flags mt =
        xz_checked_meta_fail_typed mt (-2)) ∧
    (10 ≤ aI64VecLenTyped mt →
      xz_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true →
      xz_checked_xz_flags_valid_p_typed flags = true →
      12 ≤ end_v - pos →
      0 ≤ xz_checked_check_stream_header_typed buf pos flags →
      let ct := xz_checked_check_stream_header_typed buf pos flags
      xz_checked_xz_validate_header_into_typed buf pos end_v flags mt =
        xz_checked_meta_write_typed mt (pos + 12) ct 0 0 0 0 0 (xz_checked_xz_check_size_typed ct) 0 0) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hlt; unfold xz_checked_xz_validate_header_into_typed; simp only [hlt, ↓reduceDIte]
  · intro hge hbad
    unfold xz_checked_xz_validate_header_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
    rcases hbad with hb | hf
    · simp only [hb, Bool.not_false, ↓reduceDIte]
    · by_cases hcb : xz_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true
      · simp only [hcb, hf, Bool.not_true, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
      · simp only [Bool.eq_false_iff.mpr hcb, Bool.not_false, ↓reduceDIte]
  · intro hge hcb hfv hlt12
    unfold xz_checked_xz_validate_header_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfv,
               Bool.not_true, Bool.false_eq_true, hlt12, ↓reduceDIte]
  · intro hge hcb hfv hge12 hct
    dsimp only
    unfold xz_checked_xz_validate_header_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfv,
               Bool.not_true, Bool.false_eq_true,
               show ¬ (end_v - pos < 12) by omega,
               show ¬ (xz_checked_check_stream_header_typed buf pos flags < 0) by omega, ↓reduceDIte]

/-- Universal Theorem 6: `validate-footer-fwd` enforces exact Stream Footer framing and
    Stream Padding / `FLAG-ALLOW-TRAILING` policy at the exact forward-derived `foff`:
    truncation (`end - foff < 12`) or missing `"YZ"` Footer Magic -> `-2`, bad Footer Flags
    (`ff0 != 0 ∨ ff1 != ct`) or Footer CRC-32 mismatch -> `-3`, invalid `Backward_Size`
    (`real_bs < 8 ∨ real_bs != foff - idx_off`) -> `-4`, unconsumed trailing bytes without
    `FLAG-ALLOW-TRAILING` (`next_pos < end ∧ flags & 1 == 0`) -> `-11`, and with
    `FLAG-ALLOW-TRAILING` (or exact 4B-aligned zero Stream Padding) returns member-1's
    exact boundary (`meta[0] = c_next, meta[5] = idx_off, meta[6] = foff + 12`). -/
theorem xz_footer_magic_padding_and_trailing_policy_universal
    (buf mt : List Int) (end_v idx_off foff c_next ct flags : Int) :
    ((end_v - foff < 12 ∨
      xz_checked_get_u8_typed buf (foff + 10) ≠ 89 ∨
      xz_checked_get_u8_typed buf (foff + 11) ≠ 90) →
      xz_checked_validate_footer_fwd_typed buf end_v idx_off foff c_next ct flags mt =
        xz_checked_meta_fail_typed mt (-2)) ∧
    (12 ≤ end_v - foff →
     xz_checked_get_u8_typed buf (foff + 10) = 89 →
     xz_checked_get_u8_typed buf (foff + 11) = 90 →
     ((xz_checked_get_u8_typed buf (foff + 8) ≠ 0 ∨
       xz_checked_get_u8_typed buf (foff + 9) ≠ ct ∨
       xz_checked_get_le32_typed buf foff ≠ xz_checked_xz_crc32_typed buf (foff + 4) 6) →
       xz_checked_validate_footer_fwd_typed buf end_v idx_off foff c_next ct flags mt =
         xz_checked_meta_fail_typed mt (-3)) ∧
     (xz_checked_get_u8_typed buf (foff + 8) = 0 →
      xz_checked_get_u8_typed buf (foff + 9) = ct →
      xz_checked_get_le32_typed buf foff = xz_checked_xz_crc32_typed buf (foff + 4) 6 →
      let real_bs := (xz_checked_get_le32_typed buf (foff + 4) + 1) * 4
      let fend := foff + 12
      let next_pos := xz_checked_scan_stream_pad_from_typed buf fend end_v
      ((real_bs < 8 ∨ real_bs ≠ foff - idx_off) →
        xz_checked_validate_footer_fwd_typed buf end_v idx_off foff c_next ct flags mt =
          xz_checked_meta_fail_typed mt (-4)) ∧
      (8 ≤ real_bs → real_bs = foff - idx_off →
       ((next_pos < end_v → aFxAndInt flags 1 = 0 →
          xz_checked_validate_footer_fwd_typed buf end_v idx_off foff c_next ct flags mt =
            xz_checked_meta_fail_typed mt (-11)) ∧
        ((¬ (next_pos < end_v) ∨ aFxAndInt flags 1 ≠ 0) →
          xz_checked_validate_footer_fwd_typed buf end_v idx_off foff c_next ct flags mt =
            xz_checked_put_i64_typed
              (xz_checked_put_i64_typed
                (xz_checked_put_i64_typed
                  (xz_checked_put_i64_typed mt 0 c_next) 5 idx_off) 6 fend) 9
              (aFxOrInt (xz_checked_get_i64_typed mt 9) (if _h : next_pos > fend then 1 else 0))))))) := by
  refine ⟨?_, ?_⟩
  · intro hbad
    unfold xz_checked_validate_footer_fwd_typed; dsimp only
    rcases hbad with htr | hm0 | hm1
    · simp only [htr, ↓reduceDIte]
    · by_cases etr : end_v - foff < 12
      · simp only [etr, ↓reduceDIte]
      · simp only [etr, decide_eq_false hm0, Bool.not_false, Bool.true_or, ↓reduceDIte]
    · by_cases etr : end_v - foff < 12
      · simp only [etr, ↓reduceDIte]
      · simp only [etr, decide_eq_false hm1, Bool.not_false, dite_eq_ite, ite_self, ↓reduceIte]
  · intro h12 hm0 hm1
    refine ⟨?_, ?_⟩
    · intro hbad
      unfold xz_checked_validate_footer_fwd_typed; dsimp only
      simp only [show ¬ (end_v - foff < 12) by omega, hm0, hm1, decide_true, Bool.not_true,
                 Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
      rcases hbad with hf0 | hf1 | hcrc
      · simp only [decide_eq_false hf0, Bool.not_false, ↓reduceDIte]
      · by_cases ef0 : xz_checked_get_u8_typed buf (foff + 8) = 0
        · simp only [ef0, decide_true, Bool.not_true, Bool.false_eq_true,
                     decide_eq_false hf1, Bool.not_false, ↓reduceDIte]
        · simp only [decide_eq_false ef0, Bool.not_false, ↓reduceDIte]
      · by_cases ef0 : xz_checked_get_u8_typed buf (foff + 8) = 0
        · by_cases ef1 : xz_checked_get_u8_typed buf (foff + 9) = ct
          · simp only [ef0, ef1, decide_true, Bool.not_true, Bool.false_eq_true,
                       decide_eq_false hcrc, Bool.not_false, ↓reduceDIte]
          · simp only [ef0, decide_true, Bool.not_true, Bool.false_eq_true,
                       decide_eq_false ef1, Bool.not_false, ↓reduceDIte]
        · simp only [decide_eq_false ef0, Bool.not_false, ↓reduceDIte]
    · intro hf0 hf1 hcrc; dsimp only
      refine ⟨?_, ?_⟩
      · intro hbs
        unfold xz_checked_validate_footer_fwd_typed; dsimp only
        simp only [show ¬ (end_v - foff < 12) by omega, hm0, hm1, hf0, hf1, hcrc,
                   decide_true, Bool.not_true, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
        rcases hbs with hlo | hne
        · simp only [decide_eq_true hlo, Bool.true_or, ↓reduceDIte]
        · simp only [decide_eq_false hne, Bool.not_false, Bool.or_true, ↓reduceDIte]
      · intro hbs8 hbseq
        refine ⟨?_, ?_⟩
        · intro hlt htr
          unfold xz_checked_validate_footer_fwd_typed; dsimp only
          simp only [show ¬ (end_v - foff < 12) by omega, hm0, hm1, hf0, hf1, hcrc,
                     hbseq, show ¬ (foff - idx_off < 8) by omega,
                     decide_true, decide_false, Bool.not_true, Bool.false_or, Bool.false_eq_true,
                     hlt, htr, Bool.true_and, ↓reduceDIte]
        · intro hok
          unfold xz_checked_validate_footer_fwd_typed; dsimp only
          simp only [show ¬ (end_v - foff < 12) by omega, hm0, hm1, hf0, hf1, hcrc,
                     hbseq, show ¬ (foff - idx_off < 8) by omega,
                     decide_true, decide_false, Bool.not_true, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
          rcases hok with hge | htr
          · simp only [decide_eq_false hge, Bool.false_and, Bool.false_eq_true, ↓reduceDIte]
          · simp only [decide_eq_false htr, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]

/-- Universal Theorem 7: Forward LZMA2 chunk-header walk (`lzma2-chunk-next`, `scan-lzma2-chunks`)
    and Pass-2 lockstep Block-vs-Index verification (`verify-one-block-lockstep`,
    `verify-blocks-lockstep`): invalid control bytes (`0x03..0x7F`), invalid `lc/lp/pb`
    (`lzma-props-ok?` is exactly `p < 225` and `lc + lp <= 4`), a skipped LZMA2 dictionary or
    properties reset (`lzma2-reset-next`), truncated chunks -> `-9`, `0x00` terminates with
    exact `(cur+1, acc_u)`, bomb cap `u_len > rem_u` -> `-6`, and any Block-vs-Index
    `(unp, unc)` or final `bcur != idx_off` mismatch -> `-9`. -/
theorem xz_footer_flags_crc_and_backward_size_bounds_universal
    (buf mt : List Int)
    (cur end_v st acc_u rem_u rem bcur rcur idx_off crc_pos check_sz max_u : Int)
    (hrem : rem ≥ 0) :
    ((rem = 0 ∨ cur ≥ end_v) →
      xz_checked_scan_lzma2_chunks_typed buf cur end_v st acc_u rem_u rem mt hrem =
        xz_checked_meta_fail_typed mt (-9)) ∧
    (0 < rem → cur < end_v → xz_checked_get_u8_typed buf cur = 0 →
      xz_checked_scan_lzma2_chunks_typed buf cur end_v st acc_u rem_u rem mt hrem =
        xz_checked_put_i64_typed (xz_checked_put_i64_typed mt 0 (cur + 1)) 3 acc_u) ∧
    (0 < rem → cur < end_v → xz_checked_get_u8_typed buf cur ≠ 0 →
      (xz_checked_lzma2_chunk_next_typed buf cur end_v st < 0 →
        xz_checked_scan_lzma2_chunks_typed buf cur end_v st acc_u rem_u rem mt hrem =
          xz_checked_meta_fail_typed mt (-9)) ∧
      (0 ≤ xz_checked_lzma2_chunk_next_typed buf cur end_v st →
       xz_checked_lzma2_chunk_ulen_typed buf cur > rem_u →
        xz_checked_scan_lzma2_chunks_typed buf cur end_v st acc_u rem_u rem mt hrem =
          xz_checked_meta_fail_typed mt (-6))) ∧
    ((3 ≤ xz_checked_get_u8_typed buf cur ∧ xz_checked_get_u8_typed buf cur < 128) →
      xz_checked_lzma2_chunk_next_typed buf cur end_v st = -9) ∧
    (192 ≤ xz_checked_get_u8_typed buf cur → 6 ≤ end_v - cur →
     xz_checked_lzma_props_ok_p_typed (xz_checked_get_u8_typed buf (cur + 5)) = false →
      xz_checked_lzma2_chunk_next_typed buf cur end_v st = -9) ∧
    (xz_checked_lzma2_reset_next_typed (xz_checked_get_u8_typed buf cur) st < 0 →
      xz_checked_lzma2_chunk_next_typed buf cur end_v st = -9) ∧
    (∀ c : Int, aFxAndInt st 1 ≠ 0 → c ≠ 1 → c < 224 →
      xz_checked_lzma2_reset_next_typed c st = -1) ∧
    (∀ c : Int, aFxAndInt st 2 ≠ 0 → 128 ≤ c → c < 192 →
      xz_checked_lzma2_reset_next_typed c st = -1) ∧
    (∀ n : Nat, n < 256 →
      (xz_checked_lzma_props_ok_p_typed (n : Int) = true ↔
        (n < 225 ∧ n % 9 + (n / 9) % 5 ≤ 4))) ∧
    (bcur ≠ idx_off →
      xz_checked_verify_blocks_lockstep_typed buf bcur rcur idx_off crc_pos 0 check_sz max_u mt (by omega) =
        xz_checked_meta_fail_typed mt (-9)) ∧
    (let hsz := (xz_checked_get_u8_typed buf bcur + 1) * 4
     let dstart := bcur + hsz
     let m1 := xz_checked_scan_lzma2_from_typed buf dstart idx_off max_u mt
     let dend := xz_checked_xz_meta_rc_typed m1
     let comp_len := dend - dstart
     let uncomp_len := xz_checked_get_i64_typed m1 3
     let n1 := xz_checked_vli_next_typed buf rcur crc_pos 0 9
     let unp := xz_checked_vli_val_typed buf rcur crc_pos 0 0 0 9
     let unc := xz_checked_vli_val_typed buf n1 crc_pos 0 0 0 9
     0 ≤ dend → (unp ≠ (hsz + comp_len) + check_sz ∨ unc ≠ uncomp_len) →
      xz_checked_verify_one_block_lockstep_typed buf bcur rcur idx_off crc_pos check_sz max_u mt =
        xz_checked_meta_fail_typed m1 (-9)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hstop
    unfold xz_checked_scan_lzma2_chunks_typed
    rcases hstop with hr0 | hge
    · simp only [show rem ≤ 0 by omega, ↓reduceDIte]
    · by_cases er : rem ≤ 0
      · simp only [er, ↓reduceDIte]
      · simp only [er, hge, ↓reduceDIte]
  · intro hpos hlt h0
    unfold xz_checked_scan_lzma2_chunks_typed
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (cur ≥ end_v) by omega, h0, ↓reduceDIte]
  · intro hpos hlt hne0
    refine ⟨?_, ?_⟩
    · intro hneg
      unfold xz_checked_scan_lzma2_chunks_typed; dsimp only
      simp only [show ¬ (rem ≤ 0) by omega, show ¬ (cur ≥ end_v) by omega, hne0, hneg, ↓reduceDIte]
    · intro hge hgt
      unfold xz_checked_scan_lzma2_chunks_typed; dsimp only
      simp only [show ¬ (rem ≤ 0) by omega, show ¬ (cur ≥ end_v) by omega, hne0,
                 show ¬ (xz_checked_lzma2_chunk_next_typed buf cur end_v st < 0) by omega,
                 hgt, ↓reduceDIte]
  · intro ⟨h3, h128⟩
    unfold xz_checked_lzma2_chunk_next_typed; dsimp only
    by_cases hr : xz_checked_lzma2_reset_next_typed (xz_checked_get_u8_typed buf cur) st < 0
    · simp only [hr, ↓reduceDIte]
    · simp only [hr, show ¬ (xz_checked_get_u8_typed buf cur = 1) by omega,
                 show ¬ (xz_checked_get_u8_typed buf cur = 2) by omega,
                 show ¬ (xz_checked_get_u8_typed buf cur ≥ 128) by omega,
                 decide_false, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
  · intro h192 h6 hp
    unfold xz_checked_lzma2_chunk_next_typed; dsimp only
    by_cases hr : xz_checked_lzma2_reset_next_typed (xz_checked_get_u8_typed buf cur) st < 0
    · simp only [hr, ↓reduceDIte]
    · simp only [hr, show ¬ (xz_checked_get_u8_typed buf cur = 1) by omega,
                 show ¬ (xz_checked_get_u8_typed buf cur = 2) by omega,
                 show xz_checked_get_u8_typed buf cur ≥ 128 by omega,
                 show xz_checked_get_u8_typed buf cur ≥ 192 by omega,
                 decide_false, decide_true, Bool.false_or, Bool.false_eq_true, ↓reduceDIte,
                 show ¬ (end_v - cur < 6) by omega, hp, Bool.not_false]
  · intro hr
    unfold xz_checked_lzma2_chunk_next_typed; dsimp only
    simp only [hr, ↓reduceDIte]
  · intro c h1 hne1 hlt
    simp only [xz_checked_lzma2_reset_next_typed, decide_eq_false hne1,
               decide_eq_false (show ¬ (c ≥ 224) by omega), decide_eq_false h1,
               Bool.false_or, Bool.not_false, Bool.and_self, ↓reduceDIte]
  · intro c h2 h128 h192
    by_cases h1 : aFxAndInt st 1 = 0
    · simp only [xz_checked_lzma2_reset_next_typed, h1, decide_true, Bool.not_true,
                 Bool.and_false,
                 Bool.false_eq_true, ↓reduceDIte, show ¬ (c < 128) by omega,
                 show ¬ (c ≥ 192) by omega, decide_eq_false h2, Bool.not_false]
    · by_cases hd : c ≥ 224
      · omega
      · simp only [xz_checked_lzma2_reset_next_typed,
                   decide_eq_false (show ¬ (c = 1) by omega),
                   decide_eq_false hd, decide_eq_false h1, Bool.false_or, Bool.not_false,
                   Bool.and_self, ↓reduceDIte]
  · decide +kernel
  · intro hne
    unfold xz_checked_verify_blocks_lockstep_typed
    simp only [show (0 : Int) ≤ 0 by omega, hne, ↓reduceDIte]
  · dsimp only
    intro hdend hmis
    unfold xz_checked_verify_one_block_lockstep_typed; dsimp only
    simp only [show ¬ (xz_checked_xz_meta_rc_typed
      (xz_checked_scan_lzma2_from_typed buf (bcur + (xz_checked_get_u8_typed buf bcur + 1) * 4) idx_off max_u mt) < 0) by omega,
               ↓reduceDIte]
    rcases hmis with hunp | hunc
    · simp only [decide_eq_false hunp, Bool.not_false, Bool.true_or, ↓reduceDIte]
    · simp only [decide_eq_false hunc, Bool.not_false, Bool.or_true, ↓reduceDIte]

/-- Universal Theorem 8: XZ multibyte integer VLI (`vli-next` and `vli-val`) rejects
    exhaustion (`rem <= 0`), truncation (`p < 0` or `p >= end`), `step > 8`, 9-byte
    overflow/non-minimal byte (`step = 8` with `b >= 128`, `b = 0`, or `b > 15`), and
    trailing-zero non-minimal encodings (`step > 0, b = 0`) with `-1`, and decodes 1-byte
    VLIs (`b < 128` at `step = 0`) directly. -/
theorem xz_vli_bounds_overflow_and_nonminimal_universal
    (buf : List Int) (p end_v step shift acc rem : Int) (hrem : rem ≥ 0) :
    ((rem = 0 ∨ p < 0 ∨ p ≥ end_v ∨ step > 8) →
      xz_checked_vli_next_typed buf p end_v step rem hrem = -1 ∧
      xz_checked_vli_val_typed buf p end_v step shift acc rem hrem = -1) ∧
    (0 < rem → 0 ≤ p → p < end_v →
      (step = 8 →
        let b := xz_checked_get_u8_typed buf p
        (b ≥ 128 ∨ b = 0 ∨ b > 15) →
        xz_checked_vli_next_typed buf p end_v 8 rem hrem = -1 ∧
        xz_checked_vli_val_typed buf p end_v 8 shift acc rem hrem = -1) ∧
      (0 < step → step < 8 → xz_checked_get_u8_typed buf p = 0 →
        xz_checked_vli_next_typed buf p end_v step rem hrem = -1 ∧
        xz_checked_vli_val_typed buf p end_v step shift acc rem hrem = -1) ∧
      (xz_checked_get_u8_typed buf p < 128 →
        xz_checked_vli_next_typed buf p end_v 0 rem hrem = p + 1 ∧
        xz_checked_vli_val_typed buf p end_v 0 0 0 rem hrem =
          aFxOrInt 0 (aFxShlInt (xz_checked_get_u8_typed buf p) 0))) := by
  refine ⟨?_, ?_⟩
  · intro hbad
    unfold xz_checked_vli_next_typed xz_checked_vli_val_typed
    rcases hbad with hr0 | hp0 | hpe | hs8
    · simp only [show rem ≤ 0 by omega, ↓reduceDIte, and_self]
    · by_cases hr : rem ≤ 0
      · simp only [hr, ↓reduceDIte, and_self]
      · simp only [hr, decide_eq_true hp0, Bool.true_or, ↓reduceDIte, and_self]
    · by_cases hr : rem ≤ 0
      · simp only [hr, ↓reduceDIte, and_self]
      · simp only [hr, decide_eq_true hpe, Bool.or_true, Bool.true_or, ↓reduceDIte, and_self]
    · by_cases hr : rem ≤ 0
      · simp only [hr, ↓reduceDIte, and_self]
      · simp only [hr, decide_eq_true hs8, Bool.or_true, ↓reduceDIte, and_self]
  · intro hrpos hp0 hpe
    refine ⟨?_, ?_, ?_⟩
    · intro hs8; dsimp only; intro hbad
      subst hs8
      unfold xz_checked_vli_next_typed xz_checked_vli_val_typed; dsimp only
      simp only [show ¬ (rem ≤ 0) by omega,
                 show (((decide (p < 0)) || (decide (p ≥ end_v))) || (decide ((8 : Int) > 8))) = false by
                   simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                 Bool.false_eq_true, ↓reduceDIte]
      rcases hbad with hb128 | hb0 | hb15
      · simp only [decide_eq_true hb128, Bool.true_or, ↓reduceDIte, and_self]
      · simp only [decide_eq_true hb0, Bool.or_true, Bool.true_or, ↓reduceDIte, and_self]
      · simp only [decide_eq_true hb15, Bool.or_true, ↓reduceDIte, and_self]
    · intro hs0 hs8 hb0
      unfold xz_checked_vli_next_typed xz_checked_vli_val_typed; dsimp only
      simp only [show ¬ (rem ≤ 0) by omega,
                 show (((decide (p < 0)) || (decide (p ≥ end_v))) || (decide (step > 8))) = false by
                   simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                 Bool.false_eq_true, show ¬ (step = 8) by omega, hb0,
                 show (0 : Int) < 128 by omega, decide_true, decide_eq_true hs0,
                 Bool.true_and, ↓reduceDIte, and_self]
    · intro hb128
      unfold xz_checked_vli_next_typed xz_checked_vli_val_typed; dsimp only
      simp only [show ¬ (rem ≤ 0) by omega,
                 show (((decide (p < 0)) || (decide (p ≥ end_v))) || (decide ((0 : Int) > 8))) = false by
                   simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                 Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, hb128,
                 show ¬ ((0 : Int) > 0) by omega, decide_false, Bool.and_false, ↓reduceDIte, and_self]

/-- Universal Theorem 9: `validate-index-and-footer` enforces Index indicator `0x00` (`-4`),
    `record_count` VLI syntax (`-5`), `record_count <= max-blocks` (`-6`), exact
    `record_count == blocks_seen` (`-9`), and rejects Index truncation, non-zero Index
    padding, or **Index CRC-32 mismatch** with `-5`. -/
theorem xz_index_padding_length_and_crc32_universal
    (buf mt : List Int) (pos end_v ioff blocks_seen ct flags max_b max_u : Int) :
    (xz_checked_get_u8_typed buf ioff ≠ 0 →
      xz_checked_validate_index_and_footer_typed buf pos end_v ioff blocks_seen ct flags max_b max_u mt =
        xz_checked_meta_fail_typed mt (-4)) ∧
    (xz_checked_get_u8_typed buf ioff = 0 →
      let c_next := xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9
      let cnt := xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9
      (c_next < 0 →
        xz_checked_validate_index_and_footer_typed buf pos end_v ioff blocks_seen ct flags max_b max_u mt =
          xz_checked_meta_fail_typed mt (-5)) ∧
      (0 ≤ c_next → cnt < 0 →
        xz_checked_validate_index_and_footer_typed buf pos end_v ioff blocks_seen ct flags max_b max_u mt =
          xz_checked_meta_fail_typed mt (-5)) ∧
      (0 ≤ c_next → 0 ≤ cnt → cnt > max_b →
        xz_checked_validate_index_and_footer_typed buf pos end_v ioff blocks_seen ct flags max_b max_u mt =
          xz_checked_meta_fail_typed mt (-6)) ∧
      (0 ≤ c_next → 0 ≤ cnt → cnt ≤ max_b → cnt ≠ blocks_seen →
        xz_checked_validate_index_and_footer_typed buf pos end_v ioff blocks_seen ct flags max_b max_u mt =
          xz_checked_meta_fail_typed mt (-9)) ∧
      (0 ≤ c_next → (hcnt : 0 ≤ cnt) → cnt ≤ max_b → cnt = blocks_seen →
        let avail := ioff - (pos + 12)
        let m1 := xz_checked_scan_index_records_typed buf c_next end_v cnt avail 0 0 max_u mt (by omega)
        let rec_end := xz_checked_xz_meta_rc_typed m1
        0 ≤ rec_end →
        let ipad := xz_checked_pad4_len_typed (rec_end - ioff)
        let crc_pos := rec_end + ipad
        let foff := crc_pos + 4
        ((foff > end_v ∨
          xz_checked_zeros_ok_p_typed buf rec_end crc_pos = false ∨
          xz_checked_xz_crc32_typed buf ioff (crc_pos - ioff) ≠ xz_checked_get_le32_typed buf crc_pos) →
         xz_checked_validate_index_and_footer_typed buf pos end_v ioff blocks_seen ct flags max_b max_u mt =
           xz_checked_meta_fail_typed m1 (-5)))) := by
  refine ⟨?_, ?_⟩
  · intro hne0
    unfold xz_checked_validate_index_and_footer_typed
    simp only [decide_eq_false hne0, Bool.not_false, ↓reduceDIte]
  · intro h0; dsimp only
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · intro hlt
      unfold xz_checked_validate_index_and_footer_typed; dsimp only
      simp only [h0, decide_true, Bool.not_true, Bool.false_eq_true, hlt, ↓reduceDIte]
    · intro hge hlt
      unfold xz_checked_validate_index_and_footer_typed; dsimp only
      simp only [h0, decide_true, Bool.not_true, Bool.false_eq_true,
                 show ¬ (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9 < 0) by omega,
                 hlt, ↓reduceDIte]
    · intro hge hcnt hgt
      unfold xz_checked_validate_index_and_footer_typed; dsimp only
      simp only [h0, decide_true, Bool.not_true, Bool.false_eq_true,
                 show ¬ (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9 < 0) by omega,
                 show ¬ (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9 < 0) by omega,
                 hgt, ↓reduceDIte]
    · intro hge hcnt hle hne
      unfold xz_checked_validate_index_and_footer_typed; dsimp only
      simp only [h0, decide_true, Bool.not_true, Bool.false_eq_true,
                 show ¬ (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9 < 0) by omega,
                 show ¬ (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9 < 0) by omega,
                 show ¬ (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9 > max_b) by omega,
                 decide_eq_false hne, Bool.not_false, ↓reduceDIte]
    · intro hge hcnt hle heq; try dsimp only
      intro hrec; try dsimp only
      intro hbad
      unfold xz_checked_validate_index_and_footer_typed; dsimp only
      have hrec_not_lt : ¬ (xz_checked_xz_meta_rc_typed
          (xz_checked_scan_index_records_typed buf
            (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v
            (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9)
            (ioff - (pos + 12)) 0 0 max_u mt (by omega)) < 0) := by omega
      simp only [h0, show decide (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9 = blocks_seen) = true from decide_eq_true heq,
                 decide_true, Bool.not_true, Bool.false_eq_true,
                 show ¬ (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9 < 0) by omega,
                 show ¬ (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9 < 0) by omega,
                 show ¬ (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9 > max_b) by omega,
                 hrec_not_lt, ↓reduceDIte]
      rcases hbad with hgt | hpad | hcrc
      · simp only [hgt, ↓reduceDIte]
      · by_cases egt : xz_checked_xz_meta_rc_typed (xz_checked_scan_index_records_typed buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega)) + xz_checked_pad4_len_typed (xz_checked_xz_meta_rc_typed (xz_checked_scan_index_records_typed buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega)) - ioff) + 4 > end_v
        · simp only [egt, ↓reduceDIte]
        · simp only [egt, hpad, Bool.not_false, ↓reduceDIte]
      · by_cases egt : xz_checked_xz_meta_rc_typed (xz_checked_scan_index_records_typed buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega)) + xz_checked_pad4_len_typed (xz_checked_xz_meta_rc_typed (xz_checked_scan_index_records_typed buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega)) - ioff) + 4 > end_v
        · simp only [egt, ↓reduceDIte]
        · by_cases ep : xz_checked_zeros_ok_p_typed buf (xz_checked_xz_meta_rc_typed (xz_checked_scan_index_records_typed buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega))) (xz_checked_xz_meta_rc_typed (xz_checked_scan_index_records_typed buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega)) + xz_checked_pad4_len_typed (xz_checked_xz_meta_rc_typed (xz_checked_scan_index_records_typed buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega)) - ioff)) = true
          · simp only [egt, ep, Bool.not_true, Bool.false_eq_true, decide_eq_false hcrc, Bool.not_false, ↓reduceDIte]
          · simp only [egt, Bool.eq_false_iff.mpr ep, Bool.not_false, ↓reduceDIte]

/-- Universal Theorem 10: `scan-index-records` enforces Index VLI syntax (`-5`), block
    `unpadded_size >= 5` and `<= avail` (`-6`), overflow-safe padded sum & uncompressed-size
    bomb caps (`pad_sz > avail - sum_pad` or `unc > max_u - tot_u` -> `-6`), and exact final
    padded sum equality `sum_pad = avail` (`-6`), writing `meta[0] = cur` and `meta[3] = tot_u`
    at termination. -/
theorem xz_index_records_bomb_caps_and_overflow_safety_universal
    (buf mt : List Int) (cur crc_pos rem avail sum_pad tot_u max_u : Int) (hrem : rem ≥ 0) :
    (rem = 0 →
      (sum_pad ≠ avail →
        xz_checked_scan_index_records_typed buf cur crc_pos 0 avail sum_pad tot_u max_u mt (by omega) =
          xz_checked_meta_fail_typed mt (-6)) ∧
      (sum_pad = avail →
        xz_checked_scan_index_records_typed buf cur crc_pos 0 avail sum_pad tot_u max_u mt (by omega) =
          xz_checked_put_i64_typed (xz_checked_put_i64_typed mt 0 cur) 3 tot_u)) ∧
    (0 < rem →
      let n1 := xz_checked_vli_next_typed buf cur crc_pos 0 9
      let unp := xz_checked_vli_val_typed buf cur crc_pos 0 0 0 9
      let n2 := xz_checked_vli_next_typed buf n1 crc_pos 0 9
      let unc := xz_checked_vli_val_typed buf n1 crc_pos 0 0 0 9
      ((n1 < 0 ∨ n2 < 0) →
        xz_checked_scan_index_records_typed buf cur crc_pos rem avail sum_pad tot_u max_u mt hrem =
          xz_checked_meta_fail_typed mt (-5)) ∧
      (0 ≤ n1 → 0 ≤ n2 →
        (unp < 5 ∨ unp > avail ∨
         unp + xz_checked_pad4_len_typed unp > avail - sum_pad ∨
         unc > max_u - tot_u) →
        xz_checked_scan_index_records_typed buf cur crc_pos rem avail sum_pad tot_u max_u mt hrem =
          xz_checked_meta_fail_typed mt (-6))) := by
  refine ⟨?_, ?_⟩
  · intro hr0; subst hr0
    refine ⟨?_, ?_⟩
    · intro hne
      unfold xz_checked_scan_index_records_typed
      simp only [show (0 : Int) ≤ 0 by omega, decide_eq_false hne, Bool.not_false, ↓reduceDIte]
    · intro heq
      unfold xz_checked_scan_index_records_typed
      simp only [show (0 : Int) ≤ 0 by omega, heq, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  · intro hrpos; dsimp only
    refine ⟨?_, ?_⟩
    · intro hbad
      unfold xz_checked_scan_index_records_typed; dsimp only
      simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
      rcases hbad with hn1 | hn2
      · simp only [hn1, ↓reduceDIte]
      · by_cases e1 : xz_checked_vli_next_typed buf cur crc_pos 0 9 < 0
        · simp only [e1, ↓reduceDIte]
        · simp only [e1, hn2, ↓reduceDIte]
    · intro hn1 hn2 hbomb
      unfold xz_checked_scan_index_records_typed; dsimp only
      simp only [show ¬ (rem ≤ 0) by omega,
                 show ¬ (xz_checked_vli_next_typed buf cur crc_pos 0 9 < 0) by omega,
                 show ¬ (xz_checked_vli_next_typed buf (xz_checked_vli_next_typed buf cur crc_pos 0 9) crc_pos 0 9 < 0) by omega,
                 ↓reduceDIte]
      rcases hbomb with hlo | hhi | hpad | hunc
      · simp only [decide_eq_true hlo, Bool.true_or, ↓reduceDIte]
      · simp only [decide_eq_true hhi, Bool.or_true, ↓reduceDIte]
      · by_cases e1 : xz_checked_vli_val_typed buf cur crc_pos 0 0 0 9 < 5
        · simp only [decide_eq_true e1, Bool.true_or, ↓reduceDIte]
        · by_cases e2 : xz_checked_vli_val_typed buf cur crc_pos 0 0 0 9 > avail
          · simp only [decide_eq_false e1, decide_eq_true e2, Bool.or_true, ↓reduceDIte]
          · simp only [decide_eq_false e1, decide_eq_false e2, Bool.false_or, Bool.false_eq_true,
                       decide_eq_true hpad, Bool.true_or, ↓reduceDIte]
      · by_cases e1 : xz_checked_vli_val_typed buf cur crc_pos 0 0 0 9 < 5
        · simp only [decide_eq_true e1, Bool.true_or, ↓reduceDIte]
        · by_cases e2 : xz_checked_vli_val_typed buf cur crc_pos 0 0 0 9 > avail
          · simp only [decide_eq_false e1, decide_eq_true e2, Bool.or_true, ↓reduceDIte]
          · simp only [decide_eq_false e1, decide_eq_false e2, Bool.false_or, Bool.false_eq_true,
                       decide_eq_true hunc, Bool.or_true, ↓reduceDIte]

/-- Universal Theorem 11: Forward block walker (`scan-blocks-fwd`) and `validate-block-fwd`
    enforce missing Index (`-4`), `blocks_seen >= max-blocks` (`-6`), Block Header size == 0,
    `hsz = (b0 + 1) * 4 > end - bcur`, **Block Header CRC-32 mismatch**, and reserved Block
    Flags bits `0x3C` (`bf & 60 != 0`) with `-7`. -/
theorem xz_block_header_size_flags_crc32_and_pad_universal
    (buf mt : List Int) (bcur end_v check_sz flags max_dict rem_u p blocks_seen tot_u max_b max_u rem : Int)
    (hrem : rem ≥ 0) :
    let b0 := xz_checked_get_u8_typed buf bcur
    let hsz := (b0 + 1) * 4
    let hcrc := bcur + (hsz - 4)
    ((b0 = 0 ∨ hsz > end_v - bcur ∨
      xz_checked_xz_crc32_typed buf bcur (hsz - 4) ≠ xz_checked_get_le32_typed buf hcrc) →
      xz_checked_validate_block_fwd_typed buf bcur end_v check_sz flags max_dict rem_u mt =
        xz_checked_meta_fail_typed mt (-7)) ∧
    (b0 ≠ 0 → hsz ≤ end_v - bcur →
     xz_checked_xz_crc32_typed buf bcur (hsz - 4) = xz_checked_get_le32_typed buf hcrc →
     aFxAndInt (xz_checked_get_u8_typed buf (bcur + 1)) 60 ≠ 0 →
      xz_checked_validate_block_fwd_typed buf bcur end_v check_sz flags max_dict rem_u mt =
        xz_checked_meta_fail_typed mt (-7)) ∧
    ((rem = 0 ∨ p ≥ end_v) →
      xz_checked_scan_blocks_fwd_typed buf p end_v blocks_seen tot_u max_b max_u check_sz flags max_dict rem mt hrem =
        xz_checked_meta_fail_typed mt (-4)) ∧
    (0 < rem → p < end_v → xz_checked_get_u8_typed buf p = 0 →
      xz_checked_scan_blocks_fwd_typed buf p end_v blocks_seen tot_u max_b max_u check_sz flags max_dict rem mt hrem =
        xz_checked_put_i64_typed (xz_checked_put_i64_typed (xz_checked_put_i64_typed mt 0 p) 2 blocks_seen) 3 tot_u) ∧
    (0 < rem → p < end_v → xz_checked_get_u8_typed buf p ≠ 0 → blocks_seen ≥ max_b →
      xz_checked_scan_blocks_fwd_typed buf p end_v blocks_seen tot_u max_b max_u check_sz flags max_dict rem mt hrem =
        xz_checked_meta_fail_typed mt (-6)) := by
  dsimp only
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold xz_checked_validate_block_fwd_typed; dsimp only
    rcases hbad with hb0 | hgt | hcrc
    · simp only [hb0, ↓reduceDIte]
    · by_cases eb0 : xz_checked_get_u8_typed buf bcur = 0
      · simp only [eb0, ↓reduceDIte]
      · simp only [eb0, hgt, ↓reduceDIte]
    · by_cases eb0 : xz_checked_get_u8_typed buf bcur = 0
      · simp only [eb0, ↓reduceDIte]
      · by_cases egt : (xz_checked_get_u8_typed buf bcur + 1) * 4 > end_v - bcur
        · simp only [eb0, egt, ↓reduceDIte]
        · simp only [eb0, egt, decide_eq_false hcrc, Bool.not_false, ↓reduceDIte]
  · intro hb0 hle hcrc hres
    unfold xz_checked_validate_block_fwd_typed; dsimp only
    simp only [hb0, show ¬ ((xz_checked_get_u8_typed buf bcur + 1) * 4 > end_v - bcur) by omega,
               hcrc, decide_true, Bool.not_true, Bool.false_eq_true,
               decide_eq_false hres, Bool.not_false, ↓reduceDIte]
  · intro hstop
    unfold xz_checked_scan_blocks_fwd_typed
    rcases hstop with hr0 | hge
    · simp only [show rem ≤ 0 by omega, ↓reduceDIte]
    · by_cases er : rem ≤ 0
      · simp only [er, ↓reduceDIte]
      · simp only [er, hge, ↓reduceDIte]
  · intro hpos hlt h0
    unfold xz_checked_scan_blocks_fwd_typed
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (p ≥ end_v) by omega, h0, ↓reduceDIte]
  · intro hpos hlt hne0 hge
    unfold xz_checked_scan_blocks_fwd_typed
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (p ≥ end_v) by omega, hne0, hge, ↓reduceDIte]

/-- Universal Theorem 12: `xz-dict-size` matches XZ v1.0.4 s5.3.1 exactly: returns `-1` iff
    `prop < 0 ∨ prop > 40`, returns `4294967295` (`2^32 - 1`) for `prop = 40`, returns `4096`
    for `prop = 0`, and satisfies `4096 <= xz-dict-size prop <= 4294967295` for all `0 <= prop <= 40`. -/
theorem xz_dict_size_exact_and_bounds_universal (prop : Int) :
    ((prop < 0 ∨ prop > 40) → xz_checked_xz_dict_size_typed prop = -1) ∧
    (xz_checked_xz_dict_size_typed 0 = 4096) ∧
    (xz_checked_xz_dict_size_typed 40 = 4294967295) ∧
    (0 ≤ prop → prop ≤ 40 →
      4096 ≤ xz_checked_xz_dict_size_typed prop ∧ xz_checked_xz_dict_size_typed prop ≤ 4294967295) := by
  refine ⟨?_, by decide, by decide, ?_⟩
  · intro hbad
    unfold xz_checked_xz_dict_size_typed
    rcases hbad with hlo | hhi
    · simp only [decide_eq_true hlo, Bool.true_or, ↓reduceDIte]
    · simp only [decide_eq_true hhi, Bool.or_true, ↓reduceDIte]
  · intro hp0 hp40
    have hfin : ∀ k : Fin 41,
        4096 ≤ xz_checked_xz_dict_size_typed (k.val : Int) ∧
        xz_checked_xz_dict_size_typed (k.val : Int) ≤ 4294967295 := by decide
    have hk := hfin ⟨prop.toNat, by omega⟩
    have hcast : ((prop.toNat : Nat) : Int) = prop := Int.toNat_of_nonneg hp0
    simpa [hcast] using hk

/-- Universal Theorem 13: Filter Chain anti-CVE enforcement (`-8`): `bcj-offset-aligned?`
    enforces XZ v1.0.4 s5.3.2 start_offset alignment (x86 any, ARMThumb 2B, PPC/ARM/SPARC 4B,
    IA64 16B) and rejects XZ 5.4+ ARM64 (`0x0A`) and RISC-V (`0x0B`); `validate-prefilter`
    allows Delta (`0x03`, `plen = 1`) EVEN when `FLAG-FORBID-BCJ` (`flags & 4 != 0`) is set
    while rejecting BCJ (`0x04..0x09`) under `FLAG-FORBID-BCJ`, unaligned BCJ `plen = 4`
    start offsets, and unknown filter IDs with `-8`; `validate-lzma2-final` requires final
    LZMA2 (`0x21 = 33`), `props_len = 1`, valid dict prop (`0..40`), and
    **`dict_size <= max-dict-bytes`**; and `validate-filters` enforces 1..4 filters ending in LZMA2. -/
theorem xz_filter_chain_lzma2_dict_bomb_and_forbid_bcj_universal
    (buf mt : List Int) (cur hdr_crc flags max_dict max_d has_b fseen off : Int) :
    (xz_checked_bcj_offset_aligned_p_typed 4 off = true ∧
     (xz_checked_bcj_offset_aligned_p_typed 8 off = decide (aFxAndInt off 1 = 0)) ∧
     (xz_checked_bcj_offset_aligned_p_typed 6 off = decide (aFxAndInt off 15 = 0)) ∧
     (xz_checked_bcj_offset_aligned_p_typed 5 off = decide (aFxAndInt off 3 = 0)) ∧
     (xz_checked_bcj_offset_aligned_p_typed 7 off = decide (aFxAndInt off 3 = 0)) ∧
     (xz_checked_bcj_offset_aligned_p_typed 9 off = decide (aFxAndInt off 3 = 0)) ∧
     xz_checked_bcj_offset_aligned_p_typed 10 off = false ∧
     xz_checked_bcj_offset_aligned_p_typed 11 off = false) ∧
    (let fn := xz_checked_vli_next_typed buf cur hdr_crc 0 9
     let fid := xz_checked_vli_val_typed buf cur hdr_crc 0 0 0 9
     let pn := xz_checked_vli_next_typed buf fn hdr_crc 0 9
     let plen := xz_checked_vli_val_typed buf fn hdr_crc 0 0 0 9
     (0 ≤ fn → 0 ≤ pn →
       ((plen ≤ hdr_crc - pn → fid = 3 → plen = 1 →
          xz_checked_validate_prefilter_typed buf cur hdr_crc flags = (pn + 1) * 4 + 1) ∧
        (4 ≤ fid → fid ≤ 9 → aFxAndInt flags 4 ≠ 0 →
          xz_checked_validate_prefilter_typed buf cur hdr_crc flags = -8) ∧
        (4 ≤ fid → fid ≤ 9 → plen = 4 →
         xz_checked_bcj_offset_aligned_p_typed fid (xz_checked_get_le32_typed buf pn) = false →
          xz_checked_validate_prefilter_typed buf cur hdr_crc flags = -8) ∧
        ((plen > hdr_crc - pn ∨
          (¬ (fid = 3 ∧ plen = 1) ∧ ¬ (4 ≤ fid ∧ fid ≤ 9 ∧ (plen = 0 ∨ plen = 4)))) →
          xz_checked_validate_prefilter_typed buf cur hdr_crc flags = -8)))) ∧
    (let fn := xz_checked_vli_next_typed buf cur hdr_crc 0 9
     let fid := xz_checked_vli_val_typed buf cur hdr_crc 0 0 0 9
     let pn := xz_checked_vli_next_typed buf fn hdr_crc 0 9
     let plen := xz_checked_vli_val_typed buf fn hdr_crc 0 0 0 9
     let dsz := xz_checked_xz_dict_size_typed (xz_checked_get_u8_typed buf pn)
     ((fn < 0 ∨ pn < 0 ∨ fid ≠ 33 ∨ plen ≠ 1 ∨ 1 > hdr_crc - pn ∨ dsz < 0 ∨ dsz > max_dict) →
       xz_checked_validate_lzma2_final_typed buf cur hdr_crc max_dict max_d has_b fseen mt =
         xz_checked_meta_fail_typed mt (-8))) ∧
    (xz_checked_validate_filters_typed buf cur hdr_crc 1 flags max_dict max_d has_b fseen mt =
      xz_checked_validate_lzma2_final_typed buf cur hdr_crc max_dict max_d has_b fseen mt) ∧
    (∀ num_f : Int, num_f ≠ 1 →
      xz_checked_validate_prefilter_typed buf cur hdr_crc flags < 0 →
      xz_checked_validate_filters_typed buf cur hdr_crc num_f flags max_dict max_d has_b fseen mt =
        xz_checked_meta_fail_typed mt (-8)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · refine ⟨by unfold xz_checked_bcj_offset_aligned_p_typed; rfl,
            by unfold xz_checked_bcj_offset_aligned_p_typed; simp,
            by unfold xz_checked_bcj_offset_aligned_p_typed; simp,
            by unfold xz_checked_bcj_offset_aligned_p_typed; simp,
            by unfold xz_checked_bcj_offset_aligned_p_typed; simp,
            by unfold xz_checked_bcj_offset_aligned_p_typed; simp,
            by unfold xz_checked_bcj_offset_aligned_p_typed; simp,
            by unfold xz_checked_bcj_offset_aligned_p_typed; simp⟩
  · dsimp only
    intro hfn hpn
    refine ⟨?_, ?_, ?_, ?_⟩
    · intro hle hfid hplen
      unfold xz_checked_validate_prefilter_typed; dsimp only
      simp only [show ¬ (xz_checked_vli_next_typed buf cur hdr_crc 0 9 < 0) by omega,
                 show ¬ (xz_checked_vli_next_typed buf (xz_checked_vli_next_typed buf cur hdr_crc 0 9) hdr_crc 0 9 < 0) by omega,
                 hfid, hplen,
                 show ¬ ((1 : Int) > hdr_crc - xz_checked_vli_next_typed buf (xz_checked_vli_next_typed buf cur hdr_crc 0 9) hdr_crc 0 9) by omega,
                 decide_true, Bool.and_self, ↓reduceDIte]
    · intro h4 h9 hforbid
      unfold xz_checked_validate_prefilter_typed; dsimp only
      simp only [show ¬ (xz_checked_vli_next_typed buf cur hdr_crc 0 9 < 0) by omega,
                 show ¬ (xz_checked_vli_next_typed buf (xz_checked_vli_next_typed buf cur hdr_crc 0 9) hdr_crc 0 9 < 0) by omega,
                 ↓reduceDIte]
      by_cases egt : xz_checked_vli_val_typed buf (xz_checked_vli_next_typed buf cur hdr_crc 0 9) hdr_crc 0 0 0 9 > hdr_crc - xz_checked_vli_next_typed buf (xz_checked_vli_next_typed buf cur hdr_crc 0 9) hdr_crc 0 9
      · simp only [egt, ↓reduceDIte]
      · simp only [egt, show ¬ (xz_checked_vli_val_typed buf cur hdr_crc 0 0 0 9 = 3) by omega,
                   show xz_checked_vli_val_typed buf cur hdr_crc 0 0 0 9 ≥ 4 by omega,
                   show xz_checked_vli_val_typed buf cur hdr_crc 0 0 0 9 ≤ 9 by omega,
                   decide_false, decide_true, Bool.false_and, Bool.and_self, Bool.false_eq_true,
                   decide_eq_false hforbid, Bool.not_false, ↓reduceDIte]
    · intro h4 h9 hplen halign
      unfold xz_checked_validate_prefilter_typed; dsimp only
      simp only [show ¬ (xz_checked_vli_next_typed buf cur hdr_crc 0 9 < 0) by omega,
                 show ¬ (xz_checked_vli_next_typed buf (xz_checked_vli_next_typed buf cur hdr_crc 0 9) hdr_crc 0 9 < 0) by omega,
                 ↓reduceDIte]
      by_cases egt : xz_checked_vli_val_typed buf (xz_checked_vli_next_typed buf cur hdr_crc 0 9) hdr_crc 0 0 0 9 > hdr_crc - xz_checked_vli_next_typed buf (xz_checked_vli_next_typed buf cur hdr_crc 0 9) hdr_crc 0 9
      · simp only [egt, ↓reduceDIte]
      · simp only [egt, show ¬ (xz_checked_vli_val_typed buf cur hdr_crc 0 0 0 9 = 3) by omega,
                   show xz_checked_vli_val_typed buf cur hdr_crc 0 0 0 9 ≥ 4 by omega,
                   show xz_checked_vli_val_typed buf cur hdr_crc 0 0 0 9 ≤ 9 by omega,
                   hplen, decide_false, decide_true, Bool.false_and, Bool.and_self, Bool.false_eq_true, ↓reduceDIte]
        split
        · rfl
        · simp only [show ¬ ((4 : Int) = 0) by omega, halign, Bool.false_eq_true, ↓reduceDIte, dite_eq_ite, ite_self]
    · intro hbad
      unfold xz_checked_validate_prefilter_typed; dsimp only
      simp only [show ¬ (xz_checked_vli_next_typed buf cur hdr_crc 0 9 < 0) by omega,
                 show ¬ (xz_checked_vli_next_typed buf (xz_checked_vli_next_typed buf cur hdr_crc 0 9) hdr_crc 0 9 < 0) by omega,
                 ↓reduceDIte]
      rcases hbad with hgt | ⟨hndelta, hnbcj⟩
      · simp only [hgt, ↓reduceDIte]
      · by_cases egt : xz_checked_vli_val_typed buf (xz_checked_vli_next_typed buf cur hdr_crc 0 9) hdr_crc 0 0 0 9 > hdr_crc - xz_checked_vli_next_typed buf (xz_checked_vli_next_typed buf cur hdr_crc 0 9) hdr_crc 0 9
        · simp only [egt, ↓reduceDIte]
        · simp only [egt, ↓reduceDIte]
          have hd : ((decide (xz_checked_vli_val_typed buf cur hdr_crc 0 0 0 9 = 3)) &&
                     (decide (xz_checked_vli_val_typed buf (xz_checked_vli_next_typed buf cur hdr_crc 0 9) hdr_crc 0 0 0 9 = 1))) = false := by
            simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
            by_cases h3 : xz_checked_vli_val_typed buf cur hdr_crc 0 0 0 9 = 3
            · right; intro h1; exact hndelta ⟨h3, h1⟩
            · left; exact h3
          simp only [hd, Bool.false_eq_true, ↓reduceDIte]
          by_cases hbcj : (decide (xz_checked_vli_val_typed buf cur hdr_crc 0 0 0 9 ≥ 4) &&
                           decide (xz_checked_vli_val_typed buf cur hdr_crc 0 0 0 9 ≤ 9)) = true
          · simp only [hbcj, ↓reduceDIte]
            simp only [Bool.and_eq_true, decide_eq_true_eq] at hbcj
            have hp0 : xz_checked_vli_val_typed buf (xz_checked_vli_next_typed buf cur hdr_crc 0 9) hdr_crc 0 0 0 9 ≠ 0 :=
              fun h0 => hnbcj ⟨by omega, hbcj.2, Or.inl h0⟩
            have hp4 : xz_checked_vli_val_typed buf (xz_checked_vli_next_typed buf cur hdr_crc 0 9) hdr_crc 0 0 0 9 ≠ 4 :=
              fun h4 => hnbcj ⟨by omega, hbcj.2, Or.inr h4⟩
            split
            · rfl
            · simp only [hp0, hp4, Bool.false_eq_true, ↓reduceDIte]
          · simp only [Bool.eq_false_iff.mpr hbcj, Bool.false_eq_true, ↓reduceDIte]
  · dsimp only
    intro hbad
    unfold xz_checked_validate_lzma2_final_typed; dsimp only
    by_cases efn : xz_checked_vli_next_typed buf cur hdr_crc 0 9 < 0
    · simp only [efn, ↓reduceDIte]
    · simp only [efn, ↓reduceDIte]
      by_cases epn : xz_checked_vli_next_typed buf (xz_checked_vli_next_typed buf cur hdr_crc 0 9) hdr_crc 0 9 < 0
      · simp only [epn, ↓reduceDIte]
      · simp only [epn, ↓reduceDIte]
        rcases hbad with hfn | hpn | hfid | hplen | htrunc | hdsz0 | hdsz1
        · omega
        · omega
        · simp only [decide_eq_false hfid, Bool.not_false, Bool.true_or, ↓reduceDIte]
        · simp only [decide_eq_false hplen, Bool.not_false, Bool.or_true, Bool.true_or, ↓reduceDIte]
        · simp only [decide_eq_true htrunc, Bool.or_true, ↓reduceDIte]
        · split <;> try rfl
          simp only [decide_eq_true hdsz0, Bool.true_or, ↓reduceDIte]
        · split <;> try rfl
          simp only [decide_eq_true hdsz1, Bool.or_true, ↓reduceDIte]
  · unfold xz_checked_validate_filters_typed; simp only [↓reduceDIte]
  · intro num_f hne hpre
    unfold xz_checked_validate_filters_typed; dsimp only
    simp only [hne, hpre, ↓reduceDIte]

/-- Universal Theorem 14: Block/LZMA2 size cross-check, tail bounds, and non-zero Block
    padding are rejected with `-9` by `validate-block-fwd` (whenever `bpad + check_sz > end - dend`
    or Block padding bytes `[dend, dend + bpad)` are non-zero), and when valid `validate-block-fwd`
    advances `meta[0] = dend + (bpad + check_sz)`. -/
theorem xz_block_index_desync_and_block_pad_universal
    (buf mt : List Int) (bcur end_v check_sz flags max_dict rem_u : Int)
    (hbcur : 0 ≤ bcur)
    (hb0 : xz_checked_get_u8_typed buf bcur ≠ 0)
    (hhsz : (xz_checked_get_u8_typed buf bcur + 1) * 4 ≤ end_v - bcur)
    (hhcrc : xz_checked_xz_crc32_typed buf bcur ((xz_checked_get_u8_typed buf bcur + 1) * 4 - 4) =
      xz_checked_get_le32_typed buf (bcur + ((xz_checked_get_u8_typed buf bcur + 1) * 4 - 4)))
    (hres : aFxAndInt (xz_checked_get_u8_typed buf (bcur + 1)) 60 = 0)
    (hno_c : aFxAndInt (xz_checked_get_u8_typed buf (bcur + 1)) 64 = 0)
    (hno_u : aFxAndInt (xz_checked_get_u8_typed buf (bcur + 1)) 128 = 0) :
    let hsz := (xz_checked_get_u8_typed buf bcur + 1) * 4
    let hcrc := bcur + (hsz - 4)
    let num_f := aFxAndInt (xz_checked_get_u8_typed buf (bcur + 1)) 3 + 1
    let fseen := aFxOrInt (xz_checked_get_i64_typed mt 9) (aFxAddInt 0 0)
    let m1 := xz_checked_validate_filters_typed buf (bcur + 2) hcrc num_f flags max_dict
                (xz_checked_get_i64_typed mt 4) (xz_checked_get_i64_typed mt 8) fseen mt
    let dstart := bcur + hsz
    let m2 := xz_checked_scan_lzma2_from_typed buf dstart end_v rem_u m1
    let dend := xz_checked_xz_meta_rc_typed m2
    let comp_len := dend - dstart
    let bpad := xz_checked_pad4_len_typed (hsz + comp_len)
    let tail_sz := bpad + check_sz
    0 ≤ xz_checked_xz_meta_rc_typed m1 →
    xz_checked_zeros_ok_p_typed buf (xz_checked_xz_meta_rc_typed m1) hcrc = true →
    0 ≤ dend →
    ((tail_sz > end_v - dend ∨
      xz_checked_zeros_ok_p_typed buf dend (dend + bpad) = false) →
      xz_checked_validate_block_fwd_typed buf bcur end_v check_sz flags max_dict rem_u mt =
        xz_checked_meta_fail_typed m2 (-9)) ∧
    (tail_sz ≤ end_v - dend →
     xz_checked_zeros_ok_p_typed buf dend (dend + bpad) = true →
      xz_checked_validate_block_fwd_typed buf bcur end_v check_sz flags max_dict rem_u mt =
        xz_checked_put_i64_typed m2 0 (dend + tail_sz)) := by
  dsimp only
  intro hfend hhpad hdend
  have hnotneg : ¬ (bcur + 2 < 0) := by omega
  have hfend' := Int.not_lt.mpr hfend
  have hdend' := Int.not_lt.mpr hdend
  refine ⟨?_, ?_⟩
  · intro hbad
    unfold xz_checked_validate_block_fwd_typed; dsimp only
    simp only [hb0, show ¬ ((xz_checked_get_u8_typed buf bcur + 1) * 4 > end_v - bcur) by omega,
               hhcrc, hres, hno_c, hno_u, decide_true, decide_false, Bool.not_true, Bool.false_eq_true,
               Bool.false_and, Bool.or_false, hnotneg, ↓reduceDIte,
               hfend', hhpad, hdend']
    rcases hbad with htail | hbpad
    · simp only [htail, ↓reduceDIte]
    · by_cases etail : xz_checked_pad4_len_typed ((xz_checked_get_u8_typed buf bcur + 1) * 4 + (xz_checked_xz_meta_rc_typed (xz_checked_scan_lzma2_from_typed buf (bcur + (xz_checked_get_u8_typed buf bcur + 1) * 4) end_v rem_u (xz_checked_validate_filters_typed buf (bcur + 2) (bcur + ((xz_checked_get_u8_typed buf bcur + 1) * 4 - 4)) (aFxAndInt (xz_checked_get_u8_typed buf (bcur + 1)) 3 + 1) flags max_dict (xz_checked_get_i64_typed mt 4) (xz_checked_get_i64_typed mt 8) (aFxOrInt (xz_checked_get_i64_typed mt 9) (aFxAddInt 0 0)) mt)) - (bcur + (xz_checked_get_u8_typed buf bcur + 1) * 4))) + check_sz > end_v - xz_checked_xz_meta_rc_typed (xz_checked_scan_lzma2_from_typed buf (bcur + (xz_checked_get_u8_typed buf bcur + 1) * 4) end_v rem_u (xz_checked_validate_filters_typed buf (bcur + 2) (bcur + ((xz_checked_get_u8_typed buf bcur + 1) * 4 - 4)) (aFxAndInt (xz_checked_get_u8_typed buf (bcur + 1)) 3 + 1) flags max_dict (xz_checked_get_i64_typed mt 4) (xz_checked_get_i64_typed mt 8) (aFxOrInt (xz_checked_get_i64_typed mt 9) (aFxAddInt 0 0)) mt))
      · simp only [etail, ↓reduceDIte]
      · simp only [etail, hbpad, Bool.not_false, ↓reduceDIte]
  · intro htail hbpad
    unfold xz_checked_validate_block_fwd_typed; dsimp only
    simp only [hb0, show ¬ ((xz_checked_get_u8_typed buf bcur + 1) * 4 > end_v - bcur) by omega,
               hhcrc, hres, hno_c, hno_u, decide_true, decide_false, Bool.not_true, Bool.false_eq_true,
               Bool.false_and, Bool.or_false, hnotneg, ↓reduceDIte,
               hfend', hhpad, hdend',
               show ¬ (xz_checked_pad4_len_typed ((xz_checked_get_u8_typed buf bcur + 1) * 4 + (xz_checked_xz_meta_rc_typed (xz_checked_scan_lzma2_from_typed buf (bcur + (xz_checked_get_u8_typed buf bcur + 1) * 4) end_v rem_u (xz_checked_validate_filters_typed buf (bcur + 2) (bcur + ((xz_checked_get_u8_typed buf bcur + 1) * 4 - 4)) (aFxAndInt (xz_checked_get_u8_typed buf (bcur + 1)) 3 + 1) flags max_dict (xz_checked_get_i64_typed mt 4) (xz_checked_get_i64_typed mt 8) (aFxOrInt (xz_checked_get_i64_typed mt 9) (aFxAddInt 0 0)) mt)) - (bcur + (xz_checked_get_u8_typed buf bcur + 1) * 4))) + check_sz > end_v - xz_checked_xz_meta_rc_typed (xz_checked_scan_lzma2_from_typed buf (bcur + (xz_checked_get_u8_typed buf bcur + 1) * 4) end_v rem_u (xz_checked_validate_filters_typed buf (bcur + 2) (bcur + ((xz_checked_get_u8_typed buf bcur + 1) * 4 - 4)) (aFxAndInt (xz_checked_get_u8_typed buf (bcur + 1)) 3 + 1) flags max_dict (xz_checked_get_i64_typed mt 4) (xz_checked_get_i64_typed mt 8) (aFxOrInt (xz_checked_get_i64_typed mt 9) (aFxAddInt 0 0)) mt))) by omega,
               hbpad]

/-- Universal Theorem 15: Algebraic IEEE CRC-32 step & range invariant: `crc32-step-byte`
    maps any 32-bit state `0 <= c < 2^32` and arbitrary byte `b` to a 32-bit state
    `0 <= crc32-step-byte c b < 2^32`, and `xz-crc32 buf pos clen` returns `-1` on invalid
    span and always lies in `[0, 2^32)` on any valid span. -/
theorem xz_crc32_step_and_range_universal (buf : List Int) (c b pos clen : Int) :
    (0 ≤ c → c < 4294967296 →
      0 ≤ xz_checked_crc32_step_byte_typed c b ∧ xz_checked_crc32_step_byte_typed c b < 4294967296) ∧
    (xz_checked_check_span_typed (aU8VecLenTyped buf) pos clen = false →
      xz_checked_xz_crc32_typed buf pos clen = -1) ∧
    (xz_checked_check_span_typed (aU8VecLenTyped buf) pos clen = true →
      0 ≤ xz_checked_xz_crc32_typed buf pos clen ∧ xz_checked_xz_crc32_typed buf pos clen < 4294967296) := by
  have hstep : ∀ c' b' : Int, 0 ≤ c' → c' < 4294967296 →
      0 ≤ xz_checked_crc32_step_byte_typed c' b' ∧ xz_checked_crc32_step_byte_typed c' b' < 4294967296 := by
    intro c' b' hc0 hc1
    unfold xz_checked_crc32_step_byte_typed; dsimp only
    have hm0 := aFxAndInt_mask_bounds (aFxSubInt 0 (aFxAndInt (aFxAndInt (aFxXorInt c' b') 255) 1)) 1996959894 (by omega) (by omega)
    have hm1 := aFxAndInt_mask_bounds (aFxSubInt 0 (aFxAndInt (aFxShrInt (aFxAndInt (aFxXorInt c' b') 255) 1) 1)) 3993919788 (by omega) (by omega)
    have hm2 := aFxAndInt_mask_bounds (aFxSubInt 0 (aFxAndInt (aFxShrInt (aFxAndInt (aFxXorInt c' b') 255) 2) 1)) 124634137 (by omega) (by omega)
    have hm3 := aFxAndInt_mask_bounds (aFxSubInt 0 (aFxAndInt (aFxShrInt (aFxAndInt (aFxXorInt c' b') 255) 3) 1)) 249268274 (by omega) (by omega)
    have hm4 := aFxAndInt_mask_bounds (aFxSubInt 0 (aFxAndInt (aFxShrInt (aFxAndInt (aFxXorInt c' b') 255) 4) 1)) 498536548 (by omega) (by omega)
    have hm5 := aFxAndInt_mask_bounds (aFxSubInt 0 (aFxAndInt (aFxShrInt (aFxAndInt (aFxXorInt c' b') 255) 5) 1)) 997073096 (by omega) (by omega)
    have hm6 := aFxAndInt_mask_bounds (aFxSubInt 0 (aFxAndInt (aFxShrInt (aFxAndInt (aFxXorInt c' b') 255) 6) 1)) 1994146192 (by omega) (by omega)
    have hm7 := aFxAndInt_mask_bounds (aFxSubInt 0 (aFxShrInt (aFxAndInt (aFxXorInt c' b') 255) 7)) 3988292384 (by omega) (by omega)
    have h01 := aFxXorInt_u32_bounds _ _ hm0.1 hm0.2 hm1.1 hm1.2
    have h23 := aFxXorInt_u32_bounds _ _ hm2.1 hm2.2 hm3.1 hm3.2
    have h45 := aFxXorInt_u32_bounds _ _ hm4.1 hm4.2 hm5.1 hm5.2
    have h67 := aFxXorInt_u32_bounds _ _ hm6.1 hm6.2 hm7.1 hm7.2
    have ht0 := aFxXorInt_u32_bounds _ _ h01.1 h01.2 h23.1 h23.2
    have ht1 := aFxXorInt_u32_bounds _ _ h45.1 h45.2 h67.1 h67.2
    have ht01 := aFxXorInt_u32_bounds _ _ ht0.1 ht0.2 ht1.1 ht1.2
    have hsh := aFxShrInt_u32_8_bounds c' hc0 hc1
    exact aFxXorInt_u32_bounds _ _ hsh.1 hsh.2 ht01.1 ht01.2
  have hloop : ∀ (i end_v c' rem : Int) (hrem : rem ≥ 0),
      0 ≤ c' → c' < 4294967296 →
      0 ≤ xz_checked_crc32_loop_typed buf i end_v c' rem hrem ∧
      xz_checked_crc32_loop_typed buf i end_v c' rem hrem < 4294967296 := by
    intro i end_v c' rem hrem
    fun_induction xz_checked_crc32_loop_typed buf i end_v c' rem hrem
    · intro hc0 hc1; exact aFxXorInt_u32_bounds _ _ hc0 hc1 (by omega) (by omega)
    · intro hc0 hc1; exact aFxXorInt_u32_bounds _ _ hc0 hc1 (by omega) (by omega)
    · rename_i ih
      intro hc0 hc1
      exact ih (hstep _ _ hc0 hc1).1 (hstep _ _ hc0 hc1).2
  refine ⟨hstep c b, ?_, ?_⟩
  · intro hbad
    unfold xz_checked_xz_crc32_typed
    simp only [hbad, Bool.not_false, ↓reduceDIte]
  · intro hok
    unfold xz_checked_xz_crc32_typed
    simp only [hok, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    exact hloop pos (pos + clen) 4294967295 clen (by
      unfold xz_checked_check_span_typed at hok
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hok; omega) (by omega) (by omega)

/-! ### Private Error-Hygiene & 10-Slot Metadata-Equivalence Lemmas (Theorems 16..17) -/

private def MetaErrClean (mt : List Int) : Prop :=
  xz_checked_xz_meta_rc_typed mt < 0 →
    ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped mt j = -1

private theorem meta_fail_clean (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    MetaErrClean (xz_checked_meta_fail_typed mt e) :=
  fun _ j hj1 hj9 => meta_fail_ref_tail mt e hm j hj1 hj9

private theorem put_i64_rc_not_lt0 (mt : List Int) (v : Int)
    (hm : 10 ≤ aI64VecLenTyped mt) (hv : 0 ≤ v) :
    ¬ (xz_checked_xz_meta_rc_typed (xz_checked_put_i64_typed mt 0 v) < 0) := by
  unfold xz_checked_xz_meta_rc_typed xz_checked_get_i64_typed
  rw [put_i64_len]
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
  rw [put_i64_ref_same mt 0 v (by omega) (by omega)]
  omega

private theorem put_i64_rc_ge0_clean (mt : List Int) (v : Int)
    (hm : 10 ≤ aI64VecLenTyped mt) (hv : 0 ≤ v) :
    MetaErrClean (xz_checked_put_i64_typed mt 0 v) :=
  fun hlt => absurd hlt (put_i64_rc_not_lt0 mt v hm hv)

private theorem put_i64_rc_eq (mt : List Int) (i v : Int)
    (hm : 10 ≤ aI64VecLenTyped mt) (hi : 1 ≤ i) :
    xz_checked_xz_meta_rc_typed (xz_checked_put_i64_typed mt i v) = xz_checked_xz_meta_rc_typed mt := by
  unfold xz_checked_xz_meta_rc_typed xz_checked_get_i64_typed
  rw [put_i64_len]
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
  exact put_i64_ref_ne mt i 0 v (by omega) (by omega)

private theorem vli_next_nonneg_of_ge0 (buf : List Int) (p end_v step rem : Int) (hrem : rem ≥ 0) :
    xz_checked_vli_next_typed buf p end_v step rem hrem < 0 ∨
    0 ≤ xz_checked_vli_next_typed buf p end_v step rem hrem := by
  omega

private theorem scan_stream_pad_ge (buf : List Int) (k end_v rem : Int) (hrem : rem ≥ 0) :
    k ≤ xz_checked_scan_stream_pad_typed buf k end_v rem hrem := by
  fun_induction xz_checked_scan_stream_pad_typed buf k end_v rem hrem
  · omega
  · omega
  · rename_i ih; omega
  · omega

private theorem scan_index_records_hygiene (buf : List Int)
    (cur crc_pos rem avail sum_pad tot_u max_u : Int) (mt : List Int) (hrem : rem ≥ 0)
    (hm : 10 ≤ aI64VecLenTyped mt) (hcur : 0 ≤ cur) :
    aI64VecLenTyped (xz_checked_scan_index_records_typed buf cur crc_pos rem avail sum_pad tot_u max_u mt hrem) =
      aI64VecLenTyped mt ∧
    MetaErrClean (xz_checked_scan_index_records_typed buf cur crc_pos rem avail sum_pad tot_u max_u mt hrem) := by
  induction hn : rem.toNat generalizing cur rem sum_pad tot_u
  · have hle : rem ≤ 0 := by omega
    unfold xz_checked_scan_index_records_typed
    simp only [hle, ↓reduceDIte]
    split
    · exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
    · refine ⟨by rw [put_i64_len, put_i64_len], ?_⟩
      intro hlt
      rw [put_i64_rc_eq _ 3 _ (by rw [put_i64_len]; omega) (by omega)] at hlt
      exact absurd hlt (put_i64_rc_not_lt0 mt cur hm hcur)
  · rename_i k ih
    have hgt : ¬ (rem ≤ 0) := by omega
    unfold xz_checked_scan_index_records_typed
    simp only [hgt, ↓reduceDIte]
    split
    · exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
    · split
      · exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
      · split
        · exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
        · split
          · exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
          · exact ih _ (rem - 1) _ _ (by omega) (by omega) (by omega)

private theorem scan_lzma2_chunks_hygiene (buf : List Int)
    (cur end_v st acc_u rem_u rem : Int) (mt : List Int) (hrem : rem ≥ 0)
    (hm : 10 ≤ aI64VecLenTyped mt) (hcur : 0 ≤ cur) :
    aI64VecLenTyped
        (xz_checked_scan_lzma2_chunks_typed buf cur end_v st acc_u rem_u rem mt hrem) =
      aI64VecLenTyped mt ∧
    MetaErrClean
      (xz_checked_scan_lzma2_chunks_typed buf cur end_v st acc_u rem_u rem mt hrem) := by
  induction hn : rem.toNat generalizing cur st acc_u rem_u rem
  · have hle : rem ≤ 0 := by omega
    unfold xz_checked_scan_lzma2_chunks_typed
    simp only [hle, ↓reduceDIte]
    exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
  · rename_i k ih
    have hgt : ¬ (rem ≤ 0) := by omega
    unfold xz_checked_scan_lzma2_chunks_typed
    simp only [hgt, ↓reduceDIte]
    split
    · exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
    · split
      · refine ⟨by rw [put_i64_len, put_i64_len], ?_⟩
        intro hlt
        rw [put_i64_rc_eq _ 3 _ (by rw [put_i64_len]; exact hm) (by omega)] at hlt
        exact absurd hlt (put_i64_rc_not_lt0 mt (cur + 1) hm (by omega))
      · split
        · exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
        · split
          · exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
          · exact ih _ _ _ _ (rem - 1) (by omega) (by omega) (by omega)

private theorem scan_lzma2_from_hygiene (buf : List Int)
    (dstart end_v rem_u : Int) (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt) (hd : 0 ≤ dstart) :
    aI64VecLenTyped (xz_checked_scan_lzma2_from_typed buf dstart end_v rem_u mt) =
      aI64VecLenTyped mt ∧
    MetaErrClean (xz_checked_scan_lzma2_from_typed buf dstart end_v rem_u mt) := by
  unfold xz_checked_scan_lzma2_from_typed
  exact scan_lzma2_chunks_hygiene buf dstart end_v 3 0 rem_u _ mt _ hm hd

private theorem get_u8_nonneg (buf : List Int) (i : Int) :
    0 ≤ xz_checked_get_u8_typed buf i := by
  unfold xz_checked_get_u8_typed aU8VecRefTyped aU8Wrap
  dsimp only
  split
  · split
    · omega
    · omega
  · omega

private theorem check_stream_header_check_size_ge0 (buf : List Int) (pos flags : Int)
    (hge : 0 ≤ xz_checked_check_stream_header_typed buf pos flags) :
    0 ≤ xz_checked_xz_check_size_typed (xz_checked_check_stream_header_typed buf pos flags) := by
  unfold xz_checked_check_stream_header_typed at hge ⊢
  cases h1 : (!(if _h : xz_checked_get_u8_typed buf pos = 253 then if _h : xz_checked_get_u8_typed buf (pos + 1) = 55 then if _h : xz_checked_get_u8_typed buf (pos + 2) = 122 then if _h : xz_checked_get_u8_typed buf (pos + 3) = 88 then if _h : xz_checked_get_u8_typed buf (pos + 4) = 90 then decide (xz_checked_get_u8_typed buf (pos + 5) = 0) else false else false else false else false else false))
  · simp only [h1, Bool.false_eq_true, ↓reduceDIte] at hge ⊢
    cases h2 : (if _h : (!(decide (xz_checked_get_u8_typed buf (pos + 6) = 0))) = true then true else if _h : (!(decide (aFxAndInt (xz_checked_get_u8_typed buf (pos + 7)) 240 = 0))) = true then true else decide (xz_checked_xz_check_size_typed (xz_checked_get_u8_typed buf (pos + 7)) < 0))
    · simp only [h2, Bool.false_eq_true, ↓reduceDIte] at hge ⊢
      cases h3 : (!(decide (xz_checked_xz_crc32_typed buf (pos + 6) 2 = xz_checked_get_le32_typed buf (pos + 8))))
      · simp only [h3, Bool.false_eq_true, ↓reduceDIte] at hge ⊢
        cases h4 : ((decide (xz_checked_get_u8_typed buf (pos + 7) = 0)) && (!(decide (aFxAndInt flags 2 = 0))))
        · simp only [h4, Bool.false_eq_true, ↓reduceDIte] at hge ⊢
          cases hlt : decide (xz_checked_xz_check_size_typed (xz_checked_get_u8_typed buf (pos + 7)) < 0)
          · rw [decide_eq_false_iff_not] at hlt; omega
          · exfalso; simp only [hlt, dite_eq_ite, ite_self] at h2; cases h2
        · simp only [h4, ↓reduceDIte] at hge; omega
      · simp only [h3, ↓reduceDIte] at hge; omega
    · simp only [h2, ↓reduceDIte] at hge; omega
  · simp only [h1, ↓reduceDIte] at hge; omega

private theorem validate_footer_fwd_hygiene (buf : List Int)
    (end_v idx_off foff c_next ct flags : Int) (mt : List Int)
    (hm : 10 ≤ aI64VecLenTyped mt) (hc : 0 ≤ c_next) :
    aI64VecLenTyped (xz_checked_validate_footer_fwd_typed buf end_v idx_off foff c_next ct flags mt) =
      aI64VecLenTyped mt ∧
    MetaErrClean (xz_checked_validate_footer_fwd_typed buf end_v idx_off foff c_next ct flags mt) := by
  unfold xz_checked_validate_footer_fwd_typed
  by_cases h1 : end_v - foff < 12
  · simp only [h1, ↓reduceDIte]; exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
  · simp only [h1, ↓reduceDIte]
    by_cases h2 : (if _h : (!(decide (xz_checked_get_u8_typed buf (foff + 10) = 89))) = true then true else !(decide (xz_checked_get_u8_typed buf (foff + 11) = 90))) = true
    · simp only [h2, ↓reduceDIte]; exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
    · simp only [h2, Bool.false_eq_true, ↓reduceDIte]
      by_cases h3 : (if _h : (!(decide (xz_checked_get_u8_typed buf (foff + 8) = 0))) = true then true else if _h : (!(decide (xz_checked_get_u8_typed buf (foff + 9) = ct))) = true then true else !(decide (xz_checked_get_le32_typed buf foff = xz_checked_xz_crc32_typed buf (foff + 4) 6))) = true
      · simp only [h3, ↓reduceDIte]; exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
      · simp only [h3, Bool.false_eq_true, ↓reduceDIte]
        by_cases h4 : ((decide ((xz_checked_get_le32_typed buf (foff + 4) + 1) * 4 < 8)) || (!(decide ((xz_checked_get_le32_typed buf (foff + 4) + 1) * 4 = foff - idx_off)))) = true
        · simp only [h4, ↓reduceDIte]; exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
        · simp only [h4, Bool.false_eq_true, ↓reduceDIte]
          by_cases h5 : ((decide (xz_checked_scan_stream_pad_from_typed buf (foff + 12) end_v < end_v)) && (decide (aFxAndInt flags 1 = 0))) = true
          · simp only [h5, ↓reduceDIte]; exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
          · simp only [h5, Bool.false_eq_true, ↓reduceDIte]
            refine ⟨by repeat rw [put_i64_len], ?_⟩
            intro hlt
            rw [put_i64_rc_eq _ 9 _ (by rw [put_i64_len, put_i64_len, put_i64_len]; exact hm) (by omega),
                put_i64_rc_eq _ 6 _ (by rw [put_i64_len, put_i64_len]; exact hm) (by omega),
                put_i64_rc_eq _ 5 _ (by rw [put_i64_len]; exact hm) (by omega)] at hlt
            exact absurd hlt (put_i64_rc_not_lt0 mt c_next hm hc)

private theorem validate_footer_fwd_fend_ge0 (buf : List Int)
    (end_v idx_off foff c_next ct flags : Int) (mt : List Int)
    (hm : 10 ≤ aI64VecLenTyped mt) (hf : 0 ≤ foff)
    (hrc : 0 ≤ xz_checked_xz_meta_rc_typed (xz_checked_validate_footer_fwd_typed buf end_v idx_off foff c_next ct flags mt)) :
    0 ≤ xz_checked_get_i64_typed (xz_checked_validate_footer_fwd_typed buf end_v idx_off foff c_next ct flags mt) 6 := by
  unfold xz_checked_validate_footer_fwd_typed at hrc ⊢
  by_cases h1 : end_v - foff < 12
  · simp only [h1, ↓reduceDIte] at hrc; rw [meta_fail_rc mt (-2) hm] at hrc; omega
  · simp only [h1, ↓reduceDIte] at hrc ⊢
    by_cases h2 : (if _h : (!(decide (xz_checked_get_u8_typed buf (foff + 10) = 89))) = true then true else !(decide (xz_checked_get_u8_typed buf (foff + 11) = 90))) = true
    · simp only [h2, ↓reduceDIte] at hrc; rw [meta_fail_rc mt (-2) hm] at hrc; omega
    · simp only [h2, Bool.false_eq_true, ↓reduceDIte] at hrc ⊢
      by_cases h3 : (if _h : (!(decide (xz_checked_get_u8_typed buf (foff + 8) = 0))) = true then true else if _h : (!(decide (xz_checked_get_u8_typed buf (foff + 9) = ct))) = true then true else !(decide (xz_checked_get_le32_typed buf foff = xz_checked_xz_crc32_typed buf (foff + 4) 6))) = true
      · simp only [h3, ↓reduceDIte] at hrc; rw [meta_fail_rc mt (-3) hm] at hrc; omega
      · simp only [h3, Bool.false_eq_true, ↓reduceDIte] at hrc ⊢
        by_cases h4 : ((decide ((xz_checked_get_le32_typed buf (foff + 4) + 1) * 4 < 8)) || (!(decide ((xz_checked_get_le32_typed buf (foff + 4) + 1) * 4 = foff - idx_off)))) = true
        · simp only [h4, ↓reduceDIte] at hrc; rw [meta_fail_rc mt (-4) hm] at hrc; omega
        · simp only [h4, Bool.false_eq_true, ↓reduceDIte] at hrc ⊢
          by_cases h5 : ((decide (xz_checked_scan_stream_pad_from_typed buf (foff + 12) end_v < end_v)) && (decide (aFxAndInt flags 1 = 0))) = true
          · simp only [h5, ↓reduceDIte] at hrc; rw [meta_fail_rc mt (-11) hm] at hrc; omega
          · simp only [h5, Bool.false_eq_true, ↓reduceDIte] at hrc ⊢
            unfold xz_checked_get_i64_typed
            simp only [put_i64_len]
            simp only [show ((decide ((6 : Int) ≥ 0)) && (decide ((6 : Int) < aI64VecLenTyped mt))) = true by
                         simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
            rw [put_i64_ref_ne _ 9 6 _ (by omega) (by omega),
                put_i64_ref_same _ 6 (foff + 12) (by omega) (by rw [put_i64_len, put_i64_len]; omega)]
            omega

private theorem validate_index_and_footer_hygiene (buf : List Int)
    (pos end_v ioff blocks_seen ct flags max_b max_u : Int) (mt : List Int)
    (hm : 10 ≤ aI64VecLenTyped mt) :
    aI64VecLenTyped (xz_checked_validate_index_and_footer_typed buf pos end_v ioff blocks_seen ct flags max_b max_u mt) =
      aI64VecLenTyped mt ∧
    MetaErrClean (xz_checked_validate_index_and_footer_typed buf pos end_v ioff blocks_seen ct flags max_b max_u mt) := by
  unfold xz_checked_validate_index_and_footer_typed
  by_cases h0 : (!(decide (xz_checked_get_u8_typed buf ioff = 0))) = true
  · simp only [h0, ↓reduceDIte]; exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
  · simp only [h0, Bool.false_eq_true, ↓reduceDIte]
    by_cases h1 : xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9 < 0
    · simp only [h1, ↓reduceDIte]; exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
    · simp only [h1, ↓reduceDIte]
      by_cases h2 : xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9 < 0
      · simp only [h2, ↓reduceDIte]; exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
      · simp only [h2, ↓reduceDIte]
        by_cases h3 : xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9 > max_b
        · simp only [h3, ↓reduceDIte]; exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
        · simp only [h3, ↓reduceDIte]
          by_cases h4 : (!(decide (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9 = blocks_seen))) = true
          · simp only [h4, ↓reduceDIte]; exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
          · simp only [h4, Bool.false_eq_true, ↓reduceDIte]
            let c_next := xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9
            let cnt := xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9
            let m1 := xz_checked_scan_index_records_typed buf c_next end_v cnt (ioff - (pos + 12)) 0 0 max_u mt (by omega)
            have hs : aI64VecLenTyped m1 = aI64VecLenTyped mt ∧ MetaErrClean m1 :=
              scan_index_records_hygiene buf c_next end_v cnt (ioff - (pos + 12)) 0 0 max_u mt (by omega) hm (by omega)
            by_cases h5 : xz_checked_xz_meta_rc_typed m1 < 0
            · dsimp only [m1, c_next, cnt] at h5; simp only [h5, ↓reduceDIte]; exact hs
            · dsimp only [m1, c_next, cnt] at h5; simp only [h5, ↓reduceDIte]
              let foff := (xz_checked_xz_meta_rc_typed m1 + xz_checked_pad4_len_typed (xz_checked_xz_meta_rc_typed m1 - ioff)) + 4
              by_cases h6 : (if _h : foff > end_v then true else if _h : (!(xz_checked_zeros_ok_p_typed buf (xz_checked_xz_meta_rc_typed m1) (xz_checked_xz_meta_rc_typed m1 + xz_checked_pad4_len_typed (xz_checked_xz_meta_rc_typed m1 - ioff)))) = true then true else !(decide (xz_checked_xz_crc32_typed buf ioff ((xz_checked_xz_meta_rc_typed m1 + xz_checked_pad4_len_typed (xz_checked_xz_meta_rc_typed m1 - ioff)) - ioff) = xz_checked_get_le32_typed buf (xz_checked_xz_meta_rc_typed m1 + xz_checked_pad4_len_typed (xz_checked_xz_meta_rc_typed m1 - ioff))))) = true
              · dsimp only [foff, m1, c_next, cnt] at h6; simp only [h6, ↓reduceDIte]
                exact ⟨Eq.trans (meta_fail_len _ _) hs.1, meta_fail_clean _ _ (by rw [hs.1]; omega)⟩
              · dsimp only [foff, m1, c_next, cnt] at h6; simp only [h6, Bool.false_eq_true, ↓reduceDIte]
                have hft := validate_footer_fwd_hygiene buf end_v ioff foff c_next ct flags m1 (by rw [hs.1]; omega) (by omega)
                exact ⟨Eq.trans hft.1 hs.1, hft.2⟩

private theorem validate_index_and_footer_fend_ge0 (buf : List Int)
    (pos end_v ioff blocks_seen ct flags max_b max_u : Int) (mt : List Int)
    (hm : 10 ≤ aI64VecLenTyped mt)
    (hrc : 0 ≤ xz_checked_xz_meta_rc_typed (xz_checked_validate_index_and_footer_typed buf pos end_v ioff blocks_seen ct flags max_b max_u mt)) :
    0 ≤ xz_checked_get_i64_typed (xz_checked_validate_index_and_footer_typed buf pos end_v ioff blocks_seen ct flags max_b max_u mt) 6 := by
  unfold xz_checked_validate_index_and_footer_typed at hrc ⊢
  by_cases h0 : (!(decide (xz_checked_get_u8_typed buf ioff = 0))) = true
  · simp only [h0, ↓reduceDIte] at hrc; rw [meta_fail_rc mt (-4) hm] at hrc; omega
  · simp only [h0, Bool.false_eq_true, ↓reduceDIte] at hrc ⊢
    by_cases h1 : xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9 < 0
    · simp only [h1, ↓reduceDIte] at hrc; rw [meta_fail_rc mt (-5) hm] at hrc; omega
    · simp only [h1, ↓reduceDIte] at hrc ⊢
      by_cases h2 : xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9 < 0
      · simp only [h2, ↓reduceDIte] at hrc; rw [meta_fail_rc mt (-5) hm] at hrc; omega
      · simp only [h2, ↓reduceDIte] at hrc ⊢
        by_cases h3 : xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9 > max_b
        · simp only [h3, ↓reduceDIte] at hrc; rw [meta_fail_rc mt (-6) hm] at hrc; omega
        · simp only [h3, ↓reduceDIte] at hrc ⊢
          by_cases h4 : (!(decide (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9 = blocks_seen))) = true
          · simp only [h4, ↓reduceDIte] at hrc; rw [meta_fail_rc mt (-9) hm] at hrc; omega
          · simp only [h4, Bool.false_eq_true, ↓reduceDIte] at hrc ⊢
            have hs := scan_index_records_hygiene buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v
              (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega) hm (by omega)
            by_cases h5 : xz_checked_xz_meta_rc_typed (xz_checked_scan_index_records_typed buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega)) < 0
            · simp only [h5, ↓reduceDIte] at hrc; omega
            · simp only [h5, ↓reduceDIte] at hrc ⊢
              by_cases h6 : (if _h : (xz_checked_xz_meta_rc_typed (xz_checked_scan_index_records_typed buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega)) + xz_checked_pad4_len_typed (xz_checked_xz_meta_rc_typed (xz_checked_scan_index_records_typed buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega)) - ioff)) + 4 > end_v then true else if _h : (!(xz_checked_zeros_ok_p_typed buf (xz_checked_xz_meta_rc_typed (xz_checked_scan_index_records_typed buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega))) (xz_checked_xz_meta_rc_typed (xz_checked_scan_index_records_typed buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega)) + xz_checked_pad4_len_typed (xz_checked_xz_meta_rc_typed (xz_checked_scan_index_records_typed buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega)) - ioff)))) = true then true else !(decide (xz_checked_xz_crc32_typed buf ioff ((xz_checked_xz_meta_rc_typed (xz_checked_scan_index_records_typed buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega)) + xz_checked_pad4_len_typed (xz_checked_xz_meta_rc_typed (xz_checked_scan_index_records_typed buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega)) - ioff)) - ioff) = xz_checked_get_le32_typed buf (xz_checked_xz_meta_rc_typed (xz_checked_scan_index_records_typed buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega)) + xz_checked_pad4_len_typed (xz_checked_xz_meta_rc_typed (xz_checked_scan_index_records_typed buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega)) - ioff))))) = true
              · simp only [h6, ↓reduceDIte] at hrc; rw [meta_fail_rc _ (-5) (by rw [hs.1]; omega)] at hrc; omega
              · simp only [h6, Bool.false_eq_true, ↓reduceDIte] at hrc ⊢
                have hip := pad4_len_exact (xz_checked_xz_meta_rc_typed (xz_checked_scan_index_records_typed buf (xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9) end_v (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9) (ioff - (pos + 12)) 0 0 max_u mt (by omega)) - ioff)
                exact validate_footer_fwd_fend_ge0 buf end_v ioff _ _ ct flags _
                  (by rw [hs.1]; omega) (by omega) hrc

private theorem validate_lzma2_final_hygiene (buf : List Int)
    (cur hdr_crc max_dict max_d has_b fseen : Int) (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    aI64VecLenTyped (xz_checked_validate_lzma2_final_typed buf cur hdr_crc max_dict max_d has_b fseen mt) =
      aI64VecLenTyped mt ∧
    MetaErrClean (xz_checked_validate_lzma2_final_typed buf cur hdr_crc max_dict max_d has_b fseen mt) := by
  unfold xz_checked_validate_lzma2_final_typed
  extract_lets fn pb0 pb1 fid pn plen dsz nd
  split
  · exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
  · split
    · exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
    · split
      · exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
      · split
        · exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
        · refine ⟨by repeat rw [put_i64_len], ?_⟩
          intro hlt
          rw [put_i64_rc_eq _ 9 _ (by rw [put_i64_len, put_i64_len, put_i64_len]; exact hm) (by omega),
              put_i64_rc_eq _ 8 _ (by rw [put_i64_len, put_i64_len]; exact hm) (by omega),
              put_i64_rc_eq _ 4 _ (by rw [put_i64_len]; exact hm) (by omega)] at hlt
          exact absurd hlt (put_i64_rc_not_lt0 mt (pn + 1) hm (by omega))

private theorem validate_filters_hygiene (buf : List Int)
    (cur hdr_crc num_f flags max_dict max_d has_b fseen : Int) (mt : List Int)
    (hm : 10 ≤ aI64VecLenTyped mt) :
    aI64VecLenTyped (xz_checked_validate_filters_typed buf cur hdr_crc num_f flags max_dict max_d has_b fseen mt) =
      aI64VecLenTyped mt ∧
    MetaErrClean (xz_checked_validate_filters_typed buf cur hdr_crc num_f flags max_dict max_d has_b fseen mt) := by
  unfold xz_checked_validate_filters_typed
  split
  · exact validate_lzma2_final_hygiene _ _ _ _ _ _ _ _ hm
  · extract_lets
    split
    · exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
    · split
      · exact validate_lzma2_final_hygiene _ _ _ _ _ _ _ _ hm
      · split
        · exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
        · split
          · exact validate_lzma2_final_hygiene _ _ _ _ _ _ _ _ hm
          · split
            · exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
            · exact validate_lzma2_final_hygiene _ _ _ _ _ _ _ _ hm

private theorem validate_block_fwd_hygiene (buf : List Int)
    (bcur end_v check_sz flags max_dict rem_u : Int) (mt : List Int)
    (hm : 10 ≤ aI64VecLenTyped mt) (hbcur : 0 ≤ bcur) (hcsz : 0 ≤ check_sz) :
    aI64VecLenTyped (xz_checked_validate_block_fwd_typed buf bcur end_v check_sz flags max_dict rem_u mt) =
      aI64VecLenTyped mt ∧
    MetaErrClean (xz_checked_validate_block_fwd_typed buf bcur end_v check_sz flags max_dict rem_u mt) := by
  unfold xz_checked_validate_block_fwd_typed
  extract_lets b0 hsz hcrc bf num_f has_c has_u p0 c_next c_val u_next u_val fseen m1 fend dstart m2 dend comp_len uncomp_len bpad tail_sz
  have hb0_ge : 0 ≤ b0 := get_u8_nonneg buf bcur
  by_cases h1 : (if _h : b0 = 0 then true else if _h : hsz > end_v - bcur then true else !(decide (xz_checked_xz_crc32_typed buf bcur (hsz - 4) = xz_checked_get_le32_typed buf hcrc))) = true
  · simp only [h1, ↓reduceDIte]; exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
  · simp only [h1, Bool.false_eq_true, ↓reduceDIte]
    by_cases h3 : (!(decide (aFxAndInt bf 60 = 0))) = true
    · simp only [h3, ↓reduceDIte]; exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
    · simp only [h3, Bool.false_eq_true, ↓reduceDIte]
      by_cases h4 : ((decide (c_next < 0)) || (has_c && (decide (c_val ≤ 0)))) = true
      · simp only [h4, ↓reduceDIte]; exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
      · simp only [h4, Bool.false_eq_true, ↓reduceDIte]
        by_cases h5 : u_next < 0
        · simp only [h5, ↓reduceDIte]; exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
        · simp only [h5, ↓reduceDIte]
          have hf := validate_filters_hygiene buf u_next hcrc num_f flags max_dict (xz_checked_get_i64_typed mt 4) (xz_checked_get_i64_typed mt 8) fseen mt hm
          by_cases h6 : fend < 0
          · simp only [h6, ↓reduceDIte]; exact hf
          · simp only [h6, ↓reduceDIte]
            by_cases h7 : (!(xz_checked_zeros_ok_p_typed buf fend hcrc)) = true
            · simp only [h7, ↓reduceDIte]
              exact ⟨by rw [meta_fail_len, hf.1], meta_fail_clean _ _ (by rw [hf.1]; omega)⟩
            · simp only [h7, Bool.false_eq_true, ↓reduceDIte]
              have hd0 : 0 ≤ dstart := by dsimp only [dstart, hsz]; omega
              have hs := scan_lzma2_from_hygiene buf dstart end_v rem_u m1 (by rw [hf.1]; omega) hd0
              by_cases h8 : dend < 0
              · simp only [h8, ↓reduceDIte]; exact ⟨by rw [hs.1, hf.1], hs.2⟩
              · simp only [h8, ↓reduceDIte]
                by_cases h9 : (if _h : (has_c && (!(decide (c_val = comp_len)))) = true then true
                  else if _h : (has_u && (!(decide (u_val = uncomp_len)))) = true then true
                  else if _h : tail_sz > end_v - dend then true
                  else !(xz_checked_zeros_ok_p_typed buf dend (dend + bpad))) = true
                · simp only [h9, ↓reduceDIte]
                  exact ⟨by rw [meta_fail_len, hs.1, hf.1], meta_fail_clean _ _ (by rw [hs.1, hf.1]; omega)⟩
                · simp only [h9, Bool.false_eq_true, ↓reduceDIte]
                  have hbp0 : 0 ≤ bpad := by have := pad4_len_exact (hsz + comp_len); dsimp only [bpad]; omega
                  exact ⟨by rw [put_i64_len, hs.1, hf.1],
                         put_i64_rc_ge0_clean _ (dend + tail_sz) (by rw [hs.1, hf.1]; omega) (by dsimp only [tail_sz]; omega)⟩

private theorem scan_blocks_fwd_hygiene (buf : List Int)
    (p end_v blocks_seen tot_u max_b max_u check_sz flags max_dict rem : Int) (mt : List Int)
    (hrem : rem ≥ 0) (hm : 10 ≤ aI64VecLenTyped mt) (hp : 0 ≤ p) (hcsz : 0 ≤ check_sz) :
    aI64VecLenTyped (xz_checked_scan_blocks_fwd_typed buf p end_v blocks_seen tot_u max_b max_u check_sz flags max_dict rem mt hrem) =
      aI64VecLenTyped mt ∧
    MetaErrClean (xz_checked_scan_blocks_fwd_typed buf p end_v blocks_seen tot_u max_b max_u check_sz flags max_dict rem mt hrem) := by
  induction hn : rem.toNat generalizing p blocks_seen tot_u rem mt
  · have hle : rem ≤ 0 := by omega
    unfold xz_checked_scan_blocks_fwd_typed
    simp only [hle, ↓reduceDIte]
    exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
  · rename_i k ih
    have hgt : ¬ (rem ≤ 0) := by omega
    unfold xz_checked_scan_blocks_fwd_typed
    simp only [hgt, ↓reduceDIte]
    split
    · exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
    · split
      · refine ⟨by repeat rw [put_i64_len], ?_⟩
        intro hlt
        rw [put_i64_rc_eq _ 3 _ (by rw [put_i64_len, put_i64_len]; exact hm) (by omega),
            put_i64_rc_eq _ 2 _ (by rw [put_i64_len]; exact hm) (by omega)] at hlt
        exact absurd hlt (put_i64_rc_not_lt0 mt p hm hp)
      · split
        · exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
        · have hb := validate_block_fwd_hygiene buf p end_v check_sz flags max_dict (max_u - tot_u) mt hm hp hcsz
          split
          · exact hb
          · rename_i hge
            have hih := ih (xz_checked_xz_meta_rc_typed (xz_checked_validate_block_fwd_typed buf p end_v check_sz flags max_dict (max_u - tot_u) mt))
              (blocks_seen + 1)
              (tot_u + xz_checked_get_i64_typed (xz_checked_validate_block_fwd_typed buf p end_v check_sz flags max_dict (max_u - tot_u) mt) 3)
              (rem - 1) _ (by omega) (by rw [hb.1]; omega) (by omega) (by omega)
            exact ⟨by rw [hih.1, hb.1], hih.2⟩

private theorem verify_one_block_lockstep_hygiene (buf : List Int)
    (bcur rcur idx_off crc_pos check_sz max_u : Int) (mt : List Int)
    (hm : 10 ≤ aI64VecLenTyped mt) (hbcur : 0 ≤ bcur) (hcsz : 0 ≤ check_sz) :
    aI64VecLenTyped (xz_checked_verify_one_block_lockstep_typed buf bcur rcur idx_off crc_pos check_sz max_u mt) =
      aI64VecLenTyped mt ∧
    MetaErrClean (xz_checked_verify_one_block_lockstep_typed buf bcur rcur idx_off crc_pos check_sz max_u mt) := by
  unfold xz_checked_verify_one_block_lockstep_typed
  extract_lets b0 hsz dstart m1 dend comp_len uncomp_len n1 unp n2 unc exp_unp bpad next_bcur
  have hb0_ge : 0 ≤ b0 := get_u8_nonneg buf bcur
  have hs := scan_lzma2_from_hygiene buf dstart idx_off max_u mt hm (by dsimp only [dstart, hsz]; omega)
  by_cases h1 : dend < 0
  · simp only [h1, ↓reduceDIte]; exact hs
  · simp only [h1, ↓reduceDIte]
    split
    · exact ⟨by rw [meta_fail_len, hs.1], meta_fail_clean _ _ (by rw [hs.1]; omega)⟩
    · refine ⟨by rw [put_i64_len, put_i64_len, hs.1], ?_⟩
      intro hlt
      rw [put_i64_rc_eq _ 3 _ (by rw [put_i64_len, hs.1]; omega) (by omega)] at hlt
      have hbp0 : 0 ≤ bpad := by have := pad4_len_exact (hsz + comp_len); dsimp only [bpad]; omega
      exact absurd hlt (put_i64_rc_not_lt0 m1 next_bcur (by rw [hs.1]; omega) (by dsimp only [next_bcur]; omega))

private theorem verify_blocks_lockstep_hygiene (buf : List Int)
    (bcur rcur idx_off crc_pos rem check_sz max_u : Int) (mt : List Int) (hrem : rem ≥ 0)
    (hm : 10 ≤ aI64VecLenTyped mt) (hbcur : 0 ≤ bcur) (hcsz : 0 ≤ check_sz) :
    aI64VecLenTyped (xz_checked_verify_blocks_lockstep_typed buf bcur rcur idx_off crc_pos rem check_sz max_u mt hrem) =
      aI64VecLenTyped mt ∧
    MetaErrClean (xz_checked_verify_blocks_lockstep_typed buf bcur rcur idx_off crc_pos rem check_sz max_u mt hrem) := by
  induction hn : rem.toNat generalizing bcur rcur rem mt
  · have hle : rem ≤ 0 := by omega
    unfold xz_checked_verify_blocks_lockstep_typed
    simp only [hle, ↓reduceDIte]
    split
    · exact ⟨put_i64_len _ _ _, put_i64_rc_ge0_clean _ 0 hm (by omega)⟩
    · exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
  · rename_i k ih
    have hgt : ¬ (rem ≤ 0) := by omega
    unfold xz_checked_verify_blocks_lockstep_typed
    simp only [hgt, ↓reduceDIte]
    have hb := verify_one_block_lockstep_hygiene buf bcur rcur idx_off crc_pos check_sz max_u mt hm hbcur hcsz
    split
    · exact hb
    · rename_i hge
      have hih := ih
        (xz_checked_xz_meta_rc_typed (xz_checked_verify_one_block_lockstep_typed buf bcur rcur idx_off crc_pos check_sz max_u mt))
        (xz_checked_get_i64_typed (xz_checked_verify_one_block_lockstep_typed buf bcur rcur idx_off crc_pos check_sz max_u mt) 3)
        (rem - 1) _ (by omega) (by rw [hb.1]; omega) (by omega) (by omega)
      exact ⟨by rw [hih.1, hb.1], hih.2⟩

private theorem validate_stream_core_hygiene (buf mt : List Int)
    (pos end_v flags max_b max_u max_d : Int) (hm : 10 ≤ aI64VecLenTyped mt) (hpos : 0 ≤ pos) :
    aI64VecLenTyped (xz_checked_validate_stream_core_typed buf pos end_v flags max_b max_u max_d mt) =
      aI64VecLenTyped mt ∧
    MetaErrClean (xz_checked_validate_stream_core_typed buf pos end_v flags max_b max_u max_d mt) := by
  unfold xz_checked_validate_stream_core_typed
  extract_lets ct csz bstart m0 m1 idx_off cnt tot_u m2 rec0 fend crc_pos next_pos
  by_cases h1 : ct < 0
  · simp only [h1, ↓reduceDIte]; exact ⟨meta_fail_len _ _, meta_fail_clean _ _ hm⟩
  · simp only [h1, ↓reduceDIte]
    have hcsz : 0 ≤ csz := check_stream_header_check_size_ge0 buf pos flags (by omega)
    have hm0len : aI64VecLenTyped m0 = aI64VecLenTyped mt := meta_write_len mt _ _ _ _ _ _ _ _ _ _
    have hs1 : aI64VecLenTyped m1 = aI64VecLenTyped m0 ∧ MetaErrClean m1 := by
      dsimp only [m1]; unfold xz_checked_scan_blocks_from_typed
      exact scan_blocks_fwd_hygiene buf bstart end_v 0 0 max_b max_u csz flags max_d _ m0 _
        (by rw [hm0len]; omega) (by dsimp only [bstart]; omega) hcsz
    by_cases h2 : idx_off < 0
    · simp only [h2, ↓reduceDIte]; exact ⟨by rw [hs1.1, hm0len], hs1.2⟩
    · simp only [h2, ↓reduceDIte]
      have hi := validate_index_and_footer_hygiene buf pos end_v idx_off cnt ct flags max_b max_u m1
        (by rw [hs1.1, hm0len]; omega)
      by_cases h3 : rec0 < 0
      · simp only [h3, ↓reduceDIte]; exact ⟨by rw [hi.1, hs1.1, hm0len], hi.2⟩
      · simp only [h3, ↓reduceDIte]
        by_cases h4 : cnt < 0
        · simp only [h4, ↓reduceDIte]
          exact ⟨by rw [meta_fail_len, hi.1, hs1.1, hm0len],
                 meta_fail_clean _ _ (by rw [hi.1, hs1.1, hm0len]; omega)⟩
        · simp only [h4, ↓reduceDIte]
          have hb := verify_blocks_lockstep_hygiene buf bstart rec0 idx_off crc_pos cnt csz max_u m2 (by omega)
            (by rw [hi.1, hs1.1, hm0len]; omega) (by dsimp only [bstart]; omega) hcsz
          split
          · exact ⟨by rw [hb.1, hi.1, hs1.1, hm0len], hb.2⟩
          · refine ⟨by rw [put_i64_len, put_i64_len, hb.1, hi.1, hs1.1, hm0len], ?_⟩
            have hfend0 : 0 ≤ fend := validate_index_and_footer_fend_ge0 buf pos end_v idx_off cnt ct flags max_b max_u m1
              (by rw [hs1.1, hm0len]; omega) (by dsimp only [rec0, m2] at h3; omega)
            have hnp : 0 ≤ next_pos := by
              dsimp only [next_pos]; unfold xz_checked_scan_stream_pad_from_typed
              have hrem : (if _h : end_v - fend < 0 then 0 else end_v - fend) ≥ 0 := by split <;> omega
              have hge := scan_stream_pad_ge buf fend end_v (if _h : end_v - fend < 0 then 0 else end_v - fend) hrem
              exact Int.le_trans hfend0 hge
            intro hlt
            rw [put_i64_rc_eq _ 3 _ (by rw [put_i64_len, hb.1, hi.1, hs1.1, hm0len]; omega) (by omega)] at hlt
            exact absurd hlt (put_i64_rc_not_lt0 _ next_pos (by rw [hb.1, hi.1, hs1.1, hm0len]; omega) hnp)

/-- Universal Theorem 16: `xz-validate-into` unconditionally preserves `aI64VecLenTyped meta`
    and guarantees zero stale-reuse leakage across all error paths: whenever `10 <= len meta`
    and `rc < 0`, every metadata slot `meta[1..9]` is cleared to `-1`. -/
theorem xz_validate_into_error_hygiene_universal
    (buf mt : List Int) (pos end_v flags max_b max_u max_d : Int) :
    let res := xz_checked_xz_validate_into_typed buf pos end_v flags max_b max_u max_d mt
    aI64VecLenTyped res = aI64VecLenTyped mt ∧
    (10 ≤ aI64VecLenTyped mt → xz_checked_xz_meta_rc_typed res < 0 →
      ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1) := by
  dsimp only
  unfold xz_checked_xz_validate_into_typed
  by_cases hlt10 : aI64VecLenTyped mt < 10
  · simp only [hlt10, ↓reduceDIte]
    exact ⟨meta_fail_len _ _, fun hge => by omega⟩
  · simp only [hlt10, ↓reduceDIte]
    have hm : 10 ≤ aI64VecLenTyped mt := by omega
    by_cases hbad : (if _h : (!(xz_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v)) = true then true
      else if _h : (!(xz_checked_xz_flags_valid_p_typed flags)) = true then true
      else if _h : max_b < 0 then true
      else if _h : max_u < 0 then true
      else decide (max_d < 0)) = true
    · rw [dite_eq_left_iff.mpr (fun h => absurd hbad h)]
      exact ⟨meta_fail_len _ _, fun _ _ j hj1 hj9 => meta_fail_ref_tail mt (-1) hm j hj1 hj9⟩
    · rw [dite_eq_right_iff.mpr (fun h => absurd h hbad)]
      by_cases htr : end_v - pos < 32
      · simp only [htr, ↓reduceDIte]
        exact ⟨meta_fail_len _ _, fun _ _ j hj1 hj9 => meta_fail_ref_tail mt (-2) hm j hj1 hj9⟩
      · simp only [htr, ↓reduceDIte]
        have hpos : 0 ≤ pos := by
          have hcb : xz_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true := by
            cases hcb' : xz_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v
            · exact absurd (by simp only [hcb', Bool.not_false, ↓reduceDIte]) hbad
            · rfl
          exact ((xz_flags_and_bounds_exact_universal flags (aU8VecLenTyped buf) pos end_v 0 0).2.1.mp hcb).2.1
        have hc := validate_stream_core_hygiene buf mt pos end_v flags max_b max_u max_d hm hpos
        exact ⟨hc.1, fun _ => hc.2⟩

private def MetaEq (m1 m2 : List Int) : Prop :=
  10 ≤ aI64VecLenTyped m1 ∧ 10 ≤ aI64VecLenTyped m2 ∧
  ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped m1 j = aI64VecRefTyped m2 j

private theorem metaEq_rc {m1 m2 : List Int} (h : MetaEq m1 m2) :
    xz_checked_xz_meta_rc_typed m1 = xz_checked_xz_meta_rc_typed m2 := by
  rcases h with ⟨hm1, hm2, href⟩
  unfold xz_checked_xz_meta_rc_typed xz_checked_get_i64_typed
  simp only [show ¬ (aI64VecLenTyped m1 < 10) by omega,
             show ¬ (aI64VecLenTyped m2 < 10) by omega, ↓reduceDIte,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped m1))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped m2))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
  exact href 0 (by omega) (by omega)

private theorem metaEq_get {m1 m2 : List Int} (h : MetaEq m1 m2) (i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    xz_checked_get_i64_typed m1 i = xz_checked_get_i64_typed m2 i := by
  rcases h with ⟨hm1, hm2, href⟩
  unfold xz_checked_get_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped m1))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
             show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped m2))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact href i hi0 hi1

private theorem metaEq_put {m1 m2 : List Int} (h : MetaEq m1 m2) (i v : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    MetaEq (xz_checked_put_i64_typed m1 i v) (xz_checked_put_i64_typed m2 i v) := by
  rcases h with ⟨hm1, hm2, href⟩
  refine ⟨by rw [put_i64_len]; exact hm1, by rw [put_i64_len]; exact hm2, ?_⟩
  intro j hj0 hj1
  by_cases hjeq : j = i
  · subst hjeq
    rw [put_i64_ref_same m1 j v hj0 (by omega), put_i64_ref_same m2 j v hj0 (by omega)]
  · rw [put_i64_ref_ne m1 i j v hj0 hjeq, put_i64_ref_ne m2 i j v hj0 hjeq]
    exact href j hj0 hj1

private theorem metaEq_write (m1 m2 : List Int) (h1 : 10 ≤ aI64VecLenTyped m1) (h2 : 10 ≤ aI64VecLenTyped m2)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    MetaEq (xz_checked_meta_write_typed m1 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9)
           (xz_checked_meta_write_typed m2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) := by
  refine ⟨by rw [meta_write_len]; exact h1, by rw [meta_write_len]; exact h2, ?_⟩
  intro j hj0 hj1
  rw [meta_write_ref m1 h1 _ _ _ _ _ _ _ _ _ _ j hj0 hj1,
      meta_write_ref m2 h2 _ _ _ _ _ _ _ _ _ _ j hj0 hj1]

private theorem metaEq_fail (m1 m2 : List Int) (h1 : 10 ≤ aI64VecLenTyped m1) (h2 : 10 ≤ aI64VecLenTyped m2) (e : Int) :
    MetaEq (xz_checked_meta_fail_typed m1 e) (xz_checked_meta_fail_typed m2 e) :=
  metaEq_write m1 m2 h1 h2 e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)

private theorem scan_index_records_metaEq (buf : List Int)
    (cur crc_pos rem avail sum_pad tot_u max_u : Int) (hrem : rem ≥ 0)
    {m1 m2 : List Int} (h : MetaEq m1 m2) :
    MetaEq (xz_checked_scan_index_records_typed buf cur crc_pos rem avail sum_pad tot_u max_u m1 hrem)
           (xz_checked_scan_index_records_typed buf cur crc_pos rem avail sum_pad tot_u max_u m2 hrem) := by
  induction hn : rem.toNat generalizing cur rem sum_pad tot_u m1 m2
  · have hle : rem ≤ 0 := by omega
    unfold xz_checked_scan_index_records_typed
    simp only [hle, ↓reduceDIte]
    split
    · exact metaEq_fail _ _ h.1 h.2.1 (-6)
    · exact metaEq_put (metaEq_put h 0 cur (by omega) (by omega)) 3 tot_u (by omega) (by omega)
  · rename_i k ih
    have hgt : ¬ (rem ≤ 0) := by omega
    unfold xz_checked_scan_index_records_typed
    simp only [hgt, ↓reduceDIte]
    split
    · exact metaEq_fail _ _ h.1 h.2.1 (-5)
    · split
      · exact metaEq_fail _ _ h.1 h.2.1 (-5)
      · split
        · exact metaEq_fail _ _ h.1 h.2.1 (-6)
        · split
          · exact metaEq_fail _ _ h.1 h.2.1 (-6)
          · exact ih _ (rem - 1) _ _ (by omega) h (by omega)

private theorem scan_lzma2_chunks_metaEq (buf : List Int)
    (cur end_v st acc_u rem_u rem : Int) (hrem : rem ≥ 0)
    {m1 m2 : List Int} (h : MetaEq m1 m2) :
    MetaEq (xz_checked_scan_lzma2_chunks_typed buf cur end_v st acc_u rem_u rem m1 hrem)
           (xz_checked_scan_lzma2_chunks_typed buf cur end_v st acc_u rem_u rem m2 hrem) := by
  induction hn : rem.toNat generalizing cur st acc_u rem_u rem
  · have hle : rem ≤ 0 := by omega
    unfold xz_checked_scan_lzma2_chunks_typed
    simp only [hle, ↓reduceDIte]; exact metaEq_fail _ _ h.1 h.2.1 (-9)
  · rename_i k ih
    have hgt : ¬ (rem ≤ 0) := by omega
    unfold xz_checked_scan_lzma2_chunks_typed
    simp only [hgt, ↓reduceDIte]
    split
    · exact metaEq_fail _ _ h.1 h.2.1 (-9)
    · split
      · exact metaEq_put (metaEq_put h 0 _ (by omega) (by omega)) 3 _ (by omega) (by omega)
      · split
        · exact metaEq_fail _ _ h.1 h.2.1 (-9)
        · split
          · exact metaEq_fail _ _ h.1 h.2.1 (-6)
          · exact ih _ _ _ _ (rem - 1) (by omega) (by omega)

private theorem scan_lzma2_from_metaEq (buf : List Int)
    (dstart end_v rem_u : Int) {m1 m2 : List Int} (h : MetaEq m1 m2) :
    MetaEq (xz_checked_scan_lzma2_from_typed buf dstart end_v rem_u m1)
           (xz_checked_scan_lzma2_from_typed buf dstart end_v rem_u m2) := by
  unfold xz_checked_scan_lzma2_from_typed
  exact scan_lzma2_chunks_metaEq buf dstart end_v 3 0 rem_u _ _ h

private theorem validate_footer_fwd_metaEq (buf : List Int)
    (end_v idx_off foff c_next ct flags : Int) {m1 m2 : List Int} (h : MetaEq m1 m2) :
    MetaEq (xz_checked_validate_footer_fwd_typed buf end_v idx_off foff c_next ct flags m1)
           (xz_checked_validate_footer_fwd_typed buf end_v idx_off foff c_next ct flags m2) := by
  unfold xz_checked_validate_footer_fwd_typed
  by_cases h1 : end_v - foff < 12
  · simp only [h1, ↓reduceDIte]; exact metaEq_fail _ _ h.1 h.2.1 (-2)
  · simp only [h1, ↓reduceDIte]
    by_cases h2 : (if _h : (!(decide (xz_checked_get_u8_typed buf (foff + 10) = 89))) = true then true else !(decide (xz_checked_get_u8_typed buf (foff + 11) = 90))) = true
    · simp only [h2, ↓reduceDIte]; exact metaEq_fail _ _ h.1 h.2.1 (-2)
    · simp only [h2, Bool.false_eq_true, ↓reduceDIte]
      by_cases h3 : (if _h : (!(decide (xz_checked_get_u8_typed buf (foff + 8) = 0))) = true then true else if _h : (!(decide (xz_checked_get_u8_typed buf (foff + 9) = ct))) = true then true else !(decide (xz_checked_get_le32_typed buf foff = xz_checked_xz_crc32_typed buf (foff + 4) 6))) = true
      · simp only [h3, ↓reduceDIte]; exact metaEq_fail _ _ h.1 h.2.1 (-3)
      · simp only [h3, Bool.false_eq_true, ↓reduceDIte]
        by_cases h4 : ((decide ((xz_checked_get_le32_typed buf (foff + 4) + 1) * 4 < 8)) || (!(decide ((xz_checked_get_le32_typed buf (foff + 4) + 1) * 4 = foff - idx_off)))) = true
        · simp only [h4, ↓reduceDIte]; exact metaEq_fail _ _ h.1 h.2.1 (-4)
        · simp only [h4, Bool.false_eq_true, ↓reduceDIte]
          by_cases h5 : ((decide (xz_checked_scan_stream_pad_from_typed buf (foff + 12) end_v < end_v)) && (decide (aFxAndInt flags 1 = 0))) = true
          · simp only [h5, ↓reduceDIte]; exact metaEq_fail _ _ h.1 h.2.1 (-11)
          · simp only [h5, Bool.false_eq_true, ↓reduceDIte]
            rw [metaEq_get h 9 (by omega) (by omega)]
            exact metaEq_put (metaEq_put (metaEq_put (metaEq_put h 0 _ (by omega) (by omega))
              5 _ (by omega) (by omega)) 6 _ (by omega) (by omega)) 9 _ (by omega) (by omega)

private theorem validate_index_and_footer_metaEq (buf : List Int)
    (pos end_v ioff blocks_seen ct flags max_b max_u : Int) {m1 m2 : List Int} (h : MetaEq m1 m2) :
    MetaEq (xz_checked_validate_index_and_footer_typed buf pos end_v ioff blocks_seen ct flags max_b max_u m1)
           (xz_checked_validate_index_and_footer_typed buf pos end_v ioff blocks_seen ct flags max_b max_u m2) := by
  unfold xz_checked_validate_index_and_footer_typed
  by_cases h0 : (!(decide (xz_checked_get_u8_typed buf ioff = 0))) = true
  · simp only [h0, ↓reduceDIte]; exact metaEq_fail _ _ h.1 h.2.1 (-4)
  · simp only [h0, Bool.false_eq_true, ↓reduceDIte]
    by_cases h1 : xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9 < 0
    · simp only [h1, ↓reduceDIte]; exact metaEq_fail _ _ h.1 h.2.1 (-5)
    · simp only [h1, ↓reduceDIte]
      by_cases h2 : xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9 < 0
      · simp only [h2, ↓reduceDIte]; exact metaEq_fail _ _ h.1 h.2.1 (-5)
      · simp only [h2, ↓reduceDIte]
        by_cases h3 : xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9 > max_b
        · simp only [h3, ↓reduceDIte]; exact metaEq_fail _ _ h.1 h.2.1 (-6)
        · simp only [h3, ↓reduceDIte]
          by_cases h4 : (!(decide (xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9 = blocks_seen))) = true
          · simp only [h4, ↓reduceDIte]; exact metaEq_fail _ _ h.1 h.2.1 (-9)
          · simp only [h4, Bool.false_eq_true, ↓reduceDIte]
            let c_next := xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9
            let cnt := xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9
            let r1 := xz_checked_scan_index_records_typed buf c_next end_v cnt (ioff - (pos + 12)) 0 0 max_u m1 (by omega)
            let r2 := xz_checked_scan_index_records_typed buf c_next end_v cnt (ioff - (pos + 12)) 0 0 max_u m2 (by omega)
            have hs : MetaEq r1 r2 := scan_index_records_metaEq buf c_next end_v cnt (ioff - (pos + 12)) 0 0 max_u (by omega) h
            have hrc : xz_checked_xz_meta_rc_typed r1 = xz_checked_xz_meta_rc_typed r2 := metaEq_rc hs
            dsimp only [r1, r2, c_next, cnt] at hrc
            simp only [hrc]
            by_cases h5 : xz_checked_xz_meta_rc_typed r2 < 0
            · dsimp only [r2, c_next, cnt] at h5; simp only [h5, ↓reduceDIte]; exact hs
            · dsimp only [r2, c_next, cnt] at h5; simp only [h5, ↓reduceDIte]
              let foff := (xz_checked_xz_meta_rc_typed r2 + xz_checked_pad4_len_typed (xz_checked_xz_meta_rc_typed r2 - ioff)) + 4
              by_cases h6 : (if _h : foff > end_v then true else if _h : (!(xz_checked_zeros_ok_p_typed buf (xz_checked_xz_meta_rc_typed r2) (xz_checked_xz_meta_rc_typed r2 + xz_checked_pad4_len_typed (xz_checked_xz_meta_rc_typed r2 - ioff)))) = true then true else !(decide (xz_checked_xz_crc32_typed buf ioff ((xz_checked_xz_meta_rc_typed r2 + xz_checked_pad4_len_typed (xz_checked_xz_meta_rc_typed r2 - ioff)) - ioff) = xz_checked_get_le32_typed buf (xz_checked_xz_meta_rc_typed r2 + xz_checked_pad4_len_typed (xz_checked_xz_meta_rc_typed r2 - ioff))))) = true
              · dsimp only [foff, r2, c_next, cnt] at h6; simp only [h6, ↓reduceDIte]
                exact metaEq_fail _ _ hs.1 hs.2.1 (-5)
              · dsimp only [foff, r2, c_next, cnt] at h6; simp only [h6, Bool.false_eq_true, ↓reduceDIte]
                exact validate_footer_fwd_metaEq buf end_v ioff foff c_next ct flags hs

private theorem validate_lzma2_final_metaEq (buf : List Int)
    (cur hdr_crc max_dict max_d has_b fseen : Int) {m1 m2 : List Int} (h : MetaEq m1 m2) :
    MetaEq (xz_checked_validate_lzma2_final_typed buf cur hdr_crc max_dict max_d has_b fseen m1)
           (xz_checked_validate_lzma2_final_typed buf cur hdr_crc max_dict max_d has_b fseen m2) := by
  unfold xz_checked_validate_lzma2_final_typed
  extract_lets fn pb0 pb1 fid pn plen dsz nd
  split
  · exact metaEq_fail _ _ h.1 h.2.1 (-8)
  · split
    · exact metaEq_fail _ _ h.1 h.2.1 (-8)
    · split
      · exact metaEq_fail _ _ h.1 h.2.1 (-8)
      · split
        · exact metaEq_fail _ _ h.1 h.2.1 (-8)
        · exact metaEq_put (metaEq_put (metaEq_put (metaEq_put h 0 _ (by omega) (by omega)) 4 _ (by omega) (by omega)) 8 _ (by omega) (by omega)) 9 _ (by omega) (by omega)

private theorem validate_filters_metaEq (buf : List Int)
    (cur hdr_crc num_f flags max_dict max_d has_b fseen : Int) {m1 m2 : List Int} (h : MetaEq m1 m2) :
    MetaEq (xz_checked_validate_filters_typed buf cur hdr_crc num_f flags max_dict max_d has_b fseen m1)
           (xz_checked_validate_filters_typed buf cur hdr_crc num_f flags max_dict max_d has_b fseen m2) := by
  unfold xz_checked_validate_filters_typed
  split
  · exact validate_lzma2_final_metaEq _ _ _ _ _ _ _ h
  · extract_lets
    split
    · exact metaEq_fail _ _ h.1 h.2.1 (-8)
    · split
      · exact validate_lzma2_final_metaEq _ _ _ _ _ _ _ h
      · split
        · exact metaEq_fail _ _ h.1 h.2.1 (-8)
        · split
          · exact validate_lzma2_final_metaEq _ _ _ _ _ _ _ h
          · split
            · exact metaEq_fail _ _ h.1 h.2.1 (-8)
            · exact validate_lzma2_final_metaEq _ _ _ _ _ _ _ h

private theorem validate_block_fwd_metaEq (buf : List Int)
    (bcur end_v check_sz flags max_dict rem_u : Int) {m1 m2 : List Int} (h : MetaEq m1 m2) :
    MetaEq (xz_checked_validate_block_fwd_typed buf bcur end_v check_sz flags max_dict rem_u m1)
           (xz_checked_validate_block_fwd_typed buf bcur end_v check_sz flags max_dict rem_u m2) := by
  unfold xz_checked_validate_block_fwd_typed
  extract_lets b0 hsz hcrc bf num_f has_c has_u p0 c_next c_val u_next u_val fseen1 r1 fend1 dstart s1 dend1 clen1 ulen1 bpad1 tail1 fseen2 r2 fend2 s2 dend2 clen2 ulen2 bpad2 tail2
  by_cases h1 : (if _h : b0 = 0 then true else if _h : hsz > end_v - bcur then true else !(decide (xz_checked_xz_crc32_typed buf bcur (hsz - 4) = xz_checked_get_le32_typed buf hcrc))) = true
  · simp only [h1, ↓reduceDIte]; exact metaEq_fail _ _ h.1 h.2.1 (-7)
  · simp only [h1, Bool.false_eq_true, ↓reduceDIte]
    by_cases h3 : (!(decide (aFxAndInt bf 60 = 0))) = true
    · simp only [h3, ↓reduceDIte]; exact metaEq_fail _ _ h.1 h.2.1 (-7)
    · simp only [h3, Bool.false_eq_true, ↓reduceDIte]
      by_cases h4 : ((decide (c_next < 0)) || (has_c && (decide (c_val ≤ 0)))) = true
      · simp only [h4, ↓reduceDIte]; exact metaEq_fail _ _ h.1 h.2.1 (-7)
      · simp only [h4, Bool.false_eq_true, ↓reduceDIte]
        by_cases h5 : u_next < 0
        · simp only [h5, ↓reduceDIte]; exact metaEq_fail _ _ h.1 h.2.1 (-7)
        · simp only [h5, ↓reduceDIte]
          have heq9 : fseen1 = fseen2 := by dsimp only [fseen1, fseen2]; rw [metaEq_get h 9 (by omega) (by omega)]
          have hf : MetaEq r1 r2 := by
            dsimp only [r1, r2]; rw [heq9, metaEq_get h 4 (by omega) (by omega), metaEq_get h 8 (by omega) (by omega)]
            exact validate_filters_metaEq buf u_next hcrc num_f flags max_dict _ _ fseen2 h
          have hrc : fend1 = fend2 := metaEq_rc hf
          rw [hrc]
          by_cases h6 : fend2 < 0
          · simp only [h6, ↓reduceDIte]; exact hf
          · simp only [h6, ↓reduceDIte]
            by_cases h7 : (!(xz_checked_zeros_ok_p_typed buf fend2 hcrc)) = true
            · simp only [h7, ↓reduceDIte]; exact metaEq_fail _ _ hf.1 hf.2.1 (-7)
            · simp only [h7, Bool.false_eq_true, ↓reduceDIte]
              have hs : MetaEq s1 s2 := scan_lzma2_from_metaEq buf dstart end_v rem_u hf
              have hd : dend1 = dend2 := metaEq_rc hs
              have hc : clen1 = clen2 := by dsimp only [clen1, clen2]; rw [hd]
              have hu : ulen1 = ulen2 := metaEq_get hs 3 (by omega) (by omega)
              have hbp : bpad1 = bpad2 := by dsimp only [bpad1, bpad2]; rw [hc]
              have htl : tail1 = tail2 := by dsimp only [tail1, tail2]; rw [hbp]
              rw [hd, hc, hu, hbp, htl]
              by_cases h8 : dend2 < 0
              · simp only [h8, ↓reduceDIte]; exact hs
              · simp only [h8, ↓reduceDIte]
                by_cases h9 : (if _h : (has_c && (!(decide (c_val = clen2)))) = true then true
                  else if _h : (has_u && (!(decide (u_val = ulen2)))) = true then true
                  else if _h : tail2 > end_v - dend2 then true
                  else !(xz_checked_zeros_ok_p_typed buf dend2 (dend2 + bpad2))) = true
                · simp only [h9, ↓reduceDIte]; exact metaEq_fail _ _ hs.1 hs.2.1 (-9)
                · simp only [h9, Bool.false_eq_true, ↓reduceDIte]
                  exact metaEq_put hs 0 (dend2 + tail2) (by omega) (by omega)

private theorem scan_blocks_fwd_metaEq (buf : List Int)
    (p end_v blocks_seen tot_u max_b max_u check_sz flags max_dict rem : Int) (hrem : rem ≥ 0)
    {m1 m2 : List Int} (h : MetaEq m1 m2) :
    MetaEq (xz_checked_scan_blocks_fwd_typed buf p end_v blocks_seen tot_u max_b max_u check_sz flags max_dict rem m1 hrem)
           (xz_checked_scan_blocks_fwd_typed buf p end_v blocks_seen tot_u max_b max_u check_sz flags max_dict rem m2 hrem) := by
  induction hn : rem.toNat generalizing p blocks_seen tot_u rem m1 m2
  · have hle : rem ≤ 0 := by omega
    unfold xz_checked_scan_blocks_fwd_typed
    simp only [hle, ↓reduceDIte]; exact metaEq_fail _ _ h.1 h.2.1 (-4)
  · rename_i k ih
    have hgt : ¬ (rem ≤ 0) := by omega
    unfold xz_checked_scan_blocks_fwd_typed
    simp only [hgt, ↓reduceDIte]
    split
    · exact metaEq_fail _ _ h.1 h.2.1 (-4)
    · split
      · exact metaEq_put (metaEq_put (metaEq_put h 0 p (by omega) (by omega))
          2 blocks_seen (by omega) (by omega)) 3 tot_u (by omega) (by omega)
      · split
        · exact metaEq_fail _ _ h.1 h.2.1 (-6)
        · have hb := validate_block_fwd_metaEq buf p end_v check_sz flags max_dict (max_u - tot_u) h
          rw [metaEq_rc hb]
          split
          · exact hb
          · rw [metaEq_get hb 3 (by omega) (by omega)]
            exact ih _ (blocks_seen + 1) _ (rem - 1) (by omega) hb (by omega)

private theorem verify_one_block_lockstep_metaEq (buf : List Int)
    (bcur rcur idx_off crc_pos check_sz max_u : Int) {m1 m2 : List Int} (h : MetaEq m1 m2) :
    MetaEq (xz_checked_verify_one_block_lockstep_typed buf bcur rcur idx_off crc_pos check_sz max_u m1)
           (xz_checked_verify_one_block_lockstep_typed buf bcur rcur idx_off crc_pos check_sz max_u m2) := by
  unfold xz_checked_verify_one_block_lockstep_typed
  extract_lets b0 hsz dstart r1 dend1 clen1 ulen1 n1 unp n2 unc exp1 bpad1 nb1 r2 dend2 clen2 ulen2 exp2 bpad2 nb2
  have hs : MetaEq r1 r2 := scan_lzma2_from_metaEq buf dstart idx_off max_u h
  have hd : dend1 = dend2 := metaEq_rc hs
  have hc : clen1 = clen2 := by dsimp only [clen1, clen2]; rw [hd]
  have hu : ulen1 = ulen2 := metaEq_get hs 3 (by omega) (by omega)
  have he : exp1 = exp2 := by dsimp only [exp1, exp2]; rw [hc]
  have hbp : bpad1 = bpad2 := by dsimp only [bpad1, bpad2]; rw [hc]
  have hnb : nb1 = nb2 := by dsimp only [nb1, nb2]; rw [hd, hbp]
  rw [hd, hu, he, hnb]
  split
  · exact hs
  · split
    · exact metaEq_fail _ _ hs.1 hs.2.1 (-9)
    · exact metaEq_put (metaEq_put hs 0 nb2 (by omega) (by omega)) 3 n2 (by omega) (by omega)

private theorem verify_blocks_lockstep_metaEq (buf : List Int)
    (bcur rcur idx_off crc_pos rem check_sz max_u : Int) (hrem : rem ≥ 0)
    {m1 m2 : List Int} (h : MetaEq m1 m2) :
    MetaEq (xz_checked_verify_blocks_lockstep_typed buf bcur rcur idx_off crc_pos rem check_sz max_u m1 hrem)
           (xz_checked_verify_blocks_lockstep_typed buf bcur rcur idx_off crc_pos rem check_sz max_u m2 hrem) := by
  induction hn : rem.toNat generalizing bcur rcur rem m1 m2
  · have hle : rem ≤ 0 := by omega
    unfold xz_checked_verify_blocks_lockstep_typed
    simp only [hle, ↓reduceDIte]
    split
    · exact metaEq_put h 0 0 (by omega) (by omega)
    · exact metaEq_fail _ _ h.1 h.2.1 (-9)
  · rename_i k ih
    have hgt : ¬ (rem ≤ 0) := by omega
    unfold xz_checked_verify_blocks_lockstep_typed
    simp only [hgt, ↓reduceDIte]
    have hb := verify_one_block_lockstep_metaEq buf bcur rcur idx_off crc_pos check_sz max_u h
    rw [metaEq_rc hb]
    split
    · exact hb
    · rw [metaEq_get hb 3 (by omega) (by omega)]
      exact ih _ _ (rem - 1) (by omega) hb (by omega)

private theorem validate_stream_core_metaEq (buf : List Int)
    (pos end_v flags max_b max_u max_d : Int) (m1 m2 : List Int)
    (h1 : 10 ≤ aI64VecLenTyped m1) (h2 : 10 ≤ aI64VecLenTyped m2) :
    MetaEq (xz_checked_validate_stream_core_typed buf pos end_v flags max_b max_u max_d m1)
           (xz_checked_validate_stream_core_typed buf pos end_v flags max_b max_u max_d m2) := by
  unfold xz_checked_validate_stream_core_typed
  dsimp only
  let ct := xz_checked_check_stream_header_typed buf pos flags
  by_cases hc1 : ct < 0
  · simp only [ct] at hc1; simp only [hc1, ↓reduceDIte]; exact metaEq_fail m1 m2 h1 h2 ct
  · simp only [ct] at hc1; simp only [hc1, ↓reduceDIte]
    let csz := xz_checked_xz_check_size_typed ct
    let bstart := pos + 12
    let m0a := xz_checked_meta_write_typed m1 0 ct 0 0 0 0 0 csz 0 0
    let m0b := xz_checked_meta_write_typed m2 0 ct 0 0 0 0 0 csz 0 0
    have hm0 : MetaEq m0a m0b := metaEq_write m1 m2 h1 h2 0 ct 0 0 0 0 0 csz 0 0
    let m1a := xz_checked_scan_blocks_from_typed buf bstart end_v max_b max_u csz flags max_d m0a
    let m1b := xz_checked_scan_blocks_from_typed buf bstart end_v max_b max_u csz flags max_d m0b
    have hs1 : MetaEq m1a m1b := by
      dsimp only [m1a, m1b]; unfold xz_checked_scan_blocks_from_typed
      exact scan_blocks_fwd_metaEq buf bstart end_v 0 0 max_b max_u csz flags max_d _ _ hm0
    have hio : xz_checked_xz_meta_rc_typed m1a = xz_checked_xz_meta_rc_typed m1b := metaEq_rc hs1
    by_cases hc2 : xz_checked_xz_meta_rc_typed m1b < 0
    · have hc2a : xz_checked_xz_meta_rc_typed m1a < 0 := by omega
      dsimp only [m1a, m1b, m0a, m0b, bstart, csz, ct] at hc2 hc2a
      simp only [hc2, hc2a, ↓reduceDIte]; exact hs1
    · have hc2a : ¬ (xz_checked_xz_meta_rc_typed m1a < 0) := by omega
      dsimp only [m1a, m1b, m0a, m0b, bstart, csz, ct] at hc2 hc2a
      simp only [hc2, hc2a, ↓reduceDIte]
      have hcnt : xz_checked_get_i64_typed m1a 2 = xz_checked_get_i64_typed m1b 2 := metaEq_get hs1 2 (by omega) (by omega)
      have htot : xz_checked_get_i64_typed m1a 3 = xz_checked_get_i64_typed m1b 3 := metaEq_get hs1 3 (by omega) (by omega)
      let m2a := xz_checked_validate_index_and_footer_typed buf pos end_v (xz_checked_xz_meta_rc_typed m1a) (xz_checked_get_i64_typed m1a 2) ct flags max_b max_u m1a
      let m2b := xz_checked_validate_index_and_footer_typed buf pos end_v (xz_checked_xz_meta_rc_typed m1b) (xz_checked_get_i64_typed m1b 2) ct flags max_b max_u m1b
      have hi : MetaEq m2a m2b := by
        dsimp only [m2a, m2b]; rw [hio, hcnt]
        exact validate_index_and_footer_metaEq buf pos end_v _ _ ct flags max_b max_u hs1
      have hrec : xz_checked_xz_meta_rc_typed m2a = xz_checked_xz_meta_rc_typed m2b := metaEq_rc hi
      by_cases hc3 : xz_checked_xz_meta_rc_typed m2b < 0
      · have hc3a : xz_checked_xz_meta_rc_typed m2a < 0 := by omega
        dsimp only [m2a, m2b, m1a, m1b, m0a, m0b, bstart, csz, ct] at hc3 hc3a
        simp only [hc3, hc3a, ↓reduceDIte]; exact hi
      · have hc3a : ¬ (xz_checked_xz_meta_rc_typed m2a < 0) := by omega
        dsimp only [m2a, m2b, m1a, m1b, m0a, m0b, bstart, csz, ct] at hc3 hc3a
        simp only [hc3, hc3a, ↓reduceDIte]
        by_cases hc4 : xz_checked_get_i64_typed m1b 2 < 0
        · have hc4a : xz_checked_get_i64_typed m1a 2 < 0 := by omega
          dsimp only [m1a, m1b, m0a, m0b, bstart, csz, ct] at hc4 hc4a
          simp only [hc4, hc4a, ↓reduceDIte]; exact metaEq_fail _ _ hi.1 hi.2.1 (-5)
        · have hc4a : ¬ (xz_checked_get_i64_typed m1a 2 < 0) := by omega
          dsimp only [m1a, m1b, m0a, m0b, bstart, csz, ct] at hc4 hc4a
          simp only [hc4, hc4a, ↓reduceDIte]
          have hcnt_a0 : 0 ≤ xz_checked_get_i64_typed m1a 2 := by
            have : ¬ (xz_checked_get_i64_typed m1a 2 < 0) := hc4a
            omega
          have hcnt_b0 : 0 ≤ xz_checked_get_i64_typed m1b 2 := by
            have : ¬ (xz_checked_get_i64_typed m1b 2 < 0) := hc4
            omega
          have hfend : xz_checked_get_i64_typed m2a 6 = xz_checked_get_i64_typed m2b 6 :=
            metaEq_get hi 6 (by omega) (by omega)
          have hbe : xz_checked_verify_blocks_lockstep_typed buf bstart (xz_checked_xz_meta_rc_typed m2a) (xz_checked_xz_meta_rc_typed m1a) (xz_checked_get_i64_typed m2a 6 - 16) (xz_checked_get_i64_typed m1a 2) csz max_u m2a hcnt_a0 =
              xz_checked_verify_blocks_lockstep_typed buf bstart (xz_checked_xz_meta_rc_typed m2b) (xz_checked_xz_meta_rc_typed m1b) (xz_checked_get_i64_typed m2b 6 - 16) (xz_checked_get_i64_typed m1b 2) csz max_u m2a hcnt_b0 := by
            simp only [hrec, hio, hfend, hcnt]
          have hb : MetaEq
              (xz_checked_verify_blocks_lockstep_typed buf bstart (xz_checked_xz_meta_rc_typed m2a) (xz_checked_xz_meta_rc_typed m1a) (xz_checked_get_i64_typed m2a 6 - 16) (xz_checked_get_i64_typed m1a 2) csz max_u m2a hcnt_a0)
              (xz_checked_verify_blocks_lockstep_typed buf bstart (xz_checked_xz_meta_rc_typed m2b) (xz_checked_xz_meta_rc_typed m1b) (xz_checked_get_i64_typed m2b 6 - 16) (xz_checked_get_i64_typed m1b 2) csz max_u m2b hcnt_b0) := by
            rw [hbe]; exact verify_blocks_lockstep_metaEq buf bstart _ _ _ _ csz max_u hcnt_b0 hi
          have hrcb := metaEq_rc hb
          split
          · rename_i hc5a
            have hc5b : xz_checked_xz_meta_rc_typed (xz_checked_verify_blocks_lockstep_typed buf bstart (xz_checked_xz_meta_rc_typed m2b) (xz_checked_xz_meta_rc_typed m1b) (xz_checked_get_i64_typed m2b 6 - 16) (xz_checked_get_i64_typed m1b 2) csz max_u m2b hcnt_b0) < 0 := by
              rw [← hrcb]; exact hc5a
            dsimp only [m2b, m1b, m0b, bstart, csz, ct] at hc5b
            simp only [hc5b, ↓reduceDIte]; exact hb
          · rename_i hc5a
            have hc5b : ¬ (xz_checked_xz_meta_rc_typed (xz_checked_verify_blocks_lockstep_typed buf bstart (xz_checked_xz_meta_rc_typed m2b) (xz_checked_xz_meta_rc_typed m1b) (xz_checked_get_i64_typed m2b 6 - 16) (xz_checked_get_i64_typed m1b 2) csz max_u m2b hcnt_b0) < 0) := by
              rw [← hrcb]; exact hc5a
            dsimp only [m2b, m1b, m0b, bstart, csz, ct] at hc5b
            simp only [hc5b, ↓reduceDIte]
            have hnp_eq : xz_checked_scan_stream_pad_from_typed buf (xz_checked_get_i64_typed m2a 6) end_v =
                xz_checked_scan_stream_pad_from_typed buf (xz_checked_get_i64_typed m2b 6) end_v := by
              rw [hfend]
            have hp0 := metaEq_put hb 0 (xz_checked_scan_stream_pad_from_typed buf (xz_checked_get_i64_typed m2b 6) end_v) (by omega) (by omega)
            have hp3 := metaEq_put hp0 3 (xz_checked_get_i64_typed m1b 3) (by omega) (by omega)
            dsimp only [m2a, m2b, m1a, m1b, m0a, m0b, bstart, csz, ct] at hnp_eq htot hp3
            rw [hnp_eq, htot]
            exact hp3

/-- Universal Theorem 17: For any `>= 10`-slot `meta` buffer, `xz-validate-into` returns
    the exact same status `rc` as `xz-validate` (independent of initial contents of `meta`),
    and `xz-valid?` holds if and only if `xz-validate > 0`. -/
theorem xz_valid_iff_rc_pos_universal
    (buf mt : List Int) (pos end_v flags max_b max_u max_d : Int)
    (hm : 10 ≤ aI64VecLenTyped mt) :
    xz_checked_xz_meta_rc_typed
      (xz_checked_xz_validate_into_typed buf pos end_v flags max_b max_u max_d mt) =
      xz_checked_xz_validate_typed buf pos end_v flags max_b max_u max_d ∧
    (xz_checked_xz_valid_p_typed buf pos end_v flags max_b max_u max_d = true ↔
      0 < xz_checked_xz_validate_typed buf pos end_v flags max_b max_u max_d) := by
  refine ⟨?_, ?_⟩
  · unfold xz_checked_xz_validate_typed
    have hmnew : 10 ≤ aI64VecLenTyped xz_checked_xz_meta_new_typed := by decide
    apply metaEq_rc
    unfold xz_checked_xz_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega,
               show ¬ (aI64VecLenTyped xz_checked_xz_meta_new_typed < 10) by omega, ↓reduceDIte]
    by_cases hbad : (if _h : (!(xz_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v)) = true then true
      else if _h : (!(xz_checked_xz_flags_valid_p_typed flags)) = true then true
      else if _h : max_b < 0 then true
      else if _h : max_u < 0 then true
      else decide (max_d < 0)) = true
    · rw [dite_eq_left_iff.mpr (fun h => absurd hbad h), dite_eq_left_iff.mpr (fun h => absurd hbad h)]
      exact metaEq_fail mt xz_checked_xz_meta_new_typed hm hmnew (-1)
    · rw [dite_eq_right_iff.mpr (fun h => absurd h hbad), dite_eq_right_iff.mpr (fun h => absurd h hbad)]
      by_cases htr : end_v - pos < 32
      · simp only [htr, ↓reduceDIte]
        exact metaEq_fail mt xz_checked_xz_meta_new_typed hm hmnew (-2)
      · simp only [htr, ↓reduceDIte]
        exact validate_stream_core_metaEq buf pos end_v flags max_b max_u max_d mt xz_checked_xz_meta_new_typed hm hmnew
  · unfold xz_checked_xz_valid_p_typed
    simp only [decide_eq_true_eq]

private theorem vli_enc_len_ge1 (v acc rem : Int) (hrem : rem ≥ 0)
    (hv : 0 ≤ v) (hr : 1 ≤ rem) :
    acc + 1 ≤ xz_checked_vli_enc_len_typed v acc rem hrem := by
  unfold xz_checked_vli_enc_len_typed
  simp only [show ¬ (rem ≤ 0) by omega, show ¬ (v < 0) by omega, ↓reduceDIte]
  split
  · omega
  · have hmon : ∀ (v' a' r' : Int) (hr' : r' ≥ 0), a' ≤ xz_checked_vli_enc_len_typed v' a' r' hr' := by
      intro v' a' r' hr'
      fun_induction xz_checked_vli_enc_len_typed v' a' r' hr'
      · omega
      · omega
      · omega
      · rename_i ih; omega
    exact hmon _ _ _ _

/-- Universal Theorem 18: `xz-encode-raw-size` returns `-1` for `src_len < 0` or
    `src_len > 1073741824` and `>= 52` for all valid `0 <= src_len <= 1073741824`;
    `xz-encode-raw-check` returns `-1` on invalid arguments/bounds, `-12` on undersized
    `dst[wp..dst_len)`, and exact `xz-encode-raw-size src_len` when capacity suffices. -/
theorem xz_encode_raw_size_and_check_universal (src_len dst_len wp : Int) :
    ((src_len < 0 ∨ src_len > 1073741824) → xz_checked_xz_encode_raw_size_typed src_len = -1) ∧
    (0 ≤ src_len → src_len ≤ 1073741824 → 52 ≤ xz_checked_xz_encode_raw_size_typed src_len) ∧
    ((xz_checked_xz_encode_raw_size_typed src_len < 0 ∨ dst_len < 0 ∨ wp < 0 ∨ wp > dst_len) →
      xz_checked_xz_encode_raw_check_typed src_len dst_len wp = -1) ∧
    (0 ≤ xz_checked_xz_encode_raw_size_typed src_len →
     0 ≤ dst_len → 0 ≤ wp → wp ≤ dst_len →
      (dst_len - wp < xz_checked_xz_encode_raw_size_typed src_len →
        xz_checked_xz_encode_raw_check_typed src_len dst_len wp = -12) ∧
      (xz_checked_xz_encode_raw_size_typed src_len ≤ dst_len - wp →
        xz_checked_xz_encode_raw_check_typed src_len dst_len wp =
          xz_checked_xz_encode_raw_size_typed src_len)) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold xz_checked_xz_encode_raw_size_typed
    rcases hbad with hlo | hhi
    · simp only [decide_eq_true hlo, Bool.true_or, ↓reduceDIte]
    · simp only [decide_eq_true hhi, Bool.or_true, ↓reduceDIte]
  · intro h0 hhi
    unfold xz_checked_xz_encode_raw_size_typed; dsimp only
    simp only [show ((decide (src_len < 0)) || (decide (src_len > 1073741824))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, ↓reduceDIte]
    have hchunks : 0 ≤ (if _h : src_len = 0 then 0 else aFxShrInt (aFxAddInt src_len 65535) 16) := by
      split
      · omega
      · unfold aFxShrInt aFxAddInt; dsimp only
        have hw16 : aFxWrap 16 = 16 := fxWrap_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega)
        have hwsrc : aFxWrap src_len = src_len := fxWrap_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega)
        have hw65535 : aFxWrap 65535 = 65535 := fxWrap_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega)
        have hwsum : aFxWrap (src_len + 65535) = src_len + 65535 := fxWrap_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega)
        rw [hw16, hwsrc, hw65535, hwsum, hwsum]
        have hs : (Int.emod 16 64).toNat = 16 := by decide
        rw [hs]
        have hd0 : 0 ≤ Int.fdiv (src_len + 65535) ((2 : Int) ^ 16) := by rw [Int.fdiv_eq_ediv]; omega
        have hd1 : Int.fdiv (src_len + 65535) ((2 : Int) ^ 16) < aFxHalf := by
          rw [Int.fdiv_eq_ediv]; simp only [aFxHalf]; omega
        rw [fxWrap_of_bounds (by simp only [aFxHalf]; omega) hd1]
        exact hd0
    have hlz : 1 ≤ src_len + (if _h : src_len = 0 then 0 else aFxShrInt (aFxAddInt src_len 65535) 16) * 3 + 1 := by omega
    have hbpad := pad4_len_exact (src_len + (if _h : src_len = 0 then 0 else aFxShrInt (aFxAddInt src_len 65535) 16) * 3 + 1)
    have hv1 := vli_enc_len_ge1 (16 + (src_len + (if _h : src_len = 0 then 0 else aFxShrInt (aFxAddInt src_len 65535) 16) * 3 + 1)) 0 9 (by omega) (by omega) (by omega)
    have hv2 := vli_enc_len_ge1 src_len 0 9 (by omega) h0 (by omega)
    have hipad := pad4_len_exact (2 + xz_checked_vli_enc_len_typed (16 + (src_len + (if _h : src_len = 0 then 0 else aFxShrInt (aFxAddInt src_len 65535) 16) * 3 + 1)) 0 9 + xz_checked_vli_enc_len_typed src_len 0 9)
    -- When lzma_len >= 1, lzma_len + pad4(lzma_len) >= 4; and ibody >= 4 -> ibody + pad4 + 4 >= 8
    have hlz4 : 4 ≤ (src_len + (if _h : src_len = 0 then 0 else aFxShrInt (aFxAddInt src_len 65535) 16) * 3 + 1) +
        xz_checked_pad4_len_typed (src_len + (if _h : src_len = 0 then 0 else aFxShrInt (aFxAddInt src_len 65535) 16) * 3 + 1) := by
      omega
    omega
  · intro hbad
    unfold xz_checked_xz_encode_raw_check_typed; dsimp only
    rcases hbad with h1 | h2 | h3 | h4
    · simp only [decide_eq_true h1, Bool.true_or, ↓reduceDIte]
    · simp only [decide_eq_true h2, Bool.or_true, Bool.true_or, ↓reduceDIte]
    · simp only [decide_eq_true h3, Bool.or_true, Bool.true_or, ↓reduceDIte]
    · simp only [decide_eq_true h4, Bool.or_true, ↓reduceDIte]
  · intro hsz hd hwp hle
    refine ⟨?_, ?_⟩
    · intro hcap
      unfold xz_checked_xz_encode_raw_check_typed; dsimp only
      simp only [show ((((decide (xz_checked_xz_encode_raw_size_typed src_len < 0)) || (decide (dst_len < 0))) || (decide (wp < 0))) || (decide (wp > dst_len))) = false by
                   simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                 Bool.false_eq_true, hcap, ↓reduceDIte]
    · intro hcap
      unfold xz_checked_xz_encode_raw_check_typed; dsimp only
      simp only [show ((((decide (xz_checked_xz_encode_raw_size_typed src_len < 0)) || (decide (dst_len < 0))) || (decide (wp < 0))) || (decide (wp > dst_len))) = false by
                   simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                 Bool.false_eq_true, show ¬ (dst_len - wp < xz_checked_xz_encode_raw_size_typed src_len) by omega, ↓reduceDIte]

/-- Universal Theorem 19: `xz-encode-raw-into` unconditionally preserves `aU8VecLenTyped dst`,
    and leaves `dst` completely untouched (`= dst`) on any invalid argument (`-1`) or
    undersized destination buffer (`-12`). -/
theorem xz_encode_raw_into_error_leaves_dst_untouched_universal
    (src dst : List Int) (src_off src_len wp : Int) :
    aU8VecLenTyped (xz_checked_xz_encode_raw_into_typed src src_off src_len dst wp) =
      aU8VecLenTyped dst ∧
    ((xz_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = false ∨
      xz_checked_xz_encode_raw_check_typed src_len (aU8VecLenTyped dst) wp < 0) →
      xz_checked_xz_encode_raw_into_typed src src_off src_len dst wp = dst) := by
  refine ⟨?_, ?_⟩
  · unfold xz_checked_xz_encode_raw_into_typed
    split
    · rfl
    · split
      · rfl
      · extract_lets chunks lzma_len bpad unp u_vlen s_vlen ibody ipad idx_len bs_raw payload_crc ic0 icrc fc0 fcrc d0 d1 p_pad d2 ioff d3 d4 d5 foff d6 d7
        rw [put_u8_len, put_u8_len]
        dsimp only [d7]; rw [put_u8_len, put_u8_len]
        dsimp only [d6]; rw [put_le32_len, put_le32_len]
        dsimp only [d5]; rw [put_le32_len, put_pad_zeros_len]
        dsimp only [d4]; rw [put_vli_loop_len, put_vli_loop_len]
        dsimp only [d3]; rw [put_u8_len, put_u8_len]
        dsimp only [d2]; rw [put_le32_len, put_pad_zeros_len]
        dsimp only [d1]; rw [write_lzma2_raw_loop_len]
        dsimp only [d0]; exact write_xz_headers_len dst wp
  · intro hbad
    unfold xz_checked_xz_encode_raw_into_typed
    rcases hbad with hsp | hchk
    · simp only [hsp, Bool.not_false, ↓reduceDIte]
    · by_cases esp : xz_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = true
      · simp only [esp, Bool.not_true, Bool.false_eq_true, decide_eq_true hchk, ↓reduceDIte]
      · simp only [Bool.eq_false_iff.mpr esp, Bool.not_false, ↓reduceDIte]

/-! ## Section 3: Concrete End-to-End Witness Theorems (Theorems 20..23, `Classical.choose` Buffers) -/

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
    xz_checked_get_u8_typed (sparseBuf n f) j = f j.toNat := by
  unfold xz_checked_get_u8_typed sparseBuf aU8VecLenTyped aU8VecRefTyped aU8Wrap
  have hspec := Classical.choose_spec (sparseBuf_exists n f)
  rw [hspec.1]
  have hlt : j.toNat < n := by omega
  simp only [show ((decide (j ≥ 0)) && (decide (j < Int.ofNat n))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq, Int.ofNat_eq_natCast]; omega,
             ↓reduceDIte, show ¬ (j < 0) by omega, ↓reduceIte,
             hspec.2 j.toNat hlt, Option.getD_some]
  omega

private theorem sparseBuf_get_le32 (n : Nat) (f : Nat → Int) (p : Nat)
    (hp : p + 4 ≤ n)
    (hf0 : 0 ≤ f p ∧ f p < 256) (hf1 : 0 ≤ f (p + 1) ∧ f (p + 1) < 256)
    (hf2 : 0 ≤ f (p + 2) ∧ f (p + 2) < 256) (hf3 : 0 ≤ f (p + 3) ∧ f (p + 3) < 256) :
    xz_checked_get_le32_typed (sparseBuf n f) (p : Int) =
      (f p + f (p + 1) * 256) + (f (p + 2) * 65536 + f (p + 3) * 16777216) := by
  unfold xz_checked_get_le32_typed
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

private theorem get_u8_put_u8_same (xs : List Int) (i v : Int)
    (hi0 : 0 ≤ i) (hi1 : i < aU8VecLenTyped xs) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    xz_checked_get_u8_typed (xz_checked_put_u8_typed xs i v) i = v := by
  unfold xz_checked_get_u8_typed xz_checked_put_u8_typed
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
    xz_checked_get_u8_typed (xz_checked_put_u8_typed xs i v) j = xz_checked_get_u8_typed xs j := by
  unfold xz_checked_put_u8_typed
  split
  · rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    unfold xz_checked_get_u8_typed
    rw [u8Len_set]
    split
    · rename_i hj
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hj
      unfold aU8VecRefTyped aU8VecSetTyped
      simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
                 List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]
    · rfl
  · rfl

private theorem get_u8_put_le32_disjoint (xs : List Int) (p j v : Int)
    (hdisj : j < p ∨ p + 4 ≤ j) :
    xz_checked_get_u8_typed (xz_checked_put_le32_typed xs p v) j = xz_checked_get_u8_typed xs j := by
  unfold xz_checked_put_le32_typed
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_u8_put_le32_hit (xs : List Int) (p v : Int)
    (hp0 : 0 ≤ p) (hp4 : p + 4 ≤ aU8VecLenTyped xs) :
    xz_checked_get_u8_typed (xz_checked_put_le32_typed xs p v) p = aFxAndInt v 255 ∧
    xz_checked_get_u8_typed (xz_checked_put_le32_typed xs p v) (p + 1) = aFxAndInt (aFxShrInt v 8) 255 ∧
    xz_checked_get_u8_typed (xz_checked_put_le32_typed xs p v) (p + 2) = aFxAndInt (aFxShrInt v 16) 255 ∧
    xz_checked_get_u8_typed (xz_checked_put_le32_typed xs p v) (p + 3) = aFxAndInt (aFxShrInt v 24) 255 := by
  have hb0 := aFxAndInt_mask_bounds v 255 (by omega) (by omega)
  have hb1 := aFxAndInt_mask_bounds (aFxShrInt v 8) 255 (by omega) (by omega)
  have hb2 := aFxAndInt_mask_bounds (aFxShrInt v 16) 255 (by omega) (by omega)
  have hb3 := aFxAndInt_mask_bounds (aFxShrInt v 24) 255 (by omega) (by omega)
  have h255 : ∀ x : Int, aFxAndInt x 255 ≤ 255 := by
    intro x
    unfold aFxAndInt
    have hm : (Int.emod 255 aFxModVal).toNat = 255 := by decide
    rw [hm]
    have hlt : ((Int.emod x aFxModVal).toNat &&& 255) < 2 ^ 8 :=
      Nat.and_lt_two_pow _ (by omega)
    rw [fxWrap_of_bounds (by simp only [aFxHalf, Int.ofNat_eq_natCast]; omega)
                         (by simp only [aFxHalf, Int.ofNat_eq_natCast]; omega)]
    simp only [Int.ofNat_eq_natCast]; omega
  unfold xz_checked_put_le32_typed
  refine ⟨?_, ?_, ?_, ?_⟩
  · rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same _ _ _ hp0 (by omega) hb0.1 (h255 _)
  · rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len]; omega) hb1.1 (h255 _)
  · rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len]; omega) hb2.1 (h255 _)
  · exact get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len, put_u8_len]; omega) hb3.1 (h255 _)

private theorem crc32_loop_step (buf : List Int) (i end_v c rem : Int)
    (hrem : rem ≥ 0) (hi : i < end_v) (hr : 0 < rem) :
    xz_checked_crc32_loop_typed buf i end_v c rem hrem =
      xz_checked_crc32_loop_typed buf (i + 1) end_v
        (xz_checked_crc32_step_byte_typed c (xz_checked_get_u8_typed buf i)) (rem - 1) (by omega) := by
  conv => lhs; unfold xz_checked_crc32_loop_typed
  simp only [show ¬ (i ≥ end_v) by omega, show ¬ (rem ≤ 0) by omega, ↓reduceDIte]

private theorem crc32_loop_step_val (buf : List Int) (i end_v c b c' rem : Int)
    (hrem : rem ≥ 0) (hi : i < end_v) (hr : 0 < rem)
    (hb : xz_checked_get_u8_typed buf i = b)
    (hc : xz_checked_crc32_step_byte_typed c b = c') :
    xz_checked_crc32_loop_typed buf i end_v c rem hrem =
      xz_checked_crc32_loop_typed buf (i + 1) end_v c' (rem - 1) (by omega) := by
  rw [crc32_loop_step buf i end_v c rem hrem hi hr, hb, hc]

private theorem put_i64_rc_0 (mt : List Int) (v : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    xz_checked_xz_meta_rc_typed (xz_checked_put_i64_typed mt 0 v) = v := by
  unfold xz_checked_xz_meta_rc_typed xz_checked_get_i64_typed
  rw [put_i64_len]
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
  exact put_i64_ref_same mt 0 v (by omega) (by omega)

private theorem get_i64_put_same (mt : List Int) (i v : Int)
    (hi0 : 0 ≤ i) (hi1 : i < aI64VecLenTyped mt) :
    xz_checked_get_i64_typed (xz_checked_put_i64_typed mt i v) i = v := by
  unfold xz_checked_get_i64_typed
  rw [put_i64_len]
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact put_i64_ref_same mt i v hi0 hi1

private theorem validate_index_and_footer_ok (buf m0 : List Int)
    (pos end_v ioff blocks_seen ct flags max_b max_u c_next cnt rec_end crc_pos foff bs_raw next_pos spad_bit : Int)
    (h0 : xz_checked_get_u8_typed buf ioff = 0)
    (hcnext : xz_checked_vli_next_typed buf (ioff + 1) end_v 0 9 = c_next) (hcnext0 : 0 ≤ c_next)
    (hcnt : xz_checked_vli_val_typed buf (ioff + 1) end_v 0 0 0 9 = cnt)
    (hcnt0 : 0 ≤ cnt) (hcnt_le : cnt ≤ max_b) (hcnt_eq : cnt = blocks_seen)
    (m1 : List Int)
    (hscan : xz_checked_scan_index_records_typed buf c_next end_v cnt (ioff - (pos + 12)) 0 0 max_u m0 (by omega) = m1)
    (hrec : xz_checked_xz_meta_rc_typed m1 = rec_end) (hrec0 : 0 ≤ rec_end)
    (hcrc_pos : rec_end + xz_checked_pad4_len_typed (rec_end - ioff) = crc_pos)
    (hfoff : crc_pos + 4 = foff) (hfoff_le : foff ≤ end_v)
    (hpadz : xz_checked_zeros_ok_p_typed buf rec_end crc_pos = true)
    (hcrc : xz_checked_xz_crc32_typed buf ioff (crc_pos - ioff) = xz_checked_get_le32_typed buf crc_pos)
    (hf12 : 12 ≤ end_v - foff)
    (hm0 : xz_checked_get_u8_typed buf (foff + 10) = 89)
    (hm1 : xz_checked_get_u8_typed buf (foff + 11) = 90)
    (hff0 : xz_checked_get_u8_typed buf (foff + 8) = 0)
    (hff1 : xz_checked_get_u8_typed buf (foff + 9) = ct)
    (hfcrc : xz_checked_get_le32_typed buf foff = xz_checked_xz_crc32_typed buf (foff + 4) 6)
    (hbs : xz_checked_get_le32_typed buf (foff + 4) = bs_raw)
    (hbs_lo : 8 ≤ (bs_raw + 1) * 4) (hbs_eq : (bs_raw + 1) * 4 = foff - ioff)
    (hnp : xz_checked_scan_stream_pad_from_typed buf (foff + 12) end_v = next_pos)
    (htr : ¬ (next_pos < end_v) ∨ aFxAndInt flags 1 ≠ 0)
    (hspad : (if _h : next_pos > foff + 12 then 1 else 0) = spad_bit) :
    xz_checked_validate_index_and_footer_typed buf pos end_v ioff blocks_seen ct flags max_b max_u m0 =
      xz_checked_put_i64_typed
        (xz_checked_put_i64_typed
          (xz_checked_put_i64_typed
            (xz_checked_put_i64_typed m1 0 c_next) 5 ioff) 6 (foff + 12)) 9
        (aFxOrInt (xz_checked_get_i64_typed m1 9) spad_bit) := by
  unfold xz_checked_validate_index_and_footer_typed
  simp only [h0, hcnext, hcnt, decide_true, Bool.not_true, Bool.false_eq_true,
             show ¬ (c_next < 0) by omega, show ¬ (cnt < 0) by omega,
             show ¬ (cnt > max_b) by omega,
             show decide (cnt = blocks_seen) = true from decide_eq_true hcnt_eq, ↓reduceDIte]
  rw [hscan]
  simp only [hrec, show ¬ (rec_end < 0) by omega, hcrc_pos, hfoff,
             show ¬ (foff > end_v) by omega, hpadz, hcrc,
             decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  unfold xz_checked_validate_footer_fwd_typed
  simp only [show ¬ (end_v - foff < 12) by omega, hm0, hm1, hff0, hff1, hfcrc, hbs,
             hbs_eq, show ¬ (foff - ioff < 8) by omega, hnp, hspad,
             decide_true, decide_false, Bool.not_true, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
  rcases htr with hge | hfl
  · simp only [decide_eq_false hge, Bool.false_and, Bool.false_eq_true, ↓reduceDIte]
  · simp only [decide_eq_false hfl, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]

private theorem crc32_loop_done (buf : List Int) (i end_v c rem : Int)
    (hrem : rem ≥ 0) (hi : i ≥ end_v) :
    xz_checked_crc32_loop_typed buf i end_v c rem hrem = aFxXorInt c 4294967295 := by
  unfold xz_checked_crc32_loop_typed
  simp only [hi, ↓reduceDIte]

private def vec123456789Byte (i : Nat) : Int :=
  match i with
  | 0 => 49 | 1 => 50 | 2 => 51 | 3 => 52 | 4 => 53
  | 5 => 54 | 6 => 55 | 7 => 56 | 8 => 57 | _ => 0

private noncomputable def witnessVec123456789 : List Int :=
  sparseBuf 9 vec123456789Byte

/-- Witness Theorem 20: Known IEEE 802.3 CRC-32 standard test vector `"123456789"` evaluates
    to `0xCBF43926` (`3421780262`) under `xz-crc32`. -/
theorem witness_crc32_123456789_vector :
    xz_checked_xz_crc32_typed witnessVec123456789 0 9 = 3421780262 := by
  have hlen : aU8VecLenTyped witnessVec123456789 = 9 := sparseBuf_len 9 vec123456789Byte
  unfold xz_checked_xz_crc32_typed
  simp only [show xz_checked_check_span_typed (aU8VecLenTyped witnessVec123456789) 0 9 = true by
               rw [hlen]; decide, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  have h0 : xz_checked_get_u8_typed witnessVec123456789 0 = 49 :=
    sparseBuf_get 9 vec123456789Byte 0 (by omega) (by omega) (by decide) (by decide)
  have h1 : xz_checked_get_u8_typed witnessVec123456789 1 = 50 :=
    sparseBuf_get 9 vec123456789Byte 1 (by omega) (by omega) (by decide) (by decide)
  have h2 : xz_checked_get_u8_typed witnessVec123456789 2 = 51 :=
    sparseBuf_get 9 vec123456789Byte 2 (by omega) (by omega) (by decide) (by decide)
  have h3 : xz_checked_get_u8_typed witnessVec123456789 3 = 52 :=
    sparseBuf_get 9 vec123456789Byte 3 (by omega) (by omega) (by decide) (by decide)
  have h4 : xz_checked_get_u8_typed witnessVec123456789 4 = 53 :=
    sparseBuf_get 9 vec123456789Byte 4 (by omega) (by omega) (by decide) (by decide)
  have h5 : xz_checked_get_u8_typed witnessVec123456789 5 = 54 :=
    sparseBuf_get 9 vec123456789Byte 5 (by omega) (by omega) (by decide) (by decide)
  have h6 : xz_checked_get_u8_typed witnessVec123456789 6 = 55 :=
    sparseBuf_get 9 vec123456789Byte 6 (by omega) (by omega) (by decide) (by decide)
  have h7 : xz_checked_get_u8_typed witnessVec123456789 7 = 56 :=
    sparseBuf_get 9 vec123456789Byte 7 (by omega) (by omega) (by decide) (by decide)
  have h8 : xz_checked_get_u8_typed witnessVec123456789 8 = 57 :=
    sparseBuf_get 9 vec123456789Byte 8 (by omega) (by omega) (by decide) (by decide)
  rw [show (0 + 9 : Int) = 9 by omega,
      crc32_loop_step_val _ 0 9 4294967295 49 2082672712 _ _ (by omega) (by omega) h0 (by decide), show (0 + 1 : Int) = 1 by omega,
      crc32_loop_step_val _ 1 9 2082672712 50 2964110130 _ _ (by omega) (by omega) h1 (by decide), show (1 + 1 : Int) = 2 by omega,
      crc32_loop_step_val _ 2 9 2964110130 51 2008521773 _ _ (by omega) (by omega) h2 (by decide), show (2 + 1 : Int) = 3 by omega,
      crc32_loop_step_val _ 3 9 2008521773 52 1679564636 _ _ (by omega) (by omega) h3 (by decide), show (3 + 1 : Int) = 4 by omega,
      crc32_loop_step_val _ 4 9 1679564636 53 873121251 _ _ (by omega) (by omega) h4 (by decide), show (4 + 1 : Int) = 5 by omega,
      crc32_loop_step_val _ 5 9 873121251 54 4136447134 _ _ (by omega) (by omega) h5 (by decide), show (5 + 1 : Int) = 6 by omega,
      crc32_loop_step_val _ 6 9 4136447134 55 2952566368 _ _ (by omega) (by omega) h6 (by decide), show (6 + 1 : Int) = 7 by omega,
      crc32_loop_step_val _ 7 9 2952566368 56 1696539984 _ _ (by omega) (by omega) h7 (by decide), show (7 + 1 : Int) = 8 by omega,
      crc32_loop_step_val _ 8 9 1696539984 57 873187033 _ _ (by omega) (by omega) h8 (by decide), show (8 + 1 : Int) = 9 by omega,
      crc32_loop_done _ 9 9 873187033 _ _ (by omega)]
  decide

private def minimalEmptyByte (i : Nat) : Int :=
  match i with
  | 0 => 253 | 1 => 55  | 2 => 122 | 3 => 88  | 4 => 90  | 5 => 0    -- XZ Header Magic
  | 6 => 0   | 7 => 0                                                -- Stream Flags (Check Type 0 = None)
  | 8 => 255 | 9 => 18  | 10 => 217 | 11 => 65                       -- Header CRC-32 = 0x41D912FF
  | 12 => 0  | 13 => 0  | 14 => 0   | 15 => 0                        -- Index: ind=0, cnt=0, pad=0,0
  | 16 => 28 | 17 => 223 | 18 => 68 | 19 => 33                       -- Index CRC-32 = 0x2144DF1C
  | 20 => 6  | 21 => 114 | 22 => 158 | 23 => 122                     -- Footer CRC-32 = 0x7A9E7206
  | 24 => 1  | 25 => 0  | 26 => 0   | 27 => 0                        -- Backward_Size raw = 1 (8B)
  | 28 => 0  | 29 => 0                                               -- Footer Flags = 0, 0
  | 30 => 89 | 31 => 90                                              -- Footer Magic "YZ"
  | _ => 0

private noncomputable def witnessMinimalEmptyBuf : List Int :=
  sparseBuf 32 minimalEmptyByte

private noncomputable def witnessPaddedEmptyBuf : List Int :=
  sparseBuf 36 minimalEmptyByte

private theorem crc_step_init_0 : xz_checked_crc32_step_byte_typed 4294967295 0 = 771559538 := by decide
private theorem crc_step_0_0 : xz_checked_crc32_step_byte_typed 771559538 0 = 3190222080 := by decide
private theorem crc_step_0_1 : xz_checked_crc32_step_byte_typed 771559538 1 = 3374439830 := by decide
private theorem crc_step_init_1 : xz_checked_crc32_step_byte_typed 4294967295 1 = 1526341860 := by decide
private theorem crc_step_1_0 : xz_checked_crc32_step_byte_typed 1526341860 0 = 2805849153 := by decide
private theorem crc_step_1_00 : xz_checked_crc32_step_byte_typed 2805849153 0 = 24923354 := by decide
private theorem crc_step_1_000 : xz_checked_crc32_step_byte_typed 24923354 0 = 1711753094 := by decide
private theorem crc_step_1_0000 : xz_checked_crc32_step_byte_typed 1711753094 0 = 79503698 := by decide
private theorem crc_step_1_00001 : xz_checked_crc32_step_byte_typed 79503698 1 = 4066819439 := by decide
private theorem crc_step_bh0 : xz_checked_crc32_step_byte_typed 4294967295 2 = 3287511390 := by decide
private theorem crc_step_bh1 : xz_checked_crc32_step_byte_typed 3287511390 0 = 2349895554 := by decide
private theorem crc_step_bh2 : xz_checked_crc32_step_byte_typed 2349895554 33 = 1330897629 := by decide
private theorem crc_step_bh3 : xz_checked_crc32_step_byte_typed 1330897629 1 = 2401946909 := by decide
private theorem crc_step_bh4 : xz_checked_crc32_step_byte_typed 2401946909 0 = 1669940756 := by decide
private theorem crc_step_bh5 : xz_checked_crc32_step_byte_typed 1669940756 0 = 448355643 := by decide
private theorem crc_step_bh6 : xz_checked_crc32_step_byte_typed 448355643 0 = 2970701945 := by decide
private theorem crc_step_bh7 : xz_checked_crc32_step_byte_typed 2970701945 0 = 694737096 := by decide
private theorem crc_step_idx22 : xz_checked_crc32_step_byte_typed 3374439830 22 = 3983647485 := by decide
private theorem crc_step_idx2 : xz_checked_crc32_step_byte_typed 3983647485 2 = 770678319 := by decide

private theorem minimalEmpty_header_and_index_ok (n : Nat) (hn : 32 ≤ n) :
    let buf := sparseBuf n minimalEmptyByte
    xz_checked_check_stream_header_typed buf 0 0 = 0 ∧
    xz_checked_check_stream_header_typed buf 0 2 = -10 ∧
    xz_checked_xz_crc32_typed buf 24 6 = 2057204230 ∧
    xz_checked_get_le32_typed buf 20 = 2057204230 ∧
    xz_checked_get_le32_typed buf 24 = 1 ∧
    xz_checked_xz_crc32_typed buf 12 4 = 558161692 ∧
    xz_checked_get_le32_typed buf 16 = 558161692 := by
  dsimp only
  have hlen : aU8VecLenTyped (sparseBuf n minimalEmptyByte) = (n : Int) := sparseBuf_len n minimalEmptyByte
  have hg : ∀ (j : Int), 0 ≤ j → j < 32 →
      xz_checked_get_u8_typed (sparseBuf n minimalEmptyByte) j = minimalEmptyByte j.toNat := by
    intro j hj0 hj1
    have hb : 0 ≤ minimalEmptyByte j.toNat ∧ minimalEmptyByte j.toNat < 256 := by
      unfold minimalEmptyByte; split <;> omega
    exact sparseBuf_get n minimalEmptyByte j hj0 (by omega) hb.1 hb.2
  have hhcrc : xz_checked_xz_crc32_typed (sparseBuf n minimalEmptyByte) 6 2 = 1104745215 := by
    unfold xz_checked_xz_crc32_typed
    simp only [show xz_checked_check_span_typed (aU8VecLenTyped (sparseBuf n minimalEmptyByte)) 6 2 = true by
                 rw [hlen]; unfold xz_checked_check_span_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [show (6 + 2 : Int) = 8 by omega,
        crc32_loop_step_val _ 6 8 4294967295 0 771559538 _ _ (by omega) (by omega) (hg 6 (by omega) (by omega)) crc_step_init_0, show (6 + 1 : Int) = 7 by omega,
        crc32_loop_step_val _ 7 8 771559538 0 3190222080 _ _ (by omega) (by omega) (hg 7 (by omega) (by omega)) crc_step_0_0, show (7 + 1 : Int) = 8 by omega,
        crc32_loop_done _ 8 8 3190222080 _ _ (by omega)]
    decide
  have hhle : xz_checked_get_le32_typed (sparseBuf n minimalEmptyByte) 8 = 1104745215 := by
    have h := sparseBuf_get_le32 n minimalEmptyByte 8 (by omega) (by decide) (by decide) (by decide) (by decide)
    exact Eq.trans h (by decide)
  have hfcrc : xz_checked_xz_crc32_typed (sparseBuf n minimalEmptyByte) 24 6 = 2057204230 := by
    unfold xz_checked_xz_crc32_typed
    simp only [show xz_checked_check_span_typed (aU8VecLenTyped (sparseBuf n minimalEmptyByte)) 24 6 = true by
                 rw [hlen]; unfold xz_checked_check_span_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [show (24 + 6 : Int) = 30 by omega,
        crc32_loop_step_val _ 24 30 4294967295 1 1526341860 _ _ (by omega) (by omega) (hg 24 (by omega) (by omega)) crc_step_init_1, show (24 + 1 : Int) = 25 by omega,
        crc32_loop_step_val _ 25 30 1526341860 0 2805849153 _ _ (by omega) (by omega) (hg 25 (by omega) (by omega)) crc_step_1_0, show (25 + 1 : Int) = 26 by omega,
        crc32_loop_step_val _ 26 30 2805849153 0 24923354 _ _ (by omega) (by omega) (hg 26 (by omega) (by omega)) crc_step_1_00, show (26 + 1 : Int) = 27 by omega,
        crc32_loop_step_val _ 27 30 24923354 0 1711753094 _ _ (by omega) (by omega) (hg 27 (by omega) (by omega)) crc_step_1_000, show (27 + 1 : Int) = 28 by omega,
        crc32_loop_step_val _ 28 30 1711753094 0 79503698 _ _ (by omega) (by omega) (hg 28 (by omega) (by omega)) crc_step_1_0000, show (28 + 1 : Int) = 29 by omega,
        crc32_loop_step_val _ 29 30 79503698 0 2237763065 _ _ (by omega) (by omega) (hg 29 (by omega) (by omega)) (by decide), show (29 + 1 : Int) = 30 by omega,
        crc32_loop_done _ 30 30 2237763065 _ _ (by omega)]
    decide
  have hfle : xz_checked_get_le32_typed (sparseBuf n minimalEmptyByte) 20 = 2057204230 := by
    have h := sparseBuf_get_le32 n minimalEmptyByte 20 (by omega) (by decide) (by decide) (by decide) (by decide)
    exact Eq.trans h (by decide)
  have hbs : xz_checked_get_le32_typed (sparseBuf n minimalEmptyByte) 24 = 1 := by
    have h := sparseBuf_get_le32 n minimalEmptyByte 24 (by omega) (by decide) (by decide) (by decide) (by decide)
    exact Eq.trans h (by decide)
  have hicrc : xz_checked_xz_crc32_typed (sparseBuf n minimalEmptyByte) 12 4 = 558161692 := by
    unfold xz_checked_xz_crc32_typed
    simp only [show xz_checked_check_span_typed (aU8VecLenTyped (sparseBuf n minimalEmptyByte)) 12 4 = true by
                 rw [hlen]; unfold xz_checked_check_span_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [show (12 + 4 : Int) = 16 by omega,
        crc32_loop_step_val _ 12 16 4294967295 0 771559538 _ _ (by omega) (by omega) (hg 12 (by omega) (by omega)) crc_step_init_0, show (12 + 1 : Int) = 13 by omega,
        crc32_loop_step_val _ 13 16 771559538 0 3190222080 _ _ (by omega) (by omega) (hg 13 (by omega) (by omega)) crc_step_0_0, show (13 + 1 : Int) = 14 by omega,
        crc32_loop_step_val _ 14 16 3190222080 0 12461805 _ _ (by omega) (by omega) (hg 14 (by omega) (by omega)) (by decide), show (14 + 1 : Int) = 15 by omega,
        crc32_loop_step_val _ 15 16 12461805 0 3736805603 _ _ (by omega) (by omega) (hg 15 (by omega) (by omega)) (by decide), show (15 + 1 : Int) = 16 by omega,
        crc32_loop_done _ 16 16 3736805603 _ _ (by omega)]
    decide
  have hile : xz_checked_get_le32_typed (sparseBuf n minimalEmptyByte) 16 = 558161692 := by
    have h := sparseBuf_get_le32 n minimalEmptyByte 16 (by omega) (by decide) (by decide) (by decide) (by decide)
    exact Eq.trans h (by decide)
  refine ⟨?_, ?_, hfcrc, hfle, hbs, hicrc, hile⟩
  · unfold xz_checked_check_stream_header_typed
    rw [hg 0 (by omega) (by omega), show (0 + 1 : Int) = 1 by omega, hg 1 (by omega) (by omega),
        show (0 + 2 : Int) = 2 by omega, hg 2 (by omega) (by omega), show (0 + 3 : Int) = 3 by omega, hg 3 (by omega) (by omega),
        show (0 + 4 : Int) = 4 by omega, hg 4 (by omega) (by omega), show (0 + 5 : Int) = 5 by omega, hg 5 (by omega) (by omega),
        show (0 + 6 : Int) = 6 by omega, hg 6 (by omega) (by omega), show (0 + 7 : Int) = 7 by omega, hg 7 (by omega) (by omega),
        show (0 + 8 : Int) = 8 by omega, hhle, hhcrc]
    decide
  · unfold xz_checked_check_stream_header_typed
    rw [hg 0 (by omega) (by omega), show (0 + 1 : Int) = 1 by omega, hg 1 (by omega) (by omega),
        show (0 + 2 : Int) = 2 by omega, hg 2 (by omega) (by omega), show (0 + 3 : Int) = 3 by omega, hg 3 (by omega) (by omega),
        show (0 + 4 : Int) = 4 by omega, hg 4 (by omega) (by omega), show (0 + 5 : Int) = 5 by omega, hg 5 (by omega) (by omega),
        show (0 + 6 : Int) = 6 by omega, hg 6 (by omega) (by omega), show (0 + 7 : Int) = 7 by omega, hg 7 (by omega) (by omega),
        show (0 + 8 : Int) = 8 by omega, hhle, hhcrc]
    decide

private theorem validate_stream_core_ok
    (buf mt : List Int) (pos end_v flags max_b max_u max_d ct ioff cnt tot_u rec0 fend next_pos : Int)
    (hct : xz_checked_check_stream_header_typed buf pos flags = ct) (hct0 : 0 ≤ ct)
    (m1 : List Int)
    (hm1 : xz_checked_scan_blocks_from_typed buf (pos + 12) end_v max_b max_u (xz_checked_xz_check_size_typed ct) flags max_d
             (xz_checked_meta_write_typed mt 0 ct 0 0 0 0 0 (xz_checked_xz_check_size_typed ct) 0 0) = m1)
    (hioff : xz_checked_xz_meta_rc_typed m1 = ioff) (hioff0 : 0 ≤ ioff)
    (hcnt : xz_checked_get_i64_typed m1 2 = cnt) (hcnt0 : 0 ≤ cnt)
    (htotu : xz_checked_get_i64_typed m1 3 = tot_u)
    (m2 : List Int)
    (hm2 : xz_checked_validate_index_and_footer_typed buf pos end_v ioff cnt ct flags max_b max_u m1 = m2)
    (hrec0 : xz_checked_xz_meta_rc_typed m2 = rec0) (hrec0_ge : 0 ≤ rec0)
    (hfend : xz_checked_get_i64_typed m2 6 = fend)
    (hnp : xz_checked_scan_stream_pad_from_typed buf fend end_v = next_pos)
    (m3 : List Int)
    (hm3 : xz_checked_verify_blocks_lockstep_typed buf (pos + 12) rec0 ioff (fend - 16) cnt (xz_checked_xz_check_size_typed ct) max_u m2 (by omega) = m3)
    (hm3_rc : 0 ≤ xz_checked_xz_meta_rc_typed m3) :
    xz_checked_validate_stream_core_typed buf pos end_v flags max_b max_u max_d mt =
      xz_checked_put_i64_typed (xz_checked_put_i64_typed m3 0 next_pos) 3 tot_u := by
  unfold xz_checked_validate_stream_core_typed; dsimp only
  simp only [hct, show ¬ (ct < 0) by omega, hm1, hioff, show ¬ (ioff < 0) by omega, hcnt, htotu,
             hm2, hrec0, show ¬ (rec0 < 0) by omega, show ¬ (cnt < 0) by omega, hfend, hnp, ↓reduceDIte]
  have hm3' : xz_checked_verify_blocks_lockstep_typed buf (pos + 12) rec0 ioff (fend - 16) cnt
      (xz_checked_xz_check_size_typed ct) max_u m2 (by omega) = m3 := hm3
  simp only [hm3', show ¬ (xz_checked_xz_meta_rc_typed m3 < 0) by omega, ↓reduceDIte]

private theorem validate_stream_core_ct_err
    (buf mt : List Int) (pos end_v flags max_b max_u max_d ct : Int)
    (hct : xz_checked_check_stream_header_typed buf pos flags = ct) (hneg : ct < 0) :
    xz_checked_validate_stream_core_typed buf pos end_v flags max_b max_u max_d mt =
      xz_checked_meta_fail_typed mt ct := by
  unfold xz_checked_validate_stream_core_typed
  extract_lets ct'
  have e_ct : ct' = ct := hct
  simp only [e_ct, hneg, ↓reduceDIte]

/-- Witness Theorem 21: Minimal valid 32-byte empty XZ stream (`0` blocks, Check Type `0` = None)
    is accepted under `flags = 0` with `rc = 32`, exact 10-slot metadata
    `[32, 0, 0, 0, 0, 12, 32, 0, 0, 0]`, and `xz-valid? = true`, and is rejected with `-10`
    under `FLAG-REQUIRE-CHECK` (`flags = 2`). -/
theorem witness_minimal_empty_32b_stream :
    let res := xz_checked_xz_validate_into_typed witnessMinimalEmptyBuf 0 32 0 16 1024 65536 dirtyMeta
    let res_req := xz_checked_xz_validate_into_typed witnessMinimalEmptyBuf 0 32 2 16 1024 65536 dirtyMeta
    xz_checked_xz_meta_rc_typed res = 32 ∧
    aI64VecRefTyped res 1 = 0 ∧
    aI64VecRefTyped res 2 = 0 ∧
    aI64VecRefTyped res 3 = 0 ∧
    aI64VecRefTyped res 4 = 0 ∧
    aI64VecRefTyped res 5 = 12 ∧
    aI64VecRefTyped res 6 = 32 ∧
    aI64VecRefTyped res 7 = 0 ∧
    aI64VecRefTyped res 8 = 0 ∧
    aI64VecRefTyped res 9 = 0 ∧
    xz_checked_xz_valid_p_typed witnessMinimalEmptyBuf 0 32 0 16 1024 65536 = true ∧
    xz_checked_xz_meta_rc_typed res_req = -10 := by
  dsimp only
  have hlen : aU8VecLenTyped witnessMinimalEmptyBuf = 32 := sparseBuf_len 32 minimalEmptyByte
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hcore := minimalEmpty_header_and_index_ok 32 (by omega)
  have hg12 : xz_checked_get_u8_typed witnessMinimalEmptyBuf 12 = 0 :=
    sparseBuf_get 32 minimalEmptyByte 12 (by omega) (by omega) (by decide) (by decide)
  have hg13 : xz_checked_get_u8_typed witnessMinimalEmptyBuf 13 = 0 :=
    sparseBuf_get 32 minimalEmptyByte 13 (by omega) (by omega) (by decide) (by decide)
  have hg14 : xz_checked_get_u8_typed witnessMinimalEmptyBuf 14 = 0 :=
    sparseBuf_get 32 minimalEmptyByte 14 (by omega) (by omega) (by decide) (by decide)
  have hg15 : xz_checked_get_u8_typed witnessMinimalEmptyBuf 15 = 0 :=
    sparseBuf_get 32 minimalEmptyByte 15 (by omega) (by omega) (by decide) (by decide)
  have hg28 : xz_checked_get_u8_typed witnessMinimalEmptyBuf 28 = 0 :=
    sparseBuf_get 32 minimalEmptyByte 28 (by omega) (by omega) (by decide) (by decide)
  have hg29 : xz_checked_get_u8_typed witnessMinimalEmptyBuf 29 = 0 :=
    sparseBuf_get 32 minimalEmptyByte 29 (by omega) (by omega) (by decide) (by decide)
  have hg30 : xz_checked_get_u8_typed witnessMinimalEmptyBuf 30 = 89 :=
    sparseBuf_get 32 minimalEmptyByte 30 (by omega) (by omega) (by decide) (by decide)
  have hg31 : xz_checked_get_u8_typed witnessMinimalEmptyBuf 31 = 90 :=
    sparseBuf_get 32 minimalEmptyByte 31 (by omega) (by omega) (by decide) (by decide)
  have hnp32 : xz_checked_scan_stream_pad_from_typed witnessMinimalEmptyBuf 32 32 = 32 := by
    unfold xz_checked_scan_stream_pad_from_typed xz_checked_scan_stream_pad_typed; decide
  have hvnext : xz_checked_vli_next_typed witnessMinimalEmptyBuf 13 32 0 9 = 14 := by
    unfold xz_checked_vli_next_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega,
      show (((decide ((13 : Int) < 0)) || (decide ((13 : Int) ≥ 32))) || (decide ((0 : Int) > 8))) = false by decide,
      Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, hg13, show (0 : Int) < 128 by omega, ↓reduceDIte]; decide
  have hvval : xz_checked_vli_val_typed witnessMinimalEmptyBuf 13 32 0 0 0 9 = 0 := by
    unfold xz_checked_vli_val_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega,
      show (((decide ((13 : Int) < 0)) || (decide ((13 : Int) ≥ 32))) || (decide ((0 : Int) > 8))) = false by decide,
      Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, hg13, show (0 : Int) < 128 by omega, ↓reduceDIte]; decide
  have hz14 : xz_checked_zeros_ok_p_typed witnessMinimalEmptyBuf 14 16 = true := by
    unfold xz_checked_zeros_ok_p_typed
    simp only [hlen, show (((decide ((14 : Int) < 0)) || (decide ((14 : Int) > 16))) || (decide ((16 : Int) > 32))) = false by decide,
               Bool.false_eq_true, ↓reduceDIte, show (16 - 14 : Int) = 2 by omega]
    unfold xz_checked_zeros_range_p_typed
    simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((14 : Int) ≥ 16) by omega, hg14, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (14 + 1 : Int) = 15 by omega, show (2 - 1 : Int) = 1 by omega]
    unfold xz_checked_zeros_range_p_typed
    simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((15 : Int) ≥ 16) by omega, hg15, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (15 + 1 : Int) = 16 by omega, show (1 - 1 : Int) = 0 by omega]
    unfold xz_checked_zeros_range_p_typed; decide
  let m0 := xz_checked_meta_write_typed dirtyMeta 0 0 0 0 0 0 0 0 0 0
  let m1 := xz_checked_put_i64_typed (xz_checked_put_i64_typed (xz_checked_put_i64_typed m0 0 12) 2 0) 3 0
  let ms := xz_checked_put_i64_typed (xz_checked_put_i64_typed m1 0 14) 3 0
  let m2 := xz_checked_put_i64_typed (xz_checked_put_i64_typed (xz_checked_put_i64_typed (xz_checked_put_i64_typed ms 0 14) 5 12) 6 32) 9 (aFxOrInt (xz_checked_get_i64_typed ms 9) 0)
  let m3 := xz_checked_put_i64_typed m2 0 0
  have hm0_len : 10 ≤ aI64VecLenTyped m0 := by dsimp only [m0]; rw [meta_write_len]; exact hge10
  have hm1_len : 10 ≤ aI64VecLenTyped m1 := by dsimp only [m1]; rw [put_i64_len, put_i64_len, put_i64_len]; exact hm0_len
  have hms_len : 10 ≤ aI64VecLenTyped ms := by dsimp only [ms]; rw [put_i64_len, put_i64_len]; exact hm1_len
  have hm2_len : 10 ≤ aI64VecLenTyped m2 := by dsimp only [m2]; rw [put_i64_len, put_i64_len, put_i64_len, put_i64_len]; exact hms_len
  have hms9 : xz_checked_get_i64_typed ms 9 = 0 := by
    unfold xz_checked_get_i64_typed; dsimp only [ms, m1, m0]
    rw [put_i64_len, put_i64_len, put_i64_len, put_i64_len, put_i64_len, meta_write_len]
    simp only [show ((decide ((9 : Int) ≥ 0)) && (decide ((9 : Int) < aI64VecLenTyped dirtyMeta))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    rw [put_i64_ref_ne _ 3 9 0 (by omega) (by omega), put_i64_ref_ne _ 0 9 14 (by omega) (by omega),
        put_i64_ref_ne _ 3 9 0 (by omega) (by omega), put_i64_ref_ne _ 2 9 0 (by omega) (by omega),
        put_i64_ref_ne _ 0 9 12 (by omega) (by omega),
        meta_write_ref dirtyMeta hge10 0 0 0 0 0 0 0 0 0 0 9 (by omega) (by omega)]; rfl
  have hm1_eq : xz_checked_scan_blocks_from_typed witnessMinimalEmptyBuf 12 32 16 1024 0 0 65536 m0 = m1 := by
    unfold xz_checked_scan_blocks_from_typed xz_checked_scan_blocks_fwd_typed
    simp only [show ¬ ((32 - 12 : Int) < 0) by omega, show ¬ ((32 - 12 : Int) ≤ 0) by omega,
               show ¬ ((12 : Int) ≥ 32) by omega, hg12, ↓reduceDIte]; rfl
  have hm1_rc : xz_checked_xz_meta_rc_typed m1 = 12 := by
    dsimp only [m1]
    rw [put_i64_rc_eq _ 3 _ (by rw [put_i64_len, put_i64_len]; exact hm0_len) (by omega),
        put_i64_rc_eq _ 2 _ (by rw [put_i64_len]; exact hm0_len) (by omega)]
    exact put_i64_rc_0 m0 12 hm0_len
  have hm1_cnt : xz_checked_get_i64_typed m1 2 = 0 := by
    unfold xz_checked_get_i64_typed; dsimp only [m1]
    rw [put_i64_len, put_i64_len, put_i64_len]
    simp only [show ((decide ((2 : Int) ≥ 0)) && (decide ((2 : Int) < aI64VecLenTyped m0))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    rw [put_i64_ref_ne _ 3 2 0 (by omega) (by omega),
        put_i64_ref_same _ 2 0 (by omega) (by rw [put_i64_len]; omega)]
  have hm1_tot : xz_checked_get_i64_typed m1 3 = 0 :=
    get_i64_put_same _ 3 0 (by omega) (by rw [put_i64_len, put_i64_len]; omega)
  have hm2_eq : xz_checked_validate_index_and_footer_typed witnessMinimalEmptyBuf 0 32 12 0 0 0 16 1024 m1 = m2 :=
    validate_index_and_footer_ok witnessMinimalEmptyBuf m1 0 32 12 0 0 0 16 1024 14 0 14 16 20 1 32 0
      hg12 hvnext (by omega) hvval (by omega) (by omega) rfl ms
      (by unfold xz_checked_scan_index_records_typed; simp only [show (0 : Int) ≤ 0 by omega, show (12 - (0 + 12) : Int) = 0 by omega, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]; rfl)
      (by dsimp only [ms]; rw [put_i64_rc_eq _ 3 _ (by rw [put_i64_len]; exact hm1_len) (by omega)]; exact put_i64_rc_0 m1 14 hm1_len)
      (by omega) (by decide) (by omega) (by omega) hz14
      (by rw [show (16 - 12 : Int) = 4 by omega]; exact Eq.trans hcore.2.2.2.2.2.1 hcore.2.2.2.2.2.2.symm)
      (by omega) hg30 hg31 hg28 hg29
      (by rw [show (20 + 4 : Int) = 24 by omega]; exact Eq.trans hcore.2.2.2.1 hcore.2.2.1.symm)
      hcore.2.2.2.2.1 (by omega) (by omega) hnp32 (Or.inl (by omega)) (by decide)
  have hm2_rc : xz_checked_xz_meta_rc_typed m2 = 14 := by
    dsimp only [m2]
    rw [put_i64_rc_eq _ 9 _ (by rw [put_i64_len, put_i64_len, put_i64_len]; exact hms_len) (by omega),
        put_i64_rc_eq _ 6 _ (by rw [put_i64_len, put_i64_len]; exact hms_len) (by omega),
        put_i64_rc_eq _ 5 _ (by rw [put_i64_len]; exact hms_len) (by omega)]
    exact put_i64_rc_0 ms 14 hms_len
  have hm2_fend : xz_checked_get_i64_typed m2 6 = 32 := by
    unfold xz_checked_get_i64_typed; dsimp only [m2]
    rw [put_i64_len, put_i64_len, put_i64_len, put_i64_len]
    simp only [show ((decide ((6 : Int) ≥ 0)) && (decide ((6 : Int) < aI64VecLenTyped ms))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    rw [put_i64_ref_ne _ 9 6 _ (by omega) (by omega),
        put_i64_ref_same _ 6 32 (by omega) (by rw [put_i64_len, put_i64_len]; omega)]
  have hm3_rc : xz_checked_xz_meta_rc_typed m3 = 0 := put_i64_rc_0 m2 0 hm2_len
  have hres : xz_checked_xz_validate_into_typed witnessMinimalEmptyBuf 0 32 0 16 1024 65536 dirtyMeta =
      xz_checked_put_i64_typed (xz_checked_put_i64_typed m3 0 32) 3 0 := by
    unfold xz_checked_xz_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped dirtyMeta < 10) by omega,
               show xz_checked_check_bounds_typed (aU8VecLenTyped witnessMinimalEmptyBuf) 0 32 = true by rw [hlen]; decide,
               show xz_checked_xz_flags_valid_p_typed 0 = true by decide,
               show ¬ ((16 : Int) < 0) by omega, show ¬ ((1024 : Int) < 0) by omega,
               show ¬ ((65536 : Int) < 0) by omega, show ¬ ((32 - 0 : Int) < 32) by omega,
               Bool.not_true, Bool.false_eq_true, decide_false, ↓reduceDIte]
    exact validate_stream_core_ok witnessMinimalEmptyBuf dirtyMeta 0 32 0 16 1024 65536 0 12 0 0 14 32 32
      hcore.1 (by omega) m1 hm1_eq hm1_rc (by omega) hm1_cnt (by omega) hm1_tot m2 hm2_eq hm2_rc (by omega)
      hm2_fend hnp32 m3
      (by unfold xz_checked_verify_blocks_lockstep_typed; simp only [show (0 : Int) ≤ 0 by omega, show (0 + 12 : Int) = 12 by omega, ↓reduceDIte]; rfl)
      (by omega)
  have hrc : xz_checked_xz_meta_rc_typed
      (xz_checked_xz_validate_into_typed witnessMinimalEmptyBuf 0 32 0 16 1024 65536 dirtyMeta) = 32 := by
    rw [hres]
    rw [put_i64_rc_eq _ 3 _ (by dsimp only [m3]; rw [put_i64_len, put_i64_len]; exact hm2_len) (by omega)]
    exact put_i64_rc_0 m3 32 (by dsimp only [m3]; rw [put_i64_len]; exact hm2_len)
  have hreq : xz_checked_xz_meta_rc_typed
      (xz_checked_xz_validate_into_typed witnessMinimalEmptyBuf 0 32 2 16 1024 65536 dirtyMeta) = -10 := by
    unfold xz_checked_xz_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped dirtyMeta < 10) by omega,
               show xz_checked_check_bounds_typed (aU8VecLenTyped witnessMinimalEmptyBuf) 0 32 = true by rw [hlen]; decide,
               show xz_checked_xz_flags_valid_p_typed 2 = true by decide,
               show ¬ ((16 : Int) < 0) by omega, show ¬ ((1024 : Int) < 0) by omega,
               show ¬ ((65536 : Int) < 0) by omega, show ¬ ((32 - 0 : Int) < 32) by omega,
               Bool.not_true, Bool.false_eq_true, decide_false, ↓reduceDIte]
    rw [validate_stream_core_ct_err witnessMinimalEmptyBuf dirtyMeta 0 32 2 16 1024 65536 (-10) hcore.2.1 (by omega)]
    exact meta_fail_rc dirtyMeta (-10) hge10
  have hvalid : xz_checked_xz_valid_p_typed witnessMinimalEmptyBuf 0 32 0 16 1024 65536 = true := by
    have hiff := xz_valid_iff_rc_pos_universal witnessMinimalEmptyBuf dirtyMeta 0 32 0 16 1024 65536 hge10
    exact hiff.2.mpr (by rw [← hiff.1, hrc]; omega)
  have hms9_or : aFxOrInt (xz_checked_get_i64_typed ms 9) 0 = 0 := by rw [hms9]; decide
  refine ⟨hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hvalid, hreq⟩
  all_goals
    rw [hres]; dsimp only [m3, m2, ms, m1, m0]; rw [hms9_or]
    repeat (first | rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)]
                  | rw [put_i64_ref_same _ _ _ (by omega) (by (repeat rw [put_i64_len]); (try rw [meta_write_len]); omega)])
    try rw [meta_write_ref dirtyMeta hge10 0 0 0 0 0 0 0 0 0 0 _ (by omega) (by omega)]
    try rfl

/-- Witness Theorem 22: Valid 36-byte XZ stream consisting of the 32-byte minimal empty stream
    followed by 4 bytes of zero Stream Padding is accepted under `flags = 0` with `rc = 36`,
    `index_offset = 12`, `footer_end_pos = 32`, `flags_seen = 1` (stream_pad bit), and
    `xz-valid? = true`. -/
theorem witness_stream_with_4b_zero_padding :
    let res := xz_checked_xz_validate_into_typed witnessPaddedEmptyBuf 0 36 0 16 1024 65536 dirtyMeta
    xz_checked_xz_meta_rc_typed res = 36 ∧
    aI64VecRefTyped res 1 = 0 ∧
    aI64VecRefTyped res 2 = 0 ∧
    aI64VecRefTyped res 3 = 0 ∧
    aI64VecRefTyped res 4 = 0 ∧
    aI64VecRefTyped res 5 = 12 ∧
    aI64VecRefTyped res 6 = 32 ∧
    aI64VecRefTyped res 7 = 0 ∧
    aI64VecRefTyped res 8 = 0 ∧
    aI64VecRefTyped res 9 = 1 ∧
    xz_checked_xz_valid_p_typed witnessPaddedEmptyBuf 0 36 0 16 1024 65536 = true := by
  dsimp only
  have hlen : aU8VecLenTyped witnessPaddedEmptyBuf = 36 := sparseBuf_len 36 minimalEmptyByte
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hcore := minimalEmpty_header_and_index_ok 36 (by omega)
  have hg12 : xz_checked_get_u8_typed witnessPaddedEmptyBuf 12 = 0 :=
    sparseBuf_get 36 minimalEmptyByte 12 (by omega) (by omega) (by decide) (by decide)
  have hg13 : xz_checked_get_u8_typed witnessPaddedEmptyBuf 13 = 0 :=
    sparseBuf_get 36 minimalEmptyByte 13 (by omega) (by omega) (by decide) (by decide)
  have hg14 : xz_checked_get_u8_typed witnessPaddedEmptyBuf 14 = 0 :=
    sparseBuf_get 36 minimalEmptyByte 14 (by omega) (by omega) (by decide) (by decide)
  have hg15 : xz_checked_get_u8_typed witnessPaddedEmptyBuf 15 = 0 :=
    sparseBuf_get 36 minimalEmptyByte 15 (by omega) (by omega) (by decide) (by decide)
  have hg28 : xz_checked_get_u8_typed witnessPaddedEmptyBuf 28 = 0 :=
    sparseBuf_get 36 minimalEmptyByte 28 (by omega) (by omega) (by decide) (by decide)
  have hg29 : xz_checked_get_u8_typed witnessPaddedEmptyBuf 29 = 0 :=
    sparseBuf_get 36 minimalEmptyByte 29 (by omega) (by omega) (by decide) (by decide)
  have hg30 : xz_checked_get_u8_typed witnessPaddedEmptyBuf 30 = 89 :=
    sparseBuf_get 36 minimalEmptyByte 30 (by omega) (by omega) (by decide) (by decide)
  have hg31 : xz_checked_get_u8_typed witnessPaddedEmptyBuf 31 = 90 :=
    sparseBuf_get 36 minimalEmptyByte 31 (by omega) (by omega) (by decide) (by decide)
  have hg32 : xz_checked_get_u8_typed witnessPaddedEmptyBuf 32 = 0 :=
    sparseBuf_get 36 minimalEmptyByte 32 (by omega) (by omega) (by decide) (by decide)
  have hg33 : xz_checked_get_u8_typed witnessPaddedEmptyBuf 33 = 0 :=
    sparseBuf_get 36 minimalEmptyByte 33 (by omega) (by omega) (by decide) (by decide)
  have hg34 : xz_checked_get_u8_typed witnessPaddedEmptyBuf 34 = 0 :=
    sparseBuf_get 36 minimalEmptyByte 34 (by omega) (by omega) (by decide) (by decide)
  have hg35 : xz_checked_get_u8_typed witnessPaddedEmptyBuf 35 = 0 :=
    sparseBuf_get 36 minimalEmptyByte 35 (by omega) (by omega) (by decide) (by decide)
  have hsp : xz_checked_scan_stream_pad_from_typed witnessPaddedEmptyBuf 32 36 = 36 := by
    have hz4 : xz_checked_zeros_range_p_typed witnessPaddedEmptyBuf 32 36 4 = true := by
      unfold xz_checked_zeros_range_p_typed
      simp only [show ¬ ((4 : Int) ≤ 0) by omega, show ¬ ((32 : Int) ≥ 36) by omega, hg32, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (32 + 1 : Int) = 33 by omega, show (4 - 1 : Int) = 3 by omega]
      unfold xz_checked_zeros_range_p_typed
      simp only [show ¬ ((3 : Int) ≤ 0) by omega, show ¬ ((33 : Int) ≥ 36) by omega, hg33, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (33 + 1 : Int) = 34 by omega, show (3 - 1 : Int) = 2 by omega]
      unfold xz_checked_zeros_range_p_typed
      simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((34 : Int) ≥ 36) by omega, hg34, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (34 + 1 : Int) = 35 by omega, show (2 - 1 : Int) = 1 by omega]
      unfold xz_checked_zeros_range_p_typed
      simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((35 : Int) ≥ 36) by omega, hg35, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (35 + 1 : Int) = 36 by omega, show (1 - 1 : Int) = 0 by omega]
      unfold xz_checked_zeros_range_p_typed; decide
    unfold xz_checked_scan_stream_pad_from_typed
    simp only [show ¬ ((36 - 32 : Int) < 0) by omega, show (36 - 32 : Int) = 4 by omega, ↓reduceDIte]
    unfold xz_checked_scan_stream_pad_typed
    simp only [show ¬ ((4 : Int) ≤ 0) by omega, show ¬ ((36 - 32 : Int) < 4) by omega,
               show (32 + 4 : Int) = 36 by omega, hz4, show (4 - 1 : Int) = 3 by omega, ↓reduceDIte]
    unfold xz_checked_scan_stream_pad_typed
    simp only [show ¬ ((3 : Int) ≤ 0) by omega, show (36 - 36 : Int) < 4 by omega, ↓reduceDIte]
    rfl
  have hvnext : xz_checked_vli_next_typed witnessPaddedEmptyBuf 13 36 0 9 = 14 := by
    unfold xz_checked_vli_next_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega,
      show (((decide ((13 : Int) < 0)) || (decide ((13 : Int) ≥ 36))) || (decide ((0 : Int) > 8))) = false by decide,
      Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, hg13, show (0 : Int) < 128 by omega, ↓reduceDIte]; decide
  have hvval : xz_checked_vli_val_typed witnessPaddedEmptyBuf 13 36 0 0 0 9 = 0 := by
    unfold xz_checked_vli_val_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega,
      show (((decide ((13 : Int) < 0)) || (decide ((13 : Int) ≥ 36))) || (decide ((0 : Int) > 8))) = false by decide,
      Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, hg13, show (0 : Int) < 128 by omega, ↓reduceDIte]; decide
  have hz14 : xz_checked_zeros_ok_p_typed witnessPaddedEmptyBuf 14 16 = true := by
    unfold xz_checked_zeros_ok_p_typed
    simp only [hlen, show (((decide ((14 : Int) < 0)) || (decide ((14 : Int) > 16))) || (decide ((16 : Int) > 36))) = false by decide,
               Bool.false_eq_true, ↓reduceDIte, show (16 - 14 : Int) = 2 by omega]
    unfold xz_checked_zeros_range_p_typed
    simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((14 : Int) ≥ 16) by omega, hg14, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (14 + 1 : Int) = 15 by omega, show (2 - 1 : Int) = 1 by omega]
    unfold xz_checked_zeros_range_p_typed
    simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((15 : Int) ≥ 16) by omega, hg15, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (15 + 1 : Int) = 16 by omega, show (1 - 1 : Int) = 0 by omega]
    unfold xz_checked_zeros_range_p_typed; decide
  let m0 := xz_checked_meta_write_typed dirtyMeta 0 0 0 0 0 0 0 0 0 0
  let m1 := xz_checked_put_i64_typed (xz_checked_put_i64_typed (xz_checked_put_i64_typed m0 0 12) 2 0) 3 0
  let ms := xz_checked_put_i64_typed (xz_checked_put_i64_typed m1 0 14) 3 0
  let m2 := xz_checked_put_i64_typed (xz_checked_put_i64_typed (xz_checked_put_i64_typed (xz_checked_put_i64_typed ms 0 14) 5 12) 6 32) 9 (aFxOrInt (xz_checked_get_i64_typed ms 9) 1)
  let m3 := xz_checked_put_i64_typed m2 0 0
  have hm0_len : 10 ≤ aI64VecLenTyped m0 := by dsimp only [m0]; rw [meta_write_len]; exact hge10
  have hm1_len : 10 ≤ aI64VecLenTyped m1 := by dsimp only [m1]; rw [put_i64_len, put_i64_len, put_i64_len]; exact hm0_len
  have hms_len : 10 ≤ aI64VecLenTyped ms := by dsimp only [ms]; rw [put_i64_len, put_i64_len]; exact hm1_len
  have hm2_len : 10 ≤ aI64VecLenTyped m2 := by dsimp only [m2]; rw [put_i64_len, put_i64_len, put_i64_len, put_i64_len]; exact hms_len
  have hms9 : xz_checked_get_i64_typed ms 9 = 0 := by
    unfold xz_checked_get_i64_typed; dsimp only [ms, m1, m0]
    rw [put_i64_len, put_i64_len, put_i64_len, put_i64_len, put_i64_len, meta_write_len]
    simp only [show ((decide ((9 : Int) ≥ 0)) && (decide ((9 : Int) < aI64VecLenTyped dirtyMeta))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    rw [put_i64_ref_ne _ 3 9 0 (by omega) (by omega), put_i64_ref_ne _ 0 9 14 (by omega) (by omega),
        put_i64_ref_ne _ 3 9 0 (by omega) (by omega), put_i64_ref_ne _ 2 9 0 (by omega) (by omega),
        put_i64_ref_ne _ 0 9 12 (by omega) (by omega),
        meta_write_ref dirtyMeta hge10 0 0 0 0 0 0 0 0 0 0 9 (by omega) (by omega)]; rfl
  have hm1_eq : xz_checked_scan_blocks_from_typed witnessPaddedEmptyBuf 12 36 16 1024 0 0 65536 m0 = m1 := by
    unfold xz_checked_scan_blocks_from_typed xz_checked_scan_blocks_fwd_typed
    simp only [show ¬ ((36 - 12 : Int) < 0) by omega, show ¬ ((36 - 12 : Int) ≤ 0) by omega,
               show ¬ ((12 : Int) ≥ 36) by omega, hg12, ↓reduceDIte]; rfl
  have hm1_rc : xz_checked_xz_meta_rc_typed m1 = 12 := by
    dsimp only [m1]
    rw [put_i64_rc_eq _ 3 _ (by rw [put_i64_len, put_i64_len]; exact hm0_len) (by omega),
        put_i64_rc_eq _ 2 _ (by rw [put_i64_len]; exact hm0_len) (by omega)]
    exact put_i64_rc_0 m0 12 hm0_len
  have hm1_cnt : xz_checked_get_i64_typed m1 2 = 0 := by
    unfold xz_checked_get_i64_typed; dsimp only [m1]
    rw [put_i64_len, put_i64_len, put_i64_len]
    simp only [show ((decide ((2 : Int) ≥ 0)) && (decide ((2 : Int) < aI64VecLenTyped m0))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    rw [put_i64_ref_ne _ 3 2 0 (by omega) (by omega),
        put_i64_ref_same _ 2 0 (by omega) (by rw [put_i64_len]; omega)]
  have hm1_tot : xz_checked_get_i64_typed m1 3 = 0 :=
    get_i64_put_same _ 3 0 (by omega) (by rw [put_i64_len, put_i64_len]; omega)
  have hm2_eq : xz_checked_validate_index_and_footer_typed witnessPaddedEmptyBuf 0 36 12 0 0 0 16 1024 m1 = m2 :=
    validate_index_and_footer_ok witnessPaddedEmptyBuf m1 0 36 12 0 0 0 16 1024 14 0 14 16 20 1 36 1
      hg12 hvnext (by omega) hvval (by omega) (by omega) rfl ms
      (by unfold xz_checked_scan_index_records_typed; simp only [show (0 : Int) ≤ 0 by omega, show (12 - (0 + 12) : Int) = 0 by omega, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]; rfl)
      (by dsimp only [ms]; rw [put_i64_rc_eq _ 3 _ (by rw [put_i64_len]; exact hm1_len) (by omega)]; exact put_i64_rc_0 m1 14 hm1_len)
      (by omega) (by decide) (by omega) (by omega) hz14
      (by rw [show (16 - 12 : Int) = 4 by omega]; exact Eq.trans hcore.2.2.2.2.2.1 hcore.2.2.2.2.2.2.symm)
      (by omega) hg30 hg31 hg28 hg29
      (by rw [show (20 + 4 : Int) = 24 by omega]; exact Eq.trans hcore.2.2.2.1 hcore.2.2.1.symm)
      hcore.2.2.2.2.1 (by omega) (by omega) hsp (Or.inl (by omega)) (by decide)
  have hm2_rc : xz_checked_xz_meta_rc_typed m2 = 14 := by
    dsimp only [m2]
    rw [put_i64_rc_eq _ 9 _ (by rw [put_i64_len, put_i64_len, put_i64_len]; exact hms_len) (by omega),
        put_i64_rc_eq _ 6 _ (by rw [put_i64_len, put_i64_len]; exact hms_len) (by omega),
        put_i64_rc_eq _ 5 _ (by rw [put_i64_len]; exact hms_len) (by omega)]
    exact put_i64_rc_0 ms 14 hms_len
  have hm2_fend : xz_checked_get_i64_typed m2 6 = 32 := by
    unfold xz_checked_get_i64_typed; dsimp only [m2]
    rw [put_i64_len, put_i64_len, put_i64_len, put_i64_len]
    simp only [show ((decide ((6 : Int) ≥ 0)) && (decide ((6 : Int) < aI64VecLenTyped ms))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    rw [put_i64_ref_ne _ 9 6 _ (by omega) (by omega),
        put_i64_ref_same _ 6 32 (by omega) (by rw [put_i64_len, put_i64_len]; omega)]
  have hm3_rc : xz_checked_xz_meta_rc_typed m3 = 0 := put_i64_rc_0 m2 0 hm2_len
  have hres : xz_checked_xz_validate_into_typed witnessPaddedEmptyBuf 0 36 0 16 1024 65536 dirtyMeta =
      xz_checked_put_i64_typed (xz_checked_put_i64_typed m3 0 36) 3 0 := by
    unfold xz_checked_xz_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped dirtyMeta < 10) by omega,
               show xz_checked_check_bounds_typed (aU8VecLenTyped witnessPaddedEmptyBuf) 0 36 = true by rw [hlen]; decide,
               show xz_checked_xz_flags_valid_p_typed 0 = true by decide,
               show ¬ ((16 : Int) < 0) by omega, show ¬ ((1024 : Int) < 0) by omega,
               show ¬ ((65536 : Int) < 0) by omega, show ¬ ((36 - 0 : Int) < 32) by omega,
               Bool.not_true, Bool.false_eq_true, decide_false, ↓reduceDIte]
    exact validate_stream_core_ok witnessPaddedEmptyBuf dirtyMeta 0 36 0 16 1024 65536 0 12 0 0 14 32 36
      hcore.1 (by omega) m1 hm1_eq hm1_rc (by omega) hm1_cnt (by omega) hm1_tot m2 hm2_eq hm2_rc (by omega)
      hm2_fend hsp m3
      (by unfold xz_checked_verify_blocks_lockstep_typed; simp only [show (0 : Int) ≤ 0 by omega, show (0 + 12 : Int) = 12 by omega, ↓reduceDIte]; rfl)
      (by omega)
  have hrc : xz_checked_xz_meta_rc_typed
      (xz_checked_xz_validate_into_typed witnessPaddedEmptyBuf 0 36 0 16 1024 65536 dirtyMeta) = 36 := by
    rw [hres]
    rw [put_i64_rc_eq _ 3 _ (by dsimp only [m3]; rw [put_i64_len, put_i64_len]; exact hm2_len) (by omega)]
    exact put_i64_rc_0 m3 36 (by dsimp only [m3]; rw [put_i64_len]; exact hm2_len)
  have hvalid : xz_checked_xz_valid_p_typed witnessPaddedEmptyBuf 0 36 0 16 1024 65536 = true := by
    have hiff := xz_valid_iff_rc_pos_universal witnessPaddedEmptyBuf dirtyMeta 0 36 0 16 1024 65536 hge10
    exact hiff.2.mpr (by rw [← hiff.1, hrc]; omega)
  have hms9_or : aFxOrInt (xz_checked_get_i64_typed ms 9) 1 = 1 := by rw [hms9]; decide
  refine ⟨hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hvalid⟩
  all_goals
    rw [hres]; dsimp only [m3, m2, ms, m1, m0]; rw [hms9_or]
    repeat (first | rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)]
                  | rw [put_i64_ref_same _ _ _ (by omega) (by (repeat rw [put_i64_len]); (try rw [meta_write_len]); omega)])
    try rw [meta_write_ref dirtyMeta hge10 0 0 0 0 0 0 0 0 0 0 _ (by omega) (by omega)]
    try rfl

private theorem get_le32_put_le32_same (xs : List Int) (p v : Int)
    (hp0 : 0 ≤ p) (hp4 : p + 4 ≤ aU8VecLenTyped xs)
    (hbyte : ((aFxAndInt v 255 + aFxAndInt (aFxShrInt v 8) 255 * 256) +
              (aFxAndInt (aFxShrInt v 16) 255 * 65536 + aFxAndInt (aFxShrInt v 24) 255 * 16777216)) = v) :
    xz_checked_get_le32_typed (xz_checked_put_le32_typed xs p v) p = v := by
  unfold xz_checked_get_le32_typed
  have h := get_u8_put_le32_hit xs p v hp0 hp4
  rw [h.1, h.2.1, h.2.2.1, h.2.2.2, hbyte]

private theorem get_le32_put_u8_disjoint (xs : List Int) (i p v : Int)
    (hdisj : i < p ∨ p + 4 ≤ i) :
    xz_checked_get_le32_typed (xz_checked_put_u8_typed xs i v) p = xz_checked_get_le32_typed xs p := by
  unfold xz_checked_get_le32_typed
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_le32_put_le32_disjoint (xs : List Int) (q p v : Int)
    (hdisj : q + 4 ≤ p ∨ p + 4 ≤ q) :
    xz_checked_get_le32_typed (xz_checked_put_le32_typed xs q v) p = xz_checked_get_le32_typed xs p := by
  unfold xz_checked_get_le32_typed
  rw [get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega),
      get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega)]

private theorem get_u8_put_be16_disjoint (xs : List Int) (p j v : Int)
    (hdisj : j < p ∨ p + 2 ≤ j) :
    xz_checked_get_u8_typed (xz_checked_put_be16_typed xs p v) j = xz_checked_get_u8_typed xs j := by
  unfold xz_checked_put_be16_typed
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_u8_put_pad_zeros_disjoint (xs : List Int) (wp k j : Int)
    (hdisj : j < wp ∨ wp + 3 ≤ j) :
    xz_checked_get_u8_typed (xz_checked_put_pad_zeros_typed xs wp k) j = xz_checked_get_u8_typed xs j := by
  unfold xz_checked_put_pad_zeros_typed
  split
  · exact get_u8_put_u8_ne _ _ _ _ (by omega)
  · split
    · rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]
    · split
      · rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]
      · rfl

private theorem get_u8_copy_u8_loop_disjoint (dst : List Int) (doff : Int) (src : List Int)
    (soff i n rem j : Int) (hrem : rem ≥ 0) (hdisj : j < doff + i ∨ doff + n ≤ j) :
    xz_checked_get_u8_typed (xz_checked_copy_u8_loop_typed dst doff src soff i n rem hrem) j =
      xz_checked_get_u8_typed dst j := by
  fun_induction xz_checked_copy_u8_loop_typed dst doff src soff i n rem hrem
  · rfl
  · rfl
  · rename_i dst1 i1 rem1 hrem1 _ _ ih
    rw [ih (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private def hiSrcByte (i : Nat) : Int :=
  match i with
  | 0 => 72 | 1 => 105 | _ => 0

private noncomputable def witnessHiSrc : List Int :=
  sparseBuf 2 hiSrcByte

private noncomputable def witnessDst56 : List Int :=
  sparseBuf 56 (fun _ => 170)

private noncomputable def witnessEncHi : List Int :=
  xz_checked_xz_encode_raw_into_typed witnessHiSrc 0 2 witnessDst56 0

private theorem encode_raw_size_2 : xz_checked_xz_encode_raw_size_typed 2 = 56 := by
  have hv22 : xz_checked_vli_enc_len_typed 22 0 9 = 1 := by
    unfold xz_checked_vli_enc_len_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega, show ¬ ((22 : Int) < 0) by omega, show (22 : Int) < 128 by omega, ↓reduceDIte]; omega
  have hv2 : xz_checked_vli_enc_len_typed 2 0 9 = 1 := by
    unfold xz_checked_vli_enc_len_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega, show ¬ ((2 : Int) < 0) by omega, show (2 : Int) < 128 by omega, ↓reduceDIte]; omega
  unfold xz_checked_xz_encode_raw_size_typed; dsimp only
  simp only [show ((decide ((2 : Int) < 0)) || (decide ((2 : Int) > 1073741824))) = false by decide,
             Bool.false_eq_true, ↓reduceDIte,
             show (if _h : (2 : Int) = 0 then 0 else aFxShrInt (aFxAddInt 2 65535) 16) = 1 by decide,
             show (2 + 1 * 3 + 1 : Int) = 6 by omega,
             show xz_checked_pad4_len_typed 6 = 2 by decide,
             show (16 + 6 : Int) = 22 by omega, hv22, hv2,
             show (2 + 1 + 1 : Int) = 4 by omega,
             show xz_checked_pad4_len_typed 4 = 0 by decide]; omega

private theorem witnessEncHi_eq :
    let d0 := xz_checked_write_xz_headers_typed witnessDst56 0
    let d1 := xz_checked_write_lzma2_raw_loop_typed d0 24 witnessHiSrc 0 2 true 16385
    let d2 := xz_checked_put_le32_typed (xz_checked_put_pad_zeros_typed d1 30 2) 32 (xz_checked_xz_crc32_typed witnessHiSrc 0 2)
    let d3 := xz_checked_put_u8_typed (xz_checked_put_u8_typed d2 36 0) 37 1
    let d4 := xz_checked_put_u8_typed (xz_checked_put_u8_typed d3 38 22) 39 2
    let d5 := xz_checked_put_le32_typed d4 40 3524288976
    let d6 := xz_checked_put_le32_typed (xz_checked_put_le32_typed d5 44 228147856) 48 1
    let d7 := xz_checked_put_u8_typed (xz_checked_put_u8_typed d6 52 0) 53 1
    witnessEncHi = xz_checked_put_u8_typed (xz_checked_put_u8_typed d7 54 89) 55 90 := by
  dsimp only
  have hslen : aU8VecLenTyped witnessHiSrc = 2 := sparseBuf_len 2 hiSrcByte
  have hdlen : aU8VecLenTyped witnessDst56 = 56 := sparseBuf_len 56 (fun _ => 170)
  have hsz : xz_checked_xz_encode_raw_size_typed 2 = 56 := encode_raw_size_2
  have hchk : xz_checked_xz_encode_raw_check_typed 2 56 0 = 56 := by
    unfold xz_checked_xz_encode_raw_check_typed; rw [hsz]; decide
  have hicrc : aFxXorInt (xz_checked_crc32_pad_typed (xz_checked_crc32_vli_typed (xz_checked_crc32_vli_typed
      (xz_checked_crc32_step_byte_typed (xz_checked_crc32_step_byte_typed 4294967295 0) 1) 22 9) 2 9) 0) 4294967295 = 3524288976 := by
    have v1 : xz_checked_crc32_vli_typed 3374439830 22 9 = 3983647485 := by
      unfold xz_checked_crc32_vli_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega, show (22 : Int) < 128 by omega, ↓reduceDIte]; exact crc_step_idx22
    have v2 : xz_checked_crc32_vli_typed 3983647485 2 9 = 770678319 := by
      unfold xz_checked_crc32_vli_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega, show (2 : Int) < 128 by omega, ↓reduceDIte]; exact crc_step_idx2
    rw [crc_step_init_0, crc_step_0_1, v1, v2]; decide
  have hfcrc : aFxXorInt (xz_checked_crc32_step_byte_typed (xz_checked_crc32_step_byte_typed
      (xz_checked_crc32_step_byte_typed (xz_checked_crc32_step_byte_typed (xz_checked_crc32_step_byte_typed
        (xz_checked_crc32_step_byte_typed 4294967295 (aFxAndInt 1 255)) (aFxAndInt (aFxShrInt 1 8) 255))
        (aFxAndInt (aFxShrInt 1 16) 255)) (aFxAndInt (aFxShrInt 1 24) 255)) 0) 1) 4294967295 = 228147856 := by
    simp only [show aFxAndInt 1 255 = 1 by decide, show aFxAndInt (aFxShrInt 1 8) 255 = 0 by decide,
               show aFxAndInt (aFxShrInt 1 16) 255 = 0 by decide, show aFxAndInt (aFxShrInt 1 24) 255 = 0 by decide]
    rw [crc_step_init_1, crc_step_1_0, crc_step_1_00, crc_step_1_000, crc_step_1_0000, crc_step_1_00001]; decide
  unfold witnessEncHi xz_checked_xz_encode_raw_into_typed
  simp only [hslen, hdlen, show xz_checked_check_span_typed 2 0 2 = true by decide, hchk,
             show ¬ ((56 : Int) < 0) by omega, Bool.not_true, Bool.false_eq_true, decide_false, ↓reduceDIte]
  have h1 : (if _h : (2 : Int) = 0 then 0 else aFxShrInt (aFxAddInt 2 65535) 16) = 1 := by decide
  have h2 : xz_checked_pad4_len_typed 6 = 2 := by decide
  have h3 : xz_checked_vli_enc_len_typed 22 0 9 = 1 := by
    unfold xz_checked_vli_enc_len_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega, show ¬ ((22 : Int) < 0) by omega, show (22 : Int) < 128 by omega, ↓reduceDIte]; omega
  have h4 : xz_checked_vli_enc_len_typed 2 0 9 = 1 := by
    unfold xz_checked_vli_enc_len_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega, show ¬ ((2 : Int) < 0) by omega, show (2 : Int) < 128 by omega, ↓reduceDIte]; omega
  have h5 : aFxAddInt (aFxAddInt 2 1) 1 = 4 := by decide
  have h6 : xz_checked_pad4_len_typed 4 = 0 := by decide
  have h7 : aFxAddInt (aFxAddInt 4 0) 4 = 8 := by decide
  have h8 : aFxSubInt (aFxShrInt 8 2) 1 = 1 := by decide
  simp only [h1, show (2 + 1 * 3 + 1 : Int) = 6 by omega, h2, show (16 + 6 : Int) = 22 by omega,
             h3, h4, h5, h6, h7, h8, hicrc, hfcrc,
             show (0 + 24 : Int) = 24 by omega, show (24 + 6 : Int) = 30 by omega,
             show (30 + 2 : Int) = 32 by omega, show (32 + 4 : Int) = 36 by omega,
             show (36 + 1 : Int) = 37 by omega, show (36 + 2 : Int) = 38 by omega,
             show (38 + 1 : Int) = 39 by omega, show (36 + 4 : Int) = 40 by omega,
             show (40 + 0 : Int) = 40 by omega, show (36 + 8 : Int) = 44 by omega,
             show (44 + 4 : Int) = 48 by omega, show (44 + 8 : Int) = 52 by omega,
             show (44 + 9 : Int) = 53 by omega, show (44 + 10 : Int) = 54 by omega,
             show (44 + 11 : Int) = 55 by omega]
  have hpv1 : ∀ xs : List Int, xz_checked_put_vli_loop_typed xs 38 22 9 = xz_checked_put_u8_typed xs 38 22 := by
    intro xs; unfold xz_checked_put_vli_loop_typed
    simp only [show ¬ ((9 : Int) ≤ 0) by omega, show (22 : Int) < 128 by omega, ↓reduceDIte]
  have hpv2 : ∀ xs : List Int, xz_checked_put_vli_loop_typed xs 39 2 9 = xz_checked_put_u8_typed xs 39 2 := by
    intro xs; unfold xz_checked_put_vli_loop_typed
    simp only [show ¬ ((9 : Int) ≤ 0) by omega, show (2 : Int) < 128 by omega, ↓reduceDIte]
  have hpp0 : ∀ xs : List Int, xz_checked_put_pad_zeros_typed xs 40 0 = xs := by
    intro xs; unfold xz_checked_put_pad_zeros_typed; simp only [show ¬ ((0 : Int) = 1) by omega, show ¬ ((0 : Int) = 2) by omega, show ¬ ((0 : Int) = 3) by omega, ↓reduceDIte]
  rw [hpv1, hpv2, hpp0]

private theorem witnessEncHi_len : aU8VecLenTyped witnessEncHi = 56 := by
  unfold witnessEncHi
  rw [(xz_encode_raw_into_error_leaves_dst_untouched_universal witnessHiSrc witnessDst56 0 2 0).1]
  exact sparseBuf_len 56 (fun _ => 170)

private theorem witnessEncHi_get_lt24 (j : Int) (hj : j < 24) :
    xz_checked_get_u8_typed witnessEncHi j =
      xz_checked_get_u8_typed (xz_checked_write_xz_headers_typed witnessDst56 0) j := by
  rw [witnessEncHi_eq]
  rw [get_u8_put_u8_ne _ 55 j _ (by omega), get_u8_put_u8_ne _ 54 j _ (by omega),
      get_u8_put_u8_ne _ 53 j _ (by omega), get_u8_put_u8_ne _ 52 j _ (by omega),
      get_u8_put_le32_disjoint _ 48 j _ (by omega), get_u8_put_le32_disjoint _ 44 j _ (by omega),
      get_u8_put_le32_disjoint _ 40 j _ (by omega),
      get_u8_put_u8_ne _ 39 j _ (by omega), get_u8_put_u8_ne _ 38 j _ (by omega),
      get_u8_put_u8_ne _ 37 j _ (by omega), get_u8_put_u8_ne _ 36 j _ (by omega),
      get_u8_put_le32_disjoint _ 32 j _ (by omega), get_u8_put_pad_zeros_disjoint _ 30 2 j (by omega)]
  -- step write_lzma2_raw_loop (2 steps: 2 -> 0 -> end marker 0x00 at 29)
  unfold xz_checked_write_lzma2_raw_loop_typed
  simp only [show ¬ ((16385 : Int) ≤ 0) by omega, show ¬ ((2 : Int) ≤ 0) by omega,
             show ¬ ((2 : Int) > 65536) by omega, show (24 + 1 : Int) = 25 by omega,
             show (2 - 1 : Int) = 1 by omega, show (24 + 3 : Int) = 27 by omega,
             show (27 + 2 : Int) = 29 by omega, show (2 - 2 : Int) = 0 by omega,
             show (16385 - 1 : Int) = 16384 by omega, ↓reduceDIte]
  unfold xz_checked_write_lzma2_raw_loop_typed
  simp only [show ¬ ((16384 : Int) ≤ 0) by omega, show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
  rw [get_u8_put_u8_ne _ 29 j _ (by omega),
      get_u8_copy_u8_loop_disjoint _ 27 witnessHiSrc 0 0 2 2 j (by omega) (by omega),
      get_u8_put_be16_disjoint _ 25 j _ (by omega),
      get_u8_put_u8_ne _ 24 j _ (by omega)]

private theorem witnessEncHi_header_bytes :
    xz_checked_get_u8_typed witnessEncHi 0 = 253 ∧
    xz_checked_get_u8_typed witnessEncHi 1 = 55 ∧
    xz_checked_get_u8_typed witnessEncHi 2 = 122 ∧
    xz_checked_get_u8_typed witnessEncHi 3 = 88 ∧
    xz_checked_get_u8_typed witnessEncHi 4 = 90 ∧
    xz_checked_get_u8_typed witnessEncHi 5 = 0 ∧
    xz_checked_get_u8_typed witnessEncHi 6 = 0 ∧
    xz_checked_get_u8_typed witnessEncHi 7 = 1 ∧
    xz_checked_get_le32_typed witnessEncHi 8 = 920527465 ∧
    xz_checked_get_u8_typed witnessEncHi 12 = 2 ∧
    xz_checked_get_u8_typed witnessEncHi 13 = 0 ∧
    xz_checked_get_u8_typed witnessEncHi 14 = 33 ∧
    xz_checked_get_u8_typed witnessEncHi 15 = 1 ∧
    xz_checked_get_u8_typed witnessEncHi 16 = 0 ∧
    xz_checked_get_u8_typed witnessEncHi 17 = 0 ∧
    xz_checked_get_u8_typed witnessEncHi 18 = 0 ∧
    xz_checked_get_u8_typed witnessEncHi 19 = 0 ∧
    xz_checked_get_le32_typed witnessEncHi 20 = 3600230199 := by
  have hdlen : aU8VecLenTyped witnessDst56 = 56 := sparseBuf_len 56 (fun _ => 170)
  have hhc1 : aFxXorInt (xz_checked_crc32_step_byte_typed (xz_checked_crc32_step_byte_typed 4294967295 0) 1) 4294967295 = 920527465 := by
    rw [crc_step_init_0, crc_step_0_1]; decide
  have hhc2 : aFxXorInt (xz_checked_crc32_pad_typed (xz_checked_crc32_step_byte_typed (xz_checked_crc32_step_byte_typed
      (xz_checked_crc32_step_byte_typed (xz_checked_crc32_step_byte_typed (xz_checked_crc32_step_byte_typed 4294967295 2) 0) 33) 1) 0) 3) 4294967295 = 3600230199 := by
    unfold xz_checked_crc32_pad_typed
    simp only [show ¬ ((3 : Int) = 1) by omega, show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte]
    rw [crc_step_bh0, crc_step_bh1, crc_step_bh2, crc_step_bh3, crc_step_bh4, crc_step_bh5, crc_step_bh6, crc_step_bh7]; decide
  let h_hdr := xz_checked_put_le32_typed (xz_checked_put_u8_typed (xz_checked_put_u8_typed
    (xz_checked_put_u8_typed (xz_checked_put_u8_typed (xz_checked_put_u8_typed (xz_checked_put_u8_typed (xz_checked_put_u8_typed (xz_checked_put_u8_typed
      witnessDst56 0 253) 1 55) 2 122) 3 88) 4 90) 5 0) 6 0) 7 1) 8 920527465
  have hw : xz_checked_write_xz_headers_typed witnessDst56 0 =
      xz_checked_put_le32_typed
        (xz_checked_put_u8_typed (xz_checked_put_u8_typed (xz_checked_put_u8_typed
          (xz_checked_put_u8_typed (xz_checked_put_u8_typed (xz_checked_put_u8_typed (xz_checked_put_u8_typed (xz_checked_put_u8_typed
            h_hdr 12 2) 13 0) 14 33) 15 1) 16 0) 17 0) 18 0) 19 0) 20 3600230199 := by
    unfold xz_checked_write_xz_headers_typed; dsimp only [h_hdr]; rw [hhc1, hhc2]; rfl
  have hl_hdr : aU8VecLenTyped h_hdr = 56 := by
    dsimp only [h_hdr]; rw [put_le32_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, hdlen]
  have hlt12 : ∀ j : Int, j < 12 → xz_checked_get_u8_typed witnessEncHi j = xz_checked_get_u8_typed h_hdr j := by
    intro j hj; rw [witnessEncHi_get_lt24 j (by omega), hw]
    rw [get_u8_put_le32_disjoint _ 20 j _ (by omega),
        get_u8_put_u8_ne _ 19 j _ (by omega), get_u8_put_u8_ne _ 18 j _ (by omega),
        get_u8_put_u8_ne _ 17 j _ (by omega), get_u8_put_u8_ne _ 16 j _ (by omega),
        get_u8_put_u8_ne _ 15 j _ (by omega), get_u8_put_u8_ne _ 14 j _ (by omega),
        get_u8_put_u8_ne _ 13 j _ (by omega), get_u8_put_u8_ne _ 12 j _ (by omega)]
  have hle8 : xz_checked_get_le32_typed witnessEncHi 8 = 920527465 := by
    have h1 : xz_checked_get_le32_typed witnessEncHi 8 = xz_checked_get_le32_typed h_hdr 8 := by
      unfold xz_checked_get_le32_typed
      rw [hlt12 8 (by omega), show (8 + 1 : Int) = 9 by omega, hlt12 9 (by omega),
          show (8 + 2 : Int) = 10 by omega, hlt12 10 (by omega),
          show (8 + 3 : Int) = 11 by omega, hlt12 11 (by omega)]
    rw [h1]; dsimp only [h_hdr]
    exact get_le32_put_le32_same _ 8 920527465 (by omega)
      (by rw [put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, hdlen]; omega) (by decide)
  have hle20 : xz_checked_get_le32_typed witnessEncHi 20 = 3600230199 := by
    have h1 : xz_checked_get_le32_typed witnessEncHi 20 =
        xz_checked_get_le32_typed (xz_checked_write_xz_headers_typed witnessDst56 0) 20 := by
      unfold xz_checked_get_le32_typed
      rw [witnessEncHi_get_lt24 20 (by omega), show (20 + 1 : Int) = 21 by omega, witnessEncHi_get_lt24 21 (by omega),
          show (20 + 2 : Int) = 22 by omega, witnessEncHi_get_lt24 22 (by omega),
          show (20 + 3 : Int) = 23 by omega, witnessEncHi_get_lt24 23 (by omega)]
    rw [h1, hw]
    exact get_le32_put_le32_same _ 20 3600230199 (by omega)
      (by rw [put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, hl_hdr]; omega) (by decide)
  have h_lo : xz_checked_get_u8_typed witnessEncHi 0 = 253 ∧ xz_checked_get_u8_typed witnessEncHi 1 = 55 ∧
      xz_checked_get_u8_typed witnessEncHi 2 = 122 ∧ xz_checked_get_u8_typed witnessEncHi 3 = 88 ∧
      xz_checked_get_u8_typed witnessEncHi 4 = 90 ∧ xz_checked_get_u8_typed witnessEncHi 5 = 0 ∧
      xz_checked_get_u8_typed witnessEncHi 6 = 0 ∧ xz_checked_get_u8_typed witnessEncHi 7 = 1 := by
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    all_goals
      rw [hlt12 _ (by omega)]; dsimp only [h_hdr]
      rw [get_u8_put_le32_disjoint _ 8 _ _ (by omega)]
      repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
      exact get_u8_put_u8_same _ _ _ (by omega) (by (repeat rw [put_u8_len]); rw [hdlen]; omega) (by omega) (by omega)
  have h_hi : xz_checked_get_u8_typed witnessEncHi 12 = 2 ∧ xz_checked_get_u8_typed witnessEncHi 13 = 0 ∧
      xz_checked_get_u8_typed witnessEncHi 14 = 33 ∧ xz_checked_get_u8_typed witnessEncHi 15 = 1 ∧
      xz_checked_get_u8_typed witnessEncHi 16 = 0 ∧ xz_checked_get_u8_typed witnessEncHi 17 = 0 ∧
      xz_checked_get_u8_typed witnessEncHi 18 = 0 ∧ xz_checked_get_u8_typed witnessEncHi 19 = 0 := by
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    all_goals
      rw [witnessEncHi_get_lt24 _ (by omega), hw, get_u8_put_le32_disjoint _ 20 _ _ (by omega)]
      repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
      exact get_u8_put_u8_same _ _ _ (by omega) (by (repeat rw [put_u8_len]); rw [hl_hdr]; omega) (by omega) (by omega)
  exact ⟨h_lo.1, h_lo.2.1, h_lo.2.2.1, h_lo.2.2.2.1, h_lo.2.2.2.2.1, h_lo.2.2.2.2.2.1, h_lo.2.2.2.2.2.2.1, h_lo.2.2.2.2.2.2.2, hle8,
         h_hi.1, h_hi.2.1, h_hi.2.2.1, h_hi.2.2.2.1, h_hi.2.2.2.2.1, h_hi.2.2.2.2.2.1, h_hi.2.2.2.2.2.2.1, h_hi.2.2.2.2.2.2.2, hle20⟩

private theorem witnessEncHi_tail_bytes :
    xz_checked_get_u8_typed witnessEncHi 30 = 0 ∧
    xz_checked_get_u8_typed witnessEncHi 31 = 0 ∧
    xz_checked_get_u8_typed witnessEncHi 36 = 0 ∧
    xz_checked_get_u8_typed witnessEncHi 37 = 1 ∧
    xz_checked_get_u8_typed witnessEncHi 38 = 22 ∧
    xz_checked_get_u8_typed witnessEncHi 39 = 2 ∧
    xz_checked_get_le32_typed witnessEncHi 40 = 3524288976 ∧
    xz_checked_get_le32_typed witnessEncHi 44 = 228147856 ∧
    xz_checked_get_le32_typed witnessEncHi 48 = 1 ∧
    xz_checked_get_u8_typed witnessEncHi 52 = 0 ∧
    xz_checked_get_u8_typed witnessEncHi 53 = 1 ∧
    xz_checked_get_u8_typed witnessEncHi 54 = 89 ∧
    xz_checked_get_u8_typed witnessEncHi 55 = 90 := by
  have hdlen : aU8VecLenTyped witnessDst56 = 56 := sparseBuf_len 56 (fun _ => 170)
  let d0 := xz_checked_write_xz_headers_typed witnessDst56 0
  let d1 := xz_checked_write_lzma2_raw_loop_typed d0 24 witnessHiSrc 0 2 true 16385
  let d1p := xz_checked_put_pad_zeros_typed d1 30 2
  let d2 := xz_checked_put_le32_typed d1p 32 (xz_checked_xz_crc32_typed witnessHiSrc 0 2)
  let d3 := xz_checked_put_u8_typed (xz_checked_put_u8_typed d2 36 0) 37 1
  let d4 := xz_checked_put_u8_typed (xz_checked_put_u8_typed d3 38 22) 39 2
  let d5 := xz_checked_put_le32_typed d4 40 3524288976
  let d6 := xz_checked_put_le32_typed (xz_checked_put_le32_typed d5 44 228147856) 48 1
  let d7 := xz_checked_put_u8_typed (xz_checked_put_u8_typed d6 52 0) 53 1
  have heq : witnessEncHi = xz_checked_put_u8_typed (xz_checked_put_u8_typed d7 54 89) 55 90 := witnessEncHi_eq
  have hl_d1 : aU8VecLenTyped d1 = 56 := by dsimp only [d1, d0]; rw [write_lzma2_raw_loop_len, write_xz_headers_len, hdlen]
  have hl_d2 : aU8VecLenTyped d2 = 56 := by dsimp only [d2, d1p]; rw [put_le32_len, put_pad_zeros_len, hl_d1]
  have hl_d4 : aU8VecLenTyped d4 = 56 := by dsimp only [d4, d3]; rw [put_u8_len, put_u8_len, put_u8_len, put_u8_len, hl_d2]
  have hl_d5 : aU8VecLenTyped d5 = 56 := by dsimp only [d5]; rw [put_le32_len, hl_d4]
  have hl_d6 : aU8VecLenTyped d6 = 56 := by dsimp only [d6]; rw [put_le32_len, put_le32_len, hl_d5]
  have hl_d7 : aU8VecLenTyped d7 = 56 := by dsimp only [d7]; rw [put_u8_len, put_u8_len, hl_d6]
  have hle40 : xz_checked_get_le32_typed witnessEncHi 40 = 3524288976 := by
    rw [heq]; dsimp only [d7, d6, d5]
    rw [get_le32_put_u8_disjoint _ 55 40 _ (by omega), get_le32_put_u8_disjoint _ 54 40 _ (by omega),
        get_le32_put_u8_disjoint _ 53 40 _ (by omega), get_le32_put_u8_disjoint _ 52 40 _ (by omega),
        get_le32_put_le32_disjoint _ 48 40 _ (by omega), get_le32_put_le32_disjoint _ 44 40 _ (by omega)]
    exact get_le32_put_le32_same d4 40 3524288976 (by omega) (by rw [hl_d4]; omega) (by decide)
  have hle44 : xz_checked_get_le32_typed witnessEncHi 44 = 228147856 := by
    rw [heq]; dsimp only [d7, d6]
    rw [get_le32_put_u8_disjoint _ 55 44 _ (by omega), get_le32_put_u8_disjoint _ 54 44 _ (by omega),
        get_le32_put_u8_disjoint _ 53 44 _ (by omega), get_le32_put_u8_disjoint _ 52 44 _ (by omega),
        get_le32_put_le32_disjoint _ 48 44 _ (by omega)]
    exact get_le32_put_le32_same d5 44 228147856 (by omega) (by rw [hl_d5]; omega) (by decide)
  have hle48 : xz_checked_get_le32_typed witnessEncHi 48 = 1 := by
    rw [heq]; dsimp only [d7, d6]
    rw [get_le32_put_u8_disjoint _ 55 48 _ (by omega), get_le32_put_u8_disjoint _ 54 48 _ (by omega),
        get_le32_put_u8_disjoint _ 53 48 _ (by omega), get_le32_put_u8_disjoint _ 52 48 _ (by omega)]
    exact get_le32_put_le32_same _ 48 1 (by omega) (by rw [put_le32_len, hl_d5]; omega) (by decide)
  have hlt40 : ∀ j : Int, j < 40 → xz_checked_get_u8_typed witnessEncHi j = xz_checked_get_u8_typed d4 j := by
    intro j hj; rw [heq]; dsimp only [d7, d6, d5]
    rw [get_u8_put_u8_ne _ 55 j _ (by omega), get_u8_put_u8_ne _ 54 j _ (by omega),
        get_u8_put_u8_ne _ 53 j _ (by omega), get_u8_put_u8_ne _ 52 j _ (by omega),
        get_u8_put_le32_disjoint _ 48 j _ (by omega), get_u8_put_le32_disjoint _ 44 j _ (by omega),
        get_u8_put_le32_disjoint _ 40 j _ (by omega)]
  have h30 : xz_checked_get_u8_typed witnessEncHi 30 = 0 := by
    rw [hlt40 30 (by omega)]; dsimp only [d4, d3, d2, d1p]
    rw [get_u8_put_u8_ne _ 39 30 _ (by omega), get_u8_put_u8_ne _ 38 30 _ (by omega),
        get_u8_put_u8_ne _ 37 30 _ (by omega), get_u8_put_u8_ne _ 36 30 _ (by omega),
        get_u8_put_le32_disjoint _ 32 30 _ (by omega)]
    unfold xz_checked_put_pad_zeros_typed; simp only [show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte]
    rw [show (30 + 1 : Int) = 31 by omega, get_u8_put_u8_ne _ 31 30 0 (by omega)]
    exact get_u8_put_u8_same d1 30 0 (by omega) (by rw [hl_d1]; omega) (by omega) (by omega)
  have h31 : xz_checked_get_u8_typed witnessEncHi 31 = 0 := by
    rw [hlt40 31 (by omega)]; dsimp only [d4, d3, d2, d1p]
    rw [get_u8_put_u8_ne _ 39 31 _ (by omega), get_u8_put_u8_ne _ 38 31 _ (by omega),
        get_u8_put_u8_ne _ 37 31 _ (by omega), get_u8_put_u8_ne _ 36 31 _ (by omega),
        get_u8_put_le32_disjoint _ 32 31 _ (by omega)]
    unfold xz_checked_put_pad_zeros_typed; simp only [show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte, show (30 + 1 : Int) = 31 by omega]
    exact get_u8_put_u8_same _ 31 0 (by omega) (by rw [put_u8_len, hl_d1]; omega) (by omega) (by omega)
  have h36 : xz_checked_get_u8_typed witnessEncHi 36 = 0 := by
    rw [hlt40 36 (by omega)]; dsimp only [d4, d3]
    rw [get_u8_put_u8_ne _ 39 36 _ (by omega), get_u8_put_u8_ne _ 38 36 _ (by omega), get_u8_put_u8_ne _ 37 36 _ (by omega)]
    exact get_u8_put_u8_same d2 36 0 (by omega) (by rw [hl_d2]; omega) (by omega) (by omega)
  have h37 : xz_checked_get_u8_typed witnessEncHi 37 = 1 := by
    rw [hlt40 37 (by omega)]; dsimp only [d4, d3]
    rw [get_u8_put_u8_ne _ 39 37 _ (by omega), get_u8_put_u8_ne _ 38 37 _ (by omega)]
    exact get_u8_put_u8_same _ 37 1 (by omega) (by rw [put_u8_len, hl_d2]; omega) (by omega) (by omega)
  have h38 : xz_checked_get_u8_typed witnessEncHi 38 = 22 := by
    rw [hlt40 38 (by omega)]; dsimp only [d4]
    rw [get_u8_put_u8_ne _ 39 38 _ (by omega)]
    exact get_u8_put_u8_same d3 38 22 (by omega) (by dsimp only [d3]; rw [put_u8_len, put_u8_len, hl_d2]; omega) (by omega) (by omega)
  have h39 : xz_checked_get_u8_typed witnessEncHi 39 = 2 := by
    rw [hlt40 39 (by omega)]; dsimp only [d4]
    exact get_u8_put_u8_same _ 39 2 (by omega) (by dsimp only [d3]; rw [put_u8_len, put_u8_len, put_u8_len, hl_d2]; omega) (by omega) (by omega)
  have h52 : xz_checked_get_u8_typed witnessEncHi 52 = 0 := by
    rw [heq]; dsimp only [d7]
    rw [get_u8_put_u8_ne _ 55 52 _ (by omega), get_u8_put_u8_ne _ 54 52 _ (by omega), get_u8_put_u8_ne _ 53 52 _ (by omega)]
    exact get_u8_put_u8_same d6 52 0 (by omega) (by rw [hl_d6]; omega) (by omega) (by omega)
  have h53 : xz_checked_get_u8_typed witnessEncHi 53 = 1 := by
    rw [heq]; dsimp only [d7]
    rw [get_u8_put_u8_ne _ 55 53 _ (by omega), get_u8_put_u8_ne _ 54 53 _ (by omega)]
    exact get_u8_put_u8_same _ 53 1 (by omega) (by rw [put_u8_len, hl_d6]; omega) (by omega) (by omega)
  have h54 : xz_checked_get_u8_typed witnessEncHi 54 = 89 := by
    rw [heq, get_u8_put_u8_ne _ 55 54 _ (by omega)]
    exact get_u8_put_u8_same d7 54 89 (by omega) (by rw [hl_d7]; omega) (by omega) (by omega)
  have h55 : xz_checked_get_u8_typed witnessEncHi 55 = 90 := by
    rw [heq]
    exact get_u8_put_u8_same _ 55 90 (by omega) (by rw [put_u8_len, hl_d7]; omega) (by omega) (by omega)
  exact ⟨h30, h31, h36, h37, h38, h39, hle40, hle44, hle48, h52, h53, h54, h55⟩

private theorem witnessEncHi_lzma2_bytes :
    xz_checked_get_u8_typed witnessEncHi 24 = 1 ∧
    xz_checked_get_u8_typed witnessEncHi 25 = 0 ∧
    xz_checked_get_u8_typed witnessEncHi 26 = 1 ∧
    xz_checked_get_u8_typed witnessEncHi 29 = 0 := by
  have hdlen : aU8VecLenTyped witnessDst56 = 56 := sparseBuf_len 56 (fun _ => 170)
  let d0 := xz_checked_write_xz_headers_typed witnessDst56 0
  let d1 := xz_checked_write_lzma2_raw_loop_typed d0 24 witnessHiSrc 0 2 true 16385
  let d1p := xz_checked_put_pad_zeros_typed d1 30 2
  let d2 := xz_checked_put_le32_typed d1p 32 (xz_checked_xz_crc32_typed witnessHiSrc 0 2)
  let d3 := xz_checked_put_u8_typed (xz_checked_put_u8_typed d2 36 0) 37 1
  let d4 := xz_checked_put_u8_typed (xz_checked_put_u8_typed d3 38 22) 39 2
  let d5 := xz_checked_put_le32_typed d4 40 3524288976
  let d6 := xz_checked_put_le32_typed (xz_checked_put_le32_typed d5 44 228147856) 48 1
  let d7 := xz_checked_put_u8_typed (xz_checked_put_u8_typed d6 52 0) 53 1
  have heq : witnessEncHi = xz_checked_put_u8_typed (xz_checked_put_u8_typed d7 54 89) 55 90 := witnessEncHi_eq
  have hl_d0 : aU8VecLenTyped d0 = 56 := by dsimp only [d0]; rw [write_xz_headers_len, hdlen]
  have hlt30 : ∀ k : Int, k < 30 → xz_checked_get_u8_typed witnessEncHi k = xz_checked_get_u8_typed d1 k := by
    intro k hk
    rw [heq]; dsimp only [d7, d6, d5, d4, d3, d2, d1p]
    rw [get_u8_put_u8_ne _ 55 k _ (by omega), get_u8_put_u8_ne _ 54 k _ (by omega),
        get_u8_put_u8_ne _ 53 k _ (by omega), get_u8_put_u8_ne _ 52 k _ (by omega),
        get_u8_put_le32_disjoint _ 48 k _ (by omega), get_u8_put_le32_disjoint _ 44 k _ (by omega),
        get_u8_put_le32_disjoint _ 40 k _ (by omega),
        get_u8_put_u8_ne _ 39 k _ (by omega), get_u8_put_u8_ne _ 38 k _ (by omega),
        get_u8_put_u8_ne _ 37 k _ (by omega), get_u8_put_u8_ne _ 36 k _ (by omega),
        get_u8_put_le32_disjoint _ 32 k _ (by omega)]
    unfold xz_checked_put_pad_zeros_typed; simp only [show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte]
    rw [get_u8_put_u8_ne _ (30 + 1) k _ (by omega), get_u8_put_u8_ne _ 30 k _ (by omega)]
  have hd1_eq : d1 = xz_checked_put_u8_typed
      (xz_checked_copy_u8_loop_typed
        (xz_checked_put_be16_typed (xz_checked_put_u8_typed d0 24 1) 25 1) 27 witnessHiSrc 0 0 2 2) 29 0 := by
    dsimp only [d1]
    unfold xz_checked_write_lzma2_raw_loop_typed
    simp only [show ¬ ((16385 : Int) ≤ 0) by omega, show ¬ ((2 : Int) ≤ 0) by omega,
               show ¬ ((2 : Int) > 65536) by omega, show (24 + 1 : Int) = 25 by omega,
               show (2 - 1 : Int) = 1 by omega, show (24 + 3 : Int) = 27 by omega,
               show (27 + 2 : Int) = 29 by omega, show (0 + 2 : Int) = 2 by omega,
               show (2 - 2 : Int) = 0 by omega, show (16385 - 1 : Int) = 16384 by omega,
               show (if _h : true = true then (1 : Int) else 2) = 1 by decide, ↓reduceDIte]
    unfold xz_checked_write_lzma2_raw_loop_typed
    simp only [show ¬ ((16384 : Int) ≤ 0) by omega, show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
  let db := xz_checked_put_be16_typed (xz_checked_put_u8_typed d0 24 1) 25 1
  have hl_db : aU8VecLenTyped db = 56 := by
    dsimp only [db]; unfold xz_checked_put_be16_typed; rw [put_u8_len, put_u8_len, put_u8_len, hl_d0]
  have hcopy_lt27 : ∀ k : Int, k < 27 →
      xz_checked_get_u8_typed (xz_checked_copy_u8_loop_typed db 27 witnessHiSrc 0 0 2 2) k =
        xz_checked_get_u8_typed db k := by
    intro k hk
    unfold xz_checked_copy_u8_loop_typed
    simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((0 : Int) ≥ 2) by omega,
               show (27 + 0 : Int) = 27 by omega, show (0 + 1 : Int) = 1 by omega,
               show (2 - 1 : Int) = 1 by omega, ↓reduceDIte]
    unfold xz_checked_copy_u8_loop_typed
    simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((1 : Int) ≥ 2) by omega,
               show (27 + 1 : Int) = 28 by omega, show (1 + 1 : Int) = 2 by omega,
               show (1 - 1 : Int) = 0 by omega, ↓reduceDIte]
    unfold xz_checked_copy_u8_loop_typed
    simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
    rw [get_u8_put_u8_ne _ 28 k _ (by omega), get_u8_put_u8_ne _ 27 k _ (by omega)]
  have hl_cp : aU8VecLenTyped (xz_checked_copy_u8_loop_typed db 27 witnessHiSrc 0 0 2 2) = 56 := by
    unfold xz_checked_copy_u8_loop_typed
    simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((0 : Int) ≥ 2) by omega, ↓reduceDIte]
    unfold xz_checked_copy_u8_loop_typed
    simp only [show ¬ ((2 - 1 : Int) ≤ 0) by omega, show ¬ ((0 + 1 : Int) ≥ 2) by omega, ↓reduceDIte]
    unfold xz_checked_copy_u8_loop_typed
    simp only [show (2 - 1 - 1 : Int) ≤ 0 by omega, ↓reduceDIte]
    rw [put_u8_len, put_u8_len, hl_db]
  refine ⟨?_, ?_, ?_, ?_⟩
  · rw [hlt30 24 (by omega), hd1_eq, get_u8_put_u8_ne _ 29 24 _ (by omega), hcopy_lt27 24 (by omega)]
    dsimp only [db]; unfold xz_checked_put_be16_typed
    rw [get_u8_put_u8_ne _ (25 + 1) 24 _ (by omega), get_u8_put_u8_ne _ 25 24 _ (by omega)]
    exact get_u8_put_u8_same d0 24 1 (by omega) (by rw [hl_d0]; omega) (by omega) (by omega)
  · rw [hlt30 25 (by omega), hd1_eq, get_u8_put_u8_ne _ 29 25 _ (by omega), hcopy_lt27 25 (by omega)]
    dsimp only [db]; unfold xz_checked_put_be16_typed
    rw [get_u8_put_u8_ne _ (25 + 1) 25 _ (by omega), show aFxAndInt (aFxShrInt 1 8) 255 = 0 by decide]
    exact get_u8_put_u8_same _ 25 0 (by omega) (by rw [put_u8_len, hl_d0]; omega) (by omega) (by omega)
  · rw [hlt30 26 (by omega), hd1_eq, get_u8_put_u8_ne _ 29 26 _ (by omega), hcopy_lt27 26 (by omega)]
    dsimp only [db]; unfold xz_checked_put_be16_typed
    rw [show aFxAndInt 1 255 = 1 by decide]
    exact get_u8_put_u8_same _ 26 1 (by omega) (by rw [put_u8_len, put_u8_len, hl_d0]; omega) (by omega) (by omega)
  · rw [hlt30 29 (by omega), hd1_eq]
    exact get_u8_put_u8_same _ 29 0 (by omega) (by rw [hl_cp]; omega) (by omega) (by omega)

/-- Witness Theorem 23: Canonical `xz-encode-raw-into` -> `xz-validate-into` round-trip on
    2-byte payload `"Hi"` (`[72, 105]`, encoded size `56 B`, Check Type `1` = CRC-32): even
    under `FLAG-REQUIRE-CHECK` (`flags = 2`), validation verifies all 4 IEEE CRC-32s (Stream
    Header, Block Header, Index, Stream Footer), the LZMA2 filter chain (`dict = 4096 B`),
    and block/index lockstep, returning `rc = 56`, exact 10-slot metadata
    `[56, 1, 1, 2, 4096, 36, 56, 4, 0, 0]`, and `xz-valid? = true`. -/
theorem witness_encode_raw_roundtrip :
    xz_checked_xz_encode_raw_size_typed 2 = 56 ∧
    xz_checked_xz_encode_raw_check_typed 2 56 0 = 56 ∧
    let res := xz_checked_xz_validate_into_typed witnessEncHi 0 56 2 16 1024 65536 dirtyMeta
    xz_checked_xz_meta_rc_typed res = 56 ∧
    aI64VecRefTyped res 1 = 1 ∧
    aI64VecRefTyped res 2 = 1 ∧
    aI64VecRefTyped res 3 = 2 ∧
    aI64VecRefTyped res 4 = 4096 ∧
    aI64VecRefTyped res 5 = 36 ∧
    aI64VecRefTyped res 6 = 56 ∧
    aI64VecRefTyped res 7 = 4 ∧
    aI64VecRefTyped res 8 = 0 ∧
    aI64VecRefTyped res 9 = 0 ∧
    xz_checked_xz_valid_p_typed witnessEncHi 0 56 2 16 1024 65536 = true := by
  dsimp only
  have hlen : aU8VecLenTyped witnessEncHi = 56 := witnessEncHi_len
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hh := witnessEncHi_header_bytes
  have ht := witnessEncHi_tail_bytes
  have hsz : xz_checked_xz_encode_raw_size_typed 2 = 56 := encode_raw_size_2
  have hchk : xz_checked_xz_encode_raw_check_typed 2 56 0 = 56 := by
    unfold xz_checked_xz_encode_raw_check_typed; rw [hsz]; decide
  -- 1. Stream Header CRC-32 & check-stream-header
  have hhcrc : xz_checked_xz_crc32_typed witnessEncHi 6 2 = 920527465 := by
    unfold xz_checked_xz_crc32_typed
    simp only [show xz_checked_check_span_typed (aU8VecLenTyped witnessEncHi) 6 2 = true by rw [hlen]; decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [show (6 + 2 : Int) = 8 by omega,
        crc32_loop_step_val _ 6 8 4294967295 0 771559538 _ _ (by omega) (by omega) hh.2.2.2.2.2.2.1 crc_step_init_0, show (6 + 1 : Int) = 7 by omega,
        crc32_loop_step_val _ 7 8 771559538 1 3374439830 _ _ (by omega) (by omega) hh.2.2.2.2.2.2.2.1 crc_step_0_1, show (7 + 1 : Int) = 8 by omega,
        crc32_loop_done _ 8 8 3374439830 _ _ (by omega)]
    decide
  have hct : xz_checked_check_stream_header_typed witnessEncHi 0 2 = 1 := by
    unfold xz_checked_check_stream_header_typed
    rw [hh.1, show (0 + 1 : Int) = 1 by omega, hh.2.1, show (0 + 2 : Int) = 2 by omega, hh.2.2.1,
        show (0 + 3 : Int) = 3 by omega, hh.2.2.2.1, show (0 + 4 : Int) = 4 by omega, hh.2.2.2.2.1,
        show (0 + 5 : Int) = 5 by omega, hh.2.2.2.2.2.1, show (0 + 6 : Int) = 6 by omega, hh.2.2.2.2.2.2.1,
        show (0 + 7 : Int) = 7 by omega, hh.2.2.2.2.2.2.2.1, show (0 + 8 : Int) = 8 by omega,
        hh.2.2.2.2.2.2.2.2.1, hhcrc]
    decide
  -- 2. Footer CRC-32, Stream Padding & LZMA2 chunk scan
  have hlz := witnessEncHi_lzma2_bytes
  have hnp56 : xz_checked_scan_stream_pad_from_typed witnessEncHi 56 56 = 56 := by
    unfold xz_checked_scan_stream_pad_from_typed xz_checked_scan_stream_pad_typed; decide
  have hfcrc : xz_checked_xz_crc32_typed witnessEncHi 48 6 = 228147856 := by
    have h48_all : xz_checked_get_u8_typed witnessEncHi 48 = 1 ∧ xz_checked_get_u8_typed witnessEncHi 49 = 0 ∧
        xz_checked_get_u8_typed witnessEncHi 50 = 0 ∧ xz_checked_get_u8_typed witnessEncHi 51 = 0 := by
      have h := ht.2.2.2.2.2.2.2.2.1; unfold xz_checked_get_le32_typed at h
      rw [show (48 + 1 : Int) = 49 by omega, show (48 + 2 : Int) = 50 by omega, show (48 + 3 : Int) = 51 by omega] at h
      have b0 := get_u8_bounds witnessEncHi 48; have b1 := get_u8_bounds witnessEncHi 49
      have b2 := get_u8_bounds witnessEncHi 50; have b3 := get_u8_bounds witnessEncHi 51
      omega
    unfold xz_checked_xz_crc32_typed
    simp only [show xz_checked_check_span_typed (aU8VecLenTyped witnessEncHi) 48 6 = true by rw [hlen]; decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [show (48 + 6 : Int) = 54 by omega,
        crc32_loop_step_val _ 48 54 4294967295 1 1526341860 _ _ (by omega) (by omega) h48_all.1 crc_step_init_1, show (48 + 1 : Int) = 49 by omega,
        crc32_loop_step_val _ 49 54 1526341860 0 2805849153 _ _ (by omega) (by omega) h48_all.2.1 crc_step_1_0, show (49 + 1 : Int) = 50 by omega,
        crc32_loop_step_val _ 50 54 2805849153 0 24923354 _ _ (by omega) (by omega) h48_all.2.2.1 crc_step_1_00, show (50 + 1 : Int) = 51 by omega,
        crc32_loop_step_val _ 51 54 24923354 0 1711753094 _ _ (by omega) (by omega) h48_all.2.2.2 crc_step_1_000, show (51 + 1 : Int) = 52 by omega,
        crc32_loop_step_val _ 52 54 1711753094 0 79503698 _ _ (by omega) (by omega) ht.2.2.2.2.2.2.2.2.2.1 crc_step_1_0000, show (52 + 1 : Int) = 53 by omega,
        crc32_loop_step_val _ 53 54 79503698 1 4066819439 _ _ (by omega) (by omega) ht.2.2.2.2.2.2.2.2.2.2.1 crc_step_1_00001, show (53 + 1 : Int) = 54 by omega,
        crc32_loop_done _ 54 54 4066819439 _ _ (by omega)]
    decide
  -- 3. Index CRC-32 & validate-index
  have hicrc : xz_checked_xz_crc32_typed witnessEncHi 36 4 = 3524288976 := by
    unfold xz_checked_xz_crc32_typed
    simp only [show xz_checked_check_span_typed (aU8VecLenTyped witnessEncHi) 36 4 = true by rw [hlen]; decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [show (36 + 4 : Int) = 40 by omega,
        crc32_loop_step_val _ 36 40 4294967295 0 771559538 _ _ (by omega) (by omega) ht.2.2.1 crc_step_init_0, show (36 + 1 : Int) = 37 by omega,
        crc32_loop_step_val _ 37 40 771559538 1 3374439830 _ _ (by omega) (by omega) ht.2.2.2.1 crc_step_0_1, show (37 + 1 : Int) = 38 by omega,
        crc32_loop_step_val _ 38 40 3374439830 22 3983647485 _ _ (by omega) (by omega) ht.2.2.2.2.1 crc_step_idx22, show (38 + 1 : Int) = 39 by omega,
        crc32_loop_step_val _ 39 40 3983647485 2 770678319 _ _ (by omega) (by omega) ht.2.2.2.2.2.1 crc_step_idx2, show (39 + 1 : Int) = 40 by omega,
        crc32_loop_done _ 40 40 770678319 _ _ (by omega)]
    decide
  have hvn37 : xz_checked_vli_next_typed witnessEncHi 37 56 0 9 = 38 := by
    unfold xz_checked_vli_next_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega,
      show (((decide ((37 : Int) < 0)) || (decide ((37 : Int) ≥ 56))) || (decide ((0 : Int) > 8))) = false by decide,
      Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, ht.2.2.2.1, show (1 : Int) < 128 by omega, ↓reduceDIte]; decide
  have hvv37 : xz_checked_vli_val_typed witnessEncHi 37 56 0 0 0 9 = 1 := by
    unfold xz_checked_vli_val_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega,
      show (((decide ((37 : Int) < 0)) || (decide ((37 : Int) ≥ 56))) || (decide ((0 : Int) > 8))) = false by decide,
      Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, ht.2.2.2.1, show (1 : Int) < 128 by omega, ↓reduceDIte]; decide
  have hvn38 : xz_checked_vli_next_typed witnessEncHi 38 56 0 9 = 39 := by
    unfold xz_checked_vli_next_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega,
      show (((decide ((38 : Int) < 0)) || (decide ((38 : Int) ≥ 56))) || (decide ((0 : Int) > 8))) = false by decide,
      Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, ht.2.2.2.2.1, show (22 : Int) < 128 by omega, ↓reduceDIte]; decide
  have hvv38 : xz_checked_vli_val_typed witnessEncHi 38 56 0 0 0 9 = 22 := by
    unfold xz_checked_vli_val_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega,
      show (((decide ((38 : Int) < 0)) || (decide ((38 : Int) ≥ 56))) || (decide ((0 : Int) > 8))) = false by decide,
      Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, ht.2.2.2.2.1, show (22 : Int) < 128 by omega, ↓reduceDIte]; decide
  have hvn39 : xz_checked_vli_next_typed witnessEncHi 39 56 0 9 = 40 := by
    unfold xz_checked_vli_next_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega,
      show (((decide ((39 : Int) < 0)) || (decide ((39 : Int) ≥ 56))) || (decide ((0 : Int) > 8))) = false by decide,
      Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, ht.2.2.2.2.2.1, show (2 : Int) < 128 by omega, ↓reduceDIte]; decide
  have hvv39 : xz_checked_vli_val_typed witnessEncHi 39 56 0 0 0 9 = 2 := by
    unfold xz_checked_vli_val_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega,
      show (((decide ((39 : Int) < 0)) || (decide ((39 : Int) ≥ 56))) || (decide ((0 : Int) > 8))) = false by decide,
      Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, ht.2.2.2.2.2.1, show (2 : Int) < 128 by omega, ↓reduceDIte]; decide
  have hvn38_40 : xz_checked_vli_next_typed witnessEncHi 38 40 0 9 = 39 := by
    unfold xz_checked_vli_next_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega,
      show (((decide ((38 : Int) < 0)) || (decide ((38 : Int) ≥ 40))) || (decide ((0 : Int) > 8))) = false by decide,
      Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, ht.2.2.2.2.1, show (22 : Int) < 128 by omega, ↓reduceDIte]; decide
  have hvv38_40 : xz_checked_vli_val_typed witnessEncHi 38 40 0 0 0 9 = 22 := by
    unfold xz_checked_vli_val_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega,
      show (((decide ((38 : Int) < 0)) || (decide ((38 : Int) ≥ 40))) || (decide ((0 : Int) > 8))) = false by decide,
      Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, ht.2.2.2.2.1, show (22 : Int) < 128 by omega, ↓reduceDIte]; decide
  have hvn39_40 : xz_checked_vli_next_typed witnessEncHi 39 40 0 9 = 40 := by
    unfold xz_checked_vli_next_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega,
      show (((decide ((39 : Int) < 0)) || (decide ((39 : Int) ≥ 40))) || (decide ((0 : Int) > 8))) = false by decide,
      Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, ht.2.2.2.2.2.1, show (2 : Int) < 128 by omega, ↓reduceDIte]; decide
  have hvv39_40 : xz_checked_vli_val_typed witnessEncHi 39 40 0 0 0 9 = 2 := by
    unfold xz_checked_vli_val_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega,
      show (((decide ((39 : Int) < 0)) || (decide ((39 : Int) ≥ 40))) || (decide ((0 : Int) > 8))) = false by decide,
      Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, ht.2.2.2.2.2.1, show (2 : Int) < 128 by omega, ↓reduceDIte]; decide
  have hz40 : xz_checked_zeros_ok_p_typed witnessEncHi 40 40 = true := by
    unfold xz_checked_zeros_ok_p_typed
    simp only [hlen, show (((decide ((40 : Int) < 0)) || (decide ((40 : Int) > 40))) || (decide ((40 : Int) > 56))) = false by decide,
               Bool.false_eq_true, ↓reduceDIte, show (40 - 40 : Int) = 0 by omega]
    unfold xz_checked_zeros_range_p_typed; decide
  -- 4. Block Header CRC-32, LZMA2 chunk scan, Pass-1 scan-blocks-from, Index/Footer & Pass-2 lockstep
  have hbhcrc : xz_checked_xz_crc32_typed witnessEncHi 12 8 = 3600230199 := by
    unfold xz_checked_xz_crc32_typed
    simp only [show xz_checked_check_span_typed (aU8VecLenTyped witnessEncHi) 12 8 = true by rw [hlen]; decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [show (12 + 8 : Int) = 20 by omega,
        crc32_loop_step_val _ 12 20 4294967295 2 3287511390 _ _ (by omega) (by omega) hh.2.2.2.2.2.2.2.2.2.1 crc_step_bh0, show (12 + 1 : Int) = 13 by omega,
        crc32_loop_step_val _ 13 20 3287511390 0 2349895554 _ _ (by omega) (by omega) hh.2.2.2.2.2.2.2.2.2.2.1 crc_step_bh1, show (13 + 1 : Int) = 14 by omega,
        crc32_loop_step_val _ 14 20 2349895554 33 1330897629 _ _ (by omega) (by omega) hh.2.2.2.2.2.2.2.2.2.2.2.1 crc_step_bh2, show (14 + 1 : Int) = 15 by omega,
        crc32_loop_step_val _ 15 20 1330897629 1 2401946909 _ _ (by omega) (by omega) hh.2.2.2.2.2.2.2.2.2.2.2.2.1 crc_step_bh3, show (15 + 1 : Int) = 16 by omega,
        crc32_loop_step_val _ 16 20 2401946909 0 1669940756 _ _ (by omega) (by omega) hh.2.2.2.2.2.2.2.2.2.2.2.2.2.1 crc_step_bh4, show (16 + 1 : Int) = 17 by omega,
        crc32_loop_step_val _ 17 20 1669940756 0 448355643 _ _ (by omega) (by omega) hh.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1 crc_step_bh5, show (17 + 1 : Int) = 18 by omega,
        crc32_loop_step_val _ 18 20 448355643 0 2970701945 _ _ (by omega) (by omega) hh.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1 crc_step_bh6, show (18 + 1 : Int) = 19 by omega,
        crc32_loop_step_val _ 19 20 2970701945 0 694737096 _ _ (by omega) (by omega) hh.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1 crc_step_bh7, show (19 + 1 : Int) = 20 by omega,
        crc32_loop_done _ 20 20 694737096 _ _ (by omega)]
    decide
  have hz17 : xz_checked_zeros_ok_p_typed witnessEncHi 17 20 = true := by
    unfold xz_checked_zeros_ok_p_typed
    simp only [hlen, show (((decide ((17 : Int) < 0)) || (decide ((17 : Int) > 20))) || (decide ((20 : Int) > 56))) = false by decide,
               Bool.false_eq_true, ↓reduceDIte, show (20 - 17 : Int) = 3 by omega]
    unfold xz_checked_zeros_range_p_typed
    simp only [show ¬ ((3 : Int) ≤ 0) by omega, show ¬ ((17 : Int) ≥ 20) by omega, hh.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (17 + 1 : Int) = 18 by omega, show (3 - 1 : Int) = 2 by omega]
    unfold xz_checked_zeros_range_p_typed
    simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((18 : Int) ≥ 20) by omega, hh.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (18 + 1 : Int) = 19 by omega, show (2 - 1 : Int) = 1 by omega]
    unfold xz_checked_zeros_range_p_typed
    simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((19 : Int) ≥ 20) by omega, hh.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (19 + 1 : Int) = 20 by omega, show (1 - 1 : Int) = 0 by omega]
    unfold xz_checked_zeros_range_p_typed; decide
  have hz30 : xz_checked_zeros_ok_p_typed witnessEncHi 30 32 = true := by
    unfold xz_checked_zeros_ok_p_typed
    simp only [hlen, show (((decide ((30 : Int) < 0)) || (decide ((30 : Int) > 32))) || (decide ((32 : Int) > 56))) = false by decide,
               Bool.false_eq_true, ↓reduceDIte, show (32 - 30 : Int) = 2 by omega]
    unfold xz_checked_zeros_range_p_typed
    simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((30 : Int) ≥ 32) by omega, ht.1, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (30 + 1 : Int) = 31 by omega, show (2 - 1 : Int) = 1 by omega]
    unfold xz_checked_zeros_range_p_typed
    simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((31 : Int) ≥ 32) by omega, ht.2.1, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (31 + 1 : Int) = 32 by omega, show (1 - 1 : Int) = 0 by omega]
    unfold xz_checked_zeros_range_p_typed; decide
  have hlz_scan : ∀ (end_v : Int) (mt : List Int), 30 ≤ end_v →
      xz_checked_scan_lzma2_from_typed witnessEncHi 24 end_v 1024 mt =
        xz_checked_put_i64_typed (xz_checked_put_i64_typed mt 0 30) 3 2 := by
    intro end_v mt he
    have hnxt : xz_checked_lzma2_chunk_next_typed witnessEncHi 24 end_v 3 = 29 := by
      have hrn : xz_checked_lzma2_reset_next_typed 1 3 = 2 := by decide
      unfold xz_checked_lzma2_chunk_next_typed xz_checked_get_be16_typed
      simp only [hlz.1, hrn, show ¬ ((2 : Int) < 0) by omega,
                 show (24 + 1 : Int) = 25 by omega, show (25 + 1 : Int) = 26 by omega,
                 hlz.2.1, hlz.2.2.1, decide_true, Bool.true_or,
                 show ¬ (end_v - 24 < 3) by omega, show ¬ (0 * 256 + 1 + 1 > end_v - 24 - 3) by omega, ↓reduceDIte]
      omega
    have hulen : xz_checked_lzma2_chunk_ulen_typed witnessEncHi 24 = 2 := by
      unfold xz_checked_lzma2_chunk_ulen_typed xz_checked_get_be16_typed
      simp only [hlz.1, show (24 + 1 : Int) = 25 by omega, show (25 + 1 : Int) = 26 by omega,
                 hlz.2.1, hlz.2.2.1, show (1 : Int) < 128 by omega, ↓reduceDIte]; omega
    unfold xz_checked_scan_lzma2_from_typed
    simp only [show ¬ (end_v - 24 < 0) by omega, ↓reduceDIte]
    unfold xz_checked_scan_lzma2_chunks_typed
    simp only [show ¬ (end_v - 24 ≤ 0) by omega, show ¬ ((24 : Int) ≥ end_v) by omega,
               hlz.1, show ¬ ((1 : Int) = 0) by omega, hnxt, show ¬ ((29 : Int) < 0) by omega,
               hulen, show ¬ ((2 : Int) > 1024) by omega, ↓reduceDIte]
    unfold xz_checked_scan_lzma2_chunks_typed
    simp only [show ¬ (end_v - 24 - 1 ≤ 0) by omega, show ¬ ((29 : Int) ≥ end_v) by omega,
               hlz.2.2.2, show (29 + 1 : Int) = 30 by omega, show (0 + 2 : Int) = 2 by omega, ↓reduceDIte]
  let m0 := xz_checked_meta_write_typed dirtyMeta 0 1 0 0 0 0 0 4 0 0
  have hm0_len : 10 ≤ aI64VecLenTyped m0 := by dsimp only [m0]; rw [meta_write_len]; exact hge10
  have hm0_get : xz_checked_get_i64_typed m0 4 = 0 ∧ xz_checked_get_i64_typed m0 8 = 0 ∧ xz_checked_get_i64_typed m0 9 = 0 := by
    have hget : ∀ k : Int, k = 4 ∨ k = 8 ∨ k = 9 → xz_checked_get_i64_typed m0 k = 0 := by
      intro k hk
      unfold xz_checked_get_i64_typed; dsimp only [m0]
      rw [meta_write_len]
      simp only [show ((decide (k ≥ 0)) && (decide (k < aI64VecLenTyped dirtyMeta))) = true by
                   simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
      rw [meta_write_ref dirtyMeta hge10 0 1 0 0 0 0 0 4 0 0 k (by omega) (by omega)]
      rcases hk with rfl | rfl | rfl <;> rfl
    exact ⟨hget 4 (Or.inl rfl), hget 8 (Or.inr (Or.inl rfl)), hget 9 (Or.inr (Or.inr rfl))⟩
  let mf := xz_checked_put_i64_typed (xz_checked_put_i64_typed (xz_checked_put_i64_typed (xz_checked_put_i64_typed m0 0 17) 4 4096) 8 0) 9 0
  let mlz := xz_checked_put_i64_typed (xz_checked_put_i64_typed mf 0 30) 3 2
  let mb := xz_checked_put_i64_typed mlz 0 36
  let m1 := xz_checked_put_i64_typed (xz_checked_put_i64_typed (xz_checked_put_i64_typed mb 0 36) 2 1) 3 2
  let ms := xz_checked_put_i64_typed (xz_checked_put_i64_typed m1 0 40) 3 2
  let m2 := xz_checked_put_i64_typed (xz_checked_put_i64_typed (xz_checked_put_i64_typed (xz_checked_put_i64_typed ms 0 38) 5 36) 6 56) 9 (aFxOrInt (xz_checked_get_i64_typed ms 9) 0)
  let mlz2 := xz_checked_put_i64_typed (xz_checked_put_i64_typed m2 0 30) 3 2
  let mlk := xz_checked_put_i64_typed (xz_checked_put_i64_typed mlz2 0 36) 3 40
  let m3 := xz_checked_put_i64_typed mlk 0 0
  have hmf_len : 10 ≤ aI64VecLenTyped mf := by dsimp only [mf]; rw [put_i64_len, put_i64_len, put_i64_len, put_i64_len]; exact hm0_len
  have hmlz_len : 10 ≤ aI64VecLenTyped mlz := by dsimp only [mlz]; rw [put_i64_len, put_i64_len]; exact hmf_len
  have hmb_len : 10 ≤ aI64VecLenTyped mb := by dsimp only [mb]; rw [put_i64_len]; exact hmlz_len
  have hm1_len : 10 ≤ aI64VecLenTyped m1 := by dsimp only [m1]; rw [put_i64_len, put_i64_len, put_i64_len]; exact hmb_len
  have hms_len : 10 ≤ aI64VecLenTyped ms := by dsimp only [ms]; rw [put_i64_len, put_i64_len]; exact hm1_len
  have hm2_len : 10 ≤ aI64VecLenTyped m2 := by dsimp only [m2]; rw [put_i64_len, put_i64_len, put_i64_len, put_i64_len]; exact hms_len
  have hmlz2_len : 10 ≤ aI64VecLenTyped mlz2 := by dsimp only [mlz2]; rw [put_i64_len, put_i64_len]; exact hm2_len
  have hmlk_len : 10 ≤ aI64VecLenTyped mlk := by dsimp only [mlk]; rw [put_i64_len, put_i64_len]; exact hmlz2_len
  have hm3_len : 10 ≤ aI64VecLenTyped m3 := by dsimp only [m3]; rw [put_i64_len]; exact hmlk_len
  have hfilt : xz_checked_validate_filters_typed witnessEncHi 14 20 1 2 65536 0 0 0 m0 = mf := by
    unfold xz_checked_validate_filters_typed; simp only [↓reduceDIte]
    unfold xz_checked_validate_lzma2_final_typed; dsimp only
    have hfn : xz_checked_vli_next_typed witnessEncHi 14 20 0 9 = 15 := by
      unfold xz_checked_vli_next_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega,
        show (((decide ((14 : Int) < 0)) || (decide ((14 : Int) ≥ 20))) || (decide ((0 : Int) > 8))) = false by decide,
        Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, hh.2.2.2.2.2.2.2.2.2.2.2.1, show (33 : Int) < 128 by omega, ↓reduceDIte]; decide
    have hfid : xz_checked_vli_val_typed witnessEncHi 14 20 0 0 0 9 = 33 := by
      unfold xz_checked_vli_val_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega,
        show (((decide ((14 : Int) < 0)) || (decide ((14 : Int) ≥ 20))) || (decide ((0 : Int) > 8))) = false by decide,
        Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, hh.2.2.2.2.2.2.2.2.2.2.2.1, show (33 : Int) < 128 by omega, ↓reduceDIte]; decide
    have hpn : xz_checked_vli_next_typed witnessEncHi 15 20 0 9 = 16 := by
      unfold xz_checked_vli_next_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega,
        show (((decide ((15 : Int) < 0)) || (decide ((15 : Int) ≥ 20))) || (decide ((0 : Int) > 8))) = false by decide,
        Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, hh.2.2.2.2.2.2.2.2.2.2.2.2.1, show (1 : Int) < 128 by omega, ↓reduceDIte]; decide
    have hpl : xz_checked_vli_val_typed witnessEncHi 15 20 0 0 0 9 = 1 := by
      unfold xz_checked_vli_val_typed; simp only [show ¬ ((9 : Int) ≤ 0) by omega,
        show (((decide ((15 : Int) < 0)) || (decide ((15 : Int) ≥ 20))) || (decide ((0 : Int) > 8))) = false by decide,
        Bool.false_eq_true, show ¬ ((0 : Int) = 8) by omega, hh.2.2.2.2.2.2.2.2.2.2.2.2.1, show (1 : Int) < 128 by omega, ↓reduceDIte]; decide
    simp only [hfn, show ¬ ((15 : Int) < 0) by omega, hfid, hpn, show ¬ ((16 : Int) < 0) by omega, hpl,
               hh.2.2.2.2.2.2.2.2.2.2.2.2.2.1, show xz_checked_xz_dict_size_typed 0 = 4096 by decide,
               show (16 + 1 : Int) = 17 by omega,
               show (((!(decide ((33 : Int) = 33))) || (!(decide ((1 : Int) = 1)))) || (decide ((1 : Int) > 20 - 16))) = false by decide,
               show ((decide ((4096 : Int) < 0)) || (decide ((4096 : Int) > 65536))) = false by decide,
               show (4096 : Int) > 0 by omega, decide_true, decide_false, Bool.not_true, Bool.false_or,
               show ¬ ((1 : Int) > 20 - 16) by omega, Bool.false_eq_true, ↓reduceDIte]
    rfl
  have hmf_rc : xz_checked_xz_meta_rc_typed mf = 17 := by
    dsimp only [mf]
    rw [put_i64_rc_eq _ 9 _ (by rw [put_i64_len, put_i64_len, put_i64_len]; exact hm0_len) (by omega),
        put_i64_rc_eq _ 8 _ (by rw [put_i64_len, put_i64_len]; exact hm0_len) (by omega),
        put_i64_rc_eq _ 4 _ (by rw [put_i64_len]; exact hm0_len) (by omega)]
    exact put_i64_rc_0 m0 17 hm0_len
  have hmlz_rc : xz_checked_xz_meta_rc_typed mlz = 30 := by
    dsimp only [mlz]; rw [put_i64_rc_eq _ 3 _ (by rw [put_i64_len]; exact hmf_len) (by omega)]; exact put_i64_rc_0 mf 30 hmf_len
  have hblk_fwd : xz_checked_validate_block_fwd_typed witnessEncHi 12 56 4 2 65536 1024 m0 = mb := by
    unfold xz_checked_validate_block_fwd_typed; dsimp only
    rw [hh.2.2.2.2.2.2.2.2.2.1]
    simp only [show ¬ ((2 : Int) = 0) by omega, show ((2 + 1) * 4 : Int) = 12 by omega,
               show (12 - 4 : Int) = 8 by omega, show (12 + 8 : Int) = 20 by omega,
               show ¬ ((12 : Int) > 56 - 12) by omega, hbhcrc, hh.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2,
               show (12 + 1 : Int) = 13 by omega, hh.2.2.2.2.2.2.2.2.2.2.1,
               show aFxAndInt 0 3 = 0 by decide, show (0 + 1 : Int) = 1 by omega,
               show aFxAndInt 0 64 = 0 by decide, show aFxAndInt 0 128 = 0 by decide,
               show aFxAndInt 0 60 = 0 by decide, show (12 + 2 : Int) = 14 by omega,
               hm0_get.1, hm0_get.2.1, hm0_get.2.2,
               show aFxOrInt 0 (aFxAddInt 0 0) = 0 by decide,
               decide_true, decide_false, Bool.not_true, Bool.false_eq_true, Bool.false_and, Bool.or_false,
               show ¬ ((14 : Int) < 0) by omega, ↓reduceDIte]
    rw [hfilt, hmf_rc]
    simp only [show ¬ ((17 : Int) < 0) by omega, hz17, show (12 + 12 : Int) = 24 by omega,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [hlz_scan 56 mf (by omega), hmlz_rc]
    simp only [show ¬ ((30 : Int) < 0) by omega, show (30 - 24 : Int) = 6 by omega,
               show xz_checked_pad4_len_typed (12 + 6) = 2 by decide,
               show (2 + 4 : Int) = 6 by omega, show ¬ ((6 : Int) > 56 - 30) by omega,
               show (30 + 2 : Int) = 32 by omega, hz30, show (30 + 6 : Int) = 36 by omega,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]; rfl
  have hmb_rc : xz_checked_xz_meta_rc_typed mb = 36 := put_i64_rc_0 mlz 36 hmlz_len
  have hmb_3 : xz_checked_get_i64_typed mb 3 = 2 := by
    unfold xz_checked_get_i64_typed; dsimp only [mb, mlz]
    rw [put_i64_len, put_i64_len, put_i64_len]
    simp only [show ((decide ((3 : Int) ≥ 0)) && (decide ((3 : Int) < aI64VecLenTyped mf))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    rw [put_i64_ref_ne _ 0 3 36 (by omega) (by omega),
        put_i64_ref_same _ 3 2 (by omega) (by rw [put_i64_len]; omega)]
  have hm1_eq : xz_checked_scan_blocks_from_typed witnessEncHi 12 56 16 1024 4 2 65536 m0 = m1 := by
    unfold xz_checked_scan_blocks_from_typed
    simp only [show (56 - 12 : Int) = 44 by omega, show ¬ ((44 : Int) < 0) by omega, ↓reduceDIte]
    unfold xz_checked_scan_blocks_fwd_typed; dsimp only
    simp only [show ¬ ((44 : Int) ≤ 0) by omega, show ¬ ((12 : Int) ≥ 56) by omega,
               hh.2.2.2.2.2.2.2.2.2.1, show ¬ ((2 : Int) = 0) by omega, show ¬ ((0 : Int) ≥ 16) by omega,
               show (1024 - 0 : Int) = 1024 by omega, hblk_fwd, hmb_rc, show ¬ ((36 : Int) < 0) by omega,
               hmb_3, show (0 + 1 : Int) = 1 by omega, show (0 + 2 : Int) = 2 by omega,
               show (44 - 1 : Int) = 43 by omega, ↓reduceDIte]
    unfold xz_checked_scan_blocks_fwd_typed; dsimp only
    simp only [show ¬ ((43 : Int) ≤ 0) by omega, show ¬ ((36 : Int) ≥ 56) by omega, ht.2.2.1, ↓reduceDIte]
    rfl
  have hm1_rc : xz_checked_xz_meta_rc_typed m1 = 36 := by
    dsimp only [m1]
    rw [put_i64_rc_eq _ 3 _ (by rw [put_i64_len, put_i64_len]; exact hmb_len) (by omega),
        put_i64_rc_eq _ 2 _ (by rw [put_i64_len]; exact hmb_len) (by omega)]
    exact put_i64_rc_0 mb 36 hmb_len
  have hm1_cnt : xz_checked_get_i64_typed m1 2 = 1 := by
    unfold xz_checked_get_i64_typed; dsimp only [m1]
    rw [put_i64_len, put_i64_len, put_i64_len]
    simp only [show ((decide ((2 : Int) ≥ 0)) && (decide ((2 : Int) < aI64VecLenTyped mb))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    rw [put_i64_ref_ne _ 3 2 2 (by omega) (by omega),
        put_i64_ref_same _ 2 1 (by omega) (by rw [put_i64_len]; omega)]
  have hm1_tot : xz_checked_get_i64_typed m1 3 = 2 :=
    get_i64_put_same _ 3 2 (by omega) (by rw [put_i64_len, put_i64_len]; omega)
  have hscan : xz_checked_scan_index_records_typed witnessEncHi 38 56 1 (36 - (0 + 12)) 0 0 1024 m1 (by omega) = ms := by
    unfold xz_checked_scan_index_records_typed; dsimp only
    simp only [show ¬ ((1 : Int) ≤ 0) by omega, hvn38, show ¬ ((39 : Int) < 0) by omega,
               hvv38, hvn39, show ¬ ((40 : Int) < 0) by omega, hvv39,
               show (36 - (0 + 12) : Int) = 24 by omega,
               show xz_checked_pad4_len_typed 22 = 2 by decide,
               show (22 + 2 : Int) = 24 by omega, show (0 + 24 : Int) = 24 by omega,
               show (0 + 2 : Int) = 2 by omega, show (1 - 1 : Int) = 0 by omega,
               show ((decide ((22 : Int) < 5)) || (decide ((22 : Int) > 24))) = false by decide,
               show ((decide ((24 : Int) > 24 - 0)) || (decide ((2 : Int) > 1024 - 0))) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    unfold xz_checked_scan_index_records_typed
    simp only [show (0 : Int) ≤ 0 by omega, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]; rfl
  have hm2_eq : xz_checked_validate_index_and_footer_typed witnessEncHi 0 56 36 1 1 2 16 1024 m1 = m2 :=
    validate_index_and_footer_ok witnessEncHi m1 0 56 36 1 1 2 16 1024 38 1 40 40 44 1 56 0
      ht.2.2.1 hvn37 (by omega) hvv37 (by omega) (by omega) rfl ms hscan
      (by dsimp only [ms]; rw [put_i64_rc_eq _ 3 _ (by rw [put_i64_len]; exact hm1_len) (by omega)]; exact put_i64_rc_0 m1 40 hm1_len)
      (by omega) (by decide) (by omega) (by omega) hz40
      (by rw [show (40 - 36 : Int) = 4 by omega]; exact Eq.trans hicrc ht.2.2.2.2.2.2.1.symm)
      (by omega) ht.2.2.2.2.2.2.2.2.2.2.2.1 ht.2.2.2.2.2.2.2.2.2.2.2.2 ht.2.2.2.2.2.2.2.2.2.1 ht.2.2.2.2.2.2.2.2.2.2.1
      (by rw [show (44 + 4 : Int) = 48 by omega]; exact Eq.trans ht.2.2.2.2.2.2.2.1 hfcrc.symm)
      ht.2.2.2.2.2.2.2.2.1 (by omega) (by omega) hnp56 (Or.inl (by omega)) (by decide)
  have hm2_rc : xz_checked_xz_meta_rc_typed m2 = 38 := by
    dsimp only [m2]
    rw [put_i64_rc_eq _ 9 _ (by rw [put_i64_len, put_i64_len, put_i64_len]; exact hms_len) (by omega),
        put_i64_rc_eq _ 6 _ (by rw [put_i64_len, put_i64_len]; exact hms_len) (by omega),
        put_i64_rc_eq _ 5 _ (by rw [put_i64_len]; exact hms_len) (by omega)]
    exact put_i64_rc_0 ms 38 hms_len
  have hm2_fend : xz_checked_get_i64_typed m2 6 = 56 := by
    unfold xz_checked_get_i64_typed; dsimp only [m2]
    rw [put_i64_len, put_i64_len, put_i64_len, put_i64_len]
    simp only [show ((decide ((6 : Int) ≥ 0)) && (decide ((6 : Int) < aI64VecLenTyped ms))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    rw [put_i64_ref_ne _ 9 6 _ (by omega) (by omega),
        put_i64_ref_same _ 6 56 (by omega) (by rw [put_i64_len, put_i64_len]; omega)]
  have hmlz2_rc : xz_checked_xz_meta_rc_typed mlz2 = 30 := by
    dsimp only [mlz2]; rw [put_i64_rc_eq _ 3 _ (by rw [put_i64_len]; exact hm2_len) (by omega)]; exact put_i64_rc_0 m2 30 hm2_len
  have hmlz2_3 : xz_checked_get_i64_typed (xz_checked_put_i64_typed (xz_checked_put_i64_typed m2 0 30) 3 2) 3 = 2 :=
    get_i64_put_same _ 3 2 (by omega) (by rw [put_i64_len]; omega)
  have hlk1 : xz_checked_verify_one_block_lockstep_typed witnessEncHi 12 38 36 40 4 1024 m2 = mlk := by
    unfold xz_checked_verify_one_block_lockstep_typed; dsimp only
    rw [hh.2.2.2.2.2.2.2.2.2.1]
    simp only [show ((2 + 1) * 4 : Int) = 12 by omega, show (12 + 12 : Int) = 24 by omega]
    rw [hlz_scan 36 m2 (by omega), hmlz2_rc]
    simp only [show ¬ ((30 : Int) < 0) by omega, show (30 - 24 : Int) = 6 by omega,
               hmlz2_3, hvn38_40, hvv38_40, hvn39_40, hvv39_40,
               show (12 + 6 + 4 : Int) = 22 by omega,
               show xz_checked_pad4_len_typed (12 + 6) = 2 by decide,
               show (30 + 2 + 4 : Int) = 36 by omega,
               decide_true, Bool.not_true, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
    rfl
  have hmlk_rc : xz_checked_xz_meta_rc_typed mlk = 36 := by
    dsimp only [mlk]; rw [put_i64_rc_eq _ 3 _ (by rw [put_i64_len]; exact hmlz2_len) (by omega)]; exact put_i64_rc_0 mlz2 36 hmlz2_len
  have hbloop : xz_checked_verify_blocks_lockstep_typed witnessEncHi (0 + 12) 38 36 (56 - 16) 1 (xz_checked_xz_check_size_typed 1) 1024 m2 (by omega) = m3 := by
    unfold xz_checked_verify_blocks_lockstep_typed
    simp only [show ¬ ((1 : Int) ≤ 0) by omega, show (0 + 12 : Int) = 12 by omega,
               show (56 - 16 : Int) = 40 by omega, show xz_checked_xz_check_size_typed 1 = 4 by decide,
               hlk1, hmlk_rc, show ¬ ((36 : Int) < 0) by omega, show (1 - 1 : Int) = 0 by omega, ↓reduceDIte]
    unfold xz_checked_verify_blocks_lockstep_typed
    simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]; rfl
  have hres : xz_checked_xz_validate_into_typed witnessEncHi 0 56 2 16 1024 65536 dirtyMeta =
      xz_checked_put_i64_typed (xz_checked_put_i64_typed m3 0 56) 3 2 := by
    unfold xz_checked_xz_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped dirtyMeta < 10) by omega,
               show xz_checked_check_bounds_typed (aU8VecLenTyped witnessEncHi) 0 56 = true by rw [hlen]; decide,
               show xz_checked_xz_flags_valid_p_typed 2 = true by decide,
               show ¬ ((16 : Int) < 0) by omega, show ¬ ((1024 : Int) < 0) by omega,
               show ¬ ((65536 : Int) < 0) by omega, show ¬ ((56 - 0 : Int) < 32) by omega,
               Bool.not_true, Bool.false_eq_true, decide_false, ↓reduceDIte]
    exact validate_stream_core_ok witnessEncHi dirtyMeta 0 56 2 16 1024 65536 1 36 1 2 38 56 56
      hct (by omega) m1 (by simp only [show xz_checked_xz_check_size_typed 1 = 4 by decide]; exact hm1_eq)
      hm1_rc (by omega) hm1_cnt (by omega) hm1_tot m2 hm2_eq hm2_rc (by omega)
      hm2_fend hnp56 m3 hbloop (by rw [put_i64_rc_0 mlk 0 hmlk_len]; omega)
  have hrc : xz_checked_xz_meta_rc_typed
      (xz_checked_xz_validate_into_typed witnessEncHi 0 56 2 16 1024 65536 dirtyMeta) = 56 := by
    rw [hres]
    rw [put_i64_rc_eq _ 3 _ (by rw [put_i64_len]; exact hm3_len) (by omega)]
    exact put_i64_rc_0 m3 56 hm3_len
  have hvalid : xz_checked_xz_valid_p_typed witnessEncHi 0 56 2 16 1024 65536 = true := by
    have hiff := xz_valid_iff_rc_pos_universal witnessEncHi dirtyMeta 0 56 2 16 1024 65536 hge10
    exact hiff.2.mpr (by rw [← hiff.1, hrc]; omega)
  have hms9 : xz_checked_get_i64_typed ms 9 = 0 := by
    unfold xz_checked_get_i64_typed; dsimp only [ms, m1, mb, mlz, mf]
    repeat rw [put_i64_len]
    simp only [show ((decide ((9 : Int) ≥ 0)) && (decide ((9 : Int) < aI64VecLenTyped m0))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    rw [put_i64_ref_ne _ 3 9 2 (by omega) (by omega), put_i64_ref_ne _ 0 9 40 (by omega) (by omega),
        put_i64_ref_ne _ 3 9 2 (by omega) (by omega), put_i64_ref_ne _ 2 9 1 (by omega) (by omega),
        put_i64_ref_ne _ 0 9 36 (by omega) (by omega), put_i64_ref_ne _ 0 9 36 (by omega) (by omega),
        put_i64_ref_ne _ 3 9 2 (by omega) (by omega), put_i64_ref_ne _ 0 9 30 (by omega) (by omega),
        put_i64_ref_same _ 9 0 (by omega) (by rw [put_i64_len, put_i64_len, put_i64_len]; omega)]
  have hms9_or : aFxOrInt (xz_checked_get_i64_typed ms 9) 0 = 0 := by rw [hms9]; decide
  have hslot : ∀ j : Int, 1 ≤ j → j < 10 →
      aI64VecRefTyped (xz_checked_put_i64_typed (xz_checked_put_i64_typed m3 0 56) 3 2) j =
        if j = 3 then 2 else if j = 9 then 0 else if j = 6 then 56 else if j = 5 then 36
        else if j = 2 then 1 else if j = 8 then 0 else if j = 4 then 4096
        else if j = 1 then 1 else 4 := by
    intro j hj1 hj9
    by_cases h3 : j = 3
    · subst h3; rw [put_i64_ref_same _ 3 2 (by omega) (by rw [put_i64_len]; omega)]; rfl
    · rw [put_i64_ref_ne _ 3 j 2 (by omega) h3, put_i64_ref_ne m3 0 j 56 (by omega) (by omega)]
      dsimp only [m3, mlk, mlz2]
      rw [put_i64_ref_ne _ 0 j 0 (by omega) (by omega), put_i64_ref_ne _ 3 j 40 (by omega) h3,
          put_i64_ref_ne _ 0 j 36 (by omega) (by omega), put_i64_ref_ne _ 3 j 2 (by omega) h3,
          put_i64_ref_ne _ 0 j 30 (by omega) (by omega)]
      dsimp only [m2]; rw [hms9_or]
      by_cases h9 : j = 9
      · subst h9; rw [put_i64_ref_same _ 9 0 (by omega) (by rw [put_i64_len, put_i64_len, put_i64_len]; omega)]; rfl
      · rw [put_i64_ref_ne _ 9 j 0 (by omega) h9]
        by_cases h6 : j = 6
        · subst h6; rw [put_i64_ref_same _ 6 56 (by omega) (by rw [put_i64_len, put_i64_len]; omega)]; rfl
        · rw [put_i64_ref_ne _ 6 j 56 (by omega) h6]
          by_cases h5 : j = 5
          · subst h5; rw [put_i64_ref_same _ 5 36 (by omega) (by rw [put_i64_len]; omega)]; rfl
          · rw [put_i64_ref_ne _ 5 j 36 (by omega) h5, put_i64_ref_ne ms 0 j 38 (by omega) (by omega)]
            dsimp only [ms, m1]
            rw [put_i64_ref_ne _ 3 j 2 (by omega) h3, put_i64_ref_ne _ 0 j 40 (by omega) (by omega),
                put_i64_ref_ne _ 3 j 2 (by omega) h3]
            by_cases h2 : j = 2
            · subst h2; rw [put_i64_ref_same _ 2 1 (by omega) (by rw [put_i64_len]; omega)]; rfl
            · rw [put_i64_ref_ne _ 2 j 1 (by omega) h2, put_i64_ref_ne mb 0 j 36 (by omega) (by omega)]
              dsimp only [mb, mlz, mf]
              rw [put_i64_ref_ne _ 0 j 36 (by omega) (by omega), put_i64_ref_ne _ 3 j 2 (by omega) h3,
                  put_i64_ref_ne _ 0 j 30 (by omega) (by omega), put_i64_ref_ne _ 9 j 0 (by omega) h9]
              by_cases h8 : j = 8
              · subst h8; rw [put_i64_ref_same _ 8 0 (by omega) (by rw [put_i64_len, put_i64_len]; omega)]; rfl
              · rw [put_i64_ref_ne _ 8 j 0 (by omega) h8]
                by_cases h4 : j = 4
                · subst h4; rw [put_i64_ref_same _ 4 4096 (by omega) (by rw [put_i64_len]; omega)]; rfl
                · rw [put_i64_ref_ne _ 4 j 4096 (by omega) h4, put_i64_ref_ne m0 0 j 17 (by omega) (by omega)]
                  dsimp only [m0]
                  rw [meta_write_ref dirtyMeta hge10 0 1 0 0 0 0 0 4 0 0 j (by omega) hj9]
                  have hrem : j = 1 ∨ j = 7 := by omega
                  rcases hrem with rfl | rfl <;> rfl
  refine ⟨hsz, hchk, hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hvalid⟩
  all_goals
    rw [hres, hslot _ (by omega) (by omega)]; rfl

end XzCheckedProof

#print axioms XzCheckedProof.xz_flags_and_bounds_exact_universal
#print axioms XzCheckedProof.xz_meta_undersized_and_reuse_hygiene_universal
#print axioms XzCheckedProof.xz_validate_bad_args_truncation_and_header_magic_universal
#print axioms XzCheckedProof.xz_stream_header_flags_crc_and_require_check_universal
#print axioms XzCheckedProof.xz_validate_header_into_exact_universal
#print axioms XzCheckedProof.xz_footer_magic_padding_and_trailing_policy_universal
#print axioms XzCheckedProof.xz_footer_flags_crc_and_backward_size_bounds_universal
#print axioms XzCheckedProof.xz_vli_bounds_overflow_and_nonminimal_universal
#print axioms XzCheckedProof.xz_index_padding_length_and_crc32_universal
#print axioms XzCheckedProof.xz_index_records_bomb_caps_and_overflow_safety_universal
#print axioms XzCheckedProof.xz_block_header_size_flags_crc32_and_pad_universal
#print axioms XzCheckedProof.xz_dict_size_exact_and_bounds_universal
#print axioms XzCheckedProof.xz_filter_chain_lzma2_dict_bomb_and_forbid_bcj_universal
#print axioms XzCheckedProof.xz_block_index_desync_and_block_pad_universal
#print axioms XzCheckedProof.xz_crc32_step_and_range_universal
#print axioms XzCheckedProof.xz_validate_into_error_hygiene_universal
#print axioms XzCheckedProof.xz_valid_iff_rc_pos_universal
#print axioms XzCheckedProof.xz_encode_raw_size_and_check_universal
#print axioms XzCheckedProof.xz_encode_raw_into_error_leaves_dst_untouched_universal
#print axioms XzCheckedProof.witness_crc32_123456789_vector
#print axioms XzCheckedProof.witness_minimal_empty_32b_stream
#print axioms XzCheckedProof.witness_stream_with_4b_zero_padding
#print axioms XzCheckedProof.witness_encode_raw_roundtrip
