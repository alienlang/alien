-- @alien-proof: extracted
/-
  WavCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero custom axioms,
  pure typed extraction) formal proofs for `lib/wav_checked.aln` (RIFF/WAVE PCM,
  IEEE-Float & WAVE_FORMAT_EXTENSIBLE Audio Validator and Checked Canonical
  PCM16 LE Encoder), extracted mechanically into `WavCheckedExtracted.lean` (41/41 typed roots).
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import WavCheckedExtracted

namespace WavCheckedProof
open AlienPrelude WavCheckedExtracted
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
    aI64VecLenTyped (wav_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold wav_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (wav_checked_put_i64_typed mt i v) i = v := by
  unfold wav_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (wav_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold wav_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (wav_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold wav_checked_meta_write_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (wav_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold wav_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_write_rc (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    wav_checked_wav_meta_rc_typed
      (wav_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 := by
  have hlen := meta_write_len mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9
  unfold wav_checked_wav_meta_rc_typed wav_checked_get_i64_typed
  rw [hlen]
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
  exact meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)

private theorem meta_fail_rc_typed (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    wav_checked_wav_meta_rc_typed (wav_checked_meta_fail_typed mt e) = e := by
  unfold wav_checked_meta_fail_typed
  exact meta_write_rc mt hm _ _ _ _ _ _ _ _ _ _

private theorem clear_short_meta_loop_len (mt : List Int) (rem : Int) (hrem : rem ≥ 0) :
    aI64VecLenTyped (wav_checked_clear_short_meta_loop_typed mt rem hrem) = aI64VecLenTyped mt := by
  fun_induction wav_checked_clear_short_meta_loop_typed mt rem hrem
  · rfl
  · rename_i ih
    rw [ih, put_i64_len]

private theorem clear_short_meta_loop_ref (mt : List Int) (rem : Int) (hrem : rem ≥ 0) (j : Int)
    (hj0 : 0 ≤ j) (hj1 : j < rem) (hrem_le : rem ≤ aI64VecLenTyped mt) :
    aI64VecRefTyped (wav_checked_clear_short_meta_loop_typed mt rem hrem) j = -1 := by
  fun_induction wav_checked_clear_short_meta_loop_typed mt rem hrem generalizing j
  · omega
  · rename_i mt1 rem1 hrem1 hgt ih
    by_cases hjeq : j = rem1 - 1
    · subst hjeq
      have hne_loop : ∀ (m : List Int) (r : Int) (hr : r ≥ 0) (k : Int),
          0 ≤ k → r ≤ k →
          aI64VecRefTyped (wav_checked_clear_short_meta_loop_typed m r hr) k = aI64VecRefTyped m k := by
        intro m r hr
        fun_induction wav_checked_clear_short_meta_loop_typed m r hr
        · intro k _ _; rfl
        · rename_i m2 r2 hr2 hgt2 ih2
          intro k hk0 hkge
          rw [ih2 k hk0 (by omega), put_i64_ref_ne _ _ _ _ hk0 (by omega)]
      rw [hne_loop _ _ _ (rem1 - 1) (by omega) (by omega)]
      exact put_i64_ref_same mt1 (rem1 - 1) (-1) (by omega) (by omega)
    · exact ih j hj0 (by omega) (by rw [put_i64_len]; omega)

private theorem clear_short_meta_len (mt : List Int) :
    aI64VecLenTyped (wav_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt := by
  unfold wav_checked_clear_short_meta_typed; dsimp only; split
  · rfl
  · exact clear_short_meta_loop_len mt (aI64VecLenTyped mt) (by omega)

private theorem clear_short_meta_ref (mt : List Int) (j : Int)
    (hj0 : 0 ≤ j) (hj1 : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (wav_checked_clear_short_meta_typed mt) j = -1 := by
  unfold wav_checked_clear_short_meta_typed; dsimp only
  simp only [show ¬ (aI64VecLenTyped mt ≤ 0) by omega, ↓reduceDIte]
  exact clear_short_meta_loop_ref mt (aI64VecLenTyped mt) (by omega) j hj0 hj1 (by omega)

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem put_u8_len (xs : List Int) (i v : Int) :
    aU8VecLenTyped (wav_checked_put_u8_typed xs i v) = aU8VecLenTyped xs := by
  unfold wav_checked_put_u8_typed; split
  · exact u8Len_set xs i v
  · rfl

private theorem put_le16_len (xs : List Int) (p v : Int) :
    aU8VecLenTyped (wav_checked_put_le16_typed xs p v) = aU8VecLenTyped xs := by
  unfold wav_checked_put_le16_typed; repeat rw [put_u8_len]

private theorem put_le32_len (xs : List Int) (p v : Int) :
    aU8VecLenTyped (wav_checked_put_le32_typed xs p v) = aU8VecLenTyped xs := by
  unfold wav_checked_put_le32_typed; repeat rw [put_u8_len]

private theorem write_pcm16_header_len (dst : List Int) (p ch rate db : Int) :
    aU8VecLenTyped (wav_checked_write_pcm16_header_typed dst p ch rate db) = aU8VecLenTyped dst := by
  unfold wav_checked_write_pcm16_header_typed
  dsimp only
  repeat (first | rw [put_le32_len] | rw [put_le16_len])

private theorem copy_pcm_loop_len (dst : List Int) (dp : Int) (src : List Int) (sp rem : Int)
    (hrem : rem ≥ 0) :
    aU8VecLenTyped (wav_checked_copy_pcm_loop_typed dst dp src sp rem hrem) = aU8VecLenTyped dst := by
  fun_induction wav_checked_copy_pcm_loop_typed dst dp src sp rem hrem
  · rfl
  · rename_i ih
    rw [ih, put_u8_len]

private theorem get_u8_put_u8_same (xs : List Int) (i v : Int)
    (hi0 : 0 ≤ i) (hi1 : i < aU8VecLenTyped xs) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    wav_checked_get_u8_typed (wav_checked_put_u8_typed xs i v) i = v := by
  have hlen := put_u8_len xs i v
  unfold wav_checked_get_u8_typed wav_checked_put_u8_typed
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
    wav_checked_get_u8_typed (wav_checked_put_u8_typed xs i v) j = wav_checked_get_u8_typed xs j := by
  unfold wav_checked_put_u8_typed
  split
  · rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    unfold wav_checked_get_u8_typed
    rw [u8Len_set]
    split
    · rename_i hj
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hj
      unfold aU8VecRefTyped aU8VecSetTyped
      simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
                 List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]
    · rfl
  · rfl

private theorem get_u8_put_le16_disjoint (xs : List Int) (p j v : Int)
    (hdisj : j < p ∨ p + 2 ≤ j) :
    wav_checked_get_u8_typed (wav_checked_put_le16_typed xs p v) j =
      wav_checked_get_u8_typed xs j := by
  unfold wav_checked_put_le16_typed
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_u8_put_le32_disjoint (xs : List Int) (p j v : Int)
    (hdisj : j < p ∨ p + 4 ≤ j) :
    wav_checked_get_u8_typed (wav_checked_put_le32_typed xs p v) j =
      wav_checked_get_u8_typed xs j := by
  unfold wav_checked_put_le32_typed
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_u8_copy_pcm_loop_lt (dst : List Int) (dp : Int) (src : List Int) (sp rem j : Int)
    (hrem : rem ≥ 0) (hj : j < dp) :
    wav_checked_get_u8_typed (wav_checked_copy_pcm_loop_typed dst dp src sp rem hrem) j =
      wav_checked_get_u8_typed dst j := by
  fun_induction wav_checked_copy_pcm_loop_typed dst dp src sp rem hrem
  · rfl
  · rename_i ih
    rw [ih (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_u8_bounds (buf : List Int) (i : Int) :
    0 ≤ wav_checked_get_u8_typed buf i ∧ wav_checked_get_u8_typed buf i ≤ 255 := by
  unfold wav_checked_get_u8_typed
  split
  · unfold aU8VecRefTyped aU8Wrap; dsimp only; split <;> (try split) <;> omega
  · omega

private theorem get_le16_bounds (buf : List Int) (p : Int) :
    0 ≤ wav_checked_get_le16_typed buf p ∧ wav_checked_get_le16_typed buf p ≤ 65535 := by
  unfold wav_checked_get_le16_typed
  have h0 := get_u8_bounds buf p
  have h1 := get_u8_bounds buf (p + 1)
  omega

private theorem get_le32_bounds (buf : List Int) (p : Int) :
    0 ≤ wav_checked_get_le32_typed buf p ∧ wav_checked_get_le32_typed buf p ≤ 4294967295 := by
  unfold wav_checked_get_le32_typed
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

/-! ## Section 2: Universal Structural & Anti-CVE Theorems (Theorems 1..18) -/

/-- Universal Theorem 1: exact specification of `wav-flags-valid?` (`0 <= flags <= 31`),
    `flag-set?` for bits `{1, 2, 4, 8, 16}`, overflow-free `check-bounds`/`check-span`,
    and total byte/LE16/LE32 load bounds. -/
theorem wav_flags_and_bounds_exact_universal (buf : List Int) (flags bit n pos end_ k i p : Int) :
    (wav_checked_wav_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 31) ∧
    (wav_checked_flag_set_p_typed flags 1 = true ↔ Int.fmod flags 2 = 1) ∧
    (wav_checked_flag_set_p_typed flags 2 = true ↔ Int.fmod (Int.fdiv flags 2) 2 = 1) ∧
    (wav_checked_flag_set_p_typed flags 4 = true ↔ Int.fmod (Int.fdiv flags 4) 2 = 1) ∧
    (wav_checked_flag_set_p_typed flags 8 = true ↔ Int.fmod (Int.fdiv flags 8) 2 = 1) ∧
    (wav_checked_flag_set_p_typed flags 16 = true ↔ Int.fmod (Int.fdiv flags 16) 2 = 1) ∧
    (bit ≠ 1 → bit ≠ 2 → bit ≠ 4 → bit ≠ 8 → bit ≠ 16 →
      wav_checked_flag_set_p_typed flags bit = false) ∧
    (wav_checked_check_bounds_typed n pos end_ = true ↔ 0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ n) ∧
    (wav_checked_check_span_typed n pos k = true ↔ 0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ k ∧ k ≤ n - pos) ∧
    (0 ≤ wav_checked_get_u8_typed buf i ∧ wav_checked_get_u8_typed buf i ≤ 255) ∧
    (0 ≤ wav_checked_get_le16_typed buf p ∧ wav_checked_get_le16_typed buf p ≤ 65535) ∧
    (0 ≤ wav_checked_get_le32_typed buf p ∧ wav_checked_get_le32_typed buf p ≤ 4294967295) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, get_u8_bounds buf i, get_le16_bounds buf p, get_le32_bounds buf p⟩
  · simp only [wav_checked_wav_flags_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq]
  · unfold wav_checked_flag_set_p_typed; simp
  · unfold wav_checked_flag_set_p_typed; simp
  · unfold wav_checked_flag_set_p_typed; simp
  · unfold wav_checked_flag_set_p_typed; simp
  · unfold wav_checked_flag_set_p_typed; simp
  · intro h1 h2 h4 h8 h16
    unfold wav_checked_flag_set_p_typed
    simp only [h1, h2, h4, h8, h16, ↓reduceDIte]
  · unfold wav_checked_check_bounds_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega
  · unfold wav_checked_check_span_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega

/-- Universal Theorem 2: undersized `meta` (`len < 10`) safety across `wav-meta-rc`,
    `wav-parse-fmt-into`, and `wav-validate-into` (clearing all existing `0..len(meta)-1`
    slots to `-1` via `clear-short-meta`), `wav-meta-new` length 10, and reuse
    hygiene (`meta-fail` clears all slots `1..9` to `-1` and `meta-write` overwrites all 10
    slots independently of stale contents). -/
theorem wav_meta_undersized_and_reuse_hygiene_universal
    (mt : List Int) (err s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped wav_checked_wav_meta_new_typed = 10 ∧
    wav_checked_wav_meta_rc_typed wav_checked_wav_meta_new_typed = -1 ∧
    (aI64VecLenTyped mt < 10 →
      wav_checked_wav_meta_rc_typed mt = -1 ∧
      aI64VecLenTyped (wav_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt ∧
      wav_checked_wav_meta_rc_typed (wav_checked_clear_short_meta_typed mt) = -1 ∧
      (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped mt →
        aI64VecRefTyped (wav_checked_clear_short_meta_typed mt) j = -1) ∧
      wav_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 = mt ∧
      wav_checked_meta_fail_typed mt err = mt) ∧
    (∀ (buf : List Int) (off clen flags mch mr : Int),
      aI64VecLenTyped mt < 10 →
      wav_checked_wav_parse_fmt_into_typed buf off clen flags mch mr mt =
        wav_checked_clear_short_meta_typed mt) ∧
    (∀ (buf : List Int) (pos end_ flags mch mr mf md mc : Int),
      aI64VecLenTyped mt < 10 →
      wav_checked_wav_validate_into_typed buf pos end_ flags mch mr mf md mc mt =
        wav_checked_clear_short_meta_typed mt) ∧
    aI64VecLenTyped (wav_checked_meta_fail_typed mt err) = aI64VecLenTyped mt ∧
    (10 ≤ aI64VecLenTyped mt →
      wav_checked_wav_meta_rc_typed (wav_checked_meta_fail_typed mt err) = err ∧
      aI64VecRefTyped (wav_checked_meta_fail_typed mt err) 0 = err ∧
      (∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped (wav_checked_meta_fail_typed mt err) j = -1) ∧
      (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 → ∀ j : Int, 0 ≤ j → j < 10 →
        aI64VecRefTyped (wav_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j =
        aI64VecRefTyped (wav_checked_meta_write_typed mt2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j)) := by
  have hflen : aI64VecLenTyped (wav_checked_meta_fail_typed mt err) = aI64VecLenTyped mt := by
    unfold wav_checked_meta_fail_typed; exact meta_write_len mt _ _ _ _ _ _ _ _ _ _
  refine ⟨by decide, by decide, ?_, ?_, ?_, hflen, ?_⟩
  · intro hlt
    refine ⟨?_, clear_short_meta_len mt, ?_, fun j hj0 hj1 => clear_short_meta_ref mt j hj0 hj1, ?_, ?_⟩
    · unfold wav_checked_wav_meta_rc_typed; simp only [hlt, ↓reduceDIte]
    · unfold wav_checked_wav_meta_rc_typed; rw [clear_short_meta_len]; simp only [hlt, ↓reduceDIte]
    · unfold wav_checked_meta_write_typed; simp only [hlt, ↓reduceDIte]
    · unfold wav_checked_meta_fail_typed wav_checked_meta_write_typed; simp only [hlt, ↓reduceDIte]
  · intro buf off clen flags mch mr hlt
    unfold wav_checked_wav_parse_fmt_into_typed; simp only [hlt, ↓reduceDIte]
  · intro buf pos end_ flags mch mr mf md mc hlt
    unfold wav_checked_wav_validate_into_typed; simp only [hlt, ↓reduceDIte]
  · intro hge
    have href : ∀ j : Int, 0 ≤ j → j < 10 →
        aI64VecRefTyped (wav_checked_meta_fail_typed mt err) j = if j = 0 then err else -1 := by
      intro j hj0 hj1
      unfold wav_checked_meta_fail_typed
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
    any missing/truncated/mismatched 12-byte RIFF/WAVE header (`< 12 B`, bad `"RIFF"` or
    `"WAVE"` magic, `riff_size < 4`, or `8 + riff_size > avail`) fails closed with `-2`. -/
theorem wav_validate_bad_args_and_header_universal
    (buf mt : List Int) (pos end_ flags mch mr mf md mc : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    ((pos < 0 ∨ end_ < pos ∨ end_ > aU8VecLenTyped buf ∨ flags < 0 ∨ flags > 31 ∨
      mch < 0 ∨ mch > 64 ∨ mr < 0 ∨ mr > 768000 ∨ mf < 0 ∨ md < 0 ∨ mc < 0) →
      wav_checked_wav_validate_into_typed buf pos end_ flags mch mr mf md mc mt =
        wav_checked_meta_fail_typed mt (-1)) ∧
    (0 ≤ pos → pos ≤ end_ → end_ ≤ aU8VecLenTyped buf → 0 ≤ flags → flags ≤ 31 →
     0 ≤ mch → mch ≤ 64 → 0 ≤ mr → mr ≤ 768000 → 0 ≤ mf → 0 ≤ md → 0 ≤ mc →
     (end_ - pos < 12 ∨
      wav_checked_get_le32_typed buf pos ≠ 1179011410 ∨
      wav_checked_get_le32_typed buf (pos + 8) ≠ 1163280727 ∨
      wav_checked_get_le32_typed buf (pos + 4) < 4 ∨
      8 + wav_checked_get_le32_typed buf (pos + 4) > end_ - pos) →
      wav_checked_wav_has_riff_wave_p_typed buf pos end_ = false ∧
      wav_checked_wav_validate_into_typed buf pos end_ flags mch mr mf md mc mt =
        wav_checked_meta_fail_typed mt (-2)) := by
  have hlen_nn : 0 ≤ aU8VecLenTyped buf := by
    unfold aU8VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _
  constructor
  · intro hbad
    unfold wav_checked_wav_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
    have hcond : (if _h : (!wav_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
      else if _h : (!wav_checked_wav_flags_valid_p_typed flags) = true then true
      else if _h : mch < 0 then true
      else if _h : mch > 64 then true
      else if _h : mr < 0 then true
      else if _h : mr > 768000 then true
      else if _h : mf < 0 then true
      else if _h : md < 0 then true
      else decide (mc < 0)) = true := by
      unfold wav_checked_check_bounds_typed wav_checked_wav_flags_valid_p_typed
      by_cases hb : pos < 0 ∨ end_ < pos ∨ end_ > aU8VecLenTyped buf
      · have hcb : ((((decide (aU8VecLenTyped buf ≥ 0)) && (decide (pos ≥ 0))) &&
                     (decide (pos ≤ end_))) && (decide (end_ ≤ aU8VecLenTyped buf))) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hcb, Bool.not_false, ↓reduceDIte]
      · by_cases hf : flags < 0 ∨ flags > 31
        · have hfl : ((decide (flags ≥ 0)) && (decide (flags ≤ 31))) = false := by
            simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
          simp only [hfl, Bool.not_false, ↓reduceDIte]; split <;> rfl
        · repeat (first | (split; rfl) | (split; omega) | (simp only [decide_eq_true_eq]; omega))
    simp only [hcond, ↓reduceDIte]
  · intro hp hpe he hf0 hf1 hmch0 hmch1 hmr0 hmr1 hmf hmd hmc hbad
    have hriff_false : wav_checked_wav_has_riff_wave_p_typed buf pos end_ = false := by
      unfold wav_checked_wav_has_riff_wave_p_typed
      split
      · split
        · split
          · split
            · dsimp only
              simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
              omega
            · rfl
          · rfl
        · rfl
      · rfl
    refine ⟨hriff_false, ?_⟩
    unfold wav_checked_wav_validate_into_typed
    have hcb : wav_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
      unfold wav_checked_check_bounds_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfl : wav_checked_wav_flags_valid_p_typed flags = true := by
      unfold wav_checked_wav_flags_valid_p_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfl, Bool.not_true,
               Bool.false_eq_true, show ¬ (mch < 0) by omega, show ¬ (mch > 64) by omega,
               show ¬ (mr < 0) by omega, show ¬ (mr > 768000) by omega,
               show ¬ (mf < 0) by omega, show ¬ (md < 0) by omega,
               show ¬ (mc < 0) by omega, decide_false, hriff_false, Bool.not_false, ↓reduceDIte]

/-- Universal Theorem 4: exact EOF finalization in `finish-scan`: missing `"fmt "` or `"data"`
    fails with `-4`, trailing bytes after `riff_end` without `FLAG-ALLOW-TRAILING` (`bit 1`)
    fail with `-12`, and otherwise all 10 metadata slots are populated with `riff_end`. -/
theorem wav_finish_scan_missing_and_trailing_universal
    (riff_end end_ flags fmt_tag ch rate bits align data_off data_size nframes : Int)
    (mt : List Int) :
    ((fmt_tag ≤ 0 ∨ data_off < 0) →
      wav_checked_finish_scan_typed riff_end end_ flags fmt_tag ch rate bits align
        data_off data_size nframes mt = wav_checked_meta_fail_typed mt (-4)) ∧
    (fmt_tag > 0 → data_off ≥ 0 → riff_end < end_ →
     wav_checked_flag_set_p_typed flags 1 = false →
      wav_checked_finish_scan_typed riff_end end_ flags fmt_tag ch rate bits align
        data_off data_size nframes mt = wav_checked_meta_fail_typed mt (-12)) ∧
    (fmt_tag > 0 → data_off ≥ 0 →
     (riff_end ≥ end_ ∨ wav_checked_flag_set_p_typed flags 1 = true) →
      wav_checked_finish_scan_typed riff_end end_ flags fmt_tag ch rate bits align
        data_off data_size nframes mt =
        wav_checked_meta_write_typed mt riff_end fmt_tag ch rate bits align
          data_off data_size nframes riff_end) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hmiss
    unfold wav_checked_finish_scan_typed
    have hc : ((decide (fmt_tag ≤ 0)) || (decide (data_off < 0))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, ↓reduceDIte]
  · intro hfmt hdata hlt hnoflag
    unfold wav_checked_finish_scan_typed
    have hc : ((decide (fmt_tag ≤ 0)) || (decide (data_off < 0))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, hlt, hnoflag, Bool.not_false, ↓reduceDIte]
  · intro hfmt hdata htrail
    unfold wav_checked_finish_scan_typed
    have hc : ((decide (fmt_tag ≤ 0)) || (decide (data_off < 0))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    rcases htrail with hge | hflag
    · simp only [show ¬ (riff_end < end_) by omega, ↓reduceDIte, Bool.false_eq_true]
    · by_cases hlt : riff_end < end_
      · simp only [hlt, hflag, Bool.not_true, ↓reduceDIte, Bool.false_eq_true]
      · simp only [hlt, ↓reduceDIte, Bool.false_eq_true]

/-- Universal Theorem 5: exact chunk framing in `check-chunk-next`: `< 8 B` header truncation
    (`-3`), payload exceeding `riff_end` (`-3`), even-size exact advance, odd-size 1-byte pad
    advance when `< riff_end`, and odd-size at exact EOF gated by `FLAG-ALLOW-UNPADDED-EOF`
    (`bit 2`, else `-3`). -/
theorem wav_chunk_framing_truncation_and_pad_universal
    (buf : List Int) (cur riff_end flags : Int) :
    let ck_size := wav_checked_get_le32_typed buf (cur + 4)
    let payload_end := cur + 8 + ck_size
    ((riff_end - cur < 8 ∨ ck_size > riff_end - (cur + 8)) →
      wav_checked_check_chunk_next_typed buf cur riff_end flags = -3) ∧
    (riff_end - cur ≥ 8 → ck_size ≤ riff_end - (cur + 8) → aFxAndInt ck_size 1 = 0 →
      wav_checked_check_chunk_next_typed buf cur riff_end flags = payload_end) ∧
    (riff_end - cur ≥ 8 → ck_size ≤ riff_end - (cur + 8) → aFxAndInt ck_size 1 ≠ 0 →
     payload_end < riff_end →
      wav_checked_check_chunk_next_typed buf cur riff_end flags = payload_end + 1) ∧
    (riff_end - cur ≥ 8 → ck_size ≤ riff_end - (cur + 8) → aFxAndInt ck_size 1 ≠ 0 →
     payload_end = riff_end →
      wav_checked_check_chunk_next_typed buf cur riff_end flags =
        if wav_checked_flag_set_p_typed flags 2 = true then payload_end else -3) := by
  dsimp only
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold wav_checked_check_chunk_next_typed
    rcases hbad with h1 | h2
    · simp only [h1, ↓reduceDIte]
    · by_cases h1 : riff_end - cur < 8
      · simp only [h1, ↓reduceDIte]
      · simp only [h1, h2, ↓reduceDIte]
  · intro h1 h2 heven
    unfold wav_checked_check_chunk_next_typed
    simp only [show ¬ (riff_end - cur < 8) by omega,
               show ¬ (wav_checked_get_le32_typed buf (cur + 4) > riff_end - (cur + 8)) by omega,
               heven, ↓reduceDIte]
  · intro h1 h2 hodd hlt
    unfold wav_checked_check_chunk_next_typed
    simp only [show ¬ (riff_end - cur < 8) by omega,
               show ¬ (wav_checked_get_le32_typed buf (cur + 4) > riff_end - (cur + 8)) by omega,
               hodd, hlt, ↓reduceDIte]
  · intro h1 h2 hodd heq
    unfold wav_checked_check_chunk_next_typed
    simp only [show ¬ (riff_end - cur < 8) by omega,
               show ¬ (wav_checked_get_le32_typed buf (cur + 4) > riff_end - (cur + 8)) by omega,
               hodd, show ¬ (cur + 8 + wav_checked_get_le32_typed buf (cur + 4) < riff_end) by omega,
               ↓reduceDIte]
    cases hf : wav_checked_flag_set_p_typed flags 2 <;> simp

/-- Universal Theorem 6: chunk-count DoS storm cap (`-11`), cursor overshoot / zero fuel (`-3`),
    and negative `check-chunk-next` framing failure propagation (`-3`) in `scan-chunks-loop`. -/
theorem wav_chunk_storm_dos_cap_universal
    (buf mt : List Int) (cur riff_end end_ flags mch mr mf md mc chunks fmt_tag ch rate bits align
      data_off data_size nframes rem : Int) (hrem : rem ≥ 0) :
    (cur < riff_end → rem > 0 → chunks ≥ mc →
      wav_checked_scan_chunks_loop_typed buf cur riff_end end_ flags mch mr mf md mc
        chunks fmt_tag ch rate bits align data_off data_size nframes mt rem hrem =
        wav_checked_meta_fail_typed mt (-11)) ∧
    ((cur > riff_end ∨ (cur < riff_end ∧ rem ≤ 0)) →
      wav_checked_scan_chunks_loop_typed buf cur riff_end end_ flags mch mr mf md mc
        chunks fmt_tag ch rate bits align data_off data_size nframes mt rem hrem =
        wav_checked_meta_fail_typed mt (-3)) ∧
    (cur < riff_end → rem > 0 → chunks < mc →
     wav_checked_check_chunk_next_typed buf cur riff_end flags < 0 →
      wav_checked_scan_chunks_loop_typed buf cur riff_end end_ flags mch mr mf md mc
        chunks fmt_tag ch rate bits align data_off data_size nframes mt rem hrem =
        wav_checked_meta_fail_typed mt (wav_checked_check_chunk_next_typed buf cur riff_end flags)) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hlt hremp hcap
    unfold wav_checked_scan_chunks_loop_typed
    simp only [show ¬ (cur = riff_end) by omega, show ¬ (cur > riff_end) by omega,
               show ¬ (rem ≤ 0) by omega, hcap, ↓reduceDIte]
  · intro hbad
    unfold wav_checked_scan_chunks_loop_typed
    rcases hbad with hgt | ⟨hlt, hrem0⟩
    · simp only [show ¬ (cur = riff_end) by omega, hgt, ↓reduceDIte]
    · simp only [show ¬ (cur = riff_end) by omega, show ¬ (cur > riff_end) by omega,
                 hrem0, ↓reduceDIte]
  · intro hlt hremp hcap hneg
    unfold wav_checked_scan_chunks_loop_typed
    simp only [show ¬ (cur = riff_end) by omega, show ¬ (cur > riff_end) by omega,
               show ¬ (rem ≤ 0) by omega, show ¬ (chunks ≥ mc) by omega, hneg, ↓reduceDIte]

/-- Universal Theorem 7: strict `"fmt "` / `"data"` structural ordering (`-4`):
    duplicate `"fmt "`, `"fmt "` after `"data"`, `"data"` before `"fmt "`, duplicate `"data"`,
    and missing `"fmt "` or `"data"` at `cur = riff_end` all fail closed with `-4`. -/
theorem wav_fmt_data_ordering_universal
    (buf mt : List Int) (cur riff_end end_ flags mch mr mf md mc chunks fmt_tag ch rate bits align
      data_off data_size nframes rem : Int) (hrem : rem ≥ 0) :
    (cur < riff_end → rem > 0 → chunks < mc →
     0 ≤ wav_checked_check_chunk_next_typed buf cur riff_end flags →
     wav_checked_get_le32_typed buf cur = 544501094 →
     (fmt_tag > 0 ∨ data_off ≥ 0) →
      wav_checked_scan_chunks_loop_typed buf cur riff_end end_ flags mch mr mf md mc
        chunks fmt_tag ch rate bits align data_off data_size nframes mt rem hrem =
        wav_checked_meta_fail_typed mt (-4)) ∧
    (cur < riff_end → rem > 0 → chunks < mc →
     0 ≤ wav_checked_check_chunk_next_typed buf cur riff_end flags →
     wav_checked_get_le32_typed buf cur = 1635017060 →
     (fmt_tag ≤ 0 ∨ data_off ≥ 0) →
      wav_checked_scan_chunks_loop_typed buf cur riff_end end_ flags mch mr mf md mc
        chunks fmt_tag ch rate bits align data_off data_size nframes mt rem hrem =
        wav_checked_meta_fail_typed mt (-4)) ∧
    (cur = riff_end → (fmt_tag ≤ 0 ∨ data_off < 0) →
      wav_checked_scan_chunks_loop_typed buf cur riff_end end_ flags mch mr mf md mc
        chunks fmt_tag ch rate bits align data_off data_size nframes mt rem hrem =
        wav_checked_meta_fail_typed mt (-4)) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hlt hremp hcap hnext hfmt_id hbad
    unfold wav_checked_scan_chunks_loop_typed
    have hc : ((decide (fmt_tag > 0)) || (decide (data_off ≥ 0))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [show ¬ (cur = riff_end) by omega, show ¬ (cur > riff_end) by omega,
               show ¬ (rem ≤ 0) by omega, show ¬ (chunks ≥ mc) by omega,
               show ¬ (wav_checked_check_chunk_next_typed buf cur riff_end flags < 0) by omega,
               hfmt_id, hc, ↓reduceDIte]
  · intro hlt hremp hcap hnext hdata_id hbad
    unfold wav_checked_scan_chunks_loop_typed
    have hc : ((decide (fmt_tag ≤ 0)) || (decide (data_off ≥ 0))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [show ¬ (cur = riff_end) by omega, show ¬ (cur > riff_end) by omega,
               show ¬ (rem ≤ 0) by omega, show ¬ (chunks ≥ mc) by omega,
               show ¬ (wav_checked_check_chunk_next_typed buf cur riff_end flags < 0) by omega,
               hdata_id, show ¬ ((1635017060 : Int) = 544501094) by omega, hc, ↓reduceDIte]
  · intro heq hmiss
    unfold wav_checked_scan_chunks_loop_typed
    simp only [heq, ↓reduceDIte]
    exact (wav_finish_scan_missing_and_trailing_universal riff_end end_ flags fmt_tag ch rate
      bits align data_off data_size nframes mt).1 hmiss

/-- Universal Theorem 8: exact specification of `wav-bits-valid?` (PCM `{8,16,24,32}`,
    IEEE_FLOAT `{32,64}`, all other tags `false`) and `wav-extensible-subtype` (exact 16-byte
    KSDATAFORMAT_SUBTYPE PCM/IEEE_FLOAT GUID check). -/
theorem wav_bits_valid_and_extensible_guid_universal
    (buf : List Int) (base_tag bits guid_off : Int) :
    (wav_checked_wav_bits_valid_p_typed 1 bits = true ↔
      bits = 8 ∨ bits = 16 ∨ bits = 24 ∨ bits = 32) ∧
    (wav_checked_wav_bits_valid_p_typed 3 bits = true ↔ bits = 32 ∨ bits = 64) ∧
    (base_tag ≠ 1 → base_tag ≠ 3 → wav_checked_wav_bits_valid_p_typed base_tag bits = false) ∧
    (wav_checked_check_span_typed (aU8VecLenTyped buf) guid_off 16 = false →
      wav_checked_wav_extensible_subtype_typed buf guid_off = 0) ∧
    (wav_checked_check_span_typed (aU8VecLenTyped buf) guid_off 16 = true →
      let w0 := wav_checked_get_le32_typed buf guid_off
      let w1 := wav_checked_get_le32_typed buf (guid_off + 4)
      let w2 := wav_checked_get_le32_typed buf (guid_off + 8)
      let w3 := wav_checked_get_le32_typed buf (guid_off + 12)
      wav_checked_wav_extensible_subtype_typed buf guid_off =
        if w1 = 1048576 ∧ w2 = 2852126848 ∧ w3 = 1905997824 then
          if w0 = 1 then 1 else if w0 = 3 then 3 else 0
        else 0) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · unfold wav_checked_wav_bits_valid_p_typed
    simp only [↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq]
    constructor <;> intro h <;> omega
  · unfold wav_checked_wav_bits_valid_p_typed
    simp only [show ¬ ((3 : Int) = 1) by omega, ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq]
  · intro h1 h3
    unfold wav_checked_wav_bits_valid_p_typed
    simp only [h1, h3, ↓reduceDIte]
  · intro hbad
    unfold wav_checked_wav_extensible_subtype_typed
    simp only [hbad, Bool.not_false, ↓reduceDIte]
  · intro hok
    dsimp only
    unfold wav_checked_wav_extensible_subtype_typed
    simp only [hok, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    by_cases htail : wav_checked_get_le32_typed buf (guid_off + 4) = 1048576 ∧
        wav_checked_get_le32_typed buf (guid_off + 8) = 2852126848 ∧
        wav_checked_get_le32_typed buf (guid_off + 12) = 1905997824
    · have hcond : (((decide (wav_checked_get_le32_typed buf (guid_off + 4) = 1048576)) &&
                     (decide (wav_checked_get_le32_typed buf (guid_off + 8) = 2852126848))) &&
                    (decide (wav_checked_get_le32_typed buf (guid_off + 12) = 1905997824))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨⟨htail.1, htail.2.1⟩, htail.2.2⟩
      rw [hcond]
      simp only [htail, and_self, ↓reduceDIte, ↓reduceIte]
      by_cases hw1 : wav_checked_get_le32_typed buf guid_off = 1
      · simp only [hw1, ↓reduceDIte, ↓reduceIte]
      · by_cases hw3 : wav_checked_get_le32_typed buf guid_off = 3
        · simp only [hw1, hw3, ↓reduceDIte, ↓reduceIte]; decide
        · simp only [hw1, hw3, ↓reduceDIte, ↓reduceIte]
    · have hcond : (((decide (wav_checked_get_le32_typed buf (guid_off + 4) = 1048576)) &&
                     (decide (wav_checked_get_le32_typed buf (guid_off + 8) = 2852126848))) &&
                    (decide (wav_checked_get_le32_typed buf (guid_off + 12) = 1905997824))) = false := by
        simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
        by_cases h1 : wav_checked_get_le32_typed buf (guid_off + 4) = 1048576
        · by_cases h2 : wav_checked_get_le32_typed buf (guid_off + 8) = 2852126848
          · right; intro h3; exact htail ⟨h1, h2, h3⟩
          · left; right; exact h2
        · left; left; exact h1
      simp only [hcond, htail, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

/-- Universal Theorem 9: exact format-tag validation (`-5`) for PCM (`tag = 1`), IEEE_FLOAT
    (`tag = 3`), unknown format tags (`tag ∉ {1, 3, 65534}`), and truncated `< 16 B` fmt. -/
theorem wav_fmt_format_tags_pcm_float_universal
    (buf : List Int) (off clen flags tag bits mch mr : Int) :
    ((tag = 1 ∨ tag = 3) →
      (wav_checked_check_fmt_format_typed buf off clen flags tag bits = true ↔
        (clen = 16 ∨ (clen = 18 ∧ wav_checked_get_le16_typed buf (off + 16) = 0)) ∧
        wav_checked_wav_bits_valid_p_typed tag bits = true)) ∧
    (tag ≠ 1 → tag ≠ 3 → tag ≠ 65534 →
      wav_checked_check_fmt_format_typed buf off clen flags tag bits = false) ∧
    (clen < 16 →
      wav_checked_check_fmt_core_typed buf off clen flags mch mr = -5) ∧
    (clen ≥ 16 →
     wav_checked_get_le16_typed buf off ≠ 1 →
     wav_checked_get_le16_typed buf off ≠ 3 →
     wav_checked_get_le16_typed buf off ≠ 65534 →
      wav_checked_check_fmt_core_typed buf off clen flags mch mr = -5) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro htag
    unfold wav_checked_check_fmt_format_typed
    have ht : ((decide (tag = 1)) || (decide (tag = 3))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact htag
    simp only [ht, ↓reduceDIte]
    by_cases h16 : clen = 16
    · simp only [h16, ↓reduceDIte]; constructor <;> intro h
      · exact ⟨Or.inl trivial, h⟩
      · exact h.2
    · by_cases h18 : clen = 18
      · simp only [h16, h18, ↓reduceDIte]
        by_cases hcb : wav_checked_get_le16_typed buf (off + 16) = 0
        · simp only [hcb, decide_true, ↓reduceDIte]; constructor <;> intro h
          · exact ⟨Or.inr ⟨trivial, trivial⟩, h⟩
          · exact h.2
        · simp only [hcb, decide_false, Bool.false_eq_true, ↓reduceDIte]
          constructor
          · intro h; cases h
          · intro ⟨hcl, _⟩; rcases hcl with h | ⟨_, h⟩ <;> contradiction
      · simp only [h16, h18, ↓reduceDIte, Bool.false_eq_true]
        constructor
        · intro h; cases h
        · intro ⟨hcl, _⟩; rcases hcl with h | ⟨h, _⟩ <;> contradiction
  · intro h1 h3 hext
    unfold wav_checked_check_fmt_format_typed
    have ht : ((decide (tag = 1)) || (decide (tag = 3))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; exact ⟨h1, h3⟩
    simp only [ht, hext, Bool.false_eq_true, ↓reduceDIte]
  · intro hlt
    unfold wav_checked_check_fmt_core_typed
    simp only [hlt, ↓reduceDIte]
  · intro hge h1 h3 hext
    unfold wav_checked_check_fmt_core_typed
    have hf : wav_checked_check_fmt_format_typed buf off clen flags
        (wav_checked_get_le16_typed buf off) (wav_checked_get_le16_typed buf (off + 14)) = false := by
      unfold wav_checked_check_fmt_format_typed
      have ht : ((decide (wav_checked_get_le16_typed buf off = 1)) ||
                 (decide (wav_checked_get_le16_typed buf off = 3))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; exact ⟨h1, h3⟩
      simp only [ht, hext, Bool.false_eq_true, ↓reduceDIte]
    simp only [show ¬ (clen < 16) by omega, hf, Bool.not_false, ↓reduceDIte]

/-- Universal Theorem 10: exact `WAVE_FORMAT_EXTENSIBLE` (`0xFFFE = 65534`) validation (`-5`):
    requires `FLAG-FORBID-EXTENSIBLE` (`bit 16`) unset, `ck_size = 40`, `cbSize = 22`,
    valid PCM/IEEE_FLOAT KSDATAFORMAT_SUBTYPE GUID matching `bits`, and
    `1 <= valid_bits <= bits`. -/
theorem wav_fmt_extensible_rules_universal
    (buf : List Int) (off clen flags bits : Int) :
    wav_checked_check_fmt_format_typed buf off clen flags 65534 bits = true ↔
      wav_checked_flag_set_p_typed flags 16 = false ∧
      clen = 40 ∧
      wav_checked_get_le16_typed buf (off + 16) = 22 ∧
      wav_checked_wav_bits_valid_p_typed
        (wav_checked_wav_extensible_subtype_typed buf (off + 24)) bits = true ∧
      1 ≤ wav_checked_get_le16_typed buf (off + 18) ∧
      wav_checked_get_le16_typed buf (off + 18) ≤ bits := by
  unfold wav_checked_check_fmt_format_typed
  simp only [show ((decide ((65534 : Int) = 1)) || (decide ((65534 : Int) = 3))) = false by decide,
             Bool.false_eq_true, ↓reduceDIte]
  cases hf16 : wav_checked_flag_set_p_typed flags 16
  · simp only [Bool.not_false, ↓reduceDIte]
    by_cases h40 : clen = 40
    · simp only [h40, ↓reduceDIte]
      by_cases hcb : wav_checked_get_le16_typed buf (off + 16) = 22
      · simp only [hcb, ↓reduceDIte]
        simp only [Bool.and_eq_true, decide_eq_true_eq]
        constructor
        · intro ⟨⟨hb, hv1⟩, hv2⟩; exact ⟨trivial, trivial, trivial, hb, hv1, hv2⟩
        · intro ⟨_, _, _, hb, hv1, hv2⟩; exact ⟨⟨hb, hv1⟩, hv2⟩
      · simp only [hcb, ↓reduceDIte]
        constructor <;> intro h
        · cases h
        · exact h.2.2.1.elim
    · simp only [h40, ↓reduceDIte]
      constructor <;> intro h
      · cases h
      · exact h.2.1.elim
  · simp only [Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    constructor <;> intro h
    · cases h
    · cases h.1

/-- Universal Theorem 11: `fmt` arithmetic consistency (`-6`) in `check-fmt-core`
    and `wav-parse-fmt-into`: `1 <= ch <= max_channels`, `1 <= rate <= max_rate`,
    exact `nBlockAlign == ch * (bits / 8)`, and exact `nAvgBytesPerSec == rate * block_align`. -/
theorem wav_fmt_cve_consistency_universal
    (buf mt : List Int) (off clen flags mch mr : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    let tag := wav_checked_get_le16_typed buf off
    let ch := wav_checked_get_le16_typed buf (off + 2)
    let rate := wav_checked_get_le32_typed buf (off + 4)
    let avg := wav_checked_get_le32_typed buf (off + 8)
    let align := wav_checked_get_le16_typed buf (off + 12)
    let bits := wav_checked_get_le16_typed buf (off + 14)
    let exp_align := ch * wav_checked_div_pos_typed bits 8
    let exp_avg := rate * exp_align
    (clen ≥ 16 →
     wav_checked_check_fmt_format_typed buf off clen flags tag bits = true →
      wav_checked_check_fmt_core_typed buf off clen flags mch mr =
        if 1 ≤ ch ∧ ch ≤ mch ∧ 1 ≤ rate ∧ rate ≤ mr ∧ align = exp_align ∧ avg = exp_avg
        then 0 else -6) ∧
    (wav_checked_check_span_typed (aU8VecLenTyped buf) off clen = true →
     wav_checked_wav_flags_valid_p_typed flags = true →
     0 ≤ mch → mch ≤ 64 → 0 ≤ mr → mr ≤ 768000 →
      wav_checked_wav_parse_fmt_into_typed buf off clen flags mch mr mt =
        let rc := wav_checked_check_fmt_core_typed buf off clen flags mch mr
        if rc < 0 then wav_checked_meta_fail_typed mt rc
        else wav_checked_meta_write_typed mt (off + clen) tag ch rate bits align 0 0 0 0) := by
  dsimp only
  constructor
  · intro hcl hfmt
    unfold wav_checked_check_fmt_core_typed
    simp only [show ¬ (clen < 16) by omega, hfmt, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    by_cases hok : 1 ≤ wav_checked_get_le16_typed buf (off + 2) ∧
        wav_checked_get_le16_typed buf (off + 2) ≤ mch ∧
        1 ≤ wav_checked_get_le32_typed buf (off + 4) ∧
        wav_checked_get_le32_typed buf (off + 4) ≤ mr ∧
        wav_checked_get_le16_typed buf (off + 12) =
          wav_checked_get_le16_typed buf (off + 2) *
            wav_checked_div_pos_typed (wav_checked_get_le16_typed buf (off + 14)) 8 ∧
        wav_checked_get_le32_typed buf (off + 8) =
          wav_checked_get_le32_typed buf (off + 4) *
            (wav_checked_get_le16_typed buf (off + 2) *
              wav_checked_div_pos_typed (wav_checked_get_le16_typed buf (off + 14)) 8)
    · have hbad : ((((((decide (wav_checked_get_le16_typed buf (off + 2) < 1)) ||
                       (decide (wav_checked_get_le16_typed buf (off + 2) > mch))) ||
                      (decide (wav_checked_get_le32_typed buf (off + 4) < 1))) ||
                     (decide (wav_checked_get_le32_typed buf (off + 4) > mr))) ||
                    (!(decide (wav_checked_get_le16_typed buf (off + 12) =
                      wav_checked_get_le16_typed buf (off + 2) *
                        wav_checked_div_pos_typed (wav_checked_get_le16_typed buf (off + 14)) 8)))) ||
                   (!(decide (wav_checked_get_le32_typed buf (off + 8) =
                     wav_checked_get_le32_typed buf (off + 4) *
                       (wav_checked_get_le16_typed buf (off + 2) *
                         wav_checked_div_pos_typed (wav_checked_get_le16_typed buf (off + 14)) 8))))) = false := by
        simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq]
        exact ⟨⟨⟨⟨⟨by omega, by omega⟩, by omega⟩, by omega⟩, hok.2.2.2.2.1⟩, hok.2.2.2.2.2⟩
      rw [hbad]
      simp only [hok, and_self, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    · have hbad : ((((((decide (wav_checked_get_le16_typed buf (off + 2) < 1)) ||
                       (decide (wav_checked_get_le16_typed buf (off + 2) > mch))) ||
                      (decide (wav_checked_get_le32_typed buf (off + 4) < 1))) ||
                     (decide (wav_checked_get_le32_typed buf (off + 4) > mr))) ||
                    (!(decide (wav_checked_get_le16_typed buf (off + 12) =
                      wav_checked_get_le16_typed buf (off + 2) *
                        wav_checked_div_pos_typed (wav_checked_get_le16_typed buf (off + 14)) 8)))) ||
                   (!(decide (wav_checked_get_le32_typed buf (off + 8) =
                     wav_checked_get_le32_typed buf (off + 4) *
                       (wav_checked_get_le16_typed buf (off + 2) *
                         wav_checked_div_pos_typed (wav_checked_get_le16_typed buf (off + 14)) 8))))) = true := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]
        by_cases h1 : 1 ≤ wav_checked_get_le16_typed buf (off + 2)
        · by_cases h2 : wav_checked_get_le16_typed buf (off + 2) ≤ mch
          · by_cases h3 : 1 ≤ wav_checked_get_le32_typed buf (off + 4)
            · by_cases h4 : wav_checked_get_le32_typed buf (off + 4) ≤ mr
              · by_cases h5 : wav_checked_get_le16_typed buf (off + 12) =
                    wav_checked_get_le16_typed buf (off + 2) *
                      wav_checked_div_pos_typed (wav_checked_get_le16_typed buf (off + 14)) 8
                · right; intro h6; exact hok ⟨h1, h2, h3, h4, h5, h6⟩
                · left; right; exact h5
              · left; left; right; omega
            · left; left; left; right; omega
          · left; left; left; left; right; omega
        · left; left; left; left; left; omega
      simp only [hbad, hok, ↓reduceDIte, ↓reduceIte]
  · intro hsp hfl hmch0 hmch1 hmr0 hmr1
    unfold wav_checked_wav_parse_fmt_into_typed wav_checked_parse_fmt_core_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hsp, hfl, Bool.not_true,
               Bool.false_eq_true, show ¬ (mch < 0) by omega, show ¬ (mch > 64) by omega,
               show ¬ (mr < 0) by omega, show ¬ (mr > 768000) by omega, decide_false, ↓reduceDIte]
    by_cases hrc : wav_checked_check_fmt_core_typed buf off clen flags mch mr < 0
    · simp only [hrc, ↓reduceDIte, ↓reduceIte]
    · simp only [hrc, ↓reduceDIte, ↓reduceIte]

/-- Universal Theorem 12: exact `"data"` chunk alignment & bomb-cap specification (`-7`/`-8`):
    empty data without `FLAG-ALLOW-EMPTY-DATA` (`bit 4`) -> `-7`, `block_align <= 0` or
    `data_size % block_align != 0` -> `-7`, `data_size > max_data_bytes` or
    `num_frames = data_size / block_align > max_frames` -> `-8`, else exact `num_frames`. -/
theorem wav_data_alignment_and_bomb_caps_universal
    (ck_size flags block_align max_frames max_data_bytes : Int) :
    ((ck_size = 0 ∧ wav_checked_flag_set_p_typed flags 4 = false) →
      wav_checked_check_data_chunk_typed ck_size flags block_align max_frames max_data_bytes = -7) ∧
    ((block_align ≤ 0 ∨ wav_checked_mod_pos_typed ck_size block_align ≠ 0) →
      wav_checked_check_data_chunk_typed ck_size flags block_align max_frames max_data_bytes = -7) ∧
    ((ck_size ≠ 0 ∨ wav_checked_flag_set_p_typed flags 4 = true) →
     block_align > 0 → wav_checked_mod_pos_typed ck_size block_align = 0 →
      let nf := wav_checked_div_pos_typed ck_size block_align
      wav_checked_check_data_chunk_typed ck_size flags block_align max_frames max_data_bytes =
        if ck_size > max_data_bytes ∨ nf > max_frames then -8 else nf) := by
  refine ⟨?_, ?_, ?_⟩
  · intro ⟨hz, hnf⟩
    unfold wav_checked_check_data_chunk_typed
    simp only [hz, hnf, Bool.not_false, ↓reduceDIte]
  · intro hbad
    unfold wav_checked_check_data_chunk_typed
    by_cases he : (if _h : ck_size = 0 then !(wav_checked_flag_set_p_typed flags 4) else false) = true
    · simp only [he, ↓reduceDIte]
    · simp only [he, ↓reduceDIte]
      rcases hbad with hle | hmod
      · simp only [hle, ↓reduceDIte]
        by_cases h0 : (if _h : ck_size = 0 then !(wav_checked_flag_set_p_typed flags 4) else false) = true <;> simp
      · by_cases hle : block_align ≤ 0
        · simp only [hle, ↓reduceDIte]
          by_cases h0 : (if _h : ck_size = 0 then !(wav_checked_flag_set_p_typed flags 4) else false) = true <;> simp
        · simp only [hle, hmod, decide_false, Bool.not_false, ↓reduceDIte]
          by_cases h0 : (if _h : ck_size = 0 then !(wav_checked_flag_set_p_typed flags 4) else false) = true <;> simp
  · intro hne hba hmod
    dsimp only
    unfold wav_checked_check_data_chunk_typed
    have he : (if _h : ck_size = 0 then !(wav_checked_flag_set_p_typed flags 4) else false) = false := by
      rcases hne with h | h
      · simp only [h, ↓reduceDIte]
      · by_cases hz : ck_size = 0 <;> simp [hz, h]
    simp only [he, Bool.false_eq_true, show ¬ (block_align ≤ 0) by omega, hmod, decide_true,
               Bool.not_true, ↓reduceDIte]
    by_cases hbomb : ck_size > max_data_bytes ∨ wav_checked_div_pos_typed ck_size block_align > max_frames
    · have hc : ((decide (ck_size > max_data_bytes)) ||
                 (decide (wav_checked_div_pos_typed ck_size block_align > max_frames))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbomb
      simp only [hc, hbomb, ↓reduceDIte, ↓reduceIte]
    · have hc : ((decide (ck_size > max_data_bytes)) ||
                 (decide (wav_checked_div_pos_typed ck_size block_align > max_frames))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hc, hbomb, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

/-- Universal Theorem 13: unknown auxiliary chunks in `scan-chunks-loop` are rejected with `-9`
    under `FLAG-STRICT-CHUNKS` (`bit 8`) and skipped safely (advancing to `next_pos` and
    incrementing `chunks`) otherwise. -/
theorem wav_unknown_aux_chunk_strict_vs_skip_universal
    (buf mt : List Int) (cur riff_end end_ flags mch mr mf md mc chunks fmt_tag ch rate bits align
      data_off data_size nframes rem : Int) (hrem : rem ≥ 0)
    (hlt : cur < riff_end) (hremp : rem > 0) (hcap : chunks < mc)
    (hnext : 0 ≤ wav_checked_check_chunk_next_typed buf cur riff_end flags)
    (hne_fmt : wav_checked_get_le32_typed buf cur ≠ 544501094)
    (hne_data : wav_checked_get_le32_typed buf cur ≠ 1635017060) :
    (wav_checked_flag_set_p_typed flags 8 = true →
      wav_checked_scan_chunks_loop_typed buf cur riff_end end_ flags mch mr mf md mc
        chunks fmt_tag ch rate bits align data_off data_size nframes mt rem hrem =
        wav_checked_meta_fail_typed mt (-9)) ∧
    (wav_checked_flag_set_p_typed flags 8 = false →
      wav_checked_scan_chunks_loop_typed buf cur riff_end end_ flags mch mr mf md mc
        chunks fmt_tag ch rate bits align data_off data_size nframes mt rem hrem =
        wav_checked_scan_chunks_loop_typed buf
          (wav_checked_check_chunk_next_typed buf cur riff_end flags) riff_end end_ flags
          mch mr mf md mc (chunks + 1) fmt_tag ch rate bits align
          data_off data_size nframes mt (rem - 1) (by omega)) := by
  constructor <;> intro hf8
  · unfold wav_checked_scan_chunks_loop_typed
    simp only [show ¬ (cur = riff_end) by omega, show ¬ (cur > riff_end) by omega,
               show ¬ (rem ≤ 0) by omega, show ¬ (chunks ≥ mc) by omega,
               show ¬ (wav_checked_check_chunk_next_typed buf cur riff_end flags < 0) by omega,
               hne_fmt, hne_data, hf8, ↓reduceDIte]
  · conv => lhs; rw [wav_checked_scan_chunks_loop_typed]
    simp only [show ¬ (cur = riff_end) by omega, show ¬ (cur > riff_end) by omega,
               show ¬ (rem ≤ 0) by omega, show ¬ (chunks ≥ mc) by omega,
               show ¬ (wav_checked_check_chunk_next_typed buf cur riff_end flags < 0) by omega,
               hne_fmt, hne_data, hf8, Bool.false_eq_true, ↓reduceDIte]

private theorem scan_chunks_loop_invariants
    (buf : List Int) (cur riff_end end_ flags mch mr mf md mc chunks fmt_tag ch rate bits align
      data_off data_size nframes : Int) (mt : List Int) (rem : Int) (hrem : rem ≥ 0)
    (hriff : 0 ≤ riff_end) :
    let res := wav_checked_scan_chunks_loop_typed buf cur riff_end end_ flags mch mr mf md mc
      chunks fmt_tag ch rate bits align data_off data_size nframes mt rem hrem
    aI64VecLenTyped res = aI64VecLenTyped mt ∧
    (10 ≤ aI64VecLenTyped mt →
      (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
        let res2 := wav_checked_scan_chunks_loop_typed buf cur riff_end end_ flags mch mr mf md mc
          chunks fmt_tag ch rate bits align data_off data_size nframes mt2 rem hrem
        ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped res j = aI64VecRefTyped res2 j) ∧
      (wav_checked_wav_meta_rc_typed res < 0 →
        ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1) ∧
      (wav_checked_wav_meta_rc_typed res ≥ 0 →
        wav_checked_wav_meta_rc_typed res = riff_end)) := by
  have hfail : ∀ (e : Int), e < 0 →
      aI64VecLenTyped (wav_checked_meta_fail_typed mt e) = aI64VecLenTyped mt ∧
      (10 ≤ aI64VecLenTyped mt →
        (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
          ∀ j : Int, 0 ≤ j → j < 10 →
            aI64VecRefTyped (wav_checked_meta_fail_typed mt e) j =
            aI64VecRefTyped (wav_checked_meta_fail_typed mt2 e) j) ∧
        (wav_checked_wav_meta_rc_typed (wav_checked_meta_fail_typed mt e) < 0 →
          ∀ j : Int, 1 ≤ j → j < 10 →
            aI64VecRefTyped (wav_checked_meta_fail_typed mt e) j = -1) ∧
        (wav_checked_wav_meta_rc_typed (wav_checked_meta_fail_typed mt e) ≥ 0 →
          wav_checked_wav_meta_rc_typed (wav_checked_meta_fail_typed mt e) = riff_end)) := by
    intro e he
    refine ⟨meta_write_len mt _ _ _ _ _ _ _ _ _ _, fun hm => ⟨fun mt2 hm2 j hj0 hj10 => ?_, ?_, ?_⟩⟩
    · unfold wav_checked_meta_fail_typed
      rw [meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
          meta_write_ref mt2 hm2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
    · intro _ j hj1 hj10
      exact ((wav_meta_undersized_and_reuse_hygiene_universal mt e 0 0 0 0 0 0 0 0 0 0).2.2.2.2.2.2 hm).2.2.1 j hj1 hj10
    · intro hge; rw [meta_fail_rc_typed mt e hm] at hge; omega
  fun_induction wav_checked_scan_chunks_loop_typed buf cur riff_end end_ flags mch mr mf md mc
    chunks fmt_tag ch rate bits align data_off data_size nframes mt rem hrem
  · -- cur = riff_end -> finish_scan
    dsimp only
    unfold wav_checked_finish_scan_typed
    split
    · rename_i h1
      have hf := hfail (-4) (by omega)
      refine ⟨hf.1, fun hm => ⟨fun mt2 hm2 j hj0 hj10 => ?_, (hf.2 hm).2.1, (hf.2 hm).2.2⟩⟩
      unfold wav_checked_scan_chunks_loop_typed
      simp only [↓reduceDIte]; unfold wav_checked_finish_scan_typed; simp only [h1, ↓reduceDIte]
      exact (hf.2 hm).1 mt2 hm2 j hj0 hj10
    · rename_i h1
      by_cases h2 : (if _h : riff_end < end_ then !(wav_checked_flag_set_p_typed flags 1) else false) = true
      · simp only [h2, ↓reduceDIte]
        have hf := hfail (-12) (by omega)
        refine ⟨hf.1, fun hm => ⟨fun mt2 hm2 j hj0 hj10 => ?_, (hf.2 hm).2.1, (hf.2 hm).2.2⟩⟩
        unfold wav_checked_scan_chunks_loop_typed
        simp only [↓reduceDIte]; unfold wav_checked_finish_scan_typed; simp only [h1, h2, ↓reduceDIte]
        exact (hf.2 hm).1 mt2 hm2 j hj0 hj10
      · simp only [h2, Bool.false_eq_true, ↓reduceDIte]
        refine ⟨meta_write_len mt _ _ _ _ _ _ _ _ _ _, fun hm => ⟨fun mt2 hm2 j hj0 hj10 => ?_, ?_, ?_⟩⟩
        · unfold wav_checked_scan_chunks_loop_typed
          simp only [↓reduceDIte]; unfold wav_checked_finish_scan_typed
          simp only [h1, h2, Bool.false_eq_true, ↓reduceDIte]
          rw [meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
              meta_write_ref mt2 hm2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
        · intro hlt; rw [meta_write_rc mt hm] at hlt; omega
        · intro _; exact meta_write_rc mt hm _ _ _ _ _ _ _ _ _ _
  · -- cur > riff_end -> meta_fail -3
    rename_i h1 h2
    have hf := hfail (-3) (by omega)
    refine ⟨hf.1, fun hm => ⟨fun mt2 hm2 j hj0 hj10 => ?_, (hf.2 hm).2.1, (hf.2 hm).2.2⟩⟩
    unfold wav_checked_scan_chunks_loop_typed; simp only [h1, h2, ↓reduceDIte]
    exact (hf.2 hm).1 mt2 hm2 j hj0 hj10
  · -- rem <= 0 -> meta_fail -3
    rename_i h1 h2 h3
    have hf := hfail (-3) (by omega)
    refine ⟨hf.1, fun hm => ⟨fun mt2 hm2 j hj0 hj10 => ?_, (hf.2 hm).2.1, (hf.2 hm).2.2⟩⟩
    unfold wav_checked_scan_chunks_loop_typed; simp only [h1, h2, h3, ↓reduceDIte]
    exact (hf.2 hm).1 mt2 hm2 j hj0 hj10
  · -- chunks >= max_chunks -> meta_fail -11
    rename_i h1 h2 h3 h4
    have hf := hfail (-11) (by omega)
    refine ⟨hf.1, fun hm => ⟨fun mt2 hm2 j hj0 hj10 => ?_, (hf.2 hm).2.1, (hf.2 hm).2.2⟩⟩
    unfold wav_checked_scan_chunks_loop_typed; simp only [h1, h2, h3, h4, ↓reduceDIte]
    exact (hf.2 hm).1 mt2 hm2 j hj0 hj10
  · -- next_pos < 0 -> meta_fail next_pos
    rename_i hneg
    have hf := hfail _ hneg
    refine ⟨hf.1, fun hm => ⟨fun mt2 hm2 j hj0 hj10 => ?_, (hf.2 hm).2.1, (hf.2 hm).2.2⟩⟩
    have hgoal := (hf.2 hm).1 mt2 hm2 j hj0 hj10
    unfold wav_checked_scan_chunks_loop_typed; simp_all +zetaDelta only [Bool.false_eq_true, ↓reduceDIte]
  · -- fmt ordering error -> meta_fail -4
    have hf := hfail (-4) (by omega)
    refine ⟨hf.1, fun hm => ⟨fun mt2 hm2 j hj0 hj10 => ?_, (hf.2 hm).2.1, (hf.2 hm).2.2⟩⟩
    have hgoal := (hf.2 hm).1 mt2 hm2 j hj0 hj10
    unfold wav_checked_scan_chunks_loop_typed; simp_all +zetaDelta only [Bool.false_eq_true, ↓reduceDIte]
  · -- fmt check_fmt_core < 0 -> meta_fail rc
    rename_i hrc
    have hf := hfail _ hrc
    refine ⟨hf.1, fun hm => ⟨fun mt2 hm2 j hj0 hj10 => ?_, (hf.2 hm).2.1, (hf.2 hm).2.2⟩⟩
    have hgoal := (hf.2 hm).1 mt2 hm2 j hj0 hj10
    unfold wav_checked_scan_chunks_loop_typed; simp_all +zetaDelta only [Bool.false_eq_true, ↓reduceDIte]
  · -- fmt recursive step
    rename_i ih
    refine ⟨ih.1, fun hm => ⟨fun mt2 hm2 j hj0 hj10 => ?_, (ih.2 hm).2.1, (ih.2 hm).2.2⟩⟩
    have hstep := (ih.2 hm).1 mt2 hm2 j hj0 hj10
    conv => rhs; arg 1; rw [wav_checked_scan_chunks_loop_typed]
    simp_all +zetaDelta only [Bool.false_eq_true, ↓reduceDIte]
  · -- data ordering error -> meta_fail -4
    have hf := hfail (-4) (by omega)
    refine ⟨hf.1, fun hm => ⟨fun mt2 hm2 j hj0 hj10 => ?_, (hf.2 hm).2.1, (hf.2 hm).2.2⟩⟩
    have hgoal := (hf.2 hm).1 mt2 hm2 j hj0 hj10
    unfold wav_checked_scan_chunks_loop_typed; simp_all +zetaDelta only [Bool.false_eq_true, ↓reduceDIte]
  · -- data check_data_chunk < 0 -> meta_fail nf
    rename_i hnf
    have hf := hfail _ hnf
    refine ⟨hf.1, fun hm => ⟨fun mt2 hm2 j hj0 hj10 => ?_, (hf.2 hm).2.1, (hf.2 hm).2.2⟩⟩
    have hgoal := (hf.2 hm).1 mt2 hm2 j hj0 hj10
    unfold wav_checked_scan_chunks_loop_typed; simp_all +zetaDelta only [Bool.false_eq_true, ↓reduceDIte]
  · -- data recursive step
    rename_i ih
    refine ⟨ih.1, fun hm => ⟨fun mt2 hm2 j hj0 hj10 => ?_, (ih.2 hm).2.1, (ih.2 hm).2.2⟩⟩
    have hstep := (ih.2 hm).1 mt2 hm2 j hj0 hj10
    conv => rhs; arg 1; rw [wav_checked_scan_chunks_loop_typed]
    simp_all +zetaDelta only [Bool.false_eq_true, ↓reduceDIte]
  · -- aux strict chunks -> meta_fail -9
    have hf := hfail (-9) (by omega)
    refine ⟨hf.1, fun hm => ⟨fun mt2 hm2 j hj0 hj10 => ?_, (hf.2 hm).2.1, (hf.2 hm).2.2⟩⟩
    have hgoal := (hf.2 hm).1 mt2 hm2 j hj0 hj10
    unfold wav_checked_scan_chunks_loop_typed; simp_all +zetaDelta only [Bool.false_eq_true, ↓reduceDIte]
  · -- aux skip recursive step
    rename_i ih
    refine ⟨ih.1, fun hm => ⟨fun mt2 hm2 j hj0 hj10 => ?_, (ih.2 hm).2.1, (ih.2 hm).2.2⟩⟩
    have hstep := (ih.2 hm).1 mt2 hm2 j hj0 hj10
    conv => rhs; arg 1; rw [wav_checked_scan_chunks_loop_typed]
    simp_all +zetaDelta only [Bool.false_eq_true, ↓reduceDIte]

/-- Universal Theorem 14: end-to-end `wav-validate-into` error-clearing and reuse-hygiene
    invariant across ALL inputs and ALL full-size metadata buffers (`len >= 10`):
    length is always preserved, all 10 output slots are independent of stale input contents,
    every error (`rc < 0`) clears slots `1..9` to `-1`, and every non-negative `rc` satisfies
    `rc >= 12` (so `rc >= 0` iff `rc > 0`). -/
theorem wav_validate_into_error_hygiene_universal
    (buf mt : List Int) (pos end_ flags mch mr mf md mc : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    let res := wav_checked_wav_validate_into_typed buf pos end_ flags mch mr mf md mc mt
    aI64VecLenTyped res = aI64VecLenTyped mt ∧
    (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 →
      let res2 := wav_checked_wav_validate_into_typed buf pos end_ flags mch mr mf md mc mt2
      ∀ j : Int, 0 ≤ j → j < 10 → aI64VecRefTyped res j = aI64VecRefTyped res2 j) ∧
    (wav_checked_wav_meta_rc_typed res < 0 →
      ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1) ∧
    (wav_checked_wav_meta_rc_typed res ≥ 0 → wav_checked_wav_meta_rc_typed res ≥ 12) := by
  dsimp only
  unfold wav_checked_wav_validate_into_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  by_cases hbad : (if _h : (!wav_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
    else if _h : (!wav_checked_wav_flags_valid_p_typed flags) = true then true
    else if _h : mch < 0 then true
    else if _h : mch > 64 then true
    else if _h : mr < 0 then true
    else if _h : mr > 768000 then true
    else if _h : mf < 0 then true
    else if _h : md < 0 then true
    else decide (mc < 0)) = true
  · simp only [hbad, ↓reduceDIte]
    refine ⟨meta_write_len mt _ _ _ _ _ _ _ _ _ _, fun mt2 hm2 j hj0 hj10 => ?_, ?_, ?_⟩
    · simp only [show ¬ (aI64VecLenTyped mt2 < 10) by omega, hbad, ↓reduceDIte]
      unfold wav_checked_meta_fail_typed
      rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
          meta_write_ref mt2 hm2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
    · intro _ j hj1 hj10
      exact ((wav_meta_undersized_and_reuse_hygiene_universal mt _ 0 0 0 0 0 0 0 0 0 0).2.2.2.2.2.2 hmt).2.2.1 j hj1 hj10
    . intro hge; rw [meta_fail_rc_typed mt _ hmt] at hge; omega
  · simp only [hbad, ↓reduceDIte]
    cases hriff : wav_checked_wav_has_riff_wave_p_typed buf pos end_
    · simp only [Bool.not_false, ↓reduceDIte]
      refine ⟨meta_write_len mt _ _ _ _ _ _ _ _ _ _, fun mt2 hm2 j hj0 hj10 => ?_, ?_, ?_⟩
      · simp only [show ¬ (aI64VecLenTyped mt2 < 10) by omega, hbad, hriff, Bool.not_false,
                   Bool.false_eq_true, ↓reduceDIte]
        unfold wav_checked_meta_fail_typed
        rw [meta_write_ref mt hmt _ _ _ _ _ _ _ _ _ _ j hj0 hj10,
            meta_write_ref mt2 hm2 _ _ _ _ _ _ _ _ _ _ j hj0 hj10]
      · intro _ j hj1 hj10
        exact ((wav_meta_undersized_and_reuse_hygiene_universal mt _ 0 0 0 0 0 0 0 0 0 0).2.2.2.2.2.2 hmt).2.2.1 j hj1 hj10
      · intro hge
        simp only [Bool.false_eq_true, ↓reduceDIte] at hge
        rw [meta_fail_rc_typed mt _ hmt] at hge; omega
    · simp only [Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      have hpos_rsize : 0 ≤ pos ∧ 4 ≤ wav_checked_get_le32_typed buf (pos + 4) := by
        unfold wav_checked_wav_has_riff_wave_p_typed at hriff
        split at hriff
        · rename_i hcb
          unfold wav_checked_check_bounds_typed at hcb
          simp only [Bool.and_eq_true, decide_eq_true_eq] at hcb
          split at hriff
          · split at hriff
            · split at hriff
              · dsimp only at hriff
                simp only [Bool.and_eq_true, decide_eq_true_eq] at hriff
                omega
              · cases hriff
            · cases hriff
          · cases hriff
        · cases hriff
      unfold wav_checked_scan_chunks_start_typed
      have hp0_ok : ((decide (pos + 12 < 0)) ||
                     (decide (pos + 12 > pos + 8 + wav_checked_get_le32_typed buf (pos + 4)))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hp0_ok, Bool.false_eq_true, ↓reduceDIte]
      have hinv := scan_chunks_loop_invariants buf (pos + 12)
        (pos + 8 + wav_checked_get_le32_typed buf (pos + 4)) end_ flags mch mr mf md mc
        0 0 0 0 0 0 (-1) 0 0 mt (pos + 8 + wav_checked_get_le32_typed buf (pos + 4) - (pos + 12) + 1)
        (by omega) (by omega)
      refine ⟨hinv.1, fun mt2 hm2 j hj0 hj10 => ?_, (hinv.2 hmt).2.1, fun hge => ?_⟩
      · simp only [show ¬ (aI64VecLenTyped mt2 < 10) by omega, hbad, hriff, Bool.not_true,
                   Bool.false_eq_true, wav_checked_scan_chunks_start_typed, hp0_ok, ↓reduceDIte]
        exact (hinv.2 hmt).1 mt2 hm2 j hj0 hj10
      · have heq := (hinv.2 hmt).2.2 hge
        omega

/-- Universal Theorem 15: exact agreement between `wav-valid?`, `wav-validate`, and
    `wav-validate-into` for any full-size `meta` (`len >= 10`), and exact equivalence
    `wav-valid? = true <-> rc >= 0` (`<-> rc > 0`). -/
theorem wav_valid_iff_rc_nonneg_universal
    (buf mt : List Int) (pos end_ flags mch mr mf md mc : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    let rc_into := wav_checked_wav_meta_rc_typed
      (wav_checked_wav_validate_into_typed buf pos end_ flags mch mr mf md mc mt)
    let rc := wav_checked_wav_validate_typed buf pos end_ flags mch mr mf md mc
    rc_into = rc ∧
    (wav_checked_wav_valid_p_typed buf pos end_ flags mch mr mf md mc = true ↔ rc > 0) ∧
    (wav_checked_wav_valid_p_typed buf pos end_ flags mch mr mf md mc = true ↔ rc ≥ 0) ∧
    (wav_checked_wav_valid_p_typed buf pos end_ flags mch mr mf md mc = true ↔ rc_into ≥ 0) := by
  dsimp only
  have hnew_len : 10 ≤ aI64VecLenTyped wav_checked_wav_meta_new_typed := by decide
  have hinv := wav_validate_into_error_hygiene_universal buf mt pos end_ flags mch mr mf md mc hmt
  have hinv_new := wav_validate_into_error_hygiene_universal buf wav_checked_wav_meta_new_typed
    pos end_ flags mch mr mf md mc hnew_len
  have hrc_eq : wav_checked_wav_meta_rc_typed
      (wav_checked_wav_validate_into_typed buf pos end_ flags mch mr mf md mc mt) =
      wav_checked_wav_validate_typed buf pos end_ flags mch mr mf md mc := by
    unfold wav_checked_wav_validate_typed wav_checked_wav_meta_rc_typed wav_checked_get_i64_typed
    rw [hinv.1, hinv_new.1]
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega,
               show ¬ (aI64VecLenTyped wav_checked_wav_meta_new_typed < 10) by omega,
               show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               show ((decide ((0 : Int) ≥ 0)) &&
                     (decide ((0 : Int) < aI64VecLenTyped wav_checked_wav_meta_new_typed))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               ↓reduceDIte]
    exact hinv.2.1 wav_checked_wav_meta_new_typed hnew_len 0 (by omega) (by omega)
  have hgt_iff : wav_checked_wav_valid_p_typed buf pos end_ flags mch mr mf md mc = true ↔
      wav_checked_wav_validate_typed buf pos end_ flags mch mr mf md mc > 0 := by
    unfold wav_checked_wav_valid_p_typed
    simp only [decide_eq_true_eq]
  have hge_iff : wav_checked_wav_validate_typed buf pos end_ flags mch mr mf md mc > 0 ↔
      wav_checked_wav_validate_typed buf pos end_ flags mch mr mf md mc ≥ 0 := by
    constructor
    · intro h; omega
    · intro h
      have h12 := hinv_new.2.2.2 h
      omega
  refine ⟨hrc_eq, hgt_iff, hgt_iff.trans hge_iff, ?_⟩
  rw [hrc_eq]; exact hgt_iff.trans hge_iff

/-- Universal Theorem 16: exact specification of `wav-encode-pcm16-size` (overflow-free u32
    `riff_size` check) and `wav-encode-pcm16-check` (`-1` on invalid args/src, `-10` on
    undersized `dst`, exact `total >= 44` otherwise). -/
theorem wav_encode_pcm16_size_and_check_universal
    (channels rate nframes src_len src_off dst_len dst_off : Int) :
    (wav_checked_wav_encode_pcm16_size_typed channels nframes =
      if channels < 1 ∨ channels > 64 ∨ nframes < 0 ∨
         nframes > wav_checked_div_pos_typed 4294967259 (channels * 2)
      then -1
      else 44 + nframes * (channels * 2)) ∧
    (let total := wav_checked_wav_encode_pcm16_size_typed channels nframes
     ((total < 0 ∨ rate < 1 ∨ rate > 768000 ∨ src_len < 0 ∨ src_off < 0 ∨ src_off > src_len ∨
       dst_len < 0 ∨ dst_off < 0 ∨ dst_off > dst_len ∨ total - 44 > src_len - src_off) →
       wav_checked_wav_encode_pcm16_check_typed channels rate nframes src_len src_off dst_len dst_off = -1) ∧
     (total ≥ 0 → 1 ≤ rate → rate ≤ 768000 → 0 ≤ src_len → 0 ≤ src_off → src_off ≤ src_len →
      0 ≤ dst_len → 0 ≤ dst_off → dst_off ≤ dst_len → total - 44 ≤ src_len - src_off →
       wav_checked_wav_encode_pcm16_check_typed channels rate nframes src_len src_off dst_len dst_off =
         if total > dst_len - dst_off then -10 else total)) := by
  constructor
  · unfold wav_checked_wav_encode_pcm16_size_typed
    by_cases hbad : channels < 1 ∨ channels > 64 ∨ nframes < 0
    · have hc : (((decide (channels < 1)) || (decide (channels > 64))) || (decide (nframes < 0))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [hc, ↓reduceDIte, show channels < 1 ∨ channels > 64 ∨ nframes < 0 ∨
        nframes > wav_checked_div_pos_typed 4294967259 (channels * 2) by omega, ↓reduceIte]
    · have hc : (((decide (channels < 1)) || (decide (channels > 64))) || (decide (nframes < 0))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hc, Bool.false_eq_true, ↓reduceDIte]
      by_cases hovf : nframes > wav_checked_div_pos_typed 4294967259 (channels * 2)
      · simp only [hovf, or_true, ↓reduceDIte, ↓reduceIte]
      · simp only [hovf, or_false, hbad, ↓reduceDIte, ↓reduceIte]
  · dsimp only
    constructor
    · intro hbad
      unfold wav_checked_wav_encode_pcm16_check_typed; dsimp only
      by_cases h1 : wav_checked_wav_encode_pcm16_size_typed channels nframes < 0 ∨
          rate < 1 ∨ rate > 768000 ∨ src_len < 0 ∨ src_off < 0 ∨ src_off > src_len ∨
          dst_len < 0 ∨ dst_off < 0 ∨ dst_off > dst_len
      · have hc : (((((((((decide (wav_checked_wav_encode_pcm16_size_typed channels nframes < 0)) ||
                           (decide (rate < 1))) || (decide (rate > 768000))) ||
                          (decide (src_len < 0))) || (decide (src_off < 0))) ||
                        (decide (src_off > src_len))) || (decide (dst_len < 0))) ||
                      (decide (dst_off < 0))) || (decide (dst_off > dst_len))) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
        simp only [hc, ↓reduceDIte]
      · have hc : (((((((((decide (wav_checked_wav_encode_pcm16_size_typed channels nframes < 0)) ||
                           (decide (rate < 1))) || (decide (rate > 768000))) ||
                          (decide (src_len < 0))) || (decide (src_off < 0))) ||
                        (decide (src_off > src_len))) || (decide (dst_len < 0))) ||
                      (decide (dst_off < 0))) || (decide (dst_off > dst_len))) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hc, Bool.false_eq_true, ↓reduceDIte,
                   show wav_checked_wav_encode_pcm16_size_typed channels nframes - 44 > src_len - src_off by omega]
    · intro htot hr1 hr2 hsl hso hsol hdl hdo hdol hsrc
      unfold wav_checked_wav_encode_pcm16_check_typed; dsimp only
      have hc : (((((((((decide (wav_checked_wav_encode_pcm16_size_typed channels nframes < 0)) ||
                         (decide (rate < 1))) || (decide (rate > 768000))) ||
                        (decide (src_len < 0))) || (decide (src_off < 0))) ||
                      (decide (src_off > src_len))) || (decide (dst_len < 0))) ||
                    (decide (dst_off < 0))) || (decide (dst_off > dst_len))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hc, Bool.false_eq_true,
                 show ¬ (wav_checked_wav_encode_pcm16_size_typed channels nframes - 44 > src_len - src_off) by omega,
                 ↓reduceDIte]
      by_cases hcap : wav_checked_wav_encode_pcm16_size_typed channels nframes > dst_len - dst_off
      · simp only [hcap, ↓reduceDIte, ↓reduceIte]
      · simp only [hcap, ↓reduceDIte, ↓reduceIte]

/-- Universal Theorem 17: `wav-encode-pcm16-into` leaves `dst` completely untouched on EVERY
    invalid-argument (`-1`) or destination-capacity (`-10`) error, and always preserves
    `aU8VecLenTyped dst`. -/
theorem wav_encode_pcm16_error_leaves_dst_untouched_universal
    (channels rate nframes : Int) (src : List Int) (src_off : Int)
    (dst : List Int) (dst_off : Int) :
    (wav_checked_wav_encode_pcm16_check_typed channels rate nframes
      (aU8VecLenTyped src) src_off (aU8VecLenTyped dst) dst_off < 0 →
      wav_checked_wav_encode_pcm16_into_typed channels rate nframes src src_off dst dst_off = dst) ∧
    aU8VecLenTyped
      (wav_checked_wav_encode_pcm16_into_typed channels rate nframes src src_off dst dst_off) =
      aU8VecLenTyped dst := by
  constructor
  · intro herr
    unfold wav_checked_wav_encode_pcm16_into_typed; dsimp only
    simp only [show wav_checked_wav_encode_pcm16_check_typed channels rate nframes
      (aU8VecLenTyped src) src_off (aU8VecLenTyped dst) dst_off < 44 by omega, ↓reduceDIte]
  · unfold wav_checked_wav_encode_pcm16_into_typed; dsimp only
    split
    · rfl
    · rw [copy_pcm_loop_len, write_pcm16_header_len]

/-- Universal Theorem 18: `wav-err-msg` returns a non-empty diagnostic message for every error
    code `-1..-12` and for the fallback branch. -/
theorem wav_err_msg_nonempty_universal (r : Int) :
    (wav_checked_wav_err_msg_typed r).length > 0 ∧
    (r = -1 ∨ r = -2 ∨ r = -3 ∨ r = -4 ∨ r = -5 ∨ r = -6 ∨
     r = -7 ∨ r = -8 ∨ r = -9 ∨ r = -10 ∨ r = -11 ∨ r = -12 →
      wav_checked_wav_err_msg_typed r ≠ wav_checked_wav_err_msg_typed 0) := by
  constructor
  · by_cases h1 : r = -1; · subst h1; decide
    by_cases h2 : r = -2; · subst h2; decide
    by_cases h3 : r = -3; · subst h3; decide
    by_cases h4 : r = -4; · subst h4; decide
    by_cases h5 : r = -5; · subst h5; decide
    by_cases h6 : r = -6; · subst h6; decide
    by_cases h7 : r = -7; · subst h7; decide
    by_cases h8 : r = -8; · subst h8; decide
    by_cases h9 : r = -9; · subst h9; decide
    by_cases h10 : r = -10; · subst h10; decide
    by_cases h11 : r = -11; · subst h11; decide
    by_cases h12 : r = -12; · subst h12; decide
    unfold wav_checked_wav_err_msg_typed
    simp only [h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, h12, ↓reduceDIte]; decide
  · intro h
    rcases h with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide

/-! ## Section 3: Concrete End-to-End Witness Theorems (Theorems 19..22, `Classical.choose` Buffers) -/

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
    wav_checked_get_u8_typed (sparseBuf n f) j = f j.toNat := by
  unfold wav_checked_get_u8_typed sparseBuf aU8VecLenTyped aU8VecRefTyped aU8Wrap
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
    wav_checked_get_le16_typed (sparseBuf n f) (p : Int) = f p + f (p + 1) * 256 := by
  unfold wav_checked_get_le16_typed
  have hp1 : (p : Int) + 1 = ((p + 1 : Nat) : Int) := by omega
  rw [hp1,
      sparseBuf_get n f (p : Int) (by omega) (by omega) (by simpa using hf0.1) (by simpa using hf0.2),
      sparseBuf_get n f ((p + 1 : Nat) : Int) (by omega) (by omega) (by simpa using hf1.1) (by simpa using hf1.2)]
  simp

private theorem sparseBuf_get_le32 (n : Nat) (f : Nat → Int) (p : Nat)
    (hp : p + 4 ≤ n)
    (hf0 : 0 ≤ f p ∧ f p < 256) (hf1 : 0 ≤ f (p + 1) ∧ f (p + 1) < 256)
    (hf2 : 0 ≤ f (p + 2) ∧ f (p + 2) < 256) (hf3 : 0 ≤ f (p + 3) ∧ f (p + 3) < 256) :
    wav_checked_get_le32_typed (sparseBuf n f) (p : Int) =
      (f p + f (p + 1) * 256) + (f (p + 2) * 65536 + f (p + 3) * 16777216) := by
  unfold wav_checked_get_le32_typed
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

private theorem get_le16_put_le16_same (xs : List Int) (p v : Int)
    (hp0 : 0 ≤ p) (hp1 : p + 2 ≤ aU8VecLenTyped xs)
    (hv0 : 0 ≤ v) (hv1 : v < 65536)
    (hbyte : aFxAndInt v 255 + aFxAndInt (aFxShrInt v 8) 255 * 256 = v) :
    wav_checked_get_le16_typed (wav_checked_put_le16_typed xs p v) p = v := by
  unfold wav_checked_get_le16_typed wav_checked_put_le16_typed
  have hb0 := aFxAndInt_255_bounds v
  have hb1 := aFxAndInt_255_bounds (aFxShrInt v 8)
  rw [get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_same _ _ _ (by omega) (by omega) hb0.1 hb0.2,
      get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len]; omega) hb1.1 hb1.2]
  exact hbyte

private theorem get_le32_put_le32_same (xs : List Int) (p v : Int)
    (hp0 : 0 ≤ p) (hp1 : p + 4 ≤ aU8VecLenTyped xs)
    (hbyte : aFxAndInt v 255 + aFxAndInt (aFxShrInt v 8) 255 * 256 +
      (aFxAndInt (aFxShrInt v 16) 255 * 65536 + aFxAndInt (aFxShrInt v 24) 255 * 16777216) = v) :
    wav_checked_get_le32_typed (wav_checked_put_le32_typed xs p v) p = v := by
  unfold wav_checked_get_le32_typed wav_checked_put_le32_typed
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

private theorem get_le16_put_le16_disjoint (xs : List Int) (p q v : Int) (h : q + 2 ≤ p ∨ p + 2 ≤ q) :
    wav_checked_get_le16_typed (wav_checked_put_le16_typed xs p v) q = wav_checked_get_le16_typed xs q := by
  unfold wav_checked_get_le16_typed
  rw [get_u8_put_le16_disjoint _ _ _ _ (by omega), get_u8_put_le16_disjoint _ _ _ _ (by omega)]

private theorem get_le16_put_le32_disjoint (xs : List Int) (p q v : Int) (h : q + 2 ≤ p ∨ p + 4 ≤ q) :
    wav_checked_get_le16_typed (wav_checked_put_le32_typed xs p v) q = wav_checked_get_le16_typed xs q := by
  unfold wav_checked_get_le16_typed
  rw [get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega)]

private theorem get_le32_put_le16_disjoint (xs : List Int) (p q v : Int) (h : q + 4 ≤ p ∨ p + 2 ≤ q) :
    wav_checked_get_le32_typed (wav_checked_put_le16_typed xs p v) q = wav_checked_get_le32_typed xs q := by
  unfold wav_checked_get_le32_typed
  rw [get_u8_put_le16_disjoint _ _ _ _ (by omega), get_u8_put_le16_disjoint _ _ _ _ (by omega),
      get_u8_put_le16_disjoint _ _ _ _ (by omega), get_u8_put_le16_disjoint _ _ _ _ (by omega)]

private theorem get_le32_put_le32_disjoint (xs : List Int) (p q v : Int) (h : q + 4 ≤ p ∨ p + 4 ≤ q) :
    wav_checked_get_le32_typed (wav_checked_put_le32_typed xs p v) q = wav_checked_get_le32_typed xs q := by
  unfold wav_checked_get_le32_typed
  rw [get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega),
      get_u8_put_le32_disjoint _ _ _ _ (by omega), get_u8_put_le32_disjoint _ _ _ _ (by omega)]

private theorem get_le16_copy_pcm_loop_lt (dst : List Int) (dp : Int) (src : List Int) (sp rem q : Int)
    (hrem : rem ≥ 0) (hq : q + 2 ≤ dp) :
    wav_checked_get_le16_typed (wav_checked_copy_pcm_loop_typed dst dp src sp rem hrem) q =
      wav_checked_get_le16_typed dst q := by
  unfold wav_checked_get_le16_typed
  rw [get_u8_copy_pcm_loop_lt _ _ _ _ _ _ hrem (by omega),
      get_u8_copy_pcm_loop_lt _ _ _ _ _ _ hrem (by omega)]

private theorem get_le32_copy_pcm_loop_lt (dst : List Int) (dp : Int) (src : List Int) (sp rem q : Int)
    (hrem : rem ≥ 0) (hq : q + 4 ≤ dp) :
    wav_checked_get_le32_typed (wav_checked_copy_pcm_loop_typed dst dp src sp rem hrem) q =
      wav_checked_get_le32_typed dst q := by
  unfold wav_checked_get_le32_typed
  rw [get_u8_copy_pcm_loop_lt _ _ _ _ _ _ hrem (by omega),
      get_u8_copy_pcm_loop_lt _ _ _ _ _ _ hrem (by omega),
      get_u8_copy_pcm_loop_lt _ _ _ _ _ _ hrem (by omega),
      get_u8_copy_pcm_loop_lt _ _ _ _ _ _ hrem (by omega)]

private theorem validate_into_unfold_ok
    (buf mt : List Int) (pos end_ flags mch mr mf md mc : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt)
    (hcb : wav_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true)
    (hfl : wav_checked_wav_flags_valid_p_typed flags = true)
    (hmch0 : 0 ≤ mch) (hmch1 : mch ≤ 64)
    (hmr0 : 0 ≤ mr) (hmr1 : mr ≤ 768000)
    (hmf : 0 ≤ mf) (hmd : 0 ≤ md) (hmc : 0 ≤ mc)
    (hriff : wav_checked_wav_has_riff_wave_p_typed buf pos end_ = true) :
    wav_checked_wav_validate_into_typed buf pos end_ flags mch mr mf md mc mt =
      wav_checked_scan_chunks_start_typed buf (pos + 12)
        (pos + 8 + wav_checked_get_le32_typed buf (pos + 4)) end_ flags mch mr mf md mc mt := by
  unfold wav_checked_wav_validate_into_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfl, Bool.not_true,
             Bool.false_eq_true, show ¬ (mch < 0) by omega, show ¬ (mch > 64) by omega,
             show ¬ (mr < 0) by omega, show ¬ (mr > 768000) by omega,
             show ¬ (mf < 0) by omega, show ¬ (md < 0) by omega,
             show ¬ (mc < 0) by omega, decide_false, hriff, ↓reduceDIte]

private noncomputable def witnessSrcPcm16 : List Int :=
  sparseBuf 4 (fun i => match i with | 0 => 1 | 1 => 2 | 2 => 3 | _ => 4)

private noncomputable def witnessDst48 : List Int :=
  sparseBuf 48 (fun _ => 170)

/-- Witness Theorem 19: canonical `wav-encode-pcm16-into` (1 ch, 44100 Hz, 2 frames -> 48 B)
    round-trips through `wav-validate-into` with `rc = 48`, exact 10-slot metadata
    `[48, 1, 1, 44100, 16, 2, 44, 4, 2, 48]` over a `0xAA`-dirtied `meta`, and `wav-valid? = true`. -/
theorem witness_encode_pcm16_roundtrip :
    let enc := wav_checked_wav_encode_pcm16_into_typed 1 44100 2 witnessSrcPcm16 0 witnessDst48 0
    let res := wav_checked_wav_validate_into_typed enc 0 48 0 64 768000 1000 10000 16 dirtyMeta
    wav_checked_wav_encode_pcm16_check_typed 1 44100 2
      (aU8VecLenTyped witnessSrcPcm16) 0 (aU8VecLenTyped witnessDst48) 0 = 48 ∧
    aU8VecLenTyped enc = 48 ∧
    wav_checked_wav_meta_rc_typed res = 48 ∧
    aI64VecRefTyped res 0 = 48 ∧
    aI64VecRefTyped res 1 = 1 ∧
    aI64VecRefTyped res 2 = 1 ∧
    aI64VecRefTyped res 3 = 44100 ∧
    aI64VecRefTyped res 4 = 16 ∧
    aI64VecRefTyped res 5 = 2 ∧
    aI64VecRefTyped res 6 = 44 ∧
    aI64VecRefTyped res 7 = 4 ∧
    aI64VecRefTyped res 8 = 2 ∧
    aI64VecRefTyped res 9 = 48 ∧
    wav_checked_wav_valid_p_typed enc 0 48 0 64 768000 1000 10000 16 = true := by
  dsimp only
  have hsrc_len : aU8VecLenTyped witnessSrcPcm16 = 4 := sparseBuf_len 4 _
  have hdst_len : aU8VecLenTyped witnessDst48 = 48 := sparseBuf_len 48 _
  have hchk : wav_checked_wav_encode_pcm16_check_typed 1 44100 2
      (aU8VecLenTyped witnessSrcPcm16) 0 (aU8VecLenTyped witnessDst48) 0 = 48 := by
    rw [hsrc_len, hdst_len]; decide
  let enc := wav_checked_wav_encode_pcm16_into_typed 1 44100 2 witnessSrcPcm16 0 witnessDst48 0
  have henc_eq : enc =
      wav_checked_copy_pcm_loop_typed
        (wav_checked_write_pcm16_header_typed witnessDst48 0 1 44100 4)
        44 witnessSrcPcm16 0 4 (by omega) := by
    show wav_checked_wav_encode_pcm16_into_typed 1 44100 2 witnessSrcPcm16 0 witnessDst48 0 = _
    unfold wav_checked_wav_encode_pcm16_into_typed
    simp only [hchk, show ¬ ((48 : Int) < 44) by omega, ↓reduceDIte]
    rfl
  have henc_len : aU8VecLenTyped enc = 48 := by
    rw [henc_eq, copy_pcm_loop_len, write_pcm16_header_len, hdst_len]
  have h0 : wav_checked_get_le32_typed enc 0 = 1179011410 := by
    rw [henc_eq, get_le32_copy_pcm_loop_lt _ _ _ _ _ _ _ (by omega)]
    unfold wav_checked_write_pcm16_header_typed; dsimp only
    repeat (first | rw [get_le32_put_le32_disjoint _ _ _ _ (by omega)]
                  | rw [get_le32_put_le16_disjoint _ _ _ _ (by omega)])
    exact get_le32_put_le32_same _ _ _ (by omega) (by rw [hdst_len]; omega) (by decide)
  have h4 : wav_checked_get_le32_typed enc 4 = 40 := by
    rw [henc_eq, get_le32_copy_pcm_loop_lt _ _ _ _ _ _ _ (by omega)]
    unfold wav_checked_write_pcm16_header_typed; dsimp only
    repeat (first | rw [get_le32_put_le32_disjoint _ _ _ _ (by omega)]
                  | rw [get_le32_put_le16_disjoint _ _ _ _ (by omega)])
    exact get_le32_put_le32_same _ _ _ (by omega) (by rw [put_le32_len, hdst_len]; omega) (by decide)
  have h8 : wav_checked_get_le32_typed enc 8 = 1163280727 := by
    rw [henc_eq, get_le32_copy_pcm_loop_lt _ _ _ _ _ _ _ (by omega)]
    unfold wav_checked_write_pcm16_header_typed; dsimp only
    repeat (first | rw [get_le32_put_le32_disjoint _ _ _ _ (by omega)]
                  | rw [get_le32_put_le16_disjoint _ _ _ _ (by omega)])
    exact get_le32_put_le32_same _ _ _ (by omega) (by (repeat rw [put_le32_len]); rw [hdst_len]; omega) (by decide)
  have h12 : wav_checked_get_le32_typed enc 12 = 544501094 := by
    rw [henc_eq, get_le32_copy_pcm_loop_lt _ _ _ _ _ _ _ (by omega)]
    unfold wav_checked_write_pcm16_header_typed; dsimp only
    repeat (first | rw [get_le32_put_le32_disjoint _ _ _ _ (by omega)]
                  | rw [get_le32_put_le16_disjoint _ _ _ _ (by omega)])
    exact get_le32_put_le32_same _ _ _ (by omega) (by (repeat rw [put_le32_len]); rw [hdst_len]; omega) (by decide)
  have h16 : wav_checked_get_le32_typed enc 16 = 16 := by
    rw [henc_eq, get_le32_copy_pcm_loop_lt _ _ _ _ _ _ _ (by omega)]
    unfold wav_checked_write_pcm16_header_typed; dsimp only
    repeat (first | rw [get_le32_put_le32_disjoint _ _ _ _ (by omega)]
                  | rw [get_le32_put_le16_disjoint _ _ _ _ (by omega)])
    exact get_le32_put_le32_same _ _ _ (by omega) (by (repeat rw [put_le32_len]); rw [hdst_len]; omega) (by decide)
  have h20 : wav_checked_get_le16_typed enc 20 = 1 := by
    rw [henc_eq, get_le16_copy_pcm_loop_lt _ _ _ _ _ _ _ (by omega)]
    unfold wav_checked_write_pcm16_header_typed; dsimp only
    repeat (first | rw [get_le16_put_le32_disjoint _ _ _ _ (by omega)]
                  | rw [get_le16_put_le16_disjoint _ _ _ _ (by omega)])
    exact get_le16_put_le16_same _ _ _ (by omega) (by (repeat rw [put_le32_len]); rw [hdst_len]; omega) (by omega) (by omega) (by decide)
  have h22 : wav_checked_get_le16_typed enc 22 = 1 := by
    rw [henc_eq, get_le16_copy_pcm_loop_lt _ _ _ _ _ _ _ (by omega)]
    unfold wav_checked_write_pcm16_header_typed; dsimp only
    repeat (first | rw [get_le16_put_le32_disjoint _ _ _ _ (by omega)]
                  | rw [get_le16_put_le16_disjoint _ _ _ _ (by omega)])
    exact get_le16_put_le16_same _ _ _ (by omega) (by (repeat (first | rw [put_le16_len] | rw [put_le32_len])); rw [hdst_len]; omega) (by omega) (by omega) (by decide)
  have h24 : wav_checked_get_le32_typed enc 24 = 44100 := by
    rw [henc_eq, get_le32_copy_pcm_loop_lt _ _ _ _ _ _ _ (by omega)]
    unfold wav_checked_write_pcm16_header_typed; dsimp only
    repeat (first | rw [get_le32_put_le32_disjoint _ _ _ _ (by omega)]
                  | rw [get_le32_put_le16_disjoint _ _ _ _ (by omega)])
    exact get_le32_put_le32_same _ _ _ (by omega) (by (repeat (first | rw [put_le16_len] | rw [put_le32_len])); rw [hdst_len]; omega) (by decide)
  have h28 : wav_checked_get_le32_typed enc 28 = 88200 := by
    rw [henc_eq, get_le32_copy_pcm_loop_lt _ _ _ _ _ _ _ (by omega)]
    unfold wav_checked_write_pcm16_header_typed; dsimp only
    repeat (first | rw [get_le32_put_le32_disjoint _ _ _ _ (by omega)]
                  | rw [get_le32_put_le16_disjoint _ _ _ _ (by omega)])
    exact get_le32_put_le32_same _ _ _ (by omega) (by (repeat (first | rw [put_le16_len] | rw [put_le32_len])); rw [hdst_len]; omega) (by decide)
  have h32 : wav_checked_get_le16_typed enc 32 = 2 := by
    rw [henc_eq, get_le16_copy_pcm_loop_lt _ _ _ _ _ _ _ (by omega)]
    unfold wav_checked_write_pcm16_header_typed; dsimp only
    repeat (first | rw [get_le16_put_le32_disjoint _ _ _ _ (by omega)]
                  | rw [get_le16_put_le16_disjoint _ _ _ _ (by omega)])
    exact get_le16_put_le16_same _ _ _ (by omega) (by (repeat (first | rw [put_le16_len] | rw [put_le32_len])); rw [hdst_len]; omega) (by omega) (by omega) (by decide)
  have h34 : wav_checked_get_le16_typed enc 34 = 16 := by
    rw [henc_eq, get_le16_copy_pcm_loop_lt _ _ _ _ _ _ _ (by omega)]
    unfold wav_checked_write_pcm16_header_typed; dsimp only
    repeat (first | rw [get_le16_put_le32_disjoint _ _ _ _ (by omega)]
                  | rw [get_le16_put_le16_disjoint _ _ _ _ (by omega)])
    exact get_le16_put_le16_same _ _ _ (by omega) (by (repeat (first | rw [put_le16_len] | rw [put_le32_len])); rw [hdst_len]; omega) (by omega) (by omega) (by decide)
  have h36 : wav_checked_get_le32_typed enc 36 = 1635017060 := by
    rw [henc_eq, get_le32_copy_pcm_loop_lt _ _ _ _ _ _ _ (by omega)]
    unfold wav_checked_write_pcm16_header_typed; dsimp only
    repeat (first | rw [get_le32_put_le32_disjoint _ _ _ _ (by omega)]
                  | rw [get_le32_put_le16_disjoint _ _ _ _ (by omega)])
    exact get_le32_put_le32_same _ _ _ (by omega) (by (repeat (first | rw [put_le16_len] | rw [put_le32_len])); rw [hdst_len]; omega) (by decide)
  have h40 : wav_checked_get_le32_typed enc 40 = 4 := by
    rw [henc_eq, get_le32_copy_pcm_loop_lt _ _ _ _ _ _ _ (by omega)]
    unfold wav_checked_write_pcm16_header_typed; dsimp only
    exact get_le32_put_le32_same _ _ _ (by omega) (by (repeat (first | rw [put_le16_len] | rw [put_le32_len])); rw [hdst_len]; omega) (by decide)
  have hres : wav_checked_wav_validate_into_typed enc 0 48 0 64 768000 1000 10000 16 dirtyMeta =
      wav_checked_meta_write_typed dirtyMeta 48 1 1 44100 16 2 44 4 2 48 := by
    have hriff : wav_checked_wav_has_riff_wave_p_typed enc 0 48 = true := by
      unfold wav_checked_wav_has_riff_wave_p_typed
      rw [henc_len, h0, show (0 + 8 : Int) = 8 by omega, h8, show (0 + 4 : Int) = 4 by omega, h4]; decide
    rw [validate_into_unfold_ok enc dirtyMeta 0 48 0 64 768000 1000 10000 16
          (by rw [dirtyMeta_len]; omega) (by rw [henc_len]; decide) (by decide)
          (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) hriff]
    rw [show (0 + 4 : Int) = 4 by omega, h4, show (0 + 12 : Int) = 12 by omega,
        show (0 + 8 + 40 : Int) = 48 by omega]
    unfold wav_checked_scan_chunks_start_typed
    simp only [show ((decide ((12 : Int) < 0)) || (decide ((12 : Int) > 48))) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    -- Step 1: fmt chunk at cur = 12
    unfold wav_checked_scan_chunks_loop_typed
    have hnext1 : wav_checked_check_chunk_next_typed enc 12 48 0 = 36 := by
      unfold wav_checked_check_chunk_next_typed; rw [show (12 + 4 : Int) = 16 by omega, h16]; decide
    have hfmt1 : wav_checked_check_fmt_core_typed enc 20 16 0 64 768000 = 0 := by
      unfold wav_checked_check_fmt_core_typed wav_checked_check_fmt_format_typed
      rw [h20, show (20 + 2 : Int) = 22 by omega, h22, show (20 + 4 : Int) = 24 by omega, h24,
          show (20 + 8 : Int) = 28 by omega, h28, show (20 + 12 : Int) = 32 by omega, h32,
          show (20 + 14 : Int) = 34 by omega, h34]; decide
    simp only [show (48 - 12 + 1 : Int) = 37 by omega, show ¬ ((12 : Int) = 48) by omega,
               show ¬ ((12 : Int) > 48) by omega, show ¬ ((37 : Int) ≤ 0) by omega,
               show ¬ ((0 : Int) ≥ 16) by omega, hnext1, show ¬ ((36 : Int) < 0) by omega,
               h12, show (12 + 4 : Int) = 16 by omega, h16, show (12 + 8 : Int) = 20 by omega,
               show (0 + 1 : Int) = 1 by omega,
               show ((decide ((0 : Int) > 0)) || (decide ((-1 : Int) ≥ 0))) = false by decide,
               Bool.false_eq_true, hfmt1, show ¬ ((0 : Int) < 0) by omega,
               h20, show (20 + 2 : Int) = 22 by omega, h22, show (20 + 4 : Int) = 24 by omega, h24,
               show (20 + 14 : Int) = 34 by omega, h34, show (20 + 12 : Int) = 32 by omega, h32,
               ↓reduceDIte]
    -- Step 2: data chunk at cur = 36
    unfold wav_checked_scan_chunks_loop_typed
    have hnext2 : wav_checked_check_chunk_next_typed enc 36 48 0 = 48 := by
      unfold wav_checked_check_chunk_next_typed; rw [show (36 + 4 : Int) = 40 by omega, h40]; decide
    have hdata2 : wav_checked_check_data_chunk_typed 4 0 2 1000 10000 = 2 := by decide
    simp only [show (37 - 1 : Int) = 36 by omega, show ¬ ((36 : Int) = 48) by omega,
               show ¬ ((36 : Int) > 48) by omega, show ¬ ((36 : Int) ≤ 0) by omega,
               show ¬ ((1 : Int) ≥ 16) by omega, hnext2, show ¬ ((48 : Int) < 0) by omega,
               h36, show (36 + 4 : Int) = 40 by omega, h40, show (36 + 8 : Int) = 44 by omega,
               show (1 + 1 : Int) = 2 by omega, show ¬ ((1635017060 : Int) = 544501094) by omega,
               show ((decide ((1 : Int) ≤ 0)) || (decide ((-1 : Int) ≥ 0))) = false by decide,
               Bool.false_eq_true, hdata2, show ¬ ((2 : Int) < 0) by omega, ↓reduceDIte]
    -- Step 3: EOF at cur = 48 -> finish_scan
    unfold wav_checked_scan_chunks_loop_typed
    simp only [↓reduceDIte]
    unfold wav_checked_finish_scan_typed
    simp only [show ((decide ((1 : Int) ≤ 0)) || (decide ((44 : Int) < 0))) = false by decide,
               show (decide False || decide ((-1 : Int) ≥ 0)) = false by decide,
               show ¬ ((48 : Int) < 48) by omega, Bool.false_eq_true, ↓reduceDIte]
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hrc : wav_checked_wav_meta_rc_typed
      (wav_checked_wav_validate_into_typed enc 0 48 0 64 768000 1000 10000 16 dirtyMeta) = 48 := by
    rw [hres]; exact meta_write_rc dirtyMeta hge10 48 1 1 44100 16 2 44 4 2 48
  have hvalid : wav_checked_wav_valid_p_typed enc 0 48 0 64 768000 1000 10000 16 = true := by
    have hiff := (wav_valid_iff_rc_nonneg_universal enc dirtyMeta 0 48 0 64 768000 1000 10000 16 hge10).2.2.2
    exact hiff.mpr (by rw [hrc]; omega)
  refine ⟨hchk, henc_len, hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hvalid⟩
  all_goals
    rw [hres, meta_write_ref dirtyMeta hge10 48 1 1 44100 16 2 44 4 2 48 _ (by omega) (by omega)]
    rfl

private def ieeeFloat32Byte (i : Nat) : Int :=
  match i with
  | 0 => 82  | 1 => 73  | 2 => 70  | 3 => 70   -- "RIFF"
  | 4 => 44  | 5 => 0   | 6 => 0   | 7 => 0    -- riff_size = 44
  | 8 => 87  | 9 => 65  | 10 => 86 | 11 => 69  -- "WAVE"
  | 12 => 102 | 13 => 109 | 14 => 116 | 15 => 32 -- "fmt "
  | 16 => 16 | 17 => 0  | 18 => 0  | 19 => 0   -- ck_size = 16
  | 20 => 3  | 21 => 0                         -- IEEE_FLOAT (3)
  | 22 => 2  | 23 => 0                         -- 2 channels
  | 24 => 128 | 25 => 187 | 26 => 0 | 27 => 0  -- 48000 Hz
  | 28 => 0  | 29 => 220 | 30 => 5 | 31 => 0   -- 384000 B/s
  | 32 => 8  | 33 => 0                         -- block_align = 8
  | 34 => 32 | 35 => 0                         -- 32 bits
  | 36 => 100 | 37 => 97 | 38 => 116 | 39 => 97 -- "data"
  | 40 => 8  | 41 => 0  | 42 => 0  | 43 => 0   -- data_size = 8 (1 frame)
  | _ => 0

private noncomputable def witnessIeeeFloat32Buf : List Int :=
  sparseBuf 52 ieeeFloat32Byte

/-- Witness Theorem 20: valid IEEE_FLOAT 32-bit stereo 48000 Hz WAV (52 B) is accepted by
    `wav-validate-into` with `rc = 52`, exact 10-slot metadata
    `[52, 3, 2, 48000, 32, 8, 44, 8, 1, 52]`, and `wav-valid? = true`. -/
theorem witness_ieee_float32_accepted :
    let res := wav_checked_wav_validate_into_typed witnessIeeeFloat32Buf 0 52 0 64 768000 1000 10000 16 dirtyMeta
    wav_checked_wav_meta_rc_typed res = 52 ∧
    aI64VecRefTyped res 0 = 52 ∧
    aI64VecRefTyped res 1 = 3 ∧
    aI64VecRefTyped res 2 = 2 ∧
    aI64VecRefTyped res 3 = 48000 ∧
    aI64VecRefTyped res 4 = 32 ∧
    aI64VecRefTyped res 5 = 8 ∧
    aI64VecRefTyped res 6 = 44 ∧
    aI64VecRefTyped res 7 = 8 ∧
    aI64VecRefTyped res 8 = 1 ∧
    aI64VecRefTyped res 9 = 52 ∧
    wav_checked_wav_valid_p_typed witnessIeeeFloat32Buf 0 52 0 64 768000 1000 10000 16 = true := by
  dsimp only
  have hlen : aU8VecLenTyped witnessIeeeFloat32Buf = 52 := sparseBuf_len 52 ieeeFloat32Byte
  have h0 : wav_checked_get_le32_typed witnessIeeeFloat32Buf 0 = 1179011410 :=
    sparseBuf_get_le32 52 ieeeFloat32Byte 0 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h4 : wav_checked_get_le32_typed witnessIeeeFloat32Buf 4 = 44 :=
    sparseBuf_get_le32 52 ieeeFloat32Byte 4 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h8 : wav_checked_get_le32_typed witnessIeeeFloat32Buf 8 = 1163280727 :=
    sparseBuf_get_le32 52 ieeeFloat32Byte 8 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h12 : wav_checked_get_le32_typed witnessIeeeFloat32Buf 12 = 544501094 :=
    sparseBuf_get_le32 52 ieeeFloat32Byte 12 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h16 : wav_checked_get_le32_typed witnessIeeeFloat32Buf 16 = 16 :=
    sparseBuf_get_le32 52 ieeeFloat32Byte 16 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h20 : wav_checked_get_le16_typed witnessIeeeFloat32Buf 20 = 3 :=
    sparseBuf_get_le16 52 ieeeFloat32Byte 20 (by omega) (by decide) (by decide)
  have h22 : wav_checked_get_le16_typed witnessIeeeFloat32Buf 22 = 2 :=
    sparseBuf_get_le16 52 ieeeFloat32Byte 22 (by omega) (by decide) (by decide)
  have h24 : wav_checked_get_le32_typed witnessIeeeFloat32Buf 24 = 48000 :=
    sparseBuf_get_le32 52 ieeeFloat32Byte 24 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h28 : wav_checked_get_le32_typed witnessIeeeFloat32Buf 28 = 384000 :=
    sparseBuf_get_le32 52 ieeeFloat32Byte 28 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h32 : wav_checked_get_le16_typed witnessIeeeFloat32Buf 32 = 8 :=
    sparseBuf_get_le16 52 ieeeFloat32Byte 32 (by omega) (by decide) (by decide)
  have h34 : wav_checked_get_le16_typed witnessIeeeFloat32Buf 34 = 32 :=
    sparseBuf_get_le16 52 ieeeFloat32Byte 34 (by omega) (by decide) (by decide)
  have h36 : wav_checked_get_le32_typed witnessIeeeFloat32Buf 36 = 1635017060 :=
    sparseBuf_get_le32 52 ieeeFloat32Byte 36 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h40 : wav_checked_get_le32_typed witnessIeeeFloat32Buf 40 = 8 :=
    sparseBuf_get_le32 52 ieeeFloat32Byte 40 (by omega) (by decide) (by decide) (by decide) (by decide)
  have hres : wav_checked_wav_validate_into_typed witnessIeeeFloat32Buf 0 52 0 64 768000 1000 10000 16 dirtyMeta =
      wav_checked_meta_write_typed dirtyMeta 52 3 2 48000 32 8 44 8 1 52 := by
    have hriff : wav_checked_wav_has_riff_wave_p_typed witnessIeeeFloat32Buf 0 52 = true := by
      unfold wav_checked_wav_has_riff_wave_p_typed
      rw [hlen, h0, show (0 + 8 : Int) = 8 by omega, h8, show (0 + 4 : Int) = 4 by omega, h4]; decide
    rw [validate_into_unfold_ok witnessIeeeFloat32Buf dirtyMeta 0 52 0 64 768000 1000 10000 16
          (by rw [dirtyMeta_len]; omega) (by rw [hlen]; decide) (by decide)
          (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) hriff]
    rw [show (0 + 4 : Int) = 4 by omega, h4, show (0 + 12 : Int) = 12 by omega,
        show (0 + 8 + 44 : Int) = 52 by omega]
    unfold wav_checked_scan_chunks_start_typed
    simp only [show ((decide ((12 : Int) < 0)) || (decide ((12 : Int) > 52))) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    unfold wav_checked_scan_chunks_loop_typed
    have hnext1 : wav_checked_check_chunk_next_typed witnessIeeeFloat32Buf 12 52 0 = 36 := by
      unfold wav_checked_check_chunk_next_typed; rw [show (12 + 4 : Int) = 16 by omega, h16]; decide
    have hfmt1 : wav_checked_check_fmt_core_typed witnessIeeeFloat32Buf 20 16 0 64 768000 = 0 := by
      unfold wav_checked_check_fmt_core_typed wav_checked_check_fmt_format_typed
      rw [h20, show (20 + 2 : Int) = 22 by omega, h22, show (20 + 4 : Int) = 24 by omega, h24,
          show (20 + 8 : Int) = 28 by omega, h28, show (20 + 12 : Int) = 32 by omega, h32,
          show (20 + 14 : Int) = 34 by omega, h34]; decide
    simp only [show (52 - 12 + 1 : Int) = 41 by omega, show ¬ ((12 : Int) = 52) by omega,
               show ¬ ((12 : Int) > 52) by omega, show ¬ ((41 : Int) ≤ 0) by omega,
               show ¬ ((0 : Int) ≥ 16) by omega, hnext1, show ¬ ((36 : Int) < 0) by omega,
               h12, show (12 + 4 : Int) = 16 by omega, h16, show (12 + 8 : Int) = 20 by omega,
               show (0 + 1 : Int) = 1 by omega,
               show ((decide ((0 : Int) > 0)) || (decide ((-1 : Int) ≥ 0))) = false by decide,
               Bool.false_eq_true, hfmt1, show ¬ ((0 : Int) < 0) by omega,
               h20, show (20 + 2 : Int) = 22 by omega, h22, show (20 + 4 : Int) = 24 by omega, h24,
               show (20 + 14 : Int) = 34 by omega, h34, show (20 + 12 : Int) = 32 by omega, h32,
               ↓reduceDIte]
    unfold wav_checked_scan_chunks_loop_typed
    have hnext2 : wav_checked_check_chunk_next_typed witnessIeeeFloat32Buf 36 52 0 = 52 := by
      unfold wav_checked_check_chunk_next_typed; rw [show (36 + 4 : Int) = 40 by omega, h40]; decide
    have hdata2 : wav_checked_check_data_chunk_typed 8 0 8 1000 10000 = 1 := by decide
    simp only [show (41 - 1 : Int) = 40 by omega, show ¬ ((36 : Int) = 52) by omega,
               show ¬ ((36 : Int) > 52) by omega, show ¬ ((40 : Int) ≤ 0) by omega,
               show ¬ ((1 : Int) ≥ 16) by omega, hnext2, show ¬ ((52 : Int) < 0) by omega,
               h36, show (36 + 4 : Int) = 40 by omega, h40, show (36 + 8 : Int) = 44 by omega,
               show (1 + 1 : Int) = 2 by omega, show ¬ ((1635017060 : Int) = 544501094) by omega,
               show ((decide ((3 : Int) ≤ 0)) || (decide ((-1 : Int) ≥ 0))) = false by decide,
               Bool.false_eq_true, hdata2, show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte]
    unfold wav_checked_scan_chunks_loop_typed
    simp only [↓reduceDIte]
    unfold wav_checked_finish_scan_typed
    simp only [show ((decide ((3 : Int) ≤ 0)) || (decide ((44 : Int) < 0))) = false by decide,
               show (decide False || decide ((-1 : Int) ≥ 0)) = false by decide,
               show ¬ ((52 : Int) < 52) by omega, Bool.false_eq_true, ↓reduceDIte]
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hrc : wav_checked_wav_meta_rc_typed
      (wav_checked_wav_validate_into_typed witnessIeeeFloat32Buf 0 52 0 64 768000 1000 10000 16 dirtyMeta) = 52 := by
    rw [hres]; exact meta_write_rc dirtyMeta hge10 52 3 2 48000 32 8 44 8 1 52
  have hvalid : wav_checked_wav_valid_p_typed witnessIeeeFloat32Buf 0 52 0 64 768000 1000 10000 16 = true := by
    have hiff := (wav_valid_iff_rc_nonneg_universal witnessIeeeFloat32Buf dirtyMeta 0 52 0 64 768000 1000 10000 16 hge10).2.2.2
    exact hiff.mpr (by rw [hrc]; omega)
  refine ⟨hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hvalid⟩
  all_goals
    rw [hres, meta_write_ref dirtyMeta hge10 52 3 2 48000 32 8 44 8 1 52 _ (by omega) (by omega)]
    rfl

private def extensiblePcmByte (i : Nat) : Int :=
  match i with
  | 0 => 82  | 1 => 73  | 2 => 70  | 3 => 70    -- "RIFF"
  | 4 => 66  | 5 => 0   | 6 => 0   | 7 => 0     -- riff_size = 66
  | 8 => 87  | 9 => 65  | 10 => 86 | 11 => 69   -- "WAVE"
  | 12 => 102 | 13 => 109 | 14 => 116 | 15 => 32 -- "fmt "
  | 16 => 40 | 17 => 0  | 18 => 0  | 19 => 0    -- ck_size = 40
  | 20 => 254 | 21 => 255                       -- WAVE_FORMAT_EXTENSIBLE (0xFFFE = 65534)
  | 22 => 2  | 23 => 0                          -- 2 channels
  | 24 => 128 | 25 => 187 | 26 => 0 | 27 => 0   -- 48000 Hz
  | 28 => 0  | 29 => 101 | 30 => 4 | 31 => 0    -- 288000 B/s (48000 * 6)
  | 32 => 6  | 33 => 0                          -- block_align = 6
  | 34 => 24 | 35 => 0                          -- 24 bits
  | 36 => 22 | 37 => 0                          -- cbSize = 22
  | 38 => 24 | 39 => 0                          -- wValidBitsPerSample = 24
  | 40 => 3  | 41 => 0  | 42 => 0  | 43 => 0    -- dwChannelMask = FL|FR
  | 44 => 1  | 45 => 0  | 46 => 0  | 47 => 0    -- PCM GUID w0 = 1
  | 48 => 0  | 49 => 0  | 50 => 16 | 51 => 0    -- PCM GUID w1 = 1048576
  | 52 => 128 | 53 => 0 | 54 => 0  | 55 => 170  -- PCM GUID w2 = 2852126848
  | 56 => 0  | 57 => 56 | 58 => 155 | 59 => 113 -- PCM GUID w3 = 1905997824
  | 60 => 100 | 61 => 97 | 62 => 116 | 63 => 97 -- "data"
  | 64 => 6  | 65 => 0  | 66 => 0  | 67 => 0    -- data_size = 6 (1 frame)
  | _ => 0

private noncomputable def witnessExtensiblePcmBuf : List Int :=
  sparseBuf 74 extensiblePcmByte

/-- Witness Theorem 21: valid `WAVE_FORMAT_EXTENSIBLE` (`0xFFFE`) 24-bit stereo 48000 Hz WAV
    with exact PCM KSDATAFORMAT_SUBTYPE 16-byte GUID (74 B) is accepted with `rc = 74`, exact
    10-slot metadata `[74, 65534, 2, 48000, 24, 6, 68, 6, 1, 74]`, and `wav-valid? = true`. -/
theorem witness_extensible_pcm_guid_accepted :
    let res := wav_checked_wav_validate_into_typed witnessExtensiblePcmBuf 0 74 0 64 768000 1000 10000 16 dirtyMeta
    wav_checked_wav_extensible_subtype_typed witnessExtensiblePcmBuf 44 = 1 ∧
    wav_checked_wav_meta_rc_typed res = 74 ∧
    aI64VecRefTyped res 0 = 74 ∧
    aI64VecRefTyped res 1 = 65534 ∧
    aI64VecRefTyped res 2 = 2 ∧
    aI64VecRefTyped res 3 = 48000 ∧
    aI64VecRefTyped res 4 = 24 ∧
    aI64VecRefTyped res 5 = 6 ∧
    aI64VecRefTyped res 6 = 68 ∧
    aI64VecRefTyped res 7 = 6 ∧
    aI64VecRefTyped res 8 = 1 ∧
    aI64VecRefTyped res 9 = 74 ∧
    wav_checked_wav_valid_p_typed witnessExtensiblePcmBuf 0 74 0 64 768000 1000 10000 16 = true := by
  dsimp only
  have hlen : aU8VecLenTyped witnessExtensiblePcmBuf = 74 := sparseBuf_len 74 extensiblePcmByte
  have h0 : wav_checked_get_le32_typed witnessExtensiblePcmBuf 0 = 1179011410 :=
    sparseBuf_get_le32 74 extensiblePcmByte 0 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h4 : wav_checked_get_le32_typed witnessExtensiblePcmBuf 4 = 66 :=
    sparseBuf_get_le32 74 extensiblePcmByte 4 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h8 : wav_checked_get_le32_typed witnessExtensiblePcmBuf 8 = 1163280727 :=
    sparseBuf_get_le32 74 extensiblePcmByte 8 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h12 : wav_checked_get_le32_typed witnessExtensiblePcmBuf 12 = 544501094 :=
    sparseBuf_get_le32 74 extensiblePcmByte 12 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h16 : wav_checked_get_le32_typed witnessExtensiblePcmBuf 16 = 40 :=
    sparseBuf_get_le32 74 extensiblePcmByte 16 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h20 : wav_checked_get_le16_typed witnessExtensiblePcmBuf 20 = 65534 :=
    sparseBuf_get_le16 74 extensiblePcmByte 20 (by omega) (by decide) (by decide)
  have h22 : wav_checked_get_le16_typed witnessExtensiblePcmBuf 22 = 2 :=
    sparseBuf_get_le16 74 extensiblePcmByte 22 (by omega) (by decide) (by decide)
  have h24 : wav_checked_get_le32_typed witnessExtensiblePcmBuf 24 = 48000 :=
    sparseBuf_get_le32 74 extensiblePcmByte 24 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h28 : wav_checked_get_le32_typed witnessExtensiblePcmBuf 28 = 288000 :=
    sparseBuf_get_le32 74 extensiblePcmByte 28 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h32 : wav_checked_get_le16_typed witnessExtensiblePcmBuf 32 = 6 :=
    sparseBuf_get_le16 74 extensiblePcmByte 32 (by omega) (by decide) (by decide)
  have h34 : wav_checked_get_le16_typed witnessExtensiblePcmBuf 34 = 24 :=
    sparseBuf_get_le16 74 extensiblePcmByte 34 (by omega) (by decide) (by decide)
  have h36 : wav_checked_get_le16_typed witnessExtensiblePcmBuf 36 = 22 :=
    sparseBuf_get_le16 74 extensiblePcmByte 36 (by omega) (by decide) (by decide)
  have h38 : wav_checked_get_le16_typed witnessExtensiblePcmBuf 38 = 24 :=
    sparseBuf_get_le16 74 extensiblePcmByte 38 (by omega) (by decide) (by decide)
  have h44 : wav_checked_get_le32_typed witnessExtensiblePcmBuf 44 = 1 :=
    sparseBuf_get_le32 74 extensiblePcmByte 44 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h48 : wav_checked_get_le32_typed witnessExtensiblePcmBuf 48 = 1048576 :=
    sparseBuf_get_le32 74 extensiblePcmByte 48 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h52 : wav_checked_get_le32_typed witnessExtensiblePcmBuf 52 = 2852126848 :=
    sparseBuf_get_le32 74 extensiblePcmByte 52 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h56 : wav_checked_get_le32_typed witnessExtensiblePcmBuf 56 = 1905997824 :=
    sparseBuf_get_le32 74 extensiblePcmByte 56 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h60 : wav_checked_get_le32_typed witnessExtensiblePcmBuf 60 = 1635017060 :=
    sparseBuf_get_le32 74 extensiblePcmByte 60 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h64 : wav_checked_get_le32_typed witnessExtensiblePcmBuf 64 = 6 :=
    sparseBuf_get_le32 74 extensiblePcmByte 64 (by omega) (by decide) (by decide) (by decide) (by decide)
  have hsub : wav_checked_wav_extensible_subtype_typed witnessExtensiblePcmBuf 44 = 1 := by
    unfold wav_checked_wav_extensible_subtype_typed
    rw [hlen, h44, show (44 + 4 : Int) = 48 by omega, h48, show (44 + 8 : Int) = 52 by omega, h52,
        show (44 + 12 : Int) = 56 by omega, h56]; decide
  have hres : wav_checked_wav_validate_into_typed witnessExtensiblePcmBuf 0 74 0 64 768000 1000 10000 16 dirtyMeta =
      wav_checked_meta_write_typed dirtyMeta 74 65534 2 48000 24 6 68 6 1 74 := by
    have hriff : wav_checked_wav_has_riff_wave_p_typed witnessExtensiblePcmBuf 0 74 = true := by
      unfold wav_checked_wav_has_riff_wave_p_typed
      rw [hlen, h0, show (0 + 8 : Int) = 8 by omega, h8, show (0 + 4 : Int) = 4 by omega, h4]; decide
    rw [validate_into_unfold_ok witnessExtensiblePcmBuf dirtyMeta 0 74 0 64 768000 1000 10000 16
          (by rw [dirtyMeta_len]; omega) (by rw [hlen]; decide) (by decide)
          (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) hriff]
    rw [show (0 + 4 : Int) = 4 by omega, h4, show (0 + 12 : Int) = 12 by omega,
        show (0 + 8 + 66 : Int) = 74 by omega]
    unfold wav_checked_scan_chunks_start_typed
    simp only [show ((decide ((12 : Int) < 0)) || (decide ((12 : Int) > 74))) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    unfold wav_checked_scan_chunks_loop_typed
    have hnext1 : wav_checked_check_chunk_next_typed witnessExtensiblePcmBuf 12 74 0 = 60 := by
      unfold wav_checked_check_chunk_next_typed; rw [show (12 + 4 : Int) = 16 by omega, h16]; decide
    have hfmt1 : wav_checked_check_fmt_core_typed witnessExtensiblePcmBuf 20 40 0 64 768000 = 0 := by
      unfold wav_checked_check_fmt_core_typed wav_checked_check_fmt_format_typed
      rw [h20, show (20 + 2 : Int) = 22 by omega, h22, show (20 + 4 : Int) = 24 by omega, h24,
          show (20 + 8 : Int) = 28 by omega, h28, show (20 + 12 : Int) = 32 by omega, h32,
          show (20 + 14 : Int) = 34 by omega, h34, show (20 + 16 : Int) = 36 by omega, h36,
          show (20 + 18 : Int) = 38 by omega, h38, show (20 + 24 : Int) = 44 by omega, hsub]; decide
    simp only [show (74 - 12 + 1 : Int) = 63 by omega, show ¬ ((12 : Int) = 74) by omega,
               show ¬ ((12 : Int) > 74) by omega, show ¬ ((63 : Int) ≤ 0) by omega,
               show ¬ ((0 : Int) ≥ 16) by omega, hnext1, show ¬ ((60 : Int) < 0) by omega,
               h12, show (12 + 4 : Int) = 16 by omega, h16, show (12 + 8 : Int) = 20 by omega,
               show (0 + 1 : Int) = 1 by omega,
               show ((decide ((0 : Int) > 0)) || (decide ((-1 : Int) ≥ 0))) = false by decide,
               Bool.false_eq_true, hfmt1, show ¬ ((0 : Int) < 0) by omega,
               h20, show (20 + 2 : Int) = 22 by omega, h22, show (20 + 4 : Int) = 24 by omega, h24,
               show (20 + 14 : Int) = 34 by omega, h34, show (20 + 12 : Int) = 32 by omega, h32,
               ↓reduceDIte]
    unfold wav_checked_scan_chunks_loop_typed
    have hnext2 : wav_checked_check_chunk_next_typed witnessExtensiblePcmBuf 60 74 0 = 74 := by
      unfold wav_checked_check_chunk_next_typed; rw [show (60 + 4 : Int) = 64 by omega, h64]; decide
    have hdata2 : wav_checked_check_data_chunk_typed 6 0 6 1000 10000 = 1 := by decide
    simp only [show (63 - 1 : Int) = 62 by omega, show ¬ ((60 : Int) = 74) by omega,
               show ¬ ((60 : Int) > 74) by omega, show ¬ ((62 : Int) ≤ 0) by omega,
               show ¬ ((1 : Int) ≥ 16) by omega, hnext2, show ¬ ((74 : Int) < 0) by omega,
               h60, show (60 + 4 : Int) = 64 by omega, h64, show (60 + 8 : Int) = 68 by omega,
               show (1 + 1 : Int) = 2 by omega, show ¬ ((1635017060 : Int) = 544501094) by omega,
               show ((decide ((65534 : Int) ≤ 0)) || (decide ((-1 : Int) ≥ 0))) = false by decide,
               Bool.false_eq_true, hdata2, show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte]
    unfold wav_checked_scan_chunks_loop_typed
    simp only [↓reduceDIte]
    unfold wav_checked_finish_scan_typed
    simp only [show ((decide ((65534 : Int) ≤ 0)) || (decide ((68 : Int) < 0))) = false by decide,
               show (decide False || decide ((-1 : Int) ≥ 0)) = false by decide,
               show ¬ ((74 : Int) < 74) by omega, Bool.false_eq_true, ↓reduceDIte]
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hrc : wav_checked_wav_meta_rc_typed
      (wav_checked_wav_validate_into_typed witnessExtensiblePcmBuf 0 74 0 64 768000 1000 10000 16 dirtyMeta) = 74 := by
    rw [hres]; exact meta_write_rc dirtyMeta hge10 74 65534 2 48000 24 6 68 6 1 74
  have hvalid : wav_checked_wav_valid_p_typed witnessExtensiblePcmBuf 0 74 0 64 768000 1000 10000 16 = true := by
    have hiff := (wav_valid_iff_rc_nonneg_universal witnessExtensiblePcmBuf dirtyMeta 0 74 0 64 768000 1000 10000 16 hge10).2.2.2
    exact hiff.mpr (by rw [hrc]; omega)
  refine ⟨hsub, hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hvalid⟩
  all_goals
    rw [hres, meta_write_ref dirtyMeta hge10 74 65534 2 48000 24 6 68 6 1 74 _ (by omega) (by omega)]
    rfl

private def oddJunkPadByte (i : Nat) : Int :=
  match i with
  | 0 => 82  | 1 => 73  | 2 => 70  | 3 => 70    -- "RIFF"
  | 4 => 52  | 5 => 0   | 6 => 0   | 7 => 0     -- riff_size = 52
  | 8 => 87  | 9 => 65  | 10 => 86 | 11 => 69   -- "WAVE"
  | 12 => 74 | 13 => 85 | 14 => 78 | 15 => 75   -- "JUNK"
  | 16 => 3  | 17 => 0  | 18 => 0  | 19 => 0    -- odd ck_size = 3 (+ 1B pad -> next=24)
  | 24 => 102 | 25 => 109 | 26 => 116 | 27 => 32 -- "fmt "
  | 28 => 16 | 29 => 0  | 30 => 0  | 31 => 0    -- ck_size = 16
  | 32 => 1  | 33 => 0                          -- PCM (1)
  | 34 => 1  | 35 => 0                          -- 1 channel
  | 36 => 68 | 37 => 172 | 38 => 0 | 39 => 0    -- 44100 Hz
  | 40 => 136 | 41 => 88 | 42 => 1 | 43 => 0    -- 88200 B/s
  | 44 => 2  | 45 => 0                          -- block_align = 2
  | 46 => 16 | 47 => 0                          -- 16 bits
  | 48 => 100 | 49 => 97 | 50 => 116 | 51 => 97 -- "data"
  | 52 => 4  | 53 => 0  | 54 => 0  | 55 => 0    -- data_size = 4 (2 frames)
  | _ => 0

private noncomputable def witnessOddJunkPadBuf : List Int :=
  sparseBuf 60 oddJunkPadByte

/-- Witness Theorem 22: valid PCM16 WAV containing an odd-size `"JUNK"` auxiliary chunk (3 B
    payload + 1 B pad, 60 B total) is accepted under `flags = 0` with `rc = 60` and exact
    10-slot metadata `[60, 1, 1, 44100, 16, 2, 56, 4, 2, 60]`, and rejected with `-9` under
    `FLAG-STRICT-CHUNKS` (`flags = 8`). -/
theorem witness_odd_junk_pad_accepted :
    let res := wav_checked_wav_validate_into_typed witnessOddJunkPadBuf 0 60 0 64 768000 1000 10000 16 dirtyMeta
    let res_strict := wav_checked_wav_validate_into_typed witnessOddJunkPadBuf 0 60 8 64 768000 1000 10000 16 dirtyMeta
    wav_checked_wav_meta_rc_typed res = 60 ∧
    aI64VecRefTyped res 0 = 60 ∧
    aI64VecRefTyped res 1 = 1 ∧
    aI64VecRefTyped res 2 = 1 ∧
    aI64VecRefTyped res 3 = 44100 ∧
    aI64VecRefTyped res 4 = 16 ∧
    aI64VecRefTyped res 5 = 2 ∧
    aI64VecRefTyped res 6 = 56 ∧
    aI64VecRefTyped res 7 = 4 ∧
    aI64VecRefTyped res 8 = 2 ∧
    aI64VecRefTyped res 9 = 60 ∧
    wav_checked_wav_valid_p_typed witnessOddJunkPadBuf 0 60 0 64 768000 1000 10000 16 = true ∧
    wav_checked_wav_meta_rc_typed res_strict = -9 := by
  dsimp only
  have hlen : aU8VecLenTyped witnessOddJunkPadBuf = 60 := sparseBuf_len 60 oddJunkPadByte
  have h0 : wav_checked_get_le32_typed witnessOddJunkPadBuf 0 = 1179011410 :=
    sparseBuf_get_le32 60 oddJunkPadByte 0 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h4 : wav_checked_get_le32_typed witnessOddJunkPadBuf 4 = 52 :=
    sparseBuf_get_le32 60 oddJunkPadByte 4 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h8 : wav_checked_get_le32_typed witnessOddJunkPadBuf 8 = 1163280727 :=
    sparseBuf_get_le32 60 oddJunkPadByte 8 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h12 : wav_checked_get_le32_typed witnessOddJunkPadBuf 12 = 1263424842 :=
    sparseBuf_get_le32 60 oddJunkPadByte 12 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h16 : wav_checked_get_le32_typed witnessOddJunkPadBuf 16 = 3 :=
    sparseBuf_get_le32 60 oddJunkPadByte 16 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h24 : wav_checked_get_le32_typed witnessOddJunkPadBuf 24 = 544501094 :=
    sparseBuf_get_le32 60 oddJunkPadByte 24 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h28 : wav_checked_get_le32_typed witnessOddJunkPadBuf 28 = 16 :=
    sparseBuf_get_le32 60 oddJunkPadByte 28 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h32 : wav_checked_get_le16_typed witnessOddJunkPadBuf 32 = 1 :=
    sparseBuf_get_le16 60 oddJunkPadByte 32 (by omega) (by decide) (by decide)
  have h34 : wav_checked_get_le16_typed witnessOddJunkPadBuf 34 = 1 :=
    sparseBuf_get_le16 60 oddJunkPadByte 34 (by omega) (by decide) (by decide)
  have h36 : wav_checked_get_le32_typed witnessOddJunkPadBuf 36 = 44100 :=
    sparseBuf_get_le32 60 oddJunkPadByte 36 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h40 : wav_checked_get_le32_typed witnessOddJunkPadBuf 40 = 88200 :=
    sparseBuf_get_le32 60 oddJunkPadByte 40 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h44 : wav_checked_get_le16_typed witnessOddJunkPadBuf 44 = 2 :=
    sparseBuf_get_le16 60 oddJunkPadByte 44 (by omega) (by decide) (by decide)
  have h46 : wav_checked_get_le16_typed witnessOddJunkPadBuf 46 = 16 :=
    sparseBuf_get_le16 60 oddJunkPadByte 46 (by omega) (by decide) (by decide)
  have h48 : wav_checked_get_le32_typed witnessOddJunkPadBuf 48 = 1635017060 :=
    sparseBuf_get_le32 60 oddJunkPadByte 48 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h52 : wav_checked_get_le32_typed witnessOddJunkPadBuf 52 = 4 :=
    sparseBuf_get_le32 60 oddJunkPadByte 52 (by omega) (by decide) (by decide) (by decide) (by decide)
  have hriff : wav_checked_wav_has_riff_wave_p_typed witnessOddJunkPadBuf 0 60 = true := by
    unfold wav_checked_wav_has_riff_wave_p_typed
    rw [hlen, h0, show (0 + 8 : Int) = 8 by omega, h8, show (0 + 4 : Int) = 4 by omega, h4]; decide
  have hnext0_0 : wav_checked_check_chunk_next_typed witnessOddJunkPadBuf 12 60 0 = 24 := by
    unfold wav_checked_check_chunk_next_typed; rw [show (12 + 4 : Int) = 16 by omega, h16]; decide
  have hnext0_8 : wav_checked_check_chunk_next_typed witnessOddJunkPadBuf 12 60 8 = 24 := by
    unfold wav_checked_check_chunk_next_typed; rw [show (12 + 4 : Int) = 16 by omega, h16]; decide
  have hres : wav_checked_wav_validate_into_typed witnessOddJunkPadBuf 0 60 0 64 768000 1000 10000 16 dirtyMeta =
      wav_checked_meta_write_typed dirtyMeta 60 1 1 44100 16 2 56 4 2 60 := by
    rw [validate_into_unfold_ok witnessOddJunkPadBuf dirtyMeta 0 60 0 64 768000 1000 10000 16
          (by rw [dirtyMeta_len]; omega) (by rw [hlen]; decide) (by decide)
          (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) hriff]
    rw [show (0 + 4 : Int) = 4 by omega, h4, show (0 + 12 : Int) = 12 by omega,
        show (0 + 8 + 52 : Int) = 60 by omega]
    unfold wav_checked_scan_chunks_start_typed
    simp only [show ((decide ((12 : Int) < 0)) || (decide ((12 : Int) > 60))) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    -- Step 1: odd JUNK chunk at cur = 12 (ck_size = 3, +1 pad -> next = 24)
    unfold wav_checked_scan_chunks_loop_typed
    simp only [show (60 - 12 + 1 : Int) = 49 by omega, show ¬ ((12 : Int) = 60) by omega,
               show ¬ ((12 : Int) > 60) by omega, show ¬ ((49 : Int) ≤ 0) by omega,
               show ¬ ((0 : Int) ≥ 16) by omega, hnext0_0, show ¬ ((24 : Int) < 0) by omega,
               h12, show (0 + 1 : Int) = 1 by omega, show ¬ ((1263424842 : Int) = 544501094) by omega,
               show ¬ ((1263424842 : Int) = 1635017060) by omega,
               show wav_checked_flag_set_p_typed 0 8 = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    -- Step 2: fmt chunk at cur = 24 -> next = 48
    unfold wav_checked_scan_chunks_loop_typed
    have hnext1 : wav_checked_check_chunk_next_typed witnessOddJunkPadBuf 24 60 0 = 48 := by
      unfold wav_checked_check_chunk_next_typed; rw [show (24 + 4 : Int) = 28 by omega, h28]; decide
    have hfmt1 : wav_checked_check_fmt_core_typed witnessOddJunkPadBuf 32 16 0 64 768000 = 0 := by
      unfold wav_checked_check_fmt_core_typed wav_checked_check_fmt_format_typed
      rw [h32, show (32 + 2 : Int) = 34 by omega, h34, show (32 + 4 : Int) = 36 by omega, h36,
          show (32 + 8 : Int) = 40 by omega, h40, show (32 + 12 : Int) = 44 by omega, h44,
          show (32 + 14 : Int) = 46 by omega, h46]; decide
    simp only [show (49 - 1 : Int) = 48 by omega, show ¬ ((24 : Int) = 60) by omega,
               show ¬ ((24 : Int) > 60) by omega, show ¬ ((48 : Int) ≤ 0) by omega,
               show ¬ ((1 : Int) ≥ 16) by omega, hnext1, show ¬ ((48 : Int) < 0) by omega,
               h24, show (24 + 4 : Int) = 28 by omega, h28, show (24 + 8 : Int) = 32 by omega,
               show (1 + 1 : Int) = 2 by omega,
               show ((decide ((0 : Int) > 0)) || (decide ((-1 : Int) ≥ 0))) = false by decide,
               Bool.false_eq_true, hfmt1, show ¬ ((0 : Int) < 0) by omega,
               h32, show (32 + 2 : Int) = 34 by omega, h34, show (32 + 4 : Int) = 36 by omega, h36,
               show (32 + 14 : Int) = 46 by omega, h46, show (32 + 12 : Int) = 44 by omega, h44,
               ↓reduceDIte]
    -- Step 3: data chunk at cur = 48 -> next = 60
    unfold wav_checked_scan_chunks_loop_typed
    have hnext2 : wav_checked_check_chunk_next_typed witnessOddJunkPadBuf 48 60 0 = 60 := by
      unfold wav_checked_check_chunk_next_typed; rw [show (48 + 4 : Int) = 52 by omega, h52]; decide
    have hdata2 : wav_checked_check_data_chunk_typed 4 0 2 1000 10000 = 2 := by decide
    simp only [show (48 - 1 : Int) = 47 by omega, show ¬ ((48 : Int) = 60) by omega,
               show ¬ ((48 : Int) > 60) by omega, show ¬ ((47 : Int) ≤ 0) by omega,
               show ¬ ((2 : Int) ≥ 16) by omega, hnext2, show ¬ ((60 : Int) < 0) by omega,
               h48, show (48 + 4 : Int) = 52 by omega, h52, show (48 + 8 : Int) = 56 by omega,
               show (2 + 1 : Int) = 3 by omega, show ¬ ((1635017060 : Int) = 544501094) by omega,
               show ((decide ((1 : Int) ≤ 0)) || (decide ((-1 : Int) ≥ 0))) = false by decide,
               Bool.false_eq_true, hdata2, show ¬ ((2 : Int) < 0) by omega, ↓reduceDIte]
    -- Step 4: EOF at cur = 60
    unfold wav_checked_scan_chunks_loop_typed
    simp only [↓reduceDIte]
    unfold wav_checked_finish_scan_typed
    simp only [show ((decide ((1 : Int) ≤ 0)) || (decide ((56 : Int) < 0))) = false by decide,
               show (decide False || decide ((-1 : Int) ≥ 0)) = false by decide,
               show ¬ ((60 : Int) < 60) by omega, Bool.false_eq_true, ↓reduceDIte]
  have hstrict : wav_checked_wav_validate_into_typed witnessOddJunkPadBuf 0 60 8 64 768000 1000 10000 16 dirtyMeta =
      wav_checked_meta_fail_typed dirtyMeta (-9) := by
    rw [validate_into_unfold_ok witnessOddJunkPadBuf dirtyMeta 0 60 8 64 768000 1000 10000 16
          (by rw [dirtyMeta_len]; omega) (by rw [hlen]; decide) (by decide)
          (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) hriff]
    rw [show (0 + 4 : Int) = 4 by omega, h4, show (0 + 12 : Int) = 12 by omega,
        show (0 + 8 + 52 : Int) = 60 by omega]
    unfold wav_checked_scan_chunks_start_typed
    simp only [show ((decide ((12 : Int) < 0)) || (decide ((12 : Int) > 60))) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    unfold wav_checked_scan_chunks_loop_typed
    simp only [show (60 - 12 + 1 : Int) = 49 by omega, show ¬ ((12 : Int) = 60) by omega,
               show ¬ ((12 : Int) > 60) by omega, show ¬ ((49 : Int) ≤ 0) by omega,
               show ¬ ((0 : Int) ≥ 16) by omega, hnext0_8, show ¬ ((24 : Int) < 0) by omega,
               h12, show ¬ ((1263424842 : Int) = 544501094) by omega,
               show ¬ ((1263424842 : Int) = 1635017060) by omega,
               show wav_checked_flag_set_p_typed 8 8 = true by decide, ↓reduceDIte]
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hrc : wav_checked_wav_meta_rc_typed
      (wav_checked_wav_validate_into_typed witnessOddJunkPadBuf 0 60 0 64 768000 1000 10000 16 dirtyMeta) = 60 := by
    rw [hres]; exact meta_write_rc dirtyMeta hge10 60 1 1 44100 16 2 56 4 2 60
  have hrc_strict : wav_checked_wav_meta_rc_typed
      (wav_checked_wav_validate_into_typed witnessOddJunkPadBuf 0 60 8 64 768000 1000 10000 16 dirtyMeta) = -9 := by
    rw [hstrict]; exact meta_fail_rc_typed dirtyMeta (-9) hge10
  have hvalid : wav_checked_wav_valid_p_typed witnessOddJunkPadBuf 0 60 0 64 768000 1000 10000 16 = true := by
    have hiff := (wav_valid_iff_rc_nonneg_universal witnessOddJunkPadBuf dirtyMeta 0 60 0 64 768000 1000 10000 16 hge10).2.2.2
    exact hiff.mpr (by rw [hrc]; omega)
  refine ⟨hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hvalid, hrc_strict⟩
  all_goals
    rw [hres, meta_write_ref dirtyMeta hge10 60 1 1 44100 16 2 56 4 2 60 _ (by omega) (by omega)]
    rfl

end WavCheckedProof

#print axioms WavCheckedProof.wav_flags_and_bounds_exact_universal
#print axioms WavCheckedProof.wav_meta_undersized_and_reuse_hygiene_universal
#print axioms WavCheckedProof.wav_validate_bad_args_and_header_universal
#print axioms WavCheckedProof.wav_finish_scan_missing_and_trailing_universal
#print axioms WavCheckedProof.wav_chunk_framing_truncation_and_pad_universal
#print axioms WavCheckedProof.wav_chunk_storm_dos_cap_universal
#print axioms WavCheckedProof.wav_fmt_data_ordering_universal
#print axioms WavCheckedProof.wav_bits_valid_and_extensible_guid_universal
#print axioms WavCheckedProof.wav_fmt_format_tags_pcm_float_universal
#print axioms WavCheckedProof.wav_fmt_extensible_rules_universal
#print axioms WavCheckedProof.wav_fmt_cve_consistency_universal
#print axioms WavCheckedProof.wav_data_alignment_and_bomb_caps_universal
#print axioms WavCheckedProof.wav_unknown_aux_chunk_strict_vs_skip_universal
#print axioms WavCheckedProof.wav_validate_into_error_hygiene_universal
#print axioms WavCheckedProof.wav_valid_iff_rc_nonneg_universal
#print axioms WavCheckedProof.wav_encode_pcm16_size_and_check_universal
#print axioms WavCheckedProof.wav_encode_pcm16_error_leaves_dst_untouched_universal
#print axioms WavCheckedProof.wav_err_msg_nonempty_universal
#print axioms WavCheckedProof.witness_encode_pcm16_roundtrip
#print axioms WavCheckedProof.witness_ieee_float32_accepted
#print axioms WavCheckedProof.witness_extensible_pcm_guid_accepted
#print axioms WavCheckedProof.witness_odd_junk_pad_accepted
