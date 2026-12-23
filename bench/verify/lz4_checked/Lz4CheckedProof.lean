-- @alien-proof: extracted
/-
  Lz4CheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero custom axioms,
  pure typed extraction) formal proofs for `lib/lz4_checked.aln` (Official LZ4 Frame
  v1.6.4 + Skippable Frames + xxHash32 Header/Block/Content Checksum + Exact Compressed
  LZ4 Block Sequence Bounds Anti-CVE Validator and Canonical Uncompressed Frame Encoder),
  extracted mechanically into `Lz4CheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import Lz4CheckedExtracted

namespace Lz4CheckedProof
open AlienPrelude Lz4CheckedExtracted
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
    aI64VecLenTyped (lz4_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold lz4_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (lz4_checked_put_i64_typed mt i v) i = v := by
  unfold lz4_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (lz4_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold lz4_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem clear_short_meta_len (mt : List Int) (i n rem : Int) (hrem : rem ≥ 0) :
    aI64VecLenTyped (lz4_checked_clear_short_meta_typed mt i n rem hrem) = aI64VecLenTyped mt := by
  fun_induction lz4_checked_clear_short_meta_typed mt i n rem hrem
  · rfl
  · rfl
  · rename_i ih
    rw [ih, put_i64_len]

private theorem clear_short_meta_ref_lt (mt : List Int) (i n rem : Int) (hrem : rem ≥ 0) (j : Int)
    (hj0 : 0 ≤ j) (hjlt : j < i) :
    aI64VecRefTyped (lz4_checked_clear_short_meta_typed mt i n rem hrem) j =
      aI64VecRefTyped mt j := by
  fun_induction lz4_checked_clear_short_meta_typed mt i n rem hrem
  · rfl
  · rfl
  · rename_i ih
    rw [ih (by omega), put_i64_ref_ne _ _ _ _ hj0 (by omega)]

private theorem clear_short_meta_ref_range (mt : List Int) (i n rem : Int) (hrem : rem ≥ 0) (j : Int)
    (hi0 : 0 ≤ i) (hle : n ≤ aI64VecLenTyped mt) (hrem_ge : n - i ≤ rem)
    (hj0 : i ≤ j) (hj1 : j < n) :
    aI64VecRefTyped (lz4_checked_clear_short_meta_typed mt i n rem hrem) j = -1 := by
  fun_induction lz4_checked_clear_short_meta_typed mt i n rem hrem generalizing j
  · omega
  · omega
  · rename_i mt1 i1 rem1 hrem1 hlt hpos ih
    by_cases hjeq : j = i1
    · rw [hjeq]
      rw [clear_short_meta_ref_lt _ (i1 + 1) n (rem1 - 1) (by omega) i1 (by omega) (by omega)]
      exact put_i64_ref_same mt1 i1 (-1) hi0 (by omega)
    · have hlen1 : aI64VecLenTyped (lz4_checked_put_i64_typed mt1 i1 (-1)) = aI64VecLenTyped mt1 :=
        put_i64_len mt1 i1 (-1)
      exact ih j (by omega) (by omega) (by omega) (by omega) hj1

private theorem i64Len_nonneg (mt : List Int) : 0 ≤ aI64VecLenTyped mt := by
  unfold aI64VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (lz4_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  have hnn := i64Len_nonneg mt
  unfold lz4_checked_meta_write_typed; dsimp only; split
  · exact clear_short_meta_len mt 0 (aI64VecLenTyped mt) (aI64VecLenTyped mt) (by omega)
  · repeat rw [put_i64_len]

private theorem meta_write_short_ref (mt : List Int) (hlt : aI64VecLenTyped mt < 10)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 j : Int) (hj0 : 0 ≤ j) (hj1 : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (lz4_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j = -1 := by
  have hnn := i64Len_nonneg mt
  unfold lz4_checked_meta_write_typed; dsimp only
  simp only [hlt, ↓reduceDIte]
  exact clear_short_meta_ref_range mt 0 (aI64VecLenTyped mt) (aI64VecLenTyped mt) (by omega) j
    (by omega) (by omega) (by omega) hj0 hj1

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (lz4_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold lz4_checked_meta_write_typed; dsimp only
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_write_rc (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    lz4_checked_lz4_meta_rc_typed
      (lz4_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 := by
  have hlen := meta_write_len mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9
  unfold lz4_checked_lz4_meta_rc_typed lz4_checked_get_i64_typed
  rw [hlen]
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
  exact meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)

private theorem meta_fail_rc_typed (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    lz4_checked_lz4_meta_rc_typed (lz4_checked_meta_fail_typed mt e) = e := by
  unfold lz4_checked_meta_fail_typed
  exact meta_write_rc mt hm _ _ _ _ _ _ _ _ _ _

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem put_u8_len (xs : List Int) (i v : Int) :
    aU8VecLenTyped (lz4_checked_put_u8_typed xs i v) = aU8VecLenTyped xs := by
  unfold lz4_checked_put_u8_typed; split
  · exact u8Len_set xs i v
  · rfl

private theorem put_le32_len (xs : List Int) (p v : Int) :
    aU8VecLenTyped (lz4_checked_put_le32_typed xs p v) = aU8VecLenTyped xs := by
  unfold lz4_checked_put_le32_typed; repeat rw [put_u8_len]

private theorem copy_u8_loop_len (dst : List Int) (doff : Int) (src : List Int) (soff i n rem : Int)
    (hrem : rem ≥ 0) :
    aU8VecLenTyped (lz4_checked_copy_u8_loop_typed dst doff src soff i n rem hrem) =
      aU8VecLenTyped dst := by
  fun_induction lz4_checked_copy_u8_loop_typed dst doff src soff i n rem hrem
  · rfl
  · rfl
  · rename_i ih; rw [ih, put_u8_len]

private theorem write_uncomp_blocks_len (dst : List Int) (dp : Int) (src : List Int)
    (soff left rem : Int) (hrem : rem ≥ 0) :
    aU8VecLenTyped (lz4_checked_write_uncomp_blocks_typed dst dp src soff left rem hrem) =
      aU8VecLenTyped dst := by
  fun_induction lz4_checked_write_uncomp_blocks_typed dst dp src soff left rem hrem
  · rfl
  · rfl
  · rename_i ih; rw [ih, copy_u8_loop_len, put_le32_len]

private theorem get_u8_bounds (buf : List Int) (i : Int) :
    0 ≤ lz4_checked_get_u8_typed buf i ∧ lz4_checked_get_u8_typed buf i ≤ 255 := by
  unfold lz4_checked_get_u8_typed
  split
  · unfold aU8VecRefTyped aU8Wrap; dsimp only; split <;> (try split) <;> omega
  · omega

private theorem get_le16_bounds (buf : List Int) (p : Int) :
    0 ≤ lz4_checked_get_le16_typed buf p ∧ lz4_checked_get_le16_typed buf p ≤ 65535 := by
  unfold lz4_checked_get_le16_typed
  have h0 := get_u8_bounds buf p
  have h1 := get_u8_bounds buf (p + 1)
  omega

private theorem get_le32_bounds (buf : List Int) (p : Int) :
    0 ≤ lz4_checked_get_le32_typed buf p ∧ lz4_checked_get_le32_typed buf p ≤ 4294967295 := by
  unfold lz4_checked_get_le32_typed
  have h0 := get_u8_bounds buf p
  have h1 := get_u8_bounds buf (p + 1)
  have h2 := get_u8_bounds buf (p + 2)
  have h3 := get_u8_bounds buf (p + 3)
  omega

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

private theorem aFxAndInt_u32_bounds (v : Int) :
    0 ≤ aFxAndInt v 4294967295 ∧ aFxAndInt v 4294967295 ≤ 4294967295 := by
  unfold aFxAndInt aFxWrap aFxModVal aFxHalf
  have h1 : (Int.emod 4294967295 2305843009213693952).toNat = 4294967295 := by decide
  have hle : (Int.emod v 2305843009213693952).toNat &&& (Int.emod 4294967295 2305843009213693952).toNat ≤ 4294967295 := by
    rw [h1]; exact Nat.and_le_right
  rw [Int.ofNat_eq_natCast]
  have hm : Int.emod (((Int.emod v 2305843009213693952).toNat &&& (Int.emod 4294967295 2305843009213693952).toNat : Nat) : Int)
      2305843009213693952 =
      (((Int.emod v 2305843009213693952).toNat &&& (Int.emod 4294967295 2305843009213693952).toNat : Nat) : Int) :=
    Int.emod_eq_of_lt (by omega) (by omega)
  dsimp only; rw [hm]; split <;> omega

private theorem add32_bounds (a b : Int) :
    0 ≤ lz4_checked_add32_typed a b ∧ lz4_checked_add32_typed a b ≤ 4294967295 :=
  aFxAndInt_u32_bounds _

private theorem mul32_bounds (a b : Int) :
    0 ≤ lz4_checked_mul32_typed a b ∧ lz4_checked_mul32_typed a b ≤ 4294967295 := by
  unfold lz4_checked_mul32_typed; dsimp only; exact aFxAndInt_u32_bounds _

private theorem rotl32_bounds (x r : Int) :
    0 ≤ lz4_checked_rotl32_typed x r ∧ lz4_checked_rotl32_typed x r ≤ 4294967295 := by
  unfold lz4_checked_rotl32_typed; dsimp only
  repeat (first | exact aFxAndInt_u32_bounds _ | split)

private theorem aFxShrInt_u32_16_bounds (v : Int) (hv0 : 0 ≤ v) (hv1 : v ≤ 4294967295) :
    0 ≤ aFxShrInt v 16 ∧ aFxShrInt v 16 ≤ 4294967295 := by
  unfold aFxShrInt aFxWrap aFxModVal aFxHalf
  have hs : (Int.emod (if Int.emod 16 2305843009213693952 ≥ 1152921504606846976 then
              Int.emod 16 2305843009213693952 - 2305843009213693952 else
              Int.emod 16 2305843009213693952) 64).toNat = 16 := by decide
  have hv_mod : Int.emod v 2305843009213693952 = v :=
    Int.emod_eq_of_lt hv0 (by omega)
  have hv_wrap : (if Int.emod v 2305843009213693952 ≥ 1152921504606846976 then
                   Int.emod v 2305843009213693952 - 2305843009213693952 else
                   Int.emod v 2305843009213693952) = v := by
    rw [hv_mod]; simp only [show ¬ (v ≥ 1152921504606846976) by omega, ↓reduceIte]
  dsimp only
  rw [hs, hv_wrap]
  have hpow : ((2 : Int) ^ (16 : Nat)) = 65536 := by decide
  rw [hpow, Int.fdiv_eq_ediv_of_nonneg v (by omega)]
  have hq0 : 0 ≤ v / 65536 := by omega
  have hq1 : v / 65536 ≤ 65535 := by omega
  have hq_mod : Int.emod (v / 65536) 2305843009213693952 = v / 65536 :=
    Int.emod_eq_of_lt hq0 (by omega)
  rw [hq_mod]; split <;> omega

private theorem aFxXorInt_u32_bounds (a b : Int)
    (ha0 : 0 ≤ a) (ha1 : a ≤ 4294967295) (hb0 : 0 ≤ b) (hb1 : b ≤ 4294967295) :
    0 ≤ aFxXorInt a b ∧ aFxXorInt a b ≤ 4294967295 := by
  unfold aFxXorInt aFxWrap aFxModVal aFxHalf
  have ham : Int.emod a 2305843009213693952 = a := Int.emod_eq_of_lt ha0 (by omega)
  have hbm : Int.emod b 2305843009213693952 = b := Int.emod_eq_of_lt hb0 (by omega)
  dsimp only
  rw [ham, hbm]
  have hlt : a.toNat ^^^ b.toNat < 2 ^ 32 :=
    Nat.xor_lt_two_pow (n := 32) (by omega) (by omega)
  have hpow : (2 : Nat) ^ 32 = 4294967296 := by decide
  rw [hpow] at hlt
  rw [Int.ofNat_eq_natCast]
  have hxm : Int.emod ((a.toNat ^^^ b.toNat : Nat) : Int) 2305843009213693952 =
      ((a.toNat ^^^ b.toNat : Nat) : Int) :=
    Int.emod_eq_of_lt (by omega) (by omega)
  rw [hxm]; split <;> omega

private theorem xxh_avalanche_bounds (h : Int) :
    0 ≤ lz4_checked_xxh_avalanche_typed h ∧ lz4_checked_xxh_avalanche_typed h ≤ 4294967295 := by
  unfold lz4_checked_xxh_avalanche_typed; dsimp only
  have hh2 := mul32_bounds (aFxXorInt (lz4_checked_mul32_typed (aFxXorInt (aFxAndInt h 4294967295) (aFxShrInt (aFxAndInt h 4294967295) 15)) 2246822519)
    (aFxShrInt (lz4_checked_mul32_typed (aFxXorInt (aFxAndInt h 4294967295) (aFxShrInt (aFxAndInt h 4294967295) 15)) 2246822519) 13)) 3266489917
  have hshr := aFxShrInt_u32_16_bounds _ hh2.1 hh2.2
  exact aFxXorInt_u32_bounds _ _ hh2.1 hh2.2 hshr.1 hshr.2

private theorem xxh_tail_loop_bounds (buf : List Int) (i end_ h rem : Int) (hrem : rem ≥ 0) :
    0 ≤ lz4_checked_xxh_tail_loop_typed buf i end_ h rem hrem ∧
    lz4_checked_xxh_tail_loop_typed buf i end_ h rem hrem ≤ 4294967295 := by
  fun_induction lz4_checked_xxh_tail_loop_typed buf i end_ h rem hrem
  · exact xxh_avalanche_bounds _
  · exact xxh_avalanche_bounds _
  · assumption
  · assumption

private theorem xxh_stripes_finish_bounds (buf : List Int) (i end_ clen v1 v2 v3 v4 : Int) :
    0 ≤ lz4_checked_xxh_stripes_finish_typed buf i end_ clen v1 v2 v3 v4 ∧
    lz4_checked_xxh_stripes_finish_typed buf i end_ clen v1 v2 v3 v4 ≤ 4294967295 := by
  unfold lz4_checked_xxh_stripes_finish_typed; dsimp only; split
  · exact xxh_avalanche_bounds _
  · exact xxh_tail_loop_bounds _ _ _ _ _ (by omega)

private theorem xxh_stripes_loop_bounds (buf : List Int) (i end_ clen v1 v2 v3 v4 rem : Int)
    (hrem : rem ≥ 0) :
    0 ≤ lz4_checked_xxh_stripes_loop_typed buf i end_ clen v1 v2 v3 v4 rem hrem ∧
    lz4_checked_xxh_stripes_loop_typed buf i end_ clen v1 v2 v3 v4 rem hrem ≤ 4294967295 := by
  fun_induction lz4_checked_xxh_stripes_loop_typed buf i end_ clen v1 v2 v3 v4 rem hrem
  · exact xxh_stripes_finish_bounds _ _ _ _ _ _ _ _
  · exact xxh_stripes_finish_bounds _ _ _ _ _ _ _ _
  · assumption

private theorem xxh_uncomp_finish_bounds (total_len v1 v2 v3 v4 w0 w1 w2 w3 blen : Int) :
    0 ≤ lz4_checked_xxh_uncomp_finish_typed total_len v1 v2 v3 v4 w0 w1 w2 w3 blen ∧
    lz4_checked_xxh_uncomp_finish_typed total_len v1 v2 v3 v4 w0 w1 w2 w3 blen ≤ 4294967295 := by
  unfold lz4_checked_xxh_uncomp_finish_typed lz4_checked_xxh_tail_words_typed
    lz4_checked_xxh_tail_rem_typed
  dsimp only
  exact xxh_avalanche_bounds _

private theorem xxh_uncomp_chain_bounds (buf : List Int) (cur blk_p blk_end end_ : Int)
    (has_bck : Bool) (total_len v1 v2 v3 v4 w0 w1 w2 w3 blen rem : Int) (hrem : rem ≥ 0) :
    0 ≤ lz4_checked_xxh_uncomp_chain_typed buf cur blk_p blk_end end_ has_bck total_len
          v1 v2 v3 v4 w0 w1 w2 w3 blen rem hrem ∧
    lz4_checked_xxh_uncomp_chain_typed buf cur blk_p blk_end end_ has_bck total_len
          v1 v2 v3 v4 w0 w1 w2 w3 blen rem hrem ≤ 4294967295 := by
  fun_induction lz4_checked_xxh_uncomp_chain_typed buf cur blk_p blk_end end_ has_bck total_len
      v1 v2 v3 v4 w0 w1 w2 w3 blen rem hrem
  · exact xxh_uncomp_finish_bounds _ _ _ _ _ _ _ _ _ _
  · exact xxh_uncomp_finish_bounds _ _ _ _ _ _ _ _ _ _
  · exact xxh_uncomp_finish_bounds _ _ _ _ _ _ _ _ _ _
  · exact xxh_uncomp_finish_bounds _ _ _ _ _ _ _ _ _ _
  · assumption
  · assumption
  · assumption
  · assumption

/-! ## Section 2: Universal Structural, Checksum & Anti-CVE Theorems (Theorems 1..19) -/

/-- Universal Theorem 1: exact specification of `lz4-flags-valid?` (`0 <= flags <= 7`),
    `flag-set?` for bits `{1, 2, 4}`, overflow-free `check-bounds`/`check-span`,
    and total byte/LE16/LE32 load bounds. -/
theorem lz4_flags_and_bounds_exact_universal (buf : List Int) (flags bit n pos end_ k i p : Int) :
    (lz4_checked_lz4_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 7) ∧
    (lz4_checked_flag_set_p_typed flags 1 = true ↔ Int.fmod flags 2 = 1) ∧
    (lz4_checked_flag_set_p_typed flags 2 = true ↔ Int.fmod (Int.fdiv flags 2) 2 = 1) ∧
    (lz4_checked_flag_set_p_typed flags 4 = true ↔ Int.fmod (Int.fdiv flags 4) 2 = 1) ∧
    (bit ≠ 1 → bit ≠ 2 → bit ≠ 4 → lz4_checked_flag_set_p_typed flags bit = false) ∧
    (lz4_checked_check_bounds_typed n pos end_ = true ↔ 0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ n) ∧
    (lz4_checked_check_span_typed n pos k = true ↔ 0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ k ∧ k ≤ n - pos) ∧
    (0 ≤ lz4_checked_get_u8_typed buf i ∧ lz4_checked_get_u8_typed buf i ≤ 255) ∧
    (0 ≤ lz4_checked_get_le16_typed buf p ∧ lz4_checked_get_le16_typed buf p ≤ 65535) ∧
    (0 ≤ lz4_checked_get_le32_typed buf p ∧ lz4_checked_get_le32_typed buf p ≤ 4294967295) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, get_u8_bounds buf i, get_le16_bounds buf p, get_le32_bounds buf p⟩
  · simp only [lz4_checked_lz4_flags_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq]
  · unfold lz4_checked_flag_set_p_typed; simp
  · unfold lz4_checked_flag_set_p_typed; simp
  · unfold lz4_checked_flag_set_p_typed; simp
  · intro h1 h2 h4
    unfold lz4_checked_flag_set_p_typed
    simp only [h1, h2, h4, ↓reduceDIte]
  · unfold lz4_checked_check_bounds_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega
  · unfold lz4_checked_check_span_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega

/-- Universal Theorem 2: `lz4-meta-new` length 10, `lz4-meta-rc` threshold 10, undersized
    `0..9`-slot `clear-short-meta` clearing every available slot `0..len(meta)-1` to `-1`,
    and 10-slot stale-reuse clearing on error (`meta-fail` sets `meta[0] = err` and clears
    all slots `1..9` to `-1`; `meta-write` overwrites all 10 slots independently of stale contents). -/
theorem lz4_meta_undersized_and_reuse_hygiene_universal
    (mt : List Int) (err s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped lz4_checked_lz4_meta_new_typed = 10 ∧
    lz4_checked_lz4_meta_rc_typed lz4_checked_lz4_meta_new_typed = -1 ∧
    (aI64VecLenTyped mt < 10 →
      lz4_checked_lz4_meta_rc_typed mt = -1 ∧
      aI64VecLenTyped (lz4_checked_meta_fail_typed mt err) = aI64VecLenTyped mt ∧
      lz4_checked_lz4_meta_rc_typed (lz4_checked_meta_fail_typed mt err) = -1 ∧
      (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped mt →
        aI64VecRefTyped (lz4_checked_meta_fail_typed mt err) j = -1) ∧
      (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped mt →
        aI64VecRefTyped (lz4_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j = -1)) ∧
    (∀ (buf : List Int) (pos end_ flags max_out max_blks : Int),
      aI64VecLenTyped mt < 10 →
      lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt =
        lz4_checked_meta_fail_typed mt (-1)) ∧
    aI64VecLenTyped (lz4_checked_meta_fail_typed mt err) = aI64VecLenTyped mt ∧
    (10 ≤ aI64VecLenTyped mt →
      lz4_checked_lz4_meta_rc_typed (lz4_checked_meta_fail_typed mt err) = err ∧
      aI64VecRefTyped (lz4_checked_meta_fail_typed mt err) 0 = err ∧
      (∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped (lz4_checked_meta_fail_typed mt err) j = -1) ∧
      (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 → ∀ j : Int, 0 ≤ j → j < 10 →
        aI64VecRefTyped (lz4_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j =
        aI64VecRefTyped (lz4_checked_meta_write_typed mt2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j)) := by
  have hflen : aI64VecLenTyped (lz4_checked_meta_fail_typed mt err) = aI64VecLenTyped mt := by
    unfold lz4_checked_meta_fail_typed; exact meta_write_len mt _ _ _ _ _ _ _ _ _ _
  refine ⟨by decide, by decide, ?_, ?_, hflen, ?_⟩
  · intro hlt
    refine ⟨?_, hflen, ?_, fun j hj0 hj1 => meta_write_short_ref mt hlt _ _ _ _ _ _ _ _ _ _ j hj0 hj1,
            fun j hj0 hj1 => meta_write_short_ref mt hlt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 j hj0 hj1⟩
    · unfold lz4_checked_lz4_meta_rc_typed; simp only [hlt, ↓reduceDIte]
    · unfold lz4_checked_lz4_meta_rc_typed; rw [hflen]; simp only [hlt, ↓reduceDIte]
  · intro buf pos end_ flags max_out max_blks hlt
    unfold lz4_checked_lz4_validate_frame_into_typed; simp only [hlt, ↓reduceDIte]
  · intro hge
    have href : ∀ j : Int, 0 ≤ j → j < 10 →
        aI64VecRefTyped (lz4_checked_meta_fail_typed mt err) j = if j = 0 then err else -1 := by
      intro j hj0 hj1
      unfold lz4_checked_meta_fail_typed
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

/-- Universal Theorem 3: invalid args/bounds/flags/caps fail closed with `-1`; missing/unknown
    magic or `< 4 B` / `< 7 B` standard-frame header truncation fails closed with `-2`;
    standard magic `0x184D2204` (`407708164`) and skippable magic `0x184D2A50..0x184D2A5F`
    dispatch cleanly to `validate-std-frame` and `validate-skip-frame`. -/
theorem lz4_validate_bad_args_and_magic_universal
    (buf mt : List Int) (pos end_ flags max_out max_blks : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    ((pos < 0 ∨ end_ < pos ∨ end_ > aU8VecLenTyped buf ∨ flags < 0 ∨ flags > 7 ∨
      max_out < 0 ∨ max_blks < 0) →
      lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt =
        lz4_checked_meta_fail_typed mt (-1)) ∧
    (0 ≤ pos → pos ≤ end_ → end_ ≤ aU8VecLenTyped buf → 0 ≤ flags → flags ≤ 7 →
     0 ≤ max_out → 0 ≤ max_blks →
     (end_ - pos < 4 ∨
      (lz4_checked_get_le32_typed buf pos ≠ 407708164 ∧
       aFxAndInt (lz4_checked_get_le32_typed buf pos) 4294967280 ≠ 407710288) ∨
      (lz4_checked_get_le32_typed buf pos = 407708164 ∧ end_ - pos < 7)) →
      lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt =
        lz4_checked_meta_fail_typed mt (-2)) ∧
    (0 ≤ pos → pos ≤ end_ → end_ ≤ aU8VecLenTyped buf → 0 ≤ flags → flags ≤ 7 →
     0 ≤ max_out → 0 ≤ max_blks → end_ - pos ≥ 4 →
     lz4_checked_get_le32_typed buf pos = 407708164 →
      lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt =
        lz4_checked_validate_std_frame_typed buf pos end_ flags max_out max_blks mt) ∧
    (0 ≤ pos → pos ≤ end_ → end_ ≤ aU8VecLenTyped buf → 0 ≤ flags → flags ≤ 7 →
     0 ≤ max_out → 0 ≤ max_blks → end_ - pos ≥ 4 →
     lz4_checked_get_le32_typed buf pos ≠ 407708164 →
     aFxAndInt (lz4_checked_get_le32_typed buf pos) 4294967280 = 407710288 →
      lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt =
        lz4_checked_validate_skip_frame_typed buf pos end_ flags mt) := by
  have hlen_nn : 0 ≤ aU8VecLenTyped buf := by
    unfold aU8VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold lz4_checked_lz4_validate_frame_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
    have hcond : (if _h : (!lz4_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
      else if _h : (!lz4_checked_lz4_flags_valid_p_typed flags) = true then true
      else if _h : max_out < 0 then true
      else decide (max_blks < 0)) = true := by
      unfold lz4_checked_check_bounds_typed lz4_checked_lz4_flags_valid_p_typed
      by_cases hb : pos < 0 ∨ end_ < pos ∨ end_ > aU8VecLenTyped buf
      · have hcb : ((((decide (aU8VecLenTyped buf ≥ 0)) && (decide (pos ≥ 0))) &&
                     (decide (pos ≤ end_))) && (decide (end_ ≤ aU8VecLenTyped buf))) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hcb, Bool.not_false, ↓reduceDIte]
      · by_cases hf : flags < 0 ∨ flags > 7
        · have hfl : ((decide (flags ≥ 0)) && (decide (flags ≤ 7))) = false := by
            simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
          simp only [hfl, Bool.not_false, ↓reduceDIte]; split <;> rfl
        · repeat (first | (split; rfl) | (split; omega) | (simp only [decide_eq_true_eq]; omega))
    simp only [hcond, ↓reduceDIte]
  · intro hp hpe he hf0 hf1 hmo hmb hbad
    unfold lz4_checked_lz4_validate_frame_into_typed
    have hcb : lz4_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
      unfold lz4_checked_check_bounds_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfl : lz4_checked_lz4_flags_valid_p_typed flags = true := by
      unfold lz4_checked_lz4_flags_valid_p_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfl, Bool.not_true,
               Bool.false_eq_true, show ¬ (max_out < 0) by omega,
               show ¬ (max_blks < 0) by omega, decide_false, ↓reduceDIte]
    rcases hbad with hlt4 | ⟨hne1, hne2⟩ | ⟨heq1, hlt7⟩
    · simp only [hlt4, ↓reduceDIte]
    · by_cases h4 : end_ - pos < 4
      · simp only [h4, ↓reduceDIte]
      · simp only [h4, hne1, hne2, ↓reduceDIte]
    · by_cases h4 : end_ - pos < 4
      · simp only [h4, ↓reduceDIte]
      · simp only [h4, heq1, ↓reduceDIte]
        unfold lz4_checked_validate_std_frame_typed
        simp only [hlt7, ↓reduceDIte]
  · intro hp hpe he hf0 hf1 hmo hmb hge4 hmag
    unfold lz4_checked_lz4_validate_frame_into_typed
    have hcb : lz4_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
      unfold lz4_checked_check_bounds_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfl : lz4_checked_lz4_flags_valid_p_typed flags = true := by
      unfold lz4_checked_lz4_flags_valid_p_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfl, Bool.not_true,
               Bool.false_eq_true, show ¬ (max_out < 0) by omega,
               show ¬ (max_blks < 0) by omega, decide_false,
               show ¬ (end_ - pos < 4) by omega, hmag, ↓reduceDIte]
  · intro hp hpe he hf0 hf1 hmo hmb hge4 hne hskip
    unfold lz4_checked_lz4_validate_frame_into_typed
    have hcb : lz4_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
      unfold lz4_checked_check_bounds_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfl : lz4_checked_lz4_flags_valid_p_typed flags = true := by
      unfold lz4_checked_lz4_flags_valid_p_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfl, Bool.not_true,
               Bool.false_eq_true, show ¬ (max_out < 0) by omega,
               show ¬ (max_blks < 0) by omega, decide_false,
               show ¬ (end_ - pos < 4) by omega, hne, hskip, ↓reduceDIte]

/-- Universal Theorem 4: exact `BD` (`bd-max-bytes`) specification and `-3` rejection on invalid
    `FLG` (version `!= 1` or reserved bit 1) or invalid `BD` (reserved bits or `block_max_id`
    outside `{4, 5, 6, 7}`). -/
theorem lz4_flg_bd_header_rules_universal
    (buf mt : List Int) (pos end_ flags max_out max_blks bd : Int) :
    (aFxAndInt bd 143 ≠ 0 → lz4_checked_bd_max_bytes_typed bd = 0) ∧
    (aFxAndInt bd 143 = 0 →
      let bid := aFxAndInt (aFxShrInt bd 4) 7
      (bid = 4 → lz4_checked_bd_max_bytes_typed bd = 65536) ∧
      (bid = 5 → lz4_checked_bd_max_bytes_typed bd = 262144) ∧
      (bid = 6 → lz4_checked_bd_max_bytes_typed bd = 1048576) ∧
      (bid = 7 → lz4_checked_bd_max_bytes_typed bd = 4194304) ∧
      (bid ≠ 4 → bid ≠ 5 → bid ≠ 6 → bid ≠ 7 → lz4_checked_bd_max_bytes_typed bd = 0)) ∧
    (end_ - pos ≥ 7 →
     (aFxAndInt (lz4_checked_get_u8_typed buf (pos + 4)) 194 ≠ 64 ∨
      lz4_checked_bd_max_bytes_typed (lz4_checked_get_u8_typed buf (pos + 5)) = 0) →
      lz4_checked_validate_std_frame_typed buf pos end_ flags max_out max_blks mt =
        lz4_checked_meta_fail_typed mt (-3)) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hres
    unfold lz4_checked_bd_max_bytes_typed
    simp only [hres, decide_false, Bool.not_false, ↓reduceDIte]
  · intro hres
    dsimp only
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · intro h4; unfold lz4_checked_bd_max_bytes_typed
      simp only [hres, decide_true, Bool.not_true, Bool.false_eq_true, h4, ↓reduceDIte]
    · intro h5; unfold lz4_checked_bd_max_bytes_typed
      simp only [hres, decide_true, Bool.not_true, Bool.false_eq_true, h5,
                 show ¬ ((5 : Int) = 4) by omega, ↓reduceDIte]
    · intro h6; unfold lz4_checked_bd_max_bytes_typed
      simp only [hres, decide_true, Bool.not_true, Bool.false_eq_true, h6,
                 show ¬ ((6 : Int) = 4) by omega, show ¬ ((6 : Int) = 5) by omega, ↓reduceDIte]
    · intro h7; unfold lz4_checked_bd_max_bytes_typed
      simp only [hres, decide_true, Bool.not_true, Bool.false_eq_true, h7,
                 show ¬ ((7 : Int) = 4) by omega, show ¬ ((7 : Int) = 5) by omega,
                 show ¬ ((7 : Int) = 6) by omega, ↓reduceDIte]
    · intro h4 h5 h6 h7; unfold lz4_checked_bd_max_bytes_typed
      simp only [hres, decide_true, Bool.not_true, Bool.false_eq_true, h4, h5, h6, h7, ↓reduceDIte]
  · intro hge7 hbad
    unfold lz4_checked_validate_std_frame_typed
    have hc : ((!(decide (aFxAndInt (lz4_checked_get_u8_typed buf (pos + 4)) 194 = 64))) ||
               (decide (lz4_checked_bd_max_bytes_typed (lz4_checked_get_u8_typed buf (pos + 5)) = 0))) = true := by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
      exact hbad
    simp only [show ¬ (end_ - pos < 7) by omega, hc, ↓reduceDIte]

/-- Universal Theorem 5: optional `Content_Size` (truncation, 61-bit overflow `hi >= 2^28`,
    or `> max-output-bytes`), `DictID` (`FLAG-FORBID-DICT`), and `HC` truncation all fail
    closed with `-4`. -/
theorem lz4_header_csize_dict_hc_truncation_universal
    (buf mt : List Int) (pos end_ flags max_out max_blks : Int)
    (hge7 : end_ - pos ≥ 7)
    (hflg : aFxAndInt (lz4_checked_get_u8_typed buf (pos + 4)) 194 = 64)
    (hbd : lz4_checked_bd_max_bytes_typed (lz4_checked_get_u8_typed buf (pos + 5)) ≠ 0) :
    let flg := lz4_checked_get_u8_typed buf (pos + 4)
    let has_csize : Int := if _h : aFxAndInt flg 8 = 0 then 0 else 1
    let has_dict : Int := if _h : aFxAndInt flg 1 = 0 then 0 else 1
    let q := pos + 6
    let hc_pos := (q + (if _h : has_csize = 1 then 8 else 0)) + (if _h : has_dict = 1 then 4 else 0)
    let csize : Int := if _h : has_csize = 1 then
      lz4_checked_get_le32_typed buf q + lz4_checked_get_le32_typed buf (q + 4) * 4294967296 else -1
    (hc_pos ≥ end_ ∨
     (has_dict = 1 ∧ lz4_checked_flag_set_p_typed flags 2 = true) ∨
     (has_csize = 1 ∧ lz4_checked_get_le32_typed buf (q + 4) ≥ 268435456) ∨
     (has_csize = 1 ∧ csize > max_out)) →
    lz4_checked_validate_std_frame_typed buf pos end_ flags max_out max_blks mt =
      lz4_checked_meta_fail_typed mt (-4) := by
  intro flg has_csize has_dict q hc_pos csize hbad
  unfold lz4_checked_validate_std_frame_typed
  rw [dite_eq_right (show ¬ (end_ - pos < 7) by omega)]
  dsimp only
  have hok : ¬ (((!(decide (aFxAndInt flg 194 = 64))) ||
                 (decide (lz4_checked_bd_max_bytes_typed (lz4_checked_get_u8_typed buf (pos + 5)) = 0))) = true) := by
    simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq, not_or]
    exact ⟨fun h => h hflg, hbd⟩
  rw [dite_eq_right hok]
  rcases hbad with hhc | ⟨hdict, hfd⟩ | ⟨hcs, hovf⟩ | ⟨hcs, hgt⟩
  · rw [dite_eq_left hhc]
  · by_cases hhc : hc_pos ≥ end_
    · rw [dite_eq_left hhc]
    · rw [dite_eq_right hhc]
      have hd : (if _h : has_dict = 1 then lz4_checked_flag_set_p_typed flags 2 else false) = true := by
        rw [dite_eq_left hdict]; exact hfd
      rw [dite_eq_left hd]
  · by_cases hhc : hc_pos ≥ end_
    · rw [dite_eq_left hhc]
    · rw [dite_eq_right hhc]
      by_cases hd : (if _h : has_dict = 1 then lz4_checked_flag_set_p_typed flags 2 else false) = true
      · rw [dite_eq_left hd]
      · rw [dite_eq_right hd]
        have ho : (if _h : has_csize = 1 then decide (lz4_checked_get_le32_typed buf (q + 4) ≥ 268435456) else false) = true := by
          rw [dite_eq_left hcs, decide_eq_true_eq]; exact hovf
        rw [dite_eq_left ho]
  · by_cases hhc : hc_pos ≥ end_
    · rw [dite_eq_left hhc]
    · rw [dite_eq_right hhc]
      by_cases hd : (if _h : has_dict = 1 then lz4_checked_flag_set_p_typed flags 2 else false) = true
      · rw [dite_eq_left hd]
      · rw [dite_eq_right hd]
        by_cases ho : (if _h : has_csize = 1 then decide (lz4_checked_get_le32_typed buf (q + 4) ≥ 268435456) else false) = true
        · rw [dite_eq_left ho]
        · rw [dite_eq_right ho]
          have hcm : ((decide (has_csize = 1)) && (decide (csize > max_out))) = true := by
            simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨hcs, hgt⟩
          rw [dite_eq_left hcm]

/-- Universal Theorem 6: algebraic `xxHash32` u32 range bounds (`0 <= v < 2^32`) across all
    32-bit primitives, `lz4-xxh32` (`-1` iff invalid span, else `0 <= v <= 4294967295`),
    multi-block uncompressed streamer `xxh-uncomp-chain`, and `xxh32-uncomp-hdr` (`0..255`). -/
theorem lz4_xxh32_range_bounds_universal
    (buf : List Int) (a b x r pos clen src_len cur blk_p blk_end end_ : Int)
    (has_bck : Bool) (total_len v1 v2 v3 v4 w0 w1 w2 w3 blen rem : Int) (hrem : rem ≥ 0) :
    (0 ≤ lz4_checked_add32_typed a b ∧ lz4_checked_add32_typed a b ≤ 4294967295) ∧
    (0 ≤ lz4_checked_mul32_typed a b ∧ lz4_checked_mul32_typed a b ≤ 4294967295) ∧
    (0 ≤ lz4_checked_rotl32_typed x r ∧ lz4_checked_rotl32_typed x r ≤ 4294967295) ∧
    (0 ≤ lz4_checked_xxh_avalanche_typed x ∧ lz4_checked_xxh_avalanche_typed x ≤ 4294967295) ∧
    (lz4_checked_check_span_typed (aU8VecLenTyped buf) pos clen = false →
      lz4_checked_lz4_xxh32_typed buf pos clen = -1) ∧
    (lz4_checked_check_span_typed (aU8VecLenTyped buf) pos clen = true →
      0 ≤ lz4_checked_lz4_xxh32_typed buf pos clen ∧
      lz4_checked_lz4_xxh32_typed buf pos clen ≤ 4294967295) ∧
    (0 ≤ lz4_checked_xxh_uncomp_chain_typed buf cur blk_p blk_end end_ has_bck total_len
           v1 v2 v3 v4 w0 w1 w2 w3 blen rem hrem ∧
     lz4_checked_xxh_uncomp_chain_typed buf cur blk_p blk_end end_ has_bck total_len
           v1 v2 v3 v4 w0 w1 w2 w3 blen rem hrem ≤ 4294967295) ∧
    (0 ≤ lz4_checked_xxh32_uncomp_hdr_typed src_len ∧
     lz4_checked_xxh32_uncomp_hdr_typed src_len ≤ 255) := by
  refine ⟨add32_bounds a b, mul32_bounds a b, rotl32_bounds x r, xxh_avalanche_bounds x,
          ?_, ?_,
          xxh_uncomp_chain_bounds buf cur blk_p blk_end end_ has_bck total_len
            v1 v2 v3 v4 w0 w1 w2 w3 blen rem hrem,
          ?_⟩
  · intro hfalse
    unfold lz4_checked_lz4_xxh32_typed
    simp only [hfalse, Bool.not_false, ↓reduceDIte]
  · intro htrue
    unfold lz4_checked_lz4_xxh32_typed
    simp only [htrue, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    split
    · exact xxh_tail_loop_bounds _ _ _ _ _ (by
        unfold lz4_checked_check_span_typed at htrue
        simp only [Bool.and_eq_true, decide_eq_true_eq] at htrue; omega)
    · exact xxh_stripes_loop_bounds _ _ _ _ _ _ _ _ _ (by
        unfold lz4_checked_check_span_typed at htrue
        simp only [Bool.and_eq_true, decide_eq_true_eq] at htrue; omega)
  · unfold lz4_checked_xxh32_uncomp_hdr_typed; dsimp only; exact aFxAndInt_255_bounds _

/-- Universal Theorem 7: `xxHash32` Header Checksum (`HC`) mismatch fails closed with `-5`,
    and a valid `HC` dispatches cleanly to `scan-blocks-into` at `first_blk = hc_pos + 1`. -/
theorem lz4_header_checksum_hc_mismatch_universal
    (buf mt : List Int) (pos end_ flags max_out max_blks : Int)
    (hge7 : end_ - pos ≥ 7)
    (hflg : aFxAndInt (lz4_checked_get_u8_typed buf (pos + 4)) 194 = 64)
    (hbd : lz4_checked_bd_max_bytes_typed (lz4_checked_get_u8_typed buf (pos + 5)) ≠ 0) :
    let flg := lz4_checked_get_u8_typed buf (pos + 4)
    let bmax := lz4_checked_bd_max_bytes_typed (lz4_checked_get_u8_typed buf (pos + 5))
    let has_csize : Int := if _h : aFxAndInt flg 8 = 0 then 0 else 1
    let has_ccksum : Int := if _h : aFxAndInt flg 4 = 0 then 0 else 1
    let has_dict : Int := if _h : aFxAndInt flg 1 = 0 then 0 else 1
    let q := pos + 6
    let hc_pos := (q + (if _h : has_csize = 1 then 8 else 0)) + (if _h : has_dict = 1 then 4 else 0)
    let csize : Int := if _h : has_csize = 1 then
      lz4_checked_get_le32_typed buf q + lz4_checked_get_le32_typed buf (q + 4) * 4294967296 else -1
    let expected_hc := aFxAndInt (aFxShrInt (lz4_checked_lz4_xxh32_typed buf (pos + 4) (hc_pos - (pos + 4))) 8) 255
    (hc_pos < end_ →
     (has_dict = 1 → lz4_checked_flag_set_p_typed flags 2 = false) →
     (has_csize = 1 → lz4_checked_get_le32_typed buf (q + 4) < 268435456) →
     (has_csize = 1 → csize ≤ max_out) →
     expected_hc ≠ lz4_checked_get_u8_typed buf hc_pos →
      lz4_checked_validate_std_frame_typed buf pos end_ flags max_out max_blks mt =
        lz4_checked_meta_fail_typed mt (-5)) ∧
    (∀ hhc : hc_pos < end_,
     (has_dict = 1 → lz4_checked_flag_set_p_typed flags 2 = false) →
     (has_csize = 1 → lz4_checked_get_le32_typed buf (q + 4) < 268435456) →
     (has_csize = 1 → csize ≤ max_out) →
     expected_hc = lz4_checked_get_u8_typed buf hc_pos →
      lz4_checked_validate_std_frame_typed buf pos end_ flags max_out max_blks mt =
        lz4_checked_scan_blocks_into_typed buf (hc_pos + 1) (hc_pos + 1) end_ flags flg bmax
          has_csize csize has_ccksum has_dict max_out max_blks 0 0 true mt (end_ - hc_pos) (by omega)) := by
  intro flg bmax has_csize has_ccksum has_dict q hc_pos csize expected_hc
  have hstep : ∀ (hhc : hc_pos < end_)
      (hnd : has_dict = 1 → lz4_checked_flag_set_p_typed flags 2 = false)
      (hno : has_csize = 1 → lz4_checked_get_le32_typed buf (q + 4) < 268435456)
      (hcs : has_csize = 1 → csize ≤ max_out),
      lz4_checked_validate_std_frame_typed buf pos end_ flags max_out max_blks mt =
        if expected_hc ≠ lz4_checked_get_u8_typed buf hc_pos then
          lz4_checked_meta_fail_typed mt (-5)
        else
          lz4_checked_scan_blocks_into_typed buf (hc_pos + 1) (hc_pos + 1) end_ flags flg bmax
            has_csize csize has_ccksum has_dict max_out max_blks 0 0 true mt (end_ - hc_pos) (by omega) := by
    intro hhc hnd hno hcs
    unfold lz4_checked_validate_std_frame_typed
    rw [dite_eq_right (show ¬ (end_ - pos < 7) by omega)]
    dsimp only
    have hok : ¬ (((!(decide (aFxAndInt flg 194 = 64))) || (decide (bmax = 0))) = true) := by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq, not_or]
      exact ⟨fun h => h hflg, hbd⟩
    have hd_f : ¬ ((if _h : has_dict = 1 then lz4_checked_flag_set_p_typed flags 2 else false) = true) := by
      by_cases hd : has_dict = 1
      · rw [dite_eq_left hd, hnd hd]; decide
      · rw [dite_eq_right hd]; decide
    have ho_f : ¬ ((if _h : has_csize = 1 then decide (lz4_checked_get_le32_typed buf (q + 4) ≥ 268435456) else false) = true) := by
      by_cases hc : has_csize = 1
      · rw [dite_eq_left hc]; simp only [decide_eq_true_eq]; have := hno hc; omega
      · rw [dite_eq_right hc]; decide
    have hcm_f : ¬ (((decide (has_csize = 1)) && (decide (csize > max_out))) = true) := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]
      intro ⟨hc, hgt⟩; have := hcs hc; omega
    rw [dite_eq_right hok,
        dite_eq_right (show ¬ (hc_pos ≥ end_) by omega),
        dite_eq_right hd_f,
        dite_eq_right ho_f,
        dite_eq_right hcm_f]
    by_cases heq : expected_hc = lz4_checked_get_u8_typed buf hc_pos
    · rw [dite_eq_right (show ¬ ((!(decide (expected_hc = lz4_checked_get_u8_typed buf hc_pos))) = true) by
            simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact fun h => h heq)]
      simp only [heq, ne_eq, not_true_eq_false, ↓reduceIte]
      rfl
    · rw [dite_eq_left (show (!(decide (expected_hc = lz4_checked_get_u8_typed buf hc_pos))) = true by
            simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact heq)]
      simp only [heq, ne_eq, not_false_eq_true, ↓reduceIte]
  refine ⟨?_, ?_⟩
  · intro hhc hnd hno hcs hne
    rw [hstep hhc hnd hno hcs, ite_eq_left hne]
  · intro hhc hnd hno hcs heq
    rw [hstep hhc hnd hno hcs, ite_eq_right (fun h => h heq)]

/-- Universal Theorem 8: block framing failures (`-6`): truncated 4-byte block size / missing
    `EndMark` (`end - cur < 4` or `rem <= 0`), `block_size > BlockMaxSize`, truncated payload
    or optional 4-byte `Block_Checksum`, `Block_Checksum` mismatch, and truncated 4-byte
    `Content_Checksum` in `finish-frame-into`. -/
theorem lz4_block_framing_truncation_and_checksum_universal
    (buf mt : List Int) (first_blk cur bp end_ flags flg bmax has_csize csize has_ccksum has_dict
      max_out max_blks bcount total_dec word rem : Int)
    (all_uncomp : Bool) (hrem : rem ≥ 0) :
    ((end_ - cur < 4 ∨ rem ≤ 0) →
      lz4_checked_scan_blocks_into_typed buf first_blk cur end_ flags flg bmax has_csize csize
        has_ccksum has_dict max_out max_blks bcount total_dec all_uncomp mt rem hrem =
        lz4_checked_meta_fail_typed mt (-6)) ∧
    (let bsz := aFxAndInt word 2147483647
     let has_bck := !(decide (aFxAndInt flg 16 = 0))
     let bck_sz : Int := if _h : has_bck = true then 4 else 0
     bcount < max_blks →
     (bsz > bmax ∨
      end_ - bp < bsz + bck_sz ∨
      (has_bck = true ∧ lz4_checked_lz4_xxh32_typed buf bp bsz ≠ lz4_checked_get_le32_typed buf (bp + bsz))) →
      lz4_checked_check_one_block_typed buf bp end_ word flg bmax max_out max_blks bcount total_dec = -6) ∧
    (((has_ccksum = 1 ∧ end_ - bp < 4) ∨ bp < first_blk) →
      lz4_checked_finish_frame_into_typed buf first_blk bp end_ flags flg bmax has_csize csize
        has_ccksum has_dict bcount total_dec all_uncomp mt =
        lz4_checked_meta_fail_typed mt (-6)) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hbad
    unfold lz4_checked_scan_blocks_into_typed
    rcases hbad with h1 | h2
    · simp only [h1, ↓reduceDIte]
    · by_cases h1 : end_ - cur < 4
      · simp only [h1, ↓reduceDIte]
      · simp only [h1, h2, ↓reduceDIte]
  · intro bsz has_bck bck_sz hcap hbad
    unfold lz4_checked_check_one_block_typed
    dsimp only
    rw [dite_eq_right (show ¬ (bcount ≥ max_blks) by omega)]
    rcases hbad with h1 | h2 | ⟨hb, hne⟩
    · rw [dite_eq_left h1]
    · by_cases h1 : bsz > bmax
      · rw [dite_eq_left h1]
      · rw [dite_eq_right h1, dite_eq_left h2]
    · by_cases h1 : bsz > bmax
      · rw [dite_eq_left h1]
      · rw [dite_eq_right h1]
        by_cases h2 : end_ - bp < bsz + bck_sz
        · rw [dite_eq_left h2]
        · rw [dite_eq_right h2]
          have hck : (if _h : has_bck = true then !(decide (lz4_checked_lz4_xxh32_typed buf bp bsz = lz4_checked_get_le32_typed buf (bp + bsz))) else false) = true := by
            rw [dite_eq_left hb]; simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hne
          rw [dite_eq_left hck]
  · intro hbad
    unfold lz4_checked_finish_frame_into_typed
    dsimp only
    rcases hbad with ⟨hck, hlt⟩ | hbp
    · have h1 : end_ - bp < (if _h : has_ccksum = 1 then 4 else 0) := by
        rw [dite_eq_left hck]; exact hlt
      rw [dite_eq_left h1]
    · by_cases h1 : end_ - bp < (if _h : has_ccksum = 1 then 4 else 0)
      · rw [dite_eq_left h1]
      · rw [dite_eq_right h1, dite_eq_left hbp]

/-- Universal Theorem 9: compressed LZ4 block length-extension scanner (`scan-ext-len`) and
    `parse-len`: truncated extension bytes (`-7`), `> max_blk` (`-7`), `> max_out - prior` (`-8`),
    and exact packed `(consumed << 24) | total_len` on terminating byte `< 255`. -/
theorem lz4_comp_block_scan_ext_and_parse_len_universal
    (buf : List Int) (p blk_end consumed acc nib base max_blk prior max_out rem : Int)
    (hrem : rem ≥ 0) :
    ((p ≥ blk_end ∨ rem ≤ 0) →
      lz4_checked_scan_ext_len_typed buf p blk_end consumed acc max_blk prior max_out rem hrem = -7) ∧
    (p < blk_end → rem > 0 → acc + lz4_checked_get_u8_typed buf p > max_blk →
      lz4_checked_scan_ext_len_typed buf p blk_end consumed acc max_blk prior max_out rem hrem = -7) ∧
    (p < blk_end → rem > 0 → acc + lz4_checked_get_u8_typed buf p ≤ max_blk →
     acc + lz4_checked_get_u8_typed buf p > max_out - prior →
      lz4_checked_scan_ext_len_typed buf p blk_end consumed acc max_blk prior max_out rem hrem = -8) ∧
    (p < blk_end → rem > 0 → acc + lz4_checked_get_u8_typed buf p ≤ max_blk →
     acc + lz4_checked_get_u8_typed buf p ≤ max_out - prior →
     lz4_checked_get_u8_typed buf p < 255 →
      lz4_checked_scan_ext_len_typed buf p blk_end consumed acc max_blk prior max_out rem hrem =
        (consumed + 1) * 16777216 + (acc + lz4_checked_get_u8_typed buf p)) ∧
    (base > max_blk →
      lz4_checked_parse_len_typed buf p blk_end nib base max_blk prior max_out = -7) ∧
    (base ≤ max_blk → base > max_out - prior →
      lz4_checked_parse_len_typed buf p blk_end nib base max_blk prior max_out = -8) ∧
    (base ≤ max_blk → base ≤ max_out - prior → nib < 15 →
      lz4_checked_parse_len_typed buf p blk_end nib base max_blk prior max_out = base) ∧
    (base ≤ max_blk → base ≤ max_out - prior → nib ≥ 15 → p ≥ blk_end →
      lz4_checked_parse_len_typed buf p blk_end nib base max_blk prior max_out = -7) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold lz4_checked_scan_ext_len_typed
    rcases hbad with h1 | h2
    · rw [dite_eq_left h1]
    · by_cases h1 : p ≥ blk_end
      · rw [dite_eq_left h1]
      · rw [dite_eq_right h1, dite_eq_left h2]
  · intro hlt hpos hgt
    unfold lz4_checked_scan_ext_len_typed; dsimp only
    rw [dite_eq_right (show ¬ (p ≥ blk_end) by omega),
        dite_eq_right (show ¬ (rem ≤ 0) by omega),
        dite_eq_left hgt]
  · intro hlt hpos hle hgt
    unfold lz4_checked_scan_ext_len_typed; dsimp only
    rw [dite_eq_right (show ¬ (p ≥ blk_end) by omega),
        dite_eq_right (show ¬ (rem ≤ 0) by omega),
        dite_eq_right (show ¬ (acc + lz4_checked_get_u8_typed buf p > max_blk) by omega),
        dite_eq_left hgt]
  · intro hlt hpos hle1 hle2 hlt255
    unfold lz4_checked_scan_ext_len_typed; dsimp only
    rw [dite_eq_right (show ¬ (p ≥ blk_end) by omega),
        dite_eq_right (show ¬ (rem ≤ 0) by omega),
        dite_eq_right (show ¬ (acc + lz4_checked_get_u8_typed buf p > max_blk) by omega),
        dite_eq_right (show ¬ (acc + lz4_checked_get_u8_typed buf p > max_out - prior) by omega),
        dite_eq_left hlt255]
  · intro hgt
    unfold lz4_checked_parse_len_typed
    rw [dite_eq_left hgt]
  · intro hle hgt
    unfold lz4_checked_parse_len_typed
    rw [dite_eq_right (show ¬ (base > max_blk) by omega), dite_eq_left hgt]
  · intro hle1 hle2 hnib
    unfold lz4_checked_parse_len_typed
    rw [dite_eq_right (show ¬ (base > max_blk) by omega),
        dite_eq_right (show ¬ (base > max_out - prior) by omega),
        dite_eq_left hnib]
  · intro hle1 hle2 hnib hge
    unfold lz4_checked_parse_len_typed
    rw [dite_eq_right (show ¬ (base > max_blk) by omega),
        dite_eq_right (show ¬ (base > max_out - prior) by omega),
        dite_eq_right (show ¬ (nib < 15) by omega),
        dite_eq_left hge]

/-- Universal Theorem 10: compressed LZ4 block literal parser (`parse-lit`): propagates
    negative `parse-len` (`-7`/`-8`), rejects truncated literal bytes (`lit_len > blk_end - p_lit`)
    with `-7`, and otherwise packs exact `(consumed << 24) | lit_len`. -/
theorem lz4_comp_block_parse_lit_universal
    (buf : List Int) (p blk_end out_pos prior_total block_max max_out : Int) :
    let lit_nib := aFxShrInt (lz4_checked_get_u8_typed buf p) 4
    let lp := lz4_checked_parse_len_typed buf (p + 1) blk_end lit_nib lit_nib
                (block_max - out_pos) (prior_total + out_pos) max_out
    let lit_len := lz4_checked_pack_val_typed lp
    let p_lit := (p + 1) + lz4_checked_pack_cons_typed lp
    (lp < 0 →
      lz4_checked_parse_lit_typed buf p blk_end out_pos prior_total block_max max_out = lp) ∧
    (0 ≤ lp → lit_len > blk_end - p_lit →
      lz4_checked_parse_lit_typed buf p blk_end out_pos prior_total block_max max_out = -7) ∧
    (0 ≤ lp → lit_len ≤ blk_end - p_lit →
      lz4_checked_parse_lit_typed buf p blk_end out_pos prior_total block_max max_out =
        ((p_lit + lit_len) - p) * 16777216 + lit_len) := by
  intro lit_nib lp lit_len p_lit
  refine ⟨?_, ?_, ?_⟩
  · intro hneg
    unfold lz4_checked_parse_lit_typed; dsimp only
    rw [dite_eq_left hneg]
  · intro hnn hgt
    unfold lz4_checked_parse_lit_typed; dsimp only
    rw [dite_eq_right (show ¬ (lp < 0) by omega), dite_eq_left hgt]
  · intro hnn hle
    unfold lz4_checked_parse_lit_typed; dsimp only
    rw [dite_eq_right (show ¬ (lp < 0) by omega),
        dite_eq_right (show ¬ (lit_len > blk_end - p_lit) by omega)]

/-- Universal Theorem 11: compressed LZ4 block match parser (`parse-match`): rejects truncated
    2-byte offset (`-7`), `offset = 0` (`-7`), window escape `offset > win_avail` (`-7`, for both
    independent `new_out` and linked `prior_total + new_out`), propagates negative match-length
    extension (`-7`/`-8`), and rejects a match ending at/past `blk_end` (`-7`). -/
theorem lz4_comp_block_parse_match_universal
    (buf : List Int) (p r blk_end new_out prior_total block_max max_out : Int) (indep : Bool) :
    let offset := lz4_checked_get_le16_typed buf r
    let win_avail := if _h : indep = true then new_out else prior_total + new_out
    let m_nib := aFxAndInt (lz4_checked_get_u8_typed buf p) 15
    let m_pack := lz4_checked_parse_len_typed buf (r + 2) blk_end m_nib (aFxAddInt m_nib 4)
                    (block_max - new_out) (prior_total + new_out) max_out
    let cons := 2 + lz4_checked_pack_cons_typed m_pack
    ((blk_end - r < 2 ∨ offset = 0 ∨ offset > win_avail) →
      lz4_checked_parse_match_typed buf p r blk_end new_out prior_total block_max max_out indep = -7) ∧
    (blk_end - r ≥ 2 → offset ≠ 0 → offset ≤ win_avail → m_pack < 0 →
      lz4_checked_parse_match_typed buf p r blk_end new_out prior_total block_max max_out indep = m_pack) ∧
    (blk_end - r ≥ 2 → offset ≠ 0 → offset ≤ win_avail → 0 ≤ m_pack → r + cons ≥ blk_end →
      lz4_checked_parse_match_typed buf p r blk_end new_out prior_total block_max max_out indep = -7) ∧
    (blk_end - r ≥ 2 → offset ≠ 0 → offset ≤ win_avail → 0 ≤ m_pack → r + cons < blk_end →
      lz4_checked_parse_match_typed buf p r blk_end new_out prior_total block_max max_out indep =
        cons * 16777216 + lz4_checked_pack_val_typed m_pack) := by
  intro offset win_avail m_nib m_pack cons
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold lz4_checked_parse_match_typed; dsimp only
    rcases hbad with hlt2 | hbad_off
    · rw [dite_eq_left hlt2]
    · by_cases hlt2 : blk_end - r < 2
      · rw [dite_eq_left hlt2]
      · rw [dite_eq_right hlt2]
        have hoff : ((decide (offset = 0)) || (decide (offset > win_avail))) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad_off
        rw [dite_eq_left hoff]
  · intro hge2 hnz hle hneg
    unfold lz4_checked_parse_match_typed; dsimp only
    have hok : ¬ (((decide (offset = 0)) || (decide (offset > win_avail))) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_right (show ¬ (blk_end - r < 2) by omega), dite_eq_right hok, dite_eq_left hneg]
  · intro hge2 hnz hle hnn hge_end
    unfold lz4_checked_parse_match_typed; dsimp only
    have hok : ¬ (((decide (offset = 0)) || (decide (offset > win_avail))) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_right (show ¬ (blk_end - r < 2) by omega), dite_eq_right hok,
        dite_eq_right (show ¬ (m_pack < 0) by omega), dite_eq_left hge_end]
  · intro hge2 hnz hle hnn hlt_end
    unfold lz4_checked_parse_match_typed; dsimp only
    have hok : ¬ (((decide (offset = 0)) || (decide (offset > win_avail))) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_right (show ¬ (blk_end - r < 2) by omega), dite_eq_right hok,
        dite_eq_right (show ¬ (m_pack < 0) by omega),
        dite_eq_right (show ¬ (r + cons ≥ blk_end) by omega)]

/-- Universal Theorem 12: compressed LZ4 block end-of-block last-5 / last-12 rules
    (`check-final-lit`), `validate-comp-block` step/error propagation, and empty compressed
    block (`bsz <= 0`) rejection (`-7`). -/
theorem lz4_comp_block_end_rules_and_step_universal
    (buf : List Int) (p blk_end out_pos prior_total block_max max_out last_match lit_len new_out
      bp end_ word flg bmax max_blks bcount total_dec rem : Int)
    (indep : Bool) (hrem : rem ≥ 0) :
    (last_match ≥ 0 → (lit_len < 5 ∨ new_out - last_match < 12) →
      lz4_checked_check_final_lit_typed last_match lit_len new_out = -7) ∧
    ((last_match < 0 ∨ (lit_len ≥ 5 ∧ new_out - last_match ≥ 12)) →
      lz4_checked_check_final_lit_typed last_match lit_len new_out = new_out) ∧
    ((p ≥ blk_end ∨ rem ≤ 0) →
      lz4_checked_validate_comp_block_typed buf p blk_end out_pos prior_total block_max max_out
        indep last_match rem hrem = -7) ∧
    (p < blk_end → rem > 0 →
      let lp := lz4_checked_parse_lit_typed buf p blk_end out_pos prior_total block_max max_out
      (lp < 0 →
        lz4_checked_validate_comp_block_typed buf p blk_end out_pos prior_total block_max max_out
          indep last_match rem hrem = lp) ∧
      (0 ≤ lp → p + lz4_checked_pack_cons_typed lp = blk_end →
        lz4_checked_validate_comp_block_typed buf p blk_end out_pos prior_total block_max max_out
          indep last_match rem hrem =
          lz4_checked_check_final_lit_typed last_match (lz4_checked_pack_val_typed lp)
            (out_pos + lz4_checked_pack_val_typed lp))) ∧
    (let bsz := aFxAndInt word 2147483647
     let has_bck := !(decide (aFxAndInt flg 16 = 0))
     let bck_sz : Int := if _h : has_bck = true then 4 else 0
     bcount < max_blks → bsz ≤ bmax → end_ - bp ≥ bsz + bck_sz →
     (has_bck = true → lz4_checked_lz4_xxh32_typed buf bp bsz = lz4_checked_get_le32_typed buf (bp + bsz)) →
     word < 2147483648 → bsz ≤ 0 →
      lz4_checked_check_one_block_typed buf bp end_ word flg bmax max_out max_blks bcount total_dec = -7) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hlm hbad
    unfold lz4_checked_check_final_lit_typed
    have hc : ((decide (last_match ≥ 0)) && ((decide (lit_len < 5)) || (decide (new_out - last_match < 12)))) = true := by
      simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]; exact ⟨hlm, hbad⟩
    rw [dite_eq_left hc]
  · intro hok
    unfold lz4_checked_check_final_lit_typed
    have hc : ¬ (((decide (last_match ≥ 0)) && ((decide (lit_len < 5)) || (decide (new_out - last_match < 12)))) = true) := by
      simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_right hc]
  · intro hbad
    unfold lz4_checked_validate_comp_block_typed
    rcases hbad with h1 | h2
    · rw [dite_eq_left h1]
    · by_cases h1 : p ≥ blk_end
      · rw [dite_eq_left h1]
      · rw [dite_eq_right h1, dite_eq_left h2]
  · intro hlt hpos
    dsimp only
    refine ⟨?_, ?_⟩
    · intro hneg
      unfold lz4_checked_validate_comp_block_typed; dsimp only
      rw [dite_eq_right (show ¬ (p ≥ blk_end) by omega),
          dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_left hneg]
    · intro hnn heq
      unfold lz4_checked_validate_comp_block_typed; dsimp only
      rw [dite_eq_right (show ¬ (p ≥ blk_end) by omega),
          dite_eq_right (show ¬ (rem ≤ 0) by omega),
          dite_eq_right (show ¬ (lz4_checked_parse_lit_typed buf p blk_end out_pos prior_total block_max max_out < 0) by omega),
          dite_eq_left heq]
  · intro bsz has_bck bck_sz hcap hle1 hge1 hck hcomp hbsz0
    unfold lz4_checked_check_one_block_typed; dsimp only
    have hck_f : ¬ ((if _h : has_bck = true then !(decide (lz4_checked_lz4_xxh32_typed buf bp bsz = lz4_checked_get_le32_typed buf (bp + bsz))) else false) = true) := by
      by_cases hb : has_bck = true
      · rw [dite_eq_left hb, hck hb]; simp
      · rw [dite_eq_right hb]; simp
    rw [dite_eq_right (show ¬ (bcount ≥ max_blks) by omega),
        dite_eq_right (show ¬ (bsz > bmax) by omega),
        dite_eq_right (show ¬ (end_ - bp < bsz + bck_sz) by omega),
        dite_eq_right hck_f,
        dite_eq_right (show ¬ (decide (word ≥ 2147483648) = true) by simp only [decide_eq_true_eq]; omega),
        dite_eq_left hbsz0]

/-- Universal Theorem 13: anti-bomb caps (`-8`): `bcount >= max-blocks`, uncompressed block
    rejection boundary (`bsz > max-output - total_dec -> -8`) AND exact acceptance boundary
    (`bsz <= max-output - total_dec -> bsz`, so `bsz == max-output` is accepted, NOT `-8`),
    `Content_Size` mismatch at `EndMark`, and negative block error propagation in
    `scan-blocks-into`. -/
theorem lz4_bomb_caps_and_csize_mismatch_universal
    (buf mt : List Int) (first_blk cur bp end_ flags flg bmax has_csize csize has_ccksum has_dict
      max_out max_blks bcount total_dec word rem : Int)
    (all_uncomp : Bool) (hrem : rem ≥ 0) :
    (bcount ≥ max_blks →
      lz4_checked_check_one_block_typed buf bp end_ word flg bmax max_out max_blks bcount total_dec = -8) ∧
    (let bsz := aFxAndInt word 2147483647
     let has_bck := !(decide (aFxAndInt flg 16 = 0))
     let bck_sz : Int := if _h : has_bck = true then 4 else 0
     bcount < max_blks → bsz ≤ bmax → end_ - bp ≥ bsz + bck_sz →
     (has_bck = true → lz4_checked_lz4_xxh32_typed buf bp bsz = lz4_checked_get_le32_typed buf (bp + bsz)) →
     word ≥ 2147483648 → bsz > max_out - total_dec →
      lz4_checked_check_one_block_typed buf bp end_ word flg bmax max_out max_blks bcount total_dec = -8) ∧
    (let bsz := aFxAndInt word 2147483647
     let has_bck := !(decide (aFxAndInt flg 16 = 0))
     let bck_sz : Int := if _h : has_bck = true then 4 else 0
     bcount < max_blks → bsz ≤ bmax → end_ - bp ≥ bsz + bck_sz →
     (has_bck = true → lz4_checked_lz4_xxh32_typed buf bp bsz = lz4_checked_get_le32_typed buf (bp + bsz)) →
     word ≥ 2147483648 → bsz ≤ max_out - total_dec →
      lz4_checked_check_one_block_typed buf bp end_ word flg bmax max_out max_blks bcount total_dec = bsz) ∧
    (end_ - bp ≥ (if _h : has_ccksum = 1 then 4 else 0) → bp ≥ first_blk →
     has_csize = 1 → total_dec ≠ csize →
      lz4_checked_finish_frame_into_typed buf first_blk bp end_ flags flg bmax has_csize csize
        has_ccksum has_dict bcount total_dec all_uncomp mt =
        lz4_checked_meta_fail_typed mt (-8)) ∧
    (end_ - cur ≥ 4 → rem > 0 → lz4_checked_get_le32_typed buf cur ≠ 0 →
     lz4_checked_check_one_block_typed buf (cur + 4) end_ (lz4_checked_get_le32_typed buf cur)
       flg bmax max_out max_blks bcount total_dec < 0 →
      lz4_checked_scan_blocks_into_typed buf first_blk cur end_ flags flg bmax has_csize csize
        has_ccksum has_dict max_out max_blks bcount total_dec all_uncomp mt rem hrem =
        lz4_checked_meta_fail_typed mt
          (lz4_checked_check_one_block_typed buf (cur + 4) end_ (lz4_checked_get_le32_typed buf cur)
            flg bmax max_out max_blks bcount total_dec)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hcap
    unfold lz4_checked_check_one_block_typed; dsimp only
    rw [dite_eq_left hcap]
  · intro bsz has_bck bck_sz hcap hle1 hge1 hck huncomp hgt
    unfold lz4_checked_check_one_block_typed; dsimp only
    have hck_f : ¬ ((if _h : has_bck = true then !(decide (lz4_checked_lz4_xxh32_typed buf bp bsz = lz4_checked_get_le32_typed buf (bp + bsz))) else false) = true) := by
      by_cases hb : has_bck = true
      · rw [dite_eq_left hb, hck hb]; simp
      · rw [dite_eq_right hb]; simp
    rw [dite_eq_right (show ¬ (bcount ≥ max_blks) by omega),
        dite_eq_right (show ¬ (bsz > bmax) by omega),
        dite_eq_right (show ¬ (end_ - bp < bsz + bck_sz) by omega),
        dite_eq_right hck_f,
        dite_eq_left (show decide (word ≥ 2147483648) = true by simp only [decide_eq_true_eq]; omega),
        dite_eq_left hgt]
  · intro bsz has_bck bck_sz hcap hle1 hge1 hck huncomp hle_out
    unfold lz4_checked_check_one_block_typed; dsimp only
    have hck_f : ¬ ((if _h : has_bck = true then !(decide (lz4_checked_lz4_xxh32_typed buf bp bsz = lz4_checked_get_le32_typed buf (bp + bsz))) else false) = true) := by
      by_cases hb : has_bck = true
      · rw [dite_eq_left hb, hck hb]; simp
      · rw [dite_eq_right hb]; simp
    rw [dite_eq_right (show ¬ (bcount ≥ max_blks) by omega),
        dite_eq_right (show ¬ (bsz > bmax) by omega),
        dite_eq_right (show ¬ (end_ - bp < bsz + bck_sz) by omega),
        dite_eq_right hck_f,
        dite_eq_left (show decide (word ≥ 2147483648) = true by simp only [decide_eq_true_eq]; omega),
        dite_eq_right (show ¬ (bsz > max_out - total_dec) by omega)]
  · intro hge_ck hge_fb hcs hne
    unfold lz4_checked_finish_frame_into_typed; dsimp only
    have hcm : ((decide (has_csize = 1)) && (!(decide (total_dec = csize)))) = true := by
      simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]
      exact ⟨hcs, hne⟩
    rw [dite_eq_right (show ¬ (end_ - bp < (if _h : has_ccksum = 1 then 4 else 0)) by omega),
        dite_eq_right (show ¬ (bp < first_blk) by omega),
        dite_eq_left hcm]
  · intro hge4 hpos hnz hneg
    unfold lz4_checked_scan_blocks_into_typed; dsimp only
    rw [dite_eq_right (show ¬ (end_ - cur < 4) by omega),
        dite_eq_right (show ¬ (rem ≤ 0) by omega),
        dite_eq_right hnz,
        dite_eq_left hneg]

/-- Universal Theorem 14: skippable frame rules (`validate-skip-frame`): `FLAG-FORBID-SKIPPABLE`
    (`-9`), `< 8 B` truncation (`-9`), oversized payload (`-9`), trailing bytes without
    `FLAG-ALLOW-TRAILING` (`-11`), and clean acceptance with exact 10-slot metadata. -/
theorem lz4_skippable_frame_rules_universal
    (buf mt : List Int) (pos end_ flags : Int) :
    let ssz := lz4_checked_get_le32_typed buf (pos + 4)
    let next_pos := (pos + 8) + ssz
    ((lz4_checked_flag_set_p_typed flags 4 = true ∨ end_ - pos < 8 ∨ ssz > end_ - (pos + 8)) →
      lz4_checked_validate_skip_frame_typed buf pos end_ flags mt =
        lz4_checked_meta_fail_typed mt (-9)) ∧
    (lz4_checked_flag_set_p_typed flags 4 = false → end_ - pos ≥ 8 → ssz ≤ end_ - (pos + 8) →
     next_pos < end_ → lz4_checked_flag_set_p_typed flags 1 = false →
      lz4_checked_validate_skip_frame_typed buf pos end_ flags mt =
        lz4_checked_meta_fail_typed mt (-11)) ∧
    (lz4_checked_flag_set_p_typed flags 4 = false → end_ - pos ≥ 8 → ssz ≤ end_ - (pos + 8) →
     (next_pos ≥ end_ ∨ lz4_checked_flag_set_p_typed flags 1 = true) →
      lz4_checked_validate_skip_frame_typed buf pos end_ flags mt =
        lz4_checked_meta_write_typed mt next_pos 0 0 0 0 (-1) 0 0 next_pos 0) := by
  intro ssz next_pos
  refine ⟨?_, ?_, ?_⟩
  · intro hbad
    unfold lz4_checked_validate_skip_frame_typed; dsimp only
    rcases hbad with hf | hlt8 | hgt
    · rw [dite_eq_left hf]
    · by_cases hf : lz4_checked_flag_set_p_typed flags 4 = true
      · rw [dite_eq_left hf]
      · rw [dite_eq_right hf, dite_eq_left hlt8]
    · by_cases hf : lz4_checked_flag_set_p_typed flags 4 = true
      · rw [dite_eq_left hf]
      · rw [dite_eq_right hf]
        by_cases hlt8 : end_ - pos < 8
        · rw [dite_eq_left hlt8]
        · rw [dite_eq_right hlt8, dite_eq_left hgt]
  · intro hnf4 hge8 hle hlt hnf1
    unfold lz4_checked_validate_skip_frame_typed; dsimp only
    have htr : (if _h : next_pos < end_ then !lz4_checked_flag_set_p_typed flags 1 else false) = true := by
      rw [dite_eq_left hlt, hnf1]; rfl
    rw [dite_eq_right (by rw [hnf4]; decide),
        dite_eq_right (show ¬ (end_ - pos < 8) by omega),
        dite_eq_right (show ¬ (ssz > end_ - (pos + 8)) by omega),
        dite_eq_left htr]
  · intro hnf4 hge8 hle hok
    unfold lz4_checked_validate_skip_frame_typed; dsimp only
    have htr : ¬ ((if _h : next_pos < end_ then !lz4_checked_flag_set_p_typed flags 1 else false) = true) := by
      rcases hok with hge | hf1
      · rw [dite_eq_right (show ¬ (next_pos < end_) by omega)]; decide
      · by_cases hlt : next_pos < end_
        · rw [dite_eq_left hlt, hf1]; decide
        · rw [dite_eq_right hlt]; decide
    rw [dite_eq_right (by rw [hnf4]; decide),
        dite_eq_right (show ¬ (end_ - pos < 8) by omega),
        dite_eq_right (show ¬ (ssz > end_ - (pos + 8)) by omega),
        dite_eq_right htr]

/-- Universal Theorem 15: uncompressed `Content_Checksum` mismatch (`-10`), trailing bytes
    without `FLAG-ALLOW-TRAILING` (`-11`), and clean `meta-write` finalization in
    `finish-frame-into`. -/
theorem lz4_content_checksum_and_trailing_universal
    (buf mt : List Int) (first_blk bp end_ flags flg bmax has_csize csize has_ccksum has_dict
      bcount total_dec : Int) (all_uncomp : Bool) :
    let need_ck : Int := if _h : has_ccksum = 1 then 4 else 0
    (end_ - bp ≥ need_ck → ∀ hge_fb : bp ≥ first_blk,
     (has_csize = 1 → total_dec = csize) →
     has_ccksum = 1 → all_uncomp = true →
     lz4_checked_get_le32_typed buf bp ≠
       lz4_checked_xxh_uncomp_chain_typed buf first_blk 0 0 bp (!(decide (aFxAndInt flg 16 = 0)))
         total_dec 606290984 2246822519 0 1640531535 0 0 0 0 0 (bp - first_blk + 1) (by omega) →
      lz4_checked_finish_frame_into_typed buf first_blk bp end_ flags flg bmax has_csize csize
        has_ccksum has_dict bcount total_dec all_uncomp mt =
        lz4_checked_meta_fail_typed mt (-10)) ∧
    (end_ - bp ≥ need_ck → ∀ hge_fb : bp ≥ first_blk,
     (has_csize = 1 → total_dec = csize) →
     (has_ccksum = 1 → all_uncomp = true →
       lz4_checked_get_le32_typed buf bp =
         lz4_checked_xxh_uncomp_chain_typed buf first_blk 0 0 bp (!(decide (aFxAndInt flg 16 = 0)))
           total_dec 606290984 2246822519 0 1640531535 0 0 0 0 0 (bp - first_blk + 1) (by omega)) →
     bp + need_ck < end_ → lz4_checked_flag_set_p_typed flags 1 = false →
      lz4_checked_finish_frame_into_typed buf first_blk bp end_ flags flg bmax has_csize csize
        has_ccksum has_dict bcount total_dec all_uncomp mt =
        lz4_checked_meta_fail_typed mt (-11)) ∧
    (end_ - bp ≥ need_ck → ∀ hge_fb : bp ≥ first_blk,
     (has_csize = 1 → total_dec = csize) →
     (has_ccksum = 1 → all_uncomp = true →
       lz4_checked_get_le32_typed buf bp =
         lz4_checked_xxh_uncomp_chain_typed buf first_blk 0 0 bp (!(decide (aFxAndInt flg 16 = 0)))
           total_dec 606290984 2246822519 0 1640531535 0 0 0 0 0 (bp - first_blk + 1) (by omega)) →
     (bp + need_ck ≥ end_ ∨ lz4_checked_flag_set_p_typed flags 1 = true) →
      lz4_checked_finish_frame_into_typed buf first_blk bp end_ flags flg bmax has_csize csize
        has_ccksum has_dict bcount total_dec all_uncomp mt =
        lz4_checked_meta_write_typed mt (bp + need_ck) bmax bcount total_dec has_csize
          (if _h : has_csize = 1 then csize else -1) has_ccksum has_dict (bp + need_ck) flg) := by
  intro need_ck
  refine ⟨?_, ?_, ?_⟩
  · intro hge_ck hge_fb hcs hck huncomp hne
    unfold lz4_checked_finish_frame_into_typed; dsimp only
    have hcs_f : ¬ (((decide (has_csize = 1)) && (!(decide (total_dec = csize)))) = true) := by
      simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]
      intro ⟨h1, h2⟩; exact h2 (hcs h1)
    rw [dite_eq_right (show ¬ (end_ - bp < need_ck) by omega),
        dite_eq_right (show ¬ (bp < first_blk) by omega),
        dite_eq_right hcs_f]
    have hbad : (if _h_1 : has_ccksum = 1 then if _h_2 : all_uncomp = true then
        !(decide (lz4_checked_get_le32_typed buf bp =
          lz4_checked_xxh_uncomp_chain_typed buf first_blk 0 0 bp (!(decide (aFxAndInt flg 16 = 0)))
            total_dec 606290984 2246822519 0 1640531535 0 0 0 0 0 (bp - first_blk + 1) (by omega)))
        else false else false) = true := by
      rw [dite_eq_left hck, dite_eq_left huncomp]
      simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hne
    rw [dite_eq_left hbad]
  · intro hge_ck hge_fb hcs hck_ok hlt hnf1
    unfold lz4_checked_finish_frame_into_typed; dsimp only
    have hcs_f : ¬ (((decide (has_csize = 1)) && (!(decide (total_dec = csize)))) = true) := by
      simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]
      intro ⟨h1, h2⟩; exact h2 (hcs h1)
    have hck_f : ¬ ((if _h_1 : has_ccksum = 1 then if _h_2 : all_uncomp = true then
        !(decide (lz4_checked_get_le32_typed buf bp =
          lz4_checked_xxh_uncomp_chain_typed buf first_blk 0 0 bp (!(decide (aFxAndInt flg 16 = 0)))
            total_dec 606290984 2246822519 0 1640531535 0 0 0 0 0 (bp - first_blk + 1) (by omega)))
        else false else false) = true) := by
      by_cases h1 : has_ccksum = 1
      · rw [dite_eq_left h1]
        by_cases h2 : all_uncomp = true
        · rw [dite_eq_left h2, hck_ok h1 h2]; simp
        · rw [dite_eq_right h2]; simp
      · rw [dite_eq_right h1]; simp
    have htr : (if _h : bp + need_ck < end_ then !lz4_checked_flag_set_p_typed flags 1 else false) = true := by
      rw [dite_eq_left hlt, hnf1]; rfl
    rw [dite_eq_right (show ¬ (end_ - bp < need_ck) by omega),
        dite_eq_right (show ¬ (bp < first_blk) by omega),
        dite_eq_right hcs_f, dite_eq_right hck_f, dite_eq_left htr]
  · intro hge_ck hge_fb hcs hck_ok htrail
    unfold lz4_checked_finish_frame_into_typed; dsimp only
    have hcs_f : ¬ (((decide (has_csize = 1)) && (!(decide (total_dec = csize)))) = true) := by
      simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]
      intro ⟨h1, h2⟩; exact h2 (hcs h1)
    have hck_f : ¬ ((if _h_1 : has_ccksum = 1 then if _h_2 : all_uncomp = true then
        !(decide (lz4_checked_get_le32_typed buf bp =
          lz4_checked_xxh_uncomp_chain_typed buf first_blk 0 0 bp (!(decide (aFxAndInt flg 16 = 0)))
            total_dec 606290984 2246822519 0 1640531535 0 0 0 0 0 (bp - first_blk + 1) (by omega)))
        else false else false) = true) := by
      by_cases h1 : has_ccksum = 1
      · rw [dite_eq_left h1]
        by_cases h2 : all_uncomp = true
        · rw [dite_eq_left h2, hck_ok h1 h2]; simp
        · rw [dite_eq_right h2]; simp
      · rw [dite_eq_right h1]; simp
    have htr : ¬ ((if _h : bp + need_ck < end_ then !lz4_checked_flag_set_p_typed flags 1 else false) = true) := by
      rcases htrail with hge | hf1
      · rw [dite_eq_right (show ¬ (bp + need_ck < end_) by omega)]; decide
      · by_cases hlt : bp + need_ck < end_
        · rw [dite_eq_left hlt, hf1]; decide
        · rw [dite_eq_right hlt]; decide
    rw [dite_eq_right (show ¬ (end_ - bp < need_ck) by omega),
        dite_eq_right (show ¬ (bp < first_blk) by omega),
        dite_eq_right hcs_f, dite_eq_right hck_f, dite_eq_right htr]

/-! ### Private Structural Hygiene & Meta-Independence Lemmas for Theorems 16 & 17 -/

private theorem finish_frame_form
    (buf mt : List Int) (first_blk bp end_ flags flg bmax has_csize csize has_ccksum has_dict
      bcount total_dec : Int) (all_uncomp : Bool)
    (hbp : bp > 0) :
    (∃ e, e < 0 ∧
      lz4_checked_finish_frame_into_typed buf first_blk bp end_ flags flg bmax has_csize csize
        has_ccksum has_dict bcount total_dec all_uncomp mt =
      lz4_checked_meta_fail_typed mt e) ∨
    (∃ s0 s1 s2 s3 s4 s5 s6 s7 s8 s9, s0 > 0 ∧
      lz4_checked_finish_frame_into_typed buf first_blk bp end_ flags flg bmax has_csize csize
        has_ccksum has_dict bcount total_dec all_uncomp mt =
      lz4_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) := by
  unfold lz4_checked_finish_frame_into_typed; dsimp only
  by_cases h1 : end_ - bp < (if _h : has_ccksum = 1 then 4 else 0)
  · rw [dite_eq_left h1]; exact Or.inl ⟨-6, by omega, rfl⟩
  · rw [dite_eq_right h1]
    by_cases h2 : bp < first_blk
    · rw [dite_eq_left h2]; exact Or.inl ⟨-6, by omega, rfl⟩
    · rw [dite_eq_right h2]
      by_cases h3 : ((decide (has_csize = 1)) && (!(decide (total_dec = csize)))) = true
      · rw [dite_eq_left h3]; exact Or.inl ⟨-8, by omega, rfl⟩
      · rw [dite_eq_right h3]
        by_cases h4 : (if _h_1 : has_ccksum = 1 then if _h_2 : all_uncomp = true then
            !(decide (lz4_checked_get_le32_typed buf bp =
              lz4_checked_xxh_uncomp_chain_typed buf first_blk 0 0 bp (!(decide (aFxAndInt flg 16 = 0)))
                total_dec 606290984 2246822519 0 1640531535 0 0 0 0 0 (bp - first_blk + 1) (by omega)))
            else false else false) = true
        · rw [dite_eq_left h4]; exact Or.inl ⟨-10, by omega, rfl⟩
        · rw [dite_eq_right h4]
          by_cases h5 : (if _h : bp + (if _h : has_ccksum = 1 then 4 else 0) < end_ then !lz4_checked_flag_set_p_typed flags 1 else false) = true
          · rw [dite_eq_left h5]; exact Or.inl ⟨-11, by omega, rfl⟩
          · rw [dite_eq_right h5]
            refine Or.inr ⟨bp + (if _h : has_ccksum = 1 then 4 else 0), bmax, bcount, total_dec, has_csize,
              (if _h : has_csize = 1 then csize else -1), has_ccksum, has_dict,
              bp + (if _h : has_ccksum = 1 then 4 else 0), flg, ?_, rfl⟩
            by_cases hc : has_ccksum = 1
            · rw [dite_eq_left hc]; omega
            · rw [dite_eq_right hc]; omega

private theorem aFxAndInt_u31_nonneg (v : Int) : 0 ≤ aFxAndInt v 2147483647 := by
  unfold aFxAndInt aFxWrap aFxModVal aFxHalf
  have h1 : (Int.emod 2147483647 2305843009213693952).toNat = 2147483647 := by decide
  have hle : (Int.emod v 2305843009213693952).toNat &&&
             (Int.emod 2147483647 2305843009213693952).toNat ≤ 2147483647 := by
    rw [h1]; exact Nat.and_le_right
  rw [Int.ofNat_eq_natCast]
  have hm : Int.emod (((Int.emod v 2305843009213693952).toNat &&&
                       (Int.emod 2147483647 2305843009213693952).toNat : Nat) : Int)
      2305843009213693952 =
      (((Int.emod v 2305843009213693952).toNat &&&
        (Int.emod 2147483647 2305843009213693952).toNat : Nat) : Int) :=
    Int.emod_eq_of_lt (by omega) (by omega)
  dsimp only; rw [hm]; split <;> omega

private theorem scan_blocks_form
    (buf : List Int) (first_blk cur end_ flags flg bmax has_csize csize has_ccksum has_dict
      max_out max_blks bcount total_dec : Int) (all_uncomp : Bool) (mt : List Int) (rem : Int)
    (hrem : rem ≥ 0) (hcur : cur ≥ 0) :
    (∃ e, e < 0 ∧
      lz4_checked_scan_blocks_into_typed buf first_blk cur end_ flags flg bmax has_csize csize
        has_ccksum has_dict max_out max_blks bcount total_dec all_uncomp mt rem hrem =
      lz4_checked_meta_fail_typed mt e) ∨
    (∃ s0 s1 s2 s3 s4 s5 s6 s7 s8 s9, s0 > 0 ∧
      lz4_checked_scan_blocks_into_typed buf first_blk cur end_ flags flg bmax has_csize csize
        has_ccksum has_dict max_out max_blks bcount total_dec all_uncomp mt rem hrem =
      lz4_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) := by
  fun_induction lz4_checked_scan_blocks_into_typed buf first_blk cur end_ flags flg bmax has_csize
      csize has_ccksum has_dict max_out max_blks bcount total_dec all_uncomp mt rem hrem
  · exact Or.inl ⟨-6, by omega, rfl⟩
  · exact Or.inl ⟨-6, by omega, rfl⟩
  · exact finish_frame_form _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ (by omega)
  · rename_i hneg; exact Or.inl ⟨_, hneg, rfl⟩
  · rename_i word1 _ _ _ _ _ _ _ _ ih
    have hbsz_nn := aFxAndInt_u31_nonneg word1
    have hbck_nn : 0 ≤ (if _h : aFxAndInt flg 16 = 0 then (0 : Int) else 4) := by
      split <;> omega
    exact ih (by omega)

private theorem validate_frame_into_form
    (buf mt : List Int) (pos end_ flags max_out max_blks : Int) :
    (∃ e, e < 0 ∧
      lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt =
      lz4_checked_meta_fail_typed mt e) ∨
    (∃ s0 s1 s2 s3 s4 s5 s6 s7 s8 s9, s0 > 0 ∧
      lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt =
      lz4_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) := by
  unfold lz4_checked_lz4_validate_frame_into_typed; dsimp only
  by_cases hmt : aI64VecLenTyped mt < 10
  · rw [dite_eq_left hmt]; exact Or.inl ⟨-1, by omega, rfl⟩
  · rw [dite_eq_right hmt]
    by_cases hbad : (if _h : (!lz4_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
        else if _h : (!lz4_checked_lz4_flags_valid_p_typed flags) = true then true
        else if _h : max_out < 0 then true
        else decide (max_blks < 0)) = true
    · rw [dite_eq_left hbad]; exact Or.inl ⟨-1, by omega, rfl⟩
    · rw [dite_eq_right hbad]
      have hpos_nn : 0 ≤ pos := by
        by_cases hcb : lz4_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true
        · unfold lz4_checked_check_bounds_typed at hcb
          simp only [Bool.and_eq_true, decide_eq_true_eq] at hcb; omega
        · exfalso; apply hbad; rw [dite_eq_left (by simp only [Bool.not_eq_true']; exact Bool.eq_false_iff.mpr hcb)]
      by_cases hlt4 : end_ - pos < 4
      · rw [dite_eq_left hlt4]; exact Or.inl ⟨-2, by omega, rfl⟩
      · rw [dite_eq_right hlt4]
        by_cases hstd : lz4_checked_get_le32_typed buf pos = 407708164
        · rw [dite_eq_left hstd]
          unfold lz4_checked_validate_std_frame_typed; dsimp only
          by_cases hlt7 : end_ - pos < 7
          · rw [dite_eq_left hlt7]; exact Or.inl ⟨-2, by omega, rfl⟩
          · rw [dite_eq_right hlt7]
            by_cases h3 : ((!(decide (aFxAndInt (lz4_checked_get_u8_typed buf (pos + 4)) 194 = 64))) ||
                           (decide (lz4_checked_bd_max_bytes_typed (lz4_checked_get_u8_typed buf (pos + 5)) = 0))) = true
            · rw [dite_eq_left h3]; exact Or.inl ⟨-3, by omega, rfl⟩
            · rw [dite_eq_right h3]
              let flg := lz4_checked_get_u8_typed buf (pos + 4)
              let has_csize : Int := if _h : aFxAndInt flg 8 = 0 then 0 else 1
              let has_dict : Int := if _h : aFxAndInt flg 1 = 0 then 0 else 1
              let hc_pos := ((pos + 6) + (if _h : has_csize = 1 then 8 else 0)) + (if _h : has_dict = 1 then 4 else 0)
              by_cases h4a : hc_pos ≥ end_
              · rw [dite_eq_left h4a]; exact Or.inl ⟨-4, by omega, rfl⟩
              · rw [dite_eq_right h4a]
                by_cases h4b : (if _h : has_dict = 1 then lz4_checked_flag_set_p_typed flags 2 else false) = true
                · rw [dite_eq_left h4b]; exact Or.inl ⟨-4, by omega, rfl⟩
                · rw [dite_eq_right h4b]
                  by_cases h4c : (if _h : has_csize = 1 then decide (lz4_checked_get_le32_typed buf (pos + 6 + 4) ≥ 268435456) else false) = true
                  · rw [dite_eq_left h4c]; exact Or.inl ⟨-4, by omega, rfl⟩
                  · rw [dite_eq_right h4c]
                    let csize : Int := if _h : has_csize = 1 then
                      lz4_checked_get_le32_typed buf (pos + 6) + lz4_checked_get_le32_typed buf (pos + 6 + 4) * 4294967296 else -1
                    by_cases h4d : ((decide (has_csize = 1)) && (decide (csize > max_out))) = true
                    · rw [dite_eq_left h4d]; exact Or.inl ⟨-4, by omega, rfl⟩
                    · rw [dite_eq_right h4d]
                      by_cases h5 : (!(decide (aFxAndInt (aFxShrInt (lz4_checked_lz4_xxh32_typed buf (pos + 4) (hc_pos - (pos + 4))) 8) 255 = lz4_checked_get_u8_typed buf hc_pos))) = true
                      · rw [dite_eq_left h5]; exact Or.inl ⟨-5, by omega, rfl⟩
                      · rw [dite_eq_right h5]
                        have hhc_nn : hc_pos + 1 ≥ 0 := by
                          dsimp only [hc_pos]
                          have h1 : 0 ≤ (if _h : has_csize = 1 then (8 : Int) else 0) := by split <;> omega
                          have h2 : 0 ≤ (if _h : has_dict = 1 then (4 : Int) else 0) := by split <;> omega
                          omega
                        exact scan_blocks_form _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ hhc_nn
        · rw [dite_eq_right hstd]
          by_cases hskip : aFxAndInt (lz4_checked_get_le32_typed buf pos) 4294967280 = 407710288
          · rw [dite_eq_left hskip]
            unfold lz4_checked_validate_skip_frame_typed; dsimp only
            by_cases hf4 : lz4_checked_flag_set_p_typed flags 4 = true
            · rw [dite_eq_left hf4]; exact Or.inl ⟨-9, by omega, rfl⟩
            · rw [dite_eq_right hf4]
              by_cases hlt8 : end_ - pos < 8
              · rw [dite_eq_left hlt8]; exact Or.inl ⟨-9, by omega, rfl⟩
              · rw [dite_eq_right hlt8]
                by_cases hgt : lz4_checked_get_le32_typed buf (pos + 4) > end_ - (pos + 8)
                · rw [dite_eq_left hgt]; exact Or.inl ⟨-9, by omega, rfl⟩
                · rw [dite_eq_right hgt]
                  by_cases htr : (if _h : (pos + 8) + lz4_checked_get_le32_typed buf (pos + 4) < end_ then !lz4_checked_flag_set_p_typed flags 1 else false) = true
                  · rw [dite_eq_left htr]; exact Or.inl ⟨-11, by omega, rfl⟩
                  · rw [dite_eq_right htr]
                    have hssz := get_le32_bounds buf (pos + 4)
                    exact Or.inr ⟨(pos + 8) + lz4_checked_get_le32_typed buf (pos + 4), 0, 0, 0, 0, -1, 0, 0,
                      (pos + 8) + lz4_checked_get_le32_typed buf (pos + 4), 0, by omega, rfl⟩
          · rw [dite_eq_right hskip]; exact Or.inl ⟨-2, by omega, rfl⟩

private theorem finish_frame_rc_indep
    (buf : List Int) (first_blk bp end_ flags flg bmax has_csize csize has_ccksum has_dict
      bcount total_dec : Int) (all_uncomp : Bool) (mt1 mt2 : List Int)
    (hm1 : 10 ≤ aI64VecLenTyped mt1) (hm2 : 10 ≤ aI64VecLenTyped mt2) :
    lz4_checked_lz4_meta_rc_typed
      (lz4_checked_finish_frame_into_typed buf first_blk bp end_ flags flg bmax has_csize csize
        has_ccksum has_dict bcount total_dec all_uncomp mt1) =
    lz4_checked_lz4_meta_rc_typed
      (lz4_checked_finish_frame_into_typed buf first_blk bp end_ flags flg bmax has_csize csize
        has_ccksum has_dict bcount total_dec all_uncomp mt2) := by
  unfold lz4_checked_finish_frame_into_typed; dsimp only
  by_cases h1 : end_ - bp < (if _h : has_ccksum = 1 then 4 else 0)
  · rw [dite_eq_left h1, dite_eq_left h1, meta_fail_rc_typed _ _ hm1, meta_fail_rc_typed _ _ hm2]
  · rw [dite_eq_right h1, dite_eq_right h1]
    by_cases h2 : bp < first_blk
    · rw [dite_eq_left h2, dite_eq_left h2, meta_fail_rc_typed _ _ hm1, meta_fail_rc_typed _ _ hm2]
    · rw [dite_eq_right h2, dite_eq_right h2]
      by_cases h3 : ((decide (has_csize = 1)) && (!(decide (total_dec = csize)))) = true
      · rw [dite_eq_left h3, dite_eq_left h3, meta_fail_rc_typed _ _ hm1, meta_fail_rc_typed _ _ hm2]
      · rw [dite_eq_right h3, dite_eq_right h3]
        by_cases h4 : (if _h_1 : has_ccksum = 1 then if _h_2 : all_uncomp = true then
            !(decide (lz4_checked_get_le32_typed buf bp =
              lz4_checked_xxh_uncomp_chain_typed buf first_blk 0 0 bp (!(decide (aFxAndInt flg 16 = 0)))
                total_dec 606290984 2246822519 0 1640531535 0 0 0 0 0 (bp - first_blk + 1) (by omega)))
            else false else false) = true
        · rw [dite_eq_left h4, dite_eq_left h4, meta_fail_rc_typed _ _ hm1, meta_fail_rc_typed _ _ hm2]
        · rw [dite_eq_right h4, dite_eq_right h4]
          by_cases h5 : (if _h : bp + (if _h : has_ccksum = 1 then 4 else 0) < end_ then !lz4_checked_flag_set_p_typed flags 1 else false) = true
          · rw [dite_eq_left h5, dite_eq_left h5, meta_fail_rc_typed _ _ hm1, meta_fail_rc_typed _ _ hm2]
          · rw [dite_eq_right h5, dite_eq_right h5, meta_write_rc _ hm1, meta_write_rc _ hm2]

private theorem scan_blocks_rc_indep
    (buf : List Int) (first_blk cur end_ flags flg bmax has_csize csize has_ccksum has_dict
      max_out max_blks bcount total_dec : Int) (all_uncomp : Bool)
    (mt1 mt2 : List Int) (rem : Int) (hrem : rem ≥ 0)
    (hm1 : 10 ≤ aI64VecLenTyped mt1) (hm2 : 10 ≤ aI64VecLenTyped mt2) :
    lz4_checked_lz4_meta_rc_typed
      (lz4_checked_scan_blocks_into_typed buf first_blk cur end_ flags flg bmax has_csize csize
        has_ccksum has_dict max_out max_blks bcount total_dec all_uncomp mt1 rem hrem) =
    lz4_checked_lz4_meta_rc_typed
      (lz4_checked_scan_blocks_into_typed buf first_blk cur end_ flags flg bmax has_csize csize
        has_ccksum has_dict max_out max_blks bcount total_dec all_uncomp mt2 rem hrem) := by
  fun_induction lz4_checked_scan_blocks_into_typed buf first_blk cur end_ flags flg bmax has_csize
      csize has_ccksum has_dict max_out max_blks bcount total_dec all_uncomp mt1 rem hrem
  · rename_i hlt
    unfold lz4_checked_scan_blocks_into_typed; rw [dite_eq_left hlt]
    rw [meta_fail_rc_typed _ _ hm1, meta_fail_rc_typed _ _ hm2]
  · rename_i hge hrem0
    unfold lz4_checked_scan_blocks_into_typed; rw [dite_eq_right hge, dite_eq_left hrem0]
    rw [meta_fail_rc_typed _ _ hm1, meta_fail_rc_typed _ _ hm2]
  · rename_i hge hpos _ _ _ _ hzero
    unfold lz4_checked_scan_blocks_into_typed; dsimp only
    rw [dite_eq_right hge, dite_eq_right hpos, dite_eq_left hzero]
    exact finish_frame_rc_indep _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ hm1 hm2
  · rename_i hge hpos _ _ _ _ hnz _ hneg
    unfold lz4_checked_scan_blocks_into_typed; dsimp only
    rw [dite_eq_right hge, dite_eq_right hpos, dite_eq_right hnz, dite_eq_left hneg]
    rw [meta_fail_rc_typed _ _ hm1, meta_fail_rc_typed _ _ hm2]
  · rename_i hge hpos _ _ _ _ hnz _ hnn _ _ _ _ ih
    conv => rhs; arg 1; unfold lz4_checked_scan_blocks_into_typed
    dsimp only
    rw [dite_eq_right hge, dite_eq_right hpos, dite_eq_right hnz, dite_eq_right hnn]
    exact ih

/-- Universal Theorem 16: `lz4-validate-frame-into` preserves `len(meta)` unconditionally,
    clears all available slots to `-1` when `len(meta) < 10`, and on any error (`rc <= 0`)
    with `len(meta) >= 10` clears all stale slots `1..9` to `-1`. -/
theorem lz4_validate_into_error_hygiene_universal
    (buf mt : List Int) (pos end_ flags max_out max_blks : Int) :
    let res := lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt
    aI64VecLenTyped res = aI64VecLenTyped mt ∧
    (aI64VecLenTyped mt < 10 →
      lz4_checked_lz4_meta_rc_typed res = -1 ∧
      ∀ j : Int, 0 ≤ j → j < aI64VecLenTyped mt → aI64VecRefTyped res j = -1) ∧
    (10 ≤ aI64VecLenTyped mt → lz4_checked_lz4_meta_rc_typed res ≤ 0 →
      lz4_checked_lz4_meta_rc_typed res < 0 ∧
      aI64VecRefTyped res 0 = lz4_checked_lz4_meta_rc_typed res ∧
      ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1) := by
  dsimp only
  rcases validate_frame_into_form buf mt pos end_ flags max_out max_blks with
    ⟨e, he, hfail⟩ | ⟨s0, s1, s2, s3, s4, s5, s6, s7, s8, s9, hs0, hok⟩
  · refine ⟨?_, ?_, ?_⟩
    · rw [hfail]; unfold lz4_checked_meta_fail_typed; exact meta_write_len mt _ _ _ _ _ _ _ _ _ _
    · intro hlt
      refine ⟨?_, fun j hj0 hj1 => ?_⟩
      · unfold lz4_checked_lz4_meta_rc_typed
        rw [hfail]; unfold lz4_checked_meta_fail_typed; rw [meta_write_len]; rw [dite_eq_left hlt]
      · rw [hfail]; unfold lz4_checked_meta_fail_typed
        exact meta_write_short_ref mt hlt _ _ _ _ _ _ _ _ _ _ j hj0 hj1
    · intro hge _
      rw [hfail, meta_fail_rc_typed mt e hge]
      refine ⟨he, ?_, fun j hj1 hj10 => ?_⟩
      · unfold lz4_checked_meta_fail_typed
        rw [meta_write_ref mt hge _ _ _ _ _ _ _ _ _ _ 0 (by omega) (by omega)]; rfl
      · unfold lz4_checked_meta_fail_typed
        rw [meta_write_ref mt hge _ _ _ _ _ _ _ _ _ _ j (by omega) hj10]
        simp only [show j ≠ 0 by omega, ↓reduceIte]; repeat (first | rfl | split)
  · refine ⟨?_, ?_, ?_⟩
    · rw [hok]; exact meta_write_len mt _ _ _ _ _ _ _ _ _ _
    · intro hlt
      refine ⟨?_, fun j hj0 hj1 => ?_⟩
      · unfold lz4_checked_lz4_meta_rc_typed
        rw [hok, meta_write_len, dite_eq_left hlt]
      · rw [hok]; exact meta_write_short_ref mt hlt _ _ _ _ _ _ _ _ _ _ j hj0 hj1
    · intro hge hle0
      rw [hok, meta_write_rc mt hge] at hle0
      omega

/-- Universal Theorem 17: `lz4-valid?` returns `true` iff `lz4-validate-frame > 0`, and for any
    reusable `meta` (`len >= 10`), `lz4-meta-rc (lz4-validate-frame-into ... meta)` equals
    `lz4-validate-frame` independently of stale `meta` contents. -/
theorem lz4_valid_iff_rc_pos_universal
    (buf mt : List Int) (pos end_ flags max_out max_blks : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    (lz4_checked_lz4_meta_rc_typed
      (lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt) =
     lz4_checked_lz4_validate_frame_typed buf pos end_ flags max_out max_blks) ∧
    (lz4_checked_lz4_valid_p_typed buf pos end_ flags max_out max_blks = true ↔
     lz4_checked_lz4_validate_frame_typed buf pos end_ flags max_out max_blks > 0) ∧
    (lz4_checked_lz4_valid_p_typed buf pos end_ flags max_out max_blks = true ↔
     lz4_checked_lz4_meta_rc_typed
       (lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt) > 0) := by
  have hnew_len : 10 ≤ aI64VecLenTyped lz4_checked_lz4_meta_new_typed := by decide
  have hind : lz4_checked_lz4_meta_rc_typed
      (lz4_checked_lz4_validate_frame_into_typed buf pos end_ flags max_out max_blks mt) =
      lz4_checked_lz4_validate_frame_typed buf pos end_ flags max_out max_blks := by
    unfold lz4_checked_lz4_validate_frame_typed lz4_checked_lz4_validate_frame_into_typed; dsimp only
    rw [dite_eq_right (show ¬ (aI64VecLenTyped mt < 10) by omega),
        dite_eq_right (show ¬ (aI64VecLenTyped lz4_checked_lz4_meta_new_typed < 10) by omega)]
    by_cases hbad : (if _h : (!lz4_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
        else if _h : (!lz4_checked_lz4_flags_valid_p_typed flags) = true then true
        else if _h : max_out < 0 then true
        else decide (max_blks < 0)) = true
    · rw [dite_eq_left hbad, dite_eq_left hbad, meta_fail_rc_typed _ _ hmt, meta_fail_rc_typed _ _ hnew_len]
    · rw [dite_eq_right hbad, dite_eq_right hbad]
      by_cases hlt4 : end_ - pos < 4
      · rw [dite_eq_left hlt4, dite_eq_left hlt4, meta_fail_rc_typed _ _ hmt, meta_fail_rc_typed _ _ hnew_len]
      · rw [dite_eq_right hlt4, dite_eq_right hlt4]
        by_cases hstd : lz4_checked_get_le32_typed buf pos = 407708164
        · rw [dite_eq_left hstd, dite_eq_left hstd]
          unfold lz4_checked_validate_std_frame_typed; dsimp only
          by_cases hlt7 : end_ - pos < 7
          · rw [dite_eq_left hlt7, dite_eq_left hlt7, meta_fail_rc_typed _ _ hmt, meta_fail_rc_typed _ _ hnew_len]
          · rw [dite_eq_right hlt7, dite_eq_right hlt7]
            by_cases h3 : ((!(decide (aFxAndInt (lz4_checked_get_u8_typed buf (pos + 4)) 194 = 64))) ||
                           (decide (lz4_checked_bd_max_bytes_typed (lz4_checked_get_u8_typed buf (pos + 5)) = 0))) = true
            · rw [dite_eq_left h3, dite_eq_left h3, meta_fail_rc_typed _ _ hmt, meta_fail_rc_typed _ _ hnew_len]
            · rw [dite_eq_right h3, dite_eq_right h3]
              let flg := lz4_checked_get_u8_typed buf (pos + 4)
              let has_csize : Int := if _h : aFxAndInt flg 8 = 0 then 0 else 1
              let has_dict : Int := if _h : aFxAndInt flg 1 = 0 then 0 else 1
              let hc_pos := ((pos + 6) + (if _h : has_csize = 1 then 8 else 0)) + (if _h : has_dict = 1 then 4 else 0)
              by_cases h4a : hc_pos ≥ end_
              · rw [dite_eq_left h4a, dite_eq_left h4a, meta_fail_rc_typed _ _ hmt, meta_fail_rc_typed _ _ hnew_len]
              · rw [dite_eq_right h4a, dite_eq_right h4a]
                by_cases h4b : (if _h : has_dict = 1 then lz4_checked_flag_set_p_typed flags 2 else false) = true
                · rw [dite_eq_left h4b, dite_eq_left h4b, meta_fail_rc_typed _ _ hmt, meta_fail_rc_typed _ _ hnew_len]
                · rw [dite_eq_right h4b, dite_eq_right h4b]
                  by_cases h4c : (if _h : has_csize = 1 then decide (lz4_checked_get_le32_typed buf (pos + 6 + 4) ≥ 268435456) else false) = true
                  · rw [dite_eq_left h4c, dite_eq_left h4c, meta_fail_rc_typed _ _ hmt, meta_fail_rc_typed _ _ hnew_len]
                  · rw [dite_eq_right h4c, dite_eq_right h4c]
                    let csize : Int := if _h : has_csize = 1 then
                      lz4_checked_get_le32_typed buf (pos + 6) + lz4_checked_get_le32_typed buf (pos + 6 + 4) * 4294967296 else -1
                    by_cases h4d : ((decide (has_csize = 1)) && (decide (csize > max_out))) = true
                    · rw [dite_eq_left h4d, dite_eq_left h4d, meta_fail_rc_typed _ _ hmt, meta_fail_rc_typed _ _ hnew_len]
                    · rw [dite_eq_right h4d, dite_eq_right h4d]
                      by_cases h5 : (!(decide (aFxAndInt (aFxShrInt (lz4_checked_lz4_xxh32_typed buf (pos + 4) (hc_pos - (pos + 4))) 8) 255 = lz4_checked_get_u8_typed buf hc_pos))) = true
                      · rw [dite_eq_left h5, dite_eq_left h5, meta_fail_rc_typed _ _ hmt, meta_fail_rc_typed _ _ hnew_len]
                      · rw [dite_eq_right h5, dite_eq_right h5]
                        exact scan_blocks_rc_indep _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ hmt hnew_len
        · rw [dite_eq_right hstd, dite_eq_right hstd]
          by_cases hskip : aFxAndInt (lz4_checked_get_le32_typed buf pos) 4294967280 = 407710288
          · rw [dite_eq_left hskip, dite_eq_left hskip]
            unfold lz4_checked_validate_skip_frame_typed; dsimp only
            by_cases hf4 : lz4_checked_flag_set_p_typed flags 4 = true
            · rw [dite_eq_left hf4, dite_eq_left hf4, meta_fail_rc_typed _ _ hmt, meta_fail_rc_typed _ _ hnew_len]
            · rw [dite_eq_right hf4, dite_eq_right hf4]
              by_cases hlt8 : end_ - pos < 8
              · rw [dite_eq_left hlt8, dite_eq_left hlt8, meta_fail_rc_typed _ _ hmt, meta_fail_rc_typed _ _ hnew_len]
              · rw [dite_eq_right hlt8, dite_eq_right hlt8]
                by_cases hgt : lz4_checked_get_le32_typed buf (pos + 4) > end_ - (pos + 8)
                · rw [dite_eq_left hgt, dite_eq_left hgt, meta_fail_rc_typed _ _ hmt, meta_fail_rc_typed _ _ hnew_len]
                · rw [dite_eq_right hgt, dite_eq_right hgt]
                  by_cases htr : (if _h : (pos + 8) + lz4_checked_get_le32_typed buf (pos + 4) < end_ then !lz4_checked_flag_set_p_typed flags 1 else false) = true
                  · rw [dite_eq_left htr, dite_eq_left htr, meta_fail_rc_typed _ _ hmt, meta_fail_rc_typed _ _ hnew_len]
                  · rw [dite_eq_right htr, dite_eq_right htr, meta_write_rc _ hmt, meta_write_rc _ hnew_len]
          · rw [dite_eq_right hskip, dite_eq_right hskip, meta_fail_rc_typed _ _ hmt, meta_fail_rc_typed _ _ hnew_len]
  have hiff : lz4_checked_lz4_valid_p_typed buf pos end_ flags max_out max_blks = true ↔
      lz4_checked_lz4_validate_frame_typed buf pos end_ flags max_out max_blks > 0 := by
    unfold lz4_checked_lz4_valid_p_typed; simp only [decide_eq_true_eq]
  exact ⟨hind, hiff, by rw [hind]; exact hiff⟩

/-- Universal Theorem 18: exact specification of `lz4-encode-uncomp-size` and
    `lz4-encode-uncomp-check` (`-1` on invalid args/bounds, `-12` on undersized `dst`,
    exact encoded byte size `>= 23` otherwise). -/
theorem lz4_encode_uncomp_size_and_check_universal (src_len dst_len wp : Int) :
    ((src_len < 0 ∨ src_len > 67108864) → lz4_checked_lz4_encode_uncomp_size_typed src_len = -1) ∧
    (lz4_checked_lz4_encode_uncomp_size_typed 0 = 23) ∧
    (1 ≤ src_len → src_len ≤ 67108864 →
      lz4_checked_lz4_encode_uncomp_size_typed src_len =
        23 + src_len + (Int.fdiv (src_len - 1) 65536 + 1) * 4) ∧
    ((src_len < 0 ∨ src_len > 67108864 ∨ dst_len < 0 ∨ wp < 0 ∨ wp > dst_len) →
      lz4_checked_lz4_encode_uncomp_check_typed src_len dst_len wp = -1) ∧
    (0 ≤ src_len → src_len ≤ 67108864 → 0 ≤ dst_len → 0 ≤ wp → wp ≤ dst_len →
     dst_len - wp < lz4_checked_lz4_encode_uncomp_size_typed src_len →
      lz4_checked_lz4_encode_uncomp_check_typed src_len dst_len wp = -12) ∧
    (0 ≤ src_len → src_len ≤ 67108864 → 0 ≤ dst_len → 0 ≤ wp → wp ≤ dst_len →
     dst_len - wp ≥ lz4_checked_lz4_encode_uncomp_size_typed src_len →
      lz4_checked_lz4_encode_uncomp_check_typed src_len dst_len wp =
        lz4_checked_lz4_encode_uncomp_size_typed src_len) := by
  have hsz_pos : ∀ n : Int, 0 ≤ n → n ≤ 67108864 → 23 ≤ lz4_checked_lz4_encode_uncomp_size_typed n := by
    intro n h0 h1
    unfold lz4_checked_lz4_encode_uncomp_size_typed; dsimp only
    rw [dite_eq_right (show ¬ (((decide (n < 0)) || (decide (n > 67108864))) = true) by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
    by_cases hz : n = 0
    · rw [dite_eq_left hz]; omega
    · rw [dite_eq_right hz]; unfold lz4_checked_div_pos_typed
      rw [dite_eq_right (show ¬ ((65536 : Int) ≤ 0) by omega)]
      rw [Int.fdiv_eq_ediv_of_nonneg (n - 1) (by omega)]; omega
  refine ⟨?_, by decide, ?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold lz4_checked_lz4_encode_uncomp_size_typed
    have hc : ((decide (src_len < 0)) || (decide (src_len > 67108864))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
    rw [dite_eq_left hc]
  · intro h1 h2
    unfold lz4_checked_lz4_encode_uncomp_size_typed lz4_checked_div_pos_typed; dsimp only
    rw [dite_eq_right (show ¬ (((decide (src_len < 0)) || (decide (src_len > 67108864))) = true) by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
        dite_eq_right (show ¬ (src_len = 0) by omega),
        dite_eq_right (show ¬ ((65536 : Int) ≤ 0) by omega)]
  · intro hbad
    unfold lz4_checked_lz4_encode_uncomp_check_typed; dsimp only
    have hc : ((((decide (lz4_checked_lz4_encode_uncomp_size_typed src_len < 0)) ||
                 (decide (dst_len < 0))) || (decide (wp < 0))) || (decide (wp > dst_len))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hbad with h1 | h2 | h3 | h4 | h5
      · left; left; left
        unfold lz4_checked_lz4_encode_uncomp_size_typed
        rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]; omega
      · left; left; left
        unfold lz4_checked_lz4_encode_uncomp_size_typed
        rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]; omega
      · left; left; right; exact h3
      · left; right; exact h4
      · right; exact h5
    rw [dite_eq_left hc]
  · intro hs0 hs1 hd0 hw0 hwd hlt
    have hge23 := hsz_pos src_len hs0 hs1
    unfold lz4_checked_lz4_encode_uncomp_check_typed; dsimp only
    rw [dite_eq_right (show ¬ (((((decide (lz4_checked_lz4_encode_uncomp_size_typed src_len < 0)) ||
          (decide (dst_len < 0))) || (decide (wp < 0))) || (decide (wp > dst_len))) = true) by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
        dite_eq_left hlt]
  · intro hs0 hs1 hd0 hw0 hwd hge
    have hge23 := hsz_pos src_len hs0 hs1
    unfold lz4_checked_lz4_encode_uncomp_check_typed; dsimp only
    rw [dite_eq_right (show ¬ (((((decide (lz4_checked_lz4_encode_uncomp_size_typed src_len < 0)) ||
          (decide (dst_len < 0))) || (decide (wp < 0))) || (decide (wp > dst_len))) = true) by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
        dite_eq_right (show ¬ (dst_len - wp < lz4_checked_lz4_encode_uncomp_size_typed src_len) by omega)]

private theorem get_u8_put_u8_same (xs : List Int) (i v : Int)
    (hi0 : 0 ≤ i) (hi1 : i < aU8VecLenTyped xs) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    lz4_checked_get_u8_typed (lz4_checked_put_u8_typed xs i v) i = v := by
  unfold lz4_checked_get_u8_typed lz4_checked_put_u8_typed
  have hcond : ((((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) &&
                 (decide (v ≥ 0))) && (decide (v ≤ 255))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  rw [dite_eq_left hcond, u8Len_set]
  have hcond2 : ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  rw [dite_eq_left hcond2]
  rw [show aU8VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aU8VecRefTyped aU8VecSetTyped aU8Wrap
  have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]
  omega

private theorem get_u8_put_u8_ne (xs : List Int) (i j v : Int) (hne : j ≠ i) :
    lz4_checked_get_u8_typed (lz4_checked_put_u8_typed xs i v) j = lz4_checked_get_u8_typed xs j := by
  unfold lz4_checked_put_u8_typed
  split
  · rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    unfold lz4_checked_get_u8_typed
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
    lz4_checked_get_u8_typed (lz4_checked_put_le32_typed xs p v) j =
      lz4_checked_get_u8_typed xs j := by
  unfold lz4_checked_put_le32_typed
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_u8_put_le32_at (xs : List Int) (p v : Int)
    (hp0 : 0 ≤ p) (hp1 : p + 4 ≤ aU8VecLenTyped xs) :
    lz4_checked_get_u8_typed (lz4_checked_put_le32_typed xs p v) p = aFxAndInt v 255 ∧
    lz4_checked_get_u8_typed (lz4_checked_put_le32_typed xs p v) (p + 1) = aFxAndInt (aFxShrInt v 8) 255 ∧
    lz4_checked_get_u8_typed (lz4_checked_put_le32_typed xs p v) (p + 2) = aFxAndInt (aFxShrInt v 16) 255 ∧
    lz4_checked_get_u8_typed (lz4_checked_put_le32_typed xs p v) (p + 3) = aFxAndInt (aFxShrInt v 24) 255 := by
  unfold lz4_checked_put_le32_typed
  have hb0 := aFxAndInt_255_bounds v
  have hb1 := aFxAndInt_255_bounds (aFxShrInt v 8)
  have hb2 := aFxAndInt_255_bounds (aFxShrInt v 16)
  have hb3 := aFxAndInt_255_bounds (aFxShrInt v 24)
  refine ⟨?_, ?_, ?_, ?_⟩
  · rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_same _ _ _ (by omega) (by omega) hb0.1 hb0.2]
  · rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len]; omega) hb1.1 hb1.2]
  · rw [get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len]; omega) hb2.1 hb2.2]
  · rw [get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len, put_u8_len]; omega) hb3.1 hb3.2]

private theorem get_le32_put_le32_same (xs : List Int) (p v : Int)
    (hp0 : 0 ≤ p) (hp1 : p + 4 ≤ aU8VecLenTyped xs)
    (hbyte : aFxAndInt v 255 + aFxAndInt (aFxShrInt v 8) 255 * 256 +
      (aFxAndInt (aFxShrInt v 16) 255 * 65536 + aFxAndInt (aFxShrInt v 24) 255 * 16777216) = v) :
    lz4_checked_get_le32_typed (lz4_checked_put_le32_typed xs p v) p = v := by
  unfold lz4_checked_get_le32_typed
  have ⟨h0, h1, h2, h3⟩ := get_u8_put_le32_at xs p v hp0 hp1
  rw [h0, h1, h2, h3]; exact hbyte

private theorem u32_byte_roundtrip (v : Int) (hv0 : 0 ≤ v) (hv1 : v ≤ 4294967295) :
    aFxAndInt v 255 + aFxAndInt (aFxShrInt v 8) 255 * 256 +
      (aFxAndInt (aFxShrInt v 16) 255 * 65536 + aFxAndInt (aFxShrInt v 24) 255 * 16777216) = v := by
  have hwrap : ∀ x : Int, 0 ≤ x → x ≤ 4294967295 → aFxWrap x = x := by
    intro x hx0 hx1
    unfold aFxWrap aFxModVal aFxHalf
    have hm : Int.emod x 2305843009213693952 = x := Int.emod_eq_of_lt hx0 (by omega)
    rw [hm]; simp only [show ¬ (x ≥ 1152921504606846976) by omega, ↓reduceIte]
  have hand : ∀ x : Int, 0 ≤ x → x ≤ 4294967295 → aFxAndInt x 255 = x % 256 := by
    intro x hx0 hx1
    unfold aFxAndInt
    have hm : Int.emod x 2305843009213693952 = x := Int.emod_eq_of_lt hx0 (by omega)
    have h255 : (Int.emod 255 2305843009213693952).toNat = 255 := by decide
    have hmod : x.toNat &&& 255 = x.toNat % 256 := by
      have h8 : (255 : Nat) = 2 ^ 8 - 1 := by decide
      rw [h8, Nat.and_two_pow_sub_one_eq_mod]
    rw [hm, h255, hmod, Int.ofNat_eq_natCast]
    rw [hwrap _ (by omega) (by omega)]; omega
  have hsh8 : aFxShrInt v 8 = v / 256 := by
    unfold aFxShrInt
    have hs : (Int.emod (aFxWrap 8) 64).toNat = 8 := by decide
    rw [hs, hwrap v hv0 hv1]; dsimp only
    rw [show ((2 : Int) ^ (8 : Nat)) = 256 by decide, Int.fdiv_eq_ediv_of_nonneg v (by omega)]
    exact hwrap _ (by omega) (by omega)
  have hsh16 : aFxShrInt v 16 = v / 65536 := by
    unfold aFxShrInt
    have hs : (Int.emod (aFxWrap 16) 64).toNat = 16 := by decide
    rw [hs, hwrap v hv0 hv1]; dsimp only
    rw [show ((2 : Int) ^ (16 : Nat)) = 65536 by decide, Int.fdiv_eq_ediv_of_nonneg v (by omega)]
    exact hwrap _ (by omega) (by omega)
  have hsh24 : aFxShrInt v 24 = v / 16777216 := by
    unfold aFxShrInt
    have hs : (Int.emod (aFxWrap 24) 64).toNat = 24 := by decide
    rw [hs, hwrap v hv0 hv1]; dsimp only
    rw [show ((2 : Int) ^ (24 : Nat)) = 16777216 by decide, Int.fdiv_eq_ediv_of_nonneg v (by omega)]
    exact hwrap _ (by omega) (by omega)
  rw [hsh8, hsh16, hsh24, hand v hv0 hv1, hand (v / 256) (by omega) (by omega),
      hand (v / 65536) (by omega) (by omega), hand (v / 16777216) (by omega) (by omega)]
  omega

private theorem get_le32_put_le32_disjoint (xs : List Int) (p q v : Int) (h : q + 4 ≤ p ∨ p + 4 ≤ q) :
    lz4_checked_get_le32_typed (lz4_checked_put_le32_typed xs p v) q = lz4_checked_get_le32_typed xs q := by
  unfold lz4_checked_get_le32_typed
  rw [get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega),
      get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega)]

private theorem get_u8_copy_u8_loop_lt (dst : List Int) (doff : Int) (src : List Int)
    (soff i n rem j : Int) (hrem : rem ≥ 0) (hj : j < doff + i) :
    lz4_checked_get_u8_typed (lz4_checked_copy_u8_loop_typed dst doff src soff i n rem hrem) j =
      lz4_checked_get_u8_typed dst j := by
  fun_induction lz4_checked_copy_u8_loop_typed dst doff src soff i n rem hrem
  · rfl
  · rfl
  · rename_i ih
    rw [ih (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_le32_copy_u8_loop_lt (dst : List Int) (doff : Int) (src : List Int)
    (soff i n rem q : Int) (hrem : rem ≥ 0) (hq : q + 4 ≤ doff + i) :
    lz4_checked_get_le32_typed (lz4_checked_copy_u8_loop_typed dst doff src soff i n rem hrem) q =
      lz4_checked_get_le32_typed dst q := by
  unfold lz4_checked_get_le32_typed
  rw [get_u8_copy_u8_loop_lt _ _ _ _ _ _ _ _ hrem (by omega),
      get_u8_copy_u8_loop_lt _ _ _ _ _ _ _ _ hrem (by omega),
      get_u8_copy_u8_loop_lt _ _ _ _ _ _ _ _ hrem (by omega),
      get_u8_copy_u8_loop_lt _ _ _ _ _ _ _ _ hrem (by omega)]

private theorem get_u8_write_uncomp_blocks_lt (dst : List Int) (dp : Int) (src : List Int)
    (soff left rem j : Int) (hrem : rem ≥ 0) (hj : j < dp) :
    lz4_checked_get_u8_typed (lz4_checked_write_uncomp_blocks_typed dst dp src soff left rem hrem) j =
      lz4_checked_get_u8_typed dst j := by
  fun_induction lz4_checked_write_uncomp_blocks_typed dst dp src soff left rem hrem
  · rfl
  · rfl
  · rename_i chunk _ _ ih
    have hcp : chunk > 0 := by dsimp only [chunk]; split <;> omega
    rw [ih (by omega), get_u8_copy_u8_loop_lt _ _ _ _ _ _ _ _ _ (by omega),
        get_u8_put_le32_disjoint _ _ _ _ (by omega)]

private theorem get_le32_write_uncomp_blocks_lt (dst : List Int) (dp : Int) (src : List Int)
    (soff left rem q : Int) (hrem : rem ≥ 0) (hq : q + 4 ≤ dp) :
    lz4_checked_get_le32_typed (lz4_checked_write_uncomp_blocks_typed dst dp src soff left rem hrem) q =
      lz4_checked_get_le32_typed dst q := by
  unfold lz4_checked_get_le32_typed
  rw [get_u8_write_uncomp_blocks_lt _ _ _ _ _ _ _ hrem (by omega),
      get_u8_write_uncomp_blocks_lt _ _ _ _ _ _ _ hrem (by omega),
      get_u8_write_uncomp_blocks_lt _ _ _ _ _ _ _ hrem (by omega),
      get_u8_write_uncomp_blocks_lt _ _ _ _ _ _ _ hrem (by omega)]

/-- Universal Theorem 19: `lz4-encode-uncomp-into` leaves `dst` completely untouched (`= dst`)
    on any invalid `src` span or `-1`/`-12` check failure, unconditionally preserves
    `aU8VecLenTyped dst`, and on any valid non-empty input (`1 <= src_len <= 67108864`) emits
    exact 64-bit little-endian `Content_Size`, exact `HC`, exact first uncompressed block header
    word (`0x80000000 | min(src_len, 65536)`), and exact `xxh32-uncomp-hdr` for `>= 16 MiB`. -/
theorem lz4_encode_uncomp_into_error_untouched_universal
    (src dst : List Int) (src_off src_len wp : Int) :
    ((lz4_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = false ∨
      lz4_checked_lz4_encode_uncomp_check_typed src_len (aU8VecLenTyped dst) wp < 0) →
      lz4_checked_lz4_encode_uncomp_into_typed src src_off src_len dst wp = dst) ∧
    aU8VecLenTyped (lz4_checked_lz4_encode_uncomp_into_typed src src_off src_len dst wp) =
      aU8VecLenTyped dst ∧
    (lz4_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = true →
     1 ≤ src_len → src_len ≤ 67108864 → 0 ≤ wp →
     wp + lz4_checked_lz4_encode_uncomp_size_typed src_len ≤ aU8VecLenTyped dst →
      let out := lz4_checked_lz4_encode_uncomp_into_typed src src_off src_len dst wp
      lz4_checked_get_le32_typed out (wp + 6) = src_len ∧
      lz4_checked_get_le32_typed out (wp + 10) = 0 ∧
      lz4_checked_get_u8_typed out (wp + 14) = lz4_checked_xxh32_uncomp_hdr_typed src_len ∧
      lz4_checked_get_le32_typed out (wp + 15) =
        2147483648 + (if src_len > 65536 then 65536 else src_len)) ∧
    (0 ≤ src_len → src_len ≤ 67108864 →
      lz4_checked_xxh32_uncomp_hdr_typed src_len =
        aFxAndInt (aFxShrInt (lz4_checked_xxh_avalanche_typed
          (lz4_checked_xxh_step1_typed (lz4_checked_xxh_step1_typed
            (lz4_checked_xxh_step4_typed
              (lz4_checked_xxh_step4_typed 374761403 (16492 + (src_len % 65536) * 65536))
              (src_len / 65536)) 0) 0)) 8) 255) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold lz4_checked_lz4_encode_uncomp_into_typed
    have hc : (if _h : (!lz4_checked_check_span_typed (aU8VecLenTyped src) src_off src_len) = true then true
               else decide (lz4_checked_lz4_encode_uncomp_check_typed src_len (aU8VecLenTyped dst) wp < 0)) = true := by
      rcases hbad with h1 | h2
      · rw [dite_eq_left (by simp only [h1, Bool.not_false])]
      · by_cases h1 : (!lz4_checked_check_span_typed (aU8VecLenTyped src) src_off src_len) = true
        · rw [dite_eq_left h1]
        · rw [dite_eq_right h1, decide_eq_true_eq]; exact h2
    rw [dite_eq_left hc]
  · unfold lz4_checked_lz4_encode_uncomp_into_typed; dsimp only
    by_cases hbad : (if _h : (!lz4_checked_check_span_typed (aU8VecLenTyped src) src_off src_len) = true then true
                     else decide (lz4_checked_lz4_encode_uncomp_check_typed src_len (aU8VecLenTyped dst) wp < 0)) = true
    · rw [dite_eq_left hbad]
    · rw [dite_eq_right hbad]
      repeat (first | rw [put_le32_len] | rw [put_u8_len] | rw [write_uncomp_blocks_len])
  · intro hsp hlo hhi hwp hdst_cap
    have hsz_eq : lz4_checked_lz4_encode_uncomp_size_typed src_len =
        23 + src_len + (Int.fdiv (src_len - 1) 65536 + 1) * 4 :=
      (lz4_encode_uncomp_size_and_check_universal src_len (aU8VecLenTyped dst) wp).2.2.1 hlo hhi
    have hfdiv_nn : 0 ≤ Int.fdiv (src_len - 1) 65536 := by
      rw [Int.fdiv_eq_ediv_of_nonneg (src_len - 1) (by omega)]; omega
    have hsz_ge : 28 ≤ lz4_checked_lz4_encode_uncomp_size_typed src_len := by omega
    have hdlen_nn : 0 ≤ aU8VecLenTyped dst := by
      rw [show aU8VecLenTyped dst = (dst.length : Int) from Int.ofNat_eq_natCast _]; omega
    have hchk : lz4_checked_lz4_encode_uncomp_check_typed src_len (aU8VecLenTyped dst) wp =
        lz4_checked_lz4_encode_uncomp_size_typed src_len :=
      (lz4_encode_uncomp_size_and_check_universal src_len (aU8VecLenTyped dst) wp).2.2.2.2.2
        (by omega) hhi hdlen_nn hwp (by omega) (by omega)
    have hgood : ¬ ((if _h : (!lz4_checked_check_span_typed (aU8VecLenTyped src) src_off src_len) = true then true
                     else decide (lz4_checked_lz4_encode_uncomp_check_typed src_len (aU8VecLenTyped dst) wp < 0)) = true) := by
      rw [hsp]; simp only [Bool.not_true, Bool.false_eq_true, ↓reduceDIte, decide_eq_true_eq]
      omega
    dsimp only
    unfold lz4_checked_lz4_encode_uncomp_into_typed; dsimp only
    rw [dite_eq_right hgood]
    have hnb_eq : (if _h : src_len = 0 then (0 : Int) else lz4_checked_div_pos_typed (src_len - 1) 65536 + 1) =
        Int.fdiv (src_len - 1) 65536 + 1 := by
      rw [dite_eq_right (show ¬ (src_len = 0) by omega)]
      unfold lz4_checked_div_pos_typed
      rw [dite_eq_right (show ¬ ((65536 : Int) ≤ 0) by omega)]
    have hhc_b : 0 ≤ lz4_checked_xxh32_uncomp_hdr_typed src_len ∧
        lz4_checked_xxh32_uncomp_hdr_typed src_len ≤ 255 := by
      unfold lz4_checked_xxh32_uncomp_hdr_typed; exact aFxAndInt_255_bounds _
    let d0 := lz4_checked_put_le32_typed dst wp 407708164
    let d1 := lz4_checked_put_u8_typed (lz4_checked_put_u8_typed d0 (wp + 4) 108) (wp + 5) 64
    let d2 := lz4_checked_put_le32_typed (lz4_checked_put_le32_typed d1 (wp + 6) src_len) (wp + 10) 0
    let d3 := lz4_checked_put_u8_typed d2 (wp + 14) (lz4_checked_xxh32_uncomp_hdr_typed src_len)
    have hd1_len : aU8VecLenTyped d1 = aU8VecLenTyped dst := by
      simp only [d1, d0, put_u8_len, put_le32_len]
    have hd2_len : aU8VecLenTyped d2 = aU8VecLenTyped dst := by
      simp only [d2, put_le32_len, hd1_len]
    have hd3_len : aU8VecLenTyped d3 = aU8VecLenTyped dst := by
      simp only [d3, put_u8_len, hd2_len]
    refine ⟨?_, ?_, ?_, ?_⟩
    · rw [get_le32_put_le32_disjoint _ _ _ _ (by omega),
          get_le32_put_le32_disjoint _ _ _ _ (by omega),
          get_le32_write_uncomp_blocks_lt _ _ _ _ _ _ _ _ (by omega)]
      change lz4_checked_get_le32_typed d3 (wp + 6) = src_len
      unfold lz4_checked_get_le32_typed
      dsimp only [d3]
      rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
          get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]
      change lz4_checked_get_le32_typed d2 (wp + 6) = src_len
      dsimp only [d2]
      rw [get_le32_put_le32_disjoint _ _ _ _ (by omega),
          get_le32_put_le32_same _ _ _ (by omega) (by rw [hd1_len]; omega)
            (u32_byte_roundtrip src_len (by omega) (by omega))]
    · rw [get_le32_put_le32_disjoint _ _ _ _ (by omega),
          get_le32_put_le32_disjoint _ _ _ _ (by omega),
          get_le32_write_uncomp_blocks_lt _ _ _ _ _ _ _ _ (by omega)]
      change lz4_checked_get_le32_typed d3 (wp + 10) = 0
      unfold lz4_checked_get_le32_typed
      dsimp only [d3]
      rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
          get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]
      change lz4_checked_get_le32_typed d2 (wp + 10) = 0
      dsimp only [d2]
      rw [get_le32_put_le32_same _ _ _ (by omega) (by rw [put_le32_len, hd1_len]; omega)
            (u32_byte_roundtrip 0 (by omega) (by omega))]
    · rw [get_u8_put_le32_disjoint _ _ _ _ (by omega),
          get_u8_put_le32_disjoint _ _ _ _ (by omega),
          get_u8_write_uncomp_blocks_lt _ _ _ _ _ _ _ _ (by omega)]
      change lz4_checked_get_u8_typed d3 (wp + 14) = lz4_checked_xxh32_uncomp_hdr_typed src_len
      dsimp only [d3]
      rw [get_u8_put_u8_same _ _ _ (by omega) (by rw [hd2_len]; omega) hhc_b.1 hhc_b.2]
    · rw [get_le32_put_le32_disjoint _ _ _ _ (by omega),
          get_le32_put_le32_disjoint _ _ _ _ (by omega)]
      unfold lz4_checked_write_uncomp_blocks_typed; dsimp only
      rw [dite_eq_right (show ¬ (src_len ≤ 0) by omega),
          dite_eq_right (show ¬ ((if _h : src_len = 0 then (0 : Int) else lz4_checked_div_pos_typed (src_len - 1) 65536 + 1) ≤ 0) by omega)]
      have hchunk_pos : 0 < (if _h : src_len > 65536 then (65536 : Int) else src_len) := by
        split <;> omega
      have hchunk_le : (if _h : src_len > 65536 then (65536 : Int) else src_len) ≤ 65536 := by
        split <;> omega
      rw [get_le32_write_uncomp_blocks_lt _ _ _ _ _ _ _ _ (by omega),
          get_le32_copy_u8_loop_lt _ _ _ _ _ _ _ _ _ (by omega),
          get_le32_put_le32_same _ _ _ (by omega) (by rw [hd3_len]; omega)
            (u32_byte_roundtrip _ (by omega) (by omega))]
      split <;> rfl
  · intro hs0 hs1
    unfold lz4_checked_xxh32_uncomp_hdr_typed; dsimp only
    have hwrap : ∀ x : Int, 0 ≤ x → x ≤ 67108864 → aFxWrap x = x := by
      intro x hx0 hx1
      unfold aFxWrap aFxModVal aFxHalf
      have hm : Int.emod x 2305843009213693952 = x := Int.emod_eq_of_lt hx0 (by omega)
      rw [hm]; simp only [show ¬ (x ≥ 1152921504606846976) by omega, ↓reduceIte]
    have hand16 : ∀ x : Int, 0 ≤ x → x ≤ 67108864 → aFxAndInt x 65535 = x % 65536 := by
      intro x hx0 hx1
      unfold aFxAndInt
      have hm : Int.emod x 2305843009213693952 = x := Int.emod_eq_of_lt hx0 (by omega)
      have h65535 : (Int.emod 65535 2305843009213693952).toNat = 65535 := by decide
      have hmod : x.toNat &&& 65535 = x.toNat % 65536 := by
        have h16 : (65535 : Nat) = 2 ^ 16 - 1 := by decide
        rw [h16, Nat.and_two_pow_sub_one_eq_mod]
      rw [hm, h65535, hmod, Int.ofNat_eq_natCast, hwrap _ (by omega) (by omega)]; omega
    have hsh16 : aFxShrInt src_len 16 = src_len / 65536 := by
      unfold aFxShrInt
      have hs : (Int.emod (aFxWrap 16) 64).toNat = 16 := by decide
      rw [hs, hwrap src_len hs0 hs1]; dsimp only
      rw [show ((2 : Int) ^ (16 : Nat)) = 65536 by decide, Int.fdiv_eq_ediv_of_nonneg src_len (by omega)]
      exact hwrap _ (by omega) (by omega)
    have hdiv_mod : (src_len / 65536) % 65536 = src_len / 65536 :=
      Int.emod_eq_of_lt (by omega) (by omega)
    rw [hand16 src_len hs0 hs1, hsh16, hand16 (src_len / 65536) (by omega) (by omega), hdiv_mod]

/-! ## Section 3: Concrete End-to-End Witness Buffers & Theorems (Theorems 20..23) -/

private theorem sparseBuf_exists (n : Nat) (f : Nat → Int) :
    ∃ l : List Int, l.length = n ∧ ∀ j : Nat, j < n → l[j]? = some (f j) := by
  refine ⟨List.ofFn (fun i : Fin n => f i.1), List.length_ofFn, ?_⟩
  intro j hj
  rw [List.getElem?_ofFn]
  simp only [hj, ↓reduceDIte]

private noncomputable def sparseBuf (n : Nat) (f : Nat → Int) : List Int :=
  Classical.choose (sparseBuf_exists n f)

private theorem sparseBuf_len (n : Nat) (f : Nat → Int) :
    aU8VecLenTyped (sparseBuf n f) = (n : Int) := by
  unfold aU8VecLenTyped sparseBuf
  rw [(Classical.choose_spec (sparseBuf_exists n f)).1, Int.ofNat_eq_natCast]

private theorem sparseBuf_get (n : Nat) (f : Nat → Int) (j : Int)
    (hj0 : 0 ≤ j) (hj1 : j < (n : Int))
    (hf0 : 0 ≤ f j.toNat) (hf1 : f j.toNat < 256) :
    lz4_checked_get_u8_typed (sparseBuf n f) j = f j.toNat := by
  have hspec := Classical.choose_spec (sparseBuf_exists n f)
  unfold lz4_checked_get_u8_typed aU8VecLenTyped aU8VecRefTyped aU8Wrap sparseBuf
  have hlt : j.toNat < n := by omega
  simp only [hspec.1, Int.ofNat_eq_natCast,
             show ((decide (j ≥ 0)) && (decide (j < (n : Int)))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
             ↓reduceDIte, show ¬ (j < 0) by omega, ↓reduceIte,
             hspec.2 j.toNat hlt, Option.getD_some]
  omega

private theorem sparseBuf_get_le16 (n : Nat) (f : Nat → Int) (p : Nat)
    (hp : p + 2 ≤ n)
    (hf0 : 0 ≤ f p ∧ f p < 256) (hf1 : 0 ≤ f (p + 1) ∧ f (p + 1) < 256) :
    lz4_checked_get_le16_typed (sparseBuf n f) (p : Int) = f p + f (p + 1) * 256 := by
  unfold lz4_checked_get_le16_typed
  have hp1 : (p : Int) + 1 = ((p + 1 : Nat) : Int) := by omega
  rw [hp1,
      sparseBuf_get n f (p : Int) (by omega) (by omega) (by simpa using hf0.1) (by simpa using hf0.2),
      sparseBuf_get n f ((p + 1 : Nat) : Int) (by omega) (by omega) (by simpa using hf1.1) (by simpa using hf1.2)]
  simp

private theorem sparseBuf_get_le32 (n : Nat) (f : Nat → Int) (p : Nat)
    (hp : p + 4 ≤ n)
    (hf0 : 0 ≤ f p ∧ f p < 256) (hf1 : 0 ≤ f (p + 1) ∧ f (p + 1) < 256)
    (hf2 : 0 ≤ f (p + 2) ∧ f (p + 2) < 256) (hf3 : 0 ≤ f (p + 3) ∧ f (p + 3) < 256) :
    lz4_checked_get_le32_typed (sparseBuf n f) (p : Int) =
      (f p + f (p + 1) * 256) + (f (p + 2) * 65536 + f (p + 3) * 16777216) := by
  unfold lz4_checked_get_le32_typed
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

private noncomputable def witnessEmptyBuf : List Int :=
  sparseBuf 0 (fun _ => 0)

private theorem xxh_step4_val (h w m1 a1 r1 res : Int)
    (hm1 : lz4_checked_mul32_typed w 3266489917 = m1)
    (ha1 : lz4_checked_add32_typed h m1 = a1)
    (hr1 : lz4_checked_rotl32_typed a1 17 = r1)
    (hres : lz4_checked_mul32_typed r1 668265263 = res) :
    lz4_checked_xxh_step4_typed h w = res := by
  unfold lz4_checked_xxh_step4_typed; rw [hm1, ha1, hr1, hres]

private theorem xxh_step1_val (h b m1 a1 r1 res : Int)
    (hm1 : lz4_checked_mul32_typed b 374761393 = m1)
    (ha1 : lz4_checked_add32_typed h m1 = a1)
    (hr1 : lz4_checked_rotl32_typed a1 11 = r1)
    (hres : lz4_checked_mul32_typed r1 2654435761 = res) :
    lz4_checked_xxh_step1_typed h b = res := by
  unfold lz4_checked_xxh_step1_typed; rw [hm1, ha1, hr1, hres]

private theorem xxh_avalanche_val (h u x1 h1 x2 h2 res : Int)
    (hu : aFxAndInt h 4294967295 = u)
    (hx1 : aFxXorInt u (aFxShrInt u 15) = x1)
    (hh1 : lz4_checked_mul32_typed x1 2246822519 = h1)
    (hx2 : aFxXorInt h1 (aFxShrInt h1 13) = x2)
    (hh2 : lz4_checked_mul32_typed x2 3266489917 = h2)
    (hres : aFxXorInt h2 (aFxShrInt h2 16) = res) :
    lz4_checked_xxh_avalanche_typed h = res := by
  unfold lz4_checked_xxh_avalanche_typed; dsimp only; rw [hu, hx1, hh1, hx2, hh2, hres]

/-- Witness Theorem 20: official known `xxHash32("", 0) == 0x02CC5D05` (`46947589`) vector match. -/
theorem witness_xxh32_empty_vector :
    lz4_checked_lz4_xxh32_typed witnessEmptyBuf 0 0 = 46947589 := by
  have hlen : aU8VecLenTyped witnessEmptyBuf = 0 := sparseBuf_len 0 _
  unfold lz4_checked_lz4_xxh32_typed
  rw [dite_eq_right (by rw [hlen]; decide)]
  dsimp only
  rw [dite_eq_left (show (0 : Int) < 16 by omega)]
  unfold lz4_checked_xxh_tail_loop_typed
  rw [dite_eq_left (show (0 : Int) ≥ 0 + 0 by omega),
      show lz4_checked_add32_typed 374761393 0 = 374761393 by decide]
  exact xxh_avalanche_val 374761393 374761393 374754077 2113981563 2114141309 46948297 46947589
    (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)

private noncomputable def witnessSrc4 : List Int :=
  sparseBuf 4 (fun i => match i with | 0 => 65 | 1 => 66 | 2 => 67 | _ => 68)

private noncomputable def witnessDst31 : List Int :=
  sparseBuf 31 (fun _ => 170)

/-- Witness Theorem 21: canonical `lz4-encode-uncomp-into` on 4-byte `"ABCD"` payload into
    `0xAA`-dirtied 31-byte `dst` round-trips through `lz4-validate-frame-into` over `0xAA`-dirtied
    `meta` with `rc = 31 > 0`, exact 10-slot metadata `[31, 65536, 1, 4, 1, 4, 1, 0, 31, 108]`,
    verified `HC = 25`, verified `Content_Checksum = 2861960358`, and `lz4-valid? = true`. -/
theorem witness_encode_uncomp_roundtrip :
    let enc := lz4_checked_lz4_encode_uncomp_into_typed witnessSrc4 0 4 witnessDst31 0
    let res := lz4_checked_lz4_validate_frame_into_typed enc 0 31 0 1024 16 dirtyMeta
    lz4_checked_lz4_encode_uncomp_check_typed 4 (aU8VecLenTyped witnessDst31) 0 = 31 ∧
    aU8VecLenTyped enc = 31 ∧
    lz4_checked_lz4_meta_rc_typed res = 31 ∧
    aI64VecRefTyped res 0 = 31 ∧
    aI64VecRefTyped res 1 = 65536 ∧
    aI64VecRefTyped res 2 = 1 ∧
    aI64VecRefTyped res 3 = 4 ∧
    aI64VecRefTyped res 4 = 1 ∧
    aI64VecRefTyped res 5 = 4 ∧
    aI64VecRefTyped res 6 = 1 ∧
    aI64VecRefTyped res 7 = 0 ∧
    aI64VecRefTyped res 8 = 31 ∧
    aI64VecRefTyped res 9 = 108 ∧
    lz4_checked_lz4_valid_p_typed enc 0 31 0 1024 16 = true := by
  dsimp only
  have hsrc_len : aU8VecLenTyped witnessSrc4 = 4 := sparseBuf_len 4 _
  have hdst_len : aU8VecLenTyped witnessDst31 = 31 := sparseBuf_len 31 _
  have hchk : lz4_checked_lz4_encode_uncomp_check_typed 4 (aU8VecLenTyped witnessDst31) 0 = 31 := by
    rw [hdst_len]; decide
  have hs0 : lz4_checked_get_u8_typed witnessSrc4 0 = 65 :=
    sparseBuf_get 4 _ 0 (by omega) (by omega) (by decide) (by decide)
  have hs1 : lz4_checked_get_u8_typed witnessSrc4 1 = 66 :=
    sparseBuf_get 4 _ 1 (by omega) (by omega) (by decide) (by decide)
  have hs2 : lz4_checked_get_u8_typed witnessSrc4 2 = 67 :=
    sparseBuf_get 4 _ 2 (by omega) (by omega) (by decide) (by decide)
  have hs3 : lz4_checked_get_u8_typed witnessSrc4 3 = 68 :=
    sparseBuf_get 4 _ 3 (by omega) (by omega) (by decide) (by decide)
  have hs_le32 : lz4_checked_get_le32_typed witnessSrc4 0 = 1145258561 :=
    sparseBuf_get_le32 4 _ 0 (by omega) (by decide) (by decide) (by decide) (by decide)
  have hs4_abcd : lz4_checked_xxh_step4_typed 374761397 1145258561 = 356919666 :=
    xxh_step4_val 374761397 1145258561 1312880509 1687641906 3194276142 356919666
      (by decide) (by decide) (by decide) (by decide)
  have hav_abcd : lz4_checked_xxh_avalanche_typed 356919666 = 2861960358 :=
    xxh_avalanche_val 356919666 356919666 356910078 3269216018 3269087728 2861999664 2861960358
      (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
  have hs4_h1 : lz4_checked_xxh_step4_typed 374761403 278636 = 3794037674 :=
    xxh_step4_val 374761403 278636 2279915964 2654677367 1391410294 3794037674
      (by decide) (by decide) (by decide) (by decide)
  have hs4_h2 : lz4_checked_xxh_step4_typed 3794037674 0 = 3347915064 :=
    xxh_step4_val 3794037674 0 0 3794037674 3612722248 3347915064
      (by decide) (by decide) (by decide) (by decide)
  have hs1_h3a : lz4_checked_xxh_step1_typed 3347915064 0 = 3713559420 :=
    xxh_step1_val 3347915064 0 0 3347915064 1762248252 3713559420
      (by decide) (by decide) (by decide) (by decide)
  have hs1_h3b : lz4_checked_xxh_step1_typed 3713559420 0 = 2331328970 :=
    xxh_step1_val 3713559420 0 0 3713559420 3277580010 2331328970
      (by decide) (by decide) (by decide) (by decide)
  have hav_hdr : lz4_checked_xxh_avalanche_typed 2331328970 = 1919949258 :=
    xxh_avalanche_val 2331328970 2331328970 2331268128 995384032 995459138 1919970234 1919949258
      (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
  have hcck_val : lz4_checked_lz4_xxh32_typed witnessSrc4 0 4 = 2861960358 := by
    unfold lz4_checked_lz4_xxh32_typed
    rw [dite_eq_right (by rw [hsrc_len]; decide)]
    dsimp only
    rw [dite_eq_left (show (4 : Int) < 16 by omega)]
    unfold lz4_checked_xxh_tail_loop_typed
    rw [dite_eq_right (show ¬ ((0 : Int) ≥ 0 + 4) by omega),
        dite_eq_right (show ¬ ((4 : Int) ≤ 0) by omega),
        dite_eq_left (show (0 + 4 - 0 : Int) ≥ 4 by omega), hs_le32]
    unfold lz4_checked_xxh_tail_loop_typed
    rw [dite_eq_left (show (0 + 4 : Int) ≥ 0 + 4 by omega),
        show lz4_checked_add32_typed 374761393 4 = 374761397 by decide, hs4_abcd, hav_abcd]
  have hhc_val : lz4_checked_xxh32_uncomp_hdr_typed 4 = 25 := by
    unfold lz4_checked_xxh32_uncomp_hdr_typed; dsimp only
    rw [show 16492 + aFxAndInt 4 65535 * 65536 = (278636 : Int) by decide,
        show aFxAndInt (aFxShrInt 4 16) 65535 = (0 : Int) by decide,
        hs4_h1, hs4_h2, hs1_h3a, hs1_h3b, hav_hdr]
    decide
  let enc := lz4_checked_lz4_encode_uncomp_into_typed witnessSrc4 0 4 witnessDst31 0
  have henc_len : aU8VecLenTyped enc = 31 := by
    rw [(lz4_encode_uncomp_into_error_untouched_universal witnessSrc4 witnessDst31 0 4 0).2.1, hdst_len]
  let d0 := lz4_checked_put_le32_typed witnessDst31 0 407708164
  let d1 := lz4_checked_put_u8_typed (lz4_checked_put_u8_typed d0 4 108) 5 64
  let d2 := lz4_checked_put_le32_typed (lz4_checked_put_le32_typed d1 6 4) 10 0
  let d3 := lz4_checked_put_u8_typed d2 14 25
  let d4a := lz4_checked_put_le32_typed d3 15 2147483652
  let d4 := lz4_checked_put_u8_typed
              (lz4_checked_put_u8_typed
                (lz4_checked_put_u8_typed
                  (lz4_checked_put_u8_typed d4a 19 65) 20 66) 21 67) 22 68
  have hd0_len : aU8VecLenTyped d0 = 31 := by dsimp only [d0]; rw [put_le32_len, hdst_len]
  have hd1_len : aU8VecLenTyped d1 = 31 := by dsimp only [d1]; rw [put_u8_len, put_u8_len, hd0_len]
  have hd2_len : aU8VecLenTyped d2 = 31 := by dsimp only [d2]; rw [put_le32_len, put_le32_len, hd1_len]
  have hd3_len : aU8VecLenTyped d3 = 31 := by dsimp only [d3]; rw [put_u8_len, hd2_len]
  have hd4a_len : aU8VecLenTyped d4a = 31 := by dsimp only [d4a]; rw [put_le32_len, hd3_len]
  have hd4_len : aU8VecLenTyped d4 = 31 := by
    dsimp only [d4]; rw [put_u8_len, put_u8_len, put_u8_len, put_u8_len, hd4a_len]
  have henc_eq : enc = lz4_checked_put_le32_typed (lz4_checked_put_le32_typed d4 23 0) 27 2861960358 := by
    show lz4_checked_lz4_encode_uncomp_into_typed witnessSrc4 0 4 witnessDst31 0 = _
    unfold lz4_checked_lz4_encode_uncomp_into_typed
    rw [dite_eq_right (by rw [hsrc_len, hchk]; decide)]
    dsimp only
    rw [show lz4_checked_lz4_encode_uncomp_size_typed 4 = 31 by decide, hhc_val, hcck_val]
    have hnb : (if _h : (4 : Int) = 0 then (0 : Int) else lz4_checked_div_pos_typed (4 - 1) 65536 + 1) = 1 := by decide
    simp only [hnb, show (0 + 4 : Int) = 4 by omega, show (0 + 5 : Int) = 5 by omega,
        show (0 + 6 : Int) = 6 by omega, show (0 + 10 : Int) = 10 by omega,
        show (0 + 14 : Int) = 14 by omega, show (0 + 15 : Int) = 15 by omega,
        show (0 + 31 - 8 : Int) = 23 by omega, show (23 + 4 : Int) = 27 by omega]
    change lz4_checked_put_le32_typed (lz4_checked_put_le32_typed
      (lz4_checked_write_uncomp_blocks_typed d3 15 witnessSrc4 0 4 1 (by omega)) 23 0) 27 2861960358 = _
    have hwb : lz4_checked_write_uncomp_blocks_typed d3 15 witnessSrc4 0 4 1 (by omega) = d4 := by
      unfold lz4_checked_write_uncomp_blocks_typed
      rw [dite_eq_right (show ¬ ((4 : Int) ≤ 0) by omega),
          dite_eq_right (show ¬ ((1 : Int) ≤ 0) by omega)]
      dsimp only
      simp only [show ¬ ((4 : Int) > 65536) by omega, ↓reduceDIte,
          show (15 + 4 : Int) = 19 by omega, show (2147483648 + 4 : Int) = 2147483652 by omega]
      change lz4_checked_write_uncomp_blocks_typed
        (lz4_checked_copy_u8_loop_typed d4a 19 witnessSrc4 0 0 4 4 (by omega)) (19 + 4) witnessSrc4 (0 + 4) (4 - 4) (1 - 1) (by omega) = d4
      have hcp : lz4_checked_copy_u8_loop_typed d4a 19 witnessSrc4 0 0 4 4 (by omega) = d4 := by
        unfold lz4_checked_copy_u8_loop_typed; rw [dite_eq_right (by omega), dite_eq_right (by omega), show (19 + 0 : Int) = 19 by omega, show (0 + 0 : Int) = 0 by omega, hs0]
        unfold lz4_checked_copy_u8_loop_typed; rw [dite_eq_right (by omega), dite_eq_right (by omega), show (19 + (0 + 1) : Int) = 20 by omega, show (0 + (0 + 1) : Int) = 1 by omega, hs1]
        unfold lz4_checked_copy_u8_loop_typed; rw [dite_eq_right (by omega), dite_eq_right (by omega), show (19 + (0 + 1 + 1) : Int) = 21 by omega, show (0 + (0 + 1 + 1) : Int) = 2 by omega, hs2]
        unfold lz4_checked_copy_u8_loop_typed; rw [dite_eq_right (by omega), dite_eq_right (by omega), show (19 + (0 + 1 + 1 + 1) : Int) = 22 by omega, show (0 + (0 + 1 + 1 + 1) : Int) = 3 by omega, hs3]
        unfold lz4_checked_copy_u8_loop_typed; rw [dite_eq_left (by omega)]
      rw [hcp]
      unfold lz4_checked_write_uncomp_blocks_typed; rw [dite_eq_left (by omega)]
    rw [hwb]
  have henc_lt15 : ∀ j : Int, j < 15 → lz4_checked_get_u8_typed enc j = lz4_checked_get_u8_typed d3 j := by
    intro j hj
    rw [henc_eq, get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega)]
    dsimp only [d4, d4a]
    rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_le32_disjoint _ _ _ _ (by omega)]
  have henc_lt14 : ∀ j : Int, j < 14 → lz4_checked_get_u8_typed enc j = lz4_checked_get_u8_typed d2 j := by
    intro j hj; rw [henc_lt15 j (by omega)]; dsimp only [d3]; exact get_u8_put_u8_ne _ _ _ _ (by omega)
  have hmag : lz4_checked_get_le32_typed enc 0 = 407708164 := by
    unfold lz4_checked_get_le32_typed
    rw [henc_lt14 0 (by omega), henc_lt14 (0 + 1) (by omega), henc_lt14 (0 + 2) (by omega), henc_lt14 (0 + 3) (by omega)]
    dsimp only [d2, d1]
    rw [get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega),
        get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega),
        get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega),
        get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_le32_put_le32_same witnessDst31 0 407708164 (by omega) (by rw [hdst_len]; omega) (by decide)
  have hb4 : lz4_checked_get_u8_typed enc 4 = 108 := by
    rw [henc_lt14 4 (by omega)]; dsimp only [d2, d1]
    rw [get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same d0 4 108 (by omega) (by rw [hd0_len]; omega) (by omega) (by omega)
  have hb5 : lz4_checked_get_u8_typed enc 5 = 64 := by
    rw [henc_lt14 5 (by omega)]; dsimp only [d2, d1]
    rw [get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega)]
    exact get_u8_put_u8_same _ 5 64 (by omega) (by rw [put_u8_len, hd0_len]; omega) (by omega) (by omega)
  have hb6 : lz4_checked_get_u8_typed enc 6 = 4 := by
    rw [henc_lt14 6 (by omega)]; dsimp only [d2]; rw [get_u8_put_le32_disjoint _ _ _ _ (by omega)]
    rw [(get_u8_put_le32_at d1 6 4 (by omega) (by rw [hd1_len]; omega)).1]; decide
  have hb7 : lz4_checked_get_u8_typed enc 7 = 0 := by
    rw [henc_lt14 7 (by omega)]; dsimp only [d2]; rw [get_u8_put_le32_disjoint _ _ _ _ (by omega)]
    rw [show (7 : Int) = 6 + 1 by omega, (get_u8_put_le32_at d1 6 4 (by omega) (by rw [hd1_len]; omega)).2.1]; decide
  have hb8 : lz4_checked_get_u8_typed enc 8 = 0 := by
    rw [henc_lt14 8 (by omega)]; dsimp only [d2]; rw [get_u8_put_le32_disjoint _ _ _ _ (by omega)]
    rw [show (8 : Int) = 6 + 2 by omega, (get_u8_put_le32_at d1 6 4 (by omega) (by rw [hd1_len]; omega)).2.2.1]; decide
  have hb9 : lz4_checked_get_u8_typed enc 9 = 0 := by
    rw [henc_lt14 9 (by omega)]; dsimp only [d2]; rw [get_u8_put_le32_disjoint _ _ _ _ (by omega)]
    rw [show (9 : Int) = 6 + 3 by omega, (get_u8_put_le32_at d1 6 4 (by omega) (by rw [hd1_len]; omega)).2.2.2]; decide
  have hb10 : lz4_checked_get_u8_typed enc 10 = 0 := by
    rw [henc_lt14 10 (by omega)]; dsimp only [d2]
    rw [(get_u8_put_le32_at (lz4_checked_put_le32_typed d1 6 4) 10 0 (by omega) (by rw [put_le32_len, hd1_len]; omega)).1]; decide
  have hb11 : lz4_checked_get_u8_typed enc 11 = 0 := by
    rw [henc_lt14 11 (by omega)]; dsimp only [d2]
    rw [show (11 : Int) = 10 + 1 by omega, (get_u8_put_le32_at (lz4_checked_put_le32_typed d1 6 4) 10 0 (by omega) (by rw [put_le32_len, hd1_len]; omega)).2.1]; decide
  have hb12 : lz4_checked_get_u8_typed enc 12 = 0 := by
    rw [henc_lt14 12 (by omega)]; dsimp only [d2]
    rw [show (12 : Int) = 10 + 2 by omega, (get_u8_put_le32_at (lz4_checked_put_le32_typed d1 6 4) 10 0 (by omega) (by rw [put_le32_len, hd1_len]; omega)).2.2.1]; decide
  have hb13 : lz4_checked_get_u8_typed enc 13 = 0 := by
    rw [henc_lt14 13 (by omega)]; dsimp only [d2]
    rw [show (13 : Int) = 10 + 3 by omega, (get_u8_put_le32_at (lz4_checked_put_le32_typed d1 6 4) 10 0 (by omega) (by rw [put_le32_len, hd1_len]; omega)).2.2.2]; decide
  have hb14 : lz4_checked_get_u8_typed enc 14 = 25 := by
    rw [henc_lt15 14 (by omega)]; dsimp only [d3]
    exact get_u8_put_u8_same d2 14 25 (by omega) (by rw [hd2_len]; omega) (by omega) (by omega)
  have hw4 : lz4_checked_get_le32_typed enc 4 = 278636 := by
    unfold lz4_checked_get_le32_typed; rw [hb4, show (4 + 1 : Int) = 5 by omega, hb5, show (4 + 2 : Int) = 6 by omega, hb6, show (4 + 3 : Int) = 7 by omega, hb7]; decide
  have hw6 : lz4_checked_get_le32_typed enc 6 = 4 := by
    unfold lz4_checked_get_le32_typed; rw [hb6, show (6 + 1 : Int) = 7 by omega, hb7, show (6 + 2 : Int) = 8 by omega, hb8, show (6 + 3 : Int) = 9 by omega, hb9]; decide
  have hw8 : lz4_checked_get_le32_typed enc 8 = 0 := by
    unfold lz4_checked_get_le32_typed; rw [hb8, show (8 + 1 : Int) = 9 by omega, hb9, show (8 + 2 : Int) = 10 by omega, hb10, show (8 + 3 : Int) = 11 by omega, hb11]; decide
  have hw10 : lz4_checked_get_le32_typed enc 10 = 0 := by
    unfold lz4_checked_get_le32_typed; rw [hb10, show (10 + 1 : Int) = 11 by omega, hb11, show (10 + 2 : Int) = 12 by omega, hb12, show (10 + 3 : Int) = 13 by omega, hb13]; decide
  have hw15 : lz4_checked_get_le32_typed enc 15 = 2147483652 := by
    rw [henc_eq, get_le32_put_le32_disjoint _ _ _ _ (by omega), get_le32_put_le32_disjoint _ _ _ _ (by omega)]
    unfold lz4_checked_get_le32_typed
    repeat (rw [get_u8_put_u8_ne _ _ _ _ (by omega)])
    exact get_le32_put_le32_same d3 15 2147483652 (by omega) (by rw [hd3_len]; omega) (by decide)
  have hb19 : lz4_checked_get_u8_typed enc 19 = 65 := by
    rw [henc_eq, get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same d4a 19 65 (by omega) (by rw [hd4a_len]; omega) (by omega) (by omega)
  have hb20 : lz4_checked_get_u8_typed enc 20 = 66 := by
    rw [henc_eq, get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same _ 20 66 (by omega) (by rw [put_u8_len, hd4a_len]; omega) (by omega) (by omega)
  have hb21 : lz4_checked_get_u8_typed enc 21 = 67 := by
    rw [henc_eq, get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same _ 21 67 (by omega) (by rw [put_u8_len, put_u8_len, hd4a_len]; omega) (by omega) (by omega)
  have hb22 : lz4_checked_get_u8_typed enc 22 = 68 := by
    rw [henc_eq, get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega)]
    exact get_u8_put_u8_same _ 22 68 (by omega) (by rw [put_u8_len, put_u8_len, put_u8_len, hd4a_len]; omega) (by omega) (by omega)
  have hw23 : lz4_checked_get_le32_typed enc 23 = 0 := by
    rw [henc_eq, get_le32_put_le32_disjoint _ _ _ _ (by omega)]
    exact get_le32_put_le32_same d4 23 0 (by omega) (by rw [hd4_len]; omega) (by decide)
  have hw27 : lz4_checked_get_le32_typed enc 27 = 2861960358 := by
    rw [henc_eq]
    exact get_le32_put_le32_same _ 27 2861960358 (by omega) (by rw [put_le32_len, hd4_len]; omega) (by decide)
  have hhc_match : aFxAndInt (aFxShrInt (lz4_checked_lz4_xxh32_typed enc 4 10) 8) 255 = 25 := by
    unfold lz4_checked_lz4_xxh32_typed
    rw [dite_eq_right (by rw [henc_len]; decide)]
    dsimp only
    rw [dite_eq_left (show (10 : Int) < 16 by omega)]
    unfold lz4_checked_xxh_tail_loop_typed; rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_left (by omega), hw4]
    unfold lz4_checked_xxh_tail_loop_typed; rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_left (by omega), show (4 + 4 : Int) = 8 by omega, hw8]
    unfold lz4_checked_xxh_tail_loop_typed; rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega), show (8 + 4 : Int) = 12 by omega, hb12]
    unfold lz4_checked_xxh_tail_loop_typed; rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega), show (12 + 1 : Int) = 13 by omega, hb13]
    unfold lz4_checked_xxh_tail_loop_typed; rw [dite_eq_left (by omega)]
    rw [show lz4_checked_add32_typed 374761393 10 = 374761403 by decide,
        hs4_h1, hs4_h2, hs1_h3a, hs1_h3b, hav_hdr]
    decide
  have hchain_match :
      lz4_checked_xxh_uncomp_chain_typed enc 15 0 0 27 false 4 606290984 2246822519 0 1640531535
        0 0 0 0 0 13 (by omega) = 2861960358 := by
    unfold lz4_checked_xxh_uncomp_chain_typed
    rw [dite_eq_right (by omega), dite_eq_left (by omega), dite_eq_right (by omega), hw15]
    dsimp only
    rw [dite_eq_right (by omega), dite_eq_right (by decide)]
    have hstep1 : aFxAndInt (2147483652 : Int) 2147483647 = 4 := by decide
    simp only [hstep1, show (15 + 4 : Int) = 19 by omega, show (19 + 4 : Int) = 23 by omega,
        show (if _h : false = true then (4 : Int) else 0) = 0 by decide,
        show (23 + 0 : Int) = 23 by omega, show (13 - 1 : Int) = 12 by omega]
    unfold lz4_checked_xxh_uncomp_chain_typed
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by decide), hb19]
    dsimp only; rw [dite_eq_right (by decide)]
    rw [show lz4_checked_add_lane_typed 0 (aFxShrInt 0 2) 0 (lz4_checked_shift_byte_typed 65 0) = 65 by decide,
        show lz4_checked_add_lane_typed 0 (aFxShrInt 0 2) 1 (lz4_checked_shift_byte_typed 65 0) = 0 by decide,
        show lz4_checked_add_lane_typed 0 (aFxShrInt 0 2) 2 (lz4_checked_shift_byte_typed 65 0) = 0 by decide,
        show lz4_checked_add_lane_typed 0 (aFxShrInt 0 2) 3 (lz4_checked_shift_byte_typed 65 0) = 0 by decide,
        show (0 + 1 : Int) = 1 by omega, show (19 + 1 : Int) = 20 by omega]
    unfold lz4_checked_xxh_uncomp_chain_typed
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by decide), hb20]
    dsimp only; rw [dite_eq_right (by decide)]
    rw [show lz4_checked_add_lane_typed 65 (aFxShrInt 1 2) 0 (lz4_checked_shift_byte_typed 66 1) = 16961 by decide,
        show lz4_checked_add_lane_typed 0 (aFxShrInt 1 2) 1 (lz4_checked_shift_byte_typed 66 1) = 0 by decide,
        show lz4_checked_add_lane_typed 0 (aFxShrInt 1 2) 2 (lz4_checked_shift_byte_typed 66 1) = 0 by decide,
        show lz4_checked_add_lane_typed 0 (aFxShrInt 1 2) 3 (lz4_checked_shift_byte_typed 66 1) = 0 by decide,
        show (1 + 1 : Int) = 2 by omega, show (20 + 1 : Int) = 21 by omega]
    unfold lz4_checked_xxh_uncomp_chain_typed
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by decide), hb21]
    dsimp only; rw [dite_eq_right (by decide)]
    rw [show lz4_checked_add_lane_typed 16961 (aFxShrInt 2 2) 0 (lz4_checked_shift_byte_typed 67 2) = 4407873 by decide,
        show lz4_checked_add_lane_typed 0 (aFxShrInt 2 2) 1 (lz4_checked_shift_byte_typed 67 2) = 0 by decide,
        show lz4_checked_add_lane_typed 0 (aFxShrInt 2 2) 2 (lz4_checked_shift_byte_typed 67 2) = 0 by decide,
        show lz4_checked_add_lane_typed 0 (aFxShrInt 2 2) 3 (lz4_checked_shift_byte_typed 67 2) = 0 by decide,
        show (2 + 1 : Int) = 3 by omega, show (21 + 1 : Int) = 22 by omega]
    unfold lz4_checked_xxh_uncomp_chain_typed
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by decide), hb22]
    dsimp only; rw [dite_eq_right (by decide)]
    rw [show lz4_checked_add_lane_typed 4407873 (aFxShrInt 3 2) 0 (lz4_checked_shift_byte_typed 68 3) = 1145258561 by decide,
        show lz4_checked_add_lane_typed 0 (aFxShrInt 3 2) 1 (lz4_checked_shift_byte_typed 68 3) = 0 by decide,
        show lz4_checked_add_lane_typed 0 (aFxShrInt 3 2) 2 (lz4_checked_shift_byte_typed 68 3) = 0 by decide,
        show lz4_checked_add_lane_typed 0 (aFxShrInt 3 2) 3 (lz4_checked_shift_byte_typed 68 3) = 0 by decide,
        show (3 + 1 : Int) = 4 by omega, show (22 + 1 : Int) = 23 by omega]
    unfold lz4_checked_xxh_uncomp_chain_typed
    rw [dite_eq_right (by omega), dite_eq_left (by omega), dite_eq_right (by omega), hw23]
    dsimp only; rw [dite_eq_left (by omega)]
    unfold lz4_checked_xxh_uncomp_finish_typed lz4_checked_xxh_tail_words_typed lz4_checked_xxh_tail_rem_typed
    dsimp only
    rw [dite_eq_right (show ¬ ((4 : Int) ≥ 16) by omega),
        show lz4_checked_add32_typed 374761393 (aFxAndInt 4 4294967295) = 374761397 by decide,
        dite_eq_left (show (4 : Int) ≥ 4 by omega), hs4_abcd,
        dite_eq_right (show ¬ ((4 : Int) ≥ 8) by omega),
        dite_eq_right (show ¬ ((4 : Int) ≥ 12) by omega),
        show aFxAndInt (4 : Int) 3 = 0 by decide,
        dite_eq_right (show ¬ ((0 : Int) ≥ 1) by omega),
        dite_eq_right (show ¬ ((0 : Int) ≥ 2) by omega),
        dite_eq_right (show ¬ ((0 : Int) ≥ 3) by omega),
        hav_abcd]
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hres : lz4_checked_lz4_validate_frame_into_typed enc 0 31 0 1024 16 dirtyMeta =
      lz4_checked_meta_write_typed dirtyMeta 31 65536 1 4 1 4 1 0 31 108 := by
    rw [(lz4_validate_bad_args_and_magic_universal enc dirtyMeta 0 31 0 1024 16 hge10).2.2.1
          (by omega) (by omega) (by rw [henc_len]; omega) (by omega) (by omega) (by omega) (by omega) (by omega) hmag]
    have hstd := (lz4_header_checksum_hc_mismatch_universal enc dirtyMeta 0 31 0 1024 16
      (by omega) (by rw [show (0 + 4 : Int) = 4 by omega, hb4]; decide)
      (by rw [show (0 + 5 : Int) = 5 by omega, hb5]; decide)).2
    simp only [show (0 + 4 : Int) = 4 by omega, hb4, show (0 + 5 : Int) = 5 by omega, hb5,
        show (0 + 6 : Int) = 6 by omega, show (6 + 4 : Int) = 10 by omega, hw6, hw10,
        show aFxAndInt (108 : Int) 8 = 8 by decide, show aFxAndInt (108 : Int) 4 = 4 by decide,
        show aFxAndInt (108 : Int) 1 = 0 by decide,
        show lz4_checked_bd_max_bytes_typed 64 = 65536 by decide] at hstd
    have hstd' := hstd (by decide) (by decide) (by decide) (by decide)
      (by simp only [show ¬ ((8 : Int) = 0) by omega, show ¬ ((0 : Int) = 1) by omega, ↓reduceDIte,
                     show (6 + 8 + 0 : Int) = 14 by omega,
                     show (14 - 4 : Int) = 10 by omega, hhc_match, hb14])
    rw [hstd']
    simp only [show ¬ ((8 : Int) = 0) by omega, show ¬ ((4 : Int) = 0) by omega,
               show ¬ ((0 : Int) = 1) by omega, ↓reduceDIte,
               show (6 + 8 + 0 + 1 : Int) = 15 by omega, show (31 - (6 + 8 + 0) : Int) = 17 by omega,
               show (4 + 0 * 4294967296 : Int) = 4 by omega]
    -- Block 1 at cur = 15 (uncompressed 4 B)
    unfold lz4_checked_scan_blocks_into_typed
    rw [dite_eq_right (by omega), dite_eq_right (by omega), hw15]
    dsimp only; rw [dite_eq_right (by omega)]
    have hblk1 : lz4_checked_check_one_block_typed enc (15 + 4) 31 2147483652 108 65536 1024 16 0 0 = 4 := by
      unfold lz4_checked_check_one_block_typed; dsimp only; decide
    rw [hblk1, dite_eq_right (by omega)]
    -- EndMark at cur = 23
    have hcur2 : ((15 + 4) + aFxAndInt (2147483652 : Int) 2147483647) + (if _h : aFxAndInt (108 : Int) 16 = 0 then (0 : Int) else 4) = 23 := by decide
    rw [hcur2]
    unfold lz4_checked_scan_blocks_into_typed
    rw [dite_eq_right (by omega), dite_eq_right (by omega), hw23]
    dsimp only; rw [dite_eq_left (by omega)]
    -- finish-frame-into at bp = 27
    have hfin := (lz4_content_checksum_and_trailing_universal enc dirtyMeta 15 27 31 0 108 65536 1 4 1 0 1 4 true).2.2
      (by decide) (by omega) (by intro _; rfl)
      (by intro _ _; simp only [hw27, show (!(decide (aFxAndInt (108 : Int) 16 = 0))) = false by decide,
                         show (27 - 15 + 1 : Int) = 13 by omega, hchain_match])
      (Or.inl (by decide))
    exact hfin
  have hrc : lz4_checked_lz4_meta_rc_typed
      (lz4_checked_lz4_validate_frame_into_typed enc 0 31 0 1024 16 dirtyMeta) = 31 := by
    rw [hres]; exact meta_write_rc dirtyMeta hge10 31 65536 1 4 1 4 1 0 31 108
  have hvalid : lz4_checked_lz4_valid_p_typed enc 0 31 0 1024 16 = true := by
    have hiff := (lz4_valid_iff_rc_pos_universal enc dirtyMeta 0 31 0 1024 16 hge10).2.2
    exact hiff.mpr (by rw [hrc]; omega)
  refine ⟨hchk, henc_len, hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hvalid⟩
  all_goals
    rw [hres, meta_write_ref dirtyMeta hge10 31 65536 1 4 1 4 1 0 31 108 _ (by omega) (by omega)]
    rfl

private def compFrameByte (i : Nat) : Int :=
  match i with
  | 0 => 4   | 1 => 34  | 2 => 77  | 3 => 24   -- magic 0x184D2204
  | 4 => 96  | 5 => 64  | 6 => 130             -- FLG=0x60 (B.Indep), BD=0x40 (64 KiB), HC=0x82
  | 7 => 13  | 8 => 0   | 9 => 0   | 10 => 0   -- compressed block size = 13 (bit 31 = 0)
  | 11 => 67                                   -- seq 1 token 0x43 (4 lits, match len 3+4=7)
  | 12 => 65 | 13 => 66 | 14 => 67 | 15 => 68  -- 4 literals "ABCD"
  | 16 => 4  | 17 => 0                         -- offset = 4 (LE16)
  | 18 => 80                                   -- seq 2 (final) token 0x50 (5 lits, last-5 & last-12 ok)
  | 19 => 49 | 20 => 50 | 21 => 51 | 22 => 52 | 23 => 53 -- 5 final literals "12345"
  | _ => 0                                     -- [24..28) EndMark = 0

private noncomputable def witnessCompFrameBuf : List Int :=
  sparseBuf 28 compFrameByte

/-- Witness Theorem 22: valid compressed LZ4 Frame v1.6.4 (28 B) with verified `HC = 130` and
    a 13-byte compressed block containing 4 literals + back-reference match (offset 4, len 7) +
    5 final literals (satisfying last-5 and last-12 rules) is accepted with `rc = 28`, exact
    `total_decoded_bytes = 16`, 10-slot metadata `[28, 65536, 1, 16, 0, -1, 0, 0, 28, 96]`,
    and `lz4-valid? = true`. -/
theorem witness_comp_block_literal_and_match_accepted :
    let res := lz4_checked_lz4_validate_frame_into_typed witnessCompFrameBuf 0 28 0 1024 16 dirtyMeta
    lz4_checked_lz4_meta_rc_typed res = 28 ∧
    aI64VecRefTyped res 0 = 28 ∧
    aI64VecRefTyped res 1 = 65536 ∧
    aI64VecRefTyped res 2 = 1 ∧
    aI64VecRefTyped res 3 = 16 ∧
    aI64VecRefTyped res 4 = 0 ∧
    aI64VecRefTyped res 5 = -1 ∧
    aI64VecRefTyped res 6 = 0 ∧
    aI64VecRefTyped res 7 = 0 ∧
    aI64VecRefTyped res 8 = 28 ∧
    aI64VecRefTyped res 9 = 96 ∧
    lz4_checked_lz4_valid_p_typed witnessCompFrameBuf 0 28 0 1024 16 = true := by
  dsimp only
  have hlen : aU8VecLenTyped witnessCompFrameBuf = 28 := sparseBuf_len 28 compFrameByte
  have hmag : lz4_checked_get_le32_typed witnessCompFrameBuf 0 = 407708164 :=
    sparseBuf_get_le32 28 compFrameByte 0 (by omega) (by decide) (by decide) (by decide) (by decide)
  have hb4 : lz4_checked_get_u8_typed witnessCompFrameBuf 4 = 96 :=
    sparseBuf_get 28 compFrameByte 4 (by omega) (by omega) (by decide) (by decide)
  have hb5 : lz4_checked_get_u8_typed witnessCompFrameBuf 5 = 64 :=
    sparseBuf_get 28 compFrameByte 5 (by omega) (by omega) (by decide) (by decide)
  have hb6 : lz4_checked_get_u8_typed witnessCompFrameBuf 6 = 130 :=
    sparseBuf_get 28 compFrameByte 6 (by omega) (by omega) (by decide) (by decide)
  have hw7 : lz4_checked_get_le32_typed witnessCompFrameBuf 7 = 13 :=
    sparseBuf_get_le32 28 compFrameByte 7 (by omega) (by decide) (by decide) (by decide) (by decide)
  have hb11 : lz4_checked_get_u8_typed witnessCompFrameBuf 11 = 67 :=
    sparseBuf_get 28 compFrameByte 11 (by omega) (by omega) (by decide) (by decide)
  have ho16 : lz4_checked_get_le16_typed witnessCompFrameBuf 16 = 4 :=
    sparseBuf_get_le16 28 compFrameByte 16 (by omega) (by decide) (by decide)
  have hb18 : lz4_checked_get_u8_typed witnessCompFrameBuf 18 = 80 :=
    sparseBuf_get 28 compFrameByte 18 (by omega) (by omega) (by decide) (by decide)
  have hw24 : lz4_checked_get_le32_typed witnessCompFrameBuf 24 = 0 :=
    sparseBuf_get_le32 28 compFrameByte 24 (by omega) (by decide) (by decide) (by decide) (by decide)
  have hhc : aFxAndInt (aFxShrInt (lz4_checked_lz4_xxh32_typed witnessCompFrameBuf 4 2) 8) 255 = 130 := by
    unfold lz4_checked_lz4_xxh32_typed
    rw [dite_eq_right (by rw [hlen]; decide)]
    dsimp only; rw [dite_eq_left (by omega)]
    unfold lz4_checked_xxh_tail_loop_typed; rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega), hb4]
    unfold lz4_checked_xxh_tail_loop_typed; rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega), show (4 + 1 : Int) = 5 by omega, hb5]
    unfold lz4_checked_xxh_tail_loop_typed; rw [dite_eq_left (by omega)]
    have hs1_c1 : lz4_checked_xxh_step1_typed 374761395 96 = 1161245989 :=
      xxh_step1_val 374761395 96 1617355360 1992116755 3931151285 1161245989
        (by decide) (by decide) (by decide) (by decide)
    have hs1_c2 : lz4_checked_xxh_step1_typed 1161245989 64 = 769165302 :=
      xxh_step1_val 1161245989 64 2509892672 3671138661 2299211478 769165302
        (by decide) (by decide) (by decide) (by decide)
    have hav_c : lz4_checked_xxh_avalanche_typed 769165302 = 807043688 :=
      xxh_avalanche_val 769165302 769165302 769186887 2244700929 2244953434 807055986 807043688
        (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
    rw [show lz4_checked_add32_typed 374761393 2 = 374761395 by decide, hs1_c1, hs1_c2, hav_c]
    decide
  have hcomp_dec : lz4_checked_validate_comp_block_typed witnessCompFrameBuf 11 24 0 0 65536 1024 true (-1) 13 (by omega) = 16 := by
    -- Sequence 1 at p = 11: token 0x43 (4 lits, match len 7, offset 4)
    unfold lz4_checked_validate_comp_block_typed
    rw [dite_eq_right (by omega), dite_eq_right (by omega)]
    have hlp1 : lz4_checked_parse_lit_typed witnessCompFrameBuf 11 24 0 0 65536 1024 = 83886084 := by
      unfold lz4_checked_parse_lit_typed; rw [hb11]; decide
    have hmp1 : lz4_checked_parse_match_typed witnessCompFrameBuf 11 16 24 4 0 65536 1024 true = 33554439 := by
      unfold lz4_checked_parse_match_typed; rw [dite_eq_right (by omega), ho16, hb11]; decide
    dsimp only
    rw [hlp1, dite_eq_right (by omega)]
    rw [show lz4_checked_pack_val_typed 83886084 = 4 by decide,
        show lz4_checked_pack_cons_typed 83886084 = 5 by decide,
        show (11 + 5 : Int) = 16 by omega, show (0 + 4 : Int) = 4 by omega,
        dite_eq_right (by omega), hmp1, dite_eq_right (by omega),
        show lz4_checked_pack_cons_typed 33554439 = 2 by decide,
        show lz4_checked_pack_val_typed 33554439 = 7 by decide,
        show (16 + 2 : Int) = 18 by omega, show (4 + 7 : Int) = 11 by omega]
    -- Sequence 2 (final) at p = 18: token 0x50 (5 lits -> r = 24 = blk_end)
    unfold lz4_checked_validate_comp_block_typed
    rw [dite_eq_right (by omega), dite_eq_right (by omega)]
    have hlp2 : lz4_checked_parse_lit_typed witnessCompFrameBuf 18 24 11 0 65536 1024 = 100663301 := by
      unfold lz4_checked_parse_lit_typed; rw [hb18]; decide
    dsimp only
    rw [hlp2, dite_eq_right (by omega),
        show lz4_checked_pack_val_typed 100663301 = 5 by decide,
        show lz4_checked_pack_cons_typed 100663301 = 6 by decide,
        show (18 + 6 : Int) = 24 by omega, dite_eq_left rfl]
    decide
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hres : lz4_checked_lz4_validate_frame_into_typed witnessCompFrameBuf 0 28 0 1024 16 dirtyMeta =
      lz4_checked_meta_write_typed dirtyMeta 28 65536 1 16 0 (-1) 0 0 28 96 := by
    rw [(lz4_validate_bad_args_and_magic_universal witnessCompFrameBuf dirtyMeta 0 28 0 1024 16 hge10).2.2.1
          (by omega) (by omega) (by rw [hlen]; omega) (by omega) (by omega) (by omega) (by omega) (by omega) hmag]
    have hstd := (lz4_header_checksum_hc_mismatch_universal witnessCompFrameBuf dirtyMeta 0 28 0 1024 16
      (by omega) (by rw [show (0 + 4 : Int) = 4 by omega, hb4]; decide)
      (by rw [show (0 + 5 : Int) = 5 by omega, hb5]; decide)).2
    simp only [show (0 + 4 : Int) = 4 by omega, hb4, show (0 + 5 : Int) = 5 by omega, hb5,
        show (0 + 6 : Int) = 6 by omega,
        show aFxAndInt (96 : Int) 8 = 0 by decide, show aFxAndInt (96 : Int) 4 = 0 by decide,
        show aFxAndInt (96 : Int) 1 = 0 by decide,
        show lz4_checked_bd_max_bytes_typed 64 = 65536 by decide] at hstd
    have hstd' := hstd (by decide) (by decide) (by decide) (by decide)
      (by simp only [show ¬ ((0 : Int) = 1) by omega, ↓reduceDIte, show (6 + 0 + 0 : Int) = 6 by omega,
                     show (6 - 4 : Int) = 2 by omega, hhc, hb6])
    rw [hstd']
    simp only [show ¬ ((0 : Int) = 1) by omega, ↓reduceDIte,
               show (6 + 0 + 0 + 1 : Int) = 7 by omega, show (28 - (6 + 0 + 0) : Int) = 22 by omega]
    -- Block 1 at cur = 7 (compressed 13 B -> decoded 16 B)
    unfold lz4_checked_scan_blocks_into_typed
    rw [dite_eq_right (by omega), dite_eq_right (by omega), hw7]
    dsimp only; rw [dite_eq_right (by omega)]
    have hblk1 : lz4_checked_check_one_block_typed witnessCompFrameBuf (7 + 4) 28 13 96 65536 1024 16 0 0 = 16 := by
      unfold lz4_checked_check_one_block_typed; dsimp only
      rw [dite_eq_right (by omega), dite_eq_right (by decide), dite_eq_right (by decide),
          dite_eq_right (by decide), dite_eq_right (by decide), dite_eq_right (by decide)]
      simp only [show (7 + 4 : Int) = 11 by omega, show aFxAndInt (13 : Int) 2147483647 = 13 by decide,
          show (11 + 13 : Int) = 24 by omega, show (!(decide (aFxAndInt (96 : Int) 32 = 0))) = true by decide]
      exact hcomp_dec
    rw [hblk1, dite_eq_right (by omega)]
    have hcur2 : ((7 + 4) + aFxAndInt (13 : Int) 2147483647) + (if _h : aFxAndInt (96 : Int) 16 = 0 then (0 : Int) else 4) = 24 := by decide
    rw [hcur2]
    -- EndMark at cur = 24
    unfold lz4_checked_scan_blocks_into_typed
    rw [dite_eq_right (by omega), dite_eq_right (by omega), hw24]
    dsimp only; rw [dite_eq_left (by omega)]
    -- finish-frame-into at bp = 28
    exact (lz4_content_checksum_and_trailing_universal witnessCompFrameBuf dirtyMeta 7 28 28 0 96 65536 0 (-1) 0 0 1 16 false).2.2
      (by decide) (by omega) (by decide) (by decide) (Or.inl (by decide))
  have hrc : lz4_checked_lz4_meta_rc_typed
      (lz4_checked_lz4_validate_frame_into_typed witnessCompFrameBuf 0 28 0 1024 16 dirtyMeta) = 28 := by
    rw [hres]; exact meta_write_rc dirtyMeta hge10 28 65536 1 16 0 (-1) 0 0 28 96
  have hvalid : lz4_checked_lz4_valid_p_typed witnessCompFrameBuf 0 28 0 1024 16 = true := by
    have hiff := (lz4_valid_iff_rc_pos_universal witnessCompFrameBuf dirtyMeta 0 28 0 1024 16 hge10).2.2
    exact hiff.mpr (by rw [hrc]; omega)
  refine ⟨hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hvalid⟩
  all_goals
    rw [hres, meta_write_ref dirtyMeta hge10 28 65536 1 16 0 (-1) 0 0 28 96 _ (by omega) (by omega)]
    rfl

private def skipFrameByte (i : Nat) : Int :=
  match i with
  | 0 => 80 | 1 => 42 | 2 => 77 | 3 => 24   -- skippable magic 0x184D2A50
  | 4 => 4  | 5 => 0  | 6 => 0  | 7 => 0    -- payload size = 4
  | 8 => 1  | 9 => 2  | 10 => 3 | 11 => 4   -- 4-byte skippable payload
  | _ => 0

private noncomputable def witnessSkipFrameBuf : List Int :=
  sparseBuf 12 skipFrameByte

/-- Witness Theorem 23: valid skippable frame (`0x184D2A50`, 4-byte payload, 12 B total) is
    accepted under `flags = 0` with `rc = 12`, exact 10-slot metadata
    `[12, 0, 0, 0, 0, -1, 0, 0, 12, 0]`, and `lz4-valid? = true`, AND rejected with `rc = -9`
    under `FLAG-FORBID-SKIPPABLE` (`flags = 4`). -/
theorem witness_skippable_frame_accepted_and_forbid :
    let res := lz4_checked_lz4_validate_frame_into_typed witnessSkipFrameBuf 0 12 0 1024 16 dirtyMeta
    let res_forbid := lz4_checked_lz4_validate_frame_into_typed witnessSkipFrameBuf 0 12 4 1024 16 dirtyMeta
    lz4_checked_lz4_meta_rc_typed res = 12 ∧
    aI64VecRefTyped res 0 = 12 ∧
    aI64VecRefTyped res 1 = 0 ∧
    aI64VecRefTyped res 2 = 0 ∧
    aI64VecRefTyped res 3 = 0 ∧
    aI64VecRefTyped res 4 = 0 ∧
    aI64VecRefTyped res 5 = -1 ∧
    aI64VecRefTyped res 6 = 0 ∧
    aI64VecRefTyped res 7 = 0 ∧
    aI64VecRefTyped res 8 = 12 ∧
    aI64VecRefTyped res 9 = 0 ∧
    lz4_checked_lz4_valid_p_typed witnessSkipFrameBuf 0 12 0 1024 16 = true ∧
    lz4_checked_lz4_meta_rc_typed res_forbid = -9 := by
  dsimp only
  have hlen : aU8VecLenTyped witnessSkipFrameBuf = 12 := sparseBuf_len 12 skipFrameByte
  have hmag : lz4_checked_get_le32_typed witnessSkipFrameBuf 0 = 407710288 :=
    sparseBuf_get_le32 12 skipFrameByte 0 (by omega) (by decide) (by decide) (by decide) (by decide)
  have hssz : lz4_checked_get_le32_typed witnessSkipFrameBuf 4 = 4 :=
    sparseBuf_get_le32 12 skipFrameByte 4 (by omega) (by decide) (by decide) (by decide) (by decide)
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hres : lz4_checked_lz4_validate_frame_into_typed witnessSkipFrameBuf 0 12 0 1024 16 dirtyMeta =
      lz4_checked_meta_write_typed dirtyMeta 12 0 0 0 0 (-1) 0 0 12 0 := by
    rw [(lz4_validate_bad_args_and_magic_universal witnessSkipFrameBuf dirtyMeta 0 12 0 1024 16 hge10).2.2.2
          (by omega) (by omega) (by rw [hlen]; omega) (by omega) (by omega) (by omega) (by omega) (by omega)
          (by rw [hmag]; omega) (by rw [hmag]; decide)]
    have hok := (lz4_skippable_frame_rules_universal witnessSkipFrameBuf dirtyMeta 0 12 0).2.2
      (by decide) (by omega) (by rw [show (0 + 4 : Int) = 4 by omega, hssz]; omega)
      (Or.inl (by rw [show (0 + 4 : Int) = 4 by omega, hssz]; omega))
    rw [show (0 + 4 : Int) = 4 by omega, hssz, show (0 + 8 + 4 : Int) = 12 by omega] at hok
    exact hok
  have hforb : lz4_checked_lz4_validate_frame_into_typed witnessSkipFrameBuf 0 12 4 1024 16 dirtyMeta =
      lz4_checked_meta_fail_typed dirtyMeta (-9) := by
    rw [(lz4_validate_bad_args_and_magic_universal witnessSkipFrameBuf dirtyMeta 0 12 4 1024 16 hge10).2.2.2
          (by omega) (by omega) (by rw [hlen]; omega) (by omega) (by omega) (by omega) (by omega) (by omega)
          (by rw [hmag]; omega) (by rw [hmag]; decide)]
    exact (lz4_skippable_frame_rules_universal witnessSkipFrameBuf dirtyMeta 0 12 4).1 (Or.inl (by decide))
  have hrc : lz4_checked_lz4_meta_rc_typed
      (lz4_checked_lz4_validate_frame_into_typed witnessSkipFrameBuf 0 12 0 1024 16 dirtyMeta) = 12 := by
    rw [hres]; exact meta_write_rc dirtyMeta hge10 12 0 0 0 0 (-1) 0 0 12 0
  have hrc_forb : lz4_checked_lz4_meta_rc_typed
      (lz4_checked_lz4_validate_frame_into_typed witnessSkipFrameBuf 0 12 4 1024 16 dirtyMeta) = -9 := by
    rw [hforb]; exact meta_fail_rc_typed dirtyMeta (-9) hge10
  have hvalid : lz4_checked_lz4_valid_p_typed witnessSkipFrameBuf 0 12 0 1024 16 = true := by
    have hiff := (lz4_valid_iff_rc_pos_universal witnessSkipFrameBuf dirtyMeta 0 12 0 1024 16 hge10).2.2
    exact hiff.mpr (by rw [hrc]; omega)
  refine ⟨hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hvalid, hrc_forb⟩
  all_goals
    rw [hres, meta_write_ref dirtyMeta hge10 12 0 0 0 0 (-1) 0 0 12 0 _ (by omega) (by omega)]
    rfl

end Lz4CheckedProof

#print axioms Lz4CheckedProof.lz4_flags_and_bounds_exact_universal
#print axioms Lz4CheckedProof.lz4_meta_undersized_and_reuse_hygiene_universal
#print axioms Lz4CheckedProof.lz4_validate_bad_args_and_magic_universal
#print axioms Lz4CheckedProof.lz4_flg_bd_header_rules_universal
#print axioms Lz4CheckedProof.lz4_header_csize_dict_hc_truncation_universal
#print axioms Lz4CheckedProof.lz4_xxh32_range_bounds_universal
#print axioms Lz4CheckedProof.lz4_header_checksum_hc_mismatch_universal
#print axioms Lz4CheckedProof.lz4_block_framing_truncation_and_checksum_universal
#print axioms Lz4CheckedProof.lz4_comp_block_scan_ext_and_parse_len_universal
#print axioms Lz4CheckedProof.lz4_comp_block_parse_lit_universal
#print axioms Lz4CheckedProof.lz4_comp_block_parse_match_universal
#print axioms Lz4CheckedProof.lz4_comp_block_end_rules_and_step_universal
#print axioms Lz4CheckedProof.lz4_bomb_caps_and_csize_mismatch_universal
#print axioms Lz4CheckedProof.lz4_skippable_frame_rules_universal
#print axioms Lz4CheckedProof.lz4_content_checksum_and_trailing_universal
#print axioms Lz4CheckedProof.lz4_validate_into_error_hygiene_universal
#print axioms Lz4CheckedProof.lz4_valid_iff_rc_pos_universal
#print axioms Lz4CheckedProof.lz4_encode_uncomp_size_and_check_universal
#print axioms Lz4CheckedProof.lz4_encode_uncomp_into_error_untouched_universal
#print axioms Lz4CheckedProof.witness_xxh32_empty_vector
#print axioms Lz4CheckedProof.witness_encode_uncomp_roundtrip
#print axioms Lz4CheckedProof.witness_comp_block_literal_and_match_accepted
#print axioms Lz4CheckedProof.witness_skippable_frame_accepted_and_forbid
