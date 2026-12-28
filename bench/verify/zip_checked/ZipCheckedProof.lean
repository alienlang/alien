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
import AlienTypedPrelude
import AlienSimp
import ZipCheckedExtracted

namespace ZipCheckedProof
open AlienPrelude AlienTypedPrelude AlienSimp ZipCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Universal Core Structural Invariants (Flags, 61-Bit Fixnum, Meta Hygiene,
    Bad-Arg Rejection, Zip-Slip DFA, STORED Method Gate, Overflow-Free Ratio, EOCD/Janus,
    and Untouched-`dst` Checked Encoders) -/

private theorem put_i64_len (mt : List Int) (i v : Int) :
    aI64VecLenTyped (zip_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold zip_checked_put_i64_typed; split <;> simp only [alien_i64Len_set]

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 <= i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (zip_checked_put_i64_typed mt i v) i = v := by
  unfold zip_checked_put_i64_typed
  rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
  exact alien_i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 <= j) (hne : Not (j = i)) :
    aI64VecRefTyped (zip_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold zip_checked_put_i64_typed; split
  . rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact alien_i64Ref_set_ne mt i j v (by omega) hj hne
  . rfl

private theorem get_u8_range (buf : List Int) (i : Int) :
    0 <= zip_checked_get_u8_typed buf i /\ zip_checked_get_u8_typed buf i < 256 := by
  unfold zip_checked_get_u8_typed; split
  . have := alien_u8Ref_bounds buf i; omega
  . omega

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (zip_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold zip_checked_meta_write_typed; split <;> simp only [put_i64_len]

private theorem meta_write_slot (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int)
    (hge : 10 <= aI64VecLenTyped mt) :
    let out := zip_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9
    aI64VecRefTyped out 0 = s0 /\ aI64VecRefTyped out 1 = s1 /\
    aI64VecRefTyped out 2 = s2 /\ aI64VecRefTyped out 3 = s3 /\
    aI64VecRefTyped out 4 = s4 /\ aI64VecRefTyped out 5 = s5 /\
    aI64VecRefTyped out 6 = s6 /\ aI64VecRefTyped out 7 = s7 /\
    aI64VecRefTyped out 8 = s8 /\ aI64VecRefTyped out 9 = s9 := by
  dsimp only; unfold zip_checked_meta_write_typed; rw [dite_eq_right (by omega)]
  and_intros <;>
  . repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    apply put_i64_ref_same _ _ _ (by omega); repeat rw [put_i64_len]
    omega

/-- Universal Theorem 1: exact `zip-flags-valid?` (`0 <= flags <= 31`) and the five PKZIP policy flag
    bit constants (`1, 2, 4, 8, 16`). -/
theorem zip_flags_bounds_exact (flags : Int) :
    (zip_checked_zip_flags_valid_p_typed flags = true <-> 0 <= flags /\ flags <= 31) /\
    zip_checked_flag_allow_zip64_typed = 1 /\
    zip_checked_flag_allow_preamble_typed = 2 /\
    zip_checked_flag_allow_data_desc_typed = 4 /\
    zip_checked_flag_stored_only_typed = 8 /\
    zip_checked_flag_allow_symlinks_typed = 16 := by
  and_intros <;> first | rfl | simp only [zip_checked_zip_flags_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq]
#print axioms zip_flags_bounds_exact

/-- Universal Theorem 2: 61-bit fixnum safety: `add-bounded` rejects negative inputs and overflows with
    `-1` (else `a + b <= 2^60 - 1`); `read-u64-safe` rejects top byte `>= 16` with `-1`. -/
theorem zip_fixnum61_bounds_safe (a b : Int) (buf : List Int) (off : Int) :
    zip_checked_max_fixnum_typed = 1152921504606846975 /\
    ((a < 0 \/ b < 0 \/ a > zip_checked_max_fixnum_typed - b) ->
      zip_checked_add_bounded_typed a b = -1) /\
    (0 <= a -> 0 <= b -> a + b <= zip_checked_max_fixnum_typed ->
      zip_checked_add_bounded_typed a b = a + b /\
      0 <= zip_checked_add_bounded_typed a b /\
      zip_checked_add_bounded_typed a b <= zip_checked_max_fixnum_typed) /\
    (zip_checked_get_u8_typed buf (off + 7) >= 16 ->
      zip_checked_read_u64_safe_typed buf off = -1) /\
    (zip_checked_get_u8_typed buf (off + 7) < 16 ->
      0 <= zip_checked_read_u64_safe_typed buf off /\
      zip_checked_read_u64_safe_typed buf off <= zip_checked_max_fixnum_typed) := by
  have h0 := get_u8_range buf off; have h1 := get_u8_range buf (off + 1)
  have h2 := get_u8_range buf (off + 2); have h3 := get_u8_range buf (off + 3)
  have h4 := get_u8_range buf (off + 4); have h5 := get_u8_range buf (off + 5)
  have h6 := get_u8_range buf (off + 6); have h7 := get_u8_range buf (off + 7)
  refine And.intro rfl ?_
  unfold zip_checked_add_bounded_typed zip_checked_read_u64_safe_typed zip_checked_read_u32_typed
    zip_checked_max_fixnum_typed
  dsimp only; grind
#print axioms zip_fixnum61_bounds_safe

/-- Universal Theorem 3: undersized `mt` (`len < 10`) yields `rc = -1` and stays untouched; `meta-fail`
    preserves length and fully overwrites all 10 slots when `len >= 10`. -/
theorem zip_meta_fail_and_undersized_hygiene (mt : List Int) (err : Int) :
    (aI64VecLenTyped mt < 10 ->
      zip_checked_zip_meta_rc_typed mt = -1 /\
      zip_checked_meta_fail_typed mt err = mt) /\
    aI64VecLenTyped (zip_checked_meta_fail_typed mt err) = aI64VecLenTyped mt /\
    (10 <= aI64VecLenTyped mt ->
      zip_checked_zip_meta_rc_typed (zip_checked_meta_fail_typed mt err) = err /\
      aI64VecRefTyped (zip_checked_meta_fail_typed mt err) 0 = err /\
      forall i : Int, 1 <= i -> i < 10 ->
        aI64VecRefTyped (zip_checked_meta_fail_typed mt err) i = -1) := by
  have hlen : aI64VecLenTyped (zip_checked_meta_fail_typed mt err) = aI64VecLenTyped mt := by
    unfold zip_checked_meta_fail_typed; exact meta_write_len mt err _ _ _ _ _ _ _ _ _
  refine And.intro (fun hlt => ?_) (And.intro hlen (fun hge => ?_))
  . constructor <;> simp only [zip_checked_zip_meta_rc_typed, zip_checked_meta_fail_typed,
      zip_checked_meta_write_typed, hlt, reduceDIte]
  . unfold zip_checked_meta_fail_typed
    have hsl := meta_write_slot mt err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) hge
    refine And.intro ?_ (And.intro (meta_write_slot mt err _ _ _ _ _ _ _ _ _ hge).1 (fun i hi1 hi10 => ?_))
    . unfold zip_checked_zip_meta_rc_typed zip_checked_get_i64_typed
      rw [meta_write_len, dite_eq_right (by omega),
          dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
      exact (meta_write_slot mt err _ _ _ _ _ _ _ _ _ hge).1
    . have hc : i = 1 \/ i = 2 \/ i = 3 \/ i = 4 \/ i = 5 \/ i = 6 \/ i = 7 \/ i = 8 \/ i = 9 := by omega
      rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> simp only [hsl]
#print axioms zip_meta_fail_and_undersized_hygiene

/-- Universal Theorem 4: fail-closed `-1` for every invalid argument and undersized `mt` (`len < 10`)
    across `zip-validate-archive(-into)`, `zip-valid?`, and `zip-validate-entry-header-into`. -/
theorem zip_validate_bad_args_and_undersized_meta_rejected
    (buf : List Int) (start end_ flags max_entries max_total max_ratio : Int) (mt : List Int) :
    ((start < 0 \/ end_ < start \/ end_ > aU8VecLenTyped buf \/
      flags < 0 \/ flags > 31 \/
      max_entries < 1 \/ max_entries > 65536 \/
      max_total < 0 \/ max_total > zip_checked_max_fixnum_typed \/
      max_ratio < 0 \/ max_ratio > 1048576 \/
      aI64VecLenTyped mt < 10) ->
      zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio mt =
        zip_checked_meta_fail_typed mt (-1) /\
      zip_checked_zip_meta_rc_typed
        (zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio mt) = -1) /\
    ((start < 0 \/ end_ < start \/ end_ > aU8VecLenTyped buf \/
      flags < 0 \/ flags > 31 \/
      max_entries < 1 \/ max_entries > 65536 \/
      max_total < 0 \/ max_total > zip_checked_max_fixnum_typed \/
      max_ratio < 0 \/ max_ratio > 1048576) ->
      zip_checked_zip_validate_archive_typed buf start end_ flags max_entries max_total max_ratio = -1 /\
      zip_checked_zip_valid_p_typed buf start end_ flags max_entries max_total max_ratio = false) /\
    (forall cd_off cd_end cd_pos : Int,
      (start < 0 \/ end_ < start \/ end_ > aU8VecLenTyped buf \/
       flags < 0 \/ flags > 31 \/ max_ratio < 0 \/ max_ratio > 1048576 \/
       aI64VecLenTyped mt < 10 \/
       cd_off < 0 \/ cd_end < cd_off \/ cd_end > end_ - start \/
       cd_pos < cd_off \/ cd_pos > cd_end) ->
      zip_checked_zip_validate_entry_header_into_typed buf start end_ cd_off cd_end cd_pos flags max_ratio mt =
        zip_checked_meta_fail_typed mt (-1) /\
      zip_checked_zip_meta_rc_typed
        (zip_checked_zip_validate_entry_header_into_typed buf start end_ cd_off cd_end cd_pos flags max_ratio mt) =
            -1) := by
  have := alien_u8Len_nonneg buf
  have hrc : forall v : List Int, zip_checked_zip_meta_rc_typed (zip_checked_meta_fail_typed v (-1)) = -1 := by
    intro v; by_cases hlt : aI64VecLenTyped v < 10
    . have h := (zip_meta_fail_and_undersized_hygiene v (-1)).1 hlt; rw [h.2]; exact h.1
    . exact ((zip_meta_fail_and_undersized_hygiene v (-1)).2.2 (by omega)).1
  have h10 : aI64VecLenTyped zip_checked_zip_meta_new_typed = 10 := by decide
  refine And.intro (fun h => ?_) (And.intro (fun h => ?_) (fun cd_off cd_end cd_pos h => ?_))
  . suffices e : zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio mt =
        zip_checked_meta_fail_typed mt (-1) from And.intro e (by rw [e]; exact hrc mt)
    unfold zip_checked_zip_validate_archive_into_typed; dsimp only
    repeat' (first | omega | with_reducible rfl | (simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
        Bool.and_eq_false_iff, Bool.or_eq_false_iff, decide_eq_true_eq, decide_eq_false_iff_not, Decidable.not_not,
        Bool.true_and, Bool.false_and, Bool.false_eq_true, Bool.true_eq_false, Bool.not_true, Bool.not_false,
        Bool.and_true, Bool.and_false, true_and, false_and, or_false, eq_self_iff_true, not_true_eq_false,
        zip_checked_check_bounds_typed, zip_checked_zip_flags_valid_p_typed] at * <;> omega) | split)
  . suffices e : zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio
        zip_checked_zip_meta_new_typed = zip_checked_meta_fail_typed zip_checked_zip_meta_new_typed (-1) by
      simp only [zip_checked_zip_valid_p_typed, zip_checked_zip_validate_archive_typed, e, hrc]; decide
    unfold zip_checked_zip_validate_archive_into_typed; dsimp only
    repeat' (first | omega | with_reducible rfl | (simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
        Bool.and_eq_false_iff, Bool.or_eq_false_iff, decide_eq_true_eq, decide_eq_false_iff_not, Decidable.not_not,
        Bool.true_and, Bool.false_and, Bool.false_eq_true, Bool.true_eq_false, Bool.not_true, Bool.not_false,
        Bool.and_true, Bool.and_false, true_and, false_and, or_false, eq_self_iff_true, not_true_eq_false,
        zip_checked_check_bounds_typed, zip_checked_zip_flags_valid_p_typed, h10] at * <;> omega) | split)
  . suffices e : zip_checked_zip_validate_entry_header_into_typed buf start end_ cd_off cd_end cd_pos flags max_ratio
        mt =
        zip_checked_meta_fail_typed mt (-1) from And.intro e (by rw [e]; exact hrc mt)
    unfold zip_checked_zip_validate_entry_header_into_typed; dsimp only
    repeat' (first | omega | with_reducible rfl | (simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
        Bool.and_eq_false_iff, Bool.or_eq_false_iff, decide_eq_true_eq, decide_eq_false_iff_not, Decidable.not_not,
        Bool.true_and, Bool.false_and, Bool.false_eq_true, Bool.true_eq_false, Bool.not_true, Bool.not_false,
        Bool.and_true, Bool.and_false, true_and, false_and, or_false, eq_self_iff_true, not_true_eq_false,
        zip_checked_check_bounds_typed, zip_checked_zip_flags_valid_p_typed] at * <;> omega) | split)
#print axioms zip_validate_bad_args_and_undersized_meta_rejected

private theorem path_safe_loop_false_of_bad_byte (k : Nat) :
    forall (buf : List Int) (i st : Int) (j : Nat),
    j < k ->
    zip_checked_path_byte_bad_p_typed (zip_checked_get_u8_typed buf (i + (j : Int))) = true ->
    zip_checked_path_safe_loop_typed buf i st (k : Int) (by omega) = false := by
  induction k with
  | zero => intro _ _ _ j hj _; omega
  | succ m ih =>
    intro buf i st j hj hbad
    unfold zip_checked_path_safe_loop_typed
    simp only [show Not (((m + 1 : Nat) : Int) <= 0) by omega, reduceDIte]
    cases j with
    | zero =>
      simp only [Int.ofNat_zero, Int.add_zero] at hbad
      have hnst : zip_checked_path_next_st_typed (zip_checked_get_u8_typed buf i) st = -1 := by
        unfold zip_checked_path_next_st_typed; simp only [hbad, reduceDIte]
      rw [hnst]; simp only [show (-1 : Int) < 0 by omega, reduceDIte]
    | succ j' =>
      split
      . rfl
      . have hsub : ((m + 1 : Nat) : Int) - 1 = (m : Int) := by omega
        have hbad' : zip_checked_path_byte_bad_p_typed
            (zip_checked_get_u8_typed buf ((i + 1) + (j' : Int))) = true := by
          rwa [show (i + 1) + (j' : Int) = i + ((j' + 1 : Nat) : Int) by omega]
        simpa only [hsub] using ih buf (i + 1) _ j' (by omega) hbad'

private theorem path_safe_loop_false_of_dotdot_at (k : Nat) :
    forall (buf : List Int) (i st : Int) (j : Nat),
    j + 2 <= k ->
    (j = 0 /\ st = 0 \/ 0 < j /\ zip_checked_get_u8_typed buf (i + (j : Int) - 1) = 47) ->
    zip_checked_get_u8_typed buf (i + (j : Int)) = 46 ->
    zip_checked_get_u8_typed buf (i + (j : Int) + 1) = 46 ->
    (j + 2 = k \/ zip_checked_get_u8_typed buf (i + (j : Int) + 2) = 47) ->
    zip_checked_path_safe_loop_typed buf i st (k : Int) (by omega) = false := by
  induction k with
  | zero => intro _ _ _ _ hj _ _ _ _; omega
  | succ m ih =>
    intro buf i st j hj hseg hd1 hd2 hend
    cases j with
    | zero =>
      have hst0 : st = 0 := by omega
      subst hst0
      simp only [Int.ofNat_zero, Int.add_zero] at hd1 hd2 hend
      unfold zip_checked_path_safe_loop_typed
      simp only [show Not (((m + 1 : Nat) : Int) <= 0) by omega, reduceDIte]
      rw [hd1]
      have hst1 : zip_checked_path_next_st_typed 46 0 = 1 := by decide
      rw [hst1]
      simp only [show Not ((1 : Int) < 0) by omega, reduceDIte]
      have hm1 : 1 <= m := by omega
      have hsub1 : ((m + 1 : Nat) : Int) - 1 = (m : Int) := by omega
      simp only [hsub1]
      unfold zip_checked_path_safe_loop_typed
      simp only [show Not ((m : Int) <= 0) by omega, reduceDIte]
      rw [hd2]
      have hst2 : zip_checked_path_next_st_typed 46 1 = 2 := by decide
      rw [hst2]
      simp only [show Not ((2 : Int) < 0) by omega, reduceDIte]
      rcases hend with hlen | hslash
      . have hm1_eq : (m : Int) - 1 = 0 := by omega
        simp only [hm1_eq]
        unfold zip_checked_path_safe_loop_typed
        simp only [show (0 : Int) <= 0 by omega, reduceDIte]; decide
      . by_cases hm1' : m <= 1
        . have hm1_eq : (m : Int) - 1 = 0 := by omega
          simp only [hm1_eq]
          unfold zip_checked_path_safe_loop_typed
          simp only [show (0 : Int) <= 0 by omega, reduceDIte]; decide
        . unfold zip_checked_path_safe_loop_typed
          simp only [show Not ((m : Int) - 1 <= 0) by omega, reduceDIte]
          rw [show i + 1 + 1 = i + 2 by omega, hslash]
          have hbad : zip_checked_path_next_st_typed 47 2 = -1 := by decide
          rw [hbad]
          simp only [show (-1 : Int) < 0 by omega, reduceDIte]
    | succ j' =>
      unfold zip_checked_path_safe_loop_typed
      simp only [show Not (((m + 1 : Nat) : Int) <= 0) by omega, reduceDIte]
      split
      . rfl
      . rename_i hnst_ge
        have hsub : ((m + 1 : Nat) : Int) - 1 = (m : Int) := by omega
        simp only [hsub]
        apply ih buf (i + 1) _ j' (by omega)
        . cases j' with
          | zero =>
            left; refine And.intro rfl ?_
            rcases hseg with h | h
            . omega
            . have h47 := h.2; have hi47 : zip_checked_get_u8_typed buf i = 47 := by
                have heqi : i = i + ((0 + 1 : Nat) : Int) - 1 := by omega
                rw [heqi]; exact h47
              rw [hi47] at hnst_ge |-
              unfold zip_checked_path_next_st_typed at hnst_ge |-
              have h47nb : zip_checked_path_byte_bad_p_typed 47 = false := by decide
              simp only [h47nb, Bool.false_eq_true, reduceDIte] at hnst_ge |-
              by_cases hst3 : st = 3
              . simp only [hst3, reduceDIte]
              . simp only [hst3, reduceDIte] at hnst_ge; omega
          | succ j'' =>
            right; refine And.intro (by omega) ?_
            rcases hseg with h | h
            . omega
            . have h47 := h.2; rwa [show (i + 1) + ((j'' + 1 : Nat) : Int) - 1 = i + ((j'' + 1 + 1 : Nat) : Int) - 1
                  by omega]
        . rwa [show (i + 1) + (j' : Int) = i + ((j' + 1 : Nat) : Int) by omega]
        . rwa [show (i + 1) + (j' : Int) + 1 = i + ((j' + 1 : Nat) : Int) + 1 by omega]
        . rcases hend with hlen | hslash
          . left; omega
          . right; rwa [show (i + 1) + (j' : Int) + 2 = i + ((j' + 1 : Nat) : Int) + 2 by omega]

private theorem dite_false_left {c : Prop} [Decidable c] {b : Not c -> Bool} (h : forall hn, b hn = false) :
    (if hc : c then false else b hc) = false := by
  by_cases hc : c
  . simp only [hc, reduceDIte]
  . simp only [hc, reduceDIte]; exact h hc

/-- Universal Theorem 5 (CVE-2018-1002200 Zip-Slip): `zip-path-safe?` rejects empty/overlong/OOB paths,
    NUL/control/DEL/backslash/colon bytes, leading `/`, and `..` segments; `entry-name-safe?` rejects
    non-zero-size directory entries. -/
theorem zip_path_safe_rejects_zip_slip (buf : List Int) (pos plen : Int) :
    ((plen <= 0 \/ plen > 4096 \/ zip_checked_check_span_typed (aU8VecLenTyped buf) pos plen = false) ->
      zip_checked_zip_path_safe_p_typed buf pos plen = false) /\
    ((exists j : Int, 0 <= j /\ j < plen /\
      let b := zip_checked_get_u8_typed buf (pos + j)
      b < 32 \/ b = 127 \/ b = 92 \/ b = 58) ->
      zip_checked_zip_path_safe_p_typed buf pos plen = false) /\
    (zip_checked_get_u8_typed buf pos = 47 ->
      zip_checked_zip_path_safe_p_typed buf pos plen = false) /\
    (plen >= 2 ->
      zip_checked_get_u8_typed buf pos = 46 ->
      zip_checked_get_u8_typed buf (pos + 1) = 46 ->
      (plen = 2 \/ zip_checked_get_u8_typed buf (pos + 2) = 47) ->
      zip_checked_zip_path_safe_p_typed buf pos plen = false) /\
    (forall j : Int, 0 < j -> j + 2 <= plen ->
      zip_checked_get_u8_typed buf (pos + j - 1) = 47 ->
      zip_checked_get_u8_typed buf (pos + j) = 46 ->
      zip_checked_get_u8_typed buf (pos + j + 1) = 46 ->
      (j + 2 = plen \/ zip_checked_get_u8_typed buf (pos + j + 2) = 47) ->
      zip_checked_zip_path_safe_p_typed buf pos plen = false) /\
    (forall comp uncomp : Int,
      zip_checked_get_u8_typed buf (pos + (plen - 1)) = 47 ->
      (comp > 0 \/ uncomp > 0) ->
      zip_checked_entry_name_safe_p_typed buf pos plen comp uncomp = false) := by
  and_intros
  . intro hbad
    unfold zip_checked_zip_path_safe_p_typed
    have hcond :
        (if _h : plen <= 0 then true else if _h : plen > 4096 then true else
          !zip_checked_check_span_typed (aU8VecLenTyped buf) pos plen) = true := by
      by_cases h1 : plen <= 0
      . simp only [h1, reduceDIte]
      . simp only [h1, reduceDIte]
        by_cases h2 : plen > 4096
        . simp only [h2, reduceDIte]
        . simp only [h2, reduceDIte]
          have h3 : zip_checked_check_span_typed (aU8VecLenTyped buf) pos plen = false := by
            rcases hbad with h | h | h
            . omega
            . omega
            . exact h
          simp only [h3, Bool.not_false]
    simp only [hcond, reduceDIte]
  . intro hex; cases hex; rename_i j hj
    have hj0 := hj.1; have hjl := hj.2.1; have hb := hj.2.2
    dsimp only at hb
    unfold zip_checked_zip_path_safe_p_typed
    by_cases hpre : (if _h : plen <= 0 then true else if _h : plen > 4096 then true else
        !zip_checked_check_span_typed (aU8VecLenTyped buf) pos plen) = true
    . simp only [hpre, reduceDIte]
    . simp only [hpre, Bool.false_eq_true, reduceDIte]
      refine dite_false_left (fun _ => ?_)
      have hplen_pos : 0 < plen := by omega
      have hbadj : zip_checked_path_byte_bad_p_typed (zip_checked_get_u8_typed buf (pos + j)) = true := by
        unfold zip_checked_path_byte_bad_p_typed
        simp only [Bool.or_eq_true, decide_eq_true_eq]
        rcases hb with h | h | h | h
        . exact Or.inl (Or.inl (Or.inl h))
        . exact Or.inl (Or.inl (Or.inr h))
        . exact Or.inl (Or.inr h)
        . exact Or.inr h
      by_cases hdir : (if _h : plen > 1 then decide (zip_checked_get_u8_typed buf (pos + (plen - 1)) = 47) else false)
          = true
      . simp only [hdir, reduceDIte]
        have hlast47 : zip_checked_get_u8_typed buf (pos + (plen - 1)) = 47 := by
          by_cases hgt1 : plen > 1
          . simp only [hgt1, reduceDIte, decide_eq_true_eq] at hdir; exact hdir
          . simp only [hgt1, reduceDIte, Bool.false_eq_true] at hdir
        have hjlt : j < plen - 1 := by
          by_cases hjeq : j = plen - 1
          . rw [hjeq, hlast47] at hbadj; exact False.elim (Bool.noConfusion hbadj)
          . omega
        have hk : ((plen - 1).toNat : Int) = plen - 1 := by omega
        have hres := path_safe_loop_false_of_bad_byte (plen - 1).toNat buf pos 0 j.toNat (by omega)
          (by rwa [show pos + (j.toNat : Int) = pos + j by omega])
        simpa only [hk] using hres
      . simp only [hdir, Bool.false_eq_true, reduceDIte]
        have hk : (plen.toNat : Int) = plen := by omega
        have hres := path_safe_loop_false_of_bad_byte plen.toNat buf pos 0 j.toNat (by omega)
          (by rwa [show pos + (j.toNat : Int) = pos + j by omega])
        simpa only [hk] using hres
  . intro hlead
    unfold zip_checked_zip_path_safe_p_typed
    by_cases hpre : (if _h : plen <= 0 then true else if _h : plen > 4096 then true else
        !zip_checked_check_span_typed (aU8VecLenTyped buf) pos plen) = true
    . simp only [hpre, reduceDIte]
    . simp only [hpre, Bool.false_eq_true, reduceDIte]
      refine dite_false_left (fun _ => ?_)
      have hplen_pos : 0 < plen := by
        by_cases hle : plen <= 0
        . exfalso; apply hpre; simp only [hle, reduceDIte]
        . omega
      by_cases hdir : (if _h : plen > 1 then decide (zip_checked_get_u8_typed buf (pos + (plen - 1)) = 47) else false)
          = true
      . simp only [hdir, reduceDIte]
        have hgt1 : plen > 1 := by
          by_cases h : plen > 1
          . exact h
          . simp only [h, reduceDIte, Bool.false_eq_true] at hdir
        unfold zip_checked_path_safe_loop_typed
        simp only [show Not (plen - 1 <= 0) by omega, reduceDIte]
        rw [hlead]
        have hst : zip_checked_path_next_st_typed 47 0 = -1 := by decide
        rw [hst]; simp only [show (-1 : Int) < 0 by omega, reduceDIte]
      . simp only [hdir, Bool.false_eq_true, reduceDIte]
        unfold zip_checked_path_safe_loop_typed
        simp only [show Not (plen <= 0) by omega, reduceDIte]
        rw [hlead]
        have hst : zip_checked_path_next_st_typed 47 0 = -1 := by decide
        rw [hst]; simp only [show (-1 : Int) < 0 by omega, reduceDIte]
  . intro hge2 hd0 hd1 hend
    unfold zip_checked_zip_path_safe_p_typed
    by_cases hpre : (if _h : plen <= 0 then true else if _h : plen > 4096 then true else
        !zip_checked_check_span_typed (aU8VecLenTyped buf) pos plen) = true
    . simp only [hpre, reduceDIte]
    . simp only [hpre, Bool.false_eq_true, reduceDIte]
      refine dite_false_left (fun _ => ?_)
      by_cases hdir : (if _h : plen > 1 then decide (zip_checked_get_u8_typed buf (pos + (plen - 1)) = 47) else false)
          = true
      . simp only [hdir, reduceDIte]
        have hlast47 : zip_checked_get_u8_typed buf (pos + (plen - 1)) = 47 := by
          simp only [show plen > 1 by omega, reduceDIte, decide_eq_true_eq] at hdir; exact hdir
        have hgt2 : plen >= 3 := by
          by_cases hp2 : plen = 2
          . rw [hp2, show pos + (2 - 1) = pos + 1 by omega, hd1] at hlast47; omega
          . omega
        have hk : ((plen - 1).toNat : Int) = plen - 1 := by omega
        have hres := path_safe_loop_false_of_dotdot_at (plen - 1).toNat buf pos 0 0 (by omega)
          (Or.inl (And.intro rfl rfl))
          (by simp only [Int.ofNat_zero, Int.add_zero]; exact hd0)
          (by simp only [Int.ofNat_zero, Int.add_zero]; exact hd1)
          (by rcases hend with hp2 | h47
              . omega
              . right; simp only [Int.ofNat_zero, Int.add_zero]; exact h47)
        simpa only [hk] using hres
      . simp only [hdir, Bool.false_eq_true, reduceDIte]
        have hk : (plen.toNat : Int) = plen := by omega
        have hres := path_safe_loop_false_of_dotdot_at plen.toNat buf pos 0 0 (by omega)
          (Or.inl (And.intro rfl rfl))
          (by simp only [Int.ofNat_zero, Int.add_zero]; exact hd0)
          (by simp only [Int.ofNat_zero, Int.add_zero]; exact hd1)
          (by rcases hend with hp2 | h47
              . left; omega
              . right; simp only [Int.ofNat_zero, Int.add_zero]; exact h47)
        simpa only [hk] using hres
  . intro j hj0 hj2 hprev hd0 hd1 hend
    unfold zip_checked_zip_path_safe_p_typed
    by_cases hpre : (if _h : plen <= 0 then true else if _h : plen > 4096 then true else
        !zip_checked_check_span_typed (aU8VecLenTyped buf) pos plen) = true
    . simp only [hpre, reduceDIte]
    . simp only [hpre, Bool.false_eq_true, reduceDIte]
      refine dite_false_left (fun _ => ?_)
      by_cases hdir : (if _h : plen > 1 then decide (zip_checked_get_u8_typed buf (pos + (plen - 1)) = 47) else false)
          = true
      . simp only [hdir, reduceDIte]
        have hlast47 : zip_checked_get_u8_typed buf (pos + (plen - 1)) = 47 := by
          simp only [show plen > 1 by omega, reduceDIte, decide_eq_true_eq] at hdir; exact hdir
        have hjlt : j + 2 <= plen - 1 := by
          by_cases hjeq : j + 1 = plen - 1
          . rw [<- hjeq, show pos + (j + 1) = pos + j + 1 by omega, hd1] at hlast47; omega
          . omega
        have hk : ((plen - 1).toNat : Int) = plen - 1 := by omega
        have hres := path_safe_loop_false_of_dotdot_at (plen - 1).toNat buf pos 0 j.toNat (by omega)
          (Or.inr (And.intro (by omega) (by rwa [show pos + (j.toNat : Int) - 1 = pos + j - 1 by omega])))
          (by rwa [show pos + (j.toNat : Int) = pos + j by omega])
          (by rwa [show pos + (j.toNat : Int) + 1 = pos + j + 1 by omega])
          (by rcases hend with hlen | h47
              . omega
              . by_cases heq : j + 2 = plen - 1
                . left; omega
                . right; rwa [show pos + (j.toNat : Int) + 2 = pos + j + 2 by omega])
        simpa only [hk] using hres
      . simp only [hdir, Bool.false_eq_true, reduceDIte]
        have hk : (plen.toNat : Int) = plen := by omega
        have hres := path_safe_loop_false_of_dotdot_at plen.toNat buf pos 0 j.toNat (by omega)
          (Or.inr (And.intro (by omega) (by rwa [show pos + (j.toNat : Int) - 1 = pos + j - 1 by omega])))
          (by rwa [show pos + (j.toNat : Int) = pos + j by omega])
          (by rwa [show pos + (j.toNat : Int) + 1 = pos + j + 1 by omega])
          (by rcases hend with hlen | h47
              . left; omega
              . right; rwa [show pos + (j.toNat : Int) + 2 = pos + j + 2 by omega])
        simpa only [hk] using hres
  . intro comp uncomp hslash hnz
    unfold zip_checked_entry_name_safe_p_typed
    split
    . rfl
    . have hcond :
          ((decide (zip_checked_get_u8_typed buf (pos + (plen - 1)) = 47)) &&
           ((decide (comp > 0)) || (decide (uncomp > 0)))) = true := by
        rw [hslash]
        simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
        exact And.intro trivial hnz
      simp only [hcond, reduceDIte]
#print axioms zip_path_safe_rejects_zip_slip

private def strBytes (s : String) : List Int :=
  s.toList.map (fun c => (c.toNat : Int))

/-- What follows `COM` or `LPT` in a device name: a digit, or a superscript 1, 2 or 3 in UTF-8. -/
def windowsPortTails : List (List Int) :=
  (List.range 10).map (fun (d : Nat) => [48 + (d : Int)]) ++ [[194, 185], [194, 178], [194, 179]]

/-- Every Windows device name in lowercase bytes. -/
def windowsDeviceStems : List (List Int) :=
  ["con", "prn", "aux", "nul", "conin$", "conout$", "clock$"].map strBytes ++
  windowsPortTails.map (fun t => strBytes "com" ++ t) ++ windowsPortTails.map (fun t => strBytes "lpt" ++ t)

/-- ASCII lowercase of one byte. -/
def asciiLower (b : Int) : Int := if 65 <= b /\ b <= 90 then b + 32 else b

/-- Packed key that `path-device-loop` holds after reading the stem bytes `w`. -/
def deviceStemKey (key : Int) (w : List Int) : Int :=
  w.foldl (fun k b => zip_checked_device_key_step_typed b k false) key

/-- Spaces do not end a device stem: only the next `.`, `/` or the end of the name does. -/
private theorem device_loop_true_of_spaces (s : Nat) :
    forall (buf : List Int) (i key rem : Int) (gap : Bool) (h : rem >= 0),
    zip_checked_device_key_p_typed key = true ->
    (forall m : Nat, m < s -> zip_checked_get_u8_typed buf (i + (m : Int)) = 32) ->
    (s : Int) <= rem ->
    ((s : Int) = rem \/ zip_checked_get_u8_typed buf (i + (s : Int)) = 46 \/
      zip_checked_get_u8_typed buf (i + (s : Int)) = 47) ->
    zip_checked_path_device_loop_typed buf i key gap rem h = true := by
  induction s with
  | zero =>
    intro buf i key rem gap h hkey _ _ hend
    unfold zip_checked_path_device_loop_typed
    by_cases hr : rem <= 0
    . simp only [hr, reduceDIte]; exact hkey
    . simp only [Int.ofNat_zero, Int.add_zero] at hend
      have hb : zip_checked_get_u8_typed buf i = 46 \/ zip_checked_get_u8_typed buf i = 47 := by
        rcases hend with h0 | h0
        . omega
        . exact h0
      rcases hb with h0 | h0 <;> simp only [hr, h0, hkey, decide_true, Bool.true_or, Bool.or_true, reduceDIte]
  | succ m ih =>
    intro buf i key rem gap h hkey hsp hle hend
    unfold zip_checked_path_device_loop_typed
    have h32 : zip_checked_get_u8_typed buf i = 32 := by
      have h0 := hsp 0 (by omega)
      simpa only [Int.ofNat_zero, Int.add_zero] using h0
    simp only [show Not (rem <= 0) by omega, reduceDIte, h32]
    simp only [show Not ((32 : Int) = 47) by omega, show Not ((32 : Int) = 46) by omega, decide_false, Bool.or_false,
      Bool.false_eq_true, reduceDIte]
    apply ih buf (i + 1) key (rem - 1) true (by omega) hkey
    . intro q hq
      rw [show i + 1 + (q : Int) = i + ((q + 1 : Nat) : Int) by omega]
      exact hsp (q + 1) (by omega)
    . omega
    . rw [show i + 1 + (m : Int) = i + ((m + 1 : Nat) : Int) by omega]
      rcases hend with h0 | h0
      . left; omega
      . right; exact h0

private theorem dite_true_or (c : Bool) {b : Bool} (h : b = true) : (if _h : c = true then true else b) = true := by
  cases c
  . exact h
  . rfl

/-- Reading stem bytes `w` from key `key` leaves `path-device-loop` at key `deviceStemKey key w`. -/
private theorem device_loop_true_of_stem (w : List Int) :
    forall (buf : List Int) (i key rem : Int) (h : rem >= 0) (hle : (w.length : Int) <= rem),
    (forall x, List.Mem x w -> x != 32 /\ x != 46 /\ x != 47) ->
    (forall (m : Nat) (hm : m < w.length), zip_checked_get_u8_typed buf (i + (m : Int)) = w[m]) ->
    zip_checked_path_device_loop_typed buf (i + (w.length : Int)) (deviceStemKey key w) false
      (rem - (w.length : Int)) (by omega) = true ->
    zip_checked_path_device_loop_typed buf i key false rem h = true := by
  induction w with
  | nil =>
    intro buf i key rem h hle _ _ hloop
    simpa only [List.length_nil, Int.ofNat_zero, Int.add_zero, Int.sub_zero, deviceStemKey, List.foldl_nil] using hloop
  | cons a w ih =>
    intro buf i key rem h hle hsep hw hloop
    have ha : zip_checked_get_u8_typed buf i = a := by
      have h0 := hw 0 (by simp only [List.length_cons]; omega)
      simpa only [Int.ofNat_zero, Int.add_zero, List.getElem_cons_zero] using h0
    have hs := hsep a (List.Mem.head w)
    simp only [bne_iff_ne, ne_eq] at hs
    simp only [List.length_cons] at hle hloop
    unfold zip_checked_path_device_loop_typed
    simp only [show Not (rem <= 0) by omega, reduceDIte, ha, hs.1, hs.2.1, hs.2.2, decide_false, Bool.or_false,
      Bool.false_eq_true]
    refine dite_true_or _ ?_
    apply ih buf (i + 1) (zip_checked_device_key_step_typed a key false) (rem - 1) (by omega) (by omega)
    . intro x hx; exact hsep x (List.Mem.tail a hx)
    . intro m hm
      have h0 := hw (m + 1) (by simp only [List.length_cons]; omega)
      rw [show i + 1 + (m : Int) = i + ((m + 1 : Nat) : Int) by omega]
      simpa only [List.getElem_cons_succ] using h0
    . have e1 : i + 1 + (w.length : Int) = i + ((w.length + 1 : Nat) : Int) := by omega
      have e2 : rem - 1 - (w.length : Int) = rem - ((w.length + 1 : Nat) : Int) := by omega
      simp only [e1, e2]
      exact hloop

/-- A device found from the component after the `/` at offset `j` is found from any earlier state. -/
private theorem device_loop_true_of_later (j : Nat) :
    forall (buf : List Int) (i key rem : Int) (gap : Bool) (h : rem >= 0) (hj : (j : Int) < rem),
    zip_checked_get_u8_typed buf (i + (j : Int)) = 47 ->
    zip_checked_path_device_loop_typed buf (i + (j : Int) + 1) 0 false (rem - (j : Int) - 1) (by omega) = true ->
    zip_checked_path_device_loop_typed buf i key gap rem h = true := by
  induction j with
  | zero =>
    intro buf i key rem gap h hj h47 hloop
    simp only [Int.ofNat_zero, Int.add_zero, Int.sub_zero] at h47 hloop
    unfold zip_checked_path_device_loop_typed
    simp only [show Not (rem <= 0) by omega, reduceDIte, h47, hloop]
    repeat' (first | rfl | split)
  | succ m ih =>
    intro buf i key rem gap h hj h47 hloop
    have next : forall (key' : Int) (gap' : Bool),
        zip_checked_path_device_loop_typed buf (i + 1) key' gap' (rem - 1) (by omega) = true := by
      intro key' gap'
      apply ih buf (i + 1) key' (rem - 1) gap' (by omega) (by omega)
      . rw [show i + 1 + (m : Int) = i + ((m + 1 : Nat) : Int) by omega]; exact h47
      . have e1 : i + 1 + (m : Int) + 1 = i + ((m + 1 : Nat) : Int) + 1 := by omega
        have e2 : rem - 1 - (m : Int) - 1 = rem - ((m + 1 : Nat) : Int) - 1 := by omega
        simp only [e1, e2]
        exact hloop
    unfold zip_checked_path_device_loop_typed
    simp only [show Not (rem <= 0) by omega, reduceDIte, next]
    split <;> simp only [dite_eq_ite, ite_self]

private theorem device_key_step_lower (b k : Int) :
    zip_checked_device_key_step_typed (asciiLower b) k false = zip_checked_device_key_step_typed b k false := by
  unfold zip_checked_device_key_step_typed asciiLower
  by_cases h : 65 <= b /\ b <= 90
  . simp only [h, and_self, reduceIte, ge_iff_le, decide_true, Bool.and_self, reduceDIte,
      show Not (b + 32 <= 90) by omega, decide_false, Bool.and_false, Bool.false_eq_true]
  . simp only [h, reduceIte]

/-- The key of a stem does not depend on its letter case. -/
private theorem device_stem_key_lower (w : List Int) :
    forall k : Int, deviceStemKey k (w.map asciiLower) = deviceStemKey k w := by
  induction w with
  | nil => intro k; rfl
  | cons a w ih =>
    intro k
    simp only [deviceStemKey, List.map_cons, List.foldl_cons, device_key_step_lower]
    exact ih _

/-- Universal Theorem 5b (every device name is known): `device-key?` accepts the packed key of every name in
    `windowsDeviceStems` in any letter case, so the proof fails as soon as the code drops one of them. -/
theorem zip_device_key_covers_every_windows_name (w : List Int)
    (hdev : List.Mem (w.map asciiLower) windowsDeviceStems) :
    zip_checked_device_key_p_typed (deviceStemKey 0 w) = true := by
  have hall : windowsDeviceStems.all (fun s => zip_checked_device_key_p_typed (deviceStemKey 0 s)) = true := by
    decide +kernel
  rw [<- device_stem_key_lower w 0]
  exact List.all_eq_true.mp hall _ hdev
#print axioms zip_device_key_covers_every_windows_name

/-- No device name holds a space, a `.` or a `/`. -/
private theorem device_stem_no_separator (w : List Int) (hdev : List.Mem (w.map asciiLower) windowsDeviceStems) :
    forall x, List.Mem x w -> x != 32 /\ x != 46 /\ x != 47 := by
  have hall : windowsDeviceStems.all (fun s => s.all (fun b => b != 32 && b != 46 && b != 47)) = true := by
    decide +kernel
  intro x hx
  have hb := List.all_eq_true.mp (List.all_eq_true.mp hall _ hdev) _ (List.mem_map_of_mem (f := asciiLower) hx)
  have hfix : forall c : Int, c = 32 \/ c = 46 \/ c = 47 -> asciiLower c = c := by
    intro c hc; unfold asciiLower; rw [ite_eq_right (by omega)]
  simp only [Bool.and_eq_true, bne_iff_ne, ne_eq] at hb |-
  refine And.intro ?_ (And.intro ?_ ?_) <;> intro h <;> rw [hfix x (by omega)] at hb <;> omega

/-- A device in the component at offset `j` makes `zip-path-safe?` reject the path. -/
private theorem path_safe_false_of_component (buf : List Int) (pos plen : Int) (j : Nat) (hj : (j : Int) <= plen)
    (h : plen - (j : Int) >= 0) (hstart : j = 0 \/ zip_checked_get_u8_typed buf (pos + (j : Int) - 1) = 47)
    (hcomp : zip_checked_path_device_loop_typed buf (pos + (j : Int)) 0 false (plen - (j : Int)) h = true) :
    zip_checked_zip_path_safe_p_typed buf pos plen = false := by
  have hloop : zip_checked_path_device_loop_typed buf pos 0 false plen (by omega) = true := by
    cases j with
    | zero => simpa only [Int.ofNat_zero, Int.add_zero, Int.sub_zero] using hcomp
    | succ q =>
      have h47 : zip_checked_get_u8_typed buf (pos + ((q + 1 : Nat) : Int) - 1) = 47 := by
        rcases hstart with h0 | h0
        . omega
        . exact h0
      apply device_loop_true_of_later q buf pos 0 plen false (by omega) (by omega)
      . rw [show pos + (q : Int) = pos + ((q + 1 : Nat) : Int) - 1 by omega]; exact h47
      . have e1 : pos + (q : Int) + 1 = pos + ((q + 1 : Nat) : Int) := by omega
        have e2 : plen - (q : Int) - 1 = plen - ((q + 1 : Nat) : Int) := by omega
        simp only [e1, e2]
        exact hcomp
  unfold zip_checked_zip_path_safe_p_typed
  by_cases hpre : (if _h : plen <= 0 then true else if _h : plen > 4096 then true else
      !zip_checked_check_span_typed (aU8VecLenTyped buf) pos plen) = true
  . simp only [hpre, reduceDIte]
  . simp only [hpre, Bool.false_eq_true, reduceDIte, hloop]

/-- Universal Theorem 5c (Windows device names): `zip-path-safe?` rejects every path with a component whose stem `w`
    is a Windows device name in any letter case, for any component offset `j` and number `s` of trailing spaces,
    whether the stem ends at the end of the path, at a `/`, or at the `.` of an extension. -/
theorem zip_path_safe_rejects_windows_device (buf : List Int) (pos plen : Int) (j s : Nat) (w : List Int)
    (hdev : List.Mem (w.map asciiLower) windowsDeviceStems)
    (hstart : j = 0 \/ zip_checked_get_u8_typed buf (pos + (j : Int) - 1) = 47)
    (hw : forall (m : Nat) (hm : m < w.length), zip_checked_get_u8_typed buf (pos + (j : Int) + (m : Int)) = w[m])
    (hsp : forall m : Nat, m < s ->
      zip_checked_get_u8_typed buf (pos + (j : Int) + (w.length : Int) + (m : Int)) = 32)
    (hlen : (j : Int) + (w.length : Int) + (s : Int) <= plen)
    (hend : (j : Int) + (w.length : Int) + (s : Int) = plen \/
      zip_checked_get_u8_typed buf (pos + (j : Int) + (w.length : Int) + (s : Int)) = 46 \/
      zip_checked_get_u8_typed buf (pos + (j : Int) + (w.length : Int) + (s : Int)) = 47) :
    zip_checked_zip_path_safe_p_typed buf pos plen = false := by
  have hkey := zip_device_key_covers_every_windows_name w hdev
  have hsep := device_stem_no_separator w hdev
  have hcomp : zip_checked_path_device_loop_typed buf (pos + (j : Int)) 0 false (plen - (j : Int)) (by omega) = true := by
    apply device_loop_true_of_stem w buf (pos + (j : Int)) 0 (plen - (j : Int)) (by omega) (by omega) hsep hw
    apply device_loop_true_of_spaces s buf _ _ _ false (by omega) hkey hsp (by omega)
    rcases hend with h0 | h0
    . left; omega
    . right; exact h0
  exact path_safe_false_of_component buf pos plen j (by omega) (by omega) hstart hcomp
#print axioms zip_path_safe_rejects_windows_device

/-- UTF-8 bytes of the scalar value `c` (RFC 3629, section 3). -/
def utf8Char (c : Nat) : List Int :=
  if c < 128 then [(c : Int)]
  else if c < 2048 then [192 + (c : Int) / 64, 128 + (c : Int) % 64]
  else if c < 65536 then [224 + (c : Int) / 4096, 128 + (c : Int) / 64 % 64, 128 + (c : Int) % 64]
  else [240 + (c : Int) / 262144, 128 + (c : Int) / 4096 % 64, 128 + (c : Int) / 64 % 64, 128 + (c : Int) % 64]

/-- `w` is valid UTF-8: the bytes of some scalar values, which are at most U+10FFFF and not surrogates. -/
def IsUtf8 (w : List Int) : Prop :=
  Exists (fun cs : List Nat =>
    (forall c, List.Mem c cs -> c < 55296 \/ (57344 <= c /\ c < 1114112)) /\ w = cs.flatMap utf8Char)

/-- Whether `utf8-next-st` reads all of `w` from state `st` and ends between characters. -/
private def utf8Run (st : Int) : List Int -> Bool
  | [] => decide (st = 0)
  | b :: w => if zip_checked_utf8_next_st_typed b st < 0 then false else utf8Run (zip_checked_utf8_next_st_typed b st) w

private theorem utf8_run_cons {b st n : Int} (w : List Int) (h : zip_checked_utf8_next_st_typed b st = n) (hn : 0 <= n) :
    utf8Run st (b :: w) = utf8Run n w := by
  simp only [utf8Run, h, show Not (n < 0) by omega, reduceIte]

/-- Rows `(st, lo, hi, n)`: in state `st` the next byte must be from `lo` to `hi`, and then the state is `n`. -/
private def utf8More : List (Prod Int (Prod Int (Prod Int Int))) :=
  [(1, 128, 191, 0), (2, 128, 191, 1), (3, 128, 191, 2), (4, 160, 191, 1),
   (5, 128, 159, 1), (6, 144, 191, 2), (7, 128, 143, 2)]

/-- `utf8-next-st` is the UTF-8 grammar of RFC 3629, section 4: which first bytes there are, how many bytes follow, and
    which second bytes `E0`, `ED`, `F0` and `F4` allow. -/
theorem zip_utf8_next_st_exact (b : Int) :
    ((b < 128 -> zip_checked_utf8_next_st_typed b 0 = 0) /\
     (194 <= b -> b < 224 -> zip_checked_utf8_next_st_typed b 0 = 1) /\
     (b = 224 -> zip_checked_utf8_next_st_typed b 0 = 4) /\
     (b = 237 -> zip_checked_utf8_next_st_typed b 0 = 5) /\
     (224 < b -> b < 240 -> Not (b = 237) -> zip_checked_utf8_next_st_typed b 0 = 2) /\
     (b = 240 -> zip_checked_utf8_next_st_typed b 0 = 6) /\
     (240 < b -> b < 244 -> zip_checked_utf8_next_st_typed b 0 = 3) /\
     (b = 244 -> zip_checked_utf8_next_st_typed b 0 = 7) /\
     (128 <= b -> b < 194 -> zip_checked_utf8_next_st_typed b 0 = -1) /\
     (244 < b -> zip_checked_utf8_next_st_typed b 0 = -1)) /\
    (forall st lo hi n : Int, utf8More.elem (st, lo, hi, n) = true ->
      zip_checked_utf8_next_st_typed b st = if lo <= b /\ b <= hi then n else -1) := by
  constructor
  . unfold zip_checked_utf8_next_st_typed
    simp only [reduceDIte]
    refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_
      (And.intro ?_ (And.intro ?_ ?_)))))))) <;> intros <;> (repeat' split) <;> omega
  . intro st lo hi n h
    have h' := List.mem_of_elem_eq_true h
    simp only [utf8More, List.mem_cons, List.not_mem_nil, or_false] at h'
    rcases h' with h' | h' | h' | h' | h' | h' | h' <;>
      (cases h'; unfold zip_checked_utf8_next_st_typed
       simp only [reduceDIte, Int.reduceEq, decide_true, decide_false, Bool.or_false, Bool.or_true, Bool.false_eq_true]
       repeat' split
       all_goals first | rfl | omega)
#print axioms zip_utf8_next_st_exact

private theorem utf8_run_more {b : Int} (w : List Int) (st lo hi n : Int)
    (h : utf8More.elem (st, lo, hi, n) = true) (hn : 0 <= n) (h1 : lo <= b) (h2 : b <= hi) :
    utf8Run st (b :: w) = utf8Run n w := by
  apply utf8_run_cons w _ hn
  rw [(zip_utf8_next_st_exact b).2 st lo hi n h, ite_eq_left (And.intro h1 h2)]

/-- Reading the bytes of one scalar value returns to state 0. -/
private theorem utf8_run_char (c : Nat) (w : List Int) (hc : c < 55296 \/ (57344 <= c /\ c < 1114112)) :
    utf8Run 0 (utf8Char c ++ w) = utf8Run 0 w := by
  have cont : forall (b : Int) (v : List Int), 128 <= b -> b <= 191 -> utf8Run 1 (b :: v) = utf8Run 0 v :=
    fun b v => utf8_run_more v 1 128 191 0 (by decide) (by decide)
  have cont2 : forall (b : Int) (v : List Int), 128 <= b -> b <= 191 -> utf8Run 2 (b :: v) = utf8Run 1 v :=
    fun b v => utf8_run_more v 2 128 191 1 (by decide) (by decide)
  unfold utf8Char
  by_cases h1 : c < 128
  . simp only [h1, reduceIte, List.cons_append, List.nil_append]
    exact utf8_run_cons w ((zip_utf8_next_st_exact c).1.1 (by omega)) (by decide)
  by_cases h2 : c < 2048
  . simp only [h1, h2, reduceIte, List.cons_append, List.nil_append]
    rw [utf8_run_cons _ ((zip_utf8_next_st_exact _).1.2.1 (by omega) (by omega)) (by decide), cont _ _ (by omega) (by omega)]
  by_cases h3 : c < 65536
  . simp only [h1, h2, h3, reduceIte, List.cons_append, List.nil_append]
    generalize ha : (224 : Int) + (c : Int) / 4096 = a
    generalize hb : (128 : Int) + (c : Int) / 64 % 64 = b
    have two : forall v, utf8Run 0 (a :: b :: v) = utf8Run 1 v := by
      intro v
      by_cases e1 : a = 224
      . rw [utf8_run_cons _ ((zip_utf8_next_st_exact a).1.2.2.1 e1) (by decide)]
        exact utf8_run_more v 4 160 191 1 (by decide) (by decide) (by omega) (by omega)
      by_cases e2 : a = 237
      . rw [utf8_run_cons _ ((zip_utf8_next_st_exact a).1.2.2.2.1 e2) (by decide)]
        exact utf8_run_more v 5 128 159 1 (by decide) (by decide) (by omega) (by omega)
      . rw [utf8_run_cons _ ((zip_utf8_next_st_exact a).1.2.2.2.2.1 (by omega) (by omega) e2) (by decide)]
        exact cont2 b v (by omega) (by omega)
    rw [two, cont _ _ (by omega) (by omega)]
  . simp only [h1, h2, h3, reduceIte, List.cons_append, List.nil_append]
    generalize ha : (240 : Int) + (c : Int) / 262144 = a
    generalize hb : (128 : Int) + (c : Int) / 4096 % 64 = b
    have two : forall v, utf8Run 0 (a :: b :: v) = utf8Run 2 v := by
      intro v
      by_cases e1 : a = 240
      . rw [utf8_run_cons _ ((zip_utf8_next_st_exact a).1.2.2.2.2.2.1 e1) (by decide)]
        exact utf8_run_more v 6 144 191 2 (by decide) (by decide) (by omega) (by omega)
      by_cases e2 : a = 244
      . rw [utf8_run_cons _ ((zip_utf8_next_st_exact a).1.2.2.2.2.2.2.2.1 e2) (by decide)]
        exact utf8_run_more v 7 128 143 2 (by decide) (by decide) (by omega) (by omega)
      . rw [utf8_run_cons _ ((zip_utf8_next_st_exact a).1.2.2.2.2.2.2.1 (by omega) (by omega)) (by decide)]
        exact utf8_run_more v 3 128 191 2 (by decide) (by decide) (by omega) (by omega)
    rw [two, cont2 _ _ (by omega) (by omega), cont _ _ (by omega) (by omega)]

/-- Valid UTF-8 is read to the end. -/
private theorem utf8_run_of_valid (cs : List Nat) (hcs : forall c, List.Mem c cs -> c < 55296 \/ (57344 <= c /\ c < 1114112)) :
    utf8Run 0 (cs.flatMap utf8Char) = true := by
  induction cs with
  | nil => rfl
  | cons c cs ih =>
    rw [List.flatMap_cons, utf8_run_char c _ (hcs c (List.Mem.head cs))]
    exact ih (fun x hx => hcs x (List.Mem.tail c hx))

/-- A state from 1 to 7 needs a next byte in its range. -/
private theorem utf8_run_need (w : List Int) (st lo hi n : Int)
    (h : utf8More.elem (st, lo, hi, n) = true) (hst : Not (st = 0)) (hrun : utf8Run st w = true) :
    Exists (fun b : Int => Exists (fun v : List Int => w = b :: v /\ lo <= b /\ b <= hi /\ utf8Run n v = true)) := by
  cases w with
  | nil => simp only [utf8Run, hst, decide_false, Bool.false_eq_true] at hrun
  | cons b v =>
    simp only [utf8Run, (zip_utf8_next_st_exact b).2 st lo hi n h] at hrun
    by_cases hb : lo <= b /\ b <= hi
    . refine Exists.intro b (Exists.intro v (And.intro rfl (And.intro hb.1 (And.intro hb.2 ?_))))
      simp only [hb, and_self, reduceIte] at hrun
      by_cases hn : n < 0
      . simp only [hn, reduceIte, Bool.false_eq_true] at hrun
      . simpa only [hn, reduceIte] using hrun
    . simp only [hb, reduceIte, show (-1 : Int) < 0 by decide, Bool.false_eq_true] at hrun

/-- What is read to the end is valid UTF-8. -/
private theorem utf8_valid_of_run (n : Nat) :
    forall w : List Int, w.length <= n -> (forall x, List.Mem x w -> 0 <= x) -> utf8Run 0 w = true -> IsUtf8 w := by
  induction n with
  | zero =>
    intro w hn _ _
    have : w = [] := List.eq_nil_of_length_eq_zero (by omega)
    subst this
    exact Exists.intro [] (And.intro (fun c hc => nomatch hc) rfl)
  | succ n ih =>
    intro w hn hpos hrun
    have add : forall (c : Nat) (v : List Int), (c < 55296 \/ (57344 <= c /\ c < 1114112)) -> w = utf8Char c ++ v ->
        v.length <= n -> utf8Run 0 v = true -> IsUtf8 w := by
      intro c v hc hw hv hr
      refine Exists.elim (ih v hv (fun x hx => hpos x (by rw [hw]; exact List.mem_append_right _ hx)) hr) (fun cs h => ?_)
      refine Exists.intro (c :: cs) (And.intro ?_ (by rw [List.flatMap_cons, <- h.2]; exact hw))
      intro x hx
      rcases List.mem_cons.mp hx with hx | hx
      . rw [hx]; exact hc
      . exact h.1 x hx
    cases w with
    | nil => exact Exists.intro [] (And.intro (fun c hc => nomatch hc) rfl)
    | cons a w =>
      have ha := hpos a (List.Mem.head w)
      have first := (zip_utf8_next_st_exact a).1
      simp only [List.length_cons] at hn
      have bad : Not (zip_checked_utf8_next_st_typed a 0 = -1) := by
        intro h; simp only [utf8Run, h, show (-1 : Int) < 0 by decide, reduceIte, Bool.false_eq_true] at hrun
      have step : forall k : Int, 0 <= k -> zip_checked_utf8_next_st_typed a 0 = k -> utf8Run k w = true := by
        intro k hk h; rw [utf8_run_cons w h hk] at hrun; exact hrun
      have low : a < 128 \/ 194 <= a := by
        rcases Int.lt_or_le a 128 with h | h
        . left; exact h
        . right; rcases Int.lt_or_le a 194 with h' | h'
          . exact absurd (first.2.2.2.2.2.2.2.2.1 h h') bad
          . exact h'
      have high : a <= 244 := by
        rcases Int.lt_or_le 244 a with h | h
        . exact absurd (first.2.2.2.2.2.2.2.2.2 h) bad
        . exact h
      by_cases h1 : a < 128
      . refine add a.toNat w (by omega) ?_ (by omega) (step 0 (by decide) (first.1 h1))
        simp only [utf8Char, show a.toNat < 128 by omega, reduceIte, List.cons_append, List.nil_append]
        rw [show ((a.toNat : Nat) : Int) = a by omega]
      by_cases h2 : a < 224
      . refine Exists.elim (utf8_run_need w 1 128 191 0 (by decide) (by decide) (step 1 (by decide) (first.2.1 (by omega) h2)))
          (fun b h => Exists.elim h (fun v h => ?_))
        have hw := h.1; subst hw
        simp only [List.length_cons] at hn
        refine add ((a - 192) * 64 + (b - 128)).toNat v (by omega) ?_ (by omega) h.2.2.2
        simp only [utf8Char, show Not (((a - 192) * 64 + (b - 128)).toNat < 128) by omega,
          show ((a - 192) * 64 + (b - 128)).toNat < 2048 by omega, reduceIte, List.cons_append, List.nil_append,
          List.cons.injEq, and_true]
        omega
      by_cases h3 : a < 240
      . have two : Exists (fun b : Int => Exists (fun v : List Int => w = b :: v /\ 128 <= b /\ b <= 191 /\
            (a = 224 -> 160 <= b) /\ (a = 237 -> b <= 159) /\ utf8Run 1 v = true)) := by
          by_cases e1 : a = 224
          . refine Exists.elim (utf8_run_need w 4 160 191 1 (by decide) (by decide) (step 4 (by decide) (first.2.2.1 e1)))
              (fun b h => Exists.elim h (fun v h => Exists.intro b (Exists.intro v ?_)))
            exact And.intro h.1 (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) h.2.2.2))))
          by_cases e2 : a = 237
          . refine Exists.elim (utf8_run_need w 5 128 159 1 (by decide) (by decide) (step 5 (by decide) (first.2.2.2.1 e2)))
              (fun b h => Exists.elim h (fun v h => Exists.intro b (Exists.intro v ?_)))
            exact And.intro h.1 (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) h.2.2.2))))
          . refine Exists.elim (utf8_run_need w 2 128 191 1 (by decide) (by decide)
              (step 2 (by decide) (first.2.2.2.2.1 (by omega) (by omega) e2)))
              (fun b h => Exists.elim h (fun v h => Exists.intro b (Exists.intro v ?_)))
            exact And.intro h.1 (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) h.2.2.2))))
        refine Exists.elim two (fun b h => Exists.elim h (fun v h => ?_))
        have hw := h.1; subst hw
        refine Exists.elim (utf8_run_need v 1 128 191 0 (by decide) (by decide) h.2.2.2.2.2) (fun d g => Exists.elim g (fun u g => ?_))
        have hv := g.1; subst hv
        simp only [List.length_cons] at hn
        generalize hc : ((a - 224) * 4096 + (b - 128) * 64 + (d - 128)).toNat = c
        refine add c u (by omega) ?_ (by omega) g.2.2.2
        simp only [utf8Char, show Not (c < 128) by omega, show Not (c < 2048) by omega, show c < 65536 by omega, reduceIte,
          List.cons_append, List.nil_append, List.cons.injEq, and_true]
        omega
      . have two : Exists (fun b : Int => Exists (fun v : List Int => w = b :: v /\ 128 <= b /\ b <= 191 /\
            (a = 240 -> 144 <= b) /\ (a = 244 -> b <= 143) /\ utf8Run 2 v = true)) := by
          by_cases e1 : a = 240
          . refine Exists.elim (utf8_run_need w 6 144 191 2 (by decide) (by decide) (step 6 (by decide) (first.2.2.2.2.2.1 e1)))
              (fun b h => Exists.elim h (fun v h => Exists.intro b (Exists.intro v ?_)))
            exact And.intro h.1 (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) h.2.2.2))))
          by_cases e2 : a = 244
          . refine Exists.elim (utf8_run_need w 7 128 143 2 (by decide) (by decide)
              (step 7 (by decide) (first.2.2.2.2.2.2.2.1 e2)))
              (fun b h => Exists.elim h (fun v h => Exists.intro b (Exists.intro v ?_)))
            exact And.intro h.1 (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) h.2.2.2))))
          . refine Exists.elim (utf8_run_need w 3 128 191 2 (by decide) (by decide)
              (step 3 (by decide) (first.2.2.2.2.2.2.1 (by omega) (by omega))))
              (fun b h => Exists.elim h (fun v h => Exists.intro b (Exists.intro v ?_)))
            exact And.intro h.1 (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) h.2.2.2))))
        refine Exists.elim two (fun b h => Exists.elim h (fun v h => ?_))
        have hw := h.1; subst hw
        refine Exists.elim (utf8_run_need v 2 128 191 1 (by decide) (by decide) h.2.2.2.2.2) (fun d g => Exists.elim g (fun u g => ?_))
        have hv := g.1; subst hv
        refine Exists.elim (utf8_run_need u 1 128 191 0 (by decide) (by decide) g.2.2.2) (fun e f => Exists.elim f (fun t f => ?_))
        have hu := f.1; subst hu
        simp only [List.length_cons] at hn
        generalize hc : ((a - 240) * 262144 + (b - 128) * 4096 + (d - 128) * 64 + (e - 128)).toNat = c
        refine add c t (by omega) ?_ (by omega) f.2.2.2
        simp only [utf8Char, show Not (c < 128) by omega, show Not (c < 2048) by omega, show Not (c < 65536) by omega, reduceIte,
          List.cons_append, List.nil_append, List.cons.injEq, and_true]
        omega

/-- `stem-not-utf8?` answers exactly whether the bytes `w` up to the next `.`, `/` or the end of the name are not valid
    UTF-8. So it never refuses a valid UTF-8 name. -/
theorem zip_stem_not_utf8_exact (buf : List Int) (i rem : Int) (h : rem >= 0) (w : List Int)
    (hbyte : forall x, List.Mem x w -> 0 <= x /\ Not (x = 46) /\ Not (x = 47))
    (hw : forall (m : Nat) (hm : m < w.length), zip_checked_get_u8_typed buf (i + (m : Int)) = w[m])
    (hle : (w.length : Int) <= rem)
    (hend : (w.length : Int) = rem \/ zip_checked_get_u8_typed buf (i + (w.length : Int)) = 46 \/
      zip_checked_get_u8_typed buf (i + (w.length : Int)) = 47) :
    zip_checked_stem_not_utf8_p_typed buf i 0 rem h = true <-> Not (IsUtf8 w) := by
  have run : forall (w : List Int) (buf : List Int) (i st rem : Int) (h : rem >= 0),
      (forall x, List.Mem x w -> Not (x = 46) /\ Not (x = 47)) ->
      (forall (m : Nat) (hm : m < w.length), zip_checked_get_u8_typed buf (i + (m : Int)) = w[m]) ->
      (w.length : Int) <= rem ->
      ((w.length : Int) = rem \/ zip_checked_get_u8_typed buf (i + (w.length : Int)) = 46 \/
        zip_checked_get_u8_typed buf (i + (w.length : Int)) = 47) ->
      zip_checked_stem_not_utf8_p_typed buf i st rem h = !utf8Run st w := by
    intro w
    induction w with
    | nil =>
      intro buf i st rem h _ _ _ hend
      unfold zip_checked_stem_not_utf8_p_typed
      simp only [List.length_nil, Int.ofNat_zero, Int.add_zero] at hend
      by_cases hr : rem <= 0
      . simp only [hr, reduceDIte, utf8Run]
      . rcases hend with h0 | h0 | h0
        . omega
        all_goals simp only [hr, h0, reduceDIte, utf8Run, decide_true, Bool.true_or, Bool.or_true]
    | cons a w ih =>
      intro buf i st rem h hsep hb hle hend
      have ha : zip_checked_get_u8_typed buf i = a := by
        have h0 := hb 0 (by simp only [List.length_cons]; omega)
        simpa only [Int.ofNat_zero, Int.add_zero, List.getElem_cons_zero] using h0
      have hs := hsep a (List.Mem.head w)
      simp only [List.length_cons] at hle hend
      unfold zip_checked_stem_not_utf8_p_typed
      simp only [show Not (rem <= 0) by omega, reduceDIte, ha, hs.1, hs.2, decide_false, Bool.or_false, Bool.false_eq_true, utf8Run]
      by_cases hn : zip_checked_utf8_next_st_typed a st < 0
      . simp only [hn, reduceDIte, reduceIte, Bool.not_false]
      . simp only [hn, reduceDIte, reduceIte]
        apply ih buf (i + 1) _ (rem - 1) (by omega) (fun x hx => hsep x (List.Mem.tail a hx))
        . intro m hm
          have h0 := hb (m + 1) (by simp only [List.length_cons]; omega)
          rw [show i + 1 + (m : Int) = i + ((m + 1 : Nat) : Int) by omega]
          simpa only [List.getElem_cons_succ] using h0
        . omega
        . rw [show i + 1 + (w.length : Int) = i + ((w.length + 1 : Nat) : Int) by omega]
          rcases hend with h0 | h0
          . left; omega
          . right; exact h0
  rw [run w buf i 0 rem h (fun x hx => (hbyte x hx).2) hw hle hend]
  constructor
  . intro hr hv
    refine Exists.elim hv (fun cs hcs => ?_)
    rw [hcs.2, utf8_run_of_valid cs hcs.1] at hr
    simp only [Bool.not_true, Bool.false_eq_true] at hr
  . intro hv
    cases hr : utf8Run 0 w
    . rfl
    . exact absurd (utf8_valid_of_run w.length w (Nat.le_refl _) (fun x hx => (hbyte x hx).1) hr) hv
#print axioms zip_stem_not_utf8_exact

/-- After `COM` or `LPT` in any letter case, `path-device-loop` reports a device when the rest of the stem is not UTF-8. -/
private theorem device_loop_true_of_port (p : List Int)
    (hp : p.map asciiLower = strBytes "com" \/ p.map asciiLower = strBytes "lpt") (buf : List Int) (i rem : Int) (h : rem >= 3)
    (hb : forall (m : Nat) (hm : m < p.length), zip_checked_get_u8_typed buf (i + (m : Int)) = p[m])
    (hscan : zip_checked_stem_not_utf8_p_typed buf (i + 3) 0 (rem - 3) (by omega) = true) :
    zip_checked_path_device_loop_typed buf i 0 false rem (by omega) = true := by
  have hlen : p.length = 3 := by
    rcases hp with hp | hp <;> (have h0 := congrArg List.length hp; rw [List.length_map] at h0; exact h0)
  have hkey : deviceStemKey 0 p = 6516589 \/ deviceStemKey 0 p = 7106676 := by
    rw [<- device_stem_key_lower p 0]
    rcases hp with hp | hp <;> rw [hp]
    . left; decide +kernel
    . right; decide +kernel
  have hsep : forall x, List.Mem x p -> x != 32 /\ x != 46 /\ x != 47 := by
    intro x hx
    have hall : (p.map asciiLower).all (fun b => decide (97 <= b)) = true := by
      rcases hp with hp | hp <;> rw [hp] <;> decide +kernel
    have h0 := of_decide_eq_true (List.all_eq_true.mp hall _ (List.mem_map_of_mem (f := asciiLower) hx))
    unfold asciiLower at h0
    simp only [bne_iff_ne, ne_eq]
    split at h0 <;> omega
  match p, hlen with
  | [a, b, c], _ =>
    apply device_loop_true_of_stem [a, b] buf i 0 rem (by omega) (by simp only [List.length_cons, List.length_nil]; omega)
    . intro x hx; exact hsep x (List.mem_append_left [c] hx)
    . intro m hm
      rw [hb m (by simp only [List.length_cons, List.length_nil] at hm |-; omega)]
      match m, hm with
      | 0, _ => rfl
      | 1, _ => rfl
    . have hc := hb 2 (by simp only [List.length_cons, List.length_nil]; omega)
      have hs := hsep c (List.Mem.tail a (List.Mem.tail b (List.Mem.head [])))
      simp only [bne_iff_ne, ne_eq] at hs
      have hk : zip_checked_device_key_step_typed c (deviceStemKey 0 [a, b]) false = deviceStemKey 0 [a, b, c] := rfl
      have hport : (decide (deviceStemKey 0 [a, b, c] = 6516589) || decide (deviceStemKey 0 [a, b, c] = 7106676)) = true := by
        rcases hkey with hk | hk <;> rw [hk] <;> decide
      have hc' : zip_checked_get_u8_typed buf (i + (([a, b] : List Int).length : Int)) = c := hc
      have e1 : i + (([a, b] : List Int).length : Int) + 1 = i + 3 := by
        simp only [List.length_cons, List.length_nil]; omega
      have e2 : rem - (([a, b] : List Int).length : Int) - 1 = rem - 3 := by
        simp only [List.length_cons, List.length_nil]; omega
      have hr : Not (rem - (([a, b] : List Int).length : Int) <= 0) := by
        simp only [List.length_cons, List.length_nil]; omega
      unfold zip_checked_path_device_loop_typed
      simp only [hr, hc', hk, hport, e1, e2, hscan, hs.1, hs.2.1, hs.2.2, decide_false, Bool.or_false, Bool.false_eq_true, reduceDIte]

/-- Universal Theorem 5d (`COM` and `LPT` in other character sets): `zip-path-safe?` rejects every path with a component
    whose stem is `COM` or `LPT` in any letter case followed by bytes `w` that are not valid UTF-8. That covers every
    character set that keeps ASCII letters and stores superscripts as invalid UTF-8, such as code pages 437, 850, 949
    and 1252, GB18030, Shift_JIS-2004 and EUC-JIS-2004. It does not cover EBCDIC (in code page 037, the bytes `C3 D6 D5`
    read as `CON`), Johab (its superscripts `DD 98`, `DD 99` and `DD 9A` are valid UTF-8 for U+0758, U+0759 and U+075A),
    UTF-7 or modified UTF-7 (both write the superscripts in ASCII). A caller that decodes names must check the final decoded
    path. -/
theorem zip_path_safe_rejects_port_before_non_utf8 (buf : List Int) (pos plen : Int) (j : Nat) (p w : List Int)
    (hp : p.map asciiLower = strBytes "com" \/ p.map asciiLower = strBytes "lpt")
    (hbyte : forall x, List.Mem x w -> 0 <= x /\ Not (x = 46) /\ Not (x = 47)) (hbad : Not (IsUtf8 w))
    (hstart : j = 0 \/ zip_checked_get_u8_typed buf (pos + (j : Int) - 1) = 47)
    (hport : forall (m : Nat) (hm : m < p.length), zip_checked_get_u8_typed buf (pos + (j : Int) + (m : Int)) = p[m])
    (hw : forall (m : Nat) (hm : m < w.length), zip_checked_get_u8_typed buf (pos + (j : Int) + 3 + (m : Int)) = w[m])
    (hlen : (j : Int) + 3 + (w.length : Int) <= plen)
    (hend : (j : Int) + 3 + (w.length : Int) = plen \/
      zip_checked_get_u8_typed buf (pos + (j : Int) + 3 + (w.length : Int)) = 46 \/
      zip_checked_get_u8_typed buf (pos + (j : Int) + 3 + (w.length : Int)) = 47) :
    zip_checked_zip_path_safe_p_typed buf pos plen = false := by
  apply path_safe_false_of_component buf pos plen j (by omega) (by omega) hstart
  apply device_loop_true_of_port p hp buf (pos + (j : Int)) (plen - (j : Int)) (by omega) hport
  refine (zip_stem_not_utf8_exact buf _ _ (by omega) w hbyte hw (by omega) ?_).mpr hbad
  rcases hend with h0 | h0
  . left; omega
  . right; exact h0
#print axioms zip_path_safe_rejects_port_before_non_utf8

/-- 144 endings of `COM` and `LPT`: the 13 of `windowsPortTails`, the superscripts 1, 2 and 3 of code page 949, and every
    single byte from `80` to `FF`, among them the superscripts of the single-byte code pages. -/
def windowsLegacyPortTails : List (List Int) :=
  windowsPortTails ++ [[169, 246], [169, 247], [169, 248]] ++ (List.range 128).map (fun (b : Nat) => [128 + (b : Int)])

/-- Every Windows device name in lowercase bytes, with all 144 endings of `COM` and `LPT`. -/
def windowsLegacyDeviceStems : List (List Int) :=
  ["con", "prn", "aux", "nul", "conin$", "conout$", "clock$"].map strBytes ++
  windowsLegacyPortTails.map (fun t => strBytes "com" ++ t) ++ windowsLegacyPortTails.map (fun t => strBytes "lpt" ++ t)

/-- Whether `utf8-next-st` refuses a byte of `w` from state `st`. -/
private def utf8Stuck (st : Int) : List Int -> Bool
  | [] => false
  | b :: w => decide (zip_checked_utf8_next_st_typed b st < 0) || utf8Stuck (zip_checked_utf8_next_st_typed b st) w

/-- No later byte repairs a refused one. -/
private theorem utf8_run_stuck (w r : List Int) : forall st : Int, utf8Stuck st w = true -> utf8Run st (w ++ r) = false := by
  induction w with
  | nil => intro st h; exact Bool.noConfusion h
  | cons b w ih =>
    intro st h
    simp only [utf8Stuck, Bool.or_eq_true, decide_eq_true_eq] at h
    simp only [List.cons_append, utf8Run]
    split
    . rfl
    . rename_i hn; exact ih _ (h.resolve_left hn)

/-- Universal Theorem 5e (all 144 endings): `zip-path-safe?` rejects every path with a component whose stem `w` is in
    `windowsLegacyDeviceStems` in any letter case, for any component offset `j` and number `s` of trailing spaces. It
    follows from `zip_path_safe_rejects_windows_device` for the names in `windowsDeviceStems` and from
    `zip_path_safe_rejects_port_before_non_utf8` for the other 131 endings, which are not valid UTF-8. -/
theorem zip_path_safe_rejects_every_legacy_port_name (buf : List Int) (pos plen : Int) (j s : Nat) (w : List Int)
    (hdev : List.Mem (w.map asciiLower) windowsLegacyDeviceStems)
    (hstart : j = 0 \/ zip_checked_get_u8_typed buf (pos + (j : Int) - 1) = 47)
    (hw : forall (m : Nat) (hm : m < w.length), zip_checked_get_u8_typed buf (pos + (j : Int) + (m : Int)) = w[m])
    (hsp : forall m : Nat, m < s ->
      zip_checked_get_u8_typed buf (pos + (j : Int) + (w.length : Int) + (m : Int)) = 32)
    (hlen : (j : Int) + (w.length : Int) + (s : Int) <= plen)
    (hend : (j : Int) + (w.length : Int) + (s : Int) = plen \/
      zip_checked_get_u8_typed buf (pos + (j : Int) + (w.length : Int) + (s : Int)) = 46 \/
      zip_checked_get_u8_typed buf (pos + (j : Int) + (w.length : Int) + (s : Int)) = 47) :
    zip_checked_zip_path_safe_p_typed buf pos plen = false := by
  have hall : windowsLegacyDeviceStems.all (fun n => windowsDeviceStems.contains n ||
      ((n.take 3 == strBytes "com" || n.take 3 == strBytes "lpt") && (n.drop 3).all (fun b => decide (128 <= b)) &&
        !utf8Run 0 (n.drop 3) && utf8Stuck 0 (n.drop 3 ++ [32]))) = true := by decide +kernel
  have hn := List.all_eq_true.mp hall _ hdev
  simp only [Bool.or_eq_true, Bool.and_eq_true, Bool.not_eq_true', List.contains_iff_mem, beq_iff_eq,
    List.all_eq_true, decide_eq_true_eq] at hn
  rcases hn with hn | hn
  . exact zip_path_safe_rejects_windows_device buf pos plen j s w hn hstart hw hsp hlen hend
  . have hge : forall x, List.Mem x (w.drop 3) -> 128 <= x := by
      intro x hx
      have h0 := hn.1.1.2 (asciiLower x) (by rw [<- List.map_drop]; exact List.mem_map_of_mem hx)
      unfold asciiLower at h0; split at h0 <;> omega
    have hfix : (w.map asciiLower).drop 3 = w.drop 3 := by
      rw [<- List.map_drop]
      refine (List.map_congr_left (g := id) (fun x hx => ?_)).trans (List.map_id _)
      have h0 := hge x hx
      unfold asciiLower; rw [ite_eq_right (by omega)]; rfl
    have hthree : 3 <= w.length := by
      have h0 : ((w.map asciiLower).take 3).length = 3 := by
        rcases hn.1.1.1 with h | h <;> rw [h] <;> rfl
      simp only [List.length_take, List.length_map] at h0; omega
    have htake : (w.take 3).length = 3 := by rw [List.length_take]; omega
    have hdrop : (w.drop 3 ++ List.replicate s (32 : Int)).length = w.length - 3 + s := by
      rw [List.length_append, List.length_drop, List.length_replicate]
    have hbyte : forall x, List.Mem x (w.drop 3 ++ List.replicate s 32) -> 0 <= x /\ Not (x = 46) /\ Not (x = 47) := by
      intro x hx
      rcases List.mem_append.mp hx with h | h
      . have h0 := hge x h; omega
      . have h0 := List.eq_of_mem_replicate h; omega
    have hrun : utf8Run 0 (w.drop 3 ++ List.replicate s 32) = false := by
      rw [hfix] at hn
      cases s with
      | zero => rw [List.replicate_zero, List.append_nil]; exact hn.1.2
      | succ m =>
        rw [List.replicate_succ, <- List.singleton_append, <- List.append_assoc]
        exact utf8_run_stuck _ _ 0 hn.2
    apply zip_path_safe_rejects_port_before_non_utf8 buf pos plen j (w.take 3) (w.drop 3 ++ List.replicate s 32)
      (by rw [List.map_take]; exact hn.1.1.1) hbyte
    . intro hv
      refine Exists.elim hv (fun cs hcs => ?_)
      rw [hcs.2, utf8_run_of_valid cs hcs.1] at hrun
      exact Bool.noConfusion hrun
    . exact hstart
    . intro m hm
      rw [List.getElem_take]; exact hw m (by omega)
    . intro m hm
      rw [List.getElem_append]
      split
      . rename_i h0
        rw [List.length_drop] at h0
        rw [List.getElem_drop, <- hw (3 + m) (by omega), Int.natCast_add, <- Int.add_assoc]; rfl
      . rename_i h0
        rw [List.length_drop] at h0
        have h1 := hsp (m - (w.length - 3)) (by omega)
        rw [show pos + (j : Int) + (w.length : Int) + ((m - (w.length - 3) : Nat) : Int) = pos + (j : Int) + 3 + (m : Int) by
          omega] at h1
        rw [List.getElem_replicate, h1]
    . omega
    . rcases hend with h0 | h0
      . left; omega
      . right
        rw [show pos + (j : Int) + 3 + ((w.drop 3 ++ List.replicate s (32 : Int)).length : Int) =
          pos + (j : Int) + (w.length : Int) + (s : Int) by omega]
        exact h0
#print axioms zip_path_safe_rejects_every_legacy_port_name

private theorem or_ite_true {p : Prop} [Decidable p] {b : Bool} (h : p \/ b = true) :
    (if _h : p then true else b) = true := by
  by_cases hp : p
  . simp only [hp, reduceDIte]
  . simp only [hp, reduceDIte]; exact h.resolve_left hp

/-- Universal Theorem 6: method allowlist and `STORED` size equality: `check-method-and-sizes` is `0` iff
    `method = 0 /\ comp = uncomp` or `method = 8 /\ Not flag-set? flags 8`, else `-9`. -/
theorem zip_stored_comp_eq_uncomp_and_method_gate (method comp uncomp flags : Int) :
    (zip_checked_check_method_and_sizes_typed method comp uncomp flags = 0 <->
      (method = 0 /\ comp = uncomp) \/
      (method = 8 /\ zip_checked_flag_set_p_typed flags 8 = false)) /\
    (zip_checked_check_method_and_sizes_typed method comp uncomp flags = 0 \/
     zip_checked_check_method_and_sizes_typed method comp uncomp flags = -9) /\
    (method = 0 -> Not (comp = uncomp) ->
      zip_checked_check_method_and_sizes_typed method comp uncomp flags = -9) /\
    (Not (method = 0) -> Not (method = 8) ->
      zip_checked_check_method_and_sizes_typed method comp uncomp flags = -9) := by
  unfold zip_checked_check_method_and_sizes_typed; grind
#print axioms zip_stored_comp_eq_uncomp_and_method_gate

/-- Universal Theorem 7: overflow-free ratio check: `comp = 0 /\ uncomp > 0` always flags; for
    `max_ratio, comp > 0` it is exactly `uncomp > comp * max_ratio`; `max_ratio = 0` disables it. -/
theorem zip_ratio_exceeded_overflow_free_exact (comp uncomp max_ratio : Int)
    (hc : 0 <= comp) (hu : 0 <= uncomp) (hr : 0 <= max_ratio) :
    (comp = 0 -> uncomp > 0 -> zip_checked_ratio_exceeded_p_typed comp uncomp max_ratio = true) /\
    (max_ratio > 0 -> comp > 0 ->
      (zip_checked_ratio_exceeded_p_typed comp uncomp max_ratio = true <-> uncomp > comp * max_ratio)) /\
    (max_ratio = 0 -> comp > 0 ->
      zip_checked_ratio_exceeded_p_typed comp uncomp max_ratio = false) := by
  refine And.intro ?_ (And.intro ?_ ?_)
  . intro hc0 hu0
    unfold zip_checked_ratio_exceeded_p_typed
    simp [hc0, hu0]
  . intro hrpos hcpos
    unfold zip_checked_ratio_exceeded_p_typed
    have hnot1 : ((decide (comp = 0)) && (decide (uncomp > 0))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hnot1, Bool.false_eq_true, reduceDIte]
    by_cases hu0 : uncomp = 0
    . subst hu0
      have hcond2 : ((decide (max_ratio <= 0)) || (decide ((0 : Int) = 0))) = true := by
        simp only [decide_true, Bool.or_true]
      rw [hcond2]
      simp only [reduceDIte]
      have hmul : 0 < comp * max_ratio := Int.mul_pos hcpos hrpos
      constructor
      . intro h; exact False.elim (Bool.noConfusion h)
      . intro h; omega
    . have hnot2 : ((decide (max_ratio <= 0)) || (decide (uncomp = 0))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hnot2, Bool.false_eq_true, reduceDIte]
      have hfdiv : Int.fdiv uncomp max_ratio = uncomp / max_ratio := by
        simp only [Int.fdiv_eq_ediv, show 0 <= max_ratio by omega, true_or, reduceIte, Int.sub_zero]
      have hfmod : Int.fmod uncomp max_ratio = uncomp % max_ratio := by
        simp only [Int.fmod_eq_emod, show 0 <= max_ratio by omega, true_or, reduceIte, Int.add_zero]
      rw [hfdiv, hfmod]
      have hdm : max_ratio * (uncomp / max_ratio) + uncomp % max_ratio = uncomp :=
        Int.mul_ediv_add_emod uncomp max_ratio
      have hrem_nn : 0 <= uncomp % max_ratio := Int.emod_nonneg uncomp (by omega)
      have hrem_lt : uncomp % max_ratio < max_ratio := Int.emod_lt_of_pos uncomp hrpos
      simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
      constructor
      . intro h; rcases h with hgt | h
        . have h1 : (comp + 1) * max_ratio <= (uncomp / max_ratio) * max_ratio :=
            Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
          have h2 : max_ratio * (uncomp / max_ratio) = (uncomp / max_ratio) * max_ratio :=
            Int.mul_comm _ _
          have h3 : (comp + 1) * max_ratio = comp * max_ratio + max_ratio := by
            rw [Int.add_mul, Int.one_mul]
          omega
        . rw [h.1, Int.mul_comm] at hdm; omega
      . intro hgt
        by_cases hlt : uncomp / max_ratio < comp
        . have h1 : (uncomp / max_ratio + 1) * max_ratio <= comp * max_ratio :=
            Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
          have h2 : (uncomp / max_ratio + 1) * max_ratio =
              max_ratio * (uncomp / max_ratio) + max_ratio := by
            rw [Int.add_mul, Int.one_mul, Int.mul_comm]
          omega
        . by_cases heq : uncomp / max_ratio = comp
          . right; refine And.intro heq ?_; rw [heq, Int.mul_comm] at hdm; omega
          . left; omega
  . intro hr0 hcpos
    unfold zip_checked_ratio_exceeded_p_typed
    have hnot1 : ((decide (comp = 0)) && (decide (uncomp > 0))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    have hcond2 : ((decide (max_ratio <= 0)) || (decide (uncomp = 0))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hnot1, hcond2, Bool.false_eq_true, reduceDIte]
#print axioms zip_ratio_exceeded_overflow_free_exact

/-- Universal Theorem 8 (CVE-2017-13156 Janus, tiling & EOCD ambiguity): spans `< 22 B` return `-2`,
    embedded EOCD signatures and CD span mismatches are rejected, and every preamble, inter-entry, or
    LFH-to-CD Janus gap fails closed with `-4`. -/
theorem zip_eocd_bounds_and_janus_preamble_gate
    (buf : List Int) (start end_ flags max_entries max_total max_ratio : Int) :
    (0 <= start -> start <= end_ -> end_ <= aU8VecLenTyped buf ->
     0 <= flags -> flags <= 31 ->
     1 <= max_entries -> max_entries <= 65536 ->
     0 <= max_total -> max_total <= zip_checked_max_fixnum_typed ->
     0 <= max_ratio -> max_ratio <= 1048576 ->
     end_ - start < 22 ->
      zip_checked_find_eocd_typed buf start (end_ - start) = -2 /\
      zip_checked_zip_validate_archive_typed buf start end_ flags max_entries max_total max_ratio = -2 /\
      zip_checked_zip_valid_p_typed buf start end_ flags max_entries max_total max_ratio = false) /\
    (forall span eoff : Int, forall mt : List Int,
      zip_checked_find_eocd_typed buf start span = eoff ->
      zip_checked_comment_has_eocd_sig_p_typed buf start eoff span = true ->
      zip_checked_parse_eocd_into_typed buf start span flags mt = zip_checked_meta_fail_typed mt (-2)) /\
    (forall span eoff : Int, forall mt : List Int,
      zip_checked_find_eocd_typed buf start span = eoff ->
      0 <= eoff ->
      zip_checked_comment_has_eocd_sig_p_typed buf start eoff span = false ->
      zip_checked_flag_set_p_typed flags 1 = false ->
      zip_checked_has_z64_locator_p_typed buf start eoff = true ->
      zip_checked_parse_eocd_into_typed buf start span flags mt = zip_checked_meta_fail_typed mt (-3)) /\
    (forall mt : List Int,
      (zip_checked_add_bounded_typed (zip_checked_get_i64_typed mt 2) (zip_checked_get_i64_typed mt 3) < 0 \/
       Not (zip_checked_add_bounded_typed (zip_checked_get_i64_typed mt 2) (zip_checked_get_i64_typed mt 3) =
           zip_checked_get_i64_typed mt 5)) ->
      zip_checked_validate_archive_after_eocd_typed buf start (end_ - start) flags
        max_entries max_total max_ratio mt = zip_checked_meta_fail_typed mt (-4)) /\
    (forall prev_end : Int, zip_checked_flag_set_p_typed flags 2 = false ->
      zip_checked_entry_min_lfh_off_typed 0 flags prev_end = -1) /\
    (forall cd_off cabs next_cd gpbf method crc nlen ext_attr name_off : Int,
      forall mt : List Int,
      zip_checked_get_i64_typed mt 1 > 0 ->
      zip_checked_finish_entry_into_typed buf start cd_off cabs next_cd flags max_ratio (-1)
        gpbf method crc nlen ext_attr name_off mt = zip_checked_meta_fail_typed mt (-4)) /\
    (forall cd_off cabs next_cd min_lfh_off gpbf method crc nlen ext_attr name_off : Int,
      forall mt : List Int,
      min_lfh_off > 0 -> zip_checked_get_i64_typed mt 1 > min_lfh_off ->
      zip_checked_finish_entry_into_typed buf start cd_off cabs next_cd flags max_ratio min_lfh_off
        gpbf method crc nlen ext_attr name_off mt = zip_checked_meta_fail_typed mt (-4)) /\
    (forall span cd_off cd_sz cd_end eocd_off t_ent cd_pos idx first_lfh prev_end tc tu fs rem : Int,
      forall mt : List Int, forall hrem : rem >= 0,
      idx >= t_ent -> cd_pos = cd_end -> Not (prev_end = cd_off) ->
      zip_checked_scan_cd_loop_typed buf start span cd_off cd_sz cd_end eocd_off t_ent flags
        max_total max_ratio cd_pos idx first_lfh prev_end tc tu fs mt rem hrem =
        zip_checked_meta_fail_typed mt (-4)) := by
  have hbuf_nn : 0 <= aU8VecLenTyped buf := by unfold aU8VecLenTyped; exact Int.natCast_nonneg _
  have hmeta10 : aI64VecLenTyped zip_checked_zip_meta_new_typed = 10 := by decide
  and_intros
  . intro hs0 hse he1 hf0 hf1 hme0 hme1 hmt0 hmt1 hmr0 hmr1 hshort
    have hfe : zip_checked_find_eocd_typed buf start (end_ - start) = -2 := by
      unfold zip_checked_find_eocd_typed; simp only [hshort, reduceDIte]
    have hcb : zip_checked_check_bounds_typed (aU8VecLenTyped buf) start end_ = true := by
      unfold zip_checked_check_bounds_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : zip_checked_zip_flags_valid_p_typed flags = true := by
      unfold zip_checked_zip_flags_valid_p_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hv : zip_checked_zip_validate_archive_typed buf start end_ flags max_entries max_total max_ratio = -2 := by
      unfold zip_checked_zip_validate_archive_typed zip_checked_zip_validate_archive_into_typed
      simp only [hcb, hfv, hmeta10, Bool.not_true, Bool.false_eq_true, reduceDIte,
                 show Not (max_entries < 1) by omega, show Not (max_entries > 65536) by omega,
                 show Not (max_total < 0) by omega, show Not (max_total > zip_checked_max_fixnum_typed) by omega,
                 show Not (max_ratio < 0) by omega, show Not (max_ratio > 1048576) by omega,
                 show Not ((10 : Int) < 10) by omega, decide_false]
      unfold zip_checked_parse_eocd_into_typed
      rw [hfe]
      simp only [show (-2 : Int) < 0 by omega, decide_true, Bool.true_or, reduceDIte]
      have hfail := (zip_meta_fail_and_undersized_hygiene zip_checked_zip_meta_new_typed (-2)).2.2 (by omega)
      have hget0 : zip_checked_get_i64_typed
          (zip_checked_meta_fail_typed zip_checked_zip_meta_new_typed (-2)) 0 = -2 := by
        unfold zip_checked_get_i64_typed
        rw [(zip_meta_fail_and_undersized_hygiene zip_checked_zip_meta_new_typed (-2)).2.1, hmeta10]
        simp only [show ((decide ((0 : Int) >= 0)) && (decide ((0 : Int) < 10))) = true by decide, reduceDIte]
        exact hfail.2.1
      rw [hget0]
      simp only [show (-2 : Int) < 0 by omega, reduceDIte]
      exact hfail.1
    exact And.intro hfe (And.intro hv (by unfold zip_checked_zip_valid_p_typed; rw [hv]; decide))
  . intro span eoff mt hfe hcmt
    unfold zip_checked_parse_eocd_into_typed
    dsimp only
    rw [hfe, hcmt]
    by_cases hneg : eoff < 0 <;> simp only [hneg, reduceDIte]
  . intro span eoff mt hfe heoff hcmt hnoz64 hloc
    unfold zip_checked_parse_eocd_into_typed
    dsimp only
    rw [hfe, hcmt, hnoz64, hloc]
    simp only [show Not (eoff < 0) by omega, decide_false, Bool.or_self, Bool.false_eq_true, reduceDIte,
               Bool.not_false, Bool.and_true, Bool.false_and]
    by_cases hsent : zip_checked_eocd_has_sentinel_p_typed
        (zip_checked_read_u16_typed buf (start + eoff + 4))
        (zip_checked_read_u16_typed buf (start + eoff + 6))
        (zip_checked_read_u16_typed buf (start + eoff + 8))
        (zip_checked_read_u16_typed buf (start + eoff + 10))
        (zip_checked_read_u32_typed buf (start + eoff + 12))
        (zip_checked_read_u32_typed buf (start + eoff + 16)) = true
    . simp only [hsent, reduceDIte]
    . simp only [hsent, Bool.false_eq_true, reduceDIte]
  . intro mt hcd
    unfold zip_checked_validate_archive_after_eocd_typed
    have hcond :
        ((decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed mt 2)
            (zip_checked_get_i64_typed mt 3) < 0)) ||
         (!(decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed mt 2)
            (zip_checked_get_i64_typed mt 3) = zip_checked_get_i64_typed mt 5)))) = true := by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]
      exact hcd
    simp only [hcond, reduceDIte]
  . intro prev_end hno
    unfold zip_checked_entry_min_lfh_off_typed
    simp only [reduceDIte, hno, Bool.false_eq_true]
  . intro cd_off cabs next_cd gpbf method crc nlen ext_attr name_off mt hgt
    unfold zip_checked_finish_entry_into_typed
    have hcond : ((decide ((-1 : Int) = -1)) && (decide (zip_checked_get_i64_typed mt 1 > 0))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]
      exact And.intro trivial hgt
    dsimp only
    rw [hcond]
    simp only [reduceDIte]
  . intro cd_off cabs next_cd min_lfh_off gpbf method crc nlen ext_attr name_off mt hpos hgt
    unfold zip_checked_finish_entry_into_typed
    dsimp only
    have h1 : ((decide (min_lfh_off = -1)) && (decide (zip_checked_get_i64_typed mt 1 > 0))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; left; omega
    have h2 : ((decide (min_lfh_off > 0)) && (decide (zip_checked_get_i64_typed mt 1 < min_lfh_off))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; right; omega
    have h3 : ((decide (min_lfh_off > 0)) && (decide (zip_checked_get_i64_typed mt 1 > min_lfh_off))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; exact And.intro hpos hgt
    rw [h1, h2, h3]
    simp only [Bool.false_eq_true, reduceDIte]
  . intro span cd_off cd_sz cd_end eocd_off t_ent cd_pos idx first_lfh prev_end tc tu fs rem mt hrem hdone hcd hgap
    conv => lhs; unfold zip_checked_scan_cd_loop_typed
    simp only [hdone, hcd, decide_true, Bool.not_true, Bool.false_eq_true, decide_eq_false hgap,
               Bool.not_false, reduceDIte]
#print axioms zip_eocd_bounds_and_janus_preamble_gate

/-- Universal Theorem 9: checked STORED encoders return exact `-14` from their preflights and leave `dst`
    untouched on every invalid input; size helpers match `30 + nl + dl` and `98 + 2 * nl + dl`. -/
theorem zip_encoders_error_leave_dst_untouched
    (name data dst : List Int) (np nl dp dl crc32 doff : Int) :
    ((zip_checked_zip_encode_stored_entry_check_typed name np nl data dp dl crc32
        (aU8VecLenTyped dst) doff < 0) ->
      zip_checked_zip_encode_stored_entry_check_typed name np nl data dp dl crc32
        (aU8VecLenTyped dst) doff = -14 /\
      zip_checked_zip_encode_stored_entry_into_typed name np nl data dp dl crc32 dst doff = dst) /\
    ((zip_checked_zip_encode_single_file_archive_check_typed name np nl data dp dl crc32
        (aU8VecLenTyped dst) doff < 0) ->
      zip_checked_zip_encode_single_file_archive_check_typed name np nl data dp dl crc32
        (aU8VecLenTyped dst) doff = -14 /\
      zip_checked_zip_encode_single_file_archive_into_typed name np nl data dp dl crc32 dst doff = dst) /\
    (1 <= nl -> nl <= 4096 -> 0 <= dl -> 30 + nl + dl <= 4294967294 ->
      zip_checked_zip_stored_lfh_size_typed nl dl = 30 + nl + dl /\
      zip_checked_zip_single_file_archive_size_typed nl dl = 98 + 2 * nl + dl) /\
    (zip_checked_zip_stored_lfh_size_typed nl 4294967295 = -1 /\
     (1 <= nl -> nl <= 4096 -> zip_checked_zip_single_file_archive_size_typed nl (4294967295 - 30 - nl) = -1)) := by
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ ?_))
  . intro hneg
    have heq : zip_checked_zip_encode_stored_entry_check_typed name np nl data dp dl crc32
        (aU8VecLenTyped dst) doff = -14 := by
      unfold zip_checked_zip_encode_stored_entry_check_typed at hneg |-
      by_cases hc :
          (if _h : zip_checked_zip_stored_lfh_size_typed nl dl < 0 then true
           else if _h : crc32 < -1 then true
           else if _h : crc32 > 4294967295 then true
           else if _h : !zip_checked_check_span_typed (aU8VecLenTyped name) np nl then true
           else if _h : !zip_checked_check_span_typed (aU8VecLenTyped data) dp dl then true
           else if _h : !zip_checked_check_span_typed (aU8VecLenTyped dst) doff
               (zip_checked_zip_stored_lfh_size_typed nl dl) then true
           else !zip_checked_entry_name_safe_p_typed name np nl dl dl) = true
      . simp only [hc, reduceDIte]
      . simp only [hc, Bool.false_eq_true, reduceDIte] at hneg
        exfalso; apply hc; simp only [hneg, reduceDIte]
    refine And.intro heq ?_
    unfold zip_checked_zip_encode_stored_entry_into_typed
    simp only [heq, show (-14 : Int) < 0 by omega, reduceDIte]
  . intro hneg
    have heq : zip_checked_zip_encode_single_file_archive_check_typed name np nl data dp dl crc32
        (aU8VecLenTyped dst) doff = -14 := by
      unfold zip_checked_zip_encode_single_file_archive_check_typed at hneg |-
      by_cases hc :
          (if _h : zip_checked_zip_single_file_archive_size_typed nl dl < 0 then true
           else if _h : crc32 < -1 then true
           else if _h : crc32 > 4294967295 then true
           else if _h : !zip_checked_check_span_typed (aU8VecLenTyped name) np nl then true
           else if _h : !zip_checked_check_span_typed (aU8VecLenTyped data) dp dl then true
           else if _h : !zip_checked_check_span_typed (aU8VecLenTyped dst) doff
               (zip_checked_zip_single_file_archive_size_typed nl dl) then true
           else !zip_checked_entry_name_safe_p_typed name np nl dl dl) = true
      . simp only [hc, reduceDIte]
      . simp only [hc, Bool.false_eq_true, reduceDIte] at hneg
        exfalso; apply hc; simp only [hneg, reduceDIte]
    refine And.intro heq ?_
    unfold zip_checked_zip_encode_single_file_archive_into_typed
    simp only [heq, show (-14 : Int) < 0 by omega, reduceDIte]
  . intro hnl1 hnl2 hdl hsum
    have hlfh : zip_checked_zip_stored_lfh_size_typed nl dl = 30 + nl + dl := by
      unfold zip_checked_zip_stored_lfh_size_typed
      have hcond : ((((decide (nl < 1)) || (decide (nl > 4096))) || (decide (dl < 0))) ||
                    (decide (dl > 4294967294))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      rw [hcond]
      simp only [Bool.false_eq_true, reduceDIte]
      unfold zip_checked_add_bounded_typed zip_checked_max_fixnum_typed
      simp only [show Not (30 + nl < 0) by omega, show Not (dl < 0) by omega,
                 show Not (30 + nl > 1152921504606846975 - dl) by omega,
                 decide_false, Bool.false_eq_true, reduceDIte]
    refine And.intro hlfh ?_
    unfold zip_checked_zip_single_file_archive_size_typed
    dsimp only; rw [hlfh]
    have hcond : ((decide (30 + nl + dl < 0)) || (decide (30 + nl + dl > 4294967294))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    rw [hcond]
    simp only [Bool.false_eq_true, reduceDIte]
    unfold zip_checked_add_bounded_typed zip_checked_max_fixnum_typed
    simp only [show Not (30 + nl + dl < 0) by omega, show Not ((46 + nl) + 22 < 0) by omega,
               show Not (30 + nl + dl > 1152921504606846975 - ((46 + nl) + 22)) by omega,
               decide_false, Bool.false_eq_true, reduceDIte]
    omega
  . constructor
    . unfold zip_checked_zip_stored_lfh_size_typed
      simp only [show (4294967295 : Int) > 4294967294 by omega, decide_true, Bool.or_true, reduceDIte]
    . intro hnl1 hnl2
      unfold zip_checked_zip_single_file_archive_size_typed zip_checked_zip_stored_lfh_size_typed
      have hc1 : ((((decide (nl < 1)) || (decide (nl > 4096))) || (decide (4294967295 - 30 - nl < 0))) ||
                  (decide (4294967295 - 30 - nl > 4294967294))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      rw [hc1]
      simp only [Bool.false_eq_true, reduceDIte]
      unfold zip_checked_add_bounded_typed zip_checked_max_fixnum_typed
      simp only [show Not (30 + nl < 0) by omega, show Not (4294967295 - 30 - nl < 0) by omega,
                 show Not (30 + nl > 1152921504606846975 - (4294967295 - 30 - nl)) by omega,
                 decide_false, Bool.false_eq_true, reduceDIte,
                 show (30 + nl) + (4294967295 - 30 - nl) = 4294967295 by omega,
                 show (4294967295 : Int) > 4294967294 by omega, decide_true, Bool.or_true]
#print axioms zip_encoders_error_leave_dst_untouched

/-! ## Section 2: Universal Algebraic, Wrapper-Propagation, Reuse, Cross-Validation,
    Monotonicity, Overlapping-LFH, LE-Integer & CRC-32 Range Theorems -/

private def metaEq10 (a b : List Int) : Prop :=
  10 <= aI64VecLenTyped a /\ 10 <= aI64VecLenTyped b /\
  forall i : Int, 0 <= i -> i < 10 -> aI64VecRefTyped a i = aI64VecRefTyped b i

private theorem metaEq10_get_i64 {a b : List Int} (h : metaEq10 a b) (i : Int)
    (hi0 : 0 <= i) (hi1 : i < 10) :
    zip_checked_get_i64_typed a i = zip_checked_get_i64_typed b i := by
  have ha := h.1; have hb := h.2.1; have href := h.2.2
  unfold zip_checked_get_i64_typed
  have h1 : ((decide (i >= 0)) && (decide (i < aI64VecLenTyped a))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have h2 : ((decide (i >= 0)) && (decide (i < aI64VecLenTyped b))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [h1, h2, reduceDIte]
  exact href i hi0 hi1

private theorem metaEq10_rc {a b : List Int} (h : metaEq10 a b) :
    zip_checked_zip_meta_rc_typed a = zip_checked_zip_meta_rc_typed b := by
  have ha := h.1; have hb := h.2.1
  unfold zip_checked_zip_meta_rc_typed
  simp only [show Not (aI64VecLenTyped a < 10) by omega, show Not (aI64VecLenTyped b < 10) by omega, reduceDIte]
  exact metaEq10_get_i64 h 0 (by omega) (by omega)

private theorem metaEq10_write (a b : List Int) (ha : 10 <= aI64VecLenTyped a)
    (hb : 10 <= aI64VecLenTyped b) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    metaEq10 (zip_checked_meta_write_typed a s0 s1 s2 s3 s4 s5 s6 s7 s8 s9)
             (zip_checked_meta_write_typed b s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) := by
  have hla := meta_write_len a s0 s1 s2 s3 s4 s5 s6 s7 s8 s9
  have hlb := meta_write_len b s0 s1 s2 s3 s4 s5 s6 s7 s8 s9
  have hsa := meta_write_slot a s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 ha
  have hsb := meta_write_slot b s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 hb
  refine And.intro (by omega) (And.intro (by omega) ?_)
  intro i hi0 hi1
  have hc : i = 0 \/ i = 1 \/ i = 2 \/ i = 3 \/ i = 4 \/ i = 5 \/ i = 6 \/ i = 7 \/ i = 8 \/ i = 9 := by omega
  dsimp only at hsa hsb
  rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> simp only [hsa, hsb]

private theorem metaEq10_fail (a b : List Int) (ha : 10 <= aI64VecLenTyped a)
    (hb : 10 <= aI64VecLenTyped b) (err : Int) :
    metaEq10 (zip_checked_meta_fail_typed a err) (zip_checked_meta_fail_typed b err) := by
  unfold zip_checked_meta_fail_typed
  exact metaEq10_write a b ha hb err _ _ _ _ _ _ _ _ _

private theorem metaEq10_dite {p : Prop} [Decidable p] {a1 a2 b1 b2 : List Int}
    (ht : p -> metaEq10 a1 b1) (hf : Not p -> metaEq10 a2 b2) :
    metaEq10 (if _h : p then a1 else a2) (if _h : p then b1 else b2) := by
  by_cases hp : p
  . simp only [hp, reduceDIte]; exact ht hp
  . simp only [hp, reduceDIte]; exact hf hp

private theorem parse_z64_eocd_metaEq10 (buf : List Int) (start eocd_off disk cd_disk d_ent t_ent cd_sz cd_off : Int)
    (a b : List Int) (ha : 10 <= aI64VecLenTyped a) (hb : 10 <= aI64VecLenTyped b) :
    metaEq10 (zip_checked_parse_z64_eocd_into_typed buf start eocd_off disk cd_disk d_ent t_ent cd_sz cd_off a)
             (zip_checked_parse_z64_eocd_into_typed buf start eocd_off disk cd_disk d_ent t_ent cd_sz cd_off b) := by
  unfold zip_checked_parse_z64_eocd_into_typed
  apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; exact metaEq10_write a b ha hb _ _ _ _ _ _ _ _ _ _

private theorem parse_eocd_metaEq10 (buf : List Int) (start span flags : Int)
    (a b : List Int) (ha : 10 <= aI64VecLenTyped a) (hb : 10 <= aI64VecLenTyped b) :
    metaEq10 (zip_checked_parse_eocd_into_typed buf start span flags a)
             (zip_checked_parse_eocd_into_typed buf start span flags b) := by
  unfold zip_checked_parse_eocd_into_typed
  apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; apply metaEq10_dite; . intro _; exact parse_z64_eocd_metaEq10 _ _ _ _ _ _ _ _ _ a b ha hb
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; exact metaEq10_write a b ha hb _ _ _ _ _ _ _ _ _ _

private theorem resolve_cd_z64_metaEq10 (buf : List Int) (ex_s ex_l flags rc ru ro rd : Int)
    (a b : List Int) (ha : 10 <= aI64VecLenTyped a) (hb : 10 <= aI64VecLenTyped b) :
    metaEq10 (zip_checked_resolve_cd_z64_into_typed buf ex_s ex_l flags rc ru ro rd a)
             (zip_checked_resolve_cd_z64_into_typed buf ex_s ex_l flags rc ru ro rd b) := by
  unfold zip_checked_resolve_cd_z64_into_typed
  apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
  intro _; apply metaEq10_dite
  . intro _
    apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
    intro _; exact metaEq10_write a b ha hb _ _ _ _ _ _ _ _ _ _
  . intro _
    apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
    intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
    intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
    intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
    intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
    intro _; exact metaEq10_write a b ha hb _ _ _ _ _ _ _ _ _ _

private theorem finish_entry_metaEq10 (buf : List Int)
    (start cd_off cabs next_cd flags mr min_lfh gpbf meth crc nlen ea noff : Int)
    (a b : List Int) (h : metaEq10 a b) :
    metaEq10 (zip_checked_finish_entry_into_typed buf start cd_off cabs next_cd flags mr min_lfh gpbf meth crc nlen ea
        noff a)
             (zip_checked_finish_entry_into_typed buf start cd_off cabs next_cd flags mr min_lfh gpbf meth crc nlen ea
                 noff b) := by
  have h1 := metaEq10_get_i64 h 1 (by omega) (by omega)
  have h4 := metaEq10_get_i64 h 4 (by omega) (by omega)
  have h5 := metaEq10_get_i64 h 5 (by omega) (by omega)
  unfold zip_checked_finish_entry_into_typed
  dsimp only
  rw [h1, h4, h5]
  apply metaEq10_dite; . intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b h.1 h.2.1 _
  intro _; exact metaEq10_write a b h.1 h.2.1 _ _ _ _ _ _ _ _ _ _

private theorem validate_entry_core_metaEq10 (buf : List Int)
    (start cd_off cd_end cd_pos flags mr min_lfh : Int)
    (a b : List Int) (ha : 10 <= aI64VecLenTyped a) (hb : 10 <= aI64VecLenTyped b) :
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
  . intro _; exact hr
  . intro _; exact finish_entry_metaEq10 buf start cd_off _ _ flags mr min_lfh _ _ _ _ _ _ _ _ hr

private theorem scan_cd_loop_metaEq10 (k : Nat) :
    forall (buf : List Int) (start span cd_off cd_sz cd_end eocd_off t_ent flags mtu mr
       cd_pos idx first_lfh prev_end tc tu fs : Int) (a b : List Int),
    10 <= aI64VecLenTyped a -> 10 <= aI64VecLenTyped b ->
    metaEq10 (zip_checked_scan_cd_loop_typed buf start span cd_off cd_sz cd_end eocd_off t_ent flags mtu mr
                cd_pos idx first_lfh prev_end tc tu fs a (k : Int) (by omega))
             (zip_checked_scan_cd_loop_typed buf start span cd_off cd_sz cd_end eocd_off t_ent flags mtu mr
                cd_pos idx first_lfh prev_end tc tu fs b (k : Int) (by omega)) := by
  induction k with
  | zero =>
    intro buf start span cd_off cd_sz cd_end eocd_off t_ent flags mtu mr cd_pos idx first_lfh prev_end tc tu fs a b ha
        hb
    unfold zip_checked_scan_cd_loop_typed
    apply metaEq10_dite
    . intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
      intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
      intro _; exact metaEq10_write a b ha hb _ _ _ _ _ _ _ _ _ _
    . intro _; simp only [show ((0 : Nat) : Int) <= 0 by omega, reduceDIte]
      exact metaEq10_fail a b ha hb _
  | succ m ih =>
    intro buf start span cd_off cd_sz cd_end eocd_off t_ent flags mtu mr cd_pos idx first_lfh prev_end tc tu fs a b ha
        hb
    unfold zip_checked_scan_cd_loop_typed
    apply metaEq10_dite
    . intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
      intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail a b ha hb _
      intro _; exact metaEq10_write a b ha hb _ _ _ _ _ _ _ _ _ _
    . intro _
      simp only [show Not (((m + 1 : Nat) : Int) <= 0) by omega, reduceDIte]
      have hm1 := validate_entry_core_metaEq10 buf start cd_off cd_end cd_pos flags mr
        (zip_checked_entry_min_lfh_off_typed idx flags prev_end) a b ha hb
      have h0 := metaEq10_get_i64 hm1 0 (by omega) (by omega)
      have h1 := metaEq10_get_i64 hm1 1 (by omega) (by omega)
      have h2 := metaEq10_get_i64 hm1 2 (by omega) (by omega)
      have h4 := metaEq10_get_i64 hm1 4 (by omega) (by omega)
      have h5 := metaEq10_get_i64 hm1 5 (by omega) (by omega)
      rw [h0]
      apply metaEq10_dite
      . intro _; exact hm1
      . intro _
        rw [h1, h2, h4, h5]
        apply metaEq10_dite
        . intro _; exact metaEq10_fail _ _ hm1.1 hm1.2.1 _
        . intro _
          have hsub : ((m + 1 : Nat) : Int) - 1 = (m : Int) := by omega
          simpa only [hsub] using ih buf start span cd_off cd_sz cd_end eocd_off t_ent flags mtu mr
            _ (idx + 1) _ _ _ _ _ _ _ hm1.1 hm1.2.1

/-- Universal Theorem 10: exact wrapper propagation and metadata reuse independence: any `mt` with
    `len >= 10` gets slots `0..9` identical to a fresh `zip-meta-new` and the same return code. -/
theorem zip_wrapper_propagation_exact
    (buf : List Int) (start end_ flags max_entries max_total max_ratio : Int) (mt : List Int) :
    (zip_checked_zip_validate_archive_typed buf start end_ flags max_entries max_total max_ratio =
      zip_checked_zip_meta_rc_typed
        (zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio
          zip_checked_zip_meta_new_typed)) /\
    (zip_checked_zip_valid_p_typed buf start end_ flags max_entries max_total max_ratio = true <->
      zip_checked_zip_validate_archive_typed buf start end_ flags max_entries max_total max_ratio >= 0) /\
    (10 <= aI64VecLenTyped mt ->
      zip_checked_zip_meta_rc_typed
        (zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio mt) =
      zip_checked_zip_validate_archive_typed buf start end_ flags max_entries max_total max_ratio /\
      forall i : Int, 0 <= i -> i < 10 ->
        aI64VecRefTyped
          (zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio mt) i =
        aI64VecRefTyped
          (zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio
            zip_checked_zip_meta_new_typed) i) := by
  refine And.intro rfl (And.intro ?_ ?_)
  . unfold zip_checked_zip_valid_p_typed; simp only [decide_eq_true_eq]
  . intro hmt
    have hnew : 10 <= aI64VecLenTyped zip_checked_zip_meta_new_typed := by decide
    have heq10 : metaEq10
        (zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio mt)
        (zip_checked_zip_validate_archive_into_typed buf start end_ flags max_entries max_total max_ratio
          zip_checked_zip_meta_new_typed) := by
      unfold zip_checked_zip_validate_archive_into_typed
      have hlen1 : Not (aI64VecLenTyped mt < 10) := by omega
      have hlen2 : Not (aI64VecLenTyped zip_checked_zip_meta_new_typed < 10) := by omega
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
      . simp only [hbad, reduceDIte]
        exact metaEq10_fail mt zip_checked_zip_meta_new_typed hmt hnew _
      . simp only [hbad, Bool.false_eq_true, reduceDIte]
        have hpe := parse_eocd_metaEq10 buf start (end_ - start) flags mt zip_checked_zip_meta_new_typed hmt hnew
        have h0 := metaEq10_get_i64 hpe 0 (by omega) (by omega)
        by_cases hpe0 : zip_checked_get_i64_typed
            (zip_checked_parse_eocd_into_typed buf start (end_ - start) flags zip_checked_zip_meta_new_typed) 0 < 0
        . have hpe0' : zip_checked_get_i64_typed
              (zip_checked_parse_eocd_into_typed buf start (end_ - start) flags mt) 0 < 0 := by omega
          simp only [hpe0, hpe0', reduceDIte]; exact hpe
        . have hpe0' : Not (zip_checked_get_i64_typed
              (zip_checked_parse_eocd_into_typed buf start (end_ - start) flags mt) 0 < 0) := by omega
          simp only [hpe0, hpe0', reduceDIte]
          unfold zip_checked_validate_archive_after_eocd_typed
          have h1 := metaEq10_get_i64 hpe 1 (by omega) (by omega)
          have h2 := metaEq10_get_i64 hpe 2 (by omega) (by omega)
          have h3 := metaEq10_get_i64 hpe 3 (by omega) (by omega)
          have h4 := metaEq10_get_i64 hpe 4 (by omega) (by omega)
          have h5 := metaEq10_get_i64 hpe 5 (by omega) (by omega)
          have h9 := metaEq10_get_i64 hpe 9 (by omega) (by omega)
          dsimp only
          generalize hp1 : zip_checked_parse_eocd_into_typed buf start (end_ - start) flags mt = pe1
              at hpe h1 h2 h3 h4 h5 h9 |-
          generalize hp2 : zip_checked_parse_eocd_into_typed buf start (end_ - start) flags
              zip_checked_zip_meta_new_typed = pe2 at hpe h1 h2 h3 h4 h5 h9 |-
          by_cases hcd : ((decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe2 2)
              (zip_checked_get_i64_typed pe2 3) < 0)) ||
              !(decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe2 2)
              (zip_checked_get_i64_typed pe2 3) = zip_checked_get_i64_typed pe2 5))) = true
          . have hcd' : ((decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe1 2)
                (zip_checked_get_i64_typed pe1 3) < 0)) ||
                !(decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe1 2)
                (zip_checked_get_i64_typed pe1 3) = zip_checked_get_i64_typed pe1 5))) = true := by
              rwa [h2, h3, h5]
            simp only [hcd, hcd', reduceDIte]; exact metaEq10_fail pe1 pe2 hpe.1 hpe.2.1 _
          . have hcd' : Not (((decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe1 2)
                (zip_checked_get_i64_typed pe1 3) < 0)) ||
                !(decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe1 2)
                (zip_checked_get_i64_typed pe1 3) = zip_checked_get_i64_typed pe1 5))) = true) := by
              rwa [h2, h3, h5]
            simp only [hcd, hcd', Bool.false_eq_true, reduceDIte]
            by_cases htn : zip_checked_get_i64_typed pe2 1 < 0
            . have htn' : zip_checked_get_i64_typed pe1 1 < 0 := by omega
              simp only [htn, htn', reduceDIte]; exact metaEq10_fail pe1 pe2 hpe.1 hpe.2.1 _
            . have htn' : Not (zip_checked_get_i64_typed pe1 1 < 0) := by omega
              simp only [htn, htn', reduceDIte]
              by_cases hme : zip_checked_get_i64_typed pe2 1 > max_entries
              . have hme' : zip_checked_get_i64_typed pe1 1 > max_entries := by omega
                simp only [hme, hme', reduceDIte]; exact metaEq10_fail pe1 pe2 hpe.1 hpe.2.1 _
              . have hme' : Not (zip_checked_get_i64_typed pe1 1 > max_entries) := by omega
                simp only [hme, hme', reduceDIte]
                by_cases hz : zip_checked_get_i64_typed pe2 1 = 0
                . have hz' : zip_checked_get_i64_typed pe1 1 = 0 := by omega
                  simp only [hz, hz', reduceDIte]
                  rw [h2, h3, h4, h9]
                  apply metaEq10_dite; . intro _; exact metaEq10_fail pe1 pe2 hpe.1 hpe.2.1 _
                  intro _; apply metaEq10_dite; . intro _; exact metaEq10_fail pe1 pe2 hpe.1 hpe.2.1 _
                  intro _; exact metaEq10_write pe1 pe2 hpe.1 hpe.2.1 _ _ _ _ _ _ _ _ _ _
                . have hz' : Not (zip_checked_get_i64_typed pe1 1 = 0) := by omega
                  simp only [hz, hz', reduceDIte]
                  have hr2 : ((zip_checked_get_i64_typed pe2 1 + 1).toNat : Int) = zip_checked_get_i64_typed pe2 1 +
                      1 := by omega
                  have hsc := scan_cd_loop_metaEq10 (zip_checked_get_i64_typed pe2 1 + 1).toNat
                    buf start (end_ - start)
                    (zip_checked_get_i64_typed pe2 2) (zip_checked_get_i64_typed pe2 3)
                    (zip_checked_get_i64_typed pe2 5) (zip_checked_get_i64_typed pe2 4)
                    (zip_checked_get_i64_typed pe2 1) flags max_total max_ratio
                    (zip_checked_get_i64_typed pe2 2) 0 0 0 0 0
                    (zip_checked_get_i64_typed pe2 9) pe1 pe2 hpe.1 hpe.2.1
                  simpa only [h1, h2, h3, h4, h5, h9, hr2] using hsc
    exact And.intro (metaEq10_rc heq10) heq10.2.2
#print axioms zip_wrapper_propagation_exact

/-- Universal Theorem 11: GPBF encryption/data-descriptor gate (`-8`), host-agnostic POSIX mode gate
    (`-11`), and symlink target validation (`-11` non-STORED, `-10` unsafe target). -/
theorem zip_gpbf_and_unix_mode_gates (gpbf flags ext_attr : Int) :
    (Not (aFxAndInt gpbf 8257 = 0) -> zip_checked_check_gpbf_typed gpbf flags = -8) /\
    (zip_checked_flag_set_p_typed gpbf 8 = true ->
     zip_checked_flag_set_p_typed flags 4 = false ->
      zip_checked_check_gpbf_typed gpbf flags = -8) /\
    (aFxAndInt gpbf 8257 = 0 ->
     (zip_checked_flag_set_p_typed gpbf 8 = false \/ zip_checked_flag_set_p_typed flags 4 = true) ->
      zip_checked_check_gpbf_typed gpbf flags = 0) /\
    ((let ft := aFxAndInt (aFxShrInt ext_attr 16) 61440
      ft = 0 \/ ft = 32768 \/ ft = 16384) ->
      zip_checked_unix_mode_ok_p_typed ext_attr flags = true) /\
    (aFxAndInt (aFxShrInt ext_attr 16) 61440 = 40960 ->
      zip_checked_unix_symlink_p_typed ext_attr = true /\
      zip_checked_unix_mode_ok_p_typed ext_attr flags = zip_checked_flag_set_p_typed flags 16) /\
    ((let ft := aFxAndInt (aFxShrInt ext_attr 16) 61440
      Not (ft = 0) /\ Not (ft = 32768) /\ Not (ft = 16384) /\ Not (ft = 40960)) ->
      zip_checked_unix_mode_ok_p_typed ext_attr flags = false) /\
    (forall buf : List Int, forall start data_off method comp : Int,
      zip_checked_unix_symlink_p_typed ext_attr = true ->
      (Not (method = 0) -> zip_checked_check_symlink_target_typed buf start data_off method comp ext_attr = -11) /\
      (method = 0 -> zip_checked_zip_path_safe_p_typed buf (start + data_off) comp = false ->
        zip_checked_check_symlink_target_typed buf start data_off method comp ext_attr = -10)) := by
  and_intros
  . intro henc
    unfold zip_checked_check_gpbf_typed
    simp only [decide_eq_false henc, Bool.not_false, reduceDIte]
  . intro hdd hno
    unfold zip_checked_check_gpbf_typed
    by_cases henc : aFxAndInt gpbf 8257 = 0
    . simp only [henc, decide_true, Bool.not_true, Bool.false_eq_true, hdd, hno, Bool.not_false, reduceDIte]
    . simp only [decide_eq_false henc, Bool.not_false, reduceDIte]
  . intro hnoenc hok
    unfold zip_checked_check_gpbf_typed
    simp only [hnoenc, decide_true, Bool.not_true, Bool.false_eq_true, reduceDIte]
    rcases hok with h | h
    . simp only [h, Bool.false_eq_true, reduceDIte]
    . simp only [h, Bool.not_true, dite_eq_ite, ite_self, Bool.false_eq_true, reduceIte]
  . intro hok
    unfold zip_checked_unix_mode_ok_p_typed
    dsimp only
    rcases hok with h | h | h <;> rw [h] <;> simp only [decide_true, Bool.true_or, Bool.or_true, reduceDIte]
  . intro hsym
    constructor
    . unfold zip_checked_unix_symlink_p_typed
      simp only [hsym, decide_true]
    . unfold zip_checked_unix_mode_ok_p_typed
      dsimp only
      rw [hsym]
      simp only [show Not ((40960 : Int) = 0) by decide, show Not ((40960 : Int) = 32768) by decide,
                 show Not ((40960 : Int) = 16384) by decide, decide_false, Bool.or_self,
                 Bool.false_eq_true, reduceDIte]
  . intro hbad
    have h0 := hbad.1; have hreg := hbad.2.1; have hdir := hbad.2.2.1; have hlnk := hbad.2.2.2
    unfold zip_checked_unix_mode_ok_p_typed
    dsimp only
    have hc1 : (((decide (aFxAndInt (aFxShrInt ext_attr 16) 61440 = 0)) ||
                 (decide (aFxAndInt (aFxShrInt ext_attr 16) 61440 = 32768))) ||
                (decide (aFxAndInt (aFxShrInt ext_attr 16) 61440 = 16384))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; exact And.intro (And.intro h0 hreg) hdir
    rw [hc1]
    simp only [Bool.false_eq_true, hlnk, reduceDIte]
  . intro buf start data_off method comp hsym
    constructor
    . intro hne
      unfold zip_checked_check_symlink_target_typed
      simp only [hsym, Bool.not_true, Bool.false_eq_true, decide_eq_false hne, Bool.not_false, reduceDIte]
    . intro h0 hbad
      unfold zip_checked_check_symlink_target_typed
      simp only [hsym, h0, hbad, Bool.not_true, Bool.false_eq_true, decide_true, Bool.not_false, reduceDIte]
#print axioms zip_gpbf_and_unix_mode_gates

/-- Universal Theorem 12: LFH vs CD cross-validation: OOB/bad-signature LFHs return `-6`, and any LFH/CD
    mismatch on GPBF, method, name, CRC-32, or sizes returns `-7`. -/
theorem zip_lfh_cd_cross_validation_impossibility
    (buf : List Int) (start cd_off lfh_off flags cd_gpbf cd_method cd_crc cd_comp cd_uncomp cd_name_abs cd_nlen : Int) :
    ((lfh_off < 0 \/ lfh_off > cd_off \/ cd_off - lfh_off < 30) ->
      zip_checked_validate_lfh_typed buf start cd_off lfh_off flags cd_gpbf cd_method cd_crc cd_comp cd_uncomp
          cd_name_abs cd_nlen = -6) /\
    (0 <= lfh_off -> lfh_off <= cd_off -> 30 <= cd_off - lfh_off ->
     Not (zip_checked_read_u32_typed buf (start + lfh_off) = 67324752) ->
      zip_checked_validate_lfh_typed buf start cd_off lfh_off flags cd_gpbf cd_method cd_crc cd_comp cd_uncomp
          cd_name_abs cd_nlen = -6) /\
    (0 <= lfh_off -> lfh_off <= cd_off -> 30 <= cd_off - lfh_off ->
     zip_checked_read_u32_typed buf (start + lfh_off) = 67324752 ->
     30 + zip_checked_read_u16_typed buf (start + lfh_off + 26) +
       zip_checked_read_u16_typed buf (start + lfh_off + 28) <= cd_off - lfh_off ->
     (Not (zip_checked_read_u16_typed buf (start + lfh_off + 6) = cd_gpbf) \/
      Not (zip_checked_read_u16_typed buf (start + lfh_off + 8) = cd_method) \/
      Not (zip_checked_read_u16_typed buf (start + lfh_off + 26) = cd_nlen) \/
      zip_checked_slice_eq_p_typed buf (start + lfh_off + 30) cd_name_abs cd_nlen = false) ->
      zip_checked_validate_lfh_typed buf start cd_off lfh_off flags cd_gpbf cd_method cd_crc cd_comp cd_uncomp
          cd_name_abs cd_nlen = -7) /\
    (forall labs lex_s lex_l data_end : Int,
     zip_checked_find_z64_extra_typed buf lex_s lex_l = -2 ->
     Not (zip_checked_read_u32_typed buf (labs + 18) = 4294967295) ->
     Not (zip_checked_read_u32_typed buf (labs + 22) = 4294967295) ->
     (Not (zip_checked_read_u32_typed buf (labs + 14) = cd_crc) \/
      Not (zip_checked_read_u32_typed buf (labs + 18) = cd_comp) \/
      Not (zip_checked_read_u32_typed buf (labs + 22) = cd_uncomp)) ->
      zip_checked_check_lfh_sizes_and_dd_typed buf start labs lex_s lex_l data_end cd_off flags false cd_crc cd_comp
          cd_uncomp = -7) /\
    (forall labs lex_s lex_l data_end : Int, forall has_dd : Bool,
     (zip_checked_find_z64_extra_typed buf lex_s lex_l = -3 \/
      zip_checked_find_z64_extra_typed buf lex_s lex_l = -10) ->
      zip_checked_check_lfh_sizes_and_dd_typed buf start labs lex_s lex_l data_end cd_off flags has_dd cd_crc cd_comp
          cd_uncomp =
        zip_checked_find_z64_extra_typed buf lex_s lex_l) := by
  unfold zip_checked_validate_lfh_typed zip_checked_check_lfh_sizes_and_dd_typed
  dsimp only; grind
#print axioms zip_lfh_cd_cross_validation_impossibility

/-- Universal Theorem 13: overlapping/out-of-order LFH impossibility: `entry-min-lfh-off` enforces
    `prev_end <= lfh_off` and `finish-entry-into` fails closed with `-12` when `lfh_off < min_lfh_off`. -/
theorem zip_overlapping_lfh_impossibility
    (buf : List Int) (start cd_off cabs next_cd flags max_ratio min_lfh_off
     gpbf method crc nlen ext_attr name_off idx prev_end : Int) (mt : List Int) :
    (Not (idx = 0) -> zip_checked_entry_min_lfh_off_typed idx flags prev_end = prev_end) /\
    (min_lfh_off > 0 -> zip_checked_get_i64_typed mt 1 < min_lfh_off ->
      zip_checked_finish_entry_into_typed buf start cd_off cabs next_cd flags max_ratio min_lfh_off
        gpbf method crc nlen ext_attr name_off mt = zip_checked_meta_fail_typed mt (-12)) := by
  unfold zip_checked_entry_min_lfh_off_typed zip_checked_finish_entry_into_typed
  dsimp only; grind
#print axioms zip_overlapping_lfh_impossibility

private theorem scan_cd_loop_mono_max_total (k : Nat) :
    forall (buf : List Int) (start span cd_off cd_sz cd_end eocd_off t_ent flags u1 u2 mr
       cd_pos idx first_lfh prev_end tc tu fs : Int) (mt : List Int),
    10 <= aI64VecLenTyped mt -> u1 <= u2 ->
    zip_checked_get_i64_typed
      (zip_checked_scan_cd_loop_typed buf start span cd_off cd_sz cd_end eocd_off t_ent flags u1 mr
        cd_pos idx first_lfh prev_end tc tu fs mt (k : Int) (by omega)) 0 >= 0 ->
    zip_checked_scan_cd_loop_typed buf start span cd_off cd_sz cd_end eocd_off t_ent flags u2 mr
      cd_pos idx first_lfh prev_end tc tu fs mt (k : Int) (by omega) =
    zip_checked_scan_cd_loop_typed buf start span cd_off cd_sz cd_end eocd_off t_ent flags u1 mr
      cd_pos idx first_lfh prev_end tc tu fs mt (k : Int) (by omega) := by
  induction k with
  | zero =>
    intro buf start span cd_off cd_sz cd_end eocd_off t_ent flags u1 u2 mr cd_pos idx first_lfh prev_end tc tu fs mt _
        _ _
    unfold zip_checked_scan_cd_loop_typed; rfl
  | succ m ih =>
    intro buf start span cd_off cd_sz cd_end eocd_off t_ent flags u1 u2 mr cd_pos idx first_lfh prev_end tc tu fs mt
        hmt hu hok
    unfold zip_checked_scan_cd_loop_typed at hok |-
    by_cases hdone : idx >= t_ent
    . simp only [hdone, reduceDIte]
    . simp only [hdone, show Not (((m + 1 : Nat) : Int) <= 0) by omega, reduceDIte] at hok |-
      have hm1_len_orig : 10 <= aI64VecLenTyped
          (zip_checked_validate_entry_core_into_typed buf start cd_off cd_end cd_pos flags mr
            (zip_checked_entry_min_lfh_off_typed idx flags prev_end) mt) :=
        (validate_entry_core_metaEq10 buf start cd_off cd_end cd_pos flags mr
          (zip_checked_entry_min_lfh_off_typed idx flags prev_end) mt mt hmt hmt).1
      generalize hm1_eq : zip_checked_validate_entry_core_into_typed buf start cd_off cd_end cd_pos flags mr
        (zip_checked_entry_min_lfh_off_typed idx flags prev_end) mt = m1 at hm1_len_orig hok |-
      by_cases hnext : zip_checked_get_i64_typed m1 0 < 0
      . simp only [hnext, reduceDIte]
      . simp only [hnext, reduceDIte] at hok |-
        generalize hntc : zip_checked_add_bounded_typed tc (zip_checked_get_i64_typed m1 4) = ntc at hok |-
        generalize hntu : zip_checked_add_bounded_typed tu (zip_checked_get_i64_typed m1 5) = ntu at hok |-
        by_cases hcap1 : (((decide (ntc < 0)) || (decide (ntu < 0))) || (decide (ntu > u1))) = true
        . simp only [hcap1, reduceDIte] at hok
          exfalso
          have hfail0 := ((zip_meta_fail_and_undersized_hygiene m1 (-13)).2.2 hm1_len_orig).2.1
          have hfl := (zip_meta_fail_and_undersized_hygiene m1 (-13)).2.1
          unfold zip_checked_get_i64_typed at hok
          rw [hfl] at hok
          simp only [show ((decide ((0 : Int) >= 0)) && (decide ((0 : Int) < aI64VecLenTyped m1))) = true by
                       simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, reduceDIte] at hok
          rw [hfail0] at hok; omega
        . have hcap1f : (((decide (ntc < 0)) || (decide (ntu < 0))) || (decide (ntu > u1))) = false :=
            Bool.eq_false_iff.mpr hcap1
          have hcap2f : (((decide (ntc < 0)) || (decide (ntu < 0))) || (decide (ntu > u2))) = false := by
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hcap1f |-
            omega
          simp only [hcap1f, hcap2f, Bool.false_eq_true, reduceDIte] at hok |-
          have hsub : ((m + 1 : Nat) : Int) - 1 = (m : Int) := by omega
          simpa only [hsub] using ih buf start span cd_off cd_sz cd_end eocd_off t_ent flags u1 u2 mr
            (zip_checked_get_i64_typed m1 0) (idx + 1)
            (zip_checked_pick_first_lfh_typed idx (zip_checked_get_i64_typed m1 1) first_lfh)
            (zip_checked_get_i64_typed m1 2) ntc ntu
            (zip_checked_update_entry_features_typed buf (start + cd_pos) idx (zip_checked_get_i64_typed m1 1) fs)
            m1 hm1_len_orig hu (by simpa only [hsub] using hok)

/-- Universal Theorem 14: policy-cap monotonicity: raising `max-entries`, `max-total-uncomp`, or
    `max-ratio` never invalidates a valid archive and preserves its exact return code. -/
theorem zip_caps_monotonicity
    (buf : List Int) (start end_ flags m1 m2 u1 u2 mr : Int) :
    (m1 <= m2 -> m2 <= 65536 ->
     zip_checked_zip_validate_archive_typed buf start end_ flags m1 u1 mr >= 0 ->
      zip_checked_zip_validate_archive_typed buf start end_ flags m2 u1 mr =
      zip_checked_zip_validate_archive_typed buf start end_ flags m1 u1 mr) /\
    (u1 <= u2 -> u2 <= zip_checked_max_fixnum_typed ->
     zip_checked_zip_validate_archive_typed buf start end_ flags m1 u1 mr >= 0 ->
      zip_checked_zip_validate_archive_typed buf start end_ flags m1 u2 mr =
      zip_checked_zip_validate_archive_typed buf start end_ flags m1 u1 mr) /\
    (forall comp uncomp r1 r2 : Int,
     0 <= comp -> 0 <= uncomp -> 0 < r1 -> r1 <= r2 ->
     zip_checked_ratio_exceeded_p_typed comp uncomp r1 = false ->
      zip_checked_ratio_exceeded_p_typed comp uncomp r2 = false) := by
  have hnew10 : aI64VecLenTyped zip_checked_zip_meta_new_typed = 10 := by decide
  refine And.intro ?_ (And.intro ?_ ?_)
  . intro hm12 hm2 hok
    have hgood : Not (start < 0 \/ end_ < start \/ end_ > aU8VecLenTyped buf \/
        flags < 0 \/ flags > 31 \/ m1 < 1 \/ m1 > 65536 \/
        u1 < 0 \/ u1 > zip_checked_max_fixnum_typed \/ mr < 0 \/ mr > 1048576) := by
      intro hbad
      have hneg := (zip_validate_bad_args_and_undersized_meta_rejected buf start end_ flags m1 u1 mr
        zip_checked_zip_meta_new_typed).2.1 hbad
      rw [hneg.1] at hok; omega
    have hcb : zip_checked_check_bounds_typed (aU8VecLenTyped buf) start end_ = true := by
      have hbn : 0 <= aU8VecLenTyped buf := Int.natCast_nonneg _
      unfold zip_checked_check_bounds_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : zip_checked_zip_flags_valid_p_typed flags = true := by
      unfold zip_checked_zip_flags_valid_p_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    unfold zip_checked_zip_validate_archive_typed zip_checked_zip_validate_archive_into_typed at hok |-
    simp only [hcb, hfv, hnew10, Bool.not_true, Bool.false_eq_true, reduceDIte,
               show Not (m1 < 1) by omega, show Not (m1 > 65536) by omega,
               show Not (m2 < 1) by omega, show Not (m2 > 65536) by omega,
               show Not (u1 < 0) by omega, show Not (u1 > zip_checked_max_fixnum_typed) by omega,
               show Not (mr < 0) by omega, show Not (mr > 1048576) by omega,
               show Not ((10 : Int) < 10) by omega, decide_false] at hok |-
    have hpe10 : 10 <= aI64VecLenTyped
        (zip_checked_parse_eocd_into_typed buf start (end_ - start) flags zip_checked_zip_meta_new_typed) :=
      (parse_eocd_metaEq10 buf start (end_ - start) flags zip_checked_zip_meta_new_typed
        zip_checked_zip_meta_new_typed (by omega) (by omega)).1
    generalize hpe_eq : zip_checked_parse_eocd_into_typed buf start (end_ - start) flags
        zip_checked_zip_meta_new_typed = pe at hpe10 hok |-
    by_cases hpe0 : zip_checked_get_i64_typed pe 0 < 0
    . simp only [hpe0, reduceDIte]
    . simp only [hpe0, reduceDIte] at hok |-
      unfold zip_checked_validate_archive_after_eocd_typed at hok |-
      by_cases hcd : (((decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe 2)
          (zip_checked_get_i64_typed pe 3) < 0)) ||
          (!(decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe 2)
          (zip_checked_get_i64_typed pe 3) = zip_checked_get_i64_typed pe 5)))) = true)
      . simp only [hcd, reduceDIte]
      . simp only [hcd, Bool.false_eq_true, reduceDIte] at hok |-
        by_cases htn : zip_checked_get_i64_typed pe 1 < 0
        . simp only [htn, reduceDIte]
        . simp only [htn, reduceDIte] at hok |-
          by_cases hgt1 : zip_checked_get_i64_typed pe 1 > m1
          . simp only [hgt1, reduceDIte] at hok
            have hfail := ((zip_meta_fail_and_undersized_hygiene pe (-13)).2.2 hpe10).1
            rw [hfail] at hok; omega
          . have hgt2 : Not (zip_checked_get_i64_typed pe 1 > m2) := by omega
            simp only [hgt1, hgt2, reduceDIte]
  . intro hu12 hu2 hok
    have hgood : Not (start < 0 \/ end_ < start \/ end_ > aU8VecLenTyped buf \/
        flags < 0 \/ flags > 31 \/ m1 < 1 \/ m1 > 65536 \/
        u1 < 0 \/ u1 > zip_checked_max_fixnum_typed \/ mr < 0 \/ mr > 1048576) := by
      intro hbad
      have hneg := (zip_validate_bad_args_and_undersized_meta_rejected buf start end_ flags m1 u1 mr
        zip_checked_zip_meta_new_typed).2.1 hbad
      rw [hneg.1] at hok; omega
    have hcb : zip_checked_check_bounds_typed (aU8VecLenTyped buf) start end_ = true := by
      have hbn : 0 <= aU8VecLenTyped buf := Int.natCast_nonneg _
      unfold zip_checked_check_bounds_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : zip_checked_zip_flags_valid_p_typed flags = true := by
      unfold zip_checked_zip_flags_valid_p_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    unfold zip_checked_zip_validate_archive_typed zip_checked_zip_validate_archive_into_typed at hok |-
    simp only [hcb, hfv, hnew10, Bool.not_true, Bool.false_eq_true, reduceDIte,
               show Not (m1 < 1) by omega, show Not (m1 > 65536) by omega,
               show Not (u1 < 0) by omega, show Not (u1 > zip_checked_max_fixnum_typed) by omega,
               show Not (u2 < 0) by omega, show Not (u2 > zip_checked_max_fixnum_typed) by omega,
               show Not (mr < 0) by omega, show Not (mr > 1048576) by omega,
               show Not ((10 : Int) < 10) by omega, decide_false] at hok |-
    have hpe10 : 10 <= aI64VecLenTyped
        (zip_checked_parse_eocd_into_typed buf start (end_ - start) flags zip_checked_zip_meta_new_typed) :=
      (parse_eocd_metaEq10 buf start (end_ - start) flags zip_checked_zip_meta_new_typed
        zip_checked_zip_meta_new_typed (by omega) (by omega)).1
    generalize hpe_eq : zip_checked_parse_eocd_into_typed buf start (end_ - start) flags
        zip_checked_zip_meta_new_typed = pe at hpe10 hok |-
    by_cases hpe0 : zip_checked_get_i64_typed pe 0 < 0
    . simp only [hpe0, reduceDIte]
    . simp only [hpe0, reduceDIte] at hok |-
      unfold zip_checked_validate_archive_after_eocd_typed at hok |-
      by_cases hcd : (((decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe 2)
          (zip_checked_get_i64_typed pe 3) < 0)) ||
          (!(decide (zip_checked_add_bounded_typed (zip_checked_get_i64_typed pe 2)
          (zip_checked_get_i64_typed pe 3) = zip_checked_get_i64_typed pe 5)))) = true)
      . simp only [hcd, reduceDIte]
      . simp only [hcd, Bool.false_eq_true, reduceDIte] at hok |-
        by_cases htn : zip_checked_get_i64_typed pe 1 < 0
        . simp only [htn, reduceDIte]
        . simp only [htn, reduceDIte] at hok |-
          by_cases hgt : zip_checked_get_i64_typed pe 1 > m1
          . simp only [hgt, reduceDIte]
          . simp only [hgt, reduceDIte] at hok |-
            by_cases hz : zip_checked_get_i64_typed pe 1 = 0
            . simp only [hz, reduceDIte]
            . simp only [hz, reduceDIte] at hok |-
              let r := zip_checked_get_i64_typed pe 1 + 1
              have hr : (r.toNat : Int) = r := by omega
              have hsc_len : 10 <= aI64VecLenTyped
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
                    (zip_checked_get_i64_typed pe 2) 0 0 0 0 0 (zip_checked_get_i64_typed pe 9) pe r (by omega)) 0 >=
                        0 := by
                unfold zip_checked_zip_meta_rc_typed at hok
                split at hok
                . omega
                . exact hok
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
  . intro comp uncomp r1 r2 hc hu hr1 hr12 hok1
    by_cases hc0 : comp = 0
    . subst hc0
      by_cases hu0 : uncomp = 0
      . subst hu0
        unfold zip_checked_ratio_exceeded_p_typed
        have h1 : ((decide ((0 : Int) = 0)) && (decide ((0 : Int) > 0))) = false := by decide
        have h2 : ((decide (r2 <= 0)) || (decide ((0 : Int) = 0))) = true := by
          simp only [decide_true, Bool.or_true]
        rw [h1, h2]; simp only [Bool.false_eq_true, reduceDIte]
      . exfalso
        have ht := (zip_ratio_exceeded_overflow_free_exact 0 uncomp r1 (by omega) hu (by omega)).1 rfl (by omega)
        rw [ht] at hok1; exact Bool.noConfusion hok1
    . have hcpos : 0 < comp := by omega
      have hiff1 := (zip_ratio_exceeded_overflow_free_exact comp uncomp r1 hc hu (by omega)).2.1 hr1 hcpos
      have hiff2 := (zip_ratio_exceeded_overflow_free_exact comp uncomp r2 hc hu (by omega)).2.1 (by omega) hcpos
      have hle1 : uncomp <= comp * r1 := by
        by_cases hgt : uncomp > comp * r1
        . have ht := hiff1.mpr hgt; rw [ht] at hok1; exact False.elim (Bool.noConfusion hok1)
        . omega
      have hmul : comp * r1 <= comp * r2 := Int.mul_le_mul_of_nonneg_left hr12 hc
      by_cases ht2 : zip_checked_ratio_exceeded_p_typed comp uncomp r2 = true
      . have hgt2 := hiff2.mp ht2; omega
      . exact Bool.eq_false_iff.mpr ht2
#print axioms zip_caps_monotonicity

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem put_u8_len (out : List Int) (wp b : Int) :
    aU8VecLenTyped (zip_checked_put_u8_typed out wp b) = aU8VecLenTyped out := by
  unfold zip_checked_put_u8_typed; split
  . exact u8Len_set out wp b
  . rfl

private theorem put_u8_get_same (out : List Int) (wp b : Int)
    (h0 : 0 <= wp) (h1 : wp < aU8VecLenTyped out) (hb0 : 0 <= b) (hb1 : b <= 255) :
    zip_checked_get_u8_typed (zip_checked_put_u8_typed out wp b) wp = b := by
  have hcond : ((((decide (wp >= 0)) && (decide (wp < aU8VecLenTyped out))) &&
                 (decide (b >= 0))) && (decide (b <= 255))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  unfold zip_checked_put_u8_typed
  simp only [hcond, reduceDIte]
  unfold zip_checked_get_u8_typed
  rw [u8Len_set]
  simp only [show ((decide (wp >= 0)) && (decide (wp < aU8VecLenTyped out))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, reduceDIte]
  rw [show aU8VecLenTyped out = (out.length : Int) from Int.ofNat_eq_natCast _] at h1
  unfold aU8VecRefTyped aU8VecSetTyped aU8Wrap
  have hlt : wp.toNat < out.length := by omega
  simp only [show Not (wp < 0) by omega, reduceIte, List.getElem?_set_self hlt, Option.getD_some]
  omega

private theorem put_u8_get_ne (out : List Int) (wp j b : Int) (hne : Not (j = wp)) :
    zip_checked_get_u8_typed (zip_checked_put_u8_typed out wp b) j =
      zip_checked_get_u8_typed out j := by
  unfold zip_checked_put_u8_typed
  split
  . rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    unfold zip_checked_get_u8_typed
    rw [u8Len_set]
    by_cases hj : ((decide (j >= 0)) && (decide (j < aU8VecLenTyped out))) = true
    . simp only [hj, reduceDIte]
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hj
      unfold aU8VecRefTyped aU8VecSetTyped
      simp only [show Not (wp < 0) by omega, show Not (j < 0) by omega, reduceIte,
                 List.getElem?_set_ne (show Not (wp.toNat = j.toNat) by omega)]
    . simp only [hj, Bool.false_eq_true, reduceDIte]
  . rfl

private theorem aFxWrap_of_u32 (x : Int) (h0 : 0 <= x) (h1 : x < 4294967296) :
    aFxWrap x = x := by
  unfold aFxWrap aFxModVal aFxHalf
  have hmod : Int.emod x 2305843009213693952 = x := Int.emod_eq_of_lt h0 (by omega)
  dsimp only
  rw [hmod]
  simp only [show Not (x >= 1152921504606846976) by omega, reduceIte]

private theorem aFxXorInt_u32 (a b : Int) (ha0 : 0 <= a) (ha1 : a < 4294967296)
    (hb0 : 0 <= b) (hb1 : b < 4294967296) :
    0 <= aFxXorInt a b /\ aFxXorInt a b < 4294967296 := by
  unfold aFxXorInt aFxModVal
  have hma : Int.emod a 2305843009213693952 = a := Int.emod_eq_of_lt ha0 (by omega)
  have hmb : Int.emod b 2305843009213693952 = b := Int.emod_eq_of_lt hb0 (by omega)
  rw [hma, hmb]
  have hlt : a.toNat ^^^ b.toNat < 2 ^ 32 := Nat.xor_lt_two_pow (by omega) (by omega)
  rw [Int.ofNat_eq_natCast]
  have hlt' : ((a.toNat ^^^ b.toNat : Nat) : Int) < 4294967296 := by omega
  rw [aFxWrap_of_u32 _ (by omega) hlt']
  exact And.intro (by omega) hlt'

private theorem crc32_bit_u32 (c : Int) (hc0 : 0 <= c) (hc1 : c < 4294967296) :
    0 <= zip_checked_crc32_bit_typed c /\ zip_checked_crc32_bit_typed c < 4294967296 := by
  have hshr : 0 <= aFxShrInt c 1 /\ aFxShrInt c 1 < 4294967296 := by
    unfold aFxShrInt
    rw [aFxWrap_of_u32 1 (by omega) (by omega), aFxWrap_of_u32 c hc0 hc1]
    have hq : Int.fdiv c 2 = c / 2 := by
      simp only [Int.fdiv_eq_ediv, show (0 : Int) <= 2 by omega, true_or, reduceIte, Int.sub_zero]
    simp only [show (Int.emod 1 64).toNat = 1 by decide, Int.pow_one, hq]
    rw [aFxWrap_of_u32 (c / 2) (by omega) (by omega)]
    omega
  unfold zip_checked_crc32_bit_typed
  split
  . exact aFxXorInt_u32 (aFxShrInt c 1) 3988292384 hshr.1 hshr.2 (by omega) (by omega)
  . exact hshr

private theorem crc32_byte_u32 (c b : Int) (hc0 : 0 <= c) (hc1 : c < 4294967296)
    (hb0 : 0 <= b) (hb1 : b < 256) :
    0 <= zip_checked_crc32_byte_typed c b /\ zip_checked_crc32_byte_typed c b < 4294967296 := by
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
    forall (buf : List Int) (i crc : Int),
    0 <= crc -> crc < 4294967296 ->
    0 <= zip_checked_crc32_loop_typed buf i crc (k : Int) (by omega) /\
    zip_checked_crc32_loop_typed buf i crc (k : Int) (by omega) < 4294967296 := by
  induction k with
  | zero =>
    intro buf i crc hc0 hc1
    unfold zip_checked_crc32_loop_typed
    simp only [show ((0 : Nat) : Int) <= 0 by omega, reduceDIte]
    exact aFxXorInt_u32 crc 4294967295 hc0 hc1 (by omega) (by omega)
  | succ m ih =>
    intro buf i crc hc0 hc1
    unfold zip_checked_crc32_loop_typed
    simp only [show Not (((m + 1 : Nat) : Int) <= 0) by omega, reduceDIte]
    have hb := get_u8_range buf i
    have hnb := crc32_byte_u32 crc (zip_checked_get_u8_typed buf i) hc0 hc1 hb.1 hb.2
    have hsub : ((m + 1 : Nat) : Int) - 1 = (m : Int) := by omega
    simpa only [hsub] using ih buf (i + 1) _ hnb.1 hnb.2

/-- Universal Theorem 15: little-endian integer bounds, exact `write-u16`/`read-u16` round-trip, and
    `zip-crc32` range safety (`-1` iff OOB span, else `0 <= crc < 2^32`). -/
theorem zip_le_int_and_crc32_bounds (buf dst : List Int) (off pos slen wp v : Int) :
    (0 <= zip_checked_get_u8_typed buf off /\ zip_checked_get_u8_typed buf off < 256) /\
    (0 <= zip_checked_read_u16_typed buf off /\ zip_checked_read_u16_typed buf off < 65536) /\
    (0 <= zip_checked_read_u32_typed buf off /\ zip_checked_read_u32_typed buf off < 4294967296) /\
    (0 <= wp -> wp + 2 <= aU8VecLenTyped dst -> 0 <= v -> v < 65536 ->
      zip_checked_read_u16_typed (zip_checked_write_u16_typed dst wp v) wp = v) /\
    (zip_checked_check_span_typed (aU8VecLenTyped buf) pos slen = false ->
      zip_checked_zip_crc32_typed buf pos slen = -1) /\
    (zip_checked_check_span_typed (aU8VecLenTyped buf) pos slen = true ->
      0 <= zip_checked_zip_crc32_typed buf pos slen /\
      zip_checked_zip_crc32_typed buf pos slen < 4294967296) := by
  have h0 := get_u8_range buf off
  have h1 := get_u8_range buf (off + 1)
  have h2 := get_u8_range buf (off + 2)
  have h3 := get_u8_range buf (off + 3)
  refine And.intro h0 (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ ?_))))
  . unfold zip_checked_read_u16_typed; omega
  . unfold zip_checked_read_u32_typed; omega
  . intro hwp0 hwp1 hv0 hv1
    have hlo : aFxAndInt v 255 = v % 256 := by
      unfold aFxAndInt aFxModVal
      have hmv : Int.emod v 2305843009213693952 = v := Int.emod_eq_of_lt hv0 (by omega)
      rw [hmv]
      have h255 : (Int.emod 255 2305843009213693952).toNat = 255 := by decide
      rw [h255, show v.toNat &&& 255 = v.toNat % 256 from Nat.and_two_pow_sub_one_eq_mod v.toNat 8,
          Int.ofNat_eq_natCast]
      have hlt : ((v.toNat % 256 : Nat) : Int) < 4294967296 := by omega
      rw [aFxWrap_of_u32 _ (by omega) hlt]; omega
    have hhi : aFxAndInt (aFxShrInt v 8) 255 = v / 256 := by
      have hshr : aFxShrInt v 8 = v / 256 := by
        unfold aFxShrInt
        rw [aFxWrap_of_u32 8 (by omega) (by omega), aFxWrap_of_u32 v hv0 (by omega)]
        simp only [show (Int.emod 8 64).toNat = 8 by decide, show ((2 : Int) ^ 8) = 256 by decide]
        have hq : Int.fdiv v 256 = v / 256 := by
          simp only [Int.fdiv_eq_ediv, show (0 : Int) <= 256 by omega, true_or, reduceIte, Int.sub_zero]
        rw [hq, aFxWrap_of_u32 (v / 256) (by omega) (by omega)]
      rw [hshr]
      unfold aFxAndInt aFxModVal
      have hmq : Int.emod (v / 256) 2305843009213693952 = v / 256 := Int.emod_eq_of_lt (by omega) (by omega)
      rw [hmq]
      have h255 : (Int.emod 255 2305843009213693952).toNat = 255 := by decide
      rw [h255, show (v / 256).toNat &&& 255 = (v / 256).toNat % 256 from Nat.and_two_pow_sub_one_eq_mod _ 8,
          Int.ofNat_eq_natCast]
      have hlt : (((v / 256).toNat % 256 : Nat) : Int) < 4294967296 := by omega
      rw [aFxWrap_of_u32 _ (by omega) hlt]; omega
    unfold zip_checked_read_u16_typed zip_checked_write_u16_typed
    rw [hlo, hhi]
    rw [put_u8_get_ne _ (wp + 1) wp _ (by omega)]
    rw [put_u8_get_same dst wp (v % 256) hwp0 (by omega) (by omega) (by omega)]
    rw [put_u8_get_same _ (wp + 1) (v / 256) (by omega) (by rw [put_u8_len]; omega) (by omega) (by omega)]
    omega
  . intro hsp
    unfold zip_checked_zip_crc32_typed
    simp only [hsp, Bool.not_false, reduceDIte]
  . intro hsp
    unfold zip_checked_zip_crc32_typed
    simp only [hsp, Bool.not_true, Bool.false_eq_true, reduceDIte]
    have hsl : 0 <= slen := by
      unfold zip_checked_check_span_typed at hsp
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hsp; omega
    have hk : (slen.toNat : Int) = slen := by omega
    simpa only [hk] using crc32_loop_u32 slen.toNat buf pos 4294967295 (by omega) (by omega)
#print axioms zip_le_int_and_crc32_bounds

/-! ## Section 3: Public Concrete End-to-End Extracted Witnesses (All 14 Error Codes -1..-14,
    ZIP64, Janus, Zip-Slip, Symlinks, Zip-Bombs, Single-Entry Inspection & STORED Round-Trip) -/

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

/-- Concrete Witness 16 (`-1`, `-2`): invalid flags/caps/meta (`-1`), truncated, trailing-garbage and
    multi-disk EOCDs (`-2`), and valid 22 B / 25 B empty archives (`22`, `25`). -/
theorem witness_err_neg1_and_neg2_args_eocd_trailing :
    let empty0 := mkEocd 0 0 0 0 0 0 []
    let emptyC := mkEocd 0 0 0 0 0 0 (strBytes "abc")
    let trailing := empty0 ++ [0]
    let multidisk := mkEocd 1 0 0 0 0 0 []
    zip_checked_zip_validate_archive_typed empty0 0 22 32 16 1024 100 = -1 /\
    zip_checked_zip_validate_archive_typed empty0 0 22 0 0 1024 100 = -1 /\
    zip_checked_zip_meta_rc_typed
      (zip_checked_zip_validate_archive_into_typed empty0 0 22 0 16 1024 100 [0, 0, 0]) = -1 /\
    zip_checked_zip_validate_archive_typed [80, 75, 5, 6] 0 4 0 16 1024 100 = -2 /\
    zip_checked_zip_validate_archive_typed trailing 0 23 0 16 1024 100 = -2 /\
    zip_checked_zip_validate_archive_typed multidisk 0 22 0 16 1024 100 = -2 /\
    zip_checked_zip_validate_archive_typed empty0 0 22 0 16 1024 100 = 22 /\
    zip_checked_zip_validate_archive_typed emptyC 0 25 0 16 1024 100 = 25 := by
  have hpin : zip_checked_parse_eocd_into_typed (mkEocd 0 0 0 0 0 0 [] ++ [0]) 0 23 0 zip_checked_zip_meta_new_typed =
      [-2, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by decide +kernel
  decide +kernel
#print axioms witness_err_neg1_and_neg2_args_eocd_trailing

/-- Concrete Witness 17 (`-3` & ZIP64): a complete ZIP64 archive is rejected (`-3`) without
    `FLAG-ALLOW-ZIP64` and accepted (`rc = 224`) with it; a malformed ZIP64 Locator returns `-3`. -/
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
    zip_checked_zip_validate_archive_typed z64 0 224 0 16 1024 100 = -3 /\
    zip_checked_zip_meta_rc_typed mtOk = 224 /\
    zip_checked_get_i64_typed mtOk 1 = 1 /\
    zip_checked_get_i64_typed mtOk 9 = 1 /\
    zip_checked_zip_validate_archive_typed badLoc 0 224 1 16 1024 100 = -3 := by
  decide +kernel
#print axioms witness_err_neg3_and_valid_zip64

/-- Concrete Witness 18 (`-4`, Janus CVE-2017-13156): a DEX-preambled archive is rejected (`-4`) at
    `flags = 0` and accepted (`rc = 104`, `first_lfh_off = 4`) under `FLAG-ALLOW-PREAMBLE`. -/
theorem witness_err_neg4_janus_preamble :
    let pre : List Int := [100, 101, 120, 10]
    let nm := strBytes "a"
    let lfh := mkLfh 0 0 0 0 0 nm [] []
    let cd := mkCd 788 0 0 0 0 0 0 2175008768 4 nm []
    let janus := pre ++ lfh ++ cd ++ mkEocd 0 0 1 1 cd.length (4 + lfh.length) []
    let mtAllow := zip_checked_zip_validate_archive_into_typed janus 0 104 2 16 1024 100 zip_checked_zip_meta_new_typed
    zip_checked_zip_validate_archive_typed janus 0 104 0 16 1024 100 = -4 /\
    zip_checked_zip_meta_rc_typed mtAllow = 104 /\
    zip_checked_get_i64_typed mtAllow 7 = 4 /\
    zip_checked_get_i64_typed mtAllow 9 = 2 := by
  decide +kernel
#print axioms witness_err_neg4_janus_preamble

/-- Concrete Witness 19 (`-5`): bad CD signature, CD count/size mismatch, and multi-disk CD entry. -/
theorem witness_err_neg5_cd_malformed :
    let nm := strBytes "a"
    let lfh := mkLfh 0 0 0 0 0 nm [] []
    let badSigCd := [0, 0, 0, 0] ++ (mkCd 788 0 0 0 0 0 0 2175008768 0 nm []).drop 4
    let zBadSig := lfh ++ badSigCd ++ mkEocd 0 0 1 1 badSigCd.length lfh.length []
    let cd := mkCd 788 0 0 0 0 0 0 2175008768 0 nm []
    let zZeroEnt := lfh ++ cd ++ mkEocd 0 0 0 0 cd.length lfh.length []
    let diskCd := mkCd 788 0 0 0 0 0 1 2175008768 0 nm []
    let zDisk := lfh ++ diskCd ++ mkEocd 0 0 1 1 diskCd.length lfh.length []
    zip_checked_zip_validate_archive_typed zBadSig 0 100 0 16 1024 100 = -5 /\
    zip_checked_zip_validate_archive_typed zZeroEnt 0 100 0 16 1024 100 = -5 /\
    zip_checked_zip_validate_archive_typed zDisk 0 100 0 16 1024 100 = -5 := by
  decide +kernel
#print axioms witness_err_neg5_cd_malformed

/-- Concrete Witness 20 (`-6`): corrupted LFH signature and LFH span extending past `cd_off`. -/
theorem witness_err_neg6_lfh_malformed :
    let nm := strBytes "a"
    let badLfh := [0, 0, 0, 0] ++ (mkLfh 0 0 0 0 0 nm [] []).drop 4
    let cd := mkCd 788 0 0 0 0 0 0 2175008768 0 nm []
    let zBadSig := badLfh ++ cd ++ mkEocd 0 0 1 1 cd.length badLfh.length []
    let overLfh := le32 67324752 ++ le16 20 ++ le16 0 ++ le16 0 ++ le16 0 ++ le16 33 ++
                   le32 0 ++ le32 0 ++ le32 0 ++ le16 500 ++ le16 0 ++ nm
    let zOver := overLfh ++ cd ++ mkEocd 0 0 1 1 cd.length overLfh.length []
    zip_checked_zip_validate_archive_typed zBadSig 0 100 0 16 1024 100 = -6 /\
    zip_checked_zip_validate_archive_typed zOver 0 100 0 16 1024 100 = -6 := by
  decide +kernel
#print axioms witness_err_neg6_lfh_malformed

/-- Concrete Witness 21 (`-7` & data descriptors): LFH vs CD mismatches on name, CRC-32, and method
    (`-7`), a valid signed data-descriptor archive (`flags = 4`), and a mismatched DD CRC (`-7`). -/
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
    zip_checked_zip_validate_archive_typed zNameMis 0 100 0 16 1024 100 = -7 /\
    zip_checked_zip_validate_archive_typed zCrcMis 0 100 0 16 1024 100 = -7 /\
    zip_checked_zip_validate_archive_typed zMethMis 0 100 0 16 1024 100 = -7 /\
    zip_checked_zip_meta_rc_typed mtDd = 116 /\
    zip_checked_get_i64_typed mtDd 9 = 4 /\
    zip_checked_zip_validate_archive_typed zDdBad 0 116 4 16 1024 100 = -7 := by
  decide +kernel
#print axioms witness_err_neg7_and_data_desc_cross_validation

/-- Concrete Witness 22 (`-8`, `-9`): encryption and unflagged data-descriptor GPBF bits (`-8`), BZIP2,
    `FLAG-STORED-ONLY` DEFLATE, and STORED `comp != uncomp` (`-9`); DEFLATE allowed at `flags = 0`. -/
theorem witness_err_neg8_and_neg9_gpbf_encryption_method :
    let nm := strBytes "a"
    let zEnc := mkSingleZip 788 1 0 0 0 0 2175008768 nm []
    let zDdNoFlag := mkSingleZip 788 8 0 0 0 0 2175008768 nm []
    let zBzip2 := mkSingleZip 788 0 12 0 0 0 2175008768 nm []
    let zDeflate := mkSingleZip 788 0 8 0 1 2 2175008768 nm [3]
    let zStoredMis := mkSingleZip 788 0 0 0 1 2 2175008768 nm [65]
    let mtDefl := zip_checked_zip_validate_archive_into_typed zDeflate 0 101 0 16 1024 100
        zip_checked_zip_meta_new_typed
    zip_checked_zip_validate_archive_typed zEnc 0 100 31 16 1024 100 = -8 /\
    zip_checked_zip_validate_archive_typed zDdNoFlag 0 100 0 16 1024 100 = -8 /\
    zip_checked_zip_validate_archive_typed zBzip2 0 100 0 16 1024 100 = -9 /\
    zip_checked_zip_meta_rc_typed mtDefl = 101 /\
    zip_checked_get_i64_typed mtDefl 9 = 8 /\
    zip_checked_zip_validate_archive_typed zDeflate 0 101 8 16 1024 100 = -9 /\
    zip_checked_zip_validate_archive_typed zStoredMis 0 101 0 16 1024 100 = -9 := by
  decide +kernel
#print axioms witness_err_neg8_and_neg9_gpbf_encryption_method

/-- Concrete Witness 23 (`-10`, Zip-Slip): `"../a"`, `"/a"`, and non-empty directory `"d/"` are rejected,
    a 0-byte directory is accepted, plus `zip-path-safe?` positive/negative vectors. -/
theorem witness_err_neg10_zip_slip :
    let zTrav := mkSingleZip 788 0 0 0 0 0 2175008768 (strBytes "../a") []
    let zAbs := mkSingleZip 788 0 0 0 0 0 2175008768 (strBytes "/a") []
    let zBadDir := mkSingleZip 788 0 0 0 1 1 1106051072 (strBytes "d/") [65]
    let zOkDir := mkSingleZip 788 0 0 0 0 0 1106051072 (strBytes "d/") []
    zip_checked_zip_validate_archive_typed zTrav 0 106 0 16 1024 100 = -10 /\
    zip_checked_zip_validate_archive_typed zAbs 0 102 0 16 1024 100 = -10 /\
    zip_checked_zip_validate_archive_typed zBadDir 0 103 0 16 1024 100 = -10 /\
    zip_checked_zip_validate_archive_typed zOkDir 0 102 0 16 1024 100 = 102 /\
    zip_checked_zip_path_safe_p_typed (strBytes "dir/a.txt") 0 9 = true /\
    zip_checked_zip_path_safe_p_typed (strBytes "d/") 0 2 = true /\
    zip_checked_zip_path_safe_p_typed (strBytes "a\\b") 0 3 = false /\
    zip_checked_zip_path_safe_p_typed (strBytes "C:a") 0 3 = false := by
  decide +kernel
#print axioms witness_err_neg10_zip_slip

/-- Concrete Witness 23b (`-10`/`-14`, Windows devices): device names are rejected in any case, below a directory, as a
    directory, with an extension and with trailing spaces, and so are `COM` and `LPT` before bytes that are not UTF-8, such
    as the superscripts of code pages 1252, 850, 437, 863, 869 and 949, GB18030, Shift_JIS-2004 and EUC-JIS-2004. Near
    misses, valid UTF-8 after `COM` or `LPT` and the Johab superscript `DD 99` (valid UTF-8 for U+0759, not covered) are
    accepted. The archive validator, the symlink target check and both encoders refuse a device name. -/
theorem witness_windows_device_names :
    let ok := fun (b : List Int) => zip_checked_zip_path_safe_p_typed b 0 (b.length : Int)
    let com := strBytes "COM"
    let lpt := strBytes "lpt"
    let zDev := mkSingleZip 788 0 0 0 0 0 2175008768 (strBytes "d/NUL.txt") []
    let zSym := mkSingleZip 788 0 0 0 3 3 2717843456 (strBytes "a") (strBytes "AUX")
    ["CON", "con", "PRN", "aux", "Nul", "COM0", "com9", "LPT0", "lpt9", "CONIN$", "conout$", "Clock$", "d/CON/f",
      "CON/", "d/nul.tar.gz", "Con  .txt", "PRN  ", "aux ."].all (fun n => ok (strBytes n) = false) = true /\
    [com ++ [194, 185], com ++ [194, 178], lpt ++ [194, 179], com ++ [178], com ++ [179], com ++ [185], com ++ [251],
      lpt ++ [252], lpt ++ [253], lpt ++ [166], com ++ [153, 32], com ++ [154, 46, 97], lpt ++ [128], lpt ++ [255],
      com ++ [169, 246], lpt ++ [169, 247, 47, 97], com ++ [169, 248], com ++ [129, 48, 133, 53], lpt ++ [129, 48, 133, 54, 46],
      com ++ [133, 75], lpt ++ [133, 79], com ++ [169, 172], lpt ++ [169, 176], com ++ [233], com ++ [178, 49],
      com ++ [97, 32, 178], com ++ [194], lpt ++ [194, 46, 97], com ++ [224, 159, 191], lpt ++ [237, 160, 128]].all
      (fun b => ok b = false) = true /\
    ["COM", "COM10", "LPT/1", "CONSOLE", "null", "aux1", "x.con", "CO N", "CON x", " CON", "_CON", "conin", "clock",
      "clock$$", "CONOUT$x"].all (fun n => ok (strBytes n)) = true /\
    [com ++ [194, 180], com ++ [194, 185, 49], com ++ [126], com ++ [195, 169], lpt ++ [221, 153], com ++ [226, 130, 172],
      lpt ++ [32, 240, 159, 152, 128], strBytes "co" ++ [178], strBytes "nul" ++ [178]].all ok = true /\
    zip_checked_zip_validate_archive_typed zDev 0 (zDev.length : Int) 0 16 1024 100 = -10 /\
    zip_checked_zip_validate_archive_typed zSym 0 (zSym.length : Int) 16 16 1024 100 = -10 /\
    zip_checked_zip_encode_stored_entry_check_typed (strBytes "nul") 0 3 [] 0 0 0 99 0 = -14 /\
    zip_checked_zip_encode_single_file_archive_check_typed (strBytes "nul") 0 3 [] 0 0 0 199 0 = -14 := by
  decide +kernel
#print axioms witness_windows_device_names

/-- Concrete Witness 24 (`-11`): POSIX symlinks are rejected at `flags = 0` and accepted under
    `FLAG-ALLOW-SYMLINKS` on every host; FIFO modes are always rejected. -/
theorem witness_err_neg11_unix_symlink_and_special :
    let nm := strBytes "a"
    let tgt := strBytes "b"
    let zSym := mkSingleZip 788 0 0 0 1 1 2717843456 nm tgt
    let zSymOsx := mkSingleZip 4884 0 0 0 1 1 2717843456 nm tgt
    let zFifo := mkSingleZip 788 0 0 0 0 0 301924352 nm []
    let mtSym := zip_checked_zip_validate_archive_into_typed zSym 0 101 16 16 1024 100 zip_checked_zip_meta_new_typed
    zip_checked_zip_validate_archive_typed zSym 0 101 0 16 1024 100 = -11 /\
    zip_checked_zip_validate_archive_typed zSymOsx 0 101 0 16 1024 100 = -11 /\
    zip_checked_zip_meta_rc_typed mtSym = 101 /\
    zip_checked_get_i64_typed mtSym 9 = 16 /\
    zip_checked_zip_validate_archive_typed zFifo 0 100 16 16 1024 100 = -11 := by
  decide +kernel
#print axioms witness_err_neg11_unix_symlink_and_special

/-- Concrete Witness 25 (`-12`, `-13`): an overlapping-LFH zip-bomb (`-12`), a ratio zip-bomb, and
    archives exceeding `max_entries` / `max_total_uncomp` (`-13`). -/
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
    zip_checked_zip_validate_archive_typed zOverlap 0 147 0 16 1024 100 = -12 /\
    zip_checked_zip_validate_archive_typed zBomb 0 101 0 16 10000 100 = -13 /\
    zip_checked_zip_validate_archive_typed zTwoValid 0 178 0 1 1024 100 = -13 /\
    zip_checked_zip_validate_archive_typed zTwoValid 0 178 0 2 1024 100 = 178 /\
    zip_checked_zip_validate_archive_typed zBomb 0 101 0 16 100 1000 = -13 := by
  have hpin : zip_checked_validate_entry_core_into_typed (mkSingleZip 788 0 8 0 1 500 2175008768 (strBytes "a") [3])
      0 32 79 32 0 100 (zip_checked_entry_min_lfh_off_typed 0 0 0) [0, 1, 32, 47, 79, 79, 0, 0, 0, 0] =
      [-13, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by decide +kernel
  decide +kernel
#print axioms witness_err_neg12_and_neg13_zip_bombs

/-- Concrete Witness 26 (`-14`, CRC-32 & round-trip): the IEEE CRC-32 check vector, encoder `-14`
    rejections leaving `dst` untouched, a STORED encode/validate round-trip, and entry inspection. -/
theorem witness_err_neg14_entry_inspect_and_stored_roundtrip :
    let nm := strBytes "a"
    let dat := strBytes "hi"
    let enc := zip_checked_zip_encode_single_file_archive_into_typed nm 0 1 dat 0 2 (-1) (List.replicate 102 0) 0
    let mtArch := zip_checked_zip_validate_archive_into_typed enc 0 102 8 16 1024 100 zip_checked_zip_meta_new_typed
    let mtEnt := zip_checked_zip_validate_entry_header_into_typed enc 0 102 33 80 33 8 100
        zip_checked_zip_meta_new_typed
    zip_checked_zip_crc32_typed (strBytes "123456789") 0 9 = 3421780262 /\
    zip_checked_zip_encode_single_file_archive_check_typed (strBytes "../a") 0 4 dat 0 2 (-1) 200 0 = -14 /\
    zip_checked_zip_encode_single_file_archive_check_typed nm 0 1 dat 0 2 (-1) 50 0 = -14 /\
    zip_checked_zip_encode_single_file_archive_check_typed nm 0 1 dat 0 2 (-2) 200 0 = -14 /\
    zip_checked_zip_encode_single_file_archive_into_typed (strBytes "../a") 0 4 dat 0 2 (-1) [9, 8, 7] 0 = [9, 8, 7] /\
    zip_checked_zip_encode_single_file_archive_check_typed nm 0 1 dat 0 2 (-1) 102 0 = 102 /\
    zip_checked_zip_meta_rc_typed mtArch = 102 /\
    zip_checked_get_i64_typed mtArch 1 = 1 /\
    zip_checked_get_i64_typed mtArch 2 = 33 /\
    zip_checked_get_i64_typed mtArch 3 = 47 /\
    zip_checked_get_i64_typed mtArch 5 = 2 /\
    zip_checked_get_i64_typed mtArch 6 = 2 /\
    zip_checked_zip_meta_rc_typed mtEnt = 80 /\
    zip_checked_get_i64_typed mtEnt 1 = 0 /\
    zip_checked_get_i64_typed mtEnt 2 = 33 /\
    zip_checked_get_i64_typed mtEnt 3 = 31 /\
    zip_checked_get_i64_typed mtEnt 4 = 2 /\
    zip_checked_get_i64_typed mtEnt 5 = 2 /\
    zip_checked_get_i64_typed mtEnt 7 = 0 /\
    zip_checked_get_i64_typed mtEnt 9 = 1 := by
  decide +kernel
#print axioms witness_err_neg14_entry_inspect_and_stored_roundtrip

/-! ## Section 4: Extra-Field TLV Hardening & Embedded EOCD-in-Comment -/

/-- Theorem 27: extra-field TLV hardening (`-3`/`-10`), embedded EOCD-in-comment detection, and the
    Python `zipfile` streaming ZIP64 data-descriptor compatibility vector. -/
theorem zip_extra_tlv_and_eocd_comment_hardening (buf : List Int) (ex_s ex_l start eoff span : Int) :
    ((1 <= ex_l -> ex_l < 4 -> zip_checked_find_z64_extra_typed buf ex_s ex_l = -3) /\
     (4 <= ex_l -> zip_checked_read_u16_typed buf (ex_s + 2) > ex_l - 4 ->
       zip_checked_find_z64_extra_typed buf ex_s ex_l = -3) /\
     (4 <= ex_l -> zip_checked_read_u16_typed buf (ex_s + 2) <= ex_l - 4 ->
       (zip_checked_read_u16_typed buf ex_s = 28789 \/ zip_checked_read_u16_typed buf ex_s = 25461) ->
       zip_checked_find_z64_extra_typed buf ex_s ex_l = -10) /\
     (zip_checked_find_z64_extra_typed [1, 0, 0, 0, 1, 0, 0, 0] 0 8 = -3) /\
     (forall k : Int, 1 <= k -> k <= span - eoff - 4 ->
       zip_checked_read_u32_typed buf (start + (eoff + k)) = 101010256 ->
       zip_checked_comment_has_eocd_sig_p_typed buf start eoff span = true) /\
     (let z64dd : List Int :=
        [80, 75, 3, 4, 45, 0, 8, 0, 0, 0, 0, 0, 0, 0,
         0, 0, 0, 0, 255, 255, 255, 255, 255, 255, 255, 255, 1, 0, 20, 0,
         97,
         1, 0, 16, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
         98,
         80, 75, 7, 8, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0]
      zip_checked_check_lfh_sizes_and_dd_typed z64dd 0 0 31 20 52 76 5 true 0 1 1 = 76)) := by
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro (by decide +kernel) (And.intro ?_ (by decide +kernel)))))
  rotate_right
  . intro k hk1 hk2 hsig
    have hloop : forall (d : Nat) (pos rem : Int) (hrem : rem >= 0),
        (d : Int) < rem ->
        zip_checked_read_u32_typed buf (pos + d) = 101010256 ->
        zip_checked_comment_has_eocd_sig_loop_typed buf pos rem hrem = true := by
      intro d
      induction d with
      | zero =>
        intro pos rem hrem hlt hhit
        unfold zip_checked_comment_has_eocd_sig_loop_typed
        simp only [show Not (rem <= 0) by omega, reduceDIte]
        simp only [Int.ofNat_zero, Int.add_zero] at hhit
        simp only [hhit, reduceDIte]
      | succ m ih =>
        intro pos rem hrem hlt hhit
        unfold zip_checked_comment_has_eocd_sig_loop_typed
        simp only [show Not (rem <= 0) by omega, reduceDIte]
        by_cases hnow : zip_checked_read_u32_typed buf pos = 101010256
        . simp only [hnow, reduceDIte]
        . simp only [hnow, reduceDIte]
          exact ih (pos + 1) (rem - 1) (by omega) (by omega) (by
            have hidx : pos + 1 + m = pos + (m + 1) := by omega
            rw [hidx]; exact hhit)
    unfold zip_checked_comment_has_eocd_sig_p_typed
    simp only [show Not (span - (eoff + 1) < 4) by omega, reduceDIte]
    have hex := Int.eq_ofNat_of_zero_le (show 0 <= k - 1 by omega); cases hex; rename_i d hd
    have hidx : start + (eoff + 1) + d = start + (eoff + k) := by omega
    exact hloop d (start + (eoff + 1)) (span - (eoff + 1) - 3) (by omega) (by omega) (by rw [hidx]; exact hsig)
  all_goals (intros; simp only [zip_checked_find_z64_extra_typed, dite_eq_right (show Not (ex_l <= 0) by omega)])
  all_goals (rw [zip_checked_find_z64_extra_loop_typed]; simp only [alien_fdiv_pos_eq ex_l 4 (by omega)])
  all_goals repeat' (first | omega | with_reducible rfl | (simp only [Bool.and_eq_true, Bool.or_eq_true,
      Bool.not_eq_true', Bool.and_eq_false_iff, Bool.or_eq_false_iff, decide_eq_true_eq, decide_eq_false_iff_not,
      Decidable.not_not, Bool.true_and, Bool.false_and, Bool.false_eq_true, Bool.true_eq_false, Bool.not_true,
      Bool.not_false, Bool.and_true, Bool.and_false, true_and, false_and, or_false, eq_self_iff_true,
      not_true_eq_false] at * <;> omega) | split)
#print axioms zip_extra_tlv_and_eocd_comment_hardening

end ZipCheckedProof
