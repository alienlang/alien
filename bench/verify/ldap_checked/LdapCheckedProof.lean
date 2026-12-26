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

theorem len_val_exact (b : List Int) (p : Int) :
    (ldap_checked_oct_typed b p < 128 →
      ldap_checked_len_val_typed b p = ldap_checked_oct_typed b p) ∧
    (ldap_checked_oct_typed b p = 129 →
      ldap_checked_len_val_typed b p = ldap_checked_oct_typed b (p + 1)) ∧
    (ldap_checked_oct_typed b p = 130 →
      ldap_checked_len_val_typed b p =
        ldap_checked_oct_typed b (p + 1) * 256 + ldap_checked_oct_typed b (p + 2)) ∧
    (ldap_checked_oct_typed b p = 131 →
      ldap_checked_len_val_typed b p =
        ldap_checked_oct_typed b (p + 1) * 65536 + ldap_checked_oct_typed b (p + 2) * 256 +
        ldap_checked_oct_typed b (p + 3)) ∧
    (ldap_checked_oct_typed b p = 132 →
      ldap_checked_len_val_typed b p =
        ldap_checked_oct_typed b (p + 1) * 16777216 + ldap_checked_oct_typed b (p + 2) * 65536 +
        ldap_checked_oct_typed b (p + 3) * 256 + ldap_checked_oct_typed b (p + 4)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro h; unfold ldap_checked_len_val_typed; dsimp only; rw [dite_eq_left h]
  · intro h; unfold ldap_checked_len_val_typed; dsimp only; rw [h]; rfl
  · intro h; unfold ldap_checked_len_val_typed; dsimp only; rw [h]; rfl
  · intro h; unfold ldap_checked_len_val_typed; dsimp only; rw [h]; rfl
  · intro h; unfold ldap_checked_len_val_typed; dsimp only; rw [h]; rfl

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

theorem len_4b_msb_reject (b : List Int) (p e : Int) (strict : Bool)
    (hp0 : 0 ≤ p) (hpe : p + 5 ≤ e) (heb : e ≤ aU8VecLenTyped b)
    (hb0 : ldap_checked_oct_typed b p = 132)
    (hf0 : ldap_checked_oct_typed b (p + 1) ≥ 128) :
    ldap_checked_ldap_len_hdr_size_typed b p e strict = -3 ∧
    ldap_checked_ldap_read_len_typed b p e strict = -3 := by
  have h1 : ldap_checked_ldap_len_hdr_size_typed b p e strict = -3 := by
    unfold ldap_checked_ldap_len_hdr_size_typed
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
    dsimp only
    rw [hb0]
    rw [dite_eq_right (by decide)]
    rw [dite_eq_right (by decide)]
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
    rw [dite_eq_left (by simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]; left; omega)]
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
    ldap_checked_ldap_read_len_typed [5] 0 6 true = -3 ∧
    ldap_checked_ldap_len_hdr_size_typed [5] 0 6 true = -3 ∧
    ldap_checked_ldap_read_len_typed [127] 0 1 true = -3 ∧
    ldap_checked_ldap_read_len_typed [128] 0 1 false = -3 ∧
    ldap_checked_ldap_read_len_typed [255] 0 1 false = -3 ∧
    ldap_checked_ldap_read_len_typed [133, 1, 0, 0, 0, 0] 0 6 false = -3 ∧
    ldap_checked_ldap_read_len_typed [133, 0, 0, 0, 0, 0] 0 6 false = -3 ∧
    ldap_checked_ldap_read_len_typed [129, 2, 0] 0 3 false = -3 ∧
    ldap_checked_ldap_read_len_typed [132, 128, 0, 0, 0] 0 5 false = -3 ∧
    ldap_checked_ldap_read_len_typed [132, 1, 0, 0, 0] 0 5 false = -3 ∧
    ldap_checked_ldap_read_len_typed [129, 5, 0, 0, 0, 0, 0] 0 7 true = -3 ∧
    ldap_checked_ldap_read_len_typed [129, 5, 0, 0, 0, 0, 0] 0 7 false = 5 ∧
    ldap_checked_ldap_read_len_typed [130, 0, 1, 0] 0 4 true = -3 ∧
    ldap_checked_ldap_read_len_typed [130, 0, 1, 0] 0 4 false = 1 ∧
    ldap_checked_ldap_len_hdr_size_typed [131, 0, 0, 0] 0 4 false = 4 ∧
    ldap_checked_ldap_len_hdr_size_typed [132, 0, 0, 0, 0] 0 5 false = 5 ∧
    ldap_checked_ldap_read_len_typed [130, 0] 0 2 false = -3 ∧
    valMsg [48, 129, 5, 2, 1, 1, 66, 0] 0 = 0 ∧
    valMsg [48, 129, 5, 2, 1, 1, 66, 0] 1 = -3 ∧
    valMsg [48, 132, 0, 0, 0, 10, 2, 129, 1, 1, 66, 132, 0, 0, 0, 0] 0 = 0 ∧
    valMsg [48, 132, 0, 0, 0, 10, 2, 129, 1, 1, 66, 132, 0, 0, 0, 0] 1 = -3 ∧
    valMsg [48, 130, 0, 13, 2, 130, 0, 1, 1, 74, 131, 0, 0, 3, 111, 61, 120] 0 = 0 ∧
    valMsg [48, 130, 0, 13, 2, 130, 0, 1, 1, 74, 131, 0, 0, 3, 111, 61, 120] 1 = -3 ∧
    valMsg [48, 11, 2, 1, 1, 74, 132, 0, 0, 0, 2, 97, 0] 0 = 0 ∧
    valMsg [48, 11, 2, 1, 1, 74, 132, 0, 0, 0, 2, 97, 0] 4 = -9 ∧
    valMsg [48, 11, 2, 1, 1, 74, 132, 0, 0, 0, 2, 97, 0] 1 = -3 ∧
    valMsg [48, 14, 2, 1, 6, 119, 9, 128, 132, 0, 0, 0, 3, 49, 46, 50] 0 = 0 ∧
    valMsg [48, 14, 2, 1, 6, 119, 9, 128, 132, 0, 0, 0, 3, 49, 46, 50] 1 = -3 := by decide +kernel

theorem inner_strict_len_propagation :
    valMsg [48, 14, 2, 1, 1, 96, 9, 2, 1, 3, 4, 129, 1, 97, 128, 0] 0 = 0 ∧
    valMsg [48, 14, 2, 1, 1, 96, 9, 2, 1, 3, 4, 129, 1, 97, 128, 0] 1 = -3 ∧
    valMsg [48, 17, 2, 1, 2, 96, 12, 2, 1, 3, 4, 0, 163, 5, 4, 129, 2, 97, 98] 0 = 0 ∧
    valMsg [48, 17, 2, 1, 2, 96, 12, 2, 1, 3, 4, 0, 163, 5, 4, 129, 2, 97, 98] 1 = -3 ∧
    valMsg [48, 13, 2, 1, 1, 97, 8, 10, 1, 0, 4, 0, 4, 129, 0] 0 = 0 ∧
    valMsg [48, 13, 2, 1, 1, 97, 8, 10, 1, 0, 4, 0, 4, 129, 0] 1 = -3 ∧
    valMsg [48, 32, 2, 1, 3, 99, 27, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 0, 135, 2, 99, 110, 48, 129, 0] 0 = 0 ∧
    valMsg [48, 32, 2, 1, 3, 99, 27, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 0, 135, 2, 99, 110, 48, 129, 0] 1 = -3 ∧
    valMsg [48, 37, 2, 1, 3, 99, 32, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 0, 163, 8, 4, 129, 2, 99, 110, 4, 1, 97, 48, 0] 0 = 0 ∧
    valMsg [48, 37, 2, 1, 3, 99, 32, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 0, 163, 8, 4, 129, 2, 99, 110, 4, 1, 97, 48, 0] 1 = -3 ∧
    valMsg [48, 21, 2, 1, 6, 120, 16, 10, 1, 0, 4, 0, 4, 0, 138, 132, 0, 0, 0, 3, 49, 46, 50] 0 = 0 ∧
    valMsg [48, 21, 2, 1, 6, 120, 16, 10, 1, 0, 4, 0, 4, 0, 138, 132, 0, 0, 0, 3, 49, 46, 50] 1 = -3 ∧
    valMsg [48, 15, 2, 1, 1, 66, 0, 160, 129, 7, 48, 5, 4, 3, 49, 46, 50] 0 = 0 ∧
    valMsg [48, 15, 2, 1, 1, 66, 0, 160, 129, 7, 48, 5, 4, 3, 49, 46, 50] 1 = -3 ∧
    valMsg [48, 15, 2, 1, 1, 66, 0, 160, 8, 48, 6, 4, 129, 3, 49, 46, 50] 0 = 0 ∧
    valMsg [48, 15, 2, 1, 1, 66, 0, 160, 8, 48, 6, 4, 129, 3, 49, 46, 50] 1 = -3 := by decide +kernel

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

theorem msgid_zero_rules :
    valMsg [48, 20, 2, 1, 0, 120, 15, 10, 1, 0, 4, 0, 4, 0, 138, 3, 49, 46, 50, 139, 1, 118] 31 = 0 ∧
    valMsg [48, 17, 2, 1, 0, 120, 12, 10, 1, 0, 4, 0, 4, 0, 138, 3, 49, 46, 50] 31 = 0 ∧
    valMsg [48, 12, 2, 1, 0, 120, 7, 10, 1, 0, 4, 0, 4, 0] 31 = -5 ∧
    valMsg [48, 15, 2, 1, 0, 120, 10, 10, 1, 0, 4, 0, 4, 0, 139, 1, 118] 31 = -5 ∧
    valMsg [48, 12, 2, 1, 6, 120, 7, 10, 1, 0, 4, 0, 4, 0] 31 = 0 ∧
    valMsg [48, 15, 2, 1, 6, 120, 10, 10, 1, 0, 4, 0, 4, 0, 139, 1, 118] 31 = 0 ∧
    valMsg [48, 5, 2, 1, 0, 66, 0] 1 = -4 ∧
    valMsg [48, 12, 2, 1, 0, 96, 7, 2, 1, 3, 4, 0, 128, 0] 1 = -4 ∧
    valMsg [48, 12, 2, 1, 0, 97, 7, 10, 1, 0, 4, 0, 4, 0] 1 = -4 ∧
    valMsg [48, 31, 2, 1, 0, 99, 26, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 0, 135, 2, 99, 110, 48, 0] 1 = -4 ∧
    valMsg [48, 12, 2, 1, 0, 101, 7, 10, 1, 0, 4, 0, 4, 0] 1 = -4 ∧
    valMsg [48, 8, 2, 1, 0, 74, 3, 111, 61, 120] 1 = -4 ∧
    valMsg [48, 6, 2, 1, 0, 80, 1, 3] 1 = -4 ∧
    valMsg [48, 10, 2, 1, 0, 119, 5, 128, 3, 49, 46, 50] 1 = -4 ∧
    ldap_checked_ldap_encode_bind_simple_typed 0 3 [] [] = [] ∧
    ldap_checked_ldap_encode_bind_sasl_typed 0 3 [] [] [] false = [] ∧
    ldap_checked_ldap_encode_unbind_typed 0 = [] ∧
    ldap_checked_ldap_encode_search_typed 0 [111, 61, 120] 2 0 10 5 false [135, 2, 99, 110] [] = [] ∧
    ldap_checked_ldap_encode_delete_typed 0 [111, 61, 120] = [] ∧
    ldap_checked_ldap_encode_abandon_typed 0 3 = [] ∧
    ldap_checked_ldap_encode_extended_typed 0 [49, 46, 50] [] false = [] := by decide +kernel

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
    valMsg [48, 14, 2, 1, 2, 96, 9, 2, 1, 3, 4, 0, 163, 2, 4, 0] 31 = 0 ∧
    valMsg [48, 16, 2, 1, 2, 96, 11, 2, 1, 3, 4, 0, 163, 4, 4, 0, 4, 0] 31 = 0 ∧
    valMsg [48, 12, 2, 1, 2, 96, 7, 2, 1, 3, 4, 0, 163, 0] 1 = -6 ∧
    valMsg [48, 24, 2, 1, 2, 96, 19, 2, 1, 3, 4, 0, 163, 12, 4, 5, 80, 76, 65, 73, 78, 4, 1, 120, 4, 0] 1 = -6 ∧
    valMsg [48, 16, 2, 1, 2, 96, 11, 2, 1, 3, 4, 0, 163, 2, 4, 0, 4, 0] 1 = -6 ∧
    valMsg [48, 12, 2, 1, 1, 96, 7, 2, 1, 3, 4, 0, 129, 0] 1 = -6 ∧
    valMsg [48, 14, 2, 1, 1, 96, 9, 2, 1, 3, 4, 0, 128, 0, 4, 0] 1 = -6 ∧
    valMsg [48, 10, 2, 1, 1, 96, 5, 2, 1, 3, 4, 0] 1 = -6 := by decide +kernel

theorem bind_response_and_result :
    valMsg [48, 12, 2, 1, 1, 97, 7, 10, 1, 0, 4, 0, 4, 0] 31 = 0 ∧
    valMsg [48, 28, 2, 1, 1, 97, 23, 10, 1, 10, 4, 0, 4, 0, 163, 10, 4, 8, 108, 100, 97, 112, 58, 47, 47, 97, 135, 2, 111, 107] 31 = 0 ∧
    valMsg [48, 17, 2, 1, 1, 97, 12, 10, 1, 0, 4, 0, 4, 0, 135, 1, 120, 4, 0] 1 = -5 ∧
    valMsg [48, 14, 2, 1, 1, 97, 9, 10, 1, 0, 4, 0, 4, 0, 163, 0] 1 = -5 ∧
    valMsg [48, 16, 2, 1, 1, 97, 11, 10, 1, 0, 4, 0, 4, 0, 163, 2, 4, 0] 1 = -5 ∧
    valMsg [48, 12, 2, 1, 1, 97, 7, 10, 1, 9, 4, 0, 4, 0] 1 = -4 ∧
    valMsg [48, 15, 2, 1, 1, 97, 10, 10, 1, 0, 4, 0, 4, 0, 136, 1, 0] 1 = -5 ∧
    valMsg [48, 12, 2, 1, 3, 101, 7, 10, 1, 0, 4, 0, 4, 0] 31 = 0 ∧
    valMsg [48, 14, 2, 1, 3, 101, 9, 10, 1, 0, 4, 0, 4, 0, 4, 0] 1 = -5 ∧
    valMsg [48, 20, 2, 1, 6, 120, 15, 10, 1, 0, 4, 0, 4, 0, 138, 3, 49, 46, 50, 139, 1, 118] 31 = 0 ∧
    valMsg [48, 22, 2, 1, 6, 120, 17, 10, 1, 0, 4, 0, 4, 0, 138, 3, 49, 46, 50, 139, 1, 118, 4, 0] 1 = -5 ∧
    valMsg [48, 14, 2, 1, 6, 120, 9, 10, 1, 0, 4, 0, 4, 0, 4, 0] 1 = -5 ∧
    valMsg [48, 19, 2, 1, 6, 120, 14, 10, 1, 0, 4, 0, 4, 0, 138, 2, 48, 49, 139, 1, 118] 1 = -8 := by decide +kernel

theorem unbind_delete_abandon_ext :
    valMsg [48, 5, 2, 1, 1, 66, 0] 31 = 0 ∧
    valMsg [48, 6, 2, 1, 1, 66, 1, 0] 1 = -5 ∧
    valMsg [48, 8, 2, 1, 4, 74, 3, 111, 61, 120] 31 = 0 ∧
    valMsg [48, 6, 2, 1, 5, 80, 1, 3] 31 = 0 ∧
    valMsg [48, 6, 2, 1, 5, 80, 1, 255] 1 = -4 ∧
    valMsg [48, 10, 2, 1, 6, 119, 5, 128, 3, 49, 46, 50] 31 = 0 ∧
    valMsg [48, 13, 2, 1, 6, 119, 8, 128, 3, 49, 46, 50, 129, 1, 118] 31 = 0 ∧
    valMsg [48, 15, 2, 1, 6, 119, 10, 128, 3, 49, 46, 50, 129, 1, 118, 4, 0] 1 = -5 ∧
    valMsg [48, 9, 2, 1, 6, 119, 4, 128, 2, 48, 49] 1 = -8 ∧
    valMsg [48, 5, 2, 1, 1, 67, 0] 1 = -5 := by decide +kernel

theorem search_request_fields :
    valMsg [48, 31, 2, 1, 3, 99, 26, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 0, 135, 2, 99, 110, 48, 0] 31 = 0 ∧
    valMsg [48, 31, 2, 1, 3, 99, 26, 4, 3, 111, 61, 120, 10, 1, 3, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 0, 135, 2, 99, 110, 48, 0] 1 = -4 ∧
    valMsg [48, 31, 2, 1, 3, 99, 26, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 4, 2, 1, 10, 2, 1, 5, 1, 1, 0, 135, 2, 99, 110, 48, 0] 1 = -4 ∧
    valMsg [48, 31, 2, 1, 3, 99, 26, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 255, 2, 1, 5, 1, 1, 0, 135, 2, 99, 110, 48, 0] 1 = -4 ∧
    valMsg [48, 31, 2, 1, 3, 99, 26, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 255, 1, 1, 0, 135, 2, 99, 110, 48, 0] 1 = -4 ∧
    valMsg [48, 31, 2, 1, 3, 99, 26, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 1, 135, 2, 99, 110, 48, 0] 1 = -4 ∧
    valMsg [48, 33, 2, 1, 3, 99, 28, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 0, 135, 2, 99, 110, 48, 2, 4, 0] 1 = -7 ∧
    valMsg [48, 33, 2, 1, 3, 99, 28, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 0, 135, 2, 99, 110, 48, 0, 4, 0] 1 = -7 := by decide +kernel

theorem filter_choice_variants :
    ldap_checked_filter_seq_typed [163, 7, 4, 2, 99, 110, 4, 1, 97] 0 9 1 8 true 31 true 0 9 = 1 ∧
    ldap_checked_filter_seq_typed [163, 9, 4, 2, 99, 110, 4, 1, 97, 4, 0] 0 11 1 8 true 31 true 0 11 = -7 ∧
    ldap_checked_filter_seq_typed [165, 7, 4, 2, 99, 110, 4, 1, 97] 0 9 1 8 true 31 true 0 9 = 1 ∧
    ldap_checked_filter_seq_typed [166, 7, 4, 2, 99, 110, 4, 1, 97] 0 9 1 8 true 31 true 0 9 = 1 ∧
    ldap_checked_filter_seq_typed [168, 7, 4, 2, 99, 110, 4, 1, 97] 0 9 1 8 true 31 true 0 9 = 1 ∧
    ldap_checked_filter_seq_typed [135, 2, 99, 110] 0 4 1 8 true 31 true 0 4 = 1 ∧
    ldap_checked_filter_seq_typed [135, 0] 0 2 1 8 true 31 true 0 2 = -7 ∧
    ldap_checked_filter_seq_typed [164, 15, 4, 2, 99, 110, 48, 9, 128, 1, 97, 129, 1, 98, 130, 1, 99] 0 17 1 8 true 31 true 0 17 = 1 ∧
    ldap_checked_filter_seq_typed [164, 7, 4, 0, 48, 3, 128, 1, 97] 0 9 1 8 true 31 true 0 9 = -7 ∧
    ldap_checked_filter_seq_typed [164, 11, 4, 2, 99, 110, 48, 3, 128, 1, 97, 4, 0] 0 13 1 8 true 31 true 0 13 = -7 ∧
    ldap_checked_filter_seq_typed [164, 6, 4, 2, 99, 110, 48, 0] 0 8 1 8 true 31 true 0 8 = -7 ∧
    ldap_checked_filter_seq_typed [164, 12, 4, 2, 99, 110, 48, 6, 130, 1, 99, 128, 1, 97] 0 14 1 8 true 31 true 0 14 = -7 ∧
    ldap_checked_filter_seq_typed [164, 12, 4, 2, 99, 110, 48, 6, 130, 1, 99, 129, 1, 98] 0 14 1 8 true 31 true 0 14 = -7 ∧
    ldap_checked_filter_seq_typed [164, 12, 4, 2, 99, 110, 48, 6, 130, 1, 99, 130, 1, 100] 0 14 1 8 true 31 true 0 14 = -7 ∧
    ldap_checked_filter_seq_typed [169, 13, 129, 2, 109, 114, 130, 1, 97, 131, 1, 118, 132, 1, 255] 0 15 1 8 true 31 true 0 15 = 1 ∧
    ldap_checked_filter_seq_typed [169, 11, 130, 1, 97, 131, 1, 118, 132, 1, 255, 4, 0] 0 13 1 8 true 31 true 0 13 = -7 ∧
    ldap_checked_filter_seq_typed [169, 8, 129, 0, 130, 1, 97, 131, 1, 118] 0 10 1 8 true 31 true 0 10 = -7 ∧
    ldap_checked_filter_seq_typed [169, 9, 129, 2, 109, 114, 130, 0, 131, 1, 118] 0 11 1 8 true 31 true 0 11 = -7 ∧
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
    let brCtrl := [48, 27, 2, 1, 7, 97, 7, 10, 1, 49, 4, 0, 4, 0, 160, 13, 48, 11, 4, 3, 49, 46, 50, 1, 1, 255, 4, 1, 118]
    let srBadCtrl := [48, 39, 2, 1, 8, 99, 26, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 0, 135, 2, 99, 110, 48, 0, 160, 6, 48, 4, 4, 2, 49, 97]
    let staleReset := [48, 12, 2, 1, 7, 97, 7, 10, 1, 49, 4, 0, 4, 0, 48, 5, 2, 1, 8, 66, 0]
    let sr1 := [48, 46, 2, 1, 3, 99, 32, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 0, 160, 8, 135, 2, 99, 110, 135, 2, 115, 110, 48, 0, 160, 7, 48, 5, 4, 3, 49, 46, 50]
    let sr2 := [48, 49, 2, 1, 4, 99, 28, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 0, 162, 4, 135, 2, 99, 110, 48, 0, 160, 14, 48, 5, 4, 3, 49, 46, 50, 48, 5, 4, 3, 49, 46, 50]
    ldap_checked_ldap_validate_into_typed okPipe 0 21 31 64 2 8 [9, 9, 9, 9, 9, 9, 9, 9, 77] = [0, 2, 21, 97, 2, 0, 0, 0, 77] ∧
    ldap_checked_ldap_validate_into_typed (brCtrl ++ srBadCtrl) 0 70 31 128 4 8 [5, 5, 5, 5, 5, 5, 5, 5, 88] = [-8, 1, 29, 97, 7, 49, 1, 0, 88] ∧
    ldap_checked_ldap_validate_into_typed staleReset 0 21 31 64 4 8 [5, 5, 5, 5, 5, 5, 5, 5, 66] = [0, 2, 21, 66, 8, 0, 0, 0, 66] ∧
    ldap_checked_ldap_validate_into_typed (sr1 ++ sr2) 0 99 31 128 4 8 [0, 0, 0, 0, 0, 0, 0, 0, 42] = [0, 2, 99, 99, 4, 0, 3, 5, 42] ∧
    valPipe (okPipe ++ [255]) 31 64 4 8 = -2 ∧
    valPipe okPipe 31 10 2 8 = -2 ∧
    valPipe okPipe 31 64 1 8 = -10 := by decide +kernel

-- ==========================================================================
-- 5. Universal Fail-Closed Encoder Soundness, Preservation & Exact Wire Roundtrips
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

private theorem u8_len_nonneg (xs : List Int) : 0 ≤ aU8VecLenTyped xs :=
  Int.natCast_nonneg xs.length

private theorem u8_wrap_id (x : Int) (h0 : 0 ≤ x) (h1 : x ≤ 255) : aU8Wrap x = x :=
  Int.emod_eq_of_lt h0 (by omega)

private theorem oct_bytes (b : List Int) (k : Int) :
    0 ≤ ldap_checked_oct_typed b k ∧ ldap_checked_oct_typed b k ≤ 255 := by
  unfold ldap_checked_oct_typed
  split
  · rename_i hk
    have hk0 : 0 ≤ k := by simp only [Bool.and_eq_true, decide_eq_true_eq] at hk; omega
    simp only [aU8VecRefTyped, show ¬(k < 0) by omega, ↓reduceIte, aU8Wrap]
    exact ⟨Int.emod_nonneg _ (by decide),
           by have := Int.emod_lt_of_pos ((b[k.toNat]?).getD 0) (by decide : (0 : Int) < 256); omega⟩
  · omega

private theorem u8_set_len (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only
  split
  · split
    · rfl
    · simp only [List.length_set]
  · simp only [List.length_set]

private theorem emit_len (d : List Int) (i x : Int) :
    aU8VecLenTyped (ldap_checked_emit_typed d i x) = aU8VecLenTyped d := by
  unfold ldap_checked_emit_typed
  split
  · exact u8_set_len d i x
  · rfl

private theorem emit_oct_eq (d : List Int) (i x : Int)
    (hi0 : 0 ≤ i) (hi1 : i < aU8VecLenTyped d) (hx0 : 0 ≤ x) (hx1 : x ≤ 255) :
    ldap_checked_oct_typed (ldap_checked_emit_typed d i x) i = x := by
  have hcond : ((((decide (i ≥ 0) && decide (i < aU8VecLenTyped d)) && decide (x ≥ 0)) && decide (x ≤ 255)) = true) := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  unfold ldap_checked_emit_typed
  rw [dite_eq_left hcond]
  unfold ldap_checked_oct_typed
  rw [u8_set_len]
  rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
  have hlt : i.toNat < d.length := by
    have h1 : i < (d.length : Int) := hi1; omega
  simp only [aU8VecRefTyped, aU8VecSetTyped, show ¬(i < 0) by omega, ↓reduceIte]
  rw [List.getElem?_set_self hlt]
  dsimp only [Option.getD]
  rw [u8_wrap_id x hx0 hx1, u8_wrap_id x hx0 hx1]

private theorem emit_oct_ne (d : List Int) (i x j : Int) (hne : j ≠ i) :
    ldap_checked_oct_typed (ldap_checked_emit_typed d i x) j = ldap_checked_oct_typed d j := by
  unfold ldap_checked_emit_typed
  split
  · rename_i h
    have hi0 : 0 ≤ i := by simp only [Bool.and_eq_true, decide_eq_true_eq] at h; omega
    unfold ldap_checked_oct_typed
    rw [u8_set_len]
    split
    · rename_i hj
      have hj0 : 0 ≤ j := by simp only [Bool.and_eq_true, decide_eq_true_eq] at hj; omega
      simp only [aU8VecRefTyped, aU8VecSetTyped, show ¬(i < 0) by omega, show ¬(j < 0) by omega, ↓reduceIte]
      have hneNat : i.toNat ≠ j.toNat := by omega
      rw [List.getElem?_set_ne hneNat]
    · rfl
  · rfl

private theorem put_be_len (d : List Int) (p v k : Int) :
    aU8VecLenTyped (ldap_checked_put_be_typed d p v k) = aU8VecLenTyped d := by
  unfold ldap_checked_put_be_typed
  split
  · exact emit_len _ _ _
  · split
    · rw [emit_len, emit_len]
    · split
      · rw [emit_len, emit_len, emit_len]
      · rw [emit_len, emit_len, emit_len, emit_len]

private theorem put_be_oct_lt (d : List Int) (p v k j : Int) (hj : j < p) :
    ldap_checked_oct_typed (ldap_checked_put_be_typed d p v k) j = ldap_checked_oct_typed d j := by
  unfold ldap_checked_put_be_typed
  split
  · exact emit_oct_ne _ _ _ _ (by omega)
  · split
    · rw [emit_oct_ne _ _ _ _ (by omega), emit_oct_ne _ _ _ _ (by omega)]
    · split
      · rw [emit_oct_ne _ _ _ _ (by omega), emit_oct_ne _ _ _ _ (by omega), emit_oct_ne _ _ _ _ (by omega)]
      · rw [emit_oct_ne _ _ _ _ (by omega), emit_oct_ne _ _ _ _ (by omega),
            emit_oct_ne _ _ _ _ (by omega), emit_oct_ne _ _ _ _ (by omega)]

private theorem put_len_len (d : List Int) (p v : Int) :
    aU8VecLenTyped (ldap_checked_put_len_typed d p v) = aU8VecLenTyped d := by
  unfold ldap_checked_put_len_typed
  dsimp only
  split
  · exact emit_len _ _ _
  · rw [put_be_len, emit_len]

private theorem put_len_oct_lt (d : List Int) (p v j : Int) (hj : j < p) :
    ldap_checked_oct_typed (ldap_checked_put_len_typed d p v) j = ldap_checked_oct_typed d j := by
  unfold ldap_checked_put_len_typed
  dsimp only
  split
  · exact emit_oct_ne d p v j (by omega)
  · rw [put_be_oct_lt _ (p + 1) _ _ j (by omega), emit_oct_ne d p _ j (by omega)]

private theorem make_buf_len (n : Int) (h0 : 0 ≤ n) (h1 : n ≤ 268435456) :
    aU8VecLenTyped (ldap_checked_make_buf_typed n) = n := by
  unfold ldap_checked_make_buf_typed
  rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
  simp only [aU8VecLenTyped, aU8VecMakeTyped, show ¬(n < 0) by omega, ↓reduceIte, List.length_replicate]
  exact Int.toNat_of_nonneg h0

private theorem copy_slice_len (dst : List Int) (dp : Int) (src : List Int) (sp n : Int) (hn : n ≥ 0) :
    aU8VecLenTyped (ldap_checked_copy_slice_typed dst dp src sp n hn) = aU8VecLenTyped dst := by
  fun_induction ldap_checked_copy_slice_typed dst dp src sp n hn with
  | case1 => rfl
  | case2 => rename_i hgt ih; rw [ih, emit_len]

private theorem copy_slice_oct_miss (dst : List Int) (dp : Int) (src : List Int) (sp n : Int) (hn : n ≥ 0)
    (j : Int) (hout : j < dp ∨ dp + n ≤ j) :
    ldap_checked_oct_typed (ldap_checked_copy_slice_typed dst dp src sp n hn) j = ldap_checked_oct_typed dst j := by
  fun_induction ldap_checked_copy_slice_typed dst dp src sp n hn with
  | case1 => rfl
  | case2 => rename_i dst' n' hgt ih; rw [ih (by omega), emit_oct_ne _ _ _ _ (by omega)]

private theorem copy_slice_oct_hit_nat (k : Nat) :
    ∀ (dst : List Int) (dp : Int) (src : List Int) (sp : Int),
      0 ≤ dp → dp + (k : Int) ≤ aU8VecLenTyped dst →
      ∀ (i : Int), 0 ≤ i → i < (k : Int) →
        ldap_checked_oct_typed (ldap_checked_copy_slice_typed dst dp src sp (k : Int) (Int.natCast_nonneg k)) (dp + i) =
          ldap_checked_oct_typed src (sp + i) := by
  induction k with
  | zero => intro dst dp src sp _ _ i hi0 hi1; omega
  | succ m ih =>
    intro dst dp src sp hdp hfit i hi0 hi1
    rw [ldap_checked_copy_slice_typed]
    rw [dite_eq_right (by omega)]
    have hsub : ((m + 1 : Nat) : Int) - 1 = (m : Int) := by omega
    simp only [hsub]
    by_cases hlast : i = (m : Int)
    · subst hlast
      rw [copy_slice_oct_miss _ _ _ _ _ (Int.natCast_nonneg m) _ (by omega)]
      have hb := oct_bytes src (sp + (m : Int))
      exact emit_oct_eq dst (dp + (m : Int)) _ (by omega) (by omega) hb.1 hb.2
    · exact ih _ dp src sp hdp (by rw [emit_len]; omega) i hi0 (by omega)

private theorem copy_slice_oct_hit (dst : List Int) (dp : Int) (src : List Int) (sp n : Int) (hn : n ≥ 0)
    (hdp : 0 ≤ dp) (hfit : dp + n ≤ aU8VecLenTyped dst)
    (i : Int) (hi0 : 0 ≤ i) (hi1 : i < n) :
    ldap_checked_oct_typed (ldap_checked_copy_slice_typed dst dp src sp n hn) (dp + i) =
      ldap_checked_oct_typed src (sp + i) := by
  have heq : (n.toNat : Int) = n := Int.toNat_of_nonneg hn
  revert hn hfit hi1
  rw [← heq]
  intro _ hfit hi1
  exact copy_slice_oct_hit_nat n.toNat dst dp src sp hdp hfit i hi0 hi1

private theorem len_val_nonneg (b : List Int) (p : Int) :
    0 ≤ ldap_checked_len_val_typed b p := by
  have h0 := (oct_bytes b p).1
  have h1 := (oct_bytes b (p + 1)).1
  have h2 := (oct_bytes b (p + 2)).1
  have h3 := (oct_bytes b (p + 3)).1
  have h4 := (oct_bytes b (p + 4)).1
  unfold ldap_checked_len_val_typed
  dsimp only
  repeat' split
  all_goals omega

private theorem encode_tlv_tag (tag : Int) (val : List Int) (ht0 : 0 ≤ tag) (ht1 : tag ≤ 255) :
    let ct := ldap_checked_ldap_encode_tlv_typed tag val
    aU8VecLenTyped ct ≠ 0 → ldap_checked_oct_typed ct 0 = tag := by
  unfold ldap_checked_ldap_encode_tlv_typed
  dsimp only
  split
  · intro h; simp only [aU8VecMakeTyped, aU8VecLenTyped, show ¬((0 : Int) < 0) by decide, ↓reduceIte,
      List.length_replicate] at h; exact absurd rfl h
  · rename_i hok
    intro _
    simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hok
    rcases hok with ⟨⟨⟨_, _⟩, hlw⟩, hnmax⟩
    have hn0 : 0 ≤ aU8VecLenTyped val := u8_len_nonneg val
    have hlw1 : 1 ≤ ldap_checked_ldap_len_size_typed (aU8VecLenTyped val) ∧
                ldap_checked_ldap_len_size_typed (aU8VecLenTyped val) ≤ 5 := by
      have hs := len_size_exact (aU8VecLenTyped val); dsimp only at hs; omega
    have hbuflen : aU8VecLenTyped (ldap_checked_make_buf_typed (1 + ldap_checked_ldap_len_size_typed (aU8VecLenTyped val) + aU8VecLenTyped val)) =
                   1 + ldap_checked_ldap_len_size_typed (aU8VecLenTyped val) + aU8VecLenTyped val :=
      make_buf_len _ (by omega) (by omega)
    unfold ldap_checked_copy_typed
    rw [dite_eq_right (by omega)]
    rw [copy_slice_oct_miss _ _ _ _ _ _ 0 (by omega)]
    rw [put_len_oct_lt _ 1 _ 0 (by omega)]
    exact emit_oct_eq _ 0 tag (by omega) (by rw [hbuflen]; omega) ht0 ht1

private theorem not_bang_decide_eq {P : Prop} [Decidable P] (h : ¬((!decide P) = true)) : P := by
  cases hd : decide P
  · rw [hd] at h; exact absurd rfl h
  · exact of_decide_eq_true hd

theorem wrap_msg_sound (msg_id : Int) (op_tlv : List Int) :
    let out := ldap_checked_wrap_msg_typed msg_id op_tlv
    out ≠ [] → valMsg out 1 = 0 := by
  unfold ldap_checked_wrap_msg_typed
  exact ite_empty_sound _ (guard_val_sound _)

theorem wrap_msg_rejects_nonpos_id (msg_id : Int) (op_tlv : List Int) (hid : msg_id ≤ 0) :
    ldap_checked_wrap_msg_typed msg_id op_tlv = [] := by
  unfold ldap_checked_wrap_msg_typed
  dsimp only
  rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
  rfl

theorem wrap_controls_sound (msg ctrls : List Int) :
    let out := ldap_checked_ldap_wrap_controls_typed msg ctrls
    out ≠ [] → valMsg msg 1 = 0 ∧ valMsg out 17 = 0 := by
  unfold ldap_checked_ldap_wrap_controls_typed
  dsimp only
  split
  · intro h; exact absurd rfl h
  · rename_i hmsg
    intro hout
    refine ⟨not_bang_decide_eq hmsg, ?_⟩
    revert hout
    split
    · intro h; exact absurd rfl h
    · split
      · intro _; assumption
      · intro h; exact absurd rfl h

private theorem ite_true_else {P : Prop} [Decidable P] {b : Bool}
    (h : ¬((if _h : P then true else b) = true)) : b ≠ true := by
  by_cases hp : P
  · rw [dite_eq_left hp] at h; exact absurd rfl h
  · rw [dite_eq_right hp] at h; exact h

private theorem ite_true_left {P : Prop} [Decidable P] {b : Bool} (hp : P) :
    (if _h : P then true else b) = true := dite_eq_left hp

private theorem ite_true_right {P : Prop} [Decidable P] {b : Bool} (hb : b = true) :
    (if _h : P then true else b) = true := by
  by_cases hp : P
  · exact dite_eq_left hp
  · rw [dite_eq_right hp]; exact hb

private theorem wrap_controls_body_props (msg ct : List Int) (ms mb cn lw : Int)
    (hmb0 : 0 ≤ mb) (hcn0 : 0 < cn) (hlw1 : 1 ≤ lw) (hlw5 : lw ≤ 5) (hnle : mb + cn ≤ 268435450)
    (hct0 : ldap_checked_oct_typed ct 0 = 160) :
    let n := mb + cn
    let p := 1 + lw
    let a := ldap_checked_put_len_typed (ldap_checked_emit_typed (ldap_checked_make_buf_typed (p + n)) 0 48) 1 n
    let d := ldap_checked_copy_typed (ldap_checked_copy_typed a p msg ms mb) (p + mb) ct 0 cn
    aU8VecLenTyped d = p + n ∧
    ldap_checked_oct_typed d 0 = 48 ∧
    (∀ i, 0 ≤ i → i < mb → ldap_checked_oct_typed d (p + i) = ldap_checked_oct_typed msg (ms + i)) ∧
    ldap_checked_oct_typed d (p + mb) = 160 ∧
    (∀ j, 0 ≤ j → j < cn → ldap_checked_oct_typed d (p + mb + j) = ldap_checked_oct_typed ct j) := by
  dsimp only
  have hbuflen : aU8VecLenTyped (ldap_checked_make_buf_typed (1 + lw + (mb + cn))) = 1 + lw + (mb + cn) :=
    make_buf_len _ (by omega) (by omega)
  have halen : aU8VecLenTyped (ldap_checked_put_len_typed (ldap_checked_emit_typed (ldap_checked_make_buf_typed (1 + lw + (mb + cn))) 0 48) 1 (mb + cn)) =
               1 + lw + (mb + cn) := by
    rw [put_len_len, emit_len, hbuflen]
  unfold ldap_checked_copy_typed
  rw [dite_eq_right (by omega), dite_eq_right (by omega)]
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · rw [copy_slice_len, copy_slice_len, halen]
  · rw [copy_slice_oct_miss _ _ _ _ _ _ 0 (by omega)]
    rw [copy_slice_oct_miss _ _ _ _ _ _ 0 (by omega)]
    rw [put_len_oct_lt _ 1 _ 0 (by omega)]
    exact emit_oct_eq _ 0 48 (by omega) (by rw [hbuflen]; omega) (by decide) (by decide)
  · intro i hi0 hi1
    rw [copy_slice_oct_miss _ _ _ _ _ _ _ (by omega)]
    exact copy_slice_oct_hit _ _ _ _ _ _ (by omega) (by rw [halen]; omega) i hi0 hi1
  · have h0 := copy_slice_oct_hit
      (ldap_checked_copy_slice_typed (ldap_checked_put_len_typed (ldap_checked_emit_typed (ldap_checked_make_buf_typed (1 + lw + (mb + cn))) 0 48) 1 (mb + cn)) (1 + lw) msg ms mb (by omega))
      (1 + lw + mb) ct 0 cn (by omega) (by omega) (by rw [copy_slice_len, halen]; omega) 0 (by omega) hcn0
    simp only [Int.add_zero] at h0
    rw [h0, hct0]
  · intro j hj0 hj1
    have h := copy_slice_oct_hit
      (ldap_checked_copy_slice_typed (ldap_checked_put_len_typed (ldap_checked_emit_typed (ldap_checked_make_buf_typed (1 + lw + (mb + cn))) 0 48) 1 (mb + cn)) (1 + lw) msg ms mb (by omega))
      (1 + lw + mb) ct 0 cn (by omega) (by omega) (by rw [copy_slice_len, halen]; omega) j hj0 hj1
    simp only [Int.zero_add] at h
    exact h

theorem wrap_controls_preserves_and_appends (msg ctrls : List Int) :
    let out := ldap_checked_ldap_wrap_controls_typed msg ctrls
    out ≠ [] →
      let ms := ldap_checked_tlv_start_typed msg 0
      let mb := ldap_checked_len_val_typed msg 1
      let ct := ldap_checked_ldap_encode_tlv_typed 160 ctrls
      let cn := aU8VecLenTyped ct
      let p := 1 + ldap_checked_ldap_len_size_typed (mb + cn)
      valMsg msg 1 = 0 ∧ valMsg out 17 = 0 ∧
      aU8VecLenTyped out = p + (mb + cn) ∧
      ldap_checked_oct_typed out 0 = 48 ∧
      (∀ i, 0 ≤ i → i < mb → ldap_checked_oct_typed out (p + i) = ldap_checked_oct_typed msg (ms + i)) ∧
      ldap_checked_oct_typed out (p + mb) = 160 ∧
      (∀ j, 0 ≤ j → j < cn → ldap_checked_oct_typed out (p + mb + j) = ldap_checked_oct_typed ct j) := by
  unfold ldap_checked_ldap_wrap_controls_typed
  dsimp only
  split
  · intro h; exact absurd rfl h
  · rename_i hvalmsg
    have hvm : valMsg msg 1 = 0 := not_bang_decide_eq hvalmsg
    split
    · intro h; exact absurd rfl h
    · rename_i hbounds
      simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hbounds
      rcases hbounds with ⟨⟨hcn_ne, hlw_ge⟩, hn_le⟩
      split
      · rename_i hvalout
        intro _
        have hmb0 : 0 ≤ ldap_checked_len_val_typed msg 1 := len_val_nonneg msg 1
        have hcn0 : 0 < aU8VecLenTyped (ldap_checked_ldap_encode_tlv_typed 160 ctrls) := by
          have := u8_len_nonneg (ldap_checked_ldap_encode_tlv_typed 160 ctrls); omega
        have hlw : 1 ≤ ldap_checked_ldap_len_size_typed (ldap_checked_len_val_typed msg 1 + aU8VecLenTyped (ldap_checked_ldap_encode_tlv_typed 160 ctrls)) ∧
                   ldap_checked_ldap_len_size_typed (ldap_checked_len_val_typed msg 1 + aU8VecLenTyped (ldap_checked_ldap_encode_tlv_typed 160 ctrls)) ≤ 5 := by
          have hs := len_size_exact (ldap_checked_len_val_typed msg 1 + aU8VecLenTyped (ldap_checked_ldap_encode_tlv_typed 160 ctrls))
          dsimp only at hs; omega
        have hct0 : ldap_checked_oct_typed (ldap_checked_ldap_encode_tlv_typed 160 ctrls) 0 = 160 :=
          encode_tlv_tag 160 ctrls (by decide) (by decide) hcn_ne
        have hbody := wrap_controls_body_props msg (ldap_checked_ldap_encode_tlv_typed 160 ctrls)
          (ldap_checked_tlv_start_typed msg 0) (ldap_checked_len_val_typed msg 1)
          (aU8VecLenTyped (ldap_checked_ldap_encode_tlv_typed 160 ctrls))
          (ldap_checked_ldap_len_size_typed (ldap_checked_len_val_typed msg 1 + aU8VecLenTyped (ldap_checked_ldap_encode_tlv_typed 160 ctrls)))
          hmb0 hcn0 hlw.1 hlw.2 (by omega) hct0
        exact ⟨hvm, hvalout, hbody⟩
      · intro h; exact absurd rfl h

theorem search_filter_no_smuggle (msg_id scope deref slim tlim : Int) (types_only : Bool)
    (base flt attrs : List Int) :
    ldap_checked_ldap_encode_search_typed msg_id base scope deref slim tlim types_only flt attrs ≠ [] →
      0 ≤ ldap_checked_filter_seq_typed flt 0 (aU8VecLenTyped flt) 1 64 true 17 true 0 (aU8VecLenTyped flt)
            (u8_len_nonneg flt) := by
  unfold ldap_checked_ldap_encode_search_typed
  dsimp only
  intro hne
  by_cases hc :
      (if _h : scope < 0 then true else
       if _h : scope > 2 then true else
       if _h : deref < 0 then true else
       if _h : deref > 3 then true else
       if _h : ldap_checked_ldap_int_size_typed slim < 0 then true else
       if _h : ldap_checked_ldap_int_size_typed tlim < 0 then true else
       if _h : aU8VecLenTyped (ldap_checked_ldap_encode_tlv_typed 4 base) = 0 then true else
       if _h : aU8VecLenTyped flt = 0 then true else
       if _h : aU8VecLenTyped (ldap_checked_ldap_encode_tlv_typed 48 attrs) = 0 then true else
       if _h : ldap_checked_ldap_len_size_typed
          ((((aU8VecLenTyped (ldap_checked_ldap_encode_tlv_typed 4 base) + 6 +
              (2 + ldap_checked_ldap_int_size_typed slim) +
              (2 + ldap_checked_ldap_int_size_typed tlim) + 3) + aU8VecLenTyped flt) +
            aU8VecLenTyped (ldap_checked_ldap_encode_tlv_typed 48 attrs))) < 0 then true else
       if _h : ((((aU8VecLenTyped (ldap_checked_ldap_encode_tlv_typed 4 base) + 6 +
                  (2 + ldap_checked_ldap_int_size_typed slim) +
                  (2 + ldap_checked_ldap_int_size_typed tlim) + 3) + aU8VecLenTyped flt) +
                aU8VecLenTyped (ldap_checked_ldap_encode_tlv_typed 48 attrs))) > 268435450 then true else
       decide (ldap_checked_filter_seq_typed flt 0 (aU8VecLenTyped flt) 1 64 true 17 true 0 (aU8VecLenTyped flt)
                 (u8_len_nonneg flt) < 0)) = true
  · rw [dite_eq_left hc] at hne; exact absurd rfl hne
  · have h1 := ite_true_else (ite_true_else (ite_true_else (ite_true_else (ite_true_else (ite_true_else
                 (ite_true_else (ite_true_else (ite_true_else (ite_true_else (ite_true_else hc))))))))))
    have hge : ¬(ldap_checked_filter_seq_typed flt 0 (aU8VecLenTyped flt) 1 64 true 17 true 0 (aU8VecLenTyped flt)
                   (u8_len_nonneg flt) < 0) := fun h => h1 (decide_eq_true h)
    omega

theorem control_default_false_omitted (oid val : List Int) (has_val : Bool) :
    ldap_checked_ldap_encode_control_typed oid true false has_val val =
    ldap_checked_ldap_encode_control_typed oid false false has_val val ∧
    ldap_checked_ldap_encode_control_typed oid false true has_val val = [] := by
  refine ⟨?_, ?_⟩
  · unfold ldap_checked_ldap_encode_control_typed
    simp only [Bool.not_true, Bool.not_false, Bool.false_and, Bool.true_and, Bool.false_or]
  · unfold ldap_checked_ldap_encode_control_typed
    simp only [Bool.not_false, Bool.true_and, Bool.true_or, ↓reduceDIte]
    rfl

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
    (types_only has_creds : Bool) (dn pw mech creds base flt attrs val : List Int) :
    ((version < 2 ∨ version > 3) → ldap_checked_ldap_encode_bind_simple_typed msg_id version dn pw = []) ∧
    ((version < 2 ∨ version > 3) → ldap_checked_ldap_encode_bind_sasl_typed msg_id version dn mech creds has_creds = []) ∧
    ((tag < 0 ∨ tag > 255) → ldap_checked_ldap_encode_tlv_typed tag val = []) ∧
    (ldap_checked_ldap_encode_filter_present_typed [] = []) ∧
    (ldap_checked_ldap_encode_filter_eq_typed [] val = []) ∧
    ((scope < 0 ∨ scope > 2 ∨ deref < 0 ∨ deref > 3 ∨ slim < 0 ∨ tlim < 0) →
      ldap_checked_ldap_encode_search_typed msg_id base scope deref slim tlim types_only flt attrs = []) ∧
    ((target_id < 0 ∨ target_id > 2147483647) → ldap_checked_ldap_encode_abandon_typed msg_id target_id = []) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro h; unfold ldap_checked_ldap_encode_bind_simple_typed
    rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h)]; rfl
  · intro h; unfold ldap_checked_ldap_encode_bind_sasl_typed
    rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h)]; rfl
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
    · rcases h with h | h | h | h | h | h
      · exact ite_true_left h
      · exact ite_true_right (ite_true_left h)
      · exact ite_true_right (ite_true_right (ite_true_left h))
      · exact ite_true_right (ite_true_right (ite_true_right (ite_true_left h)))
      · exact ite_true_right (ite_true_right (ite_true_right (ite_true_right (ite_true_left (hsw h)))))
      · exact ite_true_right (ite_true_right (ite_true_right (ite_true_right (ite_true_right (ite_true_left (htw h))))))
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
    let ctrlDef := ldap_checked_ldap_encode_control_typed oid true false true [118]
    let unb := ldap_checked_ldap_encode_unbind_typed 1
    let wrap := ldap_checked_ldap_wrap_controls_typed unb ctrl
    let wrapDef := ldap_checked_ldap_wrap_controls_typed unb ctrlDef
    ldap_checked_ldap_encode_bind_simple_typed 1 3 [99, 110, 61, 97] [112, 119] =
      [48, 18, 2, 1, 1, 96, 13, 2, 1, 3, 4, 4, 99, 110, 61, 97, 128, 2, 112, 119] ∧
    ldap_checked_ldap_encode_bind_sasl_typed 2 3 [] [80, 76, 65, 73, 78] [120] true =
      [48, 22, 2, 1, 2, 96, 17, 2, 1, 3, 4, 0, 163, 10, 4, 5, 80, 76, 65, 73, 78, 4, 1, 120] ∧
    ldap_checked_ldap_encode_bind_sasl_typed 2 3 [] [] [] false =
      [48, 14, 2, 1, 2, 96, 9, 2, 1, 3, 4, 0, 163, 2, 4, 0] ∧
    unb = [48, 5, 2, 1, 1, 66, 0] ∧
    ldap_checked_ldap_encode_filter_present_typed [99, 110] = [135, 2, 99, 110] ∧
    ldap_checked_ldap_encode_filter_eq_typed [99, 110] [118] = [163, 7, 4, 2, 99, 110, 4, 1, 118] ∧
    ldap_checked_ldap_encode_search_typed 3 [111, 61, 120] 2 0 10 5 false [135, 2, 99, 110] [] =
      [48, 31, 2, 1, 3, 99, 26, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 0, 135, 2, 99, 110, 48, 0] ∧
    ldap_checked_ldap_encode_search_typed 3 [111, 61, 120] 2 0 10 5 true [135, 2, 99, 110] [] =
      [48, 31, 2, 1, 3, 99, 26, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 255, 135, 2, 99, 110, 48, 0] ∧
    ldap_checked_ldap_encode_search_typed 3 [111, 61, 120] 2 0 10 5 false [135, 1, 97, 48, 4, 4, 2] [] = [] ∧
    ldap_checked_ldap_encode_search_typed 3 [111, 61, 120] 2 0 10 5 false [169, 9, 130, 1, 97, 131, 1, 118, 132, 1, 0] [] = [] ∧
    ldap_checked_ldap_encode_delete_typed 4 [111, 61, 120] = [48, 8, 2, 1, 4, 74, 3, 111, 61, 120] ∧
    ldap_checked_ldap_encode_abandon_typed 5 3 = [48, 6, 2, 1, 5, 80, 1, 3] ∧
    ldap_checked_ldap_encode_extended_typed 6 oid [118] true =
      [48, 13, 2, 1, 6, 119, 8, 128, 3, 49, 46, 50, 129, 1, 118] ∧
    ctrl = [48, 11, 4, 3, 49, 46, 50, 1, 1, 255, 4, 1, 118] ∧
    ctrlDef = [48, 8, 4, 3, 49, 46, 50, 4, 1, 118] ∧
    ldap_checked_ldap_encode_control_typed oid false true true [118] = [] ∧
    wrap = [48, 20, 2, 1, 1, 66, 0, 160, 13, 48, 11, 4, 3, 49, 46, 50, 1, 1, 255, 4, 1, 118] ∧
    wrapDef = [48, 17, 2, 1, 1, 66, 0, 160, 10, 48, 8, 4, 3, 49, 46, 50, 4, 1, 118] ∧
    ldap_checked_ldap_wrap_controls_typed unb [48, 11, 4, 3, 49, 46, 50, 1, 1, 0, 4, 1, 118] = [] ∧
    ldap_checked_ldap_wrap_controls_typed [48, 38, 2, 1, 3, 99, 33, 4, 3, 111, 61, 120, 10, 1, 2, 10, 1, 0, 2, 1, 10, 2, 1, 5, 1, 1, 0, 169, 9, 130, 1, 97, 131, 1, 118, 132, 1, 0, 48, 0] ctrl = [] ∧
    ldap_checked_ldap_wrap_controls_typed wrap ctrl = [] ∧
    ldap_checked_ldap_wrap_controls_typed [48, 7, 2, 1, 1, 66, 0, 160, 0] ctrl = [] ∧
    ldap_checked_ldap_wrap_controls_typed [48, 5, 2, 1, 1, 74, 15] ctrl = [] ∧
    ldap_checked_ldap_wrap_controls_typed [48, 129, 5, 2, 1, 1, 66, 0] ctrl = [] ∧
    ldap_checked_ldap_wrap_controls_typed [48, 5, 2, 1, 1, 66, 0, 48, 5, 2, 1, 2, 66, 0] ctrl = [] ∧
    ldap_checked_ldap_validate_into_typed wrap 0 22 31 64 1 8 [0, 0, 0, 0, 0, 0, 0, 0] = [0, 1, 22, 66, 1, 0, 1, 0] ∧
    valMsg wrap 31 = 0 ∧
    valMsg wrapDef 31 = 0 := by decide +kernel

end LdapCheckedProof

#print axioms LdapCheckedProof.preflight_exact
#print axioms LdapCheckedProof.invalid_policy_rejects
#print axioms LdapCheckedProof.undersized_meta_rejects
#print axioms LdapCheckedProof.len_size_exact
#print axioms LdapCheckedProof.len_val_exact
#print axioms LdapCheckedProof.len_indefinite_reserved_reject
#print axioms LdapCheckedProof.len_4b_msb_reject
#print axioms LdapCheckedProof.len_short_exact
#print axioms LdapCheckedProof.len_wire_and_strict
#print axioms LdapCheckedProof.inner_strict_len_propagation
#print axioms LdapCheckedProof.int_size_exact
#print axioms LdapCheckedProof.int_negative_reject
#print axioms LdapCheckedProof.int_nonminimal_zero_reject
#print axioms LdapCheckedProof.int_wire_boundaries
#print axioms LdapCheckedProof.msgid_zero_rules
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
#print axioms LdapCheckedProof.wrap_msg_rejects_nonpos_id
#print axioms LdapCheckedProof.wrap_controls_sound
#print axioms LdapCheckedProof.wrap_controls_preserves_and_appends
#print axioms LdapCheckedProof.search_filter_no_smuggle
#print axioms LdapCheckedProof.control_default_false_omitted
#print axioms LdapCheckedProof.encoders_sound
#print axioms LdapCheckedProof.encoder_reject_ranges
#print axioms LdapCheckedProof.encode_len_int_roundtrip
#print axioms LdapCheckedProof.encoder_wire_images
