-- @alien-proof: extracted
import MediaExtracted

/-
  Formal safety and correctness proofs directly over shipped mobile-media geometry
  and predictor code extracted by `alien-lean` from `lib/png_geom.aln`,
  `lib/media_geom.aln`, `lib/jpeg_enc_geom.aln`, `lib/media_exif_geom.aln`,
  `lib/webp_vp8_enc_geom.aln`, `lib/webp_anim_enc_geom.aln`, `lib/media_meta_geom.aln`,
  `lib/media_tile_geom.aln`, `lib/jpeg_thumb_geom.aln`, `lib/gif_geom.aln`, and
  `lib/bmp_geom.aln` (obligations P1-P23):
    - P1: PNG filtered scanline byte count (`png-expected-bytes`, plain + Adam7 + error cases)
    - P2: Adam7 pass partition, coordinate round-trip, contiguous scatter bounds,
          strided row-step equivalence, and disjoint pixel-span injectivity
    - P3: Branchless compare-and-select Paeth predictor equivalence to ISO/IEC 15948
    - P4: Packed raster (`check-dims-code`/`check-dims-bytes`) and planar frame (`check-frame-dims`) bounds
    - P5: Bilinear and exact-overlap area resampling taps, weights, overlap sums, and accumulators
    - P6: Frame plane byte-span bounds and interval disjointness
    - P7: Alien Q14 reference YUV -> RGB (BT.601/BT.709 x limited/full) within 1 of exact clamped rational ITU specs
    - P8: 3D tetrahedral LUT positions, weights, identity exactness, unclipped affine bound, and premultiply
    - P9-P11: WebP VP8 macroblock dims, partition end bounds, and ANMF canvas rectangle bounds
    - P12-P14: JPEG MCU geometry, scan spec, AC step bounds, and encoder DQT/DHT Kraft bounds
    - P15: EXIF TIFF IFD0 slice/header/entry bounds and D4 dihedral orientation bijection
    - P16: VP8 lossy WebP encoder dimensions, quality-to-qindex curve, bool-coder step range, and final RIFF caps
    - P17-P19: Animated WebP encoder, metadata chunks, and tiled/ROI streaming bounds
    - P20-P21: Scaled JPEG IDCT thumbnails and progressive/VP8/VP8L tiled working-memory caps
    - P22: GIF87a/GIF89a palette size, screen/rect containment, RGBA pixel/clear offsets, LZW width bounds,
           four-pass interlace partition/bijection, and GCE disposal bounds
    - P23: BMP signed-32 height/INT32_MIN rejection, row-index bijection, 4-byte padded stride, pixel span,
           DIB/encoding support, O(1) bitfield mask ctz/contiguity/scaling, and RLE4/RLE8 run/delta bounds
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
-- Private Init-only arithmetic helpers for P4-P8
-- ===========================================================================

private theorem wrap_bounds (x : Int) :
    -1152921504606846976 ≤ aFxWrap x ∧ aFxWrap x < 1152921504606846976 := by
  unfold aFxWrap aFxHalf aFxModVal
  dsimp only
  have hm0 : 0 ≤ x.emod 2305843009213693952 := Int.emod_nonneg x (by decide)
  have hm1 : x.emod 2305843009213693952 < 2305843009213693952 := Int.emod_lt_of_pos x (by decide)
  split <;> omega

private theorem mul_le_prod {a b A B : Int} (ha0 : 0 ≤ a) (ha1 : a ≤ A)
    (hb0 : 0 ≤ b) (hb1 : b ≤ B) : a * b ≤ A * B := by
  have h1 : a * b ≤ A * b := Int.mul_le_mul_of_nonneg_right ha1 hb0
  have h2 : A * b ≤ A * B := Int.mul_le_mul_of_nonneg_left hb1 (by omega)
  omega

private theorem mul_le_cancel_pos {a b d : Int} (hd : 0 < d) (h : d * a ≤ d * b) : a ≤ b := by
  by_cases hle : a ≤ b
  · exact hle
  · have hlt : b < a := by omega
    have hmul : d * b < d * a := Int.mul_lt_mul_of_pos_left hlt hd
    omega

private theorem mul_lt_cancel_pos {a b d : Int} (hd : 0 < d) (h : d * a < d * b) : a < b := by
  by_cases hlt : a < b
  · exact hlt
  · have hle : b ≤ a := by omega
    have hmul : d * b ≤ d * a := Int.mul_le_mul_of_nonneg_left hle (by omega)
    omega

private theorem div_id (a b : Int) (ha0 : 0 ≤ a) (ha1 : a < 1152921504606846976)
    (hb0 : 1 ≤ b) (hb1 : b < 1152921504606846976) :
    aFxDivInt a b = a / b := by
  unfold aFxDivInt
  rw [wrap_id b (by omega) hb1, wrap_id a (by omega) ha1]
  have hne : (b == 0) = false := by
    cases h : (b == 0)
    · rfl
    · simp only [beq_iff_eq] at h; omega
  simp only [hne, Bool.false_eq_true, ite_false]
  rw [Int.fdiv_eq_ediv_of_nonneg a (by omega)]
  have q0 : 0 ≤ a / b := Int.ediv_nonneg ha0 (by omega)
  have q1 : a / b ≤ a := Int.ediv_le_self b ha0
  exact wrap_id (a / b) (by omega) (by omega)

private theorem shr_signed_id (x k d : Int) (h0 : -1152921504606846976 ≤ x)
    (h1 : x < 1152921504606846976) (hk0 : 0 ≤ k) (hk1 : k < 64)
    (hd : (2 : Int) ^ k.toNat = d) (hd0 : 1 ≤ d) :
    aFxShrInt x k = x / d := by
  unfold aFxShrInt
  rw [wrap_id k (by omega) (by omega), wrap_id x h0 h1]
  have e : Int.emod k 64 = k := Int.emod_eq_of_lt hk0 hk1
  rw [e]
  dsimp only
  rw [hd, Int.fdiv_eq_ediv_of_nonneg x (by omega)]
  have hmul := Int.mul_ediv_add_emod x d
  have hm0 : 0 ≤ x % d := Int.emod_nonneg x (by omega)
  have hm1 : x % d < d := Int.emod_lt_of_pos x (by omega)
  have hlo1 : d * (-1152921504606846976) ≤ d * (x / d) := by
    have hdiff : (-1152921504606846975 : Int) * (d - 1) ≤ 0 :=
      Int.mul_nonpos_of_nonpos_of_nonneg (by decide) (by omega)
    have hexp : (-1152921504606846975 : Int) * (d - 1) = (-1152921504606846976) * d + d - ((-1152921504606846976) * 1 + 1) := by
      rw [Int.mul_sub]; omega
    have hcomm : d * (-1152921504606846976) = (-1152921504606846976) * d := Int.mul_comm _ _
    omega
  have hhi1 : d * (x / d) < d * 1152921504606846976 := by
    have h1' : (1152921504606846976 : Int) * 1 ≤ 1152921504606846976 * d :=
      Int.mul_le_mul_of_nonneg_left hd0 (by decide)
    have hcomm : d * 1152921504606846976 = 1152921504606846976 * d := Int.mul_comm _ _
    omega
  have hlo : -1152921504606846976 ≤ x / d := mul_le_cancel_pos (by omega) hlo1
  have hhi : x / d < 1152921504606846976 := mul_lt_cancel_pos (by omega) hhi1
  exact wrap_id (x / d) hlo hhi

private theorem shl8_id (a : Int) (ha0 : 0 ≤ a) (ha1 : a < 4503599627370496) :
    aFxShlInt a 8 = a * 256 := by
  unfold aFxShlInt
  rw [wrap_c 8]
  have es : (Int.emod 8 64).toNat = 8 := by decide
  rw [es]
  dsimp only
  have hm : Int.emod a aFxModVal = a := Int.emod_eq_of_lt ha0 (by unfold aFxModVal; omega)
  rw [hm]
  have hsh : Int.ofNat (a.toNat <<< 8) = a * 256 := by
    rw [Nat.shiftLeft_eq]
    have h28 : (2 ^ 8 : Nat) = 256 := by decide
    rw [h28]
    have hmul : Int.ofNat (a.toNat * 256) = Int.ofNat a.toNat * Int.ofNat 256 := rfl
    have htn : Int.ofNat a.toNat = a := Int.toNat_of_nonneg ha0
    rw [hmul, htn]; rfl
  rw [hsh]
  exact wrap_id (a * 256) (by omega) (by omega)

private theorem min2_eq (a b : Int) (ha1 : -1152921504606846976 ≤ a) (ha2 : a < 1152921504606846976)
    (hb1 : -1152921504606846976 ≤ b) (hb2 : b < 1152921504606846976) :
    media_geom_min2_typed a b = if a < b then a else b := by
  unfold media_geom_min2_typed
  rw [wrap_id a ha1 ha2, wrap_id b hb1 hb2]
  by_cases h : a < b <;> simp only [h, dite_true, dite_false, ite_true, ite_false]

private theorem max2_eq (a b : Int) (ha1 : -1152921504606846976 ≤ a) (ha2 : a < 1152921504606846976)
    (hb1 : -1152921504606846976 ≤ b) (hb2 : b < 1152921504606846976) :
    media_geom_max2_typed a b = if a > b then a else b := by
  unfold media_geom_max2_typed
  rw [wrap_id a ha1 ha2, wrap_id b hb1 hb2]
  by_cases h : a > b <;> simp only [h, dite_true, dite_false, ite_true, ite_false]

private theorem clamp_u8_eq (x : Int) (h1 : -1152921504606846976 ≤ x) (h2 : x < 1152921504606846976) :
    media_geom_clamp_u8_typed x = if x < 0 then 0 else if x > 255 then 255 else x := by
  unfold media_geom_clamp_u8_typed
  rw [wrap_id x h1 h2, wrap_c 0, wrap_c 255]
  by_cases hlt : x < 0
  · simp only [hlt, dite_true, ite_true]
  · simp only [hlt, dite_false, ite_false]
    by_cases hgt : x > 255 <;> simp only [hgt, dite_true, dite_false, ite_true, ite_false]

-- ===========================================================================
-- P4: Packed raster and planar frame dimension guards
-- ===========================================================================

/-- P4 packed raster dimension check: `check-dims-code >= 0` iff all dimension, channel, depth,
pixel, and byte constraints hold (against caps clamped to hard ceilings), and on acceptance it
equals `w * h * (ch * (depth / 8))` with zero 61-bit wrap. -/
theorem p4_check_dims_code_ok_iff (w h ch depth max_w max_h max_px max_bytes : Int)
    (hw1 : -1152921504606846976 ≤ w) (hw2 : w < 1152921504606846976)
    (hh1 : -1152921504606846976 ≤ h) (hh2 : h < 1152921504606846976)
    (hc1 : -1152921504606846976 ≤ ch) (hc2 : ch < 1152921504606846976)
    (hd1 : -1152921504606846976 ≤ depth) (hd2 : depth < 1152921504606846976)
    (hmw1 : -1152921504606846976 ≤ max_w) (hmw2 : max_w < 1152921504606846976)
    (hmh1 : -1152921504606846976 ≤ max_h) (hmh2 : max_h < 1152921504606846976)
    (hmp1 : -1152921504606846976 ≤ max_px) (hmp2 : max_px < 1152921504606846976)
    (hmb1 : -1152921504606846976 ≤ max_bytes) (hmb2 : max_bytes < 1152921504606846976) :
    let cw := if max_w < 1048576 then max_w else 1048576
    let chl := if max_h < 1048576 then max_h else 1048576
    let cpx := if max_px < 1073741824 then max_px else 1073741824
    let cb := if max_bytes < 8589934592 then max_bytes else 8589934592
    let ok := 1 ≤ w ∧ w ≤ cw ∧ 1 ≤ h ∧ h ≤ chl ∧ 1 ≤ ch ∧ ch ≤ 4 ∧
      (depth = 8 ∨ depth = 16) ∧ w * h ≤ cpx ∧ w * h * (ch * (depth / 8)) ≤ cb
    (media_geom_check_dims_code_typed w h ch depth max_w max_h max_px max_bytes ≥ 0 ↔ ok) ∧
    (ok → media_geom_check_dims_code_typed w h ch depth max_w max_h max_px max_bytes =
      w * h * (ch * (depth / 8))) := by
  dsimp only
  unfold media_geom_check_dims_code_typed
  simp only [media_geom_max_dim_cap_typed, media_geom_max_px_cap_typed, media_geom_max_byte_cap_typed,
    min2_eq max_w 1048576 hmw1 hmw2 (by decide) (by decide),
    min2_eq max_h 1048576 hmh1 hmh2 (by decide) (by decide),
    min2_eq max_px 1073741824 hmp1 hmp2 (by decide) (by decide),
    min2_eq max_bytes 8589934592 hmb1 hmb2 (by decide) (by decide)]
  have hcw1 : -1152921504606846976 ≤ (if max_w < 1048576 then max_w else 1048576) := by split <;> omega
  have hcw2 : (if max_w < 1048576 then max_w else 1048576) ≤ 1048576 := by split <;> omega
  have hchl1 : -1152921504606846976 ≤ (if max_h < 1048576 then max_h else 1048576) := by split <;> omega
  have hchl2 : (if max_h < 1048576 then max_h else 1048576) ≤ 1048576 := by split <;> omega
  have hcpx1 : -1152921504606846976 ≤ (if max_px < 1073741824 then max_px else 1073741824) := by split <;> omega
  have hcpx2 : (if max_px < 1073741824 then max_px else 1073741824) ≤ 1073741824 := by split <;> omega
  have hcb1 : -1152921504606846976 ≤ (if max_bytes < 8589934592 then max_bytes else 8589934592) := by split <;> omega
  have hcb2 : (if max_bytes < 8589934592 then max_bytes else 8589934592) ≤ 8589934592 := by split <;> omega
  revert hcw1 hcw2 hchl1 hchl2 hcpx1 hcpx2 hcb1 hcb2
  generalize (if max_w < 1048576 then max_w else 1048576) = cw'
  generalize (if max_h < 1048576 then max_h else 1048576) = chl'
  generalize (if max_px < 1073741824 then max_px else 1073741824) = cpx'
  generalize (if max_bytes < 8589934592 then max_bytes else 8589934592) = cb'
  intro hcw1 hcw2 hchl1 hchl2 hcpx1 hcpx2 hcb1 hcb2
  simp only [wrap_id w hw1 hw2, wrap_id h hh1 hh2, wrap_id ch hc1 hc2, wrap_id depth hd1 hd2,
      wrap_id cw' hcw1 (by omega), wrap_id chl' hchl1 (by omega),
      wrap_c 0, wrap_c 1, wrap_c 4, wrap_c 8, wrap_c 16]
  by_cases h1 : w ≤ 0 ∨ h ≤ 0
  · have hb : (decide (w ≤ 0) || decide (h ≤ 0)) = true := by
      rcases h1 with h1 | h1 <;> simp [h1]
    simp only [hb, dite_true]; constructor <;> omega
  · have hb : (decide (w ≤ 0) || decide (h ≤ 0)) = false := by
      have : ¬(w ≤ 0) ∧ ¬(h ≤ 0) := by omega
      simp [this.1, this.2]
    simp only [hb, Bool.false_eq_true, dite_false]
    by_cases h2 : ch < 1 ∨ ch > 4
    · have hb2 : (decide (ch < 1) || decide (ch > 4)) = true := by
        rcases h2 with h2 | h2 <;> simp [h2]
      simp only [hb2, dite_true]; constructor <;> omega
    · have hb2 : (decide (ch < 1) || decide (ch > 4)) = false := by
        have : ¬(ch < 1) ∧ ¬(ch > 4) := by omega
        simp [this.1, this.2]
      simp only [hb2, Bool.false_eq_true, dite_false]
      by_cases h3 : depth ≠ 8 ∧ depth ≠ 16
      · have hb3 : ((!decide (depth = 8)) && (!decide (depth = 16))) = true := by
          simp [h3.1, h3.2]
        simp only [hb3, dite_true]; constructor <;> omega
      · have hd816 : depth = 8 ∨ depth = 16 := by omega
        have hb3 : ((!decide (depth = 8)) && (!decide (depth = 16))) = false := by
          rcases hd816 with h8 | h16
          · simp [h8]
          · simp [h16]
        simp only [hb3, Bool.false_eq_true, dite_false]
        by_cases h4 : w > cw'
        · simp only [h4, dite_true]; constructor <;> omega
        · simp only [h4, dite_false]
          by_cases h5 : h > chl'
          · simp only [h5, dite_true]; constructor <;> omega
          · simp only [h5, dite_false]
            have hpx_lo : 1 ≤ w * h := by
              have := mul_le_prod (by decide : (0 : Int) ≤ 1) (by omega : 1 ≤ w) (by decide) (by omega : 1 ≤ h)
              omega
            have hpx_hi : w * h ≤ 1048576 * 1048576 :=
              mul_le_prod (by omega) (by omega) (by omega) (by omega)
            simp only [mul_id w h hw1 hw2 hh1 hh2 (by omega) (by omega),
                wrap_id (w * h) (by omega) (by omega), wrap_id cpx' hcpx1 (by omega)]
            by_cases h6 : w * h > cpx'
            · simp only [h6, dite_true]; constructor <;> omega
            · simp only [h6, dite_false]
              have hsh : aFxShrInt depth 3 = depth / 8 := shr3_id depth (by omega) (by omega)
              have hbpp_lo : 1 ≤ ch * (depth / 8) := by rcases hd816 with rfl | rfl <;> omega
              have hbpp_hi : ch * (depth / 8) ≤ 8 := by rcases hd816 with rfl | rfl <;> omega
              have htot_lo : 1 ≤ w * h * (ch * (depth / 8)) := by
                have := mul_le_prod (by decide : (0 : Int) ≤ 1) hpx_lo (by decide) hbpp_lo
                omega
              have htot_hi : w * h * (ch * (depth / 8)) ≤ 1073741824 * 8 :=
                mul_le_prod (by omega) (by omega) (by omega) hbpp_hi
              simp only [hsh,
                  mul_id ch (depth / 8) hc1 hc2 (by omega) (by omega) (by omega) (by omega),
                  mul_id (w * h) (ch * (depth / 8)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
                  wrap_id (w * h * (ch * (depth / 8))) (by omega) (by omega), wrap_id cb' hcb1 (by omega)]
              by_cases h7 : w * h * (ch * (depth / 8)) > cb'
              · simp only [h7, dite_true]; constructor <;> omega
              · simp only [h7, dite_false]
                constructor
                · constructor
                  · intro _; exact ⟨by omega, by omega, by omega, by omega, by omega, by omega, hd816, by omega, by omega⟩
                  · intro _; omega
                · intro _; trivial

/-- Independent 7-way ordered decision tree specifying `check-dims-code` exact error precedence (-1..-7). -/
def checkDimsSpec (w h ch depth max_w max_h max_px max_bytes : Int) : Int :=
  let cw := if max_w < 1048576 then max_w else 1048576
  let chl := if max_h < 1048576 then max_h else 1048576
  let cpx := if max_px < 1073741824 then max_px else 1073741824
  let cb := if max_bytes < 8589934592 then max_bytes else 8589934592
  if w ≤ 0 ∨ h ≤ 0 then -1
  else if ch < 1 ∨ ch > 4 then -2
  else if depth ≠ 8 ∧ depth ≠ 16 then -3
  else if w > cw then -4
  else if h > chl then -5
  else if w * h > cpx then -6
  else if w * h * (ch * (depth / 8)) > cb then -7
  else w * h * (ch * (depth / 8))

/-- P4 exact 7-way error precedence: `check-dims-code` equals the independent ordered decision tree
`checkDimsSpec` on every 61-bit input, freezing exact error codes `-1..-7` and accepted byte count. -/
theorem p4_check_dims_code_exact (w h ch depth max_w max_h max_px max_bytes : Int)
    (hw1 : -1152921504606846976 ≤ w) (hw2 : w < 1152921504606846976)
    (hh1 : -1152921504606846976 ≤ h) (hh2 : h < 1152921504606846976)
    (hc1 : -1152921504606846976 ≤ ch) (hc2 : ch < 1152921504606846976)
    (hd1 : -1152921504606846976 ≤ depth) (hd2 : depth < 1152921504606846976)
    (hmw1 : -1152921504606846976 ≤ max_w) (hmw2 : max_w < 1152921504606846976)
    (hmh1 : -1152921504606846976 ≤ max_h) (hmh2 : max_h < 1152921504606846976)
    (hmp1 : -1152921504606846976 ≤ max_px) (hmp2 : max_px < 1152921504606846976)
    (hmb1 : -1152921504606846976 ≤ max_bytes) (hmb2 : max_bytes < 1152921504606846976) :
    media_geom_check_dims_code_typed w h ch depth max_w max_h max_px max_bytes =
      checkDimsSpec w h ch depth max_w max_h max_px max_bytes := by
  unfold media_geom_check_dims_code_typed checkDimsSpec
  simp only [media_geom_max_dim_cap_typed, media_geom_max_px_cap_typed, media_geom_max_byte_cap_typed,
    min2_eq max_w 1048576 hmw1 hmw2 (by decide) (by decide),
    min2_eq max_h 1048576 hmh1 hmh2 (by decide) (by decide),
    min2_eq max_px 1073741824 hmp1 hmp2 (by decide) (by decide),
    min2_eq max_bytes 8589934592 hmb1 hmb2 (by decide) (by decide)]
  have hcw1 : -1152921504606846976 ≤ (if max_w < 1048576 then max_w else 1048576) := by split <;> omega
  have hcw2 : (if max_w < 1048576 then max_w else 1048576) ≤ 1048576 := by split <;> omega
  have hchl1 : -1152921504606846976 ≤ (if max_h < 1048576 then max_h else 1048576) := by split <;> omega
  have hchl2 : (if max_h < 1048576 then max_h else 1048576) ≤ 1048576 := by split <;> omega
  have hcpx1 : -1152921504606846976 ≤ (if max_px < 1073741824 then max_px else 1073741824) := by split <;> omega
  have hcpx2 : (if max_px < 1073741824 then max_px else 1073741824) ≤ 1073741824 := by split <;> omega
  have hcb1 : -1152921504606846976 ≤ (if max_bytes < 8589934592 then max_bytes else 8589934592) := by split <;> omega
  have hcb2 : (if max_bytes < 8589934592 then max_bytes else 8589934592) ≤ 8589934592 := by split <;> omega
  revert hcw1 hcw2 hchl1 hchl2 hcpx1 hcpx2 hcb1 hcb2
  generalize (if max_w < 1048576 then max_w else 1048576) = cw'
  generalize (if max_h < 1048576 then max_h else 1048576) = chl'
  generalize (if max_px < 1073741824 then max_px else 1073741824) = cpx'
  generalize (if max_bytes < 8589934592 then max_bytes else 8589934592) = cb'
  intro hcw1 hcw2 hchl1 hchl2 hcpx1 hcpx2 hcb1 hcb2
  simp only [wrap_id w hw1 hw2, wrap_id h hh1 hh2, wrap_id ch hc1 hc2, wrap_id depth hd1 hd2,
      wrap_id cw' hcw1 (by omega), wrap_id chl' hchl1 (by omega),
      wrap_c 0, wrap_c 1, wrap_c 4, wrap_c 8, wrap_c 16]
  by_cases h1 : w ≤ 0 ∨ h ≤ 0
  · have hb : (decide (w ≤ 0) || decide (h ≤ 0)) = true := by rcases h1 with h1 | h1 <;> simp [h1]
    simp only [h1, hb, dite_true, ite_true]
  · have hb : (decide (w ≤ 0) || decide (h ≤ 0)) = false := by
      have : ¬(w ≤ 0) ∧ ¬(h ≤ 0) := by omega
      simp [this.1, this.2]
    simp only [h1, hb, Bool.false_eq_true, dite_false, ite_false]
    by_cases h2 : ch < 1 ∨ ch > 4
    · have hb2 : (decide (ch < 1) || decide (ch > 4)) = true := by rcases h2 with h2 | h2 <;> simp [h2]
      simp only [h2, hb2, dite_true, ite_true]
    · have hb2 : (decide (ch < 1) || decide (ch > 4)) = false := by
        have : ¬(ch < 1) ∧ ¬(ch > 4) := by omega
        simp [this.1, this.2]
      simp only [h2, hb2, Bool.false_eq_true, dite_false, ite_false]
      by_cases h3 : depth ≠ 8 ∧ depth ≠ 16
      · have hb3 : ((!decide (depth = 8)) && (!decide (depth = 16))) = true := by simp [h3.1, h3.2]
        rw [hb3]; simp only [dite_true]; split
        · rfl
        · contradiction
      · have hd816 : depth = 8 ∨ depth = 16 := by omega
        have hb3 : ((!decide (depth = 8)) && (!decide (depth = 16))) = false := by
          rcases hd816 with h8 | h16
          · simp [h8]
          · simp [h16]
        rw [hb3]; simp only [Bool.false_eq_true, dite_false, h3, ite_false]
        by_cases h4 : w > cw'
        · simp only [h4, dite_true, ite_true]
        · simp only [h4, dite_false, ite_false]
          by_cases h5 : h > chl'
          · simp only [h5, dite_true, ite_true]
          · simp only [h5, dite_false, ite_false]
            have hpx_lo : 1 ≤ w * h := by
              have := mul_le_prod (by decide : (0 : Int) ≤ 1) (by omega : 1 ≤ w) (by decide) (by omega : 1 ≤ h)
              omega
            have hpx_hi : w * h ≤ 1048576 * 1048576 :=
              mul_le_prod (by omega) (by omega) (by omega) (by omega)
            simp only [mul_id w h hw1 hw2 hh1 hh2 (by omega) (by omega),
                wrap_id (w * h) (by omega) (by omega), wrap_id cpx' hcpx1 (by omega)]
            by_cases h6 : w * h > cpx'
            · simp only [h6, dite_true, ite_true]
            · simp only [h6, dite_false, ite_false]
              have hsh : aFxShrInt depth 3 = depth / 8 := shr3_id depth (by omega) (by omega)
              have hbpp_lo : 1 ≤ ch * (depth / 8) := by rcases hd816 with rfl | rfl <;> omega
              have hbpp_hi : ch * (depth / 8) ≤ 8 := by rcases hd816 with rfl | rfl <;> omega
              have htot_lo : 1 ≤ w * h * (ch * (depth / 8)) := by
                have := mul_le_prod (by decide : (0 : Int) ≤ 1) hpx_lo (by decide) hbpp_lo
                omega
              have htot_hi : w * h * (ch * (depth / 8)) ≤ 1073741824 * 8 :=
                mul_le_prod (by omega) (by omega) (by omega) hbpp_hi
              simp only [hsh,
                  mul_id ch (depth / 8) hc1 hc2 (by omega) (by omega) (by omega) (by omega),
                  mul_id (w * h) (ch * (depth / 8)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
                  wrap_id (w * h * (ch * (depth / 8))) (by omega) (by omega), wrap_id cb' hcb1 (by omega)]
              by_cases h7 : w * h * (ch * (depth / 8)) > cb' <;> simp only [h7, dite_true, dite_false, ite_true, ite_false]

/-- P4 `check-dims-bytes`: returns exact byte count `>= 0` when valid, or `-1` on any rejection. -/
theorem p4_check_dims_bytes_spec (w h ch depth max_w max_h max_px max_bytes : Int)
    (hw1 : -1152921504606846976 ≤ w) (hw2 : w < 1152921504606846976)
    (hh1 : -1152921504606846976 ≤ h) (hh2 : h < 1152921504606846976)
    (hc1 : -1152921504606846976 ≤ ch) (hc2 : ch < 1152921504606846976)
    (hd1 : -1152921504606846976 ≤ depth) (hd2 : depth < 1152921504606846976)
    (hmw1 : -1152921504606846976 ≤ max_w) (hmw2 : max_w < 1152921504606846976)
    (hmh1 : -1152921504606846976 ≤ max_h) (hmh2 : max_h < 1152921504606846976)
    (hmp1 : -1152921504606846976 ≤ max_px) (hmp2 : max_px < 1152921504606846976)
    (hmb1 : -1152921504606846976 ≤ max_bytes) (hmb2 : max_bytes < 1152921504606846976) :
    let rc := media_geom_check_dims_code_typed w h ch depth max_w max_h max_px max_bytes
    media_geom_check_dims_bytes_typed w h ch depth max_w max_h max_px max_bytes =
      if rc < 0 then -1 else rc := by
  dsimp only
  unfold media_geom_check_dims_bytes_typed
  dsimp only
  have hp := p4_check_dims_code_ok_iff w h ch depth max_w max_h max_px max_bytes
    hw1 hw2 hh1 hh2 hc1 hc2 hd1 hd2 hmw1 hmw2 hmh1 hmh2 hmp1 hmp2 hmb1 hmb2
  dsimp only at hp
  have hrc_b : -1152921504606846976 ≤ media_geom_check_dims_code_typed w h ch depth max_w max_h max_px max_bytes ∧
      media_geom_check_dims_code_typed w h ch depth max_w max_h max_px max_bytes < 1152921504606846976 := by
    by_cases hge : media_geom_check_dims_code_typed w h ch depth max_w max_h max_px max_bytes ≥ 0
    · have hok := hp.1.mp hge
      have heq := hp.2 hok
      have hcb : (if max_bytes < 8589934592 then max_bytes else 8589934592) ≤ 8589934592 := by split <;> omega
      omega
    · unfold media_geom_check_dims_code_typed
      dsimp only
      repeat (first | split | omega)
      · unfold aFxMulInt; exact wrap_bounds _
  rw [wrap_id _ hrc_b.1 hrc_b.2, wrap_c 0]
  by_cases hlt : media_geom_check_dims_code_typed w h ch depth max_w max_h max_px max_bytes < 0 <;>
    simp only [hlt, dite_true, dite_false, ite_true, ite_false]

/-- P4 planar frame dimension check: `check-frame-dims > 0` iff width, height, and pixel count
satisfy the clamped limits, and on acceptance it equals `w * h` with zero wrap. -/
theorem p4_check_frame_dims_ok_iff (w h max_w max_h max_px : Int)
    (hw1 : -1152921504606846976 ≤ w) (hw2 : w < 1152921504606846976)
    (hh1 : -1152921504606846976 ≤ h) (hh2 : h < 1152921504606846976)
    (hmw1 : -1152921504606846976 ≤ max_w) (hmw2 : max_w < 1152921504606846976)
    (hmh1 : -1152921504606846976 ≤ max_h) (hmh2 : max_h < 1152921504606846976)
    (hmp1 : -1152921504606846976 ≤ max_px) (hmp2 : max_px < 1152921504606846976) :
    let cw := if max_w < 1048576 then max_w else 1048576
    let chl := if max_h < 1048576 then max_h else 1048576
    let cpx := if max_px < 1073741824 then max_px else 1073741824
    let ok := 1 ≤ w ∧ w ≤ cw ∧ 1 ≤ h ∧ h ≤ chl ∧ w * h ≤ cpx
    (media_geom_check_frame_dims_typed w h max_w max_h max_px > 0 ↔ ok) ∧
    (ok → media_geom_check_frame_dims_typed w h max_w max_h max_px = w * h) := by
  dsimp only
  unfold media_geom_check_frame_dims_typed
  simp only [media_geom_max_dim_cap_typed, media_geom_max_px_cap_typed,
      min2_eq max_w 1048576 hmw1 hmw2 (by decide) (by decide),
      min2_eq max_h 1048576 hmh1 hmh2 (by decide) (by decide),
      min2_eq max_px 1073741824 hmp1 hmp2 (by decide) (by decide)]
  have hcw1 : -1152921504606846976 ≤ (if max_w < 1048576 then max_w else 1048576) := by split <;> omega
  have hcw2 : (if max_w < 1048576 then max_w else 1048576) ≤ 1048576 := by split <;> omega
  have hchl1 : -1152921504606846976 ≤ (if max_h < 1048576 then max_h else 1048576) := by split <;> omega
  have hchl2 : (if max_h < 1048576 then max_h else 1048576) ≤ 1048576 := by split <;> omega
  have hcpx1 : -1152921504606846976 ≤ (if max_px < 1073741824 then max_px else 1073741824) := by split <;> omega
  have hcpx2 : (if max_px < 1073741824 then max_px else 1073741824) ≤ 1073741824 := by split <;> omega
  revert hcw1 hcw2 hchl1 hchl2 hcpx1 hcpx2
  generalize (if max_w < 1048576 then max_w else 1048576) = cw'
  generalize (if max_h < 1048576 then max_h else 1048576) = chl'
  generalize (if max_px < 1073741824 then max_px else 1073741824) = cpx'
  intro hcw1 hcw2 hchl1 hchl2 hcpx1 hcpx2
  simp only [wrap_id w hw1 hw2, wrap_id h hh1 hh2, wrap_id cw' hcw1 (by omega),
      wrap_id chl' hchl1 (by omega), wrap_c 0]
  by_cases h1 : w ≤ 0 ∨ h ≤ 0
  · have hb : (decide (w ≤ 0) || decide (h ≤ 0)) = true := by rcases h1 with h1 | h1 <;> simp [h1]
    simp only [hb, dite_true]; constructor <;> omega
  · have hb : (decide (w ≤ 0) || decide (h ≤ 0)) = false := by
      have : ¬(w ≤ 0) ∧ ¬(h ≤ 0) := by omega
      simp [this.1, this.2]
    simp only [hb, Bool.false_eq_true, dite_false]
    by_cases h4 : w > cw'
    · simp only [h4, dite_true]; constructor <;> omega
    · simp only [h4, dite_false]
      by_cases h5 : h > chl'
      · simp only [h5, dite_true]; constructor <;> omega
      · simp only [h5, dite_false]
        have hpx_lo : 1 ≤ w * h := by
          have := mul_le_prod (by decide : (0 : Int) ≤ 1) (by omega : 1 ≤ w) (by decide) (by omega : 1 ≤ h)
          omega
        have hpx_hi : w * h ≤ 1048576 * 1048576 :=
          mul_le_prod (by omega) (by omega) (by omega) (by omega)
        simp only [mul_id w h hw1 hw2 hh1 hh2 (by omega) (by omega),
            wrap_id (w * h) (by omega) (by omega), wrap_id cpx' hcpx1 (by omega)]
        by_cases h6 : w * h > cpx'
        · simp only [h6, dite_true]; constructor <;> omega
        · simp only [h6, dite_false]
          constructor
          · constructor
            · intro _; exact ⟨by omega, by omega, by omega, by omega, by omega⟩
            · intro _; omega
          · intro _; trivial

-- ===========================================================================
-- P6: Frame plane byte-span bounds and interval disjointness
-- ===========================================================================

/-- P6 plane row bounds: for any plane accepted by `plane-in-bounds?` and any row `0 <= r < rows`,
`[plane-row-offset(offset, row_stride, r), + row_span)` satisfies `0 <= start` and `end <= buf_len`
with zero 61-bit fixnum wrap. -/
theorem p6_plane_row_in_bounds (buf_len offset rows row_stride row_span max_bytes r : Int)
    (hb1 : -1152921504606846976 ≤ buf_len) (hb2 : buf_len < 1152921504606846976)
    (ho1 : -1152921504606846976 ≤ offset) (ho2 : offset < 1152921504606846976)
    (hr1 : -1152921504606846976 ≤ rows) (hr2 : rows < 1152921504606846976)
    (hs1 : -1152921504606846976 ≤ row_stride) (hs2 : row_stride < 1152921504606846976)
    (hp1 : -1152921504606846976 ≤ row_span) (hp2 : row_span < 1152921504606846976)
    (hm1 : -1152921504606846976 ≤ max_bytes) (hm2 : max_bytes < 1152921504606846976)
    (hacc : media_geom_plane_in_bounds_p_typed buf_len offset rows row_stride row_span max_bytes = true)
    (hri0 : 0 ≤ r) (hri1 : r < rows) :
    let start := media_geom_plane_row_offset_typed offset row_stride r
    start = offset + r * row_stride ∧ 0 ≤ start ∧ start + row_span ≤ buf_len := by
  dsimp only
  unfold media_geom_plane_in_bounds_p_typed at hacc
  simp only [media_geom_max_dim_cap_typed, media_geom_max_byte_cap_typed,
      min2_eq max_bytes 8589934592 hm1 hm2 (by decide) (by decide)] at hacc
  have hcb1 : -1152921504606846976 ≤ (if max_bytes < 8589934592 then max_bytes else 8589934592) := by split <;> omega
  have hcb2 : (if max_bytes < 8589934592 then max_bytes else 8589934592) ≤ 8589934592 := by split <;> omega
  have hcb_w : aFxWrap (if max_bytes < 8589934592 then max_bytes else 8589934592) =
      (if max_bytes < 8589934592 then max_bytes else 8589934592) := wrap_id _ hcb1 (by omega)
  simp only [wrap_id rows hr1 hr2, wrap_id row_span hp1 hp2, wrap_id row_stride hs1 hs2,
      hcb_w, wrap_id buf_len hb1 hb2, wrap_id offset ho1 ho2,
      wrap_c 0, wrap_c 1, wrap_c 1048576, wrap_c 8589934592] at hacc
  split at hacc
  · rename_i hrows_ge
    split at hacc
    · rename_i hrows_le
      split at hacc
      · rename_i hspan_ge
        split at hacc
        · rename_i hspan_le
          split at hacc
          · rename_i hstr_le
            split at hacc
            · rename_i hbl_ge
              split at hacc
              · rename_i hbl_le
                split at hacc
                · rename_i hoff_ge
                  split at hacc
                  · rename_i hoff_le
                    rw [min2_eq max_bytes 8589934592 hm1 hm2 (by decide) (by decide), hcb_w] at hstr_le
                    have hstr_cap : row_stride ≤ 8589934592 := by omega
                    have htot_lo : 0 ≤ (rows - 1) * row_stride := Int.mul_nonneg (by omega) (by omega)
                    have htot_hi : (rows - 1) * row_stride ≤ 1048575 * 8589934592 :=
                      mul_le_prod (by omega) (by omega) (by omega) hstr_cap
                    unfold media_geom_plane_total_span_typed at hacc
                    rw [sub_id rows 1 hr1 hr2 (by decide) (by decide) (by omega) (by omega),
                        mul_id (rows - 1) row_stride (by omega) (by omega) hs1 hs2 (by omega) (by omega),
                        add_id ((rows - 1) * row_stride) row_span (by omega) (by omega) hp1 hp2 (by omega) (by omega),
                        sub_id buf_len offset hb1 hb2 ho1 ho2 (by omega) (by omega),
                        wrap_id ((rows - 1) * row_stride + row_span) (by omega) (by omega),
                        wrap_id (buf_len - offset) (by omega) (by omega)] at hacc
                    simp only [decide_eq_true_eq] at hacc
                    unfold media_geom_plane_row_offset_typed
                    have hrm_lo : 0 ≤ r * row_stride := Int.mul_nonneg hri0 (by omega)
                    have hrm_le : r * row_stride ≤ (rows - 1) * row_stride :=
                      Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
                    rw [mul_id r row_stride (by omega) (by omega) hs1 hs2 (by omega) (by omega),
                        add_id offset (r * row_stride) ho1 ho2 (by omega) (by omega) (by omega) (by omega)]
                    exact ⟨rfl, by omega, by omega⟩
                  · exact False.elim (Bool.false_ne_true hacc)
                · exact False.elim (Bool.false_ne_true hacc)
              · exact False.elim (Bool.false_ne_true hacc)
            · exact False.elim (Bool.false_ne_true hacc)
          · exact False.elim (Bool.false_ne_true hacc)
        · exact False.elim (Bool.false_ne_true hacc)
      · exact False.elim (Bool.false_ne_true hacc)
    · exact False.elim (Bool.false_ne_true hacc)
  · exact False.elim (Bool.false_ne_true hacc)

/-- P6 plane row span exactness: `plane-row-span` equals `(w - 1) * ps + sb` with zero wrap. -/
theorem p6_plane_row_span_eq (w ps sb : Int)
    (hw0 : 1 ≤ w) (hw1 : w ≤ 1048576) (hp0 : 1 ≤ ps) (hp1 : ps ≤ 8) (hs0 : 1 ≤ sb) (hs1 : sb ≤ ps) :
    media_geom_plane_row_span_typed w ps sb = (w - 1) * ps + sb := by
  unfold media_geom_plane_row_span_typed
  have hm0 : 0 ≤ (w - 1) * ps := Int.mul_nonneg (by omega) (by omega)
  have hm1 : (w - 1) * ps ≤ 1048575 * 8 := mul_le_prod (by omega) (by omega) (by omega) hp1
  rw [sub_id w 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      mul_id (w - 1) ps (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id ((w - 1) * ps) sb (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]

/-- P6 span disjointness soundness: if `spans-disjoint?` accepts `[s1, e1)` and `[s2, e2)`,
no byte index `k` lies in both half-open intervals. -/
theorem p6_spans_disjoint_sound (s1 e1 s2 e2 k : Int)
    (hs1a : -1152921504606846976 ≤ s1) (hs1b : s1 < 1152921504606846976)
    (he1a : -1152921504606846976 ≤ e1) (he1b : e1 < 1152921504606846976)
    (hs2a : -1152921504606846976 ≤ s2) (hs2b : s2 < 1152921504606846976)
    (he2a : -1152921504606846976 ≤ e2) (he2b : e2 < 1152921504606846976)
    (hdisj : media_geom_spans_disjoint_p_typed s1 e1 s2 e2 = true) :
    ¬(s1 ≤ k ∧ k < e1 ∧ s2 ≤ k ∧ k < e2) := by
  unfold media_geom_spans_disjoint_p_typed at hdisj
  rw [wrap_id e1 he1a he1b, wrap_id s2 hs2a hs2b, wrap_id e2 he2a he2b, wrap_id s1 hs1a hs1b] at hdisj
  simp only [Bool.or_eq_true, decide_eq_true_eq] at hdisj
  omega

-- ===========================================================================
-- P7: Alien Q14 reference YUV -> RGB (modes 0..3) vs exact clamped rational ITU specs
-- ===========================================================================

/-- Exact integer clamp to `[0, hi]`. -/
def clampRange (hi x : Int) : Int :=
  if x < 0 then 0 else if x > hi then hi else x

/-- Exact cross-multiplied numerator for ITU-R BT.601/BT.709 red channel. -/
def yuvExactRNum (y v mode : Int) : Int :=
  if mode = 0 then 255 * 224 * 1000 * (y - 16) + 255 * 219 * 1402 * (v - 128)
  else if mode = 1 then 1000 * y + 1402 * (v - 128)
  else if mode = 2 then 255 * 224 * 10000 * (y - 16) + 255 * 219 * 15748 * (v - 128)
  else 10000 * y + 15748 * (v - 128)

/-- Exact positive denominator for ITU-R BT.601/BT.709 red channel. -/
def yuvExactRDen (mode : Int) : Int :=
  if mode = 0 then 219 * 224 * 1000
  else if mode = 1 then 1000
  else if mode = 2 then 219 * 224 * 10000
  else 10000

/-- Exact cross-multiplied numerator for ITU-R BT.601/BT.709 green channel. -/
def yuvExactGNum (y u v mode : Int) : Int :=
  if mode = 0 then
    255 * 224 * 587000 * (y - 16) - 255 * 219 * 202008 * (u - 128) - 255 * 219 * 419198 * (v - 128)
  else if mode = 1 then
    587000 * y - 202008 * (u - 128) - 419198 * (v - 128)
  else if mode = 2 then
    255 * 224 * 71520000 * (y - 16) - 255 * 219 * 13397432 * (u - 128) - 255 * 219 * 33480248 * (v - 128)
  else
    71520000 * y - 13397432 * (u - 128) - 33480248 * (v - 128)

/-- Exact positive denominator for ITU-R BT.601/BT.709 green channel. -/
def yuvExactGDen (mode : Int) : Int :=
  if mode = 0 then 219 * 224 * 587000
  else if mode = 1 then 587000
  else if mode = 2 then 219 * 224 * 71520000
  else 71520000

/-- Exact cross-multiplied numerator for ITU-R BT.601/BT.709 blue channel. -/
def yuvExactBNum (y u mode : Int) : Int :=
  if mode = 0 then 255 * 224 * 1000 * (y - 16) + 255 * 219 * 1772 * (u - 128)
  else if mode = 1 then 1000 * y + 1772 * (u - 128)
  else if mode = 2 then 255 * 224 * 10000 * (y - 16) + 255 * 219 * 18556 * (u - 128)
  else 10000 * y + 18556 * (u - 128)

/-- Exact positive denominator for ITU-R BT.601/BT.709 blue channel. -/
def yuvExactBDen (mode : Int) : Int :=
  if mode = 0 then 219 * 224 * 1000
  else if mode = 1 then 1000
  else if mode = 2 then 219 * 224 * 10000
  else 10000

private theorem yuv_r_eval (y v mode : Int) (hy0 : 0 ≤ y) (hy1 : y ≤ 255)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 255) (hm0 : 0 ≤ mode) (hm1 : mode ≤ 3) :
    media_geom_yuv_ref_r_typed y v mode =
      clampRange 255 ((if mode = 0 then (19077 * (y - 16) + 26149 * (v - 128) + 8192) / 16384
        else if mode = 1 then (16384 * y + 22970 * (v - 128) + 8192) / 16384
        else if mode = 2 then (19077 * (y - 16) + 29372 * (v - 128) + 8192) / 16384
        else (16384 * y + 25802 * (v - 128) + 8192) / 16384)) := by
  unfold media_geom_yuv_ref_r_typed clampRange
  have hm : mode = 0 ∨ mode = 1 ∨ mode = 2 ∨ mode = 3 := by omega
  rcases hm with rfl | rfl | rfl | rfl
  · simp only [wrap_c 0, dite_true, ite_true]
    rw [sub_id y 16 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        sub_id v 128 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        mul_id 19077 (y - 16) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id 26149 (v - 128) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        add_id (19077 * (y - 16)) (26149 * (v - 128)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id _ 8192 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        shr_signed_id _ 14 16384 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide),
        clamp_u8_eq _ (by omega) (by omega)]
  · simp only [wrap_c 0, wrap_c 1, show ¬((1 : Int) = 0) by decide, dite_true, dite_false, ite_true, ite_false]
    rw [sub_id v 128 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        mul_id 16384 y (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id 22970 (v - 128) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        add_id (16384 * y) (22970 * (v - 128)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id _ 8192 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        shr_signed_id _ 14 16384 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide),
        clamp_u8_eq _ (by omega) (by omega)]
  · simp only [wrap_c 0, wrap_c 1, wrap_c 2, show ¬((2 : Int) = 0) by decide, show ¬((2 : Int) = 1) by decide,
               dite_true, dite_false, ite_true, ite_false]
    rw [sub_id y 16 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        sub_id v 128 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        mul_id 19077 (y - 16) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id 29372 (v - 128) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        add_id (19077 * (y - 16)) (29372 * (v - 128)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id _ 8192 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        shr_signed_id _ 14 16384 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide),
        clamp_u8_eq _ (by omega) (by omega)]
  · simp only [wrap_c 0, wrap_c 1, wrap_c 2, wrap_c 3, show ¬((3 : Int) = 0) by decide,
               show ¬((3 : Int) = 1) by decide, show ¬((3 : Int) = 2) by decide,
               dite_true, dite_false, ite_true, ite_false]
    rw [sub_id v 128 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        mul_id 16384 y (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id 25802 (v - 128) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        add_id (16384 * y) (25802 * (v - 128)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id _ 8192 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        shr_signed_id _ 14 16384 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide),
        clamp_u8_eq _ (by omega) (by omega)]

private theorem yuv_g_eval (y u v mode : Int) (hy0 : 0 ≤ y) (hy1 : y ≤ 255)
    (hu0 : 0 ≤ u) (hu1 : u ≤ 255) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) (hm0 : 0 ≤ mode) (hm1 : mode ≤ 3) :
    media_geom_yuv_ref_g_typed y u v mode =
      clampRange 255 ((if mode = 0 then (19077 * (y - 16) + (-6419) * (u - 128) + (-13320) * (v - 128) + 8192) / 16384
        else if mode = 1 then (16384 * y + (-5638) * (u - 128) + (-11700) * (v - 128) + 8192) / 16384
        else if mode = 2 then (19077 * (y - 16) + (-3494) * (u - 128) + (-8731) * (v - 128) + 8192) / 16384
        else (16384 * y + (-3069) * (u - 128) + (-7670) * (v - 128) + 8192) / 16384)) := by
  unfold media_geom_yuv_ref_g_typed clampRange
  have hm : mode = 0 ∨ mode = 1 ∨ mode = 2 ∨ mode = 3 := by omega
  rcases hm with rfl | rfl | rfl | rfl
  · simp only [wrap_c 0, dite_true, ite_true]
    rw [sub_id y 16 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        sub_id u 128 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        sub_id v 128 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        mul_id 19077 (y - 16) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id (-6419) (u - 128) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id (-13320) (v - 128) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        add_id (19077 * (y - 16)) (-6419 * (u - 128)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id _ (-13320 * (v - 128)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id _ 8192 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        shr_signed_id _ 14 16384 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide),
        clamp_u8_eq _ (by omega) (by omega)]
  · simp only [wrap_c 0, wrap_c 1, show ¬((1 : Int) = 0) by decide, dite_true, dite_false, ite_true, ite_false]
    rw [sub_id u 128 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        sub_id v 128 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        mul_id 16384 y (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id (-5638) (u - 128) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id (-11700) (v - 128) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        add_id (16384 * y) (-5638 * (u - 128)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id _ (-11700 * (v - 128)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id _ 8192 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        shr_signed_id _ 14 16384 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide),
        clamp_u8_eq _ (by omega) (by omega)]
  · simp only [wrap_c 0, wrap_c 1, wrap_c 2, show ¬((2 : Int) = 0) by decide, show ¬((2 : Int) = 1) by decide,
               dite_true, dite_false, ite_true, ite_false]
    rw [sub_id y 16 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        sub_id u 128 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        sub_id v 128 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        mul_id 19077 (y - 16) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id (-3494) (u - 128) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id (-8731) (v - 128) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        add_id (19077 * (y - 16)) (-3494 * (u - 128)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id _ (-8731 * (v - 128)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id _ 8192 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        shr_signed_id _ 14 16384 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide),
        clamp_u8_eq _ (by omega) (by omega)]
  · simp only [wrap_c 0, wrap_c 1, wrap_c 2, wrap_c 3, show ¬((3 : Int) = 0) by decide,
               show ¬((3 : Int) = 1) by decide, show ¬((3 : Int) = 2) by decide,
               dite_true, dite_false, ite_true, ite_false]
    rw [sub_id u 128 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        sub_id v 128 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        mul_id 16384 y (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id (-3069) (u - 128) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id (-7670) (v - 128) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        add_id (16384 * y) (-3069 * (u - 128)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id _ (-7670 * (v - 128)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id _ 8192 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        shr_signed_id _ 14 16384 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide),
        clamp_u8_eq _ (by omega) (by omega)]

private theorem yuv_b_eval (y u mode : Int) (hy0 : 0 ≤ y) (hy1 : y ≤ 255)
    (hu0 : 0 ≤ u) (hu1 : u ≤ 255) (hm0 : 0 ≤ mode) (hm1 : mode ≤ 3) :
    media_geom_yuv_ref_b_typed y u mode =
      clampRange 255 ((if mode = 0 then (19077 * (y - 16) + 33050 * (u - 128) + 8192) / 16384
        else if mode = 1 then (16384 * y + 29032 * (u - 128) + 8192) / 16384
        else if mode = 2 then (19077 * (y - 16) + 34610 * (u - 128) + 8192) / 16384
        else (16384 * y + 30402 * (u - 128) + 8192) / 16384)) := by
  unfold media_geom_yuv_ref_b_typed clampRange
  have hm : mode = 0 ∨ mode = 1 ∨ mode = 2 ∨ mode = 3 := by omega
  rcases hm with rfl | rfl | rfl | rfl
  · simp only [wrap_c 0, dite_true, ite_true]
    rw [sub_id y 16 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        sub_id u 128 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        mul_id 19077 (y - 16) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id 33050 (u - 128) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        add_id (19077 * (y - 16)) (33050 * (u - 128)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id _ 8192 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        shr_signed_id _ 14 16384 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide),
        clamp_u8_eq _ (by omega) (by omega)]
  · simp only [wrap_c 0, wrap_c 1, show ¬((1 : Int) = 0) by decide, dite_true, dite_false, ite_true, ite_false]
    rw [sub_id u 128 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        mul_id 16384 y (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id 29032 (u - 128) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        add_id (16384 * y) (29032 * (u - 128)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id _ 8192 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        shr_signed_id _ 14 16384 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide),
        clamp_u8_eq _ (by omega) (by omega)]
  · simp only [wrap_c 0, wrap_c 1, wrap_c 2, show ¬((2 : Int) = 0) by decide, show ¬((2 : Int) = 1) by decide,
               dite_true, dite_false, ite_true, ite_false]
    rw [sub_id y 16 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        sub_id u 128 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        mul_id 19077 (y - 16) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id 34610 (u - 128) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        add_id (19077 * (y - 16)) (34610 * (u - 128)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id _ 8192 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        shr_signed_id _ 14 16384 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide),
        clamp_u8_eq _ (by omega) (by omega)]
  · simp only [wrap_c 0, wrap_c 1, wrap_c 2, wrap_c 3, show ¬((3 : Int) = 0) by decide,
               show ¬((3 : Int) = 1) by decide, show ¬((3 : Int) = 2) by decide,
               dite_true, dite_false, ite_true, ite_false]
    rw [sub_id u 128 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        mul_id 16384 y (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id 30402 (u - 128) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        add_id (16384 * y) (30402 * (u - 128)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id _ 8192 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        shr_signed_id _ 14 16384 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide),
        clamp_u8_eq _ (by omega) (by omega)]

private theorem clamp_dist_le (a b d : Int) (hd : 0 < d) (h : -d ≤ d * a - b ∧ d * a - b ≤ d) :
    -d ≤ d * clampRange 255 a - clampRange (255 * d) b ∧
    d * clampRange 255 a - clampRange (255 * d) b ≤ d := by
  unfold clampRange
  by_cases ha0 : a < 0
  · simp only [ha0, ite_true]
    have hda : d * a ≤ -d := by
      have := Int.mul_le_mul_of_nonneg_left (by omega : a ≤ -1) (by omega : 0 ≤ d)
      omega
    by_cases hb0 : b < 0
    · simp only [hb0, ite_true]; omega
    · simp only [hb0, ite_false]
      by_cases hb1 : b > 255 * d
      · simp only [hb1, ite_true]; omega
      · simp only [hb1, ite_false]; omega
  · simp only [ha0, ite_false]
    by_cases ha1 : a > 255
    · simp only [ha1, ite_true]
      have hda : 256 * d ≤ d * a := by
        have := Int.mul_le_mul_of_nonneg_left (by omega : 256 ≤ a) (by omega : 0 ≤ d)
        have hc : d * 256 = 256 * d := Int.mul_comm _ _
        omega
      by_cases hb0 : b < 0
      · simp only [hb0, ite_true]; omega
      · simp only [hb0, ite_false]
        by_cases hb1 : b > 255 * d
        · simp only [hb1, ite_true]; omega
        · simp only [hb1, ite_false]; omega
    · simp only [ha1, ite_false]
      have hda0 : 0 ≤ d * a := Int.mul_nonneg (by omega) (by omega)
      have hda1 : d * a ≤ 255 * d := by
        have := Int.mul_le_mul_of_nonneg_left (by omega : a ≤ 255) (by omega : 0 ≤ d)
        have hc : d * 255 = 255 * d := Int.mul_comm _ _
        omega
      by_cases hb0 : b < 0
      · simp only [hb0, ite_true]; omega
      · simp only [hb0, ite_false]
        by_cases hb1 : b > 255 * d
        · simp only [hb1, ite_true]; omega
        · simp only [hb1, ite_false]; omega

/-- P7 output bounds: all four Q14 YUV reference modes produce RGB outputs in `[0, 255]`. -/
theorem p7_yuv_ref_in_u8 (y u v mode : Int)
    (hy0 : 0 ≤ y) (hy1 : y ≤ 255) (hu0 : 0 ≤ u) (hu1 : u ≤ 255) (hv0 : 0 ≤ v) (hv1 : v ≤ 255)
    (hm0 : 0 ≤ mode) (hm1 : mode ≤ 3) :
    0 ≤ media_geom_yuv_ref_r_typed y v mode ∧ media_geom_yuv_ref_r_typed y v mode ≤ 255 ∧
    0 ≤ media_geom_yuv_ref_g_typed y u v mode ∧ media_geom_yuv_ref_g_typed y u v mode ≤ 255 ∧
    0 ≤ media_geom_yuv_ref_b_typed y u mode ∧ media_geom_yuv_ref_b_typed y u mode ≤ 255 := by
  rw [yuv_r_eval y v mode hy0 hy1 hv0 hv1 hm0 hm1,
      yuv_g_eval y u v mode hy0 hy1 hu0 hu1 hv0 hv1 hm0 hm1,
      yuv_b_eval y u mode hy0 hy1 hu0 hu1 hm0 hm1]
  unfold clampRange
  refine ⟨by split <;> try split <;> omega, by split <;> try split <;> omega,
          by split <;> try split <;> omega, by split <;> try split <;> omega,
          by split <;> try split <;> omega, by split <;> try split <;> omega⟩

/-- P7 red accuracy: for all 4 reference modes and all 8-bit `(Y, V)`, `yuv-ref-r` is within 1
of the clamped exact rational ITU-R BT.601 / BT.709 red channel. -/
theorem p7_yuv_ref_r_within_one (y v mode : Int)
    (hy0 : 0 ≤ y) (hy1 : y ≤ 255) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) (hm0 : 0 ≤ mode) (hm1 : mode ≤ 3) :
    let d := yuvExactRDen mode
    let diff := d * media_geom_yuv_ref_r_typed y v mode - clampRange (255 * d) (yuvExactRNum y v mode)
    (-d ≤ diff ∧ diff ≤ d) := by
  dsimp only
  rw [yuv_r_eval y v mode hy0 hy1 hv0 hv1 hm0 hm1]
  have hm : mode = 0 ∨ mode = 1 ∨ mode = 2 ∨ mode = 3 := by omega
  rcases hm with rfl | rfl | rfl | rfl <;>
    (unfold yuvExactRDen yuvExactRNum;
     simp only [show ¬((1 : Int) = 0) by decide, show ¬((2 : Int) = 0) by decide, show ¬((2 : Int) = 1) by decide,
                show ¬((3 : Int) = 0) by decide, show ¬((3 : Int) = 1) by decide, show ¬((3 : Int) = 2) by decide,
                ite_true, ite_false];
     apply clamp_dist_le _ _ _ (by decide);
     omega)

/-- P7 green accuracy: for all 4 reference modes and all 8-bit `(Y, U, V)`, `yuv-ref-g` is within 1
of the clamped exact rational ITU-R BT.601 / BT.709 green channel. -/
theorem p7_yuv_ref_g_within_one (y u v mode : Int)
    (hy0 : 0 ≤ y) (hy1 : y ≤ 255) (hu0 : 0 ≤ u) (hu1 : u ≤ 255) (hv0 : 0 ≤ v) (hv1 : v ≤ 255)
    (hm0 : 0 ≤ mode) (hm1 : mode ≤ 3) :
    let d := yuvExactGDen mode
    let diff := d * media_geom_yuv_ref_g_typed y u v mode - clampRange (255 * d) (yuvExactGNum y u v mode)
    (-d ≤ diff ∧ diff ≤ d) := by
  dsimp only
  rw [yuv_g_eval y u v mode hy0 hy1 hu0 hu1 hv0 hv1 hm0 hm1]
  have hm : mode = 0 ∨ mode = 1 ∨ mode = 2 ∨ mode = 3 := by omega
  rcases hm with rfl | rfl | rfl | rfl <;>
    (unfold yuvExactGDen yuvExactGNum;
     simp only [show ¬((1 : Int) = 0) by decide, show ¬((2 : Int) = 0) by decide, show ¬((2 : Int) = 1) by decide,
                show ¬((3 : Int) = 0) by decide, show ¬((3 : Int) = 1) by decide, show ¬((3 : Int) = 2) by decide,
                ite_true, ite_false];
     apply clamp_dist_le _ _ _ (by decide);
     omega)

/-- P7 blue accuracy: for all 4 reference modes and all 8-bit `(Y, U)`, `yuv-ref-b` is within 1
of the clamped exact rational ITU-R BT.601 / BT.709 blue channel. -/
theorem p7_yuv_ref_b_within_one (y u mode : Int)
    (hy0 : 0 ≤ y) (hy1 : y ≤ 255) (hu0 : 0 ≤ u) (hu1 : u ≤ 255) (hm0 : 0 ≤ mode) (hm1 : mode ≤ 3) :
    let d := yuvExactBDen mode
    let diff := d * media_geom_yuv_ref_b_typed y u mode - clampRange (255 * d) (yuvExactBNum y u mode)
    (-d ≤ diff ∧ diff ≤ d) := by
  dsimp only
  rw [yuv_b_eval y u mode hy0 hy1 hu0 hu1 hm0 hm1]
  have hm : mode = 0 ∨ mode = 1 ∨ mode = 2 ∨ mode = 3 := by omega
  rcases hm with rfl | rfl | rfl | rfl <;>
    (unfold yuvExactBDen yuvExactBNum;
     simp only [show ¬((1 : Int) = 0) by decide, show ¬((2 : Int) = 0) by decide, show ¬((2 : Int) = 1) by decide,
                show ¬((3 : Int) = 0) by decide, show ¬((3 : Int) = 1) by decide, show ¬((3 : Int) = 2) by decide,
                ite_true, ite_false];
     apply clamp_dist_le _ _ _ (by decide);
     omega)

-- ===========================================================================
-- P8: 3D tetrahedral LUT positions, weights, identity exactness, affine bound, and premultiply
-- ===========================================================================

private theorem div255_recip_eq (x : Int) (hx0 : 0 ≤ x) (hx1 : x ≤ 4200000) :
    (x * 16843010) / 4294967296 = x / 255 := by
  have hq := Int.mul_ediv_add_emod x 255
  have hr0 : 0 ≤ x % 255 := Int.emod_nonneg x (by decide)
  have hr1 : x % 255 < 255 := Int.emod_lt_of_pos x (by decide)
  omega

/-- P8 LUT position, index, and fraction bounds: for all `2 <= n <= 65` and `0 <= v <= 255`,
`lut-pos` matches `(v * (n - 1) * 256 + 127) / 255`, `0 <= idx <= n - 2`, `0 <= frac <= 256`,
with `v = 0 -> (0, 0)` and `v = 255 -> (n - 2, 256)`. -/
theorem p8_lut_pos_idx_frac_bounds (v n : Int)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 255) (hn0 : 2 ≤ n) (hn1 : n ≤ 65) :
    let p := media_geom_lut_pos_typed v n
    let idx := media_geom_lut_idx_typed p n
    let f := media_geom_lut_frac_typed p idx
    p = (v * (n - 1) * 256 + 127) / 255 ∧
    0 ≤ idx ∧ idx ≤ n - 2 ∧ 0 ≤ f ∧ f ≤ 256 ∧
    idx * 256 + f = p ∧
    (v = 0 → idx = 0 ∧ f = 0) ∧
    (v = 255 → idx = n - 2 ∧ f = 256) := by
  dsimp only
  unfold media_geom_lut_pos_typed media_geom_lut_idx_typed media_geom_lut_frac_typed
  have hvnm0 : 0 ≤ v * (n - 1) := Int.mul_nonneg hv0 (by omega)
  have hvnm1 : v * (n - 1) ≤ 255 * 64 := mul_le_prod hv0 hv1 (by omega) (by omega)
  have hnm1 : aFxSubInt n 1 = n - 1 := sub_id n 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
  have hvnm : aFxMulInt v (n - 1) = v * (n - 1) :=
    mul_id v (n - 1) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  have h256 : aFxMulInt (v * (n - 1)) 256 = v * (n - 1) * 256 :=
    mul_id _ 256 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
  have h127 : aFxAddInt (v * (n - 1) * 256) 127 = v * (n - 1) * 256 + 127 :=
    add_id _ 127 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
  have hx_lo : 0 ≤ v * (n - 1) * 256 + 127 := by omega
  have hx_hi : v * (n - 1) * 256 + 127 ≤ 4200000 := by omega
  have hrec : aFxMulInt (v * (n - 1) * 256 + 127) 16843010 = (v * (n - 1) * 256 + 127) * 16843010 :=
    mul_id _ 16843010 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
  have hshr : aFxShrInt ((v * (n - 1) * 256 + 127) * 16843010) 32 =
      ((v * (n - 1) * 256 + 127) * 16843010) / 4294967296 :=
    shr_id _ 32 4294967296 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)
  rw [hnm1, hvnm, h256, h127, hrec, hshr, div255_recip_eq _ hx_lo hx_hi]
  have hp_lo : 0 ≤ (v * (n - 1) * 256 + 127) / 255 := Int.ediv_nonneg hx_lo (by decide)
  have hp_hi : (v * (n - 1) * 256 + 127) / 255 ≤ (n - 1) * 256 := by
    have h1 : v * (n - 1) ≤ 255 * (n - 1) := Int.mul_le_mul_of_nonneg_right hv1 (by omega)
    omega
  have hpshr : aFxShrInt ((v * (n - 1) * 256 + 127) / 255) 8 = ((v * (n - 1) * 256 + 127) / 255) / 256 :=
    shr_id _ 8 256 hp_lo (by omega) (by decide) (by decide) (by decide) (by decide)
  have hnm2 : aFxSubInt n 2 = n - 2 := sub_id n 2 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
  rw [hpshr, hnm2, min2_eq _ (n - 2) (by omega) (by omega) (by omega) (by omega)]
  have hidx_b : 0 ≤ (if ((v * (n - 1) * 256 + 127) / 255) / 256 < n - 2 then ((v * (n - 1) * 256 + 127) / 255) / 256 else n - 2) ∧
      (if ((v * (n - 1) * 256 + 127) / 255) / 256 < n - 2 then ((v * (n - 1) * 256 + 127) / 255) / 256 else n - 2) ≤ n - 2 := by
    split <;> omega
  have hshl := shl8_id _ hidx_b.1 (by omega)
  rw [hshl]
  have hf_eq := sub_id ((v * (n - 1) * 256 + 127) / 255)
      ((if ((v * (n - 1) * 256 + 127) / 255) / 256 < n - 2 then ((v * (n - 1) * 256 + 127) / 255) / 256 else n - 2) * 256)
      (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  rw [hf_eq]
  have hf_b : 0 ≤ (v * (n - 1) * 256 + 127) / 255 -
      (if ((v * (n - 1) * 256 + 127) / 255) / 256 < n - 2 then ((v * (n - 1) * 256 + 127) / 255) / 256 else n - 2) * 256 ∧
      (v * (n - 1) * 256 + 127) / 255 -
      (if ((v * (n - 1) * 256 + 127) / 255) / 256 < n - 2 then ((v * (n - 1) * 256 + 127) / 255) / 256 else n - 2) * 256 ≤ 256 := by
    split <;> omega
  refine ⟨rfl, hidx_b.1, hidx_b.2, hf_b.1, hf_b.2, by omega, ?_, ?_⟩
  · intro hvz
    subst hvz
    have hz : (0 * (n - 1) * 256 + 127) / 255 = 0 := by omega
    rw [hz]
    split <;> omega
  · intro hv255
    subst hv255
    have h255 : (255 * (n - 1) * 256 + 127) / 255 = (n - 1) * 256 := by omega
    rw [h255]
    split <;> omega

/-- P8 tetrahedral weights: for `0 <= fr, fg, fb <= 256`, all four weights are non-negative
and sum to exactly `256`. -/
theorem p8_lut_tet_weights_sum (fr fg fb : Int)
    (hr0 : 0 ≤ fr) (hr1 : fr ≤ 256) (hg0 : 0 ≤ fg) (hg1 : fg ≤ 256) (hb0 : 0 ≤ fb) (hb1 : fb ≤ 256) :
    let w0 := media_geom_lut_tet_w0_typed fr fg fb
    let w1 := media_geom_lut_tet_w1_typed fr fg fb
    let w2 := media_geom_lut_tet_w2_typed fr fg fb
    let w3 := media_geom_lut_tet_w3_typed fr fg fb
    0 ≤ w0 ∧ 0 ≤ w1 ∧ 0 ≤ w2 ∧ 0 ≤ w3 ∧ w0 + w1 + w2 + w3 = 256 := by
  dsimp only
  unfold media_geom_lut_tet_w0_typed media_geom_lut_tet_w1_typed media_geom_lut_tet_w2_typed media_geom_lut_tet_w3_typed
  have h1 : -1152921504606846976 ≤ (if fg > fb then fg else fb) ∧ (if fg > fb then fg else fb) < 1152921504606846976 := by
    split <;> omega
  have h2 : -1152921504606846976 ≤ (if fg < fb then fg else fb) ∧ (if fg < fb then fg else fb) < 1152921504606846976 := by
    split <;> omega
  rw [max2_eq fg fb (by omega) (by omega) (by omega) (by omega),
      min2_eq fg fb (by omega) (by omega) (by omega) (by omega),
      max2_eq fr _ (by omega) (by omega) h1.1 h1.2,
      min2_eq fr _ (by omega) (by omega) h2.1 h2.2]
  dsimp only
  have hhi : 0 ≤ (if fr > (if fg > fb then fg else fb) then fr else if fg > fb then fg else fb) ∧
             (if fr > (if fg > fb then fg else fb) then fr else if fg > fb then fg else fb) ≤ 256 := by
    split <;> try split <;> omega
  have hlo : 0 ≤ (if fr < (if fg < fb then fg else fb) then fr else if fg < fb then fg else fb) ∧
             (if fr < (if fg < fb then fg else fb) then fr else if fg < fb then fg else fb) ≤ 256 := by
    split <;> try split <;> omega
  have hord : (if fr < (if fg < fb then fg else fb) then fr else if fg < fb then fg else fb) ≤
      fr + fg + fb - ((if fr > (if fg > fb then fg else fb) then fr else if fg > fb then fg else fb) +
                      (if fr < (if fg < fb then fg else fb) then fr else if fg < fb then fg else fb)) ∧
      fr + fg + fb - ((if fr > (if fg > fb then fg else fb) then fr else if fg > fb then fg else fb) +
                      (if fr < (if fg < fb then fg else fb) then fr else if fg < fb then fg else fb)) ≤
      (if fr > (if fg > fb then fg else fb) then fr else if fg > fb then fg else fb) := by
    by_cases h1 : fg > fb <;> by_cases h2 : fg < fb <;> simp only [h1, h2, ite_true, ite_false] <;>
      split <;> try split <;> omega
  revert hhi hlo hord
  generalize (if fr > (if fg > fb then fg else fb) then fr else if fg > fb then fg else fb) = hi
  generalize (if fr < (if fg < fb then fg else fb) then fr else if fg < fb then fg else fb) = lo
  intro hhi hlo hord
  rw [sub_id 256 hi (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
      add_id fr fg (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id (fr + fg) fb (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id hi lo (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      sub_id (fr + fg + fb) (hi + lo) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      sub_id hi (fr + fg + fb - (hi + lo)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      sub_id (fr + fg + fb - (hi + lo)) lo (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  omega

/-- Identity 1D Q8 lattice entry for grid index `i` of size `n` (`round(i * 65280 / (n - 1))`). -/
def lutIdentityEntry (i n : Int) : Int :=
  (i * 65280 + (n - 1) / 2) / (n - 1)

/-- P8 identity table exactness: for every `2 <= n <= 65` and every `0 <= v <= 255`, interpolating
an identity lattice returns `v` identically (in a 3D identity LUT, each channel depends only on its
own axis because the tetrahedral weights stepping that axis sum to `f`). -/
theorem p8_lut_identity_exact (v n : Int)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 255) (hn0 : 2 ≤ n) (hn1 : n ≤ 65) :
    let p := media_geom_lut_pos_typed v n
    let idx := media_geom_lut_idx_typed p n
    let f := media_geom_lut_frac_typed p idx
    let c0 := lutIdentityEntry idx n
    let c1 := lutIdentityEntry (idx + 1) n
    media_geom_lut_tet_interp_typed (256 - f) c0 f c1 0 0 0 0 = v := by
  dsimp only
  have hp := p8_lut_pos_idx_frac_bounds v n hv0 hv1 hn0 hn1
  dsimp only at hp
  revert hp
  generalize media_geom_lut_pos_typed v n = p
  intro hp
  revert hp
  generalize media_geom_lut_idx_typed p n = idx
  intro hp
  revert hp
  generalize media_geom_lut_frac_typed p idx = f
  intro hp
  rcases hp with ⟨hp_eq, hidx0, hidx1, hf0, hf1, hpf, _, _⟩
  have hc0_b : 0 ≤ lutIdentityEntry idx n ∧ lutIdentityEntry idx n ≤ 65280 := by
    unfold lutIdentityEntry
    have hq := Int.mul_ediv_add_emod (idx * 65280 + (n - 1) / 2) (n - 1)
    have hm0 : 0 ≤ (idx * 65280 + (n - 1) / 2) % (n - 1) := Int.emod_nonneg _ (by omega)
    have htop : idx * 65280 + (n - 1) / 2 ≤ (n - 1) * 65280 + (n - 1) / 2 := by
      have : idx * 65280 ≤ (n - 1) * 65280 := Int.mul_le_mul_of_nonneg_right (by omega) (by decide)
      omega
    have hlo : 0 ≤ idx * 65280 + (n - 1) / 2 := by omega
    refine ⟨Int.ediv_nonneg hlo (by omega), ?_⟩
    have hmul : (n - 1) * ((idx * 65280 + (n - 1) / 2) / (n - 1)) < (n - 1) * 65281 := by
      have hcomm : (n - 1) * 65281 = 65281 * (n - 1) := Int.mul_comm _ _
      omega
    have := mul_lt_cancel_pos (by omega : 0 < n - 1) hmul
    omega
  have hc1_b : 0 ≤ lutIdentityEntry (idx + 1) n ∧ lutIdentityEntry (idx + 1) n ≤ 65280 := by
    unfold lutIdentityEntry
    have hq := Int.mul_ediv_add_emod ((idx + 1) * 65280 + (n - 1) / 2) (n - 1)
    have hm0 : 0 ≤ ((idx + 1) * 65280 + (n - 1) / 2) % (n - 1) := Int.emod_nonneg _ (by omega)
    have htop : (idx + 1) * 65280 + (n - 1) / 2 ≤ (n - 1) * 65280 + (n - 1) / 2 := by
      have : (idx + 1) * 65280 ≤ (n - 1) * 65280 := Int.mul_le_mul_of_nonneg_right (by omega) (by decide)
      omega
    have hlo : 0 ≤ (idx + 1) * 65280 + (n - 1) / 2 := by omega
    refine ⟨Int.ediv_nonneg hlo (by omega), ?_⟩
    have hmul : (n - 1) * (((idx + 1) * 65280 + (n - 1) / 2) / (n - 1)) < (n - 1) * 65281 := by
      have hcomm : (n - 1) * 65281 = 65281 * (n - 1) := Int.mul_comm _ _
      omega
    have := mul_lt_cancel_pos (by omega : 0 < n - 1) hmul
    omega
  have hm0_lo : 0 ≤ (256 - f) * lutIdentityEntry idx n := Int.mul_nonneg (by omega) hc0_b.1
  have hm0_hi : (256 - f) * lutIdentityEntry idx n ≤ 256 * 65280 := mul_le_prod (by omega) (by omega) hc0_b.1 hc0_b.2
  have hm1_lo : 0 ≤ f * lutIdentityEntry (idx + 1) n := Int.mul_nonneg hf0 hc1_b.1
  have hm1_hi : f * lutIdentityEntry (idx + 1) n ≤ 256 * 65280 := mul_le_prod hf0 hf1 hc1_b.1 hc1_b.2
  unfold media_geom_lut_tet_interp_typed
  rw [mul_id (256 - f) (lutIdentityEntry idx n) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      mul_id f (lutIdentityEntry (idx + 1) n) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      mul_id 0 0 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide),
      show aFxAddInt (0 * 0) (0 * 0) = 0 by decide,
      add_id ((256 - f) * lutIdentityEntry idx n) (f * lutIdentityEntry (idx + 1) n) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id _ 0 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      add_id _ 32768 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      shr_id _ 16 65536 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)]
  -- Error bound: |(256-f)*c0 + f*c1 - v*65536| < 32768
  have hc0_err : -(n - 1) ≤ 2 * ((n - 1) * lutIdentityEntry idx n - idx * 65280) ∧
                 2 * ((n - 1) * lutIdentityEntry idx n - idx * 65280) ≤ n - 1 := by
    unfold lutIdentityEntry
    have hq := Int.mul_ediv_add_emod (idx * 65280 + (n - 1) / 2) (n - 1)
    have hr0 : 0 ≤ (idx * 65280 + (n - 1) / 2) % (n - 1) := Int.emod_nonneg _ (by omega)
    have hr1 : (idx * 65280 + (n - 1) / 2) % (n - 1) < n - 1 := Int.emod_lt_of_pos _ (by omega)
    omega
  have hc1_err : -(n - 1) ≤ 2 * ((n - 1) * lutIdentityEntry (idx + 1) n - (idx + 1) * 65280) ∧
                 2 * ((n - 1) * lutIdentityEntry (idx + 1) n - (idx + 1) * 65280) ≤ n - 1 := by
    unfold lutIdentityEntry
    have hq := Int.mul_ediv_add_emod ((idx + 1) * 65280 + (n - 1) / 2) (n - 1)
    have hr0 : 0 ≤ ((idx + 1) * 65280 + (n - 1) / 2) % (n - 1) := Int.emod_nonneg _ (by omega)
    have hr1 : ((idx + 1) * 65280 + (n - 1) / 2) % (n - 1) < n - 1 := Int.emod_lt_of_pos _ (by omega)
    omega
  have hp_err : -127 ≤ 255 * p - v * (n - 1) * 256 ∧ 255 * p - v * (n - 1) * 256 ≤ 127 := by
    rw [hp_eq]
    have hq := Int.mul_ediv_add_emod (v * (n - 1) * 256 + 127) 255
    have hr0 : 0 ≤ (v * (n - 1) * 256 + 127) % 255 := Int.emod_nonneg _ (by decide)
    have hr1 : (v * (n - 1) * 256 + 127) % 255 < 255 := Int.emod_lt_of_pos _ (by decide)
    omega
  have ht0_lo : (256 - f) * (-(n - 1)) ≤ (256 - f) * (2 * ((n - 1) * lutIdentityEntry idx n - idx * 65280)) :=
    Int.mul_le_mul_of_nonneg_left hc0_err.1 (by omega)
  have ht0_hi : (256 - f) * (2 * ((n - 1) * lutIdentityEntry idx n - idx * 65280)) ≤ (256 - f) * (n - 1) :=
    Int.mul_le_mul_of_nonneg_left hc0_err.2 (by omega)
  have ht1_lo : f * (-(n - 1)) ≤ f * (2 * ((n - 1) * lutIdentityEntry (idx + 1) n - (idx + 1) * 65280)) :=
    Int.mul_le_mul_of_nonneg_left hc1_err.1 hf0
  have ht1_hi : f * (2 * ((n - 1) * lutIdentityEntry (idx + 1) n - (idx + 1) * 65280)) ≤ f * (n - 1) :=
    Int.mul_le_mul_of_nonneg_left hc1_err.2 hf0
  have he0 : (256 - f) * (2 * ((n - 1) * lutIdentityEntry idx n - idx * 65280)) =
      2 * (n - 1) * ((256 - f) * lutIdentityEntry idx n) - 130560 * ((256 - f) * idx) := by
    rw [Int.mul_sub 2, Int.mul_sub (256 - f)]
    have ha : (256 - f) * (2 * ((n - 1) * lutIdentityEntry idx n)) =
        2 * (n - 1) * ((256 - f) * lutIdentityEntry idx n) := by
      rw [Int.mul_left_comm (256 - f) 2, Int.mul_left_comm (256 - f) (n - 1), ← Int.mul_assoc]
    have hb : (256 - f) * (2 * (idx * 65280)) = 130560 * ((256 - f) * idx) := by
      rw [Int.mul_comm idx 65280, ← Int.mul_assoc 2 65280 idx, Int.mul_left_comm (256 - f) (2 * 65280)]
      rfl
    rw [ha, hb]
  have he1 : f * (2 * ((n - 1) * lutIdentityEntry (idx + 1) n - (idx + 1) * 65280)) =
      2 * (n - 1) * (f * lutIdentityEntry (idx + 1) n) - 130560 * (f * (idx + 1)) := by
    rw [Int.mul_sub 2, Int.mul_sub f]
    have ha : f * (2 * ((n - 1) * lutIdentityEntry (idx + 1) n)) =
        2 * (n - 1) * (f * lutIdentityEntry (idx + 1) n) := by
      rw [Int.mul_left_comm f 2, Int.mul_left_comm f (n - 1), ← Int.mul_assoc]
    have hb : f * (2 * ((idx + 1) * 65280)) = 130560 * (f * (idx + 1)) := by
      rw [Int.mul_comm (idx + 1) 65280, ← Int.mul_assoc 2 65280 (idx + 1), Int.mul_left_comm f (2 * 65280)]
      rfl
    rw [ha, hb]
  have hlin : (256 - f) * idx + f * (idx + 1) = p := by
    rw [Int.sub_mul, Int.mul_add, Int.mul_comm 256 idx]
    omega
  have hsum_lo : -256 * (n - 1) ≤
      2 * (n - 1) * ((256 - f) * lutIdentityEntry idx n + f * lutIdentityEntry (idx + 1) n) - 130560 * p := by
    rw [he0] at ht0_lo
    rw [he1] at ht1_lo
    have h1 : (256 - f) * (-(n - 1)) + f * (-(n - 1)) = -256 * (n - 1) := by
      rw [← Int.add_mul]; omega
    have h2 : 2 * (n - 1) * ((256 - f) * lutIdentityEntry idx n + f * lutIdentityEntry (idx + 1) n) =
        2 * (n - 1) * ((256 - f) * lutIdentityEntry idx n) + 2 * (n - 1) * (f * lutIdentityEntry (idx + 1) n) :=
      Int.mul_add _ _ _
    have h3 : 130560 * p = 130560 * ((256 - f) * idx) + 130560 * (f * (idx + 1)) := by
      rw [← Int.mul_add, hlin]
    omega
  have hsum_hi : 2 * (n - 1) * ((256 - f) * lutIdentityEntry idx n + f * lutIdentityEntry (idx + 1) n) - 130560 * p ≤
      256 * (n - 1) := by
    rw [he0] at ht0_hi
    rw [he1] at ht1_hi
    have h1 : (256 - f) * (n - 1) + f * (n - 1) = 256 * (n - 1) := by
      rw [← Int.add_mul]; omega
    have h2 : 2 * (n - 1) * ((256 - f) * lutIdentityEntry idx n + f * lutIdentityEntry (idx + 1) n) =
        2 * (n - 1) * ((256 - f) * lutIdentityEntry idx n) + 2 * (n - 1) * (f * lutIdentityEntry (idx + 1) n) :=
      Int.mul_add _ _ _
    have h3 : 130560 * p = 130560 * ((256 - f) * idx) + 130560 * (f * (idx + 1)) := by
      rw [← Int.mul_add, hlin]
    omega
  have ha_mul : (510 * (n - 1)) * ((256 - f) * lutIdentityEntry idx n + f * lutIdentityEntry (idx + 1) n) =
      255 * (2 * (n - 1) * ((256 - f) * lutIdentityEntry idx n + f * lutIdentityEntry (idx + 1) n)) := by
    have h510 : (510 : Int) = 255 * 2 := by decide
    rw [h510, Int.mul_assoc 255 2 (n - 1), Int.mul_assoc 255 (2 * (n - 1))]
  have hb1_mul : (510 * (n - 1)) * (v * 65536) = 130560 * (v * (n - 1) * 256) := by
    have lhs : (510 * (n - 1)) * (v * 65536) = (510 * 65536) * ((n - 1) * v) := by
      rw [Int.mul_comm v 65536, ← Int.mul_assoc (510 * (n - 1)) 65536 v,
          Int.mul_right_comm 510 (n - 1) 65536, Int.mul_assoc (510 * 65536)]
    have rhs : 130560 * (v * (n - 1) * 256) = (130560 * 256) * ((n - 1) * v) := by
      rw [Int.mul_comm (v * (n - 1)) 256, ← Int.mul_assoc 130560 256, Int.mul_comm v (n - 1)]
    rw [lhs, rhs]; rfl
  have hb2_mul : (510 * (n - 1)) * 32768 = 16711680 * (n - 1) := by
    rw [Int.mul_comm (510 * (n - 1)) 32768, ← Int.mul_assoc]; rfl
  have h510_lo : (510 * (n - 1)) * (v * 65536 - 32768) <
      (510 * (n - 1)) * ((256 - f) * lutIdentityEntry idx n + f * lutIdentityEntry (idx + 1) n) := by
    rw [ha_mul, Int.mul_sub (510 * (n - 1)), hb1_mul, hb2_mul]
    omega
  have h510_hi : (510 * (n - 1)) * ((256 - f) * lutIdentityEntry idx n + f * lutIdentityEntry (idx + 1) n) <
      (510 * (n - 1)) * (v * 65536 + 32768) := by
    rw [ha_mul, Int.mul_add (510 * (n - 1)), hb1_mul, hb2_mul]
    omega
  have hlo_f := mul_lt_cancel_pos (by omega : 0 < 510 * (n - 1)) h510_lo
  have hhi_f := mul_lt_cancel_pos (by omega : 0 < 510 * (n - 1)) h510_hi
  omega

/-- 6-tetrahedra vertex-1 axis offsets (dr1, dg1, db1) matching `lib/media_lut.aln`. -/
def tetCorner1R (fr fg fb : Int) : Int := if fr ≥ fg then (if fr ≥ fb then 1 else 0) else 0
def tetCorner1G (fr fg fb : Int) : Int := if fr ≥ fg then 0 else (if fg ≥ fb then 1 else 0)
def tetCorner1B (fr fg fb : Int) : Int := if fr ≥ fg then (if fr ≥ fb then 0 else 1) else (if fg ≥ fb then 0 else 1)

/-- 6-tetrahedra vertex-2 axis offsets (dr2, dg2, db2) matching `lib/media_lut.aln`. -/
def tetCorner2R (fr fg fb : Int) : Int := if fr ≥ fg then 1 else (if fr ≥ fb then 1 else 0)
def tetCorner2G (fr fg fb : Int) : Int := if fr ≥ fg then (if fg ≥ fb then 1 else 0) else 1
def tetCorner2B (fr fg fb : Int) : Int := if fr ≥ fg then (if fg ≥ fb then 0 else 1) else (if fr ≥ fb then 0 else 1)

/-- P8 3D tetrahedral axis weight identity: across all 6 `(fr, fg, fb)` orderings, the summed
tetrahedral weight of corners stepping each axis equals that axis's exact fraction `fr`, `fg`, `fb`. -/
theorem p8_lut_tet_axis_weights (fr fg fb : Int)
    (hr0 : 0 ≤ fr) (hr1 : fr ≤ 256) (hg0 : 0 ≤ fg) (hg1 : fg ≤ 256) (hb0 : 0 ≤ fb) (hb1 : fb ≤ 256) :
    let w1 := media_geom_lut_tet_w1_typed fr fg fb
    let w2 := media_geom_lut_tet_w2_typed fr fg fb
    let w3 := media_geom_lut_tet_w3_typed fr fg fb
    w1 * tetCorner1R fr fg fb + w2 * tetCorner2R fr fg fb + w3 = fr ∧
    w1 * tetCorner1G fr fg fb + w2 * tetCorner2G fr fg fb + w3 = fg ∧
    w1 * tetCorner1B fr fg fb + w2 * tetCorner2B fr fg fb + w3 = fb := by
  dsimp only
  unfold media_geom_lut_tet_w1_typed media_geom_lut_tet_w2_typed media_geom_lut_tet_w3_typed
    tetCorner1R tetCorner1G tetCorner1B tetCorner2R tetCorner2G tetCorner2B
  have h1 : -1152921504606846976 ≤ (if fg > fb then fg else fb) ∧ (if fg > fb then fg else fb) < 1152921504606846976 := by
    split <;> omega
  have h2 : -1152921504606846976 ≤ (if fg < fb then fg else fb) ∧ (if fg < fb then fg else fb) < 1152921504606846976 := by
    split <;> omega
  rw [max2_eq fg fb (by omega) (by omega) (by omega) (by omega),
      min2_eq fg fb (by omega) (by omega) (by omega) (by omega),
      max2_eq fr _ (by omega) (by omega) h1.1 h1.2,
      min2_eq fr _ (by omega) (by omega) h2.1 h2.2]
  dsimp only
  have hhi_b : 0 ≤ (if fr > (if fg > fb then fg else fb) then fr else if fg > fb then fg else fb) ∧
      (if fr > (if fg > fb then fg else fb) then fr else if fg > fb then fg else fb) ≤ 256 := by
    split <;> try split <;> omega
  have hlo_b : 0 ≤ (if fr < (if fg < fb then fg else fb) then fr else if fg < fb then fg else fb) ∧
      (if fr < (if fg < fb then fg else fb) then fr else if fg < fb then fg else fb) ≤ 256 := by
    split <;> try split <;> omega
  have hhi_def :
      ((fr ≥ fg ∧ fg ≥ fb → (if fr > (if fg > fb then fg else fb) then fr else if fg > fb then fg else fb) = fr ∧
                            (if fr < (if fg < fb then fg else fb) then fr else if fg < fb then fg else fb) = fb) ∧
       (fr ≥ fg ∧ ¬(fg ≥ fb) ∧ fr ≥ fb → (if fr > (if fg > fb then fg else fb) then fr else if fg > fb then fg else fb) = fr ∧
                                          (if fr < (if fg < fb then fg else fb) then fr else if fg < fb then fg else fb) = fg) ∧
       (fr ≥ fg ∧ ¬(fr ≥ fb) → (if fr > (if fg > fb then fg else fb) then fr else if fg > fb then fg else fb) = fb ∧
                               (if fr < (if fg < fb then fg else fb) then fr else if fg < fb then fg else fb) = fg) ∧
       (¬(fr ≥ fg) ∧ fr ≥ fb → (if fr > (if fg > fb then fg else fb) then fr else if fg > fb then fg else fb) = fg ∧
                               (if fr < (if fg < fb then fg else fb) then fr else if fg < fb then fg else fb) = fb) ∧
       (¬(fr ≥ fg) ∧ ¬(fr ≥ fb) ∧ fg ≥ fb → (if fr > (if fg > fb then fg else fb) then fr else if fg > fb then fg else fb) = fg ∧
                                             (if fr < (if fg < fb then fg else fb) then fr else if fg < fb then fg else fb) = fr) ∧
       (¬(fr ≥ fg) ∧ ¬(fg ≥ fb) → (if fr > (if fg > fb then fg else fb) then fr else if fg > fb then fg else fb) = fb ∧
                                  (if fr < (if fg < fb then fg else fb) then fr else if fg < fb then fg else fb) = fr)) := by
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩ <;> intro hc <;> constructor <;> (split <;> try split <;> omega)
  revert hhi_b hlo_b hhi_def
  generalize (if fr > (if fg > fb then fg else fb) then fr else if fg > fb then fg else fb) = hi
  generalize (if fr < (if fg < fb then fg else fb) then fr else if fg < fb then fg else fb) = lo
  intro hhi_b hlo_b hhi_def
  rw [add_id fr fg (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id (fr + fg) fb (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id hi lo (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      sub_id (fr + fg + fb) (hi + lo) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      sub_id hi (fr + fg + fb - (hi + lo)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      sub_id (fr + fg + fb - (hi + lo)) lo (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  by_cases hrg : fr ≥ fg <;> by_cases hgb : fg ≥ fb <;> by_cases hrb : fr ≥ fb <;>
    simp only [hrg, hgb, hrb, ite_true, ite_false] <;> omega

/-- P8 full 3D tetrahedral identity exactness: for any `(r, g, b)` in `[0, 255]^3` and any grid
size `2 <= n <= 65`, full 4-corner 3D tetrahedral interpolation of an identity lattice using
`lut-tet-w0..w3` and the 6-tetrahedra corner selector returns `r` (and by symmetry `g`, `b`) identically. -/
theorem p8_lut_identity_3d_exact (r g b n : Int)
    (hr0 : 0 ≤ r) (hr1 : r ≤ 255) (hg0 : 0 ≤ g) (hg1 : g ≤ 255) (hb0 : 0 ≤ b) (hb1 : b ≤ 255)
    (hn0 : 2 ≤ n) (hn1 : n ≤ 65) :
    let pr := media_geom_lut_pos_typed r n; let ir := media_geom_lut_idx_typed pr n; let fr := media_geom_lut_frac_typed pr ir
    let pg := media_geom_lut_pos_typed g n; let ig := media_geom_lut_idx_typed pg n; let fg := media_geom_lut_frac_typed pg ig
    let pb := media_geom_lut_pos_typed b n; let ib := media_geom_lut_idx_typed pb n; let fb := media_geom_lut_frac_typed pb ib
    let w0 := media_geom_lut_tet_w0_typed fr fg fb
    let w1 := media_geom_lut_tet_w1_typed fr fg fb
    let w2 := media_geom_lut_tet_w2_typed fr fg fb
    let w3 := media_geom_lut_tet_w3_typed fr fg fb
    let c0 := lutIdentityEntry ir n
    let c1 := lutIdentityEntry (ir + tetCorner1R fr fg fb) n
    let c2 := lutIdentityEntry (ir + tetCorner2R fr fg fb) n
    let c3 := lutIdentityEntry (ir + 1) n
    media_geom_lut_tet_interp_typed w0 c0 w1 c1 w2 c2 w3 c3 = r := by
  dsimp only
  have hpr := p8_lut_pos_idx_frac_bounds r n hr0 hr1 hn0 hn1
  have hpg := p8_lut_pos_idx_frac_bounds g n hg0 hg1 hn0 hn1
  have hpb := p8_lut_pos_idx_frac_bounds b n hb0 hb1 hn0 hn1
  dsimp only at hpr hpg hpb
  have hws := p8_lut_tet_weights_sum (media_geom_lut_frac_typed (media_geom_lut_pos_typed r n) (media_geom_lut_idx_typed (media_geom_lut_pos_typed r n) n))
    (media_geom_lut_frac_typed (media_geom_lut_pos_typed g n) (media_geom_lut_idx_typed (media_geom_lut_pos_typed g n) n))
    (media_geom_lut_frac_typed (media_geom_lut_pos_typed b n) (media_geom_lut_idx_typed (media_geom_lut_pos_typed b n) n))
    hpr.2.2.2.1 hpr.2.2.2.2.1 hpg.2.2.2.1 hpg.2.2.2.2.1 hpb.2.2.2.1 hpb.2.2.2.2.1
  have hax := p8_lut_tet_axis_weights (media_geom_lut_frac_typed (media_geom_lut_pos_typed r n) (media_geom_lut_idx_typed (media_geom_lut_pos_typed r n) n))
    (media_geom_lut_frac_typed (media_geom_lut_pos_typed g n) (media_geom_lut_idx_typed (media_geom_lut_pos_typed g n) n))
    (media_geom_lut_frac_typed (media_geom_lut_pos_typed b n) (media_geom_lut_idx_typed (media_geom_lut_pos_typed b n) n))
    hpr.2.2.2.1 hpr.2.2.2.2.1 hpg.2.2.2.1 hpg.2.2.2.2.1 hpb.2.2.2.1 hpb.2.2.2.2.1
  have hid := p8_lut_identity_exact r n hr0 hr1 hn0 hn1
  dsimp only at hws hax hid
  revert hpr hws hax hid
  generalize media_geom_lut_pos_typed r n = pr
  intro hpr hws hax hid
  revert hpr hws hax hid
  generalize media_geom_lut_idx_typed pr n = ir
  intro hpr hws hax hid
  revert hpr hws hax hid
  generalize media_geom_lut_frac_typed pr ir = fr
  intro hpr hws hax hid
  revert hws hax
  generalize media_geom_lut_frac_typed (media_geom_lut_pos_typed g n) (media_geom_lut_idx_typed (media_geom_lut_pos_typed g n) n) = fg
  generalize media_geom_lut_frac_typed (media_geom_lut_pos_typed b n) (media_geom_lut_idx_typed (media_geom_lut_pos_typed b n) n) = fb
  intro hws hax
  have hc0_b : 0 ≤ lutIdentityEntry ir n ∧ lutIdentityEntry ir n ≤ 65280 := by
    unfold lutIdentityEntry
    have hq := Int.mul_ediv_add_emod (ir * 65280 + (n - 1) / 2) (n - 1)
    have hm0 : 0 ≤ (ir * 65280 + (n - 1) / 2) % (n - 1) := Int.emod_nonneg _ (by omega)
    have htop : ir * 65280 ≤ (n - 1) * 65280 := Int.mul_le_mul_of_nonneg_right (by omega) (by decide)
    refine ⟨Int.ediv_nonneg (by omega) (by omega), ?_⟩
    have hmul : (n - 1) * ((ir * 65280 + (n - 1) / 2) / (n - 1)) < (n - 1) * 65281 := by
      have hc : (n - 1) * 65281 = 65281 * (n - 1) := Int.mul_comm _ _; omega
    have := mul_lt_cancel_pos (by omega : 0 < n - 1) hmul; omega
  have hc1_b : 0 ≤ lutIdentityEntry (ir + 1) n ∧ lutIdentityEntry (ir + 1) n ≤ 65280 := by
    unfold lutIdentityEntry
    have hq := Int.mul_ediv_add_emod ((ir + 1) * 65280 + (n - 1) / 2) (n - 1)
    have hm0 : 0 ≤ ((ir + 1) * 65280 + (n - 1) / 2) % (n - 1) := Int.emod_nonneg _ (by omega)
    have htop : (ir + 1) * 65280 ≤ (n - 1) * 65280 := Int.mul_le_mul_of_nonneg_right (by omega) (by decide)
    refine ⟨Int.ediv_nonneg (by omega) (by omega), ?_⟩
    have hmul : (n - 1) * (((ir + 1) * 65280 + (n - 1) / 2) / (n - 1)) < (n - 1) * 65281 := by
      have hc : (n - 1) * 65281 = 65281 * (n - 1) := Int.mul_comm _ _; omega
    have := mul_lt_cancel_pos (by omega : 0 < n - 1) hmul; omega
  have hd1 : tetCorner1R fr fg fb = 0 ∨ tetCorner1R fr fg fb = 1 := by
    unfold tetCorner1R; by_cases h1 : fr ≥ fg <;> by_cases h2 : fr ≥ fb <;> simp [h1, h2]
  have hd2 : tetCorner2R fr fg fb = 0 ∨ tetCorner2R fr fg fb = 1 := by
    unfold tetCorner2R; by_cases h1 : fr ≥ fg <;> by_cases h2 : fr ≥ fb <;> simp [h1, h2]
  -- Evaluate both sides to pure Int sums and show they are algebraically identical!
  have hsum_eq :
      media_geom_lut_tet_w0_typed fr fg fb * lutIdentityEntry ir n +
      media_geom_lut_tet_w1_typed fr fg fb * lutIdentityEntry (ir + tetCorner1R fr fg fb) n +
      (media_geom_lut_tet_w2_typed fr fg fb * lutIdentityEntry (ir + tetCorner2R fr fg fb) n +
       media_geom_lut_tet_w3_typed fr fg fb * lutIdentityEntry (ir + 1) n) =
      (256 - fr) * lutIdentityEntry ir n + fr * lutIdentityEntry (ir + 1) n := by
    rcases hd1 with h1 | h1 <;> rcases hd2 with h2 | h2 <;> rw [h1, h2] at hax ⊢ <;>
      simp only [Int.add_zero, Int.mul_zero, Int.mul_one] at hax ⊢
    · have ha : (media_geom_lut_tet_w0_typed fr fg fb + media_geom_lut_tet_w1_typed fr fg fb + media_geom_lut_tet_w2_typed fr fg fb) * lutIdentityEntry ir n = (256 - fr) * lutIdentityEntry ir n := by
        congr 1; omega
      have hb : media_geom_lut_tet_w3_typed fr fg fb * lutIdentityEntry (ir + 1) n = fr * lutIdentityEntry (ir + 1) n := by
        congr 1; omega
      simp only [Int.add_mul] at ha; omega
    · have ha : (media_geom_lut_tet_w0_typed fr fg fb + media_geom_lut_tet_w1_typed fr fg fb) * lutIdentityEntry ir n = (256 - fr) * lutIdentityEntry ir n := by
        congr 1; omega
      have hb : (media_geom_lut_tet_w2_typed fr fg fb + media_geom_lut_tet_w3_typed fr fg fb) * lutIdentityEntry (ir + 1) n = fr * lutIdentityEntry (ir + 1) n := by
        congr 1; omega
      simp only [Int.add_mul] at ha hb; omega
    · have ha : (media_geom_lut_tet_w0_typed fr fg fb + media_geom_lut_tet_w2_typed fr fg fb) * lutIdentityEntry ir n = (256 - fr) * lutIdentityEntry ir n := by
        congr 1; omega
      have hb : (media_geom_lut_tet_w1_typed fr fg fb + media_geom_lut_tet_w3_typed fr fg fb) * lutIdentityEntry (ir + 1) n = fr * lutIdentityEntry (ir + 1) n := by
        congr 1; omega
      simp only [Int.add_mul] at ha hb; omega
    · have ha : media_geom_lut_tet_w0_typed fr fg fb * lutIdentityEntry ir n = (256 - fr) * lutIdentityEntry ir n := by
        congr 1; omega
      have hb : (media_geom_lut_tet_w1_typed fr fg fb + media_geom_lut_tet_w2_typed fr fg fb + media_geom_lut_tet_w3_typed fr fg fb) * lutIdentityEntry (ir + 1) n = fr * lutIdentityEntry (ir + 1) n := by
        congr 1; omega
      simp only [Int.add_mul] at hb; omega
  have hc1_v : 0 ≤ lutIdentityEntry (ir + tetCorner1R fr fg fb) n ∧ lutIdentityEntry (ir + tetCorner1R fr fg fb) n ≤ 65280 := by
    rcases hd1 with h1 | h1
    · rw [h1, Int.add_zero]; exact hc0_b
    · rw [h1]; exact hc1_b
  have hc2_v : 0 ≤ lutIdentityEntry (ir + tetCorner2R fr fg fb) n ∧ lutIdentityEntry (ir + tetCorner2R fr fg fb) n ≤ 65280 := by
    rcases hd2 with h2 | h2
    · rw [h2, Int.add_zero]; exact hc0_b
    · rw [h2]; exact hc1_b
  have hm0 : 0 ≤ media_geom_lut_tet_w0_typed fr fg fb * lutIdentityEntry ir n ∧
             media_geom_lut_tet_w0_typed fr fg fb * lutIdentityEntry ir n ≤ media_geom_lut_tet_w0_typed fr fg fb * 65280 :=
    ⟨Int.mul_nonneg hws.1 hc0_b.1, Int.mul_le_mul_of_nonneg_left hc0_b.2 hws.1⟩
  have hm1 : 0 ≤ media_geom_lut_tet_w1_typed fr fg fb * lutIdentityEntry (ir + tetCorner1R fr fg fb) n ∧
             media_geom_lut_tet_w1_typed fr fg fb * lutIdentityEntry (ir + tetCorner1R fr fg fb) n ≤ media_geom_lut_tet_w1_typed fr fg fb * 65280 :=
    ⟨Int.mul_nonneg hws.2.1 hc1_v.1, Int.mul_le_mul_of_nonneg_left hc1_v.2 hws.2.1⟩
  have hm2 : 0 ≤ media_geom_lut_tet_w2_typed fr fg fb * lutIdentityEntry (ir + tetCorner2R fr fg fb) n ∧
             media_geom_lut_tet_w2_typed fr fg fb * lutIdentityEntry (ir + tetCorner2R fr fg fb) n ≤ media_geom_lut_tet_w2_typed fr fg fb * 65280 :=
    ⟨Int.mul_nonneg hws.2.2.1 hc2_v.1, Int.mul_le_mul_of_nonneg_left hc2_v.2 hws.2.2.1⟩
  have hm3 : 0 ≤ media_geom_lut_tet_w3_typed fr fg fb * lutIdentityEntry (ir + 1) n ∧
             media_geom_lut_tet_w3_typed fr fg fb * lutIdentityEntry (ir + 1) n ≤ media_geom_lut_tet_w3_typed fr fg fb * 65280 :=
    ⟨Int.mul_nonneg hws.2.2.2.1 hc1_b.1, Int.mul_le_mul_of_nonneg_left hc1_b.2 hws.2.2.2.1⟩
  unfold media_geom_lut_tet_interp_typed at hid ⊢
  rw [mul_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      mul_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      mul_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      mul_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id (media_geom_lut_tet_w0_typed fr fg fb * lutIdentityEntry ir n) _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id (media_geom_lut_tet_w2_typed fr fg fb * lutIdentityEntry (ir + tetCorner2R fr fg fb) n) _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id (media_geom_lut_tet_w0_typed fr fg fb * lutIdentityEntry ir n + media_geom_lut_tet_w1_typed fr fg fb * lutIdentityEntry (ir + tetCorner1R fr fg fb) n) _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      hsum_eq]
  have hf0 : 0 ≤ (256 - fr) * lutIdentityEntry ir n ∧ (256 - fr) * lutIdentityEntry ir n ≤ (256 - fr) * 65280 :=
    ⟨Int.mul_nonneg (by omega) hc0_b.1, Int.mul_le_mul_of_nonneg_left hc0_b.2 (by omega)⟩
  have hf1 : 0 ≤ fr * lutIdentityEntry (ir + 1) n ∧ fr * lutIdentityEntry (ir + 1) n ≤ fr * 65280 :=
    ⟨Int.mul_nonneg (by omega) hc1_b.1, Int.mul_le_mul_of_nonneg_left hc1_b.2 (by omega)⟩
  rw [mul_id (256 - fr) (lutIdentityEntry ir n) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      mul_id fr (lutIdentityEntry (ir + 1) n) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      mul_id 0 0 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide),
      show aFxAddInt (0 * 0) (0 * 0) = 0 by decide,
      add_id ((256 - fr) * lutIdentityEntry ir n) (fr * lutIdentityEntry (ir + 1) n) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id _ 0 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega), Int.add_zero] at hid
  exact hid

/-- Exact rational Q8 numerator of an affine function `F(r,g,b) = (ar*r + ag*g + ab*b + a0) / D`
evaluated at grid corner `(ir, ig, ib)` of an `n`-point cube (common denominator `D * (n - 1)`):
`256 * (ar * 255 * ir + ag * 255 * ig + ab * 255 * ib + a0 * (n - 1))`. -/
def affineCornerQ8Num (ar ag ab a0 n ir ig ib : Int) : Int :=
  256 * (ar * (255 * ir) + ag * (255 * ig) + ab * (255 * ib) + a0 * (n - 1))

/-- P8 unclipped 3D affine accuracy (true rational common denominator `D > 0`, true `±0.5` Q8
lattice rounding, full 6-tetrahedra corner selection, and full lattice-position quantization):
for ANY affine function `F(r,g,b) = (ar*r + ag*g + ab*b + a0) / D` bounded in `[0, 255]` on the
cube (`|ar| + |ag| + |ab| ≤ D`) whose lattice entries `c0..c3` are rounded to nearest Q8 integer
without clipping (`-Dn ≤ 2 * (Dn * c_k - Q_k) ≤ Dn` where `Dn = D * (n - 1)`), 3D tetrahedral
interpolation at `(r, g, b)` reproduces `F(r, g, b)` strictly within `1`! -/
theorem p8_lut_affine_within_one (ar ag ab a0 D r g b n c0 c1 c2 c3 : Int)
    (hD : 0 < D) (hlip : Int.natAbs ar + Int.natAbs ag + Int.natAbs ab ≤ D)
    (hr0 : 0 ≤ r) (hr1 : r ≤ 255) (hg0 : 0 ≤ g) (hg1 : g ≤ 255) (hb0 : 0 ≤ b) (hb1 : b ≤ 255)
    (hn0 : 2 ≤ n) (hn1 : n ≤ 65)
    (hc0 : 0 ≤ c0 ∧ c0 ≤ 65280) (hc1 : 0 ≤ c1 ∧ c1 ≤ 65280)
    (hc2 : 0 ≤ c2 ∧ c2 ≤ 65280) (hc3 : 0 ≤ c3 ∧ c3 ≤ 65280)
    (he0 : let pr := media_geom_lut_pos_typed r n; let ir := media_geom_lut_idx_typed pr n
           let pg := media_geom_lut_pos_typed g n; let ig := media_geom_lut_idx_typed pg n
           let pb := media_geom_lut_pos_typed b n; let ib := media_geom_lut_idx_typed pb n
           let dn := D * (n - 1)
           (-dn ≤ 2 * (dn * c0 - affineCornerQ8Num ar ag ab a0 n ir ig ib) ∧
            2 * (dn * c0 - affineCornerQ8Num ar ag ab a0 n ir ig ib) ≤ dn))
    (he1 : let pr := media_geom_lut_pos_typed r n; let ir := media_geom_lut_idx_typed pr n; let fr := media_geom_lut_frac_typed pr ir
           let pg := media_geom_lut_pos_typed g n; let ig := media_geom_lut_idx_typed pg n; let fg := media_geom_lut_frac_typed pg ig
           let pb := media_geom_lut_pos_typed b n; let ib := media_geom_lut_idx_typed pb n; let fb := media_geom_lut_frac_typed pb ib
           let dn := D * (n - 1)
           let q1 := affineCornerQ8Num ar ag ab a0 n (ir + tetCorner1R fr fg fb) (ig + tetCorner1G fr fg fb) (ib + tetCorner1B fr fg fb)
           (-dn ≤ 2 * (dn * c1 - q1) ∧ 2 * (dn * c1 - q1) ≤ dn))
    (he2 : let pr := media_geom_lut_pos_typed r n; let ir := media_geom_lut_idx_typed pr n; let fr := media_geom_lut_frac_typed pr ir
           let pg := media_geom_lut_pos_typed g n; let ig := media_geom_lut_idx_typed pg n; let fg := media_geom_lut_frac_typed pg ig
           let pb := media_geom_lut_pos_typed b n; let ib := media_geom_lut_idx_typed pb n; let fb := media_geom_lut_frac_typed pb ib
           let dn := D * (n - 1)
           let q2 := affineCornerQ8Num ar ag ab a0 n (ir + tetCorner2R fr fg fb) (ig + tetCorner2G fr fg fb) (ib + tetCorner2B fr fg fb)
           (-dn ≤ 2 * (dn * c2 - q2) ∧ 2 * (dn * c2 - q2) ≤ dn))
    (he3 : let pr := media_geom_lut_pos_typed r n; let ir := media_geom_lut_idx_typed pr n
           let pg := media_geom_lut_pos_typed g n; let ig := media_geom_lut_idx_typed pg n
           let pb := media_geom_lut_pos_typed b n; let ib := media_geom_lut_idx_typed pb n
           let dn := D * (n - 1)
           let q3 := affineCornerQ8Num ar ag ab a0 n (ir + 1) (ig + 1) (ib + 1)
           (-dn ≤ 2 * (dn * c3 - q3) ∧ 2 * (dn * c3 - q3) ≤ dn)) :
    let pr := media_geom_lut_pos_typed r n; let ir := media_geom_lut_idx_typed pr n; let fr := media_geom_lut_frac_typed pr ir
    let pg := media_geom_lut_pos_typed g n; let ig := media_geom_lut_idx_typed pg n; let fg := media_geom_lut_frac_typed pg ig
    let pb := media_geom_lut_pos_typed b n; let ib := media_geom_lut_idx_typed pb n; let fb := media_geom_lut_frac_typed pb ib
    let w0 := media_geom_lut_tet_w0_typed fr fg fb
    let w1 := media_geom_lut_tet_w1_typed fr fg fb
    let w2 := media_geom_lut_tet_w2_typed fr fg fb
    let w3 := media_geom_lut_tet_w3_typed fr fg fb
    let out := media_geom_lut_tet_interp_typed w0 c0 w1 c1 w2 c2 w3 c3
    let fnum := ar * r + ag * g + ab * b + a0
    (0 ≤ out ∧ out ≤ 255 ∧ -D ≤ D * out - fnum ∧ D * out - fnum ≤ D) := by
  dsimp only
  dsimp only at he0 he1 he2 he3
  have hpr := p8_lut_pos_idx_frac_bounds r n hr0 hr1 hn0 hn1
  have hpg := p8_lut_pos_idx_frac_bounds g n hg0 hg1 hn0 hn1
  have hpb := p8_lut_pos_idx_frac_bounds b n hb0 hb1 hn0 hn1
  dsimp only at hpr hpg hpb
  have hws := p8_lut_tet_weights_sum _ _ _ hpr.2.2.2.1 hpr.2.2.2.2.1 hpg.2.2.2.1 hpg.2.2.2.2.1 hpb.2.2.2.1 hpb.2.2.2.2.1
  have hax := p8_lut_tet_axis_weights _ _ _ hpr.2.2.2.1 hpr.2.2.2.2.1 hpg.2.2.2.1 hpg.2.2.2.2.1 hpb.2.2.2.1 hpb.2.2.2.2.1
  dsimp only at hws hax
  revert he0 he1 he2 he3 hpr hpg hpb hws hax
  generalize media_geom_lut_pos_typed r n = pr
  generalize media_geom_lut_pos_typed g n = pg
  generalize media_geom_lut_pos_typed b n = pb
  intro he0 he1 he2 he3 hpr hpg hpb hws hax
  revert he0 he1 he2 he3 hpr hpg hpb hws hax
  generalize media_geom_lut_idx_typed pr n = ir
  generalize media_geom_lut_idx_typed pg n = ig
  generalize media_geom_lut_idx_typed pb n = ib
  intro he0 he1 he2 he3 hpr hpg hpb hws hax
  revert he0 he1 he2 he3 hpr hpg hpb hws hax
  generalize media_geom_lut_frac_typed pr ir = fr
  generalize media_geom_lut_frac_typed pg ig = fg
  generalize media_geom_lut_frac_typed pb ib = fb
  intro he0 he1 he2 he3 hpr hpg hpb hws hax
  -- Evaluate media_geom_lut_tet_interp_typed cleanly with zero wrap
  unfold media_geom_lut_tet_interp_typed
  have hm0 : 0 ≤ media_geom_lut_tet_w0_typed fr fg fb * c0 ∧ media_geom_lut_tet_w0_typed fr fg fb * c0 ≤ media_geom_lut_tet_w0_typed fr fg fb * 65280 :=
    ⟨Int.mul_nonneg hws.1 hc0.1, Int.mul_le_mul_of_nonneg_left hc0.2 hws.1⟩
  have hm1 : 0 ≤ media_geom_lut_tet_w1_typed fr fg fb * c1 ∧ media_geom_lut_tet_w1_typed fr fg fb * c1 ≤ media_geom_lut_tet_w1_typed fr fg fb * 65280 :=
    ⟨Int.mul_nonneg hws.2.1 hc1.1, Int.mul_le_mul_of_nonneg_left hc1.2 hws.2.1⟩
  have hm2 : 0 ≤ media_geom_lut_tet_w2_typed fr fg fb * c2 ∧ media_geom_lut_tet_w2_typed fr fg fb * c2 ≤ media_geom_lut_tet_w2_typed fr fg fb * 65280 :=
    ⟨Int.mul_nonneg hws.2.2.1 hc2.1, Int.mul_le_mul_of_nonneg_left hc2.2 hws.2.2.1⟩
  have hm3 : 0 ≤ media_geom_lut_tet_w3_typed fr fg fb * c3 ∧ media_geom_lut_tet_w3_typed fr fg fb * c3 ≤ media_geom_lut_tet_w3_typed fr fg fb * 65280 :=
    ⟨Int.mul_nonneg hws.2.2.2.1 hc3.1, Int.mul_le_mul_of_nonneg_left hc3.2 hws.2.2.2.1⟩
  rw [mul_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      mul_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      mul_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      mul_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id (media_geom_lut_tet_w0_typed fr fg fb * c0) _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id (media_geom_lut_tet_w2_typed fr fg fb * c2) _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id (media_geom_lut_tet_w0_typed fr fg fb * c0 + media_geom_lut_tet_w1_typed fr fg fb * c1)
             (media_geom_lut_tet_w2_typed fr fg fb * c2 + media_geom_lut_tet_w3_typed fr fg fb * c3)
             (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id _ 32768 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      shr_id _ 16 65536 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)]
  -- Step 1: exact tetrahedral affine identity: sum w_k * Q_k = 256 * (ar*255*pr + ag*255*pg + ab*255*pb + a0*(n-1)*256)
  have hdn0 : 0 < D * (n - 1) := Int.mul_pos hD (by omega)
  have htet_exact :
      media_geom_lut_tet_w0_typed fr fg fb * affineCornerQ8Num ar ag ab a0 n ir ig ib +
      media_geom_lut_tet_w1_typed fr fg fb * affineCornerQ8Num ar ag ab a0 n (ir + tetCorner1R fr fg fb) (ig + tetCorner1G fr fg fb) (ib + tetCorner1B fr fg fb) +
      media_geom_lut_tet_w2_typed fr fg fb * affineCornerQ8Num ar ag ab a0 n (ir + tetCorner2R fr fg fb) (ig + tetCorner2G fr fg fb) (ib + tetCorner2B fr fg fb) +
      media_geom_lut_tet_w3_typed fr fg fb * affineCornerQ8Num ar ag ab a0 n (ir + 1) (ig + 1) (ib + 1) =
      256 * (ar * (255 * pr) + ag * (255 * pg) + ab * (255 * pb) + 256 * (a0 * (n - 1))) := by
    unfold affineCornerQ8Num
    have hwr : media_geom_lut_tet_w0_typed fr fg fb * ir +
        media_geom_lut_tet_w1_typed fr fg fb * (ir + tetCorner1R fr fg fb) +
        media_geom_lut_tet_w2_typed fr fg fb * (ir + tetCorner2R fr fg fb) +
        media_geom_lut_tet_w3_typed fr fg fb * (ir + 1) = pr := by
      have : ir * 256 + fr = pr := hpr.2.2.2.2.2.1
      rw [Int.mul_add, Int.mul_add, Int.mul_add, Int.mul_one]
      have hs : (media_geom_lut_tet_w0_typed fr fg fb + media_geom_lut_tet_w1_typed fr fg fb +
                 media_geom_lut_tet_w2_typed fr fg fb + media_geom_lut_tet_w3_typed fr fg fb) * ir = 256 * ir := by
        rw [hws.2.2.2.2]
      rw [Int.add_mul, Int.add_mul, Int.add_mul] at hs
      have hc : 256 * ir = ir * 256 := Int.mul_comm _ _
      omega
    have hwg : media_geom_lut_tet_w0_typed fr fg fb * ig +
        media_geom_lut_tet_w1_typed fr fg fb * (ig + tetCorner1G fr fg fb) +
        media_geom_lut_tet_w2_typed fr fg fb * (ig + tetCorner2G fr fg fb) +
        media_geom_lut_tet_w3_typed fr fg fb * (ig + 1) = pg := by
      have : ig * 256 + fg = pg := hpg.2.2.2.2.2.1
      rw [Int.mul_add, Int.mul_add, Int.mul_add, Int.mul_one]
      have hs : (media_geom_lut_tet_w0_typed fr fg fb + media_geom_lut_tet_w1_typed fr fg fb +
                 media_geom_lut_tet_w2_typed fr fg fb + media_geom_lut_tet_w3_typed fr fg fb) * ig = 256 * ig := by
        rw [hws.2.2.2.2]
      rw [Int.add_mul, Int.add_mul, Int.add_mul] at hs
      have hc : 256 * ig = ig * 256 := Int.mul_comm _ _
      omega
    have hwb : media_geom_lut_tet_w0_typed fr fg fb * ib +
        media_geom_lut_tet_w1_typed fr fg fb * (ib + tetCorner1B fr fg fb) +
        media_geom_lut_tet_w2_typed fr fg fb * (ib + tetCorner2B fr fg fb) +
        media_geom_lut_tet_w3_typed fr fg fb * (ib + 1) = pb := by
      have : ib * 256 + fb = pb := hpb.2.2.2.2.2.1
      rw [Int.mul_add, Int.mul_add, Int.mul_add, Int.mul_one]
      have hs : (media_geom_lut_tet_w0_typed fr fg fb + media_geom_lut_tet_w1_typed fr fg fb +
                 media_geom_lut_tet_w2_typed fr fg fb + media_geom_lut_tet_w3_typed fr fg fb) * ib = 256 * ib := by
        rw [hws.2.2.2.2]
      rw [Int.add_mul, Int.add_mul, Int.add_mul] at hs
      have hc : 256 * ib = ib * 256 := Int.mul_comm _ _
      omega
    have ha0s : (media_geom_lut_tet_w0_typed fr fg fb + media_geom_lut_tet_w1_typed fr fg fb +
        media_geom_lut_tet_w2_typed fr fg fb + media_geom_lut_tet_w3_typed fr fg fb) * (a0 * (n - 1)) =
        256 * (a0 * (n - 1)) := by rw [hws.2.2.2.2]
    rw [Int.add_mul, Int.add_mul, Int.add_mul] at ha0s
    have hr_fac : ar * (255 * pr) = media_geom_lut_tet_w0_typed fr fg fb * (ar * (255 * ir)) +
        media_geom_lut_tet_w1_typed fr fg fb * (ar * (255 * (ir + tetCorner1R fr fg fb))) +
        media_geom_lut_tet_w2_typed fr fg fb * (ar * (255 * (ir + tetCorner2R fr fg fb))) +
        media_geom_lut_tet_w3_typed fr fg fb * (ar * (255 * (ir + 1))) := by
      rw [← hwr, Int.mul_add 255, Int.mul_add 255, Int.mul_add 255,
          Int.mul_add ar, Int.mul_add ar, Int.mul_add ar]
      have e0 : ar * (255 * (media_geom_lut_tet_w0_typed fr fg fb * ir)) = media_geom_lut_tet_w0_typed fr fg fb * (ar * (255 * ir)) := by
        rw [Int.mul_left_comm 255, Int.mul_left_comm ar]
      have e1 : ar * (255 * (media_geom_lut_tet_w1_typed fr fg fb * (ir + tetCorner1R fr fg fb))) = media_geom_lut_tet_w1_typed fr fg fb * (ar * (255 * (ir + tetCorner1R fr fg fb))) := by
        rw [Int.mul_left_comm 255, Int.mul_left_comm ar]
      have e2 : ar * (255 * (media_geom_lut_tet_w2_typed fr fg fb * (ir + tetCorner2R fr fg fb))) = media_geom_lut_tet_w2_typed fr fg fb * (ar * (255 * (ir + tetCorner2R fr fg fb))) := by
        rw [Int.mul_left_comm 255, Int.mul_left_comm ar]
      have e3 : ar * (255 * (media_geom_lut_tet_w3_typed fr fg fb * (ir + 1))) = media_geom_lut_tet_w3_typed fr fg fb * (ar * (255 * (ir + 1))) := by
        rw [Int.mul_left_comm 255, Int.mul_left_comm ar]
      rw [e0, e1, e2, e3]
    have hg_fac : ag * (255 * pg) = media_geom_lut_tet_w0_typed fr fg fb * (ag * (255 * ig)) +
        media_geom_lut_tet_w1_typed fr fg fb * (ag * (255 * (ig + tetCorner1G fr fg fb))) +
        media_geom_lut_tet_w2_typed fr fg fb * (ag * (255 * (ig + tetCorner2G fr fg fb))) +
        media_geom_lut_tet_w3_typed fr fg fb * (ag * (255 * (ig + 1))) := by
      rw [← hwg, Int.mul_add 255, Int.mul_add 255, Int.mul_add 255,
          Int.mul_add ag, Int.mul_add ag, Int.mul_add ag]
      have e0 : ag * (255 * (media_geom_lut_tet_w0_typed fr fg fb * ig)) = media_geom_lut_tet_w0_typed fr fg fb * (ag * (255 * ig)) := by
        rw [Int.mul_left_comm 255, Int.mul_left_comm ag]
      have e1 : ag * (255 * (media_geom_lut_tet_w1_typed fr fg fb * (ig + tetCorner1G fr fg fb))) = media_geom_lut_tet_w1_typed fr fg fb * (ag * (255 * (ig + tetCorner1G fr fg fb))) := by
        rw [Int.mul_left_comm 255, Int.mul_left_comm ag]
      have e2 : ag * (255 * (media_geom_lut_tet_w2_typed fr fg fb * (ig + tetCorner2G fr fg fb))) = media_geom_lut_tet_w2_typed fr fg fb * (ag * (255 * (ig + tetCorner2G fr fg fb))) := by
        rw [Int.mul_left_comm 255, Int.mul_left_comm ag]
      have e3 : ag * (255 * (media_geom_lut_tet_w3_typed fr fg fb * (ig + 1))) = media_geom_lut_tet_w3_typed fr fg fb * (ag * (255 * (ig + 1))) := by
        rw [Int.mul_left_comm 255, Int.mul_left_comm ag]
      rw [e0, e1, e2, e3]
    have hb_fac : ab * (255 * pb) = media_geom_lut_tet_w0_typed fr fg fb * (ab * (255 * ib)) +
        media_geom_lut_tet_w1_typed fr fg fb * (ab * (255 * (ib + tetCorner1B fr fg fb))) +
        media_geom_lut_tet_w2_typed fr fg fb * (ab * (255 * (ib + tetCorner2B fr fg fb))) +
        media_geom_lut_tet_w3_typed fr fg fb * (ab * (255 * (ib + 1))) := by
      rw [← hwb, Int.mul_add 255, Int.mul_add 255, Int.mul_add 255,
          Int.mul_add ab, Int.mul_add ab, Int.mul_add ab]
      have e0 : ab * (255 * (media_geom_lut_tet_w0_typed fr fg fb * ib)) = media_geom_lut_tet_w0_typed fr fg fb * (ab * (255 * ib)) := by
        rw [Int.mul_left_comm 255, Int.mul_left_comm ab]
      have e1 : ab * (255 * (media_geom_lut_tet_w1_typed fr fg fb * (ib + tetCorner1B fr fg fb))) = media_geom_lut_tet_w1_typed fr fg fb * (ab * (255 * (ib + tetCorner1B fr fg fb))) := by
        rw [Int.mul_left_comm 255, Int.mul_left_comm ab]
      have e2 : ab * (255 * (media_geom_lut_tet_w2_typed fr fg fb * (ib + tetCorner2B fr fg fb))) = media_geom_lut_tet_w2_typed fr fg fb * (ab * (255 * (ib + tetCorner2B fr fg fb))) := by
        rw [Int.mul_left_comm 255, Int.mul_left_comm ab]
      have e3 : ab * (255 * (media_geom_lut_tet_w3_typed fr fg fb * (ib + 1))) = media_geom_lut_tet_w3_typed fr fg fb * (ab * (255 * (ib + 1))) := by
        rw [Int.mul_left_comm 255, Int.mul_left_comm ab]
      rw [e0, e1, e2, e3]
    rw [hr_fac, hg_fac, hb_fac, ← ha0s]
    simp only [Int.mul_add, Int.add_mul]
    have t0 : ∀ x, media_geom_lut_tet_w0_typed fr fg fb * (256 * x) = 256 * (media_geom_lut_tet_w0_typed fr fg fb * x) :=
      fun x => Int.mul_left_comm _ 256 x
    have t1 : ∀ x, media_geom_lut_tet_w1_typed fr fg fb * (256 * x) = 256 * (media_geom_lut_tet_w1_typed fr fg fb * x) :=
      fun x => Int.mul_left_comm _ 256 x
    have t2 : ∀ x, media_geom_lut_tet_w2_typed fr fg fb * (256 * x) = 256 * (media_geom_lut_tet_w2_typed fr fg fb * x) :=
      fun x => Int.mul_left_comm _ 256 x
    have t3 : ∀ x, media_geom_lut_tet_w3_typed fr fg fb * (256 * x) = 256 * (media_geom_lut_tet_w3_typed fr fg fb * x) :=
      fun x => Int.mul_left_comm _ 256 x
    simp only [t0, t1, t2, t3]
    omega
  -- Step 2: vertex rounding error |2*(dn * S - Q_tet)| <= 256 * dn
  have hvr_err :
      -(256 * (D * (n - 1))) ≤
        2 * (D * (n - 1) * (media_geom_lut_tet_w0_typed fr fg fb * c0 + media_geom_lut_tet_w1_typed fr fg fb * c1 +
          (media_geom_lut_tet_w2_typed fr fg fb * c2 + media_geom_lut_tet_w3_typed fr fg fb * c3)) -
          256 * (ar * (255 * pr) + ag * (255 * pg) + ab * (255 * pb) + 256 * (a0 * (n - 1)))) ∧
      2 * (D * (n - 1) * (media_geom_lut_tet_w0_typed fr fg fb * c0 + media_geom_lut_tet_w1_typed fr fg fb * c1 +
          (media_geom_lut_tet_w2_typed fr fg fb * c2 + media_geom_lut_tet_w3_typed fr fg fb * c3)) -
          256 * (ar * (255 * pr) + ag * (255 * pg) + ab * (255 * pb) + 256 * (a0 * (n - 1)))) ≤
        256 * (D * (n - 1)) := by
    rw [← htet_exact]
    have d0l := Int.mul_le_mul_of_nonneg_left he0.1 hws.1
    have d0h := Int.mul_le_mul_of_nonneg_left he0.2 hws.1
    have d1l := Int.mul_le_mul_of_nonneg_left he1.1 hws.2.1
    have d1h := Int.mul_le_mul_of_nonneg_left he1.2 hws.2.1
    have d2l := Int.mul_le_mul_of_nonneg_left he2.1 hws.2.2.1
    have d2h := Int.mul_le_mul_of_nonneg_left he2.2 hws.2.2.1
    have d3l := Int.mul_le_mul_of_nonneg_left he3.1 hws.2.2.2.1
    have d3h := Int.mul_le_mul_of_nonneg_left he3.2 hws.2.2.2.1
    have hsum_lo : media_geom_lut_tet_w0_typed fr fg fb * -(D * (n - 1)) +
        media_geom_lut_tet_w1_typed fr fg fb * -(D * (n - 1)) +
        media_geom_lut_tet_w2_typed fr fg fb * -(D * (n - 1)) +
        media_geom_lut_tet_w3_typed fr fg fb * -(D * (n - 1)) = -(256 * (D * (n - 1))) := by
      rw [← Int.add_mul, ← Int.add_mul, ← Int.add_mul, hws.2.2.2.2, Int.mul_neg]
    have hsum_hi : media_geom_lut_tet_w0_typed fr fg fb * (D * (n - 1)) +
        media_geom_lut_tet_w1_typed fr fg fb * (D * (n - 1)) +
        media_geom_lut_tet_w2_typed fr fg fb * (D * (n - 1)) +
        media_geom_lut_tet_w3_typed fr fg fb * (D * (n - 1)) = 256 * (D * (n - 1)) := by
      rw [← Int.add_mul, ← Int.add_mul, ← Int.add_mul, hws.2.2.2.2]
    have e0 : ∀ w c q, w * (2 * (D * (n - 1) * c - q)) = 2 * (D * (n - 1) * (w * c) - w * q) := by
      intro w c q
      rw [Int.mul_left_comm w 2, Int.mul_sub w, Int.mul_left_comm w (D * (n - 1)) c]
    rw [e0] at d0l d0h d1l d1h d2l d2h d3l d3h
    simp only [Int.mul_add]
    omega
  -- Step 3: position quantization error |255*p_axis - v_axis*(n-1)*256| <= 127 on each axis
  have hperr : ∀ v p : Int, p = (v * (n - 1) * 256 + 127) / 255 →
      -127 ≤ 255 * p - v * (n - 1) * 256 ∧ 255 * p - v * (n - 1) * 256 ≤ 127 := by
    intro v p hp; rw [hp]
    have hq := Int.mul_ediv_add_emod (v * (n - 1) * 256 + 127) 255
    have hm0 : 0 ≤ (v * (n - 1) * 256 + 127) % 255 := Int.emod_nonneg _ (by decide)
    have hm1 : (v * (n - 1) * 256 + 127) % 255 < 255 := Int.emod_lt_of_pos _ (by decide)
    omega
  have herr_r := hperr r pr hpr.1
  have herr_g := hperr g pg hpg.1
  have herr_b := hperr b pb hpb.1
  have habs_mul : ∀ a x : Int, -127 ≤ x → x ≤ 127 →
      -127 * (Int.natAbs a : Int) ≤ a * x ∧ a * x ≤ 127 * (Int.natAbs a : Int) := by
    intro a x hx0 hx1
    by_cases ha : 0 ≤ a
    · have haeq : (Int.natAbs a : Int) = a := Int.natAbs_of_nonneg ha
      rw [haeq]
      have h1 := Int.mul_le_mul_of_nonneg_left hx0 ha
      have h2 := Int.mul_le_mul_of_nonneg_left hx1 ha
      have c1 : a * (-127) = -127 * a := Int.mul_comm _ _
      have c2 : a * 127 = 127 * a := Int.mul_comm _ _
      omega
    · have haeq : (Int.natAbs a : Int) = -a := by omega
      rw [haeq]
      have h1 := Int.mul_le_mul_of_nonneg_left hx0 (by omega : 0 ≤ -a)
      have h2 := Int.mul_le_mul_of_nonneg_left hx1 (by omega : 0 ≤ -a)
      have c1 : (-a) * (-127) = 127 * a := by rw [Int.neg_mul, Int.mul_neg, Int.neg_neg, Int.mul_comm]
      have c2 : (-a) * 127 = -(127 * a) := by rw [Int.neg_mul, Int.mul_comm]
      have c3 : (-a) * x = -(a * x) := Int.neg_mul a x
      omega
  have hpr_b := habs_mul ar (255 * pr - r * (n - 1) * 256) herr_r.1 herr_r.2
  have hpg_b := habs_mul ag (255 * pg - g * (n - 1) * 256) herr_g.1 herr_g.2
  have hpb_b := habs_mul ab (255 * pb - b * (n - 1) * 256) herr_b.1 herr_b.2
  have hpos_diff :
      256 * (ar * (255 * pr) + ag * (255 * pg) + ab * (255 * pb) + 256 * (a0 * (n - 1))) -
      65536 * ((n - 1) * (ar * r + ag * g + ab * b + a0)) =
      256 * (ar * (255 * pr - r * (n - 1) * 256) + ag * (255 * pg - g * (n - 1) * 256) +
             ab * (255 * pb - b * (n - 1) * 256)) := by
    have e1 : ar * (255 * pr - r * (n - 1) * 256) = ar * (255 * pr) - 256 * ((n - 1) * (ar * r)) := by
      rw [Int.mul_sub]
      have : ar * (r * (n - 1) * 256) = 256 * ((n - 1) * (ar * r)) := by
        rw [Int.mul_comm (r * (n - 1)) 256, Int.mul_left_comm ar 256, Int.mul_comm r (n - 1), Int.mul_left_comm ar (n - 1)]
      rw [this]
    have e2 : ag * (255 * pg - g * (n - 1) * 256) = ag * (255 * pg) - 256 * ((n - 1) * (ag * g)) := by
      rw [Int.mul_sub]
      have : ag * (g * (n - 1) * 256) = 256 * ((n - 1) * (ag * g)) := by
        rw [Int.mul_comm (g * (n - 1)) 256, Int.mul_left_comm ag 256, Int.mul_comm g (n - 1), Int.mul_left_comm ag (n - 1)]
      rw [this]
    have e3 : ab * (255 * pb - b * (n - 1) * 256) = ab * (255 * pb) - 256 * ((n - 1) * (ab * b)) := by
      rw [Int.mul_sub]
      have : ab * (b * (n - 1) * 256) = 256 * ((n - 1) * (ab * b)) := by
        rw [Int.mul_comm (b * (n - 1)) 256, Int.mul_left_comm ab 256, Int.mul_comm b (n - 1), Int.mul_left_comm ab (n - 1)]
      rw [this]
    have e4 : 65536 * ((n - 1) * (ar * r + ag * g + ab * b + a0)) =
        256 * (256 * ((n - 1) * (ar * r)) + 256 * ((n - 1) * (ag * g)) +
               256 * ((n - 1) * (ab * b)) + 256 * (a0 * (n - 1))) := by
      simp only [Int.mul_add]
      have ha0 : (n - 1) * a0 = a0 * (n - 1) := Int.mul_comm _ _
      rw [ha0]; omega
    rw [e1, e2, e3, e4]; omega
  -- Combine vertex error (<= 256*dn), position error (<= 2*256*127*D <= 65024*dn), and >>16 rounding (<= 65536*dn):
  have hD_le_dn : D ≤ D * (n - 1) := by
    have := Int.mul_le_mul_of_nonneg_left (by omega : 1 ≤ n - 1) (by omega : 0 ≤ D)
    omega
  have hpos_b : -(256 * 127 * D) ≤
      256 * (ar * (255 * pr) + ag * (255 * pg) + ab * (255 * pb) + 256 * (a0 * (n - 1))) -
      65536 * ((n - 1) * (ar * r + ag * g + ab * b + a0)) ∧
      256 * (ar * (255 * pr) + ag * (255 * pg) + ab * (255 * pb) + 256 * (a0 * (n - 1))) -
      65536 * ((n - 1) * (ar * r + ag * g + ab * b + a0)) ≤ 256 * 127 * D := by
    rw [hpos_diff]; omega
  have hS_b : 0 ≤ media_geom_lut_tet_w0_typed fr fg fb * c0 + media_geom_lut_tet_w1_typed fr fg fb * c1 +
      (media_geom_lut_tet_w2_typed fr fg fb * c2 + media_geom_lut_tet_w3_typed fr fg fb * c3) ∧
      media_geom_lut_tet_w0_typed fr fg fb * c0 + media_geom_lut_tet_w1_typed fr fg fb * c1 +
      (media_geom_lut_tet_w2_typed fr fg fb * c2 + media_geom_lut_tet_w3_typed fr fg fb * c3) ≤ 256 * 65280 := by omega
  revert hS_b hvr_err
  generalize media_geom_lut_tet_w0_typed fr fg fb * c0 + media_geom_lut_tet_w1_typed fr fg fb * c1 +
      (media_geom_lut_tet_w2_typed fr fg fb * c2 + media_geom_lut_tet_w3_typed fr fg fb * c3) = S
  intro hS_b hvr_err
  have hS_diff : -(65280 * (D * (n - 1))) ≤
      2 * (D * (n - 1) * S - 65536 * ((n - 1) * (ar * r + ag * g + ab * b + a0))) ∧
      2 * (D * (n - 1) * S - 65536 * ((n - 1) * (ar * r + ag * g + ab * b + a0))) ≤
      65280 * (D * (n - 1)) := by
    have h1 := hvr_err.1; have h2 := hvr_err.2
    have h3 := hpos_b.1; have h4 := hpos_b.2
    omega
  have hq := Int.mul_ediv_add_emod (S + 32768) 65536
  have hmq0 : 0 ≤ (S + 32768) % 65536 := Int.emod_nonneg _ (by decide)
  have hmq1 : (S + 32768) % 65536 < 65536 := Int.emod_lt_of_pos _ (by decide)
  have hround_lo : D * (n - 1) * S - 32768 * (D * (n - 1)) < D * (n - 1) * (65536 * ((S + 32768) / 65536)) := by
    have h1 : D * (n - 1) * (S - 32768) < D * (n - 1) * (65536 * ((S + 32768) / 65536)) :=
      Int.mul_lt_mul_of_pos_left (by omega) hdn0
    have h2 : D * (n - 1) * (S - 32768) = D * (n - 1) * S - 32768 * (D * (n - 1)) := by
      rw [Int.mul_sub, Int.mul_comm (D * (n - 1)) 32768]
    omega
  have hround_hi : D * (n - 1) * (65536 * ((S + 32768) / 65536)) ≤ D * (n - 1) * S + 32768 * (D * (n - 1)) := by
    have h1 : D * (n - 1) * (65536 * ((S + 32768) / 65536)) ≤ D * (n - 1) * (S + 32768) :=
      Int.mul_le_mul_of_nonneg_left (by omega) (by omega)
    have h2 : D * (n - 1) * (S + 32768) = D * (n - 1) * S + 32768 * (D * (n - 1)) := by
      rw [Int.mul_add, Int.mul_comm (D * (n - 1)) 32768]
    omega
  have hscale_eq : (65536 * (n - 1)) * (D * ((S + 32768) / 65536) - (ar * r + ag * g + ab * b + a0)) =
      D * (n - 1) * (65536 * ((S + 32768) / 65536)) - 65536 * ((n - 1) * (ar * r + ag * g + ab * b + a0)) := by
    rw [Int.mul_sub]
    have ea : (65536 * (n - 1)) * (D * ((S + 32768) / 65536)) = D * (n - 1) * (65536 * ((S + 32768) / 65536)) := by
      rw [Int.mul_comm 65536 (n - 1), Int.mul_assoc (n - 1) 65536, Int.mul_left_comm 65536 D,
          ← Int.mul_assoc (n - 1) D, Int.mul_comm (n - 1) D]
    have eb : (65536 * (n - 1)) * (ar * r + ag * g + ab * b + a0) = 65536 * ((n - 1) * (ar * r + ag * g + ab * b + a0)) :=
      Int.mul_assoc 65536 (n - 1) _
    rw [ea, eb]
  have htot_lo : (65536 * (n - 1)) * (-D) ≤ (65536 * (n - 1)) * (D * ((S + 32768) / 65536) - (ar * r + ag * g + ab * b + a0)) := by
    have hlhs : (65536 * (n - 1)) * (-D) = -(65536 * (D * (n - 1))) := by
      rw [Int.mul_neg, Int.mul_assoc 65536 (n - 1) D, Int.mul_comm (n - 1) D]
    rw [hlhs, hscale_eq]
    have h1 := hS_diff.1
    omega
  have htot_hi : (65536 * (n - 1)) * (D * ((S + 32768) / 65536) - (ar * r + ag * g + ab * b + a0)) ≤ (65536 * (n - 1)) * D := by
    have hrhs : (65536 * (n - 1)) * D = 65536 * (D * (n - 1)) := by
      rw [Int.mul_assoc 65536 (n - 1) D, Int.mul_comm (n - 1) D]
    rw [hrhs, hscale_eq]
    have h2 := hS_diff.2
    omega
  refine ⟨by omega, by omega,
          mul_le_cancel_pos (by omega : 0 < 65536 * (n - 1)) htot_lo,
          mul_le_cancel_pos (by omega : 0 < 65536 * (n - 1)) htot_hi⟩

/-- P8 / Section 3 premultiply exactness: `premul-u8` equals `(c * a + 127) / 255` with
`0 <= premul <= a <= 255`, exact `0` at `a = 0`, and exact `c` at `a = 255`. -/
theorem p8_premul_u8_exact (c a : Int) (hc0 : 0 ≤ c) (hc1 : c ≤ 255) (ha0 : 0 ≤ a) (ha1 : a ≤ 255) :
    media_geom_premul_u8_typed c a = (c * a + 127) / 255 ∧
    0 ≤ media_geom_premul_u8_typed c a ∧
    media_geom_premul_u8_typed c a ≤ a := by
  unfold media_geom_premul_u8_typed
  have hca0 : 0 ≤ c * a := Int.mul_nonneg hc0 ha0
  have hca1 : c * a ≤ 255 * a := Int.mul_le_mul_of_nonneg_right hc1 ha0
  rw [mul_id c a (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id (c * a) 127 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      mul_id (c * a + 127) 16843010 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      shr_id _ 32 4294967296 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide),
      div255_recip_eq (c * a + 127) (by omega) (by omega)]
  omega

-- ===========================================================================
-- P5: Bilinear and exact-overlap area resampling taps, weights, and accumulators
-- ===========================================================================

/-- P5 bilinear taps and weights: for `1 <= n_src, n_dst <= 1048576` and `0 <= d < n_dst`,
taps stay in `[0, n_src - 1]` with `x0 <= x1`, weights stay in `[0, 16384]`, and `w0 + w1 = 16384`. -/
theorem p5_bilinear_taps_and_weights (d n_src n_dst : Int)
    (hs0 : 1 ≤ n_src) (hs1 : n_src ≤ 1048576)
    (hd0 : 1 ≤ n_dst) (hd1 : n_dst ≤ 1048576)
    (hi0 : 0 ≤ d) (hi1 : d < n_dst) :
    let x0 := media_geom_bilinear_x0_typed d n_src n_dst
    let x1 := media_geom_bilinear_x1_typed d n_src n_dst
    let w0 := media_geom_bilinear_w0_typed d n_src n_dst
    let w1 := media_geom_bilinear_w1_typed d n_src n_dst
    0 ≤ x0 ∧ x0 ≤ x1 ∧ x1 ≤ n_src - 1 ∧ 0 ≤ w1 ∧ w1 ≤ 16384 ∧ 0 ≤ w0 ∧ w0 ≤ 16384 ∧ w0 + w1 = 16384 := by
  dsimp only
  unfold media_geom_bilinear_w0_typed media_geom_bilinear_x0_typed media_geom_bilinear_x1_typed media_geom_bilinear_w1_typed
  simp only [wrap_id n_src (by omega) (by omega), wrap_id n_dst (by omega) (by omega),
      wrap_id d (by omega) (by omega), wrap_c 0, wrap_c 1]
  by_cases hle1 : n_src ≤ 1
  · have htr : (((decide (n_src ≤ 1) || decide (n_dst ≤ 0)) || decide (d < 0))) = true := by simp [hle1]
    simp only [htr, dite_true]
    rw [sub_id 16384 0 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
    omega
  · have hfl : (((decide (n_src ≤ 1) || decide (n_dst ≤ 0)) || decide (d < 0))) = false := by
      have : ¬(n_src ≤ 1) ∧ ¬(n_dst ≤ 0) ∧ ¬(d < 0) := by omega
      simp [this.1, this.2.1, this.2.2]
    simp only [hfl, Bool.false_eq_true, dite_false]
    have h2d : aFxMulInt 2 d = 2 * d := mul_id 2 d (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)
    have h2d1 : aFxAddInt (2 * d) 1 = 2 * d + 1 := add_id (2 * d) 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
    have hprod_lo : 0 ≤ (2 * d + 1) * n_src := Int.mul_nonneg (by omega) (by omega)
    have hprod_hi : (2 * d + 1) * n_src ≤ 2097152 * 1048576 :=
      mul_le_prod (by omega) (by omega) (by omega) hs1
    have hmul : aFxMulInt (2 * d + 1) n_src = (2 * d + 1) * n_src :=
      mul_id (2 * d + 1) n_src (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    have hnum_eq : aFxSubInt ((2 * d + 1) * n_src) n_dst = (2 * d + 1) * n_src - n_dst :=
      sub_id _ n_dst (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    simp only [h2d, h2d1, hmul, hnum_eq,
        wrap_id ((2 * d + 1) * n_src - n_dst) (by omega) (by omega), wrap_c 0]
    by_cases hneg : (2 * d + 1) * n_src - n_dst < 0
    · simp only [hneg, dite_true]
      rw [sub_id 16384 0 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
      omega
    · simp only [hneg, dite_false]
      have hnum0 : 0 ≤ (2 * d + 1) * n_src - n_dst := by omega
      have hnum_hi : (2 * d + 1) * n_src - n_dst < 1152921504606846976 := by omega
      have hshr1 : aFxShrInt ((2 * d + 1) * n_src - n_dst) 1 = ((2 * d + 1) * n_src - n_dst) / 2 :=
        shr_id _ 1 2 hnum0 hnum_hi (by decide) (by decide) (by decide) (by decide)
      have hdiv_x : aFxDivInt (((2 * d + 1) * n_src - n_dst) / 2) n_dst =
          (((2 * d + 1) * n_src - n_dst) / 2) / n_dst :=
        div_id _ n_dst (by omega) (by omega) hd0 (by omega)
      have hx0 : 0 ≤ (((2 * d + 1) * n_src - n_dst) / 2) / n_dst := Int.ediv_nonneg (by omega) (by omega)
      have hx_hi : (((2 * d + 1) * n_src - n_dst) / 2) / n_dst ≤ ((2 * d + 1) * n_src - n_dst) / 2 :=
        Int.ediv_le_self n_dst (by omega)
      have hnsm1 : aFxSubInt n_src 1 = n_src - 1 :=
        sub_id n_src 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
      simp only [hshr1, hdiv_x, hnsm1,
          wrap_id ((((2 * d + 1) * n_src - n_dst) / 2) / n_dst) (by omega) (by omega),
          wrap_id (n_src - 1) (by omega) (by omega)]
      by_cases hge : (((2 * d + 1) * n_src - n_dst) / 2) / n_dst ≥ n_src - 1
      · simp only [hge, dite_true]
        rw [sub_id 16384 0 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
        omega
      · simp only [hge, dite_false]
        revert hnum0 hnum_hi hx0 hx_hi hge
        generalize ((2 * d + 1) * n_src - n_dst) = num
        intro hnum0 hnum_hi hx0 hx_hi hge
        have hx1_eq : aFxAddInt ((num / 2) / n_dst) 1 = (num / 2) / n_dst + 1 :=
          add_id _ 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
        have h2nd : aFxMulInt 2 n_dst = 2 * n_dst :=
          mul_id 2 n_dst (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)
        have hxd_lo : 0 ≤ ((num / 2) / n_dst) * (2 * n_dst) := Int.mul_nonneg hx0 (by omega)
        have hxd_hi : ((num / 2) / n_dst) * (2 * n_dst) ≤ 1048576 * 2097152 :=
          mul_le_prod hx0 (by omega) (by omega) (by omega)
        have hxd_eq : aFxMulInt ((num / 2) / n_dst) (2 * n_dst) = ((num / 2) / n_dst) * (2 * n_dst) :=
          mul_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
        have hr_bounds : 0 ≤ num - ((num / 2) / n_dst) * (2 * n_dst) ∧
            num - ((num / 2) / n_dst) * (2 * n_dst) < 2 * n_dst := by
          have hq1 := Int.mul_ediv_add_emod num 2
          have hq2 := Int.mul_ediv_add_emod (num / 2) n_dst
          have hm1 : 0 ≤ num % 2 ∧ num % 2 < 2 := ⟨Int.emod_nonneg num (by decide), Int.emod_lt_of_pos num (by decide)⟩
          have hm2 : 0 ≤ (num / 2) % n_dst ∧ (num / 2) % n_dst < n_dst :=
            ⟨Int.emod_nonneg (num / 2) (by omega), Int.emod_lt_of_pos (num / 2) (by omega)⟩
          have hcomm : ((num / 2) / n_dst) * (2 * n_dst) = 2 * (n_dst * ((num / 2) / n_dst)) := by
            rw [Int.mul_comm ((num / 2) / n_dst), Int.mul_assoc]
          omega
        have hr_eq : aFxSubInt num (((num / 2) / n_dst) * (2 * n_dst)) = num - ((num / 2) / n_dst) * (2 * n_dst) :=
          sub_id _ _ (by omega) hnum_hi (by omega) (by omega) (by omega) (by omega)
        rw [hx1_eq, h2nd, hxd_eq, hr_eq]
        revert hr_bounds
        generalize (num - ((num / 2) / n_dst) * (2 * n_dst)) = r
        intro hr_bounds
        have hr16_eq : aFxMulInt r 16384 = r * 16384 :=
          mul_id r 16384 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
        have hadd_eq : aFxAddInt (r * 16384) n_dst = r * 16384 + n_dst :=
          add_id _ n_dst (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
        have hshr_w : aFxShrInt (r * 16384 + n_dst) 1 = (r * 16384 + n_dst) / 2 :=
          shr_id _ 1 2 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)
        have hdiv_w : aFxDivInt ((r * 16384 + n_dst) / 2) n_dst = ((r * 16384 + n_dst) / 2) / n_dst :=
          div_id _ n_dst (by omega) (by omega) hd0 (by omega)
        rw [hr16_eq, hadd_eq, hshr_w, hdiv_w]
        have hw1_0 : 0 ≤ ((r * 16384 + n_dst) / 2) / n_dst := Int.ediv_nonneg (by omega) (by omega)
        have hw1_hi : ((r * 16384 + n_dst) / 2) / n_dst ≤ 16384 := by
          have hq := Int.mul_ediv_add_emod ((r * 16384 + n_dst) / 2) n_dst
          have hm0 : 0 ≤ ((r * 16384 + n_dst) / 2) % n_dst := Int.emod_nonneg _ (by omega)
          have hmul : n_dst * (((r * 16384 + n_dst) / 2) / n_dst) < n_dst * 16385 := by
            have hc : n_dst * 16385 = 16385 * n_dst := Int.mul_comm _ _
            omega
          have := mul_lt_cancel_pos (by omega : 0 < n_dst) hmul
          omega
        rw [sub_id 16384 (((r * 16384 + n_dst) / 2) / n_dst) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)]
        omega

/-- P5 bilinear accumulators: horizontal Q8 intermediate stays in `[0, 65280]` and vertical
8-bit output stays in `[0, 255]` with zero fixnum wrap. -/
theorem p5_bilinear_accum_bounds (w0 w1 v0 v1 h0 h1 : Int)
    (hw0 : 0 ≤ w0) (hw1 : 0 ≤ w1) (hsum : w0 + w1 = 16384)
    (hv0 : 0 ≤ v0) (hv0m : v0 ≤ 255) (hv1 : 0 ≤ v1) (hv1m : v1 ≤ 255)
    (hh0 : 0 ≤ h0) (hh0m : h0 ≤ 65280) (hh1 : 0 ≤ h1) (hh1m : h1 ≤ 65280) :
    0 ≤ media_geom_bilinear_h_q8_typed w0 v0 w1 v1 ∧
    media_geom_bilinear_h_q8_typed w0 v0 w1 v1 ≤ 65280 ∧
    0 ≤ media_geom_bilinear_v_u8_typed w0 h0 w1 h1 ∧
    media_geom_bilinear_v_u8_typed w0 h0 w1 h1 ≤ 255 := by
  unfold media_geom_bilinear_h_q8_typed media_geom_bilinear_v_u8_typed
  have hv0_b : 0 ≤ w0 * v0 ∧ w0 * v0 ≤ w0 * 255 := ⟨Int.mul_nonneg hw0 hv0, Int.mul_le_mul_of_nonneg_left hv0m hw0⟩
  have hv1_b : 0 ≤ w1 * v1 ∧ w1 * v1 ≤ w1 * 255 := ⟨Int.mul_nonneg hw1 hv1, Int.mul_le_mul_of_nonneg_left hv1m hw1⟩
  have hh0_b : 0 ≤ w0 * h0 ∧ w0 * h0 ≤ w0 * 65280 := ⟨Int.mul_nonneg hw0 hh0, Int.mul_le_mul_of_nonneg_left hh0m hw0⟩
  have hh1_b : 0 ≤ w1 * h1 ∧ w1 * h1 ≤ w1 * 65280 := ⟨Int.mul_nonneg hw1 hh1, Int.mul_le_mul_of_nonneg_left hh1m hw1⟩
  rw [mul_id w0 v0 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      mul_id w1 v1 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id (w0 * v0) (w1 * v1) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id (w0 * v0 + w1 * v1) 32 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      shr_id (w0 * v0 + w1 * v1 + 32) 6 64 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide),
      mul_id w0 h0 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      mul_id w1 h1 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id (w0 * h0) (w1 * h1) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id (w0 * h0 + w1 * h1) 2097152 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      shr_id (w0 * h0 + w1 * h1 + 2097152) 22 4194304 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)]
  omega

private theorem area_overlap_formula (d i n_src n_dst : Int)
    (hs0 : 1 ≤ n_src) (hs1 : n_src ≤ 1048576) (hd0 : 1 ≤ n_dst) (hd1 : n_dst ≤ 1048576)
    (hi0 : 0 ≤ d) (hi1 : d < n_dst) (hj0 : 0 ≤ i) (hj1 : i < n_src) :
    media_geom_area_overlap_typed d i n_src n_dst =
      let lo := max (i * n_dst) (d * n_src)
      let hi := min ((i + 1) * n_dst) ((d + 1) * n_src)
      if hi > lo then hi - lo else 0 := by
  dsimp only
  unfold media_geom_area_overlap_typed
  have hid_b : 0 ≤ i * n_dst ∧ i * n_dst ≤ 1048576 * 1048576 :=
    ⟨Int.mul_nonneg hj0 (by omega), mul_le_prod hj0 (by omega) (by omega) hd1⟩
  have hds_b : 0 ≤ d * n_src ∧ d * n_src ≤ 1048576 * 1048576 :=
    ⟨Int.mul_nonneg hi0 (by omega), mul_le_prod hi0 (by omega) (by omega) hs1⟩
  have hi1d_b : 0 ≤ (i + 1) * n_dst ∧ (i + 1) * n_dst ≤ 1048576 * 1048576 :=
    ⟨Int.mul_nonneg (by omega) (by omega), mul_le_prod (by omega) (by omega) (by omega) hd1⟩
  have hd1s_b : 0 ≤ (d + 1) * n_src ∧ (d + 1) * n_src ≤ 1048576 * 1048576 :=
    ⟨Int.mul_nonneg (by omega) (by omega), mul_le_prod (by omega) (by omega) (by omega) hs1⟩
  rw [mul_id i n_dst (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      mul_id d n_src (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id i 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      add_id d 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      mul_id (i + 1) n_dst (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      mul_id (d + 1) n_src (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      max2_eq _ _ (by omega) (by omega) (by omega) (by omega),
      min2_eq _ _ (by omega) (by omega) (by omega) (by omega)]
  dsimp only
  have hmax : (if i * n_dst > d * n_src then i * n_dst else d * n_src) = max (i * n_dst) (d * n_src) := by
    by_cases h : i * n_dst > d * n_src <;> simp only [h, ite_true, ite_false] <;> omega
  have hmin : (if (i + 1) * n_dst < (d + 1) * n_src then (i + 1) * n_dst else (d + 1) * n_src) =
      min ((i + 1) * n_dst) ((d + 1) * n_src) := by
    by_cases h : (i + 1) * n_dst < (d + 1) * n_src <;> simp only [h, ite_true, ite_false] <;> omega
  simp only [hmax, hmin]
  have hlo_b : 0 ≤ max (i * n_dst) (d * n_src) ∧ max (i * n_dst) (d * n_src) ≤ 1048576 * 1048576 := by omega
  have hhi_b : 0 ≤ min ((i + 1) * n_dst) ((d + 1) * n_src) ∧
      min ((i + 1) * n_dst) ((d + 1) * n_src) ≤ 1048576 * 1048576 := by omega
  simp only [wrap_id (min ((i + 1) * n_dst) ((d + 1) * n_src)) (by omega) (by omega),
      wrap_id (max (i * n_dst) (d * n_src)) (by omega) (by omega)]
  by_cases hgt : min ((i + 1) * n_dst) ((d + 1) * n_src) > max (i * n_dst) (d * n_src)
  · simp only [hgt, dite_true, ite_true]
    exact sub_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  · simp only [hgt, dite_false, ite_false]

/-- P5 area taps and overlap bounds: tap indices lie in `[0, n_src - 1]` with `start <= end`,
each overlap lies in `[0, n_dst]`, and overlaps vanish outside `[start, end]`. -/
theorem p5_area_taps_and_overlap_bounds (d i n_src n_dst : Int)
    (hs0 : 1 ≤ n_src) (hs1 : n_src ≤ 1048576)
    (hd0 : 1 ≤ n_dst) (hd1 : n_dst ≤ 1048576)
    (hi0 : 0 ≤ d) (hi1 : d < n_dst) (hj0 : 0 ≤ i) (hj1 : i < n_src) :
    let s := media_geom_area_tap_start_typed d n_src n_dst
    let e := media_geom_area_tap_end_typed d n_src n_dst
    let ov := media_geom_area_overlap_typed d i n_src n_dst
    0 ≤ s ∧ s ≤ e ∧ e ≤ n_src - 1 ∧ 0 ≤ ov ∧ ov ≤ n_dst ∧
    (i < s ∨ i > e → ov = 0) := by
  dsimp only
  rw [area_overlap_formula d i n_src n_dst hs0 hs1 hd0 hd1 hi0 hi1 hj0 hj1]
  dsimp only
  have hi1d_eq : (i + 1) * n_dst = i * n_dst + n_dst := by rw [Int.add_mul]; omega
  have hov_b : 0 ≤ (if min ((i + 1) * n_dst) ((d + 1) * n_src) > max (i * n_dst) (d * n_src)
      then min ((i + 1) * n_dst) ((d + 1) * n_src) - max (i * n_dst) (d * n_src) else 0) ∧
      (if min ((i + 1) * n_dst) ((d + 1) * n_src) > max (i * n_dst) (d * n_src)
      then min ((i + 1) * n_dst) ((d + 1) * n_src) - max (i * n_dst) (d * n_src) else 0) ≤ n_dst := by
    split <;> omega
  unfold media_geom_area_tap_start_typed media_geom_area_tap_end_typed
  simp only [wrap_id n_src (by omega) (by omega), wrap_id n_dst (by omega) (by omega),
      wrap_id d (by omega) (by omega), wrap_c 0, wrap_c 1]
  by_cases hs1_eq : n_src ≤ 1
  · have ht1 : (((decide (n_src ≤ 1) || decide (n_dst ≤ 0)) || decide (d ≤ 0))) = true := by simp [hs1_eq]
    have ht2 : (((decide (n_src ≤ 1) || decide (n_dst ≤ 0)) || decide (d < 0))) = true := by simp [hs1_eq]
    simp only [ht1, ht2, dite_true]
    refine ⟨by omega, by omega, by omega, hov_b.1, hov_b.2, ?_⟩
    intro hor; omega
  · have hfl2 : (((decide (n_src ≤ 1) || decide (n_dst ≤ 0)) || decide (d < 0))) = false := by
      have : ¬(n_src ≤ 1) ∧ ¬(n_dst ≤ 0) ∧ ¬(d < 0) := by omega
      simp [this.1, this.2.1, this.2.2]
    simp only [hfl2, Bool.false_eq_true, dite_false]
    have hd1_eq : aFxAddInt d 1 = d + 1 := add_id d 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
    have hd1s_lo : 1 ≤ (d + 1) * n_src := by
      have := mul_le_prod (by decide : (0 : Int) ≤ 1) (by omega : 1 ≤ d + 1) (by decide) hs0
      omega
    have hd1s_hi : (d + 1) * n_src ≤ 1048576 * 1048576 := mul_le_prod (by omega) (by omega) (by omega) hs1
    have hd1s : aFxMulInt (d + 1) n_src = (d + 1) * n_src :=
      mul_id (d + 1) n_src (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    have he_num : aFxSubInt ((d + 1) * n_src) 1 = (d + 1) * n_src - 1 :=
      sub_id _ 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
    have he_div : aFxDivInt ((d + 1) * n_src - 1) n_dst = ((d + 1) * n_src - 1) / n_dst :=
      div_id _ n_dst (by omega) (by omega) hd0 (by omega)
    have hev0 : 0 ≤ ((d + 1) * n_src - 1) / n_dst := Int.ediv_nonneg (by omega) (by omega)
    have hev_lt : ((d + 1) * n_src - 1) / n_dst < n_src := by
      have hq := Int.mul_ediv_add_emod ((d + 1) * n_src - 1) n_dst
      have hm0 : 0 ≤ ((d + 1) * n_src - 1) % n_dst := Int.emod_nonneg _ (by omega)
      have htop : (d + 1) * n_src ≤ n_dst * n_src := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
      exact mul_lt_cancel_pos (by omega : 0 < n_dst) (by omega)
    simp only [hd1_eq, hd1s, he_num, he_div,
        wrap_id (((d + 1) * n_src - 1) / n_dst) (by omega) (by omega),
        show ¬(((d + 1) * n_src - 1) / n_dst ≥ n_src) by omega, dite_false]
    have hgt_zero : i > ((d + 1) * n_src - 1) / n_dst →
        (if min ((i + 1) * n_dst) ((d + 1) * n_src) > max (i * n_dst) (d * n_src)
         then min ((i + 1) * n_dst) ((d + 1) * n_src) - max (i * n_dst) (d * n_src) else 0) = 0 := by
      intro higt
      have hq := Int.mul_ediv_add_emod ((d + 1) * n_src - 1) n_dst
      have hm1 : ((d + 1) * n_src - 1) % n_dst < n_dst := Int.emod_lt_of_pos _ (by omega)
      have hle : (((d + 1) * n_src - 1) / n_dst + 1) * n_dst ≤ i * n_dst :=
        Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
      have hexp : (((d + 1) * n_src - 1) / n_dst + 1) * n_dst = n_dst * (((d + 1) * n_src - 1) / n_dst) + n_dst := by
        rw [Int.add_mul, Int.mul_comm _ n_dst]; omega
      have hnotgt : ¬(min ((i + 1) * n_dst) ((d + 1) * n_src) > max (i * n_dst) (d * n_src)) := by omega
      simp only [hnotgt, ite_false]
    by_cases hd_z : d ≤ 0
    · have ht1 : (((decide (n_src ≤ 1) || decide (n_dst ≤ 0)) || decide (d ≤ 0))) = true := by simp [hd_z]
      simp only [ht1, dite_true]
      refine ⟨by omega, by omega, by omega, hov_b.1, hov_b.2, ?_⟩
      intro hor; exact hgt_zero (by omega)
    · have hfl1 : (((decide (n_src ≤ 1) || decide (n_dst ≤ 0)) || decide (d ≤ 0))) = false := by
        have : ¬(n_src ≤ 1) ∧ ¬(n_dst ≤ 0) ∧ ¬(d ≤ 0) := by omega
        simp [this.1, this.2.1, this.2.2]
      simp only [hfl1, Bool.false_eq_true, dite_false]
      have hds_lo : 0 ≤ d * n_src := Int.mul_nonneg hi0 (by omega)
      have hds_hi : d * n_src ≤ 1048576 * 1048576 := mul_le_prod hi0 (by omega) (by omega) hs1
      have hds : aFxMulInt d n_src = d * n_src :=
        mul_id d n_src (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
      have hs_div : aFxDivInt (d * n_src) n_dst = (d * n_src) / n_dst :=
        div_id _ n_dst hds_lo (by omega) hd0 (by omega)
      have hsv0 : 0 ≤ (d * n_src) / n_dst := Int.ediv_nonneg hds_lo (by omega)
      have hds_le_end : d * n_src ≤ (d + 1) * n_src - 1 := by rw [Int.add_mul]; omega
      have hsv_le_ev : (d * n_src) / n_dst ≤ ((d + 1) * n_src - 1) / n_dst :=
        Int.ediv_le_ediv (by omega) hds_le_end
      simp only [hds, hs_div,
          wrap_id ((d * n_src) / n_dst) (by omega) (by omega),
          show ¬((d * n_src) / n_dst ≥ n_src) by omega, dite_false]
      refine ⟨hsv0, hsv_le_ev, by omega, hov_b.1, hov_b.2, ?_⟩
      intro hor
      rcases hor with hilt | higt
      · have hq := Int.mul_ediv_add_emod (d * n_src) n_dst
        have hm0 : 0 ≤ (d * n_src) % n_dst := Int.emod_nonneg _ (by omega)
        have hle : (i + 1) * n_dst ≤ ((d * n_src) / n_dst) * n_dst :=
          Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
        have hcomm : ((d * n_src) / n_dst) * n_dst = n_dst * ((d * n_src) / n_dst) := Int.mul_comm _ _
        have hnotgt : ¬(min ((i + 1) * n_dst) ((d + 1) * n_src) > max (i * n_dst) (d * n_src)) := by omega
        simp only [hnotgt, ite_false]
      · exact hgt_zero higt

/-- Specification sum of area overlaps over source indices `0 .. k - 1`. -/
def areaOverlapSum (d n_src n_dst : Int) : Nat → Int
  | 0 => 0
  | k + 1 => areaOverlapSum d n_src n_dst k + media_geom_area_overlap_typed d k n_src n_dst

private theorem area_overlap_sum_prefix (d n_src n_dst : Int) (k : Nat)
    (hs0 : 1 ≤ n_src) (hs1 : n_src ≤ 1048576) (hd0 : 1 ≤ n_dst) (hd1 : n_dst ≤ 1048576)
    (hi0 : 0 ≤ d) (hi1 : d < n_dst) (hk : (k : Int) ≤ n_src) :
    areaOverlapSum d n_src n_dst k =
      max (d * n_src) (min ((k : Int) * n_dst) ((d + 1) * n_src)) - d * n_src := by
  induction k with
  | zero =>
    unfold areaOverlapSum
    have h0 : ((0 : Nat) : Int) * n_dst = 0 := by omega
    have hds0 : 0 ≤ d * n_src := Int.mul_nonneg hi0 (by omega)
    rw [h0]; omega
  | succ k ih =>
    unfold areaOverlapSum
    rw [ih (by omega), area_overlap_formula d k n_src n_dst hs0 hs1 hd0 hd1 hi0 hi1 (by omega) (by omega)]
    dsimp only
    have hstep1 : ((k + 1 : Nat) : Int) * n_dst = (k : Int) * n_dst + n_dst := by
      have : ((k + 1 : Nat) : Int) = (k : Int) + 1 := by omega
      rw [this, Int.add_mul]; omega
    have hstep2 : ((k : Int) + 1) * n_dst = (k : Int) * n_dst + n_dst := by
      rw [Int.add_mul]; omega
    rw [hstep1, hstep2]
    have hle : d * n_src ≤ (d + 1) * n_src := by rw [Int.add_mul]; omega
    split <;> omega

/-- P5 exact area overlap conservation: summing `area-overlap` across `0 .. n_src - 1` equals `n_src`. -/
theorem p5_area_overlap_sum (d n_src n_dst : Int)
    (hs0 : 1 ≤ n_src) (hs1 : n_src ≤ 1048576) (hd0 : 1 ≤ n_dst) (hd1 : n_dst ≤ 1048576)
    (hi0 : 0 ≤ d) (hi1 : d < n_dst) :
    areaOverlapSum d n_src n_dst n_src.toNat = n_src := by
  have hk : (n_src.toNat : Int) = n_src := Int.toNat_of_nonneg (by omega)
  rw [area_overlap_sum_prefix d n_src n_dst n_src.toNat hs0 hs1 hd0 hd1 hi0 hi1 (by omega), hk]
  have h1 : (d + 1) * n_src ≤ n_src * n_dst := by
    have := Int.mul_le_mul_of_nonneg_right (by omega : d + 1 ≤ n_dst) (by omega : 0 ≤ n_src)
    have hc : n_dst * n_src = n_src * n_dst := Int.mul_comm _ _
    omega
  have h2 : (d + 1) * n_src = d * n_src + n_src := by rw [Int.add_mul]; omega
  omega

/-- P5 area accumulators: horizontal Q8 intermediate stays in `[0, 65280]` and vertical
8-bit output stays in `[0, 255]` with zero fixnum wrap. -/
theorem p5_area_accum_bounds (sum_v sum_h n_src : Int)
    (hs0 : 1 ≤ n_src) (hs1 : n_src ≤ 1048576)
    (hv0 : 0 ≤ sum_v) (hv1 : sum_v ≤ 255 * n_src)
    (hh0 : 0 ≤ sum_h) (hh1 : sum_h ≤ 65280 * n_src) :
    0 ≤ media_geom_area_h_q8_typed sum_v n_src ∧
    media_geom_area_h_q8_typed sum_v n_src ≤ 65280 ∧
    0 ≤ media_geom_area_v_u8_typed sum_h n_src ∧
    media_geom_area_v_u8_typed sum_h n_src ≤ 255 := by
  unfold media_geom_area_h_q8_typed media_geom_area_v_u8_typed
  simp only [wrap_id n_src (by omega) (by omega), wrap_c 0, show ¬(n_src ≤ 0) by omega, dite_false]
  have hv_m : aFxMulInt sum_v 256 = sum_v * 256 :=
    mul_id sum_v 256 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
  have hsr : aFxShrInt n_src 1 = n_src / 2 :=
    shr_id n_src 1 2 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)
  have hv_a : aFxAddInt (sum_v * 256) (n_src / 2) = sum_v * 256 + n_src / 2 :=
    add_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  have hv_d : aFxDivInt (sum_v * 256 + n_src / 2) n_src = (sum_v * 256 + n_src / 2) / n_src :=
    div_id _ n_src (by omega) (by omega) hs0 (by omega)
  have hh_m : aFxMulInt 128 n_src = 128 * n_src :=
    mul_id 128 n_src (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)
  have hh_a : aFxAddInt sum_h (128 * n_src) = sum_h + 128 * n_src :=
    add_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  have hh_s : aFxShrInt (sum_h + 128 * n_src) 8 = (sum_h + 128 * n_src) / 256 :=
    shr_id _ 8 256 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)
  have hh_d : aFxDivInt ((sum_h + 128 * n_src) / 256) n_src = ((sum_h + 128 * n_src) / 256) / n_src :=
    div_id _ n_src (by omega) (by omega) hs0 (by omega)
  rw [hv_m, hsr, hv_a, hv_d, hh_m, hh_a, hh_s, hh_d]
  have h1 : 0 ≤ (sum_v * 256 + n_src / 2) / n_src := Int.ediv_nonneg (by omega) (by omega)
  have h2 : (sum_v * 256 + n_src / 2) / n_src ≤ 65280 := by
    have hq := Int.mul_ediv_add_emod (sum_v * 256 + n_src / 2) n_src
    have hm0 : 0 ≤ (sum_v * 256 + n_src / 2) % n_src := Int.emod_nonneg _ (by omega)
    have hmul : n_src * ((sum_v * 256 + n_src / 2) / n_src) < n_src * 65281 := by
      have hc : n_src * 65281 = 65281 * n_src := Int.mul_comm _ _
      omega
    have := mul_lt_cancel_pos (by omega : 0 < n_src) hmul
    omega
  have h3 : 0 ≤ ((sum_h + 128 * n_src) / 256) / n_src := Int.ediv_nonneg (by omega) (by omega)
  have h4 : ((sum_h + 128 * n_src) / 256) / n_src ≤ 255 := by
    have hq := Int.mul_ediv_add_emod ((sum_h + 128 * n_src) / 256) n_src
    have hm0 : 0 ≤ ((sum_h + 128 * n_src) / 256) % n_src := Int.emod_nonneg _ (by omega)
    have hmul : n_src * (((sum_h + 128 * n_src) / 256) / n_src) < n_src * 256 := by
      have hc : n_src * 256 = 256 * n_src := Int.mul_comm _ _
      omega
    have := mul_lt_cancel_pos (by omega : 0 < n_src) hmul
    omega
  exact ⟨h1, h2, h3, h4⟩

/-- P5 area tap count bound: each output coordinate `d` uses at most `ceil(n_src / n_dst) + 1` taps,
matching the `i64-vec` tap table allocation in `lib/media_resize.aln`. -/
theorem p5_area_tap_count_bound (d n_src n_dst : Int)
    (hs0 : 1 ≤ n_src) (hs1 : n_src ≤ 1048576) (hd0 : 1 ≤ n_dst) (hd1 : n_dst ≤ 1048576)
    (hi0 : 0 ≤ d) (hi1 : d < n_dst) :
    media_geom_area_tap_end_typed d n_src n_dst - media_geom_area_tap_start_typed d n_src n_dst + 1 ≤
      (n_src + n_dst - 1) / n_dst + 1 := by
  unfold media_geom_area_tap_start_typed media_geom_area_tap_end_typed
  simp only [wrap_id n_src (by omega) (by omega), wrap_id n_dst (by omega) (by omega),
      wrap_id d (by omega) (by omega), wrap_c 0, wrap_c 1]
  by_cases hs1_eq : n_src ≤ 1
  · have ht1 : (((decide (n_src ≤ 1) || decide (n_dst ≤ 0)) || decide (d ≤ 0))) = true := by simp [hs1_eq]
    have ht2 : (((decide (n_src ≤ 1) || decide (n_dst ≤ 0)) || decide (d < 0))) = true := by simp [hs1_eq]
    simp only [ht1, ht2, dite_true]
    have : 0 ≤ (n_src + n_dst - 1) / n_dst := Int.ediv_nonneg (by omega) (by omega)
    omega
  · have hfl2 : (((decide (n_src ≤ 1) || decide (n_dst ≤ 0)) || decide (d < 0))) = false := by
      have : ¬(n_src ≤ 1) ∧ ¬(n_dst ≤ 0) ∧ ¬(d < 0) := by omega
      simp [this.1, this.2.1, this.2.2]
    simp only [hfl2, Bool.false_eq_true, dite_false]
    have hd1_eq : aFxAddInt d 1 = d + 1 := add_id d 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
    have hd1s_lo : 1 ≤ (d + 1) * n_src := by
      have := mul_le_prod (by decide : (0 : Int) ≤ 1) (by omega : 1 ≤ d + 1) (by decide) hs0; omega
    have hd1s_hi : (d + 1) * n_src ≤ 1048576 * 1048576 := mul_le_prod (by omega) (by omega) (by omega) hs1
    have hd1s : aFxMulInt (d + 1) n_src = (d + 1) * n_src := mul_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    have he_num : aFxSubInt ((d + 1) * n_src) 1 = (d + 1) * n_src - 1 := sub_id _ 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
    have he_div : aFxDivInt ((d + 1) * n_src - 1) n_dst = ((d + 1) * n_src - 1) / n_dst := div_id _ n_dst (by omega) (by omega) hd0 (by omega)
    have hev0 : 0 ≤ ((d + 1) * n_src - 1) / n_dst := Int.ediv_nonneg (by omega) (by omega)
    have hev_lt : ((d + 1) * n_src - 1) / n_dst < n_src := by
      have hq := Int.mul_ediv_add_emod ((d + 1) * n_src - 1) n_dst
      have hm0 : 0 ≤ ((d + 1) * n_src - 1) % n_dst := Int.emod_nonneg _ (by omega)
      have htop : (d + 1) * n_src ≤ n_dst * n_src := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
      exact mul_lt_cancel_pos (by omega : 0 < n_dst) (by omega)
    simp only [hd1_eq, hd1s, he_num, he_div,
        wrap_id (((d + 1) * n_src - 1) / n_dst) (by omega) (by omega),
        show ¬(((d + 1) * n_src - 1) / n_dst ≥ n_src) by omega, dite_false]
    have hqe := Int.mul_ediv_add_emod ((d + 1) * n_src - 1) n_dst
    have hme0 : 0 ≤ ((d + 1) * n_src - 1) % n_dst := Int.emod_nonneg _ (by omega)
    have hqc := Int.mul_ediv_add_emod (n_src + n_dst - 1) n_dst
    have hmc1 : (n_src + n_dst - 1) % n_dst < n_dst := Int.emod_lt_of_pos _ (by omega)
    have hexp : (d + 1) * n_src = d * n_src + n_src := by rw [Int.add_mul]; omega
    by_cases hd_z : d ≤ 0
    · have ht1 : (((decide (n_src ≤ 1) || decide (n_dst ≤ 0)) || decide (d ≤ 0))) = true := by simp [hd_z]
      simp only [ht1, dite_true]
      have hdz : d = 0 := by omega
      subst hdz
      have hmul : n_dst * (((0 + 1) * n_src - 1) / n_dst) ≤ n_dst * ((n_src + n_dst - 1) / n_dst) := by omega
      have := mul_le_cancel_pos (by omega : 0 < n_dst) hmul
      omega
    · have hfl1 : (((decide (n_src ≤ 1) || decide (n_dst ≤ 0)) || decide (d ≤ 0))) = false := by
        have : ¬(n_src ≤ 1) ∧ ¬(n_dst ≤ 0) ∧ ¬(d ≤ 0) := by omega
        simp [this.1, this.2.1, this.2.2]
      simp only [hfl1, Bool.false_eq_true, dite_false]
      have hds_lo : 0 ≤ d * n_src := Int.mul_nonneg hi0 (by omega)
      have hds_hi : d * n_src ≤ 1048576 * 1048576 := mul_le_prod hi0 (by omega) (by omega) hs1
      have hds : aFxMulInt d n_src = d * n_src := mul_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
      have hs_div : aFxDivInt (d * n_src) n_dst = (d * n_src) / n_dst := div_id _ n_dst hds_lo (by omega) hd0 (by omega)
      have hsv0 : 0 ≤ (d * n_src) / n_dst := Int.ediv_nonneg hds_lo (by omega)
      have hsv_lt : (d * n_src) / n_dst < n_src := by
        have hqs := Int.mul_ediv_add_emod (d * n_src) n_dst
        have hms0 : 0 ≤ (d * n_src) % n_dst := Int.emod_nonneg _ (by omega)
        have htop : d * n_src < n_dst * n_src := Int.mul_lt_mul_of_pos_right hi1 (by omega)
        exact mul_lt_cancel_pos (by omega : 0 < n_dst) (by omega)
      simp only [hds, hs_div,
          wrap_id ((d * n_src) / n_dst) (by omega) (by omega),
          show ¬((d * n_src) / n_dst ≥ n_src) by omega, dite_false]
      have hqs := Int.mul_ediv_add_emod (d * n_src) n_dst
      have hms1 : (d * n_src) % n_dst < n_dst := Int.emod_lt_of_pos _ (by omega)
      have hmul : n_dst * (((d + 1) * n_src - 1) / n_dst - (d * n_src) / n_dst) <
          n_dst * ((n_src + n_dst - 1) / n_dst + 1) := by
        rw [Int.mul_sub, Int.mul_add, Int.mul_one]; omega
      have := mul_lt_cancel_pos (by omega : 0 < n_dst) hmul
      omega

-- ===========================================================================
-- P9-P11: VP8 macroblock grid, token partition stepping, and ANMF canvas rect
-- ===========================================================================

private theorem shl16_id (a : Int) (ha0 : 0 ≤ a) (ha1 : a < 17592186044416) :
    aFxShlInt a 16 = a * 65536 := by
  unfold aFxShlInt
  rw [wrap_c 16]
  have es : (Int.emod 16 64).toNat = 16 := by decide
  rw [es]
  dsimp only
  have hm : Int.emod a aFxModVal = a := Int.emod_eq_of_lt ha0 (by unfold aFxModVal; omega)
  rw [hm]
  have hsh : Int.ofNat (a.toNat <<< 16) = a * 65536 := by
    rw [Nat.shiftLeft_eq]
    have h216 : (2 ^ 16 : Nat) = 65536 := by decide
    rw [h216]
    have hmul : Int.ofNat (a.toNat * 65536) = Int.ofNat a.toNat * Int.ofNat 65536 := rfl
    have htn : Int.ofNat a.toNat = a := Int.toNat_of_nonneg ha0
    rw [hmul, htn]; rfl
  rw [hsh]
  exact wrap_id (a * 65536) (by omega) (by omega)

theorem p9_vp8_mb_dims_bounds (w h : Int)
    (hw0 : 1 ≤ w) (hw1 : w ≤ 16383) (hh0 : 1 ≤ h) (hh1 : h ≤ 16383) :
    let p := media_geom_vp8_mb_dims_typed w h
    let mb_w := p / 65536
    let mb_h := p % 65536
    p ≥ 0 ∧ mb_w = (w + 15) / 16 ∧ mb_h = (h + 15) / 16 ∧
    w ≤ mb_w * 16 ∧ mb_w * 16 < w + 16 ∧
    h ≤ mb_h * 16 ∧ mb_h * 16 < h + 16 ∧
    (w + 1) / 2 ≤ mb_w * 8 ∧ (h + 1) / 2 ≤ mb_h * 8 ∧
    384 * mb_w * mb_h ≤ 402653184 := by
  dsimp only
  unfold media_geom_vp8_mb_dims_typed
  rw [wrap_id w (by omega) (by omega), wrap_id h (by omega) (by omega),
      wrap_c 1, wrap_c 16383]
  have hcond : ((((decide (w < 1) || decide (w > 16383)) || decide (h < 1)) || decide (h > 16383))) = false := by
    have : ¬(w < 1) ∧ ¬(w > 16383) ∧ ¬(h < 1) ∧ ¬(h > 16383) := by omega
    simp [this.1, this.2.1, this.2.2.1, this.2.2.2]
  simp only [hcond, Bool.false_eq_true, dite_false]
  have hw15 : aFxAddInt w 15 = w + 15 := add_id w 15 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
  have hh15 : aFxAddInt h 15 = h + 15 := add_id h 15 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
  have hmbw : aFxShrInt (w + 15) 4 = (w + 15) / 16 := shr_id (w + 15) 4 16 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)
  have hmbh : aFxShrInt (h + 15) 4 = (h + 15) / 16 := shr_id (h + 15) 4 16 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)
  have hsh : aFxShlInt ((w + 15) / 16) 16 = ((w + 15) / 16) * 65536 := shl16_id _ (by omega) (by omega)
  have hadd : aFxAddInt (((w + 15) / 16) * 65536) ((h + 15) / 16) =
      ((w + 15) / 16) * 65536 + (h + 15) / 16 :=
    add_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  rw [hw15, hh15, hmbw, hmbh, hsh, hadd]
  have hmw_b : 1 ≤ (w + 15) / 16 ∧ (w + 15) / 16 ≤ 1024 := by omega
  have hmh_b : 1 ≤ (h + 15) / 16 ∧ (h + 15) / 16 ≤ 1024 := by omega
  have hdiv : (((w + 15) / 16) * 65536 + (h + 15) / 16) / 65536 = (w + 15) / 16 := by omega
  have hmod : (((w + 15) / 16) * 65536 + (h + 15) / 16) % 65536 = (h + 15) / 16 := by omega
  rw [hdiv, hmod]
  have hprod : ((w + 15) / 16) * ((h + 15) / 16) ≤ 1024 * 1024 :=
    mul_le_prod (by omega) hmw_b.2 (by omega) hmh_b.2
  have h384 : 384 * ((w + 15) / 16) * ((h + 15) / 16) ≤ 402653184 := by
    have : 384 * ((w + 15) / 16) * ((h + 15) / 16) = 384 * (((w + 15) / 16) * ((h + 15) / 16)) := by
      rw [Int.mul_assoc]
    omega
  refine ⟨by omega, rfl, rfl, by omega, by omega, by omega, by omega, by omega, by omega, h384⟩

theorem p10_vp8_next_part_end_bounds (cur part_size payload_len : Int)
    (hc0 : -1152921504606846976 ≤ cur) (hc1 : cur < 1152921504606846976)
    (hp0 : -1152921504606846976 ≤ part_size) (hp1 : part_size < 1152921504606846976)
    (hl0 : -1152921504606846976 ≤ payload_len) (hl1 : payload_len < 1152921504606846976) :
    let nxt := media_geom_vp8_next_part_end_typed cur part_size payload_len
    nxt ≥ 0 → 0 ≤ cur ∧ cur ≤ nxt ∧ nxt ≤ payload_len ∧ payload_len ≤ 8589934592 ∧ nxt = cur + part_size := by
  dsimp only
  unfold media_geom_vp8_next_part_end_typed media_geom_max_byte_cap_typed
  rw [wrap_id cur hc0 hc1, wrap_id part_size hp0 hp1, wrap_id payload_len hl0 hl1,
      wrap_c 0, wrap_c 8589934592]
  by_cases h1 : cur < 0
  · simp [h1]
  by_cases h2 : part_size < 0
  · simp [h1, h2]
  by_cases h3 : payload_len < 0
  · simp [h1, h2, h3]
  by_cases h4 : payload_len > 8589934592
  · simp [h1, h2, h3, h4]
  by_cases h5 : cur > payload_len
  · simp [h1, h2, h3, h4, h5]
  have hsub : aFxSubInt payload_len cur = payload_len - cur :=
    sub_id payload_len cur hl0 hl1 hc0 hc1 (by omega) (by omega)
  rw [hsub, wrap_id (payload_len - cur) (by omega) (by omega)]
  by_cases h6 : part_size > payload_len - cur
  · simp [h1, h2, h3, h4, h5, h6]
  have hadd : aFxAddInt cur part_size = cur + part_size :=
    add_id cur part_size hc0 hc1 hp0 hp1 (by omega) (by omega)
  simp only [h1, h2, h3, h4, h5, h6, dite_false, decide_false, Bool.false_eq_true]
  rw [hadd]
  intro _
  omega

theorem p11_anmf_rect_in_canvas_bounds (x y fw fh cw ch dx dy : Int)
    (hx0 : -1152921504606846976 ≤ x) (hx1 : x < 1152921504606846976)
    (hy0 : -1152921504606846976 ≤ y) (hy1 : y < 1152921504606846976)
    (hfw0 : -1152921504606846976 ≤ fw) (hfw1 : fw < 1152921504606846976)
    (hfh0 : -1152921504606846976 ≤ fh) (hfh1 : fh < 1152921504606846976)
    (hcw0 : -1152921504606846976 ≤ cw) (hcw1 : cw < 1152921504606846976)
    (hch0 : -1152921504606846976 ≤ ch) (hch1 : ch < 1152921504606846976) :
    media_geom_anmf_rect_in_canvas_p_typed x y fw fh cw ch = true →
    0 ≤ x ∧ 0 ≤ y ∧ 1 ≤ fw ∧ 1 ≤ fh ∧ 1 ≤ cw ∧ cw ≤ 65535 ∧ 1 ≤ ch ∧ ch ≤ 65535 ∧
    x + fw ≤ cw ∧ y + fh ≤ ch ∧
    (0 ≤ dx → dx < fw → 0 ≤ dy → dy < fh →
      0 ≤ ((y + dy) * cw + (x + dx)) * 4 ∧ ((y + dy) * cw + (x + dx)) * 4 + 3 < cw * ch * 4) := by
  unfold media_geom_anmf_rect_in_canvas_p_typed
  rw [wrap_id x hx0 hx1, wrap_id y hy0 hy1, wrap_id fw hfw0 hfw1, wrap_id fh hfh0 hfh1,
      wrap_id cw hcw0 hcw1, wrap_id ch hch0 hch1, wrap_c 0, wrap_c 1, wrap_c 65535]
  intro hok
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
  rcases hok with ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩, h8⟩, h9⟩, h10⟩, h11⟩, h12⟩
  have hsubw : aFxSubInt cw fw = cw - fw := sub_id cw fw hcw0 hcw1 hfw0 hfw1 (by omega) (by omega)
  have hsubh : aFxSubInt ch fh = ch - fh := sub_id ch fh hch0 hch1 hfh0 hfh1 (by omega) (by omega)
  rw [hsubw, wrap_id (cw - fw) (by omega) (by omega)] at h11
  rw [hsubh, wrap_id (ch - fh) (by omega) (by omega)] at h12
  refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega,
          by omega, by omega, ?_⟩
  intro hdx0 hdx1 hdy0 hdy1
  have hrow_lo : 0 ≤ (y + dy) * cw := Int.mul_nonneg (by omega) (by omega)
  have hrow_hi : (y + dy) * cw + cw ≤ ch * cw := by
    have h1' : (y + dy + 1) * cw ≤ ch * cw := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
    rw [Int.add_mul, Int.one_mul] at h1'
    exact h1'
  have hcomm : ch * cw = cw * ch := Int.mul_comm ch cw
  omega

-- ===========================================================================
-- P12-P13: JPEG decode frame geometry, scan header spec, and AC step bounds
-- ===========================================================================

private theorem shl_small_id (a k d : Int) (ha0 : 0 ≤ a) (ha1 : a * d < 1152921504606846976)
    (hk0 : 0 ≤ k) (hk1 : k < 64) (hd : (2 : Int) ^ k.toNat = d) (hd0 : 1 ≤ d) :
    aFxShlInt a k = a * d := by
  unfold aFxShlInt
  rw [wrap_id k (by omega) (by omega)]
  have e : Int.emod k 64 = k := Int.emod_eq_of_lt hk0 hk1
  rw [e]
  dsimp only
  have ha_lt : a < aFxModVal := by
    have hle : a ≤ a * d := by
      have := Int.mul_le_mul_of_nonneg_left hd0 ha0
      omega
    unfold aFxModVal; omega
  have he : Int.emod a aFxModVal = a := Int.emod_eq_of_lt ha0 ha_lt
  rw [he]
  have hsh : Int.ofNat (a.toNat <<< k.toNat) = a * d := by
    rw [Nat.shiftLeft_eq]
    have hpow : (2 : Nat) ^ k.toNat = d.toNat := by
      have h1 : Int.ofNat ((2 : Nat) ^ k.toNat) = (2 : Int) ^ k.toNat := by
        induction k.toNat with
        | zero => rfl
        | succ m ih =>
          rw [Nat.pow_succ, Int.pow_succ]
          have hm : Int.ofNat (2 ^ m * 2) = Int.ofNat (2 ^ m) * Int.ofNat 2 := rfl
          rw [hm, ih]; rfl
      have h2 : Int.ofNat d.toNat = d := Int.toNat_of_nonneg (by omega)
      exact Int.ofNat.inj (by rw [h1, h2]; exact hd)
    rw [hpow]
    have hmul : Int.ofNat (a.toNat * d.toNat) = Int.ofNat a.toNat * Int.ofNat d.toNat := rfl
    have hta : Int.ofNat a.toNat = a := Int.toNat_of_nonneg ha0
    have htd : Int.ofNat d.toNat = d := Int.toNat_of_nonneg (by omega)
    rw [hmul, hta, htd]
  rw [hsh]
  have hprod0 : 0 ≤ a * d := Int.mul_nonneg ha0 (by omega)
  exact wrap_id (a * d) (by omega) ha1

private theorem ceil_div_id (a b : Int) (ha0 : 1 ≤ a) (ha1 : a ≤ 65535)
    (hb0 : 1 ≤ b) (hb1 : b ≤ 32) :
    media_geom_ceil_div_typed a b = (a + b - 1) / b := by
  unfold media_geom_ceil_div_typed
  rw [wrap_id b (by omega) (by omega), wrap_c 0]
  have hnot : ¬(b ≤ 0) := by omega
  simp only [hnot, dite_false]
  rw [sub_id b 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      add_id a (b - 1) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  unfold aFxDivInt
  rw [wrap_id (a + (b - 1)) (by omega) (by omega), wrap_id b (by omega) (by omega)]
  have hnz : (b == 0) = false := by
    cases hb : (b == 0)
    · rfl
    · have : b = 0 := beq_iff_eq.mp hb; omega
  simp only [hnz, Bool.false_eq_true, ite_false]
  have hf : Int.fdiv (a + (b - 1)) b = (a + b - 1) / b := by
    have heq : a + (b - 1) = a + b - 1 := by omega
    rw [heq, Int.fdiv_eq_ediv_of_nonneg _ (by omega)]
  rw [hf]
  have hq0 : 0 ≤ (a + b - 1) / b := Int.ediv_nonneg (by omega) (by omega)
  have hq1 : (a + b - 1) / b ≤ a + b - 1 := Int.ediv_le_self b (by omega)
  exact wrap_id _ (by omega) (by omega)

private theorem jpeg_active_axis_le (n s m : Int) (hn0 : 1 ≤ n) (hn1 : n ≤ 65535)
    (hs0 : 1 ≤ s) (hs1 : s ≤ m) (hm1 : m ≤ 4) :
    1 ≤ ((n * s + m - 1) / m + 7) / 8 ∧
    ((n * s + m - 1) / m + 7) / 8 ≤ ((n + 8 * m - 1) / (8 * m)) * s := by
  have hm_cases : m = 1 ∨ m = 2 ∨ m = 3 ∨ m = 4 := by omega
  have hs_cases : s = 1 ∨ s = 2 ∨ s = 3 ∨ s = 4 := by omega
  rcases hm_cases with rfl | rfl | rfl | rfl <;>
    rcases hs_cases with rfl | rfl | rfl | rfl <;> omega

def jpegActiveBlks (w h hi vi mh mv : Int) : Int :=
  (((w * hi + mh - 1) / mh + 7) / 8) * (((h * vi + mv - 1) / mv + 7) / 8)

def jpegCompWordsSpec (idx ncomp hi vi mcols mrows : Int) (prog : Bool) : Int :=
  if idx < ncomp then
    let nblks := (mcols * hi) * (mrows * vi)
    (if prog then 32 * nblks else 16 * nblks) + 4
  else 0

private theorem jpeg_active_blks_le (w h hi vi mh mv : Int)
    (hw0 : 1 ≤ w) (hw1 : w ≤ 65535) (hh0 : 1 ≤ h) (hh1 : h ≤ 65535)
    (hhi0 : 1 ≤ hi) (hhi1 : hi ≤ mh) (hmh1 : mh ≤ 4)
    (hvi0 : 1 ≤ vi) (hvi1 : vi ≤ mv) (hmv1 : mv ≤ 4) :
    1 ≤ jpegActiveBlks w h hi vi mh mv ∧
    jpegActiveBlks w h hi vi mh mv ≤ (((w + 8 * mh - 1) / (8 * mh)) * hi) * (((h + 8 * mv - 1) / (8 * mv)) * vi) := by
  unfold jpegActiveBlks
  have hx := jpeg_active_axis_le w hi mh hw0 hw1 hhi0 hhi1 hmh1
  have hy := jpeg_active_axis_le h vi mv hh0 hh1 hvi0 hvi1 hmv1
  refine ⟨?_, mul_le_prod (by omega) hx.2 (by omega) hy.2⟩
  have := mul_le_prod (by decide : (0 : Int) ≤ 1) hx.1 (by decide : (0 : Int) ≤ 1) hy.1
  omega

private theorem jpeg_comp_words_eq (idx ncomp hi vi mcols mrows : Int) (prog : Bool)
    (hidx0 : 0 ≤ idx) (hidx1 : idx ≤ 3) (hn0 : 1 ≤ ncomp) (hn1 : ncomp ≤ 4)
    (hhi0 : 0 ≤ hi) (hhi1 : hi ≤ 4) (hvi0 : 0 ≤ vi) (hvi1 : vi ≤ 4)
    (hmc0 : 1 ≤ mcols) (hmc1 : mcols ≤ 8192) (hmr0 : 1 ≤ mrows) (hmr1 : mrows ≤ 8192) :
    media_geom_jpeg_comp_words_typed idx ncomp hi vi mcols mrows prog =
      jpegCompWordsSpec idx ncomp hi vi mcols mrows prog := by
  unfold media_geom_jpeg_comp_words_typed jpegCompWordsSpec
  rw [wrap_id idx (by omega) (by omega), wrap_id ncomp (by omega) (by omega)]
  by_cases hlt : idx < ncomp
  · simp only [hlt, dite_true, ite_true]
    have hbwi0 : 0 ≤ mcols * hi := Int.mul_nonneg (by omega) hhi0
    have hbwi1 : mcols * hi ≤ 32768 := mul_le_prod (by omega) hmc1 hhi0 hhi1
    have hbhi0 : 0 ≤ mrows * vi := Int.mul_nonneg (by omega) hvi0
    have hbhi1 : mrows * vi ≤ 32768 := mul_le_prod (by omega) hmr1 hvi0 hvi1
    have hnb0 : 0 ≤ (mcols * hi) * (mrows * vi) := Int.mul_nonneg hbwi0 hbhi0
    have hnb1 : (mcols * hi) * (mrows * vi) ≤ 1073741824 := mul_le_prod hbwi0 hbwi1 hbhi0 hbhi1
    rw [mul_id mcols hi (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        mul_id mrows vi (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        mul_id (mcols * hi) (mrows * vi) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    cases prog
    · simp only [Bool.false_eq_true, dite_false, ite_false]
      rw [shl_small_id _ 4 16 hnb0 (by omega) (by decide) (by decide) (by decide) (by decide),
          add_id _ 4 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
      have hc : (mcols * hi) * (mrows * vi) * 16 = 16 * ((mcols * hi) * (mrows * vi)) := Int.mul_comm _ _
      omega
    · simp only [dite_true, ite_true]
      rw [shl_small_id _ 5 32 hnb0 (by omega) (by decide) (by decide) (by decide) (by decide),
          add_id _ 4 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
      have hc : (mcols * hi) * (mrows * vi) * 32 = 32 * ((mcols * hi) * (mrows * vi)) := Int.mul_comm _ _
      omega
  · simp only [hlt, dite_false, ite_false]

private theorem max2_is_max (a b : Int) (ha1 : -1152921504606846976 ≤ a) (ha2 : a < 1152921504606846976)
    (hb1 : -1152921504606846976 ≤ b) (hb2 : b < 1152921504606846976) :
    media_geom_max2_typed a b = max a b := by
  rw [max2_eq a b ha1 ha2 hb1 hb2]
  simp only [Int.max_def]
  split <;> split <;> omega

theorem p12_jpeg_mcu_bounds_ok_sound (w h ncomp h1 v1 h2 v2 h3 v3 h4 v4 max_bytes : Int) (prog : Bool)
    (hw0 : -1152921504606846976 ≤ w) (hw1 : w < 1152921504606846976)
    (hh0 : -1152921504606846976 ≤ h) (hh1 : h < 1152921504606846976)
    (hn0 : -1152921504606846976 ≤ ncomp) (hn1 : ncomp < 1152921504606846976)
    (hh10 : -1152921504606846976 ≤ h1) (hh11 : h1 < 1152921504606846976)
    (hv10 : -1152921504606846976 ≤ v1) (hv11 : v1 < 1152921504606846976)
    (hh20 : -1152921504606846976 ≤ h2) (hh21 : h2 < 1152921504606846976)
    (hv20 : -1152921504606846976 ≤ v2) (hv21 : v2 < 1152921504606846976)
    (hh30 : -1152921504606846976 ≤ h3) (hh31 : h3 < 1152921504606846976)
    (hv30 : -1152921504606846976 ≤ v3) (hv31 : v3 < 1152921504606846976)
    (hh40 : -1152921504606846976 ≤ h4) (hh41 : h4 < 1152921504606846976)
    (hv40 : -1152921504606846976 ≤ v4) (hv41 : v4 < 1152921504606846976)
    (hmb0 : -1152921504606846976 ≤ max_bytes) (hmb1 : max_bytes < 1152921504606846976) :
    media_geom_jpeg_mcu_bounds_ok_typed w h ncomp h1 v1 h2 v2 h3 v3 h4 v4 prog max_bytes = true →
    let mh := max (max h1 h2) (max h3 h4)
    let mv := max (max v1 v2) (max v3 v4)
    let mcols := (w + 8 * mh - 1) / (8 * mh)
    let mrows := (h + 8 * mv - 1) / (8 * mv)
    let w1 := jpegCompWordsSpec 0 ncomp h1 v1 mcols mrows prog
    let w2 := jpegCompWordsSpec 1 ncomp h2 v2 mcols mrows prog
    let w3 := jpegCompWordsSpec 2 ncomp h3 v3 mcols mrows prog
    let w4 := jpegCompWordsSpec 3 ncomp h4 v4 mcols mrows prog
    1 ≤ w ∧ w ≤ 65535 ∧ 1 ≤ h ∧ h ≤ 65535 ∧ 1 ≤ ncomp ∧ ncomp ≤ 4 ∧ 1 ≤ max_bytes ∧
    1 ≤ mh ∧ mh ≤ 4 ∧ 1 ≤ mv ∧ mv ≤ 4 ∧
    (1 ≤ jpegActiveBlks w h h1 v1 mh mv ∧ jpegActiveBlks w h h1 v1 mh mv ≤ (mcols * h1) * (mrows * v1)) ∧
    (2 ≤ ncomp → 1 ≤ jpegActiveBlks w h h2 v2 mh mv ∧ jpegActiveBlks w h h2 v2 mh mv ≤ (mcols * h2) * (mrows * v2)) ∧
    (3 ≤ ncomp → 1 ≤ jpegActiveBlks w h h3 v3 mh mv ∧ jpegActiveBlks w h h3 v3 mh mv ≤ (mcols * h3) * (mrows * v3)) ∧
    (4 ≤ ncomp → 1 ≤ jpegActiveBlks w h h4 v4 mh mv ∧ jpegActiveBlks w h h4 v4 mh mv ≤ (mcols * h4) * (mrows * v4)) ∧
    w1 ≤ 134217724 ∧ w2 ≤ 134217724 ∧ w3 ≤ 134217724 ∧ w4 ≤ 134217724 ∧
    (if prog then w * h * ncomp else 0) + 4 * (w1 + w2 + w3 + w4) ≤ max_bytes := by
  dsimp only
  unfold media_geom_jpeg_mcu_bounds_ok_typed
  intro hok
  rw [wrap_id w hw0 hw1, wrap_id h hh0 hh1, wrap_id ncomp hn0 hn1, wrap_id max_bytes hmb0 hmb1,
      wrap_c 1, wrap_c 4, wrap_c 65535] at hok
  have hw_lo : w ≥ 1 := by by_cases hc : w ≥ 1; exact hc; simp only [hc, dite_false, Bool.false_eq_true] at hok
  have hw_hi : w ≤ 65535 := by by_cases hc : w ≤ 65535; exact hc; simp only [hw_lo, hc, dite_true, dite_false, Bool.false_eq_true] at hok
  have hh_lo : h ≥ 1 := by by_cases hc : h ≥ 1; exact hc; simp only [hw_lo, hw_hi, hc, dite_true, dite_false, Bool.false_eq_true] at hok
  have hh_hi : h ≤ 65535 := by by_cases hc : h ≤ 65535; exact hc; simp only [hw_lo, hw_hi, hh_lo, hc, dite_true, dite_false, Bool.false_eq_true] at hok
  have hn_lo : ncomp ≥ 1 := by by_cases hc : ncomp ≥ 1; exact hc; simp only [hw_lo, hw_hi, hh_lo, hh_hi, hc, dite_true, dite_false, Bool.false_eq_true] at hok
  have hn_hi : ncomp ≤ 4 := by by_cases hc : ncomp ≤ 4; exact hc; simp only [hw_lo, hw_hi, hh_lo, hh_hi, hn_lo, hc, dite_true, dite_false, Bool.false_eq_true] at hok
  have hmb_lo : max_bytes ≥ 1 := by by_cases hc : max_bytes ≥ 1; exact hc; simp only [hw_lo, hw_hi, hh_lo, hh_hi, hn_lo, hn_hi, hc, dite_true, dite_false, Bool.false_eq_true] at hok
  have hhv1 : media_geom_jpeg_comp_hv_ok_typed 0 ncomp h1 v1 = true := by
    by_cases hc : media_geom_jpeg_comp_hv_ok_typed 0 ncomp h1 v1 = true; exact hc
    simp only [hw_lo, hw_hi, hh_lo, hh_hi, hn_lo, hn_hi, hmb_lo, hc, dite_true, dite_false, Bool.false_eq_true] at hok
  have hhv2 : media_geom_jpeg_comp_hv_ok_typed 1 ncomp h2 v2 = true := by
    by_cases hc : media_geom_jpeg_comp_hv_ok_typed 1 ncomp h2 v2 = true; exact hc
    simp only [hw_lo, hw_hi, hh_lo, hh_hi, hn_lo, hn_hi, hmb_lo, hhv1, hc, dite_true, dite_false, Bool.false_eq_true] at hok
  have hhv3 : media_geom_jpeg_comp_hv_ok_typed 2 ncomp h3 v3 = true := by
    by_cases hc : media_geom_jpeg_comp_hv_ok_typed 2 ncomp h3 v3 = true; exact hc
    simp only [hw_lo, hw_hi, hh_lo, hh_hi, hn_lo, hn_hi, hmb_lo, hhv1, hhv2, hc, dite_true, dite_false, Bool.false_eq_true] at hok
  have hhv4 : media_geom_jpeg_comp_hv_ok_typed 3 ncomp h4 v4 = true := by
    by_cases hc : media_geom_jpeg_comp_hv_ok_typed 3 ncomp h4 v4 = true; exact hc
    simp only [hw_lo, hw_hi, hh_lo, hh_hi, hn_lo, hn_hi, hmb_lo, hhv1, hhv2, hhv3, hc, dite_true, dite_false, Bool.false_eq_true] at hok
  simp only [hw_lo, hw_hi, hh_lo, hh_hi, hn_lo, hn_hi, hmb_lo, hhv1, hhv2, hhv3, hhv4, dite_true] at hok
  unfold media_geom_jpeg_comp_hv_ok_typed at hhv1 hhv2 hhv3 hhv4
  rw [wrap_c 0, wrap_c 1, wrap_c 4, wrap_id ncomp hn0 hn1, wrap_id h1 hh10 hh11, wrap_id v1 hv10 hv11] at hhv1
  rw [wrap_c 0, wrap_c 1, wrap_c 4, wrap_id ncomp hn0 hn1, wrap_id h2 hh20 hh21, wrap_id v2 hv20 hv21] at hhv2
  rw [wrap_c 0, wrap_c 1, wrap_c 2, wrap_c 4, wrap_id ncomp hn0 hn1, wrap_id h3 hh30 hh31, wrap_id v3 hv30 hv31] at hhv3
  rw [wrap_c 0, wrap_c 1, wrap_c 3, wrap_c 4, wrap_id ncomp hn0 hn1, wrap_id h4 hh40 hh41, wrap_id v4 hv40 hv41] at hhv4
  have hc1 : 1 ≤ h1 ∧ h1 ≤ 4 ∧ 1 ≤ v1 ∧ v1 ≤ 4 := by
    have h0n : (0 : Int) < ncomp := by omega
    simp only [h0n, dite_true, Bool.and_eq_true, decide_eq_true_eq] at hhv1
    omega
  have hc2 : (2 ≤ ncomp → 1 ≤ h2 ∧ h2 ≤ 4 ∧ 1 ≤ v2 ∧ v2 ≤ 4) ∧ (ncomp < 2 → h2 = 0 ∧ v2 = 0) := by
    by_cases hlt : (1 : Int) < ncomp
    · simp only [hlt, dite_true, Bool.and_eq_true, decide_eq_true_eq] at hhv2
      exact ⟨fun _ => by omega, fun h => by omega⟩
    · simp only [hlt, dite_false, Bool.and_eq_true, decide_eq_true_eq] at hhv2
      exact ⟨fun h => by omega, fun _ => by omega⟩
  have hc3 : (3 ≤ ncomp → 1 ≤ h3 ∧ h3 ≤ 4 ∧ 1 ≤ v3 ∧ v3 ≤ 4) ∧ (ncomp < 3 → h3 = 0 ∧ v3 = 0) := by
    by_cases hlt : (2 : Int) < ncomp
    · simp only [hlt, dite_true, Bool.and_eq_true, decide_eq_true_eq] at hhv3
      exact ⟨fun _ => by omega, fun h => by omega⟩
    · simp only [hlt, dite_false, Bool.and_eq_true, decide_eq_true_eq] at hhv3
      exact ⟨fun h => by omega, fun _ => by omega⟩
  have hc4 : (4 ≤ ncomp → 1 ≤ h4 ∧ h4 ≤ 4 ∧ 1 ≤ v4 ∧ v4 ≤ 4) ∧ (ncomp < 4 → h4 = 0 ∧ v4 = 0) := by
    by_cases hlt : (3 : Int) < ncomp
    · simp only [hlt, dite_true, Bool.and_eq_true, decide_eq_true_eq] at hhv4
      exact ⟨fun _ => by omega, fun h => by omega⟩
    · simp only [hlt, dite_false, Bool.and_eq_true, decide_eq_true_eq] at hhv4
      exact ⟨fun h => by omega, fun _ => by omega⟩
  have h2_b : 0 ≤ h2 ∧ h2 ≤ 4 ∧ 0 ≤ v2 ∧ v2 ≤ 4 := by
    by_cases h : 2 ≤ ncomp
    · have := hc2.1 h; omega
    · have := hc2.2 (by omega); omega
  have h3_b : 0 ≤ h3 ∧ h3 ≤ 4 ∧ 0 ≤ v3 ∧ v3 ≤ 4 := by
    by_cases h : 3 ≤ ncomp
    · have := hc3.1 h; omega
    · have := hc3.2 (by omega); omega
  have h4_b : 0 ≤ h4 ∧ h4 ≤ 4 ∧ 0 ≤ v4 ∧ v4 ≤ 4 := by
    by_cases h : 4 ≤ ncomp
    · have := hc4.1 h; omega
    · have := hc4.2 (by omega); omega
  have hmh_eq : media_geom_max2_typed (media_geom_max2_typed h1 h2) (media_geom_max2_typed h3 h4) =
      max (max h1 h2) (max h3 h4) := by
    rw [max2_is_max h1 h2 (by omega) (by omega) (by omega) (by omega),
        max2_is_max h3 h4 (by omega) (by omega) (by omega) (by omega),
        max2_is_max (max h1 h2) (max h3 h4) (by omega) (by omega) (by omega) (by omega)]
  have hmv_eq : media_geom_max2_typed (media_geom_max2_typed v1 v2) (media_geom_max2_typed v3 v4) =
      max (max v1 v2) (max v3 v4) := by
    rw [max2_is_max v1 v2 (by omega) (by omega) (by omega) (by omega),
        max2_is_max v3 v4 (by omega) (by omega) (by omega) (by omega),
        max2_is_max (max v1 v2) (max v3 v4) (by omega) (by omega) (by omega) (by omega)]
  rw [hmh_eq, hmv_eq] at hok
  let mh := max (max h1 h2) (max h3 h4)
  let mv := max (max v1 v2) (max v3 v4)
  have hmh_b : 1 ≤ mh ∧ mh ≤ 4 := by omega
  have hmv_b : 1 ≤ mv ∧ mv ≤ 4 := by omega
  have hsh_mh : aFxShlInt mh 3 = 8 * mh := by
    rw [shl_small_id mh 3 8 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)]
    omega
  have hsh_mv : aFxShlInt mv 3 = 8 * mv := by
    rw [shl_small_id mv 3 8 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)]
    omega
  rw [hsh_mh, hsh_mv,
      ceil_div_id w (8 * mh) hw_lo hw_hi (by omega) (by omega),
      ceil_div_id h (8 * mv) hh_lo hh_hi (by omega) (by omega)] at hok
  let mcols := (w + 8 * mh - 1) / (8 * mh)
  let mrows := (h + 8 * mv - 1) / (8 * mv)
  have hmc_b : 1 ≤ mcols ∧ mcols ≤ 8192 := by
    have : mh = 1 ∨ mh = 2 ∨ mh = 3 ∨ mh = 4 := by omega
    rcases this with h_eq | h_eq | h_eq | h_eq <;> simp only [mcols, h_eq] <;> omega
  have hmr_b : 1 ≤ mrows ∧ mrows ≤ 8192 := by
    have : mv = 1 ∨ mv = 2 ∨ mv = 3 ∨ mv = 4 := by omega
    rcases this with h_eq | h_eq | h_eq | h_eq <;> simp only [mrows, h_eq] <;> omega
  rw [jpeg_comp_words_eq 0 ncomp h1 v1 mcols mrows prog (by decide) (by decide) hn_lo hn_hi (by omega) (by omega) (by omega) (by omega) hmc_b.1 hmc_b.2 hmr_b.1 hmr_b.2,
      jpeg_comp_words_eq 1 ncomp h2 v2 mcols mrows prog (by decide) (by decide) hn_lo hn_hi h2_b.1 h2_b.2.1 h2_b.2.2.1 h2_b.2.2.2 hmc_b.1 hmc_b.2 hmr_b.1 hmr_b.2,
      jpeg_comp_words_eq 2 ncomp h3 v3 mcols mrows prog (by decide) (by decide) hn_lo hn_hi h3_b.1 h3_b.2.1 h3_b.2.2.1 h3_b.2.2.2 hmc_b.1 hmc_b.2 hmr_b.1 hmr_b.2,
      jpeg_comp_words_eq 3 ncomp h4 v4 mcols mrows prog (by decide) (by decide) hn_lo hn_hi h4_b.1 h4_b.2.1 h4_b.2.2.1 h4_b.2.2.2 hmc_b.1 hmc_b.2 hmr_b.1 hmr_b.2] at hok
  let w1 := jpegCompWordsSpec 0 ncomp h1 v1 mcols mrows prog
  let w2 := jpegCompWordsSpec 1 ncomp h2 v2 mcols mrows prog
  let w3 := jpegCompWordsSpec 2 ncomp h3 v3 mcols mrows prog
  let w4 := jpegCompWordsSpec 3 ncomp h4 v4 mcols mrows prog
  have hw_bound : ∀ idx hi vi, 0 ≤ hi → hi ≤ 4 → 0 ≤ vi → vi ≤ 4 →
      0 ≤ jpegCompWordsSpec idx ncomp hi vi mcols mrows prog ∧
      jpegCompWordsSpec idx ncomp hi vi mcols mrows prog ≤ 34359738372 := by
    intro idx hi vi hhi0 hhi1 hvi0 hvi1
    unfold jpegCompWordsSpec
    split
    · have hb1 : 0 ≤ mcols * hi ∧ mcols * hi ≤ 32768 :=
        ⟨Int.mul_nonneg (by omega) hhi0, mul_le_prod (by omega) hmc_b.2 hhi0 hhi1⟩
      have hb2 : 0 ≤ mrows * vi ∧ mrows * vi ≤ 32768 :=
        ⟨Int.mul_nonneg (by omega) hvi0, mul_le_prod (by omega) hmr_b.2 hvi0 hvi1⟩
      have hnb : 0 ≤ (mcols * hi) * (mrows * vi) ∧ (mcols * hi) * (mrows * vi) ≤ 1073741824 :=
        ⟨Int.mul_nonneg hb1.1 hb2.1, mul_le_prod hb1.1 hb1.2 hb2.1 hb2.2⟩
      cases prog <;> simp <;> omega
    · omega
  have hw1_b := hw_bound 0 h1 v1 (by omega) (by omega) (by omega) (by omega)
  have hw2_b := hw_bound 1 h2 v2 h2_b.1 h2_b.2.1 h2_b.2.2.1 h2_b.2.2.2
  have hw3_b := hw_bound 2 h3 v3 h3_b.1 h3_b.2.1 h3_b.2.2.1 h3_b.2.2.2
  have hw4_b := hw_bound 3 h4 v4 h4_b.1 h4_b.2.1 h4_b.2.2.1 h4_b.2.2.2
  have hwh_b : 1 ≤ w * h ∧ w * h ≤ 4294836225 :=
    ⟨by have := mul_le_prod (by decide : (0 : Int) ≤ 1) hw_lo (by decide) hh_lo; omega,
     mul_le_prod (by omega) hw_hi (by omega) hh_hi⟩
  have hwhn_b : 1 ≤ w * h * ncomp ∧ w * h * ncomp ≤ 17179344900 :=
    ⟨by have := mul_le_prod (by decide : (0 : Int) ≤ 1) hwh_b.1 (by decide) hn_lo; omega,
     mul_le_prod (by omega) hwh_b.2 (by omega) hn_hi⟩
  have hinit_eq : (if _h : prog then aFxMulInt (aFxMulInt w h) ncomp else 0) =
      (if prog then w * h * ncomp else 0) := by
    cases prog
    · simp
    · simp only [dite_true, ite_true]
      rw [mul_id w h hw0 hw1 hh0 hh1 (by omega) (by omega),
          mul_id (w * h) ncomp (by omega) (by omega) hn0 hn1 (by omega) (by omega)]
  have hinit_b : 0 ≤ (if prog then w * h * ncomp else 0) ∧
      (if prog then w * h * ncomp else 0) ≤ 17179344900 := by
    cases prog <;> simp <;> omega
  have hsum_eq : aFxAddInt (aFxAddInt w1 w2) (aFxAddInt w3 w4) = w1 + w2 + (w3 + w4) := by
    rw [add_id w1 w2 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id w3 w4 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id (w1 + w2) (w3 + w4) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  have hsh4 : aFxShlInt (w1 + w2 + (w3 + w4)) 2 = (w1 + w2 + (w3 + w4)) * 4 :=
    shl_small_id _ 2 4 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)
  rw [hinit_eq, hsum_eq, hsh4,
      add_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      wrap_id w1 (by omega) (by omega), wrap_id w2 (by omega) (by omega),
      wrap_id w3 (by omega) (by omega), wrap_id w4 (by omega) (by omega),
      wrap_c 134217724, wrap_id _ (by omega) (by omega)] at hok
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
  rcases hok with ⟨⟨⟨⟨hw1_le, hw2_le⟩, hw3_le⟩, hw4_le⟩, htot_le⟩
  have htot_fin : (if prog then w * h * ncomp else 0) + 4 * (w1 + w2 + w3 + w4) ≤ max_bytes := by omega
  refine ⟨hw_lo, hw_hi, hh_lo, hh_hi, hn_lo, hn_hi, hmb_lo, hmh_b.1, hmh_b.2, hmv_b.1, hmv_b.2,
          jpeg_active_blks_le w h h1 v1 mh mv hw_lo hw_hi hh_lo hh_hi hc1.1 (by omega) hmh_b.2 hc1.2.2.1 (by omega) hmv_b.2,
          fun h2n => jpeg_active_blks_le w h h2 v2 mh mv hw_lo hw_hi hh_lo hh_hi (hc2.1 h2n).1 (by omega) hmh_b.2 (hc2.1 h2n).2.2.1 (by omega) hmv_b.2,
          fun h3n => jpeg_active_blks_le w h h3 v3 mh mv hw_lo hw_hi hh_lo hh_hi (hc3.1 h3n).1 (by omega) hmh_b.2 (hc3.1 h3n).2.2.1 (by omega) hmv_b.2,
          fun h4n => jpeg_active_blks_le w h h4 v4 mh mv hw_lo hw_hi hh_lo hh_hi (hc4.1 h4n).1 (by omega) hmh_b.2 (hc4.1 h4n).2.2.1 (by omega) hmv_b.2,
          hw1_le, hw2_le, hw3_le, hw4_le, htot_fin⟩

theorem p12_jpeg_mcu_tight_1x1_reject :
    media_geom_jpeg_mcu_bounds_ok_typed 1 1 1 1 1 0 0 0 0 0 0 false 64 = false ∧
    media_geom_jpeg_mcu_bounds_ok_typed 1 1 1 1 1 0 0 0 0 0 0 false 80 = true ∧
    media_geom_jpeg_mcu_bounds_ok_typed 16 16 1 4 4 0 0 0 0 0 0 false 4096 = true := by
  decide

theorem p13_jpeg_scan_spec_ok_iff (prog : Bool) (ns ss se ah al blk_sum : Int)
    (hns0 : -1152921504606846976 ≤ ns) (hns1 : ns < 1152921504606846976)
    (hss0 : -1152921504606846976 ≤ ss) (hss1 : ss < 1152921504606846976)
    (hse0 : -1152921504606846976 ≤ se) (hse1 : se < 1152921504606846976)
    (hah0 : -1152921504606846976 ≤ ah) (hah1 : ah < 1152921504606846976)
    (hal0 : -1152921504606846976 ≤ al) (hal1 : al < 1152921504606846976)
    (hbs0 : -1152921504606846976 ≤ blk_sum) (hbs1 : blk_sum < 1152921504606846976) :
    media_geom_jpeg_scan_spec_ok_typed prog ns ss se ah al blk_sum = true ↔
      (1 ≤ ns ∧ ns ≤ 4 ∧ (ns = 1 ∨ (1 ≤ blk_sum ∧ blk_sum ≤ 10)) ∧
       (if prog then
          0 ≤ ss ∧ ss ≤ se ∧ se ≤ 63 ∧ 0 ≤ ah ∧ ah ≤ 13 ∧ 0 ≤ al ∧ al ≤ 13 ∧
          (ah = 0 ∨ ah = al + 1) ∧ ((ss = 0 ∧ se = 0) ∨ (1 ≤ ss ∧ ns = 1))
        else
          ss = 0 ∧ se = 63 ∧ ah = 0 ∧ al = 0)) := by
  unfold media_geom_jpeg_scan_spec_ok_typed
  rw [wrap_id ns hns0 hns1, wrap_id ss hss0 hss1, wrap_id se hse0 hse1,
      wrap_id ah hah0 hah1, wrap_id al hal0 hal1, wrap_id blk_sum hbs0 hbs1,
      wrap_c 0, wrap_c 1, wrap_c 4, wrap_c 10, wrap_c 13, wrap_c 63]
  cases prog
  · simp only [Bool.false_eq_true, dite_false, ite_false,
               Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
    constructor <;> intro h <;> omega
  · simp only [dite_true, ite_true, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
    constructor
    · rintro ⟨⟨⟨hns_lo, hns_hi⟩, hblk⟩, ⟨⟨⟨⟨⟨⟨⟨⟨hss_lo, hss_se⟩, hse_hi⟩, hah_lo⟩, hah_hi⟩, hal_lo⟩, hal_hi⟩, hah_al⟩, hdc_ac⟩⟩
      rw [add_id al 1 hal0 hal1 (by decide) (by decide) (by omega) (by omega),
          wrap_id (al + 1) (by omega) (by omega)] at hah_al
      exact ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega, hah_al, by omega⟩
    · rintro ⟨hns_lo, hns_hi, hblk, hss_lo, hss_se, hse_hi, hah_lo, hah_hi, hal_lo, hal_hi, hah_al, hdc_ac⟩
      rw [add_id al 1 hal0 hal1 (by decide) (by decide) (by omega) (by omega),
          wrap_id (al + 1) (by omega) (by omega)]
      exact ⟨⟨⟨by omega, by omega⟩, by omega⟩, ⟨⟨⟨⟨⟨⟨⟨⟨by omega, by omega⟩, by omega⟩, by omega⟩, by omega⟩, by omega⟩, by omega⟩, hah_al⟩, by omega⟩⟩

theorem p13_jpeg_ac_step_ok_bounds (k r se : Int) (is_zrl : Bool)
    (hk0 : -1152921504606846976 ≤ k) (hk1 : k < 1152921504606846976)
    (hr0 : -1152921504606846976 ≤ r) (hr1 : r < 1152921504606846976)
    (hse0 : -1152921504606846976 ≤ se) (hse1 : se < 1152921504606846976) :
    (media_geom_jpeg_ac_step_ok_typed k r se is_zrl = true ↔
      (1 ≤ k ∧ k ≤ se ∧ se ≤ 63 ∧
       (if is_zrl then r = 16 ∧ k + 16 ≤ se + 1 else 0 ≤ r ∧ r ≤ 15 ∧ k + r ≤ se))) ∧
    (media_geom_jpeg_ac_step_ok_typed k r se false = true → 1 ≤ k + r ∧ k + r ≤ 63) ∧
    media_geom_jpeg_ac_step_ok_typed 48 16 63 true = true ∧
    media_geom_jpeg_ac_step_ok_typed 49 16 63 true = false := by
  have hiff : ∀ z : Bool,
      media_geom_jpeg_ac_step_ok_typed k r se z = true ↔
      (1 ≤ k ∧ k ≤ se ∧ se ≤ 63 ∧
       (if z then r = 16 ∧ k + 16 ≤ se + 1 else 0 ≤ r ∧ r ≤ 15 ∧ k + r ≤ se)) := by
    intro z
    unfold media_geom_jpeg_ac_step_ok_typed
    rw [wrap_id k hk0 hk1, wrap_id r hr0 hr1, wrap_id se hse0 hse1,
        wrap_c 0, wrap_c 1, wrap_c 15, wrap_c 16, wrap_c 63]
    cases z
    · simp only [Bool.false_eq_true, dite_false, ite_false, Bool.and_eq_true, decide_eq_true_eq]
      constructor
      · rintro ⟨⟨⟨hk_lo, hk_se⟩, hse_hi⟩, ⟨⟨hr_lo, hr_hi⟩, hkr⟩⟩
        rw [add_id k r hk0 hk1 hr0 hr1 (by omega) (by omega), wrap_id (k + r) (by omega) (by omega)] at hkr
        omega
      · rintro ⟨hk_lo, hk_se, hse_hi, hr_lo, hr_hi, hkr⟩
        rw [add_id k r hk0 hk1 hr0 hr1 (by omega) (by omega), wrap_id (k + r) (by omega) (by omega)]
        omega
    · simp only [dite_true, ite_true, Bool.and_eq_true, decide_eq_true_eq]
      constructor
      · rintro ⟨⟨⟨hk_lo, hk_se⟩, hse_hi⟩, ⟨hr16, hk16⟩⟩
        rw [add_id k 16 hk0 hk1 (by decide) (by decide) (by omega) (by omega),
            add_id se 1 hse0 hse1 (by decide) (by decide) (by omega) (by omega),
            wrap_id (k + 16) (by omega) (by omega), wrap_id (se + 1) (by omega) (by omega)] at hk16
        omega
      · rintro ⟨hk_lo, hk_se, hse_hi, hr16, hk16⟩
        rw [add_id k 16 hk0 hk1 (by decide) (by decide) (by omega) (by omega),
            add_id se 1 hse0 hse1 (by decide) (by decide) (by omega) (by omega),
            wrap_id (k + 16) (by omega) (by omega), wrap_id (se + 1) (by omega) (by omega)]
        omega
  refine ⟨hiff is_zrl, ?_, by decide, by decide⟩
  intro hf
  have h := (hiff false).mp hf
  simp only [Bool.false_eq_true, ite_false] at h
  omega

-- ===========================================================================
-- P14: JPEG encoder DQT scaling & wire-legal canonical Huffman postcondition
-- ===========================================================================

private theorem isFix_of_bounds (n : Int) (h1 : -1152921504606846976 ≤ n) (h2 : n < 1152921504606846976) :
    aIsFix n = true := by
  simp only [aIsFix, aFxHalf, decide_eq_true_eq]
  omega

private theorem isFix_c (n : Int) (h1 : -1152921504606846976 ≤ n := by decide)
    (h2 : n < 1152921504606846976 := by decide) : aIsFix n = true :=
  isFix_of_bounds n h1 h2

private theorem in61_of_bounds (n : Int) (h1 : -1152921504606846976 ≤ n) (h2 : n < 1152921504606846976) :
    aIn61 (AVal.int n) = true := by
  simp only [aIn61, decide_eq_true_eq]
  omega

private theorem ret61_of_bounds (n : Int) (h1 : -1152921504606846976 ≤ n) (h2 : n < 1152921504606846976) :
    aRet61 (AVal.int n) = AVal.int n := by
  simp only [aRet61, aIn61, decide_eq_true_eq]
  split
  · rfl
  · omega

private theorem fdiv_nonneg_bounds (a b : Int) (ha : 0 ≤ a) (hb : 1 ≤ b) :
    0 ≤ Int.fdiv a b ∧ Int.fdiv a b ≤ a := by
  rw [Int.fdiv_eq_ediv_of_nonneg a (by omega)]
  exact ⟨Int.ediv_nonneg ha (by omega), Int.ediv_le_self b ha⟩

private theorem qscale_eval (base q : Int) (hb0 : 1 ≤ base) (hb1 : base ≤ 255)
    (hq0 : 1 ≤ q) (hq1 : q ≤ 100) :
    let scale := if q < 50 then Int.fdiv 5000 q else 200 - 2 * q
    let v := Int.fdiv (base * scale + 50) 100
    let r := if v < 1 then 1 else if v > 255 then 255 else v
    jpeg_enc_geom_jpeg_enc_qscale (AVal.int base) (AVal.int q) = AVal.int r ∧ 1 ≤ r ∧ r ≤ 255 := by
  intro scale v r
  have hbase_fix : aIsFix base = true := isFix_of_bounds base (by omega) (by omega)
  have hq_fix : aIsFix q = true := isFix_of_bounds q (by omega) (by omega)
  have hscale_lo : 0 ≤ scale := by
    dsimp only [scale]
    split
    · exact (fdiv_nonneg_bounds 5000 q (by omega) hq0).1
    · omega
  have hscale_hi : scale ≤ 5000 := by
    dsimp only [scale]
    split
    · exact (fdiv_nonneg_bounds 5000 q (by omega) hq0).2
    · omega
  have hscale_fix : aIsFix scale = true := isFix_of_bounds scale (by omega) (by omega)
  have hprod_lo : 0 ≤ base * scale := Int.mul_nonneg (by omega) hscale_lo
  have hprod_hi : base * scale ≤ 255 * 5000 := mul_le_prod (by omega) hb1 hscale_lo hscale_hi
  have hnum_fix : aIsFix (base * scale + 50) = true := isFix_of_bounds _ (by omega) (by omega)
  have hv_b : 0 ≤ v ∧ v ≤ base * scale + 50 := fdiv_nonneg_bounds (base * scale + 50) 100 (by omega) (by omega)
  have hv_fix : aIsFix v = true := isFix_of_bounds v (by omega) (by omega)
  have hr_bounds : 1 ≤ r ∧ r ≤ 255 := by
    dsimp only [r]
    by_cases hv1 : v < 1
    · simp [hv1]
    · by_cases hv2 : v > 255
      · simp [hv1, hv2]
      · simp [hv1, hv2]; omega
  have hr_fix : aIsFix r = true := isFix_of_bounds r (by omega) (by omega)
  refine ⟨?_, hr_bounds.1, hr_bounds.2⟩
  unfold jpeg_enc_geom_jpeg_enc_qscale
  have hqc :
      (if aTruth (aFxLt (AVal.int q) (AVal.int 1)) then AVal.int 1
       else if aTruth (aFxGt (AVal.int q) (AVal.int 100)) then AVal.int 100 else AVal.int q) = AVal.int q := by
    simp only [aFxLt, aFxGt, hq_fix, isFix_c 1, isFix_c 100, Bool.and_self, ite_true, aBool, aTruth]
    have h1 : ¬ (q < 1) := by omega
    have h2 : ¬ (q > 100) := by omega
    simp [h1, h2]
  have hsc :
      (if aTruth (aFxLt (AVal.int q) (AVal.int 50)) then aFxDiv (AVal.int 5000) (AVal.int q)
       else aFxSub (AVal.int 200) (aFxMul (AVal.int 2) (AVal.int q))) = AVal.int scale := by
    dsimp only [scale]
    by_cases hlt : q < 50
    · have hq0ne : (q == 0) = false := by
        cases h : (q == 0)
        · rfl
        · have : q = 0 := eq_of_beq h; omega
      have hfd_b := fdiv_nonneg_bounds 5000 q (by omega) hq0
      simp only [aFxLt, aFxDiv, hq_fix, isFix_c 50, isFix_c 5000, hlt, hq0ne, decide_true, Bool.and_self,
                 Bool.not_true, Bool.false_eq_true, ite_true, ite_false, aBool, aTruth]
      congr 1
      exact wrap_id (Int.fdiv 5000 q) (by omega) (by omega)
    · simp only [aFxLt, aFxMul, aFxSub, hq_fix, isFix_c 50, isFix_c 2, isFix_c 200, hlt, decide_false,
                 Bool.and_self, Bool.false_eq_true, ite_true, ite_false, aBool, aTruth]
      have hm : aFxMulInt 2 q = 2 * q := mul_id 2 q (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)
      rw [hm]
      have h2q_fix : aIsFix (2 * q) = true := isFix_of_bounds _ (by omega) (by omega)
      simp only [h2q_fix, Bool.and_self, ite_true]
      congr 1
      exact sub_id 200 (2 * q) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)
  have hv_eq :
      aFxDiv (aFxAdd (aFxMul (AVal.int base) (AVal.int scale)) (AVal.int 50)) (AVal.int 100) = AVal.int v := by
    simp only [aFxMul, hbase_fix, hscale_fix, Bool.and_self, ite_true]
    rw [mul_id base scale (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    have hpm_fix : aIsFix (base * scale) = true := isFix_of_bounds _ (by omega) (by omega)
    simp only [aFxAdd, hpm_fix, isFix_c 50, Bool.and_self, ite_true]
    rw [add_id (base * scale) 50 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
    have h100ne : ((100 : Int) == 0) = false := by decide
    simp only [aFxDiv, hnum_fix, isFix_c 100, h100ne, Bool.and_self, Bool.not_true, Bool.false_eq_true, ite_false]
    congr 1
    exact wrap_id v (by omega) (by omega)
  have hcl :
      (if aTruth (aFxLt (AVal.int v) (AVal.int 1)) then AVal.int 1
       else if aTruth (aFxGt (AVal.int v) (AVal.int 255)) then AVal.int 255 else AVal.int v) = AVal.int r := by
    dsimp only [r]
    simp only [aFxLt, aFxGt, hv_fix, isFix_c 1, isFix_c 255, Bool.and_self, ite_true, aBool, aTruth]
    by_cases hv1 : v < 1
    · simp [hv1]
    · by_cases hv2 : v > 255
      · simp [hv1, hv2]
      · simp [hv1, hv2]
  have hgb : aIn61 (AVal.int base) = true := in61_of_bounds base (by omega) (by omega)
  have hgq : aIn61 (AVal.int q) = true := in61_of_bounds q (by omega) (by omega)
  simp only [aGuard, hgb, hgq, ite_true]
  rw [hqc, hsc, hv_eq, hcl]
  exact ret61_of_bounds r (by omega) (by omega)

theorem p14_jpeg_enc_qscale_bounds (base q : Int)
    (hb0 : 1 ≤ base) (hb1 : base ≤ 255) (hq0 : 1 ≤ q) (hq1 : q ≤ 100) :
    (∃ r : Int, jpeg_enc_geom_jpeg_enc_qscale (AVal.int base) (AVal.int q) = AVal.int r ∧
      1 ≤ r ∧ r ≤ 255) ∧
    jpeg_enc_geom_jpeg_enc_qscale (AVal.int base) (AVal.int 50) = AVal.int base := by
  constructor
  · have h := qscale_eval base q hb0 hb1 hq0 hq1
    exact ⟨_, h.1, h.2.1, h.2.2⟩
  · have h50 := (qscale_eval base 50 hb0 hb1 (by omega) (by omega)).1
    rw [h50]
    congr 1
    have hdiv : Int.fdiv (base * 100 + 50) 100 = base := by
      rw [Int.fdiv_eq_ediv_of_nonneg (base * 100 + 50) (by omega)]
      omega
    have hlt50 : ¬ ((50 : Int) < 50) := by omega
    simp only [hlt50, ite_false]
    have h200 : (200 : Int) - 2 * 50 = 100 := by decide
    rw [h200, hdiv]
    have h1 : ¬ (base < 1) := by omega
    have h2 : ¬ (base > 255) := by omega
    simp [h1, h2]

theorem p14_jpeg_enc_huff_kraft_ok_sound
    (b1 b2 b3 b4 b5 b6 b7 b8 b9 b10 b11 b12 b13 b14 b15 b16 : Int)
    (h1l : -1152921504606846976 ≤ b1) (h1u : b1 < 1152921504606846976)
    (h2l : -1152921504606846976 ≤ b2) (h2u : b2 < 1152921504606846976)
    (h3l : -1152921504606846976 ≤ b3) (h3u : b3 < 1152921504606846976)
    (h4l : -1152921504606846976 ≤ b4) (h4u : b4 < 1152921504606846976)
    (h5l : -1152921504606846976 ≤ b5) (h5u : b5 < 1152921504606846976)
    (h6l : -1152921504606846976 ≤ b6) (h6u : b6 < 1152921504606846976)
    (h7l : -1152921504606846976 ≤ b7) (h7u : b7 < 1152921504606846976)
    (h8l : -1152921504606846976 ≤ b8) (h8u : b8 < 1152921504606846976)
    (h9l : -1152921504606846976 ≤ b9) (h9u : b9 < 1152921504606846976)
    (h10l : -1152921504606846976 ≤ b10) (h10u : b10 < 1152921504606846976)
    (h11l : -1152921504606846976 ≤ b11) (h11u : b11 < 1152921504606846976)
    (h12l : -1152921504606846976 ≤ b12) (h12u : b12 < 1152921504606846976)
    (h13l : -1152921504606846976 ≤ b13) (h13u : b13 < 1152921504606846976)
    (h14l : -1152921504606846976 ≤ b14) (h14u : b14 < 1152921504606846976)
    (h15l : -1152921504606846976 ≤ b15) (h15u : b15 < 1152921504606846976)
    (h16l : -1152921504606846976 ≤ b16) (h16u : b16 < 1152921504606846976) :
    jpeg_enc_geom_jpeg_enc_huff_kraft_ok_typed b1 b2 b3 b4 b5 b6 b7 b8 b9 b10 b11 b12 b13 b14 b15 b16 = true →
    (0 ≤ b1 ∧ b1 ≤ 255) ∧ (0 ≤ b2 ∧ b2 ≤ 255) ∧ (0 ≤ b3 ∧ b3 ≤ 255) ∧ (0 ≤ b4 ∧ b4 ≤ 255) ∧
    (0 ≤ b5 ∧ b5 ≤ 255) ∧ (0 ≤ b6 ∧ b6 ≤ 255) ∧ (0 ≤ b7 ∧ b7 ≤ 255) ∧ (0 ≤ b8 ∧ b8 ≤ 255) ∧
    (0 ≤ b9 ∧ b9 ≤ 255) ∧ (0 ≤ b10 ∧ b10 ≤ 255) ∧ (0 ≤ b11 ∧ b11 ≤ 255) ∧ (0 ≤ b12 ∧ b12 ≤ 255) ∧
    (0 ≤ b13 ∧ b13 ≤ 255) ∧ (0 ≤ b14 ∧ b14 ≤ 255) ∧ (0 ≤ b15 ∧ b15 ≤ 255) ∧ (0 ≤ b16 ∧ b16 ≤ 255) ∧
    1 ≤ b1 + b2 + b3 + b4 + b5 + b6 + b7 + b8 + b9 + b10 + b11 + b12 + b13 + b14 + b15 + b16 ∧
    b1 + b2 + b3 + b4 + b5 + b6 + b7 + b8 + b9 + b10 + b11 + b12 + b13 + b14 + b15 + b16 ≤ 256 ∧
    b1 * 32768 + b2 * 16384 + b3 * 8192 + b4 * 4096 + b5 * 2048 + b6 * 1024 + b7 * 512 + b8 * 256 +
    b9 * 128 + b10 * 64 + b11 * 32 + b12 * 16 + b13 * 8 + b14 * 4 + b15 * 2 + b16 < 65536 := by
  intro hok
  unfold jpeg_enc_geom_jpeg_enc_huff_kraft_ok_typed at hok
  cases hbo : jpeg_enc_geom_counts_byte_ok_typed b1 b2 b3 b4 b5 b6 b7 b8 b9 b10 b11 b12 b13 b14 b15 b16
  · simp [hbo] at hok
  · simp only [hbo, Bool.not_true, Bool.false_eq_true, dite_false, Bool.and_eq_true, decide_eq_true_eq] at hok
    unfold jpeg_enc_geom_counts_byte_ok_typed at hbo
    rw [wrap_id b1 h1l h1u, wrap_id b2 h2l h2u, wrap_id b3 h3l h3u, wrap_id b4 h4l h4u,
        wrap_id b5 h5l h5u, wrap_id b6 h6l h6u, wrap_id b7 h7l h7u, wrap_id b8 h8l h8u,
        wrap_id b9 h9l h9u, wrap_id b10 h10l h10u, wrap_id b11 h11l h11u, wrap_id b12 h12l h12u,
        wrap_id b13 h13l h13u, wrap_id b14 h14l h14u, wrap_id b15 h15l h15u, wrap_id b16 h16l h16u,
        wrap_c 0, wrap_c 255] at hbo
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hbo
    rcases hbo with ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨h1a, h1b⟩, h2a⟩, h2b⟩, h3a⟩, h3b⟩, h4a⟩, h4b⟩, h5a⟩, h5b⟩, h6a⟩, h6b⟩, h7a⟩, h7b⟩, h8a⟩, h8b⟩, h9a⟩, h9b⟩, h10a⟩, h10b⟩, h11a⟩, h11b⟩, h12a⟩, h12b⟩, h13a⟩, h13b⟩, h14a⟩, h14b⟩, h15a⟩, h15b⟩, h16a⟩, h16b⟩
    have hsum_eq :
        jpeg_enc_geom_counts_sum_typed b1 b2 b3 b4 b5 b6 b7 b8 b9 b10 b11 b12 b13 b14 b15 b16 =
        b1 + b2 + b3 + b4 + b5 + b6 + b7 + b8 + b9 + b10 + b11 + b12 + b13 + b14 + b15 + b16 := by
      unfold jpeg_enc_geom_counts_sum_typed
      rw [add_id b1 b2 h1l h1u h2l h2u (by omega) (by omega),
          add_id b3 b4 h3l h3u h4l h4u (by omega) (by omega),
          add_id b5 b6 h5l h5u h6l h6u (by omega) (by omega),
          add_id b7 b8 h7l h7u h8l h8u (by omega) (by omega),
          add_id b9 b10 h9l h9u h10l h10u (by omega) (by omega),
          add_id b11 b12 h11l h11u h12l h12u (by omega) (by omega),
          add_id b13 b14 h13l h13u h14l h14u (by omega) (by omega),
          add_id b15 b16 h15l h15u h16l h16u (by omega) (by omega),
          add_id (b1 + b2) (b3 + b4) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id (b5 + b6) (b7 + b8) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id (b9 + b10) (b11 + b12) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id (b13 + b14) (b15 + b16) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id (b1 + b2 + (b3 + b4)) (b5 + b6 + (b7 + b8)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id (b9 + b10 + (b11 + b12)) (b13 + b14 + (b15 + b16)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
      omega
    have hkraft_eq :
        jpeg_enc_geom_counts_kraft_typed b1 b2 b3 b4 b5 b6 b7 b8 b9 b10 b11 b12 b13 b14 b15 b16 =
        b1 * 32768 + b2 * 16384 + b3 * 8192 + b4 * 4096 + b5 * 2048 + b6 * 1024 + b7 * 512 + b8 * 256 +
        b9 * 128 + b10 * 64 + b11 * 32 + b12 * 16 + b13 * 8 + b14 * 4 + b15 * 2 + b16 := by
      unfold jpeg_enc_geom_counts_kraft_typed
      dsimp only []
      rw [mul_id b1 32768 h1l h1u (by decide) (by decide) (by omega) (by omega),
          mul_id b2 16384 h2l h2u (by decide) (by decide) (by omega) (by omega),
          mul_id b3 8192 h3l h3u (by decide) (by decide) (by omega) (by omega),
          mul_id b4 4096 h4l h4u (by decide) (by decide) (by omega) (by omega),
          mul_id b5 2048 h5l h5u (by decide) (by decide) (by omega) (by omega),
          mul_id b6 1024 h6l h6u (by decide) (by decide) (by omega) (by omega),
          mul_id b7 512 h7l h7u (by decide) (by decide) (by omega) (by omega),
          mul_id b8 256 h8l h8u (by decide) (by decide) (by omega) (by omega),
          mul_id b9 128 h9l h9u (by decide) (by decide) (by omega) (by omega),
          mul_id b10 64 h10l h10u (by decide) (by decide) (by omega) (by omega),
          mul_id b11 32 h11l h11u (by decide) (by decide) (by omega) (by omega),
          mul_id b12 16 h12l h12u (by decide) (by decide) (by omega) (by omega),
          mul_id b13 8 h13l h13u (by decide) (by decide) (by omega) (by omega),
          mul_id b14 4 h14l h14u (by decide) (by decide) (by omega) (by omega),
          mul_id b15 2 h15l h15u (by decide) (by decide) (by omega) (by omega),
          add_id (b1 * 32768) (b2 * 16384) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id (b3 * 8192) (b4 * 4096) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id (b5 * 2048) (b6 * 1024) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id (b7 * 512) (b8 * 256) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id (b9 * 128) (b10 * 64) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id (b11 * 32) (b12 * 16) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id (b13 * 8) (b14 * 4) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id (b15 * 2) b16 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id (b1 * 32768 + b2 * 16384) (b3 * 8192 + b4 * 4096) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id (b5 * 2048 + b6 * 1024) (b7 * 512 + b8 * 256) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id (b9 * 128 + b10 * 64) (b11 * 32 + b12 * 16) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id (b13 * 8 + b14 * 4) (b15 * 2 + b16) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id (b1 * 32768 + b2 * 16384 + (b3 * 8192 + b4 * 4096)) (b5 * 2048 + b6 * 1024 + (b7 * 512 + b8 * 256)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id (b9 * 128 + b10 * 64 + (b11 * 32 + b12 * 16)) (b13 * 8 + b14 * 4 + (b15 * 2 + b16)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          add_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
      omega
    rw [hsum_eq, hkraft_eq, wrap_c 1, wrap_c 256, wrap_c 65536,
        wrap_id (b1 + b2 + b3 + b4 + b5 + b6 + b7 + b8 + b9 + b10 + b11 + b12 + b13 + b14 + b15 + b16) (by omega) (by omega),
        wrap_id (b1 * 32768 + b2 * 16384 + b3 * 8192 + b4 * 4096 + b5 * 2048 + b6 * 1024 + b7 * 512 + b8 * 256 +
                 b9 * 128 + b10 * 64 + b11 * 32 + b12 * 16 + b13 * 8 + b14 * 4 + b15 * 2 + b16) (by omega) (by omega)] at hok
    omega

-- ===========================================================================
-- P15: EXIF TIFF IFD0 bounds and D4 dihedral orientation geometry
-- ===========================================================================

theorem p15_exif_tiff_slice_safe (buf_len off slen : Int)
    (hb0 : -1152921504606846976 ≤ buf_len) (hb1 : buf_len < 1152921504606846976)
    (ho0 : -1152921504606846976 ≤ off) (ho1 : off < 1152921504606846976)
    (hl0 : -1152921504606846976 ≤ slen) (hl1 : slen < 1152921504606846976) :
    media_exif_geom_exif_tiff_slice_ok_typed buf_len off slen = true ↔
      (0 ≤ buf_len ∧ 0 ≤ off ∧ off ≤ buf_len ∧ 8 ≤ slen ∧ off + slen ≤ buf_len) := by
  unfold media_exif_geom_exif_tiff_slice_ok_typed
  rw [wrap_id buf_len hb0 hb1, wrap_id off ho0 ho1, wrap_id slen hl0 hl1, wrap_c 0, wrap_c 8]
  constructor
  · intro h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    rcases h with ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩
    rw [sub_id buf_len off hb0 hb1 ho0 ho1 (by omega) (by omega),
        wrap_id (buf_len - off) (by omega) (by omega)] at h5
    omega
  · intro ⟨h1, h2, h3, h4, h5⟩
    rw [sub_id buf_len off hb0 hb1 ho0 ho1 (by omega) (by omega),
        wrap_id (buf_len - off) (by omega) (by omega)]
    simp only [Bool.and_eq_true, decide_eq_true_eq]
    omega

theorem p15_exif_ifd_hdr_safe (buf_len off eff_len ifd0_off : Int)
    (hb0 : -1152921504606846976 ≤ buf_len) (hb1 : buf_len < 1152921504606846976)
    (ho0 : -1152921504606846976 ≤ off) (ho1 : off < 1152921504606846976)
    (he0 : -1152921504606846976 ≤ eff_len) (he1 : eff_len < 1152921504606846976)
    (hi0 : -1152921504606846976 ≤ ifd0_off) (hi1 : ifd0_off < 1152921504606846976) :
    media_exif_geom_exif_ifd_hdr_ok_typed buf_len off eff_len ifd0_off = true →
      (0 ≤ off ∧ 8 ≤ eff_len ∧ eff_len ≤ 65536 ∧ off + eff_len ≤ buf_len ∧
       8 ≤ ifd0_off ∧ ifd0_off + 2 ≤ eff_len ∧ off + ifd0_off + 2 ≤ buf_len) := by
  intro h
  unfold media_exif_geom_exif_ifd_hdr_ok_typed at h
  rw [wrap_id buf_len hb0 hb1, wrap_id off ho0 ho1, wrap_id eff_len he0 he1, wrap_id ifd0_off hi0 hi1,
      wrap_c 0, wrap_c 8, wrap_c 65536] at h
  simp only [Bool.and_eq_true, decide_eq_true_eq] at h
  rcases h with ⟨⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩, h8⟩
  rw [sub_id buf_len off hb0 hb1 ho0 ho1 (by omega) (by omega),
      wrap_id (buf_len - off) (by omega) (by omega)] at h6
  rw [sub_id eff_len 2 he0 he1 (by decide) (by decide) (by omega) (by omega),
      wrap_id (eff_len - 2) (by omega) (by omega)] at h8
  omega

theorem p15_exif_ifd_entries_safe (buf_len off eff_len ifd0_off count i : Int)
    (hb0 : -1152921504606846976 ≤ buf_len) (hb1 : buf_len < 1152921504606846976)
    (ho0 : -1152921504606846976 ≤ off) (ho1 : off < 1152921504606846976)
    (he0 : -1152921504606846976 ≤ eff_len) (he1 : eff_len < 1152921504606846976)
    (hi0 : -1152921504606846976 ≤ ifd0_off) (hi1 : ifd0_off < 1152921504606846976)
    (hc0 : -1152921504606846976 ≤ count) (hc1 : count < 1152921504606846976) :
    media_exif_geom_exif_ifd_entries_ok_typed buf_len off eff_len ifd0_off count = true →
      (0 ≤ count ∧ count ≤ 256 ∧
       ifd0_off + 2 + 12 * count + 4 ≤ eff_len ∧
       off + ifd0_off + 2 + 12 * count + 4 ≤ buf_len ∧
       (0 ≤ i → i < count →
         off ≤ off + ifd0_off + 2 + 12 * i ∧
         off + ifd0_off + 2 + 12 * i + 12 ≤ off + eff_len ∧
         off + ifd0_off + 2 + 12 * i + 12 ≤ buf_len)) := by
  intro h
  unfold media_exif_geom_exif_ifd_entries_ok_typed at h
  simp only [Bool.and_eq_true, decide_eq_true_eq] at h
  rcases h with ⟨⟨⟨hhdr, hc_ge⟩, hc_le⟩, hfit⟩
  have hh := p15_exif_ifd_hdr_safe buf_len off eff_len ifd0_off hb0 hb1 ho0 ho1 he0 he1 hi0 hi1 hhdr
  rw [wrap_id count hc0 hc1, wrap_c 0] at hc_ge
  rw [wrap_id count hc0 hc1, wrap_c 256] at hc_le
  rw [add_id ifd0_off 6 hi0 hi1 (by decide) (by decide) (by omega) (by omega),
      mul_id 12 count (by decide) (by decide) hc0 hc1 (by omega) (by omega),
      add_id (ifd0_off + 6) (12 * count) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      wrap_id (ifd0_off + 6 + 12 * count) (by omega) (by omega),
      wrap_id eff_len he0 he1] at hfit
  refine ⟨by omega, by omega, by omega, by omega, fun hi_ge hi_lt => ?_⟩
  omega

theorem p15_d4_dst_dims_preserve_pixels (w h o : Int)
    (hw0 : 1 ≤ w) (hw1 : w < 1152921504606846976)
    (hh0 : 1 ≤ h) (hh1 : h < 1152921504606846976)
    (ho0 : 1 ≤ o) (ho1 : o ≤ 8) :
    let dw := media_exif_geom_d4_dst_w_typed w h o
    let dh := media_exif_geom_d4_dst_h_typed w h o
    1 ≤ dw ∧ 1 ≤ dh ∧ dw * dh = w * h ∧
    (o ≤ 4 → dw = w ∧ dh = h) ∧
    (5 ≤ o → dw = h ∧ dh = w) := by
  dsimp only []
  have _ := hw1; have _ := hh1
  unfold media_exif_geom_d4_dst_w_typed media_exif_geom_d4_dst_h_typed
  rw [wrap_id o (by omega) (by omega), wrap_c 5, wrap_c 8]
  by_cases h5 : 5 ≤ o
  · have hcond : ((decide (o ≥ 5) && decide (o ≤ 8)) = true) := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_left hcond, dite_eq_left hcond]
    exact ⟨hh0, hw0, Int.mul_comm h w, fun h4 => by omega, fun _ => ⟨rfl, rfl⟩⟩
  · have hcond : ¬((decide (o ≥ 5) && decide (o ≤ 8)) = true) := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_right hcond, dite_eq_right hcond]
    exact ⟨hw0, hh0, rfl, fun _ => ⟨rfl, rfl⟩, fun h5' => by omega⟩

private theorem d4_map_x_cases (w h dx dy : Int) :
    media_exif_geom_d4_map_x_typed w h 1 dx dy = dx ∧
    media_exif_geom_d4_map_x_typed w h 2 dx dy = aFxSubInt (aFxSubInt w 1) dx ∧
    media_exif_geom_d4_map_x_typed w h 3 dx dy = aFxSubInt (aFxSubInt w 1) dx ∧
    media_exif_geom_d4_map_x_typed w h 4 dx dy = dx ∧
    media_exif_geom_d4_map_x_typed w h 5 dx dy = dy ∧
    media_exif_geom_d4_map_x_typed w h 6 dx dy = dy ∧
    media_exif_geom_d4_map_x_typed w h 7 dx dy = aFxSubInt (aFxSubInt w 1) dy ∧
    media_exif_geom_d4_map_x_typed w h 8 dx dy = aFxSubInt (aFxSubInt w 1) dy := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold media_exif_geom_d4_map_x_typed; rw [wrap_c 1, wrap_c 2, wrap_c 3, wrap_c 5, wrap_c 6, wrap_c 7, wrap_c 8]; rfl
  · unfold media_exif_geom_d4_map_x_typed; rw [wrap_c 2, wrap_c 3]; rfl
  · unfold media_exif_geom_d4_map_x_typed; rw [wrap_c 2, wrap_c 3]; rfl
  · unfold media_exif_geom_d4_map_x_typed; rw [wrap_c 4, wrap_c 2, wrap_c 3, wrap_c 5, wrap_c 6, wrap_c 7, wrap_c 8]; rfl
  · unfold media_exif_geom_d4_map_x_typed; rw [wrap_c 5, wrap_c 2, wrap_c 3, wrap_c 6]; rfl
  · unfold media_exif_geom_d4_map_x_typed; rw [wrap_c 6, wrap_c 2, wrap_c 3, wrap_c 5]; rfl
  · unfold media_exif_geom_d4_map_x_typed; rw [wrap_c 7, wrap_c 2, wrap_c 3, wrap_c 5, wrap_c 6, wrap_c 8]; rfl
  · unfold media_exif_geom_d4_map_x_typed; rw [wrap_c 8, wrap_c 2, wrap_c 3, wrap_c 5, wrap_c 6, wrap_c 7]; rfl

private theorem d4_map_y_cases (w h dx dy : Int) :
    media_exif_geom_d4_map_y_typed w h 1 dx dy = dy ∧
    media_exif_geom_d4_map_y_typed w h 2 dx dy = dy ∧
    media_exif_geom_d4_map_y_typed w h 3 dx dy = aFxSubInt (aFxSubInt h 1) dy ∧
    media_exif_geom_d4_map_y_typed w h 4 dx dy = aFxSubInt (aFxSubInt h 1) dy ∧
    media_exif_geom_d4_map_y_typed w h 5 dx dy = dx ∧
    media_exif_geom_d4_map_y_typed w h 6 dx dy = aFxSubInt (aFxSubInt h 1) dx ∧
    media_exif_geom_d4_map_y_typed w h 7 dx dy = aFxSubInt (aFxSubInt h 1) dx ∧
    media_exif_geom_d4_map_y_typed w h 8 dx dy = dx := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold media_exif_geom_d4_map_y_typed; rw [wrap_c 1, wrap_c 3, wrap_c 4, wrap_c 5, wrap_c 8, wrap_c 6, wrap_c 7]; rfl
  · unfold media_exif_geom_d4_map_y_typed; rw [wrap_c 2, wrap_c 3, wrap_c 4, wrap_c 5, wrap_c 8, wrap_c 6, wrap_c 7]; rfl
  · unfold media_exif_geom_d4_map_y_typed; rw [wrap_c 3, wrap_c 4]; rfl
  · unfold media_exif_geom_d4_map_y_typed; rw [wrap_c 4, wrap_c 3]; rfl
  · unfold media_exif_geom_d4_map_y_typed; rw [wrap_c 5, wrap_c 3, wrap_c 4, wrap_c 8]; rfl
  · unfold media_exif_geom_d4_map_y_typed; rw [wrap_c 6, wrap_c 3, wrap_c 4, wrap_c 5, wrap_c 8, wrap_c 7]; rfl
  · unfold media_exif_geom_d4_map_y_typed; rw [wrap_c 7, wrap_c 3, wrap_c 4, wrap_c 5, wrap_c 8, wrap_c 6]; rfl
  · unfold media_exif_geom_d4_map_y_typed; rw [wrap_c 8, wrap_c 3, wrap_c 4, wrap_c 5]; rfl

theorem p15_d4_map_in_bounds (w h o dx dy : Int)
    (hw0 : 1 ≤ w) (hw1 : w < 1152921504606846976)
    (hh0 : 1 ≤ h) (hh1 : h < 1152921504606846976)
    (ho0 : 1 ≤ o) (ho1 : o ≤ 8)
    (hdx0 : 0 ≤ dx) (hdx1 : dx < media_exif_geom_d4_dst_w_typed w h o)
    (hdy0 : 0 ≤ dy) (hdy1 : dy < media_exif_geom_d4_dst_h_typed w h o) :
    let sx := media_exif_geom_d4_map_x_typed w h o dx dy
    let sy := media_exif_geom_d4_map_y_typed w h o dx dy
    0 ≤ sx ∧ sx < w ∧ 0 ≤ sy ∧ sy < h := by
  dsimp only []
  have hd := p15_d4_dst_dims_preserve_pixels w h o hw0 hw1 hh0 hh1 ho0 ho1
  dsimp only [] at hd
  have hx := d4_map_x_cases w h dx dy
  have hy := d4_map_y_cases w h dx dy
  have hcase : o = 1 ∨ o = 2 ∨ o = 3 ∨ o = 4 ∨ o = 5 ∨ o = 6 ∨ o = 7 ∨ o = 8 := by omega
  rcases hcase with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  · rw [(hd.2.2.2.1 (by omega)).1] at hdx1; rw [(hd.2.2.2.1 (by omega)).2] at hdy1
    rw [hx.1, hy.1]; omega
  · rw [(hd.2.2.2.1 (by omega)).1] at hdx1; rw [(hd.2.2.2.1 (by omega)).2] at hdy1
    rw [hx.2.1, hy.2.1,
        sub_id w 1 (by omega) hw1 (by decide) (by decide) (by omega) (by omega),
        sub_id (w - 1) dx (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    omega
  · rw [(hd.2.2.2.1 (by omega)).1] at hdx1; rw [(hd.2.2.2.1 (by omega)).2] at hdy1
    rw [hx.2.2.1, hy.2.2.1,
        sub_id w 1 (by omega) hw1 (by decide) (by decide) (by omega) (by omega),
        sub_id (w - 1) dx (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        sub_id h 1 (by omega) hh1 (by decide) (by decide) (by omega) (by omega),
        sub_id (h - 1) dy (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    omega
  · rw [(hd.2.2.2.1 (by omega)).1] at hdx1; rw [(hd.2.2.2.1 (by omega)).2] at hdy1
    rw [hx.2.2.2.1, hy.2.2.2.1,
        sub_id h 1 (by omega) hh1 (by decide) (by decide) (by omega) (by omega),
        sub_id (h - 1) dy (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    omega
  · rw [(hd.2.2.2.2 (by omega)).1] at hdx1; rw [(hd.2.2.2.2 (by omega)).2] at hdy1
    rw [hx.2.2.2.2.1, hy.2.2.2.2.1]; omega
  · rw [(hd.2.2.2.2 (by omega)).1] at hdx1; rw [(hd.2.2.2.2 (by omega)).2] at hdy1
    rw [hx.2.2.2.2.2.1, hy.2.2.2.2.2.1,
        sub_id h 1 (by omega) hh1 (by decide) (by decide) (by omega) (by omega),
        sub_id (h - 1) dx (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    omega
  · rw [(hd.2.2.2.2 (by omega)).1] at hdx1; rw [(hd.2.2.2.2 (by omega)).2] at hdy1
    rw [hx.2.2.2.2.2.2.1, hy.2.2.2.2.2.2.1,
        sub_id w 1 (by omega) hw1 (by decide) (by decide) (by omega) (by omega),
        sub_id (w - 1) dy (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        sub_id h 1 (by omega) hh1 (by decide) (by decide) (by omega) (by omega),
        sub_id (h - 1) dx (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    omega
  · rw [(hd.2.2.2.2 (by omega)).1] at hdx1; rw [(hd.2.2.2.2 (by omega)).2] at hdy1
    rw [hx.2.2.2.2.2.2.2, hy.2.2.2.2.2.2.2,
        sub_id w 1 (by omega) hw1 (by decide) (by decide) (by omega) (by omega),
        sub_id (w - 1) dy (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    omega

private theorem d4_roundtrip_fwd (w h o dx dy : Int)
    (hw0 : 1 ≤ w) (hw1 : w < 1152921504606846976)
    (hh0 : 1 ≤ h) (hh1 : h < 1152921504606846976)
    (ho0 : 1 ≤ o) (ho1 : o ≤ 8)
    (hdx0 : 0 ≤ dx) (hdx1 : dx < media_exif_geom_d4_dst_w_typed w h o)
    (hdy0 : 0 ≤ dy) (hdy1 : dy < media_exif_geom_d4_dst_h_typed w h o) :
    let dw := media_exif_geom_d4_dst_w_typed w h o
    let dh := media_exif_geom_d4_dst_h_typed w h o
    let inv := media_exif_geom_d4_inv_typed o
    let sx := media_exif_geom_d4_map_x_typed w h o dx dy
    let sy := media_exif_geom_d4_map_y_typed w h o dx dy
    media_exif_geom_d4_map_x_typed dw dh inv sx sy = dx ∧
    media_exif_geom_d4_map_y_typed dw dh inv sx sy = dy := by
  dsimp only []
  have hd := p15_d4_dst_dims_preserve_pixels w h o hw0 hw1 hh0 hh1 ho0 ho1
  dsimp only [] at hd
  have hcase : o = 1 ∨ o = 2 ∨ o = 3 ∨ o = 4 ∨ o = 5 ∨ o = 6 ∨ o = 7 ∨ o = 8 := by omega
  rcases hcase with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  · have hdw : media_exif_geom_d4_dst_w_typed w h 1 = w := (hd.2.2.2.1 (by omega)).1
    have hdh : media_exif_geom_d4_dst_h_typed w h 1 = h := (hd.2.2.2.1 (by omega)).2
    have hinv : media_exif_geom_d4_inv_typed 1 = 1 := by decide
    rw [hdw, hdh, hinv, (d4_map_x_cases w h dx dy).1, (d4_map_y_cases w h dx dy).1,
        (d4_map_x_cases w h dx dy).1, (d4_map_y_cases w h dx dy).1]
    exact ⟨rfl, rfl⟩
  · have hdw : media_exif_geom_d4_dst_w_typed w h 2 = w := (hd.2.2.2.1 (by omega)).1
    have hdh : media_exif_geom_d4_dst_h_typed w h 2 = h := (hd.2.2.2.1 (by omega)).2
    have hinv : media_exif_geom_d4_inv_typed 2 = 2 := by decide
    rw [hdw, hdh, hinv]; rw [hdw] at hdx1; rw [hdh] at hdy1
    rw [(d4_map_x_cases w h dx dy).2.1, (d4_map_y_cases w h dx dy).2.1]
    rw [sub_id w 1 (by omega) hw1 (by decide) (by decide) (by omega) (by omega),
        sub_id (w - 1) dx (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    rw [(d4_map_x_cases w h (w - 1 - dx) dy).2.1, (d4_map_y_cases w h (w - 1 - dx) dy).2.1,
        sub_id w 1 (by omega) hw1 (by decide) (by decide) (by omega) (by omega),
        sub_id (w - 1) (w - 1 - dx) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    omega
  · have hdw : media_exif_geom_d4_dst_w_typed w h 3 = w := (hd.2.2.2.1 (by omega)).1
    have hdh : media_exif_geom_d4_dst_h_typed w h 3 = h := (hd.2.2.2.1 (by omega)).2
    have hinv : media_exif_geom_d4_inv_typed 3 = 3 := by decide
    rw [hdw, hdh, hinv]; rw [hdw] at hdx1; rw [hdh] at hdy1
    rw [(d4_map_x_cases w h dx dy).2.2.1, (d4_map_y_cases w h dx dy).2.2.1]
    rw [sub_id w 1 (by omega) hw1 (by decide) (by decide) (by omega) (by omega),
        sub_id (w - 1) dx (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        sub_id h 1 (by omega) hh1 (by decide) (by decide) (by omega) (by omega),
        sub_id (h - 1) dy (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    rw [(d4_map_x_cases w h (w - 1 - dx) (h - 1 - dy)).2.2.1, (d4_map_y_cases w h (w - 1 - dx) (h - 1 - dy)).2.2.1,
        sub_id w 1 (by omega) hw1 (by decide) (by decide) (by omega) (by omega),
        sub_id (w - 1) (w - 1 - dx) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        sub_id h 1 (by omega) hh1 (by decide) (by decide) (by omega) (by omega),
        sub_id (h - 1) (h - 1 - dy) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    omega
  · have hdw : media_exif_geom_d4_dst_w_typed w h 4 = w := (hd.2.2.2.1 (by omega)).1
    have hdh : media_exif_geom_d4_dst_h_typed w h 4 = h := (hd.2.2.2.1 (by omega)).2
    have hinv : media_exif_geom_d4_inv_typed 4 = 4 := by decide
    rw [hdw, hdh, hinv]; rw [hdw] at hdx1; rw [hdh] at hdy1
    rw [(d4_map_x_cases w h dx dy).2.2.2.1, (d4_map_y_cases w h dx dy).2.2.2.1]
    rw [sub_id h 1 (by omega) hh1 (by decide) (by decide) (by omega) (by omega),
        sub_id (h - 1) dy (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    rw [(d4_map_x_cases w h dx (h - 1 - dy)).2.2.2.1, (d4_map_y_cases w h dx (h - 1 - dy)).2.2.2.1,
        sub_id h 1 (by omega) hh1 (by decide) (by decide) (by omega) (by omega),
        sub_id (h - 1) (h - 1 - dy) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    omega
  · have hdw : media_exif_geom_d4_dst_w_typed w h 5 = h := (hd.2.2.2.2 (by omega)).1
    have hdh : media_exif_geom_d4_dst_h_typed w h 5 = w := (hd.2.2.2.2 (by omega)).2
    have hinv : media_exif_geom_d4_inv_typed 5 = 5 := by decide
    rw [hdw, hdh, hinv, (d4_map_x_cases w h dx dy).2.2.2.2.1, (d4_map_y_cases w h dx dy).2.2.2.2.1,
        (d4_map_x_cases h w dy dx).2.2.2.2.1, (d4_map_y_cases h w dy dx).2.2.2.2.1]
    exact ⟨rfl, rfl⟩
  · have hdw : media_exif_geom_d4_dst_w_typed w h 6 = h := (hd.2.2.2.2 (by omega)).1
    have hdh : media_exif_geom_d4_dst_h_typed w h 6 = w := (hd.2.2.2.2 (by omega)).2
    have hinv : media_exif_geom_d4_inv_typed 6 = 8 := by decide
    rw [hdw, hdh, hinv]; rw [hdw] at hdx1; rw [hdh] at hdy1
    rw [(d4_map_x_cases w h dx dy).2.2.2.2.2.1, (d4_map_y_cases w h dx dy).2.2.2.2.2.1]
    rw [sub_id h 1 (by omega) hh1 (by decide) (by decide) (by omega) (by omega),
        sub_id (h - 1) dx (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    rw [(d4_map_x_cases h w dy (h - 1 - dx)).2.2.2.2.2.2.2, (d4_map_y_cases h w dy (h - 1 - dx)).2.2.2.2.2.2.2,
        sub_id h 1 (by omega) hh1 (by decide) (by decide) (by omega) (by omega),
        sub_id (h - 1) (h - 1 - dx) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    omega
  · have hdw : media_exif_geom_d4_dst_w_typed w h 7 = h := (hd.2.2.2.2 (by omega)).1
    have hdh : media_exif_geom_d4_dst_h_typed w h 7 = w := (hd.2.2.2.2 (by omega)).2
    have hinv : media_exif_geom_d4_inv_typed 7 = 7 := by decide
    rw [hdw, hdh, hinv]; rw [hdw] at hdx1; rw [hdh] at hdy1
    rw [(d4_map_x_cases w h dx dy).2.2.2.2.2.2.1, (d4_map_y_cases w h dx dy).2.2.2.2.2.2.1]
    rw [sub_id w 1 (by omega) hw1 (by decide) (by decide) (by omega) (by omega),
        sub_id (w - 1) dy (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        sub_id h 1 (by omega) hh1 (by decide) (by decide) (by omega) (by omega),
        sub_id (h - 1) dx (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    rw [(d4_map_x_cases h w (w - 1 - dy) (h - 1 - dx)).2.2.2.2.2.2.1,
        (d4_map_y_cases h w (w - 1 - dy) (h - 1 - dx)).2.2.2.2.2.2.1,
        sub_id h 1 (by omega) hh1 (by decide) (by decide) (by omega) (by omega),
        sub_id (h - 1) (h - 1 - dx) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        sub_id w 1 (by omega) hw1 (by decide) (by decide) (by omega) (by omega),
        sub_id (w - 1) (w - 1 - dy) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    omega
  · have hdw : media_exif_geom_d4_dst_w_typed w h 8 = h := (hd.2.2.2.2 (by omega)).1
    have hdh : media_exif_geom_d4_dst_h_typed w h 8 = w := (hd.2.2.2.2 (by omega)).2
    have hinv : media_exif_geom_d4_inv_typed 8 = 6 := by decide
    rw [hdw, hdh, hinv]; rw [hdw] at hdx1; rw [hdh] at hdy1
    rw [(d4_map_x_cases w h dx dy).2.2.2.2.2.2.2, (d4_map_y_cases w h dx dy).2.2.2.2.2.2.2]
    rw [sub_id w 1 (by omega) hw1 (by decide) (by decide) (by omega) (by omega),
        sub_id (w - 1) dy (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    rw [(d4_map_x_cases h w (w - 1 - dy) dx).2.2.2.2.2.1, (d4_map_y_cases h w (w - 1 - dy) dx).2.2.2.2.2.1,
        sub_id w 1 (by omega) hw1 (by decide) (by decide) (by omega) (by omega),
        sub_id (w - 1) (w - 1 - dy) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    omega

theorem p15_d4_bijection (w h o : Int)
    (hw0 : 1 ≤ w) (hw1 : w < 1152921504606846976)
    (hh0 : 1 ≤ h) (hh1 : h < 1152921504606846976)
    (ho0 : 1 ≤ o) (ho1 : o ≤ 8) :
    let dw := media_exif_geom_d4_dst_w_typed w h o
    let dh := media_exif_geom_d4_dst_h_typed w h o
    let inv := media_exif_geom_d4_inv_typed o
    1 ≤ inv ∧ inv ≤ 8 ∧
    media_exif_geom_d4_inv_typed inv = o ∧
    media_exif_geom_d4_dst_w_typed dw dh inv = w ∧
    media_exif_geom_d4_dst_h_typed dw dh inv = h ∧
    (∀ dx dy : Int, 0 ≤ dx → dx < dw → 0 ≤ dy → dy < dh →
      let sx := media_exif_geom_d4_map_x_typed w h o dx dy
      let sy := media_exif_geom_d4_map_y_typed w h o dx dy
      media_exif_geom_d4_map_x_typed dw dh inv sx sy = dx ∧
      media_exif_geom_d4_map_y_typed dw dh inv sx sy = dy) ∧
    (∀ sx sy : Int, 0 ≤ sx → sx < w → 0 ≤ sy → sy < h →
      let dx := media_exif_geom_d4_map_x_typed dw dh inv sx sy
      let dy := media_exif_geom_d4_map_y_typed dw dh inv sx sy
      0 ≤ dx ∧ dx < dw ∧ 0 ≤ dy ∧ dy < dh ∧
      media_exif_geom_d4_map_x_typed w h o dx dy = sx ∧
      media_exif_geom_d4_map_y_typed w h o dx dy = sy) := by
  dsimp only []
  have hinv_props :
      1 ≤ media_exif_geom_d4_inv_typed o ∧
      media_exif_geom_d4_inv_typed o ≤ 8 ∧
      media_exif_geom_d4_inv_typed (media_exif_geom_d4_inv_typed o) = o ∧
      media_exif_geom_d4_dst_w_typed (media_exif_geom_d4_dst_w_typed w h o)
        (media_exif_geom_d4_dst_h_typed w h o) (media_exif_geom_d4_inv_typed o) = w ∧
      media_exif_geom_d4_dst_h_typed (media_exif_geom_d4_dst_w_typed w h o)
        (media_exif_geom_d4_dst_h_typed w h o) (media_exif_geom_d4_inv_typed o) = h := by
    have hd := p15_d4_dst_dims_preserve_pixels w h o hw0 hw1 hh0 hh1 ho0 ho1
    dsimp only [] at hd
    have hcase : o = 1 ∨ o = 2 ∨ o = 3 ∨ o = 4 ∨ o = 5 ∨ o = 6 ∨ o = 7 ∨ o = 8 := by omega
    rcases hcase with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
    · have h1 : media_exif_geom_d4_inv_typed 1 = 1 := by decide
      rw [h1, (hd.2.2.2.1 (by omega)).1, (hd.2.2.2.1 (by omega)).2]
      exact ⟨by omega, by omega, h1, (hd.2.2.2.1 (by omega)).1, (hd.2.2.2.1 (by omega)).2⟩
    · have h1 : media_exif_geom_d4_inv_typed 2 = 2 := by decide
      rw [h1, (hd.2.2.2.1 (by omega)).1, (hd.2.2.2.1 (by omega)).2]
      exact ⟨by omega, by omega, h1, (hd.2.2.2.1 (by omega)).1, (hd.2.2.2.1 (by omega)).2⟩
    · have h1 : media_exif_geom_d4_inv_typed 3 = 3 := by decide
      rw [h1, (hd.2.2.2.1 (by omega)).1, (hd.2.2.2.1 (by omega)).2]
      exact ⟨by omega, by omega, h1, (hd.2.2.2.1 (by omega)).1, (hd.2.2.2.1 (by omega)).2⟩
    · have h1 : media_exif_geom_d4_inv_typed 4 = 4 := by decide
      rw [h1, (hd.2.2.2.1 (by omega)).1, (hd.2.2.2.1 (by omega)).2]
      exact ⟨by omega, by omega, h1, (hd.2.2.2.1 (by omega)).1, (hd.2.2.2.1 (by omega)).2⟩
    · have h1 : media_exif_geom_d4_inv_typed 5 = 5 := by decide
      have hd' := p15_d4_dst_dims_preserve_pixels h w 5 hh0 hh1 hw0 hw1 (by omega) (by omega)
      dsimp only [] at hd'
      rw [h1, (hd.2.2.2.2 (by omega)).1, (hd.2.2.2.2 (by omega)).2]
      exact ⟨by omega, by omega, h1, (hd'.2.2.2.2 (by omega)).1, (hd'.2.2.2.2 (by omega)).2⟩
    · have h1 : media_exif_geom_d4_inv_typed 6 = 8 := by decide
      have h2 : media_exif_geom_d4_inv_typed 8 = 6 := by decide
      have hd' := p15_d4_dst_dims_preserve_pixels h w 8 hh0 hh1 hw0 hw1 (by omega) (by omega)
      dsimp only [] at hd'
      rw [h1, (hd.2.2.2.2 (by omega)).1, (hd.2.2.2.2 (by omega)).2]
      exact ⟨by omega, by omega, h2, (hd'.2.2.2.2 (by omega)).1, (hd'.2.2.2.2 (by omega)).2⟩
    · have h1 : media_exif_geom_d4_inv_typed 7 = 7 := by decide
      have hd' := p15_d4_dst_dims_preserve_pixels h w 7 hh0 hh1 hw0 hw1 (by omega) (by omega)
      dsimp only [] at hd'
      rw [h1, (hd.2.2.2.2 (by omega)).1, (hd.2.2.2.2 (by omega)).2]
      exact ⟨by omega, by omega, h1, (hd'.2.2.2.2 (by omega)).1, (hd'.2.2.2.2 (by omega)).2⟩
    · have h1 : media_exif_geom_d4_inv_typed 8 = 6 := by decide
      have h2 : media_exif_geom_d4_inv_typed 6 = 8 := by decide
      have hd' := p15_d4_dst_dims_preserve_pixels h w 6 hh0 hh1 hw0 hw1 (by omega) (by omega)
      dsimp only [] at hd'
      rw [h1, (hd.2.2.2.2 (by omega)).1, (hd.2.2.2.2 (by omega)).2]
      exact ⟨by omega, by omega, h2, (hd'.2.2.2.2 (by omega)).1, (hd'.2.2.2.2 (by omega)).2⟩
  rcases hinv_props with ⟨hi0, hi1, hinv_inv, hdw_inv, hdh_inv⟩
  have hdims := p15_d4_dst_dims_preserve_pixels w h o hw0 hw1 hh0 hh1 ho0 ho1
  dsimp only [] at hdims
  have hdw_lt : media_exif_geom_d4_dst_w_typed w h o < 1152921504606846976 := by
    by_cases h5 : 5 ≤ o
    · rw [(hdims.2.2.2.2 h5).1]; exact hh1
    · rw [(hdims.2.2.2.1 (by omega)).1]; exact hw1
  have hdh_lt : media_exif_geom_d4_dst_h_typed w h o < 1152921504606846976 := by
    by_cases h5 : 5 ≤ o
    · rw [(hdims.2.2.2.2 h5).2]; exact hw1
    · rw [(hdims.2.2.2.1 (by omega)).2]; exact hh1
  refine ⟨hi0, hi1, hinv_inv, hdw_inv, hdh_inv, ?_, ?_⟩
  · intro dx dy hdx0 hdx1 hdy0 hdy1
    exact d4_roundtrip_fwd w h o dx dy hw0 hw1 hh0 hh1 ho0 ho1 hdx0 hdx1 hdy0 hdy1
  · intro sx sy hsx0 hsx1 hsy0 hsy1
    have hbounds := p15_d4_map_in_bounds
      (media_exif_geom_d4_dst_w_typed w h o) (media_exif_geom_d4_dst_h_typed w h o)
      (media_exif_geom_d4_inv_typed o) sx sy
      hdims.1 hdw_lt hdims.2.1 hdh_lt hi0 hi1 hsx0 (by rw [hdw_inv]; exact hsx1) hsy0 (by rw [hdh_inv]; exact hsy1)
    have hrev := d4_roundtrip_fwd
      (media_exif_geom_d4_dst_w_typed w h o) (media_exif_geom_d4_dst_h_typed w h o)
      (media_exif_geom_d4_inv_typed o) sx sy
      hdims.1 hdw_lt hdims.2.1 hdh_lt hi0 hi1 hsx0 (by rw [hdw_inv]; exact hsx1) hsy0 (by rw [hdh_inv]; exact hsy1)
    dsimp only [] at hbounds hrev
    rw [hdw_inv, hdh_inv, hinv_inv] at hrev
    exact ⟨hbounds.1, hbounds.2.1, hbounds.2.2.1, hbounds.2.2.2, hrev.1, hrev.2⟩

-- ===========================================================================
-- P16: VP8 lossy WebP encoder dimensions, quality curve, bool coder, and caps
-- ===========================================================================

private theorem and_one_nonneg (x : Int) (h0 : 0 ≤ x) (h1 : x < 1152921504606846976) :
    aFxAndInt x 1 = x % 2 := by
  unfold aFxAndInt
  have e1 : (Int.emod 1 aFxModVal).toNat = 1 := by decide
  rw [e1]
  have hm : Int.emod x aFxModVal = x := Int.emod_eq_of_lt h0 (by
    have hmod : aFxModVal = 2305843009213693952 := by decide
    omega)
  rw [hm]
  have hmod2 : (x.toNat &&& 1) = x.toNat % 2 := by
    have h1eq : (1 : Nat) = 2 ^ 1 - 1 := rfl
    rw [h1eq, Nat.and_two_pow_sub_one_eq_mod]
  rw [hmod2]
  have hof : Int.ofNat (x.toNat % 2) = x % 2 := by
    have h2 : Int.ofNat (x.toNat % 2) = Int.ofNat x.toNat % 2 := rfl
    have hxn : Int.ofNat x.toNat = x := Int.toNat_of_nonneg h0
    rw [h2, hxn]
  rw [hof]
  exact wrap_id (x % 2) (by omega) (by omega)

theorem p16_vp8_enc_dims_ok (w h : Int)
    (hw0 : -1152921504606846976 ≤ w) (hw1 : w < 1152921504606846976)
    (hh0 : -1152921504606846976 ≤ h) (hh1 : h < 1152921504606846976) :
    webp_vp8_enc_geom_vp8_enc_dims_ok_typed w h = true ↔
      (1 ≤ w ∧ w ≤ 16383 ∧ 1 ≤ h ∧ h ≤ 16383) := by
  unfold webp_vp8_enc_geom_vp8_enc_dims_ok_typed
  rw [wrap_id w hw0 hw1, wrap_id h hh0 hh1, wrap_c 1, wrap_c 16383]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  omega

private theorem qindex_eval (q : Int) (hq0 : -1152921504606846976 ≤ q) (hq1 : q < 1152921504606846976) :
    let cq := if q < 0 then 0 else if q > 100 then 100 else q
    let qi := if cq ≥ 50 then ((100 - cq) * 64) / 50 else 127 - (cq * 63) / 50
    webp_vp8_enc_geom_vp8_enc_quality_to_qindex (AVal.int q) = AVal.int qi ∧
    0 ≤ qi ∧ qi ≤ 127 := by
  intro cq qi
  have hcq_lo : 0 ≤ cq := by
    dsimp only [cq]; split
    · omega
    · split <;> omega
  have hcq_hi : cq ≤ 100 := by
    dsimp only [cq]; split
    · omega
    · split <;> omega
  have hqi_lo : 0 ≤ qi := by dsimp only [qi]; split <;> omega
  have hqi_hi : qi ≤ 127 := by dsimp only [qi]; split <;> omega
  refine ⟨?_, hqi_lo, hqi_hi⟩
  unfold webp_vp8_enc_geom_vp8_enc_quality_to_qindex
  have hq_fix : aIsFix q = true := isFix_of_bounds q hq0 hq1
  have hcq_fix : aIsFix cq = true := isFix_of_bounds cq (by omega) (by omega)
  have hgq : aIn61 (AVal.int q) = true := in61_of_bounds q hq0 hq1
  simp only [aGuard, hgq, ite_true]
  have hcq_eval :
      (if aTruth (aFxLt (AVal.int q) (AVal.int 0)) then AVal.int 0
       else if aTruth (aFxGt (AVal.int q) (AVal.int 100)) then AVal.int 100 else AVal.int q) = AVal.int cq := by
    dsimp only [cq]
    simp only [aFxLt, aFxGt, hq_fix, isFix_c 0, isFix_c 100, Bool.and_self, ite_true, aBool, aTruth]
    by_cases hlt : q < 0
    · simp [hlt]
    · by_cases hgt : q > 100
      · simp [hlt, hgt]
      · simp [hlt, hgt]
  rw [hcq_eval]
  have h50ne : ((50 : Int) == 0) = false := by decide
  have hbody :
      (if aTruth (aFxGe (AVal.int cq) (AVal.int 50)) then
        aFxDiv (aFxMul (aFxSub (AVal.int 100) (AVal.int cq)) (AVal.int 64)) (AVal.int 50)
       else
        aFxSub (AVal.int 127) (aFxDiv (aFxMul (AVal.int cq) (AVal.int 63)) (AVal.int 50))) = AVal.int qi := by
    dsimp only [qi]
    simp only [aFxGe, hcq_fix, isFix_c 50, Bool.and_self, ite_true, aBool, aTruth]
    by_cases h50 : cq ≥ 50
    · simp only [h50, decide_true, ite_true, aTrue]
      simp only [aFxSub, isFix_c 100, hcq_fix, Bool.and_self, ite_true]
      rw [sub_id 100 cq (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)]
      have hd_fix : aIsFix (100 - cq) = true := isFix_of_bounds _ (by omega) (by omega)
      simp only [aFxMul, hd_fix, isFix_c 64, Bool.and_self, ite_true]
      rw [mul_id (100 - cq) 64 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
      have hm_fix : aIsFix ((100 - cq) * 64) = true := isFix_of_bounds _ (by omega) (by omega)
      simp only [aFxDiv, hm_fix, isFix_c 50, h50ne, Bool.and_self, Bool.not_true, Bool.false_eq_true, ite_false]
      congr 1
      rw [Int.fdiv_eq_ediv_of_nonneg _ (by omega)]
      exact wrap_id (((100 - cq) * 64) / 50) (by omega) (by omega)
    · simp only [h50, decide_false, Bool.false_eq_true, ite_false]
      simp only [aFxMul, hcq_fix, isFix_c 63, Bool.and_self, ite_true]
      rw [mul_id cq 63 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
      have hm_fix : aIsFix (cq * 63) = true := isFix_of_bounds _ (by omega) (by omega)
      simp only [aFxDiv, hm_fix, isFix_c 50, h50ne, Bool.and_self, Bool.not_true, Bool.false_eq_true, ite_false]
      rw [Int.fdiv_eq_ediv_of_nonneg _ (by omega), wrap_id ((cq * 63) / 50) (by omega) (by omega)]
      have hq2_fix : aIsFix ((cq * 63) / 50) = true := isFix_of_bounds _ (by omega) (by omega)
      simp only [aFxSub, isFix_c 127, hq2_fix, Bool.and_self, ite_true]
      congr 1
      exact sub_id 127 ((cq * 63) / 50) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)
  rw [hbody]
  exact ret61_of_bounds qi (by omega) (by omega)

theorem p16_vp8_enc_qindex_range (q : Int)
    (hq0 : -1152921504606846976 ≤ q) (hq1 : q < 1152921504606846976) :
    (∃ qi : Int, webp_vp8_enc_geom_vp8_enc_quality_to_qindex (AVal.int q) = AVal.int qi ∧
      0 ≤ qi ∧ qi ≤ 127) ∧
    webp_vp8_enc_geom_vp8_enc_quality_to_qindex (AVal.int 100) = AVal.int 0 ∧
    webp_vp8_enc_geom_vp8_enc_quality_to_qindex (AVal.int 75) = AVal.int 32 ∧
    webp_vp8_enc_geom_vp8_enc_quality_to_qindex (AVal.int 50) = AVal.int 64 ∧
    webp_vp8_enc_geom_vp8_enc_quality_to_qindex (AVal.int 0) = AVal.int 127 := by
  have h := qindex_eval q hq0 hq1
  refine ⟨⟨_, h.1, h.2.1, h.2.2⟩, ?_, ?_, ?_, ?_⟩
  · have h100 := (qindex_eval 100 (by decide) (by decide)).1; exact h100
  · have h75 := (qindex_eval 75 (by decide) (by decide)).1; exact h75
  · have h50 := (qindex_eval 50 (by decide) (by decide)).1; exact h50
  · have h0 := (qindex_eval 0 (by decide) (by decide)).1; exact h0

theorem p16_vp8_enc_bool_step_range (rng prob bit : Int)
    (hr0 : 128 ≤ rng) (hr1 : rng ≤ 255)
    (hp0 : 0 ≤ prob) (hp1 : prob ≤ 255)
    (hb0 : -1152921504606846976 ≤ bit) (hb1 : bit < 1152921504606846976) :
    let sp := webp_vp8_enc_geom_vp8_enc_bool_split_typed rng prob
    let nr := webp_vp8_enc_geom_vp8_enc_bool_step_range_typed rng prob bit
    1 ≤ sp ∧ sp < rng ∧
    1 ≤ nr ∧ nr < rng ∧ nr ≤ 254 ∧
    (bit = 0 → nr = sp) ∧
    (bit ≠ 0 → nr = rng - sp) := by
  dsimp only []
  have hsp_eq : webp_vp8_enc_geom_vp8_enc_bool_split_typed rng prob = 1 + ((rng - 1) * prob) / 256 := by
    unfold webp_vp8_enc_geom_vp8_enc_bool_split_typed
    have hprod_lo : 0 ≤ (rng - 1) * prob := Int.mul_nonneg (by omega) (by omega)
    have hprod_hi : (rng - 1) * prob ≤ 64770 := by
      have h1 : (rng - 1) * prob ≤ 254 * prob := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
      have h2 : 254 * prob ≤ 254 * 255 := Int.mul_le_mul_of_nonneg_left (by omega) (by omega)
      omega
    rw [sub_id rng 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        mul_id (rng - 1) prob (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        shr_id ((rng - 1) * prob) 8 256 hprod_lo (by omega) (by decide) (by decide) (by decide) (by decide),
        add_id 1 (((rng - 1) * prob) / 256) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)]
  have hsp_lo : 1 ≤ webp_vp8_enc_geom_vp8_enc_bool_split_typed rng prob := by
    rw [hsp_eq]
    have hprod_lo : 0 ≤ (rng - 1) * prob := Int.mul_nonneg (by omega) (by omega)
    omega
  have hsp_hi : webp_vp8_enc_geom_vp8_enc_bool_split_typed rng prob < rng := by
    rw [hsp_eq]
    have hmul_le : (rng - 1) * prob ≤ (rng - 1) * 255 := Int.mul_le_mul_of_nonneg_left (by omega) (by omega)
    omega
  unfold webp_vp8_enc_geom_vp8_enc_bool_step_range_typed
  rw [wrap_id bit hb0 hb1, wrap_c 0]
  by_cases hbit : bit = 0
  · rw [dite_eq_left hbit]
    exact ⟨hsp_lo, hsp_hi, hsp_lo, hsp_hi, by omega, fun _ => rfl, fun hne => absurd hbit hne⟩
  · rw [dite_eq_right hbit]
    rw [sub_id rng (webp_vp8_enc_geom_vp8_enc_bool_split_typed rng prob)
        (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    exact ⟨hsp_lo, hsp_hi, by omega, by omega, by omega, fun hz => absurd hz hbit, fun _ => rfl⟩

theorem p16_vp8_enc_final_caps_safe (w h part0_len part1_len max_out : Int)
    (hw0 : -1152921504606846976 ≤ w) (hw1 : w < 1152921504606846976)
    (hh0 : -1152921504606846976 ≤ h) (hh1 : h < 1152921504606846976)
    (hp00 : -1152921504606846976 ≤ part0_len) (hp01 : part0_len < 1152921504606846976)
    (hp10 : -1152921504606846976 ≤ part1_len) (hp11 : part1_len < 1152921504606846976)
    (hm0 : -1152921504606846976 ≤ max_out) (hm1 : max_out < 1152921504606846976) :
    webp_vp8_enc_geom_vp8_enc_final_caps_ok_typed w h part0_len part1_len max_out = true →
      let payload := 10 + part0_len + part1_len
      let padded := webp_vp8_enc_geom_vp8_enc_riff_padded_len_typed payload
      1 ≤ w ∧ w ≤ 16383 ∧ 1 ≤ h ∧ h ≤ 16383 ∧
      0 ≤ part0_len ∧ part0_len ≤ 524287 ∧
      0 ≤ part1_len ∧
      1024 ≤ max_out ∧ max_out ≤ 67108864 ∧
      padded = payload + payload % 2 ∧
      padded % 2 = 0 ∧
      12 + 8 + padded ≤ max_out := by
  intro hok
  dsimp only []
  unfold webp_vp8_enc_geom_vp8_enc_final_caps_ok_typed at hok
  split at hok
  · rename_i hpre
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hpre
    rcases hpre with ⟨⟨⟨⟨⟨⟨hdims, hp0_ge⟩, hp0_le⟩, hp1_ge⟩, hmo_ge⟩, hmo_le⟩, hp1_le⟩
    have hd := (p16_vp8_enc_dims_ok w h hw0 hw1 hh0 hh1).mp hdims
    rw [wrap_id part0_len hp00 hp01, wrap_c 0] at hp0_ge
    rw [wrap_id part0_len hp00 hp01, wrap_c 524287] at hp0_le
    rw [wrap_id part1_len hp10 hp11, wrap_c 0] at hp1_ge
    rw [wrap_id max_out hm0 hm1, wrap_c 1024] at hmo_ge
    rw [wrap_id max_out hm0 hm1, wrap_c 67108864] at hmo_le
    rw [wrap_id part1_len hp10 hp11, wrap_id max_out hm0 hm1] at hp1_le
    have hpay_eq : aFxAddInt 10 (aFxAddInt part0_len part1_len) = 10 + part0_len + part1_len := by
      rw [add_id part0_len part1_len hp00 hp01 hp10 hp11 (by omega) (by omega),
          add_id 10 (part0_len + part1_len) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)]
      omega
    have hpad_eq :
        webp_vp8_enc_geom_vp8_enc_riff_padded_len_typed (10 + part0_len + part1_len) =
        (10 + part0_len + part1_len) + (10 + part0_len + part1_len) % 2 := by
      unfold webp_vp8_enc_geom_vp8_enc_riff_padded_len_typed
      rw [wrap_id (10 + part0_len + part1_len) (by omega) (by omega), wrap_c 0]
      have hnotlt : ¬ (10 + part0_len + part1_len < 0) := by omega
      simp only [hnotlt, dite_false]
      rw [and_one_nonneg (10 + part0_len + part1_len) (by omega) (by omega),
          add_id (10 + part0_len + part1_len) ((10 + part0_len + part1_len) % 2)
            (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    dsimp only [] at hok
    rw [hpay_eq, hpad_eq] at hok
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
    rcases hok with ⟨_, htot⟩
    rw [add_id 20 ((10 + part0_len + part1_len) + (10 + part0_len + part1_len) % 2)
          (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        wrap_id (20 + ((10 + part0_len + part1_len) + (10 + part0_len + part1_len) % 2)) (by omega) (by omega),
        wrap_id max_out hm0 hm1] at htot
    rw [hpad_eq]
    omega
  · cases hok

-- ===========================================================================
-- P17: Animated WebP encoder geometry & budget invariants (lib/webp_anim_enc_geom.aln)
-- ===========================================================================

private theorem aBool_eq_aTrue_iff (b : Bool) : aBool b = aTrue ↔ b = true := by
  cases b <;> simp [aBool, aTrue]

private theorem aTruth_aBool_eq_true {b : Bool} (h : aTruth (aBool b) = true) : b = true := by
  cases b
  · simp [aBool, aTruth] at h
  · rfl

private theorem ite_nil_eq_aTrue {c : Bool} {e : AVal} (h : (if c then e else AVal.nil) = aTrue) :
    c = true ∧ e = aTrue := by
  cases hc : c
  · rw [hc] at h; simp [aTrue] at h
  · rw [hc] at h; exact ⟨rfl, h⟩

private theorem mul_le_of_le_ediv {a b c : Int} (hb : 1 ≤ b) (h : a ≤ c / b) :
    a * b ≤ c := by
  have h1 : a * b ≤ (c / b) * b := Int.mul_le_mul_of_nonneg_right h (by omega)
  have h2 : (c / b) * b ≤ c := by
    have hmod := Int.emod_nonneg c (show b ≠ 0 by omega)
    have hdiv := Int.mul_ediv_add_emod c b
    have hcomm : b * (c / b) = (c / b) * b := Int.mul_comm b (c / b)
    omega
  omega

theorem p17_anim_dims_u14 (cw ch mw mh mpx : Int)
    (hcw0 : -1152921504606846976 ≤ cw) (hcw1 : cw < 1152921504606846976)
    (hch0 : -1152921504606846976 ≤ ch) (hch1 : ch < 1152921504606846976)
    (hmw0 : -1152921504606846976 ≤ mw) (hmw1 : mw < 1152921504606846976)
    (hmh0 : -1152921504606846976 ≤ mh) (hmh1 : mh < 1152921504606846976)
    (hmpx0 : -1152921504606846976 ≤ mpx) (hmpx1 : mpx < 1152921504606846976) :
    webp_anim_enc_geom_anim_dims_ok_p (AVal.int cw) (AVal.int ch) (AVal.int mw) (AVal.int mh) (AVal.int mpx) = aTrue →
      1 ≤ cw ∧ cw ≤ 16383 ∧ 1 ≤ ch ∧ ch ≤ 16383 ∧ cw * ch ≤ mpx := by
  intro hok
  unfold webp_anim_enc_geom_anim_dims_ok_p at hok
  have hgcw := in61_of_bounds cw hcw0 hcw1
  have hgch := in61_of_bounds ch hch0 hch1
  have hgmw := in61_of_bounds mw hmw0 hmw1
  have hgmh := in61_of_bounds mh hmh0 hmh1
  have hgmpx := in61_of_bounds mpx hmpx0 hmpx1
  have hfcw := isFix_of_bounds cw hcw0 hcw1
  have hfch := isFix_of_bounds ch hch0 hch1
  have hfmw := isFix_of_bounds mw hmw0 hmw1
  have hfmh := isFix_of_bounds mh hmh0 hmh1
  have hfmpx := isFix_of_bounds mpx hmpx0 hmpx1
  simp only [aGuard, hgcw, hgch, hgmw, hgmh, hgmpx, ite_true] at hok
  have ⟨h1, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h2, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h3, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h4, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h5, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h6, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h7, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h8, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h9, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h10, h11⟩ := ite_nil_eq_aTrue hok
  simp only [aFxGe, aFxLe, hfcw, hfch, hfmw, hfmh, hfmpx, isFix_c 1, isFix_c 16383, isFix_c 268435456,
             Bool.and_self, ite_true] at h1 h2 h3 h4 h5 h6 h7 h8 h9 h10
  have hmw_lo : 1 ≤ mw := by have := aTruth_aBool_eq_true h1; simp only [decide_eq_true_eq] at this; omega
  have hmw_hi : mw ≤ 16383 := by have := aTruth_aBool_eq_true h2; simp only [decide_eq_true_eq] at this; omega
  have hmh_lo : 1 ≤ mh := by have := aTruth_aBool_eq_true h3; simp only [decide_eq_true_eq] at this; omega
  have hmh_hi : mh ≤ 16383 := by have := aTruth_aBool_eq_true h4; simp only [decide_eq_true_eq] at this; omega
  have hmpx_lo : 1 ≤ mpx := by have := aTruth_aBool_eq_true h5; simp only [decide_eq_true_eq] at this; omega
  have hmpx_hi : mpx ≤ 268435456 := by have := aTruth_aBool_eq_true h6; simp only [decide_eq_true_eq] at this; omega
  have hcw_lo : 1 ≤ cw := by have := aTruth_aBool_eq_true h7; simp only [decide_eq_true_eq] at this; omega
  have hcw_hi : cw ≤ mw := by have := aTruth_aBool_eq_true h8; simp only [decide_eq_true_eq] at this; omega
  have hch_lo : 1 ≤ ch := by have := aTruth_aBool_eq_true h9; simp only [decide_eq_true_eq] at this; omega
  have hch_hi : ch ≤ mh := by have := aTruth_aBool_eq_true h10; simp only [decide_eq_true_eq] at this; omega
  have hch_ne : (ch == 0) = false := by
    cases h : (ch == 0)
    · rfl
    · have : ch = 0 := eq_of_beq h; omega
  have hfd_b := fdiv_nonneg_bounds mpx ch (by omega) hch_lo
  have hfd_wrap : aFxWrap (Int.fdiv mpx ch) = Int.fdiv mpx ch := wrap_id _ (by omega) (by omega)
  have hfd_fix : aIsFix (Int.fdiv mpx ch) = true := isFix_of_bounds _ (by omega) (by omega)
  simp only [aFxDiv, hfmpx, hfch, hch_ne, Bool.and_self, Bool.not_true, Bool.false_eq_true, ite_false,
             hfd_wrap, aFxLe, hfcw, hfd_fix, ite_true, aBool_eq_aTrue_iff, decide_eq_true_eq] at h11
  rw [Int.fdiv_eq_ediv_of_nonneg mpx (by omega)] at h11
  have hmul : cw * ch ≤ mpx := mul_le_of_le_ediv hch_lo h11
  exact ⟨hcw_lo, by omega, hch_lo, by omega, hmul⟩

theorem p17_anim_rect_in_bounds (cw ch x y w h : Int)
    (hcw0 : -1152921504606846976 ≤ cw) (hcw1 : cw < 1152921504606846976)
    (hch0 : -1152921504606846976 ≤ ch) (hch1 : ch < 1152921504606846976)
    (hx0 : -1152921504606846976 ≤ x) (hx1 : x < 1152921504606846976)
    (hy0 : -1152921504606846976 ≤ y) (hy1 : y < 1152921504606846976)
    (hw0 : -1152921504606846976 ≤ w) (hw1 : w < 1152921504606846976)
    (hh0 : -1152921504606846976 ≤ h) (hh1 : h < 1152921504606846976) :
    webp_anim_enc_geom_anim_rect_ok_p_typed cw ch x y w h = true →
      0 ≤ x ∧ 0 ≤ y ∧ 1 ≤ w ∧ 1 ≤ h ∧ x + w ≤ cw ∧ y + h ≤ ch ∧ x % 2 = 0 ∧ y % 2 = 0 := by
  intro hok
  unfold webp_anim_enc_geom_anim_rect_ok_p_typed at hok
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
  rcases hok with ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨hcw_lo, hcw_hi⟩, hch_lo⟩, hch_hi⟩, hx_lo⟩, hx_hi⟩, hy_lo⟩, hy_hi⟩,
                   hx_ev⟩, hy_ev⟩, hw_lo⟩, hw_hi⟩, hh_lo⟩, hh_hi⟩
  rw [wrap_id cw hcw0 hcw1, wrap_c 1] at hcw_lo
  rw [wrap_id cw hcw0 hcw1, wrap_c 16383] at hcw_hi
  rw [wrap_id ch hch0 hch1, wrap_c 1] at hch_lo
  rw [wrap_id ch hch0 hch1, wrap_c 16383] at hch_hi
  rw [wrap_id x hx0 hx1, wrap_c 0] at hx_lo
  rw [wrap_id x hx0 hx1, sub_id cw 1 hcw0 hcw1 (by decide) (by decide) (by omega) (by omega),
      wrap_id (cw - 1) (by omega) (by omega)] at hx_hi
  rw [wrap_id y hy0 hy1, wrap_c 0] at hy_lo
  rw [wrap_id y hy0 hy1, sub_id ch 1 hch0 hch1 (by decide) (by decide) (by omega) (by omega),
      wrap_id (ch - 1) (by omega) (by omega)] at hy_hi
  rw [and_one_nonneg x hx_lo (by omega), wrap_id (x % 2) (by omega) (by omega), wrap_c 0] at hx_ev
  rw [and_one_nonneg y hy_lo (by omega), wrap_id (y % 2) (by omega) (by omega), wrap_c 0] at hy_ev
  rw [wrap_id w hw0 hw1, wrap_c 1] at hw_lo
  rw [wrap_id w hw0 hw1, sub_id cw x hcw0 hcw1 hx0 hx1 (by omega) (by omega),
      wrap_id (cw - x) (by omega) (by omega)] at hw_hi
  rw [wrap_id h hh0 hh1, wrap_c 1] at hh_lo
  rw [wrap_id h hh0 hh1, sub_id ch y hch0 hch1 hy0 hy1 (by omega) (by omega),
      wrap_id (ch - y) (by omega) (by omega)] at hh_hi
  omega

theorem p17_anim_duration_u24 (dur : Int)
    (hd0 : -1152921504606846976 ≤ dur) (hd1 : dur < 1152921504606846976) :
    webp_anim_enc_geom_anim_duration_ok_p_typed dur = true →
      0 ≤ dur ∧ dur ≤ 16777215 := by
  intro hok
  unfold webp_anim_enc_geom_anim_duration_ok_p_typed at hok
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
  rcases hok with ⟨hlo, hhi⟩
  rw [wrap_id dur hd0 hd1, wrap_c 0] at hlo
  rw [wrap_id dur hd0 hd1, wrap_c 16777215] at hhi
  exact ⟨hlo, hhi⟩

theorem p17_anim_budget_monotone (idx mf cpx fpx mcpx cbytes fbytes mob cdur dur : Int)
    (hi0 : -1152921504606846976 ≤ idx) (hi1 : idx < 1152921504606846976)
    (hmf0 : -1152921504606846976 ≤ mf) (hmf1 : mf < 1152921504606846976)
    (hcp0 : -1152921504606846976 ≤ cpx) (hcp1 : cpx < 1152921504606846976)
    (hfp0 : -1152921504606846976 ≤ fpx) (hfp1 : fpx < 1152921504606846976)
    (hmc0 : -1152921504606846976 ≤ mcpx) (hmc1 : mcpx < 1152921504606846976)
    (hcb0 : -1152921504606846976 ≤ cbytes) (hcb1 : cbytes < 1152921504606846976)
    (hfb0 : -1152921504606846976 ≤ fbytes) (hfb1 : fbytes < 1152921504606846976)
    (hmo0 : -1152921504606846976 ≤ mob) (hmo1 : mob < 1152921504606846976)
    (hcd0 : -1152921504606846976 ≤ cdur) (hcd1 : cdur < 1152921504606846976)
    (hd0 : -1152921504606846976 ≤ dur) (hd1 : dur < 1152921504606846976) :
    webp_anim_enc_geom_anim_frame_budget_ok_p_typed idx mf cpx fpx mcpx cbytes fbytes mob = true →
    webp_anim_enc_geom_anim_cum_dur_ok_p_typed cdur dur = true →
      idx + 1 ≤ mf ∧ cpx + fpx ≤ mcpx ∧ cbytes + fbytes ≤ mob ∧ cdur + dur ≤ 2147483647 := by
  intro hb hcd
  unfold webp_anim_enc_geom_anim_frame_budget_ok_p_typed at hb
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hb
  rcases hb with ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨hmf_lo, hmf_hi⟩, hi_lo⟩, hi_lt⟩, hmc_lo⟩, hmc_hi⟩, hcp_lo⟩, hcp_hi⟩,
                  hfp_lo⟩, hfp_hi⟩, hmo_lo⟩, hmo_hi⟩, hcb_lo⟩, hcb_hi⟩, hfb_lo⟩, hfb_hi⟩
  rw [wrap_id idx hi0 hi1, wrap_id mf hmf0 hmf1] at hi_lt
  rw [wrap_id mcpx hmc0 hmc1, wrap_c 1] at hmc_lo
  rw [wrap_id mcpx hmc0 hmc1, wrap_c 268435456] at hmc_hi
  rw [wrap_id cpx hcp0 hcp1, wrap_c 0] at hcp_lo
  rw [wrap_id cpx hcp0 hcp1, wrap_id mcpx hmc0 hmc1] at hcp_hi
  rw [wrap_id fpx hfp0 hfp1, sub_id mcpx cpx hmc0 hmc1 hcp0 hcp1 (by omega) (by omega),
      wrap_id (mcpx - cpx) (by omega) (by omega)] at hfp_hi
  rw [wrap_id mob hmo0 hmo1, wrap_c 1] at hmo_lo
  rw [wrap_id mob hmo0 hmo1, wrap_c 67108864] at hmo_hi
  rw [wrap_id cbytes hcb0 hcb1, wrap_c 0] at hcb_lo
  rw [wrap_id cbytes hcb0 hcb1, wrap_id mob hmo0 hmo1] at hcb_hi
  rw [wrap_id fbytes hfb0 hfb1, sub_id mob cbytes hmo0 hmo1 hcb0 hcb1 (by omega) (by omega),
      wrap_id (mob - cbytes) (by omega) (by omega)] at hfb_hi
  unfold webp_anim_enc_geom_anim_cum_dur_ok_p_typed at hcd
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hcd
  rcases hcd with ⟨⟨⟨⟨hcd_lo, hcd_hi⟩, hd_lo⟩, hd_hi⟩, hcd_sum⟩
  rw [wrap_id cdur hcd0 hcd1, wrap_c 0] at hcd_lo
  rw [wrap_id cdur hcd0 hcd1, wrap_c 2147483647] at hcd_hi
  rw [wrap_id dur hd0 hd1, sub_id 2147483647 cdur (by decide) (by decide) hcd0 hcd1 (by omega) (by omega),
      wrap_id (2147483647 - cdur) (by omega) (by omega)] at hcd_sum
  omega

theorem p17_anim_riff_chunk_even (payload : Int)
    (hp0 : 0 ≤ payload) (hp1 : payload ≤ 67108864) :
    webp_anim_enc_geom_anim_riff_chunk_size_typed payload = 8 + payload + payload % 2 ∧
    webp_anim_enc_geom_anim_riff_chunk_size_typed payload % 2 = 0 := by
  have heq : webp_anim_enc_geom_anim_riff_chunk_size_typed payload = 8 + payload + payload % 2 := by
    unfold webp_anim_enc_geom_anim_riff_chunk_size_typed
    rw [and_one_nonneg payload hp0 (by omega),
        add_id payload (payload % 2) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id 8 (payload + payload % 2) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)]
    omega
  rw [heq]
  exact ⟨rfl, by omega⟩

-- ===========================================================================
-- P18: Unified metadata container & length invariants (lib/media_meta_geom.aln)
-- ===========================================================================

theorem p18_icc_seq_range (seq cnt : Int)
    (hs0 : -1152921504606846976 ≤ seq) (hs1 : seq < 1152921504606846976)
    (hc0 : -1152921504606846976 ≤ cnt) (hc1 : cnt < 1152921504606846976) :
    media_meta_geom_meta_icc_seq_ok_p_typed seq cnt = true →
      1 ≤ seq ∧ seq ≤ cnt ∧ cnt ≤ 255 := by
  intro hok
  unfold media_meta_geom_meta_icc_seq_ok_p_typed at hok
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
  rcases hok with ⟨⟨⟨hc_lo, hc_hi⟩, hs_lo⟩, hs_le⟩
  rw [wrap_id cnt hc0 hc1, wrap_c 255] at hc_hi
  rw [wrap_id seq hs0 hs1, wrap_c 1] at hs_lo
  rw [wrap_id seq hs0 hs1, wrap_id cnt hc0 hc1] at hs_le
  exact ⟨hs_lo, hs_le, hc_hi⟩

theorem p18_icc_total_bounded (total seg max_icc : Int)
    (ht0 : -1152921504606846976 ≤ total) (ht1 : total < 1152921504606846976)
    (hs0 : -1152921504606846976 ≤ seg) (hs1 : seg < 1152921504606846976)
    (hm0 : -1152921504606846976 ≤ max_icc) (hm1 : max_icc < 1152921504606846976) :
    media_meta_geom_meta_icc_total_ok_p_typed total seg max_icc = true →
      0 ≤ total + seg ∧ total + seg ≤ max_icc ∧ max_icc ≤ 16777216 := by
  intro hok
  unfold media_meta_geom_meta_icc_total_ok_p_typed at hok
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
  rcases hok with ⟨⟨⟨⟨⟨hm_lo, hm_hi⟩, ht_lo⟩, ht_hi⟩, hs_lo⟩, hs_hi⟩
  rw [wrap_id max_icc hm0 hm1, wrap_c 0] at hm_lo
  rw [wrap_id max_icc hm0 hm1, wrap_c 16777216] at hm_hi
  rw [wrap_id total ht0 ht1, wrap_c 0] at ht_lo
  rw [wrap_id total ht0 ht1, wrap_id max_icc hm0 hm1] at ht_hi
  rw [wrap_id seg hs0 hs1, wrap_c 0] at hs_lo
  rw [wrap_id seg hs0 hs1, sub_id max_icc total hm0 hm1 ht0 ht1 (by omega) (by omega),
      wrap_id (max_icc - total) (by omega) (by omega)] at hs_hi
  omega

theorem p18_meta_chunk_len_bounded (plen max_b : Int)
    (hp0 : -1152921504606846976 ≤ plen) (hp1 : plen < 1152921504606846976)
    (hm0 : -1152921504606846976 ≤ max_b) (hm1 : max_b < 1152921504606846976) :
    media_meta_geom_meta_chunk_len_ok_p_typed plen max_b = true →
      0 ≤ plen ∧ plen ≤ max_b ∧ max_b ≤ 16777216 := by
  intro hok
  unfold media_meta_geom_meta_chunk_len_ok_p_typed at hok
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
  rcases hok with ⟨⟨⟨hm_lo, hm_hi⟩, hp_lo⟩, hp_hi⟩
  rw [wrap_id max_b hm0 hm1, wrap_c 16777216] at hm_hi
  rw [wrap_id plen hp0 hp1, wrap_c 0] at hp_lo
  rw [wrap_id plen hp0 hp1, wrap_id max_b hm0 hm1] at hp_hi
  exact ⟨hp_lo, hp_hi, hm_hi⟩

theorem p18_jpeg_seg_u16 (plen hlen : Int)
    (hp0 : -1152921504606846976 ≤ plen) (hp1 : plen < 1152921504606846976)
    (hh0 : -1152921504606846976 ≤ hlen) (hh1 : hlen < 1152921504606846976) :
    media_meta_geom_meta_jpeg_seg_len_ok_p_typed plen hlen = true →
      0 ≤ plen ∧ 2 + hlen + plen ≤ 65535 := by
  intro hok
  unfold media_meta_geom_meta_jpeg_seg_len_ok_p_typed at hok
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
  rcases hok with ⟨⟨⟨hh_lo, hh_hi⟩, hp_lo⟩, hp_hi⟩
  rw [wrap_id hlen hh0 hh1, wrap_c 0] at hh_lo
  rw [wrap_id hlen hh0 hh1, wrap_c 256] at hh_hi
  rw [wrap_id plen hp0 hp1, wrap_c 0] at hp_lo
  rw [wrap_id plen hp0 hp1, sub_id 65533 hlen (by decide) (by decide) hh0 hh1 (by omega) (by omega),
      wrap_id (65533 - hlen) (by omega) (by omega)] at hp_hi
  omega

-- ===========================================================================
-- P19: Streaming tiled ROI, strip progress, & working-memory caps (lib/media_tile_geom.aln)
-- ===========================================================================

theorem p19_roi_contained (iw ih rx ry rw rh : Int)
    (hiw0 : -1152921504606846976 ≤ iw) (hiw1 : iw < 1152921504606846976)
    (hih0 : -1152921504606846976 ≤ ih) (hih1 : ih < 1152921504606846976)
    (hrx0 : -1152921504606846976 ≤ rx) (hrx1 : rx < 1152921504606846976)
    (hry0 : -1152921504606846976 ≤ ry) (hry1 : ry < 1152921504606846976)
    (hrw0 : -1152921504606846976 ≤ rw) (hrw1 : rw < 1152921504606846976)
    (hrh0 : -1152921504606846976 ≤ rh) (hrh1 : rh < 1152921504606846976) :
    media_tile_geom_roi_valid_p_typed iw ih rx ry rw rh = true →
      0 ≤ rx ∧ 0 ≤ ry ∧ 1 ≤ rw ∧ 1 ≤ rh ∧ rx + rw ≤ iw ∧ ry + rh ≤ ih := by
  intro hok
  unfold media_tile_geom_roi_valid_p_typed at hok
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
  rcases hok with ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨hiw_lo, hiw_hi⟩, hih_lo⟩, hih_hi⟩, hrx_lo⟩, hrx_hi⟩, hry_lo⟩, hry_hi⟩,
                   hrw_lo⟩, hrw_hi⟩, hrh_lo⟩, hrh_hi⟩
  rw [wrap_id iw hiw0 hiw1, wrap_c 1] at hiw_lo
  rw [wrap_id iw hiw0 hiw1, wrap_c 32768] at hiw_hi
  rw [wrap_id ih hih0 hih1, wrap_c 1] at hih_lo
  rw [wrap_id ih hih0 hih1, wrap_c 32768] at hih_hi
  rw [wrap_id rx hrx0 hrx1, wrap_c 0] at hrx_lo
  rw [wrap_id rx hrx0 hrx1, sub_id iw 1 hiw0 hiw1 (by decide) (by decide) (by omega) (by omega),
      wrap_id (iw - 1) (by omega) (by omega)] at hrx_hi
  rw [wrap_id ry hry0 hry1, wrap_c 0] at hry_lo
  rw [wrap_id ry hry0 hry1, sub_id ih 1 hih0 hih1 (by decide) (by decide) (by omega) (by omega),
      wrap_id (ih - 1) (by omega) (by omega)] at hry_hi
  rw [wrap_id rw hrw0 hrw1, wrap_c 1] at hrw_lo
  rw [wrap_id rw hrw0 hrw1, sub_id iw rx hiw0 hiw1 hrx0 hrx1 (by omega) (by omega),
      wrap_id (iw - rx) (by omega) (by omega)] at hrw_hi
  rw [wrap_id rh hrh0 hrh1, wrap_c 1] at hrh_lo
  rw [wrap_id rh hrh0 hrh1, sub_id ih ry hih0 hih1 hry0 hry1 (by omega) (by omega),
      wrap_id (ih - ry) (by omega) (by omega)] at hrh_hi
  omega

theorem p19_roi_admit_bounds (rw rh bpp mpx mbytes : Int)
    (hrw0 : -1152921504606846976 ≤ rw) (hrw1 : rw < 1152921504606846976)
    (hrh0 : -1152921504606846976 ≤ rh) (hrh1 : rh < 1152921504606846976)
    (hb0 : -1152921504606846976 ≤ bpp) (hb1 : bpp < 1152921504606846976)
    (hmp0 : -1152921504606846976 ≤ mpx) (hmp1 : mpx < 1152921504606846976)
    (hmb0 : -1152921504606846976 ≤ mbytes) (hmb1 : mbytes < 1152921504606846976) :
    media_tile_geom_roi_admit_p (AVal.int rw) (AVal.int rh) (AVal.int bpp) (AVal.int mpx) (AVal.int mbytes) = aTrue →
      rw * rh ≤ mpx ∧ rw * rh * bpp ≤ mbytes := by
  intro hok
  unfold media_tile_geom_roi_admit_p at hok
  have hgrw := in61_of_bounds rw hrw0 hrw1
  have hgrh := in61_of_bounds rh hrh0 hrh1
  have hgb := in61_of_bounds bpp hb0 hb1
  have hgmp := in61_of_bounds mpx hmp0 hmp1
  have hgmb := in61_of_bounds mbytes hmb0 hmb1
  have hfrw := isFix_of_bounds rw hrw0 hrw1
  have hfrh := isFix_of_bounds rh hrh0 hrh1
  have hfb := isFix_of_bounds bpp hb0 hb1
  have hfmp := isFix_of_bounds mpx hmp0 hmp1
  have hfmb := isFix_of_bounds mbytes hmb0 hmb1
  simp only [aGuard, hgrw, hgrh, hgb, hgmp, hgmb, ite_true] at hok
  have ⟨h1, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h2, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h3, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h4, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h5, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h6, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h7, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h8, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h9, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h10, h11⟩ := ite_nil_eq_aTrue hok
  simp only [aFxGe, aFxLe, aFxEq, hfrw, hfrh, hfb, hfmp, hfmb, isFix_c 1, isFix_c 3, isFix_c 4,
             isFix_c 32768, isFix_c 67108864, Bool.and_self, ite_true] at h1 h2 h3 h4 h5 h6 h7 h8 h9
  have hrw_lo : 1 ≤ rw := by have := aTruth_aBool_eq_true h1; simp only [decide_eq_true_eq] at this; omega
  have hrw_hi : rw ≤ 32768 := by have := aTruth_aBool_eq_true h2; simp only [decide_eq_true_eq] at this; omega
  have hrh_lo : 1 ≤ rh := by have := aTruth_aBool_eq_true h3; simp only [decide_eq_true_eq] at this; omega
  have hrh_hi : rh ≤ 32768 := by have := aTruth_aBool_eq_true h4; simp only [decide_eq_true_eq] at this; omega
  have hbpp_v : bpp = 1 ∨ bpp = 3 ∨ bpp = 4 := by
    by_cases hb1eq : bpp = 1
    · exact Or.inl hb1eq
    · simp only [hb1eq, decide_false, aBool, ite_false, aTruth] at h5
      by_cases hb3eq : bpp = 3
      · exact Or.inr (Or.inl hb3eq)
      · simp only [hb3eq, decide_false, aBool, ite_false, aTruth] at h5
        by_cases hb4eq : bpp = 4
        · exact Or.inr (Or.inr hb4eq)
        · simp only [hb4eq, decide_false, aBool, ite_false, aTruth] at h5
          cases h5
  have hmp_lo : 1 ≤ mpx := by have := aTruth_aBool_eq_true h6; simp only [decide_eq_true_eq] at this; omega
  have hmp_hi : mpx ≤ 67108864 := by have := aTruth_aBool_eq_true h7; simp only [decide_eq_true_eq] at this; omega
  have hmb_lo : 1 ≤ mbytes := by have := aTruth_aBool_eq_true h8; simp only [decide_eq_true_eq] at this; omega
  have hmb_hi : mbytes ≤ 67108864 := by have := aTruth_aBool_eq_true h9; simp only [decide_eq_true_eq] at this; omega
  have hrh_ne : (rh == 0) = false := by
    cases h : (rh == 0)
    · rfl
    · have : rh = 0 := eq_of_beq h; omega
  have hfd1_b := fdiv_nonneg_bounds mpx rh (by omega) hrh_lo
  have hfd1_wrap : aFxWrap (Int.fdiv mpx rh) = Int.fdiv mpx rh := wrap_id _ (by omega) (by omega)
  have hfd1_fix : aIsFix (Int.fdiv mpx rh) = true := isFix_of_bounds _ (by omega) (by omega)
  simp only [aFxDiv, hfmp, hfrh, hrh_ne, Bool.and_self, Bool.not_true, Bool.false_eq_true, ite_false,
             hfd1_wrap, aFxLe, hfrw, hfd1_fix, ite_true] at h10
  have hrw_div : rw ≤ Int.fdiv mpx rh := by have := aTruth_aBool_eq_true h10; simp only [decide_eq_true_eq] at this; omega
  rw [Int.fdiv_eq_ediv_of_nonneg mpx (by omega)] at hrw_div
  have hpx_le : rw * rh ≤ mpx := mul_le_of_le_ediv hrh_lo hrw_div
  have hpx_lo : 1 ≤ rw * rh := by
    have : 1 * 1 ≤ rw * rh := Int.mul_le_mul hrw_lo hrh_lo (by omega) (by omega)
    omega
  have hpx_eq : aFxMulInt rw rh = rw * rh :=
    mul_id rw rh hrw0 hrw1 hrh0 hrh1 (by omega) (by omega)
  have hpx_fix : aIsFix (rw * rh) = true := isFix_of_bounds _ (by omega) (by omega)
  have hbpp_lo : 1 ≤ bpp := by rcases hbpp_v with rfl | rfl | rfl <;> omega
  have hbpp_ne : (bpp == 0) = false := by
    cases h : (bpp == 0)
    · rfl
    · have : bpp = 0 := eq_of_beq h; omega
  have hfd2_b := fdiv_nonneg_bounds mbytes bpp (by omega) hbpp_lo
  have hfd2_wrap : aFxWrap (Int.fdiv mbytes bpp) = Int.fdiv mbytes bpp := wrap_id _ (by omega) (by omega)
  have hfd2_fix : aIsFix (Int.fdiv mbytes bpp) = true := isFix_of_bounds _ (by omega) (by omega)
  simp only [aFxMul, hfrw, hfrh, Bool.and_self, ite_true, hpx_eq,
             aFxDiv, hfmb, hfb, hbpp_ne, Bool.not_true, Bool.false_eq_true, ite_false,
             hfd2_wrap, aFxLe, hpx_fix, hfd2_fix, aBool_eq_aTrue_iff, decide_eq_true_eq] at h11
  rw [Int.fdiv_eq_ediv_of_nonneg mbytes (by omega)] at h11
  have hbytes_le : (rw * rh) * bpp ≤ mbytes := mul_le_of_le_ediv hbpp_lo h11
  exact ⟨hpx_le, hbytes_le⟩

theorem p19_roi_pixel_offset_in_bounds (rw rh bpp x y : Int)
    (hrw0 : -1152921504606846976 ≤ rw) (hrw1 : rw < 1152921504606846976)
    (hrh0 : -1152921504606846976 ≤ rh) (hrh1 : rh < 1152921504606846976)
    (hb0 : -1152921504606846976 ≤ bpp) (hb1 : bpp < 1152921504606846976)
    (hx0 : -1152921504606846976 ≤ x) (hx1 : x < 1152921504606846976)
    (hy0 : -1152921504606846976 ≤ y) (hy1 : y < 1152921504606846976) :
    media_tile_geom_roi_pixel_offset_ok_p_typed rw rh bpp x y = true →
      0 ≤ (y * rw + x) * bpp ∧ (y * rw + x) * bpp + bpp ≤ rw * rh * bpp := by
  intro hok
  unfold media_tile_geom_roi_pixel_offset_ok_p_typed at hok
  simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hok
  rcases hok with ⟨⟨⟨⟨⟨⟨⟨⟨hrw_lo, hrw_hi⟩, hrh_lo⟩, hrh_hi⟩, hbpp⟩, hx_lo⟩, hx_lt⟩, hy_lo⟩, hy_lt⟩
  rw [wrap_id rw hrw0 hrw1, wrap_c 1] at hrw_lo
  rw [wrap_id rw hrw0 hrw1, wrap_c 32768] at hrw_hi
  rw [wrap_id rh hrh0 hrh1, wrap_c 1] at hrh_lo
  rw [wrap_id rh hrh0 hrh1, wrap_c 32768] at hrh_hi
  rw [wrap_id x hx0 hx1, wrap_c 0] at hx_lo
  rw [wrap_id x hx0 hx1, wrap_id rw hrw0 hrw1] at hx_lt
  rw [wrap_id y hy0 hy1, wrap_c 0] at hy_lo
  rw [wrap_id y hy0 hy1, wrap_id rh hrh0 hrh1] at hy_lt
  have hbpp_v : bpp = 1 ∨ bpp = 3 ∨ bpp = 4 := by
    rcases hbpp with (h1 | h3) | h4
    · rw [wrap_id bpp hb0 hb1, wrap_c 1] at h1; exact Or.inl h1
    · rw [wrap_id bpp hb0 hb1, wrap_c 3] at h3; exact Or.inr (Or.inl h3)
    · rw [wrap_id bpp hb0 hb1, wrap_c 4] at h4; exact Or.inr (Or.inr h4)
  have hbpp_pos : 1 ≤ bpp := by rcases hbpp_v with rfl | rfl | rfl <;> omega
  have hyrw_lo : 0 ≤ y * rw := Int.mul_nonneg hy_lo (by omega)
  have hpx_lt : y * rw + x + 1 ≤ rw * rh := by
    have h1 : (y + 1) * rw ≤ rh * rw := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
    have h2 : (y + 1) * rw = y * rw + rw := by rw [Int.add_mul, Int.one_mul]
    have h3 : rh * rw = rw * rh := Int.mul_comm rh rw
    omega
  have hlo : 0 ≤ (y * rw + x) * bpp := Int.mul_nonneg (by omega) (by omega)
  have hhi : (y * rw + x) * bpp + bpp ≤ rw * rh * bpp := by
    have h1 : (y * rw + x + 1) * bpp ≤ (rw * rh) * bpp :=
      Int.mul_le_mul_of_nonneg_right hpx_lt (by omega)
    have h2 : (y * rw + x + 1) * bpp = (y * rw + x) * bpp + bpp := by
      rw [Int.add_mul, Int.one_mul]
    omega
  exact ⟨hlo, hhi⟩

theorem p19_strip_height_progress (ih y sh : Int)
    (hih0 : 1 ≤ ih) (hih1 : ih ≤ 32768)
    (hy0 : 0 ≤ y) (hy1 : y < ih)
    (hsh0 : 1 ≤ sh) (hsh1 : sh ≤ 1024) :
    let h := media_tile_geom_strip_height_for_typed ih y sh
    1 ≤ h ∧ h ≤ sh ∧ y + h ≤ ih := by
  dsimp only []
  unfold media_tile_geom_strip_height_for_typed
  rw [sub_id ih y (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      wrap_id sh (by omega) (by omega),
      wrap_id (ih - y) (by omega) (by omega)]
  split <;> omega

theorem p19_tile_work_mem_caps (iw sbpp scnt mv mwb : Int)
    (hiw0 : -1152921504606846976 ≤ iw) (hiw1 : iw < 1152921504606846976)
    (hsb0 : -1152921504606846976 ≤ sbpp) (hsb1 : sbpp < 1152921504606846976)
    (hsc0 : -1152921504606846976 ≤ scnt) (hsc1 : scnt < 1152921504606846976)
    (hmv0 : -1152921504606846976 ≤ mv) (hmv1 : mv < 1152921504606846976)
    (hmw0 : -1152921504606846976 ≤ mwb) (hmw1 : mwb < 1152921504606846976) :
    (media_tile_geom_tile_png_work_mem_ok_p_typed iw sbpp scnt mwb = true →
      2 * (iw * sbpp + 1) + scnt * 64 + 262144 ≤ mwb) ∧
    (media_tile_geom_tile_jpeg_work_mem_ok_p_typed iw mv mwb = true →
      (iw + 32) * 12 * (8 * mv + 4) + 393216 ≤ mwb) := by
  constructor
  · intro hok
    unfold media_tile_geom_tile_png_work_mem_ok_p_typed at hok
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
    rcases hok with ⟨⟨⟨⟨⟨⟨⟨⟨hiw_lo, hiw_hi⟩, hsb_lo⟩, hsb_hi⟩, hsc_lo⟩, hsc_hi⟩, hmw_lo⟩, hmw_hi⟩, hle⟩
    rw [wrap_id iw hiw0 hiw1, wrap_c 1] at hiw_lo
    rw [wrap_id iw hiw0 hiw1, wrap_c 32768] at hiw_hi
    rw [wrap_id sbpp hsb0 hsb1, wrap_c 1] at hsb_lo
    rw [wrap_id sbpp hsb0 hsb1, wrap_c 4] at hsb_hi
    rw [wrap_id scnt hsc0 hsc1, wrap_c 1] at hsc_lo
    rw [wrap_id scnt hsc0 hsc1, wrap_c 16384] at hsc_hi
    rw [wrap_id mwb hmw0 hmw1, wrap_c 0] at hmw_lo
    rw [wrap_id mwb hmw0 hmw1, wrap_c 67108864] at hmw_hi
    have hm1_lo : 1 ≤ iw * sbpp := by
      have : 1 * 1 ≤ iw * sbpp := Int.mul_le_mul hiw_lo hsb_lo (by omega) (by omega)
      omega
    have hm1_hi : iw * sbpp ≤ 32768 * 4 := mul_le_prod (by omega) hiw_hi (by omega) hsb_hi
    rw [mul_id iw sbpp hiw0 hiw1 hsb0 hsb1 (by omega) (by omega),
        add_id (iw * sbpp) 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        mul_id 2 (iw * sbpp + 1) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id scnt 64 hsc0 hsc1 (by decide) (by decide) (by omega) (by omega),
        add_id (2 * (iw * sbpp + 1)) (scnt * 64) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id (2 * (iw * sbpp + 1) + scnt * 64) 262144 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        wrap_id (2 * (iw * sbpp + 1) + scnt * 64 + 262144) (by omega) (by omega),
        wrap_id mwb hmw0 hmw1] at hle
    exact hle
  · intro hok
    unfold media_tile_geom_tile_jpeg_work_mem_ok_p_typed at hok
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
    rcases hok with ⟨⟨⟨⟨⟨⟨hiw_lo, hiw_hi⟩, hmv_lo⟩, hmv_hi⟩, hmw_lo⟩, hmw_hi⟩, hle⟩
    rw [wrap_id iw hiw0 hiw1, wrap_c 1] at hiw_lo
    rw [wrap_id iw hiw0 hiw1, wrap_c 32768] at hiw_hi
    rw [wrap_id mv hmv0 hmv1, wrap_c 1] at hmv_lo
    rw [wrap_id mv hmv0 hmv1, wrap_c 4] at hmv_hi
    rw [wrap_id mwb hmw0 hmw1, wrap_c 0] at hmw_lo
    rw [wrap_id mwb hmw0 hmw1, wrap_c 67108864] at hmw_hi
    have hplane_lo : 0 ≤ (iw + 32) * (12 * (8 * mv + 4)) := Int.mul_nonneg (by omega) (by omega)
    have hplane_hi : (iw + 32) * (12 * (8 * mv + 4)) ≤ 32800 * (12 * 36) :=
      mul_le_prod (by omega) (by omega) (by omega) (by omega)
    rw [add_id iw 32 hiw0 hiw1 (by decide) (by decide) (by omega) (by omega),
        mul_id 8 mv (by decide) (by decide) hmv0 hmv1 (by omega) (by omega),
        add_id (8 * mv) 4 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        mul_id 12 (8 * mv + 4) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id (iw + 32) (12 * (8 * mv + 4)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id ((iw + 32) * (12 * (8 * mv + 4))) 393216 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        wrap_id ((iw + 32) * (12 * (8 * mv + 4)) + 393216) (by omega) (by omega),
        wrap_id mwb hmw0 hmw1] at hle
    have hassoc : (iw + 32) * 12 * (8 * mv + 4) = (iw + 32) * (12 * (8 * mv + 4)) := Int.mul_assoc _ _ _
    omega

-- ===========================================================================
-- P20: Scaled JPEG IDCT Thumbnail Geometry (jpeg_thumb_geom)
-- ===========================================================================

theorem p20_scale_valid (s : Int)
    (hs0 : -1152921504606846976 ≤ s) (hs1 : s < 1152921504606846976) :
    jpeg_thumb_geom_jpeg_scale_ok_p_typed s = true →
      s = 1 ∨ s = 2 ∨ s = 4 ∨ s = 8 := by
  intro hok
  unfold jpeg_thumb_geom_jpeg_scale_ok_p_typed at hok
  simp only [Bool.or_eq_true, decide_eq_true_eq, wrap_id s hs0 hs1,
             wrap_c 1, wrap_c 2, wrap_c 4, wrap_c 8] at hok
  omega

private theorem p20_scale_ok_aval (s : Int) (hs : s = 1 ∨ s = 2 ∨ s = 4 ∨ s = 8) :
    jpeg_thumb_geom_jpeg_scale_ok_p (AVal.int s) = aTrue := by
  rcases hs with rfl | rfl | rfl | rfl <;> decide

theorem p20_scaled_dim_bounds (dim s : Int)
    (hd0 : 1 ≤ dim) (hd1 : dim ≤ 65535)
    (hs0 : -1152921504606846976 ≤ s) (hs1 : s < 1152921504606846976)
    (hok : jpeg_thumb_geom_jpeg_scale_ok_p_typed s = true) :
    jpeg_thumb_geom_jpeg_scaled_dim (AVal.int dim) (AVal.int s) = AVal.int ((dim + (s - 1)) / s) ∧
      1 ≤ (dim + (s - 1)) / s ∧ (dim + (s - 1)) / s ≤ dim ∧
      (s = 1 → (dim + (s - 1)) / s = dim) := by
  have hsv := p20_scale_valid s hs0 hs1 hok
  have hs_lo : 1 ≤ s := by rcases hsv with rfl | rfl | rfl | rfl <;> omega
  have hs_hi : s ≤ 8 := by rcases hsv with rfl | rfl | rfl | rfl <;> omega
  have hs_ok_av := p20_scale_ok_aval s hsv
  have hgd := in61_of_bounds dim (by omega) (by omega)
  have hgs := in61_of_bounds s hs0 hs1
  have hfd := isFix_of_bounds dim (by omega) (by omega)
  have hfs := isFix_of_bounds s hs0 hs1
  have hlt1 : (decide (dim < 1)) = false := by simp only [decide_eq_false_iff_not]; omega
  have hs_ne : (s == 0) = false := by rcases hsv with rfl | rfl | rfl | rfl <;> decide
  have hsub_eq : aFxSubInt s 1 = s - 1 := sub_id s 1 hs0 hs1 (by decide) (by decide) (by omega) (by omega)
  have hsub_fix : aIsFix (s - 1) = true := isFix_of_bounds _ (by omega) (by omega)
  have hadd_eq : aFxAddInt dim (s - 1) = dim + (s - 1) :=
    add_id dim (s - 1) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  have hadd_fix : aIsFix (dim + (s - 1)) = true := isFix_of_bounds _ (by omega) (by omega)
  have hdiv_eq : Int.fdiv (dim + (s - 1)) s = (dim + (s - 1)) / s :=
    Int.fdiv_eq_ediv_of_nonneg (dim + (s - 1)) (by omega)
  have hq_lo : 1 ≤ (dim + (s - 1)) / s := by rcases hsv with rfl | rfl | rfl | rfl <;> omega
  have hq_hi : (dim + (s - 1)) / s ≤ dim := by rcases hsv with rfl | rfl | rfl | rfl <;> omega
  have hq_wrap : aFxWrap ((dim + (s - 1)) / s) = (dim + (s - 1)) / s := wrap_id _ (by omega) (by omega)
  have hq_in61 : aIn61 (AVal.int ((dim + (s - 1)) / s)) = true := in61_of_bounds _ (by omega) (by omega)
  have heq : jpeg_thumb_geom_jpeg_scaled_dim (AVal.int dim) (AVal.int s) = AVal.int ((dim + (s - 1)) / s) := by
    unfold jpeg_thumb_geom_jpeg_scaled_dim
    simp only [aGuard, hgd, hgs, ite_true, aFxLt, hfd, isFix_c 1, Bool.and_self, hlt1, aBool,
               Bool.false_eq_true, ite_false, aTruth, hs_ok_av, aNot, aFxSub, hfs, hsub_eq,
               aFxAdd, hsub_fix, hadd_eq, aFxDiv, hadd_fix, hs_ne, Bool.not_true, hdiv_eq,
               hq_wrap, aRet61, hq_in61]
  refine ⟨heq, hq_lo, hq_hi, ?_⟩
  intro h1; subst h1; omega

theorem p20_thumb_fit_bounds (dw dh mw mh : Int)
    (hdw0 : 1 ≤ dw) (hdw1 : dw ≤ 65535)
    (hdh0 : 1 ≤ dh) (hdh1 : dh ≤ 65535)
    (hmw0 : 1 ≤ mw) (hmw1 : mw ≤ 65535)
    (hmh0 : 1 ≤ mh) (hmh1 : mh ≤ 65535) :
    let tw := jpeg_thumb_geom_jpeg_thumb_fit_w_typed dw dh mw mh
    let th := jpeg_thumb_geom_jpeg_thumb_fit_h_typed dw dh mw mh
    1 ≤ tw ∧ tw ≤ dw ∧ tw ≤ mw ∧ 1 ≤ th ∧ th ≤ dh ∧ th ≤ mh := by
  dsimp only []
  unfold jpeg_thumb_geom_jpeg_thumb_fit_w_typed jpeg_thumb_geom_jpeg_thumb_fit_h_typed
  have hp1_lo : 0 ≤ dw * mh := Int.mul_nonneg (by omega) (by omega)
  have hp1_hi : dw * mh ≤ 65535 * 65535 := mul_le_prod (by omega) hdw1 (by omega) hmh1
  have hp2_lo : 0 ≤ mw * dh := Int.mul_nonneg (by omega) (by omega)
  have hp2_hi : mw * dh ≤ 65535 * 65535 := mul_le_prod (by omega) hmw1 (by omega) hdh1
  have hp3_lo : 0 ≤ dh * mw := Int.mul_nonneg (by omega) (by omega)
  have hp3_hi : dh * mw ≤ 65535 * 65535 := mul_le_prod (by omega) hdh1 (by omega) hmw1
  rw [wrap_id dw (by omega) (by omega), wrap_id dh (by omega) (by omega),
      wrap_id mw (by omega) (by omega), wrap_id mh (by omega) (by omega), wrap_c 1,
      mul_id dw mh (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      mul_id mw dh (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      mul_id dh mw (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      wrap_id (dw * mh) (by omega) (by omega), wrap_id (mw * dh) (by omega) (by omega)]
  have hbad : ((((decide (dw < 1) || decide (dh < 1)) || decide (mw < 1)) || decide (mh < 1))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [hbad, Bool.false_eq_true, dite_false]
  by_cases hfit : dw ≤ mw ∧ dh ≤ mh
  · have hf : (decide (dw ≤ mw) && decide (dh ≤ mh)) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; exact hfit
    simp only [hf, dite_true]; omega
  · have hf : (decide (dw ≤ mw) && decide (dh ≤ mh)) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hf, Bool.false_eq_true, dite_false]
    by_cases hge : dw * mh ≥ mw * dh
    · simp only [hge, dite_true]
      have hdiv_eq : aFxDivInt (dh * mw) dw = (dh * mw) / dw :=
        div_id (dh * mw) dw hp3_lo (by omega) hdw0 (by omega)
      have hq_lo0 : 0 ≤ (dh * mw) / dw := Int.ediv_nonneg hp3_lo (by omega)
      have hq_hi0 : (dh * mw) / dw ≤ dh * mw := Int.ediv_le_self dw hp3_lo
      rw [hdiv_eq, wrap_id ((dh * mw) / dw) (by omega) (by omega)]
      have hmw_le_dw : mw ≤ dw := by
        by_cases hle : mw ≤ dw
        · exact hle
        · have h1 : dw < mw := by omega
          have h2 : dw * dh < mw * dh := Int.mul_lt_mul_of_pos_right h1 (by omega)
          have h3 : dh > mh := by omega
          have h4 : dw * mh < dw * dh := Int.mul_lt_mul_of_pos_left h3 (by omega)
          omega
      have hdh_mw_le_dw_mh : dh * mw ≤ dw * mh := by rw [Int.mul_comm dh mw]; omega
      have hq_le_mh : (dh * mw) / dw ≤ mh := by
        have h1 : (dh * mw) / dw ≤ (dw * mh) / dw := Int.ediv_le_ediv (by omega) hdh_mw_le_dw_mh
        have h2 : (dw * mh) / dw = mh := by rw [Int.mul_comm dw mh, Int.mul_ediv_cancel mh (by omega)]
        omega
      have hq_le_dh : (dh * mw) / dw ≤ dh := by
        have h1 : dh * mw ≤ dh * dw := Int.mul_le_mul_of_nonneg_left hmw_le_dw (by omega)
        have h2 : (dh * mw) / dw ≤ (dh * dw) / dw := Int.ediv_le_ediv (by omega) h1
        have h3 : (dh * dw) / dw = dh := Int.mul_ediv_cancel dh (by omega)
        omega
      split <;> omega
    · simp only [hge, dite_false]
      have hdiv_eq : aFxDivInt (dw * mh) dh = (dw * mh) / dh :=
        div_id (dw * mh) dh hp1_lo (by omega) hdh0 (by omega)
      have hq_lo0 : 0 ≤ (dw * mh) / dh := Int.ediv_nonneg hp1_lo (by omega)
      have hq_hi0 : (dw * mh) / dh ≤ dw * mh := Int.ediv_le_self dh hp1_lo
      rw [hdiv_eq, wrap_id ((dw * mh) / dh) (by omega) (by omega)]
      have hmh_le_dh : mh ≤ dh := by
        by_cases hle : mh ≤ dh
        · exact hle
        · have h1 : dh < mh := by omega
          have h2 : dw * dh < dw * mh := Int.mul_lt_mul_of_pos_left h1 (by omega)
          have h3 : dw > mw := by omega
          have h4 : mw * dh < dw * dh := Int.mul_lt_mul_of_pos_right h3 (by omega)
          omega
      have hq_le_mw : (dw * mh) / dh ≤ mw := by
        have h1 : (dw * mh) / dh ≤ (mw * dh) / dh := Int.ediv_le_ediv (by omega) (by omega)
        have h2 : (mw * dh) / dh = mw := Int.mul_ediv_cancel mw (by omega)
        omega
      have hq_le_dw : (dw * mh) / dh ≤ dw := by
        have h1 : dw * mh ≤ dw * dh := Int.mul_le_mul_of_nonneg_left hmh_le_dh (by omega)
        have h2 : (dw * mh) / dh ≤ (dw * dh) / dh := Int.ediv_le_ediv (by omega) h1
        have h3 : (dw * dh) / dh = dw := Int.mul_ediv_cancel dw (by omega)
        omega
      split <;> omega

private theorem fit_w_aval_eq (dw dh mw mh : Int)
    (hdw0 : 1 ≤ dw) (hdw1 : dw ≤ 65535) (hdh0 : 1 ≤ dh) (hdh1 : dh ≤ 65535)
    (hmw0 : 1 ≤ mw) (hmw1 : mw ≤ 65535) (hmh0 : 1 ≤ mh) (hmh1 : mh ≤ 65535) :
    jpeg_thumb_geom_jpeg_thumb_fit_w (AVal.int dw) (AVal.int dh) (AVal.int mw) (AVal.int mh) =
      AVal.int (jpeg_thumb_geom_jpeg_thumb_fit_w_typed dw dh mw mh) := by
  have hb := p20_thumb_fit_bounds dw dh mw mh hdw0 hdw1 hdh0 hdh1 hmw0 hmw1 hmh0 hmh1
  unfold jpeg_thumb_geom_jpeg_thumb_fit_w jpeg_thumb_geom_jpeg_thumb_fit_w_typed
  have hp1_lo : 0 ≤ dw * mh := Int.mul_nonneg (by omega) (by omega)
  have hp1_hi : dw * mh ≤ 65535 * 65535 := mul_le_prod (by omega) hdw1 (by omega) hmh1
  have hp2_lo : 0 ≤ mw * dh := Int.mul_nonneg (by omega) (by omega)
  have hp2_hi : mw * dh ≤ 65535 * 65535 := mul_le_prod (by omega) hmw1 (by omega) hdh1
  have hgdw := in61_of_bounds dw (by omega) (by omega)
  have hgdh := in61_of_bounds dh (by omega) (by omega)
  have hgmw := in61_of_bounds mw (by omega) (by omega)
  have hgmh := in61_of_bounds mh (by omega) (by omega)
  have hfdw := isFix_of_bounds dw (by omega) (by omega)
  have hfdh := isFix_of_bounds dh (by omega) (by omega)
  have hfmw := isFix_of_bounds mw (by omega) (by omega)
  have hfmh := isFix_of_bounds mh (by omega) (by omega)
  have hn1 : decide (dw < 1) = false := by simp only [decide_eq_false_iff_not]; omega
  have hn2 : decide (dh < 1) = false := by simp only [decide_eq_false_iff_not]; omega
  have hn3 : decide (mw < 1) = false := by simp only [decide_eq_false_iff_not]; omega
  have hn4 : decide (mh < 1) = false := by simp only [decide_eq_false_iff_not]; omega
  rw [wrap_id dw (by omega) (by omega), wrap_id dh (by omega) (by omega),
      wrap_id mw (by omega) (by omega), wrap_id mh (by omega) (by omega), wrap_c 1]
  have hbad_lt : aTruth (let x := aFxLt (AVal.int dw) (AVal.int 1); if aTruth x then x else
      let x := aFxLt (AVal.int dh) (AVal.int 1); if aTruth x then x else
      let x := aFxLt (AVal.int mw) (AVal.int 1); if aTruth x then x else
      aFxLt (AVal.int mh) (AVal.int 1)) = false := by
    simp only [aFxLt, hfdw, hfdh, hfmw, hfmh, isFix_c 1, Bool.and_self, ite_true,
               hn1, hn2, hn3, hn4, aBool, Bool.false_eq_true, ite_false, aTruth]
  simp only [aGuard, hgdw, hgdh, hgmw, hgmh, ite_true, hbad_lt, hn1, hn2, hn3, hn4,
             Bool.false_or, Bool.false_eq_true, ite_false, dite_false]
  by_cases hfit : dw ≤ mw ∧ dh ≤ mh
  · have h1 : decide (dw ≤ mw) = true := by simp only [decide_eq_true_eq]; exact hfit.1
    have h2 : decide (dh ≤ mh) = true := by simp only [decide_eq_true_eq]; exact hfit.2
    simp only [aFxLe, hfdw, hfdh, hfmw, hfmh, Bool.and_self, ite_true, h1, h2, aBool, aTruth,
               Bool.and_self, dite_true, aRet61, hgdw]
  · have h12 : (decide (dw ≤ mw) && decide (dh ≤ mh)) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    have h12_av : aTruth (if aTruth (aFxLe (AVal.int dw) (AVal.int mw)) then aFxLe (AVal.int dh) (AVal.int mh) else AVal.nil) = false := by
      by_cases hw : dw ≤ mw
      · have hdh : ¬(dh ≤ mh) := by omega
        simp only [aFxLe, hfdw, hfdh, hfmw, hfmh, Bool.and_self, ite_true, hw, hdh, decide_true, decide_false, aBool, Bool.false_eq_true, aTruth, ite_false]
      · simp only [aFxLe, hfdw, hfmw, Bool.and_self, ite_true, hw, decide_false, aBool, Bool.false_eq_true, aTruth, ite_false]
    simp only [h12, h12_av, Bool.false_eq_true, dite_false, ite_false]
    have hm1 := mul_id dw mh (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    have hm2 := mul_id mw dh (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    have hfm1 : aIsFix (dw * mh) = true := isFix_of_bounds _ (by omega) (by omega)
    have hfm2 : aIsFix (mw * dh) = true := isFix_of_bounds _ (by omega) (by omega)
    have hw1 : aFxWrap (dw * mh) = dw * mh := wrap_id (dw * mh) (by omega) (by omega)
    have hw2 : aFxWrap (mw * dh) = mw * dh := wrap_id (mw * dh) (by omega) (by omega)
    rw [hm1, hm2, hw1, hw2]
    by_cases hge : dw * mh ≥ mw * dh
    · simp only [aFxMul, hfdw, hfdh, hfmw, hfmh, Bool.and_self, ite_true, hm1, hm2, hw1, hw2,
                 aFxGe, hfm1, hfm2, hge, decide_true, aBool, aTruth, dite_true, aRet61, hgmw]
    · have hdh_ne : (dh == 0) = false := by
        cases h : (dh == 0)
        · rfl
        · have : dh = 0 := eq_of_beq h; omega
      have hdv := div_id (dw * mh) dh hp1_lo (by omega) hdh0 (by omega)
      have hfdv : Int.fdiv (dw * mh) dh = (dw * mh) / dh := Int.fdiv_eq_ediv_of_nonneg (dw * mh) (by omega)
      have hq_lo : 0 ≤ (dw * mh) / dh := Int.ediv_nonneg hp1_lo (by omega)
      have hq_hi : (dw * mh) / dh ≤ dw * mh := Int.ediv_le_self dh hp1_lo
      have hqw : aFxWrap ((dw * mh) / dh) = (dw * mh) / dh := wrap_id _ (by omega) (by omega)
      have hqf : aIsFix ((dw * mh) / dh) = true := isFix_of_bounds _ (by omega) (by omega)
      have hqg : aIn61 (AVal.int ((dw * mh) / dh)) = true := in61_of_bounds _ (by omega) (by omega)
      have h1g : aIn61 (AVal.int 1) = true := in61_of_bounds 1 (by decide) (by decide)
      rw [hdv, hqw]
      simp only [aFxMul, hfdw, hfdh, hfmw, hfmh, Bool.and_self, ite_true, hm1, hm2, hw1, hw2,
                 aFxGe, hfm1, hfm2, hge, decide_false, aBool, Bool.false_eq_true, aTruth, dite_false, ite_false,
                 aFxDiv, hdh_ne, Bool.not_true, hfdv, hqw, aFxLt, hqf, isFix_c 1]
      by_cases hlt : (dw * mh) / dh < 1
      · simp only [hlt, decide_true, aBool, aTruth, ite_true, dite_true, aRet61, h1g]
      · simp only [hlt, decide_false, aBool, Bool.false_eq_true, aTruth, ite_false, dite_false, aRet61, hqg, ite_true]

private theorem fit_h_aval_eq (dw dh mw mh : Int)
    (hdw0 : 1 ≤ dw) (hdw1 : dw ≤ 65535) (hdh0 : 1 ≤ dh) (hdh1 : dh ≤ 65535)
    (hmw0 : 1 ≤ mw) (hmw1 : mw ≤ 65535) (hmh0 : 1 ≤ mh) (hmh1 : mh ≤ 65535) :
    jpeg_thumb_geom_jpeg_thumb_fit_h (AVal.int dw) (AVal.int dh) (AVal.int mw) (AVal.int mh) =
      AVal.int (jpeg_thumb_geom_jpeg_thumb_fit_h_typed dw dh mw mh) := by
  unfold jpeg_thumb_geom_jpeg_thumb_fit_h jpeg_thumb_geom_jpeg_thumb_fit_h_typed
  have hp1_lo : 0 ≤ dw * mh := Int.mul_nonneg (by omega) (by omega)
  have hp1_hi : dw * mh ≤ 65535 * 65535 := mul_le_prod (by omega) hdw1 (by omega) hmh1
  have hp2_lo : 0 ≤ mw * dh := Int.mul_nonneg (by omega) (by omega)
  have hp2_hi : mw * dh ≤ 65535 * 65535 := mul_le_prod (by omega) hmw1 (by omega) hdh1
  have hp3_lo : 0 ≤ dh * mw := Int.mul_nonneg (by omega) (by omega)
  have hp3_hi : dh * mw ≤ 65535 * 65535 := mul_le_prod (by omega) hdh1 (by omega) hmw1
  have hgdw := in61_of_bounds dw (by omega) (by omega)
  have hgdh := in61_of_bounds dh (by omega) (by omega)
  have hgmw := in61_of_bounds mw (by omega) (by omega)
  have hgmh := in61_of_bounds mh (by omega) (by omega)
  have hfdw := isFix_of_bounds dw (by omega) (by omega)
  have hfdh := isFix_of_bounds dh (by omega) (by omega)
  have hfmw := isFix_of_bounds mw (by omega) (by omega)
  have hfmh := isFix_of_bounds mh (by omega) (by omega)
  have hn1 : decide (dw < 1) = false := by simp only [decide_eq_false_iff_not]; omega
  have hn2 : decide (dh < 1) = false := by simp only [decide_eq_false_iff_not]; omega
  have hn3 : decide (mw < 1) = false := by simp only [decide_eq_false_iff_not]; omega
  have hn4 : decide (mh < 1) = false := by simp only [decide_eq_false_iff_not]; omega
  rw [wrap_id dw (by omega) (by omega), wrap_id dh (by omega) (by omega),
      wrap_id mw (by omega) (by omega), wrap_id mh (by omega) (by omega), wrap_c 1]
  have hbad_lt : aTruth (let x := aFxLt (AVal.int dw) (AVal.int 1); if aTruth x then x else
      let x := aFxLt (AVal.int dh) (AVal.int 1); if aTruth x then x else
      let x := aFxLt (AVal.int mw) (AVal.int 1); if aTruth x then x else
      aFxLt (AVal.int mh) (AVal.int 1)) = false := by
    simp only [aFxLt, hfdw, hfdh, hfmw, hfmh, isFix_c 1, Bool.and_self, ite_true,
               hn1, hn2, hn3, hn4, aBool, Bool.false_eq_true, ite_false, aTruth]
  simp only [aGuard, hgdw, hgdh, hgmw, hgmh, ite_true, hbad_lt, hn1, hn2, hn3, hn4,
             Bool.false_or, Bool.false_eq_true, ite_false, dite_false]
  by_cases hfit : dw ≤ mw ∧ dh ≤ mh
  · have h1 : decide (dw ≤ mw) = true := by simp only [decide_eq_true_eq]; exact hfit.1
    have h2 : decide (dh ≤ mh) = true := by simp only [decide_eq_true_eq]; exact hfit.2
    simp only [aFxLe, hfdw, hfdh, hfmw, hfmh, Bool.and_self, ite_true, h1, h2, aBool, aTruth,
               Bool.and_self, dite_true, aRet61, hgdh]
  · have h12 : (decide (dw ≤ mw) && decide (dh ≤ mh)) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    have h12_av : aTruth (if aTruth (aFxLe (AVal.int dw) (AVal.int mw)) then aFxLe (AVal.int dh) (AVal.int mh) else AVal.nil) = false := by
      by_cases hw : dw ≤ mw
      · have hdh : ¬(dh ≤ mh) := by omega
        simp only [aFxLe, hfdw, hfdh, hfmw, hfmh, Bool.and_self, ite_true, hw, hdh, decide_true, decide_false, aBool, Bool.false_eq_true, aTruth, ite_false]
      · simp only [aFxLe, hfdw, hfmw, Bool.and_self, ite_true, hw, decide_false, aBool, Bool.false_eq_true, aTruth, ite_false]
    simp only [h12, h12_av, Bool.false_eq_true, dite_false, ite_false]
    have hm1 := mul_id dw mh (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    have hm2 := mul_id mw dh (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    have hm3 := mul_id dh mw (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    have hfm1 : aIsFix (dw * mh) = true := isFix_of_bounds _ (by omega) (by omega)
    have hfm2 : aIsFix (mw * dh) = true := isFix_of_bounds _ (by omega) (by omega)
    have hfm3 : aIsFix (dh * mw) = true := isFix_of_bounds _ (by omega) (by omega)
    have hw1 : aFxWrap (dw * mh) = dw * mh := wrap_id (dw * mh) (by omega) (by omega)
    have hw2 : aFxWrap (mw * dh) = mw * dh := wrap_id (mw * dh) (by omega) (by omega)
    have hw3 : aFxWrap (dh * mw) = dh * mw := wrap_id (dh * mw) (by omega) (by omega)
    rw [hm1, hm2, hw1, hw2]
    by_cases hge : dw * mh ≥ mw * dh
    · have hdw_ne : (dw == 0) = false := by
        cases h : (dw == 0)
        · rfl
        · have : dw = 0 := eq_of_beq h; omega
      have hdv := div_id (dh * mw) dw hp3_lo (by omega) hdw0 (by omega)
      have hfdv : Int.fdiv (dh * mw) dw = (dh * mw) / dw := Int.fdiv_eq_ediv_of_nonneg (dh * mw) (by omega)
      have hq_lo : 0 ≤ (dh * mw) / dw := Int.ediv_nonneg hp3_lo (by omega)
      have hq_hi : (dh * mw) / dw ≤ dh * mw := Int.ediv_le_self dw hp3_lo
      have hqw : aFxWrap ((dh * mw) / dw) = (dh * mw) / dw := wrap_id _ (by omega) (by omega)
      have hqf : aIsFix ((dh * mw) / dw) = true := isFix_of_bounds _ (by omega) (by omega)
      have hqg : aIn61 (AVal.int ((dh * mw) / dw)) = true := in61_of_bounds _ (by omega) (by omega)
      have h1g : aIn61 (AVal.int 1) = true := in61_of_bounds 1 (by decide) (by decide)
      rw [hm3, hdv, hqw]
      simp only [aFxMul, hfdw, hfdh, hfmw, hfmh, Bool.and_self, ite_true, hm1, hm2, hm3, hw1, hw2, hw3,
                 aFxGe, hfm1, hfm2, hge, decide_true, aBool, aTruth, dite_true,
                 aFxDiv, hfm3, hdw_ne, Bool.not_true, Bool.false_eq_true, ite_false, hfdv, hqw, aFxLt, hqf, isFix_c 1]
      by_cases hlt : (dh * mw) / dw < 1
      · simp only [hlt, decide_true, aBool, aTruth, ite_true, dite_true, aRet61, h1g]
      · simp only [hlt, decide_false, aBool, Bool.false_eq_true, aTruth, ite_false, dite_false, aRet61, hqg, ite_true]
    · simp only [aFxMul, hfdw, hfdh, hfmw, hfmh, Bool.and_self, ite_true, hm1, hm2, hw1, hw2,
                 aFxGe, hfm1, hfm2, hge, decide_false, aBool, Bool.false_eq_true, aTruth, dite_false, ite_false, aRet61, hgmh]

theorem p20_choose_scale_covers_target (sw sh ori mw mh : Int) (auto_ori : Bool)
    (hsw0 : 1 ≤ sw) (hsw1 : sw ≤ 65535)
    (hsh0 : 1 ≤ sh) (hsh1 : sh ≤ 65535)
    (ho0 : 0 ≤ ori) (ho1 : ori ≤ 8)
    (hmw0 : 1 ≤ mw) (hmw1 : mw ≤ 65535)
    (hmh0 : 1 ≤ mh) (hmh1 : mh ≤ 65535) :
    let swap := auto_ori && decide (5 ≤ ori) && decide (ori ≤ 8)
    let dw := if swap then sh else sw
    let dh := if swap then sw else sh
    let tw := jpeg_thumb_geom_jpeg_thumb_fit_w_typed dw dh mw mh
    let th := jpeg_thumb_geom_jpeg_thumb_fit_h_typed dw dh mw mh
    let ao : AVal := if auto_ori then aTrue else AVal.nil
    ∃ s : Int,
      jpeg_thumb_geom_jpeg_choose_scale (AVal.int sw) (AVal.int sh) (AVal.int ori) ao (AVal.int mw) (AVal.int mh) = AVal.int s ∧
      jpeg_thumb_geom_jpeg_scale_ok_p_typed s = true ∧
      (dw + (s - 1)) / s ≥ tw ∧ (dh + (s - 1)) / s ≥ th := by
  dsimp only []
  let swap := auto_ori && decide (5 ≤ ori) && decide (ori ≤ 8)
  let dw := if swap then sh else sw
  let dh := if swap then sw else sh
  let tw := jpeg_thumb_geom_jpeg_thumb_fit_w_typed dw dh mw mh
  let th := jpeg_thumb_geom_jpeg_thumb_fit_h_typed dw dh mw mh
  have hdw0 : 1 ≤ dw := by dsimp [dw]; split <;> omega
  have hdw1 : dw ≤ 65535 := by dsimp [dw]; split <;> omega
  have hdh0 : 1 ≤ dh := by dsimp [dh]; split <;> omega
  have hdh1 : dh ≤ 65535 := by dsimp [dh]; split <;> omega
  have hfit := p20_thumb_fit_bounds dw dh mw mh hdw0 hdw1 hdh0 hdh1 hmw0 hmw1 hmh0 hmh1
  have htw_fix : aIsFix tw = true := isFix_of_bounds tw (by omega) (by omega)
  have hth_fix : aIsFix th = true := isFix_of_bounds th (by omega) (by omega)
  have hsd8w := (p20_scaled_dim_bounds dw 8 hdw0 hdw1 (by decide) (by decide) (by decide)).1
  have hsd8h := (p20_scaled_dim_bounds dh 8 hdh0 hdh1 (by decide) (by decide) (by decide)).1
  have hsd4w := (p20_scaled_dim_bounds dw 4 hdw0 hdw1 (by decide) (by decide) (by decide)).1
  have hsd4h := (p20_scaled_dim_bounds dh 4 hdh0 hdh1 (by decide) (by decide) (by decide)).1
  have hsd2w := (p20_scaled_dim_bounds dw 2 hdw0 hdw1 (by decide) (by decide) (by decide)).1
  have hsd2h := (p20_scaled_dim_bounds dh 2 hdh0 hdh1 (by decide) (by decide) (by decide)).1
  have hswap_av : aTruth (if aTruth (if auto_ori then aTrue else AVal.nil) then
      if aTruth (aFxGe (AVal.int ori) (AVal.int 5)) then aFxLe (AVal.int ori) (AVal.int 8) else AVal.nil
      else AVal.nil) = swap := by
    have hfo := isFix_of_bounds ori (by omega) (by omega)
    cases auto_ori
    · simp only [swap, Bool.false_and, Bool.false_eq_true, ite_false, aTruth]
    · simp only [swap, Bool.true_and, ite_true, aTruth, aFxGe, aFxLe, hfo, isFix_c 5, isFix_c 8, Bool.and_self]
      by_cases h5 : 5 ≤ ori
      · have h5' : ori ≥ 5 := by omega
        have h8 : ori ≤ 8 := ho1
        simp only [h5, h5', h8, decide_true, aBool, aTruth, ite_true, Bool.and_self]
      · have h5' : ¬(ori ≥ 5) := by omega
        simp only [h5, h5', decide_false, aBool, Bool.false_eq_true, aTruth, ite_false, Bool.false_and]
  have hbad_av : aTruth (let x := aFxLe (AVal.int sw) (AVal.int 0); if aTruth x then x else
      let x := aFxLe (AVal.int sh) (AVal.int 0); if aTruth x then x else
      let x := aFxLe (AVal.int mw) (AVal.int 0); if aTruth x then x else
      let x := aFxLe (AVal.int mh) (AVal.int 0); if aTruth x then x else
      let x := aFxGt (AVal.int sw) (AVal.int 65535); if aTruth x then x else
      let x := aFxGt (AVal.int sh) (AVal.int 65535); if aTruth x then x else
      let x := aFxGt (AVal.int mw) (AVal.int 65535); if aTruth x then x else
      aFxGt (AVal.int mh) (AVal.int 65535)) = false := by
    have hfsw := isFix_of_bounds sw (by omega) (by omega)
    have hfsh := isFix_of_bounds sh (by omega) (by omega)
    have hfmw := isFix_of_bounds mw (by omega) (by omega)
    have hfmh := isFix_of_bounds mh (by omega) (by omega)
    have c1 : decide (sw ≤ 0) = false := by simp only [decide_eq_false_iff_not]; omega
    have c2 : decide (sh ≤ 0) = false := by simp only [decide_eq_false_iff_not]; omega
    have c3 : decide (mw ≤ 0) = false := by simp only [decide_eq_false_iff_not]; omega
    have c4 : decide (mh ≤ 0) = false := by simp only [decide_eq_false_iff_not]; omega
    have c5 : decide (sw > 65535) = false := by simp only [decide_eq_false_iff_not]; omega
    have c6 : decide (sh > 65535) = false := by simp only [decide_eq_false_iff_not]; omega
    have c7 : decide (mw > 65535) = false := by simp only [decide_eq_false_iff_not]; omega
    have c8 : decide (mh > 65535) = false := by simp only [decide_eq_false_iff_not]; omega
    simp only [aFxLe, aFxGt, hfsw, hfsh, hfmw, hfmh, isFix_c 0, isFix_c 65535, Bool.and_self,
               ite_true, c1, c2, c3, c4, c5, c6, c7, c8, aBool, Bool.false_eq_true, aTruth, ite_false]
  have hdw_av : (if swap = true then AVal.int sh else AVal.int sw) = AVal.int dw := by
    dsimp [dw]; split <;> rfl
  have hdh_av : (if swap = true then AVal.int sw else AVal.int sh) = AVal.int dh := by
    dsimp [dh]; split <;> rfl
  have hgsw := in61_of_bounds sw (by omega) (by omega)
  have hgsh := in61_of_bounds sh (by omega) (by omega)
  have hgo := in61_of_bounds ori (by omega) (by omega)
  have hgmw := in61_of_bounds mw (by omega) (by omega)
  have hgmh := in61_of_bounds mh (by omega) (by omega)
  have hfw := fit_w_aval_eq dw dh mw mh hdw0 hdw1 hdh0 hdh1 hmw0 hmw1 hmh0 hmh1
  have hfh := fit_h_aval_eq dw dh mw mh hdw0 hdw1 hdh0 hdh1 hmw0 hmw1 hmh0 hmh1
  have hf8w : aIsFix ((dw + (8 - 1)) / 8) = true := isFix_of_bounds _ (by omega) (by omega)
  have hf8h : aIsFix ((dh + (8 - 1)) / 8) = true := isFix_of_bounds _ (by omega) (by omega)
  have hf4w : aIsFix ((dw + (4 - 1)) / 4) = true := isFix_of_bounds _ (by omega) (by omega)
  have hf4h : aIsFix ((dh + (4 - 1)) / 4) = true := isFix_of_bounds _ (by omega) (by omega)
  have hf2w : aIsFix ((dw + (2 - 1)) / 2) = true := isFix_of_bounds _ (by omega) (by omega)
  have hf2h : aIsFix ((dh + (2 - 1)) / 2) = true := isFix_of_bounds _ (by omega) (by omega)
  have hg8 : aIn61 (AVal.int 8) = true := in61_of_bounds 8 (by decide) (by decide)
  have hg4 : aIn61 (AVal.int 4) = true := in61_of_bounds 4 (by decide) (by decide)
  have hg2 : aIn61 (AVal.int 2) = true := in61_of_bounds 2 (by decide) (by decide)
  have hg1 : aIn61 (AVal.int 1) = true := in61_of_bounds 1 (by decide) (by decide)
  have hstep : jpeg_thumb_geom_jpeg_choose_scale (AVal.int sw) (AVal.int sh) (AVal.int ori)
      (if auto_ori then aTrue else AVal.nil) (AVal.int mw) (AVal.int mh) =
      aRet61 (if aTruth (if aTruth (aFxGe (AVal.int ((dw + (8 - 1)) / 8)) (AVal.int tw))
                         then aFxGe (AVal.int ((dh + (8 - 1)) / 8)) (AVal.int th) else AVal.nil)
              then AVal.int 8
              else if aTruth (if aTruth (aFxGe (AVal.int ((dw + (4 - 1)) / 4)) (AVal.int tw))
                              then aFxGe (AVal.int ((dh + (4 - 1)) / 4)) (AVal.int th) else AVal.nil)
              then AVal.int 4
              else if aTruth (if aTruth (aFxGe (AVal.int ((dw + (2 - 1)) / 2)) (AVal.int tw))
                              then aFxGe (AVal.int ((dh + (2 - 1)) / 2)) (AVal.int th) else AVal.nil)
              then AVal.int 2
              else AVal.int 1) := by
    unfold jpeg_thumb_geom_jpeg_choose_scale
    simp only [aGuard, hgsw, hgsh, hgo, hgmw, hgmh, ite_true]
    rw [hbad_av]
    simp only [Bool.false_eq_true, ite_false]
    rw [hswap_av]
    simp only [hdw_av, hdh_av, hfw, hfh, hsd8w, hsd8h, hsd4w, hsd4h, hsd2w, hsd2h]
    rfl
  by_cases h8 : (dw + (8 - 1)) / 8 ≥ tw ∧ (dh + (8 - 1)) / 8 ≥ th
  · refine ⟨8, ?_, by decide, h8.1, h8.2⟩
    rw [hstep]
    simp only [aFxGe, hf8w, hf8h, htw_fix, hth_fix, Bool.and_self, ite_true, h8.1, h8.2, decide_true, aBool, aTruth, aRet61, hg8]
  · have h8f : aTruth (if aTruth (aFxGe (AVal.int ((dw + (8 - 1)) / 8)) (AVal.int tw)) then
        aFxGe (AVal.int ((dh + (8 - 1)) / 8)) (AVal.int th) else AVal.nil) = false := by
      by_cases hw : (dw + (8 - 1)) / 8 ≥ tw
      · have hh : ¬((dh + (8 - 1)) / 8 ≥ th) := by omega
        simp only [aFxGe, hf8w, hf8h, htw_fix, hth_fix, Bool.and_self, ite_true, hw, hh, decide_true, decide_false, aBool, Bool.false_eq_true, aTruth, ite_false]
      · simp only [aFxGe, hf8w, htw_fix, Bool.and_self, ite_true, hw, decide_false, aBool, Bool.false_eq_true, aTruth, ite_false]
    by_cases h4 : (dw + (4 - 1)) / 4 ≥ tw ∧ (dh + (4 - 1)) / 4 ≥ th
    · refine ⟨4, ?_, by decide, h4.1, h4.2⟩
      rw [hstep, h8f]
      simp only [Bool.false_eq_true, ite_false, aFxGe, hf4w, hf4h, htw_fix, hth_fix, Bool.and_self, ite_true, h4.1, h4.2, decide_true, aBool, aTruth, aRet61, hg4]
    · have h4f : aTruth (if aTruth (aFxGe (AVal.int ((dw + (4 - 1)) / 4)) (AVal.int tw)) then
          aFxGe (AVal.int ((dh + (4 - 1)) / 4)) (AVal.int th) else AVal.nil) = false := by
        by_cases hw : (dw + (4 - 1)) / 4 ≥ tw
        · have hh : ¬((dh + (4 - 1)) / 4 ≥ th) := by omega
          simp only [aFxGe, hf4w, hf4h, htw_fix, hth_fix, Bool.and_self, ite_true, hw, hh, decide_true, decide_false, aBool, Bool.false_eq_true, aTruth, ite_false]
        · simp only [aFxGe, hf4w, htw_fix, Bool.and_self, ite_true, hw, decide_false, aBool, Bool.false_eq_true, aTruth, ite_false]
      by_cases h2 : (dw + (2 - 1)) / 2 ≥ tw ∧ (dh + (2 - 1)) / 2 ≥ th
      · refine ⟨2, ?_, by decide, h2.1, h2.2⟩
        rw [hstep, h8f, h4f]
        simp only [Bool.false_eq_true, ite_false, aFxGe, hf2w, hf2h, htw_fix, hth_fix, Bool.and_self, ite_true, h2.1, h2.2, decide_true, aBool, aTruth, aRet61, hg2]
      · have h2f : aTruth (if aTruth (aFxGe (AVal.int ((dw + (2 - 1)) / 2)) (AVal.int tw)) then
            aFxGe (AVal.int ((dh + (2 - 1)) / 2)) (AVal.int th) else AVal.nil) = false := by
          by_cases hw : (dw + (2 - 1)) / 2 ≥ tw
          · have hh : ¬((dh + (2 - 1)) / 2 ≥ th) := by omega
            simp only [aFxGe, hf2w, hf2h, htw_fix, hth_fix, Bool.and_self, ite_true, hw, hh, decide_true, decide_false, aBool, Bool.false_eq_true, aTruth, ite_false]
          · simp only [aFxGe, hf2w, htw_fix, Bool.and_self, ite_true, hw, decide_false, aBool, Bool.false_eq_true, aTruth, ite_false]
        have htw_le : tw ≤ dw := hfit.2.1
        have hth_le : th ≤ dh := hfit.2.2.2.2.1
        refine ⟨1, ?_, by decide, ?_, ?_⟩
        · rw [hstep, h8f, h4f, h2f]
          simp only [Bool.false_eq_true, ite_false, aRet61, hg1, ite_true]
        · simp only [Int.sub_self, Int.add_zero, Int.ediv_one]; exact htw_le
        · simp only [Int.sub_self, Int.add_zero, Int.ediv_one]; exact hth_le

theorem p20_choose_scale_nonpos_fallback (sw sh ori mw mh : Int) (auto_ori : Bool)
    (hsw0 : -1152921504606846976 ≤ sw) (hsw1 : sw < 1152921504606846976)
    (hsh0 : -1152921504606846976 ≤ sh) (hsh1 : sh < 1152921504606846976)
    (ho0 : -1152921504606846976 ≤ ori) (ho1 : ori < 1152921504606846976)
    (hmw0 : -1152921504606846976 ≤ mw) (hmw1 : mw < 1152921504606846976)
    (hmh0 : -1152921504606846976 ≤ mh) (hmh1 : mh < 1152921504606846976)
    (hbad : mw ≤ 0 ∨ mh ≤ 0) :
    let ao : AVal := if auto_ori then aTrue else AVal.nil
    jpeg_thumb_geom_jpeg_choose_scale (AVal.int sw) (AVal.int sh) (AVal.int ori) ao (AVal.int mw) (AVal.int mh) = AVal.int 1 := by
  dsimp only []
  unfold jpeg_thumb_geom_jpeg_choose_scale
  have hgsw := in61_of_bounds sw hsw0 hsw1
  have hgsh := in61_of_bounds sh hsh0 hsh1
  have hgo := in61_of_bounds ori ho0 ho1
  have hgmw := in61_of_bounds mw hmw0 hmw1
  have hgmh := in61_of_bounds mh hmh0 hmh1
  have hfsw := isFix_of_bounds sw hsw0 hsw1
  have hfsh := isFix_of_bounds sh hsh0 hsh1
  have hfmw := isFix_of_bounds mw hmw0 hmw1
  have hfmh := isFix_of_bounds mh hmh0 hmh1
  have hg1 : aIn61 (AVal.int 1) = true := in61_of_bounds 1 (by decide) (by decide)
  simp only [aGuard, hgsw, hgsh, hgo, hgmw, hgmh, ite_true]
  by_cases c1 : sw ≤ 0
  · simp only [aFxLe, hfsw, isFix_c 0, Bool.and_self, ite_true, c1, decide_true, aBool, aTruth, aRet61, hg1]
  · by_cases c2 : sh ≤ 0
    · simp only [aFxLe, hfsw, hfsh, isFix_c 0, Bool.and_self, ite_true, c1, c2, decide_false, decide_true, aBool, Bool.false_eq_true, aTruth, ite_false, aRet61, hg1]
    · rcases hbad with c3 | c4
      · simp only [aFxLe, hfsw, hfsh, hfmw, isFix_c 0, Bool.and_self, ite_true, c1, c2, c3, decide_false, decide_true, aBool, Bool.false_eq_true, aTruth, ite_false, aRet61, hg1]
      · by_cases c3 : mw ≤ 0
        · simp only [aFxLe, hfsw, hfsh, hfmw, isFix_c 0, Bool.and_self, ite_true, c1, c2, c3, decide_false, decide_true, aBool, Bool.false_eq_true, aTruth, ite_false, aRet61, hg1]
        · simp only [aFxLe, hfsw, hfsh, hfmw, hfmh, isFix_c 0, Bool.and_self, ite_true, c1, c2, c3, c4, decide_false, decide_true, aBool, Bool.false_eq_true, aTruth, ite_false, aRet61, hg1]

-- ===========================================================================
-- P21: Tiled Progressive JPEG (SOF2), VP8, and VP8L Region Admission
-- ===========================================================================

private theorem dite_false_eq_true {P : Prop} [Decidable P] {f : P → Bool}
    (h : (if hp : P then f hp else false) = true) : ∃ hp : P, f hp = true := by
  by_cases hp : P
  · simp only [hp, dite_true] at h; exact ⟨hp, h⟩
  · simp only [hp, dite_false] at h; cases h

theorem p21_prog_work_ok_exact (iw mv tblks nf mwb : Int)
    (hiw0 : -1152921504606846976 ≤ iw) (hiw1 : iw < 1152921504606846976)
    (hmv0 : -1152921504606846976 ≤ mv) (hmv1 : mv < 1152921504606846976)
    (htb0 : -1152921504606846976 ≤ tblks) (htb1 : tblks < 1152921504606846976)
    (hnf0 : -1152921504606846976 ≤ nf) (hnf1 : nf < 1152921504606846976)
    (hmw0 : -1152921504606846976 ≤ mwb) (hmw1 : mwb < 1152921504606846976) :
    jpeg_thumb_geom_tile_prog_work_ok_p_typed iw mv tblks nf mwb = true →
      ((iw + 32) * (12 * (8 * mv + 4)) + 393216) + 16 * nf + 132 * tblks ≤ mwb := by
  intro hok
  unfold jpeg_thumb_geom_tile_prog_work_ok_p_typed at hok
  rw [wrap_id iw hiw0 hiw1, wrap_id mv hmv0 hmv1, wrap_id tblks htb0 htb1,
      wrap_id nf hnf0 hnf1, wrap_id mwb hmw0 hmw1,
      wrap_c 1, wrap_c 3, wrap_c 4, wrap_c 0, wrap_c 65535, wrap_c 16777212, wrap_c 1073741824] at hok
  have ⟨hiw_lo, hok⟩ := dite_false_eq_true hok
  have ⟨hiw_hi, hok⟩ := dite_false_eq_true hok
  have ⟨hmv_lo, hok⟩ := dite_false_eq_true hok
  have ⟨hmv_hi, hok⟩ := dite_false_eq_true hok
  have ⟨htb_lo, hok⟩ := dite_false_eq_true hok
  have ⟨htb_hi, hok⟩ := dite_false_eq_true hok
  have ⟨hnf_v, hok⟩ := dite_false_eq_true hok
  have ⟨hmw_lo, hok⟩ := dite_false_eq_true hok
  have ⟨hmw_hi, hok⟩ := dite_false_eq_true hok
  simp only [Bool.or_eq_true, decide_eq_true_eq] at hnf_v
  have hnf_b : 1 ≤ nf ∧ nf ≤ 4 := by omega
  have hscr_lo : 0 ≤ (iw + 32) * (12 * (8 * mv + 4)) := Int.mul_nonneg (by omega) (by omega)
  have hscr_hi : (iw + 32) * (12 * (8 * mv + 4)) ≤ 65567 * (12 * 36) :=
    mul_le_prod (by omega) (by omega) (by omega) (by omega)
  have hscr_eq : jpeg_thumb_geom_tile_jpeg_scratch_bytes_typed iw mv =
      (iw + 32) * (12 * (8 * mv + 4)) + 393216 := by
    unfold jpeg_thumb_geom_tile_jpeg_scratch_bytes_typed
    rw [add_id iw 32 hiw0 hiw1 (by decide) (by decide) (by omega) (by omega),
        mul_id 8 mv (by decide) (by decide) hmv0 hmv1 (by omega) (by omega),
        add_id (8 * mv) 4 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        mul_id 12 (8 * mv + 4) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega),
        mul_id (iw + 32) (12 * (8 * mv + 4)) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        add_id ((iw + 32) * (12 * (8 * mv + 4))) 393216 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
  have hbase_eq : aFxAddInt (jpeg_thumb_geom_tile_jpeg_scratch_bytes_typed iw mv) (aFxMulInt 16 nf) =
      ((iw + 32) * (12 * (8 * mv + 4)) + 393216) + 16 * nf := by
    rw [hscr_eq, mul_id 16 nf (by decide) (by decide) hnf0 hnf1 (by omega) (by omega),
        add_id ((iw + 32) * (12 * (8 * mv + 4)) + 393216) (16 * nf) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  dsimp only [] at hok
  rw [hbase_eq] at hok
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
  rcases hok with ⟨hble, htle⟩
  rw [wrap_id (((iw + 32) * (12 * (8 * mv + 4)) + 393216) + 16 * nf) (by omega) (by omega)] at hble
  have hsub_eq : aFxSubInt mwb (((iw + 32) * (12 * (8 * mv + 4)) + 393216) + 16 * nf) =
      mwb - (((iw + 32) * (12 * (8 * mv + 4)) + 393216) + 16 * nf) :=
    sub_id _ _ hmw0 hmw1 (by omega) (by omega) (by omega) (by omega)
  have hdiv_eq : aFxDivInt (mwb - (((iw + 32) * (12 * (8 * mv + 4)) + 393216) + 16 * nf)) 132 =
      (mwb - (((iw + 32) * (12 * (8 * mv + 4)) + 393216) + 16 * nf)) / 132 :=
    div_id _ 132 (by omega) (by omega) (by decide) (by decide)
  rw [hsub_eq, hdiv_eq, wrap_id _ (by omega) (by omega)] at htle
  omega

theorem p21_vp8_mb_end_covers_luma_and_chroma_halo (h y0 y1 y : Int)
    (hh0 : 1 ≤ h) (hh1 : h ≤ 16383)
    (hy0 : 0 ≤ y0) (hylt : y0 < y1) (hy1 : y1 ≤ h)
    (hy_lo : y0 ≤ y) (hy_hi : y < y1) :
    let mb_end := media_tile_geom_tile_vp8_mb_end_typed h y1
    1 ≤ mb_end ∧ mb_end ≤ (h + 15) / 16 ∧
      (if y + 3 < h - 1 then y + 3 else h - 1) < mb_end * 16 ∧
      (if (y + 1) / 2 + 3 < (h + 1) / 2 - 1 then (y + 1) / 2 + 3 else (h + 1) / 2 - 1) < mb_end * 8 := by
  dsimp only []
  unfold media_tile_geom_tile_vp8_mb_end_typed
  rw [add_id h 15 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      div_id (h + 15) 16 (by omega) (by omega) (by decide) (by decide),
      add_id y1 22 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      div_id (y1 + 22) 16 (by omega) (by omega) (by decide) (by decide)]
  dsimp only []
  rw [wrap_id ((y1 + 22) / 16) (by omega) (by omega), wrap_id ((h + 15) / 16) (by omega) (by omega)]
  by_cases hlt : (y1 + 22) / 16 < (h + 15) / 16
  · simp only [hlt, dite_true]
    refine ⟨by omega, by omega, ?_, ?_⟩
    · split <;> omega
    · split <;> omega
  · simp only [hlt, dite_false]
    refine ⟨by omega, by omega, ?_, ?_⟩
    · split <;> omega
    · split <;> omega

theorem p21_vp8_work_ok_exact (mb_w mb_end mwb : Int)
    (hw0 : -1152921504606846976 ≤ mb_w) (hw1 : mb_w < 1152921504606846976)
    (he0 : -1152921504606846976 ≤ mb_end) (he1 : mb_end < 1152921504606846976)
    (hm0 : -1152921504606846976 ≤ mwb) (hm1 : mwb < 1152921504606846976) :
    media_tile_geom_tile_vp8_work_ok_p (AVal.int mb_w) (AVal.int mb_end) (AVal.int mwb) = aTrue →
      mb_w * (mb_end * 388 + 408) + 65536 ≤ mwb := by
  intro hok
  unfold media_tile_geom_tile_vp8_work_ok_p at hok
  have hgw := in61_of_bounds mb_w hw0 hw1
  have hge := in61_of_bounds mb_end he0 he1
  have hgm := in61_of_bounds mwb hm0 hm1
  have hfw := isFix_of_bounds mb_w hw0 hw1
  have hfe := isFix_of_bounds mb_end he0 he1
  have hfm := isFix_of_bounds mwb hm0 hm1
  simp only [aGuard, hgw, hge, hgm, ite_true] at hok
  have ⟨h1, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h2, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h3, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h4, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h5, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h6, h7⟩ := ite_nil_eq_aTrue hok
  simp only [aFxGe, aFxLe, hfw, hfe, hfm, isFix_c 1, isFix_c 1024, isFix_c 65536, isFix_c 67108864,
             Bool.and_self, ite_true] at h1 h2 h3 h4 h5 h6
  have hmbw_lo : 1 ≤ mb_w := by have := aTruth_aBool_eq_true h1; simp only [decide_eq_true_eq] at this; omega
  have hmbw_hi : mb_w ≤ 1024 := by have := aTruth_aBool_eq_true h2; simp only [decide_eq_true_eq] at this; omega
  have hmbe_lo : 1 ≤ mb_end := by have := aTruth_aBool_eq_true h3; simp only [decide_eq_true_eq] at this; omega
  have hmbe_hi : mb_end ≤ 1024 := by have := aTruth_aBool_eq_true h4; simp only [decide_eq_true_eq] at this; omega
  have hmwb_lo : 65536 ≤ mwb := by have := aTruth_aBool_eq_true h5; simp only [decide_eq_true_eq] at this; omega
  have hmwb_hi : mwb ≤ 67108864 := by have := aTruth_aBool_eq_true h6; simp only [decide_eq_true_eq] at this; omega
  have hm_eq : aFxMulInt mb_end 388 = mb_end * 388 :=
    mul_id mb_end 388 he0 he1 (by decide) (by decide) (by omega) (by omega)
  have hm_fix : aIsFix (mb_end * 388) = true := isFix_of_bounds _ (by omega) (by omega)
  have hp_eq : aFxAddInt (mb_end * 388) 408 = mb_end * 388 + 408 :=
    add_id (mb_end * 388) 408 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
  have hp_fix : aIsFix (mb_end * 388 + 408) = true := isFix_of_bounds _ (by omega) (by omega)
  have hp_ne : ((mb_end * 388 + 408) == 0) = false := by
    cases h : ((mb_end * 388 + 408) == 0)
    · rfl
    · have : mb_end * 388 + 408 = 0 := eq_of_beq h; omega
  have hs_eq : aFxSubInt mwb 65536 = mwb - 65536 :=
    sub_id mwb 65536 hm0 hm1 (by decide) (by decide) (by omega) (by omega)
  have hs_fix : aIsFix (mwb - 65536) = true := isFix_of_bounds _ (by omega) (by omega)
  have hfd_b := fdiv_nonneg_bounds (mwb - 65536) (mb_end * 388 + 408) (by omega) (by omega)
  have hfd_wrap : aFxWrap (Int.fdiv (mwb - 65536) (mb_end * 388 + 408)) =
      Int.fdiv (mwb - 65536) (mb_end * 388 + 408) := wrap_id _ (by omega) (by omega)
  have hfd_fix : aIsFix (Int.fdiv (mwb - 65536) (mb_end * 388 + 408)) = true :=
    isFix_of_bounds _ (by omega) (by omega)
  simp only [aFxMul, aFxAdd, aFxSub, hfe, hfm, isFix_c 388, isFix_c 408, isFix_c 65536,
             Bool.and_self, ite_true, hm_eq, hm_fix, hp_eq, hs_eq,
             aFxDiv, hs_fix, hp_fix, hp_ne, Bool.not_true, Bool.false_eq_true, ite_false,
             hfd_wrap, aFxLe, hfw, hfd_fix, aBool_eq_aTrue_iff, decide_eq_true_eq] at h7
  rw [Int.fdiv_eq_ediv_of_nonneg (mwb - 65536) (by omega)] at h7
  have hmul_le : mb_w * (mb_end * 388 + 408) ≤ mwb - 65536 :=
    mul_le_of_le_ediv (by omega) h7
  omega

theorem p21_vp8l_work_ok_exact (w h mwb : Int) (may_unbundle : Bool)
    (hw0 : -1152921504606846976 ≤ w) (hw1 : w < 1152921504606846976)
    (hh0 : -1152921504606846976 ≤ h) (hh1 : h < 1152921504606846976)
    (hm0 : -1152921504606846976 ≤ mwb) (hm1 : mwb < 1152921504606846976) :
    let mu : AVal := if may_unbundle then aTrue else AVal.nil
    media_tile_geom_tile_vp8l_work_ok_p (AVal.int w) (AVal.int h) mu (AVal.int mwb) = aTrue →
      (if may_unbundle then 8 else 4) * (w * h) + 12 * (((w + 3) / 4) * ((h + 3) / 4)) + 655360 ≤ mwb := by
  dsimp only []
  intro hok
  unfold media_tile_geom_tile_vp8l_work_ok_p at hok
  have hgw := in61_of_bounds w hw0 hw1
  have hgh := in61_of_bounds h hh0 hh1
  have hgm := in61_of_bounds mwb hm0 hm1
  have hfw := isFix_of_bounds w hw0 hw1
  have hfh := isFix_of_bounds h hh0 hh1
  have hfm := isFix_of_bounds mwb hm0 hm1
  simp only [aGuard, hgw, hgh, hgm, ite_true] at hok
  have ⟨h1, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h2, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h3, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h4, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h5, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h6, h7⟩ := ite_nil_eq_aTrue hok
  simp only [aFxGe, aFxLe, hfw, hfh, hfm, isFix_c 1, isFix_c 16384, isFix_c 655360, isFix_c 67108864,
             Bool.and_self, ite_true] at h1 h2 h3 h4 h5 h6
  have hw_lo : 1 ≤ w := by have := aTruth_aBool_eq_true h1; simp only [decide_eq_true_eq] at this; omega
  have hw_hi : w ≤ 16384 := by have := aTruth_aBool_eq_true h2; simp only [decide_eq_true_eq] at this; omega
  have hh_lo : 1 ≤ h := by have := aTruth_aBool_eq_true h3; simp only [decide_eq_true_eq] at this; omega
  have hh_hi : h ≤ 16384 := by have := aTruth_aBool_eq_true h4; simp only [decide_eq_true_eq] at this; omega
  have hm_lo : 655360 ≤ mwb := by have := aTruth_aBool_eq_true h5; simp only [decide_eq_true_eq] at this; omega
  have hm_hi : mwb ≤ 67108864 := by have := aTruth_aBool_eq_true h6; simp only [decide_eq_true_eq] at this; omega
  have hsw_add : aFxAddInt w 3 = w + 3 := add_id w 3 hw0 hw1 (by decide) (by decide) (by omega) (by omega)
  have hsh_add : aFxAddInt h 3 = h + 3 := add_id h 3 hh0 hh1 (by decide) (by decide) (by omega) (by omega)
  have hsw_f : aIsFix (w + 3) = true := isFix_of_bounds _ (by omega) (by omega)
  have hsh_f : aIsFix (h + 3) = true := isFix_of_bounds _ (by omega) (by omega)
  have hsw_d : Int.fdiv (w + 3) 4 = (w + 3) / 4 := Int.fdiv_eq_ediv_of_nonneg (w + 3) (by omega)
  have hsh_d : Int.fdiv (h + 3) 4 = (h + 3) / 4 := Int.fdiv_eq_ediv_of_nonneg (h + 3) (by omega)
  have hsw_w : aFxWrap ((w + 3) / 4) = (w + 3) / 4 := wrap_id _ (by omega) (by omega)
  have hsh_w : aFxWrap ((h + 3) / 4) = (h + 3) / 4 := wrap_id _ (by omega) (by omega)
  have hsw_fx : aIsFix ((w + 3) / 4) = true := isFix_of_bounds _ (by omega) (by omega)
  have hsh_fx : aIsFix ((h + 3) / 4) = true := isFix_of_bounds _ (by omega) (by omega)
  have hsp_lo : 0 ≤ ((w + 3) / 4) * ((h + 3) / 4) := Int.mul_nonneg (by omega) (by omega)
  have hsp_hi : ((w + 3) / 4) * ((h + 3) / 4) ≤ 4096 * 4096 := mul_le_prod (by omega) (by omega) (by omega) (by omega)
  have hsp_eq : aFxMulInt ((w + 3) / 4) ((h + 3) / 4) = ((w + 3) / 4) * ((h + 3) / 4) :=
    mul_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  have hsp_fx : aIsFix (((w + 3) / 4) * ((h + 3) / 4)) = true := isFix_of_bounds _ (by omega) (by omega)
  have hsb_eq : aFxMulInt 12 (((w + 3) / 4) * ((h + 3) / 4)) = 12 * (((w + 3) / 4) * ((h + 3) / 4)) :=
    mul_id 12 _ (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)
  have hsb_fx : aIsFix (12 * (((w + 3) / 4) * ((h + 3) / 4))) = true := isFix_of_bounds _ (by omega) (by omega)
  have hfix_eq : aFxAddInt (12 * (((w + 3) / 4) * ((h + 3) / 4))) 655360 =
      12 * (((w + 3) / 4) * ((h + 3) / 4)) + 655360 :=
    add_id _ 655360 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
  have hfix_fx : aIsFix (12 * (((w + 3) / 4) * ((h + 3) / 4)) + 655360) = true :=
    isFix_of_bounds _ (by omega) (by omega)
  have hbpp_av : (if aTruth (if may_unbundle then aTrue else AVal.nil) then AVal.int 8 else AVal.int 4) =
      AVal.int (if may_unbundle then 8 else 4) := by cases may_unbundle <;> rfl
  let fixed : Int := 12 * (((w + 3) / 4) * ((h + 3) / 4)) + 655360
  let bpp : Int := if may_unbundle then 8 else 4
  have hbpp_pos : 1 ≤ bpp := by cases may_unbundle <;> simp [bpp]
  have hbpp_hi : bpp ≤ 8 := by cases may_unbundle <;> simp [bpp]
  have hbpp_fx : aIsFix bpp = true := isFix_of_bounds bpp (by omega) (by omega)
  have hbpp_ne : (bpp == 0) = false := by cases may_unbundle <;> decide
  have hh_ne : (h == 0) = false := by
    cases h0 : (h == 0)
    · rfl
    · have : h = 0 := eq_of_beq h0; omega
  have h4_ne : ((4 : Int) == 0) = false := by decide
  simp only [aFxAdd, aFxDiv, aFxMul, hfw, hfh, isFix_c 3, isFix_c 4, isFix_c 12, isFix_c 655360,
             Bool.and_self, ite_true, hsw_add, hsh_add, hsw_f, hsh_f, h4_ne, Bool.not_true,
             Bool.false_eq_true, ite_false, hsw_d, hsh_d, hsw_w, hsh_w, hsw_fx, hsh_fx,
             hsp_eq, hsp_fx, hsb_eq, hsb_fx, hfix_eq, hbpp_av] at h7
  have ⟨hfix_le_av, hdiv_av⟩ := ite_nil_eq_aTrue h7
  simp only [aFxLe, hfix_fx, hfm, Bool.and_self, ite_true] at hfix_le_av
  have hfix_le : fixed ≤ mwb := by
    have := aTruth_aBool_eq_true hfix_le_av; simp only [decide_eq_true_eq] at this; exact this
  have hsub_eq : aFxSubInt mwb fixed = mwb - fixed :=
    sub_id mwb fixed hm0 hm1 (by omega) (by omega) (by omega) (by omega)
  have hsub_fx : aIsFix (mwb - fixed) = true := isFix_of_bounds _ (by omega) (by omega)
  have hd1_b := fdiv_nonneg_bounds (mwb - fixed) bpp (by omega) hbpp_pos
  have hd1_e : Int.fdiv (mwb - fixed) bpp = (mwb - fixed) / bpp :=
    Int.fdiv_eq_ediv_of_nonneg (mwb - fixed) (by omega)
  have hd1_w : aFxWrap ((mwb - fixed) / bpp) = (mwb - fixed) / bpp := wrap_id _ (by omega) (by omega)
  have hd1_fx : aIsFix ((mwb - fixed) / bpp) = true := isFix_of_bounds _ (by omega) (by omega)
  have hd2_b := fdiv_nonneg_bounds ((mwb - fixed) / bpp) h (by omega) hh_lo
  have hd2_e : Int.fdiv ((mwb - fixed) / bpp) h = ((mwb - fixed) / bpp) / h :=
    Int.fdiv_eq_ediv_of_nonneg _ (by omega)
  have hd2_w : aFxWrap (((mwb - fixed) / bpp) / h) = ((mwb - fixed) / bpp) / h := wrap_id _ (by omega) (by omega)
  have hd2_fx : aIsFix (((mwb - fixed) / bpp) / h) = true := isFix_of_bounds _ (by omega) (by omega)
  dsimp only [fixed, bpp] at hsub_eq hsub_fx hd1_e hd1_w hd1_fx hd2_e hd2_w hd2_fx hbpp_fx hbpp_ne
  simp only [aFxSub, hfm, hfix_fx, Bool.and_self, ite_true, hsub_eq,
             aFxDiv, hsub_fx, hbpp_fx, hbpp_ne, Bool.not_true, Bool.false_eq_true, ite_false,
             hd1_e, hd1_w, hd1_fx, hfh, hh_ne, hd2_e, hd2_w,
             aFxLe, hfw, hd2_fx, aBool_eq_aTrue_iff, decide_eq_true_eq] at hdiv_av
  have hwh_le : w * h ≤ (mwb - fixed) / bpp := mul_le_of_le_ediv hh_lo hdiv_av
  have htot_le : (w * h) * bpp ≤ mwb - fixed := mul_le_of_le_ediv hbpp_pos hwh_le
  have hcomm : bpp * (w * h) = (w * h) * bpp := Int.mul_comm _ _
  dsimp only [fixed, bpp] at htot_le hcomm
  omega

-- ===========================================================================
-- P22: GIF87a/GIF89a Decoder Geometry, LZW Bounds & Interlace Bijection
-- ===========================================================================

private theorem two_pow_coe (k : Nat) : (2 : Int) ^ k = ((2 ^ k : Nat) : Int) := by
  induction k with
  | zero => rfl
  | succ n ih =>
    rw [Int.pow_succ, Nat.pow_succ, ih]
    rfl

private theorem and_pow2_sub1_bounds (x : Int) (k : Nat) (m : Int)
    (hm : m = (2 : Int) ^ k - 1) (hk : k ≤ 32) :
    0 ≤ aFxAndInt x m ∧ aFxAndInt x m ≤ m := by
  unfold aFxAndInt
  have h2k := two_pow_coe k
  have hpow_le : (2 : Nat) ^ k ≤ 2 ^ 32 := Nat.pow_le_pow_right (by decide) hk
  have hpow_pos : 1 ≤ (2 : Nat) ^ k := Nat.one_le_two_pow
  have hmod : aFxModVal = 2305843009213693952 := by decide
  have hm_eq : m = ((2 ^ k : Nat) : Int) - 1 := by omega
  have hem : Int.emod m aFxModVal = m := Int.emod_eq_of_lt (by omega) (by omega)
  rw [hem]
  have hm_nat : m.toNat = 2 ^ k - 1 := by omega
  rw [hm_nat, Nat.and_two_pow_sub_one_eq_mod]
  have hlt : (Int.emod x aFxModVal).toNat % 2 ^ k < 2 ^ k := Nat.mod_lt _ (by omega)
  have hcoe : Int.ofNat ((Int.emod x aFxModVal).toNat % 2 ^ k) =
      (((Int.emod x aFxModVal).toNat % 2 ^ k : Nat) : Int) := rfl
  rw [hcoe, wrap_id _ (by omega) (by omega)]
  omega

private theorem and_pow2_sub1_nonneg (x : Int) (k : Nat) (m d : Int)
    (hx0 : 0 ≤ x) (hx1 : x < 1152921504606846976)
    (hd : d = (2 : Int) ^ k) (hm : m = d - 1) (hk : k ≤ 32) :
    aFxAndInt x m = x % d := by
  unfold aFxAndInt
  have h2k := two_pow_coe k
  have hpow_le : (2 : Nat) ^ k ≤ 2 ^ 32 := Nat.pow_le_pow_right (by decide) hk
  have hpow_pos : 1 ≤ (2 : Nat) ^ k := Nat.one_le_two_pow
  have hmod : aFxModVal = 2305843009213693952 := by decide
  have hd_eq : d = ((2 ^ k : Nat) : Int) := by omega
  have hex : Int.emod x aFxModVal = x := Int.emod_eq_of_lt hx0 (by omega)
  have hem : Int.emod m aFxModVal = m := Int.emod_eq_of_lt (by omega) (by omega)
  rw [hex, hem]
  have hm_nat : m.toNat = 2 ^ k - 1 := by omega
  rw [hm_nat, Nat.and_two_pow_sub_one_eq_mod]
  have hof : Int.ofNat (x.toNat % 2 ^ k) = x % d := by
    have h1 : Int.ofNat (x.toNat % 2 ^ k) = Int.ofNat x.toNat % Int.ofNat (2 ^ k) := rfl
    have h2 : Int.ofNat x.toNat = x := Int.toNat_of_nonneg hx0
    have h3 : Int.ofNat (2 ^ k) = d := hd_eq.symm
    rw [h1, h2, h3]
  rw [hof]
  have hrem0 : 0 ≤ x % d := Int.emod_nonneg x (by omega)
  have hrem1 : x % d < d := Int.emod_lt_of_pos x (by omega)
  exact wrap_id (x % d) (by omega) (by omega)

private theorem gif_min2_eq (a b : Int)
    (ha0 : -1152921504606846976 ≤ a) (ha1 : a < 1152921504606846976)
    (hb0 : -1152921504606846976 ≤ b) (hb1 : b < 1152921504606846976) :
    gif_geom_min2_typed a b = if a < b then a else b := by
  unfold gif_geom_min2_typed
  rw [wrap_id a ha0 ha1, wrap_id b hb0 hb1]
  split <;> rfl

theorem p22_gif_palette_size_bounds (flags : Int) :
    let pn := gif_geom_gif_palette_size_typed flags
    (pn = 0 ∨ pn = 2 ∨ pn = 4 ∨ pn = 8 ∨ pn = 16 ∨ pn = 32 ∨ pn = 64 ∨ pn = 128 ∨ pn = 256) ∧
      0 ≤ pn ∧ pn ≤ 256 ∧ 13 + 3 * pn ≤ 781 := by
  dsimp only []
  unfold gif_geom_gif_palette_size_typed
  split
  · refine ⟨Or.inl rfl, by omega, by omega, by omega⟩
  · have hb := and_pow2_sub1_bounds flags 3 7 (by decide) (by decide)
    generalize hk_eq : aFxAndInt flags 7 = k at hb ⊢
    have hk : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 ∨ k = 5 ∨ k = 6 ∨ k = 7 := by omega
    rcases hk with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide

theorem p22_gif_screen_dims_ok_sound (sw sh mw mh mpx mbytes : Int)
    (hsw0 : -1152921504606846976 ≤ sw) (hsw1 : sw < 1152921504606846976)
    (hsh0 : -1152921504606846976 ≤ sh) (hsh1 : sh < 1152921504606846976)
    (hmw0 : -1152921504606846976 ≤ mw) (hmw1 : mw < 1152921504606846976)
    (hmh0 : -1152921504606846976 ≤ mh) (hmh1 : mh < 1152921504606846976)
    (hmpx0 : -1152921504606846976 ≤ mpx) (hmpx1 : mpx < 1152921504606846976)
    (hmb0 : -1152921504606846976 ≤ mbytes) (hmb1 : mbytes < 1152921504606846976) :
    gif_geom_gif_screen_dims_ok_p_typed sw sh mw mh mpx mbytes = true →
      1 ≤ sw ∧ sw ≤ mw ∧ sw ≤ 65535 ∧
      1 ≤ sh ∧ sh ≤ mh ∧ sh ≤ 65535 ∧
      1 ≤ sw * sh ∧ sw * sh ≤ mpx ∧ sw * sh ≤ 8388608 ∧
      4 ≤ 4 * (sw * sh) ∧ 4 * (sw * sh) ≤ mbytes ∧ 4 * (sw * sh) ≤ 33554432 := by
  intro hok
  unfold gif_geom_gif_screen_dims_ok_p_typed at hok
  rw [gif_min2_eq mw 65535 hmw0 hmw1 (by decide) (by decide),
      gif_min2_eq mh 65535 hmh0 hmh1 (by decide) (by decide),
      gif_min2_eq mpx 8388608 hmpx0 hmpx1 (by decide) (by decide),
      gif_min2_eq mbytes 33554432 hmb0 hmb1 (by decide) (by decide)] at hok
  dsimp only [] at hok
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
  rcases hok with ⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩
  rw [wrap_id sw hsw0 hsw1, wrap_c 1] at h1
  rw [wrap_id sw hsw0 hsw1, wrap_id _ (by split <;> omega) (by split <;> omega)] at h2
  rw [wrap_id sh hsh0 hsh1, wrap_c 1] at h3
  rw [wrap_id sh hsh0 hsh1, wrap_id _ (by split <;> omega) (by split <;> omega)] at h4
  have hsw_le : sw ≤ mw ∧ sw ≤ 65535 := by split at h2 <;> omega
  have hsh_le : sh ≤ mh ∧ sh ≤ 65535 := by split at h4 <;> omega
  have hpx_lo : 1 ≤ sw * sh := by
    have := Int.mul_le_mul (show (1 : Int) ≤ sw by omega) (show (1 : Int) ≤ sh by omega) (by omega) (by omega)
    omega
  have hpx_hi : sw * sh ≤ 65535 * 65535 := mul_le_prod (by omega) hsw_le.2 (by omega) hsh_le.2
  have hmul1 : aFxMulInt sw sh = sw * sh :=
    mul_id sw sh hsw0 hsw1 hsh0 hsh1 (by omega) (by omega)
  rw [hmul1, wrap_id (sw * sh) (by omega) (by omega),
      wrap_id _ (by split <;> omega) (by split <;> omega)] at h5
  have hpx_le : sw * sh ≤ mpx ∧ sw * sh ≤ 8388608 := by split at h5 <;> omega
  have hmul2 : aFxMulInt (sw * sh) 4 = (sw * sh) * 4 :=
    mul_id (sw * sh) 4 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
  rw [hmul1, hmul2, wrap_id ((sw * sh) * 4) (by omega) (by omega),
      wrap_id _ (by split <;> omega) (by split <;> omega)] at h6
  have hb_le : (sw * sh) * 4 ≤ mbytes ∧ (sw * sh) * 4 ≤ 33554432 := by split at h6 <;> omega
  omega

theorem p22_gif_rect_in_screen_sound (sw sh left top fw fh : Int)
    (hsw0 : -1152921504606846976 ≤ sw) (hsw1 : sw < 1152921504606846976)
    (hsh0 : -1152921504606846976 ≤ sh) (hsh1 : sh < 1152921504606846976)
    (hl0 : -1152921504606846976 ≤ left) (hl1 : left < 1152921504606846976)
    (ht0 : -1152921504606846976 ≤ top) (ht1 : top < 1152921504606846976)
    (hfw0 : -1152921504606846976 ≤ fw) (hfw1 : fw < 1152921504606846976)
    (hfh0 : -1152921504606846976 ≤ fh) (hfh1 : fh < 1152921504606846976) :
    gif_geom_gif_rect_in_screen_p_typed sw sh left top fw fh = true →
      1 ≤ sw ∧ sw ≤ 65535 ∧ 1 ≤ sh ∧ sh ≤ 65535 ∧
      0 ≤ left ∧ 1 ≤ fw ∧ left + fw ≤ sw ∧
      0 ≤ top ∧ 1 ≤ fh ∧ top + fh ≤ sh ∧
      1 ≤ fw * fh ∧ fw * fh ≤ sw * sh := by
  intro hok
  unfold gif_geom_gif_rect_in_screen_p_typed at hok
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
  rcases hok with ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩, h8⟩, h9⟩, h10⟩, h11⟩, h12⟩, h13⟩, h14⟩
  rw [wrap_id sw hsw0 hsw1, wrap_c 1] at h1
  rw [wrap_id sw hsw0 hsw1, wrap_c 65535] at h2
  rw [wrap_id sh hsh0 hsh1, wrap_c 1] at h3
  rw [wrap_id sh hsh0 hsh1, wrap_c 65535] at h4
  rw [wrap_id left hl0 hl1, wrap_c 0] at h5
  rw [wrap_id left hl0 hl1, wrap_c 65535] at h6
  rw [wrap_id top ht0 ht1, wrap_c 0] at h7
  rw [wrap_id top ht0 ht1, wrap_c 65535] at h8
  rw [wrap_id fw hfw0 hfw1, wrap_c 1] at h9
  rw [wrap_id fw hfw0 hfw1, wrap_id sw hsw0 hsw1] at h10
  rw [wrap_id fh hfh0 hfh1, wrap_c 1] at h11
  rw [wrap_id fh hfh0 hfh1, wrap_id sh hsh0 hsh1] at h12
  rw [add_id left fw hl0 hl1 hfw0 hfw1 (by omega) (by omega),
      wrap_id (left + fw) (by omega) (by omega), wrap_id sw hsw0 hsw1] at h13
  rw [add_id top fh ht0 ht1 hfh0 hfh1 (by omega) (by omega),
      wrap_id (top + fh) (by omega) (by omega), wrap_id sh hsh0 hsh1] at h14
  have hpx_lo : 1 ≤ fw * fh := by
    have := Int.mul_le_mul (show (1 : Int) ≤ fw by omega) (show (1 : Int) ≤ fh by omega) (by omega) (by omega)
    omega
  have hpx_le : fw * fh ≤ sw * sh := mul_le_prod (by omega) h10 (by omega) h12
  omega

theorem p22_gif_pixel_offset_in_bounds (sw sh left top fw fh x y : Int)
    (hsw0 : -1152921504606846976 ≤ sw) (hsw1 : sw < 1152921504606846976)
    (hsh0 : -1152921504606846976 ≤ sh) (hsh1 : sh < 1152921504606846976)
    (hl0 : -1152921504606846976 ≤ left) (hl1 : left < 1152921504606846976)
    (ht0 : -1152921504606846976 ≤ top) (ht1 : top < 1152921504606846976)
    (hfw0 : -1152921504606846976 ≤ fw) (hfw1 : fw < 1152921504606846976)
    (hfh0 : -1152921504606846976 ≤ fh) (hfh1 : fh < 1152921504606846976)
    (hrect : gif_geom_gif_rect_in_screen_p_typed sw sh left top fw fh = true)
    (hpx : sw * sh ≤ 8388608)
    (hx0 : 0 ≤ x) (hx1 : x < fw) (hy0 : 0 ≤ y) (hy1 : y < fh) :
    let off := gif_geom_gif_pixel_offset_typed sw left top x y
    off = ((top + y) * sw + (left + x)) * 4 ∧
      off % 4 = 0 ∧ 0 ≤ off ∧ off + 4 ≤ 4 * (sw * sh) := by
  have hr := p22_gif_rect_in_screen_sound sw sh left top fw fh hsw0 hsw1 hsh0 hsh1 hl0 hl1 ht0 ht1 hfw0 hfw1 hfh0 hfh1 hrect
  have hrow_lo : 0 ≤ (top + y) * sw := Int.mul_nonneg (by omega) (by omega)
  have hrow_hi : (top + y) * sw ≤ (sh - 1) * sw :=
    Int.mul_le_mul (by omega) (by omega) (by omega) (by omega)
  have hsh_mul : (sh - 1) * sw + sw = sw * sh := by
    have h1 : (sh - 1) * sw = sh * sw - 1 * sw := Int.sub_mul sh 1 sw
    rw [Int.one_mul] at h1
    have h2 : sh * sw = sw * sh := Int.mul_comm sh sw
    omega
  have hlin_lo : 0 ≤ (top + y) * sw + (left + x) := by omega
  have hlin_hi : (top + y) * sw + (left + x) + 1 ≤ sw * sh := by omega
  dsimp only []
  unfold gif_geom_gif_pixel_offset_typed
  rw [add_id top y (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      mul_id (top + y) sw (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id left x (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id ((top + y) * sw) (left + x) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      shl_small_id ((top + y) * sw + (left + x)) 2 4 hlin_lo (by omega) (by decide) (by decide) (by decide) (by decide)]
  omega

theorem p22_gif_tile_clear_in_bounds (sw sh left top fw fh r : Int)
    (hsw0 : -1152921504606846976 ≤ sw) (hsw1 : sw < 1152921504606846976)
    (hsh0 : -1152921504606846976 ≤ sh) (hsh1 : sh < 1152921504606846976)
    (hl0 : -1152921504606846976 ≤ left) (hl1 : left < 1152921504606846976)
    (ht0 : -1152921504606846976 ≤ top) (ht1 : top < 1152921504606846976)
    (hfw0 : -1152921504606846976 ≤ fw) (hfw1 : fw < 1152921504606846976)
    (hfh0 : -1152921504606846976 ≤ fh) (hfh1 : fh < 1152921504606846976)
    (hrect : gif_geom_gif_rect_in_screen_p_typed sw sh left top fw fh = true)
    (hpx : sw * sh ≤ 8388608)
    (hr0 : 0 ≤ r) (hr1 : r < fh) :
    let off := gif_geom_gif_pixel_offset_typed sw left top 0 r
    0 ≤ off ∧ off + 4 * fw ≤ 4 * (sw * sh) ∧
      (fw = sw → left = 0 ∧ gif_geom_gif_pixel_offset_typed sw left top 0 0 + fh * (4 * sw) ≤ 4 * (sw * sh)) := by
  have hrm := p22_gif_rect_in_screen_sound sw sh left top fw fh hsw0 hsw1 hsh0 hsh1 hl0 hl1 ht0 ht1 hfw0 hfw1 hfh0 hfh1 hrect
  have hp := p22_gif_pixel_offset_in_bounds sw sh left top fw fh 0 r hsw0 hsw1 hsh0 hsh1 hl0 hl1 ht0 ht1 hfw0 hfw1 hfh0 hfh1 hrect hpx (by omega) (by omega) hr0 hr1
  have hp0 := p22_gif_pixel_offset_in_bounds sw sh left top fw fh 0 0 hsw0 hsw1 hsh0 hsh1 hl0 hl1 ht0 ht1 hfw0 hfw1 hfh0 hfh1 hrect hpx (by omega) (by omega) (by omega) (by omega)
  dsimp only [] at hp hp0 ⊢
  have hrow_hi : (top + r) * sw ≤ (sh - 1) * sw :=
    Int.mul_le_mul (by omega) (by omega) (by omega) (by omega)
  have hsh_mul : (sh - 1) * sw + sw = sw * sh := by
    have h1 : (sh - 1) * sw = sh * sw - 1 * sw := Int.sub_mul sh 1 sw
    rw [Int.one_mul] at h1
    have h2 : sh * sw = sw * sh := Int.mul_comm sh sw
    omega
  refine ⟨hp.2.2.1, ?_, ?_⟩
  · rw [hp.1]; omega
  · intro hfull
    have hleft0 : left = 0 := by omega
    refine ⟨hleft0, ?_⟩
    rw [hp0.1, hleft0]
    have htop_le : (top + fh) * sw ≤ sh * sw := Int.mul_le_mul (by omega) (by omega) (by omega) (by omega)
    have hdist : (top + fh) * sw = top * sw + fh * sw := Int.add_mul top fh sw
    have hcomm : sh * sw = sw * sh := Int.mul_comm sh sw
    have hassoc : fh * (4 * sw) = 4 * (fh * sw) := by
      rw [Int.mul_comm 4 sw, ← Int.mul_assoc, Int.mul_comm _ 4]
    have hz : ((top + 0) * sw + (0 + 0)) * 4 = 4 * (top * sw) := by
      have h0 : top + 0 = top := Int.add_zero top
      have h1 : (0 : Int) + 0 = 0 := rfl
      rw [h0, h1, Int.add_zero, Int.mul_comm]
    rw [hz, hassoc]
    omega

theorem p22_gif_lzw_params_bounds (m : Int)
    (hm0 : -1152921504606846976 ≤ m) (hm1 : m < 1152921504606846976) :
    gif_geom_gif_lzw_min_bits_ok_p_typed m = true →
      2 ≤ m ∧ m ≤ 8 ∧
      4 ≤ gif_geom_gif_lzw_clear_typed m ∧ gif_geom_gif_lzw_clear_typed m ≤ 256 ∧
      gif_geom_gif_lzw_eoi_typed m = gif_geom_gif_lzw_clear_typed m + 1 ∧
      gif_geom_gif_lzw_clear_typed m + 2 < 4096 ∧
      3 ≤ m + 1 ∧ m + 1 ≤ 9 := by
  intro hok
  have hmb : 2 ≤ m ∧ m ≤ 8 := by
    unfold gif_geom_gif_lzw_min_bits_ok_p_typed at hok
    rw [wrap_id m hm0 hm1, wrap_c 2, wrap_c 8] at hok
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
    omega
  have hcases : m = 2 ∨ m = 3 ∨ m = 4 ∨ m = 5 ∨ m = 6 ∨ m = 7 ∨ m = 8 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide

theorem p22_gif_lzw_width_bounds (width next : Int)
    (hw0 : 3 ≤ width) (hw1 : width ≤ 12) :
    let nw := gif_geom_gif_lzw_next_width_typed width next
    width ≤ nw ∧ nw ≤ 12 ∧ nw ≤ width + 1 ∧ (width = 12 → nw = 12) := by
  dsimp only []
  unfold gif_geom_gif_lzw_next_width_typed
  split
  · next h =>
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    rw [wrap_id width (by omega) (by omega), wrap_c 12] at h
    rw [add_id width 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
    omega
  · omega

private theorem gif_interlace_pass_rows_eq (fh p : Int) (hfh0 : 1 ≤ fh) (hfh1 : fh ≤ 65535)
    (hp : p = 0 ∨ p = 1 ∨ p = 2 ∨ p = 3) :
    gif_geom_gif_interlace_pass_rows_typed fh p =
      if p = 0 then (fh + 7) / 8
      else if p = 1 then (if fh ≤ 4 then 0 else (fh + 3) / 8)
      else if p = 2 then (if fh ≤ 2 then 0 else (fh + 1) / 4)
      else (if fh ≤ 1 then 0 else fh / 2) := by
  unfold gif_geom_gif_interlace_pass_rows_typed
  rcases hp with rfl | rfl | rfl | rfl
  · simp only [wrap_c 0, wrap_id fh (by omega) (by omega), dite_true, ite_true]
    have hgt : ¬ (fh ≤ 0) := by omega
    simp only [hgt, dite_false]
    rw [add_id fh 7 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        shr3_id (fh + 7) (by omega) (by omega)]
  · simp only [wrap_c 1, wrap_c 0, wrap_c 4, wrap_id fh (by omega) (by omega),
               show (1 : Int) ≠ 0 by decide, dite_false, dite_true, ite_false, ite_true]
    by_cases h4 : fh ≤ 4
    · simp only [h4, dite_true, ite_true]
    · simp only [h4, dite_false, ite_false]
      rw [sub_id fh 4 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
          add_id (fh - 4) 7 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
          shr3_id (fh - 4 + 7) (by omega) (by omega)]
      have heq : fh - 4 + 7 = fh + 3 := by omega
      rw [heq]
  · simp only [wrap_c 2, wrap_c 0, wrap_c 1, wrap_id fh (by omega) (by omega),
               show (2 : Int) ≠ 0 by decide, show (2 : Int) ≠ 1 by decide, dite_false, dite_true, ite_false, ite_true]
    by_cases h2 : fh ≤ 2
    · simp only [h2, dite_true, ite_true]
    · simp only [h2, dite_false, ite_false]
      rw [sub_id fh 2 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
          add_id (fh - 2) 3 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
          shr_id (fh - 2 + 3) 2 4 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)]
      have heq : fh - 2 + 3 = fh + 1 := by omega
      rw [heq]
  · simp only [wrap_c 3, wrap_c 0, wrap_c 1, wrap_c 2, wrap_id fh (by omega) (by omega),
               show (3 : Int) ≠ 0 by decide, show (3 : Int) ≠ 1 by decide, show (3 : Int) ≠ 2 by decide,
               dite_false, ite_false]
    by_cases h1 : fh ≤ 1
    · simp only [h1, dite_true, ite_true]
    · simp only [h1, dite_false, ite_false]
      exact shr_id fh 1 2 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)

private theorem gif_interlace_dst_y_eq (p py : Int)
    (hp : p = 0 ∨ p = 1 ∨ p = 2 ∨ p = 3) (hpy0 : 0 ≤ py) (hpy1 : py ≤ 65535) :
    gif_geom_gif_interlace_dst_y_typed p py =
      if p = 0 then py * 8
      else if p = 1 then 4 + py * 8
      else if p = 2 then 2 + py * 4
      else 1 + py * 2 := by
  unfold gif_geom_gif_interlace_dst_y_typed gif_geom_gif_interlace_start_typed gif_geom_gif_interlace_step_typed
  rcases hp with rfl | rfl | rfl | rfl
  · simp only [wrap_c 0, decide_true, Bool.true_or, dite_true, ite_true]
    rw [mul_id py 8 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        add_id 0 (py * 8) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)]
    omega
  · simp only [wrap_c 1, wrap_c 0, show (1 : Int) ≠ 0 by decide, decide_true, Bool.or_true,
               dite_false, dite_true, ite_false, ite_true]
    rw [mul_id py 8 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        add_id 4 (py * 8) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)]
  · simp only [wrap_c 2, wrap_c 0, wrap_c 1, show (2 : Int) ≠ 0 by decide, show (2 : Int) ≠ 1 by decide,
               decide_false, Bool.false_or, Bool.false_eq_true, dite_false, dite_true, ite_false, ite_true]
    rw [mul_id py 4 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        add_id 2 (py * 4) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)]
  · simp only [wrap_c 3, wrap_c 0, wrap_c 1, wrap_c 2, show (3 : Int) ≠ 0 by decide,
               show (3 : Int) ≠ 1 by decide, show (3 : Int) ≠ 2 by decide,
               decide_false, Bool.false_or, Bool.false_eq_true, dite_false, ite_false]
    rw [mul_id py 2 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        add_id 1 (py * 2) (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)]

theorem p22_gif_interlace_row_in_bounds (fh p py : Int)
    (hfh0 : 1 ≤ fh) (hfh1 : fh ≤ 65535)
    (hp0 : 0 ≤ p) (hp1 : p ≤ 3)
    (hpy0 : 0 ≤ py) (hpy1 : py < gif_geom_gif_interlace_pass_rows_typed fh p) :
    0 ≤ gif_geom_gif_interlace_dst_y_typed p py ∧ gif_geom_gif_interlace_dst_y_typed p py < fh := by
  have hp : p = 0 ∨ p = 1 ∨ p = 2 ∨ p = 3 := by omega
  have hrows := gif_interlace_pass_rows_eq fh p hfh0 hfh1 hp
  rw [hrows] at hpy1
  have hpy_le : py ≤ 65535 := by
    rcases hp with rfl | rfl | rfl | rfl
    · simp only [ite_true] at hpy1; omega
    · simp only [show (1 : Int) ≠ 0 by decide, ite_false, ite_true] at hpy1; split at hpy1 <;> omega
    · simp only [show (2 : Int) ≠ 0 by decide, show (2 : Int) ≠ 1 by decide, ite_false, ite_true] at hpy1; split at hpy1 <;> omega
    · simp only [show (3 : Int) ≠ 0 by decide, show (3 : Int) ≠ 1 by decide, show (3 : Int) ≠ 2 by decide, ite_false] at hpy1; split at hpy1 <;> omega
  have hdst := gif_interlace_dst_y_eq p py hp hpy0 hpy_le
  rw [hdst]
  rcases hp with rfl | rfl | rfl | rfl
  · simp only [ite_true] at hpy1 ⊢; omega
  · simp only [show (1 : Int) ≠ 0 by decide, ite_false, ite_true] at hpy1 ⊢; split at hpy1 <;> omega
  · simp only [show (2 : Int) ≠ 0 by decide, show (2 : Int) ≠ 1 by decide, ite_false, ite_true] at hpy1 ⊢; split at hpy1 <;> omega
  · simp only [show (3 : Int) ≠ 0 by decide, show (3 : Int) ≠ 1 by decide, show (3 : Int) ≠ 2 by decide, ite_false] at hpy1 ⊢; split at hpy1 <;> omega

theorem p22_gif_interlace_partition_exact (fh y : Int)
    (hfh0 : 1 ≤ fh) (hfh1 : fh ≤ 65535) (hy0 : 0 ≤ y) (hy1 : y < fh) :
    (gif_geom_gif_interlace_pass_rows_typed fh 0 +
     gif_geom_gif_interlace_pass_rows_typed fh 1 +
     gif_geom_gif_interlace_pass_rows_typed fh 2 +
     gif_geom_gif_interlace_pass_rows_typed fh 3 = fh) ∧
    (∃ p py : Int, 0 ≤ p ∧ p ≤ 3 ∧ 0 ≤ py ∧ py < gif_geom_gif_interlace_pass_rows_typed fh p ∧
      gif_geom_gif_interlace_dst_y_typed p py = y ∧
      ∀ p' py' : Int, 0 ≤ p' → p' ≤ 3 → 0 ≤ py' → py' < gif_geom_gif_interlace_pass_rows_typed fh p' →
        gif_geom_gif_interlace_dst_y_typed p' py' = y → p' = p ∧ py' = py) := by
  have r0 := gif_interlace_pass_rows_eq fh 0 hfh0 hfh1 (Or.inl rfl)
  have r1 := gif_interlace_pass_rows_eq fh 1 hfh0 hfh1 (Or.inr (Or.inl rfl))
  have r2 := gif_interlace_pass_rows_eq fh 2 hfh0 hfh1 (Or.inr (Or.inr (Or.inl rfl)))
  have r3 := gif_interlace_pass_rows_eq fh 3 hfh0 hfh1 (Or.inr (Or.inr (Or.inr rfl)))
  simp only [ite_true, show (1 : Int) ≠ 0 by decide, show (2 : Int) ≠ 0 by decide,
             show (2 : Int) ≠ 1 by decide, show (3 : Int) ≠ 0 by decide,
             show (3 : Int) ≠ 1 by decide, show (3 : Int) ≠ 2 by decide, ite_false] at r0 r1 r2 r3
  refine ⟨?_, ?_⟩
  · rw [r0, r1, r2, r3]
    split <;> split <;> split <;> omega
  · have huniq : ∀ p1 py1 p2 py2 : Int,
        0 ≤ p1 → p1 ≤ 3 → 0 ≤ py1 → py1 < gif_geom_gif_interlace_pass_rows_typed fh p1 →
        0 ≤ p2 → p2 ≤ 3 → 0 ≤ py2 → py2 < gif_geom_gif_interlace_pass_rows_typed fh p2 →
        gif_geom_gif_interlace_dst_y_typed p1 py1 = gif_geom_gif_interlace_dst_y_typed p2 py2 →
        p1 = p2 ∧ py1 = py2 := by
      intro p1 py1 p2 py2 hp1a hp1b hpy1a hpy1b hp2a hp2b hpy2a hpy2b heq
      have hc1 : p1 = 0 ∨ p1 = 1 ∨ p1 = 2 ∨ p1 = 3 := by omega
      have hc2 : p2 = 0 ∨ p2 = 1 ∨ p2 = 2 ∨ p2 = 3 := by omega
      have h1_le : py1 ≤ 65535 := by
        rcases hc1 with rfl | rfl | rfl | rfl
        · rw [r0] at hpy1b; omega
        · rw [r1] at hpy1b; split at hpy1b <;> omega
        · rw [r2] at hpy1b; split at hpy1b <;> omega
        · rw [r3] at hpy1b; split at hpy1b <;> omega
      have h2_le : py2 ≤ 65535 := by
        rcases hc2 with rfl | rfl | rfl | rfl
        · rw [r0] at hpy2b; omega
        · rw [r1] at hpy2b; split at hpy2b <;> omega
        · rw [r2] at hpy2b; split at hpy2b <;> omega
        · rw [r3] at hpy2b; split at hpy2b <;> omega
      rw [gif_interlace_dst_y_eq p1 py1 hc1 hpy1a h1_le,
          gif_interlace_dst_y_eq p2 py2 hc2 hpy2a h2_le] at heq
      rcases hc1 with rfl | rfl | rfl | rfl <;> rcases hc2 with rfl | rfl | rfl | rfl <;>
        simp only [ite_true, show (1 : Int) ≠ 0 by decide, show (2 : Int) ≠ 0 by decide,
                   show (2 : Int) ≠ 1 by decide, show (3 : Int) ≠ 0 by decide,
                   show (3 : Int) ≠ 1 by decide, show (3 : Int) ≠ 2 by decide, ite_false] at heq <;> omega
    by_cases hm0 : y % 8 = 0
    · refine ⟨0, y / 8, by omega, by omega, by omega, ?_, ?_, ?_⟩
      · rw [r0]; omega
      · rw [gif_interlace_dst_y_eq 0 (y / 8) (Or.inl rfl) (by omega) (by omega)]; simp only [ite_true]; omega
      · intro p' py' hp'a hp'b hpy'a hpy'b heq
        have hd0 : gif_geom_gif_interlace_dst_y_typed 0 (y / 8) = y := by
          rw [gif_interlace_dst_y_eq 0 (y / 8) (Or.inl rfl) (by omega) (by omega)]; simp only [ite_true]; omega
        exact huniq p' py' 0 (y / 8) hp'a hp'b hpy'a hpy'b (by omega) (by omega) (by omega) (by rw [r0]; omega) (by omega)
    · by_cases hm4 : y % 8 = 4
      · refine ⟨1, (y - 4) / 8, by omega, by omega, by omega, ?_, ?_, ?_⟩
        · rw [r1]; split <;> omega
        · rw [gif_interlace_dst_y_eq 1 ((y - 4) / 8) (Or.inr (Or.inl rfl)) (by omega) (by omega)]
          simp only [show (1 : Int) ≠ 0 by decide, ite_false, ite_true]; omega
        · intro p' py' hp'a hp'b hpy'a hpy'b heq
          have hd1 : gif_geom_gif_interlace_dst_y_typed 1 ((y - 4) / 8) = y := by
            rw [gif_interlace_dst_y_eq 1 ((y - 4) / 8) (Or.inr (Or.inl rfl)) (by omega) (by omega)]
            simp only [show (1 : Int) ≠ 0 by decide, ite_false, ite_true]; omega
          exact huniq p' py' 1 ((y - 4) / 8) hp'a hp'b hpy'a hpy'b (by omega) (by omega) (by omega)
            (by rw [r1]; split <;> omega) (by omega)
      · by_cases hm2 : y % 4 = 2
        · refine ⟨2, (y - 2) / 4, by omega, by omega, by omega, ?_, ?_, ?_⟩
          · rw [r2]; split <;> omega
          · rw [gif_interlace_dst_y_eq 2 ((y - 2) / 4) (Or.inr (Or.inr (Or.inl rfl))) (by omega) (by omega)]
            simp only [show (2 : Int) ≠ 0 by decide, show (2 : Int) ≠ 1 by decide, ite_false, ite_true]; omega
          · intro p' py' hp'a hp'b hpy'a hpy'b heq
            have hd2 : gif_geom_gif_interlace_dst_y_typed 2 ((y - 2) / 4) = y := by
              rw [gif_interlace_dst_y_eq 2 ((y - 2) / 4) (Or.inr (Or.inr (Or.inl rfl))) (by omega) (by omega)]
              simp only [show (2 : Int) ≠ 0 by decide, show (2 : Int) ≠ 1 by decide, ite_false, ite_true]; omega
            exact huniq p' py' 2 ((y - 2) / 4) hp'a hp'b hpy'a hpy'b (by omega) (by omega) (by omega)
              (by rw [r2]; split <;> omega) (by omega)
        · refine ⟨3, (y - 1) / 2, by omega, by omega, by omega, ?_, ?_, ?_⟩
          · rw [r3]; split <;> omega
          · rw [gif_interlace_dst_y_eq 3 ((y - 1) / 2) (Or.inr (Or.inr (Or.inr rfl))) (by omega) (by omega)]
            simp only [show (3 : Int) ≠ 0 by decide, show (3 : Int) ≠ 1 by decide,
                       show (3 : Int) ≠ 2 by decide, ite_false]; omega
          · intro p' py' hp'a hp'b hpy'a hpy'b heq
            have hd3 : gif_geom_gif_interlace_dst_y_typed 3 ((y - 1) / 2) = y := by
              rw [gif_interlace_dst_y_eq 3 ((y - 1) / 2) (Or.inr (Or.inr (Or.inr rfl))) (by omega) (by omega)]
              simp only [show (3 : Int) ≠ 0 by decide, show (3 : Int) ≠ 1 by decide,
                         show (3 : Int) ≠ 2 by decide, ite_false]; omega
            exact huniq p' py' 3 ((y - 1) / 2) hp'a hp'b hpy'a hpy'b (by omega) (by omega) (by omega)
              (by rw [r3]; split <;> omega) (by omega)

theorem p22_gif_disposal_range (flags : Int) :
    0 ≤ gif_geom_gif_disposal_from_flags_typed flags ∧
      gif_geom_gif_disposal_from_flags_typed flags ≤ 7 := by
  unfold gif_geom_gif_disposal_from_flags_typed
  exact and_pow2_sub1_bounds (aFxShrInt flags 2) 3 7 (by decide) (by decide)

-- ===========================================================================
-- P23: BMP Decoder Geometry, Stride, Bitfield Mask & RLE Bounds
-- ===========================================================================

theorem p23_bmp_abs_height_safe (raw_h : Int)
    (h0 : -1152921504606846976 ≤ raw_h) (h1 : raw_h < 1152921504606846976) :
    bmp_geom_bmp_abs_height_typed (-2147483648) = -1 ∧
    bmp_geom_bmp_abs_height_typed 0 = -1 ∧
    (bmp_geom_bmp_abs_height_typed raw_h > 0 →
      1 ≤ bmp_geom_bmp_abs_height_typed raw_h ∧
      bmp_geom_bmp_abs_height_typed raw_h ≤ 2147483647 ∧
      bmp_geom_bmp_abs_height_typed raw_h = if raw_h < 0 then -raw_h else raw_h) := by
  refine ⟨by decide, by decide, ?_⟩
  intro hpos
  unfold bmp_geom_bmp_abs_height_typed at hpos ⊢
  rw [wrap_id raw_h h0 h1, wrap_c (-2147483647), wrap_c 2147483647, wrap_c 0] at hpos ⊢
  split at hpos
  · omega
  · next hbad =>
    have hbad_f : (decide (raw_h < -2147483647) || decide (raw_h > 2147483647) || decide (raw_h = 0)) = false := by
      cases h : (decide (raw_h < -2147483647) || decide (raw_h > 2147483647) || decide (raw_h = 0))
      · rfl
      · exact False.elim (hbad h)
    simp only [hbad_f, Bool.false_eq_true, dite_false] at hpos ⊢
    simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad
    have hlo : -2147483647 ≤ raw_h := by omega
    have hhi : raw_h ≤ 2147483647 := by omega
    have hnz : raw_h ≠ 0 := by omega
    by_cases hneg : raw_h < 0
    · simp only [hneg, dite_true, ite_true] at hpos ⊢
      rw [sub_id 0 raw_h (by decide) (by decide) h0 h1 (by omega) (by omega)] at hpos ⊢
      exact ⟨by omega, by omega, by omega⟩
    · simp only [hneg, dite_false, ite_false] at hpos ⊢
      exact ⟨by omega, by omega, trivial⟩

theorem p23_bmp_source_row_bijection (h y : Int) (top : Bool)
    (hh0 : 1 ≤ h) (hh1 : h ≤ 65535) (hy0 : 0 ≤ y) (hy1 : y < h) :
    let r := bmp_geom_bmp_source_row_typed h top y
    0 ≤ r ∧ r < h ∧ bmp_geom_bmp_source_row_typed h top r = y := by
  dsimp only []
  unfold bmp_geom_bmp_source_row_typed
  cases top
  · simp only [Bool.false_eq_true, dite_false]
    rw [sub_id h 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        sub_id (h - 1) y (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        sub_id (h - 1) (h - 1 - y) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    omega
  · simp only [dite_true]
    exact ⟨hy0, hy1, trivial⟩

theorem p23_bmp_row_stride_exact (w bits : Int)
    (hw0 : 1 ≤ w) (hw1 : w ≤ 65535)
    (hb : bits = 1 ∨ bits = 4 ∨ bits = 8 ∨ bits = 16 ∨ bits = 24 ∨ bits = 32) :
    let s := bmp_geom_bmp_row_stride_typed w bits
    s = ((bits * w + 31) / 32) * 4 ∧
      s % 4 = 0 ∧ 4 ≤ s ∧ s ≤ 262140 ∧
      (w * bits + 7) / 8 ≤ s ∧ s < (w * bits + 7) / 8 + 4 := by
  dsimp only []
  unfold bmp_geom_bmp_row_stride_typed
  rw [wrap_id w (by omega) (by omega), wrap_c 1, wrap_c 65535,
      wrap_id bits (by omega) (by omega), wrap_c 4, wrap_c 8, wrap_c 16, wrap_c 24, wrap_c 32]
  have hvalid : (decide (w < 1) || decide (w > 65535) ||
      !(decide (bits = 1) || decide (bits = 4) || decide (bits = 8) ||
        decide (bits = 16) || decide (bits = 24) || decide (bits = 32))) = false := by
    rcases hb with rfl | rfl | rfl | rfl | rfl | rfl <;> simp [show ¬(w < 1) by omega, show ¬(w > 65535) by omega]
  simp only [hvalid, Bool.false_eq_true, dite_false]
  have hbw_lo : 1 ≤ bits * w := by rcases hb with rfl | rfl | rfl | rfl | rfl | rfl <;> omega
  have hbw_hi : bits * w ≤ 32 * 65535 := by rcases hb with rfl | rfl | rfl | rfl | rfl | rfl <;> omega
  rw [mul_id bits w (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id (bits * w) 31 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      shr_id (bits * w + 31) 5 32 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide),
      shl_small_id ((bits * w + 31) / 32) 2 4 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)]
  have hcomm : w * bits = bits * w := Int.mul_comm w bits
  omega

private theorem bmp_row_stride_aval_eq (w bits : Int)
    (hw0 : -1152921504606846976 ≤ w) (hw1 : w < 1152921504606846976)
    (hb0 : -1152921504606846976 ≤ bits) (hb1 : bits < 1152921504606846976) :
    bmp_geom_bmp_row_stride (AVal.int w) (AVal.int bits) = AVal.int (bmp_geom_bmp_row_stride_typed w bits) := by
  unfold bmp_geom_bmp_row_stride bmp_geom_bmp_row_stride_typed
  have hgw := in61_of_bounds w hw0 hw1
  have hgb := in61_of_bounds bits hb0 hb1
  have hfw := isFix_of_bounds w hw0 hw1
  have hfb := isFix_of_bounds bits hb0 hb1
  simp only [aGuard, hgw, hgb, ite_true]
  by_cases hbad : w < 1 ∨ w > 65535 ∨ ¬(bits = 1 ∨ bits = 4 ∨ bits = 8 ∨ bits = 16 ∨ bits = 24 ∨ bits = 32)
  · have htr : (decide (aFxWrap w < aFxWrap 1) || decide (aFxWrap w > aFxWrap 65535) ||
        !(decide (aFxWrap bits = aFxWrap 1) || decide (aFxWrap bits = aFxWrap 4) ||
          decide (aFxWrap bits = aFxWrap 8) || decide (aFxWrap bits = aFxWrap 16) ||
          decide (aFxWrap bits = aFxWrap 24) || decide (aFxWrap bits = aFxWrap 32))) = true := by
      rw [wrap_id w hw0 hw1, wrap_id bits hb0 hb1, wrap_c 1, wrap_c 65535, wrap_c 4, wrap_c 8, wrap_c 16, wrap_c 24, wrap_c 32]
      rcases hbad with h1 | h2 | h3
      · simp [h1]
      · simp [h2]
      · have : bits ≠ 1 ∧ bits ≠ 4 ∧ bits ≠ 8 ∧ bits ≠ 16 ∧ bits ≠ 24 ∧ bits ≠ 32 := by omega
        simp [this.1, this.2.1, this.2.2.1, this.2.2.2.1, this.2.2.2.2.1, this.2.2.2.2.2]
    simp only [htr, dite_true]
    have hav : (let __xal_or := aFxLt (AVal.int w) (AVal.int 1)
                if aTruth __xal_or then __xal_or
                else let __xal_or := aFxGt (AVal.int w) (AVal.int 65535)
                if aTruth __xal_or then __xal_or
                else aNot (let __xal_or := aFxEq (AVal.int bits) (AVal.int 1)
                           if aTruth __xal_or then __xal_or
                           else let __xal_or := aFxEq (AVal.int bits) (AVal.int 4)
                           if aTruth __xal_or then __xal_or
                           else let __xal_or := aFxEq (AVal.int bits) (AVal.int 8)
                           if aTruth __xal_or then __xal_or
                           else let __xal_or := aFxEq (AVal.int bits) (AVal.int 16)
                           if aTruth __xal_or then __xal_or
                           else let __xal_or := aFxEq (AVal.int bits) (AVal.int 24)
                           if aTruth __xal_or then __xal_or
                           else aFxEq (AVal.int bits) (AVal.int 32))) = aTrue := by
      simp only [aFxLt, aFxGt, aFxEq, hfw, hfb, isFix_c 1, isFix_c 65535, isFix_c 4, isFix_c 8,
                 isFix_c 16, isFix_c 24, isFix_c 32, Bool.and_self, ite_true]
      rcases hbad with h1 | h2 | h3
      · simp [h1, aBool, aTruth, aTrue]
      · by_cases h1 : w < 1 <;> simp [h1, h2, aBool, aTruth, aTrue]
      · have hne : bits ≠ 1 ∧ bits ≠ 4 ∧ bits ≠ 8 ∧ bits ≠ 16 ∧ bits ≠ 24 ∧ bits ≠ 32 := by omega
        by_cases h1 : w < 1 <;> by_cases h2 : w > 65535 <;>
          simp [h1, h2, hne.1, hne.2.1, hne.2.2.1, hne.2.2.2.1, hne.2.2.2.2.1, hne.2.2.2.2.2, aBool, aTruth, aTrue, aNot]
    dsimp only [] at hav ⊢
    rw [hav]
    simp only [aTruth, aTrue, ite_true]
    exact ret61_of_bounds (-1) (by decide) (by decide)
  · have hok_w : 1 ≤ w ∧ w ≤ 65535 := by omega
    have hok_b : bits = 1 ∨ bits = 4 ∨ bits = 8 ∨ bits = 16 ∨ bits = 24 ∨ bits = 32 := by
      by_cases b1 : bits = 1; · exact Or.inl b1
      by_cases b4 : bits = 4; · exact Or.inr (Or.inl b4)
      by_cases b8 : bits = 8; · exact Or.inr (Or.inr (Or.inl b8))
      by_cases b16 : bits = 16; · exact Or.inr (Or.inr (Or.inr (Or.inl b16)))
      by_cases b24 : bits = 24; · exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inl b24))))
      by_cases b32 : bits = 32; · exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inr b32))))
      exact False.elim (hbad (Or.inr (Or.inr (by omega))))
    have hfl : (decide (aFxWrap w < aFxWrap 1) || decide (aFxWrap w > aFxWrap 65535) ||
        !(decide (aFxWrap bits = aFxWrap 1) || decide (aFxWrap bits = aFxWrap 4) ||
          decide (aFxWrap bits = aFxWrap 8) || decide (aFxWrap bits = aFxWrap 16) ||
          decide (aFxWrap bits = aFxWrap 24) || decide (aFxWrap bits = aFxWrap 32))) = false := by
      rw [wrap_id w hw0 hw1, wrap_id bits hb0 hb1, wrap_c 1, wrap_c 65535, wrap_c 4, wrap_c 8, wrap_c 16, wrap_c 24, wrap_c 32]
      rcases hok_b with rfl | rfl | rfl | rfl | rfl | rfl <;> simp [show ¬(w < 1) by omega, show ¬(w > 65535) by omega]
    simp only [hfl, Bool.false_eq_true, dite_false]
    have hav : (let __xal_or := aFxLt (AVal.int w) (AVal.int 1)
                if aTruth __xal_or then __xal_or
                else let __xal_or := aFxGt (AVal.int w) (AVal.int 65535)
                if aTruth __xal_or then __xal_or
                else aNot (let __xal_or := aFxEq (AVal.int bits) (AVal.int 1)
                           if aTruth __xal_or then __xal_or
                           else let __xal_or := aFxEq (AVal.int bits) (AVal.int 4)
                           if aTruth __xal_or then __xal_or
                           else let __xal_or := aFxEq (AVal.int bits) (AVal.int 8)
                           if aTruth __xal_or then __xal_or
                           else let __xal_or := aFxEq (AVal.int bits) (AVal.int 16)
                           if aTruth __xal_or then __xal_or
                           else let __xal_or := aFxEq (AVal.int bits) (AVal.int 24)
                           if aTruth __xal_or then __xal_or
                           else aFxEq (AVal.int bits) (AVal.int 32))) = AVal.nil := by
      simp only [aFxLt, aFxGt, aFxEq, hfw, hfb, isFix_c 1, isFix_c 65535, isFix_c 4, isFix_c 8,
                 isFix_c 16, isFix_c 24, isFix_c 32, Bool.and_self, ite_true,
                 show ¬(w < 1) by omega, show ¬(w > 65535) by omega, decide_false, aBool, aTruth, ite_false]
      rcases hok_b with rfl | rfl | rfl | rfl | rfl | rfl <;> decide
    dsimp only [] at hav ⊢
    rw [hav]
    simp only [aTruth, Bool.false_eq_true, ite_false]
    have hbw_lo : 1 ≤ bits * w := by rcases hok_b with rfl | rfl | rfl | rfl | rfl | rfl <;> omega
    have hbw_hi : bits * w ≤ 32 * 65535 := by rcases hok_b with rfl | rfl | rfl | rfl | rfl | rfl <;> omega
    have hm := mul_id bits w hb0 hb1 hw0 hw1 (by omega) (by omega)
    have ha := add_id (bits * w) 31 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
    have hsr := shr_id (bits * w + 31) 5 32 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)
    have hsl := shl_small_id ((bits * w + 31) / 32) 2 4 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)
    simp only [aFxMul, aFxAdd, aFxShr, aFxShl, hfb, hfw, isFix_c 31, isFix_c 5, isFix_c 2, Bool.and_self, ite_true,
               hm, isFix_of_bounds (bits * w) (by omega) (by omega), ha,
               isFix_of_bounds (bits * w + 31) (by omega) (by omega), hsr,
               isFix_of_bounds ((bits * w + 31) / 32) (by omega) (by omega), hsl]
    exact ret61_of_bounds _ (by omega) (by omega)

theorem p23_bmp_pixel_span_in_bounds (off stop end_v w h bits : Int)
    (ho0 : -1152921504606846976 ≤ off) (ho1 : off < 1152921504606846976)
    (hs0 : -1152921504606846976 ≤ stop) (hs1 : stop < 1152921504606846976)
    (he0 : -1152921504606846976 ≤ end_v) (he1 : end_v < 1152921504606846976)
    (hw0 : -1152921504606846976 ≤ w) (hw1 : w < 1152921504606846976)
    (hh0 : -1152921504606846976 ≤ h) (hh1 : h < 1152921504606846976)
    (hb0 : -1152921504606846976 ≤ bits) (hb1 : bits < 1152921504606846976) :
    bmp_geom_bmp_pixel_span_ok_p (AVal.int off) (AVal.int stop) (AVal.int end_v)
      (AVal.int w) (AVal.int h) (AVal.int bits) = aTrue →
      0 ≤ off ∧ 1 ≤ h ∧ h ≤ 65535 ∧
      4 ≤ bmp_geom_bmp_row_stride_typed w bits ∧
      off + bmp_geom_bmp_row_stride_typed w bits * h ≤ stop ∧ stop ≤ end_v := by
  intro hok
  unfold bmp_geom_bmp_pixel_span_ok_p at hok
  have hgo := in61_of_bounds off ho0 ho1
  have hgs := in61_of_bounds stop hs0 hs1
  have hge := in61_of_bounds end_v he0 he1
  have hgw := in61_of_bounds w hw0 hw1
  have hgh := in61_of_bounds h hh0 hh1
  have hgb := in61_of_bounds bits hb0 hb1
  have hfo := isFix_of_bounds off ho0 ho1
  have hfs := isFix_of_bounds stop hs0 hs1
  have hfe := isFix_of_bounds end_v he0 he1
  have hfh := isFix_of_bounds h hh0 hh1
  simp only [aGuard, hgo, hgs, hge, hgw, hgh, hgb, ite_true, bmp_row_stride_aval_eq w bits hw0 hw1 hb0 hb1] at hok
  have ⟨h1, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h2, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h3, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h4, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h5, hok⟩ := ite_nil_eq_aTrue hok
  have ⟨h6, h7⟩ := ite_nil_eq_aTrue hok
  simp only [aFxGe, aFxLe, hfo, hfs, hfe, hfh, isFix_c 0, isFix_c 1, isFix_c 65535, Bool.and_self, ite_true] at h1 h2 h3 h4 h5
  have hoff_lo : 0 ≤ off := by have := aTruth_aBool_eq_true h1; simp only [decide_eq_true_eq] at this; omega
  have hoff_le : off ≤ stop := by have := aTruth_aBool_eq_true h2; simp only [decide_eq_true_eq] at this; omega
  have hstop_le : stop ≤ end_v := by have := aTruth_aBool_eq_true h3; simp only [decide_eq_true_eq] at this; omega
  have hh_lo : 1 ≤ h := by have := aTruth_aBool_eq_true h4; simp only [decide_eq_true_eq] at this; omega
  have hh_hi : h ≤ 65535 := by have := aTruth_aBool_eq_true h5; simp only [decide_eq_true_eq] at this; omega
  generalize hst_eq : bmp_geom_bmp_row_stride_typed w bits = stride at h6 h7 ⊢
  have hst_bounds : -1 ≤ stride ∧ stride ≤ 262140 := by
    rw [← hst_eq]
    by_cases hvalid : 1 ≤ w ∧ w ≤ 65535 ∧ (bits = 1 ∨ bits = 4 ∨ bits = 8 ∨ bits = 16 ∨ bits = 24 ∨ bits = 32)
    · have hs := p23_bmp_row_stride_exact w bits hvalid.1 hvalid.2.1 hvalid.2.2
      dsimp only [] at hs; omega
    · have hneg : bmp_geom_bmp_row_stride_typed w bits = -1 := by
        unfold bmp_geom_bmp_row_stride_typed
        rw [wrap_id w hw0 hw1, wrap_id bits hb0 hb1, wrap_c 1, wrap_c 65535, wrap_c 4, wrap_c 8, wrap_c 16, wrap_c 24, wrap_c 32]
        have ht : (decide (w < 1) || decide (w > 65535) ||
            !(decide (bits = 1) || decide (bits = 4) || decide (bits = 8) ||
              decide (bits = 16) || decide (bits = 24) || decide (bits = 32))) = true := by
          by_cases a : w < 1; · simp [a]
          by_cases b : w > 65535; · simp [a, b]
          have hne : ¬(bits = 1 ∨ bits = 4 ∨ bits = 8 ∨ bits = 16 ∨ bits = 24 ∨ bits = 32) := fun hb =>
            hvalid ⟨by omega, by omega, hb⟩
          have b1 : bits ≠ 1 := fun h => hne (Or.inl h)
          have b4 : bits ≠ 4 := fun h => hne (Or.inr (Or.inl h))
          have b8 : bits ≠ 8 := fun h => hne (Or.inr (Or.inr (Or.inl h)))
          have b16 : bits ≠ 16 := fun h => hne (Or.inr (Or.inr (Or.inr (Or.inl h))))
          have b24 : bits ≠ 24 := fun h => hne (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl h)))))
          have b32 : bits ≠ 32 := fun h => hne (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr h)))))
          simp [a, b, b1, b4, b8, b16, b24, b32]
        simp only [ht, dite_true]
      omega
  have hfst : aIsFix stride = true := isFix_of_bounds stride (by omega) (by omega)
  simp only [aFxGe, hfst, isFix_c 4, Bool.and_self, ite_true] at h6
  have hst_lo : 4 ≤ stride := by have := aTruth_aBool_eq_true h6; simp only [decide_eq_true_eq] at this; omega
  have hdiff_eq : aFxSubInt stop off = stop - off :=
    sub_id stop off hs0 hs1 ho0 ho1 (by omega) (by omega)
  have hdiff_fx : aIsFix (stop - off) = true := isFix_of_bounds (stop - off) (by omega) (by omega)
  have hh_ne : (h == 0) = false := by
    cases h0 : (h == 0)
    · rfl
    · have : h = 0 := eq_of_beq h0; omega
  have hfd_b := fdiv_nonneg_bounds (stop - off) h (by omega) hh_lo
  have hfd_e : Int.fdiv (stop - off) h = (stop - off) / h := Int.fdiv_eq_ediv_of_nonneg (stop - off) (by omega)
  have hfd_w : aFxWrap ((stop - off) / h) = (stop - off) / h := wrap_id _ (by omega) (by omega)
  have hfd_fx : aIsFix ((stop - off) / h) = true := isFix_of_bounds _ (by omega) (by omega)
  simp only [aFxSub, hfs, hfo, Bool.and_self, ite_true, hdiff_eq,
             aFxDiv, hdiff_fx, hfh, hh_ne, Bool.not_true, Bool.false_eq_true, ite_false,
             hfd_e, hfd_w, aFxLe, hfst, hfd_fx, aBool_eq_aTrue_iff, decide_eq_true_eq] at h7
  have hmul_le : stride * h ≤ stop - off := mul_le_of_le_ediv hh_lo h7
  omega

theorem p23_bmp_dib_and_supported_valid (dib bits codec : Int) (top : Bool)
    (hd0 : -1152921504606846976 ≤ dib) (hd1 : dib < 1152921504606846976)
    (hb0 : -1152921504606846976 ≤ bits) (hb1 : bits < 1152921504606846976)
    (hc0 : -1152921504606846976 ≤ codec) (hc1 : codec < 1152921504606846976) :
    (bmp_geom_bmp_dib_size_ok_p_typed dib = true ↔
      (dib = 12 ∨ dib = 40 ∨ dib = 52 ∨ dib = 56 ∨ dib = 108 ∨ dib = 124)) ∧
    (bmp_geom_bmp_supported_p_typed bits codec top = true →
      (bits = 1 ∨ bits = 4 ∨ bits = 8 ∨ bits = 16 ∨ bits = 24 ∨ bits = 32) ∧
      ((codec = 1 ∨ codec = 2) → top = false)) := by
  refine ⟨?_, ?_⟩
  · unfold bmp_geom_bmp_dib_size_ok_p_typed
    rw [wrap_id dib hd0 hd1, wrap_c 12, wrap_c 40, wrap_c 52, wrap_c 56, wrap_c 108, wrap_c 124]
    simp only [Bool.or_eq_true, decide_eq_true_eq]
    omega
  · intro hsup
    unfold bmp_geom_bmp_supported_p_typed at hsup
    rw [wrap_id bits hb0 hb1, wrap_id codec hc0 hc1, wrap_c 0, wrap_c 1, wrap_c 2, wrap_c 3,
        wrap_c 4, wrap_c 6, wrap_c 8, wrap_c 16, wrap_c 24, wrap_c 32] at hsup
    by_cases c0 : codec = 0
    · simp only [c0, dite_true, Bool.or_eq_true, decide_eq_true_eq] at hsup
      omega
    · simp only [c0, dite_false] at hsup
      by_cases c1 : codec = 1
      · simp only [c1, dite_true, Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq] at hsup
        exact ⟨Or.inr (Or.inr (Or.inl hsup.2)), fun _ => hsup.1⟩
      · simp only [c1, dite_false] at hsup
        by_cases c2 : codec = 2
        · simp only [c2, dite_true, Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq] at hsup
          exact ⟨Or.inr (Or.inl hsup.2), fun _ => hsup.1⟩
        · simp only [c2, dite_false] at hsup
          by_cases c36 : (decide (codec = 3) || decide (codec = 6)) = true
          · simp only [c36, dite_true, Bool.or_eq_true, decide_eq_true_eq] at hsup
            refine ⟨by rcases hsup with h | h <;> omega, fun h => by simp only [Bool.or_eq_true, decide_eq_true_eq] at c36; omega⟩
          · simp only [c36, dite_false] at hsup
            exact False.elim (Bool.false_ne_true hsup)

private theorem and_nonneg_eq (a b : Int)
    (ha0 : 0 ≤ a) (ha1 : a < 1152921504606846976)
    (hb0 : 0 ≤ b) (hb1 : b < 1152921504606846976) :
    aFxAndInt a b = ((a.toNat &&& b.toNat : Nat) : Int) := by
  unfold aFxAndInt
  have hma : Int.emod a aFxModVal = a := Int.emod_eq_of_lt ha0 (by simp only [aFxModVal]; omega)
  have hmb : Int.emod b aFxModVal = b := Int.emod_eq_of_lt hb0 (by simp only [aFxModVal]; omega)
  rw [hma, hmb]
  have hle : (a.toNat &&& b.toNat) ≤ a.toNat := Nat.and_le_left
  have hcoe : Int.ofNat (a.toNat &&& b.toNat) = ((a.toNat &&& b.toNat : Nat) : Int) := rfl
  rw [hcoe]
  exact wrap_id ((a.toNat &&& b.toNat : Nat) : Int) (by omega) (by omega)

private theorem or_u32_eq (a b : Int)
    (ha0 : 0 ≤ a) (ha1 : a < 4294967296)
    (hb0 : 0 ≤ b) (hb1 : b < 4294967296) :
    aFxOrInt a b = ((a.toNat ||| b.toNat : Nat) : Int) ∧
    (a.toNat ||| b.toNat) < 4294967296 := by
  have hlt : (a.toNat ||| b.toNat) < 2 ^ 32 := Nat.or_lt_two_pow (by omega) (by omega)
  have hlt' : (a.toNat ||| b.toNat) < 4294967296 := by omega
  refine ⟨?_, hlt'⟩
  unfold aFxOrInt
  have hma : Int.emod a aFxModVal = a := Int.emod_eq_of_lt ha0 (by simp only [aFxModVal]; omega)
  have hmb : Int.emod b aFxModVal = b := Int.emod_eq_of_lt hb0 (by simp only [aFxModVal]; omega)
  rw [hma, hmb]
  have hcoe : Int.ofNat (a.toNat ||| b.toNat) = ((a.toNat ||| b.toNat : Nat) : Int) := rfl
  rw [hcoe]
  exact wrap_id ((a.toNat ||| b.toNat : Nat) : Int) (by omega) (by omega)

private theorem ctz_step_exact (mask n x : Int) (k : Nat) (ki m d d2 : Int)
    (hm0 : 1 ≤ mask) (hm1 : mask < 4294967296)
    (hn0 : 0 ≤ n) (hnk : n + ki ≤ 31) (hki : (k : Int) = ki) (hk1 : 1 ≤ k) (hk8 : k ≤ 8)
    (hd : d = (2 : Int) ^ k) (hmd : m = d - 1) (hd2 : d2 = d * d) (hdpos : 2 ≤ d)
    (hx_eq : x = mask / ((2 : Int) ^ n.toNat))
    (hmod : mask % ((2 : Int) ^ n.toNat) = 0)
    (hx_lo : 1 ≤ x) (hx_hi : x ≤ mask) (hx_nz : x % d2 ≠ 0) :
    let cond := aFxWrap (aFxAndInt x m) = 0
    let n' := if _h : cond then aFxAddInt n ki else n
    let x' := if _h : cond then aFxShrInt x ki else x
    0 ≤ n' ∧ n' ≤ n + ki ∧
    x' = mask / ((2 : Int) ^ n'.toNat) ∧
    mask % ((2 : Int) ^ n'.toNat) = 0 ∧
    1 ≤ x' ∧ x' ≤ mask ∧ x' % d ≠ 0 := by
  dsimp only []
  have hand : aFxAndInt x m = x % d :=
    and_pow2_sub1_nonneg x k m d (by omega) (by omega) hd hmd (by omega)
  have hwrap : aFxWrap (aFxAndInt x m) = x % d := by
    rw [hand]
    have h1 : 0 ≤ x % d := Int.emod_nonneg x (by omega)
    have h2 : x % d < d := Int.emod_lt_of_pos x (by omega)
    have h3 : d ≤ 256 := by
      have : (2 : Nat) ^ k ≤ 2 ^ 8 := Nat.pow_le_pow_right (by decide) hk8
      have hcoe := two_pow_coe k
      omega
    exact wrap_id (x % d) (by omega) (by omega)
  by_cases hc : x % d = 0
  · have hct : aFxWrap (aFxAndInt x m) = 0 := by rw [hwrap]; exact hc
    simp only [hct, dite_true]
    have hadd : aFxAddInt n ki = n + ki :=
      add_id n ki (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    have hshr : aFxShrInt x ki = x / d :=
      shr_id x ki d (by omega) (by omega) (by omega) (by omega) (by rw [← hki]; simpa using hd.symm) (by omega)
    rw [hadd, hshr]
    have hpow_pos : 1 ≤ (2 : Int) ^ n.toNat := by
      have h1 : (1 : Nat) ≤ 2 ^ n.toNat := Nat.one_le_two_pow
      have h2 := two_pow_coe n.toNat
      omega
    have htoNat : (n + ki).toNat = n.toNat + k := by omega
    have hpow_add : (2 : Int) ^ (n + ki).toNat = ((2 : Int) ^ n.toNat) * d := by
      rw [htoNat, Int.pow_add, ← hd]
    have hmul_x : ((2 : Int) ^ n.toNat) * x = mask := by
      have hdm := Int.mul_ediv_add_emod mask ((2 : Int) ^ n.toNat)
      rw [← hx_eq, hmod, Int.add_zero] at hdm
      exact hdm
    have hmul_q : d * (x / d) = x := by
      have hdm := Int.mul_ediv_add_emod x d
      rw [hc, Int.add_zero] at hdm
      exact hdm
    have hmul_all : (((2 : Int) ^ n.toNat) * d) * (x / d) = mask := by
      rw [Int.mul_assoc, hmul_q, hmul_x]
    have hdiv_all : mask / (((2 : Int) ^ n.toNat) * d) = x / d := by
      rw [← hmul_all]
      exact Int.mul_ediv_cancel_left (x / d) (by have := Int.mul_pos (by omega : (0 : Int) < (2 : Int) ^ n.toNat) (by omega : (0 : Int) < d); omega)
    have hmod_all : mask % (((2 : Int) ^ n.toNat) * d) = 0 := by
      rw [← hmul_all]
      exact Int.mul_emod_right (((2 : Int) ^ n.toNat) * d) (x / d)
    have hq_lo : 1 ≤ x / d := by
      have hdx : d ≤ x := by
        by_cases hlt : x < d
        · have hm' : x % d = x := Int.emod_eq_of_lt (by omega) hlt
          omega
        · omega
      have hqp : 0 < x / d := Int.ediv_pos_of_pos_of_dvd (by omega) (by omega) (Int.dvd_of_emod_eq_zero hc)
      omega
    have hq_hi : x / d ≤ mask := by
      have := Int.ediv_le_self d (by omega : 0 ≤ x)
      omega
    have hq_nz : (x / d) % d ≠ 0 := by
      intro hz
      have hdm := Int.mul_ediv_add_emod (x / d) d
      rw [hz, Int.add_zero] at hdm
      have hx_d2 : d2 * ((x / d) / d) = x := by
        rw [hd2, Int.mul_assoc, hdm, hmul_q]
      have hmz : x % d2 = 0 := by
        rw [← hx_d2]
        exact Int.mul_emod_right d2 ((x / d) / d)
      exact hx_nz hmz
    rw [hpow_add]
    exact ⟨by omega, by omega, hdiv_all.symm, hmod_all, hq_lo, hq_hi, hq_nz⟩
  · have hcf : ¬ (aFxWrap (aFxAndInt x m) = 0) := by rw [hwrap]; exact hc
    simp only [hcf, dite_false]
    exact ⟨hn0, by omega, hx_eq, hmod, hx_lo, hx_hi, hc⟩

theorem p23_bmp_ctz32_bounds (mask : Int)
    (hm0 : 1 ≤ mask) (hm1 : mask < 4294967296) :
    let sh := bmp_geom_bmp_ctz32_typed mask
    0 ≤ sh ∧ sh ≤ 31 ∧ (mask < 65536 → sh ≤ 15) ∧
    mask % ((2 : Int) ^ sh.toNat) = 0 ∧
    (mask / ((2 : Int) ^ sh.toNat)) % 2 = 1 := by
  dsimp only []
  unfold bmp_geom_bmp_ctz32_typed
  rw [wrap_id mask (by omega) (by omega), wrap_c 0]
  have hpos : ¬ (mask ≤ 0) := by omega
  simp only [hpos, dite_false]
  rw [and_pow2_sub1_nonneg mask 16 65535 65536 (by omega) (by omega) (by decide) (by decide) (by decide),
      wrap_id (mask % 65536) (by omega) (by omega)]
  let n0 : Int := if _h : mask % 65536 = 0 then 16 else 0
  let x0 : Int := aFxShrInt mask n0
  let n1 : Int := if _h : aFxWrap (aFxAndInt x0 255) = 0 then aFxAddInt n0 8 else n0
  let x1 : Int := if _h : aFxWrap (aFxAndInt x0 255) = 0 then aFxShrInt x0 8 else x0
  let n2 : Int := if _h : aFxWrap (aFxAndInt x1 15) = 0 then aFxAddInt n1 4 else n1
  let x2 : Int := if _h : aFxWrap (aFxAndInt x1 15) = 0 then aFxShrInt x1 4 else x1
  let n3 : Int := if _h : aFxWrap (aFxAndInt x2 3) = 0 then aFxAddInt n2 2 else n2
  let x3 : Int := if _h : aFxWrap (aFxAndInt x2 3) = 0 then aFxShrInt x2 2 else x2
  let n4 : Int := if _h : aFxWrap (aFxAndInt x3 1) = 0 then aFxAddInt n3 1 else n3
  have h0 : 0 ≤ n0 ∧ n0 ≤ 16 ∧ (mask < 65536 → n0 = 0) ∧
      x0 = mask / ((2 : Int) ^ n0.toNat) ∧ mask % ((2 : Int) ^ n0.toNat) = 0 ∧
      1 ≤ x0 ∧ x0 ≤ mask ∧ x0 % 65536 ≠ 0 := by
    dsimp only [x0, n0]
    by_cases h16 : mask % 65536 = 0
    · simp only [h16, dite_true]
      have hshr : aFxShrInt mask 16 = mask / 65536 :=
        shr_id mask 16 65536 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)
      have hpow : ((2 : Int) ^ (16 : Int).toNat) = 65536 := by decide
      rw [hshr, hpow]
      have hq_lo : 1 ≤ mask / 65536 := by omega
      have hq_hi : mask / 65536 < 65536 := by omega
      have hq_mod : (mask / 65536) % 65536 = mask / 65536 := Int.emod_eq_of_lt (by omega) hq_hi
      refine ⟨by omega, by omega, fun hlt => ?_, rfl, h16, hq_lo, by omega, by omega⟩
      have hmod : Int.emod mask 65536 = mask := Int.emod_eq_of_lt (by omega) hlt
      have he : Int.emod mask 65536 = mask % 65536 := rfl
      omega
    · simp only [h16, dite_false]
      have hshr : aFxShrInt mask 0 = mask / 1 :=
        shr_id mask 0 1 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)
      have hpow : ((2 : Int) ^ (0 : Int).toNat) = 1 := by decide
      rw [hshr, hpow]
      refine ⟨by omega, by omega, fun _ => trivial, rfl, by omega, by omega, by omega, ?_⟩
      simpa using h16
  have h1 := ctz_step_exact mask n0 x0 8 8 255 256 65536 hm0 hm1 h0.1 (by omega) rfl (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) h0.2.2.2.1 h0.2.2.2.2.1 h0.2.2.2.2.2.1 h0.2.2.2.2.2.2.1 h0.2.2.2.2.2.2.2
  dsimp only [] at h1
  have h2 := ctz_step_exact mask n1 x1 4 4 15 16 256 hm0 hm1 h1.1 (by omega) rfl (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) h1.2.2.1 h1.2.2.2.1 h1.2.2.2.2.1 h1.2.2.2.2.2.1 h1.2.2.2.2.2.2
  dsimp only [] at h2
  have h3 := ctz_step_exact mask n2 x2 2 2 3 4 16 hm0 hm1 h2.1 (by omega) rfl (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) h2.2.2.1 h2.2.2.2.1 h2.2.2.2.2.1 h2.2.2.2.2.2.1 h2.2.2.2.2.2.2
  dsimp only [] at h3
  have h4 := ctz_step_exact mask n3 x3 1 1 1 2 4 hm0 hm1 h3.1 (by omega) rfl (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) h3.2.2.1 h3.2.2.2.1 h3.2.2.2.2.1 h3.2.2.2.2.2.1 h3.2.2.2.2.2.2
  dsimp only [] at h4
  change 0 ≤ n4 ∧ n4 ≤ 31 ∧ (mask < 65536 → n4 ≤ 15) ∧
    mask % ((2 : Int) ^ n4.toNat) = 0 ∧ (mask / ((2 : Int) ^ n4.toNat)) % 2 = 1
  have hodd : (mask / ((2 : Int) ^ n4.toNat)) % 2 = 1 := by
    have hnz : (mask / ((2 : Int) ^ n4.toNat)) % 2 ≠ 0 := by
      have h4eq : (if _h : aFxWrap (aFxAndInt x3 1) = 0 then aFxShrInt x3 1 else x3) = mask / ((2 : Int) ^ n4.toNat) := h4.2.2.1
      rw [← h4eq]; exact h4.2.2.2.2.2.2
    omega
  refine ⟨h4.1, by omega, fun hlt => ?_, h4.2.2.2.1, hodd⟩
  have hn0z := h0.2.2.1 hlt
  omega

theorem p23_bmp_mask_max_bounds (mask bits : Int)
    (hm0 : -1152921504606846976 ≤ mask) (hm1 : mask < 1152921504606846976)
    (hb0 : -1152921504606846976 ≤ bits) (hb1 : bits < 1152921504606846976) :
    bmp_geom_bmp_mask_max_typed mask bits > 0 →
      let sh := bmp_geom_bmp_ctz32_typed mask
      let m := bmp_geom_bmp_mask_max_typed mask bits
      (bits = 16 ∨ bits = 32) ∧
      1 ≤ mask ∧ mask < (if bits = 16 then 65536 else 4294967296) ∧
      0 ≤ sh ∧ sh < bits ∧
      1 ≤ m ∧ m ≤ mask ∧ m < 4294967296 ∧
      m * ((2 : Int) ^ sh.toNat) = mask ∧
      (m.toNat &&& (m + 1).toNat) = 0 := by
  intro hpos
  dsimp only []
  unfold bmp_geom_bmp_mask_max_typed at hpos ⊢
  rw [wrap_id bits hb0 hb1, wrap_id mask hm0 hm1, wrap_c 16, wrap_c 32, wrap_c 0] at hpos ⊢
  by_cases hbits : (!(decide (bits = 16) || decide (bits = 32))) = true
  · simp only [hbits, dite_true] at hpos; omega
  · have hbits_f : (!(decide (bits = 16) || decide (bits = 32))) = false := by
      cases h : (!(decide (bits = 16) || decide (bits = 32)))
      · rfl
      · exact False.elim (hbits h)
    simp only [hbits_f, Bool.false_eq_true, dite_false] at hpos ⊢
    have hb_or : bits = 16 ∨ bits = 32 := by
      by_cases b16 : bits = 16; · exact Or.inl b16
      by_cases b32 : bits = 32; · exact Or.inr b32
      simp [b16, b32] at hbits_f
    have hshl : aFxShlInt 1 bits = if bits = 16 then 65536 else 4294967296 := by
      rcases hb_or with rfl | rfl <;> decide
    rw [hshl, wrap_id _ (by split <;> omega) (by split <;> omega)] at hpos ⊢
    by_cases hrange : (decide (mask ≤ 0) || decide (mask ≥ if bits = 16 then 65536 else 4294967296)) = true
    · simp only [hrange, dite_true] at hpos; omega
    · have hrange_f : (decide (mask ≤ 0) || decide (mask ≥ if bits = 16 then 65536 else 4294967296)) = false := by
        cases h : (decide (mask ≤ 0) || decide (mask ≥ if bits = 16 then 65536 else 4294967296))
        · rfl
        · exact False.elim (hrange h)
      simp only [hrange_f, Bool.false_eq_true, dite_false] at hpos ⊢
      have hm_lo : 1 ≤ mask := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hrange_f; omega
      have hm_hi : mask < (if bits = 16 then 65536 else 4294967296) := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hrange_f; omega
      have hm_u32 : mask < 4294967296 := by split at hm_hi <;> omega
      have hctz := p23_bmp_ctz32_bounds mask hm_lo hm_u32
      dsimp only [] at hctz
      have hsh_lt : bmp_geom_bmp_ctz32_typed mask < bits := by
        rcases hb_or with rfl | rfl
        · simp only [ite_true] at hm_hi; have := hctz.2.2.1 hm_hi; omega
        · omega
      generalize hsh_eq : bmp_geom_bmp_ctz32_typed mask = sh at hpos hctz hsh_lt ⊢
      have hd_pos : 1 ≤ (2 : Int) ^ sh.toNat := by
        have h1 : (1 : Nat) ≤ 2 ^ sh.toNat := Nat.one_le_two_pow
        have h2 := two_pow_coe sh.toNat
        omega
      have hshr_eq : aFxShrInt mask sh = mask / ((2 : Int) ^ sh.toNat) :=
        shr_id mask sh ((2 : Int) ^ sh.toNat) (by omega) (by omega) hctz.1 (by omega) rfl hd_pos
      have hdiv_le : mask / ((2 : Int) ^ sh.toNat) ≤ mask := Int.ediv_le_self _ (by omega)
      by_cases hcont : aFxWrap (aFxAndInt (aFxShrInt mask sh) (aFxAddInt (aFxShrInt mask sh) 1)) = 0
      · simp only [hcont, dite_true] at hpos ⊢
        rw [hshr_eq] at hpos hcont ⊢
        let m : Int := mask / ((2 : Int) ^ sh.toNat)
        have hm_mul : m * ((2 : Int) ^ sh.toNat) = mask := by
          have hdm := Int.mul_ediv_add_emod mask ((2 : Int) ^ sh.toNat)
          rw [hctz.2.2.2.1, Int.add_zero, Int.mul_comm] at hdm
          exact hdm
        have hadd1 : aFxAddInt m 1 = m + 1 :=
          add_id m 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
        rw [hadd1, and_nonneg_eq m (m + 1) (by omega) (by omega) (by omega) (by omega)] at hcont
        have hle_and : (m.toNat &&& (m + 1).toNat) ≤ m.toNat := Nat.and_le_left
        rw [wrap_id ((m.toNat &&& (m + 1).toNat : Nat) : Int) (by omega) (by omega)] at hcont
        have hband : (m.toNat &&& (m + 1).toNat) = 0 := by omega
        exact ⟨hb_or, hm_lo, hm_hi, hctz.1, hsh_lt, by omega, hdiv_le, by omega, hm_mul, hband⟩
      · simp only [hcont, dite_false] at hpos; omega

private theorem nat_or_and_zero_left (x y z : Nat) (h : (x ||| y) &&& z = 0) :
    (x &&& z = 0) ∧ (y &&& z = 0) := by
  refine ⟨?_, ?_⟩
  · apply Nat.eq_of_testBit_eq
    intro i
    have hi := congrArg (fun n => n.testBit i) h
    simp only [Nat.testBit_and, Nat.testBit_or, Nat.zero_testBit] at hi ⊢
    cases hx : x.testBit i <;> cases hy : y.testBit i <;> cases hz : z.testBit i <;> simp [hx, hy, hz] at hi ⊢
  · apply Nat.eq_of_testBit_eq
    intro i
    have hi := congrArg (fun n => n.testBit i) h
    simp only [Nat.testBit_and, Nat.testBit_or, Nat.zero_testBit] at hi ⊢
    cases hx : x.testBit i <;> cases hy : y.testBit i <;> cases hz : z.testBit i <;> simp [hx, hy, hz] at hi ⊢

theorem p23_bmp_masks_ok_disjoint (r g b a bits : Int)
    (hr0 : 0 ≤ r) (hr1 : r < 4294967296)
    (hg0 : 0 ≤ g) (hg1 : g < 4294967296)
    (hb0 : 0 ≤ b) (hb1 : b < 4294967296)
    (ha0 : 0 ≤ a) (ha1 : a < 4294967296)
    (hbi0 : -1152921504606846976 ≤ bits) (hbi1 : bits < 1152921504606846976) :
    bmp_geom_bmp_masks_ok_p_typed r g b a bits = true →
      (bits = 16 ∨ bits = 32) ∧
      bmp_geom_bmp_mask_max_typed r bits > 0 ∧
      bmp_geom_bmp_mask_max_typed g bits > 0 ∧
      bmp_geom_bmp_mask_max_typed b bits > 0 ∧
      (a = 0 ∨ bmp_geom_bmp_mask_max_typed a bits > 0) ∧
      (r.toNat &&& g.toNat) = 0 ∧
      (r.toNat &&& b.toNat) = 0 ∧
      (g.toNat &&& b.toNat) = 0 ∧
      (r.toNat &&& a.toNat) = 0 ∧
      (g.toNat &&& a.toNat) = 0 ∧
      (b.toNat &&& a.toNat) = 0 := by
  intro hok
  unfold bmp_geom_bmp_masks_ok_p_typed at hok
  rw [wrap_c 0] at hok
  have hwrap_mm : ∀ x : Int, 0 ≤ x → x < 4294967296 →
      aFxWrap (bmp_geom_bmp_mask_max_typed x bits) = bmp_geom_bmp_mask_max_typed x bits := by
    intro x hx0 hx1
    unfold bmp_geom_bmp_mask_max_typed
    split
    · exact wrap_c 0
    · split
      · exact wrap_c 0
      · dsimp only []
        split
        · have hsh0 : 0 ≤ bmp_geom_bmp_ctz32_typed x := by
            by_cases hxp : 1 ≤ x
            · exact (p23_bmp_ctz32_bounds x hxp hx1).1
            · unfold bmp_geom_bmp_ctz32_typed
              rw [wrap_id x (by omega) (by omega), wrap_c 0]
              have hxle : x ≤ 0 := by omega
              simp only [hxle, dite_true]; omega
          have hsh31 : bmp_geom_bmp_ctz32_typed x ≤ 31 := by
            by_cases hxp : 1 ≤ x
            · exact (p23_bmp_ctz32_bounds x hxp hx1).2.1
            · unfold bmp_geom_bmp_ctz32_typed
              rw [wrap_id x (by omega) (by omega), wrap_c 0]
              have hxle : x ≤ 0 := by omega
              simp only [hxle, dite_true]; omega
          have hd_pos : 1 ≤ (2 : Int) ^ (bmp_geom_bmp_ctz32_typed x).toNat := by
            have h1 : (1 : Nat) ≤ 2 ^ (bmp_geom_bmp_ctz32_typed x).toNat := Nat.one_le_two_pow
            have h2 := two_pow_coe (bmp_geom_bmp_ctz32_typed x).toNat
            omega
          rw [shr_id x (bmp_geom_bmp_ctz32_typed x) ((2 : Int) ^ (bmp_geom_bmp_ctz32_typed x).toNat)
              hx0 (by omega) hsh0 (by omega) rfl hd_pos]
          have hq0 : 0 ≤ x / ((2 : Int) ^ (bmp_geom_bmp_ctz32_typed x).toNat) := Int.ediv_nonneg hx0 (by omega)
          have hq1 : x / ((2 : Int) ^ (bmp_geom_bmp_ctz32_typed x).toNat) ≤ x := Int.ediv_le_self _ hx0
          exact wrap_id _ (by omega) (by omega)
        · exact wrap_c 0
  rw [hwrap_mm r hr0 hr1, hwrap_mm g hg0 hg1, hwrap_mm b hb0 hb1, hwrap_mm a ha0 ha1,
      wrap_id a (by omega) (by omega)] at hok
  have hr_pos : bmp_geom_bmp_mask_max_typed r bits > 0 := by
    by_cases h : bmp_geom_bmp_mask_max_typed r bits > 0
    · exact h
    · simp only [h, dite_false] at hok; exact False.elim (Bool.false_ne_true hok)
  simp only [hr_pos, dite_true] at hok
  have hg_pos : bmp_geom_bmp_mask_max_typed g bits > 0 := by
    by_cases h : bmp_geom_bmp_mask_max_typed g bits > 0
    · exact h
    · simp only [h, dite_false] at hok; exact False.elim (Bool.false_ne_true hok)
  simp only [hg_pos, dite_true] at hok
  have hb_pos : bmp_geom_bmp_mask_max_typed b bits > 0 := by
    by_cases h : bmp_geom_bmp_mask_max_typed b bits > 0
    · exact h
    · simp only [h, dite_false] at hok; exact False.elim (Bool.false_ne_true hok)
  simp only [hb_pos, dite_true] at hok
  have ha_disj : a = 0 ∨ bmp_geom_bmp_mask_max_typed a bits > 0 := by
    by_cases haz : a = 0
    · exact Or.inl haz
    · simp only [haz, dite_false] at hok
      by_cases hap : bmp_geom_bmp_mask_max_typed a bits > 0
      · exact Or.inr hap
      · simp only [hap, decide_false, Bool.false_eq_true, dite_false] at hok
  have ha_cond : (if _h : a = 0 then true else decide (bmp_geom_bmp_mask_max_typed a bits > 0)) = true := by
    rcases ha_disj with haz | hap
    · simp only [haz, dite_true]
    · by_cases haz : a = 0
      · simp only [haz, dite_true]
      · simp only [haz, dite_false, hap, decide_true]
  rw [ha_cond] at hok
  simp only [dite_true] at hok
  have hrg_z : aFxWrap (aFxAndInt r g) = 0 := by
    by_cases h : aFxWrap (aFxAndInt r g) = 0
    · exact h
    · simp only [h, dite_false] at hok; exact False.elim (Bool.false_ne_true hok)
  simp only [hrg_z, dite_true] at hok
  have hrgb_z : aFxWrap (aFxAndInt (aFxOrInt r g) b) = 0 := by
    by_cases h : aFxWrap (aFxAndInt (aFxOrInt r g) b) = 0
    · exact h
    · simp only [h, dite_false] at hok; exact False.elim (Bool.false_ne_true hok)
  simp only [hrgb_z, dite_true, decide_eq_true_eq] at hok
  have hrm := p23_bmp_mask_max_bounds r bits (by omega) (by omega) hbi0 hbi1 hr_pos
  have hrg_and : aFxAndInt r g = ((r.toNat &&& g.toNat : Nat) : Int) :=
    and_nonneg_eq r g hr0 (by omega) hg0 (by omega)
  rw [hrg_and, wrap_id ((r.toNat &&& g.toNat : Nat) : Int) (by omega)
      (by have := @Nat.and_le_left r.toNat g.toNat; omega)] at hrg_z
  have h_rg : (r.toNat &&& g.toNat) = 0 := by omega
  have hrg_or := or_u32_eq r g hr0 hr1 hg0 hg1
  have hrgb_and : aFxAndInt (aFxOrInt r g) b = (((r.toNat ||| g.toNat) &&& b.toNat : Nat) : Int) := by
    rw [hrg_or.1]
    have h1 := and_nonneg_eq ((r.toNat ||| g.toNat : Nat) : Int) b (by omega) (by omega) hb0 (by omega)
    simpa using h1
  rw [hrgb_and, wrap_id (((r.toNat ||| g.toNat) &&& b.toNat : Nat) : Int) (by omega)
      (by have := @Nat.and_le_right (r.toNat ||| g.toNat) b.toNat; omega)] at hrgb_z
  have h_rgb : ((r.toNat ||| g.toNat) &&& b.toNat) = 0 := by omega
  have hrgb_or := or_u32_eq ((r.toNat ||| g.toNat : Nat) : Int) b (by omega) (by omega) hb0 hb1
  have hrgba_and : aFxAndInt (aFxOrInt (aFxOrInt r g) b) a =
      ((((r.toNat ||| g.toNat) ||| b.toNat) &&& a.toNat : Nat) : Int) := by
    rw [hrg_or.1, hrgb_or.1]
    have h1 := and_nonneg_eq (((((r.toNat ||| g.toNat : Nat) : Int).toNat ||| b.toNat : Nat) : Int)) a
      (by omega) (by omega) ha0 (by omega)
    simpa using h1
  rw [hrgba_and, wrap_id ((((r.toNat ||| g.toNat) ||| b.toNat) &&& a.toNat : Nat) : Int) (by omega)
      (by have := @Nat.and_le_right ((r.toNat ||| g.toNat) ||| b.toNat) a.toNat; omega)] at hok
  have h_rgba : (((r.toNat ||| g.toNat) ||| b.toNat) &&& a.toNat) = 0 := by omega
  have ⟨h_rb, h_gb⟩ := nat_or_and_zero_left r.toNat g.toNat b.toNat h_rgb
  have ⟨h_rga, h_ba⟩ := nat_or_and_zero_left (r.toNat ||| g.toNat) b.toNat a.toNat h_rgba
  have ⟨h_ra, h_ga⟩ := nat_or_and_zero_left r.toNat g.toNat a.toNat h_rga
  exact ⟨hrm.1, hr_pos, hg_pos, hb_pos, ha_disj, h_rg, h_rb, h_gb, h_ra, h_ga, h_ba⟩

theorem p23_bmp_palette_colors_bounds (bits used : Int)
    (hb0 : -1152921504606846976 ≤ bits) (hb1 : bits < 1152921504606846976)
    (hu0 : -1152921504606846976 ≤ used) (hu1 : used < 1152921504606846976) :
    let nc := bmp_geom_bmp_palette_colors_typed bits used
    0 ≤ nc ∧ nc ≤ 256 ∧
    ((bits ≠ 1 ∧ bits ≠ 4 ∧ bits ≠ 8) ∨ used < 0 → nc = 0) ∧
    ((bits = 1 ∨ bits = 4 ∨ bits = 8) → nc ≤ (2 : Int) ^ bits.toNat) := by
  dsimp only []
  unfold bmp_geom_bmp_palette_colors_typed
  rw [wrap_id bits hb0 hb1, wrap_id used hu0 hu1, wrap_c 1, wrap_c 4, wrap_c 8, wrap_c 0]
  by_cases hbad : (!(((decide (bits = 1)) || (decide (bits = 4))) || (decide (bits = 8)))) = true
  · simp only [hbad, dite_true]
    have hne : bits ≠ 1 ∧ bits ≠ 4 ∧ bits ≠ 8 := by
      refine ⟨?_, ?_, ?_⟩ <;> (intro h; subst h; simp at hbad)
    exact ⟨by omega, by omega, fun _ => trivial, fun h => by rcases h with h | h | h <;> omega⟩
  · have hbad_f : (!(((decide (bits = 1)) || (decide (bits = 4))) || (decide (bits = 8)))) = false := by
      cases h : (!(((decide (bits = 1)) || (decide (bits = 4))) || (decide (bits = 8))))
      · rfl
      · exact False.elim (hbad h)
    simp only [hbad_f, Bool.false_eq_true, dite_false]
    have hb_in : bits = 1 ∨ bits = 4 ∨ bits = 8 := by
      by_cases h1 : bits = 1; · exact Or.inl h1
      by_cases h4 : bits = 4; · exact Or.inr (Or.inl h4)
      by_cases h8 : bits = 8; · exact Or.inr (Or.inr h8)
      simp [h1, h4, h8] at hbad_f
    have hcap : aFxShlInt 1 bits = (2 : Int) ^ bits.toNat := by
      rcases hb_in with rfl | rfl | rfl <;> decide
    have hcap_le : (2 : Int) ^ bits.toNat ≤ 256 := by
      rcases hb_in with rfl | rfl | rfl <;> decide
    have hcap_pos : 2 ≤ (2 : Int) ^ bits.toNat := by
      rcases hb_in with rfl | rfl | rfl <;> decide
    rw [hcap, wrap_id _ (by omega) (by omega)]
    by_cases hlt : used < 0
    · simp only [hlt, dite_true]
      exact ⟨by omega, by omega, fun _ => trivial, fun _ => by omega⟩
    · simp only [hlt, dite_false]
      by_cases hz : used = 0
      · simp only [hz, dite_true]
        refine ⟨by omega, hcap_le, fun h => ?_, fun _ => by omega⟩
        exfalso
        rcases h with ⟨h1, h4, h8⟩ | hneg
        · rcases hb_in with h | h | h <;> omega
        · omega
      · simp only [hz, dite_false]
        by_cases hgt : used > (2 : Int) ^ bits.toNat
        · simp only [hgt, dite_true]
          exact ⟨by omega, by omega, fun _ => trivial, fun _ => by omega⟩
        · simp only [hgt, dite_false]
          refine ⟨by omega, by omega, fun h => ?_, fun _ => by omega⟩
          exfalso
          rcases h with ⟨h1, h4, h8⟩ | hneg
          · rcases hb_in with h | h | h <;> omega
          · omega

theorem p23_bmp_scale_channel_in_u8 (v max_val defv : Int)
    (hm0 : 1 ≤ max_val) (hm1 : max_val ≤ 4294967295)
    (hv0 : 0 ≤ v) (hv1 : v ≤ max_val) :
    0 ≤ bmp_geom_bmp_scale_channel_typed v max_val defv ∧
    bmp_geom_bmp_scale_channel_typed v max_val defv ≤ 255 ∧
    bmp_geom_bmp_scale_channel_typed 0 max_val defv = 0 ∧
    bmp_geom_bmp_scale_channel_typed max_val max_val defv = 255 ∧
    bmp_geom_bmp_scale_channel_typed v 0 defv = defv := by
  have heval : ∀ x : Int, 0 ≤ x → x ≤ max_val →
      bmp_geom_bmp_scale_channel_typed x max_val defv =
        if max_val = 255 then x else (x * 255 + max_val / 2) / max_val := by
    intro x hx0 hx1
    unfold bmp_geom_bmp_scale_channel_typed
    rw [wrap_id max_val (by omega) (by omega), wrap_c 0, wrap_c 255]
    have hgt : ¬ (max_val ≤ 0) := by omega
    simp only [hgt, dite_false]
    by_cases h255 : max_val = 255
    · simp only [h255, dite_true, ite_true]
    · simp only [h255, dite_false, ite_false]
      have hmul_hi : x * 255 ≤ 4294967295 * 255 := Int.mul_le_mul (by omega) (by omega) (by omega) (by omega)
      rw [mul_id x 255 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
          shr_id max_val 1 2 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide),
          add_id (x * 255) (max_val / 2) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
          div_id (x * 255 + max_val / 2) max_val (by omega) (by omega) hm0 (by omega)]
  have hdef : bmp_geom_bmp_scale_channel_typed v 0 defv = defv := by
    unfold bmp_geom_bmp_scale_channel_typed
    simp only [wrap_c 0, Int.le_refl, dite_true]
  have hv_eq := heval v hv0 hv1
  have h0_eq := heval 0 (by omega) (by omega)
  have hm_eq := heval max_val (by omega) (by omega)
  refine ⟨?_, ?_, ?_, ?_, hdef⟩
  · rw [hv_eq]
    by_cases h255 : max_val = 255
    · simp only [h255, ite_true]; omega
    · simp only [h255, ite_false]
      exact Int.ediv_nonneg (by omega) (by omega)
  · rw [hv_eq]
    by_cases h255 : max_val = 255
    · simp only [h255, ite_true]; omega
    · simp only [h255, ite_false]
      have hnum_le : v * 255 + max_val / 2 < 256 * max_val := by
        have h1 : v * 255 ≤ max_val * 255 := Int.mul_le_mul hv1 (by omega) (by omega) (by omega)
        omega
      have hlt : (v * 255 + max_val / 2) / max_val < 256 := Int.ediv_lt_of_lt_mul (by omega) hnum_le
      omega
  · rw [h0_eq]
    by_cases h255 : max_val = 255
    · simp only [h255, ite_true]
    · simp only [h255, ite_false]
      have hnum : (0 : Int) * 255 + max_val / 2 = max_val / 2 := by omega
      rw [hnum]
      exact Int.ediv_eq_zero_of_lt (by omega) (by omega)
  · rw [hm_eq]
    by_cases h255 : max_val = 255
    · simp only [h255, ite_true]
    · simp only [h255, ite_false]
      have hsplit : max_val * 255 + max_val / 2 = max_val / 2 + max_val * 255 := by omega
      rw [hsplit, Int.add_mul_ediv_left _ _ (by omega)]
      have hz : (max_val / 2) / max_val = 0 := Int.ediv_eq_zero_of_lt (by omega) (by omega)
      omega

theorem p23_bmp_rle_run_in_bounds (x y n w h i : Int)
    (hx0 : -1152921504606846976 ≤ x) (hx1 : x < 1152921504606846976)
    (hy0 : -1152921504606846976 ≤ y) (hy1 : y < 1152921504606846976)
    (hn0 : -1152921504606846976 ≤ n) (hn1 : n < 1152921504606846976)
    (hw0 : -1152921504606846976 ≤ w) (hw1 : w < 1152921504606846976)
    (hh0 : -1152921504606846976 ≤ h) (hh1 : h < 1152921504606846976)
    (hok : bmp_geom_bmp_rle_run_ok_p_typed x y n w h = true)
    (hi0 : 0 ≤ i) (hi1 : i < n) :
    0 ≤ y * w + x + i ∧ y * w + x + i < w * h := by
  unfold bmp_geom_bmp_rle_run_ok_p_typed at hok
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
  rcases hok with ⟨⟨⟨⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩, h8⟩, h9⟩, h10⟩
  rw [wrap_id w hw0 hw1, wrap_c 1] at h1
  rw [wrap_id w hw0 hw1, wrap_c 65535] at h2
  rw [wrap_id h hh0 hh1, wrap_c 1] at h3
  rw [wrap_id h hh0 hh1, wrap_c 65535] at h4
  rw [wrap_id x hx0 hx1, wrap_c 0] at h5
  rw [wrap_id x hx0 hx1, wrap_id w hw0 hw1] at h6
  rw [wrap_id y hy0 hy1, wrap_c 0] at h7
  rw [wrap_id y hy0 hy1, wrap_id h hh0 hh1] at h8
  rw [wrap_id n hn0 hn1, wrap_c 1] at h9
  rw [sub_id w x hw0 hw1 hx0 hx1 (by omega) (by omega),
      wrap_id n hn0 hn1, wrap_id (w - x) (by omega) (by omega)] at h10
  have hyw_lo : 0 ≤ y * w := Int.mul_nonneg (by omega) (by omega)
  have hyw_hi : y * w ≤ (h - 1) * w := Int.mul_le_mul (by omega) (by omega) (by omega) (by omega)
  have hwh : (h - 1) * w + w = w * h := by
    have ha : (h - 1) * w = h * w - 1 * w := Int.sub_mul h 1 w
    rw [Int.one_mul] at ha
    have hb : h * w = w * h := Int.mul_comm h w
    omega
  omega

theorem p23_bmp_rle_delta_in_bounds (x y dx dy w h : Int)
    (hx0 : -1152921504606846976 ≤ x) (hx1 : x < 1152921504606846976)
    (hy0 : -1152921504606846976 ≤ y) (hy1 : y < 1152921504606846976)
    (hdx0 : -1152921504606846976 ≤ dx) (hdx1 : dx < 1152921504606846976)
    (hdy0 : -1152921504606846976 ≤ dy) (hdy1 : dy < 1152921504606846976)
    (hw0 : -1152921504606846976 ≤ w) (hw1 : w < 1152921504606846976)
    (hh0 : -1152921504606846976 ≤ h) (hh1 : h < 1152921504606846976) :
    bmp_geom_bmp_rle_delta_ok_p_typed x y dx dy w h = true →
      0 ≤ x ∧ x ≤ x + dx ∧ x + dx ≤ w ∧ 0 ≤ y ∧ y ≤ y + dy ∧ y + dy < h := by
  intro hok
  unfold bmp_geom_bmp_rle_delta_ok_p_typed at hok
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hok
  rcases hok with ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩, h8⟩, h9⟩, h10⟩, h11⟩, h12⟩, h13⟩, h14⟩
  rw [wrap_id w hw0 hw1, wrap_c 1] at h1
  rw [wrap_id w hw0 hw1, wrap_c 65535] at h2
  rw [wrap_id h hh0 hh1, wrap_c 1] at h3
  rw [wrap_id h hh0 hh1, wrap_c 65535] at h4
  rw [wrap_id x hx0 hx1, wrap_c 0] at h5
  rw [wrap_id x hx0 hx1, wrap_id w hw0 hw1] at h6
  rw [wrap_id y hy0 hy1, wrap_c 0] at h7
  rw [wrap_id y hy0 hy1, wrap_id h hh0 hh1] at h8
  rw [wrap_id dx hdx0 hdx1, wrap_c 0] at h9
  rw [wrap_id dx hdx0 hdx1, wrap_c 255] at h10
  rw [wrap_id dy hdy0 hdy1, wrap_c 0] at h11
  rw [wrap_id dy hdy0 hdy1, wrap_c 255] at h12
  rw [add_id x dx hx0 hx1 hdx0 hdx1 (by omega) (by omega),
      wrap_id (x + dx) (by omega) (by omega), wrap_id w hw0 hw1] at h13
  rw [add_id y dy hy0 hy1 hdy0 hdy1 (by omega) (by omega),
      wrap_id (y + dy) (by omega) (by omega), wrap_id h hh0 hh1] at h14
  omega

-- ===========================================================================
-- P24: WebP RIFF container, VP8X canvas, and ANMF chunk geometry
-- ===========================================================================

theorem p24_riff_chunk_next_exact (pos payload : Int)
    (hp0 : 0 ≤ pos) (hp1 : pos ≤ 4294967295)
    (hl0 : 0 ≤ payload) (hl1 : payload ≤ 2147483647) :
    let nxt := webp_riff_geom_riff_chunk_next_typed pos payload
    nxt = pos + 8 + payload + payload % 2 ∧
    pos < nxt ∧ pos + 8 ≤ nxt ∧
    pos + 8 + payload ≤ nxt ∧ nxt ≤ pos + 9 + payload ∧
    (pos % 2 = 0 → nxt % 2 = 0) := by
  dsimp only []
  unfold webp_riff_geom_riff_chunk_next_typed
  rw [and_one_nonneg payload hl0 (by omega),
      add_id pos 8 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      add_id payload (payload % 2) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id (pos + 8) (payload + payload % 2) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  omega

theorem p24_riff_chunk_step_ok_iff (pos payload riff_end : Int)
    (hp0 : -1152921504606846976 ≤ pos) (hp1 : pos < 1152921504606846976)
    (hl0 : -1152921504606846976 ≤ payload) (hl1 : payload < 1152921504606846976)
    (he0 : -1152921504606846976 ≤ riff_end) (he1 : riff_end < 1152921504606846976) :
    webp_riff_geom_riff_chunk_step_ok_p_typed pos payload riff_end = true ↔
      (0 ≤ pos ∧ 0 ≤ payload ∧ payload ≤ 2147483647 ∧
       0 ≤ riff_end ∧ riff_end ≤ 4294967295 ∧
       pos + 8 + payload + payload % 2 ≤ riff_end) := by
  unfold webp_riff_geom_riff_chunk_step_ok_p_typed
  rw [wrap_id pos hp0 hp1, wrap_id payload hl0 hl1, wrap_id riff_end he0 he1,
      wrap_c 0, wrap_c 2147483647, wrap_c 4294967295]
  constructor
  · intro h
    by_cases h1 : pos ≥ 0 <;> simp only [h1, dite_true, dite_false] at h
    · by_cases h2 : payload ≥ 0 <;> simp only [h2, dite_true, dite_false] at h
      · by_cases h3 : payload ≤ 2147483647 <;> simp only [h3, dite_true, dite_false] at h
        · by_cases h4 : riff_end ≥ 0 <;> simp only [h4, dite_true, dite_false] at h
          · by_cases h5 : riff_end ≤ 4294967295 <;> simp only [h5, dite_true, dite_false] at h
            · by_cases h6 : pos ≤ riff_end <;> simp only [h6, dite_true, dite_false] at h
              · have hnxt := (p24_riff_chunk_next_exact pos payload (by omega) (by omega) (by omega) (by omega)).1
                rw [hnxt, wrap_id (pos + 8 + payload + payload % 2) (by omega) (by omega), decide_eq_true_eq] at h
                omega
              · exact False.elim (Bool.false_ne_true h)
            · exact False.elim (Bool.false_ne_true h)
          · exact False.elim (Bool.false_ne_true h)
        · exact False.elim (Bool.false_ne_true h)
      · exact False.elim (Bool.false_ne_true h)
    · exact False.elim (Bool.false_ne_true h)
  · rintro ⟨h1, h2, h3, h4, h5, h6⟩
    have hpos_le : pos ≤ riff_end := by omega
    have hnxt := (p24_riff_chunk_next_exact pos payload h1 (by omega) h2 h3).1
    have h1' : pos ≥ 0 := h1
    have h2' : payload ≥ 0 := h2
    have h4' : riff_end ≥ 0 := h4
    simp only [h1', h2', h3, h4', h5, hpos_le, dite_true]
    rw [hnxt, wrap_id (pos + 8 + payload + payload % 2) (by omega) (by omega), decide_eq_true_eq]
    exact h6

theorem p24_riff_chunk_step_monotone_and_span (pos payload riff_end : Int)
    (hp0 : -1152921504606846976 ≤ pos) (hp1 : pos < 1152921504606846976)
    (hl0 : -1152921504606846976 ≤ payload) (hl1 : payload < 1152921504606846976)
    (he0 : -1152921504606846976 ≤ riff_end) (he1 : riff_end < 1152921504606846976)
    (hok : webp_riff_geom_riff_chunk_step_ok_p_typed pos payload riff_end = true) :
    let nxt := webp_riff_geom_riff_chunk_next_typed pos payload
    pos < nxt ∧ pos + 8 ≤ nxt ∧ pos + 8 + payload ≤ nxt ∧ nxt ≤ riff_end := by
  have h := (p24_riff_chunk_step_ok_iff pos payload riff_end hp0 hp1 hl0 hl1 he0 he1).mp hok
  have hnxt := p24_riff_chunk_next_exact pos payload h.1 (by omega) h.2.1 h.2.2.1
  dsimp only [] at hnxt ⊢
  omega

theorem p24_riff_chunk_step_rejects_overflow_payload (pos payload riff_end : Int)
    (hp0 : -1152921504606846976 ≤ pos) (hp1 : pos < 1152921504606846976)
    (hl0 : -1152921504606846976 ≤ payload) (hl1 : payload < 1152921504606846976)
    (he0 : -1152921504606846976 ≤ riff_end) (he1 : riff_end < 1152921504606846976)
    (hbad : payload < 0 ∨ payload ≥ 2147483648) :
    webp_riff_geom_riff_chunk_step_ok_p_typed pos payload riff_end = false := by
  cases h : webp_riff_geom_riff_chunk_step_ok_p_typed pos payload riff_end
  · rfl
  · have hok := (p24_riff_chunk_step_ok_iff pos payload riff_end hp0 hp1 hl0 hl1 he0 he1).mp h
    omega

theorem p24_vp8x_canvas_ok_iff (raw_w raw_h max_w max_h max_px max_bytes : Int)
    (hrw0 : -1152921504606846976 ≤ raw_w) (hrw1 : raw_w < 1152921504606846976)
    (hrh0 : -1152921504606846976 ≤ raw_h) (hrh1 : raw_h < 1152921504606846976)
    (hmw0 : -1152921504606846976 ≤ max_w) (hmw1 : max_w < 1152921504606846976)
    (hmh0 : -1152921504606846976 ≤ max_h) (hmh1 : max_h < 1152921504606846976)
    (hmp0 : -1152921504606846976 ≤ max_px) (hmp1 : max_px < 1152921504606846976)
    (hmb0 : -1152921504606846976 ≤ max_bytes) (hmb1 : max_bytes < 1152921504606846976) :
    webp_riff_geom_vp8x_canvas_ok_p_typed raw_w raw_h max_w max_h max_px max_bytes = true ↔
      (0 ≤ raw_w ∧ raw_w ≤ 16777215 ∧ 0 ≤ raw_h ∧ raw_h ≤ 16777215 ∧
       raw_w + 1 ≤ max_w ∧ raw_h + 1 ≤ max_h ∧
       (raw_w + 1) * (raw_h + 1) ≤ 4294967295 ∧
       (raw_w + 1) * (raw_h + 1) ≤ max_px ∧
       (raw_w + 1) * (raw_h + 1) * 4 ≤ max_bytes) := by
  unfold webp_riff_geom_vp8x_canvas_ok_p_typed
  rw [wrap_id raw_w hrw0 hrw1, wrap_id raw_h hrh0 hrh1,
      wrap_id max_w hmw0 hmw1, wrap_id max_h hmh0 hmh1,
      wrap_id max_px hmp0 hmp1, wrap_id max_bytes hmb0 hmb1,
      wrap_c 0, wrap_c 16777215, wrap_c 4294967295]
  by_cases hrange : 0 ≤ raw_w ∧ raw_w ≤ 16777215 ∧ 0 ≤ raw_h ∧ raw_h ≤ 16777215
  · rcases hrange with ⟨hw0, hw1, hh0, hh1⟩
    have hcond_f : ((((decide (raw_w < 0) || decide (raw_w > 16777215)) || decide (raw_h < 0)) || decide (raw_h > 16777215)) = false) := by
      have h1 : decide (raw_w < 0) = false := decide_eq_false (by omega)
      have h2 : decide (raw_w > 16777215) = false := decide_eq_false (by omega)
      have h3 : decide (raw_h < 0) = false := decide_eq_false (by omega)
      have h4 : decide (raw_h > 16777215) = false := decide_eq_false (by omega)
      rw [h1, h2, h3, h4]; rfl
    rw [hcond_f]
    simp only [Bool.false_eq_true, dite_false]
    have hprod_le : (raw_w + 1) * (raw_h + 1) ≤ 16777216 * 16777216 :=
      mul_le_prod (by omega) (by omega) (by omega) (by omega)
    have hprod_pos : 1 ≤ (raw_w + 1) * (raw_h + 1) := by
      have h1 : (1 : Int) * 1 ≤ (raw_w + 1) * (raw_h + 1) :=
        mul_le_prod (a := 1) (b := 1) (A := raw_w + 1) (B := raw_h + 1) (by omega) (by omega) (by omega) (by omega)
      omega
    rw [add_id raw_w 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        add_id raw_h 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        mul_id (raw_w + 1) (raw_h + 1) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        mul_id ((raw_w + 1) * (raw_h + 1)) 4 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        wrap_id (raw_w + 1) (by omega) (by omega),
        wrap_id (raw_h + 1) (by omega) (by omega),
        wrap_id ((raw_w + 1) * (raw_h + 1)) (by omega) (by omega),
        wrap_id ((raw_w + 1) * (raw_h + 1) * 4) (by omega) (by omega)]
    simp only [Bool.and_eq_true, decide_eq_true_eq]
    constructor
    · rintro ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩; exact ⟨hw0, hw1, hh0, hh1, h1, h2, h3, h4, h5⟩
    · rintro ⟨_, _, _, _, h1, h2, h3, h4, h5⟩; exact ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩
  · have hcond_t : (((decide (raw_w < 0) || decide (raw_w > 16777215)) || decide (raw_h < 0)) || decide (raw_h > 16777215)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hcond_t, dite_true, Bool.false_eq_true, false_iff]
    intro h; exact hrange ⟨h.1, h.2.1, h.2.2.1, h.2.2.2.1⟩

theorem p24_vp8x_canvas_ok_sound_bounds (raw_w raw_h max_w max_h max_px max_bytes : Int)
    (hrw0 : -1152921504606846976 ≤ raw_w) (hrw1 : raw_w < 1152921504606846976)
    (hrh0 : -1152921504606846976 ≤ raw_h) (hrh1 : raw_h < 1152921504606846976)
    (hmw0 : -1152921504606846976 ≤ max_w) (hmw1 : max_w < 1152921504606846976)
    (hmh0 : -1152921504606846976 ≤ max_h) (hmh1 : max_h < 1152921504606846976)
    (hmp0 : -1152921504606846976 ≤ max_px) (hmp1 : max_px < 1152921504606846976)
    (hmb0 : -1152921504606846976 ≤ max_bytes) (hmb1 : max_bytes < 1152921504606846976)
    (hok : webp_riff_geom_vp8x_canvas_ok_p_typed raw_w raw_h max_w max_h max_px max_bytes = true) :
    let cw := raw_w + 1
    let ch := raw_h + 1
    1 ≤ cw ∧ cw ≤ 16777216 ∧ 1 ≤ ch ∧ ch ≤ 16777216 ∧
    1 ≤ cw * ch ∧ cw * ch ≤ 4294967295 ∧
    4 ≤ cw * ch * 4 ∧ cw * ch * 4 ≤ max_bytes := by
  have h := (p24_vp8x_canvas_ok_iff raw_w raw_h max_w max_h max_px max_bytes
    hrw0 hrw1 hrh0 hrh1 hmw0 hmw1 hmh0 hmh1 hmp0 hmp1 hmb0 hmb1).mp hok
  have hpos : 1 ≤ (raw_w + 1) * (raw_h + 1) := by
    have h1 : (1 : Int) * 1 ≤ (raw_w + 1) * (raw_h + 1) :=
      mul_le_prod (a := 1) (b := 1) (A := raw_w + 1) (B := raw_h + 1) (by omega) (by omega) (by omega) (by omega)
    omega
  dsimp only []
  omega

theorem p24_vp8x_canvas_rejects_rfc_product_overflow :
    webp_riff_geom_vp8x_canvas_ok_p_typed 65535 65535 16777216 16777216 1000000000000 4000000000000 = false := by
  decide

theorem p24_anmf_chunk_ok_iff (payload anmf_cnt max_frames : Int)
    (hp0 : -1152921504606846976 ≤ payload) (hp1 : payload < 1152921504606846976)
    (hc0 : -1152921504606846976 ≤ anmf_cnt) (hc1 : anmf_cnt < 1152921504606846976)
    (hm0 : -1152921504606846976 ≤ max_frames) (hm1 : max_frames < 1152921504606846976) :
    webp_riff_geom_anmf_chunk_ok_p_typed payload anmf_cnt max_frames = true ↔
      (16 ≤ payload ∧ payload ≤ 2147483647 ∧ 0 ≤ anmf_cnt ∧
       (max_frames < 0 ∨ anmf_cnt < max_frames)) := by
  unfold webp_riff_geom_anmf_chunk_ok_p_typed
  rw [wrap_id payload hp0 hp1, wrap_id anmf_cnt hc0 hc1, wrap_id max_frames hm0 hm1,
      wrap_c 16, wrap_c 2147483647, wrap_c 0]
  simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
  omega

theorem p24_anmf_chunk_budget_bounded (payload anmf_cnt max_frames : Int)
    (hp0 : -1152921504606846976 ≤ payload) (hp1 : payload < 1152921504606846976)
    (hc0 : -1152921504606846976 ≤ anmf_cnt) (hc1 : anmf_cnt < 1152921504606846976)
    (hm0 : 0 ≤ max_frames) (hm1 : max_frames < 1152921504606846976)
    (hok : webp_riff_geom_anmf_chunk_ok_p_typed payload anmf_cnt max_frames = true) :
    anmf_cnt + 1 ≤ max_frames ∧ 16 ≤ payload := by
  have h := (p24_anmf_chunk_ok_iff payload anmf_cnt max_frames hp0 hp1 hc0 hc1 (by omega) hm1).mp hok
  omega

theorem p24_regression_edges :
    webp_riff_geom_riff_chunk_next_typed 12 9 = 30 ∧
    webp_riff_geom_riff_chunk_step_ok_p_typed 12 4294967295 100 = false ∧
    webp_riff_geom_riff_chunk_step_ok_p_typed 12 10 29 = false ∧
    webp_riff_geom_riff_chunk_step_ok_p_typed 12 10 30 = true ∧
    webp_riff_geom_vp8x_canvas_ok_p_typed 0 0 16384 16384 8388608 33554432 = true ∧
    webp_riff_geom_vp8x_canvas_ok_p_typed 16777216 0 16777216 16777216 33554432 134217728 = false ∧
    webp_riff_geom_anmf_chunk_ok_p_typed 15 0 10 = false ∧
    webp_riff_geom_anmf_chunk_ok_p_typed 16 10 10 = false ∧
    webp_riff_geom_anmf_chunk_ok_p_typed 16 9 10 = true ∧
    webp_riff_geom_anmf_chunk_ok_p_typed 16 999 (-1) = true := by
  decide

-- ===========================================================================
-- P25: VP8L header, tile geometry, color-cache, palette packing, and Huffman length bounds
-- ===========================================================================

theorem p25_vp8l_dims_ok_iff (raw_w raw_h max_w max_h max_px max_bytes : Int)
    (hrw0 : -1152921504606846976 ≤ raw_w) (hrw1 : raw_w < 1152921504606846976)
    (hrh0 : -1152921504606846976 ≤ raw_h) (hrh1 : raw_h < 1152921504606846976)
    (hmw0 : -1152921504606846976 ≤ max_w) (hmw1 : max_w < 1152921504606846976)
    (hmh0 : -1152921504606846976 ≤ max_h) (hmh1 : max_h < 1152921504606846976)
    (hmp0 : -1152921504606846976 ≤ max_px) (hmp1 : max_px < 1152921504606846976)
    (hmb0 : -1152921504606846976 ≤ max_bytes) (hmb1 : max_bytes < 1152921504606846976) :
    webp_lossless_geom_vp8l_dims_ok_p_typed raw_w raw_h max_w max_h max_px max_bytes = true ↔
      (0 ≤ raw_w ∧ raw_w ≤ 16383 ∧ 0 ≤ raw_h ∧ raw_h ≤ 16383 ∧
       raw_w + 1 ≤ max_w ∧ raw_h + 1 ≤ max_h ∧
       (raw_w + 1) * (raw_h + 1) ≤ max_px ∧
       (raw_w + 1) * (raw_h + 1) * 4 ≤ max_bytes) := by
  unfold webp_lossless_geom_vp8l_dims_ok_p_typed
  rw [wrap_id raw_w hrw0 hrw1, wrap_id raw_h hrh0 hrh1,
      wrap_id max_w hmw0 hmw1, wrap_id max_h hmh0 hmh1,
      wrap_id max_px hmp0 hmp1, wrap_id max_bytes hmb0 hmb1,
      wrap_c 0, wrap_c 16383]
  by_cases hrange : 0 ≤ raw_w ∧ raw_w ≤ 16383 ∧ 0 ≤ raw_h ∧ raw_h ≤ 16383
  · rcases hrange with ⟨hw0, hw1, hh0, hh1⟩
    have hcond_f : ((((decide (raw_w < 0) || decide (raw_w > 16383)) || decide (raw_h < 0)) || decide (raw_h > 16383)) = false) := by
      have h1 : decide (raw_w < 0) = false := decide_eq_false (by omega)
      have h2 : decide (raw_w > 16383) = false := decide_eq_false (by omega)
      have h3 : decide (raw_h < 0) = false := decide_eq_false (by omega)
      have h4 : decide (raw_h > 16383) = false := decide_eq_false (by omega)
      rw [h1, h2, h3, h4]; rfl
    rw [hcond_f]
    simp only [Bool.false_eq_true, dite_false]
    have hprod_le : (raw_w + 1) * (raw_h + 1) ≤ 16384 * 16384 :=
      mul_le_prod (by omega) (by omega) (by omega) (by omega)
    have hprod_pos : 1 ≤ (raw_w + 1) * (raw_h + 1) := by
      have h1 : (1 : Int) * 1 ≤ (raw_w + 1) * (raw_h + 1) :=
        mul_le_prod (a := 1) (b := 1) (A := raw_w + 1) (B := raw_h + 1) (by omega) (by omega) (by omega) (by omega)
      omega
    rw [add_id raw_w 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        add_id raw_h 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        mul_id (raw_w + 1) (raw_h + 1) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
        mul_id ((raw_w + 1) * (raw_h + 1)) 4 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
        wrap_id (raw_w + 1) (by omega) (by omega),
        wrap_id (raw_h + 1) (by omega) (by omega),
        wrap_id ((raw_w + 1) * (raw_h + 1)) (by omega) (by omega),
        wrap_id ((raw_w + 1) * (raw_h + 1) * 4) (by omega) (by omega)]
    simp only [Bool.and_eq_true, decide_eq_true_eq]
    constructor
    · rintro ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩; exact ⟨hw0, hw1, hh0, hh1, h1, h2, h3, h4⟩
    · rintro ⟨_, _, _, _, h1, h2, h3, h4⟩; exact ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩
  · have hcond_t : (((decide (raw_w < 0) || decide (raw_w > 16383)) || decide (raw_h < 0)) || decide (raw_h > 16383)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hcond_t, dite_true, Bool.false_eq_true, false_iff]
    intro h; exact hrange ⟨h.1, h.2.1, h.2.2.1, h.2.2.2.1⟩

theorem p25_vp8l_dims_ok_sound_bounds (raw_w raw_h max_w max_h max_px max_bytes : Int)
    (hrw0 : -1152921504606846976 ≤ raw_w) (hrw1 : raw_w < 1152921504606846976)
    (hrh0 : -1152921504606846976 ≤ raw_h) (hrh1 : raw_h < 1152921504606846976)
    (hmw0 : -1152921504606846976 ≤ max_w) (hmw1 : max_w < 1152921504606846976)
    (hmh0 : -1152921504606846976 ≤ max_h) (hmh1 : max_h < 1152921504606846976)
    (hmp0 : -1152921504606846976 ≤ max_px) (hmp1 : max_px < 1152921504606846976)
    (hmb0 : -1152921504606846976 ≤ max_bytes) (hmb1 : max_bytes < 1152921504606846976)
    (hok : webp_lossless_geom_vp8l_dims_ok_p_typed raw_w raw_h max_w max_h max_px max_bytes = true) :
    let w := raw_w + 1
    let h := raw_h + 1
    1 ≤ w ∧ w ≤ 16384 ∧ 1 ≤ h ∧ h ≤ 16384 ∧
    1 ≤ w * h ∧ w * h ≤ 268435456 ∧
    4 ≤ w * h * 4 ∧ w * h * 4 ≤ 1073741824 := by
  have h := (p25_vp8l_dims_ok_iff raw_w raw_h max_w max_h max_px max_bytes
    hrw0 hrw1 hrh0 hrh1 hmw0 hmw1 hmh0 hmh1 hmp0 hmp1 hmb0 hmb1).mp hok
  have hpos : 1 ≤ (raw_w + 1) * (raw_h + 1) := by
    have h1 : (1 : Int) * 1 ≤ (raw_w + 1) * (raw_h + 1) :=
      mul_le_prod (a := 1) (b := 1) (A := raw_w + 1) (B := raw_h + 1) (by omega) (by omega) (by omega) (by omega)
    omega
  have hmax : (raw_w + 1) * (raw_h + 1) ≤ 16384 * 16384 :=
    mul_le_prod (by omega) (by omega) (by omega) (by omega)
  dsimp only []
  omega

theorem p25_vp8l_subsample_size_bounds (dim bits : Int)
    (hd0 : 1 ≤ dim) (hd1 : dim ≤ 16384)
    (hb0 : 0 ≤ bits) (hb1 : bits ≤ 15) :
    let d : Int := (2 : Int) ^ bits.toNat
    let s := webp_lossless_geom_vp8l_subsample_size_typed dim bits
    s = (dim - 1) / d + 1 ∧ 1 ≤ s ∧ s ≤ dim ∧
    (s - 1) * d < dim ∧ dim ≤ s * d := by
  dsimp only []
  unfold webp_lossless_geom_vp8l_subsample_size_typed
  rw [wrap_id dim (by omega) (by omega), wrap_id bits (by omega) (by omega),
      wrap_c 0, wrap_c 15]
  have hcond_f : ((decide (dim ≤ 0) || decide (bits < 0)) || decide (bits > 15)) = false := by
    have h1 : decide (dim ≤ 0) = false := decide_eq_false (by omega)
    have h2 : decide (bits < 0) = false := decide_eq_false (by omega)
    have h3 : decide (bits > 15) = false := decide_eq_false (by omega)
    rw [h1, h2, h3]; rfl
  rw [hcond_f]
  simp only [Bool.false_eq_true, dite_false]
  have hd_pos : 1 ≤ (2 : Int) ^ bits.toNat := by
    have h1 : (1 : Nat) ≤ 2 ^ bits.toNat := Nat.one_le_two_pow
    have h2 := two_pow_coe bits.toNat
    omega
  rw [sub_id dim 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega),
      shr_id (dim - 1) bits ((2 : Int) ^ bits.toNat) (by omega) (by omega) hb0 (by omega) rfl hd_pos]
  have hq0 : 0 ≤ (dim - 1) / ((2 : Int) ^ bits.toNat) := Int.ediv_nonneg (by omega) (by omega)
  have hq1 : (dim - 1) / ((2 : Int) ^ bits.toNat) ≤ dim - 1 := Int.ediv_le_self _ (by omega)
  rw [add_id ((dim - 1) / ((2 : Int) ^ bits.toNat)) 1 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
  have hdm := Int.mul_ediv_add_emod (dim - 1) ((2 : Int) ^ bits.toNat)
  have hmod0 : 0 ≤ (dim - 1) % ((2 : Int) ^ bits.toNat) := Int.emod_nonneg _ (by omega)
  have hmod1 : (dim - 1) % ((2 : Int) ^ bits.toNat) < (2 : Int) ^ bits.toNat := Int.emod_lt_of_pos _ (by omega)
  have hmul_comm : ((dim - 1) / ((2 : Int) ^ bits.toNat)) * ((2 : Int) ^ bits.toNat) =
      ((2 : Int) ^ bits.toNat) * ((dim - 1) / ((2 : Int) ^ bits.toNat)) := Int.mul_comm _ _
  have hmul_s : ((dim - 1) / ((2 : Int) ^ bits.toNat) + 1) * ((2 : Int) ^ bits.toNat) =
      ((dim - 1) / ((2 : Int) ^ bits.toNat)) * ((2 : Int) ^ bits.toNat) + ((2 : Int) ^ bits.toNat) := by
    rw [Int.add_mul, Int.one_mul]
  refine ⟨rfl, by omega, by omega, ?_, ?_⟩
  · have hsub1 : ((dim - 1) / ((2 : Int) ^ bits.toNat) + 1 - 1) = (dim - 1) / ((2 : Int) ^ bits.toNat) := by omega
    rw [hsub1]; omega
  · omega

theorem p25_vp8l_subsample_size_monotone (d1 d2 bits : Int)
    (h1 : 1 ≤ d1) (h12 : d1 ≤ d2) (h2 : d2 ≤ 16384)
    (hb0 : 0 ≤ bits) (hb1 : bits ≤ 15) :
    webp_lossless_geom_vp8l_subsample_size_typed d1 bits ≤
      webp_lossless_geom_vp8l_subsample_size_typed d2 bits := by
  have hs1 := (p25_vp8l_subsample_size_bounds d1 bits h1 (by omega) hb0 hb1).1
  have hs2 := (p25_vp8l_subsample_size_bounds d2 bits (by omega) h2 hb0 hb1).1
  rw [hs1, hs2]
  have hd_pos : (0 : Int) < (2 : Int) ^ bits.toNat := by
    have h1n : (1 : Nat) ≤ 2 ^ bits.toNat := Nat.one_le_two_pow
    have h2c := two_pow_coe bits.toNat
    omega
  have hdiv : (d1 - 1) / ((2 : Int) ^ bits.toNat) ≤ (d2 - 1) / ((2 : Int) ^ bits.toNat) :=
    Int.ediv_le_ediv hd_pos (by omega)
  omega

theorem p25_vp8l_subsample_size_invalid_zero (dim bits : Int)
    (hd0 : -1152921504606846976 ≤ dim) (hd1 : dim < 1152921504606846976)
    (hb0 : -1152921504606846976 ≤ bits) (hb1 : bits < 1152921504606846976)
    (hbad : dim ≤ 0 ∨ bits < 0 ∨ bits > 15) :
    webp_lossless_geom_vp8l_subsample_size_typed dim bits = 0 := by
  unfold webp_lossless_geom_vp8l_subsample_size_typed
  rw [wrap_id dim hd0 hd1, wrap_id bits hb0 hb1, wrap_c 0, wrap_c 15]
  have hcond_t : ((decide (dim ≤ 0) || decide (bits < 0)) || decide (bits > 15)) = true := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
  simp only [hcond_t, dite_true]

theorem p25_vp8l_tile_index_in_bounds (w h bits x y : Int)
    (hw0 : 1 ≤ w) (hw1 : w ≤ 16384)
    (hh0 : 1 ≤ h) (hh1 : h ≤ 16384)
    (hb0 : 0 ≤ bits) (hb1 : bits ≤ 9)
    (hx0 : 0 ≤ x) (hx1 : x < w)
    (hy0 : 0 ≤ y) (hy1 : y < h) :
    let tw := webp_lossless_geom_vp8l_subsample_size_typed w bits
    let th := webp_lossless_geom_vp8l_subsample_size_typed h bits
    let idx := webp_lossless_geom_vp8l_tile_index_typed x y bits tw
    0 ≤ idx ∧ idx < tw * th ∧ tw * th ≤ 268435456 := by
  have htw := p25_vp8l_subsample_size_bounds w bits hw0 hw1 hb0 (by omega)
  have hth := p25_vp8l_subsample_size_bounds h bits hh0 hh1 hb0 (by omega)
  dsimp only [] at htw hth ⊢
  unfold webp_lossless_geom_vp8l_tile_index_typed
  have hd_pos : 1 ≤ (2 : Int) ^ bits.toNat := by
    have h1n : (1 : Nat) ≤ 2 ^ bits.toNat := Nat.one_le_two_pow
    have h2c := two_pow_coe bits.toNat
    omega
  rw [shr_id y bits ((2 : Int) ^ bits.toNat) hy0 (by omega) hb0 (by omega) rfl hd_pos,
      shr_id x bits ((2 : Int) ^ bits.toNat) hx0 (by omega) hb0 (by omega) rfl hd_pos]
  have htx0 : 0 ≤ x / ((2 : Int) ^ bits.toNat) := Int.ediv_nonneg hx0 (by omega)
  have hty0 : 0 ≤ y / ((2 : Int) ^ bits.toNat) := Int.ediv_nonneg hy0 (by omega)
  have htx_lt : x / ((2 : Int) ^ bits.toNat) < webp_lossless_geom_vp8l_subsample_size_typed w bits := by
    rw [htw.1]
    have hle : x / ((2 : Int) ^ bits.toNat) ≤ (w - 1) / ((2 : Int) ^ bits.toNat) :=
      Int.ediv_le_ediv (by omega) (by omega)
    omega
  have hty_lt : y / ((2 : Int) ^ bits.toNat) < webp_lossless_geom_vp8l_subsample_size_typed h bits := by
    rw [hth.1]
    have hle : y / ((2 : Int) ^ bits.toNat) ≤ (h - 1) / ((2 : Int) ^ bits.toNat) :=
      Int.ediv_le_ediv (by omega) (by omega)
    omega
  have htw_th_le : webp_lossless_geom_vp8l_subsample_size_typed w bits *
      webp_lossless_geom_vp8l_subsample_size_typed h bits ≤ 16384 * 16384 :=
    mul_le_prod (by omega) (by omega) (by omega) (by omega)
  have hmul_le : (y / ((2 : Int) ^ bits.toNat)) * webp_lossless_geom_vp8l_subsample_size_typed w bits ≤
      (webp_lossless_geom_vp8l_subsample_size_typed h bits - 1) *
        webp_lossless_geom_vp8l_subsample_size_typed w bits :=
    mul_le_prod hty0 (by omega) (by omega) (by omega)
  have hmul_nonneg : 0 ≤ (y / ((2 : Int) ^ bits.toNat)) * webp_lossless_geom_vp8l_subsample_size_typed w bits :=
    Int.mul_nonneg hty0 (by omega)
  have hcomm_area : (webp_lossless_geom_vp8l_subsample_size_typed h bits - 1) *
      webp_lossless_geom_vp8l_subsample_size_typed w bits +
      webp_lossless_geom_vp8l_subsample_size_typed w bits =
      webp_lossless_geom_vp8l_subsample_size_typed w bits *
      webp_lossless_geom_vp8l_subsample_size_typed h bits := by
    rw [Int.sub_mul, Int.one_mul, Int.mul_comm]
    omega
  rw [mul_id (y / ((2 : Int) ^ bits.toNat)) (webp_lossless_geom_vp8l_subsample_size_typed w bits)
        (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_id ((y / ((2 : Int) ^ bits.toNat)) * webp_lossless_geom_vp8l_subsample_size_typed w bits)
        (x / ((2 : Int) ^ bits.toNat))
        (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  omega

theorem p25_vp8l_color_cache_bits_ok_iff (bits : Int)
    (hb0 : -1152921504606846976 ≤ bits) (hb1 : bits < 1152921504606846976) :
    webp_lossless_geom_vp8l_color_cache_bits_ok_p_typed bits = true ↔ (1 ≤ bits ∧ bits ≤ 11) := by
  unfold webp_lossless_geom_vp8l_color_cache_bits_ok_p_typed
  rw [wrap_id bits hb0 hb1, wrap_c 1, wrap_c 11]
  simp only [Bool.and_eq_true, decide_eq_true_eq]

theorem p25_vp8l_color_cache_size_bounds (bits : Int)
    (hb0 : -1152921504606846976 ≤ bits) (hb1 : bits < 1152921504606846976) :
    (1 ≤ bits ∧ bits ≤ 11 →
      webp_lossless_geom_vp8l_color_cache_size_typed bits = (2 : Int) ^ bits.toNat ∧
      2 ≤ webp_lossless_geom_vp8l_color_cache_size_typed bits ∧
      webp_lossless_geom_vp8l_color_cache_size_typed bits ≤ 2048) ∧
    ((bits < 1 ∨ bits > 11) → webp_lossless_geom_vp8l_color_cache_size_typed bits = 0) := by
  unfold webp_lossless_geom_vp8l_color_cache_size_typed
  constructor
  · rintro ⟨h1, h2⟩
    have hok : webp_lossless_geom_vp8l_color_cache_bits_ok_p_typed bits = true :=
      (p25_vp8l_color_cache_bits_ok_iff bits hb0 hb1).mpr ⟨h1, h2⟩
    rw [hok]
    simp only [dite_true]
    have hpow_le : (2 : Nat) ^ bits.toNat ≤ 2 ^ 11 := Nat.pow_le_pow_right (by decide) (by omega)
    have hpow_ge : (2 : Nat) ^ 1 ≤ 2 ^ bits.toNat := Nat.pow_le_pow_right (by decide) (by omega)
    have h2c := two_pow_coe bits.toNat
    have hshl := shl_small_id 1 bits ((2 : Int) ^ bits.toNat) (by omega) (by omega) (by omega) (by omega) rfl (by omega)
    rw [hshl, Int.one_mul]
    exact ⟨rfl, by omega, by omega⟩
  · intro hbad
    have hfalse : webp_lossless_geom_vp8l_color_cache_bits_ok_p_typed bits = false := by
      cases hc : webp_lossless_geom_vp8l_color_cache_bits_ok_p_typed bits
      · rfl
      · have := (p25_vp8l_color_cache_bits_ok_iff bits hb0 hb1).mp hc; omega
    rw [hfalse]
    simp only [Bool.false_eq_true, dite_false]

theorem p25_vp8l_color_cache_hash_in_bounds (argb bits : Int)
    (hb0 : -1152921504606846976 ≤ bits) (hb1 : bits < 1152921504606846976) :
    (1 ≤ bits ∧ bits ≤ 11 →
      0 ≤ webp_lossless_geom_vp8l_color_cache_hash_typed argb bits ∧
      webp_lossless_geom_vp8l_color_cache_hash_typed argb bits <
        webp_lossless_geom_vp8l_color_cache_size_typed bits) ∧
    ((bits < 1 ∨ bits > 11) → webp_lossless_geom_vp8l_color_cache_hash_typed argb bits = 0) := by
  constructor
  · rintro ⟨h1, h2⟩
    unfold webp_lossless_geom_vp8l_color_cache_hash_typed
    have hok : webp_lossless_geom_vp8l_color_cache_bits_ok_p_typed bits = true :=
      (p25_vp8l_color_cache_bits_ok_iff bits hb0 hb1).mpr ⟨h1, h2⟩
    rw [hok]
    simp only [Bool.not_true, Bool.false_eq_true, dite_false]
    have hsz := (p25_vp8l_color_cache_size_bounds bits hb0 hb1).1 ⟨h1, h2⟩
    rw [hsz.1]
    have hmask := and_pow2_sub1_bounds
      (aFxAddInt (aFxMulInt (aFxAndInt argb 65535) 506832829)
        (aFxShlInt (aFxAndInt (aFxMulInt (aFxAndInt (aFxShrInt argb 16) 65535) 506832829) 65535) 16))
      32 4294967295 (by decide) (by decide)
    generalize hm_eq : aFxAndInt
      (aFxAddInt (aFxMulInt (aFxAndInt argb 65535) 506832829)
        (aFxShlInt (aFxAndInt (aFxMulInt (aFxAndInt (aFxShrInt argb 16) 65535) 506832829) 65535) 16))
      4294967295 = m at hmask ⊢
    rw [sub_id 32 bits (by decide) (by decide) hb0 hb1 (by omega) (by omega)]
    have hd_pos : 1 ≤ (2 : Int) ^ (32 - bits).toNat := by
      have h1n : (1 : Nat) ≤ 2 ^ (32 - bits).toNat := Nat.one_le_two_pow
      have h2c := two_pow_coe (32 - bits).toNat
      omega
    rw [shr_id m (32 - bits) ((2 : Int) ^ (32 - bits).toNat)
          hmask.1 (by omega) (by omega) (by omega) rfl hd_pos]
    have hq0 : 0 ≤ m / ((2 : Int) ^ (32 - bits).toNat) := Int.ediv_nonneg hmask.1 (by omega)
    have hprod_pow : ((2 : Int) ^ bits.toNat) * ((2 : Int) ^ (32 - bits).toNat) = 4294967296 := by
      have h1c := two_pow_coe bits.toNat
      have h2c := two_pow_coe (32 - bits).toNat
      have hsum : bits.toNat + (32 - bits).toNat = 32 := by omega
      have hnat : (2 : Nat) ^ bits.toNat * 2 ^ (32 - bits).toNat = 2 ^ 32 := by
        rw [← Nat.pow_add, hsum]
      have hcast : ((2 ^ bits.toNat * 2 ^ (32 - bits).toNat : Nat) : Int) = ((2 ^ 32 : Nat) : Int) :=
        congrArg Int.ofNat hnat
      rw [Int.natCast_mul, ← h1c, ← h2c] at hcast
      exact hcast
    have hq_lt : m / ((2 : Int) ^ (32 - bits).toNat) < (2 : Int) ^ bits.toNat := by
      have hdm := Int.mul_ediv_add_emod m ((2 : Int) ^ (32 - bits).toNat)
      have hmod0 : 0 ≤ m % ((2 : Int) ^ (32 - bits).toNat) := Int.emod_nonneg _ (by omega)
      by_cases hlt : m / ((2 : Int) ^ (32 - bits).toNat) < (2 : Int) ^ bits.toNat
      · exact hlt
      · have hge : (2 : Int) ^ bits.toNat ≤ m / ((2 : Int) ^ (32 - bits).toNat) := by omega
        have hmul_ge : ((2 : Int) ^ (32 - bits).toNat) * ((2 : Int) ^ bits.toNat) ≤
            ((2 : Int) ^ (32 - bits).toNat) * (m / ((2 : Int) ^ (32 - bits).toNat)) :=
          Int.mul_le_mul_of_nonneg_left hge (by omega)
        rw [Int.mul_comm, hprod_pow] at hmul_ge
        omega
    exact ⟨hq0, hq_lt⟩
  · intro hbad
    unfold webp_lossless_geom_vp8l_color_cache_hash_typed
    have hfalse : webp_lossless_geom_vp8l_color_cache_bits_ok_p_typed bits = false := by
      cases hc : webp_lossless_geom_vp8l_color_cache_bits_ok_p_typed bits
      · rfl
      · have := (p25_vp8l_color_cache_bits_ok_iff bits hb0 hb1).mp hc; omega
    rw [hfalse]
    simp only [Bool.not_false, dite_true]

theorem p25_vp8l_color_cache_hash_exact_mod32 (argb bits : Int)
    (ha0 : -2147483648 ≤ argb) (ha1 : argb < 4294967296)
    (hb0 : 1 ≤ bits) (hb1 : bits ≤ 11) :
    webp_lossless_geom_vp8l_color_cache_hash_typed argb bits =
      ((506832829 * (argb % 4294967296)) % 4294967296) / ((2 : Int) ^ (32 - bits).toNat) := by
  have and_65535_eq : ∀ x : Int, aFxAndInt x 65535 = x % 65536 := by
    intro x
    unfold aFxAndInt
    have hmod : aFxModVal = 2305843009213693952 := by decide
    have hm_em : Int.emod 65535 aFxModVal = 65535 := by decide
    rw [hm_em]
    have hm_nat : (65535 : Int).toNat = 2 ^ 16 - 1 := by decide
    rw [hm_nat, Nat.and_two_pow_sub_one_eq_mod]
    have hxm0 : 0 ≤ Int.emod x aFxModVal := Int.emod_nonneg x (by omega)
    have hof : Int.ofNat ((Int.emod x aFxModVal).toNat % 2 ^ 16) = (Int.emod x aFxModVal) % 65536 := by
      have h1 : Int.ofNat ((Int.emod x aFxModVal).toNat % 2 ^ 16) =
          Int.ofNat (Int.emod x aFxModVal).toNat % Int.ofNat (2 ^ 16) := rfl
      have h2 : Int.ofNat (Int.emod x aFxModVal).toNat = Int.emod x aFxModVal := Int.toNat_of_nonneg hxm0
      have h3 : Int.ofNat (2 ^ 16) = (65536 : Int) := by decide
      rw [h1, h2, h3]
    rw [hof]
    have hred : (Int.emod x aFxModVal) % 65536 = x % 65536 := by
      have hdiv : Int.emod x aFxModVal = x % 2305843009213693952 := by rw [hmod]; rfl
      rw [hdiv]
      omega
    rw [hred]
    have hr0 : 0 ≤ x % 65536 := Int.emod_nonneg x (by decide)
    have hr1 : x % 65536 < 65536 := Int.emod_lt_of_pos x (by decide)
    exact wrap_id (x % 65536) (by omega) (by omega)
  unfold webp_lossless_geom_vp8l_color_cache_hash_typed
  have hok : webp_lossless_geom_vp8l_color_cache_bits_ok_p_typed bits = true :=
    (p25_vp8l_color_cache_bits_ok_iff bits (by omega) (by omega)).mpr ⟨hb0, hb1⟩
  rw [hok]
  simp only [Bool.not_true, Bool.false_eq_true, dite_false]
  let u : Int := argb % 4294967296
  have hu0 : 0 ≤ u := Int.emod_nonneg argb (by decide)
  have hu1 : u < 4294967296 := Int.emod_lt_of_pos argb (by decide)
  have hlo_and : aFxAndInt argb 65535 = u % 65536 := by
    rw [and_65535_eq argb]
    change argb % 65536 = (argb % 4294967296) % 65536
    omega
  have hhi_shr : aFxShrInt argb 16 = argb / 65536 :=
    shr_signed_id argb 16 65536 (by omega) (by omega) (by decide) (by decide) (by decide) (by decide)
  have hhi_and : aFxAndInt (argb / 65536) 65535 = u / 65536 := by
    rw [and_65535_eq (argb / 65536)]
    change (argb / 65536) % 65536 = (argb % 4294967296) / 65536
    omega
  rw [hlo_and, hhi_shr, hhi_and]
  have hlo_b0 : 0 ≤ u % 65536 := Int.emod_nonneg u (by decide)
  have hlo_b1 : u % 65536 < 65536 := Int.emod_lt_of_pos u (by decide)
  have hhi0 : 0 ≤ u / 65536 := Int.ediv_nonneg hu0 (by decide)
  have hhi1 : u / 65536 < 65536 := by omega
  have hlo_mul : aFxMulInt (u % 65536) 506832829 = (u % 65536) * 506832829 :=
    mul_id (u % 65536) 506832829 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
  have hhi_mul : aFxMulInt (u / 65536) 506832829 = (u / 65536) * 506832829 :=
    mul_id (u / 65536) 506832829 (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)
  rw [hlo_mul, hhi_mul]
  have hhi_m_and : aFxAndInt ((u / 65536) * 506832829) 65535 = ((u / 65536) * 506832829) % 65536 :=
    and_pow2_sub1_nonneg ((u / 65536) * 506832829) 16 65535 65536 (by omega) (by omega)
      (by decide) (by decide) (by decide)
  rw [hhi_m_and]
  have hhm0 : 0 ≤ ((u / 65536) * 506832829) % 65536 := Int.emod_nonneg _ (by decide)
  have hhm1 : ((u / 65536) * 506832829) % 65536 < 65536 := Int.emod_lt_of_pos _ (by decide)
  have hhi_shl : aFxShlInt (((u / 65536) * 506832829) % 65536) 16 =
      (((u / 65536) * 506832829) % 65536) * 65536 :=
    shl_small_id (((u / 65536) * 506832829) % 65536) 16 65536 hhm0 (by omega) (by decide) (by decide) (by decide) (by decide)
  rw [hhi_shl]
  have hsum : aFxAddInt ((u % 65536) * 506832829) ((((u / 65536) * 506832829) % 65536) * 65536) =
      (u % 65536) * 506832829 + ((((u / 65536) * 506832829) % 65536) * 65536) :=
    add_id _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  rw [hsum]
  have hmask32 : aFxAndInt ((u % 65536) * 506832829 + ((((u / 65536) * 506832829) % 65536) * 65536)) 4294967295 =
      ((u % 65536) * 506832829 + ((((u / 65536) * 506832829) % 65536) * 65536)) % 4294967296 :=
    and_pow2_sub1_nonneg _ 32 4294967295 4294967296 (by omega) (by omega) (by decide) (by decide) (by decide)
  rw [hmask32]
  have hmod_eq : ((u % 65536) * 506832829 + ((((u / 65536) * 506832829) % 65536) * 65536)) % 4294967296 =
      (506832829 * u) % 4294967296 := by
    have hsplit : u = 65536 * (u / 65536) + u % 65536 := (Int.mul_ediv_add_emod u 65536).symm
    have hq_hi : (u / 65536) * 506832829 =
        65536 * (((u / 65536) * 506832829) / 65536) + ((u / 65536) * 506832829) % 65536 :=
      (Int.mul_ediv_add_emod ((u / 65536) * 506832829) 65536).symm
    have hdiff : 506832829 * u =
        ((u % 65536) * 506832829 + ((((u / 65536) * 506832829) % 65536) * 65536)) +
          4294967296 * (((u / 65536) * 506832829) / 65536) := by
      have h1 : 506832829 * u = 506832829 * (65536 * (u / 65536) + u % 65536) := by
        conv => lhs; rw [hsplit]
      have h2 : 506832829 * (65536 * (u / 65536) + u % 65536) =
          (u % 65536) * 506832829 + ((u / 65536) * 506832829) * 65536 := by omega
      have h3 : ((u / 65536) * 506832829) * 65536 =
          (65536 * (((u / 65536) * 506832829) / 65536) + ((u / 65536) * 506832829) % 65536) * 65536 := by
        conv => lhs; rw [hq_hi]
      omega
    rw [hdiff, Int.add_mul_emod_self_left]
  rw [hmod_eq, sub_id 32 bits (by decide) (by decide) (by omega) (by omega) (by omega) (by omega)]
  have hd_pos : 1 ≤ (2 : Int) ^ (32 - bits).toNat := by
    have h1n : (1 : Nat) ≤ 2 ^ (32 - bits).toNat := Nat.one_le_two_pow
    have h2c := two_pow_coe (32 - bits).toNat
    omega
  have hm0 : 0 ≤ (506832829 * u) % 4294967296 := Int.emod_nonneg _ (by decide)
  have hm1 : (506832829 * u) % 4294967296 < 4294967296 := Int.emod_lt_of_pos _ (by decide)
  exact shr_id ((506832829 * u) % 4294967296) (32 - bits) ((2 : Int) ^ (32 - bits).toNat)
    hm0 (by omega) (by omega) (by omega) rfl hd_pos

theorem p25_vp8l_palette_size_ok_iff (raw_n : Int)
    (h0 : -1152921504606846976 ≤ raw_n) (h1 : raw_n < 1152921504606846976) :
    (webp_lossless_geom_vp8l_palette_size_ok_p_typed raw_n = true ↔ (0 ≤ raw_n ∧ raw_n ≤ 255)) ∧
    (webp_lossless_geom_vp8l_palette_size_ok_p_typed raw_n = true → (1 ≤ raw_n + 1 ∧ raw_n + 1 ≤ 256)) := by
  unfold webp_lossless_geom_vp8l_palette_size_ok_p_typed
  rw [wrap_id raw_n h0 h1, wrap_c 0, wrap_c 255]
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  exact ⟨trivial, fun h => by omega⟩

theorem p25_vp8l_palette_xbits_spec (n : Int)
    (hn0 : 1 ≤ n) (hn1 : n ≤ 256) :
    let xb := webp_lossless_geom_vp8l_palette_xbits_typed n
    0 ≤ xb ∧ xb ≤ 3 ∧
    (n ≤ 2 → xb = 3) ∧
    (3 ≤ n ∧ n ≤ 4 → xb = 2) ∧
    (5 ≤ n ∧ n ≤ 16 → xb = 1) ∧
    (17 ≤ n → xb = 0) ∧
    n ≤ (2 : Int) ^ (8 / (2 ^ xb.toNat)) := by
  dsimp only []
  unfold webp_lossless_geom_vp8l_palette_xbits_typed
  rw [wrap_id n (by omega) (by omega), wrap_c 2, wrap_c 4, wrap_c 16]
  have hxb_eq : ∀ (k : Int),
      (n ≤ 2 ∧ k = 3) ∨ (¬n ≤ 2 ∧ n ≤ 4 ∧ k = 2) ∨ (¬n ≤ 2 ∧ ¬n ≤ 4 ∧ n ≤ 16 ∧ k = 1) ∨ (¬n ≤ 2 ∧ ¬n ≤ 4 ∧ ¬n ≤ 16 ∧ k = 0) →
      0 ≤ k ∧ k ≤ 3 ∧
      (n ≤ 2 → k = 3) ∧
      (3 ≤ n ∧ n ≤ 4 → k = 2) ∧
      (5 ≤ n ∧ n ≤ 16 → k = 1) ∧
      (17 ≤ n → k = 0) ∧
      n ≤ (2 : Int) ^ (8 / (2 ^ k.toNat)) := by
    intro k hk
    rcases hk with ⟨h2, rfl⟩ | ⟨h2, h4, rfl⟩ | ⟨h2, h4, h16, rfl⟩ | ⟨h2, h4, h16, rfl⟩
    · have hp : (2 : Int) ^ (8 / (2 ^ (3 : Int).toNat)) = 2 := by decide
      rw [hp]; refine ⟨by omega, by omega, fun _ => rfl, ?_, ?_, ?_, by omega⟩ <;> intro h <;> omega
    · have hp : (2 : Int) ^ (8 / (2 ^ (2 : Int).toNat)) = 4 := by decide
      rw [hp]; refine ⟨by omega, by omega, ?_, fun _ => rfl, ?_, ?_, by omega⟩ <;> intro h <;> omega
    · have hp : (2 : Int) ^ (8 / (2 ^ (1 : Int).toNat)) = 16 := by decide
      rw [hp]; refine ⟨by omega, by omega, ?_, ?_, fun _ => rfl, ?_, by omega⟩ <;> intro h <;> omega
    · have hp : (2 : Int) ^ (8 / (2 ^ (0 : Int).toNat)) = 256 := by decide
      rw [hp]; refine ⟨by omega, by omega, ?_, ?_, ?_, fun _ => rfl, by omega⟩ <;> intro h <;> omega
  by_cases h2 : n ≤ 2
  · have heq : (if _h : n ≤ 2 then (3 : Int) else if _h : n ≤ 4 then 2 else if _h : n ≤ 16 then 1 else 0) = 3 := by
      simp [h2]
    rw [heq]; exact hxb_eq 3 (Or.inl ⟨h2, rfl⟩)
  · by_cases h4 : n ≤ 4
    · have heq : (if _h : n ≤ 2 then (3 : Int) else if _h : n ≤ 4 then 2 else if _h : n ≤ 16 then 1 else 0) = 2 := by
        simp [h2, h4]
      rw [heq]; exact hxb_eq 2 (Or.inr (Or.inl ⟨h2, h4, rfl⟩))
    · by_cases h16 : n ≤ 16
      · have heq : (if _h : n ≤ 2 then (3 : Int) else if _h : n ≤ 4 then 2 else if _h : n ≤ 16 then 1 else 0) = 1 := by
          simp [h2, h4, h16]
        rw [heq]; exact hxb_eq 1 (Or.inr (Or.inr (Or.inl ⟨h2, h4, h16, rfl⟩)))
      · have heq : (if _h : n ≤ 2 then (3 : Int) else if _h : n ≤ 4 then 2 else if _h : n ≤ 16 then 1 else 0) = 0 := by
          simp [h2, h4, h16]
        rw [heq]; exact hxb_eq 0 (Or.inr (Or.inr (Or.inr ⟨h2, h4, h16, rfl⟩)))

theorem p25_vp8l_palette_packed_width_bounds (w n : Int)
    (hw0 : 1 ≤ w) (hw1 : w ≤ 16384)
    (hn0 : 1 ≤ n) (hn1 : n ≤ 256) :
    let xb := webp_lossless_geom_vp8l_palette_xbits_typed n
    let pw := webp_lossless_geom_vp8l_subsample_size_typed w xb
    1 ≤ pw ∧ pw ≤ w ∧ (n > 16 → pw = w) := by
  have hxb := p25_vp8l_palette_xbits_spec n hn0 hn1
  dsimp only [] at hxb ⊢
  have hsub := p25_vp8l_subsample_size_bounds w (webp_lossless_geom_vp8l_palette_xbits_typed n)
    hw0 hw1 hxb.1 (by omega)
  dsimp only [] at hsub
  refine ⟨hsub.2.1, hsub.2.2.1, ?_⟩
  intro hgt
  have hxb0 : webp_lossless_geom_vp8l_palette_xbits_typed n = 0 := hxb.2.2.2.2.2.1 (by omega)
  rw [hxb0] at hsub ⊢
  have heq := hsub.1
  have hp0 : (2 : Int) ^ (0 : Int).toNat = 1 := by decide
  rw [hp0, Int.ediv_one] at heq
  omega

theorem p25_vp8l_huff_len_ok_iff_and_edges (code_len : Int)
    (hc0 : -1152921504606846976 ≤ code_len) (hc1 : code_len < 1152921504606846976) :
    (webp_lossless_geom_vp8l_huff_len_ok_p_typed code_len = true ↔ (0 ≤ code_len ∧ code_len ≤ 15)) ∧
    webp_lossless_geom_vp8l_dims_ok_p_typed 16383 16383 16384 16384 268435456 1073741824 = true ∧
    webp_lossless_geom_vp8l_dims_ok_p_typed 16384 0 16384 16384 268435456 1073741824 = false ∧
    webp_lossless_geom_vp8l_subsample_size_typed 1 9 = 1 ∧
    webp_lossless_geom_vp8l_subsample_size_typed 16384 2 = 4096 ∧
    webp_lossless_geom_vp8l_color_cache_bits_ok_p_typed 0 = false ∧
    webp_lossless_geom_vp8l_color_cache_bits_ok_p_typed 12 = false ∧
    webp_lossless_geom_vp8l_color_cache_size_typed 11 = 2048 ∧
    webp_lossless_geom_vp8l_palette_xbits_typed 2 = 3 ∧
    webp_lossless_geom_vp8l_palette_xbits_typed 16 = 1 ∧
    webp_lossless_geom_vp8l_palette_xbits_typed 17 = 0 ∧
    webp_lossless_geom_vp8l_huff_len_ok_p_typed (-1) = false ∧
    webp_lossless_geom_vp8l_huff_len_ok_p_typed 16 = false := by
  refine ⟨?_, by decide, by decide, by decide, by decide, by decide, by decide, by decide,
          by decide, by decide, by decide, by decide, by decide⟩
  unfold webp_lossless_geom_vp8l_huff_len_ok_p_typed
  rw [wrap_id code_len hc0 hc1, wrap_c 0, wrap_c 15]
  simp only [Bool.and_eq_true, decide_eq_true_eq]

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
#print axioms p4_check_dims_code_ok_iff
#print axioms p4_check_dims_code_exact
#print axioms p4_check_dims_bytes_spec
#print axioms p4_check_frame_dims_ok_iff
#print axioms p5_bilinear_taps_and_weights
#print axioms p5_bilinear_accum_bounds
#print axioms p5_area_taps_and_overlap_bounds
#print axioms p5_area_overlap_sum
#print axioms p5_area_accum_bounds
#print axioms p5_area_tap_count_bound
#print axioms p6_plane_row_in_bounds
#print axioms p6_plane_row_span_eq
#print axioms p6_spans_disjoint_sound
#print axioms p7_yuv_ref_in_u8
#print axioms p7_yuv_ref_r_within_one
#print axioms p7_yuv_ref_g_within_one
#print axioms p7_yuv_ref_b_within_one
#print axioms p8_lut_pos_idx_frac_bounds
#print axioms p8_lut_tet_weights_sum
#print axioms p8_lut_tet_axis_weights
#print axioms p8_lut_identity_exact
#print axioms p8_lut_identity_3d_exact
#print axioms p8_lut_affine_within_one
#print axioms p8_premul_u8_exact
#print axioms p9_vp8_mb_dims_bounds
#print axioms p10_vp8_next_part_end_bounds
#print axioms p11_anmf_rect_in_canvas_bounds
#print axioms p12_jpeg_mcu_bounds_ok_sound
#print axioms p12_jpeg_mcu_tight_1x1_reject
#print axioms p13_jpeg_scan_spec_ok_iff
#print axioms p13_jpeg_ac_step_ok_bounds
#print axioms p14_jpeg_enc_qscale_bounds
#print axioms p14_jpeg_enc_huff_kraft_ok_sound
#print axioms p15_exif_tiff_slice_safe
#print axioms p15_exif_ifd_hdr_safe
#print axioms p15_exif_ifd_entries_safe
#print axioms p15_d4_dst_dims_preserve_pixels
#print axioms p15_d4_map_in_bounds
#print axioms p15_d4_bijection
#print axioms p16_vp8_enc_dims_ok
#print axioms p16_vp8_enc_qindex_range
#print axioms p16_vp8_enc_bool_step_range
#print axioms p16_vp8_enc_final_caps_safe
#print axioms p17_anim_dims_u14
#print axioms p17_anim_rect_in_bounds
#print axioms p17_anim_duration_u24
#print axioms p17_anim_budget_monotone
#print axioms p17_anim_riff_chunk_even
#print axioms p18_icc_seq_range
#print axioms p18_icc_total_bounded
#print axioms p18_meta_chunk_len_bounded
#print axioms p18_jpeg_seg_u16
#print axioms p19_roi_contained
#print axioms p19_roi_admit_bounds
#print axioms p19_roi_pixel_offset_in_bounds
#print axioms p19_strip_height_progress
#print axioms p19_tile_work_mem_caps

private theorem p17_nonvacuous_witness :
    aTruth (webp_anim_enc_geom_anim_dims_ok_p (AVal.int 64) (AVal.int 64) (AVal.int 16383) (AVal.int 16383) (AVal.int 16777216)) = true ∧
    webp_anim_enc_geom_anim_rect_ok_p_typed 64 64 2 4 16 16 = true ∧
    aTruth (webp_anim_enc_geom_anim_duration_ok_p (AVal.int 100)) = true ∧
    aTruth (webp_anim_enc_geom_anim_cum_dur_ok_p (AVal.int 1000) (AVal.int 100)) = true ∧
    webp_anim_enc_geom_anim_frame_budget_ok_p_typed 0 16 0 4096 65536 0 1024 65536 = true ∧
    webp_anim_enc_geom_anim_riff_chunk_size_int 13 = 22 := by
  decide

private theorem p18_nonvacuous_witness :
    aTruth (media_meta_geom_meta_icc_seq_ok_p (AVal.int 1) (AVal.int 2)) = true ∧
    aTruth (media_meta_geom_meta_icc_total_ok_p (AVal.int 100) (AVal.int 200) (AVal.int 4194304)) = true ∧
    aTruth (media_meta_geom_meta_chunk_len_ok_p (AVal.int 256) (AVal.int 1048576)) = true ∧
    aTruth (media_meta_geom_meta_jpeg_seg_len_ok_p (AVal.int 100) (AVal.int 6)) = true := by
  decide

private theorem p19_nonvacuous_witness :
    media_tile_geom_roi_valid_p_typed 64 64 4 4 16 16 = true ∧
    aTruth (media_tile_geom_roi_admit_p (AVal.int 16) (AVal.int 16) (AVal.int 3) (AVal.int 1024) (AVal.int 4096)) = true ∧
    media_tile_geom_roi_pixel_offset_ok_p_typed 16 16 3 4 5 = true ∧
    media_tile_geom_strip_height_for_int 64 0 16 = 16 ∧
    media_tile_geom_tile_png_work_mem_ok_p_typed 8000 3 16 16777216 = true ∧
    media_tile_geom_tile_jpeg_work_mem_ok_p_typed 8000 2 16777216 = true := by
  decide

#print axioms p20_scale_valid
#print axioms p20_scaled_dim_bounds
#print axioms p20_thumb_fit_bounds
#print axioms p20_choose_scale_covers_target
#print axioms p20_choose_scale_nonpos_fallback
#print axioms p21_prog_work_ok_exact
#print axioms p21_vp8_mb_end_covers_luma_and_chroma_halo
#print axioms p21_vp8_work_ok_exact
#print axioms p21_vp8l_work_ok_exact

private theorem p20_witness_ok :
    jpeg_thumb_geom_jpeg_scale_ok_p_typed 8 = true ∧
    jpeg_thumb_geom_jpeg_scaled_dim (AVal.int 4000) (AVal.int 8) = AVal.int 500 ∧
    jpeg_thumb_geom_jpeg_thumb_fit_w_typed 4000 3000 200 200 = 200 ∧
    jpeg_thumb_geom_jpeg_thumb_fit_h_typed 4000 3000 200 200 = 150 ∧
    jpeg_thumb_geom_jpeg_choose_scale (AVal.int 4000) (AVal.int 3000) (AVal.int 6) aTrue (AVal.int 200) (AVal.int 200) = AVal.int 8 := by
  decide

private theorem p20_witness_rej :
    jpeg_thumb_geom_jpeg_scale_ok_p_typed 3 = false ∧
    jpeg_thumb_geom_jpeg_choose_scale (AVal.int 4000) (AVal.int 3000) (AVal.int 1) aTrue (AVal.int 0) (AVal.int 200) = AVal.int 1 := by
  decide

private theorem p21_witness_ok :
    jpeg_thumb_geom_tile_prog_work_ok_p_typed 4000 2 282000 3 41943040 = true ∧
    media_tile_geom_tile_vp8_mb_end_typed 100 9 = 1 ∧
    media_tile_geom_tile_vp8_mb_end_typed 100 10 = 2 ∧
    aTruth (media_tile_geom_tile_vp8_work_ok_p (AVal.int 1024) (AVal.int 2) (AVal.int 16777216)) = true ∧
    aTruth (media_tile_geom_tile_vp8l_work_ok_p (AVal.int 1) (AVal.int 16384) aTrue (AVal.int 16777216)) = true := by
  decide

private theorem p21_witness_rej :
    jpeg_thumb_geom_tile_prog_work_ok_p_typed 4000 2 282000 3 16777216 = false ∧
    aTruth (media_tile_geom_tile_vp8_work_ok_p (AVal.int 1024) (AVal.int 1024) (AVal.int 16777216)) = false ∧
    aTruth (media_tile_geom_tile_vp8l_work_ok_p (AVal.int 4096) (AVal.int 4096) aTrue (AVal.int 16777216)) = false := by
  decide

#print axioms p22_gif_palette_size_bounds
#print axioms p22_gif_screen_dims_ok_sound
#print axioms p22_gif_rect_in_screen_sound
#print axioms p22_gif_pixel_offset_in_bounds
#print axioms p22_gif_tile_clear_in_bounds
#print axioms p22_gif_lzw_params_bounds
#print axioms p22_gif_lzw_width_bounds
#print axioms p22_gif_interlace_row_in_bounds
#print axioms p22_gif_interlace_partition_exact
#print axioms p22_gif_disposal_range
#print axioms p23_bmp_abs_height_safe
#print axioms p23_bmp_source_row_bijection
#print axioms p23_bmp_row_stride_exact
#print axioms p23_bmp_pixel_span_in_bounds
#print axioms p23_bmp_dib_and_supported_valid
#print axioms p23_bmp_ctz32_bounds
#print axioms p23_bmp_mask_max_bounds
#print axioms p23_bmp_masks_ok_disjoint
#print axioms p23_bmp_palette_colors_bounds
#print axioms p23_bmp_scale_channel_in_u8
#print axioms p23_bmp_rle_run_in_bounds
#print axioms p23_bmp_rle_delta_in_bounds
#print axioms p24_riff_chunk_next_exact
#print axioms p24_riff_chunk_step_ok_iff
#print axioms p24_riff_chunk_step_monotone_and_span
#print axioms p24_riff_chunk_step_rejects_overflow_payload
#print axioms p24_vp8x_canvas_ok_iff
#print axioms p24_vp8x_canvas_ok_sound_bounds
#print axioms p24_vp8x_canvas_rejects_rfc_product_overflow
#print axioms p24_anmf_chunk_ok_iff
#print axioms p24_anmf_chunk_budget_bounded
#print axioms p24_regression_edges
#print axioms p25_vp8l_dims_ok_iff
#print axioms p25_vp8l_dims_ok_sound_bounds
#print axioms p25_vp8l_subsample_size_bounds
#print axioms p25_vp8l_subsample_size_monotone
#print axioms p25_vp8l_subsample_size_invalid_zero
#print axioms p25_vp8l_tile_index_in_bounds
#print axioms p25_vp8l_color_cache_bits_ok_iff
#print axioms p25_vp8l_color_cache_size_bounds
#print axioms p25_vp8l_color_cache_hash_in_bounds
#print axioms p25_vp8l_color_cache_hash_exact_mod32
#print axioms p25_vp8l_palette_size_ok_iff
#print axioms p25_vp8l_palette_xbits_spec
#print axioms p25_vp8l_palette_packed_width_bounds
#print axioms p25_vp8l_huff_len_ok_iff_and_edges

private theorem p22_witness_ok :
    gif_geom_gif_palette_size_typed 247 = 256 ∧
    gif_geom_gif_screen_dims_ok_p_typed 640 480 16384 16384 8388608 33554432 = true ∧
    gif_geom_gif_rect_in_screen_p_typed 640 480 10 20 100 80 = true ∧
    gif_geom_gif_pixel_offset_typed 640 10 20 5 3 = 58940 ∧
    gif_geom_gif_lzw_min_bits_ok_p_typed 8 = true ∧
    gif_geom_gif_lzw_clear_typed 8 = 256 ∧
    gif_geom_gif_lzw_eoi_typed 8 = 257 ∧
    gif_geom_gif_lzw_next_width_typed 9 512 = 10 ∧
    gif_geom_gif_interlace_pass_rows_typed 13 0 = 2 ∧
    gif_geom_gif_disposal_from_flags_typed 12 = 3 := by
  decide

private theorem p22_witness_rej :
    gif_geom_gif_palette_size_typed 7 = 0 ∧
    gif_geom_gif_screen_dims_ok_p_typed 0 480 16384 16384 8388608 33554432 = false ∧
    gif_geom_gif_rect_in_screen_p_typed 640 480 600 20 100 80 = false ∧
    gif_geom_gif_lzw_min_bits_ok_p_typed 1 = false ∧
    gif_geom_gif_lzw_min_bits_ok_p_typed 9 = false := by
  decide

private theorem p23_witness_ok :
    bmp_geom_bmp_dib_size_ok_p_typed 40 = true ∧
    bmp_geom_bmp_supported_p_typed 24 0 true = true ∧
    bmp_geom_bmp_palette_colors_typed 8 0 = 256 ∧
    bmp_geom_bmp_palette_colors_typed 4 12 = 12 ∧
    bmp_geom_bmp_abs_height_typed (-480) = 480 ∧
    bmp_geom_bmp_row_stride_typed 3 24 = 12 ∧
    aTruth (bmp_geom_bmp_pixel_span_ok_p (AVal.int 54) (AVal.int 114) (AVal.int 114) (AVal.int 3) (AVal.int 5) (AVal.int 24)) = true ∧
    bmp_geom_bmp_ctz32_typed 16711680 = 16 ∧
    bmp_geom_bmp_mask_max_typed 63488 16 = 31 ∧
    bmp_geom_bmp_masks_ok_p_typed 63488 2016 31 0 16 = true ∧
    bmp_geom_bmp_masks_ok_p_typed 1072693248 1047552 1023 3221225472 32 = true ∧
    bmp_geom_bmp_scale_channel_typed 31 31 0 = 255 ∧
    bmp_geom_bmp_rle_run_ok_p_typed 2 1 4 10 10 = true ∧
    bmp_geom_bmp_rle_delta_ok_p_typed 2 1 3 4 10 10 = true := by
  decide

private theorem p23_witness_rej :
    bmp_geom_bmp_dib_size_ok_p_typed 39 = false ∧
    bmp_geom_bmp_supported_p_typed 8 1 true = false ∧
    bmp_geom_bmp_palette_colors_typed 24 10 = 0 ∧
    bmp_geom_bmp_palette_colors_typed 4 (-1) = 0 ∧
    bmp_geom_bmp_palette_colors_typed 4 17 = 0 ∧
    bmp_geom_bmp_abs_height_typed (-2147483648) = -1 ∧
    bmp_geom_bmp_row_stride_typed 0 24 = -1 ∧
    aTruth (bmp_geom_bmp_pixel_span_ok_p (AVal.int 54) (AVal.int 113) (AVal.int 113) (AVal.int 3) (AVal.int 5) (AVal.int 24)) = false ∧
    bmp_geom_bmp_mask_max_typed 5 16 = 0 ∧
    bmp_geom_bmp_masks_ok_p_typed 63488 63488 31 0 16 = false ∧
    bmp_geom_bmp_masks_ok_p_typed 16711680 65280 255 255 32 = false ∧
    bmp_geom_bmp_rle_run_ok_p_typed 8 1 4 10 10 = false ∧
    bmp_geom_bmp_rle_delta_ok_p_typed 8 9 0 1 10 10 = false := by
  decide

private theorem p24_witness_ok :
    webp_riff_geom_riff_chunk_next_typed 12 10 = 30 ∧
    webp_riff_geom_riff_chunk_step_ok_p_typed 12 10 30 = true ∧
    webp_riff_geom_vp8x_canvas_ok_p_typed 639 479 16384 16384 8388608 33554432 = true ∧
    webp_riff_geom_anmf_chunk_ok_p_typed 16 0 2048 = true ∧
    webp_riff_geom_anmf_chunk_ok_p_typed 24 5000 (-1) = true := by
  decide

private theorem p24_witness_rej :
    webp_riff_geom_riff_chunk_step_ok_p_typed 12 4294967295 4096 = false ∧
    webp_riff_geom_riff_chunk_step_ok_p_typed 12 9 29 = false ∧
    webp_riff_geom_vp8x_canvas_ok_p_typed 65535 65535 16777216 16777216 1000000000000 4000000000000 = false ∧
    webp_riff_geom_anmf_chunk_ok_p_typed 15 0 2048 = false ∧
    webp_riff_geom_anmf_chunk_ok_p_typed 16 2048 2048 = false := by
  decide

private theorem p25_witness_ok :
    webp_lossless_geom_vp8l_dims_ok_p_typed 63 63 16384 16384 8388608 33554432 = true ∧
    webp_lossless_geom_vp8l_subsample_size_typed 13 2 = 4 ∧
    webp_lossless_geom_vp8l_tile_index_typed 5 9 2 4 = 9 ∧
    webp_lossless_geom_vp8l_color_cache_bits_ok_p_typed 6 = true ∧
    webp_lossless_geom_vp8l_color_cache_size_typed 6 = 64 ∧
    webp_lossless_geom_vp8l_color_cache_hash_typed 4278190335 6 < 64 ∧
    webp_lossless_geom_vp8l_color_cache_hash_typed (-16777216) 6 =
      ((506832829 * ((-16777216) % 4294967296)) % 4294967296) / 67108864 ∧
    webp_lossless_geom_vp8l_color_cache_hash_typed (-16777216) 6 =
      webp_lossless_geom_vp8l_color_cache_hash_typed 4278190080 6 ∧
    webp_lossless_geom_vp8l_palette_size_ok_p_typed 255 = true ∧
    webp_lossless_geom_vp8l_palette_xbits_typed 4 = 2 ∧
    webp_lossless_geom_vp8l_huff_len_ok_p_typed 15 = true := by
  decide

private theorem p25_witness_rej :
    webp_lossless_geom_vp8l_dims_ok_p_typed (-1) 0 16384 16384 8388608 33554432 = false ∧
    webp_lossless_geom_vp8l_dims_ok_p_typed 16384 0 32768 32768 8388608 33554432 = false ∧
    webp_lossless_geom_vp8l_subsample_size_typed 0 2 = 0 ∧
    webp_lossless_geom_vp8l_color_cache_bits_ok_p_typed 0 = false ∧
    webp_lossless_geom_vp8l_color_cache_bits_ok_p_typed 12 = false ∧
    webp_lossless_geom_vp8l_color_cache_size_typed 12 = 0 ∧
    webp_lossless_geom_vp8l_palette_size_ok_p_typed 256 = false ∧
    webp_lossless_geom_vp8l_huff_len_ok_p_typed 16 = false := by
  decide

end MediaProofs
