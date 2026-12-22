-- @alien-proof: extracted
/-
  PngCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms,
  0 AValModel) formal proofs for `lib/png_checked.aln` (RFC 2083 / ISO 15948 PNG Image
  Header & Chunk Anti-CVE Validator, Branchless IEEE CRC-32, and Minimal 1x1 RGBA8 Encoder),
  extracted mechanically into `PngCheckedExtracted.lean` (53/53 typed roots).
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import PngCheckedExtracted

namespace PngCheckedProof
open AlienPrelude PngCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Private Vector, Arithmetic & Bitwise Helpers (Zero `AValModel`) -/

private theorem bool_eq_true_of_ne_false {b : Bool} (h : b ≠ false) : b = true := by
  cases b with | false => exact False.elim (h rfl) | true => rfl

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
    aI64VecLenTyped (png_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold png_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (png_checked_put_i64_typed mt i v) i = v := by
  unfold png_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (png_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold png_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (png_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold png_checked_meta_write_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (png_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold png_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_fail_rc_typed (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    png_checked_png_meta_rc_typed (png_checked_meta_fail_typed mt e) = e := by
  have hlen : aI64VecLenTyped (png_checked_meta_fail_typed mt e) = aI64VecLenTyped mt :=
    meta_write_len mt e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)
  unfold png_checked_png_meta_rc_typed png_checked_get_i64_typed
  rw [hlen]
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
  exact meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) 0 (by omega) (by omega)

private theorem get_u8_bounds (buf : List Int) (i : Int) :
    0 ≤ png_checked_get_u8_typed buf i ∧ png_checked_get_u8_typed buf i ≤ 255 := by
  unfold png_checked_get_u8_typed
  split
  · unfold aU8VecRefTyped aU8Wrap; dsimp only; split <;> (try split) <;> omega
  · omega

private theorem get_be32_bounds (buf : List Int) (p : Int) :
    0 ≤ png_checked_get_be32_typed buf p ∧ png_checked_get_be32_typed buf p ≤ 4294967295 := by
  unfold png_checked_get_be32_typed
  have h0 := get_u8_bounds buf p
  have h1 := get_u8_bounds buf (p + 1)
  have h2 := get_u8_bounds buf (p + 2)
  have h3 := get_u8_bounds buf (p + 3)
  omega

private theorem fxand32_upper_zero (b : Int) (hlo : 65 ≤ b) (hhi : b ≤ 90) :
    aFxAndInt b 32 = 0 := by
  have hb : b = 65 ∨ b = 66 ∨ b = 67 ∨ b = 68 ∨ b = 69 ∨ b = 70 ∨ b = 71 ∨ b = 72 ∨ b = 73 ∨
      b = 74 ∨ b = 75 ∨ b = 76 ∨ b = 77 ∨ b = 78 ∨ b = 79 ∨ b = 80 ∨ b = 81 ∨ b = 82 ∨ b = 83 ∨
      b = 84 ∨ b = 85 ∨ b = 86 ∨ b = 87 ∨ b = 88 ∨ b = 89 ∨ b = 90 := by omega
  rcases hb with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
    rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide

private theorem fxand32_lower_32 (b : Int) (hlo : 97 ≤ b) (hhi : b ≤ 122) :
    aFxAndInt b 32 = 32 := by
  have hb : b = 97 ∨ b = 98 ∨ b = 99 ∨ b = 100 ∨ b = 101 ∨ b = 102 ∨ b = 103 ∨ b = 104 ∨ b = 105 ∨
      b = 106 ∨ b = 107 ∨ b = 108 ∨ b = 109 ∨ b = 110 ∨ b = 111 ∨ b = 112 ∨ b = 113 ∨ b = 114 ∨
      b = 115 ∨ b = 116 ∨ b = 117 ∨ b = 118 ∨ b = 119 ∨ b = 120 ∨ b = 121 ∨ b = 122 := by omega
  rcases hb with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
    rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide

private theorem add_adam7_pass_neg1 (w h bpp x0 dx y0 dy : Int) :
    png_checked_add_adam7_pass_typed (-1) w h bpp x0 dx y0 dy = -1 := by
  unfold png_checked_add_adam7_pass_typed; rfl

/-! ## Section 2: Universal Structural & Anti-CVE Theorems (Theorems 1..8) -/

/-- Universal Theorem 1: exact specification of `png-flags-valid?` (`0 <= flags <= 31`) and
    strict IEEE CRC-32 default-on / override policy (`FLAG-SKIP-CRC=8`, `FLAG-VERIFY-CRC=16`). -/
theorem png_flags_and_crc_policy_exact (flags : Int) :
    (png_checked_png_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 31) ∧
    (png_checked_png_crc_enabled_p_typed flags = true ↔
      png_checked_flag_set_p_typed flags 16 = true ∨ png_checked_flag_set_p_typed flags 8 = false) ∧
    png_checked_png_crc_enabled_p_typed 0 = true ∧
    png_checked_png_crc_enabled_p_typed 8 = false ∧
    png_checked_png_crc_enabled_p_typed 16 = true ∧
    png_checked_png_crc_enabled_p_typed 24 = true := by
  refine ⟨?_, ?_, by decide, by decide, by decide, by decide⟩
  · simp only [png_checked_png_flags_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq]
  · unfold png_checked_png_crc_enabled_p_typed
    cases h16 : png_checked_flag_set_p_typed flags 16 <;>
      cases h8 : png_checked_flag_set_p_typed flags 8 <;> simp

/-- Universal Theorem 2: 61-bit fixnum range safety (`<= 2^60 - 1`), total byte / BE32 bounds,
    and overflow-free `check-bounds` / `check-span` characterizations. -/
theorem png_fixnum61_and_be32_bounds_safe (buf : List Int) (n pos end_ k i p : Int) :
    png_checked_max_fixnum_typed = 1152921504606846975 ∧
    aIn61 (AVal.int png_checked_max_fixnum_typed) = true ∧
    (0 ≤ png_checked_get_u8_typed buf i ∧ png_checked_get_u8_typed buf i ≤ 255) ∧
    (0 ≤ png_checked_get_be32_typed buf p ∧ png_checked_get_be32_typed buf p ≤ 4294967295) ∧
    (png_checked_check_bounds_typed n pos end_ = true ↔ 0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ n) ∧
    (png_checked_check_span_typed n pos k = true ↔ 0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ k ∧ k ≤ n - pos) := by
  refine ⟨rfl, by decide, get_u8_bounds buf i, get_be32_bounds buf p, ?_, ?_⟩
  · unfold png_checked_check_bounds_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega
  · unfold png_checked_check_span_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega

/-- Universal Theorem 3: undersized `meta` (`len < 10`) safety across `png-meta-rc`,
    `png-parse-ihdr-into`, and `png-validate-into`, plus reuse overwrite / error-clearing hygiene.
    Undersized `meta` is left completely untouched (`png-meta-rc = -1`), while full-size `meta`
    (`len >= 10`) preserves length, overwrites all 10 slots independently of stale contents,
    and clears slots `1..9` to `-1` on every `meta-fail`. -/
theorem png_meta_undersized_and_reuse_hygiene
    (mt : List Int) (err s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped png_checked_png_meta_new_typed = 10 ∧
    (aI64VecLenTyped mt < 10 →
      png_checked_png_meta_rc_typed mt = -1 ∧
      png_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 = mt ∧
      png_checked_meta_fail_typed mt err = mt) ∧
    (∀ (buf : List Int) (off clen flags md mp mdb : Int),
      aI64VecLenTyped mt < 10 →
      png_checked_png_parse_ihdr_into_typed buf off clen flags md mp mdb mt = mt) ∧
    (∀ (buf : List Int) (pos end_ flags md mp mdb mc mi ma : Int),
      aI64VecLenTyped mt < 10 →
      png_checked_png_validate_into_typed buf pos end_ flags md mp mdb mc mi ma mt = mt) ∧
    aI64VecLenTyped (png_checked_meta_fail_typed mt err) = aI64VecLenTyped mt ∧
    (10 ≤ aI64VecLenTyped mt →
      png_checked_png_meta_rc_typed (png_checked_meta_fail_typed mt err) = err ∧
      aI64VecRefTyped (png_checked_meta_fail_typed mt err) 0 = err ∧
      (∀ j : Int, 1 ≤ j → j < 10 → aI64VecRefTyped (png_checked_meta_fail_typed mt err) j = -1) ∧
      (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 → ∀ j : Int, 0 ≤ j → j < 10 →
        aI64VecRefTyped (png_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j =
        aI64VecRefTyped (png_checked_meta_write_typed mt2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j)) := by
  have hflen : aI64VecLenTyped (png_checked_meta_fail_typed mt err) = aI64VecLenTyped mt := by
    unfold png_checked_meta_fail_typed; exact meta_write_len mt _ _ _ _ _ _ _ _ _ _
  refine ⟨by decide, ?_, ?_, ?_, hflen, ?_⟩
  · intro hlt
    refine ⟨?_, ?_, ?_⟩
    · unfold png_checked_png_meta_rc_typed; simp only [hlt, ↓reduceDIte]
    · unfold png_checked_meta_write_typed; simp only [hlt, ↓reduceDIte]
    · unfold png_checked_meta_fail_typed png_checked_meta_write_typed; simp only [hlt, ↓reduceDIte]
  · intro buf off clen flags md mp mdb hlt
    unfold png_checked_png_parse_ihdr_into_typed; simp only [hlt, ↓reduceDIte]
  · intro buf pos end_ flags md mp mdb mc mi ma hlt
    unfold png_checked_png_validate_into_typed; simp only [hlt, ↓reduceDIte]
  · intro hge
    have href : ∀ j : Int, 0 ≤ j → j < 10 →
        aI64VecRefTyped (png_checked_meta_fail_typed mt err) j = if j = 0 then err else -1 := by
      intro j hj0 hj1
      unfold png_checked_meta_fail_typed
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

/-- Universal Theorem 4: invalid bounds/flags/caps fail closed with `-1` (`meta-fail`), and
    any missing/truncated/mismatched 8-byte PNG signature (`89 50 4E 47 0D 0A 1A 0A`) fails
    closed with `-2` (`meta-fail`) across all buffers. -/
theorem png_validate_bad_args_and_magic_sig_rejected
    (buf mt : List Int) (pos end_ flags md mp mdb mc mi ma : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) :
    ((pos < 0 ∨ end_ < pos ∨ end_ > aU8VecLenTyped buf ∨ flags < 0 ∨ flags > 31 ∨
      md < 0 ∨ mp < 0 ∨ mdb < 0 ∨ mc < 0 ∨ mi < 0 ∨ ma < 0) →
      png_checked_png_validate_into_typed buf pos end_ flags md mp mdb mc mi ma mt =
        png_checked_meta_fail_typed mt (-1)) ∧
    (0 ≤ pos → pos ≤ end_ → end_ ≤ aU8VecLenTyped buf → 0 ≤ flags → flags ≤ 31 →
     0 ≤ md → 0 ≤ mp → 0 ≤ mdb → 0 ≤ mc → 0 ≤ mi → 0 ≤ ma →
     (end_ - pos < 8 ∨
      png_checked_get_u8_typed buf pos ≠ 137 ∨
      png_checked_get_u8_typed buf (pos + 1) ≠ 80 ∨
      png_checked_get_u8_typed buf (pos + 2) ≠ 78 ∨
      png_checked_get_u8_typed buf (pos + 3) ≠ 71 ∨
      png_checked_get_u8_typed buf (pos + 4) ≠ 13 ∨
      png_checked_get_u8_typed buf (pos + 5) ≠ 10 ∨
      png_checked_get_u8_typed buf (pos + 6) ≠ 26 ∨
      png_checked_get_u8_typed buf (pos + 7) ≠ 10) →
      png_checked_png_validate_into_typed buf pos end_ flags md mp mdb mc mi ma mt =
        png_checked_meta_fail_typed mt (-2)) := by
  have hlen_nn : 0 ≤ aU8VecLenTyped buf := by
    unfold aU8VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _
  constructor
  · intro hbad
    unfold png_checked_png_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
    have hcond : (if _h : (!png_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_) = true then true
      else if _h : (!png_checked_png_flags_valid_p_typed flags) = true then true
      else if _h : md < 0 then true else if _h : mp < 0 then true else if _h : mdb < 0 then true
      else if _h : mc < 0 then true else if _h : mi < 0 then true else decide (ma < 0)) = true := by
      by_cases h1 : png_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = false
      · simp only [h1, Bool.not_false, ↓reduceDIte]
      · have h1t : png_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true :=
          bool_eq_true_of_ne_false h1
        simp only [h1t, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        unfold png_checked_check_bounds_typed at h1t
        simp only [Bool.and_eq_true, decide_eq_true_eq] at h1t
        by_cases h2 : png_checked_png_flags_valid_p_typed flags = false
        · simp only [h2, Bool.not_false, ↓reduceDIte]
        · have h2t : png_checked_png_flags_valid_p_typed flags = true :=
            bool_eq_true_of_ne_false h2
          simp only [h2t, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
          unfold png_checked_png_flags_valid_p_typed at h2t
          simp only [Bool.and_eq_true, decide_eq_true_eq] at h2t
          by_cases h3 : md < 0
          · simp only [h3, ↓reduceDIte]
          · simp only [h3, ↓reduceDIte]
            by_cases h4 : mp < 0
            · simp only [h4, ↓reduceDIte]
            · simp only [h4, ↓reduceDIte]
              by_cases h5 : mdb < 0
              · simp only [h5, ↓reduceDIte]
              · simp only [h5, ↓reduceDIte]
                by_cases h6 : mc < 0
                · simp only [h6, ↓reduceDIte]
                · simp only [h6, ↓reduceDIte]
                  by_cases h7 : mi < 0
                  · simp only [h7, ↓reduceDIte]
                  · simp only [h7, ↓reduceDIte, decide_eq_true_eq]; omega
    simp only [hcond, ↓reduceDIte]
  · intro hp0 hpe he1 hf0 hf1 hmd0 hmp0 hmdb0 hmc0 hmi0 hma0 hnosig
    have hcb : png_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
      unfold png_checked_check_bounds_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : png_checked_png_flags_valid_p_typed flags = true := by
      unfold png_checked_png_flags_valid_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hsig_f : png_checked_png_has_sig_p_typed buf pos end_ = false := by
      unfold png_checked_png_has_sig_p_typed
      simp only [hcb, ↓reduceDIte]
      by_cases h8 : end_ - pos ≥ 8
      · simp only [h8, ↓reduceDIte]
        by_cases b0 : png_checked_get_u8_typed buf pos = 137
        · simp only [b0, ↓reduceDIte]
          by_cases b1 : png_checked_get_u8_typed buf (pos + 1) = 80
          · simp only [b1, ↓reduceDIte]
            by_cases b2 : png_checked_get_u8_typed buf (pos + 2) = 78
            · simp only [b2, ↓reduceDIte]
              by_cases b3 : png_checked_get_u8_typed buf (pos + 3) = 71
              · simp only [b3, ↓reduceDIte]
                by_cases b4 : png_checked_get_u8_typed buf (pos + 4) = 13
                · simp only [b4, ↓reduceDIte]
                  by_cases b5 : png_checked_get_u8_typed buf (pos + 5) = 10
                  · simp only [b5, ↓reduceDIte]
                    by_cases b6 : png_checked_get_u8_typed buf (pos + 6) = 26
                    · simp only [b6, ↓reduceDIte, decide_eq_false_iff_not]; omega
                    · simp only [b6, ↓reduceDIte]
                  · simp only [b5, ↓reduceDIte]
                · simp only [b4, ↓reduceDIte]
              · simp only [b3, ↓reduceDIte]
            · simp only [b2, ↓reduceDIte]
          · simp only [b1, ↓reduceDIte]
        · simp only [b0, ↓reduceDIte]
      · simp only [h8, ↓reduceDIte]
    unfold png_checked_png_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfv, hsig_f,
               Bool.not_true, Bool.not_false, Bool.false_eq_true,
               show ¬ (md < 0) by omega, show ¬ (mp < 0) by omega, show ¬ (mdb < 0) by omega,
               show ¬ (mc < 0) by omega, show ¬ (mi < 0) by omega, show ¬ (ma < 0) by omega,
               decide_false, ↓reduceDIte]

/-- Universal Theorem 5: chunk framing anti-CVE checks in `check-chunk-frame` and `ascii-alpha?`:
    header truncation `< 12` bytes -> `-4`, length `> 2^31 - 1` -> `-3`, any non-ASCII-letter
    type byte -> `-3`, RFC 2083 Section 3.3 reserved bit set on 3rd type byte (`(t2 & 32) != 0`,
    including every lowercase `'a'..'z'` such as `tExt`) -> `-3`, and payload/CRC span truncation
    `clen > (end - cur) - 12` -> `-4`. -/
theorem png_chunk_frame_len_alpha_and_trunc_rejected
    (buf : List Int) (cur end_ flags b : Int) :
    (png_checked_ascii_alpha_p_typed b = true ↔ (65 ≤ b ∧ b ≤ 90) ∨ (97 ≤ b ∧ b ≤ 122)) ∧
    (end_ - cur < 12 → png_checked_check_chunk_frame_typed buf cur end_ flags = -4) ∧
    (12 ≤ end_ - cur → png_checked_get_be32_typed buf cur > 2147483647 →
      png_checked_check_chunk_frame_typed buf cur end_ flags = -3) ∧
    (12 ≤ end_ - cur → png_checked_get_be32_typed buf cur ≤ 2147483647 →
      (png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 4)) = false ∨
       png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 5)) = false ∨
       png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 6)) = false ∨
       png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 7)) = false ∨
       aFxAndInt (png_checked_get_u8_typed buf (cur + 6)) 32 ≠ 0 ∨
       (97 ≤ png_checked_get_u8_typed buf (cur + 6) ∧ png_checked_get_u8_typed buf (cur + 6) ≤ 122)) →
      png_checked_check_chunk_frame_typed buf cur end_ flags = -3) ∧
    (12 ≤ end_ - cur → png_checked_get_be32_typed buf cur ≤ 2147483647 →
      png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 4)) = true →
      png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 5)) = true →
      png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 6)) = true →
      png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 7)) = true →
      aFxAndInt (png_checked_get_u8_typed buf (cur + 6)) 32 = 0 →
      png_checked_get_be32_typed buf cur > (end_ - cur) - 12 →
      png_checked_check_chunk_frame_typed buf cur end_ flags = -4) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · unfold png_checked_ascii_alpha_p_typed
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  · intro hlt
    unfold png_checked_check_chunk_frame_typed; simp only [hlt, ↓reduceDIte]
  · intro hge hlen
    unfold png_checked_check_chunk_frame_typed
    simp only [show ¬ (end_ - cur < 12) by omega, hlen, ↓reduceDIte]
  · intro hge hlen hbad
    unfold png_checked_check_chunk_frame_typed
    simp only [show ¬ (end_ - cur < 12) by omega,
               show ¬ (png_checked_get_be32_typed buf cur > 2147483647) by omega, ↓reduceDIte]
    have ha : (if _h : png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 4)) = true then
                 if _h : png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 5)) = true then
                   if _h : png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 6)) = true then
                     if _h : png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 7)) = true then
                       decide (aFxAndInt (png_checked_get_u8_typed buf (cur + 6)) 32 = 0)
                     else false else false else false else false) = false := by
      rcases hbad with h | h | h | h | h | ⟨hlo, hhi⟩
      · simp only [h, Bool.false_eq_true, ↓reduceDIte]
      · split
        · simp only [h, Bool.false_eq_true, ↓reduceDIte]
        · rfl
      · split
        · split
          · simp only [h, Bool.false_eq_true, ↓reduceDIte]
          · rfl
        · rfl
      · split
        · split
          · split
            · simp only [h, Bool.false_eq_true, ↓reduceDIte]
            · rfl
          · rfl
        · rfl
      · split
        · split
          · split
            · split
              · simp only [decide_eq_false_iff_not]; exact h
              · rfl
            · rfl
          · rfl
        · rfl
      · have h32 := fxand32_lower_32 (png_checked_get_u8_typed buf (cur + 6)) hlo hhi
        split
        · split
          · split
            · split
              · simp only [decide_eq_false_iff_not]; omega
              · rfl
            · rfl
          · rfl
        · rfl
    rw [ha]; rfl
  · intro hge hlen h0 h1 h2 h3 hres htrunc
    unfold png_checked_check_chunk_frame_typed
    simp only [show ¬ (end_ - cur < 12) by omega,
               show ¬ (png_checked_get_be32_typed buf cur > 2147483647) by omega,
               h0, h1, h2, h3, hres, decide_true, Bool.not_true, Bool.false_eq_true, htrunc, ↓reduceDIte]

/-- Universal Theorem 6: RFC 2083 s11.2.2 exhaustive `(color-type, bit-depth)` validity matrix,
    exact `png-bpp` formula (`1..64` iff valid, `-1` iff invalid), and standalone `IHDR` length
    `!= 13` structural rejection (`-6`). -/
theorem png_ct_bd_exhaustive_matrix_and_bpp (ct bd : Int) :
    (png_checked_png_ct_bd_valid_p_typed ct bd = true ↔
      (ct = 0 ∧ (bd = 1 ∨ bd = 2 ∨ bd = 4 ∨ bd = 8 ∨ bd = 16)) ∨
      (ct = 2 ∧ (bd = 8 ∨ bd = 16)) ∨
      (ct = 3 ∧ (bd = 1 ∨ bd = 2 ∨ bd = 4 ∨ bd = 8)) ∨
      (ct = 4 ∧ (bd = 8 ∨ bd = 16)) ∨
      (ct = 6 ∧ (bd = 8 ∨ bd = 16))) ∧
    (png_checked_png_ct_bd_valid_p_typed ct bd = false → png_checked_png_bpp_typed ct bd = -1) ∧
    (png_checked_png_ct_bd_valid_p_typed ct bd = true →
      1 ≤ png_checked_png_bpp_typed ct bd ∧ png_checked_png_bpp_typed ct bd ≤ 64 ∧
      png_checked_png_bpp_typed ct bd =
        if ct = 0 ∨ ct = 3 then bd else if ct = 2 then 3 * bd else if ct = 4 then 2 * bd else 4 * bd) ∧
    (∀ (buf mt : List Int) (off clen flags md mp mdb : Int),
      10 ≤ aI64VecLenTyped mt →
      0 ≤ off → off ≤ aU8VecLenTyped buf → 0 ≤ clen → clen ≤ aU8VecLenTyped buf - off →
      0 ≤ flags → flags ≤ 31 → 0 ≤ md → 0 ≤ mp → 0 ≤ mdb →
      clen ≠ 13 →
      png_checked_png_parse_ihdr_into_typed buf off clen flags md mp mdb mt =
        png_checked_meta_fail_typed mt (-6)) := by
  have hmat : png_checked_png_ct_bd_valid_p_typed ct bd = true ↔
      (ct = 0 ∧ (bd = 1 ∨ bd = 2 ∨ bd = 4 ∨ bd = 8 ∨ bd = 16)) ∨
      (ct = 2 ∧ (bd = 8 ∨ bd = 16)) ∨
      (ct = 3 ∧ (bd = 1 ∨ bd = 2 ∨ bd = 4 ∨ bd = 8)) ∨
      (ct = 4 ∧ (bd = 8 ∨ bd = 16)) ∨
      (ct = 6 ∧ (bd = 8 ∨ bd = 16)) := by
    unfold png_checked_png_ct_bd_valid_p_typed
    by_cases h0 : ct = 0
    · subst h0; simp only [↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq]
      constructor
      · intro h; left; refine ⟨trivial, ?_⟩; omega
      · rintro (⟨_, h⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩) <;> (try contradiction) <;> omega
    · by_cases h2 : ct = 2
      · subst h2; simp only [show ¬ ((2 : Int) = 0) by omega, ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq]
        constructor
        · intro h; right; left; exact ⟨trivial, h⟩
        · rintro (⟨h, _⟩ | ⟨_, h⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩) <;> (try contradiction) <;> omega
      · by_cases h3 : ct = 3
        · subst h3; simp only [show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 2) by omega,
                               ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq]
          constructor
          · intro h; right; right; left; refine ⟨trivial, ?_⟩; omega
          · rintro (⟨h, _⟩ | ⟨h, _⟩ | ⟨_, h⟩ | ⟨h, _⟩ | ⟨h, _⟩) <;> (try contradiction) <;> omega
        · by_cases h4 : ct = 4
          · subst h4; simp only [show ¬ ((4 : Int) = 0) by omega, show ¬ ((4 : Int) = 2) by omega,
                                 show ¬ ((4 : Int) = 3) by omega, ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq]
            constructor
            · intro h; right; right; right; left; exact ⟨trivial, h⟩
            · rintro (⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨_, h⟩ | ⟨h, _⟩) <;> (try contradiction) <;> omega
          · by_cases h6 : ct = 6
            · subst h6; simp only [show ¬ ((6 : Int) = 0) by omega, show ¬ ((6 : Int) = 2) by omega,
                                   show ¬ ((6 : Int) = 3) by omega, show ¬ ((6 : Int) = 4) by omega,
                                   ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq]
              constructor
              · intro h; right; right; right; right; exact ⟨trivial, h⟩
              · rintro (⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨_, h⟩) <;> (try contradiction) <;> omega
            · simp only [h0, h2, h3, h4, h6, ↓reduceDIte, Bool.false_eq_true]
              constructor
              · intro h; exact False.elim h
              · rintro (⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩) <;> contradiction
  refine ⟨hmat, ?_, ?_, ?_⟩
  · intro hinv; unfold png_checked_png_bpp_typed; simp only [hinv, Bool.not_false, ↓reduceDIte]
  · intro hv
    have hm := hmat.mp hv
    unfold png_checked_png_bpp_typed
    simp only [hv, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rcases hm with ⟨rfl, hbd⟩ | ⟨rfl, hbd⟩ | ⟨rfl, hbd⟩ | ⟨rfl, hbd⟩ | ⟨rfl, hbd⟩
    · simp only [↓reduceDIte, true_or, ↓reduceIte]; exact ⟨by omega, by omega, trivial⟩
    · simp only [show ¬ ((2 : Int) = 0) by omega, show ¬ ((2 : Int) = 3) by omega,
                 ↓reduceDIte, or_self, ↓reduceIte]; exact ⟨by omega, by omega, trivial⟩
    · simp only [show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 2) by omega,
                 ↓reduceDIte, or_true, ↓reduceIte]; exact ⟨by omega, by omega, trivial⟩
    · simp only [show ¬ ((4 : Int) = 0) by omega, show ¬ ((4 : Int) = 2) by omega,
                 show ¬ ((4 : Int) = 3) by omega, ↓reduceDIte, or_self, ↓reduceIte]; exact ⟨by omega, by omega, trivial⟩
    · simp only [show ¬ ((6 : Int) = 0) by omega, show ¬ ((6 : Int) = 2) by omega,
                 show ¬ ((6 : Int) = 3) by omega, show ¬ ((6 : Int) = 4) by omega,
                 ↓reduceDIte, or_self, ↓reduceIte]; exact ⟨by omega, by omega, trivial⟩
  · intro buf mt off clen flags md mp mdb hmt ho0 ho1 hc0 hc1 hf0 hf1 hmd0 hmp0 hmdb0 hne13
    have hlen_nn : 0 ≤ aU8VecLenTyped buf := by
      unfold aU8VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _
    have hsp : png_checked_check_span_typed (aU8VecLenTyped buf) off clen = true := by
      unfold png_checked_check_span_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : png_checked_png_flags_valid_p_typed flags = true := by
      unfold png_checked_png_flags_valid_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    unfold png_checked_png_parse_ihdr_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hsp, hfv, Bool.not_true,
               Bool.false_eq_true, show ¬ (md < 0) by omega, show ¬ (mp < 0) by omega,
               show ¬ (mdb < 0) by omega, decide_false, hne13, Bool.not_false, ↓reduceDIte]

/-- Universal Theorem 7: overflow-free decoded scanline byte calculation `png-decoded-bytes`
    for both non-interlaced (`interlace = 0`: `h * (1 + ceil(w * bpp / 8))`) and RFC 2083
    Adam7 interlaced (`interlace = 1`: exact O(1) sum over all 7 passes):
    rejects invalid dims, invalid `(ct, bd)`, or `interlace notin {0, 1}` with `-1`,
    rejects 61-bit fixnum overflow bombs with `-1`, guarantees every return value is either `-1`
    or strictly within `[1, 2^60 - 1]`, and pins exact Adam7 byte counts (`2x2 RGBA8 -> 19`,
    `8x8 1-bit gray -> 30`, `5x1 1-bit gray -> 8`). -/
theorem png_decoded_bytes_overflow_free_safe (w h ct bd interlace : Int) :
    ((w < 1 ∨ w > 2147483647 ∨ h < 1 ∨ h > 2147483647 ∨
      png_checked_png_ct_bd_valid_p_typed ct bd = false ∨ (interlace ≠ 0 ∧ interlace ≠ 1)) →
      png_checked_png_decoded_bytes_typed w h ct bd interlace = -1) ∧
    (1 ≤ w → w ≤ 2147483647 → 1 ≤ h → h ≤ 2147483647 →
     png_checked_png_ct_bd_valid_p_typed ct bd = true →
      let bpp := png_checked_png_bpp_typed ct bd
      let row_bytes := 1 + Int.fdiv (w * bpp + 7) 8
      (h > Int.fdiv 1152921504606846975 row_bytes →
        png_checked_png_decoded_bytes_typed w h ct bd 0 = -1) ∧
      (h ≤ Int.fdiv 1152921504606846975 row_bytes →
        png_checked_png_decoded_bytes_typed w h ct bd 0 = h * row_bytes ∧
        1 ≤ h * row_bytes ∧ h * row_bytes ≤ 1152921504606846975)) ∧
    (png_checked_png_decoded_bytes_typed w h ct bd interlace = -1 ∨
     (1 ≤ png_checked_png_decoded_bytes_typed w h ct bd interlace ∧
      png_checked_png_decoded_bytes_typed w h ct bd interlace ≤ 1152921504606846975)) ∧
    png_checked_png_decoded_bytes_typed 2 2 6 8 1 = 19 ∧
    png_checked_png_decoded_bytes_typed 8 8 0 1 1 = 30 ∧
    png_checked_png_decoded_bytes_typed 5 1 0 1 1 = 8 ∧
    png_checked_png_decoded_bytes_typed 1 1 6 8 1 = 5 ∧
    png_checked_png_decoded_bytes_typed 2147483647 2147483647 6 16 1 = -1 := by
  have hbad_fn : (w < 1 ∨ w > 2147483647 ∨ h < 1 ∨ h > 2147483647 ∨
      png_checked_png_ct_bd_valid_p_typed ct bd = false ∨ (interlace ≠ 0 ∧ interlace ≠ 1)) →
      png_checked_png_decoded_bytes_typed w h ct bd interlace = -1 := by
    intro hbad
    unfold png_checked_png_decoded_bytes_typed
    by_cases h1 : (((((decide (w < 1)) || (decide (w > 2147483647))) || (decide (h < 1))) ||
                    (decide (h > 2147483647))) || (decide (png_checked_png_bpp_typed ct bd < 1))) = true
    · simp only [h1, ↓reduceDIte]
    · have h1f : (((((decide (w < 1)) || (decide (w > 2147483647))) || (decide (h < 1))) ||
                     (decide (h > 2147483647))) || (decide (png_checked_png_bpp_typed ct bd < 1))) = false :=
        Bool.eq_false_iff.mpr h1
      simp only [h1f, Bool.false_eq_true, ↓reduceDIte]
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at h1f
      have him : interlace ≠ 0 ∧ interlace ≠ 1 := by
        rcases hbad with h' | h' | h' | h' | h' | h'
        · omega
        · omega
        · omega
        · omega
        · have hneg := (png_ct_bd_exhaustive_matrix_and_bpp ct bd).2.1 h'; omega
        · exact h'
      simp only [him.1, him.2, ↓reduceDIte]
  have him0_fn : 1 ≤ w → w ≤ 2147483647 → 1 ≤ h → h ≤ 2147483647 →
      png_checked_png_ct_bd_valid_p_typed ct bd = true →
      let bpp := png_checked_png_bpp_typed ct bd
      let row_bytes := 1 + Int.fdiv (w * bpp + 7) 8
      (h > Int.fdiv 1152921504606846975 row_bytes →
        png_checked_png_decoded_bytes_typed w h ct bd 0 = -1) ∧
      (h ≤ Int.fdiv 1152921504606846975 row_bytes →
        png_checked_png_decoded_bytes_typed w h ct bd 0 = h * row_bytes ∧
        1 ≤ h * row_bytes ∧ h * row_bytes ≤ 1152921504606846975) := by
    intro hw1 hw2 hh1 hh2 hvalid
    have hbpp_b := (png_ct_bd_exhaustive_matrix_and_bpp ct bd).2.2.1 hvalid
    dsimp only
    let rb : Int := 1 + Int.fdiv (w * png_checked_png_bpp_typed ct bd + 7) 8
    have hwb : 1 ≤ w * png_checked_png_bpp_typed ct bd := Int.mul_pos (by omega) (by omega)
    have hrb_ge : 2 ≤ rb := by
      change 2 ≤ 1 + Int.fdiv (w * png_checked_png_bpp_typed ct bd + 7) 8
      have hf : Int.fdiv (w * png_checked_png_bpp_typed ct bd + 7) 8 =
          (w * png_checked_png_bpp_typed ct bd + 7) / 8 := by
        rw [Int.fdiv_eq_ediv]; simp [show (0 : Int) ≤ 8 by omega]
      omega
    have hunfold : png_checked_png_decoded_bytes_typed w h ct bd 0 =
        if h > Int.fdiv 1152921504606846975 rb then -1 else h * rb := by
      unfold png_checked_png_decoded_bytes_typed png_checked_pass_decoded_bytes_typed
        png_checked_div_pos_typed png_checked_max_fixnum_typed
      have hcond : (((((decide (w < 1)) || (decide (w > 2147483647))) || (decide (h < 1))) ||
                     (decide (h > 2147483647))) || (decide (png_checked_png_bpp_typed ct bd < 1))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      have hempty : ((decide (w ≤ 0)) || (decide (h ≤ 0))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hcond, hempty, Bool.false_eq_true, ↓reduceDIte]
      change (if _h : h > (if _h : rb ≤ 0 then 0 else Int.fdiv 1152921504606846975 rb) then -1 else h * rb) = _
      simp only [show ¬ (rb ≤ 0) by omega, ↓reduceDIte]
      by_cases hov : h > Int.fdiv 1152921504606846975 rb
      · simp only [hov, ↓reduceDIte, ↓reduceIte]
      · simp only [hov, ↓reduceDIte, ↓reduceIte]
    rw [hunfold]
    constructor
    · intro hov; change (if h > Int.fdiv 1152921504606846975 rb then -1 else h * rb) = -1
      have hov' : h > Int.fdiv 1152921504606846975 rb := hov
      simp only [hov', ↓reduceIte]
    · intro hle
      have hle' : h ≤ Int.fdiv 1152921504606846975 rb := hle
      have hprod_pos : 1 ≤ h * rb := by
        have := Int.mul_le_mul hh1 (show 1 ≤ rb by omega) (by omega) (by omega); omega
      have hprod_le : h * rb ≤ 1152921504606846975 := by
        have hf : Int.fdiv 1152921504606846975 rb = 1152921504606846975 / rb := by
          rw [Int.fdiv_eq_ediv]; simp [show (0 : Int) ≤ rb by omega]
        rw [hf] at hle'
        have hmul := Int.mul_le_mul_of_nonneg_right hle' (show 0 ≤ rb by omega)
        have hq : (1152921504606846975 / rb) * rb ≤ 1152921504606846975 := by
          have hmod := Int.emod_nonneg 1152921504606846975 (show rb ≠ 0 by omega)
          have hdiv := Int.emod_add_mul_ediv 1152921504606846975 rb
          rw [Int.mul_comm] at hdiv; omega
        omega
      refine ⟨by change (if h > Int.fdiv 1152921504606846975 rb then -1 else h * rb) = h * rb
                 simp only [show ¬ (h > Int.fdiv 1152921504606846975 rb) by omega, ↓reduceIte],
              hprod_pos, hprod_le⟩
  refine ⟨hbad_fn, him0_fn, ?_, by decide, by decide, by decide, by decide, by decide⟩
  by_cases hbad : w < 1 ∨ w > 2147483647 ∨ h < 1 ∨ h > 2147483647 ∨
      png_checked_png_ct_bd_valid_p_typed ct bd = false ∨ (interlace ≠ 0 ∧ interlace ≠ 1)
  · left; exact hbad_fn hbad
  · have hw1 : 1 ≤ w := by omega
    have hw2 : w ≤ 2147483647 := by omega
    have hh1 : 1 ≤ h := by omega
    have hh2 : h ≤ 2147483647 := by omega
    have hvalid : png_checked_png_ct_bd_valid_p_typed ct bd = true := by
      cases hv : png_checked_png_ct_bd_valid_p_typed ct bd
      · exact False.elim (hbad (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl hv))))))
      · rfl
    have hbpp := (png_ct_bd_exhaustive_matrix_and_bpp ct bd).2.2.1 hvalid
    by_cases him0 : interlace = 0
    · subst him0
      have hm := him0_fn hw1 hw2 hh1 hh2 hvalid
      dsimp only at hm
      by_cases hov : h > Int.fdiv 1152921504606846975 (1 + Int.fdiv (w * png_checked_png_bpp_typed ct bd + 7) 8)
      · left; exact hm.1 hov
      · right; have h2 := hm.2 (by omega); rw [h2.1]; exact ⟨h2.2.1, h2.2.2⟩
    · have him1 : interlace = 1 := by omega
      subst him1
      unfold png_checked_png_decoded_bytes_typed
      have hcond : (((((decide (w < 1)) || (decide (w > 2147483647))) || (decide (h < 1))) ||
                     (decide (h > 2147483647))) || (decide (png_checked_png_bpp_typed ct bd < 1))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hcond, Bool.false_eq_true, show ¬ ((1 : Int) = 0) by omega, ↓reduceDIte]
      have ha1 : png_checked_add_adam7_pass_typed 0 w h (png_checked_png_bpp_typed ct bd) 0 8 0 8 = -1 ∨
          (1 ≤ png_checked_add_adam7_pass_typed 0 w h (png_checked_png_bpp_typed ct bd) 0 8 0 8 ∧
           png_checked_add_adam7_pass_typed 0 w h (png_checked_png_bpp_typed ct bd) 0 8 0 8 ≤ 1152921504606846975) := by
        unfold png_checked_add_adam7_pass_typed
        simp only [show ¬ ((0 : Int) < 0) by omega, show ¬ (w ≤ 0) by omega, show ¬ (h ≤ 0) by omega, ↓reduceDIte]
        have hpw : 1 ≤ 1 + png_checked_div_pos_typed (w - 1 - 0) 8 := by
          unfold png_checked_div_pos_typed; simp only [show ¬ ((8 : Int) ≤ 0) by omega, ↓reduceDIte]
          rw [Int.fdiv_eq_ediv]; simp [show (0 : Int) ≤ 8 by omega]; omega
        have hph : 1 ≤ 1 + png_checked_div_pos_typed (h - 1 - 0) 8 := by
          unfold png_checked_div_pos_typed; simp only [show ¬ ((8 : Int) ≤ 0) by omega, ↓reduceDIte]
          rw [Int.fdiv_eq_ediv]; simp [show (0 : Int) ≤ 8 by omega]; omega
        let pb0 := png_checked_pass_decoded_bytes_typed (1 + png_checked_div_pos_typed (w - 1 - 0) 8)
          (1 + png_checked_div_pos_typed (h - 1 - 0) 8) (png_checked_png_bpp_typed ct bd)
        have hpb_ge1 : pb0 = -1 ∨ 1 ≤ pb0 := by
          dsimp only [pb0]; unfold png_checked_pass_decoded_bytes_typed
          have he : ((decide (1 + png_checked_div_pos_typed (w - 1 - 0) 8 ≤ 0)) ||
                     (decide (1 + png_checked_div_pos_typed (h - 1 - 0) 8 ≤ 0))) = false := by
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
          simp only [he, Bool.false_eq_true, ↓reduceDIte]
          split
          · left; rfl
          · right
            have hwb1 : 1 ≤ (1 + png_checked_div_pos_typed (w - 1 - 0) 8) * png_checked_png_bpp_typed ct bd :=
              Int.mul_pos (by omega) (by omega)
            have hdiv1 : 0 ≤ Int.fdiv ((1 + png_checked_div_pos_typed (w - 1 - 0) 8) * png_checked_png_bpp_typed ct bd + 7) 8 := by
              rw [Int.fdiv_eq_ediv]; simp only [show (0 : Int) ≤ 8 by decide, true_or, ↓reduceIte, Int.sub_zero]
              have hnum : 0 ≤ (1 + png_checked_div_pos_typed (w - 1) 8) * png_checked_png_bpp_typed ct bd + 7 := by
                have : w - 1 = w - 1 - 0 := by omega
                rw [this]; omega
              exact Int.ediv_nonneg hnum (by decide)
            exact Int.mul_pos (by omega) (by omega)
        change (if _h : (if _h : pb0 < 0 then true else decide (pb0 > 1152921504606846975 - 0)) = true
                then -1 else 0 + pb0) = -1 ∨ _
        by_cases hlt : pb0 < 0
        · left; simp only [hlt, ↓reduceDIte]
        · by_cases hgt : pb0 > 1152921504606846975 - 0
          · left; simp only [hlt, hgt, decide_true, ↓reduceDIte]
          · right; dsimp only [pb0] at hlt hgt hpb_ge1
            simp only [png_checked_max_fixnum_typed, hlt, hgt, decide_false, Bool.false_eq_true, ↓reduceDIte]
            rcases hpb_ge1 with hneg | hpos <;> omega
      have hstep : ∀ (acc x0 dx y0 dy : Int),
          (acc = -1 ∨ (1 ≤ acc ∧ acc ≤ 1152921504606846975)) →
          png_checked_add_adam7_pass_typed acc w h (png_checked_png_bpp_typed ct bd) x0 dx y0 dy = -1 ∨
          (1 ≤ png_checked_add_adam7_pass_typed acc w h (png_checked_png_bpp_typed ct bd) x0 dx y0 dy ∧
           png_checked_add_adam7_pass_typed acc w h (png_checked_png_bpp_typed ct bd) x0 dx y0 dy ≤ 1152921504606846975) := by
        intro acc x0 dx y0 dy ha
        rcases ha with rfl | ⟨ha1', ha2'⟩
        · left; exact add_adam7_pass_neg1 w h (png_checked_png_bpp_typed ct bd) x0 dx y0 dy
        · unfold png_checked_add_adam7_pass_typed
          simp only [show ¬ (acc < 0) by omega, ↓reduceDIte]
          let pb := png_checked_pass_decoded_bytes_typed
            (if _h : w ≤ x0 then 0 else 1 + png_checked_div_pos_typed (w - 1 - x0) dx)
            (if _h : h ≤ y0 then 0 else 1 + png_checked_div_pos_typed (h - 1 - y0) dy)
            (png_checked_png_bpp_typed ct bd)
          change (if _h : (if _h : pb < 0 then true else decide (pb > 1152921504606846975 - acc)) = true
                  then -1 else acc + pb) = -1 ∨ _
          by_cases hlt : pb < 0
          · left; simp only [hlt, ↓reduceDIte]
          · by_cases hgt : pb > 1152921504606846975 - acc
            · left; simp only [hlt, hgt, decide_true, ↓reduceDIte]
            · right; dsimp only [pb] at hlt hgt
              simp only [png_checked_max_fixnum_typed, hlt, hgt, decide_false, Bool.false_eq_true, ↓reduceDIte]; omega
      exact hstep _ 0 1 1 2 (hstep _ 1 2 0 2 (hstep _ 0 2 2 4 (hstep _ 2 4 0 4 (hstep _ 0 4 4 8 (hstep _ 4 8 0 8 ha1)))))

/-- Universal Theorem 8: `parse-ihdr-core` anti-CVE bomb & field enforcement (`-7`) and
    exact `meta[0..9]` population on success (including `meta[5] = im` for Adam7 and
    `meta[6] = png-decoded-bytes w h ct bd im`):
    rejects zero/overflow dims, `w > max_dim`, `h > max_dim`, overflow-free pixel bombs
    (`h > max_pixels / w`), invalid `(ct, bd)`, non-zero compression/filter methods,
    invalid or forbidden Adam7 interlace (`FLAG-FORBID-INTERLACE = 2`), and decoded-bytes
    bombs (`dec < 1` or `dec > max_decoded_bytes`, for BOTH non-interlaced and Adam7) with `-7`. -/
theorem png_ihdr_pixel_and_decoded_bomb_caps
    (buf mt : List Int) (off flags md mp mdb : Int) :
    let w := png_checked_get_be32_typed buf off
    let h := png_checked_get_be32_typed buf (off + 4)
    let bd := png_checked_get_u8_typed buf (off + 8)
    let ct := png_checked_get_u8_typed buf (off + 9)
    let cm := png_checked_get_u8_typed buf (off + 10)
    let fm := png_checked_get_u8_typed buf (off + 11)
    let im := png_checked_get_u8_typed buf (off + 12)
    let dec := png_checked_png_decoded_bytes_typed w h ct bd im
    (((w < 1 ∨ w > 2147483647 ∨ h < 1 ∨ h > 2147483647) ∨
      (1 ≤ w ∧ (w > md ∨ h > md ∨ h > Int.fdiv mp w)) ∨
      (png_checked_png_ct_bd_valid_p_typed ct bd = false ∨ cm ≠ 0 ∨ fm ≠ 0) ∨
      ((im ≠ 0 ∧ im ≠ 1) ∨ (im = 1 ∧ png_checked_flag_set_p_typed flags 2 = true)) ∨
      (dec < 1 ∨ dec > mdb)) →
     png_checked_parse_ihdr_core_typed buf off flags md mp mdb mt =
       png_checked_meta_fail_typed mt (-7)) ∧
    (1 ≤ w → w ≤ 2147483647 → 1 ≤ h → h ≤ 2147483647 →
     w ≤ md → h ≤ md → h ≤ Int.fdiv mp w →
     png_checked_png_ct_bd_valid_p_typed ct bd = true → cm = 0 → fm = 0 →
     (im = 0 ∨ (im = 1 ∧ png_checked_flag_set_p_typed flags 2 = false)) →
     1 ≤ dec → dec ≤ mdb →
     png_checked_parse_ihdr_core_typed buf off flags md mp mdb mt =
       png_checked_meta_write_typed mt (off + 13) w h bd ct im dec 1 0 0) := by
  dsimp only
  unfold png_checked_parse_ihdr_core_typed
  dsimp only
  generalize hw_eq : png_checked_get_be32_typed buf off = w
  generalize hh_eq : png_checked_get_be32_typed buf (off + 4) = h
  generalize hbd_eq : png_checked_get_u8_typed buf (off + 8) = bd
  generalize hct_eq : png_checked_get_u8_typed buf (off + 9) = ct
  generalize hcm_eq : png_checked_get_u8_typed buf (off + 10) = cm
  generalize hfm_eq : png_checked_get_u8_typed buf (off + 11) = fm
  generalize him_eq : png_checked_get_u8_typed buf (off + 12) = im
  constructor
  · intro hbad
    by_cases hc1 : ((((decide (w < 1)) || (decide (w > 2147483647))) || (decide (h < 1))) ||
                    (decide (h > 2147483647))) = true
    · simp only [hc1, ↓reduceDIte]
    · have hc1f : ((((decide (w < 1)) || (decide (w > 2147483647))) || (decide (h < 1))) ||
                     (decide (h > 2147483647))) = false := Bool.eq_false_iff.mpr hc1
      have hdp : png_checked_div_pos_typed mp w = Int.fdiv mp w := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hc1f
        unfold png_checked_div_pos_typed; simp only [show ¬ (w ≤ 0) by omega, ↓reduceDIte]
      simp only [hc1f, Bool.false_eq_true, hdp, ↓reduceDIte]
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hc1f
      by_cases hc2 : (if _h : w > md then true else if _h : h > md then true else decide (h > Int.fdiv mp w)) = true
      · simp only [hc2, ↓reduceDIte]
      · have hc2f : (if _h : w > md then true else if _h : h > md then true else decide (h > Int.fdiv mp w)) = false :=
          Bool.eq_false_iff.mpr hc2
        simp only [hc2f, Bool.false_eq_true, ↓reduceDIte]
        by_cases hc3 : (((!png_checked_png_ct_bd_valid_p_typed ct bd) || (!decide (cm = 0))) ||
                        (!decide (fm = 0))) = true
        · simp only [hc3, ↓reduceDIte]
        · have hc3f : (((!png_checked_png_ct_bd_valid_p_typed ct bd) || (!decide (cm = 0))) ||
                        (!decide (fm = 0))) = false := Bool.eq_false_iff.mpr hc3
          simp only [hc3f, Bool.false_eq_true, ↓reduceDIte]
          by_cases hc4 : (if _h : ((!decide (im = 0)) && (!decide (im = 1))) = true then true
                          else if _h : im = 1 then png_checked_flag_set_p_typed flags 2 else false) = true
          · simp only [hc4, ↓reduceDIte]
          · have hc4f : (if _h : ((!decide (im = 0)) && (!decide (im = 1))) = true then true
                          else if _h : im = 1 then png_checked_flag_set_p_typed flags 2 else false) = false :=
              Bool.eq_false_iff.mpr hc4
            simp only [hc4f, Bool.false_eq_true, ↓reduceDIte]
            have hdec_bad : png_checked_png_decoded_bytes_typed w h ct bd im < 1 ∨
                png_checked_png_decoded_bytes_typed w h ct bd im > mdb := by
              rcases hbad with h1 | h2 | h3 | h4 | h5
              · omega
              · exfalso; apply hc2
                rcases h2.2 with ha | hb | hc
                · simp only [ha, ↓reduceDIte]
                · by_cases ha' : w > md <;> simp only [ha', hb, ↓reduceDIte]
                · by_cases ha' : w > md <;> by_cases hb' : h > md <;>
                    simp only [ha', hb', hc, decide_true, ↓reduceDIte]
              · exfalso; apply hc3
                simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]
                rcases h3 with ha | hb | hc
                · left; left; exact ha
                · left; right; exact hb
                · right; exact hc
              · exfalso; apply hc4
                rcases h4 with ⟨hi0, hi1⟩ | ⟨hi1, hf2⟩
                · have hne : ((!decide (im = 0)) && (!decide (im = 1))) = true := by
                    simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; exact ⟨hi0, hi1⟩
                  simp only [hne, ↓reduceDIte]
                · subst hi1; simp only [hf2, show ¬ ((1 : Int) = 0) by omega, decide_true, decide_false,
                                        Bool.not_true, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]
              · exact h5
            have hc5 : ((decide (png_checked_png_decoded_bytes_typed w h ct bd im < 1)) ||
                        (decide (png_checked_png_decoded_bytes_typed w h ct bd im > mdb))) = true := by
              simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hdec_bad
            simp only [hc5, ↓reduceDIte]
  · intro hw1 hw2 hh1 hh2 hwm hhm hmp hctv hcm0 hfm0 him hdec1 hdecm
    have hc1 : ((((decide (w < 1)) || (decide (w > 2147483647))) || (decide (h < 1))) ||
                (decide (h > 2147483647))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hdp : png_checked_div_pos_typed mp w = Int.fdiv mp w := by
      unfold png_checked_div_pos_typed; simp only [show ¬ (w ≤ 0) by omega, ↓reduceDIte]
    have hc3 : (((!png_checked_png_ct_bd_valid_p_typed ct bd) || (!decide (cm = 0))) ||
                (!decide (fm = 0))) = false := by
      simp only [hctv, hcm0, hfm0, decide_true, Bool.not_true, Bool.or_self]
    have hc4 : (if _h : ((!decide (im = 0)) && (!decide (im = 1))) = true then true
                else if _h : im = 1 then png_checked_flag_set_p_typed flags 2 else false) = false := by
      rcases him with rfl | ⟨rfl, hf2⟩
      · rfl
      · simp only [hf2, show ¬ ((1 : Int) = 0) by omega, decide_true, decide_false,
                   Bool.not_true, Bool.and_false, Bool.false_eq_true, ↓reduceDIte]
    have hc5 : ((decide (png_checked_png_decoded_bytes_typed w h ct bd im < 1)) ||
                (decide (png_checked_png_decoded_bytes_typed w h ct bd im > mdb))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc1, hdp, show ¬ (w > md) by omega, show ¬ (h > md) by omega,
               show ¬ (h > Int.fdiv mp w) by omega, decide_false, hc3, hc4, hc5,
               Bool.false_eq_true, ↓reduceDIte]

/-! ## Section 3: Universal Protocol, Scanner-State & Encoder Theorems (Theorems 9..18) -/

/-- Universal Theorem 9: RFC 2083 `PLTE` palette rules (`-8`):
    (1) Color types `0` (grayscale) and `4` (grayscale+alpha), duplicate `PLTE`, `PLTE` after `IDAT`,
        and `PLTE` after `tRNS` are universally rejected with `-8`;
    (2) Length `< 3`, `> 768`, or `clen % 3 != 0` is universally rejected with `-8`;
    (3) For indexed color (`ct = 3`), `clen / 3 > 2^bd` (`indexed-max-plte bd`) is rejected with `-8`;
    (4) Otherwise `check-plte` returns exact palette entry count `clen / 3` in `[1, 256]`. -/
theorem png_plte_rules_and_prohibitions
    (ct bd clen idat_state plte_entries : Int) (has_trns : Bool) :
    (png_checked_indexed_max_plte_typed 1 = 2 ∧ png_checked_indexed_max_plte_typed 2 = 4 ∧
     png_checked_indexed_max_plte_typed 4 = 16 ∧ png_checked_indexed_max_plte_typed 8 = 256) ∧
    ((ct = 0 ∨ ct = 4 ∨ plte_entries > 0 ∨ idat_state > 0 ∨ has_trns = true) →
      png_checked_check_plte_typed ct bd clen idat_state plte_entries has_trns = -8) ∧
    ((clen < 3 ∨ clen > 768 ∨ Int.fmod clen 3 ≠ 0) →
      png_checked_check_plte_typed ct bd clen idat_state plte_entries has_trns = -8) ∧
    (ct = 3 → Int.fdiv clen 3 > png_checked_indexed_max_plte_typed bd →
      png_checked_check_plte_typed ct bd clen idat_state plte_entries has_trns = -8) ∧
    (ct ≠ 0 → ct ≠ 4 → plte_entries ≤ 0 → idat_state ≤ 0 → has_trns = false →
     3 ≤ clen → clen ≤ 768 → Int.fmod clen 3 = 0 →
     (ct = 3 → Int.fdiv clen 3 ≤ png_checked_indexed_max_plte_typed bd) →
      png_checked_check_plte_typed ct bd clen idat_state plte_entries has_trns = Int.fdiv clen 3 ∧
      1 ≤ Int.fdiv clen 3 ∧ Int.fdiv clen 3 ≤ 256) := by
  refine ⟨⟨rfl, rfl, rfl, rfl⟩, ?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold png_checked_check_plte_typed
    have hc : (((((decide (ct = 0)) || (decide (ct = 4))) || (decide (plte_entries > 0))) ||
                (decide (idat_state > 0))) || has_trns) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hbad with h | h | h | h | h <;> simp [h]
    simp only [hc, ↓reduceDIte]
  · intro hlen
    unfold png_checked_check_plte_typed
    split
    · rfl
    · have hc : (((decide (clen < 3)) || (decide (clen > 768))) ||
                 (!(decide (Int.fmod clen 3 = 0)))) = true := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]
        rcases hlen with h | h | h
        · left; left; exact h
        · left; right; exact h
        · right; exact h
      simp only [hc, ↓reduceDIte]
  · intro hct3 hgt
    unfold png_checked_check_plte_typed
    split
    · rfl
    · split
      · rfl
      · simp only [hct3, ↓reduceDIte, hgt, decide_true]
  · intro hc0 hc4 hp0 hi0 hnt hlo hhi hmod hidx
    unfold png_checked_check_plte_typed
    have h1 : (((((decide (ct = 0)) || (decide (ct = 4))) || (decide (plte_entries > 0))) ||
                (decide (idat_state > 0))) || has_trns) = false := by
      subst hnt
      simp only [Bool.or_false, Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have h2 : (((decide (clen < 3)) || (decide (clen > 768))) ||
               (!(decide (Int.fmod clen 3 = 0)))) = false := by
      simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq]
      exact ⟨⟨by omega, by omega⟩, hmod⟩
    have h3 : (if _h : ct = 3 then decide (Int.fdiv clen 3 > png_checked_indexed_max_plte_typed bd)
               else false) = false := by
      by_cases hct3 : ct = 3
      · simp only [hct3, ↓reduceDIte, decide_eq_false_iff_not]; have := hidx hct3; omega
      · simp only [hct3, ↓reduceDIte]
    have hdiv : Int.fdiv clen 3 = clen / 3 := by
      rw [Int.fdiv_eq_ediv]; simp [show (0 : Int) ≤ 3 by omega]
    simp only [h1, h2, h3, Bool.false_eq_true, ↓reduceDIte]
    refine ⟨trivial, ?_, ?_⟩ <;> (rw [hdiv]; omega)

/-- Universal Theorem 10: RFC 2083 `tRNS` transparency rules (`-8`):
    (1) Duplicate `tRNS`, `tRNS` after `IDAT`, and alpha color types `4` and `6` are universally `-8`;
    (2) `ct = 0` accepts iff `clen = 2`, `ct = 2` accepts iff `clen = 6`, `ct = 3` accepts iff
        `plte_entries > 0` and `1 <= clen <= plte_entries`, and all other color types return `-8`. -/
theorem png_trns_rules_and_prohibitions
    (ct clen idat_state plte_entries : Int) (has_trns : Bool) :
    ((has_trns = true ∨ idat_state > 0 ∨ ct = 4 ∨ ct = 6) →
      png_checked_check_trns_typed ct clen idat_state plte_entries has_trns = -8) ∧
    (has_trns = false → idat_state ≤ 0 →
      (ct = 0 → png_checked_check_trns_typed 0 clen idat_state plte_entries false =
                  if clen = 2 then 0 else -8) ∧
      (ct = 2 → png_checked_check_trns_typed 2 clen idat_state plte_entries false =
                  if clen = 6 then 0 else -8) ∧
      (ct = 3 → png_checked_check_trns_typed 3 clen idat_state plte_entries false =
                  if plte_entries > 0 ∧ 1 ≤ clen ∧ clen ≤ plte_entries then 0 else -8) ∧
      (ct ≠ 0 → ct ≠ 2 → ct ≠ 3 →
        png_checked_check_trns_typed ct clen idat_state plte_entries false = -8)) := by
  constructor
  · intro hbad
    unfold png_checked_check_trns_typed
    have hc : (((has_trns || (decide (idat_state > 0))) || (decide (ct = 4))) || (decide (ct = 6))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hbad with h | h | h | h <;> simp [h]
    simp only [hc, ↓reduceDIte]
  · intro hnt hi0
    subst hnt
    refine ⟨?_, ?_, ?_, ?_⟩
    · intro _
      unfold png_checked_check_trns_typed
      have h1 : (((false || (decide (idat_state > 0))) || (decide ((0 : Int) = 4))) || (decide ((0 : Int) = 6))) = false := by
        simp only [Bool.false_or, Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [h1, Bool.false_eq_true, ↓reduceDIte]
      by_cases h2 : clen = 2 <;> simp only [h2, ↓reduceDIte, ↓reduceIte]
    · intro _
      unfold png_checked_check_trns_typed
      have h1 : (((false || (decide (idat_state > 0))) || (decide ((2 : Int) = 4))) || (decide ((2 : Int) = 6))) = false := by
        simp only [Bool.false_or, Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [h1, Bool.false_eq_true, show ¬ ((2 : Int) = 0) by omega, ↓reduceDIte]
      by_cases h6 : clen = 6 <;> simp only [h6, ↓reduceDIte, ↓reduceIte]
    · intro _
      unfold png_checked_check_trns_typed
      have h1 : (((false || (decide (idat_state > 0))) || (decide ((3 : Int) = 4))) || (decide ((3 : Int) = 6))) = false := by
        simp only [Bool.false_or, Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [h1, Bool.false_eq_true, show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte]
      by_cases hok : plte_entries > 0 ∧ 1 ≤ clen ∧ clen ≤ plte_entries
      · have hbt : (((decide (plte_entries > 0)) && (decide (clen ≥ 1))) && (decide (clen ≤ plte_entries))) = true := by
          simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
        rw [hbt]; simp only [hok, true_and, ↓reduceDIte, ↓reduceIte]
      · have hbf : (((decide (plte_entries > 0)) && (decide (clen ≥ 1))) && (decide (clen ≤ plte_entries))) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        rw [hbf]; simp only [hok, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    · intro h0 h2 h3
      unfold png_checked_check_trns_typed
      split
      · rfl
      · simp only [h0, h2, h3, ↓reduceDIte]

/-- Universal Theorem 11: duplicate `IHDR` (`-6`) and unknown critical chunk (`-9`) rejection:
    for ANY unknown chunk tag (outside `{IHDR, PLTE, tRNS, iCCP, zTXt, iTXt}`),
    `(t0 & 32) == 0` (including every uppercase ASCII first letter `'A'..'Z'`) is universally
    rejected with `-9`, while `(t0 & 32) != 0` (including every lowercase `'a'..'z'`) returns `0`. -/
theorem png_unknown_critical_and_dup_ihdr_rejected
    (tag t0 clen flags ct bd max_anc idat_state plte_entries : Int) (has_trns : Bool) :
    png_checked_check_other_chunk_typed 1229472850 t0 clen flags ct bd max_anc
      idat_state plte_entries has_trns = -6 ∧
    (tag ≠ 1229472850 → tag ≠ 1347179589 → tag ≠ 1951551059 →
     tag ≠ 1766015824 → tag ≠ 2052348020 → tag ≠ 1767135348 →
      (aFxAndInt t0 32 = 0 →
        png_checked_check_other_chunk_typed tag t0 clen flags ct bd max_anc
          idat_state plte_entries has_trns = -9) ∧
      (65 ≤ t0 → t0 ≤ 90 →
        png_checked_check_other_chunk_typed tag t0 clen flags ct bd max_anc
          idat_state plte_entries has_trns = -9) ∧
      (aFxAndInt t0 32 ≠ 0 →
        png_checked_check_other_chunk_typed tag t0 clen flags ct bd max_anc
          idat_state plte_entries has_trns = 0) ∧
      (97 ≤ t0 → t0 ≤ 122 →
        png_checked_check_other_chunk_typed tag t0 clen flags ct bd max_anc
          idat_state plte_entries has_trns = 0)) := by
  constructor
  · unfold png_checked_check_other_chunk_typed; rfl
  · intro h1 h2 h3 h4 h5 h6
    have hnb : png_checked_ancillary_bomb_tag_p_typed tag = false := by
      unfold png_checked_ancillary_bomb_tag_p_typed
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; exact ⟨⟨h4, h5⟩, h6⟩
    have hbase : png_checked_check_other_chunk_typed tag t0 clen flags ct bd max_anc
        idat_state plte_entries has_trns = if aFxAndInt t0 32 = 0 then -9 else 0 := by
      unfold png_checked_check_other_chunk_typed
      simp only [h1, h2, h3, hnb, Bool.false_eq_true, ↓reduceDIte]
      by_cases hz : aFxAndInt t0 32 = 0 <;> simp only [hz, ↓reduceDIte, ↓reduceIte]
    rw [hbase]
    refine ⟨fun hz => by simp only [hz, ↓reduceIte],
            fun hlo hhi => by simp only [fxand32_upper_zero t0 hlo hhi, ↓reduceIte],
            fun hnz => by simp only [hnz, ↓reduceIte],
            fun hlo hhi => by
              have h32 := fxand32_lower_32 t0 hlo hhi
              simp only [show aFxAndInt t0 32 ≠ 0 by omega, ↓reduceIte]⟩

/-- Universal Theorem 12: ancillary decompression-bomb caps (`-11` for `iCCP`/`zTXt`/`iTXt`) and
    DoS caps (`-10` for `max-chunks` and `max-idat-bytes`). -/
theorem png_ancillary_bomb_and_dos_caps_rejected
    (tag t0 clen flags ct bd max_anc idat_state plte_entries : Int) (has_trns : Bool) :
    (png_checked_ancillary_bomb_tag_p_typed tag = true ↔
      tag = 1766015824 ∨ tag = 2052348020 ∨ tag = 1767135348) ∧
    (png_checked_ancillary_bomb_tag_p_typed tag = true →
      png_checked_check_other_chunk_typed tag t0 clen flags ct bd max_anc
        idat_state plte_entries has_trns =
        if png_checked_flag_set_p_typed flags 4 = true ∨ clen > max_anc then -11 else 0) ∧
    (∀ (buf mt : List Int) (cur end_ mc mi ma chunks is_ ib pe rem : Int) (ht : Bool) (hrem : rem ≥ 0),
      cur < end_ → rem > 0 → end_ - cur ≥ 12 → chunks ≥ mc →
      png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc mi ma
        chunks is_ ib pe ht mt rem hrem = png_checked_meta_fail_typed mt (-10)) ∧
    (∀ (buf mt : List Int) (pos end_ md mp mdb mi ma : Int),
      10 ≤ aI64VecLenTyped mt →
      0 ≤ pos → pos + 20 ≤ end_ → end_ ≤ aU8VecLenTyped buf → 0 ≤ flags → flags ≤ 31 →
      0 ≤ md → 0 ≤ mp → 0 ≤ mdb → 0 ≤ mi → 0 ≤ ma →
      png_checked_png_has_sig_p_typed buf pos end_ = true →
      png_checked_png_validate_into_typed buf pos end_ flags md mp mdb 0 mi ma mt =
        png_checked_meta_fail_typed mt (-10)) := by
  have hbt : png_checked_ancillary_bomb_tag_p_typed tag = true ↔
      tag = 1766015824 ∨ tag = 2052348020 ∨ tag = 1767135348 := by
    unfold png_checked_ancillary_bomb_tag_p_typed
    simp only [Bool.or_eq_true, decide_eq_true_eq]
    constructor <;> intro h <;> omega
  refine ⟨hbt, ?_, ?_, ?_⟩
  · intro hb
    have htag := hbt.mp hb
    unfold png_checked_check_other_chunk_typed
    simp only [show tag ≠ 1229472850 by omega, show tag ≠ 1347179589 by omega,
               show tag ≠ 1951551059 by omega, hb, ↓reduceDIte]
    by_cases hkill : png_checked_flag_set_p_typed flags 4 = true ∨ clen > max_anc
    · have hc : (png_checked_flag_set_p_typed flags 4 || decide (clen > max_anc)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hkill
      simp only [hc, hkill, ↓reduceDIte, ↓reduceIte]
    · have hc : (png_checked_flag_set_p_typed flags 4 || decide (clen > max_anc)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]
        exact ⟨by cases h : png_checked_flag_set_p_typed flags 4
                  · rfl
                  · exact False.elim (hkill (Or.inl h)),
               fun hgt => hkill (Or.inr hgt)⟩
      simp only [hc, hkill, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
  · intro buf mt cur end_ mc mi ma chunks is_ ib pe rem ht hrem h1 h2 h3 h4
    unfold png_checked_scan_chunks_loop_typed
    simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
               show ¬ (end_ - cur < 12) by omega, h4, ↓reduceDIte]
  · intro buf mt pos end_ md mp mdb mi ma hmt hp0 hpe20 he1 hf0 hf1 hmd0 hmp0 hmdb0 hmi0 hma0 hsig
    have hlen_nn : 0 ≤ aU8VecLenTyped buf := by
      unfold aU8VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _
    have hcb : png_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
      unfold png_checked_check_bounds_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : png_checked_png_flags_valid_p_typed flags = true := by
      unfold png_checked_png_flags_valid_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    unfold png_checked_png_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfv, hsig,
               Bool.not_true, Bool.false_eq_true,
               show ¬ (md < 0) by omega, show ¬ (mp < 0) by omega, show ¬ (mdb < 0) by omega,
               show ¬ ((0 : Int) < 0) by omega, show ¬ (mi < 0) by omega, show ¬ (ma < 0) by omega,
               decide_false, show ¬ (end_ - (pos + 8) < 12) by omega,
               show (0 : Int) ≤ 0 by omega, ↓reduceDIte]

private theorem check_other_chunk_mono (tag t0 clen flags ct bd ma1 ma2 is_ pe : Int) (ht : Bool)
    (hle : ma1 ≤ ma2)
    (hok : 0 ≤ png_checked_check_other_chunk_typed tag t0 clen flags ct bd ma1 is_ pe ht) :
    png_checked_check_other_chunk_typed tag t0 clen flags ct bd ma2 is_ pe ht =
      png_checked_check_other_chunk_typed tag t0 clen flags ct bd ma1 is_ pe ht := by
  unfold png_checked_check_other_chunk_typed at hok ⊢
  by_cases h1 : tag = 1229472850
  · simp only [h1, ↓reduceDIte]
  · simp only [h1, ↓reduceDIte] at hok ⊢
    by_cases h2 : tag = 1347179589
    · simp only [h2, ↓reduceDIte]
    · simp only [h2, ↓reduceDIte] at hok ⊢
      by_cases h3 : tag = 1951551059
      · simp only [h3, ↓reduceDIte]
      · simp only [h3, ↓reduceDIte] at hok ⊢
        by_cases hb : png_checked_ancillary_bomb_tag_p_typed tag = true
        · simp only [hb, ↓reduceDIte] at hok ⊢
          by_cases hk1 : (png_checked_flag_set_p_typed flags 4 || decide (clen > ma1)) = true
          · simp only [hk1, ↓reduceDIte] at hok; omega
          · have hk1f : (png_checked_flag_set_p_typed flags 4 || decide (clen > ma1)) = false :=
              Bool.eq_false_iff.mpr hk1
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hk1f
            have hk2f : (png_checked_flag_set_p_typed flags 4 || decide (clen > ma2)) = false := by
              simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; exact ⟨hk1f.1, by omega⟩
            simp only [hk1, hk2f, Bool.false_eq_true, ↓reduceDIte]
        · simp only [hb, Bool.false_eq_true, ↓reduceDIte]

/-- Universal Theorem 13: full chunk-scanner DoS cap monotonicity across `max-chunks`,
    `max-idat-bytes`, and `max-ancillary-bytes`: if `scan-chunks-start` succeeds (`rc >= 0`)
    under tighter caps `(mc1, mi1, ma1)`, it produces the EXACT same metadata vector under
    any looser caps `(mc2, mi2, ma2)` (contrapositively, tightening caps never accepts a rejected stream). -/
theorem png_scan_chunks_dos_cap_monotonicity
    (buf mt : List Int) (p1 end_ flags ct bd mc1 mc2 mi1 mi2 ma1 ma2 : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) (hmc : mc1 ≤ mc2) (hmi : mi1 ≤ mi2) (hma : ma1 ≤ ma2)
    (hok : 0 ≤ png_checked_png_meta_rc_typed
      (png_checked_scan_chunks_start_typed buf p1 end_ flags ct bd mc1 mi1 ma1 mt)) :
    png_checked_scan_chunks_start_typed buf p1 end_ flags ct bd mc2 mi2 ma2 mt =
      png_checked_scan_chunks_start_typed buf p1 end_ flags ct bd mc1 mi1 ma1 mt := by
  have scan_chunks_mono_nat : ∀ (k : Nat)
      (buf mt : List Int) (cur end_ flags ct bd mc1 mc2 mi1 mi2 ma1 ma2 chunks is_ ib pe : Int)
      (ht : Bool),
      10 ≤ aI64VecLenTyped mt → mc1 ≤ mc2 → mi1 ≤ mi2 → ma1 ≤ ma2 →
      0 ≤ png_checked_png_meta_rc_typed
            (png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc1 mi1 ma1
              chunks is_ ib pe ht mt (↑k) (by omega)) →
      png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc2 mi2 ma2
        chunks is_ ib pe ht mt (↑k) (by omega) =
      png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc1 mi1 ma1
        chunks is_ ib pe ht mt (↑k) (by omega) := by
    intro k
    have hrc_fail := meta_fail_rc_typed
    induction k with
    | zero =>
      intro buf mt cur end_ flags ct bd mc1 mc2 mi1 mi2 ma1 ma2 chunks is_ ib pe ht hm _ _ _ hok
      unfold png_checked_scan_chunks_loop_typed at hok ⊢
      by_cases hc : cur ≥ end_
      · simp only [hc, ↓reduceDIte]
      · simp only [hc, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    | succ m ih =>
      intro buf mt cur end_ flags ct bd mc1 mc2 mi1 mi2 ma1 ma2 chunks is_ ib pe ht hm hmc hmi hma hok
      conv at hok => arg 2; arg 1; unfold png_checked_scan_chunks_loop_typed
      conv => lhs; unfold png_checked_scan_chunks_loop_typed
      conv => rhs; unfold png_checked_scan_chunks_loop_typed
      simp only [show ¬ ((↑(m + 1) : Int) ≤ 0) by omega, show (↑(m + 1) : Int) - 1 = (↑m : Int) by omega,
                 ↓reduceDIte] at hok ⊢
      by_cases h1 : cur ≥ end_
      · simp only [h1, ↓reduceDIte]
      · simp only [h1, ↓reduceDIte] at hok ⊢
        by_cases h2 : end_ - cur < 12
        · simp only [h2, ↓reduceDIte]
        · simp only [h2, ↓reduceDIte] at hok ⊢
          by_cases h3 : chunks ≥ mc1
          · simp only [h3, ↓reduceDIte, hrc_fail mt (-10) hm] at hok; omega
          · simp only [h3, ↓reduceDIte] at hok
            simp only [h3, show ¬ (chunks ≥ mc2) by omega, ↓reduceDIte]
            by_cases h4 : png_checked_check_chunk_frame_typed buf cur end_ flags < 0
            · simp only [h4, ↓reduceDIte]
            · simp only [h4, ↓reduceDIte] at hok ⊢
              by_cases h5 : png_checked_get_be32_typed buf (cur + 4) = 1229278788
              · simp only [h5, ↓reduceDIte]
              · simp only [h5, ↓reduceDIte] at hok ⊢
                by_cases h6 : png_checked_get_be32_typed buf (cur + 4) = 1229209940
                · simp only [h6, ↓reduceDIte] at hok ⊢
                  by_cases h7 : ((decide (is_ = 2)) || ((decide (ct = 3)) && (decide (pe = 0)))) = true
                  · simp only [h7, ↓reduceDIte]
                  · simp only [h7, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
                    by_cases h8 : png_checked_check_chunk_frame_typed buf cur end_ flags > mi1 - ib
                    · simp only [h8, ↓reduceDIte, hrc_fail mt (-10) hm] at hok; omega
                    · simp only [h8, ↓reduceDIte] at hok
                      simp only [h8, show ¬ (png_checked_check_chunk_frame_typed buf cur end_ flags > mi2 - ib) by omega,
                                 ↓reduceDIte]
                      exact ih buf mt _ end_ flags ct bd mc1 mc2 mi1 mi2 ma1 ma2 (chunks + 1) 1 _ pe ht
                        hm hmc hmi hma hok
                · simp only [h6, ↓reduceDIte] at hok ⊢
                  by_cases h9 : png_checked_check_other_chunk_typed
                      (png_checked_get_be32_typed buf (cur + 4))
                      (png_checked_get_u8_typed buf (cur + 4))
                      (png_checked_check_chunk_frame_typed buf cur end_ flags)
                      flags ct bd ma1 (if _h : is_ = 1 then 2 else is_) pe ht < 0
                  · simp only [h9, ↓reduceDIte, hrc_fail mt _ hm] at hok; omega
                  · have hmono := check_other_chunk_mono
                      (png_checked_get_be32_typed buf (cur + 4))
                      (png_checked_get_u8_typed buf (cur + 4))
                      (png_checked_check_chunk_frame_typed buf cur end_ flags)
                      flags ct bd ma1 ma2 (if _h : is_ = 1 then 2 else is_) pe ht hma (by omega)
                    rw [hmono]
                    simp only [h9, ↓reduceDIte] at hok ⊢
                    exact ih buf mt _ end_ flags ct bd mc1 mc2 mi1 mi2 ma1 ma2 (chunks + 1)
                      (if _h : is_ = 1 then 2 else is_) ib _ _ hm hmc hmi hma hok
  unfold png_checked_scan_chunks_start_typed at hok ⊢
  by_cases hbad : ((decide (p1 < 0)) || (decide (p1 > end_))) = true
  · simp only [hbad, ↓reduceDIte]
  · have hbf : ((decide (p1 < 0)) || (decide (p1 > end_))) = false := Bool.eq_false_iff.mpr hbad
    simp only [hbf, Bool.false_eq_true, ↓reduceDIte] at hok ⊢
    have hnn : 0 ≤ (end_ - p1) + 1 := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hbf; omega
    obtain ⟨k, hk⟩ := Int.eq_ofNat_of_zero_le hnn
    have hres := scan_chunks_mono_nat k buf mt p1 end_ flags ct bd mc1 mc2 mi1 mi2 ma1 ma2 1 0 0 0 false
      hmt hmc hmi hma (by simpa only [hk] using hok)
    simpa only [hk] using hres

/-- Universal Theorem 14: IEEE 802.3 CRC-32 out-of-bounds `-1`, exact 8-bit GF(2) reflected
    basis constants for `0xEDB88320`, exact `"IEND"` and `""` CRC-32 vectors, and universal
    `check-chunk-frame` CRC-32 mismatch (`-5`) vs match / `FLAG-SKIP-CRC` acceptance. -/
theorem png_crc32_and_frame_mismatch_exact (buf : List Int) (pos clen cur end_ flags : Int) :
    (png_checked_check_span_typed (aU8VecLenTyped buf) pos clen = false →
      png_checked_png_crc32_typed buf pos clen = -1) ∧
    (png_checked_crc32_step_byte_typed 0 1 = 1996959894 ∧
     png_checked_crc32_step_byte_typed 0 2 = 3993919788 ∧
     png_checked_crc32_step_byte_typed 0 4 = 124634137 ∧
     png_checked_crc32_step_byte_typed 0 8 = 249268274 ∧
     png_checked_crc32_step_byte_typed 0 16 = 498536548 ∧
     png_checked_crc32_step_byte_typed 0 32 = 997073096 ∧
     png_checked_crc32_step_byte_typed 0 64 = 1994146192 ∧
     png_checked_crc32_step_byte_typed 0 128 = 3988292384) ∧
    png_checked_png_crc32_typed [] 0 0 = 0 ∧
    png_checked_png_crc32_typed [73, 69, 78, 68] 0 4 = 2923585666 ∧
    png_checked_crc32_iend_typed = 2923585666 ∧
    (12 ≤ end_ - cur →
     let flen := png_checked_get_be32_typed buf cur
     flen ≤ 2147483647 →
     png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 4)) = true →
     png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 5)) = true →
     png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 6)) = true →
     png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 7)) = true →
     aFxAndInt (png_checked_get_u8_typed buf (cur + 6)) 32 = 0 →
     flen ≤ (end_ - cur) - 12 →
     (png_checked_png_crc_enabled_p_typed flags = true →
      png_checked_png_crc32_typed buf (cur + 4) (4 + flen) ≠
        png_checked_get_be32_typed buf (cur + 8 + flen) →
      png_checked_check_chunk_frame_typed buf cur end_ flags = -5) ∧
     ((png_checked_png_crc_enabled_p_typed flags = false ∨
       png_checked_png_crc32_typed buf (cur + 4) (4 + flen) =
         png_checked_get_be32_typed buf (cur + 8 + flen)) →
      png_checked_check_chunk_frame_typed buf cur end_ flags = flen)) := by
  have hs0 : png_checked_crc32_step_byte_typed 4294967295 73 = 587065670 := by decide
  have hs1 : png_checked_crc32_step_byte_typed 587065670 69 = 2569776211 := by decide
  have hs2 : png_checked_crc32_step_byte_typed 2569776211 78 = 1671382901 := by decide
  have hs3 : png_checked_crc32_step_byte_typed 1671382901 68 = 1371381629 := by decide
  have hfin : aFxXorInt 1371381629 4294967295 = 2923585666 := by decide
  have hfin0 : aFxXorInt 4294967295 4294967295 = 0 := by decide
  refine ⟨?_, ⟨by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide⟩,
          ?_, ?_, ?_, ?_⟩
  · intro hsp
    unfold png_checked_png_crc32_typed
    simp only [hsp, Bool.not_false, ↓reduceDIte]
  · unfold png_checked_png_crc32_typed
    simp only [show png_checked_check_span_typed (aU8VecLenTyped []) 0 0 = true by decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte, Int.add_zero]
    unfold png_checked_crc32_loop_typed
    simp only [show (0 : Int) ≥ 0 by omega, ↓reduceDIte, hfin0]
  · unfold png_checked_png_crc32_typed
    simp only [show png_checked_check_span_typed (aU8VecLenTyped [73, 69, 78, 68]) 0 4 = true by decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte, Int.zero_add]
    unfold png_checked_crc32_loop_typed; simp only [show ¬ ((0 : Int) ≥ 4) by omega, show ¬ ((4 : Int) ≤ 0) by omega, ↓reduceDIte]
    simp only [show png_checked_get_u8_typed [73, 69, 78, 68] 0 = 73 by decide, hs0,
               show (0 : Int) + 1 = 1 by rfl, show (4 : Int) - 1 = 3 by rfl]
    unfold png_checked_crc32_loop_typed; simp only [show ¬ ((1 : Int) ≥ 4) by omega, show ¬ ((3 : Int) ≤ 0) by omega, ↓reduceDIte]
    simp only [show png_checked_get_u8_typed [73, 69, 78, 68] 1 = 69 by decide, hs1,
               show (1 : Int) + 1 = 2 by rfl, show (3 : Int) - 1 = 2 by rfl]
    unfold png_checked_crc32_loop_typed; simp only [show ¬ ((2 : Int) ≥ 4) by omega, show ¬ ((2 : Int) ≤ 0) by omega, ↓reduceDIte]
    simp only [show png_checked_get_u8_typed [73, 69, 78, 68] 2 = 78 by decide, hs2,
               show (2 : Int) + 1 = 3 by rfl, show (2 : Int) - 1 = 1 by rfl]
    unfold png_checked_crc32_loop_typed; simp only [show ¬ ((3 : Int) ≥ 4) by omega, show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte]
    simp only [show png_checked_get_u8_typed [73, 69, 78, 68] 3 = 68 by decide, hs3,
               show (3 : Int) + 1 = 4 by rfl, show (1 : Int) - 1 = 0 by rfl]
    unfold png_checked_crc32_loop_typed; simp only [show (4 : Int) ≥ 4 by omega, ↓reduceDIte, hfin]
  · unfold png_checked_crc32_iend_typed png_checked_crc32_be32_typed
    rw [show aFxAndInt (aFxShrInt 1229278788 24) 255 = 73 by decide,
        show aFxAndInt (aFxShrInt 1229278788 16) 255 = 69 by decide,
        show aFxAndInt (aFxShrInt 1229278788 8) 255 = 78 by decide,
        show aFxAndInt 1229278788 255 = 68 by decide, hs0, hs1, hs2, hs3, hfin]
  · intro h12 flen hhi ha0 ha1 ha2 ha3 hres hfit
    have hbase : png_checked_check_chunk_frame_typed buf cur end_ flags =
        if png_checked_png_crc_enabled_p_typed flags = true ∧
           png_checked_png_crc32_typed buf (cur + 4) (4 + flen) ≠
             png_checked_get_be32_typed buf (cur + 8 + flen) then -5 else flen := by
      unfold png_checked_check_chunk_frame_typed
      have h12f : ¬ (end_ - cur < 12) := by omega
      have hhif : ¬ (flen > 2147483647) := by omega
      have hfitf : ¬ (flen > (end_ - cur) - 12) := by omega
      simp only [h12f, ↓reduceDIte]
      change (if _h : flen > 2147483647 then -3
              else if _h : (!(if _h : png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 4)) = true then
                                if _h : png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 5)) = true then
                                  if _h : png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 6)) = true then
                                    if _h : png_checked_ascii_alpha_p_typed (png_checked_get_u8_typed buf (cur + 7)) = true then
                                      decide (aFxAndInt (png_checked_get_u8_typed buf (cur + 6)) 32 = 0)
                                    else false else false else false else false)) = true then -3
              else if _h : flen > (end_ - cur) - 12 then -4
              else if _h : (if _h : png_checked_png_crc_enabled_p_typed flags = true then
                              !(decide (png_checked_png_crc32_typed buf (cur + 4) (4 + flen) =
                                        png_checked_get_be32_typed buf (cur + 8 + flen)))
                            else false) = true then -5
              else flen) = _
      simp only [hhif, ha0, ha1, ha2, ha3, hres, decide_true, Bool.not_true, Bool.false_eq_true, hfitf, ↓reduceDIte]
      by_cases he : png_checked_png_crc_enabled_p_typed flags = true
      · by_cases hne : png_checked_png_crc32_typed buf (cur + 4) (4 + flen) =
            png_checked_get_be32_typed buf (cur + 8 + flen)
        · simp only [he, hne, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
          split
          · rename_i h; exact absurd rfl h.2
          · rfl
        · simp only [he, hne, decide_false, Bool.not_false, ↓reduceDIte]
          split
          · rfl
          · rename_i h; exact absurd ⟨trivial, hne⟩ h
      · simp only [he, false_and, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    constructor
    · intro he hne; rw [hbase]
      split
      · rfl
      · rename_i h; exact absurd ⟨he, hne⟩ h
    · intro hok; rw [hbase]
      split
      · rename_i h
        rcases hok with hdis | heq
        · rw [hdis] at h; exact absurd h.1 (by decide)
        · exact absurd heq h.2
      · rfl

/-- Universal Theorem 15: post-IHDR chunk scanner rules (`scan-chunks-loop`) and first-chunk
    IHDR placement/length enforcement (`png-validate-into`): missing IEND at EOF (`-4`),
    non-empty IEND, missing IDAT, or zero-byte total IDAT payload (`idat-bytes <= 0`) -> `-8`,
    trailing bytes after IEND (`-12` vs `FLAG-ALLOW-TRAILING`), non-consecutive IDAT or indexed
    `ct = 3` without PLTE (`-8`), cumulative `max-idat-bytes` DoS cap (`-10`), and first chunk
    not `IHDR` or `len != 13` (`-6`). -/
theorem png_scan_chunks_iend_idat_and_trailing_rules
    (buf mt : List Int) (cur end_ flags ct bd mc mi ma chunks is_ ib pe rem : Int)
    (ht : Bool) (hrem : rem ≥ 0) :
    (cur ≥ end_ →
      png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc mi ma
        chunks is_ ib pe ht mt rem hrem = png_checked_meta_fail_typed mt (-4)) ∧
    (∀ clen : Int, cur < end_ → rem > 0 → end_ - cur ≥ 12 → chunks < mc → 0 ≤ clen →
      png_checked_check_chunk_frame_typed buf cur end_ flags = clen →
      png_checked_get_be32_typed buf (cur + 4) = 1229278788 →
      ((clen ≠ 0 ∨ is_ = 0 ∨ ib ≤ 0) →
        png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc mi ma
          chunks is_ ib pe ht mt rem hrem = png_checked_meta_fail_typed mt (-8)) ∧
      (clen = 0 → is_ ≠ 0 → 0 < ib → png_checked_flag_set_p_typed flags 1 = false → cur + 12 < end_ →
        png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc mi ma
          chunks is_ ib pe ht mt rem hrem = png_checked_meta_fail_typed mt (-12)) ∧
      (clen = 0 → is_ ≠ 0 → 0 < ib → (png_checked_flag_set_p_typed flags 1 = true ∨ cur + 12 ≥ end_) →
        png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc mi ma
          chunks is_ ib pe ht mt rem hrem =
          png_checked_meta_finish_typed mt (cur + 12) (chunks + 1) ib pe ht)) ∧
    (∀ clen : Int, cur < end_ → rem > 0 → end_ - cur ≥ 12 → chunks < mc → 0 ≤ clen →
      png_checked_check_chunk_frame_typed buf cur end_ flags = clen →
      png_checked_get_be32_typed buf (cur + 4) = 1229209940 →
      ((is_ = 2 ∨ (ct = 3 ∧ pe = 0)) →
        png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc mi ma
          chunks is_ ib pe ht mt rem hrem = png_checked_meta_fail_typed mt (-8)) ∧
      (is_ ≠ 2 → ¬(ct = 3 ∧ pe = 0) → clen > mi - ib →
        png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc mi ma
          chunks is_ ib pe ht mt rem hrem = png_checked_meta_fail_typed mt (-10))) ∧
    (∀ (pos md mp mdb clen : Int),
      10 ≤ aI64VecLenTyped mt →
      0 ≤ pos → pos ≤ end_ → end_ ≤ aU8VecLenTyped buf → 0 ≤ flags → flags ≤ 31 →
      0 ≤ md → 0 ≤ mp → 0 ≤ mdb → 1 ≤ mc → 0 ≤ mi → 0 ≤ ma →
      png_checked_png_has_sig_p_typed buf pos end_ = true →
      12 ≤ end_ - (pos + 8) → 0 ≤ clen →
      png_checked_check_chunk_frame_typed buf (pos + 8) end_ flags = clen →
      (png_checked_get_be32_typed buf (pos + 12) ≠ 1229472850 ∨ clen ≠ 13) →
      png_checked_png_validate_into_typed buf pos end_ flags md mp mdb mc mi ma mt =
        png_checked_meta_fail_typed mt (-6)) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hge
    unfold png_checked_scan_chunks_loop_typed; simp only [hge, ↓reduceDIte]
  · intro clen hlt hrp h12 hcm hc0 hframe htag
    refine ⟨?_, ?_, ?_⟩
    · intro hbad
      unfold png_checked_scan_chunks_loop_typed
      simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
                 show ¬ (end_ - cur < 12) by omega, show ¬ (chunks ≥ mc) by omega,
                 hframe, show ¬ (clen < 0) by omega, htag, ↓reduceDIte]
      have h8t : (((!decide (clen = 0)) || decide (is_ = 0)) || decide (ib ≤ 0)) = true := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
        rcases hbad with h | h | h
        · left; left; exact h
        · left; right; exact h
        · right; exact h
      simp only [h8t, ↓reduceDIte]
    · intro hcl0 hisnz hibpos hf1 htr
      subst hcl0
      unfold png_checked_scan_chunks_loop_typed
      simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
                 show ¬ (end_ - cur < 12) by omega, show ¬ (chunks ≥ mc) by omega,
                 hframe, show ¬ ((0 : Int) < 0) by omega, htag,
                 decide_true, Bool.not_true, hisnz, show ¬ (ib ≤ 0) by omega,
                 decide_false, Bool.or_self, Bool.false_eq_true,
                 hf1, Bool.not_false, Int.add_zero, htr, Bool.true_and, ↓reduceDIte]
    · intro hcl0 hisnz hibpos hallow
      subst hcl0
      unfold png_checked_scan_chunks_loop_typed
      simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
                 show ¬ (end_ - cur < 12) by omega, show ¬ (chunks ≥ mc) by omega,
                 hframe, show ¬ ((0 : Int) < 0) by omega, htag,
                 decide_true, Bool.not_true, hisnz, show ¬ (ib ≤ 0) by omega,
                 decide_false, Bool.or_self, Bool.false_eq_true, Int.add_zero, ↓reduceDIte]
      have hno12 : ((!png_checked_flag_set_p_typed flags 1) && decide (cur + 12 < end_)) = false := by
        simp only [Bool.and_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not]
        rcases hallow with h1 | h2
        · left; exact h1
        · right; omega
      simp only [hno12, Bool.false_eq_true, ↓reduceDIte]
  · intro clen hlt hrp h12 hcm hc0 hframe htag
    refine ⟨?_, ?_⟩
    · intro hbad
      unfold png_checked_scan_chunks_loop_typed
      simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
                 show ¬ (end_ - cur < 12) by omega, show ¬ (chunks ≥ mc) by omega,
                 hframe, show ¬ (clen < 0) by omega, htag,
                 show ¬ ((1229209940 : Int) = 1229278788) by omega, ↓reduceDIte]
      have h8t : (decide (is_ = 2) || (decide (ct = 3) && decide (pe = 0))) = true := by
        simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]; exact hbad
      simp only [h8t, ↓reduceDIte]
    · intro hne2 hnot3 hgt
      unfold png_checked_scan_chunks_loop_typed
      simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
                 show ¬ (end_ - cur < 12) by omega, show ¬ (chunks ≥ mc) by omega,
                 hframe, show ¬ (clen < 0) by omega, htag,
                 show ¬ ((1229209940 : Int) = 1229278788) by omega, ↓reduceDIte]
      have h8f : (decide (is_ = 2) || (decide (ct = 3) && decide (pe = 0))) = false := by
        simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, decide_eq_false_iff_not]
        refine ⟨hne2, ?_⟩
        by_cases hct3 : ct = 3
        · right; exact fun h => hnot3 ⟨hct3, h⟩
        · left; exact hct3
      simp only [h8f, Bool.false_eq_true, hgt, ↓reduceDIte]
  · intro pos md mp mdb clen hmt hp0 hpe he1 hf0 hf1 hmd0 hmp0 hmdb0 hmc1 hmi0 hma0 hsig h12 hcl0 hframe hbad6
    have hlen_nn : 0 ≤ aU8VecLenTyped buf := by
      unfold aU8VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _
    have hcb : png_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true := by
      unfold png_checked_check_bounds_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have hfv : png_checked_png_flags_valid_p_typed flags = true := by
      unfold png_checked_png_flags_valid_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    unfold png_checked_png_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfv, hsig,
               Bool.not_true, Bool.false_eq_true,
               show ¬ (md < 0) by omega, show ¬ (mp < 0) by omega, show ¬ (mdb < 0) by omega,
               show ¬ (mc < 0) by omega, show ¬ (mi < 0) by omega, show ¬ (ma < 0) by omega,
               decide_false, show ¬ (end_ - (pos + 8) < 12) by omega,
               show ¬ (mc ≤ 0) by omega, hframe, show ¬ (clen < 0) by omega, ↓reduceDIte]
    have h6t : ((!decide (png_checked_get_be32_typed buf (pos + 8 + 4) = 1229472850)) ||
                (!decide (clen = 13))) = true := by
      rw [show pos + 8 + 4 = pos + 12 by omega]
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; exact hbad6
    simp only [h6t, ↓reduceDIte]

/-- Universal Theorem 16: scanner-state transition step theorem for the non-`IDAT`/non-`IEND`
    branch of `scan-chunks-loop` plus `meta[5]` interlace preservation in `meta-finish`:
    (1) Valid `PLTE` with `1 <= entries <= 256` (including valid 1-entry `PLTE` with `ores = 1`)
        updates `plte-entries` to `ores` while preserving `has-trns`;
    (2) Valid `tRNS` (`ores = 1024`) sets `has-trns = true`, and any subsequent ancillary chunk
        (`ores = 0`) keeps `has-trns = true` sticky (so `tRNS -> tEXt -> tRNS` and
        `tRNS -> tEXt -> PLTE` are universally rejected with `-8`);
    (3) `meta-finish` preserves `meta[5]` (`interlace`) written by `parse-ihdr-core` (so Adam7
        sets `meta[5] = 1`). -/
theorem png_scan_chunks_state_step_universal
    (buf mt : List Int) (cur end_ flags ct bd mc mi ma chunks is_ ib pe rem clen : Int)
    (ht : Bool) (hrem : rem ≥ 0) :
    (cur < end_ → (hrp : rem > 0) → end_ - cur ≥ 12 → chunks < mc → 0 ≤ clen →
     png_checked_check_chunk_frame_typed buf cur end_ flags = clen →
     let tag := png_checked_get_be32_typed buf (cur + 4)
     let t0 := png_checked_get_u8_typed buf (cur + 4)
     let nis := if is_ = 1 then 2 else is_
     let ores := png_checked_check_other_chunk_typed tag t0 clen flags ct bd ma nis pe ht
     tag ≠ 1229278788 → tag ≠ 1229209940 → 0 ≤ ores →
     png_checked_scan_chunks_loop_typed buf cur end_ flags ct bd mc mi ma
       chunks is_ ib pe ht mt rem hrem =
     png_checked_scan_chunks_loop_typed buf ((cur + 12) + clen) end_ flags ct bd mc mi ma
       (chunks + 1) nis ib
       (if 1 ≤ ores ∧ ores ≤ 256 then ores else pe)
       (ores = 1024 ∨ ht = true) mt (rem - 1) (by omega)) ∧
    (10 ≤ aI64VecLenTyped mt →
     ∀ (np ch idat_b plte_e : Int) (ht' : Bool),
      aI64VecRefTyped (png_checked_meta_finish_typed mt np ch idat_b plte_e ht') 5 =
        aI64VecRefTyped mt 5) := by
  constructor
  · intro hlt hrp h12 hcm hc0 hframe tag t0 nis ores hnot_iend hnot_idat hores
    conv => lhs; unfold png_checked_scan_chunks_loop_typed
    simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
               show ¬ (end_ - cur < 12) by omega, show ¬ (chunks ≥ mc) by omega,
               hframe, show ¬ (clen < 0) by omega, ↓reduceDIte]
    have hni : ¬ (png_checked_get_be32_typed buf (cur + 4) = 1229278788) := hnot_iend
    have hnd : ¬ (png_checked_get_be32_typed buf (cur + 4) = 1229209940) := hnot_idat
    have hnis : (if _h : is_ = 1 then 2 else is_) = nis := by
      dsimp only [nis]; by_cases h : is_ = 1 <;> simp only [h, ↓reduceDIte, ↓reduceIte]
    have hores_nn : ¬ (png_checked_check_other_chunk_typed
        (png_checked_get_be32_typed buf (cur + 4)) (png_checked_get_u8_typed buf (cur + 4))
        clen flags ct bd ma (if _h : is_ = 1 then 2 else is_) pe ht < 0) := by
      rw [hnis]; exact show ¬ (ores < 0) by omega
    simp only [hni, hnd, hores_nn, ↓reduceDIte]
    have hnplte : (if _h : ((decide (ores ≥ 1)) && (decide (ores ≤ 256))) = true then ores else pe) =
        (if 1 ≤ ores ∧ ores ≤ 256 then ores else pe) := by
      by_cases h : 1 ≤ ores ∧ ores ≤ 256
      · have hb : ((decide (ores ≥ 1)) && (decide (ores ≤ 256))) = true := by
          simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
        rw [hb]; simp only [h, and_self, ↓reduceDIte, ↓reduceIte]
      · have hb : ((decide (ores ≥ 1)) && (decide (ores ≤ 256))) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        rw [hb]; simp only [h, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
    have hntrns : (decide (ores = 1024) || ht) = decide (ores = 1024 ∨ ht = true) := by
      cases ht <;> by_cases h1024 : ores = 1024 <;> simp [h1024]
    have hores_eq : png_checked_check_other_chunk_typed
        (png_checked_get_be32_typed buf (cur + 4)) (png_checked_get_u8_typed buf (cur + 4))
        clen flags ct bd ma nis pe ht = ores := rfl
    simp only [hnis]
    rw [hores_eq, hnplte, hntrns]
  · intro hmt np ch idat_b plte_e ht'
    unfold png_checked_meta_finish_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
    rw [put_i64_ref_ne _ 9 5 _ (by omega) (by omega),
        put_i64_ref_ne _ 8 5 _ (by omega) (by omega),
        put_i64_ref_ne _ 7 5 _ (by omega) (by omega),
        put_i64_ref_ne _ 0 5 _ (by omega) (by omega)]

/-- Universal Theorem 17: wrapper propagation (`png-validate`, `png-valid?`, `png-validate-checked`)
    directly from `png-validate-into` across arbitrary buffers and limits. -/
theorem png_validate_wrapper_propagation
    (buf : List Int) (pos end_ flags md mp mdb mc mi ma r : Int)
    (hrc : png_checked_png_meta_rc_typed
      (png_checked_png_validate_into_typed buf pos end_ flags md mp mdb mc mi ma
        png_checked_png_meta_new_typed) = r) :
    png_checked_png_validate_typed buf pos end_ flags md mp mdb mc mi ma = r ∧
    png_checked_png_valid_p_typed buf pos end_ flags md mp mdb mc mi ma = decide (r > 0) ∧
    png_checked_png_validate_checked_typed buf pos end_ flags md mp mdb mc mi ma =
      if r > 0 then ResultResult.result_ok r
      else ResultResult.result_err (png_checked_png_err_msg_typed r) := by
  have hv : png_checked_png_validate_typed buf pos end_ flags md mp mdb mc mi ma = r := by
    unfold png_checked_png_validate_typed; exact hrc
  refine ⟨hv, ?_, ?_⟩
  · unfold png_checked_png_valid_p_typed; rw [hv]
  · unfold png_checked_png_validate_checked_typed; rw [hv]
    by_cases hpos : r > 0 <;> simp only [hpos, ↓reduceDIte, ↓reduceIte]

/-- Universal Theorem 18: minimal 1x1 RGBA8 encoder size (`73`), exact pre-check specification
    (`-1` bad channels/bounds, `-13` undersized `dst`, `73` ok), and universal `dst`-unchanged
    guarantee on every error (`-1` or `-13`) in `png-encode-1x1-rgba-into`. -/
theorem png_encode_1x1_rgba_error_leaves_dst_untouched
    (r g b a dst_len dst_off : Int) (dst : List Int) :
    png_checked_png_encode_1x1_rgba_size_typed = 73 ∧
    ((r < 0 ∨ r > 255 ∨ g < 0 ∨ g > 255 ∨ b < 0 ∨ b > 255 ∨ a < 0 ∨ a > 255 ∨
      dst_len < 0 ∨ dst_off < 0 ∨ dst_off > dst_len) →
      png_checked_png_encode_1x1_rgba_check_typed r g b a dst_len dst_off = -1) ∧
    (0 ≤ r → r ≤ 255 → 0 ≤ g → g ≤ 255 → 0 ≤ b → b ≤ 255 → 0 ≤ a → a ≤ 255 →
     0 ≤ dst_len → 0 ≤ dst_off → dst_off ≤ dst_len → dst_len - dst_off < 73 →
      png_checked_png_encode_1x1_rgba_check_typed r g b a dst_len dst_off = -13) ∧
    (0 ≤ r → r ≤ 255 → 0 ≤ g → g ≤ 255 → 0 ≤ b → b ≤ 255 → 0 ≤ a → a ≤ 255 →
     0 ≤ dst_len → 0 ≤ dst_off → dst_off ≤ dst_len → 73 ≤ dst_len - dst_off →
      png_checked_png_encode_1x1_rgba_check_typed r g b a dst_len dst_off = 73) ∧
    (png_checked_png_encode_1x1_rgba_check_typed r g b a (aU8VecLenTyped dst) dst_off < 0 →
      png_checked_png_encode_1x1_rgba_into_typed r g b a dst dst_off = dst) ∧
    (aU8VecLenTyped dst - dst_off < 73 →
      png_checked_png_encode_1x1_rgba_into_typed r g b a dst dst_off = dst) := by
  have hcheck_neg1 :
      (r < 0 ∨ r > 255 ∨ g < 0 ∨ g > 255 ∨ b < 0 ∨ b > 255 ∨ a < 0 ∨ a > 255 ∨
       dst_len < 0 ∨ dst_off < 0 ∨ dst_off > dst_len) →
      png_checked_png_encode_1x1_rgba_check_typed r g b a dst_len dst_off = -1 := by
    intro hbad
    unfold png_checked_png_encode_1x1_rgba_check_typed
    have hc : (((((((((((decide (r < 0)) || (decide (r > 255))) || (decide (g < 0))) ||
              (decide (g > 255))) || (decide (b < 0))) || (decide (b > 255))) ||
              (decide (a < 0))) || (decide (a > 255))) || (decide (dst_len < 0))) ||
              (decide (dst_off < 0))) || (decide (dst_off > dst_len))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hbad with h | h | h | h | h | h | h | h | h | h | h <;> omega
    simp only [hc, ↓reduceDIte]
  have hcheck_neg13 :
      0 ≤ r → r ≤ 255 → 0 ≤ g → g ≤ 255 → 0 ≤ b → b ≤ 255 → 0 ≤ a → a ≤ 255 →
      0 ≤ dst_len → 0 ≤ dst_off → dst_off ≤ dst_len → dst_len - dst_off < 73 →
      png_checked_png_encode_1x1_rgba_check_typed r g b a dst_len dst_off = -13 := by
    intro hr0 hr1 hg0 hg1 hb0 hb1 ha0 ha1 hl0 ho0 hol hlt
    unfold png_checked_png_encode_1x1_rgba_check_typed
    have hc : (((((((((((decide (r < 0)) || (decide (r > 255))) || (decide (g < 0))) ||
              (decide (g > 255))) || (decide (b < 0))) || (decide (b > 255))) ||
              (decide (a < 0))) || (decide (a > 255))) || (decide (dst_len < 0))) ||
              (decide (dst_off < 0))) || (decide (dst_off > dst_len))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, hlt, ↓reduceDIte]
  have hcheck_ok :
      0 ≤ r → r ≤ 255 → 0 ≤ g → g ≤ 255 → 0 ≤ b → b ≤ 255 → 0 ≤ a → a ≤ 255 →
      0 ≤ dst_len → 0 ≤ dst_off → dst_off ≤ dst_len → 73 ≤ dst_len - dst_off →
      png_checked_png_encode_1x1_rgba_check_typed r g b a dst_len dst_off = 73 := by
    intro hr0 hr1 hg0 hg1 hb0 hb1 ha0 ha1 hl0 ho0 hol hge
    unfold png_checked_png_encode_1x1_rgba_check_typed
    have hc : (((((((((((decide (r < 0)) || (decide (r > 255))) || (decide (g < 0))) ||
              (decide (g > 255))) || (decide (b < 0))) || (decide (b > 255))) ||
              (decide (a < 0))) || (decide (a > 255))) || (decide (dst_len < 0))) ||
              (decide (dst_off < 0))) || (decide (dst_off > dst_len))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, show ¬ (dst_len - dst_off < 73) by omega, ↓reduceDIte]
  refine ⟨rfl, hcheck_neg1, hcheck_neg13, hcheck_ok, ?_, ?_⟩
  · intro hneg
    unfold png_checked_png_encode_1x1_rgba_into_typed
    simp only [hneg, ↓reduceDIte]
  · intro hshort
    have hneg : png_checked_png_encode_1x1_rgba_check_typed r g b a (aU8VecLenTyped dst) dst_off < 0 := by
      unfold png_checked_png_encode_1x1_rgba_check_typed
      split <;> omega
    unfold png_checked_png_encode_1x1_rgba_into_typed
    simp only [hneg, ↓reduceDIte]

/-! ## Section 4: Concrete End-to-End Witness Theorem (Theorem 19)
    Note: Theorem 19 below is a concrete end-to-end witness pinning the 73-byte `0xAA`-buffer
    1x1 RGBA8 encoder output and evaluating `png-validate-into` end-to-end over the encoded
    PNG (distinct from universal Theorems 1..18 above). -/

private theorem crc32_loop_step_eq (buf : List Int) (i end_ c rem i' rem' b c' : Int)
    (hrem : rem ≥ 0) (hi : ¬ (i ≥ end_)) (hr : ¬ (rem ≤ 0))
    (hi' : i + 1 = i') (hrem' : rem - 1 = rem')
    (hb : png_checked_get_u8_typed buf i = b) (hc' : png_checked_crc32_step_byte_typed c b = c') :
    png_checked_crc32_loop_typed buf i end_ c rem hrem =
      png_checked_crc32_loop_typed buf i' end_ c' rem' (by omega) := by
  conv => lhs; unfold png_checked_crc32_loop_typed
  simp only [hi, hr, ↓reduceDIte, hi', hrem', hb, hc']

set_option maxRecDepth 4096 in
/-- Concrete Witness Theorem 19: minimal 1x1 RGBA8 encoder writes all 73 bytes cleanly over a
    `0xAA`-filled (`170`) buffer (including every `0x00`/`0xFF` byte, exact PNG signature, IHDR,
    IDAT zlib/DEFLATE/pixel/Adler-32, IEND, and IEEE CRC-32 values), preserves `0xAA` prefix
    canary bytes at `dst_off = 7`, AND passes `png-validate-into` end-to-end with exact 10-slot
    metadata `[73, 1, 1, 8, 6, 0, 5, 3, 16, 0]`. -/
theorem png_encode_1x1_rgba_roundtrip_and_0xAA_hygiene :
    let enc := png_checked_png_encode_1x1_rgba_into_typed 255 128 64 200 (List.replicate 73 170) 0
    let enc_off := png_checked_png_encode_1x1_rgba_into_typed 255 128 64 200 (List.replicate 80 170) 7
    let val_meta := png_checked_png_validate_into_typed enc 0 73 0 16 256 1024 16 1024 1024
                      png_checked_png_meta_new_typed
    enc.length = 73 ∧
    png_checked_png_has_sig_p_typed enc 0 73 = true ∧
    png_checked_get_u8_typed enc_off 0 = 170 ∧
    png_checked_get_u8_typed enc_off 6 = 170 ∧
    png_checked_png_has_sig_p_typed enc_off 7 80 = true ∧
    val_meta = [73, 1, 1, 8, 6, 0, 5, 3, 16, 0] := by
  have hihdr : png_checked_crc32_ihdr_1x1_rgba_typed = 521520265 := by
    unfold png_checked_crc32_ihdr_1x1_rgba_typed png_checked_crc32_be32_typed
    simp only [show aFxAndInt (aFxShrInt 1229472850 24) 255 = 73 by decide,
               show aFxAndInt (aFxShrInt 1229472850 16) 255 = 72 by decide,
               show aFxAndInt (aFxShrInt 1229472850 8) 255 = 68 by decide,
               show aFxAndInt 1229472850 255 = 82 by decide,
               show aFxAndInt (aFxShrInt 1 24) 255 = 0 by decide,
               show aFxAndInt (aFxShrInt 1 16) 255 = 0 by decide,
               show aFxAndInt (aFxShrInt 1 8) 255 = 0 by decide,
               show aFxAndInt 1 255 = 1 by decide]
    rw [show png_checked_crc32_step_byte_typed 4294967295 73 = 587065670 by decide,
        show png_checked_crc32_step_byte_typed 587065670 72 = 3885682926 by decide,
        show png_checked_crc32_step_byte_typed 3885682926 68 = 920965158 by decide,
        show png_checked_crc32_step_byte_typed 920965158 82 = 1465799157 by decide,
        show png_checked_crc32_step_byte_typed 1465799157 0 = 3447740610 by decide,
        show png_checked_crc32_step_byte_typed 3447740610 0 = 1973887940 by decide,
        show png_checked_crc32_step_byte_typed 1973887940 0 = 2625413514 by decide,
        show png_checked_crc32_step_byte_typed 2625413514 1 = 2062951945 by decide,
        show png_checked_crc32_step_byte_typed 2062951945 0 = 2040942210 by decide,
        show png_checked_crc32_step_byte_typed 2040942210 0 = 63915074 by decide,
        show png_checked_crc32_step_byte_typed 63915074 0 = 2563895288 by decide,
        show png_checked_crc32_step_byte_typed 2563895288 1 = 3304692567 by decide,
        show png_checked_crc32_step_byte_typed 3304692567 8 = 4212176382 by decide,
        show png_checked_crc32_step_byte_typed 4212176382 6 = 3013438107 by decide,
        show png_checked_crc32_step_byte_typed 3013438107 0 = 1735317414 by decide,
        show png_checked_crc32_step_byte_typed 1735317414 0 = 1070753802 by decide,
        show png_checked_crc32_step_byte_typed 1070753802 0 = 3773447030 by decide]
    decide
  have hidat : png_checked_crc32_idat_1x1_rgba_typed 255 128 64 200 113836680 = 127187364 := by
    unfold png_checked_crc32_idat_1x1_rgba_typed png_checked_crc32_be32_typed
    simp only [show aFxAndInt (aFxShrInt 1229209940 24) 255 = 73 by decide,
               show aFxAndInt (aFxShrInt 1229209940 16) 255 = 68 by decide,
               show aFxAndInt (aFxShrInt 1229209940 8) 255 = 65 by decide,
               show aFxAndInt 1229209940 255 = 84 by decide,
               show aFxAndInt (aFxShrInt 113836680 24) 255 = 6 by decide,
               show aFxAndInt (aFxShrInt 113836680 16) 255 = 201 by decide,
               show aFxAndInt (aFxShrInt 113836680 8) 255 = 2 by decide,
               show aFxAndInt 113836680 255 = 136 by decide]
    rw [show png_checked_crc32_step_byte_typed 4294967295 73 = 587065670 by decide,
        show png_checked_crc32_step_byte_typed 587065670 68 = 3995901125 by decide,
        show png_checked_crc32_step_byte_typed 3995901125 65 = 3929762725 by decide,
        show png_checked_crc32_step_byte_typed 3929762725 84 = 3394304481 by decide,
        show png_checked_crc32_step_byte_typed 3394304481 120 = 2300148505 by decide,
        show png_checked_crc32_step_byte_typed 2300148505 1 = 333807917 by decide,
        show png_checked_crc32_step_byte_typed 333807917 1 = 852199778 by decide,
        show png_checked_crc32_step_byte_typed 852199778 5 = 3554951026 by decide,
        show png_checked_crc32_step_byte_typed 3554951026 0 = 3201889327 by decide,
        show png_checked_crc32_step_byte_typed 3201889327 250 = 4127719087 by decide,
        show png_checked_crc32_step_byte_typed 4127719087 255 = 1805473290 by decide,
        show png_checked_crc32_step_byte_typed 1805473290 0 = 3770577992 by decide,
        show png_checked_crc32_step_byte_typed 3770577992 255 = 1441110107 by decide,
        show png_checked_crc32_step_byte_typed 1441110107 128 = 290778820 by decide,
        show png_checked_crc32_step_byte_typed 290778820 64 = 3938718679 by decide,
        show png_checked_crc32_step_byte_typed 3938718679 200 = 2380450278 by decide,
        show png_checked_crc32_step_byte_typed 2380450278 6 = 2693202097 by decide,
        show png_checked_crc32_step_byte_typed 2693202097 201 = 1585348110 by decide,
        show png_checked_crc32_step_byte_typed 1585348110 2 = 166212181 by decide,
        show png_checked_crc32_step_byte_typed 166212181 136 = 4167779931 by decide]
    decide
  have hiend : png_checked_crc32_iend_typed = 2923585666 :=
    (png_crc32_and_frame_mismatch_exact [] 0 0 0 0 0).2.2.2.2.1
  let raw : List Int :=
    [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1,
     8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 16, 73, 68, 65, 84, 120, 1, 1, 5, 0, 250, 255,
     0, 255, 128, 64, 200, 6, 201, 2, 136, 7, 148, 185, 164, 0, 0, 0, 0, 73, 69, 78, 68,
     174, 66, 96, 130]
  have hd0 : png_checked_write_sig_and_ihdr_typed (List.replicate 73 170) 0 =
      [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1,
       8, 6, 0, 0, 0, 31, 21, 196, 137] ++ List.replicate 40 170 := by
    unfold png_checked_write_sig_and_ihdr_typed; rw [hihdr]; rfl
  have henc : png_checked_png_encode_1x1_rgba_into_typed 255 128 64 200 (List.replicate 73 170) 0 = raw := by
    unfold png_checked_png_encode_1x1_rgba_into_typed
    simp only [show png_checked_png_encode_1x1_rgba_check_typed 255 128 64 200
                 (aU8VecLenTyped (List.replicate 73 170)) 0 = 73 by decide,
               show ¬ ((73 : Int) < 0) by omega, ↓reduceDIte, hd0]
    unfold png_checked_write_idat_and_iend_typed
    simp only [hiend, show 1 + 255 + 128 + 64 + 200 = (648 : Int) by decide,
               show 5 + 4 * 255 + 3 * 128 + 2 * 64 + 200 = (1737 : Int) by decide,
               show 1737 * 65536 + 648 = (113836680 : Int) by decide, hidat]
    rfl
  have hd0_off : png_checked_write_sig_and_ihdr_typed (List.replicate 80 170) 7 =
      List.replicate 7 170 ++ [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82,
       0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137] ++ List.replicate 40 170 := by
    unfold png_checked_write_sig_and_ihdr_typed; rw [hihdr]; rfl
  have henc_off : png_checked_png_encode_1x1_rgba_into_typed 255 128 64 200 (List.replicate 80 170) 7 =
      List.replicate 7 170 ++ raw := by
    unfold png_checked_png_encode_1x1_rgba_into_typed
    simp only [show png_checked_png_encode_1x1_rgba_check_typed 255 128 64 200
                 (aU8VecLenTyped (List.replicate 80 170)) 7 = 73 by decide,
               show ¬ ((73 : Int) < 0) by omega, ↓reduceDIte, hd0_off]
    unfold png_checked_write_idat_and_iend_typed
    simp only [hiend, show 1 + 255 + 128 + 64 + 200 = (648 : Int) by decide,
               show 5 + 4 * 255 + 3 * 128 + 2 * 64 + 200 = (1737 : Int) by decide,
               show 1737 * 65536 + 648 = (113836680 : Int) by decide, hidat]
    rfl
  have hcrc_ihdr : png_checked_png_crc32_typed raw 12 17 = 521520265 := by
    unfold png_checked_png_crc32_typed
    simp only [show png_checked_check_span_typed (aU8VecLenTyped raw) 12 17 = true by decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (12 : Int) + 17 = 29 by rfl]
    rw [crc32_loop_step_eq raw 12 29 4294967295 17 13 16 73 587065670 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 13 29 587065670 16 14 15 72 3885682926 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 14 29 3885682926 15 15 14 68 920965158 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 15 29 920965158 14 16 13 82 1465799157 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 16 29 1465799157 13 17 12 0 3447740610 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 17 29 3447740610 12 18 11 0 1973887940 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 18 29 1973887940 11 19 10 0 2625413514 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 19 29 2625413514 10 20 9 1 2062951945 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 20 29 2062951945 9 21 8 0 2040942210 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 21 29 2040942210 8 22 7 0 63915074 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 22 29 63915074 7 23 6 0 2563895288 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 23 29 2563895288 6 24 5 1 3304692567 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 24 29 3304692567 5 25 4 8 4212176382 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 25 29 4212176382 4 26 3 6 3013438107 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 26 29 3013438107 3 27 2 0 1735317414 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 27 29 1735317414 2 28 1 0 1070753802 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 28 29 1070753802 1 29 0 0 3773447030 _ (by omega) (by omega) rfl rfl (by decide) (by decide)]
    unfold png_checked_crc32_loop_typed; simp only [show (29 : Int) ≥ 29 by omega, ↓reduceDIte]; decide
  have hcrc_idat : png_checked_png_crc32_typed raw 37 20 = 127187364 := by
    unfold png_checked_png_crc32_typed
    simp only [show png_checked_check_span_typed (aU8VecLenTyped raw) 37 20 = true by decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (37 : Int) + 20 = 57 by rfl]
    rw [crc32_loop_step_eq raw 37 57 4294967295 20 38 19 73 587065670 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 38 57 587065670 19 39 18 68 3995901125 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 39 57 3995901125 18 40 17 65 3929762725 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 40 57 3929762725 17 41 16 84 3394304481 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 41 57 3394304481 16 42 15 120 2300148505 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 42 57 2300148505 15 43 14 1 333807917 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 43 57 333807917 14 44 13 1 852199778 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 44 57 852199778 13 45 12 5 3554951026 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 45 57 3554951026 12 46 11 0 3201889327 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 46 57 3201889327 11 47 10 250 4127719087 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 47 57 4127719087 10 48 9 255 1805473290 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 48 57 1805473290 9 49 8 0 3770577992 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 49 57 3770577992 8 50 7 255 1441110107 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 50 57 1441110107 7 51 6 128 290778820 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 51 57 290778820 6 52 5 64 3938718679 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 52 57 3938718679 5 53 4 200 2380450278 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 53 57 2380450278 4 54 3 6 2693202097 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 54 57 2693202097 3 55 2 201 1585348110 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 55 57 1585348110 2 56 1 2 166212181 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 56 57 166212181 1 57 0 136 4167779931 _ (by omega) (by omega) rfl rfl (by decide) (by decide)]
    unfold png_checked_crc32_loop_typed; simp only [show (57 : Int) ≥ 57 by omega, ↓reduceDIte]; decide
  have hcrc_iend : png_checked_png_crc32_typed raw 65 4 = 2923585666 := by
    unfold png_checked_png_crc32_typed
    simp only [show png_checked_check_span_typed (aU8VecLenTyped raw) 65 4 = true by decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show (65 : Int) + 4 = 69 by rfl]
    rw [crc32_loop_step_eq raw 65 69 4294967295 4 66 3 73 587065670 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 66 69 587065670 3 67 2 69 2569776211 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 67 69 2569776211 2 68 1 78 1671382901 _ (by omega) (by omega) rfl rfl (by decide) (by decide),
        crc32_loop_step_eq raw 68 69 1671382901 1 69 0 68 1371381629 _ (by omega) (by omega) rfl rfl (by decide) (by decide)]
    unfold png_checked_crc32_loop_typed; simp only [show (69 : Int) ≥ 69 by omega, ↓reduceDIte]; decide
  have hf_ihdr : png_checked_check_chunk_frame_typed raw 8 73 0 = 13 := by
    unfold png_checked_check_chunk_frame_typed
    simp only [show ¬ ((73 : Int) - 8 < 12) by omega,
               show png_checked_get_be32_typed raw 8 = 13 by decide,
               show png_checked_get_u8_typed raw (8 + 4) = 73 by decide,
               show png_checked_get_u8_typed raw (8 + 5) = 72 by decide,
               show png_checked_get_u8_typed raw (8 + 6) = 68 by decide,
               show png_checked_get_u8_typed raw (8 + 7) = 82 by decide,
               show (8 : Int) + 4 = 12 by rfl, show (4 : Int) + 13 = 17 by rfl,
               show (8 : Int) + 8 + 13 = 29 by rfl, hcrc_ihdr,
               show png_checked_get_be32_typed raw 29 = 521520265 by decide, ↓reduceDIte]
    decide
  have hf_idat : png_checked_check_chunk_frame_typed raw 33 73 0 = 16 := by
    unfold png_checked_check_chunk_frame_typed
    simp only [show ¬ ((73 : Int) - 33 < 12) by omega,
               show png_checked_get_be32_typed raw 33 = 16 by decide,
               show png_checked_get_u8_typed raw (33 + 4) = 73 by decide,
               show png_checked_get_u8_typed raw (33 + 5) = 68 by decide,
               show png_checked_get_u8_typed raw (33 + 6) = 65 by decide,
               show png_checked_get_u8_typed raw (33 + 7) = 84 by decide,
               show (33 : Int) + 4 = 37 by rfl, show (4 : Int) + 16 = 20 by rfl,
               show (33 : Int) + 8 + 16 = 57 by rfl, hcrc_idat,
               show png_checked_get_be32_typed raw 57 = 127187364 by decide, ↓reduceDIte]
    decide
  have hf_iend : png_checked_check_chunk_frame_typed raw 61 73 0 = 0 := by
    unfold png_checked_check_chunk_frame_typed
    simp only [show ¬ ((73 : Int) - 61 < 12) by omega,
               show png_checked_get_be32_typed raw 61 = 0 by decide,
               show png_checked_get_u8_typed raw (61 + 4) = 73 by decide,
               show png_checked_get_u8_typed raw (61 + 5) = 69 by decide,
               show png_checked_get_u8_typed raw (61 + 6) = 78 by decide,
               show png_checked_get_u8_typed raw (61 + 7) = 68 by decide,
               show (61 : Int) + 4 = 65 by rfl, show (4 : Int) + 0 = 4 by rfl,
               show (61 : Int) + 8 + 0 = 69 by rfl, hcrc_iend,
               show png_checked_get_be32_typed raw 69 = 2923585666 by decide, ↓reduceDIte]
    decide
  have hval : png_checked_png_validate_into_typed raw 0 73 0 16 256 1024 16 1024 1024
      png_checked_png_meta_new_typed = [73, 1, 1, 8, 6, 0, 5, 3, 16, 0] := by
    unfold png_checked_png_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped png_checked_png_meta_new_typed < 10) by decide,
               show png_checked_check_bounds_typed (aU8VecLenTyped raw) 0 73 = true by decide,
               show png_checked_png_flags_valid_p_typed 0 = true by decide,
               show png_checked_png_has_sig_p_typed raw 0 73 = true by decide,
               show (0 : Int) + 8 = 8 by rfl, hf_ihdr,
               show png_checked_get_be32_typed raw (8 + 4) = 1229472850 by decide,
               show png_checked_parse_ihdr_core_typed raw (8 + 8) 0 16 256 1024
                 png_checked_png_meta_new_typed = [29, 1, 1, 8, 6, 0, 5, 1, 0, 0] by decide,
               show png_checked_png_meta_rc_typed [29, 1, 1, 8, 6, 0, 5, 1, 0, 0] = 29 by decide,
               show png_checked_get_i64_typed [29, 1, 1, 8, 6, 0, 5, 1, 0, 0] 3 = 8 by decide,
               show png_checked_get_i64_typed [29, 1, 1, 8, 6, 0, 5, 1, 0, 0] 4 = 6 by decide,
               show (8 : Int) + 25 = 33 by rfl,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    unfold png_checked_scan_chunks_start_typed
    simp only [show ((decide ((33 : Int) < 0)) || (decide ((33 : Int) > 73))) = false by decide,
               Bool.false_eq_true, show ((73 : Int) - 33) + 1 = 41 by rfl, ↓reduceDIte]
    unfold png_checked_scan_chunks_loop_typed
    simp only [show ¬ ((33 : Int) ≥ 73) by omega, show ¬ ((41 : Int) ≤ 0) by omega,
               show ¬ ((73 : Int) - 33 < 12) by omega, show ¬ ((1 : Int) ≥ 16) by omega,
               hf_idat, show ¬ ((16 : Int) < 0) by omega,
               show png_checked_get_be32_typed raw (33 + 4) = 1229209940 by decide,
               show ¬ ((1229209940 : Int) = 1229278788) by omega,
               show ((33 : Int) + 12) + 16 = 61 by rfl, show (1 : Int) + 1 = 2 by rfl,
               show (0 : Int) + 16 = 16 by rfl, show (41 : Int) - 1 = 40 by rfl, ↓reduceDIte]
    unfold png_checked_scan_chunks_loop_typed
    simp only [show ¬ ((61 : Int) ≥ 73) by omega, show ¬ ((40 : Int) ≤ 0) by omega,
               show ¬ ((73 : Int) - 61 < 12) by omega, show ¬ ((2 : Int) ≥ 16) by omega,
               hf_iend, show ¬ ((0 : Int) < 0) by omega,
               show png_checked_get_be32_typed raw (61 + 4) = 1229278788 by decide,
               show ((61 : Int) + 12) + 0 = 73 by rfl, show (2 : Int) + 1 = 3 by rfl, ↓reduceDIte]
    decide
  dsimp only
  rw [henc, henc_off]
  refine ⟨by decide, by decide, by decide, by decide, by decide, hval⟩

/-! ## Section 5: Independent Universal Exact 7-Pass RFC 2083 Adam7 Specification -/

/-- Independent RFC 2083 Section 8.2 single-pass Adam7 decoded byte count:
    for pass starting at `(x0, y0)` with stride `(dx, dy)`, pass dimensions are
    `pw = ceil((w - x0) / dx)` (0 if `w <= x0`) and `ph = ceil((h - y0) / dy)` (0 if `h <= y0`);
    each non-empty pass has `ph` scanlines of `1 + ceil(pw * bpp / 8)` bytes. -/
def adam7PassBytes (w h bpp x0 dx y0 dy : Int) : Int :=
  let pw := if w ≤ x0 then 0 else (w - x0 + dx - 1) / dx
  let ph := if h ≤ y0 then 0 else (h - y0 + dy - 1) / dy
  if pw ≤ 0 ∨ ph ≤ 0 then 0 else ph * (1 + (pw * bpp + 7) / 8)

/-- Independent RFC 2083 Section 8.2 total Adam7 decoded byte count across all 7 passes. -/
def adam7DecodedBytesSpec (w h bpp : Int) : Int :=
  adam7PassBytes w h bpp 0 8 0 8 +
  adam7PassBytes w h bpp 4 8 0 8 +
  adam7PassBytes w h bpp 0 4 4 8 +
  adam7PassBytes w h bpp 2 4 0 4 +
  adam7PassBytes w h bpp 0 2 2 4 +
  adam7PassBytes w h bpp 1 2 0 2 +
  adam7PassBytes w h bpp 0 1 1 2

private theorem fdiv_pos_eq_ediv (a d : Int) (hd : 0 < d) :
    Int.fdiv a d = a / d := by
  rw [Int.fdiv_eq_ediv]; simp [show (0 : Int) ≤ d by omega]

private theorem adam7_dim_eq (n x0 d : Int) (hd : 0 < d) :
    (if _h : n ≤ x0 then 0 else 1 + png_checked_div_pos_typed ((n - 1) - x0) d) =
    (if n ≤ x0 then 0 else (n - x0 + d - 1) / d) := by
  by_cases hle : n ≤ x0
  · simp only [hle, ↓reduceDIte, ↓reduceIte]
  · simp only [hle, ↓reduceDIte, ↓reduceIte]
    unfold png_checked_div_pos_typed
    simp only [show ¬ (d ≤ 0) by omega, ↓reduceDIte]
    rw [fdiv_pos_eq_ediv _ d hd]
    have hnum : n - x0 + d - 1 = (n - 1 - x0) + d := by omega
    rw [hnum, Int.add_ediv_of_dvd_right (Int.dvd_refl d), Int.ediv_self (by omega)]
    omega

private theorem mul_le_iff_le_ediv (a b c : Int) (hb : 0 < b) :
    a * b ≤ c ↔ a ≤ c / b := by
  constructor
  · intro hab
    have h := Int.ediv_le_ediv hb hab
    rw [Int.mul_ediv_cancel a (by omega)] at h
    exact h
  · intro h
    have hm := Int.mul_le_mul_of_nonneg_right h (by omega : 0 ≤ b)
    have hmod := Int.emod_nonneg c (by omega : b ≠ 0)
    have hdiv := Int.emod_add_mul_ediv c b
    rw [Int.mul_comm] at hdiv
    omega

private theorem adam7_pass_bytes_nonneg (w h bpp x0 dx y0 dy : Int) (hbpp : 1 ≤ bpp) :
    0 ≤ adam7PassBytes w h bpp x0 dx y0 dy := by
  unfold adam7PassBytes
  dsimp only
  generalize (if w ≤ x0 then 0 else (w - x0 + dx - 1) / dx) = pw
  generalize (if h ≤ y0 then 0 else (h - y0 + dy - 1) / dy) = ph
  by_cases hempty : pw ≤ 0 ∨ ph ≤ 0
  · simp only [hempty, ↓reduceIte]; omega
  · simp only [hempty, ↓reduceIte]
    have hpw : 1 ≤ pw := by omega
    have hph : 1 ≤ ph := by omega
    have hmul : 1 ≤ pw * bpp := Int.mul_pos (by omega) (by omega)
    have hdiv : 0 ≤ (pw * bpp + 7) / 8 := Int.ediv_nonneg (by omega) (by omega)
    exact Int.mul_nonneg (by omega) (by omega)

private theorem adam7_pass1_ge_two (w h bpp : Int) (hw : 1 ≤ w) (hh : 1 ≤ h) (hbpp : 1 ≤ bpp) :
    2 ≤ adam7PassBytes w h bpp 0 8 0 8 := by
  unfold adam7PassBytes
  dsimp only
  simp only [show ¬ (w ≤ 0) by omega, show ¬ (h ≤ 0) by omega, ↓reduceIte]
  have hpw : 1 ≤ (w - 0 + 8 - 1) / 8 := by omega
  have hph : 1 ≤ (h - 0 + 8 - 1) / 8 := by omega
  have hne : ¬ ((w - 0 + 8 - 1) / 8 ≤ 0 ∨ (h - 0 + 8 - 1) / 8 ≤ 0) := by omega
  simp only [hne, ↓reduceIte]
  have hmul : 1 ≤ ((w - 0 + 8 - 1) / 8) * bpp := Int.mul_pos (by omega) (by omega)
  have hrb : 2 ≤ 1 + (((w - 0 + 8 - 1) / 8) * bpp + 7) / 8 := by
    have hdiv : 1 ≤ (((w - 0 + 8 - 1) / 8) * bpp + 7) / 8 := by omega
    omega
  have := Int.mul_le_mul hph hrb (by omega) (by omega)
  omega

private theorem pass_decoded_bytes_eq_spec
    (w h bpp x0 dx y0 dy : Int) (hbpp : 1 ≤ bpp) (hdx : 0 < dx) (hdy : 0 < dy) :
    let pw := if _h : w ≤ x0 then 0 else 1 + png_checked_div_pos_typed ((w - 1) - x0) dx
    let ph := if _h : h ≤ y0 then 0 else 1 + png_checked_div_pos_typed ((h - 1) - y0) dy
    let p := adam7PassBytes w h bpp x0 dx y0 dy
    png_checked_pass_decoded_bytes_typed pw ph bpp =
      if p ≤ png_checked_max_fixnum_typed then p else -1 := by
  dsimp only
  rw [adam7_dim_eq w x0 dx hdx, adam7_dim_eq h y0 dy hdy]
  unfold adam7PassBytes
  dsimp only
  generalize hpw_eq : (if w ≤ x0 then 0 else (w - x0 + dx - 1) / dx) = pw
  generalize hph_eq : (if h ≤ y0 then 0 else (h - y0 + dy - 1) / dy) = ph
  by_cases hempty : pw ≤ 0 ∨ ph ≤ 0
  · have hb : ((decide (pw ≤ 0)) || (decide (ph ≤ 0))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hempty
    unfold png_checked_pass_decoded_bytes_typed png_checked_max_fixnum_typed
    simp only [hb, hempty, ↓reduceDIte, ↓reduceIte]
    decide
  · have hbf : ((decide (pw ≤ 0)) || (decide (ph ≤ 0))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hpw1 : 1 ≤ pw := by omega
    have hph1 : 1 ≤ ph := by omega
    have hwb : 1 ≤ pw * bpp := Int.mul_pos (by omega) (by omega)
    have hrb_eq : 1 + Int.fdiv (pw * bpp + 7) 8 = 1 + (pw * bpp + 7) / 8 := by
      rw [fdiv_pos_eq_ediv _ 8 (by omega)]
    have hrb2 : 2 ≤ 1 + (pw * bpp + 7) / 8 := by
      have : 1 ≤ (pw * bpp + 7) / 8 := by omega
      omega
    unfold png_checked_pass_decoded_bytes_typed png_checked_div_pos_typed png_checked_max_fixnum_typed
    simp only [hbf, Bool.false_eq_true, hempty, ↓reduceDIte, ↓reduceIte, hrb_eq,
               show ¬ (1 + (pw * bpp + 7) / 8 ≤ 0) by omega]
    rw [fdiv_pos_eq_ediv 1152921504606846975 (1 + (pw * bpp + 7) / 8) (by omega)]
    have hiff := mul_le_iff_le_ediv ph (1 + (pw * bpp + 7) / 8) 1152921504606846975 (by omega)
    by_cases hle : ph * (1 + (pw * bpp + 7) / 8) ≤ 1152921504606846975
    · have hle' : ph ≤ 1152921504606846975 / (1 + (pw * bpp + 7) / 8) := hiff.mp hle
      simp only [hle, show ¬ (ph > 1152921504606846975 / (1 + (pw * bpp + 7) / 8)) by omega,
                 ↓reduceDIte, ↓reduceIte]
    · have hgt : ph > 1152921504606846975 / (1 + (pw * bpp + 7) / 8) := by
        have : ¬ (ph ≤ 1152921504606846975 / (1 + (pw * bpp + 7) / 8)) := fun h => hle (hiff.mpr h)
        omega
      simp only [hle, hgt, ↓reduceDIte, ↓reduceIte]

private theorem add_adam7_pass_eq_spec
    (s w h bpp x0 dx y0 dy : Int) (hs : 0 ≤ s) (hbpp : 1 ≤ bpp) (hdx : 0 < dx) (hdy : 0 < dy) :
    let p := adam7PassBytes w h bpp x0 dx y0 dy
    png_checked_add_adam7_pass_typed
      (if s ≤ png_checked_max_fixnum_typed then s else -1) w h bpp x0 dx y0 dy =
    if s + p ≤ png_checked_max_fixnum_typed then s + p else -1 := by
  dsimp only
  have hp0 : 0 ≤ adam7PassBytes w h bpp x0 dx y0 dy := adam7_pass_bytes_nonneg w h bpp x0 dx y0 dy hbpp
  by_cases hsle : s ≤ png_checked_max_fixnum_typed
  · simp only [hsle, ↓reduceIte]
    unfold png_checked_add_adam7_pass_typed
    simp only [show ¬ (s < 0) by omega, ↓reduceDIte]
    have hpb := pass_decoded_bytes_eq_spec w h bpp x0 dx y0 dy hbpp hdx hdy
    dsimp only at hpb
    rw [hpb]
    by_cases hple : adam7PassBytes w h bpp x0 dx y0 dy ≤ png_checked_max_fixnum_typed
    · simp only [hple, ↓reduceIte, show ¬ (adam7PassBytes w h bpp x0 dx y0 dy < 0) by omega, ↓reduceDIte]
      by_cases hsum : s + adam7PassBytes w h bpp x0 dx y0 dy ≤ png_checked_max_fixnum_typed
      · simp only [hsum, show ¬ (adam7PassBytes w h bpp x0 dx y0 dy > png_checked_max_fixnum_typed - s) by omega,
                   decide_false, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
      · simp only [hsum, show adam7PassBytes w h bpp x0 dx y0 dy > png_checked_max_fixnum_typed - s by omega,
                   decide_true, ↓reduceDIte, ↓reduceIte]
    · simp only [hple, ↓reduceIte, show (-1 : Int) < 0 by omega,
                 show ¬ (s + adam7PassBytes w h bpp x0 dx y0 dy ≤ png_checked_max_fixnum_typed) by omega,
                 ↓reduceDIte, ↓reduceIte]
  · simp only [hsle, show ¬ (s + adam7PassBytes w h bpp x0 dx y0 dy ≤ png_checked_max_fixnum_typed) by omega,
               ↓reduceIte]
    exact add_adam7_pass_neg1 w h bpp x0 dx y0 dy

private theorem valid_ct_bd_bpp_mem (ct bd : Int) (hvalid : png_checked_png_ct_bd_valid_p_typed ct bd = true) :
    let bpp := png_checked_png_bpp_typed ct bd
    bpp = 1 ∨ bpp = 2 ∨ bpp = 4 ∨ bpp = 8 ∨ bpp = 16 ∨ bpp = 24 ∨ bpp = 32 ∨ bpp = 48 ∨ bpp = 64 := by
  dsimp only
  unfold png_checked_png_bpp_typed
  simp only [hvalid, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  unfold png_checked_png_ct_bd_valid_p_typed at hvalid
  by_cases h0 : ct = 0
  · subst h0; simp only [↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq] at hvalid ⊢
    rcases hvalid with (((h | h) | h) | h) | h <;> subst h <;> omega
  · by_cases h2 : ct = 2
    · subst h2; simp only [show ¬ ((2 : Int) = 0) by omega, ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq] at hvalid ⊢
      rcases hvalid with h | h <;> subst h <;> omega
    · by_cases h3 : ct = 3
      · subst h3; simp only [show ¬ ((3 : Int) = 0) by omega, show ¬ ((3 : Int) = 2) by omega,
                             ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq] at hvalid ⊢
        rcases hvalid with ((h | h) | h) | h <;> subst h <;> omega
      · by_cases h4 : ct = 4
        · subst h4; simp only [show ¬ ((4 : Int) = 0) by omega, show ¬ ((4 : Int) = 2) by omega,
                               show ¬ ((4 : Int) = 3) by omega, ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq] at hvalid ⊢
          rcases hvalid with h | h <;> subst h <;> omega
        · by_cases h6 : ct = 6
          · subst h6; simp only [show ¬ ((6 : Int) = 0) by omega, show ¬ ((6 : Int) = 2) by omega,
                                 show ¬ ((6 : Int) = 3) by omega, show ¬ ((6 : Int) = 4) by omega,
                                 ↓reduceDIte, Bool.or_eq_true, decide_eq_true_eq] at hvalid ⊢
            rcases hvalid with h | h <;> subst h <;> omega
          · simp only [h0, h2, h3, h4, h6, ↓reduceDIte] at hvalid; cases hvalid

/-- Universal Theorem 20: exact equivalence between `png-decoded-bytes w h ct bd 1` and the
    independent mathematical 7-pass RFC 2083 Adam7 specification `adam7DecodedBytesSpec`
    for ALL valid `1 <= w <= 2147483647`, `1 <= h <= 2147483647`, and valid `(ct, bd)`
    (`bpp in {1, 2, 4, 8, 16, 24, 32, 48, 64}`), including exact 61-bit fixnum capping
    (`png_checked_max_fixnum_typed = 2^60 - 1`) and arbitrary caller `maxDec >= 1` cap
    (`min maxDec png_checked_max_fixnum_typed`). -/
theorem png_adam7_decoded_bytes_exact_spec
    (w h ct bd maxDec : Int)
    (hw1 : 1 ≤ w) (hw2 : w ≤ 2147483647)
    (hh1 : 1 ≤ h) (hh2 : h ≤ 2147483647)
    (hvalid : png_checked_png_ct_bd_valid_p_typed ct bd = true) :
    let bpp := png_checked_png_bpp_typed ct bd
    let spec := adam7DecodedBytesSpec w h bpp
    (bpp = 1 ∨ bpp = 2 ∨ bpp = 4 ∨ bpp = 8 ∨ bpp = 16 ∨ bpp = 24 ∨ bpp = 32 ∨ bpp = 48 ∨ bpp = 64) ∧
    2 ≤ spec ∧
    png_checked_png_decoded_bytes_typed w h ct bd 1 =
      (if spec ≤ png_checked_max_fixnum_typed then spec else -1) ∧
    (1 ≤ maxDec →
      let dec := png_checked_png_decoded_bytes_typed w h ct bd 1
      (if dec < 1 ∨ dec > maxDec then -1 else dec) =
        (if spec ≤ min maxDec png_checked_max_fixnum_typed then spec else -1)) := by
  dsimp only
  have hbpp_mem := valid_ct_bd_bpp_mem ct bd hvalid
  dsimp only at hbpp_mem
  have hbpp1 : 1 ≤ png_checked_png_bpp_typed ct bd := by
    rcases hbpp_mem with h | h | h | h | h | h | h | h | h <;> omega
  have hp1_ge : 2 ≤ adam7PassBytes w h (png_checked_png_bpp_typed ct bd) 0 8 0 8 :=
    adam7_pass1_ge_two w h (png_checked_png_bpp_typed ct bd) hw1 hh1 hbpp1
  have hp2 : 0 ≤ adam7PassBytes w h (png_checked_png_bpp_typed ct bd) 4 8 0 8 :=
    adam7_pass_bytes_nonneg w h _ 4 8 0 8 hbpp1
  have hp3 : 0 ≤ adam7PassBytes w h (png_checked_png_bpp_typed ct bd) 0 4 4 8 :=
    adam7_pass_bytes_nonneg w h _ 0 4 4 8 hbpp1
  have hp4 : 0 ≤ adam7PassBytes w h (png_checked_png_bpp_typed ct bd) 2 4 0 4 :=
    adam7_pass_bytes_nonneg w h _ 2 4 0 4 hbpp1
  have hp5 : 0 ≤ adam7PassBytes w h (png_checked_png_bpp_typed ct bd) 0 2 2 4 :=
    adam7_pass_bytes_nonneg w h _ 0 2 2 4 hbpp1
  have hp6 : 0 ≤ adam7PassBytes w h (png_checked_png_bpp_typed ct bd) 1 2 0 2 :=
    adam7_pass_bytes_nonneg w h _ 1 2 0 2 hbpp1
  have hp7 : 0 ≤ adam7PassBytes w h (png_checked_png_bpp_typed ct bd) 0 1 1 2 :=
    adam7_pass_bytes_nonneg w h _ 0 1 1 2 hbpp1
  have hspec_ge : 2 ≤ adam7DecodedBytesSpec w h (png_checked_png_bpp_typed ct bd) := by
    unfold adam7DecodedBytesSpec; omega
  have hexact : png_checked_png_decoded_bytes_typed w h ct bd 1 =
      (if adam7DecodedBytesSpec w h (png_checked_png_bpp_typed ct bd) ≤ png_checked_max_fixnum_typed
       then adam7DecodedBytesSpec w h (png_checked_png_bpp_typed ct bd) else -1) := by
    unfold png_checked_png_decoded_bytes_typed
    have hcond : (((((decide (w < 1)) || (decide (w > 2147483647))) || (decide (h < 1))) ||
                   (decide (h > 2147483647))) || (decide (png_checked_png_bpp_typed ct bd < 1))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hcond, Bool.false_eq_true, show ¬ ((1 : Int) = 0) by omega, ↓reduceDIte]
    have h1 := add_adam7_pass_eq_spec 0 w h (png_checked_png_bpp_typed ct bd) 0 8 0 8
      (by omega) hbpp1 (by omega) (by omega)
    dsimp only at h1
    simp only [show (0 : Int) ≤ png_checked_max_fixnum_typed by decide, ↓reduceIte] at h1
    rw [h1]
    rw [add_adam7_pass_eq_spec _ w h _ 4 8 0 8 (by omega) hbpp1 (by omega) (by omega)]
    rw [add_adam7_pass_eq_spec _ w h _ 0 4 4 8 (by omega) hbpp1 (by omega) (by omega)]
    rw [add_adam7_pass_eq_spec _ w h _ 2 4 0 4 (by omega) hbpp1 (by omega) (by omega)]
    rw [add_adam7_pass_eq_spec _ w h _ 0 2 2 4 (by omega) hbpp1 (by omega) (by omega)]
    rw [add_adam7_pass_eq_spec _ w h _ 1 2 0 2 (by omega) hbpp1 (by omega) (by omega)]
    rw [add_adam7_pass_eq_spec _ w h _ 0 1 1 2 (by omega) hbpp1 (by omega) (by omega)]
    have hsum : 0 + adam7PassBytes w h (png_checked_png_bpp_typed ct bd) 0 8 0 8 +
        adam7PassBytes w h (png_checked_png_bpp_typed ct bd) 4 8 0 8 +
        adam7PassBytes w h (png_checked_png_bpp_typed ct bd) 0 4 4 8 +
        adam7PassBytes w h (png_checked_png_bpp_typed ct bd) 2 4 0 4 +
        adam7PassBytes w h (png_checked_png_bpp_typed ct bd) 0 2 2 4 +
        adam7PassBytes w h (png_checked_png_bpp_typed ct bd) 1 2 0 2 +
        adam7PassBytes w h (png_checked_png_bpp_typed ct bd) 0 1 1 2 =
        adam7DecodedBytesSpec w h (png_checked_png_bpp_typed ct bd) := by
      unfold adam7DecodedBytesSpec; omega
    rw [hsum]
  refine ⟨hbpp_mem, hspec_ge, hexact, ?_⟩
  intro hmd
  rw [hexact]
  by_cases hle_max : adam7DecodedBytesSpec w h (png_checked_png_bpp_typed ct bd) ≤ png_checked_max_fixnum_typed
  · simp only [hle_max, ↓reduceIte]
    by_cases hle_md : adam7DecodedBytesSpec w h (png_checked_png_bpp_typed ct bd) ≤ maxDec
    · have hmin : adam7DecodedBytesSpec w h (png_checked_png_bpp_typed ct bd) ≤ min maxDec png_checked_max_fixnum_typed :=
        Int.le_min.mpr ⟨hle_md, hle_max⟩
      simp only [hmin, show ¬ (adam7DecodedBytesSpec w h (png_checked_png_bpp_typed ct bd) < 1 ∨
                               adam7DecodedBytesSpec w h (png_checked_png_bpp_typed ct bd) > maxDec) by omega,
                 ↓reduceIte]
    · have hmin : ¬ (adam7DecodedBytesSpec w h (png_checked_png_bpp_typed ct bd) ≤ min maxDec png_checked_max_fixnum_typed) := by
        intro h; have := (Int.le_min.mp h).1; omega
      simp only [hmin, show adam7DecodedBytesSpec w h (png_checked_png_bpp_typed ct bd) < 1 ∨
                            adam7DecodedBytesSpec w h (png_checked_png_bpp_typed ct bd) > maxDec by omega,
                 ↓reduceIte]
  · have hmin : ¬ (adam7DecodedBytesSpec w h (png_checked_png_bpp_typed ct bd) ≤ min maxDec png_checked_max_fixnum_typed) := by
      intro h; have := (Int.le_min.mp h).2; omega
    simp only [hle_max, hmin, show (-1 : Int) < 1 ∨ (-1 : Int) > maxDec by omega, ↓reduceIte]

end PngCheckedProof

#print axioms PngCheckedProof.png_flags_and_crc_policy_exact
#print axioms PngCheckedProof.png_fixnum61_and_be32_bounds_safe
#print axioms PngCheckedProof.png_meta_undersized_and_reuse_hygiene
#print axioms PngCheckedProof.png_validate_bad_args_and_magic_sig_rejected
#print axioms PngCheckedProof.png_chunk_frame_len_alpha_and_trunc_rejected
#print axioms PngCheckedProof.png_ct_bd_exhaustive_matrix_and_bpp
#print axioms PngCheckedProof.png_decoded_bytes_overflow_free_safe
#print axioms PngCheckedProof.png_ihdr_pixel_and_decoded_bomb_caps
#print axioms PngCheckedProof.png_plte_rules_and_prohibitions
#print axioms PngCheckedProof.png_trns_rules_and_prohibitions
#print axioms PngCheckedProof.png_unknown_critical_and_dup_ihdr_rejected
#print axioms PngCheckedProof.png_ancillary_bomb_and_dos_caps_rejected
#print axioms PngCheckedProof.png_scan_chunks_dos_cap_monotonicity
#print axioms PngCheckedProof.png_crc32_and_frame_mismatch_exact
#print axioms PngCheckedProof.png_scan_chunks_iend_idat_and_trailing_rules
#print axioms PngCheckedProof.png_scan_chunks_state_step_universal
#print axioms PngCheckedProof.png_validate_wrapper_propagation
#print axioms PngCheckedProof.png_encode_1x1_rgba_error_leaves_dst_untouched
#print axioms PngCheckedProof.png_encode_1x1_rgba_roundtrip_and_0xAA_hygiene
#print axioms PngCheckedProof.png_adam7_decoded_bytes_exact_spec
