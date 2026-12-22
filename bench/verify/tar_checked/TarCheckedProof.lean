-- @alien-proof: extracted
/-
  TarCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/tar_checked.aln` (POSIX.1-1988 ustar + POSIX.1-2001 PAX Anti-CVE
  Tar Archive Validator, Entry Indexer, Tar-Slip/Link-Escape Guard & Canonical USTAR Encoders),
  extracted mechanically into `TarCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import TarCheckedExtracted

namespace TarCheckedProof
open AlienPrelude TarCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Universal Primitives, Bounds, 61-Bit Rounding & Hygiene -/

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

private theorem i64Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 ≤ i) (hj0 : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) j = aI64VecRefTyped xs j := by
  unfold aI64VecRefTyped aI64VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem put_i64_len (mt : List Int) (i v : Int) :
    aI64VecLenTyped (tar_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold tar_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (tar_checked_put_i64_typed mt i v) i = v := by
  unfold tar_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (tar_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold tar_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

/-- Universal exact specification of `tar-flags-valid?` (`flags in 0..15`) and flag bit constants. -/
theorem tar_flags_bounds_exact (flags : Int) :
    (tar_checked_tar_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 15) ∧
    tar_checked_flag_allow_links_typed = 1 ∧
    tar_checked_flag_allow_pax_typed = 2 ∧
    tar_checked_flag_allow_gnu_magic_typed = 4 ∧
    tar_checked_flag_allow_trailing_typed = 8 := by
  refine ⟨?_, rfl, rfl, rfl, rfl⟩
  simp only [tar_checked_tar_flags_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq]

/-- Universal metadata failure hygiene: `meta-fail` preserves length, writes `err` to slot 0
    (`tar-meta-rc`), clears slots `1..7` to `-1` whenever `len(mt) >= 8`, and leaves
    undersized `mt` (`len(mt) < 8`) completely untouched. -/
theorem tar_meta_fail_clears_all_slots (mt : List Int) (err : Int) :
    aI64VecLenTyped (tar_checked_meta_fail_typed mt err) = aI64VecLenTyped mt ∧
    (aI64VecLenTyped mt < 8 → tar_checked_meta_fail_typed mt err = mt) ∧
    (8 ≤ aI64VecLenTyped mt →
      tar_checked_tar_meta_rc_typed (tar_checked_meta_fail_typed mt err) = err ∧
      aI64VecRefTyped (tar_checked_meta_fail_typed mt err) 0 = err ∧
      ∀ i : Int, 1 ≤ i → i < 8 →
        aI64VecRefTyped (tar_checked_meta_fail_typed mt err) i = -1) := by
  have hlen : aI64VecLenTyped (tar_checked_meta_fail_typed mt err) = aI64VecLenTyped mt := by
    unfold tar_checked_meta_fail_typed tar_checked_meta_write_typed; split
    · rfl
    · repeat rw [put_i64_len]
  refine ⟨hlen, ?_, ?_⟩
  · intro hlt
    unfold tar_checked_meta_fail_typed tar_checked_meta_write_typed
    simp only [hlt, ↓reduceDIte]
  · intro hge
    have href : ∀ i : Int, 0 ≤ i → i < 8 →
        aI64VecRefTyped (tar_checked_meta_fail_typed mt err) i = if i = 0 then err else -1 := by
      intro i hi0 hi1
      unfold tar_checked_meta_fail_typed tar_checked_meta_write_typed
      simp only [show ¬ (aI64VecLenTyped mt < 8) by omega, ↓reduceDIte]
      have hc : i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
      rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
      all_goals
        repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
        rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
        rfl
    have h0 := href 0 (by omega) (by omega)
    refine ⟨?_, by simpa using h0, fun i hi1 hi8 => by
      have hi := href i (by omega) hi8
      simp only [show i ≠ 0 by omega, ↓reduceIte] at hi
      exact hi⟩
    unfold tar_checked_tar_meta_rc_typed tar_checked_get_i64_typed
    rw [hlen]
    simp only [show ¬ (aI64VecLenTyped mt < 8) by omega, ↓reduceDIte,
               show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
    simpa using h0

/-- Universal rejection of invalid arguments (`-1`) and sub-1024-byte truncated spans (`-2`):
    bad flags, out-of-bounds `[start, end)`, `max-entries` outside `1..65536`, or negative /
    overflowing byte caps always fail closed with `-1` and `tar-valid? = false`. -/
theorem tar_validate_bad_flags_and_bounds_rejected
    (buf : List Int) (start end_ flags max_entries max_entry max_total : Int) :
    ((flags < 0 ∨ flags > 15 ∨
      start < 0 ∨ end_ < start ∨ end_ > aU8VecLenTyped buf ∨
      max_entries < 1 ∨ max_entries > 65536 ∨
      max_entry < 0 ∨ max_entry > tar_checked_max_fixnum_typed ∨
      max_total < 0 ∨ max_total > tar_checked_max_fixnum_typed) →
      tar_checked_tar_validate_typed buf start end_ flags max_entries max_entry max_total = -1 ∧
      tar_checked_tar_valid_p_typed buf start end_ flags max_entries max_entry max_total = false) ∧
    (0 ≤ flags → flags ≤ 15 →
     0 ≤ start → start ≤ end_ → end_ ≤ aU8VecLenTyped buf →
     1 ≤ max_entries → max_entries ≤ 65536 →
     0 ≤ max_entry → max_entry ≤ tar_checked_max_fixnum_typed →
     0 ≤ max_total → max_total ≤ tar_checked_max_fixnum_typed →
     end_ - start < 1024 →
      tar_checked_tar_validate_typed buf start end_ flags max_entries max_entry max_total = -2 ∧
      tar_checked_tar_valid_p_typed buf start end_ flags max_entries max_entry max_total = false) := by
  have hmeta8 : aI64VecLenTyped tar_checked_tar_meta_new_typed = 8 := by decide
  have hrc_fail : ∀ e : Int,
      tar_checked_tar_meta_rc_typed (tar_checked_meta_fail_typed tar_checked_tar_meta_new_typed e) = e := by
    intro e
    exact ((tar_meta_fail_clears_all_slots tar_checked_tar_meta_new_typed e).2.2 (by omega)).1
  have hbuf_nn : 0 ≤ aU8VecLenTyped buf := by
    unfold aU8VecLenTyped; exact Int.natCast_nonneg _
  constructor
  · intro hbad
    have hcond :
        (if _h : !tar_checked_check_bounds_typed (aU8VecLenTyped buf) start end_ then true
         else if _h : !tar_checked_tar_flags_valid_p_typed flags then true
         else if _h : max_entries < 1 then true
         else if _h : max_entries > 65536 then true
         else if _h : max_entry < 0 then true
         else if _h : max_entry > tar_checked_max_fixnum_typed then true
         else if _h : max_total < 0 then true
         else decide (max_total > tar_checked_max_fixnum_typed)) = true := by
      unfold tar_checked_check_bounds_typed tar_checked_tar_flags_valid_p_typed
      repeat (split; · rfl)
      simp only [Bool.not_eq_true', Bool.and_eq_false_iff, Bool.and_eq_true,
        decide_eq_true_eq, decide_eq_false_iff_not] at *
      rcases hbad with h | h | h | h | h | h | h | h | h | h | h <;> omega
    have hv : tar_checked_tar_validate_typed buf start end_ flags max_entries max_entry max_total = -1 := by
      unfold tar_checked_tar_validate_typed tar_checked_tar_validate_into_typed tar_checked_validate_core_into_typed
      dsimp only
      rw [hcond]
      simp only [↓reduceDIte]
      unfold tar_checked_fail_out_typed
      simp only [show (-1 : Int) < 0 by omega, ↓reduceDIte]
      exact hrc_fail (-1)
    exact ⟨hv, by unfold tar_checked_tar_valid_p_typed; rw [hv]; decide⟩
  · intro hf0 hf1 hs0 hse he1 hme0 hme1 hmb0 hmb1 hmt0 hmt1 hshort
    have hcb : tar_checked_check_bounds_typed (aU8VecLenTyped buf) start end_ = true := by
      unfold tar_checked_check_bounds_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : tar_checked_tar_flags_valid_p_typed flags = true := by
      unfold tar_checked_tar_flags_valid_p_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hv : tar_checked_tar_validate_typed buf start end_ flags max_entries max_entry max_total = -2 := by
      unfold tar_checked_tar_validate_typed tar_checked_tar_validate_into_typed tar_checked_validate_core_into_typed
      dsimp only
      simp only [hcb, hfv, hmeta8, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
                 show ¬ (max_entries < 1) by omega, show ¬ (max_entries > 65536) by omega,
                 show ¬ (max_entry < 0) by omega, show ¬ (max_entry > tar_checked_max_fixnum_typed) by omega,
                 show ¬ (max_total < 0) by omega, show ¬ (max_total > tar_checked_max_fixnum_typed) by omega,
                 decide_false, show ¬ ((8 : Int) < 8) by omega, show ¬ ((-1 : Int) = 0) by omega,
                 show ¬ ((-1 : Int) > 0) by omega, Bool.and_false, Bool.false_and, Bool.or_false,
                 hshort]
      unfold tar_checked_fail_out_typed
      simp only [show (-1 : Int) < 0 by omega, ↓reduceDIte]
      exact hrc_fail (-2)
    exact ⟨hv, by unfold tar_checked_tar_valid_p_typed; rw [hv]; decide⟩

/-- Universal 61-bit Tar-Bomb size-rounding safety: `ceil512-bounded` rejects negatives and
    61-bit overflows (`> 2^60 - 512`) with `-1`, and otherwise produces an exact 512-byte-aligned
    padded size in `[sz, sz + 511]` within `0..2^60 - 1`. -/
theorem tar_61bit_size_rounding_safe (sz : Int) :
    (sz < 0 → tar_checked_ceil512_bounded_typed sz = -1) ∧
    (0 ≤ sz → sz ≤ tar_checked_max_fixnum_typed - 511 →
      let padded := tar_checked_ceil512_bounded_typed sz
      sz ≤ padded ∧ padded < sz + 512 ∧
      Int.fmod padded 512 = 0 ∧
      0 ≤ padded ∧ padded ≤ tar_checked_max_fixnum_typed) ∧
    (sz > tar_checked_max_fixnum_typed - 511 →
      tar_checked_ceil512_bounded_typed sz = -1) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hneg
    unfold tar_checked_ceil512_bounded_typed
    simp only [hneg, ↓reduceDIte]
  · intro h0 hle
    dsimp only
    unfold tar_checked_ceil512_bounded_typed tar_checked_add_bounded_typed tar_checked_max_fixnum_typed at *
    have hmod_ge : 0 ≤ Int.fmod sz 512 := Int.fmod_nonneg_of_pos sz (by omega)
    have hmod_lt : Int.fmod sz 512 < 512 := Int.fmod_lt_of_pos sz (by omega)
    simp only [show ¬ (sz < 0) by omega, ↓reduceDIte]
    split
    · rename_i hr0
      simp only [show ¬ ((0 : Int) < 0) by omega,
                 show ¬ (sz > 1152921504606846975 - 0) by omega,
                 decide_false, Bool.false_eq_true, ↓reduceDIte, Int.add_zero]
      omega
    · rename_i hrne
      simp only [show ¬ (512 - Int.fmod sz 512 < 0) by omega,
                 show ¬ (sz > 1152921504606846975 - (512 - Int.fmod sz 512)) by omega,
                 decide_false, Bool.false_eq_true, ↓reduceDIte]
      have hdiv : Int.fmod (sz + (512 - Int.fmod sz 512)) 512 = 0 := by
        simp only [Int.fmod_eq_emod, show (0 : Int) ≤ 512 by omega, true_or, ↓reduceIte, Int.add_zero]
        omega
      omega
  · intro hgt
    unfold tar_checked_ceil512_bounded_typed tar_checked_add_bounded_typed tar_checked_max_fixnum_typed at *
    have hmod_ge : 0 ≤ Int.fmod sz 512 := Int.fmod_nonneg_of_pos sz (by omega)
    have hmod_lt : Int.fmod sz 512 < 512 := Int.fmod_lt_of_pos sz (by omega)
    simp only [show ¬ (sz < 0) by omega, ↓reduceDIte]
    split
    · rename_i hr0
      have hgt2 : sz > 1152921504606846975 - 0 := by
        simp only [Int.fmod_eq_emod, show (0 : Int) ≤ 512 by omega, true_or, ↓reduceIte, Int.add_zero] at hr0
        omega
      simp only [show ¬ ((0 : Int) < 0) by omega, hgt2, decide_true, ↓reduceDIte]
    · rename_i hrne
      have hgt2 : sz > 1152921504606846975 - (512 - Int.fmod sz 512) := by
        simp only [Int.fmod_eq_emod, show (0 : Int) ≤ 512 by omega, true_or, ↓reduceIte, Int.add_zero] at hrne ⊢
        omega
      simp only [show ¬ (512 - Int.fmod sz 512 < 0) by omega, hgt2, decide_true, ↓reduceDIte]

/-- Universal SUID (`04000`), SGID (`02000`), sticky (`01000`), and out-of-range mode prohibition:
    any `mode < 0` or `mode > 511` (`0777`) is universally rejected with `-13` on every allowed
    typeflag in `validate-type-and-mode`, and with `-14` by `tar-encode-hdr-check`. -/
theorem tar_mode_suid_sgid_sticky_forbidden
    (tflag mode flags : Int) (has_pax : Bool)
    (hbad_mode : mode < 0 ∨ mode > 511) :
    ((tflag = 0 ∨ tflag = 48 ∨ tflag = 53) →
      tar_checked_validate_type_and_mode_typed tflag mode flags has_pax = -13) ∧
    ((tflag = 49 ∨ tflag = 50) → tar_checked_flag_set_p_typed flags 1 = true →
      tar_checked_validate_type_and_mode_typed tflag mode flags has_pax = -13) ∧
    (tflag = 120 → tar_checked_flag_set_p_typed flags 2 = true → has_pax = false →
      tar_checked_validate_type_and_mode_typed tflag mode flags has_pax = -13) ∧
    (∀ (name prefix_ linkname : List Int) (np nl pp pl lp ll uid gid sz mtime dlen doff : Int),
      tar_checked_tar_encode_hdr_check_typed name np nl prefix_ pp pl linkname lp ll
        mode uid gid sz mtime tflag dlen doff = -14) := by
  have hm : ((decide (mode < 0)) || (decide (mode > 511))) = true := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad_mode
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro ht
    unfold tar_checked_validate_type_and_mode_typed
    have h1 : (((decide (tflag = 48)) || (decide (tflag = 0))) || (decide (tflag = 53))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [h1, hm, ↓reduceDIte]
  · intro ht hfl
    unfold tar_checked_validate_type_and_mode_typed
    have h1 : (((decide (tflag = 48)) || (decide (tflag = 0))) || (decide (tflag = 53))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have h2 : ((decide (tflag = 49)) || (decide (tflag = 50))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [h1, h2, hfl, hm, Bool.false_eq_true, Bool.not_true, ↓reduceDIte]
  · intro ht hfp hnp
    subst ht; subst hnp
    unfold tar_checked_validate_type_and_mode_typed
    have h1 : (((decide ((120 : Int) = 48)) || (decide ((120 : Int) = 0))) || (decide ((120 : Int) = 53))) = false := by decide
    have h2 : ((decide ((120 : Int) = 49)) || (decide ((120 : Int) = 50))) = false := by decide
    simp only [h1, h2, hfp, hm, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  · intro name prefix_ linkname np nl pp pl lp ll uid gid sz mtime dlen doff
    have h_or : ∀ (p : Prop) [Decidable p], (if _h : p then true else true) = true := by
      intro p _; split <;> rfl
    have hm_if : (if _h : mode < 0 then true else if _h : mode > 511 then true else
        if _h : uid < 0 then true else if _h : uid > tar_checked_max_octal_7_typed then true else
        if _h : gid < 0 then true else if _h : gid > tar_checked_max_octal_7_typed then true else
        if _h : sz < 0 then true else if _h : sz > tar_checked_max_octal_11_typed then true else
        if _h : mtime < 0 then true else decide (mtime > tar_checked_max_octal_11_typed)) = true := by
      rcases hbad_mode with hlt | hgt
      · simp only [hlt, ↓reduceDIte]
      · simp only [show ¬ (mode < 0) by omega, hgt, ↓reduceDIte]
    unfold tar_checked_tar_encode_hdr_check_typed
    rw [hm_if]
    simp only [h_or, ↓reduceDIte]

/-! ## Section 2: Universal Security Invariants (Anti-Tar-Slip, Links, Devices, PAX, Checksum, Encoders) -/

private theorem link_next_st_slash_zero (st : Int)
    (hge : ¬ tar_checked_link_next_st_typed 47 st < 0) :
    tar_checked_link_next_st_typed 47 st = 0 := by
  unfold tar_checked_link_next_st_typed at hge ⊢
  simp only [show tar_checked_path_byte_bad_p_typed 47 = false by decide,
             Bool.false_eq_true, ↓reduceDIte] at hge ⊢
  by_cases h3 : st = 3
  · simp only [h3, ↓reduceDIte]
  · simp only [h3, ↓reduceDIte] at hge; omega

private theorem link_safe_loop_rejects_bad_byte_nat (k : Nat) :
    ∀ (buf : List Int) (i st : Int) (j : Int),
    0 ≤ j → j < ↑k →
    tar_checked_path_byte_bad_p_typed (tar_checked_get_u8_typed buf (i + j)) = true →
    tar_checked_link_safe_loop_typed buf i st (↑k) (by omega) = false := by
  induction k with
  | zero => intro _ _ _ j hj0 hj1; omega
  | succ m ih =>
    intro buf i st j hj0 hj1 hbad
    unfold tar_checked_link_safe_loop_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    by_cases hjz : j = 0
    · subst hjz
      simp only [Int.add_zero] at hbad
      have hns : tar_checked_link_next_st_typed (tar_checked_get_u8_typed buf i) st = -1 := by
        unfold tar_checked_link_next_st_typed; simp only [hbad, ↓reduceDIte]
      rw [hns]; simp only [show (-1 : Int) < 0 by omega, ↓reduceDIte]
    · split
      · rfl
      · exact ih buf (i + 1) _ (j - 1) (by omega) (by omega) (by
          rw [show i + 1 + (j - 1) = i + j by omega]; exact hbad)

private theorem link_safe_loop_rejects_double_slash_nat (k : Nat) :
    ∀ (buf : List Int) (i st : Int) (j : Int),
    0 ≤ j → j + 1 < ↑k →
    tar_checked_get_u8_typed buf (i + j) = 47 →
    tar_checked_get_u8_typed buf (i + j + 1) = 47 →
    tar_checked_link_safe_loop_typed buf i st (↑k) (by omega) = false := by
  induction k with
  | zero => intro _ _ _ j _ hj1; omega
  | succ m ih =>
    intro buf i st j hj0 hj1 h1 h2
    unfold tar_checked_link_safe_loop_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    by_cases hjz : j = 0
    · subst hjz
      simp only [Int.add_zero] at h1 h2
      split
      · rfl
      · rename_i hge
        have hnst : tar_checked_link_next_st_typed (tar_checked_get_u8_typed buf i) st = 0 := by
          rw [h1] at hge ⊢; exact link_next_st_slash_zero st hge
        rw [hnst]
        unfold tar_checked_link_safe_loop_typed
        simp only [show ¬ ((↑m : Int) ≤ 0) by omega, ↓reduceDIte, h2]
        have hns2 : tar_checked_link_next_st_typed 47 0 = -1 := by decide
        rw [hns2]; simp only [show (-1 : Int) < 0 by omega, ↓reduceDIte]
    · split
      · rfl
      · exact ih buf (i + 1) _ (j - 1) (by omega) (by omega)
          (by rw [show i + 1 + (j - 1) = i + j by omega]; exact h1)
          (by rw [show i + 1 + (j - 1) + 1 = i + j + 1 by omega]; exact h2)

private theorem link_safe_loop_rejects_trailing_slash_nat (k : Nat) :
    ∀ (buf : List Int) (i st : Int),
    1 ≤ k →
    tar_checked_get_u8_typed buf (i + ↑k - 1) = 47 →
    tar_checked_link_safe_loop_typed buf i st (↑k) (by omega) = false := by
  induction k with
  | zero => intro _ _ _ h; omega
  | succ m ih =>
    intro buf i st _ hlast
    unfold tar_checked_link_safe_loop_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    cases m with
    | zero =>
      have hi : tar_checked_get_u8_typed buf i = 47 := by
        rw [show i = i + ↑(0 + 1) - 1 by omega]; exact hlast
      split
      · rfl
      · rename_i hge
        have hnst : tar_checked_link_next_st_typed (tar_checked_get_u8_typed buf i) st = 0 := by
          rw [hi] at hge ⊢; exact link_next_st_slash_zero st hge
        rw [hnst]
        unfold tar_checked_link_safe_loop_typed
        simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]; decide
    | succ m' =>
      split
      · rfl
      · exact ih buf (i + 1) _ (by omega)
          (by rw [show i + 1 + ↑(m' + 1) - 1 = i + ↑(m' + 1 + 1) - 1 by omega]; exact hlast)

private theorem link_safe_loop_rejects_dotdot_slash_nat (k : Nat) :
    ∀ (buf : List Int) (i st : Int) (j : Int),
    0 ≤ j → j + 3 < ↑k →
    tar_checked_get_u8_typed buf (i + j) = 47 →
    tar_checked_get_u8_typed buf (i + j + 1) = 46 →
    tar_checked_get_u8_typed buf (i + j + 2) = 46 →
    tar_checked_get_u8_typed buf (i + j + 3) = 47 →
    tar_checked_link_safe_loop_typed buf i st (↑k) (by omega) = false := by
  induction k with
  | zero => intro _ _ _ j _ hj1; omega
  | succ m ih =>
    intro buf i st j hj0 hj1 h0 h1 h2 h3
    unfold tar_checked_link_safe_loop_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    by_cases hjz : j = 0
    · subst hjz
      simp only [Int.add_zero] at h0 h1 h2 h3
      split
      · rfl
      · rename_i hge
        have hnst : tar_checked_link_next_st_typed (tar_checked_get_u8_typed buf i) st = 0 := by
          rw [h0] at hge ⊢; exact link_next_st_slash_zero st hge
        rw [hnst]
        unfold tar_checked_link_safe_loop_typed
        simp only [show ¬ ((↑m : Int) ≤ 0) by omega, ↓reduceDIte, h1,
                   show tar_checked_link_next_st_typed 46 0 = 1 by decide,
                   show ¬ ((1 : Int) < 0) by omega]
        unfold tar_checked_link_safe_loop_typed
        simp only [show ¬ ((↑m : Int) - 1 ≤ 0) by omega, ↓reduceDIte,
                   show i + 1 + 1 = i + 2 by omega, h2,
                   show tar_checked_link_next_st_typed 46 1 = 2 by decide,
                   show ¬ ((2 : Int) < 0) by omega]
        unfold tar_checked_link_safe_loop_typed
        simp only [show ¬ ((↑m : Int) - 1 - 1 ≤ 0) by omega, ↓reduceDIte,
                   show i + 2 + 1 = i + 3 by omega, h3,
                   show tar_checked_link_next_st_typed 47 2 = -1 by decide,
                   show (-1 : Int) < 0 by omega]
    · split
      · rfl
      · exact ih buf (i + 1) _ (j - 1) (by omega) (by omega)
          (by rw [show i + 1 + (j - 1) = i + j by omega]; exact h0)
          (by rw [show i + 1 + (j - 1) + 1 = i + j + 1 by omega]; exact h1)
          (by rw [show i + 1 + (j - 1) + 2 = i + j + 2 by omega]; exact h2)
          (by rw [show i + 1 + (j - 1) + 3 = i + j + 3 by omega]; exact h3)

/-- Universal CVE-2007-4559 Tar-Slip impossibility for `tar-path-safe?`:
    for ANY buffer `buf` and ANY slice `[pos, pos + plen)`, `tar-path-safe?` rejects:
    (1) empty/negative paths, (2) leading `'/'`, (3) any bad byte (NUL/CTL `< 0x20`, DEL `0x7F`,
    backslash `'\\'`, colon `':'`), (4) `"."` and `".."`, (5) leading `"./"` and `"../"`,
    (6) double slash `"//"`, (7) trailing `'/'`, and (8) interior `"/../"` traversal. -/
theorem tar_path_safe_rejects_tar_slip (buf : List Int) (pos plen : Int) :
    (plen ≤ 0 → tar_checked_tar_path_safe_p_typed buf pos plen = false) ∧
    (tar_checked_get_u8_typed buf pos = 47 →
      tar_checked_tar_path_safe_p_typed buf pos plen = false) ∧
    ((∃ j : Int, 0 ≤ j ∧ j < plen ∧
        (tar_checked_get_u8_typed buf (pos + j) < 32 ∨
         tar_checked_get_u8_typed buf (pos + j) = 127 ∨
         tar_checked_get_u8_typed buf (pos + j) = 92 ∨
         tar_checked_get_u8_typed buf (pos + j) = 58)) →
      tar_checked_tar_path_safe_p_typed buf pos plen = false) ∧
    (plen = 1 → tar_checked_get_u8_typed buf pos = 46 →
      tar_checked_tar_path_safe_p_typed buf pos plen = false) ∧
    (plen = 2 → tar_checked_get_u8_typed buf pos = 46 →
      tar_checked_get_u8_typed buf (pos + 1) = 46 →
      tar_checked_tar_path_safe_p_typed buf pos plen = false) ∧
    (plen ≥ 2 → tar_checked_get_u8_typed buf pos = 46 →
      tar_checked_get_u8_typed buf (pos + 1) = 47 →
      tar_checked_tar_path_safe_p_typed buf pos plen = false) ∧
    (plen ≥ 3 → tar_checked_get_u8_typed buf pos = 46 →
      tar_checked_get_u8_typed buf (pos + 1) = 46 →
      tar_checked_get_u8_typed buf (pos + 2) = 47 →
      tar_checked_tar_path_safe_p_typed buf pos plen = false) ∧
    ((∃ j : Int, 0 ≤ j ∧ j + 1 < plen ∧
        tar_checked_get_u8_typed buf (pos + j) = 47 ∧
        tar_checked_get_u8_typed buf (pos + j + 1) = 47) →
      tar_checked_tar_path_safe_p_typed buf pos plen = false) ∧
    (plen ≥ 1 → tar_checked_get_u8_typed buf (pos + plen - 1) = 47 →
      tar_checked_tar_path_safe_p_typed buf pos plen = false) ∧
    ((∃ j : Int, 0 ≤ j ∧ j + 3 < plen ∧
        tar_checked_get_u8_typed buf (pos + j) = 47 ∧
        tar_checked_get_u8_typed buf (pos + j + 1) = 46 ∧
        tar_checked_get_u8_typed buf (pos + j + 2) = 46 ∧
        tar_checked_get_u8_typed buf (pos + j + 3) = 47) →
      tar_checked_tar_path_safe_p_typed buf pos plen = false) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hle
    unfold tar_checked_tar_path_safe_p_typed tar_checked_tar_link_safe_p_typed
    simp only [show ¬ (plen > 0) by omega, ↓reduceDIte]
  · intro hslash
    unfold tar_checked_tar_path_safe_p_typed tar_checked_tar_link_safe_p_typed
    split
    · rename_i hpos
      simp only [show (0 : Int) ≥ 0 by omega, show (0 : Int) ≤ 1048576 by omega, ↓reduceDIte]
      split
      · unfold tar_checked_link_safe_loop_typed
        simp only [show ¬ (plen ≤ 0) by omega, ↓reduceDIte, hslash]
        have hns : tar_checked_link_next_st_typed 47 0 = -1 := by decide
        rw [hns]; simp only [show (-1 : Int) < 0 by omega, ↓reduceDIte]
      · rfl
    · rfl
  · rintro ⟨j, hj0, hj1, hbad⟩
    have hplen : 0 < plen := by omega
    obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le (show 0 ≤ plen by omega)
    unfold tar_checked_tar_path_safe_p_typed tar_checked_tar_link_safe_p_typed
    simp only [hplen, show (0 : Int) ≥ 0 by omega, show (0 : Int) ≤ 1048576 by omega, ↓reduceDIte]
    split
    · subst hk
      exact link_safe_loop_rejects_bad_byte_nat k buf pos 0 j hj0 hj1 (by
        unfold tar_checked_path_byte_bad_p_typed
        simp only [Bool.or_eq_true, decide_eq_true_eq]
        rcases hbad with h | h | h | h <;> omega)
    · rfl
  · intro h1 hb0
    subst h1
    unfold tar_checked_tar_path_safe_p_typed tar_checked_tar_link_safe_p_typed
    simp only [show (1 : Int) > 0 by omega, show (0 : Int) ≥ 0 by omega,
               show (0 : Int) ≤ 1048576 by omega, ↓reduceDIte]
    split
    · unfold tar_checked_link_safe_loop_typed
      simp only [show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte, hb0]
      have hns : tar_checked_link_next_st_typed 46 0 = 1 := by decide
      rw [hns]; simp only [show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte,
                           show (1 : Int) - 1 = 0 by omega]
      unfold tar_checked_link_safe_loop_typed
      simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
      decide
    · rfl
  · intro h2 hb0 hb1
    subst h2
    unfold tar_checked_tar_path_safe_p_typed tar_checked_tar_link_safe_p_typed
    simp only [show (2 : Int) > 0 by omega, show (0 : Int) ≥ 0 by omega,
               show (0 : Int) ≤ 1048576 by omega, ↓reduceDIte]
    split
    · unfold tar_checked_link_safe_loop_typed
      simp only [show ¬ ((2 : Int) ≤ 0) by omega, ↓reduceDIte, hb0]
      have hns1 : tar_checked_link_next_st_typed 46 0 = 1 := by decide
      rw [hns1]; simp only [show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte, show (2 : Int) - 1 = 1 by omega]
      unfold tar_checked_link_safe_loop_typed
      simp only [show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte, hb1]
      have hns2 : tar_checked_link_next_st_typed 46 1 = 2 := by decide
      rw [hns2]; simp only [show ¬ ((2 : Int) < 0) by omega, ↓reduceDIte, show (1 : Int) - 1 = 0 by omega]
      unfold tar_checked_link_safe_loop_typed
      simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
      decide
    · rfl
  · intro hge hb0 hb1
    unfold tar_checked_tar_path_safe_p_typed tar_checked_tar_link_safe_p_typed
    simp only [show plen > 0 by omega, show (0 : Int) ≥ 0 by omega,
               show (0 : Int) ≤ 1048576 by omega, ↓reduceDIte]
    split
    · unfold tar_checked_link_safe_loop_typed
      simp only [show ¬ (plen ≤ 0) by omega, ↓reduceDIte, hb0]
      have hns1 : tar_checked_link_next_st_typed 46 0 = 1 := by decide
      rw [hns1]; simp only [show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte]
      unfold tar_checked_link_safe_loop_typed
      simp only [show ¬ (plen - 1 ≤ 0) by omega, ↓reduceDIte, hb1]
      have hns2 : tar_checked_link_next_st_typed 47 1 = -1 := by decide
      rw [hns2]; simp only [show (-1 : Int) < 0 by omega, ↓reduceDIte]
    · rfl
  · intro hge hb0 hb1 hb2
    unfold tar_checked_tar_path_safe_p_typed tar_checked_tar_link_safe_p_typed
    simp only [show plen > 0 by omega, show (0 : Int) ≥ 0 by omega,
               show (0 : Int) ≤ 1048576 by omega, ↓reduceDIte]
    split
    · unfold tar_checked_link_safe_loop_typed
      simp only [show ¬ (plen ≤ 0) by omega, ↓reduceDIte, hb0]
      have hns1 : tar_checked_link_next_st_typed 46 0 = 1 := by decide
      rw [hns1]; simp only [show ¬ ((1 : Int) < 0) by omega, ↓reduceDIte]
      unfold tar_checked_link_safe_loop_typed
      simp only [show ¬ (plen - 1 ≤ 0) by omega, ↓reduceDIte, hb1]
      have hns2 : tar_checked_link_next_st_typed 46 1 = 2 := by decide
      rw [hns2]; simp only [show ¬ ((2 : Int) < 0) by omega, ↓reduceDIte]
      unfold tar_checked_link_safe_loop_typed
      simp only [show ¬ (plen - 1 - 1 ≤ 0) by omega, ↓reduceDIte,
                 show pos + 1 + 1 = pos + 2 by omega, hb2]
      have hns3 : tar_checked_link_next_st_typed 47 2 = -1 := by decide
      rw [hns3]; simp only [show (-1 : Int) < 0 by omega, ↓reduceDIte]
    · rfl
  · rintro ⟨j, hj0, hj1, h1, h2⟩
    have hplen : 0 < plen := by omega
    obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le (show 0 ≤ plen by omega)
    unfold tar_checked_tar_path_safe_p_typed tar_checked_tar_link_safe_p_typed
    simp only [hplen, show (0 : Int) ≥ 0 by omega, show (0 : Int) ≤ 1048576 by omega, ↓reduceDIte]
    split
    · subst hk; exact link_safe_loop_rejects_double_slash_nat k buf pos 0 j hj0 hj1 h1 h2
    · rfl
  · intro hge hlast
    obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le (show 0 ≤ plen by omega)
    unfold tar_checked_tar_path_safe_p_typed tar_checked_tar_link_safe_p_typed
    simp only [show plen > 0 by omega, show (0 : Int) ≥ 0 by omega,
               show (0 : Int) ≤ 1048576 by omega, ↓reduceDIte]
    split
    · subst hk; exact link_safe_loop_rejects_trailing_slash_nat k buf pos 0 (by omega) hlast
    · rfl
  · rintro ⟨j, hj0, hj1, h0, h1, h2, h3⟩
    have hplen : 0 < plen := by omega
    obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le (show 0 ≤ plen by omega)
    unfold tar_checked_tar_path_safe_p_typed tar_checked_tar_link_safe_p_typed
    simp only [hplen, show (0 : Int) ≥ 0 by omega, show (0 : Int) ≤ 1048576 by omega, ↓reduceDIte]
    split
    · subst hk; exact link_safe_loop_rejects_dotdot_slash_nat k buf pos 0 j hj0 hj1 h0 h1 h2 h3
    · rfl

/-- Universal symlink (`'2'`) and hardlink (`'1'`) defense (sealing symlink chain root escape &
    PAX/ustar depth differential):
    (1) Without `FLAG-ALLOW-LINKS` (`bit 0`), `validate-type-and-mode` universally returns `-8`;
    (2) `tar-link-safe?` universally rejects absolute targets starting with `'/'`, exact `".."`,
    leading `"../"`, and interior `"/../"` for EVERY `parent_depth` and BOTH `is_sym = true/false`;
    (3) Even with `FLAG-ALLOW-LINKS`, `validate-entry-paths-and-links` rejects non-zero size
    with `-8` (when ustar path is valid and no PAX override applies). -/
theorem tar_symlink_hardlink_blocked_without_flag
    (tflag mode flags : Int) (has_pax : Bool) (ht : tflag = 49 ∨ tflag = 50) :
    (tar_checked_flag_set_p_typed flags 1 = false →
      tar_checked_validate_type_and_mode_typed tflag mode flags has_pax = -8) ∧
    (∀ (buf : List Int) (pos llen pdepth : Int) (is_sym : Bool),
      tar_checked_get_u8_typed buf pos = 47 →
      tar_checked_tar_link_safe_p_typed buf pos llen pdepth is_sym = false) ∧
    (∀ (buf : List Int) (pos llen pdepth : Int) (is_sym : Bool),
      ((llen = 2 ∧ tar_checked_get_u8_typed buf pos = 46 ∧
        tar_checked_get_u8_typed buf (pos + 1) = 46) ∨
       (llen ≥ 3 ∧ tar_checked_get_u8_typed buf pos = 46 ∧
        tar_checked_get_u8_typed buf (pos + 1) = 46 ∧
        tar_checked_get_u8_typed buf (pos + 2) = 47) ∨
       (∃ j : Int, 0 ≤ j ∧ j + 3 < llen ∧
        tar_checked_get_u8_typed buf (pos + j) = 47 ∧
        tar_checked_get_u8_typed buf (pos + j + 1) = 46 ∧
        tar_checked_get_u8_typed buf (pos + j + 2) = 46 ∧
        tar_checked_get_u8_typed buf (pos + j + 3) = 47)) →
      tar_checked_tar_link_safe_p_typed buf pos llen pdepth is_sym = false) ∧
    (∀ (buf : List Int) (hdr eff_sz : Int),
      tar_checked_validate_ustar_path_typed buf hdr tflag = 0 →
      eff_sz ≠ 0 →
      tar_checked_validate_entry_paths_and_links_typed buf hdr tflag eff_sz (-1) 0 = -8) := by
  have hlink_eq_path : ∀ (buf : List Int) (pos llen pdepth : Int) (is_sym : Bool),
      tar_checked_tar_path_safe_p_typed buf pos llen = false →
      tar_checked_tar_link_safe_p_typed buf pos llen pdepth is_sym = false := by
    intro buf pos llen pdepth is_sym hpf
    unfold tar_checked_tar_path_safe_p_typed at hpf
    unfold tar_checked_tar_link_safe_p_typed at hpf ⊢
    split
    · split
      · split
        · split
          · simp only [show (0 : Int) ≥ 0 by omega, show (0 : Int) ≤ 1048576 by omega, ↓reduceDIte, *] at hpf
            exact hpf
          · rfl
        · rfl
      · rfl
    · rfl
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hno
    unfold tar_checked_validate_type_and_mode_typed
    have h1 : (((decide (tflag = 48)) || (decide (tflag = 0))) || (decide (tflag = 53))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have h2 : ((decide (tflag = 49)) || (decide (tflag = 50))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact ht
    simp only [h1, h2, hno, Bool.false_eq_true, Bool.not_false, ↓reduceDIte]
  · intro buf pos llen pdepth is_sym hslash
    exact hlink_eq_path buf pos llen pdepth is_sym
      ((tar_path_safe_rejects_tar_slip buf pos llen).2.1 hslash)
  · intro buf pos llen pdepth is_sym hdd
    apply hlink_eq_path buf pos llen pdepth is_sym
    rcases hdd with ⟨h2, hb0, hb1⟩ | ⟨h3, hb0, hb1, hb2⟩ | ⟨j, hj0, hj1, ha, hb, hc, hd⟩
    · exact (tar_path_safe_rejects_tar_slip buf pos llen).2.2.2.2.1 h2 hb0 hb1
    · exact (tar_path_safe_rejects_tar_slip buf pos llen).2.2.2.2.2.2.1 h3 hb0 hb1 hb2
    · exact (tar_path_safe_rejects_tar_slip buf pos llen).2.2.2.2.2.2.2.2.2 ⟨j, hj0, hj1, ha, hb, hc, hd⟩
  · intro buf hdr eff_sz hpath hnz
    unfold tar_checked_validate_entry_paths_and_links_typed tar_checked_pax_lookup_typed
    have hl : ((decide (tflag = 49)) || (decide (tflag = 50))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact ht
    simp only [show ((decide ((-1 : Int) < 0)) || (decide ((0 : Int) ≤ 0))) = true by decide,
               ↓reduceDIte, show ¬ ((-1 : Int) ≥ 0) by omega, hpath, hl,
               show ¬ (tflag = 53) by omega, show ¬ (eff_sz = 0) by omega,
               decide_true, decide_false, Bool.not_true, Bool.not_false,
               Bool.false_and, Bool.false_eq_true]

/-- Universal prohibition of device nodes (`'3'` char dev, `'4'` block dev), FIFO (`'6'`),
    global PAX (`'g'`), GNU LongName/LongLink (`'L'`/`'K'`), and every other unknown typeflag
    (`tflag ∉ {0, 48, 49, 50, 53, 120}`) with exact error code `-6`. -/
theorem tar_forbidden_typeflag_devices_and_gnu_blocked
    (tflag mode flags : Int) (has_pax : Bool) :
    (tflag ≠ 0 → tflag ≠ 48 → tflag ≠ 49 → tflag ≠ 50 → tflag ≠ 53 → tflag ≠ 120 →
      tar_checked_validate_type_and_mode_typed tflag mode flags has_pax = -6) ∧
    tar_checked_validate_type_and_mode_typed 51 mode flags has_pax = -6 ∧
    tar_checked_validate_type_and_mode_typed 52 mode flags has_pax = -6 ∧
    tar_checked_validate_type_and_mode_typed 54 mode flags has_pax = -6 ∧
    tar_checked_validate_type_and_mode_typed 103 mode flags has_pax = -6 ∧
    tar_checked_validate_type_and_mode_typed 76 mode flags has_pax = -6 ∧
    tar_checked_validate_type_and_mode_typed 75 mode flags has_pax = -6 := by
  have hgen : ∀ tf : Int, tf ≠ 0 → tf ≠ 48 → tf ≠ 49 → tf ≠ 50 → tf ≠ 53 → tf ≠ 120 →
      tar_checked_validate_type_and_mode_typed tf mode flags has_pax = -6 := by
    intro tf h0 h48 h49 h50 h53 h120
    unfold tar_checked_validate_type_and_mode_typed
    have ha : (((decide (tf = 48)) || (decide (tf = 0))) || (decide (tf = 53))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hb : ((decide (tf = 49)) || (decide (tf = 50))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [ha, hb, h120, Bool.false_eq_true, ↓reduceDIte]
  exact ⟨hgen tflag,
    hgen 51 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
    hgen 52 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
    hgen 54 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
    hgen 103 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
    hgen 76 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
    hgen 75 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)⟩

/-- Universal PAX `'x'` (`120`) defense:
    (1) Without `FLAG-ALLOW-PAX` (`bit 1`), PAX `'x'` is universally rejected with `-6`;
    (2) Chained/duplicate PAX (`has_pax = true`) is universally rejected with `-9`;
    (3) Orphan PAX before EOF (`pax_off >= 0`) is universally rejected by `finish-eof-into` with `-9`. -/
theorem tar_pax_forbidden_without_flag (mode flags : Int) (has_pax : Bool) :
    (tar_checked_flag_set_p_typed flags 2 = false →
      tar_checked_validate_type_and_mode_typed 120 mode flags has_pax = -6) ∧
    (tar_checked_flag_set_p_typed flags 2 = true →
      tar_checked_validate_type_and_mode_typed 120 mode flags true = -9) ∧
    (∀ (buf : List Int) (start pos end_ max_entries ecount tot dcount lcount pcount fseen pax_off : Int)
       (mt : List Int),
      8 ≤ aI64VecLenTyped mt → pax_off ≥ 0 →
      tar_checked_tar_meta_rc_typed
        (tar_checked_finish_eof_into_typed buf start pos end_ flags max_entries ecount tot dcount lcount
          pcount fseen pax_off mt (-1)) = -9) := by
  have h1 : (((decide ((120 : Int) = 48)) || (decide ((120 : Int) = 0))) || (decide ((120 : Int) = 53))) = false := by decide
  have h2 : ((decide ((120 : Int) = 49)) || (decide ((120 : Int) = 50))) = false := by decide
  refine ⟨?_, ?_, ?_⟩
  · intro hno
    unfold tar_checked_validate_type_and_mode_typed
    simp only [h1, h2, hno, Bool.false_eq_true, Bool.not_false, ↓reduceDIte]
  · intro hyes
    unfold tar_checked_validate_type_and_mode_typed
    simp only [h1, h2, hyes, Bool.false_eq_true, Bool.not_true, ↓reduceDIte]
  · intro buf start pos end_ max_entries ecount tot dcount lcount pcount fseen pax_off mt hm hpax
    unfold tar_checked_finish_eof_into_typed tar_checked_fail_out_typed
    simp only [hpax, show (-1 : Int) < 0 by omega, ↓reduceDIte]
    exact ((tar_meta_fail_clears_all_slots mt (-9)).2.2 hm).1

/-- Universal CVE-2025-62518 (TARmageddon) PAX/ustar `size` parity and `8^11 - 1` cap defense:
    (1) Whenever PAX specifies `size` (`pax-lookup >= 0`) that either exceeds `max-octal-11`
    (`8589934591`) or differs from the ustar octal `size` field, `entry-eff-size` universally
    returns `-9`;
    (2) Whenever PAX `size` parses to a value `> 8589934591`, `validate-pax-value` (`kid = 3`)
    universally returns `false`. -/
theorem tar_pax_size_desync_and_oversize_rejected_neg9
    (buf : List Int) (pos pax_off pax_len vpos vlen : Int) :
    (tar_checked_pax_lookup_typed buf pax_off pax_len 3 false ≥ 0 →
      (tar_checked_pax_lookup_typed buf pax_off pax_len 3 false > tar_checked_max_octal_11_typed ∨
       tar_checked_pax_lookup_typed buf pax_off pax_len 3 false ≠
         tar_checked_parse_octal_field_typed buf (pos + 124) 12 false) →
      tar_checked_entry_eff_size_typed buf pos pax_off pax_len = -9) ∧
    (tar_checked_parse_pax_uint_typed buf vpos vlen > tar_checked_max_octal_11_typed →
      tar_checked_validate_pax_value_typed buf 3 vpos vlen = false) := by
  refine ⟨?_, ?_⟩
  · intro hge hbad
    unfold tar_checked_entry_eff_size_typed
    have hcond : ((decide (tar_checked_pax_lookup_typed buf pax_off pax_len 3 false >
        tar_checked_max_octal_11_typed)) ||
      !(decide (tar_checked_pax_lookup_typed buf pax_off pax_len 3 false =
        tar_checked_parse_octal_field_typed buf (pos + 124) 12 false))) = true := by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]
      exact hbad
    simp only [show ¬ (tar_checked_pax_lookup_typed buf pax_off pax_len 3 false < 0) by omega,
               hcond, ↓reduceDIte]
  · intro hov
    unfold tar_checked_validate_pax_value_typed
    split
    · rfl
    · simp only [show ¬ ((3 : Int) = 1) by omega, show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte]
      split
      · rfl
      · split
        · simp only [decide_eq_false_iff_not]; omega
        · rfl

/-- Universal buffer-reuse hygiene for `tar-index-entries-into` & `clear-entry-slots`:
    (1) For ANY dirty `out : List Int`, `ebase >= 0`, `0 <= from_entry <= max_entries <= 65536`,
    `clear-entry-slots` preserves length, preserves all slots `< ebase + 6 * from_entry`, and
    sets every trailing slot `j` in `[ebase + 6 * from_entry .. min(ebase + 6 * max_entries, len(out)))`
    to `-1` (covering shorter-archive reuse);
    (2) On early error with `end_ - start < 1024` (e.g. `end_ = 100`), `tar-index-entries-into`
    preserves length and clears EVERY slot `j` in `[0 .. min(6 * max_entries, len(out)))` to `-1`;
    (3) On invalid-cap error (`max_entries < 1 ∨ max_entries > 65536`, e.g. `max_entries = 65537`),
    BOTH `tar-index-entries-into` (`[0 .. min(len(out), 262144))`) and `tar-parse-into`
    (`meta[0..7]` plus `[8 .. min(len(out), 8 + 262144))`) preserve length and clear all slots to `-1`. -/
theorem tar_index_entries_reuse_no_stale_rows
    (out buf : List Int) (start end_ flags max_entries max_entry max_total ebase from_entry : Int) :
    (1 ≤ max_entries → max_entries ≤ 65536 → 0 ≤ ebase → 0 ≤ from_entry →
      let res := tar_checked_clear_entry_slots_typed out ebase from_entry max_entries
      aI64VecLenTyped res = aI64VecLenTyped out ∧
      (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped out →
        aI64VecRefTyped res j =
          if ebase + from_entry * 6 ≤ j ∧ j < ebase + max_entries * 6 then -1
          else aI64VecRefTyped out j)) ∧
    (1 ≤ max_entries → max_entries ≤ 65536 →
     0 ≤ flags → flags ≤ 15 →
     0 ≤ start → start ≤ end_ → end_ ≤ aU8VecLenTyped buf →
     0 ≤ max_entry → max_entry ≤ tar_checked_max_fixnum_typed →
     0 ≤ max_total → max_total ≤ tar_checked_max_fixnum_typed →
     end_ - start < 1024 →
      let res := tar_checked_tar_index_entries_into_typed buf start end_ flags max_entries max_entry max_total out
      aI64VecLenTyped res = aI64VecLenTyped out ∧
      (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped out → j < max_entries * 6 →
        aI64VecRefTyped res j = -1)) ∧
    ((max_entries < 1 ∨ max_entries > 65536) →
      let resIdx := tar_checked_tar_index_entries_into_typed buf start end_ flags max_entries max_entry max_total out
      let resParse := tar_checked_tar_parse_into_typed buf start end_ flags max_entries max_entry max_total out
      aI64VecLenTyped resIdx = aI64VecLenTyped out ∧
      (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped out → j < 262144 →
        aI64VecRefTyped resIdx j = -1) ∧
      (aI64VecLenTyped out ≥ 8 →
        aI64VecLenTyped resParse = aI64VecLenTyped out ∧
        aI64VecRefTyped resParse 0 = -1 ∧
        (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped out → j < 8 + 262144 →
          aI64VecRefTyped resParse j = -1))) := by
  have clear_i64_loop_spec : ∀ (k : Nat) (o : List Int) (i : Int), 0 ≤ i →
      aI64VecLenTyped (tar_checked_clear_i64_loop_typed o i (↑k) (by omega)) = aI64VecLenTyped o ∧
      (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped o →
        aI64VecRefTyped (tar_checked_clear_i64_loop_typed o i (↑k) (by omega)) j =
          if i ≤ j ∧ j < i + ↑k then -1 else aI64VecRefTyped o j) := by
    intro k
    induction k with
    | zero =>
      intro o i hi0
      have hz : tar_checked_clear_i64_loop_typed o i (↑(0 : Nat)) (by omega) = o := by
        unfold tar_checked_clear_i64_loop_typed
        simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
      rw [hz]
      exact ⟨rfl, fun j _ _ => by simp only [Int.ofNat_zero, Int.add_zero, show ¬ (i ≤ j ∧ j < i) by omega, ↓reduceIte]⟩
    | succ m ih =>
      intro o i hi0
      unfold tar_checked_clear_i64_loop_typed
      simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
                 show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
      have hrec := ih (tar_checked_put_i64_typed o i (-1)) (i + 1) (by omega)
      have hlen : aI64VecLenTyped (tar_checked_put_i64_typed o i (-1)) = aI64VecLenTyped o :=
        put_i64_len o i (-1)
      refine ⟨by rw [hrec.1, hlen], ?_⟩
      intro j hj0 hj1
      rw [hrec.2 j hj0 (by rw [hlen]; exact hj1)]
      by_cases hji : j = i
      · subst hji
        simp only [show ¬ (j + 1 ≤ j ∧ j < j + 1 + ↑m) by omega,
                   show j ≤ j ∧ j < j + ↑(m + 1) by omega, ↓reduceIte]
        exact put_i64_ref_same o j (-1) hj0 hj1
      · rw [put_i64_ref_ne o i j (-1) hj0 hji]
        by_cases hin : i + 1 ≤ j ∧ j < i + 1 + ↑m
        · simp only [hin, show i ≤ j ∧ j < i + ↑(m + 1) by omega, ↓reduceIte]
        · simp only [hin, show ¬ (i ≤ j ∧ j < i + ↑(m + 1)) by omega, ↓reduceIte]
  have hclear : ∀ (eb fe : Int), 1 ≤ max_entries → max_entries ≤ 65536 → 0 ≤ eb → 0 ≤ fe →
      aI64VecLenTyped (tar_checked_clear_entry_slots_typed out eb fe max_entries) = aI64VecLenTyped out ∧
      (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped out →
        aI64VecRefTyped (tar_checked_clear_entry_slots_typed out eb fe max_entries) j =
          if eb + fe * 6 ≤ j ∧ j < eb + max_entries * 6 then -1
          else aI64VecRefTyped out j) := by
    intro eb fe hme0 hme1 heb hfe
    unfold tar_checked_clear_entry_slots_typed
    by_cases hge : fe ≥ max_entries
    · simp only [show ¬ (eb < 0) by omega, show ¬ (max_entries < 1) by omega,
                 show ¬ (max_entries > 65536) by omega, hge,
                 decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
      exact ⟨trivial, fun j _ _ => by simp only [show ¬ (eb + fe * 6 ≤ j ∧ j < eb + max_entries * 6) by omega, ↓reduceIte]⟩
    · simp only [show ¬ (eb < 0) by omega, show ¬ (max_entries < 1) by omega,
                 show ¬ (max_entries > 65536) by omega, hge,
                 decide_false, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
      have hhelper : ∀ (rem : Int) (hpos : 0 < rem), eb + fe * 6 + rem = min (aI64VecLenTyped out) (eb + max_entries * 6) →
          aI64VecLenTyped (tar_checked_clear_i64_loop_typed out (eb + fe * 6) rem (by omega)) = aI64VecLenTyped out ∧
          (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped out →
            aI64VecRefTyped (tar_checked_clear_i64_loop_typed out (eb + fe * 6) rem (by omega)) j =
              if eb + fe * 6 ≤ j ∧ j < eb + max_entries * 6 then -1 else aI64VecRefTyped out j) := by
        intro rem hpos hmin
        obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le (show 0 ≤ rem by omega)
        subst hk
        have hspec := clear_i64_loop_spec k out (eb + fe * 6) (by omega)
        refine ⟨hspec.1, fun j hj0 hj1 => ?_⟩
        rw [hspec.2 j hj0 hj1]
        by_cases hin : eb + fe * 6 ≤ j ∧ j < eb + max_entries * 6
        · simp only [hin, show eb + fe * 6 ≤ j ∧ j < eb + fe * 6 + ↑k by omega, ↓reduceIte]
        · simp only [hin, show ¬ (eb + fe * 6 ≤ j ∧ j < eb + fe * 6 + ↑k) by omega, ↓reduceIte]
      split
      · rename_i havail
        by_cases hle : aI64VecLenTyped out - (eb + fe * 6) ≤ 0
        · simp only [hle, ↓reduceDIte]
          exact ⟨trivial, fun j _ hj1 => by simp only [show ¬ (eb + fe * 6 ≤ j ∧ j < eb + max_entries * 6) by omega, ↓reduceIte]⟩
        · simp only [hle, ↓reduceDIte]
          exact hhelper (aI64VecLenTyped out - (eb + fe * 6)) (by omega) (by omega)
      · rename_i havail
        simp only [show ¬ ((max_entries - fe) * 6 ≤ 0) by omega, ↓reduceDIte]
        exact hhelper ((max_entries - fe) * 6) (by omega) (by omega)
  have hclear_inv : ∀ (eb : Int), 0 ≤ eb → (max_entries < 1 ∨ max_entries > 65536) →
      aI64VecLenTyped (tar_checked_clear_entry_slots_typed out eb 0 max_entries) = aI64VecLenTyped out ∧
      (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped out →
        aI64VecRefTyped (tar_checked_clear_entry_slots_typed out eb 0 max_entries) j =
          if eb ≤ j ∧ j < eb + 262144 then -1 else aI64VecRefTyped out j) := by
    intro eb heb hbad
    unfold tar_checked_clear_entry_slots_typed
    have hbad_b : ((decide (max_entries < 1)) || (decide (max_entries > 65536))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
    simp only [show ¬ (eb < 0) by omega, hbad_b, ↓reduceDIte]
    have hhelper : ∀ (cap : Int) (hpos : 0 < cap), eb + cap = min (aI64VecLenTyped out) (eb + 262144) →
        aI64VecLenTyped (tar_checked_clear_i64_loop_typed out eb cap (by omega)) = aI64VecLenTyped out ∧
        (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped out →
          aI64VecRefTyped (tar_checked_clear_i64_loop_typed out eb cap (by omega)) j =
            if eb ≤ j ∧ j < eb + 262144 then -1 else aI64VecRefTyped out j) := by
      intro cap hpos hmin
      obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le (show 0 ≤ cap by omega)
      subst hk
      have hspec := clear_i64_loop_spec k out eb heb
      refine ⟨hspec.1, fun j hj0 hj1 => ?_⟩
      rw [hspec.2 j hj0 hj1]
      by_cases hin : eb ≤ j ∧ j < eb + 262144
      · simp only [hin, show eb ≤ j ∧ j < eb + ↑k by omega, ↓reduceIte]
      · simp only [hin, show ¬ (eb ≤ j ∧ j < eb + ↑k) by omega, ↓reduceIte]
    split
    · rename_i havail
      by_cases hle : aI64VecLenTyped out - eb ≤ 0
      · simp only [hle, ↓reduceDIte]
        exact ⟨trivial, fun j _ hj1 => by simp only [show ¬ (eb ≤ j ∧ j < eb + 262144) by omega, ↓reduceIte]⟩
      · simp only [hle, ↓reduceDIte]
        exact hhelper (aI64VecLenTyped out - eb) (by omega) (by omega)
    · rename_i havail
      simp only [show ¬ ((262144 : Int) ≤ 0) by omega, ↓reduceDIte]
      exact hhelper 262144 (by omega) (by omega)
  refine ⟨fun hme0 hme1 heb hfe => hclear ebase from_entry hme0 hme1 heb hfe, ?_, ?_⟩
  · intro hme0 hme1 hf0 hf1 hs0 hse he1 hmb0 hmb1 hmt0 hmt1 hshort
    have hcb : tar_checked_check_bounds_typed (aU8VecLenTyped buf) start end_ = true := by
      unfold tar_checked_check_bounds_typed
      have hnn : 0 ≤ aU8VecLenTyped buf := by unfold aU8VecLenTyped; exact Int.natCast_nonneg _
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : tar_checked_tar_flags_valid_p_typed flags = true := by
      unfold tar_checked_tar_flags_valid_p_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hres : tar_checked_tar_index_entries_into_typed buf start end_ flags max_entries max_entry max_total out =
        tar_checked_clear_entry_slots_typed out 0 0 max_entries := by
      unfold tar_checked_tar_index_entries_into_typed tar_checked_validate_core_into_typed
      dsimp only
      simp only [hcb, hfv, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
                 show ¬ (max_entries < 1) by omega, show ¬ (max_entries > 65536) by omega,
                 show ¬ (max_entry < 0) by omega, show ¬ (max_entry > tar_checked_max_fixnum_typed) by omega,
                 show ¬ (max_total < 0) by omega, show ¬ (max_total > tar_checked_max_fixnum_typed) by omega,
                 decide_false, show ¬ ((0 : Int) < 0) by omega, show ¬ ((0 : Int) > 0) by omega,
                 Bool.false_and, Bool.or_false, Bool.true_and]
      by_cases hshort_out : aI64VecLenTyped out < max_entries * 6
      · simp only [hshort_out, decide_true, Bool.false_or, Bool.true_and, ↓reduceDIte]
        unfold tar_checked_fail_out_typed
        simp only [show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
      · simp only [hshort_out, decide_false, Bool.false_or, Bool.and_false, Bool.false_eq_true, ↓reduceDIte, hshort]
        unfold tar_checked_fail_out_typed
        simp only [show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
    dsimp only
    rw [hres]
    have h0 := hclear 0 0 hme0 hme1 (by omega) (by omega)
    refine ⟨h0.1, fun j hj0 hj1 hj2 => ?_⟩
    rw [h0.2 j hj0 hj1]
    simp only [show (0 : Int) + 0 * 6 ≤ j by omega, show j < 0 + max_entries * 6 by omega, and_self, ↓reduceIte]
  · intro hbad
    have harg_if :
        (if _h : (!tar_checked_check_bounds_typed (aU8VecLenTyped buf) start end_) = true then true
          else if _h : (!tar_checked_tar_flags_valid_p_typed flags) = true then true
          else if _h : max_entries < 1 then true
          else if _h : max_entries > 65536 then true
          else if _h : max_entry < 0 then true
          else if _h : max_entry > tar_checked_max_fixnum_typed then true
          else if _h : max_total < 0 then true
          else decide (max_total > tar_checked_max_fixnum_typed)) = true := by
      by_cases h1 : (!tar_checked_check_bounds_typed (aU8VecLenTyped buf) start end_) = true
      · simp only [h1, ↓reduceDIte]
      · simp only [h1, ↓reduceDIte]
        by_cases h2 : (!tar_checked_tar_flags_valid_p_typed flags) = true
        · simp only [h2, Bool.false_eq_true, ↓reduceDIte]
        · simp only [h2, Bool.false_eq_true, ↓reduceDIte]
          rcases hbad with hlt | hgt
          · simp only [hlt, Bool.false_eq_true, ↓reduceDIte]
          · simp only [show ¬ (max_entries < 1) by omega, hgt, Bool.false_eq_true, ↓reduceDIte]
    have hidx_eq : tar_checked_tar_index_entries_into_typed buf start end_ flags max_entries max_entry max_total out =
        tar_checked_clear_entry_slots_typed out 0 0 max_entries := by
      unfold tar_checked_tar_index_entries_into_typed tar_checked_validate_core_into_typed
      dsimp only
      rw [harg_if]
      simp only [↓reduceDIte]
      unfold tar_checked_fail_out_typed
      simp only [show ¬ ((0 : Int) < 0) by omega, ↓reduceDIte]
    have hparse_eq : tar_checked_tar_parse_into_typed buf start end_ flags max_entries max_entry max_total out =
        tar_checked_meta_fail_typed (tar_checked_clear_entry_slots_typed out 8 0 max_entries) (-1) := by
      unfold tar_checked_tar_parse_into_typed tar_checked_validate_core_into_typed
      dsimp only
      rw [harg_if]
      simp only [↓reduceDIte]
      unfold tar_checked_fail_out_typed
      simp only [show ¬ ((8 : Int) < 0) by omega, show ¬ ((8 : Int) = 0) by omega, ↓reduceDIte]
    dsimp only
    rw [hidx_eq, hparse_eq]
    have h0 := hclear_inv 0 (by omega) hbad
    have h8 := hclear_inv 8 (by omega) hbad
    refine ⟨h0.1, fun j hj0 hj1 hj2 => ?_, fun hlen8 => ?_⟩
    · rw [h0.2 j hj0 hj1]
      simp only [show (0 : Int) ≤ j by omega, show j < 0 + 262144 by omega, and_self, ↓reduceIte]
    · have h8len : aI64VecLenTyped (tar_checked_clear_entry_slots_typed out 8 0 max_entries) ≥ 8 := by
        rw [h8.1]; exact hlen8
      have hmf := (tar_meta_fail_clears_all_slots (tar_checked_clear_entry_slots_typed out 8 0 max_entries) (-1)).2.2 h8len
      have hmf_len : aI64VecLenTyped (tar_checked_meta_fail_typed (tar_checked_clear_entry_slots_typed out 8 0 max_entries) (-1)) =
          aI64VecLenTyped out := by
        rw [(tar_meta_fail_clears_all_slots _ _).1, h8.1]
      refine ⟨hmf_len, hmf.2.1, fun j hj0 hj1 hj2 => ?_⟩
      by_cases hj8 : j < 8
      · by_cases h0j : j = 0
        · subst h0j; exact hmf.2.1
        · exact hmf.2.2 j (by omega) hj8
      · have hpres : ∀ (o : List Int) (k : Int), aI64VecLenTyped o ≥ 8 → 8 ≤ k →
            aI64VecRefTyped (tar_checked_meta_fail_typed o (-1)) k = aI64VecRefTyped o k := by
          intro o k ho hk
          unfold tar_checked_meta_fail_typed tar_checked_meta_write_typed
          simp only [show ¬ (aI64VecLenTyped o < 8) by omega, ↓reduceDIte]
          rw [put_i64_ref_ne _ 7 k (-1) (by omega) (by omega),
              put_i64_ref_ne _ 6 k (-1) (by omega) (by omega),
              put_i64_ref_ne _ 5 k (-1) (by omega) (by omega),
              put_i64_ref_ne _ 4 k (-1) (by omega) (by omega),
              put_i64_ref_ne _ 3 k (-1) (by omega) (by omega),
              put_i64_ref_ne _ 2 k (-1) (by omega) (by omega),
              put_i64_ref_ne _ 1 k (-1) (by omega) (by omega),
              put_i64_ref_ne _ 0 k (-1) (by omega) (by omega)]
        rw [hpres _ j h8len (by omega), h8.2 j hj0 hj1]
        simp only [show (8 : Int) ≤ j by omega, show j < 8 + 262144 by omega, and_self, ↓reduceIte]

/-- Universal header checksum mismatch rejection (`-4`): whenever magic is valid and the stored
    octal checksum parses to `chk >= 0` that differs from `tar-hdr-checksum`, `validate-hdr-core`,
    `hdr-precheck`, and `validate-step-at` all return `-4`. -/
theorem tar_checksum_mismatch_rejected_neg4
    (buf : List Int) (hdr end_ flags max_entries max_entry rem_tot ecount pax_off pax_len : Int)
    (has_pax : Bool)
    (hmagic : tar_checked_check_ustar_magic_typed buf hdr flags ≥ 0)
    (hchk_ok : tar_checked_parse_octal_field_typed buf (hdr + 148) 8 false ≥ 0)
    (hmismatch : tar_checked_parse_octal_field_typed buf (hdr + 148) 8 false ≠
      tar_checked_tar_hdr_checksum_typed buf hdr) :
    tar_checked_validate_hdr_core_typed buf hdr flags = -4 ∧
    tar_checked_hdr_precheck_typed buf hdr flags has_pax = -4 ∧
    tar_checked_validate_step_at_typed buf hdr end_ flags max_entries max_entry rem_tot
      ecount pax_off pax_len = -4 := by
  have hcore : tar_checked_validate_hdr_core_typed buf hdr flags = -4 := by
    unfold tar_checked_validate_hdr_core_typed
    simp only [show ¬ (tar_checked_check_ustar_magic_typed buf hdr flags < 0) by omega,
               show ¬ (tar_checked_parse_octal_field_typed buf (hdr + 148) 8 false < 0) by omega,
               show ¬ (tar_checked_parse_octal_field_typed buf (hdr + 148) 8 false =
                       tar_checked_tar_hdr_checksum_typed buf hdr) from hmismatch,
               decide_false, Bool.not_false, ↓reduceDIte]
  have hpre : ∀ hp : Bool, tar_checked_hdr_precheck_typed buf hdr flags hp = -4 := by
    intro hp
    unfold tar_checked_hdr_precheck_typed
    rw [hcore]
    simp only [show (-4 : Int) < 0 by omega, ↓reduceDIte]
  refine ⟨hcore, hpre has_pax, ?_⟩
  unfold tar_checked_validate_step_at_typed
  rw [hpre]
  simp only [show (-4 : Int) < 0 by omega, ↓reduceDIte]

/-- Universal encoder error-preservation (`-14`): on ANY error, both `tar-encode-hdr-into` and
    `tar-encode-eof-into` leave `dst` completely untouched; `tar-encode-eof-check` returns `1024`
    iff `0 <= dst_off` and `dst_off + 1024 <= len(dst)`, and `-14` otherwise. -/
theorem tar_encoders_error_leave_dst_untouched
    (name prefix_ linkname dst : List Int)
    (np nl pp pl lp ll mode uid gid sz mtime tflag dst_off : Int) :
    (tar_checked_tar_encode_hdr_check_typed name np nl prefix_ pp pl linkname lp ll
        mode uid gid sz mtime tflag (aU8VecLenTyped dst) dst_off < 0 →
      tar_checked_tar_encode_hdr_into_typed name np nl prefix_ pp pl linkname lp ll
        mode uid gid sz mtime tflag dst dst_off = dst) ∧
    (tar_checked_tar_encode_eof_check_typed (aU8VecLenTyped dst) dst_off < 0 →
      tar_checked_tar_encode_eof_check_typed (aU8VecLenTyped dst) dst_off = -14 ∧
      tar_checked_tar_encode_eof_into_typed dst dst_off = dst) ∧
    (dst_off < 0 ∨ dst_off + 1024 > aU8VecLenTyped dst →
      tar_checked_tar_encode_eof_check_typed (aU8VecLenTyped dst) dst_off = -14 ∧
      tar_checked_tar_encode_eof_into_typed dst dst_off = dst) := by
  have hdst_nn : 0 ≤ aU8VecLenTyped dst := by
    unfold aU8VecLenTyped; exact Int.natCast_nonneg _
  refine ⟨?_, ?_, ?_⟩
  · intro herr
    unfold tar_checked_tar_encode_hdr_into_typed
    simp only [herr, ↓reduceDIte]
  · intro herr
    have heq : tar_checked_tar_encode_eof_check_typed (aU8VecLenTyped dst) dst_off = -14 := by
      unfold tar_checked_tar_encode_eof_check_typed at herr ⊢
      by_cases h : tar_checked_check_span_typed (aU8VecLenTyped dst) dst_off 1024 = true <;>
        simp only [h, Bool.false_eq_true, ↓reduceDIte] at herr ⊢ <;> omega
    refine ⟨heq, ?_⟩
    unfold tar_checked_tar_encode_eof_into_typed
    simp only [heq, show (-14 : Int) < 0 by omega, ↓reduceDIte]
  · intro hbad
    have hsp : tar_checked_check_span_typed (aU8VecLenTyped dst) dst_off 1024 = false := by
      unfold tar_checked_check_span_typed
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
      rcases hbad with h | h <;> omega
    have heq : tar_checked_tar_encode_eof_check_typed (aU8VecLenTyped dst) dst_off = -14 := by
      unfold tar_checked_tar_encode_eof_check_typed
      simp only [hsp, Bool.false_eq_true, ↓reduceDIte]
    refine ⟨heq, ?_⟩
    unfold tar_checked_tar_encode_eof_into_typed
    simp only [heq, show (-14 : Int) < 0 by omega, ↓reduceDIte]

/-! ## Section 3: Public Concrete End-to-End Extracted Witnesses (All Error Codes -1..-14 & Round-Trip) -/

private def strBytes (s : String) : List Int :=
  s.toList.map (fun c => (c.toNat : Int))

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
    tar_checked_get_u8_typed (sparseBuf n f) j = f j.toNat := by
  unfold tar_checked_get_u8_typed sparseBuf aU8VecLenTyped aU8VecRefTyped aU8Wrap
  have hspec := Classical.choose_spec (sparseBuf_exists n f)
  rw [hspec.1]
  have hlt : j.toNat < n := by omega
  simp only [show ((decide (j ≥ 0)) && (decide (j < Int.ofNat n))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq, Int.ofNat_eq_natCast]; omega,
             ↓reduceDIte, show ¬ (j < 0) by omega, ↓reduceIte,
             hspec.2 j.toNat hlt, Option.getD_some]
  omega

private theorem all_bytes_mode_loop_zeros (k : Nat) :
    ∀ (buf : List Int) (i : Int),
    (∀ j : Int, 0 ≤ j → j < ↑k → tar_checked_get_u8_typed buf (i + j) = 0) →
    tar_checked_all_bytes_mode_loop_typed buf i 0 (↑k) (by omega) = true := by
  induction k with
  | zero =>
    intro buf i _; unfold tar_checked_all_bytes_mode_loop_typed
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
  | succ m ih =>
    intro buf i hz
    unfold tar_checked_all_bytes_mode_loop_typed
    have h0 : tar_checked_get_u8_typed buf i = 0 := by
      rw [show i = i + 0 by omega]; exact hz 0 (by omega) (by omega)
    rw [h0]
    have hok : tar_checked_byte_mode_ok_p_typed 0 0 = true := by decide
    rw [hok]
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    exact ih buf (i + 1) (fun j hj0 hj1 => by
      rw [show i + 1 + j = i + (j + 1) by omega]; exact hz (j + 1) (by omega) (by omega))

private theorem sum_u8_4_loop_zeros (k : Nat) :
    ∀ (buf : List Int) (i acc : Int),
    (∀ j : Int, 0 ≤ j → j < 4 * ↑k → tar_checked_get_u8_typed buf (i + j) = 0) →
    tar_checked_sum_u8_4_loop_typed buf i acc (↑k) (by omega) = acc := by
  induction k with
  | zero =>
    intro buf i acc _; unfold tar_checked_sum_u8_4_loop_typed
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
  | succ m ih =>
    intro buf i acc hz
    unfold tar_checked_sum_u8_4_loop_typed
    have h0 : tar_checked_get_u8_typed buf i = 0 := by
      rw [show i = i + 0 by omega]; exact hz 0 (by omega) (by omega)
    have h1 : tar_checked_get_u8_typed buf (i + 1) = 0 := hz 1 (by omega) (by omega)
    have h2 : tar_checked_get_u8_typed buf (i + 2) = 0 := hz 2 (by omega) (by omega)
    have h3 : tar_checked_get_u8_typed buf (i + 3) = 0 := hz 3 (by omega) (by omega)
    rw [h0, h1, h2, h3]
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega, Int.add_zero]
    exact ih buf (i + 4) acc (fun j hj0 hj1 => by
      rw [show i + 4 + j = i + (j + 4) by omega]; exact hz (j + 4) (by omega) (by omega))

private theorem ustar_str_check_loop_zeros (k : Nat) :
    ∀ (buf : List Int) (i start flen : Int) (seen : Bool),
    (∀ j : Int, 0 ≤ j → j < ↑k → tar_checked_get_u8_typed buf (i + j) = 0) →
    tar_checked_ustar_str_check_loop_typed buf i start seen flen (↑k) (by omega) =
      if seen then flen else i - start := by
  induction k with
  | zero =>
    intro buf i start flen seen _; unfold tar_checked_ustar_str_check_loop_typed
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    cases seen <;> rfl
  | succ m ih =>
    intro buf i start flen seen hz
    unfold tar_checked_ustar_str_check_loop_typed
    have h0 : tar_checked_get_u8_typed buf i = 0 := by
      rw [show i = i + 0 by omega]; exact hz 0 (by omega) (by omega)
    rw [h0]
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    cases seen
    · simp only [Bool.false_eq_true, ↓reduceDIte]
      rw [ih buf (i + 1) start (i - start) true (fun j hj0 hj1 => by
        rw [show i + 1 + j = i + (j + 1) by omega]; exact hz (j + 1) (by omega) (by omega))]
      rfl
    · simp only [↓reduceDIte, decide_true, Bool.not_true, Bool.false_eq_true]
      rw [ih buf (i + 1) start flen true (fun j hj0 hj1 => by
        rw [show i + 1 + j = i + (j + 1) by omega]; exact hz (j + 1) (by omega) (by omega))]
      rfl

private theorem zero_fill_4_loop_replicate (k : Nat) :
    ∀ (n : Nat) (wp : Int),
    0 ≤ wp → wp + 4 * ↑k ≤ ↑n →
    tar_checked_zero_fill_4_loop_typed (List.replicate n 0) wp (↑k) (by omega) = List.replicate n 0 := by
  have hput0 : ∀ (n : Nat) (p : Int), 0 ≤ p → p < ↑n →
      tar_checked_put_u8_typed (List.replicate n 0) p 0 = List.replicate n 0 := by
    intro n p hp0 hp1
    unfold tar_checked_put_u8_typed aU8VecLenTyped aU8VecSetTyped aU8Wrap
    rw [List.length_replicate]
    have hlt : p.toNat < n := by omega
    simp only [show ((((decide (p ≥ 0)) && (decide (p < Int.ofNat n))) &&
                 (decide ((0 : Int) ≥ 0))) && (decide ((0 : Int) ≤ 255))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq, Int.ofNat_eq_natCast]; omega,
               ↓reduceDIte, show ¬ (p < 0) by omega, ↓reduceIte]
    apply List.ext_getElem?
    intro idx
    by_cases hidx : idx = p.toNat
    · subst hidx
      rw [List.getElem?_set_self (by rw [List.length_replicate]; exact hlt), List.getElem?_replicate]
      simp only [hlt, ↓reduceIte]; rfl
    · rw [List.getElem?_set_ne (Ne.symm hidx)]
  induction k with
  | zero =>
    intro n wp _ _; unfold tar_checked_zero_fill_4_loop_typed
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
  | succ m ih =>
    intro n wp h0 h1
    unfold tar_checked_zero_fill_4_loop_typed
    simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
    rw [hput0 n wp (by omega) (by omega), hput0 n (wp + 1) (by omega) (by omega),
        hput0 n (wp + 2) (by omega) (by omega), hput0 n (wp + 3) (by omega) (by omega)]
    exact ih n (wp + 4) (by omega) (by omega)

-- Step helpers for concrete loop witnesses (direct 1-step unfoldings of extracted loops)
private theorem link_safe_loop_zero (buf : List Int) (i st : Int) :
    tar_checked_link_safe_loop_typed buf i st 0 (by omega) = decide (st = 3) := by
  unfold tar_checked_link_safe_loop_typed; simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]

private theorem link_safe_loop_step (buf : List Int) (i st rem : Int)
    (hrem : 0 < rem) (nst : Int)
    (hnst : tar_checked_link_next_st_typed (tar_checked_get_u8_typed buf i) st = nst) :
    tar_checked_link_safe_loop_typed buf i st rem (by omega) =
      if nst < 0 then false
      else tar_checked_link_safe_loop_typed buf (i + 1) nst (rem - 1) (by omega) := by
  conv => lhs; unfold tar_checked_link_safe_loop_typed
  simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte, hnst]
  by_cases h : nst < 0 <;> simp only [h, ↓reduceDIte, ↓reduceIte]

private theorem find_byte_loop_hit (buf : List Int) (i target rem : Int)
    (hrem : 0 < rem) (hhit : tar_checked_get_u8_typed buf i = target) :
    tar_checked_find_byte_loop_typed buf i target rem (by omega) = i := by
  conv => lhs; unfold tar_checked_find_byte_loop_typed
  simp only [show ¬ (rem ≤ 0) by omega, hhit, ↓reduceDIte]

private theorem find_byte_loop_miss (buf : List Int) (i target rem : Int)
    (hrem : 0 < rem) (hmiss : tar_checked_get_u8_typed buf i ≠ target) :
    tar_checked_find_byte_loop_typed buf i target rem (by omega) =
      tar_checked_find_byte_loop_typed buf (i + 1) target (rem - 1) (by omega) := by
  conv => lhs; unfold tar_checked_find_byte_loop_typed
  simp only [show ¬ (rem ≤ 0) by omega, hmiss, ↓reduceDIte]

private theorem all_bytes_mode_loop_step (buf : List Int) (i mode rem : Int)
    (hrem : 0 < rem) (hok : tar_checked_byte_mode_ok_p_typed (tar_checked_get_u8_typed buf i) mode = true) :
    tar_checked_all_bytes_mode_loop_typed buf i mode rem (by omega) =
      tar_checked_all_bytes_mode_loop_typed buf (i + 1) mode (rem - 1) (by omega) := by
  conv => lhs; unfold tar_checked_all_bytes_mode_loop_typed
  simp only [show ¬ (rem ≤ 0) by omega, hok, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]

private theorem all_bytes_mode_loop_zero (buf : List Int) (i mode : Int) :
    tar_checked_all_bytes_mode_loop_typed buf i mode 0 (by omega) = true := by
  conv => lhs; unfold tar_checked_all_bytes_mode_loop_typed
  simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]

private theorem parse_dec_strict_loop_step (buf : List Int) (i acc rem b : Int)
    (hrem : 0 < rem) (hb : tar_checked_get_u8_typed buf i = b) (hb0 : 48 ≤ b) (hb1 : b ≤ 57)
    (hov : acc ≤ Int.fdiv (tar_checked_max_fixnum_typed - (b - 48)) 10) :
    tar_checked_parse_dec_strict_loop_typed buf i acc rem (by omega) =
      tar_checked_parse_dec_strict_loop_typed buf (i + 1) (acc * 10 + (b - 48)) (rem - 1) (by omega) := by
  conv => lhs; unfold tar_checked_parse_dec_strict_loop_typed
  simp only [show ¬ (rem ≤ 0) by omega, hb,
             show ((decide (b < 48)) || (decide (b > 57))) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             Bool.false_eq_true, show ¬ (acc > Int.fdiv (tar_checked_max_fixnum_typed - (b - 48)) 10) by omega,
             ↓reduceDIte]

private theorem parse_dec_strict_loop_zero (buf : List Int) (i acc : Int) :
    tar_checked_parse_dec_strict_loop_typed buf i acc 0 (by omega) = acc := by
  conv => lhs; unfold tar_checked_parse_dec_strict_loop_typed
  simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]

private theorem parse_octal_loop_digit (buf : List Int) (i acc rem b : Int)
    (hrem : 0 < rem) (hb : tar_checked_get_u8_typed buf i = b) (hb0 : 48 ≤ b) (hb1 : b ≤ 55)
    (hacc : acc ≤ Int.fdiv (tar_checked_max_fixnum_typed - (b - 48)) 8) :
    tar_checked_parse_octal_loop_typed buf i acc rem (by omega) =
      tar_checked_parse_octal_loop_typed buf (i + 1)
        (if acc < 0 then b - 48 else acc * 8 + (b - 48)) (rem - 1) (by omega) := by
  conv => lhs; unfold tar_checked_parse_octal_loop_typed
  simp only [show ¬ (rem ≤ 0) by omega, hb,
             show ((decide (b ≥ 48)) && (decide (b ≤ 55))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
             ↓reduceDIte]
  by_cases h : acc < 0
  · simp only [h, ↓reduceDIte, ↓reduceIte]
  · simp only [h, show ¬ (acc > Int.fdiv (tar_checked_max_fixnum_typed - (b - 48)) 8) by omega,
               ↓reduceDIte, ↓reduceIte]

private theorem parse_octal_loop_term (buf : List Int) (i acc rem b : Int)
    (hrem : 0 < rem) (hb : tar_checked_get_u8_typed buf i = b)
    (hacc : 0 ≤ acc) (ht : b = 0 ∨ b = 32) :
    tar_checked_parse_octal_loop_typed buf i acc rem (by omega) =
      if tar_checked_all_bytes_mode_loop_typed buf (i + 1) 3 (rem - 1) (by omega) = true then acc else -5 := by
  conv => lhs; unfold tar_checked_parse_octal_loop_typed
  simp only [show ¬ (rem ≤ 0) by omega, hb,
             show ((decide (b ≥ 48)) && (decide (b ≤ 55))) = false by
               simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
             show ((decide (acc < 0)) && (decide (b = 32))) = false by
               simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
             show ((decide (acc ≥ 0)) && ((decide (b = 0)) || (decide (b = 32)))) = true by
               simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]; omega,
             Bool.false_eq_true, ↓reduceDIte]
  split <;> simp_all

private theorem sum_u8_4_loop_split (buf : List Int) (a b : Nat) (i acc : Int) :
    tar_checked_sum_u8_4_loop_typed buf i acc (↑(a + b)) (by omega) =
      tar_checked_sum_u8_4_loop_typed buf (i + 4 * ↑a)
        (tar_checked_sum_u8_4_loop_typed buf i acc (↑a) (by omega)) (↑b) (by omega) := by
  induction a generalizing i acc with
  | zero =>
    simp only [Nat.zero_add, Int.ofNat_zero, Int.mul_zero, Int.add_zero]
    conv => rhs; arg 3; unfold tar_checked_sum_u8_4_loop_typed
    simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
  | succ m ih =>
    conv => lhs; unfold tar_checked_sum_u8_4_loop_typed
    conv => rhs; arg 3; unfold tar_checked_sum_u8_4_loop_typed
    simp only [show ¬ ((↑(m + 1 + b) : Int) ≤ 0) by omega,
               show ¬ ((↑(m + 1) : Int) ≤ 0) by omega,
               show (↑(m + 1 + b) : Int) - 1 = (↑(m + b) : Int) by omega,
               show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega, ↓reduceDIte]
    rw [ih (i + 4) _]
    congr 1; omega

private theorem parse_octal_field_bad_first (buf : List Int) (off b : Int)
    (hb : tar_checked_get_u8_typed buf off = b) (hbad : (b < 48 ∨ b > 55) ∧ b ≠ 32) :
    tar_checked_parse_octal_field_typed buf off 8 false = -5 := by
  unfold tar_checked_parse_octal_field_typed
  simp only [show ¬ ((8 : Int) ≤ 0) by omega, Bool.false_eq_true, ↓reduceDIte]
  unfold tar_checked_parse_octal_loop_typed
  simp only [show ¬ ((8 : Int) ≤ 0) by omega, hb,
             show ((decide (b ≥ 48)) && (decide (b ≤ 55))) = false by
               simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
             show ((decide ((-1 : Int) < 0)) && (decide (b = 32))) = false by
               simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
             show ((decide ((-1 : Int) ≥ 0)) && ((decide (b = 0)) || (decide (b = 32)))) = false by
               simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
             Bool.false_eq_true, ↓reduceDIte]

private theorem parse_octal_field_step_helper (buf : List Int) (off : Int) :
    (tar_checked_get_u8_typed buf off = 128 →
      tar_checked_parse_octal_field_typed buf off 8 false = -5) ∧
    (tar_checked_get_u8_typed buf off = 56 →
      tar_checked_parse_octal_field_typed buf off 8 false = -5) ∧
    (tar_checked_get_u8_typed buf off = 45 →
      tar_checked_parse_octal_field_typed buf off 8 false = -5) :=
  ⟨fun hb => parse_octal_field_bad_first buf off 128 hb (by omega),
   fun hb => parse_octal_field_bad_first buf off 56 hb (by omega),
   fun hb => parse_octal_field_bad_first buf off 45 hb (by omega)⟩

private theorem list_range_succ_cons (n : Nat) :
    List.range (n + 1) = 0 :: (List.range n).map (· + 1) := by
  induction n with
  | zero => rfl
  | succ m ih =>
    conv => lhs; rw [List.range_succ, ih]
    conv => rhs; rw [List.range_succ, List.map_append]
    rfl

-- Concrete 512-byte ustar header for file "a" (mode=0644, size=1, mtime=0, tflag='0', chksum=007337)
private def fileHdrByte (k : Nat) : Int :=
  if k = 0 then 97
  else if 100 ≤ k && k ≤ 103 then 48
  else if k = 104 then 54
  else if k = 105 || k = 106 then 52
  else if (108 ≤ k && k ≤ 114) || (116 ≤ k && k ≤ 122) || (124 ≤ k && k ≤ 133) then 48
  else if k = 134 then 49
  else if (136 ≤ k && k ≤ 146) || k = 148 || k = 149 then 48
  else if k = 150 || k = 153 then 55
  else if k = 151 || k = 152 then 51
  else if k = 155 then 32
  else if k = 156 then 48
  else if k = 257 then 117
  else if k = 258 then 115
  else if k = 259 then 116
  else if k = 260 then 97
  else if k = 261 then 114
  else if k = 263 || k = 264 then 48
  else if (329 ≤ k && k ≤ 335) || (337 ≤ k && k ≤ 343) then 48
  else 0

-- Concrete 512-byte ustar header for dir "d/" (mode=0755, size=0, mtime=0, tflag='5', chksum=007430)
private def dirHdrByte (k : Nat) : Int :=
  if k = 0 then 100
  else if k = 1 then 47
  else if 100 ≤ k && k ≤ 103 then 48
  else if k = 104 then 55
  else if k = 105 || k = 106 then 53
  else if (108 ≤ k && k ≤ 114) || (116 ≤ k && k ≤ 122) || (124 ≤ k && k ≤ 134) then 48
  else if (136 ≤ k && k ≤ 146) || k = 148 || k = 149 then 48
  else if k = 150 then 55
  else if k = 151 then 52
  else if k = 152 then 51
  else if k = 153 then 48
  else if k = 155 then 32
  else if k = 156 then 53
  else if k = 257 then 117
  else if k = 258 then 115
  else if k = 259 then 116
  else if k = 260 then 97
  else if k = 261 then 114
  else if k = 263 || k = 264 then 48
  else if (329 ≤ k && k ≤ 335) || (337 ≤ k && k ≤ 343) then 48
  else 0

/-- Public concrete witness: valid empty 1024-byte archive (`tar-validate = 1024`, `tar-valid? = true`)
    and valid file+dir entry headers (`check-ustar-magic = 1`, `validate-type-and-mode = 0`,
    `validate-ustar-path = 0`, `write-entry-row` stride-6 layout). -/
theorem witness_valid_empty_and_multi_entry_index :
    tar_checked_tar_validate_typed (sparseBuf 1024 (fun _ => 0)) 0 1024 0 8 4096 4096 = 1024 ∧
    tar_checked_tar_valid_p_typed (sparseBuf 1024 (fun _ => 0)) 0 1024 0 8 4096 4096 = true ∧
    tar_checked_check_ustar_magic_typed (sparseBuf 512 fileHdrByte) 0 0 = 1 ∧
    tar_checked_check_ustar_magic_typed (sparseBuf 512 dirHdrByte) 0 0 = 1 ∧
    tar_checked_validate_type_and_mode_typed 48 420 0 false = 0 ∧
    tar_checked_validate_type_and_mode_typed 53 493 0 false = 0 ∧
    tar_checked_write_entry_row_typed (tar_checked_tar_entries_new_typed 2) 0 0 512 1 48 420 0 =
      [0, 512, 1, 48, 420, 0, -1, -1, -1, -1, -1, -1] := by
  have hz : ∀ j : Int, tar_checked_get_u8_typed (sparseBuf 1024 (fun _ => 0)) j = 0 := by
    intro j
    by_cases h : 0 ≤ j ∧ j < 1024
    · exact sparseBuf_get 1024 (fun _ => 0) j h.1 h.2 (by omega) (by omega)
    · unfold tar_checked_get_u8_typed
      rw [sparseBuf_len]
      simp only [show ((decide (j ≥ 0)) && (decide (j < ↑(1024 : Nat)))) = false by
                   simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                 Bool.false_eq_true, ↓reduceDIte]
  have hbz0 : tar_checked_block_all_zero_p_typed (sparseBuf 1024 (fun _ => 0)) 0 = true := by
    unfold tar_checked_block_all_zero_p_typed; rw [hz 0]
    simp only [decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    exact all_bytes_mode_loop_zeros 511 _ 1 (fun j _ _ => hz _)
  have hbz512 : tar_checked_block_all_zero_p_typed (sparseBuf 1024 (fun _ => 0)) 512 = true := by
    unfold tar_checked_block_all_zero_p_typed; rw [hz 512]
    simp only [decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    exact all_bytes_mode_loop_zeros 511 _ 513 (fun j _ _ => hz _)
  have hv : tar_checked_tar_validate_typed (sparseBuf 1024 (fun _ => 0)) 0 1024 0 8 4096 4096 = 1024 := by
    unfold tar_checked_tar_validate_typed tar_checked_tar_validate_into_typed tar_checked_validate_core_into_typed
    dsimp only
    rw [sparseBuf_len]
    simp only [show tar_checked_check_bounds_typed (↑(1024 : Nat)) 0 1024 = true by decide,
               show tar_checked_tar_flags_valid_p_typed 0 = true by decide,
               show aI64VecLenTyped tar_checked_tar_meta_new_typed = 8 by decide,
               show tar_checked_flag_set_p_typed 0 8 = false by decide,
               show ¬ ((8 : Int) < 1) by omega, show ¬ ((8 : Int) > 65536) by omega,
               show ¬ ((4096 : Int) < 0) by omega,
               show ¬ ((4096 : Int) > tar_checked_max_fixnum_typed) by decide,
               show ¬ ((1024 : Int) - 0 < 1024) by omega,
               show Int.fmod ((1024 : Int) - 0) 512 = 0 by decide,
               show ¬ ((-1 : Int) = 0) by omega, show ¬ ((-1 : Int) > 0) by omega,
               show ¬ ((8 : Int) < 8) by omega,
               Bool.not_true, Bool.false_eq_true, Bool.and_false, Bool.false_and, Bool.or_false,
               decide_true, decide_false, ↓reduceDIte]
    unfold tar_checked_scan_entries_loop_typed; dsimp only
    simp only [show ¬ (Int.fdiv ((1024 : Int) - 0) 512 + 1 ≤ 0) by decide,
               show ¬ ((1024 : Int) - 0 < 512) by omega, hbz0, ↓reduceDIte]
    unfold tar_checked_finish_eof_into_typed tar_checked_clear_entry_slots_typed; dsimp only
    simp only [show ¬ ((-1 : Int) ≥ 0) by omega, show ¬ ((1024 : Int) - 0 < 1024) by omega,
               show (0 : Int) + 512 = 512 by rfl, hbz512, Bool.not_true, Bool.false_eq_true,
               show ¬ ((0 : Int) + 1024 < 1024) by omega, show (-1 : Int) < 0 by omega,
               show ¬ ((-1 : Int) = 0) by omega, decide_true, Bool.true_or, ↓reduceDIte]
    decide
  have hm1 : tar_checked_check_ustar_magic_typed (sparseBuf 512 fileHdrByte) 0 0 = 1 := by
    unfold tar_checked_check_ustar_magic_typed; dsimp only
    simp only [Int.zero_add, show (257 : Int) + 1 = 258 by rfl, show (257 : Int) + 2 = 259 by rfl,
               show (257 : Int) + 3 = 260 by rfl, show (257 : Int) + 4 = 261 by rfl,
               show (257 : Int) + 5 = 262 by rfl, show (257 : Int) + 6 = 263 by rfl,
               show (257 : Int) + 7 = 264 by rfl]
    rw [sparseBuf_get 512 fileHdrByte 257 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 fileHdrByte 258 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 fileHdrByte 259 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 fileHdrByte 260 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 fileHdrByte 261 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 fileHdrByte 262 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 fileHdrByte 263 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 fileHdrByte 264 (by omega) (by omega) (by decide) (by decide)]
    decide
  have hm2 : tar_checked_check_ustar_magic_typed (sparseBuf 512 dirHdrByte) 0 0 = 1 := by
    unfold tar_checked_check_ustar_magic_typed; dsimp only
    simp only [Int.zero_add, show (257 : Int) + 1 = 258 by rfl, show (257 : Int) + 2 = 259 by rfl,
               show (257 : Int) + 3 = 260 by rfl, show (257 : Int) + 4 = 261 by rfl,
               show (257 : Int) + 5 = 262 by rfl, show (257 : Int) + 6 = 263 by rfl,
               show (257 : Int) + 7 = 264 by rfl]
    rw [sparseBuf_get 512 dirHdrByte 257 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 dirHdrByte 258 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 dirHdrByte 259 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 dirHdrByte 260 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 dirHdrByte 261 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 dirHdrByte 262 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 dirHdrByte 263 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 dirHdrByte 264 (by omega) (by omega) (by decide) (by decide)]
    decide
  refine ⟨hv, by unfold tar_checked_tar_valid_p_typed; rw [hv]; decide, hm1, hm2,
          by decide, by decide, by decide⟩

/-- Concrete witness: downward-only relative symlink `"sub/b"` accepted with `FLAG-ALLOW-LINKS`
    (`flags = 1`), while `"../b"` and `".."` are rejected even at `parent_depth >= 1`
    (blocking symlink chain root escapes and PAX/ustar depth differentials). -/
theorem witness_safe_relative_symlink_with_flag :
    tar_checked_validate_type_and_mode_typed 50 511 1 false = 0 ∧
    tar_checked_validate_type_and_mode_typed 49 420 1 false = 0 ∧
    tar_checked_tar_link_safe_p_typed (strBytes "sub/b") 0 5 1 true = true ∧
    tar_checked_tar_link_safe_p_typed (strBytes "../b") 0 4 1 true = false ∧
    tar_checked_tar_link_safe_p_typed (strBytes "..") 0 2 2 true = false := by
  refine ⟨by decide, by decide, ?_, ?_, ?_⟩
  · unfold tar_checked_tar_link_safe_p_typed
    simp only [show (5 : Int) > 0 by omega, show (1 : Int) ≥ 0 by omega,
               show (1 : Int) ≤ 1048576 by omega,
               show tar_checked_check_span_typed (aU8VecLenTyped (strBytes "sub/b")) 0 5 = true by decide,
               ↓reduceDIte]
    rw [link_safe_loop_step _ 0 0 5 (by omega) 3 (by decide)]; simp only [Int.reduceAdd, Int.reduceSub, show ¬ ((3 : Int) < 0) by omega, ↓reduceIte]
    rw [link_safe_loop_step _ 1 3 4 (by omega) 3 (by decide)]; simp only [Int.reduceAdd, Int.reduceSub, show ¬ ((3 : Int) < 0) by omega, ↓reduceIte]
    rw [link_safe_loop_step _ 2 3 3 (by omega) 3 (by decide)]; simp only [Int.reduceAdd, Int.reduceSub, show ¬ ((3 : Int) < 0) by omega, ↓reduceIte]
    rw [link_safe_loop_step _ 3 3 2 (by omega) 0 (by decide)]; simp only [Int.reduceAdd, Int.reduceSub, show ¬ ((0 : Int) < 0) by omega, ↓reduceIte]
    rw [link_safe_loop_step _ 4 0 1 (by omega) 3 (by decide)]; simp only [Int.reduceAdd, Int.reduceSub, show ¬ ((3 : Int) < 0) by omega, ↓reduceIte]
    rw [link_safe_loop_zero]; decide
  · exact (tar_symlink_hardlink_blocked_without_flag 50 511 1 false (Or.inr rfl)).2.2.1
      (strBytes "../b") 0 4 1 true (Or.inr (Or.inl ⟨by omega, by decide, by decide, by decide⟩))
  · exact (tar_symlink_hardlink_blocked_without_flag 50 511 1 false (Or.inr rfl)).2.2.1
      (strBytes "..") 0 2 2 true (Or.inl ⟨rfl, by decide, by decide⟩)

/-- Concrete witness: valid POSIX.1-2001 PAX `'x'` record `"12 path=a/b\n"` accepted
    with `FLAG-ALLOW-PAX` (`flags = 2`), key classified as `1` (`path`), and value located at `[8..11)`. -/
theorem witness_safe_pax_with_flag :
    tar_checked_validate_type_and_mode_typed 120 420 2 false = 0 ∧
    tar_checked_classify_pax_key_typed (strBytes "12 path=a/b\n") 3 4 = 1 ∧
    tar_checked_pax_step_one_typed (strBytes "12 path=a/b\n") 0 12 0 0 false = 1 ∧
    tar_checked_pax_step_one_typed (strBytes "12 path=a/b\n") 0 12 0 1 false = 8 ∧
    tar_checked_pax_step_one_typed (strBytes "12 path=a/b\n") 0 12 0 1 true = 3 := by
  have hsp : tar_checked_find_byte_typed (strBytes "12 path=a/b\n") 0 32 12 = 2 := by
    unfold tar_checked_find_byte_typed
    simp only [show ¬ ((12 : Int) ≤ 0) by omega, ↓reduceDIte]
    rw [find_byte_loop_miss _ 0 32 12 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
    rw [find_byte_loop_miss _ 1 32 11 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
    exact find_byte_loop_hit _ 2 32 10 (by omega) (by decide)
  have heq : tar_checked_find_byte_typed (strBytes "12 path=a/b\n") 3 61 8 = 7 := by
    unfold tar_checked_find_byte_typed
    simp only [show ¬ ((8 : Int) ≤ 0) by omega, ↓reduceDIte]
    rw [find_byte_loop_miss _ 3 61 8 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
    rw [find_byte_loop_miss _ 4 61 7 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
    rw [find_byte_loop_miss _ 5 61 6 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
    rw [find_byte_loop_miss _ 6 61 5 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
    exact find_byte_loop_hit _ 7 61 4 (by omega) (by decide)
  have hrlen : tar_checked_parse_pax_reclen_typed (strBytes "12 path=a/b\n") 0 12 = 12 := by
    unfold tar_checked_parse_pax_reclen_typed; dsimp only
    simp only [Int.sub_zero, show ¬ ((12 : Int) < 5) by omega, show ¬ ((12 : Int) > 20) by omega,
               ↓reduceDIte, hsp, show ¬ ((2 : Int) ≤ 0) by omega]
    have hpu : tar_checked_parse_pax_uint_typed (strBytes "12 path=a/b\n") 0 2 = 12 := by
      unfold tar_checked_parse_pax_uint_typed
      simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((2 : Int) = 1) by omega,
                 show tar_checked_get_u8_typed (strBytes "12 path=a/b\n") 0 = 49 by decide,
                 show ((decide ((49 : Int) < 49)) || (decide ((49 : Int) > 57))) = false by decide,
                 Bool.false_eq_true, ↓reduceDIte, Int.reduceAdd, Int.reduceSub]
      rw [parse_dec_strict_loop_step _ 1 1 1 50 (by omega) (by decide) (by omega) (by omega) (by decide)]
      simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul]
      exact parse_dec_strict_loop_zero _ 2 12
    rw [hpu]; decide
  have hval : tar_checked_validate_pax_value_typed (strBytes "12 path=a/b\n") 1 8 3 = true := by
    unfold tar_checked_validate_pax_value_typed
    have hab : tar_checked_all_bytes_mode_loop_typed (strBytes "12 path=a/b\n") 8 2 3 = true := by
      rw [all_bytes_mode_loop_step _ 8 2 3 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
      rw [all_bytes_mode_loop_step _ 9 2 2 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
      rw [all_bytes_mode_loop_step _ 10 2 1 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
      exact all_bytes_mode_loop_zero _ 11 2
    have hps : tar_checked_tar_path_safe_p_typed (strBytes "12 path=a/b\n") 8 3 = true := by
      unfold tar_checked_tar_path_safe_p_typed tar_checked_tar_link_safe_p_typed
      simp only [show (3 : Int) > 0 by omega, show (0 : Int) ≥ 0 by omega,
                 show (0 : Int) ≤ 1048576 by omega,
                 show tar_checked_check_span_typed (aU8VecLenTyped (strBytes "12 path=a/b\n")) 8 3 = true by decide,
                 ↓reduceDIte]
      rw [link_safe_loop_step _ 8 0 3 (by omega) 3 (by decide)]; simp only [Int.reduceAdd, Int.reduceSub, show ¬ ((3 : Int) < 0) by omega, ↓reduceIte]
      rw [link_safe_loop_step _ 9 3 2 (by omega) 0 (by decide)]; simp only [Int.reduceAdd, Int.reduceSub, show ¬ ((0 : Int) < 0) by omega, ↓reduceIte]
      rw [link_safe_loop_step _ 10 0 1 (by omega) 3 (by decide)]; simp only [Int.reduceAdd, Int.reduceSub, show ¬ ((3 : Int) < 0) by omega, ↓reduceIte]
      rw [link_safe_loop_zero]; decide
    simp only [show ¬ ((3 : Int) ≤ 0) by omega, show ¬ ((3 : Int) > 4096) by omega,
               show (1 : Int) ≠ 3 by omega,
               show tar_checked_get_u8_typed (strBytes "12 path=a/b\n") (8 + (3 - 1)) = 98 by decide,
               show ¬ ((98 : Int) = 47) by omega,
               hab, hps, Bool.not_true, Bool.false_eq_true, Bool.or_false, ↓reduceDIte]
    decide
  refine ⟨by decide, by decide, ?_, ?_, ?_⟩
  all_goals
    unfold tar_checked_pax_step_one_typed
    rw [hrlen]
    simp only [show ¬ ((12 : Int) < 5) by omega, show (0 : Int) + 12 = 12 by rfl,
               show (12 : Int) - 0 = 12 by rfl, hsp,
               show (2 : Int) + 1 = 3 by rfl, show (12 : Int) - 1 - 3 = 8 by rfl,
               show ¬ ((2 : Int) < 0) by omega, heq,
               show (7 : Int) - 3 = 4 by rfl, show (7 : Int) + 1 = 8 by rfl,
               show (12 : Int) - 1 - 8 = 3 by rfl,
               show tar_checked_classify_pax_key_typed (strBytes "12 path=a/b\n") 3 4 = 1 by decide,
               hval, ↓reduceDIte]
    decide

/-- Public concrete witness for error `-1` (invalid args: bad flags `16`, OOB end, `max-entries = 0`). -/
theorem witness_err_neg1_invalid_args :
    tar_checked_tar_validate_typed (sparseBuf 1024 (fun _ => 0)) 0 1024 16 8 4096 4096 = -1 ∧
    tar_checked_tar_validate_typed (sparseBuf 1024 (fun _ => 0)) 0 2048 0 8 4096 4096 = -1 ∧
    tar_checked_tar_validate_typed (sparseBuf 1024 (fun _ => 0)) 0 1024 0 0 4096 4096 = -1 := by
  have hlen := sparseBuf_len 1024 (fun _ => 0)
  refine ⟨(tar_validate_bad_flags_and_bounds_rejected _ 0 1024 16 8 4096 4096).1 (by omega) |>.1,
          (tar_validate_bad_flags_and_bounds_rejected _ 0 2048 0 8 4096 4096).1 (by rw [hlen]; omega) |>.1,
          (tar_validate_bad_flags_and_bounds_rejected _ 0 1024 0 0 4096 4096).1 (by omega) |>.1⟩

/-- Concrete witness for error `-2` (truncated `< 1024` B archive, short EOF block,
    and truncated data span). -/
theorem witness_err_neg2_truncated :
    tar_checked_tar_validate_typed (sparseBuf 512 (fun _ => 0)) 0 512 0 8 4096 4096 = -2 ∧
    tar_checked_tar_meta_rc_typed
      (tar_checked_finish_eof_into_typed (sparseBuf 512 (fun _ => 0)) 0 0 512 0 8 0 0 0 0 0 0 (-1)
        tar_checked_tar_meta_new_typed (-1)) = -2 ∧
    tar_checked_validate_data_span_typed (sparseBuf 512 (fun _ => 0)) 512 512 10 4096 4096 = -2 := by
  have hlen := sparseBuf_len 512 (fun _ => 0)
  refine ⟨?_, ?_, ?_⟩
  · exact ((tar_validate_bad_flags_and_bounds_rejected _ 0 512 0 8 4096 4096).2
      (by omega) (by omega) (by omega) (by omega) (by rw [hlen]; omega)
      (by omega) (by omega) (by omega) (by decide) (by omega) (by decide) (by omega)).1
  · unfold tar_checked_finish_eof_into_typed tar_checked_fail_out_typed
    simp only [show ¬ ((-1 : Int) ≥ 0) by omega, show (512 : Int) - 0 < 1024 by omega,
               show (-1 : Int) < 0 by omega, ↓reduceDIte]
    decide
  · unfold tar_checked_validate_data_span_typed
    simp only [show tar_checked_ceil512_bounded_typed 10 = 512 by decide, ↓reduceDIte]
    decide

private def gnuHdrByte (k : Nat) : Int :=
  if k = 257 then 117
  else if k = 258 then 115
  else if k = 259 then 116
  else if k = 260 then 97
  else if k = 261 then 114
  else if k = 262 || k = 263 then 32
  else 0

/-- Public concrete witness for error `-3` (bad ustar magic, GNU magic rejected without
    `FLAG-ALLOW-GNU-MAGIC`, and GNU magic accepted with `flags = 4`). -/
theorem witness_err_neg3_bad_magic :
    tar_checked_check_ustar_magic_typed (sparseBuf 512 (fun _ => 0)) 0 0 = -3 ∧
    tar_checked_validate_hdr_core_typed (sparseBuf 512 (fun _ => 0)) 0 0 = -3 ∧
    tar_checked_check_ustar_magic_typed (sparseBuf 512 gnuHdrByte) 0 0 = -3 ∧
    tar_checked_check_ustar_magic_typed (sparseBuf 512 gnuHdrByte) 0 4 = 2 := by
  have hz : ∀ j : Int, 0 ≤ j → j < 512 →
      tar_checked_get_u8_typed (sparseBuf 512 (fun _ => 0)) j = 0 :=
    fun j h0 h1 => sparseBuf_get 512 (fun _ => 0) j h0 h1 (by omega) (by omega)
  have hm0 : tar_checked_check_ustar_magic_typed (sparseBuf 512 (fun _ => 0)) 0 0 = -3 := by
    unfold tar_checked_check_ustar_magic_typed; dsimp only; simp only [Int.zero_add]
    rw [hz 257 (by omega) (by omega)]; decide
  refine ⟨hm0, by unfold tar_checked_validate_hdr_core_typed; rw [hm0]; decide, ?_, ?_⟩
  · unfold tar_checked_check_ustar_magic_typed; dsimp only
    simp only [Int.zero_add, show (257 : Int) + 1 = 258 by rfl, show (257 : Int) + 2 = 259 by rfl,
               show (257 : Int) + 3 = 260 by rfl, show (257 : Int) + 4 = 261 by rfl,
               show (257 : Int) + 5 = 262 by rfl, show (257 : Int) + 6 = 263 by rfl,
               show (257 : Int) + 7 = 264 by rfl]
    rw [sparseBuf_get 512 gnuHdrByte 257 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 gnuHdrByte 258 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 gnuHdrByte 259 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 gnuHdrByte 260 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 gnuHdrByte 261 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 gnuHdrByte 262 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 gnuHdrByte 263 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 gnuHdrByte 264 (by omega) (by omega) (by decide) (by decide)]
    decide
  · unfold tar_checked_check_ustar_magic_typed; dsimp only
    simp only [Int.zero_add, show (257 : Int) + 1 = 258 by rfl, show (257 : Int) + 2 = 259 by rfl,
               show (257 : Int) + 3 = 260 by rfl, show (257 : Int) + 4 = 261 by rfl,
               show (257 : Int) + 5 = 262 by rfl, show (257 : Int) + 6 = 263 by rfl,
               show (257 : Int) + 7 = 264 by rfl]
    rw [sparseBuf_get 512 gnuHdrByte 257 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 gnuHdrByte 258 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 gnuHdrByte 259 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 gnuHdrByte 260 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 gnuHdrByte 261 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 gnuHdrByte 262 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 gnuHdrByte 263 (by omega) (by omega) (by decide) (by decide),
        sparseBuf_get 512 gnuHdrByte 264 (by omega) (by omega) (by decide) (by decide)]
    decide

private theorem fileHdrByte_bounds (k : Nat) : 0 ≤ fileHdrByte k ∧ fileHdrByte k < 256 := by
  unfold fileHdrByte; repeat (first | split | omega)

private def badChkByte (k : Nat) : Int :=
  if k = 148 then 48 else if k = 149 then 48 else if k = 150 then 48
  else if k = 151 then 48 else if k = 152 then 48 else if k = 153 then 49
  else if k = 155 then 32 else fileHdrByte k

private theorem badChkByte_bounds (k : Nat) : 0 ≤ badChkByte k ∧ badChkByte k < 256 := by
  unfold badChkByte
  repeat (first | exact fileHdrByte_bounds k | split | omega)

/-- Public concrete witness for error `-4` (header checksum mismatch rejected by `validate-hdr-core`). -/
theorem witness_err_neg4_bad_checksum :
    tar_checked_validate_hdr_core_typed (sparseBuf 512 badChkByte) 0 0 = -4 := by
  have hg : ∀ j : Int, 0 ≤ j → j < 512 →
      tar_checked_get_u8_typed (sparseBuf 512 badChkByte) j = badChkByte j.toNat :=
    fun j h0 h1 => sparseBuf_get 512 badChkByte j h0 h1
      (badChkByte_bounds j.toNat).1 (badChkByte_bounds j.toNat).2
  have hmk : tar_checked_check_ustar_magic_typed (sparseBuf 512 badChkByte) 0 0 = 1 := by
    unfold tar_checked_check_ustar_magic_typed; dsimp only
    simp only [Int.zero_add, show (257 : Int) + 1 = 258 by rfl, show (257 : Int) + 2 = 259 by rfl,
               show (257 : Int) + 3 = 260 by rfl, show (257 : Int) + 4 = 261 by rfl,
               show (257 : Int) + 5 = 262 by rfl, show (257 : Int) + 6 = 263 by rfl,
               show (257 : Int) + 7 = 264 by rfl]
    rw [hg 257 (by omega) (by omega), hg 258 (by omega) (by omega), hg 259 (by omega) (by omega),
        hg 260 (by omega) (by omega), hg 261 (by omega) (by omega), hg 262 (by omega) (by omega),
        hg 263 (by omega) (by omega), hg 264 (by omega) (by omega)]
    decide
  have hchk : tar_checked_parse_octal_field_typed (sparseBuf 512 badChkByte) 148 8 false = 1 := by
    unfold tar_checked_parse_octal_field_typed
    simp only [show ¬ ((8 : Int) ≤ 0) by omega, Bool.false_eq_true, ↓reduceDIte]
    rw [parse_octal_loop_digit _ 148 (-1) 8 48 (by omega) (by rw [hg 148 (by omega) (by omega)]; decide) (by omega) (by omega) (by decide)]
    simp only [Int.reduceAdd, Int.reduceSub, show (-1 : Int) < 0 by omega, ↓reduceIte]
    rw [parse_octal_loop_digit _ 149 0 7 48 (by omega) (by rw [hg 149 (by omega) (by omega)]; decide) (by omega) (by omega) (by decide)]
    simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, show ¬ ((0 : Int) < 0) by omega, ↓reduceIte]
    rw [parse_octal_loop_digit _ 150 0 6 48 (by omega) (by rw [hg 150 (by omega) (by omega)]; decide) (by omega) (by omega) (by decide)]
    simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, show ¬ ((0 : Int) < 0) by omega, ↓reduceIte]
    rw [parse_octal_loop_digit _ 151 0 5 48 (by omega) (by rw [hg 151 (by omega) (by omega)]; decide) (by omega) (by omega) (by decide)]
    simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, show ¬ ((0 : Int) < 0) by omega, ↓reduceIte]
    rw [parse_octal_loop_digit _ 152 0 4 48 (by omega) (by rw [hg 152 (by omega) (by omega)]; decide) (by omega) (by omega) (by decide)]
    simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, show ¬ ((0 : Int) < 0) by omega, ↓reduceIte]
    rw [parse_octal_loop_digit _ 153 0 3 49 (by omega) (by rw [hg 153 (by omega) (by omega)]; decide) (by omega) (by omega) (by decide)]
    simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul, show ¬ ((0 : Int) < 0) by omega, ↓reduceIte]
    rw [parse_octal_loop_term _ 154 1 2 0 (by omega) (by rw [hg 154 (by omega) (by omega)]; decide) (by omega) (Or.inl rfl)]
    simp only [show (154 : Int) + 1 = 155 by rfl, show (2 : Int) - 1 = 1 by rfl]
    rw [all_bytes_mode_loop_step _ 155 3 1 (by omega) (by rw [hg 155 (by omega) (by omega)]; decide)]
    simp only [show (155 : Int) + 1 = 156 by rfl, show (1 : Int) - 1 = 0 by rfl,
               all_bytes_mode_loop_zero, ↓reduceIte]
  have hsum_ne : tar_checked_tar_hdr_checksum_typed (sparseBuf 512 badChkByte) 0 ≥ 256 := by
    have hnn : ∀ p : Int, 0 ≤ tar_checked_get_u8_typed (sparseBuf 512 badChkByte) p := by
      intro p; unfold tar_checked_get_u8_typed aU8VecRefTyped aU8Wrap; dsimp only
      split
      · split
        · omega
        · exact Int.emod_nonneg _ (by omega)
      · omega
    have hnonneg : ∀ (k : Nat) (i acc : Int), 0 ≤ acc → 0 ≤ i → i + 4 * ↑k ≤ 512 →
        tar_checked_sum_u8_4_loop_typed (sparseBuf 512 badChkByte) i acc (↑k) (by omega) ≥ acc := by
      intro k
      induction k with
      | zero => intro i acc _ _ _; unfold tar_checked_sum_u8_4_loop_typed; simp
      | succ m ih =>
        intro i acc hacc hi0 hi1
        unfold tar_checked_sum_u8_4_loop_typed
        simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, ↓reduceDIte,
                   show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
        have := ih (i + 4) (acc + ((tar_checked_get_u8_typed (sparseBuf 512 badChkByte) i +
          tar_checked_get_u8_typed (sparseBuf 512 badChkByte) (i + 1)) +
          (tar_checked_get_u8_typed (sparseBuf 512 badChkByte) (i + 2) +
          tar_checked_get_u8_typed (sparseBuf 512 badChkByte) (i + 3))))
          (by have := hnn i; have := hnn (i+1); have := hnn (i+2); have := hnn (i+3); omega)
          (by omega) (by omega)
        have := hnn i; have := hnn (i+1); have := hnn (i+2); have := hnn (i+3); omega
    unfold tar_checked_tar_hdr_checksum_typed
    rw [sparseBuf_len]
    simp only [show tar_checked_check_span_typed (↑(512 : Nat)) 0 512 = true by decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte, Int.zero_add]
    have hs1 : tar_checked_sum_u8_4_loop_typed (sparseBuf 512 badChkByte) 0 256 37 ≥ 256 :=
      hnonneg 37 0 256 (by omega) (by omega) (by omega)
    have hs2 : tar_checked_sum_u8_4_loop_typed (sparseBuf 512 badChkByte) 156
        (tar_checked_sum_u8_4_loop_typed (sparseBuf 512 badChkByte) 0 256 37) 89 ≥
        tar_checked_sum_u8_4_loop_typed (sparseBuf 512 badChkByte) 0 256 37 :=
      hnonneg 89 156 _ (by omega) (by omega) (by omega)
    omega
  exact (tar_checksum_mismatch_rejected_neg4 (sparseBuf 512 badChkByte) 0 1536 0 8 4096 4096 0 (-1) 0 false
    (by omega) (by rw [show (0 : Int) + 148 = 148 by rfl, hchk]; omega)
    (by rw [show (0 : Int) + 148 = 148 by rfl, hchk]; omega)).1

/-- Public concrete witness for error `-5` (base-256 `0x80` smuggling, non-octal `'8'`,
    negative sign `'-'`, and zero-width field). -/
theorem witness_err_neg5_bad_octal_and_base256 :
    tar_checked_parse_octal_field_typed [128, 0, 0, 0, 0, 0, 0, 1] 0 8 false = -5 ∧
    tar_checked_parse_octal_field_typed (strBytes "8000000\x00") 0 8 false = -5 ∧
    tar_checked_parse_octal_field_typed (strBytes "-000001\x00") 0 8 false = -5 ∧
    tar_checked_parse_octal_field_typed [] 0 0 false = -5 := by
  refine ⟨(parse_octal_field_step_helper _ 0).1 (by decide),
          (parse_octal_field_step_helper _ 0).2.1 (by decide),
          (parse_octal_field_step_helper _ 0).2.2 (by decide),
          by decide⟩

/-- Public concrete witness for error `-6` (char dev `'3'`, block dev `'4'`, FIFO `'6'`,
    global PAX `'g'`, GNU `'L'`/`'K'`, and PAX `'x'` without `FLAG-ALLOW-PAX`). -/
theorem witness_err_neg6_devices_fifo_gnu :
    tar_checked_validate_type_and_mode_typed 51 420 15 false = -6 ∧
    tar_checked_validate_type_and_mode_typed 52 420 15 false = -6 ∧
    tar_checked_validate_type_and_mode_typed 54 420 15 false = -6 ∧
    tar_checked_validate_type_and_mode_typed 103 420 15 false = -6 ∧
    tar_checked_validate_type_and_mode_typed 76 420 15 false = -6 ∧
    tar_checked_validate_type_and_mode_typed 75 420 15 false = -6 ∧
    tar_checked_validate_type_and_mode_typed 120 420 0 false = -6 := by
  decide

/-- Public concrete witness for error `-7` (CVE-2007-4559 Tar-Slip `../etc/passwd`, `/etc/shadow`,
    `a/../b`, `a\\b`, `C:x`, and non-zero size on directory `'5'`). -/
theorem witness_err_neg7_tar_slip_paths :
    tar_checked_tar_path_safe_p_typed (strBytes "../etc/passwd") 0 13 = false ∧
    tar_checked_tar_path_safe_p_typed (strBytes "/etc/shadow") 0 11 = false ∧
    tar_checked_tar_path_safe_p_typed (strBytes "a/../b") 0 6 = false ∧
    tar_checked_tar_path_safe_p_typed (strBytes "a\\b") 0 3 = false ∧
    tar_checked_tar_path_safe_p_typed (strBytes "C:x") 0 3 = false ∧
    tar_checked_validate_entry_paths_and_links_typed (sparseBuf 512 dirHdrByte) 0 53 1 (-1) 0 = -7 := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · exact (tar_path_safe_rejects_tar_slip (strBytes "../etc/passwd") 0 13).2.2.2.2.2.2.1
      (by omega) (by decide) (by decide) (by decide)
  · exact (tar_path_safe_rejects_tar_slip (strBytes "/etc/shadow") 0 11).2.1 (by decide)
  · exact (tar_path_safe_rejects_tar_slip (strBytes "a/../b") 0 6).2.2.2.2.2.2.2.2.2
      ⟨1, by omega, by omega, by decide, by decide, by decide, by decide⟩
  · exact (tar_path_safe_rejects_tar_slip (strBytes "a\\b") 0 3).2.2.1
      ⟨1, by omega, by omega, Or.inr (Or.inr (Or.inl (by decide)))⟩
  · exact (tar_path_safe_rejects_tar_slip (strBytes "C:x") 0 3).2.2.1
      ⟨1, by omega, by omega, Or.inr (Or.inr (Or.inr (by decide)))⟩
  · have hup : tar_checked_validate_ustar_path_typed (sparseBuf 512 dirHdrByte) 0 53 = 0 := by
      unfold tar_checked_validate_ustar_path_typed tar_checked_ustar_field_len_typed
      have hn : tar_checked_ustar_str_check_loop_typed (sparseBuf 512 dirHdrByte) 0 0 false 0 100 = 2 := by
        unfold tar_checked_ustar_str_check_loop_typed; dsimp only
        rw [sparseBuf_get 512 dirHdrByte 0 (by omega) (by omega) (by decide) (by decide)]
        simp only [show ¬ ((100 : Int) ≤ 0) by omega, Bool.false_eq_true,
                   show ¬ (dirHdrByte (0 : Int).toNat = 0) by decide, ↓reduceDIte]
        unfold tar_checked_ustar_str_check_loop_typed; dsimp only
        rw [show (0 : Int) + 1 = 1 by rfl,
            sparseBuf_get 512 dirHdrByte 1 (by omega) (by omega) (by decide) (by decide)]
        simp only [show ¬ ((100 : Int) - 1 ≤ 0) by omega, Bool.false_eq_true,
                   show ¬ (dirHdrByte (1 : Int).toNat = 0) by decide, ↓reduceDIte]
        have hdir_z : ∀ k : Nat, (2 ≤ k ∧ k < 100) ∨ (345 ≤ k ∧ k < 500) → dirHdrByte k = 0 := by
          intro k hk
          simp only [dirHdrByte, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
          repeat (first | rfl | omega | split)
        have h98 := ustar_str_check_loop_zeros 98 (sparseBuf 512 dirHdrByte) 2 0 0 false (fun j hj0 hj1 => by
          have hz0 : dirHdrByte (2 + j).toNat = 0 := hdir_z (2 + j).toNat (Or.inl (by omega))
          rw [sparseBuf_get 512 dirHdrByte (2 + j) (by omega) (by omega) (by rw [hz0]; omega) (by rw [hz0]; omega), hz0])
        simpa [show (100 : Int) - 1 - 1 = (↑(98 : Nat) : Int) by rfl] using h98
      have hp : tar_checked_ustar_str_check_loop_typed (sparseBuf 512 dirHdrByte) 345 345 false 0 155 = 0 := by
        have hdir_z : ∀ k : Nat, 345 ≤ k ∧ k < 500 → dirHdrByte k = 0 := by
          intro k hk
          simp only [dirHdrByte, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
          repeat (first | rfl | omega | split)
        have h155 := ustar_str_check_loop_zeros 155 (sparseBuf 512 dirHdrByte) 345 345 0 false (fun j hj0 hj1 => by
          have hz0 : dirHdrByte (345 + j).toNat = 0 := hdir_z (345 + j).toNat (by omega)
          rw [sparseBuf_get 512 dirHdrByte (345 + j) (by omega) (by omega) (by rw [hz0]; omega) (by rw [hz0]; omega), hz0])
        simpa using h155
      have hens : tar_checked_entry_name_safe_p_typed (sparseBuf 512 dirHdrByte) 0 2 53 = true := by
        unfold tar_checked_entry_name_safe_p_typed
        rw [sparseBuf_get 512 dirHdrByte (0 + (2 - 1)) (by omega) (by omega) (by decide) (by decide)]
        simp only [show ¬ ((2 : Int) ≤ 0) by omega, show (2 : Int) > 1 by omega,
                   show dirHdrByte 1 = 47 by decide, decide_true, ↓reduceDIte]
        unfold tar_checked_tar_path_safe_p_typed tar_checked_tar_link_safe_p_typed
        rw [sparseBuf_len]
        simp only [show (2 : Int) - 1 > 0 by omega, show (0 : Int) ≥ 0 by omega,
                   show (0 : Int) ≤ 1048576 by omega,
                   show tar_checked_check_span_typed 512 0 1 = true by decide, ↓reduceDIte]
        unfold tar_checked_link_safe_loop_typed
        rw [sparseBuf_get 512 dirHdrByte 0 (by omega) (by omega) (by decide) (by decide)]
        simp only [show ¬ ((1 : Int) ≤ 0) by omega,
                   show tar_checked_link_next_st_typed (dirHdrByte 0) 0 = 3 by decide,
                   show ¬ ((3 : Int) < 0) by omega, ↓reduceDIte]
        unfold tar_checked_link_safe_loop_typed
        simp only [show (1 : Int) - 1 ≤ 0 by omega, ↓reduceDIte]; decide
      simp only [show ¬ ((100 : Int) < 0) by omega, show ¬ ((155 : Int) < 0) by omega,
                 show (0 : Int) + 345 = 345 by rfl, hn, hp, hens,
                 Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      decide
    unfold tar_checked_validate_entry_paths_and_links_typed tar_checked_pax_lookup_typed
    simp only [show ((decide ((-1 : Int) < 0)) || (decide ((0 : Int) ≤ 0))) = true by decide,
               ↓reduceDIte, show ¬ ((-1 : Int) ≥ 0) by omega, hup]
    decide

/-- Concrete witness for error `-8` (symlink/hardlink without `FLAG-ALLOW-LINKS`,
    absolute link target `/etc/passwd`, and escaping relative symlink `../../etc/passwd`). -/
theorem witness_err_neg8_symlink_escape :
    tar_checked_validate_type_and_mode_typed 50 511 0 false = -8 ∧
    tar_checked_validate_type_and_mode_typed 49 420 0 false = -8 ∧
    tar_checked_tar_link_safe_p_typed (strBytes "/etc/passwd") 0 11 2 true = false ∧
    tar_checked_tar_link_safe_p_typed (strBytes "../../etc/passwd") 0 16 1 true = false := by
  refine ⟨by decide, by decide,
          (tar_symlink_hardlink_blocked_without_flag 50 511 0 false (Or.inr rfl)).2.1
            (strBytes "/etc/passwd") 0 11 2 true (by decide),
          (tar_symlink_hardlink_blocked_without_flag 50 511 0 false (Or.inr rfl)).2.2.1
            (strBytes "../../etc/passwd") 0 16 1 true
            (Or.inr (Or.inl ⟨by omega, by decide, by decide, by decide⟩))⟩

/-- Concrete witness for error `-9` (PAX path traversal `15 path=../a/b\n`, forbidden
    key `8 uid=0\n`, chained PAX `has_pax = true`, and orphan PAX at EOF). -/
theorem witness_err_neg9_pax_violations :
    tar_checked_pax_step_one_typed (strBytes "15 path=../a/b\n") 0 15 0 0 false = -9 ∧
    tar_checked_pax_step_one_typed (strBytes "8 uid=0\n") 0 8 0 0 false = -9 ∧
    tar_checked_validate_type_and_mode_typed 120 420 2 true = -9 ∧
    tar_checked_tar_meta_rc_typed
      (tar_checked_finish_eof_into_typed (sparseBuf 1024 (fun _ => 0)) 0 0 1024 2 8 0 0 0 0 1 2 512
        tar_checked_tar_meta_new_typed (-1)) = -9 := by
  refine ⟨?_, ?_, by decide,
          (tar_pax_forbidden_without_flag 420 2 true).2.2 _ 0 0 1024 8 0 0 0 0 1 2 512 _ (by decide) (by omega)⟩
  · unfold tar_checked_pax_step_one_typed
    have hsp : tar_checked_find_byte_typed (strBytes "15 path=../a/b\n") 0 32 15 = 2 := by
      unfold tar_checked_find_byte_typed
      simp only [show ¬ ((15 : Int) ≤ 0) by omega, ↓reduceDIte]
      rw [find_byte_loop_miss _ 0 32 15 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
      rw [find_byte_loop_miss _ 1 32 14 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
      exact find_byte_loop_hit _ 2 32 13 (by omega) (by decide)
    have heq : tar_checked_find_byte_typed (strBytes "15 path=../a/b\n") 3 61 11 = 7 := by
      unfold tar_checked_find_byte_typed
      simp only [show ¬ ((11 : Int) ≤ 0) by omega, ↓reduceDIte]
      rw [find_byte_loop_miss _ 3 61 11 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
      rw [find_byte_loop_miss _ 4 61 10 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
      rw [find_byte_loop_miss _ 5 61 9 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
      rw [find_byte_loop_miss _ 6 61 8 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
      exact find_byte_loop_hit _ 7 61 7 (by omega) (by decide)
    have hrlen : tar_checked_parse_pax_reclen_typed (strBytes "15 path=../a/b\n") 0 15 = 15 := by
      unfold tar_checked_parse_pax_reclen_typed; dsimp only
      simp only [Int.sub_zero, show ¬ ((15 : Int) < 5) by omega, show ¬ ((15 : Int) > 20) by omega,
                 ↓reduceDIte, hsp, show ¬ ((2 : Int) ≤ 0) by omega]
      have hpu : tar_checked_parse_pax_uint_typed (strBytes "15 path=../a/b\n") 0 2 = 15 := by
        unfold tar_checked_parse_pax_uint_typed
        simp only [show ¬ ((2 : Int) ≤ 0) by omega, show ¬ ((2 : Int) = 1) by omega,
                   show tar_checked_get_u8_typed (strBytes "15 path=../a/b\n") 0 = 49 by decide,
                   show ((decide ((49 : Int) < 49)) || (decide ((49 : Int) > 57))) = false by decide,
                   Bool.false_eq_true, ↓reduceDIte, Int.reduceAdd, Int.reduceSub]
        rw [parse_dec_strict_loop_step _ 1 1 1 53 (by omega) (by decide) (by omega) (by omega) (by decide)]
        simp only [Int.reduceAdd, Int.reduceSub, Int.reduceMul]
        exact parse_dec_strict_loop_zero _ 2 15
      rw [hpu]; decide
    have hbad : tar_checked_validate_pax_value_typed (strBytes "15 path=../a/b\n") 1 8 6 = false := by
      have hps : tar_checked_tar_path_safe_p_typed (strBytes "15 path=../a/b\n") 8 6 = false :=
        (tar_path_safe_rejects_tar_slip (strBytes "15 path=../a/b\n") 8 6).2.2.2.2.2.2.1
          (by omega) (by decide) (by decide) (by decide)
      unfold tar_checked_validate_pax_value_typed
      simp only [show ¬ ((6 : Int) ≤ 0) by omega, hps,
                 show tar_checked_get_u8_typed (strBytes "15 path=../a/b\n") (8 + (6 - 1)) = 98 by decide,
                 show ¬ ((98 : Int) = 47) by omega, ↓reduceDIte]
      split <;> rfl
    rw [hrlen]
    simp only [show ¬ ((15 : Int) < 5) by omega, show (0 : Int) + 15 = 15 by rfl,
               show (15 : Int) - 0 = 15 by rfl, hsp,
               show (2 : Int) + 1 = 3 by rfl, show (15 : Int) - 1 - 3 = 11 by rfl,
               show ¬ ((2 : Int) < 0) by omega, heq,
               show (7 : Int) - 3 = 4 by rfl, show (7 : Int) + 1 = 8 by rfl,
               show (15 : Int) - 1 - 8 = 6 by rfl,
               show tar_checked_classify_pax_key_typed (strBytes "15 path=../a/b\n") 3 4 = 1 by decide,
               hbad, ↓reduceDIte]
    decide
  · unfold tar_checked_pax_step_one_typed
    have hsp : tar_checked_find_byte_typed (strBytes "8 uid=0\n") 0 32 8 = 1 := by
      unfold tar_checked_find_byte_typed
      simp only [show ¬ ((8 : Int) ≤ 0) by omega, ↓reduceDIte]
      rw [find_byte_loop_miss _ 0 32 8 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
      exact find_byte_loop_hit _ 1 32 7 (by omega) (by decide)
    have heq : tar_checked_find_byte_typed (strBytes "8 uid=0\n") 2 61 5 = 5 := by
      unfold tar_checked_find_byte_typed
      simp only [show ¬ ((5 : Int) ≤ 0) by omega, ↓reduceDIte]
      rw [find_byte_loop_miss _ 2 61 5 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
      rw [find_byte_loop_miss _ 3 61 4 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
      rw [find_byte_loop_miss _ 4 61 3 (by omega) (by decide)]; simp only [Int.reduceAdd, Int.reduceSub]
      exact find_byte_loop_hit _ 5 61 2 (by omega) (by decide)
    have hrlen : tar_checked_parse_pax_reclen_typed (strBytes "8 uid=0\n") 0 8 = 8 := by
      unfold tar_checked_parse_pax_reclen_typed; dsimp only
      simp only [Int.sub_zero, show ¬ ((8 : Int) < 5) by omega, show ¬ ((8 : Int) > 20) by omega,
                 ↓reduceDIte, hsp, show ¬ ((1 : Int) ≤ 0) by omega]
      have hpu : tar_checked_parse_pax_uint_typed (strBytes "8 uid=0\n") 0 1 = 8 := by
        unfold tar_checked_parse_pax_uint_typed; decide
      rw [hpu]; decide
    rw [hrlen]
    simp only [show ¬ ((8 : Int) < 5) by omega, show (0 : Int) + 8 = 8 by rfl,
               show (8 : Int) - 0 = 8 by rfl, hsp,
               show (1 : Int) + 1 = 2 by rfl, show (8 : Int) - 1 - 2 = 5 by rfl,
               show ¬ ((1 : Int) < 0) by omega, heq,
               show (5 : Int) - 2 = 3 by rfl, show (5 : Int) + 1 = 6 by rfl,
               show (8 : Int) - 1 - 6 = 1 by rfl,
               show tar_checked_classify_pax_key_typed (strBytes "8 uid=0\n") 2 3 = 0 by decide,
               ↓reduceDIte]
    decide

/-- Concrete witness for errors `-11` (`max-entry-bytes` / `max-total-bytes` exceeded),
    `-12` (non-zero tail pad & trailing bytes after EOF), and `-13` (SUID `04755` = `2541`,
    SGID `02755` = `1517`, sticky `01777` = `1023`). -/
theorem witness_err_neg10_neg11_neg12_neg13_caps_pad_suid :
    tar_checked_validate_data_span_typed (sparseBuf 1024 (fun _ => 0)) 0 1024 500 100 1000 = -11 ∧
    tar_checked_validate_data_span_typed (sparseBuf 1024 (fun _ => 0)) 0 1024 500 1000 100 = -11 ∧
    tar_checked_validate_data_span_typed (sparseBuf 512 (fun k => if k = 1 then 1 else 0)) 0 512 1 4096 4096 = -12 ∧
    tar_checked_tar_meta_rc_typed
      (tar_checked_finish_eof_into_typed (sparseBuf 1536 (fun _ => 0)) 0 0 1536 0 8 0 0 0 0 0 0 (-1)
        tar_checked_tar_meta_new_typed (-1)) = -12 ∧
    tar_checked_validate_type_and_mode_typed 48 2541 0 false = -13 ∧
    tar_checked_validate_type_and_mode_typed 48 1517 0 false = -13 ∧
    tar_checked_validate_type_and_mode_typed 53 1023 0 false = -13 := by
  refine ⟨by unfold tar_checked_validate_data_span_typed; decide,
          by unfold tar_checked_validate_data_span_typed; decide,
          ?_, ?_, by decide, by decide, by decide⟩
  · unfold tar_checked_validate_data_span_typed tar_checked_all_zero_span_p_typed
    simp only [show tar_checked_ceil512_bounded_typed 1 = 512 by decide,
               show ¬ ((1 : Int) < 0) by omega, show ¬ ((1 : Int) > 4096) by omega,
               show ¬ ((512 : Int) < 0) by omega, show ¬ ((512 : Int) > 512 - 0) by omega,
               show (0 : Int) + 1 = 1 by rfl, show (512 : Int) - 1 = 511 by rfl,
               show ¬ ((511 : Int) ≤ 0) by omega, decide_false, Bool.or_false, Bool.false_eq_true, ↓reduceDIte]
    unfold tar_checked_all_bytes_mode_loop_typed
    rw [sparseBuf_get 512 (fun k => if k = 1 then 1 else 0) 1 (by omega) (by omega) (by decide) (by decide)]
    simp only [show ¬ ((511 : Int) ≤ 0) by omega,
               show (if (1 : Int).toNat = 1 then (1 : Int) else 0) = 1 by decide,
               show tar_checked_byte_mode_ok_p_typed 1 0 = false by decide,
               Bool.not_false, ↓reduceDIte]
  · have hz : ∀ j : Int, tar_checked_get_u8_typed (sparseBuf 1536 (fun _ => 0)) j = 0 := by
      intro j
      by_cases h : 0 ≤ j ∧ j < 1536
      · exact sparseBuf_get 1536 (fun _ => 0) j h.1 h.2 (by omega) (by omega)
      · unfold tar_checked_get_u8_typed; rw [sparseBuf_len]
        simp only [show ((decide (j ≥ 0)) && (decide (j < ↑(1536 : Nat)))) = false by
                     simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                   Bool.false_eq_true, ↓reduceDIte]
    have hbz512 : tar_checked_block_all_zero_p_typed (sparseBuf 1536 (fun _ => 0)) 512 = true := by
      unfold tar_checked_block_all_zero_p_typed; rw [hz 512]
      simp only [decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      exact all_bytes_mode_loop_zeros 511 _ 513 (fun j _ _ => hz _)
    unfold tar_checked_finish_eof_into_typed tar_checked_fail_out_typed
    simp only [show ¬ ((-1 : Int) ≥ 0) by omega, show ¬ ((1536 : Int) - 0 < 1024) by omega,
               show (0 : Int) + 512 = 512 by rfl, hbz512, Bool.not_true, Bool.false_eq_true,
               show (0 : Int) + 1024 < 1536 by omega,
               show tar_checked_flag_set_p_typed 0 8 = false by decide,
               Bool.not_false, show (-1 : Int) < 0 by omega, ↓reduceDIte]
    decide

/-- Public concrete witness for error `-10` (`max-entries` exceeded at `ecount >= max_entries`). -/
theorem witness_err_neg10_max_entries :
    tar_checked_validate_step_at_typed (sparseBuf 512 fileHdrByte) 0 1536 0 1 4096 4096 1 (-1) 0 = -10 := by
  have hg : ∀ j : Int, 0 ≤ j → j < 512 →
      tar_checked_get_u8_typed (sparseBuf 512 fileHdrByte) j = fileHdrByte j.toNat :=
    fun j h0 h1 => sparseBuf_get 512 fileHdrByte j h0 h1
      (fileHdrByte_bounds j.toNat).1 (fileHdrByte_bounds j.toNat).2
  have hmk : tar_checked_check_ustar_magic_typed (sparseBuf 512 fileHdrByte) 0 0 = 1 := by
    unfold tar_checked_check_ustar_magic_typed; dsimp only
    simp only [Int.zero_add, show (257 : Int) + 1 = 258 by rfl, show (257 : Int) + 2 = 259 by rfl,
               show (257 : Int) + 3 = 260 by rfl, show (257 : Int) + 4 = 261 by rfl,
               show (257 : Int) + 5 = 262 by rfl, show (257 : Int) + 6 = 263 by rfl,
               show (257 : Int) + 7 = 264 by rfl]
    rw [hg 257 (by omega) (by omega), hg 258 (by omega) (by omega), hg 259 (by omega) (by omega),
        hg 260 (by omega) (by omega), hg 261 (by omega) (by omega), hg 262 (by omega) (by omega),
        hg 263 (by omega) (by omega), hg 264 (by omega) (by omega)]
    decide
  have hsum1 : ∀ (i acc : Int), 0 ≤ i → i + 4 ≤ 512 →
      tar_checked_sum_u8_4_loop_typed (sparseBuf 512 fileHdrByte) i acc 1 (by omega) =
        acc + ((fileHdrByte i.toNat + fileHdrByte (i + 1).toNat) +
               (fileHdrByte (i + 2).toNat + fileHdrByte (i + 3).toNat)) := by
    intro i acc h0 h1
    unfold tar_checked_sum_u8_4_loop_typed
    simp only [show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte]
    rw [hg i (by omega) (by omega), hg (i + 1) (by omega) (by omega),
        hg (i + 2) (by omega) (by omega), hg (i + 3) (by omega) (by omega)]
    unfold tar_checked_sum_u8_4_loop_typed
    simp only [show (1 : Int) - 1 ≤ 0 by omega, ↓reduceDIte]
  have hsumN : ∀ (k : Nat) (i acc : Int), 0 ≤ i → i + 4 * ↑k ≤ 512 →
      tar_checked_sum_u8_4_loop_typed (sparseBuf 512 fileHdrByte) i acc (↑k) (by omega) =
        (List.range k).foldl (fun (a : Int) (m : Nat) =>
          a + ((fileHdrByte (i + 4 * (m : Int)).toNat + fileHdrByte (i + 4 * (m : Int) + 1).toNat) +
               (fileHdrByte (i + 4 * (m : Int) + 2).toNat + fileHdrByte (i + 4 * (m : Int) + 3).toNat))) acc := by
    intro k
    induction k with
    | zero =>
      intro i acc _ _; unfold tar_checked_sum_u8_4_loop_typed
      simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte, List.range_zero, List.foldl_nil]
    | succ m ih =>
      intro i acc h0 h1
      rw [sum_u8_4_loop_split (sparseBuf 512 fileHdrByte) m 1 i acc,
          ih i acc (by omega) (by omega),
          show tar_checked_sum_u8_4_loop_typed (sparseBuf 512 fileHdrByte) (i + 4 * ↑m) _ (↑(1 : Nat)) (by omega) =
               _ + ((fileHdrByte (i + 4 * ↑m).toNat + fileHdrByte (i + 4 * ↑m + 1).toNat) +
                    (fileHdrByte (i + 4 * ↑m + 2).toNat + fileHdrByte (i + 4 * ↑m + 3).toNat)) from
            hsum1 (i + 4 * ↑m) _ (by omega) (by omega),
          List.range_succ, List.foldl_append, List.foldl_cons, List.foldl_nil]
  have hsum : tar_checked_tar_hdr_checksum_typed (sparseBuf 512 fileHdrByte) 0 = 3807 := by
    unfold tar_checked_tar_hdr_checksum_typed
    rw [sparseBuf_len]
    simp only [show tar_checked_check_span_typed (↑(512 : Nat)) 0 512 = true by decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte, Int.zero_add]
    have hs1 : tar_checked_sum_u8_4_loop_typed (sparseBuf 512 fileHdrByte) 0 256 37 = 2432 := by
      have := hsumN 37 0 256 (by omega) (by omega)
      exact this.trans (by decide)
    have hs2 : tar_checked_sum_u8_4_loop_typed (sparseBuf 512 fileHdrByte) 156 2432 89 = 3807 := by
      have hs2a : tar_checked_sum_u8_4_loop_typed (sparseBuf 512 fileHdrByte) 156 2432 45 = 3471 := by
        have := hsumN 45 156 2432 (by omega) (by omega)
        exact this.trans (by decide)
      have hs2b : tar_checked_sum_u8_4_loop_typed (sparseBuf 512 fileHdrByte) 336 3471 44 = 3807 := by
        have := hsumN 44 336 3471 (by omega) (by omega)
        exact this.trans (by decide)
      have hsp := sum_u8_4_loop_split (sparseBuf 512 fileHdrByte) 45 44 156 2432
      simpa [hs2a, hs2b] using hsp
    rw [hs1, hs2]
  have h8pow : ∀ m : Nat, m ≤ 12 → (8 : Int) ^ m ≤ 68719476736 := by
    intro m hm
    have : m = 0 ∨ m = 1 ∨ m = 2 ∨ m = 3 ∨ m = 4 ∨ m = 5 ∨ m = 6 ∨
           m = 7 ∨ m = 8 ∨ m = 9 ∨ m = 10 ∨ m = 11 ∨ m = 12 := by omega
    rcases this with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  have hdigN : ∀ (k : Nat) (i acc rem : Int) (m : Nat)
      (_hi0 : 0 ≤ i) (_hi1 : i + ↑k ≤ 512) (hrem0 : 0 ≤ rem) (hrem : (↑k : Int) ≤ rem)
      (_hacc0 : 0 ≤ acc) (_hacc1 : acc < (8 : Int) ^ m) (_hmk_le : m + k ≤ 12)
      (_hdig : ∀ d : Nat, d < k → 48 ≤ fileHdrByte (i + ↑d).toNat ∧ fileHdrByte (i + ↑d).toNat ≤ 55),
      tar_checked_parse_octal_loop_typed (sparseBuf 512 fileHdrByte) i acc rem hrem0 =
        tar_checked_parse_octal_loop_typed (sparseBuf 512 fileHdrByte) (i + ↑k)
          ((List.range k).foldl (fun (a : Int) (d : Nat) => a * 8 + (fileHdrByte (i + (d : Int)).toNat - 48)) acc)
          (rem - ↑k) (Int.sub_nonneg.mpr hrem) := by
    intro k
    induction k with
    | zero =>
      intro i acc rem _ _ _ _ _ _ _ _ _; simp
    | succ r ih =>
      intro i acc rem m hi0 hi1 hrem0 hrem hacc0 hacc1 hmk_le hdig
      have h0 := hdig 0 (by omega)
      simp only [Int.ofNat_zero, Int.add_zero] at h0
      have hpow_le : (8 : Int) ^ m ≤ 68719476736 := h8pow m (by omega)
      have hcap : (68719476736 : Int) ≤ Int.fdiv (tar_checked_max_fixnum_typed - (fileHdrByte i.toNat - 48)) 8 := by
        unfold tar_checked_max_fixnum_typed; simp only [Int.fdiv_eq_ediv]; omega
      rw [parse_octal_loop_digit _ i acc rem (fileHdrByte i.toNat) (by omega)
            (hg i (by omega) (by omega)) h0.1 h0.2 (by omega)]
      simp only [show ¬ (acc < 0) by omega, ↓reduceIte]
      have hacc' : acc * 8 + (fileHdrByte i.toNat - 48) < (8 : Int) ^ (m + 1) := by
        rw [Int.pow_succ]; omega
      rw [ih (i + 1) (acc * 8 + (fileHdrByte i.toNat - 48)) (rem - 1) (m + 1)
            (by omega) (by omega) (by omega) (by omega) (by omega) hacc' (by omega)
            (fun d hd => by
              have := hdig (d + 1) (by omega)
              rwa [show i + 1 + ↑d = i + ↑(d + 1) by omega])]
      have hfold : (List.range (r + 1)).foldl (fun (a : Int) (d : Nat) => a * 8 + (fileHdrByte (i + (d : Int)).toNat - 48)) acc =
          (List.range r).foldl (fun (a : Int) (d : Nat) => a * 8 + (fileHdrByte (i + 1 + (d : Int)).toNat - 48))
            (acc * 8 + (fileHdrByte i.toNat - 48)) := by
        rw [list_range_succ_cons, List.foldl_cons, List.foldl_map]
        simp only [Int.ofNat_zero, Int.add_zero]
        congr 1; funext a d; congr 3; omega
      rw [hfold, show i + 1 + ↑r = i + ↑(r + 1) by omega]
      simp only [show rem - 1 - ↑r = rem - ↑(r + 1) by omega]
  have hoct_helper : ∀ (off : Int) (k : Nat) (allow : Bool) (v : Int),
      0 ≤ off → off + ↑(k + 1) < 512 → k ≤ 11 →
      (allow = false ∨ fileHdrByte off.toNat ≠ 0) →
      (∀ d : Nat, d < k + 1 → 48 ≤ fileHdrByte (off + ↑d).toNat ∧ fileHdrByte (off + ↑d).toNat ≤ 55) →
      fileHdrByte (off + ↑(k + 1)).toNat = 0 →
      (List.range (k + 1)).foldl (fun (a : Int) (d : Nat) => a * 8 + (fileHdrByte (off + (d : Int)).toNat - 48)) 0 = v →
      tar_checked_parse_octal_field_typed (sparseBuf 512 fileHdrByte) off (↑(k + 2)) allow = v := by
    intro off k allow v h0 h1 hk hall hdig hterm hv
    unfold tar_checked_parse_octal_field_typed
    simp only [show ¬ ((↑(k + 2) : Int) ≤ 0) by omega, ↓reduceDIte]
    have hnotz : (if h : allow = true then tar_checked_all_zero_span_p_typed (sparseBuf 512 fileHdrByte) off (↑(k + 2)) else false) = false := by
      rcases hall with rfl | hnz
      · rfl
      · cases allow
        · rfl
        · unfold tar_checked_all_zero_span_p_typed tar_checked_all_bytes_mode_loop_typed
          simp only [show ¬ ((↑(k + 2) : Int) ≤ 0) by omega, hg off (by omega) (by omega), ↓reduceDIte]
          have : tar_checked_byte_mode_ok_p_typed (fileHdrByte off.toNat) 0 = false := by
            unfold tar_checked_byte_mode_ok_p_typed; simp [hnz]
          simp [this]
    simp only [hnotz, Bool.false_eq_true, ↓reduceDIte]
    have hd0 := hdig 0 (by omega); simp only [Int.ofNat_zero, Int.add_zero] at hd0
    rw [parse_octal_loop_digit _ off (-1) (↑(k + 2)) (fileHdrByte off.toNat) (by omega)
          (hg off (by omega) (by omega)) hd0.1 hd0.2
          (by unfold tar_checked_max_fixnum_typed; simp only [Int.fdiv_eq_ediv]; omega)]
    simp only [show (-1 : Int) < 0 by omega, ↓reduceIte]
    rw [hdigN k (off + 1) (fileHdrByte off.toNat - 48) (↑(k + 2) - 1) 1
          (by omega) (by omega) (by omega) (by omega) (by omega) (by show fileHdrByte off.toNat - 48 < 8; omega) (by omega)
          (fun d hd => by
            have := hdig (d + 1) (by omega)
            rwa [show off + 1 + ↑d = off + ↑(d + 1) by omega])]
    have hfold : (List.range k).foldl (fun (a : Int) (d : Nat) => a * 8 + (fileHdrByte (off + 1 + (d : Int)).toNat - 48))
        (fileHdrByte off.toNat - 48) = v := by
      rw [← hv, list_range_succ_cons, List.foldl_cons, List.foldl_map]
      simp only [Int.ofNat_zero, Int.add_zero, Int.zero_mul, Int.zero_add]
      congr 1; funext a d; congr 3; omega
    rw [hfold, show off + 1 + ↑k = off + ↑(k + 1) by omega]
    simp only [show (↑(k + 2) : Int) - 1 - ↑k = 1 by omega]
    have hv0 : 0 ≤ v := by
      rw [← hv]
      have hge : ∀ (n : Nat) (acc : Int), 0 ≤ acc →
          (∀ d, d < n → 48 ≤ fileHdrByte (off + ↑d).toNat) →
          0 ≤ (List.range n).foldl (fun (a : Int) (d : Nat) => a * 8 + (fileHdrByte (off + (d : Int)).toNat - 48)) acc := by
        intro n; induction n with
        | zero => intro acc h _; simpa using h
        | succ m ih =>
          intro acc h hd
          rw [List.range_succ, List.foldl_append, List.foldl_cons, List.foldl_nil]
          have := ih acc h (fun d hdm => hd d (by omega))
          have := hd m (by omega); omega
      exact hge (k + 1) 0 (by omega) (fun d hd => (hdig d hd).1)
    rw [parse_octal_loop_term _ (off + ↑(k + 1)) v 1 0 (by omega)
          (by rw [hg (off + ↑(k + 1)) (by omega) (by omega), hterm]) hv0 (Or.inl rfl)]
    simp only [Int.reduceSub, all_bytes_mode_loop_zero, ↓reduceIte]
  have hoct148 : tar_checked_parse_octal_field_typed (sparseBuf 512 fileHdrByte) 148 8 false = 3807 := by
    unfold tar_checked_parse_octal_field_typed
    simp only [show ¬ ((8 : Int) ≤ 0) by omega, Bool.false_eq_true, ↓reduceDIte]
    rw [parse_octal_loop_digit _ 148 (-1) 8 48 (by omega) (by rw [hg 148 (by omega) (by omega)]; decide) (by omega) (by omega) (by decide)]
    simp only [Int.reduceAdd, Int.reduceSub, show (-1 : Int) < 0 by omega, ↓reduceIte]
    rw [hdigN 5 149 0 7 1 (by omega) (by omega) (by omega) (by omega) (by omega) (by decide) (by omega)
          (fun d hd => by
            have : d = 0 ∨ d = 1 ∨ d = 2 ∨ d = 3 ∨ d = 4 := by omega
            rcases this with rfl | rfl | rfl | rfl | rfl <;> decide)]
    rw [show ((List.range 5).foldl (fun (a : Int) (d : Nat) => a * 8 + (fileHdrByte (149 + (d : Int)).toNat - 48)) 0) = 3807 by decide,
        show (149 : Int) + ↑(5 : Nat) = 154 by rfl]
    simp only [show (7 : Int) - ↑(5 : Nat) = 2 by rfl]
    rw [parse_octal_loop_term _ 154 3807 2 0 (by omega) (by rw [hg 154 (by omega) (by omega)]; decide) (by omega) (Or.inl rfl)]
    simp only [show (154 : Int) + 1 = 155 by rfl, show (2 : Int) - 1 = 1 by rfl]
    rw [all_bytes_mode_loop_step _ 155 3 1 (by omega) (by rw [hg 155 (by omega) (by omega)]; decide)]
    simp only [show (155 : Int) + 1 = 156 by rfl, show (1 : Int) - 1 = 0 by rfl,
               all_bytes_mode_loop_zero, ↓reduceIte]
  have hoct100 : tar_checked_parse_octal_field_typed (sparseBuf 512 fileHdrByte) 100 8 false = 420 :=
    hoct_helper 100 6 false 420 (by omega) (by omega) (by omega) (Or.inl rfl)
      (fun d hd => by
        have : d = 0 ∨ d = 1 ∨ d = 2 ∨ d = 3 ∨ d = 4 ∨ d = 5 ∨ d = 6 := by omega
        rcases this with rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide) (by decide) (by decide)
  have hoct108 : tar_checked_parse_octal_field_typed (sparseBuf 512 fileHdrByte) 108 8 false = 0 :=
    hoct_helper 108 6 false 0 (by omega) (by omega) (by omega) (Or.inl rfl)
      (fun d hd => by
        have : d = 0 ∨ d = 1 ∨ d = 2 ∨ d = 3 ∨ d = 4 ∨ d = 5 ∨ d = 6 := by omega
        rcases this with rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide) (by decide) (by decide)
  have hoct116 : tar_checked_parse_octal_field_typed (sparseBuf 512 fileHdrByte) 116 8 false = 0 :=
    hoct_helper 116 6 false 0 (by omega) (by omega) (by omega) (Or.inl rfl)
      (fun d hd => by
        have : d = 0 ∨ d = 1 ∨ d = 2 ∨ d = 3 ∨ d = 4 ∨ d = 5 ∨ d = 6 := by omega
        rcases this with rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide) (by decide) (by decide)
  have hoct124 : tar_checked_parse_octal_field_typed (sparseBuf 512 fileHdrByte) 124 12 false = 1 :=
    hoct_helper 124 10 false 1 (by omega) (by omega) (by omega) (Or.inl rfl)
      (fun d hd => by
        have : d = 0 ∨ d = 1 ∨ d = 2 ∨ d = 3 ∨ d = 4 ∨ d = 5 ∨ d = 6 ∨ d = 7 ∨ d = 8 ∨ d = 9 ∨ d = 10 := by omega
        rcases this with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide) (by decide) (by decide)
  have hoct136 : tar_checked_parse_octal_field_typed (sparseBuf 512 fileHdrByte) 136 12 false = 0 :=
    hoct_helper 136 10 false 0 (by omega) (by omega) (by omega) (Or.inl rfl)
      (fun d hd => by
        have : d = 0 ∨ d = 1 ∨ d = 2 ∨ d = 3 ∨ d = 4 ∨ d = 5 ∨ d = 6 ∨ d = 7 ∨ d = 8 ∨ d = 9 ∨ d = 10 := by omega
        rcases this with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide) (by decide) (by decide)
  have hoct329 : tar_checked_parse_octal_field_typed (sparseBuf 512 fileHdrByte) 329 8 true = 0 :=
    hoct_helper 329 6 true 0 (by omega) (by omega) (by omega) (Or.inr (by decide))
      (fun d hd => by
        have : d = 0 ∨ d = 1 ∨ d = 2 ∨ d = 3 ∨ d = 4 ∨ d = 5 ∨ d = 6 := by omega
        rcases this with rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide) (by decide) (by decide)
  have hoct337 : tar_checked_parse_octal_field_typed (sparseBuf 512 fileHdrByte) 337 8 true = 0 :=
    hoct_helper 337 6 true 0 (by omega) (by omega) (by omega) (Or.inr (by decide))
      (fun d hd => by
        have : d = 0 ∨ d = 1 ∨ d = 2 ∨ d = 3 ∨ d = 4 ∨ d = 5 ∨ d = 6 := by omega
        rcases this with rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide) (by decide) (by decide)
  unfold tar_checked_validate_step_at_typed tar_checked_hdr_precheck_typed tar_checked_validate_hdr_core_typed
  dsimp only; simp only [Int.zero_add]
  rw [hmk, hsum, hoct148, hoct100, hoct108, hoct116, hoct124, hoct136, hoct329, hoct337]
  rw [hg 156 (by omega) (by omega)]
  decide

/-- Concrete witness for error `-14` (encoder rejections leave `dst` untouched, plus
    valid `tar-encode-hdr-check = 512`, `tar-encode-eof-check = 1024`, and `tar-encode-eof-into`
    on a 1024-byte zero buffer). -/
theorem witness_err_neg14_encoder_and_roundtrip :
    tar_checked_tar_encode_hdr_check_typed (strBytes "a") 0 1 [] 0 0 [] 0 0 2541 0 0 0 0 48 512 0 = -14 ∧
    tar_checked_tar_encode_hdr_check_typed (strBytes "../a") 0 4 [] 0 0 [] 0 0 420 0 0 0 0 48 512 0 = -14 ∧
    tar_checked_tar_encode_hdr_check_typed (strBytes "a") 0 1 [] 0 0 [] 0 0 420 0 0 0 0 48 100 0 = -14 ∧
    tar_checked_tar_encode_hdr_into_typed (strBytes "a") 0 1 [] 0 0 [] 0 0 2541 0 0 0 0 48 [9, 8, 7] 0 = [9, 8, 7] ∧
    tar_checked_tar_encode_eof_check_typed 512 0 = -14 ∧
    tar_checked_tar_encode_eof_into_typed [9, 8, 7] 0 = [9, 8, 7] ∧
    tar_checked_tar_encode_hdr_check_typed (strBytes "a") 0 1 [] 0 0 [] 0 0 420 0 0 0 0 48 512 0 = 512 ∧
    tar_checked_tar_encode_eof_check_typed 1024 0 = 1024 ∧
    tar_checked_tar_encode_eof_into_typed (List.replicate 1024 0) 0 = List.replicate 1024 0 := by
  have hsuid := (tar_mode_suid_sgid_sticky_forbidden 48 2541 0 false (Or.inr (by omega))).2.2.2
    (strBytes "a") [] [] 0 1 0 0 0 0 0 0 0 0 512 0
  have hsuid3 := (tar_mode_suid_sgid_sticky_forbidden 48 2541 0 false (Or.inr (by omega))).2.2.2
    (strBytes "a") [] [] 0 1 0 0 0 0 0 0 0 0 (aU8VecLenTyped [9, 8, 7]) 0
  have hts : tar_checked_tar_encode_hdr_check_typed (strBytes "../a") 0 4 [] 0 0 [] 0 0 420 0 0 0 0 48 512 0 = -14 := by
    have hps := (tar_path_safe_rejects_tar_slip (strBytes "../a") 0 4).2.2.2.2.2.2.1
      (by omega) (by decide) (by decide) (by decide)
    unfold tar_checked_tar_encode_hdr_check_typed tar_checked_entry_name_safe_p_typed
    simp only [hps, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
    decide
  have hok : tar_checked_tar_encode_hdr_check_typed (strBytes "a") 0 1 [] 0 0 [] 0 0 420 0 0 0 0 48 512 0 = 512 := by
    have hps : tar_checked_tar_path_safe_p_typed (strBytes "a") 0 1 = true := by
      unfold tar_checked_tar_path_safe_p_typed tar_checked_tar_link_safe_p_typed
      simp only [show (1 : Int) > 0 by omega, show (0 : Int) ≥ 0 by omega,
                 show (0 : Int) ≤ 1048576 by omega,
                 show tar_checked_check_span_typed (aU8VecLenTyped (strBytes "a")) 0 1 = true by decide,
                 ↓reduceDIte]
      rw [link_safe_loop_step _ 0 0 1 (by omega) 3 (by decide)]; simp only [Int.reduceAdd, Int.reduceSub, show ¬ ((3 : Int) < 0) by omega, ↓reduceIte]
      rw [link_safe_loop_zero]; decide
    unfold tar_checked_tar_encode_hdr_check_typed tar_checked_entry_name_safe_p_typed
    simp only [hps, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    decide
  have heof : tar_checked_tar_encode_eof_into_typed (List.replicate 1024 0) 0 = List.replicate 1024 0 := by
    unfold tar_checked_tar_encode_eof_into_typed tar_checked_tar_encode_eof_check_typed
    have hlen : aU8VecLenTyped (List.replicate 1024 0) = 1024 := by
      unfold aU8VecLenTyped; rw [List.length_replicate]; rfl
    rw [hlen]
    simp only [show tar_checked_check_span_typed 1024 0 1024 = true by decide,
               show ¬ ((1024 : Int) < 0) by omega, ↓reduceDIte]
    exact zero_fill_4_loop_replicate 256 1024 0 (by omega) (by omega)
  refine ⟨hsuid, hts, by unfold tar_checked_tar_encode_hdr_check_typed; decide,
          (tar_encoders_error_leave_dst_untouched (strBytes "a") [] [] [9, 8, 7]
            0 1 0 0 0 0 2541 0 0 0 0 48 0).1 (by rw [hsuid3]; omega),
          by decide,
          (tar_encoders_error_leave_dst_untouched [] [] [] [9, 8, 7]
            0 0 0 0 0 0 0 0 0 0 0 48 0).2.2 (Or.inr (by decide)) |>.2,
          hok, by decide, heof⟩

/-! ## Complete Axiom Audit (100% of Public Theorems) -/

#print axioms tar_flags_bounds_exact
#print axioms tar_meta_fail_clears_all_slots
#print axioms tar_validate_bad_flags_and_bounds_rejected
#print axioms tar_61bit_size_rounding_safe
#print axioms tar_mode_suid_sgid_sticky_forbidden
#print axioms tar_path_safe_rejects_tar_slip
#print axioms tar_symlink_hardlink_blocked_without_flag
#print axioms tar_forbidden_typeflag_devices_and_gnu_blocked
#print axioms tar_pax_forbidden_without_flag
#print axioms tar_pax_size_desync_and_oversize_rejected_neg9
#print axioms tar_index_entries_reuse_no_stale_rows
#print axioms tar_checksum_mismatch_rejected_neg4
#print axioms tar_encoders_error_leave_dst_untouched
#print axioms witness_valid_empty_and_multi_entry_index
#print axioms witness_safe_relative_symlink_with_flag
#print axioms witness_safe_pax_with_flag
#print axioms witness_err_neg1_invalid_args
#print axioms witness_err_neg2_truncated
#print axioms witness_err_neg3_bad_magic
#print axioms witness_err_neg4_bad_checksum
#print axioms witness_err_neg5_bad_octal_and_base256
#print axioms witness_err_neg6_devices_fifo_gnu
#print axioms witness_err_neg7_tar_slip_paths
#print axioms witness_err_neg8_symlink_escape
#print axioms witness_err_neg9_pax_violations
#print axioms witness_err_neg10_neg11_neg12_neg13_caps_pad_suid
#print axioms witness_err_neg10_max_entries
#print axioms witness_err_neg14_encoder_and_roundtrip

end TarCheckedProof
