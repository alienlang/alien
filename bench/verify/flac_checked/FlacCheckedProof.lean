-- @alien-proof: extracted
/-
  FlacCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero custom axioms,
  pure typed extraction) formal proofs for `lib/flac_checked.aln` (RFC 9639 FLAC
  Lossless Audio Framing, Metadata Block Chain & CRC-8 Frame-Sync Checked Codec +
  Canonical Silent Encoder), extracted mechanically into `FlacCheckedExtracted.lean`
  (52/52 typed roots).
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import FlacCheckedExtracted

namespace FlacCheckedProof
open AlienPrelude FlacCheckedExtracted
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
    aI64VecLenTyped (flac_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold flac_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (flac_checked_put_i64_typed mt i v) i = v := by
  unfold flac_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (flac_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold flac_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem clear_short_meta_len (mt : List Int) (i n rem : Int) (hrem : rem ≥ 0) :
    aI64VecLenTyped (flac_checked_clear_short_meta_typed mt i n rem hrem) = aI64VecLenTyped mt := by
  fun_induction flac_checked_clear_short_meta_typed mt i n rem hrem
  · rfl
  · rfl
  · rename_i ih
    rw [ih, put_i64_len]

private theorem clear_short_meta_ref_lt (mt : List Int) (i n rem j : Int) (hrem : rem ≥ 0)
    (hj0 : 0 ≤ j) (hji : j < i) :
    aI64VecRefTyped (flac_checked_clear_short_meta_typed mt i n rem hrem) j = aI64VecRefTyped mt j := by
  fun_induction flac_checked_clear_short_meta_typed mt i n rem hrem
  · rfl
  · rfl
  · rename_i ih
    rw [ih (by omega), put_i64_ref_ne _ _ _ _ hj0 (by omega)]

private theorem clear_short_meta_ref_in (mt : List Int) (i n rem j : Int) (hrem : rem ≥ 0)
    (hi0 : 0 ≤ i) (hle : i ≤ j) (hj1 : j < n) (hn : n ≤ aI64VecLenTyped mt) (hrm : n - i ≤ rem) :
    aI64VecRefTyped (flac_checked_clear_short_meta_typed mt i n rem hrem) j = -1 := by
  fun_induction flac_checked_clear_short_meta_typed mt i n rem hrem
  · omega
  · omega
  · rename_i mt1 i1 rem1 hrem1 hlt hgt ih
    by_cases hjeq : j = i1
    · subst hjeq
      rw [clear_short_meta_ref_lt _ _ _ _ _ _ (by omega) (by omega)]
      exact put_i64_ref_same mt1 j (-1) (by omega) (by omega)
    · exact ih (by omega) (by omega) (by rw [put_i64_len]; omega) (by omega)

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (flac_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold flac_checked_meta_write_typed; dsimp only; split
  · exact clear_short_meta_len mt 0 (aI64VecLenTyped mt) (aI64VecLenTyped mt) (by
      unfold aI64VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _)
  · repeat rw [put_i64_len]

private theorem meta_fail_len (mt : List Int) (e : Int) :
    aI64VecLenTyped (flac_checked_meta_fail_typed mt e) = aI64VecLenTyped mt := by
  unfold flac_checked_meta_fail_typed; dsimp only; split
  · exact clear_short_meta_len mt 0 (aI64VecLenTyped mt) (aI64VecLenTyped mt) (by
      unfold aI64VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _)
  · exact meta_write_len mt e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (flac_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold flac_checked_meta_write_typed; dsimp only
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_write_rc (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    flac_checked_flac_meta_rc_typed
      (flac_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 := by
  have hlen := meta_write_len mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9
  unfold flac_checked_flac_meta_rc_typed flac_checked_get_i64_typed
  rw [hlen]
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
  exact meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)

private theorem meta_fail_rc (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    flac_checked_flac_meta_rc_typed (flac_checked_meta_fail_typed mt e) = e := by
  unfold flac_checked_meta_fail_typed; dsimp only
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  exact meta_write_rc mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)

private theorem meta_fail_ref_hi (mt : List Int) (e j : Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (hj1 : 1 ≤ j) (hj10 : j < 10) :
    aI64VecRefTyped (flac_checked_meta_fail_typed mt e) j = -1 := by
  unfold flac_checked_meta_fail_typed; dsimp only
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  rw [meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) j (by omega) hj10]
  simp only [show j ≠ 0 by omega, ↓reduceIte, ite_self]

private theorem u8Len_nonneg (xs : List Int) : 0 ≤ aU8VecLenTyped xs := by
  unfold aU8VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _

private theorem i64Len_nonneg (xs : List Int) : 0 ≤ aI64VecLenTyped xs := by
  unfold aI64VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem put_u8_len (xs : List Int) (i v : Int) :
    aU8VecLenTyped (flac_checked_put_u8_typed xs i v) = aU8VecLenTyped xs := by
  unfold flac_checked_put_u8_typed; split
  · exact u8Len_set xs i v
  · rfl

private theorem put_be16_len (xs : List Int) (p v : Int) :
    aU8VecLenTyped (flac_checked_put_be16_typed xs p v) = aU8VecLenTyped xs := by
  unfold flac_checked_put_be16_typed; repeat rw [put_u8_len]

private theorem put_be24_len (xs : List Int) (p v : Int) :
    aU8VecLenTyped (flac_checked_put_be24_typed xs p v) = aU8VecLenTyped xs := by
  unfold flac_checked_put_be24_typed; rw [put_u8_len, put_be16_len]

private theorem put_be32_len (xs : List Int) (p v : Int) :
    aU8VecLenTyped (flac_checked_put_be32_typed xs p v) = aU8VecLenTyped xs := by
  unfold flac_checked_put_be32_typed; repeat rw [put_be16_len]

private theorem zero_u8_loop_len (dst : List Int) (p n rem : Int) (hrem : rem ≥ 0) :
    aU8VecLenTyped (flac_checked_zero_u8_loop_typed dst p n rem hrem) = aU8VecLenTyped dst := by
  fun_induction flac_checked_zero_u8_loop_typed dst p n rem hrem
  · rfl
  · rfl
  · rename_i ih; rw [ih, put_u8_len]

private theorem write_streaminfo_len (dst : List Int) (wp rate ch bps bs fs : Int) :
    aU8VecLenTyped (flac_checked_write_streaminfo_typed dst wp rate ch bps bs fs) = aU8VecLenTyped dst := by
  unfold flac_checked_write_streaminfo_typed; dsimp only
  rw [zero_u8_loop_len]
  repeat (first | rw [put_be32_len] | rw [put_be24_len] | rw [put_be16_len] | rw [put_u8_len])

private theorem get_u8_bounds (buf : List Int) (i : Int) :
    0 ≤ flac_checked_get_u8_typed buf i ∧ flac_checked_get_u8_typed buf i ≤ 255 := by
  unfold flac_checked_get_u8_typed
  split
  · unfold aU8VecRefTyped aU8Wrap; dsimp only; split <;> (try split) <;> omega
  · omega

private theorem get_be16_bounds (buf : List Int) (p : Int) :
    0 ≤ flac_checked_get_be16_typed buf p ∧ flac_checked_get_be16_typed buf p ≤ 65535 := by
  unfold flac_checked_get_be16_typed
  have h0 := get_u8_bounds buf p
  have h1 := get_u8_bounds buf (p + 1)
  omega

private theorem get_be24_bounds (buf : List Int) (p : Int) :
    0 ≤ flac_checked_get_be24_typed buf p ∧ flac_checked_get_be24_typed buf p ≤ 16777215 := by
  unfold flac_checked_get_be24_typed
  have h0 := get_u8_bounds buf p
  have h1 := get_u8_bounds buf (p + 1)
  have h2 := get_u8_bounds buf (p + 2)
  omega

private theorem get_be32_bounds (buf : List Int) (p : Int) :
    0 ≤ flac_checked_get_be32_typed buf p ∧ flac_checked_get_be32_typed buf p ≤ 4294967295 := by
  unfold flac_checked_get_be32_typed
  have h0 := get_u8_bounds buf p
  have h1 := get_u8_bounds buf (p + 1)
  have h2 := get_u8_bounds buf (p + 2)
  have h3 := get_u8_bounds buf (p + 3)
  omega

private theorem get_le32_bounds (buf : List Int) (p : Int) :
    0 ≤ flac_checked_get_le32_typed buf p ∧ flac_checked_get_le32_typed buf p ≤ 4294967295 := by
  unfold flac_checked_get_le32_typed
  have h0 := get_u8_bounds buf p
  have h1 := get_u8_bounds buf (p + 1)
  have h2 := get_u8_bounds buf (p + 2)
  have h3 := get_u8_bounds buf (p + 3)
  omega

/-! ## Section 2: Universal Structural & Anti-CVE Theorems (Theorems 1..19) -/

/-- Universal Theorem 1: exact specification of `flac-flags-valid?` (`0 <= flags <= 31`,
    bits 1 and 2 mutually exclusive), overflow-free `check-bounds`/`check-span`,
    and total `get-u8`/`get-be16`/`get-be24`/`get-be32`/`get-le32` range bounds. -/
theorem flac_flags_and_bounds_exact_universal (buf : List Int) (flags n pos end_ k i p : Int) :
    (flac_checked_flac_flags_valid_p_typed flags = true ↔
      0 ≤ flags ∧ flags ≤ 31 ∧
      ¬ (flac_checked_flag_set_p_typed flags 1 = true ∧
         flac_checked_flag_set_p_typed flags 2 = true)) ∧
    (flac_checked_check_bounds_typed n pos end_ = true ↔ 0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ n) ∧
    (flac_checked_check_span_typed n pos k = true ↔ 0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ k ∧ k ≤ n - pos) ∧
    (0 ≤ flac_checked_get_u8_typed buf i ∧ flac_checked_get_u8_typed buf i ≤ 255) ∧
    (0 ≤ flac_checked_get_be16_typed buf p ∧ flac_checked_get_be16_typed buf p ≤ 65535) ∧
    (0 ≤ flac_checked_get_be24_typed buf p ∧ flac_checked_get_be24_typed buf p ≤ 16777215) ∧
    (0 ≤ flac_checked_get_be32_typed buf p ∧ flac_checked_get_be32_typed buf p ≤ 4294967295) ∧
    (0 ≤ flac_checked_get_le32_typed buf p ∧ flac_checked_get_le32_typed buf p ≤ 4294967295) := by
  refine ⟨?_, ?_, ?_, get_u8_bounds buf i, get_be16_bounds buf p, get_be24_bounds buf p,
          get_be32_bounds buf p, get_le32_bounds buf p⟩
  · unfold flac_checked_flac_flags_valid_p_typed
    by_cases h0 : flags ≥ 0
    · by_cases h1 : flags ≤ 31
      · simp only [h0, h1, ↓reduceDIte]
        cases hf1 : flac_checked_flag_set_p_typed flags 1 <;>
        cases hf2 : flac_checked_flag_set_p_typed flags 2 <;> simp [h0, h1]
      · simp only [h0, h1, ↓reduceDIte, Bool.false_eq_true, false_iff]; intro ⟨_, _, _⟩; omega
    · simp only [h0, ↓reduceDIte, Bool.false_eq_true, false_iff]; intro ⟨_, _, _⟩; omega
  · unfold flac_checked_check_bounds_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega
  · unfold flac_checked_check_span_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega

/-- Universal Theorem 2: `flac-meta-new` length 10, `flac-meta-rc` threshold 10 (`< 10 -> -1`),
    undersized `0..9`-slot `clear-short-meta` clearing every available slot to `-1`, and
    10-slot stale-reuse clearing on error (`meta-fail` clears slots `1..9` to `-1` and
    `meta-write` overwrites all 10 slots independently of stale contents). -/
theorem flac_meta_undersized_and_reuse_hygiene_universal
    (mt : List Int) (err s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped flac_checked_flac_meta_new_typed = 10 ∧
    flac_checked_flac_meta_rc_typed flac_checked_flac_meta_new_typed = -1 ∧
    (aI64VecLenTyped mt < 10 →
      flac_checked_flac_meta_rc_typed mt = -1 ∧
      aI64VecLenTyped (flac_checked_meta_fail_typed mt err) = aI64VecLenTyped mt ∧
      flac_checked_flac_meta_rc_typed (flac_checked_meta_fail_typed mt err) = -1 ∧
      (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped mt →
        aI64VecRefTyped (flac_checked_meta_fail_typed mt err) j = -1) ∧
      (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped mt →
        aI64VecRefTyped (flac_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j = -1)) ∧
    aI64VecLenTyped (flac_checked_meta_fail_typed mt err) = aI64VecLenTyped mt ∧
    (10 ≤ aI64VecLenTyped mt →
      flac_checked_flac_meta_rc_typed (flac_checked_meta_fail_typed mt err) = err ∧
      aI64VecRefTyped (flac_checked_meta_fail_typed mt err) 0 = err ∧
      (∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped (flac_checked_meta_fail_typed mt err) j = -1) ∧
      (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 → ∀ j : Int, 0 ≤ j → j < 10 →
        aI64VecRefTyped (flac_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j =
        aI64VecRefTyped (flac_checked_meta_write_typed mt2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j)) := by
  have hnn := i64Len_nonneg mt
  refine ⟨by decide, by decide, ?_, meta_fail_len mt err, ?_⟩
  · intro hlt
    refine ⟨?_, meta_fail_len mt err, ?_, ?_, ?_⟩
    · unfold flac_checked_flac_meta_rc_typed; simp only [hlt, ↓reduceDIte]
    · unfold flac_checked_flac_meta_rc_typed; rw [meta_fail_len]; simp only [hlt, ↓reduceDIte]
    · intro j hj0 hj1
      unfold flac_checked_meta_fail_typed; dsimp only; simp only [hlt, ↓reduceDIte]
      exact clear_short_meta_ref_in mt 0 (aI64VecLenTyped mt) (aI64VecLenTyped mt) j hnn
        (by omega) hj0 hj1 (by omega) (by omega)
    · intro j hj0 hj1
      unfold flac_checked_meta_write_typed; dsimp only; simp only [hlt, ↓reduceDIte]
      exact clear_short_meta_ref_in mt 0 (aI64VecLenTyped mt) (aI64VecLenTyped mt) j hnn
        (by omega) hj0 hj1 (by omega) (by omega)
  · intro hge
    have h0 : aI64VecRefTyped (flac_checked_meta_fail_typed mt err) 0 = err := by
      unfold flac_checked_meta_fail_typed; dsimp only
      simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
      rw [meta_write_ref mt hge _ _ _ _ _ _ _ _ _ _ 0 (by omega) (by omega)]; rfl
    refine ⟨meta_fail_rc mt err hge, h0, fun j hj1 hj10 => meta_fail_ref_hi mt err j hge hj1 hj10,
      fun mt2 hge2 j hj0 hj10 => by
        rw [meta_write_ref mt hge s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 j hj0 hj10,
            meta_write_ref mt2 hge2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 j hj0 hj10]⟩

/-- Universal Theorem 3: exact `"fLaC"` magic check (`66 4C 61 43` = `102, 76, 97, 67`) and
    `< 42 B` truncation or bad magic failing closed with `-2` in `flac-parse-streaminfo-into`. -/
theorem flac_magic_and_truncation_universal
    (buf mt : List Int) (pos end_ max_rate max_ch max_bs max_samples : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    (flac_checked_flac_has_magic_p_typed buf pos end_ = true ↔
      flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true ∧
      end_ - pos ≥ 4 ∧
      flac_checked_get_u8_typed buf pos = 102 ∧
      flac_checked_get_u8_typed buf (pos + 1) = 76 ∧
      flac_checked_get_u8_typed buf (pos + 2) = 97 ∧
      flac_checked_get_u8_typed buf (pos + 3) = 67) ∧
    (flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true →
     flac_checked_streaminfo_caps_ok_p_typed max_rate max_ch max_bs max_samples = true →
     (end_ - pos < 42 ∨ flac_checked_flac_has_magic_p_typed buf pos end_ = false) →
      flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rate max_ch max_bs max_samples mt =
        flac_checked_meta_fail_typed mt (-2)) := by
  constructor
  · unfold flac_checked_flac_has_magic_p_typed
    constructor
    · intro h
      split at h
      · split at h
        · split at h
          · split at h
            · split at h
              · simp only [decide_eq_true_eq] at h; exact ⟨by assumption, by assumption, by assumption, by assumption, by assumption, h⟩
              · cases h
            · cases h
          · cases h
        · cases h
      · cases h
    · intro ⟨hcb, hlen, h0, h1, h2, h3⟩
      simp only [hcb, hlen, h0, h1, h2, h3, decide_true, ↓reduceDIte]
  · intro hcb hcaps hbad
    unfold flac_checked_flac_parse_streaminfo_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hcaps,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rcases hbad with hlt | hnomagic
    · simp only [hlt, ↓reduceDIte]
    · by_cases hlt : end_ - pos < 42
      · simp only [hlt, ↓reduceDIte]
      · simp only [hlt, hnomagic, Bool.not_false, ↓reduceDIte]

/-- Universal Theorem 4: mandatory first `STREAMINFO` (type `0`, length `== 34`) in
    `flac-parse-streaminfo-into` and duplicate `STREAMINFO` (`ty = 0`) rejection in
    `check-meta-block` / `walk-meta-blocks` all fail closed with `-3`. -/
theorem flac_streaminfo_mandatory_and_duplicate_universal
    (buf mt : List Int) (pos end_ max_rate max_ch max_bs max_samples : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    (flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true →
     flac_checked_streaminfo_caps_ok_p_typed max_rate max_ch max_bs max_samples = true →
     end_ - pos ≥ 42 →
     flac_checked_flac_has_magic_p_typed buf pos end_ = true →
     (aFxAndInt (flac_checked_get_u8_typed buf (pos + 4)) 127 ≠ 0 ∨
      flac_checked_get_be24_typed buf (pos + 5) ≠ 34) →
      flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rate max_ch max_bs max_samples mt =
        flac_checked_meta_fail_typed mt (-3)) ∧
    (∀ (body blen seen flags max_c max_p : Int),
      flac_checked_check_meta_block_typed buf 0 body blen seen flags max_c max_p = -3) := by
  constructor
  · intro hcb hcaps hlen hmag hbad
    unfold flac_checked_flac_parse_streaminfo_into_typed
    have hcond : ((!(decide (aFxAndInt (flac_checked_get_u8_typed buf (pos + 4)) 127 = 0))) ||
                  (!(decide (flac_checked_get_be24_typed buf (pos + 5) = 34)))) = true := by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; exact hbad
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hcaps,
               show ¬ (end_ - pos < 42) by omega, hmag,
               Bool.not_true, Bool.false_eq_true, hcond, ↓reduceDIte]
  · intro body blen seen flags max_c max_p
    unfold flac_checked_check_meta_block_typed; simp

/-- Universal Theorem 5: exact `STREAMINFO` field bounds (`-4` on any out-of-range block size,
    frame size ordering, sample rate, channel count, bits per sample, or total samples;
    else exact 10-slot `meta-write` with `rc = pos + 42`). -/
theorem flac_streaminfo_bounds_universal
    (buf mt : List Int) (pos end_ max_rate max_ch max_bs max_samples : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt)
    (hcb : flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true)
    (hcaps : flac_checked_streaminfo_caps_ok_p_typed max_rate max_ch max_bs max_samples = true)
    (hlen : end_ - pos ≥ 42)
    (hmag : flac_checked_flac_has_magic_p_typed buf pos end_ = true)
    (hty : aFxAndInt (flac_checked_get_u8_typed buf (pos + 4)) 127 = 0)
    (hblen : flac_checked_get_be24_typed buf (pos + 5) = 34) :
    let si := pos + 8
    let minb := flac_checked_get_be16_typed buf si
    let maxb := flac_checked_get_be16_typed buf (si + 2)
    let minf := flac_checked_get_be24_typed buf (si + 4)
    let maxf := flac_checked_get_be24_typed buf (si + 7)
    let w := flac_checked_get_be32_typed buf (si + 10)
    let rate := aFxShrInt w 12
    let ch := aFxAndInt (aFxShrInt w 9) 7 + 1
    let bps := aFxAndInt (aFxShrInt w 4) 31 + 1
    let total := aFxAndInt w 15 * 4294967296 + flac_checked_get_be32_typed buf (si + 14)
    flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rate max_ch max_bs max_samples mt =
      if (minb < 16 ∨ maxb < minb ∨ maxb > max_bs ∨ (maxf > 0 ∧ minf > maxf) ∨
          rate = 0 ∨ rate > max_rate ∨ ch < 1 ∨ ch > max_ch ∨
          bps < 4 ∨ bps > 32 ∨ total > max_samples)
      then flac_checked_meta_fail_typed mt (-4)
      else flac_checked_meta_write_typed mt (pos + 42) rate ch bps total minb maxb 1 (pos + 42) 1 := by
  dsimp only
  unfold flac_checked_flac_parse_streaminfo_into_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hcaps,
             show ¬ (end_ - pos < 42) by omega, hmag, hty, hblen,
             decide_true, Bool.not_true, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
  split <;> rename_i h
  · simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq] at h
    have hp : (flac_checked_get_be16_typed buf (pos + 8) < 16 ∨
               flac_checked_get_be16_typed buf (pos + 8 + 2) < flac_checked_get_be16_typed buf (pos + 8) ∨
               flac_checked_get_be16_typed buf (pos + 8 + 2) > max_bs ∨
               (flac_checked_get_be24_typed buf (pos + 8 + 7) > 0 ∧
                flac_checked_get_be24_typed buf (pos + 8 + 4) > flac_checked_get_be24_typed buf (pos + 8 + 7)) ∨
               aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 12 = 0 ∨
               aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 12 > max_rate ∨
               aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 9) 7 + 1 < 1 ∨
               aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 9) 7 + 1 > max_ch ∨
               aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 4) 31 + 1 < 4 ∨
               aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 4) 31 + 1 > 32 ∨
               aFxAndInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 15 * 4294967296 +
                 flac_checked_get_be32_typed buf (pos + 8 + 14) > max_samples) := by
      rcases h with ((((((((((h | h) | h) | h) | h) | h) | h) | h) | h) | h) | h) <;>
        simp only [h, and_self, true_or, or_true]
    simp only [hp, ↓reduceIte]
  next =>
    have hnp : Not (flac_checked_get_be16_typed buf (pos + 8) < 16 \/
                  flac_checked_get_be16_typed buf (pos + 8 + 2) < flac_checked_get_be16_typed buf (pos + 8) \/
                  flac_checked_get_be16_typed buf (pos + 8 + 2) > max_bs \/
                  (flac_checked_get_be24_typed buf (pos + 8 + 7) > 0 /\
                   flac_checked_get_be24_typed buf (pos + 8 + 4) > flac_checked_get_be24_typed buf (pos + 8 + 7)) \/
                  aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 12 = 0 \/
                  aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 12 > max_rate \/
                  aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 9) 7 + 1 < 1 \/
                  aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 9) 7 + 1 > max_ch \/
                  aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 4) 31 + 1 < 4 \/
                  aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 4) 31 + 1 > 32 \/
                  aFxAndInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 15 * 4294967296 +
                    flac_checked_get_be32_typed buf (pos + 8 + 14) > max_samples) := by
      intro hor
      apply h
      rcases hor with r | r | r | r | r | r | r | r | r | r | r
      next => simp only [r, decide_true, Bool.true_or, Bool.or_true]
      next => simp only [r, decide_true, Bool.true_or, Bool.or_true]
      next => simp only [r, decide_true, Bool.true_or, Bool.or_true]
      next => simp only [r.1, r.2, decide_true, Bool.true_and, Bool.true_or, Bool.or_true]
      next => simp only [r, decide_true, Bool.true_or, Bool.or_true]
      next => simp only [r, decide_true, Bool.true_or, Bool.or_true]
      next => simp only [r, decide_true, Bool.true_or, Bool.or_true]
      next => simp only [r, decide_true, Bool.true_or, Bool.or_true]
      next => simp only [r, decide_true, Bool.true_or, Bool.or_true]
      next => simp only [r, decide_true, Bool.true_or, Bool.or_true]
      next => simp only [r, decide_true, Bool.true_or, Bool.or_true]
    simp only [hnp, ↓reduceIte]

/-- Universal Theorem 6: metadata block framing & DoS protection: forbidden type `127` (`-5`),
    non-zero `PADDING` byte (`-5`), reserved types `> 6` without `FLAG-ALLOW-RESERVED-BLOCKS`
    (`bit 16`) (`-5`, or `0` with `bit 16`), truncated block header/payload or missing
    `LAST_METADATA_BLOCK` (`-5`), `max-meta-blocks` DoS cap (`-6`), and bitwise-OR (`fxor`)
    `flags_seen` preservation across repeated `PADDING` blocks (`seen = 3`, NOT XOR `1`). -/
theorem flac_meta_block_framing_and_dos_universal
    (buf mt : List Int) (ty body blen cur end_ flags max_blocks max_c max_p count seen rem : Int)
    (hrem : rem ≥ 0) :
    flac_checked_check_meta_block_typed buf 127 body blen seen flags max_c max_p = -5 ∧
    (blen > 0 → flac_checked_get_u8_typed buf body ≠ 0 →
      flac_checked_check_meta_block_typed buf 1 body blen seen flags max_c max_p = -5) ∧
    (ty > 6 → ty ≠ 127 →
      flac_checked_check_meta_block_typed buf ty body blen seen flags max_c max_p =
        if flac_checked_flag_set_p_typed flags 16 = true then 0 else -5) ∧
    ((rem ≤ 0 ∨ end_ - cur < 4) →
      flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blocks max_c max_p count seen mt rem hrem =
        flac_checked_meta_fail_typed mt (-5)) ∧
    (rem > 0 → end_ - cur ≥ 4 → count ≥ max_blocks →
      flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blocks max_c max_p count seen mt rem hrem =
        flac_checked_meta_fail_typed mt (-6)) ∧
    (rem > 0 → end_ - cur ≥ 4 → count < max_blocks →
     flac_checked_get_be24_typed buf (cur + 1) > end_ - (cur + 4) →
      flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blocks max_c max_p count seen mt rem hrem =
        flac_checked_meta_fail_typed mt (-5)) ∧
    (rem > 0 → end_ - cur ≥ 4 → count < max_blocks →
     flac_checked_get_u8_typed buf cur = 129 →
     flac_checked_get_be24_typed buf (cur + 1) = 0 →
      flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blocks max_c max_p count 3 mt rem hrem =
        flac_checked_put_i64_typed (flac_checked_put_i64_typed (flac_checked_put_i64_typed
          (flac_checked_put_i64_typed mt 0 (cur + 4)) 7 (count + 1)) 8 (cur + 4)) 9 3) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold flac_checked_check_meta_block_typed; simp
  · intro hbp hnz
    unfold flac_checked_check_meta_block_typed
    simp only [show ¬ ((1 : Int) = 0) by omega, show ¬ (blen < 0) by omega, ↓reduceDIte]
    rw [flac_checked_all_zero_loop_typed.eq_def]
    simp only [show ¬ (blen ≤ 0) by omega, hnz, decide_false, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
  · intro hgt hne127
    unfold flac_checked_check_meta_block_typed
    simp only [show ¬ (ty = 0) by omega, show ¬ (ty = 1) by omega, show ¬ (ty = 2) by omega,
               show ¬ (ty = 3) by omega, show ¬ (ty = 4) by omega, show ¬ (ty = 5) by omega,
               show ¬ (ty = 6) by omega, hne127, ↓reduceDIte]
    cases hf : flac_checked_flag_set_p_typed flags 16 <;> simp
  · intro hbad
    unfold flac_checked_walk_meta_blocks_typed
    rcases hbad with h0 | hlt
    · simp only [h0, ↓reduceDIte]
    · by_cases h0 : rem ≤ 0
      · simp only [h0, ↓reduceDIte]
      · simp only [h0, hlt, ↓reduceDIte]
  · intro hremp h4 hcap
    unfold flac_checked_walk_meta_blocks_typed
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (end_ - cur < 4) by omega, hcap, ↓reduceDIte]
  · intro hremp h4 hcap htrunc
    unfold flac_checked_walk_meta_blocks_typed
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (end_ - cur < 4) by omega,
               show ¬ (count ≥ max_blocks) by omega, htrunc, ↓reduceDIte]
  · intro hremp h4 hcap hh hblen
    rw [flac_checked_walk_meta_blocks_typed.eq_def]
    have hpad0 : flac_checked_check_meta_block_typed buf 1 (cur + 4) 0 3 flags max_c max_p = 0 := by
      unfold flac_checked_check_meta_block_typed
      simp only [show ¬ ((1 : Int) = 0) by omega, show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
      rw [flac_checked_all_zero_loop_typed.eq_def]; simp
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (end_ - cur < 4) by omega,
               show ¬ (count ≥ max_blocks) by omega, hh, hblen,
               show aFxAndInt 129 127 = 1 by decide,
               show ¬ ((0 : Int) > end_ - (cur + 4)) by omega,
               hpad0, show ¬ ((0 : Int) < 0) by omega,
               show cur + 4 + 0 = cur + 4 by omega,
               show aFxOrInt 3 (flac_checked_block_seen_bit_typed 1) = 3 by decide,
               show decide ((129 : Int) ≥ 128) = true by decide, ↓reduceDIte]

/-- Universal Theorem 7: `SEEKTABLE` validation (`-7`): duplicate `SEEKTABLE` (bit 8 in `seen`),
    negative or non-mod-18 length, zero `frame_samples`, non-placeholder after placeholder, or
    non-strictly-monotonic 64-bit sample numbers all fail closed with `-7`. -/
theorem flac_seektable_validation_universal
    (buf : List Int) (body blen cur blk_end prev_cur seen_ph rem : Int) (hrem : rem ≥ 0) :
    (∀ (seen flags max_c max_p : Int), flac_checked_flag_set_p_typed seen 8 = true →
      flac_checked_check_meta_block_typed buf 3 body blen seen flags max_c max_p = -7) ∧
    ((blen < 0 ∨ Int.fmod blen 18 ≠ 0) →
      flac_checked_check_seektable_typed buf body blen = -7) ∧
    (cur ≠ blk_end → (rem ≤ 0 ∨ blk_end - cur < 18) →
      flac_checked_check_seektable_loop_typed buf cur blk_end prev_cur seen_ph rem hrem = -7) ∧
    (cur ≠ blk_end → rem > 0 → blk_end - cur ≥ 18 →
     flac_checked_all_ff_loop_typed buf cur 8 = false →
     (flac_checked_get_be16_typed buf (cur + 16) = 0 ∨
      seen_ph ≠ 0 ∨
      (prev_cur ≥ 0 ∧ flac_checked_be_gt_loop_typed buf cur prev_cur 8 = false)) →
      flac_checked_check_seektable_loop_typed buf cur blk_end prev_cur seen_ph rem hrem = -7) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro seen flags max_c max_p hdup
    unfold flac_checked_check_meta_block_typed
    simp only [show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 1) by omega,
               show ¬ ((3 : Int) = 2) by omega, hdup, ↓reduceDIte]
  · intro hbad
    unfold flac_checked_check_seektable_typed
    rcases hbad with hneg | hmod
    · simp only [hneg, ↓reduceDIte]
    · by_cases hneg : blen < 0
      · simp only [hneg, ↓reduceDIte]
      · simp only [hneg, hmod, decide_false, Bool.not_false, ↓reduceDIte]
  · intro hne hbad
    unfold flac_checked_check_seektable_loop_typed
    rcases hbad with h0 | hlt
    · simp only [hne, h0, ↓reduceDIte]
    · by_cases h0 : rem ≤ 0
      · simp only [hne, h0, ↓reduceDIte]
      · simp only [hne, h0, hlt, ↓reduceDIte]
  · intro hne hremp h18 hnotph hbad
    unfold flac_checked_check_seektable_loop_typed
    simp only [hne, show ¬ (rem ≤ 0) by omega, show ¬ (blk_end - cur < 18) by omega,
               hnotph, Bool.not_false, ↓reduceDIte]
    rcases hbad with hz | hph | ⟨hprev, hngt⟩
    · simp only [hz, ↓reduceDIte]
    · by_cases hz : flac_checked_get_be16_typed buf (cur + 16) = 0
      · simp only [hz, ↓reduceDIte]
      · simp only [hz, hph, decide_false, Bool.not_false, ↓reduceDIte]
    · by_cases hz : flac_checked_get_be16_typed buf (cur + 16) = 0
      · simp only [hz, ↓reduceDIte]
      · by_cases hph : seen_ph = 0
        · simp only [hz, hph, decide_true, Bool.not_true, Bool.false_eq_true,
                     hprev, hngt, Bool.not_false, ↓reduceDIte]
        · simp only [hz, hph, decide_false, Bool.not_false, ↓reduceDIte]

/-- Universal Theorem 8: `VORBIS_COMMENT` validation (`-8`): duplicate `VORBIS_COMMENT` (bit 16
    in `seen`), `FLAG-FORBID-VORBIS` (`bit 4`), `< 8 B`, truncated vendor string, `< 4 B` before
    comment count, `count > max-comments`, `count > (blk_end - p2) / 4`, truncated comment entries,
    or trailing garbage bytes (`count = 0 ∧ cur ≠ blk_end`) all fail closed with `-8`. -/
theorem flac_vorbis_comment_validation_universal
    (buf : List Int) (body blen flags max_comments cur blk_end count rem : Int) (hrem : rem ≥ 0) :
    let blk_end0 := body + blen
    let vlen := flac_checked_get_le32_typed buf body
    let p1 := body + 4
    let q := p1 + vlen
    let p2 := q + 4
    (∀ (seen max_p : Int), flac_checked_flag_set_p_typed seen 16 = true →
      flac_checked_check_meta_block_typed buf 4 body blen seen flags max_comments max_p = -8) ∧
    ((flac_checked_flag_set_p_typed flags 4 = true ∨ blen < 8 ∨
      vlen > blk_end0 - p1 ∨ blk_end0 - q < 4) →
      flac_checked_check_vorbis_typed buf body blen flags max_comments = -8) ∧
    (flac_checked_flag_set_p_typed flags 4 = false → blen ≥ 8 →
     vlen ≤ blk_end0 - p1 → blk_end0 - q ≥ 4 →
     let cnt := flac_checked_get_le32_typed buf q
     (cnt > max_comments ∨ cnt > Int.fdiv (blk_end0 - p2) 4) →
      flac_checked_check_vorbis_typed buf body blen flags max_comments = -8) ∧
    (cur ≠ blk_end →
      flac_checked_check_vorbis_entries_typed buf cur blk_end 0 rem hrem = -8) ∧
    (count ≠ 0 →
     (rem ≤ 0 ∨ blk_end - cur < 4 ∨
      flac_checked_get_le32_typed buf cur > blk_end - (cur + 4)) →
      flac_checked_check_vorbis_entries_typed buf cur blk_end count rem hrem = -8) := by
  dsimp only
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro seen max_p hdup
    unfold flac_checked_check_meta_block_typed
    simp only [show ¬ ((4 : Int) = 0) by omega, show ¬ ((4 : Int) = 1) by omega,
               show ¬ ((4 : Int) = 2) by omega, show ¬ ((4 : Int) = 3) by omega, hdup, ↓reduceDIte]
  · intro hbad
    unfold flac_checked_check_vorbis_typed
    have hc : ((((flac_checked_flag_set_p_typed flags 4 || decide (blen < 8)) ||
                 decide (flac_checked_get_le32_typed buf body > body + blen - (body + 4))) ||
                decide (body + blen - (body + 4 + flac_checked_get_le32_typed buf body) < 4))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hbad with h | h | h | h <;> simp only [h, true_or, or_true]
    simp only [hc, ↓reduceDIte]
  · intro hnf h8 hv hq hbad
    unfold flac_checked_check_vorbis_typed
    have hc : ((((flac_checked_flag_set_p_typed flags 4 || decide (blen < 8)) ||
                 decide (flac_checked_get_le32_typed buf body > body + blen - (body + 4))) ||
                decide (body + blen - (body + 4 + flac_checked_get_le32_typed buf body) < 4))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not, hnf, Bool.false_eq_true, not_false_eq_true]
      exact ⟨⟨⟨trivial, by omega⟩, by omega⟩, by omega⟩
    have hcnt_nn : 0 ≤ flac_checked_get_le32_typed buf (body + 4 + flac_checked_get_le32_typed buf body) :=
      (get_le32_bounds buf _).1
    have hc2 : (decide (flac_checked_get_le32_typed buf (body + 4 + flac_checked_get_le32_typed buf body) > max_comments) ||
                decide (flac_checked_get_le32_typed buf (body + 4 + flac_checked_get_le32_typed buf body) >
                  Int.fdiv (body + blen - (body + 4 + flac_checked_get_le32_typed buf body + 4)) 4)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
    simp only [hc, Bool.false_eq_true, show ¬ (flac_checked_get_le32_typed buf (body + 4 + flac_checked_get_le32_typed buf body) < 0) by omega,
               hc2, ↓reduceDIte]
  · intro hne
    unfold flac_checked_check_vorbis_entries_typed
    simp only [hne, ↓reduceDIte]
  · intro hne hbad
    unfold flac_checked_check_vorbis_entries_typed
    rcases hbad with h0 | h4 | htr
    · simp only [hne, h0, ↓reduceDIte]
    · by_cases h0 : rem ≤ 0
      · simp only [hne, h0, ↓reduceDIte]
      · simp only [hne, h0, h4, ↓reduceDIte]
    · by_cases h0 : rem ≤ 0
      · simp only [hne, h0, ↓reduceDIte]
      · by_cases h4 : blk_end - cur < 4
        · simp only [hne, h0, h4, ↓reduceDIte]
        · simp only [hne, h0, h4, htr, ↓reduceDIte]

/-- Universal Theorem 9: `PICTURE` TLV validation (`-9`): `FLAG-FORBID-PICTURE` (`bit 8`),
    `< 32 B`, `picture_type > 20`, truncated or trailing-byte MIME/description/dimension/data TLV,
    or `data_len > max-picture-bytes` all fail closed with `-9`; otherwise returns `0`. -/
theorem flac_picture_validation_universal
    (buf : List Int) (body blen flags max_pic : Int) :
    let blk_end := body + blen
    let ptype := flac_checked_get_be32_typed buf body
    let mlen := flac_checked_get_be32_typed buf (body + 4)
    let p1 := body + 8
    let p2 := p1 + mlen
    let dlen := flac_checked_get_be32_typed buf p2
    let p3 := p2 + 4
    let p4 := p3 + dlen
    let datalen := flac_checked_get_be32_typed buf (p4 + 16)
    flac_checked_check_picture_typed buf body blen flags max_pic =
      if (flac_checked_flag_set_p_typed flags 8 = true ∨ blen < 32 ∨ ptype > 20 ∨
          mlen > blk_end - p1 ∨ blk_end - p2 < 4 ∨
          dlen > blk_end - p3 ∨ blk_end - p4 < 20 ∨
          datalen > max_pic ∨ datalen ≠ blk_end - (p4 + 20))
      then -9 else 0 := by
  dsimp only
  unfold flac_checked_check_picture_typed; dsimp only
  split <;> rename_i h1
  · simp only [Bool.or_eq_true, decide_eq_true_eq] at h1
    have hp : (flac_checked_flag_set_p_typed flags 8 = true ∨ blen < 32 ∨
               flac_checked_get_be32_typed buf body > 20 ∨
               flac_checked_get_be32_typed buf (body + 4) > body + blen - (body + 8) ∨
               body + blen - (body + 8 + flac_checked_get_be32_typed buf (body + 4)) < 4 ∨
               flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4)) >
                 body + blen - (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4) ∨
               body + blen - (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4 +
                 flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4))) < 20 ∨
               flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4 +
                 flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4)) + 16) > max_pic ∨
               flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4 +
                 flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4)) + 16) ≠
                 body + blen - (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4 +
                   flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4)) + 20)) := by
      rcases h1 with (((h | h) | h) | h) | h <;> simp only [h, true_or, or_true]
    simp only [hp, ↓reduceIte]
  · simp only [Bool.not_eq_true, Bool.or_eq_false_iff, decide_eq_false_iff_not] at h1
    split <;> rename_i h2
    · simp only [Bool.or_eq_true, decide_eq_true_eq] at h2
      have hp : (flac_checked_flag_set_p_typed flags 8 = true ∨ blen < 32 ∨
                 flac_checked_get_be32_typed buf body > 20 ∨
                 flac_checked_get_be32_typed buf (body + 4) > body + blen - (body + 8) ∨
                 body + blen - (body + 8 + flac_checked_get_be32_typed buf (body + 4)) < 4 ∨
                 flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4)) >
                   body + blen - (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4) ∨
                 body + blen - (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4 +
                   flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4))) < 20 ∨
                 flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4 +
                   flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4)) + 16) > max_pic ∨
                 flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4 +
                   flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4)) + 16) ≠
                   body + blen - (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4 +
                     flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4)) + 20)) := by
        rcases h2 with h | h <;> simp only [h, true_or, or_true]
      simp only [hp, ↓reduceIte]
    · simp only [Bool.not_eq_true, Bool.or_eq_false_iff, decide_eq_false_iff_not] at h2
      split <;> rename_i h3
      · simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not] at h3
        have hp : (flac_checked_flag_set_p_typed flags 8 = true ∨ blen < 32 ∨
                   flac_checked_get_be32_typed buf body > 20 ∨
                   flac_checked_get_be32_typed buf (body + 4) > body + blen - (body + 8) ∨
                   body + blen - (body + 8 + flac_checked_get_be32_typed buf (body + 4)) < 4 ∨
                   flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4)) >
                     body + blen - (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4) ∨
                   body + blen - (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4 +
                     flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4))) < 20 ∨
                   flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4 +
                     flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4)) + 16) > max_pic ∨
                   flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4 +
                     flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4)) + 16) ≠
                     body + blen - (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4 +
                       flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4)) + 20)) := by
          rcases h3 with h | h
          · exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl h)))))))
          · exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr h)))))))
        simp only [hp, ↓reduceIte]
      · simp only [Bool.not_eq_true, Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq] at h3
        rcases h1 with ⟨⟨⟨⟨h1a, h1b⟩, h1c⟩, h1d⟩, h1e⟩
        rcases h2 with ⟨h2a, h2b⟩
        rcases h3 with ⟨h3a, h3b⟩
        have hnp : ¬ (flac_checked_flag_set_p_typed flags 8 = true ∨ blen < 32 ∨
                      flac_checked_get_be32_typed buf body > 20 ∨
                      flac_checked_get_be32_typed buf (body + 4) > body + blen - (body + 8) ∨
                      body + blen - (body + 8 + flac_checked_get_be32_typed buf (body + 4)) < 4 ∨
                      flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4)) >
                        body + blen - (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4) ∨
                      body + blen - (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4 +
                        flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4))) < 20 ∨
                      flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4 +
                        flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4)) + 16) > max_pic ∨
                      flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4 +
                        flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4)) + 16) ≠
                        body + blen - (body + 8 + flac_checked_get_be32_typed buf (body + 4) + 4 +
                          flac_checked_get_be32_typed buf (body + 8 + flac_checked_get_be32_typed buf (body + 4)) + 20)) := by
          intro hor
          rcases hor with r | r | r | r | r | r | r | r | r
          · rw [h1a] at r; cases r
          · exact h1b r
          · exact h1c r
          · exact h1d r
          · exact h1e r
          · exact h2a r
          · exact h2b r
          · exact h3a r
          · exact r h3b
        simp only [hnp, ↓reduceIte]

/-- Universal Theorem 10: `APPLICATION` (`< 4 B`), `CUESHEET` (`< 396 B`, `num_tracks < 1`, or
    truncated tracks/index points), and `FLAG-METADATA-ONLY` (`bit 2`) with unexpected audio
    bytes (`audio_off < end`) all fail closed with `-11`. -/
theorem flac_cuesheet_application_and_metadata_only_universal
    (buf : List Int) (body blen seen flags max_c max_p cur blk_end tracks rem : Int) (hrem : rem ≥ 0) :
    (flac_checked_check_meta_block_typed buf 2 body blen seen flags max_c max_p =
      if blen < 4 then -11 else 0) ∧
    ((blen < 396 ∨ flac_checked_get_u8_typed buf (body + 395) < 1) →
      flac_checked_check_cuesheet_typed buf body blen = -11) ∧
    (tracks ≠ 0 →
     (rem ≤ 0 ∨ blk_end - cur < 36 ∨
      flac_checked_get_u8_typed buf (cur + 35) * 12 > blk_end - (cur + 36)) →
      flac_checked_check_cuesheet_tracks_typed buf cur blk_end tracks rem hrem = -11) := by
  refine ⟨?_, ?_, ?_⟩
  · unfold flac_checked_check_meta_block_typed
    simp only [show ¬ ((2 : Int) = 0) by omega, show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte]
    by_cases h : blen < 4 <;> simp [h]
  · intro hbad
    unfold flac_checked_check_cuesheet_typed
    rcases hbad with hlt | htrk
    · simp only [hlt, ↓reduceDIte]
    · by_cases hlt : blen < 396
      · simp only [hlt, ↓reduceDIte]
      · simp only [hlt, htrk, ↓reduceDIte]
  · intro hne hbad
    unfold flac_checked_check_cuesheet_tracks_typed
    rcases hbad with h0 | h36 | htr
    · simp only [hne, h0, ↓reduceDIte]
    · by_cases h0 : rem ≤ 0
      · simp only [hne, h0, ↓reduceDIte]
      · simp only [hne, h0, h36, ↓reduceDIte]
    · by_cases h0 : rem ≤ 0
      · simp only [hne, h0, ↓reduceDIte]
      · by_cases h36 : blk_end - cur < 36
        · simp only [hne, h0, h36, ↓reduceDIte]
        · simp only [hne, h0, h36, htr, ↓reduceDIte]

/-- Universal Theorem 11: first audio frame structural guards: non-zero first frame/sample number
    (`b4 ≠ 0`, rejecting non-zero 1-byte, continuation, overlong, and multi-byte coded numbers),
    and explicit zero extended sample rates (`rt_code = 12` with `u8 = 0`, `rt_code = 13/14` with
    `be16 = 0`) all fail closed with `-10`. -/
theorem flac_utf8_coded_num_validation_universal
    (buf : List Int) (p end_ si_ch si_max_bs : Int) :
    let b2 := flac_checked_get_u8_typed buf (p + 2)
    let b4 := flac_checked_get_u8_typed buf (p + 4)
    let bs_code := aFxShrInt b2 4
    let rt_code := aFxAndInt b2 15
    let nb := if bs_code = 6 then 1 else if bs_code = 7 then 2 else 0
    (b4 ≠ 0 →
      flac_checked_check_first_frame_hdr_typed buf p end_ si_ch si_max_bs = -10) ∧
    (rt_code = 12 → flac_checked_get_u8_typed buf (p + 5 + nb) = 0 →
      flac_checked_check_first_frame_hdr_typed buf p end_ si_ch si_max_bs = -10) ∧
    ((rt_code = 13 ∨ rt_code = 14) → flac_checked_get_be16_typed buf (p + 5 + nb) = 0 →
      flac_checked_check_first_frame_hdr_typed buf p end_ si_ch si_max_bs = -10) := by
  dsimp only
  refine ⟨?_, ?_, ?_⟩
  · intro hnz
    unfold flac_checked_check_first_frame_hdr_typed
    by_cases h6 : end_ - p < 6
    · simp only [h6, ↓reduceDIte]
    · have hc : (((((((((!(decide (flac_checked_get_u8_typed buf p = 255)) ||
                       !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 1)) 254 = 248))) ||
                      decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 0)) ||
                     decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 15)) ||
                    decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 ≥ 11)) ||
                   decide (aFxAndInt (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 1) 7 = 3)) ||
                 !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 3)) 1 = 0))) ||
                !(decide ((if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 ≥ 8 then 2
                           else aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 + 1) = si_ch))) ||
               !(decide (flac_checked_get_u8_typed buf (p + 4) = 0)))) = true := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; right; exact hnz
      simp only [h6, hc, ↓reduceDIte]
  · intro hrt hz
    unfold flac_checked_check_first_frame_hdr_typed
    by_cases h6 : end_ - p < 6; · simp only [h6, ↓reduceDIte]
    simp only [h6, ↓reduceDIte]
    by_cases hc : (((((((((!(decide (flac_checked_get_u8_typed buf p = 255)) ||
                       !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 1)) 254 = 248))) ||
                      decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 0)) ||
                     decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 15)) ||
                    decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 ≥ 11)) ||
                   decide (aFxAndInt (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 1) 7 = 3)) ||
                 !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 3)) 1 = 0))) ||
                !(decide ((if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 ≥ 8 then 2
                           else aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 + 1) = si_ch))) ||
               !(decide (flac_checked_get_u8_typed buf (p + 4) = 0)))) = true
    · simp only [hc, ↓reduceDIte]
    · simp only [hc, Bool.false_eq_true, ↓reduceDIte]
      have hnb_eq : (if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then (1 : Int)
                     else if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) =
                    (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                     else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) := by
        simp only [dite_eq_ite]
      simp only [hnb_eq, hrt, hz, decide_true, ↓reduceDIte]
      by_cases he : p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                              else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) + 1 ≥ end_
      · simp only [he, ↓reduceDIte]
      · simp only [he, ↓reduceDIte]
        by_cases hlt : p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                                else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) + 1 < p
        · simp only [hlt, ↓reduceDIte]
        · simp only [hlt, ↓reduceDIte]
          by_cases hbs : flac_checked_frame_block_size_typed buf (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4) (p + 5) > si_max_bs
          · simp only [hbs, ↓reduceDIte]
          · simp only [hbs, ↓reduceDIte]
  · intro hrt hz
    unfold flac_checked_check_first_frame_hdr_typed
    by_cases h6 : end_ - p < 6; · simp only [h6, ↓reduceDIte]
    simp only [h6, ↓reduceDIte]
    by_cases hc : (((((((((!(decide (flac_checked_get_u8_typed buf p = 255)) ||
                       !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 1)) 254 = 248))) ||
                      decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 0)) ||
                     decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 15)) ||
                    decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 ≥ 11)) ||
                   decide (aFxAndInt (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 1) 7 = 3)) ||
                 !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 3)) 1 = 0))) ||
                !(decide ((if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 ≥ 8 then 2
                           else aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 + 1) = si_ch))) ||
               !(decide (flac_checked_get_u8_typed buf (p + 4) = 0)))) = true
    · simp only [hc, ↓reduceDIte]
    · simp only [hc, Bool.false_eq_true, ↓reduceDIte]
      have hnb_eq : (if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then (1 : Int)
                     else if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) =
                    (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                     else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) := by
        simp only [dite_eq_ite]
      have hrt_ne12 : aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 ≠ 12 := by rcases hrt with h | h <;> omega
      have hrt_b : (decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13) ||
                    decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hrt
      simp only [hnb_eq, hrt_ne12, hrt_b, hz, decide_true, Bool.false_eq_true, ↓reduceDIte]
      by_cases he : p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                              else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) + 2 ≥ end_
      · simp only [he, ↓reduceDIte]
      · simp only [he, ↓reduceDIte]
        by_cases hlt : p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                                else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) + 2 < p
        · simp only [hlt, ↓reduceDIte]
        · simp only [hlt, ↓reduceDIte]
          by_cases hbs : flac_checked_frame_block_size_typed buf (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4) (p + 5) > si_max_bs
          · simp only [hbs, ↓reduceDIte]
          · simp only [hbs, ↓reduceDIte]

private theorem frame_crcp_ge (p bs_code rt_code : Int) :
    (p + 5 + (if bs_code = 6 then (1 : Int) else if bs_code = 7 then 2 else 0) +
      (if rt_code = 12 then (1 : Int) else if rt_code = 13 ∨ rt_code = 14 then 2 else 0)) - p ≥ 0 := by
  have hnb0 : 0 ≤ (if bs_code = 6 then (1 : Int) else if bs_code = 7 then 2 else 0) := by
    by_cases h6 : bs_code = 6
    · simp [h6]
    · by_cases h7 : bs_code = 7 <;> simp [h6, h7]
  have hnr0 : 0 ≤ (if rt_code = 12 then (1 : Int) else if rt_code = 13 ∨ rt_code = 14 then 2 else 0) := by
    by_cases h12 : rt_code = 12
    · simp [h12]
    · by_cases h134 : rt_code = 13 ∨ rt_code = 14 <;> simp [h12, h134]
  omega

/-- Universal Theorem 12: first audio frame header sync, 32-bit PCM (`bp_code = 7` accepted per
    RFC 9639 Table 17, only `bp_code = 3` rejected), `frame_bs <= si_max_bs`, and exact CRC-8
    validation (`-10`): when valid and CRC-8 matches, returns exact `crcp + 1`. -/
theorem flac_first_frame_hdr_sync_and_crc8_universal
    (buf : List Int) (p end_ si_ch si_max_bs : Int) :
    let b0 := flac_checked_get_u8_typed buf p
    let b1 := flac_checked_get_u8_typed buf (p + 1)
    let b2 := flac_checked_get_u8_typed buf (p + 2)
    let b3 := flac_checked_get_u8_typed buf (p + 3)
    let b4 := flac_checked_get_u8_typed buf (p + 4)
    let bs_code := aFxShrInt b2 4
    let rt_code := aFxAndInt b2 15
    let ch_code := aFxShrInt b3 4
    let bp_code := aFxAndInt (aFxShrInt b3 1) 7
    let res_bit := aFxAndInt b3 1
    let nch := if ch_code ≥ 8 then 2 else ch_code + 1
    (end_ - p < 6 → flac_checked_check_first_frame_hdr_typed buf p end_ si_ch si_max_bs = -10) ∧
    (end_ - p ≥ 6 →
     (b0 ≠ 255 ∨ aFxAndInt b1 254 ≠ 248 ∨ bs_code = 0 ∨ rt_code = 15 ∨
      ch_code ≥ 11 ∨ bp_code = 3 ∨ res_bit ≠ 0 ∨ nch ≠ si_ch ∨ b4 ≠ 0) →
      flac_checked_check_first_frame_hdr_typed buf p end_ si_ch si_max_bs = -10) ∧
    (end_ - p ≥ 6 →
     b0 = 255 → aFxAndInt b1 254 = 248 → bs_code ≠ 0 → rt_code ≠ 15 →
     ch_code < 11 → bp_code ≠ 3 → res_bit = 0 → nch = si_ch → b4 = 0 →
     let q0 : Int := p + 5
     let nb : Int := if bs_code = 6 then 1 else if bs_code = 7 then 2 else 0
     let nr : Int := if rt_code = 12 then 1 else if rt_code = 13 ∨ rt_code = 14 then 2 else 0
     let crcp : Int := q0 + nb + nr
     flac_checked_check_first_frame_hdr_typed buf p end_ si_ch si_max_bs =
        if crcp ≥ end_ ∨
           flac_checked_frame_block_size_typed buf bs_code q0 > si_max_bs ∨
           (rt_code = 12 ∧ flac_checked_get_u8_typed buf (q0 + nb) = 0) ∨
           ((rt_code = 13 ∨ rt_code = 14) ∧ flac_checked_get_be16_typed buf (q0 + nb) = 0) ∨
           flac_checked_crc8_loop_typed buf p crcp 0 (crcp - p) (frame_crcp_ge p bs_code rt_code) ≠ flac_checked_get_u8_typed buf crcp
        then -10 else crcp + 1) := by
  dsimp only
  refine ⟨?_, ?_, ?_⟩
  · intro hlt
    unfold flac_checked_check_first_frame_hdr_typed; simp only [hlt, ↓reduceDIte]
  · intro h6 hbad
    unfold flac_checked_check_first_frame_hdr_typed
    have hc : (((((((((!(decide (flac_checked_get_u8_typed buf p = 255)) ||
                       !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 1)) 254 = 248))) ||
                      decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 0)) ||
                     decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 15)) ||
                    decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 ≥ 11)) ||
                   decide (aFxAndInt (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 1) 7 = 3)) ||
                 !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 3)) 1 = 0))) ||
                !(decide ((if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 ≥ 8 then 2
                           else aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 + 1) = si_ch))) ||
               !(decide (flac_checked_get_u8_typed buf (p + 4) = 0)))) = true := by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not, dite_eq_ite]
      rcases hbad with h | h | h | h | h | h | h | h | h <;> simp only [h, not_false_eq_true, true_or, or_true]
    simp only [show ¬ (end_ - p < 6) by omega, hc, ↓reduceDIte]
  · intro h6 hb0 hb1 hbs hrt hch hbp3 hres hnch hb4
    unfold flac_checked_check_first_frame_hdr_typed
    have hc : (((((((((!(decide (flac_checked_get_u8_typed buf p = 255)) ||
                       !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 1)) 254 = 248))) ||
                      decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 0)) ||
                     decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 15)) ||
                    decide (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 ≥ 11)) ||
                   decide (aFxAndInt (aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 1) 7 = 3)) ||
                 !(decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 3)) 1 = 0))) ||
                !(decide ((if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 ≥ 8 then 2
                           else aFxShrInt (flac_checked_get_u8_typed buf (p + 3)) 4 + 1) = si_ch))) ||
               !(decide (flac_checked_get_u8_typed buf (p + 4) = 0)))) = false := by
      simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq, dite_eq_ite]
      exact ⟨⟨⟨⟨⟨⟨⟨⟨hb0, hb1⟩, hbs⟩, hrt⟩, by omega⟩, hbp3⟩, hres⟩, hnch⟩, hb4⟩
    have hnb_eq : (if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then (1 : Int)
                   else if _h : aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) =
                  (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                   else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) := by
      simp only [dite_eq_ite]
    have hnr_eq : (if _h : aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 12 then (1 : Int)
                   else if _h : (decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13) ||
                                 decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14)) = true then 2 else 0) =
                  (if aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 12 then 1
                   else if aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13 ∨
                           aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14 then 2 else 0) := by
      simp only [dite_eq_ite, Bool.or_eq_true, decide_eq_true_eq]
    have hcrcp_ge : (p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then (1 : Int)
                               else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) +
                              (if aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 12 then (1 : Int)
                               else if aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13 ∨
                                       aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14 then 2 else 0)) - p ≥ 0 :=
      frame_crcp_ge p (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4) (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15)
    simp only [show ¬ (end_ - p < 6) by omega, hc, Bool.false_eq_true, hnb_eq, hnr_eq, ↓reduceDIte]
    let crcp : Int :=
      p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then (1 : Int)
               else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0) +
              (if aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 12 then (1 : Int)
               else if aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13 ∨
                       aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14 then 2 else 0)
    change (if _h : crcp ≥ end_ then -10 else
            if _h : crcp < p then -10 else
            if _h : flac_checked_frame_block_size_typed buf (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4) (p + 5) > si_max_bs then -10 else
            if _h : (if _h : aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 12 then
                       decide (flac_checked_get_u8_typed buf (p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                         else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0)) = 0) else false) = true then -10 else
            if _h : (if _h : (decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13) ||
                              decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14)) = true then
                       decide (flac_checked_get_be16_typed buf (p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                         else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0)) = 0) else false) = true then -10 else
            if _h : (!decide (flac_checked_crc8_loop_typed buf p crcp 0 (crcp - p) hcrcp_ge = flac_checked_get_u8_typed buf crcp)) = true then -10
            else crcp + 1) =
           (if crcp ≥ end_ ∨
               flac_checked_frame_block_size_typed buf (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4) (p + 5) > si_max_bs ∨
               (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 12 ∧
                flac_checked_get_u8_typed buf (p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                  else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0)) = 0) ∨
               ((aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13 ∨
                 aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14) ∧
                flac_checked_get_be16_typed buf (p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                  else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0)) = 0) ∨
               flac_checked_crc8_loop_typed buf p crcp 0 (crcp - p) hcrcp_ge ≠ flac_checked_get_u8_typed buf crcp
            then -10 else crcp + 1)
    by_cases hend : crcp ≥ end_
    · simp only [hend, ↓reduceDIte, true_or, ↓reduceIte]
    · simp only [hend, show ¬ (crcp < p) by omega, ↓reduceDIte, false_or]
      by_cases hbs_gt : flac_checked_frame_block_size_typed buf (aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4) (p + 5) > si_max_bs
      · simp only [hbs_gt, ↓reduceDIte, true_or, ↓reduceIte]
      · simp only [hbs_gt, ↓reduceDIte, false_or]
        by_cases h12 : aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 12 ∧
                       flac_checked_get_u8_typed buf (p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                         else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0)) = 0
        · simp only [h12.1, h12.2, decide_true, ↓reduceDIte, and_self, true_or, ↓reduceIte]
        · have h12b : (if _h : aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 12 then
                         decide (flac_checked_get_u8_typed buf (p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                           else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0)) = 0) else false) = false := by
            by_cases ha : aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 12
            · simp only [ha, ↓reduceDIte, decide_eq_false_iff_not]; intro hb; exact h12 ⟨ha, hb⟩
            · simp only [ha, ↓reduceDIte]
          simp only [h12b, h12, Bool.false_eq_true, ↓reduceDIte, false_or]
          by_cases h134 : (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13 ∨
                           aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14) ∧
                          flac_checked_get_be16_typed buf (p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                            else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0)) = 0
          · have h134_or : (decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13) ||
                            decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14)) = true := by
              simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h134.1
            simp only [h134_or, h134.2, decide_true, ↓reduceDIte, h134.1, and_self, true_or, ↓reduceIte]
          · have h134b : (if _h : (decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13) ||
                                   decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14)) = true then
                            decide (flac_checked_get_be16_typed buf (p + 5 + (if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 6 then 1
                              else if aFxShrInt (flac_checked_get_u8_typed buf (p + 2)) 4 = 7 then 2 else 0)) = 0) else false) = false := by
              by_cases ha : (decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 13) ||
                             decide (aFxAndInt (flac_checked_get_u8_typed buf (p + 2)) 15 = 14)) = true
              · simp only [ha, ↓reduceDIte, decide_eq_false_iff_not]
                intro hb; simp only [Bool.or_eq_true, decide_eq_true_eq] at ha; exact h134 ⟨ha, hb⟩
              · simp only [ha, Bool.false_eq_true, ↓reduceDIte]
            simp only [h134b, h134, Bool.false_eq_true, ↓reduceDIte, false_or]
            by_cases hcrc : flac_checked_crc8_loop_typed buf p crcp 0 (crcp - p) (by omega) =
                            flac_checked_get_u8_typed buf crcp
            · simp only [hcrc, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, ne_eq, not_true_eq_false, ↓reduceIte]
            · simp only [hcrc, decide_false, Bool.not_false, ↓reduceDIte, ne_eq, not_false_eq_true, ↓reduceIte]

private theorem aFxAndInt_lt_bound (v : Int) (m k : Nat) (hm : m < 2 ^ k) (hk : 2 ^ k < 1152921504606846976) :
    0 ≤ aFxAndInt v (m : Int) ∧ aFxAndInt v (m : Int) < ((2 ^ k : Nat) : Int) := by
  unfold aFxAndInt aFxWrap aFxModVal aFxHalf
  have hm_mod : Int.emod (m : Int) 2305843009213693952 = (m : Int) :=
    Int.emod_eq_of_lt (Int.natCast_nonneg m) (by omega)
  have hle : (Int.emod v 2305843009213693952).toNat &&& (Int.emod (m : Int) 2305843009213693952).toNat < 2 ^ k := by
    rw [hm_mod, Int.toNat_natCast]
    exact Nat.lt_of_le_of_lt Nat.and_le_right hm
  rw [Int.ofNat_eq_natCast]
  have hmod : Int.emod (((Int.emod v 2305843009213693952).toNat &&&
      (Int.emod (m : Int) 2305843009213693952).toNat : Nat) : Int) 2305843009213693952 =
      (((Int.emod v 2305843009213693952).toNat &&&
      (Int.emod (m : Int) 2305843009213693952).toNat : Nat) : Int) :=
    Int.emod_eq_of_lt (Int.natCast_nonneg _) (by omega)
  dsimp only; rw [hmod]; split <;> omega

private theorem aFxXorInt_lt_bound (a b : Int) (k : Nat)
    (ha : 0 ≤ a ∧ a < ((2 ^ k : Nat) : Int))
    (hb : 0 ≤ b ∧ b < ((2 ^ k : Nat) : Int))
    (hk : 2 ^ k < 1152921504606846976) :
    0 ≤ aFxXorInt a b ∧ aFxXorInt a b < ((2 ^ k : Nat) : Int) := by
  unfold aFxXorInt aFxWrap aFxModVal aFxHalf
  have ha0 := ha.1; have ha1 := ha.2; have hb0 := hb.1; have hb1 := hb.2
  have ham : Int.emod a 2305843009213693952 = a := Int.emod_eq_of_lt ha0 (by omega)
  have hbm : Int.emod b 2305843009213693952 = b := Int.emod_eq_of_lt hb0 (by omega)
  have hxor : (Int.emod a 2305843009213693952).toNat ^^^ (Int.emod b 2305843009213693952).toNat < 2 ^ k := by
    rw [ham, hbm]
    exact Nat.xor_lt_two_pow (by omega) (by omega)
  rw [Int.ofNat_eq_natCast]
  have hmod : Int.emod (((Int.emod a 2305843009213693952).toNat ^^^
      (Int.emod b 2305843009213693952).toNat : Nat) : Int) 2305843009213693952 =
      (((Int.emod a 2305843009213693952).toNat ^^^
      (Int.emod b 2305843009213693952).toNat : Nat) : Int) :=
    Int.emod_eq_of_lt (Int.natCast_nonneg _) (by omega)
  dsimp only; rw [hmod]; split <;> omega

private theorem aFxAndInt_lt_256 (v m : Int) (hm0 : 0 ≤ m) (hm1 : m < 256) :
    0 ≤ aFxAndInt v m ∧ aFxAndInt v m < ((2 ^ 8 : Nat) : Int) := by
  have h := aFxAndInt_lt_bound v m.toNat 8 (by omega) (by omega)
  rwa [Int.toNat_of_nonneg hm0] at h

private theorem aFxAndInt_lt_65536 (v m : Int) (hm0 : 0 ≤ m) (hm1 : m < 65536) :
    0 ≤ aFxAndInt v m ∧ aFxAndInt v m < ((2 ^ 16 : Nat) : Int) := by
  have h := aFxAndInt_lt_bound v m.toNat 16 (by omega) (by omega)
  rwa [Int.toNat_of_nonneg hm0] at h

private theorem aFxXorInt_lt_256 (a b : Int)
    (ha : 0 ≤ a ∧ a < ((2 ^ 8 : Nat) : Int)) (hb : 0 ≤ b ∧ b < ((2 ^ 8 : Nat) : Int)) :
    0 ≤ aFxXorInt a b ∧ aFxXorInt a b < ((2 ^ 8 : Nat) : Int) :=
  aFxXorInt_lt_bound a b 8 ha hb (by omega)

private theorem aFxXorInt_lt_65536 (a b : Int)
    (ha : 0 ≤ a ∧ a < ((2 ^ 16 : Nat) : Int)) (hb : 0 ≤ b ∧ b < ((2 ^ 16 : Nat) : Int)) :
    0 ≤ aFxXorInt a b ∧ aFxXorInt a b < ((2 ^ 16 : Nat) : Int) :=
  aFxXorInt_lt_bound a b 16 ha hb (by omega)

private theorem crc8_step_range (c b : Int) :
    0 ≤ flac_checked_crc8_step_byte_typed c b ∧ flac_checked_crc8_step_byte_typed c b ≤ 255 := by
  have hlt : 0 ≤ flac_checked_crc8_step_byte_typed c b ∧
             flac_checked_crc8_step_byte_typed c b < ((2 ^ 8 : Nat) : Int) := by
    unfold flac_checked_crc8_step_byte_typed; dsimp only
    repeat (first | apply aFxXorInt_lt_256
                  | exact aFxAndInt_lt_256 _ _ (by omega) (by omega))
  exact ⟨hlt.1, by omega⟩

private theorem crc8_loop_range (buf : List Int) (i end_ c rem : Int) (hrem : rem ≥ 0)
    (hc0 : 0 ≤ c) (hc1 : c ≤ 255) :
    0 ≤ flac_checked_crc8_loop_typed buf i end_ c rem hrem ∧
    flac_checked_crc8_loop_typed buf i end_ c rem hrem ≤ 255 := by
  fun_induction flac_checked_crc8_loop_typed buf i end_ c rem hrem
  · exact ⟨hc0, hc1⟩
  · exact ⟨hc0, hc1⟩
  · rename_i ih
    exact ih (crc8_step_range _ _).1 (crc8_step_range _ _).2

private theorem crc16_step_range (c b : Int) :
    0 ≤ flac_checked_crc16_step_byte_typed c b ∧ flac_checked_crc16_step_byte_typed c b ≤ 65535 := by
  have hlt : 0 ≤ flac_checked_crc16_step_byte_typed c b ∧
             flac_checked_crc16_step_byte_typed c b < ((2 ^ 16 : Nat) : Int) := by
    unfold flac_checked_crc16_step_byte_typed; dsimp only
    repeat (first | apply aFxXorInt_lt_65536
                  | exact aFxAndInt_lt_65536 _ _ (by omega) (by omega))
  exact ⟨hlt.1, by omega⟩

private theorem crc16_loop_range (buf : List Int) (i end_ c rem : Int) (hrem : rem ≥ 0)
    (hc0 : 0 ≤ c) (hc1 : c ≤ 65535) :
    0 ≤ flac_checked_crc16_loop_typed buf i end_ c rem hrem ∧
    flac_checked_crc16_loop_typed buf i end_ c rem hrem ≤ 65535 := by
  fun_induction flac_checked_crc16_loop_typed buf i end_ c rem hrem
  · exact ⟨hc0, hc1⟩
  · exact ⟨hc0, hc1⟩
  · rename_i ih
    exact ih (crc16_step_range _ _).1 (crc16_step_range _ _).2

/-- Universal Theorem 13: algebraic CRC-8 (`poly 0x07`) step & loop byte-range theorem:
    `crc8-step-byte` is always in `0..255`, `crc8-loop` preserves `0..255`, `flac-crc8` returns
    `-1` on invalid span and `0..255` on valid span (and `0` on empty valid span). -/
theorem flac_crc8_step_and_range_universal
    (buf : List Int) (c b pos clen : Int) :
    (0 ≤ flac_checked_crc8_step_byte_typed c b ∧ flac_checked_crc8_step_byte_typed c b ≤ 255) ∧
    (flac_checked_check_span_typed (aU8VecLenTyped buf) pos clen = false →
      flac_checked_flac_crc8_typed buf pos clen = -1) ∧
    (flac_checked_check_span_typed (aU8VecLenTyped buf) pos clen = true →
      0 ≤ flac_checked_flac_crc8_typed buf pos clen ∧
      flac_checked_flac_crc8_typed buf pos clen ≤ 255) ∧
    (0 ≤ pos → pos ≤ aU8VecLenTyped buf → flac_checked_flac_crc8_typed buf pos 0 = 0) := by
  have hnn := u8Len_nonneg buf
  refine ⟨crc8_step_range c b, ?_, ?_, ?_⟩
  · intro hbad
    unfold flac_checked_flac_crc8_typed
    by_cases hneg : clen < 0
    · simp only [hneg, ↓reduceDIte]
    · simp only [hneg, hbad, Bool.not_false, ↓reduceDIte]
  · intro hok
    have hcl0 : 0 ≤ clen := by
      unfold flac_checked_check_span_typed at hok
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hok; omega
    unfold flac_checked_flac_crc8_typed
    simp only [show ¬ (clen < 0) by omega, hok, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    exact crc8_loop_range buf pos (pos + clen) 0 clen hcl0 (by omega) (by omega)
  · intro hp0 hp1
    have hsp : flac_checked_check_span_typed (aU8VecLenTyped buf) pos 0 = true := by
      unfold flac_checked_check_span_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    unfold flac_checked_flac_crc8_typed
    simp only [show ¬ ((0 : Int) < 0) by omega, hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    unfold flac_checked_crc8_loop_typed; simp

/-- Universal Theorem 14: algebraic CRC-16 (`poly 0x8005`) step & loop range theorem:
    `crc16-step-byte` is always in `0..65535`, `crc16-loop` preserves `0..65535`, `flac-crc16`
    returns `-1` on invalid span and `0..65535` on valid span (and `0` on empty valid span). -/
theorem flac_crc16_step_and_range_universal
    (buf : List Int) (c b pos clen : Int) :
    (0 ≤ flac_checked_crc16_step_byte_typed c b ∧ flac_checked_crc16_step_byte_typed c b ≤ 65535) ∧
    (flac_checked_check_span_typed (aU8VecLenTyped buf) pos clen = false →
      flac_checked_flac_crc16_typed buf pos clen = -1) ∧
    (flac_checked_check_span_typed (aU8VecLenTyped buf) pos clen = true →
      0 ≤ flac_checked_flac_crc16_typed buf pos clen ∧
      flac_checked_flac_crc16_typed buf pos clen ≤ 65535) ∧
    (0 ≤ pos → pos ≤ aU8VecLenTyped buf → flac_checked_flac_crc16_typed buf pos 0 = 0) := by
  have hnn := u8Len_nonneg buf
  refine ⟨crc16_step_range c b, ?_, ?_, ?_⟩
  · intro hbad
    unfold flac_checked_flac_crc16_typed
    by_cases hneg : clen < 0
    · simp only [hneg, ↓reduceDIte]
    · simp only [hneg, hbad, Bool.not_false, ↓reduceDIte]
  · intro hok
    have hcl0 : 0 ≤ clen := by
      unfold flac_checked_check_span_typed at hok
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hok; omega
    unfold flac_checked_flac_crc16_typed
    simp only [show ¬ (clen < 0) by omega, hok, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    exact crc16_loop_range buf pos (pos + clen) 0 clen hcl0 (by omega) (by omega)
  · intro hp0 hp1
    have hsp : flac_checked_check_span_typed (aU8VecLenTyped buf) pos 0 = true := by
      unfold flac_checked_check_span_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    unfold flac_checked_flac_crc16_typed
    simp only [show ¬ ((0 : Int) < 0) by omega, hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    unfold flac_checked_crc16_loop_typed; simp

/-- Universal Theorem 15: `flac-validate-into` invalid args/bounds/flags/caps fail closed with
    `-1`, and valid metadata-chain completion enforces `FLAG-METADATA-ONLY` (`bit 2` + trailing
    audio -> `-11`) and `FLAG-REQUIRE-FRAME` (`bit 1` + no frame -> `-10`). -/
theorem flac_validate_into_bad_args_and_flags_universal
    (buf mt : List Int) (pos end_ flags max_blk max_rt max_ch max_bs max_smp max_c max_p : Int) :
    ((aI64VecLenTyped mt < 10 ∨
      flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = false ∨
      flac_checked_flac_flags_valid_p_typed flags = false ∨
      max_blk < 1 ∨ max_c < 0 ∨ max_p < 0 ∨
      flac_checked_streaminfo_caps_ok_p_typed max_rt max_ch max_bs max_smp = false) →
      flac_checked_flac_validate_into_typed buf pos end_ flags max_blk max_rt max_ch max_bs
        max_smp max_c max_p mt = flac_checked_meta_fail_typed mt (-1)) := by
  intro hbad
  unfold flac_checked_flac_validate_into_typed
  have hcond : (if _h : aI64VecLenTyped mt < 10 then true
    else if _h : (!flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
    else if _h : (!flac_checked_flac_flags_valid_p_typed flags) = true then true
    else if _h : max_blk < 1 then true
    else if _h : max_c < 0 then true
    else if _h : max_p < 0 then true
    else !flac_checked_streaminfo_caps_ok_p_typed max_rt max_ch max_bs max_smp) = true := by
    by_cases h0 : aI64VecLenTyped mt < 10
    · simp only [h0, ↓reduceDIte]
    · simp only [h0, Bool.false_eq_true, ↓reduceDIte]
      by_cases h1 : (!flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true
      · simp only [h1, ↓reduceDIte]
      · simp only [h1, Bool.false_eq_true, ↓reduceDIte]
        by_cases h2 : (!flac_checked_flac_flags_valid_p_typed flags) = true
        · simp only [h2, ↓reduceDIte]
        · simp only [h2, Bool.false_eq_true, ↓reduceDIte]
          by_cases h3 : max_blk < 1
          · simp only [h3, ↓reduceDIte]
          · simp only [h3, Bool.false_eq_true, ↓reduceDIte]
            by_cases h4 : max_c < 0
            · simp only [h4, ↓reduceDIte]
            · simp only [h4, Bool.false_eq_true, ↓reduceDIte]
              by_cases h5 : max_p < 0
              · simp only [h5, ↓reduceDIte]
              · simp only [h5, Bool.false_eq_true, ↓reduceDIte]
                rcases hbad with h | h | h | h | h | h | h
                · exact absurd h h0
                · exfalso; apply h1; simp only [h, Bool.not_false]
                · exfalso; apply h2; simp only [h, Bool.not_false]
                · exact absurd h h3
                · exact absurd h h4
                · exact absurd h h5
                · simp only [h, Bool.not_false]
  simp only [hcond, ↓reduceDIte]

private theorem parse_streaminfo_cases (buf mt : List Int) (pos end_ max_rt max_ch max_bs max_smp : Int) :
    (∃ e : Int, e < 0 ∧
      flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt =
        flac_checked_meta_fail_typed mt e) ∨
    (0 ≤ pos ∧
      let si := pos + 8
      let w := flac_checked_get_be32_typed buf (si + 10)
      flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt =
        flac_checked_meta_write_typed mt (pos + 42)
          (aFxShrInt w 12) (aFxAndInt (aFxShrInt w 9) 7 + 1) (aFxAndInt (aFxShrInt w 4) 31 + 1)
          (aFxAndInt w 15 * 4294967296 + flac_checked_get_be32_typed buf (si + 14))
          (flac_checked_get_be16_typed buf si) (flac_checked_get_be16_typed buf (si + 2))
          1 (pos + 42) 1) := by
  unfold flac_checked_flac_parse_streaminfo_into_typed
  by_cases h1 : (if _h : aI64VecLenTyped mt < 10 then true
    else if _h : (!flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
    else !flac_checked_streaminfo_caps_ok_p_typed max_rt max_ch max_bs max_smp) = true
  · left; exact ⟨-1, by omega, by simp only [h1, ↓reduceDIte]⟩
  · have hpos_nn : 0 ≤ pos := by
      have hcb : flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
        cases hc : flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_
        · exfalso; apply h1
          by_cases hlt : aI64VecLenTyped mt < 10
          · simp only [hlt, ↓reduceDIte]
          · simp only [hlt, hc, Bool.not_false, ↓reduceDIte]
        · rfl
      unfold flac_checked_check_bounds_typed at hcb
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hcb; omega
    by_cases h2 : (if _h : end_ - pos < 42 then true else !flac_checked_flac_has_magic_p_typed buf pos end_) = true
    · left; exact ⟨-2, by omega, by simp only [h1, h2, Bool.false_eq_true, ↓reduceDIte]⟩
    · by_cases h3 : ((!decide (aFxAndInt (flac_checked_get_u8_typed buf (pos + 4)) 127 = 0)) ||
                     (!decide (flac_checked_get_be24_typed buf (pos + 5) = 34))) = true
      · left; exact ⟨-3, by omega, by simp only [h1, h2, h3, Bool.false_eq_true, ↓reduceDIte]⟩
      · by_cases h4 : ((((((((((decide (flac_checked_get_be16_typed buf (pos + 8) < 16) ||
            decide (flac_checked_get_be16_typed buf (pos + 8 + 2) < flac_checked_get_be16_typed buf (pos + 8))) ||
            decide (flac_checked_get_be16_typed buf (pos + 8 + 2) > max_bs)) ||
            (decide (flac_checked_get_be24_typed buf (pos + 8 + 7) > 0) &&
             decide (flac_checked_get_be24_typed buf (pos + 8 + 4) > flac_checked_get_be24_typed buf (pos + 8 + 7)))) ||
            decide (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 12 = 0)) ||
            decide (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 12 > max_rt)) ||
            decide (aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 9) 7 + 1 < 1)) ||
            decide (aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 9) 7 + 1 > max_ch)) ||
            decide (aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 4) 31 + 1 < 4)) ||
            decide (aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 4) 31 + 1 > 32)) ||
            decide (aFxAndInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 15 * 4294967296 +
              flac_checked_get_be32_typed buf (pos + 8 + 14) > max_smp)) = true
        · left; exact ⟨-4, by omega, by simp only [h1, h2, h3, h4, Bool.false_eq_true, ↓reduceDIte]⟩
        · right; exact ⟨hpos_nn, by simp only [h1, h2, h3, h4, Bool.false_eq_true, ↓reduceDIte]⟩

private theorem parse_streaminfo_len (buf mt : List Int) (pos end_ max_rt max_ch max_bs max_smp : Int) :
    aI64VecLenTyped (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt) =
      aI64VecLenTyped mt := by
  rcases parse_streaminfo_cases buf mt pos end_ max_rt max_ch max_bs max_smp with ⟨e, _, heq⟩ | ⟨_, heq⟩
  · rw [heq]; exact meta_fail_len mt e
  · rw [heq]; exact meta_write_len mt _ _ _ _ _ _ _ _ _ _

private theorem walk_meta_blocks_len
    (buf mt : List Int) (cur end_ flags max_blk max_c max_p count seen rem : Int) (hrem : rem ≥ 0) :
    aI64VecLenTyped (flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blk max_c max_p count seen mt rem hrem) =
      aI64VecLenTyped mt := by
  fun_induction flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blk max_c max_p count seen mt rem hrem
  · exact meta_fail_len _ _
  · exact meta_fail_len _ _
  · exact meta_fail_len _ _
  · exact meta_fail_len _ _
  · exact meta_fail_len _ _
  · repeat rw [put_i64_len]
  · rename_i ih; exact ih

private theorem parse_streaminfo_hygiene
    (buf mt : List Int) (pos end_ max_rt max_ch max_bs max_smp : Int) (hmt : 10 ≤ aI64VecLenTyped mt) :
    let res := flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt
    (flac_checked_flac_meta_rc_typed res < 0 →
      ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1) ∧
    (0 ≤ flac_checked_flac_meta_rc_typed res →
      0 < flac_checked_flac_meta_rc_typed res ∧
      aI64VecRefTyped res 8 = pos + 42 ∧ 0 ≤ pos) := by
  dsimp only
  rcases parse_streaminfo_cases buf mt pos end_ max_rt max_ch max_bs max_smp with ⟨e, he, heq⟩ | ⟨hpos, heq⟩
  · rw [heq]
    exact ⟨fun _ j hj1 hj10 => meta_fail_ref_hi mt e j hmt hj1 hj10,
           fun hge => by rw [meta_fail_rc mt e hmt] at hge; omega⟩
  · rw [heq]
    constructor
    · intro hlt; rw [meta_write_rc mt hmt] at hlt; omega
    · intro _
      refine ⟨by rw [meta_write_rc mt hmt]; omega, ?_, hpos⟩
      rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ 8 (by omega) (by omega)]; rfl

private theorem walk_meta_blocks_hygiene
    (buf mt : List Int) (cur end_ flags max_blk max_c max_p count seen rem : Int) (hrem : rem ≥ 0)
    (hmt : 10 ≤ aI64VecLenTyped mt) (hcur : 0 < cur) :
    let res := flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blk max_c max_p count seen mt rem hrem
    (flac_checked_flac_meta_rc_typed res < 0 →
      ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1) ∧
    (0 ≤ flac_checked_flac_meta_rc_typed res →
      0 < flac_checked_flac_meta_rc_typed res ∧ 0 < aI64VecRefTyped res 8) := by
  dsimp only
  fun_induction flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blk max_c max_p count seen mt rem hrem
  · exact ⟨fun _ j hj1 hj10 => meta_fail_ref_hi _ (-5) j hmt hj1 hj10,
           fun hge => by rw [meta_fail_rc _ (-5) hmt] at hge; omega⟩
  · exact ⟨fun _ j hj1 hj10 => meta_fail_ref_hi _ (-5) j hmt hj1 hj10,
           fun hge => by rw [meta_fail_rc _ (-5) hmt] at hge; omega⟩
  · exact ⟨fun _ j hj1 hj10 => meta_fail_ref_hi _ (-6) j hmt hj1 hj10,
           fun hge => by rw [meta_fail_rc _ (-6) hmt] at hge; omega⟩
  · exact ⟨fun _ j hj1 hj10 => meta_fail_ref_hi _ (-5) j hmt hj1 hj10,
           fun hge => by rw [meta_fail_rc _ (-5) hmt] at hge; omega⟩
  · exact ⟨fun _ j hj1 hj10 => meta_fail_ref_hi _ _ j hmt hj1 hj10,
           fun hge => by rw [meta_fail_rc _ _ hmt] at hge; omega⟩
  · have hrc_eq : ∀ (v0 v7 v8 v9 : Int),
        flac_checked_flac_meta_rc_typed
          (flac_checked_put_i64_typed (flac_checked_put_i64_typed (flac_checked_put_i64_typed
            (flac_checked_put_i64_typed mt 0 v0) 7 v7) 8 v8) 9 v9) = v0 := by
      intro v0 v7 v8 v9
      unfold flac_checked_flac_meta_rc_typed flac_checked_get_i64_typed
      rw [put_i64_len, put_i64_len, put_i64_len, put_i64_len]
      simp only [show ¬ (aI64VecLenTyped mt < 10) by omega,
                 show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
                   simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
      rw [put_i64_ref_ne _ 9 0 _ (by omega) (by omega),
          put_i64_ref_ne _ 8 0 _ (by omega) (by omega),
          put_i64_ref_ne _ 7 0 _ (by omega) (by omega)]
      exact put_i64_ref_same mt 0 v0 (by omega) (by omega)
    have h8_eq : ∀ (v0 v7 v8 v9 : Int),
        aI64VecRefTyped
          (flac_checked_put_i64_typed (flac_checked_put_i64_typed (flac_checked_put_i64_typed
            (flac_checked_put_i64_typed mt 0 v0) 7 v7) 8 v8) 9 v9) 8 = v8 := by
      intro v0 v7 v8 v9
      rw [put_i64_ref_ne _ 9 8 _ (by omega) (by omega)]
      exact put_i64_ref_same _ 8 v8 (by omega) (by rw [put_i64_len, put_i64_len]; omega)
    have hpos : ∀ (c : Int), 0 < c → 0 < (c + 4) + flac_checked_get_be24_typed buf (c + 1) := by
      intro c hc; have := (get_be24_bounds buf (c + 1)).1; omega
    constructor
    · intro hlt; rw [hrc_eq] at hlt; have := hpos _ hcur; omega
    · intro _; rw [hrc_eq, h8_eq]; have := hpos _ hcur; exact ⟨this, this⟩
  · rename_i ih
    have hpos : ∀ (c : Int), 0 < c → 0 < (c + 4) + flac_checked_get_be24_typed buf (c + 1) := by
      intro c hc; have := (get_be24_bounds buf (c + 1)).1; omega
    exact ih (hpos _ hcur)

private theorem dite_neg10_or_pos (P : Prop) [Decidable P] (f : ¬P → Int)
    (hf : ∀ h : ¬P, f h < 0 ∨ 0 < f h) :
    (if _h : P then (-10 : Int) else f _h) < 0 ∨ 0 < (if _h : P then (-10 : Int) else f _h) := by
  by_cases h : P
  · simp only [h, ↓reduceDIte]; left; omega
  · simp only [h, ↓reduceDIte]; exact hf h

private theorem check_first_frame_hdr_pos_or_neg (buf : List Int) (p end_ si_ch si_max_bs : Int) (hp : 0 < p) :
    flac_checked_check_first_frame_hdr_typed buf p end_ si_ch si_max_bs < 0 ∨
    0 < flac_checked_check_first_frame_hdr_typed buf p end_ si_ch si_max_bs := by
  unfold flac_checked_check_first_frame_hdr_typed
  refine dite_neg10_or_pos _ _ (fun _ => ?_)
  refine dite_neg10_or_pos _ _ (fun _ => ?_)
  refine dite_neg10_or_pos _ _ (fun _ => ?_)
  refine dite_neg10_or_pos _ _ (fun hge => ?_)
  refine dite_neg10_or_pos _ _ (fun _ => ?_)
  refine dite_neg10_or_pos _ _ (fun _ => ?_)
  refine dite_neg10_or_pos _ _ (fun _ => ?_)
  refine dite_neg10_or_pos _ _ (fun _ => ?_)
  right; omega

private theorem dite_pred {A : Type} {P : A -> Prop} {c : Prop} [Decidable c]
    {a : c -> A} {b : Not c -> A} (ha : forall h, P (a h)) (hb : forall h, P (b h)) :
    P (if h : c then a h else b h) := by
  by_cases hc : c
  next => simp only [hc, dite_true]; exact ha hc
  next => simp only [hc, dite_false]; exact hb hc

/-- Universal Theorem 16: `flac-validate-into` preserves `meta` length unconditionally, and for
    any `>= 10`-slot `meta`, whenever `rc < 0`, EVERY slot `1..9` is cleared to `-1` (zero stale
    metadata leak on any error path), and whenever `rc >= 0`, `rc > 0` strictly. -/
theorem flac_validate_into_error_hygiene_universal
    (buf mt : List Int) (pos end_ flags max_blk max_rt max_ch max_bs max_smp max_c max_p : Int) :
    let res := flac_checked_flac_validate_into_typed buf pos end_ flags max_blk max_rt max_ch
      max_bs max_smp max_c max_p mt
    aI64VecLenTyped res = aI64VecLenTyped mt ∧
    (10 ≤ aI64VecLenTyped mt →
      (flac_checked_flac_meta_rc_typed res < 0 →
        ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1) ∧
      (0 ≤ flac_checked_flac_meta_rc_typed res → 0 < flac_checked_flac_meta_rc_typed res)) := by
  dsimp only
  unfold flac_checked_flac_validate_into_typed
  refine dite_pred (P := fun res =>
    aI64VecLenTyped res = aI64VecLenTyped mt /\
    (10 <= aI64VecLenTyped mt ->
      (flac_checked_flac_meta_rc_typed res < 0 ->
        forall j : Int, 1 <= j -> j < 10 -> aI64VecRefTyped res j = -1) /\
      (0 <= flac_checked_flac_meta_rc_typed res -> 0 < flac_checked_flac_meta_rc_typed res))) ?_ ?_
  next =>
    intro _hbad
    exact And.intro (meta_fail_len mt (-1)) (fun hmt =>
      And.intro (fun _ j hj1 hj10 => meta_fail_ref_hi mt (-1) j hmt hj1 hj10)
        (fun hge => by rw [meta_fail_rc mt (-1) hmt] at hge; omega))
  next =>
    intro hbad
    have hl0 := parse_streaminfo_len buf mt pos end_ max_rt max_ch max_bs max_smp
    by_cases hrc0 : flac_checked_flac_meta_rc_typed
        (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt) < 0
    · simp only [hrc0, ↓reduceDIte]
      exact ⟨hl0, fun hmt =>
        ⟨fun _ => (parse_streaminfo_hygiene buf mt pos end_ max_rt max_ch max_bs max_smp hmt).1 hrc0,
         fun hge => by omega⟩⟩
    · simp only [hrc0, ↓reduceDIte]
      have hmb_nn : ¬ (max_blk < 1) := by
        intro hlt; apply hbad
        by_cases h0 : aI64VecLenTyped mt < 10; · simp only [h0, ↓reduceDIte]
        simp only [h0, Bool.false_eq_true, ↓reduceDIte]
        by_cases h1 : (!flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true; · simp only [h1, ↓reduceDIte]
        simp only [h1, Bool.false_eq_true, ↓reduceDIte]
        by_cases h2 : (!flac_checked_flac_flags_valid_p_typed flags) = true; · simp only [h2, ↓reduceDIte]
        simp only [h2, hlt, Bool.false_eq_true, ↓reduceDIte]
      have hmrem_nn : 0 ≤ (if _h : end_ ≤ pos then (1 : Int) else Int.fdiv (end_ - pos) 4 + 1) := by
        split
        · omega
        · have := Int.fdiv_nonneg (show 0 ≤ end_ - pos by omega) (show (0 : Int) ≤ 4 by omega); omega
      have hm1_props : ∀ m1, m1 = (if _h : decide (flac_checked_get_u8_typed buf (pos + 4) ≥ 128) = true
          then flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt
          else flac_checked_walk_meta_blocks_typed buf (pos + 42) end_ flags max_blk max_c max_p 1 1
            (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt)
            (if _h : end_ ≤ pos then 1 else Int.fdiv (end_ - pos) 4 + 1) hmrem_nn) →
          aI64VecLenTyped m1 = aI64VecLenTyped mt ∧
          (10 ≤ aI64VecLenTyped mt →
            (flac_checked_flac_meta_rc_typed m1 < 0 →
              ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped m1 j = -1) ∧
            (0 ≤ flac_checked_flac_meta_rc_typed m1 →
              0 < flac_checked_flac_meta_rc_typed m1 ∧ 0 < aI64VecRefTyped m1 8)) := by
        intro m1 hm1; subst hm1
        by_cases hsl : decide (flac_checked_get_u8_typed buf (pos + 4) ≥ 128) = true
        · simp only [hsl, ↓reduceDIte]
          exact ⟨hl0, fun hmt =>
            have h0 := parse_streaminfo_hygiene buf mt pos end_ max_rt max_ch max_bs max_smp hmt
            have hok0 := h0.2 (by omega)
            ⟨h0.1, fun _ => ⟨hok0.1, by rw [hok0.2.1]; omega⟩⟩⟩
        · simp only [hsl, Bool.false_eq_true, ↓reduceDIte]
          refine ⟨by rw [walk_meta_blocks_len]; exact hl0, fun hmt => ?_⟩
          have h0 := parse_streaminfo_hygiene buf mt pos end_ max_rt max_ch max_bs max_smp hmt
          have hok0 := h0.2 (by omega)
          exact walk_meta_blocks_hygiene buf _ (pos + 42) end_ flags max_blk max_c max_p 1 1
            _ hmrem_nn (by rw [hl0]; exact hmt) (by omega)
      generalize hm1_eq : (if _h : decide (flac_checked_get_u8_typed buf (pos + 4) ≥ 128) = true
          then flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt
          else flac_checked_walk_meta_blocks_typed buf (pos + 42) end_ flags max_blk max_c max_p 1 1
            (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt)
            (if _h : end_ ≤ pos then 1 else Int.fdiv (end_ - pos) 4 + 1) hmrem_nn) = m1
      have hm1 := hm1_props m1 hm1_eq.symm
      by_cases hrc1 : flac_checked_flac_meta_rc_typed m1 < 0
      · simp only [hrc1, ↓reduceDIte]
        exact ⟨hm1.1, fun hmt => ⟨fun _ => (hm1.2 hmt).1 hrc1, fun hge => by omega⟩⟩
      · simp only [hrc1, ↓reduceDIte]
        by_cases hf2 : (flac_checked_flag_set_p_typed flags 2 && decide (flac_checked_get_i64_typed m1 8 < end_)) = true
        · simp only [hf2, ↓reduceDIte]
          exact ⟨by rw [meta_fail_len]; exact hm1.1, fun hmt =>
            ⟨fun _ j hj1 hj10 => meta_fail_ref_hi m1 (-11) j (by rw [hm1.1]; exact hmt) hj1 hj10,
             fun hge => by rw [meta_fail_rc m1 (-11) (by rw [hm1.1]; exact hmt)] at hge; omega⟩⟩
        · simp only [hf2, Bool.false_eq_true, ↓reduceDIte]
          by_cases hf1 : (flac_checked_flag_set_p_typed flags 1 && decide (flac_checked_get_i64_typed m1 8 = end_)) = true
          · simp only [hf1, ↓reduceDIte]
            exact ⟨by rw [meta_fail_len]; exact hm1.1, fun hmt =>
              ⟨fun _ j hj1 hj10 => meta_fail_ref_hi m1 (-10) j (by rw [hm1.1]; exact hmt) hj1 hj10,
               fun hge => by rw [meta_fail_rc m1 (-10) (by rw [hm1.1]; exact hmt)] at hge; omega⟩⟩
          · simp only [hf1, Bool.false_eq_true, ↓reduceDIte]
            by_cases heq : flac_checked_get_i64_typed m1 8 = end_
            · simp only [heq, ↓reduceDIte]
              exact ⟨hm1.1, fun hmt => ⟨fun hlt => by omega, fun _ => ((hm1.2 hmt).2 (by omega)).1⟩⟩
            · simp only [heq, ↓reduceDIte]
              by_cases hfn : flac_checked_check_first_frame_hdr_typed buf (flac_checked_get_i64_typed m1 8) end_ (flac_checked_get_i64_typed m1 2) (flac_checked_get_i64_typed m1 6) < 0
              · simp only [hfn, ↓reduceDIte]
                exact ⟨by rw [meta_fail_len]; exact hm1.1, fun hmt =>
                  ⟨fun _ j hj1 hj10 => meta_fail_ref_hi m1 _ j (by rw [hm1.1]; exact hmt) hj1 hj10,
                   fun hge => by rw [meta_fail_rc m1 _ (by rw [hm1.1]; exact hmt)] at hge; omega⟩⟩
              · simp only [hfn, ↓reduceDIte]
                refine ⟨by rw [put_i64_len, put_i64_len]; exact hm1.1, fun hmt => ?_⟩
                have hm1_len : 10 ≤ aI64VecLenTyped m1 := by rw [hm1.1]; exact hmt
                have haoff_pos : 0 < flac_checked_get_i64_typed m1 8 := by
                  unfold flac_checked_get_i64_typed
                  simp only [show ((decide ((8 : Int) ≥ 0)) && (decide ((8 : Int) < aI64VecLenTyped m1))) = true by
                               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
                  exact ((hm1.2 hmt).2 (by omega)).2
                have hfpos : 0 < flac_checked_check_first_frame_hdr_typed buf (flac_checked_get_i64_typed m1 8) end_ (flac_checked_get_i64_typed m1 2) (flac_checked_get_i64_typed m1 6) := by
                  rcases check_first_frame_hdr_pos_or_neg buf _ end_ _ _ haoff_pos with hlt | hpos
                  · exact absurd hlt hfn
                  · exact hpos
                have hrc_eq : flac_checked_flac_meta_rc_typed
                    (flac_checked_put_i64_typed (flac_checked_put_i64_typed m1 0
                      (flac_checked_check_first_frame_hdr_typed buf (flac_checked_get_i64_typed m1 8) end_ (flac_checked_get_i64_typed m1 2) (flac_checked_get_i64_typed m1 6)))
                      9 (aFxOrInt (flac_checked_get_i64_typed m1 9) 256)) =
                    flac_checked_check_first_frame_hdr_typed buf (flac_checked_get_i64_typed m1 8) end_ (flac_checked_get_i64_typed m1 2) (flac_checked_get_i64_typed m1 6) := by
                  unfold flac_checked_flac_meta_rc_typed flac_checked_get_i64_typed
                  rw [put_i64_len, put_i64_len]
                  simp only [show ¬ (aI64VecLenTyped m1 < 10) by omega,
                             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped m1))) = true by
                               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
                  rw [put_i64_ref_ne _ 9 0 _ (by omega) (by omega)]
                  exact put_i64_ref_same m1 0 _ (by omega) (by omega)
                rw [hrc_eq]
                exact ⟨fun hlt => by omega, fun _ => hfpos⟩

private theorem parse_streaminfo_slots_indep
    (buf mt1 mt2 : List Int) (pos end_ max_rt max_ch max_bs max_smp : Int)
    (hm1 : 10 ≤ aI64VecLenTyped mt1) (hm2 : 10 ≤ aI64VecLenTyped mt2) :
    ∀ j : Int, 0 ≤ j → j < 10 →
      aI64VecRefTyped (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt1) j =
      aI64VecRefTyped (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt2) j := by
  intro j hj0 hj10
  have h1 : ¬ (aI64VecLenTyped mt1 < 10) := by omega
  have h2 : ¬ (aI64VecLenTyped mt2 < 10) := by omega
  unfold flac_checked_flac_parse_streaminfo_into_typed
  simp only [h1, h2, ↓reduceDIte]
  by_cases ha : (if _h : (!flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
    else !flac_checked_streaminfo_caps_ok_p_typed max_rt max_ch max_bs max_smp) = true
  · simp only [ha, ↓reduceDIte]; unfold flac_checked_meta_fail_typed; dsimp only
    simp only [h1, h2, ↓reduceDIte]
    rw [meta_write_ref mt1 hm1 _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
        meta_write_ref mt2 hm2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
  · simp only [ha, Bool.false_eq_true, ↓reduceDIte]
    by_cases hb : (if _h : end_ - pos < 42 then true else !flac_checked_flac_has_magic_p_typed buf pos end_) = true
    · simp only [hb, ↓reduceDIte]; unfold flac_checked_meta_fail_typed; dsimp only
      simp only [h1, h2, ↓reduceDIte]
      rw [meta_write_ref mt1 hm1 _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
          meta_write_ref mt2 hm2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
    · simp only [hb, Bool.false_eq_true, ↓reduceDIte]
      by_cases hc : ((!decide (aFxAndInt (flac_checked_get_u8_typed buf (pos + 4)) 127 = 0)) ||
                     (!decide (flac_checked_get_be24_typed buf (pos + 5) = 34))) = true
      · simp only [hc, ↓reduceDIte]; unfold flac_checked_meta_fail_typed; dsimp only
        simp only [h1, h2, ↓reduceDIte]
        rw [meta_write_ref mt1 hm1 _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
            meta_write_ref mt2 hm2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
      · simp only [hc, Bool.false_eq_true, ↓reduceDIte]
        by_cases hd : ((((((((((decide (flac_checked_get_be16_typed buf (pos + 8) < 16) ||
            decide (flac_checked_get_be16_typed buf (pos + 8 + 2) < flac_checked_get_be16_typed buf (pos + 8))) ||
            decide (flac_checked_get_be16_typed buf (pos + 8 + 2) > max_bs)) ||
            (decide (flac_checked_get_be24_typed buf (pos + 8 + 7) > 0) &&
             decide (flac_checked_get_be24_typed buf (pos + 8 + 4) > flac_checked_get_be24_typed buf (pos + 8 + 7)))) ||
            decide (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 12 = 0)) ||
            decide (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 12 > max_rt)) ||
            decide (aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 9) 7 + 1 < 1)) ||
            decide (aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 9) 7 + 1 > max_ch)) ||
            decide (aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 4) 31 + 1 < 4)) ||
            decide (aFxAndInt (aFxShrInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 4) 31 + 1 > 32)) ||
            decide (aFxAndInt (flac_checked_get_be32_typed buf (pos + 8 + 10)) 15 * 4294967296 +
              flac_checked_get_be32_typed buf (pos + 8 + 14) > max_smp)) = true
        · simp only [hd, ↓reduceDIte]; unfold flac_checked_meta_fail_typed; dsimp only
          simp only [h1, h2, ↓reduceDIte]
          rw [meta_write_ref mt1 hm1 _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
              meta_write_ref mt2 hm2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
        · simp only [hd, Bool.false_eq_true, ↓reduceDIte]
          rw [meta_write_ref mt1 hm1 _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
              meta_write_ref mt2 hm2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]

private theorem walk_meta_blocks_slots_indep
    (buf mt1 mt2 : List Int) (cur end_ flags max_blk max_c max_p count seen rem : Int) (hrem : rem ≥ 0)
    (hm1 : 10 ≤ aI64VecLenTyped mt1) (hm2 : 10 ≤ aI64VecLenTyped mt2)
    (heq : ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped mt1 j = aI64VecRefTyped mt2 j) :
    ∀ j : Int, 0 ≤ j → j < 10 →
      aI64VecRefTyped (flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blk max_c max_p count seen mt1 rem hrem) j =
      aI64VecRefTyped (flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blk max_c max_p count seen mt2 rem hrem) j := by
  fun_induction flac_checked_walk_meta_blocks_typed buf cur end_ flags max_blk max_c max_p count seen mt1 rem hrem
  · intro j hj0 hj10
    unfold flac_checked_walk_meta_blocks_typed; simp +zetaDelta only [*, ↓reduceDIte]
    unfold flac_checked_meta_fail_typed; dsimp only
    simp only [show ¬ (aI64VecLenTyped mt1 < 10) by omega, show ¬ (aI64VecLenTyped mt2 < 10) by omega, ↓reduceDIte]
    rw [meta_write_ref mt1 hm1 _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
        meta_write_ref mt2 hm2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
  · intro j hj0 hj10
    unfold flac_checked_walk_meta_blocks_typed; simp +zetaDelta only [*, ↓reduceDIte]
    unfold flac_checked_meta_fail_typed; dsimp only
    simp only [show ¬ (aI64VecLenTyped mt1 < 10) by omega, show ¬ (aI64VecLenTyped mt2 < 10) by omega, ↓reduceDIte]
    rw [meta_write_ref mt1 hm1 _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
        meta_write_ref mt2 hm2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
  · intro j hj0 hj10
    unfold flac_checked_walk_meta_blocks_typed; simp +zetaDelta only [*, ↓reduceDIte]
    unfold flac_checked_meta_fail_typed; dsimp only
    simp only [show ¬ (aI64VecLenTyped mt1 < 10) by omega, show ¬ (aI64VecLenTyped mt2 < 10) by omega, ↓reduceDIte]
    rw [meta_write_ref mt1 hm1 _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
        meta_write_ref mt2 hm2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
  · intro j hj0 hj10
    unfold flac_checked_walk_meta_blocks_typed; simp +zetaDelta only [*, ↓reduceDIte]
    unfold flac_checked_meta_fail_typed; dsimp only
    simp only [show ¬ (aI64VecLenTyped mt1 < 10) by omega, show ¬ (aI64VecLenTyped mt2 < 10) by omega, ↓reduceDIte]
    rw [meta_write_ref mt1 hm1 _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
        meta_write_ref mt2 hm2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
  · intro j hj0 hj10
    unfold flac_checked_walk_meta_blocks_typed; simp +zetaDelta only [*, ↓reduceDIte]
    unfold flac_checked_meta_fail_typed; dsimp only
    simp only [show ¬ (aI64VecLenTyped mt1 < 10) by omega, show ¬ (aI64VecLenTyped mt2 < 10) by omega, ↓reduceDIte]
    rw [meta_write_ref mt1 hm1 _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
        meta_write_ref mt2 hm2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
  · intro j hj0 hj10
    unfold flac_checked_walk_meta_blocks_typed; simp +zetaDelta only [*, ↓reduceDIte]
    by_cases hj9 : j = 9
    · subst hj9
      rw [put_i64_ref_same _ 9 _ (by omega) (by rw [put_i64_len, put_i64_len, put_i64_len]; omega),
          put_i64_ref_same _ 9 _ (by omega) (by rw [put_i64_len, put_i64_len, put_i64_len]; omega)]
    · rw [put_i64_ref_ne _ 9 j _ hj0 hj9, put_i64_ref_ne _ 9 j _ hj0 hj9]
      by_cases hj8 : j = 8
      · subst hj8
        rw [put_i64_ref_same _ 8 _ (by omega) (by rw [put_i64_len, put_i64_len]; omega),
            put_i64_ref_same _ 8 _ (by omega) (by rw [put_i64_len, put_i64_len]; omega)]
      · rw [put_i64_ref_ne _ 8 j _ hj0 hj8, put_i64_ref_ne _ 8 j _ hj0 hj8]
        by_cases hj7 : j = 7
        · subst hj7
          rw [put_i64_ref_same _ 7 _ (by omega) (by rw [put_i64_len]; omega),
              put_i64_ref_same _ 7 _ (by omega) (by rw [put_i64_len]; omega)]
        · rw [put_i64_ref_ne _ 7 j _ hj0 hj7, put_i64_ref_ne _ 7 j _ hj0 hj7]
          by_cases hj0' : j = 0
          · subst hj0'
            rw [put_i64_ref_same _ 0 _ (by omega) (by omega),
                put_i64_ref_same _ 0 _ (by omega) (by omega)]
          · rw [put_i64_ref_ne _ 0 j _ hj0 hj0', put_i64_ref_ne _ 0 j _ hj0 hj0']
            exact heq j hj0 hj10
  next ih =>
    intro j hj0 hj10
    rw [ih j hj0 hj10]
    clear ih
    conv => rhs; rw [flac_checked_walk_meta_blocks_typed.eq_def]
    simp +zetaDelta only [*, Bool.false_eq_true, dite_true, dite_false]

/-- Universal Theorem 17: `flac-validate-into` `rc` is independent of initial stale contents
    of any `>= 10`-slot `meta`, and `flac-valid? = true ↔ flac-validate > 0 ↔
    flac-meta-rc (flac-validate-into ... meta) > 0` (and `↔ ≥ 0`). -/
theorem flac_valid_iff_rc_pos_universal
    (buf mt : List Int) (pos end_ flags max_blk max_rt max_ch max_bs max_smp max_c max_p : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    flac_checked_flac_validate_typed buf pos end_ flags max_blk max_rt max_ch max_bs max_smp max_c max_p =
      flac_checked_flac_meta_rc_typed
        (flac_checked_flac_validate_into_typed buf pos end_ flags max_blk max_rt max_ch max_bs max_smp max_c max_p mt) ∧
    (flac_checked_flac_valid_p_typed buf pos end_ flags max_blk max_rt max_ch max_bs max_smp max_c max_p = true ↔
      0 < flac_checked_flac_meta_rc_typed
        (flac_checked_flac_validate_into_typed buf pos end_ flags max_blk max_rt max_ch max_bs max_smp max_c max_p mt)) := by
  have hnew_len : 10 ≤ aI64VecLenTyped flac_checked_flac_meta_new_typed := by decide
  have hrc_eq : flac_checked_flac_meta_rc_typed
      (flac_checked_flac_validate_into_typed buf pos end_ flags max_blk max_rt max_ch max_bs max_smp max_c max_p flac_checked_flac_meta_new_typed) =
      flac_checked_flac_meta_rc_typed
      (flac_checked_flac_validate_into_typed buf pos end_ flags max_blk max_rt max_ch max_bs max_smp max_c max_p mt) := by
    have h1 : ¬ (aI64VecLenTyped flac_checked_flac_meta_new_typed < 10) := by omega
    have h2 : ¬ (aI64VecLenTyped mt < 10) := by omega
    unfold flac_checked_flac_validate_into_typed
    simp only [h1, h2, ↓reduceDIte]
    by_cases hbad : (if _h : (!flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
      else if _h : (!flac_checked_flac_flags_valid_p_typed flags) = true then true
      else if _h : max_blk < 1 then true
      else if _h : max_c < 0 then true
      else if _h : max_p < 0 then true
      else !flac_checked_streaminfo_caps_ok_p_typed max_rt max_ch max_bs max_smp) = true
    · simp only [hbad, ↓reduceDIte]
      rw [meta_fail_rc _ (-1) hnew_len, meta_fail_rc mt (-1) hmt]
    · simp only [hbad, Bool.false_eq_true, ↓reduceDIte]
      have hmb_nn : ¬ (max_blk < 1) := by
        intro hlt; apply hbad
        by_cases ha : (!flac_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true; · simp only [ha, ↓reduceDIte]
        simp only [ha, Bool.false_eq_true, ↓reduceDIte]
        by_cases hb : (!flac_checked_flac_flags_valid_p_typed flags) = true; · simp only [hb, ↓reduceDIte]
        simp only [hb, hlt, Bool.false_eq_true, ↓reduceDIte]
      have hl0a : 10 ≤ aI64VecLenTyped (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp flac_checked_flac_meta_new_typed) := by
        rw [parse_streaminfo_len]; exact hnew_len
      have hl0b : 10 ≤ aI64VecLenTyped (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt) := by
        rw [parse_streaminfo_len]; exact hmt
      have h0eq := parse_streaminfo_slots_indep buf flac_checked_flac_meta_new_typed mt pos end_ max_rt max_ch max_bs max_smp hnew_len hmt
      have hrc0_eq : flac_checked_flac_meta_rc_typed (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp flac_checked_flac_meta_new_typed) =
                     flac_checked_flac_meta_rc_typed (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt) := by
        unfold flac_checked_flac_meta_rc_typed flac_checked_get_i64_typed
        simp only [show ¬ (aI64VecLenTyped (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp flac_checked_flac_meta_new_typed) < 10) by omega,
                   show ¬ (aI64VecLenTyped (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt) < 10) by omega,
                   show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp flac_checked_flac_meta_new_typed)))) = true by
                     simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                   show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt)))) = true by
                     simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
        exact h0eq 0 (by omega) (by omega)
      rw [hrc0_eq]
      by_cases hrc0 : flac_checked_flac_meta_rc_typed (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt) < 0
      · simp only [hrc0, ↓reduceDIte]; exact hrc0_eq
      · simp only [hrc0, ↓reduceDIte]
        have hmrem_nn : 0 ≤ (if _h : end_ ≤ pos then (1 : Int) else Int.fdiv (end_ - pos) 4 + 1) := by
          split
          · omega
          · have := Int.fdiv_nonneg (show 0 ≤ end_ - pos by omega) (show (0 : Int) ≤ 4 by omega); omega
        have hm1_rel : ∀ m1a m1b,
            m1a = (if _h : decide (flac_checked_get_u8_typed buf (pos + 4) ≥ 128) = true
              then flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp flac_checked_flac_meta_new_typed
              else flac_checked_walk_meta_blocks_typed buf (pos + 42) end_ flags max_blk max_c max_p 1 1
                (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp flac_checked_flac_meta_new_typed)
                (if _h : end_ ≤ pos then 1 else Int.fdiv (end_ - pos) 4 + 1) hmrem_nn) →
            m1b = (if _h : decide (flac_checked_get_u8_typed buf (pos + 4) ≥ 128) = true
              then flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt
              else flac_checked_walk_meta_blocks_typed buf (pos + 42) end_ flags max_blk max_c max_p 1 1
                (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt)
                (if _h : end_ ≤ pos then 1 else Int.fdiv (end_ - pos) 4 + 1) hmrem_nn) →
            10 ≤ aI64VecLenTyped m1a ∧ 10 ≤ aI64VecLenTyped m1b ∧
            (∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped m1a j = aI64VecRefTyped m1b j) := by
          intro m1a m1b ha hb; subst ha hb
          by_cases hsl : decide (flac_checked_get_u8_typed buf (pos + 4) ≥ 128) = true
          · simp only [hsl, ↓reduceDIte]; exact ⟨hl0a, hl0b, h0eq⟩
          · simp only [hsl, Bool.false_eq_true, ↓reduceDIte]
            exact ⟨by rw [walk_meta_blocks_len]; exact hl0a,
                   by rw [walk_meta_blocks_len]; exact hl0b,
                   walk_meta_blocks_slots_indep buf _ _ (pos + 42) end_ flags max_blk max_c max_p 1 1
                     _ hmrem_nn hl0a hl0b h0eq⟩
        generalize hm1a_eq : (if _h : decide (flac_checked_get_u8_typed buf (pos + 4) ≥ 128) = true
              then flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp flac_checked_flac_meta_new_typed
              else flac_checked_walk_meta_blocks_typed buf (pos + 42) end_ flags max_blk max_c max_p 1 1
                (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp flac_checked_flac_meta_new_typed)
                (if _h : end_ ≤ pos then 1 else Int.fdiv (end_ - pos) 4 + 1) hmrem_nn) = m1a
        generalize hm1b_eq : (if _h : decide (flac_checked_get_u8_typed buf (pos + 4) ≥ 128) = true
              then flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt
              else flac_checked_walk_meta_blocks_typed buf (pos + 42) end_ flags max_blk max_c max_p 1 1
                (flac_checked_flac_parse_streaminfo_into_typed buf pos end_ max_rt max_ch max_bs max_smp mt)
                (if _h : end_ ≤ pos then 1 else Int.fdiv (end_ - pos) 4 + 1) hmrem_nn) = m1b
        have ⟨hl1a, hl1b, h1eq⟩ := hm1_rel m1a m1b hm1a_eq.symm hm1b_eq.symm
        have hrc1_eq : flac_checked_flac_meta_rc_typed m1a = flac_checked_flac_meta_rc_typed m1b := by
          unfold flac_checked_flac_meta_rc_typed flac_checked_get_i64_typed
          simp only [show ¬ (aI64VecLenTyped m1a < 10) by omega, show ¬ (aI64VecLenTyped m1b < 10) by omega,
                     show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped m1a))) = true by
                       simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                     show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped m1b))) = true by
                       simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
          exact h1eq 0 (by omega) (by omega)
        have hget_eq : ∀ idx : Int, 0 ≤ idx → idx < 10 →
            flac_checked_get_i64_typed m1a idx = flac_checked_get_i64_typed m1b idx := by
          intro idx hi0 hi10
          unfold flac_checked_get_i64_typed
          simp only [show ((decide (idx ≥ 0)) && (decide (idx < aI64VecLenTyped m1a))) = true by
                       simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                     show ((decide (idx ≥ 0)) && (decide (idx < aI64VecLenTyped m1b))) = true by
                       simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
          exact h1eq idx hi0 hi10
        rw [hrc1_eq, hget_eq 8 (by omega) (by omega), hget_eq 2 (by omega) (by omega), hget_eq 6 (by omega) (by omega), hget_eq 9 (by omega) (by omega)]
        by_cases hrc1 : flac_checked_flac_meta_rc_typed m1b < 0
        · simp only [hrc1, ↓reduceDIte]; exact hrc1_eq
        · simp only [hrc1, ↓reduceDIte]
          by_cases hf2 : (flac_checked_flag_set_p_typed flags 2 && decide (flac_checked_get_i64_typed m1b 8 < end_)) = true
          · simp only [hf2, ↓reduceDIte]; rw [meta_fail_rc m1a (-11) hl1a, meta_fail_rc m1b (-11) hl1b]
          · simp only [hf2, Bool.false_eq_true, ↓reduceDIte]
            by_cases hf1 : (flac_checked_flag_set_p_typed flags 1 && decide (flac_checked_get_i64_typed m1b 8 = end_)) = true
            · simp only [hf1, ↓reduceDIte]; rw [meta_fail_rc m1a (-10) hl1a, meta_fail_rc m1b (-10) hl1b]
            · simp only [hf1, Bool.false_eq_true, ↓reduceDIte]
              by_cases heq : flac_checked_get_i64_typed m1b 8 = end_
              · simp only [heq, ↓reduceDIte]; exact hrc1_eq
              · simp only [heq, ↓reduceDIte]
                by_cases hfn : flac_checked_check_first_frame_hdr_typed buf (flac_checked_get_i64_typed m1b 8) end_ (flac_checked_get_i64_typed m1b 2) (flac_checked_get_i64_typed m1b 6) < 0
                · simp only [hfn, ↓reduceDIte]; rw [meta_fail_rc m1a _ hl1a, meta_fail_rc m1b _ hl1b]
                · simp only [hfn, ↓reduceDIte]
                  unfold flac_checked_flac_meta_rc_typed flac_checked_get_i64_typed
                  rw [put_i64_len, put_i64_len, put_i64_len, put_i64_len]
                  simp only [show ¬ (aI64VecLenTyped m1a < 10) by omega, show ¬ (aI64VecLenTyped m1b < 10) by omega,
                             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped m1a))) = true by
                               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped m1b))) = true by
                               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
                  rw [put_i64_ref_ne _ 9 0 _ (by omega) (by omega), put_i64_ref_ne _ 9 0 _ (by omega) (by omega),
                      put_i64_ref_same m1a 0 _ (by omega) (by omega), put_i64_ref_same m1b 0 _ (by omega) (by omega)]
  refine ⟨hrc_eq, ?_⟩
  unfold flac_checked_flac_valid_p_typed flac_checked_flac_validate_typed; dsimp only
  rw [hrc_eq]
  simp only [decide_eq_true_eq]
  have hhyg := (flac_validate_into_error_hygiene_universal buf mt pos end_ flags max_blk max_rt max_ch max_bs max_smp max_c max_p).2 hmt
  exact ⟨fun hge => hhyg.2 hge, fun hpos => by omega⟩

/-- Universal Theorem 18: exact `flac-encode-silent-size` formula (`-1` on invalid params,
    else `52 + ((channels * (8 + bits_per_sample) + 7) / 8) >= 54`) and exact
    `flac-encode-silent-check` rejection (`-1` on invalid params/bounds, `-12` on undersized
    `dst`, else exact size). -/
theorem flac_encode_silent_size_and_check_universal
    (rate ch bps bs dst_len wp : Int) :
    (flac_checked_flac_encode_silent_size_typed rate ch bps bs =
      if rate < 1 ∨ rate > 1048575 ∨ ch < 1 ∨ ch > 8 ∨ bps < 4 ∨ bps > 32 ∨ bs < 16 ∨ bs > 65535
      then -1
      else 52 + Int.fdiv (ch * (8 + bps) + 7) 8) ∧
    (1 ≤ rate → rate ≤ 1048575 → 1 ≤ ch → ch ≤ 8 → 4 ≤ bps → bps ≤ 32 → 16 ≤ bs → bs ≤ 65535 →
      54 ≤ flac_checked_flac_encode_silent_size_typed rate ch bps bs) ∧
    (let sz := flac_checked_flac_encode_silent_size_typed rate ch bps bs
     flac_checked_flac_encode_silent_check_typed rate ch bps bs dst_len wp =
       if sz < 0 ∨ dst_len < 0 ∨ wp < 0 ∨ wp > dst_len then -1
       else if dst_len - wp < sz then -12
       else sz) := by
  refine ⟨?_, ?_, ?_⟩
  · unfold flac_checked_flac_encode_silent_size_typed
    split <;> rename_i h
    · simp only [Bool.or_eq_true, decide_eq_true_eq] at h
      have hp : rate < 1 ∨ rate > 1048575 ∨ ch < 1 ∨ ch > 8 ∨ bps < 4 ∨ bps > 32 ∨ bs < 16 ∨ bs > 65535 := by
        rcases h with (((((((h | h) | h) | h) | h) | h) | h) | h) <;> simp only [h, true_or, or_true]
      simp only [hp, ↓reduceIte]
    · simp only [Bool.not_eq_true, Bool.or_eq_false_iff, decide_eq_false_iff_not] at h
      have hnp : ¬ (rate < 1 ∨ rate > 1048575 ∨ ch < 1 ∨ ch > 8 ∨ bps < 4 ∨ bps > 32 ∨ bs < 16 ∨ bs > 65535) := by
        omega
      simp only [hnp, ↓reduceIte]
  · intro hr0 hr1 hc0 hc1 hb0 hb1 hbs0 hbs1
    unfold flac_checked_flac_encode_silent_size_typed
    have hok : (((((((decide (rate < 1) || decide (rate > 1048575)) || decide (ch < 1)) ||
                    decide (ch > 8)) || decide (bps < 4)) || decide (bps > 32)) ||
                  decide (bs < 16)) || decide (bs > 65535)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hok, Bool.false_eq_true, ↓reduceDIte]
    have hmul : 12 ≤ ch * (8 + bps) := by
      have : 1 * 12 ≤ ch * (8 + bps) := Int.mul_le_mul hc0 (by omega) (by omega) (by omega)
      omega
    have hdiv : 2 ≤ Int.fdiv (ch * (8 + bps) + 7) 8 := by
      rw [Int.fdiv_eq_ediv]; omega
    omega
  · dsimp only
    unfold flac_checked_flac_encode_silent_check_typed; dsimp only
    split <;> rename_i h
    · simp only [Bool.or_eq_true, decide_eq_true_eq] at h
      have hp : flac_checked_flac_encode_silent_size_typed rate ch bps bs < 0 ∨
                dst_len < 0 ∨ wp < 0 ∨ wp > dst_len := by
        rcases h with (((h | h) | h) | h) <;> simp only [h, true_or, or_true]
      simp only [hp, ↓reduceIte]
    · simp only [Bool.not_eq_true, Bool.or_eq_false_iff, decide_eq_false_iff_not] at h
      have hnp : ¬ (flac_checked_flac_encode_silent_size_typed rate ch bps bs < 0 ∨
                    dst_len < 0 ∨ wp < 0 ∨ wp > dst_len) := by omega
      simp only [hnp, ↓reduceIte]
      split <;> rename_i h2 <;> simp only [h2, ↓reduceIte]

/-- Universal Theorem 19: `flac-encode-silent-into` leaves `dst` completely untouched on any
    `-1` or `-12` rejection from `flac-encode-silent-check`, and preserves `aU8VecLenTyped dst`
    unconditionally. -/
theorem flac_encode_silent_error_leaves_dst_untouched_universal
    (rate ch bps bs wp : Int) (dst : List Int) :
    (flac_checked_flac_encode_silent_check_typed rate ch bps bs (aU8VecLenTyped dst) wp < 0 →
      flac_checked_flac_encode_silent_into_typed rate ch bps bs dst wp = dst) ∧
    aU8VecLenTyped (flac_checked_flac_encode_silent_into_typed rate ch bps bs dst wp) =
      aU8VecLenTyped dst := by
  constructor
  · intro hneg
    unfold flac_checked_flac_encode_silent_into_typed
    simp only [hneg, ↓reduceDIte]
  · unfold flac_checked_flac_encode_silent_into_typed; dsimp only
    split
    · rfl
    · rw [put_be16_len, zero_u8_loop_len, put_u8_len, put_be16_len, put_u8_len,
          put_u8_len, put_u8_len, put_u8_len, put_u8_len, write_streaminfo_len]

/-! ## Section 3: Concrete End-to-End Witness Theorems (Theorems 20..23) -/

private theorem sparseBuf_exists (n : Nat) (f : Nat → Int) :
    ∃ l : List Int, l.length = n ∧ ∀ j : Nat, j < n → l[j]? = some (f j) := by
  refine ⟨List.ofFn (fun i : Fin n => f i.1), by simp, ?_⟩
  intro j hj
  simp [List.getElem?_ofFn, hj]

private noncomputable def sparseBuf (n : Nat) (f : Nat → Int) : List Int :=
  Classical.choose (sparseBuf_exists n f)

private theorem sparseBuf_len (n : Nat) (f : Nat → Int) :
    aU8VecLenTyped (sparseBuf n f) = (n : Int) := by
  unfold aU8VecLenTyped sparseBuf
  rw [(Classical.choose_spec (sparseBuf_exists n f)).1, Int.ofNat_eq_natCast]

private theorem sparseBuf_get (n : Nat) (f : Nat → Int) (j : Int)
    (hj0 : 0 ≤ j) (hj1 : j < (n : Int))
    (hf0 : 0 ≤ f j.toNat) (hf1 : f j.toNat < 256) :
    flac_checked_get_u8_typed (sparseBuf n f) j = f j.toNat := by
  unfold flac_checked_get_u8_typed sparseBuf aU8VecLenTyped aU8VecRefTyped aU8Wrap
  have hspec := Classical.choose_spec (sparseBuf_exists n f)
  rw [hspec.1]
  have hlt : j.toNat < n := by omega
  simp only [show ((decide (j ≥ 0)) && (decide (j < Int.ofNat n))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq, Int.ofNat_eq_natCast]; omega,
             ↓reduceDIte, show ¬ (j < 0) by omega, ↓reduceIte,
             hspec.2 j.toNat hlt, Option.getD_some]
  omega

private theorem sparseBuf_get_be16 (n : Nat) (f : Nat → Int) (p : Nat)
    (hp : p + 2 ≤ n)
    (hf0 : 0 ≤ f p ∧ f p < 256) (hf1 : 0 ≤ f (p + 1) ∧ f (p + 1) < 256) :
    flac_checked_get_be16_typed (sparseBuf n f) (p : Int) = f p * 256 + f (p + 1) := by
  unfold flac_checked_get_be16_typed
  have hp1 : (p : Int) + 1 = ((p + 1 : Nat) : Int) := by omega
  have hg0 := sparseBuf_get n f (p : Int) (by omega) (by omega)
    (by rw [Int.toNat_natCast]; exact hf0.1) (by rw [Int.toNat_natCast]; exact hf0.2)
  have hg1 := sparseBuf_get n f ((p + 1 : Nat) : Int) (by omega) (by omega)
    (by rw [Int.toNat_natCast]; exact hf1.1) (by rw [Int.toNat_natCast]; exact hf1.2)
  rw [Int.toNat_natCast] at hg0 hg1
  rw [hp1, hg0, hg1]

private theorem sparseBuf_get_be24 (n : Nat) (f : Nat → Int) (p : Nat)
    (hp : p + 3 ≤ n)
    (hf0 : 0 ≤ f p ∧ f p < 256) (hf1 : 0 ≤ f (p + 1) ∧ f (p + 1) < 256)
    (hf2 : 0 ≤ f (p + 2) ∧ f (p + 2) < 256) :
    flac_checked_get_be24_typed (sparseBuf n f) (p : Int) =
      f p * 65536 + f (p + 1) * 256 + f (p + 2) := by
  unfold flac_checked_get_be24_typed
  have hp1 : (p : Int) + 1 = ((p + 1 : Nat) : Int) := by omega
  have hp2 : (p : Int) + 2 = ((p + 2 : Nat) : Int) := by omega
  have hg0 := sparseBuf_get n f (p : Int) (by omega) (by omega)
    (by rw [Int.toNat_natCast]; exact hf0.1) (by rw [Int.toNat_natCast]; exact hf0.2)
  have hg1 := sparseBuf_get n f ((p + 1 : Nat) : Int) (by omega) (by omega)
    (by rw [Int.toNat_natCast]; exact hf1.1) (by rw [Int.toNat_natCast]; exact hf1.2)
  have hg2 := sparseBuf_get n f ((p + 2 : Nat) : Int) (by omega) (by omega)
    (by rw [Int.toNat_natCast]; exact hf2.1) (by rw [Int.toNat_natCast]; exact hf2.2)
  rw [Int.toNat_natCast] at hg0 hg1 hg2
  rw [hp1, hp2, hg0, hg1, hg2]

private theorem sparseBuf_get_be32 (n : Nat) (f : Nat → Int) (p : Nat)
    (hp : p + 4 ≤ n)
    (hf0 : 0 ≤ f p ∧ f p < 256) (hf1 : 0 ≤ f (p + 1) ∧ f (p + 1) < 256)
    (hf2 : 0 ≤ f (p + 2) ∧ f (p + 2) < 256) (hf3 : 0 ≤ f (p + 3) ∧ f (p + 3) < 256) :
    flac_checked_get_be32_typed (sparseBuf n f) (p : Int) =
      (f p * 16777216 + f (p + 1) * 65536) + (f (p + 2) * 256 + f (p + 3)) := by
  unfold flac_checked_get_be32_typed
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

private theorem sparseBuf_get_le32 (n : Nat) (f : Nat → Int) (p : Nat)
    (hp : p + 4 ≤ n)
    (hf0 : 0 ≤ f p ∧ f p < 256) (hf1 : 0 ≤ f (p + 1) ∧ f (p + 1) < 256)
    (hf2 : 0 ≤ f (p + 2) ∧ f (p + 2) < 256) (hf3 : 0 ≤ f (p + 3) ∧ f (p + 3) < 256) :
    flac_checked_get_le32_typed (sparseBuf n f) (p : Int) =
      (f p + f (p + 1) * 256) + (f (p + 2) * 65536 + f (p + 3) * 16777216) := by
  unfold flac_checked_get_le32_typed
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
    flac_checked_get_u8_typed (flac_checked_put_u8_typed xs i v) i = v := by
  unfold flac_checked_get_u8_typed flac_checked_put_u8_typed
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
    flac_checked_get_u8_typed (flac_checked_put_u8_typed xs i v) j = flac_checked_get_u8_typed xs j := by
  unfold flac_checked_put_u8_typed
  split
  · rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    unfold flac_checked_get_u8_typed
    rw [u8Len_set]
    split
    · rename_i hj
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hj
      unfold aU8VecRefTyped aU8VecSetTyped
      simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
                 List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]
    · rfl
  · rfl

private theorem get_u8_put_be16_disjoint (xs : List Int) (p j v : Int) (h : j < p ∨ p + 2 ≤ j) :
    flac_checked_get_u8_typed (flac_checked_put_be16_typed xs p v) j = flac_checked_get_u8_typed xs j := by
  unfold flac_checked_put_be16_typed
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_u8_put_be24_disjoint (xs : List Int) (p j v : Int) (h : j < p ∨ p + 3 ≤ j) :
    flac_checked_get_u8_typed (flac_checked_put_be24_typed xs p v) j = flac_checked_get_u8_typed xs j := by
  unfold flac_checked_put_be24_typed
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_be16_disjoint _ _ _ _ (by omega)]

private theorem get_u8_put_be32_disjoint (xs : List Int) (p j v : Int) (h : j < p ∨ p + 4 ≤ j) :
    flac_checked_get_u8_typed (flac_checked_put_be32_typed xs p v) j = flac_checked_get_u8_typed xs j := by
  unfold flac_checked_put_be32_typed
  rw [get_u8_put_be16_disjoint _ _ _ _ (by omega), get_u8_put_be16_disjoint _ _ _ _ (by omega)]

private theorem get_u8_zero_u8_loop_lt (dst : List Int) (p n rem j : Int) (hrem : rem ≥ 0) (hj : j < p) :
    flac_checked_get_u8_typed (flac_checked_zero_u8_loop_typed dst p n rem hrem) j =
      flac_checked_get_u8_typed dst j := by
  fun_induction flac_checked_zero_u8_loop_typed dst p n rem hrem
  · rfl
  · rfl
  · rename_i ih
    rw [ih (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem crc8_loop_step (buf : List Int) (i end_ c rem : Int) (hrem : rem ≥ 0)
    (h1 : ¬ (i ≥ end_)) (h2 : ¬ (rem ≤ 0)) :
    flac_checked_crc8_loop_typed buf i end_ c rem hrem =
    flac_checked_crc8_loop_typed buf (i + 1) end_
      (flac_checked_crc8_step_byte_typed c (flac_checked_get_u8_typed buf i)) (rem - 1) (by omega) := by
  fun_induction flac_checked_crc8_loop_typed buf i end_ c rem hrem
  · contradiction
  · contradiction
  · rfl

private theorem crc8_loop_congr (b1 b2 : List Int) (i end_ c rem : Int) (hrem : rem ≥ 0)
    (heq : ∀ k : Int, i ≤ k → k < end_ → flac_checked_get_u8_typed b1 k = flac_checked_get_u8_typed b2 k) :
    flac_checked_crc8_loop_typed b1 i end_ c rem hrem =
    flac_checked_crc8_loop_typed b2 i end_ c rem hrem := by
  induction hn : rem.toNat generalizing i c rem with
  | zero =>
    have hle : rem ≤ 0 := by omega
    rw [flac_checked_crc8_loop_typed.eq_def, flac_checked_crc8_loop_typed.eq_def]
    by_cases h1 : i ≥ end_
    · simp only [h1, ↓reduceDIte]
    · simp only [h1, hle, ↓reduceDIte]
  | succ k ih =>
    have hgt : ¬ (rem ≤ 0) := by omega
    by_cases h1 : i ≥ end_
    · rw [flac_checked_crc8_loop_typed.eq_def, flac_checked_crc8_loop_typed.eq_def]
      simp only [h1, ↓reduceDIte]
    · rw [crc8_loop_step b1 i end_ c rem hrem h1 hgt,
          crc8_loop_step b2 i end_ c rem hrem h1 hgt,
          heq i (by omega) (by omega)]
      exact ih (i + 1) _ (rem - 1) (by omega) (fun j hj0 hj1 => heq j (by omega) hj1) (by omega)

private noncomputable def witnessDst58 : List Int :=
  sparseBuf 58 (fun _ => 170)

/-- Witness Theorem 20: canonical `flac-encode-silent-into` (`44100 Hz`, `2 ch`, `16 bps`,
    `block_size = 4096` -> `58 B`) round-trips through `flac-validate-into` with
    `FLAG-REQUIRE-FRAME` (`flags = 1`) over a `0xAA`-dirtied `meta`, returning `rc = 50 > 0`,
    exact 10-slot metadata `[50, 44100, 2, 16, 4096, 4096, 4096, 1, 42, 257]`, and
    `flac-valid? = true`. -/
theorem witness_encode_silent_roundtrip :
    let enc := flac_checked_flac_encode_silent_into_typed 44100 2 16 4096 witnessDst58 0
    let res := flac_checked_flac_validate_into_typed enc 0 58 1 16 1048575 8 65535 1000000 16 1024 dirtyMeta
    flac_checked_flac_encode_silent_check_typed 44100 2 16 4096 58 0 = 58 ∧
    aU8VecLenTyped enc = 58 ∧
    flac_checked_flac_meta_rc_typed res = 50 ∧
    aI64VecRefTyped res 0 = 50 ∧
    aI64VecRefTyped res 1 = 44100 ∧
    aI64VecRefTyped res 2 = 2 ∧
    aI64VecRefTyped res 3 = 16 ∧
    aI64VecRefTyped res 4 = 4096 ∧
    aI64VecRefTyped res 5 = 4096 ∧
    aI64VecRefTyped res 6 = 4096 ∧
    aI64VecRefTyped res 7 = 1 ∧
    aI64VecRefTyped res 8 = 42 ∧
    aI64VecRefTyped res 9 = 257 ∧
    flac_checked_flac_valid_p_typed enc 0 58 1 16 1048575 8 65535 1000000 16 1024 = true := by
  dsimp only
  have hdst_len : aU8VecLenTyped witnessDst58 = 58 := sparseBuf_len 58 (fun _ => 170)
  have hchk : flac_checked_flac_encode_silent_check_typed 44100 2 16 4096 58 0 = 58 := by decide
  generalize henc_def : flac_checked_flac_encode_silent_into_typed 44100 2 16 4096 witnessDst58 0 = enc
  have henc_len : aU8VecLenTyped enc = 58 := by
    rw [← henc_def, (flac_encode_silent_error_leaves_dst_untouched_universal 44100 2 16 4096 0 witnessDst58).2, hdst_len]
  -- Unfold `enc` to expose the exact writes up to byte 49 (before subframes 50..55 and CRC-16 56..57)
  have henc_eq : enc =
      let d0 := flac_checked_write_streaminfo_typed witnessDst58 0 44100 2 16 4096 16
      let d1 := flac_checked_put_u8_typed (flac_checked_put_u8_typed (flac_checked_put_u8_typed (flac_checked_put_u8_typed d0 42 255) 43 248) 44 112) 45 16
      let d2 := flac_checked_put_be16_typed (flac_checked_put_u8_typed d1 46 0) 47 4095
      let c8 := flac_checked_crc8_loop_typed d2 42 49 0 7
      let d3 := flac_checked_zero_u8_loop_typed (flac_checked_put_u8_typed d2 49 c8) 50 6 6
      let c16 := flac_checked_crc16_loop_typed d3 42 56 0 14
      flac_checked_put_be16_typed d3 56 c16 := by
    rw [← henc_def]
    unfold flac_checked_flac_encode_silent_into_typed
    rw [hdst_len, hchk]
    simp only [show ¬ ((58 : Int) < 0) by omega, ↓reduceDIte]
    rfl
  let d0 := flac_checked_write_streaminfo_typed witnessDst58 0 44100 2 16 4096 16
  let d1 := flac_checked_put_u8_typed (flac_checked_put_u8_typed (flac_checked_put_u8_typed (flac_checked_put_u8_typed d0 42 255) 43 248) 44 112) 45 16
  let d2 := flac_checked_put_be16_typed (flac_checked_put_u8_typed d1 46 0) 47 4095
  let c8 := flac_checked_crc8_loop_typed d2 42 49 0 7
  have hd0_len : aU8VecLenTyped d0 = 58 := by rw [write_streaminfo_len, hdst_len]
  have hd1_len : aU8VecLenTyped d1 = 58 := by rw [put_u8_len, put_u8_len, put_u8_len, put_u8_len, hd0_len]
  have hd2_len : aU8VecLenTyped d2 = 58 := by rw [put_be16_len, put_u8_len, hd1_len]
  have hc8_rng : 0 ≤ c8 ∧ c8 ≤ 255 := crc8_loop_range d2 42 49 0 7 (by omega) (by omega) (by omega)
  have henc_lt49 : ∀ j : Int, j < 49 → flac_checked_get_u8_typed enc j = flac_checked_get_u8_typed d2 j := by
    intro j hj
    rw [henc_eq]; dsimp only
    rw [get_u8_put_be16_disjoint _ 56 j _ (by omega),
        get_u8_zero_u8_loop_lt _ 50 6 6 j (by omega) (by omega),
        get_u8_put_u8_ne _ 49 j _ (by omega)]
  have henc_49 : flac_checked_get_u8_typed enc 49 = c8 := by
    rw [henc_eq]; dsimp only
    rw [get_u8_put_be16_disjoint _ 56 49 _ (by omega),
        get_u8_zero_u8_loop_lt _ 50 6 6 49 (by omega) (by omega)]
    exact get_u8_put_u8_same d2 49 c8 (by omega) (by rw [hd2_len]; omega) hc8_rng.1 hc8_rng.2
  have henc_lt42 : ∀ j : Int, j < 42 → flac_checked_get_u8_typed enc j = flac_checked_get_u8_typed d0 j := by
    intro j hj
    rw [henc_lt49 j (by omega)]
    change flac_checked_get_u8_typed (flac_checked_put_be16_typed (flac_checked_put_u8_typed d1 46 0) 47 4095) j = _
    rw [get_u8_put_be16_disjoint _ 47 j _ (by omega), get_u8_put_u8_ne _ 46 j _ (by omega)]
    change flac_checked_get_u8_typed (flac_checked_put_u8_typed (flac_checked_put_u8_typed (flac_checked_put_u8_typed (flac_checked_put_u8_typed d0 42 255) 43 248) 44 112) 45 16) j = _
    rw [get_u8_put_u8_ne _ 45 j _ (by omega), get_u8_put_u8_ne _ 44 j _ (by omega),
        get_u8_put_u8_ne _ 43 j _ (by omega), get_u8_put_u8_ne _ 42 j _ (by omega)]
  -- Helper to read bytes written into `d0` (positions 0..25)
  have hd0_get : ∀ j : Int, j < 26 → flac_checked_get_u8_typed d0 j =
      flac_checked_get_u8_typed
        (flac_checked_put_be32_typed (flac_checked_put_be32_typed
          (flac_checked_put_be24_typed (flac_checked_put_be24_typed
            (flac_checked_put_be16_typed (flac_checked_put_be16_typed
              (flac_checked_put_be24_typed (flac_checked_put_u8_typed
                (flac_checked_put_u8_typed (flac_checked_put_u8_typed (flac_checked_put_u8_typed (flac_checked_put_u8_typed witnessDst58 0 102) 1 76) 2 97) 3 67)
                4 128) 5 34)
              8 4096) 10 4096) 12 16) 15 16) 18 180634352) 22 4096) j := by
    intro j hj
    change flac_checked_get_u8_typed (flac_checked_write_streaminfo_typed witnessDst58 0 44100 2 16 4096 16) j = _
    unfold flac_checked_write_streaminfo_typed; dsimp only
    exact get_u8_zero_u8_loop_lt _ 26 16 16 j (by omega) hj
  have hb0 : flac_checked_get_u8_typed enc 0 = 102 := by
    rw [henc_lt42 0 (by omega), hd0_get 0 (by omega)]
    repeat (first | rw [get_u8_put_be32_disjoint _ _ 0 _ (by omega)]
                  | rw [get_u8_put_be24_disjoint _ _ 0 _ (by omega)]
                  | rw [get_u8_put_be16_disjoint _ _ 0 _ (by omega)]
                  | rw [get_u8_put_u8_ne _ _ 0 _ (by omega)])
    exact get_u8_put_u8_same _ 0 102 (by omega) (by rw [hdst_len]; omega) (by omega) (by omega)
  have hb1 : flac_checked_get_u8_typed enc 1 = 76 := by
    rw [henc_lt42 1 (by omega), hd0_get 1 (by omega)]
    repeat (first | rw [get_u8_put_be32_disjoint _ _ 1 _ (by omega)]
                  | rw [get_u8_put_be24_disjoint _ _ 1 _ (by omega)]
                  | rw [get_u8_put_be16_disjoint _ _ 1 _ (by omega)]
                  | rw [get_u8_put_u8_ne _ _ 1 _ (by omega)])
    exact get_u8_put_u8_same _ 1 76 (by omega) (by rw [put_u8_len, hdst_len]; omega) (by omega) (by omega)
  have hb2 : flac_checked_get_u8_typed enc 2 = 97 := by
    rw [henc_lt42 2 (by omega), hd0_get 2 (by omega)]
    repeat (first | rw [get_u8_put_be32_disjoint _ _ 2 _ (by omega)]
                  | rw [get_u8_put_be24_disjoint _ _ 2 _ (by omega)]
                  | rw [get_u8_put_be16_disjoint _ _ 2 _ (by omega)]
                  | rw [get_u8_put_u8_ne _ _ 2 _ (by omega)])
    exact get_u8_put_u8_same _ 2 97 (by omega) (by rw [put_u8_len, put_u8_len, hdst_len]; omega) (by omega) (by omega)
  have hb3 : flac_checked_get_u8_typed enc 3 = 67 := by
    rw [henc_lt42 3 (by omega), hd0_get 3 (by omega)]
    repeat (first | rw [get_u8_put_be32_disjoint _ _ 3 _ (by omega)]
                  | rw [get_u8_put_be24_disjoint _ _ 3 _ (by omega)]
                  | rw [get_u8_put_be16_disjoint _ _ 3 _ (by omega)]
                  | rw [get_u8_put_u8_ne _ _ 3 _ (by omega)])
    exact get_u8_put_u8_same _ 3 67 (by omega) (by rw [put_u8_len, put_u8_len, put_u8_len, hdst_len]; omega) (by omega) (by omega)
  have hb4 : flac_checked_get_u8_typed enc 4 = 128 := by
    rw [henc_lt42 4 (by omega), hd0_get 4 (by omega)]
    repeat (first | rw [get_u8_put_be32_disjoint _ _ 4 _ (by omega)]
                  | rw [get_u8_put_be24_disjoint _ _ 4 _ (by omega)]
                  | rw [get_u8_put_be16_disjoint _ _ 4 _ (by omega)]
                  | rw [get_u8_put_u8_ne _ _ 4 _ (by omega)])
    exact get_u8_put_u8_same _ 4 128 (by omega) (by rw [put_u8_len, put_u8_len, put_u8_len, put_u8_len, hdst_len]; omega) (by omega) (by omega)
  -- Helper for reading back put_be16/24/32 values
  have hbyte255 : ∀ x : Int, 0 ≤ aFxAndInt x 255 ∧ aFxAndInt x 255 ≤ 255 := by
    intro x
    have h := aFxAndInt_lt_bound x 255 8 (by decide) (by decide)
    rw [show ((255 : Nat) : Int) = 255 from rfl] at h
    exact ⟨h.1, by omega⟩
  have hput16_read : ∀ (xs : List Int) (p v : Int), 0 ≤ p → p + 2 ≤ aU8VecLenTyped xs → 0 ≤ v → v < 65536 →
      aFxAndInt (aFxShrInt v 8) 255 * 256 + aFxAndInt v 255 = v →
      flac_checked_get_be16_typed (flac_checked_put_be16_typed xs p v) p = v := by
    intro xs p v hp0 hp1 hv0 hv1 hbyte
    unfold flac_checked_get_be16_typed flac_checked_put_be16_typed
    have hb_hi := hbyte255 (aFxShrInt v 8)
    have hb_lo := hbyte255 v
    rw [get_u8_put_u8_ne _ (p + 1) p _ (by omega),
        get_u8_put_u8_same _ p _ hp0 (by omega) hb_hi.1 hb_hi.2,
        get_u8_put_u8_same _ (p + 1) _ (by omega) (by rw [put_u8_len]; omega) hb_lo.1 hb_lo.2]
    exact hbyte
  have hput24_read : ∀ (xs : List Int) (p v : Int), 0 ≤ p → p + 3 ≤ aU8VecLenTyped xs → 0 ≤ v → v < 16777216 →
      aFxAndInt (aFxShrInt (aFxShrInt v 8) 8) 255 * 65536 + aFxAndInt (aFxShrInt v 8) 255 * 256 + aFxAndInt v 255 = v →
      flac_checked_get_be24_typed (flac_checked_put_be24_typed xs p v) p = v := by
    intro xs p v hp0 hp1 hv0 hv1 hbyte
    unfold flac_checked_get_be24_typed flac_checked_put_be24_typed flac_checked_put_be16_typed
    have hb2 := hbyte255 (aFxShrInt (aFxShrInt v 8) 8)
    have hb1 := hbyte255 (aFxShrInt v 8)
    have hb0 := hbyte255 v
    rw [get_u8_put_u8_ne _ (p + 2) p _ (by omega), get_u8_put_u8_ne _ (p + 1) p _ (by omega),
        get_u8_put_u8_same _ p _ hp0 (by omega) hb2.1 hb2.2,
        get_u8_put_u8_ne _ (p + 2) (p + 1) _ (by omega),
        get_u8_put_u8_same _ (p + 1) _ (by omega) (by rw [put_u8_len]; omega) hb1.1 hb1.2,
        get_u8_put_u8_same _ (p + 2) _ (by omega) (by rw [put_u8_len, put_u8_len]; omega) hb0.1 hb0.2]
    exact hbyte
  have hput32_read : ∀ (xs : List Int) (p v : Int), 0 ≤ p → p + 4 ≤ aU8VecLenTyped xs → 0 ≤ v → v < 4294967296 →
      (aFxAndInt (aFxShrInt (aFxShrInt v 16) 8) 255 * 16777216 + aFxAndInt (aFxShrInt v 16) 255 * 65536) +
      (aFxAndInt (aFxShrInt (aFxAndInt v 65535) 8) 255 * 256 + aFxAndInt (aFxAndInt v 65535) 255) = v →
      flac_checked_get_be32_typed (flac_checked_put_be32_typed xs p v) p = v := by
    intro xs p v hp0 hp1 hv0 hv1 hbyte
    unfold flac_checked_get_be32_typed flac_checked_put_be32_typed flac_checked_put_be16_typed
    have hb3 := hbyte255 (aFxShrInt (aFxShrInt v 16) 8)
    have hb2 := hbyte255 (aFxShrInt v 16)
    have hb1 := hbyte255 (aFxShrInt (aFxAndInt v 65535) 8)
    have hb0 := hbyte255 (aFxAndInt v 65535)
    rw [show p + 2 + 1 = p + 3 by omega]
    rw [get_u8_put_u8_ne _ (p + 3) p _ (by omega), get_u8_put_u8_ne _ (p + 2) p _ (by omega),
        get_u8_put_u8_ne _ (p + 1) p _ (by omega),
        get_u8_put_u8_same _ p _ hp0 (by omega) hb3.1 hb3.2,
        get_u8_put_u8_ne _ (p + 3) (p + 1) _ (by omega), get_u8_put_u8_ne _ (p + 2) (p + 1) _ (by omega),
        get_u8_put_u8_same _ (p + 1) _ (by omega) (by rw [put_u8_len]; omega) hb2.1 hb2.2,
        get_u8_put_u8_ne _ (p + 3) (p + 2) _ (by omega),
        get_u8_put_u8_same _ (p + 2) _ (by omega) (by rw [put_u8_len, put_u8_len]; omega) hb1.1 hb1.2,
        get_u8_put_u8_same _ (p + 3) _ (by omega) (by rw [put_u8_len, put_u8_len, put_u8_len]; omega) hb0.1 hb0.2]
    exact hbyte
  have hbe24_5 : flac_checked_get_be24_typed enc 5 = 34 := by
    unfold flac_checked_get_be24_typed
    rw [show (5 + 1 : Int) = 6 by omega, show (5 + 2 : Int) = 7 by omega,
        henc_lt42 5 (by omega), henc_lt42 6 (by omega), henc_lt42 7 (by omega),
        hd0_get 5 (by omega), hd0_get 6 (by omega), hd0_get 7 (by omega)]
    repeat (first | rw [get_u8_put_be32_disjoint _ _ 5 _ (by omega)] | rw [get_u8_put_be32_disjoint _ _ 6 _ (by omega)] | rw [get_u8_put_be32_disjoint _ _ 7 _ (by omega)]
                  | rw [get_u8_put_be24_disjoint _ 15 5 _ (by omega)] | rw [get_u8_put_be24_disjoint _ 15 6 _ (by omega)] | rw [get_u8_put_be24_disjoint _ 15 7 _ (by omega)]
                  | rw [get_u8_put_be24_disjoint _ 12 5 _ (by omega)] | rw [get_u8_put_be24_disjoint _ 12 6 _ (by omega)] | rw [get_u8_put_be24_disjoint _ 12 7 _ (by omega)]
                  | rw [get_u8_put_be16_disjoint _ _ 5 _ (by omega)] | rw [get_u8_put_be16_disjoint _ _ 6 _ (by omega)] | rw [get_u8_put_be16_disjoint _ _ 7 _ (by omega)])
    exact hput24_read _ 5 34 (by omega) (by rw [put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, hdst_len]; omega) (by omega) (by omega) (by decide)
  have hbe16_8 : flac_checked_get_be16_typed enc 8 = 4096 := by
    unfold flac_checked_get_be16_typed
    rw [show (8 + 1 : Int) = 9 by omega, henc_lt42 8 (by omega), henc_lt42 9 (by omega),
        hd0_get 8 (by omega), hd0_get 9 (by omega)]
    repeat (first | rw [get_u8_put_be32_disjoint _ _ 8 _ (by omega)] | rw [get_u8_put_be32_disjoint _ _ 9 _ (by omega)]
                  | rw [get_u8_put_be24_disjoint _ 15 8 _ (by omega)] | rw [get_u8_put_be24_disjoint _ 15 9 _ (by omega)]
                  | rw [get_u8_put_be24_disjoint _ 12 8 _ (by omega)] | rw [get_u8_put_be24_disjoint _ 12 9 _ (by omega)]
                  | rw [get_u8_put_be16_disjoint _ 10 8 _ (by omega)] | rw [get_u8_put_be16_disjoint _ 10 9 _ (by omega)])
    exact hput16_read _ 8 4096 (by omega) (by rw [put_be24_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, hdst_len]; omega) (by omega) (by omega) (by decide)
  have hbe16_10 : flac_checked_get_be16_typed enc 10 = 4096 := by
    unfold flac_checked_get_be16_typed
    rw [show (10 + 1 : Int) = 11 by omega, henc_lt42 10 (by omega), henc_lt42 11 (by omega),
        hd0_get 10 (by omega), hd0_get 11 (by omega)]
    repeat (first | rw [get_u8_put_be32_disjoint _ _ 10 _ (by omega)] | rw [get_u8_put_be32_disjoint _ _ 11 _ (by omega)]
                  | rw [get_u8_put_be24_disjoint _ 15 10 _ (by omega)] | rw [get_u8_put_be24_disjoint _ 15 11 _ (by omega)]
                  | rw [get_u8_put_be24_disjoint _ 12 10 _ (by omega)] | rw [get_u8_put_be24_disjoint _ 12 11 _ (by omega)])
    exact hput16_read _ 10 4096 (by omega) (by rw [put_be16_len, put_be24_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, hdst_len]; omega) (by omega) (by omega) (by decide)
  have hbe24_12 : flac_checked_get_be24_typed enc 12 = 16 := by
    unfold flac_checked_get_be24_typed
    rw [show (12 + 1 : Int) = 13 by omega, show (12 + 2 : Int) = 14 by omega,
        henc_lt42 12 (by omega), henc_lt42 13 (by omega), henc_lt42 14 (by omega),
        hd0_get 12 (by omega), hd0_get 13 (by omega), hd0_get 14 (by omega)]
    repeat (first | rw [get_u8_put_be32_disjoint _ _ 12 _ (by omega)] | rw [get_u8_put_be32_disjoint _ _ 13 _ (by omega)] | rw [get_u8_put_be32_disjoint _ _ 14 _ (by omega)]
                  | rw [get_u8_put_be24_disjoint _ 15 12 _ (by omega)] | rw [get_u8_put_be24_disjoint _ 15 13 _ (by omega)] | rw [get_u8_put_be24_disjoint _ 15 14 _ (by omega)])
    exact hput24_read _ 12 16 (by omega) (by rw [put_be16_len, put_be16_len, put_be24_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, hdst_len]; omega) (by omega) (by omega) (by decide)
  have hbe24_15 : flac_checked_get_be24_typed enc 15 = 16 := by
    unfold flac_checked_get_be24_typed
    rw [show (15 + 1 : Int) = 16 by omega, show (15 + 2 : Int) = 17 by omega,
        henc_lt42 15 (by omega), henc_lt42 16 (by omega), henc_lt42 17 (by omega),
        hd0_get 15 (by omega), hd0_get 16 (by omega), hd0_get 17 (by omega)]
    repeat (first | rw [get_u8_put_be32_disjoint _ _ 15 _ (by omega)] | rw [get_u8_put_be32_disjoint _ _ 16 _ (by omega)] | rw [get_u8_put_be32_disjoint _ _ 17 _ (by omega)])
    exact hput24_read _ 15 16 (by omega) (by rw [put_be24_len, put_be16_len, put_be16_len, put_be24_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, hdst_len]; omega) (by omega) (by omega) (by decide)
  have hbe32_18 : flac_checked_get_be32_typed enc 18 = 180634352 := by
    unfold flac_checked_get_be32_typed
    rw [show (18 + 1 : Int) = 19 by omega, show (18 + 2 : Int) = 20 by omega, show (18 + 3 : Int) = 21 by omega,
        henc_lt42 18 (by omega), henc_lt42 19 (by omega), henc_lt42 20 (by omega), henc_lt42 21 (by omega),
        hd0_get 18 (by omega), hd0_get 19 (by omega), hd0_get 20 (by omega), hd0_get 21 (by omega)]
    rw [get_u8_put_be32_disjoint _ 22 18 _ (by omega), get_u8_put_be32_disjoint _ 22 19 _ (by omega),
        get_u8_put_be32_disjoint _ 22 20 _ (by omega), get_u8_put_be32_disjoint _ 22 21 _ (by omega)]
    exact hput32_read _ 18 180634352 (by omega) (by rw [put_be24_len, put_be24_len, put_be16_len, put_be16_len, put_be24_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, hdst_len]; omega) (by omega) (by omega) (by decide)
  have hbe32_22 : flac_checked_get_be32_typed enc 22 = 4096 := by
    unfold flac_checked_get_be32_typed
    rw [show (22 + 1 : Int) = 23 by omega, show (22 + 2 : Int) = 24 by omega, show (22 + 3 : Int) = 25 by omega,
        henc_lt42 22 (by omega), henc_lt42 23 (by omega), henc_lt42 24 (by omega), henc_lt42 25 (by omega),
        hd0_get 22 (by omega), hd0_get 23 (by omega), hd0_get 24 (by omega), hd0_get 25 (by omega)]
    exact hput32_read _ 22 4096 (by omega) (by rw [put_be32_len, put_be24_len, put_be24_len, put_be16_len, put_be16_len, put_be24_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, put_u8_len, hdst_len]; omega) (by omega) (by omega) (by decide)
  have hf42 : flac_checked_get_u8_typed enc 42 = 255 := by
    rw [henc_lt49 42 (by omega)]
    change flac_checked_get_u8_typed (flac_checked_put_be16_typed (flac_checked_put_u8_typed d1 46 0) 47 4095) 42 = 255
    rw [get_u8_put_be16_disjoint _ 47 42 _ (by omega), get_u8_put_u8_ne _ 46 42 _ (by omega)]
    change flac_checked_get_u8_typed (flac_checked_put_u8_typed (flac_checked_put_u8_typed (flac_checked_put_u8_typed (flac_checked_put_u8_typed d0 42 255) 43 248) 44 112) 45 16) 42 = 255
    rw [get_u8_put_u8_ne _ 45 42 _ (by omega), get_u8_put_u8_ne _ 44 42 _ (by omega), get_u8_put_u8_ne _ 43 42 _ (by omega)]
    exact get_u8_put_u8_same d0 42 255 (by omega) (by rw [hd0_len]; omega) (by omega) (by omega)
  have hf43 : flac_checked_get_u8_typed enc 43 = 248 := by
    rw [henc_lt49 43 (by omega)]
    change flac_checked_get_u8_typed (flac_checked_put_be16_typed (flac_checked_put_u8_typed d1 46 0) 47 4095) 43 = 248
    rw [get_u8_put_be16_disjoint _ 47 43 _ (by omega), get_u8_put_u8_ne _ 46 43 _ (by omega)]
    change flac_checked_get_u8_typed (flac_checked_put_u8_typed (flac_checked_put_u8_typed (flac_checked_put_u8_typed (flac_checked_put_u8_typed d0 42 255) 43 248) 44 112) 45 16) 43 = 248
    rw [get_u8_put_u8_ne _ 45 43 _ (by omega), get_u8_put_u8_ne _ 44 43 _ (by omega)]
    exact get_u8_put_u8_same _ 43 248 (by omega) (by rw [put_u8_len, hd0_len]; omega) (by omega) (by omega)
  have hf44 : flac_checked_get_u8_typed enc 44 = 112 := by
    rw [henc_lt49 44 (by omega)]
    change flac_checked_get_u8_typed (flac_checked_put_be16_typed (flac_checked_put_u8_typed d1 46 0) 47 4095) 44 = 112
    rw [get_u8_put_be16_disjoint _ 47 44 _ (by omega), get_u8_put_u8_ne _ 46 44 _ (by omega)]
    change flac_checked_get_u8_typed (flac_checked_put_u8_typed (flac_checked_put_u8_typed (flac_checked_put_u8_typed (flac_checked_put_u8_typed d0 42 255) 43 248) 44 112) 45 16) 44 = 112
    rw [get_u8_put_u8_ne _ 45 44 _ (by omega)]
    exact get_u8_put_u8_same _ 44 112 (by omega) (by rw [put_u8_len, put_u8_len, hd0_len]; omega) (by omega) (by omega)
  have hf45 : flac_checked_get_u8_typed enc 45 = 16 := by
    rw [henc_lt49 45 (by omega)]
    change flac_checked_get_u8_typed (flac_checked_put_be16_typed (flac_checked_put_u8_typed d1 46 0) 47 4095) 45 = 16
    rw [get_u8_put_be16_disjoint _ 47 45 _ (by omega), get_u8_put_u8_ne _ 46 45 _ (by omega)]
    exact get_u8_put_u8_same _ 45 16 (by omega) (by rw [put_u8_len, put_u8_len, put_u8_len, hd0_len]; omega) (by omega) (by omega)
  have hf46 : flac_checked_get_u8_typed enc 46 = 0 := by
    rw [henc_lt49 46 (by omega)]
    change flac_checked_get_u8_typed (flac_checked_put_be16_typed (flac_checked_put_u8_typed d1 46 0) 47 4095) 46 = 0
    rw [get_u8_put_be16_disjoint _ 47 46 _ (by omega)]
    exact get_u8_put_u8_same d1 46 0 (by omega) (by rw [hd1_len]; omega) (by omega) (by omega)
  have hf47_16 : flac_checked_get_be16_typed enc 47 = 4095 := by
    unfold flac_checked_get_be16_typed
    rw [show (47 + 1 : Int) = 48 by omega, henc_lt49 47 (by omega), henc_lt49 48 (by omega)]
    exact hput16_read (flac_checked_put_u8_typed d1 46 0) 47 4095 (by omega)
      (by rw [put_u8_len, hd1_len]; omega) (by omega) (by omega) (by decide)
  have hcrc_match : flac_checked_crc8_loop_typed enc 42 49 0 7 = flac_checked_get_u8_typed enc 49 := by
    rw [henc_49]
    exact crc8_loop_congr enc d2 42 49 0 7 (by omega) (fun k _ hk1 => henc_lt49 k hk1)
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hsi : flac_checked_flac_parse_streaminfo_into_typed enc 0 58 1048575 8 65535 1000000 dirtyMeta =
      flac_checked_meta_write_typed dirtyMeta 42 44100 2 16 4096 4096 4096 1 42 1 := by
    have hmag : flac_checked_flac_has_magic_p_typed enc 0 58 = true := by
      unfold flac_checked_flac_has_magic_p_typed
      rw [henc_len, hb0, show (0 + 1 : Int) = 1 by omega, hb1,
          show (0 + 2 : Int) = 2 by omega, hb2, show (0 + 3 : Int) = 3 by omega, hb3]; decide
    unfold flac_checked_flac_parse_streaminfo_into_typed; dsimp only
    rw [dirtyMeta_len, henc_len, hmag, show (0 + 4 : Int) = 4 by omega, hb4,
        show (0 + 5 : Int) = 5 by omega, hbe24_5, show (0 + 8 : Int) = 8 by omega,
        hbe16_8, show (8 + 2 : Int) = 10 by omega, hbe16_10,
        show (8 + 4 : Int) = 12 by omega, hbe24_12, show (8 + 7 : Int) = 15 by omega, hbe24_15,
        show (8 + 10 : Int) = 18 by omega, hbe32_18, show (8 + 14 : Int) = 22 by omega, hbe32_22]
    simp only [show ¬ ((10 : Int) < 10) by omega,
               show flac_checked_check_bounds_typed 58 0 58 = true by decide,
               show flac_checked_streaminfo_caps_ok_p_typed 1048575 8 65535 1000000 = true by decide,
               show ¬ ((58 - 0 : Int) < 42) by omega,
               show aFxAndInt 128 127 = 0 by decide,
               show aFxShrInt 180634352 12 = 44100 by decide,
               show aFxAndInt (aFxShrInt 180634352 9) 7 + 1 = 2 by decide,
               show aFxAndInt (aFxShrInt 180634352 4) 31 + 1 = 16 by decide,
               show aFxAndInt 180634352 15 * 4294967296 + 4096 = 4096 by decide,
               Bool.not_true, Bool.false_eq_true, decide_true, decide_false, Bool.or_self,
               Bool.and_false, ↓reduceDIte]
    rfl
  have hfhdr : flac_checked_check_first_frame_hdr_typed enc 42 58 2 4096 = 50 := by
    have hthm := (flac_first_frame_hdr_sync_and_crc8_universal enc 42 58 2 4096).2.2
      (by omega) hf42 (by rw [show (42 + 1 : Int) = 43 by omega, hf43]; decide)
      (by rw [show (42 + 2 : Int) = 44 by omega, hf44]; decide)
      (by rw [show (42 + 2 : Int) = 44 by omega, hf44]; decide)
      (by rw [show (42 + 3 : Int) = 45 by omega, hf45]; decide)
      (by rw [show (42 + 3 : Int) = 45 by omega, hf45]; decide)
      (by rw [show (42 + 3 : Int) = 45 by omega, hf45]; decide)
      (by rw [show (42 + 3 : Int) = 45 by omega, hf45]; decide)
      (by rw [show (42 + 4 : Int) = 46 by omega, hf46])
    rw [hthm]
    have hfbs : flac_checked_frame_block_size_typed enc 7 47 = 4096 := by
      unfold flac_checked_frame_block_size_typed; rw [hf47_16]; simp
    simp only [show (42 + 2 : Int) = 44 by omega, hf44,
               show aFxShrInt 112 4 = 7 by decide, show aFxAndInt 112 15 = 0 by decide,
               show ¬ ((7 : Int) = 6) by omega, show ¬ ((0 : Int) = 12) by omega,
               show ¬ ((0 : Int) = 13) by omega, show ¬ ((0 : Int) = 14) by omega,
               show (42 + 5 : Int) = 47 by omega, show (47 + 2 + 0 : Int) = 49 by omega,
               show (49 - 42 : Int) = 7 by omega, show ¬ ((49 : Int) ≥ 58) by omega,
               hfbs, show ¬ ((4096 : Int) > 4096) by omega, hcrc_match,
               ne_eq, not_true_eq_false, false_and, or_self, ↓reduceIte]
    rfl
  have hres : flac_checked_flac_validate_into_typed enc 0 58 1 16 1048575 8 65535 1000000 16 1024 dirtyMeta =
      flac_checked_put_i64_typed (flac_checked_put_i64_typed
        (flac_checked_meta_write_typed dirtyMeta 42 44100 2 16 4096 4096 4096 1 42 1) 0 50) 9 257 := by
    unfold flac_checked_flac_validate_into_typed
    rw [dirtyMeta_len, henc_len, hsi, show (0 + 4 : Int) = 4 by omega, hb4]
    have hrc0 : flac_checked_flac_meta_rc_typed
        (flac_checked_meta_write_typed dirtyMeta 42 44100 2 16 4096 4096 4096 1 42 1) = 42 :=
      meta_write_rc dirtyMeta hge10 42 44100 2 16 4096 4096 4096 1 42 1
    have hget8 : flac_checked_get_i64_typed
        (flac_checked_meta_write_typed dirtyMeta 42 44100 2 16 4096 4096 4096 1 42 1) 8 = 42 := by
      unfold flac_checked_get_i64_typed
      rw [meta_write_len, dirtyMeta_len]
      simp only [show ((decide ((8 : Int) ≥ 0)) && (decide ((8 : Int) < 10))) = true by decide, ↓reduceDIte]
      rw [meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 8 (by omega) (by omega)]; rfl
    have hget2 : flac_checked_get_i64_typed
        (flac_checked_meta_write_typed dirtyMeta 42 44100 2 16 4096 4096 4096 1 42 1) 2 = 2 := by
      unfold flac_checked_get_i64_typed
      rw [meta_write_len, dirtyMeta_len]
      simp only [show ((decide ((2 : Int) ≥ 0)) && (decide ((2 : Int) < 10))) = true by decide, ↓reduceDIte]
      rw [meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 2 (by omega) (by omega)]; rfl
    have hget6 : flac_checked_get_i64_typed
        (flac_checked_meta_write_typed dirtyMeta 42 44100 2 16 4096 4096 4096 1 42 1) 6 = 4096 := by
      unfold flac_checked_get_i64_typed
      rw [meta_write_len, dirtyMeta_len]
      simp only [show ((decide ((6 : Int) ≥ 0)) && (decide ((6 : Int) < 10))) = true by decide, ↓reduceDIte]
      rw [meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 6 (by omega) (by omega)]; rfl
    have hget9 : flac_checked_get_i64_typed
        (flac_checked_meta_write_typed dirtyMeta 42 44100 2 16 4096 4096 4096 1 42 1) 9 = 1 := by
      unfold flac_checked_get_i64_typed
      rw [meta_write_len, dirtyMeta_len]
      simp only [show ((decide ((9 : Int) ≥ 0)) && (decide ((9 : Int) < 10))) = true by decide, ↓reduceDIte]
      rw [meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 9 (by omega) (by omega)]; rfl
    simp only [show ¬ ((10 : Int) < 10) by omega,
               show flac_checked_check_bounds_typed 58 0 58 = true by decide,
               show flac_checked_flac_flags_valid_p_typed 1 = true by decide,
               show flac_checked_streaminfo_caps_ok_p_typed 1048575 8 65535 1000000 = true by decide,
               show ¬ ((16 : Int) < 1) by omega, show ¬ ((16 : Int) < 0) by omega,
               show ¬ ((1024 : Int) < 0) by omega,
               hrc0, show ¬ ((42 : Int) < 0) by omega,
               show decide ((128 : Int) ≥ 128) = true by decide,
               hget8, hget2, hget6, hget9,
               show flac_checked_flag_set_p_typed 1 2 = false by decide,
               show flac_checked_flag_set_p_typed 1 1 = true by decide,
               show ¬ ((42 : Int) = 58) by omega,
               hfhdr, show ¬ ((50 : Int) < 0) by omega,
               show aFxOrInt 1 256 = 257 by decide,
               Bool.not_true, Bool.false_and, Bool.and_false, Bool.false_eq_true, decide_false, ↓reduceDIte]
  have hrc : flac_checked_flac_meta_rc_typed
      (flac_checked_flac_validate_into_typed enc 0 58 1 16 1048575 8 65535 1000000 16 1024 dirtyMeta) = 50 := by
    rw [hres]
    unfold flac_checked_flac_meta_rc_typed flac_checked_get_i64_typed
    rw [put_i64_len, put_i64_len, meta_write_len, dirtyMeta_len]
    simp only [show ¬ ((10 : Int) < 10) by omega,
               show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < 10))) = true by decide, ↓reduceDIte]
    rw [put_i64_ref_ne _ 9 0 _ (by omega) (by omega),
        put_i64_ref_same _ 0 50 (by omega) (by rw [meta_write_len, dirtyMeta_len]; omega)]
  have hvalid : flac_checked_flac_valid_p_typed enc 0 58 1 16 1048575 8 65535 1000000 16 1024 = true :=
    ((flac_valid_iff_rc_pos_universal enc dirtyMeta 0 58 1 16 1048575 8 65535 1000000 16 1024 hge10).2).mpr (by rw [hrc]; omega)
  refine ⟨hchk, henc_len, hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hvalid⟩
  · rw [hres, put_i64_ref_ne _ 9 0 _ (by omega) (by omega),
        put_i64_ref_same _ 0 50 (by omega) (by rw [meta_write_len, dirtyMeta_len]; omega)]
  · rw [hres, put_i64_ref_ne _ 9 1 _ (by omega) (by omega), put_i64_ref_ne _ 0 1 _ (by omega) (by omega),
        meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 1 (by omega) (by omega)]; rfl
  · rw [hres, put_i64_ref_ne _ 9 2 _ (by omega) (by omega), put_i64_ref_ne _ 0 2 _ (by omega) (by omega),
        meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 2 (by omega) (by omega)]; rfl
  · rw [hres, put_i64_ref_ne _ 9 3 _ (by omega) (by omega), put_i64_ref_ne _ 0 3 _ (by omega) (by omega),
        meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 3 (by omega) (by omega)]; rfl
  · rw [hres, put_i64_ref_ne _ 9 4 _ (by omega) (by omega), put_i64_ref_ne _ 0 4 _ (by omega) (by omega),
        meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 4 (by omega) (by omega)]; rfl
  · rw [hres, put_i64_ref_ne _ 9 5 _ (by omega) (by omega), put_i64_ref_ne _ 0 5 _ (by omega) (by omega),
        meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 5 (by omega) (by omega)]; rfl
  · rw [hres, put_i64_ref_ne _ 9 6 _ (by omega) (by omega), put_i64_ref_ne _ 0 6 _ (by omega) (by omega),
        meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 6 (by omega) (by omega)]; rfl
  · rw [hres, put_i64_ref_ne _ 9 7 _ (by omega) (by omega), put_i64_ref_ne _ 0 7 _ (by omega) (by omega),
        meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 7 (by omega) (by omega)]; rfl
  · rw [hres, put_i64_ref_ne _ 9 8 _ (by omega) (by omega), put_i64_ref_ne _ 0 8 _ (by omega) (by omega),
        meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 8 (by omega) (by omega)]; rfl
  · rw [hres, put_i64_ref_same _ 9 257 (by omega) (by rw [put_i64_len, meta_write_len, dirtyMeta_len]; omega)]

private def fullChainByte (i : Nat) : Int :=
  match i with
  | 0 => 102 | 1 => 76 | 2 => 97 | 3 => 67         -- "fLaC"
  | 4 => 0   | 5 => 0  | 6 => 0  | 7 => 34         -- STREAMINFO (not last, len 34)
  | 8 => 16  | 9 => 0  | 10 => 16 | 11 => 0        -- minb=4096, maxb=4096
  | 18 => 10 | 19 => 196 | 20 => 66 | 21 => 240    -- w: 44100 Hz, 2 ch, 16 bps
  | 24 => 16 | 25 => 0                             -- total_samples = 4096
  | 42 => 3  | 43 => 0 | 44 => 0 | 45 => 18        -- SEEKTABLE (not last, len 18)
  | 62 => 16 | 63 => 0                             -- seekpoint 0: frame_samples = 4096
  | 64 => 4  | 65 => 0 | 66 => 0 | 67 => 13        -- VORBIS_COMMENT (not last, len 13)
  | 72 => 1                                        -- comment_list_length = 1 (LE32)
  | 76 => 1                                        -- comment[0] length = 1 (LE32)
  | 80 => 65                                       -- comment[0] = "A"
  | 81 => 134 | 82 => 0 | 83 => 0 | 84 => 32       -- LAST PICTURE (128+6=134, len 32)
  | 88 => 3                                        -- picture_type = 3 (front cover)
  | 117 => 255 | 118 => 248 | 119 => 144 | 120 => 16 | 121 => 0 | 122 => 116 -- frame hdr + CRC-8
  | _ => 0

private noncomputable def witnessFullChainBuf : List Int :=
  sparseBuf 123 fullChainByte

/-- Witness Theorem 21: valid FLAC stream with `STREAMINFO` + `SEEKTABLE` + `VORBIS_COMMENT` +
    `PICTURE` + valid CRC-8 audio frame header (123 B) is accepted by `flac-validate-into`
    with `rc = 123 > 0`, `meta_block_count = 4`, `audio_offset = 117`, `flags_seen = 345`
    (`STREAMINFO|SEEKTABLE|VORBIS|PICTURE|FRAME`), and `flac-valid? = true`. -/
theorem witness_full_metadata_chain_and_frame_accepted :
    let res := flac_checked_flac_validate_into_typed witnessFullChainBuf 0 123 1 16 1048575 8 65535 1000000 16 1024 dirtyMeta
    flac_checked_flac_meta_rc_typed res = 123 ∧
    aI64VecRefTyped res 1 = 44100 ∧
    aI64VecRefTyped res 2 = 2 ∧
    aI64VecRefTyped res 3 = 16 ∧
    aI64VecRefTyped res 7 = 4 ∧
    aI64VecRefTyped res 8 = 117 ∧
    aI64VecRefTyped res 9 = 345 ∧
    flac_checked_flac_valid_p_typed witnessFullChainBuf 0 123 1 16 1048575 8 65535 1000000 16 1024 = true := by
  dsimp only
  have hlen : aU8VecLenTyped witnessFullChainBuf = 123 := sparseBuf_len 123 fullChainByte
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hg : ∀ p : Int, 0 ≤ p → p < 123 → 0 ≤ fullChainByte p.toNat ∧ fullChainByte p.toNat < 256 →
      flac_checked_get_u8_typed witnessFullChainBuf p = fullChainByte p.toNat := by
    intro p hp0 hp1 hfb
    exact sparseBuf_get 123 fullChainByte p hp0 hp1 hfb.1 hfb.2
  have hsi : flac_checked_flac_parse_streaminfo_into_typed witnessFullChainBuf 0 123 1048575 8 65535 1000000 dirtyMeta =
      flac_checked_meta_write_typed dirtyMeta 42 44100 2 16 4096 4096 4096 1 42 1 := by
    have hmag : flac_checked_flac_has_magic_p_typed witnessFullChainBuf 0 123 = true := by
      unfold flac_checked_flac_has_magic_p_typed
      rw [hlen, hg 0 (by omega) (by omega) (by decide), show (0 + 1 : Int) = 1 by omega, hg 1 (by omega) (by omega) (by decide),
          show (0 + 2 : Int) = 2 by omega, hg 2 (by omega) (by omega) (by decide),
          show (0 + 3 : Int) = 3 by omega, hg 3 (by omega) (by omega) (by decide)]; decide
    have h4 := hg 4 (by omega) (by omega) (by decide)
    have h5 : flac_checked_get_be24_typed witnessFullChainBuf 5 = 34 :=
      sparseBuf_get_be24 123 fullChainByte 5 (by omega) (by decide) (by decide) (by decide)
    have h8 : flac_checked_get_be16_typed witnessFullChainBuf 8 = 4096 :=
      sparseBuf_get_be16 123 fullChainByte 8 (by omega) (by decide) (by decide)
    have h10 : flac_checked_get_be16_typed witnessFullChainBuf 10 = 4096 :=
      sparseBuf_get_be16 123 fullChainByte 10 (by omega) (by decide) (by decide)
    have h12 : flac_checked_get_be24_typed witnessFullChainBuf 12 = 0 :=
      sparseBuf_get_be24 123 fullChainByte 12 (by omega) (by decide) (by decide) (by decide)
    have h15 : flac_checked_get_be24_typed witnessFullChainBuf 15 = 0 :=
      sparseBuf_get_be24 123 fullChainByte 15 (by omega) (by decide) (by decide) (by decide)
    have h18 : flac_checked_get_be32_typed witnessFullChainBuf 18 = 180634352 :=
      sparseBuf_get_be32 123 fullChainByte 18 (by omega) (by decide) (by decide) (by decide) (by decide)
    have h22 : flac_checked_get_be32_typed witnessFullChainBuf 22 = 4096 :=
      sparseBuf_get_be32 123 fullChainByte 22 (by omega) (by decide) (by decide) (by decide) (by decide)
    unfold flac_checked_flac_parse_streaminfo_into_typed; dsimp only
    rw [dirtyMeta_len, hlen, hmag, show (0 + 4 : Int) = 4 by omega, h4,
        show (0 + 5 : Int) = 5 by omega, h5, show (0 + 8 : Int) = 8 by omega,
        h8, show (8 + 2 : Int) = 10 by omega, h10, show (8 + 4 : Int) = 12 by omega, h12,
        show (8 + 7 : Int) = 15 by omega, h15, show (8 + 10 : Int) = 18 by omega, h18,
        show (8 + 14 : Int) = 22 by omega, h22]
    simp only [show ¬ ((10 : Int) < 10) by omega,
               show flac_checked_check_bounds_typed 123 0 123 = true by decide,
               show flac_checked_streaminfo_caps_ok_p_typed 1048575 8 65535 1000000 = true by decide,
               show ¬ ((123 - 0 : Int) < 42) by omega,
               show fullChainByte (4 : Int).toNat = 0 by decide, show aFxAndInt 0 127 = 0 by decide,
               show aFxShrInt 180634352 12 = 44100 by decide,
               show aFxAndInt (aFxShrInt 180634352 9) 7 + 1 = 2 by decide,
               show aFxAndInt (aFxShrInt 180634352 4) 31 + 1 = 16 by decide,
               show aFxAndInt 180634352 15 * 4294967296 + 4096 = 4096 by decide,
               Bool.not_true, Bool.false_eq_true, decide_true, decide_false, Bool.or_self,
               Bool.and_false, ↓reduceDIte]
    rfl
  let m0 := flac_checked_meta_write_typed dirtyMeta 42 44100 2 16 4096 4096 4096 1 42 1
  have hseek : flac_checked_check_meta_block_typed witnessFullChainBuf 3 46 18 1 1 16 1024 = 0 := by
    unfold flac_checked_check_meta_block_typed flac_checked_check_seektable_typed
    simp only [show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 1) by omega,
               show ¬ ((3 : Int) = 2) by omega, show flac_checked_flag_set_p_typed 1 8 = false by decide,
               show ¬ ((18 : Int) < 0) by omega,
               show Int.fmod 18 18 = 0 by decide, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    unfold flac_checked_check_seektable_loop_typed
    have hallff : flac_checked_all_ff_loop_typed witnessFullChainBuf 46 8 = false := by
      unfold flac_checked_all_ff_loop_typed; rw [hg 46 (by omega) (by omega) (by decide)]; decide
    have hfs : flac_checked_get_be16_typed witnessFullChainBuf 62 = 4096 :=
      sparseBuf_get_be16 123 fullChainByte 62 (by omega) (by decide) (by decide)
    simp only [show (46 + 18 : Int) = 64 by omega, show ¬ ((46 : Int) = 64) by omega,
               show ¬ ((18 : Int) ≤ 0) by omega, show ¬ ((64 - 46 : Int) < 18) by omega,
               hallff, Bool.not_false, show (46 + 16 : Int) = 62 by omega, hfs,
               show ¬ ((4096 : Int) = 0) by omega, show ¬ ((-1 : Int) ≥ 0) by omega,
               decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    unfold flac_checked_check_seektable_loop_typed; simp
  have hvorb : flac_checked_check_meta_block_typed witnessFullChainBuf 4 68 13 9 1 16 1024 = 0 := by
    unfold flac_checked_check_meta_block_typed flac_checked_check_vorbis_typed
    have hv0 : flac_checked_get_le32_typed witnessFullChainBuf 68 = 0 :=
      sparseBuf_get_le32 123 fullChainByte 68 (by omega) (by decide) (by decide) (by decide) (by decide)
    have hcnt : flac_checked_get_le32_typed witnessFullChainBuf 72 = 1 :=
      sparseBuf_get_le32 123 fullChainByte 72 (by omega) (by decide) (by decide) (by decide) (by decide)
    have hcl0 : flac_checked_get_le32_typed witnessFullChainBuf 76 = 1 :=
      sparseBuf_get_le32 123 fullChainByte 76 (by omega) (by decide) (by decide) (by decide) (by decide)
    simp only [show ¬ ((4 : Int) = 0) by omega, show ¬ ((4 : Int) = 1) by omega,
               show ¬ ((4 : Int) = 2) by omega, show ¬ ((4 : Int) = 3) by omega,
               show flac_checked_flag_set_p_typed 9 16 = false by decide,
               hv0, show (68 + 4 + 0 : Int) = 72 by omega, hcnt,
               show (72 + 4 : Int) = 76 by omega, show (68 + 13 : Int) = 81 by omega,
               show flac_checked_flag_set_p_typed 1 4 = false by decide,
               show Int.fdiv (81 - 76) 4 = 1 by decide,
               decide_false, Bool.or_self, Bool.false_eq_true, show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte]
    unfold flac_checked_check_vorbis_entries_typed
    rw [hcl0]
    simp only [show ¬ ((1 : Int) = 0) by omega, show ¬ ((1 : Int) ≤ 0) by omega,
               show ¬ ((81 - 76 : Int) < 4) by omega, show (76 + 4 : Int) = 80 by omega,
               show ¬ ((1 : Int) > 81 - 80) by omega, show (1 - 1 : Int) = 0 by omega, ↓reduceDIte]
    unfold flac_checked_check_vorbis_entries_typed; simp
  have hpic : flac_checked_check_meta_block_typed witnessFullChainBuf 6 85 32 25 1 16 1024 = 0 := by
    unfold flac_checked_check_meta_block_typed flac_checked_check_picture_typed
    have hpt : flac_checked_get_be32_typed witnessFullChainBuf 85 = 3 :=
      sparseBuf_get_be32 123 fullChainByte 85 (by omega) (by decide) (by decide) (by decide) (by decide)
    have hml : flac_checked_get_be32_typed witnessFullChainBuf 89 = 0 :=
      sparseBuf_get_be32 123 fullChainByte 89 (by omega) (by decide) (by decide) (by decide) (by decide)
    have hdl : flac_checked_get_be32_typed witnessFullChainBuf 93 = 0 :=
      sparseBuf_get_be32 123 fullChainByte 93 (by omega) (by decide) (by decide) (by decide) (by decide)
    have hdat : flac_checked_get_be32_typed witnessFullChainBuf 113 = 0 :=
      sparseBuf_get_be32 123 fullChainByte 113 (by omega) (by decide) (by decide) (by decide) (by decide)
    simp only [show ¬ ((6 : Int) = 0) by omega, show ¬ ((6 : Int) = 1) by omega,
               show ¬ ((6 : Int) = 2) by omega, show ¬ ((6 : Int) = 3) by omega,
               show ¬ ((6 : Int) = 4) by omega, show ¬ ((6 : Int) = 5) by omega,
               hpt, show (85 + 4 : Int) = 89 by omega, hml,
               show (85 + 8 + 0 : Int) = 93 by omega, hdl,
               show (93 + 4 + 0 : Int) = 97 by omega, show (97 + 16 : Int) = 113 by omega, hdat,
               show (85 + 32 : Int) = 117 by omega,
               show flac_checked_flag_set_p_typed 1 8 = false by decide,
               decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
    decide
  have hwalk : flac_checked_walk_meta_blocks_typed witnessFullChainBuf 42 123 1 16 16 1024 1 1 m0 31 (by omega) =
      flac_checked_put_i64_typed (flac_checked_put_i64_typed (flac_checked_put_i64_typed
        (flac_checked_put_i64_typed m0 0 117) 7 4) 8 117) 9 89 := by
    rw [flac_checked_walk_meta_blocks_typed.eq_def]
    have h42 := hg 42 (by omega) (by omega) (by decide)
    have h43 : flac_checked_get_be24_typed witnessFullChainBuf 43 = 18 :=
      sparseBuf_get_be24 123 fullChainByte 43 (by omega) (by decide) (by decide) (by decide)
    simp only [show ¬ ((31 : Int) ≤ 0) by omega, show ¬ ((123 - 42 : Int) < 4) by omega,
               show ¬ ((1 : Int) ≥ 16) by omega, h42, show fullChainByte (42 : Int).toNat = 3 by decide,
               show (42 + 1 : Int) = 43 by omega, h43, show (42 + 4 : Int) = 46 by omega,
               show aFxAndInt 3 127 = 3 by decide, show ¬ ((18 : Int) > 123 - 46) by omega,
               hseek, show ¬ ((0 : Int) < 0) by omega, show (46 + 18 : Int) = 64 by omega,
               show (1 + 1 : Int) = 2 by omega, show aFxOrInt 1 (flac_checked_block_seen_bit_typed 3) = 9 by decide,
               show decide ((3 : Int) ≥ 128) = false by decide, Bool.false_eq_true, ↓reduceDIte]
    rw [flac_checked_walk_meta_blocks_typed.eq_def]
    have h64 := hg 64 (by omega) (by omega) (by decide)
    have h65 : flac_checked_get_be24_typed witnessFullChainBuf 65 = 13 :=
      sparseBuf_get_be24 123 fullChainByte 65 (by omega) (by decide) (by decide) (by decide)
    simp only [show (31 - 1 : Int) = 30 by omega, show ¬ ((30 : Int) ≤ 0) by omega,
               show ¬ ((123 - 64 : Int) < 4) by omega, show ¬ ((2 : Int) ≥ 16) by omega,
               h64, show fullChainByte (64 : Int).toNat = 4 by decide, show (64 + 1 : Int) = 65 by omega, h65,
               show (64 + 4 : Int) = 68 by omega, show aFxAndInt 4 127 = 4 by decide,
               show ¬ ((13 : Int) > 123 - 68) by omega, hvorb, show ¬ ((0 : Int) < 0) by omega,
               show (68 + 13 : Int) = 81 by omega, show (2 + 1 : Int) = 3 by omega,
               show aFxOrInt 9 (flac_checked_block_seen_bit_typed 4) = 25 by decide,
               show decide ((4 : Int) ≥ 128) = false by decide, Bool.false_eq_true, ↓reduceDIte]
    rw [flac_checked_walk_meta_blocks_typed.eq_def]
    have h81 := hg 81 (by omega) (by omega) (by decide)
    have h82 : flac_checked_get_be24_typed witnessFullChainBuf 82 = 32 :=
      sparseBuf_get_be24 123 fullChainByte 82 (by omega) (by decide) (by decide) (by decide)
    simp only [show (30 - 1 : Int) = 29 by omega, show ¬ ((29 : Int) ≤ 0) by omega,
               show ¬ ((123 - 81 : Int) < 4) by omega, show ¬ ((3 : Int) ≥ 16) by omega,
               h81, show fullChainByte (81 : Int).toNat = 134 by decide, show (81 + 1 : Int) = 82 by omega, h82,
               show (81 + 4 : Int) = 85 by omega, show aFxAndInt 134 127 = 6 by decide,
               show ¬ ((32 : Int) > 123 - 85) by omega, hpic, show ¬ ((0 : Int) < 0) by omega,
               show (85 + 32 : Int) = 117 by omega, show (3 + 1 : Int) = 4 by omega,
               show aFxOrInt 25 (flac_checked_block_seen_bit_typed 6) = 89 by decide,
               show decide ((134 : Int) ≥ 128) = true by decide, ↓reduceDIte]
  have hcrc_frame : flac_checked_crc8_loop_typed witnessFullChainBuf 117 122 0 5 = 116 := by
    rw [flac_checked_crc8_loop_typed.eq_def]; simp only [show ¬ ((117 : Int) ≥ 122) by omega, show ¬ ((5 : Int) ≤ 0) by omega, hg 117 (by omega) (by omega) (by decide), show flac_checked_crc8_step_byte_typed 0 (fullChainByte (117 : Int).toNat) = 243 by decide, ↓reduceDIte]
    rw [flac_checked_crc8_loop_typed.eq_def]; simp only [show (117 + 1 : Int) = 118 by omega, show (5 - 1 : Int) = 4 by omega, show ¬ ((118 : Int) ≥ 122) by omega, show ¬ ((4 : Int) ≤ 0) by omega, hg 118 (by omega) (by omega) (by decide), show flac_checked_crc8_step_byte_typed 243 (fullChainByte (118 : Int).toNat) = 49 by decide, ↓reduceDIte]
    rw [flac_checked_crc8_loop_typed.eq_def]; simp only [show (118 + 1 : Int) = 119 by omega, show (4 - 1 : Int) = 3 by omega, show ¬ ((119 : Int) ≥ 122) by omega, show ¬ ((3 : Int) ≤ 0) by omega, hg 119 (by omega) (by omega) (by decide), show flac_checked_crc8_step_byte_typed 49 (fullChainByte (119 : Int).toNat) = 110 by decide, ↓reduceDIte]
    rw [flac_checked_crc8_loop_typed.eq_def]; simp only [show (119 + 1 : Int) = 120 by omega, show (3 - 1 : Int) = 2 by omega, show ¬ ((120 : Int) ≥ 122) by omega, show ¬ ((2 : Int) ≤ 0) by omega, hg 120 (by omega) (by omega) (by decide), show flac_checked_crc8_step_byte_typed 110 (fullChainByte (120 : Int).toNat) = 125 by decide, ↓reduceDIte]
    rw [flac_checked_crc8_loop_typed.eq_def]; simp only [show (120 + 1 : Int) = 121 by omega, show (2 - 1 : Int) = 1 by omega, show ¬ ((121 : Int) ≥ 122) by omega, show ¬ ((1 : Int) ≤ 0) by omega, hg 121 (by omega) (by omega) (by decide), show flac_checked_crc8_step_byte_typed 125 (fullChainByte (121 : Int).toNat) = 116 by decide, ↓reduceDIte]
    rw [flac_checked_crc8_loop_typed.eq_def]; simp only [show (121 + 1 : Int) = 122 by omega, show (1 - 1 : Int) = 0 by omega, show (122 : Int) ≥ 122 by omega, ↓reduceDIte]
  have hfhdr : flac_checked_check_first_frame_hdr_typed witnessFullChainBuf 117 123 2 4096 = 123 := by
    have hf117 : flac_checked_get_u8_typed witnessFullChainBuf 117 = 255 := by rw [hg 117 (by omega) (by omega) (by decide)]; decide
    have hf118 : flac_checked_get_u8_typed witnessFullChainBuf 118 = 248 := by rw [hg 118 (by omega) (by omega) (by decide)]; decide
    have hf119 : flac_checked_get_u8_typed witnessFullChainBuf 119 = 144 := by rw [hg 119 (by omega) (by omega) (by decide)]; decide
    have hf120 : flac_checked_get_u8_typed witnessFullChainBuf 120 = 16 := by rw [hg 120 (by omega) (by omega) (by decide)]; decide
    have hf121 : flac_checked_get_u8_typed witnessFullChainBuf 121 = 0 := by rw [hg 121 (by omega) (by omega) (by decide)]; decide
    have hf122 : flac_checked_get_u8_typed witnessFullChainBuf 122 = 116 := by rw [hg 122 (by omega) (by omega) (by decide)]; decide
    have hthm := (flac_first_frame_hdr_sync_and_crc8_universal witnessFullChainBuf 117 123 2 4096).2.2
      (by omega) hf117 (by rw [show (117 + 1 : Int) = 118 by omega, hf118]; decide)
      (by rw [show (117 + 2 : Int) = 119 by omega, hf119]; decide)
      (by rw [show (117 + 2 : Int) = 119 by omega, hf119]; decide)
      (by rw [show (117 + 3 : Int) = 120 by omega, hf120]; decide)
      (by rw [show (117 + 3 : Int) = 120 by omega, hf120]; decide)
      (by rw [show (117 + 3 : Int) = 120 by omega, hf120]; decide)
      (by rw [show (117 + 3 : Int) = 120 by omega, hf120]; decide)
      (by rw [show (117 + 4 : Int) = 121 by omega, hf121])
    rw [hthm]
    have hfbs : flac_checked_frame_block_size_typed witnessFullChainBuf 9 122 = 512 := by
      unfold flac_checked_frame_block_size_typed; simp
    simp only [show (117 + 2 : Int) = 119 by omega, hf119,
               show aFxShrInt 144 4 = 9 by decide, show aFxAndInt 144 15 = 0 by decide,
               show ¬ ((9 : Int) = 6) by omega, show ¬ ((9 : Int) = 7) by omega,
               show ¬ ((0 : Int) = 12) by omega, show ¬ ((0 : Int) = 13) by omega, show ¬ ((0 : Int) = 14) by omega,
               show (117 + 5 : Int) = 122 by omega, show (122 + 0 + 0 : Int) = 122 by omega,
               show (122 - 117 : Int) = 5 by omega, show ¬ ((122 : Int) ≥ 123) by omega,
               hfbs, show ¬ ((512 : Int) > 4096) by omega, hcrc_frame, hf122,
               ne_eq, not_true_eq_false, false_and, or_self, ↓reduceIte]
    rfl
  let m1 := flac_checked_put_i64_typed (flac_checked_put_i64_typed (flac_checked_put_i64_typed
        (flac_checked_put_i64_typed m0 0 117) 7 4) 8 117) 9 89
  have hm0_len : aI64VecLenTyped m0 = 10 := by rw [meta_write_len, dirtyMeta_len]
  have hm1_len : aI64VecLenTyped m1 = 10 := by rw [put_i64_len, put_i64_len, put_i64_len, put_i64_len, hm0_len]
  have hres : flac_checked_flac_validate_into_typed witnessFullChainBuf 0 123 1 16 1048575 8 65535 1000000 16 1024 dirtyMeta =
      flac_checked_put_i64_typed (flac_checked_put_i64_typed m1 0 123) 9 345 := by
    unfold flac_checked_flac_validate_into_typed
    rw [dirtyMeta_len, hlen, hsi, show (0 + 4 : Int) = 4 by omega, hg 4 (by omega) (by omega) (by decide)]
    have hrc0 : flac_checked_flac_meta_rc_typed m0 = 42 := meta_write_rc dirtyMeta hge10 42 44100 2 16 4096 4096 4096 1 42 1
    have hrc1 : flac_checked_flac_meta_rc_typed m1 = 117 := by
      unfold flac_checked_flac_meta_rc_typed flac_checked_get_i64_typed
      rw [hm1_len]
      simp only [show ¬ ((10 : Int) < 10) by omega, show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < 10))) = true by decide, ↓reduceDIte]
      rw [put_i64_ref_ne _ 9 0 _ (by omega) (by omega), put_i64_ref_ne _ 8 0 _ (by omega) (by omega),
          put_i64_ref_ne _ 7 0 _ (by omega) (by omega), put_i64_ref_same m0 0 117 (by omega) (by rw [hm0_len]; omega)]
    have hget8 : flac_checked_get_i64_typed m1 8 = 117 := by
      unfold flac_checked_get_i64_typed; rw [hm1_len]
      simp only [show ((decide ((8 : Int) ≥ 0)) && (decide ((8 : Int) < 10))) = true by decide, ↓reduceDIte]
      rw [put_i64_ref_ne _ 9 8 _ (by omega) (by omega),
          put_i64_ref_same _ 8 117 (by omega) (by rw [put_i64_len, put_i64_len, hm0_len]; omega)]
    have hget2 : flac_checked_get_i64_typed m1 2 = 2 := by
      unfold flac_checked_get_i64_typed; rw [hm1_len]
      simp only [show ((decide ((2 : Int) ≥ 0)) && (decide ((2 : Int) < 10))) = true by decide, ↓reduceDIte]
      rw [put_i64_ref_ne _ 9 2 _ (by omega) (by omega), put_i64_ref_ne _ 8 2 _ (by omega) (by omega),
          put_i64_ref_ne _ 7 2 _ (by omega) (by omega), put_i64_ref_ne _ 0 2 _ (by omega) (by omega),
          meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 2 (by omega) (by omega)]; rfl
    have hget6 : flac_checked_get_i64_typed m1 6 = 4096 := by
      unfold flac_checked_get_i64_typed; rw [hm1_len]
      simp only [show ((decide ((6 : Int) ≥ 0)) && (decide ((6 : Int) < 10))) = true by decide, ↓reduceDIte]
      rw [put_i64_ref_ne _ 9 6 _ (by omega) (by omega), put_i64_ref_ne _ 8 6 _ (by omega) (by omega),
          put_i64_ref_ne _ 7 6 _ (by omega) (by omega), put_i64_ref_ne _ 0 6 _ (by omega) (by omega),
          meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 6 (by omega) (by omega)]; rfl
    have hget9 : flac_checked_get_i64_typed m1 9 = 89 := by
      unfold flac_checked_get_i64_typed; rw [hm1_len]
      simp only [show ((decide ((9 : Int) ≥ 0)) && (decide ((9 : Int) < 10))) = true by decide, ↓reduceDIte]
      exact put_i64_ref_same _ 9 89 (by omega) (by rw [put_i64_len, put_i64_len, put_i64_len, hm0_len]; omega)
    simp +zetaDelta only [show ¬ ((10 : Int) < 10) by omega,
               show flac_checked_check_bounds_typed 123 0 123 = true by decide,
               show flac_checked_flac_flags_valid_p_typed 1 = true by decide,
               show flac_checked_streaminfo_caps_ok_p_typed 1048575 8 65535 1000000 = true by decide,
               show ¬ ((16 : Int) < 1) by omega, show ¬ ((16 : Int) < 0) by omega,
               show ¬ ((1024 : Int) < 0) by omega,
               hrc0, show ¬ ((42 : Int) < 0) by omega,
               show fullChainByte (4 : Int).toNat = 0 by decide, show decide ((0 : Int) ≥ 128) = false by decide,
               show ¬ ((123 : Int) ≤ 0) by omega, show Int.fdiv (123 - 0) 4 + 1 = 31 by decide,
               show (0 + 42 : Int) = 42 by omega,
               hwalk, hrc1, show ¬ ((117 : Int) < 0) by omega,
               hget8, hget2, hget6, hget9,
               show flac_checked_flag_set_p_typed 1 2 = false by decide,
               show flac_checked_flag_set_p_typed 1 1 = true by decide,
               show ¬ ((117 : Int) = 123) by omega,
               hfhdr, show ¬ ((123 : Int) < 0) by omega,
               show aFxOrInt 89 256 = 345 by decide,
               Bool.not_true, Bool.false_and, Bool.and_false, Bool.false_eq_true, decide_false, ↓reduceDIte]
  have hrc : flac_checked_flac_meta_rc_typed
      (flac_checked_flac_validate_into_typed witnessFullChainBuf 0 123 1 16 1048575 8 65535 1000000 16 1024 dirtyMeta) = 123 := by
    rw [hres]
    unfold flac_checked_flac_meta_rc_typed flac_checked_get_i64_typed
    rw [put_i64_len, put_i64_len, hm1_len]
    simp only [show ¬ ((10 : Int) < 10) by omega, show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < 10))) = true by decide, ↓reduceDIte]
    rw [put_i64_ref_ne _ 9 0 _ (by omega) (by omega), put_i64_ref_same m1 0 123 (by omega) (by rw [hm1_len]; omega)]
  have hvalid : flac_checked_flac_valid_p_typed witnessFullChainBuf 0 123 1 16 1048575 8 65535 1000000 16 1024 = true :=
    ((flac_valid_iff_rc_pos_universal witnessFullChainBuf dirtyMeta 0 123 1 16 1048575 8 65535 1000000 16 1024 hge10).2).mpr (by rw [hrc]; omega)
  refine ⟨hrc, ?_, ?_, ?_, ?_, ?_, ?_, hvalid⟩
  · rw [hres, put_i64_ref_ne _ 9 1 _ (by omega) (by omega), put_i64_ref_ne _ 0 1 _ (by omega) (by omega),
        put_i64_ref_ne _ 9 1 _ (by omega) (by omega), put_i64_ref_ne _ 8 1 _ (by omega) (by omega),
        put_i64_ref_ne _ 7 1 _ (by omega) (by omega), put_i64_ref_ne _ 0 1 _ (by omega) (by omega),
        meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 1 (by omega) (by omega)]; rfl
  · rw [hres, put_i64_ref_ne _ 9 2 _ (by omega) (by omega), put_i64_ref_ne _ 0 2 _ (by omega) (by omega),
        put_i64_ref_ne _ 9 2 _ (by omega) (by omega), put_i64_ref_ne _ 8 2 _ (by omega) (by omega),
        put_i64_ref_ne _ 7 2 _ (by omega) (by omega), put_i64_ref_ne _ 0 2 _ (by omega) (by omega),
        meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 2 (by omega) (by omega)]; rfl
  · rw [hres, put_i64_ref_ne _ 9 3 _ (by omega) (by omega), put_i64_ref_ne _ 0 3 _ (by omega) (by omega),
        put_i64_ref_ne _ 9 3 _ (by omega) (by omega), put_i64_ref_ne _ 8 3 _ (by omega) (by omega),
        put_i64_ref_ne _ 7 3 _ (by omega) (by omega), put_i64_ref_ne _ 0 3 _ (by omega) (by omega),
        meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 3 (by omega) (by omega)]; rfl
  · rw [hres, put_i64_ref_ne _ 9 7 _ (by omega) (by omega), put_i64_ref_ne _ 0 7 _ (by omega) (by omega),
        put_i64_ref_ne _ 9 7 _ (by omega) (by omega), put_i64_ref_ne _ 8 7 _ (by omega) (by omega),
        put_i64_ref_same _ 7 4 (by omega) (by rw [put_i64_len, hm0_len]; omega)]
  · rw [hres, put_i64_ref_ne _ 9 8 _ (by omega) (by omega), put_i64_ref_ne _ 0 8 _ (by omega) (by omega),
        put_i64_ref_ne _ 9 8 _ (by omega) (by omega),
        put_i64_ref_same _ 8 117 (by omega) (by rw [put_i64_len, put_i64_len, hm0_len]; omega)]
  · rw [hres, put_i64_ref_same _ 9 345 (by omega) (by rw [put_i64_len, hm1_len]; omega)]

private def metaOnlyByte (i : Nat) : Int :=
  match i with
  | 0 => 102 | 1 => 76 | 2 => 97 | 3 => 67         -- "fLaC"
  | 4 => 0   | 5 => 0  | 6 => 0  | 7 => 34         -- STREAMINFO (not last, len 34)
  | 8 => 16  | 9 => 0  | 10 => 16 | 11 => 0        -- minb=4096, maxb=4096
  | 18 => 11 | 19 => 184 | 20 => 0 | 21 => 240     -- w: 48000 Hz, 1 ch, 16 bps
  | 42 => 129 | 43 => 0 | 44 => 0 | 45 => 4        -- LAST PADDING (128+1=129, len 4)
  | _ => 0

private noncomputable def witnessMetaOnlyBuf : List Int :=
  sparseBuf 50 metaOnlyByte

/-- Witness Theorem 22: valid `FLAG-METADATA-ONLY` (`flags = 2`) stream (`STREAMINFO` +
    `PADDING`, 50 B) is accepted with `rc = 50 > 0`, `meta_block_count = 2`, `audio_offset = 50`,
    `flags_seen = 3`, and `flac-valid? = true`, while `FLAG-REQUIRE-FRAME` (`flags = 1`) rejects
    it with `-10`. -/
theorem witness_metadata_only_stream_accepted :
    let res := flac_checked_flac_validate_into_typed witnessMetaOnlyBuf 0 50 2 16 1048575 8 65535 1000000 16 1024 dirtyMeta
    let res_req := flac_checked_flac_validate_into_typed witnessMetaOnlyBuf 0 50 1 16 1048575 8 65535 1000000 16 1024 dirtyMeta
    flac_checked_flac_meta_rc_typed res = 50 ∧
    aI64VecRefTyped res 1 = 48000 ∧
    aI64VecRefTyped res 2 = 1 ∧
    aI64VecRefTyped res 3 = 16 ∧
    aI64VecRefTyped res 7 = 2 ∧
    aI64VecRefTyped res 8 = 50 ∧
    aI64VecRefTyped res 9 = 3 ∧
    flac_checked_flac_valid_p_typed witnessMetaOnlyBuf 0 50 2 16 1048575 8 65535 1000000 16 1024 = true ∧
    flac_checked_flac_meta_rc_typed res_req = -10 := by
  dsimp only
  have hlen : aU8VecLenTyped witnessMetaOnlyBuf = 50 := sparseBuf_len 50 metaOnlyByte
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hg : ∀ p : Int, 0 ≤ p → p < 50 → 0 ≤ metaOnlyByte p.toNat ∧ metaOnlyByte p.toNat < 256 →
      flac_checked_get_u8_typed witnessMetaOnlyBuf p = metaOnlyByte p.toNat := by
    intro p hp0 hp1 hfb
    exact sparseBuf_get 50 metaOnlyByte p hp0 hp1 hfb.1 hfb.2
  have hsi : flac_checked_flac_parse_streaminfo_into_typed witnessMetaOnlyBuf 0 50 1048575 8 65535 1000000 dirtyMeta =
      flac_checked_meta_write_typed dirtyMeta 42 48000 1 16 0 4096 4096 1 42 1 := by
    have hmag : flac_checked_flac_has_magic_p_typed witnessMetaOnlyBuf 0 50 = true := by
      unfold flac_checked_flac_has_magic_p_typed
      rw [hlen, hg 0 (by omega) (by omega) (by decide), show (0 + 1 : Int) = 1 by omega, hg 1 (by omega) (by omega) (by decide),
          show (0 + 2 : Int) = 2 by omega, hg 2 (by omega) (by omega) (by decide),
          show (0 + 3 : Int) = 3 by omega, hg 3 (by omega) (by omega) (by decide)]; decide
    have h4 := hg 4 (by omega) (by omega) (by decide)
    have h5 : flac_checked_get_be24_typed witnessMetaOnlyBuf 5 = 34 :=
      sparseBuf_get_be24 50 metaOnlyByte 5 (by omega) (by decide) (by decide) (by decide)
    have h8 : flac_checked_get_be16_typed witnessMetaOnlyBuf 8 = 4096 :=
      sparseBuf_get_be16 50 metaOnlyByte 8 (by omega) (by decide) (by decide)
    have h10 : flac_checked_get_be16_typed witnessMetaOnlyBuf 10 = 4096 :=
      sparseBuf_get_be16 50 metaOnlyByte 10 (by omega) (by decide) (by decide)
    have h12 : flac_checked_get_be24_typed witnessMetaOnlyBuf 12 = 0 :=
      sparseBuf_get_be24 50 metaOnlyByte 12 (by omega) (by decide) (by decide) (by decide)
    have h15 : flac_checked_get_be24_typed witnessMetaOnlyBuf 15 = 0 :=
      sparseBuf_get_be24 50 metaOnlyByte 15 (by omega) (by decide) (by decide) (by decide)
    have h18 : flac_checked_get_be32_typed witnessMetaOnlyBuf 18 = 196608240 :=
      sparseBuf_get_be32 50 metaOnlyByte 18 (by omega) (by decide) (by decide) (by decide) (by decide)
    have h22 : flac_checked_get_be32_typed witnessMetaOnlyBuf 22 = 0 :=
      sparseBuf_get_be32 50 metaOnlyByte 22 (by omega) (by decide) (by decide) (by decide) (by decide)
    unfold flac_checked_flac_parse_streaminfo_into_typed; dsimp only
    rw [dirtyMeta_len, hlen, hmag, show (0 + 4 : Int) = 4 by omega, h4,
        show (0 + 5 : Int) = 5 by omega, h5, show (0 + 8 : Int) = 8 by omega,
        h8, show (8 + 2 : Int) = 10 by omega, h10, show (8 + 4 : Int) = 12 by omega, h12,
        show (8 + 7 : Int) = 15 by omega, h15, show (8 + 10 : Int) = 18 by omega, h18,
        show (8 + 14 : Int) = 22 by omega, h22]
    simp only [show ¬ ((10 : Int) < 10) by omega,
               show flac_checked_check_bounds_typed 50 0 50 = true by decide,
               show flac_checked_streaminfo_caps_ok_p_typed 1048575 8 65535 1000000 = true by decide,
               show ¬ ((50 - 0 : Int) < 42) by omega,
               show metaOnlyByte (4 : Int).toNat = 0 by decide, show aFxAndInt 0 127 = 0 by decide,
               show aFxShrInt 196608240 12 = 48000 by decide,
               show aFxAndInt (aFxShrInt 196608240 9) 7 + 1 = 1 by decide,
               show aFxAndInt (aFxShrInt 196608240 4) 31 + 1 = 16 by decide,
               show aFxAndInt 196608240 15 * 4294967296 + 0 = 0 by decide,
               Bool.not_true, Bool.false_eq_true, decide_true, decide_false, Bool.or_self,
               Bool.and_false, ↓reduceDIte]
    rfl
  let m0 := flac_checked_meta_write_typed dirtyMeta 42 48000 1 16 0 4096 4096 1 42 1
  have hm0_len : aI64VecLenTyped m0 = 10 := by rw [meta_write_len, dirtyMeta_len]
  have hwalk : ∀ fl : Int, flac_checked_walk_meta_blocks_typed witnessMetaOnlyBuf 42 50 fl 16 16 1024 1 1 m0 13 (by omega) =
      flac_checked_put_i64_typed (flac_checked_put_i64_typed (flac_checked_put_i64_typed
        (flac_checked_put_i64_typed m0 0 50) 7 2) 8 50) 9 3 := by
    intro fl
    rw [flac_checked_walk_meta_blocks_typed.eq_def]
    have h42 := hg 42 (by omega) (by omega) (by decide)
    have h43 : flac_checked_get_be24_typed witnessMetaOnlyBuf 43 = 4 :=
      sparseBuf_get_be24 50 metaOnlyByte 43 (by omega) (by decide) (by decide) (by decide)
    have hpad : flac_checked_check_meta_block_typed witnessMetaOnlyBuf 1 46 4 1 fl 16 1024 = 0 := by
      unfold flac_checked_check_meta_block_typed
      simp only [show ¬ ((1 : Int) = 0) by omega, show ¬ ((4 : Int) < 0) by omega, ↓reduceDIte]
      have hz : flac_checked_all_zero_loop_typed witnessMetaOnlyBuf 46 4 = true := by
        rw [flac_checked_all_zero_loop_typed.eq_def]; simp only [show ¬ ((4 : Int) ≤ 0) by omega, hg 46 (by omega) (by omega) (by decide), show metaOnlyByte (46 : Int).toNat = 0 by decide, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        rw [flac_checked_all_zero_loop_typed.eq_def]; simp only [show (46 + 1 : Int) = 47 by omega, show (4 - 1 : Int) = 3 by omega, show ¬ ((3 : Int) ≤ 0) by omega, hg 47 (by omega) (by omega) (by decide), show metaOnlyByte (47 : Int).toNat = 0 by decide, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        rw [flac_checked_all_zero_loop_typed.eq_def]; simp only [show (47 + 1 : Int) = 48 by omega, show (3 - 1 : Int) = 2 by omega, show ¬ ((2 : Int) ≤ 0) by omega, hg 48 (by omega) (by omega) (by decide), show metaOnlyByte (48 : Int).toNat = 0 by decide, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        rw [flac_checked_all_zero_loop_typed.eq_def]; simp only [show (48 + 1 : Int) = 49 by omega, show (2 - 1 : Int) = 1 by omega, show ¬ ((1 : Int) ≤ 0) by omega, hg 49 (by omega) (by omega) (by decide), show metaOnlyByte (49 : Int).toNat = 0 by decide, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        rw [flac_checked_all_zero_loop_typed.eq_def]; simp
      simp [hz]
    simp only [show ¬ ((13 : Int) ≤ 0) by omega, show ¬ ((50 - 42 : Int) < 4) by omega,
               show ¬ ((1 : Int) ≥ 16) by omega, h42, show metaOnlyByte (42 : Int).toNat = 129 by decide,
               show (42 + 1 : Int) = 43 by omega, h43, show (42 + 4 : Int) = 46 by omega,
               show aFxAndInt 129 127 = 1 by decide, show ¬ ((4 : Int) > 50 - 46) by omega,
               hpad, show ¬ ((0 : Int) < 0) by omega, show (46 + 4 : Int) = 50 by omega,
               show (1 + 1 : Int) = 2 by omega, show aFxOrInt 1 (flac_checked_block_seen_bit_typed 1) = 3 by decide,
               show decide ((129 : Int) ≥ 128) = true by decide, ↓reduceDIte]
  let m1 := flac_checked_put_i64_typed (flac_checked_put_i64_typed (flac_checked_put_i64_typed
        (flac_checked_put_i64_typed m0 0 50) 7 2) 8 50) 9 3
  have hm1_len : aI64VecLenTyped m1 = 10 := by rw [put_i64_len, put_i64_len, put_i64_len, put_i64_len, hm0_len]
  have hrc0 : flac_checked_flac_meta_rc_typed m0 = 42 := meta_write_rc dirtyMeta hge10 42 48000 1 16 0 4096 4096 1 42 1
  have hrc1 : flac_checked_flac_meta_rc_typed m1 = 50 := by
    unfold flac_checked_flac_meta_rc_typed flac_checked_get_i64_typed; rw [hm1_len]
    simp only [show ¬ ((10 : Int) < 10) by omega, show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < 10))) = true by decide, ↓reduceDIte]
    rw [put_i64_ref_ne _ 9 0 _ (by omega) (by omega), put_i64_ref_ne _ 8 0 _ (by omega) (by omega),
        put_i64_ref_ne _ 7 0 _ (by omega) (by omega), put_i64_ref_same m0 0 50 (by omega) (by rw [hm0_len]; omega)]
  have hget8 : flac_checked_get_i64_typed m1 8 = 50 := by
    unfold flac_checked_get_i64_typed; rw [hm1_len]
    simp only [show ((decide ((8 : Int) ≥ 0)) && (decide ((8 : Int) < 10))) = true by decide, ↓reduceDIte]
    rw [put_i64_ref_ne _ 9 8 _ (by omega) (by omega),
        put_i64_ref_same _ 8 50 (by omega) (by rw [put_i64_len, put_i64_len, hm0_len]; omega)]
  have hres : flac_checked_flac_validate_into_typed witnessMetaOnlyBuf 0 50 2 16 1048575 8 65535 1000000 16 1024 dirtyMeta = m1 := by
    unfold flac_checked_flac_validate_into_typed
    rw [dirtyMeta_len, hlen, hsi, show (0 + 4 : Int) = 4 by omega, hg 4 (by omega) (by omega) (by decide)]
    simp +zetaDelta only [show ¬ ((10 : Int) < 10) by omega,
               show flac_checked_check_bounds_typed 50 0 50 = true by decide,
               show flac_checked_flac_flags_valid_p_typed 2 = true by decide,
               show flac_checked_streaminfo_caps_ok_p_typed 1048575 8 65535 1000000 = true by decide,
               show ¬ ((16 : Int) < 1) by omega, show ¬ ((16 : Int) < 0) by omega,
               show ¬ ((1024 : Int) < 0) by omega,
               hrc0, show ¬ ((42 : Int) < 0) by omega,
               show metaOnlyByte (4 : Int).toNat = 0 by decide, show decide ((0 : Int) ≥ 128) = false by decide,
               show ¬ ((50 : Int) ≤ 0) by omega, show Int.fdiv (50 - 0) 4 + 1 = 13 by decide,
               show (0 + 42 : Int) = 42 by omega,
               hwalk 2, hrc1, show ¬ ((50 : Int) < 0) by omega, hget8,
               show flac_checked_flag_set_p_typed 2 2 = true by decide,
               show flac_checked_flag_set_p_typed 2 1 = false by decide,
               show ¬ ((50 : Int) < 50) by omega,
               Bool.not_true, Bool.false_and, Bool.and_false, Bool.false_eq_true, decide_false, ↓reduceDIte]
  have hres_req : flac_checked_flac_validate_into_typed witnessMetaOnlyBuf 0 50 1 16 1048575 8 65535 1000000 16 1024 dirtyMeta =
      flac_checked_meta_fail_typed m1 (-10) := by
    unfold flac_checked_flac_validate_into_typed
    rw [dirtyMeta_len, hlen, hsi, show (0 + 4 : Int) = 4 by omega, hg 4 (by omega) (by omega) (by decide)]
    simp +zetaDelta only [show ¬ ((10 : Int) < 10) by omega,
               show flac_checked_check_bounds_typed 50 0 50 = true by decide,
               show flac_checked_flac_flags_valid_p_typed 1 = true by decide,
               show flac_checked_streaminfo_caps_ok_p_typed 1048575 8 65535 1000000 = true by decide,
               show ¬ ((16 : Int) < 1) by omega, show ¬ ((16 : Int) < 0) by omega,
               show ¬ ((1024 : Int) < 0) by omega,
               hrc0, show ¬ ((42 : Int) < 0) by omega,
               show metaOnlyByte (4 : Int).toNat = 0 by decide, show decide ((0 : Int) ≥ 128) = false by decide,
               show ¬ ((50 : Int) ≤ 0) by omega, show Int.fdiv (50 - 0) 4 + 1 = 13 by decide,
               show (0 + 42 : Int) = 42 by omega,
               hwalk 1, hrc1, show ¬ ((50 : Int) < 0) by omega, hget8,
               show flac_checked_flag_set_p_typed 1 2 = false by decide,
               show flac_checked_flag_set_p_typed 1 1 = true by decide,
               Bool.not_true, Bool.false_and, Bool.and_true, Bool.false_eq_true, decide_true, ↓reduceDIte]
  have hvalid : flac_checked_flac_valid_p_typed witnessMetaOnlyBuf 0 50 2 16 1048575 8 65535 1000000 16 1024 = true :=
    ((flac_valid_iff_rc_pos_universal witnessMetaOnlyBuf dirtyMeta 0 50 2 16 1048575 8 65535 1000000 16 1024 hge10).2).mpr
      (by rw [hres, hrc1]; omega)
  refine ⟨by rw [hres, hrc1], ?_, ?_, ?_, ?_, ?_, ?_, hvalid, ?_⟩
  · rw [hres, put_i64_ref_ne _ 9 1 _ (by omega) (by omega), put_i64_ref_ne _ 8 1 _ (by omega) (by omega),
        put_i64_ref_ne _ 7 1 _ (by omega) (by omega), put_i64_ref_ne _ 0 1 _ (by omega) (by omega),
        meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 1 (by omega) (by omega)]; rfl
  · rw [hres, put_i64_ref_ne _ 9 2 _ (by omega) (by omega), put_i64_ref_ne _ 8 2 _ (by omega) (by omega),
        put_i64_ref_ne _ 7 2 _ (by omega) (by omega), put_i64_ref_ne _ 0 2 _ (by omega) (by omega),
        meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 2 (by omega) (by omega)]; rfl
  · rw [hres, put_i64_ref_ne _ 9 3 _ (by omega) (by omega), put_i64_ref_ne _ 8 3 _ (by omega) (by omega),
        put_i64_ref_ne _ 7 3 _ (by omega) (by omega), put_i64_ref_ne _ 0 3 _ (by omega) (by omega),
        meta_write_ref dirtyMeta hge10 _ _ _ _ _ _ _ _ _ _ 3 (by omega) (by omega)]; rfl
  · rw [hres, put_i64_ref_ne _ 9 7 _ (by omega) (by omega), put_i64_ref_ne _ 8 7 _ (by omega) (by omega),
        put_i64_ref_same _ 7 2 (by omega) (by rw [put_i64_len, hm0_len]; omega)]
  · rw [hres, put_i64_ref_ne _ 9 8 _ (by omega) (by omega),
        put_i64_ref_same _ 8 50 (by omega) (by rw [put_i64_len, put_i64_len, hm0_len]; omega)]
  · rw [hres, put_i64_ref_same _ 9 3 (by omega) (by rw [put_i64_len, put_i64_len, put_i64_len, hm0_len]; omega)]
  · rw [hres_req]; exact meta_fail_rc m1 (-10) (by rw [hm1_len]; omega)

private noncomputable def witnessCheckVec123456789 : List Int :=
  sparseBuf 9 (fun i => 49 + (i : Int))

/-- Witness Theorem 23: exact RFC 9639 CRC-8 (`poly 0x07`, init `0`) and CRC-16 (`poly 0x8005`,
    init `0`) check vector match on ASCII `"123456789"` (`0xF4 = 244` and `0xFEE8 = 65256`). -/
theorem witness_rfc9639_crc8_crc16_check_vectors :
    flac_checked_flac_crc8_typed witnessCheckVec123456789 0 9 = 244 ∧
    flac_checked_flac_crc16_typed witnessCheckVec123456789 0 9 = 65256 := by
  have hlen : aU8VecLenTyped witnessCheckVec123456789 = 9 := sparseBuf_len 9 (fun i => 49 + (i : Int))
  have hg : ∀ p : Int, 0 ≤ p → p < 9 → flac_checked_get_u8_typed witnessCheckVec123456789 p = 49 + p := by
    intro p hp0 hp1
    have h := sparseBuf_get 9 (fun i => 49 + (i : Int)) p hp0 hp1 (by omega) (by omega)
    unfold witnessCheckVec123456789; rw [h]; omega
  have hsp : flac_checked_check_span_typed 9 0 9 = true := by decide
  constructor
  · unfold flac_checked_flac_crc8_typed
    rw [hlen, hsp]
    simp only [show ¬ ((9 : Int) < 0) by omega, Bool.not_true, Bool.false_eq_true, show (0 + 9 : Int) = 9 by omega, ↓reduceDIte]
    rw [flac_checked_crc8_loop_typed.eq_def]; simp only [show ¬ ((0 : Int) ≥ 9) by omega, show ¬ ((9 : Int) ≤ 0) by omega, hg 0 (by omega) (by omega), show flac_checked_crc8_step_byte_typed 0 (49 + 0) = 151 by decide, ↓reduceDIte]
    rw [flac_checked_crc8_loop_typed.eq_def]; simp only [show (0 + 1 : Int) = 1 by omega, show (9 - 1 : Int) = 8 by omega, show ¬ ((1 : Int) ≥ 9) by omega, show ¬ ((8 : Int) ≤ 0) by omega, hg 1 (by omega) (by omega), show flac_checked_crc8_step_byte_typed 151 (49 + 1) = 114 by decide, ↓reduceDIte]
    rw [flac_checked_crc8_loop_typed.eq_def]; simp only [show (1 + 1 : Int) = 2 by omega, show (8 - 1 : Int) = 7 by omega, show ¬ ((2 : Int) ≥ 9) by omega, show ¬ ((7 : Int) ≤ 0) by omega, hg 2 (by omega) (by omega), show flac_checked_crc8_step_byte_typed 114 (49 + 2) = 192 by decide, ↓reduceDIte]
    rw [flac_checked_crc8_loop_typed.eq_def]; simp only [show (2 + 1 : Int) = 3 by omega, show (7 - 1 : Int) = 6 by omega, show ¬ ((3 : Int) ≥ 9) by omega, show ¬ ((6 : Int) ≤ 0) by omega, hg 3 (by omega) (by omega), show flac_checked_crc8_step_byte_typed 192 (49 + 3) = 194 by decide, ↓reduceDIte]
    rw [flac_checked_crc8_loop_typed.eq_def]; simp only [show (3 + 1 : Int) = 4 by omega, show (6 - 1 : Int) = 5 by omega, show ¬ ((4 : Int) ≥ 9) by omega, show ¬ ((5 : Int) ≤ 0) by omega, hg 4 (by omega) (by omega), show flac_checked_crc8_step_byte_typed 194 (49 + 4) = 203 by decide, ↓reduceDIte]
    rw [flac_checked_crc8_loop_typed.eq_def]; simp only [show (4 + 1 : Int) = 5 by omega, show (5 - 1 : Int) = 4 by omega, show ¬ ((5 : Int) ≥ 9) by omega, show ¬ ((4 : Int) ≤ 0) by omega, hg 5 (by omega) (by omega), show flac_checked_crc8_step_byte_typed 203 (49 + 5) = 253 by decide, ↓reduceDIte]
    rw [flac_checked_crc8_loop_typed.eq_def]; simp only [show (5 + 1 : Int) = 6 by omega, show (4 - 1 : Int) = 3 by omega, show ¬ ((6 : Int) ≥ 9) by omega, show ¬ ((3 : Int) ≤ 0) by omega, hg 6 (by omega) (by omega), show flac_checked_crc8_step_byte_typed 253 (49 + 6) = 120 by decide, ↓reduceDIte]
    rw [flac_checked_crc8_loop_typed.eq_def]; simp only [show (6 + 1 : Int) = 7 by omega, show (3 - 1 : Int) = 2 by omega, show ¬ ((7 : Int) ≥ 9) by omega, show ¬ ((2 : Int) ≤ 0) by omega, hg 7 (by omega) (by omega), show flac_checked_crc8_step_byte_typed 120 (49 + 7) = 199 by decide, ↓reduceDIte]
    rw [flac_checked_crc8_loop_typed.eq_def]; simp only [show (7 + 1 : Int) = 8 by omega, show (2 - 1 : Int) = 1 by omega, show ¬ ((8 : Int) ≥ 9) by omega, show ¬ ((1 : Int) ≤ 0) by omega, hg 8 (by omega) (by omega), show flac_checked_crc8_step_byte_typed 199 (49 + 8) = 244 by decide, ↓reduceDIte]
    rw [flac_checked_crc8_loop_typed.eq_def]; simp only [show (8 + 1 : Int) = 9 by omega, show (1 - 1 : Int) = 0 by omega, show (9 : Int) ≥ 9 by omega, ↓reduceDIte]
  · unfold flac_checked_flac_crc16_typed
    rw [hlen, hsp]
    simp only [show ¬ ((9 : Int) < 0) by omega, Bool.not_true, Bool.false_eq_true, show (0 + 9 : Int) = 9 by omega, ↓reduceDIte]
    rw [flac_checked_crc16_loop_typed.eq_def]; simp only [show ¬ ((0 : Int) ≥ 9) by omega, show ¬ ((9 : Int) ≤ 0) by omega, hg 0 (by omega) (by omega), show flac_checked_crc16_step_byte_typed 0 (49 + 0) = 32933 by decide, ↓reduceDIte]
    rw [flac_checked_crc16_loop_typed.eq_def]; simp only [show (0 + 1 : Int) = 1 by omega, show (9 - 1 : Int) = 8 by omega, show ¬ ((1 : Int) ≥ 9) by omega, show ¬ ((8 : Int) ≤ 0) by omega, hg 1 (by omega) (by omega), show flac_checked_crc16_step_byte_typed 32933 (49 + 1) = 42668 by decide, ↓reduceDIte]
    rw [flac_checked_crc16_loop_typed.eq_def]; simp only [show (1 + 1 : Int) = 2 by omega, show (8 - 1 : Int) = 7 by omega, show ¬ ((2 : Int) ≥ 9) by omega, show ¬ ((7 : Int) ≤ 0) by omega, hg 2 (by omega) (by omega), show flac_checked_crc16_step_byte_typed 42668 (49 + 2) = 44926 by decide, ↓reduceDIte]
    rw [flac_checked_crc16_loop_typed.eq_def]; simp only [show (2 + 1 : Int) = 3 by omega, show (7 - 1 : Int) = 6 by omega, show ¬ ((3 : Int) ≥ 9) by omega, show ¬ ((6 : Int) ≤ 0) by omega, hg 3 (by omega) (by omega), show flac_checked_crc16_step_byte_typed 44926 (49 + 3) = 64857 by decide, ↓reduceDIte]
    rw [flac_checked_crc16_loop_typed.eq_def]; simp only [show (3 + 1 : Int) = 4 by omega, show (6 - 1 : Int) = 5 by omega, show ¬ ((4 : Int) ≥ 9) by omega, show ¬ ((5 : Int) ≤ 0) by omega, hg 4 (by omega) (by omega), show flac_checked_crc16_step_byte_typed 64857 (49 + 4) = 56243 by decide, ↓reduceDIte]
    rw [flac_checked_crc16_loop_typed.eq_def]; simp only [show (4 + 1 : Int) = 5 by omega, show (5 - 1 : Int) = 4 by omega, show ¬ ((5 : Int) ≥ 9) by omega, show ¬ ((4 : Int) ≤ 0) by omega, hg 5 (by omega) (by omega), show flac_checked_crc16_step_byte_typed 56243 (49 + 5) = 45422 by decide, ↓reduceDIte]
    rw [flac_checked_crc16_loop_typed.eq_def]; simp only [show (5 + 1 : Int) = 6 by omega, show (4 - 1 : Int) = 3 by omega, show ¬ ((6 : Int) ≥ 9) by omega, show ¬ ((3 : Int) ≤ 0) by omega, hg 6 (by omega) (by omega), show flac_checked_crc16_step_byte_typed 45422 (49 + 6) = 60695 by decide, ↓reduceDIte]
    rw [flac_checked_crc16_loop_typed.eq_def]; simp only [show (6 + 1 : Int) = 7 by omega, show (3 - 1 : Int) = 2 by omega, show ¬ ((7 : Int) ≥ 9) by omega, show ¬ ((2 : Int) ≤ 0) by omega, hg 7 (by omega) (by omega), show flac_checked_crc16_step_byte_typed 60695 (49 + 7) = 38397 by decide, ↓reduceDIte]
    rw [flac_checked_crc16_loop_typed.eq_def]; simp only [show (7 + 1 : Int) = 8 by omega, show (2 - 1 : Int) = 1 by omega, show ¬ ((8 : Int) ≥ 9) by omega, show ¬ ((1 : Int) ≤ 0) by omega, hg 8 (by omega) (by omega), show flac_checked_crc16_step_byte_typed 38397 (49 + 8) = 65256 by decide, ↓reduceDIte]
    rw [flac_checked_crc16_loop_typed.eq_def]; simp only [show (8 + 1 : Int) = 9 by omega, show (1 - 1 : Int) = 0 by omega, show (9 : Int) ≥ 9 by omega, ↓reduceDIte]

end FlacCheckedProof

#print axioms FlacCheckedProof.flac_flags_and_bounds_exact_universal
#print axioms FlacCheckedProof.flac_meta_undersized_and_reuse_hygiene_universal
#print axioms FlacCheckedProof.flac_magic_and_truncation_universal
#print axioms FlacCheckedProof.flac_streaminfo_mandatory_and_duplicate_universal
#print axioms FlacCheckedProof.flac_streaminfo_bounds_universal
#print axioms FlacCheckedProof.flac_meta_block_framing_and_dos_universal
#print axioms FlacCheckedProof.flac_seektable_validation_universal
#print axioms FlacCheckedProof.flac_vorbis_comment_validation_universal
#print axioms FlacCheckedProof.flac_picture_validation_universal
#print axioms FlacCheckedProof.flac_cuesheet_application_and_metadata_only_universal
#print axioms FlacCheckedProof.flac_utf8_coded_num_validation_universal
#print axioms FlacCheckedProof.flac_first_frame_hdr_sync_and_crc8_universal
#print axioms FlacCheckedProof.flac_crc8_step_and_range_universal
#print axioms FlacCheckedProof.flac_crc16_step_and_range_universal
#print axioms FlacCheckedProof.flac_validate_into_bad_args_and_flags_universal
#print axioms FlacCheckedProof.flac_validate_into_error_hygiene_universal
#print axioms FlacCheckedProof.flac_valid_iff_rc_pos_universal
#print axioms FlacCheckedProof.flac_encode_silent_size_and_check_universal
#print axioms FlacCheckedProof.flac_encode_silent_error_leaves_dst_untouched_universal
#print axioms FlacCheckedProof.witness_encode_silent_roundtrip
#print axioms FlacCheckedProof.witness_full_metadata_chain_and_frame_accepted
#print axioms FlacCheckedProof.witness_metadata_only_stream_accepted
#print axioms FlacCheckedProof.witness_rfc9639_crc8_crc16_check_vectors
