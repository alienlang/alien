import MediaExtracted

/-
  Formal safety and correctness proofs directly over shipped mobile-media geometry
  and predictor code extracted by `alien-lean` from `lib/png_geom.aln`
  (design `docs/ALIEN-MOBILE-MEDIA-DESIGN.md` Section 8.2, obligations P1-P3):
    - P1: PNG filtered scanline byte count (`png-expected-bytes`, plain + Adam7 + error cases)
    - P2: Adam7 pass partition, coordinate round-trip, contiguous scatter bounds,
          strided row-step equivalence, and disjoint pixel-span injectivity
    - P3: Branchless compare-and-select Paeth predictor equivalence to ISO/IEC 15948
-/

set_option maxRecDepth 4096
set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

namespace MediaProofs

open AlienPrelude
open MediaExtracted

-- ===========================================================================
-- Private 61-bit fixnum arithmetic and bitmask helpers
-- ===========================================================================

private theorem wrap_id (n : Int) (h1 : -1152921504606846976 ≤ n) (h2 : n < 1152921504606846976) :
    aFxWrap n = n := by
  unfold aFxWrap
  simp only [aFxModVal, aFxHalf]
  have e : Int.emod n 2305843009213693952 = n % 2305843009213693952 := rfl
  rw [e]
  split <;> omega

private theorem wrap_c (n : Int) (h1 : -1152921504606846976 ≤ n := by decide)
    (h2 : n < 1152921504606846976 := by decide) : aFxWrap n = n :=
  wrap_id n h1 h2

private theorem mul_id (a b : Int) (ha : -1152921504606846976 ≤ a) (ha2 : a < 1152921504606846976)
    (hb : -1152921504606846976 ≤ b) (hb2 : b < 1152921504606846976)
    (hp1 : -1152921504606846976 ≤ a * b) (hp2 : a * b < 1152921504606846976) :
    aFxMulInt a b = a * b := by
  unfold aFxMulInt
  rw [wrap_id a ha ha2, wrap_id b hb hb2, wrap_id (a * b) hp1 hp2]

private theorem add_id (a b : Int) (ha : -1152921504606846976 ≤ a) (ha2 : a < 1152921504606846976)
    (hb : -1152921504606846976 ≤ b) (hb2 : b < 1152921504606846976)
    (hp1 : -1152921504606846976 ≤ a + b) (hp2 : a + b < 1152921504606846976) :
    aFxAddInt a b = a + b := by
  unfold aFxAddInt
  rw [wrap_id a ha ha2, wrap_id b hb hb2, wrap_id (a + b) hp1 hp2]

private theorem sub_id (a b : Int) (ha : -1152921504606846976 ≤ a) (ha2 : a < 1152921504606846976)
    (hb : -1152921504606846976 ≤ b) (hb2 : b < 1152921504606846976)
    (hp1 : -1152921504606846976 ≤ a - b) (hp2 : a - b < 1152921504606846976) :
    aFxSubInt a b = a - b := by
  unfold aFxSubInt
  rw [wrap_id a ha ha2, wrap_id b hb hb2, wrap_id (a - b) hp1 hp2]

private theorem shr_id (x k d : Int) (h0 : 0 ≤ x) (h1 : x < 1152921504606846976)
    (hk0 : 0 ≤ k) (hk1 : k < 64) (hd : (2 : Int) ^ k.toNat = d) (hd0 : 1 ≤ d) :
    aFxShrInt x k = x / d := by
  unfold aFxShrInt
  rw [wrap_id k (by omega) (by omega), wrap_id x (by omega) h1]
  have e : Int.emod k 64 = k := Int.emod_eq_of_lt hk0 hk1
  rw [e]
  dsimp only
  rw [hd, Int.fdiv_eq_ediv_of_nonneg _ (by omega)]
  have q0 : 0 ≤ x / d := Int.ediv_nonneg h0 (by omega)
  have q1 : x / d ≤ x := Int.ediv_le_self d h0
  exact wrap_id _ (by omega) (by omega)

private theorem shr3_id (x : Int) (h0 : 0 ≤ x) (h1 : x < 1152921504606846976) :
    aFxShrInt x 3 = x / 8 :=
  shr_id x 3 8 h0 h1 (by decide) (by decide) (by decide) (by decide)

private theorem shr60_eq (x : Int) (h1 : -1152921504606846976 ≤ x) (h2 : x < 1152921504606846976) :
    aFxShrInt x 60 = if x < 0 then -1 else 0 := by
  unfold aFxShrInt
  rw [wrap_c 60, wrap_id x h1 h2]
  have e : (Int.emod 60 64).toNat = 60 := by decide
  rw [e]
  dsimp only
  have p : ((2 : Int) ^ 60) = 1152921504606846976 := by decide
  rw [p]
  have hf : Int.fdiv x 1152921504606846976 = Int.ediv x 1152921504606846976 :=
    Int.fdiv_eq_ediv_of_nonneg x (by decide)
  rw [hf]
  have ed : Int.ediv x 1152921504606846976 = x / 1152921504606846976 := rfl
  rw [ed]
  split
  · have hq : x / 1152921504606846976 = -1 := by omega
    rw [hq, wrap_c (-1)]
  · have hq : x / 1152921504606846976 = 0 := by omega
    rw [hq, wrap_c 0]

private theorem and_zero (x : Int) : aFxAndInt x 0 = 0 := by
  unfold aFxAndInt
  have ez : (Int.emod 0 aFxModVal).toNat = 0 := by decide
  rw [ez, Nat.and_zero]
  rfl

private theorem and_neg1 (x : Int) (h1 : -1152921504606846976 ≤ x) (h2 : x < 1152921504606846976) :
    aFxAndInt x (-1) = x := by
  unfold aFxAndInt
  have em : (Int.emod (-1) aFxModVal).toNat = 2 ^ 61 - 1 := by decide
  rw [em]
  have hlt : (Int.emod x aFxModVal).toNat < 2 ^ 61 := by
    have hm1 : 0 ≤ Int.emod x aFxModVal := Int.emod_nonneg x (by decide)
    have hm2 : Int.emod x aFxModVal < aFxModVal := Int.emod_lt_of_pos x (by decide)
    have hm3 : aFxModVal = (2 ^ 61 : Int) := by decide
    omega
  rw [Nat.and_two_pow_sub_one_eq_mod, Nat.mod_eq_of_lt hlt]
  have hnn : 0 ≤ Int.emod x aFxModVal := Int.emod_nonneg x (by decide)
  have hof : Int.ofNat (Int.emod x aFxModVal).toNat = Int.emod x aFxModVal := Int.toNat_of_nonneg hnn
  rw [hof]
  unfold aFxWrap
  have hidem : Int.emod (Int.emod x aFxModVal) aFxModVal = Int.emod x aFxModVal :=
    Int.emod_emod x aFxModVal
  rw [hidem]
  have : aFxWrap x = x := wrap_id x h1 h2
  unfold aFxWrap at this
  exact this

-- ===========================================================================
-- P1: PNG Filtered Scanline Byte Count (`png-expected-bytes`)
-- ===========================================================================

/-- ISO/IEC 15948 allowed (color-type, bit-depth) combinations. -/
def validCtBdSpec (ct bd : Int) : Prop :=
  (ct = 0 ∧ (bd = 1 ∨ bd = 2 ∨ bd = 4 ∨ bd = 8 ∨ bd = 16)) ∨
  (ct = 3 ∧ (bd = 1 ∨ bd = 2 ∨ bd = 4 ∨ bd = 8)) ∨
  ((ct = 2 ∨ ct = 4 ∨ ct = 6) ∧ (bd = 8 ∨ bd = 16))

/-- Raw samples per pixel of the PNG specification. -/
def chOf (ct : Int) : Int :=
  if ct = 0 ∨ ct = 3 then 1 else if ct = 2 then 3 else if ct = 4 then 2 else 4

/-- Non-interlaced filtered scanline byte count for samples-per-pixel `ch`. -/
def plainSpec (w h ch bd : Int) : Int :=
  h * (1 + (w * ch * bd + 7) / 8)

/-- One Adam7 pass dimension of the specification: `ceil((n - start) / d)` when `n > start`, else 0. -/
def dimS (n start add d : Int) : Int :=
  if n ≤ start then 0 else (n - start + add) / d

/-- Capped byte total: the count when at most 2 GiB, else -1. -/
def accv (x : Int) : Int :=
  if x ≤ 2147483648 then x else -1

/-- Filtered byte count of one Adam7 pass (0 for an empty pass). -/
def termT (w h ch bd x0 ax dx y0 ay dy : Int) : Int :=
  if dimS w x0 ax dx = 0 ∨ dimS h y0 ay dy = 0 then 0
  else dimS h y0 ay dy * (1 + (dimS w x0 ax dx * ch * bd + 7) / 8)

/-- Specification Adam7 filtered scanline bytes: sum over the seven passes. -/
def adam7Spec (w h ch bd : Int) : Int :=
  termT w h ch bd 0 7 8 0 7 8 + termT w h ch bd 4 7 8 0 7 8 + termT w h ch bd 0 3 4 4 7 8 +
  termT w h ch bd 2 3 4 0 3 4 + termT w h ch bd 0 1 2 2 3 4 + termT w h ch bd 1 1 2 0 1 2 +
  termT w h ch bd 0 0 1 1 1 2

/-- P1 valid (color-type, bit-depth) predicate matches the 15 ISO/IEC 15948 pairs. -/
theorem p1_valid_ct_bd_iff (ct bd : Int)
    (hct1 : -1152921504606846976 ≤ ct) (hct2 : ct < 1152921504606846976)
    (hbd1 : -1152921504606846976 ≤ bd) (hbd2 : bd < 1152921504606846976) :
    png_geom_valid_ct_bd_p_typed ct bd = true ↔ validCtBdSpec ct bd := by
  unfold png_geom_valid_ct_bd_p_typed validCtBdSpec
  rw [wrap_id ct hct1 hct2, wrap_id bd hbd1 hbd2]
  simp only [wrap_c 0, wrap_c 1, wrap_c 2, wrap_c 3, wrap_c 4, wrap_c 6, wrap_c 8, wrap_c 16]
  by_cases c0 : ct = 0
  · subst c0; simp; omega
  · by_cases c3 : ct = 3
    · subst c3; simp; omega
    · by_cases c246 : ct = 2 ∨ ct = 4 ∨ ct = 6
      · rcases c246 with rfl | rfl | rfl <;> simp
      · have hne2 : ct ≠ 2 := fun h => c246 (Or.inl h)
        have hne4 : ct ≠ 4 := fun h => c246 (Or.inr (Or.inl h))
        have hne6 : ct ≠ 6 := fun h => c246 (Or.inr (Or.inr h))
        simp [c0, c3, hne2, hne4, hne6]

private theorem capped_spec (h rb : Int) (hh1 : 1 ≤ h) (hh2 : h ≤ 2147483647)
    (hr1 : 1 ≤ rb) (hr2 : rb < 1152921504606846976) :
    png_geom_capped_product_typed h rb = if h * rb ≤ 2147483648 then h * rb else -1 := by
  have wh := wrap_id h (by omega) (by omega)
  have wr := wrap_id rb (by omega) (by omega)
  unfold png_geom_capped_product_typed
  simp only [wh, wr, wrap_c 2147483648, wrap_c 268435456, wrap_c 8]
  by_cases hb : rb > 2147483648
  · have hge : rb ≤ h * rb := by
      have := Int.mul_le_mul (show (1 : Int) ≤ h by omega) (show rb ≤ rb by omega) (by omega) (by omega)
      simpa using this
    simp only [hb, dite_true, show ¬ (h * rb ≤ 2147483648) by omega, ite_false]
  · simp only [hb, dite_false]
    by_cases hs : h ≤ 268435456
    · have hm : h * rb ≤ 268435456 * 2147483648 :=
        Int.mul_le_mul hs (by omega) (by omega) (by omega)
      have hp : 0 ≤ h * rb := Int.mul_nonneg (by omega) (by omega)
      have wm := mul_id h rb (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
      simp only [hs, dite_true, wm, wrap_id (h * rb) (by omega) (by omega)]
      by_cases hc : h * rb > 2147483648
      · simp only [hc, dite_true, show ¬ (h * rb ≤ 2147483648) by omega, ite_false]
      · simp only [hc, dite_false, show h * rb ≤ 2147483648 by omega, ite_true]
    · simp only [hs, dite_false]
      by_cases h8 : rb ≥ 8
      · have hge : 8 * 268435457 ≤ h * rb := by
          have := Int.mul_le_mul (show (268435457 : Int) ≤ h by omega) h8 (by omega) (by omega)
          rw [Int.mul_comm] at this
          omega
        simp only [h8, dite_true, show ¬ (h * rb ≤ 2147483648) by omega, ite_false]
      · have hm : h * rb ≤ 2147483647 * 7 := Int.mul_le_mul hh2 (by omega) (by omega) (by omega)
        have hp : 0 ≤ h * rb := Int.mul_nonneg (by omega) (by omega)
        have wm := mul_id h rb (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
        simp only [h8, dite_false, wm, wrap_id (h * rb) (by omega) (by omega)]
        by_cases hc : h * rb > 2147483648
        · simp only [hc, dite_true, show ¬ (h * rb ≤ 2147483648) by omega, ite_false]
        · simp only [hc, dite_false, show h * rb ≤ 2147483648 by omega, ite_true]

private theorem channels_eq (ct : Int) (h0 : 0 ≤ ct) (h1 : ct ≤ 6) :
    png_geom_raw_channels_typed ct = chOf ct := by
  unfold png_geom_raw_channels_typed chOf
  rw [wrap_id ct (by omega) (by omega), wrap_c 0, wrap_c 3, wrap_c 2, wrap_c 4]
  by_cases a : ct = 0 <;> by_cases b : ct = 3 <;> by_cases c : ct = 2 <;> by_cases d : ct = 4 <;> simp_all

private theorem chOf_bounds (ct : Int) : 1 ≤ chOf ct ∧ chOf ct ≤ 4 := by
  unfold chOf; split <;> (try split) <;> (try split) <;> omega

private theorem valid_ct_bd_bounds (ct bd : Int)
    (hct1 : -1152921504606846976 ≤ ct) (hct2 : ct < 1152921504606846976)
    (hbd1 : -1152921504606846976 ≤ bd) (hbd2 : bd < 1152921504606846976)
    (hv : png_geom_valid_ct_bd_p_typed ct bd = true) :
    0 ≤ ct ∧ ct ≤ 6 ∧ 1 ≤ bd ∧ bd ≤ 16 := by
  have hs := (p1_valid_ct_bd_iff ct bd hct1 hct2 hbd1 hbd2).mp hv
  unfold validCtBdSpec at hs
  omega

private theorem row_span_eq (w ct bd : Int) (hw0 : 1 ≤ w) (hw1 : w ≤ 2147483647)
    (hc0 : 0 ≤ ct) (hc1 : ct ≤ 6) (hb0 : 1 ≤ bd) (hb1 : bd ≤ 16) :
    png_geom_row_span_typed w ct bd = 1 + (w * chOf ct * bd + 7) / 8 := by
  have hch := chOf_bounds ct
  have e1 : w * chOf ct ≤ 2147483647 * 4 := Int.mul_le_mul hw1 hch.2 (by omega) (by omega)
  have e1' : 0 ≤ w * chOf ct := Int.mul_nonneg (by omega) (by omega)
  have e2 : w * chOf ct * bd ≤ (2147483647 * 4) * 16 := Int.mul_le_mul e1 hb1 (by omega) (by omega)
  have e2' : 0 ≤ w * chOf ct * bd := Int.mul_nonneg e1' (by omega)
  unfold png_geom_row_span_typed png_geom_raw_row_bytes_typed
  rw [channels_eq ct hc0 hc1]
  rw [mul_id w (chOf ct) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  rw [mul_id (w * chOf ct) bd (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  rw [add_id (w * chOf ct * bd) 7 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
  rw [shr3_id _ (by omega) (by omega)]
  exact add_id 1 _ (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)

/-- P1 non-interlaced case: equals `plainSpec` when at most 2 GiB and `-1` otherwise, with no intermediate wrap. -/
theorem p1_plain (w h ct bd : Int)
    (hct1 : -1152921504606846976 ≤ ct) (hct2 : ct < 1152921504606846976)
    (hbd1 : -1152921504606846976 ≤ bd) (hbd2 : bd < 1152921504606846976)
    (hv : png_geom_valid_ct_bd_p_typed ct bd = true)
    (hw0 : 1 ≤ w) (hw1 : w ≤ 2147483647) (hh0 : 1 ≤ h) (hh1 : h ≤ 2147483647) :
    png_geom_png_expected_bytes_typed w h ct bd 0 = accv (plainSpec w h (chOf ct) bd) := by
  have hb := valid_ct_bd_bounds ct bd hct1 hct2 hbd1 hbd2 hv
  have hch := chOf_bounds ct
  have e1 : w * chOf ct ≤ 2147483647 * 4 := Int.mul_le_mul hw1 hch.2 (by omega) (by omega)
  have e1' : 0 ≤ w * chOf ct := Int.mul_nonneg (by omega) (by omega)
  have e2 : w * chOf ct * bd ≤ (2147483647 * 4) * 16 := Int.mul_le_mul e1 hb.2.2.2 (by omega) (by omega)
  have e2' : 0 ≤ w * chOf ct * bd := Int.mul_nonneg e1' (by omega)
  unfold png_geom_png_expected_bytes_typed
  rw [wrap_id w (by omega) (by omega), wrap_id h (by omega) (by omega), wrap_c 1, wrap_c 2147483647, wrap_c 0]
  have hcond : (png_geom_valid_ct_bd_p_typed ct bd && decide (w ≥ 1) && decide (w ≤ 2147483647) &&
                decide (h ≥ 1) && decide (h ≤ 2147483647)) = true := by
    simp [hv, hw0, hw1, hh0, hh1]
  simp only [hcond, dite_true]
  rw [row_span_eq w ct bd hw0 hw1 hb.1 hb.2.1 hb.2.2.1 hb.2.2.2]
  rw [capped_spec h _ hh0 hh1 (by omega) (by omega)]
  rfl

private theorem dim_eq (n start k add d : Int) (hn0 : 1 ≤ n) (hn1 : n ≤ 2147483647)
    (hs0 : 0 ≤ start) (hs1 : start ≤ 4) (ha0 : 0 ≤ add) (ha1 : add ≤ 7)
    (hk0 : 0 ≤ k) (hk1 : k ≤ 3) (hd : (2 : Int) ^ k.toNat = d) (hd0 : 1 ≤ d) :
    png_geom_dim_typed n start k add = dimS n start add d := by
  unfold png_geom_dim_typed dimS
  rw [wrap_id n (by omega) (by omega), wrap_id start (by omega) (by omega)]
  split
  · rfl
  · rw [sub_id n start (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    rw [add_id (n - start) add (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    exact shr_id _ k d (by omega) (by omega) hk0 (by omega) hd hd0

private theorem dimS_bounds (n start add d : Int) (hn0 : 1 ≤ n) (hs0 : 0 ≤ start)
    (ha0 : 0 ≤ add) (ha : add < d) (hd0 : 1 ≤ d) :
    0 ≤ dimS n start add d ∧ dimS n start add d ≤ n := by
  unfold dimS
  split
  · omega
  · have q0 : 0 ≤ (n - start + add) / d := Int.ediv_nonneg (by omega) (by omega)
    have q1 : (n - start + add) / d ≤ n := by
      have m : 1 * n ≤ d * n := Int.mul_le_mul (by omega) (by omega) (by omega) (by omega)
      have lt : (n - start + add) / d < n + 1 :=
        Int.ediv_lt_of_lt_mul (by omega) (by rw [Int.add_mul, Int.mul_comm n d]; omega)
      omega
    exact ⟨q0, q1⟩

private theorem termT_nonneg (w h ch bd x0 ax dx y0 ay dy : Int) (hw : 1 ≤ w) (hh : 1 ≤ h)
    (hx : 0 ≤ x0) (hy : 0 ≤ y0) (hax : 0 ≤ ax) (hay : 0 ≤ ay) (hdx : ax < dx) (hdy : ay < dy)
    (hdx1 : 1 ≤ dx) (hdy1 : 1 ≤ dy) (hch : 1 ≤ ch) (hbd : 1 ≤ bd) :
    0 ≤ termT w h ch bd x0 ax dx y0 ay dy := by
  have bw := dimS_bounds w x0 ax dx hw hx hax hdx hdx1
  have bh := dimS_bounds h y0 ay dy hh hy hay hdy hdy1
  unfold termT
  split
  · omega
  · have p0 : 0 ≤ dimS w x0 ax dx * ch := Int.mul_nonneg bw.1 (by omega)
    have p1 : 0 ≤ dimS w x0 ax dx * ch * bd := Int.mul_nonneg p0 (by omega)
    have q : 0 ≤ (dimS w x0 ax dx * ch * bd + 7) / 8 := Int.ediv_nonneg (by omega) (by decide)
    exact Int.mul_nonneg bh.1 (by omega)

private theorem term_eq (w h ct bd x0 kx ax dx y0 ky ay dy : Int) (hw0 : 1 ≤ w) (hw1 : w ≤ 2147483647)
    (hh0 : 1 ≤ h) (hh1 : h ≤ 2147483647) (hc0 : 0 ≤ ct) (hc1 : ct ≤ 6) (hb0 : 1 ≤ bd) (hb1 : bd ≤ 16)
    (hx0 : 0 ≤ x0) (hx1 : x0 ≤ 4) (hy0 : 0 ≤ y0) (hy1 : y0 ≤ 4) (hax0 : 0 ≤ ax) (hax1 : ax ≤ 7)
    (hay0 : 0 ≤ ay) (hay1 : ay ≤ 7) (hkx0 : 0 ≤ kx) (hkx1 : kx ≤ 3) (hky0 : 0 ≤ ky) (hky1 : ky ≤ 3)
    (hdx : (2 : Int) ^ kx.toNat = dx) (hdy : (2 : Int) ^ ky.toNat = dy) (hdx1 : 1 ≤ dx) (hdy1 : 1 ≤ dy)
    (hax : ax < dx) (hay : ay < dy) :
    png_geom_a7_term_typed w h ct bd x0 kx ax y0 ky ay =
      accv (termT w h (chOf ct) bd x0 ax dx y0 ay dy) := by
  have bw := dimS_bounds w x0 ax dx hw0 hx0 hax0 hax hdx1
  have bh := dimS_bounds h y0 ay dy hh0 hy0 hay0 hay hdy1
  have hch := chOf_bounds ct
  unfold png_geom_a7_term_typed
  rw [dim_eq w x0 kx ax dx hw0 hw1 hx0 hx1 hax0 hax1 hkx0 hkx1 hdx hdx1]
  rw [dim_eq h y0 ky ay dy hh0 hh1 hy0 hy1 hay0 hay1 hky0 hky1 hdy hdy1]
  rw [wrap_id (dimS w x0 ax dx) (by omega) (by omega), wrap_id (dimS h y0 ay dy) (by omega) (by omega), wrap_c 0]
  by_cases e1 : dimS w x0 ax dx = 0
  · simp [e1, termT, accv]
  · by_cases e2 : dimS h y0 ay dy = 0
    · simp [e1, e2, termT, accv]
    · have c : ¬ ((if _h : dimS w x0 ax dx = 0 then true else decide (dimS h y0 ay dy = 0)) = true) := by
        simp [e1, e2]
      simp only [c, dite_false]
      rw [row_span_eq (dimS w x0 ax dx) ct bd (by omega) (by omega) hc0 hc1 hb0 hb1]
      have m1 : dimS w x0 ax dx * chOf ct ≤ 2147483647 * 4 := Int.mul_le_mul (by omega) hch.2 (by omega) (by omega)
      have m1' : 0 ≤ dimS w x0 ax dx * chOf ct := Int.mul_nonneg (by omega) (by omega)
      have m2 : dimS w x0 ax dx * chOf ct * bd ≤ (2147483647 * 4) * 16 := Int.mul_le_mul m1 hb1 (by omega) (by omega)
      have m2' : 0 ≤ dimS w x0 ax dx * chOf ct * bd := Int.mul_nonneg m1' (by omega)
      rw [capped_spec (dimS h y0 ay dy) _ (by omega) (by omega) (by omega) (by omega)]
      simp [termT, accv, e1, e2]

private theorem acc_step_eq (u v : Int) (hu0 : -1 ≤ u) (hu1 : u ≤ 2147483648)
    (hv0 : -1 ≤ v) (hv1 : v ≤ 2147483648) :
    png_geom_acc_step_typed u v =
      (if u < 0 ∨ v < 0 then -1 else if u + v > 2147483648 then -1 else u + v) := by
  unfold png_geom_acc_step_typed
  rw [wrap_id u (by omega) (by omega), wrap_id v (by omega) (by omega), wrap_c 0, wrap_c 2147483648]
  rw [add_id u v (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      wrap_id (u + v) (by omega) (by omega)]
  by_cases c1 : u < 0 ∨ v < 0
  · have d : (decide (u < 0) || decide (v < 0)) = true := by simp; omega
    simp only [d, dite_true, c1, ite_true]
  · have d : (decide (u < 0) || decide (v < 0)) = false := by simp; omega
    simp only [d, Bool.false_eq_true, dite_false, c1, ite_false]
    by_cases c2 : u + v > 2147483648
    · simp only [c2, dite_true, ite_true]
    · simp only [c2, dite_false, ite_false]

private theorem accv_bounds (x : Int) (h : 0 ≤ x) : -1 ≤ accv x ∧ accv x ≤ 2147483648 := by
  unfold accv; split <;> omega

private theorem acc_eq (a t : Int) (ha : 0 ≤ a) (ht : 0 ≤ t) :
    png_geom_acc_step_typed (accv a) (accv t) = accv (a + t) := by
  have b1 := accv_bounds a ha
  have b2 := accv_bounds t ht
  rw [acc_step_eq _ _ b1.1 b1.2 b2.1 b2.2]
  unfold accv
  by_cases x : a ≤ 2147483648 <;> by_cases y : t ≤ 2147483648 <;> simp only [x, y, ite_true, ite_false] <;>
    (try split) <;> (try split) <;> omega

/-- P1 Adam7 case: equals `adam7Spec` when at most 2 GiB and `-1` otherwise, with no intermediate wrap. -/
theorem p1_adam7 (w h ct bd : Int)
    (hct1 : -1152921504606846976 ≤ ct) (hct2 : ct < 1152921504606846976)
    (hbd1 : -1152921504606846976 ≤ bd) (hbd2 : bd < 1152921504606846976)
    (hv : png_geom_valid_ct_bd_p_typed ct bd = true)
    (hw0 : 1 ≤ w) (hw1 : w ≤ 2147483647) (hh0 : 1 ≤ h) (hh1 : h ≤ 2147483647) :
    png_geom_png_expected_bytes_typed w h ct bd 1 = accv (adam7Spec w h (chOf ct) bd) := by
  have hb := valid_ct_bd_bounds ct bd hct1 hct2 hbd1 hbd2 hv
  have hch := chOf_bounds ct
  have d8 : (2 : Int) ^ (3 : Int).toNat = 8 := by decide
  have d4 : (2 : Int) ^ (2 : Int).toNat = 4 := by decide
  have d2 : (2 : Int) ^ (1 : Int).toNat = 2 := by decide
  have d1 : (2 : Int) ^ (0 : Int).toNat = 1 := by decide
  have t0 := term_eq w h ct bd 0 3 7 8 0 3 7 8 hw0 hw1 hh0 hh1 hb.1 hb.2.1 hb.2.2.1 hb.2.2.2
    (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) d8 d8 (by decide) (by decide) (by decide) (by decide)
  have t1 := term_eq w h ct bd 4 3 7 8 0 3 7 8 hw0 hw1 hh0 hh1 hb.1 hb.2.1 hb.2.2.1 hb.2.2.2
    (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) d8 d8 (by decide) (by decide) (by decide) (by decide)
  have t2 := term_eq w h ct bd 0 2 3 4 4 3 7 8 hw0 hw1 hh0 hh1 hb.1 hb.2.1 hb.2.2.1 hb.2.2.2
    (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) d4 d8 (by decide) (by decide) (by decide) (by decide)
  have t3 := term_eq w h ct bd 2 2 3 4 0 2 3 4 hw0 hw1 hh0 hh1 hb.1 hb.2.1 hb.2.2.1 hb.2.2.2
    (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) d4 d4 (by decide) (by decide) (by decide) (by decide)
  have t4 := term_eq w h ct bd 0 1 1 2 2 2 3 4 hw0 hw1 hh0 hh1 hb.1 hb.2.1 hb.2.2.1 hb.2.2.2
    (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) d2 d4 (by decide) (by decide) (by decide) (by decide)
  have t5 := term_eq w h ct bd 1 1 1 2 0 1 1 2 hw0 hw1 hh0 hh1 hb.1 hb.2.1 hb.2.2.1 hb.2.2.2
    (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) d2 d2 (by decide) (by decide) (by decide) (by decide)
  have t6 := term_eq w h ct bd 0 0 0 1 1 1 1 2 hw0 hw1 hh0 hh1 hb.1 hb.2.1 hb.2.2.1 hb.2.2.2
    (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) d1 d2 (by decide) (by decide) (by decide) (by decide)
  have n0 := termT_nonneg w h (chOf ct) bd 0 7 8 0 7 8 hw0 hh0 (by decide) (by decide) (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) hch.1 hb.2.2.1
  have n1 := termT_nonneg w h (chOf ct) bd 4 7 8 0 7 8 hw0 hh0 (by decide) (by decide) (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) hch.1 hb.2.2.1
  have n2 := termT_nonneg w h (chOf ct) bd 0 3 4 4 7 8 hw0 hh0 (by decide) (by decide) (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) hch.1 hb.2.2.1
  have n3 := termT_nonneg w h (chOf ct) bd 2 3 4 0 3 4 hw0 hh0 (by decide) (by decide) (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) hch.1 hb.2.2.1
  have n4 := termT_nonneg w h (chOf ct) bd 0 1 2 2 3 4 hw0 hh0 (by decide) (by decide) (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) hch.1 hb.2.2.1
  have n5 := termT_nonneg w h (chOf ct) bd 1 1 2 0 1 2 hw0 hh0 (by decide) (by decide) (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) hch.1 hb.2.2.1
  have n6 := termT_nonneg w h (chOf ct) bd 0 0 1 1 1 2 hw0 hh0 (by decide) (by decide) (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) hch.1 hb.2.2.1
  unfold png_geom_png_expected_bytes_typed
  rw [wrap_id w (by omega) (by omega), wrap_id h (by omega) (by omega), wrap_c 1, wrap_c 2147483647, wrap_c 0]
  have hcond : (png_geom_valid_ct_bd_p_typed ct bd && decide (w ≥ 1) && decide (w ≤ 2147483647) &&
                decide (h ≥ 1) && decide (h ≤ 2147483647)) = true := by
    simp [hv, hw0, hw1, hh0, hh1]
  have h10 : ¬ ((1 : Int) = 0) := by decide
  simp only [hcond, dite_true, h10, dite_false]
  unfold png_geom_adam7_bytes_typed
  rw [t0, t1, t2, t3, t4, t5, t6]
  rw [acc_eq _ _ n0 n1]
  rw [acc_eq _ _ (by omega) n2]
  rw [acc_eq _ _ (by omega) n3]
  rw [acc_eq _ _ (by omega) n4]
  rw [acc_eq _ _ (by omega) n5]
  rw [acc_eq _ _ (by omega) n6]
  rfl

/-- P1 invalid pair: any invalid `(ct, bd)` pair yields `-1`. -/
theorem p1_invalid_pair (w h ct bd i : Int) (hv : png_geom_valid_ct_bd_p_typed ct bd = false) :
    png_geom_png_expected_bytes_typed w h ct bd i = -1 := by
  unfold png_geom_png_expected_bytes_typed
  simp [hv]

/-- P1 out-of-range dimensions: `w` or `h` outside `1..2^31-1` yields `-1`. -/
theorem p1_dims_out_of_range (w h ct bd i : Int)
    (hw0 : -1152921504606846976 ≤ w) (hw1 : w < 1152921504606846976)
    (hh0 : -1152921504606846976 ≤ h) (hh1 : h < 1152921504606846976)
    (hout : w < 1 ∨ w > 2147483647 ∨ h < 1 ∨ h > 2147483647) :
    png_geom_png_expected_bytes_typed w h ct bd i = -1 := by
  unfold png_geom_png_expected_bytes_typed
  rw [wrap_id w hw0 hw1, wrap_id h hh0 hh1, wrap_c 1, wrap_c 2147483647]
  have hcond : (png_geom_valid_ct_bd_p_typed ct bd && decide (w ≥ 1) && decide (w ≤ 2147483647) &&
                decide (h ≥ 1) && decide (h ≤ 2147483647)) = false := by
    cases h0 : png_geom_valid_ct_bd_p_typed ct bd
    · rfl
    · simp only [Bool.and_eq_false_imp, Bool.and_eq_true, decide_eq_true_eq, decide_eq_false_iff_not]
      intro h1 h2
      omega
  simp only [hcond, Bool.false_eq_true, dite_false]

/-- P1 invalid interlace method: any fixnum interlace value other than 0 or 1 yields `-1`. -/
theorem p1_interlace_other (w h ct bd i : Int)
    (hi0 : -1152921504606846976 ≤ i) (hi1 : i < 1152921504606846976) (hi : i ≠ 0 ∧ i ≠ 1) :
    png_geom_png_expected_bytes_typed w h ct bd i = -1 := by
  unfold png_geom_png_expected_bytes_typed
  rw [wrap_id i hi0 hi1, wrap_c 0, wrap_c 1]
  split <;> (try split) <;> (try split) <;> simp_all

/-- P1 concrete regression edges required by Section 4.2. -/
theorem p1_regression_edges :
    png_geom_png_expected_bytes_typed (-1) 1 0 8 0 = -1 ∧
    png_geom_png_expected_bytes_typed 0 1 0 8 1 = -1 ∧
    png_geom_png_expected_bytes_typed 1 1 1 8 0 = -1 ∧
    png_geom_png_expected_bytes_typed 255 128 0 8 0 = 32768 := by
  exact ⟨by decide, by decide, by decide, by decide⟩

-- ===========================================================================
-- P2: Adam7 Pass Partition, Coordinate Mapping, and Scatter Bounds
-- ===========================================================================

/-- Unique Adam7 pass owning image pixel `(x, y)` (ISO/IEC 15948 8x8 interlace pattern). -/
def adam7PassOf (x y : Int) : Int :=
  if y % 2 = 1 then 6
  else if x % 2 = 1 then 5
  else if y % 4 = 2 then 4
  else if x % 4 = 2 then 3
  else if y % 8 = 4 then 2
  else if x % 8 = 4 then 1
  else 0

private theorem pass_cases (p : Int) (hp0 : 0 ≤ p) (hp1 : p ≤ 6) :
    p = 0 ∨ p = 1 ∨ p = 2 ∨ p = 3 ∨ p = 4 ∨ p = 5 ∨ p = 6 := by
  omega

private theorem a7_x0_vals :
    png_geom_a7_x0_typed 0 = 0 ∧ png_geom_a7_x0_typed 1 = 4 ∧ png_geom_a7_x0_typed 2 = 0 ∧
    png_geom_a7_x0_typed 3 = 2 ∧ png_geom_a7_x0_typed 4 = 0 ∧ png_geom_a7_x0_typed 5 = 1 ∧
    png_geom_a7_x0_typed 6 = 0 := by decide

private theorem a7_y0_vals :
    png_geom_a7_y0_typed 0 = 0 ∧ png_geom_a7_y0_typed 1 = 0 ∧ png_geom_a7_y0_typed 2 = 4 ∧
    png_geom_a7_y0_typed 3 = 0 ∧ png_geom_a7_y0_typed 4 = 2 ∧ png_geom_a7_y0_typed 5 = 0 ∧
    png_geom_a7_y0_typed 6 = 1 := by decide

private theorem a7_dx_vals :
    png_geom_a7_dx_typed 0 = 8 ∧ png_geom_a7_dx_typed 1 = 8 ∧ png_geom_a7_dx_typed 2 = 4 ∧
    png_geom_a7_dx_typed 3 = 4 ∧ png_geom_a7_dx_typed 4 = 2 ∧ png_geom_a7_dx_typed 5 = 2 ∧
    png_geom_a7_dx_typed 6 = 1 := by decide

private theorem a7_dy_vals :
    png_geom_a7_dy_typed 0 = 8 ∧ png_geom_a7_dy_typed 1 = 8 ∧ png_geom_a7_dy_typed 2 = 8 ∧
    png_geom_a7_dy_typed 3 = 4 ∧ png_geom_a7_dy_typed 4 = 4 ∧ png_geom_a7_dy_typed 5 = 2 ∧
    png_geom_a7_dy_typed 6 = 2 := by decide

private theorem a7_pass_w_eval (w p : Int) (hw0 : 1 ≤ w) (hw1 : w ≤ 2147483647)
    (hp0 : 0 ≤ p) (hp1 : p ≤ 6) :
    png_geom_a7_pass_w_typed w p =
      dimS w (png_geom_a7_x0_typed p) (png_geom_a7_dx_typed p - 1) (png_geom_a7_dx_typed p) := by
  unfold png_geom_a7_pass_w_typed
  rcases pass_cases p hp0 hp1 with rfl | rfl | rfl | rfl | rfl | rfl | rfl
  · exact dim_eq w 0 3 7 8 hw0 hw1 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact dim_eq w 4 3 7 8 hw0 hw1 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact dim_eq w 0 2 3 4 hw0 hw1 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact dim_eq w 2 2 3 4 hw0 hw1 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact dim_eq w 0 1 1 2 hw0 hw1 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact dim_eq w 1 1 1 2 hw0 hw1 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact dim_eq w 0 0 0 1 hw0 hw1 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)

private theorem a7_pass_h_eval (h p : Int) (hh0 : 1 ≤ h) (hh1 : h ≤ 2147483647)
    (hp0 : 0 ≤ p) (hp1 : p ≤ 6) :
    png_geom_a7_pass_h_typed h p =
      dimS h (png_geom_a7_y0_typed p) (png_geom_a7_dy_typed p - 1) (png_geom_a7_dy_typed p) := by
  unfold png_geom_a7_pass_h_typed
  rcases pass_cases p hp0 hp1 with rfl | rfl | rfl | rfl | rfl | rfl | rfl
  · exact dim_eq h 0 3 7 8 hh0 hh1 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact dim_eq h 0 3 7 8 hh0 hh1 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact dim_eq h 4 3 7 8 hh0 hh1 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact dim_eq h 0 2 3 4 hh0 hh1 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact dim_eq h 2 2 3 4 hh0 hh1 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact dim_eq h 0 1 1 2 hh0 hh1 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact dim_eq h 1 1 1 2 hh0 hh1 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)

private theorem a7_dst_coord_aux (n x0 dx px : Int)
    (hn0 : 1 ≤ n) (hn1 : n ≤ 2147483647) (hx0 : 0 ≤ x0) (hx1 : x0 ≤ 4)
    (hd0 : 1 ≤ dx) (hd1 : dx ≤ 8) (hpx0 : 0 ≤ px) (hpx1 : px < dimS n x0 (dx - 1) dx) :
    aFxAddInt x0 (aFxMulInt px dx) = x0 + px * dx ∧ 0 ≤ x0 + px * dx ∧ x0 + px * dx < n := by
  unfold dimS at hpx1
  have hlt : 0 ≤ x0 + px * dx ∧ x0 + px * dx < n := by
    split at hpx1
    · omega
    · have hprod : px * dx < n - x0 := by
        have h1 : px + 1 ≤ (n - x0 + (dx - 1)) / dx := by omega
        have h2 : (px + 1) * dx ≤ ((n - x0 + (dx - 1)) / dx) * dx :=
          Int.mul_le_mul_of_nonneg_right h1 (by omega)
        have h3 : ((n - x0 + (dx - 1)) / dx) * dx ≤ n - x0 + (dx - 1) := by
          have := Int.emod_nonneg (n - x0 + (dx - 1)) (show dx ≠ 0 by omega)
          have hdm := Int.mul_ediv_add_emod (n - x0 + (dx - 1)) dx
          rw [Int.mul_comm] at hdm
          omega
        have h4 : (px + 1) * dx = px * dx + dx := by rw [Int.add_mul, Int.one_mul]
        omega
      have hnn : 0 ≤ px * dx := Int.mul_nonneg hpx0 (by omega)
      omega
  have hpx_le : px < n := by
    have : px * 1 ≤ px * dx := Int.mul_le_mul_of_nonneg_left hd0 hpx0
    omega
  refine ⟨?_, hlt.1, hlt.2⟩
  rw [mul_id px dx (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  exact add_id x0 (px * dx) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)

private theorem a7_dst_x_eq (w p px : Int) (hw0 : 1 ≤ w) (hw1 : w ≤ 2147483647)
    (hp0 : 0 ≤ p) (hp1 : p ≤ 6) (hpx0 : 0 ≤ px) (hpx1 : px < png_geom_a7_pass_w_typed w p) :
    png_geom_a7_dst_x_typed p px = png_geom_a7_x0_typed p + px * png_geom_a7_dx_typed p ∧
    0 ≤ png_geom_a7_x0_typed p + px * png_geom_a7_dx_typed p ∧
    png_geom_a7_x0_typed p + px * png_geom_a7_dx_typed p < w := by
  rw [a7_pass_w_eval w p hw0 hw1 hp0 hp1] at hpx1
  have hb : 0 ≤ png_geom_a7_x0_typed p ∧ png_geom_a7_x0_typed p ≤ 4 ∧
            1 ≤ png_geom_a7_dx_typed p ∧ png_geom_a7_dx_typed p ≤ 8 := by
    rcases pass_cases p hp0 hp1 with rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  exact a7_dst_coord_aux w (png_geom_a7_x0_typed p) (png_geom_a7_dx_typed p) px
    hw0 hw1 hb.1 hb.2.1 hb.2.2.1 hb.2.2.2 hpx0 hpx1

private theorem a7_dst_y_eq (h p py : Int) (hh0 : 1 ≤ h) (hh1 : h ≤ 2147483647)
    (hp0 : 0 ≤ p) (hp1 : p ≤ 6) (hpy0 : 0 ≤ py) (hpy1 : py < png_geom_a7_pass_h_typed h p) :
    png_geom_a7_dst_y_typed p py = png_geom_a7_y0_typed p + py * png_geom_a7_dy_typed p ∧
    0 ≤ png_geom_a7_y0_typed p + py * png_geom_a7_dy_typed p ∧
    png_geom_a7_y0_typed p + py * png_geom_a7_dy_typed p < h := by
  rw [a7_pass_h_eval h p hh0 hh1 hp0 hp1] at hpy1
  have hb : 0 ≤ png_geom_a7_y0_typed p ∧ png_geom_a7_y0_typed p ≤ 4 ∧
            1 ≤ png_geom_a7_dy_typed p ∧ png_geom_a7_dy_typed p ≤ 8 := by
    rcases pass_cases p hp0 hp1 with rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  exact a7_dst_coord_aux h (png_geom_a7_y0_typed p) (png_geom_a7_dy_typed p) py
    hh0 hh1 hb.1 hb.2.1 hb.2.2.1 hb.2.2.2 hpy0 hpy1

/-- P2 forward bounds: every valid Adam7 pass coordinate maps into `[0, w) x [0, h)` with no wrap. -/
theorem p2_adam7_coords_in_bounds (w h p px py : Int)
    (hw0 : 1 ≤ w) (hw1 : w ≤ 2147483647) (hh0 : 1 ≤ h) (hh1 : h ≤ 2147483647)
    (hp0 : 0 ≤ p) (hp1 : p ≤ 6)
    (hpx0 : 0 ≤ px) (hpx1 : px < png_geom_a7_pass_w_typed w p)
    (hpy0 : 0 ≤ py) (hpy1 : py < png_geom_a7_pass_h_typed h p) :
    0 ≤ png_geom_a7_dst_x_typed p px ∧ png_geom_a7_dst_x_typed p px < w ∧
    0 ≤ png_geom_a7_dst_y_typed p py ∧ png_geom_a7_dst_y_typed p py < h := by
  have hx := a7_dst_x_eq w p px hw0 hw1 hp0 hp1 hpx0 hpx1
  have hy := a7_dst_y_eq h p py hh0 hh1 hp0 hp1 hpy0 hpy1
  exact ⟨hx.1 ▸ hx.2.1, hx.1 ▸ hx.2.2, hy.1 ▸ hy.2.1, hy.1 ▸ hy.2.2⟩

private theorem adam7PassOf_of_dst (w h p px py : Int)
    (hw0 : 1 ≤ w) (hw1 : w ≤ 2147483647) (hh0 : 1 ≤ h) (hh1 : h ≤ 2147483647)
    (hp0 : 0 ≤ p) (hp1 : p ≤ 6)
    (hpx0 : 0 ≤ px) (hpx1 : px < png_geom_a7_pass_w_typed w p)
    (hpy0 : 0 ≤ py) (hpy1 : py < png_geom_a7_pass_h_typed h p) :
    adam7PassOf (png_geom_a7_dst_x_typed p px) (png_geom_a7_dst_y_typed p py) = p := by
  have hx := a7_dst_x_eq w p px hw0 hw1 hp0 hp1 hpx0 hpx1
  have hy := a7_dst_y_eq h p py hh0 hh1 hp0 hp1 hpy0 hpy1
  rw [hx.1, hy.1]
  unfold adam7PassOf
  have vx := a7_x0_vals; have vy := a7_y0_vals; have vdx := a7_dx_vals; have vdy := a7_dy_vals
  rcases pass_cases p hp0 hp1 with rfl | rfl | rfl | rfl | rfl | rfl | rfl
  · rw [vx.1, vy.1, vdx.1, vdy.1]; omega
  · rw [vx.2.1, vy.2.1, vdx.2.1, vdy.2.1]; omega
  · rw [vx.2.2.1, vy.2.2.1, vdx.2.2.1, vdy.2.2.1]; omega
  · rw [vx.2.2.2.1, vy.2.2.2.1, vdx.2.2.2.1, vdy.2.2.2.1]; omega
  · rw [vx.2.2.2.2.1, vy.2.2.2.2.1, vdx.2.2.2.2.1, vdy.2.2.2.2.1]; omega
  · rw [vx.2.2.2.2.2.1, vy.2.2.2.2.2.1, vdx.2.2.2.2.2.1, vdy.2.2.2.2.2.1]; omega
  · rw [vx.2.2.2.2.2.2, vy.2.2.2.2.2.2, vdx.2.2.2.2.2.2, vdy.2.2.2.2.2.2]; omega

private theorem adam7PassOf_classify (x y : Int) :
    (adam7PassOf x y = 6 ∧ y % 2 = 1) ∨
    (adam7PassOf x y = 5 ∧ y % 2 = 0 ∧ x % 2 = 1) ∨
    (adam7PassOf x y = 4 ∧ y % 4 = 2 ∧ x % 2 = 0) ∨
    (adam7PassOf x y = 3 ∧ y % 4 = 0 ∧ x % 4 = 2) ∨
    (adam7PassOf x y = 2 ∧ y % 8 = 4 ∧ x % 4 = 0) ∨
    (adam7PassOf x y = 1 ∧ y % 8 = 0 ∧ x % 8 = 4) ∨
    (adam7PassOf x y = 0 ∧ y % 8 = 0 ∧ x % 8 = 0) := by
  by_cases h6 : y % 2 = 1
  · have hp : adam7PassOf x y = 6 := by unfold adam7PassOf; simp only [h6, ite_true]
    exact Or.inl ⟨hp, h6⟩
  · by_cases h5 : x % 2 = 1
    · have hp : adam7PassOf x y = 5 := by unfold adam7PassOf; simp only [h6, h5, ite_true, ite_false]
      exact Or.inr (Or.inl ⟨hp, by omega, h5⟩)
    · by_cases h4 : y % 4 = 2
      · have hp : adam7PassOf x y = 4 := by unfold adam7PassOf; simp only [h6, h5, h4, ite_true, ite_false]
        exact Or.inr (Or.inr (Or.inl ⟨hp, h4, by omega⟩))
      · by_cases h3 : x % 4 = 2
        · have hp : adam7PassOf x y = 3 := by unfold adam7PassOf; simp only [h6, h5, h4, h3, ite_true, ite_false]
          exact Or.inr (Or.inr (Or.inr (Or.inl ⟨hp, by omega, h3⟩)))
        · by_cases h2 : y % 8 = 4
          · have hp : adam7PassOf x y = 2 := by unfold adam7PassOf; simp only [h6, h5, h4, h3, h2, ite_true, ite_false]
            exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inl ⟨hp, h2, by omega⟩))))
          · by_cases h1 : x % 8 = 4
            · have hp : adam7PassOf x y = 1 := by
                unfold adam7PassOf; simp only [h6, h5, h4, h3, h2, h1, ite_true, ite_false]
              exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl ⟨hp, by omega, h1⟩)))))
            · have hp : adam7PassOf x y = 0 := by
                unfold adam7PassOf; simp only [h6, h5, h4, h3, h2, h1, ite_false]
              exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr ⟨hp, by omega, by omega⟩)))))

private theorem adam7_pass_witness (w h x y p x0 dx y0 dy : Int)
    (hw0 : 1 ≤ w) (hw1 : w ≤ 2147483647) (hh0 : 1 ≤ h) (hh1 : h ≤ 2147483647)
    (hx0 : 0 ≤ x) (hx1 : x < w) (hy0 : 0 ≤ y) (hy1 : y < h)
    (hp0 : 0 ≤ p) (hp1 : p ≤ 6)
    (hx0e : png_geom_a7_x0_typed p = x0) (hdxe : png_geom_a7_dx_typed p = dx)
    (hy0e : png_geom_a7_y0_typed p = y0) (hdye : png_geom_a7_dy_typed p = dy)
    (hmodx : x % dx = x0) (hmody : y % dy = y0)
    (hx0b : 0 ≤ x0 ∧ x0 < dx) (hy0b : 0 ≤ y0 ∧ y0 < dy) :
    0 ≤ p ∧ p ≤ 6 ∧
    0 ≤ (x - x0) / dx ∧ (x - x0) / dx < png_geom_a7_pass_w_typed w p ∧
    0 ≤ (y - y0) / dy ∧ (y - y0) / dy < png_geom_a7_pass_h_typed h p ∧
    png_geom_a7_dst_x_typed p ((x - x0) / dx) = x ∧
    png_geom_a7_dst_y_typed p ((y - y0) / dy) = y := by
  have hx_dm := Int.mul_ediv_add_emod x dx
  have hy_dm := Int.mul_ediv_add_emod y dy
  have hxq_nn : 0 ≤ x / dx := Int.ediv_nonneg hx0 (by omega)
  have hyq_nn : 0 ≤ y / dy := Int.ediv_nonneg hy0 (by omega)
  have hxm_nn : 0 ≤ dx * (x / dx) := Int.mul_nonneg (by omega) hxq_nn
  have hym_nn : 0 ≤ dy * (y / dy) := Int.mul_nonneg (by omega) hyq_nn
  have hxx0 : x0 ≤ x := by omega
  have hyy0 : y0 ≤ y := by omega
  have hx_sub : x - x0 = dx * (x / dx) := by omega
  have hy_sub : y - y0 = dy * (y / dy) := by omega
  have hx_div : (x - x0) / dx = x / dx := by
    rw [hx_sub, Int.mul_ediv_cancel_left _ (by omega)]
  have hy_div : (y - y0) / dy = y / dy := by
    rw [hy_sub, Int.mul_ediv_cancel_left _ (by omega)]
  have hpx_ge : 0 ≤ (x - x0) / dx := by rw [hx_div]; exact hxq_nn
  have hpy_ge : 0 ≤ (y - y0) / dy := by rw [hy_div]; exact hyq_nn
  have hpx_lt : (x - x0) / dx < png_geom_a7_pass_w_typed w p := by
    rw [a7_pass_w_eval w p hw0 hw1 hp0 hp1, hx0e, hdxe]
    unfold dimS
    have hgt : ¬ (w ≤ x0) := by omega
    simp only [hgt, ite_false]
    have h1 : x - x0 + dx ≤ w - x0 + (dx - 1) := by omega
    have h2 : (x - x0) / dx + 1 = (x - x0 + dx) / dx := by
      rw [Int.add_ediv_of_dvd_right (Int.dvd_refl dx), Int.ediv_self (by omega)]
    have h3 : (x - x0 + dx) / dx ≤ (w - x0 + (dx - 1)) / dx := Int.ediv_le_ediv (by omega) h1
    omega
  have hpy_lt : (y - y0) / dy < png_geom_a7_pass_h_typed h p := by
    rw [a7_pass_h_eval h p hh0 hh1 hp0 hp1, hy0e, hdye]
    unfold dimS
    have hgt : ¬ (h ≤ y0) := by omega
    simp only [hgt, ite_false]
    have h1 : y - y0 + dy ≤ h - y0 + (dy - 1) := by omega
    have h2 : (y - y0) / dy + 1 = (y - y0 + dy) / dy := by
      rw [Int.add_ediv_of_dvd_right (Int.dvd_refl dy), Int.ediv_self (by omega)]
    have h3 : (y - y0 + dy) / dy ≤ (h - y0 + (dy - 1)) / dy := Int.ediv_le_ediv (by omega) h1
    omega
  have hdx := (a7_dst_x_eq w p ((x - x0) / dx) hw0 hw1 hp0 hp1 hpx_ge hpx_lt).1
  have hdy := (a7_dst_y_eq h p ((y - y0) / dy) hh0 hh1 hp0 hp1 hpy_ge hpy_lt).1
  have hx_back : x0 + ((x - x0) / dx) * dx = x := by
    rw [hx_div, Int.mul_comm]; omega
  have hy_back : y0 + ((y - y0) / dy) * dy = y := by
    rw [hy_div, Int.mul_comm]; omega
  refine ⟨hp0, hp1, hpx_ge, hpx_lt, hpy_ge, hpy_lt, ?_, ?_⟩
  · rw [hdx, hx0e, hdxe, hx_back]
  · rw [hdy, hy0e, hdye, hy_back]

/-- P2 partition & uniqueness: every pixel `(x, y)` of a `w x h` image belongs to exactly one Adam7 pass,
with unique in-range pass coordinates `(px, py)` that map back to `(x, y)`. -/
theorem p2_adam7_pixel_unique_pass (w h x y : Int)
    (hw0 : 1 ≤ w) (hw1 : w ≤ 2147483647) (hh0 : 1 ≤ h) (hh1 : h ≤ 2147483647)
    (hx0 : 0 ≤ x) (hx1 : x < w) (hy0 : 0 ≤ y) (hy1 : y < h) :
    let p := adam7PassOf x y
    let px := (x - png_geom_a7_x0_typed p) / png_geom_a7_dx_typed p
    let py := (y - png_geom_a7_y0_typed p) / png_geom_a7_dy_typed p
    (0 ≤ p ∧ p ≤ 6 ∧
     0 ≤ px ∧ px < png_geom_a7_pass_w_typed w p ∧
     0 ≤ py ∧ py < png_geom_a7_pass_h_typed h p ∧
     png_geom_a7_dst_x_typed p px = x ∧
     png_geom_a7_dst_y_typed p py = y) ∧
    (∀ p' px' py',
      0 ≤ p' → p' ≤ 6 →
      0 ≤ px' → px' < png_geom_a7_pass_w_typed w p' →
      0 ≤ py' → py' < png_geom_a7_pass_h_typed h p' →
      png_geom_a7_dst_x_typed p' px' = x →
      png_geom_a7_dst_y_typed p' py' = y →
      p' = p ∧ px' = px ∧ py' = py) := by
  dsimp only
  have vx := a7_x0_vals; have vy := a7_y0_vals; have vdx := a7_dx_vals; have vdy := a7_dy_vals
  have hex :
      0 ≤ adam7PassOf x y ∧ adam7PassOf x y ≤ 6 ∧
      0 ≤ (x - png_geom_a7_x0_typed (adam7PassOf x y)) / png_geom_a7_dx_typed (adam7PassOf x y) ∧
      (x - png_geom_a7_x0_typed (adam7PassOf x y)) / png_geom_a7_dx_typed (adam7PassOf x y) <
        png_geom_a7_pass_w_typed w (adam7PassOf x y) ∧
      0 ≤ (y - png_geom_a7_y0_typed (adam7PassOf x y)) / png_geom_a7_dy_typed (adam7PassOf x y) ∧
      (y - png_geom_a7_y0_typed (adam7PassOf x y)) / png_geom_a7_dy_typed (adam7PassOf x y) <
        png_geom_a7_pass_h_typed h (adam7PassOf x y) ∧
      png_geom_a7_dst_x_typed (adam7PassOf x y)
        ((x - png_geom_a7_x0_typed (adam7PassOf x y)) / png_geom_a7_dx_typed (adam7PassOf x y)) = x ∧
      png_geom_a7_dst_y_typed (adam7PassOf x y)
        ((y - png_geom_a7_y0_typed (adam7PassOf x y)) / png_geom_a7_dy_typed (adam7PassOf x y)) = y := by
    rcases adam7PassOf_classify x y with ⟨hp, hm⟩ | ⟨hp, hmy, hmx⟩ | ⟨hp, hmy, hmx⟩ |
      ⟨hp, hmy, hmx⟩ | ⟨hp, hmy, hmx⟩ | ⟨hp, hmy, hmx⟩ | ⟨hp, hmy, hmx⟩
    · rw [hp, vx.2.2.2.2.2.2, vdx.2.2.2.2.2.2, vy.2.2.2.2.2.2, vdy.2.2.2.2.2.2]
      exact adam7_pass_witness w h x y 6 0 1 1 2 hw0 hw1 hh0 hh1 hx0 hx1 hy0 hy1 (by decide) (by decide)
        vx.2.2.2.2.2.2 vdx.2.2.2.2.2.2 vy.2.2.2.2.2.2 vdy.2.2.2.2.2.2 (by omega) hm (by decide) (by decide)
    · rw [hp, vx.2.2.2.2.2.1, vdx.2.2.2.2.2.1, vy.2.2.2.2.2.1, vdy.2.2.2.2.2.1]
      exact adam7_pass_witness w h x y 5 1 2 0 2 hw0 hw1 hh0 hh1 hx0 hx1 hy0 hy1 (by decide) (by decide)
        vx.2.2.2.2.2.1 vdx.2.2.2.2.2.1 vy.2.2.2.2.2.1 vdy.2.2.2.2.2.1 hmx hmy (by decide) (by decide)
    · rw [hp, vx.2.2.2.2.1, vdx.2.2.2.2.1, vy.2.2.2.2.1, vdy.2.2.2.2.1]
      exact adam7_pass_witness w h x y 4 0 2 2 4 hw0 hw1 hh0 hh1 hx0 hx1 hy0 hy1 (by decide) (by decide)
        vx.2.2.2.2.1 vdx.2.2.2.2.1 vy.2.2.2.2.1 vdy.2.2.2.2.1 hmx hmy (by decide) (by decide)
    · rw [hp, vx.2.2.2.1, vdx.2.2.2.1, vy.2.2.2.1, vdy.2.2.2.1]
      exact adam7_pass_witness w h x y 3 2 4 0 4 hw0 hw1 hh0 hh1 hx0 hx1 hy0 hy1 (by decide) (by decide)
        vx.2.2.2.1 vdx.2.2.2.1 vy.2.2.2.1 vdy.2.2.2.1 hmx hmy (by decide) (by decide)
    · rw [hp, vx.2.2.1, vdx.2.2.1, vy.2.2.1, vdy.2.2.1]
      exact adam7_pass_witness w h x y 2 0 4 4 8 hw0 hw1 hh0 hh1 hx0 hx1 hy0 hy1 (by decide) (by decide)
        vx.2.2.1 vdx.2.2.1 vy.2.2.1 vdy.2.2.1 hmx hmy (by decide) (by decide)
    · rw [hp, vx.2.1, vdx.2.1, vy.2.1, vdy.2.1]
      exact adam7_pass_witness w h x y 1 4 8 0 8 hw0 hw1 hh0 hh1 hx0 hx1 hy0 hy1 (by decide) (by decide)
        vx.2.1 vdx.2.1 vy.2.1 vdy.2.1 hmx hmy (by decide) (by decide)
    · rw [hp, vx.1, vdx.1, vy.1, vdy.1]
      exact adam7_pass_witness w h x y 0 0 8 0 8 hw0 hw1 hh0 hh1 hx0 hx1 hy0 hy1 (by decide) (by decide)
        vx.1 vdx.1 vy.1 vdy.1 hmx hmy (by decide) (by decide)
  refine ⟨hex, ?_⟩
  intro p' px' py' hp0' hp1' hpx0' hpx1' hpy0' hpy1' hdx' hdy'
  have hp_eq : p' = adam7PassOf x y := by
    have hpass := adam7PassOf_of_dst w h p' px' py' hw0 hw1 hh0 hh1 hp0' hp1' hpx0' hpx1' hpy0' hpy1'
    rw [hdx', hdy'] at hpass
    exact hpass.symm
  subst hp_eq
  have hx' := (a7_dst_x_eq w (adam7PassOf x y) px' hw0 hw1 hp0' hp1' hpx0' hpx1').1
  have hy' := (a7_dst_y_eq h (adam7PassOf x y) py' hh0 hh1 hp0' hp1' hpy0' hpy1').1
  rw [hx'] at hdx'
  rw [hy'] at hdy'
  refine ⟨rfl, ?_, ?_⟩
  · rcases pass_cases (adam7PassOf x y) hp0' hp1' with hp | hp | hp | hp | hp | hp | hp
    · rw [hp, vx.1, vdx.1] at hdx' ⊢; omega
    · rw [hp, vx.2.1, vdx.2.1] at hdx' ⊢; omega
    · rw [hp, vx.2.2.1, vdx.2.2.1] at hdx' ⊢; omega
    · rw [hp, vx.2.2.2.1, vdx.2.2.2.1] at hdx' ⊢; omega
    · rw [hp, vx.2.2.2.2.1, vdx.2.2.2.2.1] at hdx' ⊢; omega
    · rw [hp, vx.2.2.2.2.2.1, vdx.2.2.2.2.2.1] at hdx' ⊢; omega
    · rw [hp, vx.2.2.2.2.2.2, vdx.2.2.2.2.2.2] at hdx' ⊢; omega
  · rcases pass_cases (adam7PassOf x y) hp0' hp1' with hp | hp | hp | hp | hp | hp | hp
    · rw [hp, vy.1, vdy.1] at hdy' ⊢; omega
    · rw [hp, vy.2.1, vdy.2.1] at hdy' ⊢; omega
    · rw [hp, vy.2.2.1, vdy.2.2.1] at hdy' ⊢; omega
    · rw [hp, vy.2.2.2.1, vdy.2.2.2.1] at hdy' ⊢; omega
    · rw [hp, vy.2.2.2.2.1, vdy.2.2.2.2.1] at hdy' ⊢; omega
    · rw [hp, vy.2.2.2.2.2.1, vdy.2.2.2.2.2.1] at hdy' ⊢; omega
    · rw [hp, vy.2.2.2.2.2.2, vdy.2.2.2.2.2.2] at hdy' ⊢; omega

private theorem scatter_linear_bounds (w h out_bpp x y : Int)
    (hw0 : 1 ≤ w) (hh0 : 1 ≤ h) (hb0 : 1 ≤ out_bpp) (hb1 : out_bpp ≤ 8)
    (hrast : w * h * out_bpp ≤ 8589934592)
    (hx0 : 0 ≤ x) (hx1 : x < w) (hy0 : 0 ≤ y) (hy1 : y < h) :
    0 ≤ y * w ∧ y * w + x < w * h ∧
    0 ≤ (y * w + x) * out_bpp ∧ (y * w + x) * out_bpp + out_bpp ≤ w * h * out_bpp ∧
    w * h ≤ 8589934592 := by
  have hwh0 : 0 ≤ w * h := Int.mul_nonneg (by omega) (by omega)
  have hwh_le : w * h ≤ 8589934592 := by
    have : w * h * 1 ≤ w * h * out_bpp := Int.mul_le_mul_of_nonneg_left hb0 hwh0
    omega
  have hyw0 : 0 ≤ y * w := Int.mul_nonneg hy0 (by omega)
  have hy1w : (y + 1) * w ≤ h * w := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
  have hidx_lt : y * w + x < w * h := by
    have : (y + 1) * w = y * w + w := by rw [Int.add_mul, Int.one_mul]
    have hc : h * w = w * h := Int.mul_comm h w
    omega
  have hoff0 : 0 ≤ (y * w + x) * out_bpp := Int.mul_nonneg (by omega) (by omega)
  have hoff_end : (y * w + x) * out_bpp + out_bpp ≤ w * h * out_bpp := by
    have h1 : (y * w + x + 1) * out_bpp ≤ w * h * out_bpp :=
      Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
    have h2 : (y * w + x + 1) * out_bpp = (y * w + x) * out_bpp + out_bpp := by
      rw [Int.add_mul, Int.one_mul]
    omega
  exact ⟨hyw0, hidx_lt, hoff0, hoff_end, hwh_le⟩

/-- P2 contiguous scatter bounds: for any valid image within the 8 GiB hard raster ceiling and any
in-range Adam7 pass pixel, `a7-scatter-offset` equals `((y0 + py * dy) * w + (x0 + px * dx)) * out_bpp`
with no intermediate wrap and its `out_bpp`-byte span lies completely inside `[0, w * h * out_bpp)`. -/
theorem p2_adam7_scatter_bounds (w h out_bpp p px py : Int)
    (hw0 : 1 ≤ w) (hw1 : w ≤ 2147483647) (hh0 : 1 ≤ h) (hh1 : h ≤ 2147483647)
    (hb0 : 1 ≤ out_bpp) (hb1 : out_bpp ≤ 8) (hrast : w * h * out_bpp ≤ 8589934592)
    (hp0 : 0 ≤ p) (hp1 : p ≤ 6)
    (hpx0 : 0 ≤ px) (hpx1 : px < png_geom_a7_pass_w_typed w p)
    (hpy0 : 0 ≤ py) (hpy1 : py < png_geom_a7_pass_h_typed h p) :
    let x := png_geom_a7_x0_typed p + px * png_geom_a7_dx_typed p
    let y := png_geom_a7_y0_typed p + py * png_geom_a7_dy_typed p
    let off := png_geom_a7_scatter_offset_typed w out_bpp p px py
    off = (y * w + x) * out_bpp ∧ 0 ≤ off ∧ off + out_bpp ≤ w * h * out_bpp := by
  have hx := a7_dst_x_eq w p px hw0 hw1 hp0 hp1 hpx0 hpx1
  have hy := a7_dst_y_eq h p py hh0 hh1 hp0 hp1 hpy0 hpy1
  have hb := scatter_linear_bounds w h out_bpp _ _ hw0 hh0 hb0 hb1 hrast hx.2.1 hx.2.2 hy.2.1 hy.2.2
  have hoff : png_geom_a7_scatter_offset_typed w out_bpp p px py =
      ((png_geom_a7_y0_typed p + py * png_geom_a7_dy_typed p) * w +
        (png_geom_a7_x0_typed p + px * png_geom_a7_dx_typed p)) * out_bpp := by
    unfold png_geom_a7_scatter_offset_typed
    rw [hx.1, hy.1]
    rw [mul_id _ w (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    rw [add_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    exact mul_id _ out_bpp (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  exact ⟨hoff, hoff ▸ hb.2.2.1, hoff ▸ hb.2.2.2.1⟩

/-- P2 strided scatter step equivalence: advancing from `a7-pass-row-start` by `px * a7-pixel-step`
equals `a7-scatter-offset` with no intermediate wrap. -/
theorem p2_adam7_row_step_eq (w h out_bpp p px py : Int)
    (hw0 : 1 ≤ w) (hw1 : w ≤ 2147483647) (hh0 : 1 ≤ h) (hh1 : h ≤ 2147483647)
    (hb0 : 1 ≤ out_bpp) (hb1 : out_bpp ≤ 8) (hrast : w * h * out_bpp ≤ 8589934592)
    (hp0 : 0 ≤ p) (hp1 : p ≤ 6)
    (hpx0 : 0 ≤ px) (hpx1 : px < png_geom_a7_pass_w_typed w p)
    (hpy0 : 0 ≤ py) (hpy1 : py < png_geom_a7_pass_h_typed h p) :
    png_geom_a7_pass_row_start_typed w out_bpp p py +
      px * png_geom_a7_pixel_step_typed out_bpp p =
      png_geom_a7_scatter_offset_typed w out_bpp p px py := by
  have hpw0 : 0 < png_geom_a7_pass_w_typed w p := by omega
  have h0 := p2_adam7_scatter_bounds w h out_bpp p 0 py hw0 hw1 hh0 hh1 hb0 hb1 hrast hp0 hp1 (by decide) hpw0 hpy0 hpy1
  have hx := p2_adam7_scatter_bounds w h out_bpp p px py hw0 hw1 hh0 hh1 hb0 hb1 hrast hp0 hp1 hpx0 hpx1 hpy0 hpy1
  have hdx_b : 1 ≤ png_geom_a7_dx_typed p ∧ png_geom_a7_dx_typed p ≤ 8 := by
    rcases pass_cases p hp0 hp1 with rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  have hprod0 : 0 ≤ png_geom_a7_dx_typed p * out_bpp := Int.mul_nonneg (by omega) (by omega)
  have hprod1 : png_geom_a7_dx_typed p * out_bpp ≤ 8 * 8 :=
    Int.mul_le_mul hdx_b.2 hb1 (by omega) (by omega)
  have hstep : png_geom_a7_pixel_step_typed out_bpp p = png_geom_a7_dx_typed p * out_bpp := by
    unfold png_geom_a7_pixel_step_typed
    exact mul_id _ out_bpp (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  unfold png_geom_a7_pass_row_start_typed
  rw [h0.1, hx.1, hstep]
  have hzero : (0 : Int) * png_geom_a7_dx_typed p = 0 := Int.zero_mul _
  rw [hzero, Int.add_zero]
  simp only [Int.add_mul, Int.mul_assoc]
  omega

/-- P2 scatter injectivity: distinct valid Adam7 pass pixels map to disjoint `out_bpp`-byte intervals. -/
theorem p2_adam7_scatter_injective (w h out_bpp p1 px1 py1 p2 px2 py2 : Int)
    (hw0 : 1 ≤ w) (hw1 : w ≤ 2147483647) (hh0 : 1 ≤ h) (hh1 : h ≤ 2147483647)
    (hb0 : 1 ≤ out_bpp) (hb1 : out_bpp ≤ 8) (hrast : w * h * out_bpp ≤ 8589934592)
    (hp10 : 0 ≤ p1) (hp11 : p1 ≤ 6) (hpx10 : 0 ≤ px1) (hpx11 : px1 < png_geom_a7_pass_w_typed w p1)
    (hpy10 : 0 ≤ py1) (hpy11 : py1 < png_geom_a7_pass_h_typed h p1)
    (hp20 : 0 ≤ p2) (hp21 : p2 ≤ 6) (hpx20 : 0 ≤ px2) (hpx21 : px2 < png_geom_a7_pass_w_typed w p2)
    (hpy20 : 0 ≤ py2) (hpy21 : py2 < png_geom_a7_pass_h_typed h p2)
    (hne : p1 ≠ p2 ∨ px1 ≠ px2 ∨ py1 ≠ py2) :
    png_geom_a7_scatter_offset_typed w out_bpp p1 px1 py1 + out_bpp ≤
      png_geom_a7_scatter_offset_typed w out_bpp p2 px2 py2 ∨
    png_geom_a7_scatter_offset_typed w out_bpp p2 px2 py2 + out_bpp ≤
      png_geom_a7_scatter_offset_typed w out_bpp p1 px1 py1 := by
  have hx1 := a7_dst_x_eq w p1 px1 hw0 hw1 hp10 hp11 hpx10 hpx11
  have hy1 := a7_dst_y_eq h p1 py1 hh0 hh1 hp10 hp11 hpy10 hpy11
  have hx2 := a7_dst_x_eq w p2 px2 hw0 hw1 hp20 hp21 hpx20 hpx21
  have hy2 := a7_dst_y_eq h p2 py2 hh0 hh1 hp20 hp21 hpy20 hpy21
  have hs1 := p2_adam7_scatter_bounds w h out_bpp p1 px1 py1 hw0 hw1 hh0 hh1 hb0 hb1 hrast hp10 hp11 hpx10 hpx11 hpy10 hpy11
  have hs2 := p2_adam7_scatter_bounds w h out_bpp p2 px2 py2 hw0 hw1 hh0 hh1 hb0 hb1 hrast hp20 hp21 hpx20 hpx21 hpy20 hpy21
  let x1 := png_geom_a7_x0_typed p1 + px1 * png_geom_a7_dx_typed p1
  let y1 := png_geom_a7_y0_typed p1 + py1 * png_geom_a7_dy_typed p1
  let x2 := png_geom_a7_x0_typed p2 + px2 * png_geom_a7_dx_typed p2
  let y2 := png_geom_a7_y0_typed p2 + py2 * png_geom_a7_dy_typed p2
  have hxy_ne : x1 ≠ x2 ∨ y1 ≠ y2 := by
    by_cases hsame : x1 = x2 ∧ y1 = y2
    · exfalso
      have huniq := (p2_adam7_pixel_unique_pass w h x1 y1 hw0 hw1 hh0 hh1 hx1.2.1 hx1.2.2 hy1.2.1 hy1.2.2).2
      have h1 := huniq p1 px1 py1 hp10 hp11 hpx10 hpx11 hpy10 hpy11 hx1.1 hy1.1
      have h2 := huniq p2 px2 py2 hp20 hp21 hpx20 hpx21 hpy20 hpy21 (hx2.1.trans hsame.1.symm) (hy2.1.trans hsame.2.symm)
      omega
    · omega
  have hidx_ne : y1 * w + x1 ≠ y2 * w + x2 := by
    intro heq
    by_cases hy_eq : y1 = y2
    · rw [hy_eq] at heq hxy_ne; omega
    · by_cases hlt : y1 < y2
      · have hmul : (y1 + 1) * w ≤ y2 * w := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
        have hadd : (y1 + 1) * w = y1 * w + w := by rw [Int.add_mul, Int.one_mul]
        have hx1b := hx1.2.2; have hx2b := hx2.2.1
        omega
      · have hmul : (y2 + 1) * w ≤ y1 * w := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
        have hadd : (y2 + 1) * w = y2 * w + w := by rw [Int.add_mul, Int.one_mul]
        have hx2b := hx2.2.2; have hx1b := hx1.2.1
        omega
  rw [hs1.1, hs2.1]
  change (y1 * w + x1) * out_bpp + out_bpp ≤ (y2 * w + x2) * out_bpp ∨
         (y2 * w + x2) * out_bpp + out_bpp ≤ (y1 * w + x1) * out_bpp
  by_cases hlt : y1 * w + x1 < y2 * w + x2
  · left
    have hmul : (y1 * w + x1 + 1) * out_bpp ≤ (y2 * w + x2) * out_bpp :=
      Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
    have hadd : (y1 * w + x1 + 1) * out_bpp = (y1 * w + x1) * out_bpp + out_bpp := by
      rw [Int.add_mul, Int.one_mul]
    omega
  · right
    have hmul : (y2 * w + x2 + 1) * out_bpp ≤ (y1 * w + x1) * out_bpp :=
      Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
    have hadd : (y2 * w + x2 + 1) * out_bpp = (y2 * w + x2) * out_bpp + out_bpp := by
      rw [Int.add_mul, Int.one_mul]
    omega

-- ===========================================================================
-- P3: Branchless Paeth Predictor Equivalence to ISO/IEC 15948
-- ===========================================================================

/-- ISO/IEC 15948 Section 9.4 Paeth predictor specification. -/
def paethSpec (a b c : Int) : Int :=
  let p := a + b - c
  let pa := Int.natAbs (p - a)
  let pb := Int.natAbs (p - b)
  let pc := Int.natAbs (p - c)
  if pa ≤ pb ∧ pa ≤ pc then a
  else if pb ≤ pc then b
  else c

private theorem paeth_to_branches (a b c : Int)
    (ha0 : 0 ≤ a) (ha1 : a ≤ 255) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) (hc0 : 0 ≤ c) (hc1 : c ≤ 255) :
    png_geom_paeth_typed a b c =
      let lo := if a < b then a else b
      let hi := if a < b then b else a
      let t3 := 3 * c - (a + b)
      if t3 ≤ lo then hi else if t3 ≥ hi then lo else c := by
  unfold png_geom_paeth_typed
  dsimp only
  rw [sub_id a b (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  rw [shr60_eq (a - b) (by omega) (by omega)]
  have hdm : aFxAndInt (a - b) (if a - b < 0 then -1 else 0) = if a < b then a - b else 0 := by
    by_cases h : a < b
    · have h' : a - b < 0 := by omega
      simp only [h', h, ite_true]
      exact and_neg1 (a - b) (by omega) (by omega)
    · have h' : ¬ (a - b < 0) := by omega
      simp only [h', h, ite_false]
      exact and_zero (a - b)
  rw [hdm]
  have hlo : aFxAddInt b (if a < b then a - b else 0) = if a < b then a else b := by
    by_cases h : a < b
    · simp only [h, ite_true]
      rw [add_id b (a - b) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
      omega
    · simp only [h, ite_false]
      rw [add_id b 0 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
      omega
  have hhi : aFxSubInt a (if a < b then a - b else 0) = if a < b then b else a := by
    by_cases h : a < b
    · simp only [h, ite_true]
      rw [sub_id a (a - b) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
      omega
    · simp only [h, ite_false]
      rw [sub_id a 0 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
      omega
  rw [hlo, hhi]
  let lo := if a < b then a else b
  let hi := if a < b then b else a
  have hlo_b : 0 ≤ lo ∧ lo ≤ 255 := by dsimp [lo]; split <;> omega
  have hhi_b : 0 ≤ hi ∧ hi ≤ 255 := by dsimp [hi]; split <;> omega
  change (let t3 := aFxSubInt (aFxMulInt c 3) (aFxAddInt a b)
          let mlo := aFxShrInt (aFxSubInt (aFxSubInt t3 lo) 1) 60
          let mhi := aFxShrInt (aFxSubInt (aFxSubInt hi t3) 1) 60
          let r1 := aFxAddInt c (aFxAndInt (aFxSubInt lo c) mhi)
          aFxAddInt r1 (aFxAndInt (aFxSubInt hi r1) mlo)) =
         (if 3 * c - (a + b) ≤ lo then hi else if 3 * c - (a + b) ≥ hi then lo else c)
  rw [mul_id c 3 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
  rw [add_id a b (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  rw [sub_id (c * 3) (a + b) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  have ht3_eq : c * 3 - (a + b) = 3 * c - (a + b) := by omega
  rw [ht3_eq]
  let t3 := 3 * c - (a + b)
  change aFxAddInt (aFxAddInt c (aFxAndInt (aFxSubInt lo c) (aFxShrInt (aFxSubInt (aFxSubInt hi t3) 1) 60)))
           (aFxAndInt (aFxSubInt hi (aFxAddInt c (aFxAndInt (aFxSubInt lo c) (aFxShrInt (aFxSubInt (aFxSubInt hi t3) 1) 60))))
             (aFxShrInt (aFxSubInt (aFxSubInt t3 lo) 1) 60)) =
         (if t3 ≤ lo then hi else if t3 ≥ hi then lo else c)
  rw [sub_id t3 lo (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  rw [sub_id (t3 - lo) 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
  rw [shr60_eq (t3 - lo - 1) (by omega) (by omega)]
  rw [sub_id hi t3 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  rw [sub_id (hi - t3) 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
  rw [shr60_eq (hi - t3 - 1) (by omega) (by omega)]
  rw [sub_id lo c (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  have hr1 : aFxAddInt c (aFxAndInt (lo - c) (if hi - t3 - 1 < 0 then -1 else 0)) =
      if t3 ≥ hi then lo else c := by
    by_cases h : t3 ≥ hi
    · have h' : hi - t3 - 1 < 0 := by omega
      simp only [h', h, ite_true]
      rw [and_neg1 (lo - c) (by omega) (by omega),
          add_id c (lo - c) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
      omega
    · have h' : ¬ (hi - t3 - 1 < 0) := by omega
      simp only [h', h, ite_false]
      rw [and_zero, add_id c 0 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
      omega
  rw [hr1]
  let r1 := if t3 ≥ hi then lo else c
  have hr1_b : 0 ≤ r1 ∧ r1 ≤ 255 := by dsimp [r1]; split <;> omega
  change aFxAddInt r1 (aFxAndInt (aFxSubInt hi r1) (if t3 - lo - 1 < 0 then -1 else 0)) =
         (if t3 ≤ lo then hi else r1)
  rw [sub_id hi r1 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  by_cases h : t3 ≤ lo
  · have h' : t3 - lo - 1 < 0 := by omega
    simp only [h', h, ite_true]
    rw [and_neg1 (hi - r1) (by omega) (by omega),
        add_id r1 (hi - r1) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    omega
  · have h' : ¬ (t3 - lo - 1 < 0) := by omega
    simp only [h', h, ite_false]
    rw [and_zero, add_id r1 0 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
    omega

/-- P3 Paeth predictor equivalence: for every `a`, `b`, `c` in `0..255`, the extracted branchless
compare-and-select `paeth` equals the ISO/IEC 15948 Paeth specification. -/
theorem p3_paeth_eq_spec (a b c : Int)
    (ha0 : 0 ≤ a) (ha1 : a ≤ 255) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) (hc0 : 0 ≤ c) (hc1 : c ≤ 255) :
    png_geom_paeth_typed a b c = paethSpec a b c := by
  rw [paeth_to_branches a b c ha0 ha1 hb0 hb1 hc0 hc1]
  unfold paethSpec
  dsimp only
  by_cases hab : a < b <;>
    simp only [hab, ite_true, ite_false] <;>
    (by_cases h1 : 3 * c - (a + b) ≤ a <;> by_cases h2 : 3 * c - (a + b) ≤ b <;>
     by_cases h3 : 3 * c - (a + b) ≥ a <;> by_cases h4 : 3 * c - (a + b) ≥ b <;>
     simp only [h1, h2, h3, h4, ite_true, ite_false] <;>
     (try split) <;> (try split) <;> omega)

/-- P3 output range: for every `a`, `b`, `c` in `0..255`, `paeth` stays in `0..255`. -/
theorem p3_paeth_in_u8 (a b c : Int)
    (ha0 : 0 ≤ a) (ha1 : a ≤ 255) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) (hc0 : 0 ≤ c) (hc1 : c ≤ 255) :
    0 ≤ png_geom_paeth_typed a b c ∧ png_geom_paeth_typed a b c ≤ 255 := by
  rw [p3_paeth_eq_spec a b c ha0 ha1 hb0 hb1 hc0 hc1]
  unfold paethSpec
  dsimp only
  split
  · omega
  · split <;> omega

/-- P3 row-0 identity: with `b = c = 0`, Paeth reduces identically to Sub (`a`). -/
theorem p3_paeth_row0_sub (a : Int) (ha0 : 0 ≤ a) (ha1 : a ≤ 255) :
    png_geom_paeth_typed a 0 0 = a := by
  rw [p3_paeth_eq_spec a 0 0 ha0 ha1 (by decide) (by decide) (by decide) (by decide)]
  unfold paethSpec
  dsimp only
  split
  · rfl
  · omega

/-- P3 column-0 identity: with `a = c = 0`, Paeth reduces identically to Up (`b`). -/
theorem p3_paeth_col0_up (b : Int) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    png_geom_paeth_typed 0 b 0 = b := by
  rw [p3_paeth_eq_spec 0 b 0 (by decide) (by decide) hb0 hb1 (by decide) (by decide)]
  unfold paethSpec
  dsimp only
  split
  · omega
  · split
    · rfl
    · omega

-- ===========================================================================
-- Axiom audits (100% of public theorems; Init-only, 0 sorry, 0 custom axioms)
-- ===========================================================================

#print axioms p1_valid_ct_bd_iff
#print axioms p1_plain
#print axioms p1_adam7
#print axioms p1_invalid_pair
#print axioms p1_dims_out_of_range
#print axioms p1_interlace_other
#print axioms p1_regression_edges
#print axioms p2_adam7_coords_in_bounds
#print axioms p2_adam7_pixel_unique_pass
#print axioms p2_adam7_scatter_bounds
#print axioms p2_adam7_row_step_eq
#print axioms p2_adam7_scatter_injective
#print axioms p3_paeth_eq_spec
#print axioms p3_paeth_in_u8
#print axioms p3_paeth_row0_sub
#print axioms p3_paeth_col0_up

end MediaProofs
