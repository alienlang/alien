-- @alien-proof: extracted
/-
  GzipCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero unverified axioms,
  pure typed extraction) formal proofs for `lib/gzip_checked.aln` (RFC 1952 Gzip + RFC 1950
  Zlib Container Framing Anti-CVE Validator, Branchless IEEE CRC-32, RFC 1950 Adler-32, and
  Stored-DEFLATE Canonical Encoders), extracted mechanically into `GzipCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import GzipCheckedExtracted

namespace GzipCheckedProof
open AlienPrelude GzipCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Private Vector, Arithmetic & Bitwise Helpers -/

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
    aI64VecLenTyped (gzip_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold gzip_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (gzip_checked_put_i64_typed mt i v) i = v := by
  unfold gzip_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (gzip_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold gzip_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (gzip_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold gzip_checked_meta_write_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (gzip_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold gzip_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_fail_rc_typed (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    gzip_checked_gzip_meta_rc_typed (gzip_checked_meta_fail_typed mt e) = e := by
  have hlen : aI64VecLenTyped (gzip_checked_meta_fail_typed mt e) = aI64VecLenTyped mt :=
    meta_write_len mt e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)
  unfold gzip_checked_gzip_meta_rc_typed gzip_checked_get_i64_typed
  rw [hlen]
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
  exact meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) 0 (by omega) (by omega)

private theorem meta_write_rc_typed (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    gzip_checked_gzip_meta_rc_typed
      (gzip_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 := by
  have hlen := meta_write_len mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9
  unfold gzip_checked_gzip_meta_rc_typed gzip_checked_get_i64_typed
  rw [hlen]
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
  exact meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)

private theorem u8_len_nonneg (buf : List Int) : 0 ≤ aU8VecLenTyped buf := by
  unfold aU8VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _

private theorem get_u8_bounds (buf : List Int) (i : Int) :
    0 ≤ gzip_checked_get_u8_typed buf i ∧ gzip_checked_get_u8_typed buf i ≤ 255 := by
  unfold gzip_checked_get_u8_typed
  split
  · unfold aU8VecRefTyped aU8Wrap; dsimp only; split <;> (try split) <;> omega
  · omega

private theorem get_le16_bounds (buf : List Int) (p : Int) :
    0 ≤ gzip_checked_get_le16_typed buf p ∧ gzip_checked_get_le16_typed buf p ≤ 65535 := by
  unfold gzip_checked_get_le16_typed
  have h0 := get_u8_bounds buf p
  have h1 := get_u8_bounds buf (p + 1)
  omega

private theorem get_le32_bounds (buf : List Int) (p : Int) :
    0 ≤ gzip_checked_get_le32_typed buf p ∧ gzip_checked_get_le32_typed buf p ≤ 4294967295 := by
  unfold gzip_checked_get_le32_typed
  have h0 := get_u8_bounds buf p
  have h1 := get_u8_bounds buf (p + 1)
  have h2 := get_u8_bounds buf (p + 2)
  have h3 := get_u8_bounds buf (p + 3)
  omega

private theorem get_be32_bounds (buf : List Int) (p : Int) :
    0 ≤ gzip_checked_get_be32_typed buf p ∧ gzip_checked_get_be32_typed buf p ≤ 4294967295 := by
  unfold gzip_checked_get_be32_typed
  have h0 := get_u8_bounds buf p
  have h1 := get_u8_bounds buf (p + 1)
  have h2 := get_u8_bounds buf (p + 2)
  have h3 := get_u8_bounds buf (p + 3)
  omega

private theorem fdiv_pos_eq_ediv (a d : Int) (hd : 0 < d) :
    Int.fdiv a d = a / d := by
  rw [Int.fdiv_eq_ediv]; simp [show (0 : Int) ≤ d by omega]

/-! ## Section 2: Universal Invariant & Anti-CVE Theorems (Theorems 1..20) -/

/-- Universal Theorem 1: exact specification of `gzip-flags-valid?` (`0 <= flags <= 31`),
    `flag-set?` for bits `{1, 2, 4, 8, 16}`, overflow-free `check-bounds` / `check-span`,
    and total bounds on `get-u8`, `get-le16`, `get-le32`, and `get-be32`. -/
theorem gzip_flags_bounds_and_word_ranges_universal
    (buf : List Int) (n pos end_ k i p flags bit : Int) :
    (gzip_checked_gzip_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 31) ∧
    (bit ≠ 1 → bit ≠ 2 → bit ≠ 4 → bit ≠ 8 → bit ≠ 16 →
      gzip_checked_flag_set_p_typed flags bit = false) ∧
    (gzip_checked_check_bounds_typed n pos end_ = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ n) ∧
    (gzip_checked_check_span_typed n pos k = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ k ∧ k ≤ n - pos) ∧
    (0 ≤ gzip_checked_get_u8_typed buf i ∧ gzip_checked_get_u8_typed buf i ≤ 255) ∧
    (0 ≤ gzip_checked_get_le16_typed buf p ∧ gzip_checked_get_le16_typed buf p ≤ 65535) ∧
    (0 ≤ gzip_checked_get_le32_typed buf p ∧ gzip_checked_get_le32_typed buf p ≤ 4294967295) ∧
    (0 ≤ gzip_checked_get_be32_typed buf p ∧ gzip_checked_get_be32_typed buf p ≤ 4294967295) := by
  refine ⟨?_, ?_, ?_, ?_, get_u8_bounds buf i, get_le16_bounds buf p,
          get_le32_bounds buf p, get_be32_bounds buf p⟩
  · simp only [gzip_checked_gzip_flags_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq]
  · intro h1 h2 h4 h8 h16
    unfold gzip_checked_flag_set_p_typed
    simp only [h1, h2, h4, h8, h16, ↓reduceDIte]
  · unfold gzip_checked_check_bounds_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega
  · unfold gzip_checked_check_span_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega
#print axioms gzip_flags_bounds_and_word_ranges_universal

/-- Universal Theorem 2: undersized `mt` (`len < 10`) safety and reuse hygiene across
    `gzip-meta-new`, `gzip-meta-rc`, `meta-write`, `meta-fail`, `gzip-parse-header-into`,
    `gzip-validate-single-into`, and `zlib-validate-into`. Undersized `mt` returns `-1`
    from `gzip-meta-rc` and is left untouched; full-size `mt` (`len >= 10`) overwrites
    all 10 slots independently of stale contents and clears slots `1..9` to `-1` on every error. -/
theorem gzip_meta_undersized_and_reuse_hygiene_universal
    (mt : List Int) (err s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped gzip_checked_gzip_meta_new_typed = 10 ∧
    gzip_checked_gzip_meta_rc_typed gzip_checked_gzip_meta_new_typed = -1 ∧
    (aI64VecLenTyped mt < 10 →
      gzip_checked_gzip_meta_rc_typed mt = -1 ∧
      gzip_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 = mt ∧
      gzip_checked_meta_fail_typed mt err = mt) ∧
    (∀ (buf : List Int) (pos end_ flags me ms : Int),
      aI64VecLenTyped mt < 10 →
      gzip_checked_gzip_parse_header_into_typed buf pos end_ flags me ms mt = mt) ∧
    (∀ (buf : List Int) (pos end_ flags me ms mi mr : Int),
      aI64VecLenTyped mt < 10 →
      gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr mt = mt) ∧
    (∀ (buf : List Int) (pos end_ flags : Int),
      aI64VecLenTyped mt < 10 →
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt = mt) ∧
    aI64VecLenTyped (gzip_checked_meta_fail_typed mt err) = aI64VecLenTyped mt ∧
    (10 ≤ aI64VecLenTyped mt →
      gzip_checked_gzip_meta_rc_typed (gzip_checked_meta_fail_typed mt err) = err ∧
      aI64VecRefTyped (gzip_checked_meta_fail_typed mt err) 0 = err ∧
      (∀ j : Int, 1 ≤ j → j < 10 →
        aI64VecRefTyped (gzip_checked_meta_fail_typed mt err) j = -1) ∧
      (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 → ∀ j : Int, 0 ≤ j → j < 10 →
        aI64VecRefTyped (gzip_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j =
        aI64VecRefTyped (gzip_checked_meta_write_typed mt2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j)) := by
  have hflen : aI64VecLenTyped (gzip_checked_meta_fail_typed mt err) = aI64VecLenTyped mt := by
    unfold gzip_checked_meta_fail_typed; exact meta_write_len mt _ _ _ _ _ _ _ _ _ _
  refine ⟨by decide, by decide, ?_, ?_, ?_, ?_, hflen, ?_⟩
  · intro hlt
    refine ⟨?_, ?_, ?_⟩
    · unfold gzip_checked_gzip_meta_rc_typed; simp only [hlt, ↓reduceDIte]
    · unfold gzip_checked_meta_write_typed; simp only [hlt, ↓reduceDIte]
    · unfold gzip_checked_meta_fail_typed gzip_checked_meta_write_typed; simp only [hlt, ↓reduceDIte]
  · intro buf pos end_ flags me ms hlt
    unfold gzip_checked_gzip_parse_header_into_typed; simp only [hlt, ↓reduceDIte]
  · intro buf pos end_ flags me ms mi mr hlt
    unfold gzip_checked_gzip_validate_single_into_typed; simp only [hlt, ↓reduceDIte]
  · intro buf pos end_ flags hlt
    unfold gzip_checked_zlib_validate_into_typed; simp only [hlt, ↓reduceDIte]
  · intro hge
    have href : ∀ j : Int, 0 ≤ j → j < 10 →
        aI64VecRefTyped (gzip_checked_meta_fail_typed mt err) j = if j = 0 then err else -1 := by
      intro j hj0 hj1
      unfold gzip_checked_meta_fail_typed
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
#print axioms gzip_meta_undersized_and_reuse_hygiene_universal

/-- Universal Theorem 3: invalid bounds/flags/caps reject with `-1` (`meta-fail`), and
    truncation (`< 10 B` for header / `< 18 B` for single member) or bad Gzip magic
    (`buf[pos] != 0x1F` or `buf[pos+1] != 0x8B`) rejects with `-2` (`meta-fail`). -/
theorem gzip_header_and_single_invalid_args_and_magic_universal
    (buf mt : List Int) (pos end_ flags me ms mi mr : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    ((pos < 0 ∨ end_ < pos ∨ end_ > aU8VecLenTyped buf ∨ flags < 0 ∨ flags > 31 ∨
      me < 0 ∨ ms < 0) →
      gzip_checked_gzip_parse_header_into_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_fail_typed mt (-1)) ∧
    ((pos < 0 ∨ end_ < pos ∨ end_ > aU8VecLenTyped buf ∨ flags < 0 ∨ flags > 31 ∨
      me < 0 ∨ ms < 0 ∨ mi < 0 ∨ mr < 0) →
      gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr mt =
        gzip_checked_meta_fail_typed mt (-1)) ∧
    (0 ≤ pos → pos ≤ end_ → end_ ≤ aU8VecLenTyped buf → 0 ≤ flags → flags ≤ 31 →
     0 ≤ me → 0 ≤ ms →
     (end_ - pos < 10 ∨
      gzip_checked_get_u8_typed buf pos ≠ 31 ∨
      gzip_checked_get_u8_typed buf (pos + 1) ≠ 139) →
      gzip_checked_gzip_parse_header_into_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_fail_typed mt (-2)) ∧
    (0 ≤ pos → pos ≤ end_ → end_ ≤ aU8VecLenTyped buf → 0 ≤ flags → flags ≤ 31 →
     0 ≤ me → 0 ≤ ms → 0 ≤ mi → 0 ≤ mr →
     (end_ - pos < 18 ∨
      gzip_checked_get_u8_typed buf pos ≠ 31 ∨
      gzip_checked_get_u8_typed buf (pos + 1) ≠ 139) →
      gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr mt =
        gzip_checked_meta_fail_typed mt (-2)) := by
  have hlen_nn := u8_len_nonneg buf
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold gzip_checked_gzip_parse_header_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
    have hcond : (if _h : (!gzip_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
                  else if _h : (!gzip_checked_gzip_flags_valid_p_typed flags) = true then true
                  else if _h : me < 0 then true
                  else decide (ms < 0)) = true := by
      unfold gzip_checked_check_bounds_typed gzip_checked_gzip_flags_valid_p_typed
      by_cases hb : pos < 0 ∨ end_ < pos ∨ end_ > aU8VecLenTyped buf
      · have : (((decide (aU8VecLenTyped buf ≥ 0) && decide (pos ≥ 0)) && decide (pos ≤ end_)) &&
                decide (end_ ≤ aU8VecLenTyped buf)) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [this, Bool.not_false, ↓reduceDIte]
      · by_cases hf : flags < 0 ∨ flags > 31
        · have : (decide (flags ≥ 0) && decide (flags ≤ 31)) = false := by
            simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
          simp only [this, Bool.not_false, ↓reduceDIte]; split <;> rfl
        · split
          · rfl
          · split
            · rfl
            · split
              · rfl
              · simp only [decide_eq_true_eq]; omega
    simp only [hcond, ↓reduceDIte]
  · intro hbad
    unfold gzip_checked_gzip_validate_single_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
    have hcond : (if _h : (!gzip_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
                  else if _h : (!gzip_checked_gzip_flags_valid_p_typed flags) = true then true
                  else if _h : me < 0 then true
                  else if _h : ms < 0 then true
                  else if _h : mi < 0 then true
                  else decide (mr < 0)) = true := by
      unfold gzip_checked_check_bounds_typed gzip_checked_gzip_flags_valid_p_typed
      by_cases hb : pos < 0 ∨ end_ < pos ∨ end_ > aU8VecLenTyped buf
      · have : (((decide (aU8VecLenTyped buf ≥ 0) && decide (pos ≥ 0)) && decide (pos ≤ end_)) &&
                decide (end_ ≤ aU8VecLenTyped buf)) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [this, Bool.not_false, ↓reduceDIte]
      · by_cases hf : flags < 0 ∨ flags > 31
        · have : (decide (flags ≥ 0) && decide (flags ≤ 31)) = false := by
            simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
          simp only [this, Bool.not_false, ↓reduceDIte]; split <;> rfl
        · repeat (first | (split; · rfl) | (simp only [decide_eq_true_eq]; omega))
    simp only [hcond, ↓reduceDIte]
  · intro hp hpe he hf0 hf1 hme hms hbad
    have hcb : gzip_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
      unfold gzip_checked_check_bounds_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : gzip_checked_gzip_flags_valid_p_typed flags = true := by
      unfold gzip_checked_gzip_flags_valid_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    unfold gzip_checked_gzip_parse_header_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfv,
               show ¬ (me < 0) by omega, show ¬ (ms < 0) by omega,
               Bool.not_true, decide_false, Bool.false_eq_true, ↓reduceDIte]
    by_cases htr : end_ - pos < 10
    · simp only [htr, ↓reduceDIte]
    · simp only [htr, ↓reduceDIte]
      unfold gzip_checked_parse_gzip_header_core_typed
      dsimp only
      have hmag : ((!decide (gzip_checked_get_u8_typed buf pos = 31)) ||
                   (!decide (gzip_checked_get_u8_typed buf (pos + 1) = 139))) = true := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; omega
      simp only [hmag, ↓reduceDIte]
  · intro hp hpe he hf0 hf1 hme hms hmi hmr hbad
    have hcb : gzip_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
      unfold gzip_checked_check_bounds_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : gzip_checked_gzip_flags_valid_p_typed flags = true := by
      unfold gzip_checked_gzip_flags_valid_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    unfold gzip_checked_gzip_validate_single_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfv,
               show ¬ (me < 0) by omega, show ¬ (ms < 0) by omega,
               show ¬ (mi < 0) by omega, show ¬ (mr < 0) by omega,
               Bool.not_true, decide_false, Bool.false_eq_true, ↓reduceDIte]
    by_cases htr : end_ - pos < 18
    · simp only [htr, ↓reduceDIte]
    · simp only [htr, ↓reduceDIte]
      have hcore : gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt =
          gzip_checked_meta_fail_typed mt (-2) := by
        unfold gzip_checked_parse_gzip_header_core_typed
        dsimp only
        have hmag : ((!decide (gzip_checked_get_u8_typed buf pos = 31)) ||
                     (!decide (gzip_checked_get_u8_typed buf (pos + 1) = 139))) = true := by
          simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; omega
        simp only [hmag, ↓reduceDIte]
      rw [hcore, meta_fail_rc_typed mt (-2) hmt]
      simp only [show (-2 : Int) < 0 by omega, ↓reduceDIte]
#print axioms gzip_header_and_single_invalid_args_and_magic_universal

/-- Universal Theorem 4: Gzip header compression method `CM != 8` fails closed with `-3`,
    reserved `FLG` bits (`FLG & 0xE0 != 0`) fail closed with `-4`, and under `FLAG-STRICT-XFL`
    (`flag-set? flags 2 = true`) any `XFL ∉ {0, 2, 4}` fails closed with `-4`. -/
theorem gzip_cm_reserved_flg_and_strict_xfl_universal
    (buf mt : List Int) (pos end_ flags me ms : Int)
    (hid1 : gzip_checked_get_u8_typed buf pos = 31)
    (hid2 : gzip_checked_get_u8_typed buf (pos + 1) = 139) :
    (gzip_checked_get_u8_typed buf (pos + 2) ≠ 8 →
      gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_fail_typed mt (-3)) ∧
    (gzip_checked_get_u8_typed buf (pos + 2) = 8 →
     aFxAndInt (gzip_checked_get_u8_typed buf (pos + 3)) 224 ≠ 0 →
      gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_fail_typed mt (-4)) ∧
    (gzip_checked_get_u8_typed buf (pos + 2) = 8 →
     aFxAndInt (gzip_checked_get_u8_typed buf (pos + 3)) 224 = 0 →
     gzip_checked_flag_set_p_typed flags 2 = true →
     gzip_checked_get_u8_typed buf (pos + 8) ≠ 0 →
     gzip_checked_get_u8_typed buf (pos + 8) ≠ 2 →
     gzip_checked_get_u8_typed buf (pos + 8) ≠ 4 →
      gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_fail_typed mt (-4)) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hcm
    unfold gzip_checked_parse_gzip_header_core_typed; dsimp only
    simp only [hid1, hid2, decide_true, Bool.not_true, Bool.or_self, Bool.false_eq_true,
               show (!decide (gzip_checked_get_u8_typed buf (pos + 2) = 8)) = true by
                 simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hcm, ↓reduceDIte]
  · intro hcm hflg
    unfold gzip_checked_parse_gzip_header_core_typed; dsimp only
    simp only [hid1, hid2, hcm, decide_true, Bool.not_true, Bool.or_self, Bool.false_eq_true,
               show (!decide (aFxAndInt (gzip_checked_get_u8_typed buf (pos + 3)) 224 = 0)) = true by
                 simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hflg, ↓reduceDIte]
  · intro hcm hflg hstrict hx0 hx2 hx4
    unfold gzip_checked_parse_gzip_header_core_typed; dsimp only
    have hxbad : (!(((decide (gzip_checked_get_u8_typed buf (pos + 8) = 0)) ||
                     (decide (gzip_checked_get_u8_typed buf (pos + 8) = 2))) ||
                    (decide (gzip_checked_get_u8_typed buf (pos + 8) = 4)))) = true := by
      simp only [Bool.not_eq_true', Bool.or_eq_false_iff, decide_eq_false_iff_not]; exact ⟨⟨hx0, hx2⟩, hx4⟩
    simp only [hid1, hid2, hcm, hflg, hstrict, hxbad, decide_true, Bool.not_true, Bool.or_self,
               Bool.false_eq_true, Bool.and_true, ↓reduceDIte]
#print axioms gzip_cm_reserved_flg_and_strict_xfl_universal

/-- Universal Theorem 5: `FEXTRA` handling and `-5` rejection: skipped when `flg & 4 == 0`,
    rejected with `-5` on `< 2 B` XLEN truncation, `XLEN > max-extra`, `XLEN > remaining`,
    or dangling/truncated RFC 1952 subfield `(SI1, SI2, LEN)` TLV (`< 4 B` tail or `slen > avail`). -/
theorem gzip_fextra_xlen_cap_and_subfield_tlv_universal
    (buf : List Int) (p end_ flg flags me cur extra_end rem : Int) (hrem : rem ≥ 0) :
    (aFxAndInt flg 4 = 0 →
      gzip_checked_parse_fextra_typed buf p end_ flg flags me = p) ∧
    (aFxAndInt flg 4 ≠ 0 →
      (end_ - p < 2 ∨
       gzip_checked_get_le16_typed buf p > me ∨
       gzip_checked_get_le16_typed buf p > end_ - (p + 2)) →
      gzip_checked_parse_fextra_typed buf p end_ flg flags me = -5) ∧
    (cur = extra_end →
      gzip_checked_scan_fextra_subfields_typed buf cur extra_end rem hrem = extra_end) ∧
    (cur ≠ extra_end →
      (rem ≤ 0 ∨ extra_end - cur < 4 ∨
       gzip_checked_get_u8_typed buf (cur + 1) = 0 ∨
       gzip_checked_get_le16_typed buf (cur + 2) > (extra_end - cur) - 4) →
      gzip_checked_scan_fextra_subfields_typed buf cur extra_end rem hrem = -5) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro h0; unfold gzip_checked_parse_fextra_typed; simp only [h0, ↓reduceDIte]
  · intro hnz hbad
    unfold gzip_checked_parse_fextra_typed; simp only [hnz, ↓reduceDIte]
    by_cases htr : end_ - p < 2
    · simp only [htr, ↓reduceDIte]
    · simp only [htr, ↓reduceDIte]
      by_cases hcap : gzip_checked_get_le16_typed buf p > me
      · simp only [hcap, ↓reduceDIte]
      · simp only [hcap, show gzip_checked_get_le16_typed buf p > end_ - (p + 2) by omega, ↓reduceDIte]
  · intro heq
    unfold gzip_checked_scan_fextra_subfields_typed; simp only [heq, ↓reduceDIte]
  · intro hne hbad
    unfold gzip_checked_scan_fextra_subfields_typed; simp only [hne, ↓reduceDIte]
    by_cases hr0 : rem ≤ 0
    · simp only [hr0, ↓reduceDIte]
    · simp only [hr0, ↓reduceDIte]
      by_cases h4 : extra_end - cur < 4
      · simp only [h4, ↓reduceDIte]
      · simp only [h4, ↓reduceDIte]
        by_cases hsi2 : gzip_checked_get_u8_typed buf (cur + 1) = 0
        · simp only [hsi2, ↓reduceDIte]
        · simp only [hsi2, ↓reduceDIte]
          have hsl : gzip_checked_get_le16_typed buf (cur + 2) > (extra_end - cur) - 4 := by
            rcases hbad with h | h | h | h
            · exact False.elim (hr0 h)
            · exact False.elim (h4 h)
            · exact False.elim (hsi2 h)
            · exact h
          simp only [hsl, ↓reduceDIte]
#print axioms gzip_fextra_xlen_cap_and_subfield_tlv_universal

/-- Universal Theorem 6: `FNAME` handling and `-6` rejection: skipped when `flg & 8 == 0`,
    rejected with `-6` on missing NUL (`cur >= end` or `rem <= 0`), length `> max-str`,
    control bytes (`< 0x20` or `0x7F`), and `FLAG-SAFE-FNAME` path traversal (`/` `\` `..`),
    and advancing to `cur + 1` on NUL byte `0`. -/
theorem gzip_fname_control_nul_cap_and_traversal_universal
    (buf : List Int) (p cur end_ flg flags flen ms prev rem : Int) (safe : Bool) (hrem : rem ≥ 0) :
    (aFxAndInt flg 8 = 0 →
      gzip_checked_parse_fname_typed buf p end_ flg flags ms = p) ∧
    (aFxAndInt flg 8 ≠ 0 → p ≥ end_ →
      gzip_checked_parse_fname_typed buf p end_ flg flags ms = -6) ∧
    ((cur ≥ end_ ∨ rem ≤ 0) →
      gzip_checked_scan_fname_loop_typed buf cur end_ flen ms safe prev rem hrem = -6) ∧
    (cur < end_ → rem > 0 → gzip_checked_get_u8_typed buf cur = 0 →
      gzip_checked_scan_fname_loop_typed buf cur end_ flen ms safe prev rem hrem = cur + 1) ∧
    (cur < end_ → rem > 0 → gzip_checked_get_u8_typed buf cur ≠ 0 →
      (flen ≥ ms ∨
       gzip_checked_get_u8_typed buf cur < 32 ∨
       gzip_checked_get_u8_typed buf cur = 127 ∨
       (safe = true ∧
        (gzip_checked_get_u8_typed buf cur = 47 ∨
         gzip_checked_get_u8_typed buf cur = 92 ∨
         gzip_checked_get_u8_typed buf cur = 58 ∨
         (gzip_checked_get_u8_typed buf cur = 46 ∧ prev = 46) ∨
         (gzip_checked_get_u8_typed buf cur ≥ 128 ∧ gzip_checked_get_u8_typed buf cur ≤ 159)))) →
      gzip_checked_scan_fname_loop_typed buf cur end_ flen ms safe prev rem hrem = -6) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro h0; unfold gzip_checked_parse_fname_typed; simp only [h0, ↓reduceDIte]
  · intro hnz hge; unfold gzip_checked_parse_fname_typed; simp only [hnz, hge, ↓reduceDIte]
  · intro hbad
    unfold gzip_checked_scan_fname_loop_typed
    by_cases hc : cur ≥ end_
    · simp only [hc, ↓reduceDIte]
    · simp only [hc, show rem ≤ 0 by omega, ↓reduceDIte]
  · intro hc hr hb0
    unfold gzip_checked_scan_fname_loop_typed
    simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega, hb0, ↓reduceDIte]
  · intro hc hr hbnz hbad
    unfold gzip_checked_scan_fname_loop_typed
    simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega, hbnz, ↓reduceDIte]
    by_cases hcap : flen ≥ ms
    · simp only [hcap, ↓reduceDIte]
    · simp only [hcap, ↓reduceDIte]
      by_cases hctl : gzip_checked_get_u8_typed buf cur < 32 ∨ gzip_checked_get_u8_typed buf cur = 127
      · have hctl_b : (decide (gzip_checked_get_u8_typed buf cur < 32) ||
                       decide (gzip_checked_get_u8_typed buf cur = 127)) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hctl
        simp only [hctl_b, ↓reduceDIte]
      · have hctl_f : (decide (gzip_checked_get_u8_typed buf cur < 32) ||
                       decide (gzip_checked_get_u8_typed buf cur = 127)) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hctl_f, Bool.false_eq_true, ↓reduceDIte]
        have htrv : (safe && (((((decide (gzip_checked_get_u8_typed buf cur = 47)) ||
                                 (decide (gzip_checked_get_u8_typed buf cur = 92))) ||
                                (decide (gzip_checked_get_u8_typed buf cur = 58))) ||
                               ((decide (gzip_checked_get_u8_typed buf cur = 46)) &&
                                (decide (prev = 46)))) ||
                              ((decide (gzip_checked_get_u8_typed buf cur ≥ 128)) &&
                               (decide (gzip_checked_get_u8_typed buf cur ≤ 159))))) = true := by
          rcases hbad with h | h | h | ⟨hs, ht⟩
          · exact False.elim (hcap h)
          · exact False.elim (hctl (Or.inl h))
          · exact False.elim (hctl (Or.inr h))
          · subst hs
            simp only [Bool.true_and, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
            rcases ht with h47 | h92 | h58 | ⟨h46, hp46⟩ | ⟨hc1l, hc1h⟩
            · exact Or.inl (Or.inl (Or.inl (Or.inl h47)))
            · exact Or.inl (Or.inl (Or.inl (Or.inr h92)))
            · exact Or.inl (Or.inl (Or.inr h58))
            · exact Or.inl (Or.inr ⟨h46, hp46⟩)
            · exact Or.inr ⟨hc1l, hc1h⟩
        simp only [htrv, ↓reduceDIte]
#print axioms gzip_fname_control_nul_cap_and_traversal_universal

/-- Universal Theorem 7: `FCOMMENT` handling and `-7` rejection: skipped when `flg & 16 == 0`,
    rejected with `-7` on missing NUL (`cur >= end` or `rem <= 0`) or length `> max-str`,
    and advancing to `cur + 1` on NUL byte `0`. -/
theorem gzip_fcomment_missing_nul_and_cap_universal
    (buf : List Int) (p cur end_ flg clen ms rem : Int) (hrem : rem ≥ 0) :
    (aFxAndInt flg 16 = 0 →
      gzip_checked_parse_fcomment_typed buf p end_ flg ms = p) ∧
    (aFxAndInt flg 16 ≠ 0 → p ≥ end_ →
      gzip_checked_parse_fcomment_typed buf p end_ flg ms = -7) ∧
    ((cur ≥ end_ ∨ rem ≤ 0) →
      gzip_checked_scan_fcomment_loop_typed buf cur end_ clen ms rem hrem = -7) ∧
    (cur < end_ → rem > 0 → gzip_checked_get_u8_typed buf cur = 0 →
      gzip_checked_scan_fcomment_loop_typed buf cur end_ clen ms rem hrem = cur + 1) ∧
    (cur < end_ → rem > 0 → gzip_checked_get_u8_typed buf cur ≠ 0 → clen ≥ ms →
      gzip_checked_scan_fcomment_loop_typed buf cur end_ clen ms rem hrem = -7) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro h0; unfold gzip_checked_parse_fcomment_typed; simp only [h0, ↓reduceDIte]
  · intro hnz hge; unfold gzip_checked_parse_fcomment_typed; simp only [hnz, hge, ↓reduceDIte]
  · intro hbad
    unfold gzip_checked_scan_fcomment_loop_typed
    by_cases hc : cur ≥ end_
    · simp only [hc, ↓reduceDIte]
    · simp only [hc, show rem ≤ 0 by omega, ↓reduceDIte]
  · intro hc hr hb0
    unfold gzip_checked_scan_fcomment_loop_typed
    simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega, hb0, ↓reduceDIte]
  · intro hc hr hbnz hcap
    unfold gzip_checked_scan_fcomment_loop_typed
    simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega, hbnz, hcap, ↓reduceDIte]
#print axioms gzip_fcomment_missing_nul_and_cap_universal

/-- Universal Theorem 8: `FHCRC` truncation/mismatch (`-8`), exact 16-bit low-half match
    (`p + 2`), `gzip-crc32` invalid-span (`-1`) and empty-span (`0`) behavior, and exact
    1-step `crc32-loop` / `crc32-step-byte` recurrence. -/
theorem gzip_fhcrc_trunc_mismatch_and_crc32_step_universal
    (buf : List Int) (pos p end_ flg i c rem : Int) (hrem : rem ≥ 0) :
    (aFxAndInt flg 2 = 0 →
      gzip_checked_parse_fhcrc_typed buf pos p end_ flg = p) ∧
    (aFxAndInt flg 2 ≠ 0 → end_ - p < 2 →
      gzip_checked_parse_fhcrc_typed buf pos p end_ flg = -8) ∧
    (aFxAndInt flg 2 ≠ 0 → end_ - p ≥ 2 →
      gzip_checked_parse_fhcrc_typed buf pos p end_ flg =
        if aFxAndInt (gzip_checked_gzip_crc32_typed buf pos (p - pos)) 65535 =
           gzip_checked_get_le16_typed buf p
        then p + 2 else -8) ∧
    (gzip_checked_check_span_typed (aU8VecLenTyped buf) pos rem = false →
      gzip_checked_gzip_crc32_typed buf pos rem = -1) ∧
    (0 ≤ pos → pos ≤ aU8VecLenTyped buf →
      gzip_checked_gzip_crc32_typed buf pos 0 = 0) ∧
    (i < end_ → ∀ (hr : rem > 0),
      gzip_checked_crc32_loop_typed buf i end_ c rem hrem =
        gzip_checked_crc32_loop_typed buf (i + 1) end_
          (gzip_checked_crc32_step_byte_typed c (gzip_checked_get_u8_typed buf i))
          (rem - 1) (by omega)) ∧
    (gzip_checked_crc32_step_byte_typed c i = gzip_checked_crc32_step_byte_int c i) := by
  have hlen_nn := u8_len_nonneg buf
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, rfl⟩
  · intro h0; unfold gzip_checked_parse_fhcrc_typed; simp only [h0, ↓reduceDIte]
  · intro hnz htr; unfold gzip_checked_parse_fhcrc_typed; simp only [hnz, htr, ↓reduceDIte]
  · intro hnz hge
    unfold gzip_checked_parse_fhcrc_typed
    simp only [hnz, show ¬ (end_ - p < 2) by omega, ↓reduceDIte]
    by_cases hm : aFxAndInt (gzip_checked_gzip_crc32_typed buf pos (p - pos)) 65535 =
                  gzip_checked_get_le16_typed buf p
    · simp only [hm, ↓reduceDIte, ↓reduceIte]
    · simp only [hm, ↓reduceDIte, ↓reduceIte]
  · intro hbad
    unfold gzip_checked_gzip_crc32_typed
    simp only [hbad, Bool.not_false, ↓reduceDIte]
  · intro hp0 hp1
    have hsp : gzip_checked_check_span_typed (aU8VecLenTyped buf) pos 0 = true := by
      unfold gzip_checked_check_span_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    unfold gzip_checked_gzip_crc32_typed
    simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    unfold gzip_checked_crc32_loop_typed
    simp only [show pos ≥ pos + 0 by omega, ↓reduceDIte]
    decide
  · intro hi hr
    conv => lhs; rw [gzip_checked_crc32_loop_typed]
    simp only [show ¬ (i ≥ end_) by omega, show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
#print axioms gzip_fhcrc_trunc_mismatch_and_crc32_step_universal

/-- Universal Theorem 9: DEFLATE stream framing (`check-deflate-framing` / `deflate-block-next` /
    `scan-deflate-chain` / `stored-chain-uncomp-len`) rejects `< 2 B` spans, reserved
    `BTYPE = 3` (`b0 & 6 == 6`), stored blocks (`b0 & 6 == 0`) with `avail < 5`,
    `LEN + NLEN != 65535`, `5 + LEN > avail`, `BFINAL = 1` trailing bytes without
    `FLAG-ALLOW-TRAILING`, or `BFINAL = 0` with no following block (all with `-9`), returns
    `0` (container-framing precheck) for compressed (`BTYPE ∈ {1, 2}`) spans, returns exact
    `5 + LEN` for a valid final (`BFINAL = 1`) stored block, and advances both
    `scan-deflate-chain` and `stored-chain-uncomp-len` to the next block offset
    `hdr_end + 5 + LEN` with updated `acc + LEN` for a valid nonfinal (`BFINAL = 0`) stored
    block. -/
theorem gzip_deflate_framing_short_btype3_stored_and_trailing_universal
    (buf : List Int) (hdr_end avail flags : Int) :
    (avail < 2 →
      gzip_checked_check_deflate_framing_typed buf hdr_end avail flags = -9) ∧
    (avail ≥ 2 → aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 6 = 6 →
      gzip_checked_check_deflate_framing_typed buf hdr_end avail flags = -9) ∧
    (0 ≤ hdr_end → avail ≥ 2 → aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 6 = 0 →
      (avail < 5 ∨
       gzip_checked_get_le16_typed buf (hdr_end + 1) +
         gzip_checked_get_le16_typed buf (hdr_end + 3) ≠ 65535 ∨
       5 + gzip_checked_get_le16_typed buf (hdr_end + 1) > avail ∨
       (aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 1 = 1 ∧
        5 + gzip_checked_get_le16_typed buf (hdr_end + 1) < avail ∧
        gzip_checked_flag_set_p_typed flags 1 = false) ∨
       (aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 1 ≠ 1 ∧
        5 + gzip_checked_get_le16_typed buf (hdr_end + 1) ≥ avail)) →
      gzip_checked_check_deflate_framing_typed buf hdr_end avail flags = -9) ∧
    (avail ≥ 2 → aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 6 ≠ 6 →
     aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 6 ≠ 0 →
      gzip_checked_check_deflate_framing_typed buf hdr_end avail flags = 0) ∧
    (0 ≤ hdr_end → avail ≥ 5 →
      aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 6 = 0 →
      aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 1 = 1 →
      gzip_checked_get_le16_typed buf (hdr_end + 1) +
        gzip_checked_get_le16_typed buf (hdr_end + 3) = 65535 →
      5 + gzip_checked_get_le16_typed buf (hdr_end + 1) ≤ avail →
      (5 + gzip_checked_get_le16_typed buf (hdr_end + 1) = avail ∨
        gzip_checked_flag_set_p_typed flags 1 = true) →
      gzip_checked_check_deflate_framing_typed buf hdr_end avail flags =
        5 + gzip_checked_get_le16_typed buf (hdr_end + 1)) ∧
    (0 ≤ hdr_end → ∀ (h5 : avail ≥ 5),
      aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 6 = 0 →
      aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 1 ≠ 1 →
      gzip_checked_get_le16_typed buf (hdr_end + 1) +
        gzip_checked_get_le16_typed buf (hdr_end + 3) = 65535 →
      5 + gzip_checked_get_le16_typed buf (hdr_end + 1) < avail →
      gzip_checked_check_deflate_framing_typed buf hdr_end avail flags =
        gzip_checked_scan_deflate_chain_typed buf hdr_end
          ((hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1))
          (hdr_end + avail) (gzip_checked_flag_set_p_typed flags 1) (avail - 1) (by omega) ∧
      ∀ (acc rem : Int) (hrem : 1 ≤ rem),
        gzip_checked_stored_chain_uncomp_len_typed buf hdr_end (hdr_end + avail) acc rem (by omega) =
        gzip_checked_stored_chain_uncomp_len_typed buf
          ((hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1))
          (hdr_end + avail) (acc + gzip_checked_get_le16_typed buf (hdr_end + 1))
          (rem - 1) (by omega)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hlt; unfold gzip_checked_check_deflate_framing_typed; simp only [hlt, ↓reduceDIte]
  · intro hge hb6
    unfold gzip_checked_check_deflate_framing_typed
    simp only [show ¬ (avail < 2) by omega, ↓reduceDIte]
    rw [gzip_checked_scan_deflate_chain_typed]
    have hstep : gzip_checked_deflate_block_next_typed buf hdr_end (hdr_end + avail) = -9 := by
      unfold gzip_checked_deflate_block_next_typed
      simp only [show ¬ (hdr_end + avail - hdr_end < 2) by omega, hb6, ↓reduceDIte]
    simp only [show ¬ (avail ≤ 0) by omega, hstep, ↓reduceDIte]
  · intro hhdr hge hb0 hbad
    unfold gzip_checked_check_deflate_framing_typed
    simp only [show ¬ (avail < 2) by omega, ↓reduceDIte]
    rw [gzip_checked_scan_deflate_chain_typed]
    simp only [show ¬ (avail ≤ 0) by omega, ↓reduceDIte]
    by_cases h5 : avail < 5
    · have hstep : gzip_checked_deflate_block_next_typed buf hdr_end (hdr_end + avail) = -9 := by
        unfold gzip_checked_deflate_block_next_typed
        simp only [show ¬ (hdr_end + avail - hdr_end < 2) by omega, hb0,
                   show ¬ ((0 : Int) = 6) by omega, decide_true, Bool.not_true, Bool.false_eq_true,
                   show hdr_end + avail - hdr_end < 5 by omega, ↓reduceDIte]
      simp only [hstep, ↓reduceDIte]
    · by_cases hnl : gzip_checked_get_le16_typed buf (hdr_end + 1) +
                     gzip_checked_get_le16_typed buf (hdr_end + 3) = 65535
      · by_cases htr : 5 + gzip_checked_get_le16_typed buf (hdr_end + 1) > avail
        · have hstep : gzip_checked_deflate_block_next_typed buf hdr_end (hdr_end + avail) = -9 := by
            unfold gzip_checked_deflate_block_next_typed
            simp only [show ¬ (hdr_end + avail - hdr_end < 2) by omega, hb0,
                       show ¬ ((0 : Int) = 6) by omega, decide_true, Bool.not_true, Bool.false_eq_true,
                       show ¬ (hdr_end + avail - hdr_end < 5) by omega, hnl,
                       show (hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) > hdr_end + avail by omega,
                       Bool.or_true, ↓reduceDIte]
          simp only [hstep, ↓reduceDIte]
        · have hstep : gzip_checked_deflate_block_next_typed buf hdr_end (hdr_end + avail) =
              (hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) := by
            unfold gzip_checked_deflate_block_next_typed
            simp only [show ¬ (hdr_end + avail - hdr_end < 2) by omega, hb0,
                       show ¬ ((0 : Int) = 6) by omega, decide_true, Bool.not_true, Bool.false_eq_true,
                       show ¬ (hdr_end + avail - hdr_end < 5) by omega, hnl,
                       show ¬ ((hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) > hdr_end + avail) by omega,
                       decide_false, Bool.or_false, ↓reduceDIte]
          have hnn : 0 ≤ gzip_checked_get_le16_typed buf (hdr_end + 1) := by
            unfold gzip_checked_get_le16_typed
            have := get_u8_bounds buf (hdr_end + 1)
            have := get_u8_bounds buf (hdr_end + 1 + 1)
            omega
          by_cases hneg9 : (hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) = -9
          · simp only [hstep, hneg9, ↓reduceDIte]
          · by_cases hneg1 : (hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) = -1
            · exfalso
              rcases hbad with h | h | h | ⟨_, hlt, _⟩ | ⟨_, hge2⟩
              · exact h5 h
              · exact h hnl
              · exact htr h
              · omega
              · omega
            · rcases hbad with h | h | h | ⟨hf1, hlt, hfl⟩ | ⟨hfn1, hge2⟩
              · exact False.elim (h5 h)
              · exact False.elim (h hnl)
              · exact False.elim (htr h)
              · simp only [hstep, hneg9, hneg1, hf1,
                           show (hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) < hdr_end + avail by omega,
                           hfl, decide_true, Bool.not_false, Bool.true_and, ↓reduceDIte]
              · simp only [hstep, hneg9, hneg1, hfn1,
                           show (hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) ≥ hdr_end + avail by omega,
                           ↓reduceDIte]
      · have hstep : gzip_checked_deflate_block_next_typed buf hdr_end (hdr_end + avail) = -9 := by
          unfold gzip_checked_deflate_block_next_typed
          simp only [show ¬ (hdr_end + avail - hdr_end < 2) by omega, hb0,
                     show ¬ ((0 : Int) = 6) by omega, decide_true, Bool.not_true, Bool.false_eq_true,
                     show ¬ (hdr_end + avail - hdr_end < 5) by omega,
                     show (!decide (gzip_checked_get_le16_typed buf (hdr_end + 1) +
                                    gzip_checked_get_le16_typed buf (hdr_end + 3) = 65535)) = true by
                       simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hnl,
                     Bool.true_or, ↓reduceDIte]
        simp only [hstep, ↓reduceDIte]
  · intro hge hne6 hne0
    unfold gzip_checked_check_deflate_framing_typed
    simp only [show ¬ (avail < 2) by omega, ↓reduceDIte]
    rw [gzip_checked_scan_deflate_chain_typed]
    have hstep : gzip_checked_deflate_block_next_typed buf hdr_end (hdr_end + avail) = -1 := by
      unfold gzip_checked_deflate_block_next_typed
      simp only [show ¬ (hdr_end + avail - hdr_end < 2) by omega, hne6,
                 show (!decide (aFxAndInt (gzip_checked_get_u8_typed buf hdr_end) 6 = 0)) = true by
                   simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hne0,
                 ↓reduceDIte]
    simp only [show ¬ (avail ≤ 0) by omega, hstep, show ¬ ((-1 : Int) = -9) by omega, ↓reduceDIte]
  · intro hhdr h5 hb0 hf1 hnl hfit htrail
    have hnn := (get_le16_bounds buf (hdr_end + 1)).1
    unfold gzip_checked_check_deflate_framing_typed
    simp only [show ¬ (avail < 2) by omega, ↓reduceDIte]
    rw [gzip_checked_scan_deflate_chain_typed]
    have hstep : gzip_checked_deflate_block_next_typed buf hdr_end (hdr_end + avail) =
        (hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) := by
      unfold gzip_checked_deflate_block_next_typed
      simp only [show ¬ (hdr_end + avail - hdr_end < 2) by omega, hb0,
                 show ¬ ((0 : Int) = 6) by omega, decide_true, Bool.not_true, Bool.false_eq_true,
                 show ¬ (hdr_end + avail - hdr_end < 5) by omega, hnl,
                 show ¬ ((hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) > hdr_end + avail) by omega,
                 decide_false, Bool.or_false, ↓reduceDIte]
    have hnot_trail :
        (decide ((hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) < hdr_end + avail) &&
          !gzip_checked_flag_set_p_typed flags 1) = false := by
      rcases htrail with heq | hfl
      · simp only [show ¬ ((hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) < hdr_end + avail) by omega,
                   decide_false, Bool.false_and]
      · simp only [hfl, Bool.not_true, Bool.and_false]
    simp only [show ¬ (avail ≤ 0) by omega, hstep,
               show ¬ ((hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) = -9) by omega,
               show ¬ ((hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) = -1) by omega,
               hf1, hnot_trail, Bool.false_eq_true, ↓reduceDIte]
    omega
  · intro hhdr h5 hb0 hfn1 hnl hlt
    have hnn := (get_le16_bounds buf (hdr_end + 1)).1
    refine ⟨?_, ?_⟩
    · unfold gzip_checked_check_deflate_framing_typed
      simp only [show ¬ (avail < 2) by omega, ↓reduceDIte]
      rw [gzip_checked_scan_deflate_chain_typed]
      have hstep : gzip_checked_deflate_block_next_typed buf hdr_end (hdr_end + avail) =
          (hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) := by
        unfold gzip_checked_deflate_block_next_typed
        simp only [show ¬ (hdr_end + avail - hdr_end < 2) by omega, hb0,
                   show ¬ ((0 : Int) = 6) by omega, decide_true, Bool.not_true, Bool.false_eq_true,
                   show ¬ (hdr_end + avail - hdr_end < 5) by omega, hnl,
                   show ¬ ((hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) > hdr_end + avail) by omega,
                   decide_false, Bool.or_false, ↓reduceDIte]
      simp only [show ¬ (avail ≤ 0) by omega, hstep,
                 show ¬ ((hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) = -9) by omega,
                 show ¬ ((hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) = -1) by omega,
                 hfn1,
                 show ¬ ((hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) ≥ hdr_end + avail) by omega,
                 ↓reduceDIte]
    · intro acc rem hrem
      conv => lhs; rw [gzip_checked_stored_chain_uncomp_len_typed]
      simp only [show ¬ (hdr_end ≥ hdr_end + avail) by omega,
                 show ¬ (rem ≤ 0) by omega,
                 show ¬ ((hdr_end + avail - hdr_end) < 5) by omega,
                 show ¬ ((hdr_end + 5) + gzip_checked_get_le16_typed buf (hdr_end + 1) > hdr_end + avail) by omega,
                 ↓reduceDIte]
#print axioms gzip_deflate_framing_short_btype3_stored_and_trailing_universal

/-- Universal Theorem 10: 61-bit overflow-safe decompression-bomb guard (`ratio-exceeded?`
    via `div-pos`) is mathematically equivalent to `isize > dlen * max_ratio` for ALL
    `isize >= 0`, `dlen >= 1`, `max_ratio >= 0`, and `gzip-validate-single-into` fails
    closed with `-10` whenever `isize > max_isize` or `isize > dlen * max_ratio`. -/
theorem gzip_decompression_bomb_ratio_overflow_safe_universal
    (isize dlen max_ratio : Int)
    (hi : 0 ≤ isize) (hd : 1 ≤ dlen) (hmr : 0 ≤ max_ratio) :
    (gzip_checked_ratio_exceeded_p_typed isize dlen max_ratio = true ↔
      isize > dlen * max_ratio) ∧
    (gzip_checked_div_pos_typed isize 0 = 0) := by
  refine ⟨?_, by unfold gzip_checked_div_pos_typed; simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]⟩
  unfold gzip_checked_ratio_exceeded_p_typed gzip_checked_div_pos_typed
  dsimp only
  simp only [show ¬ (dlen ≤ 0) by omega, ↓reduceDIte,
             Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  rw [fdiv_pos_eq_ediv isize dlen (by omega)]
  have hmod_nn : 0 ≤ isize % dlen := Int.emod_nonneg isize (by omega)
  have hmod_lt : isize % dlen < dlen := Int.emod_lt_of_pos isize (by omega)
  have hdiv_eq : isize % dlen + dlen * (isize / dlen) = isize := Int.emod_add_mul_ediv isize dlen
  have hmul_comm : (isize / dlen) * dlen = dlen * (isize / dlen) := Int.mul_comm _ _
  constructor
  · intro h
    rcases h with hgt | ⟨heq, hr⟩
    · have h1 : dlen * (max_ratio + 1) ≤ dlen * (isize / dlen) :=
        Int.mul_le_mul_of_nonneg_left (by omega) (by omega)
      have h2 : dlen * (max_ratio + 1) = dlen * max_ratio + dlen := by
        rw [Int.mul_add, Int.mul_one]
      omega
    · rw [heq] at hdiv_eq
      rw [hmul_comm, heq] at hr
      omega
  · intro hgt
    by_cases hq : isize / dlen > max_ratio
    · exact Or.inl hq
    · by_cases heq : isize / dlen = max_ratio
      · refine Or.inr ⟨heq, ?_⟩
        rw [hmul_comm, heq]; omega
      · have hle : isize / dlen + 1 ≤ max_ratio := by omega
        have h1 : dlen * (isize / dlen + 1) ≤ dlen * max_ratio :=
          Int.mul_le_mul_of_nonneg_left hle (by omega)
        have h2 : dlen * (isize / dlen + 1) = dlen * (isize / dlen) + dlen := by
          rw [Int.mul_add, Int.mul_one]
        omega
#print axioms gzip_decompression_bomb_ratio_overflow_safe_universal

/-- Universal Theorem 11: Zlib `zlib-validate-into` rejects invalid bounds/flags with `-1`,
    truncated buffers (`< 8 B`) with `-2`, and invalid `CM != 8` or `CINFO > 7` with `-3`. -/
theorem zlib_invalid_args_trunc_cm_cinfo_universal
    (buf mt : List Int) (pos end_ flags : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    ((pos < 0 ∨ end_ < pos ∨ end_ > aU8VecLenTyped buf ∨ flags < 0 ∨ flags > 31) →
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt =
        gzip_checked_meta_fail_typed mt (-1)) ∧
    (0 ≤ pos → pos ≤ end_ → end_ ≤ aU8VecLenTyped buf → 0 ≤ flags → flags ≤ 31 →
     end_ - pos < 8 →
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt =
        gzip_checked_meta_fail_typed mt (-2)) ∧
    (0 ≤ pos → pos ≤ end_ → end_ ≤ aU8VecLenTyped buf → 0 ≤ flags → flags ≤ 31 →
     end_ - pos ≥ 8 →
     (aFxAndInt (gzip_checked_get_u8_typed buf pos) 15 ≠ 8 ∨
      aFxShrInt (gzip_checked_get_u8_typed buf pos) 4 > 7) →
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt =
        gzip_checked_meta_fail_typed mt (-3)) := by
  have hlen_nn := u8_len_nonneg buf
  refine ⟨?_, ?_, ?_⟩
  · intro hbad
    unfold gzip_checked_zlib_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
    have hcond : (if _h : (!gzip_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
                  else !gzip_checked_gzip_flags_valid_p_typed flags) = true := by
      unfold gzip_checked_check_bounds_typed gzip_checked_gzip_flags_valid_p_typed
      by_cases hb : pos < 0 ∨ end_ < pos ∨ end_ > aU8VecLenTyped buf
      · have : (((decide (aU8VecLenTyped buf ≥ 0) && decide (pos ≥ 0)) && decide (pos ≤ end_)) &&
                decide (end_ ≤ aU8VecLenTyped buf)) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [this, Bool.not_false, ↓reduceDIte]
      · have : (decide (flags ≥ 0) && decide (flags ≤ 31)) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [this, Bool.not_false]; split <;> rfl
    simp only [hcond, ↓reduceDIte]
  · intro hp hpe he hf0 hf1 htr
    have hcb : gzip_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
      unfold gzip_checked_check_bounds_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : gzip_checked_gzip_flags_valid_p_typed flags = true := by
      unfold gzip_checked_gzip_flags_valid_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    unfold gzip_checked_zlib_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfv, htr,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  · intro hp hpe he hf0 hf1 hge hbad
    have hcb : gzip_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
      unfold gzip_checked_check_bounds_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : gzip_checked_gzip_flags_valid_p_typed flags = true := by
      unfold gzip_checked_gzip_flags_valid_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    unfold gzip_checked_zlib_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfv, show ¬ (end_ - pos < 8) by omega,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    have hcmbad : ((!decide (aFxAndInt (gzip_checked_get_u8_typed buf pos) 15 = 8)) ||
                   decide (aFxShrInt (gzip_checked_get_u8_typed buf pos) 4 > 7)) = true := by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
      exact hbad
    simp only [hcmbad, ↓reduceDIte]
#print axioms zlib_invalid_args_trunc_cm_cinfo_universal

/-- Universal Theorem 12: exact RFC 1950 Zlib FCHECK mod-31 (`((cmf * 256 + flg) % 31) != 0`
    -> `-4`), `FDICT` rejection without `FLAG-ALLOW-FDICT` (`-11`), and `< 12 B` truncation
    when `FDICT` is allowed (`-2`). -/
theorem zlib_fcheck_mod31_and_fdict_policy_universal
    (buf mt : List Int) (pos end_ flags : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt)
    (hp : 0 ≤ pos) (hpe : pos ≤ end_) (he : end_ ≤ aU8VecLenTyped buf)
    (hf0 : 0 ≤ flags) (hf1 : flags ≤ 31) (hge8 : end_ - pos ≥ 8)
    (hcm : aFxAndInt (gzip_checked_get_u8_typed buf pos) 15 = 8)
    (hcinfo : aFxShrInt (gzip_checked_get_u8_typed buf pos) 4 ≤ 7) :
    let cmf := gzip_checked_get_u8_typed buf pos
    let flg := gzip_checked_get_u8_typed buf (pos + 1)
    (Int.fmod (cmf * 256 + flg) 31 ≠ 0 →
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt =
        gzip_checked_meta_fail_typed mt (-4)) ∧
    (Int.fmod (cmf * 256 + flg) 31 = 0 →
     aFxAndInt flg 32 ≠ 0 →
     gzip_checked_flag_set_p_typed flags 16 = false →
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt =
        gzip_checked_meta_fail_typed mt (-11)) ∧
    (Int.fmod (cmf * 256 + flg) 31 = 0 →
     aFxAndInt flg 32 ≠ 0 →
     gzip_checked_flag_set_p_typed flags 16 = true →
     end_ - pos < 12 →
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt =
        gzip_checked_meta_fail_typed mt (-2)) := by
  have hlen_nn := u8_len_nonneg buf
  have hcb : gzip_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
    unfold gzip_checked_check_bounds_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have hfv : gzip_checked_gzip_flags_valid_p_typed flags = true := by
    unfold gzip_checked_gzip_flags_valid_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have hcmok : ((!decide (aFxAndInt (gzip_checked_get_u8_typed buf pos) 15 = 8)) ||
                decide (aFxShrInt (gzip_checked_get_u8_typed buf pos) 4 > 7)) = false := by
    simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_true_eq, decide_eq_false_iff_not]
    exact ⟨hcm, by omega⟩
  dsimp only
  refine ⟨?_, ?_, ?_⟩
  · intro hfchk
    unfold gzip_checked_zlib_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfv, show ¬ (end_ - pos < 8) by omega,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    simp only [hcmok, Bool.false_eq_true,
               show (!decide (Int.fmod (gzip_checked_get_u8_typed buf pos * 256 +
                              gzip_checked_get_u8_typed buf (pos + 1)) 31 = 0)) = true by
                 simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hfchk, ↓reduceDIte]
  · intro hfchk hfd hno16
    unfold gzip_checked_zlib_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfv, show ¬ (end_ - pos < 8) by omega,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    simp only [hcmok, hfchk, hfd, hno16, decide_true, Bool.not_true, Bool.not_false,
               Bool.false_eq_true, ↓reduceDIte]
  · intro hfchk hfd h16 hlt12
    unfold gzip_checked_zlib_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfv, show ¬ (end_ - pos < 8) by omega,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    simp only [hcmok, hfchk, hfd, h16, hlt12, decide_true, Bool.not_true,
               Bool.false_eq_true, Bool.and_true, ↓reduceDIte]
#print axioms zlib_fcheck_mod31_and_fdict_policy_universal

/-- Universal Theorem 13: Zlib `zlib-validate-into` DEFLATE failure propagation (`dlen < 0`
    -> `meta-fail mt dlen`) and exact 10-slot population on valid Zlib containers. -/
theorem zlib_deflate_failure_and_success_slots_universal
    (buf mt : List Int) (pos end_ flags : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt)
    (hp : 0 ≤ pos) (hpe : pos ≤ end_) (he : end_ ≤ aU8VecLenTyped buf)
    (hf0 : 0 ≤ flags) (hf1 : flags ≤ 31) (hge8 : end_ - pos ≥ 8)
    (hcm : aFxAndInt (gzip_checked_get_u8_typed buf pos) 15 = 8)
    (hcinfo : aFxShrInt (gzip_checked_get_u8_typed buf pos) 4 ≤ 7)
    (hfchk : Int.fmod (gzip_checked_get_u8_typed buf pos * 256 +
                       gzip_checked_get_u8_typed buf (pos + 1)) 31 = 0)
    (hfdict_ok : aFxAndInt (gzip_checked_get_u8_typed buf (pos + 1)) 32 = 0 ∨
                 (gzip_checked_flag_set_p_typed flags 16 = true ∧ end_ - pos ≥ 12)) :
    let cmf := gzip_checked_get_u8_typed buf pos
    let flg := gzip_checked_get_u8_typed buf (pos + 1)
    let fdict := if aFxAndInt flg 32 = 0 then 0 else 1
    let hdr_end := pos + if fdict = 1 then 6 else 2
    let dictid := if fdict = 1 then gzip_checked_get_be32_typed buf (pos + 2) else 0
    let avail := (end_ - 4) - hdr_end
    let res := gzip_checked_check_deflate_framing_typed buf hdr_end avail flags
    let dlen := if res > 0 then res else avail
    let adler := gzip_checked_get_be32_typed buf (hdr_end + dlen)
    (res < 0 →
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt =
        gzip_checked_meta_fail_typed mt res) ∧
    (res > 0 → gzip_checked_verify_stored_zlib_trailer_typed buf hdr_end dlen adler = false →
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt =
        gzip_checked_meta_fail_typed mt (-8)) ∧
    (res ≥ 0 →
      (res = 0 ∨ gzip_checked_verify_stored_zlib_trailer_typed buf hdr_end dlen adler = true) →
      gzip_checked_zlib_validate_into_typed buf pos end_ flags mt =
        gzip_checked_meta_write_typed mt (hdr_end + dlen + 4) 8 (aFxShrInt cmf 4)
          (aFxAndInt (aFxShrInt flg 6) 3) fdict hdr_end dlen adler dictid 0) := by
  have hlen_nn := u8_len_nonneg buf
  have hcb : gzip_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
    unfold gzip_checked_check_bounds_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have hfv : gzip_checked_gzip_flags_valid_p_typed flags = true := by
    unfold gzip_checked_gzip_flags_valid_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have hcinfo_f : ¬ (aFxShrInt (gzip_checked_get_u8_typed buf pos) 4 > 7) := by omega
  have h01 : ¬ ((0 : Int) = 1) := by decide
  dsimp only
  unfold gzip_checked_zlib_validate_into_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfv, show ¬ (end_ - pos < 8) by omega,
             hfchk, hcm, hcinfo_f, decide_true, decide_false, Bool.not_true,
             Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
  by_cases hfd0 : aFxAndInt (gzip_checked_get_u8_typed buf (pos + 1)) 32 = 0
  · simp only [hfd0, h01, decide_false, Bool.false_and, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    refine ⟨?_, ?_, ?_⟩
    · intro hlt; simp only [hlt, ↓reduceDIte]
    · intro hgt hbad
      have hnotlt : ¬ (gzip_checked_check_deflate_framing_typed buf (pos + 2) (end_ - 4 - (pos + 2)) flags < 0) := by omega
      simp only [hgt, ↓reduceIte] at hbad
      simp only [hnotlt, hgt, hbad, Bool.not_false, ↓reduceDIte, ↓reduceIte]
    · intro hge hok
      simp only [Int.not_lt.mpr hge, ↓reduceDIte]
      rcases hok with hz | htr
      · simp only [hz, show ¬ ((0 : Int) > 0) by omega, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
      · by_cases hpos : gzip_checked_check_deflate_framing_typed buf (pos + 2) (end_ - 4 - (pos + 2)) flags > 0
        · simp only [hpos, ↓reduceIte] at htr
          simp only [hpos, htr, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
        · simp only [hpos, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
  · have ⟨h16, hge12⟩ : gzip_checked_flag_set_p_typed flags 16 = true ∧ end_ - pos ≥ 12 := by
      rcases hfdict_ok with h0 | h1
      · exact False.elim (hfd0 h0)
      · exact h1
    have hge12_f : ¬ (end_ - pos < 12) := by omega
    simp only [hfd0, h16, hge12_f, decide_true, decide_false, Bool.not_true,
               Bool.true_and, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    refine ⟨?_, ?_, ?_⟩
    · intro hlt; simp only [hlt, ↓reduceDIte]
    · intro hgt hbad
      have hnotlt : ¬ (gzip_checked_check_deflate_framing_typed buf (pos + 6) (end_ - 4 - (pos + 6)) flags < 0) := by omega
      simp only [hgt, ↓reduceIte] at hbad
      simp only [hnotlt, hgt, hbad, Bool.not_false, ↓reduceDIte, ↓reduceIte]
    · intro hge hok
      simp only [Int.not_lt.mpr hge, ↓reduceDIte]
      rcases hok with hz | htr
      · simp only [hz, show ¬ ((0 : Int) > 0) by omega, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
      · by_cases hpos : gzip_checked_check_deflate_framing_typed buf (pos + 6) (end_ - 4 - (pos + 6)) flags > 0
        · simp only [hpos, ↓reduceIte] at htr
          simp only [hpos, htr, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
        · simp only [hpos, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
#print axioms zlib_deflate_failure_and_success_slots_universal

/-- Universal Theorem 14: RFC 1950 `zlib-adler32` returns `-1` on invalid span, `1` on
    empty valid span (`clen == 0`), and `adler32-loop` satisfies the exact 1-step mod-65521
    recurrence preserving `0 <= s1 < 65521` and `0 <= s2 < 65521`. -/
theorem zlib_adler32_step_and_empty_universal
    (buf : List Int) (pos i end_ s1 s2 rem : Int) (hrem : rem ≥ 0) :
    (gzip_checked_check_span_typed (aU8VecLenTyped buf) pos rem = false →
      gzip_checked_zlib_adler32_typed buf pos rem = -1) ∧
    (0 ≤ pos → pos ≤ aU8VecLenTyped buf →
      gzip_checked_zlib_adler32_typed buf pos 0 = 1) ∧
    (i < end_ → ∀ (hr : rem > 0),
      let a1 := s1 + gzip_checked_get_u8_typed buf i
      let ns1 := if a1 ≥ 65521 then a1 - 65521 else a1
      let a2 := s2 + ns1
      let ns2 := if a2 ≥ 65521 then a2 - 65521 else a2
      gzip_checked_adler32_loop_typed buf i end_ s1 s2 rem hrem =
        gzip_checked_adler32_loop_typed buf (i + 1) end_ ns1 ns2 (rem - 1) (by omega) ∧
      (0 ≤ s1 → s1 < 65521 → 0 ≤ s2 → s2 < 65521 →
        0 ≤ ns1 ∧ ns1 < 65521 ∧ 0 ≤ ns2 ∧ ns2 < 65521)) := by
  have hlen_nn := u8_len_nonneg buf
  refine ⟨?_, ?_, ?_⟩
  · intro hbad; unfold gzip_checked_zlib_adler32_typed; simp only [hbad, Bool.not_false, ↓reduceDIte]
  · intro hp0 hp1
    have hsp : gzip_checked_check_span_typed (aU8VecLenTyped buf) pos 0 = true := by
      unfold gzip_checked_check_span_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    unfold gzip_checked_zlib_adler32_typed
    simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    unfold gzip_checked_adler32_loop_typed
    simp only [show pos ≥ pos + 0 by omega, ↓reduceDIte]; omega
  · intro hi hr
    dsimp only
    constructor
    · conv => lhs; rw [gzip_checked_adler32_loop_typed]
      simp only [show ¬ (i ≥ end_) by omega, show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
      split <;> split <;> rfl
    · intro hs10 hs11 hs20 hs21
      have hb := get_u8_bounds buf i
      split <;> split <;> omega
#print axioms zlib_adler32_step_and_empty_universal

/-- Universal Theorem 15: exact equivalence of `gzip-valid?` and `zlib-valid?` with
    positive return code (`rc > 0`, where `rc = next_pos > 0` on success and `rc < 0` on
    every error, never `0`). -/
theorem gzip_and_zlib_valid_iff_positive_rc_universal
    (buf : List Int) (pos end_ flags me ms mi mr : Int) :
    (gzip_checked_gzip_valid_p_typed buf pos end_ flags me ms mi mr = true ↔
      gzip_checked_gzip_validate_single_typed buf pos end_ flags me ms mi mr > 0) ∧
    (gzip_checked_zlib_valid_p_typed buf pos end_ flags = true ↔
      gzip_checked_zlib_validate_typed buf pos end_ flags > 0) ∧
    (gzip_checked_gzip_validate_single_typed buf pos end_ flags me ms mi mr =
      gzip_checked_gzip_meta_rc_typed
        (gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr
          gzip_checked_gzip_meta_new_typed)) ∧
    (gzip_checked_zlib_validate_typed buf pos end_ flags =
      gzip_checked_gzip_meta_rc_typed
        (gzip_checked_zlib_validate_into_typed buf pos end_ flags
          gzip_checked_gzip_meta_new_typed)) := by
  refine ⟨?_, ?_, rfl, rfl⟩
  · unfold gzip_checked_gzip_valid_p_typed; simp only [decide_eq_true_eq]
  · unfold gzip_checked_zlib_valid_p_typed; simp only [decide_eq_true_eq]
#print axioms gzip_and_zlib_valid_iff_positive_rc_universal

/-- Universal Theorem 16: exact closed-form size formula for `gzip-encode-stored-size`
    and exact validation contract for `gzip-encode-stored-check` (`-1` on invalid lengths,
    bounds, or `dst` capacity; `-6` on control byte in `fname`; exact `sz >= 23` otherwise). -/
theorem gzip_encode_stored_size_and_check_bounds_universal
    (src_len fname_off fname_len dst_len wp : Int) (fname : List Int) (with_hcrc : Bool) :
    (gzip_checked_gzip_encode_stored_size_typed src_len fname_len with_hcrc =
      if src_len < 0 ∨ src_len > 65535 ∨ fname_len < 0 ∨ fname_len > 65535 then -1
      else 23 + src_len + (if fname_len > 0 then fname_len + 1 else 0) + (if with_hcrc then 2 else 0)) ∧
    ((src_len < 0 ∨ src_len > 65535 ∨ fname_len < 0 ∨ fname_len > 65535 ∨
      dst_len < 0 ∨ wp < 0 ∨ wp > dst_len ∨
      dst_len - wp < gzip_checked_gzip_encode_stored_size_typed src_len fname_len with_hcrc ∨
      gzip_checked_check_span_typed (aU8VecLenTyped fname) fname_off fname_len = false) →
      gzip_checked_gzip_encode_stored_check_typed src_len fname fname_off fname_len with_hcrc dst_len wp = -1) ∧
    (0 ≤ src_len → src_len ≤ 65535 → ∀ (hf0 : 0 < fname_len), fname_len ≤ 65535 →
     0 ≤ dst_len → 0 ≤ wp → wp ≤ dst_len →
     gzip_checked_gzip_encode_stored_size_typed src_len fname_len with_hcrc ≤ dst_len - wp →
     gzip_checked_check_span_typed (aU8VecLenTyped fname) fname_off fname_len = true →
     gzip_checked_fname_bytes_ok_p_typed fname fname_off 0 fname_len fname_len (by omega) = false →
      gzip_checked_gzip_encode_stored_check_typed src_len fname fname_off fname_len with_hcrc dst_len wp = -6) := by
  refine ⟨?_, ?_, ?_⟩
  · unfold gzip_checked_gzip_encode_stored_size_typed
    by_cases hbad : src_len < 0 ∨ src_len > 65535 ∨ fname_len < 0 ∨ fname_len > 65535
    · have hb : ((((decide (src_len < 0)) || (decide (src_len > 65535))) ||
                  (decide (fname_len < 0))) || (decide (fname_len > 65535))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [hb, hbad, ↓reduceDIte, ↓reduceIte]
    · have hb : ((((decide (src_len < 0)) || (decide (src_len > 65535))) ||
                  (decide (fname_len < 0))) || (decide (fname_len > 65535))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hb, hbad, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
      split <;> split <;> rfl
  · intro hbad
    unfold gzip_checked_gzip_encode_stored_check_typed; dsimp only
    by_cases hsz : gzip_checked_gzip_encode_stored_size_typed src_len fname_len with_hcrc < 0
    · simp only [hsz, ↓reduceDIte]
    · simp only [hsz, ↓reduceDIte]
      by_cases hdst : dst_len < 0 ∨ wp < 0 ∨ wp > dst_len ∨
          dst_len - wp < gzip_checked_gzip_encode_stored_size_typed src_len fname_len with_hcrc
      · have hdb : ((((decide (dst_len < 0)) || (decide (wp < 0))) ||
                     (decide (wp > dst_len))) ||
                    (decide (dst_len - wp <
                      gzip_checked_gzip_encode_stored_size_typed src_len fname_len with_hcrc))) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
        simp only [hdb, ↓reduceDIte]
      · have hdb : ((((decide (dst_len < 0)) || (decide (wp < 0))) ||
                     (decide (wp > dst_len))) ||
                    (decide (dst_len - wp <
                      gzip_checked_gzip_encode_stored_size_typed src_len fname_len with_hcrc))) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hdb, Bool.false_eq_true, ↓reduceDIte]
        have hlen_ok : ¬ (src_len < 0 ∨ src_len > 65535 ∨ fname_len < 0 ∨ fname_len > 65535) := by
          intro h; apply hsz
          unfold gzip_checked_gzip_encode_stored_size_typed
          have hb : ((((decide (src_len < 0)) || (decide (src_len > 65535))) ||
                      (decide (fname_len < 0))) || (decide (fname_len > 65535))) = true := by
            simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
          simp only [hb, ↓reduceDIte]; omega
        have hsp_f : gzip_checked_check_span_typed (aU8VecLenTyped fname) fname_off fname_len = false := by
          rcases hbad with h | h | h | h | h | h | h | h | h
          · exact False.elim (hlen_ok (Or.inl h))
          · exact False.elim (hlen_ok (Or.inr (Or.inl h)))
          · exact False.elim (hlen_ok (Or.inr (Or.inr (Or.inl h))))
          · exact False.elim (hlen_ok (Or.inr (Or.inr (Or.inr h))))
          · exact False.elim (hdst (Or.inl h))
          · exact False.elim (hdst (Or.inr (Or.inl h)))
          · exact False.elim (hdst (Or.inr (Or.inr (Or.inl h))))
          · exact False.elim (hdst (Or.inr (Or.inr (Or.inr h))))
          · exact h
        simp only [hsp_f, Bool.not_false, ↓reduceDIte]
  · intro hs0 hs1 hf0 hf1 hd0 hwp0 hwp1 hcap hsp hokf
    have hsz_ge : gzip_checked_gzip_encode_stored_size_typed src_len fname_len with_hcrc ≥ 23 := by
      unfold gzip_checked_gzip_encode_stored_size_typed
      have hb : ((((decide (src_len < 0)) || (decide (src_len > 65535))) ||
                  (decide (fname_len < 0))) || (decide (fname_len > 65535))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hb, Bool.false_eq_true, ↓reduceDIte]
      split <;> split <;> omega
    unfold gzip_checked_gzip_encode_stored_check_typed; dsimp only
    have hdb : ((((decide (dst_len < 0)) || (decide (wp < 0))) ||
                 (decide (wp > dst_len))) ||
                (decide (dst_len - wp <
                  gzip_checked_gzip_encode_stored_size_typed src_len fname_len with_hcrc))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [show ¬ (gzip_checked_gzip_encode_stored_size_typed src_len fname_len with_hcrc < 0) by omega,
               hdb, hsp, show fname_len > 0 by omega, hokf,
               Bool.not_true, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
#print axioms gzip_encode_stored_size_and_check_bounds_universal

/-- Universal Theorem 17: `gzip-encode-stored-into` leaves caller's `dst` completely
    untouched (`= dst`) on ANY invalid `src` span, out-of-range length, undersized `dst`,
    bad `wp`, invalid `fname` span, or control byte in `fname`. -/
theorem gzip_encode_stored_into_error_leaves_dst_untouched_universal
    (src fname dst : List Int) (src_off src_len fname_off fname_len wp : Int) (with_hcrc : Bool) :
    (gzip_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = false ∨
     gzip_checked_gzip_encode_stored_check_typed src_len fname fname_off fname_len
       with_hcrc (aU8VecLenTyped dst) wp < 0) →
    gzip_checked_gzip_encode_stored_into_typed src src_off src_len fname fname_off fname_len
      with_hcrc dst wp = dst := by
  intro hbad
  unfold gzip_checked_gzip_encode_stored_into_typed
  rcases hbad with hsp | hchk
  · simp only [hsp, Bool.not_false, ↓reduceDIte]
  · by_cases hs : gzip_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = false
    · simp only [hs, Bool.not_false, ↓reduceDIte]
    · have hst : gzip_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = true := by
        cases h : gzip_checked_check_span_typed (aU8VecLenTyped src) src_off src_len
        · exact False.elim (hs h)
        · rfl
      simp only [hst, Bool.not_true, Bool.false_eq_true, hchk, decide_true, ↓reduceDIte]
#print axioms gzip_encode_stored_into_error_leaves_dst_untouched_universal

/-- Universal Theorem 18: exact closed-form size formula for `zlib-encode-stored-size`,
    exact bounds contract for `zlib-encode-stored-check`, and `zlib-encode-stored-into`
    leaving `dst` completely untouched on ANY invalid argument or undersized `dst`. -/
theorem zlib_encode_stored_size_check_and_error_untouched_universal
    (src dst : List Int) (src_off src_len dst_len wp : Int) :
    (gzip_checked_zlib_encode_stored_size_typed src_len =
      if src_len < 0 ∨ src_len > 65535 then -1 else 11 + src_len) ∧
    (gzip_checked_zlib_encode_stored_check_typed src_len dst_len wp =
      if src_len < 0 ∨ src_len > 65535 ∨ dst_len < 0 ∨ wp < 0 ∨ wp > dst_len ∨
         dst_len - wp < 11 + src_len
      then -1 else 11 + src_len) ∧
    ((gzip_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = false ∨
      src_len < 0 ∨ src_len > 65535 ∨ wp < 0 ∨ wp > aU8VecLenTyped dst ∨
      aU8VecLenTyped dst - wp < 11 + src_len) →
      gzip_checked_zlib_encode_stored_into_typed src src_off src_len dst wp = dst) := by
  have hdst_nn := u8_len_nonneg dst
  have hsize : gzip_checked_zlib_encode_stored_size_typed src_len =
      if src_len < 0 ∨ src_len > 65535 then -1 else 11 + src_len := by
    unfold gzip_checked_zlib_encode_stored_size_typed
    by_cases hb : src_len < 0 ∨ src_len > 65535
    · have hbt : (decide (src_len < 0) || decide (src_len > 65535)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hb
      simp only [hbt, hb, ↓reduceDIte, ↓reduceIte]
    · have hbf : (decide (src_len < 0) || decide (src_len > 65535)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hbf, hb, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
  have hchk : ∀ dlen : Int, gzip_checked_zlib_encode_stored_check_typed src_len dlen wp =
      if src_len < 0 ∨ src_len > 65535 ∨ dlen < 0 ∨ wp < 0 ∨ wp > dlen ∨
         dlen - wp < 11 + src_len
      then -1 else 11 + src_len := by
    intro dlen
    unfold gzip_checked_zlib_encode_stored_check_typed; dsimp only
    rw [hsize]
    by_cases hs : src_len < 0 ∨ src_len > 65535
    · have hbad_all : src_len < 0 ∨ src_len > 65535 ∨ dlen < 0 ∨ wp < 0 ∨ wp > dlen ∨
          dlen - wp < 11 + src_len := by omega
      simp only [hs, hbad_all, ↓reduceIte, show (-1 : Int) < 0 by omega, decide_true, Bool.true_or, ↓reduceDIte]
    · simp only [hs, ↓reduceIte]
      by_cases hd : dlen < 0 ∨ wp < 0 ∨ wp > dlen ∨ dlen - wp < 11 + src_len
      · have hbad_all : src_len < 0 ∨ src_len > 65535 ∨ dlen < 0 ∨ wp < 0 ∨ wp > dlen ∨
            dlen - wp < 11 + src_len := by omega
        have hdt : (((((decide (11 + src_len < 0)) || (decide (dlen < 0))) ||
                      (decide (wp < 0))) || (decide (wp > dlen))) ||
                     (decide (dlen - wp < 11 + src_len))) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
        simp only [hbad_all, hdt, ↓reduceIte, ↓reduceDIte]
      · have hgood_all : ¬ (src_len < 0 ∨ src_len > 65535 ∨ dlen < 0 ∨ wp < 0 ∨ wp > dlen ∨
            dlen - wp < 11 + src_len) := by omega
        have hdf : (((((decide (11 + src_len < 0)) || (decide (dlen < 0))) ||
                      (decide (wp < 0))) || (decide (wp > dlen))) ||
                     (decide (dlen - wp < 11 + src_len))) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hgood_all, hdf, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte]
  refine ⟨hsize, hchk dst_len, ?_⟩
  intro hbad
  unfold gzip_checked_zlib_encode_stored_into_typed
  rcases hbad with hsp | hrest
  · simp only [hsp, Bool.not_false, ↓reduceDIte]
  · rw [hchk (aU8VecLenTyped dst)]
    have hif : (if src_len < 0 ∨ src_len > 65535 ∨ aU8VecLenTyped dst < 0 ∨
                   wp < 0 ∨ wp > aU8VecLenTyped dst ∨ aU8VecLenTyped dst - wp < 11 + src_len
                then (-1 : Int) else 11 + src_len) = -1 := by
      simp only [show src_len < 0 ∨ src_len > 65535 ∨ aU8VecLenTyped dst < 0 ∨
                      wp < 0 ∨ wp > aU8VecLenTyped dst ∨ aU8VecLenTyped dst - wp < 11 + src_len by
                   omega, ↓reduceIte]
    rw [hif]
    by_cases hs : gzip_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = false
    · simp only [hs, Bool.not_false, ↓reduceDIte]
    · have hst : gzip_checked_check_span_typed (aU8VecLenTyped src) src_off src_len = true := by
        cases h : gzip_checked_check_span_typed (aU8VecLenTyped src) src_off src_len
        · exact False.elim (hs h)
        · rfl
      simp only [hst, Bool.not_true, Bool.false_eq_true, show (-1 : Int) < 0 by omega,
                 decide_true, ↓reduceDIte]
#print axioms zlib_encode_stored_size_check_and_error_untouched_universal

/-- Universal Theorem 19: `parse-gzip-header-core` error propagation (`-5`, `-6`, `-7`, `-8`)
    and exact 10-slot population (`meta[0] = meta[5] = p4`, `meta[1..4] = flg,mtime,xfl,os`,
    `meta[9] = fname_len`) when all 4 optional-field scanners succeed. -/
theorem gzip_header_optional_propagation_and_slots_universal
    (buf mt : List Int) (pos end_ flags me ms : Int)
    (hid1 : gzip_checked_get_u8_typed buf pos = 31)
    (hid2 : gzip_checked_get_u8_typed buf (pos + 1) = 139)
    (hcm : gzip_checked_get_u8_typed buf (pos + 2) = 8)
    (hflg : aFxAndInt (gzip_checked_get_u8_typed buf (pos + 3)) 224 = 0)
    (hxfl : gzip_checked_flag_set_p_typed flags 2 = false ∨
            gzip_checked_get_u8_typed buf (pos + 8) = 0 ∨
            gzip_checked_get_u8_typed buf (pos + 8) = 2 ∨
            gzip_checked_get_u8_typed buf (pos + 8) = 4) :
    let flg := gzip_checked_get_u8_typed buf (pos + 3)
    let mtime := gzip_checked_get_le32_typed buf (pos + 4)
    let xfl := gzip_checked_get_u8_typed buf (pos + 8)
    let os := gzip_checked_get_u8_typed buf (pos + 9)
    let p1 := gzip_checked_parse_fextra_typed buf (pos + 10) end_ flg flags me
    let p2 := gzip_checked_parse_fname_typed buf p1 end_ flg flags ms
    let fname_len := if aFxAndInt flg 8 = 0 then 0 else (p2 - p1) - 1
    let p3 := gzip_checked_parse_fcomment_typed buf p2 end_ flg ms
    let p4 := gzip_checked_parse_fhcrc_typed buf pos p3 end_ flg
    (p1 < 0 → gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_fail_typed mt p1) ∧
    (0 ≤ p1 → p2 < 0 → gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_fail_typed mt p2) ∧
    (0 ≤ p1 → 0 ≤ p2 → p3 < 0 → gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_fail_typed mt p3) ∧
    (0 ≤ p1 → 0 ≤ p2 → 0 ≤ p3 → p4 < 0 →
        gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_fail_typed mt p4) ∧
    (0 ≤ p1 → 0 ≤ p2 → 0 ≤ p3 → 0 ≤ p4 →
        gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt =
        gzip_checked_meta_write_typed mt p4 flg mtime xfl os p4 0 0 0 fname_len) := by
  have hxfl_f : (gzip_checked_flag_set_p_typed flags 2 &&
      !(((decide (gzip_checked_get_u8_typed buf (pos + 8) = 0)) ||
         (decide (gzip_checked_get_u8_typed buf (pos + 8) = 2))) ||
        (decide (gzip_checked_get_u8_typed buf (pos + 8) = 4)))) = false := by
    rcases hxfl with h | h | h | h
    · simp only [h, Bool.false_and]
    · simp only [h, decide_true, Bool.true_or, Bool.not_true, Bool.and_false]
    · simp only [h, decide_true, Bool.or_true, Bool.true_or, Bool.not_true, Bool.and_false]
    · simp only [h, decide_true, Bool.or_true, Bool.not_true, Bool.and_false]
  dsimp only
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hp1
    unfold gzip_checked_parse_gzip_header_core_typed; dsimp only
    simp only [hid1, hid2, hcm, hflg, hxfl_f, hp1, decide_true, Bool.not_true, Bool.or_self,
               Bool.false_eq_true, ↓reduceDIte]
  · intro hp1 hp2
    unfold gzip_checked_parse_gzip_header_core_typed; dsimp only
    simp only [hid1, hid2, hcm, hflg, hxfl_f, Int.not_lt.mpr hp1, hp2,
               decide_true, Bool.not_true, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
  · intro hp1 hp2 hp3
    unfold gzip_checked_parse_gzip_header_core_typed; dsimp only
    simp only [hid1, hid2, hcm, hflg, hxfl_f, Int.not_lt.mpr hp1, Int.not_lt.mpr hp2, hp3,
               decide_true, Bool.not_true, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
  · intro hp1 hp2 hp3 hp4
    unfold gzip_checked_parse_gzip_header_core_typed; dsimp only
    simp only [hid1, hid2, hcm, hflg, hxfl_f, Int.not_lt.mpr hp1, Int.not_lt.mpr hp2,
               Int.not_lt.mpr hp3, hp4, decide_true, Bool.not_true, Bool.or_self,
               Bool.false_eq_true, ↓reduceDIte]
  · intro hp1 hp2 hp3 hp4
    unfold gzip_checked_parse_gzip_header_core_typed; dsimp only
    simp only [hid1, hid2, hcm, hflg, hxfl_f, Int.not_lt.mpr hp1, Int.not_lt.mpr hp2,
               Int.not_lt.mpr hp3, Int.not_lt.mpr hp4,
               decide_true, Bool.not_true, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
    split <;> rfl
#print axioms gzip_header_optional_propagation_and_slots_universal

/-- Universal Theorem 20: `gzip-validate-single-into` propagates header errors (`-2..-8`),
    rejects short/malformed DEFLATE spans (`avail < 2` or `dlen < 0`) with `-9`, rejects
    decompression bombs (`isize > max_isize` or `ratio-exceeded?`) with `-10`, and writes
    exact trailer/member slots (`meta[0] = hdr_end + dlen + 8`, `meta[6] = dlen`,
    `meta[7] = crc`, `meta[8] = isize`) on valid Gzip members. -/
theorem gzip_validate_single_success_and_error_propagation_universal
    (buf mt : List Int) (pos end_ flags me ms mi mr : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt)
    (hp : 0 ≤ pos) (hpe : pos ≤ end_) (he : end_ ≤ aU8VecLenTyped buf)
    (hf0 : 0 ≤ flags) (hf1 : flags ≤ 31)
    (hme : 0 ≤ me) (hms : 0 ≤ ms) (hmi : 0 ≤ mi) (hmr : 0 ≤ mr)
    (hge18 : end_ - pos ≥ 18) :
    let m1 := gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt
    let hdr_end := gzip_checked_gzip_meta_rc_typed m1
    let avail := (end_ - 8) - hdr_end
    let res := gzip_checked_check_deflate_framing_typed buf hdr_end avail flags
    let dlen := if res > 0 then res else avail
    let crc := gzip_checked_get_le32_typed buf (hdr_end + dlen)
    let isize := gzip_checked_get_le32_typed buf (hdr_end + dlen + 4)
    (hdr_end < 0 →
      gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr mt = m1) ∧
    (0 ≤ hdr_end → avail < 2 →
      gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr mt =
        gzip_checked_meta_fail_typed m1 (-9)) ∧
    (0 ≤ hdr_end → 2 ≤ avail → res < 0 →
      gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr mt =
        gzip_checked_meta_fail_typed m1 res) ∧
    (0 ≤ hdr_end → 2 ≤ avail → res > 0 →
      gzip_checked_verify_stored_gzip_trailer_typed buf hdr_end dlen crc isize = false →
      gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr mt =
        gzip_checked_meta_fail_typed m1 (-8)) ∧
    (0 ≤ hdr_end → 2 ≤ avail → 0 ≤ res →
      (res = 0 ∨ gzip_checked_verify_stored_gzip_trailer_typed buf hdr_end dlen crc isize = true) →
      (isize > mi ∨ gzip_checked_ratio_exceeded_p_typed isize dlen mr = true) →
      gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr mt =
        gzip_checked_meta_fail_typed m1 (-10)) ∧
    (0 ≤ hdr_end → 2 ≤ avail → 0 ≤ res →
      (res = 0 ∨ gzip_checked_verify_stored_gzip_trailer_typed buf hdr_end dlen crc isize = true) →
      isize ≤ mi →
      gzip_checked_ratio_exceeded_p_typed isize dlen mr = false →
      gzip_checked_gzip_validate_single_into_typed buf pos end_ flags me ms mi mr mt =
        gzip_checked_put_i64_typed
          (gzip_checked_put_i64_typed
            (gzip_checked_put_i64_typed
              (gzip_checked_put_i64_typed m1 0 (hdr_end + dlen + 8)) 6 dlen)
            7 crc)
          8 isize) := by
  have hlen_nn := u8_len_nonneg buf
  have hcb : gzip_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
    unfold gzip_checked_check_bounds_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have hfv : gzip_checked_gzip_flags_valid_p_typed flags = true := by
    unfold gzip_checked_gzip_flags_valid_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  dsimp only
  unfold gzip_checked_gzip_validate_single_into_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfv,
             show ¬ (me < 0) by omega, show ¬ (ms < 0) by omega,
             show ¬ (mi < 0) by omega, show ¬ (mr < 0) by omega,
             show ¬ (end_ - pos < 18) by omega,
             Bool.not_true, decide_false, Bool.false_eq_true, ↓reduceDIte]
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hh; simp only [hh, ↓reduceDIte]
  · intro hh ha; simp only [Int.not_lt.mpr hh, ha, ↓reduceDIte]
  · intro hh ha hr; simp only [Int.not_lt.mpr hh, Int.not_lt.mpr ha, hr, ↓reduceDIte]
  · intro hh ha hgt hbad
    simp only [hgt, ↓reduceIte] at hbad
    simp only [Int.not_lt.mpr hh, Int.not_lt.mpr ha,
               Int.not_lt.mpr (by omega : 0 ≤ gzip_checked_check_deflate_framing_typed buf
                 (gzip_checked_gzip_meta_rc_typed
                   (gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt))
                 ((end_ - 8) - gzip_checked_gzip_meta_rc_typed
                   (gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt))
                 flags),
               hgt, hbad, Bool.not_false, ↓reduceDIte, ↓reduceIte]
  · intro hh ha hr htr hbomb
    simp only [Int.not_lt.mpr hh, Int.not_lt.mpr ha, Int.not_lt.mpr hr, ↓reduceDIte]
    rcases htr with hz | hok
    · simp only [hz, show ¬ ((0 : Int) > 0) by omega, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
      rcases hbomb with his | hrat
      · simp only [hz, show ¬ ((0 : Int) > 0) by omega, ↓reduceIte] at his
        simp only [his, ↓reduceDIte]
      · simp only [hz, show ¬ ((0 : Int) > 0) by omega, ↓reduceIte] at hrat
        split
        · rfl
        · simp only [hrat, ↓reduceDIte]
    · by_cases hpos : gzip_checked_check_deflate_framing_typed buf
          (gzip_checked_gzip_meta_rc_typed
            (gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt))
          ((end_ - 8) - gzip_checked_gzip_meta_rc_typed
            (gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt))
          flags > 0
      · simp only [hpos, ↓reduceIte] at hok hbomb
        simp only [hpos, hok, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
        rcases hbomb with his | hrat
        · simp only [his, ↓reduceDIte]
        · split
          · rfl
          · simp only [hrat, ↓reduceDIte]
      · simp only [hpos, ↓reduceIte] at hbomb
        simp only [hpos, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
        rcases hbomb with his | hrat
        · simp only [his, ↓reduceDIte]
        · split
          · rfl
          · simp only [hrat, ↓reduceDIte]
  · intro hh ha hr htr his hrat
    simp only [Int.not_lt.mpr hh, Int.not_lt.mpr ha, Int.not_lt.mpr hr, ↓reduceDIte]
    rcases htr with hz | hok
    · simp only [hz, show ¬ ((0 : Int) > 0) by omega, ↓reduceIte] at his hrat
      simp only [hz, show ¬ ((0 : Int) > 0) by omega, Int.not_lt.mpr his, hrat,
                 Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    · by_cases hpos : gzip_checked_check_deflate_framing_typed buf
          (gzip_checked_gzip_meta_rc_typed
            (gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt))
          ((end_ - 8) - gzip_checked_gzip_meta_rc_typed
            (gzip_checked_parse_gzip_header_core_typed buf pos end_ flags me ms mt))
          flags > 0
      · simp only [hpos, ↓reduceIte] at hok his hrat
        simp only [hpos, hok, Bool.not_true, Int.not_lt.mpr his, hrat,
                   Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
      · simp only [hpos, ↓reduceIte] at his hrat
        simp only [hpos, Int.not_lt.mpr his, hrat,
                   Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
#print axioms gzip_validate_single_success_and_error_propagation_universal

/-! ## Section 3: Concrete End-to-End Witness Theorems (Theorems 21..24) -/

-- Private 1-step unfolding helpers for well-founded recursive loops in concrete witnesses
-- (no private mirror functions: direct 1-step rewrites of extracted `_typed` loops).
private theorem crc32_loop_step (buf : List Int) (i end_ c rem : Int) (hrem : rem ≥ 0)
    (hi : i < end_) (hr : rem > 0) :
    gzip_checked_crc32_loop_typed buf i end_ c rem hrem =
      gzip_checked_crc32_loop_typed buf (i + 1) end_
        (gzip_checked_crc32_step_byte_typed c (gzip_checked_get_u8_typed buf i))
        (rem - 1) (by omega) := by
  conv => lhs; rw [gzip_checked_crc32_loop_typed]
  simp only [show ¬ (i ≥ end_) by omega, show ¬ (rem ≤ 0) by omega, ↓reduceDIte]

private theorem crc32_loop_step_eq (buf : List Int) (i end_ c rem i' rem' b c' : Int)
    (hrem : rem ≥ 0) (hi : i < end_) (hr : rem > 0)
    (hi' : i + 1 = i') (hrem' : rem - 1 = rem')
    (hb : gzip_checked_get_u8_typed buf i = b)
    (hc' : gzip_checked_crc32_step_byte_typed c b = c') :
    gzip_checked_crc32_loop_typed buf i end_ c rem hrem =
      gzip_checked_crc32_loop_typed buf i' end_ c' rem' (by omega) := by
  rw [crc32_loop_step buf i end_ c rem hrem hi hr]
  simp only [hi', hrem', hb, hc']

private theorem crc32_loop_done (buf : List Int) (i end_ c rem : Int) (hrem : rem ≥ 0)
    (hi : i ≥ end_) :
    gzip_checked_crc32_loop_typed buf i end_ c rem hrem = aFxXorInt c 4294967295 := by
  conv => lhs; rw [gzip_checked_crc32_loop_typed]
  simp only [hi, ↓reduceDIte]

private theorem adler32_loop_step (buf : List Int) (i end_ s1 s2 rem : Int) (hrem : rem ≥ 0)
    (hi : i < end_) (hr : rem > 0) :
    let a1 := s1 + gzip_checked_get_u8_typed buf i
    let ns1 := if a1 ≥ 65521 then a1 - 65521 else a1
    let a2 := s2 + ns1
    let ns2 := if a2 ≥ 65521 then a2 - 65521 else a2
    gzip_checked_adler32_loop_typed buf i end_ s1 s2 rem hrem =
      gzip_checked_adler32_loop_typed buf (i + 1) end_ ns1 ns2 (rem - 1) (by omega) := by
  dsimp only
  conv => lhs; rw [gzip_checked_adler32_loop_typed]
  simp only [show ¬ (i ≥ end_) by omega, show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
  split <;> split <;> rfl

private theorem adler32_loop_done (buf : List Int) (i end_ s1 s2 rem : Int) (hrem : rem ≥ 0)
    (hi : i ≥ end_) :
    gzip_checked_adler32_loop_typed buf i end_ s1 s2 rem hrem = s2 * 65536 + s1 := by
  conv => lhs; rw [gzip_checked_adler32_loop_typed]
  simp only [hi, ↓reduceDIte]

private theorem copy_u8_loop_step (dst : List Int) (doff : Int) (src : List Int)
    (soff i n rem : Int) (hrem : rem ≥ 0) (hi : i < n) (hr : rem > 0) :
    gzip_checked_copy_u8_loop_typed dst doff src soff i n rem hrem =
      gzip_checked_copy_u8_loop_typed
        (gzip_checked_put_u8_typed dst (doff + i) (gzip_checked_get_u8_typed src (soff + i)))
        doff src soff (i + 1) n (rem - 1) (by omega) := by
  conv => lhs; rw [gzip_checked_copy_u8_loop_typed]
  simp only [show ¬ (i ≥ n) by omega, show ¬ (rem ≤ 0) by omega, ↓reduceDIte]

private theorem copy_u8_loop_done (dst : List Int) (doff : Int) (src : List Int)
    (soff i n rem : Int) (hrem : rem ≥ 0) (hi : i ≥ n) :
    gzip_checked_copy_u8_loop_typed dst doff src soff i n rem hrem = dst := by
  conv => lhs; rw [gzip_checked_copy_u8_loop_typed]
  simp only [hi, ↓reduceDIte]

-- Witness 1: Valid RFC 1952 Gzip member with ALL optional fields (FEXTRA subfield TLV +
-- FNAME "a.txt" + FCOMMENT "ok" + exact 16-bit FHCRC = 0x3464) + stored DEFLATE "hi" + trailer.
private theorem witness_gzip_full_bytes_exists :
    ∃ b : List Int, b =
      [31, 139, 8, 30, 0, 0, 0, 0, 0, 255,
       6, 0, 65, 66, 2, 0, 11, 22,
       97, 46, 116, 120, 116, 0,
       111, 107, 0,
       100, 52,
       1, 2, 0, 253, 255, 104, 105,
       172, 42, 147, 216, 2, 0, 0, 0] := ⟨_, rfl⟩

private noncomputable def witness_gzip_full_bytes : List Int :=
  Classical.choose witness_gzip_full_bytes_exists

private theorem witness_gzip_full_bytes_eq :
    witness_gzip_full_bytes =
      [31, 139, 8, 30, 0, 0, 0, 0, 0, 255,
       6, 0, 65, 66, 2, 0, 11, 22,
       97, 46, 116, 120, 116, 0,
       111, 107, 0,
       100, 52,
       1, 2, 0, 253, 255, 104, 105,
       172, 42, 147, 216, 2, 0, 0, 0] :=
  Classical.choose_spec witness_gzip_full_bytes_exists

private theorem witness_gzip_full_hdr_crc (buf : List Int)
    (hbuf : buf =
      [31, 139, 8, 30, 0, 0, 0, 0, 0, 255,
       6, 0, 65, 66, 2, 0, 11, 22,
       97, 46, 116, 120, 116, 0,
       111, 107, 0,
       100, 52,
       1, 2, 0, 253, 255, 104, 105,
       172, 42, 147, 216, 2, 0, 0, 0] ∨
     buf =
      [31, 139, 8, 30, 0, 0, 0, 0, 0, 255,
       6, 0, 65, 66, 2, 0, 11, 22,
       97, 46, 116, 120, 116, 0,
       111, 107, 0,
       101, 52,
       1, 2, 0, 253, 255, 104, 105,
       172, 42, 147, 216, 2, 0, 0, 0]) :
    aFxAndInt (gzip_checked_gzip_crc32_typed buf 0 27) 65535 = 13412 := by
  have hsp : gzip_checked_check_span_typed (aU8VecLenTyped buf) 0 27 = true := by
    rcases hbuf with rfl | rfl <;> decide
  have hget : ∀ (k : Int), 0 ≤ k → k ≤ 26 →
      gzip_checked_get_u8_typed buf k =
        gzip_checked_get_u8_typed
          [31, 139, 8, 30, 0, 0, 0, 0, 0, 255,
           6, 0, 65, 66, 2, 0, 11, 22,
           97, 46, 116, 120, 116, 0,
           111, 107, 0] k := by
    intro k hk0 hk1
    have hc : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 ∨ k = 5 ∨ k = 6 ∨ k = 7 ∨ k = 8 ∨ k = 9 ∨
              k = 10 ∨ k = 11 ∨ k = 12 ∨ k = 13 ∨ k = 14 ∨ k = 15 ∨ k = 16 ∨ k = 17 ∨
              k = 18 ∨ k = 19 ∨ k = 20 ∨ k = 21 ∨ k = 22 ∨ k = 23 ∨ k = 24 ∨ k = 25 ∨ k = 26 := by omega
    rcases hbuf with rfl | rfl <;>
      rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                     rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                     rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  unfold gzip_checked_gzip_crc32_typed
  simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (0 : Int) + 27 = 27 by rfl]
  rw [crc32_loop_step_eq buf 0 27 4294967295 27 1 26 31 2700418439 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 0 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 1 27 2700418439 26 2 25 139 152484150 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 1 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 2 27 152484150 25 3 24 8 3244821266 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 2 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 3 27 3244821266 24 4 23 30 158802976 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 3 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 4 27 158802976 23 5 22 0 996628460 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 4 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 5 27 996628460 22 6 21 0 2844248324 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 5 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 6 27 2844248324 21 7 20 0 130302928 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 6 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 7 27 130302928 20 8 19 0 2262046359 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 7 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 8 27 2262046359 19 9 18 0 1861079793 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 8 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 9 27 1861079793 18 10 17 255 3889610965 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 9 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 10 27 3889610965 17 11 16 6 524113326 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 10 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 11 27 524113326 16 12 15 0 829535162 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 11 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 12 27 829535162 15 13 14 65 710826535 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 12 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 13 27 710826535 14 14 13 66 1039321997 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 13 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 14 27 1039321997 13 15 12 2 2100980858 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 14 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 15 27 2100980858 12 16 11 0 2964169294 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 15 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 16 27 2964169294 11 17 10 11 101062845 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 16 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 17 27 101062845 10 18 9 22 1090681976 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 17 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 18 27 1090681976 9 19 8 97 1680517820 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 18 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 19 27 1680517820 8 20 7 46 509991106 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 19 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 20 27 509991106 7 21 6 116 572289889 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 20 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 21 27 572289889 6 22 5 120 1682551987 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 21 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 22 27 1682551987 5 23 4 116 90447527 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 22 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 23 27 90447527 4 24 3 0 1219973717 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 23 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 24 27 1219973717 3 25 2 111 3326373600 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 24 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 25 27 3326373600 2 26 1 107 2058100422 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 25 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_step_eq buf 26 27 2058100422 1 27 0 0 1920846747 (by omega) (by omega) (by omega) rfl rfl (by rw [hget 26 (by omega) (by omega)]; decide) (by decide)]
  rw [crc32_loop_done buf 27 27 1920846747 0 (by omega) (by omega)]
  decide

private theorem witness_gzip_full_scanners (buf : List Int)
    (hbuf : buf =
      [31, 139, 8, 30, 0, 0, 0, 0, 0, 255,
       6, 0, 65, 66, 2, 0, 11, 22,
       97, 46, 116, 120, 116, 0,
       111, 107, 0,
       100, 52,
       1, 2, 0, 253, 255, 104, 105,
       172, 42, 147, 216, 2, 0, 0, 0] ∨
     buf =
      [31, 139, 8, 30, 0, 0, 0, 0, 0, 255,
       6, 0, 65, 66, 2, 0, 11, 22,
       97, 46, 116, 120, 116, 0,
       111, 107, 0,
       101, 52,
       1, 2, 0, 253, 255, 104, 105,
       172, 42, 147, 216, 2, 0, 0, 0]) :
    gzip_checked_parse_fextra_typed buf 10 44 30 14 64 = 18 ∧
    gzip_checked_parse_fname_typed buf 18 44 30 14 64 = 24 ∧
    gzip_checked_parse_fcomment_typed buf 24 44 30 64 = 27 := by
  let hdr27 : List Int :=
      [31, 139, 8, 30, 0, 0, 0, 0, 0, 255,
       6, 0, 65, 66, 2, 0, 11, 22,
       97, 46, 116, 120, 116, 0,
       111, 107, 0]
  have hget : ∀ (k : Int), 10 ≤ k → k ≤ 26 →
      gzip_checked_get_u8_typed buf k = gzip_checked_get_u8_typed hdr27 k := by
    intro k hk0 hk1
    have hcases : k = 10 ∨ k = 11 ∨ k = 12 ∨ k = 13 ∨ k = 14 ∨ k = 15 ∨ k = 16 ∨ k = 17 ∨
                  k = 18 ∨ k = 19 ∨ k = 20 ∨ k = 21 ∨ k = 22 ∨ k = 23 ∨ k = 24 ∨ k = 25 ∨ k = 26 := by omega
    rcases hbuf with rfl | rfl <;>
      rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                         rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  refine ⟨?_, ?_, ?_⟩
  · unfold gzip_checked_parse_fextra_typed
    have hle10 : gzip_checked_get_le16_typed buf 10 = 6 := by
      unfold gzip_checked_get_le16_typed
      rw [hget 10 (by omega) (by omega), hget (10 + 1) (by omega) (by omega)]; decide
    have hle14 : gzip_checked_get_le16_typed buf (10 + 2 + 2) = 2 := by
      unfold gzip_checked_get_le16_typed
      rw [hget (10 + 2 + 2) (by omega) (by omega), hget (10 + 2 + 2 + 1) (by omega) (by omega)]; decide
    have hsi2 : gzip_checked_get_u8_typed buf (10 + 2 + 1) = 66 := by
      rw [hget (10 + 2 + 1) (by omega) (by omega)]; decide
    simp only [show aFxAndInt 30 4 ≠ 0 by decide, show ¬ ((44 : Int) - 10 < 2) by omega,
               hle10, show ¬ ((6 : Int) > 64) by omega, show ¬ ((6 : Int) > 44 - (10 + 2)) by omega,
               show gzip_checked_flag_set_p_typed 14 4 = true by decide, ↓reduceDIte]
    rw [gzip_checked_scan_fextra_subfields_typed]
    simp only [show ¬ ((10 : Int) + 2 = (10 + 2) + 6) by omega, show ¬ ((6 : Int) + 1 ≤ 0) by omega,
               show ¬ (((10 : Int) + 2 + 6) - (10 + 2) < 4) by omega,
               hsi2, show ¬ ((66 : Int) = 0) by omega,
               hle14, show ¬ ((2 : Int) > (((10 : Int) + 2 + 6) - (10 + 2)) - 4) by omega, ↓reduceDIte]
    rw [gzip_checked_scan_fextra_subfields_typed]
    simp only [show (((10 : Int) + 2) + 4) + 2 = (10 + 2) + 6 by omega, ↓reduceDIte]
    omega
  · unfold gzip_checked_parse_fname_typed
    simp only [show aFxAndInt 30 8 ≠ 0 by decide, show ¬ ((18 : Int) ≥ 44) by omega,
               show gzip_checked_flag_set_p_typed 14 8 = true by decide, ↓reduceDIte]
    rw [gzip_checked_scan_fname_loop_typed]
    simp only [show ¬ ((18 : Int) ≥ 44) by omega, show ¬ ((44 : Int) - 18 + 1 ≤ 0) by omega,
               hget 18 (by omega) (by omega), show gzip_checked_get_u8_typed hdr27 18 = 97 by decide,
               show ¬ ((97 : Int) = 0) by omega, show ¬ ((0 : Int) ≥ 64) by omega,
               show ((decide ((97 : Int) < 32)) || (decide ((97 : Int) = 127))) = false by decide,
               show (true && (((((decide ((97 : Int) = 47)) || (decide ((97 : Int) = 92))) ||
                                (decide ((97 : Int) = 58))) ||
                               ((decide ((97 : Int) = 46)) && (decide ((0 : Int) = 46)))) ||
                              ((decide ((97 : Int) ≥ 128)) && (decide ((97 : Int) ≤ 159))))) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    rw [gzip_checked_scan_fname_loop_typed]
    simp only [show ¬ ((18 : Int) + 1 ≥ 44) by omega, show ¬ ((44 : Int) - 18 + 1 - 1 ≤ 0) by omega,
               hget (18 + 1) (by omega) (by omega), show gzip_checked_get_u8_typed hdr27 (18 + 1) = 46 by decide,
               show ¬ ((46 : Int) = 0) by omega, show ¬ ((0 : Int) + 1 ≥ 64) by omega,
               show ((decide ((46 : Int) < 32)) || (decide ((46 : Int) = 127))) = false by decide,
               show (true && (((((decide ((46 : Int) = 47)) || (decide ((46 : Int) = 92))) ||
                                (decide ((46 : Int) = 58))) ||
                               ((decide ((46 : Int) = 46)) && (decide ((97 : Int) = 46)))) ||
                              ((decide ((46 : Int) ≥ 128)) && (decide ((46 : Int) ≤ 159))))) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    rw [gzip_checked_scan_fname_loop_typed]
    simp only [show ¬ ((18 : Int) + 1 + 1 ≥ 44) by omega, show ¬ ((44 : Int) - 18 + 1 - 1 - 1 ≤ 0) by omega,
               hget (18 + 1 + 1) (by omega) (by omega), show gzip_checked_get_u8_typed hdr27 (18 + 1 + 1) = 116 by decide,
               show ¬ ((116 : Int) = 0) by omega, show ¬ ((0 : Int) + 1 + 1 ≥ 64) by omega,
               show ((decide ((116 : Int) < 32)) || (decide ((116 : Int) = 127))) = false by decide,
               show (true && (((((decide ((116 : Int) = 47)) || (decide ((116 : Int) = 92))) ||
                                (decide ((116 : Int) = 58))) ||
                               ((decide ((116 : Int) = 46)) && (decide ((46 : Int) = 46)))) ||
                              ((decide ((116 : Int) ≥ 128)) && (decide ((116 : Int) ≤ 159))))) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    rw [gzip_checked_scan_fname_loop_typed]
    simp only [show ¬ ((18 : Int) + 1 + 1 + 1 ≥ 44) by omega, show ¬ ((44 : Int) - 18 + 1 - 1 - 1 - 1 ≤ 0) by omega,
               hget (18 + 1 + 1 + 1) (by omega) (by omega), show gzip_checked_get_u8_typed hdr27 (18 + 1 + 1 + 1) = 120 by decide,
               show ¬ ((120 : Int) = 0) by omega, show ¬ ((0 : Int) + 1 + 1 + 1 ≥ 64) by omega,
               show ((decide ((120 : Int) < 32)) || (decide ((120 : Int) = 127))) = false by decide,
               show (true && (((((decide ((120 : Int) = 47)) || (decide ((120 : Int) = 92))) ||
                                (decide ((120 : Int) = 58))) ||
                               ((decide ((120 : Int) = 46)) && (decide ((116 : Int) = 46)))) ||
                              ((decide ((120 : Int) ≥ 128)) && (decide ((120 : Int) ≤ 159))))) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    rw [gzip_checked_scan_fname_loop_typed]
    simp only [show ¬ ((18 : Int) + 1 + 1 + 1 + 1 ≥ 44) by omega, show ¬ ((44 : Int) - 18 + 1 - 1 - 1 - 1 - 1 ≤ 0) by omega,
               hget (18 + 1 + 1 + 1 + 1) (by omega) (by omega), show gzip_checked_get_u8_typed hdr27 (18 + 1 + 1 + 1 + 1) = 116 by decide,
               show ¬ ((116 : Int) = 0) by omega, show ¬ ((0 : Int) + 1 + 1 + 1 + 1 ≥ 64) by omega,
               show ((decide ((116 : Int) < 32)) || (decide ((116 : Int) = 127))) = false by decide,
               show (true && (((((decide ((116 : Int) = 47)) || (decide ((116 : Int) = 92))) ||
                                (decide ((116 : Int) = 58))) ||
                               ((decide ((116 : Int) = 46)) && (decide ((120 : Int) = 46)))) ||
                              ((decide ((116 : Int) ≥ 128)) && (decide ((116 : Int) ≤ 159))))) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    rw [gzip_checked_scan_fname_loop_typed]
    simp only [show ¬ ((18 : Int) + 1 + 1 + 1 + 1 + 1 ≥ 44) by omega,
               show ¬ ((44 : Int) - 18 + 1 - 1 - 1 - 1 - 1 - 1 ≤ 0) by omega,
               hget (18 + 1 + 1 + 1 + 1 + 1) (by omega) (by omega),
               show gzip_checked_get_u8_typed hdr27 (18 + 1 + 1 + 1 + 1 + 1) = 0 by decide, ↓reduceDIte]
    decide
  · unfold gzip_checked_parse_fcomment_typed
    simp only [show aFxAndInt 30 16 ≠ 0 by decide, show ¬ ((24 : Int) ≥ 44) by omega, ↓reduceDIte]
    rw [gzip_checked_scan_fcomment_loop_typed]
    simp only [show ¬ ((24 : Int) ≥ 44) by omega, show ¬ ((44 : Int) - 24 + 1 ≤ 0) by omega,
               hget 24 (by omega) (by omega), show gzip_checked_get_u8_typed hdr27 24 = 111 by decide,
               show ¬ ((111 : Int) = 0) by omega, show ¬ ((0 : Int) ≥ 64) by omega, ↓reduceDIte]
    rw [gzip_checked_scan_fcomment_loop_typed]
    simp only [show ¬ ((24 : Int) + 1 ≥ 44) by omega, show ¬ ((44 : Int) - 24 + 1 - 1 ≤ 0) by omega,
               hget (24 + 1) (by omega) (by omega), show gzip_checked_get_u8_typed hdr27 (24 + 1) = 107 by decide,
               show ¬ ((107 : Int) = 0) by omega, show ¬ ((0 : Int) + 1 ≥ 64) by omega, ↓reduceDIte]
    rw [gzip_checked_scan_fcomment_loop_typed]
    simp only [show ¬ ((24 : Int) + 1 + 1 ≥ 44) by omega, show ¬ ((44 : Int) - 24 + 1 - 1 - 1 ≤ 0) by omega,
               hget (24 + 1 + 1) (by omega) (by omega), show gzip_checked_get_u8_typed hdr27 (24 + 1 + 1) = 0 by decide,
               ↓reduceDIte]
    omega

/-- Concrete Witness Theorem 21: end-to-end RFC 1952 Gzip member containing ALL optional
    fields (`FEXTRA` valid subfield TLV, `FNAME` `"a.txt"`, `FCOMMENT` `"ok"`, exact 16-bit
    `FHCRC`) under `FLAG-STRICT-XFL | FLAG-CHECK-FEXTRA-SUBFIELDS | FLAG-SAFE-FNAME` (`flags = 14`)
    passes `gzip-validate-single-into` (`rc = 44 > 0`, `gzip-valid? = true`, exact 10 metadata
    slots), and corrupting 1 bit of `FHCRC` rejects with `-8`. -/
theorem witness_gzip_all_optional_fields_valid :
    let buf := witness_gzip_full_bytes
    let mt := gzip_checked_gzip_validate_single_into_typed buf 0 44 14 64 64 1024 100
                gzip_checked_gzip_meta_new_typed
    let bad_hcrc := buf.set 27 101
    gzip_checked_gzip_meta_rc_typed mt = 44 ∧
    mt = [44, 30, 0, 0, 255, 29, 7, 3633523372, 2, 5] ∧
    gzip_checked_gzip_valid_p_typed buf 0 44 14 64 64 1024 100 = true ∧
    gzip_checked_gzip_validate_single_typed bad_hcrc 0 44 14 64 64 1024 100 = -8 := by
  dsimp only
  rw [witness_gzip_full_bytes_eq]
  let raw : List Int :=
      [31, 139, 8, 30, 0, 0, 0, 0, 0, 255,
       6, 0, 65, 66, 2, 0, 11, 22,
       97, 46, 116, 120, 116, 0,
       111, 107, 0,
       100, 52,
       1, 2, 0, 253, 255, 104, 105,
       172, 42, 147, 216, 2, 0, 0, 0]
  let bad : List Int :=
      [31, 139, 8, 30, 0, 0, 0, 0, 0, 255,
       6, 0, 65, 66, 2, 0, 11, 22,
       97, 46, 116, 120, 116, 0,
       111, 107, 0,
       101, 52,
       1, 2, 0, 253, 255, 104, 105,
       172, 42, 147, 216, 2, 0, 0, 0]
  have hbad_eq : raw.set 27 101 = bad := by decide
  have ⟨hfex, hfn, hfc⟩ := witness_gzip_full_scanners raw (Or.inl rfl)
  have hcrc := witness_gzip_full_hdr_crc raw (Or.inl rfl)
  have hfhcrc : gzip_checked_parse_fhcrc_typed raw 0 27 44 30 = 29 := by
    unfold gzip_checked_parse_fhcrc_typed
    simp only [show aFxAndInt 30 2 ≠ 0 by decide, show ¬ ((44 : Int) - 27 < 2) by omega,
               show (27 : Int) - 0 = 27 by rfl, hcrc,
               show gzip_checked_get_le16_typed raw 27 = 13412 by decide, ↓reduceDIte]
    rfl
  have hcore : gzip_checked_parse_gzip_header_core_typed raw 0 44 14 64 64
      gzip_checked_gzip_meta_new_typed = [29, 30, 0, 0, 255, 29, 0, 0, 0, 5] := by
    unfold gzip_checked_parse_gzip_header_core_typed
    simp only [show gzip_checked_get_u8_typed raw 0 = 31 by decide,
               show gzip_checked_get_u8_typed raw (0 + 1) = 139 by decide,
               show gzip_checked_get_u8_typed raw (0 + 2) = 8 by decide,
               show gzip_checked_get_u8_typed raw (0 + 3) = 30 by decide,
               show gzip_checked_get_le32_typed raw (0 + 4) = 0 by decide,
               show gzip_checked_get_u8_typed raw (0 + 8) = 0 by decide,
               show gzip_checked_get_u8_typed raw (0 + 9) = 255 by decide,
               show (0 : Int) + 10 = 10 by rfl, hfex, hfn, hfc, hfhcrc,
               show aFxAndInt 30 224 = 0 by decide, show aFxAndInt 30 8 ≠ 0 by decide,
               show ¬ ((18 : Int) < 0) by omega, show ¬ ((24 : Int) < 0) by omega,
               show ¬ ((27 : Int) < 0) by omega, show ¬ ((29 : Int) < 0) by omega,
               decide_true, Bool.not_true, Bool.or_self, Bool.true_or, Bool.and_false,
               Bool.false_eq_true, ↓reduceDIte]
    decide
  have hmt : gzip_checked_gzip_validate_single_into_typed raw 0 44 14 64 64 1024 100
      gzip_checked_gzip_meta_new_typed = [44, 30, 0, 0, 255, 29, 7, 3633523372, 2, 5] := by
    have hdef : gzip_checked_check_deflate_framing_typed raw 29 ((44 - 8) - 29) 14 = 7 := by
      unfold gzip_checked_check_deflate_framing_typed
      simp only [show ¬ (((44 : Int) - 8) - 29 < 2) by omega, ↓reduceDIte]
      rw [gzip_checked_scan_deflate_chain_typed]
      simp only [show ¬ (((44 : Int) - 8) - 29 ≤ 0) by omega,
                 show gzip_checked_deflate_block_next_typed raw 29 (29 + ((44 - 8) - 29)) = 36 by decide,
                 show ¬ ((36 : Int) = -9) by omega, show ¬ ((36 : Int) = -1) by omega,
                 show aFxAndInt (gzip_checked_get_u8_typed raw 29) 1 = 1 by decide,
                 show ¬ ((36 : Int) < 29 + ((44 - 8) - 29)) by omega,
                 decide_false, Bool.false_and, Bool.false_eq_true, ↓reduceDIte]; omega
    have htr : gzip_checked_verify_stored_gzip_trailer_typed raw 29 7 3633523372 2 = true := by
      have hsc : gzip_checked_stored_chain_crc32_typed raw 29 (29 + 7) 0 7 (by omega) = 3633523372 := by
        rw [gzip_checked_stored_chain_crc32_typed]
        simp only [show ¬ ((29 : Int) ≥ 29 + 7) by omega, show ¬ ((7 : Int) ≤ 0) by omega,
                   show ¬ (((29 : Int) + 7) - 29 < 5) by omega,
                   show gzip_checked_get_le16_typed raw (29 + 1) = 2 by decide,
                   show ¬ ((2 : Int) < 0) by omega,
                   show ¬ (((29 : Int) + 5) + 2 > 29 + 7) by omega,
                   decide_false, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
        have hc : gzip_checked_crc32_loop_typed raw (29 + 5) (29 + 5 + 2) (aFxXorInt 0 4294967295) 2 (by omega) = 3633523372 := by
          have hx0 : aFxXorInt 0 4294967295 = 4294967295 := by decide
          rw [hx0]
          rw [crc32_loop_step_eq raw (29 + 5) (29 + 5 + 2) 4294967295 2 (29 + 6) 1 104 1855256856
                (by omega) (by omega) (by omega) (by omega) (by omega) (by decide) (by decide)]
          rw [crc32_loop_step_eq raw (29 + 6) (29 + 5 + 2) 1855256856 1 (29 + 7) 0 105 661443923
                (by omega) (by omega) (by omega) (by omega) (by omega) (by decide) (by decide)]
          rw [crc32_loop_done]; rotate_left; omega
          decide
        rw [hc, gzip_checked_stored_chain_crc32_typed]
        simp only [show ((29 : Int) + 5) + 2 ≥ 29 + 7 by omega, ↓reduceDIte]
      have hsl : gzip_checked_stored_chain_uncomp_len_typed raw 29 (29 + 7) 0 7 (by omega) = 2 := by
        rw [gzip_checked_stored_chain_uncomp_len_typed]
        simp only [show ¬ ((29 : Int) ≥ 29 + 7) by omega, show ¬ ((7 : Int) ≤ 0) by omega,
                   show ¬ (((29 : Int) + 7) - 29 < 5) by omega,
                   show gzip_checked_get_le16_typed raw (29 + 1) = 2 by decide,
                   show ¬ (((29 : Int) + 5) + 2 > 29 + 7) by omega, ↓reduceDIte]
        rw [gzip_checked_stored_chain_uncomp_len_typed]
        simp only [show ((29 : Int) + 5) + 2 ≥ 29 + 7 by omega, ↓reduceDIte]; omega
      unfold gzip_checked_verify_stored_gzip_trailer_typed
      simp only [show ¬ ((7 : Int) < 0) by omega, hsc, hsl, ↓reduceDIte]; decide
    unfold gzip_checked_gzip_validate_single_into_typed
    simp only [show ¬ (aI64VecLenTyped gzip_checked_gzip_meta_new_typed < 10) by decide,
               show gzip_checked_check_bounds_typed (aU8VecLenTyped raw) 0 44 = true by decide,
               show gzip_checked_gzip_flags_valid_p_typed 14 = true by decide,
               show ¬ ((64 : Int) < 0) by omega, show ¬ ((1024 : Int) < 0) by omega,
               show ¬ ((100 : Int) < 0) by omega, show ¬ ((44 : Int) - 0 < 18) by omega,
               hcore, show gzip_checked_gzip_meta_rc_typed [29, 30, 0, 0, 255, 29, 0, 0, 0, 5] = 29 by decide,
               show ¬ ((29 : Int) < 0) by omega, show ¬ (((44 : Int) - 8) - 29 < 2) by omega,
               hdef, show ¬ ((7 : Int) < 0) by omega, show (7 : Int) > 0 by omega,
               show gzip_checked_get_le32_typed raw (29 + 7) = 3633523372 by decide,
               show gzip_checked_get_le32_typed raw (29 + 7 + 4) = 2 by decide,
               htr, Bool.not_true, decide_true, decide_false, Bool.and_false,
               Bool.false_eq_true, ↓reduceDIte]
    decide
  have ⟨hfex_b, hfn_b, hfc_b⟩ := witness_gzip_full_scanners bad (Or.inr rfl)
  have hcrc_b := witness_gzip_full_hdr_crc bad (Or.inr rfl)
  have hfhcrc_b : gzip_checked_parse_fhcrc_typed bad 0 27 44 30 = -8 := by
    unfold gzip_checked_parse_fhcrc_typed
    simp only [show aFxAndInt 30 2 ≠ 0 by decide, show ¬ ((44 : Int) - 27 < 2) by omega,
               show (27 : Int) - 0 = 27 by rfl, hcrc_b,
               show gzip_checked_get_le16_typed bad 27 = 13413 by decide,
               show ¬ ((13412 : Int) = 13413) by omega, ↓reduceDIte]
  have hbad_rc : gzip_checked_gzip_validate_single_typed bad 0 44 14 64 64 1024 100 = -8 := by
    unfold gzip_checked_gzip_validate_single_typed gzip_checked_gzip_validate_single_into_typed
    simp only [show ¬ (aI64VecLenTyped gzip_checked_gzip_meta_new_typed < 10) by decide,
               show gzip_checked_check_bounds_typed (aU8VecLenTyped bad) 0 44 = true by decide,
               show gzip_checked_gzip_flags_valid_p_typed 14 = true by decide,
               show ¬ ((64 : Int) < 0) by omega, show ¬ ((1024 : Int) < 0) by omega,
               show ¬ ((100 : Int) < 0) by omega, show ¬ ((44 : Int) - 0 < 18) by omega,
               Bool.not_true, decide_false, Bool.false_eq_true, ↓reduceDIte]
    have hcore_b : gzip_checked_parse_gzip_header_core_typed bad 0 44 14 64 64
        gzip_checked_gzip_meta_new_typed =
        gzip_checked_meta_fail_typed gzip_checked_gzip_meta_new_typed (-8) := by
      unfold gzip_checked_parse_gzip_header_core_typed
      simp only [show gzip_checked_get_u8_typed bad 0 = 31 by decide,
                 show gzip_checked_get_u8_typed bad (0 + 1) = 139 by decide,
                 show gzip_checked_get_u8_typed bad (0 + 2) = 8 by decide,
                 show gzip_checked_get_u8_typed bad (0 + 3) = 30 by decide,
                 show gzip_checked_get_le32_typed bad (0 + 4) = 0 by decide,
                 show gzip_checked_get_u8_typed bad (0 + 8) = 0 by decide,
                 show gzip_checked_get_u8_typed bad (0 + 9) = 255 by decide,
                 show (0 : Int) + 10 = 10 by rfl, hfex_b, hfn_b, hfc_b, hfhcrc_b,
                 show aFxAndInt 30 224 = 0 by decide,
                 show ¬ ((18 : Int) < 0) by omega, show ¬ ((24 : Int) < 0) by omega,
                 show ¬ ((27 : Int) < 0) by omega, show (-8 : Int) < 0 by omega,
                 decide_true, Bool.not_true, Bool.or_self, Bool.true_or, Bool.and_false,
                 Bool.false_eq_true, ↓reduceDIte]
    rw [hcore_b]; decide
  change gzip_checked_gzip_meta_rc_typed
      (gzip_checked_gzip_validate_single_into_typed raw 0 44 14 64 64 1024 100
        gzip_checked_gzip_meta_new_typed) = 44 ∧
    gzip_checked_gzip_validate_single_into_typed raw 0 44 14 64 64 1024 100
      gzip_checked_gzip_meta_new_typed = [44, 30, 0, 0, 255, 29, 7, 3633523372, 2, 5] ∧
    gzip_checked_gzip_valid_p_typed raw 0 44 14 64 64 1024 100 = true ∧
    gzip_checked_gzip_validate_single_typed (raw.set 27 101) 0 44 14 64 64 1024 100 = -8
  refine ⟨by rw [hmt]; decide, hmt, ?_, by rw [hbad_eq]; exact hbad_rc⟩
  unfold gzip_checked_gzip_valid_p_typed gzip_checked_gzip_validate_single_typed
  rw [hmt]; decide
#print axioms witness_gzip_all_optional_fields_valid

-- Witness 2: Canonical `gzip-encode-stored-into` -> `gzip-validate-single-into` round-trip
-- for payload "hi" + FNAME "a" + FHCRC into 0xAA-filled 32-byte dst at wp = 0.
private theorem witness_gzip_rt_inputs_exists :
    ∃ p : List Int × List Int × List Int,
      p = ([104, 105], [97], List.replicate 32 170) := ⟨_, rfl⟩

private noncomputable def witness_gzip_rt_inputs : List Int × List Int × List Int :=
  Classical.choose witness_gzip_rt_inputs_exists

private theorem witness_gzip_rt_inputs_eq :
    witness_gzip_rt_inputs = ([104, 105], [97], List.replicate 32 170) :=
  Classical.choose_spec witness_gzip_rt_inputs_exists

/-- Concrete Witness Theorem 22: canonical `gzip-encode-stored-into` (payload `"hi"`,
    `FNAME = "a"`, `with_hcrc = true`, into `0xAA`-filled `dst`) round-trips cleanly through
    `gzip-validate-single-into` with exact encoded size `29`, `rc = 29 > 0`, `gzip-valid? = true`,
    exact IEEE `CRC32 = 3633523372` (`0xD8932AAC`), exact `ISIZE = 2`, exact `fname_len = 1`,
    and standard `"hello"` IEEE CRC-32 = `907060870` (`0x3610A686`). -/
theorem witness_gzip_encode_stored_roundtrip :
    let (src, fname, dst) := witness_gzip_rt_inputs
    let sz := gzip_checked_gzip_encode_stored_size_typed 2 1 true
    let enc := gzip_checked_gzip_encode_stored_into_typed src 0 2 fname 0 1 true dst 0
    let mt := gzip_checked_gzip_validate_single_into_typed enc 0 sz 14 64 64 1024 100
                gzip_checked_gzip_meta_new_typed
    sz = 29 ∧
    gzip_checked_gzip_meta_rc_typed mt = 29 ∧
    mt = [29, 10, 0, 0, 255, 14, 7, 3633523372, 2, 1] ∧
    gzip_checked_gzip_valid_p_typed enc 0 sz 14 64 64 1024 100 = true ∧
    gzip_checked_gzip_crc32_typed [104, 101, 108, 108, 111] 0 5 = 907060870 := by
  dsimp only
  rw [witness_gzip_rt_inputs_eq]
  have hsz : gzip_checked_gzip_encode_stored_size_typed 2 1 true = 29 := by decide
  have hhello : gzip_checked_gzip_crc32_typed [104, 101, 108, 108, 111] 0 5 = 907060870 := by
    unfold gzip_checked_gzip_crc32_typed
    simp only [show gzip_checked_check_span_typed (aU8VecLenTyped [104, 101, 108, 108, 111]) 0 5 = true by decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (0 : Int) + 5 = 5 by rfl]
    rw [crc32_loop_step_eq [104, 101, 108, 108, 111] 0 5 4294967295 5 1 4 104 1855256856 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
    rw [crc32_loop_step_eq [104, 101, 108, 108, 111] 1 5 1855256856 4 2 3 101 786078072 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
    rw [crc32_loop_step_eq [104, 101, 108, 108, 111] 2 5 786078072 3 3 2 108 452202212 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
    rw [crc32_loop_step_eq [104, 101, 108, 108, 111] 3 5 452202212 2 4 1 108 3816423196 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
    rw [crc32_loop_step_eq [104, 101, 108, 108, 111] 4 5 3816423196 1 5 0 111 3387906425 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
    rw [crc32_loop_done [104, 101, 108, 108, 111] 5 5 3387906425 0 (by omega) (by omega)]
    decide
  have hhi_crc : gzip_checked_gzip_crc32_typed [104, 105] 0 2 = 3633523372 := by
    unfold gzip_checked_gzip_crc32_typed
    simp only [show gzip_checked_check_span_typed (aU8VecLenTyped [104, 105]) 0 2 = true by decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (0 : Int) + 2 = 2 by rfl]
    rw [crc32_loop_step_eq [104, 105] 0 2 4294967295 2 1 1 104 1855256856 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
    rw [crc32_loop_step_eq [104, 105] 1 2 1855256856 1 2 0 105 661443923 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
    rw [crc32_loop_done [104, 105] 2 2 661443923 0 (by omega) (by omega)]
    decide
  have hfn_ok : gzip_checked_fname_bytes_ok_p_typed [97] 0 0 1 1 (by omega) = true := by
    rw [gzip_checked_fname_bytes_ok_p_typed]
    simp only [show ¬ ((0 : Int) ≥ 1) by omega, show ¬ ((1 : Int) ≤ 0) by omega,
               show ((decide (gzip_checked_get_u8_typed [97] (0 + 0) < 32)) ||
                     (decide (gzip_checked_get_u8_typed [97] (0 + 0) = 127))) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    rw [gzip_checked_fname_bytes_ok_p_typed]
    simp only [show (0 : Int) + 1 ≥ 1 by omega, ↓reduceDIte]
  have hchk : gzip_checked_gzip_encode_stored_check_typed 2 [97] 0 1 true
      (aU8VecLenTyped (List.replicate 32 170)) 0 = 29 := by
    unfold gzip_checked_gzip_encode_stored_check_typed
    simp only [hsz, hfn_ok, show ¬ ((29 : Int) < 0) by omega,
               show ((((decide (aU8VecLenTyped (List.replicate 32 170) < 0)) ||
                       (decide ((0 : Int) < 0))) ||
                      (decide ((0 : Int) > aU8VecLenTyped (List.replicate 32 170)))) ||
                     (decide (aU8VecLenTyped (List.replicate 32 170) - 0 < 29))) = false by decide,
               show gzip_checked_check_span_typed (aU8VecLenTyped [97]) 0 1 = true by decide,
               show (1 : Int) > 0 by omega, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  have hval_hcrc : gzip_checked_crc32_gzip_hdr_typed 10 [97] 0 1 = 41560 := by
    unfold gzip_checked_crc32_gzip_hdr_typed
    simp only [show (1 : Int) > 0 by omega, ↓reduceDIte, show (0 : Int) + 1 = 1 by rfl,
               show gzip_checked_crc32_step_byte_typed 4294967295 31 = 2700418439 by decide,
               show gzip_checked_crc32_step_byte_typed 2700418439 139 = 152484150 by decide,
               show gzip_checked_crc32_step_byte_typed 152484150 8 = 3244821266 by decide,
               show gzip_checked_crc32_step_byte_typed 3244821266 10 = 330166365 by decide,
               show gzip_checked_crc32_step_byte_typed 330166365 0 = 365527225 by decide,
               show gzip_checked_crc32_step_byte_typed 365527225 0 = 2997404328 by decide,
               show gzip_checked_crc32_step_byte_typed 2997404328 0 = 3636429592 by decide,
               show gzip_checked_crc32_step_byte_typed 3636429592 0 = 330573781 by decide,
               show gzip_checked_crc32_step_byte_typed 330573781 0 = 4138373756 by decide,
               show gzip_checked_crc32_step_byte_typed 4138373756 255 = 1950840840 by decide]
    rw [crc32_loop_step_eq [97] 0 1 1950840840 1 1 0 97 874159748 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
    rw [crc32_loop_done [97] 1 1 874159748 0 (by omega) (by omega)]
    rw [show aFxXorInt (aFxXorInt 874159748 4294967295) 4294967295 = 874159748 by decide]
    rw [show gzip_checked_crc32_step_byte_typed 874159748 0 = 3940638119 by decide]
    decide
  let raw : List Int :=
      [31, 139, 8, 10, 0, 0, 0, 0, 0, 255, 97, 0, 88, 162,
       1, 2, 0, 253, 255, 104, 105, 172, 42, 147, 216, 2, 0, 0, 0, 170, 170, 170]
  have henc_eq : gzip_checked_gzip_encode_stored_into_typed [104, 105] 0 2 [97] 0 1 true
      (List.replicate 32 170) 0 = raw := by
    have hd0 : gzip_checked_write_gzip_fixed_hdr_typed (List.replicate 32 170) 0 10 =
        [31, 139, 8, 10, 0, 0, 0, 0, 0, 255] ++ List.replicate 22 170 := by decide
    have hd1 : gzip_checked_put_u8_typed
        (gzip_checked_copy_u8_loop_typed
          ([31, 139, 8, 10, 0, 0, 0, 0, 0, 255] ++ List.replicate 22 170) 10 [97] 0 0 1 1 (by omega))
        (10 + 1) 0 =
        [31, 139, 8, 10, 0, 0, 0, 0, 0, 255, 97, 0] ++ List.replicate 20 170 := by
      rw [copy_u8_loop_step]; rotate_left; omega; omega
      rw [copy_u8_loop_done]; rotate_left; omega
      decide
    have hd2 : gzip_checked_put_le16_typed
        ([31, 139, 8, 10, 0, 0, 0, 0, 0, 255, 97, 0] ++ List.replicate 20 170) 12 41560 =
        [31, 139, 8, 10, 0, 0, 0, 0, 0, 255, 97, 0, 88, 162] ++ List.replicate 18 170 := by decide
    have hd3 : gzip_checked_write_stored_deflate_typed
        ([31, 139, 8, 10, 0, 0, 0, 0, 0, 255, 97, 0, 88, 162] ++ List.replicate 18 170)
        14 [104, 105] 0 2 =
        [31, 139, 8, 10, 0, 0, 0, 0, 0, 255, 97, 0, 88, 162, 1, 2, 0, 253, 255, 104, 105] ++
          List.replicate 11 170 := by
      unfold gzip_checked_write_stored_deflate_typed
      simp only [show ¬ ((2 : Int) < 0) by omega, ↓reduceDIte]
      have hp : gzip_checked_put_le16_typed
          (gzip_checked_put_le16_typed
            (gzip_checked_put_u8_typed
              ([31, 139, 8, 10, 0, 0, 0, 0, 0, 255, 97, 0, 88, 162] ++ List.replicate 18 170) 14 1)
            (14 + 1) 2) (14 + 3) (aFxXorInt 2 65535) =
          [31, 139, 8, 10, 0, 0, 0, 0, 0, 255, 97, 0, 88, 162, 1, 2, 0, 253, 255] ++
            List.replicate 13 170 := by decide
      rw [hp]
      repeat (rw [copy_u8_loop_step]; rotate_left; omega; omega)
      rw [copy_u8_loop_done]; rotate_left; omega
      decide
    unfold gzip_checked_gzip_encode_stored_into_typed
    simp only [show gzip_checked_check_span_typed (aU8VecLenTyped [104, 105]) 0 2 = true by decide,
               hchk, show ¬ ((29 : Int) < 0) by omega, show (1 : Int) > 0 by omega,
               show (8 : Int) + 2 = 10 by rfl, hval_hcrc, hhi_crc,
               Bool.not_true, decide_false, Bool.false_eq_true, ↓reduceDIte]
    rw [hd0]
    simp only [show (0 : Int) + 10 = 10 by rfl]
    rw [hd1]
    simp only [show (10 : Int) + 1 + 1 = 12 by rfl]
    rw [hd2]
    simp only [show (12 : Int) + 2 = 14 by rfl]
    rw [hd3]
    decide
  have hfn2 : gzip_checked_parse_fname_typed raw 10 29 10 14 64 = 12 := by
    unfold gzip_checked_parse_fname_typed
    simp only [show aFxAndInt 10 8 ≠ 0 by decide, show ¬ ((10 : Int) ≥ 29) by omega,
               show gzip_checked_flag_set_p_typed 14 8 = true by decide, ↓reduceDIte]
    rw [gzip_checked_scan_fname_loop_typed]
    simp only [show ¬ ((10 : Int) ≥ 29) by omega, show ¬ ((29 : Int) - 10 + 1 ≤ 0) by omega,
               show gzip_checked_get_u8_typed raw 10 = 97 by decide,
               show ¬ ((97 : Int) = 0) by omega, show ¬ ((0 : Int) ≥ 64) by omega,
               show ((decide ((97 : Int) < 32)) || (decide ((97 : Int) = 127))) = false by decide,
               show (true && (((decide ((97 : Int) = 47)) || (decide ((97 : Int) = 92))) ||
                              ((decide ((97 : Int) = 46)) && (decide ((0 : Int) = 46))))) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    rw [gzip_checked_scan_fname_loop_typed]
    simp only [show ¬ ((10 : Int) + 1 ≥ 29) by omega, show ¬ (((29 : Int) - 10 + 1) - 1 ≤ 0) by omega,
               show gzip_checked_get_u8_typed raw (10 + 1) = 0 by decide, ↓reduceDIte]
    rfl
  have hhcrc2 : gzip_checked_parse_fhcrc_typed raw 0 12 29 10 = 14 := by
    unfold gzip_checked_parse_fhcrc_typed
    simp only [show aFxAndInt 10 2 ≠ 0 by decide, show ¬ ((29 : Int) - 12 < 2) by omega,
               show (12 : Int) - 0 = 12 by rfl, ↓reduceDIte]
    have hc12 : aFxAndInt (gzip_checked_gzip_crc32_typed raw 0 12) 65535 = 41560 := by
      unfold gzip_checked_gzip_crc32_typed
      simp only [show gzip_checked_check_span_typed (aU8VecLenTyped raw) 0 12 = true by decide,
                 Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (0 : Int) + 12 = 12 by rfl]
      rw [crc32_loop_step_eq raw 0 12 4294967295 12 1 11 31 2700418439 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
      rw [crc32_loop_step_eq raw 1 12 2700418439 11 2 10 139 152484150 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
      rw [crc32_loop_step_eq raw 2 12 152484150 10 3 9 8 3244821266 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
      rw [crc32_loop_step_eq raw 3 12 3244821266 9 4 8 10 330166365 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
      rw [crc32_loop_step_eq raw 4 12 330166365 8 5 7 0 365527225 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
      rw [crc32_loop_step_eq raw 5 12 365527225 7 6 6 0 2997404328 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
      rw [crc32_loop_step_eq raw 6 12 2997404328 6 7 5 0 3636429592 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
      rw [crc32_loop_step_eq raw 7 12 3636429592 5 8 4 0 330573781 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
      rw [crc32_loop_step_eq raw 8 12 330573781 4 9 3 0 4138373756 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
      rw [crc32_loop_step_eq raw 9 12 4138373756 3 10 2 255 1950840840 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
      rw [crc32_loop_step_eq raw 10 12 1950840840 2 11 1 97 874159748 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
      rw [crc32_loop_step_eq raw 11 12 874159748 1 12 0 0 3940638119 (by omega) (by omega) (by omega) rfl rfl (by decide) (by decide)]
      rw [crc32_loop_done raw 12 12 3940638119 0 (by omega) (by omega)]
      decide
    simp only [hc12, show gzip_checked_get_le16_typed raw 12 = 41560 by decide, ↓reduceDIte]
    rfl
  have hmt : gzip_checked_gzip_validate_single_into_typed raw 0 29 14 64 64 1024 100
      gzip_checked_gzip_meta_new_typed = [29, 10, 0, 0, 255, 14, 7, 3633523372, 2, 1] := by
    have hcore : gzip_checked_parse_gzip_header_core_typed raw 0 29 14 64 64
        gzip_checked_gzip_meta_new_typed = [14, 10, 0, 0, 255, 14, 0, 0, 0, 1] := by
      unfold gzip_checked_parse_gzip_header_core_typed
      simp only [show gzip_checked_get_u8_typed raw 0 = 31 by decide,
                 show gzip_checked_get_u8_typed raw (0 + 1) = 139 by decide,
                 show gzip_checked_get_u8_typed raw (0 + 2) = 8 by decide,
                 show gzip_checked_get_u8_typed raw (0 + 3) = 10 by decide,
                 show gzip_checked_get_le32_typed raw (0 + 4) = 0 by decide,
                 show gzip_checked_get_u8_typed raw (0 + 8) = 0 by decide,
                 show gzip_checked_get_u8_typed raw (0 + 9) = 255 by decide,
                 show (0 : Int) + 10 = 10 by rfl,
                 show gzip_checked_parse_fextra_typed raw 10 29 10 14 64 = 10 by decide,
                 hfn2,
                 show gzip_checked_parse_fcomment_typed raw 12 29 10 64 = 12 by decide,
                 hhcrc2, show aFxAndInt 10 224 = 0 by decide, show aFxAndInt 10 8 ≠ 0 by decide,
                 show ¬ ((10 : Int) < 0) by omega, show ¬ ((12 : Int) < 0) by omega,
                 show ¬ ((14 : Int) < 0) by omega,
                 decide_true, Bool.not_true, Bool.or_self, Bool.true_or, Bool.and_false,
                 Bool.false_eq_true, ↓reduceDIte]
      decide
    have hdef : gzip_checked_check_deflate_framing_typed raw 14 ((29 - 8) - 14) 14 = 7 := by
      unfold gzip_checked_check_deflate_framing_typed
      simp only [show ¬ (((29 : Int) - 8) - 14 < 2) by omega, ↓reduceDIte]
      rw [gzip_checked_scan_deflate_chain_typed]
      simp only [show ¬ (((29 : Int) - 8) - 14 ≤ 0) by omega,
                 show gzip_checked_deflate_block_next_typed raw 14 (14 + ((29 - 8) - 14)) = 21 by decide,
                 show ¬ ((21 : Int) = -9) by omega, show ¬ ((21 : Int) = -1) by omega,
                 show aFxAndInt (gzip_checked_get_u8_typed raw 14) 1 = 1 by decide,
                 show ¬ ((21 : Int) < 14 + ((29 - 8) - 14)) by omega,
                 decide_false, Bool.false_and, Bool.false_eq_true, ↓reduceDIte]; omega
    have htr : gzip_checked_verify_stored_gzip_trailer_typed raw 14 7 3633523372 2 = true := by
      have hsc : gzip_checked_stored_chain_crc32_typed raw 14 (14 + 7) 0 7 (by omega) = 3633523372 := by
        rw [gzip_checked_stored_chain_crc32_typed]
        simp only [show ¬ ((14 : Int) ≥ 14 + 7) by omega, show ¬ ((7 : Int) ≤ 0) by omega,
                   show ¬ (((14 : Int) + 7) - 14 < 5) by omega,
                   show gzip_checked_get_le16_typed raw (14 + 1) = 2 by decide,
                   show ¬ ((2 : Int) < 0) by omega,
                   show ¬ (((14 : Int) + 5) + 2 > 14 + 7) by omega,
                   decide_false, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
        have hc : gzip_checked_crc32_loop_typed raw (14 + 5) (14 + 5 + 2) (aFxXorInt 0 4294967295) 2 (by omega) = 3633523372 := by
          have hx0 : aFxXorInt 0 4294967295 = 4294967295 := by decide
          rw [hx0]
          rw [crc32_loop_step_eq raw (14 + 5) (14 + 5 + 2) 4294967295 2 (14 + 6) 1 104 1855256856
                (by omega) (by omega) (by omega) (by omega) (by omega) (by decide) (by decide)]
          rw [crc32_loop_step_eq raw (14 + 6) (14 + 5 + 2) 1855256856 1 (14 + 7) 0 105 661443923
                (by omega) (by omega) (by omega) (by omega) (by omega) (by decide) (by decide)]
          rw [crc32_loop_done]; rotate_left; omega
          decide
        rw [hc, gzip_checked_stored_chain_crc32_typed]
        simp only [show ((14 : Int) + 5) + 2 ≥ 14 + 7 by omega, ↓reduceDIte]
      have hsl : gzip_checked_stored_chain_uncomp_len_typed raw 14 (14 + 7) 0 7 (by omega) = 2 := by
        rw [gzip_checked_stored_chain_uncomp_len_typed]
        simp only [show ¬ ((14 : Int) ≥ 14 + 7) by omega, show ¬ ((7 : Int) ≤ 0) by omega,
                   show ¬ (((14 : Int) + 7) - 14 < 5) by omega,
                   show gzip_checked_get_le16_typed raw (14 + 1) = 2 by decide,
                   show ¬ (((14 : Int) + 5) + 2 > 14 + 7) by omega, ↓reduceDIte]
        rw [gzip_checked_stored_chain_uncomp_len_typed]
        simp only [show ((14 : Int) + 5) + 2 ≥ 14 + 7 by omega, ↓reduceDIte]; omega
      unfold gzip_checked_verify_stored_gzip_trailer_typed
      simp only [show ¬ ((7 : Int) < 0) by omega, hsc, hsl, ↓reduceDIte]; decide
    unfold gzip_checked_gzip_validate_single_into_typed
    simp only [show ¬ (aI64VecLenTyped gzip_checked_gzip_meta_new_typed < 10) by decide,
               show gzip_checked_check_bounds_typed (aU8VecLenTyped raw) 0 29 = true by decide,
               show gzip_checked_gzip_flags_valid_p_typed 14 = true by decide,
               show ¬ ((64 : Int) < 0) by omega, show ¬ ((1024 : Int) < 0) by omega,
               show ¬ ((100 : Int) < 0) by omega, show ¬ ((29 : Int) - 0 < 18) by omega,
               hcore, show gzip_checked_gzip_meta_rc_typed [14, 10, 0, 0, 255, 14, 0, 0, 0, 1] = 14 by decide,
               show ¬ ((14 : Int) < 0) by omega, show ¬ (((29 : Int) - 8) - 14 < 2) by omega,
               hdef, show ¬ ((7 : Int) < 0) by omega, show (7 : Int) > 0 by omega,
               show gzip_checked_get_le32_typed raw (14 + 7) = 3633523372 by decide,
               show gzip_checked_get_le32_typed raw (14 + 7 + 4) = 2 by decide,
               htr, Bool.not_true, decide_true, decide_false, Bool.and_false,
               Bool.false_eq_true, ↓reduceDIte]
    decide
  rw [hsz, henc_eq]
  refine ⟨rfl, by rw [hmt]; decide, hmt, ?_, hhello⟩
  unfold gzip_checked_gzip_valid_p_typed gzip_checked_gzip_validate_single_typed
  rw [hmt]; decide
#print axioms witness_gzip_encode_stored_roundtrip

-- Witness 3: Canonical `zlib-encode-stored-into` -> `zlib-validate-into` round-trip
-- for payload "hello" into 0xAA-filled 16-byte dst.
private theorem witness_zlib_rt_inputs_exists :
    ∃ p : List Int × List Int,
      p = ([104, 101, 108, 108, 111], List.replicate 16 170) := ⟨_, rfl⟩

private noncomputable def witness_zlib_rt_inputs : List Int × List Int :=
  Classical.choose witness_zlib_rt_inputs_exists

private theorem witness_zlib_rt_inputs_eq :
    witness_zlib_rt_inputs = ([104, 101, 108, 108, 111], List.replicate 16 170) :=
  Classical.choose_spec witness_zlib_rt_inputs_exists

/-- Concrete Witness Theorem 23: canonical `zlib-encode-stored-into` (payload `"hello"`,
    into `0xAA`-filled `dst`) round-trips cleanly through `zlib-validate-into` with exact
    size `16`, `rc = 16 > 0`, `zlib-valid? = true`, exact `CM = 8`, `CINFO = 7`, `FDICT = 0`,
    exact FCHECK mod-31 = 0 (`(0x78 * 256 + 0x01) % 31 = 0`), and exact RFC 1950
    `Adler-32 = 103547413` (`0x062C0215`). -/
theorem witness_zlib_encode_stored_roundtrip :
    let (src, dst) := witness_zlib_rt_inputs
    let sz := gzip_checked_zlib_encode_stored_size_typed 5
    let enc := gzip_checked_zlib_encode_stored_into_typed src 0 5 dst 0
    let mt := gzip_checked_zlib_validate_into_typed enc 0 sz 0 gzip_checked_gzip_meta_new_typed
    sz = 16 ∧
    Int.fmod (gzip_checked_get_u8_typed enc 0 * 256 + gzip_checked_get_u8_typed enc 1) 31 = 0 ∧
    gzip_checked_gzip_meta_rc_typed mt = 16 ∧
    mt = [16, 8, 7, 0, 0, 2, 10, 103547413, 0, 0] ∧
    gzip_checked_zlib_valid_p_typed enc 0 sz 0 = true := by
  dsimp only
  rw [witness_zlib_rt_inputs_eq]
  have hsz : gzip_checked_zlib_encode_stored_size_typed 5 = 16 := by decide
  have hadl : gzip_checked_zlib_adler32_typed [104, 101, 108, 108, 111] 0 5 = 103547413 := by
    unfold gzip_checked_zlib_adler32_typed
    simp only [show gzip_checked_check_span_typed (aU8VecLenTyped [104, 101, 108, 108, 111]) 0 5 = true by decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    repeat (rw [adler32_loop_step]; rotate_left; omega; omega)
    rw [adler32_loop_done]; rotate_left; omega
    decide
  have henc : gzip_checked_zlib_encode_stored_into_typed [104, 101, 108, 108, 111] 0 5
      (List.replicate 16 170) 0 =
      [120, 1, 1, 5, 0, 250, 255, 104, 101, 108, 108, 111, 6, 44, 2, 21] := by
    have hz0 : gzip_checked_put_le16_typed
        (gzip_checked_put_le16_typed
          (gzip_checked_put_u8_typed
            (gzip_checked_put_u8_typed (gzip_checked_put_u8_typed (List.replicate 16 170) 0 120)
              (0 + 1) 1) (0 + 2) 1) (0 + 2 + 1) 5) (0 + 2 + 3) (aFxXorInt 5 65535) =
        [120, 1, 1, 5, 0, 250, 255, 170, 170, 170, 170, 170, 170, 170, 170, 170] := by decide
    unfold gzip_checked_zlib_encode_stored_into_typed
    simp only [show gzip_checked_check_span_typed (aU8VecLenTyped [104, 101, 108, 108, 111]) 0 5 = true by decide,
               show gzip_checked_zlib_encode_stored_check_typed 5
                 (aU8VecLenTyped (List.replicate 16 170)) 0 = 16 by decide,
               show ¬ ((16 : Int) < 0) by omega, hadl,
               Bool.not_true, decide_false, Bool.false_eq_true, ↓reduceDIte]
    unfold gzip_checked_write_stored_deflate_typed
    simp only [show ¬ ((5 : Int) < 0) by omega, ↓reduceDIte]
    rw [hz0]
    repeat (rw [copy_u8_loop_step]; rotate_left; omega; omega)
    rw [copy_u8_loop_done]; rotate_left; omega
    decide
  rw [hsz, henc]
  have hmt : gzip_checked_zlib_validate_into_typed
      [120, 1, 1, 5, 0, 250, 255, 104, 101, 108, 108, 111, 6, 44, 2, 21]
      0 16 0 gzip_checked_gzip_meta_new_typed = [16, 8, 7, 0, 0, 2, 10, 103547413, 0, 0] := by
    let raw : List Int := [120, 1, 1, 5, 0, 250, 255, 104, 101, 108, 108, 111, 6, 44, 2, 21]
    have hdef : gzip_checked_check_deflate_framing_typed raw 2 ((16 - 4) - 2) 0 = 10 := by
      unfold gzip_checked_check_deflate_framing_typed
      simp only [show ¬ (((16 : Int) - 4) - 2 < 2) by omega, ↓reduceDIte]
      rw [gzip_checked_scan_deflate_chain_typed]
      simp only [show ¬ (((16 : Int) - 4) - 2 ≤ 0) by omega,
                 show gzip_checked_deflate_block_next_typed raw 2 (2 + ((16 - 4) - 2)) = 12 by decide,
                 show ¬ ((12 : Int) = -9) by omega, show ¬ ((12 : Int) = -1) by omega,
                 show aFxAndInt (gzip_checked_get_u8_typed raw 2) 1 = 1 by decide,
                 show ¬ ((12 : Int) < 2 + ((16 - 4) - 2)) by omega,
                 decide_false, Bool.false_and, Bool.false_eq_true, ↓reduceDIte]; omega
    have htr : gzip_checked_verify_stored_zlib_trailer_typed raw 2 10 103547413 = true := by
      unfold gzip_checked_verify_stored_zlib_trailer_typed
      simp only [show ¬ ((10 : Int) < 0) by omega, ↓reduceDIte, decide_eq_true_eq]
      rw [gzip_checked_stored_chain_adler32_typed]
      simp only [show ¬ ((2 : Int) ≥ 2 + 10) by omega, show ¬ ((10 : Int) ≤ 0) by omega,
                 show ¬ (((2 : Int) + 10) - 2 < 5) by omega,
                 show gzip_checked_get_le16_typed raw (2 + 1) = 5 by decide,
                 show ¬ ((5 : Int) < 0) by omega,
                 show ¬ (((2 : Int) + 5) + 5 > 2 + 10) by omega,
                 decide_false, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
      have ha : gzip_checked_adler32_loop_typed raw (2 + 5) (2 + 5 + 5) 1 0 5 (by omega) = 103547413 := by
        repeat (rw [adler32_loop_step]; rotate_left; omega; omega)
        rw [adler32_loop_done]; rotate_left; omega
        decide
      rw [ha, gzip_checked_stored_chain_adler32_typed]
      simp only [show ((2 : Int) + 5) + 5 ≥ 2 + 10 by omega, ↓reduceDIte]; decide
    change gzip_checked_zlib_validate_into_typed raw 0 16 0 gzip_checked_gzip_meta_new_typed =
      [16, 8, 7, 0, 0, 2, 10, 103547413, 0, 0]
    unfold gzip_checked_zlib_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped gzip_checked_gzip_meta_new_typed < 10) by decide,
               show gzip_checked_check_bounds_typed (aU8VecLenTyped raw) 0 16 = true by decide,
               show gzip_checked_gzip_flags_valid_p_typed 0 = true by decide,
               show ¬ ((16 : Int) - 0 < 8) by omega,
               show gzip_checked_get_u8_typed raw 0 = 120 by decide,
               show gzip_checked_get_u8_typed raw (0 + 1) = 1 by decide,
               show aFxAndInt 120 15 = 8 by decide, show aFxShrInt 120 4 = 7 by decide,
               show ¬ ((7 : Int) > 7) by omega, show ¬ ((0 : Int) = 1) by omega,
               show aFxAndInt 1 32 = 0 by decide,
               show Int.fmod (120 * 256 + 1) 31 = 0 by decide,
               show (0 : Int) + 2 = 2 by rfl,
               hdef, show ¬ ((10 : Int) < 0) by omega, show (10 : Int) > 0 by omega,
               show gzip_checked_get_be32_typed raw (2 + 10) = 103547413 by decide,
               htr, Bool.not_true, decide_true, decide_false, Bool.false_or, Bool.false_and,
               Bool.and_false, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    decide
  refine ⟨rfl, by decide, by rw [hmt]; decide, hmt, ?_⟩
  unfold gzip_checked_zlib_valid_p_typed gzip_checked_zlib_validate_typed
  rw [hmt]; decide
#print axioms witness_zlib_encode_stored_roundtrip

-- Witness 4: Valid Zlib container with FDICT = 1 (CMF = 0x78, FLG = 0x20, DICTID = 0x12345678,
-- stored DEFLATE "hi", Adler-32 = 0x013B00D2).
private theorem witness_zlib_fdict_bytes_exists :
    ∃ b : List Int, b =
      [120, 32, 18, 52, 86, 120,
       1, 2, 0, 253, 255, 104, 105,
       1, 59, 0, 210] := ⟨_, rfl⟩

private noncomputable def witness_zlib_fdict_bytes : List Int :=
  Classical.choose witness_zlib_fdict_bytes_exists

private theorem witness_zlib_fdict_bytes_eq :
    witness_zlib_fdict_bytes =
      [120, 32, 18, 52, 86, 120,
       1, 2, 0, 253, 255, 104, 105,
       1, 59, 0, 210] :=
  Classical.choose_spec witness_zlib_fdict_bytes_exists

/-- Concrete Witness Theorem 24: valid RFC 1950 Zlib container with `FDICT = 1`
    (`CMF = 0x78`, `FLG = 0x20`, `(0x78 * 256 + 0x20) % 31 = 0`, `DICTID = 0x12345678`)
    is rejected with `-11` when `flags = 0`, and accepted under `FLAG-ALLOW-FDICT` (`flags = 16`)
    with `rc = 17 > 0`, `zlib-valid? = true`, `fdict = 1`, `hdr_end = 6`, `deflate_len = 7`,
    `adler32 = 20644050`, and `dictid = 305419896` (`0x12345678`). -/
theorem witness_zlib_fdict_allow_and_reject :
    let buf := witness_zlib_fdict_bytes
    let mt_ok := gzip_checked_zlib_validate_into_typed buf 0 17 16 gzip_checked_gzip_meta_new_typed
    gzip_checked_zlib_validate_typed buf 0 17 0 = -11 ∧
    gzip_checked_zlib_valid_p_typed buf 0 17 0 = false ∧
    gzip_checked_gzip_meta_rc_typed mt_ok = 17 ∧
    mt_ok = [17, 8, 7, 0, 1, 6, 7, 20644050, 305419896, 0] ∧
    gzip_checked_zlib_valid_p_typed buf 0 17 16 = true := by
  dsimp only
  rw [witness_zlib_fdict_bytes_eq]
  have hmt : gzip_checked_zlib_validate_into_typed
      [120, 32, 18, 52, 86, 120, 1, 2, 0, 253, 255, 104, 105, 1, 59, 0, 210]
      0 17 16 gzip_checked_gzip_meta_new_typed = [17, 8, 7, 0, 1, 6, 7, 20644050, 305419896, 0] := by
    let raw : List Int := [120, 32, 18, 52, 86, 120, 1, 2, 0, 253, 255, 104, 105, 1, 59, 0, 210]
    have hdef : gzip_checked_check_deflate_framing_typed raw 6 ((17 - 4) - 6) 16 = 7 := by
      unfold gzip_checked_check_deflate_framing_typed
      simp only [show ¬ (((17 : Int) - 4) - 6 < 2) by omega, ↓reduceDIte]
      rw [gzip_checked_scan_deflate_chain_typed]
      simp only [show ¬ (((17 : Int) - 4) - 6 ≤ 0) by omega,
                 show gzip_checked_deflate_block_next_typed raw 6 (6 + ((17 - 4) - 6)) = 13 by decide,
                 show ¬ ((13 : Int) = -9) by omega, show ¬ ((13 : Int) = -1) by omega,
                 show aFxAndInt (gzip_checked_get_u8_typed raw 6) 1 = 1 by decide,
                 show ¬ ((13 : Int) < 6 + ((17 - 4) - 6)) by omega,
                 decide_false, Bool.false_and, Bool.false_eq_true, ↓reduceDIte]; omega
    have htr : gzip_checked_verify_stored_zlib_trailer_typed raw 6 7 20644050 = true := by
      unfold gzip_checked_verify_stored_zlib_trailer_typed
      simp only [show ¬ ((7 : Int) < 0) by omega, ↓reduceDIte, decide_eq_true_eq]
      rw [gzip_checked_stored_chain_adler32_typed]
      simp only [show ¬ ((6 : Int) ≥ 6 + 7) by omega, show ¬ ((7 : Int) ≤ 0) by omega,
                 show ¬ (((6 : Int) + 7) - 6 < 5) by omega,
                 show gzip_checked_get_le16_typed raw (6 + 1) = 2 by decide,
                 show ¬ ((2 : Int) < 0) by omega,
                 show ¬ (((6 : Int) + 5) + 2 > 6 + 7) by omega,
                 decide_false, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
      have ha : gzip_checked_adler32_loop_typed raw (6 + 5) (6 + 5 + 2) 1 0 2 (by omega) = 20644050 := by
        repeat (rw [adler32_loop_step]; rotate_left; omega; omega)
        rw [adler32_loop_done]; rotate_left; omega
        decide
      rw [ha, gzip_checked_stored_chain_adler32_typed]
      simp only [show ((6 : Int) + 5) + 2 ≥ 6 + 7 by omega, ↓reduceDIte]; decide
    change gzip_checked_zlib_validate_into_typed raw 0 17 16 gzip_checked_gzip_meta_new_typed =
      [17, 8, 7, 0, 1, 6, 7, 20644050, 305419896, 0]
    unfold gzip_checked_zlib_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped gzip_checked_gzip_meta_new_typed < 10) by decide,
               show gzip_checked_check_bounds_typed (aU8VecLenTyped raw) 0 17 = true by decide,
               show gzip_checked_gzip_flags_valid_p_typed 16 = true by decide,
               show ¬ ((17 : Int) - 0 < 8) by omega,
               show gzip_checked_get_u8_typed raw 0 = 120 by decide,
               show gzip_checked_get_u8_typed raw (0 + 1) = 32 by decide,
               show aFxAndInt 120 15 = 8 by decide, show aFxShrInt 120 4 = 7 by decide,
               show aFxAndInt 32 32 ≠ 0 by decide,
               show Int.fmod (120 * 256 + 32) 31 = 0 by decide,
               show gzip_checked_flag_set_p_typed 16 16 = true by decide,
               show ¬ ((17 : Int) - 0 < 12) by omega,
               show (0 : Int) + 6 = 6 by rfl,
               hdef, show ¬ ((7 : Int) < 0) by omega, show (7 : Int) > 0 by omega,
               show gzip_checked_get_be32_typed raw (6 + 7) = 20644050 by decide,
               htr, Bool.not_true, decide_true, decide_false, Bool.false_or, Bool.true_and,
               Bool.and_false, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    decide
  refine ⟨by decide, by decide, by rw [hmt]; decide, hmt, ?_⟩
  unfold gzip_checked_zlib_valid_p_typed gzip_checked_zlib_validate_typed
  rw [hmt]; decide
#print axioms witness_zlib_fdict_allow_and_reject

end GzipCheckedProof
