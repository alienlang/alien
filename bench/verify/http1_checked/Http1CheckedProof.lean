-- @alien-proof: extracted
/-
  Http1CheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/http1_checked.aln` (RFC 9110 / RFC 9112 HTTP/1.1 request & response
  framing, chunked transfer-coding, anti-request-smuggling validator, 61-bit fixnum overflow
  guards, zero-alloc `-into` metadata hygiene, and 4 canonical checked encoders), extracted
  mechanically into `Http1CheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import Http1CheckedExtracted

namespace Http1CheckedProof
open AlienPrelude Http1CheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Shared Buffer, `i64-vec`, Meta & Byte-Literal Helpers -/

private theorem u8Wrap_of_range {b : Int} (h0 : 0 ≤ b) (h1 : b ≤ 255) : aU8Wrap b = b := by
  unfold aU8Wrap; have : b % 256 = b := Int.emod_eq_of_lt h0 (by omega); omega

private theorem u8Len_nonneg (xs : List Int) : 0 ≤ aU8VecLenTyped xs := by
  unfold aU8VecLenTyped; exact Int.natCast_nonneg _

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem u8Len_make (n v : Int) (hn : 0 ≤ n) :
    aU8VecLenTyped (aU8VecMakeTyped n v) = n := by
  unfold aU8VecLenTyped aU8VecMakeTyped
  simp only [show ¬ (n < 0) by omega, ↓reduceIte, List.length_replicate, Int.ofNat_eq_natCast]; omega

private theorem u8Ref_bounds (xs : List Int) (i : Int) :
    0 ≤ aU8VecRefTyped xs i ∧ aU8VecRefTyped xs i ≤ 255 := by
  unfold aU8VecRefTyped aU8Wrap; dsimp only; split <;> (try split) <;> omega

private theorem i64Len_nonneg (xs : List Int) : 0 ≤ aI64VecLenTyped xs := by
  unfold aI64VecLenTyped; exact Int.natCast_nonneg _

private theorem i64Len_set (xs : List Int) (i v : Int) :
    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem i64Len_make (n v : Int) (hn : 0 ≤ n) :
    aI64VecLenTyped (aI64VecMakeTyped n v) = n := by
  unfold aI64VecLenTyped aI64VecMakeTyped
  simp only [show ¬ (n < 0) by omega, ↓reduceIte, List.length_replicate, Int.ofNat_eq_natCast]; omega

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

private theorem get_i64_eq (mt : List Int) (i : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped mt) :
    http1_checked_get_i64_typed mt i = aI64VecRefTyped mt i := by
  unfold http1_checked_get_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem put_i64_eq (mt : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped mt) :
    http1_checked_put_i64_typed mt i v = aI64VecSetTyped mt i v := by
  unfold http1_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem put_i64_len (mt : List Int) (i v : Int) :
    aI64VecLenTyped (http1_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold http1_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 : Int) :
    aI64VecLenTyped (http1_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7) =
      aI64VecLenTyped mt := by
  unfold http1_checked_meta_write_typed
  split
  · split
    · exact put_i64_len mt 0 (-1)
    · rfl
  · dsimp only
    repeat rw [put_i64_len]

private theorem dite_true_of_else {p : Prop} [Decidable p] {b : Bool} (hb : b = true) :
    (if _h : p then true else b) = true := by
  split
  · rfl
  · exact hb

private theorem meta_write_slots (mt : List Int) (hlen : 8 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 : Int) :
    let m := http1_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7
    aI64VecLenTyped m = aI64VecLenTyped mt ∧
    http1_checked_http1_meta_rc_typed m = s0 ∧
    http1_checked_http1_meta_hdr_count_typed m = s1 ∧
    http1_checked_http1_meta_body_mode_typed m = s2 ∧
    http1_checked_http1_meta_content_length_typed m = s3 ∧
    http1_checked_http1_meta_status_or_mlen_typed m = s4 ∧
    http1_checked_http1_meta_target_start_typed m = s5 ∧
    http1_checked_http1_meta_target_end_typed m = s6 ∧
    http1_checked_http1_meta_body_start_typed m = s7 := by
  have hml : aI64VecLenTyped (http1_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7) =
      aI64VecLenTyped mt := meta_write_len mt s0 s1 s2 s3 s4 s5 s6 s7
  have hnf : ¬ (aI64VecLenTyped mt < 8) := by omega
  have hstep : http1_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 =
      aI64VecSetTyped (aI64VecSetTyped (aI64VecSetTyped (aI64VecSetTyped
        (aI64VecSetTyped (aI64VecSetTyped (aI64VecSetTyped (aI64VecSetTyped mt 0 s0)
          1 s1) 2 s2) 3 s3) 4 s4) 5 s5) 6 s6) 7 s7 := by
    unfold http1_checked_meta_write_typed
    simp only [hnf, ↓reduceDIte]
    rw [put_i64_eq mt 0 s0 (by omega) (by omega)]
    rw [put_i64_eq _ 1 s1 (by omega) (by simp only [i64Len_set]; omega)]
    rw [put_i64_eq _ 2 s2 (by omega) (by simp only [i64Len_set]; omega)]
    rw [put_i64_eq _ 3 s3 (by omega) (by simp only [i64Len_set]; omega)]
    rw [put_i64_eq _ 4 s4 (by omega) (by simp only [i64Len_set]; omega)]
    rw [put_i64_eq _ 5 s5 (by omega) (by simp only [i64Len_set]; omega)]
    rw [put_i64_eq _ 6 s6 (by omega) (by simp only [i64Len_set]; omega)]
    rw [put_i64_eq _ 7 s7 (by omega) (by simp only [i64Len_set]; omega)]
  dsimp only
  refine ⟨hml, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold http1_checked_http1_meta_rc_typed
    simp only [hml, hnf, ↓reduceDIte]
    rw [get_i64_eq _ 0 (by omega) (by omega), hstep]
    repeat (rw [i64Ref_set_ne _ _ 0 _ (by omega) (by omega) (by omega)])
    exact i64Ref_set_same mt 0 s0 (by omega) (by omega)
  · unfold http1_checked_http1_meta_hdr_count_typed
    simp only [hml, hnf, ↓reduceDIte]
    rw [get_i64_eq _ 1 (by omega) (by omega), hstep]
    repeat (rw [i64Ref_set_ne _ _ 1 _ (by omega) (by omega) (by omega)])
    exact i64Ref_set_same _ 1 s1 (by omega) (by simp only [i64Len_set]; omega)
  · unfold http1_checked_http1_meta_body_mode_typed
    simp only [hml, hnf, ↓reduceDIte]
    rw [get_i64_eq _ 2 (by omega) (by omega), hstep]
    repeat (rw [i64Ref_set_ne _ _ 2 _ (by omega) (by omega) (by omega)])
    exact i64Ref_set_same _ 2 s2 (by omega) (by simp only [i64Len_set]; omega)
  · unfold http1_checked_http1_meta_content_length_typed
    simp only [hml, hnf, ↓reduceDIte]
    rw [get_i64_eq _ 3 (by omega) (by omega), hstep]
    repeat (rw [i64Ref_set_ne _ _ 3 _ (by omega) (by omega) (by omega)])
    exact i64Ref_set_same _ 3 s3 (by omega) (by simp only [i64Len_set]; omega)
  · unfold http1_checked_http1_meta_status_or_mlen_typed
    simp only [hml, hnf, ↓reduceDIte]
    rw [get_i64_eq _ 4 (by omega) (by omega), hstep]
    repeat (rw [i64Ref_set_ne _ _ 4 _ (by omega) (by omega) (by omega)])
    exact i64Ref_set_same _ 4 s4 (by omega) (by simp only [i64Len_set]; omega)
  · unfold http1_checked_http1_meta_target_start_typed
    simp only [hml, hnf, ↓reduceDIte]
    rw [get_i64_eq _ 5 (by omega) (by omega), hstep]
    repeat (rw [i64Ref_set_ne _ _ 5 _ (by omega) (by omega) (by omega)])
    exact i64Ref_set_same _ 5 s5 (by omega) (by simp only [i64Len_set]; omega)
  · unfold http1_checked_http1_meta_target_end_typed
    simp only [hml, hnf, ↓reduceDIte]
    rw [get_i64_eq _ 6 (by omega) (by omega), hstep]
    repeat (rw [i64Ref_set_ne _ _ 6 _ (by omega) (by omega) (by omega)])
    exact i64Ref_set_same _ 6 s6 (by omega) (by simp only [i64Len_set]; omega)
  · unfold http1_checked_http1_meta_body_start_typed
    simp only [hml, hnf, ↓reduceDIte]
    rw [get_i64_eq _ 7 (by omega) (by omega), hstep]
    exact i64Ref_set_same _ 7 s7 (by omega) (by simp only [i64Len_set]; omega)

private theorem meta_err_rc (mt : List Int) (rc : Int) :
    http1_checked_http1_meta_rc_typed (http1_checked_meta_err_typed mt rc) =
      if aI64VecLenTyped mt < 8 then -1 else rc := by
  unfold http1_checked_meta_err_typed
  by_cases h : aI64VecLenTyped mt < 8
  · simp only [h, ↓reduceIte]
    unfold http1_checked_http1_meta_rc_typed
    rw [meta_write_len]; simp only [h, ↓reduceDIte]
  · simp only [h, ↓reduceIte]
    exact (meta_write_slots mt (by omega) _ _ _ _ _ _ _ _).2.1

/-- Convert an ASCII `String` directly into the `List Int` byte buffer used by extracted functions. -/
def bytesOfStr (s : String) : List Int :=
  s.toList.map (fun c => (c.toNat : Int))

/-- Textbook RFC 9110 Section 5.6.2 `tchar` specification. -/
def Rfc9110Tchar (b : Int) : Prop :=
  33 ≤ b ∧ b ≤ 126 ∧
  b ≠ 34 ∧ b ≠ 40 ∧ b ≠ 41 ∧ b ≠ 44 ∧ b ≠ 47 ∧
  ¬ (58 ≤ b ∧ b ≤ 64) ∧ ¬ (91 ≤ b ∧ b ≤ 93) ∧ b ≠ 123 ∧ b ≠ 125

/-- Textbook RFC 9110 Section 5.5 `field-value` byte specification (CTLs always excluded). -/
def Rfc9110FieldValByte (b : Int) (allowObs : Bool) : Prop :=
  b = 9 ∨ (32 ≤ b ∧ b ≤ 126) ∨ (allowObs = true ∧ 128 ≤ b ∧ b ≤ 255)

/-! ## Section 2: RFC 9110 / 9112 Grammar, Hex, Flags & Metadata Cleanliness Theorems -/

/-- Exact RFC 9110 Section 5.6.2 `tchar` specification over all integers `b`. -/
theorem http1_tchar_rfc9110_exact (b : Int) :
    http1_checked_http1_tchar_p_typed b = true ↔ Rfc9110Tchar b := by
  unfold http1_checked_http1_tchar_p_typed Rfc9110Tchar
  split
  · rename_i h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h
    constructor
    · intro hf; cases hf
    · intro hr; omega
  · rename_i h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h
    simp only [Bool.not_eq_true', Bool.or_eq_false_iff, Bool.and_eq_false_iff,
               decide_eq_false_iff_not]
    constructor <;> (intro hr; omega)

/-- Visible ASCII `VCHAR` (`0x21..0x7e`) exact characterization. -/
theorem http1_vchar_exact (b : Int) :
    http1_checked_http1_vchar_p_typed b = true ↔ (33 ≤ b ∧ b ≤ 126) := by
  unfold http1_checked_http1_vchar_p_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]

/-- Exact RFC 9110 `field-value` byte predicate: all CTLs (`0..8`, `10..31`, `127`, incl. CR/LF)
    are ALWAYS rejected even when `allowObs = true`; `obs-text` (`128..255`) allowed iff `allowObs`. -/
theorem http1_field_val_byte_rfc9110_exact (b : Int) (allowObs : Bool) :
    http1_checked_http1_field_val_byte_p_typed b allowObs = true ↔ Rfc9110FieldValByte b allowObs := by
  unfold http1_checked_http1_field_val_byte_p_typed Rfc9110FieldValByte
  cases allowObs <;>
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, Bool.false_eq_true,
               false_and, true_and, or_false] <;>
    (constructor <;> intro h <;> omega)

/-- CTL hard-rejection corollary: every ASCII control byte `0x00..0x08`, `0x0a..0x1f`, `0x7f`
    (including NUL, LF, CR, DEL) is rejected regardless of `allowObs`. -/
theorem http1_ctl_always_rejected (b : Int) (allowObs : Bool)
    (hctl : (0 ≤ b ∧ b ≤ 8) ∨ (10 ≤ b ∧ b ≤ 31) ∨ b = 127) :
    http1_checked_http1_field_val_byte_p_typed b allowObs = false := by
  cases h : http1_checked_http1_field_val_byte_p_typed b allowObs
  · rfl
  · have hr := (http1_field_val_byte_rfc9110_exact b allowObs).mp h
    unfold Rfc9110FieldValByte at hr; omega

/-- Exact ASCII hexadecimal digit decoding for `0-9`, `A-F`, `a-f`, and `-1` otherwise. -/
theorem http1_hex_val_exact (b : Int) :
    (48 ≤ b ∧ b ≤ 57 → http1_checked_http1_hex_val_typed b = b - 48) ∧
    (65 ≤ b ∧ b ≤ 70 → http1_checked_http1_hex_val_typed b = b - 55) ∧
    (97 ≤ b ∧ b ≤ 102 → http1_checked_http1_hex_val_typed b = b - 87) ∧
    (¬ (48 ≤ b ∧ b ≤ 57) ∧ ¬ (65 ≤ b ∧ b ≤ 70) ∧ ¬ (97 ≤ b ∧ b ≤ 102) →
      http1_checked_http1_hex_val_typed b = -1) := by
  refine ⟨?_, ?_, ?_, ?_⟩ <;> intro hb <;> unfold http1_checked_http1_hex_val_typed
  · split
    · rfl
    · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h; omega
  · split
    · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h; omega
    · split
      · rfl
      · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h; omega
  · split
    · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h; omega
    · split
      · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h; omega
      · split
        · rfl
        · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h; omega
  · split
    · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h; omega
    · split
      · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h; omega
      · split
        · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h; omega
        · rfl

/-- Exact flags range (`0..3`) and flag bit extraction. -/
theorem http1_flags_bounds_exact (flags : Int) :
    (http1_checked_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 3) ∧
    http1_checked_http1_flag_allow_http10_typed = 1 ∧
    http1_checked_http1_flag_allow_obs_text_typed = 2 := by
  refine ⟨?_, rfl, rfl⟩
  unfold http1_checked_flags_valid_p_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]

/-- Any out-of-range flags (`flags < 0` or `flags > 3`) ALWAYS returns `-1` across all 3 validators. -/
theorem http1_flags_out_of_range_rejected (buf : List Int) (off n pos endp flags mxt mh mhb mb mc mtr : Int)
    (mt : List Int) (hbad : flags < 0 ∨ flags > 3) :
    http1_checked_http1_meta_rc_typed
      (http1_checked_http1_validate_request_into_typed buf off n flags mxt mh mhb mb mt) = -1 ∧
    http1_checked_http1_meta_rc_typed
      (http1_checked_http1_validate_response_into_typed buf off n flags mh mhb mb mt) = -1 ∧
    http1_checked_http1_meta_rc_typed
      (http1_checked_http1_validate_chunked_into_typed buf pos endp flags mc mb mtr mt) = -1 ∧
    http1_checked_http1_validate_request_typed buf off n flags mxt mh mhb mb = -1 ∧
    http1_checked_http1_validate_response_typed buf off n flags mh mhb mb = -1 ∧
    http1_checked_http1_validate_chunked_typed buf pos endp flags mc mb mtr = -1 := by
  have hfv : http1_checked_flags_valid_p_typed flags = false := by
    cases h : http1_checked_flags_valid_p_typed flags
    · rfl
    · have := (http1_flags_bounds_exact flags).1.mp h; omega
  have hreq : ∀ m, http1_checked_http1_meta_rc_typed
      (http1_checked_http1_validate_request_into_typed buf off n flags mxt mh mhb mb m) = -1 := by
    intro m; unfold http1_checked_http1_validate_request_into_typed; dsimp only
    simp only [hfv, Bool.not_false, ↓reduceDIte, dite_true_of_else]
    rw [meta_err_rc]; split <;> rfl
  have hrsp : ∀ m, http1_checked_http1_meta_rc_typed
      (http1_checked_http1_validate_response_into_typed buf off n flags mh mhb mb m) = -1 := by
    intro m; unfold http1_checked_http1_validate_response_into_typed; dsimp only
    simp only [hfv, Bool.not_false, ↓reduceDIte, dite_true_of_else]
    rw [meta_err_rc]; split <;> rfl
  have hchk : ∀ m, http1_checked_http1_meta_rc_typed
      (http1_checked_http1_validate_chunked_into_typed buf pos endp flags mc mb mtr m) = -1 := by
    intro m; unfold http1_checked_http1_validate_chunked_into_typed; dsimp only
    simp only [hfv, Bool.not_false, ↓reduceDIte, dite_true_of_else]
    rw [meta_err_rc]; split <;> rfl
  refine ⟨hreq mt, hrsp mt, hchk mt, ?_, ?_, ?_⟩
  · unfold http1_checked_http1_validate_request_typed; exact hreq _
  · unfold http1_checked_http1_validate_response_typed; exact hrsp _
  · unfold http1_checked_http1_validate_chunked_typed; exact hchk _

/-- Metadata cleanliness on error: `meta-err` zeroes ALL 7 auxiliary slots `[1..7]` so stale
    values from previous validated messages can never leak after a failure. -/
theorem http1_meta_cleanliness_on_error (mt : List Int) (rc : Int)
    (hlen : 8 ≤ aI64VecLenTyped mt) :
    let m := http1_checked_meta_err_typed mt rc
    http1_checked_http1_meta_rc_typed m = rc ∧
    http1_checked_http1_meta_hdr_count_typed m = 0 ∧
    http1_checked_http1_meta_body_mode_typed m = 0 ∧
    http1_checked_http1_meta_content_length_typed m = 0 ∧
    http1_checked_http1_meta_status_or_mlen_typed m = 0 ∧
    http1_checked_http1_meta_target_start_typed m = 0 ∧
    http1_checked_http1_meta_target_end_typed m = 0 ∧
    http1_checked_http1_meta_body_start_typed m = 0 := by
  unfold http1_checked_meta_err_typed
  dsimp only
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · rw [(meta_write_slots mt hlen _ _ _ _ _ _ _ _).2.1]
  · rw [(meta_write_slots mt hlen _ _ _ _ _ _ _ _).2.2.1]
  · rw [(meta_write_slots mt hlen _ _ _ _ _ _ _ _).2.2.2.1]
  · rw [(meta_write_slots mt hlen _ _ _ _ _ _ _ _).2.2.2.2.1]
  · rw [(meta_write_slots mt hlen _ _ _ _ _ _ _ _).2.2.2.2.2.1]
  · rw [(meta_write_slots mt hlen _ _ _ _ _ _ _ _).2.2.2.2.2.2.1]
  · rw [(meta_write_slots mt hlen _ _ _ _ _ _ _ _).2.2.2.2.2.2.2.1]
  · rw [(meta_write_slots mt hlen _ _ _ _ _ _ _ _).2.2.2.2.2.2.2.2]

/-- Undersized metadata buffer (`len < 8`) fails closed with `-1` across all 3 `-into` validators. -/
theorem http1_meta_undersized_rejected (buf : List Int) (off n pos endp flags mxt mh mhb mb mc mtr : Int)
    (mt : List Int) (hsmall : aI64VecLenTyped mt < 8) :
    http1_checked_http1_meta_rc_typed
      (http1_checked_http1_validate_request_into_typed buf off n flags mxt mh mhb mb mt) = -1 ∧
    http1_checked_http1_meta_rc_typed
      (http1_checked_http1_validate_response_into_typed buf off n flags mh mhb mb mt) = -1 ∧
    http1_checked_http1_meta_rc_typed
      (http1_checked_http1_validate_chunked_into_typed buf pos endp flags mc mb mtr mt) = -1 := by
  refine ⟨?_, ?_, ?_⟩
  · unfold http1_checked_http1_validate_request_into_typed; dsimp only
    simp only [hsmall, ↓reduceDIte]; rw [meta_err_rc]; simp only [hsmall, ↓reduceIte]
  · unfold http1_checked_http1_validate_response_into_typed; dsimp only
    simp only [hsmall, ↓reduceDIte]; rw [meta_err_rc]; simp only [hsmall, ↓reduceIte]
  · unfold http1_checked_http1_validate_chunked_into_typed; dsimp only
    simp only [hsmall, ↓reduceDIte]; rw [meta_err_rc]; simp only [hsmall, ↓reduceIte]

/-! ## Section 3: Exact Negative Return Codes (`-1` .. `-15`) & Wrapper Propagation -/

/-- Convenience wrappers have 100% definitional parity with `-into`, and `-checked` wrappers
    propagate exact `Ok rc` (`rc ≥ 0`) vs `Err msg` (`rc < 0`) cleanly. -/
theorem http1_wrapper_parity_and_propagation (buf : List Int) (off n pos endp flags mxt mh mhb mb mc mtr : Int) :
    http1_checked_http1_validate_request_typed buf off n flags mxt mh mhb mb =
      http1_checked_http1_meta_rc_typed
        (http1_checked_http1_validate_request_into_typed buf off n flags mxt mh mhb mb
          http1_checked_http1_meta_new_typed) ∧
    http1_checked_http1_validate_response_typed buf off n flags mh mhb mb =
      http1_checked_http1_meta_rc_typed
        (http1_checked_http1_validate_response_into_typed buf off n flags mh mhb mb
          http1_checked_http1_meta_new_typed) ∧
    http1_checked_http1_validate_chunked_typed buf pos endp flags mc mb mtr =
      http1_checked_http1_meta_rc_typed
        (http1_checked_http1_validate_chunked_into_typed buf pos endp flags mc mb mtr
          http1_checked_http1_meta_new_typed) ∧
    (http1_checked_http1_validate_request_typed buf off n flags mxt mh mhb mb ≥ 0 →
      http1_checked_http1_validate_request_checked_typed buf off n flags mxt mh mhb mb =
        ResultResult.result_ok (http1_checked_http1_validate_request_typed buf off n flags mxt mh mhb mb)) ∧
    (http1_checked_http1_validate_request_typed buf off n flags mxt mh mhb mb < 0 →
      http1_checked_http1_validate_request_checked_typed buf off n flags mxt mh mhb mb =
        ResultResult.result_err (http1_checked_err_message_typed
          (http1_checked_http1_validate_request_typed buf off n flags mxt mh mhb mb))) ∧
    (http1_checked_http1_validate_response_typed buf off n flags mh mhb mb ≥ 0 →
      http1_checked_http1_validate_response_checked_typed buf off n flags mh mhb mb =
        ResultResult.result_ok (http1_checked_http1_validate_response_typed buf off n flags mh mhb mb)) ∧
    (http1_checked_http1_validate_response_typed buf off n flags mh mhb mb < 0 →
      http1_checked_http1_validate_response_checked_typed buf off n flags mh mhb mb =
        ResultResult.result_err (http1_checked_err_message_typed
          (http1_checked_http1_validate_response_typed buf off n flags mh mhb mb))) ∧
    (http1_checked_http1_validate_chunked_typed buf pos endp flags mc mb mtr ≥ 0 →
      http1_checked_http1_validate_chunked_checked_typed buf pos endp flags mc mb mtr =
        ResultResult.result_ok (http1_checked_http1_validate_chunked_typed buf pos endp flags mc mb mtr)) ∧
    (http1_checked_http1_validate_chunked_typed buf pos endp flags mc mb mtr < 0 →
      http1_checked_http1_validate_chunked_checked_typed buf pos endp flags mc mb mtr =
        ResultResult.result_err (http1_checked_err_message_typed
          (http1_checked_http1_validate_chunked_typed buf pos endp flags mc mb mtr))) := by
  refine ⟨rfl, rfl, rfl, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro h; unfold http1_checked_http1_validate_request_checked_typed; simp only [h, ↓reduceDIte]
  · intro h; unfold http1_checked_http1_validate_request_checked_typed
    simp only [show ¬ (http1_checked_http1_validate_request_typed buf off n flags mxt mh mhb mb ≥ 0) by omega, ↓reduceDIte]
  · intro h; unfold http1_checked_http1_validate_response_checked_typed; simp only [h, ↓reduceDIte]
  · intro h; unfold http1_checked_http1_validate_response_checked_typed
    simp only [show ¬ (http1_checked_http1_validate_response_typed buf off n flags mh mhb mb ≥ 0) by omega, ↓reduceDIte]
  · intro h; unfold http1_checked_http1_validate_chunked_checked_typed; simp only [h, ↓reduceDIte]
  · intro h; unfold http1_checked_http1_validate_chunked_checked_typed
    simp only [show ¬ (http1_checked_http1_validate_chunked_typed buf pos endp flags mc mb mtr ≥ 0) by omega, ↓reduceDIte]

private theorem http1_err_codes_1_to_5 :
    -- -1: invalid bounds / flags / config
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\n\r\n") 0 27 4 64 8 256 1024 = -1 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\n\r\n") 0 27 (-1) 64 8 256 1024 = -1 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\n\r\n") 0 27 0 0 8 256 1024 = -1 ∧
    http1_checked_http1_validate_response_typed (bytesOfStr "HTTP/1.1 200 OK\r\n\r\n") 0 19 0 (-1) 256 1024 = -1 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "0\r\n\r\n") 0 5 0 (-1) 1024 4 = -1 ∧
    -- -2: unexpected EOF
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\n") 0 25 0 64 8 256 1024 = -2 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "5\r\nhel") 0 6 0 64 1024 4 = -2 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "0\r\n") 0 3 0 64 1024 4 = -2 ∧
    -- -3: bare LF / bare CR
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\nHost: a\r\n\r\n") 0 26 0 64 8 256 1024 = -3 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\rHost: a\r\n\r\n") 0 26 0 64 8 256 1024 = -3 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "1\r\na\n0\r\n\r\n") 0 10 0 64 1024 4 = -3 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "1\r\na\r0\r\n\r\n") 0 10 0 64 1024 4 = -3 ∧
    -- -4: bad HTTP version (HTTP/1.0 without flag 1, HTTP/2.0)
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.0\r\nHost: a\r\n\r\n") 0 27 0 64 8 256 1024 = -4 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/2.0\r\nHost: a\r\n\r\n") 0 27 1 64 8 256 1024 = -4 ∧
    http1_checked_http1_validate_response_typed (bytesOfStr "HTTP/1.0 200 OK\r\n\r\n") 0 19 0 8 256 1024 = -4 ∧
    -- -5: invalid start-line (method / target / status 100..599 / reason-phrase)
    http1_checked_http1_validate_request_typed (bytesOfStr " / HTTP/1.1\r\nHost: a\r\n\r\n") 0 24 0 64 8 256 1024 = -5 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET /abcdef HTTP/1.1\r\nHost: a\r\n\r\n") 0 33 0 4 8 256 1024 = -5 ∧
    http1_checked_http1_validate_response_typed (bytesOfStr "HTTP/1.1 099 Bad\r\n\r\n") 0 20 0 8 256 1024 = -5 ∧
    http1_checked_http1_validate_response_typed (bytesOfStr "HTTP/1.1 600 Bad\r\n\r\n") 0 20 0 8 256 1024 = -5 := by
  repeat' constructor
  all_goals simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
    aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped, http1_checked_meta_write_typed,
    http1_checked_validate_http_version_typed, http1_checked_match_cl_name_p_typed,
    http1_checked_match_te_name_p_typed, http1_checked_match_chunked_val_p_typed,
    http1_checked_host_reg_char_p_typed, http1_checked_parse_port_loop_typed,
    http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed, http1_checked_find_rb_loop_typed, http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed, http1_checked_ipv6_step_typed, http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed, http1_checked_last_label_start_loop_typed, http1_checked_label_is_numeric_p_typed, http1_checked_host_last_label_numeric_p_typed, http1_checked_scan_reg_host_loop_typed,
    http1_checked_validate_host_val_p_typed,
    http1_checked_find_crlf_loop_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
    http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed, http1_checked_scan_method_loop_typed,
    http1_checked_scan_target_loop_typed, http1_checked_scan_hdr_colon_loop_typed, http1_checked_scan_hdr_colon_typed,
    http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed, http1_checked_trim_ows_right_loop_typed,
    http1_checked_trim_ows_right_typed, http1_checked_parse_cl_loop_typed, http1_checked_validate_field_line_typed,
    http1_checked_validate_headers_loop_typed, http1_checked_scan_chunk_hex_end_typed,
    http1_checked_parse_chunk_hex_loop_typed, http1_checked_scan_tchar_end_loop_typed,
    http1_checked_scan_qstr_end_loop_typed, http1_checked_scan_one_chunk_ext_typed,
    http1_checked_validate_chunk_ext_loop_typed, http1_checked_parse_chunk_size_typed,
    http1_checked_validate_trailers_loop_typed, http1_checked_validate_chunked_loop_typed,
    http1_checked_validate_status_line_typed, http1_checked_http1_validate_request_into_typed,
    http1_checked_http1_validate_response_into_typed, http1_checked_http1_validate_chunked_into_typed]

private theorem http1_err_codes_6_to_10 :
    -- -6: whitespace before colon / empty name / obs-text without flag 2
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost : a\r\n\r\n") 0 28 0 64 8 256 1024 = -6 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\n: a\r\nHost: a\r\n\r\n") 0 32 0 64 8 256 1024 = -6 ∧
    http1_checked_http1_validate_request_typed
      (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\nX: " ++ [128, 13, 10, 13, 10]) 0 33 0 64 8 256 1024 = -6 ∧
    -- -7: obs-fold (leading SP or HTAB)
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\n b: 1\r\n\r\n") 0 34 0 64 8 256 1024 = -7 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\n\tb: 1\r\n\r\n") 0 34 0 64 8 256 1024 = -7 ∧
    -- -8: invalid / overflowing Content-Length
    http1_checked_http1_validate_request_typed (bytesOfStr "POST / HTTP/1.1\r\nHost: a\r\nContent-Length: +5\r\n\r\n") 0 48 0 64 8 256 1024 = -8 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "POST / HTTP/1.1\r\nHost: a\r\nContent-Length: 99\r\n\r\n") 0 48 0 64 8 256 50 = -8 ∧
    -- -9: duplicate Content-Length
    http1_checked_http1_validate_request_typed
      (bytesOfStr "POST / HTTP/1.1\r\nHost: a\r\nContent-Length: 5\r\nContent-Length: 5\r\n\r\n") 0 66 0 64 8 256 1024 = -9 ∧
    -- -10: invalid or duplicate Transfer-Encoding
    http1_checked_http1_validate_request_typed
      (bytesOfStr "POST / HTTP/1.1\r\nHost: a\r\nTransfer-Encoding: gzip\r\n\r\n") 0 53 0 64 8 256 1024 = -10 ∧
    http1_checked_http1_validate_request_typed
      (bytesOfStr "POST / HTTP/1.1\r\nHost: a\r\nTransfer-Encoding: chunked\r\nTransfer-Encoding: chunked\r\n\r\n") 0 84 0 64 8 256 1024 = -10 := by
  repeat' constructor
  all_goals simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
    aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped, http1_checked_meta_write_typed,
    http1_checked_validate_http_version_typed, http1_checked_match_cl_name_p_typed,
    http1_checked_match_te_name_p_typed, http1_checked_match_chunked_val_p_typed,
    http1_checked_host_reg_char_p_typed, http1_checked_parse_port_loop_typed,
    http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed, http1_checked_find_rb_loop_typed, http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed, http1_checked_ipv6_step_typed, http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed, http1_checked_last_label_start_loop_typed, http1_checked_label_is_numeric_p_typed, http1_checked_host_last_label_numeric_p_typed, http1_checked_scan_reg_host_loop_typed,
    http1_checked_validate_host_val_p_typed,
    http1_checked_find_crlf_loop_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
    http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed, http1_checked_scan_method_loop_typed,
    http1_checked_scan_target_loop_typed, http1_checked_scan_hdr_colon_loop_typed, http1_checked_scan_hdr_colon_typed,
    http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed, http1_checked_trim_ows_right_loop_typed,
    http1_checked_trim_ows_right_typed, http1_checked_parse_cl_loop_typed, http1_checked_validate_field_line_typed,
    http1_checked_validate_headers_loop_typed, http1_checked_validate_status_line_typed,
    http1_checked_http1_validate_request_into_typed]

private theorem http1_err_codes_11_to_15 :
    -- -11: CL + TE smuggling
    http1_checked_http1_validate_request_typed
      (bytesOfStr "POST / HTTP/1.1\r\nHost: a\r\nContent-Length: 5\r\nTransfer-Encoding: chunked\r\n\r\n") 0 75 0 64 8 256 1024 = -11 ∧
    http1_checked_http1_validate_request_typed
      (bytesOfStr "POST / HTTP/1.1\r\nHost: a\r\ntRaNsFeR-eNcOdInG: chunked\r\ncOnTeNt-LeNgTh: 5\r\n\r\n") 0 75 0 64 8 256 1024 = -11 ∧
    -- -12: missing / duplicate / empty Host on HTTP/1.1 request
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\n\r\n") 0 18 0 64 8 256 1024 = -12 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\nHost: b\r\n\r\n") 0 36 0 64 8 256 1024 = -12 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost:  \r\n\r\n") 0 27 0 64 8 256 1024 = -12 ∧
    -- -13: max-headers / max-head-bytes / max-trailers caps
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\nX: 1\r\n\r\n") 0 33 0 64 1 256 1024 = -13 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\n\r\n") 0 27 0 64 8 20 1024 = -13 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "0\r\nX: 1\r\n\r\n") 0 11 0 64 1024 0 = -13 ∧
    -- -14: bad chunked framing / overflow / chunk-ext
    http1_checked_http1_validate_chunked_typed (bytesOfStr "G\r\n\r\n") 0 5 0 64 1024 4 = -14 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr ";ext=1\r\n\r\n") 0 10 0 64 1024 4 = -14 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "5 \r\nhello\r\n0\r\n\r\n") 0 16 0 64 1024 4 = -14 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "1\r\naXX0\r\n\r\n") 0 11 0 64 1024 4 = -14 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "5\r\nhello\r\n0\r\n\r\n") 0 15 0 4 1024 4 = -14 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "5\r\nhello\r\n0\r\n\r\n") 0 15 0 64 4 4 = -14 ∧
    -- -15: forbidden CL / TE / Host in chunked trailers
    http1_checked_http1_validate_chunked_typed (bytesOfStr "0\r\nContent-Length: 0\r\n\r\n") 0 24 0 64 1024 4 = -15 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "0\r\nTransfer-Encoding: chunked\r\n\r\n") 0 33 0 64 1024 4 = -15 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "0\r\nHost: evil\r\n\r\n") 0 17 0 64 1024 4 = -15 := by
  repeat' constructor
  all_goals simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
    aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped, http1_checked_meta_write_typed,
    http1_checked_validate_http_version_typed, http1_checked_match_cl_name_p_typed,
    http1_checked_match_te_name_p_typed, http1_checked_match_chunked_val_p_typed,
    http1_checked_host_reg_char_p_typed, http1_checked_parse_port_loop_typed,
    http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed, http1_checked_find_rb_loop_typed, http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed, http1_checked_ipv6_step_typed, http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed, http1_checked_last_label_start_loop_typed, http1_checked_label_is_numeric_p_typed, http1_checked_host_last_label_numeric_p_typed, http1_checked_scan_reg_host_loop_typed,
    http1_checked_validate_host_val_p_typed,
    http1_checked_find_crlf_loop_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
    http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed, http1_checked_scan_method_loop_typed,
    http1_checked_scan_target_loop_typed, http1_checked_scan_hdr_colon_loop_typed, http1_checked_scan_hdr_colon_typed,
    http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed, http1_checked_trim_ows_right_loop_typed,
    http1_checked_trim_ows_right_typed, http1_checked_parse_cl_loop_typed, http1_checked_validate_field_line_typed,
    http1_checked_validate_headers_loop_typed, http1_checked_scan_chunk_hex_end_typed,
    http1_checked_parse_chunk_hex_loop_typed, http1_checked_scan_tchar_end_loop_typed,
    http1_checked_scan_qstr_end_loop_typed, http1_checked_scan_one_chunk_ext_typed,
    http1_checked_validate_chunk_ext_loop_typed, http1_checked_parse_chunk_size_typed,
    http1_checked_validate_trailers_loop_typed, http1_checked_validate_chunked_loop_typed,
    http1_checked_validate_status_line_typed, http1_checked_http1_validate_request_into_typed,
    http1_checked_http1_validate_chunked_into_typed]

/-- Every negative error code `-1` through `-15` is pinned to exact RFC 9110/9112 failure cases. -/
theorem http1_all_15_error_codes_exact :
    -- -1: invalid bounds / flags / config
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\n\r\n") 0 27 4 64 8 256 1024 = -1 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\n\r\n") 0 27 (-1) 64 8 256 1024 = -1 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\n\r\n") 0 27 0 0 8 256 1024 = -1 ∧
    http1_checked_http1_validate_response_typed (bytesOfStr "HTTP/1.1 200 OK\r\n\r\n") 0 19 0 (-1) 256 1024 = -1 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "0\r\n\r\n") 0 5 0 (-1) 1024 4 = -1 ∧
    -- -2: unexpected EOF
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\n") 0 25 0 64 8 256 1024 = -2 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "5\r\nhel") 0 6 0 64 1024 4 = -2 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "0\r\n") 0 3 0 64 1024 4 = -2 ∧
    -- -3: bare LF / bare CR
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\nHost: a\r\n\r\n") 0 26 0 64 8 256 1024 = -3 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\rHost: a\r\n\r\n") 0 26 0 64 8 256 1024 = -3 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "1\r\na\n0\r\n\r\n") 0 10 0 64 1024 4 = -3 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "1\r\na\r0\r\n\r\n") 0 10 0 64 1024 4 = -3 ∧
    -- -4: bad HTTP version (HTTP/1.0 without flag 1, HTTP/2.0)
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.0\r\nHost: a\r\n\r\n") 0 27 0 64 8 256 1024 = -4 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/2.0\r\nHost: a\r\n\r\n") 0 27 1 64 8 256 1024 = -4 ∧
    http1_checked_http1_validate_response_typed (bytesOfStr "HTTP/1.0 200 OK\r\n\r\n") 0 19 0 8 256 1024 = -4 ∧
    -- -5: invalid start-line (method / target / status 100..599 / reason-phrase)
    http1_checked_http1_validate_request_typed (bytesOfStr " / HTTP/1.1\r\nHost: a\r\n\r\n") 0 24 0 64 8 256 1024 = -5 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET /abcdef HTTP/1.1\r\nHost: a\r\n\r\n") 0 33 0 4 8 256 1024 = -5 ∧
    http1_checked_http1_validate_response_typed (bytesOfStr "HTTP/1.1 099 Bad\r\n\r\n") 0 20 0 8 256 1024 = -5 ∧
    http1_checked_http1_validate_response_typed (bytesOfStr "HTTP/1.1 600 Bad\r\n\r\n") 0 20 0 8 256 1024 = -5 ∧
    -- -6: whitespace before colon / empty name / obs-text without flag 2
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost : a\r\n\r\n") 0 28 0 64 8 256 1024 = -6 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\n: a\r\nHost: a\r\n\r\n") 0 32 0 64 8 256 1024 = -6 ∧
    http1_checked_http1_validate_request_typed
      (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\nX: " ++ [128, 13, 10, 13, 10]) 0 33 0 64 8 256 1024 = -6 ∧
    -- -7: obs-fold (leading SP or HTAB)
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\n b: 1\r\n\r\n") 0 34 0 64 8 256 1024 = -7 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\n\tb: 1\r\n\r\n") 0 34 0 64 8 256 1024 = -7 ∧
    -- -8: invalid / overflowing Content-Length
    http1_checked_http1_validate_request_typed (bytesOfStr "POST / HTTP/1.1\r\nHost: a\r\nContent-Length: +5\r\n\r\n") 0 48 0 64 8 256 1024 = -8 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "POST / HTTP/1.1\r\nHost: a\r\nContent-Length: 99\r\n\r\n") 0 48 0 64 8 256 50 = -8 ∧
    -- -9: duplicate Content-Length
    http1_checked_http1_validate_request_typed
      (bytesOfStr "POST / HTTP/1.1\r\nHost: a\r\nContent-Length: 5\r\nContent-Length: 5\r\n\r\n") 0 66 0 64 8 256 1024 = -9 ∧
    -- -10: invalid or duplicate Transfer-Encoding
    http1_checked_http1_validate_request_typed
      (bytesOfStr "POST / HTTP/1.1\r\nHost: a\r\nTransfer-Encoding: gzip\r\n\r\n") 0 53 0 64 8 256 1024 = -10 ∧
    http1_checked_http1_validate_request_typed
      (bytesOfStr "POST / HTTP/1.1\r\nHost: a\r\nTransfer-Encoding: chunked\r\nTransfer-Encoding: chunked\r\n\r\n") 0 84 0 64 8 256 1024 = -10 ∧
    -- -11: CL + TE smuggling
    http1_checked_http1_validate_request_typed
      (bytesOfStr "POST / HTTP/1.1\r\nHost: a\r\nContent-Length: 5\r\nTransfer-Encoding: chunked\r\n\r\n") 0 75 0 64 8 256 1024 = -11 ∧
    http1_checked_http1_validate_request_typed
      (bytesOfStr "POST / HTTP/1.1\r\nHost: a\r\ntRaNsFeR-eNcOdInG: chunked\r\ncOnTeNt-LeNgTh: 5\r\n\r\n") 0 75 0 64 8 256 1024 = -11 ∧
    -- -12: missing / duplicate / empty Host on HTTP/1.1 request
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\n\r\n") 0 18 0 64 8 256 1024 = -12 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\nHost: b\r\n\r\n") 0 36 0 64 8 256 1024 = -12 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost:  \r\n\r\n") 0 27 0 64 8 256 1024 = -12 ∧
    -- -13: max-headers / max-head-bytes / max-trailers caps
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\nX: 1\r\n\r\n") 0 33 0 64 1 256 1024 = -13 ∧
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\n\r\n") 0 27 0 64 8 20 1024 = -13 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "0\r\nX: 1\r\n\r\n") 0 11 0 64 1024 0 = -13 ∧
    -- -14: bad chunked framing / overflow / chunk-ext
    http1_checked_http1_validate_chunked_typed (bytesOfStr "G\r\n\r\n") 0 5 0 64 1024 4 = -14 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr ";ext=1\r\n\r\n") 0 10 0 64 1024 4 = -14 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "5 \r\nhello\r\n0\r\n\r\n") 0 16 0 64 1024 4 = -14 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "1\r\naXX0\r\n\r\n") 0 11 0 64 1024 4 = -14 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "5\r\nhello\r\n0\r\n\r\n") 0 15 0 4 1024 4 = -14 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "5\r\nhello\r\n0\r\n\r\n") 0 15 0 64 4 4 = -14 ∧
    -- -15: forbidden CL / TE / Host in chunked trailers
    http1_checked_http1_validate_chunked_typed (bytesOfStr "0\r\nContent-Length: 0\r\n\r\n") 0 24 0 64 1024 4 = -15 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "0\r\nTransfer-Encoding: chunked\r\n\r\n") 0 33 0 64 1024 4 = -15 ∧
    http1_checked_http1_validate_chunked_typed (bytesOfStr "0\r\nHost: evil\r\n\r\n") 0 17 0 64 1024 4 = -15 := by
  have ⟨a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19⟩ := http1_err_codes_1_to_5
  have ⟨b1, b2, b3, b4, b5, b6, b7, b8, b9, b10⟩ := http1_err_codes_6_to_10
  have ⟨c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12, c13, c14, c15, c16, c17⟩ := http1_err_codes_11_to_15
  exact ⟨a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15, a16, a17, a18, a19,
         b1, b2, b3, b4, b5, b6, b7, b8, b9, b10,
         c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12, c13, c14, c15, c16, c17⟩

/-! ## Section 4: Universal Anti-Request-Smuggling Impossibility Theorems -/

/-- Universal CL + TE Smuggling Impossibility: for ANY valid header line in ANY buffer, ANY case,
    ANY value, ANY flags/caps: a `Content-Length` after `Transfer-Encoding` ALWAYS returns `-11`,
    and a `Transfer-Encoding` after `Content-Length` ALWAYS returns `-11` (when `ver ≠ 10`; on
    HTTP/1.0 `ver = 10`, `Transfer-Encoding` is unconditionally rejected with `-10`). -/
theorem http1_cl_te_smuggling_impossible (buf : List Int) (pos cr ver status maxBody hostCnt : Int)
    (isReq allowObs : Bool)
    (hcolon : 0 ≤ http1_checked_scan_hdr_colon_typed buf pos cr ∧
              http1_checked_scan_hdr_colon_typed buf pos cr < cr)
    (hfval : http1_checked_all_fval_p_typed buf
               (http1_checked_scan_hdr_colon_typed buf pos cr + 1) cr allowObs = true) :
    (∀ hasCl, http1_checked_classify_hdr_name_typed buf pos
        (http1_checked_scan_hdr_colon_typed buf pos cr) = 1 →
      http1_checked_validate_field_line_typed buf pos cr false isReq ver status allowObs maxBody
        hasCl true hostCnt = -11) ∧
    (∀ hasTe, ver ≠ 10 → http1_checked_classify_hdr_name_typed buf pos
        (http1_checked_scan_hdr_colon_typed buf pos cr) = 2 →
      http1_checked_validate_field_line_typed buf pos cr false isReq ver status allowObs maxBody
        true hasTe hostCnt = -11) := by
  constructor
  · intro hasCl hkind
    unfold http1_checked_validate_field_line_typed
    simp only [show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr < 0) by omega,
               show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr ≥ cr) by omega,
               hfval, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, hkind,
               show ¬ ((1 : Int) = 0) by omega]
  · intro hasTe hver hkind
    unfold http1_checked_validate_field_line_typed
    simp only [show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr < 0) by omega,
               show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr ≥ cr) by omega,
               hfval, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, hkind, hver,
               show ¬ ((2 : Int) = 0) by omega, show ¬ ((2 : Int) = 1) by omega]

/-- Universal Duplicate `Content-Length` Impossibility: a second `Content-Length` header ALWAYS
    returns `-9` (when `hasTe = false`; when `hasTe = true`, returns `-11`). -/
theorem http1_duplicate_cl_impossible (buf : List Int) (pos cr ver status maxBody hostCnt : Int)
    (isReq allowObs : Bool)
    (hcolon : 0 ≤ http1_checked_scan_hdr_colon_typed buf pos cr ∧
              http1_checked_scan_hdr_colon_typed buf pos cr < cr)
    (hfval : http1_checked_all_fval_p_typed buf
               (http1_checked_scan_hdr_colon_typed buf pos cr + 1) cr allowObs = true)
    (hkind : http1_checked_classify_hdr_name_typed buf pos
               (http1_checked_scan_hdr_colon_typed buf pos cr) = 1) :
    http1_checked_validate_field_line_typed buf pos cr false isReq ver status allowObs maxBody
      true false hostCnt = -9 := by
  unfold http1_checked_validate_field_line_typed
  simp only [show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr < 0) by omega,
             show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr ≥ cr) by omega,
             hfval, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, hkind,
             show ¬ ((1 : Int) = 0) by omega]

/-- Universal `obs-fold` Impossibility: any non-empty header or trailer line beginning with
    SP (`0x20`) or HTAB (`0x09`) ALWAYS fails closed with `-7`. -/
theorem http1_obs_fold_impossible (buf : List Int) (pos scanEnd endp ver maxHdrs maxBody
    hdrCnt clVal hostCnt s4 s5 s6 rem : Int) (capped isReq allowObs hasCl hasTe : Bool)
    (mt : List Int) (hrem : 1 ≤ rem) (hlen : 8 ≤ aI64VecLenTyped mt)
    (hcr : pos < http1_checked_find_crlf_typed buf pos scanEnd endp capped)
    (hpos0 : 0 ≤ pos)
    (hows : http1_checked_get_u8_typed buf pos = 32 ∨ http1_checked_get_u8_typed buf pos = 9) :
    http1_checked_http1_meta_rc_typed
      (http1_checked_validate_headers_loop_typed buf pos scanEnd endp capped isReq ver allowObs
        maxHdrs maxBody hdrCnt hasCl clVal hasTe hostCnt s4 s5 s6 rem mt (by omega)) = -7 := by
  unfold http1_checked_validate_headers_loop_typed
  have h1 : ¬ (rem ≤ 0) := by omega
  have h2 : ¬ (http1_checked_find_crlf_typed buf pos scanEnd endp capped < 0) := by omega
  have h3 : ¬ (http1_checked_find_crlf_typed buf pos scanEnd endp capped < pos) := by omega
  have h4 : ¬ (http1_checked_find_crlf_typed buf pos scanEnd endp capped = pos) := by omega
  have h5 : http1_checked_ows_p_typed (http1_checked_get_u8_typed buf pos) = true := by
    unfold http1_checked_ows_p_typed
    rcases hows with h | h <;> simp only [h, decide_true, decide_false, Bool.true_or, Bool.or_true]
  simp only [h1, h2, h3, h4, h5, ↓reduceDIte]
  rw [meta_err_rc]; simp only [show ¬ (aI64VecLenTyped mt < 8) by omega, ↓reduceIte]

/-- Universal Bare CR / Bare LF & Streaming Trailing-CR Distinction: `find-crlf-loop` ALWAYS
    returns `-3` upon encountering a bare `\n` (`10`) OR a `\r` (`13`) followed by a non-`\n`
    byte `< end`, and returns `-2` (incomplete EOF) when `\r` sits at `i + 1 ≥ end`. -/
theorem http1_bare_crlf_impossible (buf : List Int) (i scanEnd endp rem : Int) (capped : Bool)
    (hrem : 1 ≤ rem) (hlt : i < scanEnd) :
    (http1_checked_get_u8_typed buf i = 10 →
      http1_checked_find_crlf_loop_typed buf i scanEnd endp capped rem (by omega) = -3) ∧
    (http1_checked_get_u8_typed buf i = 13 →
      i + 1 < endp → http1_checked_get_u8_typed buf (i + 1) ≠ 10 →
      http1_checked_find_crlf_loop_typed buf i scanEnd endp capped rem (by omega) = -3) ∧
    (http1_checked_get_u8_typed buf i = 13 →
      endp ≤ i + 1 →
      http1_checked_find_crlf_loop_typed buf i scanEnd endp capped rem (by omega) = -2) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hlf
    unfold http1_checked_find_crlf_loop_typed
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (i ≥ scanEnd) by omega, hlf, ↓reduceDIte]
  · intro hcr hlt' hne
    unfold http1_checked_find_crlf_loop_typed
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (i ≥ scanEnd) by omega, hcr,
               show ¬ ((13 : Int) = 10) by omega, show ¬ (i + 1 ≥ endp) by omega,
               hne, ↓reduceDIte]
  · intro hcr heof
    unfold http1_checked_find_crlf_loop_typed
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (i ≥ scanEnd) by omega, hcr,
               show ¬ ((13 : Int) = 10) by omega, show (i + 1 ≥ endp) by omega, ↓reduceDIte]

/-- Universal Whitespace-Before-Colon Impossibility: `scan-hdr-colon-loop` ALWAYS returns `-6`
    on SP (`32`) or HTAB (`9`) before `:`, defeating `Host : evil` request smuggling. -/
theorem http1_ws_before_colon_impossible (buf : List Int) (pos i cr rem : Int)
    (hrem : 1 ≤ rem) (hlt : i < cr)
    (hws : http1_checked_get_u8_typed buf i = 32 ∨ http1_checked_get_u8_typed buf i = 9) :
    http1_checked_scan_hdr_colon_loop_typed buf pos i cr rem (by omega) = -6 := by
  unfold http1_checked_scan_hdr_colon_loop_typed
  have h1 : ¬ (rem ≤ 0) := by omega
  have h2 : ¬ (i ≥ cr) := by omega
  rcases hws with hb | hb
  · simp only [h1, h2, hb, show ¬ ((32 : Int) = 58) by omega,
               show http1_checked_http1_tchar_p_typed 32 = false by decide,
               Bool.not_false, ↓reduceDIte]
  · simp only [h1, h2, hb, show ¬ ((9 : Int) = 58) by omega,
               show http1_checked_http1_tchar_p_typed 9 = false by decide,
               Bool.not_false, ↓reduceDIte]

/-- Universal HTTP/1.1 Mandatory Single `Host` Invariant:
    (a) At end-of-headers (`cr = pos`) on an HTTP/1.1 request, `hostCnt ≠ 1` ALWAYS returns `-12`;
    (b) On a `Host` header line of an HTTP/1.1 request, duplicate `Host` (`hostCnt ≥ 1`) OR
        empty/invalid OWS-trimmed `Host` value ALWAYS returns `-12`. -/
theorem http1_http11_host_invariant (buf : List Int) (pos scanEnd endp maxHdrs maxBody
    hdrCnt clVal hostCnt s4 s5 s6 rem : Int) (capped allowObs hasCl hasTe : Bool)
    (mt : List Int) :
    ((hrem : 1 ≤ rem) → 8 ≤ aI64VecLenTyped mt →
      http1_checked_find_crlf_typed buf pos scanEnd endp capped = pos →
      0 ≤ pos → hostCnt ≠ 1 →
      http1_checked_http1_meta_rc_typed
        (http1_checked_validate_headers_loop_typed buf pos scanEnd endp capped true 11 allowObs
          maxHdrs maxBody hdrCnt hasCl clVal hasTe hostCnt s4 s5 s6 rem mt (by omega)) = -12) ∧
    (∀ cr status, 0 ≤ http1_checked_scan_hdr_colon_typed buf pos cr →
      http1_checked_scan_hdr_colon_typed buf pos cr < cr →
      http1_checked_all_fval_p_typed buf
        (http1_checked_scan_hdr_colon_typed buf pos cr + 1) cr allowObs = true →
      http1_checked_classify_hdr_name_typed buf pos
        (http1_checked_scan_hdr_colon_typed buf pos cr) = 3 →
      (hostCnt ≥ 1 ∨
        http1_checked_trim_ows_left_typed buf (http1_checked_scan_hdr_colon_typed buf pos cr + 1) cr ≥
        http1_checked_trim_ows_right_typed buf
          (http1_checked_trim_ows_left_typed buf (http1_checked_scan_hdr_colon_typed buf pos cr + 1) cr) cr) →
      http1_checked_validate_field_line_typed buf pos cr false true 11 status allowObs maxBody
        hasCl hasTe hostCnt = -12) := by
  constructor
  · intro hrem hlen hcr hpos0 hne
    unfold http1_checked_validate_headers_loop_typed
    simp only [show ¬ (rem ≤ 0) by omega, hcr, show ¬ (pos < 0) by omega,
               show ¬ (pos < pos) by omega, decide_true, Bool.true_and,
               decide_eq_false hne, Bool.not_false, ↓reduceDIte]
    rw [meta_err_rc]; simp only [show ¬ (aI64VecLenTyped mt < 8) by omega, ↓reduceIte]
  · intro cr status hc0 hc1 hfval hkind hbad
    unfold http1_checked_validate_field_line_typed
    simp only [show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr < 0) by omega,
               show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr ≥ cr) by omega,
               hfval, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, hkind,
               show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 1) by omega,
               show ¬ ((3 : Int) = 2) by omega]
    rcases hbad with h1 | h2
    · simp only [h1, ↓reduceDIte]
    · by_cases hhc : hostCnt ≥ 1
      · simp only [hhc, ↓reduceDIte]
      · have hinv : http1_checked_validate_host_val_p_typed buf
            (http1_checked_trim_ows_left_typed buf (http1_checked_scan_hdr_colon_typed buf pos cr + 1) cr)
            (http1_checked_trim_ows_right_typed buf
              (http1_checked_trim_ows_left_typed buf (http1_checked_scan_hdr_colon_typed buf pos cr + 1) cr) cr) = false := by
          unfold http1_checked_validate_host_val_p_typed; simp only [h2, ↓reduceDIte]
        simp only [hhc, hinv, Bool.not_false, ↓reduceDIte]

/-- Universal Forbidden Chunk Trailer Impossibility: ANY `Content-Length` (`1`),
    `Transfer-Encoding` (`2`), or `Host` (`3`) field inside a chunked trailer (`isTrailer = true`)
    ALWAYS fails closed with `-15`. -/
theorem http1_forbidden_chunk_trailer_impossible (buf : List Int) (pos cr ver status maxBody hostCnt : Int)
    (isReq allowObs hasCl hasTe : Bool)
    (hcolon : 0 ≤ http1_checked_scan_hdr_colon_typed buf pos cr ∧
              http1_checked_scan_hdr_colon_typed buf pos cr < cr)
    (hfval : http1_checked_all_fval_p_typed buf
               (http1_checked_scan_hdr_colon_typed buf pos cr + 1) cr allowObs = true)
    (hforb : http1_checked_classify_hdr_name_typed buf pos
               (http1_checked_scan_hdr_colon_typed buf pos cr) ≠ 0) :
    http1_checked_validate_field_line_typed buf pos cr true isReq ver status allowObs maxBody
      hasCl hasTe hostCnt = -15 := by
  unfold http1_checked_validate_field_line_typed
  simp only [show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr < 0) by omega,
             show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr ≥ cr) by omega,
             hfval, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, hforb]

/-- Case-insensitive classification exactness for `Host`, `Content-Length`, `Transfer-Encoding`,
    and `"chunked"` across arbitrary ASCII casing. -/
theorem http1_case_insensitive_classification_exact :
    http1_checked_classify_hdr_name_typed (bytesOfStr "Host") 0 4 = 3 ∧
    http1_checked_classify_hdr_name_typed (bytesOfStr "hOsT") 0 4 = 3 ∧
    http1_checked_classify_hdr_name_typed (bytesOfStr "Content-Length") 0 14 = 1 ∧
    http1_checked_classify_hdr_name_typed (bytesOfStr "cOnTeNt-LeNgTh") 0 14 = 1 ∧
    http1_checked_classify_hdr_name_typed (bytesOfStr "Transfer-Encoding") 0 17 = 2 ∧
    http1_checked_classify_hdr_name_typed (bytesOfStr "tRaNsFeR-eNcOdInG") 0 17 = 2 ∧
    http1_checked_classify_hdr_name_typed (bytesOfStr "X-Custom-Header") 0 15 = 0 ∧
    http1_checked_match_chunked_val_p_typed (bytesOfStr "ChUnKeD") 0 7 = true ∧
    http1_checked_match_chunked_val_p_typed (bytesOfStr "gzip") 0 4 = false := by
  decide

/-! ## Section 5: Concrete End-to-End Message Witnesses & Cap Monotonicity -/

/-- Concrete end-to-end validation & full 8-slot metadata witnesses for valid HTTP/1.1 GET,
    POST+CL, POST+chunked, HTTP/1.0 (flag 1), HTTP/1.1 200 OK response, and multi-chunk+trailer body. -/
theorem http1_end_to_end_valid_messages :
    -- 1. HTTP/1.1 GET request
    (let b := bytesOfStr "GET /index.html HTTP/1.1\r\nHost: example.com\r\n\r\n"
     let m := http1_checked_http1_validate_request_into_typed b 0 47 0 128 8 256 1024 http1_checked_http1_meta_new_typed
     http1_checked_http1_meta_rc_typed m = 47 ∧
     http1_checked_http1_meta_hdr_count_typed m = 1 ∧
     http1_checked_http1_meta_body_mode_typed m = 0 ∧
     http1_checked_http1_meta_content_length_typed m = 0 ∧
     http1_checked_http1_meta_status_or_mlen_typed m = 3 ∧
     http1_checked_http1_meta_target_start_typed m = 4 ∧
     http1_checked_http1_meta_target_end_typed m = 15 ∧
     http1_checked_http1_meta_body_start_typed m = 47) ∧
    -- 2. HTTP/1.1 POST + Content-Length request
    (let b := bytesOfStr "POST /u HTTP/1.1\r\nHost: a\r\nContent-Length: 42\r\n\r\n"
     let m := http1_checked_http1_validate_request_into_typed b 0 49 0 128 8 256 1024 http1_checked_http1_meta_new_typed
     http1_checked_http1_meta_rc_typed m = 49 ∧
     http1_checked_http1_meta_hdr_count_typed m = 2 ∧
     http1_checked_http1_meta_body_mode_typed m = 1 ∧
     http1_checked_http1_meta_content_length_typed m = 42 ∧
     http1_checked_http1_meta_status_or_mlen_typed m = 4) ∧
    -- 3. HTTP/1.1 POST + Transfer-Encoding: chunked request
    (let b := bytesOfStr "POST /s HTTP/1.1\r\nHost: a\r\nTransfer-Encoding: ChUnKeD\r\n\r\n"
     let m := http1_checked_http1_validate_request_into_typed b 0 57 0 128 8 256 1024 http1_checked_http1_meta_new_typed
     http1_checked_http1_meta_rc_typed m = 57 ∧
     http1_checked_http1_meta_hdr_count_typed m = 2 ∧
     http1_checked_http1_meta_body_mode_typed m = 2 ∧
     http1_checked_http1_meta_content_length_typed m = 0) ∧
    -- 4. HTTP/1.0 request without Host accepted when FLAG-ALLOW-HTTP10 = 1
    http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.0\r\n\r\n") 0 18 1 64 8 256 1024 = 18 ∧
    -- 5. HTTP/1.1 200 OK response with Content-Length: 5
    (let b := bytesOfStr "HTTP/1.1 200 OK\r\nContent-Length: 5\r\n\r\nhello"
     let m := http1_checked_http1_validate_response_into_typed b 0 43 0 8 256 1024 http1_checked_http1_meta_new_typed
     http1_checked_http1_meta_rc_typed m = 38 ∧
     http1_checked_http1_meta_hdr_count_typed m = 1 ∧
     http1_checked_http1_meta_body_mode_typed m = 1 ∧
     http1_checked_http1_meta_content_length_typed m = 5 ∧
     http1_checked_http1_meta_status_or_mlen_typed m = 200 ∧
     http1_checked_http1_meta_body_start_typed m = 38) ∧
    -- 6. Multi-chunk + chunk-ext + valid trailer body
    (let b := bytesOfStr "5;ext=1\r\nhello\r\n6\r\n world\r\n0\r\nX-Hash: ab\r\n\r\n"
     let m := http1_checked_http1_validate_chunked_into_typed b 0 44 0 64 1024 4 http1_checked_http1_meta_new_typed
     http1_checked_http1_meta_rc_typed m = 44 ∧
     http1_checked_http1_meta_hdr_count_typed m = 1 ∧
     http1_checked_http1_meta_body_mode_typed m = 2 ∧
     http1_checked_http1_meta_content_length_typed m = 11 ∧
     http1_checked_http1_meta_status_or_mlen_typed m = 2) ∧
    -- 7. RFC 9112 Sec. 4 recipient leniency: 12-byte status-line without trailing SP
    (let b := bytesOfStr "HTTP/1.1 200\r\nContent-Length: 0\r\n\r\n"
     let m := http1_checked_http1_validate_response_into_typed
       b 0 35 0 8 256 1024 http1_checked_http1_meta_new_typed
     http1_checked_http1_meta_rc_typed m = 35 ∧
     http1_checked_http1_meta_hdr_count_typed m = 1 ∧
     http1_checked_http1_meta_body_mode_typed m = 1 ∧
     http1_checked_http1_meta_content_length_typed m = 0 ∧
     http1_checked_http1_meta_status_or_mlen_typed m = 200 ∧
     http1_checked_http1_meta_body_start_typed m = 35) ∧
    (let b := bytesOfStr "HTTP/1.1 204\r\n\r\n"
     let m := http1_checked_http1_validate_response_into_typed
       b 0 16 0 8 256 1024 http1_checked_http1_meta_new_typed
     http1_checked_http1_meta_rc_typed m = 16 ∧
     http1_checked_http1_meta_body_mode_typed m = 0 ∧
     http1_checked_http1_meta_status_or_mlen_typed m = 204) ∧
    http1_checked_http1_validate_response_typed
      (bytesOfStr "HTTP/1.0 200\r\n\r\n") 0 16 1 8 256 1024 = 16 := by
  simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
    aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped, http1_checked_meta_write_typed,
    http1_checked_validate_http_version_typed, http1_checked_match_cl_name_p_typed,
    http1_checked_match_te_name_p_typed, http1_checked_match_chunked_val_p_typed,
    http1_checked_host_reg_char_p_typed, http1_checked_parse_port_loop_typed,
    http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed, http1_checked_find_rb_loop_typed, http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed, http1_checked_ipv6_step_typed, http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed, http1_checked_last_label_start_loop_typed, http1_checked_label_is_numeric_p_typed, http1_checked_host_last_label_numeric_p_typed, http1_checked_scan_reg_host_loop_typed,
    http1_checked_validate_host_val_p_typed,
    http1_checked_find_crlf_loop_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
    http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed, http1_checked_scan_method_loop_typed,
    http1_checked_scan_target_loop_typed, http1_checked_scan_hdr_colon_loop_typed, http1_checked_scan_hdr_colon_typed,
    http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed, http1_checked_trim_ows_right_loop_typed,
    http1_checked_trim_ows_right_typed, http1_checked_parse_cl_loop_typed, http1_checked_validate_field_line_typed,
    http1_checked_validate_headers_loop_typed, http1_checked_scan_chunk_hex_end_typed,
    http1_checked_parse_chunk_hex_loop_typed, http1_checked_scan_tchar_end_loop_typed,
    http1_checked_scan_qstr_end_loop_typed, http1_checked_scan_one_chunk_ext_typed,
    http1_checked_validate_chunk_ext_loop_typed, http1_checked_parse_chunk_size_typed,
    http1_checked_validate_trailers_loop_typed, http1_checked_validate_chunked_loop_typed,
    http1_checked_validate_status_line_typed, http1_checked_http1_validate_request_into_typed,
    http1_checked_http1_validate_response_into_typed, http1_checked_http1_validate_chunked_into_typed]

private theorem parse_cl_loop_mono_nat (k : Nat) :
    ∀ (buf : List Int) (i ve acc cap1 cap2 : Int),
      0 ≤ cap1 → cap1 ≤ cap2 →
      0 ≤ http1_checked_parse_cl_loop_typed buf i ve acc cap1 (↑k) (by omega) →
      http1_checked_parse_cl_loop_typed buf i ve acc cap2 (↑k) (by omega) =
        http1_checked_parse_cl_loop_typed buf i ve acc cap1 (↑k) (by omega) := by
  induction k with
  | zero =>
    intro buf i ve acc cap1 cap2 _ _ hok
    unfold http1_checked_parse_cl_loop_typed at hok ⊢
    by_cases hi : i ≥ ve
    · simp only [hi, ↓reduceDIte]
    · simp only [hi, show (↑(0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte] at hok; omega
  | succ m ih =>
    intro buf i ve acc cap1 cap2 hc1 hle hok
    unfold http1_checked_parse_cl_loop_typed at hok ⊢
    by_cases hi : i ≥ ve
    · simp only [hi, ↓reduceDIte]
    · have hpos : ¬ ((↑(m + 1) : Int) ≤ 0) := by omega
      simp only [hi, hpos, ↓reduceDIte] at hok ⊢
      generalize http1_checked_get_u8_typed buf i = b at hok ⊢
      by_cases hbd : ((decide (b < 48)) || (decide (b > 57))) = true
      · simp only [hbd, ↓reduceDIte] at hok; omega
      · simp only [hbd, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
        have hq1 : Int.fdiv cap1 10 = cap1 / 10 := by rw [Int.fdiv_eq_ediv]; simp
        have hr1 : Int.fmod cap1 10 = cap1 % 10 := by rw [Int.fmod_eq_emod]; simp
        have hq2 : Int.fdiv cap2 10 = cap2 / 10 := by rw [Int.fdiv_eq_ediv]; simp
        have hr2 : Int.fmod cap2 10 = cap2 % 10 := by rw [Int.fmod_eq_emod]; simp
        by_cases hov1 : ((decide (acc > Int.fdiv cap1 10)) ||
            ((decide (acc = Int.fdiv cap1 10)) && (decide (b - 48 > Int.fmod cap1 10)))) = true
        · simp only [hov1, ↓reduceDIte] at hok; omega
        · simp only [hov1, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
          simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, hq1, hr1] at hov1
          have hov2 : ((decide (acc > Int.fdiv cap2 10)) ||
              ((decide (acc = Int.fdiv cap2 10)) && (decide (b - 48 > Int.fmod cap2 10)))) = false := by
            simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, decide_eq_false_iff_not, hq2, hr2]
            omega
          simp only [hov2, Bool.false_eq_true, ↓reduceDIte,
                     show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega] at hok ⊢
          exact ih buf (i + 1) ve (acc * 10 + (b - 48)) cap1 cap2 hc1 hle hok

/-- Cap Monotonicity: universal `parse-cl` monotonicity (`cap1 ≤ cap2` preserves all accepted
    `Content-Length` values identically), plus exact boundary cap transitions across `max-target`,
    `max-headers`, `max-head-bytes`, `max-body`, `max-chunk-size`, `max-total-body`, `max-trailers`. -/
theorem http1_cap_monotonicity :
    (∀ buf vs ve cap1 cap2, 0 ≤ cap1 → cap1 ≤ cap2 →
      0 ≤ http1_checked_parse_cl_typed buf vs ve cap1 →
      http1_checked_parse_cl_typed buf vs ve cap2 = http1_checked_parse_cl_typed buf vs ve cap1) ∧
    (http1_checked_http1_validate_request_typed (bytesOfStr "GET /abcd HTTP/1.1\r\nHost: a\r\n\r\n") 0 31 0 4 8 256 1024 = -5 ∧
     http1_checked_http1_validate_request_typed (bytesOfStr "GET /abcd HTTP/1.1\r\nHost: a\r\n\r\n") 0 31 0 5 8 256 1024 = 31) ∧
    (http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\n\r\n") 0 27 0 64 0 256 1024 = -13 ∧
     http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\n\r\n") 0 27 0 64 1 256 1024 = 27) ∧
    (http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\n\r\n") 0 27 0 64 8 26 1024 = -13 ∧
     http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\n\r\n") 0 27 0 64 8 27 1024 = 27) ∧
    (http1_checked_http1_validate_chunked_typed (bytesOfStr "5\r\nhello\r\n0\r\nX: 1\r\n\r\n") 0 21 0 4 10 1 = -14 ∧
     http1_checked_http1_validate_chunked_typed (bytesOfStr "5\r\nhello\r\n0\r\nX: 1\r\n\r\n") 0 21 0 5 4 1 = -14 ∧
     http1_checked_http1_validate_chunked_typed (bytesOfStr "5\r\nhello\r\n0\r\nX: 1\r\n\r\n") 0 21 0 5 5 0 = -13 ∧
     http1_checked_http1_validate_chunked_typed (bytesOfStr "5\r\nhello\r\n0\r\nX: 1\r\n\r\n") 0 21 0 5 5 1 = 21) := by
  refine ⟨?_,
    by simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
         aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped, http1_checked_meta_write_typed,
         http1_checked_validate_http_version_typed, http1_checked_match_cl_name_p_typed,
         http1_checked_match_te_name_p_typed, http1_checked_match_chunked_val_p_typed,
         http1_checked_host_reg_char_p_typed, http1_checked_parse_port_loop_typed,
         http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed, http1_checked_find_rb_loop_typed, http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed, http1_checked_ipv6_step_typed, http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed, http1_checked_last_label_start_loop_typed, http1_checked_label_is_numeric_p_typed, http1_checked_host_last_label_numeric_p_typed, http1_checked_scan_reg_host_loop_typed,
         http1_checked_validate_host_val_p_typed,
         http1_checked_find_crlf_loop_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
         http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed, http1_checked_scan_method_loop_typed,
         http1_checked_scan_target_loop_typed, http1_checked_scan_hdr_colon_loop_typed, http1_checked_scan_hdr_colon_typed,
         http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed, http1_checked_trim_ows_right_loop_typed,
         http1_checked_trim_ows_right_typed, http1_checked_parse_cl_loop_typed, http1_checked_validate_field_line_typed,
         http1_checked_validate_headers_loop_typed, http1_checked_http1_validate_request_into_typed],
    by simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
         aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped, http1_checked_meta_write_typed,
         http1_checked_validate_http_version_typed, http1_checked_match_cl_name_p_typed,
         http1_checked_match_te_name_p_typed, http1_checked_match_chunked_val_p_typed,
         http1_checked_host_reg_char_p_typed, http1_checked_parse_port_loop_typed,
         http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed, http1_checked_find_rb_loop_typed, http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed, http1_checked_ipv6_step_typed, http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed, http1_checked_last_label_start_loop_typed, http1_checked_label_is_numeric_p_typed, http1_checked_host_last_label_numeric_p_typed, http1_checked_scan_reg_host_loop_typed,
         http1_checked_validate_host_val_p_typed,
         http1_checked_find_crlf_loop_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
         http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed, http1_checked_scan_method_loop_typed,
         http1_checked_scan_target_loop_typed, http1_checked_scan_hdr_colon_loop_typed, http1_checked_scan_hdr_colon_typed,
         http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed, http1_checked_trim_ows_right_loop_typed,
         http1_checked_trim_ows_right_typed, http1_checked_parse_cl_loop_typed, http1_checked_validate_field_line_typed,
         http1_checked_validate_headers_loop_typed, http1_checked_http1_validate_request_into_typed],
    by simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
         aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped, http1_checked_meta_write_typed,
         http1_checked_validate_http_version_typed, http1_checked_match_cl_name_p_typed,
         http1_checked_match_te_name_p_typed, http1_checked_match_chunked_val_p_typed,
         http1_checked_host_reg_char_p_typed, http1_checked_parse_port_loop_typed,
         http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed, http1_checked_find_rb_loop_typed, http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed, http1_checked_ipv6_step_typed, http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed, http1_checked_last_label_start_loop_typed, http1_checked_label_is_numeric_p_typed, http1_checked_host_last_label_numeric_p_typed, http1_checked_scan_reg_host_loop_typed,
         http1_checked_validate_host_val_p_typed,
         http1_checked_find_crlf_loop_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
         http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed, http1_checked_scan_method_loop_typed,
         http1_checked_scan_target_loop_typed, http1_checked_scan_hdr_colon_loop_typed, http1_checked_scan_hdr_colon_typed,
         http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed, http1_checked_trim_ows_right_loop_typed,
         http1_checked_trim_ows_right_typed, http1_checked_parse_cl_loop_typed, http1_checked_validate_field_line_typed,
         http1_checked_validate_headers_loop_typed, http1_checked_http1_validate_request_into_typed],
    by simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
         aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped, http1_checked_meta_write_typed,
         http1_checked_match_cl_name_p_typed, http1_checked_match_te_name_p_typed,
         http1_checked_find_crlf_loop_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
         http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed, http1_checked_scan_hdr_colon_loop_typed,
         http1_checked_scan_hdr_colon_typed, http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed,
         http1_checked_trim_ows_right_loop_typed, http1_checked_trim_ows_right_typed,
         http1_checked_validate_field_line_typed, http1_checked_scan_chunk_hex_end_typed,
         http1_checked_parse_chunk_hex_loop_typed, http1_checked_scan_tchar_end_loop_typed,
         http1_checked_scan_qstr_end_loop_typed, http1_checked_scan_one_chunk_ext_typed,
         http1_checked_validate_chunk_ext_loop_typed, http1_checked_parse_chunk_size_typed,
         http1_checked_validate_trailers_loop_typed, http1_checked_validate_chunked_loop_typed,
         http1_checked_http1_validate_chunked_into_typed]⟩
  intro buf vs ve cap1 cap2 hc1 hle hok
  unfold http1_checked_parse_cl_typed at hok ⊢
  by_cases hbad : ((decide (vs ≥ ve)) || (decide (cap1 < 0))) = true
  · simp only [hbad, ↓reduceDIte] at hok; omega
  · simp only [hbad, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
    simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad
    have hok2 : ((decide (vs ≥ ve)) || (decide (cap2 < 0))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hok2, Bool.false_eq_true, ↓reduceDIte]
    obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le (show 0 ≤ ve - vs by omega)
    have h1 := parse_cl_loop_mono_nat k buf vs ve 0 cap1 cap2 hc1 hle (by simpa [hk] using hok)
    simpa [hk] using h1

/-! ## Section 6: 61-Bit Fixnum Overflow Guards on ALL Size Helpers -/

/-- Exact 61-bit fixnum (`2^60 - 1 = 1152921504606846975`) overflow guards on all 5 size helpers:
    `http1-hex-digits-len`, `http1-request-line-size`, `http1-status-line-size`,
    `http1-header-size`, and `http1-chunk-size`. -/
theorem http1_size_helpers_61bit_overflow_exact :
    let lim : Int := 1152921504606846975
    -- Universal exactness for request-line, status-line, header sizes
    (∀ m t, http1_checked_http1_request_line_size_typed m t =
      if 1 ≤ m ∧ m ≤ 64 ∧ 1 ≤ t ∧ m + t + 12 ≤ lim then m + t + 12 else -1) ∧
    (∀ r, http1_checked_http1_status_line_size_typed r =
      if 0 ≤ r ∧ r + 15 ≤ lim then r + 15 else -1) ∧
    (∀ n v, http1_checked_http1_header_size_typed n v =
      if 1 ≤ n ∧ 0 ≤ v ∧ n + v + 4 ≤ lim then n + v + 4 else -1) ∧
    -- Exact boundaries for hex-digits-len and chunk-size
    (http1_checked_http1_hex_digits_len_typed (-1) = -1 ∧
     http1_checked_http1_hex_digits_len_typed 0 = 1 ∧
     http1_checked_http1_hex_digits_len_typed 15 = 1 ∧
     http1_checked_http1_hex_digits_len_typed 16 = 2 ∧
     http1_checked_http1_hex_digits_len_typed lim = 15 ∧
     http1_checked_http1_hex_digits_len_typed (lim + 1) = -1 ∧
     http1_checked_http1_chunk_size_typed (-1) = -1 ∧
     http1_checked_http1_chunk_size_typed 0 = 5 ∧
     http1_checked_http1_chunk_size_typed 1 = 6 ∧
     http1_checked_http1_chunk_size_typed 15 = 20 ∧
     http1_checked_http1_chunk_size_typed 16 = 22 ∧
     http1_checked_http1_chunk_size_typed (lim - 19) = lim ∧
     http1_checked_http1_chunk_size_typed (lim - 18) = -1 ∧
     http1_checked_http1_chunk_size_typed lim = -1 ∧
     http1_checked_http1_chunk_size_typed (lim + 1) = -1) := by
  dsimp only
  refine ⟨?_, ?_, ?_, by simp +ground [http1_checked_hex_len_loop_typed]⟩
  · intro m t; unfold http1_checked_http1_request_line_size_typed http1_checked_max_fixnum_typed
    dsimp only; split
    · rename_i h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h
      simp only [show ¬ (1 ≤ m ∧ m ≤ 64 ∧ 1 ≤ t ∧ m + t + 12 ≤ 1152921504606846975) by omega, ↓reduceIte]
    · rename_i h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h
      rw [ite_eq_left]; omega
  · intro r; unfold http1_checked_http1_status_line_size_typed http1_checked_max_fixnum_typed
    dsimp only; split
    · rename_i h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h
      simp only [show ¬ (0 ≤ r ∧ r + 15 ≤ 1152921504606846975) by omega, ↓reduceIte]
    · rename_i h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h
      rw [ite_eq_left]; omega
  · intro n v; unfold http1_checked_http1_header_size_typed http1_checked_max_fixnum_typed
    dsimp only; split
    · rename_i h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h
      simp only [show ¬ (1 ≤ n ∧ 0 ≤ v ∧ n + v + 4 ≤ 1152921504606846975) by omega, ↓reduceIte]
    · rename_i h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h
      rw [ite_eq_left]; omega

/-! ## Section 7: Direct `-into` Encoder Soundness & Exact Roundtrip Field Recovery -/

/-- Checked encoders leave caller-owned `out` completely unchanged on invalid flags, invalid
    status (`< 100` or `> 599`), invalid lengths, CRLF injection, or undersized `out`. -/
theorem http1_encoders_unchanged_on_error (out : List Int) (wp : Int) :
    -- Bad status (< 100 or > 599) or bad flags on status-line encoder
    (∀ st rsn fl, (fl < 0 ∨ fl > 3 ∨ st < 100 ∨ st > 599) →
      http1_checked_http1_encode_status_line_into_typed st rsn fl out wp = out) ∧
    -- Bad flags on header encoder
    (∀ nm val fl, (fl < 0 ∨ fl > 3) →
      http1_checked_http1_encode_header_into_typed nm val fl out wp = out) ∧
    -- Negative chunk length on chunk encoder
    (∀ dat off dl, dl < 0 →
      http1_checked_http1_encode_chunk_into_typed dat off dl out wp = out) ∧
    -- Concrete CRLF injection attempt leaves buffer unchanged
    (http1_checked_http1_encode_header_into_typed
        (bytesOfStr "Host") (bytesOfStr "a\r\nEvil: 1") 0 [90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90] 0 =
        [90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90]) ∧
    -- Concrete space-in-target smuggling attempt leaves buffer unchanged
    (http1_checked_http1_encode_request_line_into_typed
        (bytesOfStr "GET") (bytesOfStr "/a HTTP/1.1") [90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90] 0 =
        [90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90]) := by
  refine ⟨?_, ?_, ?_,
    by simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8Wrap,
         http1_checked_all_tchar_loop_typed, http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed,
         http1_checked_http1_encode_header_into_typed],
    by simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8Wrap,
         http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
         http1_checked_http1_encode_request_line_into_typed]⟩
  · intro st rsn fl hbad
    unfold http1_checked_http1_encode_status_line_into_typed; dsimp only
    rcases hbad with h1 | h2 | h3 | h4
    · have hfv : http1_checked_flags_valid_p_typed fl = false := by
        cases h : http1_checked_flags_valid_p_typed fl
        · rfl
        · have := (http1_flags_bounds_exact fl).1.mp h; omega
      simp only [hfv, Bool.not_false, ↓reduceDIte, dite_true_of_else]
    · have hfv : http1_checked_flags_valid_p_typed fl = false := by
        cases h : http1_checked_flags_valid_p_typed fl
        · rfl
        · have := (http1_flags_bounds_exact fl).1.mp h; omega
      simp only [hfv, Bool.not_false, ↓reduceDIte, dite_true_of_else]
    · simp only [h3, ↓reduceDIte, dite_true_of_else]
    · simp only [h4, ↓reduceDIte, dite_true_of_else]
  · intro nm val fl hbad
    unfold http1_checked_http1_encode_header_into_typed; dsimp only
    have hfv : http1_checked_flags_valid_p_typed fl = false := by
      cases h : http1_checked_flags_valid_p_typed fl
      · rfl
      · have := (http1_flags_bounds_exact fl).1.mp h; omega
    simp only [hfv, Bool.not_false, ↓reduceDIte, dite_true_of_else]
  · intro dat off dl hneg
    unfold http1_checked_http1_encode_chunk_into_typed; dsimp only
    have hsz : http1_checked_http1_chunk_size_typed dl = -1 := by
      unfold http1_checked_http1_chunk_size_typed; dsimp only
      have hc : ((decide (dl < 0)) || (decide (dl > http1_checked_max_fixnum_typed))) = true := by
        simp only [decide_eq_true hneg, Bool.true_or]
      simp only [hc, ↓reduceDIte]
    simp only [hsz, show (-1 : Int) < 0 by omega, ↓reduceDIte, dite_true_of_else]

private theorem put_u8_len (xs : List Int) (wp b : Int) :
    aU8VecLenTyped (http1_checked_put_u8_typed xs wp b) = aU8VecLenTyped xs := by
  unfold http1_checked_put_u8_typed; split
  · exact u8Len_set xs wp b
  · rfl

private theorem copy_u8_span_split (k1 : Nat) :
    ∀ (k2 : Nat) (out src : List Int) (wp sp : Int),
      0 ≤ sp → sp + ↑k1 + ↑k2 ≤ aU8VecLenTyped src →
      0 ≤ wp → wp + ↑k1 + ↑k2 ≤ aU8VecLenTyped out →
      http1_checked_copy_u8_span_typed out wp src sp (↑k1 + ↑k2) (by omega) =
        http1_checked_copy_u8_span_typed
          (http1_checked_copy_u8_span_typed out wp src sp (↑k1) (by omega))
          (wp + ↑k1) src (sp + ↑k1) (↑k2) (by omega) := by
  induction k1 with
  | zero =>
    intro k2 out src wp sp _ _ _ _
    have hz : http1_checked_copy_u8_span_typed out wp src sp (↑(0 : Nat)) (by omega) = out := by
      unfold http1_checked_copy_u8_span_typed; simp only [show (↑(0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    rw [hz]
    simp only [show ((0 : Nat) : Int) = 0 by rfl, Int.zero_add, Int.add_zero]
  | succ m ih =>
    intro k2 out src wp sp hsp0 hsp1 hwp0 hwp1
    have hcond : ((((decide (sp ≥ 0)) && (decide (sp < aU8VecLenTyped src))) &&
                   (decide (wp ≥ 0))) && (decide (wp < aU8VecLenTyped out))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hlhs : http1_checked_copy_u8_span_typed out wp src sp (↑(m + 1) + ↑k2) (by omega) =
        http1_checked_copy_u8_span_typed
          (http1_checked_put_u8_typed out wp (aU8VecRefTyped src sp)) (wp + 1) src (sp + 1) (↑(m + 1) + ↑k2 - 1) (by omega) := by
      rw [http1_checked_copy_u8_span_typed]
      simp only [show ¬ ((↑(m + 1) : Int) + ↑k2 ≤ 0) by omega, hcond, ↓reduceDIte]
    have hinner : http1_checked_copy_u8_span_typed out wp src sp (↑(m + 1)) (by omega) =
        http1_checked_copy_u8_span_typed
          (http1_checked_put_u8_typed out wp (aU8VecRefTyped src sp)) (wp + 1) src (sp + 1) (↑m) (by omega) := by
      rw [http1_checked_copy_u8_span_typed]
      simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, hcond, ↓reduceDIte,
                 show (↑(m + 1) : Int) - 1 = ↑m by omega]
    rw [hlhs, hinner]
    have hlen : aU8VecLenTyped (http1_checked_put_u8_typed out wp (aU8VecRefTyped src sp)) = aU8VecLenTyped out :=
      put_u8_len out wp _
    have hrec := ih k2 (http1_checked_put_u8_typed out wp (aU8VecRefTyped src sp)) src (wp + 1) (sp + 1)
      (by omega) (by omega) (by omega) (by rw [hlen]; omega)
    have h1 : (↑(m + 1) : Int) + ↑k2 - 1 = ↑m + ↑k2 := by omega
    have h2 : wp + 1 + ↑m = wp + ↑(m + 1) := by omega
    have h3 : sp + 1 + ↑m = sp + ↑(m + 1) := by omega
    simpa only [h1, h2, h3] using hrec

/-- Concrete Checked-Encoder -> Validator Roundtrip & Field Recovery Witnesses across Request-Line + Headers,
    Status-Line + Headers, and Chunked Data + Terminator Encoders. -/
theorem http1_encode_validate_roundtrip_recovery :
    -- 1. Request-line + Host + Content-Length roundtrip + exact 8-slot recovery
    (let mth := bytesOfStr "POST"
     let tgt := bytesOfStr "/api/v1"
     let hn := bytesOfStr "Host"
     let hv := bytesOfStr "api.local"
     let cn := bytesOfStr "Content-Length"
     let cv := bytesOfStr "12"
     let s0 := http1_checked_http1_request_line_size_typed 4 7
     let s1 := http1_checked_http1_header_size_typed 4 9
     let s2 := http1_checked_http1_header_size_typed 14 2
     let tot := s0 + s1 + s2 + 2
     let b0 := http1_checked_http1_encode_request_line_into_typed mth tgt (aU8VecMakeTyped tot 0) 0
     let b1 := http1_checked_http1_encode_header_into_typed hn hv 0 b0 s0
     let b2 := http1_checked_http1_encode_header_into_typed cn cv 0 b1 (s0 + s1)
     let b3 := http1_checked_write_crlf_typed b2 (s0 + s1 + s2)
     let m := http1_checked_http1_validate_request_into_typed b3 0 tot 0 128 8 256 1024 http1_checked_http1_meta_new_typed
     tot = 62 ∧
     http1_checked_http1_meta_rc_typed m = 62 ∧
     http1_checked_http1_meta_hdr_count_typed m = 2 ∧
     http1_checked_http1_meta_body_mode_typed m = 1 ∧
     http1_checked_http1_meta_content_length_typed m = 12 ∧
     http1_checked_http1_meta_status_or_mlen_typed m = 4 ∧
     http1_checked_http1_meta_target_start_typed m = 5 ∧
     http1_checked_http1_meta_target_end_typed m = 12 ∧
     http1_checked_http1_meta_body_start_typed m = 62) ∧
    -- 2. Status-line + Content-Length header roundtrip + exact recovery
    (let rsn := bytesOfStr "Created"
     let cn := bytesOfStr "Content-Length"
     let cv := bytesOfStr "7"
     let s0 := http1_checked_http1_status_line_size_typed 7
     let s1 := http1_checked_http1_header_size_typed 14 1
     let tot := s0 + s1 + 2
     let b0 := http1_checked_http1_encode_status_line_into_typed 201 rsn 0 (aU8VecMakeTyped tot 0) 0
     let b1 := http1_checked_http1_encode_header_into_typed cn cv 0 b0 s0
     let b2 := http1_checked_write_crlf_typed b1 (s0 + s1)
     let m := http1_checked_http1_validate_response_into_typed b2 0 tot 0 8 256 1024 http1_checked_http1_meta_new_typed
     tot = 43 ∧
     http1_checked_http1_meta_rc_typed m = 43 ∧
     http1_checked_http1_meta_hdr_count_typed m = 1 ∧
     http1_checked_http1_meta_body_mode_typed m = 1 ∧
     http1_checked_http1_meta_content_length_typed m = 7 ∧
     http1_checked_http1_meta_status_or_mlen_typed m = 201) ∧
    -- 3. Chunked data + terminator encoder roundtrip + exact recovery
    (let pay := bytesOfStr "hello world!"
     let c1 := http1_checked_http1_chunk_size_typed 12
     let c0 := http1_checked_http1_chunk_size_typed 0
     let tot := c1 + c0
     let b0 := http1_checked_http1_encode_chunk_into_typed pay 0 12 (aU8VecMakeTyped tot 0) 0
     let b1 := http1_checked_http1_encode_chunk_into_typed pay 0 0 b0 c1
     let m := http1_checked_http1_validate_chunked_into_typed b1 0 tot 0 64 1024 4 http1_checked_http1_meta_new_typed
     tot = 22 ∧
     http1_checked_http1_meta_rc_typed m = 22 ∧
     http1_checked_http1_meta_hdr_count_typed m = 0 ∧
     http1_checked_http1_meta_body_mode_typed m = 2 ∧
     http1_checked_http1_meta_content_length_typed m = 12 ∧
     http1_checked_http1_meta_status_or_mlen_typed m = 1) := by
  refine ⟨?_, ?_, ?_⟩
  · dsimp only
    have hs0 : http1_checked_http1_request_line_size_typed 4 7 = 23 := by decide
    have hs1 : http1_checked_http1_header_size_typed 4 9 = 17 := by decide
    have hs2 : http1_checked_http1_header_size_typed 14 2 = 20 := by decide
    rw [hs0, hs1, hs2]
    have hb0 : http1_checked_http1_encode_request_line_into_typed (bytesOfStr "POST") (bytesOfStr "/api/v1")
        (aU8VecMakeTyped (23 + 17 + 20 + 2) 0) 0 =
        bytesOfStr "POST /api/v1 HTTP/1.1\r\n" ++ List.replicate 39 0 := by
      simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
        http1_checked_copy_u8_span_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
        http1_checked_write_http11_typed, http1_checked_http1_encode_request_line_into_typed]
    have hb1 : http1_checked_http1_encode_header_into_typed (bytesOfStr "Host") (bytesOfStr "api.local") 0
        (bytesOfStr "POST /api/v1 HTTP/1.1\r\n" ++ List.replicate 39 0) 23 =
        bytesOfStr "POST /api/v1 HTTP/1.1\r\nHost: api.local\r\n" ++ List.replicate 22 0 := by
      simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8Wrap,
        http1_checked_copy_u8_span_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_fval_loop_typed,
        http1_checked_all_fval_p_typed, http1_checked_http1_encode_header_into_typed]
    have hb2 : http1_checked_http1_encode_header_into_typed (bytesOfStr "Content-Length") (bytesOfStr "12") 0
        (bytesOfStr "POST /api/v1 HTTP/1.1\r\nHost: api.local\r\n" ++ List.replicate 22 0) (23 + 17) =
        bytesOfStr "POST /api/v1 HTTP/1.1\r\nHost: api.local\r\nContent-Length: 12\r\n" ++ List.replicate 2 0 := by
      unfold http1_checked_http1_encode_header_into_typed
      have hc0 : http1_checked_copy_u8_span_typed
          (bytesOfStr "POST /api/v1 HTTP/1.1\r\nHost: api.local\r\n" ++ List.replicate 22 0) 40
          (bytesOfStr "Content-Length") 0 14 =
          bytesOfStr "POST /api/v1 HTTP/1.1\r\nHost: api.local\r\nContent-Length" ++ List.replicate 8 0 := by
        have hsp := copy_u8_span_split 7 7
          (bytesOfStr "POST /api/v1 HTTP/1.1\r\nHost: api.local\r\n" ++ List.replicate 22 0)
          (bytesOfStr "Content-Length") 40 0 (by omega) (by decide) (by omega) (by decide)
        have h1 : http1_checked_copy_u8_span_typed
            (bytesOfStr "POST /api/v1 HTTP/1.1\r\nHost: api.local\r\n" ++ List.replicate 22 0) 40
            (bytesOfStr "Content-Length") 0 7 =
            bytesOfStr "POST /api/v1 HTTP/1.1\r\nHost: api.local\r\nContent" ++ List.replicate 15 0 := by
          simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8Wrap, http1_checked_copy_u8_span_typed]
        have h2 : http1_checked_copy_u8_span_typed
            (bytesOfStr "POST /api/v1 HTTP/1.1\r\nHost: api.local\r\nContent" ++ List.replicate 15 0) 47
            (bytesOfStr "Content-Length") 7 7 =
            bytesOfStr "POST /api/v1 HTTP/1.1\r\nHost: api.local\r\nContent-Length" ++ List.replicate 8 0 := by
          simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8Wrap, http1_checked_copy_u8_span_typed]
        simpa only [show ((7 : Nat) : Int) = 7 by rfl,
                    show (7 : Int) + 7 = 14 by decide,
                    show (40 : Int) + 7 = 47 by decide,
                    show (0 : Int) + 7 = 7 by decide, h1, h2] using hsp
      have hchk : (if _h : (!(http1_checked_flags_valid_p_typed 0)) then true else
          if _h : http1_checked_http1_header_size_typed (aU8VecLenTyped (bytesOfStr "Content-Length")) (aU8VecLenTyped (bytesOfStr "12")) < 0 then true else
          if _h : (!(http1_checked_check_span_typed (aU8VecLenTyped (bytesOfStr "POST /api/v1 HTTP/1.1\r\nHost: api.local\r\n" ++ List.replicate 22 0)) (23 + 17)
            (http1_checked_http1_header_size_typed (aU8VecLenTyped (bytesOfStr "Content-Length")) (aU8VecLenTyped (bytesOfStr "12"))))) then true else
          if _h : (!(http1_checked_all_tchar_p_typed (bytesOfStr "Content-Length") 0 (aU8VecLenTyped (bytesOfStr "Content-Length")))) then true else
          (!(http1_checked_all_fval_p_typed (bytesOfStr "12") 0 (aU8VecLenTyped (bytesOfStr "12")) (http1_checked_flag_obs_text_p_typed 0)))) = false := by
        simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, http1_checked_all_tchar_loop_typed,
          http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed]
      dsimp only
      rw [hchk]
      simp only [Bool.false_eq_true, ↓reduceDIte, show (23 : Int) + 17 = 40 by omega,
                 show aU8VecLenTyped (bytesOfStr "Content-Length") = 14 by decide,
                 show aU8VecLenTyped (bytesOfStr "12") = 2 by decide]
      rw [hc0]
      simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8Wrap, http1_checked_copy_u8_span_typed]
    have hb3 : http1_checked_write_crlf_typed
        (bytesOfStr "POST /api/v1 HTTP/1.1\r\nHost: api.local\r\nContent-Length: 12\r\n" ++ List.replicate 2 0)
        (23 + 17 + 20) =
        bytesOfStr "POST /api/v1 HTTP/1.1\r\nHost: api.local\r\nContent-Length: 12\r\n\r\n" := by
      simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecSetTyped, aU8Wrap]
    have hm : http1_checked_http1_validate_request_into_typed
        (bytesOfStr "POST /api/v1 HTTP/1.1\r\nHost: api.local\r\nContent-Length: 12\r\n\r\n") 0
        (23 + 17 + 20 + 2) 0 128 8 256 1024 http1_checked_http1_meta_new_typed =
        [62, 2, 1, 12, 4, 5, 12, 62] := by
      simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped,
        aI64VecMakeTyped, http1_checked_meta_write_typed, http1_checked_validate_http_version_typed,
        http1_checked_match_cl_name_p_typed, http1_checked_match_te_name_p_typed,
        http1_checked_match_chunked_val_p_typed, http1_checked_host_reg_char_p_typed,
        http1_checked_parse_port_loop_typed, http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed, http1_checked_find_rb_loop_typed, http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed, http1_checked_ipv6_step_typed, http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed, http1_checked_last_label_start_loop_typed, http1_checked_label_is_numeric_p_typed, http1_checked_host_last_label_numeric_p_typed,
        http1_checked_scan_reg_host_loop_typed, http1_checked_validate_host_val_p_typed,
        http1_checked_find_crlf_loop_typed,
        http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed, http1_checked_all_fval_loop_typed,
        http1_checked_all_fval_p_typed, http1_checked_scan_method_loop_typed, http1_checked_scan_target_loop_typed,
        http1_checked_scan_hdr_colon_loop_typed, http1_checked_scan_hdr_colon_typed,
        http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed,
        http1_checked_trim_ows_right_loop_typed, http1_checked_trim_ows_right_typed,
        http1_checked_parse_cl_loop_typed, http1_checked_validate_field_line_typed,
        http1_checked_validate_headers_loop_typed, http1_checked_http1_validate_request_into_typed]
    rw [hb0, hb1, hb2, hb3, hm]; simp +ground [aI64VecLenTyped, aI64VecRefTyped]
  · dsimp only
    have hb0 : http1_checked_http1_encode_status_line_into_typed 201 (bytesOfStr "Created") 0
        (aU8VecMakeTyped (http1_checked_http1_status_line_size_typed 7 +
          http1_checked_http1_header_size_typed 14 1 + 2) 0) 0 =
        bytesOfStr "HTTP/1.1 201 Created\r\n" ++ List.replicate 21 0 := by
      simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
        http1_checked_copy_u8_span_typed, http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed,
        http1_checked_write_http11_typed, http1_checked_http1_encode_status_line_into_typed]
    have hb1 : http1_checked_http1_encode_header_into_typed (bytesOfStr "Content-Length") (bytesOfStr "7") 0
        (bytesOfStr "HTTP/1.1 201 Created\r\n" ++ List.replicate 21 0)
        (http1_checked_http1_status_line_size_typed 7) =
        bytesOfStr "HTTP/1.1 201 Created\r\nContent-Length: 7\r\n" ++ List.replicate 2 0 := by
      simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8Wrap,
        http1_checked_copy_u8_span_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_fval_loop_typed,
        http1_checked_all_fval_p_typed, http1_checked_http1_encode_header_into_typed]
    have hb2 : http1_checked_write_crlf_typed
        (bytesOfStr "HTTP/1.1 201 Created\r\nContent-Length: 7\r\n" ++ List.replicate 2 0)
        (http1_checked_http1_status_line_size_typed 7 + http1_checked_http1_header_size_typed 14 1) =
        bytesOfStr "HTTP/1.1 201 Created\r\nContent-Length: 7\r\n\r\n" := by
      simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecSetTyped, aU8Wrap]
    have hm : http1_checked_http1_validate_response_into_typed
        (bytesOfStr "HTTP/1.1 201 Created\r\nContent-Length: 7\r\n\r\n") 0
        (http1_checked_http1_status_line_size_typed 7 + http1_checked_http1_header_size_typed 14 1 + 2)
        0 8 256 1024 http1_checked_http1_meta_new_typed =
        [43, 1, 1, 7, 201, 0, 0, 43] := by
      simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped,
        aI64VecMakeTyped, http1_checked_meta_write_typed, http1_checked_validate_http_version_typed,
        http1_checked_match_cl_name_p_typed, http1_checked_match_te_name_p_typed,
        http1_checked_match_chunked_val_p_typed, http1_checked_find_crlf_loop_typed,
        http1_checked_all_tchar_loop_typed, http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed,
        http1_checked_scan_hdr_colon_loop_typed, http1_checked_scan_hdr_colon_typed,
        http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed,
        http1_checked_trim_ows_right_loop_typed, http1_checked_trim_ows_right_typed,
        http1_checked_parse_cl_loop_typed, http1_checked_validate_field_line_typed,
        http1_checked_validate_headers_loop_typed, http1_checked_validate_status_line_typed,
        http1_checked_http1_validate_response_into_typed]
    rw [hb0, hb1, hb2, hm]; simp +ground [aI64VecLenTyped, aI64VecRefTyped]
  · dsimp only
    have hb0 : http1_checked_http1_encode_chunk_into_typed (bytesOfStr "hello world!") 0 12
        (aU8VecMakeTyped (http1_checked_http1_chunk_size_typed 12 + http1_checked_http1_chunk_size_typed 0) 0) 0 =
        bytesOfStr "c\r\nhello world!\r\n" ++ List.replicate 5 0 := by
      simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
        http1_checked_copy_u8_span_typed, http1_checked_hex_len_loop_typed, http1_checked_write_hex_loop_typed,
        http1_checked_http1_encode_chunk_into_typed]
    have hb1 : http1_checked_http1_encode_chunk_into_typed (bytesOfStr "hello world!") 0 0
        (bytesOfStr "c\r\nhello world!\r\n" ++ List.replicate 5 0) (http1_checked_http1_chunk_size_typed 12) =
        bytesOfStr "c\r\nhello world!\r\n0\r\n\r\n" := by
      simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8Wrap,
        http1_checked_copy_u8_span_typed, http1_checked_hex_len_loop_typed, http1_checked_write_hex_loop_typed,
        http1_checked_http1_encode_chunk_into_typed]
    have hm : http1_checked_http1_validate_chunked_into_typed
        (bytesOfStr "c\r\nhello world!\r\n0\r\n\r\n") 0
        (http1_checked_http1_chunk_size_typed 12 + http1_checked_http1_chunk_size_typed 0)
        0 64 1024 4 http1_checked_http1_meta_new_typed =
        [22, 0, 2, 12, 1, 0, 0, 0] := by
      simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped,
        aI64VecMakeTyped, http1_checked_meta_write_typed, http1_checked_find_crlf_loop_typed,
        http1_checked_scan_chunk_hex_end_typed, http1_checked_parse_chunk_hex_loop_typed,
        http1_checked_scan_tchar_end_loop_typed, http1_checked_scan_qstr_end_loop_typed,
        http1_checked_scan_one_chunk_ext_typed, http1_checked_validate_chunk_ext_loop_typed,
        http1_checked_parse_chunk_size_typed, http1_checked_validate_trailers_loop_typed,
        http1_checked_validate_chunked_loop_typed, http1_checked_http1_validate_chunked_into_typed]
    rw [hb0, hb1, hm]; simp +ground [aI64VecLenTyped, aI64VecRefTyped]

/-! ## Section 8: Universal 61-Bit CL, HTTP/1.0, RFC 9112 Body Mode, Streaming CRLF, Strict Target/Host/Chunk-Ext & Reused-Meta Theorems -/

private theorem dite_le {p : Prop} [Decidable p] {a : p → Int} {b : ¬ p → Int} {c : Int}
    (ha : ∀ h, a h ≤ c) (hb : ∀ h, b h ≤ c) :
    (if h : p then a h else b h) ≤ c := by
  by_cases h : p
  · simp only [h, ↓reduceDIte]; exact ha h
  · simp only [h, ↓reduceDIte]; exact hb h

private theorem parse_cl_loop_le_cap_nat (k : Nat) :
    ∀ (buf : List Int) (i ve acc cap : Int),
      0 ≤ cap → acc ≤ cap →
      http1_checked_parse_cl_loop_typed buf i ve acc cap (↑k) (by omega) ≤ cap := by
  induction k with
  | zero =>
    intro buf i ve acc cap hcap hacc
    unfold http1_checked_parse_cl_loop_typed
    by_cases hi : i ≥ ve
    · simp only [hi, ↓reduceDIte]; exact hacc
    · simp only [hi, show (↑(0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]; omega
  | succ m ih =>
    intro buf i ve acc cap hcap hacc
    unfold http1_checked_parse_cl_loop_typed
    by_cases hi : i ≥ ve
    · simp only [hi, ↓reduceDIte]; exact hacc
    · have hpos : ¬ ((↑(m + 1) : Int) ≤ 0) := by omega
      simp only [hi, hpos, ↓reduceDIte]
      generalize http1_checked_get_u8_typed buf i = b
      by_cases hbd : ((decide (b < 48)) || (decide (b > 57))) = true
      · simp only [hbd, ↓reduceDIte]; omega
      · simp only [hbd, Bool.false_eq_true, ↓reduceDIte]
        have hq : Int.fdiv cap 10 = cap / 10 := by rw [Int.fdiv_eq_ediv]; simp
        have hr : Int.fmod cap 10 = cap % 10 := by rw [Int.fmod_eq_emod]; simp
        by_cases hov : ((decide (acc > Int.fdiv cap 10)) ||
            ((decide (acc = Int.fdiv cap 10)) && (decide (b - 48 > Int.fmod cap 10)))) = true
        · simp only [hov, ↓reduceDIte]; omega
        · simp only [hov, Bool.false_eq_true, ↓reduceDIte,
                     show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega]
          simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, hq, hr] at hbd hov
          exact ih buf (i + 1) ve (acc * 10 + (b - 48)) cap hcap (by omega)

/-- Universal 61-Bit `Content-Length` Range Bound + Exact Boundary Witnesses:
    For ANY buffer, span, header state, and `maxBody ≤ 1152921504606846975` (`max-fixnum = 2^60 - 1`):
    (a) `parse-cl` ALWAYS returns `≤ maxBody` (when `0 ≤ maxBody`) and `≤ 1152921504606846975`;
    (b) `validate-field-line` ALWAYS returns `≤ 1152921504606846975` (never overflows 61-bit fixnum
        even at `lim - 9 .. lim`, because valid CL is returned directly without the old `+ 10` offset);
    (c) Concrete boundary witnesses at `lim - 10`, `lim - 9`, `lim`, and `lim + 1 -> -8`. -/
theorem http1_cl_61bit_range_universal :
    let lim : Int := 1152921504606846975
    (∀ buf vs ve cap, 0 ≤ cap →
      http1_checked_parse_cl_typed buf vs ve cap ≤ cap) ∧
    (∀ buf vs ve cap, cap ≤ lim →
      http1_checked_parse_cl_typed buf vs ve cap ≤ lim) ∧
    (∀ buf pos cr isTrailer isReq ver status allowObs maxBody hasCl hasTe hostCnt,
      maxBody ≤ lim →
      http1_checked_validate_field_line_typed buf pos cr isTrailer isReq ver status allowObs
        maxBody hasCl hasTe hostCnt ≤ lim) ∧
    -- Concrete boundary witnesses at lim-10, lim-9, lim, and lim+1 -> -8
    (http1_checked_parse_cl_typed (bytesOfStr "1152921504606846965") 0 19 lim = lim - 10 ∧
     http1_checked_parse_cl_typed (bytesOfStr "1152921504606846966") 0 19 lim = lim - 9 ∧
     http1_checked_parse_cl_typed (bytesOfStr "1152921504606846975") 0 19 lim = lim ∧
     http1_checked_parse_cl_typed (bytesOfStr "1152921504606846976") 0 19 lim = -8 ∧
     (let b := bytesOfStr "POST / HTTP/1.1\r\nHost: a\r\nContent-Length: 1152921504606846975\r\n\r\n"
      let m := http1_checked_http1_validate_request_into_typed b 0 65 0 64 8 256 lim http1_checked_http1_meta_new_typed
      http1_checked_http1_meta_rc_typed m = 65 ∧
      http1_checked_http1_meta_body_mode_typed m = 1 ∧
      http1_checked_http1_meta_content_length_typed m = lim) ∧
     http1_checked_http1_validate_request_typed
       (bytesOfStr "POST / HTTP/1.1\r\nHost: a\r\nContent-Length: 1152921504606846976\r\n\r\n")
       0 65 0 64 8 256 lim = -8) := by
  dsimp only
  have hcl_cap : ∀ buf vs ve cap, 0 ≤ cap → http1_checked_parse_cl_typed buf vs ve cap ≤ cap := by
    intro buf vs ve cap hcap
    unfold http1_checked_parse_cl_typed
    by_cases hbad : ((decide (vs ≥ ve)) || (decide (cap < 0))) = true
    · simp only [hbad, ↓reduceDIte]; omega
    · simp only [hbad, Bool.false_eq_true, ↓reduceDIte]
      simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad
      obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le (show 0 ≤ ve - vs by omega)
      have h1 := parse_cl_loop_le_cap_nat k buf vs ve 0 cap hcap hcap
      simpa [hk] using h1
  have hcl_lim : ∀ buf vs ve cap, cap ≤ 1152921504606846975 →
      http1_checked_parse_cl_typed buf vs ve cap ≤ 1152921504606846975 := by
    intro buf vs ve cap hcap
    by_cases h0 : 0 ≤ cap
    · exact Int.le_trans (hcl_cap buf vs ve cap h0) hcap
    · unfold http1_checked_parse_cl_typed
      have hbad : ((decide (vs ≥ ve)) || (decide (cap < 0))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [hbad, ↓reduceDIte]; omega
  refine ⟨hcl_cap, hcl_lim, ?_, ?_⟩
  · intro buf pos cr isTrailer isReq ver status allowObs maxBody hasCl hasTe hostCnt hmax
    unfold http1_checked_validate_field_line_typed
    dsimp only
    have hcap304 : (if _h : ((!isReq) && (decide (status = 304))) = true then http1_checked_max_fixnum_typed else maxBody) ≤ 1152921504606846975 := by
      split
      · unfold http1_checked_max_fixnum_typed; omega
      · exact hmax
    repeat' (first | omega | exact hcl_lim _ _ _ _ hcap304 | (apply dite_le <;> intro _))
  · refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
    all_goals simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
      aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped, http1_checked_meta_write_typed,
      http1_checked_validate_http_version_typed, http1_checked_match_cl_name_p_typed,
      http1_checked_match_te_name_p_typed, http1_checked_match_chunked_val_p_typed,
      http1_checked_host_reg_char_p_typed, http1_checked_parse_port_loop_typed,
      http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed, http1_checked_find_rb_loop_typed, http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed, http1_checked_ipv6_step_typed, http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed, http1_checked_last_label_start_loop_typed, http1_checked_label_is_numeric_p_typed, http1_checked_host_last_label_numeric_p_typed, http1_checked_scan_reg_host_loop_typed,
      http1_checked_validate_host_val_p_typed,
      http1_checked_find_crlf_loop_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
      http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed, http1_checked_scan_method_loop_typed,
      http1_checked_scan_target_loop_typed, http1_checked_scan_hdr_colon_loop_typed, http1_checked_scan_hdr_colon_typed,
      http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed, http1_checked_trim_ows_right_loop_typed,
      http1_checked_trim_ows_right_typed, http1_checked_parse_cl_loop_typed, http1_checked_validate_field_line_typed,
      http1_checked_validate_headers_loop_typed, http1_checked_http1_validate_request_into_typed]

/-- Universal HTTP/1.0 `Transfer-Encoding` Rejection & Version-Independent Duplicate `Host` Rejection:
    (a) For ANY valid `Transfer-Encoding` field line on HTTP/1.0 (`ver = 10`), `validate-field-line`
        ALWAYS returns `-10` (for both requests and responses, regardless of `hasCl`/`hasTe`/`status`);
    (b) For ANY valid `Host` field line on a request (`isReq = true`) with `hostCnt ≥ 1`,
        `validate-field-line` ALWAYS returns `-12` for ANY `ver` (including both `ver = 10` and `ver = 11`);
    (c) Concrete end-to-end HTTP/1.0 and HTTP/1.1 request/response witnesses. -/
theorem http1_http10_te_and_dup_host_universal :
    (∀ buf pos cr isReq status allowObs maxBody hasCl hasTe hostCnt,
      0 ≤ http1_checked_scan_hdr_colon_typed buf pos cr →
      http1_checked_scan_hdr_colon_typed buf pos cr < cr →
      http1_checked_all_fval_p_typed buf
        (http1_checked_scan_hdr_colon_typed buf pos cr + 1) cr allowObs = true →
      http1_checked_classify_hdr_name_typed buf pos
        (http1_checked_scan_hdr_colon_typed buf pos cr) = 2 →
      http1_checked_validate_field_line_typed buf pos cr false isReq 10 status allowObs maxBody
        hasCl hasTe hostCnt = -10) ∧
    (∀ buf pos cr ver status allowObs maxBody hasCl hasTe hostCnt,
      0 ≤ http1_checked_scan_hdr_colon_typed buf pos cr →
      http1_checked_scan_hdr_colon_typed buf pos cr < cr →
      http1_checked_all_fval_p_typed buf
        (http1_checked_scan_hdr_colon_typed buf pos cr + 1) cr allowObs = true →
      http1_checked_classify_hdr_name_typed buf pos
        (http1_checked_scan_hdr_colon_typed buf pos cr) = 3 →
      hostCnt ≥ 1 →
      http1_checked_validate_field_line_typed buf pos cr false true ver status allowObs maxBody
        hasCl hasTe hostCnt = -12) ∧
    -- Concrete end-to-end witnesses
    (http1_checked_http1_validate_request_typed
       (bytesOfStr "POST / HTTP/1.0\r\nTransfer-Encoding: chunked\r\n\r\n") 0 47 1 64 8 256 1024 = -10 ∧
     http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1.0 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n") 0 47 1 8 256 1024 = -10 ∧
     http1_checked_http1_validate_request_typed
       (bytesOfStr "GET / HTTP/1.0\r\nHost: a\r\nHost: b\r\n\r\n") 0 36 1 64 8 256 1024 = -12 ∧
     http1_checked_http1_validate_request_typed
       (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r\nHost: b\r\n\r\n") 0 36 0 64 8 256 1024 = -12) := by
  refine ⟨?_, ?_, ?_⟩
  · intro buf pos cr isReq status allowObs maxBody hasCl hasTe hostCnt hc0 hc1 hfval hkind
    unfold http1_checked_validate_field_line_typed
    simp only [show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr < 0) by omega,
               show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr ≥ cr) by omega,
               hfval, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, hkind,
               show ¬ ((2 : Int) = 0) by omega, show ¬ ((2 : Int) = 1) by omega]
  · intro buf pos cr ver status allowObs maxBody hasCl hasTe hostCnt hc0 hc1 hfval hkind hhc
    unfold http1_checked_validate_field_line_typed
    simp only [show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr < 0) by omega,
               show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr ≥ cr) by omega,
               hfval, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, hkind, hhc,
               show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 1) by omega,
               show ¬ ((3 : Int) = 2) by omega]
  · refine ⟨?_, ?_, ?_, ?_⟩
    all_goals simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
      aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped, http1_checked_meta_write_typed,
      http1_checked_validate_http_version_typed, http1_checked_match_cl_name_p_typed,
      http1_checked_match_te_name_p_typed, http1_checked_match_chunked_val_p_typed,
      http1_checked_host_reg_char_p_typed, http1_checked_parse_port_loop_typed,
      http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed, http1_checked_find_rb_loop_typed, http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed, http1_checked_ipv6_step_typed, http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed, http1_checked_last_label_start_loop_typed, http1_checked_label_is_numeric_p_typed, http1_checked_host_last_label_numeric_p_typed, http1_checked_scan_reg_host_loop_typed,
      http1_checked_validate_host_val_p_typed,
      http1_checked_find_crlf_loop_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
      http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed, http1_checked_scan_method_loop_typed,
      http1_checked_scan_target_loop_typed, http1_checked_scan_hdr_colon_loop_typed, http1_checked_scan_hdr_colon_typed,
      http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed, http1_checked_trim_ows_right_loop_typed,
      http1_checked_trim_ows_right_typed, http1_checked_parse_cl_loop_typed, http1_checked_validate_field_line_typed,
      http1_checked_validate_headers_loop_typed, http1_checked_validate_status_line_typed,
      http1_checked_http1_validate_request_into_typed, http1_checked_http1_validate_response_into_typed]

/-- Universal RFC 9112 Section 6.1 / 6.3 Response Body Framing (`1xx`/`204`/`304`/`200`):
    (a) Universal: `1xx` (`status < 200`) and `204` responses ALWAYS reject `Content-Length` (`-8`)
        and `Transfer-Encoding` (`-10`);
    (b) Universal: HTTP/1.1 `304 Not Modified` responses PERMIT `Transfer-Encoding: chunked` (`-18`)
        as representation metadata and parse `Content-Length` against `max-fixnum` regardless of
        `max-body` (while still rejecting HTTP/1.0 `TE` with `-10` and `CL+TE` with `-11`);
    (c) Universal: at end-of-headers on ANY response (`isReq = false`), `1xx`/`204`/`304` ALWAYS
        produce `body_mode = 0` (even when `hasCl = true` or `hasTe = true` on `304`), while
        other statuses yield `body_mode = 2` (TE), `1` (CL), or `3` (close-delimited);
    (d) Concrete end-to-end response witnesses for `100`, `204`, `304 + TE:chunked`, `304 + CL > max-body`,
        `HTTP/1.0 304 + TE`, `304 + CL + TE`, and `200` close-delimited. -/
theorem http1_response_body_mode_rfc9112 :
    (∀ buf pos cr ver status allowObs maxBody hostCnt,
      0 ≤ http1_checked_scan_hdr_colon_typed buf pos cr →
      http1_checked_scan_hdr_colon_typed buf pos cr < cr →
      http1_checked_all_fval_p_typed buf
        (http1_checked_scan_hdr_colon_typed buf pos cr + 1) cr allowObs = true →
      http1_checked_classify_hdr_name_typed buf pos
        (http1_checked_scan_hdr_colon_typed buf pos cr) = 1 →
      (status < 200 ∨ status = 204) →
      http1_checked_validate_field_line_typed buf pos cr false false ver status allowObs maxBody
        false false hostCnt = -8) ∧
    (∀ buf pos cr ver status allowObs maxBody hostCnt,
      0 ≤ http1_checked_scan_hdr_colon_typed buf pos cr →
      http1_checked_scan_hdr_colon_typed buf pos cr < cr →
      http1_checked_all_fval_p_typed buf
        (http1_checked_scan_hdr_colon_typed buf pos cr + 1) cr allowObs = true →
      http1_checked_classify_hdr_name_typed buf pos
        (http1_checked_scan_hdr_colon_typed buf pos cr) = 2 →
      (status < 200 ∨ status = 204) →
      http1_checked_validate_field_line_typed buf pos cr false false ver status allowObs maxBody
        false false hostCnt = -10) ∧
    (∀ buf pos cr allowObs maxBody hostCnt,
      0 ≤ http1_checked_scan_hdr_colon_typed buf pos cr →
      http1_checked_scan_hdr_colon_typed buf pos cr < cr →
      http1_checked_all_fval_p_typed buf
        (http1_checked_scan_hdr_colon_typed buf pos cr + 1) cr allowObs = true →
      (let colon := http1_checked_scan_hdr_colon_typed buf pos cr
       let vs := http1_checked_trim_ows_left_typed buf (colon + 1) cr
       let ve := http1_checked_trim_ows_right_typed buf vs cr
       (http1_checked_classify_hdr_name_typed buf pos colon = 2 →
        http1_checked_match_chunked_val_p_typed buf vs ve = true →
        http1_checked_validate_field_line_typed buf pos cr false false 11 304 allowObs maxBody
          false false hostCnt = -18) ∧
       (http1_checked_classify_hdr_name_typed buf pos colon = 1 →
        http1_checked_validate_field_line_typed buf pos cr false false 11 304 allowObs maxBody
          false false hostCnt =
          http1_checked_parse_cl_typed buf vs ve http1_checked_max_fixnum_typed))) ∧
    (∀ buf pos scanEnd endp ver maxHdrs maxBody hdrCnt clVal hostCnt st s5 s6 rem
        capped allowObs hasCl hasTe mt,
      (hrem : 1 ≤ rem) → 8 ≤ aI64VecLenTyped mt →
      http1_checked_find_crlf_typed buf pos scanEnd endp capped = pos → 0 ≤ pos →
      http1_checked_http1_meta_body_mode_typed
        (http1_checked_validate_headers_loop_typed buf pos scanEnd endp capped false ver allowObs
          maxHdrs maxBody hdrCnt hasCl clVal hasTe hostCnt st s5 s6 rem mt (by omega)) =
        if (st < 200 ∨ st = 204 ∨ st = 304) then 0
        else if hasTe then 2
        else if hasCl then 1
        else 3) ∧
    -- Concrete end-to-end RFC 9112 §6.1 / §6.3 response witnesses
    (http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1.1 100 Continue\r\nContent-Length: 0\r\n\r\n") 0 44 0 8 256 1024 = -8 ∧
     http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1.1 100 Continue\r\nTransfer-Encoding: chunked\r\n\r\n") 0 53 0 8 256 1024 = -10 ∧
     http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1.1 204 No Content\r\nContent-Length: 0\r\n\r\n") 0 46 0 8 256 1024 = -8 ∧
     http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1.1 204 No Content\r\nTransfer-Encoding: chunked\r\n\r\n") 0 55 0 8 256 1024 = -10 ∧
     http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1.0 304 Not Modified\r\nTransfer-Encoding: chunked\r\n\r\n") 0 57 1 8 256 1024 = -10 ∧
     http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1.1 304 Not Modified\r\nContent-Length: 10\r\nTransfer-Encoding: chunked\r\n\r\n") 0 77 0 8 256 1024 = -11 ∧
     (let b := bytesOfStr "HTTP/1.1 304 Not Modified\r\nTransfer-Encoding: chunked\r\n\r\n"
      let m := http1_checked_http1_validate_response_into_typed b 0 57 0 8 256 1024 http1_checked_http1_meta_new_typed
      http1_checked_http1_meta_rc_typed m = 57 ∧
      http1_checked_http1_meta_body_mode_typed m = 0 ∧
      http1_checked_http1_meta_status_or_mlen_typed m = 304) ∧
     (let b := bytesOfStr "HTTP/1.1 304 Not Modified\r\nContent-Length: 42\r\n\r\n"
      let m := http1_checked_http1_validate_response_into_typed b 0 49 0 8 256 1 http1_checked_http1_meta_new_typed
      http1_checked_http1_meta_rc_typed m = 49 ∧
      http1_checked_http1_meta_body_mode_typed m = 0 ∧
      http1_checked_http1_meta_content_length_typed m = 42 ∧
      http1_checked_http1_meta_status_or_mlen_typed m = 304) ∧
     http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1.1 304 Not Modified\r\nContent-Length: 1152921504606846976\r\n\r\n") 0 66 0 8 256 1024 = -8 ∧
     (let b := bytesOfStr "HTTP/1.1 200 OK\r\n\r\n"
      let m := http1_checked_http1_validate_response_into_typed b 0 19 0 8 256 1024 http1_checked_http1_meta_new_typed
      http1_checked_http1_meta_rc_typed m = 19 ∧
      http1_checked_http1_meta_body_mode_typed m = 3 ∧
      http1_checked_http1_meta_status_or_mlen_typed m = 200) ∧
     (let b := bytesOfStr "HTTP/1.1 204 No Content\r\n\r\n"
      let m := http1_checked_http1_validate_response_into_typed b 0 27 0 8 256 1024 http1_checked_http1_meta_new_typed
      http1_checked_http1_meta_rc_typed m = 27 ∧
      http1_checked_http1_meta_body_mode_typed m = 0 ∧
      http1_checked_http1_meta_status_or_mlen_typed m = 204)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro buf pos cr ver status allowObs maxBody hostCnt hc0 hc1 hfval hkind hst
    unfold http1_checked_validate_field_line_typed
    have hforb : http1_checked_status_forbids_cl_p_typed status = true := by
      unfold http1_checked_status_forbids_cl_p_typed
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hst
    simp only [show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr < 0) by omega,
               show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr ≥ cr) by omega,
               hfval, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, hkind,
               show ¬ ((1 : Int) = 0) by omega, Bool.not_false, hforb]
  · intro buf pos cr ver status allowObs maxBody hostCnt hc0 hc1 hfval hkind hst
    unfold http1_checked_validate_field_line_typed
    have hforb : http1_checked_status_forbids_cl_p_typed status = true := by
      unfold http1_checked_status_forbids_cl_p_typed
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hst
    simp only [show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr < 0) by omega,
               show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr ≥ cr) by omega,
               hfval, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, hkind,
               show ¬ ((2 : Int) = 0) by omega, show ¬ ((2 : Int) = 1) by omega]
    by_cases hv : ver = 10
    · simp only [hv, ↓reduceDIte]
    · simp only [hv, Bool.false_eq_true, Bool.not_false, ↓reduceDIte, hforb]
  · intro buf pos cr allowObs maxBody hostCnt hc0 hc1 hfval
    dsimp only
    have hnf304 : http1_checked_status_forbids_cl_p_typed 304 = false := by decide
    refine ⟨?_, ?_⟩
    · intro hkind hchk
      unfold http1_checked_validate_field_line_typed
      simp only [show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr < 0) by omega,
                 show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr ≥ cr) by omega,
                 hfval, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, hkind,
                 show ¬ ((2 : Int) = 0) by omega, show ¬ ((2 : Int) = 1) by omega,
                 show ¬ ((11 : Int) = 10) by omega, Bool.not_false, hnf304, hchk]
    · intro hkind
      unfold http1_checked_validate_field_line_typed
      simp only [show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr < 0) by omega,
                 show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr ≥ cr) by omega,
                 hfval, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, hkind,
                 show ¬ ((1 : Int) = 0) by omega, Bool.not_false, hnf304,
                 Bool.true_and, decide_true]
  · intro buf pos scanEnd endp ver maxHdrs maxBody hdrCnt clVal hostCnt st s5 s6 rem
      capped allowObs hasCl hasTe mt hrem hlen hcr hpos0
    unfold http1_checked_validate_headers_loop_typed
    simp only [show ¬ (rem ≤ 0) by omega, hcr, show ¬ (pos < 0) by omega,
               show ¬ (pos < pos) by omega, Bool.false_and, Bool.false_eq_true, ↓reduceDIte]
    rw [(meta_write_slots mt hlen _ _ _ _ _ _ _ _).2.2.2.1]
    by_cases hst : (st < 200 ∨ st = 204 ∨ st = 304)
    · have hnb : http1_checked_status_no_body_p_typed st = true := by
        unfold http1_checked_status_no_body_p_typed
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [hnb, hst, ↓reduceDIte, ↓reduceIte]
    · have hnb : http1_checked_status_no_body_p_typed st = false := by
        unfold http1_checked_status_no_body_p_typed
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hnb, hst, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
      cases hasTe <;> cases hasCl <;> simp
  · refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    all_goals simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
      aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped, http1_checked_meta_write_typed,
      http1_checked_validate_http_version_typed, http1_checked_match_cl_name_p_typed,
      http1_checked_match_te_name_p_typed, http1_checked_match_chunked_val_p_typed,
      http1_checked_host_reg_char_p_typed, http1_checked_parse_port_loop_typed,
      http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed, http1_checked_find_rb_loop_typed, http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed, http1_checked_ipv6_step_typed, http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed, http1_checked_last_label_start_loop_typed, http1_checked_label_is_numeric_p_typed, http1_checked_host_last_label_numeric_p_typed, http1_checked_scan_reg_host_loop_typed,
      http1_checked_validate_host_val_p_typed,
      http1_checked_find_crlf_loop_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
      http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed, http1_checked_scan_method_loop_typed,
      http1_checked_scan_target_loop_typed, http1_checked_scan_hdr_colon_loop_typed, http1_checked_scan_hdr_colon_typed,
      http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed, http1_checked_trim_ows_right_loop_typed,
      http1_checked_trim_ows_right_typed, http1_checked_parse_cl_loop_typed, http1_checked_validate_field_line_typed,
      http1_checked_validate_headers_loop_typed, http1_checked_validate_status_line_typed,
      http1_checked_http1_validate_response_into_typed]

/-- Universal Streaming CRLF / Incomplete-EOF vs Bare-CR / Bare-LF Distinction:
    Over ANY buffer, offset `i < scanEnd`, `endp`, `rem ≥ 1`, and `capped`:
    (a) `\r` at `i = endp - 1` (more generally `endp ≤ i + 1`) ALWAYS returns `-2` (streaming EOF);
    (b) `\r` followed by any non-`\n` byte `< endp` ALWAYS returns `-3` (bare CR);
    (c) bare `\n` ALWAYS returns `-3`;
    (d) `\r\n` with `i + 2 ≤ scanEnd` and `i + 1 < endp` ALWAYS returns `i`;
    (e) Concrete end-to-end streaming trailing-CR (`-2`) vs bare-CR/LF (`-3`) witnesses. -/
theorem http1_crlf_streaming_eof_universal :
    (∀ buf i scanEnd endp rem capped, (hrem : 1 ≤ rem) → i < scanEnd →
      (http1_checked_get_u8_typed buf i = 13 → i = endp - 1 →
        http1_checked_find_crlf_loop_typed buf i scanEnd endp capped rem (by omega) = -2) ∧
      (http1_checked_get_u8_typed buf i = 13 → i + 1 < endp →
        http1_checked_get_u8_typed buf (i + 1) ≠ 10 →
        http1_checked_find_crlf_loop_typed buf i scanEnd endp capped rem (by omega) = -3) ∧
      (http1_checked_get_u8_typed buf i = 10 →
        http1_checked_find_crlf_loop_typed buf i scanEnd endp capped rem (by omega) = -3) ∧
      (http1_checked_get_u8_typed buf i = 13 → i + 1 < endp →
        http1_checked_get_u8_typed buf (i + 1) = 10 → i + 2 ≤ scanEnd →
        http1_checked_find_crlf_loop_typed buf i scanEnd endp capped rem (by omega) = i)) ∧
    -- Concrete streaming EOF (`-2`) vs bare-CR/LF (`-3`) end-to-end witnesses
    (http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r") 0 15 0 64 8 256 1024 = -2 ∧
     http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a\r") 0 24 0 64 8 256 1024 = -2 ∧
     http1_checked_http1_validate_chunked_typed (bytesOfStr "0\r") 0 2 0 64 1024 4 = -2 ∧
     http1_checked_http1_validate_chunked_typed (bytesOfStr "1\r\na\r") 0 5 0 64 1024 4 = -2 ∧
     http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\rX") 0 16 0 64 8 256 1024 = -3 ∧
     http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\n") 0 15 0 64 8 256 1024 = -3) := by
  refine ⟨?_, ?_⟩
  · intro buf i scanEnd endp rem capped hrem hlt
    refine ⟨?_, ?_, ?_, ?_⟩
    · intro hcr hend
      exact (http1_bare_crlf_impossible buf i scanEnd endp rem capped hrem hlt).2.2 hcr (by omega)
    · intro hcr hlt' hne
      exact (http1_bare_crlf_impossible buf i scanEnd endp rem capped hrem hlt).2.1 hcr hlt' hne
    · intro hlf
      exact (http1_bare_crlf_impossible buf i scanEnd endp rem capped hrem hlt).1 hlf
    · intro hcr hlt' hlf hsc
      unfold http1_checked_find_crlf_loop_typed
      simp only [show ¬ (rem ≤ 0) by omega, show ¬ (i ≥ scanEnd) by omega, hcr,
                 show ¬ ((13 : Int) = 10) by omega, show ¬ (i + 1 ≥ endp) by omega,
                 hlf, show ¬ (i + 2 > scanEnd) by omega, ↓reduceDIte]
  · refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
    all_goals simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
      aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped, http1_checked_meta_write_typed,
      http1_checked_validate_http_version_typed, http1_checked_match_cl_name_p_typed,
      http1_checked_match_te_name_p_typed, http1_checked_match_chunked_val_p_typed,
      http1_checked_host_reg_char_p_typed, http1_checked_parse_port_loop_typed,
      http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed, http1_checked_find_rb_loop_typed, http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed, http1_checked_ipv6_step_typed, http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed, http1_checked_last_label_start_loop_typed, http1_checked_label_is_numeric_p_typed, http1_checked_host_last_label_numeric_p_typed, http1_checked_scan_reg_host_loop_typed,
      http1_checked_validate_host_val_p_typed,
      http1_checked_find_crlf_loop_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
      http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed, http1_checked_scan_method_loop_typed,
      http1_checked_scan_target_loop_typed, http1_checked_scan_hdr_colon_loop_typed, http1_checked_scan_hdr_colon_typed,
      http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed, http1_checked_trim_ows_right_loop_typed,
      http1_checked_trim_ows_right_typed, http1_checked_parse_cl_loop_typed, http1_checked_validate_field_line_typed,
      http1_checked_validate_headers_loop_typed, http1_checked_scan_chunk_hex_end_typed,
      http1_checked_parse_chunk_hex_loop_typed, http1_checked_scan_tchar_end_loop_typed,
      http1_checked_scan_qstr_end_loop_typed, http1_checked_scan_one_chunk_ext_typed,
      http1_checked_validate_chunk_ext_loop_typed, http1_checked_parse_chunk_size_typed,
      http1_checked_validate_trailers_loop_typed, http1_checked_validate_chunked_loop_typed,
      http1_checked_http1_validate_request_into_typed, http1_checked_http1_validate_chunked_into_typed]

/-- Strict RFC 9112 / 9110 Request-Target `#`, `Host` Value, and Chunk Extension (`§7.1.1`) Validation:
    (a) Universal: `target-byte?` is exact (`VCHAR` excluding `# = 35`), and `scan-target-loop`
        ALWAYS returns `-5` on `#`;
    (b) Concrete request-target `#` rejection in both validator (`-5`) and request-line encoder
        (buffer unchanged);
    (c) Concrete strict `Host` value rejection (`"two words"`, `"good.com@evil.com/path"`,
        bad/zero/overflow/leading-zero/empty ports -> `-12`) vs valid `host:port` & `[::1]:443`;
    (d) Concrete RFC 9112 §7.1.1 chunk extensions: `"1;"`, `"1;foo=\"open"`, `"1;foo="` -> `-14`,
        while `"1 ;foo=bar"` and `"1;a=\"b\\\"c\""` are accepted. -/
theorem http1_target_host_and_chunk_ext_strict :
    (∀ b, http1_checked_target_byte_p_typed b = true ↔ (33 ≤ b ∧ b ≤ 126 ∧ b ≠ 35)) ∧
    (∀ buf st i cr mxt rem, (hrem : 1 ≤ rem) → i < cr →
      http1_checked_get_u8_typed buf i = 35 →
      http1_checked_scan_target_loop_typed buf st i cr mxt rem (by omega) = -5) ∧
    -- Request-target '#' rejection in validator (-5) and encoder (unchanged)
    (http1_checked_http1_validate_request_typed
       (bytesOfStr "GET /a#frag HTTP/1.1\r\nHost: a\r\n\r\n") 0 33 0 64 8 256 1024 = -5 ∧
     http1_checked_http1_encode_request_line_into_typed
       (bytesOfStr "GET") (bytesOfStr "/a#frag")
       [90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90] 0 =
       [90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90]) ∧
    -- Strict Host value rejection (-12) and valid Host acceptance
    (http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: two words\r\n\r\n") 0 35 0 64 8 256 1024 = -12 ∧
     http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: good.com@evil.com/path\r\n\r\n") 0 48 0 64 8 256 1024 = -12 ∧
     http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a:0\r\n\r\n") 0 29 0 64 8 256 1024 = -12 ∧
     http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a:65536\r\n\r\n") 0 33 0 64 8 256 1024 = -12 ∧
     http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a:080\r\n\r\n") 0 31 0 64 8 256 1024 = -12 ∧
     http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: a:\r\n\r\n") 0 28 0 64 8 256 1024 = -12 ∧
     http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: example.com:8080\r\n\r\n") 0 42 0 64 8 256 1024 = 42 ∧
     http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: [::1]:443\r\n\r\n") 0 35 0 64 8 256 1024 = 35) ∧
    -- RFC 9112 §7.1.1 chunk extensions: malformed -> -14, valid BWS/quoted-pair accepted
    (http1_checked_http1_validate_chunked_typed (bytesOfStr "1;\r\nA\r\n0\r\n\r\n") 0 12 0 64 1024 4 = -14 ∧
     http1_checked_http1_validate_chunked_typed (bytesOfStr "1;foo=\"open\r\nA\r\n0\r\n\r\n") 0 21 0 64 1024 4 = -14 ∧
     http1_checked_http1_validate_chunked_typed (bytesOfStr "1;foo=\r\nA\r\n0\r\n\r\n") 0 16 0 64 1024 4 = -14 ∧
     http1_checked_http1_validate_chunked_typed (bytesOfStr "1 ;foo=bar\r\nA\r\n0\r\n\r\n") 0 20 0 64 1024 4 = 20 ∧
     http1_checked_http1_validate_chunked_typed
       (bytesOfStr "1;a=\"b\\\"c\"\r\nA\r\n0\r\n\r\n") 0 20 0 64 1024 4 = 20) ∧
    -- Universal RFC 9112 Sec. 4 status-line rules (12-byte leniency, non-SP/short -> -5)
    (∀ buf pos cr flags,
      let ver := http1_checked_validate_http_version_typed buf pos (pos + 8) flags
      0 ≤ ver →
      (8 ≤ cr - pos → cr - pos < 12 →
        http1_checked_validate_status_line_typed buf pos cr flags = -5) ∧
      (12 ≤ cr - pos → http1_checked_get_u8_typed buf (pos + 8) ≠ 32 →
        http1_checked_validate_status_line_typed buf pos cr flags = -5) ∧
      (cr - pos = 12 → http1_checked_get_u8_typed buf (pos + 8) = 32 →
        let d0 := http1_checked_get_u8_typed buf (pos + 9)
        let d1 := http1_checked_get_u8_typed buf (pos + 10)
        let d2 := http1_checked_get_u8_typed buf (pos + 11)
        49 ≤ d0 → d0 ≤ 53 → 48 ≤ d1 → d1 ≤ 57 → 48 ≤ d2 → d2 ≤ 57 →
        http1_checked_validate_status_line_typed buf pos cr flags =
          ver * 1000 + ((d0 - 48) * 100 + (d1 - 48) * 10 + (d2 - 48))) ∧
      (12 ≤ cr - pos →
        let d0 := http1_checked_get_u8_typed buf (pos + 9)
        let d1 := http1_checked_get_u8_typed buf (pos + 10)
        let d2 := http1_checked_get_u8_typed buf (pos + 11)
        (d0 < 49 ∨ 53 < d0 ∨ d1 < 48 ∨ 57 < d1 ∨ d2 < 48 ∨ 57 < d2) →
        http1_checked_validate_status_line_typed buf pos cr flags = -5) ∧
      (12 < cr - pos → http1_checked_get_u8_typed buf (pos + 12) ≠ 32 →
        http1_checked_validate_status_line_typed buf pos cr flags = -5)) ∧
    -- Concrete status-line rejections: truncated version (-4) and invalid status (-5)
    (http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1.\r\n\r\n") 0 11 0 8 256 1024 = -4 ∧
     http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1\r\n\r\n") 0 10 0 8 256 1024 = -4 ∧
     http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1.1 200OK\r\n\r\n") 0 18 0 8 256 1024 = -5 ∧
     http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1.1 200\tOK\r\n\r\n") 0 19 0 8 256 1024 = -5 ∧
     http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1.1\t200\r\n\r\n") 0 16 0 8 256 1024 = -5 ∧
     http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1.1 20\r\n\r\n") 0 15 0 8 256 1024 = -5) ∧
    -- Concrete RFC 9112 Sec. 4 reason-phrase CTL/DEL (-5) and obs-text flag checks
    (http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1.1 200 \x01K\r\n\r\n") 0 19 0 8 256 1024 = -5 ∧
     http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1.1 200 K\x01\r\n\r\n") 0 19 2 8 256 1024 = -5 ∧
     http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1.1 200 \x7f\r\n\r\n") 0 18 0 8 256 1024 = -5 ∧
     http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1.1 200 \x80\r\n\r\n") 0 18 0 8 256 1024 = -5 ∧
     http1_checked_http1_validate_response_typed
       (bytesOfStr "HTTP/1.1 200 \x80\r\n\r\n") 0 18 2 8 256 1024 = 18) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro b
    unfold http1_checked_target_byte_p_typed http1_checked_http1_vchar_p_typed
    simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not, ge_iff_le]
    constructor <;> intro h <;> omega
  · intro buf st i cr mxt rem hrem hlt hhash
    unfold http1_checked_scan_target_loop_typed
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (i ≥ cr) by omega, hhash,
               show ¬ ((35 : Int) = 32) by omega,
               show http1_checked_target_byte_p_typed 35 = false by decide,
               Bool.not_false, ↓reduceDIte]
  · refine ⟨?_, ?_⟩
    all_goals simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
      aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped, http1_checked_meta_write_typed,
      http1_checked_validate_http_version_typed, http1_checked_match_cl_name_p_typed,
      http1_checked_match_te_name_p_typed, http1_checked_match_chunked_val_p_typed,
      http1_checked_host_reg_char_p_typed, http1_checked_parse_port_loop_typed,
      http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed, http1_checked_find_rb_loop_typed, http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed, http1_checked_ipv6_step_typed, http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed, http1_checked_last_label_start_loop_typed, http1_checked_label_is_numeric_p_typed, http1_checked_host_last_label_numeric_p_typed, http1_checked_scan_reg_host_loop_typed,
      http1_checked_validate_host_val_p_typed,
      http1_checked_find_crlf_loop_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
      http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed, http1_checked_scan_method_loop_typed,
      http1_checked_scan_target_loop_typed, http1_checked_scan_hdr_colon_loop_typed, http1_checked_scan_hdr_colon_typed,
      http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed, http1_checked_trim_ows_right_loop_typed,
      http1_checked_trim_ows_right_typed, http1_checked_parse_cl_loop_typed, http1_checked_validate_field_line_typed,
      http1_checked_validate_headers_loop_typed, http1_checked_http1_validate_request_into_typed,
      http1_checked_http1_encode_request_line_into_typed]
  · refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    all_goals simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
      aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped, http1_checked_meta_write_typed,
      http1_checked_validate_http_version_typed, http1_checked_match_cl_name_p_typed,
      http1_checked_match_te_name_p_typed, http1_checked_match_chunked_val_p_typed,
      http1_checked_host_reg_char_p_typed, http1_checked_parse_port_loop_typed,
      http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed, http1_checked_find_rb_loop_typed, http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed, http1_checked_ipv6_step_typed, http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed, http1_checked_last_label_start_loop_typed, http1_checked_label_is_numeric_p_typed, http1_checked_host_last_label_numeric_p_typed, http1_checked_scan_reg_host_loop_typed,
      http1_checked_validate_host_val_p_typed,
      http1_checked_find_crlf_loop_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
      http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed, http1_checked_scan_method_loop_typed,
      http1_checked_scan_target_loop_typed, http1_checked_scan_hdr_colon_loop_typed, http1_checked_scan_hdr_colon_typed,
      http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed, http1_checked_trim_ows_right_loop_typed,
      http1_checked_trim_ows_right_typed, http1_checked_parse_cl_loop_typed, http1_checked_validate_field_line_typed,
      http1_checked_validate_headers_loop_typed, http1_checked_http1_validate_request_into_typed]
  · refine ⟨?_, ?_, ?_, ?_, ?_⟩
    all_goals simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
      aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped, http1_checked_meta_write_typed,
      http1_checked_match_cl_name_p_typed, http1_checked_match_te_name_p_typed,
      http1_checked_find_crlf_loop_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
      http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed, http1_checked_scan_hdr_colon_loop_typed,
      http1_checked_scan_hdr_colon_typed, http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed,
      http1_checked_trim_ows_right_loop_typed, http1_checked_trim_ows_right_typed,
      http1_checked_validate_field_line_typed, http1_checked_scan_chunk_hex_end_typed,
      http1_checked_parse_chunk_hex_loop_typed, http1_checked_scan_tchar_end_loop_typed,
      http1_checked_scan_qstr_end_loop_typed, http1_checked_scan_one_chunk_ext_typed,
      http1_checked_validate_chunk_ext_loop_typed, http1_checked_parse_chunk_size_typed,
      http1_checked_validate_trailers_loop_typed, http1_checked_validate_chunked_loop_typed,
      http1_checked_http1_validate_chunked_into_typed]
  · intro buf pos cr flags ver hver
    have hvn : ¬ (http1_checked_validate_http_version_typed buf pos (pos + 8) flags < 0) := by
      dsimp only [ver] at hver; omega
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · intro h8 h12
      unfold http1_checked_validate_status_line_typed
      simp only [show ¬ (cr - pos < 8) by omega, hvn, h12, ↓reduceDIte]
    · intro h12 hsp
      unfold http1_checked_validate_status_line_typed
      simp only [show ¬ (cr - pos < 8) by omega, hvn, show ¬ (cr - pos < 12) by omega,
                 hsp, decide_false, Bool.not_false, ↓reduceDIte]
    · intro heq hsp d0 d1 d2 hd0a hd0b hd1a hd1b hd2a hd2b
      unfold http1_checked_validate_status_line_typed
      have hbad : ((((((decide (http1_checked_get_u8_typed buf (pos + 9) < 49) ||
          decide (http1_checked_get_u8_typed buf (pos + 9) > 53)) ||
          decide (http1_checked_get_u8_typed buf (pos + 10) < 48)) ||
          decide (http1_checked_get_u8_typed buf (pos + 10) > 57)) ||
          decide (http1_checked_get_u8_typed buf (pos + 11) < 48)) ||
          decide (http1_checked_get_u8_typed buf (pos + 11) > 57))) = false := by
        dsimp only [d0, d1, d2] at hd0a hd0b hd1a hd1b hd2a hd2b
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [heq, show ¬ ((12 : Int) < 8) by omega, hvn,
                 show ¬ ((12 : Int) < 12) by omega, hsp, decide_true, Bool.not_true,
                 Bool.false_eq_true, hbad, ↓reduceDIte]
      rfl
    · intro h12 d0 d1 d2 hbad_dig
      unfold http1_checked_validate_status_line_typed
      simp only [show ¬ (cr - pos < 8) by omega, hvn, show ¬ (cr - pos < 12) by omega,
                 ↓reduceDIte]
      by_cases hsp8 : http1_checked_get_u8_typed buf (pos + 8) = 32
      · have hdig : (((((decide (http1_checked_get_u8_typed buf (pos + 9) < 49) ||
            decide (http1_checked_get_u8_typed buf (pos + 9) > 53)) ||
            decide (http1_checked_get_u8_typed buf (pos + 10) < 48)) ||
            decide (http1_checked_get_u8_typed buf (pos + 10) > 57)) ||
            decide (http1_checked_get_u8_typed buf (pos + 11) < 48)) ||
            decide (http1_checked_get_u8_typed buf (pos + 11) > 57)) = true := by
          dsimp only [d0, d1, d2] at hbad_dig
          simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
        simp only [hsp8, decide_true, Bool.not_true, Bool.false_eq_true, hdig, ↓reduceDIte]
      · simp only [hsp8, decide_false, Bool.not_false, ↓reduceDIte]
    · intro hgt hsp12
      unfold http1_checked_validate_status_line_typed
      simp only [show ¬ (cr - pos < 8) by omega, hvn, show ¬ (cr - pos < 12) by omega,
                 ↓reduceDIte]
      by_cases hsp8 : http1_checked_get_u8_typed buf (pos + 8) = 32
      · simp only [hsp8, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        by_cases hdig : (((((decide (http1_checked_get_u8_typed buf (pos + 9) < 49) ||
            decide (http1_checked_get_u8_typed buf (pos + 9) > 53)) ||
            decide (http1_checked_get_u8_typed buf (pos + 10) < 48)) ||
            decide (http1_checked_get_u8_typed buf (pos + 10) > 57)) ||
            decide (http1_checked_get_u8_typed buf (pos + 11) < 48)) ||
            decide (http1_checked_get_u8_typed buf (pos + 11) > 57)) = true
        · simp only [hdig, ↓reduceDIte]
        · simp only [hdig, show ¬ (cr - pos = 12) by omega, hsp12, decide_false,
                     Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
      · simp only [hsp8, decide_false, Bool.not_false, ↓reduceDIte]
  · refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
    all_goals simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped,
      aU8VecMakeTyped, aU8Wrap, aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped,
      aI64VecMakeTyped, http1_checked_meta_write_typed,
      http1_checked_validate_http_version_typed, http1_checked_find_crlf_loop_typed,
      http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed,
      http1_checked_validate_status_line_typed,
      http1_checked_http1_validate_response_into_typed]
  · refine ⟨?_, ?_, ?_, ?_, ?_⟩
    all_goals simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped,
      aU8VecMakeTyped, aU8Wrap, aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped,
      aI64VecMakeTyped, http1_checked_meta_write_typed,
      http1_checked_validate_http_version_typed, http1_checked_find_crlf_loop_typed,
      http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed,
      http1_checked_validate_headers_loop_typed,
      http1_checked_validate_status_line_typed,
      http1_checked_http1_validate_response_into_typed]

/-- Predicate asserting two metadata vectors agree on all 8 HTTP/1.1 metadata slots. -/
def MetaSlotsEq (m1 m2 : List Int) : Prop :=
  http1_checked_http1_meta_rc_typed m1 = http1_checked_http1_meta_rc_typed m2 ∧
  http1_checked_http1_meta_hdr_count_typed m1 = http1_checked_http1_meta_hdr_count_typed m2 ∧
  http1_checked_http1_meta_body_mode_typed m1 = http1_checked_http1_meta_body_mode_typed m2 ∧
  http1_checked_http1_meta_content_length_typed m1 = http1_checked_http1_meta_content_length_typed m2 ∧
  http1_checked_http1_meta_status_or_mlen_typed m1 = http1_checked_http1_meta_status_or_mlen_typed m2 ∧
  http1_checked_http1_meta_target_start_typed m1 = http1_checked_http1_meta_target_start_typed m2 ∧
  http1_checked_http1_meta_target_end_typed m1 = http1_checked_http1_meta_target_end_typed m2 ∧
  http1_checked_http1_meta_body_start_typed m1 = http1_checked_http1_meta_body_start_typed m2

private theorem meta_err_len (mt : List Int) (rc : Int) :
    aI64VecLenTyped (http1_checked_meta_err_typed mt rc) = aI64VecLenTyped mt :=
  meta_write_len mt rc 0 0 0 0 0 0 0

private theorem meta_write_indep (mt1 mt2 : List Int)
    (h1 : 8 ≤ aI64VecLenTyped mt1) (h2 : 8 ≤ aI64VecLenTyped mt2)
    (s0 s1 s2 s3 s4 s5 s6 s7 : Int) :
    MetaSlotsEq
      (http1_checked_meta_write_typed mt1 s0 s1 s2 s3 s4 s5 s6 s7)
      (http1_checked_meta_write_typed mt2 s0 s1 s2 s3 s4 s5 s6 s7) := by
  have a := meta_write_slots mt1 h1 s0 s1 s2 s3 s4 s5 s6 s7
  have b := meta_write_slots mt2 h2 s0 s1 s2 s3 s4 s5 s6 s7
  exact ⟨by rw [a.2.1, b.2.1], by rw [a.2.2.1, b.2.2.1], by rw [a.2.2.2.1, b.2.2.2.1],
         by rw [a.2.2.2.2.1, b.2.2.2.2.1], by rw [a.2.2.2.2.2.1, b.2.2.2.2.2.1],
         by rw [a.2.2.2.2.2.2.1, b.2.2.2.2.2.2.1], by rw [a.2.2.2.2.2.2.2.1, b.2.2.2.2.2.2.2.1],
         by rw [a.2.2.2.2.2.2.2.2, b.2.2.2.2.2.2.2.2]⟩

private theorem meta_err_indep (mt1 mt2 : List Int)
    (h1 : 8 ≤ aI64VecLenTyped mt1) (h2 : 8 ≤ aI64VecLenTyped mt2) (rc : Int) :
    MetaSlotsEq (http1_checked_meta_err_typed mt1 rc) (http1_checked_meta_err_typed mt2 rc) :=
  meta_write_indep mt1 mt2 h1 h2 rc 0 0 0 0 0 0 0

private theorem meta_len_dite {p : Prop} [Decidable p] {a : p → List Int} {b : ¬ p → List Int} {n : Int}
    (ha : ∀ h, aI64VecLenTyped (a h) = n) (hb : ∀ h, aI64VecLenTyped (b h) = n) :
    aI64VecLenTyped (if h : p then a h else b h) = n := by
  by_cases h : p
  · simp only [h, ↓reduceDIte]; exact ha h
  · simp only [h, ↓reduceDIte]; exact hb h

private theorem meta_slots_dite {p : Prop} [Decidable p]
    {a1 a2 : p → List Int} {b1 b2 : ¬ p → List Int}
    (ha : ∀ h, MetaSlotsEq (a1 h) (a2 h)) (hb : ∀ h, MetaSlotsEq (b1 h) (b2 h)) :
    MetaSlotsEq (if h : p then a1 h else b1 h) (if h : p then a2 h else b2 h) := by
  by_cases h : p
  · simp only [h, ↓reduceDIte]; exact ha h
  · simp only [h, ↓reduceDIte]; exact hb h

private theorem validate_headers_loop_meta_len_indep (k : Nat) :
    ∀ (buf : List Int) (pos scanEnd endp : Int) (capped isReq : Bool) (ver : Int) (allowObs : Bool)
      (maxHdrs maxBody hdrCnt : Int) (hasCl : Bool) (clVal : Int) (hasTe : Bool)
      (hostCnt s4 s5 s6 : Int) (mt1 mt2 : List Int),
      aI64VecLenTyped
        (http1_checked_validate_headers_loop_typed buf pos scanEnd endp capped isReq ver allowObs
          maxHdrs maxBody hdrCnt hasCl clVal hasTe hostCnt s4 s5 s6 (↑k) mt1 (by omega)) =
        aI64VecLenTyped mt1 ∧
      (8 ≤ aI64VecLenTyped mt1 → 8 ≤ aI64VecLenTyped mt2 →
        MetaSlotsEq
          (http1_checked_validate_headers_loop_typed buf pos scanEnd endp capped isReq ver allowObs
            maxHdrs maxBody hdrCnt hasCl clVal hasTe hostCnt s4 s5 s6 (↑k) mt1 (by omega))
          (http1_checked_validate_headers_loop_typed buf pos scanEnd endp capped isReq ver allowObs
            maxHdrs maxBody hdrCnt hasCl clVal hasTe hostCnt s4 s5 s6 (↑k) mt2 (by omega))) := by
  induction k with
  | zero =>
    intro buf pos scanEnd endp capped isReq ver allowObs maxHdrs maxBody hdrCnt hasCl clVal hasTe hostCnt s4 s5 s6 mt1 mt2
    unfold http1_checked_validate_headers_loop_typed
    simp only [show (↑(0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    exact ⟨meta_err_len _ _, fun h1 h2 => meta_err_indep mt1 mt2 h1 h2 _⟩
  | succ m ih =>
    intro buf pos scanEnd endp capped isReq ver allowObs maxHdrs maxBody hdrCnt hasCl clVal hasTe hostCnt s4 s5 s6 mt1 mt2
    have hpos : ¬ ((↑(m + 1) : Int) ≤ 0) := by omega
    have hstep : (↑(m + 1) : Int) - 1 = (↑m : Int) := by omega
    constructor
    · unfold http1_checked_validate_headers_loop_typed
      simp only [hpos, ↓reduceDIte]
      repeat' (first
        | (with_reducible apply meta_len_dite <;> intro _)
        | with_reducible exact meta_err_len _ _
        | with_reducible exact meta_write_len _ _ _ _ _ _ _ _ _
        | (simpa only [hstep] using (ih buf _ scanEnd endp capped isReq ver allowObs maxHdrs maxBody _ _ _ _ _ s4 s5 s6 mt1 mt2).1))
    · intro h1 h2
      rw [http1_checked_validate_headers_loop_typed, http1_checked_validate_headers_loop_typed]
      simp only [hpos, ↓reduceDIte]
      repeat' (first
        | (with_reducible apply meta_slots_dite <;> intro _)
        | with_reducible exact meta_err_indep mt1 mt2 h1 h2 _
        | with_reducible exact meta_write_indep mt1 mt2 h1 h2 _ _ _ _ _ _ _ _
        | (simpa only [hstep] using (ih buf _ scanEnd endp capped isReq ver allowObs maxHdrs maxBody _ _ _ _ _ s4 s5 s6 mt1 mt2).2 h1 h2))

private theorem validate_headers_loop_meta_len_int
    (buf : List Int) (pos scanEnd endp : Int) (capped isReq : Bool) (ver : Int) (allowObs : Bool)
    (maxHdrs maxBody hdrCnt : Int) (hasCl : Bool) (clVal : Int) (hasTe : Bool)
    (hostCnt s4 s5 s6 rem : Int) (hrem : rem ≥ 0) (mt : List Int) :
    aI64VecLenTyped
      (http1_checked_validate_headers_loop_typed buf pos scanEnd endp capped isReq ver allowObs
        maxHdrs maxBody hdrCnt hasCl clVal hasTe hostCnt s4 s5 s6 rem mt hrem) =
      aI64VecLenTyped mt := by
  obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le hrem
  subst hk
  exact (validate_headers_loop_meta_len_indep k buf pos scanEnd endp capped isReq ver allowObs
    maxHdrs maxBody hdrCnt hasCl clVal hasTe hostCnt s4 s5 s6 mt mt).1

private theorem validate_headers_loop_meta_indep_int
    (buf : List Int) (pos scanEnd endp : Int) (capped isReq : Bool) (ver : Int) (allowObs : Bool)
    (maxHdrs maxBody hdrCnt : Int) (hasCl : Bool) (clVal : Int) (hasTe : Bool)
    (hostCnt s4 s5 s6 rem : Int) (hrem : rem ≥ 0) (mt1 mt2 : List Int)
    (h1 : 8 ≤ aI64VecLenTyped mt1) (h2 : 8 ≤ aI64VecLenTyped mt2) :
    MetaSlotsEq
      (http1_checked_validate_headers_loop_typed buf pos scanEnd endp capped isReq ver allowObs
        maxHdrs maxBody hdrCnt hasCl clVal hasTe hostCnt s4 s5 s6 rem mt1 hrem)
      (http1_checked_validate_headers_loop_typed buf pos scanEnd endp capped isReq ver allowObs
        maxHdrs maxBody hdrCnt hasCl clVal hasTe hostCnt s4 s5 s6 rem mt2 hrem) := by
  obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le hrem
  subst hk
  exact (validate_headers_loop_meta_len_indep k buf pos scanEnd endp capped isReq ver allowObs
    maxHdrs maxBody hdrCnt hasCl clVal hasTe hostCnt s4 s5 s6 mt1 mt2).2 h1 h2

private theorem validate_trailers_loop_meta_len_indep (k : Nat) :
    ∀ (buf : List Int) (pos endp : Int) (allowObs : Bool)
      (maxTr tcnt total chunks startPos : Int) (mt1 mt2 : List Int),
      aI64VecLenTyped
        (http1_checked_validate_trailers_loop_typed buf pos endp allowObs maxTr tcnt total chunks
          startPos (↑k) mt1 (by omega)) =
        aI64VecLenTyped mt1 ∧
      (8 ≤ aI64VecLenTyped mt1 → 8 ≤ aI64VecLenTyped mt2 →
        MetaSlotsEq
          (http1_checked_validate_trailers_loop_typed buf pos endp allowObs maxTr tcnt total chunks
            startPos (↑k) mt1 (by omega))
          (http1_checked_validate_trailers_loop_typed buf pos endp allowObs maxTr tcnt total chunks
            startPos (↑k) mt2 (by omega))) := by
  induction k with
  | zero =>
    intro buf pos endp allowObs maxTr tcnt total chunks startPos mt1 mt2
    unfold http1_checked_validate_trailers_loop_typed
    simp only [show (↑(0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    exact ⟨meta_err_len _ _, fun h1 h2 => meta_err_indep mt1 mt2 h1 h2 _⟩
  | succ m ih =>
    intro buf pos endp allowObs maxTr tcnt total chunks startPos mt1 mt2
    have hpos : ¬ ((↑(m + 1) : Int) ≤ 0) := by omega
    have hstep : (↑(m + 1) : Int) - 1 = (↑m : Int) := by omega
    constructor
    · unfold http1_checked_validate_trailers_loop_typed
      simp only [hpos, ↓reduceDIte]
      repeat' (first
        | (with_reducible apply meta_len_dite <;> intro _)
        | with_reducible exact meta_err_len _ _
        | with_reducible exact meta_write_len _ _ _ _ _ _ _ _ _
        | (simpa only [hstep] using (ih buf _ endp allowObs maxTr _ total chunks startPos mt1 mt2).1))
    · intro h1 h2
      rw [http1_checked_validate_trailers_loop_typed, http1_checked_validate_trailers_loop_typed]
      simp only [hpos, ↓reduceDIte]
      repeat' (first
        | (with_reducible apply meta_slots_dite <;> intro _)
        | with_reducible exact meta_err_indep mt1 mt2 h1 h2 _
        | with_reducible exact meta_write_indep mt1 mt2 h1 h2 _ _ _ _ _ _ _ _
        | (simpa only [hstep] using (ih buf _ endp allowObs maxTr _ total chunks startPos mt1 mt2).2 h1 h2))

private theorem validate_trailers_loop_meta_len_int
    (buf : List Int) (pos endp : Int) (allowObs : Bool)
    (maxTr tcnt total chunks startPos rem : Int) (hrem : rem ≥ 0) (mt : List Int) :
    aI64VecLenTyped
      (http1_checked_validate_trailers_loop_typed buf pos endp allowObs maxTr tcnt total chunks
        startPos rem mt hrem) =
      aI64VecLenTyped mt := by
  obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le hrem
  subst hk
  exact (validate_trailers_loop_meta_len_indep k buf pos endp allowObs maxTr tcnt total chunks
    startPos mt mt).1

private theorem validate_trailers_loop_meta_indep_int
    (buf : List Int) (pos endp : Int) (allowObs : Bool)
    (maxTr tcnt total chunks startPos rem : Int) (hrem : rem ≥ 0) (mt1 mt2 : List Int)
    (h1 : 8 ≤ aI64VecLenTyped mt1) (h2 : 8 ≤ aI64VecLenTyped mt2) :
    MetaSlotsEq
      (http1_checked_validate_trailers_loop_typed buf pos endp allowObs maxTr tcnt total chunks
        startPos rem mt1 hrem)
      (http1_checked_validate_trailers_loop_typed buf pos endp allowObs maxTr tcnt total chunks
        startPos rem mt2 hrem) := by
  obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le hrem
  subst hk
  exact (validate_trailers_loop_meta_len_indep k buf pos endp allowObs maxTr tcnt total chunks
    startPos mt1 mt2).2 h1 h2

private theorem validate_chunked_loop_meta_len_indep (k : Nat) :
    ∀ (buf : List Int) (cur endp : Int) (allowObs : Bool)
      (maxChunk maxTotal maxTr total chunks startPos : Int) (mt1 mt2 : List Int),
      aI64VecLenTyped
        (http1_checked_validate_chunked_loop_typed buf cur endp allowObs maxChunk maxTotal maxTr
          total chunks startPos (↑k) mt1 (by omega)) =
        aI64VecLenTyped mt1 ∧
      (8 ≤ aI64VecLenTyped mt1 → 8 ≤ aI64VecLenTyped mt2 →
        MetaSlotsEq
          (http1_checked_validate_chunked_loop_typed buf cur endp allowObs maxChunk maxTotal maxTr
            total chunks startPos (↑k) mt1 (by omega))
          (http1_checked_validate_chunked_loop_typed buf cur endp allowObs maxChunk maxTotal maxTr
            total chunks startPos (↑k) mt2 (by omega))) := by
  induction k with
  | zero =>
    intro buf cur endp allowObs maxChunk maxTotal maxTr total chunks startPos mt1 mt2
    unfold http1_checked_validate_chunked_loop_typed
    simp only [show (↑(0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    exact ⟨meta_err_len _ _, fun h1 h2 => meta_err_indep mt1 mt2 h1 h2 _⟩
  | succ m ih =>
    intro buf cur endp allowObs maxChunk maxTotal maxTr total chunks startPos mt1 mt2
    have hpos : ¬ ((↑(m + 1) : Int) ≤ 0) := by omega
    have hstep : (↑(m + 1) : Int) - 1 = (↑m : Int) := by omega
    constructor
    · unfold http1_checked_validate_chunked_loop_typed
      simp only [hpos, ↓reduceDIte]
      repeat' (first
        | (with_reducible apply meta_len_dite <;> intro _)
        | with_reducible exact meta_err_len _ _
        | with_reducible exact validate_trailers_loop_meta_len_int _ _ _ _ _ _ _ _ _ _ _ _
        | (simpa only [hstep] using (ih buf _ endp allowObs maxChunk maxTotal maxTr _ _ startPos mt1 mt2).1))
    · intro h1 h2
      rw [http1_checked_validate_chunked_loop_typed, http1_checked_validate_chunked_loop_typed]
      simp only [hpos, ↓reduceDIte]
      repeat' (first
        | (with_reducible apply meta_slots_dite <;> intro _)
        | with_reducible exact meta_err_indep mt1 mt2 h1 h2 _
        | with_reducible exact validate_trailers_loop_meta_indep_int _ _ _ _ _ _ _ _ _ _ _ _ _ h1 h2
        | (simpa only [hstep] using (ih buf _ endp allowObs maxChunk maxTotal maxTr _ _ startPos mt1 mt2).2 h1 h2))

private theorem validate_chunked_loop_meta_len_int
    (buf : List Int) (cur endp : Int) (allowObs : Bool)
    (maxChunk maxTotal maxTr total chunks startPos rem : Int) (hrem : rem ≥ 0) (mt : List Int) :
    aI64VecLenTyped
      (http1_checked_validate_chunked_loop_typed buf cur endp allowObs maxChunk maxTotal maxTr
        total chunks startPos rem mt hrem) =
      aI64VecLenTyped mt := by
  obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le hrem
  subst hk
  exact (validate_chunked_loop_meta_len_indep k buf cur endp allowObs maxChunk maxTotal maxTr
    total chunks startPos mt mt).1

private theorem validate_chunked_loop_meta_indep_int
    (buf : List Int) (cur endp : Int) (allowObs : Bool)
    (maxChunk maxTotal maxTr total chunks startPos rem : Int) (hrem : rem ≥ 0) (mt1 mt2 : List Int)
    (h1 : 8 ≤ aI64VecLenTyped mt1) (h2 : 8 ≤ aI64VecLenTyped mt2) :
    MetaSlotsEq
      (http1_checked_validate_chunked_loop_typed buf cur endp allowObs maxChunk maxTotal maxTr
        total chunks startPos rem mt1 hrem)
      (http1_checked_validate_chunked_loop_typed buf cur endp allowObs maxChunk maxTotal maxTr
        total chunks startPos rem mt2 hrem) := by
  obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le hrem
  subst hk
  exact (validate_chunked_loop_meta_len_indep k buf cur endp allowObs maxChunk maxTotal maxTr
    total chunks startPos mt1 mt2).2 h1 h2

/-- Universal `-into` Metadata Reuse, Length Preservation, Undersized Rejection, and Nonzero-Offset
    Span-Bounds Witnesses:
    For ALL 3 `-into` validators (request, response, chunked) and ANY buffer, offset, flags, caps:
    (a) Universal: `mt.length` is ALWAYS preserved;
    (b) Universal: `aI64VecLenTyped mt < 8` ALWAYS returns `rc = -1`;
    (c) Universal: whenever `8 ≤ aI64VecLenTyped mt1` and `8 ≤ aI64VecLenTyped mt2`, ALL 8 output
        metadata slots are completely independent of arbitrary prior garbage in `mt1` vs `mt2`;
    (d) Concrete nonzero-offset request/response/chunked span-bounds & dirty-meta reuse witnesses. -/
theorem http1_into_reused_meta_and_nonzero_offset_universal :
    -- (a) Universal length preservation across all 3 -into validators
    (∀ buf off n pos endp fl mxt mh mhb mb mc mtr mt,
      aI64VecLenTyped (http1_checked_http1_validate_request_into_typed buf off n fl mxt mh mhb mb mt) = aI64VecLenTyped mt ∧
      aI64VecLenTyped (http1_checked_http1_validate_response_into_typed buf off n fl mh mhb mb mt) = aI64VecLenTyped mt ∧
      aI64VecLenTyped (http1_checked_http1_validate_chunked_into_typed buf pos endp fl mc mb mtr mt) = aI64VecLenTyped mt) ∧
    -- (b) Universal undersized metadata rejection (< 8 -> -1)
    (∀ buf off n pos endp fl mxt mh mhb mb mc mtr mt, aI64VecLenTyped mt < 8 →
      http1_checked_http1_meta_rc_typed (http1_checked_http1_validate_request_into_typed buf off n fl mxt mh mhb mb mt) = -1 ∧
      http1_checked_http1_meta_rc_typed (http1_checked_http1_validate_response_into_typed buf off n fl mh mhb mb mt) = -1 ∧
      http1_checked_http1_meta_rc_typed (http1_checked_http1_validate_chunked_into_typed buf pos endp fl mc mb mtr mt) = -1) ∧
    -- (c) Universal 8-slot independence from arbitrary prior garbage in mt1 vs mt2 (len >= 8)
    (∀ buf off n pos endp fl mxt mh mhb mb mc mtr mt1 mt2,
      8 ≤ aI64VecLenTyped mt1 → 8 ≤ aI64VecLenTyped mt2 →
      MetaSlotsEq
        (http1_checked_http1_validate_request_into_typed buf off n fl mxt mh mhb mb mt1)
        (http1_checked_http1_validate_request_into_typed buf off n fl mxt mh mhb mb mt2) ∧
      MetaSlotsEq
        (http1_checked_http1_validate_response_into_typed buf off n fl mh mhb mb mt1)
        (http1_checked_http1_validate_response_into_typed buf off n fl mh mhb mb mt2) ∧
      MetaSlotsEq
        (http1_checked_http1_validate_chunked_into_typed buf pos endp fl mc mb mtr mt1)
        (http1_checked_http1_validate_chunked_into_typed buf pos endp fl mc mb mtr mt2)) ∧
    -- (d) Concrete nonzero-offset & dirty-meta reuse witnesses + span-bounds failures
    ((let dirty : List Int := [999, 888, 777, 666, 555, 444, 333, 222]
      let b := bytesOfStr "XXXXXGET /p HTTP/1.1\r\nHost: a\r\n\r\nYYY"
      let m := http1_checked_http1_validate_request_into_typed b 5 28 0 64 8 256 1024 dirty
      http1_checked_http1_meta_rc_typed m = 33 ∧
      http1_checked_http1_meta_hdr_count_typed m = 1 ∧
      http1_checked_http1_meta_body_mode_typed m = 0 ∧
      http1_checked_http1_meta_content_length_typed m = 0 ∧
      http1_checked_http1_meta_status_or_mlen_typed m = 3 ∧
      http1_checked_http1_meta_target_start_typed m = 9 ∧
      http1_checked_http1_meta_target_end_typed m = 11 ∧
      http1_checked_http1_meta_body_start_typed m = 33) ∧
     (let dirty : List Int := [-99, 77, 66, 55, 44, 33, 22, 11]
      let b := bytesOfStr "ZZZZHTTP/1.1 200 OK\r\nContent-Length: 3\r\n\r\nabc"
      let m := http1_checked_http1_validate_response_into_typed b 4 41 0 8 256 1024 dirty
      http1_checked_http1_meta_rc_typed m = 42 ∧
      http1_checked_http1_meta_hdr_count_typed m = 1 ∧
      http1_checked_http1_meta_body_mode_typed m = 1 ∧
      http1_checked_http1_meta_content_length_typed m = 3 ∧
      http1_checked_http1_meta_status_or_mlen_typed m = 200 ∧
      http1_checked_http1_meta_body_start_typed m = 42) ∧
     (let dirty : List Int := [1, 2, 3, 4, 5, 6, 7, 8]
      let b := bytesOfStr "PPP5\r\nhello\r\n0\r\n\r\nQQQ"
      let m := http1_checked_http1_validate_chunked_into_typed b 3 18 0 64 1024 4 dirty
      http1_checked_http1_meta_rc_typed m = 18 ∧
      http1_checked_http1_meta_hdr_count_typed m = 0 ∧
      http1_checked_http1_meta_body_mode_typed m = 2 ∧
      http1_checked_http1_meta_content_length_typed m = 5 ∧
      http1_checked_http1_meta_status_or_mlen_typed m = 1 ∧
      http1_checked_http1_meta_body_start_typed m = 3) ∧
     http1_checked_http1_validate_request_typed (bytesOfStr "XXXXXGET /p HTTP/1.1\r\nHost: a\r\n\r\n") 6 28 0 64 8 256 1024 = -1 ∧
     http1_checked_http1_validate_chunked_typed (bytesOfStr "PPP5\r\nhello\r\n0\r\n\r\n") 10 5 0 64 1024 4 = -1) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro buf off n pos endp fl mxt mh mhb mb mc mtr mt
    refine ⟨?_, ?_, ?_⟩
    · unfold http1_checked_http1_validate_request_into_typed; dsimp only
      repeat' (first
        | (with_reducible apply meta_len_dite <;> intro _)
        | with_reducible exact meta_err_len _ _
        | with_reducible exact validate_headers_loop_meta_len_int _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _)
    · unfold http1_checked_http1_validate_response_into_typed; dsimp only
      repeat' (first
        | (with_reducible apply meta_len_dite <;> intro _)
        | with_reducible exact meta_err_len _ _
        | with_reducible exact validate_headers_loop_meta_len_int _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _)
    · unfold http1_checked_http1_validate_chunked_into_typed; dsimp only
      repeat' (first
        | (with_reducible apply meta_len_dite <;> intro _)
        | with_reducible exact meta_err_len _ _
        | with_reducible exact validate_chunked_loop_meta_len_int _ _ _ _ _ _ _ _ _ _ _ _ _)
  · intro buf off n pos endp fl mxt mh mhb mb mc mtr mt hsmall
    exact http1_meta_undersized_rejected buf off n pos endp fl mxt mh mhb mb mc mtr mt hsmall
  · intro buf off n pos endp fl mxt mh mhb mb mc mtr mt1 mt2 h1 h2
    have hn1 : ¬ (aI64VecLenTyped mt1 < 8) := by omega
    have hn2 : ¬ (aI64VecLenTyped mt2 < 8) := by omega
    refine ⟨?_, ?_, ?_⟩
    · unfold http1_checked_http1_validate_request_into_typed
      simp only [hn1, hn2, ↓reduceDIte]
      repeat' (first
        | (with_reducible apply meta_slots_dite <;> intro _)
        | with_reducible exact meta_err_indep mt1 mt2 h1 h2 _
        | with_reducible exact validate_headers_loop_meta_indep_int _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ h1 h2)
    · unfold http1_checked_http1_validate_response_into_typed
      simp only [hn1, hn2, ↓reduceDIte]
      repeat' (first
        | (with_reducible apply meta_slots_dite <;> intro _)
        | with_reducible exact meta_err_indep mt1 mt2 h1 h2 _
        | with_reducible exact validate_headers_loop_meta_indep_int _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ h1 h2)
    · unfold http1_checked_http1_validate_chunked_into_typed
      simp only [hn1, hn2, ↓reduceDIte]
      repeat' (first
        | (with_reducible apply meta_slots_dite <;> intro _)
        | with_reducible exact meta_err_indep mt1 mt2 h1 h2 _
        | with_reducible exact validate_chunked_loop_meta_indep_int _ _ _ _ _ _ _ _ _ _ _ _ _ _ h1 h2)
  · refine ⟨?_, ?_, ?_, ?_, ?_⟩
    all_goals simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
      aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped, http1_checked_meta_write_typed,
      http1_checked_validate_http_version_typed, http1_checked_match_cl_name_p_typed,
      http1_checked_match_te_name_p_typed, http1_checked_match_chunked_val_p_typed,
      http1_checked_host_reg_char_p_typed, http1_checked_parse_port_loop_typed,
      http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed, http1_checked_find_rb_loop_typed, http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed, http1_checked_ipv6_step_typed, http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed, http1_checked_last_label_start_loop_typed, http1_checked_label_is_numeric_p_typed, http1_checked_host_last_label_numeric_p_typed, http1_checked_scan_reg_host_loop_typed,
      http1_checked_validate_host_val_p_typed,
      http1_checked_find_crlf_loop_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
      http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed, http1_checked_scan_method_loop_typed,
      http1_checked_scan_target_loop_typed, http1_checked_scan_hdr_colon_loop_typed, http1_checked_scan_hdr_colon_typed,
      http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed, http1_checked_trim_ows_right_loop_typed,
      http1_checked_trim_ows_right_typed, http1_checked_parse_cl_loop_typed, http1_checked_validate_field_line_typed,
      http1_checked_validate_headers_loop_typed, http1_checked_scan_chunk_hex_end_typed,
      http1_checked_parse_chunk_hex_loop_typed, http1_checked_scan_tchar_end_loop_typed,
      http1_checked_scan_qstr_end_loop_typed, http1_checked_scan_one_chunk_ext_typed,
      http1_checked_validate_chunk_ext_loop_typed, http1_checked_parse_chunk_size_typed,
      http1_checked_validate_trailers_loop_typed, http1_checked_validate_chunked_loop_typed,
      http1_checked_validate_status_line_typed, http1_checked_http1_validate_request_into_typed,
      http1_checked_http1_validate_response_into_typed, http1_checked_http1_validate_chunked_into_typed]

/-- Universal Bracketed `Host` Gating and Ambiguous-Numeric `Host` Rejection:
    (a) For ANY `buf`, `vs < ve` starting with `'['` (`91`), if `validate-host-val? buf vs ve = true`,
        then `rb = find-rb-loop buf (vs + 1) ve (ve - (vs + 1))` satisfies `0 ≤ rb` AND
        `host-ipv6-valid? buf (vs + 1) rb = true` (every accepted bracketed Host must satisfy
        the `host-ipv6-valid?` guard; concrete RFC 3986 IPv6 grammar witnesses live in
        `http1_host_ipv6_and_numeric_witnesses`);
    (b) For ANY `buf`, `vs < ve` NOT starting with `'['`, if `cp = scan-reg-host-loop buf vs vs ve (ve - vs)`
        satisfies `0 ≤ cp`, `host-ipv4-valid? buf vs cp = false`, and either
        `all-digit-loop buf vs cp true (cp - vs) = true` or `host-last-label-numeric? buf vs cp = true`,
        then `validate-host-val? buf vs ve = false` (ambiguous hex/octal/decimal numeric hosts
        are universally rejected);
    (c) For ANY request `Host` header line whose trimmed value fails `validate-host-val?`,
        `validate-field-line` universally returns `-12`. -/
theorem http1_host_bracket_ipv6_universal :
    (∀ buf vs ve, (hlt : vs < ve) →
      http1_checked_get_u8_typed buf vs = 91 →
      http1_checked_validate_host_val_p_typed buf vs ve = true →
      let rb := http1_checked_find_rb_loop_typed buf (vs + 1) ve (ve - (vs + 1)) (by omega)
      0 ≤ rb ∧ http1_checked_host_ipv6_valid_p_typed buf (vs + 1) rb = true) ∧
    (∀ buf vs ve, (hlt : vs < ve) →
      http1_checked_get_u8_typed buf vs ≠ 91 →
      let cp := http1_checked_scan_reg_host_loop_typed buf vs vs ve (ve - vs) (by omega)
      0 ≤ cp →
      (hvle : vs ≤ cp) →
      http1_checked_host_ipv4_valid_p_typed buf vs cp = false →
      (http1_checked_all_digit_loop_typed buf vs cp true (cp - vs) (by omega) = true ∨
       http1_checked_host_last_label_numeric_p_typed buf vs cp = true) →
      http1_checked_validate_host_val_p_typed buf vs ve = false) ∧
    (∀ buf pos cr ver status allowObs maxBody hasCl hasTe hostCnt,
      0 ≤ http1_checked_scan_hdr_colon_typed buf pos cr →
      http1_checked_scan_hdr_colon_typed buf pos cr < cr →
      http1_checked_all_fval_p_typed buf
        (http1_checked_scan_hdr_colon_typed buf pos cr + 1) cr allowObs = true →
      http1_checked_classify_hdr_name_typed buf pos
        (http1_checked_scan_hdr_colon_typed buf pos cr) = 3 →
      (let colon := http1_checked_scan_hdr_colon_typed buf pos cr
       let vs := http1_checked_trim_ows_left_typed buf (colon + 1) cr
       let ve := http1_checked_trim_ows_right_typed buf vs cr
       http1_checked_validate_host_val_p_typed buf vs ve = false →
       http1_checked_validate_field_line_typed buf pos cr false true ver status allowObs maxBody
         hasCl hasTe hostCnt = -12)) := by
  refine ⟨?_, ?_, ?_⟩
  · intro buf vs ve hlt h91 hval
    unfold http1_checked_validate_host_val_p_typed at hval
    simp only [show ¬ (vs ≥ ve) by omega, h91, ↓reduceDIte] at hval
    dsimp only
    generalize http1_checked_find_rb_loop_typed buf (vs + 1) ve (ve - (vs + 1)) (by omega) = rb at hval ⊢
    by_cases hrb : rb < 0
    · simp only [hrb, ↓reduceDIte] at hval; cases hval
    · simp only [hrb, ↓reduceDIte] at hval
      by_cases hip6 : http1_checked_host_ipv6_valid_p_typed buf (vs + 1) rb = true
      · exact ⟨by omega, hip6⟩
      · simp only [show http1_checked_host_ipv6_valid_p_typed buf (vs + 1) rb = false by
                     cases h : http1_checked_host_ipv6_valid_p_typed buf (vs + 1) rb <;> simp_all,
                   Bool.not_false, ↓reduceDIte] at hval
        cases hval
  · intro buf vs ve hlt h91
    dsimp only
    intro hcp0 hvle hip4 hbad
    unfold http1_checked_validate_host_val_p_typed
    simp only [show ¬ (vs ≥ ve) by omega, h91, ↓reduceDIte]
    have hreg : http1_checked_validate_reg_host_p_typed buf vs
        (http1_checked_scan_reg_host_loop_typed buf vs vs ve (ve - vs) (by omega)) = false := by
      unfold http1_checked_validate_reg_host_p_typed
      by_cases heq : vs ≥ http1_checked_scan_reg_host_loop_typed buf vs vs ve (ve - vs) (by omega)
      · simp only [heq, ↓reduceDIte]
      · simp only [heq, hip4, Bool.false_eq_true, ↓reduceDIte]
        rcases hbad with hdig | hnum
        · simp only [hdig, ↓reduceDIte]
        · by_cases hd : http1_checked_all_digit_loop_typed buf vs
              (http1_checked_scan_reg_host_loop_typed buf vs vs ve (ve - vs) (by omega)) true
              (http1_checked_scan_reg_host_loop_typed buf vs vs ve (ve - vs) (by omega) - vs) (by omega) = true
          · simp only [hd, ↓reduceDIte]
          · simp only [hd, hnum, Bool.false_eq_true, ↓reduceDIte]
    simp only [show ¬ (http1_checked_scan_reg_host_loop_typed buf vs vs ve (ve - vs) (by omega) < 0) by omega,
               hreg, Bool.not_false, ↓reduceDIte]
  · intro buf pos cr ver status allowObs maxBody hasCl hasTe hostCnt hc0 hc1 hfval hkind
    dsimp only
    intro hinv
    unfold http1_checked_validate_field_line_typed
    simp only [show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr < 0) by omega,
               show ¬ (http1_checked_scan_hdr_colon_typed buf pos cr ≥ cr) by omega,
               hfval, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, hkind,
               show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 1) by omega,
               show ¬ ((3 : Int) = 2) by omega]
    by_cases hhc : hostCnt ≥ 1
    · simp only [hhc, ↓reduceDIte]
    · simp only [hhc, hinv, Bool.not_false, ↓reduceDIte]

/-- Concrete Malformed IPv6 & Ambiguous-Numeric `Host` Rejection Witnesses (`validate-host-val?` = `false`
    and end-to-end `http1-validate-request` = `-12`) plus Valid IPv4, IPv6, and DNS `Host` Acceptance Witnesses. -/
theorem http1_host_ipv6_and_numeric_witnesses :
    -- Malformed bracketed IPv6 literals rejected by validate-host-val?
    (http1_checked_validate_host_val_p_typed (bytesOfStr "[1:2]") 0 5 = false ∧
     http1_checked_validate_host_val_p_typed (bytesOfStr "[:::]:443") 0 9 = false ∧
     http1_checked_validate_host_val_p_typed (bytesOfStr "[:.]") 0 4 = false ∧
     http1_checked_validate_host_val_p_typed (bytesOfStr "[::::::::::]") 0 12 = false ∧
     http1_checked_validate_host_val_p_typed (bytesOfStr "[1:2:3:4:5:6:7:8:9]") 0 19 = false ∧
     http1_checked_validate_host_val_p_typed (bytesOfStr "[12345::]") 0 9 = false ∧
     http1_checked_validate_host_val_p_typed (bytesOfStr "[1.2.3.4.5.6:]") 0 14 = false ∧
     http1_checked_validate_host_val_p_typed (bytesOfStr "[ECf:4]:34120") 0 13 = false) ∧
    -- Ambiguous numeric/hex/octal reg-names rejected by validate-host-val?
    (http1_checked_validate_host_val_p_typed (bytesOfStr "0x7f000001") 0 10 = false ∧
     http1_checked_validate_host_val_p_typed (bytesOfStr "2130706433") 0 10 = false ∧
     http1_checked_validate_host_val_p_typed (bytesOfStr "127.1") 0 5 = false ∧
     http1_checked_validate_host_val_p_typed (bytesOfStr "0177.0.0.1") 0 10 = false ∧
     http1_checked_validate_host_val_p_typed (bytesOfStr "0x7f.0.0.1") 0 10 = false) ∧
    -- Valid IPv4, IPv6, and DNS hostnames accepted by validate-host-val?
    (http1_checked_validate_host_val_p_typed (bytesOfStr "127.0.0.1") 0 9 = true ∧
     http1_checked_validate_host_val_p_typed (bytesOfStr "192.0.2.1:8080") 0 14 = true ∧
     http1_checked_validate_host_val_p_typed (bytesOfStr "[2001:db8::1]") 0 13 = true ∧
     http1_checked_validate_host_val_p_typed (bytesOfStr "[::ffff:192.0.2.128]:8080") 0 25 = true ∧
     http1_checked_validate_host_val_p_typed (bytesOfStr "localhost") 0 9 = true ∧
     http1_checked_validate_host_val_p_typed (bytesOfStr "123.example.com") 0 15 = true) ∧
    -- End-to-end HTTP/1.1 request validation witnesses (-12 on malformed IPv6 / numeric Host, valid on IPv6+IPv4)
    (http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: [1:2]\r\n\r\n") 0 31 0 64 8 256 1024 = -12 ∧
     http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: [:::]:443\r\n\r\n") 0 35 0 64 8 256 1024 = -12 ∧
     http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: 0x7f000001\r\n\r\n") 0 36 0 64 8 256 1024 = -12 ∧
     http1_checked_http1_validate_request_typed (bytesOfStr "GET / HTTP/1.1\r\nHost: [::ffff:192.0.2.128]:8080\r\n\r\n") 0 51 0 64 8 256 1024 = 51) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    all_goals simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8Wrap,
      http1_checked_host_reg_char_p_typed, http1_checked_parse_port_loop_typed,
      http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed,
      http1_checked_find_rb_loop_typed, http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed,
      http1_checked_ipv6_step_typed, http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed,
      http1_checked_last_label_start_loop_typed, http1_checked_label_is_numeric_p_typed,
      http1_checked_host_last_label_numeric_p_typed, http1_checked_scan_reg_host_loop_typed,
      http1_checked_validate_host_val_p_typed]
  · refine ⟨?_, ?_, ?_, ?_, ?_⟩
    all_goals simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8Wrap,
      http1_checked_host_reg_char_p_typed, http1_checked_parse_port_loop_typed,
      http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed,
      http1_checked_find_rb_loop_typed, http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed,
      http1_checked_ipv6_step_typed, http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed,
      http1_checked_last_label_start_loop_typed, http1_checked_label_is_numeric_p_typed,
      http1_checked_host_last_label_numeric_p_typed, http1_checked_scan_reg_host_loop_typed,
      http1_checked_validate_host_val_p_typed]
  · refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
    all_goals simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8Wrap,
      http1_checked_host_reg_char_p_typed, http1_checked_parse_port_loop_typed,
      http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed,
      http1_checked_find_rb_loop_typed, http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed,
      http1_checked_ipv6_step_typed, http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed,
      http1_checked_last_label_start_loop_typed, http1_checked_label_is_numeric_p_typed,
      http1_checked_host_last_label_numeric_p_typed, http1_checked_scan_reg_host_loop_typed,
      http1_checked_validate_host_val_p_typed]
  · refine ⟨?_, ?_, ?_, ?_⟩
    all_goals simp +ground [bytesOfStr, aU8VecLenTyped, aU8VecRefTyped, aU8VecSetTyped, aU8VecMakeTyped, aU8Wrap,
      aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, aI64VecMakeTyped, http1_checked_meta_write_typed,
      http1_checked_validate_http_version_typed, http1_checked_match_cl_name_p_typed,
      http1_checked_match_te_name_p_typed, http1_checked_match_chunked_val_p_typed,
      http1_checked_host_reg_char_p_typed, http1_checked_parse_port_loop_typed,
      http1_checked_all_digit_loop_typed, http1_checked_scan_chunk_hex_end_typed, http1_checked_find_rb_loop_typed,
      http1_checked_ipv4_step_typed, http1_checked_ipv4_loop_typed, http1_checked_ipv6_step_typed,
      http1_checked_ipv6_loop_typed, http1_checked_host_ipv6_valid_p_typed, http1_checked_last_label_start_loop_typed,
      http1_checked_label_is_numeric_p_typed, http1_checked_host_last_label_numeric_p_typed,
      http1_checked_scan_reg_host_loop_typed, http1_checked_validate_host_val_p_typed,
      http1_checked_find_crlf_loop_typed, http1_checked_all_tchar_loop_typed, http1_checked_all_target_loop_typed,
      http1_checked_all_fval_loop_typed, http1_checked_all_fval_p_typed, http1_checked_scan_method_loop_typed,
      http1_checked_scan_target_loop_typed, http1_checked_scan_hdr_colon_loop_typed, http1_checked_scan_hdr_colon_typed,
      http1_checked_trim_ows_left_loop_typed, http1_checked_trim_ows_left_typed, http1_checked_trim_ows_right_loop_typed,
      http1_checked_trim_ows_right_typed, http1_checked_parse_cl_loop_typed, http1_checked_validate_field_line_typed,
      http1_checked_validate_headers_loop_typed, http1_checked_http1_validate_request_into_typed]

end Http1CheckedProof

/-! ## Section 8: 100% `#print axioms` Audit on Every Public Theorem -/

#print axioms Http1CheckedProof.http1_tchar_rfc9110_exact
#print axioms Http1CheckedProof.http1_vchar_exact
#print axioms Http1CheckedProof.http1_field_val_byte_rfc9110_exact
#print axioms Http1CheckedProof.http1_ctl_always_rejected
#print axioms Http1CheckedProof.http1_hex_val_exact
#print axioms Http1CheckedProof.http1_flags_bounds_exact
#print axioms Http1CheckedProof.http1_flags_out_of_range_rejected
#print axioms Http1CheckedProof.http1_meta_cleanliness_on_error
#print axioms Http1CheckedProof.http1_meta_undersized_rejected
#print axioms Http1CheckedProof.http1_wrapper_parity_and_propagation
#print axioms Http1CheckedProof.http1_all_15_error_codes_exact
#print axioms Http1CheckedProof.http1_cl_te_smuggling_impossible
#print axioms Http1CheckedProof.http1_duplicate_cl_impossible
#print axioms Http1CheckedProof.http1_obs_fold_impossible
#print axioms Http1CheckedProof.http1_bare_crlf_impossible
#print axioms Http1CheckedProof.http1_ws_before_colon_impossible
#print axioms Http1CheckedProof.http1_http11_host_invariant
#print axioms Http1CheckedProof.http1_forbidden_chunk_trailer_impossible
#print axioms Http1CheckedProof.http1_case_insensitive_classification_exact
#print axioms Http1CheckedProof.http1_end_to_end_valid_messages
#print axioms Http1CheckedProof.http1_cap_monotonicity
#print axioms Http1CheckedProof.http1_size_helpers_61bit_overflow_exact
#print axioms Http1CheckedProof.http1_encoders_unchanged_on_error
#print axioms Http1CheckedProof.http1_encode_validate_roundtrip_recovery
#print axioms Http1CheckedProof.http1_cl_61bit_range_universal
#print axioms Http1CheckedProof.http1_http10_te_and_dup_host_universal
#print axioms Http1CheckedProof.http1_response_body_mode_rfc9112
#print axioms Http1CheckedProof.http1_crlf_streaming_eof_universal
#print axioms Http1CheckedProof.http1_target_host_and_chunk_ext_strict
#print axioms Http1CheckedProof.http1_into_reused_meta_and_nonzero_offset_universal
#print axioms Http1CheckedProof.http1_host_bracket_ipv6_universal
#print axioms Http1CheckedProof.http1_host_ipv6_and_numeric_witnesses
