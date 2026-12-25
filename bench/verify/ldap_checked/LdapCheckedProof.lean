-- @alien-proof: extracted
-- RFC 4511 LDAPv3 strict definite BER wire codec proofs over mechanical typed extraction.
-- Clean-room checked-wire approach inspired by https://github.com/anthropics/rattle.
import LdapCheckedExtracted

namespace LdapCheckedProof
open AlienPrelude LdapCheckedExtracted
set_option linter.unusedSimpArgs false

private def valMsg (b : List Int) (f : Int) : Int :=
  ldap_checked_ldap_validate_typed b 0 (aU8VecLenTyped b) f 268435456 1 64

private def valPipe (b : List Int) (f : Int) (mm mms md : Int) : Int :=
  ldap_checked_ldap_validate_typed b 0 (aU8VecLenTyped b) f mm mms md

-- ==========================================================================
-- 1. Universal Preflight, Policy & Metadata Safety Contracts
-- ==========================================================================

theorem preflight_exact (size p e f max_msg max_msgs max_depth : Int) :
    ldap_checked_preflight_typed size p e f max_msg max_msgs max_depth =
      if p < 0 ∨ e < p ∨ f < 0 ∨ f > 31 ∨ max_msg < 0 ∨ max_msgs < 0 ∨ max_depth < 0 ∨ max_depth > 64 then -1
      else if e > size ∨ p = e then -2 else if max_msgs = 0 then -10 else 0 := by
  simp only [ldap_checked_preflight_typed, Bool.or_eq_true, decide_eq_true_eq, or_assoc]
  rfl

theorem invalid_policy_rejects (b : List Int) (p e f max_msg max_msgs max_depth : Int)
    (bad : f < 0 ∨ f > 31) :
    ldap_checked_ldap_validate_typed b p e f max_msg max_msgs max_depth = -1 := by
  have h : ldap_checked_preflight_typed (aU8VecLenTyped b) p e f max_msg max_msgs max_depth = -1 := by
    unfold ldap_checked_preflight_typed
    rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
  unfold ldap_checked_ldap_validate_typed ldap_checked_ldap_validate_into_typed
  rw [dite_eq_right (by decide)]
  dsimp only
  rw [dite_eq_left (by simp only [h, Bool.or_eq_true, decide_eq_true_eq]; omega)]
  rw [h]
  rfl

theorem undersized_meta_rejects (b : List Int) (p e f max_msg max_msgs max_depth : Int)
    (m : List Int) (hm : aI64VecLenTyped m < 8) :
    ldap_checked_ldap_meta_rc_typed
      (ldap_checked_ldap_validate_into_typed b p e f max_msg max_msgs max_depth m) = -1 := by
  unfold ldap_checked_ldap_validate_into_typed
  dsimp only
  rw [dite_eq_left hm]
  split
  · unfold ldap_checked_ldap_meta_rc_typed ldap_checked_status_typed ldap_checked_store_typed
    rw [dite_eq_left]
    simp only [aI64VecLenTyped, aI64VecSetTyped] at hm ⊢
    split
    · simp only [show ¬(0 : Int) < 0 by decide, ↓reduceIte, List.length_set]; exact hm
    · exact hm
  · unfold ldap_checked_ldap_meta_rc_typed
    rw [dite_eq_left hm]

-- ==========================================================================
-- 2. Strict Definite BER Length & Minimal INTEGER Universal Contracts
-- ==========================================================================

theorem len_size_exact (v : Int) :
    let w := ldap_checked_ldap_len_size_typed v
    (w = -3 ↔ v < 0 ∨ v > 2147483647) ∧ (w = 1 ↔ 0 ≤ v ∧ v < 128) ∧
    (w = 2 ↔ 128 ≤ v ∧ v < 256) ∧ (w = 3 ↔ 256 ≤ v ∧ v < 65536) ∧
    (w = 4 ↔ 65536 ≤ v ∧ v < 16777216) ∧ (w = 5 ↔ 16777216 ≤ v ∧ v ≤ 2147483647) := by
  simp only [ldap_checked_ldap_len_size_typed]
  repeat' split
  all_goals omega

theorem len_indefinite_reserved_reject (b : List Int) (p e : Int) (strict : Bool)
    (hp0 : 0 ≤ p) (hpe : p < e) (heb : e ≤ aU8VecLenTyped b)
    (hbad : ldap_checked_oct_typed b p = 128 ∨ ldap_checked_oct_typed b p = 255) :
    ldap_checked_ldap_len_hdr_size_typed b p e strict = -3 ∧
    ldap_checked_ldap_read_len_typed b p e strict = -3 := by
  have h1 : ldap_checked_ldap_len_hdr_size_typed b p e strict = -3 := by
    unfold ldap_checked_ldap_len_hdr_size_typed
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
    dsimp only
    rw [dite_eq_right (by omega)]
    rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad)]
  refine ⟨h1, ?_⟩
  unfold ldap_checked_ldap_read_len_typed
  rw [h1]
  rw [dite_eq_left (by omega)]

theorem len_short_exact (b : List Int) (p e : Int) (strict : Bool)
    (hp0 : 0 ≤ p) (hpe : p < e) (heb : e ≤ aU8VecLenTyped b)
    (hshort : ldap_checked_oct_typed b p < 128) :
    ldap_checked_ldap_len_hdr_size_typed b p e strict =
      if ldap_checked_oct_typed b p > e - (p + 1) then -3 else 1 := by
  unfold ldap_checked_ldap_len_hdr_size_typed
  rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
  dsimp only
  rw [dite_eq_left hshort]
  rfl

theorem len_wire_and_strict :
    ldap_checked_ldap_read_len_typed [0] 0 1 true = 0 ∧
    ldap_checked_ldap_read_len_typed [127] 0 1 true = -3 ∧
    ldap_checked_ldap_read_len_typed [128] 0 1 false = -3 ∧
    ldap_checked_ldap_read_len_typed [255] 0 1 false = -3 ∧
    ldap_checked_ldap_read_len_typed [133, 1, 0, 0, 0, 0] 0 6 false = -3 ∧
    ldap_checked_ldap_read_len_typed [133, 0, 0, 0, 0, 0] 0 6 false = -3 ∧
    ldap_checked_ldap_read_len_typed [129, 2, 0] 0 3 false = -3 ∧
    ldap_checked_ldap_read_len_typed [132, 128, 0, 0, 0] 0 5 false = -3 ∧
    ldap_checked_ldap_read_len_typed [129, 5, 0, 0, 0, 0, 0] 0 7 true = -3 ∧
    ldap_checked_ldap_read_len_typed [129, 5, 0, 0, 0, 0, 0] 0 7 false = 5 ∧
    ldap_checked_ldap_read_len_typed [130, 0, 1, 0] 0 4 true = -3 ∧
    ldap_checked_ldap_read_len_typed [130, 0, 1, 0] 0 4 false = 1 ∧
    ldap_checked_ldap_len_hdr_size_typed [131, 0, 0, 0] 0 4 false = 4 ∧
    ldap_checked_ldap_len_hdr_size_typed [132, 0, 0, 0, 0] 0 5 false = 5 ∧
    ldap_checked_ldap_read_len_typed [130, 0] 0 2 false = -3 ∧
    valMsg [48, 129, 5, 2, 1, 1, 66, 0] 0 = 0 ∧
    valMsg [48, 129, 5, 2, 1, 1, 66, 0] 1 = -3 := by decide +kernel

theorem int_size_exact (v : Int) :
    let w := ldap_checked_ldap_int_size_typed v
    (w = -4 ↔ v < 0 ∨ v > 2147483647) ∧ (w = 1 ↔ 0 ≤ v ∧ v < 128) ∧
    (w = 2 ↔ 128 ≤ v ∧ v < 32768) ∧ (w = 3 ↔ 32768 ≤ v ∧ v < 8388608) ∧
    (w = 4 ↔ 8388608 ≤ v ∧ v ≤ 2147483647) := by
  simp only [ldap_checked_ldap_int_size_typed, Bool.or_eq_true, decide_eq_true_eq]
  repeat' split
  all_goals omega

theorem int_negative_reject (b : List Int) (s n : Int)
    (hn1 : 1 ≤ n) (hn4 : n ≤ 4) (hs : 0 ≤ s) (hfit : n ≤ aU8VecLenTyped b - s)
    (hneg : ldap_checked_oct_typed b s ≥ 128) :
    ldap_checked_read_uint31_typed b s n = -4 := by
  unfold ldap_checked_read_uint31_typed
  rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
  dsimp only
  rw [dite_eq_left hneg]

theorem int_nonminimal_zero_reject (b : List Int) (s n : Int)
    (hn2 : 2 ≤ n) (hn4 : n ≤ 4) (hs : 0 ≤ s) (hfit : n ≤ aU8VecLenTyped b - s)
    (hb0 : ldap_checked_oct_typed b s = 0) (hb1 : ldap_checked_oct_typed b (s + 1) < 128) :
    ldap_checked_read_uint31_typed b s n = -4 := by
  unfold ldap_checked_read_uint31_typed
  rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
  dsimp only
  rw [dite_eq_right (by omega)]
  rw [dite_eq_right (by omega)]
  rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨hb0, hb1⟩)]

theorem int_wire_boundaries :
    ldap_checked_ldap_read_int_typed [2, 1, 0] 0 3 2 true = 0 ∧
    ldap_checked_ldap_read_int_typed [2, 1, 127] 0 3 2 true = 127 ∧
    ldap_checked_ldap_read_int_typed [2, 2, 0, 128] 0 4 2 true = 128 ∧
    ldap_checked_ldap_read_int_typed [2, 2, 127, 255] 0 4 2 true = 32767 ∧
    ldap_checked_ldap_read_int_typed [2, 3, 0, 128, 0] 0 5 2 true = 32768 ∧
    ldap_checked_ldap_read_int_typed [2, 3, 127, 255, 255] 0 5 2 true = 8388607 ∧
    ldap_checked_ldap_read_int_typed [2, 4, 0, 128, 0, 0] 0 6 2 true = 8388608 ∧
    ldap_checked_ldap_read_int_typed [2, 4, 127, 255, 255, 255] 0 6 2 true = 2147483647 ∧
    ldap_checked_ldap_read_int_typed [2, 0] 0 2 2 true = -4 ∧
    ldap_checked_ldap_read_int_typed [2, 0, 66, 0] 0 2 2 true = -4 ∧
    ldap_checked_ldap_read_int_typed [2, 1, 255] 0 3 2 true = -4 ∧
    ldap_checked_ldap_read_int_typed [2, 2, 0, 127] 0 4 2 true = -4 ∧
    ldap_checked_ldap_read_int_typed [2, 5, 0, 128, 0, 0, 0] 0 7 2 true = -4 ∧
    ldap_checked_ldap_read_int_typed [4, 1, 1] 0 3 2 true = -4 := by decide +kernel

-- ==========================================================================
-- 3. RFC 4511 Result Codes, OIDs, DN NUL & Canonical BOOLEAN
-- ==========================================================================

theorem result_code_table (r : Int) :
    ldap_checked_ldap_result_code_valid_p_typed r = true ↔
      (0 ≤ r ∧ r ≤ 8) ∨ (10 ≤ r ∧ r ≤ 14) ∨ (16 ≤ r ∧ r ≤ 21) ∨ (32 ≤ r ∧ r ≤ 34) ∨
      r = 36 ∨ (48 ≤ r ∧ r ≤ 54) ∨ (64 ≤ r ∧ r ≤ 69) ∨ r = 71 ∨ r = 80 := by
  simp only [ldap_checked_ldap_result_code_valid_p_typed, Bool.or_eq_true, Bool.and_eq_true,
    decide_eq_true_eq, ge_iff_le, or_assoc]

theorem oid_rules :
    ldap_checked_ldap_oid_valid_p_typed [49, 46, 50] 0 3 = true ∧
    ldap_checked_ldap_oid_valid_p_typed [48, 46, 48] 0 3 = true ∧
    ldap_checked_ldap_oid_valid_p_typed [] 0 0 = false ∧
    ldap_checked_ldap_oid_valid_p_typed [49] 0 1 = false ∧
    ldap_checked_ldap_oid_valid_p_typed [46, 49, 46, 50] 0 4 = false ∧
    ldap_checked_ldap_oid_valid_p_typed [49, 46, 50, 46] 0 4 = false ∧
    ldap_checked_ldap_oid_valid_p_typed [49, 46, 46, 50] 0 4 = false ∧
    ldap_checked_ldap_oid_valid_p_typed [48, 49, 46, 50] 0 4 = false ∧
    ldap_checked_ldap_oid_valid_p_typed [49, 46, 48, 50] 0 4 = false ∧
    ldap_checked_ldap_oid_valid_p_typed [49, 46, 97] 0 3 = false ∧
    ldap_checked_ldap_oid_valid_p_typed [49, 46, 50] 0 4 = false := by decide +kernel

theorem dn_nul_policy :
    valMsg [48, 14, 2, 1, 1, 96, 9, 2, 1, 3, 4, 2, 97, 0, 128, 0] 1 = 0 ∧
    valMsg [48, 14, 2, 1, 1, 96, 9, 2, 1, 3, 4, 2, 97, 0, 128, 0] 4 = -9 ∧
    valMsg [48, 14, 2, 1, 1, 97, 9, 10, 1, 0, 4, 2, 97, 0, 4, 0] 4 = -9 ∧
    valMsg [48, 7, 2, 1, 4, 74, 2, 97, 0] 1 = 0 ∧
    valMsg [48, 7, 2, 1, 4, 74, 2, 97, 0] 4 = -9 := by decide +kernel

theorem bool_canonical :
    ldap_checked_scan_bool_typed [1, 1, 0] 0 3 1 true false (-4) = 3 ∧
    ldap_checked_scan_bool_typed [1, 1, 255] 0 3 1 true true (-4) = 3 ∧
    ldap_checked_scan_bool_typed [1, 1, 0] 0 3 1 true true (-4) = -9 ∧
    ldap_checked_scan_bool_typed [1, 1, 1] 0 3 1 true false (-4) = -4 ∧
    ldap_checked_scan_bool_typed [1, 0] 0 2 1 true false (-4) = -4 ∧
    ldap_checked_scan_bool_typed [1, 2, 0, 0] 0 4 1 true false (-4) = -4 := by decide +kernel

-- ==========================================================================
-- 4. Core RFC 4511 Operations, Filters, Depth Bound & Controls
-- ==========================================================================

theorem bind_request_rules :
    valMsg [48, 18, 2, 1, 1, 96, 13, 2, 1, 3, 4, 4, 99, 110, 61, 97, 128, 2, 112, 119] 31 = 0 ∧
    valMsg [48, 12, 2, 1, 1, 96, 7, 2, 1, 3, 4, 0, 128, 0] 31 = 0 ∧
    valMsg [48, 13, 2, 1, 1, 96, 8, 2, 1, 3, 4, 1, 97, 128, 0] 7 = 0 ∧
    valMsg [48, 13, 2, 1, 1, 96, 8, 2, 1, 3, 4, 1, 97, 128, 0] 8 = -9 ∧
    valMsg [48, 12, 2, 1, 1, 96, 7, 2, 1, 2, 4, 0, 128, 0] 1 = 0 ∧
    valMsg [48, 12, 2, 1, 1, 96, 7, 2, 1, 2, 4, 0, 128, 0] 2 = -9 ∧
    valMsg [48, 12, 2, 1, 1, 96, 7, 2, 1, 1, 4, 0, 128, 0] 0 = -6 ∧
    valMsg [48, 12, 2, 1, 1, 96, 7, 2, 1, 4, 4, 0, 128, 0] 0 = -6 ∧
    valMsg [48, 22, 2, 1, 2, 96, 17, 2, 1, 3, 4, 0, 163, 10, 4, 5, 80, 76, 65, 73, 78, 4, 1, 120] 31 = 0 ∧
    valMsg [48, 19, 2, 1, 2, 96, 14, 2, 1, 3, 4, 0, 163, 7, 4, 5, 80, 76, 65, 73, 78] 31 = 0 ∧
    valMsg [48, 14, 2, 1, 2, 96, 9, 2, 1, 3, 4, 0, 163, 2, 4, 0] 1 = -6 ∧
    valMsg [48, 12, 2, 1, 1, 96, 7, 2, 1, 3, 4, 0, 129, 0] 1 = -6 ∧
    valMsg [48, 14, 2, 1, 1, 96, 9, 2, 1, 3, 4, 0, 128, 0, 4, 0] 1 = -6 ∧
    valMsg [48, 10, 2, 1, 1, 96, 5, 2, 1, 3, 4, 0] 1 = -6 := by decide +kernel

theorem bind_response_and_result :
    valMsg [48, 12, 2, 1, 1, 97, 7, 10, 1, 0, 4, 0, 4, 0] 31 = 0 ∧
    valMsg [48, 28, 2, 1, 1, 97, 23, 10, 1, 10, 4, 0, 4, 0, 163, 10, 4, 8, 108, 100, 97, 112, 58, 47, 47, 97, 135, 2, 111, 107] 31 = 0 ∧
    valMsg [48, 14, 2, 1, 1, 97, 9, 10, 1, 0, 4, 0, 4, 0, 163, 0] 1 = -5 ∧
    valMsg [48, 16, 2, 1, 1, 97, 11, 10, 1, 0, 4, 0, 4, 0, 163, 2, 4, 0] 1 = -5 ∧
    valMsg [48, 12, 2, 1, 1, 97, 7, 10, 1, 9, 4, 0, 4, 0] 1 = -4 ∧
    valMsg [48, 15, 2, 1, 1, 97, 10, 10, 1, 0, 4, 0, 4, 0, 136, 1, 0] 1 = -5 ∧
    valMsg [48, 12, 2, 1, 3, 101, 7, 10, 1, 0, 4, 0, 4, 0] 31 = 0 ∧
    valMsg [48, 14, 2, 1, 3, 101, 9, 10, 1, 0, 4, 0, 4, 0, 4, 0] 1 = -5 ∧
    valMsg [48, 20, 2, 1, 6, 120, 15, 10, 1, 0, 4, 0, 4, 0, 138, 3, 49, 46, 50, 139, 1, 118] 31 = 0 ∧
    valMsg [48, 19, 2, 1, 6, 120, 14, 10, 1, 0, 4, 0, 4, 0, 138, 2, 48, 49, 139, 1, 118] 1 = -8 := by decide +kernel

theorem unbind_delete_abandon_ext :
    valMsg [48, 5, 2, 1, 1, 66, 0] 31 = 0 ∧
    valMsg [48, 6, 2, 1, 1, 66, 1, 0] 1 = -5 ∧
    valMsg [48, 8, 2, 1, 4, 74, 3, 111, 61, 120] 31 = 0 ∧
    valMsg [48, 6, 2, 1, 5, 80, 1, 3] 31 = 0 ∧
    valMsg [48, 6, 2, 1, 5, 80, 1, 255] 1 = -4 ∧
    valMsg [48, 10, 2, 1, 6, 119, 5, 128, 3, 49, 46, 50] 31 = 0 ∧
    valMsg [48, 13, 2, 1, 6, 119, 8, 128, 3, 49, 46, 50, 129, 1, 118] 31 = 0 ∧
    valMsg [48, 9, 2, 1, 6, 119, 4, 128, 2, 48, 49] 1 = -8 ∧
    valMsg [48, 5, 2, 1, 1, 67, 0] 1 = -5 := by decide +kernel

theorem search_request_fields :
    valMsg [48, 31, 2, 1, 3, 99, 26, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 0, 135, 2, 99, 110, 48, 0] 31 = 0 ∧
    valMsg [48, 31, 2, 1, 3, 99, 26, 4, 3, 111, 61, 120, 10, 1, 3, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 0, 135, 2, 99, 110, 48, 0] 1 = -4 ∧
    valMsg [48, 31, 2, 1, 3, 99, 26, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 4, 2, 1, 10, 2, 1, 5, 1, 1, 0, 135, 2, 99, 110, 48, 0] 1 = -4 ∧
    valMsg [48, 31, 2, 1, 3, 99, 26, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 1, 135, 2, 99, 110, 48, 0] 1 = -4 ∧
    valMsg [48, 33, 2, 1, 3, 99, 28, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 0, 135, 2, 99, 110, 48, 2, 4, 0] 1 = -7 := by decide +kernel

theorem filter_choice_variants :
    ldap_checked_filter_seq_typed [163, 7, 4, 2, 99, 110, 4, 1, 97] 0 9 1 8 true 31 true 0 9 = 1 ∧
    ldap_checked_filter_seq_typed [165, 7, 4, 2, 99, 110, 4, 1, 97] 0 9 1 8 true 31 true 0 9 = 1 ∧
    ldap_checked_filter_seq_typed [166, 7, 4, 2, 99, 110, 4, 1, 97] 0 9 1 8 true 31 true 0 9 = 1 ∧
    ldap_checked_filter_seq_typed [168, 7, 4, 2, 99, 110, 4, 1, 97] 0 9 1 8 true 31 true 0 9 = 1 ∧
    ldap_checked_filter_seq_typed [135, 2, 99, 110] 0 4 1 8 true 31 true 0 4 = 1 ∧
    ldap_checked_filter_seq_typed [135, 0] 0 2 1 8 true 31 true 0 2 = -7 ∧
    ldap_checked_filter_seq_typed [164, 15, 4, 2, 99, 110, 48, 9, 128, 1, 97, 129, 1, 98, 130, 1, 99] 0 17 1 8 true 31 true 0 17 = 1 ∧
    ldap_checked_filter_seq_typed [164, 6, 4, 2, 99, 110, 48, 0] 0 8 1 8 true 31 true 0 8 = -7 ∧
    ldap_checked_filter_seq_typed [164, 12, 4, 2, 99, 110, 48, 6, 130, 1, 99, 128, 1, 97] 0 14 1 8 true 31 true 0 14 = -7 ∧
    ldap_checked_filter_seq_typed [169, 13, 129, 2, 109, 114, 130, 1, 97, 131, 1, 118, 132, 1, 255] 0 15 1 8 true 31 true 0 15 = 1 ∧
    ldap_checked_filter_seq_typed [169, 3, 131, 1, 118] 0 5 1 8 true 31 true 0 5 = -7 ∧
    ldap_checked_filter_seq_typed [169, 9, 130, 1, 97, 131, 1, 118, 132, 1, 0] 0 11 1 8 true 16 true 0 11 = -9 ∧
    ldap_checked_filter_seq_typed [160, 8, 135, 2, 99, 110, 135, 2, 115, 110] 0 10 1 8 true 31 true 0 10 = 3 ∧
    ldap_checked_filter_seq_typed [161, 8, 135, 2, 99, 110, 135, 2, 115, 110] 0 10 1 8 true 31 true 0 10 = 3 ∧
    ldap_checked_filter_seq_typed [162, 4, 135, 2, 99, 110] 0 6 1 8 true 31 true 0 6 = 2 ∧
    ldap_checked_filter_seq_typed [160, 0] 0 2 1 8 true 31 true 0 2 = -7 ∧
    ldap_checked_filter_seq_typed [162, 8, 135, 2, 99, 110, 135, 2, 115, 110] 0 10 1 8 true 31 true 0 10 = -7 := by decide +kernel

theorem filter_depth_bound (b : List Int) (p e depth max_depth f count fuel : Int)
    (strict exact_one : Bool) (hc : 0 ≤ count) (hne : p ≠ e) (hf : 0 < fuel) (hd : depth > max_depth) :
    ldap_checked_filter_seq_typed b p e depth max_depth strict f exact_one count fuel (by omega) = -10 := by
  rw [ldap_checked_filter_seq_typed]
  simp only [show ¬count < 0 by omega, show ¬p = e by omega, show ¬fuel ≤ 0 by omega, hd, ↓reduceDIte]

theorem filter_depth_concrete :
    ldap_checked_filter_seq_typed [162, 6, 162, 4, 135, 2, 99, 110] 0 8 1 3 true 31 true 0 8 = 3 ∧
    ldap_checked_filter_seq_typed [162, 6, 162, 4, 135, 2, 99, 110] 0 8 1 2 true 31 true 0 8 = -10 ∧
    ldap_checked_filter_seq_typed [162, 6, 162, 4, 135, 2, 99, 110] 0 8 1 0 true 31 true 0 8 = -10 := by decide +kernel

theorem controls_rules :
    valMsg [48, 20, 2, 1, 1, 66, 0, 160, 13, 48, 11, 4, 3, 49, 46, 50, 1, 1, 255, 4, 1, 118] 31 = 0 ∧
    valMsg [48, 20, 2, 1, 1, 66, 0, 160, 13, 48, 11, 4, 3, 49, 46, 50, 1, 1, 0, 4, 1, 118] 1 = 0 ∧
    valMsg [48, 20, 2, 1, 1, 66, 0, 160, 13, 48, 11, 4, 3, 49, 46, 50, 1, 1, 0, 4, 1, 118] 16 = -9 ∧
    valMsg [48, 7, 2, 1, 1, 66, 0, 160, 0] 31 = 0 ∧
    valMsg [48, 14, 2, 1, 1, 66, 0, 160, 7, 48, 5, 4, 3, 49, 46, 50] 31 = 0 ∧
    valMsg [48, 9, 2, 1, 1, 66, 0, 160, 0, 160, 0] 1 = -8 ∧
    valMsg [48, 7, 2, 1, 1, 66, 0, 161, 0] 1 = -8 ∧
    valMsg [48, 22, 2, 1, 1, 66, 0, 160, 15, 48, 13, 4, 3, 49, 46, 50, 1, 1, 255, 4, 1, 118, 4, 0] 1 = -8 ∧
    valMsg [48, 13, 2, 1, 1, 66, 0, 160, 6, 48, 4, 4, 2, 49, 97] 1 = -8 := by decide +kernel

theorem pipeline_atomic_rollback :
    let okPipe := [48, 5, 2, 1, 1, 66, 0, 48, 12, 2, 1, 2, 97, 7, 10, 1, 0, 4, 0, 4, 0]
    let badPipe := [48, 12, 2, 1, 7, 97, 7, 10, 1, 49, 4, 0, 4, 0, 48, 13, 2, 1, 8, 66, 0, 160, 6, 48, 4, 4, 2, 49, 97]
    ldap_checked_ldap_validate_into_typed okPipe 0 21 31 64 2 8 [9, 9, 9, 9, 9, 9, 9, 9, 77] = [0, 2, 21, 97, 2, 0, 0, 0, 77] ∧
    ldap_checked_ldap_validate_into_typed badPipe 0 29 31 64 4 8 [5, 5, 5, 5, 5, 5, 5, 5, 88] = [-8, 1, 14, 97, 7, 49, 0, 0, 88] ∧
    valPipe (okPipe ++ [255]) 31 64 4 8 = -2 ∧
    valPipe okPipe 31 10 2 8 = -2 ∧
    valPipe okPipe 31 64 1 8 = -10 := by decide +kernel

-- ==========================================================================
-- 5. Universal Fail-Closed Encoder Soundness & Exact Wire Roundtrips
-- ==========================================================================

private theorem ite_empty_sound {P : Prop} [Decidable P] (t : List Int)
    (ht : t ≠ [] → valMsg t 1 = 0) :
    (if _h : P then aU8VecMakeTyped 0 0 else t) ≠ [] →
    valMsg (if _h : P then aU8VecMakeTyped 0 0 else t) 1 = 0 := by
  split
  · intro h; exact absurd rfl h
  · exact ht

private theorem guard_val_sound (d : List Int) :
    (if _h : valMsg d 1 = 0 then d else aU8VecMakeTyped 0 0) ≠ [] →
    valMsg (if _h : valMsg d 1 = 0 then d else aU8VecMakeTyped 0 0) 1 = 0 := by
  split
  · intro _; assumption
  · intro h; exact absurd rfl h

theorem wrap_msg_sound (msg_id : Int) (op_tlv : List Int) :
    let out := ldap_checked_wrap_msg_typed msg_id op_tlv
    out ≠ [] → valMsg out 1 = 0 := by
  unfold ldap_checked_wrap_msg_typed
  exact ite_empty_sound _ (guard_val_sound _)

theorem wrap_controls_sound (msg ctrls : List Int) :
    let out := ldap_checked_ldap_wrap_controls_typed msg ctrls
    out ≠ [] → valMsg out 1 = 0 := by
  unfold ldap_checked_ldap_wrap_controls_typed
  exact ite_empty_sound _ (ite_empty_sound _ (guard_val_sound _))

theorem encoders_sound (msg_id version scope deref slim tlim target_id : Int)
    (types_only has_creds has_val : Bool)
    (dn pw mech creds base flt attrs oid val : List Int) :
    (let out := ldap_checked_ldap_encode_bind_simple_typed msg_id version dn pw; out ≠ [] → valMsg out 1 = 0) ∧
    (let out := ldap_checked_ldap_encode_bind_sasl_typed msg_id version dn mech creds has_creds; out ≠ [] → valMsg out 1 = 0) ∧
    (let out := ldap_checked_ldap_encode_unbind_typed msg_id; out ≠ [] → valMsg out 1 = 0) ∧
    (let out := ldap_checked_ldap_encode_search_typed msg_id base scope deref slim tlim types_only flt attrs; out ≠ [] → valMsg out 1 = 0) ∧
    (let out := ldap_checked_ldap_encode_delete_typed msg_id dn; out ≠ [] → valMsg out 1 = 0) ∧
    (let out := ldap_checked_ldap_encode_abandon_typed msg_id target_id; out ≠ [] → valMsg out 1 = 0) ∧
    (let out := ldap_checked_ldap_encode_extended_typed msg_id oid val has_val; out ≠ [] → valMsg out 1 = 0) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold ldap_checked_ldap_encode_bind_simple_typed
    exact ite_empty_sound _ (ite_empty_sound _ (wrap_msg_sound _ _))
  · unfold ldap_checked_ldap_encode_bind_sasl_typed
    exact ite_empty_sound _ (ite_empty_sound _ (wrap_msg_sound _ _))
  · exact wrap_msg_sound _ _
  · unfold ldap_checked_ldap_encode_search_typed
    exact ite_empty_sound _ (wrap_msg_sound _ _)
  · exact wrap_msg_sound _ _
  · unfold ldap_checked_ldap_encode_abandon_typed
    exact ite_empty_sound _ (wrap_msg_sound _ _)
  · unfold ldap_checked_ldap_encode_extended_typed
    exact ite_empty_sound _ (ite_empty_sound _ (wrap_msg_sound _ _))

theorem encoder_reject_ranges (msg_id version tag scope deref slim tlim target_id : Int)
    (types_only has_creds : Bool) (dn pw creds base flt attrs val : List Int) :
    ((version < 2 ∨ version > 3) → ldap_checked_ldap_encode_bind_simple_typed msg_id version dn pw = []) ∧
    (ldap_checked_ldap_encode_bind_sasl_typed msg_id version dn [] creds has_creds = []) ∧
    ((tag < 0 ∨ tag > 255) → ldap_checked_ldap_encode_tlv_typed tag val = []) ∧
    (ldap_checked_ldap_encode_filter_present_typed [] = []) ∧
    (ldap_checked_ldap_encode_filter_eq_typed [] val = []) ∧
    ((scope < 0 ∨ scope > 2 ∨ deref < 0 ∨ deref > 3 ∨ slim < 0 ∨ tlim < 0) →
      ldap_checked_ldap_encode_search_typed msg_id base scope deref slim tlim types_only flt attrs = []) ∧
    ((target_id < 0 ∨ target_id > 2147483647) → ldap_checked_ldap_encode_abandon_typed msg_id target_id = []) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro h; unfold ldap_checked_ldap_encode_bind_simple_typed
    rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h)]; rfl
  · unfold ldap_checked_ldap_encode_bind_sasl_typed
    rw [dite_eq_left (by simp [aU8VecLenTyped])]; rfl
  · intro h; unfold ldap_checked_ldap_encode_tlv_typed; dsimp only
    rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]; rfl
  · rfl
  · rfl
  · intro h; unfold ldap_checked_ldap_encode_search_typed; dsimp only
    have hsw : slim < 0 → ldap_checked_ldap_int_size_typed slim < 0 := by
      intro hs; unfold ldap_checked_ldap_int_size_typed
      rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]; decide
    have htw : tlim < 0 → ldap_checked_ldap_int_size_typed tlim < 0 := by
      intro ht; unfold ldap_checked_ldap_int_size_typed
      rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]; decide
    rw [dite_eq_left]
    · rfl
    · simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases h with h | h | h | h | h | h <;> first | omega | (have := hsw h; omega) | (have := htw h; omega)
  · intro h; unfold ldap_checked_ldap_encode_abandon_typed; dsimp only
    have hw : ldap_checked_ldap_int_size_typed target_id = -4 := by
      unfold ldap_checked_ldap_int_size_typed
      rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h)]
    rw [hw]; rfl

theorem encode_len_int_roundtrip :
    ldap_checked_ldap_encode_len_typed 0 = [0] ∧
    ldap_checked_ldap_encode_len_typed 127 = [127] ∧
    ldap_checked_ldap_encode_len_typed 128 = [129, 128] ∧
    ldap_checked_ldap_encode_len_typed 256 = [130, 1, 0] ∧
    ldap_checked_ldap_encode_len_typed 65536 = [131, 1, 0, 0] ∧
    ldap_checked_ldap_encode_len_typed 2147483647 = [132, 127, 255, 255, 255] ∧
    ldap_checked_ldap_encode_len_typed (-1) = [] ∧
    ldap_checked_ldap_encode_len_typed 2147483648 = [] ∧
    ldap_checked_ldap_read_int_typed (ldap_checked_ldap_encode_int_typed 0) 0 3 2 true = 0 ∧
    ldap_checked_ldap_read_int_typed (ldap_checked_ldap_encode_int_typed 128) 0 4 2 true = 128 ∧
    ldap_checked_ldap_read_int_typed (ldap_checked_ldap_encode_int_typed 32768) 0 5 2 true = 32768 ∧
    ldap_checked_ldap_read_int_typed (ldap_checked_ldap_encode_int_typed 2147483647) 0 6 2 true = 2147483647 ∧
    ldap_checked_ldap_encode_int_typed (-1) = [] ∧
    ldap_checked_ldap_encode_int_typed 2147483648 = [] ∧
    ldap_checked_ldap_encode_tlv_typed 4 [118] = [4, 1, 118] := by decide +kernel

theorem encoder_wire_images :
    let oid := [49, 46, 50]
    let ctrl := ldap_checked_ldap_encode_control_typed oid true true true [118]
    let unb := ldap_checked_ldap_encode_unbind_typed 1
    let wrap := ldap_checked_ldap_wrap_controls_typed unb ctrl
    ldap_checked_ldap_encode_bind_simple_typed 1 3 [99, 110, 61, 97] [112, 119] =
      [48, 18, 2, 1, 1, 96, 13, 2, 1, 3, 4, 4, 99, 110, 61, 97, 128, 2, 112, 119] ∧
    ldap_checked_ldap_encode_bind_sasl_typed 2 3 [] [80, 76, 65, 73, 78] [120] true =
      [48, 22, 2, 1, 2, 96, 17, 2, 1, 3, 4, 0, 163, 10, 4, 5, 80, 76, 65, 73, 78, 4, 1, 120] ∧
    unb = [48, 5, 2, 1, 1, 66, 0] ∧
    ldap_checked_ldap_encode_filter_present_typed [99, 110] = [135, 2, 99, 110] ∧
    ldap_checked_ldap_encode_filter_eq_typed [99, 110] [118] = [163, 7, 4, 2, 99, 110, 4, 1, 118] ∧
    ldap_checked_ldap_encode_search_typed 3 [111, 61, 120] 2 0 10 5 false [135, 2, 99, 110] [] =
      [48, 31, 2, 1, 3, 99, 26, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 0, 135, 2, 99, 110, 48, 0] ∧
    ldap_checked_ldap_encode_delete_typed 4 [111, 61, 120] = [48, 8, 2, 1, 4, 74, 3, 111, 61, 120] ∧
    ldap_checked_ldap_encode_abandon_typed 5 3 = [48, 6, 2, 1, 5, 80, 1, 3] ∧
    ldap_checked_ldap_encode_extended_typed 6 oid [118] true =
      [48, 13, 2, 1, 6, 119, 8, 128, 3, 49, 46, 50, 129, 1, 118] ∧
    ctrl = [48, 11, 4, 3, 49, 46, 50, 1, 1, 255, 4, 1, 118] ∧
    wrap = [48, 20, 2, 1, 1, 66, 0, 160, 13, 48, 11, 4, 3, 49, 46, 50, 1, 1, 255, 4, 1, 118] ∧
    ldap_checked_ldap_wrap_controls_typed wrap ctrl = [] ∧
    valMsg wrap 31 = 0 := by decide +kernel

end LdapCheckedProof

#print axioms LdapCheckedProof.preflight_exact
#print axioms LdapCheckedProof.invalid_policy_rejects
#print axioms LdapCheckedProof.undersized_meta_rejects
#print axioms LdapCheckedProof.len_size_exact
#print axioms LdapCheckedProof.len_indefinite_reserved_reject
#print axioms LdapCheckedProof.len_short_exact
#print axioms LdapCheckedProof.len_wire_and_strict
#print axioms LdapCheckedProof.int_size_exact
#print axioms LdapCheckedProof.int_negative_reject
#print axioms LdapCheckedProof.int_nonminimal_zero_reject
#print axioms LdapCheckedProof.int_wire_boundaries
#print axioms LdapCheckedProof.result_code_table
#print axioms LdapCheckedProof.oid_rules
#print axioms LdapCheckedProof.dn_nul_policy
#print axioms LdapCheckedProof.bool_canonical
#print axioms LdapCheckedProof.bind_request_rules
#print axioms LdapCheckedProof.bind_response_and_result
#print axioms LdapCheckedProof.unbind_delete_abandon_ext
#print axioms LdapCheckedProof.search_request_fields
#print axioms LdapCheckedProof.filter_choice_variants
#print axioms LdapCheckedProof.filter_depth_bound
#print axioms LdapCheckedProof.filter_depth_concrete
#print axioms LdapCheckedProof.controls_rules
#print axioms LdapCheckedProof.pipeline_atomic_rollback
#print axioms LdapCheckedProof.wrap_msg_sound
#print axioms LdapCheckedProof.wrap_controls_sound
#print axioms LdapCheckedProof.encoders_sound
#print axioms LdapCheckedProof.encoder_reject_ranges
#print axioms LdapCheckedProof.encode_len_int_roundtrip
#print axioms LdapCheckedProof.encoder_wire_images
