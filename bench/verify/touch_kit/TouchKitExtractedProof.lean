-- @alien-proof: extracted
import TouchKitExtracted

/-
  Formal safety and correctness proofs directly over shipped AlienTouch Kit code
  mechanically extracted by `alien-lean` from `lib/touch/proto_ids.aln` and
  `lib/touch_kit/kernel.aln` (18 extracted roots, 22 public theorems, zero shadow
  models, Init-only Lean 4):
    - Suite 1 (`TK-SCROLL-1..8`): Single-consumer collapsing header & scroll
      controller exclusivity, exact conservation across `I_MOB` (including
      `delta_q4 = -2^58` and `fmax = 2^40`), bounds preservation across all four
      transitions, downward/upward handoff ordering, sign monotonicity, and
      explicit header expansion.
    - Suite 2 (`TK-NAV-1..6`): Unified presentation stack depth bounds, u32
      screen ID validity, duplicate & sheet/alert z-order rejection, pop-event
      convergence, pop-to-root zero depth, and overflow-free deep-link decimal
      ID parsing.
    - Suite 3 (`TK-CAP-1..3`): Zero-mask capability denial, exact bitwise subset
      equivalence on non-negative fixnums, and attenuation monotonicity.
    - Suite 4 (`TK-CTRL-1..5`): Slider bounds/endpoints, global nearest-tick
      optimality with round-half-up ties, idempotence and monotonicity, exact
      opaque WCAG 2.1 Q8 contrast formula and Porter-Duff over-blending opacity,
      exact virtual grid row count, and one-shot pagination terminal consumption.
-/

set_option maxRecDepth 4096
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

namespace TouchKitExtractedProof

open AlienPrelude
open TouchKitExtracted

variable [AValModel]

-- ===========================================================================
-- Frozen Specification Predicates (mirrored verbatim in TouchKitExtractedContract.txt)
-- ===========================================================================

/-- Signed 61-bit Alien fixnum domain: `[-2^60, 2^60 - 1]`. -/
def inFix61 (n : Int) : Prop := -aFxHalf ≤ n ∧ n < aFxHalf

/-- Signed 59-bit AlienTouch mobile integer domain `I_MOB = [-2^58, 2^58 - 1]`. -/
def inIMob (n : Int) : Prop := -288230376151711744 ≤ n ∧ n ≤ 288230376151711743

/-- Well-formed field invariant for `CollapseState`. -/
def validCollapseFields (expH colH hoff fscr fmax ggen jgen : Int) : Prop :=
  0 ≤ colH ∧ colH ≤ expH ∧ expH ≤ 536870911 ∧
  0 ≤ hoff ∧ hoff ≤ expH - colH ∧
  0 ≤ fscr ∧ fscr ≤ fmax ∧ fmax ≤ 1099511627776 ∧
  inFix61 ggen ∧ inFix61 jgen

/-- Boxed `AVal` constructor for `CollapseState` over raw integer fields. -/
def mkCollapseAVal (expH colH hoff fscr fmax ggen jgen : Int) : AVal :=
  touch_kit_kernel_make_collapsestate
    (AVal.int expH) (AVal.int colH) (AVal.int hoff)
    (AVal.int fscr) (AVal.int fmax) (AVal.int ggen) (AVal.int jgen)

/-- Integer signum in `{-1, 0, 1}`. -/
def signInt (x : Int) : Int :=
  if x > 0 then 1 else if x < 0 then -1 else 0

/-- Permitted quantized ticks of a slider on `[lo, hi]` with stride `step`: `hi` or `lo + k*step <= hi`. -/
def sliderPermittedTick (lo hi step t : Int) : Prop :=
  t = hi ∨ (∃ k : Int, 0 ≤ k ∧ t = lo + k * step ∧ t ≤ hi)

/-- Exact WCAG 2.1 sRGB-to-linear half-ULP bound for channel `c ∈ [0, 255]` and Q16 integer `y`:
    `|y - 65535 * f_WCAG(c / 255)| ≤ 1/2`, expressed in exact integer arithmetic without reals
    (`65535 * (c / (255 * 12.92)) = 6425 * c / 323` for `c ≤ 10`, and
    `(c / 255 + 0.055) / 1.055 = (40 * c + 561) / 10761` raised to the 5th/12th power for `c ≥ 11`). -/
def wcagLinHalfUlp (c y : Int) : Prop :=
  0 ≤ y ∧ y ≤ 65535 ∧
  if c ≤ 10 then
    323 * (2 * y - 1) ≤ 2 * 6425 * c ∧ 2 * 6425 * c ≤ 323 * (2 * y + 1)
  else
    ((2 * y - 1) ^ 5) * (10761 ^ 12) ≤ ((2 * 65535) ^ 5) * ((40 * c + 561) ^ 12) ∧
    ((2 * 65535) ^ 5) * ((40 * c + 561) ^ 12) ≤ ((2 * y + 1) ^ 5) * (10761 ^ 12)

/-- Closed integer bracket `[val, val + 1]` for the scaled WCAG 2.1 linear channel
    `s * 65535 * f_WCAG(c / 255)` at `c ∈ [0, 255]` and `s > 0`:
    `val / s ≤ 65535 * f_WCAG(c / 255) ≤ (val + 1) / s`. At an exact integer boundary,
    both adjacent integers (`val` and `val + 1`) may qualify;
    `tk_ctrl_3_wcag_contrast_exact_formula` holds universally for any qualifying bracket. -/
def wcagChanFloor (c s val : Int) : Prop :=
  0 ≤ val ∧ val ≤ 65535 * s ∧
  if c ≤ 10 then
    323 * val ≤ 6425 * c * s ∧ 6425 * c * s ≤ 323 * (val + 1)
  else
    (val ^ 5) * (10761 ^ 12) ≤ ((65535 * s) ^ 5) * ((40 * c + 561) ^ 12) ∧
    ((65535 * s) ^ 5) * ((40 * c + 561) ^ 12) ≤ ((val + 1) ^ 5) * (10761 ^ 12)

-- ===========================================================================
-- Private 61-bit Fixnum, Bitwise & Struct-Accessor Lemmas
-- ===========================================================================

private theorem inFix61_of_imob {n : Int} (h : inIMob n) : inFix61 n := by
  unfold inFix61 aFxHalf
  unfold inIMob at h
  omega

private theorem isFix_of_inFix61 {n : Int} (h : inFix61 n) : aIsFix n = true := by
  unfold inFix61 aFxHalf at h
  simp only [aIsFix, decide_eq_true_eq]
  omega

private theorem in61_of_inFix61 {n : Int} (h : inFix61 n) : aIn61 (AVal.int n) = true := by
  unfold inFix61 aFxHalf at h
  simp only [aIn61, decide_eq_true_eq]
  omega

private theorem aGuard_true (v : AVal) : aGuard true v = v := rfl

private theorem aGuardTy_true (x v : AVal) : aGuardTy true x v = v := rfl

private theorem ret61_of_inFix61 {n : Int} (h : inFix61 n) : aRet61 (AVal.int n) = AVal.int n := by
  unfold aRet61
  rw [in61_of_inFix61 h]
  rfl

private theorem fxWrap_eq {n : Int} (h : inFix61 n) : aFxWrap n = n :=
  aFxWrap_of_bounds h.1 h.2

private theorem fxWrap_nat {n : Nat} (hn : n < 1152921504606846976) :
    aFxWrap (n : Int) = (n : Int) :=
  aFxWrap_of_bounds (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)

private theorem fxAddInt_eq {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a + b)) :
    aFxAddInt a b = a + b := by
  simp only [aFxAddInt, fxWrap_eq ha, fxWrap_eq hb, fxWrap_eq hab]

private theorem fxSubInt_eq {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a - b)) :
    aFxSubInt a b = a - b := by
  simp only [aFxSubInt, fxWrap_eq ha, fxWrap_eq hb, fxWrap_eq hab]

private theorem fxMulInt_eq {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a * b)) :
    aFxMulInt a b = a * b := by
  simp only [aFxMulInt, fxWrap_eq ha, fxWrap_eq hb, fxWrap_eq hab]

private theorem fxDivInt_eq {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hb0 : b ≠ 0)
    (hq : inFix61 (Int.fdiv a b)) :
    aFxDivInt a b = Int.fdiv a b := by
  have hne : (b == 0) = false := by simp [hb0]
  simp only [aFxDivInt, fxWrap_eq ha, fxWrap_eq hb, hne, Bool.false_eq_true, ↓reduceIte, fxWrap_eq hq]

private theorem fxModInt_eq {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hb0 : b ≠ 0)
    (hr : inFix61 (Int.fmod a b)) :
    aFxModInt a b = Int.fmod a b := by
  have hne : (b == 0) = false := by simp [hb0]
  simp only [aFxModInt, fxWrap_eq ha, fxWrap_eq hb, hne, Bool.false_eq_true, ↓reduceIte, fxWrap_eq hr]

private theorem fxAdd_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a + b)) :
    aFxAdd (AVal.int a) (AVal.int b) = AVal.int (a + b) := by
  simp only [aFxAdd, isFix_of_inFix61 ha, isFix_of_inFix61 hb, Bool.and_self, ↓reduceIte, fxAddInt_eq ha hb hab]

private theorem fxSub_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a - b)) :
    aFxSub (AVal.int a) (AVal.int b) = AVal.int (a - b) := by
  simp only [aFxSub, isFix_of_inFix61 ha, isFix_of_inFix61 hb, Bool.and_self, ↓reduceIte, fxSubInt_eq ha hb hab]

private theorem fxMul_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a * b)) :
    aFxMul (AVal.int a) (AVal.int b) = AVal.int (a * b) := by
  simp only [aFxMul, isFix_of_inFix61 ha, isFix_of_inFix61 hb, Bool.and_self, ↓reduceIte, fxMulInt_eq ha hb hab]

private theorem fxDiv_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hb0 : b ≠ 0)
    (hq : inFix61 (Int.fdiv a b)) :
    aFxDiv (AVal.int a) (AVal.int b) = AVal.int (Int.fdiv a b) := by
  have hne : (b == 0) = false := by simp [hb0]
  simp only [aFxDiv, isFix_of_inFix61 ha, isFix_of_inFix61 hb, Bool.and_self, Bool.not_true,
    Bool.false_eq_true, ↓reduceIte, hne, fxWrap_eq hq]

private theorem fxMod_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hb0 : b ≠ 0)
    (hr : inFix61 (Int.fmod a b)) :
    aFxMod (AVal.int a) (AVal.int b) = AVal.int (Int.fmod a b) := by
  have hne : (b == 0) = false := by simp [hb0]
  simp only [aFxMod, isFix_of_inFix61 ha, isFix_of_inFix61 hb, Bool.and_self, Bool.not_true,
    Bool.false_eq_true, ↓reduceIte, hne, fxWrap_eq hr]

private theorem fxEq_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxEq (AVal.int a) (AVal.int b) = aBool (decide (a = b)) := by
  simp only [aFxEq, isFix_of_inFix61 ha, isFix_of_inFix61 hb, Bool.and_self, ↓reduceIte]

private theorem fxLt_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxLt (AVal.int a) (AVal.int b) = aBool (decide (a < b)) := by
  simp only [aFxLt, isFix_of_inFix61 ha, isFix_of_inFix61 hb, Bool.and_self, ↓reduceIte]

private theorem fxLe_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxLe (AVal.int a) (AVal.int b) = aBool (decide (a ≤ b)) := by
  simp only [aFxLe, isFix_of_inFix61 ha, isFix_of_inFix61 hb, Bool.and_self, ↓reduceIte]

private theorem fxGt_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxGt (AVal.int a) (AVal.int b) = aBool (decide (a > b)) := by
  simp only [aFxGt, isFix_of_inFix61 ha, isFix_of_inFix61 hb, Bool.and_self, ↓reduceIte]

private theorem fxGe_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxGe (AVal.int a) (AVal.int b) = aBool (decide (a ≥ b)) := by
  simp only [aFxGe, isFix_of_inFix61 ha, isFix_of_inFix61 hb, Bool.and_self, ↓reduceIte]

private theorem fxAnd_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxAnd (AVal.int a) (AVal.int b) = AVal.int (aFxAndInt a b) := by
  simp only [aFxAnd, isFix_of_inFix61 ha, isFix_of_inFix61 hb, Bool.and_self, ↓reduceIte]

private theorem fxOr_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxOr (AVal.int a) (AVal.int b) = AVal.int (aFxOrInt a b) := by
  simp only [aFxOr, isFix_of_inFix61 ha, isFix_of_inFix61 hb, Bool.and_self, ↓reduceIte]

private theorem fxShl_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxShl (AVal.int a) (AVal.int b) = AVal.int (aFxShlInt a b) := by
  simp only [aFxShl, isFix_of_inFix61 ha, isFix_of_inFix61 hb, Bool.and_self, ↓reduceIte]

private theorem fxShr_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxShr (AVal.int a) (AVal.int b) = AVal.int (aFxShrInt a b) := by
  simp only [aFxShr, isFix_of_inFix61 ha, isFix_of_inFix61 hb, Bool.and_self, ↓reduceIte]

private theorem fxWrap_inFix61 (n : Int) : inFix61 (aFxWrap n) := by
  unfold inFix61 aFxWrap aFxHalf aFxModVal
  dsimp only
  have h0 : 0 ≤ Int.emod n 2305843009213693952 := Int.emod_nonneg n (by omega)
  have h1 : Int.emod n 2305843009213693952 < 2305843009213693952 := Int.emod_lt_of_pos n (by omega)
  split <;> omega

private theorem fxAndInt_inFix61 (a b : Int) : inFix61 (aFxAndInt a b) := fxWrap_inFix61 _
private theorem fxOrInt_inFix61 (a b : Int) : inFix61 (aFxOrInt a b) := fxWrap_inFix61 _
private theorem fxShlInt_inFix61 (a b : Int) : inFix61 (aFxShlInt a b) := fxWrap_inFix61 _
private theorem fxShrInt_inFix61 (a b : Int) : inFix61 (aFxShrInt a b) := fxWrap_inFix61 _

private theorem fxAndInt_nat {a b : Nat} (ha : a < 1152921504606846976) (hb : b < 1152921504606846976) :
    aFxAndInt (a : Int) (b : Int) = ((a &&& b : Nat) : Int) := by
  unfold aFxAndInt
  have hma : Int.emod (a : Int) aFxModVal = (a : Int) :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  have hmb : Int.emod (b : Int) aFxModVal = (b : Int) :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  simp only [hma, hmb, Int.toNat_natCast, Int.ofNat_eq_natCast]
  have hle : (a &&& b) ≤ a := Nat.and_le_left
  exact fxWrap_nat (by omega)

private theorem fxOrInt_nat {a b : Nat} (ha : a < 4294967296) (hb : b < 4294967296) :
    aFxOrInt (a : Int) (b : Int) = ((a ||| b : Nat) : Int) := by
  unfold aFxOrInt
  have hma : Int.emod (a : Int) aFxModVal = (a : Int) :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  have hmb : Int.emod (b : Int) aFxModVal = (b : Int) :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  simp only [hma, hmb, Int.toNat_natCast, Int.ofNat_eq_natCast]
  have hlt : (a ||| b) < 4294967296 := Nat.or_lt_two_pow (n := 32) ha hb
  exact fxWrap_nat (by omega)

private theorem fxShlInt_nat {a s : Nat} (hs : s < 32) (hlt : a * 2 ^ s < 4294967296) :
    aFxShlInt (a : Int) (s : Int) = ((a * 2 ^ s : Nat) : Int) := by
  unfold aFxShlInt
  have ha : a < 4294967296 := by
    have hpow : 1 ≤ 2 ^ s := Nat.one_le_two_pow
    have hmul : a * 1 ≤ a * 2 ^ s := Nat.mul_le_mul_left a hpow
    omega
  have hws : aFxWrap (s : Int) = (s : Int) := fxWrap_nat (by omega)
  have hms : Int.emod (s : Int) 64 = (s : Int) := Int.emod_eq_of_lt (by omega) (by omega)
  have hma : Int.emod (a : Int) aFxModVal = (a : Int) :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  simp only [hws, hms, hma, Int.toNat_natCast, Int.ofNat_eq_natCast, Nat.shiftLeft_eq]
  exact fxWrap_nat (by omega)

private theorem fxAndInt_mask255_bounds (x : Int) :
    0 ≤ aFxAndInt x 255 ∧ aFxAndInt x 255 ≤ 255 := by
  unfold aFxAndInt
  have hm : Int.emod 255 aFxModVal = 255 := Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  rw [hm, Int.ofNat_eq_natCast]
  have hle : ((Int.emod x aFxModVal).toNat &&& (255 : Int).toNat) ≤ 255 := by
    have hr : ((Int.emod x aFxModVal).toNat &&& (255 : Int).toNat) ≤ (255 : Int).toNat := Nat.and_le_right
    omega
  have hwr := fxWrap_nat (n := (Int.emod x aFxModVal).toNat &&& (255 : Int).toNat) (by omega)
  rw [hwr]
  omega

private theorem aval_clamp_eq {x lo hi : Int} (hx : inFix61 x) (hlo : inFix61 lo) (hhi : inFix61 hi) :
    touch_proto_ids_am_clamp_i64 (AVal.int x) (AVal.int lo) (AVal.int hi) =
      AVal.int (touch_proto_ids_am_clamp_i64_typed x lo hi) := by
  unfold touch_proto_ids_am_clamp_i64 touch_proto_ids_am_clamp_i64_typed
  rw [in61_of_inFix61 hx, in61_of_inFix61 hlo, in61_of_inFix61 hhi]
  simp only [aGuard_true, aLt, aGt, aTruth_aBool]
  by_cases h1 : x < lo
  · simp only [h1, decide_true, ↓reduceIte, ↓reduceDIte, ret61_of_inFix61 hlo]
  · simp only [h1, decide_false, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte]
    by_cases h2 : x > hi
    · simp only [h2, decide_true, ↓reduceIte, ↓reduceDIte, ret61_of_inFix61 hhi]
    · simp only [h2, decide_false, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, ret61_of_inFix61 hx]

private theorem clamp_bounds {x lo hi : Int} (h : lo ≤ hi) :
    lo ≤ touch_proto_ids_am_clamp_i64_typed x lo hi ∧
    touch_proto_ids_am_clamp_i64_typed x lo hi ≤ hi := by
  unfold touch_proto_ids_am_clamp_i64_typed
  split <;> (try split) <;> omega

private theorem clamp_inFix61 {x lo hi : Int} (hlo : inFix61 lo) (hhi : inFix61 hi) (hle : lo ≤ hi) :
    inFix61 (touch_proto_ids_am_clamp_i64_typed x lo hi) := by
  have hb := clamp_bounds (x := x) hle
  unfold inFix61 at hlo hhi ⊢
  omega

private theorem mkCollapseAVal_vec {expH colH hoff fscr fmax ggen jgen : Int}
    (he : inFix61 expH) (hc : inFix61 colH) (hh : inFix61 hoff)
    (hf : inFix61 fscr) (hm : inFix61 fmax) (hg : inFix61 ggen) (hj : inFix61 jgen) :
    mkCollapseAVal expH colH hoff fscr fmax ggen jgen =
      AVal.vec [AVal.sym "__struct_touch_kit.kernel/collapsestate",
        AVal.int expH, AVal.int colH, AVal.int hoff,
        AVal.int fscr, AVal.int fmax, AVal.int ggen, AVal.int jgen] := by
  unfold mkCollapseAVal touch_kit_kernel_make_collapsestate
  rw [in61_of_inFix61 he, in61_of_inFix61 hc, in61_of_inFix61 hh,
      in61_of_inFix61 hf, in61_of_inFix61 hm, in61_of_inFix61 hg, in61_of_inFix61 hj]
  rfl

private theorem isBoxed_mkCollapseAVal {expH colH hoff fscr fmax ggen jgen : Int}
    (he : inFix61 expH) (hc : inFix61 colH) (hh : inFix61 hoff)
    (hf : inFix61 fscr) (hm : inFix61 fmax) (hg : inFix61 ggen) (hj : inFix61 jgen) :
    aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7
      (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) = true := by
  rw [mkCollapseAVal_vec he hc hh hf hm hg hj]
  rfl

private theorem isBoxed_make_collapsestep {expH colH hoff fscr fmax ggen jgen c h f dr ds : Int}
    (he : inFix61 expH) (hc : inFix61 colH) (hh : inFix61 hoff)
    (hf : inFix61 fscr) (hm : inFix61 fmax) (hg : inFix61 ggen) (hj : inFix61 jgen)
    (hco : inFix61 c) (hhd : inFix61 h) (hfd : inFix61 f) (hdr : inFix61 dr) (hds : inFix61 ds) :
    aIsBoxedStruct "__struct_touch_kit.kernel/collapsestep" 6
      (touch_kit_kernel_make_collapsestep (mkCollapseAVal expH colH hoff fscr fmax ggen jgen)
        (AVal.int c) (AVal.int h) (AVal.int f) (AVal.int dr) (AVal.int ds)) = true := by
  unfold touch_kit_kernel_make_collapsestep
  rw [isBoxed_mkCollapseAVal he hc hh hf hm hg hj,
      in61_of_inFix61 hco, in61_of_inFix61 hhd, in61_of_inFix61 hfd,
      in61_of_inFix61 hdr, in61_of_inFix61 hds]
  rfl

private theorem cs_accessors {expH colH hoff fscr fmax ggen jgen : Int}
    (he : inFix61 expH) (hc : inFix61 colH) (hh : inFix61 hoff)
    (hf : inFix61 fscr) (hm : inFix61 fmax) (hg : inFix61 ggen) (hj : inFix61 jgen) :
    let st := mkCollapseAVal expH colH hoff fscr fmax ggen jgen
    touch_kit_kernel_collapsestate_expanded_h_q4 st = AVal.int expH ∧
    touch_kit_kernel_collapsestate_collapsed_h_q4 st = AVal.int colH ∧
    touch_kit_kernel_collapsestate_header_offset_q4 st = AVal.int hoff ∧
    touch_kit_kernel_collapsestate_feed_scroll_q4 st = AVal.int fscr ∧
    touch_kit_kernel_collapsestate_max_feed_scroll_q4 st = AVal.int fmax ∧
    touch_kit_kernel_collapsestate_geom_gen st = AVal.int ggen ∧
    touch_kit_kernel_collapsestate_jump_gen st = AVal.int jgen := by
  intro st
  have hvec : st = AVal.vec [AVal.sym "__struct_touch_kit.kernel/collapsestate",
      AVal.int expH, AVal.int colH, AVal.int hoff,
      AVal.int fscr, AVal.int fmax, AVal.int ggen, AVal.int jgen] :=
    mkCollapseAVal_vec he hc hh hf hm hg hj
  rw [hvec]
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold touch_kit_kernel_collapsestate_expanded_h_q4; exact ret61_of_inFix61 he
  · unfold touch_kit_kernel_collapsestate_collapsed_h_q4; exact ret61_of_inFix61 hc
  · unfold touch_kit_kernel_collapsestate_header_offset_q4; exact ret61_of_inFix61 hh
  · unfold touch_kit_kernel_collapsestate_feed_scroll_q4; exact ret61_of_inFix61 hf
  · unfold touch_kit_kernel_collapsestate_max_feed_scroll_q4; exact ret61_of_inFix61 hm
  · unfold touch_kit_kernel_collapsestate_geom_gen; exact ret61_of_inFix61 hg
  · unfold touch_kit_kernel_collapsestate_jump_gen; exact ret61_of_inFix61 hj

private theorem cs_with_eq {expH colH hoff fscr fmax ggen jgen hoff' fscr' : Int}
    (he : inFix61 expH) (hc : inFix61 colH) (hh : inFix61 hoff)
    (hf : inFix61 fscr) (hm : inFix61 fmax) (hg : inFix61 ggen) (hj : inFix61 jgen)
    (hh' : inFix61 hoff') (hf' : inFix61 fscr') :
    touch_kit_kernel_cs_with (mkCollapseAVal expH colH hoff fscr fmax ggen jgen)
      (AVal.int hoff') (AVal.int fscr') =
      mkCollapseAVal expH colH hoff' fscr' fmax ggen jgen := by
  have hacc := cs_accessors he hc hh hf hm hg hj
  unfold touch_kit_kernel_cs_with
  rw [isBoxed_mkCollapseAVal he hc hh hf hm hg hj,
      in61_of_inFix61 hh', in61_of_inFix61 hf',
      aGuardTy_true, aGuard_true, aGuard_true,
      hacc.1, hacc.2.1, hacc.2.2.2.2.1, hacc.2.2.2.2.2.1, hacc.2.2.2.2.2.2]
  change (let __xal_ret := mkCollapseAVal expH colH hoff' fscr' fmax ggen jgen
          aGuardTy (aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7 __xal_ret) __xal_ret __xal_ret) = _
  dsimp only
  rw [isBoxed_mkCollapseAVal he hc hh' hf' hm hg hj, aGuardTy_true]

-- ===========================================================================
-- Private Master Characterization of `collapse-step`
-- ===========================================================================

private theorem collapse_step_master
    (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen)
    (hd : inIMob delta) :
    let st := mkCollapseAVal expH colH hoff fscr fmax ggen jgen
    let span := expH - colH
    (delta = 0 →
      touch_kit_kernel_collapse_step st (AVal.int delta) =
        touch_kit_kernel_make_collapsestep st (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0)) ∧
    (0 < delta → hoff < span →
      let hStep := if delta ≤ span - hoff then delta else span - hoff
      touch_kit_kernel_collapse_step st (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH (hoff + hStep) fscr fmax ggen jgen)
          (AVal.int 1) (AVal.int hStep) (AVal.int 0) (AVal.int (delta - hStep)) (AVal.int 0)) ∧
    (0 < delta → hoff = span → fscr < fmax →
      let fStep := if delta ≤ fmax - fscr then delta else fmax - fscr
      touch_kit_kernel_collapse_step st (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH hoff (fscr + fStep) fmax ggen jgen)
          (AVal.int 2) (AVal.int 0) (AVal.int fStep) (AVal.int 0) (AVal.int (delta - fStep))) ∧
    (0 < delta → hoff = span → fscr = fmax →
      touch_kit_kernel_collapse_step st (AVal.int delta) =
        touch_kit_kernel_make_collapsestep st (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int delta)) ∧
    (delta < 0 → 0 < fscr →
      let fStep := if delta ≥ -fscr then delta else -fscr
      touch_kit_kernel_collapse_step st (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH hoff (fscr + fStep) fmax ggen jgen)
          (AVal.int 2) (AVal.int 0) (AVal.int fStep) (AVal.int (delta - fStep)) (AVal.int 0)) ∧
    (delta < 0 → fscr = 0 → 0 < hoff →
      let hStep := if delta ≥ -hoff then delta else -hoff
      touch_kit_kernel_collapse_step st (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH (hoff + hStep) fscr fmax ggen jgen)
          (AVal.int 1) (AVal.int hStep) (AVal.int 0) (AVal.int 0) (AVal.int (delta - hStep))) ∧
    (delta < 0 → fscr = 0 → hoff = 0 →
      touch_kit_kernel_collapse_step st (AVal.int delta) =
        touch_kit_kernel_make_collapsestep st (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int delta)) := by
  rcases hv with ⟨hcol0, hcolExp, hexpMax, hhoff0, hhoffSpan, hfscr0, hfscrMax, hfmaxMax, hgg, hjg⟩
  have he : inFix61 expH := by unfold inFix61 aFxHalf; omega
  have hc : inFix61 colH := by unfold inFix61 aFxHalf; omega
  have hh : inFix61 hoff := by unfold inFix61 aFxHalf; omega
  have hf : inFix61 fscr := by unfold inFix61 aFxHalf; omega
  have hm : inFix61 fmax := by unfold inFix61 aFxHalf; omega
  have hd61 : inFix61 delta := inFix61_of_imob hd
  have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
  have h1 : inFix61 1 := by unfold inFix61 aFxHalf; omega
  have h2 : inFix61 2 := by unfold inFix61 aFxHalf; omega
  have hspan : inFix61 (expH - colH) := by unfold inFix61 aFxHalf; omega
  have hacc := cs_accessors he hc hh hf hm hgg hjg
  have hcn : touch_kit_kernel_consume_none = AVal.int 0 := rfl
  have hch : touch_kit_kernel_consume_header = AVal.int 1 := rfl
  have hcf : touch_kit_kernel_consume_feed = AVal.int 2 := rfl
  have hopen : ∀ (rhs : AVal),
      (aIsBoxedStruct "__struct_touch_kit.kernel/collapsestep" 6 rhs = true) →
      aGuardTy (aIsBoxedStruct "__struct_touch_kit.kernel/collapsestep" 6 rhs) rhs rhs = rhs := by
    intro rhs hbox; rw [hbox]; rfl
  have hunf :
      touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
        let ret :=
          if decide (delta = 0) = true then
            touch_kit_kernel_make_collapsestep (mkCollapseAVal expH colH hoff fscr fmax ggen jgen)
              (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0)
          else if decide (delta > 0) = true then
            let rem_h := (expH - colH) - hoff
            if decide (rem_h > 0) = true then
              let h_step := if decide (delta ≤ rem_h) = true then delta else rem_h
              touch_kit_kernel_make_collapsestep
                (touch_kit_kernel_cs_with (mkCollapseAVal expH colH hoff fscr fmax ggen jgen)
                  (aFxAdd (AVal.int hoff) (AVal.int h_step)) (AVal.int fscr))
                (AVal.int 1) (AVal.int h_step) (AVal.int 0)
                (aFxSub (AVal.int delta) (AVal.int h_step)) (AVal.int 0)
            else
              let rem_f := fmax - fscr
              if decide (rem_f > 0) = true then
                let f_step := if decide (delta ≤ rem_f) = true then delta else rem_f
                touch_kit_kernel_make_collapsestep
                  (touch_kit_kernel_cs_with (mkCollapseAVal expH colH hoff fscr fmax ggen jgen)
                    (AVal.int hoff) (aFxAdd (AVal.int fscr) (AVal.int f_step)))
                  (AVal.int 2) (AVal.int 0) (AVal.int f_step) (AVal.int 0)
                  (aFxSub (AVal.int delta) (AVal.int f_step))
              else
                touch_kit_kernel_make_collapsestep (mkCollapseAVal expH colH hoff fscr fmax ggen jgen)
                  (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int delta)
          else if decide (fscr > 0) = true then
            let neg_f := 0 - fscr
            let f_step := if decide (delta ≥ neg_f) = true then delta else neg_f
            touch_kit_kernel_make_collapsestep
              (touch_kit_kernel_cs_with (mkCollapseAVal expH colH hoff fscr fmax ggen jgen)
                (AVal.int hoff) (aFxAdd (AVal.int fscr) (AVal.int f_step)))
              (AVal.int 2) (AVal.int 0) (AVal.int f_step)
              (aFxSub (AVal.int delta) (AVal.int f_step)) (AVal.int 0)
          else if decide (hoff > 0) = true then
            let neg_h := 0 - hoff
            let h_step := if decide (delta ≥ neg_h) = true then delta else neg_h
            touch_kit_kernel_make_collapsestep
              (touch_kit_kernel_cs_with (mkCollapseAVal expH colH hoff fscr fmax ggen jgen)
                (aFxAdd (AVal.int hoff) (AVal.int h_step)) (AVal.int fscr))
              (AVal.int 1) (AVal.int h_step) (AVal.int 0) (AVal.int 0)
              (aFxSub (AVal.int delta) (AVal.int h_step))
          else
            touch_kit_kernel_make_collapsestep (mkCollapseAVal expH colH hoff fscr fmax ggen jgen)
              (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int delta)
        aGuardTy (aIsBoxedStruct "__struct_touch_kit.kernel/collapsestep" 6 ret) ret ret := by
    have hremh : inFix61 ((expH - colH) - hoff) := by unfold inFix61 aFxHalf; omega
    have hremf : inFix61 (fmax - fscr) := by unfold inFix61 aFxHalf; omega
    have hnegf : inFix61 (0 - fscr) := by unfold inFix61 aFxHalf; omega
    have hnegh : inFix61 (0 - hoff) := by unfold inFix61 aFxHalf; omega
    unfold touch_kit_kernel_collapse_step
    rw [isBoxed_mkCollapseAVal he hc hh hf hm hgg hjg, in61_of_inFix61 hd61,
        aGuardTy_true, aGuard_true,
        hacc.1, hacc.2.1, hacc.2.2.1, hacc.2.2.2.1, hacc.2.2.2.2.1,
        fxSub_aval he hc hspan]
    dsimp only
    rw [fxEq_aval hd61 h0, fxGt_aval hd61 h0,
        fxSub_aval hspan hh hremh,
        fxGt_aval hremh h0, fxLe_aval hd61 hremh,
        fxSub_aval hm hf hremf,
        fxGt_aval hremf h0, fxLe_aval hd61 hremf,
        fxGt_aval hf h0, fxSub_aval h0 hf hnegf,
        fxGe_aval hd61 hnegf,
        fxGt_aval hh h0, fxSub_aval h0 hh hnegh,
        fxGe_aval hd61 hnegh, hcn, hch, hcf]
    simp only [aTruth_aBool]
    have hite : ∀ {P : Prop} [Decidable P] (x y : Int),
        (if decide P = true then AVal.int x else AVal.int y) =
          AVal.int (if decide P = true then x else y) := by
      intro P _ x y; by_cases h : P <;> simp [h]
    simp only [hite]
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hdz
    rw [hunf]; dsimp only
    simp only [hdz, decide_true, ↓reduceIte]
    exact hopen _ (isBoxed_make_collapsestep he hc hh hf hm hgg hjg h0 h0 h0 h0 h0)
  · intro hdp hlt
    have hdz : ¬ (delta = 0) := by omega
    have hrh : (expH - colH) - hoff > 0 := by omega
    let hStep := if delta ≤ (expH - colH) - hoff then delta else (expH - colH) - hoff
    have hhs61 : inFix61 hStep := by unfold inFix61 aFxHalf; dsimp only [hStep]; split <;> omega
    have hhp61 : inFix61 (hoff + hStep) := by unfold inFix61 aFxHalf; dsimp only [hStep]; split <;> omega
    have hrem61 : inFix61 (delta - hStep) := by
      unfold inFix61 aFxHalf; unfold inIMob at hd; dsimp only [hStep]; split <;> omega
    have hstep_dec : (if decide (delta ≤ (expH - colH) - hoff) = true then delta else (expH - colH) - hoff) = hStep := by
      dsimp only [hStep]; by_cases h : delta ≤ (expH - colH) - hoff <;> simp [h]
    rw [hunf]; dsimp only
    simp only [hdz, hdp, hrh, decide_false, decide_true, Bool.false_eq_true, ↓reduceIte, hstep_dec]
    rw [fxAdd_aval hh hhs61 hhp61, cs_with_eq he hc hh hf hm hgg hjg hhp61 hf,
        fxSub_aval hd61 hhs61 hrem61]
    exact hopen _ (isBoxed_make_collapsestep he hc hhp61 hf hm hgg hjg h1 hhs61 h0 hrem61 h0)
  · intro hdp heq hflt
    have hdz : ¬ (delta = 0) := by omega
    have hrh : ¬ ((expH - colH) - hoff > 0) := by omega
    have hrf : fmax - fscr > 0 := by omega
    let fStep := if delta ≤ fmax - fscr then delta else fmax - fscr
    have hfs61 : inFix61 fStep := by unfold inFix61 aFxHalf; dsimp only [fStep]; split <;> omega
    have hfp61 : inFix61 (fscr + fStep) := by unfold inFix61 aFxHalf; dsimp only [fStep]; split <;> omega
    have hdis61 : inFix61 (delta - fStep) := by
      unfold inFix61 aFxHalf; unfold inIMob at hd; dsimp only [fStep]; split <;> omega
    have hstep_dec : (if decide (delta ≤ fmax - fscr) = true then delta else fmax - fscr) = fStep := by
      dsimp only [fStep]; by_cases h : delta ≤ fmax - fscr <;> simp [h]
    rw [hunf]; dsimp only
    simp only [hdz, hdp, hrh, hrf, decide_false, decide_true, Bool.false_eq_true, ↓reduceIte, hstep_dec]
    rw [fxAdd_aval hf hfs61 hfp61, cs_with_eq he hc hh hf hm hgg hjg hh hfp61,
        fxSub_aval hd61 hfs61 hdis61]
    exact hopen _ (isBoxed_make_collapsestep he hc hh hfp61 hm hgg hjg h2 h0 hfs61 h0 hdis61)
  · intro hdp heq hfeq
    have hdz : ¬ (delta = 0) := by omega
    have hrh : ¬ ((expH - colH) - hoff > 0) := by omega
    have hrf : ¬ (fmax - fscr > 0) := by omega
    rw [hunf]; dsimp only
    simp only [hdz, hdp, hrh, hrf, decide_false, decide_true, Bool.false_eq_true, ↓reduceIte]
    exact hopen _ (isBoxed_make_collapsestep he hc hh hf hm hgg hjg h0 h0 h0 h0 hd61)
  · intro hdn hfp
    have hdz : ¬ (delta = 0) := by omega
    have hdp : ¬ (delta > 0) := by omega
    let fStep := if delta ≥ -fscr then delta else -fscr
    have hneg_eq : (0 : Int) - fscr = -fscr := by omega
    have hfs61 : inFix61 fStep := by unfold inFix61 aFxHalf; dsimp only [fStep]; split <;> omega
    have hfp61 : inFix61 (fscr + fStep) := by unfold inFix61 aFxHalf; dsimp only [fStep]; split <;> omega
    have hrem61 : inFix61 (delta - fStep) := by
      unfold inFix61 aFxHalf; unfold inIMob at hd; dsimp only [fStep]; split <;> omega
    have hstep_dec : (if decide (delta ≥ -fscr) = true then delta else -fscr) = fStep := by
      dsimp only [fStep]; by_cases h : delta ≥ -fscr <;> simp [h]
    rw [hunf]; dsimp only
    simp only [hdz, hdp, hfp, hneg_eq, decide_false, decide_true, Bool.false_eq_true, ↓reduceIte, hstep_dec]
    rw [fxAdd_aval hf hfs61 hfp61, cs_with_eq he hc hh hf hm hgg hjg hh hfp61,
        fxSub_aval hd61 hfs61 hrem61]
    exact hopen _ (isBoxed_make_collapsestep he hc hh hfp61 hm hgg hjg h2 h0 hfs61 hrem61 h0)
  · intro hdn hfz hhp
    have hdz : ¬ (delta = 0) := by omega
    have hdp : ¬ (delta > 0) := by omega
    have hfp : ¬ (fscr > 0) := by omega
    let hStep := if delta ≥ -hoff then delta else -hoff
    have hneg_eq : (0 : Int) - hoff = -hoff := by omega
    have hhs61 : inFix61 hStep := by unfold inFix61 aFxHalf; dsimp only [hStep]; split <;> omega
    have hhp61 : inFix61 (hoff + hStep) := by unfold inFix61 aFxHalf; dsimp only [hStep]; split <;> omega
    have hdis61 : inFix61 (delta - hStep) := by
      unfold inFix61 aFxHalf; unfold inIMob at hd; dsimp only [hStep]; split <;> omega
    have hstep_dec : (if decide (delta ≥ -hoff) = true then delta else -hoff) = hStep := by
      dsimp only [hStep]; by_cases h : delta ≥ -hoff <;> simp [h]
    rw [hunf]; dsimp only
    simp only [hdz, hdp, hfp, hhp, hneg_eq, decide_false, decide_true, Bool.false_eq_true, ↓reduceIte, hstep_dec]
    rw [fxAdd_aval hh hhs61 hhp61, cs_with_eq he hc hh hf hm hgg hjg hhp61 hf,
        fxSub_aval hd61 hhs61 hdis61]
    exact hopen _ (isBoxed_make_collapsestep he hc hhp61 hf hm hgg hjg h1 hhs61 h0 h0 hdis61)
  · intro hdn hfz hhz
    have hdz : ¬ (delta = 0) := by omega
    have hdp : ¬ (delta > 0) := by omega
    have hfp : ¬ (fscr > 0) := by omega
    have hhp : ¬ (hoff > 0) := by omega
    rw [hunf]; dsimp only
    simp only [hdz, hdp, hfp, hhp, decide_false, Bool.false_eq_true, ↓reduceIte]
    exact hopen _ (isBoxed_make_collapsestep he hc hh hf hm hgg hjg h0 h0 h0 h0 hd61)

private theorem collapse_step_summary
    (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen)
    (hd : inIMob delta) :
    ∃ hoff' fscr' c h f defRem disc : Int,
      touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH hoff' fscr' fmax ggen jgen)
          (AVal.int c) (AVal.int h) (AVal.int f) (AVal.int defRem) (AVal.int disc) ∧
      validCollapseFields expH colH hoff' fscr' fmax ggen jgen ∧
      (h = 0 ∨ f = 0) ∧
      (c = 0 → h = 0 ∧ f = 0) ∧
      (c = 1 → f = 0) ∧
      (c = 2 → h = 0) ∧
      h + f + defRem + disc = delta ∧
      hoff' = hoff + h ∧
      fscr' = fscr + f ∧
      inIMob h ∧ inIMob f ∧ inIMob defRem ∧ inIMob disc ∧
      inIMob hoff' ∧ inIMob fscr' ∧
      (signInt (h + f) = 0 ∨ signInt (h + f) = signInt delta) ∧
      (c ≠ 0 → signInt (h + f) = signInt delta) := by
  have hm := collapse_step_master expH colH hoff fscr fmax ggen jgen delta hv hd
  rcases hv with ⟨hcol0, hcolExp, hexpMax, hhoff0, hhoffSpan, hfscr0, hfscrMax, hfmaxMax, hgg, hjg⟩
  unfold inIMob at hd
  by_cases hdz : delta = 0
  · refine ⟨hoff, fscr, 0, 0, 0, 0, 0, hm.1 hdz,
      ⟨hcol0, hcolExp, hexpMax, hhoff0, hhoffSpan, hfscr0, hfscrMax, hfmaxMax, hgg, hjg⟩,
      Or.inl rfl, fun _ => ⟨rfl, rfl⟩, by omega, by omega, by omega, by omega, by omega,
      by unfold inIMob; omega, by unfold inIMob; omega, by unfold inIMob; omega, by unfold inIMob; omega,
      by unfold inIMob; omega, by unfold inIMob; omega,
      Or.inl rfl, by omega⟩
  · by_cases hdp : 0 < delta
    · by_cases hlt : hoff < expH - colH
      · let hStep := if delta ≤ (expH - colH) - hoff then delta else (expH - colH) - hoff
        have hstep_b : 0 < hStep ∧ hStep ≤ delta ∧ hoff + hStep ≤ expH - colH := by
          dsimp only [hStep]; split <;> omega
        refine ⟨hoff + hStep, fscr, 1, hStep, 0, delta - hStep, 0, hm.2.1 hdp hlt,
          ⟨hcol0, hcolExp, hexpMax, by omega, by omega, hfscr0, hfscrMax, hfmaxMax, hgg, hjg⟩,
          Or.inr rfl, by omega, fun _ => rfl, by omega, by omega, by omega, by omega,
          by unfold inIMob; omega, by unfold inIMob; omega, by unfold inIMob; omega, by unfold inIMob; omega,
          by unfold inIMob; omega, by unfold inIMob; omega,
          Or.inr (by unfold signInt; split <;> (try split) <;> omega),
          fun _ => by unfold signInt; split <;> (try split) <;> omega⟩
      · have heq : hoff = expH - colH := by omega
        by_cases hflt : fscr < fmax
        · let fStep := if delta ≤ fmax - fscr then delta else fmax - fscr
          have hfstep_b : 0 < fStep ∧ fStep ≤ delta ∧ fscr + fStep ≤ fmax := by
            dsimp only [fStep]; split <;> omega
          refine ⟨hoff, fscr + fStep, 2, 0, fStep, 0, delta - fStep, hm.2.2.1 hdp heq hflt,
            ⟨hcol0, hcolExp, hexpMax, hhoff0, hhoffSpan, by omega, by omega, hfmaxMax, hgg, hjg⟩,
            Or.inl rfl, by omega, by omega, fun _ => rfl, by omega, by omega, by omega,
            by unfold inIMob; omega, by unfold inIMob; omega, by unfold inIMob; omega, by unfold inIMob; omega,
            by unfold inIMob; omega, by unfold inIMob; omega,
            Or.inr (by unfold signInt; split <;> (try split) <;> omega),
            fun _ => by unfold signInt; split <;> (try split) <;> omega⟩
        · have hfeq : fscr = fmax := by omega
          refine ⟨hoff, fscr, 0, 0, 0, 0, delta, hm.2.2.2.1 hdp heq hfeq,
            ⟨hcol0, hcolExp, hexpMax, hhoff0, hhoffSpan, hfscr0, hfscrMax, hfmaxMax, hgg, hjg⟩,
            Or.inl rfl, fun _ => ⟨rfl, rfl⟩, by omega, by omega, by omega, by omega, by omega,
            by unfold inIMob; omega, by unfold inIMob; omega, by unfold inIMob; omega, by unfold inIMob; omega,
            by unfold inIMob; omega, by unfold inIMob; omega,
            Or.inl rfl, by omega⟩
    · have hdn : delta < 0 := by omega
      by_cases hfp : 0 < fscr
      · let fStep := if delta ≥ -fscr then delta else -fscr
        have hfstep_b : fStep < 0 ∧ delta ≤ fStep ∧ 0 ≤ fscr + fStep := by
          dsimp only [fStep]; split <;> omega
        refine ⟨hoff, fscr + fStep, 2, 0, fStep, delta - fStep, 0, hm.2.2.2.2.1 hdn hfp,
          ⟨hcol0, hcolExp, hexpMax, hhoff0, hhoffSpan, by omega, by omega, hfmaxMax, hgg, hjg⟩,
          Or.inl rfl, by omega, by omega, fun _ => rfl, by omega, by omega, by omega,
          by unfold inIMob; omega, by unfold inIMob; omega, by unfold inIMob; omega, by unfold inIMob; omega,
          by unfold inIMob; omega, by unfold inIMob; omega,
          Or.inr (by unfold signInt; split <;> (try split) <;> omega),
          fun _ => by unfold signInt; split <;> (try split) <;> omega⟩
      · have hfz : fscr = 0 := by omega
        by_cases hhp : 0 < hoff
        · let hStep := if delta ≥ -hoff then delta else -hoff
          have hhstep_b : hStep < 0 ∧ delta ≤ hStep ∧ 0 ≤ hoff + hStep := by
            dsimp only [hStep]; split <;> omega
          refine ⟨hoff + hStep, fscr, 1, hStep, 0, 0, delta - hStep, hm.2.2.2.2.2.1 hdn hfz hhp,
            ⟨hcol0, hcolExp, hexpMax, by omega, by omega, hfscr0, hfscrMax, hfmaxMax, hgg, hjg⟩,
            Or.inr rfl, by omega, fun _ => rfl, by omega, by omega, by omega, by omega,
            by unfold inIMob; omega, by unfold inIMob; omega, by unfold inIMob; omega, by unfold inIMob; omega,
            by unfold inIMob; omega, by unfold inIMob; omega,
            Or.inr (by unfold signInt; split <;> (try split) <;> omega),
            fun _ => by unfold signInt; split <;> (try split) <;> omega⟩
        · have hhz : hoff = 0 := by omega
          refine ⟨hoff, fscr, 0, 0, 0, 0, delta, hm.2.2.2.2.2.2 hdn hfz hhz,
            ⟨hcol0, hcolExp, hexpMax, hhoff0, hhoffSpan, hfscr0, hfscrMax, hfmaxMax, hgg, hjg⟩,
            Or.inl rfl, fun _ => ⟨rfl, rfl⟩, by omega, by omega, by omega, by omega, by omega,
            by unfold inIMob; omega, by unfold inIMob; omega, by unfold inIMob; omega, by unfold inIMob; omega,
            by unfold inIMob; omega, by unfold inIMob; omega,
            Or.inl rfl, by omega⟩

private theorem collapse_expand_explicit_eq
    (expH colH hoff fscr fmax ggen jgen : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen) :
    touch_kit_kernel_collapse_expand_explicit (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) =
      mkCollapseAVal expH colH 0 fscr fmax ggen jgen := by
  rcases hv with ⟨hcol0, hcolExp, hexpMax, hhoff0, hhoffSpan, hfscr0, hfscrMax, hfmaxMax, hgg, hjg⟩
  have he : inFix61 expH := by unfold inFix61 aFxHalf; omega
  have hc : inFix61 colH := by unfold inFix61 aFxHalf; omega
  have hh : inFix61 hoff := by unfold inFix61 aFxHalf; omega
  have hf : inFix61 fscr := by unfold inFix61 aFxHalf; omega
  have hm : inFix61 fmax := by unfold inFix61 aFxHalf; omega
  have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
  have hacc := cs_accessors he hc hh hf hm hgg hjg
  unfold touch_kit_kernel_collapse_expand_explicit
  rw [isBoxed_mkCollapseAVal he hc hh hf hm hgg hjg, aGuardTy_true,
      hacc.2.2.2.1, cs_with_eq he hc hh hf hm hgg hjg h0 hf]
  dsimp only
  rw [isBoxed_mkCollapseAVal he hc h0 hf hm hgg hjg, aGuardTy_true]

-- ===========================================================================
-- Suite 1: Single-Consumer Collapsing Scroll & Header (TK-SCROLL-1..8)
-- ===========================================================================

/-- TK-SCROLL-1: Every `collapse-step` moves at most one consumer (`header_delta = 0 ∨ feed_delta = 0`). -/
theorem tk_scroll_1_single_consumer_exclusive
    (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen)
    (hd : inIMob delta) :
    ∃ hoff' fscr' c h f defRem disc : Int,
      touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH hoff' fscr' fmax ggen jgen)
          (AVal.int c) (AVal.int h) (AVal.int f) (AVal.int defRem) (AVal.int disc) ∧
      (h = 0 ∨ f = 0) ∧
      (c = 0 → h = 0 ∧ f = 0) ∧
      (c = 1 → f = 0) ∧
      (c = 2 → h = 0) := by
  rcases collapse_step_summary expH colH hoff fscr fmax ggen jgen delta hv hd with
    ⟨hoff', fscr', c, h, f, defRem, disc, hstep, _, hexcl, hc0, hc1, hc2, _⟩
  exact ⟨hoff', fscr', c, h, f, defRem, disc, hstep, hexcl, hc0, hc1, hc2⟩

/-- TK-SCROLL-2: Exact delta conservation (`h + f + deferred + discarded = delta`) with all intermediates in `I_MOB`,
    explicitly covering the extreme boundary `delta = -2^58` and `fmax = 2^40`. -/
theorem tk_scroll_2_exact_conservation
    (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen)
    (hd : inIMob delta) :
    (∃ hoff' fscr' c h f defRem disc : Int,
      touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH hoff' fscr' fmax ggen jgen)
          (AVal.int c) (AVal.int h) (AVal.int f) (AVal.int defRem) (AVal.int disc) ∧
      h + f + defRem + disc = delta ∧
      hoff' = hoff + h ∧
      fscr' = fscr + f ∧
      inIMob h ∧ inIMob f ∧ inIMob defRem ∧ inIMob disc ∧
      inIMob hoff' ∧ inIMob fscr') ∧
    (touch_kit_kernel_collapse_step
      (mkCollapseAVal 100 40 60 1099511627776 1099511627776 0 0)
      (AVal.int (-288230376151711744)) =
      touch_kit_kernel_make_collapsestep
        (mkCollapseAVal 100 40 60 0 1099511627776 0 0)
        (AVal.int 2) (AVal.int 0) (AVal.int (-1099511627776))
        (AVal.int (-288229276640083968)) (AVal.int 0)) := by
  constructor
  · rcases collapse_step_summary expH colH hoff fscr fmax ggen jgen delta hv hd with
      ⟨hoff', fscr', c, h, f, defRem, disc, hstep, _, _, _, _, _, hcons, hho, hfs,
       him_h, him_f, him_dr, him_ds, him_ho, him_fs, _⟩
    exact ⟨hoff', fscr', c, h, f, defRem, disc, hstep, hcons, hho, hfs,
      him_h, him_f, him_dr, him_ds, him_ho, him_fs⟩
  · have hv0 : validCollapseFields 100 40 60 1099511627776 1099511627776 0 0 := by
      refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega,
        by unfold inFix61 aFxHalf; omega, by unfold inFix61 aFxHalf; omega⟩
    have hd0 : inIMob (-288230376151711744) := by unfold inIMob; omega
    have hm := (collapse_step_master 100 40 60 1099511627776 1099511627776 0 0 (-288230376151711744) hv0 hd0).2.2.2.2.1
      (by omega) (by omega)
    simpa only [show ((-288230376151711744 : Int) ≥ -1099511627776) = False from by decide, ↓reduceIte,
      show (1099511627776 : Int) + -1099511627776 = 0 from rfl,
      show (-288230376151711744 : Int) - -1099511627776 = -288229276640083968 from rfl] using hm

/-- TK-SCROLL-3: All four state transitions (`collapse-step`, `collapse-rebound`, `collapse-sync-jump`,
    `collapse-expand-explicit`) preserve `validCollapseFields`. -/
theorem tk_scroll_3_bounds_preserved
    (expH colH hoff fscr fmax ggen jgen delta newExp newCol newMaxFeed targetFeed : Int)
    (expandHdr : Bool)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen)
    (hgg : inFix61 (ggen + 1)) (hjg : inFix61 (jgen + 1))
    (hd : inIMob delta)
    (hne : inFix61 newExp) (hnc : inFix61 newCol) (hnm : inFix61 newMaxFeed)
    (htf : inFix61 targetFeed) :
    let st := mkCollapseAVal expH colH hoff fscr fmax ggen jgen
    (∃ hoff' fscr' c h f defRem disc : Int,
      touch_kit_kernel_collapse_step st (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH hoff' fscr' fmax ggen jgen)
          (AVal.int c) (AVal.int h) (AVal.int f) (AVal.int defRem) (AVal.int disc) ∧
      validCollapseFields expH colH hoff' fscr' fmax ggen jgen) ∧
    (∃ exp' col' hoff' fscr' fmax' : Int,
      touch_kit_kernel_collapse_rebound st (AVal.int newExp) (AVal.int newCol) (AVal.int newMaxFeed) =
        mkCollapseAVal exp' col' hoff' fscr' fmax' (ggen + 1) jgen ∧
      validCollapseFields exp' col' hoff' fscr' fmax' (ggen + 1) jgen) ∧
    (∃ hoff' fscr' : Int,
      touch_kit_kernel_collapse_sync_jump st (AVal.int targetFeed) (aBool expandHdr) =
        mkCollapseAVal expH colH hoff' fscr' fmax ggen (jgen + 1) ∧
      validCollapseFields expH colH hoff' fscr' fmax ggen (jgen + 1)) ∧
    (touch_kit_kernel_collapse_expand_explicit st =
      mkCollapseAVal expH colH 0 fscr fmax ggen jgen ∧
      validCollapseFields expH colH 0 fscr fmax ggen jgen) := by
  have hv_copy := hv
  rcases hv with ⟨hcol0, hcolExp, hexpMax, hhoff0, hhoffSpan, hfscr0, hfscrMax, hfmaxMax, hgg0, hjg0⟩
  have he : inFix61 expH := by unfold inFix61 aFxHalf; omega
  have hc : inFix61 colH := by unfold inFix61 aFxHalf; omega
  have hh : inFix61 hoff := by unfold inFix61 aFxHalf; omega
  have hf : inFix61 fscr := by unfold inFix61 aFxHalf; omega
  have hm : inFix61 fmax := by unfold inFix61 aFxHalf; omega
  have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
  have h1 : inFix61 1 := by unfold inFix61 aFxHalf; omega
  have hqmax : inFix61 536870911 := by unfold inFix61 aFxHalf; omega
  have hlmax : inFix61 1099511627776 := by unfold inFix61 aFxHalf; omega
  have hacc := cs_accessors he hc hh hf hm hgg0 hjg0
  refine ⟨?_, ?_, ?_, ?_⟩
  · rcases collapse_step_summary expH colH hoff fscr fmax ggen jgen delta hv_copy hd with
      ⟨hoff', fscr', c, h, f, defRem, disc, hstep, hv', _⟩
    exact ⟨hoff', fscr', c, h, f, defRem, disc, hstep, hv'⟩
  · let exp' := touch_proto_ids_am_clamp_i64_typed newExp 0 536870911
    have hexp'_b := clamp_bounds (x := newExp) (lo := 0) (hi := 536870911) (by omega)
    have hexp'_61 : inFix61 exp' := by unfold inFix61 aFxHalf; omega
    let col' := touch_proto_ids_am_clamp_i64_typed newCol 0 exp'
    have hcol'_b := clamp_bounds (x := newCol) (lo := 0) (hi := exp') hexp'_b.1
    have hcol'_61 : inFix61 col' := by unfold inFix61 aFxHalf; omega
    have hspan'_61 : inFix61 (exp' - col') := by unfold inFix61 aFxHalf; omega
    let fmax' := touch_proto_ids_am_clamp_i64_typed newMaxFeed 0 1099511627776
    have hfmax'_b := clamp_bounds (x := newMaxFeed) (lo := 0) (hi := 1099511627776) (by omega)
    have hfmax'_61 : inFix61 fmax' := by unfold inFix61 aFxHalf; omega
    let hoff' := touch_proto_ids_am_clamp_i64_typed hoff 0 (exp' - col')
    have hhoff'_b := clamp_bounds (x := hoff) (lo := 0) (hi := exp' - col') (by omega)
    have hhoff'_61 : inFix61 hoff' := by unfold inFix61 aFxHalf; omega
    let fscr' := touch_proto_ids_am_clamp_i64_typed fscr 0 fmax'
    have hfscr'_b := clamp_bounds (x := fscr) (lo := 0) (hi := fmax') hfmax'_b.1
    have hfscr'_61 : inFix61 fscr' := by unfold inFix61 aFxHalf; omega
    have hq_eq : touch_proto_ids_am_q4_coord_max = AVal.int 536870911 := rfl
    have hl_eq : touch_kit_kernel_tk_lazy_scroll_max_q4 = AVal.int 1099511627776 := by
      unfold touch_kit_kernel_tk_lazy_scroll_max_q4 touch_proto_ids_am_max_lazy_total touch_proto_ids_am_lazy_item_h_max
      decide
    refine ⟨exp', col', hoff', fscr', fmax', ?_,
      ⟨hcol'_b.1, hcol'_b.2, hexp'_b.2, hhoff'_b.1, hhoff'_b.2, hfscr'_b.1, hfscr'_b.2, hfmax'_b.2, hgg, hjg0⟩⟩
    unfold touch_kit_kernel_collapse_rebound
    rw [isBoxed_mkCollapseAVal he hc hh hf hm hgg0 hjg0,
        in61_of_inFix61 hne, in61_of_inFix61 hnc, in61_of_inFix61 hnm,
        aGuardTy_true, aGuard_true, aGuard_true, aGuard_true,
        hq_eq, hl_eq, aval_clamp_eq hne h0 hqmax]
    dsimp only
    rw [aval_clamp_eq hnc h0 hexp'_61,
        fxSub_aval hexp'_61 hcol'_61 hspan'_61, aval_clamp_eq hnm h0 hlmax,
        hacc.2.2.1, hacc.2.2.2.1, hacc.2.2.2.2.2.1, hacc.2.2.2.2.2.2,
        aval_clamp_eq hh h0 hspan'_61,
        aval_clamp_eq hf h0 hfmax'_61,
        fxAdd_aval hgg0 h1 hgg]
    change (let ret := mkCollapseAVal exp' col' hoff' fscr' fmax' (ggen + 1) jgen
            aGuardTy (aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7 ret) ret ret) = _
    dsimp only
    rw [isBoxed_mkCollapseAVal hexp'_61 hcol'_61 hhoff'_61 hfscr'_61 hfmax'_61 hgg hjg0, aGuardTy_true]
  · let hoff' := if expandHdr then 0 else hoff
    let fscr' := touch_proto_ids_am_clamp_i64_typed targetFeed 0 fmax
    have hfscr'_b := clamp_bounds (x := targetFeed) (lo := 0) (hi := fmax) (by omega)
    have hhoff'_61 : inFix61 hoff' := by dsimp only [hoff']; split <;> assumption
    have hfscr'_61 : inFix61 fscr' := by unfold inFix61 aFxHalf; omega
    have hhoff'_b : 0 ≤ hoff' ∧ hoff' ≤ expH - colH := by
      dsimp only [hoff']; split <;> omega
    refine ⟨hoff', fscr', ?_,
      ⟨hcol0, hcolExp, hexpMax, hhoff'_b.1, hhoff'_b.2, hfscr'_b.1, hfscr'_b.2, hfmaxMax, hgg0, hjg⟩⟩
    unfold touch_kit_kernel_collapse_sync_jump
    rw [isBoxed_mkCollapseAVal he hc hh hf hm hgg0 hjg0, in61_of_inFix61 htf,
        aGuardTy_true, aGuard_true,
        hacc.1, hacc.2.1, hacc.2.2.1, hacc.2.2.2.2.1, hacc.2.2.2.2.2.1, hacc.2.2.2.2.2.2]
    dsimp only
    rw [aTruth_aBool, aval_clamp_eq htf h0 hm, fxAdd_aval hjg0 h1 hjg]
    have hite : (if expandHdr = true then AVal.int 0 else AVal.int hoff) = AVal.int hoff' := by
      cases expandHdr <;> rfl
    rw [hite]
    change (let ret := mkCollapseAVal expH colH hoff' fscr' fmax ggen (jgen + 1)
            aGuardTy (aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7 ret) ret ret) = _
    dsimp only
    rw [isBoxed_mkCollapseAVal he hc hhoff'_61 hfscr'_61 hm hgg0 hjg, aGuardTy_true]
  · refine ⟨collapse_expand_explicit_eq expH colH hoff fscr fmax ggen jgen hv_copy,
      ⟨hcol0, hcolExp, hexpMax, by omega, by omega, hfscr0, hfscrMax, hfmaxMax, hgg0, hjg0⟩⟩

/-- TK-SCROLL-4: Downward scroll (`delta > 0`) consumes ONLY the header while `hoff < span` (`feed_delta = 0`). -/
theorem tk_scroll_4_downward_header_first
    (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen)
    (hd : inIMob delta) (hpos : 0 < delta) (hrem : hoff < expH - colH) :
    let hStep := if delta ≤ (expH - colH) - hoff then delta else (expH - colH) - hoff
    touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
      touch_kit_kernel_make_collapsestep
        (mkCollapseAVal expH colH (hoff + hStep) fscr fmax ggen jgen)
        (AVal.int 1) (AVal.int hStep) (AVal.int 0) (AVal.int (delta - hStep)) (AVal.int 0) ∧
    0 < hStep ∧ hStep ≤ delta ∧ 0 ≤ delta - hStep := by
  have hm := (collapse_step_master expH colH hoff fscr fmax ggen jgen delta hv hd).2.1 hpos hrem
  refine ⟨hm, ?_, ?_, ?_⟩ <;> (split <;> omega)

/-- TK-SCROLL-5: Once the header is fully collapsed (`hoff = span`), downward scroll consumes ONLY the feed
    (or discards excess at `fscr = fmax` with `consumer = 0`). -/
theorem tk_scroll_5_downward_feed_after_collapsed
    (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen)
    (hd : inIMob delta) (hpos : 0 < delta) (hcol : hoff = expH - colH) :
    (fscr < fmax →
      let fStep := if delta ≤ fmax - fscr then delta else fmax - fscr
      touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH hoff (fscr + fStep) fmax ggen jgen)
          (AVal.int 2) (AVal.int 0) (AVal.int fStep) (AVal.int 0) (AVal.int (delta - fStep)) ∧
      0 < fStep ∧ fStep ≤ delta) ∧
    (fscr = fmax →
      touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH hoff fscr fmax ggen jgen)
          (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int delta)) := by
  have hm := collapse_step_master expH colH hoff fscr fmax ggen jgen delta hv hd
  constructor
  · intro hflt
    refine ⟨hm.2.2.1 hpos hcol hflt, ?_, ?_⟩ <;> (split <;> omega)
  · intro hfeq
    exact hm.2.2.2.1 hpos hcol hfeq

/-- TK-SCROLL-6: Upward scroll (`delta < 0`) mid-feed (`fscr > 0`) NEVER resurfaces the header (`header_delta = 0`). -/
theorem tk_scroll_6_upward_never_resurfaces_mid_feed
    (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen)
    (hd : inIMob delta) (hneg : delta < 0) (hmid : 0 < fscr) :
    let fStep := if delta ≥ -fscr then delta else -fscr
    touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
      touch_kit_kernel_make_collapsestep
        (mkCollapseAVal expH colH hoff (fscr + fStep) fmax ggen jgen)
        (AVal.int 2) (AVal.int 0) (AVal.int fStep) (AVal.int (delta - fStep)) (AVal.int 0) ∧
    fStep < 0 ∧ delta ≤ fStep ∧ 0 ≤ fscr + fStep := by
  have hm := (collapse_step_master expH colH hoff fscr fmax ggen jgen delta hv hd).2.2.2.2.1 hneg hmid
  refine ⟨hm, ?_, ?_, ?_⟩ <;> (split <;> omega)

/-- TK-SCROLL-7: Upward scroll (`delta < 0`) at top of feed (`fscr = 0`) resurfaces ONLY the header
    while `hoff > 0`, and discards excess when already expanded (`hoff = 0`). -/
theorem tk_scroll_7_upward_top_resurfaces_header
    (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen)
    (hd : inIMob delta) (hneg : delta < 0) (htop : fscr = 0) :
    (0 < hoff →
      let hStep := if delta ≥ -hoff then delta else -hoff
      touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH (hoff + hStep) 0 fmax ggen jgen)
          (AVal.int 1) (AVal.int hStep) (AVal.int 0) (AVal.int 0) (AVal.int (delta - hStep)) ∧
      hStep < 0 ∧ delta ≤ hStep ∧ 0 ≤ hoff + hStep) ∧
    (hoff = 0 →
      touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH 0 0 fmax ggen jgen)
          (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int delta)) := by
  subst htop
  have hm := collapse_step_master expH colH hoff 0 fmax ggen jgen delta hv hd
  constructor
  · intro hhp
    refine ⟨hm.2.2.2.2.2.1 hneg rfl hhp, ?_, ?_, ?_⟩ <;> (split <;> omega)
  · intro hhz
    subst hhz
    exact hm.2.2.2.2.2.2 hneg rfl rfl

/-- TK-SCROLL-8: Consumed movement sign is monotone (`sign(h + f) ∈ {0, sign(delta)}`, strict when `consumer ≠ 0`),
    and `collapse-expand-explicit` zeroes `header_offset_q4` while preserving `feed_scroll_q4`. -/
theorem tk_scroll_8_sign_monotone_and_expand
    (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen)
    (hd : inIMob delta) :
    let st := mkCollapseAVal expH colH hoff fscr fmax ggen jgen
    let stTyped := TouchKitKernelCollapsestate.mk expH colH hoff fscr fmax ggen jgen
    (∃ hoff' fscr' c h f defRem disc : Int,
      touch_kit_kernel_collapse_step st (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH hoff' fscr' fmax ggen jgen)
          (AVal.int c) (AVal.int h) (AVal.int f) (AVal.int defRem) (AVal.int disc) ∧
      (signInt (h + f) = 0 ∨ signInt (h + f) = signInt delta) ∧
      (c ≠ 0 → signInt (h + f) = signInt delta) ∧
      (c = 0 → h = 0 ∧ f = 0)) ∧
    touch_kit_kernel_collapse_expand_explicit st =
      mkCollapseAVal expH colH 0 fscr fmax ggen jgen ∧
    (touch_kit_kernel_collapse_expand_explicit_typed stTyped).header_offset_q4 = 0 ∧
    (touch_kit_kernel_collapse_expand_explicit_typed stTyped).feed_scroll_q4 = fscr := by
  refine ⟨?_, collapse_expand_explicit_eq expH colH hoff fscr fmax ggen jgen hv, rfl, rfl⟩
  rcases collapse_step_summary expH colH hoff fscr fmax ggen jgen delta hv hd with
    ⟨hoff', fscr', c, h, f, defRem, disc, hstep, _, _, hc0, _, _, _, _, _, _, _, _, _, _, _, hsgn, hstrict⟩
  exact ⟨hoff', fscr', c, h, f, defRem, disc, hstep, hsgn, hstrict, hc0⟩

-- ===========================================================================
-- Suite 2: Unified Presentation Stack & Deep-Link Parser (TK-NAV-1..6)
-- ===========================================================================

private theorem present_pop_depth_aval {depth host : Int}
    (hd : inFix61 depth) (hh : inFix61 host) :
    touch_kit_kernel_present_pop_depth (AVal.int depth) (AVal.int host) =
      AVal.int (touch_kit_kernel_present_pop_depth_typed depth host) := by
  have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
  have h7 : inFix61 7 := by unfold inFix61 aFxHalf; omega
  have h8 : inFix61 8 := by unfold inFix61 aFxHalf; omega
  have h1 : inFix61 1 := by unfold inFix61 aFxHalf; omega
  have hmp : touch_proto_ids_am_max_present_depth = AVal.int 8 := rfl
  have hd_cl := clamp_inFix61 (x := depth) h0 h8 (by omega)
  have hh_cl := clamp_inFix61 (x := host) h0 h7 (by omega)
  unfold touch_kit_kernel_present_pop_depth touch_kit_kernel_present_pop_depth_typed
  rw [in61_of_inFix61 hd, in61_of_inFix61 hh, aGuard_true, aGuard_true,
      hmp, fxSub_aval h8 h1 h7, show (8 : Int) - 1 = 7 from rfl,
      aval_clamp_eq hd h0 h8, aval_clamp_eq hh h0 h7]
  simp only [touch_proto_ids_am_max_present_depth_typed,
    show aFxSubInt 8 1 = 7 from rfl,
    fxLe_aval hd_cl hh_cl, aTruth_aBool, fxWrap_eq hd_cl, fxWrap_eq hh_cl]
  by_cases hle : touch_proto_ids_am_clamp_i64_typed depth 0 8 ≤
      touch_proto_ids_am_clamp_i64_typed host 0 7
  · simp only [hle, decide_true, ↓reduceIte, ↓reduceDIte, ret61_of_inFix61 hd_cl]
  · simp only [hle, decide_false, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, ret61_of_inFix61 hh_cl]

/-- TK-NAV-1: `present-pop-depth` stays in `[0, 8]` and `present-can-push?` implies `0 ≤ depth < 8`. -/
theorem tk_nav_1_depth_bounded (depth host topKind newKind : Int) (hasDup : Bool)
    (hd : inFix61 depth) (hh : inFix61 host) (ht : inFix61 topKind) (hn : inFix61 newKind) :
    0 ≤ touch_kit_kernel_present_pop_depth_typed depth host ∧
    touch_kit_kernel_present_pop_depth_typed depth host ≤ 8 ∧
    touch_kit_kernel_present_pop_depth (AVal.int depth) (AVal.int host) =
      AVal.int (touch_kit_kernel_present_pop_depth_typed depth host) ∧
    (touch_kit_kernel_present_can_push_p_typed depth topKind newKind hasDup = true →
      0 ≤ depth ∧ depth < 8) := by
  have hd_b := clamp_bounds (x := depth) (lo := 0) (hi := 8) (by omega)
  have hh_b := clamp_bounds (x := host) (lo := 0) (hi := 7) (by omega)
  refine ⟨?_, ?_, present_pop_depth_aval hd hh, ?_⟩
  · unfold touch_kit_kernel_present_pop_depth_typed
    simp only [touch_proto_ids_am_max_present_depth_typed, show aFxSubInt 8 1 = 7 from rfl]
    split <;> omega
  · unfold touch_kit_kernel_present_pop_depth_typed
    simp only [touch_proto_ids_am_max_present_depth_typed, show aFxSubInt 8 1 = 7 from rfl]
    split <;> omega
  · intro hpush
    unfold touch_kit_kernel_present_can_push_p_typed at hpush
    simp only [touch_proto_ids_am_max_present_depth_typed, fxWrap_eq hd,
      show aFxWrap 0 = 0 from rfl, show aFxWrap 8 = 8 from rfl] at hpush
    split at hpush
    · split at hpush
      · omega
      · contradiction
    · contradiction

/-- TK-NAV-2: `present-id-valid?` accepts a fixnum iff `1 ≤ sid ≤ 4294967295`. -/
theorem tk_nav_2_screen_id_u32_valid (sid : Int) (hs : inFix61 sid) :
    (touch_kit_kernel_present_id_valid_p_typed sid = true ↔ 1 ≤ sid ∧ sid ≤ 4294967295) ∧
    touch_kit_kernel_present_id_valid_p (AVal.int sid) =
      aBool (touch_kit_kernel_present_id_valid_p_typed sid) := by
  have h1 : inFix61 1 := by unfold inFix61 aFxHalf; omega
  have hm : inFix61 4294967295 := by unfold inFix61 aFxHalf; omega
  constructor
  · simp only [touch_kit_kernel_present_id_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq,
      fxWrap_eq hs, show aFxWrap 1 = 1 from rfl, show aFxWrap 4294967295 = 4294967295 from rfl, ge_iff_le]
  · unfold touch_kit_kernel_present_id_valid_p touch_kit_kernel_present_id_valid_p_typed
    rw [in61_of_inFix61 hs, aGuard_true, fxGe_aval hs h1, fxLe_aval hs hm, aTruth_aBool,
        fxWrap_eq hs, show aFxWrap 1 = 1 from rfl, show aFxWrap 4294967295 = 4294967295 from rfl]
    by_cases hge : sid ≥ 1
    · simp [hge]
    · simp [hge]

/-- TK-NAV-3: `present-can-push?` rejects duplicates AND rejects pushing any presentation above
    `AM_PRES_SHEET` (2) or `AM_PRES_ALERT` (3), with exact iff characterization and `AVal` bridge. -/
theorem tk_nav_3_no_dup_and_z_order_safe (depth topKind newKind : Int) (hasDup : Bool)
    (hd : inFix61 depth) (ht : inFix61 topKind) (hn : inFix61 newKind) :
    touch_kit_kernel_present_can_push_p_typed depth topKind newKind true = false ∧
    (depth ≠ 0 → topKind = touch_proto_ids_am_pres_sheet_typed →
      touch_kit_kernel_present_can_push_p_typed depth topKind newKind hasDup = false) ∧
    (depth ≠ 0 → topKind = touch_proto_ids_am_pres_alert_typed →
      touch_kit_kernel_present_can_push_p_typed depth topKind newKind hasDup = false) ∧
    (touch_kit_kernel_present_can_push_p_typed depth topKind newKind hasDup = true ↔
      0 ≤ depth ∧ depth < 8 ∧ hasDup = false ∧
      (newKind = 1 ∨ newKind = 2 ∨ newKind = 3) ∧
      (depth = 0 ∨ topKind = 1)) ∧
    touch_kit_kernel_present_can_push_p (AVal.int depth) (AVal.int topKind) (AVal.int newKind) (aBool hasDup) =
      aBool (touch_kit_kernel_present_can_push_p_typed depth topKind newKind hasDup) := by
  have hiff : ∀ b : Bool,
      touch_kit_kernel_present_can_push_p_typed depth topKind newKind b = true ↔
        0 ≤ depth ∧ depth < 8 ∧ b = false ∧
        (newKind = 1 ∨ newKind = 2 ∨ newKind = 3) ∧
        (depth = 0 ∨ topKind = 1) := by
    intro b
    unfold touch_kit_kernel_present_can_push_p_typed
    simp only [touch_proto_ids_am_max_present_depth_typed, touch_proto_ids_am_pres_nav_typed,
      touch_proto_ids_am_pres_sheet_typed, touch_proto_ids_am_pres_alert_typed,
      fxWrap_eq hd, fxWrap_eq ht, fxWrap_eq hn,
      show aFxWrap 0 = 0 from rfl, show aFxWrap 1 = 1 from rfl,
      show aFxWrap 2 = 2 from rfl, show aFxWrap 3 = 3 from rfl,
      show aFxWrap 8 = 8 from rfl]
    by_cases h0 : depth ≥ 0 <;> by_cases h8 : depth < 8 <;> cases b <;>
      by_cases hn1 : newKind = 1 <;> by_cases hn2 : newKind = 2 <;> by_cases hn3 : newKind = 3 <;>
      by_cases hdz : depth = 0 <;>
      simp [h0, h8, hn1, hn2, hn3, hdz] <;> omega
  refine ⟨?_, ?_, ?_, hiff hasDup, ?_⟩
  · cases h : touch_kit_kernel_present_can_push_p_typed depth topKind newKind true
    · rfl
    · have := (hiff true).1 h; rcases this with ⟨_, _, hfalse, _, _⟩; contradiction
  · intro hne hsh
    cases h : touch_kit_kernel_present_can_push_p_typed depth topKind newKind hasDup
    · rfl
    · have := (hiff hasDup).1 h
      simp only [touch_proto_ids_am_pres_sheet_typed] at hsh
      omega
  · intro hne hal
    cases h : touch_kit_kernel_present_can_push_p_typed depth topKind newKind hasDup
    · rfl
    · have := (hiff hasDup).1 h
      simp only [touch_proto_ids_am_pres_alert_typed] at hal
      omega
  · have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
    have h1 : inFix61 1 := by unfold inFix61 aFxHalf; omega
    have h2 : inFix61 2 := by unfold inFix61 aFxHalf; omega
    have h3 : inFix61 3 := by unfold inFix61 aFxHalf; omega
    have h8 : inFix61 8 := by unfold inFix61 aFxHalf; omega
    have hm8 : touch_proto_ids_am_max_present_depth = AVal.int 8 := rfl
    have hm1 : touch_proto_ids_am_pres_nav = AVal.int 1 := rfl
    have hm2 : touch_proto_ids_am_pres_sheet = AVal.int 2 := rfl
    have hm3 : touch_proto_ids_am_pres_alert = AVal.int 3 := rfl
    unfold touch_kit_kernel_present_can_push_p touch_kit_kernel_present_can_push_p_typed
    rw [in61_of_inFix61 hd, in61_of_inFix61 ht, in61_of_inFix61 hn,
        aGuard_true, aGuard_true, aGuard_true,
        hm8, hm1, hm2, hm3,
        fxGe_aval hd h0, fxLt_aval hd h8, fxEq_aval hn h1, fxEq_aval hn h2, fxEq_aval hn h3,
        fxEq_aval hd h0, fxEq_aval ht h1]
    simp only [touch_proto_ids_am_max_present_depth_typed, touch_proto_ids_am_pres_nav_typed,
      touch_proto_ids_am_pres_sheet_typed, touch_proto_ids_am_pres_alert_typed,
      fxWrap_eq hd, fxWrap_eq ht, fxWrap_eq hn,
      show aFxWrap 0 = 0 from rfl, show aFxWrap 1 = 1 from rfl,
      show aFxWrap 2 = 2 from rfl, show aFxWrap 3 = 3 from rfl,
      show aFxWrap 8 = 8 from rfl, aNot, aTruth_aBool]
    by_cases hge : depth ≥ 0 <;> by_cases hlt : depth < 8 <;> cases hasDup <;>
      by_cases hn1 : newKind = 1 <;> by_cases hn2 : newKind = 2 <;> by_cases hn3 : newKind = 3 <;>
      by_cases hdz : depth = 0 <;>
      simp [hge, hlt, hn1, hn2, hn3, hdz]

/-- TK-NAV-4: `present-pop-depth` converges to `min(clamp(depth, 0, 8), clamp(host, 0, 7))`. -/
theorem tk_nav_4_pop_event_converges (depth host : Int)
    (hd : inFix61 depth) (hh : inFix61 host) :
    touch_kit_kernel_present_pop_depth_typed depth host =
      min (touch_proto_ids_am_clamp_i64_typed depth 0 8)
          (touch_proto_ids_am_clamp_i64_typed host 0 7) ∧
    touch_kit_kernel_present_pop_depth (AVal.int depth) (AVal.int host) =
      AVal.int (touch_kit_kernel_present_pop_depth_typed depth host) := by
  refine ⟨?_, present_pop_depth_aval hd hh⟩
  have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
  have h7 : inFix61 7 := by unfold inFix61 aFxHalf; omega
  have h8 : inFix61 8 := by unfold inFix61 aFxHalf; omega
  have hd_cl := clamp_inFix61 (x := depth) h0 h8 (by omega)
  have hh_cl := clamp_inFix61 (x := host) h0 h7 (by omega)
  unfold touch_kit_kernel_present_pop_depth_typed
  simp only [touch_proto_ids_am_max_present_depth_typed, show aFxSubInt 8 1 = 7 from rfl,
    fxWrap_eq hd_cl, fxWrap_eq hh_cl]
  split <;> omega

/-- TK-NAV-5: `present-pop-to-root-depth` always returns `0`. -/
theorem tk_nav_5_pop_to_root_depth_zero (depth : Int) (hd : inFix61 depth) :
    touch_kit_kernel_present_pop_to_root_depth_typed depth = 0 ∧
    touch_kit_kernel_present_pop_to_root_depth (AVal.int depth) = AVal.int 0 := by
  have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
  constructor
  · simp [touch_kit_kernel_present_pop_to_root_depth_typed]
  · unfold touch_kit_kernel_present_pop_to_root_depth
    rw [in61_of_inFix61 hd, aGuard_true, fxGe_aval hd h0, aTruth_aBool]
    simp [ret61_of_inFix61 h0]

private theorem dl_parse_loop_safe (s : List UInt8) :
    ∀ (fuel : Nat) (i acc : Int),
      0 ≤ i → i ≤ Int.ofNat s.length → Int.ofNat s.length ≤ 18 →
      0 ≤ acc → acc ≤ 288230376151711743 →
      (Int.ofNat s.length - i).toNat < fuel →
      ∃ r : Int,
        touch_kit_kernel_dl_parse_loop fuel (AVal.str s) (AVal.int i)
          (AVal.int (Int.ofNat s.length)) (AVal.int acc) = AVal.int r ∧
        (r = -1 ∨ (1 ≤ r ∧ r ≤ 288230376151711743)) ∧
        inIMob r := by
  intro fuel
  induction fuel with
  | zero =>
    intro i acc _ _ _ _ _ hlt
    omega
  | succ fuel ih =>
    intro i acc hi0 hin hn18 hacc0 haccMax hlt
    have hi61 : inFix61 i := by unfold inFix61 aFxHalf; omega
    have hn61 : inFix61 (Int.ofNat s.length) := by unfold inFix61 aFxHalf; omega
    have hacc61 : inFix61 acc := by unfold inFix61 aFxHalf; omega
    have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
    have hm1 : inFix61 (-1) := by unfold inFix61 aFxHalf; omega
    have h1 : inFix61 1 := by unfold inFix61 aFxHalf; omega
    have h10 : inFix61 10 := by unfold inFix61 aFxHalf; omega
    have h48 : inFix61 48 := by unfold inFix61 aFxHalf; omega
    have h57 : inFix61 57 := by unfold inFix61 aFxHalf; omega
    have himax : inFix61 288230376151711743 := by unfold inFix61 aFxHalf; omega
    have hmax_eq : touch_proto_ids_am_i_mob_max = AVal.int 288230376151711743 := rfl
    unfold touch_kit_kernel_dl_parse_loop
    rw [show aIsStr (AVal.str s) = true from rfl,
        in61_of_inFix61 hi61, in61_of_inFix61 hn61, in61_of_inFix61 hacc61,
        aGuardTy_true, aGuard_true, aGuard_true, aGuard_true,
        fxGe_aval hi61 hn61, aTruth_aBool]
    by_cases hdone : i ≥ Int.ofNat s.length
    · simp only [hdone, decide_true, ↓reduceIte, fxGt_aval hacc61 h0, aTruth_aBool]
      by_cases hpos : acc > 0
      · refine ⟨acc, ?_, Or.inr ⟨by omega, haccMax⟩, by unfold inIMob; omega⟩
        simp only [hpos, decide_true, ↓reduceIte, ret61_of_inFix61 hacc61]
      · refine ⟨-1, ?_, Or.inl rfl, by unfold inIMob; omega⟩
        simp only [hpos, decide_false, Bool.false_eq_true, ↓reduceIte, ret61_of_inFix61 hm1]
    · simp only [hdone, decide_false, Bool.false_eq_true, ↓reduceIte]
      have hilt : i.toNat < s.length := by
        rw [Int.ofNat_eq_natCast] at hdone; omega
      have hnotneg : ¬ (i < 0) := by omega
      have hget : s[i.toNat]? = some (s[i.toNat]'hilt) := List.getElem?_eq_getElem hilt
      let b : Int := Int.ofNat (s[i.toNat]'hilt).toNat
      have hb_b : 0 ≤ b ∧ b ≤ 255 := by
        have hlt256 : (s[i.toNat]'hilt).toNat < 256 := UInt8.toNat_lt _
        dsimp only [b]; rw [Int.ofNat_eq_natCast]; omega
      have hb61 : inFix61 b := by unfold inFix61 aFxHalf; omega
      have hcc : aCharCodeAt (AVal.str s) (AVal.int i) = AVal.int b := by
        simp only [aCharCodeAt, isFix_of_inFix61 hi61, Bool.not_true, Bool.false_eq_true, ↓reduceIte,
          hnotneg, hget]
        rfl
      rw [hcc, fxLt_aval hb61 h48, fxGt_aval hb61 h57, aTruth_aBool]
      by_cases hlo : b < 48
      · refine ⟨-1, ?_, Or.inl rfl, by unfold inIMob; omega⟩
        simp only [hlo, decide_true, ↓reduceIte, aTruth_aBool, ret61_of_inFix61 hm1]
      · simp only [hlo, decide_false, Bool.false_eq_true, ↓reduceIte, aTruth_aBool]
        by_cases hhi : b > 57
        · refine ⟨-1, ?_, Or.inl rfl, by unfold inIMob; omega⟩
          simp only [hhi, decide_true, ↓reduceIte, ret61_of_inFix61 hm1]
        · simp only [hhi, decide_false, Bool.false_eq_true, ↓reduceIte]
          let d := b - 48
          have hd_b : 0 ≤ d ∧ d ≤ 9 := by dsimp only [d]; omega
          have hd61 : inFix61 d := by unfold inFix61 aFxHalf; omega
          have hsub61 : inFix61 (288230376151711743 - d) := by unfold inFix61 aFxHalf; omega
          let lim := Int.fdiv (288230376151711743 - d) 10
          have hlim_b : 0 ≤ lim ∧ lim * 10 ≤ 288230376151711743 - d := by
            have h0l : 0 ≤ lim := Int.fdiv_nonneg (by omega) (by omega)
            have hm10 := Int.mul_fdiv_add_fmod (288230376151711743 - d) 10
            have hrm : 0 ≤ Int.fmod (288230376151711743 - d) 10 :=
              Int.fmod_nonneg_of_pos (288230376151711743 - d) (show (0 : Int) < 10 by omega)
            have hcomm : lim * 10 = 10 * lim := Int.mul_comm lim 10
            omega
          have hlim61 : inFix61 lim := by unfold inFix61 aFxHalf; omega
          rw [fxSub_aval hb61 h48 hd61]
          rw [hmax_eq, fxSub_aval himax hd61 hsub61,
              fxDiv_aval hsub61 h10 (by omega) hlim61,
              fxGt_aval hacc61 hlim61, aTruth_aBool]
          by_cases hovf : acc > lim
          · refine ⟨-1, ?_, Or.inl rfl, by unfold inIMob; omega⟩
            simp only [hovf, decide_true, ↓reduceIte, ret61_of_inFix61 hm1]
          · simp only [hovf, decide_false, Bool.false_eq_true, ↓reduceIte]
            have hmul_le : acc * 10 ≤ 288230376151711743 - d := by omega
            have hmul61 : inFix61 (acc * 10) := by unfold inFix61 aFxHalf; omega
            have hacc'61 : inFix61 (acc * 10 + d) := by unfold inFix61 aFxHalf; omega
            have hi'61 : inFix61 (i + 1) := by unfold inFix61 aFxHalf; omega
            rw [fxAdd_aval hi61 h1 hi'61, fxMul_aval hacc61 h10 hmul61, fxAdd_aval hmul61 hd61 hacc'61]
            rcases ih (i + 1) (acc * 10 + d) (by omega) (by omega) hn18 (by omega) (by omega) (by omega) with
              ⟨r, hrec, hrb, hrim⟩
            have hr61 : inFix61 r := inFix61_of_imob hrim
            refine ⟨r, ?_, hrb, hrim⟩
            rw [hrec, ret61_of_inFix61 hr61]

/-- TK-NAV-6: `deep-link-parse-pos-id` and `dl-parse-loop` return `-1` or an integer in `[1, 2^58 - 1]`
    with zero `I_MOB` / fix61 overflow on every input byte string. -/
theorem tk_nav_6_deep_link_pos_id_no_overflow (s : List UInt8) (fuel : Nat)
    (hslen : inFix61 (Int.ofNat s.length)) (hfuel : 19 ≤ fuel) :
    (∃ r : Int,
      touch_kit_kernel_deep_link_parse_pos_id fuel (AVal.str s) = AVal.int r ∧
      (r = -1 ∨ (1 ≤ r ∧ r ≤ 288230376151711743)) ∧
      inIMob r) ∧
    (∀ i acc : Int, 0 ≤ i → i ≤ Int.ofNat s.length → Int.ofNat s.length ≤ 18 →
      0 ≤ acc → acc ≤ 288230376151711743 →
      ∃ r : Int,
        touch_kit_kernel_dl_parse_loop fuel (AVal.str s) (AVal.int i) (AVal.int (Int.ofNat s.length)) (AVal.int acc) =
          AVal.int r ∧
        (r = -1 ∨ (1 ≤ r ∧ r ≤ 288230376151711743)) ∧
        inIMob r) := by
  constructor
  · have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
    have hm1 : inFix61 (-1) := by unfold inFix61 aFxHalf; omega
    have h1 : inFix61 1 := by unfold inFix61 aFxHalf; omega
    have h18 : inFix61 18 := by unfold inFix61 aFxHalf; omega
    have h48 : inFix61 48 := by unfold inFix61 aFxHalf; omega
    unfold touch_kit_kernel_deep_link_parse_pos_id
    rw [show aIsStr (AVal.str s) = true from rfl, aGuardTy_true]
    simp only [aLen, fxLt_aval hslen h1, fxGt_aval hslen h18]
    by_cases hlt1 : Int.ofNat s.length < 1
    · refine ⟨-1, ?_, Or.inl rfl, by unfold inIMob; omega⟩
      simp only [hlt1, decide_true, aTruth_aBool, ↓reduceIte, ret61_of_inFix61 hm1]
    · simp only [hlt1, decide_false, aTruth_aBool, Bool.false_eq_true, ↓reduceIte]
      by_cases hgt18 : Int.ofNat s.length > 18
      · refine ⟨-1, ?_, Or.inl rfl, by unfold inIMob; omega⟩
        simp only [hgt18, decide_true, aTruth_aBool, ↓reduceIte, ret61_of_inFix61 hm1]
      · simp only [hgt18, decide_false, aTruth_aBool, Bool.false_eq_true, ↓reduceIte]
        have hlenpos : 0 < s.length := by rw [Int.ofNat_eq_natCast] at hlt1; omega
        have hget0 : s[0]? = some (s[0]'hlenpos) := List.getElem?_eq_getElem hlenpos
        let b0 : Int := Int.ofNat (s[0]'hlenpos).toNat
        have hb0_61 : inFix61 b0 := by
          have hlt256 : (s[0]'hlenpos).toNat < 256 := UInt8.toNat_lt _
          unfold inFix61 aFxHalf; dsimp only [b0]; rw [Int.ofNat_eq_natCast]; omega
        have hcc0 : aCharCodeAt (AVal.str s) (AVal.int 0) = AVal.int b0 := by
          simp only [aCharCodeAt, isFix_of_inFix61 h0, Bool.not_true, Bool.false_eq_true, ↓reduceIte,
            show ¬ ((0 : Int) < 0) from by omega, show (0 : Int).toNat = 0 from rfl, hget0]
          rfl
        simp only [hcc0, fxEq_aval hb0_61 h48, aTruth_aBool]
        by_cases hz : b0 = 48
        · refine ⟨-1, ?_, Or.inl rfl, by unfold inIMob; omega⟩
          simp only [hz, decide_true, ↓reduceIte, ret61_of_inFix61 hm1]
        · simp only [hz, decide_false, Bool.false_eq_true, ↓reduceIte]
          rcases dl_parse_loop_safe s fuel 0 0 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) with
            ⟨r, hrec, hrb, hrim⟩
          refine ⟨r, ?_, hrb, hrim⟩
          rw [hrec, ret61_of_inFix61 (inFix61_of_imob hrim)]
  · intro i acc hi0 hin hn18 hacc0 haccMax
    exact dl_parse_loop_safe s fuel i acc hi0 hin hn18 hacc0 haccMax (by omega)

-- ===========================================================================
-- Suite 3: Cooperative Capability Guard (TK-CAP-1..3)
-- ===========================================================================

private theorem kit_cap_aval {am kit ram rkit : Int}
    (ham : inFix61 am) (hkit : inFix61 kit) (hram : inFix61 ram) (hrkit : inFix61 rkit) :
    touch_kit_kernel_kit_cap_allowed_p (AVal.int am) (AVal.int kit) (AVal.int ram) (AVal.int rkit) =
      aBool (touch_kit_kernel_kit_cap_allowed_p_typed am kit ram rkit) := by
  have ha1 : inFix61 (aFxAndInt am ram) := fxWrap_inFix61 _
  have ha2 : inFix61 (aFxAndInt kit rkit) := fxWrap_inFix61 _
  unfold touch_kit_kernel_kit_cap_allowed_p touch_kit_kernel_kit_cap_allowed_p_typed
  rw [in61_of_inFix61 ham, in61_of_inFix61 hkit, in61_of_inFix61 hram, in61_of_inFix61 hrkit,
      aGuard_true, aGuard_true, aGuard_true, aGuard_true,
      fxAnd_aval ham hram, fxAnd_aval hkit hrkit,
      fxEq_aval ha1 hram, fxEq_aval ha2 hrkit, aTruth_aBool,
      fxWrap_eq ha1, fxWrap_eq hram, fxWrap_eq ha2, fxWrap_eq hrkit]
  by_cases h1 : aFxAndInt am ram = ram
  · simp only [h1, decide_true, ↓reduceIte, Bool.true_and]
  · simp only [h1, decide_false, Bool.false_eq_true, ↓reduceIte, Bool.false_and, aBool]

/-- TK-CAP-1: Zero AM mask denies any non-zero `req_am`, and zero kit mask denies any non-zero `req_kit`. -/
theorem tk_cap_1_zero_denies_required (am kit ram rkit : Int)
    (ham : 0 ≤ am ∧ am < aFxHalf) (hkit : 0 ≤ kit ∧ kit < aFxHalf)
    (hram : 0 ≤ ram ∧ ram < aFxHalf) (hrkit : 0 ≤ rkit ∧ rkit < aFxHalf) :
    (ram ≠ 0 → touch_kit_kernel_kit_cap_allowed_p_typed 0 kit ram rkit = false) ∧
    (rkit ≠ 0 → touch_kit_kernel_kit_cap_allowed_p_typed am 0 ram rkit = false) ∧
    touch_kit_kernel_kit_cap_allowed_p (AVal.int am) (AVal.int kit) (AVal.int ram) (AVal.int rkit) =
      aBool (touch_kit_kernel_kit_cap_allowed_p_typed am kit ram rkit) := by
  have ham61 : inFix61 am := by unfold inFix61 aFxHalf at *; omega
  have hkit61 : inFix61 kit := by unfold inFix61 aFxHalf at *; omega
  have hram61 : inFix61 ram := by unfold inFix61 aFxHalf at *; omega
  have hrkit61 : inFix61 rkit := by unfold inFix61 aFxHalf at *; omega
  have h0and : ∀ x : Int, aFxAndInt 0 x = 0 := by
    intro x
    unfold aFxAndInt
    have h0m : Int.emod 0 aFxModVal = 0 := rfl
    rw [h0m, Int.toNat_zero, Nat.zero_and]
    rfl
  refine ⟨?_, ?_, kit_cap_aval ham61 hkit61 hram61 hrkit61⟩
  · intro hne
    unfold touch_kit_kernel_kit_cap_allowed_p_typed
    rw [h0and ram, show aFxWrap 0 = 0 from rfl, fxWrap_eq hram61]
    simp [hne.symm]
  · intro hne
    unfold touch_kit_kernel_kit_cap_allowed_p_typed
    rw [h0and rkit, show aFxWrap 0 = 0 from rfl, fxWrap_eq hrkit61]
    simp [hne.symm]

/-- TK-CAP-2: On non-negative fixnums, `kit-cap-allowed?` holds iff both required masks are exact bitwise subsets. -/
theorem tk_cap_2_exact_subset (am kit ram rkit : Nat)
    (ham : am < 1152921504606846976) (hkit : kit < 1152921504606846976)
    (hram : ram < 1152921504606846976) (hrkit : rkit < 1152921504606846976) :
    (touch_kit_kernel_kit_cap_allowed_p_typed (am : Int) (kit : Int) (ram : Int) (rkit : Int) = true ↔
      (am &&& ram) = ram ∧ (kit &&& rkit) = rkit) ∧
    touch_kit_kernel_kit_cap_allowed_p (AVal.int (am : Int)) (AVal.int (kit : Int))
      (AVal.int (ram : Int)) (AVal.int (rkit : Int)) =
      aBool (touch_kit_kernel_kit_cap_allowed_p_typed (am : Int) (kit : Int) (ram : Int) (rkit : Int)) := by
  have ham61 : inFix61 (am : Int) := by unfold inFix61 aFxHalf; omega
  have hkit61 : inFix61 (kit : Int) := by unfold inFix61 aFxHalf; omega
  have hram61 : inFix61 (ram : Int) := by unfold inFix61 aFxHalf; omega
  have hrkit61 : inFix61 (rkit : Int) := by unfold inFix61 aFxHalf; omega
  refine ⟨?_, kit_cap_aval ham61 hkit61 hram61 hrkit61⟩
  have hle1 : (am &&& ram) < 1152921504606846976 := Nat.lt_of_le_of_lt Nat.and_le_left ham
  have hle2 : (kit &&& rkit) < 1152921504606846976 := Nat.lt_of_le_of_lt Nat.and_le_left hkit
  unfold touch_kit_kernel_kit_cap_allowed_p_typed
  rw [fxAndInt_nat ham hram, fxAndInt_nat hkit hrkit,
      fxWrap_nat hle1, fxWrap_nat hram, fxWrap_nat hle2, fxWrap_nat hrkit]
  simp only [Bool.and_eq_true, decide_eq_true_eq, Int.ofNat_inj]

/-- TK-CAP-3: Attenuating capability masks via bitwise `&&&` is monotone (never turns denied into allowed). -/
theorem tk_cap_3_attenuation_monotone (am kit maskAm maskKit ram rkit : Nat)
    (ham : am < 1152921504606846976) (hkit : kit < 1152921504606846976)
    (hma : maskAm < 1152921504606846976) (hmk : maskKit < 1152921504606846976)
    (hram : ram < 1152921504606846976) (hrkit : rkit < 1152921504606846976) :
    (touch_kit_kernel_kit_cap_allowed_p_typed
      ((am &&& maskAm : Nat) : Int) ((kit &&& maskKit : Nat) : Int) (ram : Int) (rkit : Int) = true →
      touch_kit_kernel_kit_cap_allowed_p_typed (am : Int) (kit : Int) (ram : Int) (rkit : Int) = true) ∧
    (touch_kit_kernel_kit_cap_allowed_p_typed (am : Int) (kit : Int) (ram : Int) (rkit : Int) = false →
      touch_kit_kernel_kit_cap_allowed_p_typed
        ((am &&& maskAm : Nat) : Int) ((kit &&& maskKit : Nat) : Int) (ram : Int) (rkit : Int) = false) := by
  have ham' : (am &&& maskAm) < 1152921504606846976 := Nat.lt_of_le_of_lt Nat.and_le_left ham
  have hkit' : (kit &&& maskKit) < 1152921504606846976 := Nat.lt_of_le_of_lt Nat.and_le_left hkit
  have hsub : ∀ a m r : Nat, ((a &&& m) &&& r) = r → (a &&& r) = r := by
    intro a m r h
    apply Nat.eq_of_testBit_eq
    intro i
    have hi : ((a &&& m) &&& r).testBit i = r.testBit i := congrArg (fun x => x.testBit i) h
    simp only [Nat.testBit_and] at hi ⊢
    cases ha : a.testBit i <;> cases hm : m.testBit i <;> cases hr : r.testBit i <;> simp_all
  have hfwd :
      touch_kit_kernel_kit_cap_allowed_p_typed
        ((am &&& maskAm : Nat) : Int) ((kit &&& maskKit : Nat) : Int) (ram : Int) (rkit : Int) = true →
      touch_kit_kernel_kit_cap_allowed_p_typed (am : Int) (kit : Int) (ram : Int) (rkit : Int) = true := by
    intro h
    rw [(tk_cap_2_exact_subset (am &&& maskAm) (kit &&& maskKit) ram rkit ham' hkit' hram hrkit).1] at h
    rw [(tk_cap_2_exact_subset am kit ram rkit ham hkit hram hrkit).1]
    exact ⟨hsub am maskAm ram h.1, hsub kit maskKit rkit h.2⟩
  refine ⟨hfwd, ?_⟩
  intro hf
  cases h : touch_kit_kernel_kit_cap_allowed_p_typed
      ((am &&& maskAm : Nat) : Int) ((kit &&& maskKit : Nat) : Int) (ram : Int) (rkit : Int)
  · rfl
  · have ht := hfwd h
    rw [hf] at ht
    contradiction

-- ===========================================================================
-- Suite 4: Slider Quantization, WCAG Contrast, Grid & Pagination (TK-CTRL-1..5)
-- ===========================================================================

private theorem slider_snap_clean (val lo hi step : Int)
    (hlo : -536870911 ≤ lo) (hlh : lo ≤ hi) (hhi : hi ≤ 536870911)
    (hs1 : 1 ≤ step) (hsm : step ≤ 536870911) :
    let cl := touch_proto_ids_am_clamp_i64_typed val lo hi
    let lastTick := lo + Int.fdiv (hi - lo) step * step
    touch_kit_kernel_slider_snap_q4_typed val lo hi step =
      if cl ≤ lastTick then
        let rem := Int.fmod (cl - lo) step
        let base := cl - rem
        if rem * 2 ≥ step then base + step else base
      else if cl - lastTick ≥ hi - cl then hi else lastTick := by
  have hlo61 : inFix61 lo := by unfold inFix61 aFxHalf; omega
  have hhi61 : inFix61 hi := by unfold inFix61 aFxHalf; omega
  have hs61 : inFix61 step := by unfold inFix61 aFxHalf; omega
  have hcmax61 : inFix61 536870911 := by unfold inFix61 aFxHalf; omega
  have hcmin61 : inFix61 (-536870911) := by unfold inFix61 aFxHalf; omega
  have hcl_b := clamp_bounds (x := val) hlh
  let cl := touch_proto_ids_am_clamp_i64_typed val lo hi
  have hcl61 : inFix61 cl := by unfold inFix61 aFxHalf; omega
  have hspan61 : inFix61 (hi - lo) := by unfold inFix61 aFxHalf; omega
  have hq_b : 0 ≤ Int.fdiv (hi - lo) step ∧ Int.fdiv (hi - lo) step * step ≤ hi - lo := by
    have h0q := Int.fdiv_nonneg (a := hi - lo) (b := step) (by omega) (by omega)
    have hdiv := Int.mul_fdiv_add_fmod (hi - lo) step
    have hrm := Int.fmod_nonneg_of_pos (hi - lo) (show 0 < step by omega)
    have hcomm := Int.mul_comm (Int.fdiv (hi - lo) step) step
    omega
  have hq_le : Int.fdiv (hi - lo) step ≤ hi - lo := by
    have hmul : Int.fdiv (hi - lo) step * 1 ≤ Int.fdiv (hi - lo) step * step :=
      Int.mul_le_mul_of_nonneg_left (by omega) hq_b.1
    omega
  have hq61 : inFix61 (Int.fdiv (hi - lo) step) := by unfold inFix61 aFxHalf; omega
  have hqs_0 : 0 ≤ Int.fdiv (hi - lo) step * step := Int.mul_nonneg hq_b.1 (by omega)
  have hqs61 : inFix61 (Int.fdiv (hi - lo) step * step) := by unfold inFix61 aFxHalf; omega
  let lastTick := lo + Int.fdiv (hi - lo) step * step
  have hlt61 : inFix61 lastTick := by unfold inFix61 aFxHalf; dsimp only [lastTick]; omega
  have hrem_b : 0 ≤ Int.fmod (cl - lo) step ∧ Int.fmod (cl - lo) step < step :=
    ⟨Int.fmod_nonneg_of_pos (cl - lo) (show 0 < step by omega),
     Int.fmod_lt_of_pos (cl - lo) (show 0 < step by omega)⟩
  have hcllo61 : inFix61 (cl - lo) := by unfold inFix61 aFxHalf; omega
  have hrem61 : inFix61 (Int.fmod (cl - lo) step) := by unfold inFix61 aFxHalf; omega
  have hbase61 : inFix61 (cl - Int.fmod (cl - lo) step) := by unfold inFix61 aFxHalf; omega
  have hr2_61 : inFix61 (Int.fmod (cl - lo) step * 2) := by unfold inFix61 aFxHalf; omega
  have hbs61 : inFix61 ((cl - Int.fmod (cl - lo) step) + step) := by unfold inFix61 aFxHalf; omega
  have hcllt61 : inFix61 (cl - lastTick) := by unfold inFix61 aFxHalf; dsimp only [lastTick]; omega
  have hhi_cl61 : inFix61 (hi - cl) := by unfold inFix61 aFxHalf; omega
  have h2_61 : inFix61 2 := by unfold inFix61 aFxHalf; omega
  have hguard_false :
      (((((decide (lo < -536870911)) || (decide (hi > 536870911))) ||
        (decide (lo > hi))) || (decide (step < 1))) || (decide (step > 536870911))) = false := by
    simp; omega
  unfold touch_kit_kernel_slider_snap_q4_typed
  simp only [touch_proto_ids_am_q4_coord_max_typed,
    show aFxSubInt 0 536870911 = -536870911 from rfl,
    fxWrap_eq hlo61, fxWrap_eq hhi61, fxWrap_eq hs61, fxWrap_eq hcmax61, fxWrap_eq hcmin61,
    show aFxWrap 1 = 1 from rfl, hguard_false, Bool.false_eq_true, ↓reduceDIte]
  rw [fxSubInt_eq hhi61 hlo61 hspan61,
      fxDivInt_eq hspan61 hs61 (by omega) hq61,
      fxMulInt_eq hq61 hs61 hqs61,
      fxAddInt_eq hlo61 hqs61 hlt61,
      fxWrap_eq hcl61, fxWrap_eq hlt61]
  by_cases hle : cl ≤ lastTick
  · simp only [cl, lastTick] at hle ⊢
    simp only [hle, ↓reduceDIte, ↓reduceIte]
    rw [fxSubInt_eq hcl61 hlo61 hcllo61,
        fxModInt_eq hcllo61 hs61 (by omega) hrem61,
        fxSubInt_eq hcl61 hrem61 hbase61,
        fxMulInt_eq hrem61 h2_61 hr2_61,
        fxWrap_eq hr2_61]
    by_cases htie : Int.fmod (cl - lo) step * 2 ≥ step
    · simp only [cl] at htie ⊢
      simp only [htie, ↓reduceDIte, ↓reduceIte]
      exact fxAddInt_eq hbase61 hs61 hbs61
    · simp only [cl] at htie ⊢
      simp only [htie, ↓reduceDIte, ↓reduceIte]
  · simp only [cl, lastTick] at hle ⊢
    simp only [hle, ↓reduceDIte, ↓reduceIte]
    rw [fxSubInt_eq hcl61 hlt61 hcllt61, fxSubInt_eq hhi61 hcl61 hhi_cl61,
        fxWrap_eq hcllt61, fxWrap_eq hhi_cl61]
    by_cases hhi_near : cl - lastTick ≥ hi - cl
    · simp only [cl, lastTick] at hhi_near ⊢
      simp only [hhi_near, ↓reduceDIte, ↓reduceIte]
    · simp only [cl, lastTick] at hhi_near ⊢
      simp only [hhi_near, ↓reduceDIte, ↓reduceIte]

private theorem slider_snap_aval (val lo hi step : Int)
    (hval : inFix61 val)
    (hlo : -536870911 ≤ lo) (hlh : lo ≤ hi) (hhi : hi ≤ 536870911)
    (hs1 : 1 ≤ step) (hsm : step ≤ 536870911) :
    touch_kit_kernel_slider_snap_q4 (AVal.int val) (AVal.int lo) (AVal.int hi) (AVal.int step) =
      AVal.int (touch_kit_kernel_slider_snap_q4_typed val lo hi step) := by
  have hlo61 : inFix61 lo := by unfold inFix61 aFxHalf; omega
  have hhi61 : inFix61 hi := by unfold inFix61 aFxHalf; omega
  have hs61 : inFix61 step := by unfold inFix61 aFxHalf; omega
  have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
  have h1 : inFix61 1 := by unfold inFix61 aFxHalf; omega
  have h2 : inFix61 2 := by unfold inFix61 aFxHalf; omega
  have hcmax61 : inFix61 536870911 := by unfold inFix61 aFxHalf; omega
  have hcmin61 : inFix61 (-536870911) := by unfold inFix61 aFxHalf; omega
  have hqmax : touch_proto_ids_am_q4_coord_max = AVal.int 536870911 := rfl
  let cl := touch_proto_ids_am_clamp_i64_typed val lo hi
  have hcl_b := clamp_bounds (x := val) hlh
  have hcl61 : inFix61 cl := by unfold inFix61 aFxHalf; omega
  have hspan61 : inFix61 (hi - lo) := by unfold inFix61 aFxHalf; omega
  have hq_b : 0 ≤ Int.fdiv (hi - lo) step ∧ Int.fdiv (hi - lo) step * step ≤ hi - lo := by
    have h0q := Int.fdiv_nonneg (a := hi - lo) (b := step) (by omega) (by omega)
    have hdiv := Int.mul_fdiv_add_fmod (hi - lo) step
    have hrm := Int.fmod_nonneg_of_pos (hi - lo) (show 0 < step by omega)
    have hcomm := Int.mul_comm (Int.fdiv (hi - lo) step) step
    omega
  have hq_le : Int.fdiv (hi - lo) step ≤ hi - lo := by
    have hmul : Int.fdiv (hi - lo) step * 1 ≤ Int.fdiv (hi - lo) step * step :=
      Int.mul_le_mul_of_nonneg_left (by omega) hq_b.1
    omega
  have hq61 : inFix61 (Int.fdiv (hi - lo) step) := by unfold inFix61 aFxHalf; omega
  have hqs_0 : 0 ≤ Int.fdiv (hi - lo) step * step := Int.mul_nonneg hq_b.1 (by omega)
  have hqs61 : inFix61 (Int.fdiv (hi - lo) step * step) := by unfold inFix61 aFxHalf; omega
  let lastTick := lo + Int.fdiv (hi - lo) step * step
  have hlt61 : inFix61 lastTick := by unfold inFix61 aFxHalf; dsimp only [lastTick]; omega
  have hrem_b : 0 ≤ Int.fmod (cl - lo) step ∧ Int.fmod (cl - lo) step < step :=
    ⟨Int.fmod_nonneg_of_pos (cl - lo) (show 0 < step by omega),
     Int.fmod_lt_of_pos (cl - lo) (show 0 < step by omega)⟩
  have hcllo61 : inFix61 (cl - lo) := by unfold inFix61 aFxHalf; omega
  have hrem61 : inFix61 (Int.fmod (cl - lo) step) := by unfold inFix61 aFxHalf; omega
  have hbase61 : inFix61 (cl - Int.fmod (cl - lo) step) := by unfold inFix61 aFxHalf; omega
  have hr2_61 : inFix61 (Int.fmod (cl - lo) step * 2) := by unfold inFix61 aFxHalf; omega
  have hbs61 : inFix61 ((cl - Int.fmod (cl - lo) step) + step) := by unfold inFix61 aFxHalf; omega
  have hcllt61 : inFix61 (cl - lastTick) := by unfold inFix61 aFxHalf; dsimp only [lastTick]; omega
  have hhi_cl61 : inFix61 (hi - cl) := by unfold inFix61 aFxHalf; omega
  rw [slider_snap_clean val lo hi step hlo hlh hhi hs1 hsm]
  unfold touch_kit_kernel_slider_snap_q4
  rw [in61_of_inFix61 hval, in61_of_inFix61 hlo61, in61_of_inFix61 hhi61, in61_of_inFix61 hs61,
      aGuard_true, aGuard_true, aGuard_true, aGuard_true,
      hqmax, fxSub_aval h0 hcmax61 hcmin61, show (0 : Int) - 536870911 = -536870911 from rfl]
  dsimp only
  rw [fxLt_aval hlo61 hcmin61, fxGt_aval hhi61 hcmax61, fxGt_aval hlo61 hhi61,
      fxLt_aval hs61 h1, fxGt_aval hs61 hcmax61]
  have hf1 : ¬ (lo < -536870911) := by omega
  have hf2 : ¬ (hi > 536870911) := by omega
  have hf3 : ¬ (lo > hi) := by omega
  have hf4 : ¬ (step < 1) := by omega
  have hf5 : ¬ (step > 536870911) := by omega
  simp only [hf1, hf2, hf3, hf4, hf5, decide_false, aTruth_aBool, Bool.false_eq_true, ↓reduceIte]
  rw [aval_clamp_eq hval hlo61 hhi61,
      fxSub_aval hhi61 hlo61 hspan61,
      fxDiv_aval hspan61 hs61 (by omega) hq61,
      fxMul_aval hq61 hs61 hqs61,
      fxAdd_aval hlo61 hqs61 hlt61,
      fxLe_aval hcl61 hlt61, aTruth_aBool]
  by_cases hle : cl ≤ lastTick
  · simp only [cl, lastTick] at hle ⊢
    simp only [hle, decide_true, ↓reduceIte]
    rw [fxSub_aval hcl61 hlo61 hcllo61,
        fxMod_aval hcllo61 hs61 (by omega) hrem61,
        fxSub_aval hcl61 hrem61 hbase61,
        fxMul_aval hrem61 h2 hr2_61,
        fxGe_aval hr2_61 hs61, aTruth_aBool]
    by_cases htie : Int.fmod (cl - lo) step * 2 ≥ step
    · simp only [cl] at htie ⊢
      simp only [htie, decide_true, ↓reduceIte]
      rw [fxAdd_aval hbase61 hs61 hbs61]
      exact ret61_of_inFix61 hbs61
    · simp only [cl] at htie ⊢
      simp only [htie, decide_false, Bool.false_eq_true, ↓reduceIte]
      exact ret61_of_inFix61 hbase61
  · simp only [cl, lastTick] at hle ⊢
    simp only [hle, decide_false, Bool.false_eq_true, ↓reduceIte]
    rw [fxSub_aval hcl61 hlt61 hcllt61, fxSub_aval hhi61 hcl61 hhi_cl61,
        fxGe_aval hcllt61 hhi_cl61, aTruth_aBool]
    by_cases hhi_near : cl - lastTick ≥ hi - cl
    · simp only [cl, lastTick] at hhi_near ⊢
      simp only [hhi_near, decide_true, ↓reduceIte]
      exact ret61_of_inFix61 hhi61
    · simp only [cl, lastTick] at hhi_near ⊢
      simp only [hhi_near, decide_false, Bool.false_eq_true, ↓reduceIte]
      exact ret61_of_inFix61 hlt61

private theorem slider_snap_opt_core (val lo hi step : Int)
    (hlo : -536870911 ≤ lo) (hlh : lo ≤ hi) (hhi : hi ≤ 536870911)
    (hs1 : 1 ≤ step) (hsm : step ≤ 536870911) :
    let cl := touch_proto_ids_am_clamp_i64_typed val lo hi
    let s := touch_kit_kernel_slider_snap_q4_typed val lo hi step
    lo ≤ s ∧ s ≤ hi ∧
    sliderPermittedTick lo hi step s ∧
    (∀ t : Int, sliderPermittedTick lo hi step t →
      Int.natAbs (s - cl) ≤ Int.natAbs (t - cl) ∧
      (Int.natAbs (s - cl) = Int.natAbs (t - cl) → t ≤ s)) := by
  let cl := touch_proto_ids_am_clamp_i64_typed val lo hi
  have hcl_b := clamp_bounds (x := val) hlh
  let qmax := Int.fdiv (hi - lo) step
  have hqmax_div := Int.mul_fdiv_add_fmod (hi - lo) step
  have hqmax_0 : 0 ≤ qmax := Int.fdiv_nonneg (by omega) (by omega)
  have hqmax_rm0 : 0 ≤ Int.fmod (hi - lo) step := Int.fmod_nonneg_of_pos (hi - lo) (show 0 < step by omega)
  have hqmax_rm1 : Int.fmod (hi - lo) step < step := Int.fmod_lt_of_pos (hi - lo) (show 0 < step by omega)
  let lastTick := lo + qmax * step
  have hqm_comm : qmax * step = step * qmax := Int.mul_comm qmax step
  have hqm_nonneg : 0 ≤ qmax * step := Int.mul_nonneg hqmax_0 (by omega)
  have hlt_b : lo ≤ lastTick ∧ lastTick ≤ hi ∧ hi < lastTick + step := by
    dsimp only [lastTick, qmax] at hqm_comm hqm_nonneg ⊢; omega
  have htick_le : ∀ k : Int, 0 ≤ k → lo + k * step ≤ hi → k ≤ qmax ∧ lo + k * step ≤ lastTick := by
    intro k hk0 hkle
    have hkq : k ≤ qmax := by
      by_cases hgt : k > qmax
      · have h1 : (qmax + 1) * step ≤ k * step := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
        have h2 : (qmax + 1) * step = qmax * step + step := by rw [Int.add_mul, Int.one_mul]
        omega
      · omega
    have hmul : k * step ≤ qmax * step := Int.mul_le_mul_of_nonneg_right hkq (by omega)
    exact ⟨hkq, by dsimp only [lastTick]; omega⟩
  rw [slider_snap_clean val lo hi step hlo hlh hhi hs1 hsm]
  change let s := if cl ≤ lastTick then
        let rem := Int.fmod (cl - lo) step
        let base := cl - rem
        if rem * 2 ≥ step then base + step else base
      else if cl - lastTick ≥ hi - cl then hi else lastTick
      lo ≤ s ∧ s ≤ hi ∧ sliderPermittedTick lo hi step s ∧
      (∀ t : Int, sliderPermittedTick lo hi step t →
        Int.natAbs (s - cl) ≤ Int.natAbs (t - cl) ∧
        (Int.natAbs (s - cl) = Int.natAbs (t - cl) → t ≤ s))
  dsimp only
  by_cases hle : cl ≤ lastTick
  · simp only [hle, ↓reduceIte]
    let q := Int.fdiv (cl - lo) step
    let rem := Int.fmod (cl - lo) step
    let base := cl - rem
    have hq_div := Int.mul_fdiv_add_fmod (cl - lo) step
    have hq_0 : 0 ≤ q := Int.fdiv_nonneg (by omega) (by omega)
    have hrem_0 : 0 ≤ rem := Int.fmod_nonneg_of_pos (cl - lo) (show 0 < step by omega)
    have hrem_1 : rem < step := Int.fmod_lt_of_pos (cl - lo) (show 0 < step by omega)
    have hq_comm : q * step = step * q := Int.mul_comm q step
    have hbase_eq : base = lo + q * step := by dsimp only [base, q, rem] at hq_comm ⊢; omega
    have hbase_b : lo ≤ base ∧ base ≤ cl ∧ base ≤ lastTick := by
      have hqs0 : 0 ≤ q * step := Int.mul_nonneg hq_0 (by omega)
      dsimp only [base, rem] at *; omega
    have htick_split : 0 < rem → ∀ t : Int, sliderPermittedTick lo hi step t → t ≤ base ∨ base + step ≤ t := by
      intro hrem_pos t ht
      rcases ht with rfl | ⟨k, hk0, rfl, hkle⟩
      · have hql : q < qmax := by
          by_cases hge : q ≥ qmax
          · have hmul : qmax * step ≤ q * step := Int.mul_le_mul_of_nonneg_right hge (by omega)
            dsimp only [lastTick] at hle; omega
          · omega
        have h1 : (q + 1) * step ≤ qmax * step := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
        have h2 : (q + 1) * step = q * step + step := by rw [Int.add_mul, Int.one_mul]
        right; dsimp only [lastTick] at hlt_b; omega
      · by_cases hkq : k ≤ q
        · left
          have hmul : k * step ≤ q * step := Int.mul_le_mul_of_nonneg_right hkq (by omega)
          omega
        · right
          have h1 : (q + 1) * step ≤ k * step := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
          have h2 : (q + 1) * step = q * step + step := by rw [Int.add_mul, Int.one_mul]
          omega
    by_cases htie : rem * 2 ≥ step
    · simp only [rem] at htie
      simp only [htie, ↓reduceIte]
      have hrem_pos : 0 < rem := by omega
      have hql : q < qmax := by
        by_cases hge : q ≥ qmax
        · have hmul : qmax * step ≤ q * step := Int.mul_le_mul_of_nonneg_right hge (by omega)
          dsimp only [lastTick] at hle; omega
        · omega
      have hbs_le_lt : base + step ≤ lastTick := by
        have h1 : (q + 1) * step ≤ qmax * step := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
        have h2 : (q + 1) * step = q * step + step := by rw [Int.add_mul, Int.one_mul]
        dsimp only [lastTick]; omega
      have hperm : sliderPermittedTick lo hi step (base + step) := by
        right
        refine ⟨q + 1, by omega, ?_, by omega⟩
        rw [Int.add_mul, Int.one_mul]; omega
      refine ⟨by omega, by omega, hperm, ?_⟩
      intro t ht
      rcases htick_split hrem_pos t ht with htl | htr <;> constructor <;> omega
    · simp only [rem] at htie
      simp only [htie, ↓reduceIte]
      have hperm : sliderPermittedTick lo hi step base :=
        Or.inr ⟨q, hq_0, hbase_eq, by omega⟩
      refine ⟨by omega, by omega, hperm, ?_⟩
      intro t ht
      by_cases hrz : rem = 0
      · constructor <;> omega
      · rcases htick_split (by omega) t ht with htl | htr <;> constructor <;> omega
  · simp only [hle, ↓reduceIte]
    have htick_split2 : ∀ t : Int, sliderPermittedTick lo hi step t → t = hi ∨ t ≤ lastTick := by
      intro t ht
      rcases ht with rfl | ⟨k, hk0, rfl, hkle⟩
      · exact Or.inl rfl
      · exact Or.inr (htick_le k hk0 hkle).2
    by_cases hhi_near : cl - lastTick ≥ hi - cl
    · simp only [hhi_near, ↓reduceIte]
      refine ⟨by omega, by omega, Or.inl rfl, ?_⟩
      intro t ht
      rcases htick_split2 t ht with rfl | htl <;> constructor <;> omega
    · simp only [hhi_near, ↓reduceIte]
      refine ⟨by omega, by omega, Or.inr ⟨qmax, hqmax_0, rfl, hlt_b.2.1⟩, ?_⟩
      intro t ht
      rcases htick_split2 t ht with rfl | htl <;> constructor <;> omega

/-- TK-CTRL-1: `slider-snap-q4` keeps results in `[lo, hi]`, fixes endpoints `lo` and `hi`, and matches `AVal`. -/
theorem tk_ctrl_1_slider_bounds_and_endpoints (val lo hi step : Int)
    (hval : inFix61 val)
    (hlo : -536870911 ≤ lo) (hlh : lo ≤ hi) (hhi : hi ≤ 536870911)
    (hs1 : 1 ≤ step) (hsm : step ≤ 536870911) :
    lo ≤ touch_kit_kernel_slider_snap_q4_typed val lo hi step ∧
    touch_kit_kernel_slider_snap_q4_typed val lo hi step ≤ hi ∧
    touch_kit_kernel_slider_snap_q4_typed lo lo hi step = lo ∧
    touch_kit_kernel_slider_snap_q4_typed hi lo hi step = hi ∧
    touch_kit_kernel_slider_snap_q4 (AVal.int val) (AVal.int lo) (AVal.int hi) (AVal.int step) =
      AVal.int (touch_kit_kernel_slider_snap_q4_typed val lo hi step) := by
  have hopt := slider_snap_opt_core val lo hi step hlo hlh hhi hs1 hsm
  have hopt_lo := slider_snap_opt_core lo lo hi step hlo hlh hhi hs1 hsm
  have hopt_hi := slider_snap_opt_core hi lo hi step hlo hlh hhi hs1 hsm
  have hcl_lo : touch_proto_ids_am_clamp_i64_typed lo lo hi = lo := by
    unfold touch_proto_ids_am_clamp_i64_typed; split <;> (try split) <;> omega
  have hcl_hi : touch_proto_ids_am_clamp_i64_typed hi lo hi = hi := by
    unfold touch_proto_ids_am_clamp_i64_typed; split <;> (try split) <;> omega
  have hlo_perm : sliderPermittedTick lo hi step lo :=
    Or.inr ⟨0, by omega, by omega, hlh⟩
  have hlo_eq : touch_kit_kernel_slider_snap_q4_typed lo lo hi step = lo := by
    have h := (hopt_lo.2.2.2 lo hlo_perm).1
    rw [hcl_lo] at h; omega
  have hhi_eq : touch_kit_kernel_slider_snap_q4_typed hi lo hi step = hi := by
    have h := (hopt_hi.2.2.2 hi (Or.inl rfl)).1
    rw [hcl_hi] at h; omega
  exact ⟨hopt.1, hopt.2.1, hlo_eq, hhi_eq, slider_snap_aval val lo hi step hval hlo hlh hhi hs1 hsm⟩

/-- TK-CTRL-2: `slider-snap-q4` returns a permitted tick minimizing distance to `clamp(val, lo, hi)` across all
    permitted ticks (including `(last_tick, hi]`), breaks exact ties round-half-up, and is idempotent and monotone. -/
theorem tk_ctrl_2_slider_nearest_tick_optimal (val val2 lo hi step : Int)
    (hlo : -536870911 ≤ lo) (hlh : lo ≤ hi) (hhi : hi ≤ 536870911)
    (hs1 : 1 ≤ step) (hsm : step ≤ 536870911) :
    let cl := touch_proto_ids_am_clamp_i64_typed val lo hi
    let s := touch_kit_kernel_slider_snap_q4_typed val lo hi step
    sliderPermittedTick lo hi step s ∧
    (∀ t : Int, sliderPermittedTick lo hi step t →
      Int.natAbs (s - cl) ≤ Int.natAbs (t - cl) ∧
      (Int.natAbs (s - cl) = Int.natAbs (t - cl) → t ≤ s)) ∧
    touch_kit_kernel_slider_snap_q4_typed s lo hi step = s ∧
    (val ≤ val2 → s ≤ touch_kit_kernel_slider_snap_q4_typed val2 lo hi step) := by
  have hopt1 := slider_snap_opt_core val lo hi step hlo hlh hhi hs1 hsm
  let s1 := touch_kit_kernel_slider_snap_q4_typed val lo hi step
  have hidem : touch_kit_kernel_slider_snap_q4_typed s1 lo hi step = s1 := by
    have hopt_s := slider_snap_opt_core s1 lo hi step hlo hlh hhi hs1 hsm
    have hcl_s : touch_proto_ids_am_clamp_i64_typed s1 lo hi = s1 := by
      unfold touch_proto_ids_am_clamp_i64_typed
      have hb1 := hopt1.1; have hb2 := hopt1.2.1
      split <;> (try split) <;> omega
    have h := (hopt_s.2.2.2 s1 hopt1.2.2.1).1
    rw [hcl_s] at h; omega
  refine ⟨hopt1.2.2.1, hopt1.2.2.2, hidem, ?_⟩
  intro hle
  have hopt2 := slider_snap_opt_core val2 lo hi step hlo hlh hhi hs1 hsm
  let cl1 := touch_proto_ids_am_clamp_i64_typed val lo hi
  let cl2 := touch_proto_ids_am_clamp_i64_typed val2 lo hi
  let s2 := touch_kit_kernel_slider_snap_q4_typed val2 lo hi step
  have hcl_le : cl1 ≤ cl2 := by
    unfold cl1 cl2 touch_proto_ids_am_clamp_i64_typed
    split <;> (try split) <;> (try split) <;> (try split) <;> omega
  by_cases hbad : s2 < s1
  · have h1 := hopt1.2.2.2 s2 hopt2.2.2.1
    have h2 := hopt2.2.2.2 s1 hopt1.2.2.1
    omega
  · omega

private def srgbLutInts : List Int :=
  [0, 20, 40, 60, 80, 99, 119, 139, 159, 179, 199, 219, 241, 264, 288, 313,
   340, 367, 396, 427, 458, 491, 526, 562, 599, 637, 677, 718, 761, 805, 851, 898,
   947, 997, 1048, 1101, 1156, 1212, 1270, 1330, 1391, 1453, 1517, 1583, 1651, 1720, 1790, 1863,
   1937, 2013, 2090, 2170, 2250, 2333, 2418, 2504, 2592, 2681, 2773, 2866, 2961, 3058, 3157, 3258,
   3360, 3464, 3570, 3678, 3788, 3900, 4014, 4129, 4247, 4366, 4488, 4611, 4736, 4864, 4993, 5124,
   5257, 5392, 5530, 5669, 5810, 5953, 6099, 6246, 6395, 6547, 6700, 6856, 7014, 7174, 7335, 7500,
   7666, 7834, 8004, 8177, 8352, 8528, 8708, 8889, 9072, 9258, 9445, 9635, 9828, 10022, 10219, 10417,
   10619, 10822, 11028, 11235, 11446, 11658, 11873, 12090, 12309, 12530, 12754, 12980, 13209, 13440, 13673, 13909,
   14146, 14387, 14629, 14874, 15122, 15371, 15623, 15878, 16135, 16394, 16656, 16920, 17187, 17456, 17727, 18001,
   18277, 18556, 18837, 19121, 19407, 19696, 19987, 20281, 20577, 20876, 21177, 21481, 21787, 22096, 22407, 22721,
   23038, 23357, 23678, 24002, 24329, 24658, 24990, 25325, 25662, 26001, 26344, 26688, 27036, 27386, 27739, 28094,
   28452, 28813, 29176, 29542, 29911, 30282, 30656, 31033, 31412, 31794, 32179, 32567, 32957, 33350, 33745, 34143,
   34544, 34948, 35355, 35764, 36176, 36591, 37008, 37429, 37852, 38278, 38706, 39138, 39572, 40009, 40449, 40891,
   41337, 41785, 42236, 42690, 43147, 43606, 44069, 44534, 45002, 45473, 45947, 46423, 46903, 47385, 47871, 48359,
   48850, 49344, 49841, 50341, 50844, 51349, 51858, 52369, 52884, 53401, 53921, 54445, 54971, 55500, 56032, 56567,
   57105, 57646, 58190, 58737, 59287, 59840, 60396, 60955, 61517, 62082, 62650, 63221, 63795, 64372, 64952, 65535]

private theorem srgbLutInts_len : srgbLutInts.length = 256 := rfl

private theorem srgbLutInts_all_ok :
    srgbLutInts.all (fun v => decide (0 ≤ v ∧ v ≤ 65535)) = true := by decide

private def wcagPow5 (x : Int) : Int := let x2 := x * x; x2 * x2 * x
private def wcagPow12 (x : Int) : Int := let x2 := x * x; let x4 := x2 * x2; x4 * x4 * x4
private def wcagDen12 : Int := 10761 ^ 12
private def wcagScale5 : Int := (2 * 65535) ^ 5

private theorem wcagPow5_eq (x : Int) : wcagPow5 x = x ^ 5 := by
  dsimp only [wcagPow5]
  simp only [Int.pow_succ, Int.pow_zero, Int.one_mul, Int.mul_assoc]

private theorem wcagPow12_eq (x : Int) : wcagPow12 x = x ^ 12 := by
  dsimp only [wcagPow12]
  simp only [Int.pow_succ, Int.pow_zero, Int.one_mul, Int.mul_assoc]

private def wcagCheckEntry (c : Nat) (y : Int) : Bool :=
  decide (0 ≤ y ∧ y ≤ 65535) &&
  if c ≤ 10 then
    decide (323 * (2 * y - 1) ≤ 2 * 6425 * (c : Int) ∧ 2 * 6425 * (c : Int) ≤ 323 * (2 * y + 1))
  else
    let rhs := wcagScale5 * wcagPow12 (40 * (c : Int) + 561)
    decide (1 ≤ y ∧ wcagPow5 (2 * y - 1) * wcagDen12 ≤ rhs ∧ rhs ≤ wcagPow5 (2 * y + 1) * wcagDen12)

private def wcagCheckList : Nat → List Int → Bool
  | _, [] => true
  | c, y :: ys => wcagCheckEntry c y && wcagCheckList (c + 1) ys

private theorem srgbLutInts_wcag_cert : wcagCheckList 0 srgbLutInts = true := by decide

private theorem wcagCheckList_getElem : ∀ (l : List Int) (base i : Nat) (hi : i < l.length),
    wcagCheckList base l = true → wcagCheckEntry (base + i) (l[i]'hi) = true
  | [], _, _, hi, _ => absurd hi (Nat.not_lt_zero _)
  | _ :: _, _, 0, _, h => by
    simp only [wcagCheckList, Bool.and_eq_true] at h
    simpa using h.1
  | _ :: ys, base, i + 1, hi, h => by
    simp only [wcagCheckList, Bool.and_eq_true] at h
    have hi' : i < ys.length := Nat.lt_of_succ_lt_succ hi
    have hrec := wcagCheckList_getElem ys (base + 1) i hi' h.2
    have hidx : base + (i + 1) = (base + 1) + i := by omega
    rw [hidx]; exact hrec

private theorem int_pow_le_of_le_nonneg {a b : Int} (ha : 0 ≤ a) (hab : a ≤ b) :
    ∀ k : Nat, a ^ k ≤ b ^ k
  | 0 => by simp only [Int.pow_zero]; exact Int.le_refl 1
  | k + 1 => by
    have ih := int_pow_le_of_le_nonneg ha hab k
    have h0ak : 0 ≤ a ^ k := Int.pow_nonneg ha
    simp only [Int.pow_succ]
    exact Int.le_trans (Int.mul_le_mul_of_nonneg_right ih ha) (Int.mul_le_mul_of_nonneg_left hab (Int.le_trans h0ak ih))

private theorem int_pow_lt_of_lt_nonneg {a b : Int} (ha : 0 ≤ a) (hab : a < b) :
    ∀ k : Nat, a ^ (k + 1) < b ^ (k + 1)
  | 0 => by simp only [Int.pow_succ, Int.pow_zero, Int.one_mul]; exact hab
  | k + 1 => by
    have ih := int_pow_lt_of_lt_nonneg ha hab k
    have h0b : 0 < b := by omega
    have h0ak : 0 ≤ a ^ (k + 1) := Int.pow_nonneg ha
    have h1 : a ^ (k + 1) * a ≤ a ^ (k + 1) * b := Int.mul_le_mul_of_nonneg_left (Int.le_of_lt hab) h0ak
    have h2 : a ^ (k + 1) * b < b ^ (k + 1) * b := Int.mul_lt_mul_of_pos_right ih h0b
    rw [Int.pow_succ a (k + 1), Int.pow_succ b (k + 1)]
    exact Int.lt_of_le_of_lt h1 h2

private theorem int_le_of_pow5_le {a b : Int} (ha : 0 ≤ a) (hb : 0 ≤ b) (h : a ^ 5 ≤ b ^ 5) : a ≤ b := by
  by_cases hgt : b < a
  · have hlt : b ^ 5 < a ^ 5 := int_pow_lt_of_lt_nonneg hb hgt 4
    omega
  · omega

private theorem int_mul_pow (a b : Int) : ∀ k : Nat, (a * b) ^ k = a ^ k * b ^ k
  | 0 => by simp only [Int.pow_zero]; rfl
  | k + 1 => by
    simp only [Int.pow_succ, int_mul_pow a b k]
    calc a ^ k * b ^ k * (a * b) = a ^ k * (b ^ k * (a * b)) := Int.mul_assoc _ _ _
      _ = a ^ k * (a * (b ^ k * b)) := by rw [Int.mul_left_comm (b ^ k) a b]
      _ = a ^ k * a * (b ^ k * b) := (Int.mul_assoc _ _ _).symm

private theorem wcag_chan_diff_from_half_ulp
    {c y s val : Int} (hc0 : 0 ≤ c) (hc1 : c ≤ 255) (hs : 0 < s)
    (hy : wcagLinHalfUlp c y) (hy1 : c > 10 → 1 ≤ y) (hv : wcagChanFloor c s val) :
    2 * s * y - s - 2 ≤ 2 * val ∧ 2 * val ≤ 2 * s * y + s := by
  rcases hy with ⟨hy0, hy255, hy_if⟩
  rcases hv with ⟨hv0, hvs, hv_if⟩
  by_cases hc10 : c ≤ 10
  · simp only [hc10, ↓reduceIte] at hy_if hv_if
    have hmul_lo := Int.mul_le_mul_of_nonneg_right hy_if.1 (Int.le_of_lt hs)
    have hmul_hi := Int.mul_le_mul_of_nonneg_right hy_if.2 (Int.le_of_lt hs)
    have h1 : 323 * (2 * y - 1) * s = 323 * (2 * s * y - s) := by
      rw [Int.mul_assoc, Int.sub_mul, Int.one_mul, Int.mul_assoc, Int.mul_comm y s, ← Int.mul_assoc 2 s y]
    have h2 : 323 * (2 * y + 1) * s = 323 * (2 * s * y + s) := by
      rw [Int.mul_assoc, Int.add_mul, Int.one_mul, Int.mul_assoc, Int.mul_comm y s, ← Int.mul_assoc 2 s y]
    have h3 : 2 * 6425 * c * s = 2 * (6425 * c * s) := by
      rw [Int.mul_assoc 2 6425 c, Int.mul_assoc 2 (6425 * c) s]
    rw [h1, h3] at hmul_lo
    rw [h2, h3] at hmul_hi
    omega
  · simp only [hc10, ↓reduceIte] at hy_if hv_if
    have hypos : 1 ≤ y := hy1 (by omega)
    have hden_pos : 0 < (10761 : Int) ^ 12 := by decide
    have hscale : ((2 * 65535) ^ 5) * (s ^ 5) = (2 ^ 5) * ((65535 * s) ^ 5) := by
      rw [int_mul_pow 2 65535 5, int_mul_pow 65535 s 5, Int.mul_assoc]
    have hs5_nn : 0 ≤ s ^ 5 := Int.pow_nonneg (Int.le_of_lt hs)
    have h25_nn : 0 ≤ (2 : Int) ^ 5 := by decide
    have hlo_step : ((s * (2 * y - 1)) ^ 5) * (10761 ^ 12) ≤ ((2 * (val + 1)) ^ 5) * (10761 ^ 12) := by
      have hA := Int.mul_le_mul_of_nonneg_right hy_if.1 hs5_nn
      have hB := Int.mul_le_mul_of_nonneg_left hv_if.2 h25_nn
      have hL : ((2 * y - 1) ^ 5) * (10761 ^ 12) * (s ^ 5) = ((s * (2 * y - 1)) ^ 5) * (10761 ^ 12) := by
        rw [Int.mul_right_comm, ← int_mul_pow (2 * y - 1) s 5, Int.mul_comm (2 * y - 1) s]
      have hM : ((2 * 65535) ^ 5) * ((40 * c + 561) ^ 12) * (s ^ 5) =
                (2 ^ 5) * (((65535 * s) ^ 5) * ((40 * c + 561) ^ 12)) := by
        rw [Int.mul_right_comm, hscale, Int.mul_assoc]
      have hR : (2 ^ 5) * (((val + 1) ^ 5) * (10761 ^ 12)) = ((2 * (val + 1)) ^ 5) * (10761 ^ 12) := by
        rw [← Int.mul_assoc, ← int_mul_pow 2 (val + 1) 5]
      rw [hL, hM] at hA; rw [hR] at hB
      exact Int.le_trans hA hB
    have hhi_step : ((2 * val) ^ 5) * (10761 ^ 12) ≤ ((s * (2 * y + 1)) ^ 5) * (10761 ^ 12) := by
      have hA := Int.mul_le_mul_of_nonneg_left hv_if.1 h25_nn
      have hB := Int.mul_le_mul_of_nonneg_right hy_if.2 hs5_nn
      have hL : (2 ^ 5) * ((val ^ 5) * (10761 ^ 12)) = ((2 * val) ^ 5) * (10761 ^ 12) := by
        rw [← Int.mul_assoc, ← int_mul_pow 2 val 5]
      have hM : ((2 * 65535) ^ 5) * ((40 * c + 561) ^ 12) * (s ^ 5) =
                (2 ^ 5) * (((65535 * s) ^ 5) * ((40 * c + 561) ^ 12)) := by
        rw [Int.mul_right_comm, hscale, Int.mul_assoc]
      have hR : ((2 * y + 1) ^ 5) * (10761 ^ 12) * (s ^ 5) = ((s * (2 * y + 1)) ^ 5) * (10761 ^ 12) := by
        rw [Int.mul_right_comm, ← int_mul_pow (2 * y + 1) s 5, Int.mul_comm (2 * y + 1) s]
      rw [hL] at hA; rw [hM, hR] at hB
      exact Int.le_trans hA hB
    have hlo_p5 : (s * (2 * y - 1)) ^ 5 ≤ (2 * (val + 1)) ^ 5 := by
      by_cases hgt : (2 * (val + 1)) ^ 5 < (s * (2 * y - 1)) ^ 5
      · have := Int.mul_lt_mul_of_pos_right hgt hden_pos; omega
      · omega
    have hhi_p5 : (2 * val) ^ 5 ≤ (s * (2 * y + 1)) ^ 5 := by
      by_cases hgt : (s * (2 * y + 1)) ^ 5 < (2 * val) ^ 5
      · have := Int.mul_lt_mul_of_pos_right hgt hden_pos; omega
      · omega
    have hlo_lin := int_le_of_pow5_le (Int.mul_nonneg (Int.le_of_lt hs) (by omega)) (by omega) hlo_p5
    have hhi_lin := int_le_of_pow5_le (by omega) (Int.mul_nonneg (Int.le_of_lt hs) (by omega)) hhi_p5
    have he1 : s * (2 * y - 1) = 2 * s * y - s := by
      rw [Int.mul_sub, Int.mul_one, ← Int.mul_assoc, Int.mul_comm s 2]
    have he2 : s * (2 * y + 1) = 2 * s * y + s := by
      rw [Int.mul_add, Int.mul_one, ← Int.mul_assoc, Int.mul_comm s 2]
    rw [he1] at hlo_lin; rw [he2] at hhi_lin
    omega

private theorem discrete_ivt (P : Nat → Prop) [DecidablePred P] :
    ∀ n : Nat, P 0 → ¬ P (n + 1) → ∃ k : Nat, k ≤ n ∧ P k ∧ ¬ P (k + 1)
  | 0, h0, h1 => ⟨0, Nat.le_refl 0, h0, h1⟩
  | n + 1, h0, h2 => by
    by_cases hmid : P (n + 1)
    · exact ⟨n + 1, Nat.le_refl _, hmid, h2⟩
    · rcases discrete_ivt P n h0 hmid with ⟨k, hkn, hk, hkn1⟩
      exact ⟨k, Nat.le_trans hkn (Nat.le_succ n), hk, hkn1⟩

private theorem wcag_chan_floor_exists (c s : Int) (hc0 : 0 ≤ c) (hc1 : c ≤ 255) (hs : 0 < s) :
    ∃ val : Int, wcagChanFloor c s val := by
  by_cases hc10 : c ≤ 10
  · let val := Int.fdiv (6425 * c * s) 323
    have hdiv := Int.mul_fdiv_add_fmod (6425 * c * s) 323
    have hrm0 := Int.fmod_nonneg_of_pos (6425 * c * s) (show (0 : Int) < 323 by omega)
    have hrm1 := Int.fmod_lt_of_pos (6425 * c * s) (show (0 : Int) < 323 by omega)
    have hnum0 : 0 ≤ 6425 * c * s := Int.mul_nonneg (by omega) (Int.le_of_lt hs)
    have hv0 : 0 ≤ val := Int.fdiv_nonneg hnum0 (by omega)
    have hnum_hi : 6425 * c * s ≤ 64250 * s := by
      have h := Int.mul_le_mul_of_nonneg_right (show 6425 * c ≤ 64250 by omega) (Int.le_of_lt hs)
      exact h
    have hvs : val ≤ 65535 * s := by dsimp only [val]; omega
    refine ⟨val, hv0, hvs, ?_⟩
    simp only [hc10, ↓reduceIte]; dsimp only [val]; omega
  · let rhs := ((65535 * s) ^ 5) * ((40 * c + 561) ^ 12)
    let P : Nat → Prop := fun k => ((k : Int) ^ 5) * (10761 ^ 12) ≤ rhs
    have hP0 : P 0 := by
      dsimp only [P, rhs]
      have h1 : ((0 : Nat) : Int) ^ 5 * (10761 ^ 12) = 0 := by decide
      rw [h1]
      exact Int.mul_nonneg (Int.pow_nonneg (by omega)) (Int.pow_nonneg (by omega))
    let N : Nat := (65535 * s).toNat
    have hN_eq : (N : Int) = 65535 * s := Int.toNat_of_nonneg (by omega)
    have hPtop : ¬ P (N + 1) := by
      dsimp only [P, rhs]
      intro hle
      have h1 : ((65535 * s) ^ 5) < (((N + 1 : Nat) : Int) ^ 5) :=
        int_pow_lt_of_lt_nonneg (by omega) (by omega) 4
      have h2 : (40 * c + 561) ^ 12 ≤ (10761 : Int) ^ 12 :=
        int_pow_le_of_le_nonneg (by omega) (by omega) 12
      have hden_pos : 0 < (10761 : Int) ^ 12 := by decide
      have h3 : ((65535 * s) ^ 5) * ((40 * c + 561) ^ 12) ≤ ((65535 * s) ^ 5) * (10761 ^ 12) :=
        Int.mul_le_mul_of_nonneg_left h2 (Int.pow_nonneg (by omega))
      have h4 : ((65535 * s) ^ 5) * (10761 ^ 12) < (((N + 1 : Nat) : Int) ^ 5) * (10761 ^ 12) :=
        Int.mul_lt_mul_of_pos_right h1 hden_pos
      omega
    rcases discrete_ivt P N hP0 hPtop with ⟨k, hkN, hkP, hkNot⟩
    refine ⟨(k : Int), by omega, by omega, ?_⟩
    simp only [hc10, ↓reduceIte]
    dsimp only [P, rhs] at hkP hkNot
    have hk1 : ((k + 1 : Nat) : Int) = (k : Int) + 1 := by omega
    rw [hk1] at hkNot
    exact ⟨hkP, by omega⟩

private theorem srgb_chan_lin_bounds (c : Int) (hc : inFix61 c) :
    ∃ v : Int,
      touch_kit_kernel_srgb_chan_lin_q16 (AVal.int c) = AVal.int v ∧
      0 ≤ v ∧ v ≤ 65535 ∧
      (c = 0 → v = 0) ∧
      (c = 255 → v = 65535) ∧
      (0 ≤ c → c ≤ 255 → wcagLinHalfUlp c v ∧ (c > 10 → 1 ≤ v)) := by
  have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
  have h255 : inFix61 255 := by unfold inFix61 aFxHalf; omega
  let idx := touch_proto_ids_am_clamp_i64_typed c 0 255
  have hidx_b := clamp_bounds (x := c) (lo := 0) (hi := 255) (by omega)
  have hidx_lt : idx.toNat < srgbLutInts.length := by rw [srgbLutInts_len]; omega
  let v := srgbLutInts[idx.toNat]'hidx_lt
  have hv_b : 0 ≤ v ∧ v ≤ 65535 := by
    have hmem : v ∈ srgbLutInts := List.getElem_mem hidx_lt
    have hall := List.all_eq_true.mp srgbLutInts_all_ok v hmem
    exact of_decide_eq_true hall
  have hv61 : inFix61 v := by unfold inFix61 aFxHalf; omega
  have hget : (srgbLutInts.map AVal.int)[idx.toNat]? = some (AVal.int v) := by
    rw [List.getElem?_map, List.getElem?_eq_getElem hidx_lt]
    rfl
  have hnotneg : ¬ (idx < 0) := by omega
  refine ⟨v, ?_, hv_b.1, hv_b.2, ?_, ?_, ?_⟩
  · unfold touch_kit_kernel_srgb_chan_lin_q16
    rw [in61_of_inFix61 hc, aGuard_true, aval_clamp_eq hc h0 h255]
    change aRet61 (aAt (AVal.vec (srgbLutInts.map AVal.int)) (AVal.int idx)) = AVal.int v
    simp only [aAt, aVecRef, hnotneg, ↓reduceIte, hget]
    exact ret61_of_inFix61 hv61
  · intro hc0; subst hc0
    have hiz : idx = 0 := rfl
    change srgbLutInts[idx.toNat]'hidx_lt = 0
    simp [hiz, srgbLutInts]
  · intro hc255; subst hc255
    have hi255 : idx = 255 := rfl
    change srgbLutInts[idx.toNat]'hidx_lt = 65535
    simp [hi255, srgbLutInts]
  · intro hc0 hc255
    have hidx_eq : idx = c := by
      dsimp only [idx]
      unfold touch_proto_ids_am_clamp_i64_typed
      split <;> (try split) <;> omega
    have hnat_eq : (idx.toNat : Int) = c := by omega
    have hchk := wcagCheckList_getElem srgbLutInts 0 idx.toNat hidx_lt srgbLutInts_wcag_cert
    simp only [Nat.zero_add, wcagCheckEntry, Bool.and_eq_true] at hchk
    have hchk2 := hchk.2
    by_cases hc10 : idx.toNat ≤ 10
    · have hc10i : c ≤ 10 := by omega
      simp only [hc10, ↓reduceIte] at hchk2
      have hdec := of_decide_eq_true hchk2
      rw [hnat_eq] at hdec
      refine ⟨⟨hv_b.1, hv_b.2, ?_⟩, fun hgt => by omega⟩
      simp only [hc10i, ↓reduceIte]; exact hdec
    · have hc10i : ¬ (c ≤ 10) := by omega
      simp only [hc10, ↓reduceIte] at hchk2
      have hdec := of_decide_eq_true hchk2
      rw [hnat_eq, wcagPow5_eq, wcagPow5_eq, wcagPow12_eq] at hdec
      dsimp only [wcagScale5, wcagDen12] at hdec
      refine ⟨⟨hv_b.1, hv_b.2, ?_⟩, fun _ => hdec.1⟩
      simp only [hc10i, ↓reduceIte]; exact ⟨hdec.2.1, hdec.2.2⟩

private theorem rgba_channels_aval (c : Int) (hc : inFix61 c) :
    touch_kit_kernel_rgba_r (AVal.int c) = AVal.int (touch_kit_kernel_rgba_r_typed c) ∧
    touch_kit_kernel_rgba_g (AVal.int c) = AVal.int (touch_kit_kernel_rgba_g_typed c) ∧
    touch_kit_kernel_rgba_b (AVal.int c) = AVal.int (touch_kit_kernel_rgba_b_typed c) ∧
    touch_kit_kernel_rgba_a (AVal.int c) = AVal.int (touch_kit_kernel_rgba_a_typed c) ∧
    0 ≤ touch_kit_kernel_rgba_r_typed c ∧ touch_kit_kernel_rgba_r_typed c ≤ 255 ∧
    0 ≤ touch_kit_kernel_rgba_g_typed c ∧ touch_kit_kernel_rgba_g_typed c ≤ 255 ∧
    0 ≤ touch_kit_kernel_rgba_b_typed c ∧ touch_kit_kernel_rgba_b_typed c ≤ 255 ∧
    0 ≤ touch_kit_kernel_rgba_a_typed c ∧ touch_kit_kernel_rgba_a_typed c ≤ 255 := by
  have h8 : inFix61 8 := by unfold inFix61 aFxHalf; omega
  have h16 : inFix61 16 := by unfold inFix61 aFxHalf; omega
  have h24 : inFix61 24 := by unfold inFix61 aFxHalf; omega
  have h255 : inFix61 255 := by unfold inFix61 aFxHalf; omega
  have hr_b := fxAndInt_mask255_bounds (aFxShrInt c 24)
  have hg_b := fxAndInt_mask255_bounds (aFxShrInt c 16)
  have hb_b := fxAndInt_mask255_bounds (aFxShrInt c 8)
  have ha_b := fxAndInt_mask255_bounds c
  refine ⟨?_, ?_, ?_, ?_, hr_b.1, hr_b.2, hg_b.1, hg_b.2, hb_b.1, hb_b.2, ha_b.1, ha_b.2⟩
  · unfold touch_kit_kernel_rgba_r touch_kit_kernel_rgba_r_typed
    rw [in61_of_inFix61 hc, aGuard_true, fxShr_aval hc h24, fxAnd_aval (fxShrInt_inFix61 _ _) h255]
    exact ret61_of_inFix61 (fxAndInt_inFix61 _ _)
  · unfold touch_kit_kernel_rgba_g touch_kit_kernel_rgba_g_typed
    rw [in61_of_inFix61 hc, aGuard_true, fxShr_aval hc h16, fxAnd_aval (fxShrInt_inFix61 _ _) h255]
    exact ret61_of_inFix61 (fxAndInt_inFix61 _ _)
  · unfold touch_kit_kernel_rgba_b touch_kit_kernel_rgba_b_typed
    rw [in61_of_inFix61 hc, aGuard_true, fxShr_aval hc h8, fxAnd_aval (fxShrInt_inFix61 _ _) h255]
    exact ret61_of_inFix61 (fxAndInt_inFix61 _ _)
  · unfold touch_kit_kernel_rgba_a touch_kit_kernel_rgba_a_typed
    rw [in61_of_inFix61 hc, aGuard_true, fxAnd_aval hc h255]
    exact ret61_of_inFix61 (fxAndInt_inFix61 _ _)

private theorem wcag_lum_bounds (rgba : Int) (hc : inFix61 rgba) :
    ∃ lum : Int,
      touch_kit_kernel_wcag_lum_q16 (AVal.int rgba) = AVal.int lum ∧
      0 ≤ lum ∧ lum ≤ 65535 ∧
      (rgba = 255 → lum = 0) ∧
      (rgba = 4294967295 → lum = 65535) ∧
      (∀ s rRef gRef bRef : Int, 0 < s →
        wcagChanFloor (touch_kit_kernel_rgba_r_typed rgba) s rRef →
        wcagChanFloor (touch_kit_kernel_rgba_g_typed rgba) s gRef →
        wcagChanFloor (touch_kit_kernel_rgba_b_typed rgba) s bRef →
        let S := 10000 * s
        let lRef := 2126 * rRef + 7152 * gRef + 722 * bRef
        0 ≤ lRef ∧ lRef ≤ 65535 * S ∧
        -3 * S ≤ 2 * (lRef - S * lum) ∧ 2 * (lRef - S * lum) ≤ 3 * S) := by
  have hch := rgba_channels_aval rgba hc
  have hr61 : inFix61 (touch_kit_kernel_rgba_r_typed rgba) := by unfold inFix61 aFxHalf; omega
  have hg61 : inFix61 (touch_kit_kernel_rgba_g_typed rgba) := by unfold inFix61 aFxHalf; omega
  have hb61 : inFix61 (touch_kit_kernel_rgba_b_typed rgba) := by unfold inFix61 aFxHalf; omega
  rcases srgb_chan_lin_bounds _ hr61 with ⟨lr, hlr_eq, hlr0, hlr1, hlr_z, hlr_w, hlr_cert⟩
  rcases srgb_chan_lin_bounds _ hg61 with ⟨lg, hlg_eq, hlg0, hlg1, hlg_z, hlg_w, hlg_cert⟩
  rcases srgb_chan_lin_bounds _ hb61 with ⟨lb, hlb_eq, hlb0, hlb1, hlb_z, hlb_w, hlb_cert⟩
  have h2126 : inFix61 2126 := by unfold inFix61 aFxHalf; omega
  have h7152 : inFix61 7152 := by unfold inFix61 aFxHalf; omega
  have h722 : inFix61 722 := by unfold inFix61 aFxHalf; omega
  have h10000 : inFix61 10000 := by unfold inFix61 aFxHalf; omega
  have hlr61 : inFix61 lr := by unfold inFix61 aFxHalf; omega
  have hlg61 : inFix61 lg := by unfold inFix61 aFxHalf; omega
  have hlb61 : inFix61 lb := by unfold inFix61 aFxHalf; omega
  have hm1 : inFix61 (2126 * lr) := by unfold inFix61 aFxHalf; omega
  have hm2 : inFix61 (7152 * lg) := by unfold inFix61 aFxHalf; omega
  have hm3 : inFix61 (722 * lb) := by unfold inFix61 aFxHalf; omega
  have ha1 : inFix61 (2126 * lr + 7152 * lg) := by unfold inFix61 aFxHalf; omega
  have hnum_b : 0 ≤ 2126 * lr + 7152 * lg + 722 * lb ∧ 2126 * lr + 7152 * lg + 722 * lb ≤ 655350000 := by omega
  have ha2 : inFix61 (2126 * lr + 7152 * lg + 722 * lb) := by unfold inFix61 aFxHalf; omega
  let lum := Int.fdiv (2126 * lr + 7152 * lg + 722 * lb) 10000
  have hlum_b : 0 ≤ lum ∧ lum ≤ 65535 := by
    have h0l : 0 ≤ lum := Int.fdiv_nonneg hnum_b.1 (by omega)
    have hdiv := Int.mul_fdiv_add_fmod (2126 * lr + 7152 * lg + 722 * lb) 10000
    have hrm := Int.fmod_nonneg_of_pos (2126 * lr + 7152 * lg + 722 * lb) (show (0 : Int) < 10000 by omega)
    omega
  have hlum61 : inFix61 lum := by unfold inFix61 aFxHalf; omega
  refine ⟨lum, ?_, hlum_b.1, hlum_b.2, ?_, ?_, ?_⟩
  · unfold touch_kit_kernel_wcag_lum_q16
    rw [in61_of_inFix61 hc, aGuard_true, hch.1, hch.2.1, hch.2.2.1, hlr_eq, hlg_eq, hlb_eq]
    dsimp only
    rw [fxMul_aval h2126 hlr61 hm1, fxMul_aval h7152 hlg61 hm2, fxMul_aval h722 hlb61 hm3,
        fxAdd_aval hm1 hm2 ha1, fxAdd_aval ha1 hm3 ha2,
        fxDiv_aval ha2 h10000 (by omega) hlum61, ret61_of_inFix61 hlum61]
  · intro heq; subst heq
    have hr0 : touch_kit_kernel_rgba_r_typed 255 = 0 := by decide
    have hg0 : touch_kit_kernel_rgba_g_typed 255 = 0 := by decide
    have hb0 : touch_kit_kernel_rgba_b_typed 255 = 0 := by decide
    have h1 := hlr_z hr0; have h2 := hlg_z hg0; have h3 := hlb_z hb0
    dsimp only [lum]; rw [h1, h2, h3]; rfl
  · intro heq; subst heq
    have hr255 : touch_kit_kernel_rgba_r_typed 4294967295 = 255 := by decide
    have hg255 : touch_kit_kernel_rgba_g_typed 4294967295 = 255 := by decide
    have hb255 : touch_kit_kernel_rgba_b_typed 4294967295 = 255 := by decide
    have h1 := hlr_w hr255; have h2 := hlg_w hg255; have h3 := hlb_w hb255
    dsimp only [lum]; rw [h1, h2, h3]; decide
  · intro s rRef gRef bRef hs hrF hgF hbF
    dsimp only
    have hrC := hlr_cert hch.2.2.2.2.1 hch.2.2.2.2.2.1
    have hgC := hlg_cert hch.2.2.2.2.2.2.1 hch.2.2.2.2.2.2.2.1
    have hbC := hlb_cert hch.2.2.2.2.2.2.2.2.1 hch.2.2.2.2.2.2.2.2.2.1
    have hrd := wcag_chan_diff_from_half_ulp hch.2.2.2.2.1 hch.2.2.2.2.2.1 hs hrC.1 hrC.2 hrF
    have hgd := wcag_chan_diff_from_half_ulp hch.2.2.2.2.2.2.1 hch.2.2.2.2.2.2.2.1 hs hgC.1 hgC.2 hgF
    have hbd := wcag_chan_diff_from_half_ulp hch.2.2.2.2.2.2.2.2.1 hch.2.2.2.2.2.2.2.2.2.1 hs hbC.1 hbC.2 hbF
    have hdiv := Int.mul_fdiv_add_fmod (2126 * lr + 7152 * lg + 722 * lb) 10000
    have hrm0 := Int.fmod_nonneg_of_pos (2126 * lr + 7152 * lg + 722 * lb) (show (0 : Int) < 10000 by omega)
    have hrm1 := Int.fmod_lt_of_pos (2126 * lr + 7152 * lg + 722 * lb) (show (0 : Int) < 10000 by omega)
    have hlum_lo : 10000 * lum ≤ 2126 * lr + 7152 * lg + 722 * lb := by dsimp only [lum]; omega
    have hlum_hi : 2126 * lr + 7152 * lg + 722 * lb ≤ 10000 * lum + 9999 := by dsimp only [lum]; omega
    have hs_lo := Int.mul_le_mul_of_nonneg_left hlum_lo (show 0 ≤ 2 * s by omega)
    have hs_hi := Int.mul_le_mul_of_nonneg_left hlum_hi (show 0 ≤ 2 * s by omega)
    have h2s_lum : 2 * s * (10000 * lum) = 2 * (10000 * s * lum) := by
      calc 2 * s * (10000 * lum) = 2 * (s * (10000 * lum)) := Int.mul_assoc 2 s (10000 * lum)
        _ = 2 * (10000 * (s * lum)) := by rw [Int.mul_left_comm s 10000 lum]
        _ = 2 * (10000 * s * lum) := by rw [Int.mul_assoc 10000 s lum]
    have h2s_sum : 2 * s * (2126 * lr + 7152 * lg + 722 * lb) =
        2126 * (2 * s * lr) + 7152 * (2 * s * lg) + 722 * (2 * s * lb) := by
      rw [Int.mul_add, Int.mul_add,
          Int.mul_left_comm (2 * s) 2126 lr, Int.mul_left_comm (2 * s) 7152 lg, Int.mul_left_comm (2 * s) 722 lb]
    have h2s_hi : 2 * s * (10000 * lum + 9999) = 2 * (10000 * s * lum) + 19998 * s := by
      rw [Int.mul_add, h2s_lum, Int.mul_comm (2 * s) 9999, ← Int.mul_assoc 9999 2 s]; rfl
    rw [h2s_lum, h2s_sum] at hs_lo
    rw [h2s_sum, h2s_hi] at hs_hi
    have hr0 := hrF.1; have hr1 := hrF.2.1
    have hg0 := hgF.1; have hg1 := hgF.2.1
    have hb0 := hbF.1; have hb1 := hbF.2.1
    refine ⟨by omega, by omega, by omega, by omega⟩

private theorem nat_and_pow2_mul_zero {a b k : Nat} (hb : b < 2 ^ k) :
    (a * 2 ^ k) &&& b = 0 := by
  apply Nat.eq_of_testBit_eq
  intro i
  rw [Nat.testBit_and, Nat.zero_testBit]
  by_cases hi : i < k
  · have h1 : (a * 2 ^ k).testBit i = false := by
      rw [← Nat.shiftLeft_eq, Nat.testBit_shiftLeft]
      simp [Nat.not_le.mpr hi]
    simp [h1]
  · have h2 : b.testBit i = false :=
      Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hb (Nat.pow_le_pow_right (by omega) (Nat.le_of_not_lt hi)))
    simp [h2]

private theorem nat_or_add_of_and_zero (a b : Nat) (h : a &&& b = 0) : a ||| b = a + b := by
  by_cases ha0 : a = 0
  · subst ha0; simp
  · by_cases hb0 : b = 0
    · subst hb0; simp
    · have hmod : (a &&& b) % 2 = 0 := by rw [h]
      have hdiv : (a &&& b) / 2 = 0 := by rw [h]
      rw [show (2 : Nat) = 2 ^ 1 from rfl, Nat.and_mod_two_pow] at hmod
      rw [show (2 : Nat) = 2 ^ 1 from rfl, Nat.and_div_two_pow] at hdiv
      have hih := nat_or_add_of_and_zero (a / 2) (b / 2) hdiv
      have hor_div : (a ||| b) / 2 = a / 2 ||| b / 2 := Nat.or_div_two_pow (n := 1)
      have hor_mod : (a ||| b) % 2 = a % 2 ||| b % 2 := Nat.or_mod_two_pow (n := 1)
      have ha2 : a % 2 < 2 := Nat.mod_lt a (by omega)
      have hb2 : b % 2 < 2 := Nat.mod_lt b (by omega)
      have hbit : (a % 2 ||| b % 2) = a % 2 + b % 2 := by
        match ha_m : a % 2, hb_m : b % 2 with
        | 0, 0 => rfl
        | 0, 1 => rfl
        | 1, 0 => rfl
        | 1, 1 => simp [ha_m, hb_m] at hmod
        | _ + 2, _ => omega
        | _, _ + 2 => omega
      omega
termination_by a + b

private theorem rgba_pack_alpha_255 (r g b : Int)
    (hr : 0 ≤ r ∧ r ≤ 255) (hg : 0 ≤ g ∧ g ≤ 255) (hb : 0 ≤ b ∧ b ≤ 255) :
    touch_kit_kernel_rgba_a_typed (touch_kit_kernel_rgba_pack_typed r g b 255) = 255 ∧
    touch_kit_kernel_rgba_pack (AVal.int r) (AVal.int g) (AVal.int b) (AVal.int 255) =
      AVal.int (touch_kit_kernel_rgba_pack_typed r g b 255) := by
  have hr61 : inFix61 r := by unfold inFix61 aFxHalf; omega
  have hg61 : inFix61 g := by unfold inFix61 aFxHalf; omega
  have hb61 : inFix61 b := by unfold inFix61 aFxHalf; omega
  have h8 : inFix61 8 := by unfold inFix61 aFxHalf; omega
  have h16 : inFix61 16 := by unfold inFix61 aFxHalf; omega
  have h24 : inFix61 24 := by unfold inFix61 aFxHalf; omega
  have h255 : inFix61 255 := by unfold inFix61 aFxHalf; omega
  have hmask : ∀ x : Int, 0 ≤ x → x ≤ 255 → aFxAndInt x 255 = x := by
    intro x hx0 hx1
    have hx_eq : x = (x.toNat : Int) := by omega
    rw [hx_eq, show (255 : Int) = ((255 : Nat) : Int) from rfl,
        fxAndInt_nat (by omega) (by omega)]
    have hm : (x.toNat &&& 255) = x.toNat := by
      rw [show (255 : Nat) = 2 ^ 8 - 1 from rfl, Nat.and_two_pow_sub_one_eq_mod]
      exact Nat.mod_eq_of_lt (by omega)
    rw [hm]
  have hpack_val :
      touch_kit_kernel_rgba_pack_typed r g b 255 =
        ((r.toNat * 16777216 + g.toNat * 65536 + b.toNat * 256 + 255 : Nat) : Int) := by
    have hr_n : r = (r.toNat : Int) := by omega
    have hg_n : g = (g.toNat : Int) := by omega
    have hb_n : b = (b.toNat : Int) := by omega
    unfold touch_kit_kernel_rgba_pack_typed
    rw [hmask r hr.1 hr.2, hmask g hg.1 hg.2, hmask b hb.1 hb.2, hmask 255 (by omega) (by omega),
        hr_n, hg_n, hb_n,
        show (24 : Int) = ((24 : Nat) : Int) from rfl,
        show (16 : Int) = ((16 : Nat) : Int) from rfl,
        show (8 : Int) = ((8 : Nat) : Int) from rfl,
        fxShlInt_nat (a := r.toNat) (s := 24) (by omega) (by omega),
        fxShlInt_nat (a := g.toNat) (s := 16) (by omega) (by omega),
        fxShlInt_nat (a := b.toNat) (s := 8) (by omega) (by omega)]
    have ho1 : aFxOrInt ((b.toNat * 2 ^ 8 : Nat) : Int) ((255 : Nat) : Int) =
        ((b.toNat * 2 ^ 8 + 255 : Nat) : Int) := by
      rw [fxOrInt_nat (by omega) (by omega)]
      exact congrArg (fun n : Nat => (n : Int)) (nat_or_add_of_and_zero _ _ (nat_and_pow2_mul_zero (k := 8) (by omega)))
    have ho2 : aFxOrInt ((g.toNat * 2 ^ 16 : Nat) : Int) ((b.toNat * 2 ^ 8 + 255 : Nat) : Int) =
        ((g.toNat * 2 ^ 16 + (b.toNat * 2 ^ 8 + 255) : Nat) : Int) := by
      rw [fxOrInt_nat (by omega) (by omega)]
      exact congrArg (fun n : Nat => (n : Int)) (nat_or_add_of_and_zero _ _ (nat_and_pow2_mul_zero (k := 16) (by omega)))
    have ho3 : aFxOrInt ((r.toNat * 2 ^ 24 : Nat) : Int) ((g.toNat * 2 ^ 16 + (b.toNat * 2 ^ 8 + 255) : Nat) : Int) =
        ((r.toNat * 2 ^ 24 + (g.toNat * 2 ^ 16 + (b.toNat * 2 ^ 8 + 255)) : Nat) : Int) := by
      rw [fxOrInt_nat (by omega) (by omega)]
      exact congrArg (fun n : Nat => (n : Int)) (nat_or_add_of_and_zero _ _ (nat_and_pow2_mul_zero (k := 24) (by omega)))
    rw [show (255 : Int) = ((255 : Nat) : Int) from rfl, ho1, ho2, ho3]
    omega
  constructor
  · unfold touch_kit_kernel_rgba_a_typed
    rw [hpack_val, show (255 : Int) = ((255 : Nat) : Int) from rfl,
        fxAndInt_nat (by omega) (by omega)]
    rw [show (255 : Nat) = 2 ^ 8 - 1 from rfl, Nat.and_two_pow_sub_one_eq_mod]
    have hmod : (r.toNat * 16777216 + g.toNat * 65536 + b.toNat * 256 + 255) % 256 = 255 := by omega
    rw [show (2 ^ 8 : Nat) = 256 from rfl, hmod]
  · unfold touch_kit_kernel_rgba_pack touch_kit_kernel_rgba_pack_typed
    rw [in61_of_inFix61 hr61, in61_of_inFix61 hg61, in61_of_inFix61 hb61, in61_of_inFix61 h255,
        aGuard_true, aGuard_true, aGuard_true, aGuard_true,
        fxAnd_aval hr61 h255, fxAnd_aval hg61 h255, fxAnd_aval hb61 h255, fxAnd_aval h255 h255,
        fxShl_aval (fxAndInt_inFix61 _ _) h24, fxShl_aval (fxAndInt_inFix61 _ _) h16,
        fxShl_aval (fxAndInt_inFix61 _ _) h8,
        fxOr_aval (fxShlInt_inFix61 _ _) (fxAndInt_inFix61 _ _),
        fxOr_aval (fxShlInt_inFix61 _ _) (fxOrInt_inFix61 _ _),
        fxOr_aval (fxShlInt_inFix61 _ _) (fxOrInt_inFix61 _ _)]
    exact ret61_of_inFix61 (fxOrInt_inFix61 _ _)

private theorem blend_rgba_over_opaque (fg bg : Int) (hfg : inFix61 fg) (hbg : inFix61 bg) :
    touch_kit_kernel_rgba_a_typed (touch_kit_kernel_blend_rgba_over_typed fg bg) = 255 ∧
    touch_kit_kernel_blend_rgba_over (AVal.int fg) (AVal.int bg) =
      AVal.int (touch_kit_kernel_blend_rgba_over_typed fg bg) := by
  have hf := rgba_channels_aval fg hfg
  have hb := rgba_channels_aval bg hbg
  have h127 : inFix61 127 := by unfold inFix61 aFxHalf; omega
  have h255 : inFix61 255 := by unfold inFix61 aFxHalf; omega
  let a := touch_kit_kernel_rgba_a_typed fg
  let inv := 255 - a
  have ha61 : inFix61 a := by unfold inFix61 aFxHalf; dsimp only [a]; omega
  have hinv_b : 0 ≤ inv ∧ inv ≤ 255 := by dsimp only [inv, a]; omega
  have hinv61 : inFix61 inv := by unfold inFix61 aFxHalf; omega
  have hchan : ∀ x y : Int, 0 ≤ x → x ≤ 255 → 0 ≤ y → y ≤ 255 →
      let ch := Int.fdiv (x * a + y * inv + 127) 255
      0 ≤ ch ∧ ch ≤ 255 ∧
      aFxDivInt (aFxAddInt (aFxAddInt (aFxMulInt x a) (aFxMulInt y inv)) 127) 255 = ch ∧
      aFxDiv (aFxAdd (aFxAdd (aFxMul (AVal.int x) (AVal.int a)) (aFxMul (AVal.int y) (AVal.int inv))) (AVal.int 127)) (AVal.int 255) =
        AVal.int ch := by
    intro x y hx0 hx1 hy0 hy1
    have hx61 : inFix61 x := by unfold inFix61 aFxHalf; omega
    have hy61 : inFix61 y := by unfold inFix61 aFxHalf; omega
    have hxa_b : 0 ≤ x * a ∧ x * a ≤ 255 * a := ⟨Int.mul_nonneg hx0 (by dsimp only [a]; omega), Int.mul_le_mul_of_nonneg_right hx1 (by dsimp only [a]; omega)⟩
    have hyi_b : 0 ≤ y * inv ∧ y * inv ≤ 255 * inv := ⟨Int.mul_nonneg hy0 hinv_b.1, Int.mul_le_mul_of_nonneg_right hy1 hinv_b.1⟩
    have hsum_b : 0 ≤ x * a + y * inv + 127 ∧ x * a + y * inv + 127 ≤ 65152 := by
      have h1 : 255 * a + 255 * inv = 255 * 255 := by dsimp only [inv]; omega
      omega
    have hxa61 : inFix61 (x * a) := by unfold inFix61 aFxHalf; omega
    have hyi61 : inFix61 (y * inv) := by unfold inFix61 aFxHalf; omega
    have hs1_61 : inFix61 (x * a + y * inv) := by unfold inFix61 aFxHalf; omega
    have hs2_61 : inFix61 (x * a + y * inv + 127) := by unfold inFix61 aFxHalf; omega
    have hch_b : 0 ≤ Int.fdiv (x * a + y * inv + 127) 255 ∧ Int.fdiv (x * a + y * inv + 127) 255 ≤ 255 := by
      have h0c := Int.fdiv_nonneg hsum_b.1 (show (0 : Int) ≤ 255 by omega)
      have hdiv := Int.mul_fdiv_add_fmod (x * a + y * inv + 127) 255
      have hrm := Int.fmod_nonneg_of_pos (x * a + y * inv + 127) (show (0 : Int) < 255 by omega)
      omega
    have hch61 : inFix61 (Int.fdiv (x * a + y * inv + 127) 255) := by unfold inFix61 aFxHalf; omega
    refine ⟨hch_b.1, hch_b.2, ?_, ?_⟩
    · rw [fxMulInt_eq hx61 ha61 hxa61, fxMulInt_eq hy61 hinv61 hyi61,
          fxAddInt_eq hxa61 hyi61 hs1_61, fxAddInt_eq hs1_61 h127 hs2_61,
          fxDivInt_eq hs2_61 h255 (by omega) hch61]
    · rw [fxMul_aval hx61 ha61 hxa61, fxMul_aval hy61 hinv61 hyi61,
          fxAdd_aval hxa61 hyi61 hs1_61, fxAdd_aval hs1_61 h127 hs2_61,
          fxDiv_aval hs2_61 h255 (by omega) hch61]
  have hcr := hchan _ _ hf.2.2.2.2.1 hf.2.2.2.2.2.1 hb.2.2.2.2.1 hb.2.2.2.2.2.1
  have hcg := hchan _ _ hf.2.2.2.2.2.2.1 hf.2.2.2.2.2.2.2.1 hb.2.2.2.2.2.2.1 hb.2.2.2.2.2.2.2.1
  have hcb := hchan _ _ hf.2.2.2.2.2.2.2.2.1 hf.2.2.2.2.2.2.2.2.2.1 hb.2.2.2.2.2.2.2.2.1 hb.2.2.2.2.2.2.2.2.2.1
  have hpk := rgba_pack_alpha_255 _ _ _ ⟨hcr.1, hcr.2.1⟩ ⟨hcg.1, hcg.2.1⟩ ⟨hcb.1, hcb.2.1⟩
  have htyped_eq :
      touch_kit_kernel_blend_rgba_over_typed fg bg =
        touch_kit_kernel_rgba_pack_typed
          (Int.fdiv (touch_kit_kernel_rgba_r_typed fg * a + touch_kit_kernel_rgba_r_typed bg * inv + 127) 255)
          (Int.fdiv (touch_kit_kernel_rgba_g_typed fg * a + touch_kit_kernel_rgba_g_typed bg * inv + 127) 255)
          (Int.fdiv (touch_kit_kernel_rgba_b_typed fg * a + touch_kit_kernel_rgba_b_typed bg * inv + 127) 255)
          255 := by
    unfold touch_kit_kernel_blend_rgba_over_typed
    dsimp only
    rw [fxSubInt_eq h255 ha61 hinv61]
    rw [hcr.2.2.1, hcg.2.2.1, hcb.2.2.1]
  constructor
  · rw [htyped_eq]; exact hpk.1
  · rw [htyped_eq]
    unfold touch_kit_kernel_blend_rgba_over
    rw [in61_of_inFix61 hfg, in61_of_inFix61 hbg, aGuard_true, aGuard_true,
        hf.1, hf.2.1, hf.2.2.1, hf.2.2.2.1, hb.1, hb.2.1, hb.2.2.1]
    dsimp only
    rw [fxSub_aval h255 ha61 hinv61, hcr.2.2.2, hcg.2.2.2, hcb.2.2.2, hpk.2]
    exact ret61_of_inFix61 (fxWrap_inFix61 _)

/-- Universal `< 4 Q8` WCAG 2.1 contrast error bound: whenever reference luminances `l1Ref/s, l2Ref/s`
    in `[0, 65535]` lie within `±1.5` Q16 of `l1, l2` (covering the `<= 0.5` LUT rounding plus `< 1.0`
    truncation error of `wcag-lum-q16` for all `256^3` sRGB colors), both the exact rational contrast
    ratio and its floored Q8 integer differ from `q` by strictly `< 4` Q8. -/
private theorem wcag_contrast_error_lt_4
    (l1 l2 s l1Ref l2Ref : Int)
    (hl1_0 : 0 ≤ l1) (hl1_1 : l1 ≤ 65535)
    (hl2_0 : 0 ≤ l2) (hl2_1 : l2 ≤ 65535)
    (hs : 0 < s)
    (hr1_0 : 0 ≤ l1Ref) (hr1_1 : l1Ref ≤ 65535 * s)
    (hr2_0 : 0 ≤ l2Ref) (hr2_1 : l2Ref ≤ 65535 * s)
    (hd1_lo : -3 * s ≤ 2 * (l1Ref - s * l1)) (hd1_hi : 2 * (l1Ref - s * l1) ≤ 3 * s)
    (hd2_lo : -3 * s ≤ 2 * (l2Ref - s * l2)) (hd2_hi : 2 * (l2Ref - s * l2) ≤ 3 * s) :
    let q := Int.fdiv (256 * (20 * max l1 l2 + 65535)) (20 * min l1 l2 + 65535)
    let nRef := 256 * (20 * max l1Ref l2Ref + 65535 * s)
    let dRef := 20 * min l1Ref l2Ref + 65535 * s
    let qRef := Int.fdiv nRef dRef;
    (-4 * dRef < q * dRef - nRef) ∧ (q * dRef - nRef < 4 * dRef) ∧
    (-4 < q - qRef) ∧ (q - qRef < 4) := by
  dsimp only
  let hi := max l1 l2
  let lo := min l1 l2
  let hiR := max l1Ref l2Ref
  let loR := min l1Ref l2Ref
  have hmax_err : -3 * s ≤ 2 * (hiR - s * hi) ∧ 2 * (hiR - s * hi) ≤ 3 * s ∧
                  -3 * s ≤ 2 * (loR - s * lo) ∧ 2 * (loR - s * lo) ≤ 3 * s := by
    dsimp only [hi, lo, hiR, loR]
    by_cases h12 : l1 ≤ l2
    · have hs12 : s * l1 ≤ s * l2 := Int.mul_le_mul_of_nonneg_left h12 (by omega)
      have hmx : max l1 l2 = l2 := by omega
      have hmn : min l1 l2 = l1 := by omega
      rw [hmx, hmn]
      by_cases hr12 : l1Ref ≤ l2Ref
      · have hrmx : max l1Ref l2Ref = l2Ref := by omega
        have hrmn : min l1Ref l2Ref = l1Ref := by omega
        rw [hrmx, hrmn]; omega
      · have hrmx : max l1Ref l2Ref = l1Ref := by omega
        have hrmn : min l1Ref l2Ref = l2Ref := by omega
        rw [hrmx, hrmn]; omega
    · have hs21 : s * l2 ≤ s * l1 := Int.mul_le_mul_of_nonneg_left (by omega) (by omega)
      have hmx : max l1 l2 = l1 := by omega
      have hmn : min l1 l2 = l2 := by omega
      rw [hmx, hmn]
      by_cases hr12 : l1Ref ≤ l2Ref
      · have hrmx : max l1Ref l2Ref = l2Ref := by omega
        have hrmn : min l1Ref l2Ref = l1Ref := by omega
        rw [hrmx, hrmn]; omega
      · have hrmx : max l1Ref l2Ref = l1Ref := by omega
        have hrmn : min l1Ref l2Ref = l2Ref := by omega
        rw [hrmx, hrmn]; omega
  let N := 256 * (20 * hi + 65535)
  let D := 20 * lo + 65535
  let A := 20 * hiR + 65535 * s
  let nRef := 256 * A
  let dRef := 20 * loR + 65535 * s
  let dh := 2 * (s * hi - hiR)
  let dl := 2 * (loR - s * lo)
  have hD_lo : 65535 ≤ D := by dsimp only [D, lo]; omega
  have hdRef_lo : 65535 * s ≤ dRef := by dsimp only [dRef, loR]; omega
  have hA_lo : 0 ≤ A := by dsimp only [A, hiR]; omega
  have hA_hi : A ≤ 21 * dRef := by dsimp only [A, dRef, hiR, loR]; omega
  have hdh_b : -3 * s ≤ dh ∧ dh ≤ 3 * s := by dsimp only [dh]; omega
  have hdl_b : -3 * s ≤ dl ∧ dl ≤ 3 * s := by dsimp only [dl]; omega
  have hsdRef_pos : 0 < s * dRef := Int.mul_pos hs (by omega)
  have hid : 2 * s * (N * dRef - nRef * D) = 256 * (20 * dh * dRef + 20 * A * dl) := by
    have h1 : 2 * s * N = 256 * (2 * A + 20 * dh) := by
      dsimp only [N, A, dh]
      have hmul : 2 * s * (20 * hi) = 40 * (s * hi) := by
        calc 2 * s * (20 * hi) = 2 * (s * (20 * hi)) := Int.mul_assoc 2 s (20 * hi)
          _ = 2 * (20 * (s * hi)) := by rw [Int.mul_left_comm s 20 hi]
          _ = (2 * 20) * (s * hi) := (Int.mul_assoc 2 20 (s * hi)).symm
          _ = 40 * (s * hi) := rfl
      have hmul2 : 2 * s * 65535 = 2 * (65535 * s) := by
        rw [Int.mul_assoc 2 s 65535, Int.mul_comm s 65535]
      rw [Int.mul_left_comm (2 * s) 256, Int.mul_add, hmul, hmul2]; omega
    have h2 : 2 * s * D = 2 * dRef - 20 * dl := by
      dsimp only [D, dRef, dl]
      have hmul : 2 * s * (20 * lo) = 40 * (s * lo) := by
        calc 2 * s * (20 * lo) = 2 * (s * (20 * lo)) := Int.mul_assoc 2 s (20 * lo)
          _ = 2 * (20 * (s * lo)) := by rw [Int.mul_left_comm s 20 lo]
          _ = (2 * 20) * (s * lo) := (Int.mul_assoc 2 20 (s * lo)).symm
          _ = 40 * (s * lo) := rfl
      have hmul2 : 2 * s * 65535 = 2 * (65535 * s) := by
        rw [Int.mul_assoc 2 s 65535, Int.mul_comm s 65535]
      rw [Int.mul_add, hmul, hmul2]; omega
    have h3 : 2 * s * (N * dRef - nRef * D) = (2 * s * N) * dRef - nRef * (2 * s * D) := by
      rw [Int.mul_sub, ← Int.mul_assoc (2 * s) N dRef, Int.mul_left_comm (2 * s) nRef D]
    rw [h3, h1, h2]
    dsimp only [nRef]
    have hL : 256 * (2 * A + 20 * dh) * dRef = 256 * (2 * (A * dRef) + 20 * dh * dRef) := by
      rw [Int.mul_assoc 256 (2 * A + 20 * dh) dRef, Int.add_mul, Int.mul_assoc 2 A dRef]
    have hR : 256 * A * (2 * dRef - 20 * dl) = 256 * (2 * (A * dRef) - 20 * A * dl) := by
      rw [Int.mul_assoc 256 A (2 * dRef - 20 * dl), Int.mul_sub,
          Int.mul_left_comm A 2 dRef, Int.mul_left_comm A 20 dl, ← Int.mul_assoc 20 A dl]
    rw [hL, hR, ← Int.mul_sub 256]; omega
  have hdh_u : dh * dRef ≤ 3 * (s * dRef) := by
    have h := Int.mul_le_mul_of_nonneg_right hdh_b.2 (show 0 ≤ dRef by omega)
    rw [Int.mul_assoc 3 s dRef] at h; exact h
  have hdh_l : -3 * (s * dRef) ≤ dh * dRef := by
    have h := Int.mul_le_mul_of_nonneg_right hdh_b.1 (show 0 ≤ dRef by omega)
    rw [Int.mul_assoc (-3) s dRef] at h; exact h
  have hAdl_u : A * dl ≤ 63 * (s * dRef) := by
    have h1 := Int.mul_le_mul_of_nonneg_left hdl_b.2 hA_lo
    have h2 := Int.mul_le_mul_of_nonneg_right hA_hi (show 0 ≤ 3 * s by omega)
    have h3 : 21 * dRef * (3 * s) = 63 * (s * dRef) := by
      calc 21 * dRef * (3 * s) = 21 * (dRef * (3 * s)) := Int.mul_assoc 21 dRef (3 * s)
        _ = 21 * (3 * (s * dRef)) := by rw [Int.mul_comm dRef (3 * s), Int.mul_assoc 3 s dRef]
        _ = (21 * 3) * (s * dRef) := (Int.mul_assoc 21 3 (s * dRef)).symm
        _ = 63 * (s * dRef) := rfl
    omega
  have hAdl_l : -63 * (s * dRef) ≤ A * dl := by
    have h1 := Int.mul_le_mul_of_nonneg_left hdl_b.1 hA_lo
    have h2 := Int.mul_le_mul_of_nonneg_right hA_hi (show 0 ≤ 3 * s by omega)
    have h3 : 21 * dRef * (3 * s) = 63 * (s * dRef) := by
      calc 21 * dRef * (3 * s) = 21 * (dRef * (3 * s)) := Int.mul_assoc 21 dRef (3 * s)
        _ = 21 * (3 * (s * dRef)) := by rw [Int.mul_comm dRef (3 * s), Int.mul_assoc 3 s dRef]
        _ = (21 * 3) * (s * dRef) := (Int.mul_assoc 21 3 (s * dRef)).symm
        _ = 63 * (s * dRef) := rfl
    have h4 : A * (-3 * s) = -(A * (3 * s)) := by
      rw [show (-3 : Int) * s = -(3 * s) by omega, Int.mul_neg]
    omega
  have hprod_lo : 6 * 65535 * (s * dRef) ≤ 2 * s * (3 * D * dRef) := by
    have h := Int.mul_le_mul_of_nonneg_right (show 6 * 65535 ≤ 6 * D by omega) (show 0 ≤ s * dRef by omega)
    have heq : 6 * D * (s * dRef) = 2 * s * (3 * D * dRef) := by
      calc 6 * D * (s * dRef) = 6 * (D * (s * dRef)) := Int.mul_assoc 6 D (s * dRef)
        _ = 6 * (s * (D * dRef)) := by rw [Int.mul_left_comm D s dRef]
        _ = (6 * s) * (D * dRef) := (Int.mul_assoc 6 s (D * dRef)).symm
        _ = (2 * s * 3) * (D * dRef) := by rw [show (6 : Int) * s = 2 * s * 3 by omega]
        _ = (2 * s) * (3 * (D * dRef)) := Int.mul_assoc (2 * s) 3 (D * dRef)
        _ = 2 * s * (3 * D * dRef) := by rw [← Int.mul_assoc 3 D dRef]
    rw [heq] at h; exact h
  have hcross_u : N * dRef - nRef * D < 3 * D * dRef := by
    have h2s : 2 * s * (N * dRef - nRef * D) < 2 * s * (3 * D * dRef) := by
      rw [hid]
      have hmid : 256 * (20 * dh * dRef + 20 * A * dl) ≤ 337920 * (s * dRef) := by
        rw [Int.mul_assoc 20 dh dRef, Int.mul_assoc 20 A dl]; omega
      omega
    by_cases hge : 3 * D * dRef ≤ N * dRef - nRef * D
    · have hm := Int.mul_le_mul_of_nonneg_left hge (show 0 ≤ 2 * s by omega)
      omega
    · omega
  have hcross_l : -(3 * D * dRef) < N * dRef - nRef * D := by
    have h2s : 2 * s * (-(3 * D * dRef)) < 2 * s * (N * dRef - nRef * D) := by
      rw [hid, Int.mul_neg]
      have hmid : -337920 * (s * dRef) ≤ 256 * (20 * dh * dRef + 20 * A * dl) := by
        rw [Int.mul_assoc 20 dh dRef, Int.mul_assoc 20 A dl]; omega
      omega
    by_cases hle : N * dRef - nRef * D ≤ -(3 * D * dRef)
    · have hm := Int.mul_le_mul_of_nonneg_left hle (show 0 ≤ 2 * s by omega)
      omega
    · omega
  let q := Int.fdiv N D
  let qRef := Int.fdiv nRef dRef
  have hdiv_q := Int.mul_fdiv_add_fmod N D
  have hrm_q0 := Int.fmod_nonneg_of_pos N (show 0 < D by omega)
  have hrm_q1 := Int.fmod_lt_of_pos N (show 0 < D by omega)
  have hqD_u : q * D ≤ N := by dsimp only [q]; rw [Int.mul_comm]; omega
  have hqD_l : N - D < q * D := by dsimp only [q]; rw [Int.mul_comm]; omega
  have hdiv_r := Int.mul_fdiv_add_fmod nRef dRef
  have hrm_r0 := Int.fmod_nonneg_of_pos nRef (show 0 < dRef by omega)
  have hrm_r1 := Int.fmod_lt_of_pos nRef (show 0 < dRef by omega)
  have hqr_u : qRef * dRef ≤ nRef := by dsimp only [qRef]; rw [Int.mul_comm]; omega
  have hqr_l : nRef - dRef < qRef * dRef := by dsimp only [qRef]; rw [Int.mul_comm]; omega
  have hqDd_u : q * D * dRef ≤ N * dRef := Int.mul_le_mul_of_nonneg_right hqD_u (by omega)
  have hqDd_l : N * dRef - D * dRef < q * D * dRef := by
    have h1 := Int.mul_le_mul_of_nonneg_right (show N - D + 1 ≤ q * D by omega) (show 0 ≤ dRef by omega)
    rw [Int.add_mul, Int.sub_mul, Int.one_mul] at h1; omega
  have hqrD_u : qRef * dRef * D ≤ nRef * D := Int.mul_le_mul_of_nonneg_right hqr_u (by omega)
  have hqrD_l : nRef * D - D * dRef < qRef * dRef * D := by
    have h1 := Int.mul_le_mul_of_nonneg_right (show nRef - dRef + 1 ≤ qRef * dRef by omega) (show 0 ≤ D by omega)
    rw [Int.add_mul, Int.sub_mul, Int.one_mul, Int.mul_comm dRef D] at h1; omega
  have h3Dd : 3 * D * dRef = 3 * (D * dRef) := Int.mul_assoc 3 D dRef
  have h4Dd : 4 * D * dRef = 4 * (D * dRef) := Int.mul_assoc 4 D dRef
  have hD_pos : 0 < D := by omega
  have hDd_pos : 0 < D * dRef := Int.mul_pos hD_pos (by omega)
  have hrat_l : -4 * dRef < q * dRef - nRef := by
    by_cases hle : q * dRef - nRef ≤ -4 * dRef
    · have hm := Int.mul_le_mul_of_nonneg_right hle (show 0 ≤ D by omega)
      rw [Int.sub_mul, Int.mul_right_comm q dRef D, Int.mul_right_comm (-4) dRef D, Int.mul_assoc (-4) D dRef] at hm
      omega
    · omega
  have hrat_u : q * dRef - nRef < 4 * dRef := by
    by_cases hge : 4 * dRef ≤ q * dRef - nRef
    · have hm := Int.mul_le_mul_of_nonneg_right hge (show 0 ≤ D by omega)
      rw [Int.sub_mul, Int.mul_right_comm q dRef D, Int.mul_right_comm 4 dRef D, h4Dd] at hm
      omega
    · omega
  have hint_l : -4 < q - qRef := by
    by_cases hle : q - qRef ≤ -4
    · have hm := Int.mul_le_mul_of_nonneg_right hle (show 0 ≤ D * dRef by omega)
      have hq1 : q * (D * dRef) = q * D * dRef := (Int.mul_assoc q D dRef).symm
      have hq2 : qRef * (D * dRef) = qRef * dRef * D := by rw [Int.mul_comm D dRef, ← Int.mul_assoc qRef dRef D]
      rw [Int.sub_mul, hq1, hq2] at hm
      omega
    · omega
  have hint_u : q - qRef < 4 := by
    by_cases hge : 4 ≤ q - qRef
    · have hm := Int.mul_le_mul_of_nonneg_right hge (show 0 ≤ D * dRef by omega)
      have hq1 : q * (D * dRef) = q * D * dRef := (Int.mul_assoc q D dRef).symm
      have hq2 : qRef * (D * dRef) = qRef * dRef * D := by rw [Int.mul_comm D dRef, ← Int.mul_assoc qRef dRef D]
      rw [Int.sub_mul, hq1, hq2] at hm
      omega
    · omega
  exact ⟨hrat_l, hrat_u, hint_l, hint_u⟩

/-- TK-CTRL-3: `wcag-contrast-q8` requires opaque `alpha = 255`, certifies all 256 sRGB LUT entries
    to `±0.5` Q16 against the exact WCAG 2.1 sRGB transfer function (`wcagLinHalfUlp`), proves
    non-vacuousness of `wcagChanFloor`, discharges the `±1.5` Q16 luminance error bound directly from
    the certified LUT and channel weights, proves unconditional `< 4` Q8 contrast error against the
    exact WCAG 2.1 transfer function for all opaque pairs, `contrast(c, c) = 256`,
    `contrast(0x000000FF, 0xFFFFFFFF) = 5376`, and `blend-rgba-over` returns opaque `alpha = 255`. -/
theorem tk_ctrl_3_wcag_contrast_exact_formula (c1 c2 fg bg : Int)
    (hc1 : inFix61 c1) (hc2 : inFix61 c2) (hfg : inFix61 fg) (hbg : inFix61 bg) :
    (∀ c : Int, 0 ≤ c → c ≤ 255 →
      ∃ y : Int, touch_kit_kernel_srgb_chan_lin_q16 (AVal.int c) = AVal.int y ∧ wcagLinHalfUlp c y) ∧
    (∀ c s : Int, 0 ≤ c → c ≤ 255 → 0 < s → ∃ val : Int, wcagChanFloor c s val) ∧
    ((touch_kit_kernel_rgba_a_typed c1 ≠ 255 ∨ touch_kit_kernel_rgba_a_typed c2 ≠ 255) →
      touch_kit_kernel_wcag_contrast_q8 (AVal.int c1) (AVal.int c2) = AVal.int 0) ∧
    (touch_kit_kernel_rgba_a_typed c1 = 255 ∧ touch_kit_kernel_rgba_a_typed c2 = 255 →
      ∃ l1 l2 q : Int,
        touch_kit_kernel_wcag_lum_q16 (AVal.int c1) = AVal.int l1 ∧
        touch_kit_kernel_wcag_lum_q16 (AVal.int c2) = AVal.int l2 ∧
        0 ≤ l1 ∧ l1 ≤ 65535 ∧ 0 ≤ l2 ∧ l2 ≤ 65535 ∧
        q = Int.fdiv (256 * (20 * max l1 l2 + 65535)) (20 * min l1 l2 + 65535) ∧
        touch_kit_kernel_wcag_contrast_q8 (AVal.int c1) (AVal.int c2) = AVal.int q ∧
        256 ≤ q ∧ q ≤ 5376 ∧
        (∀ s r1 g1 b1 r2 g2 b2 : Int, 0 < s →
          wcagChanFloor (touch_kit_kernel_rgba_r_typed c1) s r1 →
          wcagChanFloor (touch_kit_kernel_rgba_g_typed c1) s g1 →
          wcagChanFloor (touch_kit_kernel_rgba_b_typed c1) s b1 →
          wcagChanFloor (touch_kit_kernel_rgba_r_typed c2) s r2 →
          wcagChanFloor (touch_kit_kernel_rgba_g_typed c2) s g2 →
          wcagChanFloor (touch_kit_kernel_rgba_b_typed c2) s b2 →
          let S := 10000 * s
          let l1Ref := 2126 * r1 + 7152 * g1 + 722 * b1
          let l2Ref := 2126 * r2 + 7152 * g2 + 722 * b2
          let nRef := 256 * (20 * max l1Ref l2Ref + 65535 * S)
          let dRef := 20 * min l1Ref l2Ref + 65535 * S
          let qRef := Int.fdiv nRef dRef
          (-3 * S ≤ 2 * (l1Ref - S * l1)) ∧ (2 * (l1Ref - S * l1) ≤ 3 * S) ∧
          (-3 * S ≤ 2 * (l2Ref - S * l2)) ∧ (2 * (l2Ref - S * l2) ≤ 3 * S) ∧
          (-4 * dRef < q * dRef - nRef) ∧ (q * dRef - nRef < 4 * dRef) ∧
          (-4 < q - qRef) ∧ (q - qRef < 4))) ∧
    touch_kit_kernel_wcag_contrast_q8 (AVal.int c1) (AVal.int c2) =
      touch_kit_kernel_wcag_contrast_q8 (AVal.int c2) (AVal.int c1) ∧
    (touch_kit_kernel_rgba_a_typed c1 = 255 →
      touch_kit_kernel_wcag_contrast_q8 (AVal.int c1) (AVal.int c1) = AVal.int 256) ∧
    touch_kit_kernel_wcag_contrast_q8 (AVal.int 255) (AVal.int 4294967295) = AVal.int 5376 ∧
    touch_kit_kernel_rgba_a_typed (touch_kit_kernel_blend_rgba_over_typed fg bg) = 255 ∧
    touch_kit_kernel_blend_rgba_over (AVal.int fg) (AVal.int bg) =
      AVal.int (touch_kit_kernel_blend_rgba_over_typed fg bg) := by
  have heval : ∀ a b : Int, inFix61 a → inFix61 b →
      ((touch_kit_kernel_rgba_a_typed a ≠ 255 ∨ touch_kit_kernel_rgba_a_typed b ≠ 255) →
        touch_kit_kernel_wcag_contrast_q8 (AVal.int a) (AVal.int b) = AVal.int 0) ∧
      (touch_kit_kernel_rgba_a_typed a = 255 ∧ touch_kit_kernel_rgba_a_typed b = 255 →
        ∃ l1 l2 q : Int,
          touch_kit_kernel_wcag_lum_q16 (AVal.int a) = AVal.int l1 ∧
          touch_kit_kernel_wcag_lum_q16 (AVal.int b) = AVal.int l2 ∧
          0 ≤ l1 ∧ l1 ≤ 65535 ∧ 0 ≤ l2 ∧ l2 ≤ 65535 ∧
          q = Int.fdiv (256 * (20 * max l1 l2 + 65535)) (20 * min l1 l2 + 65535) ∧
          touch_kit_kernel_wcag_contrast_q8 (AVal.int a) (AVal.int b) = AVal.int q ∧
          256 ≤ q ∧ q ≤ 5376 ∧
          (∀ s r1 g1 b1 : Int, 0 < s →
            wcagChanFloor (touch_kit_kernel_rgba_r_typed a) s r1 →
            wcagChanFloor (touch_kit_kernel_rgba_g_typed a) s g1 →
            wcagChanFloor (touch_kit_kernel_rgba_b_typed a) s b1 →
            let S := 10000 * s
            let l1Ref := 2126 * r1 + 7152 * g1 + 722 * b1
            0 ≤ l1Ref ∧ l1Ref ≤ 65535 * S ∧
            -3 * S ≤ 2 * (l1Ref - S * l1) ∧ 2 * (l1Ref - S * l1) ≤ 3 * S) ∧
          (∀ s r2 g2 b2 : Int, 0 < s →
            wcagChanFloor (touch_kit_kernel_rgba_r_typed b) s r2 →
            wcagChanFloor (touch_kit_kernel_rgba_g_typed b) s g2 →
            wcagChanFloor (touch_kit_kernel_rgba_b_typed b) s b2 →
            let S := 10000 * s
            let l2Ref := 2126 * r2 + 7152 * g2 + 722 * b2
            0 ≤ l2Ref ∧ l2Ref ≤ 65535 * S ∧
            -3 * S ≤ 2 * (l2Ref - S * l2) ∧ 2 * (l2Ref - S * l2) ≤ 3 * S)) := by
    intro a b ha hb
    have ha_ch := rgba_channels_aval a ha
    have hb_ch := rgba_channels_aval b hb
    have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
    have h20 : inFix61 20 := by unfold inFix61 aFxHalf; omega
    have h255 : inFix61 255 := by unfold inFix61 aFxHalf; omega
    have h256 : inFix61 256 := by unfold inFix61 aFxHalf; omega
    have h65535 : inFix61 65535 := by unfold inFix61 aFxHalf; omega
    have haa61 : inFix61 (touch_kit_kernel_rgba_a_typed a) := by unfold inFix61 aFxHalf; omega
    have hba61 : inFix61 (touch_kit_kernel_rgba_a_typed b) := by unfold inFix61 aFxHalf; omega
    constructor
    · intro hne
      unfold touch_kit_kernel_wcag_contrast_q8
      rw [in61_of_inFix61 ha, in61_of_inFix61 hb, aGuard_true, aGuard_true,
          ha_ch.2.2.2.1, hb_ch.2.2.2.1, fxEq_aval haa61 h255, fxEq_aval hba61 h255]
      dsimp only
      rcases hne with h1 | h2
      · simp only [h1, decide_false, aNot, aTruth_aBool, Bool.not_false, ↓reduceIte, ret61_of_inFix61 h0]
      · by_cases h1 : touch_kit_kernel_rgba_a_typed a = 255
        · simp only [h1, h2, decide_true, decide_false, aNot, aTruth_aBool, Bool.not_true,
            Bool.not_false, Bool.false_eq_true, ↓reduceIte, ret61_of_inFix61 h0]
        · simp only [h1, decide_false, aNot, aTruth_aBool, Bool.not_false, ↓reduceIte, ret61_of_inFix61 h0]
    · rintro ⟨ha255, hb255⟩
      rcases wcag_lum_bounds a ha with ⟨l1, hl1_eq, hl1_0, hl1_1, _, _, hl1_ref⟩
      rcases wcag_lum_bounds b hb with ⟨l2, hl2_eq, hl2_0, hl2_1, _, _, hl2_ref⟩
      let hi := max l1 l2
      let lo := min l1 l2
      have hhi_b : 0 ≤ hi ∧ hi ≤ 65535 := by dsimp only [hi]; omega
      have hlo_b : 0 ≤ lo ∧ lo ≤ hi := by dsimp only [hi, lo]; omega
      have hl1_61 : inFix61 l1 := by unfold inFix61 aFxHalf; omega
      have hl2_61 : inFix61 l2 := by unfold inFix61 aFxHalf; omega
      have hhi_61 : inFix61 hi := by unfold inFix61 aFxHalf; omega
      have hlo_61 : inFix61 lo := by unfold inFix61 aFxHalf; omega
      have hm_hi : inFix61 (20 * hi) := by unfold inFix61 aFxHalf; omega
      have ha_hi : inFix61 (20 * hi + 65535) := by unfold inFix61 aFxHalf; omega
      have hnum_61 : inFix61 (256 * (20 * hi + 65535)) := by unfold inFix61 aFxHalf; omega
      have hm_lo : inFix61 (20 * lo) := by unfold inFix61 aFxHalf; omega
      have hden_61 : inFix61 (20 * lo + 65535) := by unfold inFix61 aFxHalf; omega
      let q := Int.fdiv (256 * (20 * hi + 65535)) (20 * lo + 65535)
      have hq_b : 256 ≤ q ∧ q ≤ 5376 := by
        have hdiv := Int.mul_fdiv_add_fmod (256 * (20 * hi + 65535)) (20 * lo + 65535)
        have hrm0 := Int.fmod_nonneg_of_pos (256 * (20 * hi + 65535)) (show 0 < 20 * lo + 65535 by omega)
        have hrm1 := Int.fmod_lt_of_pos (256 * (20 * hi + 65535)) (show 0 < 20 * lo + 65535 by omega)
        have hge256 : 256 ≤ q := by
          by_cases hlt : q ≤ 255
          · have hmul : (20 * lo + 65535) * q ≤ (20 * lo + 65535) * 255 :=
              Int.mul_le_mul_of_nonneg_left hlt (by omega)
            dsimp only [q] at hmul; omega
          · omega
        have hle5376 : q ≤ 5376 := by
          by_cases hgt : 5377 ≤ q
          · have hmul : (20 * lo + 65535) * 5377 ≤ (20 * lo + 65535) * q :=
              Int.mul_le_mul_of_nonneg_left hgt (by omega)
            dsimp only [q] at hmul; omega
          · omega
        exact ⟨hge256, hle5376⟩
      have hq61 : inFix61 q := by unfold inFix61 aFxHalf; omega
      refine ⟨l1, l2, q, hl1_eq, hl2_eq, hl1_0, hl1_1, hl2_0, hl2_1, rfl, ?_, hq_b.1, hq_b.2, hl1_ref, hl2_ref⟩
      unfold touch_kit_kernel_wcag_contrast_q8
      rw [in61_of_inFix61 ha, in61_of_inFix61 hb, aGuard_true, aGuard_true,
          ha_ch.2.2.2.1, hb_ch.2.2.2.1, ha255, hb255,
          fxEq_aval h255 h255, aNot, aTruth_aBool]
      simp only [decide_true, Bool.not_true, aTruth_aBool, Bool.false_eq_true, ↓reduceIte,
        hl1_eq, hl2_eq, fxGe_aval hl1_61 hl2_61]
      have hhi_ite : (if decide (l1 ≥ l2) = true then AVal.int l1 else AVal.int l2) = AVal.int hi := by
        dsimp only [hi]; by_cases h : l1 ≥ l2 <;> simp [h] <;> omega
      have hlo_ite : (if decide (l1 ≥ l2) = true then AVal.int l2 else AVal.int l1) = AVal.int lo := by
        dsimp only [lo]; by_cases h : l1 ≥ l2 <;> simp [h] <;> omega
      rw [hhi_ite, hlo_ite,
          fxMul_aval h20 hhi_61 hm_hi, fxAdd_aval hm_hi h65535 ha_hi, fxMul_aval h256 ha_hi hnum_61,
          fxMul_aval h20 hlo_61 hm_lo, fxAdd_aval hm_lo h65535 hden_61,
          fxDiv_aval hnum_61 hden_61 (by omega) hq61, ret61_of_inFix61 hq61]
  have he12 := heval c1 c2 hc1 hc2
  have he21 := heval c2 c1 hc2 hc1
  have hbl := blend_rgba_over_opaque fg bg hfg hbg
  refine ⟨?_, wcag_chan_floor_exists, he12.1, ?_, ?_, ?_, ?_, hbl.1, hbl.2⟩
  · intro c hc0 hc255
    have hc61 : inFix61 c := by unfold inFix61 aFxHalf; omega
    rcases srgb_chan_lin_bounds c hc61 with ⟨y, hy_eq, _, _, _, _, hy_cert⟩
    exact ⟨y, hy_eq, (hy_cert hc0 hc255).1⟩
  · intro hop
    rcases he12.2 hop with ⟨l1, l2, q, hl1, hl2, hl1_0, hl1_1, hl2_0, hl2_1, hq, hres, hq1, hq2, hl1_ref, hl2_ref⟩
    refine ⟨l1, l2, q, hl1, hl2, hl1_0, hl1_1, hl2_0, hl2_1, hq, hres, hq1, hq2, ?_⟩
    intro s r1 g1 b1 r2 g2 b2 hs hr1 hg1 hb1 hr2 hg2 hb2
    have h1 := hl1_ref s r1 g1 b1 hs hr1 hg1 hb1
    have h2 := hl2_ref s r2 g2 b2 hs hr2 hg2 hb2
    have hS : 0 < 10000 * s := by omega
    have herr := wcag_contrast_error_lt_4 l1 l2 (10000 * s)
      (2126 * r1 + 7152 * g1 + 722 * b1) (2126 * r2 + 7152 * g2 + 722 * b2)
      hl1_0 hl1_1 hl2_0 hl2_1 hS h1.1 h1.2.1 h2.1 h2.2.1 h1.2.2.1 h1.2.2.2 h2.2.2.1 h2.2.2.2
    rw [hq]
    exact ⟨h1.2.2.1, h1.2.2.2, h2.2.2.1, h2.2.2.2, herr.1, herr.2.1, herr.2.2.1, herr.2.2.2⟩
  · by_cases hop : touch_kit_kernel_rgba_a_typed c1 = 255 ∧ touch_kit_kernel_rgba_a_typed c2 = 255
    · rcases he12.2 hop with ⟨l1, l2, q1, hl1, hl2, _, _, _, _, hq1, hres1, _, _, _, _⟩
      rcases he21.2 ⟨hop.2, hop.1⟩ with ⟨l2', l1', q2, hl2', hl1', _, _, _, _, hq2, hres2, _, _, _, _⟩
      rw [hl1] at hl1'; rw [hl2] at hl2'
      injection hl1' with h1e; injection hl2' with h2e
      subst h1e; subst h2e
      have hmaxc : max l1 l2 = max l2 l1 := by omega
      have hminc : min l1 l2 = min l2 l1 := by omega
      rw [hres1, hres2, hq1, hq2, hmaxc, hminc]
    · have hne1 : touch_kit_kernel_rgba_a_typed c1 ≠ 255 ∨ touch_kit_kernel_rgba_a_typed c2 ≠ 255 := by
        by_cases h1 : touch_kit_kernel_rgba_a_typed c1 = 255
        · exact Or.inr (fun h2 => hop ⟨h1, h2⟩)
        · exact Or.inl h1
      have hne2 : touch_kit_kernel_rgba_a_typed c2 ≠ 255 ∨ touch_kit_kernel_rgba_a_typed c1 ≠ 255 :=
        hne1.symm
      rw [he12.1 hne1, he21.1 hne2]
  · intro ha255
    rcases (heval c1 c1 hc1 hc1).2 ⟨ha255, ha255⟩ with ⟨l1, l2, q, hl1, hl2, h0l, _, _, _, hq, hres, _, _, _, _⟩
    rw [hl1] at hl2; injection hl2 with hle; subst hle
    have hmax : max l1 l1 = l1 := by omega
    have hmin : min l1 l1 = l1 := by omega
    rw [hmax, hmin] at hq
    have hq256 : q = 256 := by
      rw [hq, Int.mul_comm 256 (20 * l1 + 65535)]
      exact Int.mul_fdiv_cancel_left 256 (by omega)
    rw [hres, hq256]
  · have h255_61 : inFix61 255 := by unfold inFix61 aFxHalf; omega
    have hfff_61 : inFix61 4294967295 := by unfold inFix61 aFxHalf; omega
    have ha_b : touch_kit_kernel_rgba_a_typed 255 = 255 := by decide
    have ha_w : touch_kit_kernel_rgba_a_typed 4294967295 = 255 := by decide
    rcases (heval 255 4294967295 h255_61 hfff_61).2 ⟨ha_b, ha_w⟩ with
      ⟨l1, l2, q, hl1, hl2, _, _, _, _, hq, hres, _, _, _, _⟩
    rcases wcag_lum_bounds 255 h255_61 with ⟨lb, hlb_eq, _, _, hlb0, _, _⟩
    rcases wcag_lum_bounds 4294967295 hfff_61 with ⟨lw, hlw_eq, _, _, _, hlw1, _⟩
    rw [hl1] at hlb_eq; injection hlb_eq with he1
    rw [hl2] at hlw_eq; injection hlw_eq with he2
    have hl1_z : l1 = 0 := by rw [he1]; exact hlb0 rfl
    have hl2_w : l2 = 65535 := by rw [he2]; exact hlw1 rfl
    rw [hres, hq, hl1_z, hl2_w]
    decide

/-- TK-CTRL-4: `grid-row-count` computes exact ceiling division `ceil(n / cols)` for `1 ≤ cols ≤ 6`
    and `0 < n ≤ 16777216`, returns `0` outside that range, and matches `AVal`. -/
theorem tk_ctrl_4_grid_row_count_exact (n cols : Int)
    (hn : inFix61 n) (hc : inFix61 cols) :
    (1 ≤ cols ∧ cols ≤ 6 ∧ 0 < n ∧ n ≤ 16777216 →
      let rows := touch_kit_kernel_grid_row_count_typed n cols
      1 ≤ rows ∧ rows * cols ≥ n ∧ (rows - 1) * cols < n) ∧
    ((n ≤ 0 ∨ cols < 1 ∨ cols > 6 ∨ n > 16777216) →
      touch_kit_kernel_grid_row_count_typed n cols = 0) ∧
    touch_kit_kernel_grid_row_count (AVal.int n) (AVal.int cols) =
      AVal.int (touch_kit_kernel_grid_row_count_typed n cols) := by
  have h0 : inFix61 0 := by unfold inFix61 aFxHalf; omega
  have h1 : inFix61 1 := by unfold inFix61 aFxHalf; omega
  have h6 : inFix61 6 := by unfold inFix61 aFxHalf; omega
  have hmax : inFix61 16777216 := by unfold inFix61 aFxHalf; omega
  have hml : touch_proto_ids_am_max_lazy_total = AVal.int 16777216 := rfl
  refine ⟨?_, ?_, ?_⟩
  · rintro ⟨hc1, hc6, hn0, hnmax⟩
    have hcm1 : inFix61 (cols - 1) := by unfold inFix61 aFxHalf; omega
    have hnum : inFix61 (n + (cols - 1)) := by unfold inFix61 aFxHalf; omega
    have hq_b : 1 ≤ Int.fdiv (n + (cols - 1)) cols ∧ Int.fdiv (n + (cols - 1)) cols ≤ n + (cols - 1) := by
      have hdiv := Int.mul_fdiv_add_fmod (n + (cols - 1)) cols
      have hrm0 := Int.fmod_nonneg_of_pos (n + (cols - 1)) (show 0 < cols by omega)
      have hrm1 := Int.fmod_lt_of_pos (n + (cols - 1)) (show 0 < cols by omega)
      have hge1 : 1 ≤ Int.fdiv (n + (cols - 1)) cols := by
        by_cases hlt : Int.fdiv (n + (cols - 1)) cols ≤ 0
        · have hmul : cols * Int.fdiv (n + (cols - 1)) cols ≤ cols * 0 :=
            Int.mul_le_mul_of_nonneg_left hlt (by omega)
          omega
        · omega
      have hle : Int.fdiv (n + (cols - 1)) cols ≤ n + (cols - 1) := by
        have hmul : Int.fdiv (n + (cols - 1)) cols * 1 ≤ Int.fdiv (n + (cols - 1)) cols * cols :=
          Int.mul_le_mul_of_nonneg_left (by omega) (by omega)
        rw [Int.mul_comm (Int.fdiv (n + (cols - 1)) cols) cols] at hmul
        omega
      exact ⟨hge1, hle⟩
    have hq61 : inFix61 (Int.fdiv (n + (cols - 1)) cols) := by unfold inFix61 aFxHalf; omega
    have hrows_eq : touch_kit_kernel_grid_row_count_typed n cols = Int.fdiv (n + (cols - 1)) cols := by
      unfold touch_kit_kernel_grid_row_count_typed
      simp only [touch_proto_ids_am_max_lazy_total_typed,
        fxWrap_eq hn, fxWrap_eq hc,
        show aFxWrap 0 = 0 from rfl, show aFxWrap 1 = 1 from rfl,
        show aFxWrap 6 = 6 from rfl, show aFxWrap 16777216 = 16777216 from rfl,
        show ¬ (n ≤ 0) from by omega, show ¬ (cols < 1) from by omega,
        show ¬ (cols > 6) from by omega, show ¬ (n > 16777216) from by omega,
        decide_false, Bool.false_eq_true, ↓reduceDIte]
      rw [fxSubInt_eq hc h1 hcm1, fxAddInt_eq hn hcm1 hnum, fxDivInt_eq hnum hc (by omega) hq61]
    dsimp only
    rw [hrows_eq]
    have hdiv := Int.mul_fdiv_add_fmod (n + (cols - 1)) cols
    have hrm0 := Int.fmod_nonneg_of_pos (n + (cols - 1)) (show 0 < cols by omega)
    have hrm1 := Int.fmod_lt_of_pos (n + (cols - 1)) (show 0 < cols by omega)
    have hcomm : Int.fdiv (n + (cols - 1)) cols * cols = cols * Int.fdiv (n + (cols - 1)) cols :=
      Int.mul_comm _ _
    have hsubm : (Int.fdiv (n + (cols - 1)) cols - 1) * cols =
        Int.fdiv (n + (cols - 1)) cols * cols - cols := by
      rw [Int.sub_mul, Int.one_mul]
    exact ⟨hq_b.1, by omega, by omega⟩
  · intro hoob
    unfold touch_kit_kernel_grid_row_count_typed
    simp only [touch_proto_ids_am_max_lazy_total_typed,
      fxWrap_eq hn, fxWrap_eq hc,
      show aFxWrap 0 = 0 from rfl, show aFxWrap 1 = 1 from rfl,
      show aFxWrap 6 = 6 from rfl, show aFxWrap 16777216 = 16777216 from rfl]
    rcases hoob with h | h | h | h
    · simp [h]
    · by_cases h0n : n ≤ 0 <;> simp [h0n, h]
    · by_cases h0n : n ≤ 0 <;> by_cases h1c : cols < 1 <;> simp [h0n, h1c, h]
    · by_cases h0n : n ≤ 0 <;> by_cases h1c : cols < 1 <;> by_cases h6c : cols > 6 <;> simp [h0n, h1c, h6c, h]
  · unfold touch_kit_kernel_grid_row_count touch_kit_kernel_grid_row_count_typed
    rw [in61_of_inFix61 hn, in61_of_inFix61 hc, aGuard_true, aGuard_true, hml,
        fxLe_aval hn h0, fxLt_aval hc h1, fxGt_aval hc h6, fxGt_aval hn hmax]
    dsimp only
    simp only [touch_proto_ids_am_max_lazy_total_typed,
      fxWrap_eq hn, fxWrap_eq hc, aTruth_aBool,
      show aFxWrap 0 = 0 from rfl, show aFxWrap 1 = 1 from rfl,
      show aFxWrap 6 = 6 from rfl, show aFxWrap 16777216 = 16777216 from rfl]
    by_cases h0n : n ≤ 0
    · simp [h0n, ret61_of_inFix61 h0]
    · by_cases h1c : cols < 1
      · simp [h0n, h1c, ret61_of_inFix61 h0]
      · by_cases h6c : cols > 6
        · simp [h0n, h1c, h6c, ret61_of_inFix61 h0]
        · by_cases hmn : n > 16777216
          · simp [h0n, h1c, h6c, hmn, ret61_of_inFix61 h0]
          · simp only [h0n, h1c, h6c, hmn, decide_false, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte, aTruth_aBool]
            have hcm1 : inFix61 (cols - 1) := by unfold inFix61 aFxHalf; omega
            have hnum : inFix61 (n + (cols - 1)) := by unfold inFix61 aFxHalf; omega
            have hq61 : inFix61 (Int.fdiv (n + (cols - 1)) cols) := by
              have hdiv := Int.mul_fdiv_add_fmod (n + (cols - 1)) cols
              have hrm0 := Int.fmod_nonneg_of_pos (n + (cols - 1)) (show 0 < cols by omega)
              have h0q := Int.fdiv_nonneg (a := n + (cols - 1)) (b := cols) (by omega) (by omega)
              have hle : Int.fdiv (n + (cols - 1)) cols ≤ n + (cols - 1) := by
                have hmul : Int.fdiv (n + (cols - 1)) cols * 1 ≤ Int.fdiv (n + (cols - 1)) cols * cols :=
                  Int.mul_le_mul_of_nonneg_left (by omega) h0q
                rw [Int.mul_comm (Int.fdiv (n + (cols - 1)) cols) cols] at hmul; omega
              unfold inFix61 aFxHalf; omega
            rw [fxSub_aval hc h1 hcm1, fxAdd_aval hn hcm1 hnum, fxDiv_aval hnum hc (by omega) hq61,
                fxSubInt_eq hc h1 hcm1, fxAddInt_eq hn hcm1 hnum, fxDivInt_eq hnum hc (by omega) hq61,
                ret61_of_inFix61 hq61]

/-- TK-CTRL-5: `page-consume-terminal` accepts iff `req_active ∧ req_gen = cur_gen ∧ req_tok = cur_tok`,
    clears `next_req_active = false` on acceptance, preserves `req_active` on rejection, and matches `AVal`. -/
theorem tk_ctrl_5_pagination_one_shot_consumption (reqActive : Bool)
    (curGen curTok reqGen reqTok : Int)
    (hcg : inFix61 curGen) (hct : inFix61 curTok)
    (hrg : inFix61 reqGen) (hrt : inFix61 reqTok) :
    let res := touch_kit_kernel_page_consume_terminal_typed reqActive curGen curTok reqGen reqTok
    (res.accepted = true ↔ reqActive = true ∧ reqGen = curGen ∧ reqTok = curTok) ∧
    (res.accepted = true → res.next_req_active = false) ∧
    (res.accepted = false → res.next_req_active = reqActive) ∧
    touch_kit_kernel_page_can_consume_p_typed reqActive curGen curTok reqGen reqTok = res.accepted ∧
    touch_kit_kernel_page_can_consume_p (aBool reqActive) (AVal.int curGen) (AVal.int curTok)
      (AVal.int reqGen) (AVal.int reqTok) = aBool res.accepted ∧
    touch_kit_kernel_page_consume_terminal (aBool reqActive) (AVal.int curGen) (AVal.int curTok)
      (AVal.int reqGen) (AVal.int reqTok) =
      touch_kit_kernel_make_pageconsumeresult (aBool res.accepted) (aBool res.next_req_active) := by
  have hcan_eq :
      touch_kit_kernel_page_can_consume_p_typed reqActive curGen curTok reqGen reqTok =
        ((reqActive && decide (reqGen = curGen)) && decide (reqTok = curTok)) := by
    unfold touch_kit_kernel_page_can_consume_p_typed
    rw [fxWrap_eq hrg, fxWrap_eq hcg, fxWrap_eq hrt, fxWrap_eq hct]
  have hcan_aval :
      touch_kit_kernel_page_can_consume_p (aBool reqActive) (AVal.int curGen) (AVal.int curTok)
        (AVal.int reqGen) (AVal.int reqTok) =
        aBool (touch_kit_kernel_page_can_consume_p_typed reqActive curGen curTok reqGen reqTok) := by
    unfold touch_kit_kernel_page_can_consume_p
    rw [in61_of_inFix61 hcg, in61_of_inFix61 hct, in61_of_inFix61 hrg, in61_of_inFix61 hrt,
        aGuard_true, aGuard_true, aGuard_true, aGuard_true,
        fxEq_aval hrg hcg, fxEq_aval hrt hct, aTruth_aBool, hcan_eq]
    cases reqActive
    · rfl
    · by_cases hg : reqGen = curGen <;> by_cases ht : reqTok = curTok <;> simp [hg, ht]
  have hres_eq :
      touch_kit_kernel_page_consume_terminal_typed reqActive curGen curTok reqGen reqTok =
        if touch_kit_kernel_page_can_consume_p_typed reqActive curGen curTok reqGen reqTok = true then
          TouchKitKernelPageconsumeresult.mk true false
        else
          TouchKitKernelPageconsumeresult.mk false reqActive := by
    unfold touch_kit_kernel_page_consume_terminal_typed
    split <;> simp_all
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · rw [hres_eq]
    cases hc : touch_kit_kernel_page_can_consume_p_typed reqActive curGen curTok reqGen reqTok
    · simp only [Bool.false_eq_true, ↓reduceIte]
      rw [hcan_eq] at hc
      constructor
      · intro h; contradiction
      · rintro ⟨rfl, rfl, rfl⟩; simp at hc
    · simp only [↓reduceIte]
      rw [hcan_eq] at hc
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hc
      exact ⟨fun _ => ⟨hc.1.1, hc.1.2, hc.2⟩, fun _ => trivial⟩
  · rw [hres_eq]
    split <;> simp
  · rw [hres_eq]
    split <;> simp
  · rw [hres_eq]
    cases touch_kit_kernel_page_can_consume_p_typed reqActive curGen curTok reqGen reqTok <;> rfl
  · rw [hcan_aval, hres_eq]
    cases touch_kit_kernel_page_can_consume_p_typed reqActive curGen curTok reqGen reqTok <;> rfl
  · unfold touch_kit_kernel_page_consume_terminal
    rw [in61_of_inFix61 hcg, in61_of_inFix61 hct, in61_of_inFix61 hrg, in61_of_inFix61 hrt,
        aGuard_true, aGuard_true, aGuard_true, aGuard_true,
        hcan_aval, aTruth_aBool, hres_eq]
    cases touch_kit_kernel_page_can_consume_p_typed reqActive curGen curTok reqGen reqTok
    · simp only [Bool.false_eq_true, ↓reduceIte]
      rw [show aIsBoxedStruct "__struct_touch_kit.kernel/pageconsumeresult" 2
            (touch_kit_kernel_make_pageconsumeresult AVal.nil (aBool reqActive)) = true from rfl,
          aGuardTy_true]
      rfl
    · simp only [↓reduceIte]
      rw [show aIsBoxedStruct "__struct_touch_kit.kernel/pageconsumeresult" 2
            (touch_kit_kernel_make_pageconsumeresult aTrue AVal.nil) = true from rfl,
          aGuardTy_true]
      rfl

-- ===========================================================================
-- Mandatory 100% Public Theorem Axiom Audits (22/22)
-- ===========================================================================

#print axioms TouchKitExtractedProof.tk_scroll_1_single_consumer_exclusive
#print axioms TouchKitExtractedProof.tk_scroll_2_exact_conservation
#print axioms TouchKitExtractedProof.tk_scroll_3_bounds_preserved
#print axioms TouchKitExtractedProof.tk_scroll_4_downward_header_first
#print axioms TouchKitExtractedProof.tk_scroll_5_downward_feed_after_collapsed
#print axioms TouchKitExtractedProof.tk_scroll_6_upward_never_resurfaces_mid_feed
#print axioms TouchKitExtractedProof.tk_scroll_7_upward_top_resurfaces_header
#print axioms TouchKitExtractedProof.tk_scroll_8_sign_monotone_and_expand
#print axioms TouchKitExtractedProof.tk_nav_1_depth_bounded
#print axioms TouchKitExtractedProof.tk_nav_2_screen_id_u32_valid
#print axioms TouchKitExtractedProof.tk_nav_3_no_dup_and_z_order_safe
#print axioms TouchKitExtractedProof.tk_nav_4_pop_event_converges
#print axioms TouchKitExtractedProof.tk_nav_5_pop_to_root_depth_zero
#print axioms TouchKitExtractedProof.tk_nav_6_deep_link_pos_id_no_overflow
#print axioms TouchKitExtractedProof.tk_cap_1_zero_denies_required
#print axioms TouchKitExtractedProof.tk_cap_2_exact_subset
#print axioms TouchKitExtractedProof.tk_cap_3_attenuation_monotone
#print axioms TouchKitExtractedProof.tk_ctrl_1_slider_bounds_and_endpoints
#print axioms TouchKitExtractedProof.tk_ctrl_2_slider_nearest_tick_optimal
#print axioms TouchKitExtractedProof.tk_ctrl_3_wcag_contrast_exact_formula
#print axioms TouchKitExtractedProof.tk_ctrl_4_grid_row_count_exact
#print axioms TouchKitExtractedProof.tk_ctrl_5_pagination_one_shot_consumption

end TouchKitExtractedProof

