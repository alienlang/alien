-- @alien-proof: extracted
/-
  Init-only Lean 4.36.0 proofs for the PDF 1.0-2.0 classic framing validator and
  minimal PDF 1.4 encoder in `lib/pdf_checked.aln` (115 typed roots).
  `PdfCheckedExtracted.lean` contains 27 fuel-bound lemmas and 8 AVal bridges. Lean checks
  the recursive definitions separately via `termination_by` and `decreasing_by`.
  This file proves 20 universal contracts and 6 concrete witnesses, including
  the minimal encoder round-trip under flags 14.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import PdfCheckedExtracted

namespace PdfCheckedProof
open AlienPrelude PdfCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Private Vector & Metadata Helpers (Pure Typed Extraction) -/

private theorem i64Len_nonneg (xs : List Int) : 0 ≤ aI64VecLenTyped xs := by
  unfold aI64VecLenTyped; exact Int.natCast_nonneg xs.length

private theorem u8Len_nonneg (xs : List Int) : 0 ≤ aU8VecLenTyped xs := by
  unfold aU8VecLenTyped; exact Int.natCast_nonneg xs.length

private theorem i64Len_set (xs : List Int) (i v : Int) :
    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem i64Len_make (n v : Int) (hn : 0 ≤ n) :
    aI64VecLenTyped (aI64VecMakeTyped n v) = n := by
  unfold aI64VecLenTyped aI64VecMakeTyped
  simp only [show ¬ (n < 0) by omega, ↓reduceIte, List.length_replicate, Int.ofNat_eq_natCast]; omega

private theorem i64Ref_make (n v i : Int) (hn : 0 ≤ n) (hi0 : 0 ≤ i) (hi1 : i < n) :
    aI64VecRefTyped (aI64VecMakeTyped n v) i = v := by
  unfold aI64VecRefTyped aI64VecMakeTyped
  have hlt : i.toNat < n.toNat := by omega
  simp only [show ¬ (n < 0) by omega, show ¬ (i < 0) by omega, ↓reduceIte,
             List.getElem?_replicate, hlt, ↓reduceIte, Option.getD_some]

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
    aI64VecLenTyped (pdf_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold pdf_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (pdf_checked_put_i64_typed mt i v) i = v := by
  unfold pdf_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (pdf_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold pdf_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem get_i64_in_bounds (mt : List Int) (i : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    pdf_checked_get_i64_typed mt i = aI64VecRefTyped mt i := by
  unfold pdf_checked_get_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem meta_rc_in_bounds (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    pdf_checked_pdf_meta_rc_typed mt = aI64VecRefTyped mt 0 := by
  unfold pdf_checked_pdf_meta_rc_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  exact get_i64_in_bounds mt 0 (by omega) (by omega)

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (pdf_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold pdf_checked_meta_write_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (pdf_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold pdf_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_write_rc (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    pdf_checked_pdf_meta_rc_typed (pdf_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 := by
  rw [meta_rc_in_bounds _ (by rw [meta_write_len]; exact hm)]
  exact meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)

private theorem clear_short_meta_loop_props (n : Nat) :
    ∀ (mt : List Int) (hrem : (n : Int) ≤ aI64VecLenTyped mt),
      aI64VecLenTyped (pdf_checked_clear_short_meta_loop_typed mt (n : Int) (by omega)) =
        aI64VecLenTyped mt ∧
      (∀ i : Int, 0 ≤ i → i < (n : Int) →
        aI64VecRefTyped (pdf_checked_clear_short_meta_loop_typed mt (n : Int) (by omega)) i = -1) ∧
      (∀ j : Int, (n : Int) ≤ j → j < aI64VecLenTyped mt →
        aI64VecRefTyped (pdf_checked_clear_short_meta_loop_typed mt (n : Int) (by omega)) j =
          aI64VecRefTyped mt j) := by
  induction n with
  | zero =>
    intro mt _
    unfold pdf_checked_clear_short_meta_loop_typed
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    exact ⟨trivial, fun i hi0 hi1 => by omega, fun _ _ _ => trivial⟩
  | succ k ih =>
    intro mt hrem
    unfold pdf_checked_clear_short_meta_loop_typed
    simp only [show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte,
               show (((k + 1 : Nat) : Int) - 1) = (k : Int) by omega]
    have hlen1 : aI64VecLenTyped (pdf_checked_put_i64_typed mt (k : Int) (-1)) = aI64VecLenTyped mt :=
      put_i64_len mt (k : Int) (-1)
    have hrec := ih (pdf_checked_put_i64_typed mt (k : Int) (-1)) (by rw [hlen1]; omega)
    refine ⟨by rw [hrec.1, hlen1], ?_, ?_⟩
    · intro i hi0 hi1
      by_cases hik : i < (k : Int)
      · exact hrec.2.1 i hi0 hik
      · have heq : i = (k : Int) := by omega
        subst heq
        rw [hrec.2.2 (k : Int) (by omega) (by rw [hlen1]; omega)]
        exact put_i64_ref_same mt (k : Int) (-1) (by omega) (by omega)
    · intro j hj0 hj1
      rw [hrec.2.2 j (by omega) (by rw [hlen1]; omega)]
      exact put_i64_ref_ne mt (k : Int) j (-1) (by omega) (by omega)

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem put_u8_len (dst : List Int) (wp b : Int) :
    aU8VecLenTyped (pdf_checked_put_u8_typed dst wp b) = aU8VecLenTyped dst := by
  unfold pdf_checked_put_u8_typed; split
  · exact u8Len_set dst wp b
  · rfl

private theorem put_b8_len (dst : List Int) (wp b0 b1 b2 b3 b4 b5 b6 b7 : Int) :
    aU8VecLenTyped (pdf_checked_put_b8_typed dst wp b0 b1 b2 b3 b4 b5 b6 b7) =
      aU8VecLenTyped dst := by
  unfold pdf_checked_put_b8_typed; repeat rw [put_u8_len]

private theorem u8Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 ≤ i) (hj0 : 0 ≤ j)
    (hne : j ≠ i) :
    aU8VecRefTyped (aU8VecSetTyped xs i v) j = aU8VecRefTyped xs j := by
  unfold aU8VecRefTyped aU8VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem put_u8_ref_ne (dst : List Int) (wp j b : Int) (hj : 0 ≤ j) (hne : j ≠ wp) :
    aU8VecRefTyped (pdf_checked_put_u8_typed dst wp b) j = aU8VecRefTyped dst j := by
  unfold pdf_checked_put_u8_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact u8Ref_set_ne dst wp j b (by omega) hj hne
  · rfl

private theorem put_b8_ref_outside (dst : List Int) (wp j b0 b1 b2 b3 b4 b5 b6 b7 : Int)
    (hj : 0 ≤ j) (hout : j < wp ∨ wp + 8 ≤ j) :
    aU8VecRefTyped (pdf_checked_put_b8_typed dst wp b0 b1 b2 b3 b4 b5 b6 b7) j =
      aU8VecRefTyped dst j := by
  unfold pdf_checked_put_b8_typed
  repeat (rw [put_u8_ref_ne _ _ _ _ hj (by omega)])

/-! ## Section 2: Universal Theorems (20 Public Universal Theorems) -/

/-- Theorem 1: Exact `pdf-flags-valid?`, `check-bounds`, and `flag-set?` characterization over all flags 0..31 (including `FLAG-FORBID-URI = 16`). -/
theorem pdf_flags_valid_and_flag_bits_universal (flags n pos e bit : Int) :
    (pdf_checked_pdf_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 31) ∧
    (pdf_checked_check_bounds_typed n pos e = true ↔ 0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ e ∧ e ≤ n) ∧
    (bit ≠ 1 → bit ≠ 2 → bit ≠ 4 → bit ≠ 8 → bit ≠ 16 → pdf_checked_flag_set_p_typed flags bit = false) ∧
    (pdf_checked_flag_set_p_typed flags 1 = decide (Int.fmod flags 2 = 1)) ∧
    (pdf_checked_flag_set_p_typed flags 2 = decide (Int.fmod (Int.fdiv flags 2) 2 = 1)) ∧
    (pdf_checked_flag_set_p_typed flags 4 = decide (Int.fmod (Int.fdiv flags 4) 2 = 1)) ∧
    (pdf_checked_flag_set_p_typed flags 8 = decide (Int.fmod (Int.fdiv flags 8) 2 = 1)) ∧
    (pdf_checked_flag_set_p_typed flags 16 = decide (Int.fmod (Int.fdiv flags 16) 2 = 1)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold pdf_checked_pdf_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
  · unfold pdf_checked_check_bounds_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
    constructor
    · rintro ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩; exact ⟨h1, h2, h3, h4⟩
    · rintro ⟨h1, h2, h3, h4⟩; exact ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩
  · intro h1 h2 h4 h8 h16
    unfold pdf_checked_flag_set_p_typed
    simp only [h1, h2, h4, h8, h16, ↓reduceDIte]
  · unfold pdf_checked_flag_set_p_typed; rfl
  · unfold pdf_checked_flag_set_p_typed
    simp only [show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte]
  · unfold pdf_checked_flag_set_p_typed
    simp only [show ¬ ((4 : Int) = 1) by omega, show ¬ ((4 : Int) = 2) by omega, ↓reduceDIte]
  · unfold pdf_checked_flag_set_p_typed
    simp only [show ¬ ((8 : Int) = 1) by omega, show ¬ ((8 : Int) = 2) by omega,
               show ¬ ((8 : Int) = 4) by omega, ↓reduceDIte]
  · unfold pdf_checked_flag_set_p_typed
    simp only [show ¬ ((16 : Int) = 1) by omega, show ¬ ((16 : Int) = 2) by omega,
               show ¬ ((16 : Int) = 4) by omega, show ¬ ((16 : Int) = 8) by omega, ↓reduceDIte]

/-- Theorem 2: Exact `pdf-has-header?` iff (%PDF-1.0..1.7 / %PDF-2.0 + CR/LF) and no-preamble `find-header`. -/
theorem pdf_has_header_iff_universal (buf : List Int) (pos e : Int) :
    (pdf_checked_pdf_has_header_p_typed buf pos e = true ↔
      (0 ≤ aU8VecLenTyped buf ∧ 0 ≤ pos ∧ pos ≤ e ∧ e ≤ aU8VecLenTyped buf) ∧
      9 ≤ e - pos ∧
      pdf_checked_get_u8_typed buf pos = 37 ∧
      pdf_checked_get_u8_typed buf (pos + 1) = 80 ∧
      pdf_checked_get_u8_typed buf (pos + 2) = 68 ∧
      pdf_checked_get_u8_typed buf (pos + 3) = 70 ∧
      pdf_checked_get_u8_typed buf (pos + 4) = 45 ∧
      pdf_checked_get_u8_typed buf (pos + 6) = 46 ∧
      ((pdf_checked_get_u8_typed buf (pos + 5) = 49 ∧
        48 ≤ pdf_checked_get_u8_typed buf (pos + 7) ∧
        pdf_checked_get_u8_typed buf (pos + 7) ≤ 55) ∨
       (pdf_checked_get_u8_typed buf (pos + 5) = 50 ∧
        pdf_checked_get_u8_typed buf (pos + 7) = 48)) ∧
      (pdf_checked_get_u8_typed buf (pos + 8) = 10 ∨
       pdf_checked_get_u8_typed buf (pos + 8) = 13)) ∧
    (pdf_checked_find_header_typed buf pos e false =
      if pdf_checked_header_at_p_typed buf pos e then pos else -1) := by
  constructor
  · unfold pdf_checked_pdf_has_header_p_typed pdf_checked_check_bounds_typed
      pdf_checked_header_at_p_typed pdf_checked_match_pdf_hdr_p_typed pdf_checked_match_b5_p_typed
    constructor
    · intro h
      repeat (split at h <;> try contradiction)
      simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at *
      split at h
      · rename_i hvis
        simp only [Bool.or_eq_true, decide_eq_true_eq] at h
        refine ⟨⟨by omega, by omega, by omega, by omega⟩, by omega, by assumption, by assumption,
                by assumption, by assumption, by assumption, by assumption, ?_, h⟩
        rcases hvis with ⟨⟨hm, hlo⟩, hhi⟩ | ⟨hm, hlo⟩
        · exact Or.inl ⟨hm, hlo, hhi⟩
        · exact Or.inr ⟨hm, hlo⟩
      · contradiction
    · rintro ⟨⟨hb0, hb1, hb2, hb3⟩, h9, h0, h1, h2, h3, h4, h6, hvis, heol⟩
      have hcb : ((((decide (aU8VecLenTyped buf ≥ 0)) && (decide (pos ≥ 0))) &&
        (decide (pos ≤ e))) && (decide (e ≤ aU8VecLenTyped buf))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [hcb, show ¬ (e - pos < 9) by omega, show (5 : Int) ≤ e - pos by omega,
                 h0, h1, h2, h3, h4, h6, decide_true, ↓reduceDIte]
      have hvb : ((((decide (pdf_checked_get_u8_typed buf (pos + 5) = 49)) &&
          (decide (pdf_checked_get_u8_typed buf (pos + 7) ≥ 48))) &&
          (decide (pdf_checked_get_u8_typed buf (pos + 7) ≤ 55))) ||
          ((decide (pdf_checked_get_u8_typed buf (pos + 5) = 50)) &&
          (decide (pdf_checked_get_u8_typed buf (pos + 7) = 48)))) = true := by
        simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]; omega
      have heb : (decide (pdf_checked_get_u8_typed buf (pos + 8) = 10) ||
          decide (pdf_checked_get_u8_typed buf (pos + 8) = 13)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [hvb, heb, ↓reduceDIte]
  · unfold pdf_checked_find_header_typed; rfl

/-- Theorem 3: Universal `clear-short-meta` inductive clearing, `meta-fail` slot hygiene, and `pdf-meta-new`. -/
theorem pdf_clear_short_meta_and_meta_fail_universal (mt : List Int) (rc : Int) :
    (aI64VecLenTyped mt < 10 →
      aI64VecLenTyped (pdf_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt ∧
      (∀ i : Int, 0 ≤ i → i < aI64VecLenTyped mt →
        aI64VecRefTyped (pdf_checked_clear_short_meta_typed mt) i = -1) ∧
      pdf_checked_pdf_meta_rc_typed (pdf_checked_clear_short_meta_typed mt) = -1) ∧
    (10 ≤ aI64VecLenTyped mt →
      aI64VecLenTyped (pdf_checked_meta_fail_typed mt rc) = aI64VecLenTyped mt ∧
      aI64VecRefTyped (pdf_checked_meta_fail_typed mt rc) 0 = rc ∧
      (∀ i : Int, 1 ≤ i → i < 10 →
        aI64VecRefTyped (pdf_checked_meta_fail_typed mt rc) i = -1) ∧
      pdf_checked_pdf_meta_rc_typed (pdf_checked_meta_fail_typed mt rc) = rc) ∧
    (aI64VecLenTyped pdf_checked_pdf_meta_new_typed = 10 ∧
      (∀ i : Int, 0 ≤ i → i < 10 → aI64VecRefTyped pdf_checked_pdf_meta_new_typed i = -1) ∧
      pdf_checked_pdf_meta_rc_typed pdf_checked_pdf_meta_new_typed = -1) ∧
    (aI64VecLenTyped mt < 10 → pdf_checked_pdf_meta_rc_typed mt = -1) ∧
    pdf_checked_clear_short_meta_typed [rc] = [-1] := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hlt
    have hnonneg : 0 ≤ aI64VecLenTyped mt := i64Len_nonneg mt
    unfold pdf_checked_clear_short_meta_typed
    by_cases h0 : aI64VecLenTyped mt ≤ 0
    · simp only [h0, ↓reduceDIte]
      refine ⟨trivial, fun i hi0 hi1 => by omega, ?_⟩
      unfold pdf_checked_pdf_meta_rc_typed
      simp only [show aI64VecLenTyped mt < 10 by omega, ↓reduceDIte]
    · simp only [h0, ↓reduceDIte]
      have hlen_eq : aI64VecLenTyped mt = ((aI64VecLenTyped mt).toNat : Int) := by omega
      have hprops := clear_short_meta_loop_props (aI64VecLenTyped mt).toNat mt (by omega)
      have hcast : pdf_checked_clear_short_meta_loop_typed mt (aI64VecLenTyped mt) (by omega) =
          pdf_checked_clear_short_meta_loop_typed mt ((aI64VecLenTyped mt).toNat : Int) (by omega) := by
        congr 1
      rw [hcast]
      refine ⟨hprops.1, fun i hi0 hi1 => hprops.2.1 i hi0 (by omega), ?_⟩
      unfold pdf_checked_pdf_meta_rc_typed
      simp only [hprops.1, hlt, ↓reduceDIte]
  · intro hge
    unfold pdf_checked_meta_fail_typed
    refine ⟨meta_write_len mt _ _ _ _ _ _ _ _ _ _,
            meta_write_ref mt hge _ _ _ _ _ _ _ _ _ _ 0 (by omega) (by omega),
            fun i hi1 hi10 => ?_,
            meta_write_rc mt hge _ _ _ _ _ _ _ _ _ _⟩
    rw [meta_write_ref mt hge _ _ _ _ _ _ _ _ _ _ i (by omega) (by omega)]
    have hcases : i = 1 ∨ i = 2 ∨ i = 3 ∨ i = 4 ∨ i = 5 ∨ i = 6 ∨ i = 7 ∨ i = 8 ∨ i = 9 := by omega
    rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> omega
  · -- Check the concrete constructor before applying the general vector lemmas.
    rw [show pdf_checked_pdf_meta_new_typed = aI64VecMakeTyped 10 (-1) by decide]
    refine ⟨i64Len_make 10 (-1) (by omega),
            fun i hi0 hi1 => i64Ref_make 10 (-1) i (by omega) hi0 hi1, ?_⟩
    rw [meta_rc_in_bounds _ (by rw [i64Len_make 10 (-1) (by omega)]; omega)]
    exact i64Ref_make 10 (-1) 0 (by omega) (by omega) (by omega)
  · intro hlt
    unfold pdf_checked_pdf_meta_rc_typed
    simp only [hlt, ↓reduceDIte]
  · unfold pdf_checked_clear_short_meta_typed
    simp only [show aI64VecLenTyped [rc] = 1 by rfl, show ¬ ((1 : Int) ≤ 0) by decide, ↓reduceDIte]
    unfold pdf_checked_clear_short_meta_loop_typed
    simp only [show ¬ ((1 : Int) ≤ 0) by decide, ↓reduceDIte]
    unfold pdf_checked_clear_short_meta_loop_typed
    simp only [show (1 : Int) - 1 ≤ 0 by decide, ↓reduceDIte]
    rfl

/-- Theorem 4: Universal bad args/bounds/flags/caps/short-meta `-1` rejection in `pdf-validate-into`. -/
theorem pdf_validate_bad_args_rc_neg1_universal (buf mt : List Int)
    (pos e flags mo ms mb : Int) :
    (aI64VecLenTyped mt < 10 →
      pdf_checked_pdf_validate_into_typed buf pos e flags mo ms mb mt =
        pdf_checked_clear_short_meta_typed mt ∧
      pdf_checked_pdf_meta_rc_typed
        (pdf_checked_pdf_validate_into_typed buf pos e flags mo ms mb mt) = -1) ∧
    (10 ≤ aI64VecLenTyped mt →
      (pos < 0 ∨ e < pos ∨ aU8VecLenTyped buf < e ∨
       flags < 0 ∨ 31 < flags ∨
       mo < 1 ∨ 1000000 < mo ∨
       ms < 1 ∨ 64 < ms ∨
       mb < 0) →
      pdf_checked_pdf_validate_into_typed buf pos e flags mo ms mb mt =
        pdf_checked_meta_fail_typed mt (-1) ∧
      pdf_checked_pdf_meta_rc_typed
        (pdf_checked_pdf_validate_into_typed buf pos e flags mo ms mb mt) = -1) := by
  constructor
  · intro hlt
    unfold pdf_checked_pdf_validate_into_typed
    simp only [hlt, ↓reduceDIte, ((pdf_clear_short_meta_and_meta_fail_universal mt (-1)).1 hlt).2.2,
               and_self]
  · intro hge hbad
    have hbl := u8Len_nonneg buf
    unfold pdf_checked_pdf_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
    have hcond : (if _h : !(pdf_checked_check_bounds_typed (aU8VecLenTyped buf) pos e) then true
      else if _h : !(pdf_checked_pdf_flags_valid_p_typed flags) then true
      else if _h : mo < 1 then true else if _h : mo > 1000000 then true
      else if _h : ms < 1 then true else if _h : ms > 64 then true
      else decide (mb < 0)) = true := by
      unfold pdf_checked_check_bounds_typed pdf_checked_pdf_flags_valid_p_typed
      rcases hbad with h | h | h | h | h | h | h | h | h | h
      all_goals repeat (first | (simp only [Bool.not_eq_true', Bool.and_eq_false_iff,
        decide_eq_false_iff_not, decide_eq_true_eq, ↓reduceDIte]; try omega) | split)
    simp only [hcond, ↓reduceDIte, ((pdf_clear_short_meta_and_meta_fail_universal mt (-1)).2.1 hge).2.2.2,
               and_self]

/-- Theorem 5: Universal truncated (< 64B), oversized (> max-bytes), and bad header `-2` rejection. -/
theorem pdf_validate_header_and_size_rc_neg2_universal (buf mt : List Int)
    (pos e flags mo ms mb : Int)
    (hge : 10 ≤ aI64VecLenTyped mt)
    (hpos : 0 ≤ pos) (hpe : pos ≤ e) (he : e ≤ aU8VecLenTyped buf)
    (hfl0 : 0 ≤ flags) (hfl1 : flags ≤ 31)
    (hmo0 : 1 ≤ mo) (hmo1 : mo ≤ 1000000)
    (hms0 : 1 ≤ ms) (hms1 : ms ≤ 64)
    (hmb : 0 ≤ mb) :
    ((e - pos < 64 ∨ mb < e - pos) →
      pdf_checked_pdf_validate_into_typed buf pos e flags mo ms mb mt =
        pdf_checked_meta_fail_typed mt (-2)) ∧
    (64 ≤ e - pos → e - pos ≤ mb →
      pdf_checked_find_header_typed buf pos e (pdf_checked_flag_set_p_typed flags 1) < 0 →
      pdf_checked_pdf_validate_into_typed buf pos e flags mo ms mb mt =
        pdf_checked_meta_fail_typed mt (-2)) := by
  have hbl := u8Len_nonneg buf
  have hcb : pdf_checked_check_bounds_typed (aU8VecLenTyped buf) pos e = true := by
    unfold pdf_checked_check_bounds_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have hfl : pdf_checked_pdf_flags_valid_p_typed flags = true := by
    unfold pdf_checked_pdf_flags_valid_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have hok_args : (if _h : !(pdf_checked_check_bounds_typed (aU8VecLenTyped buf) pos e) then true
      else if _h : !(pdf_checked_pdf_flags_valid_p_typed flags) then true
      else if _h : mo < 1 then true else if _h : mo > 1000000 then true
      else if _h : ms < 1 then true else if _h : ms > 64 then true
      else decide (mb < 0)) = false := by
    simp only [hcb, hfl, Bool.not_true, Bool.false_eq_true, show ¬ (mo < 1) by omega,
               show ¬ (mo > 1000000) by omega, show ¬ (ms < 1) by omega,
               show ¬ (ms > 64) by omega, show ¬ (mb < 0) by omega, decide_false, ↓reduceDIte]
  constructor
  · intro hsz
    unfold pdf_checked_pdf_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hok_args,
               Bool.false_eq_true, ↓reduceDIte]
    have hszb : (decide (e - pos < 64) || decide (e - pos > mb)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hszb, ↓reduceDIte]
  · intro h64 hle hhdr
    unfold pdf_checked_pdf_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hok_args,
               Bool.false_eq_true, ↓reduceDIte]
    have hszb : (decide (e - pos < 64) || decide (e - pos > mb)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hszb, Bool.false_eq_true, hhdr, ↓reduceDIte]

/-- Theorem 6: Universal missing `%%EOF` (`-3`), unexpected trailing bytes (`-11`), and strict `trailing-ok?` iff. -/
theorem pdf_validate_eof_and_trailing_rc_neg3_neg11_universal (buf mt : List Int)
    (pos e flags mo ms mb after_eof : Int)
    (hge : 10 ≤ aI64VecLenTyped mt)
    (hpos : 0 ≤ pos) (hpe : pos ≤ e) (he : e ≤ aU8VecLenTyped buf)
    (hfl0 : 0 ≤ flags) (hfl1 : flags ≤ 31)
    (hmo0 : 1 ≤ mo) (hmo1 : mo ≤ 1000000)
    (hms0 : 1 ≤ ms) (hms1 : ms ≤ 64)
    (hmb : 0 ≤ mb) (h64 : 64 ≤ e - pos) (hle : e - pos ≤ mb)
    (hhdr : 0 ≤ pdf_checked_find_header_typed buf pos e (pdf_checked_flag_set_p_typed flags 1)) :
    (pdf_checked_find_eof_typed buf
        (pdf_checked_find_header_typed buf pos e (pdf_checked_flag_set_p_typed flags 1)) e < 0 →
      pdf_checked_pdf_validate_into_typed buf pos e flags mo ms mb mt =
        pdf_checked_meta_fail_typed mt (-3)) ∧
    (0 ≤ pdf_checked_find_eof_typed buf
        (pdf_checked_find_header_typed buf pos e (pdf_checked_flag_set_p_typed flags 1)) e →
      pdf_checked_trailing_ok_p_typed buf
        (pdf_checked_find_eof_typed buf
          (pdf_checked_find_header_typed buf pos e (pdf_checked_flag_set_p_typed flags 1)) e + 5)
        e (pdf_checked_flag_set_p_typed flags 1) = false →
      pdf_checked_pdf_validate_into_typed buf pos e flags mo ms mb mt =
        pdf_checked_meta_fail_typed mt (-11)) ∧
    (pdf_checked_trailing_ok_p_typed buf after_eof e false = true ↔
      (e - after_eof ≤ 0) ∨
      (e - after_eof = 1 ∧ (pdf_checked_get_u8_typed buf after_eof = 10 ∨
                            pdf_checked_get_u8_typed buf after_eof = 13)) ∨
      (e - after_eof = 2 ∧ pdf_checked_get_u8_typed buf after_eof = 13 ∧
                            pdf_checked_get_u8_typed buf (after_eof + 1) = 10)) := by
  have hbl := u8Len_nonneg buf
  have hcb : pdf_checked_check_bounds_typed (aU8VecLenTyped buf) pos e = true := by
    unfold pdf_checked_check_bounds_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have hfl : pdf_checked_pdf_flags_valid_p_typed flags = true := by
    unfold pdf_checked_pdf_flags_valid_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have hok_args : (if _h : !(pdf_checked_check_bounds_typed (aU8VecLenTyped buf) pos e) then true
      else if _h : !(pdf_checked_pdf_flags_valid_p_typed flags) then true
      else if _h : mo < 1 then true else if _h : mo > 1000000 then true
      else if _h : ms < 1 then true else if _h : ms > 64 then true
      else decide (mb < 0)) = false := by
    simp only [hcb, hfl, Bool.not_true, Bool.false_eq_true, show ¬ (mo < 1) by omega,
               show ¬ (mo > 1000000) by omega, show ¬ (ms < 1) by omega,
               show ¬ (ms > 64) by omega, show ¬ (mb < 0) by omega, decide_false, ↓reduceDIte]
  have hszb : (decide (e - pos < 64) || decide (e - pos > mb)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  refine ⟨?_, ?_, ?_⟩
  · intro heof
    unfold pdf_checked_pdf_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hok_args, hszb,
               Bool.false_eq_true, show ¬ (pdf_checked_find_header_typed buf pos e
                 (pdf_checked_flag_set_p_typed flags 1) < 0) by omega, heof, ↓reduceDIte]
  · intro heof htr
    unfold pdf_checked_pdf_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hok_args, hszb,
               Bool.false_eq_true, show ¬ (pdf_checked_find_header_typed buf pos e
                 (pdf_checked_flag_set_p_typed flags 1) < 0) by omega,
               show ¬ (pdf_checked_find_eof_typed buf
                 (pdf_checked_find_header_typed buf pos e (pdf_checked_flag_set_p_typed flags 1)) e < 0) by omega,
               htr, Bool.not_false, ↓reduceDIte]
  · by_cases h0 : e - after_eof ≤ 0
    · have hval : pdf_checked_trailing_ok_p_typed buf after_eof e false = true := by
        unfold pdf_checked_trailing_ok_p_typed; simp only [h0, ↓reduceDIte]
      rw [hval]; exact ⟨fun _ => Or.inl h0, fun _ => rfl⟩
    · by_cases h1 : e - after_eof = 1
      · have hval : pdf_checked_trailing_ok_p_typed buf after_eof e false =
            (decide (pdf_checked_get_u8_typed buf after_eof = 10) ||
             decide (pdf_checked_get_u8_typed buf after_eof = 13)) := by
          unfold pdf_checked_trailing_ok_p_typed; dsimp only
          simp only [h0, h1, Bool.false_eq_true, ↓reduceDIte]; rfl
        rw [hval, Bool.or_eq_true, decide_eq_true_eq, decide_eq_true_eq]
        exact ⟨fun h => Or.inr (Or.inl ⟨h1, h⟩),
               fun h => by rcases h with h | ⟨_, h⟩ | ⟨h, _⟩ <;> first | exact h | omega⟩
      · by_cases h2 : e - after_eof = 2
        · have hval : pdf_checked_trailing_ok_p_typed buf after_eof e false = true ↔
              (pdf_checked_get_u8_typed buf after_eof = 13 ∧
               pdf_checked_get_u8_typed buf (after_eof + 1) = 10) := by
            unfold pdf_checked_trailing_ok_p_typed
            simp [h0, h1, h2]
          rw [hval]
          exact ⟨fun h => Or.inr (Or.inr ⟨h2, h⟩),
                 fun h => by rcases h with h | ⟨h, _⟩ | ⟨_, h⟩ <;> first | exact h | omega⟩
        · have hval : pdf_checked_trailing_ok_p_typed buf after_eof e false = false := by
            unfold pdf_checked_trailing_ok_p_typed; dsimp only
            simp only [h0, h1, h2, Bool.false_eq_true, ↓reduceDIte]
          rw [hval]
          exact ⟨fun h => (by cases h),
                 fun h => by rcases h with h | ⟨h, _⟩ | ⟨h, _⟩ <;> omega⟩

private theorem startxref_at_bad_eol (buf : List Int) (p hdr_abs eof_abs : Int)
    (h10 : pdf_checked_get_u8_typed buf (p + 9) ≠ 10)
    (h13 : pdf_checked_get_u8_typed buf (p + 9) ≠ 13) :
    pdf_checked_startxref_at_p_typed buf p hdr_abs eof_abs = false := by
  unfold pdf_checked_startxref_at_p_typed; dsimp only
  have h10f : (decide (pdf_checked_get_u8_typed buf (p + 9) = 10) || decide (pdf_checked_get_u8_typed buf (p + 9) = 13)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; exact ⟨h10, h13⟩
  rw [h10f]
  simp only [dite_eq_ite, ite_self]

/-- Theorem 7: Universal missing/invalid/OOB/non-line-framed `startxref` (`-4`) rejection in `pdf-validate-into`, `parse-startxref`, and `startxref-at?` (true line-start AND line-end CR/LF framing, file-relative offsets). -/
theorem pdf_validate_startxref_rc_neg4_universal (buf mt : List Int)
    (pos e flags mo ms mb hdr_abs eof_abs p : Int)
    (hge : 10 ≤ aI64VecLenTyped mt)
    (hpos : 0 ≤ pos) (hpe : pos ≤ e) (he : e ≤ aU8VecLenTyped buf)
    (hfl0 : 0 ≤ flags) (hfl1 : flags ≤ 31)
    (hmo0 : 1 ≤ mo) (hmo1 : mo ≤ 1000000)
    (hms0 : 1 ≤ ms) (hms1 : ms ≤ 64)
    (hmb : 0 ≤ mb) (h64 : 64 ≤ e - pos) (hle : e - pos ≤ mb) :
    (0 ≤ pdf_checked_find_header_typed buf pos e (pdf_checked_flag_set_p_typed flags 1) →
     0 ≤ pdf_checked_find_eof_typed buf
           (pdf_checked_find_header_typed buf pos e (pdf_checked_flag_set_p_typed flags 1)) e →
     pdf_checked_trailing_ok_p_typed buf
           (pdf_checked_find_eof_typed buf
             (pdf_checked_find_header_typed buf pos e (pdf_checked_flag_set_p_typed flags 1)) e + 5)
           e (pdf_checked_flag_set_p_typed flags 1) = true →
     pdf_checked_parse_startxref_typed buf pos
           (pdf_checked_find_header_typed buf pos e (pdf_checked_flag_set_p_typed flags 1))
           (pdf_checked_find_eof_typed buf
             (pdf_checked_find_header_typed buf pos e (pdf_checked_flag_set_p_typed flags 1)) e)
           (pdf_checked_find_startxref_typed buf
             (pdf_checked_find_header_typed buf pos e (pdf_checked_flag_set_p_typed flags 1))
             (pdf_checked_find_eof_typed buf
               (pdf_checked_find_header_typed buf pos e (pdf_checked_flag_set_p_typed flags 1)) e)) < 0 →
     pdf_checked_pdf_validate_into_typed buf pos e flags mo ms mb mt =
       pdf_checked_meta_fail_typed mt (-4)) ∧
    (eof_abs - hdr_abs < 9 →
      pdf_checked_parse_startxref_typed buf pos hdr_abs eof_abs (pdf_checked_find_startxref_typed buf hdr_abs eof_abs) = -4) ∧
    -- True line-start framing: `startxref` MUST be at `hdr_abs` or preceded by CR (13) or LF (10), never space (32)!
    (p ≠ hdr_abs →
      pdf_checked_get_u8_typed buf (p - 1) ≠ 10 →
      pdf_checked_get_u8_typed buf (p - 1) ≠ 13 →
      pdf_checked_startxref_at_p_typed buf p hdr_abs eof_abs = false) ∧
    -- True line-end framing: `startxref` MUST be followed by CR (13) or LF (10), never space (32)!
    (pdf_checked_get_u8_typed buf (p + 9) ≠ 10 →
      pdf_checked_get_u8_typed buf (p + 9) ≠ 13 →
      pdf_checked_startxref_at_p_typed buf p hdr_abs eof_abs = false) ∧
    -- File-relative offset bound: any accepted `startxref` offset satisfies `hdr_abs - pos + 9 ≤ off < eof_abs - pos`.
    (0 ≤ pdf_checked_parse_startxref_typed buf pos hdr_abs eof_abs (pdf_checked_find_startxref_typed buf hdr_abs eof_abs) →
      hdr_abs - pos + 9 ≤ pdf_checked_parse_startxref_typed buf pos hdr_abs eof_abs (pdf_checked_find_startxref_typed buf hdr_abs eof_abs) ∧
      pdf_checked_parse_startxref_typed buf pos hdr_abs eof_abs (pdf_checked_find_startxref_typed buf hdr_abs eof_abs) < eof_abs - pos) := by
  have hbl := u8Len_nonneg buf
  have hcb : pdf_checked_check_bounds_typed (aU8VecLenTyped buf) pos e = true := by
    unfold pdf_checked_check_bounds_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have hfl : pdf_checked_pdf_flags_valid_p_typed flags = true := by
    unfold pdf_checked_pdf_flags_valid_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have hok_args : (if _h : !(pdf_checked_check_bounds_typed (aU8VecLenTyped buf) pos e) then true
      else if _h : !(pdf_checked_pdf_flags_valid_p_typed flags) then true
      else if _h : mo < 1 then true else if _h : mo > 1000000 then true
      else if _h : ms < 1 then true else if _h : ms > 64 then true
      else decide (mb < 0)) = false := by
    simp only [hcb, hfl, Bool.not_true, Bool.false_eq_true, show ¬ (mo < 1) by omega,
               show ¬ (mo > 1000000) by omega, show ¬ (ms < 1) by omega,
               show ¬ (ms > 64) by omega, show ¬ (mb < 0) by omega, decide_false, ↓reduceDIte]
  have hszb : (decide (e - pos < 64) || decide (e - pos > mb)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hhdr heof htr hsx
    unfold pdf_checked_pdf_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hok_args, hszb,
               Bool.false_eq_true, show ¬ (pdf_checked_find_header_typed buf pos e
                 (pdf_checked_flag_set_p_typed flags 1) < 0) by omega,
               show ¬ (pdf_checked_find_eof_typed buf
                 (pdf_checked_find_header_typed buf pos e (pdf_checked_flag_set_p_typed flags 1)) e < 0) by omega,
               htr, Bool.not_true, hsx, ↓reduceDIte]
  · intro hshort
    unfold pdf_checked_parse_startxref_typed pdf_checked_find_startxref_typed
    simp only [show eof_abs - 1024 < hdr_abs by omega, show eof_abs - 9 < hdr_abs by omega,
               show (-1 : Int) < 0 by decide, ↓reduceDIte]
  · intro hne h10 h13
    unfold pdf_checked_startxref_at_p_typed
    have hp : (decide (pdf_checked_get_u8_typed buf (p - 1) = 10) ||
               decide (pdf_checked_get_u8_typed buf (p - 1) = 13)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; exact ⟨h10, h13⟩
    simp only [hne, ↓reduceDIte, hp, Bool.false_eq_true, dite_eq_ite, ite_self]
  · exact startxref_at_bad_eol buf p hdr_abs eof_abs
  · unfold pdf_checked_parse_startxref_typed; dsimp only
    split; · intro h; omega
    split; · intro h; omega
    split; · intro h; omega
    split
    · rename_i hcond; intro _
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hcond
      exact ⟨hcond.1.1, hcond.1.2⟩
    · intro h; omega

/-- Theorem 8: Universal classic `xref` 20-byte entry syntax (`0 ≤ gen ≤ 65535`, file-relative `min_off ≤ off < cur_xref_rel`), non-overlapping subsections, cumulative `rem-entries` cap, hybrid `/XRefStm` rejection, and `-5` error. -/
theorem pdf_xref_entry_and_table_rc_neg5_universal (buf mt : List Int)
    (ep obj min_off cur_xref_rel q lim rem_entries pos avail hdr_abs eof_abs kw cur_lim flags mo ms primary_xref sec psize rn rg roff tot : Int) :
    (pdf_checked_check_xref_entry_typed buf ep min_off cur_xref_rel obj mo = true →
      0 ≤ pdf_checked_parse_digits_typed buf ep 10 ∧
      pdf_checked_get_u8_typed buf (ep + 10) = 32 ∧
      0 ≤ pdf_checked_parse_digits_typed buf (ep + 11) 5 ∧
      pdf_checked_parse_digits_typed buf (ep + 11) 5 ≤ 65535 ∧
      pdf_checked_get_u8_typed buf (ep + 16) = 32 ∧
      (pdf_checked_get_u8_typed buf (ep + 17) = 102 ∨
       (pdf_checked_get_u8_typed buf (ep + 17) = 110 ∧
        min_off ≤ pdf_checked_parse_digits_typed buf ep 10 ∧
        pdf_checked_parse_digits_typed buf ep 10 < cur_xref_rel)) ∧
      pdf_checked_xref_eol_ok_p_typed
        (pdf_checked_get_u8_typed buf (ep + 18))
        (pdf_checked_get_u8_typed buf (ep + 19)) = true ∧
      (obj = 0 → pdf_checked_get_u8_typed buf (ep + 17) = 102 ∧
        pdf_checked_parse_digits_typed buf (ep + 11) 5 = 65535 ∧
        pdf_checked_parse_digits_typed buf ep 10 < mo)) ∧
    -- The cumulative cap applies to every subsection, independent of order.
    (let d1 := pdf_checked_count_digits_typed buf q lim
     let first := if (decide (d1 < 1) || decide (d1 > 15)) then -1 else pdf_checked_parse_digits_typed buf q d1
     let q1 := pdf_checked_skip_hsp_typed buf (q + d1) lim
     let d2 := pdf_checked_count_digits_typed buf q1 lim
     let cnt := if (decide (d2 < 1) || decide (d2 > 15)) then -1 else pdf_checked_parse_digits_typed buf q1 d2
     rem_entries < cnt →
     pdf_checked_scan_xref_sub_step_typed buf q lim min_off cur_xref_rel mo rem_entries = -5) ∧
    -- A probe fails as soon as it reaches an intersecting prior interval.
    (∀ (fuel : Int) (hf : 0 < fuel) (first last : Int),
     let p := pdf_checked_skip_ws_typed buf q lim
     let pf := pdf_checked_parse_uint_typed buf p lim
     p < lim → first < pf + pdf_checked_xref_sub_cnt_typed buf p lim → pf < last →
     pdf_checked_disjoint_loop_typed buf q lim first last fuel (by omega) = false) ∧
    -- Invalid xref header rejected with `-5`:
    (pdf_checked_xref_header_after_typed buf pos (pos + cur_xref_rel) cur_lim < 0 →
      pdf_checked_validate_chain_step_typed buf pos avail hdr_abs eof_abs kw cur_lim flags mo ms
        primary_xref cur_xref_rel sec psize rn rg roff tot mt =
        pdf_checked_meta_fail_typed mt (-5)) ∧
    -- Hybrid `/XRefStm` present in trailer dictionary rejected with `-5`:
    (∀ (hss : 0 ≤ pdf_checked_xref_header_after_typed buf pos (pos + cur_xref_rel) cur_lim)
       (hmo : 0 < mo),
     let subs_start := pdf_checked_xref_header_after_typed buf pos (pos + cur_xref_rel) cur_lim
     let tr_pos := pdf_checked_scan_xref_subs_typed buf subs_start cur_lim (hdr_abs - pos + 9) cur_xref_rel mo (mo - tot)
     0 ≤ tr_pos →
     let dict_open := pdf_checked_skip_ws_typed buf (tr_pos + 7) cur_lim
     let dstart := dict_open + 2
     pdf_checked_match_b2_p_typed buf dict_open cur_lim 60 60 = true →
     let dend := pdf_checked_section_dict_end_typed buf dstart cur_lim sec kw
     0 ≤ dend →
     (0 ≤ pdf_checked_find_trailer_key_typed buf dstart dend 5 ∨
      pdf_checked_find_trailer_key_typed buf dstart dend 5 = -3) →
     pdf_checked_validate_chain_step_typed buf pos avail hdr_abs eof_abs kw cur_lim flags mo ms
       primary_xref cur_xref_rel sec psize rn rg roff tot mt =
       pdf_checked_meta_fail_typed mt (-5)) ∧
    -- Integer delimiter termination: `parse-uint` and `parse-direct-uint` return `-2` on trailing non-separator junk (e.g. `/Size 10abc`, `/Prev 123xyz`), and `validate-chain-step` rejects `sz = -2`, unconditional duplicate `/Encrypt` (`enc_pos = -3` with `FLAG-FORBID-ENCRYPT` off), and `prev_off = -2` with `-5`:
    (let nd := pdf_checked_count_digits_typed buf q lim
     1 ≤ nd → nd ≤ 15 →
     pdf_checked_sep_at_or_end_p_typed buf (q + nd) lim = false →
     pdf_checked_parse_uint_typed buf q lim = -2 ∧
     pdf_checked_parse_direct_uint_typed buf q lim = -2) ∧
    (∀ (hss : 0 ≤ pdf_checked_xref_header_after_typed buf pos (pos + cur_xref_rel) cur_lim)
       (hmo : 0 < mo),
     let subs_start := pdf_checked_xref_header_after_typed buf pos (pos + cur_xref_rel) cur_lim
     let tr_pos := pdf_checked_scan_xref_subs_typed buf subs_start cur_lim (hdr_abs - pos + 9) cur_xref_rel mo (mo - tot)
     0 ≤ tr_pos →
     let dict_open := pdf_checked_skip_ws_typed buf (tr_pos + 7) cur_lim
     let dstart := dict_open + 2
     pdf_checked_match_b2_p_typed buf dict_open cur_lim 60 60 = true →
     let dend := pdf_checked_section_dict_end_typed buf dstart cur_lim sec kw
     0 ≤ dend →
     pdf_checked_find_trailer_key_typed buf dstart dend 5 = -1 →
     pdf_checked_find_trailer_key_typed buf dstart dend 2 ≠ -3 →
     let sz_pos := pdf_checked_find_trailer_key_typed buf dstart dend 1
     0 ≤ sz_pos →
     pdf_checked_parse_direct_uint_typed buf (pdf_checked_skip_ws_comments_typed buf sz_pos dend) dend = -2 →
     pdf_checked_validate_chain_step_typed buf pos avail hdr_abs eof_abs kw cur_lim flags mo ms
       primary_xref cur_xref_rel sec psize rn rg roff tot mt =
       pdf_checked_meta_fail_typed mt (-5)) ∧
    (∀ (hss : 0 ≤ pdf_checked_xref_header_after_typed buf pos (pos + cur_xref_rel) cur_lim)
       (hmo : 0 < mo),
     let subs_start := pdf_checked_xref_header_after_typed buf pos (pos + cur_xref_rel) cur_lim
     let tr_pos := pdf_checked_scan_xref_subs_typed buf subs_start cur_lim (hdr_abs - pos + 9) cur_xref_rel mo (mo - tot)
     0 ≤ tr_pos →
     let stats := pdf_checked_xref_stats_loop_typed buf subs_start cur_lim 0 0 mo (by omega)
     let max_end := Int.fdiv stats 1000001
     let dict_open := pdf_checked_skip_ws_typed buf (tr_pos + 7) cur_lim
     let dstart := dict_open + 2
     pdf_checked_match_b2_p_typed buf dict_open cur_lim 60 60 = true →
     let dend := pdf_checked_section_dict_end_typed buf dstart cur_lim sec kw
     0 ≤ dend →
     pdf_checked_find_trailer_key_typed buf dstart dend 5 = -1 →
     let sz_pos := pdf_checked_find_trailer_key_typed buf dstart dend 1
     0 ≤ sz_pos →
     let sz := pdf_checked_parse_direct_uint_typed buf (pdf_checked_skip_ws_comments_typed buf sz_pos dend) dend
     1 ≤ sz → sz ≤ mo → max_end ≤ sz → (sec ≤ 0 ∨ sz ≤ psize) →
     let root_pos := pdf_checked_find_trailer_key_typed buf dstart dend 4
     root_pos ≠ -2 → root_pos ≠ -3 →
     let prev_pos := pdf_checked_find_trailer_key_typed buf dstart dend 2
     prev_pos ≠ -3 →
     (sec ≠ 0 ∨ 0 ≤ prev_pos ∨ max_end = sz) →
     pdf_checked_flag_set_p_typed flags 2 = false →
     pdf_checked_find_trailer_key_typed buf dstart dend 3 = -3 →
     pdf_checked_validate_chain_step_typed buf pos avail hdr_abs eof_abs kw cur_lim flags mo ms
       primary_xref cur_xref_rel sec psize rn rg roff tot mt =
       pdf_checked_meta_fail_typed mt (-5)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro h
    unfold pdf_checked_check_xref_entry_typed at h
    dsimp only at h
    repeat (split at h <;> try contradiction)
    rename_i h1 h2 h3 h4 h5 h6 h7 hzero
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq] at h h6
    refine ⟨h1, h2, h3, h4, h5, ?_, h7, ?_⟩
    case refine_2 =>
      intro hz
      simp only [hz, decide_true, Bool.not_true, Bool.false_or, Bool.and_eq_true, decide_eq_true_eq] at hzero
      exact ⟨hzero.1.1, hzero.1.2, hzero.2⟩
    rcases h with h102 | ⟨hmin, hlt⟩
    · exact Or.inl h102
    · rcases h6 with h102' | h110
      · exact Or.inl h102'
      · exact Or.inr ⟨h110, hmin, hlt⟩
  · dsimp only; intro hbad
    unfold pdf_checked_scan_xref_sub_step_typed; dsimp only
    simp only [dite_eq_ite, hbad, decide_true, Bool.or_true, ↓reduceIte]
  · intro fuel hf first last p pf hq h1 h2
    dsimp only [pf, p] at hq h1 h2
    unfold pdf_checked_disjoint_loop_typed
    dsimp only
    simp only [show ¬ (pdf_checked_skip_ws_typed buf q lim ≥ lim) by omega,
      show ¬ (fuel ≤ 0) by omega, h1, h2, decide_true, Bool.and_true, Bool.not_true,
      Bool.false_eq_true, ↓reduceDIte]
  · intro hbad
    unfold pdf_checked_validate_chain_step_typed
    simp only [hbad, ↓reduceDIte, show (-5 : Int) < 0 by omega]
  · intro hss hmo subs_start tr_pos htr dict_open dstart hdm dend hdend hxstm
    unfold pdf_checked_validate_chain_step_typed; dsimp only
    have hss' : ¬ (subs_start < 0) := by omega
    have hmo' : ¬ (mo ≤ 0) := by omega
    have htr' : ¬ (tr_pos < 0) := by omega
    have hdend' : ¬ (dend < 0) := by omega
    have hxstm' : (decide (pdf_checked_find_trailer_key_typed buf dstart dend 5 ≥ 0) ||
                   decide (pdf_checked_find_trailer_key_typed buf dstart dend 5 = -3)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    dsimp only [subs_start, tr_pos, dict_open, dstart, dend] at hss' hmo' htr' hdend' hdm hxstm'
    simp only [hss', hmo', htr', hdm, hdend', hxstm', ↓reduceDIte]
  · intro nd h1 h15 hnosep
    dsimp only [nd] at h1 h15 hnosep
    have hu : pdf_checked_parse_uint_typed buf q lim = -2 := by
      unfold pdf_checked_parse_uint_typed
      simp only [show ¬ (pdf_checked_count_digits_typed buf q lim < 1) by omega,
                 show ¬ (pdf_checked_count_digits_typed buf q lim > 15) by omega,
                 decide_false, Bool.false_or, Bool.false_eq_true, hnosep, Bool.not_false, ↓reduceDIte]
    refine ⟨hu, ?_⟩
    unfold pdf_checked_parse_direct_uint_typed
    simp only [hu, show (-2 : Int) < 0 by decide, ↓reduceDIte]
  · intro hss hmo subs_start tr_pos htr dict_open dstart hdm dend hdend hxstm hprevdup sz_pos hszp hsz2
    unfold pdf_checked_validate_chain_step_typed; dsimp only
    have hss' : ¬ (subs_start < 0) := by omega
    have hmo' : ¬ (mo ≤ 0) := by omega
    have htr' : ¬ (tr_pos < 0) := by omega
    have hdend' : ¬ (dend < 0) := by omega
    have hx1 : (decide (pdf_checked_find_trailer_key_typed buf dstart dend 5 ≥ 0) ||
                decide (pdf_checked_find_trailer_key_typed buf dstart dend 5 = -3)) = false := by
      rw [hxstm]; decide
    have hx2 : ¬ (pdf_checked_find_trailer_key_typed buf dstart dend 5 = -2) := by rw [hxstm]; omega
    have hszp' : ¬ (sz_pos < 0) := by omega
    dsimp only [subs_start, tr_pos, dict_open, dstart, dend, sz_pos] at hss' hmo' htr' hdend' hdm hx1 hx2 hszp' hsz2 hprevdup
    simp only [hss', hmo', htr', hdm, hdend', hx1, hx2, hprevdup, Bool.false_eq_true, hszp', hsz2, ↓reduceDIte]
  · intro hss hmo subs_start tr_pos htr stats max_end dict_open dstart hdm dend hdend hxstm sz_pos hszp
      sz hsz1 hszm hme hchain root_pos hrn2 hrn3 prev_pos hpn3 hprim hf2 henc3
    unfold pdf_checked_validate_chain_step_typed; dsimp only
    have hss' : ¬ (subs_start < 0) := by omega
    have hmo' : ¬ (mo ≤ 0) := by omega
    have htr' : ¬ (tr_pos < 0) := by omega
    have hdend' : ¬ (dend < 0) := by omega
    have hx1 : (decide (pdf_checked_find_trailer_key_typed buf dstart dend 5 ≥ 0) ||
                decide (pdf_checked_find_trailer_key_typed buf dstart dend 5 = -3)) = false := by
      rw [hxstm]; decide
    have hx2 : ¬ (pdf_checked_find_trailer_key_typed buf dstart dend 5 = -2) := by rw [hxstm]; omega
    have hszp' : ¬ (sz_pos < 0) := by omega
    have hsz_n2 : ¬ (sz = -2) := by omega
    have hchain_ok : (decide (sec > 0) && decide (sz > psize)) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    have hsz_ok : ((((((decide (sz_pos = -2) || decide (sz_pos = -3)) || decide (root_pos = -2)) ||
        decide (root_pos = -3)) || decide (sz < 1)) || decide (sz > mo)) ||
        decide (Int.fdiv stats 1000001 > sz)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hprim_ok : (((decide (sec = 0)) && (!(decide (prev_pos ≥ 0)))) &&
        (!(decide (Int.fdiv stats 1000001 = sz)))) = false := by
      simp only [Bool.and_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq]
      omega
    have henc_f : ((pdf_checked_flag_set_p_typed flags 2) &&
        (decide (pdf_checked_find_trailer_key_typed buf dstart dend 3 ≥ 0) ||
         decide (pdf_checked_find_trailer_key_typed buf dstart dend 3 = -3))) = false := by
      simp only [hf2, Bool.false_and]
    dsimp only [subs_start, tr_pos, stats, max_end, dict_open, dstart, dend, sz_pos, sz, root_pos, prev_pos] at hss' hmo' htr' hdend' hdm hx1 hx2 hszp' hsz_n2 hpn3 hchain_ok hsz_ok hprim_ok henc_f henc3
    simp only [hss', hmo', htr', hdm, hdend', hx1, hx2, hszp', hsz_n2, hpn3, hchain_ok, hsz_ok, hprim_ok,
               henc_f, Bool.false_eq_true, ↓reduceDIte]
    simp only [henc3, ↓reduceDIte]

/-- Theorem 9: Universal `trailer` dictionary syntax, duplicate `/Size` or `/Root` key rejection, malformed `#HH` key rejection, direct-integer requirement rejecting indirect-reference `/Size 10 0 R` & `/Prev 123 0 R` (`parse-direct-uint = -3` -> `-6`), `/Root` indirect ref bounds, and `-6` rejection. -/
theorem pdf_trailer_dict_size_root_rc_neg6_universal (buf mt : List Int)
    (p lim sz_arg pos avail hdr_abs eof_abs kw cur_lim flags mo ms primary_xref cur_xref sec psize rn rg roff tot : Int) :
    (pdf_checked_parse_indirect_ref_typed buf p lim sz_arg ≥ 0 →
      let p0 := pdf_checked_skip_ws_comments_typed buf p lim
      let d1 := pdf_checked_count_digits_typed buf p0 lim
      let n := if (decide (d1 < 1) || decide (d1 > 15)) then -1 else pdf_checked_parse_digits_typed buf p0 d1
      1 ≤ n ∧ n < sz_arg) ∧
    (∀ (hss : 0 ≤ pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim)
       (hmo : 0 < mo),
     let subs_start := pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim
     let tr_pos := pdf_checked_scan_xref_subs_typed buf subs_start cur_lim (hdr_abs - pos + 9) cur_xref mo (mo - tot)
     0 ≤ tr_pos →
     let dict_open := pdf_checked_skip_ws_typed buf (tr_pos + 7) cur_lim
     (pdf_checked_match_b2_p_typed buf dict_open cur_lim 60 60 = false ∨
      pdf_checked_section_dict_end_typed buf (dict_open + 2) cur_lim sec kw < 0) →
     pdf_checked_validate_chain_step_typed buf pos avail hdr_abs eof_abs kw cur_lim flags mo ms
       primary_xref cur_xref sec psize rn rg roff tot mt =
       pdf_checked_meta_fail_typed mt (-6)) ∧
    -- Duplicate `/Size` or `/Root` (`-3`) or malformed dict/name (`-2`) rejected with `-6`:
    (∀ (hss : 0 ≤ pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim)
       (hmo : 0 < mo),
     let subs_start := pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim
     let tr_pos := pdf_checked_scan_xref_subs_typed buf subs_start cur_lim (hdr_abs - pos + 9) cur_xref mo (mo - tot)
     0 ≤ tr_pos →
     let dict_open := pdf_checked_skip_ws_typed buf (tr_pos + 7) cur_lim
     let dstart := dict_open + 2
     pdf_checked_match_b2_p_typed buf dict_open cur_lim 60 60 = true →
     let dend := pdf_checked_section_dict_end_typed buf dstart cur_lim sec kw
     0 ≤ dend →
     pdf_checked_find_trailer_key_typed buf dstart dend 5 = -1 →
     pdf_checked_find_trailer_key_typed buf dstart dend 2 ≠ -3 →
     (if pdf_checked_find_trailer_key_typed buf dstart dend 1 < 0 then (-1 : Int)
      else pdf_checked_parse_direct_uint_typed buf
             (pdf_checked_skip_ws_comments_typed buf (pdf_checked_find_trailer_key_typed buf dstart dend 1) dend) dend) ≠ -2 →
     (pdf_checked_find_trailer_key_typed buf dstart dend 1 = -3 ∨
      pdf_checked_find_trailer_key_typed buf dstart dend 4 = -3) →
     pdf_checked_validate_chain_step_typed buf pos avail hdr_abs eof_abs kw cur_lim flags mo ms
       primary_xref cur_xref sec psize rn rg roff tot mt =
       pdf_checked_meta_fail_typed mt (-6)) ∧
    -- `parse-direct-uint` rejects indirect-reference values (`skip-pdf-value != p + nd`, e.g. `10 0 R`) with `-3` and accepts direct integers (`skip-pdf-value == p + nd`):
    (let nd := pdf_checked_count_digits_typed buf p lim
     0 ≤ pdf_checked_parse_uint_typed buf p lim →
     (pdf_checked_skip_pdf_value_typed buf p lim ≠ p + nd → pdf_checked_parse_direct_uint_typed buf p lim = -3) ∧
     (pdf_checked_skip_pdf_value_typed buf p lim = p + nd →
        pdf_checked_parse_direct_uint_typed buf p lim = pdf_checked_parse_uint_typed buf p lim)) ∧
    -- Indirect-reference `/Size` (`parse-direct-uint = -3`, e.g. `/Size 10 0 R`) rejected with `-6`:
    (∀ (hss : 0 ≤ pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim)
       (hmo : 0 < mo),
     let subs_start := pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim
     let tr_pos := pdf_checked_scan_xref_subs_typed buf subs_start cur_lim (hdr_abs - pos + 9) cur_xref mo (mo - tot)
     0 ≤ tr_pos →
     let dict_open := pdf_checked_skip_ws_typed buf (tr_pos + 7) cur_lim
     let dstart := dict_open + 2
     pdf_checked_match_b2_p_typed buf dict_open cur_lim 60 60 = true →
     let dend := pdf_checked_section_dict_end_typed buf dstart cur_lim sec kw
     0 ≤ dend →
     pdf_checked_find_trailer_key_typed buf dstart dend 5 = -1 →
     pdf_checked_find_trailer_key_typed buf dstart dend 2 ≠ -3 →
     let sz_pos := pdf_checked_find_trailer_key_typed buf dstart dend 1
     0 ≤ sz_pos →
     pdf_checked_parse_direct_uint_typed buf (pdf_checked_skip_ws_comments_typed buf sz_pos dend) dend = -3 →
     pdf_checked_validate_chain_step_typed buf pos avail hdr_abs eof_abs kw cur_lim flags mo ms
       primary_xref cur_xref sec psize rn rg roff tot mt =
       pdf_checked_meta_fail_typed mt (-6)) ∧
    -- Indirect-reference `/Prev` (`parse-direct-uint = -3`, e.g. `/Prev 123 0 R`) rejected with `-6` regardless of `FLAG-FORBID-INCREMENTAL`:
    (∀ (hss : 0 ≤ pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim)
       (hmo : 0 < mo),
     let subs_start := pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim
     let tr_pos := pdf_checked_scan_xref_subs_typed buf subs_start cur_lim (hdr_abs - pos + 9) cur_xref mo (mo - tot)
     0 ≤ tr_pos →
     let stats := pdf_checked_xref_stats_loop_typed buf subs_start cur_lim 0 0 mo (by omega)
     let max_end := Int.fdiv stats 1000001
     let dict_open := pdf_checked_skip_ws_typed buf (tr_pos + 7) cur_lim
     let dstart := dict_open + 2
     pdf_checked_match_b2_p_typed buf dict_open cur_lim 60 60 = true →
     let dend := pdf_checked_section_dict_end_typed buf dstart cur_lim sec kw
     0 ≤ dend →
     pdf_checked_find_trailer_key_typed buf dstart dend 5 = -1 →
     let sz_pos := pdf_checked_find_trailer_key_typed buf dstart dend 1
     0 ≤ sz_pos →
     let sz := pdf_checked_parse_direct_uint_typed buf (pdf_checked_skip_ws_comments_typed buf sz_pos dend) dend
     1 ≤ sz → sz ≤ mo → max_end ≤ sz → (sec ≤ 0 ∨ sz ≤ psize) →
     let root_pos := pdf_checked_find_trailer_key_typed buf dstart dend 4
     root_pos ≠ -2 → root_pos ≠ -3 →
     let prev_pos := pdf_checked_find_trailer_key_typed buf dstart dend 2
     0 ≤ prev_pos →
     pdf_checked_free_head_ok_p_typed buf subs_start tr_pos sz true = true →
     pdf_checked_find_trailer_key_typed buf dstart dend 3 ≠ -3 →
     (pdf_checked_flag_set_p_typed flags 2 = false ∨
      pdf_checked_find_trailer_key_typed buf dstart dend 3 < 0) →
     let rpair := if sec = 0 then
                    if root_pos < 0 then -1 else pdf_checked_parse_indirect_ref_typed buf root_pos dend sz
                  else rn * 65536 + rg
     0 ≤ rpair →
     let lk := if roff < 0 then
                 pdf_checked_xref_lookup_loop_typed buf subs_start cur_lim (Int.fdiv rpair 65536) (Int.fmod rpair 65536) mo (by omega)
               else roff
     lk ≠ -7 →
     pdf_checked_parse_direct_uint_typed buf (pdf_checked_skip_ws_comments_typed buf prev_pos dend) dend = -3 →
     pdf_checked_validate_chain_step_typed buf pos avail hdr_abs eof_abs kw cur_lim flags mo ms
       primary_xref cur_xref sec psize rn rg roff tot mt =
       pdf_checked_meta_fail_typed mt (-6)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro h
    unfold pdf_checked_parse_indirect_ref_typed at h
    dsimp only at h ⊢
    simp only [dite_eq_ite] at h
    generalize (if (decide (pdf_checked_count_digits_typed buf (pdf_checked_skip_ws_comments_typed buf p lim) lim < 1) ||
                    decide (pdf_checked_count_digits_typed buf (pdf_checked_skip_ws_comments_typed buf p lim) lim > 15))
                then (-1 : Int)
                else pdf_checked_parse_digits_typed buf (pdf_checked_skip_ws_comments_typed buf p lim)
                       (pdf_checked_count_digits_typed buf (pdf_checked_skip_ws_comments_typed buf p lim) lim)) = n at h ⊢
    by_cases h1 : n ≥ 1
    · by_cases h2 : n < sz_arg
      · exact ⟨h1, h2⟩
      · simp only [h1, h2, ↓reduceIte, Bool.false_eq_true] at h; omega
    · simp only [h1, ↓reduceIte, Bool.false_eq_true] at h; omega
  · intro hss hmo
    dsimp only
    intro htr hdend
    unfold pdf_checked_validate_chain_step_typed
    dsimp only
    have hss' : ¬ (pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim < 0) := by omega
    have hmo' : ¬ (mo ≤ 0) := by omega
    have htr' : ¬ (pdf_checked_scan_xref_subs_typed buf
        (pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim)
        cur_lim (hdr_abs - pos + 9) cur_xref mo (mo - tot) < 0) := by omega
    simp only [hss', hmo', htr', ↓reduceDIte]
    rcases hdend with hno | hlt
    · simp only [hno, Bool.false_eq_true, ↓reduceDIte, show (-1 : Int) < 0 by omega]
    · by_cases hm : pdf_checked_match_b2_p_typed buf
        (pdf_checked_skip_ws_typed buf
          (pdf_checked_scan_xref_subs_typed buf
            (pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim)
            cur_lim (hdr_abs - pos + 9) cur_xref mo (mo - tot) + 7) cur_lim) cur_lim 60 60 = true
      · simp only [hm, hlt, ↓reduceDIte]
      · simp only [show pdf_checked_match_b2_p_typed buf
          (pdf_checked_skip_ws_typed buf
            (pdf_checked_scan_xref_subs_typed buf
              (pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim)
              cur_lim (hdr_abs - pos + 9) cur_xref mo (mo - tot) + 7) cur_lim) cur_lim 60 60 = false from
            Bool.eq_false_iff.mpr hm,
          Bool.false_eq_true, ↓reduceDIte, show (-1 : Int) < 0 by omega]
  · intro hss hmo subs_start tr_pos htr dict_open dstart hdm dend hdend hxstm hprevdup hsz_n2 hdup
    unfold pdf_checked_validate_chain_step_typed; dsimp only
    have hss' : ¬ (subs_start < 0) := by omega
    have hmo' : ¬ (mo ≤ 0) := by omega
    have htr' : ¬ (tr_pos < 0) := by omega
    have hdend' : ¬ (dend < 0) := by omega
    have hx1 : (decide (pdf_checked_find_trailer_key_typed buf dstart dend 5 ≥ 0) ||
                decide (pdf_checked_find_trailer_key_typed buf dstart dend 5 = -3)) = false := by
      rw [hxstm]; decide
    have hx2 : ¬ (pdf_checked_find_trailer_key_typed buf dstart dend 5 = -2) := by rw [hxstm]; omega
    have hdup' : ((((((decide (pdf_checked_find_trailer_key_typed buf dstart dend 1 = -2) ||
                       decide (pdf_checked_find_trailer_key_typed buf dstart dend 1 = -3)) ||
                      decide (pdf_checked_find_trailer_key_typed buf dstart dend 4 = -2)) ||
                     decide (pdf_checked_find_trailer_key_typed buf dstart dend 4 = -3)) ||
                    decide ((if _h : pdf_checked_find_trailer_key_typed buf dstart dend 1 < 0 then (-1 : Int)
                      else pdf_checked_parse_direct_uint_typed buf (pdf_checked_skip_ws_comments_typed buf (pdf_checked_find_trailer_key_typed buf dstart dend 1) dend) dend) < 1)) ||
                   decide ((if _h : pdf_checked_find_trailer_key_typed buf dstart dend 1 < 0 then (-1 : Int)
                      else pdf_checked_parse_direct_uint_typed buf (pdf_checked_skip_ws_comments_typed buf (pdf_checked_find_trailer_key_typed buf dstart dend 1) dend) dend) > mo)) ||
                  decide (Int.fdiv (pdf_checked_xref_stats_loop_typed buf subs_start cur_lim 0 0 mo (by omega)) 1000001 >
                    (if _h : pdf_checked_find_trailer_key_typed buf dstart dend 1 < 0 then (-1 : Int)
                      else pdf_checked_parse_direct_uint_typed buf (pdf_checked_skip_ws_comments_typed buf (pdf_checked_find_trailer_key_typed buf dstart dend 1) dend) dend))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hdup with hdsz | hdrt
      · exact Or.inl (Or.inl (Or.inl (Or.inl (Or.inl (Or.inr hdsz)))))
      · exact Or.inl (Or.inl (Or.inl (Or.inr hdrt)))
    dsimp only [subs_start, tr_pos, dict_open, dstart, dend] at hss' hmo' htr' hdend' hdm hx1 hx2 hsz_n2 hdup' hprevdup
    simp only [hss', hmo', htr', hdm, hdend', hx1, hx2, hprevdup, Bool.false_eq_true,
               show ¬ ((if _h : pdf_checked_find_trailer_key_typed buf (pdf_checked_skip_ws_typed buf
                 (pdf_checked_scan_xref_subs_typed buf (pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim)
                   cur_lim (hdr_abs - pos + 9) cur_xref mo (mo - tot) + 7) cur_lim + 2)
                 (pdf_checked_section_dict_end_typed buf (pdf_checked_skip_ws_typed buf
                   (pdf_checked_scan_xref_subs_typed buf (pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim)
                     cur_lim (hdr_abs - pos + 9) cur_xref mo (mo - tot) + 7) cur_lim + 2) cur_lim sec kw) 1 < 0
                 then (-1 : Int)
                 else pdf_checked_parse_direct_uint_typed buf (pdf_checked_skip_ws_comments_typed buf
                   (pdf_checked_find_trailer_key_typed buf (pdf_checked_skip_ws_typed buf
                     (pdf_checked_scan_xref_subs_typed buf (pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim)
                       cur_lim (hdr_abs - pos + 9) cur_xref mo (mo - tot) + 7) cur_lim + 2)
                     (pdf_checked_section_dict_end_typed buf (pdf_checked_skip_ws_typed buf
                       (pdf_checked_scan_xref_subs_typed buf (pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim)
                         cur_lim (hdr_abs - pos + 9) cur_xref mo (mo - tot) + 7) cur_lim + 2) cur_lim sec kw) 1)
                   (pdf_checked_section_dict_end_typed buf (pdf_checked_skip_ws_typed buf
                     (pdf_checked_scan_xref_subs_typed buf (pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim)
                       cur_lim (hdr_abs - pos + 9) cur_xref mo (mo - tot) + 7) cur_lim + 2) cur_lim sec kw))
                   (pdf_checked_section_dict_end_typed buf (pdf_checked_skip_ws_typed buf
                     (pdf_checked_scan_xref_subs_typed buf (pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim)
                       cur_lim (hdr_abs - pos + 9) cur_xref mo (mo - tot) + 7) cur_lim + 2) cur_lim sec kw)) = -2) from
                 by simpa only [dite_eq_ite] using hsz_n2,
               hdup', ↓reduceDIte]
  · intro nd hu
    constructor
    · intro hne
      dsimp only [nd] at hne
      unfold pdf_checked_parse_direct_uint_typed
      simp only [show ¬ (pdf_checked_parse_uint_typed buf p lim < 0) by omega, hne, ↓reduceDIte]
    · intro heq
      dsimp only [nd] at heq
      unfold pdf_checked_parse_direct_uint_typed
      simp only [show ¬ (pdf_checked_parse_uint_typed buf p lim < 0) by omega, heq, ↓reduceDIte]
  · intro hss hmo subs_start tr_pos htr dict_open dstart hdm dend hdend hxstm hprevdup sz_pos hszp hsz3
    unfold pdf_checked_validate_chain_step_typed; dsimp only
    have hss' : ¬ (subs_start < 0) := by omega
    have hmo' : ¬ (mo ≤ 0) := by omega
    have htr' : ¬ (tr_pos < 0) := by omega
    have hdend' : ¬ (dend < 0) := by omega
    have hx1 : (decide (pdf_checked_find_trailer_key_typed buf dstart dend 5 ≥ 0) ||
                decide (pdf_checked_find_trailer_key_typed buf dstart dend 5 = -3)) = false := by
      rw [hxstm]; decide
    have hx2 : ¬ (pdf_checked_find_trailer_key_typed buf dstart dend 5 = -2) := by rw [hxstm]; omega
    have hszp' : ¬ (sz_pos < 0) := by omega
    dsimp only [subs_start, tr_pos, dict_open, dstart, dend, sz_pos] at hss' hmo' htr' hdend' hdm hx1 hx2 hszp' hsz3 hprevdup
    simp only [hss', hmo', htr', hdm, hdend', hx1, hx2, hprevdup, Bool.false_eq_true, hszp', hsz3,
               show ¬ ((-3 : Int) = -2) by decide,
               show ((-3 : Int) < 1) by decide, decide_true, Bool.or_true, Bool.true_or, ↓reduceDIte]
  · intro hss hmo subs_start tr_pos htr stats max_end dict_open dstart hdm dend hdend hxstm sz_pos hszp
      sz hsz1 hszm hme hchain root_pos hrn2 hrn3 prev_pos hprev hfree henc3 henc rpair hrp lk hlk hprev3
    unfold pdf_checked_validate_chain_step_typed; dsimp only
    let enc_pos := pdf_checked_find_trailer_key_typed buf dstart dend 3
    have hss' : ¬ (subs_start < 0) := by omega
    have hmo' : ¬ (mo ≤ 0) := by omega
    have htr' : ¬ (tr_pos < 0) := by omega
    have hdend' : ¬ (dend < 0) := by omega
    have hx1 : (decide (pdf_checked_find_trailer_key_typed buf dstart dend 5 ≥ 0) ||
                decide (pdf_checked_find_trailer_key_typed buf dstart dend 5 = -3)) = false := by
      rw [hxstm]; decide
    have hx2 : ¬ (pdf_checked_find_trailer_key_typed buf dstart dend 5 = -2) := by rw [hxstm]; omega
    have hszp' : ¬ (sz_pos < 0) := by omega
    have hsz_n2 : ¬ (sz = -2) := by omega
    have hprev' : decide (prev_pos ≥ 0) = true := by simp only [decide_eq_true_eq]; omega
    have hprev_n3 : ¬ (prev_pos = -3) := by omega
    have hchain_ok : (decide (sec > 0) && decide (sz > psize)) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    have hsz_ok : ((((((decide (sz_pos = -2) || decide (sz_pos = -3)) || decide (root_pos = -2)) ||
        decide (root_pos = -3)) || decide (sz < 1)) || decide (sz > mo)) ||
        decide (Int.fdiv stats 1000001 > sz)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have henc_ok : ((pdf_checked_flag_set_p_typed flags 2) &&
        (decide (enc_pos ≥ 0) || decide (enc_pos = -3))) = false := by
      rcases henc with hf2 | hne1
      · simp only [hf2, Bool.false_and]
      · simp only [show (decide (enc_pos ≥ 0) || decide (enc_pos = -3)) = false by
                     simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.and_false]
    have henc_n3 : ¬ (enc_pos = -3) := henc3
    dsimp only [subs_start, tr_pos, stats, max_end, dict_open, dstart, dend, sz_pos, sz, root_pos,
      prev_pos, enc_pos, rpair, lk] at hss' hmo' htr' hdend' hx1 hx2 hszp' hsz_n2 hprev' hprev_n3 hchain_ok hsz_ok henc_ok henc_n3 hdm hprev3
    simp only [hss', hmo', htr', hdm, hdend', hx1, hx2, hszp', hsz_n2, hprev', hprev_n3, hchain_ok, hsz_ok, Bool.not_true,
               Bool.and_false, Bool.false_and, henc_ok, Bool.false_eq_true, ↓reduceDIte]
    dsimp only [subs_start, tr_pos, dict_open, dstart, dend, sz_pos, sz] at hfree
    simp only [henc_n3, hfree, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    have hx_eq : (if _h : sec = 0 then (if _h : pdf_checked_find_trailer_key_typed buf dstart dend 4 < 0 then (-1 : Int)
        else pdf_checked_parse_indirect_ref_typed buf (pdf_checked_find_trailer_key_typed buf dstart dend 4) dend sz)
        else rn * 65536 + rg) = rpair := by
      simp only [rpair, root_pos, dite_eq_ite]
    have hrp' : ¬ ((if _h : sec = 0 then (if _h : pdf_checked_find_trailer_key_typed buf dstart dend 4 < 0 then (-1 : Int)
        else pdf_checked_parse_indirect_ref_typed buf (pdf_checked_find_trailer_key_typed buf dstart dend 4) dend sz)
        else rn * 65536 + rg) < 0) := by rw [hx_eq]; omega
    have hlk' : ¬ ((if _h : roff < 0 then
        pdf_checked_xref_lookup_loop_typed buf subs_start cur_lim
          (Int.fdiv (if _h : sec = 0 then (if _h : pdf_checked_find_trailer_key_typed buf dstart dend 4 < 0 then (-1 : Int)
            else pdf_checked_parse_indirect_ref_typed buf (pdf_checked_find_trailer_key_typed buf dstart dend 4) dend sz)
            else rn * 65536 + rg) 65536)
          (Int.fmod (if _h : sec = 0 then (if _h : pdf_checked_find_trailer_key_typed buf dstart dend 4 < 0 then (-1 : Int)
            else pdf_checked_parse_indirect_ref_typed buf (pdf_checked_find_trailer_key_typed buf dstart dend 4) dend sz)
            else rn * 65536 + rg) 65536) mo (by omega)
        else roff) = -7) := by
      simp only [dite_eq_ite] at hx_eq ⊢; rw [hx_eq]; exact hlk
    dsimp only [subs_start, tr_pos, dict_open, dstart, dend, sz_pos, sz] at hrp' hlk'
    simp only [hrp', hmo', hlk', hprev3, show ¬ ((-3 : Int) = -2) by decide, ↓reduceDIte]

/-- Theorem 10: Universal `/Root` object-header anchor (`<N> <G> obj`, file-relative `pos + roff`, zero leading whitespace skip) and missing/free `/Root` `-7` rejection. -/
theorem pdf_root_anchor_rc_neg7_universal (buf mt : List Int)
    (pos avail hdr_abs eof_abs flags primary_xref nsecs psize rn rg roff tot abs_off lim : Int) :
    (roff < 0 →
      pdf_checked_finish_chain_typed buf pos avail hdr_abs eof_abs flags primary_xref
        nsecs psize rn rg roff tot mt =
        pdf_checked_meta_fail_typed mt (-7)) ∧
    (0 ≤ roff →
      pdf_checked_check_obj_header_p_typed buf pos (pos + roff) eof_abs rn rg = false →
      pdf_checked_finish_chain_typed buf pos avail hdr_abs eof_abs flags primary_xref
        nsecs psize rn rg roff tot mt =
        pdf_checked_meta_fail_typed mt (-7)) ∧
    -- Zero leading whitespace skip: if `buf[abs_off]` is not an ASCII digit (e.g. space 32), `check-obj-header?` returns `false` for `want_n ≥ 0`.
    (0 ≤ rn →
      pdf_checked_digit_p_typed (pdf_checked_get_u8_typed buf abs_off) = false →
      pdf_checked_check_obj_header_p_typed buf pos abs_off lim rn rg = false) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hlt
    unfold pdf_checked_finish_chain_typed
    simp only [hlt, ↓reduceDIte]
  · intro hge hbad
    unfold pdf_checked_finish_chain_typed
    simp only [show ¬ (roff < 0) by omega, hbad, Bool.not_false, ↓reduceDIte]
  · intro hrn hnd
    have hloop0 : ∀ (cap : Int) (h : 0 ≤ cap),
        pdf_checked_count_digits_loop_typed buf abs_off lim 0 cap h = 0 := by
      intro cap h
      unfold pdf_checked_count_digits_loop_typed
      split
      · rfl
      · split
        · rfl
        · simp only [hnd, Bool.false_eq_true, ↓reduceDIte]
    have hcd0 : pdf_checked_count_digits_typed buf abs_off lim = 0 := by
      unfold pdf_checked_count_digits_typed; dsimp only
      by_cases h16 : lim - abs_off < 16 <;> simp only [h16, ↓reduceDIte] <;>
        (split <;> first | rfl | exact hloop0 _ _)
    unfold pdf_checked_check_obj_header_p_typed; dsimp only
    rw [hcd0]
    simp only [show (0 : Int) < 1 by omega, decide_true, Bool.true_or, ↓reduceDIte,
               show ¬ ((-1 : Int) = rn) by omega]

/-- Theorem 11: Universal `/Prev` incremental update chain rules (`FLAG-FORBID-INCREMENTAL`, duplicate `/Prev`, file-relative strictly decreasing acyclicity, `cur_limit = pos + cur_xref` single-pass bound, and `max-xref-sections` cap `-8`). -/
theorem pdf_prev_incremental_chain_rc_neg8_universal (buf mt : List Int)
    (pos avail hdr_abs eof_abs kw cur_lim flags mo ms primary_xref cur_xref sec psize rn rg roff tot : Int) :
    (pdf_checked_validate_chain_loop_typed buf pos avail hdr_abs eof_abs kw cur_lim flags mo ms
        primary_xref cur_xref sec psize rn rg roff tot 0 mt (by omega) =
      pdf_checked_meta_fail_typed mt (-8)) ∧
    -- Single-pass O(N) `/Prev` bound: when `validate-chain-step` returns continuation (`st = 0`), `validate-chain-loop` bounds the older section strictly by `cur_limit = pos + cur_xref`!
    (∀ (rem : Int) (hrem : 0 < rem),
      let m1 := pdf_checked_validate_chain_step_typed buf pos avail hdr_abs eof_abs kw cur_lim flags mo ms
                  primary_xref cur_xref sec psize rn rg roff tot mt
      pdf_checked_get_i64_typed m1 0 = 0 →
      pdf_checked_validate_chain_loop_typed buf pos avail hdr_abs eof_abs kw cur_lim flags mo ms
        primary_xref cur_xref sec psize rn rg roff tot rem mt (by omega) =
      pdf_checked_validate_chain_loop_typed buf pos avail hdr_abs eof_abs kw (pos + cur_xref) flags mo ms
        primary_xref (pdf_checked_get_i64_typed m1 1) (sec + 1) (pdf_checked_get_i64_typed m1 2)
        (pdf_checked_get_i64_typed m1 3) (pdf_checked_get_i64_typed m1 4)
        (pdf_checked_get_i64_typed m1 5) (pdf_checked_get_i64_typed m1 6) (rem - 1) m1 (by omega)) ∧
    (∀ (hss : 0 ≤ pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim)
       (hmo : 0 < mo),
     let subs_start := pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim
     let tr_pos := pdf_checked_scan_xref_subs_typed buf subs_start cur_lim (hdr_abs - pos + 9) cur_xref mo (mo - tot)
     0 ≤ tr_pos →
     let stats := pdf_checked_xref_stats_loop_typed buf subs_start cur_lim 0 0 mo (by omega)
     let max_end := Int.fdiv stats 1000001
     let dict_open := pdf_checked_skip_ws_typed buf (tr_pos + 7) cur_lim
     let dstart := dict_open + 2
     pdf_checked_match_b2_p_typed buf dict_open cur_lim 60 60 = true →
     let dend := pdf_checked_section_dict_end_typed buf dstart cur_lim sec kw
     0 ≤ dend →
     pdf_checked_find_trailer_key_typed buf dstart dend 5 = -1 →
     let sz_pos := pdf_checked_find_trailer_key_typed buf dstart dend 1
     0 ≤ sz_pos →
     let sz := pdf_checked_parse_direct_uint_typed buf (pdf_checked_skip_ws_comments_typed buf sz_pos dend) dend
     1 ≤ sz → sz ≤ mo → max_end ≤ sz → (sec ≤ 0 ∨ sz ≤ psize) →
     let root_pos := pdf_checked_find_trailer_key_typed buf dstart dend 4
     root_pos ≠ -2 → root_pos ≠ -3 →
     let prev_pos := pdf_checked_find_trailer_key_typed buf dstart dend 2
     0 ≤ prev_pos →
     pdf_checked_free_head_ok_p_typed buf subs_start tr_pos sz true = true →
     pdf_checked_find_trailer_key_typed buf dstart dend 3 ≠ -3 →
     (pdf_checked_flag_set_p_typed flags 2 = false ∨
      pdf_checked_find_trailer_key_typed buf dstart dend 3 < 0) →
     let rpair := if sec = 0 then
                    if root_pos < 0 then -1 else pdf_checked_parse_indirect_ref_typed buf root_pos dend sz
                  else rn * 65536 + rg
     0 ≤ rpair →
     let lk := if roff < 0 then
                 pdf_checked_xref_lookup_loop_typed buf subs_start cur_lim (Int.fdiv rpair 65536) (Int.fmod rpair 65536) mo (by omega)
               else roff
     lk ≠ -7 →
     let prev_off := pdf_checked_parse_direct_uint_typed buf (pdf_checked_skip_ws_comments_typed buf prev_pos dend) dend
     prev_off ≠ -2 →
     prev_off ≠ -3 →
     (pdf_checked_flag_set_p_typed flags 8 = true ∨
      prev_off < hdr_abs - pos + 9 ∨ cur_xref ≤ prev_off ∨ ms ≤ sec + 1) →
     pdf_checked_validate_chain_step_typed buf pos avail hdr_abs eof_abs kw cur_lim flags mo ms
       primary_xref cur_xref sec psize rn rg roff tot mt =
       pdf_checked_meta_fail_typed mt (-8)) ∧
    -- Duplicate /Prev has priority even when /Size is missing, malformed or too large.
    (∀ (hss : 0 ≤ pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim)
       (hmo : 0 < mo),
     let subs := pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim
     let tr := pdf_checked_scan_xref_subs_typed buf subs cur_lim (hdr_abs - pos + 9)
       cur_xref mo (mo - tot)
     0 ≤ tr →
     let op := pdf_checked_skip_ws_typed buf (tr + 7) cur_lim
     pdf_checked_match_b2_p_typed buf op cur_lim 60 60 = true →
     let dend := pdf_checked_section_dict_end_typed buf (op + 2) cur_lim sec kw
     0 ≤ dend →
     pdf_checked_find_trailer_key_typed buf (op + 2) dend 5 = -1 →
     pdf_checked_find_trailer_key_typed buf (op + 2) dend 2 = -3 →
     pdf_checked_validate_chain_step_typed buf pos avail hdr_abs eof_abs kw cur_lim flags mo ms
       primary_xref cur_xref sec psize rn rg roff tot mt = pdf_checked_meta_fail_typed mt (-8)) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  case refine_4 =>
    intro hss hmo subs tr htr op hop dend hdend hx hp
    have ht : ¬ (tr < 0) := by omega
    have hd : ¬ (dend < 0) := by omega
    dsimp only [subs, tr, op, dend] at ht hd hop hx hp
    unfold pdf_checked_validate_chain_step_typed
    simp only [show ¬ (pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim < 0) by omega,
      show ¬ (mo ≤ 0) by omega, ht, hop, hd, hx, hp,
      show ¬ ((-1 : Int) ≥ 0) by decide, show ¬ ((-1 : Int) = -3) by decide,
      show ¬ ((-1 : Int) = -2) by decide, decide_false, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
  · unfold pdf_checked_validate_chain_loop_typed
    simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
  · intro rem hrem m1 hst0
    conv => lhs; unfold pdf_checked_validate_chain_loop_typed
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
    have hst' : (!(decide (pdf_checked_get_i64_typed m1 0 = 0))) = false := by
      rw [hst0]; decide
    change (if _h : (!(decide (pdf_checked_get_i64_typed m1 0 = 0))) = true then m1 else _) = _
    rw [hst']; rfl
  · intro hss hmo subs_start tr_pos htr stats max_end dict_open dstart hdm dend hdend hxstm sz_pos hszp
      sz hsz1 hszm hme hchain root_pos hrn2 hrn3 prev_pos hprev hfree henc3 henc rpair hrp lk hlk prev_off hpn2 hpn3 hbad
    unfold pdf_checked_validate_chain_step_typed
    dsimp only
    let enc_pos := pdf_checked_find_trailer_key_typed buf dstart dend 3
    have hss' : ¬ (subs_start < 0) := by omega
    have hmo' : ¬ (mo ≤ 0) := by omega
    have htr' : ¬ (tr_pos < 0) := by omega
    have hdend' : ¬ (dend < 0) := by omega
    have hx1 : (decide (pdf_checked_find_trailer_key_typed buf dstart dend 5 ≥ 0) ||
                decide (pdf_checked_find_trailer_key_typed buf dstart dend 5 = -3)) = false := by
      rw [hxstm]; decide
    have hx2 : ¬ (pdf_checked_find_trailer_key_typed buf dstart dend 5 = -2) := by rw [hxstm]; omega
    have hszp' : ¬ (sz_pos < 0) := by omega
    have hsz_n2 : ¬ (sz = -2) := by omega
    have hprev' : decide (prev_pos ≥ 0) = true := by simp only [decide_eq_true_eq]; omega
    have hprev_n3 : ¬ (prev_pos = -3) := by omega
    have hchain_ok : (decide (sec > 0) && decide (sz > psize)) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    have hsz_ok : ((((((decide (sz_pos = -2) || decide (sz_pos = -3)) || decide (root_pos = -2)) ||
        decide (root_pos = -3)) || decide (sz < 1)) || decide (sz > mo)) ||
        decide (Int.fdiv stats 1000001 > sz)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have henc_ok : ((pdf_checked_flag_set_p_typed flags 2) &&
        (decide (enc_pos ≥ 0) || decide (enc_pos = -3))) = false := by
      rcases henc with hf2 | hne1
      · simp only [hf2, Bool.false_and]
      · simp only [show (decide (enc_pos ≥ 0) || decide (enc_pos = -3)) = false by
                     simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.and_false]
    have henc_n3 : ¬ (enc_pos = -3) := henc3
    have hrp' : ¬ (rpair < 0) := by omega
    have hlk' : ¬ (lk = -7) := hlk
    dsimp only [subs_start, tr_pos, stats, max_end, dict_open, dstart, dend, sz_pos, sz, root_pos,
      prev_pos, enc_pos, rpair, lk, prev_off] at hss' hmo' htr' hdend' hx1 hx2 hszp' hsz_n2 hprev' hprev_n3 hchain_ok hsz_ok henc_ok henc_n3 hrp' hlk' hdm
    simp only [hss', hmo', htr', hdm, hdend', hx1, hx2, hszp', hsz_n2, hprev', hprev_n3, hchain_ok, hsz_ok, Bool.not_true,
               Bool.and_false, Bool.false_and, henc_ok, Bool.false_eq_true, ↓reduceDIte]
    dsimp only [subs_start, tr_pos, dict_open, dstart, dend, sz_pos, sz] at hfree
    simp only [henc_n3, hfree, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    -- Invalid /Prev paths never use the continuation. Keep it opaque here;
    -- witness_xref_revisions checks its exact slots on the successful path.
    have hstep1 : ∀ (x e1 e2 e3 nextSize nextTotal primarySize : Int), ¬ (x < 0) →
        (if roff < 0 then
          pdf_checked_xref_lookup_loop_typed buf subs_start cur_lim (Int.fdiv x 65536) (Int.fmod x 65536) mo (by omega)
         else roff) ≠ -7 →
        e1 = -8 → e2 = -8 → e3 = -8 →
        (if _h : x < 0 then pdf_checked_meta_fail_typed mt (-6)
         else let lk0 := if _h : roff < 0 then
                pdf_checked_xref_lookup_loop_typed buf subs_start cur_lim (Int.fdiv x 65536) (Int.fmod x 65536) mo (by omega) else roff
              if _h : lk0 = -7 then pdf_checked_meta_fail_typed mt (-7)
              else if _h : prev_off = -2 then pdf_checked_meta_fail_typed mt (-5)
              else if _h : prev_off = -3 then pdf_checked_meta_fail_typed mt (-6)
              else if _h : pdf_checked_flag_set_p_typed flags 8 = true then pdf_checked_meta_fail_typed mt e1
              else if _h : (decide (prev_off < hdr_abs - pos + 9) || decide (prev_off ≥ cur_xref)) = true then pdf_checked_meta_fail_typed mt e2
              else if _h : sec + 1 ≥ ms then pdf_checked_meta_fail_typed mt e3
              else pdf_checked_meta_write_typed mt 0 prev_off nextSize
                     (Int.fdiv x 65536) (Int.fmod x 65536) (if _h : lk0 ≥ 0 then lk0 else roff)
                     nextTotal primarySize (-1) (-1)) = pdf_checked_meta_fail_typed mt (-8) := by
      intro x e1 e2 e3 nextSize nextTotal primarySize hx hlkx he1 he2 he3
      subst he1; subst he2; subst he3
      simp only [hx, hmo', hpn2, hpn3, ↓reduceDIte]
      have hlkx' : ¬ ((if _h : roff < 0 then
          pdf_checked_xref_lookup_loop_typed buf subs_start cur_lim (Int.fdiv x 65536) (Int.fmod x 65536) mo (by omega)
          else roff) = -7) := by
        simp only [dite_eq_ite]; exact hlkx
      simp only [hlkx', ↓reduceDIte]
      rcases hbad with hf8 | hlo | hhi | hcap
      · simp only [hf8, ↓reduceDIte]
      · by_cases hf8' : pdf_checked_flag_set_p_typed flags 8 = true
        · simp only [hf8', ↓reduceDIte]
        · simp only [show pdf_checked_flag_set_p_typed flags 8 = false from Bool.eq_false_iff.mpr hf8',
                     Bool.false_eq_true, show (decide (prev_off < hdr_abs - pos + 9) || decide (prev_off ≥ cur_xref)) = true by
                       simp only [Bool.or_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
      · by_cases hf8' : pdf_checked_flag_set_p_typed flags 8 = true
        · simp only [hf8', ↓reduceDIte]
        · simp only [show pdf_checked_flag_set_p_typed flags 8 = false from Bool.eq_false_iff.mpr hf8',
                     Bool.false_eq_true, show (decide (prev_off < hdr_abs - pos + 9) || decide (prev_off ≥ cur_xref)) = true by
                       simp only [Bool.or_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
      · by_cases hf8' : pdf_checked_flag_set_p_typed flags 8 = true
        · simp only [hf8', ↓reduceDIte]
        · by_cases hoob : (decide (prev_off < hdr_abs - pos + 9) || decide (prev_off ≥ cur_xref)) = true
          · simp only [show pdf_checked_flag_set_p_typed flags 8 = false from Bool.eq_false_iff.mpr hf8',
                       hoob, Bool.false_eq_true, ↓reduceDIte]
          · simp only [show pdf_checked_flag_set_p_typed flags 8 = false from Bool.eq_false_iff.mpr hf8',
                       show (decide (prev_off < hdr_abs - pos + 9) || decide (prev_off ≥ cur_xref)) = false from Bool.eq_false_iff.mpr hoob,
                       Bool.false_eq_true, show sec + 1 ≥ ms by omega, ↓reduceDIte]
    have hx_eq : (if _h : sec = 0 then (if _h : pdf_checked_find_trailer_key_typed buf dstart dend 4 < 0 then (-1 : Int)
        else pdf_checked_parse_indirect_ref_typed buf (pdf_checked_find_trailer_key_typed buf dstart dend 4) dend sz)
        else rn * 65536 + rg) = rpair := by
      simp only [rpair, root_pos, dite_eq_ite]
    refine hstep1
      (if _h : sec = 0 then (if _h : pdf_checked_find_trailer_key_typed buf dstart dend 4 < 0 then (-1 : Int)
        else pdf_checked_parse_indirect_ref_typed buf (pdf_checked_find_trailer_key_typed buf dstart dend 4) dend sz)
        else rn * 65536 + rg)
      _ _ _ _ _ _ ?_ ?_ ?_ ?_ ?_
    · rw [hx_eq]; omega
    · rw [hx_eq]; exact hlk
    all_goals omega

/-- Theorem 12: Universal `#HH` name hex-escape decoding (`#79 -> 'y'`, `#00` / invalid hex rejected), `/Encrypt` vs `/EncryptFoo` boundary, and `FLAG-FORBID-ENCRYPT` (`-9`) rejection. -/
theorem pdf_encrypt_policy_rc_neg9_universal (buf mt : List Int)
    (p lim pos avail hdr_abs eof_abs kw cur_lim flags mo ms primary_xref cur_xref sec psize rn rg roff tot : Int) :
    -- `#HH` hex-escape decoding: `#79` decodes to `'y'` (121), `#00` is rejected (`-1`), and invalid `#` is rejected (`-1`)!
    (p + 3 ≤ lim →
      pdf_checked_get_u8_typed buf p = 35 →
      pdf_checked_get_u8_typed buf (p + 1) = 55 →
      pdf_checked_get_u8_typed buf (p + 2) = 57 →
      pdf_checked_name_step_byte_typed buf p lim = 121 ∧
      pdf_checked_name_step_next_typed buf p = p + 3) ∧
    (p + 3 ≤ lim →
      pdf_checked_get_u8_typed buf p = 35 →
      pdf_checked_get_u8_typed buf (p + 1) = 48 →
      pdf_checked_get_u8_typed buf (p + 2) = 48 →
      pdf_checked_name_step_byte_typed buf p lim = -1) ∧
    -- Exact token boundary: `match-name-loop` at rem=0 returns `false` when next byte is non-separator (e.g. `/EncryptFoo`)!
    (p < lim →
      pdf_checked_pdf_sep_p_typed (pdf_checked_get_u8_typed buf p) = false →
      pdf_checked_match_name_loop_typed buf p lim 3 7 0 (by omega) = false) ∧
    (∀ (hss : 0 ≤ pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim)
       (hmo : 0 < mo),
     let subs_start := pdf_checked_xref_header_after_typed buf pos (pos + cur_xref) cur_lim
     let tr_pos := pdf_checked_scan_xref_subs_typed buf subs_start cur_lim (hdr_abs - pos + 9) cur_xref mo (mo - tot)
     0 ≤ tr_pos →
     let stats := pdf_checked_xref_stats_loop_typed buf subs_start cur_lim 0 0 mo (by omega)
     let max_end := Int.fdiv stats 1000001
     let dict_open := pdf_checked_skip_ws_typed buf (tr_pos + 7) cur_lim
     let dstart := dict_open + 2
     pdf_checked_match_b2_p_typed buf dict_open cur_lim 60 60 = true →
     let dend := pdf_checked_section_dict_end_typed buf dstart cur_lim sec kw
     0 ≤ dend →
     pdf_checked_find_trailer_key_typed buf dstart dend 5 = -1 →
     let sz_pos := pdf_checked_find_trailer_key_typed buf dstart dend 1
     0 ≤ sz_pos →
     let sz := pdf_checked_parse_direct_uint_typed buf (pdf_checked_skip_ws_comments_typed buf sz_pos dend) dend
     1 ≤ sz → sz ≤ mo → max_end ≤ sz → (sec ≤ 0 ∨ sz ≤ psize) →
     let root_pos := pdf_checked_find_trailer_key_typed buf dstart dend 4
     root_pos ≠ -2 → root_pos ≠ -3 →
     let prev_pos := pdf_checked_find_trailer_key_typed buf dstart dend 2
     prev_pos ≠ -3 →
     (sec ≠ 0 ∨ 0 ≤ prev_pos ∨ max_end = sz) →
     pdf_checked_flag_set_p_typed flags 2 = true →
     (0 ≤ pdf_checked_find_trailer_key_typed buf dstart dend 3 ∨
      pdf_checked_find_trailer_key_typed buf dstart dend 3 = -3) →
     pdf_checked_validate_chain_step_typed buf pos avail hdr_abs eof_abs kw cur_lim flags mo ms
       primary_xref cur_xref sec psize rn rg roff tot mt =
       pdf_checked_meta_fail_typed mt (-9)) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hlim h35 h55 h57
    constructor
    · unfold pdf_checked_name_step_byte_typed; dsimp only
      simp only [show ¬ (p ≥ lim) by omega, h35, show pdf_checked_pdf_sep_p_typed 35 = false by decide,
                 Bool.false_eq_true, show ¬ (lim - p < 3) by omega, h55, h57,
                 show pdf_checked_hex_val_typed 55 = 7 by decide,
                 show pdf_checked_hex_val_typed 57 = 9 by decide, ↓reduceDIte]; decide
    · unfold pdf_checked_name_step_next_typed; simp only [h35, ↓reduceDIte]
  · intro hlim h35 h48a h48b
    unfold pdf_checked_name_step_byte_typed; dsimp only
    simp only [show ¬ (p ≥ lim) by omega, h35, show pdf_checked_pdf_sep_p_typed 35 = false by decide,
               Bool.false_eq_true, show ¬ (lim - p < 3) by omega, h48a, h48b,
               show pdf_checked_hex_val_typed 48 = 0 by decide, ↓reduceDIte]; decide
  · intro hlt hnosep
    unfold pdf_checked_match_name_loop_typed pdf_checked_sep_at_or_end_p_typed
    simp only [show (0 : Int) ≤ 0 by omega, show ¬ (p ≥ lim) by omega, hnosep, ↓reduceDIte]
  · intro hss hmo subs_start tr_pos htr stats max_end dict_open dstart hdm dend hdend hxstm sz_pos hszp
      sz hsz1 hszm hme hchain root_pos hrn2 hrn3 prev_pos hpn3 hprim hf2 henc
    unfold pdf_checked_validate_chain_step_typed
    dsimp only
    let enc_pos := pdf_checked_find_trailer_key_typed buf dstart dend 3
    have hss' : ¬ (subs_start < 0) := by omega
    have hmo' : ¬ (mo ≤ 0) := by omega
    have htr' : ¬ (tr_pos < 0) := by omega
    have hdend' : ¬ (dend < 0) := by omega
    have hx1 : (decide (pdf_checked_find_trailer_key_typed buf dstart dend 5 ≥ 0) ||
                decide (pdf_checked_find_trailer_key_typed buf dstart dend 5 = -3)) = false := by
      rw [hxstm]; decide
    have hx2 : ¬ (pdf_checked_find_trailer_key_typed buf dstart dend 5 = -2) := by rw [hxstm]; omega
    have hszp' : ¬ (sz_pos < 0) := by omega
    have hsz_n2 : ¬ (sz = -2) := by omega
    have hchain_ok : (decide (sec > 0) && decide (sz > psize)) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    have hsz_ok : ((((((decide (sz_pos = -2) || decide (sz_pos = -3)) || decide (root_pos = -2)) ||
        decide (root_pos = -3)) || decide (sz < 1)) || decide (sz > mo)) ||
        decide (Int.fdiv stats 1000001 > sz)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hprim_ok : (((decide (sec = 0)) && (!(decide (prev_pos ≥ 0)))) &&
        (!(decide (Int.fdiv stats 1000001 = sz)))) = false := by
      simp only [Bool.and_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq]
      omega
    have henc_hit : ((pdf_checked_flag_set_p_typed flags 2) &&
        (decide (enc_pos ≥ 0) || decide (enc_pos = -3))) = true := by
      simp only [hf2, Bool.true_and, Bool.or_eq_true, decide_eq_true_eq]; omega
    dsimp only [subs_start, tr_pos, stats, max_end, dict_open, dstart, dend, sz_pos, sz, root_pos,
      prev_pos, enc_pos] at hss' hmo' htr' hdend' hx1 hx2 hszp' hsz_n2 hpn3 hchain_ok hsz_ok hprim_ok henc_hit hdm
    simp only [hss', hmo', htr', hdm, hdend', hx1, hx2, hszp', hsz_n2, hpn3, hchain_ok, hsz_ok, hprim_ok, henc_hit,
               Bool.false_eq_true, ↓reduceDIte]

private theorem match_name_id_first_byte (buf : List Int) (p e id : Int)
    (hlen : 0 < pdf_checked_name_target_len_typed id)
    (hm : pdf_checked_match_name_id_p_typed buf p e id = true) :
    pdf_checked_name_step_byte_typed buf p e = pdf_checked_name_target_byte_typed id 0 := by
  unfold pdf_checked_match_name_id_p_typed at hm
  simp only [show ¬ (pdf_checked_name_target_len_typed id ≤ 0) by omega, ↓reduceDIte] at hm
  unfold pdf_checked_match_name_loop_typed at hm
  simp only [show ¬ (pdf_checked_name_target_len_typed id ≤ 0) by omega, ↓reduceDIte] at hm
  by_cases heq : pdf_checked_name_step_byte_typed buf p e = pdf_checked_name_target_byte_typed id 0
  · exact heq
  · simp only [heq, ↓reduceDIte, Bool.false_eq_true] at hm

private theorem scan_name_prefix_end_loop_bounds_no_slash (k : Nat) :
    ∀ (buf : List Int) (p lim rem : Int) (hr : 0 ≤ rem),
      rem ≤ (k : Int) → p ≤ lim →
      let q := pdf_checked_scan_name_prefix_end_loop_typed buf p lim rem hr
      p ≤ q ∧ q ≤ lim ∧ (∀ j : Int, p ≤ j → j < q → pdf_checked_get_u8_typed buf j ≠ 47) := by
  induction k with
  | zero =>
    intro buf p lim rem hr hrem hle
    dsimp only; unfold pdf_checked_scan_name_prefix_end_loop_typed
    simp only [show rem ≤ 0 by omega, ↓reduceDIte]
    exact ⟨by omega, hle, fun _ _ _ => by omega⟩
  | succ m ih =>
    intro buf p lim rem hr hrem hle
    dsimp only; unfold pdf_checked_scan_name_prefix_end_loop_typed
    by_cases h0 : rem ≤ 0
    · simp only [h0, ↓reduceDIte]; exact ⟨by omega, hle, fun _ _ _ => by omega⟩
    · by_cases hge : p ≥ lim
      · simp only [h0, hge, ↓reduceDIte]; exact ⟨by omega, hle, fun _ _ _ => by omega⟩
      · by_cases hsep : pdf_checked_pdf_sep_p_typed (pdf_checked_get_u8_typed buf p) = true
        · simp only [h0, hge, hsep, ↓reduceDIte]; exact ⟨by omega, hle, fun _ _ _ => by omega⟩
        · have hsep_f : pdf_checked_pdf_sep_p_typed (pdf_checked_get_u8_typed buf p) = false :=
            Bool.eq_false_iff.mpr hsep
          have hne47 : pdf_checked_get_u8_typed buf p ≠ 47 := by
            intro h47; rw [h47] at hsep_f; exact absurd hsep_f (by decide)
          by_cases hneg : pdf_checked_name_step_byte_typed buf p lim < 0
          · simp only [h0, hge, hsep_f, Bool.false_eq_true, hneg, ↓reduceDIte]
            exact ⟨by omega, hle, fun _ _ _ => by omega⟩
          · simp only [h0, hge, hsep_f, Bool.false_eq_true, hneg, ↓reduceDIte]
            by_cases h35 : pdf_checked_get_u8_typed buf p = 35
            · have hns : pdf_checked_name_step_next_typed buf p = p + 3 := by
                unfold pdf_checked_name_step_next_typed; simp only [h35, ↓reduceDIte]
              have hsb := hneg
              unfold pdf_checked_name_step_byte_typed at hsb
              dsimp only at hsb
              simp only [hge, h35, show pdf_checked_pdf_sep_p_typed 35 = false by decide,
                         Bool.false_eq_true, ↓reduceDIte] at hsb
              have h3 : p + 3 ≤ lim := by
                by_cases hlt3 : lim - p < 3
                · simp only [hlt3, ↓reduceDIte] at hsb; omega
                · omega
              have h1ne : pdf_checked_get_u8_typed buf (p + 1) ≠ 47 := by
                intro h47
                simp only [show ¬ (lim - p < 3) by omega, ↓reduceDIte] at hsb
                rw [h47] at hsb
                simp only [show pdf_checked_hex_val_typed 47 = -1 by decide,
                           show decide ((-1 : Int) < 0) = true by decide,
                           Bool.true_or, ↓reduceDIte] at hsb
                omega
              have h2ne : pdf_checked_get_u8_typed buf (p + 2) ≠ 47 := by
                intro h47
                simp only [show ¬ (lim - p < 3) by omega, ↓reduceDIte] at hsb
                rw [h47] at hsb
                simp only [show pdf_checked_hex_val_typed 47 = -1 by decide,
                           show decide ((-1 : Int) < 0) = true by decide,
                           Bool.or_true, ↓reduceDIte] at hsb
                omega
              rw [hns]
              have hrec := ih buf (p + 3) lim (rem - 1) (by omega) (by omega) h3
              refine ⟨by omega, hrec.2.1, fun j hj1 hj2 => ?_⟩
              by_cases hj0 : j = p
              · subst hj0; exact hne47
              · by_cases hj1' : j = p + 1
                · subst hj1'; exact h1ne
                · by_cases hj2' : j = p + 2
                  · subst hj2'; exact h2ne
                  · exact hrec.2.2 j (by omega) hj2
            · have hns : pdf_checked_name_step_next_typed buf p = p + 1 := by
                unfold pdf_checked_name_step_next_typed; simp only [h35, ↓reduceDIte]
              rw [hns]
              have hrec := ih buf (p + 1) lim (rem - 1) (by omega) (by omega) (by omega)
              refine ⟨by omega, hrec.2.1, fun j hj1 hj2 => ?_⟩
              by_cases hj0 : j = p
              · subst hj0; exact hne47
              · exact hrec.2.2 j (by omega) hj2

private theorem scan_name_prefix_end_bounds_no_slash (buf : List Int) (p lim : Int) (hle : p ≤ lim) :
    let q := pdf_checked_scan_name_prefix_end_typed buf p lim
    p ≤ q ∧ q ≤ lim ∧ (∀ j : Int, p ≤ j → j < q → pdf_checked_get_u8_typed buf j ≠ 47) := by
  unfold pdf_checked_scan_name_prefix_end_typed; dsimp only
  by_cases h0 : lim - p ≤ 0
  · simp only [h0, ↓reduceDIte]; exact ⟨by omega, hle, fun _ _ _ => by omega⟩
  · simp only [h0, ↓reduceDIte]
    exact scan_name_prefix_end_loop_bounds_no_slash (lim - p).toNat buf p lim (lim - p)
      (by omega) (by omega) hle

private theorem scan_active_loop_detect_any_slash (d : Nat) :
    ∀ (buf : List Int) (p idx e : Int) (fa fu : Bool) (rem : Int) (hr : 0 ≤ rem),
      idx - p ≤ (d : Int) → p ≤ idx → idx < e → e - p ≤ rem →
      pdf_checked_get_u8_typed buf idx = 47 →
      let q := pdf_checked_scan_name_prefix_end_typed buf (idx + 1) e
      ((fa = true ∧ pdf_checked_active_name_at_p_typed buf (idx + 1) q = true) ∨
       (fu = true ∧ pdf_checked_match_name_id_p_typed buf (idx + 1) q 19 = true)) →
      pdf_checked_scan_active_loop_typed buf p e fa fu rem hr = true := by
  induction d with
  | zero =>
    intro buf p idx e fa fu rem hr hd hpi hie hrem h47 q hhit
    have hpeq : p = idx := by omega
    subst hpeq
    unfold pdf_checked_scan_active_loop_typed
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (p ≥ e) by omega, h47, ↓reduceDIte]
    dsimp only [q] at hhit
    rcases hhit with ⟨rfl, ha⟩ | ⟨rfl, hu⟩
    · simp only [ha, ↓reduceDIte]
    · by_cases hfa : (if _h : fa = true then pdf_checked_active_name_at_p_typed buf (p + 1)
          (pdf_checked_scan_name_prefix_end_typed buf (p + 1) e) else false) = true
      · simp only [hfa, ↓reduceDIte]
      · simp only [hfa, hu, Bool.false_eq_true, ↓reduceDIte]
  | succ m ih =>
    intro buf p idx e fa fu rem hr hd hpi hie hrem h47 q hhit
    by_cases hpeq : p = idx
    · subst hpeq
      unfold pdf_checked_scan_active_loop_typed
      simp only [show ¬ (rem ≤ 0) by omega, show ¬ (p ≥ e) by omega, h47, ↓reduceDIte]
      dsimp only [q] at hhit
      rcases hhit with ⟨rfl, ha⟩ | ⟨rfl, hu⟩
      · simp only [ha, ↓reduceDIte]
      · by_cases hfa : (if _h : fa = true then pdf_checked_active_name_at_p_typed buf (p + 1)
            (pdf_checked_scan_name_prefix_end_typed buf (p + 1) e) else false) = true
        · simp only [hfa, ↓reduceDIte]
        · simp only [hfa, hu, Bool.false_eq_true, ↓reduceDIte]
    · unfold pdf_checked_scan_active_loop_typed
      simp only [show ¬ (rem ≤ 0) by omega, show ¬ (p ≥ e) by omega, ↓reduceDIte]
      by_cases hp47 : pdf_checked_get_u8_typed buf p = 47
      · simp only [hp47, ↓reduceDIte]
        let q0 := pdf_checked_scan_name_prefix_end_typed buf (p + 1) e
        by_cases hhit0 : (if _h : (if _h : fa = true then pdf_checked_active_name_at_p_typed buf (p + 1) q0 else false) = true
            then true else if _h : fu = true then pdf_checked_match_name_id_p_typed buf (p + 1) q0 19 else false) = true
        · simp only [q0] at hhit0; simp only [hhit0, ↓reduceDIte]
        · have hhit0' : (if _h : (if _h : fa = true then pdf_checked_active_name_at_p_typed buf (p + 1) q0 else false) = true
              then true else if _h : fu = true then pdf_checked_match_name_id_p_typed buf (p + 1) q0 19 else false) = false :=
            Bool.eq_false_iff.mpr hhit0
          simp only [q0] at hhit0'
          simp only [hhit0', Bool.false_eq_true, ↓reduceDIte]
          have hqb := scan_name_prefix_end_bounds_no_slash buf (p + 1) e (by omega)
          have hqb1 : p + 1 ≤ q0 := hqb.1
          have hqle : q0 ≤ idx := by
            by_cases hle : q0 ≤ idx
            · exact hle
            · exact absurd h47 (hqb.2.2 idx (by omega) (by omega))
          let nxt := if _h : (if _h : q0 < e then !pdf_checked_pdf_sep_p_typed (pdf_checked_get_u8_typed buf q0) else false) = true
                     then q0 + 1 else q0
          have hnxt_ge : p + 1 ≤ nxt := by
            by_cases hc : (if _h : q0 < e then !pdf_checked_pdf_sep_p_typed (pdf_checked_get_u8_typed buf q0) else false) = true
            · simp only [nxt, hc, ↓reduceDIte]; omega
            · simp only [nxt, hc, ↓reduceDIte]; exact hqb1
          have hnxt_le : nxt ≤ idx := by
            by_cases hc : (if _h : q0 < e then !pdf_checked_pdf_sep_p_typed (pdf_checked_get_u8_typed buf q0) else false) = true
            · simp only [nxt, hc, ↓reduceDIte]
              by_cases hqlt : q0 < e
              · simp only [hqlt, ↓reduceDIte, Bool.not_eq_true'] at hc
                have hne : q0 ≠ idx := by
                  intro heq
                  rw [heq, h47] at hc
                  exact absurd hc (by decide)
                omega
              · simp only [hqlt, ↓reduceDIte, Bool.false_eq_true] at hc
            · simp only [nxt, hc, ↓reduceDIte]; exact hqle
          have hrec := ih buf nxt idx e fa fu (rem - 1) (by omega) (by omega) hnxt_le hie (by omega) h47 hhit
          simpa only [nxt, q0] using hrec
      · simp only [hp47, ↓reduceDIte]
        exact ih buf (p + 1) idx e fa fu (rem - 1) (by omega) (by omega) (by omega) hie (by omega) h47 hhit

/-- Theorem 13: Bidirectional active-content (`FLAG-FORBID-ACTIVE=4`) & `/URI` (`FLAG-FORBID-URI=16`) policy (`-10`): exact full-name-table fidelity for all 9 active tokens + `/URI`, bidirectional `active-name-at?` iff, end-to-end `#HH` escaped-name recognition (`/J#53`, `/#55RI`), delimiter boundaries (`/JSTest`, `/URITest`), unconditional whole-range active-scan completeness across arbitrary preceding bytes (`/`/`(`/ `<`/`%`/malformed `#`/Flate binary streams), and malformed-`#` handling (benign `/x#zz` advances to `q + 1` without false rejection while `/JS#zz` and `/x#/JS` still reject `-10`!). -/
theorem pdf_active_content_policy_rc_neg10_universal (buf mt : List Int)
    (p e pos avail hdr_abs eof_abs flags primary_xref nsecs psize rn rg roff tot : Int) :
    (0 ≤ roff →
      pdf_checked_check_obj_header_p_typed buf pos (pos + roff) eof_abs rn rg = true →
      (pdf_checked_flag_set_p_typed flags 4 = true ∨ pdf_checked_flag_set_p_typed flags 16 = true) →
      pdf_checked_scan_active_typed buf hdr_abs (pos + avail)
        (pdf_checked_flag_set_p_typed flags 4) (pdf_checked_flag_set_p_typed flags 16) = true →
      pdf_checked_finish_chain_typed buf pos avail hdr_abs eof_abs flags primary_xref
        nsecs psize rn rg roff tot mt =
        pdf_checked_meta_fail_typed mt (-10)) ∧
    -- Bidirectional `active-name-at?` iff across all 9 `FORBID-ACTIVE` tokens:
    (pdf_checked_active_name_at_p_typed buf p e = true ↔
      (pdf_checked_match_name_id_p_typed buf p e 10 = true ∨
       pdf_checked_match_name_id_p_typed buf p e 11 = true ∨
       pdf_checked_match_name_id_p_typed buf p e 12 = true ∨
       pdf_checked_match_name_id_p_typed buf p e 13 = true ∨
       pdf_checked_match_name_id_p_typed buf p e 14 = true ∨
       pdf_checked_match_name_id_p_typed buf p e 15 = true ∨
       pdf_checked_match_name_id_p_typed buf p e 16 = true ∨
       pdf_checked_match_name_id_p_typed buf p e 17 = true ∨
       pdf_checked_match_name_id_p_typed buf p e 18 = true)) ∧
    -- Exact full-name-table fidelity for all 9 `FORBID-ACTIVE` names (10..18) + `/URI` (19):
    (pdf_checked_name_target_len_typed 10 = 10 ∧
     (List.range 10).map (fun (i : Nat) => pdf_checked_name_target_byte_typed 10 (i : Int)) = [74, 97, 118, 97, 83, 99, 114, 105, 112, 116] ∧
     pdf_checked_name_target_len_typed 11 = 2 ∧
     (List.range 2).map (fun (i : Nat) => pdf_checked_name_target_byte_typed 11 (i : Int)) = [74, 83] ∧
     pdf_checked_name_target_len_typed 12 = 6 ∧
     (List.range 6).map (fun (i : Nat) => pdf_checked_name_target_byte_typed 12 (i : Int)) = [76, 97, 117, 110, 99, 104] ∧
     pdf_checked_name_target_len_typed 13 = 10 ∧
     (List.range 10).map (fun (i : Nat) => pdf_checked_name_target_byte_typed 13 (i : Int)) = [79, 112, 101, 110, 65, 99, 116, 105, 111, 110] ∧
     pdf_checked_name_target_len_typed 14 = 2 ∧
     (List.range 2).map (fun (i : Nat) => pdf_checked_name_target_byte_typed 14 (i : Int)) = [65, 65] ∧
     pdf_checked_name_target_len_typed 15 = 10 ∧
     (List.range 10).map (fun (i : Nat) => pdf_checked_name_target_byte_typed 15 (i : Int)) = [83, 117, 98, 109, 105, 116, 70, 111, 114, 109] ∧
     pdf_checked_name_target_len_typed 16 = 10 ∧
     (List.range 10).map (fun (i : Nat) => pdf_checked_name_target_byte_typed 16 (i : Int)) = [73, 109, 112, 111, 114, 116, 68, 97, 116, 97] ∧
     pdf_checked_name_target_len_typed 17 = 9 ∧
     (List.range 9).map (fun (i : Nat) => pdf_checked_name_target_byte_typed 17 (i : Int)) = [82, 105, 99, 104, 77, 101, 100, 105, 97] ∧
     pdf_checked_name_target_len_typed 18 = 12 ∧
     (List.range 12).map (fun (i : Nat) => pdf_checked_name_target_byte_typed 18 (i : Int)) = [69, 109, 98, 101, 100, 100, 101, 100, 70, 105, 108, 101] ∧
     pdf_checked_name_target_len_typed 19 = 3 ∧
     (List.range 3).map (fun (i : Nat) => pdf_checked_name_target_byte_typed 19 (i : Int)) = [85, 82, 73]) ∧
    -- End-to-end `#HH` escaped-name recognition: `/J#53` -> `active-name-at? = true`, `/#55RI` -> `match-name-id? 19 = true`:
    (p + 4 ≤ e →
      pdf_checked_get_u8_typed buf p = 74 →
      pdf_checked_get_u8_typed buf (p + 1) = 35 →
      pdf_checked_get_u8_typed buf (p + 2) = 53 →
      pdf_checked_get_u8_typed buf (p + 3) = 51 →
      pdf_checked_sep_at_or_end_p_typed buf (p + 4) e = true →
      pdf_checked_active_name_at_p_typed buf p e = true) ∧
    (p + 5 ≤ e →
      pdf_checked_get_u8_typed buf p = 35 →
      pdf_checked_get_u8_typed buf (p + 1) = 53 →
      pdf_checked_get_u8_typed buf (p + 2) = 53 →
      pdf_checked_get_u8_typed buf (p + 3) = 82 →
      pdf_checked_get_u8_typed buf (p + 4) = 73 →
      pdf_checked_sep_at_or_end_p_typed buf (p + 5) e = true →
      pdf_checked_match_name_id_p_typed buf p e 19 = true) ∧
    -- Delimiter boundaries: `/JSTest` is NOT flagged and `/URITest` is NOT flagged!
    (p + 2 < e → pdf_checked_get_u8_typed buf p = 74 →
      pdf_checked_get_u8_typed buf (p + 1) = 83 →
      pdf_checked_pdf_sep_p_typed (pdf_checked_get_u8_typed buf (p + 2)) = false →
      pdf_checked_active_name_at_p_typed buf p e = false) ∧
    (p + 3 < e → pdf_checked_get_u8_typed buf p = 85 →
      pdf_checked_get_u8_typed buf (p + 1) = 82 →
      pdf_checked_get_u8_typed buf (p + 2) = 73 →
      pdf_checked_pdf_sep_p_typed (pdf_checked_get_u8_typed buf (p + 3)) = false →
      pdf_checked_match_name_id_p_typed buf p e 19 = false) ∧
    -- Unconditional whole-range active-scan completeness (ZERO slash-free-prefix restriction): ANY forbidden `/` token at ANY `idx ∈ [p, e)` is detected by `scan-active` regardless of preceding `/`, `(`, `<`, `%`, malformed `#`, or Flate stream bytes!
    (∀ (idx : Int) (fa fu : Bool),
      p ≤ idx → idx < e →
      pdf_checked_get_u8_typed buf idx = 47 →
      let q := pdf_checked_scan_name_prefix_end_typed buf (idx + 1) e
      ((fa = true ∧ pdf_checked_active_name_at_p_typed buf (idx + 1) q = true) ∨
       (fu = true ∧ pdf_checked_match_name_id_p_typed buf (idx + 1) q 19 = true)) →
      pdf_checked_scan_active_typed buf p e fa fu = true) ∧
    -- Malformed `#` universal contract: (a) `/JS` followed by malformed `#` (e.g. `/JS#zz` or `/JS#00`) still yields `scan-active = true` (`-10`); (b) benign `/x#` (non-active prefix before malformed `#`) does NOT reject on `#` and instead advances `scan-active-loop` directly to `p + 3` (`bad_pos + 1`)!
    (p + 4 ≤ e →
      pdf_checked_get_u8_typed buf p = 47 →
      pdf_checked_get_u8_typed buf (p + 1) = 74 →
      pdf_checked_get_u8_typed buf (p + 2) = 83 →
      pdf_checked_get_u8_typed buf (p + 3) = 35 →
      pdf_checked_name_step_byte_typed buf (p + 3) e < 0 →
      pdf_checked_scan_active_typed buf p e true false = true) ∧
    (∀ (fa fu : Bool) (rem : Int) (hr : 0 ≤ rem) (hrem : 0 < rem),
      p + 3 ≤ e →
      pdf_checked_get_u8_typed buf p = 47 →
      pdf_checked_get_u8_typed buf (p + 1) = 120 →
      pdf_checked_get_u8_typed buf (p + 2) = 35 →
      pdf_checked_name_step_byte_typed buf (p + 2) e < 0 →
      pdf_checked_scan_active_loop_typed buf p e fa fu rem hr =
        pdf_checked_scan_active_loop_typed buf (p + 3) e fa fu (rem - 1) (by omega)) ∧
    -- Every non-slash byte, including an unmatched opening parenthesis, advances one byte.
    (∀ (fa fu : Bool) (rem : Int) (hr : 0 < rem), p < e → pdf_checked_get_u8_typed buf p ≠ 47 →
      pdf_checked_scan_active_loop_typed buf p e fa fu rem (by omega) =
      pdf_checked_scan_active_loop_typed buf (p + 1) e fa fu (rem - 1) (by omega)) := by
  refine ⟨?_, ?_, by decide, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hge hobj hfl hact
    unfold pdf_checked_finish_chain_typed
    have hfl' : (pdf_checked_flag_set_p_typed flags 4 || pdf_checked_flag_set_p_typed flags 16) = true := by
      rcases hfl with h4 | h16
      · simp only [h4, Bool.true_or]
      · simp only [h16, Bool.or_true]
    simp only [show ¬ (roff < 0) by omega, hobj, Bool.not_true, Bool.false_eq_true, hfl', hact,
               Bool.true_and, ↓reduceDIte]
  · constructor
    · intro h
      unfold pdf_checked_active_name_at_p_typed at h
      dsimp only at h
      split at h
      · by_cases h10 : pdf_checked_match_name_id_p_typed buf p e 10 = true
        · exact Or.inl h10
        · simp only [h10, ↓reduceDIte] at h; exact Or.inr (Or.inl h)
      · split at h; · exact Or.inr (Or.inr (Or.inl h))
        split at h; · exact Or.inr (Or.inr (Or.inr (Or.inl h)))
        split at h; · exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inl h))))
        split at h; · exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl h)))))
        split at h; · exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl h))))))
        split at h; · exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl h)))))))
        split at h; · exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr h)))))))
        contradiction
    · intro hm
      unfold pdf_checked_active_name_at_p_typed; dsimp only
      rcases hm with h | h | h | h | h | h | h | h | h
      · have hb := match_name_id_first_byte buf p e 10 (by decide) h
        rw [show pdf_checked_name_target_byte_typed 10 0 = 74 by decide] at hb
        rw [hb]; simp only [h, ↓reduceDIte]
      · have hb := match_name_id_first_byte buf p e 11 (by decide) h
        rw [show pdf_checked_name_target_byte_typed 11 0 = 74 by decide] at hb
        rw [hb]
        by_cases h10 : pdf_checked_match_name_id_p_typed buf p e 10 = true
        · simp only [h10, ↓reduceDIte]
        · simp only [h10, h, Bool.false_eq_true, ↓reduceDIte]
      · have hb := match_name_id_first_byte buf p e 12 (by decide) h
        rw [show pdf_checked_name_target_byte_typed 12 0 = 76 by decide] at hb
        rw [hb]; simp only [show ¬ ((76 : Int) = 74) by omega, h, ↓reduceDIte]
      · have hb := match_name_id_first_byte buf p e 13 (by decide) h
        rw [show pdf_checked_name_target_byte_typed 13 0 = 79 by decide] at hb
        rw [hb]; simp only [show ¬ ((79 : Int) = 74) by omega, show ¬ ((79 : Int) = 76) by omega, h, ↓reduceDIte]
      · have hb := match_name_id_first_byte buf p e 14 (by decide) h
        rw [show pdf_checked_name_target_byte_typed 14 0 = 65 by decide] at hb
        rw [hb]; simp only [show ¬ ((65 : Int) = 74) by omega, show ¬ ((65 : Int) = 76) by omega,
          show ¬ ((65 : Int) = 79) by omega, h, ↓reduceDIte]
      · have hb := match_name_id_first_byte buf p e 15 (by decide) h
        rw [show pdf_checked_name_target_byte_typed 15 0 = 83 by decide] at hb
        rw [hb]; simp only [show ¬ ((83 : Int) = 74) by omega, show ¬ ((83 : Int) = 76) by omega,
          show ¬ ((83 : Int) = 79) by omega, show ¬ ((83 : Int) = 65) by omega, h, ↓reduceDIte]
      · have hb := match_name_id_first_byte buf p e 16 (by decide) h
        rw [show pdf_checked_name_target_byte_typed 16 0 = 73 by decide] at hb
        rw [hb]; simp only [show ¬ ((73 : Int) = 74) by omega, show ¬ ((73 : Int) = 76) by omega,
          show ¬ ((73 : Int) = 79) by omega, show ¬ ((73 : Int) = 65) by omega,
          show ¬ ((73 : Int) = 83) by omega, h, ↓reduceDIte]
      · have hb := match_name_id_first_byte buf p e 17 (by decide) h
        rw [show pdf_checked_name_target_byte_typed 17 0 = 82 by decide] at hb
        rw [hb]; simp only [show ¬ ((82 : Int) = 74) by omega, show ¬ ((82 : Int) = 76) by omega,
          show ¬ ((82 : Int) = 79) by omega, show ¬ ((82 : Int) = 65) by omega,
          show ¬ ((82 : Int) = 83) by omega, show ¬ ((82 : Int) = 73) by omega, h, ↓reduceDIte]
      · have hb := match_name_id_first_byte buf p e 18 (by decide) h
        rw [show pdf_checked_name_target_byte_typed 18 0 = 69 by decide] at hb
        rw [hb]; simp only [show ¬ ((69 : Int) = 74) by omega, show ¬ ((69 : Int) = 76) by omega,
          show ¬ ((69 : Int) = 79) by omega, show ¬ ((69 : Int) = 65) by omega,
          show ¬ ((69 : Int) = 83) by omega, show ¬ ((69 : Int) = 73) by omega,
          show ¬ ((69 : Int) = 82) by omega, h, ↓reduceDIte]
  · intro hle h0 h1 h2 h3 hsep
    have hs0 : pdf_checked_name_step_byte_typed buf p e = 74 := by
      unfold pdf_checked_name_step_byte_typed; simp only [show ¬ (p ≥ e) by omega, h0, show pdf_checked_pdf_sep_p_typed 74 = false by decide, show ¬ ((74 : Int) = 35) by omega, Bool.false_eq_true, ↓reduceDIte]
    have hn0 : pdf_checked_name_step_next_typed buf p = p + 1 := by
      unfold pdf_checked_name_step_next_typed; simp only [h0, show ¬ ((74 : Int) = 35) by omega, ↓reduceDIte]
    have hs1 : pdf_checked_name_step_byte_typed buf (p + 1) e = 83 := by
      unfold pdf_checked_name_step_byte_typed; dsimp only
      simp only [show ¬ (p + 1 ≥ e) by omega, h1, show pdf_checked_pdf_sep_p_typed 35 = false by decide,
                 Bool.false_eq_true, show ¬ (e - (p + 1) < 3) by omega,
                 show p + 1 + 1 = p + 2 by omega, show p + 1 + 2 = p + 3 by omega, h2, h3,
                 show pdf_checked_hex_val_typed 53 = 5 by decide, show pdf_checked_hex_val_typed 51 = 3 by decide, ↓reduceDIte]; decide
    have hn1 : pdf_checked_name_step_next_typed buf (p + 1) = p + 4 := by
      unfold pdf_checked_name_step_next_typed; simp only [h1, ↓reduceDIte]; omega
    have hm11 : pdf_checked_match_name_id_p_typed buf p e 11 = true := by
      unfold pdf_checked_match_name_id_p_typed
      simp only [show pdf_checked_name_target_len_typed 11 = 2 by decide, show ¬ ((2 : Int) ≤ 0) by omega, ↓reduceDIte]
      unfold pdf_checked_match_name_loop_typed
      simp only [show ¬ ((2 : Int) ≤ 0) by omega, hs0, show pdf_checked_name_target_byte_typed 11 0 = 74 by decide, hn0, ↓reduceDIte]
      unfold pdf_checked_match_name_loop_typed
      simp only [show ¬ ((2 : Int) - 1 ≤ 0) by omega, hs1, show pdf_checked_name_target_byte_typed 11 (0 + 1) = 83 by decide, hn1, ↓reduceDIte]
      unfold pdf_checked_match_name_loop_typed
      simp only [show ((2 : Int) - 1 - 1) ≤ 0 by omega, hsep, ↓reduceDIte]
    unfold pdf_checked_active_name_at_p_typed; dsimp only
    rw [hs0]
    by_cases h10 : pdf_checked_match_name_id_p_typed buf p e 10 = true
    · simp only [h10, ↓reduceDIte]
    · simp only [h10, hm11, Bool.false_eq_true, ↓reduceDIte]
  · intro hle h0 h1 h2 h3 h4 hsep
    have hs0 : pdf_checked_name_step_byte_typed buf p e = 85 := by
      unfold pdf_checked_name_step_byte_typed; dsimp only
      simp only [show ¬ (p ≥ e) by omega, h0, show pdf_checked_pdf_sep_p_typed 35 = false by decide,
                 Bool.false_eq_true, show ¬ (e - p < 3) by omega, h1, h2,
                 show pdf_checked_hex_val_typed 53 = 5 by decide, ↓reduceDIte]; decide
    have hn0 : pdf_checked_name_step_next_typed buf p = p + 3 := by
      unfold pdf_checked_name_step_next_typed; simp only [h0, ↓reduceDIte]
    have hs1 : pdf_checked_name_step_byte_typed buf (p + 3) e = 82 := by
      unfold pdf_checked_name_step_byte_typed; simp only [show ¬ (p + 3 ≥ e) by omega, h3, show pdf_checked_pdf_sep_p_typed 82 = false by decide, show ¬ ((82 : Int) = 35) by omega, Bool.false_eq_true, ↓reduceDIte]
    have hn1 : pdf_checked_name_step_next_typed buf (p + 3) = p + 4 := by
      unfold pdf_checked_name_step_next_typed; simp only [h3, show ¬ ((82 : Int) = 35) by omega, ↓reduceDIte]; omega
    have hs2 : pdf_checked_name_step_byte_typed buf (p + 4) e = 73 := by
      unfold pdf_checked_name_step_byte_typed; simp only [show ¬ (p + 4 ≥ e) by omega, h4, show pdf_checked_pdf_sep_p_typed 73 = false by decide, show ¬ ((73 : Int) = 35) by omega, Bool.false_eq_true, ↓reduceDIte]
    have hn2 : pdf_checked_name_step_next_typed buf (p + 4) = p + 5 := by
      unfold pdf_checked_name_step_next_typed; simp only [h4, show ¬ ((73 : Int) = 35) by omega, ↓reduceDIte]; omega
    unfold pdf_checked_match_name_id_p_typed
    simp only [show pdf_checked_name_target_len_typed 19 = 3 by decide, show ¬ ((3 : Int) ≤ 0) by omega, ↓reduceDIte]
    unfold pdf_checked_match_name_loop_typed
    simp only [show ¬ ((3 : Int) ≤ 0) by omega, hs0, show pdf_checked_name_target_byte_typed 19 0 = 85 by decide, hn0, ↓reduceDIte]
    unfold pdf_checked_match_name_loop_typed
    simp only [show ¬ ((3 : Int) - 1 ≤ 0) by omega, hs1, show pdf_checked_name_target_byte_typed 19 (0 + 1) = 82 by decide, hn1, ↓reduceDIte]
    unfold pdf_checked_match_name_loop_typed
    simp only [show ¬ ((3 : Int) - 1 - 1 ≤ 0) by omega, hs2, show pdf_checked_name_target_byte_typed 19 (0 + 1 + 1) = 73 by decide, hn2, ↓reduceDIte]
    unfold pdf_checked_match_name_loop_typed
    simp only [show ((3 : Int) - 1 - 1 - 1) ≤ 0 by omega, hsep, ↓reduceDIte]
  · intro hlt hb0 hb1 hnosep
    have hs0 : pdf_checked_name_step_byte_typed buf p e = 74 := by
      unfold pdf_checked_name_step_byte_typed; simp only [show ¬ (p ≥ e) by omega, hb0, show pdf_checked_pdf_sep_p_typed 74 = false by decide, show ¬ ((74 : Int) = 35) by omega, Bool.false_eq_true, ↓reduceDIte]
    have hn0 : pdf_checked_name_step_next_typed buf p = p + 1 := by
      unfold pdf_checked_name_step_next_typed; simp only [hb0, show ¬ ((74 : Int) = 35) by omega, ↓reduceDIte]
    have hs1 : pdf_checked_name_step_byte_typed buf (p + 1) e = 83 := by
      unfold pdf_checked_name_step_byte_typed; simp only [show ¬ (p + 1 ≥ e) by omega, hb1, show pdf_checked_pdf_sep_p_typed 83 = false by decide, show ¬ ((83 : Int) = 35) by omega, Bool.false_eq_true, ↓reduceDIte]
    have hn1 : pdf_checked_name_step_next_typed buf (p + 1) = p + 2 := by
      unfold pdf_checked_name_step_next_typed; simp only [hb1, show ¬ ((83 : Int) = 35) by omega, ↓reduceDIte]; omega
    have hm10 : pdf_checked_match_name_id_p_typed buf p e 10 = false := by
      unfold pdf_checked_match_name_id_p_typed
      simp only [show pdf_checked_name_target_len_typed 10 = 10 by decide, show ¬ ((10 : Int) ≤ 0) by omega, ↓reduceDIte]
      unfold pdf_checked_match_name_loop_typed
      simp only [show ¬ ((10 : Int) ≤ 0) by omega, hs0, show pdf_checked_name_target_byte_typed 10 0 = 74 by decide, hn0, ↓reduceDIte]
      unfold pdf_checked_match_name_loop_typed
      simp only [show ¬ ((10 : Int) - 1 ≤ 0) by omega, hs1, show pdf_checked_name_target_byte_typed 10 (0 + 1) = 97 by decide, show ¬ ((83 : Int) = 97) by omega, ↓reduceDIte]
    have hm11 : pdf_checked_match_name_id_p_typed buf p e 11 = false := by
      unfold pdf_checked_match_name_id_p_typed
      simp only [show pdf_checked_name_target_len_typed 11 = 2 by decide, show ¬ ((2 : Int) ≤ 0) by omega, ↓reduceDIte]
      unfold pdf_checked_match_name_loop_typed
      simp only [show ¬ ((2 : Int) ≤ 0) by omega, hs0, show pdf_checked_name_target_byte_typed 11 0 = 74 by decide, hn0, ↓reduceDIte]
      unfold pdf_checked_match_name_loop_typed
      simp only [show ¬ ((2 : Int) - 1 ≤ 0) by omega, hs1, show pdf_checked_name_target_byte_typed 11 (0 + 1) = 83 by decide, hn1, ↓reduceDIte]
      unfold pdf_checked_match_name_loop_typed pdf_checked_sep_at_or_end_p_typed
      simp only [show ((2 : Int) - 1 - 1) ≤ 0 by omega, show ¬ (p + 2 ≥ e) by omega, hnosep, ↓reduceDIte]
    unfold pdf_checked_active_name_at_p_typed
    simp only [hs0, show (74 : Int) = 74 by rfl, hm10, hm11, Bool.false_eq_true, ↓reduceDIte]
  · intro hlt hb0 hb1 hb2 hnosep
    have hs0 : pdf_checked_name_step_byte_typed buf p e = 85 := by
      unfold pdf_checked_name_step_byte_typed; simp only [show ¬ (p ≥ e) by omega, hb0, show pdf_checked_pdf_sep_p_typed 85 = false by decide, show ¬ ((85 : Int) = 35) by omega, Bool.false_eq_true, ↓reduceDIte]
    have hn0 : pdf_checked_name_step_next_typed buf p = p + 1 := by
      unfold pdf_checked_name_step_next_typed; simp only [hb0, show ¬ ((85 : Int) = 35) by omega, ↓reduceDIte]
    have hs1 : pdf_checked_name_step_byte_typed buf (p + 1) e = 82 := by
      unfold pdf_checked_name_step_byte_typed; simp only [show ¬ (p + 1 ≥ e) by omega, hb1, show pdf_checked_pdf_sep_p_typed 82 = false by decide, show ¬ ((82 : Int) = 35) by omega, Bool.false_eq_true, ↓reduceDIte]
    have hn1 : pdf_checked_name_step_next_typed buf (p + 1) = p + 2 := by
      unfold pdf_checked_name_step_next_typed; simp only [hb1, show ¬ ((82 : Int) = 35) by omega, ↓reduceDIte]; omega
    have hs2 : pdf_checked_name_step_byte_typed buf (p + 2) e = 73 := by
      unfold pdf_checked_name_step_byte_typed; simp only [show ¬ (p + 2 ≥ e) by omega, hb2, show pdf_checked_pdf_sep_p_typed 73 = false by decide, show ¬ ((73 : Int) = 35) by omega, Bool.false_eq_true, ↓reduceDIte]
    have hn2 : pdf_checked_name_step_next_typed buf (p + 2) = p + 3 := by
      unfold pdf_checked_name_step_next_typed; simp only [hb2, show ¬ ((73 : Int) = 35) by omega, ↓reduceDIte]; omega
    unfold pdf_checked_match_name_id_p_typed
    simp only [show pdf_checked_name_target_len_typed 19 = 3 by decide, show ¬ ((3 : Int) ≤ 0) by omega, ↓reduceDIte]
    unfold pdf_checked_match_name_loop_typed
    simp only [show ¬ ((3 : Int) ≤ 0) by omega, hs0, show pdf_checked_name_target_byte_typed 19 0 = 85 by decide, hn0, ↓reduceDIte]
    unfold pdf_checked_match_name_loop_typed
    simp only [show ¬ ((3 : Int) - 1 ≤ 0) by omega, hs1, show pdf_checked_name_target_byte_typed 19 (0 + 1) = 82 by decide, hn1, ↓reduceDIte]
    unfold pdf_checked_match_name_loop_typed
    simp only [show ¬ ((3 : Int) - 1 - 1 ≤ 0) by omega, hs2, show pdf_checked_name_target_byte_typed 19 (0 + 1 + 1) = 73 by decide, hn2, ↓reduceDIte]
    unfold pdf_checked_match_name_loop_typed pdf_checked_sep_at_or_end_p_typed
    simp only [show ((3 : Int) - 1 - 1 - 1) ≤ 0 by omega, show ¬ (p + 3 ≥ e) by omega, hnosep, ↓reduceDIte]
  · intro idx fa fu hpi hie h47 q hhit
    unfold pdf_checked_scan_active_typed
    simp only [show ¬ (p ≥ e) by omega, ↓reduceDIte]
    exact scan_active_loop_detect_any_slash (idx - p).toNat buf p idx e fa fu (e - p) (by omega)
      (by omega) hpi hie (by omega) h47 hhit
  · intro hle h47 h74 h83 h35 hbad
    have hq : pdf_checked_scan_name_prefix_end_typed buf (p + 1) e = p + 3 := by
      unfold pdf_checked_scan_name_prefix_end_typed; dsimp only
      simp only [show ¬ (e - (p + 1) ≤ 0) by omega, ↓reduceDIte]
      unfold pdf_checked_scan_name_prefix_end_loop_typed
      have hs1 : pdf_checked_name_step_byte_typed buf (p + 1) e = 74 := by
        unfold pdf_checked_name_step_byte_typed
        simp only [show ¬ (p + 1 ≥ e) by omega, h74, show pdf_checked_pdf_sep_p_typed 74 = false by decide,
                   show ¬ ((74 : Int) = 35) by omega, Bool.false_eq_true, ↓reduceDIte]
      have hn1 : pdf_checked_name_step_next_typed buf (p + 1) = p + 2 := by
        unfold pdf_checked_name_step_next_typed; simp only [h74, show ¬ ((74 : Int) = 35) by omega, ↓reduceDIte]; omega
      simp only [show ¬ (e - (p + 1) ≤ 0) by omega, show ¬ (p + 1 ≥ e) by omega, h74,
                 show pdf_checked_pdf_sep_p_typed 74 = false by decide, Bool.false_eq_true,
                 hs1, show ¬ ((74 : Int) < 0) by omega, hn1, ↓reduceDIte]
      unfold pdf_checked_scan_name_prefix_end_loop_typed
      have hs2 : pdf_checked_name_step_byte_typed buf (p + 2) e = 83 := by
        unfold pdf_checked_name_step_byte_typed
        simp only [show ¬ (p + 2 ≥ e) by omega, h83, show pdf_checked_pdf_sep_p_typed 83 = false by decide,
                   show ¬ ((83 : Int) = 35) by omega, Bool.false_eq_true, ↓reduceDIte]
      have hn2 : pdf_checked_name_step_next_typed buf (p + 2) = p + 3 := by
        unfold pdf_checked_name_step_next_typed; simp only [h83, show ¬ ((83 : Int) = 35) by omega, ↓reduceDIte]; omega
      simp only [show ¬ (e - (p + 1) - 1 ≤ 0) by omega, show ¬ (p + 2 ≥ e) by omega, h83,
                 show pdf_checked_pdf_sep_p_typed 83 = false by decide, Bool.false_eq_true,
                 hs2, show ¬ ((83 : Int) < 0) by omega, hn2, ↓reduceDIte]
      unfold pdf_checked_scan_name_prefix_end_loop_typed
      simp only [show ¬ (e - (p + 1) - 1 - 1 ≤ 0) by omega, show ¬ (p + 3 ≥ e) by omega, h35,
                 show pdf_checked_pdf_sep_p_typed 35 = false by decide, Bool.false_eq_true,
                 hbad, ↓reduceDIte]
    have hact : pdf_checked_active_name_at_p_typed buf (p + 1) (p + 3) = true := by
      have hs1 : pdf_checked_name_step_byte_typed buf (p + 1) (p + 3) = 74 := by
        unfold pdf_checked_name_step_byte_typed
        simp only [show ¬ (p + 1 ≥ p + 3) by omega, h74, show pdf_checked_pdf_sep_p_typed 74 = false by decide,
                   show ¬ ((74 : Int) = 35) by omega, Bool.false_eq_true, ↓reduceDIte]
      have hn1 : pdf_checked_name_step_next_typed buf (p + 1) = p + 2 := by
        unfold pdf_checked_name_step_next_typed; simp only [h74, show ¬ ((74 : Int) = 35) by omega, ↓reduceDIte]; omega
      have hs2 : pdf_checked_name_step_byte_typed buf (p + 2) (p + 3) = 83 := by
        unfold pdf_checked_name_step_byte_typed
        simp only [show ¬ (p + 2 ≥ p + 3) by omega, h83, show pdf_checked_pdf_sep_p_typed 83 = false by decide,
                   show ¬ ((83 : Int) = 35) by omega, Bool.false_eq_true, ↓reduceDIte]
      have hn2 : pdf_checked_name_step_next_typed buf (p + 2) = p + 3 := by
        unfold pdf_checked_name_step_next_typed; simp only [h83, show ¬ ((83 : Int) = 35) by omega, ↓reduceDIte]; omega
      have hm11 : pdf_checked_match_name_id_p_typed buf (p + 1) (p + 3) 11 = true := by
        unfold pdf_checked_match_name_id_p_typed
        simp only [show pdf_checked_name_target_len_typed 11 = 2 by decide, show ¬ ((2 : Int) ≤ 0) by omega, ↓reduceDIte]
        unfold pdf_checked_match_name_loop_typed
        simp only [show ¬ ((2 : Int) ≤ 0) by omega, hs1, show pdf_checked_name_target_byte_typed 11 0 = 74 by decide, hn1, ↓reduceDIte]
        unfold pdf_checked_match_name_loop_typed
        simp only [show ¬ ((2 : Int) - 1 ≤ 0) by omega, hs2, show pdf_checked_name_target_byte_typed 11 (0 + 1) = 83 by decide, hn2, ↓reduceDIte]
        unfold pdf_checked_match_name_loop_typed pdf_checked_sep_at_or_end_p_typed
        simp only [show ((2 : Int) - 1 - 1) ≤ 0 by omega, show p + 3 ≥ p + 3 by omega, ↓reduceDIte]
      unfold pdf_checked_active_name_at_p_typed; dsimp only
      rw [hs1]
      by_cases h10 : pdf_checked_match_name_id_p_typed buf (p + 1) (p + 3) 10 = true
      · simp only [h10, ↓reduceDIte]
      · simp only [h10, hm11, Bool.false_eq_true, ↓reduceDIte]
    unfold pdf_checked_scan_active_typed
    simp only [show ¬ (p ≥ e) by omega, ↓reduceDIte]
    exact scan_active_loop_detect_any_slash 0 buf p p e true false (e - p) (by omega)
      (by omega) (by omega) (by omega) (by omega) h47 (Or.inl ⟨rfl, by rw [hq]; exact hact⟩)
  · intro fa fu rem hr hrem hle h47 h120 h35 hbad
    have hq : pdf_checked_scan_name_prefix_end_typed buf (p + 1) e = p + 2 := by
      unfold pdf_checked_scan_name_prefix_end_typed; dsimp only
      simp only [show ¬ (e - (p + 1) ≤ 0) by omega, ↓reduceDIte]
      unfold pdf_checked_scan_name_prefix_end_loop_typed
      have hs1 : pdf_checked_name_step_byte_typed buf (p + 1) e = 120 := by
        unfold pdf_checked_name_step_byte_typed
        simp only [show ¬ (p + 1 ≥ e) by omega, h120, show pdf_checked_pdf_sep_p_typed 120 = false by decide,
                   show ¬ ((120 : Int) = 35) by omega, Bool.false_eq_true, ↓reduceDIte]
      have hn1 : pdf_checked_name_step_next_typed buf (p + 1) = p + 2 := by
        unfold pdf_checked_name_step_next_typed; simp only [h120, show ¬ ((120 : Int) = 35) by omega, ↓reduceDIte]; omega
      simp only [show ¬ (e - (p + 1) ≤ 0) by omega, show ¬ (p + 1 ≥ e) by omega, h120,
                 show pdf_checked_pdf_sep_p_typed 120 = false by decide, Bool.false_eq_true,
                 hs1, show ¬ ((120 : Int) < 0) by omega, hn1, ↓reduceDIte]
      unfold pdf_checked_scan_name_prefix_end_loop_typed
      simp only [show ¬ (e - (p + 1) - 1 ≤ 0) by omega, show ¬ (p + 2 ≥ e) by omega, h35,
                 show pdf_checked_pdf_sep_p_typed 35 = false by decide, Bool.false_eq_true,
                 hbad, ↓reduceDIte]
    have hs1 : pdf_checked_name_step_byte_typed buf (p + 1) (p + 2) = 120 := by
      unfold pdf_checked_name_step_byte_typed
      simp only [show ¬ (p + 1 ≥ p + 2) by omega, h120, show pdf_checked_pdf_sep_p_typed 120 = false by decide,
                 show ¬ ((120 : Int) = 35) by omega, Bool.false_eq_true, ↓reduceDIte]
    have hactf : pdf_checked_active_name_at_p_typed buf (p + 1) (p + 2) = false := by
      unfold pdf_checked_active_name_at_p_typed; dsimp only
      rw [hs1]
      simp only [show (120 : Int) ≠ 74 by decide, show (120 : Int) ≠ 76 by decide,
                 show (120 : Int) ≠ 79 by decide, show (120 : Int) ≠ 65 by decide,
                 show (120 : Int) ≠ 83 by decide, show (120 : Int) ≠ 73 by decide,
                 show (120 : Int) ≠ 82 by decide, show (120 : Int) ≠ 69 by decide, ↓reduceDIte]
    have hurif : pdf_checked_match_name_id_p_typed buf (p + 1) (p + 2) 19 = false := by
      unfold pdf_checked_match_name_id_p_typed
      simp only [show pdf_checked_name_target_len_typed 19 = 3 by decide, show ¬ ((3 : Int) ≤ 0) by omega, ↓reduceDIte]
      unfold pdf_checked_match_name_loop_typed
      simp only [show ¬ ((3 : Int) ≤ 0) by omega, hs1, show pdf_checked_name_target_byte_typed 19 0 = 85 by decide,
                 show (120 : Int) ≠ 85 by decide, ↓reduceDIte]
    conv => lhs; unfold pdf_checked_scan_active_loop_typed
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (p ≥ e) by omega, h47, hq, hactf, hurif,
               show p + 2 < e by omega, h35, show pdf_checked_pdf_sep_p_typed 35 = false by decide,
               Bool.not_false, Bool.and_true, decide_true,
               show (if _h : fa = true then false else false) = false by cases fa <;> rfl,
               show (if _h : fu = true then false else false) = false by cases fu <;> rfl,
               Bool.or_self, Bool.false_eq_true, show p + 2 + 1 = p + 3 by omega, ↓reduceDIte]
  · intro fa fu rem hr hp hbyte
    conv => lhs; unfold pdf_checked_scan_active_loop_typed
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (p ≥ e) by omega, hbyte, ↓reduceDIte]

/-- Theorem 14: Universal `finish-chain` success path writes all 10 metadata slots cleanly regardless of dirty input `mt`. -/
theorem pdf_validate_into_success_slots_universal (buf mt : List Int)
    (pos avail hdr_abs eof_abs flags primary_xref nsecs psize rn rg roff tot : Int)
    (hge : 10 ≤ aI64VecLenTyped mt) (hroff : 0 ≤ roff)
    (hobj : pdf_checked_check_obj_header_p_typed buf pos (pos + roff) eof_abs rn rg = true)
    (hact : (pdf_checked_flag_set_p_typed flags 4 = false ∧ pdf_checked_flag_set_p_typed flags 16 = false) ∨
            pdf_checked_scan_active_typed buf hdr_abs (pos + avail)
              (pdf_checked_flag_set_p_typed flags 4) (pdf_checked_flag_set_p_typed flags 16) = false) :
    let out := pdf_checked_finish_chain_typed buf pos avail hdr_abs eof_abs flags primary_xref
                 nsecs psize rn rg roff tot mt
    pdf_checked_pdf_meta_rc_typed out = avail ∧
    aI64VecRefTyped out 0 = avail ∧
    aI64VecRefTyped out 1 = pdf_checked_get_u8_typed buf (hdr_abs + 5) - 48 ∧
    aI64VecRefTyped out 2 = pdf_checked_get_u8_typed buf (hdr_abs + 7) - 48 ∧
    aI64VecRefTyped out 3 = hdr_abs - pos ∧
    aI64VecRefTyped out 4 = primary_xref ∧
    aI64VecRefTyped out 5 = nsecs ∧
    aI64VecRefTyped out 6 = psize ∧
    aI64VecRefTyped out 7 = rn ∧
    aI64VecRefTyped out 8 = tot ∧
    aI64VecRefTyped out 9 = flags := by
  have heq : pdf_checked_finish_chain_typed buf pos avail hdr_abs eof_abs flags primary_xref
      nsecs psize rn rg roff tot mt =
      pdf_checked_meta_write_typed mt avail
        (pdf_checked_get_u8_typed buf (hdr_abs + 5) - 48)
        (pdf_checked_get_u8_typed buf (hdr_abs + 7) - 48)
        (hdr_abs - pos) primary_xref nsecs psize rn tot flags := by
    unfold pdf_checked_finish_chain_typed; dsimp only
    simp only [show ¬ (roff < 0) by omega, hobj, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rcases hact with ⟨hf4, hf16⟩ | hsa
    · simp only [hf4, hf16, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]
    · by_cases hor : (pdf_checked_flag_set_p_typed flags 4 || pdf_checked_flag_set_p_typed flags 16) = true
      · simp only [hor, hsa, Bool.false_eq_true, ↓reduceDIte]
      · simp only [hor, Bool.false_eq_true, ↓reduceDIte]
  dsimp only
  rw [heq]
  refine ⟨meta_write_rc mt hge _ _ _ _ _ _ _ _ _ _, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  all_goals
    rw [meta_write_ref mt hge _ _ _ _ _ _ _ _ _ _ _ (by omega) (by omega)]; rfl

/-- Theorem 15: Universal `pdf-validate` and `pdf-valid?` wrapper equivalence. -/
theorem pdf_validate_and_valid_p_equivalence_universal (buf : List Int)
    (pos e flags mo ms mb : Int) :
    pdf_checked_pdf_validate_typed buf pos e flags mo ms mb =
      pdf_checked_pdf_meta_rc_typed
        (pdf_checked_pdf_validate_into_typed buf pos e flags mo ms mb
          pdf_checked_pdf_meta_new_typed) ∧
    pdf_checked_pdf_valid_p_typed buf pos e flags mo ms mb =
      decide (pdf_checked_pdf_validate_typed buf pos e flags mo ms mb > 0) ∧
    (pdf_checked_pdf_valid_p_typed buf pos e flags mo ms mb = true ↔
      0 < pdf_checked_pdf_validate_typed buf pos e flags mo ms mb) := by
  refine ⟨rfl, rfl, ?_⟩
  unfold pdf_checked_pdf_valid_p_typed
  simp only [decide_eq_true_eq]

/-- Theorem 16: Complete `pdf-err-msg` mapping for all 12 error codes `-1..-12` plus universal fallback. -/
theorem pdf_err_msg_complete_universal (r : Int) :
    pdf_checked_pdf_err_msg_typed (-1) = ([112, 100, 102, 58, 32, 98, 97, 100, 32, 97, 114, 103, 115, 47, 98, 111, 117, 110, 100, 115, 47, 102, 108, 97, 103, 115, 47, 99, 97, 112, 115, 32, 111, 114, 32, 117, 110, 100, 101, 114, 115, 105, 122, 101, 100, 32, 109, 101, 116, 97] : List UInt8) ∧
    pdf_checked_pdf_err_msg_typed (-2) = ([112, 100, 102, 58, 32, 116, 114, 117, 110, 99, 97, 116, 101, 100, 44, 32, 111, 118, 101, 114, 115, 105, 122, 101, 100, 44, 32, 111, 114, 32, 105, 110, 118, 97, 108, 105, 100, 32, 37, 80, 68, 70, 45, 77, 46, 109, 32, 104, 101, 97, 100, 101, 114] : List UInt8) ∧
    pdf_checked_pdf_err_msg_typed (-3) = ([112, 100, 102, 58, 32, 109, 105, 115, 115, 105, 110, 103, 32, 111, 114, 32, 105, 110, 118, 97, 108, 105, 100, 32, 37, 37, 69, 79, 70, 32, 109, 97, 114, 107, 101, 114] : List UInt8) ∧
    pdf_checked_pdf_err_msg_typed (-4) = ([112, 100, 102, 58, 32, 109, 105, 115, 115, 105, 110, 103, 44, 32, 105, 110, 118, 97, 108, 105, 100, 44, 32, 111, 114, 32, 111, 117, 116, 45, 111, 102, 45, 114, 97, 110, 103, 101, 32, 115, 116, 97, 114, 116, 120, 114, 101, 102, 32, 111, 102, 102, 115, 101, 116] : List UInt8) ∧
    pdf_checked_pdf_err_msg_typed (-5) = ([112, 100, 102, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 99, 108, 97, 115, 115, 105, 99, 32, 120, 114, 101, 102, 32, 116, 97, 98, 108, 101, 44, 32, 50, 48, 45, 98, 121, 116, 101, 32, 101, 110, 116, 114, 121, 44, 32, 111, 114, 32, 117, 110, 115, 117, 112, 112, 111, 114, 116, 101, 100, 32, 47, 88, 82, 101, 102, 83, 116, 109] : List UInt8) ∧
    pdf_checked_pdf_err_msg_typed (-6) = ([112, 100, 102, 58, 32, 109, 105, 115, 115, 105, 110, 103, 32, 111, 114, 32, 109, 97, 108, 102, 111, 114, 109, 101, 100, 32, 116, 114, 97, 105, 108, 101, 114, 32, 100, 105, 99, 116, 105, 111, 110, 97, 114, 121, 44, 32, 47, 83, 105, 122, 101, 44, 32, 111, 114, 32, 47, 82, 111, 111, 116] : List UInt8) ∧
    pdf_checked_pdf_err_msg_typed (-7) = ([112, 100, 102, 58, 32, 47, 82, 111, 111, 116, 32, 120, 114, 101, 102, 32, 101, 110, 116, 114, 121, 32, 105, 110, 118, 97, 108, 105, 100, 32, 111, 114, 32, 111, 98, 106, 101, 99, 116, 32, 104, 101, 97, 100, 101, 114, 32, 109, 105, 115, 109, 97, 116, 99, 104] : List UInt8) ∧
    pdf_checked_pdf_err_msg_typed (-8) = ([112, 100, 102, 58, 32, 47, 80, 114, 101, 118, 32, 105, 110, 99, 114, 101, 109, 101, 110, 116, 97, 108, 32, 117, 112, 100, 97, 116, 101, 32, 99, 104, 97, 105, 110, 32, 118, 105, 111, 108, 97, 116, 105, 111, 110, 32, 111, 114, 32, 99, 121, 99, 108, 101] : List UInt8) ∧
    pdf_checked_pdf_err_msg_typed (-9) = ([112, 100, 102, 58, 32, 47, 69, 110, 99, 114, 121, 112, 116, 32, 100, 105, 99, 116, 105, 111, 110, 97, 114, 121, 32, 102, 111, 114, 98, 105, 100, 100, 101, 110, 32, 98, 121, 32, 112, 111, 108, 105, 99, 121] : List UInt8) ∧
    pdf_checked_pdf_err_msg_typed (-10) = ([112, 100, 102, 58, 32, 97, 99, 116, 105, 118, 101, 45, 99, 111, 110, 116, 101, 110, 116, 32, 110, 97, 109, 101, 32, 116, 111, 107, 101, 110, 32, 102, 111, 114, 98, 105, 100, 100, 101, 110, 32, 98, 121, 32, 112, 111, 108, 105, 99, 121] : List UInt8) ∧
    pdf_checked_pdf_err_msg_typed (-11) = ([112, 100, 102, 58, 32, 117, 110, 101, 120, 112, 101, 99, 116, 101, 100, 32, 116, 114, 97, 105, 108, 105, 110, 103, 32, 98, 121, 116, 101, 115, 32, 97, 102, 116, 101, 114, 32, 37, 37, 69, 79, 70] : List UInt8) ∧
    pdf_checked_pdf_err_msg_typed (-12) = ([112, 100, 102, 58, 32, 100, 101, 115, 116, 105, 110, 97, 116, 105, 111, 110, 32, 98, 117, 102, 102, 101, 114, 32, 116, 111, 111, 32, 115, 109, 97, 108, 108] : List UInt8) ∧
    ((r < -12 ∨ -1 < r) → pdf_checked_pdf_err_msg_typed r = ([112, 100, 102, 58, 32, 109, 97, 108, 102, 111, 114, 109, 101, 100] : List UInt8)) := by
  refine ⟨by decide, by decide, by decide, by decide, by decide, by decide,
          by decide, by decide, by decide, by decide, by decide, by decide, ?_⟩
  intro hout
  unfold pdf_checked_pdf_err_msg_typed
  simp only [show ¬ (r = -1) by omega, show ¬ (r = -2) by omega, show ¬ (r = -3) by omega,
             show ¬ (r = -4) by omega, show ¬ (r = -5) by omega, show ¬ (r = -6) by omega,
             show ¬ (r = -7) by omega, show ¬ (r = -8) by omega, show ¬ (r = -9) by omega,
             show ¬ (r = -10) by omega, show ¬ (r = -11) by omega, show ¬ (r = -12) by omega,
             ↓reduceDIte]

/-- Theorem 17: Universal `pdf-encode-minimal-size` (329) and exact `pdf-encode-minimal-check` (`-1`, `-12`, `329`). -/
theorem pdf_encode_minimal_size_and_check_universal (dst_len dst_off : Int) :
    pdf_checked_pdf_encode_minimal_size_typed = 329 ∧
    (pdf_checked_pdf_encode_minimal_check_typed dst_len dst_off = -1 ↔
      dst_len < 0 ∨ dst_off < 0 ∨ dst_len < dst_off) ∧
    (pdf_checked_pdf_encode_minimal_check_typed dst_len dst_off = -12 ↔
      0 ≤ dst_len ∧ 0 ≤ dst_off ∧ dst_off ≤ dst_len ∧ dst_len - dst_off < 329) ∧
    (pdf_checked_pdf_encode_minimal_check_typed dst_len dst_off = 329 ↔
      0 ≤ dst_len ∧ 0 ≤ dst_off ∧ dst_off + 329 ≤ dst_len) := by
  by_cases h1 : dst_len < 0
  · have hv : pdf_checked_pdf_encode_minimal_check_typed dst_len dst_off = -1 := by
      unfold pdf_checked_pdf_encode_minimal_check_typed; simp only [h1, decide_true, Bool.true_or, ↓reduceDIte]
    rw [hv]; exact ⟨rfl, ⟨fun _ => Or.inl h1, fun _ => rfl⟩, ⟨fun h => by omega, fun h => by omega⟩, ⟨fun h => by omega, fun h => by omega⟩⟩
  · by_cases h2 : dst_off < 0
    · have hv : pdf_checked_pdf_encode_minimal_check_typed dst_len dst_off = -1 := by
        unfold pdf_checked_pdf_encode_minimal_check_typed; simp only [h1, h2, decide_false, decide_true, Bool.false_or, Bool.true_or, ↓reduceDIte]
      rw [hv]; exact ⟨rfl, ⟨fun _ => Or.inr (Or.inl h2), fun _ => rfl⟩, ⟨fun h => by omega, fun h => by omega⟩, ⟨fun h => by omega, fun h => by omega⟩⟩
    · by_cases h3 : dst_off > dst_len
      · have hv : pdf_checked_pdf_encode_minimal_check_typed dst_len dst_off = -1 := by
          unfold pdf_checked_pdf_encode_minimal_check_typed; simp only [h1, h2, h3, decide_false, decide_true, Bool.false_or, Bool.or_true, ↓reduceDIte]
        rw [hv]; exact ⟨rfl, ⟨fun _ => Or.inr (Or.inr (by omega)), fun _ => rfl⟩, ⟨fun h => by omega, fun h => by omega⟩, ⟨fun h => by omega, fun h => by omega⟩⟩
      · by_cases h4 : dst_len - dst_off < 329
        · have hv : pdf_checked_pdf_encode_minimal_check_typed dst_len dst_off = -12 := by
            unfold pdf_checked_pdf_encode_minimal_check_typed; simp only [h1, h2, h3, h4, decide_false, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
          rw [hv]; exact ⟨rfl, ⟨fun h => by omega, fun h => by omega⟩, ⟨fun _ => by omega, fun _ => rfl⟩, ⟨fun h => by omega, fun h => by omega⟩⟩
        · have hv : pdf_checked_pdf_encode_minimal_check_typed dst_len dst_off = 329 := by
            unfold pdf_checked_pdf_encode_minimal_check_typed; simp only [h1, h2, h3, h4, decide_false, Bool.false_or, Bool.false_eq_true, ↓reduceDIte]
          rw [hv]; exact ⟨rfl, ⟨fun h => by omega, fun h => by omega⟩, ⟨fun h => by omega, fun h => by omega⟩, ⟨fun _ => by omega, fun _ => rfl⟩⟩

/-- Theorem 18: Universal `pdf-encode-minimal-into` leaves `dst` completely untouched on `-1` or `-12`. -/
theorem pdf_encode_minimal_into_error_leaves_dst_untouched_universal (dst : List Int)
    (dst_off : Int) :
    (dst_off < 0 ∨ aU8VecLenTyped dst < dst_off ∨ aU8VecLenTyped dst - dst_off < 329) →
    pdf_checked_pdf_encode_minimal_into_typed dst dst_off = dst := by
  intro herr
  have hbl := u8Len_nonneg dst
  have hchk : pdf_checked_pdf_encode_minimal_check_typed (aU8VecLenTyped dst) dst_off < 329 := by
    have h17 := pdf_encode_minimal_size_and_check_universal (aU8VecLenTyped dst) dst_off
    by_cases hbad : aU8VecLenTyped dst < 0 ∨ dst_off < 0 ∨ aU8VecLenTyped dst < dst_off
    · rw [h17.2.1.mpr hbad]; omega
    · rw [h17.2.2.1.mpr (by omega)]; omega
  unfold pdf_checked_pdf_encode_minimal_into_typed
  simp only [hchk, ↓reduceDIte]

/-- Theorem 19: Universal `pdf-encode-minimal-into` preserves length and leaves prefix/suffix bytes untouched. -/
theorem pdf_encode_minimal_into_preserves_len_and_prefix_suffix_universal (dst : List Int)
    (dst_off j : Int) :
    aU8VecLenTyped (pdf_checked_pdf_encode_minimal_into_typed dst dst_off) = aU8VecLenTyped dst ∧
    (0 ≤ j → (j < dst_off ∨ dst_off + 329 ≤ j) →
      aU8VecRefTyped (pdf_checked_pdf_encode_minimal_into_typed dst dst_off) j =
        aU8VecRefTyped dst j) := by
  constructor
  · unfold pdf_checked_pdf_encode_minimal_into_typed; split
    · rfl
    · dsimp only; rw [put_u8_len]; repeat rw [put_b8_len]
  · intro hj hout
    unfold pdf_checked_pdf_encode_minimal_into_typed; split
    · rfl
    · dsimp only
      rw [put_u8_ref_ne _ _ _ _ hj (by omega)]
      repeat (rw [put_b8_ref_outside _ _ _ _ _ _ _ _ _ _ _ hj (by omega)])

/-- Exact byte classes, opaque token steps, container errors and trailer boundaries. -/
theorem pdf_lexical_and_root_iff_universal (buf : List Int) (a b v p lim depth stack sec kw size : Int) :
    (pdf_checked_hex_val_typed b = v ↔
      (48 ≤ b ∧ b ≤ 57 ∧ v = b - 48) ∨ (65 ≤ b ∧ b ≤ 70 ∧ v = b - 55) ∨
      (97 ≤ b ∧ b ≤ 102 ∧ v = b - 87) ∨
      (v = -1 ∧ ¬ (48 ≤ b ∧ b ≤ 57) ∧ ¬ (65 ≤ b ∧ b ≤ 70) ∧ ¬ (97 ≤ b ∧ b ≤ 102))) ∧
    (pdf_checked_xref_eol_ok_p_typed a b = true ↔
      (a = 13 ∧ b = 10) ∨ (a = 32 ∧ b = 10) ∨ (a = 32 ∧ b = 13)) ∧
    (pdf_checked_pdf_ws_p_typed b = true ↔
      b = 0 ∨ b = 9 ∨ b = 10 ∨ b = 12 ∨ b = 13 ∨ b = 32) ∧
    (∀ rem : Int, ∀ hr : 0 < rem, p + 1 < lim → pdf_checked_get_u8_typed buf p = 92 →
      (pdf_checked_skip_lit_str_loop_typed buf p lim depth rem (by omega) = v ↔
       pdf_checked_skip_lit_str_loop_typed buf (p + 2) lim depth (rem - 1) (by omega) = v)) ∧
    (pdf_checked_get_u8_typed buf p = 37 →
      (pdf_checked_trailer_next_typed buf p lim = v ↔ pdf_checked_skip_comment_typed buf (p + 1) lim = v)) ∧
    (pdf_checked_get_u8_typed buf p = 60 → pdf_checked_match_b2_p_typed buf p lim 60 60 = false →
      pdf_checked_container_op_typed buf p lim depth stack = 0 ∧
      (pdf_checked_trailer_next_typed buf p lim = v ↔ pdf_checked_skip_hex_str_typed buf (p + 1) lim = v)) ∧
    (pdf_checked_trailer_kw_at_p_typed buf p lim = true ↔
      7 ≤ lim - p ∧ pdf_checked_get_u8_typed buf p = 116 ∧ pdf_checked_get_u8_typed buf (p+1) = 114 ∧
      pdf_checked_get_u8_typed buf (p+2) = 97 ∧ pdf_checked_get_u8_typed buf (p+3) = 105 ∧
      pdf_checked_get_u8_typed buf (p+4) = 108 ∧ pdf_checked_get_u8_typed buf (p+5) = 101 ∧
      pdf_checked_get_u8_typed buf (p+6) = 114 ∧ pdf_checked_sep_at_or_end_p_typed buf (p+7) lim = true) ∧
    (let p0 := pdf_checked_skip_ws_comments_typed buf p lim
     let d1 := pdf_checked_count_digits_typed buf p0 lim
     let n := if (decide (d1 < 1) || decide (d1 > 15)) then -1 else pdf_checked_parse_digits_typed buf p0 d1
     let p1 := pdf_checked_skip_ws_comments_typed buf (p0 + d1) lim
     let d2 := pdf_checked_count_digits_typed buf p1 lim
     let g := if (decide (d2 < 1) || decide (d2 > 15)) then -1 else pdf_checked_parse_digits_typed buf p1 d2
     let p2 := pdf_checked_skip_ws_comments_typed buf (p1 + d2) lim
     0 ≤ pdf_checked_parse_indirect_ref_typed buf p lim size ↔
       1 ≤ n ∧ n < size ∧ p0 + d1 < p1 ∧ 0 ≤ g ∧ g ≤ 65535 ∧ p1 + d2 < p2 ∧ p2 < lim ∧
       pdf_checked_get_u8_typed buf p2 = 82 ∧ pdf_checked_sep_at_or_end_p_typed buf (p2 + 1) lim = true) ∧
    (let dend := pdf_checked_find_dict_end_typed buf p lim
     pdf_checked_section_dict_end_typed buf p lim sec kw < 0 ↔
       dend < 0 ∨ (sec = 0 ∧ pdf_checked_skip_ws_comments_typed buf (dend + 2) kw ≠ kw)) ∧
    (let c := pdf_checked_get_u8_typed buf p
     pdf_checked_container_op_typed buf p lim depth stack = -3 ↔
       (c = 93 ∧ Int.fmod stack 2 ≠ 1) ∨
       (c = 62 ∧ (Int.fmod stack 2 ≠ 0 ∨ pdf_checked_match_b2_p_typed buf p lim 62 62 ≠ true)) ∨
       (60 ≤ depth ∧ (c = 91 ∨ (c = 60 ∧ pdf_checked_match_b2_p_typed buf p lim 60 60 = true)))) ∧
    (∀ rem : Int, ∀ hr : 0 < rem, p < lim →
      let op := pdf_checked_container_op_typed buf p lim depth stack
      pdf_checked_find_dict_end_loop_typed buf p lim depth stack rem (by omega) = v ↔
        (if op = 0 then pdf_checked_find_dict_end_loop_typed buf
            (pdf_checked_trailer_next_typed buf p lim) lim depth stack (rem - 1) (by omega)
         else if op > 0 then pdf_checked_find_dict_end_loop_typed buf (p + op) lim
            (depth + 1) (stack * 2 + (2 - op)) (rem - 1) (by omega)
         else if op = -3 then -1
         else if depth ≤ 1 then p
         else pdf_checked_find_dict_end_loop_typed buf (p - op) lim (depth - 1)
            (Int.fdiv stack 2) (rem - 1) (by omega)) = v) := by
  have branch (c : Prop) [Decidable c] (x : Bool) :
      (if c then x else false) = true ↔ c ∧ x = true := by split <;> simp_all
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold pdf_checked_hex_val_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
    split; · omega
    split; · omega
    split <;> omega
  · simp only [pdf_checked_xref_eol_ok_p_typed, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, or_assoc]
  · simp only [pdf_checked_pdf_ws_p_typed, Bool.or_eq_true, decide_eq_true_eq, or_assoc]
  · intro rem hr hl he
    conv => lhs; lhs; unfold pdf_checked_skip_lit_str_loop_typed
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (p ≥ lim) by omega, he, hl, ↓reduceDIte]
  · intro h
    simp only [pdf_checked_trailer_next_typed, h, show ¬ ((37 : Int) = 40) by decide, ↓reduceDIte]
  · intro h hn
    simp only [pdf_checked_trailer_next_typed, pdf_checked_container_op_typed, h, hn, dite_eq_ite]
    simp
  · unfold pdf_checked_trailer_kw_at_p_typed
    simp only [dite_eq_ite, branch]
  · have packed (c : Prop) [Decidable c] (n : Int) :
        0 ≤ (if c then n else -1) ↔ c ∧ 0 ≤ n := by by_cases h : c <;> simp [h]
    unfold pdf_checked_parse_indirect_ref_typed
    simp only [dite_eq_ite, branch, packed]
    exact and_iff_left_of_imp (by intro h; omega)
  · unfold pdf_checked_section_dict_end_typed
    simp only [Bool.not_eq_true', decide_eq_false_iff_not]
    split; · omega
    split; · omega
    split <;> omega
  · unfold pdf_checked_container_op_typed
    simp only [dite_eq_ite, branch]
    split <;> grind
  · intro rem hr hl op
    conv => lhs; lhs; unfold pdf_checked_find_dict_end_loop_typed
    simp only [op, show ¬ (rem ≤ 0) by omega, show ¬ (p ≥ lim) by omega, ↓reduceDIte, dite_eq_ite]

/-! ## Section 3: Six concrete witnesses with direct checks of the critical bytes -/

private def rawMinimalPdf : List Int :=
  [37, 80, 68, 70, 45, 49, 46, 52, 10, 49, 32, 48, 32, 111, 98, 106, 10, 60, 60, 32, 47, 84, 121, 112, 101, 32, 47, 67, 97, 116, 97, 108, 111, 103, 32, 47, 80, 97, 103, 101, 115, 32, 50, 32, 48, 32, 82, 32, 62, 62, 10, 101, 110, 100, 111, 98, 106, 10, 50, 32, 48, 32, 111, 98, 106, 10, 60, 60, 32, 47, 84, 121, 112, 101, 32, 47, 80, 97, 103, 101, 115, 32, 47, 75, 105, 100, 115, 32, 91, 51, 32, 48, 32, 82, 93, 32, 47, 67, 111, 117, 110, 116, 32, 49, 32, 62, 62, 10, 101, 110, 100, 111, 98, 106, 10, 51, 32, 48, 32, 111, 98, 106, 10, 60, 60, 32, 47, 84, 121, 112, 101, 32, 47, 80, 97, 103, 101, 32, 47, 80, 97, 114, 101, 110, 116, 32, 50, 32, 48, 32, 82, 32, 47, 77, 101, 100, 105, 97, 66, 111, 120, 32, 91, 48, 32, 48, 32, 54, 49, 50, 32, 55, 57, 50, 93, 32, 62, 62, 10, 101, 110, 100, 111, 98, 106, 10, 120, 114, 101, 102, 10, 48, 32, 52, 10, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 32, 54, 53, 53, 51, 53, 32, 102, 13, 10, 48, 48, 48, 48, 48, 48, 48, 48, 48, 57, 32, 48, 48, 48, 48, 48, 32, 110, 13, 10, 48, 48, 48, 48, 48, 48, 48, 48, 53, 56, 32, 48, 48, 48, 48, 48, 32, 110, 13, 10, 48, 48, 48, 48, 48, 48, 48, 49, 49, 53, 32, 48, 48, 48, 48, 48, 32, 110, 13, 10, 116, 114, 97, 105, 108, 101, 114, 10, 60, 60, 32, 47, 83, 105, 122, 101, 32, 52, 32, 47, 82, 111, 111, 116, 32, 49, 32, 48, 32, 82, 32, 62, 62, 10, 115, 116, 97, 114, 116, 120, 114, 101, 102, 10, 49, 56, 54, 10, 37, 37, 69, 79, 70, 10]

theorem witness_encode_minimal_roundtrip_flags14 :
    rawMinimalPdf = pdf_checked_pdf_encode_minimal_into_typed (List.replicate 329 0) 0 ∧
    pdf_checked_pdf_validate_typed rawMinimalPdf 0 329 14 100 4 4096 = 329 ∧
    pdf_checked_pdf_valid_p_typed rawMinimalPdf 0 329 14 100 4 4096 = true ∧
    pdf_checked_pdf_validate_into_typed rawMinimalPdf 0 329 14 100 4 4096
      pdf_checked_pdf_meta_new_typed = [329, 1, 4, 0, 186, 1, 4, 1, 4, 14] := by
  decide +kernel

private def rawPdf20Preamble : List Int :=
  [74, 85, 78, 75, 37, 80, 68, 70, 45, 50, 46, 48, 10, 49, 32, 48, 32, 111, 98, 106, 10, 60, 60, 62, 62, 10, 101, 110, 100, 111, 98, 106, 10, 120, 114, 101, 102, 10, 48, 32, 50, 10, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 32, 54, 53, 53, 51, 53, 32, 102, 13, 10, 48, 48, 48, 48, 48, 48, 48, 48, 49, 51, 32, 48, 48, 48, 48, 48, 32, 110, 13, 10, 116, 114, 97, 105, 108, 101, 114, 10, 60, 60, 32, 47, 83, 105, 122, 101, 32, 50, 32, 47, 82, 111, 111, 116, 32, 49, 32, 48, 32, 82, 32, 62, 62, 10, 115, 116, 97, 114, 116, 120, 114, 101, 102, 10, 51, 51, 10, 37, 37, 69, 79, 70, 10, 32, 32]

private def rawEncFoo : List Int :=
  [37, 80, 68, 70, 45, 49, 46, 52, 10, 49, 32, 48, 32, 111, 98, 106, 10, 60, 60, 62, 62, 10, 101, 110, 100, 111, 98, 106, 10, 120, 114, 101, 102, 10, 48, 32, 50, 10, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 32, 54, 53, 53, 51, 53, 32, 102, 13, 10, 48, 48, 48, 48, 48, 48, 48, 48, 48, 57, 32, 48, 48, 48, 48, 48, 32, 110, 13, 10, 116, 114, 97, 105, 108, 101, 114, 10, 60, 60, 32, 47, 83, 105, 122, 101, 32, 50, 32, 47, 82, 111, 111, 116, 32, 49, 32, 48, 32, 82, 32, 47, 69, 110, 99, 114, 121, 112, 116, 70, 111, 111, 32, 49, 32, 62, 62, 10, 115, 116, 97, 114, 116, 120, 114, 101, 102, 10, 50, 57, 10, 37, 37, 69, 79, 70, 10]

private def rawEncHit : List Int :=
  [37, 80, 68, 70, 45, 49, 46, 52, 10, 49, 32, 48, 32, 111, 98, 106, 10, 60, 60, 62, 62, 10, 101, 110, 100, 111, 98, 106, 10, 120, 114, 101, 102, 10, 48, 32, 50, 10, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 32, 54, 53, 53, 51, 53, 32, 102, 13, 10, 48, 48, 48, 48, 48, 48, 48, 48, 48, 57, 32, 48, 48, 48, 48, 48, 32, 110, 13, 10, 116, 114, 97, 105, 108, 101, 114, 10, 60, 60, 32, 47, 83, 105, 122, 101, 32, 50, 32, 47, 82, 111, 111, 116, 32, 49, 32, 48, 32, 82, 32, 47, 69, 110, 99, 114, 121, 112, 116, 32, 49, 32, 48, 32, 82, 32, 62, 62, 10, 115, 116, 97, 114, 116, 120, 114, 101, 102, 10, 50, 57, 10, 37, 37, 69, 79, 70, 10]

private def rawJsOk : List Int :=
  [37, 80, 68, 70, 45, 49, 46, 52, 10, 49, 32, 48, 32, 111, 98, 106, 10, 60, 60, 47, 74, 83, 84, 101, 115, 116, 32, 49, 62, 62, 10, 101, 110, 100, 111, 98, 106, 10, 120, 114, 101, 102, 10, 48, 32, 50, 10, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 32, 54, 53, 53, 51, 53, 32, 102, 13, 10, 48, 48, 48, 48, 48, 48, 48, 48, 48, 57, 32, 48, 48, 48, 48, 48, 32, 110, 13, 10, 116, 114, 97, 105, 108, 101, 114, 10, 60, 60, 32, 47, 83, 105, 122, 101, 32, 50, 32, 47, 82, 111, 111, 116, 32, 49, 32, 48, 32, 82, 32, 62, 62, 10, 115, 116, 97, 114, 116, 120, 114, 101, 102, 10, 51, 56, 10, 37, 37, 69, 79, 70, 10]

private def rawJsHit : List Int :=
  [37, 80, 68, 70, 45, 49, 46, 52, 10, 49, 32, 48, 32, 111, 98, 106, 10, 60, 60, 47, 74, 83, 32, 49, 62, 62, 10, 101, 110, 100, 111, 98, 106, 10, 120, 114, 101, 102, 10, 48, 32, 50, 10, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 32, 54, 53, 53, 51, 53, 32, 102, 13, 10, 48, 48, 48, 48, 48, 48, 48, 48, 48, 57, 32, 48, 48, 48, 48, 48, 32, 110, 13, 10, 116, 114, 97, 105, 108, 101, 114, 10, 60, 60, 32, 47, 83, 105, 122, 101, 32, 50, 32, 47, 82, 111, 111, 116, 32, 49, 32, 48, 32, 82, 32, 62, 62, 10, 115, 116, 97, 114, 116, 120, 114, 101, 102, 10, 51, 52, 10, 37, 37, 69, 79, 70, 10]

theorem witness_pdf20_with_preamble_and_trailing_ws_accepted :
    pdf_checked_find_header_typed rawPdf20Preamble 0 137 true = 4 ∧
    pdf_checked_trailing_ok_p_typed rawPdf20Preamble 134 137 true = true ∧
    aU8VecLenTyped rawPdf20Preamble = 137 ∧
    pdf_checked_pdf_validate_typed rawPdf20Preamble 0 137 1 100 4 4096 = 137 ∧
    pdf_checked_pdf_valid_p_typed rawPdf20Preamble 0 137 1 100 4 4096 = true ∧
    pdf_checked_pdf_validate_into_typed rawPdf20Preamble 0 137 1 100 4 4096
      pdf_checked_pdf_meta_new_typed = [137, 2, 0, 4, 33, 1, 2, 1, 2, 1] ∧
    pdf_checked_pdf_validate_typed rawPdf20Preamble 0 137 0 100 4 4096 = -2 := by
  decide +kernel

theorem witness_encrypt_and_encryptfoo_boundary :
    pdf_checked_match_name_id_p_typed [69, 110, 99, 114, 121, 112, 116] 0 7 3 = true ∧
    pdf_checked_match_name_id_p_typed [69, 110, 99, 114, 121, 112, 116, 70, 111, 111] 0 10 3 = false ∧
    pdf_checked_pdf_validate_typed rawEncFoo 0 145 2 100 4 4096 = 145 ∧
    pdf_checked_pdf_valid_p_typed rawEncFoo 0 145 2 100 4 4096 = true ∧
    pdf_checked_pdf_validate_typed rawEncHit 0 146 2 100 4 4096 = -9 ∧
    pdf_checked_pdf_valid_p_typed rawEncHit 0 146 2 100 4 4096 = false ∧
    pdf_checked_pdf_validate_typed rawEncHit 0 146 0 100 4 4096 = 146 := by
  decide +kernel

theorem witness_active_js_and_jstest_boundary :
    pdf_checked_active_name_at_p_typed [74, 83] 0 2 = true ∧
    pdf_checked_active_name_at_p_typed [74, 83, 84, 101, 115, 116] 0 6 = false ∧
    pdf_checked_pdf_validate_typed rawJsOk 0 140 4 100 4 4096 = 140 ∧
    pdf_checked_pdf_valid_p_typed rawJsOk 0 140 4 100 4 4096 = true ∧
    pdf_checked_pdf_validate_typed rawJsHit 0 136 4 100 4 4096 = -10 ∧
    pdf_checked_pdf_valid_p_typed rawJsHit 0 136 4 100 4 4096 = false ∧
    pdf_checked_pdf_validate_typed rawJsHit 0 136 0 100 4 4096 = 136 := by
  decide +kernel

private def rawEscJsHit : List Int :=
  [37, 80, 68, 70, 45, 49, 46, 52, 10, 49, 32, 48, 32, 111, 98, 106, 10, 60, 60, 47, 74, 35, 53, 51, 32, 49, 62, 62, 10, 101, 110, 100, 111, 98, 106, 10, 120, 114, 101, 102, 10, 48, 32, 50, 10, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 32, 54, 53, 53, 51, 53, 32, 102, 13, 10, 48, 48, 48, 48, 48, 48, 48, 48, 48, 57, 32, 48, 48, 48, 48, 48, 32, 110, 13, 10, 116, 114, 97, 105, 108, 101, 114, 10, 60, 60, 32, 47, 83, 105, 122, 101, 32, 50, 32, 47, 82, 111, 111, 116, 32, 49, 32, 48, 32, 82, 32, 62, 62, 10, 115, 116, 97, 114, 116, 120, 114, 101, 102, 10, 51, 54, 10, 37, 37, 69, 79, 70, 10]

private def rawMalformedHashOk : List Int :=
  [37, 80, 68, 70, 45, 49, 46, 52, 10, 49, 32, 48, 32, 111, 98, 106, 10, 60, 60, 47, 120, 35, 122, 122, 32, 49, 62, 62, 10, 101, 110, 100, 111, 98, 106, 10, 120, 114, 101, 102, 10, 48, 32, 50, 10, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 32, 54, 53, 53, 51, 53, 32, 102, 13, 10, 48, 48, 48, 48, 48, 48, 48, 48, 48, 57, 32, 48, 48, 48, 48, 48, 32, 110, 13, 10, 116, 114, 97, 105, 108, 101, 114, 10, 60, 60, 32, 47, 83, 105, 122, 101, 32, 50, 32, 47, 82, 111, 111, 116, 32, 49, 32, 48, 32, 82, 32, 62, 62, 10, 115, 116, 97, 114, 116, 120, 114, 101, 102, 10, 51, 54, 10, 37, 37, 69, 79, 70, 10]

private def rawJsMalformedHashHit : List Int :=
  [37, 80, 68, 70, 45, 49, 46, 52, 10, 49, 32, 48, 32, 111, 98, 106, 10, 60, 60, 47, 74, 83, 35, 122, 122, 32, 49, 62, 62, 10, 101, 110, 100, 111, 98, 106, 10, 120, 114, 101, 102, 10, 48, 32, 50, 10, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 32, 54, 53, 53, 51, 53, 32, 102, 13, 10, 48, 48, 48, 48, 48, 48, 48, 48, 48, 57, 32, 48, 48, 48, 48, 48, 32, 110, 13, 10, 116, 114, 97, 105, 108, 101, 114, 10, 60, 60, 32, 47, 83, 105, 122, 101, 32, 50, 32, 47, 82, 111, 111, 116, 32, 49, 32, 48, 32, 82, 32, 62, 62, 10, 115, 116, 97, 114, 116, 120, 114, 101, 102, 10, 51, 55, 10, 37, 37, 69, 79, 70, 10]

theorem witness_round4_escaped_and_malformed_hash :
    pdf_checked_scan_active_typed [47, 74, 35, 53, 51] 0 5 true false = true ∧
    pdf_checked_scan_active_typed [47, 120, 35, 122, 122] 0 5 true false = false ∧
    pdf_checked_scan_active_typed [47, 74, 83, 35, 122, 122] 0 6 true false = true ∧
    pdf_checked_pdf_validate_into_typed rawEscJsHit 0 138 4 100 4 4096 pdf_checked_pdf_meta_new_typed =
      pdf_checked_meta_fail_typed pdf_checked_pdf_meta_new_typed (-10) ∧
    pdf_checked_pdf_validate_typed rawEscJsHit 0 138 4 100 4 4096 = -10 ∧
    pdf_checked_pdf_validate_typed rawEscJsHit 0 138 0 100 4 4096 = 138 ∧
    pdf_checked_pdf_validate_into_typed rawMalformedHashOk 0 138 14 100 4 4096 pdf_checked_pdf_meta_new_typed =
      [138, 1, 4, 0, 36, 1, 2, 1, 2, 14] ∧
    pdf_checked_pdf_validate_typed rawMalformedHashOk 0 138 4 100 4 4096 = 138 ∧
    pdf_checked_pdf_validate_into_typed rawJsMalformedHashHit 0 139 4 100 4 4096 pdf_checked_pdf_meta_new_typed =
      pdf_checked_meta_fail_typed pdf_checked_pdf_meta_new_typed (-10) ∧
    pdf_checked_pdf_validate_typed rawJsMalformedHashHit 0 139 4 100 4 4096 = -10 := by
  decide +kernel

/-- ASCII fixture bytes, not an independent parser. -/
private def ascii (s : String) : List Int := s.toList.map (fun c => (c.toNat : Int))

private def oneRun := "1 1\n0000000009 00000 n\r\n"

-- Stop exactly at the middle continuation of the six-entry regression. Two
-- entries already spent plus two here leave just one for the oldest pair.
private def middleStep := pdf_checked_validate_chain_step_typed
  (ascii "          xref\n0 2\n0000000000 65535 f\r\n0000000009 00000 n\r\ntrailer<</Size 3/Prev 9>>")
  0 200 0 190 180 84 0 5 3 84 10 1 4 1 0 9 2 [0, 10, 4, 1, 0, 9, 2, 4, -1, -1]

-- A single entry in the primary revision has been charged before this split base.
private def baseStep (zero : String) (cap newer : Int) := pdf_checked_validate_chain_step_typed
  (ascii ("%PDF-1.4\n1 0 obj\nxref\n0 1\n" ++ zero ++ oneRun ++ "trailer<</Size 2>>"))
  0 200 0 190 180 88 0 cap 2 88 17 1 newer 1 0 9 1 [0, 17, newer, 1, 0, 9, 1, newer, -1, -1]

/-- Check each small projection separately so a wrong continuation fails directly. -/
theorem witness_xref_revisions :
    middleStep = [0, 9, 3, 1, 0, 9, 4, 4, -1, -1] ∧
    pdf_checked_get_i64_typed (baseStep "0000000000 65535 f\r\n" 2 2) 0 = -5 ∧
    pdf_checked_get_i64_typed (baseStep "0000000009 65535 n\r\n" 3 2) 0 = -5 ∧
    baseStep "0000000000 65535 f\r\n" 3 3 = [200, 1, 4, 0, 88, 2, 3, 1, 3, 0] ∧
    pdf_checked_free_head_ok_p_typed (ascii "0 1\n0000000004 65535 f\r\n") 0 24 4 false = false ∧
    pdf_checked_free_head_ok_p_typed (ascii ("0 1\n0000000001 65535 f\r\n" ++ oneRun)) 0 48 2 false = false ∧
    pdf_checked_free_head_ok_p_typed (ascii "0 1\n0000000004 65535 f\r\n4 1\n0000000000 00001 f\r\n") 0 48 5 false = true ∧
    pdf_checked_scan_xref_subs_typed (ascii ("3 1\n0000000009 00000 n\r\n" ++ oneRun ++ "trailer")) 0 55 9 29 4 4 = 48 ∧
    pdf_checked_scan_xref_subs_typed (ascii (oneRun ++ oneRun ++ "trailer")) 0 55 9 29 4 4 = -5 ∧
    pdf_checked_xref_header_after_typed (ascii "<41>xref\n") 0 4 9 = -1 ∧
    pdf_checked_xref_header_after_typed ([37, 99, 12] ++ ascii "xref\n") 0 3 8 = -1 ∧
    pdf_checked_xref_header_after_typed ([37] ++ List.replicate 70 97 ++ ascii " xref\n") 0 72 77 = -1 ∧
    pdf_checked_xref_header_after_typed (ascii "xref \n") 0 0 6 = 6 ∧
    pdf_checked_check_obj_header_p_typed (ascii "1 0 objx") 0 0 8 1 0 = false := by
  decide +kernel

end PdfCheckedProof
#print axioms PdfCheckedProof.witness_xref_revisions
#print axioms PdfCheckedProof.pdf_flags_valid_and_flag_bits_universal
#print axioms PdfCheckedProof.pdf_has_header_iff_universal
#print axioms PdfCheckedProof.pdf_clear_short_meta_and_meta_fail_universal
#print axioms PdfCheckedProof.pdf_validate_bad_args_rc_neg1_universal
#print axioms PdfCheckedProof.pdf_validate_header_and_size_rc_neg2_universal
#print axioms PdfCheckedProof.pdf_validate_eof_and_trailing_rc_neg3_neg11_universal
#print axioms PdfCheckedProof.pdf_validate_startxref_rc_neg4_universal
#print axioms PdfCheckedProof.pdf_xref_entry_and_table_rc_neg5_universal
#print axioms PdfCheckedProof.pdf_trailer_dict_size_root_rc_neg6_universal
#print axioms PdfCheckedProof.pdf_root_anchor_rc_neg7_universal
#print axioms PdfCheckedProof.pdf_prev_incremental_chain_rc_neg8_universal
#print axioms PdfCheckedProof.pdf_encrypt_policy_rc_neg9_universal
#print axioms PdfCheckedProof.pdf_active_content_policy_rc_neg10_universal
#print axioms PdfCheckedProof.pdf_validate_into_success_slots_universal
#print axioms PdfCheckedProof.pdf_validate_and_valid_p_equivalence_universal
#print axioms PdfCheckedProof.pdf_err_msg_complete_universal
#print axioms PdfCheckedProof.pdf_encode_minimal_size_and_check_universal
#print axioms PdfCheckedProof.pdf_encode_minimal_into_error_leaves_dst_untouched_universal
#print axioms PdfCheckedProof.pdf_encode_minimal_into_preserves_len_and_prefix_suffix_universal
#print axioms PdfCheckedProof.pdf_lexical_and_root_iff_universal
#print axioms PdfCheckedProof.witness_encode_minimal_roundtrip_flags14
#print axioms PdfCheckedProof.witness_pdf20_with_preamble_and_trailing_ws_accepted
#print axioms PdfCheckedProof.witness_encrypt_and_encryptfoo_boundary
#print axioms PdfCheckedProof.witness_active_js_and_jstest_boundary
#print axioms PdfCheckedProof.witness_round4_escaped_and_malformed_hash
