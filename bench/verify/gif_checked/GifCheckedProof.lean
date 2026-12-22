-- @alien-proof: extracted
/-
  GifCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero gaps, zero custom axioms)
  formal proofs for `lib/gif_checked.aln` (GIF87a/GIF89a Anti-CVE Checked Validator and
  Canonical 2-Color Uncompressed-LZW Encoders), extracted mechanically into
  `GifCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import GifCheckedExtracted

namespace GifCheckedProof
open AlienPrelude GifCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Private Vector, Arithmetic & Metadata Helpers -/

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
    aI64VecLenTyped (gif_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold gif_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (gif_checked_put_i64_typed mt i v) i = v := by
  unfold gif_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (gif_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold gif_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (gif_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold gif_checked_meta_write_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (gif_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold gif_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_fail_rc_typed (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    gif_checked_gif_meta_rc_typed (gif_checked_meta_fail_typed mt e) = e := by
  have hlen : aI64VecLenTyped (gif_checked_meta_fail_typed mt e) = aI64VecLenTyped mt :=
    meta_write_len mt e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)
  unfold gif_checked_gif_meta_rc_typed gif_checked_get_i64_typed
  rw [hlen]
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
             show ((decide ((0 : Int) ≥ 0)) && (decide ((0 : Int) < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
  exact meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) 0 (by omega) (by omega)

private theorem clear_short_meta_loop_len (mt : List Int) (i rem : Int) (hrem : rem ≥ 0) :
    aI64VecLenTyped (gif_checked_clear_short_meta_loop_typed mt i rem hrem) =
      aI64VecLenTyped mt := by
  fun_induction gif_checked_clear_short_meta_loop_typed mt i rem hrem
  · rfl
  · rfl
  · rename_i ih; rw [ih, put_i64_len]

private theorem clear_short_meta_loop_ref (mt : List Int) (i rem : Int) (hrem : rem ≥ 0) :
    ∀ j : Int, 0 ≤ j → j < aI64VecLenTyped mt →
      aI64VecRefTyped (gif_checked_clear_short_meta_loop_typed mt i rem hrem) j =
      if i ≤ j ∧ j < i + rem then -1 else aI64VecRefTyped mt j := by
  fun_induction gif_checked_clear_short_meta_loop_typed mt i rem hrem with
  | case1 mt' i' rem' _ hle =>
    intro j _ _
    have h : ¬ (i' ≤ j ∧ j < i' + rem') := by omega
    simp only [h, ↓reduceIte]
  | case2 mt' i' rem' _ _ hge =>
    intro j _ hjlt
    have h : ¬ (i' ≤ j ∧ j < i' + rem') := by omega
    simp only [h, ↓reduceIte]
  | case3 mt' i' rem' _ hgt hlt ih =>
    intro j hj0 hjlt
    rw [ih j hj0 (by rw [put_i64_len]; exact hjlt)]
    by_cases hji : j = i'
    · subst hji
      have h1 : ¬ (j + 1 ≤ j ∧ j < j + 1 + (rem' - 1)) := by omega
      have h2 : j ≤ j ∧ j < j + rem' := by omega
      simp only [h1, h2, ↓reduceIte]
      exact put_i64_ref_same mt' j (-1) hj0 hjlt
    · rw [put_i64_ref_ne mt' i' j (-1) hj0 hji]
      by_cases h1 : i' + 1 ≤ j ∧ j < i' + 1 + (rem' - 1)
      · have h2 : i' ≤ j ∧ j < i' + rem' := by omega
        simp only [h1, h2, ↓reduceIte]
      · have h2 : ¬ (i' ≤ j ∧ j < i' + rem') := by omega
        simp only [h1, h2, ↓reduceIte]

private theorem clear_short_meta_len (mt : List Int) :
    aI64VecLenTyped (gif_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt := by
  unfold gif_checked_clear_short_meta_typed
  dsimp only
  split
  · rfl
  · exact clear_short_meta_loop_len mt 0 (aI64VecLenTyped mt) (by omega)

private theorem clear_short_meta_ref (mt : List Int) (j : Int) (hj0 : 0 ≤ j)
    (hjlt : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (gif_checked_clear_short_meta_typed mt) j = -1 := by
  unfold gif_checked_clear_short_meta_typed
  have hpos : ¬ (aI64VecLenTyped mt ≤ 0) := by omega
  simp only [hpos, ↓reduceDIte]
  rw [clear_short_meta_loop_ref mt 0 (aI64VecLenTyped mt) (by omega) j hj0 hjlt]
  have hcond : (0 : Int) ≤ j ∧ j < 0 + aI64VecLenTyped mt := by omega
  simp only [hcond, and_self, ↓reduceIte]

private theorem get_u8_bounds (buf : List Int) (i : Int) :
    0 ≤ gif_checked_get_u8_typed buf i ∧ gif_checked_get_u8_typed buf i ≤ 255 := by
  unfold gif_checked_get_u8_typed
  split
  · unfold aU8VecRefTyped aU8Wrap; dsimp only; split <;> (try split) <;> omega
  · omega

private theorem get_le16_bounds (buf : List Int) (p : Int) :
    0 ≤ gif_checked_get_le16_typed buf p ∧ gif_checked_get_le16_typed buf p ≤ 65535 := by
  unfold gif_checked_get_le16_typed
  have h0 := get_u8_bounds buf p
  have h1 := get_u8_bounds buf (p + 1)
  omega

private theorem fdiv_nonneg_eq_ediv (a b : Int) (ha : 0 ≤ a) (hb : 0 < b) :
    Int.fdiv a b = a / b := by
  cases a with
  | ofNat m =>
    cases b with
    | ofNat n =>
      cases m <;> cases n <;> first | omega | rfl | (simp [Int.fdiv, Int.ediv])
    | negSucc n => omega
  | negSucc m => omega

private theorem mul_le_iff_le_ediv (h w cap : Int) (hw : 0 < w) :
    h * w ≤ cap ↔ h ≤ cap / w := by
  constructor
  · intro hmul
    have hdiv := Int.ediv_le_ediv hw hmul
    rw [Int.mul_ediv_cancel h (by omega)] at hdiv
    exact hdiv
  · intro hle
    have hmul := Int.mul_le_mul_of_nonneg_right hle (by omega : 0 ≤ w)
    have hrem : (cap / w) * w ≤ cap := by
      have hmod : 0 ≤ cap % w := Int.emod_nonneg cap (by omega)
      have heq := Int.emod_add_mul_ediv cap w
      rw [Int.mul_comm] at heq
      omega
    omega

/-! ## Section 2: Universal Structural & Anti-CVE Theorems (Theorems 1..20) -/

/-- Universal Theorem 1: exact specification of `gif-flags-valid?` (`0 <= flags <= 31`),
    `flag-set?` for all five policy bits `{1, 2, 4, 8, 16}` and unknown bits, and
    `gif-color-table-entries` (`0` when present bit 128 is unset, else `2..256`). -/
theorem gif_flags_and_color_table_entries_universal (flags bit packed : Int) :
    (gif_checked_gif_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 31) ∧
    (bit ≠ 1 → bit ≠ 2 → bit ≠ 4 → bit ≠ 8 → bit ≠ 16 →
      gif_checked_flag_set_p_typed flags bit = false) ∧
    (aFxAndInt packed 128 = 0 → gif_checked_gif_color_table_entries_typed packed = 0) ∧
    (aFxAndInt packed 128 ≠ 0 →
      let e := gif_checked_gif_color_table_entries_typed packed
      e = 2 ∨ e = 4 ∨ e = 8 ∨ e = 16 ∨ e = 32 ∨ e = 64 ∨ e = 128 ∨ e = 256) ∧
    (0 ≤ gif_checked_gif_color_table_entries_typed packed ∧
      gif_checked_gif_color_table_entries_typed packed ≤ 256) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · simp only [gif_checked_gif_flags_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq]
  · intro h1 h2 h4 h8 h16
    unfold gif_checked_flag_set_p_typed
    simp only [h1, h2, h4, h8, h16, ↓reduceDIte]
  · intro h0
    unfold gif_checked_gif_color_table_entries_typed
    simp only [h0, ↓reduceDIte]
  · intro hne
    dsimp only
    unfold gif_checked_gif_color_table_entries_typed
    simp only [hne, ↓reduceDIte]
    repeat (first | (split <;> first | omega | simp))
  · unfold gif_checked_gif_color_table_entries_typed
    split
    · omega
    · dsimp only
      repeat (first | (split <;> first | omega | simp))

/-- Universal Theorem 2: exact characterizations of `check-bounds`, total `get-u8` (`0..255`),
    total `get-le16` (`0..65535`), and overflow-free `div-pos` multiplication guard
    (`h <= div-pos cap w <-> w * h <= cap` for `w > 0, cap >= 0`). -/
theorem gif_bounds_u8_le16_div_pos_universal (buf : List Int) (n pos end_ i p w h cap : Int) :
    (gif_checked_check_bounds_typed n pos end_ = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ end_ ∧ end_ ≤ n) ∧
    (0 ≤ gif_checked_get_u8_typed buf i ∧ gif_checked_get_u8_typed buf i ≤ 255) ∧
    (0 ≤ gif_checked_get_le16_typed buf p ∧ gif_checked_get_le16_typed buf p ≤ 65535) ∧
    (w ≤ 0 → gif_checked_div_pos_typed cap w = 0) ∧
    (0 < w → 0 ≤ cap →
      (h ≤ gif_checked_div_pos_typed cap w ↔ w * h ≤ cap) ∧
      (h > gif_checked_div_pos_typed cap w ↔ w * h > cap)) := by
  refine ⟨?_, get_u8_bounds buf i, get_le16_bounds buf p, ?_, ?_⟩
  · unfold gif_checked_check_bounds_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
    constructor <;> intro hh <;> omega
  · intro hw0
    unfold gif_checked_div_pos_typed
    simp only [hw0, ↓reduceDIte]
  · intro hw hcap
    have hdp : gif_checked_div_pos_typed cap w = cap / w := by
      unfold gif_checked_div_pos_typed
      simp only [show ¬ (w ≤ 0) by omega, ↓reduceDIte]
      exact fdiv_nonneg_eq_ediv cap w hcap hw
    rw [hdp]
    have hiff := mul_le_iff_le_ediv h w cap hw
    rw [Int.mul_comm] at hiff
    constructor
    · exact hiff.symm
    · constructor <;> intro hh <;> (have := hiff.mp; have := hiff.mpr; omega)

/-- Universal Theorem 3: undersized `meta` (`len < 10`) safety and full clearing across
    `gif-meta-rc`, `gif-parse-lsd-into`, and `gif-validate-into`, plus reuse overwrite and
    error-clearing hygiene (`gif-meta-new` len == 10; `meta-fail` sets `meta[0] = err` and clears
    `meta[1..9]` to `-1`; undersized `< 10` meta clears every slot `0..len(meta)` to `-1`). -/
theorem gif_meta_undersized_and_reuse_hygiene_universal
    (mt : List Int) (err s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped gif_checked_gif_meta_new_typed = 10 ∧
    (aI64VecLenTyped mt < 10 →
      gif_checked_gif_meta_rc_typed mt = -1 ∧
      gif_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 = mt ∧
      gif_checked_meta_fail_typed mt err = mt ∧
      aI64VecLenTyped (gif_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt ∧
      gif_checked_gif_meta_rc_typed (gif_checked_clear_short_meta_typed mt) = -1 ∧
      (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped mt →
        aI64VecRefTyped (gif_checked_clear_short_meta_typed mt) j = -1)) ∧
    (∀ (buf : List Int) (pos end_ flags md mp : Int),
      aI64VecLenTyped mt < 10 →
      gif_checked_gif_parse_lsd_into_typed buf pos end_ flags md mp mt =
        gif_checked_clear_short_meta_typed mt) ∧
    (∀ (buf : List Int) (pos end_ flags md mp mf mtp ml msb : Int),
      aI64VecLenTyped mt < 10 →
      gif_checked_gif_validate_into_typed buf pos end_ flags md mp mf mtp ml msb mt =
        gif_checked_clear_short_meta_typed mt) ∧
    aI64VecLenTyped (gif_checked_meta_fail_typed mt err) = aI64VecLenTyped mt ∧
    (10 ≤ aI64VecLenTyped mt →
      gif_checked_gif_meta_rc_typed (gif_checked_meta_fail_typed mt err) = err ∧
      aI64VecRefTyped (gif_checked_meta_fail_typed mt err) 0 = err ∧
      (∀ j : Int, 1 ≤ j → j < 10 →
        aI64VecRefTyped (gif_checked_meta_fail_typed mt err) j = -1) ∧
      (∀ mt2 : List Int, 10 ≤ aI64VecLenTyped mt2 → ∀ j : Int, 0 ≤ j → j < 10 →
        aI64VecRefTyped (gif_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j =
        aI64VecRefTyped (gif_checked_meta_write_typed mt2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) j)) := by
  have hflen : aI64VecLenTyped (gif_checked_meta_fail_typed mt err) = aI64VecLenTyped mt := by
    unfold gif_checked_meta_fail_typed; exact meta_write_len mt _ _ _ _ _ _ _ _ _ _
  refine ⟨by decide, ?_, ?_, ?_, hflen, ?_⟩
  · intro hlt
    refine ⟨?_, ?_, ?_, clear_short_meta_len mt, ?_, fun j hj0 hjlt => clear_short_meta_ref mt j hj0 hjlt⟩
    · unfold gif_checked_gif_meta_rc_typed; simp only [hlt, ↓reduceDIte]
    · unfold gif_checked_meta_write_typed; simp only [hlt, ↓reduceDIte]
    · unfold gif_checked_meta_fail_typed gif_checked_meta_write_typed; simp only [hlt, ↓reduceDIte]
    · unfold gif_checked_gif_meta_rc_typed; rw [clear_short_meta_len mt]; simp only [hlt, ↓reduceDIte]
  · intro buf pos end_ flags md mp hlt
    unfold gif_checked_gif_parse_lsd_into_typed; simp only [hlt, ↓reduceDIte]
  · intro buf pos end_ flags md mp mf mtp ml msb hlt
    unfold gif_checked_gif_validate_into_typed; simp only [hlt, ↓reduceDIte]
  · intro hm
    refine ⟨meta_fail_rc_typed mt err hm, ?_, ?_, ?_⟩
    · unfold gif_checked_meta_fail_typed
      rw [meta_write_ref mt hm err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) 0 (by omega) (by omega)]
      rfl
    · intro j hj1 hj10
      unfold gif_checked_meta_fail_typed
      rw [meta_write_ref mt hm err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) j (by omega) hj10]
      simp only [show ¬ (j = 0) by omega, ↓reduceIte]
      repeat (first | rfl | split)
    · intro mt2 hm2 j hj0 hj10
      rw [meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 j hj0 hj10,
          meta_write_ref mt2 hm2 s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 j hj0 hj10]

/-- Universal Theorem 4: invalid bounds, out-of-range flags, or any negative cap argument
    is universally rejected with exact error `-1` and cleared `meta` by both
    `gif-parse-lsd-into` and `gif-validate-into`. -/
theorem gif_validate_and_lsd_invalid_args_universal
    (buf : List Int) (pos end_ flags md mp mf mtp ml msb : Int) (mt : List Int)
    (hm : 10 ≤ aI64VecLenTyped mt) :
    ((gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = false ∨
      gif_checked_gif_flags_valid_p_typed flags = false ∨ md < 0 ∨ mp < 0) →
      gif_checked_gif_parse_lsd_into_typed buf pos end_ flags md mp mt =
        gif_checked_meta_fail_typed mt (-1) ∧
      gif_checked_gif_meta_rc_typed
        (gif_checked_gif_parse_lsd_into_typed buf pos end_ flags md mp mt) = -1) ∧
    ((gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = false ∨
      gif_checked_gif_flags_valid_p_typed flags = false ∨
      md < 0 ∨ mp < 0 ∨ mf < 0 ∨ mtp < 0 ∨ ml < 0 ∨ msb < 0) →
      gif_checked_gif_validate_into_typed buf pos end_ flags md mp mf mtp ml msb mt =
        gif_checked_meta_fail_typed mt (-1) ∧
      gif_checked_gif_meta_rc_typed
        (gif_checked_gif_validate_into_typed buf pos end_ flags md mp mf mtp ml msb mt) = -1) := by
  constructor
  · intro hbad
    have hres : gif_checked_gif_parse_lsd_into_typed buf pos end_ flags md mp mt =
        gif_checked_meta_fail_typed mt (-1) := by
      unfold gif_checked_gif_parse_lsd_into_typed
      simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
      have hcond : (if _h : (!(gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_)) then true
        else (if _h : (!(gif_checked_gif_flags_valid_p_typed flags)) then true
        else (if _h : md < 0 then true else (decide (mp < 0))))) = true := by
        rcases hbad with h | h | h | h
        · simp only [h, Bool.not_false, ↓reduceDIte]
        · split
          · rfl
          · simp only [h, Bool.not_false, ↓reduceDIte]
        · split
          · rfl
          · split
            · rfl
            · simp only [h, ↓reduceDIte]
        · split
          · rfl
          · split
            · rfl
            · split
              · rfl
              · simp only [decide_eq_true_eq]; exact h
      simp only [hcond, ↓reduceDIte]
    exact ⟨hres, by rw [hres]; exact meta_fail_rc_typed mt (-1) hm⟩
  · intro hbad
    have hres : gif_checked_gif_validate_into_typed buf pos end_ flags md mp mf mtp ml msb mt =
        gif_checked_meta_fail_typed mt (-1) := by
      unfold gif_checked_gif_validate_into_typed
      simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
      have hcond : (if _h : (!(gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_)) then true
        else (if _h : (!(gif_checked_gif_flags_valid_p_typed flags)) then true
        else (if _h : md < 0 then true
        else (if _h : mp < 0 then true
        else (if _h : mf < 0 then true
        else (if _h : mtp < 0 then true
        else (if _h : ml < 0 then true else (decide (msb < 0))))))))) = true := by
        rcases hbad with h | h | h | h | h | h | h | h
        · simp only [h, Bool.not_false, ↓reduceDIte]
        · split
          · rfl
          · simp only [h, Bool.not_false, ↓reduceDIte]
        · repeat (first | rfl | (simp only [h, ↓reduceDIte]) | split)
        · repeat (first | rfl | (simp only [h, ↓reduceDIte]) | split)
        · repeat (first | rfl | (simp only [h, ↓reduceDIte]) | split)
        · repeat (first | rfl | (simp only [h, ↓reduceDIte]) | split)
        · repeat (first | rfl | (simp only [h, ↓reduceDIte]) | split)
        · repeat (first | rfl | (rw [decide_eq_true h]) | split)
      simp only [hcond, ↓reduceDIte]
    exact ⟨hres, by rw [hres]; exact meta_fail_rc_typed mt (-1) hm⟩

/-- Universal Theorem 5: exact `"GIF87a"` / `"GIF89a"` 6-byte magic + 13-byte header length
    specification for `gif-version` and `gif-has-magic?`, plus universal `-2` rejection in
    `parse-lsd-core` whenever header is `< 13` bytes or magic mismatches. -/
theorem gif_version_and_magic_header_universal
    (buf : List Int) (pos end_ md mp : Int) (mt : List Int) :
    (gif_checked_gif_version_typed buf pos end_ = 87 ↔
      gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true ∧
      13 ≤ end_ - pos ∧
      gif_checked_get_u8_typed buf pos = 71 ∧
      gif_checked_get_u8_typed buf (pos + 1) = 73 ∧
      gif_checked_get_u8_typed buf (pos + 2) = 70 ∧
      gif_checked_get_u8_typed buf (pos + 3) = 56 ∧
      gif_checked_get_u8_typed buf (pos + 4) = 55 ∧
      gif_checked_get_u8_typed buf (pos + 5) = 97) ∧
    (gif_checked_gif_version_typed buf pos end_ = 89 ↔
      gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true ∧
      13 ≤ end_ - pos ∧
      gif_checked_get_u8_typed buf pos = 71 ∧
      gif_checked_get_u8_typed buf (pos + 1) = 73 ∧
      gif_checked_get_u8_typed buf (pos + 2) = 70 ∧
      gif_checked_get_u8_typed buf (pos + 3) = 56 ∧
      gif_checked_get_u8_typed buf (pos + 4) = 57 ∧
      gif_checked_get_u8_typed buf (pos + 5) = 97) ∧
    (gif_checked_gif_version_typed buf pos end_ = 87 ∨
      gif_checked_gif_version_typed buf pos end_ = 89 ∨
      gif_checked_gif_version_typed buf pos end_ = -2) ∧
    (gif_checked_gif_has_magic_p_typed buf pos end_ = true ↔
      gif_checked_gif_version_typed buf pos end_ = 87 ∨
      gif_checked_gif_version_typed buf pos end_ = 89) ∧
    (gif_checked_gif_version_typed buf pos end_ = -2 →
      gif_checked_parse_lsd_core_typed buf pos end_ md mp mt =
        gif_checked_meta_fail_typed mt (-2)) := by
  have htrich : gif_checked_gif_version_typed buf pos end_ = 87 ∨
      gif_checked_gif_version_typed buf pos end_ = 89 ∨
      gif_checked_gif_version_typed buf pos end_ = -2 := by
    unfold gif_checked_gif_version_typed
    by_cases hc : (if _h : (!(gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_)) then true
      else (if _h : (end_ - pos) < 13 then true
      else (if _h : (!(decide ((gif_checked_get_u8_typed buf pos) = 71))) then true
      else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 1)) = 73))) then true
      else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 2)) = 70))) then true
      else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 3)) = 56))) then true
      else (!(decide ((gif_checked_get_u8_typed buf (pos + 5)) = 97))))))))) = true
    · simp only [hc, ↓reduceDIte]; trivial
    · have hcf : (if _h : (!(gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_)) then true
        else (if _h : (end_ - pos) < 13 then true
        else (if _h : (!(decide ((gif_checked_get_u8_typed buf pos) = 71))) then true
        else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 1)) = 73))) then true
        else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 2)) = 70))) then true
        else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 3)) = 56))) then true
        else (!(decide ((gif_checked_get_u8_typed buf (pos + 5)) = 97))))))))) = false :=
        Bool.eq_false_iff.mpr hc
      simp only [hcf, Bool.false_eq_true, ↓reduceDIte]
      by_cases h55 : gif_checked_get_u8_typed buf (pos + 4) = 55
      · simp only [h55, ↓reduceDIte]; trivial
      · simp only [h55, ↓reduceDIte]
        by_cases h57 : gif_checked_get_u8_typed buf (pos + 4) = 57
        · simp only [h57, ↓reduceDIte]; trivial
        · simp only [h57, ↓reduceDIte]; trivial
  have hbad_false :
      (if _h : (!(gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_)) then true
      else (if _h : (end_ - pos) < 13 then true
      else (if _h : (!(decide ((gif_checked_get_u8_typed buf pos) = 71))) then true
      else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 1)) = 73))) then true
      else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 2)) = 70))) then true
      else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 3)) = 56))) then true
      else (!(decide ((gif_checked_get_u8_typed buf (pos + 5)) = 97))))))))) ≠ true →
      gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true ∧
      13 ≤ end_ - pos ∧
      gif_checked_get_u8_typed buf pos = 71 ∧
      gif_checked_get_u8_typed buf (pos + 1) = 73 ∧
      gif_checked_get_u8_typed buf (pos + 2) = 70 ∧
      gif_checked_get_u8_typed buf (pos + 3) = 56 ∧
      gif_checked_get_u8_typed buf (pos + 5) = 97 := by
    intro hnb
    by_cases hcb : gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true
    · simp only [hcb, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hnb
      by_cases h13 : end_ - pos < 13
      · simp only [h13, ↓reduceDIte] at hnb; contradiction
      · simp only [h13, ↓reduceDIte] at hnb
        by_cases h0 : gif_checked_get_u8_typed buf pos = 71
        · simp only [h0, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hnb
          by_cases h1 : gif_checked_get_u8_typed buf (pos + 1) = 73
          · simp only [h1, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hnb
            by_cases h2 : gif_checked_get_u8_typed buf (pos + 2) = 70
            · simp only [h2, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hnb
              by_cases h3 : gif_checked_get_u8_typed buf (pos + 3) = 56
              · simp only [h3, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hnb
                by_cases h5 : gif_checked_get_u8_typed buf (pos + 5) = 97
                · exact ⟨hcb, by omega, h0, h1, h2, h3, h5⟩
                · simp only [h5, decide_false, Bool.not_false] at hnb; contradiction
              · simp only [h3, decide_false, Bool.not_false, ↓reduceDIte] at hnb; contradiction
            · simp only [h2, decide_false, Bool.not_false, ↓reduceDIte] at hnb; contradiction
          · simp only [h1, decide_false, Bool.not_false, ↓reduceDIte] at hnb; contradiction
        · simp only [h0, decide_false, Bool.not_false, ↓reduceDIte] at hnb; contradiction
    · simp only [Bool.eq_false_iff.mpr hcb, Bool.not_false, ↓reduceDIte] at hnb; contradiction
  have h87 : gif_checked_gif_version_typed buf pos end_ = 87 ↔
      gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true ∧
      13 ≤ end_ - pos ∧
      gif_checked_get_u8_typed buf pos = 71 ∧
      gif_checked_get_u8_typed buf (pos + 1) = 73 ∧
      gif_checked_get_u8_typed buf (pos + 2) = 70 ∧
      gif_checked_get_u8_typed buf (pos + 3) = 56 ∧
      gif_checked_get_u8_typed buf (pos + 4) = 55 ∧
      gif_checked_get_u8_typed buf (pos + 5) = 97 := by
    unfold gif_checked_gif_version_typed
    constructor
    · intro hv
      by_cases hc : (if _h : (!(gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_)) then true
        else (if _h : (end_ - pos) < 13 then true
        else (if _h : (!(decide ((gif_checked_get_u8_typed buf pos) = 71))) then true
        else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 1)) = 73))) then true
        else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 2)) = 70))) then true
        else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 3)) = 56))) then true
        else (!(decide ((gif_checked_get_u8_typed buf (pos + 5)) = 97))))))))) = true
      · simp only [hc, ↓reduceDIte] at hv; omega
      · have hok := hbad_false hc
        have hcf : (if _h : (!(gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_)) then true
          else (if _h : (end_ - pos) < 13 then true
          else (if _h : (!(decide ((gif_checked_get_u8_typed buf pos) = 71))) then true
          else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 1)) = 73))) then true
          else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 2)) = 70))) then true
          else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 3)) = 56))) then true
          else (!(decide ((gif_checked_get_u8_typed buf (pos + 5)) = 97))))))))) = false :=
          Bool.eq_false_iff.mpr hc
        simp only [hcf, Bool.false_eq_true, ↓reduceDIte] at hv
        by_cases h55 : gif_checked_get_u8_typed buf (pos + 4) = 55
        · exact ⟨hok.1, hok.2.1, hok.2.2.1, hok.2.2.2.1, hok.2.2.2.2.1, hok.2.2.2.2.2.1, h55, hok.2.2.2.2.2.2⟩
        · simp only [h55, ↓reduceDIte] at hv
          by_cases h57 : gif_checked_get_u8_typed buf (pos + 4) = 57
          · simp only [h57, ↓reduceDIte] at hv; omega
          · simp only [h57, ↓reduceDIte] at hv; omega
    · rintro ⟨hb, h13, h0, h1, h2, h3, h4, h5⟩
      simp only [hb, Bool.not_true, show ¬ (end_ - pos < 13) by omega,
                 h0, h1, h2, h3, h4, h5, decide_true, Bool.false_eq_true, ↓reduceDIte]
  have h89 : gif_checked_gif_version_typed buf pos end_ = 89 ↔
      gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true ∧
      13 ≤ end_ - pos ∧
      gif_checked_get_u8_typed buf pos = 71 ∧
      gif_checked_get_u8_typed buf (pos + 1) = 73 ∧
      gif_checked_get_u8_typed buf (pos + 2) = 70 ∧
      gif_checked_get_u8_typed buf (pos + 3) = 56 ∧
      gif_checked_get_u8_typed buf (pos + 4) = 57 ∧
      gif_checked_get_u8_typed buf (pos + 5) = 97 := by
    unfold gif_checked_gif_version_typed
    constructor
    · intro hv
      by_cases hc : (if _h : (!(gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_)) then true
        else (if _h : (end_ - pos) < 13 then true
        else (if _h : (!(decide ((gif_checked_get_u8_typed buf pos) = 71))) then true
        else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 1)) = 73))) then true
        else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 2)) = 70))) then true
        else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 3)) = 56))) then true
        else (!(decide ((gif_checked_get_u8_typed buf (pos + 5)) = 97))))))))) = true
      · simp only [hc, ↓reduceDIte] at hv; omega
      · have hok := hbad_false hc
        have hcf : (if _h : (!(gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_)) then true
          else (if _h : (end_ - pos) < 13 then true
          else (if _h : (!(decide ((gif_checked_get_u8_typed buf pos) = 71))) then true
          else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 1)) = 73))) then true
          else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 2)) = 70))) then true
          else (if _h : (!(decide ((gif_checked_get_u8_typed buf (pos + 3)) = 56))) then true
          else (!(decide ((gif_checked_get_u8_typed buf (pos + 5)) = 97))))))))) = false :=
          Bool.eq_false_iff.mpr hc
        simp only [hcf, Bool.false_eq_true, ↓reduceDIte] at hv
        by_cases h55 : gif_checked_get_u8_typed buf (pos + 4) = 55
        · simp only [h55, ↓reduceDIte] at hv; omega
        · simp only [h55, ↓reduceDIte] at hv
          by_cases h57 : gif_checked_get_u8_typed buf (pos + 4) = 57
          · exact ⟨hok.1, hok.2.1, hok.2.2.1, hok.2.2.2.1, hok.2.2.2.2.1, hok.2.2.2.2.2.1, h57, hok.2.2.2.2.2.2⟩
          · simp only [h57, ↓reduceDIte] at hv; omega
    · rintro ⟨hb, h13, h0, h1, h2, h3, h4, h5⟩
      simp only [hb, Bool.not_true, show ¬ (end_ - pos < 13) by omega,
                 h0, h1, h2, h3, h4, h5, decide_true, Bool.false_eq_true,
                 show ¬ ((57 : Int) = 55) by omega, ↓reduceDIte]
  refine ⟨h87, h89, htrich, ?_, ?_⟩
  · unfold gif_checked_gif_has_magic_p_typed
    simp only [decide_eq_true_eq]
    rcases htrich with h | h | h <;> rw [h] <;> omega
  · intro hv
    unfold gif_checked_parse_lsd_core_typed
    dsimp only
    rw [hv]
    simp only [show (-2 : Int) < 0 by omega, ↓reduceDIte]

/-- Universal Theorem 6: Logical Screen Descriptor validation in `parse-lsd-core`:
    - `screen_w == 0 ∨ screen_h == 0 ∨ screen_w > max-dim ∨ screen_h > max-dim` -> `-3`,
    - `screen_h > div-pos max-pixels screen_w` (canvas pixel bomb) -> `-9`,
    - `gct-entries > 0 ∧ bg-idx >= gct-entries` -> `-3`,
    - valid LSD + GCT fit writes exact 10-slot metadata with `after-gct = pos + 13 + 3 * gct-entries`. -/
theorem gif_lsd_dims_bg_and_canvas_bomb_universal
    (buf : List Int) (pos end_ md mp : Int) (mt : List Int)
    (hver : 0 ≤ gif_checked_gif_version_typed buf pos end_) :
    let ver := gif_checked_gif_version_typed buf pos end_
    let sw := gif_checked_get_le16_typed buf (pos + 6)
    let sh := gif_checked_get_le16_typed buf (pos + 8)
    let packed := gif_checked_get_u8_typed buf (pos + 10)
    let bg := gif_checked_get_u8_typed buf (pos + 11)
    let gct := gif_checked_gif_color_table_entries_typed packed
    ((sw = 0 ∨ sh = 0 ∨ sw > md ∨ sh > md) →
      gif_checked_parse_lsd_core_typed buf pos end_ md mp mt =
        gif_checked_meta_fail_typed mt (-3)) ∧
    (¬ (sw = 0 ∨ sh = 0 ∨ sw > md ∨ sh > md) →
      sh > gif_checked_div_pos_typed mp sw →
      gif_checked_parse_lsd_core_typed buf pos end_ md mp mt =
        gif_checked_meta_fail_typed mt (-9)) ∧
    (¬ (sw = 0 ∨ sh = 0 ∨ sw > md ∨ sh > md) →
      ¬ (sh > gif_checked_div_pos_typed mp sw) →
      gct > 0 → bg ≥ gct →
      gif_checked_parse_lsd_core_typed buf pos end_ md mp mt =
        gif_checked_meta_fail_typed mt (-3)) ∧
    (¬ (sw = 0 ∨ sh = 0 ∨ sw > md ∨ sh > md) →
      ¬ (sh > gif_checked_div_pos_typed mp sw) →
      ¬ (gct > 0 ∧ bg ≥ gct) →
      3 * gct ≤ end_ - (pos + 13) →
      gif_checked_parse_lsd_core_typed buf pos end_ md mp mt =
        gif_checked_meta_write_typed mt ((pos + 13) + 3 * gct) ver sw sh 0 0 gct 0
          (if gct > 0 then 1 else 0) ((pos + 13) + 3 * gct)) := by
  dsimp only
  have hnv : ¬ (gif_checked_gif_version_typed buf pos end_ < 0) := by omega
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hdim
    unfold gif_checked_parse_lsd_core_typed
    dsimp only
    have hb : ((((decide (gif_checked_get_le16_typed buf (pos + 6) = 0)) ||
                 (decide (gif_checked_get_le16_typed buf (pos + 8) = 0))) ||
                 (decide (gif_checked_get_le16_typed buf (pos + 6) > md))) ||
                 (decide (gif_checked_get_le16_typed buf (pos + 8) > md))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hnv, hb, ↓reduceDIte]
  · intro hdim hpx
    unfold gif_checked_parse_lsd_core_typed
    dsimp only
    have hb : ((((decide (gif_checked_get_le16_typed buf (pos + 6) = 0)) ||
                 (decide (gif_checked_get_le16_typed buf (pos + 8) = 0))) ||
                 (decide (gif_checked_get_le16_typed buf (pos + 6) > md))) ||
                 (decide (gif_checked_get_le16_typed buf (pos + 8) > md))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hnv, hb, Bool.false_eq_true, hpx, ↓reduceDIte]
  · intro hdim hpx hgct hbg
    unfold gif_checked_parse_lsd_core_typed
    dsimp only
    have hb : ((((decide (gif_checked_get_le16_typed buf (pos + 6) = 0)) ||
                 (decide (gif_checked_get_le16_typed buf (pos + 8) = 0))) ||
                 (decide (gif_checked_get_le16_typed buf (pos + 6) > md))) ||
                 (decide (gif_checked_get_le16_typed buf (pos + 8) > md))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hbgb : ((decide (gif_checked_gif_color_table_entries_typed
                   (gif_checked_get_u8_typed buf (pos + 10)) > 0)) &&
                 (decide (gif_checked_get_u8_typed buf (pos + 11) ≥
                   gif_checked_gif_color_table_entries_typed
                     (gif_checked_get_u8_typed buf (pos + 10))))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨hgct, hbg⟩
    simp only [hnv, hb, Bool.false_eq_true, hpx, hbgb, ↓reduceDIte]
  · intro hdim hpx hbg hfit
    unfold gif_checked_parse_lsd_core_typed
    dsimp only
    have hb : ((((decide (gif_checked_get_le16_typed buf (pos + 6) = 0)) ||
                 (decide (gif_checked_get_le16_typed buf (pos + 8) = 0))) ||
                 (decide (gif_checked_get_le16_typed buf (pos + 6) > md))) ||
                 (decide (gif_checked_get_le16_typed buf (pos + 8) > md))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hbgb : ((decide (gif_checked_gif_color_table_entries_typed
                   (gif_checked_get_u8_typed buf (pos + 10)) > 0)) &&
                 (decide (gif_checked_get_u8_typed buf (pos + 11) ≥
                   gif_checked_gif_color_table_entries_typed
                     (gif_checked_get_u8_typed buf (pos + 10))))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
      by_cases h1 : gif_checked_gif_color_table_entries_typed (gif_checked_get_u8_typed buf (pos + 10)) > 0
      · right; intro h2; exact hbg ⟨h1, h2⟩
      · left; exact h1
    have hnf : ¬ (end_ - (pos + 13) < 3 * gif_checked_gif_color_table_entries_typed
        (gif_checked_get_u8_typed buf (pos + 10))) := by omega
    simp only [hnv, hb, Bool.false_eq_true, hpx, hbgb, hnf, ↓reduceDIte, dite_eq_ite]

/-- Universal Theorem 7: truncated Global Color Table in `parse-lsd-core` and truncated
    Local Color Table in `handle-image-block` are both universally rejected with exact `-4`. -/
theorem gif_gct_and_lct_truncation_universal
    (buf : List Int) (pos cur end_ flags md mp sw sh gct mf mtp ml msb frames tpx tlzw sb fseen : Int)
    (mt : List Int) :
    (0 ≤ gif_checked_gif_version_typed buf pos end_ →
      let sw0 := gif_checked_get_le16_typed buf (pos + 6)
      let sh0 := gif_checked_get_le16_typed buf (pos + 8)
      let gct0 := gif_checked_gif_color_table_entries_typed (gif_checked_get_u8_typed buf (pos + 10))
      let bg0 := gif_checked_get_u8_typed buf (pos + 11)
      ¬ (sw0 = 0 ∨ sh0 = 0 ∨ sw0 > md ∨ sh0 > md) →
      ¬ (sh0 > gif_checked_div_pos_typed mp sw0) →
      ¬ (gct0 > 0 ∧ bg0 ≥ gct0) →
      end_ - (pos + 13) < 3 * gct0 →
      gif_checked_parse_lsd_core_typed buf pos end_ md mp mt =
        gif_checked_meta_fail_typed mt (-4)) ∧
    (10 ≤ end_ - cur →
      let left := gif_checked_get_le16_typed buf (cur + 1)
      let top := gif_checked_get_le16_typed buf (cur + 3)
      let w := gif_checked_get_le16_typed buf (cur + 5)
      let h := gif_checked_get_le16_typed buf (cur + 7)
      let ip := gif_checked_get_u8_typed buf (cur + 9)
      let lct := gif_checked_gif_color_table_entries_typed ip
      let interlace := if aFxAndInt ip 64 = 0 then 0 else 1
      let eff := if (gif_checked_flag_set_p_typed flags 2 && decide (mf > 1)) then 1 else mf
      ¬ (w = 0 ∨ h = 0 ∨ left + w > sw ∨ top + h > sh) →
      ¬ (interlace = 1 ∧ gif_checked_flag_set_p_typed flags 4 = true) →
      ¬ (gct = 0 ∧ lct = 0) →
      frames < eff →
      ¬ (h > gif_checked_div_pos_typed (mtp - tpx) w) →
      end_ - (cur + 10) < 3 * lct →
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-4)) := by
  constructor
  · intro hver; dsimp only; intro hdim hpx hbg htrunc
    unfold gif_checked_parse_lsd_core_typed
    dsimp only
    have hb : ((((decide (gif_checked_get_le16_typed buf (pos + 6) = 0)) ||
                 (decide (gif_checked_get_le16_typed buf (pos + 8) = 0))) ||
                 (decide (gif_checked_get_le16_typed buf (pos + 6) > md))) ||
                 (decide (gif_checked_get_le16_typed buf (pos + 8) > md))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hbgb : ((decide (gif_checked_gif_color_table_entries_typed
                   (gif_checked_get_u8_typed buf (pos + 10)) > 0)) &&
                 (decide (gif_checked_get_u8_typed buf (pos + 11) ≥
                   gif_checked_gif_color_table_entries_typed
                     (gif_checked_get_u8_typed buf (pos + 10))))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
      by_cases h1 : gif_checked_gif_color_table_entries_typed (gif_checked_get_u8_typed buf (pos + 10)) > 0
      · right; intro h2; exact hbg ⟨h1, h2⟩
      · left; exact h1
    simp only [show ¬ (gif_checked_gif_version_typed buf pos end_ < 0) by omega,
               hb, Bool.false_eq_true, hpx, hbgb, htrunc, ↓reduceDIte]
  · intro h10; dsimp only; intro hrect hint hct hfr hpx htrunc
    unfold gif_checked_handle_image_block_typed
    dsimp only
    have hrectb : ((((decide (gif_checked_get_le16_typed buf (cur + 5) = 0)) ||
                     (decide (gif_checked_get_le16_typed buf (cur + 7) = 0))) ||
                     (decide (gif_checked_get_le16_typed buf (cur + 1) +
                              gif_checked_get_le16_typed buf (cur + 5) > sw))) ||
                     (decide (gif_checked_get_le16_typed buf (cur + 3) +
                              gif_checked_get_le16_typed buf (cur + 7) > sh))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hctb : ((decide (gct = 0)) &&
                 (decide (gif_checked_gif_color_table_entries_typed
                   (gif_checked_get_u8_typed buf (cur + 9)) = 0))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
      by_cases h1 : gct = 0
      · right; intro h2; exact hct ⟨h1, h2⟩
      · left; exact h1
    have hnf : ¬ (frames ≥ if _h : (gif_checked_flag_set_p_typed flags 2 && decide (mf > 1)) = true
                           then 1 else mf) := by
      simp only [dite_eq_ite]; omega
    by_cases h64 : aFxAndInt (gif_checked_get_u8_typed buf (cur + 9)) 64 = 0
    · simp only [show ¬ (end_ - cur < 10) by omega, hrectb, h64, ↓reduceDIte, Bool.false_eq_true]
      simp only [show ((0 : Int) = 1) = False by decide, ↓reduceDIte, Bool.false_eq_true, hctb, hnf, hpx, htrunc]
      split
      · omega
      · exact congrArg (gif_checked_meta_fail_typed mt) (by omega)
    · have hf4 : gif_checked_flag_set_p_typed flags 4 = false := by
        cases h : gif_checked_flag_set_p_typed flags 4
        · rfl
        · exfalso; exact hint ⟨by simp only [h64, ↓reduceIte], h⟩
      simp only [show ¬ (end_ - cur < 10) by omega, hrectb, h64, show (1 : Int) = 1 from rfl, hf4,
                 Bool.false_eq_true, hctb, hnf, hpx, htrunc, reduceDIte]

/-- Universal Theorem 8: unknown block introducer (`∉ {0x3B, 0x2C, 0x21}`) returns `-5`;
    EOF / missing trailer, truncated Image Descriptor (`< 10` B), and `scan-lzw-start` past `end`
    all return `-6`. -/
theorem gif_unknown_introducer_and_eof_truncation_universal
    (buf : List Int) (cur p0 end_ flags ver sw sh gct mf mtp ml msb frames tpx tlzw sb gce fseen rem : Int)
    (mt : List Int) (hrem : rem ≥ 0) :
    ((cur ≥ end_ ∨ rem ≤ 0) →
      gif_checked_scan_blocks_loop_typed buf cur end_ flags ver sw sh gct mf mtp ml msb
        frames tpx tlzw sb gce fseen mt rem hrem = gif_checked_meta_fail_typed mt (-6)) ∧
    (cur < end_ → rem > 0 →
      gif_checked_get_u8_typed buf cur ≠ 59 →
      gif_checked_get_u8_typed buf cur ≠ 44 →
      gif_checked_get_u8_typed buf cur ≠ 33 →
      gif_checked_scan_blocks_loop_typed buf cur end_ flags ver sw sh gct mf mtp ml msb
        frames tpx tlzw sb gce fseen mt rem hrem = gif_checked_meta_fail_typed mt (-5)) ∧
    (end_ - cur < 10 →
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-6)) ∧
    (p0 > end_ →
      gif_checked_scan_lzw_start_typed buf p0 end_ ml msb sb tlzw mt =
        gif_checked_meta_fail_typed mt (-6)) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro heof
    conv => lhs; unfold gif_checked_scan_blocks_loop_typed
    rcases heof with hge | hr0
    · simp only [hge, ↓reduceDIte]
    · split
      · rfl
      · simp only [hr0, ↓reduceDIte]
  · intro hlt hrp h59 h44 h33
    conv => lhs; unfold gif_checked_scan_blocks_loop_typed
    simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
               h59, h44, h33, ↓reduceDIte]
  · intro h10
    unfold gif_checked_handle_image_block_typed
    simp only [h10, ↓reduceDIte]
  · intro hp0
    unfold gif_checked_scan_lzw_start_typed
    simp only [hp0, ↓reduceDIte]

/-- Universal Theorem 9: Image Descriptor semantic rejections (`-7`) in `handle-image-block`:
    - `w == 0 ∨ h == 0 ∨ left + w > screen_w ∨ top + h > screen_h` (zero dim or canvas escape),
    - `interlace == 1 ∧ FLAG-FORBID-INTERLACE` (bit 4),
    - `gct == 0 ∧ lct == 0` (no active color table). -/
theorem gif_image_descriptor_rect_interlace_and_ct_universal
    (buf : List Int) (cur end_ flags sw sh gct mf mtp ml msb frames tpx tlzw sb fseen : Int)
    (mt : List Int) (h10 : 10 ≤ end_ - cur) :
    let left := gif_checked_get_le16_typed buf (cur + 1)
    let top := gif_checked_get_le16_typed buf (cur + 3)
    let w := gif_checked_get_le16_typed buf (cur + 5)
    let h := gif_checked_get_le16_typed buf (cur + 7)
    let ip := gif_checked_get_u8_typed buf (cur + 9)
    let lct := gif_checked_gif_color_table_entries_typed ip
    let interlace := if aFxAndInt ip 64 = 0 then 0 else 1
    ((w = 0 ∨ h = 0 ∨ left + w > sw ∨ top + h > sh) →
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-7)) ∧
    (¬ (w = 0 ∨ h = 0 ∨ left + w > sw ∨ top + h > sh) →
      interlace = 1 → gif_checked_flag_set_p_typed flags 4 = true →
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-7)) ∧
    (¬ (w = 0 ∨ h = 0 ∨ left + w > sw ∨ top + h > sh) →
      ¬ (interlace = 1 ∧ gif_checked_flag_set_p_typed flags 4 = true) →
      gct = 0 → lct = 0 →
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-7)) := by
  dsimp only
  refine ⟨?_, ?_, ?_⟩
  · intro hrect
    unfold gif_checked_handle_image_block_typed
    dsimp only
    have hb : ((((decide (gif_checked_get_le16_typed buf (cur + 5) = 0)) ||
                 (decide (gif_checked_get_le16_typed buf (cur + 7) = 0))) ||
                 (decide (gif_checked_get_le16_typed buf (cur + 1) +
                          gif_checked_get_le16_typed buf (cur + 5) > sw))) ||
                 (decide (gif_checked_get_le16_typed buf (cur + 3) +
                          gif_checked_get_le16_typed buf (cur + 7) > sh))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [show ¬ (end_ - cur < 10) by omega, hb, ↓reduceDIte]
  · intro hrect hi1 hf4
    unfold gif_checked_handle_image_block_typed
    dsimp only
    have hb : ((((decide (gif_checked_get_le16_typed buf (cur + 5) = 0)) ||
                 (decide (gif_checked_get_le16_typed buf (cur + 7) = 0))) ||
                 (decide (gif_checked_get_le16_typed buf (cur + 1) +
                          gif_checked_get_le16_typed buf (cur + 5) > sw))) ||
                 (decide (gif_checked_get_le16_typed buf (cur + 3) +
                          gif_checked_get_le16_typed buf (cur + 7) > sh))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    by_cases h64 : aFxAndInt (gif_checked_get_u8_typed buf (cur + 9)) 64 = 0
    · simp only [h64, ↓reduceIte] at hi1; omega
    · simp only [show ¬ (end_ - cur < 10) by omega, hb, Bool.false_eq_true, h64,
                 show (1 : Int) = 1 from rfl, hf4, ↓reduceDIte]
  · intro hrect hint hg0 hl0
    unfold gif_checked_handle_image_block_typed
    dsimp only
    have hb : ((((decide (gif_checked_get_le16_typed buf (cur + 5) = 0)) ||
                 (decide (gif_checked_get_le16_typed buf (cur + 7) = 0))) ||
                 (decide (gif_checked_get_le16_typed buf (cur + 1) +
                          gif_checked_get_le16_typed buf (cur + 5) > sw))) ||
                 (decide (gif_checked_get_le16_typed buf (cur + 3) +
                          gif_checked_get_le16_typed buf (cur + 7) > sh))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hctb : ((decide (gct = 0)) &&
                 (decide (gif_checked_gif_color_table_entries_typed
                   (gif_checked_get_u8_typed buf (cur + 9)) = 0))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨hg0, hl0⟩
    by_cases h64 : aFxAndInt (gif_checked_get_u8_typed buf (cur + 9)) 64 = 0
    · simp only [show ¬ (end_ - cur < 10) by omega, hb, h64, ↓reduceDIte, Bool.false_eq_true]
      simp only [show ((0 : Int) = 1) = False by decide, ↓reduceDIte, Bool.false_eq_true, hctb]
      split
      · omega
      · rfl
    · have hf4 : gif_checked_flag_set_p_typed flags 4 = false := by
        cases h : gif_checked_flag_set_p_typed flags 4
        · rfl
        · exfalso; exact hint ⟨by simp only [h64, ↓reduceIte], h⟩
      simp only [show ¬ (end_ - cur < 10) by omega, hb, h64, show (1 : Int) = 1 from rfl, hf4,
                 Bool.false_eq_true, hctb, reduceDIte]

/-- Universal Theorem 10: Trailer (`0x3B`) handling in `scan-blocks-loop`:
    - `gce == 1` (dangling pending GCE before trailer) -> `-10`,
    - `gce != 1` and `frames < 1` (zero-frame GIF) -> `-7`,
    - `gce != 1`, `frames >= 1`, trailing bytes (`cur + 1 < end`), and `FLAG-ALLOW-TRAILING` unset -> `-12`,
    - otherwise writes exact 10-slot metadata with `rc = consumed_end = cur + 1`. -/
theorem gif_zero_frame_and_trailing_bytes_universal
    (buf : List Int) (cur end_ flags ver sw sh gct mf mtp ml msb frames tpx tlzw sb gce fseen rem : Int)
    (mt : List Int) (hrem : rem ≥ 0)
    (hlt : cur < end_) (hrp : rem > 0) (htr : gif_checked_get_u8_typed buf cur = 59) :
    (gce = 1 →
      gif_checked_scan_blocks_loop_typed buf cur end_ flags ver sw sh gct mf mtp ml msb
        frames tpx tlzw sb gce fseen mt rem hrem = gif_checked_meta_fail_typed mt (-10)) ∧
    (gce ≠ 1 → frames < 1 →
      gif_checked_scan_blocks_loop_typed buf cur end_ flags ver sw sh gct mf mtp ml msb
        frames tpx tlzw sb gce fseen mt rem hrem = gif_checked_meta_fail_typed mt (-7)) ∧
    (gce ≠ 1 → 1 ≤ frames → gif_checked_flag_set_p_typed flags 1 = false → cur + 1 < end_ →
      gif_checked_scan_blocks_loop_typed buf cur end_ flags ver sw sh gct mf mtp ml msb
        frames tpx tlzw sb gce fseen mt rem hrem = gif_checked_meta_fail_typed mt (-12)) ∧
    (gce ≠ 1 → 1 ≤ frames → (gif_checked_flag_set_p_typed flags 1 = true ∨ end_ ≤ cur + 1) →
      gif_checked_scan_blocks_loop_typed buf cur end_ flags ver sw sh gct mf mtp ml msb
        frames tpx tlzw sb gce fseen mt rem hrem =
      gif_checked_meta_write_typed mt (cur + 1) ver sw sh frames tpx gct tlzw fseen (cur + 1)) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hg1
    conv => lhs; unfold gif_checked_scan_blocks_loop_typed
    simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega, htr, hg1, ↓reduceDIte]
  · intro hgne hf0
    conv => lhs; unfold gif_checked_scan_blocks_loop_typed
    simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega, htr, hgne, hf0, ↓reduceDIte]
  · intro hgne hf1 hftr htrail
    conv => lhs; unfold gif_checked_scan_blocks_loop_typed
    have htb : ((!(gif_checked_flag_set_p_typed flags 1)) && decide (cur + 1 < end_)) = true := by
      simp only [hftr, Bool.not_false, Bool.true_and, decide_eq_true_eq]; exact htrail
    simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
               htr, hgne, show ¬ (frames < 1) by omega, htb, ↓reduceDIte]
  · intro hgne hf1 hok
    conv => lhs; unfold gif_checked_scan_blocks_loop_typed
    have htb : ((!(gif_checked_flag_set_p_typed flags 1)) && decide (cur + 1 < end_)) = false := by
      rcases hok with hf1t | hno
      · simp only [hf1t, Bool.not_true, Bool.false_and]
      · simp only [show ¬ (cur + 1 < end_) by omega, decide_false, Bool.and_false]
    simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
               htr, hgne, show ¬ (frames < 1) by omega, htb, Bool.false_eq_true, ↓reduceDIte]

/-- Universal Theorem 11: LZW `min_code_size` framing hardening (`< 2 ∨ > 8` -> `-8`) and
    missing LZW byte (`lzw_start >= end` -> `-6`) in `handle-image-block` (LZW framing/cap
    validation; LZW decompression and decoded palette-index bounds remain the downstream
    decoder's responsibility in `lib/gif.aln`). -/
theorem gif_lzw_min_code_size_hardening_universal
    (buf : List Int) (cur end_ flags sw sh gct mf mtp ml msb frames tpx tlzw sb fseen : Int)
    (mt : List Int) (h10 : 10 ≤ end_ - cur) :
    let left := gif_checked_get_le16_typed buf (cur + 1)
    let top := gif_checked_get_le16_typed buf (cur + 3)
    let w := gif_checked_get_le16_typed buf (cur + 5)
    let h := gif_checked_get_le16_typed buf (cur + 7)
    let ip := gif_checked_get_u8_typed buf (cur + 9)
    let lct := gif_checked_gif_color_table_entries_typed ip
    let interlace := if aFxAndInt ip 64 = 0 then 0 else 1
    let eff := if (gif_checked_flag_set_p_typed flags 2 && decide (mf > 1)) then 1 else mf
    let lzw_start := (cur + 10) + 3 * lct
    let mcs := gif_checked_get_u8_typed buf lzw_start
    ¬ (w = 0 ∨ h = 0 ∨ left + w > sw ∨ top + h > sh) →
    ¬ (interlace = 1 ∧ gif_checked_flag_set_p_typed flags 4 = true) →
    ¬ (gct = 0 ∧ lct = 0) →
    frames < eff →
    ¬ (h > gif_checked_div_pos_typed (mtp - tpx) w) →
    3 * lct ≤ end_ - (cur + 10) →
    (lzw_start ≥ end_ →
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-6)) ∧
    (lzw_start < end_ → (mcs < 2 ∨ mcs > 8) →
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-8)) := by
  dsimp only
  intro hrect hint hct hfr hpx hfit
  have hrectb : ((((decide (gif_checked_get_le16_typed buf (cur + 5) = 0)) ||
                   (decide (gif_checked_get_le16_typed buf (cur + 7) = 0))) ||
                   (decide (gif_checked_get_le16_typed buf (cur + 1) +
                            gif_checked_get_le16_typed buf (cur + 5) > sw))) ||
                   (decide (gif_checked_get_le16_typed buf (cur + 3) +
                            gif_checked_get_le16_typed buf (cur + 7) > sh))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hctb : ((decide (gct = 0)) &&
               (decide (gif_checked_gif_color_table_entries_typed
                 (gif_checked_get_u8_typed buf (cur + 9)) = 0))) = false := by
    simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
    by_cases h1 : gct = 0
    · right; intro h2; exact hct ⟨h1, h2⟩
    · left; exact h1
  have hnf : ¬ (frames ≥ if _h : (gif_checked_flag_set_p_typed flags 2 && decide (mf > 1)) = true
                         then 1 else mf) := by
    simp only [dite_eq_ite]; omega
  have hnfit : ¬ (end_ - (cur + 10) < 3 * gif_checked_gif_color_table_entries_typed
      (gif_checked_get_u8_typed buf (cur + 9))) := by omega
  constructor
  · intro hge
    unfold gif_checked_handle_image_block_typed
    dsimp only
    by_cases h64 : aFxAndInt (gif_checked_get_u8_typed buf (cur + 9)) 64 = 0
    · simp only [show ¬ (end_ - cur < 10) by omega, hrectb, h64, ↓reduceDIte, Bool.false_eq_true]
      simp only [show ((0 : Int) = 1) = False by decide, ↓reduceDIte, Bool.false_eq_true, hctb, hnf, hpx, hnfit, hge]
      split
      · omega
      · exact congrArg (gif_checked_meta_fail_typed mt) (by omega)
    · have hf4 : gif_checked_flag_set_p_typed flags 4 = false := by
        cases h : gif_checked_flag_set_p_typed flags 4
        · rfl
        · exfalso; exact hint ⟨by simp only [h64, ↓reduceIte], h⟩
      simp only [show ¬ (end_ - cur < 10) by omega, hrectb, h64, show (1 : Int) = 1 from rfl, hf4,
                 Bool.false_eq_true, hctb, hnf, hpx, hnfit, hge, reduceDIte]
  · intro hlt hmcs
    unfold gif_checked_handle_image_block_typed
    dsimp only
    have hmcsb : ((decide (gif_checked_get_u8_typed buf
                    (cur + 10 + 3 * gif_checked_gif_color_table_entries_typed
                      (gif_checked_get_u8_typed buf (cur + 9))) < 2)) ||
                  (decide (gif_checked_get_u8_typed buf
                    (cur + 10 + 3 * gif_checked_gif_color_table_entries_typed
                      (gif_checked_get_u8_typed buf (cur + 9))) > 8))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hmcs
    by_cases h64 : aFxAndInt (gif_checked_get_u8_typed buf (cur + 9)) 64 = 0
    · simp only [show ¬ (end_ - cur < 10) by omega, hrectb, h64, ↓reduceDIte, Bool.false_eq_true]
      simp only [show ((0 : Int) = 1) = False by decide, ↓reduceDIte, Bool.false_eq_true, hctb, hnf, hpx, hnfit,
                 show ¬ (cur + 10 + 3 * gif_checked_gif_color_table_entries_typed
                   (gif_checked_get_u8_typed buf (cur + 9)) ≥ end_) by omega, hmcsb]
      split
      · omega
      · exact congrArg (gif_checked_meta_fail_typed mt) (by omega)
    · have hf4 : gif_checked_flag_set_p_typed flags 4 = false := by
        cases h : gif_checked_flag_set_p_typed flags 4
        · rfl
        · exfalso; exact hint ⟨by simp only [h64, ↓reduceIte], h⟩
      simp only [show ¬ (end_ - cur < 10) by omega, hrectb, h64, show (1 : Int) = 1 from rfl, hf4,
                 Bool.false_eq_true, hctb, hnf, hpx, hnfit,
                 show ¬ (cur + 10 + 3 * gif_checked_gif_color_table_entries_typed
                   (gif_checked_get_u8_typed buf (cur + 9)) ≥ end_) by omega,
                 hmcsb, reduceDIte]

/-- Universal Theorem 12: LZW sub-block scanner (`scan-lzw-subblocks`) invariants:
    - EOF / exhausted fuel -> `-6`,
    - empty LZW sub-block stream (`sb_len == 0 ∧ frame_lzw < 1`) -> `-8`,
    - clean terminator (`sb_len == 0 ∧ frame_lzw >= 1`) -> advances to `p + 1`, records `total_lzw` & `sb_count`,
    - sub-block storm (`sb_count >= max_sb`) -> `-11`,
    - truncated sub-block (`sb_len > end - p - 1`) -> `-6`,
    - LZW byte cap (`sb_len > max_lzw - total_lzw`) -> `-8`. -/
theorem gif_lzw_subblocks_empty_trunc_cap_storm_universal
    (buf : List Int) (p end_ ml msb sb flzw tlzw rem : Int) (mt : List Int) (hrem : rem ≥ 0) :
    let sl := gif_checked_get_u8_typed buf p
    ((p ≥ end_ ∨ rem ≤ 0) →
      gif_checked_scan_lzw_subblocks_typed buf p end_ ml msb sb flzw tlzw mt rem hrem =
        gif_checked_meta_fail_typed mt (-6)) ∧
    (p < end_ → rem > 0 → sl = 0 → flzw < 1 →
      gif_checked_scan_lzw_subblocks_typed buf p end_ ml msb sb flzw tlzw mt rem hrem =
        gif_checked_meta_fail_typed mt (-8)) ∧
    (p < end_ → rem > 0 → sl = 0 → 1 ≤ flzw →
      gif_checked_scan_lzw_subblocks_typed buf p end_ ml msb sb flzw tlzw mt rem hrem =
        gif_checked_put_i64_typed
          (gif_checked_put_i64_typed (gif_checked_put_i64_typed mt 0 (p + 1)) 7 tlzw) 9 sb) ∧
    (p < end_ → rem > 0 → sl ≠ 0 → sb ≥ msb →
      gif_checked_scan_lzw_subblocks_typed buf p end_ ml msb sb flzw tlzw mt rem hrem =
        gif_checked_meta_fail_typed mt (-11)) ∧
    (p < end_ → rem > 0 → sl ≠ 0 → sb < msb → sl > (end_ - p) - 1 →
      gif_checked_scan_lzw_subblocks_typed buf p end_ ml msb sb flzw tlzw mt rem hrem =
        gif_checked_meta_fail_typed mt (-6)) ∧
    (p < end_ → rem > 0 → sl ≠ 0 → sb < msb → sl ≤ (end_ - p) - 1 → sl > ml - tlzw →
      gif_checked_scan_lzw_subblocks_typed buf p end_ ml msb sb flzw tlzw mt rem hrem =
        gif_checked_meta_fail_typed mt (-8)) := by
  dsimp only
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro heof
    conv => lhs; unfold gif_checked_scan_lzw_subblocks_typed
    rcases heof with hge | hr0
    · simp only [hge, ↓reduceDIte]
    · split
      · rfl
      · simp only [hr0, ↓reduceDIte]
  · intro hlt hrp hs0 hf0
    conv => lhs; unfold gif_checked_scan_lzw_subblocks_typed
    simp only [show ¬ (p ≥ end_) by omega, show ¬ (rem ≤ 0) by omega, hs0, hf0, ↓reduceDIte]
  · intro hlt hrp hs0 hf1
    conv => lhs; unfold gif_checked_scan_lzw_subblocks_typed
    simp only [show ¬ (p ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
               hs0, show ¬ (flzw < 1) by omega, ↓reduceDIte]
  · intro hlt hrp hsne hsb
    conv => lhs; unfold gif_checked_scan_lzw_subblocks_typed
    simp only [show ¬ (p ≥ end_) by omega, show ¬ (rem ≤ 0) by omega, hsne, hsb, ↓reduceDIte]
  · intro hlt hrp hsne hsb htr
    conv => lhs; unfold gif_checked_scan_lzw_subblocks_typed
    simp only [show ¬ (p ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
               hsne, show ¬ (sb ≥ msb) by omega, htr, ↓reduceDIte]
  · intro hlt hrp hsne hsb hntr hcap
    conv => lhs; unfold gif_checked_scan_lzw_subblocks_typed
    simp only [show ¬ (p ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
               hsne, show ¬ (sb ≥ msb) by omega,
               show ¬ (gif_checked_get_u8_typed buf p > (end_ - p) - 1) by omega,
               hcap, ↓reduceDIte]

/-- Universal Theorem 13: Frame count cap (`max-frames` and `FLAG-FORBID-ANIMATION` bit 2) and
    61-bit overflow-safe cumulative decoded pixel cap (`total_px + w * h > max_total_px` via
    `div-pos`) both reject with exact `-9` in `handle-image-block`. -/
theorem gif_frame_count_and_total_pixels_bomb_universal
    (buf : List Int) (cur end_ flags sw sh gct mf mtp ml msb frames tpx tlzw sb fseen : Int)
    (mt : List Int) (h10 : 10 ≤ end_ - cur) :
    let left := gif_checked_get_le16_typed buf (cur + 1)
    let top := gif_checked_get_le16_typed buf (cur + 3)
    let w := gif_checked_get_le16_typed buf (cur + 5)
    let h := gif_checked_get_le16_typed buf (cur + 7)
    let ip := gif_checked_get_u8_typed buf (cur + 9)
    let lct := gif_checked_gif_color_table_entries_typed ip
    let interlace := if aFxAndInt ip 64 = 0 then 0 else 1
    let eff := if (gif_checked_flag_set_p_typed flags 2 && decide (mf > 1)) then 1 else mf
    ¬ (w = 0 ∨ h = 0 ∨ left + w > sw ∨ top + h > sh) →
    ¬ (interlace = 1 ∧ gif_checked_flag_set_p_typed flags 4 = true) →
    ¬ (gct = 0 ∧ lct = 0) →
    (frames ≥ eff →
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-9)) ∧
    (frames < eff →
      h > gif_checked_div_pos_typed (mtp - tpx) w →
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-9)) ∧
    (frames < eff → 0 < w → tpx ≤ mtp → tpx + w * h > mtp →
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-9)) := by
  dsimp only
  intro hrect hint hct
  have hrectb : ((((decide (gif_checked_get_le16_typed buf (cur + 5) = 0)) ||
                   (decide (gif_checked_get_le16_typed buf (cur + 7) = 0))) ||
                   (decide (gif_checked_get_le16_typed buf (cur + 1) +
                            gif_checked_get_le16_typed buf (cur + 5) > sw))) ||
                   (decide (gif_checked_get_le16_typed buf (cur + 3) +
                            gif_checked_get_le16_typed buf (cur + 7) > sh))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hctb : ((decide (gct = 0)) &&
               (decide (gif_checked_gif_color_table_entries_typed
                 (gif_checked_get_u8_typed buf (cur + 9)) = 0))) = false := by
    simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
    by_cases h1 : gct = 0
    · right; intro h2; exact hct ⟨h1, h2⟩
    · left; exact h1
  have hpx_of : frames < (if (gif_checked_flag_set_p_typed flags 2 && decide (mf > 1)) = true
                          then 1 else mf) →
      gif_checked_get_le16_typed buf (cur + 7) >
        gif_checked_div_pos_typed (mtp - tpx) (gif_checked_get_le16_typed buf (cur + 5)) →
      gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
        frames tpx tlzw sb fseen mt = gif_checked_meta_fail_typed mt (-9) := by
    intro hfr hpx
    have hnf : ¬ (frames ≥ if _h : (gif_checked_flag_set_p_typed flags 2 && decide (mf > 1)) = true
                           then 1 else mf) := by
      simp only [dite_eq_ite]; omega
    unfold gif_checked_handle_image_block_typed
    dsimp only
    by_cases h64 : aFxAndInt (gif_checked_get_u8_typed buf (cur + 9)) 64 = 0
    · simp only [show ¬ (end_ - cur < 10) by omega, hrectb, h64, ↓reduceDIte, Bool.false_eq_true]
      simp only [show ((0 : Int) = 1) = False by decide, ↓reduceDIte, Bool.false_eq_true, hctb, hnf, hpx]
      split
      · omega
      · exact congrArg (gif_checked_meta_fail_typed mt) (by omega)
    · have hf4 : gif_checked_flag_set_p_typed flags 4 = false := by
        cases h : gif_checked_flag_set_p_typed flags 4
        · rfl
        · exfalso; exact hint ⟨by simp only [h64, ↓reduceIte], h⟩
      simp only [show ¬ (end_ - cur < 10) by omega, hrectb, h64, show (1 : Int) = 1 from rfl, hf4,
                 Bool.false_eq_true, hctb, hnf, hpx, reduceDIte]
  refine ⟨?_, hpx_of, ?_⟩
  · intro hge
    have hge' : frames ≥ if _h : (gif_checked_flag_set_p_typed flags 2 && decide (mf > 1)) = true
                         then 1 else mf := by
      simp only [dite_eq_ite]; omega
    unfold gif_checked_handle_image_block_typed
    dsimp only
    by_cases h64 : aFxAndInt (gif_checked_get_u8_typed buf (cur + 9)) 64 = 0
    · simp only [show ¬ (end_ - cur < 10) by omega, hrectb, h64, ↓reduceDIte, Bool.false_eq_true]
      simp only [show ((0 : Int) = 1) = False by decide, ↓reduceDIte, Bool.false_eq_true, hctb, hge']
      split
      · omega
      · rfl
    · have hf4 : gif_checked_flag_set_p_typed flags 4 = false := by
        cases h : gif_checked_flag_set_p_typed flags 4
        · rfl
        · exfalso; exact hint ⟨by simp only [h64, ↓reduceIte], h⟩
      simp only [show ¬ (end_ - cur < 10) by omega, hrectb, h64, show (1 : Int) = 1 from rfl, hf4,
                 Bool.false_eq_true, hctb, hge', reduceDIte]
  · intro hfr hw hle hbomb
    have hdp : gif_checked_get_le16_typed buf (cur + 7) >
        gif_checked_div_pos_typed (mtp - tpx) (gif_checked_get_le16_typed buf (cur + 5)) := by
      have hdiv := (gif_bounds_u8_le16_div_pos_universal buf 0 0 0 0 0
        (gif_checked_get_le16_typed buf (cur + 5))
        (gif_checked_get_le16_typed buf (cur + 7)) (mtp - tpx)).2.2.2.2 hw (by omega)
      exact hdiv.2.mpr (by omega)
    exact hpx_of hfr hdp

/-- Universal Theorem 14: Extension policy (`FLAG-FORBID-EXT` bit 8, `FLAG-STRICT-GIF87A` bit 16
    on GIF87a), truncated extension header (`< 2` B -> `-6`), and unknown extension label
    (`∉ {249, 255, 1, 254}` -> `-10`) in `handle-ext-block`. -/
theorem gif_ext_policy_and_unknown_label_universal
    (buf : List Int) (cur end_ flags ver msb sb gce fseen : Int) (mt : List Int) :
    ((gif_checked_flag_set_p_typed flags 8 = true ∨
      (gif_checked_flag_set_p_typed flags 16 = true ∧ ver = 87)) →
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-10)) ∧
    (gif_checked_flag_set_p_typed flags 8 = false →
      ¬ (gif_checked_flag_set_p_typed flags 16 = true ∧ ver = 87) →
      end_ - cur < 2 →
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-6)) ∧
    (gif_checked_flag_set_p_typed flags 8 = false →
      ¬ (gif_checked_flag_set_p_typed flags 16 = true ∧ ver = 87) →
      2 ≤ end_ - cur →
      let lbl := gif_checked_get_u8_typed buf (cur + 1)
      lbl ≠ 249 → lbl ≠ 255 → lbl ≠ 1 → lbl ≠ 254 →
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-10)) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hpol
    unfold gif_checked_handle_ext_block_typed
    have hpb : (if _h : gif_checked_flag_set_p_typed flags 8 = true then true
                else (gif_checked_flag_set_p_typed flags 16 && decide (ver = 87))) = true := by
      rcases hpol with h8 | ⟨h16, hv⟩
      · simp only [h8, ↓reduceDIte]
      · split
        · rfl
        · simp only [h16, hv, decide_true, Bool.and_true]
    simp only [hpb, ↓reduceDIte]
  · intro hf8 h87 hlt2
    unfold gif_checked_handle_ext_block_typed
    have hpb : (if _h : gif_checked_flag_set_p_typed flags 8 = true then true
                else (gif_checked_flag_set_p_typed flags 16 && decide (ver = 87))) = false := by
      simp only [hf8, Bool.false_eq_true, ↓reduceDIte, Bool.and_eq_false_iff, decide_eq_false_iff_not]
      by_cases h16 : gif_checked_flag_set_p_typed flags 16 = true
      · right; intro hv; exact h87 ⟨h16, hv⟩
      · left; exact Bool.eq_false_iff.mpr h16
    simp only [hpb, Bool.false_eq_true, hlt2, ↓reduceDIte]
  · intro hf8 h87 hge2; dsimp only; intro h249 h255 h1 h254
    unfold gif_checked_handle_ext_block_typed
    have hpb : (if _h : gif_checked_flag_set_p_typed flags 8 = true then true
                else (gif_checked_flag_set_p_typed flags 16 && decide (ver = 87))) = false := by
      simp only [hf8, Bool.false_eq_true, ↓reduceDIte, Bool.and_eq_false_iff, decide_eq_false_iff_not]
      by_cases h16 : gif_checked_flag_set_p_typed flags 16 = true
      · right; intro hv; exact h87 ⟨h16, hv⟩
      · left; exact Bool.eq_false_iff.mpr h16
    simp only [hpb, Bool.false_eq_true, show ¬ (end_ - cur < 2) by omega,
               h249, h255, h1, h254, ↓reduceDIte]

/-- Universal Theorem 15: Graphic Control Extension (`0x21 0xF9`) structure and duplicate-GCE
    rejection in `handle-ext-block`:
    - duplicate GCE (`gce_pending == 1`) -> `-10`,
    - size byte `!= 4` -> `-10`, missing `0x00` terminator at `cur + 7` -> `-10`,
    - truncation (`< 3` or `< 8`) -> `-6`,
    - valid GCE -> advances to `cur + 8`, sets `gce_pending = 1`, records `fseen` bits `8 | 32`. -/
theorem gif_ext_gce_structure_and_dup_universal
    (buf : List Int) (cur end_ flags ver msb sb gce fseen : Int) (mt : List Int)
    (hf8 : gif_checked_flag_set_p_typed flags 8 = false)
    (h87 : ¬ (gif_checked_flag_set_p_typed flags 16 = true ∧ ver = 87))
    (hge2 : 2 ≤ end_ - cur)
    (hlbl : gif_checked_get_u8_typed buf (cur + 1) = 249) :
    (gce = 1 →
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-10)) ∧
    (gce ≠ 1 → end_ - cur < 3 →
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-6)) ∧
    (gce ≠ 1 → 3 ≤ end_ - cur → gif_checked_get_u8_typed buf (cur + 2) ≠ 4 →
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-10)) ∧
    (gce ≠ 1 → 3 ≤ end_ - cur → gif_checked_get_u8_typed buf (cur + 2) = 4 → end_ - cur < 8 →
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-6)) ∧
    (gce ≠ 1 → 8 ≤ end_ - cur → gif_checked_get_u8_typed buf (cur + 2) = 4 →
      gif_checked_get_u8_typed buf (cur + 7) ≠ 0 →
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-10)) ∧
    (gce ≠ 1 → 8 ≤ end_ - cur → gif_checked_get_u8_typed buf (cur + 2) = 4 →
      gif_checked_get_u8_typed buf (cur + 7) = 0 → sb ≥ msb →
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-11)) ∧
    (gce ≠ 1 → 8 ≤ end_ - cur → gif_checked_get_u8_typed buf (cur + 2) = 4 →
      gif_checked_get_u8_typed buf (cur + 7) = 0 → sb < msb →
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_put_i64_typed
          (gif_checked_put_i64_typed
            (gif_checked_put_i64_typed
              (gif_checked_put_i64_typed mt 0 (cur + 8)) 4 1) 8 (aFxOrInt (aFxOrInt fseen 8) 32))
          9 (sb + 1)) := by
  have hpb : (if _h : gif_checked_flag_set_p_typed flags 8 = true then true
              else (gif_checked_flag_set_p_typed flags 16 && decide (ver = 87))) = false := by
    simp only [hf8, Bool.false_eq_true, ↓reduceDIte, Bool.and_eq_false_iff, decide_eq_false_iff_not]
    by_cases h16 : gif_checked_flag_set_p_typed flags 16 = true
    · right; intro hv; exact h87 ⟨h16, hv⟩
    · left; exact Bool.eq_false_iff.mpr h16
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hg1
    unfold gif_checked_handle_ext_block_typed
    simp only [hpb, Bool.false_eq_true, show ¬ (end_ - cur < 2) by omega, hlbl, hg1, ↓reduceDIte]
  · intro hgne hlt3
    unfold gif_checked_handle_ext_block_typed
    simp only [hpb, Bool.false_eq_true, show ¬ (end_ - cur < 2) by omega, hlbl, hgne, hlt3, ↓reduceDIte]
  · intro hgne hge3 hsz
    unfold gif_checked_handle_ext_block_typed
    simp only [hpb, Bool.false_eq_true, show ¬ (end_ - cur < 2) by omega, hlbl, hgne,
               show ¬ (end_ - cur < 3) by omega, hsz, decide_false, Bool.not_false, ↓reduceDIte]
  · intro hgne hge3 hsz hlt8
    unfold gif_checked_handle_ext_block_typed
    simp only [hpb, Bool.false_eq_true, show ¬ (end_ - cur < 2) by omega, hlbl, hgne,
               show ¬ (end_ - cur < 3) by omega, hsz, decide_true, Bool.not_true, hlt8, ↓reduceDIte]
  · intro hgne hge8 hsz hterm
    unfold gif_checked_handle_ext_block_typed
    simp only [hpb, Bool.false_eq_true, show ¬ (end_ - cur < 2) by omega, hlbl, hgne,
               show ¬ (end_ - cur < 3) by omega, hsz, decide_true, Bool.not_true,
               show ¬ (end_ - cur < 8) by omega, hterm, decide_false, Bool.not_false, ↓reduceDIte]
  · intro hgne hge8 hsz hterm hsb
    unfold gif_checked_handle_ext_block_typed
    simp only [hpb, Bool.false_eq_true, show ¬ (end_ - cur < 2) by omega, hlbl, hgne,
               show ¬ (end_ - cur < 3) by omega, hsz, decide_true, Bool.not_true,
               show ¬ (end_ - cur < 8) by omega, hterm, hsb, ↓reduceDIte]
  · intro hgne hge8 hsz hterm hsb
    unfold gif_checked_handle_ext_block_typed
    simp only [hpb, Bool.false_eq_true, show ¬ (end_ - cur < 2) by omega, hlbl, hgne,
               show ¬ (end_ - cur < 3) by omega, hsz, decide_true, Bool.not_true,
               show ¬ (end_ - cur < 8) by omega, hterm, show ¬ (sb ≥ msb) by omega, ↓reduceDIte]

/-- Universal Theorem 16: Application (`0xFF`, size `!= 11` -> `-10`, `< 14` -> `-6`) and
    Plain Text (`0x01`, size `!= 12` -> `-10`, `< 15` -> `-6`) header checks in `handle-ext-block`,
    plus `scan-ext-subblocks` storm cap (`sb_count >= max_sb` -> `-11`) and truncation (`-6`). -/
theorem gif_ext_app_plaintext_and_subblock_storm_universal
    (buf : List Int) (cur p end_ flags ver msb sb gce fseen rem : Int) (mt : List Int)
    (hrem : rem ≥ 0)
    (hf8 : gif_checked_flag_set_p_typed flags 8 = false)
    (h87 : ¬ (gif_checked_flag_set_p_typed flags 16 = true ∧ ver = 87)) :
    (3 ≤ end_ - cur → gif_checked_get_u8_typed buf (cur + 1) = 255 →
      gif_checked_get_u8_typed buf (cur + 2) ≠ 11 →
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-10)) ∧
    (3 ≤ end_ - cur → gif_checked_get_u8_typed buf (cur + 1) = 255 →
      gif_checked_get_u8_typed buf (cur + 2) = 11 → end_ - cur < 14 →
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-6)) ∧
    (3 ≤ end_ - cur → gif_checked_get_u8_typed buf (cur + 1) = 1 →
      gif_checked_get_u8_typed buf (cur + 2) ≠ 12 →
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-10)) ∧
    (3 ≤ end_ - cur → gif_checked_get_u8_typed buf (cur + 1) = 1 →
      gif_checked_get_u8_typed buf (cur + 2) = 12 → end_ - cur < 15 →
      gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt =
        gif_checked_meta_fail_typed mt (-6)) ∧
    ((p ≥ end_ ∨ rem ≤ 0) →
      gif_checked_scan_ext_subblocks_typed buf p end_ msb sb mt rem hrem =
        gif_checked_meta_fail_typed mt (-6)) ∧
    (p < end_ → rem > 0 → gif_checked_get_u8_typed buf p = 0 →
      gif_checked_scan_ext_subblocks_typed buf p end_ msb sb mt rem hrem =
        gif_checked_put_i64_typed (gif_checked_put_i64_typed mt 0 (p + 1)) 9 sb) ∧
    (p < end_ → rem > 0 → gif_checked_get_u8_typed buf p ≠ 0 → sb ≥ msb →
      gif_checked_scan_ext_subblocks_typed buf p end_ msb sb mt rem hrem =
        gif_checked_meta_fail_typed mt (-11)) ∧
    (p < end_ → rem > 0 → gif_checked_get_u8_typed buf p ≠ 0 → sb < msb →
      gif_checked_get_u8_typed buf p > (end_ - p) - 1 →
      gif_checked_scan_ext_subblocks_typed buf p end_ msb sb mt rem hrem =
        gif_checked_meta_fail_typed mt (-6)) := by
  have hpb : (if _h : gif_checked_flag_set_p_typed flags 8 = true then true
              else (gif_checked_flag_set_p_typed flags 16 && decide (ver = 87))) = false := by
    simp only [hf8, Bool.false_eq_true, ↓reduceDIte, Bool.and_eq_false_iff, decide_eq_false_iff_not]
    by_cases h16 : gif_checked_flag_set_p_typed flags 16 = true
    · right; intro hv; exact h87 ⟨h16, hv⟩
    · left; exact Bool.eq_false_iff.mpr h16
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hge3 hlbl hsz
    unfold gif_checked_handle_ext_block_typed
    simp only [hpb, Bool.false_eq_true, show ¬ (end_ - cur < 2) by omega, hlbl,
               show ¬ ((255 : Int) = 249) by omega, show ¬ (end_ - cur < 3) by omega,
               hsz, decide_false, Bool.not_false, ↓reduceDIte]
  · intro hge3 hlbl hsz hlt14
    unfold gif_checked_handle_ext_block_typed
    simp only [hpb, Bool.false_eq_true, show ¬ (end_ - cur < 2) by omega, hlbl,
               show ¬ ((255 : Int) = 249) by omega, show ¬ (end_ - cur < 3) by omega,
               hsz, decide_true, Bool.not_true, hlt14, ↓reduceDIte]
  · intro hge3 hlbl hsz
    unfold gif_checked_handle_ext_block_typed
    simp only [hpb, Bool.false_eq_true, show ¬ (end_ - cur < 2) by omega, hlbl,
               show ¬ ((1 : Int) = 249) by omega, show ¬ ((1 : Int) = 255) by omega,
               show ¬ (end_ - cur < 3) by omega, hsz, decide_false, Bool.not_false, ↓reduceDIte]
  · intro hge3 hlbl hsz hlt15
    unfold gif_checked_handle_ext_block_typed
    simp only [hpb, Bool.false_eq_true, show ¬ (end_ - cur < 2) by omega, hlbl,
               show ¬ ((1 : Int) = 249) by omega, show ¬ ((1 : Int) = 255) by omega,
               show ¬ (end_ - cur < 3) by omega, hsz, decide_true, Bool.not_true, hlt15, ↓reduceDIte]
  · intro heof
    conv => lhs; unfold gif_checked_scan_ext_subblocks_typed
    rcases heof with hge | hr0
    · simp only [hge, ↓reduceDIte]
    · split
      · rfl
      · simp only [hr0, ↓reduceDIte]
  · intro hlt hrp hs0
    conv => lhs; unfold gif_checked_scan_ext_subblocks_typed
    simp only [show ¬ (p ≥ end_) by omega, show ¬ (rem ≤ 0) by omega, hs0, ↓reduceDIte]
  · intro hlt hrp hsne hsb
    conv => lhs; unfold gif_checked_scan_ext_subblocks_typed
    simp only [show ¬ (p ≥ end_) by omega, show ¬ (rem ≤ 0) by omega, hsne, hsb, ↓reduceDIte]
  · intro hlt hrp hsne hsb htr
    conv => lhs; unfold gif_checked_scan_ext_subblocks_typed
    simp only [show ¬ (p ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
               hsne, show ¬ (sb ≥ msb) by omega, htr, ↓reduceDIte]

/-- Universal Theorem 17: wrapper equivalence linking `gif-valid?`, `gif-validate`, and
    `gif-validate-into`: `gif-valid?` is `true` iff `gif-validate > 0` (i.e., `consumed_end > 0`
    from `gif-meta-rc (gif-validate-into ... gif-meta-new)`), and `false` on every negative error. -/
theorem gif_valid_iff_validate_pos_universal
    (buf : List Int) (pos end_ flags md mp mf mtp ml msb : Int) :
    gif_checked_gif_validate_typed buf pos end_ flags md mp mf mtp ml msb =
      gif_checked_gif_meta_rc_typed
        (gif_checked_gif_validate_into_typed buf pos end_ flags md mp mf mtp ml msb
          gif_checked_gif_meta_new_typed) ∧
    (gif_checked_gif_valid_p_typed buf pos end_ flags md mp mf mtp ml msb = true ↔
      gif_checked_gif_validate_typed buf pos end_ flags md mp mf mtp ml msb > 0) ∧
    (gif_checked_gif_valid_p_typed buf pos end_ flags md mp mf mtp ml msb = false ↔
      gif_checked_gif_validate_typed buf pos end_ flags md mp mf mtp ml msb ≤ 0) := by
  refine ⟨rfl, ?_, ?_⟩
  · simp only [gif_checked_gif_valid_p_typed, decide_eq_true_eq]
  · simp only [gif_checked_gif_valid_p_typed, decide_eq_false_iff_not]; omega

/-- Universal Theorem 18: `gif-encode-1x1-size = 35`, exact `-1`/`-13`/`35` specification of
    `gif-encode-1x1-check`, and universal guarantee that `gif-encode-1x1-into` leaves `dst`
    completely untouched on any invalid RGB/bounds (`-1`) or undersized buffer (`-13`). -/
theorem gif_encode_1x1_bounds_and_untouched_universal
    (r g b dst_len wp : Int) (dst : List Int) :
    gif_checked_gif_encode_1x1_size_typed = 35 ∧
    ((r < 0 ∨ r > 255 ∨ g < 0 ∨ g > 255 ∨ b < 0 ∨ b > 255 ∨
      dst_len < 0 ∨ wp < 0 ∨ wp > dst_len) →
      gif_checked_gif_encode_1x1_check_typed r g b dst_len wp = -1) ∧
    (0 ≤ r → r ≤ 255 → 0 ≤ g → g ≤ 255 → 0 ≤ b → b ≤ 255 →
      0 ≤ dst_len → 0 ≤ wp → wp ≤ dst_len → dst_len - wp < 35 →
      gif_checked_gif_encode_1x1_check_typed r g b dst_len wp = -13) ∧
    (0 ≤ r → r ≤ 255 → 0 ≤ g → g ≤ 255 → 0 ≤ b → b ≤ 255 →
      0 ≤ dst_len → 0 ≤ wp → wp ≤ dst_len → 35 ≤ dst_len - wp →
      gif_checked_gif_encode_1x1_check_typed r g b dst_len wp = 35) ∧
    (gif_checked_gif_encode_1x1_check_typed r g b (aU8VecLenTyped dst) wp < 0 →
      gif_checked_gif_encode_1x1_into_typed r g b dst wp = dst) ∧
    (aU8VecLenTyped dst - wp < 35 →
      gif_checked_gif_encode_1x1_into_typed r g b dst wp = dst) := by
  refine ⟨rfl, ?_, ?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold gif_checked_gif_encode_1x1_check_typed gif_checked_u8_ok_p_typed
    have hcond : (if _h : (!((decide (r ≥ 0)) && (decide (r ≤ 255)))) then true
      else (if _h : (!((decide (g ≥ 0)) && (decide (g ≤ 255)))) then true
      else (if _h : (!((decide (b ≥ 0)) && (decide (b ≤ 255)))) then true
      else (if _h : dst_len < 0 then true
      else (if _h : wp < 0 then true else (decide (wp > dst_len))))))) = true := by
      rcases hbad with h | h | h | h | h | h | h | h | h
      · simp only [show ¬ (r ≥ 0) by omega, decide_false, Bool.false_and, Bool.not_false, ↓reduceDIte]
      · simp only [show ¬ (r ≤ 255) by omega, decide_false, Bool.and_false, Bool.not_false, ↓reduceDIte]
      · split
        · rfl
        · simp only [show ¬ (g ≥ 0) by omega, decide_false, Bool.false_and, Bool.not_false, ↓reduceDIte]
      · split
        · rfl
        · simp only [show ¬ (g ≤ 255) by omega, decide_false, Bool.and_false, Bool.not_false, ↓reduceDIte]
      · repeat (first | rfl | (simp only [show ¬ (b ≥ 0) by omega, decide_false, Bool.false_and, Bool.not_false, ↓reduceDIte]) | split)
      · repeat (first | rfl | (simp only [show ¬ (b ≤ 255) by omega, decide_false, Bool.and_false, Bool.not_false, ↓reduceDIte]) | split)
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]) | split)
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]) | split)
      · repeat (first | rfl | (rw [decide_eq_true h]) | split)
    simp only [hcond, ↓reduceDIte]
  · intro hr0 hr1 hg0 hg1 hb0 hb1 hl0 hw0 hwl hshort
    unfold gif_checked_gif_encode_1x1_check_typed gif_checked_u8_ok_p_typed
    simp only [show r ≥ 0 by omega, show r ≤ 255 by omega,
               show g ≥ 0 by omega, show g ≤ 255 by omega,
               show b ≥ 0 by omega, show b ≤ 255 by omega,
               show ¬ (dst_len < 0) by omega, show ¬ (wp < 0) by omega,
               show ¬ (wp > dst_len) by omega,
               decide_true, decide_false, Bool.and_true, Bool.not_true,
               Bool.false_eq_true, hshort, ↓reduceDIte]
  · intro hr0 hr1 hg0 hg1 hb0 hb1 hl0 hw0 hwl hfit
    unfold gif_checked_gif_encode_1x1_check_typed gif_checked_u8_ok_p_typed
    simp only [show r ≥ 0 by omega, show r ≤ 255 by omega,
               show g ≥ 0 by omega, show g ≤ 255 by omega,
               show b ≥ 0 by omega, show b ≤ 255 by omega,
               show ¬ (dst_len < 0) by omega, show ¬ (wp < 0) by omega,
               show ¬ (wp > dst_len) by omega,
               show ¬ (dst_len - wp < 35) by omega,
               decide_true, decide_false, Bool.and_true, Bool.not_true,
               Bool.false_eq_true, ↓reduceDIte]
  · intro hneg
    unfold gif_checked_gif_encode_1x1_into_typed
    simp only [hneg, ↓reduceDIte]
  · intro hshort
    have hneg : gif_checked_gif_encode_1x1_check_typed r g b (aU8VecLenTyped dst) wp < 0 := by
      unfold gif_checked_gif_encode_1x1_check_typed
      by_cases hc : (if _h : (!(gif_checked_u8_ok_p_typed r)) then true
        else (if _h : (!(gif_checked_u8_ok_p_typed g)) then true
        else (if _h : (!(gif_checked_u8_ok_p_typed b)) then true
        else (if _h : aU8VecLenTyped dst < 0 then true
        else (if _h : wp < 0 then true else (decide (wp > aU8VecLenTyped dst))))))) = true
      · simp only [hc, ↓reduceDIte]; omega
      · simp only [hc, Bool.false_eq_true, hshort, ↓reduceDIte]; omega
    unfold gif_checked_gif_encode_1x1_into_typed
    simp only [hneg, ↓reduceDIte]

/-- Universal Theorem 19: `gif-encode-rect-size` invalid-dim rejection (`-1`) and positive-size
    formula, exact `-1`/`-13`/`sz` specification of `gif-encode-rect-check`, and universal
    guarantee that `gif-encode-rect-into` leaves `dst` completely untouched on any error. -/
theorem gif_encode_rect_size_check_and_untouched_universal
    (w h r0 g0 b0 r1 g1 b1 plen dst_len wp : Int) (pixels dst : List Int) :
    ((w < 1 ∨ w > 65535 ∨ h < 1 ∨ h > 65535) →
      gif_checked_gif_encode_rect_size_typed w h = -1) ∧
    (1 ≤ w → w ≤ 65535 → 1 ≤ h → h ≤ 65535 →
      gif_checked_gif_encode_rect_size_typed w h ≥ 32) ∧
    ((gif_checked_gif_encode_rect_size_typed w h < 0 ∨
      gif_checked_u8_ok_p_typed r0 = false ∨ gif_checked_u8_ok_p_typed g0 = false ∨
      gif_checked_u8_ok_p_typed b0 = false ∨ gif_checked_u8_ok_p_typed r1 = false ∨
      gif_checked_u8_ok_p_typed g1 = false ∨ gif_checked_u8_ok_p_typed b1 = false ∨
      plen < w * h ∨ dst_len < 0 ∨ wp < 0 ∨ wp > dst_len) →
      gif_checked_gif_encode_rect_check_typed w h r0 g0 b0 r1 g1 b1 plen dst_len wp = -1) ∧
    (0 ≤ gif_checked_gif_encode_rect_size_typed w h →
      gif_checked_u8_ok_p_typed r0 = true → gif_checked_u8_ok_p_typed g0 = true →
      gif_checked_u8_ok_p_typed b0 = true → gif_checked_u8_ok_p_typed r1 = true →
      gif_checked_u8_ok_p_typed g1 = true → gif_checked_u8_ok_p_typed b1 = true →
      w * h ≤ plen → 0 ≤ dst_len → 0 ≤ wp → wp ≤ dst_len →
      dst_len - wp < gif_checked_gif_encode_rect_size_typed w h →
      gif_checked_gif_encode_rect_check_typed w h r0 g0 b0 r1 g1 b1 plen dst_len wp = -13) ∧
    (0 ≤ gif_checked_gif_encode_rect_size_typed w h →
      gif_checked_u8_ok_p_typed r0 = true → gif_checked_u8_ok_p_typed g0 = true →
      gif_checked_u8_ok_p_typed b0 = true → gif_checked_u8_ok_p_typed r1 = true →
      gif_checked_u8_ok_p_typed g1 = true → gif_checked_u8_ok_p_typed b1 = true →
      w * h ≤ plen → 0 ≤ dst_len → 0 ≤ wp → wp ≤ dst_len →
      gif_checked_gif_encode_rect_size_typed w h ≤ dst_len - wp →
      gif_checked_gif_encode_rect_check_typed w h r0 g0 b0 r1 g1 b1 plen dst_len wp =
        gif_checked_gif_encode_rect_size_typed w h) ∧
    (gif_checked_gif_encode_rect_check_typed w h r0 g0 b0 r1 g1 b1
        (aU8VecLenTyped pixels) (aU8VecLenTyped dst) wp < 0 →
      gif_checked_gif_encode_rect_into_typed w h r0 g0 b0 r1 g1 b1 pixels dst wp = dst) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold gif_checked_gif_encode_rect_size_typed
    have hb : ((((decide (w < 1)) || (decide (w > 65535))) ||
                (decide (h < 1))) || (decide (h > 65535))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hb, ↓reduceDIte]
  · intro hw1 hw2 hh1 hh2
    unfold gif_checked_gif_encode_rect_size_typed gif_checked_rect_lzw_bytes_typed
    have hb : ((((decide (w < 1)) || (decide (w > 65535))) ||
                (decide (h < 1))) || (decide (h > 65535))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hb, Bool.false_eq_true, ↓reduceDIte]
    have hn : 1 ≤ w * h := Int.mul_pos (by omega) (by omega)
    have hnc : 0 ≤ Int.fdiv (w * h + 1) 2 := by
      rw [fdiv_nonneg_eq_ediv _ 2 (by omega) (by omega)]; omega
    have hlb : 0 ≤ Int.fdiv ((Int.fdiv (w * h + 1) 2 + w * h + 1) * 3 + 7) 8 := by
      rw [fdiv_nonneg_eq_ediv _ 8 (by omega) (by omega)]; omega
    have hsb : 0 ≤ Int.fdiv (Int.fdiv ((Int.fdiv (w * h + 1) 2 + w * h + 1) * 3 + 7) 8 + 254) 255 := by
      rw [fdiv_nonneg_eq_ediv _ 255 (by omega) (by omega)]; omega
    omega
  · intro hbad
    unfold gif_checked_gif_encode_rect_check_typed
    dsimp only
    have hcond : (if _h : gif_checked_gif_encode_rect_size_typed w h < 0 then true
      else (if _h : (!(gif_checked_u8_ok_p_typed r0)) then true
      else (if _h : (!(gif_checked_u8_ok_p_typed g0)) then true
      else (if _h : (!(gif_checked_u8_ok_p_typed b0)) then true
      else (if _h : (!(gif_checked_u8_ok_p_typed r1)) then true
      else (if _h : (!(gif_checked_u8_ok_p_typed g1)) then true
      else (if _h : (!(gif_checked_u8_ok_p_typed b1)) then true
      else (if _h : plen < w * h then true
      else (if _h : dst_len < 0 then true
      else (if _h : wp < 0 then true else (decide (wp > dst_len)))))))))))) = true := by
      rcases hbad with h | h | h | h | h | h | h | h | h | h | h
      · simp only [h, ↓reduceDIte]
      · repeat (first | rfl | (simp only [h, Bool.not_false, ↓reduceDIte]) | split)
      · repeat (first | rfl | (simp only [h, Bool.not_false, ↓reduceDIte]) | split)
      · repeat (first | rfl | (simp only [h, Bool.not_false, ↓reduceDIte]) | split)
      · repeat (first | rfl | (simp only [h, Bool.not_false, ↓reduceDIte]) | split)
      · repeat (first | rfl | (simp only [h, Bool.not_false, ↓reduceDIte]) | split)
      · repeat (first | rfl | (simp only [h, Bool.not_false, ↓reduceDIte]) | split)
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]) | split)
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]) | split)
      · repeat (first | rfl | (simp only [h, ↓reduceDIte]) | split)
      · repeat (first | rfl | (rw [decide_eq_true h]) | split)
    simp only [hcond, ↓reduceDIte]
  · intro hsz hr0 hg0 hb0 hr1 hg1 hb1 hpl hl0 hw0 hwl hshort
    unfold gif_checked_gif_encode_rect_check_typed
    dsimp only
    simp only [show ¬ (gif_checked_gif_encode_rect_size_typed w h < 0) by omega,
               hr0, hg0, hb0, hr1, hg1, hb1, Bool.not_true,
               show ¬ (plen < w * h) by omega, show ¬ (dst_len < 0) by omega,
               show ¬ (wp < 0) by omega, show ¬ (wp > dst_len) by omega,
               decide_false, Bool.false_eq_true, hshort, ↓reduceDIte]
  · intro hsz hr0 hg0 hb0 hr1 hg1 hb1 hpl hl0 hw0 hwl hfit
    unfold gif_checked_gif_encode_rect_check_typed
    dsimp only
    simp only [show ¬ (gif_checked_gif_encode_rect_size_typed w h < 0) by omega,
               hr0, hg0, hb0, hr1, hg1, hb1, Bool.not_true,
               show ¬ (plen < w * h) by omega, show ¬ (dst_len < 0) by omega,
               show ¬ (wp < 0) by omega, show ¬ (wp > dst_len) by omega,
               show ¬ (dst_len - wp < gif_checked_gif_encode_rect_size_typed w h) by omega,
               decide_false, Bool.false_eq_true, ↓reduceDIte]
  · intro hneg
    unfold gif_checked_gif_encode_rect_into_typed
    simp only [hneg, ↓reduceDIte]

/-- Universal Theorem 20: Immediate fail-closed error propagation in `scan-blocks-loop` and
    `gif-validate-into`: whenever `handle-image-block`, `handle-ext-block`, or `parse-lsd-core`
    returns a negative `gif-meta-rc`, the outer validator returns that exact failure `meta`
    immediately without further block scanning. -/
theorem gif_scan_blocks_error_propagation_universal
    (buf : List Int) (pos cur end_ flags ver sw sh gct md mp mf mtp ml msb frames tpx tlzw sb gce fseen rem : Int)
    (mt : List Int) (hrem : rem ≥ 0) :
    (cur < end_ → rem > 0 → gif_checked_get_u8_typed buf cur = 44 →
      let m1 := gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
                  frames tpx tlzw sb fseen mt
      gif_checked_gif_meta_rc_typed m1 < 0 →
      gif_checked_scan_blocks_loop_typed buf cur end_ flags ver sw sh gct mf mtp ml msb
        frames tpx tlzw sb gce fseen mt rem hrem = m1) ∧
    (cur < end_ → rem > 0 → gif_checked_get_u8_typed buf cur = 33 →
      let m1 := gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt
      gif_checked_gif_meta_rc_typed m1 < 0 →
      gif_checked_scan_blocks_loop_typed buf cur end_ flags ver sw sh gct mf mtp ml msb
        frames tpx tlzw sb gce fseen mt rem hrem = m1) ∧
    (10 ≤ aI64VecLenTyped mt →
      gif_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_ = true →
      gif_checked_gif_flags_valid_p_typed flags = true →
      0 ≤ md → 0 ≤ mp → 0 ≤ mf → 0 ≤ mtp → 0 ≤ ml → 0 ≤ msb →
      let m0 := gif_checked_parse_lsd_core_typed buf pos end_ md mp mt
      gif_checked_gif_meta_rc_typed m0 < 0 →
      gif_checked_gif_validate_into_typed buf pos end_ flags md mp mf mtp ml msb mt = m0) := by
  refine ⟨?_, ?_, ?_⟩
  · intro hlt hrp h44; dsimp only; intro hneg
    conv => lhs; unfold gif_checked_scan_blocks_loop_typed
    simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
               h44, show ¬ ((44 : Int) = 59) by omega, hneg, ↓reduceDIte]
  · intro hlt hrp h33; dsimp only; intro hneg
    conv => lhs; unfold gif_checked_scan_blocks_loop_typed
    simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega,
               h33, show ¬ ((33 : Int) = 59) by omega, show ¬ ((33 : Int) = 44) by omega,
               hneg, ↓reduceDIte]
  · intro hm hcb hfl hmd hmp hmf hmtp hml hmsb; dsimp only; intro hneg
    unfold gif_checked_gif_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfl, Bool.not_true,
               show ¬ (md < 0) by omega, show ¬ (mp < 0) by omega,
               show ¬ (mf < 0) by omega, show ¬ (mtp < 0) by omega,
               show ¬ (ml < 0) by omega, show ¬ (msb < 0) by omega,
               decide_false, Bool.false_eq_true, hneg, ↓reduceDIte]

/-! ## Section 3: Concrete End-to-End Witness Theorems (Theorems 21..23)
    Note: Concrete witness buffers are wrapped via `private theorem ..._exists` +
    `private noncomputable def ... := Classical.choose ...` and evaluated via targeted
    single-step unfolding so WHNF never explodes and compile time stays well under 20 s. -/

private theorem scan_lzw_step_nz (buf : List Int) (p end_ ml msb sb flzw tlzw rem : Int)
    (mt : List Int) (hrem : rem ≥ 0) (hlt : p < end_) (hrp : rem > 0)
    (hsnz : gif_checked_get_u8_typed buf p ≠ 0) (hsb : sb < msb)
    (hntr : gif_checked_get_u8_typed buf p ≤ (end_ - p) - 1)
    (hncap : gif_checked_get_u8_typed buf p ≤ ml - tlzw) :
    gif_checked_scan_lzw_subblocks_typed buf p end_ ml msb sb flzw tlzw mt rem hrem =
      gif_checked_scan_lzw_subblocks_typed buf ((p + 1) + gif_checked_get_u8_typed buf p) end_ ml msb
        (sb + 1) (flzw + gif_checked_get_u8_typed buf p) (tlzw + gif_checked_get_u8_typed buf p)
        mt (rem - 1) (by omega) := by
  conv => lhs; unfold gif_checked_scan_lzw_subblocks_typed
  simp only [show ¬ (p ≥ end_) by omega, show ¬ (rem ≤ 0) by omega, hsnz,
             show ¬ (sb ≥ msb) by omega,
             show ¬ (gif_checked_get_u8_typed buf p > (end_ - p) - 1) by omega,
             show ¬ (gif_checked_get_u8_typed buf p > ml - tlzw) by omega, ↓reduceDIte]

private theorem scan_ext_step_nz (buf : List Int) (p end_ msb sb rem : Int)
    (mt : List Int) (hrem : rem ≥ 0) (hlt : p < end_) (hrp : rem > 0)
    (hsnz : gif_checked_get_u8_typed buf p ≠ 0) (hsb : sb < msb)
    (hntr : gif_checked_get_u8_typed buf p ≤ (end_ - p) - 1) :
    gif_checked_scan_ext_subblocks_typed buf p end_ msb sb mt rem hrem =
      gif_checked_scan_ext_subblocks_typed buf ((p + 1) + gif_checked_get_u8_typed buf p) end_ msb
        (sb + 1) mt (rem - 1) (by omega) := by
  conv => lhs; unfold gif_checked_scan_ext_subblocks_typed
  simp only [show ¬ (p ≥ end_) by omega, show ¬ (rem ≤ 0) by omega, hsnz,
             show ¬ (sb ≥ msb) by omega,
             show ¬ (gif_checked_get_u8_typed buf p > (end_ - p) - 1) by omega, ↓reduceDIte]

private theorem scan_blocks_step_img
    (buf : List Int) (cur end_ flags ver sw sh gct mf mtp ml msb frames tpx tlzw sb gce fseen rem : Int)
    (mt m1 : List Int) (hrem : rem ≥ 0) (hlt : cur < end_) (hrp : rem > 0)
    (h44 : gif_checked_get_u8_typed buf cur = 44)
    (hm1 : gif_checked_handle_image_block_typed buf cur end_ flags sw sh gct mf mtp ml msb
             frames tpx tlzw sb fseen mt = m1)
    (hrc : ¬ (gif_checked_gif_meta_rc_typed m1 < 0)) :
    gif_checked_scan_blocks_loop_typed buf cur end_ flags ver sw sh gct mf mtp ml msb
      frames tpx tlzw sb gce fseen mt rem hrem =
    gif_checked_scan_blocks_loop_typed buf (gif_checked_gif_meta_rc_typed m1) end_ flags ver sw sh
      gct mf mtp ml msb (frames + 1) (gif_checked_get_i64_typed m1 5)
      (gif_checked_get_i64_typed m1 7) (gif_checked_get_i64_typed m1 9) 0
      (gif_checked_get_i64_typed m1 8) m1 (rem - 1) (by omega) := by
  conv => lhs; unfold gif_checked_scan_blocks_loop_typed
  simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega, h44,
             show ¬ ((44 : Int) = 59) by omega, hm1, hrc, ↓reduceDIte]

private theorem scan_blocks_step_ext
    (buf : List Int) (cur end_ flags ver sw sh gct mf mtp ml msb frames tpx tlzw sb gce fseen rem : Int)
    (mt m1 : List Int) (hrem : rem ≥ 0) (hlt : cur < end_) (hrp : rem > 0)
    (h33 : gif_checked_get_u8_typed buf cur = 33)
    (hm1 : gif_checked_handle_ext_block_typed buf cur end_ flags ver msb sb gce fseen mt = m1)
    (hrc : ¬ (gif_checked_gif_meta_rc_typed m1 < 0)) :
    gif_checked_scan_blocks_loop_typed buf cur end_ flags ver sw sh gct mf mtp ml msb
      frames tpx tlzw sb gce fseen mt rem hrem =
    gif_checked_scan_blocks_loop_typed buf (gif_checked_gif_meta_rc_typed m1) end_ flags ver sw sh
      gct mf mtp ml msb frames tpx tlzw (gif_checked_get_i64_typed m1 9)
      (gif_checked_get_i64_typed m1 4) (gif_checked_get_i64_typed m1 8) m1 (rem - 1) (by omega) := by
  conv => lhs; unfold gif_checked_scan_blocks_loop_typed
  simp only [show ¬ (cur ≥ end_) by omega, show ¬ (rem ≤ 0) by omega, h33,
             show ¬ ((33 : Int) = 59) by omega, show ¬ ((33 : Int) = 44) by omega,
             hm1, hrc, ↓reduceDIte]

private theorem encode_lzw_step_done (pixels dst : List Int) (i n phase wp sr bl bb bits rem : Int)
    (hrem : rem ≥ 0) (hd : i ≥ n) :
    gif_checked_encode_lzw_loop_typed pixels i n phase dst wp sr bl bb bits rem hrem =
      gif_checked_finish_lzw_stream_typed dst wp sr bl bb bits := by
  conv => lhs; unfold gif_checked_encode_lzw_loop_typed
  simp only [hd, ↓reduceDIte]

private theorem encode_lzw_step_no_emit (pixels dst : List Int) (i n phase wp sr bl bb bits rem : Int)
    (hrem : rem ≥ 0) (hlt : ¬ (i ≥ n)) (hrp : ¬ (rem ≤ 0)) (hbits : ¬ (bits + 3 ≥ 8)) :
    gif_checked_encode_lzw_loop_typed pixels i n phase dst wp sr bl bb bits rem hrem =
      let code := if phase = 0 then 4 else aFxAndInt (gif_checked_get_u8_typed pixels i) 1
      let ni := if phase = 0 then i else i + 1
      let nphase := if phase = 0 then 1 else if phase = 1 then 2 else 0
      gif_checked_encode_lzw_loop_typed pixels ni n nphase dst wp sr bl
        (bb + code * gif_checked_pow2_u3_typed bits) (bits + 3) (rem - 1) (by omega) := by
  conv => lhs; unfold gif_checked_encode_lzw_loop_typed
  simp only [hlt, hrp, hbits, ↓reduceDIte, dite_eq_ite]

private theorem encode_lzw_step_emit (pixels dst : List Int) (i n phase wp sr bl bb bits rem : Int)
    (hrem : rem ≥ 0) (hlt : ¬ (i ≥ n)) (hrp : ¬ (rem ≤ 0)) (hbits : bits + 3 ≥ 8) :
    gif_checked_encode_lzw_loop_typed pixels i n phase dst wp sr bl bb bits rem hrem =
      let code := if phase = 0 then 4 else aFxAndInt (gif_checked_get_u8_typed pixels i) 1
      let ni := if phase = 0 then i else i + 1
      let nphase := if phase = 0 then 1 else if phase = 1 then 2 else 0
      let bb1 := bb + code * gif_checked_pow2_u3_typed bits
      gif_checked_encode_lzw_loop_typed pixels ni n nphase
        (gif_checked_emit_sb_byte_typed dst wp sr bl (Int.fmod bb1 256))
        (gif_checked_next_sb_wp_typed wp sr)
        (gif_checked_next_sb_rem_typed sr bl)
        (bl - 1) (Int.fdiv bb1 256) ((bits + 3) - 8) (rem - 1) (by omega) := by
  conv => lhs; unfold gif_checked_encode_lzw_loop_typed
  simp only [hlt, hrp, hbits, ↓reduceDIte, dite_eq_ite]

private theorem write_hdr_2color_eval (dst d0 d3 d7 : List Int) (p w h r0 g0 b0 r1 g1 b1 : Int)
    (h0 : gif_checked_put_u8_typed (gif_checked_put_u8_typed (gif_checked_put_u8_typed
            (gif_checked_put_u8_typed (gif_checked_put_u8_typed (gif_checked_put_u8_typed
              dst p 71) (p + 1) 73) (p + 2) 70) (p + 3) 56) (p + 4) 57) (p + 5) 97 = d0)
    (h3 : gif_checked_put_u8_typed (gif_checked_put_u8_typed (gif_checked_put_u8_typed
            (gif_checked_put_u8_typed (gif_checked_put_u8_typed (gif_checked_put_u8_typed
              (gif_checked_put_le16_typed (gif_checked_put_le16_typed
                d0 (p + 6) w) (p + 8) h)
              (p + 10) 128) (p + 11) 0) (p + 12) 0)
            (p + 13) r0) (p + 14) g0) (p + 15) b0 = d3)
    (h7 : gif_checked_put_u8_typed (gif_checked_put_le16_typed (gif_checked_put_le16_typed
            (gif_checked_put_le16_typed (gif_checked_put_le16_typed (gif_checked_put_u8_typed
              (gif_checked_put_u8_typed (gif_checked_put_u8_typed (gif_checked_put_u8_typed
                d3 (p + 16) r1) (p + 17) g1) (p + 18) b1)
              (p + 19) 44) (p + 20) 0) (p + 22) 0)
            (p + 24) w) (p + 26) h) (p + 28) 0 = d7) :
    gif_checked_write_gif_header_2color_typed dst p w h r0 g0 b0 r1 g1 b1 = d7 := by
  unfold gif_checked_write_gif_header_2color_typed
  dsimp only
  rw [h0, h3, h7]

private def gif1x1ExpectedBytes : List Int :=
  [71, 73, 70, 56, 57, 97,
   1, 0, 1, 0, 128, 0, 0,
   255, 128, 64, 0, 0, 0,
   44, 0, 0, 0, 0, 1, 0, 1, 0, 0,
   2, 2, 68, 1, 0, 59]

private def gif1x1D0 : List Int :=
  [71, 73, 70, 56, 57, 97] ++ List.replicate 29 170

private def gif1x1D3 : List Int :=
  [71, 73, 70, 56, 57, 97, 1, 0, 1, 0, 128, 0, 0, 255, 128, 64] ++ List.replicate 19 170

private def gif1x1D7 : List Int :=
  [71, 73, 70, 56, 57, 97, 1, 0, 1, 0, 128, 0, 0, 255, 128, 64,
   0, 0, 0, 44, 0, 0, 0, 0, 1, 0, 1, 0, 0] ++ List.replicate 6 170

/-- Concrete Witness Theorem 21: Canonical `gif-encode-1x1-into` over a `0xAA`-filled (`170`)
    35-byte buffer produces the exact 35-byte GIF89a wire stream, preserves `0xAA` prefix canary
    bytes at `wp = 5`, and round-trips through `gif-validate-into` with exact 10-slot metadata
    `[35, 89, 1, 1, 1, 1, 2, 2, 1, 35]` (`rc = 35 > 0`, `gif-valid? = true`). -/
theorem witness_gif_encode_1x1_roundtrip :
    let enc := gif_checked_gif_encode_1x1_into_typed 255 128 64 (List.replicate 35 170) 0
    let enc_off := gif_checked_gif_encode_1x1_into_typed 255 128 64 (List.replicate 40 170) 5
    let mt := gif_checked_gif_validate_into_typed enc 0 35 0 64 4096 16 4096 1024 64
                gif_checked_gif_meta_new_typed
    enc.length = 35 ∧
    gif_checked_get_u8_typed enc_off 0 = 170 ∧
    gif_checked_get_u8_typed enc_off 4 = 170 ∧
    gif_checked_gif_has_magic_p_typed enc_off 5 40 = true ∧
    mt = [35, 89, 1, 1, 1, 1, 2, 2, 1, 35] ∧
    gif_checked_gif_valid_p_typed enc 0 35 0 64 4096 16 4096 1024 64 = true := by
  have henc : gif_checked_gif_encode_1x1_into_typed 255 128 64 (List.replicate 35 170) 0 =
      gif1x1ExpectedBytes := by
    unfold gif_checked_gif_encode_1x1_into_typed
    have hchk : ¬ (gif_checked_gif_encode_1x1_check_typed 255 128 64
        (aU8VecLenTyped (List.replicate 35 170)) 0 < 0) := by decide
    simp only [hchk, ↓reduceDIte]
    rw [write_hdr_2color_eval _ gif1x1D0 gif1x1D3 gif1x1D7 0 1 1 255 128 64 0 0 0 (by decide) (by decide) (by decide)]
    decide
  have henc_off5 : gif_checked_gif_encode_1x1_into_typed 255 128 64 (List.replicate 40 170) 5 =
      List.replicate 5 170 ++ gif1x1ExpectedBytes := by
    unfold gif_checked_gif_encode_1x1_into_typed
    have hchk : ¬ (gif_checked_gif_encode_1x1_check_typed 255 128 64
        (aU8VecLenTyped (List.replicate 40 170)) 5 < 0) := by decide
    simp only [hchk, ↓reduceDIte]
    rw [write_hdr_2color_eval _ (List.replicate 5 170 ++ gif1x1D0) (List.replicate 5 170 ++ gif1x1D3)
          (List.replicate 5 170 ++ gif1x1D7) 5 1 1 255 128 64 0 0 0 (by decide) (by decide) (by decide)]
    decide
  have hval : gif_checked_gif_validate_into_typed gif1x1ExpectedBytes 0 35 0 64 4096 16 4096 1024 64
      gif_checked_gif_meta_new_typed = [35, 89, 1, 1, 1, 1, 2, 2, 1, 35] := by
    have hlsd : gif_checked_parse_lsd_core_typed gif1x1ExpectedBytes 0 35 64 4096
        gif_checked_gif_meta_new_typed = [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] := by decide
    have hlzw : gif_checked_scan_lzw_start_typed gif1x1ExpectedBytes 30 35 1024 64 0 0
        [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] = [34, 89, 1, 1, 0, 0, 2, 2, 1, 1] := by
      unfold gif_checked_scan_lzw_start_typed
      simp only [show ¬ ((30 : Int) > 35) by omega, ↓reduceDIte]
      rw [scan_lzw_step_nz gif1x1ExpectedBytes 30 35 1024 64 0 0 0 _ _ (by omega)
            (by omega) (by omega) (by decide) (by omega) (by decide) (by decide)]
      have h30 : gif_checked_get_u8_typed gif1x1ExpectedBytes 30 = 2 := by decide
      simp only [h30]
      rw [show (30 : Int) + 1 + 2 = 33 by omega, show (0 : Int) + 1 = 1 by omega,
          show (0 : Int) + 2 = 2 by omega]
      have hdone := (gif_lzw_subblocks_empty_trunc_cap_storm_universal gif1x1ExpectedBytes 33 35
        1024 64 1 2 2 ((35 - 30) + 1 - 1) [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] (by omega)).2.2.1
        (by omega) (by omega) (by decide) (by omega)
      rw [hdone]; decide
    have himg : gif_checked_handle_image_block_typed gif1x1ExpectedBytes 19 35 0 1 1 2 16 4096
        1024 64 0 0 0 0 1 [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] =
        [34, 89, 1, 1, 0, 1, 2, 2, 1, 1] := by
      unfold gif_checked_handle_image_block_typed
      dsimp only
      have hlct : gif_checked_gif_color_table_entries_typed
          (gif_checked_get_u8_typed gif1x1ExpectedBytes (19 + 9)) = 0 := by decide
      simp only [hlct, show ¬ ((35 : Int) - 19 < 10) by omega,
                 show ((((decide (gif_checked_get_le16_typed gif1x1ExpectedBytes (19 + 5) = 0)) ||
                         (decide (gif_checked_get_le16_typed gif1x1ExpectedBytes (19 + 7) = 0))) ||
                         (decide (gif_checked_get_le16_typed gif1x1ExpectedBytes (19 + 1) +
                                  gif_checked_get_le16_typed gif1x1ExpectedBytes (19 + 5) > 1))) ||
                         (decide (gif_checked_get_le16_typed gif1x1ExpectedBytes (19 + 3) +
                                  gif_checked_get_le16_typed gif1x1ExpectedBytes (19 + 7) > 1))) = false by decide,
                 show aFxAndInt (gif_checked_get_u8_typed gif1x1ExpectedBytes (19 + 9)) 64 = 0 by decide,
                 show ¬ ((0 : Int) = 1) by omega,
                 show ((decide ((2 : Int) = 0)) && decide ((0 : Int) = 0)) = false by decide,
                 show (gif_checked_flag_set_p_typed 0 2 && decide ((16 : Int) > 1)) = false by decide,
                 show ¬ ((0 : Int) ≥ 16) by omega,
                 show ¬ (gif_checked_get_le16_typed gif1x1ExpectedBytes (19 + 7) >
                         gif_checked_div_pos_typed (4096 - 0)
                           (gif_checked_get_le16_typed gif1x1ExpectedBytes (19 + 5))) by decide,
                 show ¬ ((35 : Int) - (19 + 10) < 3 * 0) by omega,
                 show ¬ ((19 : Int) + 10 + 3 * 0 ≥ 35) by omega,
                 show ((decide (gif_checked_get_u8_typed gif1x1ExpectedBytes (19 + 10 + 3 * 0) < 2)) ||
                       (decide (gif_checked_get_u8_typed gif1x1ExpectedBytes (19 + 10 + 3 * 0) > 8))) = false by decide,
                 Bool.false_eq_true, ↓reduceDIte]
      rw [show (19 : Int) + 10 + 3 * 0 + 1 = 30 by omega, hlzw]
      decide
    unfold gif_checked_gif_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped gif_checked_gif_meta_new_typed < 10) by decide,
               show gif_checked_check_bounds_typed (aU8VecLenTyped gif1x1ExpectedBytes) 0 35 = true by decide,
               show gif_checked_gif_flags_valid_p_typed 0 = true by decide,
               Bool.not_true, Bool.false_eq_true, decide_false,
               show ¬ ((64 : Int) < 0) by omega, show ¬ ((4096 : Int) < 0) by omega,
               show ¬ ((16 : Int) < 0) by omega, show ¬ ((1024 : Int) < 0) by omega, ↓reduceDIte]
    simp only [hlsd,
               show gif_checked_gif_meta_rc_typed [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] = 19 by decide,
               show ¬ ((19 : Int) < 0) by omega, show ¬ ((19 : Int) > 35) by omega,
               show gif_checked_get_i64_typed [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] 1 = 89 by decide,
               show gif_checked_get_i64_typed [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] 2 = 1 by decide,
               show gif_checked_get_i64_typed [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] 3 = 1 by decide,
               show gif_checked_get_i64_typed [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] 6 = 2 by decide,
               show gif_checked_get_i64_typed [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] 8 = 1 by decide,
               ↓reduceDIte]
    rw [scan_blocks_step_img gif1x1ExpectedBytes 19 35 0 89 1 1 2 16 4096 1024 64 0 0 0 0 0 1 _
          _ _ (by omega) (by omega) (by omega) (by decide) himg (by decide)]
    simp only [show gif_checked_gif_meta_rc_typed [34, 89, 1, 1, 0, 1, 2, 2, 1, 1] = 34 by decide,
               show gif_checked_get_i64_typed [34, 89, 1, 1, 0, 1, 2, 2, 1, 1] 5 = 1 by decide,
               show gif_checked_get_i64_typed [34, 89, 1, 1, 0, 1, 2, 2, 1, 1] 7 = 2 by decide,
               show gif_checked_get_i64_typed [34, 89, 1, 1, 0, 1, 2, 2, 1, 1] 8 = 1 by decide,
               show gif_checked_get_i64_typed [34, 89, 1, 1, 0, 1, 2, 2, 1, 1] 9 = 1 by decide]
    have htr := (gif_zero_frame_and_trailing_bytes_universal gif1x1ExpectedBytes 34 35 0 89 1 1 2
      16 4096 1024 64 1 1 2 1 0 1 ((35 - 19) + 1 - 1) [34, 89, 1, 1, 0, 1, 2, 2, 1, 1]
      (by omega) (by omega) (by omega) (by decide)).2.2.2 (by omega) (by omega) (Or.inr (by omega))
    rw [show (0 : Int) + 1 = 1 by omega, htr]
    decide
  dsimp only
  rw [henc, henc_off5]
  refine ⟨by decide, by decide, by decide, by decide, hval, ?_⟩
  unfold gif_checked_gif_valid_p_typed gif_checked_gif_validate_typed
  rw [hval]
  decide

private def gifRect2x2ExpectedBytes : List Int :=
  [71, 73, 70, 56, 57, 97,
   2, 0, 2, 0, 128, 0, 0,
   255, 0, 0, 0, 0, 255,
   44, 0, 0, 0, 0, 2, 0, 2, 0, 0,
   2, 3, 68, 24, 20, 0, 59]

private def gifRect2x2D0 : List Int :=
  [71, 73, 70, 56, 57, 97] ++ List.replicate 30 170

private def gifRect2x2D3 : List Int :=
  [71, 73, 70, 56, 57, 97, 2, 0, 2, 0, 128, 0, 0, 255, 0, 0] ++ List.replicate 20 170

private def gifRect2x2D7 : List Int :=
  [71, 73, 70, 56, 57, 97, 2, 0, 2, 0, 128, 0, 0, 255, 0, 0,
   0, 0, 255, 44, 0, 0, 0, 0, 2, 0, 2, 0, 0] ++ List.replicate 7 170

private def gifRect2x2D8 : List Int :=
  [71, 73, 70, 56, 57, 97, 2, 0, 2, 0, 128, 0, 0, 255, 0, 0,
   0, 0, 255, 44, 0, 0, 0, 0, 2, 0, 2, 0, 0, 2] ++ List.replicate 6 170

private def gifRect2x2E1 : List Int :=
  [71, 73, 70, 56, 57, 97, 2, 0, 2, 0, 128, 0, 0, 255, 0, 0,
   0, 0, 255, 44, 0, 0, 0, 0, 2, 0, 2, 0, 0, 2, 3, 68] ++ List.replicate 4 170

private def gifRect2x2E2 : List Int :=
  [71, 73, 70, 56, 57, 97, 2, 0, 2, 0, 128, 0, 0, 255, 0, 0,
   0, 0, 255, 44, 0, 0, 0, 0, 2, 0, 2, 0, 0, 2, 3, 68, 24] ++ List.replicate 3 170

/-- Concrete Witness Theorem 22: Canonical `gif-encode-rect-into` for a `2x2` 2-color image
    produces exact size `36`, writes all 36 bytes over a `0xAA`-filled buffer, and round-trips
    through `gif-validate-into` with exact 10-slot metadata
    `[36, 89, 2, 2, 1, 4, 2, 3, 1, 36]` (`rc = 36 > 0`, `gif-valid? = true`). -/
theorem witness_gif_encode_rect_roundtrip :
    let enc := gif_checked_gif_encode_rect_into_typed 2 2 255 0 0 0 0 255
                 [0, 1, 1, 0] (List.replicate 36 170) 0
    let mt := gif_checked_gif_validate_into_typed enc 0 36 0 64 4096 16 4096 1024 64
                gif_checked_gif_meta_new_typed
    gif_checked_gif_encode_rect_size_typed 2 2 = 36 ∧
    enc.length = 36 ∧
    mt = [36, 89, 2, 2, 1, 4, 2, 3, 1, 36] ∧
    gif_checked_gif_valid_p_typed enc 0 36 0 64 4096 16 4096 1024 64 = true := by
  have henc : gif_checked_gif_encode_rect_into_typed 2 2 255 0 0 0 0 255
      [0, 1, 1, 0] (List.replicate 36 170) 0 = gifRect2x2ExpectedBytes := by
    unfold gif_checked_gif_encode_rect_into_typed
    have hchk : ¬ (gif_checked_gif_encode_rect_check_typed 2 2 255 0 0 0 0 255
        (aU8VecLenTyped [0, 1, 1, 0]) (aU8VecLenTyped (List.replicate 36 170)) 0 < 0) := by decide
    simp only [hchk, ↓reduceDIte]
    rw [write_hdr_2color_eval _ gifRect2x2D0 gifRect2x2D3 gifRect2x2D7 0 2 2 255 0 0 0 0 255 (by decide) (by decide) (by decide)]
    rw [show gif_checked_put_u8_typed gifRect2x2D7 (0 + 29) 2 = gifRect2x2D8 by decide]
    simp only [show (2 : Int) * 2 = 4 by omega, show gif_checked_rect_lzw_bytes_typed 4 = 3 by decide,
               show (0 : Int) + 30 = 30 by omega, show (4 : Int) * 2 + 2 = 10 by omega,
               show ¬ ((4 : Int) < 1) by omega, ↓reduceDIte]
    -- Step 1: i=0, phase=0, bb=0, bits=0 -> i=0, phase=1, bb=4, bits=3
    rw [encode_lzw_step_no_emit [0, 1, 1, 0] gifRect2x2D8 0 4 0 30 0 3 0 0 10 (by omega)
          (by omega) (by omega) (by omega)]
    dsimp only
    simp only [ite_true, ite_false,
               show (0 : Int) + 4 * gif_checked_pow2_u3_typed 0 = 4 by decide,
               show (0 : Int) + 3 = 3 by omega, show (10 : Int) - 1 = 9 by omega]
    -- Step 2: i=0, phase=1, bb=4, bits=3 -> i=1, phase=2, bb=4, bits=6
    rw [encode_lzw_step_no_emit [0, 1, 1, 0] gifRect2x2D8 0 4 1 30 0 3 4 3 9 (by omega)
          (by omega) (by omega) (by omega)]
    dsimp only
    simp only [show ¬ ((1 : Int) = 0) by omega, ite_true, ite_false,
               show (4 : Int) + aFxAndInt (gif_checked_get_u8_typed [0, 1, 1, 0] 0) 1 *
                 gif_checked_pow2_u3_typed 3 = 4 by decide,
               show (0 : Int) + 1 = 1 by omega,
               show (3 : Int) + 3 = 6 by omega, show (9 : Int) - 1 = 8 by omega]
    -- Step 3: i=1, phase=2, bb=4, bits=6 -> emits 68, i=2, phase=0, wp=32, sr=2, bl=2, bb=0, bits=1
    rw [encode_lzw_step_emit [0, 1, 1, 0] gifRect2x2D8 1 4 2 30 0 3 4 6 8 (by omega)
          (by omega) (by omega) (by omega)]
    dsimp only
    simp only [show ¬ ((2 : Int) = 0) by omega, show ¬ ((2 : Int) = 1) by omega, ite_true, ite_false,
               show (4 : Int) + aFxAndInt (gif_checked_get_u8_typed [0, 1, 1, 0] 1) 1 *
                 gif_checked_pow2_u3_typed 6 = 68 by decide,
               show (1 : Int) + 1 = 2 by omega,
               show gif_checked_emit_sb_byte_typed gifRect2x2D8 30 0 3 (Int.fmod 68 256) = gifRect2x2E1 by decide,
               show gif_checked_next_sb_wp_typed 30 0 = 32 by decide,
               show gif_checked_next_sb_rem_typed 0 3 = 2 by decide,
               show (3 : Int) - 1 = 2 by omega, show Int.fdiv 68 256 = 0 by decide,
               show (6 : Int) + 3 - 8 = 1 by omega, show (8 : Int) - 1 = 7 by omega]
    -- Step 4: i=2, phase=0, bb=0, bits=1 -> i=2, phase=1, bb=8, bits=4
    rw [encode_lzw_step_no_emit [0, 1, 1, 0] gifRect2x2E1 2 4 0 32 2 2 0 1 7 (by omega)
          (by omega) (by omega) (by omega)]
    dsimp only
    simp only [ite_true, ite_false,
               show (0 : Int) + 4 * gif_checked_pow2_u3_typed 1 = 8 by decide,
               show (1 : Int) + 3 = 4 by omega, show (7 : Int) - 1 = 6 by omega]
    -- Step 5: i=2, phase=1, bb=8, bits=4 -> i=3, phase=2, bb=24, bits=7
    rw [encode_lzw_step_no_emit [0, 1, 1, 0] gifRect2x2E1 2 4 1 32 2 2 8 4 6 (by omega)
          (by omega) (by omega) (by omega)]
    dsimp only
    simp only [show ¬ ((1 : Int) = 0) by omega, ite_true, ite_false,
               show (8 : Int) + aFxAndInt (gif_checked_get_u8_typed [0, 1, 1, 0] 2) 1 *
                 gif_checked_pow2_u3_typed 4 = 24 by decide,
               show (2 : Int) + 1 = 3 by omega,
               show (4 : Int) + 3 = 7 by omega, show (6 : Int) - 1 = 5 by omega]
    -- Step 6: i=3, phase=2, bb=24, bits=7 -> emits 24, i=4, phase=0, wp=33, sr=1, bl=1, bb=0, bits=2
    rw [encode_lzw_step_emit [0, 1, 1, 0] gifRect2x2E1 3 4 2 32 2 2 24 7 5 (by omega)
          (by omega) (by omega) (by omega)]
    dsimp only
    simp only [show ¬ ((2 : Int) = 0) by omega, show ¬ ((2 : Int) = 1) by omega, ite_true, ite_false,
               show (24 : Int) + aFxAndInt (gif_checked_get_u8_typed [0, 1, 1, 0] 3) 1 *
                 gif_checked_pow2_u3_typed 7 = 24 by decide,
               show (3 : Int) + 1 = 4 by omega,
               show gif_checked_emit_sb_byte_typed gifRect2x2E1 32 2 2 (Int.fmod 24 256) = gifRect2x2E2 by decide,
               show gif_checked_next_sb_wp_typed 32 2 = 33 by decide,
               show gif_checked_next_sb_rem_typed 2 2 = 1 by decide,
               show (2 : Int) - 1 = 1 by omega, show Int.fdiv 24 256 = 0 by decide,
               show (7 : Int) + 3 - 8 = 2 by omega, show (5 : Int) - 1 = 4 by omega]
    -- Step 7: i=4 >= 4 -> finish_lzw_stream emits 20, 0, 59
    rw [encode_lzw_step_done [0, 1, 1, 0] gifRect2x2E2 4 4 0 33 1 1 0 2 4 (by omega) (by omega)]
    decide
  have hval : gif_checked_gif_validate_into_typed gifRect2x2ExpectedBytes 0 36 0 64 4096 16 4096 1024 64
      gif_checked_gif_meta_new_typed = [36, 89, 2, 2, 1, 4, 2, 3, 1, 36] := by
    have hlsd : gif_checked_parse_lsd_core_typed gifRect2x2ExpectedBytes 0 36 64 4096
        gif_checked_gif_meta_new_typed = [19, 89, 2, 2, 0, 0, 2, 0, 1, 19] := by decide
    have hlzw : gif_checked_scan_lzw_start_typed gifRect2x2ExpectedBytes 30 36 1024 64 0 0
        [19, 89, 2, 2, 0, 0, 2, 0, 1, 19] = [35, 89, 2, 2, 0, 0, 2, 3, 1, 1] := by
      unfold gif_checked_scan_lzw_start_typed
      simp only [show ¬ ((30 : Int) > 36) by omega, ↓reduceDIte]
      rw [scan_lzw_step_nz gifRect2x2ExpectedBytes 30 36 1024 64 0 0 0 _ _ (by omega)
            (by omega) (by omega) (by decide) (by omega) (by decide) (by decide)]
      have h30 : gif_checked_get_u8_typed gifRect2x2ExpectedBytes 30 = 3 := by decide
      simp only [h30]
      rw [show (30 : Int) + 1 + 3 = 34 by omega, show (0 : Int) + 1 = 1 by omega,
          show (0 : Int) + 3 = 3 by omega]
      have hdone := (gif_lzw_subblocks_empty_trunc_cap_storm_universal gifRect2x2ExpectedBytes 34 36
        1024 64 1 3 3 ((36 - 30) + 1 - 1) [19, 89, 2, 2, 0, 0, 2, 0, 1, 19] (by omega)).2.2.1
        (by omega) (by omega) (by decide) (by omega)
      rw [hdone]; decide
    have himg : gif_checked_handle_image_block_typed gifRect2x2ExpectedBytes 19 36 0 2 2 2 16 4096
        1024 64 0 0 0 0 1 [19, 89, 2, 2, 0, 0, 2, 0, 1, 19] =
        [35, 89, 2, 2, 0, 4, 2, 3, 1, 1] := by
      unfold gif_checked_handle_image_block_typed
      dsimp only
      have hlct : gif_checked_gif_color_table_entries_typed
          (gif_checked_get_u8_typed gifRect2x2ExpectedBytes (19 + 9)) = 0 := by decide
      simp only [hlct, show ¬ ((36 : Int) - 19 < 10) by omega,
                 show ((((decide (gif_checked_get_le16_typed gifRect2x2ExpectedBytes (19 + 5) = 0)) ||
                         (decide (gif_checked_get_le16_typed gifRect2x2ExpectedBytes (19 + 7) = 0))) ||
                         (decide (gif_checked_get_le16_typed gifRect2x2ExpectedBytes (19 + 1) +
                                  gif_checked_get_le16_typed gifRect2x2ExpectedBytes (19 + 5) > 2))) ||
                         (decide (gif_checked_get_le16_typed gifRect2x2ExpectedBytes (19 + 3) +
                                  gif_checked_get_le16_typed gifRect2x2ExpectedBytes (19 + 7) > 2))) = false by decide,
                 show aFxAndInt (gif_checked_get_u8_typed gifRect2x2ExpectedBytes (19 + 9)) 64 = 0 by decide,
                 show ¬ ((0 : Int) = 1) by omega,
                 show ((decide ((2 : Int) = 0)) && decide ((0 : Int) = 0)) = false by decide,
                 show (gif_checked_flag_set_p_typed 0 2 && decide ((16 : Int) > 1)) = false by decide,
                 show ¬ ((0 : Int) ≥ 16) by omega,
                 show ¬ (gif_checked_get_le16_typed gifRect2x2ExpectedBytes (19 + 7) >
                         gif_checked_div_pos_typed (4096 - 0)
                           (gif_checked_get_le16_typed gifRect2x2ExpectedBytes (19 + 5))) by decide,
                 show ¬ ((36 : Int) - (19 + 10) < 3 * 0) by omega,
                 show ¬ ((19 : Int) + 10 + 3 * 0 ≥ 36) by omega,
                 show ((decide (gif_checked_get_u8_typed gifRect2x2ExpectedBytes (19 + 10 + 3 * 0) < 2)) ||
                       (decide (gif_checked_get_u8_typed gifRect2x2ExpectedBytes (19 + 10 + 3 * 0) > 8))) = false by decide,
                 Bool.false_eq_true, ↓reduceDIte]
      rw [show (19 : Int) + 10 + 3 * 0 + 1 = 30 by omega, hlzw]
      decide
    unfold gif_checked_gif_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped gif_checked_gif_meta_new_typed < 10) by decide,
               show gif_checked_check_bounds_typed (aU8VecLenTyped gifRect2x2ExpectedBytes) 0 36 = true by decide,
               show gif_checked_gif_flags_valid_p_typed 0 = true by decide,
               Bool.not_true, Bool.false_eq_true, decide_false,
               show ¬ ((64 : Int) < 0) by omega, show ¬ ((4096 : Int) < 0) by omega,
               show ¬ ((16 : Int) < 0) by omega, show ¬ ((1024 : Int) < 0) by omega, ↓reduceDIte]
    simp only [hlsd,
               show gif_checked_gif_meta_rc_typed [19, 89, 2, 2, 0, 0, 2, 0, 1, 19] = 19 by decide,
               show ¬ ((19 : Int) < 0) by omega, show ¬ ((19 : Int) > 36) by omega,
               show gif_checked_get_i64_typed [19, 89, 2, 2, 0, 0, 2, 0, 1, 19] 1 = 89 by decide,
               show gif_checked_get_i64_typed [19, 89, 2, 2, 0, 0, 2, 0, 1, 19] 2 = 2 by decide,
               show gif_checked_get_i64_typed [19, 89, 2, 2, 0, 0, 2, 0, 1, 19] 3 = 2 by decide,
               show gif_checked_get_i64_typed [19, 89, 2, 2, 0, 0, 2, 0, 1, 19] 6 = 2 by decide,
               show gif_checked_get_i64_typed [19, 89, 2, 2, 0, 0, 2, 0, 1, 19] 8 = 1 by decide,
               ↓reduceDIte]
    rw [scan_blocks_step_img gifRect2x2ExpectedBytes 19 36 0 89 2 2 2 16 4096 1024 64 0 0 0 0 0 1 _
          _ _ (by omega) (by omega) (by omega) (by decide) himg (by decide)]
    simp only [show gif_checked_gif_meta_rc_typed [35, 89, 2, 2, 0, 4, 2, 3, 1, 1] = 35 by decide,
               show gif_checked_get_i64_typed [35, 89, 2, 2, 0, 4, 2, 3, 1, 1] 5 = 4 by decide,
               show gif_checked_get_i64_typed [35, 89, 2, 2, 0, 4, 2, 3, 1, 1] 7 = 3 by decide,
               show gif_checked_get_i64_typed [35, 89, 2, 2, 0, 4, 2, 3, 1, 1] 8 = 1 by decide,
               show gif_checked_get_i64_typed [35, 89, 2, 2, 0, 4, 2, 3, 1, 1] 9 = 1 by decide]
    have htr := (gif_zero_frame_and_trailing_bytes_universal gifRect2x2ExpectedBytes 35 36 0 89 2 2 2
      16 4096 1024 64 1 4 3 1 0 1 ((36 - 19) + 1 - 1) [35, 89, 2, 2, 0, 4, 2, 3, 1, 1]
      (by omega) (by omega) (by omega) (by decide)).2.2.2 (by omega) (by omega) (Or.inr (by omega))
    rw [show (0 : Int) + 1 = 1 by omega, htr]
    decide
  dsimp only
  rw [henc]
  refine ⟨by decide, by decide, hval, ?_⟩
  unfold gif_checked_gif_valid_p_typed gif_checked_gif_validate_typed
  rw [hval]
  decide

private def gif89aExtWitnessBytes : List Int :=
  -- 6B magic ("GIF89a") + 7B LSD (1x1, 2-color GCT) + 6B GCT = 19B
  [71, 73, 70, 56, 57, 97,
   1, 0, 1, 0, 128, 0, 0,
   255, 0, 0, 0, 255, 0,
   -- 8B GCE (0x21 0xF9 0x04 packed delay_lo delay_hi transp 0x00)
   33, 249, 4, 0, 10, 0, 0, 0,
   -- 6B Comment Extension (0x21 0xFE 0x02 'O' 'K' 0x00)
   33, 254, 2, 79, 75, 0,
   -- 19B Application Extension (0x21 0xFF 0x0B "NETSCAPE2.0" 0x03 0x01 0x00 0x00 0x00)
   33, 255, 11, 78, 69, 84, 83, 67, 65, 80, 69, 50, 46, 48, 3, 1, 0, 0, 0,
   -- 10B Image Descriptor (1x1) + 5B LZW + 1B Trailer (0x3B) = 16B; total = 68B
   44, 0, 0, 0, 0, 1, 0, 1, 0, 0,
   2, 2, 68, 1, 0, 59]

private theorem witness_gif89a_ext_buf_exists :
    ∃ buf : List Int, buf = gif89aExtWitnessBytes ∧ buf.length = 68 :=
  ⟨gif89aExtWitnessBytes, rfl, by decide⟩

private noncomputable def witness_gif89a_ext_buf : List Int :=
  Classical.choose witness_gif89a_ext_buf_exists

/-- Concrete Witness Theorem 23: Valid 68-byte GIF89a containing Graphic Control Extension
    (`0x21 0xF9`), Comment Extension (`0x21 0xFE`), Application Extension (`0x21 0xFF`,
    `"NETSCAPE2.0"`), 1x1 Image Descriptor, and `0x3B` trailer validates cleanly with exact
    10-slot metadata `[68, 89, 1, 1, 1, 1, 2, 2, 233, 68]` (`rc = 68 > 0`, `gif-valid? = true`). -/
theorem witness_gif89a_with_gce_comment_app_ext_valid :
    let buf := witness_gif89a_ext_buf
    let mt := gif_checked_gif_validate_into_typed buf 0 68 0 64 4096 16 4096 1024 64
                gif_checked_gif_meta_new_typed
    buf.length = 68 ∧
    mt = [68, 89, 1, 1, 1, 1, 2, 2, 233, 68] ∧
    gif_checked_gif_valid_p_typed buf 0 68 0 64 4096 16 4096 1024 64 = true := by
  have hval : gif_checked_gif_validate_into_typed gif89aExtWitnessBytes 0 68 0 64 4096 16 4096 1024 64
      gif_checked_gif_meta_new_typed = [68, 89, 1, 1, 1, 1, 2, 2, 233, 68] := by
    have hlsd : gif_checked_parse_lsd_core_typed gif89aExtWitnessBytes 0 68 64 4096
        gif_checked_gif_meta_new_typed = [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] := by decide
    -- Ext 1: GCE at cur=19 -> next=27, gce=1, fseen=41 (1|8|32), sb=1
    have hgce : gif_checked_handle_ext_block_typed gif89aExtWitnessBytes 19 68 0 89 64 0 0 1
        [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] = [27, 89, 1, 1, 1, 0, 2, 0, 41, 1] := by
      have h := (gif_ext_gce_structure_and_dup_universal gif89aExtWitnessBytes 19 68 0 89 64 0 0 1
        [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] (by decide) (by decide) (by omega) (by decide)).2.2.2.2.2.2
        (by omega) (by omega) (by decide) (by decide) (by omega)
      rw [h]; decide
    -- Ext 2: Comment at cur=27 (subblocks at p=29: len=2 -> p=32: len=0 -> next=33), gce=1, fseen=169 (41|8|128), sb=2
    have hcmt : gif_checked_handle_ext_block_typed gif89aExtWitnessBytes 27 68 0 89 64 1 1 41
        [27, 89, 1, 1, 1, 0, 2, 0, 41, 1] = [33, 89, 1, 1, 1, 0, 2, 0, 169, 2] := by
      have hsb : gif_checked_scan_ext_subblocks_typed gif89aExtWitnessBytes 29 68 64 1
          [27, 89, 1, 1, 1, 0, 2, 0, 41, 1] ((68 - 29) + 1) (by omega) =
          [33, 89, 1, 1, 1, 0, 2, 0, 41, 2] := by
        rw [scan_ext_step_nz gif89aExtWitnessBytes 29 68 64 1 _ _ (by omega)
              (by omega) (by omega) (by decide) (by omega) (by decide)]
        have h29 : gif_checked_get_u8_typed gif89aExtWitnessBytes 29 = 2 := by decide
        simp only [h29]
        rw [show (29 : Int) + 1 + 2 = 32 by omega, show (1 : Int) + 1 = 2 by omega]
        have hdone := (gif_ext_app_plaintext_and_subblock_storm_universal gif89aExtWitnessBytes 27 32 68
          0 89 64 2 1 41 ((68 - 29) + 1 - 1) [27, 89, 1, 1, 1, 0, 2, 0, 41, 1] (by omega)
          (by decide) (by decide)).2.2.2.2.2.1 (by omega) (by omega) (by decide)
        rw [hdone]; decide
      unfold gif_checked_handle_ext_block_typed
      simp only [show (if _h : gif_checked_flag_set_p_typed 0 8 = true then true
                       else (gif_checked_flag_set_p_typed 0 16 && decide ((89 : Int) = 87))) = false by decide,
                 Bool.false_eq_true, show ¬ ((68 : Int) - 27 < 2) by omega,
                 show gif_checked_get_u8_typed gif89aExtWitnessBytes (27 + 1) = 254 by decide,
                 show ¬ ((254 : Int) = 249) by omega, show ¬ ((254 : Int) = 255) by omega,
                 show ¬ ((254 : Int) = 1) by omega, ↓reduceDIte]
      simp only [show (27 : Int) + 2 = 29 by omega, hsb]
      decide
    -- Ext 3: App at cur=33 (subblocks at p=47: len=3 -> p=51: len=0 -> next=52), gce=1, fseen=233 (169|8|64), sb=3
    have happ : gif_checked_handle_ext_block_typed gif89aExtWitnessBytes 33 68 0 89 64 2 1 169
        [33, 89, 1, 1, 1, 0, 2, 0, 169, 2] = [52, 89, 1, 1, 1, 0, 2, 0, 233, 3] := by
      have hsb : gif_checked_scan_ext_subblocks_typed gif89aExtWitnessBytes 47 68 64 2
          [33, 89, 1, 1, 1, 0, 2, 0, 169, 2] ((68 - 47) + 1) (by omega) =
          [52, 89, 1, 1, 1, 0, 2, 0, 169, 3] := by
        rw [scan_ext_step_nz gif89aExtWitnessBytes 47 68 64 2 _ _ (by omega)
              (by omega) (by omega) (by decide) (by omega) (by decide)]
        have h47 : gif_checked_get_u8_typed gif89aExtWitnessBytes 47 = 3 := by decide
        simp only [h47]
        rw [show (47 : Int) + 1 + 3 = 51 by omega, show (2 : Int) + 1 = 3 by omega]
        have hdone := (gif_ext_app_plaintext_and_subblock_storm_universal gif89aExtWitnessBytes 33 51 68
          0 89 64 3 1 169 ((68 - 47) + 1 - 1) [33, 89, 1, 1, 1, 0, 2, 0, 169, 2] (by omega)
          (by decide) (by decide)).2.2.2.2.2.1 (by omega) (by omega) (by decide)
        rw [hdone]; decide
      unfold gif_checked_handle_ext_block_typed
      simp only [show (if _h : gif_checked_flag_set_p_typed 0 8 = true then true
                       else (gif_checked_flag_set_p_typed 0 16 && decide ((89 : Int) = 87))) = false by decide,
                 Bool.false_eq_true, show ¬ ((68 : Int) - 33 < 2) by omega,
                 show gif_checked_get_u8_typed gif89aExtWitnessBytes (33 + 1) = 255 by decide,
                 show ¬ ((255 : Int) = 249) by omega, show ¬ ((68 : Int) - 33 < 3) by omega,
                 show gif_checked_get_u8_typed gif89aExtWitnessBytes (33 + 2) = 11 by decide,
                 decide_true, Bool.not_true, show ¬ ((68 : Int) - 33 < 14) by omega, ↓reduceDIte]
      simp only [show (33 : Int) + 14 = 47 by omega, hsb]
      decide
    -- Image at cur=52 (LZW at p=63: len=2 -> p=66: len=0 -> next=67), px=1, tlzw=2, fseen=233, sb=4
    have himg : gif_checked_handle_image_block_typed gif89aExtWitnessBytes 52 68 0 1 1 2 16 4096
        1024 64 0 0 0 3 233 [52, 89, 1, 1, 1, 0, 2, 0, 233, 3] =
        [67, 89, 1, 1, 1, 1, 2, 2, 233, 4] := by
      have hlzw : gif_checked_scan_lzw_start_typed gif89aExtWitnessBytes 63 68 1024 64 3 0
          [52, 89, 1, 1, 1, 0, 2, 0, 233, 3] = [67, 89, 1, 1, 1, 0, 2, 2, 233, 4] := by
        unfold gif_checked_scan_lzw_start_typed
        simp only [show ¬ ((63 : Int) > 68) by omega, ↓reduceDIte]
        rw [scan_lzw_step_nz gif89aExtWitnessBytes 63 68 1024 64 3 0 0 _ _ (by omega)
              (by omega) (by omega) (by decide) (by omega) (by decide) (by decide)]
        have h63 : gif_checked_get_u8_typed gif89aExtWitnessBytes 63 = 2 := by decide
        simp only [h63]
        rw [show (63 : Int) + 1 + 2 = 66 by omega, show (3 : Int) + 1 = 4 by omega,
            show (0 : Int) + 2 = 2 by omega]
        have hdone := (gif_lzw_subblocks_empty_trunc_cap_storm_universal gif89aExtWitnessBytes 66 68
          1024 64 4 2 2 ((68 - 63) + 1 - 1) [52, 89, 1, 1, 1, 0, 2, 0, 233, 3] (by omega)).2.2.1
          (by omega) (by omega) (by decide) (by omega)
        rw [hdone]; decide
      unfold gif_checked_handle_image_block_typed
      dsimp only
      have hlct : gif_checked_gif_color_table_entries_typed
          (gif_checked_get_u8_typed gif89aExtWitnessBytes (52 + 9)) = 0 := by decide
      simp only [hlct, show ¬ ((68 : Int) - 52 < 10) by omega,
                 show ((((decide (gif_checked_get_le16_typed gif89aExtWitnessBytes (52 + 5) = 0)) ||
                         (decide (gif_checked_get_le16_typed gif89aExtWitnessBytes (52 + 7) = 0))) ||
                         (decide (gif_checked_get_le16_typed gif89aExtWitnessBytes (52 + 1) +
                                  gif_checked_get_le16_typed gif89aExtWitnessBytes (52 + 5) > 1))) ||
                         (decide (gif_checked_get_le16_typed gif89aExtWitnessBytes (52 + 3) +
                                  gif_checked_get_le16_typed gif89aExtWitnessBytes (52 + 7) > 1))) = false by decide,
                 show aFxAndInt (gif_checked_get_u8_typed gif89aExtWitnessBytes (52 + 9)) 64 = 0 by decide,
                 show ¬ ((0 : Int) = 1) by omega,
                 show ((decide ((2 : Int) = 0)) && decide ((0 : Int) = 0)) = false by decide,
                 show (gif_checked_flag_set_p_typed 0 2 && decide ((16 : Int) > 1)) = false by decide,
                 show ¬ ((0 : Int) ≥ 16) by omega,
                 show ¬ (gif_checked_get_le16_typed gif89aExtWitnessBytes (52 + 7) >
                         gif_checked_div_pos_typed (4096 - 0)
                           (gif_checked_get_le16_typed gif89aExtWitnessBytes (52 + 5))) by decide,
                 show ¬ ((68 : Int) - (52 + 10) < 3 * 0) by omega,
                 show ¬ ((52 : Int) + 10 + 3 * 0 ≥ 68) by omega,
                 show ((decide (gif_checked_get_u8_typed gif89aExtWitnessBytes (52 + 10 + 3 * 0) < 2)) ||
                       (decide (gif_checked_get_u8_typed gif89aExtWitnessBytes (52 + 10 + 3 * 0) > 8))) = false by decide,
                 Bool.false_eq_true, ↓reduceDIte]
      rw [show (52 : Int) + 10 + 3 * 0 + 1 = 63 by omega, hlzw]
      decide
    unfold gif_checked_gif_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped gif_checked_gif_meta_new_typed < 10) by decide,
               show gif_checked_check_bounds_typed (aU8VecLenTyped gif89aExtWitnessBytes) 0 68 = true by decide,
               show gif_checked_gif_flags_valid_p_typed 0 = true by decide,
               Bool.not_true, Bool.false_eq_true, decide_false,
               show ¬ ((64 : Int) < 0) by omega, show ¬ ((4096 : Int) < 0) by omega,
               show ¬ ((16 : Int) < 0) by omega, show ¬ ((1024 : Int) < 0) by omega, ↓reduceDIte]
    simp only [hlsd,
               show gif_checked_gif_meta_rc_typed [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] = 19 by decide,
               show ¬ ((19 : Int) < 0) by omega, show ¬ ((19 : Int) > 68) by omega,
               show gif_checked_get_i64_typed [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] 1 = 89 by decide,
               show gif_checked_get_i64_typed [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] 2 = 1 by decide,
               show gif_checked_get_i64_typed [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] 3 = 1 by decide,
               show gif_checked_get_i64_typed [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] 6 = 2 by decide,
               show gif_checked_get_i64_typed [19, 89, 1, 1, 0, 0, 2, 0, 1, 19] 8 = 1 by decide,
               ↓reduceDIte]
    -- Step 1: GCE
    rw [scan_blocks_step_ext gif89aExtWitnessBytes 19 68 0 89 1 1 2 16 4096 1024 64 0 0 0 0 0 1 _
          _ _ (by omega) (by omega) (by omega) (by decide) hgce (by decide)]
    simp only [show gif_checked_gif_meta_rc_typed [27, 89, 1, 1, 1, 0, 2, 0, 41, 1] = 27 by decide,
               show gif_checked_get_i64_typed [27, 89, 1, 1, 1, 0, 2, 0, 41, 1] 4 = 1 by decide,
               show gif_checked_get_i64_typed [27, 89, 1, 1, 1, 0, 2, 0, 41, 1] 8 = 41 by decide,
               show gif_checked_get_i64_typed [27, 89, 1, 1, 1, 0, 2, 0, 41, 1] 9 = 1 by decide]
    -- Step 2: Comment
    rw [scan_blocks_step_ext gif89aExtWitnessBytes 27 68 0 89 1 1 2 16 4096 1024 64 0 0 0 1 1 41 _
          _ _ (by omega) (by omega) (by omega) (by decide) hcmt (by decide)]
    simp only [show gif_checked_gif_meta_rc_typed [33, 89, 1, 1, 1, 0, 2, 0, 169, 2] = 33 by decide,
               show gif_checked_get_i64_typed [33, 89, 1, 1, 1, 0, 2, 0, 169, 2] 4 = 1 by decide,
               show gif_checked_get_i64_typed [33, 89, 1, 1, 1, 0, 2, 0, 169, 2] 8 = 169 by decide,
               show gif_checked_get_i64_typed [33, 89, 1, 1, 1, 0, 2, 0, 169, 2] 9 = 2 by decide]
    -- Step 3: App
    rw [scan_blocks_step_ext gif89aExtWitnessBytes 33 68 0 89 1 1 2 16 4096 1024 64 0 0 0 2 1 169 _
          _ _ (by omega) (by omega) (by omega) (by decide) happ (by decide)]
    simp only [show gif_checked_gif_meta_rc_typed [52, 89, 1, 1, 1, 0, 2, 0, 233, 3] = 52 by decide,
               show gif_checked_get_i64_typed [52, 89, 1, 1, 1, 0, 2, 0, 233, 3] 4 = 1 by decide,
               show gif_checked_get_i64_typed [52, 89, 1, 1, 1, 0, 2, 0, 233, 3] 8 = 233 by decide,
               show gif_checked_get_i64_typed [52, 89, 1, 1, 1, 0, 2, 0, 233, 3] 9 = 3 by decide]
    -- Step 4: Image
    rw [scan_blocks_step_img gif89aExtWitnessBytes 52 68 0 89 1 1 2 16 4096 1024 64 0 0 0 3 1 233 _
          _ _ (by omega) (by omega) (by omega) (by decide) himg (by decide)]
    simp only [show gif_checked_gif_meta_rc_typed [67, 89, 1, 1, 1, 1, 2, 2, 233, 4] = 67 by decide,
               show gif_checked_get_i64_typed [67, 89, 1, 1, 1, 1, 2, 2, 233, 4] 5 = 1 by decide,
               show gif_checked_get_i64_typed [67, 89, 1, 1, 1, 1, 2, 2, 233, 4] 7 = 2 by decide,
               show gif_checked_get_i64_typed [67, 89, 1, 1, 1, 1, 2, 2, 233, 4] 8 = 233 by decide,
               show gif_checked_get_i64_typed [67, 89, 1, 1, 1, 1, 2, 2, 233, 4] 9 = 4 by decide]
    -- Step 5: Trailer
    have htr := (gif_zero_frame_and_trailing_bytes_universal gif89aExtWitnessBytes 67 68 0 89 1 1 2
      16 4096 1024 64 1 1 2 4 0 233 (((((68 - 19) + 1) - 1) - 1) - 1 - 1)
      [67, 89, 1, 1, 1, 1, 2, 2, 233, 4] (by omega) (by omega) (by omega) (by decide)).2.2.2
      (by omega) (by omega) (Or.inr (by omega))
    rw [show (0 : Int) + 1 = 1 by omega, htr]
    decide
  have hspec := Classical.choose_spec witness_gif89a_ext_buf_exists
  dsimp only
  rw [show witness_gif89a_ext_buf = gif89aExtWitnessBytes from hspec.1]
  refine ⟨by decide, hval, ?_⟩
  unfold gif_checked_gif_valid_p_typed gif_checked_gif_validate_typed
  rw [hval]
  decide

end GifCheckedProof

#print axioms GifCheckedProof.gif_flags_and_color_table_entries_universal
#print axioms GifCheckedProof.gif_bounds_u8_le16_div_pos_universal
#print axioms GifCheckedProof.gif_meta_undersized_and_reuse_hygiene_universal
#print axioms GifCheckedProof.gif_validate_and_lsd_invalid_args_universal
#print axioms GifCheckedProof.gif_version_and_magic_header_universal
#print axioms GifCheckedProof.gif_lsd_dims_bg_and_canvas_bomb_universal
#print axioms GifCheckedProof.gif_gct_and_lct_truncation_universal
#print axioms GifCheckedProof.gif_unknown_introducer_and_eof_truncation_universal
#print axioms GifCheckedProof.gif_image_descriptor_rect_interlace_and_ct_universal
#print axioms GifCheckedProof.gif_zero_frame_and_trailing_bytes_universal
#print axioms GifCheckedProof.gif_lzw_min_code_size_hardening_universal
#print axioms GifCheckedProof.gif_lzw_subblocks_empty_trunc_cap_storm_universal
#print axioms GifCheckedProof.gif_frame_count_and_total_pixels_bomb_universal
#print axioms GifCheckedProof.gif_ext_policy_and_unknown_label_universal
#print axioms GifCheckedProof.gif_ext_gce_structure_and_dup_universal
#print axioms GifCheckedProof.gif_ext_app_plaintext_and_subblock_storm_universal
#print axioms GifCheckedProof.gif_valid_iff_validate_pos_universal
#print axioms GifCheckedProof.gif_encode_1x1_bounds_and_untouched_universal
#print axioms GifCheckedProof.gif_encode_rect_size_check_and_untouched_universal
#print axioms GifCheckedProof.gif_scan_blocks_error_propagation_universal
#print axioms GifCheckedProof.witness_gif_encode_1x1_roundtrip
#print axioms GifCheckedProof.witness_gif_encode_rect_roundtrip
#print axioms GifCheckedProof.witness_gif89a_with_gce_comment_app_ext_valid
