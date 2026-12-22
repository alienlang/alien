-- @alien-proof: extracted
/-
  MultipartCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/multipart_checked.aln` (RFC 7578 / RFC 2046 multipart/form-data
  anti-CVE validator, part-offset indexer, Content-Type boundary extractor, and canonical
  checked encoders), extracted mechanically into `MultipartCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import MultipartCheckedExtracted

namespace MultipartCheckedProof
open AlienPrelude MultipartCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Shared Buffer, Meta & Scan Loop Lemmas -/

private theorem i64Len_set (xs : List Int) (i v : Int) :
    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem i64Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 ≤ i)
    (hi1 : i < aI64VecLenTyped xs) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) i = v := by
  rw [show aI64VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aI64VecRefTyped aI64VecSetTyped; have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]

private theorem i64Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 ≤ i) (hj0 : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) j = aI64VecRefTyped xs j := by
  unfold aI64VecRefTyped aI64VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem put_i64_len (m : List Int) (i v : Int) :
    aI64VecLenTyped (multipart_checked_put_i64_typed m i v) = aI64VecLenTyped m := by
  unfold multipart_checked_put_i64_typed; split
  · exact i64Len_set m i v
  · rfl

private theorem put_i64_eq (m : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped m) :
    multipart_checked_put_i64_typed m i v = aI64VecSetTyped m i v := by
  unfold multipart_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped m))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem put_i64_ref_same (m : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped m) :
    aI64VecRefTyped (multipart_checked_put_i64_typed m i v) i = v := by
  rw [put_i64_eq m i v h0 h1]; exact i64Ref_set_same m i v h0 h1

private theorem put_i64_ref_ne (m : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (multipart_checked_put_i64_typed m i v) j = aI64VecRefTyped m j := by
  unfold multipart_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne m i j v (by omega) hj hne
  · rfl

private theorem check_span_iff (n pos k : Int) :
    multipart_checked_check_span_typed n pos k = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ k ∧ k ≤ n - pos := by
  unfold multipart_checked_check_span_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

private theorem scan_while_loop_all (buf : List Int) (i end_v cls rem : Int) (hrem : rem ≥ 0)
    (heq : multipart_checked_scan_while_loop_typed buf i end_v cls rem hrem = end_v)
    (hi : i ≤ end_v) (hrem_ge : end_v - i ≤ rem) :
    ∀ k, i ≤ k → k < end_v →
      multipart_checked_byte_in_cls_p_typed cls (multipart_checked_get_u8_typed buf k) = true := by
  fun_induction multipart_checked_scan_while_loop_typed buf i end_v cls rem hrem with
  | case1 => intro k hk0 hk1; omega
  | case2 => intro k hk0 hk1; omega
  | case3 i rem _ _ _ hcls ih =>
    intro k hk0 hk1
    by_cases hki : k = i
    · subst hki; exact hcls
    · exact ih heq (by omega) (by omega) k (by omega) hk1
  | case4 => intro k hk0 hk1; omega

/-! ## Section 2: Universal Core (Flags, RFC 2046 bchar, Boundary, Meta-Fail Hygiene) -/

/-- Public Theorem 1: `mp-flags-valid?` accepts strictly `0..15` (the 4 defined flag bits `1,2,4,8`). -/
theorem mp_flags_valid_iff (flags : Int) :
    multipart_checked_mp_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 15 := by
  unfold multipart_checked_mp_flags_valid_p_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]

/-- Public Theorem 2: `mp-bchar?` matches the exact RFC 2046 Section 5.1.1 boundary character class. -/
theorem mp_bchar_rfc2046_iff (b : Int) :
    multipart_checked_mp_bchar_p_typed b = true ↔
      (48 ≤ b ∧ b ≤ 57) ∨ (65 ≤ b ∧ b ≤ 90) ∨ (97 ≤ b ∧ b ≤ 122) ∨
      b = 32 ∨ b = 39 ∨ b = 40 ∨ b = 41 ∨ b = 43 ∨ b = 44 ∨ b = 45 ∨
      b = 46 ∨ b = 47 ∨ b = 58 ∨ b = 61 ∨ b = 63 ∨ b = 95 := by
  unfold multipart_checked_mp_bchar_p_typed
  simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

/-- Public Theorem 3: Any valid boundary has length `1..70`, lies in-bounds, and does not end in SP (32). -/
theorem mp_boundary_valid_bounds (buf : List Int) (pos n : Int)
    (h : multipart_checked_mp_boundary_valid_p_typed buf pos n = true) :
    0 ≤ pos ∧ 1 ≤ n ∧ n ≤ 70 ∧ pos + n ≤ aU8VecLenTyped buf ∧
    multipart_checked_get_u8_typed buf (pos + n - 1) ≠ 32 := by
  unfold multipart_checked_mp_boundary_valid_p_typed at h
  split at h
  · cases h
  · rename_i hspan
    have hsp_true : multipart_checked_check_span_typed (aU8VecLenTyped buf) pos n = true := by
      cases hc : multipart_checked_check_span_typed (aU8VecLenTyped buf) pos n
      · rw [hc] at hspan; exact absurd rfl hspan
      · rfl
    have hsp := (check_span_iff (aU8VecLenTyped buf) pos n).mp hsp_true
    split at h
    · cases h
    · rename_i hlen
      simp only [Bool.or_eq_true, decide_eq_true_eq] at hlen
      split at h
      · cases h
      · rename_i hsp_end
        exact ⟨hsp.2.1, by omega, by omega, by omega, hsp_end⟩

/-- Public Theorem 4: Every byte in a valid boundary satisfies `mp-bchar?`. -/
theorem mp_boundary_valid_all_bchar (buf : List Int) (pos n : Int)
    (h : multipart_checked_mp_boundary_valid_p_typed buf pos n = true) :
    ∀ k, pos ≤ k → k < pos + n →
      multipart_checked_mp_bchar_p_typed (multipart_checked_get_u8_typed buf k) = true := by
  have hb := mp_boundary_valid_bounds buf pos n h
  unfold multipart_checked_mp_boundary_valid_p_typed at h
  have hspan : multipart_checked_check_span_typed (aU8VecLenTyped buf) pos n = true :=
    (check_span_iff (aU8VecLenTyped buf) pos n).mpr ⟨by omega, hb.1, by omega, by omega, by omega⟩
  simp only [hspan, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
             show ¬ ((decide (n < 1) || decide (n > 70)) = true) by
               simp only [Bool.or_eq_true, decide_eq_true_eq]; omega,
             hb.2.2.2.2, decide_eq_true_eq] at h
  unfold multipart_checked_scan_while_typed at h
  simp only [show ¬ (pos ≥ pos + n) by omega, ↓reduceDIte] at h
  intro k hk0 hk1
  have hall := scan_while_loop_all buf pos (pos + n) 0 (pos + n - pos) (by omega) h (by omega) (by omega) k hk0 hk1
  unfold multipart_checked_byte_in_cls_p_typed at hall
  simpa using hall

/-- Public Theorem 5: `meta-fail` preserves buffer length, writes `err` to slot 0, and clears slots `1..7` to `-1`. -/
theorem meta_fail_hygiene (m : List Int) (err : Int) (hm : 8 ≤ aI64VecLenTyped m) :
    let r := multipart_checked_meta_fail_typed m err
    aI64VecLenTyped r = aI64VecLenTyped m ∧
    aI64VecRefTyped r 0 = err ∧
    ∀ j, 1 ≤ j → j ≤ 7 → aI64VecRefTyped r j = -1 := by
  dsimp only
  unfold multipart_checked_meta_fail_typed multipart_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped m < 8) by omega, ↓reduceDIte]
  refine ⟨by repeat rw [put_i64_len], ?_, ?_⟩
  · repeat (rw [put_i64_ref_ne _ _ 0 _ (by omega) (by omega)])
    rw [put_i64_ref_same _ 0 err (by omega) (by omega)]
  · intro j hj1 hj7
    have hcases : j = 1 ∨ j = 2 ∨ j = 3 ∨ j = 4 ∨ j = 5 ∨ j = 6 ∨ j = 7 := by omega
    rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
    · repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ (-1) (by omega) (by (repeat rw [put_i64_len]); omega)]

/-- Public Theorem 6: `mp-validate-into` with invalid flags (`flags < 0` or `flags > 15`)
    returns `rc = -1` and clears all metadata slots `1..7` to `-1` (zero stale-slot leakage). -/
theorem mp_validate_bad_flags_clears_meta
    (buf bnd m : List Int) (pos n flags max_parts max_hdr max_part max_total : Int)
    (hm : 8 ≤ aI64VecLenTyped m)
    (hbad : ¬ (0 ≤ flags ∧ flags ≤ 15)) :
    let r := multipart_checked_mp_validate_into_typed
      buf pos n bnd flags max_parts max_hdr max_part max_total m
    aI64VecRefTyped r 0 = -1 ∧ ∀ j, 1 ≤ j → j ≤ 7 → aI64VecRefTyped r j = -1 := by
  dsimp only
  unfold multipart_checked_mp_validate_into_typed multipart_checked_validate_core_into_typed
  dsimp only
  have hfl : multipart_checked_mp_flags_valid_p_typed flags = false := by
    cases hf : multipart_checked_mp_flags_valid_p_typed flags
    · rfl
    · exact absurd ((mp_flags_valid_iff flags).mp hf) hbad
  by_cases hn : n < 0
  · rw [dite_eq_left hn]
    unfold multipart_checked_fail_out_typed
    rw [dite_eq_left (by omega)]
    have hh := meta_fail_hygiene m (-1) hm
    exact ⟨hh.2.1, hh.2.2⟩
  · rw [dite_eq_right hn]
    have hcond : (if _h : (!(multipart_checked_check_span_typed (aU8VecLenTyped buf) pos n)) then true
      else if _h : (!(multipart_checked_mp_flags_valid_p_typed flags)) then true
      else if _h : max_parts < 0 then true
      else if _h : max_parts > 1048576 then true
      else if _h : max_hdr < 1 then true
      else if _h : max_hdr > multipart_checked_max_fixnum_typed then true
      else if _h : max_part < 0 then true
      else if _h : max_part > multipart_checked_max_fixnum_typed then true
      else if _h : max_total < 0 then true
      else decide (max_total > multipart_checked_max_fixnum_typed)) = true := by
      by_cases hsp : (!(multipart_checked_check_span_typed (aU8VecLenTyped buf) pos n)) = true
      · rw [dite_eq_left hsp]
      · rw [dite_eq_right hsp, dite_eq_left (by rw [hfl]; rfl)]
    rw [dite_eq_left hcond]
    unfold multipart_checked_fail_out_typed
    rw [dite_eq_left (by omega)]
    have hh := meta_fail_hygiene m (-1) hm
    exact ⟨hh.2.1, hh.2.2⟩

/-! ## Section 3: Universal Security Invariants (Filename, CTE, Obs-Fold/CTL, Strict CRLF, Encoders) -/

private theorem filename_safe_loop_inv (buf : List Int) (i end_v : Int) (prev_dot : Bool)
    (rem : Int) (hrem : rem ≥ 0)
    (ht : multipart_checked_filename_safe_loop_typed buf i end_v prev_dot rem hrem = true)
    (hi : i ≤ end_v) (hrem_ge : end_v - i ≤ rem) :
    (∀ k, i ≤ k → k < end_v →
      let b := multipart_checked_get_u8_typed buf k
      32 ≤ b ∧ b ≠ 127 ∧ b ≠ 34 ∧ b ≠ 47 ∧ b ≠ 58 ∧ b ≠ 92) ∧
    (prev_dot = true → i < end_v → multipart_checked_get_u8_typed buf i ≠ 46) ∧
    (∀ k, i ≤ k → k + 1 < end_v →
      ¬ (multipart_checked_get_u8_typed buf k = 46 ∧
         multipart_checked_get_u8_typed buf (k + 1) = 46)) := by
  fun_induction multipart_checked_filename_safe_loop_typed buf i end_v prev_dot rem hrem with
  | case1 =>
    refine ⟨by intro k hk0 hk1; omega, by intro _ hlt; omega, by intro k hk0 hk1; omega⟩
  | case2 =>
    refine ⟨by intro k hk0 hk1; omega, by intro _ hlt; omega, by intro k hk0 hk1; omega⟩
  | case3 => cases ht
  | case4 => cases ht
  | case5 i prev_dot rem _ _ _ _ hnotbad hdot hnotprev ih =>
    have hsub := ih ht (by omega) (by omega)
    have hb : 32 ≤ multipart_checked_get_u8_typed buf i ∧
              multipart_checked_get_u8_typed buf i ≠ 127 ∧
              multipart_checked_get_u8_typed buf i ≠ 34 ∧
              multipart_checked_get_u8_typed buf i ≠ 47 ∧
              multipart_checked_get_u8_typed buf i ≠ 58 ∧
              multipart_checked_get_u8_typed buf i ≠ 92 := by
      omega
    refine ⟨?_, ?_, ?_⟩
    · intro k hk0 hk1
      by_cases hki : k = i
      · subst hki; exact hb
      · exact hsub.1 k (by omega) hk1
    · intro hp _; exact absurd hp hnotprev
    · intro k hk0 hk1
      by_cases hki : k = i
      · subst hki
        intro ⟨_, hnext⟩
        exact hsub.2.1 rfl (by omega) hnext
      · exact hsub.2.2 k (by omega) hk1
  | case6 i prev_dot rem _ _ _ _ hnotbad hnotdot ih =>
    have hsub := ih ht (by omega) (by omega)
    have hb : 32 ≤ multipart_checked_get_u8_typed buf i ∧
              multipart_checked_get_u8_typed buf i ≠ 127 ∧
              multipart_checked_get_u8_typed buf i ≠ 34 ∧
              multipart_checked_get_u8_typed buf i ≠ 47 ∧
              multipart_checked_get_u8_typed buf i ≠ 58 ∧
              multipart_checked_get_u8_typed buf i ≠ 92 := by
      simp only [multipart_checked_ascii_ctl_p_typed, Bool.or_eq_true, decide_eq_true_eq] at hnotbad
      omega
    refine ⟨?_, ?_, ?_⟩
    · intro k hk0 hk1
      by_cases hki : k = i
      · subst hki; exact hb
      · exact hsub.1 k (by omega) hk1
    · intro _ _; exact hnotdot
    · intro k hk0 hk1
      by_cases hki : k = i
      · subst hki; intro ⟨h46, _⟩; exact hnotdot h46
      · exact hsub.2.2 k (by omega) hk1

private theorem mp_filename_safe_unpack (buf : List Int) (pos n : Int)
    (h : multipart_checked_mp_filename_safe_p_typed buf pos n = true) :
    0 ≤ pos ∧ 0 ≤ n ∧ n ≤ 256 ∧ pos + n ≤ aU8VecLenTyped buf ∧
    ¬ (n = 1 ∧ multipart_checked_get_u8_typed buf pos = 46) ∧
    multipart_checked_filename_safe_loop_typed buf pos (pos + n) false n (by
      unfold multipart_checked_mp_filename_safe_p_typed at h
      split at h
      · cases h
      · rename_i hspan
        have hsp_true : multipart_checked_check_span_typed (aU8VecLenTyped buf) pos n = true := by
          cases hc : multipart_checked_check_span_typed (aU8VecLenTyped buf) pos n
          · rw [hc] at hspan; exact absurd rfl hspan
          · rfl
        have hsp := (check_span_iff (aU8VecLenTyped buf) pos n).mp hsp_true
        omega) = true := by
  unfold multipart_checked_mp_filename_safe_p_typed at h
  split at h
  · cases h
  · rename_i hspan
    have hsp_true : multipart_checked_check_span_typed (aU8VecLenTyped buf) pos n = true := by
      cases hc : multipart_checked_check_span_typed (aU8VecLenTyped buf) pos n
      · rw [hc] at hspan; exact absurd rfl hspan
      · rfl
    have hsp := (check_span_iff (aU8VecLenTyped buf) pos n).mp hsp_true
    split at h
    · cases h
    · rename_i hlen
      by_cases hdot1 : (if _h : n = 1 then decide (multipart_checked_get_u8_typed buf pos = 46) else false) = true
      · rw [dite_eq_left hdot1] at h; cases h
      · rw [dite_eq_right hdot1] at h
        refine ⟨hsp.2.1, hsp.2.2.2.1, by omega, by omega, ?_, h⟩
        intro ⟨hn1, hb46⟩
        apply hdot1
        rw [dite_eq_left hn1]
        simp only [hb46, decide_true]

/-- Public Theorem 7: Universal filename path-traversal & injection impossibility.
    Any filename accepted by `mp-filename-safe?` has length `<= 256` and contains zero
    CTLs (`< 32`, including NUL=0, and DEL=127), `"`, `/`, `:`, or `\`. -/
theorem mp_filename_safe_rejects_bad_byte (buf : List Int) (pos n : Int)
    (h : multipart_checked_mp_filename_safe_p_typed buf pos n = true) :
    0 ≤ n ∧ n ≤ 256 ∧
    ∀ k, pos ≤ k → k < pos + n →
      let b := multipart_checked_get_u8_typed buf k
      32 ≤ b ∧ b ≠ 0 ∧ b ≠ 127 ∧ b ≠ 34 ∧ b ≠ 47 ∧ b ≠ 58 ∧ b ≠ 92 := by
  obtain ⟨_, hn0, hn256, _, _, hloop⟩ := mp_filename_safe_unpack buf pos n h
  have hinv := filename_safe_loop_inv buf pos (pos + n) false n (by omega) hloop (by omega) (by omega)
  refine ⟨hn0, hn256, ?_⟩
  intro k hk0 hk1
  have hb := hinv.1 k hk0 hk1
  exact ⟨hb.1, by omega, hb.2.1, hb.2.2.1, hb.2.2.2.1, hb.2.2.2.2.1, hb.2.2.2.2.2⟩

/-- Public Theorem 8: Universal `.` and `..` path-traversal rejection.
    No filename accepted by `mp-filename-safe?` is `.`, `..`, or contains an embedded `..`. -/
theorem mp_filename_safe_rejects_dot_and_dotdot (buf : List Int) (pos n : Int)
    (h : multipart_checked_mp_filename_safe_p_typed buf pos n = true) :
    ¬ (n = 1 ∧ multipart_checked_get_u8_typed buf pos = 46) ∧
    ∀ k, pos ≤ k → k + 1 < pos + n →
      ¬ (multipart_checked_get_u8_typed buf k = 46 ∧
         multipart_checked_get_u8_typed buf (k + 1) = 46) := by
  obtain ⟨_, hn0, _, _, hdot1, hloop⟩ := mp_filename_safe_unpack buf pos n h
  have hinv := filename_safe_loop_inv buf pos (pos + n) false n (by omega) hloop (by omega) (by omega)
  exact ⟨hdot1, hinv.2.2⟩

private theorem match_filename_not_star (buf : List Int) (k0 k1 : Int)
    (hfn : multipart_checked_match_filename_key_p_typed buf k0 k1 = true) :
    multipart_checked_match_filename_star_key_p_typed buf k0 k1 ≠ true ∧
    multipart_checked_match_name_star_key_p_typed buf k0 k1 ≠ true := by
  have hfn_parts : k1 - k0 = 8 ∧ multipart_checked_ci_eq_p_typed buf k0 102 = true := by
    unfold multipart_checked_match_filename_key_p_typed at hfn
    split at hfn
    · split at hfn
      · exact ⟨‹_›, ‹_›⟩
      · cases hfn
    · cases hfn
  refine ⟨?_, ?_⟩
  · unfold multipart_checked_match_filename_star_key_p_typed
    rw [dite_eq_right (by omega)]; decide
  · unfold multipart_checked_match_name_star_key_p_typed
    intro hms
    split at hms
    · split at hms
      · rename_i _ hnm
        unfold multipart_checked_match_name_key_p_typed at hnm
        split at hnm
        · split at hnm
          · rename_i _ h110
            have h102 := hfn_parts.2
            unfold multipart_checked_ci_eq_p_typed at h102 h110
            simp only [decide_eq_true_eq] at h102 h110
            omega
          · cases hnm
        · cases hnm
      · cases hms
    · cases hms

private theorem match_name_star_not_filename_star (buf : List Int) (k0 k1 : Int)
    (hnm_star : multipart_checked_match_name_star_key_p_typed buf k0 k1 = true) :
    multipart_checked_match_filename_star_key_p_typed buf k0 k1 ≠ true := by
  intro hfn
  unfold multipart_checked_match_name_star_key_p_typed at hnm_star
  unfold multipart_checked_match_filename_star_key_p_typed at hfn
  split at hnm_star
  · split at hnm_star
    · rename_i _ hnm
      unfold multipart_checked_match_name_key_p_typed at hnm
      split at hnm
      · split at hnm
        · rename_i _ h110
          split at hfn
          · split at hfn
            · rename_i _ hfk
              unfold multipart_checked_match_filename_key_p_typed at hfk
              split at hfk
              · split at hfk
                · rename_i _ h102
                  unfold multipart_checked_ci_eq_p_typed at h110 h102
                  simp only [decide_eq_true_eq] at h110 h102
                  omega
                · cases hfk
              · cases hfk
            · cases hfn
          · cases hfn
        · cases hnm
      · cases hnm
    · cases hnm_star
  · cases hnm_star

/-- Public Theorem 9: In `cd-apply-one-into`, an unsafe `filename=` parameter value
    (failing `mp-filename-safe?`) unconditionally writes error code `-10` to slot `base + 6`. -/
theorem cd_apply_unsafe_filename_rejects_neg10
    (buf out : List Int) (p end_v base : Int)
    (hb0 : 0 ≤ base + 6) (hb1 : base + 6 < aI64VecLenTyped out)
    (hnot_seen_fn : multipart_checked_get_i64_typed out (base + 2) < 0)
    (hk : let k0 := multipart_checked_trim_ows_left_typed buf p end_v
          let k1 := multipart_checked_scan_tchars_typed buf k0 end_v
          k0 < k1 ∧ k1 < end_v ∧ multipart_checked_get_u8_typed buf k1 = 61 ∧
          k1 + 1 < end_v ∧
          multipart_checked_match_name_key_p_typed buf k0 k1 = false ∧
          multipart_checked_match_filename_key_p_typed buf k0 k1 = true)
    (hval : let k0 := multipart_checked_trim_ows_left_typed buf p end_v
            let k1 := multipart_checked_scan_tchars_typed buf k0 end_v
            let v0 := k1 + 1
            let is_q := decide (multipart_checked_get_u8_typed buf v0 = 34)
            let vs := if is_q then v0 + 1 else v0
            let ve := if is_q then multipart_checked_scan_qstr_typed buf (v0 + 1) end_v true
                      else let t1 := multipart_checked_scan_tchars_typed buf v0 end_v
                           if t1 ≤ v0 then -1 else t1
            0 ≤ ve ∧ multipart_checked_mp_filename_safe_p_typed buf vs (ve - vs) = false) :
    aI64VecRefTyped (multipart_checked_cd_apply_one_into_typed buf p end_v out base) (base + 6) = -10 := by
  unfold multipart_checked_cd_apply_one_into_typed
  dsimp only at hk hval ⊢
  obtain ⟨hk_lt, hk_end, hk_eq, hv0_end, hnot_name, his_fn⟩ := hk
  obtain ⟨hve_nonneg, hunsafe⟩ := hval
  have hc1 : (if _h : multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v ≤
                      multipart_checked_trim_ows_left_typed buf p end_v then true
              else if _h : multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v ≥ end_v then true
              else !(decide (multipart_checked_get_u8_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v) = 61))) ≠ true := by
    rw [dite_eq_right (by omega), dite_eq_right (by omega), hk_eq]; decide
  rw [dite_eq_right hc1]
  have hns := match_filename_not_star buf
      (multipart_checked_trim_ows_left_typed buf p end_v)
      (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v)
      his_fn
  rw [dite_eq_right hns.1, dite_eq_right hns.2]
  rw [dite_eq_right (by omega)]
  have his_fn_eq : (if _h : multipart_checked_match_name_key_p_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v) = true then false
                    else multipart_checked_match_filename_key_p_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v)) = true := by
    rw [dite_eq_right (by rw [hnot_name]; decide), his_fn]
  have hafter : ¬ ((if _h : (if _h : decide (multipart_checked_get_u8_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1) = 34) = true
                     then multipart_checked_scan_qstr_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1 + 1) end_v (multipart_checked_match_name_key_p_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v) || (if _h : multipart_checked_match_name_key_p_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v) = true then false else multipart_checked_match_filename_key_p_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v)))
                     else let t1 := multipart_checked_scan_tchars_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1) end_v
                          if _h : t1 ≤ multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1 then -1 else t1) < 0
                    then -1
                    else if _h : decide (multipart_checked_get_u8_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1) = 34) = true
                         then (if _h : decide (multipart_checked_get_u8_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1) = 34) = true
                               then multipart_checked_scan_qstr_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1 + 1) end_v (multipart_checked_match_name_key_p_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v) || (if _h : multipart_checked_match_name_key_p_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v) = true then false else multipart_checked_match_filename_key_p_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v)))
                               else let t1 := multipart_checked_scan_tchars_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1) end_v
                                    if _h : t1 ≤ multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1 then -1 else t1) + 1
                         else (if _h : decide (multipart_checked_get_u8_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1) = 34) = true
                               then multipart_checked_scan_qstr_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1 + 1) end_v (multipart_checked_match_name_key_p_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v) || (if _h : multipart_checked_match_name_key_p_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v) = true then false else multipart_checked_match_filename_key_p_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v)))
                               else let t1 := multipart_checked_scan_tchars_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1) end_v
                                    if _h : t1 ≤ multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1 then -1 else t1)) < 0) := by
    rw [his_fn_eq, hnot_name, Bool.false_or]
    by_cases hq : decide (multipart_checked_get_u8_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1) = 34) = true
    · simp only [hq, ↓reduceIte] at hve_nonneg
      simp only [hq, ↓reduceDIte, show ¬ (multipart_checked_scan_qstr_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1 + 1) end_v true < 0) by omega]
      omega
    · simp only [hq, Bool.false_eq_true, ↓reduceIte] at hve_nonneg
      simp only [hq, Bool.false_eq_true, ↓reduceDIte]
      by_cases ht1 : multipart_checked_scan_tchars_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1) end_v ≤
                     multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1
      · simp only [ht1, ↓reduceIte] at hve_nonneg; omega
      · simp only [ht1, ↓reduceIte] at hve_nonneg
        simp only [ht1, ↓reduceDIte]
        rw [dite_eq_right (by omega)]
        omega
  rw [dite_eq_right hafter]
  rw [dite_eq_right (by rw [hnot_name, Bool.false_and]; decide)]
  rw [dite_eq_right (by rw [dite_eq_right (by rw [hnot_name]; decide)]; decide)]
  rw [dite_eq_right (by rw [his_fn_eq]; simp only [Bool.true_and, decide_eq_true_eq]; omega)]
  have hfn_bad : (if _h : (if _h : multipart_checked_match_name_key_p_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v) = true then false
                           else multipart_checked_match_filename_key_p_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v)) = true
                  then !(multipart_checked_mp_filename_safe_p_typed buf
                    (if _h : decide (multipart_checked_get_u8_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1) = 34) = true
                     then multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1 + 1
                     else multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1)
                    ((if _h : decide (multipart_checked_get_u8_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1) = 34) = true
                      then multipart_checked_scan_qstr_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1 + 1) end_v (multipart_checked_match_name_key_p_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v) || (if _h : multipart_checked_match_name_key_p_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v) = true then false else multipart_checked_match_filename_key_p_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v)))
                      else let t1 := multipart_checked_scan_tchars_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1) end_v
                           if _h : t1 ≤ multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1 then -1 else t1) -
                     (if _h : decide (multipart_checked_get_u8_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1) = 34) = true
                      then multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1 + 1
                      else multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1)))
                  else false) = true := by
    rw [dite_eq_left his_fn_eq, his_fn_eq, hnot_name, Bool.false_or]
    by_cases hq : decide (multipart_checked_get_u8_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1) = 34) = true
    · simp only [hq, ↓reduceIte] at hunsafe
      simp only [hq, ↓reduceDIte, hunsafe, Bool.not_false]
    · simp only [hq, Bool.false_eq_true, ↓reduceIte] at hunsafe
      simp only [hq, Bool.false_eq_true, ↓reduceDIte]
      by_cases ht1 : multipart_checked_scan_tchars_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1) end_v ≤
                     multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v + 1
      · simp only [ht1, ↓reduceIte] at hunsafe
        simp only [ht1, ↓reduceDIte, hunsafe, Bool.not_false]
      · simp only [ht1, ↓reduceIte] at hunsafe
        simp only [ht1, ↓reduceDIte, hunsafe, Bool.not_false]
  rw [dite_eq_left hfn_bad]
  exact put_i64_ref_same out (base + 6) (-10) hb0 hb1

/-- Public Theorem 10: Universal Content-Transfer-Encoding smuggling impossibility (RFC 7578 Section 4.7).
    Any part header whose token name classifies as `Content-Transfer-Encoding` (`classify-hdr = 3`)
    unconditionally sets slot `base + 6` to `-13`, regardless of `seen_cd` or `seen_ct`. -/
theorem parse_one_hdr_cte_smuggling_impossible
    (buf out : List Int) (pos eol base : Int) (seen_cd seen_ct : Bool)
    (hb0 : 0 ≤ base + 6) (hb1 : base + 6 < aI64VecLenTyped out)
    (heol_nonneg : 0 ≤ eol) (hnonempty : pos < eol)
    (hnot_ows : multipart_checked_ows_p_typed (multipart_checked_get_u8_typed buf pos) = false)
    (hcolon : let nend := multipart_checked_scan_tchars_typed buf pos eol
              pos < nend ∧ nend < eol ∧ multipart_checked_get_u8_typed buf nend = 58)
    (hcte : multipart_checked_classify_hdr_typed buf pos
              (multipart_checked_scan_tchars_typed buf pos eol) = 3) :
    aI64VecRefTyped
      (multipart_checked_parse_one_hdr_into_typed buf pos eol seen_cd seen_ct out base)
      (base + 6) = -13 := by
  unfold multipart_checked_parse_one_hdr_into_typed
  obtain ⟨hn_gt, hn_lt, hn_col⟩ := hcolon
  rw [dite_eq_right (by omega), dite_eq_right (by omega)]
  rw [dite_eq_right (by rw [hnot_ows]; decide)]
  have hbad_hdr : (if _h : multipart_checked_scan_tchars_typed buf pos eol ≤ pos then true
                   else if _h : multipart_checked_scan_tchars_typed buf pos eol ≥ eol then true
                   else !(decide (multipart_checked_get_u8_typed buf (multipart_checked_scan_tchars_typed buf pos eol) = 58))) ≠ true := by
    rw [dite_eq_right (by omega), dite_eq_right (by omega), hn_col]; decide
  rw [dite_eq_right hbad_hdr]
  dsimp only
  rw [dite_eq_left hcte]
  unfold multipart_checked_set_hdr_rc_typed
  exact put_i64_ref_same out (base + 6) (-13) hb0 hb1

/-- Public Theorem 11: Universal `obs-fold` and CTL header injection rejection (`-8`).
    (a) Any non-empty header line beginning with SP (32) or HTAB (9) (`obs-fold`) yields `-8`.
    (b) Any unknown header (`classify-hdr = 0`) containing a forbidden CTL byte (`hdr-val-bad?`)
        in its value yields `-8`. -/
theorem parse_one_hdr_obs_fold_and_ctl_rejects_neg8
    (buf out : List Int) (pos eol base : Int) (seen_cd seen_ct : Bool)
    (hb0 : 0 ≤ base + 6) (hb1 : base + 6 < aI64VecLenTyped out)
    (heol_nonneg : 0 ≤ eol) (hnonempty : pos < eol) :
    (multipart_checked_ows_p_typed (multipart_checked_get_u8_typed buf pos) = true →
      aI64VecRefTyped
        (multipart_checked_parse_one_hdr_into_typed buf pos eol seen_cd seen_ct out base)
        (base + 6) = -8) ∧
    (multipart_checked_ows_p_typed (multipart_checked_get_u8_typed buf pos) = false →
      let nend := multipart_checked_scan_tchars_typed buf pos eol
      pos < nend → nend < eol → multipart_checked_get_u8_typed buf nend = 58 →
      multipart_checked_classify_hdr_typed buf pos nend = 0 →
      (∃ k, nend + 1 ≤ k ∧ k < eol ∧
        multipart_checked_hdr_val_bad_p_typed (multipart_checked_get_u8_typed buf k) = true) →
      aI64VecRefTyped
        (multipart_checked_parse_one_hdr_into_typed buf pos eol seen_cd seen_ct out base)
        (base + 6) = -8) := by
  constructor
  · intro hows
    unfold multipart_checked_parse_one_hdr_into_typed
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_left hows]
    unfold multipart_checked_set_hdr_rc_typed
    exact put_i64_ref_same out (base + 6) (-8) hb0 hb1
  · intro hnot_ows nend hn_gt hn_lt hn_col hcls ⟨k, hk0, hk1, hbadk⟩
    unfold multipart_checked_parse_one_hdr_into_typed
    rw [dite_eq_right (by omega), dite_eq_right (by omega)]
    rw [dite_eq_right (by rw [hnot_ows]; decide)]
    have hbad_hdr : (if _h : nend ≤ pos then true
                     else if _h : nend ≥ eol then true
                     else !(decide (multipart_checked_get_u8_typed buf nend = 58))) ≠ true := by
      rw [dite_eq_right (by omega), dite_eq_right (by omega), hn_col]; decide
    rw [dite_eq_right hbad_hdr]
    dsimp only
    rw [dite_eq_right (by rw [hcls]; omega), dite_eq_right (by rw [hcls]; omega), dite_eq_right (by rw [hcls]; omega)]
    have hval_bad : multipart_checked_hdr_val_ok_p_typed buf (nend + 1) eol ≠ true := by
      intro hok
      unfold multipart_checked_hdr_val_ok_p_typed at hok
      rw [dite_eq_left (by omega)] at hok
      simp only [decide_eq_true_eq] at hok
      unfold multipart_checked_scan_while_typed at hok
      rw [dite_eq_right (by omega)] at hok
      have hall := scan_while_loop_all buf (nend + 1) eol 4 (eol - (nend + 1)) (by omega) hok (by omega) (by omega) k hk0 hk1
      unfold multipart_checked_byte_in_cls_p_typed at hall
      simp only [show ¬ ((4 : Int) = 0) by omega, show ¬ ((4 : Int) = 1) by omega,
                 show ¬ ((4 : Int) = 2) by omega, show ¬ ((4 : Int) = 3) by omega,
                 ↓reduceDIte, hbadk, Bool.not_true] at hall
      cases hall
    rw [dite_eq_right hval_bad]
    unfold multipart_checked_set_hdr_rc_typed
    exact put_i64_ref_same out (base + 6) (-8) hb0 hb1

/-- Public Theorem 12: Universal strict-CRLF bare CR / bare LF rejection (`-5`).
    When `FLAG-ALLOW-LF` is clear (`allow_lf = false`):
    (a) `finish-delim-line` returns `-5` on bare CR or bare LF after OWS trimming;
    (b) `find-delim-step` in header mode (`mode = 3`) returns `-5` on bare CR or bare LF. -/
theorem strict_crlf_rejects_bare_cr_and_bare_lf
    (buf bnd : List Int) (after i limit end_v blen : Int) (is_close : Bool) :
    (let lws_cap := if _h : end_v - after < 65 then end_v else after + 65
     let p := multipart_checked_trim_ows_left_typed buf after lws_cap
     p < end_v →
     ((multipart_checked_get_u8_typed buf p = 13 ∧
       (p + 1 ≥ end_v ∨ multipart_checked_get_u8_typed buf (p + 1) ≠ 10)) ∨
      multipart_checked_get_u8_typed buf p = 10) →
     multipart_checked_finish_delim_line_typed buf after end_v is_close false = -5) ∧
    (((multipart_checked_get_u8_typed buf i = 13 ∧
       (i + 1 ≥ end_v ∨ multipart_checked_get_u8_typed buf (i + 1) ≠ 10)) ∨
      multipart_checked_get_u8_typed buf i = 10) →
     multipart_checked_find_delim_step_typed buf i limit end_v bnd blen false 3 = -5) := by
  constructor
  · intro lws_cap p hp hbad
    unfold multipart_checked_finish_delim_line_typed
    dsimp only
    by_cases hlws : p - after > 64
    · rw [dite_eq_left hlws]
    · have hp' : ¬ (p ≥ end_v) := by omega
      rw [dite_eq_right hlws, dite_eq_right hp']
      rcases hbad with ⟨h13, hnot10⟩ | h10
      · rw [dite_eq_left h13]
        have hnlf : (if _h : p + 1 < end_v then decide (multipart_checked_get_u8_typed buf (p + 1) = 10) else false) ≠ true := by
          rcases hnot10 with hge | hne
          · rw [dite_eq_right (by omega)]; decide
          · by_cases hlt : p + 1 < end_v
            · rw [dite_eq_left hlt]; intro hd; exact hne (of_decide_eq_true hd)
            · rw [dite_eq_right hlt]; decide
        rw [dite_eq_right hnlf]
      · rw [dite_eq_right (by rw [h10]; omega), dite_eq_left h10, dite_eq_right (by decide)]
  · intro hbad
    unfold multipart_checked_find_delim_step_typed
    dsimp only
    rw [dite_eq_left rfl]
    rcases hbad with ⟨h13, hnot10⟩ | h10
    · rw [dite_eq_left h13]
      rcases hnot10 with hge | hne
      · rw [dite_eq_left hge]
      · by_cases hge : i + 1 ≥ end_v
        · rw [dite_eq_left hge]
        · rw [dite_eq_right hge, dite_eq_right hne]
    · rw [dite_eq_right (by omega), dite_eq_left h10, dite_eq_right (by decide)]

/-- Public Theorem 13: Universal `mp-encode-part-into` fail-closed hygiene & boundary-injection rejection.
    (a) Whenever `mp-encode-part-check < 0`, `mp-encode-part-into` returns `dst` untouched.
    (b) Whenever `body-has-boundary?` is true (with valid prior inputs), `mp-encode-part-check`
        returns `-14` and `mp-encode-part-into` leaves `dst` untouched. -/
theorem mp_encode_part_error_leaves_dst_untouched
    (bnd name fname ctype body dst : List Int)
    (body_pos body_len dst_off : Int) :
    (multipart_checked_mp_encode_part_check_typed bnd name fname ctype body body_pos body_len
       (aU8VecLenTyped dst) dst_off < 0 →
     multipart_checked_mp_encode_part_into_typed bnd name fname ctype body body_pos body_len
       dst dst_off = dst) ∧
    (multipart_checked_mp_boundary_valid_p_typed bnd 0 (aU8VecLenTyped bnd) = true →
     multipart_checked_name_safe_p_typed name 0 (aU8VecLenTyped name) = true →
     (aU8VecLenTyped fname > 0 →
       multipart_checked_mp_filename_safe_p_typed fname 0 (aU8VecLenTyped fname) = true) →
     (aU8VecLenTyped ctype > 0 →
       aU8VecLenTyped ctype ≤ 1024 ∧
       multipart_checked_ows_p_typed (multipart_checked_get_u8_typed ctype (aU8VecLenTyped ctype - 1)) = false ∧
       multipart_checked_ctype_valid_p_typed ctype 0 (aU8VecLenTyped ctype) = true) →
     multipart_checked_check_span_typed (aU8VecLenTyped body) body_pos body_len = true →
     multipart_checked_body_has_boundary_p_typed body body_pos body_len bnd (aU8VecLenTyped bnd) = true →
     multipart_checked_mp_encode_part_check_typed bnd name fname ctype body body_pos body_len
       (aU8VecLenTyped dst) dst_off = -14 ∧
     multipart_checked_mp_encode_part_into_typed bnd name fname ctype body body_pos body_len
       dst dst_off = dst) := by
  have htouch :
      multipart_checked_mp_encode_part_check_typed bnd name fname ctype body body_pos body_len
        (aU8VecLenTyped dst) dst_off < 0 →
      multipart_checked_mp_encode_part_into_typed bnd name fname ctype body body_pos body_len
        dst dst_off = dst := by
    intro hlt
    unfold multipart_checked_mp_encode_part_into_typed
    dsimp only
    rw [dite_eq_left hlt]
  refine ⟨htouch, ?_⟩
  intro hbnd hname hfname hctype hspan hinj
  have hchk : multipart_checked_mp_encode_part_check_typed bnd name fname ctype body body_pos body_len
      (aU8VecLenTyped dst) dst_off = -14 := by
    unfold multipart_checked_mp_encode_part_check_typed
    dsimp only
    rw [dite_eq_right (by rw [hbnd]; decide)]
    rw [dite_eq_right (by rw [hname]; decide)]
    have hfn_ok : (if _h : aU8VecLenTyped fname > 0 then !(multipart_checked_mp_filename_safe_p_typed fname 0 (aU8VecLenTyped fname)) else false) ≠ true := by
      by_cases hf : aU8VecLenTyped fname > 0
      · rw [dite_eq_left hf, hfname hf]; decide
      · rw [dite_eq_right hf]; decide
    rw [dite_eq_right hfn_ok]
    have hct_ok : (if _h : aU8VecLenTyped ctype > 0 then
                     if _h : aU8VecLenTyped ctype > 1024 then true
                     else if _h : multipart_checked_ows_p_typed (multipart_checked_get_u8_typed ctype (aU8VecLenTyped ctype - 1)) = true then true
                     else !(multipart_checked_ctype_valid_p_typed ctype 0 (aU8VecLenTyped ctype))
                   else false) ≠ true := by
      by_cases hc : aU8VecLenTyped ctype > 0
      · obtain ⟨hc1, hc2, hc3⟩ := hctype hc
        rw [dite_eq_left hc, dite_eq_right (by omega), dite_eq_right (by rw [hc2]; decide), hc3]; decide
      · rw [dite_eq_right hc]; decide
    rw [dite_eq_right hct_ok]
    rw [dite_eq_right (by rw [hspan]; decide)]
    by_cases hcap :
        (((((decide (multipart_checked_mp_encode_part_size_typed (aU8VecLenTyped bnd)
              (aU8VecLenTyped name) (aU8VecLenTyped fname) (aU8VecLenTyped ctype) body_len < 0) ||
            decide (aU8VecLenTyped dst < 0)) ||
           decide (dst_off < 0)) ||
          decide (dst_off > aU8VecLenTyped dst)) ||
         decide (multipart_checked_mp_encode_part_size_typed (aU8VecLenTyped bnd)
              (aU8VecLenTyped name) (aU8VecLenTyped fname) (aU8VecLenTyped ctype) body_len >
              aU8VecLenTyped dst - dst_off))) = true
    · rw [dite_eq_left hcap]
    · rw [dite_eq_right hcap, dite_eq_left hinj]
  exact ⟨hchk, htouch (by omega)⟩

/-- Public Theorem 14: Universal `mp-encode-close-into` fail-closed hygiene.
    Whenever `mp-encode-close-check < 0` (including any invalid boundary, which returns `-14`),
    `mp-encode-close-into` returns `dst` completely untouched. -/
theorem mp_encode_close_error_leaves_dst_untouched
    (bnd dst : List Int) (dst_off : Int) :
    (multipart_checked_mp_encode_close_check_typed bnd (aU8VecLenTyped dst) dst_off < 0 →
     multipart_checked_mp_encode_close_into_typed bnd dst dst_off = dst) ∧
    (multipart_checked_mp_boundary_valid_p_typed bnd 0 (aU8VecLenTyped bnd) = false →
     multipart_checked_mp_encode_close_check_typed bnd (aU8VecLenTyped dst) dst_off = -14 ∧
     multipart_checked_mp_encode_close_into_typed bnd dst dst_off = dst) := by
  have htouch :
      multipart_checked_mp_encode_close_check_typed bnd (aU8VecLenTyped dst) dst_off < 0 →
      multipart_checked_mp_encode_close_into_typed bnd dst dst_off = dst := by
    intro hlt
    unfold multipart_checked_mp_encode_close_into_typed
    dsimp only
    rw [dite_eq_left hlt]
  refine ⟨htouch, ?_⟩
  intro hbad
  have hchk : multipart_checked_mp_encode_close_check_typed bnd (aU8VecLenTyped dst) dst_off = -14 := by
    unfold multipart_checked_mp_encode_close_check_typed
    dsimp only
    rw [dite_eq_left (by rw [hbad]; decide)]
  exact ⟨hchk, htouch (by omega)⟩

private theorem clear_slots_loop_inv (out : List Int) (i end_v rem : Int) (hrem : rem ≥ 0)
    (hi0 : 0 ≤ i) (hend : end_v ≤ aI64VecLenTyped out) (hrem_ge : end_v - i ≤ rem) :
    let r := multipart_checked_clear_slots_loop_typed out i end_v rem hrem
    aI64VecLenTyped r = aI64VecLenTyped out ∧
    (∀ j, i ≤ j → j < end_v → aI64VecRefTyped r j = -1) ∧
    (∀ j, 0 ≤ j → (j < i ∨ end_v ≤ j) → aI64VecRefTyped r j = aI64VecRefTyped out j) := by
  fun_induction multipart_checked_clear_slots_loop_typed out i end_v rem hrem with
  | case1 =>
    refine ⟨rfl, by intro j hj0 hj1; omega, by intro j _ _; rfl⟩
  | case2 =>
    refine ⟨rfl, by intro j hj0 hj1; omega, by intro j _ _; rfl⟩
  | case3 out i rem _ hgt hlt ih =>
    have hlen1 : aI64VecLenTyped (multipart_checked_put_i64_typed out i (-1)) = aI64VecLenTyped out :=
      put_i64_len out i (-1)
    have hsub := ih (by omega) (by rw [hlen1]; exact hend) (by omega)
    refine ⟨by rw [hsub.1, hlen1], ?_, ?_⟩
    · intro j hj0 hj1
      by_cases hji : j = i
      · subst hji
        rw [hsub.2.2 j (by omega) (Or.inl (by omega))]
        exact put_i64_ref_same out j (-1) hi0 (by omega)
      · exact hsub.2.1 j (by omega) hj1
    · intro j hj0 hnot
      have hnot' : j < i + 1 ∨ end_v ≤ j := by omega
      rw [hsub.2.2 j hj0 hnot']
      exact put_i64_ref_ne out i j (-1) hj0 (by omega)

private theorem clear_slots_inv (out : List Int) (start end_v : Int)
    (hs0 : 0 ≤ start) :
    let r := multipart_checked_clear_slots_typed out start end_v
    let e := if end_v > aI64VecLenTyped out then aI64VecLenTyped out else end_v
    aI64VecLenTyped r = aI64VecLenTyped out ∧
    (∀ j, start ≤ j → j < e → aI64VecRefTyped r j = -1) ∧
    (∀ j, 0 ≤ j → (j < start ∨ e ≤ j) → aI64VecRefTyped r j = aI64VecRefTyped out j) := by
  dsimp only
  unfold multipart_checked_clear_slots_typed
  dsimp only
  have hns : ¬ (start < 0) := by omega
  simp only [hns, ↓reduceDIte]
  by_cases hgt : end_v > aI64VecLenTyped out
  · simp only [hgt, ↓reduceDIte, ↓reduceIte]
    by_cases hge : start ≥ aI64VecLenTyped out
    · rw [dite_eq_left hge]
      exact ⟨rfl, by intro j hj0 hj1; omega, by intro j _ _; rfl⟩
    · rw [dite_eq_right hge]
      exact clear_slots_loop_inv out start (aI64VecLenTyped out) (aI64VecLenTyped out - start) (by omega) hs0 (by omega) (by omega)
  · simp only [hgt, ↓reduceDIte, ↓reduceIte]
    by_cases hge : start ≥ end_v
    · rw [dite_eq_left hge]
      exact ⟨rfl, by intro j hj0 hj1; omega, by intro j _ _; rfl⟩
    · rw [dite_eq_right hge]
      exact clear_slots_loop_inv out start end_v (end_v - start) (by omega) hs0 (by omega) (by omega)

/-- Public Theorem 25 (Universal): RFC 5987/6266/2231 `filename*` (`-10`) and `name*` (`-9`)
    parameter rejection in `cd-apply-one-into` (RFC 7578 Section 4.2, case-insensitive). -/
theorem cd_apply_ext_param_star_rejected
    (buf out : List Int) (p end_v base : Int)
    (hb0 : 0 ≤ base + 6) (hb1 : base + 6 < aI64VecLenTyped out)
    (hk : let k0 := multipart_checked_trim_ows_left_typed buf p end_v
          let k1 := multipart_checked_scan_tchars_typed buf k0 end_v
          k0 < k1 ∧ k1 < end_v ∧ multipart_checked_get_u8_typed buf k1 = 61) :
    (let k0 := multipart_checked_trim_ows_left_typed buf p end_v
     let k1 := multipart_checked_scan_tchars_typed buf k0 end_v
     multipart_checked_match_filename_star_key_p_typed buf k0 k1 = true →
     aI64VecRefTyped (multipart_checked_cd_apply_one_into_typed buf p end_v out base) (base + 6) = -10) ∧
    (let k0 := multipart_checked_trim_ows_left_typed buf p end_v
     let k1 := multipart_checked_scan_tchars_typed buf k0 end_v
     multipart_checked_match_name_star_key_p_typed buf k0 k1 = true →
     aI64VecRefTyped (multipart_checked_cd_apply_one_into_typed buf p end_v out base) (base + 6) = -9) := by
  dsimp only at hk ⊢
  obtain ⟨hk_lt, hk_end, hk_eq⟩ := hk
  have hc1 : (if _h : multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v ≤
                      multipart_checked_trim_ows_left_typed buf p end_v then true
              else if _h : multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v ≥ end_v then true
              else !(decide (multipart_checked_get_u8_typed buf (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v) = 61))) ≠ true := by
    rw [dite_eq_right (by omega), dite_eq_right (by omega), hk_eq]; decide
  constructor
  · intro hfn_star
    unfold multipart_checked_cd_apply_one_into_typed
    dsimp only
    rw [dite_eq_right hc1, dite_eq_left hfn_star, put_i64_ref_same out (base + 6) _ hb0 hb1]
  · intro hnm_star
    unfold multipart_checked_cd_apply_one_into_typed
    dsimp only
    have hnot_fn := match_name_star_not_filename_star buf
        (multipart_checked_trim_ows_left_typed buf p end_v)
        (multipart_checked_scan_tchars_typed buf (multipart_checked_trim_ows_left_typed buf p end_v) end_v)
        hnm_star
    rw [dite_eq_right hc1, dite_eq_right hnot_fn, dite_eq_left hnm_star,
        put_i64_ref_same out (base + 6) _ hb0 hb1]

/-- Public Theorem 26 (Universal): `fail-out` clears the entire part table to `-1` on error
    for both `mp-index-parts-into` (`part_base = 0`) and `mp-parse-into` (`part_base = 8`),
    preventing any stale part row from surviving an error. -/
theorem fail_out_clears_part_table (out : List Int) (max_parts err : Int)
    (hmp0 : 0 ≤ max_parts) (hmp1 : max_parts ≤ 1048576) :
    (let r := multipart_checked_fail_out_typed out 0 max_parts err
     aI64VecLenTyped r = aI64VecLenTyped out ∧
     ∀ j, 0 ≤ j → j < 8 * max_parts → j < aI64VecLenTyped out → aI64VecRefTyped r j = -1) ∧
    (8 ≤ aI64VecLenTyped out →
     let r := multipart_checked_fail_out_typed out 8 max_parts err
     aI64VecLenTyped r = aI64VecLenTyped out ∧
     aI64VecRefTyped r 0 = err ∧
     (∀ j, 1 ≤ j → j ≤ 7 → aI64VecRefTyped r j = -1) ∧
     (∀ j, 8 ≤ j → j < 8 + 8 * max_parts → j < aI64VecLenTyped out → aI64VecRefTyped r j = -1)) := by
  have hmp_ok : (decide (max_parts < 0) || decide (max_parts > 1048576)) ≠ true := by
    intro h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
  constructor
  · dsimp only
    unfold multipart_checked_fail_out_typed multipart_checked_table_clear_end_typed
    rw [dite_eq_right (by omega), dite_eq_left rfl]
    dsimp only
    rw [dite_eq_right hmp_ok]
    by_cases hlt : 0 + 8 * max_parts < aI64VecLenTyped out
    · rw [dite_eq_left hlt]
      have hcl := clear_slots_inv out 0 (0 + 8 * max_parts) (by omega)
      refine ⟨hcl.1, ?_⟩
      intro j hj0 hj1 _
      apply hcl.2.1 j hj0
      split <;> omega
    · rw [dite_eq_right hlt]
      have hcl := clear_slots_inv out 0 (aI64VecLenTyped out) (by omega)
      refine ⟨hcl.1, ?_⟩
      intro j hj0 _ hj2
      apply hcl.2.1 j hj0
      split <;> omega
  · intro hlen8
    dsimp only
    unfold multipart_checked_fail_out_typed multipart_checked_table_clear_end_typed
    rw [dite_eq_right (by omega), dite_eq_right (by omega)]
    dsimp only
    rw [dite_eq_right hmp_ok]
    by_cases hlt : 8 + 8 * max_parts < aI64VecLenTyped out
    · rw [dite_eq_left hlt]
      have hcl := clear_slots_inv out 8 (8 + 8 * max_parts) (by omega)
      have hmid_len : 8 ≤ aI64VecLenTyped (multipart_checked_clear_slots_typed out 8 (8 + 8 * max_parts)) := by
        rw [hcl.1]; exact hlen8
      have hmf := meta_fail_hygiene (multipart_checked_clear_slots_typed out 8 (8 + 8 * max_parts)) err hmid_len
      refine ⟨by rw [hmf.1, hcl.1], hmf.2.1, hmf.2.2, ?_⟩
      intro j hj8 hj1 _
      unfold multipart_checked_meta_fail_typed multipart_checked_meta_write_typed
      rw [dite_eq_right (by omega)]
      repeat (rw [put_i64_ref_ne _ _ j _ (by omega) (by omega)])
      apply hcl.2.1 j hj8
      split <;> omega
    · rw [dite_eq_right hlt]
      have hcl := clear_slots_inv out 8 (aI64VecLenTyped out) (by omega)
      have hmid_len : 8 ≤ aI64VecLenTyped (multipart_checked_clear_slots_typed out 8 (aI64VecLenTyped out)) := by
        rw [hcl.1]; exact hlen8
      have hmf := meta_fail_hygiene (multipart_checked_clear_slots_typed out 8 (aI64VecLenTyped out)) err hmid_len
      refine ⟨by rw [hmf.1, hcl.1], hmf.2.1, hmf.2.2, ?_⟩
      intro j hj8 _ hj2
      unfold multipart_checked_meta_fail_typed multipart_checked_meta_write_typed
      rw [dite_eq_right (by omega)]
      repeat (rw [put_i64_ref_ne _ _ j _ (by omega) (by omega)])
      apply hcl.2.1 j hj8
      split <;> omega

/-- Public Theorem 27 (Universal): `clear-tail-parts` preserves length and active rows
    `[0 .. part_base + 8 * pcount)` while clearing every unused row
    `[part_base + 8 * pcount .. min(part_base + 8 * max_parts, len))` to `-1` on shorter success. -/
theorem clear_tail_parts_clears_unused (out : List Int) (part_base pcount max_parts : Int)
    (hpb : 0 ≤ part_base) (hpc : 0 ≤ pcount) (hmp : pcount ≤ max_parts) (hmp1 : max_parts ≤ 1048576) :
    let r := multipart_checked_clear_tail_parts_typed out part_base pcount max_parts
    aI64VecLenTyped r = aI64VecLenTyped out ∧
    (∀ j, 0 ≤ j → j < part_base + 8 * pcount → aI64VecRefTyped r j = aI64VecRefTyped out j) ∧
    (∀ j, part_base + 8 * pcount ≤ j → j < part_base + 8 * max_parts → j < aI64VecLenTyped out →
      aI64VecRefTyped r j = -1) := by
  dsimp only
  unfold multipart_checked_clear_tail_parts_typed multipart_checked_table_clear_end_typed
  rw [dite_eq_right (by omega)]
  dsimp only
  have hmp_ok : (decide (max_parts < 0) || decide (max_parts > 1048576)) ≠ true := by
    intro h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
  rw [dite_eq_right hmp_ok]
  by_cases hlt : part_base + 8 * max_parts < aI64VecLenTyped out
  · rw [dite_eq_left hlt]
    have hcl := clear_slots_inv out (part_base + 8 * pcount) (part_base + 8 * max_parts) (by omega)
    refine ⟨hcl.1, fun j hj0 hjlt => hcl.2.2 j hj0 (Or.inl hjlt), ?_⟩
    intro j hj0 hj1 _
    apply hcl.2.1 j hj0
    split <;> omega
  · rw [dite_eq_right hlt]
    have hcl := clear_slots_inv out (part_base + 8 * pcount) (aI64VecLenTyped out) (by omega)
    refine ⟨hcl.1, fun j hj0 hjlt => hcl.2.2 j hj0 (Or.inl hjlt), ?_⟩
    intro j hj0 _ hj2
    apply hcl.2.1 j hj0
    split <;> omega

/-- Public Theorem 28 (Universal): Bounded body delimiter scan in `part-body-len`.
    When `min(max_part, rem_total) = 0`, `0 <= bstart < end_v`, and `buf[bstart] > 13`,
    `part-body-len` immediately returns `-12` after inspecting ONLY byte `bstart`,
    regardless of `end_v` or any bytes in `buf[bstart+1..end_v)` (O(1) DoS bound). -/
theorem part_body_len_bounded_cap_zero_neg12
    (buf bnd : List Int) (bstart end_v blen max_part rem_total : Int) (allow_lf : Bool)
    (hb0 : 0 ≤ bstart) (hlt : bstart < end_v)
    (hcap : (if max_part < rem_total then max_part else rem_total) = 0)
    (hgt13 : multipart_checked_get_u8_typed buf bstart > 13) :
    multipart_checked_part_body_len_typed buf bstart end_v bnd blen allow_lf max_part rem_total = -12 := by
  unfold multipart_checked_part_body_len_typed
  rw [dite_eq_right (by omega), dite_eq_right (by omega)]
  dsimp only
  have hcap' : (if _h : max_part < rem_total then max_part else rem_total) = 0 := by
    by_cases h : max_part < rem_total
    · simp only [h, ↓reduceIte] at hcap; rw [dite_eq_left h]; exact hcap
    · simp only [h, ↓reduceIte] at hcap; rw [dite_eq_right h]; exact hcap
  have hstep : multipart_checked_find_delim_loop_typed buf bstart (bstart + 0 + 1) end_v bnd blen allow_lf 1 (-12) (bstart + 0 + 1 - bstart) = -12 := by
    rw [multipart_checked_find_delim_loop_typed.eq_def]
    rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_left hgt13]
    rw [multipart_checked_find_delim_loop_typed.eq_def]
    rw [dite_eq_left (by omega)]
  simp only [hcap', show ¬ ((0 : Int) < 0) by omega,
             show decide (end_v - bstart > 0) = true by simp only [decide_eq_true_eq]; omega,
             ↓reduceDIte, hstep, show (-12 : Int) < 0 by omega]

/-! ## Section 4: Concrete End-to-End Extracted Witnesses -/

private def s2b (s : String) : List Int :=
  s.toList.map (fun c => (c.toNat : Int))

private def wBnd : List Int := s2b "B"

/-- Public Theorem 15 (Concrete Witness): Valid 2-part field + file upload indexing via `mp-parse-into`. -/
theorem witness_valid_multipart_field_and_file_index :
    let payload := s2b (
      "--B\r\n" ++
      "Content-Disposition: form-data; name=\"u\"\r\n" ++
      "\r\n" ++
      "1\r\n" ++
      "--B\r\n" ++
      "Content-Disposition: form-data; name=\"f\"; filename=\"a\"\r\n" ++
      "Content-Type: a/b\r\n" ++
      "\r\n" ++
      "2\r\n" ++
      "--B--\r\n")
    multipart_checked_mp_parse_into_typed payload 0 (aU8VecLenTyped payload) wBnd 0 2 256 64 256
      (multipart_checked_mp_buf_new_typed 2) =
    [144, 2, 2, 1, 0, 144, 0, 3,
     43, 1, -1, 0, -1, 0, 49, 1,
     95, 1, 109, 1, 127, 3, 134, 1] := by
  decide +kernel

/-- Public Theorem 16 (Concrete Witness): `Content-Type` boundary extraction via
    `mp-extract-boundary-len` and `mp-extract-boundary-into`. -/
theorem witness_extract_boundary_content_type :
    let ct := s2b "multipart/form-data; boundary=\"AaB\""
    let dst := aU8VecMakeTyped 3 0
    multipart_checked_mp_extract_boundary_len_typed ct 0 (aU8VecLenTyped ct) = 3 ∧
    multipart_checked_mp_extract_boundary_into_typed ct 0 (aU8VecLenTyped ct) dst 0 = s2b "AaB" := by
  decide +kernel

/-- Public Theorem 17 (Concrete Witness): End-to-end path-traversal & NUL filename rejection (`-10`)
    for `../x`, `..\w`, `C:\e`, and embedded NUL byte. -/
theorem witness_path_traversal_rejected_neg10 :
    let p1 := s2b "--B\r\nContent-Disposition: form-data; name=\"f\"; filename=\"../x\"\r\n"
    let cd2 := s2b "form-data; name=\"f\"; filename=\"a" ++ [0] ++ s2b "b\""
    let cd3 := s2b "form-data; name=\"f\"; filename=\"..\\w\""
    let cd4 := s2b "form-data; name=\"f\"; filename=\"C:\\e\""
    let out0 := aI64VecMakeTyped 8 (-1)
    multipart_checked_mp_validate_typed p1 0 (aU8VecLenTyped p1) wBnd 0 4 256 64 256 = -10 ∧
    aI64VecRefTyped (multipart_checked_parse_cd_into_typed cd2 0 (aU8VecLenTyped cd2) out0 0) 6 = -10 ∧
    aI64VecRefTyped (multipart_checked_parse_cd_into_typed cd3 0 (aU8VecLenTyped cd3) out0 0) 6 = -10 ∧
    aI64VecRefTyped (multipart_checked_parse_cd_into_typed cd4 0 (aU8VecLenTyped cd4) out0 0) 6 = -10 := by
  decide +kernel

/-- Public Theorem 18 (Concrete Witness): Duplicate `Content-Disposition` rejected with `-9`. -/
theorem witness_dup_cd_rejected_neg9 :
    let p := s2b "--B\r\nContent-Disposition: form-data; name=\"a\"\r\nContent-Disposition: x\r\n"
    multipart_checked_mp_validate_typed p 0 (aU8VecLenTyped p) wBnd 0 4 256 64 256 = -9 := by
  decide +kernel

/-- Public Theorem 19 (Concrete Witness): `obs-fold` header continuation line rejected with `-8`. -/
theorem witness_obs_fold_rejected_neg8 :
    let p := s2b "--B\r\n x\r\n"
    multipart_checked_mp_validate_typed p 0 (aU8VecLenTyped p) wBnd 0 4 256 64 256 = -8 := by
  decide +kernel

/-- Public Theorem 20 (Concrete Witness): `Content-Transfer-Encoding` rejected with `-13`. -/
theorem witness_cte_rejected_neg13 :
    let p := s2b "--B\r\nContent-Transfer-Encoding: 8\r\n"
    multipart_checked_mp_validate_typed p 0 (aU8VecLenTyped p) wBnd 0 4 256 64 256 = -13 := by
  decide +kernel

/-- Public Theorem 21 (Concrete Witness): Bare LF (with `flags = 0`) and bare CR rejected with `-5`. -/
theorem witness_bare_cr_and_lf_rejected_neg5 :
    let pLf := s2b "--B--\n"
    let pCr := s2b "--B--\r"
    multipart_checked_mp_validate_typed pLf 0 (aU8VecLenTyped pLf) wBnd 0 4 256 64 256 = -5 ∧
    multipart_checked_mp_validate_typed pCr 0 (aU8VecLenTyped pCr) wBnd 0 4 256 64 256 = -5 := by
  decide +kernel

/-- Public Theorem 22 (Concrete Witness): Forbidden preamble (`-3`) and forbidden epilogue (`-4`)
    under strict flags (`0`), accepted when `FLAG-ALLOW-PREAMBLE` (`1`) / `FLAG-ALLOW-EPILOGUE` (`2`) are set. -/
theorem witness_preamble_and_epilogue_caps_neg3_neg4 :
    let pPre := s2b "p\r\n--B--\r\n"
    let pEpi := s2b "--B--\r\ne"
    multipart_checked_mp_validate_typed pPre 0 (aU8VecLenTyped pPre) wBnd 0 4 256 64 256 = -3 ∧
    multipart_checked_mp_validate_typed pPre 0 (aU8VecLenTyped pPre) wBnd 1 4 256 64 256 = aU8VecLenTyped pPre ∧
    multipart_checked_mp_validate_typed pEpi 0 (aU8VecLenTyped pEpi) wBnd 0 4 256 64 256 = -4 ∧
    multipart_checked_mp_validate_typed pEpi 0 (aU8VecLenTyped pEpi) wBnd 2 4 256 64 256 = aU8VecLenTyped pEpi - 1 := by
  decide +kernel

/-- Public Theorem 23 (Concrete Witness): `max-parts` exceeded (`-6`) and `max-part-bytes` exceeded (`-12`). -/
theorem witness_max_parts_and_max_part_bytes_neg6_neg12 :
    let pOne := s2b "--B\r\nContent-Disposition: form-data; name=\"a\"\r\n\r\n12\r\n--B--\r\n"
    multipart_checked_mp_validate_typed pOne 0 (aU8VecLenTyped pOne) wBnd 0 0 256 64 256 = -6 ∧
    multipart_checked_mp_validate_typed pOne 0 (aU8VecLenTyped pOne) wBnd 0 4 256 1 256 = -12 := by
  decide +kernel

/-- Public Theorem 24 (Concrete Witness): Canonical `mp-encode-part-into` + `mp-encode-close-into`
    round-trip validated by `mp-validate`, plus boundary-injection-in-body rejection (`-14`, `dst` untouched). -/
theorem witness_encode_part_close_roundtrip_and_injection :
    let name := s2b "f"
    let fname := s2b "a"
    let ctype := s2b "a/b"
    let body := s2b "x"
    let psz := multipart_checked_mp_encode_part_size_typed 1 1 1 3 1
    let csz := multipart_checked_mp_encode_close_size_typed 1
    let dst0 := aU8VecMakeTyped (psz + csz) 0
    let dst1 := multipart_checked_mp_encode_part_into_typed wBnd name fname ctype body 0 1 dst0 0
    let dst2 := multipart_checked_mp_encode_close_into_typed wBnd dst1 psz
    let evilBody := s2b "x\r\n--B\r\ny"
    let guardDst := aU8VecMakeTyped 8 77
    multipart_checked_mp_validate_typed dst2 0 (psz + csz) wBnd 0 4 256 64 256 = psz + csz ∧
    multipart_checked_mp_encode_part_check_typed wBnd name fname ctype evilBody 0 (aU8VecLenTyped evilBody) 128 0 = -14 ∧
    multipart_checked_mp_encode_part_into_typed wBnd name fname ctype evilBody 0 (aU8VecLenTyped evilBody) guardDst 0 = guardDst := by
  decide +kernel

/-- Public Theorem 29 (Concrete Witness): End-to-end RFC 5987/6266 `filename*` (`-10`)
    and `name*` (`-9`) rejection across mixed-case and percent-encoded traversal payloads. -/
theorem witness_rfc5987_filename_star_and_name_star_rejected :
    let p1 := s2b "--B\r\nContent-Disposition: form-data; filename*=UTF-8''..%2Fx\r\n"
    let cd2 := s2b "form-data; name=\"a\"; NAME*=\"b\""
    let out0 := aI64VecMakeTyped 8 (-1)
    multipart_checked_mp_validate_typed p1 0 (aU8VecLenTyped p1) wBnd 0 4 256 64 256 = -10 ∧
    aI64VecRefTyped (multipart_checked_parse_cd_into_typed cd2 0 (aU8VecLenTyped cd2) out0 0) 6 = -9 := by
  decide +kernel

/-- Public Theorem 30 (Concrete Witness): Stale part-table rows cleared to `-1` on BOTH
    shorter success (dirty 2-part table -> 0-part parse) and `-3` error reuse in `mp-index-parts-into`. -/
theorem witness_stale_table_cleared_shorter_and_error :
    let dirty : List Int := [43, 1, -1, 0, -1, 0, 49, 1, 95, 1, 109, 1, 127, 3, 134, 1]
    let empty := s2b "--B--\r\n"
    let nope := s2b "nope"
    let t1 := multipart_checked_mp_index_parts_into_typed empty 0 (aU8VecLenTyped empty) wBnd 0 2 256 64 256 dirty
    let t2 := multipart_checked_mp_index_parts_into_typed nope 0 4 wBnd 0 2 256 64 256 dirty
    t1 = [-1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1] ∧
    t2 = [-1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1] := by
  decide +kernel

/-- Public Theorem 31 (Concrete Witness): Bounded body delimiter scan accepts exact
    `body_len == max_part == 0` and rejects `body_len == 1` with `-12`. -/
theorem witness_bounded_body_scan_exact_and_over :
    let b0 := s2b "\r\n--B--\r\n"
    let b1 := s2b "x\r\n--B--\r\n"
    multipart_checked_part_body_len_typed b0 0 (aU8VecLenTyped b0) wBnd 1 false 0 0 = 0 ∧
    multipart_checked_part_body_len_typed b1 0 (aU8VecLenTyped b1) wBnd 1 false 0 64 = -12 := by
  decide +kernel

/-- Public Theorem 32 (Universal): `finish-delim-line` enforces the 64-byte RFC 2046 s5.1.1
    delimiter transport-padding cap in O(1), returning `-5` whenever > 64 OWS bytes follow
    `--boundary` or `--boundary--`. -/
theorem finish_delim_line_rejects_over_64_lws
    (buf : List Int) (after end_v : Int) (is_close allow_lf : Bool) :
    let lws_cap := if _h : end_v - after < 65 then end_v else after + 65
    multipart_checked_trim_ows_left_typed buf after lws_cap - after > 64 →
    multipart_checked_finish_delim_line_typed buf after end_v is_close allow_lf = -5 := by
  intro lws_cap hgt
  unfold multipart_checked_finish_delim_line_typed
  dsimp only
  rw [dite_eq_left hgt]

/-- Public Theorem 33 (Concrete Witness): `finish-delim-line` accepts exact 64 spaces of
    delimiter transport padding before CRLF (`= 66`), and rejects 65 spaces with `-5`. -/
theorem witness_delim_lws_64_accept_65_reject :
    let sp64 := aU8VecMakeTyped 64 32
    let sp65 := aU8VecMakeTyped 65 32
    let crlf := s2b "\r\n"
    let ok64 := sp64 ++ crlf
    let bad65 := sp65 ++ crlf
    multipart_checked_finish_delim_line_typed ok64 0 (aU8VecLenTyped ok64) true false = 66 ∧
    multipart_checked_finish_delim_line_typed bad65 0 (aU8VecLenTyped bad65) true false = -5 := by
  decide +kernel

/-- Public Theorem 34 (Universal): `mp-encode-part-check` rejects undersized `dst` with `-14`
    (and `mp-encode-part-into` leaves `dst` untouched) before scanning `body` for `--boundary`,
    requiring zero hypotheses on `body-has-boundary?`. -/
theorem mp_encode_part_undersized_dst_rejects_neg14
    (bnd name fname ctype body dst : List Int)
    (body_pos body_len dst_off : Int) :
    multipart_checked_mp_boundary_valid_p_typed bnd 0 (aU8VecLenTyped bnd) = true →
    multipart_checked_name_safe_p_typed name 0 (aU8VecLenTyped name) = true →
    (aU8VecLenTyped fname > 0 →
      multipart_checked_mp_filename_safe_p_typed fname 0 (aU8VecLenTyped fname) = true) →
    (aU8VecLenTyped ctype > 0 →
      aU8VecLenTyped ctype ≤ 1024 ∧
      multipart_checked_ows_p_typed (multipart_checked_get_u8_typed ctype (aU8VecLenTyped ctype - 1)) = false ∧
      multipart_checked_ctype_valid_p_typed ctype 0 (aU8VecLenTyped ctype) = true) →
    multipart_checked_check_span_typed (aU8VecLenTyped body) body_pos body_len = true →
    (let sz := multipart_checked_mp_encode_part_size_typed (aU8VecLenTyped bnd)
          (aU8VecLenTyped name) (aU8VecLenTyped fname) (aU8VecLenTyped ctype) body_len
     sz < 0 ∨ dst_off < 0 ∨ dst_off > aU8VecLenTyped dst ∨ sz > aU8VecLenTyped dst - dst_off) →
    multipart_checked_mp_encode_part_check_typed bnd name fname ctype body body_pos body_len
      (aU8VecLenTyped dst) dst_off = -14 ∧
    multipart_checked_mp_encode_part_into_typed bnd name fname ctype body body_pos body_len
      dst dst_off = dst := by
  intro hbnd hname hfname hctype hspan hcap
  have hchk : multipart_checked_mp_encode_part_check_typed bnd name fname ctype body body_pos body_len
      (aU8VecLenTyped dst) dst_off = -14 := by
    unfold multipart_checked_mp_encode_part_check_typed
    dsimp only
    rw [dite_eq_right (by rw [hbnd]; decide)]
    rw [dite_eq_right (by rw [hname]; decide)]
    have hfn_ok : (if _h : aU8VecLenTyped fname > 0 then !(multipart_checked_mp_filename_safe_p_typed fname 0 (aU8VecLenTyped fname)) else false) ≠ true := by
      by_cases hf : aU8VecLenTyped fname > 0
      · rw [dite_eq_left hf, hfname hf]; decide
      · rw [dite_eq_right hf]; decide
    rw [dite_eq_right hfn_ok]
    have hct_ok : (if _h : aU8VecLenTyped ctype > 0 then
                     if _h : aU8VecLenTyped ctype > 1024 then true
                     else if _h : multipart_checked_ows_p_typed (multipart_checked_get_u8_typed ctype (aU8VecLenTyped ctype - 1)) = true then true
                     else !(multipart_checked_ctype_valid_p_typed ctype 0 (aU8VecLenTyped ctype))
                   else false) ≠ true := by
      by_cases hc : aU8VecLenTyped ctype > 0
      · obtain ⟨hc1, hc2, hc3⟩ := hctype hc
        rw [dite_eq_left hc, dite_eq_right (by omega), dite_eq_right (by rw [hc2]; decide), hc3]; decide
      · rw [dite_eq_right hc]; decide
    rw [dite_eq_right hct_ok]
    rw [dite_eq_right (by rw [hspan]; decide)]
    have hbad :
        (((((decide (multipart_checked_mp_encode_part_size_typed (aU8VecLenTyped bnd)
              (aU8VecLenTyped name) (aU8VecLenTyped fname) (aU8VecLenTyped ctype) body_len < 0) ||
            decide (aU8VecLenTyped dst < 0)) ||
           decide (dst_off < 0)) ||
          decide (dst_off > aU8VecLenTyped dst)) ||
         decide (multipart_checked_mp_encode_part_size_typed (aU8VecLenTyped bnd)
              (aU8VecLenTyped name) (aU8VecLenTyped fname) (aU8VecLenTyped ctype) body_len >
              aU8VecLenTyped dst - dst_off))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hcap with h1 | h2 | h3 | h4
      · exact Or.inl (Or.inl (Or.inl (Or.inl h1)))
      · exact Or.inl (Or.inl (Or.inr h2))
      · exact Or.inl (Or.inr h3)
      · exact Or.inr h4
    rw [dite_eq_left hbad]
  refine ⟨hchk, ?_⟩
  unfold multipart_checked_mp_encode_part_into_typed
  dsimp only
  rw [hchk, dite_eq_left (by decide)]

/-! ## Section 5: Complete Axiom Audit (100% of Public Theorems) -/

#print axioms mp_flags_valid_iff
#print axioms mp_bchar_rfc2046_iff
#print axioms mp_boundary_valid_bounds
#print axioms mp_boundary_valid_all_bchar
#print axioms meta_fail_hygiene
#print axioms mp_validate_bad_flags_clears_meta
#print axioms mp_filename_safe_rejects_bad_byte
#print axioms mp_filename_safe_rejects_dot_and_dotdot
#print axioms cd_apply_unsafe_filename_rejects_neg10
#print axioms parse_one_hdr_cte_smuggling_impossible
#print axioms parse_one_hdr_obs_fold_and_ctl_rejects_neg8
#print axioms strict_crlf_rejects_bare_cr_and_bare_lf
#print axioms mp_encode_part_error_leaves_dst_untouched
#print axioms mp_encode_close_error_leaves_dst_untouched
#print axioms witness_valid_multipart_field_and_file_index
#print axioms witness_extract_boundary_content_type
#print axioms witness_path_traversal_rejected_neg10
#print axioms witness_dup_cd_rejected_neg9
#print axioms witness_obs_fold_rejected_neg8
#print axioms witness_cte_rejected_neg13
#print axioms witness_bare_cr_and_lf_rejected_neg5
#print axioms witness_preamble_and_epilogue_caps_neg3_neg4
#print axioms witness_max_parts_and_max_part_bytes_neg6_neg12
#print axioms witness_encode_part_close_roundtrip_and_injection
#print axioms cd_apply_ext_param_star_rejected
#print axioms fail_out_clears_part_table
#print axioms clear_tail_parts_clears_unused
#print axioms part_body_len_bounded_cap_zero_neg12
#print axioms witness_rfc5987_filename_star_and_name_star_rejected
#print axioms witness_stale_table_cleared_shorter_and_error
#print axioms witness_bounded_body_scan_exact_and_over
#print axioms finish_delim_line_rejects_over_64_lws
#print axioms witness_delim_lws_64_accept_65_reject
#print axioms mp_encode_part_undersized_dst_rejects_neg14

end MultipartCheckedProof
