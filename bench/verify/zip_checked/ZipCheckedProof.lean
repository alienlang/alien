-- @alien-proof: extracted
/-
  ZipCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/zip_checked.aln` (PKZIP / ZIP64 / Zip-Slip CVE-2018-1002200 /
  Android APK Janus CVE-2017-13156 / Overlapping-Entry & Ratio Zip-Bomb Anti-CVE Validator,
  Single-Entry CD+LFH Validator, IEEE 802.3 CRC-32, and Checked STORED Single-File Encoders),
  extracted mechanically into `ZipCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import ZipCheckedExtracted

namespace ZipCheckedProof
open AlienPrelude ZipCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Universal Core Structural Invariants (Flags, 61-Bit Fixnum, Meta Hygiene,
    Bad-Arg Rejection, Zip-Slip DFA, STORED Method Gate, Overflow-Free Ratio, EOCD/Janus,
    and Untouched-`dst` Checked Encoders) -/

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
    aI64VecLenTyped (zip_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold zip_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (zip_checked_put_i64_typed mt i v) i = v := by
  unfold zip_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (zip_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold zip_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem get_u8_range (buf : List Int) (i : Int) :
    0 ≤ zip_checked_get_u8_typed buf i ∧ zip_checked_get_u8_typed buf i < 256 := by
  unfold zip_checked_get_u8_typed
  split
  · unfold aU8VecRefTyped aU8Wrap
    dsimp only
    split
    · omega
    · constructor <;> omega
  · omega

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (zip_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold zip_checked_meta_write_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem or_ite_true {p : Prop} [Decidable p] {b : Bool} (h : p ∨ b = true) :
    (if _h : p then true else b) = true := by
  by_cases hp : p
  · simp only [hp, ↓reduceDIte]
  · simp only [hp, ↓reduceDIte]
    rcases h with h1 | h2
    · exact False.elim (hp h1)
    · exact h2

private theorem meta_write_slot (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int)
    (hge : 10 ≤ aI64VecLenTyped mt) :
    let out := zip_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9
    aI64VecRefTyped out 0 = s0 ∧ aI64VecRefTyped out 1 = s1 ∧
    aI64VecRefTyped out 2 = s2 ∧ aI64VecRefTyped out 3 = s3 ∧
    aI64VecRefTyped out 4 = s4 ∧ aI64VecRefTyped out 5 = s5 ∧
    aI64VecRefTyped out 6 = s6 ∧ aI64VecRefTyped out 7 = s7 ∧
    aI64VecRefTyped out 8 = s8 ∧ aI64VecRefTyped out 9 = s9 := by
  dsimp only
  unfold zip_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hlen : ∀ (m : List Int) (k v : Int), aI64VecLenTyped (zip_checked_put_i64_typed m k v) = aI64VecLenTyped m :=
    put_i64_len
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    apply put_i64_ref_same _ _ _ (by omega)
    repeat rw [put_i64_len]
    omega

/-- Universal Theorem 1: exact specification of `zip-flags-valid?` (`0 <= flags <= 31`) and
    all five exported PKZIP policy flag bit constants (`1, 2, 4, 8, 16`). -/
theorem zip_flags_bounds_exact (flags : Int) :
    (zip_checked_zip_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 31) ∧
    zip_checked_flag_allow_zip64_typed = 1 ∧
    zip_checked_flag_allow_preamble_typed = 2 ∧
    zip_checked_flag_allow_data_desc_typed = 4 ∧
    zip_checked_flag_stored_only_typed = 8 ∧
    zip_checked_flag_allow_symlinks_typed = 16 := by
  refine ⟨?_, rfl, rfl, rfl, rfl, rfl⟩
  simp only [zip_checked_zip_flags_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq]

/-- Universal Theorem 2: 61-bit signed fixnum range safety (`<= 2^60 - 1`).
    `add-bounded` rejects negative inputs and 61-bit overflows with `-1` and otherwise returns
    `a + b` in `[0, 2^60 - 1]`; `read-u64-safe` rejects any 64-bit little-endian value with top
    byte `>= 16` (`>= 2^60`) with `-1` and otherwise returns a value in `[0, 2^60 - 1]`. -/
theorem zip_fixnum61_bounds_safe (a b : Int) (buf : List Int) (off : Int) :
    zip_checked_max_fixnum_typed = 1152921504606846975 ∧
    ((a < 0 ∨ b < 0 ∨ a > zip_checked_max_fixnum_typed - b) →
      zip_checked_add_bounded_typed a b = -1) ∧
    (0 ≤ a → 0 ≤ b → a + b ≤ zip_checked_max_fixnum_typed →
      zip_checked_add_bounded_typed a b = a + b ∧
      0 ≤ zip_checked_add_bounded_typed a b ∧
      zip_checked_add_bounded_typed a b ≤ zip_checked_max_fixnum_typed) ∧
    (zip_checked_get_u8_typed buf (off + 7) ≥ 16 →
      zip_checked_read_u64_safe_typed buf off = -1) ∧
    (zip_checked_get_u8_typed buf (off + 7) < 16 →
      0 ≤ zip_checked_read_u64_safe_typed buf off ∧
      zip_checked_read_u64_safe_typed buf off ≤ zip_checked_max_fixnum_typed) := by
  refine ⟨rfl, ?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold zip_checked_add_bounded_typed
    have hcond :
        (if _h : a < 0 then true else if _h : b < 0 then true else decide (a > zip_checked_max_fixnum_typed - b)) = true := by
      by_cases ha : a < 0
      · simp only [ha, ↓reduceDIte]
      · simp only [ha, ↓reduceDIte]
        by_cases hb : b < 0
        · simp only [hb, ↓reduceDIte]
        · simp only [hb, ↓reduceDIte]
          have hgt : a > zip_checked_max_fixnum_typed - b := by
            rcases hbad with h | h | h <;> omega
          simp only [decide_eq_true hgt]
    simp only [hcond, ↓reduceDIte]
  · intro ha hb hsum
    have hmf : zip_checked_max_fixnum_typed = 1152921504606846975 := rfl
    unfold zip_checked_add_bounded_typed
    simp only [show ¬ (a < 0) by omega, show ¬ (b < 0) by omega,
               show ¬ (a > zip_checked_max_fixnum_typed - b) by omega,
               decide_false, Bool.false_eq_true, ↓reduceDIte]
    exact ⟨trivial, by omega, by omega⟩
  · intro htop
    unfold zip_checked_read_u64_safe_typed
    dsimp only
    simp only [htop, ↓reduceDIte]
  · intro htop
    unfold zip_checked_read_u64_safe_typed zip_checked_read_u32_typed zip_checked_max_fixnum_typed
    dsimp only
    simp only [show ¬ (zip_checked_get_u8_typed buf (off + 7) ≥ 16) by omega, ↓reduceDIte]
    have h0 := get_u8_range buf off
    have h1 := get_u8_range buf (off + 1)
    have h2 := get_u8_range buf (off + 2)
    have h3 := get_u8_range buf (off + 3)
    have h4 := get_u8_range buf (off + 4)
    have h5 := get_u8_range buf (off + 5)
    have h6 := get_u8_range buf (off + 6)
    have h7 := get_u8_range buf (off + 7)
    omega

/-- Universal Theorem 3: metadata vector undersized rejection (`len < 10 -> rc = -1`) and
    zero-stale-slot reuse overwrite hygiene (`meta-fail` and `meta-write` preserve length,
    leave undersized `mt` untouched, and completely overwrite all 10 slots when `len >= 10`). -/
theorem zip_meta_fail_and_undersized_hygiene (mt : List Int) (err : Int) :
    (aI64VecLenTyped mt < 10 →
      zip_checked_zip_meta_rc_typed mt = -1 ∧
      zip_checked_meta_fail_typed mt err = mt) ∧
    aI64VecLenTyped (zip_checked_meta_fail_typed mt err) = aI64VecLenTyped mt ∧
    (10 ≤ aI64VecLenTyped mt →
      zip_checked_zip_meta_rc_typed (zip_checked_meta_fail_typed mt err) = err ∧
      aI64VecRefTyped (zip_checked_meta_fail_typed mt err) 0 = err ∧
      ∀ i : Int, 1 ≤ i → i < 10 →
        aI64VecRefTyped (zip_checked_meta_fail_typed mt err) i = -1) := by
  have hlen : aI64VecLenTyped (zip_checked_meta_fail_typed mt err) = aI64VecLenTyped mt := by
    unfold zip_checked_meta_fail_typed; exact meta_write_len mt err _ _ _ _ _ _ _ _ _
  refine ⟨?_, hlen, ?_⟩
  · intro hlt
    constructor
    · unfold zip_checked_zip_meta_rc_typed; simp only [hlt, ↓reduceDIte]
    · unfold zip_checked_meta_fail_typed zip_checked_meta_write_typed; simp only [hlt, ↓reduceDIte]
  · intro hge
    unfold zip_checked_meta_fail_typed
    refine And.intro ?_ (And.intro (meta_write_slot mt err _ _ _ _ _ _ _ _ _ hge).1 ?_)
    . unfold zip_checked_zip_meta_rc_typed zip_checked_get_i64_typed
      rw [meta_write_len]
      simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
                 show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
                   simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
      exact (meta_write_slot mt err _ _ _ _ _ _ _ _ _ hge).1
    . intro i hi1 hi10
      have hc : i = 1 \/ i = 2 \/ i = 3 \/ i = 4 \/ i = 5 \/ i = 6 \/ i = 7 \/ i = 8 \/ i = 9 := by omega
      rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
      . rw [(meta_write_slot mt err _ _ _ _ _ _ _ _ _ hge).2.1]
      . rw [(meta_write_slot mt err _ _ _ _ _ _ _ _ _ hge).2.2.1]
      . rw [(meta_write_slot mt err _ _ _ _ _ _ _ _ _ hge).2.2.2.1]
      . rw [(meta_write_slot mt err _ _ _ _ _ _ _ _ _ hge).2.2.2.2.1]
      . rw [(meta_write_slot mt err _ _ _ _ _ _ _ _ _ hge).2.2.2.2.2.1]
      . rw [(meta_write_slot mt err _ _ _ _ _ _ _ _ _ hge).2.2.2.2.2.2.1]
      . rw [(meta_write_slot mt err _ _ _ _ _ _ _ _ _ hge).2.2.2.2.2.2.2.1]
      . rw [(meta_write_slot mt err _ _ _ _ _ _ _ _ _ hge).2.2.2.2.2.2.2.2.1]
      . rw [(meta_write_slot mt err _ _ _ _ _ _ _ _ _ hge).2.2.2.2.2.2.2.2.2]

/-- Universal Theorem 4: fail-closed `-1` rejection for all invalid arguments and undersized
    metadata vectors (`len < 10`) on both `zip-validate-archive-into` / `zip-validate-archive` /
    `zip-valid?` and `zip-validate-entry-header-into`. -/
theorem zip_validate_bad_args_and_undersized_meta_rejected
    (buf : List Int) (start end_ flags max_entries max_total max_ratio : Int) (mt : List Int) :
    ((start < 0 ∨ end_ < start ∨ end_ > aU8VecLenTyped buf ∨
      flags < 0 ∨ flags > 31 ∨
      max_entries < 1 ∨ max_entries > 65536 ∨
      max_total < 0 ∨ max_total > zip_checked_max_fixnum_typed ∨
      max_ratio < 0 ∨ max_ratio > 1048576 ∨
      aI64VecLenTyped mt < 10) →
      zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio mt =
        zip_checked_meta_fail_typed mt (-1) ∧
      zip_checked_zip_meta_rc_typed
        (zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio mt) = -1) ∧
    ((start < 0 ∨ end_ < start ∨ end_ > aU8VecLenTyped buf ∨
      flags < 0 ∨ flags > 31 ∨
      max_entries < 1 ∨ max_entries > 65536 ∨
      max_total < 0 ∨ max_total > zip_checked_max_fixnum_typed ∨
      max_ratio < 0 ∨ max_ratio > 1048576) →
      zip_checked_zip_validate_archive_typed buf start end_ flags max_entries max_total max_ratio = -1 ∧
      zip_checked_zip_valid_p_typed buf start end_ flags max_entries max_total max_ratio = false) ∧
    (∀ cd_off cd_end cd_pos : Int,
      (start < 0 ∨ end_ < start ∨ end_ > aU8VecLenTyped buf ∨
       flags < 0 ∨ flags > 31 ∨ max_ratio < 0 ∨ max_ratio > 1048576 ∨
       aI64VecLenTyped mt < 10 ∨
       cd_off < 0 ∨ cd_end < cd_off ∨ cd_end > end_ - start ∨
       cd_pos < cd_off ∨ cd_pos > cd_end) →
      zip_checked_zip_validate_entry_header_into_typed buf start end_ cd_off cd_end cd_pos flags max_ratio mt =
        zip_checked_meta_fail_typed mt (-1) ∧
      zip_checked_zip_meta_rc_typed
        (zip_checked_zip_validate_entry_header_into_typed buf start end_ cd_off cd_end cd_pos flags max_ratio mt) = -1) := by
  have hbuf_nn : 0 ≤ aU8VecLenTyped buf := by unfold aU8VecLenTyped; exact Int.natCast_nonneg _
  have hrc_neg1 : ∀ v : List Int, zip_checked_zip_meta_rc_typed (zip_checked_meta_fail_typed v (-1)) = -1 := by
    intro v
    by_cases hlt : aI64VecLenTyped v < 10
    · have h := (zip_meta_fail_and_undersized_hygiene v (-1)).1 hlt
      rw [h.2]; exact h.1
    · exact ((zip_meta_fail_and_undersized_hygiene v (-1)).2.2 (by omega)).1
  have hmeta10 : aI64VecLenTyped zip_checked_zip_meta_new_typed = 10 := by decide
  refine ⟨?_, ?_, ?_⟩
  · intro hbad
    have hcond :
        (if _h : !zip_checked_check_bounds_typed (aU8VecLenTyped buf) start end_ then true
         else if _h : !zip_checked_zip_flags_valid_p_typed flags then true
         else if _h : max_entries < 1 then true
         else if _h : max_entries > 65536 then true
         else if _h : max_total < 0 then true
         else if _h : max_total > zip_checked_max_fixnum_typed then true
         else if _h : max_ratio < 0 then true
         else if _h : max_ratio > 1048576 then true
         else decide (aI64VecLenTyped mt < 10)) = true := by
      rcases hbad with h | h | h | h | h | h | h | h | h | h | h | h
      · exact or_ite_true (Or.inl (by
          unfold zip_checked_check_bounds_typed
          simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega))
      · exact or_ite_true (Or.inl (by
          unfold zip_checked_check_bounds_typed
          simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega))
      · exact or_ite_true (Or.inl (by
          unfold zip_checked_check_bounds_typed
          simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inl (by
          unfold zip_checked_zip_flags_valid_p_typed
          simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inl (by
          unfold zip_checked_zip_flags_valid_p_typed
          simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))))))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))))))))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))))))))))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (decide_eq_true h))))))))))))))))
    have heq :
        zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio mt =
          zip_checked_meta_fail_typed mt (-1) := by
      unfold zip_checked_zip_validate_archive_into_typed
      rw [hcond]; simp only [↓reduceDIte]
    exact ⟨heq, by rw [heq]; exact hrc_neg1 mt⟩
  · intro hbad
    have hcond :
        (if _h : !zip_checked_check_bounds_typed (aU8VecLenTyped buf) start end_ then true
         else if _h : !zip_checked_zip_flags_valid_p_typed flags then true
         else if _h : max_entries < 1 then true
         else if _h : max_entries > 65536 then true
         else if _h : max_total < 0 then true
         else if _h : max_total > zip_checked_max_fixnum_typed then true
         else if _h : max_ratio < 0 then true
         else if _h : max_ratio > 1048576 then true
         else decide (aI64VecLenTyped zip_checked_zip_meta_new_typed < 10)) = true := by
      rcases hbad with h | h | h | h | h | h | h | h | h | h | h
      · exact or_ite_true (Or.inl (by
          unfold zip_checked_check_bounds_typed
          simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega))
      · exact or_ite_true (Or.inl (by
          unfold zip_checked_check_bounds_typed
          simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega))
      · exact or_ite_true (Or.inl (by
          unfold zip_checked_check_bounds_typed
          simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inl (by
          unfold zip_checked_zip_flags_valid_p_typed
          simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inl (by
          unfold zip_checked_zip_flags_valid_p_typed
          simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))))))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))))))))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))))))))))))
    have hv : zip_checked_zip_validate_archive_typed buf start end_ flags max_entries max_total max_ratio = -1 := by
      unfold zip_checked_zip_validate_archive_typed zip_checked_zip_validate_archive_into_typed
      rw [hcond]; simp only [↓reduceDIte]
      exact hrc_neg1 zip_checked_zip_meta_new_typed
    exact ⟨hv, by unfold zip_checked_zip_valid_p_typed; rw [hv]; decide⟩
  · intro cd_off cd_end cd_pos hbad
    have hcond :
        (if _h : !zip_checked_check_bounds_typed (aU8VecLenTyped buf) start end_ then true
         else if _h : !zip_checked_zip_flags_valid_p_typed flags then true
         else if _h : max_ratio < 0 then true
         else if _h : max_ratio > 1048576 then true
         else if _h : aI64VecLenTyped mt < 10 then true
         else if _h : cd_off < 0 then true
         else if _h : cd_end < cd_off then true
         else if _h : cd_end > end_ - start then true
         else if _h : cd_pos < cd_off then true
         else decide (cd_pos > cd_end)) = true := by
      rcases hbad with h | h | h | h | h | h | h | h | h | h | h | h | h
      · exact or_ite_true (Or.inl (by
          unfold zip_checked_check_bounds_typed
          simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega))
      · exact or_ite_true (Or.inl (by
          unfold zip_checked_check_bounds_typed
          simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega))
      · exact or_ite_true (Or.inl (by
          unfold zip_checked_check_bounds_typed
          simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inl (by
          unfold zip_checked_zip_flags_valid_p_typed
          simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inl (by
          unfold zip_checked_zip_flags_valid_p_typed
          simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))))))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))))))))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))))))))))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl h)))))))))))))))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (decide_eq_true h))))))))))))))))))
    have heq :
        zip_checked_zip_validate_entry_header_into_typed buf start end_ cd_off cd_end cd_pos flags max_ratio mt =
          zip_checked_meta_fail_typed mt (-1) := by
      unfold zip_checked_zip_validate_entry_header_into_typed
      dsimp only; rw [hcond]; simp only [↓reduceDIte]
    exact ⟨heq, by rw [heq]; exact hrc_neg1 mt⟩

private theorem path_safe_loop_false_of_bad_byte (k : Nat) :
    ∀ (buf : List Int) (i st : Int) (j : Nat),
    j < k →
    zip_checked_path_byte_bad_p_typed (zip_checked_get_u8_typed buf (i + (j : Int))) = true →
    zip_checked_path_safe_loop_typed buf i st (k : Int) (by omega) = false := by
  induction k with
  | zero => intro _ _ _ j hj _; omega
  | succ m ih =>
    intro buf i st j hj hbad
    unfold zip_checked_path_safe_loop_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte]
    cases j with
    | zero =>
      simp only [Int.ofNat_zero, Int.add_zero] at hbad
      have hnst : zip_checked_path_next_st_typed (zip_checked_get_u8_typed buf i) st = -1 := by
        unfold zip_checked_path_next_st_typed; simp only [hbad, ↓reduceDIte]
      rw [hnst]; simp only [show (-1 : Int) < 0 by omega, ↓reduceDIte]
    | succ j' =>
      split
      · rfl
      · have hsub : (↑(m + 1) : Int) - 1 = (m : Int) := by omega
        have hbad' : zip_checked_path_byte_bad_p_typed
            (zip_checked_get_u8_typed buf ((i + 1) + (j' : Int))) = true := by
          rwa [show (i + 1) + (j' : Int) = i + (↑(j' + 1) : Int) by omega]
        simpa only [hsub] using ih buf (i + 1) _ j' (by omega) hbad'

private theorem path_safe_loop_false_of_dotdot_at (k : Nat) :
    ∀ (buf : List Int) (i st : Int) (j : Nat),
    j + 2 ≤ k →
    (j = 0 ∧ st = 0 ∨ 0 < j ∧ zip_checked_get_u8_typed buf (i + (j : Int) - 1) = 47) →
    zip_checked_get_u8_typed buf (i + (j : Int)) = 46 →
    zip_checked_get_u8_typed buf (i + (j : Int) + 1) = 46 →
    (j + 2 = k ∨ zip_checked_get_u8_typed buf (i + (j : Int) + 2) = 47) →
    zip_checked_path_safe_loop_typed buf i st (k : Int) (by omega) = false := by
  induction k with
  | zero => intro _ _ _ _ hj _ _ _ _; omega
  | succ m ih =>
    intro buf i st j hj hseg hd1 hd2 hend
    cases j with
    | zero =>
      have hst0 : st = 0 := by rcases hseg with ⟨_, h⟩ | ⟨h, _⟩ <;> omega
      subst hst0
      simp only [Int.ofNat_zero, Int.add_zero] at hd1 hd2 hend
      unfold zip_checked_path_safe_loop_typed
      simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte]
      rw [hd1]
      have hst1 : zip_checked_path_next_st_typed 46 0 = 1 := by decide
      rw [hst1]
      simp only [show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte]
      have hm1 : 1 ≤ m := by omega
      have hsub1 : (↑(m + 1) : Int) - 1 = (m : Int) := by omega
      simp only [hsub1]
      unfold zip_checked_path_safe_loop_typed
      simp only [show ¬ ((m : Int) ≤ 0) by omega, ↓reduceDIte]
      rw [hd2]
      have hst2 : zip_checked_path_next_st_typed 46 1 = 2 := by decide
      rw [hst2]
      simp only [show ¬ ((2 : Int) < 0) by omega, ↓reduceDIte]
      rcases hend with hlen | hslash
      · have hm1_eq : (m : Int) - 1 = 0 := by omega
        simp only [hm1_eq]
        unfold zip_checked_path_safe_loop_typed
        simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]; decide
      · by_cases hm1' : m ≤ 1
        · have hm1_eq : (m : Int) - 1 = 0 := by omega
          simp only [hm1_eq]
          unfold zip_checked_path_safe_loop_typed
          simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]; decide
        · unfold zip_checked_path_safe_loop_typed
          simp only [show ¬ ((m : Int) - 1 ≤ 0) by omega, ↓reduceDIte]
          rw [show i + 1 + 1 = i + 2 by omega, hslash]
          have hbad : zip_checked_path_next_st_typed 47 2 = -1 := by decide
          rw [hbad]
          simp only [show (-1 : Int) < 0 by omega, ↓reduceDIte]
    | succ j' =>
      unfold zip_checked_path_safe_loop_typed
      simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte]
      split
      · rfl
      · rename_i hnst_ge
        have hsub : (↑(m + 1) : Int) - 1 = (m : Int) := by omega
        simp only [hsub]
        apply ih buf (i + 1) _ j' (by omega)
        · cases j' with
          | zero =>
            left; refine ⟨rfl, ?_⟩
            rcases hseg with ⟨h, _⟩ | ⟨_, h47⟩
            · omega
            · have hi47 : zip_checked_get_u8_typed buf i = 47 := by
                have heqi : i = i + (↑(0 + 1) : Int) - 1 := by omega
                rw [heqi]; exact h47
              rw [hi47] at hnst_ge ⊢
              unfold zip_checked_path_next_st_typed at hnst_ge ⊢
              have h47nb : zip_checked_path_byte_bad_p_typed 47 = false := by decide
              simp only [h47nb, Bool.false_eq_true, ↓reduceDIte] at hnst_ge ⊢
              by_cases hst3 : st = 3
              · simp only [hst3, ↓reduceDIte]
              · simp only [hst3, ↓reduceDIte] at hnst_ge; omega
          | succ j'' =>
            right; refine ⟨by omega, ?_⟩
            rcases hseg with ⟨h, _⟩ | ⟨_, h47⟩
            · omega
            · rwa [show (i + 1) + (↑(j'' + 1) : Int) - 1 = i + (↑(j'' + 1 + 1) : Int) - 1 by omega]
        · rwa [show (i + 1) + (j' : Int) = i + (↑(j' + 1) : Int) by omega]
        · rwa [show (i + 1) + (j' : Int) + 1 = i + (↑(j' + 1) : Int) + 1 by omega]
        · rcases hend with hlen | hslash
          · left; omega
          · right; rwa [show (i + 1) + (j' : Int) + 2 = i + (↑(j' + 1) : Int) + 2 by omega]

/-- Universal Theorem 5 (CVE-2018-1002200 Zip-Slip): `zip-path-safe?` universally rejects
    empty (`<= 0`), overlong (`> 4096`), and OOB paths; any NUL (`0`), ASCII control (`< 32`),
    DEL (`127`), backslash (`'\\'`), or drive-letter colon (`':'`) byte anywhere in the path;
    leading `'/'` absolute paths; bare `"."` / `".."` and `"../"` traversal segments; and
    `entry-name-safe?` universally rejects non-zero-size directory entries ending in `'/'`. -/
theorem zip_path_safe_rejects_zip_slip (buf : List Int) (pos plen : Int) :
    ((plen ≤ 0 ∨ plen > 4096 ∨ zip_checked_check_span_typed (aU8VecLenTyped buf) pos plen = false) →
      zip_checked_zip_path_safe_p_typed buf pos plen = false) ∧
    ((∃ j : Int, 0 ≤ j ∧ j < plen ∧
      let b := zip_checked_get_u8_typed buf (pos + j)
      b < 32 ∨ b = 127 ∨ b = 92 ∨ b = 58) →
      zip_checked_zip_path_safe_p_typed buf pos plen = false) ∧
    (zip_checked_get_u8_typed buf pos = 47 →
      zip_checked_zip_path_safe_p_typed buf pos plen = false) ∧
    (plen ≥ 2 →
      zip_checked_get_u8_typed buf pos = 46 →
      zip_checked_get_u8_typed buf (pos + 1) = 46 →
      (plen = 2 ∨ zip_checked_get_u8_typed buf (pos + 2) = 47) →
      zip_checked_zip_path_safe_p_typed buf pos plen = false) ∧
    (∀ j : Int, 0 < j → j + 2 ≤ plen →
      zip_checked_get_u8_typed buf (pos + j - 1) = 47 →
      zip_checked_get_u8_typed buf (pos + j) = 46 →
      zip_checked_get_u8_typed buf (pos + j + 1) = 46 →
      (j + 2 = plen ∨ zip_checked_get_u8_typed buf (pos + j + 2) = 47) →
      zip_checked_zip_path_safe_p_typed buf pos plen = false) ∧
    (∀ comp uncomp : Int,
      zip_checked_get_u8_typed buf (pos + (plen - 1)) = 47 →
      (comp > 0 ∨ uncomp > 0) →
      zip_checked_entry_name_safe_p_typed buf pos plen comp uncomp = false) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold zip_checked_zip_path_safe_p_typed
    have hcond :
        (if _h : plen ≤ 0 then true else if _h : plen > 4096 then true else
          !zip_checked_check_span_typed (aU8VecLenTyped buf) pos plen) = true := by
      by_cases h1 : plen ≤ 0
      · simp only [h1, ↓reduceDIte]
      · simp only [h1, ↓reduceDIte]
        by_cases h2 : plen > 4096
        · simp only [h2, ↓reduceDIte]
        · simp only [h2, ↓reduceDIte]
          have h3 : zip_checked_check_span_typed (aU8VecLenTyped buf) pos plen = false := by
            rcases hbad with h | h | h
            · omega
            · omega
            · exact h
          simp only [h3, Bool.not_false]
    simp only [hcond, ↓reduceDIte]
  · rintro ⟨j, hj0, hjl, hb⟩
    unfold zip_checked_zip_path_safe_p_typed
    by_cases hpre : (if _h : plen ≤ 0 then true else if _h : plen > 4096 then true else
        !zip_checked_check_span_typed (aU8VecLenTyped buf) pos plen) = true
    · simp only [hpre, ↓reduceDIte]
    · simp only [hpre, Bool.false_eq_true, ↓reduceDIte]
      have hplen_pos : 0 < plen := by omega
      have hbadj : zip_checked_path_byte_bad_p_typed (zip_checked_get_u8_typed buf (pos + j)) = true := by
        unfold zip_checked_path_byte_bad_p_typed
        simp only [Bool.or_eq_true, decide_eq_true_eq]
        rcases hb with h | h | h | h
        · exact Or.inl (Or.inl (Or.inl h))
        · exact Or.inl (Or.inl (Or.inr h))
        · exact Or.inl (Or.inr h)
        · exact Or.inr h
      by_cases hdir : (if _h : plen > 1 then decide (zip_checked_get_u8_typed buf (pos + (plen - 1)) = 47) else false) = true
      · simp only [hdir, ↓reduceDIte]
        have hlast47 : zip_checked_get_u8_typed buf (pos + (plen - 1)) = 47 := by
          by_cases hgt1 : plen > 1
          · simp only [hgt1, ↓reduceDIte, decide_eq_true_eq] at hdir; exact hdir
          · simp only [hgt1, ↓reduceDIte, Bool.false_eq_true] at hdir
        have hjlt : j < plen - 1 := by
          by_cases hjeq : j = plen - 1
          · rw [hjeq, hlast47] at hbadj; exact False.elim (Bool.noConfusion hbadj)
          · omega
        have hk : ((plen - 1).toNat : Int) = plen - 1 := by omega
        have hres := path_safe_loop_false_of_bad_byte (plen - 1).toNat buf pos 0 j.toNat (by omega)
          (by rwa [show pos + (j.toNat : Int) = pos + j by omega])
        simpa only [hk] using hres
      · simp only [hdir, Bool.false_eq_true, ↓reduceDIte]
        have hk : (plen.toNat : Int) = plen := by omega
        have hres := path_safe_loop_false_of_bad_byte plen.toNat buf pos 0 j.toNat (by omega)
          (by rwa [show pos + (j.toNat : Int) = pos + j by omega])
        simpa only [hk] using hres
  · intro hlead
    unfold zip_checked_zip_path_safe_p_typed
    by_cases hpre : (if _h : plen ≤ 0 then true else if _h : plen > 4096 then true else
        !zip_checked_check_span_typed (aU8VecLenTyped buf) pos plen) = true
    · simp only [hpre, ↓reduceDIte]
    · simp only [hpre, Bool.false_eq_true, ↓reduceDIte]
      have hplen_pos : 0 < plen := by
        by_cases hle : plen ≤ 0
        · exfalso; apply hpre; simp only [hle, ↓reduceDIte]
        · omega
      by_cases hdir : (if _h : plen > 1 then decide (zip_checked_get_u8_typed buf (pos + (plen - 1)) = 47) else false) = true
      · simp only [hdir, ↓reduceDIte]
        have hgt1 : plen > 1 := by
          by_cases h : plen > 1
          · exact h
          · simp only [h, ↓reduceDIte, Bool.false_eq_true] at hdir
        unfold zip_checked_path_safe_loop_typed
        simp only [show ¬ (plen - 1 ≤ 0) by omega, ↓reduceDIte]
        rw [hlead]
        have hst : zip_checked_path_next_st_typed 47 0 = -1 := by decide
        rw [hst]; simp only [show (-1 : Int) < 0 by omega, ↓reduceDIte]
      · simp only [hdir, Bool.false_eq_true, ↓reduceDIte]
        unfold zip_checked_path_safe_loop_typed
        simp only [show ¬ (plen ≤ 0) by omega, ↓reduceDIte]
        rw [hlead]
        have hst : zip_checked_path_next_st_typed 47 0 = -1 := by decide
        rw [hst]; simp only [show (-1 : Int) < 0 by omega, ↓reduceDIte]
  · intro hge2 hd0 hd1 hend
    unfold zip_checked_zip_path_safe_p_typed
    by_cases hpre : (if _h : plen ≤ 0 then true else if _h : plen > 4096 then true else
        !zip_checked_check_span_typed (aU8VecLenTyped buf) pos plen) = true
    · simp only [hpre, ↓reduceDIte]
    · simp only [hpre, Bool.false_eq_true, ↓reduceDIte]
      by_cases hdir : (if _h : plen > 1 then decide (zip_checked_get_u8_typed buf (pos + (plen - 1)) = 47) else false) = true
      · simp only [hdir, ↓reduceDIte]
        have hlast47 : zip_checked_get_u8_typed buf (pos + (plen - 1)) = 47 := by
          simp only [show plen > 1 by omega, ↓reduceDIte, decide_eq_true_eq] at hdir; exact hdir
        have hgt2 : plen ≥ 3 := by
          by_cases hp2 : plen = 2
          · rw [hp2, show pos + (2 - 1) = pos + 1 by omega, hd1] at hlast47; omega
          · omega
        have hk : ((plen - 1).toNat : Int) = plen - 1 := by omega
        have hres := path_safe_loop_false_of_dotdot_at (plen - 1).toNat buf pos 0 0 (by omega)
          (Or.inl ⟨rfl, rfl⟩)
          (by simp only [Int.ofNat_zero, Int.add_zero]; exact hd0)
          (by simp only [Int.ofNat_zero, Int.add_zero]; exact hd1)
          (by rcases hend with hp2 | h47
              · omega
              · right; simp only [Int.ofNat_zero, Int.add_zero]; exact h47)
        simpa only [hk] using hres
      · simp only [hdir, Bool.false_eq_true, ↓reduceDIte]
        have hk : (plen.toNat : Int) = plen := by omega
        have hres := path_safe_loop_false_of_dotdot_at plen.toNat buf pos 0 0 (by omega)
          (Or.inl ⟨rfl, rfl⟩)
          (by simp only [Int.ofNat_zero, Int.add_zero]; exact hd0)
          (by simp only [Int.ofNat_zero, Int.add_zero]; exact hd1)
          (by rcases hend with hp2 | h47
              · left; omega
              · right; simp only [Int.ofNat_zero, Int.add_zero]; exact h47)
        simpa only [hk] using hres
  · intro j hj0 hj2 hprev hd0 hd1 hend
    unfold zip_checked_zip_path_safe_p_typed
    by_cases hpre : (if _h : plen ≤ 0 then true else if _h : plen > 4096 then true else
        !zip_checked_check_span_typed (aU8VecLenTyped buf) pos plen) = true
    · simp only [hpre, ↓reduceDIte]
    · simp only [hpre, Bool.false_eq_true, ↓reduceDIte]
      by_cases hdir : (if _h : plen > 1 then decide (zip_checked_get_u8_typed buf (pos + (plen - 1)) = 47) else false) = true
      · simp only [hdir, ↓reduceDIte]
        have hlast47 : zip_checked_get_u8_typed buf (pos + (plen - 1)) = 47 := by
          simp only [show plen > 1 by omega, ↓reduceDIte, decide_eq_true_eq] at hdir; exact hdir
        have hjlt : j + 2 ≤ plen - 1 := by
          by_cases hjeq : j + 1 = plen - 1
          · rw [← hjeq, show pos + (j + 1) = pos + j + 1 by omega, hd1] at hlast47; omega
          · omega
        have hk : ((plen - 1).toNat : Int) = plen - 1 := by omega
        have hres := path_safe_loop_false_of_dotdot_at (plen - 1).toNat buf pos 0 j.toNat (by omega)
          (Or.inr ⟨by omega, by rwa [show pos + (j.toNat : Int) - 1 = pos + j - 1 by omega]⟩)
          (by rwa [show pos + (j.toNat : Int) = pos + j by omega])
          (by rwa [show pos + (j.toNat : Int) + 1 = pos + j + 1 by omega])
          (by rcases hend with hlen | h47
              · omega
              · by_cases heq : j + 2 = plen - 1
                · left; omega
                · right; rwa [show pos + (j.toNat : Int) + 2 = pos + j + 2 by omega])
        simpa only [hk] using hres
      · simp only [hdir, Bool.false_eq_true, ↓reduceDIte]
        have hk : (plen.toNat : Int) = plen := by omega
        have hres := path_safe_loop_false_of_dotdot_at plen.toNat buf pos 0 j.toNat (by omega)
          (Or.inr ⟨by omega, by rwa [show pos + (j.toNat : Int) - 1 = pos + j - 1 by omega]⟩)
          (by rwa [show pos + (j.toNat : Int) = pos + j by omega])
          (by rwa [show pos + (j.toNat : Int) + 1 = pos + j + 1 by omega])
          (by rcases hend with hlen | h47
              · left; omega
              · right; rwa [show pos + (j.toNat : Int) + 2 = pos + j + 2 by omega])
        simpa only [hk] using hres
  · intro comp uncomp hslash hnz
    unfold zip_checked_entry_name_safe_p_typed
    split
    · rfl
    · have hcond :
          ((decide (zip_checked_get_u8_typed buf (pos + (plen - 1)) = 47)) &&
           ((decide (comp > 0)) || (decide (uncomp > 0)))) = true := by
        rw [hslash]
        simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
        exact ⟨trivial, hnz⟩
      simp only [hcond, ↓reduceDIte]

/-- Universal Theorem 6: compression method allowlist and `STORED` (`method = 0`) size equality.
    `check-method-and-sizes` returns `0` iff either `method = 0 ∧ comp = uncomp` or
    `method = 8 ∧ ¬flag-set? flags 8`, and returns `-9` in every other case. -/
theorem zip_stored_comp_eq_uncomp_and_method_gate (method comp uncomp flags : Int) :
    (zip_checked_check_method_and_sizes_typed method comp uncomp flags = 0 ↔
      (method = 0 ∧ comp = uncomp) ∨
      (method = 8 ∧ zip_checked_flag_set_p_typed flags 8 = false)) ∧
    (zip_checked_check_method_and_sizes_typed method comp uncomp flags = 0 ∨
     zip_checked_check_method_and_sizes_typed method comp uncomp flags = -9) ∧
    (method = 0 → comp ≠ uncomp →
      zip_checked_check_method_and_sizes_typed method comp uncomp flags = -9) ∧
    (method ≠ 0 → method ≠ 8 →
      zip_checked_check_method_and_sizes_typed method comp uncomp flags = -9) := by
  unfold zip_checked_check_method_and_sizes_typed
  refine ⟨?_, ?_, ?_, ?_⟩
  · by_cases hm0 : method = 0
    · subst hm0
      by_cases heq : comp = uncomp
      · simp [heq]
      · simp [heq]
    · by_cases hm8 : method = 8
      · subst hm8
        cases hfs : zip_checked_flag_set_p_typed flags 8 <;> simp
      · simp [hm0, hm8]
  · by_cases hm0 : method = 0
    · subst hm0
      by_cases heq : comp = uncomp <;> simp [heq]
    · by_cases hm8 : method = 8
      · subst hm8
        cases hfs : zip_checked_flag_set_p_typed flags 8 <;>
          simp only [show ¬ ((8 : Int) = 0) by omega, ↓reduceDIte, Bool.not_false, Bool.not_true,
                     Bool.false_eq_true, true_or, or_true]
      · simp only [hm0, hm8, ↓reduceDIte, Bool.false_eq_true, or_true]
  · intro hm0 hne; simp [hm0, hne]
  · intro hm0 hm8; simp [hm0, hm8]

/-- Universal Theorem 7: overflow-free zip-bomb expansion ratio check exactness.
    For all non-negative `comp`, `uncomp`, `max_ratio`:
    - `comp = 0 ∧ uncomp > 0` is always flagged (`true`) even when `max_ratio = 0`;
    - when `max_ratio > 0` and `comp > 0`, `ratio-exceeded? comp uncomp max_ratio = true` holds
      if and only if `uncomp > comp * max_ratio`, computed via division without multiplying
      `comp * max_ratio` (preventing 61-bit overflow);
    - when `max_ratio = 0` and `comp > 0`, ratio checking is disabled (`false`). -/
theorem zip_ratio_exceeded_overflow_free_exact (comp uncomp max_ratio : Int)
    (hc : 0 ≤ comp) (hu : 0 ≤ uncomp) (hr : 0 ≤ max_ratio) :
    (comp = 0 → uncomp > 0 → zip_checked_ratio_exceeded_p_typed comp uncomp max_ratio = true) ∧
    (max_ratio > 0 → comp > 0 →
      (zip_checked_ratio_exceeded_p_typed comp uncomp max_ratio = true ↔ uncomp > comp * max_ratio)) ∧
    (max_ratio = 0 → comp > 0 →
      zip_checked_ratio_exceeded_p_typed comp uncomp max_ratio = false) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hc0 hu0
    unfold zip_checked_ratio_exceeded_p_typed
    simp [hc0, hu0]
  · intro hrpos hcpos
    unfold zip_checked_ratio_exceeded_p_typed
    have hnot1 : ((decide (comp = 0)) && (decide (uncomp > 0))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hnot1, Bool.false_eq_true, ↓reduceDIte]
    by_cases hu0 : uncomp = 0
    · subst hu0
      have hcond2 : ((decide (max_ratio ≤ 0)) || (decide ((0 : Int) = 0))) = true := by
        simp only [decide_true, Bool.or_true]
      rw [hcond2]
      simp only [↓reduceDIte]
      have hmul : 0 < comp * max_ratio := Int.mul_pos hcpos hrpos
      constructor
      · intro h; exact False.elim (Bool.noConfusion h)
      · intro h; omega
    · have hnot2 : ((decide (max_ratio ≤ 0)) || (decide (uncomp = 0))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hnot2, Bool.false_eq_true, ↓reduceDIte]
      have hfdiv : Int.fdiv uncomp max_ratio = uncomp / max_ratio := by
        simp only [Int.fdiv_eq_ediv, show 0 ≤ max_ratio by omega, true_or, ↓reduceIte, Int.sub_zero]
      have hfmod : Int.fmod uncomp max_ratio = uncomp % max_ratio := by
        simp only [Int.fmod_eq_emod, show 0 ≤ max_ratio by omega, true_or, ↓reduceIte, Int.add_zero]
      rw [hfdiv, hfmod]
      have hdm : max_ratio * (uncomp / max_ratio) + uncomp % max_ratio = uncomp :=
        Int.mul_ediv_add_emod uncomp max_ratio
      have hrem_nn : 0 ≤ uncomp % max_ratio := Int.emod_nonneg uncomp (by omega)
      have hrem_lt : uncomp % max_ratio < max_ratio := Int.emod_lt_of_pos uncomp hrpos
      simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
      constructor
      · rintro (hgt | ⟨heq, hrp⟩)
        · have h1 : (comp + 1) * max_ratio ≤ (uncomp / max_ratio) * max_ratio :=
            Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
          have h2 : max_ratio * (uncomp / max_ratio) = (uncomp / max_ratio) * max_ratio :=
            Int.mul_comm _ _
          have h3 : (comp + 1) * max_ratio = comp * max_ratio + max_ratio := by
            rw [Int.add_mul, Int.one_mul]
          omega
        · rw [heq, Int.mul_comm] at hdm; omega
      · intro hgt
        by_cases hlt : uncomp / max_ratio < comp
        · have h1 : (uncomp / max_ratio + 1) * max_ratio ≤ comp * max_ratio :=
            Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
          have h2 : (uncomp / max_ratio + 1) * max_ratio =
              max_ratio * (uncomp / max_ratio) + max_ratio := by
            rw [Int.add_mul, Int.one_mul, Int.mul_comm]
          omega
        · by_cases heq : uncomp / max_ratio = comp
          · right; refine ⟨heq, ?_⟩; rw [heq, Int.mul_comm] at hdm; omega
          · left; omega
  · intro hr0 hcpos
    unfold zip_checked_ratio_exceeded_p_typed
    have hnot1 : ((decide (comp = 0)) && (decide (uncomp > 0))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    have hcond2 : ((decide (max_ratio ≤ 0)) || (decide (uncomp = 0))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hnot1, hcond2, Bool.false_eq_true, ↓reduceDIte]

/-- Universal Theorem 8 (CVE-2017-13156 Android APK Janus, Contiguous Tiling & EOCD Ambiguity):
    - any valid-argument span `< 22` bytes universally returns `-2` (`find-eocd = -2`,
      `zip-validate-archive = -2`, `zip-valid? = false`);
    - any EOCD whose comment embeds `PK\x05\x06` (`comment-has-eocd-sig? = true`) is universally
      rejected with `-2` by `parse-eocd-into`;
    - `validate-archive-after-eocd` rejects any CD span mismatch (`cd_off + cd_sz != cd_end` or
      61-bit overflow) with `-4`;
    - for entry `0` when `FLAG-ALLOW-PREAMBLE` is unset, `entry-min-lfh-off` returns `-1`, which
      makes `finish-entry-into` universally reject any prepended Janus preamble (`lfh_off > 0`)
      with `-4`;
    - for any entry with `min_lfh_off > 0`, `finish-entry-into` universally rejects any inter-entry
      Janus gap (`lfh_off > min_lfh_off`) with `-4`;
    - after all CD entries, `scan-cd-loop` universally rejects any LFH-to-CD gap (`prev_end != cd_off`)
      with `-4`. -/
theorem zip_eocd_bounds_and_janus_preamble_gate
    (buf : List Int) (start end_ flags max_entries max_total max_ratio : Int) :
    (0 ≤ start → start ≤ end_ → end_ ≤ aU8VecLenTyped buf →
     0 ≤ flags → flags ≤ 31 →
     1 ≤ max_entries → max_entries ≤ 65536 →
     0 ≤ max_total → max_total ≤ zip_checked_max_fixnum_typed →
     0 ≤ max_ratio → max_ratio ≤ 1048576 →
     end_ - start < 22 →
      zip_checked_find_eocd_typed buf start (end_ - start) = -2 ∧
      zip_checked_zip_validate_archive_typed buf start end_ flags max_entries max_total max_ratio = -2 ∧
      zip_checked_zip_valid_p_typed buf start end_ flags max_entries max_total max_ratio = false) ∧
    (∀ span eoff : Int, ∀ mt : List Int,
      zip_checked_find_eocd_typed buf start span = eoff →
      zip_checked_comment_has_eocd_sig_p_typed buf start eoff span = true →
      zip_checked_parse_eocd_into_typed buf start span flags mt = zip_checked_meta_fail_typed mt (-2)) ∧
    (∀ span eoff : Int, ∀ mt : List Int,
      zip_checked_find_eocd_typed buf start span = eoff →
      0 ≤ eoff →
      zip_checked_comment_has_eocd_sig_p_typed buf start eoff span = false →
      zip_checked_flag_set_p_typed flags 1 = false →
      zip_checked_has_z64_locator_p_typed buf start eoff = true →
      zip_checked_parse_eocd_into_typed buf start span flags mt = zip_checked_meta_fail_typed mt (-3)) ∧
    (∀ mt : List Int,
      (zip_checked_add_bounded_typed (zip_checked_get_i64_typed mt 2) (zip_checked_get_i64_typed mt 3) < 0 ∨
       zip_checked_add_bounded_typed (zip_checked_get_i64_typed mt 2) (zip_checked_get_i64_typed mt 3) ≠
         zip_checked_get_i64_typed mt 5) →
      zip_checked_validate_archive_after_eocd_typed buf start (end_ - start) flags
        max_entries max_total max_ratio mt = zip_checked_meta_fail_typed mt (-4)) ∧
    (∀ prev_end : Int, zip_checked_flag_set_p_typed flags 2 = false →
      zip_checked_entry_min_lfh_off_typed 0 flags prev_end = -1) ∧
    (∀ cd_off cabs next_cd gpbf method crc nlen ext_attr name_off : Int,
      ∀ mt : List Int,
      zip_checked_get_i64_typed mt 1 > 0 →
      zip_checked_finish_entry_into_typed buf start cd_off cabs next_cd flags max_ratio (-1)
        gpbf method crc nlen ext_attr name_off mt = zip_checked_meta_fail_typed mt (-4)) ∧
    (∀ cd_off cabs next_cd min_lfh_off gpbf method crc nlen ext_attr name_off : Int,
      ∀ mt : List Int,
      min_lfh_off > 0 → zip_checked_get_i64_typed mt 1 > min_lfh_off →
      zip_checked_finish_entry_into_typed buf start cd_off cabs next_cd flags max_ratio min_lfh_off
        gpbf method crc nlen ext_attr name_off mt = zip_checked_meta_fail_typed mt (-4)) ∧
    (∀ span cd_off cd_sz cd_end eocd_off t_ent cd_pos idx first_lfh prev_end tc tu fs rem : Int,
      ∀ mt : List Int, ∀ hrem : rem ≥ 0,
      idx ≥ t_ent → cd_pos = cd_end → prev_end ≠ cd_off →
      zip_checked_scan_cd_loop_typed buf start span cd_off cd_sz cd_end eocd_off t_ent flags
        max_total max_ratio cd_pos idx first_lfh prev_end tc tu fs mt rem hrem =
        zip_checked_meta_fail_typed mt (-4)) := by
  have hbuf_nn : 0 ≤ aU8VecLenTyped buf := by unfold aU8VecLenTyped; exact Int.natCast_nonneg _
  have hmeta10 : aI64VecLenTyped zip_checked_zip_meta_new_typed = 10 := by decide
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hs0 hse he1 hf0 hf1 hme0 hme1 hmt0 hmt1 hmr0 hmr1 hshort
    have hfe : zip_checked_find_eocd_typed buf start (end_ - start) = -2 := by
      unfold zip_checked_find_eocd_typed; simp only [hshort, ↓reduceDIte]
    have hcb : zip_checked_check_bounds_typed (aU8VecLenTyped buf) start end_ = true := by
      unfold zip_checked_check_bounds_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : zip_checked_zip_flags_valid_p_typed flags = true := by
      unfold zip_checked_zip_flags_valid_p_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hv : zip_checked_zip_validate_archive_typed buf start end_ flags max_entries max_total max_ratio = -2 := by
      unfold zip_checked_zip_validate_archive_typed zip_checked_zip_validate_archive_into_typed
      simp only [hcb, hfv, hmeta10, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
                 show ¬ (max_entries < 1) by omega, show ¬ (max_entries > 65536) by omega,
                 show ¬ (max_total < 0) by omega, show ¬ (max_total > zip_checked_max_fixnum_typed) by omega,
                 show ¬ (max_ratio < 0) by omega, show ¬ (max_ratio > 1048576) by omega,
                 show ¬ ((10 : Int) < 10) by omega, decide_false]
      unfold zip_checked_parse_eocd_into_typed
      rw [hfe]
      simp only [show (-2 : Int) < 0 by omega, decide_true, Bool.true_or, ↓reduceDIte]
      have hfail := (zip_meta_fail_and_undersized_hygiene zip_checked_zip_meta_new_typed (-2)).2.2 (by omega)
      have hget0 : zip_checked_get_i64_typed
          (zip_checked_meta_fail_typed zip_checked_zip_meta_new_typed (-2)) 0 = -2 := by
        unfold zip_checked_get_i64_typed
        rw [(zip_meta_fail_and_undersized_hygiene zip_checked_zip_meta_new_typed (-2)).2.1, hmeta10]
        simp only [show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < 10))) = true by decide, ↓reduceDIte]
        exact hfail.2.1
      rw [hget0]
      simp only [show (-2 : Int) < 0 by omega, ↓reduceDIte]
      exact hfail.1
    exact ⟨hfe, hv, by unfold zip_checked_zip_valid_p_typed; rw [hv]; decide⟩
  · intro span eoff mt hfe hcmt
    unfold zip_checked_parse_eocd_into_typed
    dsimp only
    rw [hfe, hcmt]
    by_cases hneg : eoff < 0 <;> simp only [hneg, ↓reduceDIte]
  · intro span eoff mt hfe heoff hcmt hnoz64 hloc
    unfold zip_checked_parse_eocd_into_typed
    dsimp only
    rw [hfe, hcmt, hnoz64, hloc]
    simp only [show ¬ (eoff < 0) by omega, decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte,
               Bool.not_false, Bool.and_true, Bool.false_and]
    by_cases hsent : zip_checked_eocd_has_sentinel_p_typed
        (zip_checked_read_u16_typed buf (start + eoff + 4))
        (zip_checked_read_u16_typed buf (start + eoff + 6))
        (zip_checked_read_u16_typed buf (start + eoff + 8))
        (zip_checked_read_u16_typed buf (start + eoff + 10))
        (zip_checked_read_u32_typed buf (start + eoff + 12))
        (zip_checked_read_u32_typed buf (start + eoff + 16)) = true
    · simp only [hsent, ↓reduceDIte]
    · simp only [hsent, Bool.false_eq_true, ↓reduceDIte]
  · intro mt hcd
    unfold zip_checked_validate_archive_after_eocd_typed
    have hcond :
        ((decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed mt 2)
            (zip_checked_get_i64_typed mt 3) < 0)) ||
         (!(decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed mt 2)
            (zip_checked_get_i64_typed mt 3) = zip_checked_get_i64_typed mt 5)))) = true := by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]
      exact hcd
    simp only [hcond, ↓reduceDIte]
  · intro prev_end hno
    unfold zip_checked_entry_min_lfh_off_typed
    simp only [↓reduceDIte, hno, Bool.false_eq_true]
  · intro cd_off cabs next_cd gpbf method crc nlen ext_attr name_off mt hgt
    unfold zip_checked_finish_entry_into_typed
    have hcond : ((decide ((-1 : Int) = -1)) && (decide (zip_checked_get_i64_typed mt 1 > 0))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]
      exact ⟨trivial, hgt⟩
    dsimp only
    rw [hcond]
    simp only [↓reduceDIte]
  · intro cd_off cabs next_cd min_lfh_off gpbf method crc nlen ext_attr name_off mt hpos hgt
    unfold zip_checked_finish_entry_into_typed
    dsimp only
    have h1 : ((decide (min_lfh_off = -1)) && (decide (zip_checked_get_i64_typed mt 1 > 0))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; left; omega
    have h2 : ((decide (min_lfh_off > 0)) && (decide (zip_checked_get_i64_typed mt 1 < min_lfh_off))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; right; omega
    have h3 : ((decide (min_lfh_off > 0)) && (decide (zip_checked_get_i64_typed mt 1 > min_lfh_off))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨hpos, hgt⟩
    rw [h1, h2, h3]
    simp only [Bool.false_eq_true, ↓reduceDIte]
  · intro span cd_off cd_sz cd_end eocd_off t_ent cd_pos idx first_lfh prev_end tc tu fs rem mt hrem hdone hcd hgap
    conv => lhs; unfold zip_checked_scan_cd_loop_typed
    simp only [hdone, hcd, decide_true, Bool.not_true, Bool.false_eq_true, decide_eq_false hgap,
               Bool.not_false, ↓reduceDIte]

/-- Universal Theorem 9: checked STORED encoders (`zip-encode-stored-entry-into` and
    `zip-encode-single-file-archive-into`) return exact `-14` from their `-check` preflights
    and leave `dst` byte-for-byte untouched on every invalid argument, unsafe Zip-Slip path,
    non-zero-size directory, invalid CRC-32, or undersized `dst`; and size helpers match exact
    closed-form PKZIP byte counts `30 + name_len + data_len` and `98 + 2 * name_len + data_len`. -/
theorem zip_encoders_error_leave_dst_untouched
    (name data dst : List Int) (np nl dp dl crc32 doff : Int) :
    ((zip_checked_zip_encode_stored_entry_check_typed name np nl data dp dl crc32
        (aU8VecLenTyped dst) doff < 0) →
      zip_checked_zip_encode_stored_entry_check_typed name np nl data dp dl crc32
        (aU8VecLenTyped dst) doff = -14 ∧
      zip_checked_zip_encode_stored_entry_into_typed name np nl data dp dl crc32 dst doff = dst) ∧
    ((zip_checked_zip_encode_single_file_archive_check_typed name np nl data dp dl crc32
        (aU8VecLenTyped dst) doff < 0) →
      zip_checked_zip_encode_single_file_archive_check_typed name np nl data dp dl crc32
        (aU8VecLenTyped dst) doff = -14 ∧
      zip_checked_zip_encode_single_file_archive_into_typed name np nl data dp dl crc32 dst doff = dst) ∧
    (1 ≤ nl → nl ≤ 4096 → 0 ≤ dl → 30 + nl + dl ≤ 4294967294 →
      zip_checked_zip_stored_lfh_size_typed nl dl = 30 + nl + dl ∧
      zip_checked_zip_single_file_archive_size_typed nl dl = 98 + 2 * nl + dl) ∧
    (zip_checked_zip_stored_lfh_size_typed nl 4294967295 = -1 ∧
     (1 ≤ nl → nl ≤ 4096 → zip_checked_zip_single_file_archive_size_typed nl (4294967295 - 30 - nl) = -1)) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hneg
    have heq : zip_checked_zip_encode_stored_entry_check_typed name np nl data dp dl crc32
        (aU8VecLenTyped dst) doff = -14 := by
      unfold zip_checked_zip_encode_stored_entry_check_typed at hneg ⊢
      by_cases hc :
          (if _h : zip_checked_zip_stored_lfh_size_typed nl dl < 0 then true
           else if _h : crc32 < -1 then true
           else if _h : crc32 > 4294967295 then true
           else if _h : !zip_checked_check_span_typed (aU8VecLenTyped name) np nl then true
           else if _h : !zip_checked_check_span_typed (aU8VecLenTyped data) dp dl then true
           else if _h : !zip_checked_check_span_typed (aU8VecLenTyped dst) doff
               (zip_checked_zip_stored_lfh_size_typed nl dl) then true
           else !zip_checked_entry_name_safe_p_typed name np nl dl dl) = true
      · simp only [hc, ↓reduceDIte]
      · simp only [hc, Bool.false_eq_true, ↓reduceDIte] at hneg
        exfalso; apply hc; simp only [hneg, ↓reduceDIte]
    refine ⟨heq, ?_⟩
    unfold zip_checked_zip_encode_stored_entry_into_typed
    simp only [heq, show (-14 : Int) < 0 by omega, ↓reduceDIte]
  · intro hneg
    have heq : zip_checked_zip_encode_single_file_archive_check_typed name np nl data dp dl crc32
        (aU8VecLenTyped dst) doff = -14 := by
      unfold zip_checked_zip_encode_single_file_archive_check_typed at hneg ⊢
      by_cases hc :
          (if _h : zip_checked_zip_single_file_archive_size_typed nl dl < 0 then true
           else if _h : crc32 < -1 then true
           else if _h : crc32 > 4294967295 then true
           else if _h : !zip_checked_check_span_typed (aU8VecLenTyped name) np nl then true
           else if _h : !zip_checked_check_span_typed (aU8VecLenTyped data) dp dl then true
           else if _h : !zip_checked_check_span_typed (aU8VecLenTyped dst) doff
               (zip_checked_zip_single_file_archive_size_typed nl dl) then true
           else !zip_checked_entry_name_safe_p_typed name np nl dl dl) = true
      · simp only [hc, ↓reduceDIte]
      · simp only [hc, Bool.false_eq_true, ↓reduceDIte] at hneg
        exfalso; apply hc; simp only [hneg, ↓reduceDIte]
    refine ⟨heq, ?_⟩
    unfold zip_checked_zip_encode_single_file_archive_into_typed
    simp only [heq, show (-14 : Int) < 0 by omega, ↓reduceDIte]
  · intro hnl1 hnl2 hdl hsum
    have hlfh : zip_checked_zip_stored_lfh_size_typed nl dl = 30 + nl + dl := by
      unfold zip_checked_zip_stored_lfh_size_typed
      have hcond : ((((decide (nl < 1)) || (decide (nl > 4096))) || (decide (dl < 0))) ||
                    (decide (dl > 4294967294))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      rw [hcond]
      simp only [Bool.false_eq_true, ↓reduceDIte]
      unfold zip_checked_add_bounded_typed zip_checked_max_fixnum_typed
      simp only [show ¬ (30 + nl < 0) by omega, show ¬ (dl < 0) by omega,
                 show ¬ (30 + nl > 1152921504606846975 - dl) by omega,
                 decide_false, Bool.false_eq_true, ↓reduceDIte]
    refine ⟨hlfh, ?_⟩
    unfold zip_checked_zip_single_file_archive_size_typed
    dsimp only; rw [hlfh]
    have hcond : ((decide (30 + nl + dl < 0)) || (decide (30 + nl + dl > 4294967294))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    rw [hcond]
    simp only [Bool.false_eq_true, ↓reduceDIte]
    unfold zip_checked_add_bounded_typed zip_checked_max_fixnum_typed
    simp only [show ¬ (30 + nl + dl < 0) by omega, show ¬ ((46 + nl) + 22 < 0) by omega,
               show ¬ (30 + nl + dl > 1152921504606846975 - ((46 + nl) + 22)) by omega,
               decide_false, Bool.false_eq_true, ↓reduceDIte]
    omega
  · constructor
    · unfold zip_checked_zip_stored_lfh_size_typed
      simp only [show (4294967295 : Int) > 4294967294 by omega, decide_true, Bool.or_true, ↓reduceDIte]
    · intro hnl1 hnl2
      unfold zip_checked_zip_single_file_archive_size_typed zip_checked_zip_stored_lfh_size_typed
      have hc1 : ((((decide (nl < 1)) || (decide (nl > 4096))) || (decide (4294967295 - 30 - nl < 0))) ||
                  (decide (4294967295 - 30 - nl > 4294967294))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      rw [hc1]
      simp only [Bool.false_eq_true, ↓reduceDIte]
      unfold zip_checked_add_bounded_typed zip_checked_max_fixnum_typed
      simp only [show ¬ (30 + nl < 0) by omega, show ¬ (4294967295 - 30 - nl < 0) by omega,
                 show ¬ (30 + nl > 1152921504606846975 - (4294967295 - 30 - nl)) by omega,
                 decide_false, Bool.false_eq_true, ↓reduceDIte,
                 show (30 + nl) + (4294967295 - 30 - nl) = 4294967295 by omega,
                 show (4294967295 : Int) > 4294967294 by omega, decide_true, Bool.or_true]

/-! ## Section 2: Universal Algebraic, Wrapper-Propagation, Reuse, Cross-Validation,
    Monotonicity, Overlapping-LFH, LE-Integer & CRC-32 Range Theorems -/

private def metaEq10 (a b : List Int) : Prop :=
  10 ≤ aI64VecLenTyped a ∧ 10 ≤ aI64VecLenTyped b ∧
  ∀ i : Int, 0 ≤ i → i < 10 → aI64VecRefTyped a i = aI64VecRefTyped b i

private theorem metaEq10_get_i64 {a b : List Int} (h : metaEq10 a b) (i : Int)
    (hi0 : 0 ≤ i) (hi1 : i < 10) :
    zip_checked_get_i64_typed a i = zip_checked_get_i64_typed b i := by
  rcases h with ⟨ha, hb, href⟩
  unfold zip_checked_get_i64_typed
  have h1 : ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped a))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have h2 : ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped b))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [h1, h2, ↓reduceDIte]
  exact href i hi0 hi1

private theorem metaEq10_rc {a b : List Int} (h : metaEq10 a b) :
    zip_checked_zip_meta_rc_typed a = zip_checked_zip_meta_rc_typed b := by
  rcases h with ⟨ha, hb, href⟩
  unfold zip_checked_zip_meta_rc_typed
  simp only [show ¬ (aI64VecLenTyped a < 10) by omega, show ¬ (aI64VecLenTyped b < 10) by omega, ↓reduceDIte]
  exact metaEq10_get_i64 ⟨ha, hb, href⟩ 0 (by omega) (by omega)

private theorem metaEq10_write (a b : List Int) (ha : 10 ≤ aI64VecLenTyped a)
    (hb : 10 ≤ aI64VecLenTyped b) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    metaEq10 (zip_checked_meta_write_typed a s0 s1 s2 s3 s4 s5 s6 s7 s8 s9)
             (zip_checked_meta_write_typed b s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) := by
  have hla := meta_write_len a s0 s1 s2 s3 s4 s5 s6 s7 s8 s9
  have hlb := meta_write_len b s0 s1 s2 s3 s4 s5 s6 s7 s8 s9
  have hsa := meta_write_slot a s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 ha
  have hsb := meta_write_slot b s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 hb
  refine ⟨by omega, by omega, ?_⟩
  intro i hi0 hi1
  have hc : i = 0 ∨ i = 1 ∨ i = 2 ∨ i = 3 ∨ i = 4 ∨ i = 5 ∨ i = 6 ∨ i = 7 ∨ i = 8 ∨ i = 9 := by omega
  rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  · rw [hsa.1, hsb.1]
  · rw [hsa.2.1, hsb.2.1]
  · rw [hsa.2.2.1, hsb.2.2.1]
  · rw [hsa.2.2.2.1, hsb.2.2.2.1]
  · rw [hsa.2.2.2.2.1, hsb.2.2.2.2.1]
  · rw [hsa.2.2.2.2.2.1, hsb.2.2.2.2.2.1]
  · rw [hsa.2.2.2.2.2.2.1, hsb.2.2.2.2.2.2.1]
  · rw [hsa.2.2.2.2.2.2.2.1, hsb.2.2.2.2.2.2.2.1]
  · rw [hsa.2.2.2.2.2.2.2.2.1, hsb.2.2.2.2.2.2.2.2.1]
  · rw [hsa.2.2.2.2.2.2.2.2.2, hsb.2.2.2.2.2.2.2.2.2]

private theorem metaEq10_fail (a b : List Int) (ha : 10 ≤ aI64VecLenTyped a)
    (hb : 10 ≤ aI64VecLenTyped b) (err : Int) :
    metaEq10 (zip_checked_meta_fail_typed a err) (zip_checked_meta_fail_typed b err) := by
  unfold zip_checked_meta_fail_typed
  exact metaEq10_write a b ha hb err _ _ _ _ _ _ _ _ _

private theorem metaEq10_dite {p : Prop} [Decidable p] {a1 a2 b1 b2 : List Int}
    (ht : p → metaEq10 a1 b1) (hf : ¬p → metaEq10 a2 b2) :
    metaEq10 (if _h : p then a1 else a2) (if _h : p then b1 else b2) := by
  by_cases hp : p
  · simp only [hp, ↓reduceDIte]; exact ht hp
  · simp only [hp, ↓reduceDIte]; exact hf hp

private theorem parse_z64_eocd_metaEq10 (buf : List Int) (start eocd_off disk cd_disk d_ent t_ent cd_sz cd_off : Int)
    (a b : List Int) (ha : 10 ≤ aI64VecLenTyped a) (hb : 10 ≤ aI64VecLenTyped b) :
    metaEq10 (zip_checked_parse_z64_eocd_into_typed buf start eocd_off disk cd_disk d_ent t_ent cd_sz cd_off a)
             (zip_checked_parse_z64_eocd_into_typed buf start eocd_off disk cd_disk d_ent t_ent cd_sz cd_off b) := by
  unfold zip_checked_parse_z64_eocd_into_typed
  apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; exact metaEq10_write a b ha hb _ _ _ _ _ _ _ _ _ _

private theorem parse_eocd_metaEq10 (buf : List Int) (start span flags : Int)
    (a b : List Int) (ha : 10 ≤ aI64VecLenTyped a) (hb : 10 ≤ aI64VecLenTyped b) :
    metaEq10 (zip_checked_parse_eocd_into_typed buf start span flags a)
             (zip_checked_parse_eocd_into_typed buf start span flags b) := by
  unfold zip_checked_parse_eocd_into_typed
  apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; apply metaEq10_dite; · intro _; exact parse_z64_eocd_metaEq10 _ _ _ _ _ _ _ _ _ a b ha hb
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; exact metaEq10_write a b ha hb _ _ _ _ _ _ _ _ _ _

private theorem resolve_cd_z64_metaEq10 (buf : List Int) (ex_s ex_l flags rc ru ro rd : Int)
    (a b : List Int) (ha : 10 ≤ aI64VecLenTyped a) (hb : 10 ≤ aI64VecLenTyped b) :
    metaEq10 (zip_checked_resolve_cd_z64_into_typed buf ex_s ex_l flags rc ru ro rd a)
             (zip_checked_resolve_cd_z64_into_typed buf ex_s ex_l flags rc ru ro rd b) := by
  unfold zip_checked_resolve_cd_z64_into_typed
  apply metaEq10_dite; · intro _; exact metaEq10_fail a b ha hb _
  intro _; apply metaEq10_dite
  · intro _
    apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
    intro _; exact metaEq10_write a b ha hb _ _ _ _ _ _ _ _ _ _
  · intro _
    apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
    intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
    intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
    intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
    intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
    intro _; exact metaEq10_write a b ha hb _ _ _ _ _ _ _ _ _ _

private theorem finish_entry_metaEq10 (buf : List Int)
    (start cd_off cabs next_cd flags mr min_lfh gpbf meth crc nlen ea noff : Int)
    (a b : List Int) (h : metaEq10 a b) :
    metaEq10 (zip_checked_finish_entry_into_typed buf start cd_off cabs next_cd flags mr min_lfh gpbf meth crc nlen ea noff a)
             (zip_checked_finish_entry_into_typed buf start cd_off cabs next_cd flags mr min_lfh gpbf meth crc nlen ea noff b) := by
  have h1 := metaEq10_get_i64 h 1 (by omega) (by omega)
  have h4 := metaEq10_get_i64 h 4 (by omega) (by omega)
  have h5 := metaEq10_get_i64 h 5 (by omega) (by omega)
  unfold zip_checked_finish_entry_into_typed
  dsimp only
  rw [h1, h4, h5]
  apply metaEq10_dite; . intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; apply metaEq10_dite; · intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; apply metaEq10_dite; · intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; apply metaEq10_dite; · intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; exact metaEq10_write a b h.1 h.2.1 _ _ _ _ _ _ _ _ _ _

private theorem validate_entry_core_metaEq10 (buf : List Int)
    (start cd_off cd_end cd_pos flags mr min_lfh : Int)
    (a b : List Int) (ha : 10 ≤ aI64VecLenTyped a) (hb : 10 ≤ aI64VecLenTyped b) :
    metaEq10 (zip_checked_validate_entry_core_into_typed buf start cd_off cd_end cd_pos flags mr min_lfh a)
             (zip_checked_validate_entry_core_into_typed buf start cd_off cd_end cd_pos flags mr min_lfh b) := by
  unfold zip_checked_validate_entry_core_into_typed
  apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _
  dsimp only
  let cabs := start + cd_pos
  have hr := resolve_cd_z64_metaEq10 buf
    ((cabs + 46) + zip_checked_read_u16_typed buf (cabs + 28))
    (zip_checked_read_u16_typed buf (cabs + 30))
    flags
    (zip_checked_read_u32_typed buf (cabs + 20))
    (zip_checked_read_u32_typed buf (cabs + 24))
    (zip_checked_read_u32_typed buf (cabs + 42))
    (zip_checked_read_u16_typed buf (cabs + 34))
    a b ha hb
  have h0 := metaEq10_get_i64 hr 0 (by omega) (by omega)
  rw [h0]
  apply metaEq10_dite
  · intro _; exact hr
  · intro _; exact finish_entry_metaEq10 buf start cd_off _ _ flags mr min_lfh _ _ _ _ _ _ _ _ hr

private theorem scan_cd_loop_metaEq10 (k : Nat) :
    ∀ (buf : List Int) (start span cd_off cd_sz cd_end eocd_off t_ent flags mtu mr
       cd_pos idx first_lfh prev_end tc tu fs : Int) (a b : List Int),
    10 ≤ aI64VecLenTyped a → 10 ≤ aI64VecLenTyped b →
    metaEq10 (zip_checked_scan_cd_loop_typed buf start span cd_off cd_sz cd_end eocd_off t_ent flags mtu mr
                cd_pos idx first_lfh prev_end tc tu fs a (k : Int) (by omega))
             (zip_checked_scan_cd_loop_typed buf start span cd_off cd_sz cd_end eocd_off t_ent flags mtu mr
                cd_pos idx first_lfh prev_end tc tu fs b (k : Int) (by omega)) := by
  induction k with
  | zero =>
    intro buf start span cd_off cd_sz cd_end eocd_off t_ent flags mtu mr cd_pos idx first_lfh prev_end tc tu fs a b ha hb
    unfold zip_checked_scan_cd_loop_typed
    apply metaEq10_dite
    · intro _; apply metaEq10_dite; · intro _; exact metaEq10_fail a b ha hb (-5)
      intro _; apply metaEq10_dite; · intro _; exact metaEq10_fail a b ha hb (-4)
      intro _; exact metaEq10_write a b ha hb _ _ _ _ _ _ _ _ _ _
    · intro _; simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
      exact metaEq10_fail a b ha hb (-5)
  | succ m ih =>
    intro buf start span cd_off cd_sz cd_end eocd_off t_ent flags mtu mr cd_pos idx first_lfh prev_end tc tu fs a b ha hb
    unfold zip_checked_scan_cd_loop_typed
    apply metaEq10_dite
    · intro _; apply metaEq10_dite; · intro _; exact metaEq10_fail a b ha hb (-5)
      intro _; apply metaEq10_dite; · intro _; exact metaEq10_fail a b ha hb (-4)
      intro _; exact metaEq10_write a b ha hb _ _ _ _ _ _ _ _ _ _
    · intro _
      simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte]
      have hm1 := validate_entry_core_metaEq10 buf start cd_off cd_end cd_pos flags mr
        (zip_checked_entry_min_lfh_off_typed idx flags prev_end) a b ha hb
      have h0 := metaEq10_get_i64 hm1 0 (by omega) (by omega)
      have h1 := metaEq10_get_i64 hm1 1 (by omega) (by omega)
      have h2 := metaEq10_get_i64 hm1 2 (by omega) (by omega)
      have h4 := metaEq10_get_i64 hm1 4 (by omega) (by omega)
      have h5 := metaEq10_get_i64 hm1 5 (by omega) (by omega)
      rw [h0]
      apply metaEq10_dite
      · intro _; exact hm1
      · intro _
        rw [h1, h2, h4, h5]
        apply metaEq10_dite
        · intro _; exact metaEq10_fail _ _ hm1.1 hm1.2.1 (-13)
        · intro _
          have hsub : (↑(m + 1) : Int) - 1 = (m : Int) := by omega
          simpa only [hsub] using ih buf start span cd_off cd_sz cd_end eocd_off t_ent flags mtu mr
            _ (idx + 1) _ _ _ _ _ _ _ hm1.1 hm1.2.1

/-- Universal Theorem 10: exact wrapper propagation (`zip-validate-archive` and `zip-valid?`)
    AND complete metadata-vector reuse independence: for ANY caller-supplied `mt` with
    `len(mt) >= 10` (regardless of stale contents in slots `0..9`), `zip-validate-archive-into`
    overwrites every slot `0..9` identically to a fresh `zip-meta-new` vector and yields the
    exact same return code as `zip-validate-archive`. -/
theorem zip_wrapper_propagation_exact
    (buf : List Int) (start end_ flags max_entries max_total max_ratio : Int) (mt : List Int) :
    (zip_checked_zip_validate_archive_typed buf start end_ flags max_entries max_total max_ratio =
      zip_checked_zip_meta_rc_typed
        (zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio
          zip_checked_zip_meta_new_typed)) ∧
    (zip_checked_zip_valid_p_typed buf start end_ flags max_entries max_total max_ratio = true ↔
      zip_checked_zip_validate_archive_typed buf start end_ flags max_entries max_total max_ratio ≥ 0) ∧
    (10 ≤ aI64VecLenTyped mt →
      zip_checked_zip_meta_rc_typed
        (zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio mt) =
      zip_checked_zip_validate_archive_typed buf start end_ flags max_entries max_total max_ratio ∧
      ∀ i : Int, 0 ≤ i → i < 10 →
        aI64VecRefTyped
          (zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio mt) i =
        aI64VecRefTyped
          (zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio
            zip_checked_zip_meta_new_typed) i) := by
  refine ⟨rfl, ?_, ?_⟩
  · unfold zip_checked_zip_valid_p_typed; simp only [decide_eq_true_eq]
  · intro hmt
    have hnew : 10 ≤ aI64VecLenTyped zip_checked_zip_meta_new_typed := by decide
    have heq10 : metaEq10
        (zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio mt)
        (zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio
          zip_checked_zip_meta_new_typed) := by
      unfold zip_checked_zip_validate_archive_into_typed
      have hlen1 : ¬ (aI64VecLenTyped mt < 10) := by omega
      have hlen2 : ¬ (aI64VecLenTyped zip_checked_zip_meta_new_typed < 10) := by omega
      simp only [decide_eq_false hlen1, decide_eq_false hlen2]
      by_cases hbad :
          (if _h : !zip_checked_check_bounds_typed (aU8VecLenTyped buf) start end_ then true
           else if _h : !zip_checked_zip_flags_valid_p_typed flags then true
           else if _h : max_entries < 1 then true
           else if _h : max_entries > 65536 then true
           else if _h : max_total < 0 then true
           else if _h : max_total > zip_checked_max_fixnum_typed then true
           else if _h : max_ratio < 0 then true
           else if _h : max_ratio > 1048576 then true
           else false) = true
      · simp only [hbad, ↓reduceDIte]
        exact metaEq10_fail mt zip_checked_zip_meta_new_typed hmt hnew (-1)
      · simp only [hbad, Bool.false_eq_true, ↓reduceDIte]
        have hpe := parse_eocd_metaEq10 buf start (end_ - start) flags mt zip_checked_zip_meta_new_typed hmt hnew
        have h0 := metaEq10_get_i64 hpe 0 (by omega) (by omega)
        by_cases hpe0 : zip_checked_get_i64_typed
            (zip_checked_parse_eocd_into_typed buf start (end_ - start) flags zip_checked_zip_meta_new_typed) 0 < 0
        · have hpe0' : zip_checked_get_i64_typed
              (zip_checked_parse_eocd_into_typed buf start (end_ - start) flags mt) 0 < 0 := by omega
          simp only [hpe0, hpe0', ↓reduceDIte]; exact hpe
        · have hpe0' : ¬ (zip_checked_get_i64_typed
              (zip_checked_parse_eocd_into_typed buf start (end_ - start) flags mt) 0 < 0) := by omega
          simp only [hpe0, hpe0', ↓reduceDIte]
          unfold zip_checked_validate_archive_after_eocd_typed
          have h1 := metaEq10_get_i64 hpe 1 (by omega) (by omega)
          have h2 := metaEq10_get_i64 hpe 2 (by omega) (by omega)
          have h3 := metaEq10_get_i64 hpe 3 (by omega) (by omega)
          have h4 := metaEq10_get_i64 hpe 4 (by omega) (by omega)
          have h5 := metaEq10_get_i64 hpe 5 (by omega) (by omega)
          have h9 := metaEq10_get_i64 hpe 9 (by omega) (by omega)
          dsimp only
          generalize hp1 : zip_checked_parse_eocd_into_typed buf start (end_ - start) flags mt = pe1 at hpe h1 h2 h3 h4 h5 h9 ⊢
          generalize hp2 : zip_checked_parse_eocd_into_typed buf start (end_ - start) flags zip_checked_zip_meta_new_typed = pe2 at hpe h1 h2 h3 h4 h5 h9 ⊢
          by_cases hcd : ((decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe2 2)
              (zip_checked_get_i64_typed pe2 3) < 0)) ||
              !(decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe2 2)
              (zip_checked_get_i64_typed pe2 3) = zip_checked_get_i64_typed pe2 5))) = true
          · have hcd' : ((decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe1 2)
                (zip_checked_get_i64_typed pe1 3) < 0)) ||
                !(decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe1 2)
                (zip_checked_get_i64_typed pe1 3) = zip_checked_get_i64_typed pe1 5))) = true := by
              rwa [h2, h3, h5]
            simp only [hcd, hcd', ↓reduceDIte]; exact metaEq10_fail pe1 pe2 hpe.1 hpe.2.1 (-4)
          · have hcd' : ¬ (((decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe1 2)
                (zip_checked_get_i64_typed pe1 3) < 0)) ||
                !(decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe1 2)
                (zip_checked_get_i64_typed pe1 3) = zip_checked_get_i64_typed pe1 5))) = true) := by
              rwa [h2, h3, h5]
            simp only [hcd, hcd', Bool.false_eq_true, ↓reduceDIte]
            by_cases htn : zip_checked_get_i64_typed pe2 1 < 0
            · have htn' : zip_checked_get_i64_typed pe1 1 < 0 := by omega
              simp only [htn, htn', ↓reduceDIte]; exact metaEq10_fail pe1 pe2 hpe.1 hpe.2.1 (-2)
            · have htn' : ¬ (zip_checked_get_i64_typed pe1 1 < 0) := by omega
              simp only [htn, htn', ↓reduceDIte]
              by_cases hme : zip_checked_get_i64_typed pe2 1 > max_entries
              · have hme' : zip_checked_get_i64_typed pe1 1 > max_entries := by omega
                simp only [hme, hme', ↓reduceDIte]; exact metaEq10_fail pe1 pe2 hpe.1 hpe.2.1 (-13)
              · have hme' : ¬ (zip_checked_get_i64_typed pe1 1 > max_entries) := by omega
                simp only [hme, hme', ↓reduceDIte]
                by_cases hz : zip_checked_get_i64_typed pe2 1 = 0
                · have hz' : zip_checked_get_i64_typed pe1 1 = 0 := by omega
                  simp only [hz, hz', ↓reduceDIte]
                  rw [h2, h3, h4, h9]
                  apply metaEq10_dite; · intro _; exact metaEq10_fail pe1 pe2 hpe.1 hpe.2.1 (-5)
                  intro _; apply metaEq10_dite; · intro _; exact metaEq10_fail pe1 pe2 hpe.1 hpe.2.1 (-4)
                  intro _; exact metaEq10_write pe1 pe2 hpe.1 hpe.2.1 _ _ _ _ _ _ _ _ _ _
                · have hz' : ¬ (zip_checked_get_i64_typed pe1 1 = 0) := by omega
                  simp only [hz, hz', ↓reduceDIte]
                  have hr2 : ((zip_checked_get_i64_typed pe2 1 + 1).toNat : Int) = zip_checked_get_i64_typed pe2 1 + 1 := by omega
                  have hsc := scan_cd_loop_metaEq10 (zip_checked_get_i64_typed pe2 1 + 1).toNat
                    buf start (end_ - start)
                    (zip_checked_get_i64_typed pe2 2) (zip_checked_get_i64_typed pe2 3)
                    (zip_checked_get_i64_typed pe2 5) (zip_checked_get_i64_typed pe2 4)
                    (zip_checked_get_i64_typed pe2 1) flags max_total max_ratio
                    (zip_checked_get_i64_typed pe2 2) 0 0 0 0 0
                    (zip_checked_get_i64_typed pe2 9) pe1 pe2 hpe.1 hpe.2.1
                  simpa only [h1, h2, h3, h4, h5, h9, hr2] using hsc
    exact ⟨metaEq10_rc heq10, heq10.2.2⟩

/-- Universal Theorem 11: GPBF encryption & data-descriptor gate (`-8`), host-agnostic POSIX mode
    gate (`-11`), and symlink target validation (`-11` non-STORED, `-10` unsafe target).
    - Any encryption bit (`0`, `6`, `13`, mask `8257 = 0x2041`) is unconditionally rejected with `-8`;
    - GPBF bit 3 (`8`) without `FLAG-ALLOW-DATA-DESC` (`4`) is rejected with `-8`;
    - Across EVERY host (independent of `ver_made`), `ftype = (ext_attr >> 16) & 0xF000` allows
      `0` (DOS/no mode), `0x8000` (regular), `0x4000` (dir), allows `0xA000` (symlink) iff
      `FLAG-ALLOW-SYMLINKS` (`16`) is set, and rejects every other mode (FIFO/CHR/BLK/SOCK/unknown);
    - When `ext_attr` is a symlink (`0xA000`), `check-symlink-target` requires STORED (`method = 0`,
      else `-11`) and a `zip-path-safe?` downward relative target payload (else `-10`). -/
theorem zip_gpbf_and_unix_mode_gates (gpbf flags ext_attr : Int) :
    (aFxAndInt gpbf 8257 ≠ 0 → zip_checked_check_gpbf_typed gpbf flags = -8) ∧
    (zip_checked_flag_set_p_typed gpbf 8 = true →
     zip_checked_flag_set_p_typed flags 4 = false →
      zip_checked_check_gpbf_typed gpbf flags = -8) ∧
    (aFxAndInt gpbf 8257 = 0 →
     (zip_checked_flag_set_p_typed gpbf 8 = false ∨ zip_checked_flag_set_p_typed flags 4 = true) →
      zip_checked_check_gpbf_typed gpbf flags = 0) ∧
    ((let ft := aFxAndInt (aFxShrInt ext_attr 16) 61440
      ft = 0 ∨ ft = 32768 ∨ ft = 16384) →
      zip_checked_unix_mode_ok_p_typed ext_attr flags = true) ∧
    (aFxAndInt (aFxShrInt ext_attr 16) 61440 = 40960 →
      zip_checked_unix_symlink_p_typed ext_attr = true ∧
      zip_checked_unix_mode_ok_p_typed ext_attr flags = zip_checked_flag_set_p_typed flags 16) ∧
    ((let ft := aFxAndInt (aFxShrInt ext_attr 16) 61440
      ft ≠ 0 ∧ ft ≠ 32768 ∧ ft ≠ 16384 ∧ ft ≠ 40960) →
      zip_checked_unix_mode_ok_p_typed ext_attr flags = false) ∧
    (∀ buf : List Int, ∀ start data_off method comp : Int,
      zip_checked_unix_symlink_p_typed ext_attr = true →
      (method ≠ 0 → zip_checked_check_symlink_target_typed buf start data_off method comp ext_attr = -11) ∧
      (method = 0 → zip_checked_zip_path_safe_p_typed buf (start + data_off) comp = false →
        zip_checked_check_symlink_target_typed buf start data_off method comp ext_attr = -10)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro henc
    unfold zip_checked_check_gpbf_typed
    simp only [decide_eq_false henc, Bool.not_false, ↓reduceDIte]
  · intro hdd hno
    unfold zip_checked_check_gpbf_typed
    by_cases henc : aFxAndInt gpbf 8257 = 0
    · simp only [henc, decide_true, Bool.not_true, Bool.false_eq_true, hdd, hno, Bool.not_false, ↓reduceDIte]
    · simp only [decide_eq_false henc, Bool.not_false, ↓reduceDIte]
  · intro hnoenc hok
    unfold zip_checked_check_gpbf_typed
    simp only [hnoenc, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rcases hok with h | h
    · simp only [h, Bool.false_eq_true, ↓reduceDIte]
    · simp only [h, Bool.not_true, dite_eq_ite, ite_self, Bool.false_eq_true, ↓reduceIte]
  · intro hok
    unfold zip_checked_unix_mode_ok_p_typed
    dsimp only
    rcases hok with h | h | h <;> rw [h] <;> simp only [decide_true, Bool.true_or, Bool.or_true, ↓reduceDIte]
  · intro hsym
    constructor
    · unfold zip_checked_unix_symlink_p_typed
      simp only [hsym, decide_true]
    · unfold zip_checked_unix_mode_ok_p_typed
      dsimp only
      rw [hsym]
      simp only [show ¬ ((40960 : Int) = 0) by decide, show ¬ ((40960 : Int) = 32768) by decide,
                 show ¬ ((40960 : Int) = 16384) by decide, decide_false, Bool.or_self,
                 Bool.false_eq_true, ↓reduceDIte]
  · intro hbad
    rcases hbad with ⟨h0, hreg, hdir, hlnk⟩
    unfold zip_checked_unix_mode_ok_p_typed
    dsimp only
    have hc1 : (((decide (aFxAndInt (aFxShrInt ext_attr 16) 61440 = 0)) ||
                 (decide (aFxAndInt (aFxShrInt ext_attr 16) 61440 = 32768))) ||
                (decide (aFxAndInt (aFxShrInt ext_attr 16) 61440 = 16384))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; exact ⟨⟨h0, hreg⟩, hdir⟩
    rw [hc1]
    simp only [Bool.false_eq_true, hlnk, ↓reduceDIte]
  · intro buf start data_off method comp hsym
    constructor
    · intro hne
      unfold zip_checked_check_symlink_target_typed
      simp only [hsym, Bool.not_true, Bool.false_eq_true, decide_eq_false hne, Bool.not_false, ↓reduceDIte]
    · intro h0 hbad
      unfold zip_checked_check_symlink_target_typed
      simp only [hsym, h0, hbad, Bool.not_true, Bool.false_eq_true, decide_true, Bool.not_false, ↓reduceDIte]

/-- Universal Theorem 12: LFH vs CD cross-validation impossibility (`-6` and `-7`).
    - Any OOB/truncated LFH or bad LFH signature (`!= 0x04034b50`) universally returns `-6`;
    - Any LFH/CD mismatch on GPBF, compression method, filename length, or filename bytes
      universally returns `-7`;
    - When GPBF bit 3 is unset and LFH carries no ZIP64 sentinels, any LFH/CD mismatch on
      CRC-32, compressed size, or uncompressed size universally returns `-7`. -/
theorem zip_lfh_cd_cross_validation_impossibility
    (buf : List Int) (start cd_off lfh_off flags cd_gpbf cd_method cd_crc cd_comp cd_uncomp cd_name_abs cd_nlen : Int) :
    ((lfh_off < 0 ∨ lfh_off > cd_off ∨ cd_off - lfh_off < 30) →
      zip_checked_validate_lfh_typed buf start cd_off lfh_off flags cd_gpbf cd_method cd_crc cd_comp cd_uncomp cd_name_abs cd_nlen = -6) ∧
    (0 ≤ lfh_off → lfh_off ≤ cd_off → 30 ≤ cd_off - lfh_off →
     zip_checked_read_u32_typed buf (start + lfh_off) ≠ 67324752 →
      zip_checked_validate_lfh_typed buf start cd_off lfh_off flags cd_gpbf cd_method cd_crc cd_comp cd_uncomp cd_name_abs cd_nlen = -6) ∧
    (0 ≤ lfh_off → lfh_off ≤ cd_off → 30 ≤ cd_off - lfh_off →
     zip_checked_read_u32_typed buf (start + lfh_off) = 67324752 →
     30 + zip_checked_read_u16_typed buf (start + lfh_off + 26) +
       zip_checked_read_u16_typed buf (start + lfh_off + 28) ≤ cd_off - lfh_off →
     (zip_checked_read_u16_typed buf (start + lfh_off + 6) ≠ cd_gpbf ∨
      zip_checked_read_u16_typed buf (start + lfh_off + 8) ≠ cd_method ∨
      zip_checked_read_u16_typed buf (start + lfh_off + 26) ≠ cd_nlen ∨
      zip_checked_slice_eq_p_typed buf (start + lfh_off + 30) cd_name_abs cd_nlen = false) →
      zip_checked_validate_lfh_typed buf start cd_off lfh_off flags cd_gpbf cd_method cd_crc cd_comp cd_uncomp cd_name_abs cd_nlen = -7) ∧
    (∀ labs lex_s lex_l data_end : Int,
     zip_checked_find_z64_extra_typed buf lex_s lex_l = -2 →
     zip_checked_read_u32_typed buf (labs + 18) ≠ 4294967295 →
     zip_checked_read_u32_typed buf (labs + 22) ≠ 4294967295 →
     (zip_checked_read_u32_typed buf (labs + 14) ≠ cd_crc ∨
      zip_checked_read_u32_typed buf (labs + 18) ≠ cd_comp ∨
      zip_checked_read_u32_typed buf (labs + 22) ≠ cd_uncomp) →
      zip_checked_check_lfh_sizes_and_dd_typed buf start labs lex_s lex_l data_end cd_off flags false cd_crc cd_comp cd_uncomp = -7) ∧
    (∀ labs lex_s lex_l data_end : Int, ∀ has_dd : Bool,
     (zip_checked_find_z64_extra_typed buf lex_s lex_l = -3 ∨
      zip_checked_find_z64_extra_typed buf lex_s lex_l = -10) →
      zip_checked_check_lfh_sizes_and_dd_typed buf start labs lex_s lex_l data_end cd_off flags has_dd cd_crc cd_comp cd_uncomp =
        zip_checked_find_z64_extra_typed buf lex_s lex_l) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hoob
    unfold zip_checked_validate_lfh_typed
    have hcond : (((decide (lfh_off < 0)) || (decide (lfh_off > cd_off))) || (decide (cd_off - lfh_off < 30))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hoob with h | h | h
      · exact Or.inl (Or.inl h)
      · exact Or.inl (Or.inr h)
      · exact Or.inr h
    simp only [hcond, ↓reduceDIte]
  · intro h0 h1 h30 hsig
    unfold zip_checked_validate_lfh_typed
    have hcond : (((decide (lfh_off < 0)) || (decide (lfh_off > cd_off))) || (decide (cd_off - lfh_off < 30))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hcond, Bool.false_eq_true, ↓reduceDIte]
    simp only [decide_eq_false hsig, Bool.not_false, ↓reduceDIte]
  · intro h0 h1 h30 hsig hfit hmis
    unfold zip_checked_validate_lfh_typed
    have hcond : (((decide (lfh_off < 0)) || (decide (lfh_off > cd_off))) || (decide (cd_off - lfh_off < 30))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hcond, Bool.false_eq_true, ↓reduceDIte]
    simp only [hsig, decide_true, Bool.not_true, Bool.false_eq_true,
               show ¬ (30 + zip_checked_read_u16_typed buf (start + lfh_off + 26) +
                       zip_checked_read_u16_typed buf (start + lfh_off + 28) > cd_off - lfh_off) by omega,
               ↓reduceDIte]
    have hbad :
        (if _h : !decide (zip_checked_read_u16_typed buf (start + lfh_off + 6) = cd_gpbf) then true
         else if _h : !decide (zip_checked_read_u16_typed buf (start + lfh_off + 8) = cd_method) then true
         else if _h : !decide (zip_checked_read_u16_typed buf (start + lfh_off + 26) = cd_nlen) then true
         else !zip_checked_slice_eq_p_typed buf (start + lfh_off + 30) cd_name_abs cd_nlen) = true := by
      rcases hmis with h | h | h | h
      · exact or_ite_true (Or.inl (by simp only [decide_eq_false h, Bool.not_false]))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inl (by simp only [decide_eq_false h, Bool.not_false]))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inl (by simp only [decide_eq_false h, Bool.not_false]))))))
      · exact or_ite_true (Or.inr (or_ite_true (Or.inr (or_ite_true (Or.inr (by simp only [h, Bool.not_false]))))))
    rw [hbad]; simp only [↓reduceDIte]
  · intro labs lex_s lex_l data_end hzpos hns1 hns2 hmis
    unfold zip_checked_check_lfh_sizes_and_dd_typed
    dsimp only
    rw [hzpos]
    have hsent : ((decide (zip_checked_read_u32_typed buf (labs + 18) = 4294967295)) ||
                  (decide (zip_checked_read_u32_typed buf (labs + 22) = 4294967295))) = false := by
      simp only [decide_eq_false hns1, decide_eq_false hns2, Bool.false_or]
    have hnot : (((decide (zip_checked_read_u32_typed buf (labs + 14) = cd_crc)) &&
                  (decide (zip_checked_read_u32_typed buf (labs + 18) = cd_comp))) &&
                 (decide (zip_checked_read_u32_typed buf (labs + 22) = cd_uncomp))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
      rcases hmis with h | h | h
      · exact Or.inl (Or.inl h)
      · exact Or.inl (Or.inr h)
      · exact Or.inr h
    rw [hsent]
    simp only [show ¬ ((-2 : Int) = -3) by decide, show ¬ ((-2 : Int) = -10) by decide,
               decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte, hnot]
  · intro labs lex_s lex_l data_end has_dd herr
    unfold zip_checked_check_lfh_sizes_and_dd_typed
    dsimp only
    rcases herr with h | h <;> rw [h] <;> simp only [decide_true, Bool.true_or, Bool.or_true, ↓reduceDIte]

/-- Universal Theorem 13: overlapping-LFH and out-of-order LFH impossibility (`-12`, blocking
    `zbsm.zip` overlapping-LFH zip-bombs). For every entry after index `0`, `entry-min-lfh-off`
    enforces `prev_end <= lfh_off`, and `finish-entry-into` universally fails closed with `-12`
    whenever `min_lfh_off > 0` and `lfh_off < min_lfh_off`. -/
theorem zip_overlapping_lfh_impossibility
    (buf : List Int) (start cd_off cabs next_cd flags max_ratio min_lfh_off
     gpbf method crc nlen ext_attr name_off idx prev_end : Int) (mt : List Int) :
    (idx ≠ 0 → zip_checked_entry_min_lfh_off_typed idx flags prev_end = prev_end) ∧
    (min_lfh_off > 0 → zip_checked_get_i64_typed mt 1 < min_lfh_off →
      zip_checked_finish_entry_into_typed buf start cd_off cabs next_cd flags max_ratio min_lfh_off
        gpbf method crc nlen ext_attr name_off mt = zip_checked_meta_fail_typed mt (-12)) := by
  constructor
  · intro hnz
    unfold zip_checked_entry_min_lfh_off_typed
    simp only [hnz, ↓reduceDIte]
  · intro hpos hlt
    unfold zip_checked_finish_entry_into_typed
    dsimp only
    have hnot4 : ((decide (min_lfh_off = -1)) && (decide (zip_checked_get_i64_typed mt 1 > 0))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; left; omega
    have h12 : ((decide (min_lfh_off > 0)) && (decide (zip_checked_get_i64_typed mt 1 < min_lfh_off))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨hpos, hlt⟩
    rw [hnot4, h12]
    simp only [Bool.false_eq_true, ↓reduceDIte]

private theorem scan_cd_loop_mono_max_total (k : Nat) :
    ∀ (buf : List Int) (start span cd_off cd_sz cd_end eocd_off t_ent flags u1 u2 mr
       cd_pos idx first_lfh prev_end tc tu fs : Int) (mt : List Int),
    10 ≤ aI64VecLenTyped mt → u1 ≤ u2 →
    zip_checked_get_i64_typed
      (zip_checked_scan_cd_loop_typed buf start span cd_off cd_sz cd_end eocd_off t_ent flags u1 mr
        cd_pos idx first_lfh prev_end tc tu fs mt (k : Int) (by omega)) 0 ≥ 0 →
    zip_checked_scan_cd_loop_typed buf start span cd_off cd_sz cd_end eocd_off t_ent flags u2 mr
      cd_pos idx first_lfh prev_end tc tu fs mt (k : Int) (by omega) =
    zip_checked_scan_cd_loop_typed buf start span cd_off cd_sz cd_end eocd_off t_ent flags u1 mr
      cd_pos idx first_lfh prev_end tc tu fs mt (k : Int) (by omega) := by
  induction k with
  | zero =>
    intro buf start span cd_off cd_sz cd_end eocd_off t_ent flags u1 u2 mr cd_pos idx first_lfh prev_end tc tu fs mt _ _ _
    unfold zip_checked_scan_cd_loop_typed; rfl
  | succ m ih =>
    intro buf start span cd_off cd_sz cd_end eocd_off t_ent flags u1 u2 mr cd_pos idx first_lfh prev_end tc tu fs mt hmt hu hok
    unfold zip_checked_scan_cd_loop_typed at hok ⊢
    by_cases hdone : idx ≥ t_ent
    · simp only [hdone, ↓reduceDIte]
    · simp only [hdone, show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte] at hok ⊢
      have hm1_len_orig : 10 ≤ aI64VecLenTyped
          (zip_checked_validate_entry_core_into_typed buf start cd_off cd_end cd_pos flags mr
            (zip_checked_entry_min_lfh_off_typed idx flags prev_end) mt) :=
        (validate_entry_core_metaEq10 buf start cd_off cd_end cd_pos flags mr
          (zip_checked_entry_min_lfh_off_typed idx flags prev_end) mt mt hmt hmt).1
      generalize hm1_eq : zip_checked_validate_entry_core_into_typed buf start cd_off cd_end cd_pos flags mr
        (zip_checked_entry_min_lfh_off_typed idx flags prev_end) mt = m1 at hm1_len_orig hok ⊢
      by_cases hnext : zip_checked_get_i64_typed m1 0 < 0
      · simp only [hnext, ↓reduceDIte]
      · simp only [hnext, ↓reduceDIte] at hok ⊢
        generalize hntc : zip_checked_add_bounded_typed tc (zip_checked_get_i64_typed m1 4) = ntc at hok ⊢
        generalize hntu : zip_checked_add_bounded_typed tu (zip_checked_get_i64_typed m1 5) = ntu at hok ⊢
        by_cases hcap1 : (((decide (ntc < 0)) || (decide (ntu < 0))) || (decide (ntu > u1))) = true
        · simp only [hcap1, ↓reduceDIte] at hok
          exfalso
          have hfail0 := ((zip_meta_fail_and_undersized_hygiene m1 (-13)).2.2 hm1_len_orig).2.1
          have hfl := (zip_meta_fail_and_undersized_hygiene m1 (-13)).2.1
          unfold zip_checked_get_i64_typed at hok
          rw [hfl] at hok
          simp only [show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped m1))) = true by
                       simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte] at hok
          rw [hfail0] at hok; omega
        · have hcap1f : (((decide (ntc < 0)) || (decide (ntu < 0))) || (decide (ntu > u1))) = false :=
            Bool.eq_false_iff.mpr hcap1
          have hcap2f : (((decide (ntc < 0)) || (decide (ntu < 0))) || (decide (ntu > u2))) = false := by
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hcap1f ⊢
            omega
          simp only [hcap1f, hcap2f, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
          have hsub : (↑(m + 1) : Int) - 1 = (m : Int) := by omega
          simpa only [hsub] using ih buf start span cd_off cd_sz cd_end eocd_off t_ent flags u1 u2 mr
            (zip_checked_get_i64_typed m1 0) (idx + 1)
            (zip_checked_pick_first_lfh_typed idx (zip_checked_get_i64_typed m1 1) first_lfh)
            (zip_checked_get_i64_typed m1 2) ntc ntu
            (zip_checked_update_entry_features_typed buf (start + cd_pos) idx (zip_checked_get_i64_typed m1 1) fs)
            m1 hm1_len_orig hu (by simpa only [hsub] using hok)

/-- Universal Theorem 14: policy-cap monotonicity for `max-entries`, `max-total-uncomp`, and
    `max-ratio`. Raising `max-entries` (within `<= 65536`) or `max-total-uncomp` (within
    `<= max-fixnum`) never invalidates an already-valid archive and preserves its exact return
    code; raising `max-ratio` (`0 < r1 <= r2`) never causes a previously compliant entry ratio
    to fail. -/
theorem zip_caps_monotonicity
    (buf : List Int) (start end_ flags m1 m2 u1 u2 mr : Int) :
    (m1 ≤ m2 → m2 ≤ 65536 →
     zip_checked_zip_validate_archive_typed buf start end_ flags m1 u1 mr ≥ 0 →
      zip_checked_zip_validate_archive_typed buf start end_ flags m2 u1 mr =
      zip_checked_zip_validate_archive_typed buf start end_ flags m1 u1 mr) ∧
    (u1 ≤ u2 → u2 ≤ zip_checked_max_fixnum_typed →
     zip_checked_zip_validate_archive_typed buf start end_ flags m1 u1 mr ≥ 0 →
      zip_checked_zip_validate_archive_typed buf start end_ flags m1 u2 mr =
      zip_checked_zip_validate_archive_typed buf start end_ flags m1 u1 mr) ∧
    (∀ comp uncomp r1 r2 : Int,
     0 ≤ comp → 0 ≤ uncomp → 0 < r1 → r1 ≤ r2 →
     zip_checked_ratio_exceeded_p_typed comp uncomp r1 = false →
      zip_checked_ratio_exceeded_p_typed comp uncomp r2 = false) := by
  have hnew10 : aI64VecLenTyped zip_checked_zip_meta_new_typed = 10 := by decide
  refine ⟨?_, ?_, ?_⟩
  · intro hm12 hm2 hok
    have hgood : ¬ (start < 0 ∨ end_ < start ∨ end_ > aU8VecLenTyped buf ∨
        flags < 0 ∨ flags > 31 ∨ m1 < 1 ∨ m1 > 65536 ∨
        u1 < 0 ∨ u1 > zip_checked_max_fixnum_typed ∨ mr < 0 ∨ mr > 1048576) := by
      intro hbad
      have hneg := (zip_validate_bad_args_and_undersized_meta_rejected buf start end_ flags m1 u1 mr
        zip_checked_zip_meta_new_typed).2.1 hbad
      rw [hneg.1] at hok; omega
    have hcb : zip_checked_check_bounds_typed (aU8VecLenTyped buf) start end_ = true := by
      have hbn : 0 ≤ aU8VecLenTyped buf := Int.natCast_nonneg _
      unfold zip_checked_check_bounds_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : zip_checked_zip_flags_valid_p_typed flags = true := by
      unfold zip_checked_zip_flags_valid_p_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    unfold zip_checked_zip_validate_archive_typed zip_checked_zip_validate_archive_into_typed at hok ⊢
    simp only [hcb, hfv, hnew10, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
               show ¬ (m1 < 1) by omega, show ¬ (m1 > 65536) by omega,
               show ¬ (m2 < 1) by omega, show ¬ (m2 > 65536) by omega,
               show ¬ (u1 < 0) by omega, show ¬ (u1 > zip_checked_max_fixnum_typed) by omega,
               show ¬ (mr < 0) by omega, show ¬ (mr > 1048576) by omega,
               show ¬ ((10 : Int) < 10) by omega, decide_false] at hok ⊢
    have hpe10 : 10 ≤ aI64VecLenTyped
        (zip_checked_parse_eocd_into_typed buf start (end_ - start) flags zip_checked_zip_meta_new_typed) :=
      (parse_eocd_metaEq10 buf start (end_ - start) flags zip_checked_zip_meta_new_typed
        zip_checked_zip_meta_new_typed (by omega) (by omega)).1
    generalize hpe_eq : zip_checked_parse_eocd_into_typed buf start (end_ - start) flags zip_checked_zip_meta_new_typed = pe at hpe10 hok ⊢
    by_cases hpe0 : zip_checked_get_i64_typed pe 0 < 0
    · simp only [hpe0, ↓reduceDIte]
    · simp only [hpe0, ↓reduceDIte] at hok ⊢
      unfold zip_checked_validate_archive_after_eocd_typed at hok ⊢
      by_cases hcd : (((decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe 2)
          (zip_checked_get_i64_typed pe 3) < 0)) ||
          (!(decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe 2)
          (zip_checked_get_i64_typed pe 3) = zip_checked_get_i64_typed pe 5)))) = true)
      · simp only [hcd, ↓reduceDIte]
      · simp only [hcd, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
        by_cases htn : zip_checked_get_i64_typed pe 1 < 0
        · simp only [htn, ↓reduceDIte]
        · simp only [htn, ↓reduceDIte] at hok ⊢
          by_cases hgt1 : zip_checked_get_i64_typed pe 1 > m1
          · simp only [hgt1, ↓reduceDIte] at hok
            have hfail := ((zip_meta_fail_and_undersized_hygiene pe (-13)).2.2 hpe10).1
            rw [hfail] at hok; omega
          · have hgt2 : ¬ (zip_checked_get_i64_typed pe 1 > m2) := by omega
            simp only [hgt1, hgt2, ↓reduceDIte]
  · intro hu12 hu2 hok
    have hgood : ¬ (start < 0 ∨ end_ < start ∨ end_ > aU8VecLenTyped buf ∨
        flags < 0 ∨ flags > 31 ∨ m1 < 1 ∨ m1 > 65536 ∨
        u1 < 0 ∨ u1 > zip_checked_max_fixnum_typed ∨ mr < 0 ∨ mr > 1048576) := by
      intro hbad
      have hneg := (zip_validate_bad_args_and_undersized_meta_rejected buf start end_ flags m1 u1 mr
        zip_checked_zip_meta_new_typed).2.1 hbad
      rw [hneg.1] at hok; omega
    have hcb : zip_checked_check_bounds_typed (aU8VecLenTyped buf) start end_ = true := by
      have hbn : 0 ≤ aU8VecLenTyped buf := Int.natCast_nonneg _
      unfold zip_checked_check_bounds_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : zip_checked_zip_flags_valid_p_typed flags = true := by
      unfold zip_checked_zip_flags_valid_p_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    unfold zip_checked_zip_validate_archive_typed zip_checked_zip_validate_archive_into_typed at hok ⊢
    simp only [hcb, hfv, hnew10, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
               show ¬ (m1 < 1) by omega, show ¬ (m1 > 65536) by omega,
               show ¬ (u1 < 0) by omega, show ¬ (u1 > zip_checked_max_fixnum_typed) by omega,
               show ¬ (u2 < 0) by omega, show ¬ (u2 > zip_checked_max_fixnum_typed) by omega,
               show ¬ (mr < 0) by omega, show ¬ (mr > 1048576) by omega,
               show ¬ ((10 : Int) < 10) by omega, decide_false] at hok ⊢
    have hpe10 : 10 ≤ aI64VecLenTyped
        (zip_checked_parse_eocd_into_typed buf start (end_ - start) flags zip_checked_zip_meta_new_typed) :=
      (parse_eocd_metaEq10 buf start (end_ - start) flags zip_checked_zip_meta_new_typed
        zip_checked_zip_meta_new_typed (by omega) (by omega)).1
    generalize hpe_eq : zip_checked_parse_eocd_into_typed buf start (end_ - start) flags zip_checked_zip_meta_new_typed = pe at hpe10 hok ⊢
    by_cases hpe0 : zip_checked_get_i64_typed pe 0 < 0
    · simp only [hpe0, ↓reduceDIte]
    · simp only [hpe0, ↓reduceDIte] at hok ⊢
      unfold zip_checked_validate_archive_after_eocd_typed at hok ⊢
      by_cases hcd : (((decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe 2)
          (zip_checked_get_i64_typed pe 3) < 0)) ||
          (!(decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe 2)
          (zip_checked_get_i64_typed pe 3) = zip_checked_get_i64_typed pe 5)))) = true)
      · simp only [hcd, ↓reduceDIte]
      · simp only [hcd, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
        by_cases htn : zip_checked_get_i64_typed pe 1 < 0
        · simp only [htn, ↓reduceDIte]
        · simp only [htn, ↓reduceDIte] at hok ⊢
          by_cases hgt : zip_checked_get_i64_typed pe 1 > m1
          · simp only [hgt, ↓reduceDIte]
          · simp only [hgt, ↓reduceDIte] at hok ⊢
            by_cases hz : zip_checked_get_i64_typed pe 1 = 0
            · simp only [hz, ↓reduceDIte]
            · simp only [hz, ↓reduceDIte] at hok ⊢
              let r := zip_checked_get_i64_typed pe 1 + 1
              have hr : (r.toNat : Int) = r := by omega
              have hsc_len : 10 ≤ aI64VecLenTyped
                  (zip_checked_scan_cd_loop_typed buf start (end_ - start)
                    (zip_checked_get_i64_typed pe 2) (zip_checked_get_i64_typed pe 3)
                    (zip_checked_get_i64_typed pe 5) (zip_checked_get_i64_typed pe 4)
                    (zip_checked_get_i64_typed pe 1) flags u1 mr
                    (zip_checked_get_i64_typed pe 2) 0 0 0 0 0 (zip_checked_get_i64_typed pe 9) pe r (by omega)) := by
                have h := (scan_cd_loop_metaEq10 r.toNat buf start (end_ - start)
                  (zip_checked_get_i64_typed pe 2) (zip_checked_get_i64_typed pe 3)
                  (zip_checked_get_i64_typed pe 5) (zip_checked_get_i64_typed pe 4)
                  (zip_checked_get_i64_typed pe 1) flags u1 mr
                  (zip_checked_get_i64_typed pe 2) 0 0 0 0 0 (zip_checked_get_i64_typed pe 9) pe pe hpe10 hpe10).1
                simpa only [hr] using h
              have hget0_ok : zip_checked_get_i64_typed
                  (zip_checked_scan_cd_loop_typed buf start (end_ - start)
                    (zip_checked_get_i64_typed pe 2) (zip_checked_get_i64_typed pe 3)
                    (zip_checked_get_i64_typed pe 5) (zip_checked_get_i64_typed pe 4)
                    (zip_checked_get_i64_typed pe 1) flags u1 mr
                    (zip_checked_get_i64_typed pe 2) 0 0 0 0 0 (zip_checked_get_i64_typed pe 9) pe r (by omega)) 0 ≥ 0 := by
                unfold zip_checked_zip_meta_rc_typed at hok
                split at hok
                · omega
                · exact hok
              have hmono := scan_cd_loop_mono_max_total r.toNat buf start (end_ - start)
                (zip_checked_get_i64_typed pe 2) (zip_checked_get_i64_typed pe 3)
                (zip_checked_get_i64_typed pe 5) (zip_checked_get_i64_typed pe 4)
                (zip_checked_get_i64_typed pe 1) flags u1 u2 mr
                (zip_checked_get_i64_typed pe 2) 0 0 0 0 0 (zip_checked_get_i64_typed pe 9) pe hpe10 hu12
                (by simpa only [hr] using hget0_ok)
              have hmono' :
                  zip_checked_scan_cd_loop_typed buf start (end_ - start)
                    (zip_checked_get_i64_typed pe 2) (zip_checked_get_i64_typed pe 3)
                    (zip_checked_get_i64_typed pe 5) (zip_checked_get_i64_typed pe 4)
                    (zip_checked_get_i64_typed pe 1) flags u2 mr
                    (zip_checked_get_i64_typed pe 2) 0 0 0 0 0 (zip_checked_get_i64_typed pe 9) pe r (by omega) =
                  zip_checked_scan_cd_loop_typed buf start (end_ - start)
                    (zip_checked_get_i64_typed pe 2) (zip_checked_get_i64_typed pe 3)
                    (zip_checked_get_i64_typed pe 5) (zip_checked_get_i64_typed pe 4)
                    (zip_checked_get_i64_typed pe 1) flags u1 mr
                    (zip_checked_get_i64_typed pe 2) 0 0 0 0 0 (zip_checked_get_i64_typed pe 9) pe r (by omega) := by
                simpa only [hr] using hmono
              rw [hmono']
  · intro comp uncomp r1 r2 hc hu hr1 hr12 hok1
    by_cases hc0 : comp = 0
    · subst hc0
      by_cases hu0 : uncomp = 0
      · subst hu0
        unfold zip_checked_ratio_exceeded_p_typed
        have h1 : ((decide ((0 : Int) = 0)) && (decide ((0 : Int) > 0))) = false := by decide
        have h2 : ((decide (r2 ≤ 0)) || (decide ((0 : Int) = 0))) = true := by
          simp only [decide_true, Bool.or_true]
        rw [h1, h2]; simp only [Bool.false_eq_true, ↓reduceDIte]
      · exfalso
        have ht := (zip_ratio_exceeded_overflow_free_exact 0 uncomp r1 (by omega) hu (by omega)).1 rfl (by omega)
        rw [ht] at hok1; exact Bool.noConfusion hok1
    · have hcpos : 0 < comp := by omega
      have hiff1 := (zip_ratio_exceeded_overflow_free_exact comp uncomp r1 hc hu (by omega)).2.1 hr1 hcpos
      have hiff2 := (zip_ratio_exceeded_overflow_free_exact comp uncomp r2 hc hu (by omega)).2.1 (by omega) hcpos
      have hle1 : uncomp ≤ comp * r1 := by
        by_cases hgt : uncomp > comp * r1
        · have ht := hiff1.mpr hgt; rw [ht] at hok1; exact False.elim (Bool.noConfusion hok1)
        · omega
      have hmul : comp * r1 ≤ comp * r2 := Int.mul_le_mul_of_nonneg_left hr12 hc
      by_cases ht2 : zip_checked_ratio_exceeded_p_typed comp uncomp r2 = true
      · have hgt2 := hiff2.mp ht2; omega
      · exact Bool.eq_false_iff.mpr ht2

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem put_u8_len (out : List Int) (wp b : Int) :
    aU8VecLenTyped (zip_checked_put_u8_typed out wp b) = aU8VecLenTyped out := by
  unfold zip_checked_put_u8_typed; split
  · exact u8Len_set out wp b
  · rfl

private theorem put_u8_get_same (out : List Int) (wp b : Int)
    (h0 : 0 ≤ wp) (h1 : wp < aU8VecLenTyped out) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    zip_checked_get_u8_typed (zip_checked_put_u8_typed out wp b) wp = b := by
  have hcond : ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped out))) &&
                 (decide (b ≥ 0))) && (decide (b ≤ 255))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  unfold zip_checked_put_u8_typed
  simp only [hcond, ↓reduceDIte]
  unfold zip_checked_get_u8_typed
  rw [u8Len_set]
  simp only [show ((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped out))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  rw [show aU8VecLenTyped out = (out.length : Int) from Int.ofNat_eq_natCast _] at h1
  unfold aU8VecRefTyped aU8VecSetTyped aU8Wrap
  have hlt : wp.toNat < out.length := by omega
  simp only [show ¬ (wp < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]
  omega

private theorem put_u8_get_ne (out : List Int) (wp j b : Int) (hne : j ≠ wp) :
    zip_checked_get_u8_typed (zip_checked_put_u8_typed out wp b) j =
      zip_checked_get_u8_typed out j := by
  unfold zip_checked_put_u8_typed
  split
  · rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    unfold zip_checked_get_u8_typed
    rw [u8Len_set]
    by_cases hj : ((decide (j ≥ 0)) && (decide (j < aU8VecLenTyped out))) = true
    · simp only [hj, ↓reduceDIte]
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hj
      unfold aU8VecRefTyped aU8VecSetTyped
      simp only [show ¬ (wp < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
                 List.getElem?_set_ne (show wp.toNat ≠ j.toNat by omega)]
    · simp only [hj, Bool.false_eq_true, ↓reduceDIte]
  · rfl

private theorem aFxWrap_of_u32 (x : Int) (h0 : 0 ≤ x) (h1 : x < 4294967296) :
    aFxWrap x = x := by
  unfold aFxWrap aFxModVal aFxHalf
  have hmod : Int.emod x 2305843009213693952 = x := Int.emod_eq_of_lt h0 (by omega)
  dsimp only
  rw [hmod]
  simp only [show ¬ (x ≥ 1152921504606846976) by omega, ↓reduceIte]

private theorem aFxXorInt_u32 (a b : Int) (ha0 : 0 ≤ a) (ha1 : a < 4294967296)
    (hb0 : 0 ≤ b) (hb1 : b < 4294967296) :
    0 ≤ aFxXorInt a b ∧ aFxXorInt a b < 4294967296 := by
  unfold aFxXorInt aFxModVal
  have hma : Int.emod a 2305843009213693952 = a := Int.emod_eq_of_lt ha0 (by omega)
  have hmb : Int.emod b 2305843009213693952 = b := Int.emod_eq_of_lt hb0 (by omega)
  rw [hma, hmb]
  have hlt : a.toNat ^^^ b.toNat < 2 ^ 32 := Nat.xor_lt_two_pow (by omega) (by omega)
  rw [Int.ofNat_eq_natCast]
  have hlt' : ((a.toNat ^^^ b.toNat : Nat) : Int) < 4294967296 := by omega
  rw [aFxWrap_of_u32 _ (by omega) hlt']
  exact ⟨by omega, hlt'⟩

private theorem crc32_bit_u32 (c : Int) (hc0 : 0 ≤ c) (hc1 : c < 4294967296) :
    0 ≤ zip_checked_crc32_bit_typed c ∧ zip_checked_crc32_bit_typed c < 4294967296 := by
  have hshr : 0 ≤ aFxShrInt c 1 ∧ aFxShrInt c 1 < 4294967296 := by
    unfold aFxShrInt
    rw [aFxWrap_of_u32 1 (by omega) (by omega), aFxWrap_of_u32 c hc0 hc1]
    have hq : Int.fdiv c 2 = c / 2 := by
      simp only [Int.fdiv_eq_ediv, show (0 : Int) ≤ 2 by omega, true_or, ↓reduceIte, Int.sub_zero]
    simp only [show (Int.emod 1 64).toNat = 1 by decide, Int.pow_one, hq]
    rw [aFxWrap_of_u32 (c / 2) (by omega) (by omega)]
    omega
  unfold zip_checked_crc32_bit_typed
  split
  · exact aFxXorInt_u32 (aFxShrInt c 1) 3988292384 hshr.1 hshr.2 (by omega) (by omega)
  · exact hshr

private theorem crc32_byte_u32 (c b : Int) (hc0 : 0 ≤ c) (hc1 : c < 4294967296)
    (hb0 : 0 ≤ b) (hb1 : b < 256) :
    0 ≤ zip_checked_crc32_byte_typed c b ∧ zip_checked_crc32_byte_typed c b < 4294967296 := by
  unfold zip_checked_crc32_byte_typed
  dsimp only
  have h0 := aFxXorInt_u32 c b hc0 hc1 hb0 (by omega)
  have h1 := crc32_bit_u32 _ h0.1 h0.2
  have h2 := crc32_bit_u32 _ h1.1 h1.2
  have h3 := crc32_bit_u32 _ h2.1 h2.2
  have h4 := crc32_bit_u32 _ h3.1 h3.2
  have h5 := crc32_bit_u32 _ h4.1 h4.2
  have h6 := crc32_bit_u32 _ h5.1 h5.2
  have h7 := crc32_bit_u32 _ h6.1 h6.2
  exact crc32_bit_u32 _ h7.1 h7.2

private theorem crc32_loop_u32 (k : Nat) :
    ∀ (buf : List Int) (i crc : Int),
    0 ≤ crc → crc < 4294967296 →
    0 ≤ zip_checked_crc32_loop_typed buf i crc (k : Int) (by omega) ∧
    zip_checked_crc32_loop_typed buf i crc (k : Int) (by omega) < 4294967296 := by
  induction k with
  | zero =>
    intro buf i crc hc0 hc1
    unfold zip_checked_crc32_loop_typed
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    exact aFxXorInt_u32 crc 4294967295 hc0 hc1 (by omega) (by omega)
  | succ m ih =>
    intro buf i crc hc0 hc1
    unfold zip_checked_crc32_loop_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte]
    have hb := get_u8_range buf i
    have hnb := crc32_byte_u32 crc (zip_checked_get_u8_typed buf i) hc0 hc1 hb.1 hb.2
    have hsub : (↑(m + 1) : Int) - 1 = (m : Int) := by omega
    simpa only [hsub] using ih buf (i + 1) _ hnb.1 hnb.2

/-- Universal Theorem 15: little-endian integer bounds (`u8 < 2^8`, `u16 < 2^16`, `u32 < 2^32`),
    in-bounds `write-u16`/`read-u16` exact round-trip, and `zip-crc32` unsigned 32-bit range
    safety (`-1` iff OOB span, else `0 <= zip-crc32 < 2^32`; exact IEEE 802.3 CRC-32 values are
    verified in Concrete Witness 26 and the 500k differential fuzzer). -/
theorem zip_le_int_and_crc32_bounds (buf dst : List Int) (off pos slen wp v : Int) :
    (0 ≤ zip_checked_get_u8_typed buf off ∧ zip_checked_get_u8_typed buf off < 256) ∧
    (0 ≤ zip_checked_read_u16_typed buf off ∧ zip_checked_read_u16_typed buf off < 65536) ∧
    (0 ≤ zip_checked_read_u32_typed buf off ∧ zip_checked_read_u32_typed buf off < 4294967296) ∧
    (0 ≤ wp → wp + 2 ≤ aU8VecLenTyped dst → 0 ≤ v → v < 65536 →
      zip_checked_read_u16_typed (zip_checked_write_u16_typed dst wp v) wp = v) ∧
    (zip_checked_check_span_typed (aU8VecLenTyped buf) pos slen = false →
      zip_checked_zip_crc32_typed buf pos slen = -1) ∧
    (zip_checked_check_span_typed (aU8VecLenTyped buf) pos slen = true →
      0 ≤ zip_checked_zip_crc32_typed buf pos slen ∧
      zip_checked_zip_crc32_typed buf pos slen < 4294967296) := by
  have h0 := get_u8_range buf off
  have h1 := get_u8_range buf (off + 1)
  have h2 := get_u8_range buf (off + 2)
  have h3 := get_u8_range buf (off + 3)
  refine ⟨h0, ?_, ?_, ?_, ?_, ?_⟩
  · unfold zip_checked_read_u16_typed; omega
  · unfold zip_checked_read_u32_typed; omega
  · intro hwp0 hwp1 hv0 hv1
    have hlo : aFxAndInt v 255 = v % 256 := by
      unfold aFxAndInt aFxModVal
      have hmv : Int.emod v 2305843009213693952 = v := Int.emod_eq_of_lt hv0 (by omega)
      rw [hmv]
      have h255 : (Int.emod 255 2305843009213693952).toNat = 255 := by decide
      rw [h255, show v.toNat &&& 255 = v.toNat % 256 from Nat.and_two_pow_sub_one_eq_mod v.toNat 8, Int.ofNat_eq_natCast]
      have hlt : ((v.toNat % 256 : Nat) : Int) < 4294967296 := by omega
      rw [aFxWrap_of_u32 _ (by omega) hlt]; omega
    have hhi : aFxAndInt (aFxShrInt v 8) 255 = v / 256 := by
      have hshr : aFxShrInt v 8 = v / 256 := by
        unfold aFxShrInt
        rw [aFxWrap_of_u32 8 (by omega) (by omega), aFxWrap_of_u32 v hv0 (by omega)]
        simp only [show (Int.emod 8 64).toNat = 8 by decide, show ((2 : Int) ^ 8) = 256 by decide]
        have hq : Int.fdiv v 256 = v / 256 := by
          simp only [Int.fdiv_eq_ediv, show (0 : Int) ≤ 256 by omega, true_or, ↓reduceIte, Int.sub_zero]
        rw [hq, aFxWrap_of_u32 (v / 256) (by omega) (by omega)]
      rw [hshr]
      unfold aFxAndInt aFxModVal
      have hmq : Int.emod (v / 256) 2305843009213693952 = v / 256 := Int.emod_eq_of_lt (by omega) (by omega)
      rw [hmq]
      have h255 : (Int.emod 255 2305843009213693952).toNat = 255 := by decide
      rw [h255, show (v / 256).toNat &&& 255 = (v / 256).toNat % 256 from Nat.and_two_pow_sub_one_eq_mod _ 8, Int.ofNat_eq_natCast]
      have hlt : (((v / 256).toNat % 256 : Nat) : Int) < 4294967296 := by omega
      rw [aFxWrap_of_u32 _ (by omega) hlt]; omega
    unfold zip_checked_read_u16_typed zip_checked_write_u16_typed
    rw [hlo, hhi]
    rw [put_u8_get_ne _ (wp + 1) wp _ (by omega)]
    rw [put_u8_get_same dst wp (v % 256) hwp0 (by omega) (by omega) (by omega)]
    rw [put_u8_get_same _ (wp + 1) (v / 256) (by omega) (by rw [put_u8_len]; omega) (by omega) (by omega)]
    omega
  · intro hsp
    unfold zip_checked_zip_crc32_typed
    simp only [hsp, Bool.not_false, ↓reduceDIte]
  · intro hsp
    unfold zip_checked_zip_crc32_typed
    simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    have hsl : 0 ≤ slen := by
      unfold zip_checked_check_span_typed at hsp
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hsp; omega
    have hk : (slen.toNat : Int) = slen := by omega
    simpa only [hk] using crc32_loop_u32 slen.toNat buf pos 4294967295 (by omega) (by omega)

/-! ## Section 3: Public Concrete End-to-End Extracted Witnesses (All 14 Error Codes -1..-14,
    ZIP64, Janus, Zip-Slip, Symlinks, Zip-Bombs, Single-Entry Inspection & STORED Round-Trip) -/

private def strBytes (s : String) : List Int :=
  s.toList.map (fun c => (c.toNat : Int))

private def le16 (v : Int) : List Int :=
  [v % 256, (v / 256) % 256]

private def le32 (v : Int) : List Int :=
  [v % 256, (v / 256) % 256, (v / 65536) % 256, (v / 16777216) % 256]

private def le64 (v : Int) : List Int :=
  le32 (v % 4294967296) ++ le32 (v / 4294967296)

private def mkLfh (gpbf method crc comp uncomp : Int) (name extra data : List Int) : List Int :=
  le32 67324752 ++ le16 20 ++ le16 gpbf ++ le16 method ++ le16 0 ++ le16 33 ++
  le32 crc ++ le32 comp ++ le32 uncomp ++ le16 name.length ++ le16 extra.length ++
  name ++ extra ++ data

private def mkCd (ver_made gpbf method crc comp uncomp disk ext_attr lfh_off : Int)
    (name extra : List Int) : List Int :=
  le32 33639248 ++ le16 ver_made ++ le16 20 ++ le16 gpbf ++ le16 method ++ le16 0 ++ le16 33 ++
  le32 crc ++ le32 comp ++ le32 uncomp ++ le16 name.length ++ le16 extra.length ++
  le16 0 ++ le16 disk ++ le16 0 ++ le32 ext_attr ++ le32 lfh_off ++ name ++ extra

private def mkEocd (disk cd_disk d_ent t_ent cd_sz cd_off : Int) (comment : List Int) : List Int :=
  le32 101010256 ++ le16 disk ++ le16 cd_disk ++ le16 d_ent ++ le16 t_ent ++
  le32 cd_sz ++ le32 cd_off ++ le16 comment.length ++ comment

private def mkZ64Eocd (d_ent t_ent cd_sz cd_off : Int) : List Int :=
  le32 101075792 ++ le64 44 ++ le16 45 ++ le16 45 ++ le32 0 ++ le32 0 ++
  le64 d_ent ++ le64 t_ent ++ le64 cd_sz ++ le64 cd_off

private def mkZ64Loc (z64_off : Int) : List Int :=
  le32 117853008 ++ le32 0 ++ le64 z64_off ++ le32 1

private def mkSingleZip (ver_made gpbf method crc comp uncomp ext_attr : Int)
    (name data : List Int) : List Int :=
  let lfh := mkLfh gpbf method crc comp uncomp name [] data
  let cd := mkCd ver_made gpbf method crc comp uncomp 0 ext_attr 0 name []
  lfh ++ cd ++ mkEocd 0 0 1 1 cd.length lfh.length []

private theorem find_eocd_loop_zero (buf : List Int) (start span clen : Int) :
    zip_checked_find_eocd_loop_typed buf start span clen 0 (by omega) = -2 := by
  unfold zip_checked_find_eocd_loop_typed
  simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]

private theorem find_eocd_loop_hit (buf : List Int) (start span clen rem : Int) (hrem : rem > 0)
    (hsig : zip_checked_read_u32_typed buf (start + ((span - 22) - clen)) = 101010256)
    (hcl : zip_checked_read_u16_typed buf (start + (((span - 22) - clen) + 20)) = clen) :
    zip_checked_find_eocd_loop_typed buf start span clen rem (by omega) = (span - 22) - clen := by
  unfold zip_checked_find_eocd_loop_typed
  simp only [show ¬ (rem ≤ 0) by omega, hsig, hcl, decide_true, ↓reduceDIte]

private theorem find_eocd_loop_miss (buf : List Int) (start span clen rem : Int) (hrem : rem > 0)
    (hmiss : zip_checked_read_u32_typed buf (start + ((span - 22) - clen)) ≠ 101010256 ∨
             zip_checked_read_u16_typed buf (start + (((span - 22) - clen) + 20)) ≠ clen) :
    zip_checked_find_eocd_loop_typed buf start span clen rem (by omega) =
      zip_checked_find_eocd_loop_typed buf start span (clen + 1) (rem - 1) (by omega) := by
  conv => lhs; unfold zip_checked_find_eocd_loop_typed
  have hcond :
      (if _h : zip_checked_read_u32_typed buf (start + ((span - 22) - clen)) = 101010256 then
         decide (zip_checked_read_u16_typed buf (start + (((span - 22) - clen) + 20)) = clen)
       else false) = false := by
    rcases hmiss with h | h
    · simp only [h, ↓reduceDIte]
    · by_cases hs : zip_checked_read_u32_typed buf (start + ((span - 22) - clen)) = 101010256
      · simp only [hs, ↓reduceDIte, decide_eq_false h]
      · simp only [hs, ↓reduceDIte]
  simp only [show ¬ (rem ≤ 0) by omega, hcond, Bool.false_eq_true, ↓reduceDIte]

private theorem find_eocd_at_end (buf : List Int) (start span : Int) (hspan : span ≥ 22)
    (hsig : zip_checked_read_u32_typed buf (start + (span - 22)) = 101010256)
    (hcl : zip_checked_read_u16_typed buf (start + ((span - 22) + 20)) = 0) :
    zip_checked_find_eocd_typed buf start span = span - 22 := by
  unfold zip_checked_find_eocd_typed
  simp only [show ¬ (span < 22) by omega, ↓reduceDIte]
  have hlim : (if _h : span - 22 > 65535 then 65535 else span - 22) + 1 > 0 := by
    by_cases h : span - 22 > 65535 <;> simp only [h, ↓reduceDIte] <;> omega
  have hhit := find_eocd_loop_hit buf start span 0
    ((if _h : span - 22 > 65535 then 65535 else span - 22) + 1) hlim
    (by simpa only [Int.sub_zero] using hsig)
    (by simpa only [Int.sub_zero] using hcl)
  simpa only [Int.sub_zero] using hhit

private theorem path_safe_loop_zero (buf : List Int) (i st rem : Int) (hge : rem ≥ 0) (h0 : rem ≤ 0) :
    zip_checked_path_safe_loop_typed buf i st rem hge = decide (st = 3) := by
  unfold zip_checked_path_safe_loop_typed
  simp only [h0, ↓reduceDIte]

private theorem path_safe_loop_step (buf : List Int) (i st rem : Int) (hrem : rem > 0) :
    zip_checked_path_safe_loop_typed buf i st rem (by omega) =
      let nst := zip_checked_path_next_st_typed (zip_checked_get_u8_typed buf i) st
      if nst < 0 then false
      else zip_checked_path_safe_loop_typed buf (i + 1) nst (rem - 1) (by omega) := by
  conv => lhs; unfold zip_checked_path_safe_loop_typed
  simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
  by_cases hlt : zip_checked_path_next_st_typed (zip_checked_get_u8_typed buf i) st < 0
  · simp only [hlt, ↓reduceDIte, ↓reduceIte]
  · simp only [hlt, ↓reduceDIte, ↓reduceIte]

private theorem path_safe_1byte (buf : List Int) (pos : Int)
    (hsp : zip_checked_check_span_typed (aU8VecLenTyped buf) pos 1 = true)
    (hnst : zip_checked_path_next_st_typed (zip_checked_get_u8_typed buf pos) 0 = 3) :
    zip_checked_zip_path_safe_p_typed buf pos 1 = true := by
  unfold zip_checked_zip_path_safe_p_typed
  simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((1 : Int) > 4096) by omega,
             hsp, Bool.not_true, Bool.false_eq_true, show ¬ ((1 : Int) > 1) by omega, ↓reduceDIte]
  rw [path_safe_loop_step buf pos 0 1 (by omega)]
  dsimp only; rw [hnst]
  simp only [show ¬ ((3 : Int) < 0) by omega, ↓reduceIte, Int.sub_self]
  rw [path_safe_loop_zero _ _ _ _ _ (by omega)]; decide

private theorem slice_eq_1byte (buf : List Int) (a b : Int) :
    zip_checked_slice_eq_p_typed buf a b 1 =
      decide (zip_checked_get_u8_typed buf a = zip_checked_get_u8_typed buf b) := by
  unfold zip_checked_slice_eq_p_typed
  simp only [show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte]
  unfold zip_checked_slice_eq_loop_typed
  simp only [show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte]
  by_cases heq : zip_checked_get_u8_typed buf a = zip_checked_get_u8_typed buf b
  · simp only [heq, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, Int.sub_self]
    unfold zip_checked_slice_eq_loop_typed
    simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
  · simp only [decide_eq_false heq, Bool.not_false, ↓reduceDIte]

private theorem find_z64_extra_hit (buf : List Int) (ex_s ex_l : Int)
    (hl : ex_l ≥ 4)
    (hid : zip_checked_read_u16_typed buf ex_s = 1)
    (hdsz : zip_checked_read_u16_typed buf (ex_s + 2) = ex_l - 4) :
    zip_checked_find_z64_extra_typed buf ex_s ex_l = ex_s := by
  unfold zip_checked_find_z64_extra_typed
  simp only [show ¬ (ex_l ≤ 0) by omega, ↓reduceDIte]
  have hrem : Int.fdiv ex_l 4 + 1 > 0 := by
    simp only [Int.fdiv_eq_ediv, show (0 : Int) ≤ 4 by omega, true_or, ↓reduceIte, Int.sub_zero]; omega
  conv => lhs; unfold zip_checked_find_z64_extra_loop_typed
  simp only [show ¬ (ex_s = ex_s + ex_l) by omega, show ¬ (Int.fdiv ex_l 4 + 1 ≤ 0) by omega,
             show ¬ ((ex_s + ex_l) - ex_s < 4) by omega, hdsz,
             show ¬ (ex_l - 4 > (ex_s + ex_l) - (ex_s + 4)) by omega,
             hid, show ¬ ((1 : Int) = 28789) by decide, show ¬ ((1 : Int) = 25461) by decide,
             decide_false, Bool.or_self, Bool.false_eq_true, show ¬ ((-2 : Int) ≥ 0) by omega,
             ↓reduceDIte, show (ex_s + 4) + (ex_l - 4) = ex_s + ex_l by omega]
  unfold zip_checked_find_z64_extra_loop_typed
  simp only [↓reduceDIte]

private theorem crc32_loop_zero (buf : List Int) (i crc rem : Int) (hge : rem ≥ 0) (h0 : rem ≤ 0) :
    zip_checked_crc32_loop_typed buf i crc rem hge = aFxXorInt crc 4294967295 := by
  unfold zip_checked_crc32_loop_typed
  simp only [h0, ↓reduceDIte]

private theorem crc32_loop_step (buf : List Int) (i crc rem : Int) (hrem : rem > 0) :
    zip_checked_crc32_loop_typed buf i crc rem (by omega) =
      zip_checked_crc32_loop_typed buf (i + 1)
        (zip_checked_crc32_byte_typed crc (zip_checked_get_u8_typed buf i)) (rem - 1) (by omega) := by
  conv => lhs; unfold zip_checked_crc32_loop_typed
  simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]

private theorem copy_u8_loop_zero (src : List Int) (sp : Int) (dst : List Int) (wp rem : Int)
    (hge : rem ≥ 0) (h0 : rem ≤ 0) :
    zip_checked_copy_u8_loop_typed src sp dst wp rem hge = dst := by
  unfold zip_checked_copy_u8_loop_typed
  simp only [h0, ↓reduceDIte]

private theorem copy_u8_loop_step (src : List Int) (sp : Int) (dst : List Int) (wp rem : Int)
    (hrem : rem > 0) :
    zip_checked_copy_u8_loop_typed src sp dst wp rem (by omega) =
      zip_checked_copy_u8_loop_typed src (sp + 1)
        (zip_checked_put_u8_typed dst wp (zip_checked_get_u8_typed src sp)) (wp + 1) (rem - 1) (by omega) := by
  conv => lhs; unfold zip_checked_copy_u8_loop_typed
  simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]

private theorem scan_cd_loop_done (buf : List Int)
    (start span cd_off cd_sz cd_end eocd_off t_ent flags mtu mr
     cd_pos idx first_lfh prev_end tc tu fs : Int) (mt : List Int) (rem : Int)
    (hrem : rem ≥ 0) (hdone : idx ≥ t_ent) :
    zip_checked_scan_cd_loop_typed buf start span cd_off cd_sz cd_end eocd_off t_ent flags mtu mr
      cd_pos idx first_lfh prev_end tc tu fs mt rem hrem =
      if cd_pos ≠ cd_end then zip_checked_meta_fail_typed mt (-5)
      else if prev_end ≠ cd_off then zip_checked_meta_fail_typed mt (-4)
      else zip_checked_meta_write_typed mt span t_ent cd_off cd_sz eocd_off tc tu first_lfh prev_end fs := by
  conv => lhs; unfold zip_checked_scan_cd_loop_typed
  simp only [hdone, ↓reduceDIte]
  by_cases hne : cd_pos = cd_end
  · simp only [hne, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, ne_eq, not_true_eq_false, ↓reduceIte]
    by_cases hgap : prev_end = cd_off
    · simp only [hgap, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, not_true_eq_false, ↓reduceIte]
    · simp only [decide_eq_false hgap, Bool.not_false, ↓reduceDIte, hgap, not_false_eq_true, ↓reduceIte, decide_false]
  · simp only [decide_eq_false hne, Bool.not_false, ↓reduceDIte, ne_eq, hne, not_false_eq_true, ↓reduceIte, decide_false]

private theorem scan_cd_loop_step (buf : List Int)
    (start span cd_off cd_sz cd_end eocd_off t_ent flags mtu mr
     cd_pos idx first_lfh prev_end tc tu fs : Int) (mt : List Int) (rem : Int)
    (hlt : idx < t_ent) (hrem : rem > 0) :
    zip_checked_scan_cd_loop_typed buf start span cd_off cd_sz cd_end eocd_off t_ent flags mtu mr
      cd_pos idx first_lfh prev_end tc tu fs mt rem (by omega) =
      let cabs := start + cd_pos
      let m1 := zip_checked_validate_entry_core_into_typed buf start cd_off cd_end cd_pos flags mr
        (zip_checked_entry_min_lfh_off_typed idx flags prev_end) mt
      let next_cd := zip_checked_get_i64_typed m1 0
      if next_cd < 0 then m1
      else
        let lfh_off := zip_checked_get_i64_typed m1 1
        let lfh_end := zip_checked_get_i64_typed m1 2
        let ntc := zip_checked_add_bounded_typed tc (zip_checked_get_i64_typed m1 4)
        let ntu := zip_checked_add_bounded_typed tu (zip_checked_get_i64_typed m1 5)
        if ntc < 0 ∨ ntu < 0 ∨ ntu > mtu then zip_checked_meta_fail_typed m1 (-13)
        else zip_checked_scan_cd_loop_typed buf start span cd_off cd_sz cd_end eocd_off t_ent flags mtu mr
          next_cd (idx + 1) (zip_checked_pick_first_lfh_typed idx lfh_off first_lfh) lfh_end ntc ntu
          (zip_checked_update_entry_features_typed buf cabs idx lfh_off fs) m1 (rem - 1) (by omega) := by
  conv => lhs; unfold zip_checked_scan_cd_loop_typed
  simp only [show ¬ (idx ≥ t_ent) by omega, show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
  by_cases hn :
      zip_checked_get_i64_typed
        (zip_checked_validate_entry_core_into_typed buf start cd_off cd_end cd_pos flags mr
          (zip_checked_entry_min_lfh_off_typed idx flags prev_end) mt) 0 < 0
  · simp only [hn, ↓reduceDIte, ↓reduceIte]
  · simp only [hn, ↓reduceDIte, ↓reduceIte]
    by_cases hc :
        zip_checked_add_bounded_typed tc (zip_checked_get_i64_typed
          (zip_checked_validate_entry_core_into_typed buf start cd_off cd_end cd_pos flags mr
            (zip_checked_entry_min_lfh_off_typed idx flags prev_end) mt) 4) < 0 ∨
        zip_checked_add_bounded_typed tu (zip_checked_get_i64_typed
          (zip_checked_validate_entry_core_into_typed buf start cd_off cd_end cd_pos flags mr
            (zip_checked_entry_min_lfh_off_typed idx flags prev_end) mt) 5) < 0 ∨
        zip_checked_add_bounded_typed tu (zip_checked_get_i64_typed
          (zip_checked_validate_entry_core_into_typed buf start cd_off cd_end cd_pos flags mr
            (zip_checked_entry_min_lfh_off_typed idx flags prev_end) mt) 5) > mtu
    · have hbt :
          (((decide (zip_checked_add_bounded_typed tc (zip_checked_get_i64_typed
            (zip_checked_validate_entry_core_into_typed buf start cd_off cd_end cd_pos flags mr
              (zip_checked_entry_min_lfh_off_typed idx flags prev_end) mt) 4) < 0)) ||
            (decide (zip_checked_add_bounded_typed tu (zip_checked_get_i64_typed
            (zip_checked_validate_entry_core_into_typed buf start cd_off cd_end cd_pos flags mr
              (zip_checked_entry_min_lfh_off_typed idx flags prev_end) mt) 5) < 0))) ||
            (decide (zip_checked_add_bounded_typed tu (zip_checked_get_i64_typed
            (zip_checked_validate_entry_core_into_typed buf start cd_off cd_end cd_pos flags mr
              (zip_checked_entry_min_lfh_off_typed idx flags prev_end) mt) 5) > mtu))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]
        rcases hc with h | h | h
        · exact Or.inl (Or.inl h)
        · exact Or.inl (Or.inr h)
        · exact Or.inr h
      simp only [hbt, hc, ↓reduceDIte, ↓reduceIte]
    · have hbf :
          (((decide (zip_checked_add_bounded_typed tc (zip_checked_get_i64_typed
            (zip_checked_validate_entry_core_into_typed buf start cd_off cd_end cd_pos flags mr
              (zip_checked_entry_min_lfh_off_typed idx flags prev_end) mt) 4) < 0)) ||
            (decide (zip_checked_add_bounded_typed tu (zip_checked_get_i64_typed
            (zip_checked_validate_entry_core_into_typed buf start cd_off cd_end cd_pos flags mr
              (zip_checked_entry_min_lfh_off_typed idx flags prev_end) mt) 5) < 0))) ||
            (decide (zip_checked_add_bounded_typed tu (zip_checked_get_i64_typed
            (zip_checked_validate_entry_core_into_typed buf start cd_off cd_end cd_pos flags mr
              (zip_checked_entry_min_lfh_off_typed idx flags prev_end) mt) 5) > mtu))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]
        exact ⟨⟨fun h => hc (Or.inl h), fun h => hc (Or.inr (Or.inl h))⟩, fun h => hc (Or.inr (Or.inr h))⟩
      simp only [hbf, hc, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

private theorem path_safe_loop_step_neg (buf : List Int) (i st rem : Int) (hrem : rem > 0)
    (hneg : zip_checked_path_next_st_typed (zip_checked_get_u8_typed buf i) st < 0) :
    zip_checked_path_safe_loop_typed buf i st rem (by omega) = false := by
  rw [path_safe_loop_step buf i st rem hrem]; dsimp only; simp only [hneg, ↓reduceIte]

private theorem path_safe_loop_step_ok (buf : List Int) (i st rem nst : Int) (hrem : rem > 0)
    (hnst : zip_checked_path_next_st_typed (zip_checked_get_u8_typed buf i) st = nst)
    (hnn : ¬ (nst < 0)) :
    zip_checked_path_safe_loop_typed buf i st rem (by omega) =
      zip_checked_path_safe_loop_typed buf (i + 1) nst (rem - 1) (by omega) := by
  rw [path_safe_loop_step buf i st rem hrem]; dsimp only; rw [hnst]; simp only [hnn, ↓reduceIte]

private theorem slice_eq_2bytes (buf : List Int) (a b : Int)
    (h0 : zip_checked_get_u8_typed buf a = zip_checked_get_u8_typed buf b)
    (h1 : zip_checked_get_u8_typed buf (a + 1) = zip_checked_get_u8_typed buf (b + 1)) :
    zip_checked_slice_eq_p_typed buf a b 2 = true := by
  unfold zip_checked_slice_eq_p_typed
  simp only [show ¬ ((2 : Int) ≤ 0) by omega, ↓reduceDIte]
  unfold zip_checked_slice_eq_loop_typed
  simp only [show ¬ ((2 : Int) ≤ 0) by omega, h0, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
             show (2 : Int) - 1 = 1 by rfl]
  unfold zip_checked_slice_eq_loop_typed
  simp only [show ¬ ((1 : Int) ≤ 0) by omega, h1, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
             Int.sub_self]
  unfold zip_checked_slice_eq_loop_typed
  simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]

private theorem crc32_loop_step_val (buf : List Int) (i crc rem ncrc : Int) (hrem : rem > 0)
    (hnext : zip_checked_crc32_byte_typed crc (zip_checked_get_u8_typed buf i) = ncrc) :
    zip_checked_crc32_loop_typed buf i crc rem (by omega) =
      zip_checked_crc32_loop_typed buf (i + 1) ncrc (rem - 1) (by omega) := by
  rw [crc32_loop_step buf i crc rem hrem, hnext]

private def scanEocdSig (buf : List Int) (pos : Int) : Nat → Bool
  | 0 => false
  | n + 1 =>
    if zip_checked_read_u32_typed buf pos = 101010256 then true
    else scanEocdSig buf (pos + 1) n

private theorem comment_sig_loop_eq_scan (buf : List Int) :
    ∀ (k : Nat) (pos : Int),
      zip_checked_comment_has_eocd_sig_loop_typed buf pos (↑k) (by omega) =
        scanEocdSig buf pos k
  | 0, pos => by
    unfold zip_checked_comment_has_eocd_sig_loop_typed scanEocdSig
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
  | n + 1, pos => by
    unfold zip_checked_comment_has_eocd_sig_loop_typed scanEocdSig
    simp only [show ¬ ((↑(n + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(n + 1) : Int) - 1 = (↑n : Int) by omega]
    by_cases h : zip_checked_read_u32_typed buf pos = 101010256
    · simp only [h, ↓reduceDIte, ↓reduceIte]
    · simp only [h, ↓reduceDIte, ↓reduceIte]
      exact comment_sig_loop_eq_scan buf n (pos + 1)

private theorem comment_has_eocd_sig_eq_scan (buf : List Int) (start eoff span : Int) :
    zip_checked_comment_has_eocd_sig_p_typed buf start eoff span =
      (let tail := span - (eoff + 1)
       if tail < 4 then false
       else scanEocdSig buf (start + (eoff + 1)) (tail - 3).toNat) := by
  unfold zip_checked_comment_has_eocd_sig_p_typed
  dsimp only
  by_cases ht : span - (eoff + 1) < 4
  · simp only [ht, ↓reduceDIte, ↓reduceIte]
  · simp only [ht, ↓reduceDIte, ↓reduceIte]
    have hnn : 0 ≤ span - (eoff + 1) - 3 := by omega
    have hcast : (↑((span - (eoff + 1) - 3).toNat) : Int) = span - (eoff + 1) - 3 :=
      Int.toNat_of_nonneg hnn
    have h1 := comment_sig_loop_eq_scan buf (span - (eoff + 1) - 3).toNat (start + (eoff + 1))
    simpa only [hcast] using h1

private theorem validate_archive_into_of_eocd (buf : List Int)
    (start end_ flags max_e mtu mr : Int) (mt m1 : List Int)
    (hb : zip_checked_check_bounds_typed (aU8VecLenTyped buf) start end_ = true)
    (hf : zip_checked_zip_flags_valid_p_typed flags = true)
    (hme1 : 1 ≤ max_e) (hme2 : max_e ≤ 65536)
    (hmtu1 : 0 ≤ mtu) (hmtu2 : mtu ≤ zip_checked_max_fixnum_typed)
    (hmr1 : 0 ≤ mr) (hmr2 : mr ≤ 1048576)
    (hmt : aI64VecLenTyped mt ≥ 10)
    (hpe : zip_checked_parse_eocd_into_typed buf start (end_ - start) flags mt = m1) :
    zip_checked_zip_validate_archive_into_typed buf start end_ flags max_e mtu mr mt =
      if zip_checked_get_i64_typed m1 0 < 0 then m1
      else zip_checked_validate_archive_after_eocd_typed buf start (end_ - start) flags max_e mtu mr m1 := by
  unfold zip_checked_zip_validate_archive_into_typed
  simp only [hb, hf, Bool.not_true, Bool.false_eq_true,
             show ¬ (max_e < 1) by omega, show ¬ (max_e > 65536) by omega,
             show ¬ (mtu < 0) by omega, show ¬ (mtu > zip_checked_max_fixnum_typed) by omega,
             show ¬ (mr < 0) by omega, show ¬ (mr > 1048576) by omega,
             show ¬ (aI64VecLenTyped mt < 10) by omega, decide_false, ↓reduceDIte]
  rw [hpe]
  by_cases hneg : zip_checked_get_i64_typed m1 0 < 0
  · simp only [hneg, ↓reduceDIte, ↓reduceIte]
  · simp only [hneg, ↓reduceDIte, ↓reduceIte]

private theorem validate_after_eocd_1entry (buf : List Int)
    (start span flags max_e mtu mr cd_off cd_sz eocd_off cd_end fs : Int)
    (m2 : List Int)
    (hsum : zip_checked_add_bounded_typed cd_off cd_sz = cd_end)
    (hcd_nn : cd_end ≥ 0)
    (hme : 1 ≤ max_e)
    (hcore : zip_checked_validate_entry_core_into_typed buf start cd_off cd_end cd_off flags mr
        (zip_checked_entry_min_lfh_off_typed 0 flags 0)
        [0, 1, cd_off, cd_sz, eocd_off, cd_end, 0, 0, 0, fs] = m2) :
    zip_checked_validate_archive_after_eocd_typed buf start span flags max_e mtu mr
        [0, 1, cd_off, cd_sz, eocd_off, cd_end, 0, 0, 0, fs] =
      let next_cd := zip_checked_get_i64_typed m2 0
      if next_cd < 0 then m2
      else
        let lfh_off := zip_checked_get_i64_typed m2 1
        let lfh_end := zip_checked_get_i64_typed m2 2
        let ntc := zip_checked_add_bounded_typed 0 (zip_checked_get_i64_typed m2 4)
        let ntu := zip_checked_add_bounded_typed 0 (zip_checked_get_i64_typed m2 5)
        if ntc < 0 ∨ ntu < 0 ∨ ntu > mtu then zip_checked_meta_fail_typed m2 (-13)
        else if next_cd ≠ cd_end then zip_checked_meta_fail_typed m2 (-5)
        else if lfh_end ≠ cd_off then zip_checked_meta_fail_typed m2 (-4)
        else zip_checked_meta_write_typed m2 span 1 cd_off cd_sz eocd_off ntc ntu
          (zip_checked_pick_first_lfh_typed 0 lfh_off 0) lfh_end
          (zip_checked_update_entry_features_typed buf (start + cd_off) 0 lfh_off fs) := by
  unfold zip_checked_validate_archive_after_eocd_typed
  have hg1 : zip_checked_get_i64_typed [0, 1, cd_off, cd_sz, eocd_off, cd_end, 0, 0, 0, fs] 1 = 1 := rfl
  have hg2 : zip_checked_get_i64_typed [0, 1, cd_off, cd_sz, eocd_off, cd_end, 0, 0, 0, fs] 2 = cd_off := rfl
  have hg3 : zip_checked_get_i64_typed [0, 1, cd_off, cd_sz, eocd_off, cd_end, 0, 0, 0, fs] 3 = cd_sz := rfl
  have hg4 : zip_checked_get_i64_typed [0, 1, cd_off, cd_sz, eocd_off, cd_end, 0, 0, 0, fs] 4 = eocd_off := rfl
  have hg5 : zip_checked_get_i64_typed [0, 1, cd_off, cd_sz, eocd_off, cd_end, 0, 0, 0, fs] 5 = cd_end := rfl
  have hg9 : zip_checked_get_i64_typed [0, 1, cd_off, cd_sz, eocd_off, cd_end, 0, 0, 0, fs] 9 = fs := rfl
  simp only [hg1, hg2, hg3, hg4, hg5, hg9, hsum,
             show ¬ (cd_end < 0) by omega, decide_false, decide_true, Bool.not_true, Bool.or_self,
             Bool.false_eq_true, show ¬ ((1 : Int) < 0) by omega, show ¬ ((1 : Int) > max_e) by omega,
             show ¬ ((1 : Int) = 0) by omega, ↓reduceDIte]
  rw [scan_cd_loop_step buf start span cd_off cd_sz cd_end eocd_off 1 flags mtu mr
      cd_off 0 0 0 0 0 fs _ (1 + 1) (by omega) (by omega)]
  dsimp only
  rw [hcore]
  by_cases hneg : zip_checked_get_i64_typed m2 0 < 0
  · simp only [hneg, ↓reduceIte]
  · simp only [hneg, ↓reduceIte]
    by_cases hcap :
        zip_checked_add_bounded_typed 0 (zip_checked_get_i64_typed m2 4) < 0 ∨
        zip_checked_add_bounded_typed 0 (zip_checked_get_i64_typed m2 5) < 0 ∨
        zip_checked_add_bounded_typed 0 (zip_checked_get_i64_typed m2 5) > mtu
    · simp only [hcap, ↓reduceIte]
    · simp only [hcap, ↓reduceIte]
      rw [scan_cd_loop_done _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ (by omega) (by omega)]

private theorem validate_entry_core_with_m1 (buf : List Int)
    (start cd_lim cd_end cd_pos flags mr min_lfh : Int) (mt m1 : List Int)
    (hb : (((decide (cd_pos < cd_lim)) || (decide (cd_pos > cd_end))) ||
           (decide ((cd_end - cd_pos) < 46))) = false)
    (hsig : zip_checked_read_u32_typed buf (start + cd_pos) = 33639248)
    (htot : ¬ ((((46 + zip_checked_read_u16_typed buf (start + cd_pos + 28)) +
                 zip_checked_read_u16_typed buf (start + cd_pos + 30)) +
                 zip_checked_read_u16_typed buf (start + cd_pos + 32)) > (cd_end - cd_pos)))
    (hm1 : zip_checked_resolve_cd_z64_into_typed buf
        ((start + cd_pos + 46) + zip_checked_read_u16_typed buf (start + cd_pos + 28))
        (zip_checked_read_u16_typed buf (start + cd_pos + 30)) flags
        (zip_checked_read_u32_typed buf (start + cd_pos + 20))
        (zip_checked_read_u32_typed buf (start + cd_pos + 24))
        (zip_checked_read_u32_typed buf (start + cd_pos + 42))
        (zip_checked_read_u16_typed buf (start + cd_pos + 34)) mt = m1)
    (hm1_ok : ¬ (zip_checked_get_i64_typed m1 0 < 0)) :
    zip_checked_validate_entry_core_into_typed buf start cd_lim cd_end cd_pos flags mr min_lfh mt =
      zip_checked_finish_entry_into_typed buf start cd_lim (start + cd_pos)
        (cd_pos + (((46 + zip_checked_read_u16_typed buf (start + cd_pos + 28)) +
          zip_checked_read_u16_typed buf (start + cd_pos + 30)) +
          zip_checked_read_u16_typed buf (start + cd_pos + 32)))
        flags mr min_lfh
        (zip_checked_read_u16_typed buf (start + cd_pos + 8))
        (zip_checked_read_u16_typed buf (start + cd_pos + 10))
        (zip_checked_read_u32_typed buf (start + cd_pos + 16))
        (zip_checked_read_u16_typed buf (start + cd_pos + 28))
        (zip_checked_read_u32_typed buf (start + cd_pos + 38))
        (cd_pos + 46) m1 := by
  unfold zip_checked_validate_entry_core_into_typed
  simp only [hb, Bool.false_eq_true, hsig, decide_true, Bool.not_true, htot, ↓reduceDIte]
  rw [hm1]
  simp only [hm1_ok, ↓reduceDIte]

set_option maxRecDepth 4096

/-- Concrete Witness 16 (`-1`, `-2` & valid empty archives): pins invalid flags/caps/meta (`-1`),
    truncated archive `< 22 B` (`-2`), trailing garbage after EOCD (`-2`), multi-disk EOCD (`-2`),
    and valid 22 B / 25 B empty archives (`22`, `25`). -/
theorem witness_err_neg1_and_neg2_args_eocd_trailing :
    let empty0 := mkEocd 0 0 0 0 0 0 []
    let emptyC := mkEocd 0 0 0 0 0 0 (strBytes "abc")
    let trailing := empty0 ++ [0]
    let multidisk := mkEocd 1 0 0 0 0 0 []
    zip_checked_zip_validate_archive_typed empty0 0 22 32 16 1024 100 = -1 ∧
    zip_checked_zip_validate_archive_typed empty0 0 22 0 0 1024 100 = -1 ∧
    zip_checked_zip_meta_rc_typed
      (zip_checked_zip_validate_archive_into_typed empty0 0 22 0 16 1024 100 [0, 0, 0]) = -1 ∧
    zip_checked_zip_validate_archive_typed [80, 75, 5, 6] 0 4 0 16 1024 100 = -2 ∧
    zip_checked_zip_validate_archive_typed trailing 0 23 0 16 1024 100 = -2 ∧
    zip_checked_zip_validate_archive_typed multidisk 0 22 0 16 1024 100 = -2 ∧
    zip_checked_zip_validate_archive_typed empty0 0 22 0 16 1024 100 = 22 ∧
    zip_checked_zip_validate_archive_typed emptyC 0 25 0 16 1024 100 = 25 := by
  dsimp only
  have hfe_tr : zip_checked_find_eocd_typed (mkEocd 0 0 0 0 0 0 [] ++ [0]) 0 23 = -2 := by
    unfold zip_checked_find_eocd_typed
    simp only [show ¬ ((23 : Int) < 22) by omega, show ¬ ((23 : Int) - 22 > 65535) by omega,
               show ((23 : Int) - 22) + 1 = 2 by rfl, ↓reduceDIte]
    rw [find_eocd_loop_miss (mkEocd 0 0 0 0 0 0 [] ++ [0]) 0 23 0 2 (by omega) (Or.inl (by decide))]
    simp only [Int.reduceAdd, Int.reduceSub]
    rw [find_eocd_loop_miss (mkEocd 0 0 0 0 0 0 [] ++ [0]) 0 23 1 1 (by omega) (Or.inr (by decide))]
    simp only [Int.reduceAdd, Int.reduceSub]
    exact find_eocd_loop_zero _ 0 23 2
  have hfe_md : zip_checked_find_eocd_typed (mkEocd 1 0 0 0 0 0 []) 0 22 = 0 :=
    find_eocd_at_end _ 0 22 (by omega) (by decide) (by decide)
  have hfe_e0 : zip_checked_find_eocd_typed (mkEocd 0 0 0 0 0 0 []) 0 22 = 0 :=
    find_eocd_at_end _ 0 22 (by omega) (by decide) (by decide)
  have hfe_ec : zip_checked_find_eocd_typed (mkEocd 0 0 0 0 0 0 (strBytes "abc")) 0 25 = 0 := by
    unfold zip_checked_find_eocd_typed
    simp only [show ¬ ((25 : Int) < 22) by omega, show ¬ ((25 : Int) - 22 > 65535) by omega,
               show ((25 : Int) - 22) + 1 = 4 by rfl, ↓reduceDIte]
    rw [find_eocd_loop_miss (mkEocd 0 0 0 0 0 0 (strBytes "abc")) 0 25 0 4 (by omega) (Or.inl (by decide))]
    simp only [Int.reduceAdd, Int.reduceSub]
    rw [find_eocd_loop_miss (mkEocd 0 0 0 0 0 0 (strBytes "abc")) 0 25 1 3 (by omega) (Or.inl (by decide))]
    simp only [Int.reduceAdd, Int.reduceSub]
    rw [find_eocd_loop_miss (mkEocd 0 0 0 0 0 0 (strBytes "abc")) 0 25 2 2 (by omega) (Or.inl (by decide))]
    simp only [Int.reduceAdd, Int.reduceSub]
    exact find_eocd_loop_hit _ 0 25 3 1 (by omega) (by decide) (by decide)
  have hpe_tr : zip_checked_parse_eocd_into_typed (mkEocd 0 0 0 0 0 0 [] ++ [0]) 0 23 0 zip_checked_zip_meta_new_typed = [-2, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe_tr, comment_has_eocd_sig_eq_scan]; decide
  have hpe_md : zip_checked_parse_eocd_into_typed (mkEocd 1 0 0 0 0 0 []) 0 22 0 zip_checked_zip_meta_new_typed = [-2, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe_md, comment_has_eocd_sig_eq_scan]; decide
  have hpe_e0 : zip_checked_parse_eocd_into_typed (mkEocd 0 0 0 0 0 0 []) 0 22 0 zip_checked_zip_meta_new_typed = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe_e0, comment_has_eocd_sig_eq_scan]; decide
  have hpe_ec : zip_checked_parse_eocd_into_typed (mkEocd 0 0 0 0 0 0 (strBytes "abc")) 0 25 0 zip_checked_zip_meta_new_typed = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe_ec, comment_has_eocd_sig_eq_scan]; decide
  refine ⟨by decide, by decide, by decide, by decide, ?_, ?_, ?_, ?_⟩
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd _ 0 23 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe_tr]
    decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd _ 0 22 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe_md]
    decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd _ 0 22 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe_e0]
    decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd _ 0 25 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe_ec]
    decide

/-- Concrete Witness 17 (`-3` & valid ZIP64): pins a complete ZIP64 archive (ZIP64 extra `0x0001`
    in LFH and CD, ZIP64 EOCD `0x06064b50`, ZIP64 Locator `0x07064b50`, EOCD sentinels) rejected
    with `-3` without `FLAG-ALLOW-ZIP64` and accepted (`rc = 224`, `entries = 1`, `features = 1`)
    with `FLAG-ALLOW-ZIP64`, plus a malformed ZIP64 Locator rejected with `-3`. -/
theorem witness_err_neg3_and_valid_zip64 :
    let nm := strBytes "a"
    let lfhEx := le16 1 ++ le16 16 ++ le64 0 ++ le64 0
    let lfh := mkLfh 0 0 0 4294967295 4294967295 nm lfhEx []
    let cdEx := le16 1 ++ le16 24 ++ le64 0 ++ le64 0 ++ le64 0
    let cd := mkCd 788 0 0 0 4294967295 4294967295 0 2175008768 4294967295 nm cdEx
    let z64off : Int := lfh.length + cd.length
    let z64 := lfh ++ cd ++ mkZ64Eocd 1 1 cd.length lfh.length ++ mkZ64Loc z64off ++
               mkEocd 0 0 65535 65535 4294967295 4294967295 []
    let badLoc := lfh ++ cd ++ mkZ64Eocd 1 1 cd.length lfh.length ++ mkZ64Loc 999 ++
                  mkEocd 0 0 65535 65535 4294967295 4294967295 []
    let mtOk := zip_checked_zip_validate_archive_into_typed z64 0 224 1 16 1024 100 zip_checked_zip_meta_new_typed
    zip_checked_zip_validate_archive_typed z64 0 224 0 16 1024 100 = -3 ∧
    zip_checked_zip_meta_rc_typed mtOk = 224 ∧
    zip_checked_get_i64_typed mtOk 1 = 1 ∧
    zip_checked_get_i64_typed mtOk 9 = 1 ∧
    zip_checked_zip_validate_archive_typed badLoc 0 224 1 16 1024 100 = -3 := by
  dsimp only
  let nm := strBytes "a"
  let lfhEx := le16 1 ++ le16 16 ++ le64 0 ++ le64 0
  let lfh := mkLfh 0 0 0 4294967295 4294967295 nm lfhEx []
  let cdEx := le16 1 ++ le16 24 ++ le64 0 ++ le64 0 ++ le64 0
  let cd := mkCd 788 0 0 0 4294967295 4294967295 0 2175008768 4294967295 nm cdEx
  let z64 := lfh ++ cd ++ mkZ64Eocd 1 1 cd.length lfh.length ++ mkZ64Loc (lfh.length + cd.length) ++
             mkEocd 0 0 65535 65535 4294967295 4294967295 []
  let badLoc := lfh ++ cd ++ mkZ64Eocd 1 1 cd.length lfh.length ++ mkZ64Loc 999 ++
                mkEocd 0 0 65535 65535 4294967295 4294967295 []
  have hfe1 : zip_checked_find_eocd_typed z64 0 224 = 202 :=
    find_eocd_at_end z64 0 224 (by omega) (by decide) (by decide)
  have hfe2 : zip_checked_find_eocd_typed badLoc 0 224 = 202 :=
    find_eocd_at_end badLoc 0 224 (by omega) (by decide) (by decide)
  have hex_cd : zip_checked_find_z64_extra_typed z64 98 28 = 98 :=
    find_z64_extra_hit z64 98 28 (by omega) (by decide) (by decide)
  have hex_lfh : zip_checked_find_z64_extra_typed z64 31 20 = 31 :=
    find_z64_extra_hit z64 31 20 (by omega) (by decide) (by decide)
  have hps : zip_checked_zip_path_safe_p_typed z64 97 1 = true :=
    path_safe_1byte z64 97 (by decide) (by decide)
  have hseq : zip_checked_slice_eq_p_typed z64 30 97 1 = true := by
    rw [slice_eq_1byte]; decide
  have hpe_z64_0 : zip_checked_parse_eocd_into_typed z64 0 224 0 zip_checked_zip_meta_new_typed = [-3, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe1, comment_has_eocd_sig_eq_scan]; decide
  have hpe_z64_1 : zip_checked_parse_eocd_into_typed z64 0 224 1 zip_checked_zip_meta_new_typed = [0, 1, 51, 75, 202, 126, 0, 0, 0, 1] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe1, comment_has_eocd_sig_eq_scan]; decide
  have hpe_bad : zip_checked_parse_eocd_into_typed badLoc 0 224 1 zip_checked_zip_meta_new_typed = [-3, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe2, comment_has_eocd_sig_eq_scan]; decide
  have hstep0 :
      zip_checked_validate_entry_core_into_typed z64 0 51 126 51 1 100
        (zip_checked_entry_min_lfh_off_typed 0 1 0) [0, 1, 51, 75, 202, 126, 0, 0, 0, 1] =
        [126, 0, 51, 51, 0, 0, 0, 0, 97, 1] := by
    have hm1 :
        zip_checked_resolve_cd_z64_into_typed z64
          (0 + 51 + 46 + zip_checked_read_u16_typed z64 (0 + 51 + 28))
          (zip_checked_read_u16_typed z64 (0 + 51 + 30)) 1
          (zip_checked_read_u32_typed z64 (0 + 51 + 20))
          (zip_checked_read_u32_typed z64 (0 + 51 + 24))
          (zip_checked_read_u32_typed z64 (0 + 51 + 42))
          (zip_checked_read_u16_typed z64 (0 + 51 + 34))
          [0, 1, 51, 75, 202, 126, 0, 0, 0, 1] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 1] := by
      unfold zip_checked_resolve_cd_z64_into_typed
      have hr1 : zip_checked_read_u16_typed z64 (0 + 51 + 28) = 1 := by decide
      have hr2 : zip_checked_read_u16_typed z64 (0 + 51 + 30) = 28 := by decide
      simp only [hr1, hr2, show (0 : Int) + 51 + 46 + 1 = 98 by rfl, hex_cd]
      decide
    have hvlfh :
        zip_checked_validate_lfh_typed z64 0 51
          (zip_checked_get_i64_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 1] 1) 1
          (zip_checked_read_u16_typed z64 (0 + 51 + 8))
          (zip_checked_read_u16_typed z64 (0 + 51 + 10))
          (zip_checked_read_u32_typed z64 (0 + 51 + 16))
          (zip_checked_get_i64_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 1] 4)
          (zip_checked_get_i64_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 1] 5)
          97 1 = 51 := by
      unfold zip_checked_validate_lfh_typed zip_checked_check_lfh_sizes_and_dd_typed
      have hr3 : zip_checked_read_u16_typed z64 (0 + 0 + 26) = 1 := by decide
      have hr4 : zip_checked_read_u16_typed z64 (0 + 0 + 28) = 20 := by decide
      have hr5 : zip_checked_read_u32_typed z64 (0 + 0) = 67324752 := by decide
      have hr6 : zip_checked_read_u16_typed z64 (0 + 0 + 6) = 0 := by decide
      have hr7 : zip_checked_read_u16_typed z64 (0 + 51 + 8) = 0 := by decide
      have hr8 : zip_checked_read_u16_typed z64 (0 + 0 + 8) = 0 := by decide
      have hr9 : zip_checked_read_u16_typed z64 (0 + 51 + 10) = 0 := by decide
      have hr10 : zip_checked_read_u32_typed z64 (0 + 0 + 14) = 0 := by decide
      have hr11 : zip_checked_read_u32_typed z64 (0 + 51 + 16) = 0 := by decide
      have hr12 : zip_checked_read_u32_typed z64 (0 + 0 + 18) = 4294967295 := by decide
      have hr13 : zip_checked_read_u32_typed z64 (0 + 0 + 22) = 4294967295 := by decide
      have hr14 : zip_checked_read_u16_typed z64 (31 + 2) = 16 := by decide
      have hr15 : zip_checked_read_u64_safe_typed z64 (31 + 4) = 0 := by decide
      have hr16 : zip_checked_read_u64_safe_typed z64 (31 + 4 + 8) = 0 := by decide
      simp only [show zip_checked_get_i64_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 1] 1 = 0 by rfl,
                 show zip_checked_get_i64_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 1] 4 = 0 by rfl,
                 show zip_checked_get_i64_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 1] 5 = 0 by rfl,
                 hr3, hr4, hr5, hr6, hr7, hr8, hr9, hr10, hr11, hr12, hr13, hr14, hr15, hr16,
                 show (0 : Int) + 0 + 30 = 30 by rfl, show (30 : Int) + 1 = 31 by rfl,
                 hex_lfh, hseq]
      rfl
    rw [validate_entry_core_with_m1 z64 0 51 126 51 1 100 _ _ [0, 0, 0, 0, 0, 0, 0, 0, 0, 1]
        (by decide) (by decide) (by decide) hm1 (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed z64 (0 + 51 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 51 + 46 = 97 by rfl, hvlfh, hps]
    dsimp only [z64, lfh, cd, lfhEx, cdEx, nm]
    decide
  have hmtOk :
      zip_checked_zip_validate_archive_into_typed z64 0 224 1 16 1024 100 zip_checked_zip_meta_new_typed =
        [224, 1, 51, 75, 202, 0, 0, 0, 51, 1] := by
    rw [validate_archive_into_of_eocd z64 0 224 1 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe_z64_1]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 51, 75, 202, 126, 0, 0, 0, 1] 0 < 0) by decide,
               ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry z64 0 224 1 16 1024 100 51 75 202 126 1 _
        (by decide) (by omega) (by omega) hstep0]
    decide
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd z64 0 224 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe_z64_0]
    decide
  · rw [hmtOk]; decide
  · rw [hmtOk]; decide
  · rw [hmtOk]; decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd badLoc 0 224 1 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe_bad]
    decide

/-- Concrete Witness 18 (`-4`, Android APK Janus CVE-2017-13156 preamble): pins a valid single-file
    archive prepended with a 4-byte DEX preamble (`"dex\n"`) rejected with `-4` under default
    `flags = 0`, and accepted (`rc = 104`, `first_lfh_off = 4`, `features = 2`) under
    `FLAG-ALLOW-PREAMBLE` (`flags = 2`). -/
theorem witness_err_neg4_janus_preamble :
    let pre : List Int := [100, 101, 120, 10]
    let nm := strBytes "a"
    let lfh := mkLfh 0 0 0 0 0 nm [] []
    let cd := mkCd 788 0 0 0 0 0 0 2175008768 4 nm []
    let janus := pre ++ lfh ++ cd ++ mkEocd 0 0 1 1 cd.length (4 + lfh.length) []
    let mtAllow := zip_checked_zip_validate_archive_into_typed janus 0 104 2 16 1024 100 zip_checked_zip_meta_new_typed
    zip_checked_zip_validate_archive_typed janus 0 104 0 16 1024 100 = -4 ∧
    zip_checked_zip_meta_rc_typed mtAllow = 104 ∧
    zip_checked_get_i64_typed mtAllow 7 = 4 ∧
    zip_checked_get_i64_typed mtAllow 9 = 2 := by
  dsimp only
  let pre : List Int := [100, 101, 120, 10]
  let nm := strBytes "a"
  let lfh := mkLfh 0 0 0 0 0 nm [] []
  let cd := mkCd 788 0 0 0 0 0 0 2175008768 4 nm []
  let janus := pre ++ lfh ++ cd ++ mkEocd 0 0 1 1 cd.length (4 + lfh.length) []
  have hfe : zip_checked_find_eocd_typed janus 0 104 = 82 :=
    find_eocd_at_end janus 0 104 (by omega) (by decide) (by decide)
  have hpe0 : zip_checked_parse_eocd_into_typed janus 0 104 0 zip_checked_zip_meta_new_typed = [0, 1, 35, 47, 82, 82, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe, comment_has_eocd_sig_eq_scan]; decide
  have hpe2 : zip_checked_parse_eocd_into_typed janus 0 104 2 zip_checked_zip_meta_new_typed = [0, 1, 35, 47, 82, 82, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe, comment_has_eocd_sig_eq_scan]; decide
  have hps : zip_checked_zip_path_safe_p_typed janus 81 1 = true :=
    path_safe_1byte janus 81 (by decide) (by decide)
  have hseq : zip_checked_slice_eq_p_typed janus 34 81 1 = true := by
    rw [slice_eq_1byte]; decide
  have hcore0 : zip_checked_validate_entry_core_into_typed janus 0 35 82 35 0 100
      (zip_checked_entry_min_lfh_off_typed 0 0 0) [0, 1, 35, 47, 82, 82, 0, 0, 0, 0] =
      [-4, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    rw [validate_entry_core_with_m1 janus 0 35 82 35 0 100 _ _ [0, 4, 0, 0, 0, 0, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    decide
  have hcore2 : zip_checked_validate_entry_core_into_typed janus 0 35 82 35 2 100
      (zip_checked_entry_min_lfh_off_typed 0 2 0) [0, 1, 35, 47, 82, 82, 0, 0, 0, 0] =
      [82, 4, 35, 35, 0, 0, 0, 0, 81, 1] := by
    rw [validate_entry_core_with_m1 janus 0 35 82 35 2 100 _ _ [0, 4, 0, 0, 0, 0, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_validate_lfh_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed janus (0 + 35 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 35 + 46 = 81 by rfl,
               show zip_checked_get_i64_typed [0, 4, 0, 0, 0, 0, 0, 0, 0, 0] 1 = 4 by rfl,
               show (0 : Int) + 4 + 30 = 34 by rfl, hps, hseq]
    decide
  have hmtAllow : zip_checked_zip_validate_archive_into_typed janus 0 104 2 16 1024 100
      zip_checked_zip_meta_new_typed = [104, 1, 35, 47, 82, 0, 0, 4, 35, 2] := by
    rw [validate_archive_into_of_eocd janus 0 104 2 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe2]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 35, 47, 82, 82, 0, 0, 0, 0] 0 < 0) by decide,
               ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry janus 0 104 2 16 1024 100 35 47 82 82 0 _
        (by decide) (by omega) (by omega) hcore2]
    decide
  refine ⟨?_, ?_, ?_, ?_⟩
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd janus 0 104 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe0]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 35, 47, 82, 82, 0, 0, 0, 0] 0 < 0) by decide,
               ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry janus 0 104 0 16 1024 100 35 47 82 82 0 _
        (by decide) (by omega) (by omega) hcore0]
    decide
  · rw [hmtAllow]; decide
  · rw [hmtAllow]; decide
  · rw [hmtAllow]; decide

/-- Concrete Witness 19 (`-5`, Central Directory errors): pins bad CD signature (`-5`),
    CD count/size mismatch (`t_ent = 0` with non-zero `cd_sz`, `-5`), and multi-disk CD entry
    (`disk = 1`, `-5`). -/
theorem witness_err_neg5_cd_malformed :
    let nm := strBytes "a"
    let lfh := mkLfh 0 0 0 0 0 nm [] []
    let badSigCd := [0, 0, 0, 0] ++ (mkCd 788 0 0 0 0 0 0 2175008768 0 nm []).drop 4
    let zBadSig := lfh ++ badSigCd ++ mkEocd 0 0 1 1 badSigCd.length lfh.length []
    let cd := mkCd 788 0 0 0 0 0 0 2175008768 0 nm []
    let zZeroEnt := lfh ++ cd ++ mkEocd 0 0 0 0 cd.length lfh.length []
    let diskCd := mkCd 788 0 0 0 0 0 1 2175008768 0 nm []
    let zDisk := lfh ++ diskCd ++ mkEocd 0 0 1 1 diskCd.length lfh.length []
    zip_checked_zip_validate_archive_typed zBadSig 0 100 0 16 1024 100 = -5 ∧
    zip_checked_zip_validate_archive_typed zZeroEnt 0 100 0 16 1024 100 = -5 ∧
    zip_checked_zip_validate_archive_typed zDisk 0 100 0 16 1024 100 = -5 := by
  dsimp only
  let nm := strBytes "a"
  let lfh := mkLfh 0 0 0 0 0 nm [] []
  let badSigCd := [0, 0, 0, 0] ++ (mkCd 788 0 0 0 0 0 0 2175008768 0 nm []).drop 4
  let zBadSig := lfh ++ badSigCd ++ mkEocd 0 0 1 1 badSigCd.length lfh.length []
  let cd := mkCd 788 0 0 0 0 0 0 2175008768 0 nm []
  let zZeroEnt := lfh ++ cd ++ mkEocd 0 0 0 0 cd.length lfh.length []
  let diskCd := mkCd 788 0 0 0 0 0 1 2175008768 0 nm []
  let zDisk := lfh ++ diskCd ++ mkEocd 0 0 1 1 diskCd.length lfh.length []
  have hfe1 := find_eocd_at_end zBadSig 0 100 (by omega) (by decide) (by decide)
  have hfe2 := find_eocd_at_end zZeroEnt 0 100 (by omega) (by decide) (by decide)
  have hfe3 := find_eocd_at_end zDisk 0 100 (by omega) (by decide) (by decide)
  have hpe1 : zip_checked_parse_eocd_into_typed zBadSig 0 100 0 zip_checked_zip_meta_new_typed = [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe1, comment_has_eocd_sig_eq_scan]; decide
  have hpe2 : zip_checked_parse_eocd_into_typed zZeroEnt 0 100 0 zip_checked_zip_meta_new_typed = [0, 0, 31, 47, 78, 78, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe2, comment_has_eocd_sig_eq_scan]; decide
  have hpe3 : zip_checked_parse_eocd_into_typed zDisk 0 100 0 zip_checked_zip_meta_new_typed = [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe3, comment_has_eocd_sig_eq_scan]; decide
  refine ⟨?_, ?_, ?_⟩
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zBadSig 0 100 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe1]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] 0 < 0) by decide,
               ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zBadSig 0 100 0 16 1024 100 31 47 78 78 0
        [-5, -1, -1, -1, -1, -1, -1, -1, -1, -1] (by decide) (by omega) (by omega) (by decide)]
    decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zZeroEnt 0 100 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe2]
    decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zDisk 0 100 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe3]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] 0 < 0) by decide,
               ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zDisk 0 100 0 16 1024 100 31 47 78 78 0
        [-5, -1, -1, -1, -1, -1, -1, -1, -1, -1] (by decide) (by omega) (by omega) (by decide)]
    decide

/-- Concrete Witness 20 (`-6`, Local File Header errors): pins corrupted LFH signature (`-6`)
    and LFH header/data span extending past `cd_off` (`-6`). -/
theorem witness_err_neg6_lfh_malformed :
    let nm := strBytes "a"
    let badLfh := [0, 0, 0, 0] ++ (mkLfh 0 0 0 0 0 nm [] []).drop 4
    let cd := mkCd 788 0 0 0 0 0 0 2175008768 0 nm []
    let zBadSig := badLfh ++ cd ++ mkEocd 0 0 1 1 cd.length badLfh.length []
    let overLfh := le32 67324752 ++ le16 20 ++ le16 0 ++ le16 0 ++ le16 0 ++ le16 33 ++
                   le32 0 ++ le32 0 ++ le32 0 ++ le16 500 ++ le16 0 ++ nm
    let zOver := overLfh ++ cd ++ mkEocd 0 0 1 1 cd.length overLfh.length []
    zip_checked_zip_validate_archive_typed zBadSig 0 100 0 16 1024 100 = -6 ∧
    zip_checked_zip_validate_archive_typed zOver 0 100 0 16 1024 100 = -6 := by
  dsimp only
  let nm := strBytes "a"
  let badLfh := [0, 0, 0, 0] ++ (mkLfh 0 0 0 0 0 nm [] []).drop 4
  let cd := mkCd 788 0 0 0 0 0 0 2175008768 0 nm []
  let zBadSig := badLfh ++ cd ++ mkEocd 0 0 1 1 cd.length badLfh.length []
  let overLfh := le32 67324752 ++ le16 20 ++ le16 0 ++ le16 0 ++ le16 0 ++ le16 33 ++
                 le32 0 ++ le32 0 ++ le32 0 ++ le16 500 ++ le16 0 ++ nm
  let zOver := overLfh ++ cd ++ mkEocd 0 0 1 1 cd.length overLfh.length []
  have hfe1 := find_eocd_at_end zBadSig 0 100 (by omega) (by decide) (by decide)
  have hfe2 := find_eocd_at_end zOver 0 100 (by omega) (by decide) (by decide)
  have hpe1 : zip_checked_parse_eocd_into_typed zBadSig 0 100 0 zip_checked_zip_meta_new_typed = [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe1, comment_has_eocd_sig_eq_scan]; decide
  have hpe2 : zip_checked_parse_eocd_into_typed zOver 0 100 0 zip_checked_zip_meta_new_typed = [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe2, comment_has_eocd_sig_eq_scan]; decide
  have hps1 : zip_checked_zip_path_safe_p_typed zBadSig 77 1 = true :=
    path_safe_1byte zBadSig 77 (by decide) (by decide)
  have hps2 : zip_checked_zip_path_safe_p_typed zOver 77 1 = true :=
    path_safe_1byte zOver 77 (by decide) (by decide)
  have hcore1 : zip_checked_validate_entry_core_into_typed zBadSig 0 31 78 31 0 100
      (zip_checked_entry_min_lfh_off_typed 0 0 0) [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] =
      [-6, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    rw [validate_entry_core_with_m1 zBadSig 0 31 78 31 0 100 _ _ [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zBadSig (0 + 31 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 31 + 46 = 77 by rfl, hps1]
    decide
  have hcore2 : zip_checked_validate_entry_core_into_typed zOver 0 31 78 31 0 100
      (zip_checked_entry_min_lfh_off_typed 0 0 0) [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] =
      [-6, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    rw [validate_entry_core_with_m1 zOver 0 31 78 31 0 100 _ _ [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zOver (0 + 31 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 31 + 46 = 77 by rfl, hps2]
    decide
  refine ⟨?_, ?_⟩
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zBadSig 0 100 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe1]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] 0 < 0) by decide,
               ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zBadSig 0 100 0 16 1024 100 31 47 78 78 0 _
        (by decide) (by omega) (by omega) hcore1]
    decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zOver 0 100 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe2]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] 0 < 0) by decide,
               ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zOver 0 100 0 16 1024 100 31 47 78 78 0 _
        (by decide) (by omega) (by omega) hcore2]
    decide

/-- Concrete Witness 21 (`-7` & GPBF bit 3 Data Descriptors): pins Janus LFH vs CD cross-validation
    mismatches on filename, CRC-32, and method (`-7`), plus a valid signed Data Descriptor archive
    accepted under `FLAG-ALLOW-DATA-DESC` (`flags = 4`, `features = 4`) and a mismatched Data
    Descriptor CRC rejected with `-7`. -/
theorem witness_err_neg7_and_data_desc_cross_validation :
    let lfhA := mkLfh 0 0 0 0 0 (strBytes "a") [] []
    let cdB := mkCd 788 0 0 0 0 0 0 2175008768 0 (strBytes "b") []
    let zNameMis := lfhA ++ cdB ++ mkEocd 0 0 1 1 cdB.length lfhA.length []
    let cdCrc := mkCd 788 0 0 123 0 0 0 2175008768 0 (strBytes "a") []
    let zCrcMis := lfhA ++ cdCrc ++ mkEocd 0 0 1 1 cdCrc.length lfhA.length []
    let cdMeth := mkCd 788 0 8 0 0 0 0 2175008768 0 (strBytes "a") []
    let zMethMis := lfhA ++ cdMeth ++ mkEocd 0 0 1 1 cdMeth.length lfhA.length []
    let lfhDd := mkLfh 8 0 0 0 0 (strBytes "a") [] []
    let ddOk := le32 134695760 ++ le32 0 ++ le32 0 ++ le32 0
    let ddBad := le32 134695760 ++ le32 999 ++ le32 0 ++ le32 0
    let cdDd := mkCd 788 8 0 0 0 0 0 2175008768 0 (strBytes "a") []
    let zDdOk := lfhDd ++ ddOk ++ cdDd ++ mkEocd 0 0 1 1 cdDd.length (lfhDd.length + ddOk.length) []
    let zDdBad := lfhDd ++ ddBad ++ cdDd ++ mkEocd 0 0 1 1 cdDd.length (lfhDd.length + ddBad.length) []
    let mtDd := zip_checked_zip_validate_archive_into_typed zDdOk 0 116 4 16 1024 100 zip_checked_zip_meta_new_typed
    zip_checked_zip_validate_archive_typed zNameMis 0 100 0 16 1024 100 = -7 ∧
    zip_checked_zip_validate_archive_typed zCrcMis 0 100 0 16 1024 100 = -7 ∧
    zip_checked_zip_validate_archive_typed zMethMis 0 100 0 16 1024 100 = -7 ∧
    zip_checked_zip_meta_rc_typed mtDd = 116 ∧
    zip_checked_get_i64_typed mtDd 9 = 4 ∧
    zip_checked_zip_validate_archive_typed zDdBad 0 116 4 16 1024 100 = -7 := by
  dsimp only
  let lfhA := mkLfh 0 0 0 0 0 (strBytes "a") [] []
  let cdB := mkCd 788 0 0 0 0 0 0 2175008768 0 (strBytes "b") []
  let zNameMis := lfhA ++ cdB ++ mkEocd 0 0 1 1 cdB.length lfhA.length []
  let cdCrc := mkCd 788 0 0 123 0 0 0 2175008768 0 (strBytes "a") []
  let zCrcMis := lfhA ++ cdCrc ++ mkEocd 0 0 1 1 cdCrc.length lfhA.length []
  let cdMeth := mkCd 788 0 8 0 0 0 0 2175008768 0 (strBytes "a") []
  let zMethMis := lfhA ++ cdMeth ++ mkEocd 0 0 1 1 cdMeth.length lfhA.length []
  let lfhDd := mkLfh 8 0 0 0 0 (strBytes "a") [] []
  let ddOk := le32 134695760 ++ le32 0 ++ le32 0 ++ le32 0
  let ddBad := le32 134695760 ++ le32 999 ++ le32 0 ++ le32 0
  let cdDd := mkCd 788 8 0 0 0 0 0 2175008768 0 (strBytes "a") []
  let zDdOk := lfhDd ++ ddOk ++ cdDd ++ mkEocd 0 0 1 1 cdDd.length (lfhDd.length + ddOk.length) []
  let zDdBad := lfhDd ++ ddBad ++ cdDd ++ mkEocd 0 0 1 1 cdDd.length (lfhDd.length + ddBad.length) []
  have hfe1 := find_eocd_at_end zNameMis 0 100 (by omega) (by decide) (by decide)
  have hfe2 := find_eocd_at_end zCrcMis 0 100 (by omega) (by decide) (by decide)
  have hfe3 := find_eocd_at_end zMethMis 0 100 (by omega) (by decide) (by decide)
  have hfe4 := find_eocd_at_end zDdOk 0 116 (by omega) (by decide) (by decide)
  have hfe5 := find_eocd_at_end zDdBad 0 116 (by omega) (by decide) (by decide)
  have hpe1 : zip_checked_parse_eocd_into_typed zNameMis 0 100 0 zip_checked_zip_meta_new_typed = [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe1, comment_has_eocd_sig_eq_scan]; decide
  have hpe2 : zip_checked_parse_eocd_into_typed zCrcMis 0 100 0 zip_checked_zip_meta_new_typed = [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe2, comment_has_eocd_sig_eq_scan]; decide
  have hpe3 : zip_checked_parse_eocd_into_typed zMethMis 0 100 0 zip_checked_zip_meta_new_typed = [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe3, comment_has_eocd_sig_eq_scan]; decide
  have hpe4 : zip_checked_parse_eocd_into_typed zDdOk 0 116 4 zip_checked_zip_meta_new_typed = [0, 1, 47, 47, 94, 94, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe4, comment_has_eocd_sig_eq_scan]; decide
  have hpe5 : zip_checked_parse_eocd_into_typed zDdBad 0 116 4 zip_checked_zip_meta_new_typed = [0, 1, 47, 47, 94, 94, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe5, comment_has_eocd_sig_eq_scan]; decide
  have hps1 := path_safe_1byte zNameMis 77 (by decide) (by decide)
  have hps2 := path_safe_1byte zCrcMis 77 (by decide) (by decide)
  have hps3 := path_safe_1byte zMethMis 77 (by decide) (by decide)
  have hps4 := path_safe_1byte zDdOk 93 (by decide) (by decide)
  have hps5 := path_safe_1byte zDdBad 93 (by decide) (by decide)
  have hseq1 : zip_checked_slice_eq_p_typed zNameMis 30 77 1 = false := by rw [slice_eq_1byte]; decide
  have hseq2 : zip_checked_slice_eq_p_typed zCrcMis 30 77 1 = true := by rw [slice_eq_1byte]; decide
  have hseq3 : zip_checked_slice_eq_p_typed zMethMis 30 77 1 = true := by rw [slice_eq_1byte]; decide
  have hseq4 : zip_checked_slice_eq_p_typed zDdOk 30 93 1 = true := by rw [slice_eq_1byte]; decide
  have hseq5 : zip_checked_slice_eq_p_typed zDdBad 30 93 1 = true := by rw [slice_eq_1byte]; decide
  have hcore1 : zip_checked_validate_entry_core_into_typed zNameMis 0 31 78 31 0 100
      (zip_checked_entry_min_lfh_off_typed 0 0 0) [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] = [-7, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    rw [validate_entry_core_with_m1 zNameMis 0 31 78 31 0 100 _ _ [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_validate_lfh_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zNameMis (0 + 31 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 31 + 46 = 77 by rfl,
               show zip_checked_get_i64_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 1 = 0 by rfl,
               show (0 : Int) + 0 + 30 = 30 by rfl, hps1, hseq1]; decide
  have hcore2 : zip_checked_validate_entry_core_into_typed zCrcMis 0 31 78 31 0 100
      (zip_checked_entry_min_lfh_off_typed 0 0 0) [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] = [-7, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    rw [validate_entry_core_with_m1 zCrcMis 0 31 78 31 0 100 _ _ [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_validate_lfh_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zCrcMis (0 + 31 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 31 + 46 = 77 by rfl,
               show zip_checked_get_i64_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 1 = 0 by rfl,
               show (0 : Int) + 0 + 30 = 30 by rfl, hps2, hseq2]; decide
  have hcore3 : zip_checked_validate_entry_core_into_typed zMethMis 0 31 78 31 0 100
      (zip_checked_entry_min_lfh_off_typed 0 0 0) [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] = [-7, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    rw [validate_entry_core_with_m1 zMethMis 0 31 78 31 0 100 _ _ [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_validate_lfh_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zMethMis (0 + 31 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 31 + 46 = 77 by rfl,
               show zip_checked_get_i64_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 1 = 0 by rfl,
               show (0 : Int) + 0 + 30 = 30 by rfl, hps3, hseq3]; decide
  have hcore4 : zip_checked_validate_entry_core_into_typed zDdOk 0 47 94 47 4 100
      (zip_checked_entry_min_lfh_off_typed 0 4 0) [0, 1, 47, 47, 94, 94, 0, 0, 0, 0] = [94, 0, 47, 31, 0, 0, 0, 0, 93, 1] := by
    rw [validate_entry_core_with_m1 zDdOk 0 47 94 47 4 100 _ _ [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_validate_lfh_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zDdOk (0 + 47 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 47 + 46 = 93 by rfl,
               show zip_checked_get_i64_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 1 = 0 by rfl,
               show (0 : Int) + 0 + 30 = 30 by rfl, hps4, hseq4]; decide
  have hcore5 : zip_checked_validate_entry_core_into_typed zDdBad 0 47 94 47 4 100
      (zip_checked_entry_min_lfh_off_typed 0 4 0) [0, 1, 47, 47, 94, 94, 0, 0, 0, 0] = [-7, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    rw [validate_entry_core_with_m1 zDdBad 0 47 94 47 4 100 _ _ [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_validate_lfh_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zDdBad (0 + 47 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 47 + 46 = 93 by rfl,
               show zip_checked_get_i64_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 1 = 0 by rfl,
               show (0 : Int) + 0 + 30 = 30 by rfl, hps5, hseq5]; decide
  have hmtDd : zip_checked_zip_validate_archive_into_typed zDdOk 0 116 4 16 1024 100
      zip_checked_zip_meta_new_typed = [116, 1, 47, 47, 94, 0, 0, 0, 47, 4] := by
    rw [validate_archive_into_of_eocd zDdOk 0 116 4 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe4]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 47, 47, 94, 94, 0, 0, 0, 0] 0 < 0) by decide,
               ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zDdOk 0 116 4 16 1024 100 47 47 94 94 0 _ (by decide) (by omega) (by omega) hcore4]
    decide
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zNameMis 0 100 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe1]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] 0 < 0) by decide,
               ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zNameMis 0 100 0 16 1024 100 31 47 78 78 0 _ (by decide) (by omega) (by omega) hcore1]
    decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zCrcMis 0 100 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe2]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] 0 < 0) by decide,
               ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zCrcMis 0 100 0 16 1024 100 31 47 78 78 0 _ (by decide) (by omega) (by omega) hcore2]
    decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zMethMis 0 100 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe3]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] 0 < 0) by decide,
               ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zMethMis 0 100 0 16 1024 100 31 47 78 78 0 _ (by decide) (by omega) (by omega) hcore3]
    decide
  · rw [hmtDd]; decide
  · rw [hmtDd]; decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zDdBad 0 116 4 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe5]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 47, 47, 94, 94, 0, 0, 0, 0] 0 < 0) by decide,
               ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zDdBad 0 116 4 16 1024 100 47 47 94 94 0 _ (by decide) (by omega) (by omega) hcore5]
    decide

/-- Concrete Witness 22 (`-8` & `-9`, GPBF encryption / data-desc & compression method gates):
    pins encrypted GPBF bit 0 (`-8`), GPBF bit 3 without `FLAG-ALLOW-DATA-DESC` (`-8`),
    unsupported BZIP2 method `12` (`-9`), DEFLATE method `8` allowed at `flags = 0` (`features = 8`)
    and rejected `-9` under `FLAG-STORED-ONLY` (`flags = 8`), and STORED `comp != uncomp` (`-9`). -/
theorem witness_err_neg8_and_neg9_gpbf_encryption_method :
    let nm := strBytes "a"
    let zEnc := mkSingleZip 788 1 0 0 0 0 2175008768 nm []
    let zDdNoFlag := mkSingleZip 788 8 0 0 0 0 2175008768 nm []
    let zBzip2 := mkSingleZip 788 0 12 0 0 0 2175008768 nm []
    let zDeflate := mkSingleZip 788 0 8 0 1 2 2175008768 nm [3]
    let zStoredMis := mkSingleZip 788 0 0 0 1 2 2175008768 nm [65]
    let mtDefl := zip_checked_zip_validate_archive_into_typed zDeflate 0 101 0 16 1024 100 zip_checked_zip_meta_new_typed
    zip_checked_zip_validate_archive_typed zEnc 0 100 31 16 1024 100 = -8 ∧
    zip_checked_zip_validate_archive_typed zDdNoFlag 0 100 0 16 1024 100 = -8 ∧
    zip_checked_zip_validate_archive_typed zBzip2 0 100 0 16 1024 100 = -9 ∧
    zip_checked_zip_meta_rc_typed mtDefl = 101 ∧
    zip_checked_get_i64_typed mtDefl 9 = 8 ∧
    zip_checked_zip_validate_archive_typed zDeflate 0 101 8 16 1024 100 = -9 ∧
    zip_checked_zip_validate_archive_typed zStoredMis 0 101 0 16 1024 100 = -9 := by
  dsimp only
  let nm := strBytes "a"
  let zEnc := mkSingleZip 788 1 0 0 0 0 2175008768 nm []
  let zDdNoFlag := mkSingleZip 788 8 0 0 0 0 2175008768 nm []
  let zBzip2 := mkSingleZip 788 0 12 0 0 0 2175008768 nm []
  let zDeflate := mkSingleZip 788 0 8 0 1 2 2175008768 nm [3]
  let zStoredMis := mkSingleZip 788 0 0 0 1 2 2175008768 nm [65]
  have hfe1 := find_eocd_at_end zEnc 0 100 (by omega) (by decide) (by decide)
  have hfe2 := find_eocd_at_end zDdNoFlag 0 100 (by omega) (by decide) (by decide)
  have hfe3 := find_eocd_at_end zBzip2 0 100 (by omega) (by decide) (by decide)
  have hfe4 := find_eocd_at_end zDeflate 0 101 (by omega) (by decide) (by decide)
  have hfe5 := find_eocd_at_end zStoredMis 0 101 (by omega) (by decide) (by decide)
  have hpe1 : zip_checked_parse_eocd_into_typed zEnc 0 100 31 zip_checked_zip_meta_new_typed = [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe1, comment_has_eocd_sig_eq_scan]; decide
  have hpe2 : zip_checked_parse_eocd_into_typed zDdNoFlag 0 100 0 zip_checked_zip_meta_new_typed = [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe2, comment_has_eocd_sig_eq_scan]; decide
  have hpe3 : zip_checked_parse_eocd_into_typed zBzip2 0 100 0 zip_checked_zip_meta_new_typed = [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe3, comment_has_eocd_sig_eq_scan]; decide
  have hpe40 : zip_checked_parse_eocd_into_typed zDeflate 0 101 0 zip_checked_zip_meta_new_typed = [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe4, comment_has_eocd_sig_eq_scan]; decide
  have hpe48 : zip_checked_parse_eocd_into_typed zDeflate 0 101 8 zip_checked_zip_meta_new_typed = [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe4, comment_has_eocd_sig_eq_scan]; decide
  have hpe5 : zip_checked_parse_eocd_into_typed zStoredMis 0 101 0 zip_checked_zip_meta_new_typed = [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe5, comment_has_eocd_sig_eq_scan]; decide
  have hps4 := path_safe_1byte zDeflate 78 (by decide) (by decide)
  have hseq4 : zip_checked_slice_eq_p_typed zDeflate 30 78 1 = true := by rw [slice_eq_1byte]; decide
  have hcore40 : zip_checked_validate_entry_core_into_typed zDeflate 0 32 79 32 0 100
      (zip_checked_entry_min_lfh_off_typed 0 0 0) [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] = [79, 0, 32, 31, 1, 2, 0, 8, 78, 1] := by
    rw [validate_entry_core_with_m1 zDeflate 0 32 79 32 0 100 _ _ [0, 0, 0, 0, 1, 2, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_validate_lfh_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zDeflate (0 + 32 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 32 + 46 = 78 by rfl,
               show zip_checked_get_i64_typed [0, 0, 0, 0, 1, 2, 0, 0, 0, 0] 1 = 0 by rfl,
               show (0 : Int) + 0 + 30 = 30 by rfl, hps4, hseq4]; decide
  have hmtDefl : zip_checked_zip_validate_archive_into_typed zDeflate 0 101 0 16 1024 100
      zip_checked_zip_meta_new_typed = [101, 1, 32, 47, 79, 1, 2, 0, 32, 8] := by
    rw [validate_archive_into_of_eocd zDeflate 0 101 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe40]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] 0 < 0) by decide,
               ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zDeflate 0 101 0 16 1024 100 32 47 79 79 0 _ (by decide) (by omega) (by omega) hcore40]
    decide
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zEnc 0 100 31 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe1]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] 0 < 0) by decide,
               ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zEnc 0 100 31 16 1024 100 31 47 78 78 0
        [-8, -1, -1, -1, -1, -1, -1, -1, -1, -1] (by decide) (by omega) (by omega) (by decide)]
    decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zDdNoFlag 0 100 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe2]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] 0 < 0) by decide,
               ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zDdNoFlag 0 100 0 16 1024 100 31 47 78 78 0
        [-8, -1, -1, -1, -1, -1, -1, -1, -1, -1] (by decide) (by omega) (by omega) (by decide)]
    decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zBzip2 0 100 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe3]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] 0 < 0) by decide,
               ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zBzip2 0 100 0 16 1024 100 31 47 78 78 0
        [-9, -1, -1, -1, -1, -1, -1, -1, -1, -1] (by decide) (by omega) (by omega) (by decide)]
    decide
  · rw [hmtDefl]; decide
  · rw [hmtDefl]; decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zDeflate 0 101 8 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe48]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] 0 < 0) by decide,
               ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zDeflate 0 101 8 16 1024 100 32 47 79 79 0
        [-9, -1, -1, -1, -1, -1, -1, -1, -1, -1] (by decide) (by omega) (by omega) (by decide)]
    decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zStoredMis 0 101 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe5]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] 0 < 0) by decide,
               ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zStoredMis 0 101 0 16 1024 100 32 47 79 79 0
        [-9, -1, -1, -1, -1, -1, -1, -1, -1, -1] (by decide) (by omega) (by omega) (by decide)]
    decide

/-- Concrete Witness 23 (`-10`, CVE-2018-1002200 Zip-Slip & directory invariants): pins archive
    rejections for `"../a"` (`-10`), `"/a"` (`-10`), and non-zero-size directory `"d/"` (`-10`),
    acceptance of 0-byte directory `"d/"`, and `zip-path-safe?` positive/negative vectors. -/
theorem witness_err_neg10_zip_slip :
    let zTrav := mkSingleZip 788 0 0 0 0 0 2175008768 (strBytes "../a") []
    let zAbs := mkSingleZip 788 0 0 0 0 0 2175008768 (strBytes "/a") []
    let zBadDir := mkSingleZip 788 0 0 0 1 1 1106051072 (strBytes "d/") [65]
    let zOkDir := mkSingleZip 788 0 0 0 0 0 1106051072 (strBytes "d/") []
    zip_checked_zip_validate_archive_typed zTrav 0 106 0 16 1024 100 = -10 ∧
    zip_checked_zip_validate_archive_typed zAbs 0 102 0 16 1024 100 = -10 ∧
    zip_checked_zip_validate_archive_typed zBadDir 0 103 0 16 1024 100 = -10 ∧
    zip_checked_zip_validate_archive_typed zOkDir 0 102 0 16 1024 100 = 102 ∧
    zip_checked_zip_path_safe_p_typed (strBytes "dir/a.txt") 0 9 = true ∧
    zip_checked_zip_path_safe_p_typed (strBytes "d/") 0 2 = true ∧
    zip_checked_zip_path_safe_p_typed (strBytes "a\\b") 0 3 = false ∧
    zip_checked_zip_path_safe_p_typed (strBytes "C:a") 0 3 = false := by
  dsimp only
  let zTrav := mkSingleZip 788 0 0 0 0 0 2175008768 (strBytes "../a") []
  let zAbs := mkSingleZip 788 0 0 0 0 0 2175008768 (strBytes "/a") []
  let zBadDir := mkSingleZip 788 0 0 0 1 1 1106051072 (strBytes "d/") [65]
  let zOkDir := mkSingleZip 788 0 0 0 0 0 1106051072 (strBytes "d/") []
  have hfe1 := find_eocd_at_end zTrav 0 106 (by omega) (by decide) (by decide)
  have hfe2 := find_eocd_at_end zAbs 0 102 (by omega) (by decide) (by decide)
  have hfe3 := find_eocd_at_end zBadDir 0 103 (by omega) (by decide) (by decide)
  have hfe4 := find_eocd_at_end zOkDir 0 102 (by omega) (by decide) (by decide)
  have hpe1 : zip_checked_parse_eocd_into_typed zTrav 0 106 0 zip_checked_zip_meta_new_typed = [0, 1, 34, 50, 84, 84, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe1, comment_has_eocd_sig_eq_scan]; decide
  have hpe2 : zip_checked_parse_eocd_into_typed zAbs 0 102 0 zip_checked_zip_meta_new_typed = [0, 1, 32, 48, 80, 80, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe2, comment_has_eocd_sig_eq_scan]; decide
  have hpe3 : zip_checked_parse_eocd_into_typed zBadDir 0 103 0 zip_checked_zip_meta_new_typed = [0, 1, 33, 48, 81, 81, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe3, comment_has_eocd_sig_eq_scan]; decide
  have hpe4 : zip_checked_parse_eocd_into_typed zOkDir 0 102 0 zip_checked_zip_meta_new_typed = [0, 1, 32, 48, 80, 80, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe4, comment_has_eocd_sig_eq_scan]; decide
  have hps_trav : zip_checked_zip_path_safe_p_typed zTrav 80 4 = false := by
    unfold zip_checked_zip_path_safe_p_typed
    simp only [show ¬ ((4 : Int) ≤ 0) by omega, show ¬ ((4 : Int) > 4096) by omega,
               show zip_checked_check_span_typed (aU8VecLenTyped zTrav) 80 4 = true by decide,
               Bool.not_true, Bool.false_eq_true, show (4 : Int) > 1 by omega,
               show zip_checked_get_u8_typed zTrav (80 + (4 - 1)) ≠ 47 by decide,
               decide_false, ↓reduceDIte]
    rw [path_safe_loop_step_ok zTrav 80 0 4 1 (by omega) (by decide) (by omega)]
    rw [path_safe_loop_step_ok zTrav (80 + 1) 1 (4 - 1) 2 (by omega) (by decide) (by omega)]
    rw [path_safe_loop_step_neg zTrav (80 + 1 + 1) 2 (4 - 1 - 1) (by omega) (by decide)]
  have hps_abs : zip_checked_zip_path_safe_p_typed zAbs 78 2 = false := by
    unfold zip_checked_zip_path_safe_p_typed
    simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((2 : Int) > 4096) by omega,
               show zip_checked_check_span_typed (aU8VecLenTyped zAbs) 78 2 = true by decide,
               Bool.not_true, Bool.false_eq_true, show (2 : Int) > 1 by omega,
               show zip_checked_get_u8_typed zAbs (78 + (2 - 1)) ≠ 47 by decide,
               decide_false, ↓reduceDIte]
    rw [path_safe_loop_step_neg zAbs 78 0 2 (by omega) (by decide)]
  have hps_okdir : zip_checked_zip_path_safe_p_typed zOkDir 78 2 = true := by
    unfold zip_checked_zip_path_safe_p_typed
    simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((2 : Int) > 4096) by omega,
               show zip_checked_check_span_typed (aU8VecLenTyped zOkDir) 78 2 = true by decide,
               Bool.not_true, Bool.false_eq_true, show (2 : Int) > 1 by omega,
               show zip_checked_get_u8_typed zOkDir (78 + (2 - 1)) = 47 by decide,
               decide_true, ↓reduceDIte]
    rw [path_safe_loop_step_ok zOkDir 78 0 (2 - 1) 3 (by omega) (by decide) (by omega)]
    rw [path_safe_loop_zero _ _ _ _ _ (by omega)]; decide
  have hseq_okdir : zip_checked_slice_eq_p_typed zOkDir 30 78 2 = true :=
    slice_eq_2bytes zOkDir 30 78 (by decide) (by decide)
  have hcore1 : zip_checked_validate_entry_core_into_typed zTrav 0 34 84 34 0 100
      (zip_checked_entry_min_lfh_off_typed 0 0 0) [0, 1, 34, 50, 84, 84, 0, 0, 0, 0] = [-10, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    rw [validate_entry_core_with_m1 zTrav 0 34 84 34 0 100 _ _ [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zTrav (0 + 34 + 28) = 4 := by decide
    simp only [hr1, show (0 : Int) + 34 + 46 = 80 by rfl, hps_trav]; decide
  have hcore2 : zip_checked_validate_entry_core_into_typed zAbs 0 32 80 32 0 100
      (zip_checked_entry_min_lfh_off_typed 0 0 0) [0, 1, 32, 48, 80, 80, 0, 0, 0, 0] = [-10, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    rw [validate_entry_core_with_m1 zAbs 0 32 80 32 0 100 _ _ [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zAbs (0 + 32 + 28) = 2 := by decide
    simp only [hr1, show (0 : Int) + 32 + 46 = 78 by rfl, hps_abs]; decide
  have hcore3 : zip_checked_validate_entry_core_into_typed zBadDir 0 33 81 33 0 100
      (zip_checked_entry_min_lfh_off_typed 0 0 0) [0, 1, 33, 48, 81, 81, 0, 0, 0, 0] = [-10, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    rw [validate_entry_core_with_m1 zBadDir 0 33 81 33 0 100 _ _ [0, 0, 0, 0, 1, 1, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_entry_name_safe_p_typed
    have hps_bd : zip_checked_zip_path_safe_p_typed zBadDir 79 2 = true := by
      unfold zip_checked_zip_path_safe_p_typed
      simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((2 : Int) > 4096) by omega,
                 show zip_checked_check_span_typed (aU8VecLenTyped zBadDir) 79 2 = true by decide,
                 Bool.not_true, Bool.false_eq_true, show (2 : Int) > 1 by omega,
                 show zip_checked_get_u8_typed zBadDir (79 + (2 - 1)) = 47 by decide,
                 decide_true, ↓reduceDIte]
      rw [path_safe_loop_step_ok zBadDir 79 0 (2 - 1) 3 (by omega) (by decide) (by omega)]
      rw [path_safe_loop_zero _ _ _ _ _ (by omega)]; decide
    have hr1 : zip_checked_read_u16_typed zBadDir (0 + 33 + 28) = 2 := by decide
    simp only [hr1, show (0 : Int) + 33 + 46 = 79 by rfl, hps_bd]; decide
  have hcore4 : zip_checked_validate_entry_core_into_typed zOkDir 0 32 80 32 0 100
      (zip_checked_entry_min_lfh_off_typed 0 0 0) [0, 1, 32, 48, 80, 80, 0, 0, 0, 0] = [80, 0, 32, 32, 0, 0, 0, 0, 78, 2] := by
    rw [validate_entry_core_with_m1 zOkDir 0 32 80 32 0 100 _ _ [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_validate_lfh_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zOkDir (0 + 32 + 28) = 2 := by decide
    simp only [hr1, show (0 : Int) + 32 + 46 = 78 by rfl,
               show zip_checked_get_i64_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 1 = 0 by rfl,
               show (0 : Int) + 0 + 30 = 30 by rfl, hps_okdir, hseq_okdir]; decide
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zTrav 0 106 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe1]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 34, 50, 84, 84, 0, 0, 0, 0] 0 < 0) by decide, ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zTrav 0 106 0 16 1024 100 34 50 84 84 0 _ (by decide) (by omega) (by omega) hcore1]; decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zAbs 0 102 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe2]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 32, 48, 80, 80, 0, 0, 0, 0] 0 < 0) by decide, ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zAbs 0 102 0 16 1024 100 32 48 80 80 0 _ (by decide) (by omega) (by omega) hcore2]; decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zBadDir 0 103 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe3]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 33, 48, 81, 81, 0, 0, 0, 0] 0 < 0) by decide, ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zBadDir 0 103 0 16 1024 100 33 48 81 81 0 _ (by decide) (by omega) (by omega) hcore3]; decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zOkDir 0 102 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe4]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 32, 48, 80, 80, 0, 0, 0, 0] 0 < 0) by decide, ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zOkDir 0 102 0 16 1024 100 32 48 80 80 0 _ (by decide) (by omega) (by omega) hcore4]; decide
  · unfold zip_checked_zip_path_safe_p_typed
    simp only [show ¬ ((9 : Int) ≤ 0) by omega, show ¬ ((9 : Int) > 4096) by omega,
               show zip_checked_check_span_typed (aU8VecLenTyped (strBytes "dir/a.txt")) 0 9 = true by decide,
               Bool.not_true, Bool.false_eq_true, show (9 : Int) > 1 by omega,
               show zip_checked_get_u8_typed (strBytes "dir/a.txt") (0 + (9 - 1)) ≠ 47 by decide,
               decide_false, ↓reduceDIte]
    rw [path_safe_loop_step_ok _ 0 0 9 3 (by omega) (by decide) (by omega)]
    rw [path_safe_loop_step_ok _ (0 + 1) 3 (9 - 1) 3 (by omega) (by decide) (by omega)]
    rw [path_safe_loop_step_ok _ (0 + 1 + 1) 3 (9 - 1 - 1) 3 (by omega) (by decide) (by omega)]
    rw [path_safe_loop_step_ok _ (0 + 1 + 1 + 1) 3 (9 - 1 - 1 - 1) 0 (by omega) (by decide) (by omega)]
    rw [path_safe_loop_step_ok _ (0 + 1 + 1 + 1 + 1) 0 (9 - 1 - 1 - 1 - 1) 3 (by omega) (by decide) (by omega)]
    rw [path_safe_loop_step_ok _ (0 + 1 + 1 + 1 + 1 + 1) 3 (9 - 1 - 1 - 1 - 1 - 1) 3 (by omega) (by decide) (by omega)]
    rw [path_safe_loop_step_ok _ (0 + 1 + 1 + 1 + 1 + 1 + 1) 3 (9 - 1 - 1 - 1 - 1 - 1 - 1) 3 (by omega) (by decide) (by omega)]
    rw [path_safe_loop_step_ok _ (0 + 1 + 1 + 1 + 1 + 1 + 1 + 1) 3 (9 - 1 - 1 - 1 - 1 - 1 - 1 - 1) 3 (by omega) (by decide) (by omega)]
    rw [path_safe_loop_step_ok _ (0 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1) 3 (9 - 1 - 1 - 1 - 1 - 1 - 1 - 1 - 1) 3 (by omega) (by decide) (by omega)]
    rw [path_safe_loop_zero _ _ _ _ _ (by omega)]; decide
  · unfold zip_checked_zip_path_safe_p_typed
    simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((2 : Int) > 4096) by omega,
               show zip_checked_check_span_typed (aU8VecLenTyped (strBytes "d/")) 0 2 = true by decide,
               Bool.not_true, Bool.false_eq_true, show (2 : Int) > 1 by omega,
               show zip_checked_get_u8_typed (strBytes "d/") (0 + (2 - 1)) = 47 by decide,
               decide_true, ↓reduceDIte]
    rw [path_safe_loop_step_ok _ 0 0 (2 - 1) 3 (by omega) (by decide) (by omega)]
    rw [path_safe_loop_zero _ _ _ _ _ (by omega)]; decide
  · unfold zip_checked_zip_path_safe_p_typed
    simp only [show ¬ ((3 : Int) ≤ 0) by omega, show ¬ ((3 : Int) > 4096) by omega,
               show zip_checked_check_span_typed (aU8VecLenTyped (strBytes "a\\b")) 0 3 = true by decide,
               Bool.not_true, Bool.false_eq_true, show (3 : Int) > 1 by omega,
               show zip_checked_get_u8_typed (strBytes "a\\b") (0 + (3 - 1)) ≠ 47 by decide,
               decide_false, ↓reduceDIte]
    rw [path_safe_loop_step_ok _ 0 0 3 3 (by omega) (by decide) (by omega)]
    rw [path_safe_loop_step_neg _ (0 + 1) 3 (3 - 1) (by omega) (by decide)]
  · unfold zip_checked_zip_path_safe_p_typed
    simp only [show ¬ ((3 : Int) ≤ 0) by omega, show ¬ ((3 : Int) > 4096) by omega,
               show zip_checked_check_span_typed (aU8VecLenTyped (strBytes "C:a")) 0 3 = true by decide,
               Bool.not_true, Bool.false_eq_true, show (3 : Int) > 1 by omega,
               show zip_checked_get_u8_typed (strBytes "C:a") (0 + (3 - 1)) ≠ 47 by decide,
               decide_false, ↓reduceDIte]
    rw [path_safe_loop_step_ok _ 0 0 3 3 (by omega) (by decide) (by omega)]
    rw [path_safe_loop_step_neg _ (0 + 1) 3 (3 - 1) (by omega) (by decide)]

/-- Concrete Witness 24 (`-11`, POSIX symlinks across all hosts & special device modes): pins POSIX
    symlink (`0xA000`, with safe downward STORED target `"b"`) rejected with `-11` under `flags = 0`
    and accepted (`features = 16`) under `FLAG-ALLOW-SYMLINKS` (`flags = 16`), plus non-Unix host
    (`ver_made = 4884`, macOS/OSX) symlink rejected with `-11`, and FIFO (`0x1000`) rejected with
    `-11` even when `FLAG-ALLOW-SYMLINKS` is set. -/
theorem witness_err_neg11_unix_symlink_and_special :
    let nm := strBytes "a"
    let tgt := strBytes "b"
    let zSym := mkSingleZip 788 0 0 0 1 1 2717843456 nm tgt
    let zSymOsx := mkSingleZip 4884 0 0 0 1 1 2717843456 nm tgt
    let zFifo := mkSingleZip 788 0 0 0 0 0 301924352 nm []
    let mtSym := zip_checked_zip_validate_archive_into_typed zSym 0 101 16 16 1024 100 zip_checked_zip_meta_new_typed
    zip_checked_zip_validate_archive_typed zSym 0 101 0 16 1024 100 = -11 ∧
    zip_checked_zip_validate_archive_typed zSymOsx 0 101 0 16 1024 100 = -11 ∧
    zip_checked_zip_meta_rc_typed mtSym = 101 ∧
    zip_checked_get_i64_typed mtSym 9 = 16 ∧
    zip_checked_zip_validate_archive_typed zFifo 0 100 16 16 1024 100 = -11 := by
  dsimp only
  let nm := strBytes "a"
  let tgt := strBytes "b"
  let zSym := mkSingleZip 788 0 0 0 1 1 2717843456 nm tgt
  let zSymOsx := mkSingleZip 4884 0 0 0 1 1 2717843456 nm tgt
  let zFifo := mkSingleZip 788 0 0 0 0 0 301924352 nm []
  have hfe1 := find_eocd_at_end zSym 0 101 (by omega) (by decide) (by decide)
  have hfeOsx := find_eocd_at_end zSymOsx 0 101 (by omega) (by decide) (by decide)
  have hfe2 := find_eocd_at_end zFifo 0 100 (by omega) (by decide) (by decide)
  have hpe10 : zip_checked_parse_eocd_into_typed zSym 0 101 0 zip_checked_zip_meta_new_typed = [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe1, comment_has_eocd_sig_eq_scan]; decide
  have hpeOsx : zip_checked_parse_eocd_into_typed zSymOsx 0 101 0 zip_checked_zip_meta_new_typed = [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfeOsx, comment_has_eocd_sig_eq_scan]; decide
  have hpe16 : zip_checked_parse_eocd_into_typed zSym 0 101 16 zip_checked_zip_meta_new_typed = [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe1, comment_has_eocd_sig_eq_scan]; decide
  have hpe2 : zip_checked_parse_eocd_into_typed zFifo 0 100 16 zip_checked_zip_meta_new_typed = [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe2, comment_has_eocd_sig_eq_scan]; decide
  have hps1 := path_safe_1byte zSym 78 (by decide) (by decide)
  have hpsTgt := path_safe_1byte zSym 31 (by decide) (by decide)
  have hpsOsx := path_safe_1byte zSymOsx 78 (by decide) (by decide)
  have hps2 := path_safe_1byte zFifo 77 (by decide) (by decide)
  have hseq1 : zip_checked_slice_eq_p_typed zSym 30 78 1 = true := by rw [slice_eq_1byte]; decide
  have hcore10 : zip_checked_validate_entry_core_into_typed zSym 0 32 79 32 0 100
      (zip_checked_entry_min_lfh_off_typed 0 0 0) [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] = [-11, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    rw [validate_entry_core_with_m1 zSym 0 32 79 32 0 100 _ _ [0, 0, 0, 0, 1, 1, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zSym (0 + 32 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 32 + 46 = 78 by rfl, hps1]; decide
  have hcoreOsx : zip_checked_validate_entry_core_into_typed zSymOsx 0 32 79 32 0 100
      (zip_checked_entry_min_lfh_off_typed 0 0 0) [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] = [-11, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    rw [validate_entry_core_with_m1 zSymOsx 0 32 79 32 0 100 _ _ [0, 0, 0, 0, 1, 1, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zSymOsx (0 + 32 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 32 + 46 = 78 by rfl, hpsOsx]; decide
  have hcore16 : zip_checked_validate_entry_core_into_typed zSym 0 32 79 32 16 100
      (zip_checked_entry_min_lfh_off_typed 0 16 0) [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] = [79, 0, 32, 31, 1, 1, 0, 0, 78, 1] := by
    rw [validate_entry_core_with_m1 zSym 0 32 79 32 16 100 _ _ [0, 0, 0, 0, 1, 1, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_validate_lfh_typed zip_checked_entry_name_safe_p_typed zip_checked_check_symlink_target_typed
    have hr1 : zip_checked_read_u16_typed zSym (0 + 32 + 28) = 1 := by decide
    have hlex : zip_checked_read_u16_typed zSym (0 + 0 + 28) = 0 := by decide
    simp only [hr1, hlex, show (0 : Int) + 32 + 46 = 78 by rfl,
               show zip_checked_get_i64_typed [0, 0, 0, 0, 1, 1, 0, 0, 0, 0] 1 = 0 by rfl,
               show zip_checked_get_i64_typed [0, 0, 0, 0, 1, 1, 0, 0, 0, 0] 4 = 1 by rfl,
               show zip_checked_get_i64_typed [0, 0, 0, 0, 1, 1, 0, 0, 0, 0] 5 = 1 by rfl,
               show (0 : Int) + 0 + 30 = 30 by rfl, show (0 : Int) + (0 + (30 + 1 + 0)) = 31 by rfl,
               hps1, hpsTgt, hseq1]; decide
  have hcore2 : zip_checked_validate_entry_core_into_typed zFifo 0 31 78 31 16 100
      (zip_checked_entry_min_lfh_off_typed 0 16 0) [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] = [-11, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    rw [validate_entry_core_with_m1 zFifo 0 31 78 31 16 100 _ _ [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zFifo (0 + 31 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 31 + 46 = 77 by rfl, hps2]; decide
  have hmtSym : zip_checked_zip_validate_archive_into_typed zSym 0 101 16 16 1024 100
      zip_checked_zip_meta_new_typed = [101, 1, 32, 47, 79, 1, 1, 0, 32, 16] := by
    rw [validate_archive_into_of_eocd zSym 0 101 16 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe16]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] 0 < 0) by decide, ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zSym 0 101 16 16 1024 100 32 47 79 79 0 _ (by decide) (by omega) (by omega) hcore16]; decide
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zSym 0 101 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe10]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] 0 < 0) by decide, ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zSym 0 101 0 16 1024 100 32 47 79 79 0 _ (by decide) (by omega) (by omega) hcore10]; decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zSymOsx 0 101 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpeOsx]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] 0 < 0) by decide, ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zSymOsx 0 101 0 16 1024 100 32 47 79 79 0 _ (by decide) (by omega) (by omega) hcoreOsx]; decide
  · rw [hmtSym]; decide
  · rw [hmtSym]; decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zFifo 0 100 16 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe2]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 31, 47, 78, 78, 0, 0, 0, 0] 0 < 0) by decide, ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zFifo 0 100 16 16 1024 100 31 47 78 78 0 _ (by decide) (by omega) (by omega) hcore2]; decide

/-- Concrete Witness 25 (`-12` & `-13`, Overlapping-LFH & Ratio / Cap Zip-Bombs): pins a
    two-entry overlapping-LFH zip-bomb (`lfh2_off = 0 < prev_end = 31`, `-12`), a DEFLATE
    expansion-ratio zip-bomb (`comp = 1, uncomp = 500, max_ratio = 100`, `-13`), a valid
    two-entry archive exceeding `max_entries = 1` (`-13`), and a valid archive exceeding
    `max_total_uncomp = 1` (`-13`). -/
theorem witness_err_neg12_and_neg13_zip_bombs :
    let nm1 := strBytes "a"
    let nm2 := strBytes "b"
    let lfh1 := mkLfh 0 0 0 0 0 nm1 [] []
    let lfh2 := mkLfh 0 0 0 0 0 nm2 [] []
    let cd1 := mkCd 788 0 0 0 0 0 0 2175008768 0 nm1 []
    let cd2Overlap := mkCd 788 0 0 0 0 0 0 2175008768 0 nm1 []
    let zOverlap := lfh1 ++ cd1 ++ cd2Overlap ++ mkEocd 0 0 2 2 (cd1.length + cd2Overlap.length) lfh1.length []
    let cd2Valid := mkCd 788 0 0 0 0 0 0 2175008768 lfh1.length nm2 []
    let zTwoValid := lfh1 ++ lfh2 ++ cd1 ++ cd2Valid ++
                     mkEocd 0 0 2 2 (cd1.length + cd2Valid.length) (lfh1.length + lfh2.length) []
    let zBomb := mkSingleZip 788 0 8 0 1 500 2175008768 nm1 [3]
    zip_checked_zip_validate_archive_typed zOverlap 0 147 0 16 1024 100 = -12 ∧
    zip_checked_zip_validate_archive_typed zBomb 0 101 0 16 10000 100 = -13 ∧
    zip_checked_zip_validate_archive_typed zTwoValid 0 178 0 1 1024 100 = -13 ∧
    zip_checked_zip_validate_archive_typed zTwoValid 0 178 0 2 1024 100 = 178 ∧
    zip_checked_zip_validate_archive_typed zBomb 0 101 0 16 100 1000 = -13 := by
  dsimp only
  let nm1 := strBytes "a"
  let nm2 := strBytes "b"
  let lfh1 := mkLfh 0 0 0 0 0 nm1 [] []
  let lfh2 := mkLfh 0 0 0 0 0 nm2 [] []
  let cd1 := mkCd 788 0 0 0 0 0 0 2175008768 0 nm1 []
  let cd2Overlap := mkCd 788 0 0 0 0 0 0 2175008768 0 nm1 []
  let zOverlap := lfh1 ++ cd1 ++ cd2Overlap ++ mkEocd 0 0 2 2 (cd1.length + cd2Overlap.length) lfh1.length []
  let cd2Valid := mkCd 788 0 0 0 0 0 0 2175008768 lfh1.length nm2 []
  let zTwoValid := lfh1 ++ lfh2 ++ cd1 ++ cd2Valid ++
                   mkEocd 0 0 2 2 (cd1.length + cd2Valid.length) (lfh1.length + lfh2.length) []
  let zBomb := mkSingleZip 788 0 8 0 1 500 2175008768 nm1 [3]
  have hfe_ov := find_eocd_at_end zOverlap 0 147 (by omega) (by decide) (by decide)
  have hfe_tv := find_eocd_at_end zTwoValid 0 178 (by omega) (by decide) (by decide)
  have hfe_bm := find_eocd_at_end zBomb 0 101 (by omega) (by decide) (by decide)
  have hpe_ov : zip_checked_parse_eocd_into_typed zOverlap 0 147 0 zip_checked_zip_meta_new_typed = [0, 2, 31, 94, 125, 125, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe_ov, comment_has_eocd_sig_eq_scan]; decide
  have hpe_tv : zip_checked_parse_eocd_into_typed zTwoValid 0 178 0 zip_checked_zip_meta_new_typed = [0, 2, 62, 94, 156, 156, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe_tv, comment_has_eocd_sig_eq_scan]; decide
  have hpe_bm : zip_checked_parse_eocd_into_typed zBomb 0 101 0 zip_checked_zip_meta_new_typed = [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe_bm, comment_has_eocd_sig_eq_scan]; decide
  have hps_ov1 := path_safe_1byte zOverlap 77 (by decide) (by decide)
  have hseq_ov1 : zip_checked_slice_eq_p_typed zOverlap 30 77 1 = true := by rw [slice_eq_1byte]; decide
  have hcore_ov1 : zip_checked_validate_entry_core_into_typed zOverlap 0 31 125 31 0 100
      (zip_checked_entry_min_lfh_off_typed 0 0 0) [0, 2, 31, 94, 125, 125, 0, 0, 0, 0] =
      [78, 0, 31, 31, 0, 0, 0, 0, 77, 1] := by
    rw [validate_entry_core_with_m1 zOverlap 0 31 125 31 0 100 _ _ [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_validate_lfh_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zOverlap (0 + 31 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 31 + 46 = 77 by rfl,
               show zip_checked_get_i64_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 1 = 0 by rfl,
               show (0 : Int) + 0 + 30 = 30 by rfl, hps_ov1, hseq_ov1]; decide
  have hcore_ov2 : zip_checked_validate_entry_core_into_typed zOverlap 0 31 125 78 0 100
      (zip_checked_entry_min_lfh_off_typed 1 0 31) [78, 0, 31, 31, 0, 0, 0, 0, 77, 1] =
      [-12, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    rw [validate_entry_core_with_m1 zOverlap 0 31 125 78 0 100 _ _ [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    decide
  have hps_tv1 := path_safe_1byte zTwoValid 108 (by decide) (by decide)
  have hps_tv2 := path_safe_1byte zTwoValid 155 (by decide) (by decide)
  have hseq_tv1 : zip_checked_slice_eq_p_typed zTwoValid 30 108 1 = true := by rw [slice_eq_1byte]; decide
  have hseq_tv2 : zip_checked_slice_eq_p_typed zTwoValid 61 155 1 = true := by rw [slice_eq_1byte]; decide
  have hcore_tv1 : zip_checked_validate_entry_core_into_typed zTwoValid 0 62 156 62 0 100
      (zip_checked_entry_min_lfh_off_typed 0 0 0) [0, 2, 62, 94, 156, 156, 0, 0, 0, 0] =
      [109, 0, 31, 31, 0, 0, 0, 0, 108, 1] := by
    rw [validate_entry_core_with_m1 zTwoValid 0 62 156 62 0 100 _ _ [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_validate_lfh_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zTwoValid (0 + 62 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 62 + 46 = 108 by rfl,
               show zip_checked_get_i64_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 1 = 0 by rfl,
               show (0 : Int) + 0 + 30 = 30 by rfl, hps_tv1, hseq_tv1]; decide
  have hcore_tv2 : zip_checked_validate_entry_core_into_typed zTwoValid 0 62 156 109 0 100
      (zip_checked_entry_min_lfh_off_typed 1 0 31) [109, 0, 31, 31, 0, 0, 0, 0, 108, 1] =
      [156, 31, 62, 62, 0, 0, 0, 0, 155, 1] := by
    rw [validate_entry_core_with_m1 zTwoValid 0 62 156 109 0 100 _ _ [0, 31, 0, 0, 0, 0, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_validate_lfh_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zTwoValid (0 + 109 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 109 + 46 = 155 by rfl,
               show zip_checked_get_i64_typed [0, 31, 0, 0, 0, 0, 0, 0, 0, 0] 1 = 31 by rfl,
               show (0 : Int) + 31 + 30 = 61 by rfl, hps_tv2, hseq_tv2]; decide
  have hps_bm := path_safe_1byte zBomb 78 (by decide) (by decide)
  have hseq_bm : zip_checked_slice_eq_p_typed zBomb 30 78 1 = true := by rw [slice_eq_1byte]; decide
  have hcore_bm_rat : zip_checked_validate_entry_core_into_typed zBomb 0 32 79 32 0 100
      (zip_checked_entry_min_lfh_off_typed 0 0 0) [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] =
      [-13, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
    rw [validate_entry_core_with_m1 zBomb 0 32 79 32 0 100 _ _ [0, 0, 0, 0, 1, 500, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zBomb (0 + 32 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 32 + 46 = 78 by rfl, hps_bm]; decide
  have hcore_bm_ok : zip_checked_validate_entry_core_into_typed zBomb 0 32 79 32 0 1000
      (zip_checked_entry_min_lfh_off_typed 0 0 0) [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] =
      [79, 0, 32, 31, 1, 500, 0, 8, 78, 1] := by
    rw [validate_entry_core_with_m1 zBomb 0 32 79 32 0 1000 _ _ [0, 0, 0, 0, 1, 500, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_validate_lfh_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed zBomb (0 + 32 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 32 + 46 = 78 by rfl,
               show zip_checked_get_i64_typed [0, 0, 0, 0, 1, 500, 0, 0, 0, 0] 1 = 0 by rfl,
               show (0 : Int) + 0 + 30 = 30 by rfl, hps_bm, hseq_bm]; decide
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zOverlap 0 147 0 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe_ov]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 2, 31, 94, 125, 125, 0, 0, 0, 0] 0 < 0) by decide, ↓reduceIte, Int.sub_zero]
    unfold zip_checked_validate_archive_after_eocd_typed
    simp only [show zip_checked_get_i64_typed [0, 2, 31, 94, 125, 125, 0, 0, 0, 0] 1 = 2 by rfl,
               show zip_checked_get_i64_typed [0, 2, 31, 94, 125, 125, 0, 0, 0, 0] 2 = 31 by rfl,
               show zip_checked_get_i64_typed [0, 2, 31, 94, 125, 125, 0, 0, 0, 0] 3 = 94 by rfl,
               show zip_checked_get_i64_typed [0, 2, 31, 94, 125, 125, 0, 0, 0, 0] 4 = 125 by rfl,
               show zip_checked_get_i64_typed [0, 2, 31, 94, 125, 125, 0, 0, 0, 0] 5 = 125 by rfl,
               show zip_checked_get_i64_typed [0, 2, 31, 94, 125, 125, 0, 0, 0, 0] 9 = 0 by rfl,
               show ((decide (zip_checked_add_bounded_typed 31 94 < 0)) ||
                     !(decide (zip_checked_add_bounded_typed 31 94 = 125))) = false by decide,
               Bool.false_eq_true, show ¬ ((2 : Int) < 0) by omega, show ¬ ((2 : Int) > 16) by omega,
               show ¬ ((2 : Int) = 0) by omega, ↓reduceDIte]
    rw [scan_cd_loop_step zOverlap 0 147 31 94 125 125 2 0 1024 100 31 0 0 0 0 0 0 _ (2 + 1) (by omega) (by omega)]
    dsimp only; rw [hcore_ov1]
    simp only [show ¬ (zip_checked_get_i64_typed [78, 0, 31, 31, 0, 0, 0, 0, 77, 1] 0 < 0) by decide,
               ↓reduceIte,
               show ¬ (zip_checked_add_bounded_typed 0 (zip_checked_get_i64_typed [78, 0, 31, 31, 0, 0, 0, 0, 77, 1] 4) < 0 ∨
                       zip_checked_add_bounded_typed 0 (zip_checked_get_i64_typed [78, 0, 31, 31, 0, 0, 0, 0, 77, 1] 5) < 0 ∨
                       zip_checked_add_bounded_typed 0 (zip_checked_get_i64_typed [78, 0, 31, 31, 0, 0, 0, 0, 77, 1] 5) > 1024) by decide]
    rw [scan_cd_loop_step zOverlap 0 147 31 94 125 125 2 0 1024 100 _ (0 + 1) _ _ _ _ _ _ ((2 + 1) - 1) (by omega) (by omega)]
    dsimp only
    simp only [show zip_checked_get_i64_typed [78, 0, 31, 31, 0, 0, 0, 0, 77, 1] 0 = 78 by rfl,
               show zip_checked_get_i64_typed [78, 0, 31, 31, 0, 0, 0, 0, 77, 1] 2 = 31 by rfl,
               show (0 : Int) + 1 = 1 by rfl]
    rw [hcore_ov2]; decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zBomb 0 101 0 16 10000 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe_bm]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] 0 < 0) by decide, ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zBomb 0 101 0 16 10000 100 32 47 79 79 0 _ (by decide) (by omega) (by omega) hcore_bm_rat]; decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zTwoValid 0 178 0 1 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe_tv]
    decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zTwoValid 0 178 0 2 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe_tv]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 2, 62, 94, 156, 156, 0, 0, 0, 0] 0 < 0) by decide, ↓reduceIte, Int.sub_zero]
    unfold zip_checked_validate_archive_after_eocd_typed
    simp only [show zip_checked_get_i64_typed [0, 2, 62, 94, 156, 156, 0, 0, 0, 0] 1 = 2 by rfl,
               show zip_checked_get_i64_typed [0, 2, 62, 94, 156, 156, 0, 0, 0, 0] 2 = 62 by rfl,
               show zip_checked_get_i64_typed [0, 2, 62, 94, 156, 156, 0, 0, 0, 0] 3 = 94 by rfl,
               show zip_checked_get_i64_typed [0, 2, 62, 94, 156, 156, 0, 0, 0, 0] 4 = 156 by rfl,
               show zip_checked_get_i64_typed [0, 2, 62, 94, 156, 156, 0, 0, 0, 0] 5 = 156 by rfl,
               show zip_checked_get_i64_typed [0, 2, 62, 94, 156, 156, 0, 0, 0, 0] 9 = 0 by rfl,
               show ((decide (zip_checked_add_bounded_typed 62 94 < 0)) ||
                     !(decide (zip_checked_add_bounded_typed 62 94 = 156))) = false by decide,
               Bool.false_eq_true, show ¬ ((2 : Int) < 0) by omega, show ¬ ((2 : Int) > 2) by omega,
               show ¬ ((2 : Int) = 0) by omega, ↓reduceDIte]
    rw [scan_cd_loop_step zTwoValid 0 178 62 94 156 156 2 0 1024 100 62 0 0 0 0 0 0 _ (2 + 1) (by omega) (by omega)]
    dsimp only; rw [hcore_tv1]
    simp only [show ¬ (zip_checked_get_i64_typed [109, 0, 31, 31, 0, 0, 0, 0, 108, 1] 0 < 0) by decide,
               ↓reduceIte,
               show ¬ (zip_checked_add_bounded_typed 0 (zip_checked_get_i64_typed [109, 0, 31, 31, 0, 0, 0, 0, 108, 1] 4) < 0 ∨
                       zip_checked_add_bounded_typed 0 (zip_checked_get_i64_typed [109, 0, 31, 31, 0, 0, 0, 0, 108, 1] 5) < 0 ∨
                       zip_checked_add_bounded_typed 0 (zip_checked_get_i64_typed [109, 0, 31, 31, 0, 0, 0, 0, 108, 1] 5) > 1024) by decide]
    rw [scan_cd_loop_step zTwoValid 0 178 62 94 156 156 2 0 1024 100 _ (0 + 1) _ _ _ _ _ _ ((2 + 1) - 1) (by omega) (by omega)]
    dsimp only
    simp only [show zip_checked_get_i64_typed [109, 0, 31, 31, 0, 0, 0, 0, 108, 1] 0 = 109 by rfl,
               show zip_checked_get_i64_typed [109, 0, 31, 31, 0, 0, 0, 0, 108, 1] 2 = 31 by rfl,
               show (0 : Int) + 1 = 1 by rfl]
    rw [hcore_tv2]
    simp only [show ¬ (zip_checked_get_i64_typed [156, 31, 62, 62, 0, 0, 0, 0, 155, 1] 0 < 0) by decide,
               ↓reduceIte,
               show ¬ (zip_checked_add_bounded_typed (zip_checked_add_bounded_typed 0 (zip_checked_get_i64_typed [109, 0, 31, 31, 0, 0, 0, 0, 108, 1] 4))
                         (zip_checked_get_i64_typed [156, 31, 62, 62, 0, 0, 0, 0, 155, 1] 4) < 0 ∨
                       zip_checked_add_bounded_typed (zip_checked_add_bounded_typed 0 (zip_checked_get_i64_typed [109, 0, 31, 31, 0, 0, 0, 0, 108, 1] 5))
                         (zip_checked_get_i64_typed [156, 31, 62, 62, 0, 0, 0, 0, 155, 1] 5) < 0 ∨
                       zip_checked_add_bounded_typed (zip_checked_add_bounded_typed 0 (zip_checked_get_i64_typed [109, 0, 31, 31, 0, 0, 0, 0, 108, 1] 5))
                         (zip_checked_get_i64_typed [156, 31, 62, 62, 0, 0, 0, 0, 155, 1] 5) > 1024) by decide]
    rw [scan_cd_loop_done _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ (by omega) (by decide)]
    decide
  · unfold zip_checked_zip_validate_archive_typed
    rw [validate_archive_into_of_eocd zBomb 0 101 0 16 100 1000 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe_bm]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] 0 < 0) by decide, ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry zBomb 0 101 0 16 100 1000 32 47 79 79 0 _ (by decide) (by omega) (by omega) hcore_bm_ok]; decide

/-- Concrete Witness 26 (`-14`, IEEE 802.3 CRC-32, Single-Entry Inspection & STORED Round-Trip):
    pins the IEEE 802.3 CRC-32 check vector (`"123456789" -> 0xCBF43926 = 3421780262`), encoder
    `-14` rejections leaving `dst` untouched, a complete `zip-encode-single-file-archive-into` ->
    `zip-validate-archive-into` STORED round-trip (`"a"` / `"hi"`, auto-CRC), and single-entry
    `zip-validate-entry-header-into` metadata inspection. -/
theorem witness_err_neg14_entry_inspect_and_stored_roundtrip :
    let nm := strBytes "a"
    let dat := strBytes "hi"
    let enc := zip_checked_zip_encode_single_file_archive_into_typed nm 0 1 dat 0 2 (-1) (List.replicate 102 0) 0
    let mtArch := zip_checked_zip_validate_archive_into_typed enc 0 102 8 16 1024 100 zip_checked_zip_meta_new_typed
    let mtEnt := zip_checked_zip_validate_entry_header_into_typed enc 0 102 33 80 33 8 100 zip_checked_zip_meta_new_typed
    zip_checked_zip_crc32_typed (strBytes "123456789") 0 9 = 3421780262 ∧
    zip_checked_zip_encode_single_file_archive_check_typed (strBytes "../a") 0 4 dat 0 2 (-1) 200 0 = -14 ∧
    zip_checked_zip_encode_single_file_archive_check_typed nm 0 1 dat 0 2 (-1) 50 0 = -14 ∧
    zip_checked_zip_encode_single_file_archive_check_typed nm 0 1 dat 0 2 (-2) 200 0 = -14 ∧
    zip_checked_zip_encode_single_file_archive_into_typed (strBytes "../a") 0 4 dat 0 2 (-1) [9, 8, 7] 0 = [9, 8, 7] ∧
    zip_checked_zip_encode_single_file_archive_check_typed nm 0 1 dat 0 2 (-1) 102 0 = 102 ∧
    zip_checked_zip_meta_rc_typed mtArch = 102 ∧
    zip_checked_get_i64_typed mtArch 1 = 1 ∧
    zip_checked_get_i64_typed mtArch 2 = 33 ∧
    zip_checked_get_i64_typed mtArch 3 = 47 ∧
    zip_checked_get_i64_typed mtArch 5 = 2 ∧
    zip_checked_get_i64_typed mtArch 6 = 2 ∧
    zip_checked_zip_meta_rc_typed mtEnt = 80 ∧
    zip_checked_get_i64_typed mtEnt 1 = 0 ∧
    zip_checked_get_i64_typed mtEnt 2 = 33 ∧
    zip_checked_get_i64_typed mtEnt 3 = 31 ∧
    zip_checked_get_i64_typed mtEnt 4 = 2 ∧
    zip_checked_get_i64_typed mtEnt 5 = 2 ∧
    zip_checked_get_i64_typed mtEnt 7 = 0 ∧
    zip_checked_get_i64_typed mtEnt 9 = 1 := by
  dsimp only
  let nm := strBytes "a"
  let dat := strBytes "hi"
  have hcrc9 : zip_checked_zip_crc32_typed (strBytes "123456789") 0 9 = 3421780262 := by
    unfold zip_checked_zip_crc32_typed
    simp only [show zip_checked_check_span_typed (aU8VecLenTyped (strBytes "123456789")) 0 9 = true by decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [crc32_loop_step _ 0 _ 9 (by omega)]
    rw [crc32_loop_step _ (0 + 1) _ (9 - 1) (by omega)]
    rw [crc32_loop_step _ (0 + 1 + 1) _ (9 - 1 - 1) (by omega)]
    rw [crc32_loop_step _ (0 + 1 + 1 + 1) _ (9 - 1 - 1 - 1) (by omega)]
    rw [crc32_loop_step _ (0 + 1 + 1 + 1 + 1) _ (9 - 1 - 1 - 1 - 1) (by omega)]
    rw [crc32_loop_step _ (0 + 1 + 1 + 1 + 1 + 1) _ (9 - 1 - 1 - 1 - 1 - 1) (by omega)]
    rw [crc32_loop_step _ (0 + 1 + 1 + 1 + 1 + 1 + 1) _ (9 - 1 - 1 - 1 - 1 - 1 - 1) (by omega)]
    rw [crc32_loop_step _ (0 + 1 + 1 + 1 + 1 + 1 + 1 + 1) _ (9 - 1 - 1 - 1 - 1 - 1 - 1 - 1) (by omega)]
    rw [crc32_loop_step _ (0 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1) _ (9 - 1 - 1 - 1 - 1 - 1 - 1 - 1 - 1) (by omega)]
    rw [crc32_loop_zero _ _ _ _ _ (by omega)]; decide
  have hcrc_hi : zip_checked_zip_crc32_typed dat 0 2 = 3633523372 := by
    unfold zip_checked_zip_crc32_typed
    simp only [show zip_checked_check_span_typed (aU8VecLenTyped dat) 0 2 = true by decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [crc32_loop_step _ 0 _ 2 (by omega)]
    rw [crc32_loop_step _ (0 + 1) _ (2 - 1) (by omega)]
    rw [crc32_loop_zero _ _ _ _ _ (by omega)]; decide
  have hps_nm : zip_checked_zip_path_safe_p_typed nm 0 1 = true :=
    path_safe_1byte nm 0 (by decide) (by decide)
  have hps_bad : zip_checked_zip_path_safe_p_typed (strBytes "../a") 0 4 = false := by
    unfold zip_checked_zip_path_safe_p_typed
    simp only [show ¬ ((4 : Int) ≤ 0) by omega, show ¬ ((4 : Int) > 4096) by omega,
               show zip_checked_check_span_typed (aU8VecLenTyped (strBytes "../a")) 0 4 = true by decide,
               Bool.not_true, Bool.false_eq_true, show (4 : Int) > 1 by omega,
               show zip_checked_get_u8_typed (strBytes "../a") (0 + (4 - 1)) ≠ 47 by decide,
               decide_false, ↓reduceDIte]
    rw [path_safe_loop_step_ok _ 0 0 4 1 (by omega) (by decide) (by omega)]
    rw [path_safe_loop_step_ok _ (0 + 1) 1 (4 - 1) 2 (by omega) (by decide) (by omega)]
    rw [path_safe_loop_step_neg _ (0 + 1 + 1) 2 (4 - 1 - 1) (by omega) (by decide)]
  have hchk_bad : zip_checked_zip_encode_single_file_archive_check_typed (strBytes "../a") 0 4 dat 0 2 (-1) 200 0 = -14 := by
    unfold zip_checked_zip_encode_single_file_archive_check_typed zip_checked_entry_name_safe_p_typed
    simp only [hps_bad]; decide
  have hchk_ok : zip_checked_zip_encode_single_file_archive_check_typed nm 0 1 dat 0 2 (-1) 102 0 = 102 := by
    unfold zip_checked_zip_encode_single_file_archive_check_typed zip_checked_entry_name_safe_p_typed
    simp only [hps_nm]; decide
  let expectedEnc := mkSingleZip 788 0 0 3633523372 2 2 2175008768 nm dat
  have henc : zip_checked_zip_encode_single_file_archive_into_typed nm 0 1 dat 0 2 (-1) (List.replicate 102 0) 0 = expectedEnc := by
    unfold zip_checked_zip_encode_single_file_archive_into_typed
    have hlen : aU8VecLenTyped (List.replicate 102 (0 : Int)) = 102 := by decide
    simp only [hlen, hchk_ok, show ¬ ((102 : Int) < 0) by omega, ↓reduceDIte, hcrc_hi]
    dsimp only [zip_checked_copy_u8_typed]
    simp only [show ¬ ((1 : Int) ≤ 0) by omega, show ¬ ((2 : Int) ≤ 0) by omega, ↓reduceDIte]
    rw [copy_u8_loop_step nm 0 _ _ 1 (by omega), copy_u8_loop_zero _ _ _ _ _ _ (by omega)]
    rw [copy_u8_loop_step dat 0 _ _ 2 (by omega), copy_u8_loop_step dat (0 + 1) _ _ (2 - 1) (by omega),
        copy_u8_loop_zero _ _ _ _ _ _ (by omega)]
    rw [copy_u8_loop_step nm 0 _ _ 1 (by omega), copy_u8_loop_zero _ _ _ _ _ _ (by omega)]
    decide
  have hfe := find_eocd_at_end expectedEnc 0 102 (by omega) (by decide) (by decide)
  have hpe : zip_checked_parse_eocd_into_typed expectedEnc 0 102 8 zip_checked_zip_meta_new_typed = [0, 1, 33, 47, 80, 80, 0, 0, 0, 0] := by
    unfold zip_checked_parse_eocd_into_typed; dsimp only; rw [hfe, comment_has_eocd_sig_eq_scan]; decide
  have hps_enc := path_safe_1byte expectedEnc 79 (by decide) (by decide)
  have hseq_enc : zip_checked_slice_eq_p_typed expectedEnc 30 79 1 = true := by rw [slice_eq_1byte]; decide
  have hcore_arch : zip_checked_validate_entry_core_into_typed expectedEnc 0 33 80 33 8 100
      (zip_checked_entry_min_lfh_off_typed 0 8 0) [0, 1, 33, 47, 80, 80, 0, 0, 0, 0] =
      [80, 0, 33, 31, 2, 2, 3633523372, 0, 79, 1] := by
    rw [validate_entry_core_with_m1 expectedEnc 0 33 80 33 8 100 _ _ [0, 0, 0, 0, 2, 2, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_validate_lfh_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed expectedEnc (0 + 33 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 33 + 46 = 79 by rfl,
               show zip_checked_get_i64_typed [0, 0, 0, 0, 2, 2, 0, 0, 0, 0] 1 = 0 by rfl,
               show (0 : Int) + 0 + 30 = 30 by rfl, hps_enc, hseq_enc]; decide
  have hmtArch : zip_checked_zip_validate_archive_into_typed expectedEnc 0 102 8 16 1024 100
      zip_checked_zip_meta_new_typed = [102, 1, 33, 47, 80, 2, 2, 0, 33, 0] := by
    rw [validate_archive_into_of_eocd expectedEnc 0 102 8 16 1024 100 _ _ (by decide) (by decide)
        (by omega) (by omega) (by omega) (by decide) (by omega) (by omega) (by decide) hpe]
    simp only [show ¬ (zip_checked_get_i64_typed [0, 1, 33, 47, 80, 80, 0, 0, 0, 0] 0 < 0) by decide, ↓reduceIte, Int.sub_zero]
    rw [validate_after_eocd_1entry expectedEnc 0 102 8 16 1024 100 33 47 80 80 0 _ (by decide) (by omega) (by omega) hcore_arch]; decide
  have hmtEnt : zip_checked_zip_validate_entry_header_into_typed expectedEnc 0 102 33 80 33 8 100
      zip_checked_zip_meta_new_typed = [80, 0, 33, 31, 2, 2, 3633523372, 0, 79, 1] := by
    unfold zip_checked_zip_validate_entry_header_into_typed
    simp only [show zip_checked_check_bounds_typed (aU8VecLenTyped expectedEnc) 0 102 = true by decide,
               show zip_checked_zip_flags_valid_p_typed 8 = true by decide,
               show ¬ ((100 : Int) < 0) by omega, show ¬ ((100 : Int) > 1048576) by omega,
               show ¬ (aI64VecLenTyped zip_checked_zip_meta_new_typed < 10) by decide,
               show ¬ ((33 : Int) < 0) by omega, show ¬ ((80 : Int) < 33) by omega,
               show ¬ ((80 : Int) > 102 - 0) by omega, show ¬ ((33 : Int) < 33) by omega,
               show ¬ ((33 : Int) > 80) by omega,
               Bool.not_true, decide_false, Bool.false_eq_true, ↓reduceDIte]
    rw [validate_entry_core_with_m1 expectedEnc 0 33 80 33 8 100 0 _ [0, 0, 0, 0, 2, 2, 0, 0, 0, 0]
        (by decide) (by decide) (by decide) (by decide) (by decide)]
    unfold zip_checked_finish_entry_into_typed zip_checked_validate_lfh_typed zip_checked_entry_name_safe_p_typed
    have hr1 : zip_checked_read_u16_typed expectedEnc (0 + 33 + 28) = 1 := by decide
    simp only [hr1, show (0 : Int) + 33 + 46 = 79 by rfl,
               show zip_checked_get_i64_typed [0, 0, 0, 0, 2, 2, 0, 0, 0, 0] 1 = 0 by rfl,
               show (0 : Int) + 0 + 30 = 30 by rfl, hps_enc, hseq_enc]; decide
  rw [henc, hmtArch, hmtEnt]
  refine ⟨hcrc9, hchk_bad, by decide, by decide, ?_, hchk_ok,
          by decide, by decide, by decide, by decide, by decide, by decide,
          by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide⟩
  · unfold zip_checked_zip_encode_single_file_archive_into_typed
    have hchk3 : zip_checked_zip_encode_single_file_archive_check_typed (strBytes "../a") 0 4 (strBytes "hi") 0 2 (-1)
        (aU8VecLenTyped ([9, 8, 7] : List Int)) 0 = -14 := by
      unfold zip_checked_zip_encode_single_file_archive_check_typed zip_checked_entry_name_safe_p_typed
      simp only [hps_bad]; decide
    simp only [hchk3, show (-14 : Int) < 0 by omega, ↓reduceDIte]

/-! ## Complete Axiom Audit (100% of 26 Public Theorems: 15 Universal + 11 Witnesses) -/

/-- Theorem 27 (Extra-Field TLV Hardening, Embedded EOCD-in-Comment & ZIP64 Streaming DD):
    - Universally proves `find-z64-extra` rejects 1..3 dangling tail bytes (`-3`), truncated TLV
      payloads (`dsz > ex_l - 4`, `-3`), Info-ZIP Unicode Path `0x7075` (`-10`), Info-ZIP Unicode
      Comment `0x6375` (`-10`), and duplicate ZIP64 `0x0001` tags (`-3`);
    - Universally proves `comment-has-eocd-sig?` detects an embedded `PK\x05\x06` (`0x06054b50`)
      at the start of any EOCD comment of length `>= 4`;
    - Concretely pins Python `zipfile` streaming ZIP64 Data Descriptor compatibility
      (`GPBF bit 3`, LFH sentinels `0xFFFFFFFF` + `0x0001` 16B zero extra + 24B signed ZIP64 DD). -/
theorem zip_extra_tlv_and_eocd_comment_hardening (buf : List Int) (ex_s ex_l start eoff span : Int) :
    ((1 ≤ ex_l → ex_l < 4 → zip_checked_find_z64_extra_typed buf ex_s ex_l = -3) ∧
     (4 ≤ ex_l → zip_checked_read_u16_typed buf (ex_s + 2) > ex_l - 4 →
       zip_checked_find_z64_extra_typed buf ex_s ex_l = -3) ∧
     (4 ≤ ex_l → zip_checked_read_u16_typed buf (ex_s + 2) ≤ ex_l - 4 →
       (zip_checked_read_u16_typed buf ex_s = 28789 ∨ zip_checked_read_u16_typed buf ex_s = 25461) →
       zip_checked_find_z64_extra_typed buf ex_s ex_l = -10) ∧
     (zip_checked_find_z64_extra_typed [1, 0, 0, 0, 1, 0, 0, 0] 0 8 = -3) ∧
     (∀ k : Int, 1 ≤ k → k ≤ span - eoff - 4 →
       zip_checked_read_u32_typed buf (start + (eoff + k)) = 101010256 →
       zip_checked_comment_has_eocd_sig_p_typed buf start eoff span = true) ∧
     (let z64dd : List Int :=
        [80, 75, 3, 4, 45, 0, 8, 0, 0, 0, 0, 0, 0, 0,
         0, 0, 0, 0, 255, 255, 255, 255, 255, 255, 255, 255, 1, 0, 20, 0,
         97,
         1, 0, 16, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
         98,
         80, 75, 7, 8, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0]
      zip_checked_check_lfh_sizes_and_dd_typed z64dd 0 0 31 20 52 76 5 true 0 1 1 = 76)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro h1 h4
    unfold zip_checked_find_z64_extra_typed
    simp only [show ¬ (ex_l ≤ 0) by omega, ↓reduceDIte]
    have hrem : Int.fdiv ex_l 4 + 1 > 0 := by
      simp only [Int.fdiv_eq_ediv, show (0 : Int) ≤ 4 by omega, true_or, ↓reduceIte, Int.sub_zero]; omega
    unfold zip_checked_find_z64_extra_loop_typed
    simp only [show ¬ (ex_s = ex_s + ex_l) by omega, show ¬ (Int.fdiv ex_l 4 + 1 ≤ 0) by omega,
               show (ex_s + ex_l) - ex_s < 4 by omega, ↓reduceDIte]
  · intro h4 hov
    unfold zip_checked_find_z64_extra_typed
    simp only [show ¬ (ex_l ≤ 0) by omega, ↓reduceDIte]
    have hrem : Int.fdiv ex_l 4 + 1 > 0 := by
      simp only [Int.fdiv_eq_ediv, show (0 : Int) ≤ 4 by omega, true_or, ↓reduceIte, Int.sub_zero]; omega
    unfold zip_checked_find_z64_extra_loop_typed
    simp only [show ¬ (ex_s = ex_s + ex_l) by omega, show ¬ (Int.fdiv ex_l 4 + 1 ≤ 0) by omega,
               show ¬ ((ex_s + ex_l) - ex_s < 4) by omega,
               show zip_checked_read_u16_typed buf (ex_s + 2) > (ex_s + ex_l) - (ex_s + 4) by omega, ↓reduceDIte]
  · intro h4 hfit htag
    unfold zip_checked_find_z64_extra_typed
    simp only [show ¬ (ex_l ≤ 0) by omega, ↓reduceDIte]
    have hrem : Int.fdiv ex_l 4 + 1 > 0 := by
      simp only [Int.fdiv_eq_ediv, show (0 : Int) ≤ 4 by omega, true_or, ↓reduceIte, Int.sub_zero]; omega
    unfold zip_checked_find_z64_extra_loop_typed
    simp only [show ¬ (ex_s = ex_s + ex_l) by omega, show ¬ (Int.fdiv ex_l 4 + 1 ≤ 0) by omega,
               show ¬ ((ex_s + ex_l) - ex_s < 4) by omega,
               show ¬ (zip_checked_read_u16_typed buf (ex_s + 2) > (ex_s + ex_l) - (ex_s + 4)) by omega, ↓reduceDIte]
    rcases htag with h | h <;> rw [h] <;> simp only [decide_true, Bool.true_or, Bool.or_true, ↓reduceDIte]
  · unfold zip_checked_find_z64_extra_typed
    simp only [show ¬ ((8 : Int) ≤ 0) by omega, ↓reduceDIte, show (0 : Int) + 8 = 8 by rfl,
               show Int.fdiv 8 4 + 1 = 3 by decide]
    conv => lhs; unfold zip_checked_find_z64_extra_loop_typed
    simp only [show ¬ ((0 : Int) = 8) by omega, show ¬ ((3 : Int) ≤ 0) by omega,
               show ¬ ((8 : Int) - 0 < 4) by omega,
               show zip_checked_read_u16_typed [1, 0, 0, 0, 1, 0, 0, 0] 0 = 1 by decide,
               show zip_checked_read_u16_typed [1, 0, 0, 0, 1, 0, 0, 0] (0 + 2) = 0 by decide,
               show ¬ ((0 : Int) > 8 - (0 + 4)) by omega, show ¬ ((1 : Int) = 28789) by decide,
               show ¬ ((1 : Int) = 25461) by decide, decide_false, Bool.or_self, Bool.false_eq_true,
               show ¬ ((-2 : Int) ≥ 0) by omega, ↓reduceDIte,
               show ((0 : Int) + 4) + 0 = 4 by rfl, show (3 : Int) - 1 = 2 by rfl]
    unfold zip_checked_find_z64_extra_loop_typed
    simp only [show ¬ ((4 : Int) = 8) by omega, show ¬ ((2 : Int) ≤ 0) by omega,
               show ¬ ((8 : Int) - 4 < 4) by omega,
               show zip_checked_read_u16_typed [1, 0, 0, 0, 1, 0, 0, 0] 4 = 1 by decide,
               show zip_checked_read_u16_typed [1, 0, 0, 0, 1, 0, 0, 0] (4 + 2) = 0 by decide,
               show ¬ ((0 : Int) > 8 - (4 + 4)) by omega, show ¬ ((1 : Int) = 28789) by decide,
               show ¬ ((1 : Int) = 25461) by decide, decide_false, Bool.or_self, Bool.false_eq_true,
               show (0 : Int) ≥ 0 by omega, ↓reduceDIte]
  · intro k hk1 hk2 hsig
    have hloop : ∀ (d : Nat) (pos rem : Int) (hrem : rem ≥ 0),
        (↑d : Int) < rem →
        zip_checked_read_u32_typed buf (pos + ↑d) = 101010256 →
        zip_checked_comment_has_eocd_sig_loop_typed buf pos rem hrem = true := by
      intro d
      induction d with
      | zero =>
        intro pos rem hrem hlt hhit
        unfold zip_checked_comment_has_eocd_sig_loop_typed
        simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
        simp only [Int.ofNat_zero, Int.add_zero] at hhit
        simp only [hhit, ↓reduceDIte]
      | succ m ih =>
        intro pos rem hrem hlt hhit
        unfold zip_checked_comment_has_eocd_sig_loop_typed
        simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
        by_cases hnow : zip_checked_read_u32_typed buf pos = 101010256
        · simp only [hnow, ↓reduceDIte]
        · simp only [hnow, ↓reduceDIte]
          exact ih (pos + 1) (rem - 1) (by omega) (by omega) (by
            have hidx : pos + 1 + ↑m = pos + ↑(m + 1) := by omega
            rw [hidx]; exact hhit)
    unfold zip_checked_comment_has_eocd_sig_p_typed
    simp only [show ¬ (span - (eoff + 1) < 4) by omega, ↓reduceDIte]
    obtain ⟨d, hd⟩ := Int.eq_ofNat_of_zero_le (show 0 ≤ k - 1 by omega)
    have hidx : start + (eoff + 1) + ↑d = start + (eoff + k) := by omega
    exact hloop d (start + (eoff + 1)) (span - (eoff + 1) - 3) (by omega) (by omega) (by rw [hidx]; exact hsig)
  · dsimp only
    let z64dd : List Int :=
      [80, 75, 3, 4, 45, 0, 8, 0, 0, 0, 0, 0, 0, 0,
       0, 0, 0, 0, 255, 255, 255, 255, 255, 255, 255, 255, 1, 0, 20, 0,
       97,
       1, 0, 16, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
       98,
       80, 75, 7, 8, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0]
    have hz : zip_checked_find_z64_extra_typed z64dd 31 20 = 31 :=
      find_z64_extra_hit z64dd 31 20 (by omega) (by decide) (by decide)
    unfold zip_checked_check_lfh_sizes_and_dd_typed
    dsimp only
    rw [hz]
    decide

#print axioms zip_flags_bounds_exact
#print axioms zip_fixnum61_bounds_safe
#print axioms zip_meta_fail_and_undersized_hygiene
#print axioms zip_validate_bad_args_and_undersized_meta_rejected
#print axioms zip_path_safe_rejects_zip_slip
#print axioms zip_stored_comp_eq_uncomp_and_method_gate
#print axioms zip_ratio_exceeded_overflow_free_exact
#print axioms zip_eocd_bounds_and_janus_preamble_gate
#print axioms zip_encoders_error_leave_dst_untouched
#print axioms zip_wrapper_propagation_exact
#print axioms zip_gpbf_and_unix_mode_gates
#print axioms zip_lfh_cd_cross_validation_impossibility
#print axioms zip_overlapping_lfh_impossibility
#print axioms zip_caps_monotonicity
#print axioms zip_le_int_and_crc32_bounds
#print axioms witness_err_neg1_and_neg2_args_eocd_trailing
#print axioms witness_err_neg3_and_valid_zip64
#print axioms witness_err_neg4_janus_preamble
#print axioms witness_err_neg5_cd_malformed
#print axioms witness_err_neg6_lfh_malformed
#print axioms witness_err_neg7_and_data_desc_cross_validation
#print axioms witness_err_neg8_and_neg9_gpbf_encryption_method
#print axioms witness_err_neg10_zip_slip
#print axioms witness_err_neg11_unix_symlink_and_special
#print axioms witness_err_neg12_and_neg13_zip_bombs
#print axioms witness_err_neg14_entry_inspect_and_stored_roundtrip
#print axioms zip_extra_tlv_and_eocd_comment_hardening

end ZipCheckedProof
