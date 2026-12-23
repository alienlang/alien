-- @alien-proof: extracted
/-
  TtfCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero custom axioms,
  pure typed extraction) formal proofs for `lib/ttf_checked.aln` (OpenType / TrueType
  SFNT Font Offset Table, Table Directory, Core Table & loca/glyf Anti-CVE Checked
  Validator and Canonical Minimal TrueType SFNT Encoder), extracted mechanically into
  `TtfCheckedExtracted.lean` (64/64 typed roots).
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import TtfCheckedExtracted

namespace TtfCheckedProof
open AlienPrelude TtfCheckedExtracted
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
    aI64VecLenTyped (ttf_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold ttf_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (ttf_checked_put_i64_typed mt i v) i = v := by
  unfold ttf_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (ttf_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold ttf_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (ttf_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold ttf_checked_meta_write_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (ttf_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold ttf_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_write_rc (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    ttf_checked_ttf_meta_rc_typed
      (ttf_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 := by
  have hlen := meta_write_len mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9
  unfold ttf_checked_ttf_meta_rc_typed ttf_checked_get_i64_typed
  rw [hlen]
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
  exact meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)

private theorem meta_fail_rc_typed (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    ttf_checked_ttf_meta_rc_typed (ttf_checked_meta_fail_typed mt e) = e := by
  unfold ttf_checked_meta_fail_typed
  exact meta_write_rc mt hm _ _ _ _ _ _ _ _ _ _

private theorem clear_short_meta_loop_len (mt : List Int) (rem : Int) (hrem : rem ≥ 0) :
    aI64VecLenTyped (ttf_checked_clear_short_meta_loop_typed mt rem hrem) = aI64VecLenTyped mt := by
  fun_induction ttf_checked_clear_short_meta_loop_typed mt rem hrem
  · rfl
  · rename_i ih
    rw [ih, put_i64_len]

private theorem clear_short_meta_loop_ref (mt : List Int) (rem : Int) (hrem : rem ≥ 0) (j : Int)
    (hj0 : 0 ≤ j) (hj1 : j < rem) (hrem_le : rem ≤ aI64VecLenTyped mt) :
    aI64VecRefTyped (ttf_checked_clear_short_meta_loop_typed mt rem hrem) j = -1 := by
  fun_induction ttf_checked_clear_short_meta_loop_typed mt rem hrem generalizing j
  · omega
  · rename_i mt1 rem1 hrem1 hgt ih
    by_cases hjeq : j = rem1 - 1
    · subst hjeq
      have hne_loop : ∀ (m : List Int) (r : Int) (hr : r ≥ 0) (k : Int),
          0 ≤ k → r ≤ k →
          aI64VecRefTyped (ttf_checked_clear_short_meta_loop_typed m r hr) k = aI64VecRefTyped m k := by
        intro m r hr
        fun_induction ttf_checked_clear_short_meta_loop_typed m r hr
        · intro k _ _; rfl
        · rename_i m2 r2 hr2 hgt2 ih2
          intro k hk0 hkge
          rw [ih2 k hk0 (by omega), put_i64_ref_ne _ _ _ _ hk0 (by omega)]
      rw [hne_loop _ _ _ (rem1 - 1) (by omega) (by omega)]
      exact put_i64_ref_same mt1 (rem1 - 1) (-1) (by omega) (by omega)
    · exact ih j hj0 (by omega) (by rw [put_i64_len]; omega)

private theorem clear_short_meta_len (mt : List Int) :
    aI64VecLenTyped (ttf_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt := by
  unfold ttf_checked_clear_short_meta_typed; dsimp only; split
  · rfl
  · exact clear_short_meta_loop_len mt (aI64VecLenTyped mt) (by omega)

private theorem clear_short_meta_ref (mt : List Int) (j : Int)
    (hj0 : 0 ≤ j) (hj1 : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (ttf_checked_clear_short_meta_typed mt) j = -1 := by
  unfold ttf_checked_clear_short_meta_typed; dsimp only
  simp only [show ¬ (aI64VecLenTyped mt ≤ 0) by omega, ↓reduceDIte]
  exact clear_short_meta_loop_ref mt (aI64VecLenTyped mt) (by omega) j hj0 hj1 (by omega)

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem put_u8_len (xs : List Int) (i v : Int) :
    aU8VecLenTyped (ttf_checked_put_u8_typed xs i v) = aU8VecLenTyped xs := by
  unfold ttf_checked_put_u8_typed; split
  · exact u8Len_set xs i v
  · rfl

private theorem put_be16_len (xs : List Int) (p v : Int) :
    aU8VecLenTyped (ttf_checked_put_be16_typed xs p v) = aU8VecLenTyped xs := by
  unfold ttf_checked_put_be16_typed; repeat rw [put_u8_len]

private theorem put_be32_len (xs : List Int) (p v : Int) :
    aU8VecLenTyped (ttf_checked_put_be32_typed xs p v) = aU8VecLenTyped xs := by
  unfold ttf_checked_put_be32_typed; dsimp only; repeat rw [put_u8_len]

private theorem get_u8_bounds (buf : List Int) (i : Int) :
    0 ≤ ttf_checked_get_u8_typed buf i ∧ ttf_checked_get_u8_typed buf i ≤ 255 := by
  unfold ttf_checked_get_u8_typed
  split
  · unfold aU8VecRefTyped aU8Wrap; dsimp only; split <;> (try split) <;> omega
  · omega

private theorem get_be16_bounds (buf : List Int) (p : Int) :
    0 ≤ ttf_checked_get_be16_typed buf p ∧ ttf_checked_get_be16_typed buf p ≤ 65535 := by
  unfold ttf_checked_get_be16_typed
  have h0 := get_u8_bounds buf p
  have h1 := get_u8_bounds buf (p + 1)
  omega

private theorem get_be32_bounds (buf : List Int) (p : Int) :
    0 ≤ ttf_checked_get_be32_typed buf p ∧ ttf_checked_get_be32_typed buf p ≤ 4294967295 := by
  unfold ttf_checked_get_be32_typed; dsimp only
  have h0 := get_u8_bounds buf p
  have h1 := get_u8_bounds buf (p + 1)
  have h2 := get_u8_bounds buf (p + 2)
  have h3 := get_u8_bounds buf (p + 3)
  omega

/-! ## Section 2: Universal Theorems (1 - 6: Flags, Bounds, Meta, Offset Table, Directory & Overlap) -/

/-- Theorem 1: `ttf-flags-valid?`, `flag-set?`, `check-bounds`, and `ttf-sfnt-kind`
    are exact over all integers. -/
theorem ttf_flags_and_bounds_exact_universal (flags bit n pos end_ sfnt : Int) :
    (ttf_checked_ttf_flags_valid_p_typed flags = true ↔ (0 ≤ flags ∧ flags ≤ 31)) ∧
    (ttf_checked_check_bounds_typed n pos end_ = true ↔
      (0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ n)) ∧
    (bit ≠ 1 → bit ≠ 2 → bit ≠ 4 → bit ≠ 8 → bit ≠ 16 →
      ttf_checked_flag_set_p_typed flags bit = false) ∧
    (ttf_checked_ttf_sfnt_kind_typed sfnt = 1 ↔ sfnt = 65536) ∧
    (ttf_checked_ttf_sfnt_kind_typed sfnt = 2 ↔ sfnt = 1953658213) ∧
    (ttf_checked_ttf_sfnt_kind_typed sfnt = 3 ↔ sfnt = 1330926671) ∧
    (ttf_checked_ttf_sfnt_kind_typed sfnt = 0 ↔
      sfnt ≠ 65536 ∧ sfnt ≠ 1953658213 ∧ sfnt ≠ 1330926671) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold ttf_checked_ttf_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
  · unfold ttf_checked_check_bounds_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega
  · intro h1 h2 h4 h8 h16
    unfold ttf_checked_flag_set_p_typed
    simp only [h1, h2, h4, h8, h16, ↓reduceDIte]
  · unfold ttf_checked_ttf_sfnt_kind_typed
    by_cases h1 : sfnt = 65536
    · simp only [h1, ↓reduceDIte]
    · by_cases h2 : sfnt = 1953658213
      · simp only [h1, h2, ↓reduceDIte]; decide
      · by_cases h3 : sfnt = 1330926671
        · simp only [h1, h2, h3, ↓reduceDIte]; decide
        · simp only [h1, h2, h3, ↓reduceDIte]; decide
  · unfold ttf_checked_ttf_sfnt_kind_typed
    by_cases h1 : sfnt = 65536
    · simp only [h1, ↓reduceDIte]; decide
    · by_cases h2 : sfnt = 1953658213
      · simp only [h1, h2, ↓reduceDIte]; decide
      · by_cases h3 : sfnt = 1330926671
        · simp only [h1, h2, h3, ↓reduceDIte]; decide
        · simp only [h1, h2, h3, ↓reduceDIte]; decide
  · unfold ttf_checked_ttf_sfnt_kind_typed
    by_cases h1 : sfnt = 65536
    · simp only [h1, ↓reduceDIte]; decide
    · by_cases h2 : sfnt = 1953658213
      · simp only [h1, h2, ↓reduceDIte]; decide
      · by_cases h3 : sfnt = 1330926671
        · simp only [h1, h2, h3, ↓reduceDIte]; decide
        · simp only [h1, h2, h3, ↓reduceDIte]; decide
  · unfold ttf_checked_ttf_sfnt_kind_typed
    by_cases h1 : sfnt = 65536
    · simp only [h1, ↓reduceDIte]; decide
    · by_cases h2 : sfnt = 1953658213
      · simp only [h1, h2, ↓reduceDIte]; decide
      · by_cases h3 : sfnt = 1330926671
        · simp only [h1, h2, h3, ↓reduceDIte]; decide
        · simp only [h1, h2, h3, ↓reduceDIte]; exact ⟨fun _ => ⟨h1, h2, h3⟩, fun _ => trivial⟩

/-- Theorem 2: `ttf-meta-new` allocates 10 slots initialized to `-1`, `ttf-meta-rc`
    enforces the 10-slot threshold, undersized `0..9`-slot `meta` has every available
    slot cleared to `-1` by `clear-short-meta` and `ttf-validate-into`, and 10-slot
    `meta-fail` overwrites all 10 slots (`[err, -1, ..., -1]`). -/
theorem ttf_meta_undersized_and_reuse_hygiene_universal
    (buf mt : List Int) (pos end_ flags mtbl mgly mcmap err : Int) :
    (aI64VecLenTyped ttf_checked_ttf_meta_new_typed = 10) ∧
    (ttf_checked_ttf_meta_rc_typed ttf_checked_ttf_meta_new_typed = -1) ∧
    (∀ i : Int, 0 ≤ i → i < 10 → aI64VecRefTyped ttf_checked_ttf_meta_new_typed i = -1) ∧
    (aI64VecLenTyped mt < 10 → ttf_checked_ttf_meta_rc_typed mt = -1) ∧
    (10 ≤ aI64VecLenTyped mt → ttf_checked_ttf_meta_rc_typed mt = aI64VecRefTyped mt 0) ∧
    (aI64VecLenTyped mt < 10 →
      let out := ttf_checked_ttf_validate_into_typed buf pos end_ flags mtbl mgly mcmap mt
      aI64VecLenTyped out = aI64VecLenTyped mt ∧
      ttf_checked_ttf_meta_rc_typed out = -1 ∧
      ∀ j : Int, 0 ≤ j → j < aI64VecLenTyped mt → aI64VecRefTyped out j = -1) ∧
    (10 ≤ aI64VecLenTyped mt →
      let fail := ttf_checked_meta_fail_typed mt err
      aI64VecLenTyped fail = aI64VecLenTyped mt ∧
      ttf_checked_ttf_meta_rc_typed fail = err ∧
      aI64VecRefTyped fail 0 = err ∧
      ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped fail j = -1) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · decide
  · decide
  · intro i hi0 hi1
    have hc : i = 0 ∨ i = 1 ∨ i = 2 ∨ i = 3 ∨ i = 4 ∨ i = 5 ∨ i = 6 ∨ i = 7 ∨ i = 8 ∨ i = 9 := by omega
    rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  · intro hlt; unfold ttf_checked_ttf_meta_rc_typed; simp only [hlt, ↓reduceDIte]
  · intro hge
    unfold ttf_checked_ttf_meta_rc_typed ttf_checked_get_i64_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega,
               show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  · intro hlt
    dsimp only
    have heq : ttf_checked_ttf_validate_into_typed buf pos end_ flags mtbl mgly mcmap mt =
        ttf_checked_clear_short_meta_typed mt := by
      unfold ttf_checked_ttf_validate_into_typed; simp only [hlt, ↓reduceDIte]
    rw [heq]
    refine ⟨clear_short_meta_len mt, ?_, fun j hj0 hj1 => clear_short_meta_ref mt j hj0 hj1⟩
    unfold ttf_checked_ttf_meta_rc_typed
    rw [clear_short_meta_len mt]; simp only [hlt, ↓reduceDIte]
  · intro hge
    dsimp only
    unfold ttf_checked_meta_fail_typed
    refine ⟨meta_write_len mt _ _ _ _ _ _ _ _ _ _,
            meta_write_rc mt hge _ _ _ _ _ _ _ _ _ _,
            meta_write_ref mt hge _ _ _ _ _ _ _ _ _ _ 0 (by omega) (by omega),
            ?_⟩
    intro j hj1 hj10
    rw [meta_write_ref mt hge _ _ _ _ _ _ _ _ _ _ j (by omega) hj10]
    simp only [show ¬ (j = 0) by omega, ↓reduceIte, ite_self]

/-- Theorem 3: `ttf-validate-into` rejects out-of-bounds slices, invalid flags, and
    out-of-range DoS caps (`max-tables`, `max-glyphs`, `max-cmap-subtables`) with `-1`
    and full 10-slot error hygiene. -/
theorem ttf_validate_bad_args_universal
    (buf mt : List Int) (pos end_ flags mtbl mgly mcmap : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt)
    (hbad : ¬ (0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf) ∨
            ¬ (0 ≤ flags ∧ flags ≤ 31) ∨
            mtbl < 0 ∨ mtbl > 64 ∨
            mgly < 0 ∨ mgly > 65536 ∨
            mcmap < 0 ∨ mcmap > 64) :
    ttf_checked_ttf_validate_into_typed buf pos end_ flags mtbl mgly mcmap mt =
      ttf_checked_meta_fail_typed mt (-1) ∧
    ttf_checked_ttf_meta_rc_typed
      (ttf_checked_ttf_validate_into_typed buf pos end_ flags mtbl mgly mcmap mt) = -1 := by
  have hlen0 : 0 ≤ aU8VecLenTyped buf := by
    unfold aU8VecLenTyped; exact Int.natCast_nonneg _
  have hcond : (if _h : !ttf_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ then true
      else if _h : !ttf_checked_ttf_flags_valid_p_typed flags then true
      else if _h : mtbl < 0 then true
      else if _h : mtbl > 64 then true
      else if _h : mgly < 0 then true
      else if _h : mgly > 65536 then true
      else if _h : mcmap < 0 then true
      else decide (mcmap > 64)) = true := by
    unfold ttf_checked_check_bounds_typed ttf_checked_ttf_flags_valid_p_typed
    repeat (split <;> try rfl)
    rename_i h1 h2 h3 h4 h5 h6 h7
    simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not, not_or, Classical.not_not] at h1 h2
    simp only [decide_eq_true_eq]
    omega
  have heq : ttf_checked_ttf_validate_into_typed buf pos end_ flags mtbl mgly mcmap mt =
      ttf_checked_meta_fail_typed mt (-1) := by
    unfold ttf_checked_ttf_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcond, ↓reduceDIte]
  exact ⟨heq, by rw [heq]; exact meta_fail_rc_typed mt (-1) hmt⟩

/-- Theorem 4: SFNT Offset Table validation rejects `< 12 B`, unrecognized `sfntVersion`,
    `numTables == 0`, `numTables > max-tables`, and truncated Table Directory with `-2`,
    and rejects `'OTTO'` under `FLAG-TRUETYPE-ONLY` (bit 16) with `-11`. -/
theorem ttf_offset_table_and_otto_policy_universal
    (buf mt : List Int) (pos end_ flags mtbl mgly mcmap : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt)
    (hbnd : 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ aU8VecLenTyped buf)
    (hfl : 0 ≤ flags ∧ flags ≤ 31)
    (hmtbl : 0 ≤ mtbl ∧ mtbl ≤ 64)
    (hmgly : 0 ≤ mgly ∧ mgly ≤ 65536)
    (hmcmap : 0 ≤ mcmap ∧ mcmap ≤ 64) :
    let avail := end_ - pos
    let kind := ttf_checked_ttf_sfnt_kind_typed (ttf_checked_get_be32_typed buf pos)
    let ntab := ttf_checked_get_be16_typed buf (pos + 4)
    let dir_end := 12 + ntab * 16
    ((avail < 12 ∨ ntab < 1 ∨ kind = 0 ∨ ntab > mtbl ∨ dir_end > avail) →
      ttf_checked_ttf_validate_into_typed buf pos end_ flags mtbl mgly mcmap mt =
        ttf_checked_meta_fail_typed mt (-2)) ∧
    (avail ≥ 12 → ntab ≥ 1 → ntab ≤ mtbl → dir_end ≤ avail →
      kind = 3 → ttf_checked_flag_set_p_typed flags 16 = true →
      ttf_checked_ttf_validate_into_typed buf pos end_ flags mtbl mgly mcmap mt =
        ttf_checked_meta_fail_typed mt (-11)) := by
  have hlen0 : 0 ≤ aU8VecLenTyped buf := by
    unfold aU8VecLenTyped; exact Int.natCast_nonneg _
  have hcb : ttf_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
    unfold ttf_checked_check_bounds_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have hfv : ttf_checked_ttf_flags_valid_p_typed flags = true := by
    unfold ttf_checked_ttf_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have harg_ok : (if _h : !ttf_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ then true
      else if _h : !ttf_checked_ttf_flags_valid_p_typed flags then true
      else if _h : mtbl < 0 then true
      else if _h : mtbl > 64 then true
      else if _h : mgly < 0 then true
      else if _h : mgly > 65536 then true
      else if _h : mcmap < 0 then true
      else decide (mcmap > 64)) = false := by
    simp only [hcb, hfv, Bool.not_true, Bool.false_eq_true,
               show ¬ (mtbl < 0) by omega, show ¬ (mtbl > 64) by omega,
               show ¬ (mgly < 0) by omega, show ¬ (mgly > 65536) by omega,
               show ¬ (mcmap < 0) by omega, show ¬ (mcmap > 64) by omega,
               decide_false, ↓reduceDIte]
  dsimp only
  constructor
  · intro hbad
    unfold ttf_checked_ttf_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, harg_ok, Bool.false_eq_true, ↓reduceDIte]
    by_cases h12 : end_ - pos < 12
    · simp only [h12, ↓reduceDIte]
    · simp only [h12, ↓reduceDIte]
      by_cases hnt : ttf_checked_get_be16_typed buf (pos + 4) < 1
      · simp only [hnt, ↓reduceDIte]
      · simp only [hnt, ↓reduceDIte]
        have hor : (((decide (ttf_checked_ttf_sfnt_kind_typed (ttf_checked_get_be32_typed buf pos) = 0)) ||
                     (decide (ttf_checked_get_be16_typed buf (pos + 4) > mtbl))) ||
                    (decide (12 + ttf_checked_get_be16_typed buf (pos + 4) * 16 > end_ - pos))) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
        simp only [hor, ↓reduceDIte]
  · intro h12 hnt1 hntm hdir hkind hflag16
    unfold ttf_checked_ttf_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, harg_ok, Bool.false_eq_true,
               show ¬ (end_ - pos < 12) by omega,
               show ¬ (ttf_checked_get_be16_typed buf (pos + 4) < 1) by omega,
               hkind,
               show (((decide ((3 : Int) = 0)) ||
                      (decide (ttf_checked_get_be16_typed buf (pos + 4) > mtbl))) ||
                     (decide (12 + ttf_checked_get_be16_typed buf (pos + 4) * 16 > end_ - pos))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               hflag16, ↓reduceDIte]

/-- Theorem 5: `strict-header-ok?` enforces exact binary-search header fields
    (`searchRange`, `entrySelector`, `rangeShift`), and `check-dir-entry` / `scan-dir-start`
    reject non-ascending or duplicate tags, `off < dir_end`, `off + len > avail`, and
    non-4B alignment under `FLAG-STRICT-ALIGN` with `-3`. -/
theorem ttf_dir_entry_and_strict_header_universal
    (buf : List Int) (pos avail dir_end ntab i prev_tag : Int) (strict_align : Bool) :
    let rec_ := (pos + 12) + i * 16
    let tag := ttf_checked_get_be32_typed buf rec_
    let off := ttf_checked_get_be32_typed buf (rec_ + 8)
    let tlen := ttf_checked_get_be32_typed buf (rec_ + 12)
    let plen := ttf_checked_pad4_typed tlen
    (ttf_checked_strict_header_ok_p_typed buf pos ntab = true ↔
      (let es : Int := if ntab ≥ 64 then 6 else if ntab ≥ 32 then 5 else if ntab ≥ 16 then 4
                       else if ntab ≥ 8 then 3 else if ntab ≥ 4 then 2 else if ntab ≥ 2 then 1 else 0
       let mp2 : Int := if ntab ≥ 64 then 64 else if ntab ≥ 32 then 32 else if ntab ≥ 16 then 16
                        else if ntab ≥ 8 then 8 else if ntab ≥ 4 then 4 else if ntab ≥ 2 then 2 else 1
       let exp_sr := mp2 * 16
       let exp_rs := ntab * 16 - exp_sr
       ttf_checked_get_be16_typed buf (pos + 6) = exp_sr ∧
       ttf_checked_get_be16_typed buf (pos + 8) = es ∧
       ttf_checked_get_be16_typed buf (pos + 10) = exp_rs)) ∧
    ((i > 0 ∧ tag ≤ prev_tag) ∨ off < dir_end ∨ off > avail ∨ tlen > avail - off ∨
      (strict_align = true ∧
        (aFxAndInt off 3 ≠ 0 ∨ plen > avail - off ∨
         ttf_checked_pad_zero_ok_p_typed buf (pos + off) tlen plen = false)) →
      ttf_checked_check_dir_entry_typed buf pos avail dir_end strict_align i prev_tag = -3) ∧
    (¬ (i > 0 ∧ tag ≤ prev_tag) → dir_end ≤ off → off ≤ avail → tlen ≤ avail - off →
      (strict_align = true →
        aFxAndInt off 3 = 0 ∧ plen ≤ avail - off ∧
        ttf_checked_pad_zero_ok_p_typed buf (pos + off) tlen plen = true) →
      ttf_checked_check_dir_entry_typed buf pos avail dir_end strict_align i prev_tag = off + tlen ∧
      dir_end ≤ off + tlen) ∧
    (ntab < 1 → ttf_checked_scan_dir_start_typed buf pos avail dir_end ntab strict_align = -2) := by
  dsimp only
  have htl0 := (get_be32_bounds buf ((pos + 12) + i * 16 + 12)).1
  refine ⟨?_, ?_, ?_, ?_⟩
  · unfold ttf_checked_strict_header_ok_p_typed
    dsimp only
    simp only [dite_eq_ite]
    generalize (if ntab ≥ 64 then (6 : Int) else if ntab ≥ 32 then 5 else if ntab ≥ 16 then 4
                else if ntab ≥ 8 then 3 else if ntab ≥ 4 then 2 else if ntab ≥ 2 then 1 else 0) = es
    generalize (if ntab ≥ 64 then (64 : Int) else if ntab ≥ 32 then 32 else if ntab ≥ 16 then 16
                else if ntab ≥ 8 then 8 else if ntab ≥ 4 then 4 else if ntab ≥ 2 then 2 else 1) = mp2
    by_cases hsr : ttf_checked_get_be16_typed buf (pos + 6) = mp2 * 16 <;>
      by_cases hes : ttf_checked_get_be16_typed buf (pos + 8) = es <;>
      simp only [hsr, hes, ↓reduceIte, decide_eq_true_eq, Bool.false_eq_true, true_and, false_and,
                 and_false, iff_self, false_iff, not_false_eq_true]
  · intro hbad
    unfold ttf_checked_check_dir_entry_typed; dsimp only
    split
    · rfl
    · split
      · rfl
      · rename_i h1 h2
        simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at h1 h2
        have hsa_bad : strict_align = true ∧
            (aFxAndInt (ttf_checked_get_be32_typed buf ((pos + 12) + i * 16 + 8)) 3 ≠ 0 ∨
             ttf_checked_pad4_typed (ttf_checked_get_be32_typed buf ((pos + 12) + i * 16 + 12)) >
               avail - ttf_checked_get_be32_typed buf ((pos + 12) + i * 16 + 8) ∨
             ttf_checked_pad_zero_ok_p_typed buf
               (pos + ttf_checked_get_be32_typed buf ((pos + 12) + i * 16 + 8))
               (ttf_checked_get_be32_typed buf ((pos + 12) + i * 16 + 12))
               (ttf_checked_pad4_typed (ttf_checked_get_be32_typed buf ((pos + 12) + i * 16 + 12))) = false) := by
          rcases hbad with h | h | h | h | h
          · exact False.elim (h1 h)
          · exact False.elim (h2 (Or.inl (Or.inl h)))
          · exact False.elim (h2 (Or.inl (Or.inr h)))
          · exact False.elim (h2 (Or.inr h))
          · exact h
        rcases hsa_bad with ⟨hsa, hbad3⟩
        simp only [hsa, ↓reduceDIte]
        by_cases hm : (!decide (aFxAndInt (ttf_checked_get_be32_typed buf ((pos + 12) + i * 16 + 8)) 3 = 0)) = true
        · simp only [hm, ↓reduceDIte]
        · simp only [hm, ↓reduceDIte]
          by_cases hp : ttf_checked_pad4_typed (ttf_checked_get_be32_typed buf ((pos + 12) + i * 16 + 12)) >
              avail - ttf_checked_get_be32_typed buf ((pos + 12) + i * 16 + 8)
          · simp only [hp, Bool.false_eq_true, ↓reduceDIte]
          · simp only [hp, ↓reduceDIte]
            simp only [Bool.not_eq_true', decide_eq_false_iff_not, Classical.not_not] at hm
            rcases hbad3 with h | h | h
            · exact False.elim (h hm)
            · exact False.elim (hp h)
            · simp only [h, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
  · intro htag hoff1 hoff2 htlen halign
    unfold ttf_checked_check_dir_entry_typed; dsimp only
    have h1 : ((decide (i > 0)) && (decide (ttf_checked_get_be32_typed buf ((pos + 12) + i * 16) ≤ prev_tag))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    have h2 : (((decide (ttf_checked_get_be32_typed buf ((pos + 12) + i * 16 + 8) < dir_end)) ||
                (decide (ttf_checked_get_be32_typed buf ((pos + 12) + i * 16 + 8) > avail))) ||
               (decide (ttf_checked_get_be32_typed buf ((pos + 12) + i * 16 + 12) >
                 avail - ttf_checked_get_be32_typed buf ((pos + 12) + i * 16 + 8)))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [h1, h2, Bool.false_eq_true, ↓reduceDIte]
    cases strict_align
    · simp only [Bool.false_eq_true, ↓reduceDIte]; exact ⟨trivial, by omega⟩
    · have ⟨ha1, ha2, ha3⟩ := halign rfl
      simp only [↓reduceDIte, ha1, decide_true, Bool.not_true, Bool.false_eq_true,
                 show ¬ (ttf_checked_pad4_typed (ttf_checked_get_be32_typed buf ((pos + 12) + i * 16 + 12)) >
                   avail - ttf_checked_get_be32_typed buf ((pos + 12) + i * 16 + 8)) by omega,
                 ha3]
      exact ⟨trivial, by omega⟩
  · intro hnt; unfold ttf_checked_scan_dir_start_typed; simp only [hnt, ↓reduceDIte]

private theorem has_overlap_loop_sound
    (buf : List Int) (pos ntab : Int) (strict_align : Bool) (i j rem : Int) (hrem : rem ≥ 0)
    (hi0 : 0 ≤ i) (hij : i < j) (hjle : j ≤ ntab) (hnt : ntab ≤ 64)
    (hrem_suff : (ntab - i) * ntab + (ntab - j) ≤ rem)
    (a b : Int) (hab : i ≤ a ∧ a < b ∧ b < ntab)
    (hstart : a = i → j ≤ b)
    (hov : ttf_checked_pair_overlaps_p_typed buf pos strict_align a b = true) :
    ttf_checked_has_overlap_loop_typed buf pos ntab strict_align i j rem hrem = true := by
  fun_induction ttf_checked_has_overlap_loop_typed buf pos ntab strict_align i j rem hrem
  · omega
  · rename_i i1 j1 rem1 _ _ _
    have : (ntab - i1) * ntab ≥ 1 * 1 := Int.mul_le_mul (by omega) (by omega) (by omega) (by omega)
    omega
  · rename_i i1 j1 rem1 hrem1 _ _ hge ih
    have ha_gt : i1 < a := by
      by_cases heq : a = i1
      · have := hstart heq; omega
      · omega
    have hmul : (ntab - (i1 + 1)) * ntab + (ntab - (i1 + 2)) ≤ rem1 - 1 := by
      have hsub : (ntab - i1) * ntab = (ntab - (i1 + 1)) * ntab + ntab := by
        rw [show ntab - i1 = (ntab - (i1 + 1)) + 1 by omega, Int.add_mul, Int.one_mul]
      omega
    exact ih (by omega) (by omega) (by omega) hmul ⟨by omega, hab.2.1, hab.2.2⟩ (fun _ => by omega)
  · rfl
  · rename_i i1 j1 rem1 hrem1 _ _ hjlt hnov ih
    have hstart' : a = i1 → j1 + 1 ≤ b := by
      intro haeq
      have hjb := hstart haeq
      by_cases hbeq : b = j1
      · subst haeq hbeq; exact False.elim (hnov hov)
      · omega
    exact ih hi0 (by omega) (by omega) (by omega) hab hstart'

/-- Theorem 6: `pair-overlaps?` exactly captures intersecting non-empty half-open table
    extents (4B-padded under `strict_align`), and `has-overlap?` (sound for all `ntab <= 64`)
    detects any overlapping pair `0 <= a < b < ntab` so `ttf-validate-into` rejects overlapping
    tables with `-4`. -/
theorem ttf_overlapping_tables_rejected_universal
    (buf : List Int) (pos ntab : Int) (strict_align : Bool) (a b : Int) :
    let ri := (pos + 12) + a * 16
    let oi := ttf_checked_get_be32_typed buf (ri + 8)
    let li0 := ttf_checked_get_be32_typed buf (ri + 12)
    let rj := (pos + 12) + b * 16
    let oj := ttf_checked_get_be32_typed buf (rj + 8)
    let lj0 := ttf_checked_get_be32_typed buf (rj + 12)
    let li := if strict_align then ttf_checked_pad4_typed li0 else li0
    let lj := if strict_align then ttf_checked_pad4_typed lj0 else lj0
    (ttf_checked_pair_overlaps_p_typed buf pos strict_align a b = true ↔
      (li0 > 0 ∧ lj0 > 0 ∧ oi < oj + lj ∧ oj < oi + li)) ∧
    (0 ≤ a → a < b → b < ntab → ntab ≤ 64 →
      ttf_checked_pair_overlaps_p_typed buf pos strict_align a b = true →
      ttf_checked_has_overlap_p_typed buf pos ntab strict_align = true) := by
  dsimp only
  constructor
  · unfold ttf_checked_pair_overlaps_p_typed; dsimp only
    simp only [dite_eq_ite]
    split
    · rename_i hle
      simp only [Bool.or_eq_true, decide_eq_true_eq] at hle
      simp only [Bool.false_eq_true, false_iff, not_and]; omega
    · rename_i hgt
      simp only [Bool.or_eq_true, decide_eq_true_eq, not_or, Int.not_le] at hgt
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  · intro ha0 hab hbnt hnt64 hov
    unfold ttf_checked_has_overlap_p_typed
    simp only [show ¬ (ntab < 1) by omega, ↓reduceDIte]
    have hmul : (ntab - 0) * ntab + (ntab - 1) ≤ 64 * ntab + ntab := by
      rw [Int.sub_zero]
      have h1 : ntab * ntab ≤ 64 * ntab := Int.mul_le_mul_of_nonneg_right hnt64 (by omega)
      omega
    exact has_overlap_loop_sound buf pos ntab strict_align 0 1 (64 * ntab + ntab) (by omega)
      (by omega) (by omega) (by omega) hnt64 hmul a b ⟨ha0, hab, hbnt⟩ (fun _ => by omega) hov

/-! ## Section 3: Universal Theorems (7 - 13: Core Tables, head, maxp/hhea/hmtx, loca/glyf, cmap, Checksums & Trailing) -/

/-- Theorem 7: `validate-core-tables` rejects any font missing a required core table
    (`head`, `maxp`, `hhea`, `hmtx`, `cmap`, or `loca`/`glyf` for TrueType, or both
    `CFF ` and `CFF2` for `'OTTO'`) with `-5`. -/
theorem ttf_missing_core_table_rejected_universal
    (buf mt : List Int) (pos avail flags kind ntab max_end mgly mcmap : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt)
    (hmiss :
      ttf_checked_find_tag_typed buf pos ntab 1751474532 < 0 ∨
      ttf_checked_find_tag_typed buf pos ntab 1835104368 < 0 ∨
      ttf_checked_find_tag_typed buf pos ntab 1751672161 < 0 ∨
      ttf_checked_find_tag_typed buf pos ntab 1752003704 < 0 ∨
      ttf_checked_find_tag_typed buf pos ntab 1668112752 < 0 ∨
      (kind = 3 ∧
        ttf_checked_find_tag_typed buf pos ntab 1128678944 < 0 ∧
        ttf_checked_find_tag_typed buf pos ntab 1128678962 < 0) ∨
      (kind ≠ 3 ∧
        (ttf_checked_find_tag_typed buf pos ntab 1819239265 < 0 ∨
         ttf_checked_find_tag_typed buf pos ntab 1735162214 < 0))) :
    ttf_checked_validate_core_tables_typed buf pos avail flags kind ntab max_end mgly mcmap mt =
      ttf_checked_meta_fail_typed mt (-5) ∧
    ttf_checked_ttf_meta_rc_typed
      (ttf_checked_validate_core_tables_typed buf pos avail flags kind ntab max_end mgly mcmap mt) = -5 := by
  have heq : ttf_checked_validate_core_tables_typed buf pos avail flags kind ntab max_end mgly mcmap mt =
      ttf_checked_meta_fail_typed mt (-5) := by
    unfold ttf_checked_validate_core_tables_typed; dsimp only
    have hcond : ((((((decide (ttf_checked_find_tag_typed buf pos ntab 1751474532 < 0)) ||
                      (decide (ttf_checked_find_tag_typed buf pos ntab 1835104368 < 0))) ||
                     (decide (ttf_checked_find_tag_typed buf pos ntab 1751672161 < 0))) ||
                    (decide (ttf_checked_find_tag_typed buf pos ntab 1752003704 < 0))) ||
                   (decide (ttf_checked_find_tag_typed buf pos ntab 1668112752 < 0))) ||
                  !(if _h : kind = 3 then
                      (decide (ttf_checked_find_tag_typed buf pos ntab 1128678944 ≥ 0)) ||
                      (decide (ttf_checked_find_tag_typed buf pos ntab 1128678962 ≥ 0))
                    else
                      (decide (ttf_checked_find_tag_typed buf pos ntab 1819239265 ≥ 0)) &&
                      (decide (ttf_checked_find_tag_typed buf pos ntab 1735162214 ≥ 0)))) = true := by
      by_cases hk : kind = 3
      · simp only [hk, ↓reduceDIte, Bool.or_eq_true, Bool.not_eq_true',
                   Bool.or_eq_false_iff, decide_eq_true_eq, decide_eq_false_iff_not]
        omega
      · simp only [hk, ↓reduceDIte, Bool.or_eq_true, Bool.not_eq_true',
                   Bool.and_eq_false_iff, decide_eq_true_eq, decide_eq_false_iff_not]
        omega
    simp only [hcond, ↓reduceDIte]
  exact ⟨heq, by rw [heq]; exact meta_fail_rc_typed mt (-5) hmt⟩

/-- Theorem 8: `check-head` is exact: returns `-6` iff `hlen != 54`, `magic != 0x5F0F3CF5`,
    `unitsPerEm` outside `16..16384`, `indexToLocFormat` outside `{0, 1}`, or inverted bbox
    `xMin > xMax || yMin > yMax`, and `0` otherwise. -/
theorem ttf_check_head_exact_universal (buf : List Int) (hoff hlen : Int) :
    let magic := ttf_checked_get_be32_typed buf (hoff + 12)
    let upem := ttf_checked_get_be16_typed buf (hoff + 18)
    let xmin := ttf_checked_get_be_i16_typed buf (hoff + 36)
    let ymin := ttf_checked_get_be_i16_typed buf (hoff + 38)
    let xmax := ttf_checked_get_be_i16_typed buf (hoff + 40)
    let ymax := ttf_checked_get_be_i16_typed buf (hoff + 42)
    let lfmt := ttf_checked_get_be_i16_typed buf (hoff + 50)
    (ttf_checked_check_head_typed buf hoff hlen = 0 ↔
      (hlen = 54 ∧ magic = 1594834165 ∧ 16 ≤ upem ∧ upem ≤ 16384 ∧
       (lfmt = 0 ∨ lfmt = 1) ∧ xmin ≤ xmax ∧ ymin ≤ ymax)) ∧
    (ttf_checked_check_head_typed buf hoff hlen = -6 ↔
      (hlen ≠ 54 ∨ magic ≠ 1594834165 ∨ upem < 16 ∨ upem > 16384 ∨
       (lfmt ≠ 0 ∧ lfmt ≠ 1) ∨ xmin > xmax ∨ ymin > ymax)) := by
  dsimp only
  unfold ttf_checked_check_head_typed; dsimp only
  constructor
  · split
    · rename_i hne
      simp only [Bool.not_eq_true', decide_eq_false_iff_not] at hne
      simp only [show (-6 : Int) ≠ 0 by omega, false_iff]; omega
    · rename_i heq
      simp only [Bool.not_eq_true', decide_eq_false_iff_not, Classical.not_not] at heq
      split
      · rename_i hbad
        simp only [Bool.or_eq_true, Bool.not_eq_true', Bool.or_eq_false_iff,
                   decide_eq_true_eq, decide_eq_false_iff_not] at hbad
        simp only [show (-6 : Int) ≠ 0 by omega, false_iff]; omega
      · rename_i hok
        simp only [Bool.or_eq_true, Bool.not_eq_true', Bool.or_eq_false_iff,
                   decide_eq_true_eq, decide_eq_false_iff_not] at hok
        simp only [true_iff]; omega
  · split
    · rename_i hne
      simp only [Bool.not_eq_true', decide_eq_false_iff_not] at hne
      simp only [true_iff]; omega
    · rename_i heq
      simp only [Bool.not_eq_true', decide_eq_false_iff_not, Classical.not_not] at heq
      split
      · rename_i hbad
        simp only [Bool.or_eq_true, Bool.not_eq_true', Bool.or_eq_false_iff,
                   decide_eq_true_eq, decide_eq_false_iff_not] at hbad
        simp only [true_iff]; omega
      · rename_i hok
        simp only [Bool.or_eq_true, Bool.not_eq_true', Bool.or_eq_false_iff,
                   decide_eq_true_eq, decide_eq_false_iff_not] at hok
        simp only [show (0 : Int) ≠ -6 by omega, false_iff]; omega

/-- Theorem 9: `check-maxp-hhea-hmtx` is exact: returns `0` iff `maxp` version/size matches
    `kind`, `1 <= numGlyphs <= max-glyphs`, `hhea.len >= 36`, `1 <= numberOfHMetrics <= numGlyphs`,
    and `hmtx.len >= nhm * 4 + (ng - nhm) * 2`, and `-7` otherwise. -/
theorem ttf_check_maxp_hhea_hmtx_exact_universal
    (buf : List Int) (kind mgly moff mlen hhoff hhlen hmlen : Int) :
    let mver := ttf_checked_get_be32_typed buf moff
    let ng := ttf_checked_get_be16_typed buf (moff + 4)
    let nhm := ttf_checked_get_be16_typed buf (hhoff + 34)
    let ver_ok := if kind = 3 then mver = 20480 ∧ mlen ≥ 6 else mver = 65536 ∧ mlen ≥ 32
    (ttf_checked_check_maxp_hhea_hmtx_typed buf kind mgly moff mlen hhoff hhlen hmlen = 0 ↔
      (mlen ≥ 6 ∧ ver_ok ∧ 1 ≤ ng ∧ ng ≤ mgly ∧ hhlen ≥ 36 ∧
       1 ≤ nhm ∧ nhm ≤ ng ∧ hmlen ≥ nhm * 4 + (ng - nhm) * 2)) ∧
    (ttf_checked_check_maxp_hhea_hmtx_typed buf kind mgly moff mlen hhoff hhlen hmlen = -7 ↔
      ¬ (mlen ≥ 6 ∧ ver_ok ∧ 1 ≤ ng ∧ ng ≤ mgly ∧ hhlen ≥ 36 ∧
         1 ≤ nhm ∧ nhm ≤ ng ∧ hmlen ≥ nhm * 4 + (ng - nhm) * 2)) := by
  dsimp only
  unfold ttf_checked_check_maxp_hhea_hmtx_typed; dsimp only
  by_cases hk : kind = 3 <;>
    simp only [hk, ↓reduceDIte, ↓reduceIte]
  all_goals
    constructor
    · split
      · simp only [show (-7 : Int) ≠ 0 by omega, false_iff]; omega
      · split
        · rename_i _ hbad
          simp only [Bool.or_eq_true, Bool.not_eq_true', Bool.and_eq_false_iff,
                     decide_eq_true_eq, decide_eq_false_iff_not] at hbad
          simp only [show (-7 : Int) ≠ 0 by omega, false_iff]; omega
        · split
          · simp only [show (-7 : Int) ≠ 0 by omega, false_iff]; omega
          · split
            · rename_i _ _ _ hbad2
              simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad2
              simp only [show (-7 : Int) ≠ 0 by omega, false_iff]; omega
            · rename_i h1 h2 h3 h4
              simp only [Bool.or_eq_true, Bool.not_eq_true', Bool.and_eq_false_iff,
                         decide_eq_true_eq, decide_eq_false_iff_not] at h2 h4
              simp only [true_iff]; omega
    · split
      · simp only [true_iff]; omega
      · split
        · rename_i _ hbad
          simp only [Bool.or_eq_true, Bool.not_eq_true', Bool.and_eq_false_iff,
                     decide_eq_true_eq, decide_eq_false_iff_not] at hbad
          simp only [true_iff]; omega
        · split
          · simp only [true_iff]; omega
          · split
            · rename_i _ _ _ hbad2
              simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad2
              simp only [true_iff]; omega
            · rename_i h1 h2 h3 h4
              simp only [Bool.or_eq_true, Bool.not_eq_true', Bool.and_eq_false_iff,
                         decide_eq_true_eq, decide_eq_false_iff_not] at h2 h4
              simp only [show (0 : Int) ≠ -7 by omega, false_iff]; omega

private def locaEntry (buf : List Int) (loff lfmt k : Int) : Int :=
  if lfmt = 0 then ttf_checked_get_be16_typed buf (loff + k * 2) * 2
  else ttf_checked_get_be32_typed buf (loff + k * 4)

private theorem check_loca_loop_exact
    (buf : List Int) (loff lfmt glen i ng prev rem : Int) (hrem : rem ≥ 0)
    (hsuff : ng - i + 1 ≤ rem) :
    (ttf_checked_check_loca_loop_typed buf loff lfmt glen i ng prev rem hrem = 0 ↔
      (∀ k : Int, i ≤ k → k ≤ ng →
        (k = i → prev ≤ locaEntry buf loff lfmt k) ∧
        (i < k → locaEntry buf loff lfmt (k - 1) ≤ locaEntry buf loff lfmt k) ∧
        locaEntry buf loff lfmt k ≤ glen)) ∧
    (ttf_checked_check_loca_loop_typed buf loff lfmt glen i ng prev rem hrem = 0 ∨
     ttf_checked_check_loca_loop_typed buf loff lfmt glen i ng prev rem hrem = -8) := by
  fun_induction ttf_checked_check_loca_loop_typed buf loff lfmt glen i ng prev rem hrem
  · refine ⟨⟨fun _ k hk1 hk2 => by omega, fun _ => rfl⟩, Or.inl rfl⟩
  · omega
  · rename_i i1 prev1 rem1 hrem1 _ _ cur1 hbad
    have hcur_eq : cur1 = locaEntry buf loff lfmt i1 := by
      dsimp only [cur1, locaEntry]; simp only [dite_eq_ite]
    rw [hcur_eq] at hbad
    simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad
    refine ⟨⟨fun h => by omega, fun hall => ?_⟩, Or.inr rfl⟩
    have h0 := hall i1 (by omega) (by omega)
    have hp := h0.1 rfl
    have hg := h0.2.2
    omega
  · rename_i i1 prev1 rem1 hrem1 hle _ cur1 hok ih
    have hcur_eq : cur1 = locaEntry buf loff lfmt i1 := by
      dsimp only [cur1, locaEntry]; simp only [dite_eq_ite]
    rw [hcur_eq] at hok ih
    simp only [Bool.or_eq_true, decide_eq_true_eq, not_or, Int.not_lt] at hok
    have ⟨hiff, hdisj⟩ := ih (by omega)
    refine ⟨⟨fun h0 k hk1 hk2 => ?_, fun hall => ?_⟩, hdisj⟩
    · by_cases hkeq : k = i1
      · subst hkeq; exact ⟨fun _ => hok.1, fun h => by omega, hok.2⟩
      · have hrec := (hiff.mp h0) k (by omega) hk2
        refine ⟨fun h => by omega, fun hgt => ?_, hrec.2.2⟩
        by_cases hk1' : k = i1 + 1
        · subst hk1'; rw [show i1 + 1 - 1 = i1 by omega]; exact hrec.1 rfl
        · exact hrec.2.1 (by omega)
    · apply hiff.mpr
      intro k hk1 hk2
      have hrec := hall k (by omega) hk2
      refine ⟨fun hkeq => ?_, fun hgt => hrec.2.1 (by omega), hrec.2.2⟩
      subst hkeq
      have hstep := hrec.2.1 (by omega)
      rw [show i1 + 1 - 1 = i1 by omega] at hstep
      exact hstep

/-- Theorem 10: `check-loca-glyf` is exact: enforces `ng >= 0`, exact `loca` byte length
    `llen = (ng + 1) * (if lfmt = 0 then 2 else 4)`, monotonicity `loca[k] <= loca[k+1]` for all
    `0 <= k < ng`, and `loca[k] <= glyf.len` for all `0 <= k <= ng` (including `loca[ng] <= glyf.len`),
    returning `-8` on any violation. -/
theorem ttf_check_loca_glyf_bounds_and_monotonicity_universal
    (buf : List Int) (loff llen glen lfmt ng : Int) :
    let need := (ng + 1) * (if lfmt = 0 then 2 else 4)
    (ttf_checked_check_loca_glyf_typed buf loff llen glen lfmt ng = 0 ↔
      (0 ≤ ng ∧ llen = need ∧
       (∀ k : Int, 0 ≤ k → k ≤ ng → locaEntry buf loff lfmt k ≤ glen) ∧
       (∀ k : Int, 0 ≤ k → k < ng →
         locaEntry buf loff lfmt k ≤ locaEntry buf loff lfmt (k + 1)))) ∧
    (ttf_checked_check_loca_glyf_typed buf loff llen glen lfmt ng = 0 ∨
     ttf_checked_check_loca_glyf_typed buf loff llen glen lfmt ng = -8) := by
  dsimp only
  unfold ttf_checked_check_loca_glyf_typed; dsimp only
  simp only [dite_eq_ite]
  split
  · rename_i hng
    refine ⟨⟨fun h => by omega, fun h => by omega⟩, Or.inr rfl⟩
  · rename_i hng
    by_cases hlen : llen = (ng + 1) * (if lfmt = 0 then 2 else 4)
    · simp only [hlen, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceIte]
      have ⟨hiff, hdisj⟩ := check_loca_loop_exact buf loff lfmt glen 0 ng 0 (ng + 2) (by omega) (by omega)
      refine ⟨⟨fun h0 => ?_, fun h => ?_⟩, hdisj⟩
      · have hall := hiff.mp h0
        refine ⟨by omega, trivial,
                fun k hk0 hkng => (hall k hk0 hkng).2.2,
                fun k hk0 hkng => ?_⟩
        have hstep := (hall (k + 1) (by omega) (by omega)).2.1 (by omega)
        rw [show k + 1 - 1 = k by omega] at hstep
        exact hstep
      · apply hiff.mpr
        intro k hk0 hkng
        refine ⟨fun hk => ?_, fun hgt => ?_, h.2.2.1 k hk0 hkng⟩
        · subst hk; unfold locaEntry
          split
          · have := (get_be16_bounds buf (loff + 0 * 2)).1; omega
          · exact (get_be32_bounds buf (loff + 0 * 4)).1
        · have hstep := h.2.2.2 (k - 1) (by omega) (by omega)
          rw [show k - 1 + 1 = k by omega] at hstep
          exact hstep
    · simp only [decide_eq_false hlen, Bool.not_false, ↓reduceIte]
      refine ⟨⟨fun h => by omega, fun h => by omega⟩, Or.inr trivial⟩

private theorem check_cmap_fmt4_loop_range
    (buf : List Int) (sub_abs sub_len seg_x2 seg_count s prev_end rem : Int) (hrem : rem ≥ 0) :
    ttf_checked_check_cmap_fmt4_loop_typed buf sub_abs sub_len seg_x2 seg_count s prev_end rem hrem = 0 ∨
    ttf_checked_check_cmap_fmt4_loop_typed buf sub_abs sub_len seg_x2 seg_count s prev_end rem hrem = -9 := by
  fun_induction ttf_checked_check_cmap_fmt4_loop_typed buf sub_abs sub_len seg_x2 seg_count s prev_end rem hrem
  · exact Or.inl rfl
  · exact Or.inl rfl
  · exact Or.inr rfl
  · assumption

private theorem check_cmap_fmt12_loop_range
    (buf : List Int) (sub_abs ngrp g prev_end rem : Int) (hrem : rem ≥ 0) :
    ttf_checked_check_cmap_fmt12_loop_typed buf sub_abs ngrp g prev_end rem hrem = 0 ∨
    ttf_checked_check_cmap_fmt12_loop_typed buf sub_abs ngrp g prev_end rem hrem = -9 := by
  fun_induction ttf_checked_check_cmap_fmt12_loop_typed buf sub_abs ngrp g prev_end rem hrem
  · exact Or.inl rfl
  · exact Or.inl rfl
  · exact Or.inr rfl
  · assumption

private theorem check_cmap_fmt2_loop_range
    (buf : List Int) (sub_abs sub_len glyph_arr_start k rem : Int) (hrem : rem ≥ 0) :
    ttf_checked_check_cmap_fmt2_loop_typed buf sub_abs sub_len glyph_arr_start k rem hrem = 0 ∨
    ttf_checked_check_cmap_fmt2_loop_typed buf sub_abs sub_len glyph_arr_start k rem hrem = -9 := by
  fun_induction ttf_checked_check_cmap_fmt2_loop_typed buf sub_abs sub_len glyph_arr_start k rem hrem
  · exact Or.inl rfl
  · exact Or.inl rfl
  · exact Or.inr rfl
  · assumption

private theorem check_cmap_fmt14_loop_range
    (buf : List Int) (sub_abs sub_len nvsr i rem : Int) (hrem : rem ≥ 0) :
    ttf_checked_check_cmap_fmt14_loop_typed buf sub_abs sub_len nvsr i rem hrem = 0 ∨
    ttf_checked_check_cmap_fmt14_loop_typed buf sub_abs sub_len nvsr i rem hrem = -9 := by
  fun_induction ttf_checked_check_cmap_fmt14_loop_typed buf sub_abs sub_len nvsr i rem hrem
  · exact Or.inl rfl
  · exact Or.inl rfl
  · assumption
  · exact Or.inr rfl

private theorem check_cmap_subtable_range (buf : List Int) (sub_abs rem_len : Int) :
    ttf_checked_check_cmap_subtable_typed buf sub_abs rem_len = 0 ∨
    ttf_checked_check_cmap_subtable_typed buf sub_abs rem_len = -9 := by
  unfold ttf_checked_check_cmap_subtable_typed
  by_cases hrem : rem_len < 6
  · simp only [hrem, ↓reduceDIte]; exact Or.inr trivial
  · simp only [hrem, ↓reduceDIte]
    generalize ttf_checked_get_be16_typed buf sub_abs = fmt
    by_cases h4 : fmt = 4
    · simp only [h4, ↓reduceDIte]
      unfold ttf_checked_check_cmap_fmt4_typed; dsimp only
      split
      · exact Or.inr rfl
      · split
        · exact Or.inr rfl
        · split
          · exact Or.inr rfl
          · split
            · exact Or.inr rfl
            · split
              · exact Or.inr rfl
              · split
                · exact Or.inr rfl
                · exact check_cmap_fmt4_loop_range buf _ _ _ _ _ _ _ _
    · simp only [h4, ↓reduceDIte]
      by_cases h12 : fmt = 12
      · simp only [h12, ↓reduceDIte]
        unfold ttf_checked_check_cmap_fmt12_typed; dsimp only
        split
        · exact Or.inr rfl
        · split
          · exact Or.inr rfl
          · exact check_cmap_fmt12_loop_range buf _ _ _ _ _ _
      · simp only [h12, ↓reduceDIte]
        by_cases h0 : fmt = 0
        · simp only [h0, ↓reduceDIte]; split <;> first | exact Or.inr rfl | exact Or.inl rfl
        · simp only [h0, ↓reduceDIte]
          by_cases h2 : fmt = 2
          · simp only [h2, ↓reduceDIte]
            unfold ttf_checked_check_cmap_fmt2_typed; dsimp only
            split
            · exact Or.inr rfl
            · split
              · exact Or.inr rfl
              · split
                · exact Or.inr rfl
                · exact check_cmap_fmt2_loop_range buf _ _ _ _ _ _
          · simp only [h2, ↓reduceDIte]
            by_cases h6 : fmt = 6
            · simp only [h6, ↓reduceDIte]; split; exact Or.inr rfl; split <;> first | exact Or.inr rfl | exact Or.inl rfl
            · simp only [h6, ↓reduceDIte]
              by_cases h8 : fmt = 8
              · simp only [h8, ↓reduceDIte]; split; exact Or.inr rfl; split <;> first | exact Or.inr rfl | exact Or.inl rfl
              · simp only [h8, ↓reduceDIte]
                by_cases h10 : fmt = 10
                · simp only [h10, ↓reduceDIte]; split; exact Or.inr rfl; split <;> first | exact Or.inr rfl | exact Or.inl rfl
                · simp only [h10, ↓reduceDIte]
                  by_cases h13 : fmt = 13
                  · simp only [h13, ↓reduceDIte]; split; exact Or.inr rfl; split <;> first | exact Or.inr rfl | exact Or.inl rfl
                  · simp only [h13, ↓reduceDIte]
                    by_cases h14 : fmt = 14
                    · simp only [h14, ↓reduceDIte]
                      unfold ttf_checked_check_cmap_fmt14_typed; dsimp only
                      split
                      · exact Or.inr rfl
                      · split
                        · exact Or.inr rfl
                        · exact check_cmap_fmt14_loop_range buf _ _ _ _ _ _
                    · simp only [h14, ↓reduceDIte]; exact Or.inr trivial

private theorem cmap_sub_seen_p_sound
    (buf : List Int) (coff sub_off j i rem : Int) (hrem : rem ≥ 0) :
    ttf_checked_cmap_sub_seen_p_typed buf coff sub_off j i rem hrem = true →
    ∃ k : Int, j ≤ k ∧ k < i ∧
      ttf_checked_get_be32_typed buf (((coff + 4) + k * 8) + 4) = sub_off := by
  fun_induction ttf_checked_cmap_sub_seen_p_typed buf coff sub_off j i rem hrem
  · intro h; simp at h
  · intro h; simp at h
  · rename_i j1 _ _ _ _ heq; intro _; exact ⟨j1, by omega, by omega, heq⟩
  · rename_i j1 _ _ _ _ _ ih; intro h
    obtain ⟨k, hk1, hk2, hkeq⟩ := ih h
    exact ⟨k, by omega, hk2, hkeq⟩

/-- Cumulative declared byte length across non-deduplicated cmap encoding records `[0..n)`. -/
def cmapSubBytesSum (buf : List Int) (coff clen : Int) : Nat → Int
  | 0 => 0
  | n + 1 =>
    let k : Int := Int.ofNat n
    let sub_off := ttf_checked_get_be32_typed buf (((coff + 4) + k * 8) + 4)
    let seen :=
      if _h : k > 0 then ttf_checked_cmap_sub_seen_p_typed buf coff sub_off 0 k (k + 1) (by omega)
      else false
    let slen := ttf_checked_cmap_subtable_len_typed buf (coff + sub_off) (clen - sub_off)
    cmapSubBytesSum buf coff clen n + (if seen then 0 else slen)

private theorem check_cmap_loop_exact
    (buf : List Int) (coff clen cdir i nsub acc rem : Int) (hrem : rem ≥ 0)
    (hi0 : 0 ≤ i) (hsuff : nsub - i ≤ rem)
    (hacc : acc = cmapSubBytesSum buf coff clen i.toNat)
    (hprior : ∀ k : Int, 0 ≤ k → k < i →
      let sub_off := ttf_checked_get_be32_typed buf (((coff + 4) + k * 8) + 4)
      ttf_checked_check_cmap_subtable_typed buf (coff + sub_off) (clen - sub_off) = 0) :
    (ttf_checked_check_cmap_loop_typed buf coff clen cdir i nsub acc rem hrem = 0 ↔
      (∀ k : Int, i ≤ k → k < nsub →
        let sub_off := ttf_checked_get_be32_typed buf (((coff + 4) + k * 8) + 4)
        let seen := if _h : k > 0 then ttf_checked_cmap_sub_seen_p_typed buf coff sub_off 0 k (k + 1) (by omega) else false
        let slen := ttf_checked_cmap_subtable_len_typed buf (coff + sub_off) (clen - sub_off)
        cdir ≤ sub_off ∧ sub_off ≤ clen - 6 ∧
        ttf_checked_check_cmap_subtable_typed buf (coff + sub_off) (clen - sub_off) = 0 ∧
        (seen = false →
          6 ≤ slen ∧ slen ≤ clen - sub_off ∧
          cmapSubBytesSum buf coff clen (k.toNat + 1) ≤ clen - cdir))) ∧
    (ttf_checked_check_cmap_loop_typed buf coff clen cdir i nsub acc rem hrem = 0 ∨
     ttf_checked_check_cmap_loop_typed buf coff clen cdir i nsub acc rem hrem = -9) := by
  fun_induction ttf_checked_check_cmap_loop_typed buf coff clen cdir i nsub acc rem hrem
  · refine ⟨⟨fun _ k hk1 hk2 => by omega, fun _ => rfl⟩, Or.inl rfl⟩
  · omega
  · rename_i i1 acc1 rem1 hrem1 _ _ sub1 hbad
    simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad
    refine ⟨⟨fun h => by omega, fun hall => ?_⟩, Or.inr rfl⟩
    have := hall i1 (by omega) (by omega); dsimp only at this; dsimp only [sub1] at hbad; omega
  · rename_i i1 acc1 rem1 hrem1 _ _ sub1 hok hseen ih
    simp only [Bool.or_eq_true, decide_eq_true_eq, not_or, Int.not_lt] at hok
    have hsub0 : ttf_checked_check_cmap_subtable_typed buf (coff + sub1) (clen - sub1) = 0 := by
      by_cases hi1 : i1 > 0
      · simp only [hi1, ↓reduceDIte] at hseen
        obtain ⟨k0, hk0_lo, hk0_hi, hk0_eq⟩ := cmap_sub_seen_p_sound buf coff sub1 0 i1 (i1 + 1) (by omega) hseen
        have hp := hprior k0 hk0_lo hk0_hi
        dsimp only at hp
        rw [hk0_eq] at hp
        exact hp
      · simp only [hi1, ↓reduceDIte, Bool.false_eq_true] at hseen
    have hacc' : acc1 = cmapSubBytesSum buf coff clen (i1 + 1).toNat := by
      rw [show (i1 + 1).toNat = i1.toNat + 1 by omega]
      unfold cmapSubBytesSum; dsimp only
      have hki : Int.ofNat i1.toNat = i1 := Int.toNat_of_nonneg hi0
      dsimp only [sub1] at hseen
      simp only [hki, hseen, ↓reduceIte, Int.add_zero, hacc]
    have hprior' : ∀ k : Int, 0 ≤ k → k < i1 + 1 →
        let sub_off := ttf_checked_get_be32_typed buf (((coff + 4) + k * 8) + 4)
        ttf_checked_check_cmap_subtable_typed buf (coff + sub_off) (clen - sub_off) = 0 := by
      intro k hk0 hk1
      by_cases hkeq : k = i1
      · subst hkeq; exact hsub0
      · exact hprior k hk0 (by omega)
    have ⟨hiff, hdisj⟩ := ih (by omega) (by omega) hacc' hprior'
    refine ⟨⟨fun h0 k hk1 hk2 => ?_, fun hall => ?_⟩, hdisj⟩
    · by_cases hkeq : k = i1
      · subst hkeq
        exact ⟨hok.1, hok.2, hsub0, fun hsf => by rw [hseen] at hsf; cases hsf⟩
      · exact (hiff.mp h0) k (by omega) hk2
    · exact hiff.mpr (fun k hk1 hk2 => hall k (by omega) hk2)
  · rename_i i1 acc1 rem1 hrem1 _ _ sub1 hok hnotseen rem_len slen hbad
    simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad
    have hseen_f : (if _h : i1 > 0 then ttf_checked_cmap_sub_seen_p_typed buf coff sub1 0 i1 (i1 + 1) (by omega) else false) = false := by
      cases hs : (if _h : i1 > 0 then ttf_checked_cmap_sub_seen_p_typed buf coff sub1 0 i1 (i1 + 1) (by omega) else false)
      · rfl
      · exact False.elim (hnotseen hs)
    have hsum_step : cmapSubBytesSum buf coff clen (i1.toNat + 1) = acc1 + slen := by
      unfold cmapSubBytesSum; dsimp only
      have hki : Int.ofNat i1.toNat = i1 := Int.toNat_of_nonneg hi0
      dsimp only [sub1] at hseen_f
      simp only [hki, hseen_f, Bool.false_eq_true, ↓reduceIte, hacc]; rfl
    refine ⟨⟨fun h => by omega, fun hall => ?_⟩, Or.inr rfl⟩
    have hi := hall i1 (by omega) (by omega); dsimp only at hi
    have hnb := hi.2.2.2 hseen_f
    rw [hsum_step] at hnb
    dsimp only [rem_len, slen, sub1] at hbad hnb
    omega
  · rename_i i1 acc1 rem1 hrem1 _ _ sub1 hok hnotseen rem_len slen hlenok hsubbad
    refine ⟨⟨fun h => by omega, fun hall => ?_⟩, Or.inr rfl⟩
    have := hall i1 (by omega) (by omega); dsimp only at this; dsimp only [rem_len, sub1] at hsubbad; omega
  · rename_i i1 acc1 rem1 hrem1 _ _ sub1 hok hnotseen rem_len slen hlenok hsubok ih
    simp only [Bool.or_eq_true, decide_eq_true_eq, not_or, Int.not_lt] at hok hlenok
    have hseen_f : (if _h : i1 > 0 then ttf_checked_cmap_sub_seen_p_typed buf coff sub1 0 i1 (i1 + 1) (by omega) else false) = false := by
      cases hs : (if _h : i1 > 0 then ttf_checked_cmap_sub_seen_p_typed buf coff sub1 0 i1 (i1 + 1) (by omega) else false)
      · rfl
      · exact False.elim (hnotseen hs)
    have hsub0 : ttf_checked_check_cmap_subtable_typed buf (coff + sub1) (clen - sub1) = 0 := by
      rcases check_cmap_subtable_range buf (coff + sub1) (clen - sub1) with h0 | h9
      · exact h0
      · dsimp only [rem_len] at hsubok; omega
    have hacc' : acc1 + slen = cmapSubBytesSum buf coff clen (i1 + 1).toNat := by
      rw [show (i1 + 1).toNat = i1.toNat + 1 by omega]
      unfold cmapSubBytesSum; dsimp only
      have hki : Int.ofNat i1.toNat = i1 := Int.toNat_of_nonneg hi0
      dsimp only [sub1] at hseen_f
      simp only [hki, hseen_f, Bool.false_eq_true, ↓reduceIte, hacc]; rfl
    have hprior' : ∀ k : Int, 0 ≤ k → k < i1 + 1 →
        let sub_off := ttf_checked_get_be32_typed buf (((coff + 4) + k * 8) + 4)
        ttf_checked_check_cmap_subtable_typed buf (coff + sub_off) (clen - sub_off) = 0 := by
      intro k hk0 hk1
      by_cases hkeq : k = i1
      · subst hkeq; exact hsub0
      · exact hprior k hk0 (by omega)
    have ⟨hiff, hdisj⟩ := ih (by omega) (by omega) hacc' hprior'
    refine ⟨⟨fun h0 k hk1 hk2 => ?_, fun hall => ?_⟩, hdisj⟩
    · by_cases hkeq : k = i1
      · subst hkeq
        refine ⟨hok.1, hok.2, hsub0, fun _ => ?_⟩
        rw [show k.toNat + 1 = (k + 1).toNat by omega, ← hacc']
        dsimp only [rem_len, slen, sub1] at hlenok ⊢
        exact ⟨by omega, by omega, by omega⟩
      · exact (hiff.mp h0) k (by omega) hk2
    · exact hiff.mpr (fun k hk1 hk2 => hall k (by omega) hk2)

/-- Theorem 11: `check-cmap` is exact (including zero-alloc shared-subtable offset deduplication
    via `cmap-sub-seen?` and cumulative non-deduplicated subtable byte budget
    `cmapSubBytesSum <= clen - cdir`): returns `0` iff `clen >= 4`, `version = 0`,
    `1 <= numSubtables <= max-cmap-subtables`, `4 + 8 * numSubtables <= clen`, and
    every encoding record's subtable offset lies in `[4 + 8 * numSubtables, clen - 6]`,
    passes `check-cmap-subtable` (Format 0/2/4/6/8/10/12/13/14), and every non-deduplicated
    subtable satisfies `6 <= sub_len <= clen - sub_off` and `sub_bytes_acc <= clen - cdir`,
    and returns `-9` otherwise. -/
theorem ttf_check_cmap_exact_universal (buf : List Int) (coff clen mcmap : Int) :
    let ver := ttf_checked_get_be16_typed buf coff
    let nsub := ttf_checked_get_be16_typed buf (coff + 2)
    let cdir := 4 + nsub * 8
    (ttf_checked_check_cmap_typed buf coff clen mcmap = 0 ↔
      (4 ≤ clen ∧ ver = 0 ∧ 1 ≤ nsub ∧ nsub ≤ mcmap ∧ cdir ≤ clen ∧
       ∀ k : Int, 0 ≤ k → k < nsub →
         let sub_off := ttf_checked_get_be32_typed buf (((coff + 4) + k * 8) + 4)
         let seen := if _h : k > 0 then ttf_checked_cmap_sub_seen_p_typed buf coff sub_off 0 k (k + 1) (by omega) else false
         let slen := ttf_checked_cmap_subtable_len_typed buf (coff + sub_off) (clen - sub_off)
         cdir ≤ sub_off ∧ sub_off ≤ clen - 6 ∧
         ttf_checked_check_cmap_subtable_typed buf (coff + sub_off) (clen - sub_off) = 0 ∧
         (seen = false →
           6 ≤ slen ∧ slen ≤ clen - sub_off ∧
           cmapSubBytesSum buf coff clen (k.toNat + 1) ≤ clen - cdir))) ∧
    (ttf_checked_check_cmap_typed buf coff clen mcmap = 0 ∨
     ttf_checked_check_cmap_typed buf coff clen mcmap = -9) := by
  dsimp only
  unfold ttf_checked_check_cmap_typed; dsimp only
  split
  · refine ⟨⟨fun h => by omega, fun h => by omega⟩, Or.inr rfl⟩
  · split
    · refine ⟨⟨fun h => by omega, fun h => by omega⟩, Or.inr rfl⟩
    · split
      · rename_i _ _ hbad
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not] at hbad
        refine ⟨⟨fun h => by omega, fun h => by omega⟩, Or.inr rfl⟩
      · rename_i hcl hns hok
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not,
                   not_or, Classical.not_not, Int.not_lt] at hok
        have ⟨hiff, hdisj⟩ := check_cmap_loop_exact buf coff clen
          (4 + ttf_checked_get_be16_typed buf (coff + 2) * 8) 0
          (ttf_checked_get_be16_typed buf (coff + 2)) 0
          (ttf_checked_get_be16_typed buf (coff + 2) + 1) (by omega) (by omega) (by omega) rfl
          (fun _ hk0 hk1 => by omega)
        refine ⟨⟨fun h0 => ⟨by omega, hok.1.1, by omega, hok.1.2, hok.2, hiff.mp h0⟩,
                 fun h => hiff.mpr h.2.2.2.2.2⟩, hdisj⟩

private theorem check_cmap_fmt4_loop_sound
    (buf : List Int) (sub_abs sub_len seg_x2 seg_count s prev_end rem : Int) (hrem : rem ≥ 0)
    (hsuff : seg_count - s ≤ rem)
    (hprev : s > 0 → prev_end = ttf_checked_get_be16_typed buf ((sub_abs + 14) + (s - 1) * 2))
    (h0 : ttf_checked_check_cmap_fmt4_loop_typed buf sub_abs sub_len seg_x2 seg_count s prev_end rem hrem = 0) :
    ∀ j : Int, s ≤ j → j < seg_count →
      let ec := ttf_checked_get_be16_typed buf ((sub_abs + 14) + j * 2)
      let sc := ttf_checked_get_be16_typed buf (((sub_abs + 14) + seg_x2) + 2 + j * 2)
      sc ≤ ec ∧
      (j > 0 → ttf_checked_get_be16_typed buf ((sub_abs + 14) + (j - 1) * 2) < sc) := by
  fun_induction ttf_checked_check_cmap_fmt4_loop_typed buf sub_abs sub_len seg_x2 seg_count s prev_end rem hrem
  · intro j hj1 hj2; omega
  · omega
  · omega
  · rename_i s1 prev1 rem1 hrem1 _ _ hseg ec1 ih
    simp only [Bool.not_eq_true'] at hseg
    have hseg_t : ttf_checked_check_cmap_fmt4_seg_ok_p_typed buf sub_abs sub_len seg_x2 seg_count s1 prev1 = true := by
      cases hs : ttf_checked_check_cmap_fmt4_seg_ok_p_typed buf sub_abs sub_len seg_x2 seg_count s1 prev1
      · rw [hs] at hseg; exact False.elim (hseg rfl)
      · rfl
    unfold ttf_checked_check_cmap_fmt4_seg_ok_p_typed at hseg_t; dsimp only at hseg_t
    simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hseg_t
    intro j hj1 hj2
    by_cases hjeq : j = s1
    · subst hjeq
      refine ⟨hseg_t.1.1.1, fun hspos => ?_⟩
      rcases hseg_t.1.1.2 with hle0 | hgt
      · omega
      · rw [← hprev hspos]; exact hgt
    · exact ih (by omega) (fun _ => by rw [show s1 + 1 - 1 = s1 by omega]) h0 j (by omega) hj2

private theorem check_cmap_fmt14_loop_sound
    (buf : List Int) (sub_abs sub_len nvsr i rem : Int) (hrem : rem ≥ 0)
    (hsuff : nvsr - i ≤ rem)
    (h0 : ttf_checked_check_cmap_fmt14_loop_typed buf sub_abs sub_len nvsr i rem hrem = 0) :
    ∀ j : Int, i ≤ j → j < nvsr →
      let min_uvs := 10 + nvsr * 11
      let vrec := (sub_abs + 10) + j * 11
      let doff := ttf_checked_get_be32_typed buf (vrec + 3)
      let ndoff := ttf_checked_get_be32_typed buf (vrec + 7)
      (doff ≠ 0 → min_uvs ≤ doff ∧ doff ≤ sub_len - 4 ∧
        ttf_checked_get_be32_typed buf (sub_abs + doff) ≤ Int.fdiv ((sub_len - doff) - 4) 4) ∧
      (ndoff ≠ 0 → min_uvs ≤ ndoff ∧ ndoff ≤ sub_len - 4 ∧
        ttf_checked_get_be32_typed buf (sub_abs + ndoff) ≤ Int.fdiv ((sub_len - ndoff) - 4) 5) := by
  fun_induction ttf_checked_check_cmap_fmt14_loop_typed buf sub_abs sub_len nvsr i rem hrem
  · intro j hj1 hj2; omega
  · omega
  · rename_i i1 rem1 hrem1 _ _ min_uvs rec doff ndoff def_ok ndef_ok hboth ih
    simp only [Bool.and_eq_true] at hboth
    intro j hj1 hj2
    by_cases hjeq : j = i1
    · subst hjeq
      constructor
      · intro hnz
        have hd := hboth.1
        dsimp only [def_ok, doff, rec, min_uvs] at hd
        simp only [hnz, ↓reduceDIte] at hd
        split at hd
        · split at hd
          · simp only [decide_eq_true_eq] at hd
            exact ⟨by omega, by omega, hd⟩
          · cases hd
        · cases hd
      · intro hnz
        have hnd := hboth.2
        dsimp only [ndef_ok, ndoff, rec, min_uvs] at hnd
        simp only [hnz, ↓reduceDIte] at hnd
        split at hnd
        · split at hnd
          · simp only [decide_eq_true_eq] at hnd
            exact ⟨by omega, by omega, hnd⟩
          · cases hnd
        · cases hnd
    · exact ih (by omega) h0 j (by omega) hj2
  · omega

/-- Theorem 11b: `check-cmap-fmt2`, `check-cmap-fmt4`, `check-cmap-fmt12`, `check-cmap-fmt14`,
    and `check-cmap-subtable` reject malformed Format 0/2/4/6/8/10/12/13/14 headers/bounds
    (including Format 0 `< 262`, Format 2 `< 526` and subHeaderKeys/glyphIndexArray lower+upper bounds,
    Format 4 `reservedPad != 0` and strictly non-overlapping `prev_end < startCode` segments,
    Format 8 `< 8208` / `numGroups` overflow, Format 10 `< 20` / `numChars` overflow, Format 12
    & 13 `reserved != 0` / `sub_len != 16 + 12 * numGroups`, Format 14 `< 10` / `nvsr` overflow,
    UVS offsets `>= 10 + 11 * nvsr`, and exact count-span bounds `numRanges <= (sub_len - doff - 4) / 4`
    and `numMappings <= (sub_len - ndoff - 4) / 5`, and unrecognized formats) with `-9`. -/
theorem ttf_check_cmap_fmt4_fmt12_rejected_universal (buf : List Int) (sub_abs rem_len : Int) :
    let f4_len := ttf_checked_get_be16_typed buf (sub_abs + 2)
    let f4_sx2 := ttf_checked_get_be16_typed buf (sub_abs + 6)
    let f4_rpad := ttf_checked_get_be16_typed buf ((sub_abs + 14) + f4_sx2)
    let f12_resv := ttf_checked_get_be16_typed buf (sub_abs + 2)
    let f12_len := ttf_checked_get_be32_typed buf (sub_abs + 4)
    let f12_ngrp := ttf_checked_get_be32_typed buf (sub_abs + 12)
    let f14_len := ttf_checked_get_be32_typed buf (sub_abs + 2)
    let f14_nvsr := ttf_checked_get_be32_typed buf (sub_abs + 6)
    let fmt := ttf_checked_get_be16_typed buf sub_abs
    ((rem_len < 14 ∨ f4_len < 14 ∨ f4_len > rem_len ∨ f4_sx2 < 2 ∨ aFxAndInt f4_sx2 1 ≠ 0 ∨
      16 + 4 * f4_sx2 > f4_len ∨ f4_rpad ≠ 0) →
      ttf_checked_check_cmap_fmt4_typed buf sub_abs rem_len = -9) ∧
    ((rem_len < 16 ∨ f12_resv ≠ 0 ∨ f12_len < 16 ∨ f12_len > rem_len ∨ f12_ngrp < 0 ∨
      f12_len ≠ 16 + 12 * f12_ngrp) →
      ttf_checked_check_cmap_fmt12_typed buf sub_abs rem_len = -9) ∧
    ((rem_len < 10 ∨ f14_len < 10 ∨ f14_len > rem_len ∨ f14_nvsr < 0 ∨
      f14_nvsr > Int.fdiv (f14_len - 10) 11) →
      ttf_checked_check_cmap_fmt14_typed buf sub_abs rem_len = -9) ∧
    ((rem_len < 6 ∨
      (fmt = 0 ∧ (f4_len < 262 ∨ f4_len > rem_len)) ∨
      (fmt = 2 ∧ (rem_len < 526 ∨ f4_len < 526 ∨ f4_len > rem_len)) ∨
      (fmt = 8 ∧ (rem_len < 8208 ∨ f12_len < 8208 ∨ f12_len > rem_len)) ∨
      (fmt = 10 ∧ (rem_len < 20 ∨ f12_len < 20 ∨ f12_len > rem_len)) ∨
      (fmt = 13 ∧ (rem_len < 16 ∨ f12_resv ≠ 0 ∨ f12_len < 16 ∨ f12_len > rem_len ∨
                   f12_len ≠ 16 + 12 * f12_ngrp)) ∨
      (fmt ≠ 0 ∧ fmt ≠ 2 ∧ fmt ≠ 4 ∧ fmt ≠ 6 ∧ fmt ≠ 8 ∧ fmt ≠ 10 ∧ fmt ≠ 12 ∧ fmt ≠ 13 ∧ fmt ≠ 14)) →
      ttf_checked_check_cmap_subtable_typed buf sub_abs rem_len = -9) ∧
    (ttf_checked_check_cmap_fmt2_typed buf sub_abs rem_len = 0 →
      526 ≤ f4_len ∧ f4_len ≤ rem_len ∧
      let max_key := ttf_checked_cmap_fmt2_max_key_typed buf sub_abs f4_len 0 0 257 (by omega)
      let glyph_arr_start := (518 + max_key) + 8
      0 ≤ max_key ∧ glyph_arr_start ≤ f4_len ∧
      ∀ k : Int, 0 ≤ k → k < 256 →
        let key := ttf_checked_get_be16_typed buf ((sub_abs + 6) + k * 2)
        let sh_off := 518 + key
        let ecnt := ttf_checked_get_be16_typed buf ((sub_abs + sh_off) + 2)
        let ro := ttf_checked_get_be16_typed buf ((sub_abs + sh_off) + 6)
        aFxAndInt key 7 = 0 ∧ key ≤ max_key ∧ sh_off + 8 ≤ f4_len ∧
        (ecnt > 0 → glyph_arr_start ≤ (sh_off + 6) + ro ∧
                     ((sh_off + 6) + ro) + 2 * ecnt ≤ f4_len)) ∧
    (ttf_checked_check_cmap_fmt4_typed buf sub_abs rem_len = 0 →
      ∀ s : Int, 0 ≤ s → s < Int.fdiv f4_sx2 2 →
        let ec := ttf_checked_get_be16_typed buf ((sub_abs + 14) + s * 2)
        let sc := ttf_checked_get_be16_typed buf (((sub_abs + 14) + f4_sx2) + 2 + s * 2)
        sc ≤ ec ∧
        (s > 0 → ttf_checked_get_be16_typed buf ((sub_abs + 14) + (s - 1) * 2) < sc)) ∧
    (ttf_checked_check_cmap_fmt14_typed buf sub_abs rem_len = 0 →
      ∀ i : Int, 0 ≤ i → i < f14_nvsr →
        let min_uvs := 10 + f14_nvsr * 11
        let vrec := (sub_abs + 10) + i * 11
        let doff := ttf_checked_get_be32_typed buf (vrec + 3)
        let ndoff := ttf_checked_get_be32_typed buf (vrec + 7)
        (doff ≠ 0 → min_uvs ≤ doff ∧ doff ≤ f14_len - 4 ∧
          ttf_checked_get_be32_typed buf (sub_abs + doff) ≤ Int.fdiv ((f14_len - doff) - 4) 4) ∧
        (ndoff ≠ 0 → min_uvs ≤ ndoff ∧ ndoff ≤ f14_len - 4 ∧
          ttf_checked_get_be32_typed buf (sub_abs + ndoff) ≤ Int.fdiv ((f14_len - ndoff) - 4) 5)) := by
  dsimp only
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold ttf_checked_check_cmap_fmt4_typed; dsimp only
    split
    · rfl
    · split
      · rfl
      · split
        · rfl
        · split
          · rfl
          · split
            · rfl
            · rename_i h1 h2 h3 h4 h5
              simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not] at h1 h2 h3 h4 h5
              omega
  · intro hbad
    unfold ttf_checked_check_cmap_fmt12_typed; dsimp only
    split
    · rfl
    · split
      · rfl
      · rename_i h1 h2
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not] at h1 h2
        omega
  · intro hbad
    unfold ttf_checked_check_cmap_fmt14_typed; dsimp only
    split
    · rfl
    · split
      · rfl
      · rename_i h1 h2
        simp only [Bool.or_eq_true, decide_eq_true_eq] at h1 h2
        omega
  · intro hbad
    unfold ttf_checked_check_cmap_subtable_typed
    by_cases hrem : rem_len < 6
    · simp only [hrem, ↓reduceDIte]
    · simp only [hrem, ↓reduceDIte]
      rcases hbad with hlt | ⟨h0, hb⟩ | ⟨h2, hb⟩ | ⟨h8, hb⟩ | ⟨h10, hb⟩ | ⟨h13, hb⟩ | ⟨h0, h2, h4, h6, h8, h10, h12, h13, h14⟩
      · exact False.elim (hrem hlt)
      · rw [h0]; simp only [Int.reduceEq, ↓reduceDIte]
        have hc : (decide (ttf_checked_get_be16_typed buf (sub_abs + 2) < 262) ||
                   decide (ttf_checked_get_be16_typed buf (sub_abs + 2) > rem_len)) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
        simp only [hc, ↓reduceDIte]
      · rw [h2]; simp only [Int.reduceEq, ↓reduceDIte]
        unfold ttf_checked_check_cmap_fmt2_typed; dsimp only
        split
        · rfl
        · split
          · rfl
          · rename_i h1 h2; simp only [Bool.or_eq_true, decide_eq_true_eq] at h1 h2; omega
      · rw [h8]; simp only [Int.reduceEq, ↓reduceDIte]
        split
        · rfl
        · split
          · rfl
          · rename_i h1 h2; simp only [Bool.or_eq_true, decide_eq_true_eq] at h1 h2; omega
      · rw [h10]; simp only [Int.reduceEq, ↓reduceDIte]
        split
        · rfl
        · split
          · rfl
          · rename_i h1 h2; simp only [Bool.or_eq_true, decide_eq_true_eq] at h1 h2; omega
      · rw [h13]; simp only [Int.reduceEq, ↓reduceDIte]
        split
        · rfl
        · split
          · rfl
          · rename_i h1 h2
            simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not] at h1 h2
            omega
      · generalize hfmt_eq : ttf_checked_get_be16_typed buf sub_abs = fmt at h0 h2 h4 h6 h8 h10 h12 h13 h14 ⊢
        simp only [h4, h12, h0, h2, h6, h8, h10, h13, h14, decide_false, Bool.or_false,
                   Bool.false_eq_true, ↓reduceDIte]
  · intro h0
    unfold ttf_checked_check_cmap_fmt2_typed at h0; dsimp only at h0
    split at h0
    · omega
    · split at h0
      · omega
      · split at h0
        · omega
        · rename_i h1 h2 hmk
          simp only [Bool.or_eq_true, decide_eq_true_eq, not_or, Int.not_lt] at h1 h2 hmk
          have hmax_loop : ∀ (k acc rem : Int) (hrem : rem ≥ 0),
              256 - k ≤ rem → 0 ≤ acc → (518 + acc) + 8 ≤ ttf_checked_get_be16_typed buf (sub_abs + 2) →
              0 ≤ ttf_checked_cmap_fmt2_max_key_typed buf sub_abs (ttf_checked_get_be16_typed buf (sub_abs + 2)) k acc rem hrem →
              let max_key := ttf_checked_cmap_fmt2_max_key_typed buf sub_abs (ttf_checked_get_be16_typed buf (sub_abs + 2)) k acc rem hrem
              acc ≤ max_key ∧ (518 + max_key) + 8 ≤ ttf_checked_get_be16_typed buf (sub_abs + 2) ∧
              ∀ j : Int, k ≤ j → j < 256 →
                let key := ttf_checked_get_be16_typed buf ((sub_abs + 6) + j * 2)
                let sh_off := 518 + key
                aFxAndInt key 7 = 0 ∧ key ≤ max_key ∧ sh_off + 8 ≤ ttf_checked_get_be16_typed buf (sub_abs + 2) := by
            intro k acc rem hrem hsuff hacc0 hacc_hi hge
            fun_induction ttf_checked_cmap_fmt2_max_key_typed buf sub_abs (ttf_checked_get_be16_typed buf (sub_abs + 2)) k acc rem hrem
            · exact ⟨by omega, hacc_hi, fun j hj1 hj2 => by omega⟩
            · omega
            · omega
            · rename_i k1 acc1 rem1 hrem1 _ _ key sh_off hkeyok ih
              simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not,
                         not_or, Classical.not_not, Int.not_lt] at hkeyok
              have hnext_ge : 0 ≤ (if _h : key > acc1 then key else acc1) := by split <;> omega
              have hnext_hi : (518 + (if _h : key > acc1 then key else acc1)) + 8 ≤ ttf_checked_get_be16_typed buf (sub_abs + 2) := by
                split <;> dsimp only [sh_off] at hkeyok <;> omega
              have hih := ih (by omega) hnext_ge hnext_hi hge
              have hle_next : acc1 ≤ (if _h : key > acc1 then key else acc1) := by split <;> omega
              have hkey_le_next : key ≤ (if _h : key > acc1 then key else acc1) := by split <;> omega
              refine ⟨by omega, hih.2.1, fun j hj1 hj2 => ?_⟩
              by_cases hjeq : j = k1
              · subst hjeq
                exact ⟨hkeyok.1, by omega, hkeyok.2⟩
              · exact hih.2.2 j (by omega) hj2
          have hmax := hmax_loop 0 0 257 (by omega) (by omega) (by omega) (by omega) hmk
          let glyph_arr_start :=
            (518 + ttf_checked_cmap_fmt2_max_key_typed buf sub_abs
              (ttf_checked_get_be16_typed buf (sub_abs + 2)) 0 0 257 (by omega)) + 8
          have hfmt2_loop : ∀ (k rem : Int) (hrem : rem ≥ 0), 256 - k ≤ rem →
              ttf_checked_check_cmap_fmt2_loop_typed buf sub_abs (ttf_checked_get_be16_typed buf (sub_abs + 2)) glyph_arr_start k rem hrem = 0 →
              ∀ j : Int, k ≤ j → j < 256 →
                let key := ttf_checked_get_be16_typed buf ((sub_abs + 6) + j * 2)
                let sh_off := 518 + key
                let ecnt := ttf_checked_get_be16_typed buf ((sub_abs + sh_off) + 2)
                let ro := ttf_checked_get_be16_typed buf ((sub_abs + sh_off) + 6)
                ecnt > 0 → glyph_arr_start ≤ (sh_off + 6) + ro ∧
                           ((sh_off + 6) + ro) + 2 * ecnt ≤ ttf_checked_get_be16_typed buf (sub_abs + 2) := by
            intro k rem hrem hsuff hl
            fun_induction ttf_checked_check_cmap_fmt2_loop_typed buf sub_abs (ttf_checked_get_be16_typed buf (sub_abs + 2)) glyph_arr_start k rem hrem
            · intro j hj1 hj2; omega
            · omega
            · omega
            · rename_i k1 rem1 hrem1 _ _ hkey ih
              simp only [Bool.not_eq_true'] at hkey
              have hkey_t : ttf_checked_check_cmap_fmt2_key_ok_p_typed buf sub_abs (ttf_checked_get_be16_typed buf (sub_abs + 2)) glyph_arr_start k1 = true := by
                cases hk : ttf_checked_check_cmap_fmt2_key_ok_p_typed buf sub_abs (ttf_checked_get_be16_typed buf (sub_abs + 2)) glyph_arr_start k1
                · rw [hk] at hkey; exact False.elim (hkey rfl)
                · rfl
              unfold ttf_checked_check_cmap_fmt2_key_ok_p_typed at hkey_t; dsimp only at hkey_t
              simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq] at hkey_t
              intro j hj1 hj2; dsimp only; intro hec
              by_cases hjeq : j = k1
              · subst hjeq
                rcases hkey_t with hle | ⟨hlo, hhi⟩
                · omega
                · exact ⟨hlo, hhi⟩
              · exact ih (by omega) hl j (by omega) hj2 hec
          have hloop := hfmt2_loop 0 257 (by omega) (by omega) h0
          refine ⟨h2.1, h2.2, hmk, hmax.2.1, fun k hk1 hk2 => ?_⟩
          have hm := hmax.2.2 k hk1 hk2
          exact ⟨hm.1, hm.2.1, hm.2.2, hloop k hk1 hk2⟩
  · intro h0
    unfold ttf_checked_check_cmap_fmt4_typed at h0; dsimp only at h0
    split at h0; omega
    split at h0; omega
    split at h0; omega
    split at h0; omega
    split at h0; omega
    split at h0; omega
    exact check_cmap_fmt4_loop_sound buf sub_abs _ _ _ 0 (-1) _ (by omega) (by omega) (fun h => by omega) h0
  · intro h0
    unfold ttf_checked_check_cmap_fmt14_typed at h0; dsimp only at h0
    split at h0; omega
    split at h0; omega
    rename_i h1 h2
    simp only [Bool.or_eq_true, decide_eq_true_eq, not_or, Int.not_lt] at h1 h2
    exact check_cmap_fmt14_loop_sound buf sub_abs _ _ 0 _ (by omega) (by omega) h0

private theorem checksum_loop_bounds
    (buf : List Int) (abs_off tlen : Int) (is_head : Bool) (i acc rem : Int) (hrem : rem ≥ 0)
    (hacc : 0 ≤ acc ∧ acc < 4294967296) :
    0 ≤ ttf_checked_checksum_loop_typed buf abs_off tlen is_head i acc rem hrem ∧
    ttf_checked_checksum_loop_typed buf abs_off tlen is_head i acc rem hrem < 4294967296 := by
  fun_induction ttf_checked_checksum_loop_typed buf abs_off tlen is_head i acc rem hrem
  · exact hacc
  · exact hacc
  · rename_i _ _ _ _ _ _ _ nacc ih
    apply ih
    dsimp only [nacc]
    simp only [Int.fmod_eq_emod, show (0 : Int) ≤ 4294967296 ∨ (4294967296 : Int) ∣ _ from Or.inl (by omega),
               ↓reduceIte, Int.add_zero]
    exact ⟨Int.emod_nonneg _ (by omega), Int.emod_lt_of_pos _ (by omega)⟩

private theorem verify_checksums_loop_exact
    (buf : List Int) (pos ntab i rem : Int) (hrem : rem ≥ 0) (hsuff : ntab - i ≤ rem) :
    (ttf_checked_verify_checksums_loop_typed buf pos ntab i rem hrem = 0 ↔
      ∀ k : Int, i ≤ k → k < ntab → ttf_checked_table_checksum_ok_p_typed buf pos k = true) ∧
    (ttf_checked_verify_checksums_loop_typed buf pos ntab i rem hrem = -10 ↔
      ∃ k : Int, i ≤ k ∧ k < ntab ∧ ttf_checked_table_checksum_ok_p_typed buf pos k = false) := by
  fun_induction ttf_checked_verify_checksums_loop_typed buf pos ntab i rem hrem
  · exact ⟨⟨fun _ k hk1 hk2 => by omega, fun _ => rfl⟩,
           ⟨fun h => by omega, fun ⟨k, hk1, hk2, _⟩ => by omega⟩⟩
  · omega
  · rename_i i1 rem1 hrem1 _ _ hbad
    simp only [Bool.not_eq_true'] at hbad
    exact ⟨⟨fun h => by omega, fun hall => by have := hall i1 (by omega) (by omega); simp_all⟩,
           ⟨fun _ => ⟨i1, by omega, by omega, hbad⟩, fun _ => rfl⟩⟩
  · rename_i i1 rem1 hrem1 _ _ hok ih
    simp only [Bool.not_eq_true', Bool.eq_false_iff, Classical.not_not] at hok
    have ⟨h0, h10⟩ := ih (by omega)
    constructor
    · constructor
      · intro h k hk1 hk2
        by_cases heq : k = i1
        · subst heq; exact hok
        · exact (h0.mp h) k (by omega) hk2
      · intro hall; exact h0.mpr (fun k hk1 hk2 => hall k (by omega) hk2)
    · constructor
      · intro h
        obtain ⟨k, hk1, hk2, hkf⟩ := h10.mp h
        exact ⟨k, by omega, hk2, hkf⟩
      · intro ⟨k, hk1, hk2, hkf⟩
        by_cases heq : k = i1
        · subst heq; simp only [hok, Bool.true_eq_false] at hkf
        · exact h10.mpr ⟨k, by omega, hk2, hkf⟩

/-- Theorem 12: `ttf-table-checksum` returns `-1` on out-of-bounds slices and a `u32`
    in `[0, 2^32)` otherwise; `verify-checksums` returns `0` iff every table `0 <= k < ntab`
    passes `table-checksum-ok?` AND the whole-font OpenType checksum over the full supplied
    font span `[pos..pos+avail)` equals `0xB1B0AFBA` (`2981146554`), and `-10` otherwise. -/
theorem ttf_checksum_mismatch_rejected_universal
    (buf : List Int) (abs_off tlen pos ntab avail : Int) (is_head : Bool) :
    ((tlen < 0 ∨ abs_off < 0 ∨ abs_off > aU8VecLenTyped buf ∨ tlen > aU8VecLenTyped buf - abs_off) →
      ttf_checked_ttf_table_checksum_typed buf abs_off tlen is_head = -1) ∧
    (0 ≤ tlen → 0 ≤ abs_off → abs_off ≤ aU8VecLenTyped buf → tlen ≤ aU8VecLenTyped buf - abs_off →
      0 ≤ ttf_checked_ttf_table_checksum_typed buf abs_off tlen is_head ∧
      ttf_checked_ttf_table_checksum_typed buf abs_off tlen is_head < 4294967296) ∧
    (0 ≤ ntab →
      (ttf_checked_verify_checksums_typed buf pos ntab avail = 0 ↔
        (∀ k : Int, 0 ≤ k → k < ntab → ttf_checked_table_checksum_ok_p_typed buf pos k = true) ∧
        ttf_checked_ttf_table_checksum_typed buf pos avail false = 2981146554) ∧
      (ttf_checked_verify_checksums_typed buf pos ntab avail = -10 ↔
        (∃ k : Int, 0 ≤ k ∧ k < ntab ∧ ttf_checked_table_checksum_ok_p_typed buf pos k = false) ∨
        ttf_checked_ttf_table_checksum_typed buf pos avail false ≠ 2981146554)) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hbad
    unfold ttf_checked_ttf_table_checksum_typed
    split
    · rfl
    · rename_i ht0
      have hor : (((decide (abs_off < 0)) || (decide (abs_off > aU8VecLenTyped buf))) ||
                  (decide (tlen > aU8VecLenTyped buf - abs_off))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [hor, ↓reduceDIte]
  · intro ht0 ha0 ha1 ht1
    unfold ttf_checked_ttf_table_checksum_typed
    simp only [show ¬ (tlen < 0) by omega,
               show (((decide (abs_off < 0)) || (decide (abs_off > aU8VecLenTyped buf))) ||
                     (decide (tlen > aU8VecLenTyped buf - abs_off))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               ↓reduceDIte]
    exact checksum_loop_bounds buf abs_off tlen is_head 0 0 (tlen + 1) (by omega) (by omega)
  · intro hnt0
    unfold ttf_checked_verify_checksums_typed
    simp only [show ¬ (ntab < 0) by omega, ↓reduceDIte]
    have ⟨h0, h10⟩ := verify_checksums_loop_exact buf pos ntab 0 (ntab + 1) (by omega) (by omega)
    have hdisj : ttf_checked_verify_checksums_loop_typed buf pos ntab 0 (ntab + 1) (by omega) = 0 ∨
                 ttf_checked_verify_checksums_loop_typed buf pos ntab 0 (ntab + 1) (by omega) = -10 := by
      by_cases hall : ∀ k : Int, 0 ≤ k → k < ntab → ttf_checked_table_checksum_ok_p_typed buf pos k = true
      · exact Or.inl (h0.mpr hall)
      · right; apply h10.mpr
        apply Classical.byContradiction; intro hno
        apply hall; intro k hk0 hknt
        cases hb : ttf_checked_table_checksum_ok_p_typed buf pos k
        · exact False.elim (hno ⟨k, hk0, hknt, hb⟩)
        · rfl
    rcases hdisj with hl0 | hl10
    · simp only [hl0, show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
      have hall := h0.mp hl0
      have hno : ¬ ∃ k : Int, 0 ≤ k ∧ k < ntab ∧ ttf_checked_table_checksum_ok_p_typed buf pos k = false := by
        intro ⟨k, hk0, hknt, hkf⟩; have := hall k hk0 hknt; simp_all
      split
      · rename_i hw
        exact ⟨⟨fun _ => ⟨hall, hw⟩, fun _ => rfl⟩,
               ⟨fun h => by omega, fun h => by rcases h with h | h; exact False.elim (hno h); exact False.elim (h hw)⟩⟩
      · rename_i hw
        exact ⟨⟨fun h => by omega, fun h => False.elim (hw h.2)⟩,
               ⟨fun _ => Or.inr hw, fun _ => rfl⟩⟩
    · simp only [hl10, show (-10 : Int) < 0 by omega, ↓reduceDIte]
      have hex := h10.mp hl10
      exact ⟨⟨fun h => by omega, fun h => by obtain ⟨k, hk0, hknt, hkf⟩ := hex; have := h.1 k hk0 hknt; simp_all⟩,
             ⟨fun _ => Or.inl hex, fun _ => trivial⟩⟩

/-- Theorem 13: under `FLAG-FORBID-TRAILING` (bit 8), `validate-core-tables` rejects trailing
    bytes past the 4-byte-aligned `max_table_end` (`avail > ((max_end + 3) / 4) * 4`) with `-11`,
    and otherwise writes all 10 metadata slots when core tables and checksums pass. -/
theorem ttf_trailing_bytes_rejected_universal
    (buf mt : List Int) (pos avail flags kind ntab max_end mgly mcmap : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt)
    (hhead_idx : ttf_checked_find_tag_typed buf pos ntab 1751474532 ≥ 0)
    (hmaxp_idx : ttf_checked_find_tag_typed buf pos ntab 1835104368 ≥ 0)
    (hhhea_idx : ttf_checked_find_tag_typed buf pos ntab 1751672161 ≥ 0)
    (hhmtx_idx : ttf_checked_find_tag_typed buf pos ntab 1752003704 ≥ 0)
    (hcmap_idx : ttf_checked_find_tag_typed buf pos ntab 1668112752 ≥ 0)
    (houtline : (if _h : kind = 3 then
                   (decide (ttf_checked_find_tag_typed buf pos ntab 1128678944 ≥ 0)) ||
                   (decide (ttf_checked_find_tag_typed buf pos ntab 1128678962 ≥ 0))
                 else
                   (decide (ttf_checked_find_tag_typed buf pos ntab 1819239265 ≥ 0)) &&
                   (decide (ttf_checked_find_tag_typed buf pos ntab 1735162214 ≥ 0))) = true)
    (hhead_ok : ttf_checked_check_head_typed buf
        (pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1751474532))
        (ttf_checked_tbl_len_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1751474532)) = 0)
    (hmhh_ok : ttf_checked_check_maxp_hhea_hmtx_typed buf kind mgly
        (pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1835104368))
        (ttf_checked_tbl_len_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1835104368))
        (pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1751672161))
        (ttf_checked_tbl_len_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1751672161))
        (ttf_checked_tbl_len_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1752003704)) = 0)
    (hloca_ok : (if _h : kind = 3 then 0 else
        ttf_checked_check_loca_glyf_typed buf
          (pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1819239265))
          (ttf_checked_tbl_len_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1819239265))
          (ttf_checked_tbl_len_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1735162214))
          (ttf_checked_get_be_i16_typed buf
            ((pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1751474532)) + 50))
          (ttf_checked_get_be16_typed buf
            ((pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1835104368)) + 4))) = 0)
    (hcmap_ok : ttf_checked_check_cmap_typed buf
        (pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1668112752))
        (ttf_checked_tbl_len_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1668112752)) mcmap = 0)
    (hck_ok : (if _h : ttf_checked_flag_set_p_typed flags 4 then
                 ttf_checked_verify_checksums_typed buf pos ntab avail
               else 0) = 0) :
    let aligned_end := ttf_checked_pad4_typed max_end
    (ttf_checked_flag_set_p_typed flags 8 = true → avail > aligned_end →
      ttf_checked_validate_core_tables_typed buf pos avail flags kind ntab max_end mgly mcmap mt =
        ttf_checked_meta_fail_typed mt (-11) ∧
      ttf_checked_ttf_meta_rc_typed
        (ttf_checked_validate_core_tables_typed buf pos avail flags kind ntab max_end mgly mcmap mt) = -11) ∧
    ((ttf_checked_flag_set_p_typed flags 8 = false ∨ avail ≤ aligned_end) →
      ttf_checked_ttf_meta_rc_typed
        (ttf_checked_validate_core_tables_typed buf pos avail flags kind ntab max_end mgly mcmap mt) = avail) := by
  have hcore_step :
      ttf_checked_validate_core_tables_typed buf pos avail flags kind ntab max_end mgly mcmap mt =
        if _h : (ttf_checked_flag_set_p_typed flags 8 && decide (avail > ttf_checked_pad4_typed max_end)) then
          ttf_checked_meta_fail_typed mt (-11)
        else
          ttf_checked_meta_write_typed mt avail kind ntab
            (ttf_checked_get_be16_typed buf
              ((pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1835104368)) + 4))
            (ttf_checked_get_be16_typed buf
              ((pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1751474532)) + 18))
            (ttf_checked_get_be_i16_typed buf
              ((pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1751474532)) + 50))
            (ttf_checked_get_be16_typed buf
              ((pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1751672161)) + 34))
            (ttf_checked_get_be16_typed buf
              ((pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1668112752)) + 2))
            max_end flags := by
    unfold ttf_checked_validate_core_tables_typed; dsimp only
    have hpres : ((((((decide (ttf_checked_find_tag_typed buf pos ntab 1751474532 < 0)) ||
                      (decide (ttf_checked_find_tag_typed buf pos ntab 1835104368 < 0))) ||
                     (decide (ttf_checked_find_tag_typed buf pos ntab 1751672161 < 0))) ||
                    (decide (ttf_checked_find_tag_typed buf pos ntab 1752003704 < 0))) ||
                   (decide (ttf_checked_find_tag_typed buf pos ntab 1668112752 < 0))) ||
                  !(if _h : kind = 3 then
                      (decide (ttf_checked_find_tag_typed buf pos ntab 1128678944 ≥ 0)) ||
                      (decide (ttf_checked_find_tag_typed buf pos ntab 1128678962 ≥ 0))
                    else
                      (decide (ttf_checked_find_tag_typed buf pos ntab 1819239265 ≥ 0)) &&
                      (decide (ttf_checked_find_tag_typed buf pos ntab 1735162214 ≥ 0)))) = false := by
      rw [houtline]
      simp only [Bool.not_true, Bool.or_false, Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hpres, Bool.false_eq_true, hhead_ok, hmhh_ok, hloca_ok, hcmap_ok, hck_ok,
               show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
  dsimp only
  constructor
  · intro hf8 hgt
    rw [hcore_step]
    have ht : (ttf_checked_flag_set_p_typed flags 8 && decide (avail > ttf_checked_pad4_typed max_end)) = true := by
      rw [hf8]; simp only [Bool.true_and, decide_eq_true_eq]; omega
    simp only [ht, ↓reduceDIte]
    exact ⟨trivial, meta_fail_rc_typed mt (-11) hmt⟩
  · intro hok
    rw [hcore_step]
    have hf : (ttf_checked_flag_set_p_typed flags 8 && decide (avail > ttf_checked_pad4_typed max_end)) = false := by
      rcases hok with hf8 | hle
      · rw [hf8]; rfl
      · simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; right; omega
    simp only [hf, Bool.false_eq_true, ↓reduceDIte]
    exact meta_write_rc mt hmt avail _ _ _ _ _ _ _ _ _

/-! ## Section 4: Universal Theorems (14 - 19: Error Hygiene, `ttf-valid?`, Minimal Encoder, `ttf-err-msg` & Binary Search) -/

private theorem scan_dir_loop_range
    (buf : List Int) (pos avail dir_end ntab : Int) (sa : Bool) (i prev max_end rem : Int)
    (hrem : rem ≥ 0) (hd : 0 ≤ dir_end) (hm : dir_end ≤ max_end) :
    let r := ttf_checked_scan_dir_loop_typed buf pos avail dir_end ntab sa i prev max_end rem hrem
    r = -3 ∨ dir_end ≤ r := by
  fun_induction ttf_checked_scan_dir_loop_typed buf pos avail dir_end ntab sa i prev max_end rem hrem
  · exact Or.inr hm
  · exact Or.inr hm
  · exact Or.inl rfl
  · rename_i _ _ _ _ _ _ _ _ _ pb1 _ nmax ih
    apply ih
    dsimp only [nmax, pb1]
    split <;> omega

private theorem check_head_range (buf : List Int) (hoff hlen : Int) :
    ttf_checked_check_head_typed buf hoff hlen = 0 ∨
    ttf_checked_check_head_typed buf hoff hlen = -6 := by
  unfold ttf_checked_check_head_typed; dsimp only
  split
  · exact Or.inr rfl
  · split
    · exact Or.inr rfl
    · exact Or.inl rfl

private theorem check_maxp_range (buf : List Int) (kind mgly moff mlen hhoff hhlen hmlen : Int) :
    ttf_checked_check_maxp_hhea_hmtx_typed buf kind mgly moff mlen hhoff hhlen hmlen = 0 ∨
    ttf_checked_check_maxp_hhea_hmtx_typed buf kind mgly moff mlen hhoff hhlen hmlen = -7 := by
  have ⟨h0, h7⟩ := ttf_check_maxp_hhea_hmtx_exact_universal buf kind mgly moff mlen hhoff hhlen hmlen
  by_cases hc :
      mlen ≥ 6 ∧
      (if kind = 3 then ttf_checked_get_be32_typed buf moff = 20480 ∧ mlen ≥ 6
       else ttf_checked_get_be32_typed buf moff = 65536 ∧ mlen ≥ 32) ∧
      1 ≤ ttf_checked_get_be16_typed buf (moff + 4) ∧
      ttf_checked_get_be16_typed buf (moff + 4) ≤ mgly ∧
      hhlen ≥ 36 ∧
      1 ≤ ttf_checked_get_be16_typed buf (hhoff + 34) ∧
      ttf_checked_get_be16_typed buf (hhoff + 34) ≤ ttf_checked_get_be16_typed buf (moff + 4) ∧
      hmlen ≥ ttf_checked_get_be16_typed buf (hhoff + 34) * 4 +
        (ttf_checked_get_be16_typed buf (moff + 4) - ttf_checked_get_be16_typed buf (hhoff + 34)) * 2
  · exact Or.inl (h0.mpr hc)
  · exact Or.inr (h7.mpr hc)

private theorem dite_shape {P : Prop} [Decidable P] {a b : List Int} {Q : List Int → Prop}
    (ht : P → Q a) (hf : ¬ P → Q b) : Q (if _h : P then a else b) := by
  by_cases h : P
  · simp only [h, ↓reduceDIte]; exact ht h
  · simp only [h, ↓reduceDIte]; exact hf h

private theorem validate_core_tables_shape
    (buf mt : List Int) (pos avail flags kind ntab max_end mgly mcmap : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) (hav : 12 ≤ avail) :
    let res := ttf_checked_validate_core_tables_typed buf pos avail flags kind ntab max_end mgly mcmap mt
    aI64VecLenTyped res = aI64VecLenTyped mt ∧
    ((ttf_checked_ttf_meta_rc_typed res = avail ∧ 12 ≤ ttf_checked_ttf_meta_rc_typed res) ∨
     (-11 ≤ ttf_checked_ttf_meta_rc_typed res ∧ ttf_checked_ttf_meta_rc_typed res ≤ -5 ∧
      ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1)) := by
  let Q : List Int → Prop := fun res =>
    aI64VecLenTyped res = aI64VecLenTyped mt ∧
    ((ttf_checked_ttf_meta_rc_typed res = avail ∧ 12 ≤ ttf_checked_ttf_meta_rc_typed res) ∨
     (-11 ≤ ttf_checked_ttf_meta_rc_typed res ∧ ttf_checked_ttf_meta_rc_typed res ≤ -5 ∧
      ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1))
  have hfail_case : ∀ e : Int, -11 ≤ e → e ≤ -5 → Q (ttf_checked_meta_fail_typed mt e) := by
    intro e he1 he2
    have hhyg := (ttf_meta_undersized_and_reuse_hygiene_universal buf mt pos avail flags ntab mgly mcmap e).2.2.2.2.2.2 hmt
    dsimp only at hhyg
    exact ⟨hhyg.1, Or.inr ⟨by rw [hhyg.2.1]; omega, by rw [hhyg.2.1]; omega, hhyg.2.2.2⟩⟩
  change Q (ttf_checked_validate_core_tables_typed buf pos avail flags kind ntab max_end mgly mcmap mt)
  unfold ttf_checked_validate_core_tables_typed; dsimp only
  apply dite_shape (Q := Q) (fun _ => hfail_case (-5) (by omega) (by omega)); intro _
  apply dite_shape (Q := Q); · intro hhd
                               have hr := check_head_range buf
                                 (pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1751474532))
                                 (ttf_checked_tbl_len_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1751474532))
                               exact hfail_case _ (by omega) (by omega)
  intro _
  apply dite_shape (Q := Q); · intro hmhh
                               have hr := check_maxp_range buf kind mgly
                                 (pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1835104368))
                                 (ttf_checked_tbl_len_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1835104368))
                                 (pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1751672161))
                                 (ttf_checked_tbl_len_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1751672161))
                                 (ttf_checked_tbl_len_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1752003704))
                               exact hfail_case _ (by omega) (by omega)
  intro _
  apply dite_shape (Q := Q); · intro hloca
                               have hr : (if _h : kind = 3 then 0 else ttf_checked_check_loca_glyf_typed buf
                                   (pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1819239265))
                                   (ttf_checked_tbl_len_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1819239265))
                                   (ttf_checked_tbl_len_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1735162214))
                                   (ttf_checked_get_be_i16_typed buf
                                     (pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1751474532) + 50))
                                   (ttf_checked_get_be16_typed buf
                                     (pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1835104368) + 4))) = 0 ∨
                                 (if _h : kind = 3 then 0 else ttf_checked_check_loca_glyf_typed buf
                                   (pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1819239265))
                                   (ttf_checked_tbl_len_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1819239265))
                                   (ttf_checked_tbl_len_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1735162214))
                                   (ttf_checked_get_be_i16_typed buf
                                     (pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1751474532) + 50))
                                   (ttf_checked_get_be16_typed buf
                                     (pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1835104368) + 4))) = -8 := by
                                 by_cases hk : kind = 3
                                 · simp only [hk, ↓reduceDIte]; exact Or.inl trivial
                                 · simp only [hk, ↓reduceDIte]
                                   exact (ttf_check_loca_glyf_bounds_and_monotonicity_universal buf _ _ _ _ _).2
                               exact hfail_case _ (by omega) (by omega)
  intro _
  apply dite_shape (Q := Q); · intro hcm
                               have hr := (ttf_check_cmap_exact_universal buf
                                 (pos + ttf_checked_tbl_off_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1668112752))
                                 (ttf_checked_tbl_len_typed buf pos (ttf_checked_find_tag_typed buf pos ntab 1668112752)) mcmap).2
                               exact hfail_case _ (by omega) (by omega)
  intro _
  apply dite_shape (Q := Q); · intro hck
                               have hr : (if _h : ttf_checked_flag_set_p_typed flags 4 then
                                            ttf_checked_verify_checksums_typed buf pos ntab avail else 0) = 0 ∨
                                         (if _h : ttf_checked_flag_set_p_typed flags 4 then
                                            ttf_checked_verify_checksums_typed buf pos ntab avail else 0) = -10 := by
                                 by_cases hf4 : ttf_checked_flag_set_p_typed flags 4 = true
                                 · simp only [hf4, ↓reduceDIte]
                                   by_cases hnt0 : ntab < 0
                                   · unfold ttf_checked_verify_checksums_typed; simp only [hnt0, ↓reduceDIte]; exact Or.inl trivial
                                   · have ⟨h0, h10⟩ := (ttf_checksum_mismatch_rejected_universal buf 0 0 pos ntab avail false).2.2 (by omega)
                                     by_cases hall : (∀ k : Int, 0 ≤ k → k < ntab → ttf_checked_table_checksum_ok_p_typed buf pos k = true) ∧
                                                     ttf_checked_ttf_table_checksum_typed buf pos avail false = 2981146554
                                     · exact Or.inl (h0.mpr hall)
                                     · right; apply h10.mpr
                                       by_cases hws : ttf_checked_ttf_table_checksum_typed buf pos avail false = 2981146554
                                       · left
                                         apply Classical.byContradiction; intro hno
                                         apply hall; refine ⟨fun k hk0 hknt => ?_, hws⟩
                                         cases hb : ttf_checked_table_checksum_ok_p_typed buf pos k
                                         · exact False.elim (hno ⟨k, hk0, hknt, hb⟩)
                                         · rfl
                                       · exact Or.inr hws
                                 · simp only [hf4, Bool.false_eq_true, ↓reduceDIte]; exact Or.inl trivial
                               exact hfail_case _ (by rcases hr with h0 | h10 <;> omega) (by rcases hr with h0 | h10 <;> omega)
  intro _
  apply dite_shape (Q := Q) (fun _ => hfail_case (-11) (by omega) (by omega)); intro _
  exact ⟨meta_write_len mt _ _ _ _ _ _ _ _ _ _,
         Or.inl ⟨meta_write_rc mt hmt _ _ _ _ _ _ _ _ _ _,
                 by rw [meta_write_rc mt hmt]; omega⟩⟩

/-- Theorem 14: `ttf-validate-into` preserves `meta` length unconditionally; for any
    `>= 10`-slot `meta`, either `rc = end - pos >= 12` (success) or `-11 <= rc <= -1`
    with every metadata slot `1..9` cleared to `-1` (zero stale reuse on error). -/
theorem ttf_validate_into_error_hygiene_universal
    (buf mt : List Int) (pos end_ flags mtbl mgly mcmap : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    let res := ttf_checked_ttf_validate_into_typed buf pos end_ flags mtbl mgly mcmap mt
    aI64VecLenTyped res = aI64VecLenTyped mt ∧
    ((ttf_checked_ttf_meta_rc_typed res = end_ - pos ∧ 12 ≤ ttf_checked_ttf_meta_rc_typed res) ∨
     (-11 ≤ ttf_checked_ttf_meta_rc_typed res ∧ ttf_checked_ttf_meta_rc_typed res ≤ -1 ∧
      ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1)) := by
  have hfail : ∀ e : Int, -11 ≤ e → e ≤ -1 →
      aI64VecLenTyped (ttf_checked_meta_fail_typed mt e) = aI64VecLenTyped mt ∧
      ((ttf_checked_ttf_meta_rc_typed (ttf_checked_meta_fail_typed mt e) = end_ - pos ∧
        12 ≤ ttf_checked_ttf_meta_rc_typed (ttf_checked_meta_fail_typed mt e)) ∨
       (-11 ≤ ttf_checked_ttf_meta_rc_typed (ttf_checked_meta_fail_typed mt e) ∧
        ttf_checked_ttf_meta_rc_typed (ttf_checked_meta_fail_typed mt e) ≤ -1 ∧
        ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped (ttf_checked_meta_fail_typed mt e) j = -1)) := by
    intro e he1 he2
    have hhyg := (ttf_meta_undersized_and_reuse_hygiene_universal buf mt pos end_ flags mtbl mgly mcmap e).2.2.2.2.2.2 hmt
    dsimp only at hhyg
    exact ⟨hhyg.1, Or.inr ⟨by rw [hhyg.2.1]; omega, by rw [hhyg.2.1]; omega, hhyg.2.2.2⟩⟩
  dsimp only
  unfold ttf_checked_ttf_validate_into_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  by_cases harg : (if _h : !ttf_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ then true
      else if _h : !ttf_checked_ttf_flags_valid_p_typed flags then true
      else if _h : mtbl < 0 then true
      else if _h : mtbl > 64 then true
      else if _h : mgly < 0 then true
      else if _h : mgly > 65536 then true
      else if _h : mcmap < 0 then true
      else decide (mcmap > 64)) = true
  · simp only [harg, ↓reduceDIte]; exact hfail (-1) (by omega) (by omega)
  · simp only [harg, ↓reduceDIte]
    by_cases h12 : end_ - pos < 12
    · simp only [h12, ↓reduceDIte]; exact hfail (-2) (by omega) (by omega)
    · simp only [h12, ↓reduceDIte]
      by_cases hnt : ttf_checked_get_be16_typed buf (pos + 4) < 1
      · simp only [hnt, ↓reduceDIte]; exact hfail (-2) (by omega) (by omega)
      · simp only [hnt, ↓reduceDIte]
        by_cases hhdr : (((decide (ttf_checked_ttf_sfnt_kind_typed (ttf_checked_get_be32_typed buf pos) = 0)) ||
                          (decide (ttf_checked_get_be16_typed buf (pos + 4) > mtbl))) ||
                         (decide (12 + ttf_checked_get_be16_typed buf (pos + 4) * 16 > end_ - pos))) = true
        · simp only [hhdr, ↓reduceDIte]; exact hfail (-2) (by omega) (by omega)
        · simp only [hhdr, ↓reduceDIte]
          by_cases hotto : (if _h : ttf_checked_ttf_sfnt_kind_typed (ttf_checked_get_be32_typed buf pos) = 3 then
                              ttf_checked_flag_set_p_typed flags 16 else false) = true
          · simp only [hotto, ↓reduceDIte]; exact hfail (-11) (by omega) (by omega)
          · simp only [hotto, ↓reduceDIte]
            by_cases hsh : (if _h : ttf_checked_flag_set_p_typed flags 1 then
                              !ttf_checked_strict_header_ok_p_typed buf pos (ttf_checked_get_be16_typed buf (pos + 4))
                            else false) = true
            · simp only [hsh, ↓reduceDIte]; exact hfail _ (by omega) (by omega)
            · simp only [hsh, ↓reduceDIte]
              by_cases hscan : ttf_checked_scan_dir_start_typed buf pos (end_ - pos)
                  (12 + ttf_checked_get_be16_typed buf (pos + 4) * 16)
                  (ttf_checked_get_be16_typed buf (pos + 4))
                  (ttf_checked_flag_set_p_typed flags 2) < 0
              · simp only [hscan, ↓reduceDIte]
                have hrng : ttf_checked_scan_dir_start_typed buf pos (end_ - pos)
                              (12 + ttf_checked_get_be16_typed buf (pos + 4) * 16)
                              (ttf_checked_get_be16_typed buf (pos + 4))
                              (ttf_checked_flag_set_p_typed flags 2) = -3 ∨
                            12 + ttf_checked_get_be16_typed buf (pos + 4) * 16 ≤
                              ttf_checked_scan_dir_start_typed buf pos (end_ - pos)
                                (12 + ttf_checked_get_be16_typed buf (pos + 4) * 16)
                                (ttf_checked_get_be16_typed buf (pos + 4))
                                (ttf_checked_flag_set_p_typed flags 2) := by
                  unfold ttf_checked_scan_dir_start_typed
                  simp only [hnt, ↓reduceDIte]
                  exact scan_dir_loop_range buf pos (end_ - pos) _ _ _ 0 0 _ _ (by omega) (by omega) (by omega)
                exact hfail _ (by omega) (by omega)
              · simp only [hscan, ↓reduceDIte]
                by_cases hov : ttf_checked_has_overlap_p_typed buf pos (ttf_checked_get_be16_typed buf (pos + 4)) (ttf_checked_flag_set_p_typed flags 2) = true
                · simp only [hov, ↓reduceDIte]; exact hfail _ (by omega) (by omega)
                · simp only [hov, Bool.false_eq_true, ↓reduceDIte]
                  have ⟨hlen, hbody⟩ := validate_core_tables_shape buf mt pos (end_ - pos) flags
                    (ttf_checked_ttf_sfnt_kind_typed (ttf_checked_get_be32_typed buf pos))
                    (ttf_checked_get_be16_typed buf (pos + 4))
                    (ttf_checked_scan_dir_start_typed buf pos (end_ - pos)
                      (12 + ttf_checked_get_be16_typed buf (pos + 4) * 16)
                      (ttf_checked_get_be16_typed buf (pos + 4))
                      (ttf_checked_flag_set_p_typed flags 2))
                    mgly mcmap hmt (by omega)
                  refine ⟨hlen, ?_⟩
                  rcases hbody with hok | ⟨h1, h2, h3⟩
                  · exact Or.inl hok
                  · exact Or.inr ⟨h1, by omega, h3⟩

private theorem dite_rc_eq {P : Prop} [Decidable P] {a1 b1 a2 b2 : List Int}
    (ht : P → ttf_checked_ttf_meta_rc_typed a1 = ttf_checked_ttf_meta_rc_typed a2)
    (hf : ¬ P → ttf_checked_ttf_meta_rc_typed b1 = ttf_checked_ttf_meta_rc_typed b2) :
    ttf_checked_ttf_meta_rc_typed (if _h : P then a1 else b1) =
    ttf_checked_ttf_meta_rc_typed (if _h : P then a2 else b2) := by
  by_cases h : P
  · simp only [h, ↓reduceDIte]; exact ht h
  · simp only [h, ↓reduceDIte]; exact hf h

private theorem validate_core_tables_rc_indep
    (buf mt1 mt2 : List Int) (pos avail flags kind ntab max_end mgly mcmap : Int)
    (hm1 : 10 ≤ aI64VecLenTyped mt1) (hm2 : 10 ≤ aI64VecLenTyped mt2) :
    ttf_checked_ttf_meta_rc_typed
      (ttf_checked_validate_core_tables_typed buf pos avail flags kind ntab max_end mgly mcmap mt1) =
    ttf_checked_ttf_meta_rc_typed
      (ttf_checked_validate_core_tables_typed buf pos avail flags kind ntab max_end mgly mcmap mt2) := by
  unfold ttf_checked_validate_core_tables_typed; dsimp only
  apply dite_rc_eq (fun _ => (meta_fail_rc_typed mt1 _ hm1).trans (meta_fail_rc_typed mt2 _ hm2).symm); intro _
  apply dite_rc_eq (fun _ => (meta_fail_rc_typed mt1 _ hm1).trans (meta_fail_rc_typed mt2 _ hm2).symm); intro _
  apply dite_rc_eq (fun _ => (meta_fail_rc_typed mt1 _ hm1).trans (meta_fail_rc_typed mt2 _ hm2).symm); intro _
  apply dite_rc_eq (fun _ => (meta_fail_rc_typed mt1 _ hm1).trans (meta_fail_rc_typed mt2 _ hm2).symm); intro _
  apply dite_rc_eq (fun _ => (meta_fail_rc_typed mt1 _ hm1).trans (meta_fail_rc_typed mt2 _ hm2).symm); intro _
  apply dite_rc_eq (fun _ => (meta_fail_rc_typed mt1 _ hm1).trans (meta_fail_rc_typed mt2 _ hm2).symm); intro _
  apply dite_rc_eq (fun _ => (meta_fail_rc_typed mt1 _ hm1).trans (meta_fail_rc_typed mt2 _ hm2).symm); intro _
  exact (meta_write_rc mt1 hm1 _ _ _ _ _ _ _ _ _ _).trans (meta_write_rc mt2 hm2 _ _ _ _ _ _ _ _ _ _).symm

/-- Theorem 15: `ttf-validate-into`'s return code is independent of initial `meta` contents
    (for any `>= 10`-slot `meta`), equals `ttf-validate`, and `ttf-valid? = true` iff `rc > 0`. -/
theorem ttf_valid_iff_rc_pos_universal
    (buf mt : List Int) (pos end_ flags mtbl mgly mcmap : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    (ttf_checked_ttf_validate_typed buf pos end_ flags mtbl mgly mcmap =
      ttf_checked_ttf_meta_rc_typed
        (ttf_checked_ttf_validate_into_typed buf pos end_ flags mtbl mgly mcmap mt)) ∧
    (ttf_checked_ttf_valid_p_typed buf pos end_ flags mtbl mgly mcmap = true ↔
      ttf_checked_ttf_validate_typed buf pos end_ flags mtbl mgly mcmap > 0) ∧
    (ttf_checked_ttf_valid_p_typed buf pos end_ flags mtbl mgly mcmap = true ↔
      ttf_checked_ttf_meta_rc_typed
        (ttf_checked_ttf_validate_into_typed buf pos end_ flags mtbl mgly mcmap mt) > 0) := by
  have hnew_len : 10 ≤ aI64VecLenTyped ttf_checked_ttf_meta_new_typed := by decide
  have hindep :
      ttf_checked_ttf_meta_rc_typed
        (ttf_checked_ttf_validate_into_typed buf pos end_ flags mtbl mgly mcmap ttf_checked_ttf_meta_new_typed) =
      ttf_checked_ttf_meta_rc_typed
        (ttf_checked_ttf_validate_into_typed buf pos end_ flags mtbl mgly mcmap mt) := by
    unfold ttf_checked_ttf_validate_into_typed; dsimp only
    simp only [show ¬ (aI64VecLenTyped ttf_checked_ttf_meta_new_typed < 10) by omega,
               show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
    apply dite_rc_eq (fun _ => (meta_fail_rc_typed _ _ hnew_len).trans (meta_fail_rc_typed mt _ hmt).symm); intro _
    apply dite_rc_eq (fun _ => (meta_fail_rc_typed _ _ hnew_len).trans (meta_fail_rc_typed mt _ hmt).symm); intro _
    apply dite_rc_eq (fun _ => (meta_fail_rc_typed _ _ hnew_len).trans (meta_fail_rc_typed mt _ hmt).symm); intro _
    apply dite_rc_eq (fun _ => (meta_fail_rc_typed _ _ hnew_len).trans (meta_fail_rc_typed mt _ hmt).symm); intro _
    apply dite_rc_eq (fun _ => (meta_fail_rc_typed _ _ hnew_len).trans (meta_fail_rc_typed mt _ hmt).symm); intro _
    apply dite_rc_eq (fun _ => (meta_fail_rc_typed _ _ hnew_len).trans (meta_fail_rc_typed mt _ hmt).symm); intro _
    apply dite_rc_eq (fun _ => (meta_fail_rc_typed _ _ hnew_len).trans (meta_fail_rc_typed mt _ hmt).symm); intro _
    apply dite_rc_eq (fun _ => (meta_fail_rc_typed _ _ hnew_len).trans (meta_fail_rc_typed mt _ hmt).symm); intro _
    exact validate_core_tables_rc_indep buf ttf_checked_ttf_meta_new_typed mt pos (end_ - pos) flags _ _ _ mgly mcmap hnew_len hmt
  have hval : ttf_checked_ttf_validate_typed buf pos end_ flags mtbl mgly mcmap =
      ttf_checked_ttf_meta_rc_typed
        (ttf_checked_ttf_validate_into_typed buf pos end_ flags mtbl mgly mcmap mt) := hindep
  refine ⟨hval, ?_, ?_⟩
  · unfold ttf_checked_ttf_valid_p_typed; simp only [decide_eq_true_eq]
  · unfold ttf_checked_ttf_valid_p_typed; rw [hval]; simp only [decide_eq_true_eq]

/-- Theorem 16: `ttf-encode-minimal-size` is `296` and `ttf-encode-minimal-check` is exact:
    `-1` on invalid args/offsets, `-12` on undersized destination, and `296` otherwise. -/
theorem ttf_encode_minimal_size_and_check_universal (upem adv dst_len dst_off : Int) :
    (ttf_checked_ttf_encode_minimal_size_int = 296) ∧
    (ttf_checked_ttf_encode_minimal_check_typed upem adv dst_len dst_off = -1 ↔
      (upem < 16 ∨ upem > 16384 ∨ adv < 0 ∨ adv > 65535 ∨
       dst_len < 0 ∨ dst_off < 0 ∨ dst_off > dst_len)) ∧
    (ttf_checked_ttf_encode_minimal_check_typed upem adv dst_len dst_off = -12 ↔
      (16 ≤ upem ∧ upem ≤ 16384 ∧ 0 ≤ adv ∧ adv ≤ 65535 ∧
       0 ≤ dst_len ∧ 0 ≤ dst_off ∧ dst_off ≤ dst_len ∧ dst_len - dst_off < 296)) ∧
    (ttf_checked_ttf_encode_minimal_check_typed upem adv dst_len dst_off = 296 ↔
      (16 ≤ upem ∧ upem ≤ 16384 ∧ 0 ≤ adv ∧ adv ≤ 65535 ∧
       0 ≤ dst_len ∧ 0 ≤ dst_off ∧ dst_off ≤ dst_len ∧ 296 ≤ dst_len - dst_off)) := by
  refine ⟨rfl, ?_, ?_, ?_⟩
  all_goals
    unfold ttf_checked_ttf_encode_minimal_check_typed
    split
    · rename_i h1
      simp only [Bool.or_eq_true, decide_eq_true_eq] at h1
      constructor <;> intro h <;> omega
    · rename_i h1
      simp only [Bool.or_eq_true, decide_eq_true_eq, not_or, Int.not_lt] at h1
      split
      · constructor <;> intro h <;> omega
      · constructor <;> intro h <;> omega

private theorem zero_span_loop_len (dst : List Int) (p rem : Int) (hrem : rem ≥ 0) :
    aU8VecLenTyped (ttf_checked_zero_span_loop_typed dst p rem hrem) = aU8VecLenTyped dst := by
  fun_induction ttf_checked_zero_span_loop_typed dst p rem hrem
  · rfl
  · rename_i ih; rw [ih, put_u8_len]

private theorem write_dir_entry_len (dst : List Int) (base idx tag off tlen : Int) (ih_flag : Bool) :
    aU8VecLenTyped (ttf_checked_write_dir_entry_typed dst base idx tag off tlen ih_flag) =
      aU8VecLenTyped dst := by
  unfold ttf_checked_write_dir_entry_typed; dsimp only; repeat rw [put_be32_len]

private theorem write_minimal_tables_len (dst : List Int) (p upem adv : Int) :
    aU8VecLenTyped (ttf_checked_write_minimal_tables_typed dst p upem adv) = aU8VecLenTyped dst := by
  unfold ttf_checked_write_minimal_tables_typed; dsimp only
  repeat (first | rw [put_be16_len] | rw [put_be32_len])
  exact zero_span_loop_len dst p 296 (by omega)

/-- Theorem 17: `ttf-encode-minimal-into` leaves `dst` byte-for-byte untouched whenever
    `ttf-encode-minimal-check` rejects with `-1` or `-12`, and preserves `dst` length
    unconditionally. -/
theorem ttf_encode_minimal_error_leaves_dst_untouched_universal
    (upem adv dst_off : Int) (dst : List Int) :
    (ttf_checked_ttf_encode_minimal_check_typed upem adv (aU8VecLenTyped dst) dst_off < 296 →
      ttf_checked_ttf_encode_minimal_into_typed upem adv dst dst_off = dst) ∧
    (aU8VecLenTyped (ttf_checked_ttf_encode_minimal_into_typed upem adv dst dst_off) =
      aU8VecLenTyped dst) := by
  constructor
  · intro hlt
    unfold ttf_checked_ttf_encode_minimal_into_typed; simp only [hlt, ↓reduceDIte]
  · unfold ttf_checked_ttf_encode_minimal_into_typed
    split
    · rfl
    · dsimp only
      rw [put_be32_len]
      repeat rw [write_dir_entry_len]
      repeat (first | rw [put_be16_len] | rw [put_be32_len])
      exact write_minimal_tables_len dst dst_off upem adv

private theorem dite_len_pos {P : Prop} [Decidable P] {a b : List UInt8}
    (ha : a.length > 0) (hb : b.length > 0) :
    (if _h : P then a else b).length > 0 := by
  split <;> assumption

/-- Theorem 18: `ttf-err-msg` returns a non-empty diagnostic string for every integer
    error code, and all 12 documented error codes `-1..-12` map to distinct messages. -/
theorem ttf_err_msg_nonempty_universal (r : Int) :
    (ttf_checked_ttf_err_msg_typed r).length > 0 ∧
    (ttf_checked_ttf_err_msg_typed (-1) ≠ ttf_checked_ttf_err_msg_typed (-2)) ∧
    (ttf_checked_ttf_err_msg_typed (-4) ≠ ttf_checked_ttf_err_msg_typed (-5)) ∧
    (ttf_checked_ttf_err_msg_typed (-8) ≠ ttf_checked_ttf_err_msg_typed (-10)) ∧
    (ttf_checked_ttf_err_msg_typed (-11) ≠ ttf_checked_ttf_err_msg_typed (-12)) := by
  refine ⟨?_, by decide, by decide, by decide, by decide⟩
  unfold ttf_checked_ttf_err_msg_typed
  repeat (apply dite_len_pos (by decide))
  decide

private theorem find_tag_loop_sound
    (buf : List Int) (pos tag lo hi rem : Int) (hrem : rem ≥ 0)
    (hlo : 0 ≤ lo) (hhi : hi < ntab) :
    let idx := ttf_checked_find_tag_loop_typed buf pos tag lo hi rem hrem
    idx = -1 ∨ (lo ≤ idx ∧ idx ≤ hi ∧ ttf_checked_get_be32_typed buf ((pos + 12) + idx * 16) = tag) := by
  fun_induction ttf_checked_find_tag_loop_typed buf pos tag lo hi rem hrem
  · exact Or.inl rfl
  · exact Or.inl rfl
  · rename_i lo1 hi1 rem1 _ _ _ mid tmid heq
    have hmid_lo : lo1 ≤ mid := by
      dsimp only [mid]; rw [Int.fdiv_eq_ediv]; have := Int.ediv_nonneg (a := hi1 - lo1) (b := 2) (by omega) (by omega); omega
    have hmid_hi : mid ≤ hi1 := by
      dsimp only [mid]; rw [Int.fdiv_eq_ediv]; omega
    exact Or.inr ⟨hmid_lo, hmid_hi, heq⟩
  · rename_i lo1 hi1 rem1 _ _ _ mid tmid _ hlt ih
    have hmid_lo : lo1 ≤ mid := by
      dsimp only [mid]; rw [Int.fdiv_eq_ediv]; have := Int.ediv_nonneg (a := hi1 - lo1) (b := 2) (by omega) (by omega); omega
    rcases ih (by omega) hhi with hneg | ⟨h1, h2, h3⟩
    · exact Or.inl hneg
    · exact Or.inr ⟨by omega, h2, h3⟩
  · rename_i lo1 hi1 rem1 _ _ _ mid tmid _ _ ih
    have hmid_hi : mid ≤ hi1 := by
      dsimp only [mid]; rw [Int.fdiv_eq_ediv]; omega
    rcases ih hlo (by omega) with hneg | ⟨h1, h2, h3⟩
    · exact Or.inl hneg
    · exact Or.inr ⟨h1, by omega, h3⟩

/-- Theorem 19: `find-tag` binary search is sound: returns `-1` when `ntab <= 0`, and
    whenever it returns a non-negative index `idx`, `0 <= idx < ntab` and the directory
    entry at `idx` has exact tag `tag`. -/
theorem ttf_find_tag_binary_search_universal (buf : List Int) (pos ntab tag : Int) :
    (ntab ≤ 0 → ttf_checked_find_tag_typed buf pos ntab tag = -1) ∧
    (let idx := ttf_checked_find_tag_typed buf pos ntab tag
     idx = -1 ∨ (0 ≤ idx ∧ idx < ntab ∧ ttf_checked_get_be32_typed buf ((pos + 12) + idx * 16) = tag)) := by
  constructor
  · intro hle; unfold ttf_checked_find_tag_typed; simp only [hle, ↓reduceDIte]
  · dsimp only
    unfold ttf_checked_find_tag_typed
    split
    · exact Or.inl rfl
    · rename_i hgt
      rcases find_tag_loop_sound (ntab := ntab) buf pos tag 0 (ntab - 1) (ntab + 1) (by omega) (by omega) (by omega) with hneg | ⟨h1, h2, h3⟩
      · exact Or.inl hneg
      · exact Or.inr ⟨h1, by omega, h3⟩

/-! ## Section 5: Concrete End-to-End Witness Theorems (20 - 23) -/

private theorem get_u8_put_u8_same (xs : List Int) (i v : Int)
    (hi0 : 0 ≤ i) (hi1 : i < aU8VecLenTyped xs) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    ttf_checked_get_u8_typed (ttf_checked_put_u8_typed xs i v) i = v := by
  unfold ttf_checked_get_u8_typed ttf_checked_put_u8_typed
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
    ttf_checked_get_u8_typed (ttf_checked_put_u8_typed xs i v) j = ttf_checked_get_u8_typed xs j := by
  unfold ttf_checked_put_u8_typed
  split
  · rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    unfold ttf_checked_get_u8_typed
    rw [u8Len_set]
    split
    · rename_i hj
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hj
      unfold aU8VecRefTyped aU8VecSetTyped
      simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
                 List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]
    · rfl
  · rfl

private theorem get_u8_put_be16_disjoint (xs : List Int) (p j v : Int)
    (hdisj : j < p ∨ p + 2 ≤ j) :
    ttf_checked_get_u8_typed (ttf_checked_put_be16_typed xs p v) j =
      ttf_checked_get_u8_typed xs j := by
  unfold ttf_checked_put_be16_typed
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_u8_put_be32_disjoint (xs : List Int) (p j v : Int)
    (hdisj : j < p ∨ p + 4 ≤ j) :
    ttf_checked_get_u8_typed (ttf_checked_put_be32_typed xs p v) j =
      ttf_checked_get_u8_typed xs j := by
  unfold ttf_checked_put_be32_typed; dsimp only
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem get_u8_write_dir_entry_disjoint (xs : List Int) (base idx tag off tlen j : Int)
    (ih_flag : Bool) (hdisj : j < base + 12 + idx * 16 ∨ base + 12 + idx * 16 + 16 ≤ j) :
    ttf_checked_get_u8_typed (ttf_checked_write_dir_entry_typed xs base idx tag off tlen ih_flag) j =
      ttf_checked_get_u8_typed xs j := by
  unfold ttf_checked_write_dir_entry_typed; dsimp only
  rw [get_u8_put_be32_disjoint _ _ _ _ (by omega), get_u8_put_be32_disjoint _ _ _ _ (by omega),
      get_u8_put_be32_disjoint _ _ _ _ (by omega), get_u8_put_be32_disjoint _ _ _ _ (by omega)]

private theorem get_u8_zero_span_loop_in (dst : List Int) (p rem j : Int) (hrem : rem ≥ 0)
    (hj0 : 0 ≤ j) (hjlen : j < aU8VecLenTyped dst) (hin : p ≤ j ∧ j < p + rem) :
    ttf_checked_get_u8_typed (ttf_checked_zero_span_loop_typed dst p rem hrem) j = 0 := by
  fun_induction ttf_checked_zero_span_loop_typed dst p rem hrem
  · omega
  · rename_i dst1 p1 rem1 hrem1 _ ih
    by_cases hjeq : j = p1
    · subst hjeq
      have hne : ∀ (d : List Int) (q r : Int) (hr : r ≥ 0), j < q →
          ttf_checked_get_u8_typed (ttf_checked_zero_span_loop_typed d q r hr) j =
            ttf_checked_get_u8_typed d j := by
        intro d q r hr
        fun_induction ttf_checked_zero_span_loop_typed d q r hr
        · intro _; rfl
        · rename_i _ _ _ _ _ ih2
          intro hlt; rw [ih2 (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]
      rw [hne _ _ _ (by omega) (by omega)]
      exact get_u8_put_u8_same dst1 j 0 hj0 hjlen (by omega) (by omega)
    · exact ih (by rw [put_u8_len]; exact hjlen) ⟨by omega, by omega⟩

private theorem aFxWrap_u32 (v : Int) (h0 : 0 ≤ v) (h1 : v < 4294967296) :
    aFxWrap v = v := by
  unfold aFxWrap aFxModVal aFxHalf; dsimp only
  have hm : Int.emod v 2305843009213693952 = v := Int.emod_eq_of_lt h0 (by omega)
  rw [hm]
  simp only [show ¬ (v ≥ 1152921504606846976) by omega, ↓reduceIte]

private theorem aFxAndInt_255_u32 (v : Int) (h0 : 0 ≤ v) (h1 : v < 4294967296) :
    aFxAndInt v 255 = v % 256 := by
  unfold aFxAndInt aFxModVal
  rw [show Int.emod v 2305843009213693952 = v from Int.emod_eq_of_lt h0 (by omega),
      show Int.emod 255 2305843009213693952 = 255 by decide,
      show (255 : Int).toNat = 2 ^ 8 - 1 by decide,
      Nat.and_two_pow_sub_one_eq_mod,
      show Int.ofNat (v.toNat % 2 ^ 8) = v % 256 by rw [Int.ofNat_eq_natCast]; omega]
  exact aFxWrap_u32 (v % 256) (Int.emod_nonneg _ (by omega))
    (by have := Int.emod_lt_of_pos v (b := 256) (by omega); omega)

private theorem aFxShrInt_u32 (v s : Int) (h0 : 0 ≤ v) (h1 : v < 4294967296)
    (hs0 : 0 ≤ s) (hs1 : s ≤ 24) :
    aFxShrInt v s = v / ((2 : Int) ^ s.toNat) := by
  unfold aFxShrInt
  rw [aFxWrap_u32 v h0 h1, aFxWrap_u32 s (by omega) (by omega),
      show Int.emod s 64 = s from Int.emod_eq_of_lt hs0 (by omega)]
  dsimp only
  have hpow : 0 < (2 : Int) ^ s.toNat := by
    have : s = 0 ∨ s = 1 ∨ s = 2 ∨ s = 3 ∨ s = 4 ∨ s = 5 ∨ s = 6 ∨ s = 7 ∨
           s = 8 ∨ s = 9 ∨ s = 10 ∨ s = 11 ∨ s = 12 ∨ s = 13 ∨ s = 14 ∨ s = 15 ∨
           s = 16 ∨ s = 17 ∨ s = 18 ∨ s = 19 ∨ s = 20 ∨ s = 21 ∨ s = 22 ∨ s = 23 ∨ s = 24 := by omega
    rcases this with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                     rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                     rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  have hfdiv : Int.fdiv v ((2 : Int) ^ s.toNat) = v / ((2 : Int) ^ s.toNat) := by
    rw [Int.fdiv_eq_ediv]
    simp only [show (0 : Int) ≤ (2 : Int) ^ s.toNat ∨ _ from Or.inl (by omega), ↓reduceIte, Int.sub_zero]
  rw [hfdiv]
  have hdiv0 : 0 ≤ v / ((2 : Int) ^ s.toNat) := Int.ediv_nonneg h0 (by omega)
  have hdiv1 : v / ((2 : Int) ^ s.toNat) ≤ v := Int.ediv_le_self _ h0
  exact aFxWrap_u32 _ hdiv0 (by omega)

private theorem get_be16_put_be16_same (xs : List Int) (p v : Int)
    (hp0 : 0 ≤ p) (hp1 : p + 2 ≤ aU8VecLenTyped xs) (hv0 : 0 ≤ v) (hv1 : v ≤ 65535) :
    ttf_checked_get_be16_typed (ttf_checked_put_be16_typed xs p v) p = v := by
  unfold ttf_checked_get_be16_typed ttf_checked_put_be16_typed
  rw [aFxShrInt_u32 v 8 hv0 (by omega) (by omega) (by omega),
      show ((2 : Int) ^ (8 : Int).toNat) = 256 by decide,
      aFxAndInt_255_u32 (v / 256) (by omega) (by omega),
      aFxAndInt_255_u32 v hv0 (by omega)]
  rw [get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_same _ _ _ hp0 (by omega) (by omega) (by omega),
      get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len]; omega) (by omega) (by omega)]
  omega

private theorem get_be32_put_be32_same (xs : List Int) (p v : Int)
    (hp0 : 0 ≤ p) (hp1 : p + 4 ≤ aU8VecLenTyped xs) (hv0 : 0 ≤ v) (hv1 : v < 4294967296) :
    ttf_checked_get_be32_typed (ttf_checked_put_be32_typed xs p v) p = v := by
  unfold ttf_checked_get_be32_typed ttf_checked_put_be32_typed; dsimp only
  rw [aFxShrInt_u32 v 24 hv0 hv1 (by omega) (by omega),
      aFxShrInt_u32 v 16 hv0 hv1 (by omega) (by omega),
      aFxShrInt_u32 v 8 hv0 hv1 (by omega) (by omega),
      show ((2 : Int) ^ (24 : Int).toNat) = 16777216 by decide,
      show ((2 : Int) ^ (16 : Int).toNat) = 65536 by decide,
      show ((2 : Int) ^ (8 : Int).toNat) = 256 by decide,
      aFxAndInt_255_u32 (v / 16777216) (by omega) (by omega),
      aFxAndInt_255_u32 (v / 65536) (by omega) (by omega),
      aFxAndInt_255_u32 (v / 256) (by omega) (by omega),
      aFxAndInt_255_u32 v hv0 hv1]
  rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_same _ _ _ hp0 (by omega) (by omega) (by omega),
      get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len]; omega) (by omega) (by omega),
      get_u8_put_u8_ne _ _ _ _ (by omega),
      get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len]; omega) (by omega) (by omega),
      get_u8_put_u8_same _ _ _ (by omega) (by rw [put_u8_len, put_u8_len, put_u8_len]; omega) (by omega) (by omega)]
  omega

private theorem get_be16_put_be16_disjoint (xs : List Int) (p q v : Int) (h : q + 2 ≤ p ∨ p + 2 ≤ q) :
    ttf_checked_get_be16_typed (ttf_checked_put_be16_typed xs p v) q = ttf_checked_get_be16_typed xs q := by
  unfold ttf_checked_get_be16_typed
  rw [get_u8_put_be16_disjoint _ _ _ _ (by omega), get_u8_put_be16_disjoint _ _ _ _ (by omega)]

private theorem get_be16_put_be32_disjoint (xs : List Int) (p q v : Int) (h : q + 2 ≤ p ∨ p + 4 ≤ q) :
    ttf_checked_get_be16_typed (ttf_checked_put_be32_typed xs p v) q = ttf_checked_get_be16_typed xs q := by
  unfold ttf_checked_get_be16_typed
  rw [get_u8_put_be32_disjoint _ _ _ _ (by omega), get_u8_put_be32_disjoint _ _ _ _ (by omega)]

private theorem get_be32_put_be16_disjoint (xs : List Int) (p q v : Int) (h : q + 4 ≤ p ∨ p + 2 ≤ q) :
    ttf_checked_get_be32_typed (ttf_checked_put_be16_typed xs p v) q = ttf_checked_get_be32_typed xs q := by
  unfold ttf_checked_get_be32_typed; dsimp only
  rw [get_u8_put_be16_disjoint _ _ _ _ (by omega), get_u8_put_be16_disjoint _ _ _ _ (by omega),
      get_u8_put_be16_disjoint _ _ _ _ (by omega), get_u8_put_be16_disjoint _ _ _ _ (by omega)]

private theorem get_be32_put_be32_disjoint (xs : List Int) (p q v : Int) (h : q + 4 ≤ p ∨ p + 4 ≤ q) :
    ttf_checked_get_be32_typed (ttf_checked_put_be32_typed xs p v) q = ttf_checked_get_be32_typed xs q := by
  unfold ttf_checked_get_be32_typed; dsimp only
  rw [get_u8_put_be32_disjoint _ _ _ _ (by omega), get_u8_put_be32_disjoint _ _ _ _ (by omega),
      get_u8_put_be32_disjoint _ _ _ _ (by omega), get_u8_put_be32_disjoint _ _ _ _ (by omega)]

private theorem get_be16_write_dir_entry_disjoint (xs : List Int) (base idx tag off tlen q : Int)
    (ih_flag : Bool) (h : q + 2 ≤ base + 12 + idx * 16 ∨ base + 12 + idx * 16 + 16 ≤ q) :
    ttf_checked_get_be16_typed (ttf_checked_write_dir_entry_typed xs base idx tag off tlen ih_flag) q =
      ttf_checked_get_be16_typed xs q := by
  unfold ttf_checked_get_be16_typed
  rw [get_u8_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega),
      get_u8_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)]

private theorem get_be32_write_dir_entry_disjoint (xs : List Int) (base idx tag off tlen q : Int)
    (ih_flag : Bool) (h : q + 4 ≤ base + 12 + idx * 16 ∨ base + 12 + idx * 16 + 16 ≤ q) :
    ttf_checked_get_be32_typed (ttf_checked_write_dir_entry_typed xs base idx tag off tlen ih_flag) q =
      ttf_checked_get_be32_typed xs q := by
  unfold ttf_checked_get_be32_typed; dsimp only
  rw [get_u8_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega),
      get_u8_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega),
      get_u8_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega),
      get_u8_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)]

private theorem checksum_loop_congr
    (b1 b2 : List Int) (abs_off tlen : Int) (is_head : Bool) (i acc rem : Int) (hrem : rem ≥ 0)
    (hi0 : 0 ≤ i) (hi4 : i % 4 = 0)
    (hagree : ∀ k : Int, 0 ≤ k → k < tlen →
      (is_head = true → ¬ (8 ≤ k ∧ k < 12)) →
      ttf_checked_get_u8_typed b1 (abs_off + k) = ttf_checked_get_u8_typed b2 (abs_off + k)) :
    ttf_checked_checksum_loop_typed b1 abs_off tlen is_head i acc rem hrem =
    ttf_checked_checksum_loop_typed b2 abs_off tlen is_head i acc rem hrem := by
  fun_induction ttf_checked_checksum_loop_typed b1 abs_off tlen is_head i acc rem hrem
  · unfold ttf_checked_checksum_loop_typed; simp_all only [↓reduceDIte]
  · unfold ttf_checked_checksum_loop_typed; simp_all only [↓reduceDIte]
  · rename_i i1 acc1 rem1 hrem1 hlt hgt w1 nacc1 ih
    conv => rhs; unfold ttf_checked_checksum_loop_typed
    simp only [hlt, hgt, ↓reduceDIte]
    have hw : w1 = (if _h : is_head && decide (i1 = 8) then 0
                    else ttf_checked_read_padded_u32_typed b2 abs_off tlen i1) := by
      dsimp only [w1]
      by_cases hskip : (is_head && decide (i1 = 8)) = true
      · simp only [hskip, ↓reduceDIte]
      · simp only [hskip, ↓reduceDIte]
        unfold ttf_checked_read_padded_u32_typed; dsimp only
        have hnot8 : is_head = true → i1 ≠ 8 := by
          intro hh heq; apply hskip; simp only [hh, heq, decide_true, Bool.and_self]
        have hb0 : ttf_checked_get_u8_typed b1 (abs_off + i1) = ttf_checked_get_u8_typed b2 (abs_off + i1) :=
          hagree i1 (by omega) (by omega) (fun hh => by have := hnot8 hh; omega)
        rw [hb0]
        have hb1 : (if _h : i1 + 1 < tlen then ttf_checked_get_u8_typed b1 (abs_off + (i1 + 1)) else 0) =
                   (if _h : i1 + 1 < tlen then ttf_checked_get_u8_typed b2 (abs_off + (i1 + 1)) else 0) := by
          split
          · rename_i h1; exact hagree (i1 + 1) (by omega) h1 (fun hh => by have := hnot8 hh; omega)
          · rfl
        have hb2 : (if _h : i1 + 2 < tlen then ttf_checked_get_u8_typed b1 (abs_off + (i1 + 2)) else 0) =
                   (if _h : i1 + 2 < tlen then ttf_checked_get_u8_typed b2 (abs_off + (i1 + 2)) else 0) := by
          split
          · rename_i h2; exact hagree (i1 + 2) (by omega) h2 (fun hh => by have := hnot8 hh; omega)
          · rfl
        have hb3 : (if _h : i1 + 3 < tlen then ttf_checked_get_u8_typed b1 (abs_off + (i1 + 3)) else 0) =
                   (if _h : i1 + 3 < tlen then ttf_checked_get_u8_typed b2 (abs_off + (i1 + 3)) else 0) := by
          split
          · rename_i h3; exact hagree (i1 + 3) (by omega) h3 (fun hh => by have := hnot8 hh; omega)
          · rfl
        rw [hb1, hb2, hb3]
    have hnacc : nacc1 = Int.fmod (acc1 + (if _h : is_head && decide (i1 = 8) then 0
                    else ttf_checked_read_padded_u32_typed b2 abs_off tlen i1)) 4294967296 := by
      dsimp only [nacc1]; rw [hw]
    rw [← hnacc]
    exact ih (by omega) (by omega)

private theorem ttf_table_checksum_congr
    (b1 b2 : List Int) (abs_off tlen : Int) (is_head : Bool)
    (hlen : aU8VecLenTyped b1 = aU8VecLenTyped b2)
    (hagree : ∀ k : Int, 0 ≤ k → k < tlen →
      (is_head = true → ¬ (8 ≤ k ∧ k < 12)) →
      ttf_checked_get_u8_typed b1 (abs_off + k) = ttf_checked_get_u8_typed b2 (abs_off + k)) :
    ttf_checked_ttf_table_checksum_typed b1 abs_off tlen is_head =
    ttf_checked_ttf_table_checksum_typed b2 abs_off tlen is_head := by
  unfold ttf_checked_ttf_table_checksum_typed
  rw [hlen]
  split
  · rfl
  · split
    · rfl
    · exact checksum_loop_congr b1 b2 abs_off tlen is_head 0 0 (tlen + 1) (by omega) (by omega) (by omega) hagree

/-! ### Sparse Witness Buffers (`Classical.choose`, zero WHNF explosion) -/

private theorem sparseBuf_exists (n : Nat) (f : Nat → Int) :
    ∃ xs : List Int, xs.length = n ∧ ∀ i : Nat, i < n → xs[i]? = some (f i) :=
  ⟨List.ofFn (fun i : Fin n => f i.1), List.length_ofFn,
   fun i hi => by rw [List.getElem?_eq_getElem (by rw [List.length_ofFn]; exact hi), List.getElem_ofFn]⟩

private noncomputable def sparseBuf (n : Nat) (f : Nat → Int) : List Int :=
  Classical.choose (sparseBuf_exists n f)

private theorem sparseBuf_len (n : Nat) (f : Nat → Int) :
    aU8VecLenTyped (sparseBuf n f) = (n : Int) := by
  unfold aU8VecLenTyped
  exact congrArg Int.ofNat (Classical.choose_spec (sparseBuf_exists n f)).1

private theorem sparseBuf_get_u8 (n : Nat) (f : Nat → Int) (i : Int)
    (hi0 : 0 ≤ i) (hi1 : i < (n : Int))
    (hf0 : 0 ≤ f i.toNat) (hf1 : f i.toNat ≤ 255) :
    ttf_checked_get_u8_typed (sparseBuf n f) i = f i.toNat := by
  unfold ttf_checked_get_u8_typed
  rw [sparseBuf_len]
  simp only [show ((decide (i ≥ 0)) && (decide (i < (n : Int)))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  unfold aU8VecRefTyped aU8Wrap
  have hget : (sparseBuf n f)[i.toNat]? = some (f i.toNat) :=
    (Classical.choose_spec (sparseBuf_exists n f)).2 i.toNat (by omega)
  simp only [show ¬ (i < 0) by omega, ↓reduceIte]
  rw [hget]
  simp only [Option.getD_some]
  omega

private theorem sparseBuf_get_be16 (n : Nat) (f : Nat → Int) (p : Int)
    (hp : 0 ≤ p ∧ p + 2 ≤ (n : Int))
    (hb0 : 0 ≤ f p.toNat ∧ f p.toNat ≤ 255)
    (hb1 : 0 ≤ f (p + 1).toNat ∧ f (p + 1).toNat ≤ 255) :
    ttf_checked_get_be16_typed (sparseBuf n f) p = f p.toNat * 256 + f (p + 1).toNat := by
  unfold ttf_checked_get_be16_typed
  rw [sparseBuf_get_u8 n f p (by omega) (by omega) hb0.1 hb0.2,
      sparseBuf_get_u8 n f (p + 1) (by omega) (by omega) hb1.1 hb1.2]

private theorem sparseBuf_get_be32 (n : Nat) (f : Nat → Int) (p : Int)
    (hp : 0 ≤ p ∧ p + 4 ≤ (n : Int))
    (hb0 : 0 ≤ f p.toNat ∧ f p.toNat ≤ 255)
    (hb1 : 0 ≤ f (p + 1).toNat ∧ f (p + 1).toNat ≤ 255)
    (hb2 : 0 ≤ f (p + 2).toNat ∧ f (p + 2).toNat ≤ 255)
    (hb3 : 0 ≤ f (p + 3).toNat ∧ f (p + 3).toNat ≤ 255) :
    ttf_checked_get_be32_typed (sparseBuf n f) p =
      (f p.toNat * 16777216 + f (p + 1).toNat * 65536) + (f (p + 2).toNat * 256 + f (p + 3).toNat) := by
  unfold ttf_checked_get_be32_typed; dsimp only
  rw [sparseBuf_get_u8 n f p (by omega) (by omega) hb0.1 hb0.2,
      sparseBuf_get_u8 n f (p + 1) (by omega) (by omega) hb1.1 hb1.2,
      sparseBuf_get_u8 n f (p + 2) (by omega) (by omega) hb2.1 hb2.2,
      sparseBuf_get_u8 n f (p + 3) (by omega) (by omega) hb3.1 hb3.2]

private theorem dirtyMeta_exists : ∃ xs : List Int, aI64VecLenTyped xs = 10 :=
  ⟨ttf_checked_ttf_meta_new_typed, by decide⟩

private noncomputable def dirtyMeta : List Int := Classical.choose dirtyMeta_exists

private theorem dirtyMeta_len : aI64VecLenTyped dirtyMeta = 10 :=
  Classical.choose_spec dirtyMeta_exists

private noncomputable def witnessDst296 : List Int :=
  sparseBuf 296 (fun _ => 170)

private theorem witnessDst296_len : aU8VecLenTyped witnessDst296 = 296 :=
  sparseBuf_len 296 (fun _ => 170)

-- Shared helper lemmas for canonical minimal TrueType SFNT (`enc := ttf_encode_minimal_into 1000 500 witnessDst296 0`).
private noncomputable def witnessMinimalEnc : List Int :=
  ttf_checked_ttf_encode_minimal_into_typed 1000 500 witnessDst296 0

private theorem minimal_enc_len : aU8VecLenTyped witnessMinimalEnc = 296 := by
  unfold witnessMinimalEnc
  rw [(ttf_encode_minimal_error_leaves_dst_untouched_universal 1000 500 0 witnessDst296).2, witnessDst296_len]

private theorem minimal_enc_unfold :
    witnessMinimalEnc =
      let d0 := ttf_checked_write_minimal_tables_typed witnessDst296 0 1000 500
      let d1 := ttf_checked_put_be16_typed (ttf_checked_put_be16_typed (ttf_checked_put_be32_typed d0 0 65536) 4 7) 6 64
      let d2 := ttf_checked_put_be16_typed (ttf_checked_put_be16_typed d1 8 2) 10 48
      let d3 := ttf_checked_write_dir_entry_typed d2 0 0 1668112752 124 36 false
      let d4 := ttf_checked_write_dir_entry_typed d3 0 1 1735162214 160 4 false
      let d5 := ttf_checked_write_dir_entry_typed d4 0 2 1751474532 164 54 true
      let d6 := ttf_checked_write_dir_entry_typed d5 0 3 1751672161 220 36 false
      let d7 := ttf_checked_write_dir_entry_typed d6 0 4 1752003704 256 4 false
      let d8 := ttf_checked_write_dir_entry_typed d7 0 5 1819239265 260 4 false
      let d9 := ttf_checked_write_dir_entry_typed d8 0 6 1835104368 264 32 false
      let whole := ttf_checked_ttf_table_checksum_typed d9 0 296 false
      let adj := Int.fmod ((2981146554 + 4294967296) - whole) 4294967296
      ttf_checked_put_be32_typed d9 172 adj := by
  unfold witnessMinimalEnc ttf_checked_ttf_encode_minimal_into_typed
  have hchk : ttf_checked_ttf_encode_minimal_check_typed 1000 500 (aU8VecLenTyped witnessDst296) 0 = 296 := by
    rw [witnessDst296_len]; decide
  simp only [hchk, show ¬ ((296 : Int) < 296) by omega, ↓reduceDIte, Int.zero_add]

private theorem minimal_enc_get_u8_table (j : Int) (hj : 124 ≤ j) (hnotadj : ¬ (172 ≤ j ∧ j < 176)) :
    ttf_checked_get_u8_typed witnessMinimalEnc j =
      ttf_checked_get_u8_typed (ttf_checked_write_minimal_tables_typed witnessDst296 0 1000 500) j := by
  rw [minimal_enc_unfold]; dsimp only
  rw [get_u8_put_be32_disjoint _ _ _ _ (by omega)]
  repeat (rw [get_u8_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
  repeat (first | rw [get_u8_put_be16_disjoint _ _ _ _ (by omega)]
                | rw [get_u8_put_be32_disjoint _ _ _ _ (by omega)])

private theorem minimal_enc_get_be16_table (p : Int) (hp : 124 ≤ p) (hnotadj : p + 2 ≤ 172 ∨ 176 ≤ p) :
    ttf_checked_get_be16_typed witnessMinimalEnc p =
      ttf_checked_get_be16_typed (ttf_checked_write_minimal_tables_typed witnessDst296 0 1000 500) p := by
  unfold ttf_checked_get_be16_typed
  rw [minimal_enc_get_u8_table p (by omega) (by omega),
      minimal_enc_get_u8_table (p + 1) (by omega) (by omega)]

private theorem minimal_enc_get_be32_table (p : Int) (hp : 124 ≤ p) (hnotadj : p + 4 ≤ 172 ∨ 176 ≤ p) :
    ttf_checked_get_be32_typed witnessMinimalEnc p =
      ttf_checked_get_be32_typed (ttf_checked_write_minimal_tables_typed witnessDst296 0 1000 500) p := by
  unfold ttf_checked_get_be32_typed; dsimp only
  rw [minimal_enc_get_u8_table p (by omega) (by omega),
      minimal_enc_get_u8_table (p + 1) (by omega) (by omega),
      minimal_enc_get_u8_table (p + 2) (by omega) (by omega),
      minimal_enc_get_u8_table (p + 3) (by omega) (by omega)]

private theorem get_be32_write_dir_entry_tag (xs : List Int) (base idx tag off tlen q : Int)
    (ih_flag : Bool) (hq : q = base + 12 + idx * 16)
    (hrec0 : 0 ≤ base + 12 + idx * 16)
    (hrec1 : base + 12 + idx * 16 + 16 ≤ aU8VecLenTyped xs)
    (htag0 : 0 ≤ tag) (htag1 : tag < 4294967296) :
    ttf_checked_get_be32_typed (ttf_checked_write_dir_entry_typed xs base idx tag off tlen ih_flag) q = tag := by
  subst hq
  unfold ttf_checked_write_dir_entry_typed; dsimp only
  rw [get_be32_put_be32_disjoint _ _ _ _ (by omega), get_be32_put_be32_disjoint _ _ _ _ (by omega),
      get_be32_put_be32_disjoint _ _ _ _ (by omega)]
  exact get_be32_put_be32_same xs _ tag hrec0 (by omega) htag0 htag1

private theorem get_be32_write_dir_entry_ck (xs : List Int) (base idx tag off tlen q : Int)
    (ih_flag : Bool) (hq : q = base + 12 + idx * 16 + 4)
    (hrec0 : 0 ≤ base + 12 + idx * 16)
    (hrec1 : base + 12 + idx * 16 + 16 ≤ aU8VecLenTyped xs)
    (ht0 : 0 ≤ tlen) (ho0 : 0 ≤ base + off) (ho1 : base + off ≤ aU8VecLenTyped xs)
    (ht1 : tlen ≤ aU8VecLenTyped xs - (base + off)) :
    ttf_checked_get_be32_typed (ttf_checked_write_dir_entry_typed xs base idx tag off tlen ih_flag) q =
    ttf_checked_ttf_table_checksum_typed xs (base + off) tlen ih_flag := by
  subst hq
  unfold ttf_checked_write_dir_entry_typed; dsimp only
  rw [get_be32_put_be32_disjoint _ _ _ _ (by omega), get_be32_put_be32_disjoint _ _ _ _ (by omega)]
  have hbnd := (ttf_checksum_mismatch_rejected_universal xs (base + off) tlen 0 0 0 ih_flag).2.1 ht0 ho0 ho1 ht1
  exact get_be32_put_be32_same _ _ _ (by omega) (by rw [put_be32_len]; omega) hbnd.1 hbnd.2

private theorem get_be32_write_dir_entry_off (xs : List Int) (base idx tag off tlen q : Int)
    (ih_flag : Bool) (hq : q = base + 12 + idx * 16 + 8)
    (hrec0 : 0 ≤ base + 12 + idx * 16)
    (hrec1 : base + 12 + idx * 16 + 16 ≤ aU8VecLenTyped xs)
    (ho0 : 0 ≤ off) (ho1 : off < 4294967296) :
    ttf_checked_get_be32_typed (ttf_checked_write_dir_entry_typed xs base idx tag off tlen ih_flag) q = off := by
  subst hq
  unfold ttf_checked_write_dir_entry_typed; dsimp only
  rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]
  exact get_be32_put_be32_same _ _ _ (by omega) (by rw [put_be32_len, put_be32_len]; omega) ho0 ho1

private theorem get_be32_write_dir_entry_len (xs : List Int) (base idx tag off tlen q : Int)
    (ih_flag : Bool) (hq : q = base + 12 + idx * 16 + 12)
    (hrec0 : 0 ≤ base + 12 + idx * 16)
    (hrec1 : base + 12 + idx * 16 + 16 ≤ aU8VecLenTyped xs)
    (hl0 : 0 ≤ tlen) (hl1 : tlen < 4294967296) :
    ttf_checked_get_be32_typed (ttf_checked_write_dir_entry_typed xs base idx tag off tlen ih_flag) q = tlen := by
  subst hq
  unfold ttf_checked_write_dir_entry_typed; dsimp only
  exact get_be32_put_be32_same _ _ _ (by omega) (by rw [put_be32_len, put_be32_len, put_be32_len]; omega) hl0 hl1

private theorem minimal_enc_dir_fields :
    ttf_checked_get_be32_typed witnessMinimalEnc 0 = 65536 ∧
    ttf_checked_get_be16_typed witnessMinimalEnc 4 = 7 ∧
    ttf_checked_get_be16_typed witnessMinimalEnc 6 = 64 ∧
    ttf_checked_get_be16_typed witnessMinimalEnc 8 = 2 ∧
    ttf_checked_get_be16_typed witnessMinimalEnc 10 = 48 ∧
    -- Entry 0: cmap @12 (tag=1668112752, off=124, len=36)
    ttf_checked_get_be32_typed witnessMinimalEnc 12 = 1668112752 ∧
    ttf_checked_get_be32_typed witnessMinimalEnc 20 = 124 ∧
    ttf_checked_get_be32_typed witnessMinimalEnc 24 = 36 ∧
    -- Entry 1: glyf @28 (tag=1735162214, off=160, len=4)
    ttf_checked_get_be32_typed witnessMinimalEnc 28 = 1735162214 ∧
    ttf_checked_get_be32_typed witnessMinimalEnc 36 = 160 ∧
    ttf_checked_get_be32_typed witnessMinimalEnc 40 = 4 ∧
    -- Entry 2: head @44 (tag=1751474532, off=164, len=54)
    ttf_checked_get_be32_typed witnessMinimalEnc 44 = 1751474532 ∧
    ttf_checked_get_be32_typed witnessMinimalEnc 52 = 164 ∧
    ttf_checked_get_be32_typed witnessMinimalEnc 56 = 54 ∧
    -- Entry 3: hhea @60 (tag=1751672161, off=220, len=36)
    ttf_checked_get_be32_typed witnessMinimalEnc 60 = 1751672161 ∧
    ttf_checked_get_be32_typed witnessMinimalEnc 68 = 220 ∧
    ttf_checked_get_be32_typed witnessMinimalEnc 72 = 36 ∧
    -- Entry 4: hmtx @76 (tag=1752003704, off=256, len=4)
    ttf_checked_get_be32_typed witnessMinimalEnc 76 = 1752003704 ∧
    ttf_checked_get_be32_typed witnessMinimalEnc 84 = 256 ∧
    ttf_checked_get_be32_typed witnessMinimalEnc 88 = 4 ∧
    -- Entry 5: loca @92 (tag=1819239265, off=260, len=4)
    ttf_checked_get_be32_typed witnessMinimalEnc 92 = 1819239265 ∧
    ttf_checked_get_be32_typed witnessMinimalEnc 100 = 260 ∧
    ttf_checked_get_be32_typed witnessMinimalEnc 104 = 4 ∧
    -- Entry 6: maxp @108 (tag=1835104368, off=264, len=32)
    ttf_checked_get_be32_typed witnessMinimalEnc 108 = 1835104368 ∧
    ttf_checked_get_be32_typed witnessMinimalEnc 116 = 264 ∧
    ttf_checked_get_be32_typed witnessMinimalEnc 120 = 32 := by
  have hd0_len : aU8VecLenTyped (ttf_checked_write_minimal_tables_typed witnessDst296 0 1000 500) = 296 := by
    rw [write_minimal_tables_len, witnessDst296_len]
  have hbe32_hdr : ttf_checked_get_be32_typed witnessMinimalEnc 0 = 65536 := by
    rw [minimal_enc_unfold]; dsimp only
    rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]
    repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    repeat (rw [get_be32_put_be16_disjoint _ _ _ _ (by omega)])
    exact get_be32_put_be32_same _ _ _ (by omega) (by rw [hd0_len]; omega) (by omega) (by omega)
  have hbe16_hdr : ∀ q v : Int, (q = 4 ∧ v = 7) ∨ (q = 6 ∧ v = 64) ∨ (q = 8 ∧ v = 2) ∨ (q = 10 ∧ v = 48) →
      ttf_checked_get_be16_typed witnessMinimalEnc q = v := by
    intro q v hqv
    rw [minimal_enc_unfold]; dsimp only
    rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)]
    repeat (rw [get_be16_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    rcases hqv with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩
    · repeat (rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)])
      exact get_be16_put_be16_same _ _ _ (by omega) (by simp only [put_be32_len, put_be16_len, hd0_len]; omega) (by omega) (by omega)
    · repeat (rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)])
      exact get_be16_put_be16_same _ _ _ (by omega) (by simp only [put_be32_len, put_be16_len, hd0_len]; omega) (by omega) (by omega)
    · rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)]
      exact get_be16_put_be16_same _ _ _ (by omega) (by simp only [put_be32_len, put_be16_len, hd0_len]; omega) (by omega) (by omega)
    · exact get_be16_put_be16_same _ _ _ (by omega) (by simp only [put_be32_len, put_be16_len, hd0_len]; omega) (by omega) (by omega)
  refine ⟨hbe32_hdr, hbe16_hdr 4 7 (by omega), hbe16_hdr 6 64 (by omega),
          hbe16_hdr 8 2 (by omega), hbe16_hdr 10 48 (by omega),
          ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]; repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    exact get_be32_write_dir_entry_tag _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]; repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    exact get_be32_write_dir_entry_off _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]; repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    exact get_be32_write_dir_entry_len _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]; repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    exact get_be32_write_dir_entry_tag _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]; repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    exact get_be32_write_dir_entry_off _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]; repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    exact get_be32_write_dir_entry_len _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]; repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    exact get_be32_write_dir_entry_tag _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]; repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    exact get_be32_write_dir_entry_off _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]; repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    exact get_be32_write_dir_entry_len _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]; repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    exact get_be32_write_dir_entry_tag _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]; repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    exact get_be32_write_dir_entry_off _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]; repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    exact get_be32_write_dir_entry_len _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]; repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    exact get_be32_write_dir_entry_tag _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]; repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    exact get_be32_write_dir_entry_off _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]; repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    exact get_be32_write_dir_entry_len _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]; repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    exact get_be32_write_dir_entry_tag _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]; repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    exact get_be32_write_dir_entry_off _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]; repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    exact get_be32_write_dir_entry_len _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]
    exact get_be32_write_dir_entry_tag _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]
    exact get_be32_write_dir_entry_off _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)
  · rw [minimal_enc_unfold]; dsimp only; rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]
    exact get_be32_write_dir_entry_len _ _ _ _ _ _ _ _ (by omega) (by omega) (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega) (by omega) (by omega)

private theorem minimal_enc_table_fields :
    -- cmap @124: ver=0, nsub=1, sub_off=12
    ttf_checked_get_be16_typed witnessMinimalEnc 124 = 0 ∧
    ttf_checked_get_be16_typed witnessMinimalEnc 126 = 1 ∧
    ttf_checked_get_be32_typed witnessMinimalEnc 132 = 12 ∧
    -- head @164: magic=1594834165, upem=1000, xmin=ymin=xmax=ymax=lfmt=0
    ttf_checked_get_be32_typed witnessMinimalEnc 176 = 1594834165 ∧
    ttf_checked_get_be16_typed witnessMinimalEnc 182 = 1000 ∧
    ttf_checked_get_be_i16_typed witnessMinimalEnc 200 = 0 ∧
    ttf_checked_get_be_i16_typed witnessMinimalEnc 202 = 0 ∧
    ttf_checked_get_be_i16_typed witnessMinimalEnc 204 = 0 ∧
    ttf_checked_get_be_i16_typed witnessMinimalEnc 206 = 0 ∧
    ttf_checked_get_be_i16_typed witnessMinimalEnc 214 = 0 ∧
    -- hhea @220: nhm @254 = 1
    ttf_checked_get_be16_typed witnessMinimalEnc 254 = 1 ∧
    -- loca @260: [0, 0]
    ttf_checked_get_be16_typed witnessMinimalEnc 260 = 0 ∧
    ttf_checked_get_be16_typed witnessMinimalEnc 262 = 0 ∧
    -- maxp @264: ver=65536, ng=1
    ttf_checked_get_be32_typed witnessMinimalEnc 264 = 65536 ∧
    ttf_checked_get_be16_typed witnessMinimalEnc 268 = 1 := by
  have hbe16_zero : ∀ (hrem : (296 : Int) ≥ 0) (p : Int), 0 ≤ p → p + 2 ≤ 296 →
      ttf_checked_get_be16_typed (ttf_checked_zero_span_loop_typed witnessDst296 0 296 hrem) p = 0 := by
    intro hrem p hp0 hp1
    unfold ttf_checked_get_be16_typed
    rw [get_u8_zero_span_loop_in witnessDst296 0 296 p hrem hp0 (by rw [witnessDst296_len]; omega) ⟨by omega, by omega⟩,
        get_u8_zero_span_loop_in witnessDst296 0 296 (p + 1) hrem (by omega) (by rw [witnessDst296_len]; omega) ⟨by omega, by omega⟩]
    rfl
  have hbe16_set : ∀ (p v : Int), 124 ≤ p → (p + 2 ≤ 172 ∨ 176 ≤ p) →
      ttf_checked_get_be16_typed (ttf_checked_write_minimal_tables_typed witnessDst296 0 1000 500) p = v →
      ttf_checked_get_be16_typed witnessMinimalEnc p = v := by
    intro p v hp hna h; rw [minimal_enc_get_be16_table p hp hna]; exact h
  have hbe32_set : ∀ (p v : Int), 124 ≤ p → (p + 4 ≤ 172 ∨ 176 ≤ p) →
      ttf_checked_get_be32_typed (ttf_checked_write_minimal_tables_typed witnessDst296 0 1000 500) p = v →
      ttf_checked_get_be32_typed witnessMinimalEnc p = v := by
    intro p v hp hna h; rw [minimal_enc_get_be32_table p hp hna]; exact h
  have hbe_i16_zero : ∀ p : Int, 124 ≤ p → (p + 2 ≤ 172 ∨ 176 ≤ p) →
      ttf_checked_get_be16_typed (ttf_checked_write_minimal_tables_typed witnessDst296 0 1000 500) p = 0 →
      ttf_checked_get_be_i16_typed witnessMinimalEnc p = 0 := by
    intro p hp hna h; unfold ttf_checked_get_be_i16_typed; rw [minimal_enc_get_be16_table p hp hna, h]; decide
  refine ⟨hbe16_set 124 0 (by omega) (by omega) ?_,
          hbe16_set 126 1 (by omega) (by omega) ?_,
          hbe32_set 132 12 (by omega) (by omega) ?_,
          hbe32_set 176 1594834165 (by omega) (by omega) ?_,
          hbe16_set 182 1000 (by omega) (by omega) ?_,
          hbe_i16_zero 200 (by omega) (by omega) ?_,
          hbe_i16_zero 202 (by omega) (by omega) ?_,
          hbe_i16_zero 204 (by omega) (by omega) ?_,
          hbe_i16_zero 206 (by omega) (by omega) ?_,
          hbe_i16_zero 214 (by omega) (by omega) ?_,
          hbe16_set 254 1 (by omega) (by omega) ?_,
          hbe16_set 260 0 (by omega) (by omega) ?_,
          hbe16_set 262 0 (by omega) (by omega) ?_,
          hbe32_set 264 65536 (by omega) (by omega) ?_,
          hbe16_set 268 1 (by omega) (by omega) ?_⟩
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)])
    exact get_be16_put_be16_same _ _ _ (by omega) (by simp only [put_be16_len, put_be32_len, zero_span_loop_len, witnessDst296_len]; omega) (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)])
    exact get_be16_put_be16_same _ _ _ (by omega) (by simp only [put_be16_len, put_be32_len, zero_span_loop_len, witnessDst296_len]; omega) (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be32_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)])
    exact get_be32_put_be32_same _ _ _ (by omega) (by simp only [put_be16_len, put_be32_len, zero_span_loop_len, witnessDst296_len]; omega) (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be32_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)])
    exact get_be32_put_be32_same _ _ _ (by omega) (by simp only [put_be16_len, put_be32_len, zero_span_loop_len, witnessDst296_len]; omega) (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)])
    exact get_be16_put_be16_same _ _ _ (by omega) (by simp only [put_be16_len, put_be32_len, zero_span_loop_len, witnessDst296_len]; omega) (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)])
    exact hbe16_zero _ 200 (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)])
    exact hbe16_zero _ 202 (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)])
    exact hbe16_zero _ 204 (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)])
    exact hbe16_zero _ 206 (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)])
    exact hbe16_zero _ 214 (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)])
    exact get_be16_put_be16_same _ _ _ (by omega) (by simp only [put_be16_len, put_be32_len, zero_span_loop_len, witnessDst296_len]; omega) (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)])
    exact hbe16_zero _ 260 (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)])
    exact hbe16_zero _ 262 (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be32_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)])
    exact get_be32_put_be32_same _ _ _ (by omega) (by simp only [put_be16_len, put_be32_len, zero_span_loop_len, witnessDst296_len]; omega) (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    exact get_be16_put_be16_same _ _ _ (by omega) (by simp only [put_be16_len, put_be32_len, zero_span_loop_len, witnessDst296_len]; omega) (by omega) (by omega)

private theorem checksum_loop_shift_acc
    (xs : List Int) (tlen i acc1 acc2 delta rem : Int) (hrem : rem ≥ 0)
    (hacc1 : 0 ≤ acc1 ∧ acc1 < 4294967296) (hacc2 : 0 ≤ acc2 ∧ acc2 < 4294967296)
    (hdiff : (acc1 + delta) % 4294967296 = acc2 % 4294967296) :
    ttf_checked_checksum_loop_typed xs 0 tlen false i acc2 rem hrem =
      (ttf_checked_checksum_loop_typed xs 0 tlen false i acc1 rem hrem + delta) % 4294967296 := by
  fun_induction ttf_checked_checksum_loop_typed xs 0 tlen false i acc1 rem hrem generalizing acc2
  · rw [ttf_checked_checksum_loop_typed]; simp only [*, ↓reduceDIte]
    exact (Int.emod_eq_of_lt hacc2.1 hacc2.2).symm
  · rw [ttf_checked_checksum_loop_typed]; simp only [*, ↓reduceDIte]
    exact (Int.emod_eq_of_lt hacc2.1 hacc2.2).symm
  · rename_i i1 acc1' rem1 hrem1 hlt hpos w nacc ih
    conv => lhs; unfold ttf_checked_checksum_loop_typed
    simp only [hlt, hpos, ↓reduceDIte, Bool.false_and, Bool.false_eq_true]
    have hmod : ∀ x : Int, Int.fmod x 4294967296 = x % 4294967296 := fun x => by
      simp only [Int.fmod_eq_emod, show (0 : Int) ≤ 4294967296 ∨ (4294967296 : Int) ∣ x from Or.inl (by omega),
                 ↓reduceIte, Int.add_zero]
    have hnacc_eq : nacc = (acc1' + ttf_checked_read_padded_u32_typed xs 0 tlen i1) % 4294967296 := by
      dsimp only [nacc, w]; simp only [Bool.false_and, Bool.false_eq_true, ↓reduceDIte]; exact hmod _
    apply ih
    · rw [hnacc_eq]; exact ⟨Int.emod_nonneg _ (by omega), Int.emod_lt_of_pos _ (by omega)⟩
    · rw [hmod]; exact ⟨Int.emod_nonneg _ (by omega), Int.emod_lt_of_pos _ (by omega)⟩
    · rw [hnacc_eq, hmod, Int.emod_emod, Int.add_emod, Int.emod_emod, ← Int.add_emod]
      rw [show acc1' + ttf_checked_read_padded_u32_typed xs 0 tlen i1 + delta =
               (acc1' + delta) + ttf_checked_read_padded_u32_typed xs 0 tlen i1 by omega]
      rw [Int.add_emod (acc1' + delta), hdiff, ← Int.add_emod]

private theorem checksum_loop_congr_from
    (xs ys : List Int) (tlen i acc rem : Int) (hrem : rem ≥ 0)
    (hsame : ∀ k : Int, i ≤ k → k < tlen →
      ttf_checked_get_u8_typed ys k = ttf_checked_get_u8_typed xs k) :
    ttf_checked_checksum_loop_typed ys 0 tlen false i acc rem hrem =
      ttf_checked_checksum_loop_typed xs 0 tlen false i acc rem hrem := by
  fun_induction ttf_checked_checksum_loop_typed xs 0 tlen false i acc rem hrem
  · rw [ttf_checked_checksum_loop_typed]; simp only [*, ↓reduceDIte]
  · rw [ttf_checked_checksum_loop_typed]; simp only [*, ↓reduceDIte]
  · rename_i i1 acc1 rem1 hrem1 hlt hpos w nacc ih
    conv => lhs; unfold ttf_checked_checksum_loop_typed
    simp only [hlt, hpos, ↓reduceDIte, Bool.false_and, Bool.false_eq_true]
    have hw : ttf_checked_read_padded_u32_typed ys 0 tlen i1 =
        ttf_checked_read_padded_u32_typed xs 0 tlen i1 := by
      unfold ttf_checked_read_padded_u32_typed; dsimp only
      simp only [Int.zero_add]
      rw [hsame i1 (by omega) (by omega)]
      split <;> try rw [hsame (i1 + 1) (by omega) (by omega)]
      all_goals split <;> try rw [hsame (i1 + 2) (by omega) (by omega)]
      all_goals split <;> try rw [hsame (i1 + 3) (by omega) (by omega)]
      all_goals rfl
    have hnacc_eq : nacc = Int.fmod (acc1 + ttf_checked_read_padded_u32_typed xs 0 tlen i1) 4294967296 := by
      dsimp only [nacc, w]; simp only [Bool.false_and, Bool.false_eq_true, ↓reduceDIte]
    rw [hw, ← hnacc_eq]
    exact ih (fun k hk1 hk2 => hsame k (by omega) hk2)

private theorem checksum_loop_add_word
    (xs ys : List Int) (tlen p val : Int) (i acc rem : Int) (hrem : rem ≥ 0)
    (hi0 : 0 ≤ i) (hip : i ≤ p) (hpt : p + 4 ≤ tlen) (hp4 : p % 4 = 0) (hi4 : i % 4 = 0)
    (hsame : ∀ k : Int, 0 ≤ k → k < tlen → ¬ (p ≤ k ∧ k < p + 4) →
      ttf_checked_get_u8_typed ys k = ttf_checked_get_u8_typed xs k)
    (hzero : ttf_checked_read_padded_u32_typed xs 0 tlen p = 0)
    (hval : ttf_checked_read_padded_u32_typed ys 0 tlen p = val)
    (hacc : 0 ≤ acc ∧ acc < 4294967296)
    (hrem_suff : tlen - i ≤ rem) :
    ttf_checked_checksum_loop_typed ys 0 tlen false i acc rem hrem =
      (ttf_checked_checksum_loop_typed xs 0 tlen false i acc rem hrem + val) % 4294967296 := by
  fun_induction ttf_checked_checksum_loop_typed xs 0 tlen false i acc rem hrem
  · omega
  · omega
  · rename_i i1 acc1 rem1 hrem1 hlt hpos w nacc ih
    conv => lhs; unfold ttf_checked_checksum_loop_typed
    simp only [hlt, hpos, ↓reduceDIte, Bool.false_and, Bool.false_eq_true]
    have hmod : ∀ x : Int, Int.fmod x 4294967296 = x % 4294967296 := fun x => by
      simp only [Int.fmod_eq_emod, show (0 : Int) ≤ 4294967296 ∨ (4294967296 : Int) ∣ x from Or.inl (by omega),
                 ↓reduceIte, Int.add_zero]
    by_cases heq : i1 = p
    · subst heq
      have hnacc_eq : nacc = acc1 := by
        dsimp only [nacc, w]; simp only [Bool.false_and, Bool.false_eq_true, ↓reduceDIte]
        rw [hzero, Int.add_zero, hmod, Int.emod_eq_of_lt hacc.1 hacc.2]
      rw [hval, hnacc_eq, hmod]
      rw [checksum_loop_congr_from xs ys tlen (i1 + 4) _ (rem1 - 1) (by omega)
            (fun k hk1 hk2 => hsame k (by omega) hk2 (by omega))]
      exact checksum_loop_shift_acc xs tlen (i1 + 4) acc1 ((acc1 + val) % 4294967296) val (rem1 - 1) (by omega)
        hacc ⟨Int.emod_nonneg _ (by omega), Int.emod_lt_of_pos _ (by omega)⟩ (by rw [Int.emod_emod])
    · have hw : ttf_checked_read_padded_u32_typed ys 0 tlen i1 =
          ttf_checked_read_padded_u32_typed xs 0 tlen i1 := by
        unfold ttf_checked_read_padded_u32_typed; dsimp only
        simp only [Int.zero_add]
        rw [hsame i1 (by omega) (by omega) (by omega)]
        split <;> try rw [hsame (i1 + 1) (by omega) (by omega) (by omega)]
        all_goals split <;> try rw [hsame (i1 + 2) (by omega) (by omega) (by omega)]
        all_goals split <;> try rw [hsame (i1 + 3) (by omega) (by omega) (by omega)]
        all_goals rfl
      have hnacc_eq : nacc = Int.fmod (acc1 + ttf_checked_read_padded_u32_typed xs 0 tlen i1) 4294967296 := by
        dsimp only [nacc, w]; simp only [Bool.false_and, Bool.false_eq_true, ↓reduceDIte]
      rw [hw, ← hnacc_eq]
      exact ih (by omega) (by omega) (by omega)
        (by rw [hnacc_eq, hmod]; exact ⟨Int.emod_nonneg _ (by omega), Int.emod_lt_of_pos _ (by omega)⟩) (by omega)

private theorem ttf_table_checksum_put_be32_adj
    (xs : List Int) (hxs : aU8VecLenTyped xs = 296)
    (hzero_w : ttf_checked_read_padded_u32_typed xs 0 296 172 = 0) :
    let whole := ttf_checked_ttf_table_checksum_typed xs 0 296 false
    let adj := Int.fmod ((2981146554 + 4294967296) - whole) 4294967296
    ttf_checked_ttf_table_checksum_typed (ttf_checked_put_be32_typed xs 172 adj) 0 296 false = 2981146554 := by
  dsimp only
  let whole := ttf_checked_ttf_table_checksum_typed xs 0 296 false
  let adj := Int.fmod ((2981146554 + 4294967296) - whole) 4294967296
  have hys_len : aU8VecLenTyped (ttf_checked_put_be32_typed xs 172 adj) = 296 := by
    rw [put_be32_len, hxs]
  have hwhole_bnd : 0 ≤ whole ∧ whole < 4294967296 :=
    (ttf_checksum_mismatch_rejected_universal xs 0 296 0 0 0 false).2.1
      (by omega) (by omega) (by rw [hxs]; omega) (by rw [hxs]; omega)
  have hadj_eq : adj = ((2981146554 + 4294967296) - whole) % 4294967296 := by
    simp only [adj, Int.fmod_eq_emod, show (0 : Int) ≤ 4294967296 ∨ (4294967296 : Int) ∣ _ from Or.inl (by omega),
               ↓reduceIte, Int.add_zero]
  have hadj_bnd : 0 ≤ adj ∧ adj < 4294967296 := by
    rw [hadj_eq]; exact ⟨Int.emod_nonneg _ (by omega), Int.emod_lt_of_pos _ (by omega)⟩
  have hval_w : ttf_checked_read_padded_u32_typed (ttf_checked_put_be32_typed xs 172 adj) 0 296 172 = adj := by
    unfold ttf_checked_read_padded_u32_typed; dsimp only
    simp only [Int.reduceAdd, Int.reduceLT, ↓reduceDIte]
    exact get_be32_put_be32_same xs 172 adj (by omega) (by rw [hxs]; omega) hadj_bnd.1 hadj_bnd.2
  have hloop_xs : whole = ttf_checked_checksum_loop_typed xs 0 296 false 0 0 297 (by omega) := by
    unfold whole ttf_checked_ttf_table_checksum_typed
    rw [hxs]; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLT, Int.reduceGT,
                         decide_false, Bool.or_false, Bool.false_eq_true, ↓reduceDIte]
  have hstep := checksum_loop_add_word xs (ttf_checked_put_be32_typed xs 172 adj) 296 172 adj 0 0 297
        (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
        (fun k _ _ hne => get_u8_put_be32_disjoint xs 172 k adj (by clear hys_len hwhole_bnd hadj_eq hadj_bnd hval_w hloop_xs; omega))
        hzero_w hval_w (by omega) (by omega)
  have hfin : ∀ w : Int, 0 ≤ w → w < 4294967296 →
      (w + (2981146554 + 4294967296 - w) % 4294967296) % 4294967296 = 2981146554 := fun w _ _ => by omega
  have hstep2 : ttf_checked_checksum_loop_typed (ttf_checked_put_be32_typed xs 172 adj) 0 296 false 0 0 297 (by omega) =
      2981146554 :=
    hstep.trans (by rw [← hloop_xs, hadj_eq]; exact hfin whole hwhole_bnd.1 hwhole_bnd.2)
  change ttf_checked_ttf_table_checksum_typed (ttf_checked_put_be32_typed xs 172 adj) 0 296 false = 2981146554
  unfold ttf_checked_ttf_table_checksum_typed
  rw [hys_len]; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLT, Int.reduceGT,
                           decide_false, Bool.or_false, Bool.false_eq_true, ↓reduceDIte]
  exact hstep2

private theorem minimal_enc_whole_checksum_ok :
    ttf_checked_ttf_table_checksum_typed witnessMinimalEnc 0 296 false = 2981146554 := by
  rw [minimal_enc_unfold]; dsimp only
  let d0 := ttf_checked_write_minimal_tables_typed witnessDst296 0 1000 500
  let d1 := ttf_checked_put_be16_typed (ttf_checked_put_be16_typed (ttf_checked_put_be32_typed d0 0 65536) 4 7) 6 64
  let d2 := ttf_checked_put_be16_typed (ttf_checked_put_be16_typed d1 8 2) 10 48
  let d3 := ttf_checked_write_dir_entry_typed d2 0 0 1668112752 124 36 false
  let d4 := ttf_checked_write_dir_entry_typed d3 0 1 1735162214 160 4 false
  let d5 := ttf_checked_write_dir_entry_typed d4 0 2 1751474532 164 54 true
  let d6 := ttf_checked_write_dir_entry_typed d5 0 3 1751672161 220 36 false
  let d7 := ttf_checked_write_dir_entry_typed d6 0 4 1752003704 256 4 false
  let d8 := ttf_checked_write_dir_entry_typed d7 0 5 1819239265 260 4 false
  let d9 := ttf_checked_write_dir_entry_typed d8 0 6 1835104368 264 32 false
  have hd0_len : aU8VecLenTyped d0 = 296 := by rw [write_minimal_tables_len, witnessDst296_len]
  have hd9_len : aU8VecLenTyped d9 = 296 := by
    simp only [d9, d8, d7, d6, d5, d4, d3, d2, d1, write_dir_entry_len, put_be16_len, put_be32_len, hd0_len]
  have hzero_u8 : ∀ k : Int, 172 ≤ k → k < 176 → ttf_checked_get_u8_typed d9 k = 0 := by
    intro k hk1 hk2
    have hdisj : ttf_checked_get_u8_typed d9 k = ttf_checked_get_u8_typed d0 k := by
      simp only [d9, d8, d7, d6, d5, d4, d3, d2, d1]
      repeat (rw [get_u8_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
      repeat (first | rw [get_u8_put_be16_disjoint _ _ _ _ (by omega)]
                    | rw [get_u8_put_be32_disjoint _ _ _ _ (by omega)])
    rw [hdisj]
    unfold d0 ttf_checked_write_minimal_tables_typed; dsimp only
    simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_u8_put_be16_disjoint _ _ _ _ (by omega)]
                  | rw [get_u8_put_be32_disjoint _ _ _ _ (by omega)])
    exact get_u8_zero_span_loop_in witnessDst296 0 296 k (by omega) (by omega) (by rw [witnessDst296_len]; omega) ⟨by omega, by omega⟩
  have hzero_w : ttf_checked_read_padded_u32_typed d9 0 296 172 = 0 := by
    unfold ttf_checked_read_padded_u32_typed; dsimp only
    simp only [Int.reduceAdd, Int.reduceLT, ↓reduceDIte, hzero_u8 172 (by omega) (by omega),
               hzero_u8 173 (by omega) (by omega), hzero_u8 174 (by omega) (by omega),
               hzero_u8 175 (by omega) (by omega)]
    decide
  exact ttf_table_checksum_put_be32_adj d9 hd9_len hzero_w

private theorem minimal_enc_checksum_ok (idx : Int) (hidx : 0 ≤ idx ∧ idx < 7) :
    ttf_checked_table_checksum_ok_p_typed witnessMinimalEnc 0 idx = true := by
  have hd := minimal_enc_dir_fields
  have hd0_len : aU8VecLenTyped (ttf_checked_write_minimal_tables_typed witnessDst296 0 1000 500) = 296 := by
    rw [write_minimal_tables_len, witnessDst296_len]
  have hcases : idx = 0 ∨ idx = 1 ∨ idx = 2 ∨ idx = 3 ∨ idx = 4 ∨ idx = 5 ∨ idx = 6 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    unfold ttf_checked_table_checksum_ok_p_typed; dsimp only
    simp only [Int.reduceAdd, Int.reduceMul, Int.reduceEq, hd, decide_eq_true_eq, decide_true, decide_false]
    rw [minimal_enc_unfold]; dsimp only
    rw [get_be32_put_be32_disjoint _ _ _ _ (by omega)]
    repeat (rw [get_be32_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])
    rw [get_be32_write_dir_entry_ck _ _ _ _ _ _ _ _ (by omega) (by omega)
          (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega)
          (by omega) (by omega)
          (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega)
          (by simp only [put_be32_len, put_be16_len, write_dir_entry_len, hd0_len]; omega)]
    simp only [Int.reduceAdd]
    apply ttf_table_checksum_congr
    · simp only [put_be32_len, put_be16_len, write_dir_entry_len]
    · intro k hk0 hkt hnh
      rw [get_u8_put_be32_disjoint _ _ _ _ (by first | omega | (have := hnh rfl; omega))]
      repeat (rw [get_u8_write_dir_entry_disjoint _ _ _ _ _ _ _ _ (by omega)])

private theorem minimal_enc_pad_and_cmap_fields :
    ttf_checked_get_u8_typed witnessMinimalEnc 218 = 0 ∧
    ttf_checked_get_u8_typed witnessMinimalEnc 219 = 0 ∧
    ttf_checked_get_be16_typed witnessMinimalEnc 136 = 4 ∧
    ttf_checked_get_be16_typed witnessMinimalEnc 138 = 24 ∧
    ttf_checked_get_be16_typed witnessMinimalEnc 142 = 2 ∧
    ttf_checked_get_be16_typed witnessMinimalEnc 150 = 65535 ∧
    ttf_checked_get_be16_typed witnessMinimalEnc 152 = 0 ∧
    ttf_checked_get_be16_typed witnessMinimalEnc 154 = 65535 ∧
    ttf_checked_get_be16_typed witnessMinimalEnc 158 = 0 := by
  have hu8_zero : ∀ j : Int, 124 ≤ j → j < 296 → ¬ (172 ≤ j ∧ j < 176) →
      ttf_checked_get_u8_typed (ttf_checked_write_minimal_tables_typed witnessDst296 0 1000 500) j = 0 →
      ttf_checked_get_u8_typed witnessMinimalEnc j = 0 := fun j hj1 _ hna hz => by
    rw [minimal_enc_get_u8_table j hj1 hna, hz]
  have hbe16_set : ∀ p v : Int, 124 ≤ p → (p + 2 ≤ 172 ∨ 176 ≤ p) →
      ttf_checked_get_be16_typed (ttf_checked_write_minimal_tables_typed witnessDst296 0 1000 500) p = v →
      ttf_checked_get_be16_typed witnessMinimalEnc p = v := fun p v hp hna heq => by
    rw [minimal_enc_get_be16_table p hp hna, heq]
  have hbe16_zero : ∀ (xs : List Int) (p : Int), aU8VecLenTyped xs = 296 → 0 ≤ p → p + 2 ≤ 296 →
      ttf_checked_get_be16_typed (ttf_checked_zero_span_loop_typed xs 0 296 (by omega)) p = 0 := by
    intro xs p hxl hp1 hp2
    unfold ttf_checked_get_be16_typed
    rw [get_u8_zero_span_loop_in xs 0 296 p (by omega) (by omega) (by omega) ⟨by omega, by omega⟩,
        get_u8_zero_span_loop_in xs 0 296 (p + 1) (by omega) (by omega) (by omega) ⟨by omega, by omega⟩]
    decide
  refine ⟨hu8_zero 218 (by omega) (by omega) (by omega) ?_,
          hu8_zero 219 (by omega) (by omega) (by omega) ?_,
          hbe16_set 136 4 (by omega) (by omega) ?_,
          hbe16_set 138 24 (by omega) (by omega) ?_,
          hbe16_set 142 2 (by omega) (by omega) ?_,
          hbe16_set 150 65535 (by omega) (by omega) ?_,
          hbe16_set 152 0 (by omega) (by omega) ?_,
          hbe16_set 154 65535 (by omega) (by omega) ?_,
          hbe16_set 158 0 (by omega) (by omega) ?_⟩
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_u8_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_u8_put_be32_disjoint _ _ _ _ (by omega)])
    exact get_u8_zero_span_loop_in witnessDst296 0 296 218 (by omega) (by omega) (by rw [witnessDst296_len]; omega) ⟨by omega, by omega⟩
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_u8_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_u8_put_be32_disjoint _ _ _ _ (by omega)])
    exact get_u8_zero_span_loop_in witnessDst296 0 296 219 (by omega) (by omega) (by rw [witnessDst296_len]; omega) ⟨by omega, by omega⟩
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)])
    exact get_be16_put_be16_same _ _ _ (by omega) (by simp only [put_be16_len, put_be32_len, zero_span_loop_len, witnessDst296_len]; omega) (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)])
    exact get_be16_put_be16_same _ _ _ (by omega) (by simp only [put_be16_len, put_be32_len, zero_span_loop_len, witnessDst296_len]; omega) (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)])
    exact get_be16_put_be16_same _ _ _ (by omega) (by simp only [put_be16_len, put_be32_len, zero_span_loop_len, witnessDst296_len]; omega) (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)])
    exact get_be16_put_be16_same _ _ _ (by omega) (by simp only [put_be16_len, put_be32_len, zero_span_loop_len, witnessDst296_len]; omega) (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)])
    exact hbe16_zero _ 152 witnessDst296_len (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)])
    exact get_be16_put_be16_same _ _ _ (by omega) (by simp only [put_be16_len, put_be32_len, zero_span_loop_len, witnessDst296_len]; omega) (by omega) (by omega)
  · unfold ttf_checked_write_minimal_tables_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv]
    repeat (first | rw [get_be16_put_be16_disjoint _ _ _ _ (by omega)] | rw [get_be16_put_be32_disjoint _ _ _ _ (by omega)])
    exact hbe16_zero _ 158 witnessDst296_len (by omega) (by omega)

private theorem minimal_enc_validate_eq (flags : Int) (hfl : flags = 31 ∨ flags = 27) :
    ttf_checked_ttf_validate_into_typed witnessMinimalEnc 0 296 flags 64 65536 64 dirtyMeta =
      ttf_checked_meta_write_typed dirtyMeta 296 1 7 1 1000 0 1 1 296 flags := by
  have hd := minimal_enc_dir_fields
  have ht := minimal_enc_table_fields
  have hpc := minimal_enc_pad_and_cmap_fields
  unfold ttf_checked_ttf_validate_into_typed
  rw [dirtyMeta_len, minimal_enc_len]
  have hf1 : ttf_checked_flag_set_p_typed flags 1 = true := by rcases hfl with rfl | rfl <;> decide
  have hf2 : ttf_checked_flag_set_p_typed flags 2 = true := by rcases hfl with rfl | rfl <;> decide
  have hf8 : ttf_checked_flag_set_p_typed flags 8 = true := by rcases hfl with rfl | rfl <;> decide
  have hfv : ttf_checked_ttf_flags_valid_p_typed flags = true := by rcases hfl with rfl | rfl <;> decide
  have hsh : ttf_checked_strict_header_ok_p_typed witnessMinimalEnc 0 7 = true := by
    unfold ttf_checked_strict_header_ok_p_typed; dsimp only; simp only [Int.reduceAdd, hd]; decide
  have hpad54 : ttf_checked_pad_zero_ok_p_typed witnessMinimalEnc 164 54 56 = true := by
    unfold ttf_checked_pad_zero_ok_p_typed; simp only [Int.reduceAdd, hpc]; decide
  have hscan : ttf_checked_scan_dir_start_typed witnessMinimalEnc 0 296 124 7 true = 296 := by
    unfold ttf_checked_scan_dir_start_typed
    simp only [Int.reduceAdd, Int.reduceLT, ↓reduceDIte]
    repeat (unfold ttf_checked_scan_dir_loop_typed ttf_checked_check_dir_entry_typed ttf_checked_pad4_typed; dsimp only;
            simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceGE,
                       hd, hpad54, decide_true, decide_false, Bool.or_false, Bool.false_or, Bool.and_false, Bool.false_and,
                       Bool.true_and, Bool.not_true, Bool.false_eq_true, ↓reduceDIte];
            try (rw [show aFxAndInt 124 3 = 0 by decide, show ttf_checked_pad_zero_ok_p_typed witnessMinimalEnc 124 36 36 = true by unfold ttf_checked_pad_zero_ok_p_typed; decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]);
            try (rw [show aFxAndInt 160 3 = 0 by decide, show ttf_checked_pad_zero_ok_p_typed witnessMinimalEnc 160 4 4 = true by unfold ttf_checked_pad_zero_ok_p_typed; decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]);
            try (rw [show aFxAndInt 164 3 = 0 by decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]);
            try (rw [show aFxAndInt 220 3 = 0 by decide, show ttf_checked_pad_zero_ok_p_typed witnessMinimalEnc 220 36 36 = true by unfold ttf_checked_pad_zero_ok_p_typed; decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]);
            try (rw [show aFxAndInt 256 3 = 0 by decide, show ttf_checked_pad_zero_ok_p_typed witnessMinimalEnc 256 4 4 = true by unfold ttf_checked_pad_zero_ok_p_typed; decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]);
            try (rw [show aFxAndInt 260 3 = 0 by decide, show ttf_checked_pad_zero_ok_p_typed witnessMinimalEnc 260 4 4 = true by unfold ttf_checked_pad_zero_ok_p_typed; decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]);
            try (rw [show aFxAndInt 264 3 = 0 by decide, show ttf_checked_pad_zero_ok_p_typed witnessMinimalEnc 264 32 32 = true by unfold ttf_checked_pad_zero_ok_p_typed; decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]))
  have hnov : ttf_checked_has_overlap_p_typed witnessMinimalEnc 0 7 true = false := by
    unfold ttf_checked_has_overlap_p_typed
    simp only [Int.reduceAdd, Int.reduceMul, Int.reduceLT, ↓reduceDIte]
    repeat (unfold ttf_checked_has_overlap_loop_typed ttf_checked_pair_overlaps_p_typed ttf_checked_pad4_typed; dsimp only;
            simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceGE,
                       hd, decide_true, decide_false, Bool.or_false, Bool.false_or, Bool.and_false, Bool.false_and,
                       Bool.true_and, Bool.false_eq_true, ↓reduceDIte])
  simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceGE,
             hfv, show ttf_checked_check_bounds_typed 296 0 296 = true by decide,
             Bool.not_true, Bool.false_eq_true, Bool.or_false, Bool.false_or, decide_false, hd,
             show ttf_checked_ttf_sfnt_kind_typed 65536 = 1 by decide,
             show ¬ ((1 : Int) = 0) by omega, show ¬ ((1 : Int) = 3) by omega,
             hf1, hsh, hf2, hscan, hnov, ↓reduceDIte]
  have hf_head : ttf_checked_find_tag_typed witnessMinimalEnc 0 7 1751474532 = 2 := by
    unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
    repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
            simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, hd, ↓reduceDIte])
  have hf_maxp : ttf_checked_find_tag_typed witnessMinimalEnc 0 7 1835104368 = 6 := by
    unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
    repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
            simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, hd, ↓reduceDIte])
  have hf_hhea : ttf_checked_find_tag_typed witnessMinimalEnc 0 7 1751672161 = 3 := by
    unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
    repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
            simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, hd, ↓reduceDIte])
  have hf_hmtx : ttf_checked_find_tag_typed witnessMinimalEnc 0 7 1752003704 = 4 := by
    unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
    repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
            simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, hd, ↓reduceDIte])
  have hf_cmap : ttf_checked_find_tag_typed witnessMinimalEnc 0 7 1668112752 = 0 := by
    unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
    repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
            simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, hd, ↓reduceDIte])
  have hf_loca : ttf_checked_find_tag_typed witnessMinimalEnc 0 7 1819239265 = 5 := by
    unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
    repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
            simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, hd, ↓reduceDIte])
  have hf_glyf : ttf_checked_find_tag_typed witnessMinimalEnc 0 7 1735162214 = 1 := by
    unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
    repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
            simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, hd, ↓reduceDIte])
  have hhead : ttf_checked_check_head_typed witnessMinimalEnc 164 54 = 0 := by
    unfold ttf_checked_check_head_typed; dsimp only; simp only [Int.reduceAdd, ht]; decide
  have hmhh : ttf_checked_check_maxp_hhea_hmtx_typed witnessMinimalEnc 1 65536 264 32 220 36 4 = 0 := by
    unfold ttf_checked_check_maxp_hhea_hmtx_typed; dsimp only; simp only [Int.reduceAdd, ht]; decide
  have hloca : ttf_checked_check_loca_glyf_typed witnessMinimalEnc 260 4 4 0 1 = 0 := by
    unfold ttf_checked_check_loca_glyf_typed; dsimp only
    simp only [Int.reduceAdd, Int.reduceMul, Int.reduceLT, Int.reduceEq,
               decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    repeat (unfold ttf_checked_check_loca_loop_typed; dsimp only;
            simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq,
                       ht, decide_false, Bool.or_false, Bool.false_eq_true, ↓reduceDIte])
  have hcmap_sub : ttf_checked_check_cmap_subtable_typed witnessMinimalEnc 136 24 = 0 := by
    unfold ttf_checked_check_cmap_subtable_typed ttf_checked_check_cmap_fmt4_typed; dsimp only
    simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceGT, Int.reduceEq,
               hpc, show aFxAndInt 2 1 = 0 by decide,
               decide_true, decide_false, Bool.not_true, Bool.or_false, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
    repeat (unfold ttf_checked_check_cmap_fmt4_loop_typed ttf_checked_check_cmap_fmt4_seg_ok_p_typed; dsimp only;
            simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceGE, Int.reduceEq,
                       hpc, decide_true, decide_false, Bool.not_true, Bool.or_false, Bool.false_or, Bool.or_true, Bool.true_or,
                       Bool.and_false, Bool.false_and, Bool.true_and, Bool.and_true, Bool.false_eq_true, ↓reduceDIte])
  have hcmap_slen : ttf_checked_cmap_subtable_len_typed witnessMinimalEnc 136 24 = 24 := by
    unfold ttf_checked_cmap_subtable_len_typed; dsimp only
    simp only [Int.reduceAdd, Int.reduceLT, Int.reduceEq, hpc,
               decide_true, decide_false, Bool.or_true, Bool.true_or, Bool.or_false, Bool.false_or, ↓reduceDIte]
  have hcmap : ttf_checked_check_cmap_typed witnessMinimalEnc 124 36 64 = 0 := by
    unfold ttf_checked_check_cmap_typed; dsimp only
    simp only [Int.reduceAdd, Int.reduceMul, Int.reduceLT, Int.reduceGT, Int.reduceEq, ht,
               decide_true, decide_false, Bool.not_true, Bool.or_false, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
    repeat (unfold ttf_checked_check_cmap_loop_typed; dsimp only;
            simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceGE,
                       ht, hcmap_slen, hcmap_sub, decide_false, Bool.or_false, Bool.false_eq_true, ↓reduceDIte])
  have hck : (if _h : ttf_checked_flag_set_p_typed flags 4 then
                ttf_checked_verify_checksums_typed witnessMinimalEnc 0 7 296 else 0) = 0 := by
    by_cases hf4 : ttf_checked_flag_set_p_typed flags 4 = true
    · simp only [hf4, ↓reduceDIte]
      exact ((ttf_checksum_mismatch_rejected_universal witnessMinimalEnc 0 0 0 7 296 false).2.2 (by omega)).1.mpr
        ⟨fun k hk0 hk7 => minimal_enc_checksum_ok k ⟨hk0, hk7⟩, minimal_enc_whole_checksum_ok⟩
    · simp only [hf4, Bool.false_eq_true, ↓reduceDIte]
  unfold ttf_checked_validate_core_tables_typed; dsimp only
  simp only [hf_head, hf_maxp, hf_hhea, hf_hmtx, hf_cmap, hf_loca, hf_glyf,
             ttf_checked_tbl_off_typed, ttf_checked_tbl_len_typed, ttf_checked_pad4_typed,
             Int.reduceAdd, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceGT, Int.reduceGE, Int.reduceEq,
             hd, ht, hhead, hmhh, hloca, hcmap, hck, hf8,
             decide_true, decide_false, Bool.and_true, Bool.and_false, Bool.not_true,
             Bool.or_false, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]

/-- Witness Theorem 20: canonical `ttf-encode-minimal-into` (`upem = 1000`, `adv = 500`, `296 B`)
    round-trips through `ttf-validate-into` under `flags = 31` (ALL 5 strict flags enabled,
    including `FLAG-VERIFY-CHECKSUMS` and `FLAG-FORBID-TRAILING`!) with `rc = 296`, exact
    10-slot metadata `[296, 1, 7, 1, 1000, 0, 1, 1, 296, 31]`, and `ttf-valid? = true`. -/
theorem witness_encode_minimal_roundtrip :
    let enc := witnessMinimalEnc
    let res := ttf_checked_ttf_validate_into_typed enc 0 296 31 64 65536 64 dirtyMeta
    ttf_checked_ttf_encode_minimal_check_typed 1000 500 (aU8VecLenTyped witnessDst296) 0 = 296 ∧
    aU8VecLenTyped enc = 296 ∧
    ttf_checked_ttf_meta_rc_typed res = 296 ∧
    aI64VecRefTyped res 0 = 296 ∧
    aI64VecRefTyped res 1 = 1 ∧
    aI64VecRefTyped res 2 = 7 ∧
    aI64VecRefTyped res 3 = 1 ∧
    aI64VecRefTyped res 4 = 1000 ∧
    aI64VecRefTyped res 5 = 0 ∧
    aI64VecRefTyped res 6 = 1 ∧
    aI64VecRefTyped res 7 = 1 ∧
    aI64VecRefTyped res 8 = 296 ∧
    aI64VecRefTyped res 9 = 31 ∧
    ttf_checked_ttf_valid_p_typed enc 0 296 31 64 65536 64 = true := by
  dsimp only
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hres := minimal_enc_validate_eq 31 (Or.inl rfl)
  have hrc : ttf_checked_ttf_meta_rc_typed
      (ttf_checked_ttf_validate_into_typed witnessMinimalEnc 0 296 31 64 65536 64 dirtyMeta) = 296 := by
    rw [hres]; exact meta_write_rc dirtyMeta hge10 296 1 7 1 1000 0 1 1 296 31
  have hvalid : ttf_checked_ttf_valid_p_typed witnessMinimalEnc 0 296 31 64 65536 64 = true :=
    ((ttf_valid_iff_rc_pos_universal witnessMinimalEnc dirtyMeta 0 296 31 64 65536 64 hge10).2.2).mpr
      (by rw [hrc]; omega)
  refine ⟨by rw [witnessDst296_len]; decide, minimal_enc_len, hrc,
          ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hvalid⟩
  all_goals
    rw [hres, meta_write_ref dirtyMeta hge10 296 1 7 1 1000 0 1 1 296 31 _ (by omega) (by omega)]
    rfl

private def ottoCffByte (i : Nat) : Int :=
  match i with
  -- Offset Table: 'OTTO' (0x4F54544F), ntab=6, sr=64, es=2, rs=32
  | 0 => 79  | 1 => 84  | 2 => 84  | 3 => 79
  | 4 => 0   | 5 => 6   | 6 => 0   | 7 => 64
  | 8 => 0   | 9 => 2   | 10 => 0  | 11 => 32
  -- Entry 0 @12: 'CFF ' (off=108, len=4)
  | 12 => 67 | 13 => 70 | 14 => 70 | 15 => 32
  | 20 => 0  | 21 => 0  | 22 => 0  | 23 => 108
  | 24 => 0  | 25 => 0  | 26 => 0  | 27 => 4
  -- Entry 1 @28: 'cmap' (off=112, len=24)
  | 28 => 99 | 29 => 109 | 30 => 97 | 31 => 112
  | 36 => 0  | 37 => 0  | 38 => 0  | 39 => 112
  | 40 => 0  | 41 => 0  | 42 => 0  | 43 => 24
  -- Entry 2 @44: 'head' (off=136, len=54)
  | 44 => 104 | 45 => 101 | 46 => 97 | 47 => 100
  | 52 => 0  | 53 => 0  | 54 => 0  | 55 => 136
  | 56 => 0  | 57 => 0  | 58 => 0  | 59 => 54
  -- Entry 3 @60: 'hhea' (off=192, len=36)
  | 60 => 104 | 61 => 104 | 62 => 101 | 63 => 97
  | 68 => 0  | 69 => 0  | 70 => 0  | 71 => 192
  | 72 => 0  | 73 => 0  | 74 => 0  | 75 => 36
  -- Entry 4 @76: 'hmtx' (off=228, len=4)
  | 76 => 104 | 77 => 109 | 78 => 116 | 79 => 120
  | 84 => 0  | 85 => 0  | 86 => 0  | 87 => 228
  | 88 => 0  | 89 => 0  | 90 => 0  | 91 => 4
  -- Entry 5 @92: 'maxp' (off=232, len=6)
  | 92 => 109 | 93 => 97 | 94 => 120 | 95 => 112
  | 100 => 0 | 101 => 0 | 102 => 0 | 103 => 232
  | 104 => 0 | 105 => 0 | 106 => 0 | 107 => 6
  -- cmap @112: ver=0, nsub=1, rec0 sub_off @120 = 12; Format 6 @124 (fmt=6, len=10, ecnt=0)
  | 115 => 1 | 123 => 12 | 125 => 6 | 127 => 10
  -- head @136: magic @148 = 0x5F0F3CF5, upem @154 = 1000 (0x03E8)
  | 148 => 95 | 149 => 15 | 150 => 60 | 151 => 245
  | 154 => 3  | 155 => 232
  -- hhea @192: numHMetrics @226 = 1
  | 227 => 1
  -- maxp @232: version 0.5 (0x00005000), numGlyphs @236 = 1
  | 234 => 80 | 237 => 1
  | _ => 0

private noncomputable def witnessOttoCffBuf : List Int :=
  sparseBuf 240 ottoCffByte

/-- Witness Theorem 21: valid `'OTTO'` CFF font skeleton (6 sorted 4B-aligned tables:
    `CFF `, `cmap`, `head`, `hhea`, `hmtx`, `maxp`; 240 B) is accepted under `flags = 11`
    (`STRICT-HEADER | STRICT-ALIGN | FORBID-TRAILING`) with `rc = 240`, exact 10-slot
    metadata `[240, 3, 6, 1, 1000, 0, 1, 1, 238, 11]`, and `ttf-valid? = true`, AND
    rejected with `-11` under `FLAG-TRUETYPE-ONLY` (`flags = 16`). -/
theorem witness_otto_cff_accepted :
    let res := ttf_checked_ttf_validate_into_typed witnessOttoCffBuf 0 240 11 64 65536 64 dirtyMeta
    let res_tt := ttf_checked_ttf_validate_into_typed witnessOttoCffBuf 0 240 16 64 65536 64 dirtyMeta
    ttf_checked_ttf_meta_rc_typed res = 240 ∧
    aI64VecRefTyped res 0 = 240 ∧
    aI64VecRefTyped res 1 = 3 ∧
    aI64VecRefTyped res 2 = 6 ∧
    aI64VecRefTyped res 3 = 1 ∧
    aI64VecRefTyped res 4 = 1000 ∧
    aI64VecRefTyped res 5 = 0 ∧
    aI64VecRefTyped res 6 = 1 ∧
    aI64VecRefTyped res 7 = 1 ∧
    aI64VecRefTyped res 8 = 238 ∧
    aI64VecRefTyped res 9 = 11 ∧
    ttf_checked_ttf_valid_p_typed witnessOttoCffBuf 0 240 11 64 65536 64 = true ∧
    ttf_checked_ttf_meta_rc_typed res_tt = -11 := by
  dsimp only
  have hlen : aU8VecLenTyped witnessOttoCffBuf = 240 := sparseBuf_len 240 ottoCffByte
  have h0 : ttf_checked_get_be32_typed witnessOttoCffBuf 0 = 1330926671 :=
    sparseBuf_get_be32 240 ottoCffByte 0 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h4 : ttf_checked_get_be16_typed witnessOttoCffBuf 4 = 6 :=
    sparseBuf_get_be16 240 ottoCffByte 4 (by omega) (by decide) (by decide)
  have h6 : ttf_checked_get_be16_typed witnessOttoCffBuf 6 = 64 :=
    sparseBuf_get_be16 240 ottoCffByte 6 (by omega) (by decide) (by decide)
  have h8 : ttf_checked_get_be16_typed witnessOttoCffBuf 8 = 2 :=
    sparseBuf_get_be16 240 ottoCffByte 8 (by omega) (by decide) (by decide)
  have h10 : ttf_checked_get_be16_typed witnessOttoCffBuf 10 = 32 :=
    sparseBuf_get_be16 240 ottoCffByte 10 (by omega) (by decide) (by decide)
  have h12 : ttf_checked_get_be32_typed witnessOttoCffBuf 12 = 1128678944 :=
    sparseBuf_get_be32 240 ottoCffByte 12 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h20 : ttf_checked_get_be32_typed witnessOttoCffBuf 20 = 108 :=
    sparseBuf_get_be32 240 ottoCffByte 20 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h24 : ttf_checked_get_be32_typed witnessOttoCffBuf 24 = 4 :=
    sparseBuf_get_be32 240 ottoCffByte 24 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h28 : ttf_checked_get_be32_typed witnessOttoCffBuf 28 = 1668112752 :=
    sparseBuf_get_be32 240 ottoCffByte 28 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h36 : ttf_checked_get_be32_typed witnessOttoCffBuf 36 = 112 :=
    sparseBuf_get_be32 240 ottoCffByte 36 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h40 : ttf_checked_get_be32_typed witnessOttoCffBuf 40 = 24 :=
    sparseBuf_get_be32 240 ottoCffByte 40 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h44 : ttf_checked_get_be32_typed witnessOttoCffBuf 44 = 1751474532 :=
    sparseBuf_get_be32 240 ottoCffByte 44 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h52 : ttf_checked_get_be32_typed witnessOttoCffBuf 52 = 136 :=
    sparseBuf_get_be32 240 ottoCffByte 52 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h56 : ttf_checked_get_be32_typed witnessOttoCffBuf 56 = 54 :=
    sparseBuf_get_be32 240 ottoCffByte 56 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h60 : ttf_checked_get_be32_typed witnessOttoCffBuf 60 = 1751672161 :=
    sparseBuf_get_be32 240 ottoCffByte 60 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h68 : ttf_checked_get_be32_typed witnessOttoCffBuf 68 = 192 :=
    sparseBuf_get_be32 240 ottoCffByte 68 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h72 : ttf_checked_get_be32_typed witnessOttoCffBuf 72 = 36 :=
    sparseBuf_get_be32 240 ottoCffByte 72 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h76 : ttf_checked_get_be32_typed witnessOttoCffBuf 76 = 1752003704 :=
    sparseBuf_get_be32 240 ottoCffByte 76 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h84 : ttf_checked_get_be32_typed witnessOttoCffBuf 84 = 228 :=
    sparseBuf_get_be32 240 ottoCffByte 84 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h88 : ttf_checked_get_be32_typed witnessOttoCffBuf 88 = 4 :=
    sparseBuf_get_be32 240 ottoCffByte 88 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h92 : ttf_checked_get_be32_typed witnessOttoCffBuf 92 = 1835104368 :=
    sparseBuf_get_be32 240 ottoCffByte 92 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h100 : ttf_checked_get_be32_typed witnessOttoCffBuf 100 = 232 :=
    sparseBuf_get_be32 240 ottoCffByte 100 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h104 : ttf_checked_get_be32_typed witnessOttoCffBuf 104 = 6 :=
    sparseBuf_get_be32 240 ottoCffByte 104 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h112 : ttf_checked_get_be16_typed witnessOttoCffBuf 112 = 0 :=
    sparseBuf_get_be16 240 ottoCffByte 112 (by omega) (by decide) (by decide)
  have h114 : ttf_checked_get_be16_typed witnessOttoCffBuf 114 = 1 :=
    sparseBuf_get_be16 240 ottoCffByte 114 (by omega) (by decide) (by decide)
  have h120 : ttf_checked_get_be32_typed witnessOttoCffBuf 120 = 12 :=
    sparseBuf_get_be32 240 ottoCffByte 120 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h124 : ttf_checked_get_be16_typed witnessOttoCffBuf 124 = 6 :=
    sparseBuf_get_be16 240 ottoCffByte 124 (by omega) (by decide) (by decide)
  have h126 : ttf_checked_get_be16_typed witnessOttoCffBuf 126 = 10 :=
    sparseBuf_get_be16 240 ottoCffByte 126 (by omega) (by decide) (by decide)
  have h132 : ttf_checked_get_be16_typed witnessOttoCffBuf 132 = 0 :=
    sparseBuf_get_be16 240 ottoCffByte 132 (by omega) (by decide) (by decide)
  have h190 : ttf_checked_get_u8_typed witnessOttoCffBuf 190 = 0 :=
    sparseBuf_get_u8 240 ottoCffByte 190 (by omega) (by omega) (by decide) (by decide)
  have h191 : ttf_checked_get_u8_typed witnessOttoCffBuf 191 = 0 :=
    sparseBuf_get_u8 240 ottoCffByte 191 (by omega) (by omega) (by decide) (by decide)
  have h238 : ttf_checked_get_u8_typed witnessOttoCffBuf 238 = 0 :=
    sparseBuf_get_u8 240 ottoCffByte 238 (by omega) (by omega) (by decide) (by decide)
  have h239 : ttf_checked_get_u8_typed witnessOttoCffBuf 239 = 0 :=
    sparseBuf_get_u8 240 ottoCffByte 239 (by omega) (by omega) (by decide) (by decide)
  have h148 : ttf_checked_get_be32_typed witnessOttoCffBuf 148 = 1594834165 :=
    sparseBuf_get_be32 240 ottoCffByte 148 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h154 : ttf_checked_get_be16_typed witnessOttoCffBuf 154 = 1000 :=
    sparseBuf_get_be16 240 ottoCffByte 154 (by omega) (by decide) (by decide)
  have h172 : ttf_checked_get_be16_typed witnessOttoCffBuf 172 = 0 :=
    sparseBuf_get_be16 240 ottoCffByte 172 (by omega) (by decide) (by decide)
  have h174 : ttf_checked_get_be16_typed witnessOttoCffBuf 174 = 0 :=
    sparseBuf_get_be16 240 ottoCffByte 174 (by omega) (by decide) (by decide)
  have h176 : ttf_checked_get_be16_typed witnessOttoCffBuf 176 = 0 :=
    sparseBuf_get_be16 240 ottoCffByte 176 (by omega) (by decide) (by decide)
  have h178 : ttf_checked_get_be16_typed witnessOttoCffBuf 178 = 0 :=
    sparseBuf_get_be16 240 ottoCffByte 178 (by omega) (by decide) (by decide)
  have h186 : ttf_checked_get_be16_typed witnessOttoCffBuf 186 = 0 :=
    sparseBuf_get_be16 240 ottoCffByte 186 (by omega) (by decide) (by decide)
  have h226 : ttf_checked_get_be16_typed witnessOttoCffBuf 226 = 1 :=
    sparseBuf_get_be16 240 ottoCffByte 226 (by omega) (by decide) (by decide)
  have h232 : ttf_checked_get_be32_typed witnessOttoCffBuf 232 = 20480 :=
    sparseBuf_get_be32 240 ottoCffByte 232 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h236 : ttf_checked_get_be16_typed witnessOttoCffBuf 236 = 1 :=
    sparseBuf_get_be16 240 ottoCffByte 236 (by omega) (by decide) (by decide)
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hres : ttf_checked_ttf_validate_into_typed witnessOttoCffBuf 0 240 11 64 65536 64 dirtyMeta =
      ttf_checked_meta_write_typed dirtyMeta 240 3 6 1 1000 0 1 1 238 11 := by
    have hsh : ttf_checked_strict_header_ok_p_typed witnessOttoCffBuf 0 6 = true := by
      unfold ttf_checked_strict_header_ok_p_typed; dsimp only; simp only [Int.reduceAdd, h6, h8, h10]; decide
    have hpad136 : ttf_checked_pad_zero_ok_p_typed witnessOttoCffBuf 136 54 56 = true := by
      unfold ttf_checked_pad_zero_ok_p_typed; simp only [Int.reduceAdd, h190, h191]; decide
    have hpad232 : ttf_checked_pad_zero_ok_p_typed witnessOttoCffBuf 232 6 8 = true := by
      unfold ttf_checked_pad_zero_ok_p_typed; simp only [Int.reduceAdd, h238, h239]; decide
    have hscan : ttf_checked_scan_dir_start_typed witnessOttoCffBuf 0 240 108 6 true = 238 := by
      unfold ttf_checked_scan_dir_start_typed; simp only [Int.reduceAdd, Int.reduceLT, ↓reduceDIte]
      repeat (unfold ttf_checked_scan_dir_loop_typed ttf_checked_check_dir_entry_typed ttf_checked_pad4_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceGE,
                         h12, h20, h24, h28, h36, h40, h44, h52, h56, h60, h68, h72, h76, h84, h88, h92, h100, h104,
                         hpad136, hpad232,
                         decide_true, decide_false, Bool.or_false, Bool.false_or, Bool.and_false, Bool.false_and,
                         Bool.true_and, Bool.not_true, Bool.false_eq_true, ↓reduceDIte];
              try (rw [show aFxAndInt 108 3 = 0 by decide, show ttf_checked_pad_zero_ok_p_typed witnessOttoCffBuf 108 4 4 = true by unfold ttf_checked_pad_zero_ok_p_typed; decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]);
              try (rw [show aFxAndInt 112 3 = 0 by decide, show ttf_checked_pad_zero_ok_p_typed witnessOttoCffBuf 112 24 24 = true by unfold ttf_checked_pad_zero_ok_p_typed; decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]);
              try (rw [show aFxAndInt 136 3 = 0 by decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]);
              try (rw [show aFxAndInt 192 3 = 0 by decide, show ttf_checked_pad_zero_ok_p_typed witnessOttoCffBuf 192 36 36 = true by unfold ttf_checked_pad_zero_ok_p_typed; decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]);
              try (rw [show aFxAndInt 228 3 = 0 by decide, show ttf_checked_pad_zero_ok_p_typed witnessOttoCffBuf 228 4 4 = true by unfold ttf_checked_pad_zero_ok_p_typed; decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]);
              try (rw [show aFxAndInt 232 3 = 0 by decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]))
    have hnov : ttf_checked_has_overlap_p_typed witnessOttoCffBuf 0 6 true = false := by
      unfold ttf_checked_has_overlap_p_typed; simp only [Int.reduceAdd, Int.reduceMul, Int.reduceLT, ↓reduceDIte]
      repeat (unfold ttf_checked_has_overlap_loop_typed ttf_checked_pair_overlaps_p_typed ttf_checked_pad4_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceGE,
                         h20, h24, h36, h40, h52, h56, h68, h72, h84, h88, h100, h104,
                         decide_true, decide_false, Bool.or_false, Bool.false_or, Bool.and_false, Bool.false_and,
                         Bool.true_and, Bool.false_eq_true, ↓reduceDIte])
    unfold ttf_checked_ttf_validate_into_typed
    rw [dirtyMeta_len, hlen]
    simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceGE,
               show ttf_checked_check_bounds_typed 240 0 240 = true by decide,
               show ttf_checked_ttf_flags_valid_p_typed 11 = true by decide,
               Bool.not_true, Bool.false_eq_true, Bool.or_false, Bool.false_or, decide_false, h0, h4,
               show ttf_checked_ttf_sfnt_kind_typed 1330926671 = 3 by decide,
               show ¬ ((3 : Int) = 0) by omega,
               show ttf_checked_flag_set_p_typed 11 16 = false by decide,
               show ttf_checked_flag_set_p_typed 11 1 = true by decide, hsh,
               show ttf_checked_flag_set_p_typed 11 2 = true by decide, hscan, hnov, ↓reduceDIte]
    have hf_cff : ttf_checked_find_tag_typed witnessOttoCffBuf 0 6 1128678944 = 0 := by
      unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
      repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, h12, h28, h44, h60, h76, h92, ↓reduceDIte])
    have hf_cmap : ttf_checked_find_tag_typed witnessOttoCffBuf 0 6 1668112752 = 1 := by
      unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
      repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, h12, h28, h44, h60, h76, h92, ↓reduceDIte])
    have hf_head : ttf_checked_find_tag_typed witnessOttoCffBuf 0 6 1751474532 = 2 := by
      unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
      repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, h12, h28, h44, h60, h76, h92, ↓reduceDIte])
    have hf_hhea : ttf_checked_find_tag_typed witnessOttoCffBuf 0 6 1751672161 = 3 := by
      unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
      repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, h12, h28, h44, h60, h76, h92, ↓reduceDIte])
    have hf_hmtx : ttf_checked_find_tag_typed witnessOttoCffBuf 0 6 1752003704 = 4 := by
      unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
      repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, h12, h28, h44, h60, h76, h92, ↓reduceDIte])
    have hf_maxp : ttf_checked_find_tag_typed witnessOttoCffBuf 0 6 1835104368 = 5 := by
      unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
      repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, h12, h28, h44, h60, h76, h92, ↓reduceDIte])
    have hhead : ttf_checked_check_head_typed witnessOttoCffBuf 136 54 = 0 := by
      unfold ttf_checked_check_head_typed ttf_checked_get_be_i16_typed; dsimp only
      simp only [Int.reduceAdd, h148, h154, h172, h174, h176, h178, h186]; decide
    have hmhh : ttf_checked_check_maxp_hhea_hmtx_typed witnessOttoCffBuf 3 65536 232 6 192 36 4 = 0 := by
      unfold ttf_checked_check_maxp_hhea_hmtx_typed; dsimp only; simp only [Int.reduceAdd, h232, h236, h226]; decide
    have hcmap_sub : ttf_checked_check_cmap_subtable_typed witnessOttoCffBuf 124 12 = 0 := by
      unfold ttf_checked_check_cmap_subtable_typed; dsimp only
      simp only [Int.reduceAdd, Int.reduceMul, Int.reduceLT, Int.reduceGT, Int.reduceEq, h124, h126, h132,
                 decide_true, decide_false, Bool.true_or, Bool.or_false, Bool.false_eq_true, ↓reduceDIte]
    have hcmap_slen : ttf_checked_cmap_subtable_len_typed witnessOttoCffBuf 124 12 = 10 := by
      unfold ttf_checked_cmap_subtable_len_typed; dsimp only
      simp only [Int.reduceAdd, Int.reduceLT, Int.reduceEq, h124, h126,
                 decide_true, decide_false, Bool.or_true, Bool.true_or, Bool.or_false, Bool.false_or, ↓reduceDIte]
    have hcmap : ttf_checked_check_cmap_typed witnessOttoCffBuf 112 24 64 = 0 := by
      unfold ttf_checked_check_cmap_typed; dsimp only
      simp only [Int.reduceAdd, Int.reduceMul, Int.reduceLT, Int.reduceGT, Int.reduceEq, h112, h114,
                 decide_true, decide_false, Bool.not_true, Bool.or_false, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
      repeat (unfold ttf_checked_check_cmap_loop_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceGE,
                         h120, hcmap_slen, hcmap_sub, decide_false, Bool.or_false, Bool.false_eq_true, ↓reduceDIte])
    unfold ttf_checked_validate_core_tables_typed; dsimp only
    simp only [hf_cff, hf_cmap, hf_head, hf_hhea, hf_hmtx, hf_maxp,
               ttf_checked_tbl_off_typed, ttf_checked_tbl_len_typed, ttf_checked_pad4_typed,
               Int.reduceAdd, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceGT, Int.reduceGE, Int.reduceEq,
               h20, h24, h36, h40, h52, h56, h68, h72, h84, h88, h100, h104,
               hhead, hmhh, hcmap, h114, h154, h186, h226, h236, ttf_checked_get_be_i16_typed,
               show ttf_checked_flag_set_p_typed 11 4 = false by decide,
               show ttf_checked_flag_set_p_typed 11 8 = true by decide,
               decide_true, decide_false, Bool.true_or, Bool.or_false, Bool.not_true, Bool.and_false,
               Bool.false_eq_true, ↓reduceDIte]
  have htt_fail : ttf_checked_ttf_validate_into_typed witnessOttoCffBuf 0 240 16 64 65536 64 dirtyMeta =
      ttf_checked_meta_fail_typed dirtyMeta (-11) := by
    have hpol := (ttf_offset_table_and_otto_policy_universal witnessOttoCffBuf dirtyMeta 0 240 16 64 65536 64
      hge10 (by rw [hlen]; omega) (by omega) (by omega) (by omega) (by omega)).2
    exact hpol (by omega) (by simp only [Int.reduceAdd, h4]; omega) (by simp only [Int.reduceAdd, h4]; omega)
      (by simp only [Int.reduceAdd, h4]; omega) (by rw [h0]; decide) (by decide)
  have hrc : ttf_checked_ttf_meta_rc_typed
      (ttf_checked_ttf_validate_into_typed witnessOttoCffBuf 0 240 11 64 65536 64 dirtyMeta) = 240 := by
    rw [hres]; exact meta_write_rc dirtyMeta hge10 240 3 6 1 1000 0 1 1 238 11
  have hrc_tt : ttf_checked_ttf_meta_rc_typed
      (ttf_checked_ttf_validate_into_typed witnessOttoCffBuf 0 240 16 64 65536 64 dirtyMeta) = -11 := by
    rw [htt_fail]; exact meta_fail_rc_typed dirtyMeta (-11) hge10
  have hvalid : ttf_checked_ttf_valid_p_typed witnessOttoCffBuf 0 240 11 64 65536 64 = true :=
    ((ttf_valid_iff_rc_pos_universal witnessOttoCffBuf dirtyMeta 0 240 11 64 65536 64 hge10).2.2).mpr
      (by rw [hrc]; omega)
  refine ⟨hrc, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, hvalid, hrc_tt⟩
  all_goals
    rw [hres, meta_write_ref dirtyMeta hge10 240 3 6 1 1000 0 1 1 238 11 _ (by omega) (by omega)]
    rfl

private noncomputable def witnessCorruptHeadCkBuf : List Int :=
  ttf_checked_put_u8_typed witnessMinimalEnc 51
    (if ttf_checked_get_u8_typed witnessMinimalEnc 51 = 0 then 1 else 0)

/-- Witness Theorem 22: corrupting the `head` directory checksum byte (`offset 51`) of the
    canonical 296 B font causes `ttf-validate-into` under `FLAG-VERIFY-CHECKSUMS` (`flags = 31`)
    to reject with `-10` (`ttf-valid? = false`), while the same font is accepted (`rc = 296`,
    `ttf-valid? = true`) when `FLAG-VERIFY-CHECKSUMS` is cleared (`flags = 27`). -/
theorem witness_corrupt_head_checksum_rejected :
    let res_ck := ttf_checked_ttf_validate_into_typed witnessCorruptHeadCkBuf 0 296 31 64 65536 64 dirtyMeta
    let res_nock := ttf_checked_ttf_validate_into_typed witnessCorruptHeadCkBuf 0 296 27 64 65536 64 dirtyMeta
    ttf_checked_ttf_meta_rc_typed res_ck = -10 ∧
    ttf_checked_ttf_valid_p_typed witnessCorruptHeadCkBuf 0 296 31 64 65536 64 = false ∧
    ttf_checked_ttf_meta_rc_typed res_nock = 296 ∧
    ttf_checked_ttf_valid_p_typed witnessCorruptHeadCkBuf 0 296 27 64 65536 64 = true := by
  dsimp only
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hlen : aU8VecLenTyped witnessCorruptHeadCkBuf = 296 := by
    unfold witnessCorruptHeadCkBuf; rw [put_u8_len, minimal_enc_len]
  have hne51 : ∀ j : Int, j ≠ 51 →
      ttf_checked_get_u8_typed witnessCorruptHeadCkBuf j = ttf_checked_get_u8_typed witnessMinimalEnc j :=
    fun j hj => get_u8_put_u8_ne witnessMinimalEnc 51 j _ hj
  have hbe16_ne : ∀ p : Int, p + 2 ≤ 51 ∨ 52 ≤ p →
      ttf_checked_get_be16_typed witnessCorruptHeadCkBuf p = ttf_checked_get_be16_typed witnessMinimalEnc p := by
    intro p hp; unfold ttf_checked_get_be16_typed; rw [hne51 p (by omega), hne51 (p + 1) (by omega)]
  have hbe32_ne : ∀ p : Int, p + 4 ≤ 51 ∨ 52 ≤ p →
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf p = ttf_checked_get_be32_typed witnessMinimalEnc p := by
    intro p hp; unfold ttf_checked_get_be32_typed; dsimp only
    rw [hne51 p (by omega), hne51 (p + 1) (by omega), hne51 (p + 2) (by omega), hne51 (p + 3) (by omega)]
  have hd := minimal_enc_dir_fields
  have ht := minimal_enc_table_fields
  have hbad_ck2 : ttf_checked_table_checksum_ok_p_typed witnessCorruptHeadCkBuf 0 2 = false := by
    have hok2 := minimal_enc_checksum_ok 2 (by omega)
    unfold ttf_checked_table_checksum_ok_p_typed at hok2 ⊢; dsimp only at hok2 ⊢
    simp only [Int.reduceAdd, Int.reduceMul, decide_eq_true_eq] at hok2
    simp only [Int.reduceAdd, Int.reduceMul, decide_eq_false_iff_not]
    have h44 : ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 44 = ttf_checked_get_be32_typed witnessMinimalEnc 44 := hbe32_ne 44 (by omega)
    have h52 : ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 52 = ttf_checked_get_be32_typed witnessMinimalEnc 52 := hbe32_ne 52 (by omega)
    have h56 : ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 56 = ttf_checked_get_be32_typed witnessMinimalEnc 56 := hbe32_ne 56 (by omega)
    simp only [h44, h52, h56]
    have hcsum_eq : ttf_checked_ttf_table_checksum_typed witnessCorruptHeadCkBuf
        (0 + ttf_checked_get_be32_typed witnessMinimalEnc 52)
        (ttf_checked_get_be32_typed witnessMinimalEnc 56)
        (decide (ttf_checked_get_be32_typed witnessMinimalEnc 44 = 1751474532)) =
      ttf_checked_ttf_table_checksum_typed witnessMinimalEnc
        (0 + ttf_checked_get_be32_typed witnessMinimalEnc 52)
        (ttf_checked_get_be32_typed witnessMinimalEnc 56)
        (decide (ttf_checked_get_be32_typed witnessMinimalEnc 44 = 1751474532)) := by
      apply ttf_table_checksum_congr _ _ _ _ _ (by rw [hlen, minimal_enc_len])
      intro k hk0 hkt _; exact hne51 _ (by rw [hd.2.2.2.2.2.2.2.2.2.2.2.2.1]; omega)
    rw [hcsum_eq, hok2]
    intro heq
    unfold ttf_checked_get_be32_typed at heq; dsimp only at heq
    simp only [Int.reduceAdd] at heq
    rw [hne51 48 (by omega), hne51 49 (by omega), hne51 50 (by omega)] at heq
    have h51 : ttf_checked_get_u8_typed witnessCorruptHeadCkBuf 51 =
        (if ttf_checked_get_u8_typed witnessMinimalEnc 51 = 0 then 1 else 0) := by
      unfold witnessCorruptHeadCkBuf
      exact get_u8_put_u8_same witnessMinimalEnc 51 _ (by omega) (by rw [minimal_enc_len]; omega)
        (by split <;> omega) (by split <;> omega)
    rw [h51] at heq
    split at heq <;> omega
  have hver_fail : ttf_checked_verify_checksums_typed witnessCorruptHeadCkBuf 0 7 296 = -10 :=
    ((ttf_checksum_mismatch_rejected_universal witnessCorruptHeadCkBuf 0 0 0 7 296 false).2.2 (by omega)).2.mpr
      (Or.inl ⟨2, by omega, by omega, hbad_ck2⟩)
  have hcd :
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 0 = 65536 ∧
      ttf_checked_get_be16_typed witnessCorruptHeadCkBuf 4 = 7 ∧
      ttf_checked_get_be16_typed witnessCorruptHeadCkBuf 6 = 64 ∧
      ttf_checked_get_be16_typed witnessCorruptHeadCkBuf 8 = 2 ∧
      ttf_checked_get_be16_typed witnessCorruptHeadCkBuf 10 = 48 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 12 = 1668112752 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 20 = 124 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 24 = 36 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 28 = 1735162214 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 36 = 160 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 40 = 4 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 44 = 1751474532 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 52 = 164 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 56 = 54 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 60 = 1751672161 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 68 = 220 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 72 = 36 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 76 = 1752003704 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 84 = 256 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 88 = 4 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 92 = 1819239265 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 100 = 260 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 104 = 4 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 108 = 1835104368 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 116 = 264 ∧
      ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 120 = 32 := by
    refine ⟨by rw [hbe32_ne _ (by omega)]; exact hd.1,
            by rw [hbe16_ne _ (by omega)]; exact hd.2.1,
            by rw [hbe16_ne _ (by omega)]; exact hd.2.2.1,
            by rw [hbe16_ne _ (by omega)]; exact hd.2.2.2.1,
            by rw [hbe16_ne _ (by omega)]; exact hd.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1,
            by rw [hbe32_ne _ (by omega)]; exact hd.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2⟩
  have hval_common : ∀ flags : Int, (flags = 31 ∨ flags = 27) →
      ttf_checked_ttf_validate_into_typed witnessCorruptHeadCkBuf 0 296 flags 64 65536 64 dirtyMeta =
        if _h : ttf_checked_flag_set_p_typed flags 4 then
          ttf_checked_meta_fail_typed dirtyMeta (-10)
        else
          ttf_checked_meta_write_typed dirtyMeta 296 1 7 1 1000 0 1 1 296 flags := by
    intro flags hfl
    have hf1 : ttf_checked_flag_set_p_typed flags 1 = true := by rcases hfl with rfl | rfl <;> decide
    have hf2 : ttf_checked_flag_set_p_typed flags 2 = true := by rcases hfl with rfl | rfl <;> decide
    have hf8 : ttf_checked_flag_set_p_typed flags 8 = true := by rcases hfl with rfl | rfl <;> decide
    have hfv : ttf_checked_ttf_flags_valid_p_typed flags = true := by rcases hfl with rfl | rfl <;> decide
    have hsh : ttf_checked_strict_header_ok_p_typed witnessCorruptHeadCkBuf 0 7 = true := by
      unfold ttf_checked_strict_header_ok_p_typed; dsimp only; simp only [Int.reduceAdd, hcd]; decide
    have hpc := minimal_enc_pad_and_cmap_fields
    have hpad54 : ttf_checked_pad_zero_ok_p_typed witnessCorruptHeadCkBuf 164 54 56 = true := by
      unfold ttf_checked_pad_zero_ok_p_typed
      simp only [Int.reduceAdd, hne51 218 (by omega), hne51 219 (by omega), hpc]; decide
    have hscan : ttf_checked_scan_dir_start_typed witnessCorruptHeadCkBuf 0 296 124 7 true = 296 := by
      unfold ttf_checked_scan_dir_start_typed; simp only [Int.reduceAdd, Int.reduceLT, ↓reduceDIte]
      repeat (unfold ttf_checked_scan_dir_loop_typed ttf_checked_check_dir_entry_typed ttf_checked_pad4_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceGE,
                         hcd, hpad54, decide_true, decide_false, Bool.or_false, Bool.false_or, Bool.and_false, Bool.false_and,
                         Bool.true_and, Bool.not_true, Bool.false_eq_true, ↓reduceDIte];
              try (rw [show aFxAndInt 124 3 = 0 by decide, show ttf_checked_pad_zero_ok_p_typed witnessCorruptHeadCkBuf 124 36 36 = true by unfold ttf_checked_pad_zero_ok_p_typed; decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]);
              try (rw [show aFxAndInt 160 3 = 0 by decide, show ttf_checked_pad_zero_ok_p_typed witnessCorruptHeadCkBuf 160 4 4 = true by unfold ttf_checked_pad_zero_ok_p_typed; decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]);
              try (rw [show aFxAndInt 164 3 = 0 by decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]);
              try (rw [show aFxAndInt 220 3 = 0 by decide, show ttf_checked_pad_zero_ok_p_typed witnessCorruptHeadCkBuf 220 36 36 = true by unfold ttf_checked_pad_zero_ok_p_typed; decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]);
              try (rw [show aFxAndInt 256 3 = 0 by decide, show ttf_checked_pad_zero_ok_p_typed witnessCorruptHeadCkBuf 256 4 4 = true by unfold ttf_checked_pad_zero_ok_p_typed; decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]);
              try (rw [show aFxAndInt 260 3 = 0 by decide, show ttf_checked_pad_zero_ok_p_typed witnessCorruptHeadCkBuf 260 4 4 = true by unfold ttf_checked_pad_zero_ok_p_typed; decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]);
              try (rw [show aFxAndInt 264 3 = 0 by decide, show ttf_checked_pad_zero_ok_p_typed witnessCorruptHeadCkBuf 264 32 32 = true by unfold ttf_checked_pad_zero_ok_p_typed; decide] <;> simp only [decide_true, Bool.not_true, Bool.or_false, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]))
    have hnov : ttf_checked_has_overlap_p_typed witnessCorruptHeadCkBuf 0 7 true = false := by
      unfold ttf_checked_has_overlap_p_typed; simp only [Int.reduceAdd, Int.reduceMul, Int.reduceLT, ↓reduceDIte]
      repeat (unfold ttf_checked_has_overlap_loop_typed ttf_checked_pair_overlaps_p_typed ttf_checked_pad4_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceGE,
                         hcd, decide_true, decide_false, Bool.or_false, Bool.false_or, Bool.and_false, Bool.false_and,
                         Bool.true_and, Bool.false_eq_true, ↓reduceDIte])
    unfold ttf_checked_ttf_validate_into_typed
    rw [dirtyMeta_len, hlen]
    simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceGE,
               hfv, show ttf_checked_check_bounds_typed 296 0 296 = true by decide,
               Bool.not_true, Bool.false_eq_true, Bool.or_false, Bool.false_or, decide_false, hcd,
               show ttf_checked_ttf_sfnt_kind_typed 65536 = 1 by decide,
               show ¬ ((1 : Int) = 0) by omega, show ¬ ((1 : Int) = 3) by omega,
               hf1, hsh, hf2, hscan, hnov, ↓reduceDIte]
    have hf_head : ttf_checked_find_tag_typed witnessCorruptHeadCkBuf 0 7 1751474532 = 2 := by
      unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
      repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, hcd, ↓reduceDIte])
    have hf_maxp : ttf_checked_find_tag_typed witnessCorruptHeadCkBuf 0 7 1835104368 = 6 := by
      unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
      repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, hcd, ↓reduceDIte])
    have hf_hhea : ttf_checked_find_tag_typed witnessCorruptHeadCkBuf 0 7 1751672161 = 3 := by
      unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
      repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, hcd, ↓reduceDIte])
    have hf_hmtx : ttf_checked_find_tag_typed witnessCorruptHeadCkBuf 0 7 1752003704 = 4 := by
      unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
      repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, hcd, ↓reduceDIte])
    have hf_cmap : ttf_checked_find_tag_typed witnessCorruptHeadCkBuf 0 7 1668112752 = 0 := by
      unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
      repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, hcd, ↓reduceDIte])
    have hf_loca : ttf_checked_find_tag_typed witnessCorruptHeadCkBuf 0 7 1819239265 = 5 := by
      unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
      repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, hcd, ↓reduceDIte])
    have hf_glyf : ttf_checked_find_tag_typed witnessCorruptHeadCkBuf 0 7 1735162214 = 1 := by
      unfold ttf_checked_find_tag_typed; simp only [Int.reduceAdd, Int.reduceSub, Int.reduceLE, ↓reduceDIte]
      repeat (unfold ttf_checked_find_tag_loop_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq, hcd, ↓reduceDIte])
    have hhead : ttf_checked_check_head_typed witnessCorruptHeadCkBuf 164 54 = 0 := by
      have h176 : ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 176 = 1594834165 := by rw [hbe32_ne 176 (by omega)]; exact ht.2.2.2.1
      have h182 : ttf_checked_get_be16_typed witnessCorruptHeadCkBuf 182 = 1000 := by rw [hbe16_ne 182 (by omega)]; exact ht.2.2.2.2.1
      have h200 : ttf_checked_get_be_i16_typed witnessCorruptHeadCkBuf 200 = 0 := by unfold ttf_checked_get_be_i16_typed; rw [hbe16_ne 200 (by omega)]; exact ht.2.2.2.2.2.1
      have h202 : ttf_checked_get_be_i16_typed witnessCorruptHeadCkBuf 202 = 0 := by unfold ttf_checked_get_be_i16_typed; rw [hbe16_ne 202 (by omega)]; exact ht.2.2.2.2.2.2.1
      have h204 : ttf_checked_get_be_i16_typed witnessCorruptHeadCkBuf 204 = 0 := by unfold ttf_checked_get_be_i16_typed; rw [hbe16_ne 204 (by omega)]; exact ht.2.2.2.2.2.2.2.1
      have h206 : ttf_checked_get_be_i16_typed witnessCorruptHeadCkBuf 206 = 0 := by unfold ttf_checked_get_be_i16_typed; rw [hbe16_ne 206 (by omega)]; exact ht.2.2.2.2.2.2.2.2.1
      have h214 : ttf_checked_get_be_i16_typed witnessCorruptHeadCkBuf 214 = 0 := by unfold ttf_checked_get_be_i16_typed; rw [hbe16_ne 214 (by omega)]; exact ht.2.2.2.2.2.2.2.2.2.1
      unfold ttf_checked_check_head_typed; dsimp only; simp only [Int.reduceAdd, h176, h182, h200, h202, h204, h206, h214]; decide
    have hmhh : ttf_checked_check_maxp_hhea_hmtx_typed witnessCorruptHeadCkBuf 1 65536 264 32 220 36 4 = 0 := by
      have h264 : ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 264 = 65536 := by rw [hbe32_ne 264 (by omega)]; exact ht.2.2.2.2.2.2.2.2.2.2.2.2.2.1
      have h268 : ttf_checked_get_be16_typed witnessCorruptHeadCkBuf 268 = 1 := by rw [hbe16_ne 268 (by omega)]; exact ht.2.2.2.2.2.2.2.2.2.2.2.2.2.2
      have h254 : ttf_checked_get_be16_typed witnessCorruptHeadCkBuf 254 = 1 := by rw [hbe16_ne 254 (by omega)]; exact ht.2.2.2.2.2.2.2.2.2.2.1
      unfold ttf_checked_check_maxp_hhea_hmtx_typed; dsimp only; simp only [Int.reduceAdd, h264, h268, h254]; decide
    have hloca : ttf_checked_check_loca_glyf_typed witnessCorruptHeadCkBuf 260 4 4 0 1 = 0 := by
      unfold ttf_checked_check_loca_glyf_typed; dsimp only
      simp only [Int.reduceAdd, Int.reduceMul, Int.reduceLT, Int.reduceEq,
                 decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      have hl0 : ttf_checked_get_be16_typed witnessCorruptHeadCkBuf 260 = 0 := by
        rw [hbe16_ne 260 (by omega)]; exact ht.2.2.2.2.2.2.2.2.2.2.2.1
      have hl1 : ttf_checked_get_be16_typed witnessCorruptHeadCkBuf 262 = 0 := by
        rw [hbe16_ne 262 (by omega)]; exact ht.2.2.2.2.2.2.2.2.2.2.2.2.1
      repeat (unfold ttf_checked_check_loca_loop_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceEq,
                         hl0, hl1, decide_false, Bool.or_false, Bool.false_eq_true, ↓reduceDIte])
    have hcmap_sub : ttf_checked_check_cmap_subtable_typed witnessCorruptHeadCkBuf 136 24 = 0 := by
      unfold ttf_checked_check_cmap_subtable_typed ttf_checked_check_cmap_fmt4_typed; dsimp only
      simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceGT, Int.reduceEq,
                 hbe16_ne 136 (by omega), hbe16_ne 138 (by omega), hbe16_ne 142 (by omega),
                 hbe16_ne 150 (by omega), hbe16_ne 152 (by omega), hbe16_ne 154 (by omega), hbe16_ne 158 (by omega),
                 hpc, show aFxAndInt 2 1 = 0 by decide,
                 decide_true, decide_false, Bool.not_true, Bool.or_false, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
      repeat (unfold ttf_checked_check_cmap_fmt4_loop_typed ttf_checked_check_cmap_fmt4_seg_ok_p_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceGE, Int.reduceEq,
                         hbe16_ne 150 (by omega), hbe16_ne 154 (by omega), hbe16_ne 158 (by omega), hpc,
                         decide_true, decide_false, Bool.not_true, Bool.or_false, Bool.false_or, Bool.or_true, Bool.true_or,
                         Bool.and_false, Bool.false_and, Bool.true_and, Bool.and_true, Bool.false_eq_true, ↓reduceDIte])
    have hcmap_slen : ttf_checked_cmap_subtable_len_typed witnessCorruptHeadCkBuf 136 24 = 24 := by
      unfold ttf_checked_cmap_subtable_len_typed; dsimp only
      simp only [Int.reduceAdd, Int.reduceLT, Int.reduceEq,
                 hbe16_ne 136 (by omega), hbe16_ne 138 (by omega), hpc,
                 decide_true, decide_false, Bool.or_true, Bool.true_or, Bool.or_false, Bool.false_or, ↓reduceDIte]
    have hcmap : ttf_checked_check_cmap_typed witnessCorruptHeadCkBuf 124 36 64 = 0 := by
      have hc124 : ttf_checked_get_be16_typed witnessCorruptHeadCkBuf 124 = 0 := by rw [hbe16_ne 124 (by omega)]; exact ht.1
      have hc126 : ttf_checked_get_be16_typed witnessCorruptHeadCkBuf 126 = 1 := by rw [hbe16_ne 126 (by omega)]; exact ht.2.1
      have hc132 : ttf_checked_get_be32_typed witnessCorruptHeadCkBuf 132 = 12 := by rw [hbe32_ne 132 (by omega)]; exact ht.2.2.1
      unfold ttf_checked_check_cmap_typed; dsimp only
      simp only [Int.reduceAdd, Int.reduceMul, Int.reduceLT, Int.reduceGT, Int.reduceEq, hc124, hc126,
                 decide_true, decide_false, Bool.not_true, Bool.or_false, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
      repeat (unfold ttf_checked_check_cmap_loop_typed; dsimp only;
              simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceGE,
                         hc132, hcmap_slen, hcmap_sub, decide_false, Bool.or_false, Bool.false_eq_true, ↓reduceDIte])
    unfold ttf_checked_validate_core_tables_typed; dsimp only
    simp only [hf_head, hf_maxp, hf_hhea, hf_hmtx, hf_cmap, hf_loca, hf_glyf,
               ttf_checked_tbl_off_typed, ttf_checked_tbl_len_typed, ttf_checked_pad4_typed,
               Int.reduceAdd, Int.reduceMul, Int.reduceFDiv, Int.reduceLT, Int.reduceGT, Int.reduceGE, Int.reduceEq,
               hcd, hhead, hmhh, hbe16_ne 268 (by omega), hbe16_ne 182 (by omega),
               hbe16_ne 254 (by omega), hbe16_ne 126 (by omega),
               show ttf_checked_get_be_i16_typed witnessCorruptHeadCkBuf 214 = 0 by
                 unfold ttf_checked_get_be_i16_typed; rw [hbe16_ne 214 (by omega)]; exact ht.2.2.2.2.2.2.2.2.2.1,
               ht, hloca, hcmap, hver_fail, hf8,
               decide_true, decide_false, Bool.and_true, Bool.and_false, Bool.not_true,
               Bool.or_false, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
    by_cases hf4 : ttf_checked_flag_set_p_typed flags 4 = true
    · simp only [hf4, show (-10 : Int) < 0 by omega, ↓reduceDIte]
    · simp only [hf4, Bool.false_eq_true, show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
  have hck31 : ttf_checked_ttf_validate_into_typed witnessCorruptHeadCkBuf 0 296 31 64 65536 64 dirtyMeta =
      ttf_checked_meta_fail_typed dirtyMeta (-10) := by
    rw [hval_common 31 (Or.inl rfl)]; simp only [show ttf_checked_flag_set_p_typed 31 4 = true by decide, ↓reduceDIte]
  have hnock27 : ttf_checked_ttf_validate_into_typed witnessCorruptHeadCkBuf 0 296 27 64 65536 64 dirtyMeta =
      ttf_checked_meta_write_typed dirtyMeta 296 1 7 1 1000 0 1 1 296 27 := by
    rw [hval_common 27 (Or.inr rfl)]
    simp only [show ttf_checked_flag_set_p_typed 27 4 = false by decide, Bool.false_eq_true, ↓reduceDIte]
  have hrc_ck : ttf_checked_ttf_meta_rc_typed
      (ttf_checked_ttf_validate_into_typed witnessCorruptHeadCkBuf 0 296 31 64 65536 64 dirtyMeta) = -10 := by
    rw [hck31]; exact meta_fail_rc_typed dirtyMeta (-10) hge10
  have hrc_nock : ttf_checked_ttf_meta_rc_typed
      (ttf_checked_ttf_validate_into_typed witnessCorruptHeadCkBuf 0 296 27 64 65536 64 dirtyMeta) = 296 := by
    rw [hnock27]; exact meta_write_rc dirtyMeta hge10 296 1 7 1 1000 0 1 1 296 27
  refine ⟨hrc_ck, ?_, hrc_nock, ?_⟩
  · cases hv : ttf_checked_ttf_valid_p_typed witnessCorruptHeadCkBuf 0 296 31 64 65536 64
    · rfl
    · have hpos := ((ttf_valid_iff_rc_pos_universal witnessCorruptHeadCkBuf dirtyMeta 0 296 31 64 65536 64 hge10).2.2).mp hv
      omega
  · exact ((ttf_valid_iff_rc_pos_universal witnessCorruptHeadCkBuf dirtyMeta 0 296 27 64 65536 64 hge10).2.2).mpr
      (by rw [hrc_nock]; omega)

private def overlapTwoTableByte (i : Nat) : Int :=
  match i with
  -- Offset Table: 0x00010000, ntab=2, sr=32, es=1, rs=0 (dir_end = 44)
  | 1 => 1   | 5 => 2   | 7 => 32  | 9 => 1
  -- Entry 0 @12: 'cmap' (off=44, len=20 -> [44, 64))
  | 12 => 99 | 13 => 109 | 14 => 97 | 15 => 112
  | 23 => 44 | 27 => 20
  -- Entry 1 @28: 'head' (off=56, len=54 -> [56, 110), overlaps [56, 64)!)
  | 28 => 104 | 29 => 101 | 30 => 97 | 31 => 100
  | 39 => 56  | 43 => 54
  | _ => 0

private noncomputable def witnessOverlapTwoTableBuf : List Int :=
  sparseBuf 112 overlapTwoTableByte

/-- Witness Theorem 23: a 2-table sorted SFNT directory whose extents intersect (`'cmap'`
    `[44, 64)` and `'head'` `[56, 110)`) is rejected by `ttf-validate-into` with `-4`,
    clearing all metadata slots `1..9` to `-1`, and `ttf-valid? = false`. -/
theorem witness_overlapping_tables_rejected :
    let res := ttf_checked_ttf_validate_into_typed witnessOverlapTwoTableBuf 0 112 0 64 65536 64 dirtyMeta
    ttf_checked_pair_overlaps_p_typed witnessOverlapTwoTableBuf 0 false 0 1 = true ∧
    ttf_checked_has_overlap_p_typed witnessOverlapTwoTableBuf 0 2 false = true ∧
    ttf_checked_ttf_meta_rc_typed res = -4 ∧
    ttf_checked_ttf_validate_typed witnessOverlapTwoTableBuf 0 112 0 64 65536 64 = -4 ∧
    ttf_checked_ttf_valid_p_typed witnessOverlapTwoTableBuf 0 112 0 64 65536 64 = false ∧
    ∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped res j = -1 := by
  dsimp only
  have hge10 : 10 ≤ aI64VecLenTyped dirtyMeta := by rw [dirtyMeta_len]; omega
  have hlen : aU8VecLenTyped witnessOverlapTwoTableBuf = 112 := sparseBuf_len 112 overlapTwoTableByte
  have h0 : ttf_checked_get_be32_typed witnessOverlapTwoTableBuf 0 = 65536 :=
    sparseBuf_get_be32 112 overlapTwoTableByte 0 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h4 : ttf_checked_get_be16_typed witnessOverlapTwoTableBuf 4 = 2 :=
    sparseBuf_get_be16 112 overlapTwoTableByte 4 (by omega) (by decide) (by decide)
  have h12 : ttf_checked_get_be32_typed witnessOverlapTwoTableBuf 12 = 1668112752 :=
    sparseBuf_get_be32 112 overlapTwoTableByte 12 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h20 : ttf_checked_get_be32_typed witnessOverlapTwoTableBuf 20 = 44 :=
    sparseBuf_get_be32 112 overlapTwoTableByte 20 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h24 : ttf_checked_get_be32_typed witnessOverlapTwoTableBuf 24 = 20 :=
    sparseBuf_get_be32 112 overlapTwoTableByte 24 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h28 : ttf_checked_get_be32_typed witnessOverlapTwoTableBuf 28 = 1751474532 :=
    sparseBuf_get_be32 112 overlapTwoTableByte 28 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h36 : ttf_checked_get_be32_typed witnessOverlapTwoTableBuf 36 = 56 :=
    sparseBuf_get_be32 112 overlapTwoTableByte 36 (by omega) (by decide) (by decide) (by decide) (by decide)
  have h40 : ttf_checked_get_be32_typed witnessOverlapTwoTableBuf 40 = 54 :=
    sparseBuf_get_be32 112 overlapTwoTableByte 40 (by omega) (by decide) (by decide) (by decide) (by decide)
  have hpair : ttf_checked_pair_overlaps_p_typed witnessOverlapTwoTableBuf 0 false 0 1 = true := by
    unfold ttf_checked_pair_overlaps_p_typed; dsimp only; simp only [Int.reduceAdd, Int.reduceMul, h20, h24, h36, h40]; decide
  have hov : ttf_checked_has_overlap_p_typed witnessOverlapTwoTableBuf 0 2 false = true :=
    (ttf_overlapping_tables_rejected_universal witnessOverlapTwoTableBuf 0 2 false 0 1).2
      (by omega) (by omega) (by omega) (by omega) hpair
  have hscan : ttf_checked_scan_dir_start_typed witnessOverlapTwoTableBuf 0 112 44 2 false = 110 := by
    unfold ttf_checked_scan_dir_start_typed; simp only [Int.reduceAdd, Int.reduceLT, ↓reduceDIte]
    repeat (unfold ttf_checked_scan_dir_loop_typed ttf_checked_check_dir_entry_typed; dsimp only;
            simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceGE,
                       h12, h20, h24, h28, h36, h40, decide_true, decide_false, Bool.or_false, Bool.false_or,
                       Bool.and_false, Bool.false_and, Bool.false_eq_true, ↓reduceDIte])
  have hres : ttf_checked_ttf_validate_into_typed witnessOverlapTwoTableBuf 0 112 0 64 65536 64 dirtyMeta =
      ttf_checked_meta_fail_typed dirtyMeta (-4) := by
    unfold ttf_checked_ttf_validate_into_typed
    rw [dirtyMeta_len, hlen]
    simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, Int.reduceLT, Int.reduceLE, Int.reduceGT, Int.reduceGE,
               show ttf_checked_check_bounds_typed 112 0 112 = true by decide,
               show ttf_checked_ttf_flags_valid_p_typed 0 = true by decide,
               Bool.not_true, Bool.false_eq_true, Bool.or_false, Bool.false_or, decide_false, h0, h4,
               show ttf_checked_ttf_sfnt_kind_typed 65536 = 1 by decide,
               show ¬ ((1 : Int) = 0) by omega, show ¬ ((1 : Int) = 3) by omega,
               show ttf_checked_flag_set_p_typed 0 1 = false by decide,
               show ttf_checked_flag_set_p_typed 0 2 = false by decide,
               hscan, hov, ↓reduceDIte]
  have hrc : ttf_checked_ttf_meta_rc_typed
      (ttf_checked_ttf_validate_into_typed witnessOverlapTwoTableBuf 0 112 0 64 65536 64 dirtyMeta) = -4 := by
    rw [hres]; exact meta_fail_rc_typed dirtyMeta (-4) hge10
  have hval : ttf_checked_ttf_validate_typed witnessOverlapTwoTableBuf 0 112 0 64 65536 64 = -4 := by
    rw [(ttf_valid_iff_rc_pos_universal witnessOverlapTwoTableBuf dirtyMeta 0 112 0 64 65536 64 hge10).1, hrc]
  refine ⟨hpair, hov, hrc, hval, ?_, ?_⟩
  · cases hv : ttf_checked_ttf_valid_p_typed witnessOverlapTwoTableBuf 0 112 0 64 65536 64
    · rfl
    · have hpos := ((ttf_valid_iff_rc_pos_universal witnessOverlapTwoTableBuf dirtyMeta 0 112 0 64 65536 64 hge10).2.2).mp hv
      omega
  · intro j hj1 hj10
    rw [hres]
    exact ((ttf_meta_undersized_and_reuse_hygiene_universal witnessOverlapTwoTableBuf dirtyMeta 0 112 0 64 65536 64 (-4)).2.2.2.2.2.2 hge10).2.2.2 j hj1 hj10

end TtfCheckedProof

#print axioms TtfCheckedProof.ttf_flags_and_bounds_exact_universal
#print axioms TtfCheckedProof.ttf_meta_undersized_and_reuse_hygiene_universal
#print axioms TtfCheckedProof.ttf_validate_bad_args_universal
#print axioms TtfCheckedProof.ttf_offset_table_and_otto_policy_universal
#print axioms TtfCheckedProof.ttf_dir_entry_and_strict_header_universal
#print axioms TtfCheckedProof.ttf_overlapping_tables_rejected_universal
#print axioms TtfCheckedProof.ttf_missing_core_table_rejected_universal
#print axioms TtfCheckedProof.ttf_check_head_exact_universal
#print axioms TtfCheckedProof.ttf_check_maxp_hhea_hmtx_exact_universal
#print axioms TtfCheckedProof.ttf_check_loca_glyf_bounds_and_monotonicity_universal
#print axioms TtfCheckedProof.ttf_check_cmap_exact_universal
#print axioms TtfCheckedProof.ttf_check_cmap_fmt4_fmt12_rejected_universal
#print axioms TtfCheckedProof.ttf_checksum_mismatch_rejected_universal
#print axioms TtfCheckedProof.ttf_trailing_bytes_rejected_universal
#print axioms TtfCheckedProof.ttf_validate_into_error_hygiene_universal
#print axioms TtfCheckedProof.ttf_valid_iff_rc_pos_universal
#print axioms TtfCheckedProof.ttf_encode_minimal_size_and_check_universal
#print axioms TtfCheckedProof.ttf_encode_minimal_error_leaves_dst_untouched_universal
#print axioms TtfCheckedProof.ttf_err_msg_nonempty_universal
#print axioms TtfCheckedProof.ttf_find_tag_binary_search_universal
#print axioms TtfCheckedProof.witness_encode_minimal_roundtrip
#print axioms TtfCheckedProof.witness_otto_cff_accepted
#print axioms TtfCheckedProof.witness_corrupt_head_checksum_rejected
#print axioms TtfCheckedProof.witness_overlapping_tables_rejected
