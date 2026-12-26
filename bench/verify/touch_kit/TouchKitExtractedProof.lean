-- @alien-proof: extracted
import TouchKitExtracted
import AlienTypedPrelude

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

-- Uses Lean's default recursion limit.
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

namespace TouchKitExtractedProof

open AlienPrelude
open AlienTypedPrelude
open TouchKitExtracted

variable [AValModel]

-- ===========================================================================
-- Frozen Specification Predicates (mirrored verbatim in TouchKitExtractedContract.txt)
-- ===========================================================================

/-- Signed 61-bit Alien fixnum domain: `[-2^60, 2^60 - 1]`. -/
def inFix61 (n : Int) : Prop := -aFxHalf <= n /\ n < aFxHalf

/-- Signed 59-bit AlienTouch mobile integer domain `I_MOB = [-2^58, 2^58 - 1]`. -/
def inIMob (n : Int) : Prop := -288230376151711744 <= n /\ n <= 288230376151711743

/-- Well-formed field invariant for `CollapseState`. -/
def validCollapseFields (expH colH hoff fscr fmax ggen jgen : Int) : Prop :=
  0 <= colH /\ colH <= expH /\ expH <= 536870911 /\
  0 <= hoff /\ hoff <= expH - colH /\
  0 <= fscr /\ fscr <= fmax /\ fmax <= 1099511627776 /\
  inFix61 ggen /\ inFix61 jgen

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
  t = hi \/ (exists k : Int, 0 <= k /\ t = lo + k * step /\ t <= hi)

/-- Exact WCAG 2.1 sRGB-to-linear half-ULP bound for channel `c in [0, 255]` and Q16 integer `y`:
    `|y - 65535 * f_WCAG(c / 255)| <= 1/2`, expressed in exact integer arithmetic without reals
    (`65535 * (c / (255 * 12.92)) = 6425 * c / 323` for `c <= 10`, and
    `(c / 255 + 0.055) / 1.055 = (40 * c + 561) / 10761` raised to the 5th/12th power for `c >= 11`). -/
def wcagLinHalfUlp (c y : Int) : Prop :=
  0 <= y /\ y <= 65535 /\
  if c <= 10 then
    323 * (2 * y - 1) <= 2 * 6425 * c /\ 2 * 6425 * c <= 323 * (2 * y + 1)
  else
    ((2 * y - 1) ^ 5) * (10761 ^ 12) <= ((2 * 65535) ^ 5) * ((40 * c + 561) ^ 12) /\
    ((2 * 65535) ^ 5) * ((40 * c + 561) ^ 12) <= ((2 * y + 1) ^ 5) * (10761 ^ 12)

/-- Closed integer bracket `[val, val + 1]` for the scaled WCAG 2.1 linear channel
    `s * 65535 * f_WCAG(c / 255)` at `c in [0, 255]` and `s > 0`:
    `val / s <= 65535 * f_WCAG(c / 255) <= (val + 1) / s`. At an exact integer boundary,
    both adjacent integers (`val` and `val + 1`) may qualify;
    `tk_ctrl_3_wcag_contrast_exact_formula` holds universally for any qualifying bracket. -/
def wcagChanFloor (c s val : Int) : Prop :=
  0 <= val /\ val <= 65535 * s /\
  if c <= 10 then
    323 * val <= 6425 * c * s /\ 6425 * c * s <= 323 * (val + 1)
  else
    (val ^ 5) * (10761 ^ 12) <= ((65535 * s) ^ 5) * ((40 * c + 561) ^ 12) /\
    ((65535 * s) ^ 5) * ((40 * c + 561) ^ 12) <= ((val + 1) ^ 5) * (10761 ^ 12)

-- ===========================================================================
-- Private 61-bit Fixnum, Bitwise & Struct-Accessor Lemmas
-- ===========================================================================

private theorem f61 {n : Int} (h1 : -1152921504606846976 <= n) (h2 : n < 1152921504606846976) : inFix61 n :=
  And.intro h1 h2

private theorem imob61 {n : Int} (h : inIMob n) : inFix61 n :=
  f61 (by unfold inIMob at h; omega) (by unfold inIMob at h; omega)

private theorem in61 {n : Int} (h : inFix61 n) : aIn61 (AVal.int n) = true := alien_in61_of_bounds h

private theorem ret61 {n : Int} (h : inFix61 n) : aRet61 (AVal.int n) = AVal.int n := alien_ret61_of_bounds h

private theorem fxW {n : Int} (h : inFix61 n) : aFxWrap n = n := alien_fxWrap_of_bounds h

private theorem fxok {a b : Int} (ha : inFix61 a) (hb : inFix61 b) : (aIsFix a && aIsFix b) = true := by
  simp only [alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self]

private theorem fxAddInt_eq {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a + b)) :
    aFxAddInt a b = a + b := by simp only [aFxAddInt, fxW ha, fxW hb, fxW hab]

private theorem fxSubInt_eq {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a - b)) :
    aFxSubInt a b = a - b := by simp only [aFxSubInt, fxW ha, fxW hb, fxW hab]

private theorem fxMulInt_eq {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a * b)) :
    aFxMulInt a b = a * b := by simp only [aFxMulInt, fxW ha, fxW hb, fxW hab]

private theorem fxDivInt_eq {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hb0 : Ne b 0)
    (hq : inFix61 (Int.fdiv a b)) : aFxDivInt a b = Int.fdiv a b := by
  simp only [aFxDivInt, fxW ha, fxW hb, beq_iff_eq, hb0, reduceIte, fxW hq]

private theorem fxModInt_eq {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hb0 : Ne b 0)
    (hr : inFix61 (Int.fmod a b)) : aFxModInt a b = Int.fmod a b := by
  simp only [aFxModInt, fxW ha, fxW hb, beq_iff_eq, hb0, reduceIte, fxW hr]

private theorem fxAdd_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a + b)) :
    aFxAdd (AVal.int a) (AVal.int b) = AVal.int (a + b) := by
  simp only [aFxAdd, fxok ha hb, reduceIte, fxAddInt_eq ha hb hab]

private theorem fxSub_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a - b)) :
    aFxSub (AVal.int a) (AVal.int b) = AVal.int (a - b) := by
  simp only [aFxSub, fxok ha hb, reduceIte, fxSubInt_eq ha hb hab]

private theorem fxMul_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a * b)) :
    aFxMul (AVal.int a) (AVal.int b) = AVal.int (a * b) := by
  simp only [aFxMul, fxok ha hb, reduceIte, fxMulInt_eq ha hb hab]

private theorem fxDiv_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hb0 : Ne b 0)
    (hq : inFix61 (Int.fdiv a b)) : aFxDiv (AVal.int a) (AVal.int b) = AVal.int (Int.fdiv a b) := by
  simp only [aFxDiv, fxok ha hb, Bool.not_true, Bool.false_eq_true, reduceIte, beq_iff_eq, hb0, fxW hq]

private theorem fxMod_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hb0 : Ne b 0)
    (hr : inFix61 (Int.fmod a b)) : aFxMod (AVal.int a) (AVal.int b) = AVal.int (Int.fmod a b) := by
  simp only [aFxMod, fxok ha hb, Bool.not_true, Bool.false_eq_true, reduceIte, beq_iff_eq, hb0, fxW hr]

private theorem fxEq_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxEq (AVal.int a) (AVal.int b) = aBool (decide (a = b)) := by simp only [aFxEq, fxok ha hb, reduceIte]

private theorem fxLt_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxLt (AVal.int a) (AVal.int b) = aBool (decide (a < b)) := by simp only [aFxLt, fxok ha hb, reduceIte]

private theorem fxLe_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxLe (AVal.int a) (AVal.int b) = aBool (decide (a <= b)) := by simp only [aFxLe, fxok ha hb, reduceIte]

private theorem fxGt_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxGt (AVal.int a) (AVal.int b) = aBool (decide (a > b)) := by simp only [aFxGt, fxok ha hb, reduceIte]

private theorem fxGe_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxGe (AVal.int a) (AVal.int b) = aBool (decide (a >= b)) := by simp only [aFxGe, fxok ha hb, reduceIte]

private theorem fxAnd_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxAnd (AVal.int a) (AVal.int b) = AVal.int (aFxAndInt a b) := by simp only [aFxAnd, fxok ha hb, reduceIte]

private theorem fxOr_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxOr (AVal.int a) (AVal.int b) = AVal.int (aFxOrInt a b) := by simp only [aFxOr, fxok ha hb, reduceIte]

private theorem fxShl_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxShl (AVal.int a) (AVal.int b) = AVal.int (aFxShlInt a b) := by simp only [aFxShl, fxok ha hb, reduceIte]

private theorem fxShr_aval {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxShr (AVal.int a) (AVal.int b) = AVal.int (aFxShrInt a b) := by simp only [aFxShr, fxok ha hb, reduceIte]

private theorem emodM {n : Int} (h0 : 0 <= n) (h1 : n < 2305843009213693952) : Int.emod n aFxModVal = n :=
  Int.emod_eq_of_lt h0 h1

private theorem fxWn {n : Nat} (h : n < 1152921504606846976) : aFxWrap (n : Int) = n := alien_fxWrap_ofNat h

private theorem fxAndInt_nat {a b : Nat} (ha : a < 1152921504606846976) (hb : b < 1152921504606846976) :
    aFxAndInt (a : Int) (b : Int) = ((a &&& b : Nat) : Int) := by
  have hle : (a &&& b) <= a := Nat.and_le_left
  simp only [aFxAndInt, emodM (Int.natCast_nonneg a) (show (a : Int) < 2305843009213693952 by omega),
    emodM (Int.natCast_nonneg b) (show (b : Int) < 2305843009213693952 by omega), Int.toNat_natCast,
    Int.ofNat_eq_natCast, fxWn (show (a &&& b) < 1152921504606846976 by omega)]

private theorem fxOrInt_nat {a b : Nat} (ha : a < 4294967296) (hb : b < 4294967296) :
    aFxOrInt (a : Int) (b : Int) = ((a ||| b : Nat) : Int) := by
  have hlt : (a ||| b) < 4294967296 := Nat.or_lt_two_pow (n := 32) ha hb
  simp only [aFxOrInt, emodM (Int.natCast_nonneg a) (show (a : Int) < 2305843009213693952 by omega),
    emodM (Int.natCast_nonneg b) (show (b : Int) < 2305843009213693952 by omega), Int.toNat_natCast,
    Int.ofNat_eq_natCast, fxWn (show (a ||| b) < 1152921504606846976 by omega)]

private theorem fxShlInt_nat {a s : Nat} (hs : s < 32) (hlt : a * 2 ^ s < 4294967296) :
    aFxShlInt (a : Int) (s : Int) = ((a * 2 ^ s : Nat) : Int) := by
  have ha : a < 4294967296 := Nat.lt_of_le_of_lt (Nat.le_mul_of_pos_right a (Nat.two_pow_pos s)) hlt
  have hs64 : Int.emod (s : Int) 64 = s := Int.emod_eq_of_lt (Int.natCast_nonneg s) (by omega)
  simp only [aFxShlInt, fxWn (show s < 1152921504606846976 by omega), hs64,
    emodM (Int.natCast_nonneg a) (show (a : Int) < 2305843009213693952 by omega), Int.toNat_natCast,
    Int.ofNat_eq_natCast, Nat.shiftLeft_eq, fxWn (show a * 2 ^ s < 1152921504606846976 by omega)]

private theorem fxAndInt_mask255_bounds (x : Int) : 0 <= aFxAndInt x 255 /\ aFxAndInt x 255 <= 255 := by
  have h := alien_fxAndInt_mask_bounds x 255 (by decide)
  exact And.intro h.1 h.2

private theorem aval_clamp_eq {x lo hi : Int} (hx : inFix61 x) (hlo : inFix61 lo) (hhi : inFix61 hi) :
    touch_proto_ids_am_clamp_i64 (AVal.int x) (AVal.int lo) (AVal.int hi) =
      AVal.int (touch_proto_ids_am_clamp_i64_typed x lo hi) := by
  unfold touch_proto_ids_am_clamp_i64 touch_proto_ids_am_clamp_i64_typed
  simp only [in61 hx, in61 hlo, in61 hhi, alien_aGuard_true, aLt, aGt, aTruth_aBool, fxW hx, fxW hlo, fxW hhi]
  by_cases h1 : x < lo <;> by_cases h2 : x > hi <;>
    simp only [h1, h2, decide_true, decide_false, Bool.false_eq_true, reduceIte, dite_true, dite_false, ret61 hx,
      ret61 hlo, ret61 hhi]

private theorem clamp_bounds {x lo hi : Int} (h : lo <= hi) :
    lo <= touch_proto_ids_am_clamp_i64_typed x lo hi /\ touch_proto_ids_am_clamp_i64_typed x lo hi <= hi := by
  unfold touch_proto_ids_am_clamp_i64_typed; split <;> (try split) <;> omega

private theorem clamp_inFix61 {x lo hi : Int} (hlo : inFix61 lo) (hhi : inFix61 hi) (hle : lo <= hi) :
    inFix61 (touch_proto_ids_am_clamp_i64_typed x lo hi) := by
  have hb := clamp_bounds (x := x) hle; unfold inFix61 at hlo hhi |-; omega

private theorem mkCollapseAVal_vec {expH colH hoff fscr fmax ggen jgen : Int}
    (he : inFix61 expH) (hc : inFix61 colH) (hh : inFix61 hoff)
    (hf : inFix61 fscr) (hm : inFix61 fmax) (hg : inFix61 ggen) (hj : inFix61 jgen) :
    mkCollapseAVal expH colH hoff fscr fmax ggen jgen =
      AVal.vec [AVal.sym "__struct_touch_kit.kernel/collapsestate",
        AVal.int expH, AVal.int colH, AVal.int hoff, AVal.int fscr, AVal.int fmax, AVal.int ggen, AVal.int jgen] := by
  simp only [mkCollapseAVal, touch_kit_kernel_make_collapsestate, in61 he, in61 hc, in61 hh, in61 hf, in61 hm,
    in61 hg, in61 hj, alien_aGuard_true]

private theorem isBoxed_mkCollapseAVal {expH colH hoff fscr fmax ggen jgen : Int}
    (he : inFix61 expH) (hc : inFix61 colH) (hh : inFix61 hoff)
    (hf : inFix61 fscr) (hm : inFix61 fmax) (hg : inFix61 ggen) (hj : inFix61 jgen) :
    aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7
      (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) = true := by
  rw [mkCollapseAVal_vec he hc hh hf hm hg hj]; rfl

private theorem isBoxed_make_collapsestate {expH colH hoff fscr fmax ggen jgen : Int}
    (he : inFix61 expH) (hc : inFix61 colH) (hh : inFix61 hoff)
    (hf : inFix61 fscr) (hm : inFix61 fmax) (hg : inFix61 ggen) (hj : inFix61 jgen) :
    aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7 (touch_kit_kernel_make_collapsestate (AVal.int expH)
      (AVal.int colH) (AVal.int hoff) (AVal.int fscr) (AVal.int fmax) (AVal.int ggen) (AVal.int jgen)) = true :=
  isBoxed_mkCollapseAVal he hc hh hf hm hg hj

private theorem isBoxed_make_collapsestep {expH colH hoff fscr fmax ggen jgen c h f dr ds : Int}
    (he : inFix61 expH) (hc : inFix61 colH) (hh : inFix61 hoff)
    (hf : inFix61 fscr) (hm : inFix61 fmax) (hg : inFix61 ggen) (hj : inFix61 jgen)
    (hco : inFix61 c) (hhd : inFix61 h) (hfd : inFix61 f) (hdr : inFix61 dr) (hds : inFix61 ds) :
    aIsBoxedStruct "__struct_touch_kit.kernel/collapsestep" 6
      (touch_kit_kernel_make_collapsestep (mkCollapseAVal expH colH hoff fscr fmax ggen jgen)
        (AVal.int c) (AVal.int h) (AVal.int f) (AVal.int dr) (AVal.int ds)) = true := by
  simp only [touch_kit_kernel_make_collapsestep, isBoxed_mkCollapseAVal he hc hh hf hm hg hj, in61 hco, in61 hhd,
    in61 hfd, in61 hdr, in61 hds, alien_aGuardTy_true, alien_aGuard_true]; rfl

private theorem cs_accessors {expH colH hoff fscr fmax ggen jgen : Int}
    (he : inFix61 expH) (hc : inFix61 colH) (hh : inFix61 hoff)
    (hf : inFix61 fscr) (hm : inFix61 fmax) (hg : inFix61 ggen) (hj : inFix61 jgen) :
    let st := mkCollapseAVal expH colH hoff fscr fmax ggen jgen
    touch_kit_kernel_collapsestate_expanded_h_q4 st = AVal.int expH /\
    touch_kit_kernel_collapsestate_collapsed_h_q4 st = AVal.int colH /\
    touch_kit_kernel_collapsestate_header_offset_q4 st = AVal.int hoff /\
    touch_kit_kernel_collapsestate_feed_scroll_q4 st = AVal.int fscr /\
    touch_kit_kernel_collapsestate_max_feed_scroll_q4 st = AVal.int fmax /\
    touch_kit_kernel_collapsestate_geom_gen st = AVal.int ggen /\
    touch_kit_kernel_collapsestate_jump_gen st = AVal.int jgen := by
  simp only [mkCollapseAVal_vec he hc hh hf hm hg hj]
  exact And.intro (ret61 he) (And.intro (ret61 hc) (And.intro (ret61 hh) (And.intro (ret61 hf)
    (And.intro (ret61 hm) (And.intro (ret61 hg) (ret61 hj))))))

private theorem cs_with_eq {expH colH hoff fscr fmax ggen jgen hoff' fscr' : Int}
    (he : inFix61 expH) (hc : inFix61 colH) (hh : inFix61 hoff)
    (hf : inFix61 fscr) (hm : inFix61 fmax) (hg : inFix61 ggen) (hj : inFix61 jgen)
    (hh' : inFix61 hoff') (hf' : inFix61 fscr') :
    touch_kit_kernel_cs_with (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int hoff') (AVal.int fscr') =
      mkCollapseAVal expH colH hoff' fscr' fmax ggen jgen := by
  have hacc := cs_accessors he hc hh hf hm hg hj
  unfold touch_kit_kernel_cs_with
  rw [isBoxed_mkCollapseAVal he hc hh hf hm hg hj, in61 hh', in61 hf', alien_aGuardTy_true, alien_aGuard_true,
    alien_aGuard_true, hacc.1, hacc.2.1, hacc.2.2.2.2.1, hacc.2.2.2.2.2.1, hacc.2.2.2.2.2.2]
  change (let r := mkCollapseAVal expH colH hoff' fscr' fmax ggen jgen
    aGuardTy (aIsBoxedStruct "__struct_touch_kit.kernel/collapsestate" 7 r) r r) = _
  simp only [isBoxed_mkCollapseAVal he hc hh' hf' hm hg hj, alien_aGuardTy_true]

-- ===========================================================================
-- Private Integer Model & Master Characterization of `collapse-step`
-- ===========================================================================

/-- Consumer chosen by `collapse-step` (`0` none, `1` header, `2` feed). -/
private def csC (span hoff fscr fmax d : Int) : Int :=
  if d = 0 then 0 else if d > 0 then (if span - hoff > 0 then 1 else if fmax - fscr > 0 then 2 else 0)
  else if fscr > 0 then 2 else if hoff > 0 then 1 else 0

/-- Header delta consumed by `collapse-step`. -/
private def csH (span hoff fscr fmax d : Int) : Int :=
  if d = 0 then 0 else if d > 0 then (if span - hoff > 0 then (if d <= span - hoff then d else span - hoff) else 0)
  else if fscr > 0 then 0 else if hoff > 0 then (if d >= -hoff then d else -hoff) else 0

/-- Feed delta consumed by `collapse-step`. -/
private def csF (span hoff fscr fmax d : Int) : Int :=
  if d = 0 then 0
  else if d > 0 then
    (if span - hoff > 0 then 0 else if fmax - fscr > 0 then (if d <= fmax - fscr then d else fmax - fscr)
    else 0)
  else if fscr > 0 then (if d >= -fscr then d else -fscr) else 0

/-- Deferred remainder of `collapse-step` (the unconsumed part of a header-down or feed-up step). -/
private def csDr (span hoff fscr fmax d : Int) : Int :=
  if d = 0 then 0 else if d > 0 then (if span - hoff > 0 then d - csH span hoff fscr fmax d else 0)
  else if fscr > 0 then d - csF span hoff fscr fmax d else 0

/-- Discarded delta of `collapse-step` (the unconsumed part of a feed-down, header-up, or idle step). -/
private def csDs (span hoff fscr fmax d : Int) : Int :=
  if d = 0 then 0 else if d > 0 then (if span - hoff > 0 then 0 else d - csF span hoff fscr fmax d)
  else if fscr > 0 then 0 else d - csH span hoff fscr fmax d

private theorem cs_cases (X Y fscr hoff d : Int) :
    d = 0 \/ (Not (d = 0) /\ d > 0 /\ X > 0 /\ d <= X) \/ (Not (d = 0) /\ d > 0 /\ X > 0 /\ Not (d <= X)) \/
    (Not (d = 0) /\ d > 0 /\ Not (X > 0) /\ Y > 0 /\ d <= Y) \/
    (Not (d = 0) /\ d > 0 /\ Not (X > 0) /\ Y > 0 /\ Not (d <= Y)) \/
    (Not (d = 0) /\ d > 0 /\ Not (X > 0) /\ Not (Y > 0)) \/ (Not (d = 0) /\ Not (d > 0) /\ fscr > 0 /\ d >= -fscr) \/
    (Not (d = 0) /\ Not (d > 0) /\ fscr > 0 /\ Not (d >= -fscr)) \/
    (Not (d = 0) /\ Not (d > 0) /\ Not (fscr > 0) /\ hoff > 0 /\ d >= -hoff) \/
    (Not (d = 0) /\ Not (d > 0) /\ Not (fscr > 0) /\ hoff > 0 /\ Not (d >= -hoff)) \/
    (Not (d = 0) /\ Not (d > 0) /\ Not (fscr > 0) /\ Not (hoff > 0)) := by
  by_cases h0 : d = 0 <;> by_cases h1 : d > 0 <;> by_cases h2 : X > 0 <;> by_cases h3 : Y > 0 <;>
    by_cases h4 : fscr > 0 <;> by_cases h5 : hoff > 0 <;> simp only [h0, h1, h2, h3, h4, h5, or_true, false_or,
      or_false, true_and, false_and, and_false, and_true, not_true_eq_false, not_false_eq_true] <;> omega

private theorem cs_master (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen) (hd : inIMob delta) :
    touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
      touch_kit_kernel_make_collapsestep
        (mkCollapseAVal expH colH (hoff + csH (expH - colH) hoff fscr fmax delta)
          (fscr + csF (expH - colH) hoff fscr fmax delta) fmax ggen jgen)
        (AVal.int (csC (expH - colH) hoff fscr fmax delta)) (AVal.int (csH (expH - colH) hoff fscr fmax delta))
        (AVal.int (csF (expH - colH) hoff fscr fmax delta)) (AVal.int (csDr (expH - colH) hoff fscr fmax delta))
        (AVal.int (csDs (expH - colH) hoff fscr fmax delta)) := by
  have hg := hv.2.2.2.2.2.2.2.2.1; have hj := hv.2.2.2.2.2.2.2.2.2
  unfold validCollapseFields at hv; unfold inIMob at hd
  have he := f61 (n := expH) (by omega) (by omega); have hc := f61 (n := colH) (by omega) (by omega)
  have hh := f61 (n := hoff) (by omega) (by omega); have hf := f61 (n := fscr) (by omega) (by omega)
  have hm := f61 (n := fmax) (by omega) (by omega); have hd61 := f61 (n := delta) (by omega) (by omega)
  have h0 := f61 (n := 0) (by omega) (by omega)
  have hacc := cs_accessors he hc hh hf hm hg hj
  unfold touch_kit_kernel_collapse_step
  rw [isBoxed_mkCollapseAVal he hc hh hf hm hg hj, in61 hd61, alien_aGuardTy_true, alien_aGuard_true, hacc.1,
    hacc.2.1, hacc.2.2.1, hacc.2.2.2.1, hacc.2.2.2.2.1, fxSub_aval he hc (f61 (by omega) (by omega))]
  dsimp only
  rw [fxEq_aval hd61 h0, fxGt_aval hd61 h0, fxSub_aval (f61 (by omega) (by omega)) hh (f61 (by omega) (by omega)),
    fxGt_aval (f61 (by omega) (by omega)) h0, fxLe_aval hd61 (f61 (by omega) (by omega)),
    fxSub_aval hm hf (f61 (by omega) (by omega)), fxGt_aval (f61 (by omega) (by omega)) h0,
    fxLe_aval hd61 (f61 (by omega) (by omega)), fxGt_aval hf h0, fxSub_aval h0 hf (f61 (by omega) (by omega)),
    fxGe_aval hd61 (f61 (by omega) (by omega)), fxGt_aval hh h0, fxSub_aval h0 hh (f61 (by omega) (by omega)),
    fxGe_aval hd61 (f61 (by omega) (by omega)), show touch_kit_kernel_consume_none = AVal.int 0 from rfl,
    show touch_kit_kernel_consume_header = AVal.int 1 from rfl,
    show touch_kit_kernel_consume_feed = AVal.int 2 from rfl]
  unfold inFix61 aFxHalf at hg hj
  simp only [aTruth_aBool, decide_eq_true_eq, Int.zero_sub, csC, csH, csF, csDr, csDs]
  rcases cs_cases (expH - colH - hoff) (fmax - fscr) fscr hoff delta with h | h | h | h | h | h | h | h | h | h | h <;>
    simp (disch := first | assumption | (apply f61 <;> omega)) only [h, reduceIte, fxAdd_aval, fxSub_aval, cs_with_eq,
      isBoxed_make_collapsestep, alien_aGuardTy_true, Int.add_zero, Int.sub_zero]
private theorem cs_exists (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen) (hd : inIMob delta)
    (P : Int -> Int -> Int -> Int -> Int -> Int -> Int -> Prop)
    (hP : P (hoff + csH (expH - colH) hoff fscr fmax delta) (fscr + csF (expH - colH) hoff fscr fmax delta)
      (csC (expH - colH) hoff fscr fmax delta) (csH (expH - colH) hoff fscr fmax delta)
      (csF (expH - colH) hoff fscr fmax delta) (csDr (expH - colH) hoff fscr fmax delta)
      (csDs (expH - colH) hoff fscr fmax delta)) :
    exists hoff' fscr' c h f dr ds : Int,
      touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
        touch_kit_kernel_make_collapsestep (mkCollapseAVal expH colH hoff' fscr' fmax ggen jgen)
          (AVal.int c) (AVal.int h) (AVal.int f) (AVal.int dr) (AVal.int ds) /\ P hoff' fscr' c h f dr ds :=
  Exists.intro _ (Exists.intro _ (Exists.intro _ (Exists.intro _ (Exists.intro _ (Exists.intro _ (Exists.intro _
    (And.intro (cs_master expH colH hoff fscr fmax ggen jgen delta hv hd) hP)))))))

private theorem cs_arith (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen) (hd : inIMob delta) (C H F Dr Ds : Int)
    (hC : C = csC (expH - colH) hoff fscr fmax delta) (hH : H = csH (expH - colH) hoff fscr fmax delta)
    (hF : F = csF (expH - colH) hoff fscr fmax delta) (hDr : Dr = csDr (expH - colH) hoff fscr fmax delta)
    (hDs : Ds = csDs (expH - colH) hoff fscr fmax delta) :
    validCollapseFields expH colH (hoff + H) (fscr + F) fmax ggen jgen /\ (H = 0 \/ F = 0) /\
    (C = 0 -> H = 0 /\ F = 0) /\ (C = 1 -> F = 0) /\ (C = 2 -> H = 0) /\
    (signInt (H + F) = 0 \/ signInt (H + F) = signInt delta) /\ (Ne C 0 -> signInt (H + F) = signInt delta) /\
    H + F + Dr + Ds = delta /\ inIMob H /\ inIMob F /\ inIMob Dr /\ inIMob Ds /\ inIMob (hoff + H) /\
    inIMob (fscr + F) := by
  have sg : forall x : Int, (0 < x /\ signInt x = 1) \/ (x < 0 /\ signInt x = -1) \/ (x = 0 /\ signInt x = 0) :=
    fun x => by unfold signInt; split <;> (try split) <;> omega
  have s1 := sg (H + F); have s2 := sg delta; clear sg
  subst hC hH hF hDr hDs; unfold validCollapseFields inIMob inFix61 aFxHalf at *
  simp only [csC, csH, csF, csDr, csDs] at s1 |-
  rcases cs_cases (expH - colH - hoff) (fmax - fscr) fscr hoff delta with h | h | h | h | h | h | h | h | h | h | h <;>
    simp only [h, reduceIte, true_and, and_true, true_or, or_true, true_implies, implies_true, ne_eq,
      not_true_eq_false, false_implies] at s1 |- <;> omega

-- ===========================================================================
-- Suite 1: Single-Consumer Collapsing Scroll & Header (TK-SCROLL-1..8)
-- ===========================================================================

/-- TK-SCROLL-1: Every `collapse-step` moves at most one consumer (`header_delta = 0 \/ feed_delta = 0`). -/
theorem tk_scroll_1_single_consumer_exclusive
    (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen)
    (hd : inIMob delta) :
    exists hoff' fscr' c h f defRem disc : Int,
      touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH hoff' fscr' fmax ggen jgen)
          (AVal.int c) (AVal.int h) (AVal.int f) (AVal.int defRem) (AVal.int disc) /\
      (h = 0 \/ f = 0) /\
      (c = 0 -> h = 0 /\ f = 0) /\
      (c = 1 -> f = 0) /\
      (c = 2 -> h = 0) := by
  have h := cs_arith _ _ _ _ _ _ _ _ hv hd _ _ _ _ _ rfl rfl rfl rfl rfl
  exact cs_exists _ _ _ _ _ _ _ _ hv hd _ (And.intro h.2.1 (And.intro h.2.2.1 (And.intro h.2.2.2.1 h.2.2.2.2.1)))

/-- TK-SCROLL-2: Exact delta conservation (`h + f + deferred + discarded = delta`) with all intermediates in `I_MOB`,
    explicitly covering the extreme boundary `delta = -2^58` and `fmax = 2^40`. -/
theorem tk_scroll_2_exact_conservation
    (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen)
    (hd : inIMob delta) :
    (exists hoff' fscr' c h f defRem disc : Int,
      touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH hoff' fscr' fmax ggen jgen)
          (AVal.int c) (AVal.int h) (AVal.int f) (AVal.int defRem) (AVal.int disc) /\
      h + f + defRem + disc = delta /\
      hoff' = hoff + h /\
      fscr' = fscr + f /\
      inIMob h /\ inIMob f /\ inIMob defRem /\ inIMob disc /\
      inIMob hoff' /\ inIMob fscr') /\
    (touch_kit_kernel_collapse_step
      (mkCollapseAVal 100 40 60 1099511627776 1099511627776 0 0)
      (AVal.int (-288230376151711744)) =
      touch_kit_kernel_make_collapsestep
        (mkCollapseAVal 100 40 60 0 1099511627776 0 0)
        (AVal.int 2) (AVal.int 0) (AVal.int (-1099511627776))
        (AVal.int (-288229276640083968)) (AVal.int 0)) := by
  have h := (cs_arith _ _ _ _ _ _ _ _ hv hd _ _ _ _ _ rfl rfl rfl rfl rfl).2.2.2.2.2.2.2
  refine And.intro (cs_exists _ _ _ _ _ _ _ _ hv hd _ (And.intro h.1 (And.intro rfl (And.intro rfl h.2)))) ?_
  rw [cs_master _ _ _ _ _ _ _ _ (by unfold validCollapseFields inFix61 aFxHalf; omega) (by unfold inIMob; omega)]
  rfl

private theorem collapse_expand_explicit_eq (expH colH hoff fscr fmax ggen jgen : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen) :
    touch_kit_kernel_collapse_expand_explicit (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) =
      mkCollapseAVal expH colH 0 fscr fmax ggen jgen := by
  have hg := hv.2.2.2.2.2.2.2.2.1; have hj := hv.2.2.2.2.2.2.2.2.2; unfold validCollapseFields at hv
  have he := f61 (n := expH) (by omega) (by omega); have hc := f61 (n := colH) (by omega) (by omega)
  have hh := f61 (n := hoff) (by omega) (by omega); have hf := f61 (n := fscr) (by omega) (by omega)
  have hm := f61 (n := fmax) (by omega) (by omega); have h0 := f61 (n := 0) (by omega) (by omega)
  unfold touch_kit_kernel_collapse_expand_explicit
  rw [isBoxed_mkCollapseAVal he hc hh hf hm hg hj, alien_aGuardTy_true, (cs_accessors he hc hh hf hm hg hj).2.2.2.1,
    cs_with_eq he hc hh hf hm hg hj h0 hf]
  dsimp only; rw [isBoxed_mkCollapseAVal he hc h0 hf hm hg hj, alien_aGuardTy_true]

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
    (exists hoff' fscr' c h f defRem disc : Int,
      touch_kit_kernel_collapse_step st (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH hoff' fscr' fmax ggen jgen)
          (AVal.int c) (AVal.int h) (AVal.int f) (AVal.int defRem) (AVal.int disc) /\
      validCollapseFields expH colH hoff' fscr' fmax ggen jgen) /\
    (exists exp' col' hoff' fscr' fmax' : Int,
      touch_kit_kernel_collapse_rebound st (AVal.int newExp) (AVal.int newCol) (AVal.int newMaxFeed) =
        mkCollapseAVal exp' col' hoff' fscr' fmax' (ggen + 1) jgen /\
      validCollapseFields exp' col' hoff' fscr' fmax' (ggen + 1) jgen) /\
    (exists hoff' fscr' : Int,
      touch_kit_kernel_collapse_sync_jump st (AVal.int targetFeed) (aBool expandHdr) =
        mkCollapseAVal expH colH hoff' fscr' fmax ggen (jgen + 1) /\
      validCollapseFields expH colH hoff' fscr' fmax ggen (jgen + 1)) /\
    (touch_kit_kernel_collapse_expand_explicit st =
      mkCollapseAVal expH colH 0 fscr fmax ggen jgen /\
      validCollapseFields expH colH 0 fscr fmax ggen jgen) := by
  have hv0 := hv; have hg0 := hv.2.2.2.2.2.2.2.2.1; have hj0 := hv.2.2.2.2.2.2.2.2.2; unfold validCollapseFields at hv
  have he := f61 (n := expH) (by omega) (by omega); have hc := f61 (n := colH) (by omega) (by omega)
  have hh := f61 (n := hoff) (by omega) (by omega); have hf := f61 (n := fscr) (by omega) (by omega)
  have hm := f61 (n := fmax) (by omega) (by omega); have h0 := f61 (n := 0) (by omega) (by omega)
  have h1 := f61 (n := 1) (by omega) (by omega)
  have hacc := cs_accessors he hc hh hf hm hg0 hj0
  refine And.intro
    (cs_exists _ _ _ _ _ _ _ _ hv0 hd _ (cs_arith _ _ _ _ _ _ _ _ hv0 hd _ _ _ _ _ rfl rfl rfl rfl rfl).1)
    (And.intro ?_ (And.intro ?_ (And.intro (collapse_expand_explicit_eq _ _ _ _ _ _ _ hv0) (by
      unfold validCollapseFields; exact And.intro hv.1 (And.intro hv.2.1 (And.intro hv.2.2.1 (And.intro
        (Int.le_refl 0) (And.intro (by omega) hv.2.2.2.2.2))))))))
  . have hE := clamp_bounds (x := newExp) (lo := 0) (hi := 536870911) (by omega)
    have hC := clamp_bounds (x := newCol) (lo := 0) (hi := touch_proto_ids_am_clamp_i64_typed newExp 0 536870911) hE.1
    have hM := clamp_bounds (x := newMaxFeed) (lo := 0) (hi := 1099511627776) (by omega)
    have hH := clamp_bounds (x := hoff) (lo := 0) (hi := touch_proto_ids_am_clamp_i64_typed newExp 0 536870911 -
      touch_proto_ids_am_clamp_i64_typed newCol 0 (touch_proto_ids_am_clamp_i64_typed newExp 0 536870911)) (by omega)
    have hF := clamp_bounds (x := fscr) (lo := 0) (hi := touch_proto_ids_am_clamp_i64_typed newMaxFeed 0 1099511627776)
      hM.1
    refine Exists.intro (touch_proto_ids_am_clamp_i64_typed newExp 0 536870911) (Exists.intro
      (touch_proto_ids_am_clamp_i64_typed newCol 0 (touch_proto_ids_am_clamp_i64_typed newExp 0 536870911))
      (Exists.intro _ (Exists.intro _ (Exists.intro (touch_proto_ids_am_clamp_i64_typed newMaxFeed 0 1099511627776)
      (And.intro ?_ (And.intro hC.1 (And.intro hC.2 (And.intro hE.2 (And.intro hH.1 (And.intro hH.2 (And.intro hF.1
      (And.intro hF.2 (And.intro hM.2 (And.intro hgg hj0))))))))))))))
    unfold touch_kit_kernel_collapse_rebound
    rw [isBoxed_mkCollapseAVal he hc hh hf hm hg0 hj0, in61 hne, in61 hnc, in61 hnm, alien_aGuardTy_true,
      alien_aGuard_true, alien_aGuard_true, alien_aGuard_true,
      show touch_proto_ids_am_q4_coord_max = AVal.int 536870911 from rfl,
      show touch_kit_kernel_tk_lazy_scroll_max_q4 = AVal.int 1099511627776 by
        unfold touch_kit_kernel_tk_lazy_scroll_max_q4 touch_proto_ids_am_max_lazy_total
          touch_proto_ids_am_lazy_item_h_max; decide,
      aval_clamp_eq hne h0 (f61 (by omega) (by omega))]
    dsimp only
    rw [aval_clamp_eq hnc h0 (f61 (by omega) (by omega)), fxSub_aval (f61 (by omega) (by omega))
      (f61 (by omega) (by omega)) (f61 (by omega) (by omega)), aval_clamp_eq hnm h0 (f61 (by omega) (by omega)),
      hacc.2.2.1, hacc.2.2.2.1, hacc.2.2.2.2.2.1, hacc.2.2.2.2.2.2, aval_clamp_eq hh h0 (f61 (by omega) (by omega)),
      aval_clamp_eq hf h0 (f61 (by omega) (by omega)), fxAdd_aval hg0 h1 hgg]
    simp (disch := first | assumption | exact f61 (by omega) (by omega)) only [mkCollapseAVal,
      isBoxed_make_collapsestate, alien_aGuardTy_true]
  . have hF := clamp_bounds (x := targetFeed) (lo := 0) (hi := fmax) (by omega)
    have hH : inFix61 (if expandHdr then 0 else hoff) := by split <;> assumption
    refine Exists.intro (if expandHdr then 0 else hoff) (Exists.intro
      (touch_proto_ids_am_clamp_i64_typed targetFeed 0 fmax) (And.intro ?_ ?_))
    rotate_left; . unfold validCollapseFields inFix61 aFxHalf at *; split <;> omega
    unfold touch_kit_kernel_collapse_sync_jump
    rw [isBoxed_mkCollapseAVal he hc hh hf hm hg0 hj0, in61 htf, alien_aGuardTy_true, alien_aGuard_true, hacc.1,
      hacc.2.1, hacc.2.2.1, hacc.2.2.2.2.1, hacc.2.2.2.2.2.1, hacc.2.2.2.2.2.2]
    dsimp only
    rw [aTruth_aBool, aval_clamp_eq htf h0 hm, fxAdd_aval hj0 h1 hjg,
      show (if expandHdr = true then AVal.int 0 else AVal.int hoff) = AVal.int (if expandHdr then 0 else hoff) by
        cases expandHdr <;> rfl]
    simp (disch := first | assumption | exact f61 (by omega) (by omega)) only [mkCollapseAVal,
      isBoxed_make_collapsestate, alien_aGuardTy_true]

/-- TK-SCROLL-4: Downward scroll (`delta > 0`) consumes ONLY the header while `hoff < span` (`feed_delta = 0`). -/
theorem tk_scroll_4_downward_header_first
    (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen)
    (hd : inIMob delta) (hpos : 0 < delta) (hrem : hoff < expH - colH) :
    let hStep := if delta <= (expH - colH) - hoff then delta else (expH - colH) - hoff
    touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
      touch_kit_kernel_make_collapsestep
        (mkCollapseAVal expH colH (hoff + hStep) fscr fmax ggen jgen)
        (AVal.int 1) (AVal.int hStep) (AVal.int 0) (AVal.int (delta - hStep)) (AVal.int 0) /\
    0 < hStep /\ hStep <= delta /\ 0 <= delta - hStep := by
  have h0 : Not (delta = 0) := by omega
  have h1 : 0 < expH - colH - hoff := by omega
  simp only [cs_master _ _ _ _ _ _ _ _ hv hd, csC, csH, csF, csDr, csDs, h0, gt_iff_lt, ge_iff_le, hpos, h1, ite_true,
    ite_false, Int.add_zero, true_and]
  split <;> omega

/-- TK-SCROLL-5: Once the header is fully collapsed (`hoff = span`), downward scroll consumes ONLY the feed
    (or discards excess at `fscr = fmax` with `consumer = 0`). -/
theorem tk_scroll_5_downward_feed_after_collapsed
    (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen)
    (hd : inIMob delta) (hpos : 0 < delta) (hcol : hoff = expH - colH) :
    (fscr < fmax ->
      let fStep := if delta <= fmax - fscr then delta else fmax - fscr
      touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH hoff (fscr + fStep) fmax ggen jgen)
          (AVal.int 2) (AVal.int 0) (AVal.int fStep) (AVal.int 0) (AVal.int (delta - fStep)) /\
      0 < fStep /\ fStep <= delta) /\
    (fscr = fmax ->
      touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH hoff fscr fmax ggen jgen)
          (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int delta)) := by
  have h0 : Not (delta = 0) := by omega
  have h1 : Not (0 < expH - colH - hoff) := by omega
  refine And.intro (fun hflt => ?_) (fun hfeq => ?_)
  . simp only [cs_master _ _ _ _ _ _ _ _ hv hd, csC, csH, csF, csDr, csDs, h0, gt_iff_lt, ge_iff_le, hpos, h1,
      show 0 < fmax - fscr by omega, ite_true, ite_false, Int.add_zero, true_and]
    split <;> omega
  . simp only [cs_master _ _ _ _ _ _ _ _ hv hd, csC, csH, csF, csDr, csDs, h0, gt_iff_lt, hpos, h1,
      show Not (0 < fmax - fscr) by omega, ite_true, ite_false, Int.add_zero, Int.sub_zero]

/-- TK-SCROLL-6: Upward scroll (`delta < 0`) mid-feed (`fscr > 0`) NEVER resurfaces the header (`header_delta = 0`). -/
theorem tk_scroll_6_upward_never_resurfaces_mid_feed
    (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen)
    (hd : inIMob delta) (hneg : delta < 0) (hmid : 0 < fscr) :
    let fStep := if delta >= -fscr then delta else -fscr
    touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
      touch_kit_kernel_make_collapsestep
        (mkCollapseAVal expH colH hoff (fscr + fStep) fmax ggen jgen)
        (AVal.int 2) (AVal.int 0) (AVal.int fStep) (AVal.int (delta - fStep)) (AVal.int 0) /\
    fStep < 0 /\ delta <= fStep /\ 0 <= fscr + fStep := by
  have h0 : Not (delta = 0) := by omega
  have h1 : Not (0 < delta) := by omega
  simp only [cs_master _ _ _ _ _ _ _ _ hv hd, csC, csH, csF, csDr, csDs, h0, gt_iff_lt, ge_iff_le, h1, hmid, ite_true,
    ite_false, Int.add_zero, true_and]
  split <;> omega

/-- TK-SCROLL-7: Upward scroll (`delta < 0`) at top of feed (`fscr = 0`) resurfaces ONLY the header
    while `hoff > 0`, and discards excess when already expanded (`hoff = 0`). -/
theorem tk_scroll_7_upward_top_resurfaces_header
    (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen)
    (hd : inIMob delta) (hneg : delta < 0) (htop : fscr = 0) :
    (0 < hoff ->
      let hStep := if delta >= -hoff then delta else -hoff
      touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH (hoff + hStep) 0 fmax ggen jgen)
          (AVal.int 1) (AVal.int hStep) (AVal.int 0) (AVal.int 0) (AVal.int (delta - hStep)) /\
      hStep < 0 /\ delta <= hStep /\ 0 <= hoff + hStep) /\
    (hoff = 0 ->
      touch_kit_kernel_collapse_step (mkCollapseAVal expH colH hoff fscr fmax ggen jgen) (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH 0 0 fmax ggen jgen)
          (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int delta)) := by
  subst htop
  have h0 : Not (delta = 0) := by omega
  have h1 : Not (0 < delta) := by omega
  refine And.intro (fun hhp => ?_) (fun hhz => ?_)
  . simp only [cs_master _ _ _ _ _ _ _ _ hv hd, csC, csH, csF, csDr, csDs, h0, gt_iff_lt, ge_iff_le, h1, hhp,
      Int.lt_irrefl, ite_true, ite_false, Int.add_zero, true_and]
    split <;> omega
  . subst hhz
    simp only [cs_master _ _ _ _ _ _ _ _ hv hd, csC, csH, csF, csDr, csDs, h0, gt_iff_lt, h1, Int.lt_irrefl, ite_false,
      Int.add_zero, Int.sub_zero]

/-- TK-SCROLL-8: Consumed movement sign is monotone (`sign(h + f) in {0, sign(delta)}`, strict when `consumer != 0`),
    and `collapse-expand-explicit` zeroes `header_offset_q4` while preserving `feed_scroll_q4`. -/
theorem tk_scroll_8_sign_monotone_and_expand
    (expH colH hoff fscr fmax ggen jgen delta : Int)
    (hv : validCollapseFields expH colH hoff fscr fmax ggen jgen)
    (hd : inIMob delta) :
    let st := mkCollapseAVal expH colH hoff fscr fmax ggen jgen
    let stTyped := TouchKitKernelCollapsestate.mk expH colH hoff fscr fmax ggen jgen
    (exists hoff' fscr' c h f defRem disc : Int,
      touch_kit_kernel_collapse_step st (AVal.int delta) =
        touch_kit_kernel_make_collapsestep
          (mkCollapseAVal expH colH hoff' fscr' fmax ggen jgen)
          (AVal.int c) (AVal.int h) (AVal.int f) (AVal.int defRem) (AVal.int disc) /\
      (signInt (h + f) = 0 \/ signInt (h + f) = signInt delta) /\
      (Ne c 0 -> signInt (h + f) = signInt delta) /\
      (c = 0 -> h = 0 /\ f = 0)) /\
    touch_kit_kernel_collapse_expand_explicit st =
      mkCollapseAVal expH colH 0 fscr fmax ggen jgen /\
    (touch_kit_kernel_collapse_expand_explicit_typed stTyped).header_offset_q4 = 0 /\
    (touch_kit_kernel_collapse_expand_explicit_typed stTyped).feed_scroll_q4 = fscr := by
  have h := cs_arith _ _ _ _ _ _ _ _ hv hd _ _ _ _ _ rfl rfl rfl rfl rfl
  exact And.intro (cs_exists _ _ _ _ _ _ _ _ hv hd _ (And.intro h.2.2.2.2.2.1 (And.intro h.2.2.2.2.2.2.1 h.2.2.1)))
    (And.intro (collapse_expand_explicit_eq _ _ _ _ _ _ _ hv) (And.intro rfl rfl))

-- ===========================================================================
-- Suite 2: Unified Presentation Stack & Deep-Link Parser (TK-NAV-1..6)
-- ===========================================================================

private theorem present_pop_depth_aval {depth host : Int} (hd : inFix61 depth) (hh : inFix61 host) :
    touch_kit_kernel_present_pop_depth (AVal.int depth) (AVal.int host) =
      AVal.int (touch_kit_kernel_present_pop_depth_typed depth host) := by
  have h0 := f61 (n := 0) (by omega) (by omega); have h7 := f61 (n := 7) (by omega) (by omega)
  have h8 := f61 (n := 8) (by omega) (by omega)
  have hdc := clamp_inFix61 (x := depth) h0 h8 (by omega); have hhc := clamp_inFix61 (x := host) h0 h7 (by omega)
  unfold touch_kit_kernel_present_pop_depth touch_kit_kernel_present_pop_depth_typed
  rw [in61 hd, in61 hh, alien_aGuard_true, alien_aGuard_true,
    show touch_proto_ids_am_max_present_depth = AVal.int 8 from rfl, fxSub_aval h8 (f61 (by omega) (by omega)) h7,
    show (8 : Int) - 1 = 7 from rfl, aval_clamp_eq hd h0 h8, aval_clamp_eq hh h0 h7]
  simp only [touch_proto_ids_am_max_present_depth_typed, show aFxSubInt 8 1 = 7 from rfl, fxLe_aval hdc hhc,
    aTruth_aBool, fxW hdc, fxW hhc]
  split <;> rename_i h <;> simp only [decide_eq_true_eq] at h <;>
    simp only [h, dite_true, dite_false, reduceDIte, ret61 hdc, ret61 hhc]

/-- TK-NAV-1: `present-pop-depth` stays in `[0, 8]` and `present-can-push?` implies `0 <= depth < 8`. -/
theorem tk_nav_1_depth_bounded (depth host topKind newKind : Int) (hasDup : Bool)
    (hd : inFix61 depth) (hh : inFix61 host) (ht : inFix61 topKind) (hn : inFix61 newKind) :
    0 <= touch_kit_kernel_present_pop_depth_typed depth host /\
    touch_kit_kernel_present_pop_depth_typed depth host <= 8 /\
    touch_kit_kernel_present_pop_depth (AVal.int depth) (AVal.int host) =
      AVal.int (touch_kit_kernel_present_pop_depth_typed depth host) /\
    (touch_kit_kernel_present_can_push_p_typed depth topKind newKind hasDup = true ->
      0 <= depth /\ depth < 8) := by
  have hdb := clamp_bounds (x := depth) (lo := 0) (hi := 8) (by omega)
  have hhb := clamp_bounds (x := host) (lo := 0) (hi := 7) (by omega)
  refine And.intro ?_ (And.intro ?_ (And.intro (present_pop_depth_aval hd hh) fun hpush => ?_))
  rotate_right
  . simp only [touch_kit_kernel_present_can_push_p_typed, touch_proto_ids_am_max_present_depth_typed, fxW hd,
      show aFxWrap 0 = 0 from rfl, show aFxWrap 8 = 8 from rfl] at hpush
    split at hpush <;> (try split at hpush) <;> first | omega | contradiction
  all_goals simp only [touch_kit_kernel_present_pop_depth_typed, touch_proto_ids_am_max_present_depth_typed,
    show aFxSubInt 8 1 = 7 from rfl]; split <;> omega

/-- TK-NAV-2: `present-id-valid?` accepts a fixnum iff `1 <= sid <= 4294967295`. -/
theorem tk_nav_2_screen_id_u32_valid (sid : Int) (hs : inFix61 sid) :
    (touch_kit_kernel_present_id_valid_p_typed sid = true <-> 1 <= sid /\ sid <= 4294967295) /\
    touch_kit_kernel_present_id_valid_p (AVal.int sid) =
      aBool (touch_kit_kernel_present_id_valid_p_typed sid) := by
  refine And.intro (by simp only [touch_kit_kernel_present_id_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq,
    fxW hs, show aFxWrap 1 = 1 from rfl, show aFxWrap 4294967295 = 4294967295 from rfl, ge_iff_le]) ?_
  unfold touch_kit_kernel_present_id_valid_p touch_kit_kernel_present_id_valid_p_typed
  rw [in61 hs, alien_aGuard_true, fxGe_aval hs (f61 (by omega) (by omega)),
    fxLe_aval hs (f61 (by omega) (by omega)), aTruth_aBool, fxW hs, show aFxWrap 1 = 1 from rfl,
    show aFxWrap 4294967295 = 4294967295 from rfl]
  by_cases hge : sid >= 1 <;> simp [hge]

/-- TK-NAV-3: `present-can-push?` rejects duplicates AND rejects pushing any presentation above
    `AM_PRES_SHEET` (2) or `AM_PRES_ALERT` (3), with exact iff characterization and `AVal` bridge. -/
theorem tk_nav_3_no_dup_and_z_order_safe (depth topKind newKind : Int) (hasDup : Bool)
    (hd : inFix61 depth) (ht : inFix61 topKind) (hn : inFix61 newKind) :
    touch_kit_kernel_present_can_push_p_typed depth topKind newKind true = false /\
    (Ne depth 0 -> topKind = touch_proto_ids_am_pres_sheet_typed ->
      touch_kit_kernel_present_can_push_p_typed depth topKind newKind hasDup = false) /\
    (Ne depth 0 -> topKind = touch_proto_ids_am_pres_alert_typed ->
      touch_kit_kernel_present_can_push_p_typed depth topKind newKind hasDup = false) /\
    (touch_kit_kernel_present_can_push_p_typed depth topKind newKind hasDup = true <->
      0 <= depth /\ depth < 8 /\ hasDup = false /\
      (newKind = 1 \/ newKind = 2 \/ newKind = 3) /\
      (depth = 0 \/ topKind = 1)) /\
    touch_kit_kernel_present_can_push_p (AVal.int depth) (AVal.int topKind) (AVal.int newKind) (aBool hasDup) =
      aBool (touch_kit_kernel_present_can_push_p_typed depth topKind newKind hasDup) := by
  have hiff : forall b : Bool, touch_kit_kernel_present_can_push_p_typed depth topKind newKind b = true <->
      0 <= depth /\ depth < 8 /\ b = false /\ (newKind = 1 \/ newKind = 2 \/ newKind = 3) /\
      (depth = 0 \/ topKind = 1) := by
    intro b
    simp only [touch_kit_kernel_present_can_push_p_typed, touch_proto_ids_am_max_present_depth_typed,
      touch_proto_ids_am_pres_nav_typed, touch_proto_ids_am_pres_sheet_typed, touch_proto_ids_am_pres_alert_typed,
      fxW hd, fxW ht, fxW hn, show aFxWrap 0 = 0 from rfl, show aFxWrap 1 = 1 from rfl,
      show aFxWrap 2 = 2 from rfl, show aFxWrap 3 = 3 from rfl, show aFxWrap 8 = 8 from rfl]
    by_cases h0 : depth >= 0 <;> by_cases h8 : depth < 8 <;> cases b <;> by_cases hn1 : newKind = 1 <;>
      by_cases hn2 : newKind = 2 <;> by_cases hn3 : newKind = 3 <;> by_cases hdz : depth = 0 <;>
      simp [h0, h8, hn1, hn2, hn3, hdz] <;> omega
  refine And.intro ?_ (And.intro (fun hne hsh => ?_) (And.intro (fun hne hal => ?_) (And.intro (hiff hasDup) ?_)))
  rotate_right
  . unfold touch_kit_kernel_present_can_push_p touch_kit_kernel_present_can_push_p_typed
    rw [in61 hd, in61 ht, in61 hn, alien_aGuard_true, alien_aGuard_true, alien_aGuard_true,
      show touch_proto_ids_am_max_present_depth = AVal.int 8 from rfl,
      show touch_proto_ids_am_pres_nav = AVal.int 1 from rfl, show touch_proto_ids_am_pres_sheet = AVal.int 2 from rfl,
      show touch_proto_ids_am_pres_alert = AVal.int 3 from rfl, fxGe_aval hd (f61 (by omega) (by omega)),
      fxLt_aval hd (f61 (by omega) (by omega)), fxEq_aval hn (f61 (by omega) (by omega)),
      fxEq_aval hn (f61 (by omega) (by omega)), fxEq_aval hn (f61 (by omega) (by omega)),
      fxEq_aval hd (f61 (by omega) (by omega)), fxEq_aval ht (f61 (by omega) (by omega))]
    simp only [touch_proto_ids_am_max_present_depth_typed, touch_proto_ids_am_pres_nav_typed,
      touch_proto_ids_am_pres_sheet_typed, touch_proto_ids_am_pres_alert_typed, fxW hd, fxW ht, fxW hn,
      show aFxWrap 0 = 0 from rfl, show aFxWrap 1 = 1 from rfl, show aFxWrap 2 = 2 from rfl,
      show aFxWrap 3 = 3 from rfl, show aFxWrap 8 = 8 from rfl, aNot, aTruth_aBool]
    by_cases hge : depth >= 0 <;> by_cases hlt : depth < 8 <;> cases hasDup <;> by_cases hn1 : newKind = 1 <;>
      by_cases hn2 : newKind = 2 <;> by_cases hn3 : newKind = 3 <;> by_cases hdz : depth = 0 <;>
      simp [hge, hlt, hn1, hn2, hn3, hdz]
  . cases h : touch_kit_kernel_present_can_push_p_typed depth topKind newKind true; rfl
    have := (hiff true).1 h; simp at this
  all_goals cases h : touch_kit_kernel_present_can_push_p_typed depth topKind newKind hasDup; rfl
  all_goals have := (hiff hasDup).1 h; simp only [touch_proto_ids_am_pres_sheet_typed,
    touch_proto_ids_am_pres_alert_typed] at *; omega

/-- TK-NAV-4: `present-pop-depth` converges to `min(clamp(depth, 0, 8), clamp(host, 0, 7))`. -/
theorem tk_nav_4_pop_event_converges (depth host : Int)
    (hd : inFix61 depth) (hh : inFix61 host) :
    touch_kit_kernel_present_pop_depth_typed depth host =
      min (touch_proto_ids_am_clamp_i64_typed depth 0 8)
          (touch_proto_ids_am_clamp_i64_typed host 0 7) /\
    touch_kit_kernel_present_pop_depth (AVal.int depth) (AVal.int host) =
      AVal.int (touch_kit_kernel_present_pop_depth_typed depth host) := by
  refine And.intro ?_ (present_pop_depth_aval hd hh)
  have hdc := clamp_inFix61 (x := depth) (f61 (n := 0) (by omega) (by omega)) (f61 (n := 8) (by omega) (by omega))
    (by omega)
  have hhc := clamp_inFix61 (x := host) (f61 (n := 0) (by omega) (by omega)) (f61 (n := 7) (by omega) (by omega))
    (by omega)
  simp only [touch_kit_kernel_present_pop_depth_typed, touch_proto_ids_am_max_present_depth_typed,
    show aFxSubInt 8 1 = 7 from rfl, fxW hdc, fxW hhc]
  split <;> omega

/-- TK-NAV-5: `present-pop-to-root-depth` always returns `0`. -/
theorem tk_nav_5_pop_to_root_depth_zero (depth : Int) (hd : inFix61 depth) :
    touch_kit_kernel_present_pop_to_root_depth_typed depth = 0 /\
    touch_kit_kernel_present_pop_to_root_depth (AVal.int depth) = AVal.int 0 := by
  refine And.intro (by simp) ?_
  unfold touch_kit_kernel_present_pop_to_root_depth
  rw [in61 hd, alien_aGuard_true, fxGe_aval hd (f61 (by omega) (by omega)), aTruth_aBool]
  simp [ret61 (f61 (n := 0) (by omega) (by omega))]

private theorem dl_fin (r : Int) (h : r = -1 \/ (1 <= r /\ r <= 288230376151711743)) :
    exists r' : Int, aRet61 (AVal.int r) = AVal.int r' /\ (r' = -1 \/ (1 <= r' /\ r' <= 288230376151711743)) /\
      inIMob r' :=
  Exists.intro r (And.intro (ret61 (f61 (by omega) (by omega))) (And.intro h (by unfold inIMob; omega)))

private theorem dl_byte (s : List UInt8) (i : Int) (hi0 : 0 <= i) (hi : i < Int.ofNat s.length) (h61 : inFix61 i) :
    exists b : Int, 0 <= b /\ b <= 255 /\ aCharCodeAt (AVal.str s) (AVal.int i) = AVal.int b := by
  have hilt : i.toNat < s.length := by rw [Int.ofNat_eq_natCast] at hi; omega
  have := UInt8.toNat_lt (s[i.toNat]'hilt)
  refine Exists.intro (Int.ofNat (s[i.toNat]'hilt).toNat) (And.intro (by rw [Int.ofNat_eq_natCast]; omega)
    (And.intro (by rw [Int.ofNat_eq_natCast]; omega) ?_))
  simp only [aCharCodeAt, alien_isFix_of_bounds h61, Bool.not_true,
    Bool.false_eq_true, reduceIte, show Not (i < 0) by omega, List.getElem?_eq_getElem hilt]

private theorem dl_parse_loop_safe (s : List UInt8) :
    forall (fuel : Nat) (i acc : Int),
      0 <= i -> i <= Int.ofNat s.length -> Int.ofNat s.length <= 18 ->
      0 <= acc -> acc <= 288230376151711743 ->
      (Int.ofNat s.length - i).toNat < fuel ->
      exists r : Int,
        touch_kit_kernel_dl_parse_loop fuel (AVal.str s) (AVal.int i)
          (AVal.int (Int.ofNat s.length)) (AVal.int acc) = AVal.int r /\
        (r = -1 \/ (1 <= r /\ r <= 288230376151711743)) /\
        inIMob r := by
  intro fuel; induction fuel with
  | zero => intro i acc _ _ _ _ _ hlt; omega
  | succ fuel ih =>
  intro i acc hi0 hin hn18 hacc0 haccMax hlt
  have hi61 : inFix61 i := f61 (by omega) (by omega)
  have hn61 : inFix61 (Int.ofNat s.length) := f61 (by omega) (by omega)
  have ha61 : inFix61 acc := f61 (by omega) (by omega)
  unfold touch_kit_kernel_dl_parse_loop
  rw [show aIsStr (AVal.str s) = true from rfl, in61 hi61, in61 hn61, in61 ha61, alien_aGuardTy_true,
    alien_aGuard_true, alien_aGuard_true, alien_aGuard_true, fxGe_aval hi61 hn61, aTruth_aBool]
  split
  . rw [fxGt_aval ha61 (f61 (by omega) (by omega)), aTruth_aBool]
    split <;> rename_i h <;> simp only [decide_eq_true_eq] at h <;> exact dl_fin _ (by omega)
  rename_i hdone; simp only [decide_eq_true_eq] at hdone
  cases dl_byte s i hi0 (by omega) hi61; rename_i b hb
  have hb61 : inFix61 b := f61 (by omega) (by omega)
  simp only [hb.2.2, fxLt_aval hb61 (f61 (n := 48) (by omega) (by omega)), aTruth_aBool,
    fxGt_aval hb61 (f61 (n := 57) (by omega) (by omega)), alien_aBool_or_ite]
  split; . exact dl_fin _ (Or.inl rfl)
  rename_i hlo; simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hlo
  have hd61 : inFix61 (b - 48) := f61 (by omega) (by omega)
  have hsub61 : inFix61 (288230376151711743 - (b - 48)) := f61 (by omega) (by omega)
  have hm10 := Int.mul_fdiv_add_fmod (288230376151711743 - (b - 48)) 10
  have hrm := Int.fmod_nonneg_of_pos (288230376151711743 - (b - 48)) (show (0 : Int) < 10 by omega)
  have hrl := Int.fmod_lt_of_pos (288230376151711743 - (b - 48)) (show (0 : Int) < 10 by omega)
  have hlim61 : inFix61 (Int.fdiv (288230376151711743 - (b - 48)) 10) := f61 (by omega) (by omega)
  rw [fxSub_aval hb61 (f61 (by omega) (by omega)) hd61, show touch_proto_ids_am_i_mob_max =
    AVal.int 288230376151711743 from rfl, fxSub_aval (f61 (by omega) (by omega)) hd61 hsub61,
    fxDiv_aval hsub61 (f61 (by omega) (by omega)) (by omega) hlim61, fxGt_aval ha61 hlim61, aTruth_aBool]
  split; . exact dl_fin _ (Or.inl rfl)
  rename_i hovf; simp only [decide_eq_true_eq] at hovf
  have hmul61 : inFix61 (acc * 10) := f61 (by omega) (by omega)
  rw [fxAdd_aval hi61 (f61 (by omega) (by omega)) (f61 (by omega) (by omega)),
    fxMul_aval ha61 (f61 (by omega) (by omega)) hmul61, fxAdd_aval hmul61 hd61 (f61 (by omega) (by omega))]
  cases ih (i + 1) (acc * 10 + (b - 48)) (by omega) (by omega) hn18 (by omega) (by omega) (by omega)
  rename_i r hr; rw [hr.1]; exact dl_fin r hr.2.1

/-- TK-NAV-6: `deep-link-parse-pos-id` and `dl-parse-loop` return `-1` or an integer in `[1, 2^58 - 1]`
    with zero `I_MOB` / fix61 overflow on every input byte string, and strictly reject empty, overlong
    (`> 18` bytes), and leading-zero (`'0'` = byte 48) inputs with `-1`. -/
theorem tk_nav_6_deep_link_pos_id_no_overflow (s : List UInt8) (fuel : Nat)
    (hslen : inFix61 (Int.ofNat s.length)) (hfuel : 19 <= fuel) :
    (exists r : Int,
      touch_kit_kernel_deep_link_parse_pos_id fuel (AVal.str s) = AVal.int r /\
      (r = -1 \/ (1 <= r /\ r <= 288230376151711743)) /\
      inIMob r) /\
    (forall i acc : Int, 0 <= i -> i <= Int.ofNat s.length -> Int.ofNat s.length <= 18 ->
      0 <= acc -> acc <= 288230376151711743 ->
      exists r : Int,
        touch_kit_kernel_dl_parse_loop fuel (AVal.str s) (AVal.int i) (AVal.int (Int.ofNat s.length)) (AVal.int acc) =
          AVal.int r /\
        (r = -1 \/ (1 <= r /\ r <= 288230376151711743)) /\
        inIMob r) /\
    (s.length = 0 \/ s.length > 18 \/ s.head? = some (48 : UInt8) ->
      touch_kit_kernel_deep_link_parse_pos_id fuel (AVal.str s) = AVal.int (-1)) := by
  have hl : Int.ofNat s.length = (s.length : Int) := rfl
  have e1 := fxLt_aval hslen (f61 (n := 1) (by omega) (by omega))
  have e2 := fxGt_aval hslen (f61 (n := 18) (by omega) (by omega))
  refine And.intro ?_ (And.intro (fun i acc hi0 hin hn18 hacc0 haccMax =>
    dl_parse_loop_safe s fuel i acc hi0 hin hn18 hacc0 haccMax (by omega)) ?_)
  . unfold touch_kit_kernel_deep_link_parse_pos_id
    rw [show aIsStr (AVal.str s) = true from rfl, alien_aGuardTy_true]
    rcases (show Int.ofNat s.length < 1 \/ Int.ofNat s.length > 18 \/
      (1 <= Int.ofNat s.length /\ Int.ofNat s.length <= 18) by omega) with h | h | h
    . simp only [aLen, e1, aTruth_aBool, decide_eq_true h, reduceIte]; exact dl_fin _ (Or.inl rfl)
    . simp only [aLen, e1, e2, aTruth_aBool, decide_eq_false (show Not (Int.ofNat s.length < 1) by omega),
        decide_eq_true h, Bool.false_eq_true, reduceIte]; exact dl_fin _ (Or.inl rfl)
    cases dl_byte s 0 (by omega) (by omega) (f61 (by omega) (by omega)); rename_i b0 hb
    simp only [aLen, e1, e2, hb.2.2,
      fxEq_aval (f61 (n := b0) (by omega) (by omega)) (f61 (n := 48) (by omega) (by omega)),
      aTruth_aBool, decide_eq_false (show Not (Int.ofNat s.length < 1) by omega),
      decide_eq_false (show Not (Int.ofNat s.length > 18) by omega), Bool.false_eq_true, reduceIte]
    split; . exact dl_fin _ (Or.inl rfl)
    cases dl_parse_loop_safe s fuel 0 0 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    rename_i r hr; rw [hr.1]; exact dl_fin r hr.2.1
  . intro hrej
    have hret : aRet61 (AVal.int (-1)) = AVal.int (-1) := ret61 (f61 (n := -1) (by omega) (by omega))
    unfold touch_kit_kernel_deep_link_parse_pos_id
    rw [show aIsStr (AVal.str s) = true from rfl, alien_aGuardTy_true]
    rcases hrej with h0 | h18 | hz
    . have hlt : Int.ofNat s.length < 1 := by omega
      simp only [aLen, e1, aTruth_aBool, decide_eq_true hlt, reduceIte, hret]
    . have hgt : Int.ofNat s.length > 18 := by omega
      simp only [aLen, e1, e2, aTruth_aBool, decide_eq_false (show Not (Int.ofNat s.length < 1) by omega),
        decide_eq_true hgt, Bool.false_eq_true, reduceIte, hret]
    . cases s with
      | nil => simp at hz
      | cons b tl =>
        simp only [List.head?_cons, Option.some.injEq] at hz
        subst hz
        have hn1 : Not (Int.ofNat ((48 : UInt8) :: tl).length < 1) := by
          simp only [List.length_cons, Int.ofNat_eq_natCast]; omega
        rcases (show Int.ofNat ((48 : UInt8) :: tl).length > 18 \/
          Int.ofNat ((48 : UInt8) :: tl).length <= 18 by omega) with hgt | hle
        . simp only [aLen, e1, e2, aTruth_aBool, decide_eq_false hn1,
            decide_eq_true hgt, Bool.false_eq_true, reduceIte, hret]
        . have hchar : aCharCodeAt (AVal.str ((48 : UInt8) :: tl)) (AVal.int 0) = AVal.int 48 := by
            simp only [aCharCodeAt, alien_isFix_of_bounds (f61 (n := 0) (by omega) (by omega)),
              Bool.not_true, Bool.false_eq_true, reduceIte, show Not ((0 : Int) < 0) by omega,
              Int.toNat_zero, List.getElem?_cons_zero]; rfl
          simp only [aLen, e1, e2, hchar,
            fxEq_aval (f61 (n := 48) (by omega) (by omega)) (f61 (n := 48) (by omega) (by omega)),
            aTruth_aBool, decide_eq_false hn1,
            decide_eq_false (show Not (Int.ofNat ((48 : UInt8) :: tl).length > 18) by omega),
            decide_true, Bool.false_eq_true, reduceIte, hret]

-- ===========================================================================
-- Suite 3: Cooperative Capability Guard (TK-CAP-1..3)
-- ===========================================================================

private theorem kit_cap_aval {am kit ram rkit : Int}
    (ham : inFix61 am) (hkit : inFix61 kit) (hram : inFix61 ram) (hrkit : inFix61 rkit) :
    touch_kit_kernel_kit_cap_allowed_p (AVal.int am) (AVal.int kit) (AVal.int ram) (AVal.int rkit) =
      aBool (touch_kit_kernel_kit_cap_allowed_p_typed am kit ram rkit) := by
  have ha1 : inFix61 (aFxAndInt am ram) := alien_fxWrap_bounds _
  have ha2 : inFix61 (aFxAndInt kit rkit) := alien_fxWrap_bounds _
  unfold touch_kit_kernel_kit_cap_allowed_p touch_kit_kernel_kit_cap_allowed_p_typed
  rw [in61 ham, in61 hkit, in61 hram, in61 hrkit, alien_aGuard_true, alien_aGuard_true, alien_aGuard_true,
    alien_aGuard_true, fxAnd_aval ham hram, fxAnd_aval hkit hrkit, fxEq_aval ha1 hram, fxEq_aval ha2 hrkit,
    aTruth_aBool, fxW ha1, fxW hram, fxW ha2, fxW hrkit]
  by_cases h1 : aFxAndInt am ram = ram <;> simp only [h1, decide_true, decide_false, Bool.false_eq_true, reduceIte,
    Bool.true_and, Bool.false_and, aBool]

/-- TK-CAP-1: Zero AM mask denies any non-zero `req_am`, and zero kit mask denies any non-zero `req_kit`. -/
theorem tk_cap_1_zero_denies_required (am kit ram rkit : Int)
    (ham : 0 <= am /\ am < aFxHalf) (hkit : 0 <= kit /\ kit < aFxHalf)
    (hram : 0 <= ram /\ ram < aFxHalf) (hrkit : 0 <= rkit /\ rkit < aFxHalf) :
    (Ne ram 0 -> touch_kit_kernel_kit_cap_allowed_p_typed 0 kit ram rkit = false) /\
    (Ne rkit 0 -> touch_kit_kernel_kit_cap_allowed_p_typed am 0 ram rkit = false) /\
    touch_kit_kernel_kit_cap_allowed_p (AVal.int am) (AVal.int kit) (AVal.int ram) (AVal.int rkit) =
      aBool (touch_kit_kernel_kit_cap_allowed_p_typed am kit ram rkit) := by
  unfold aFxHalf at ham hkit hram hrkit
  have h0 : forall x : Int, aFxAndInt 0 x = 0 := fun x => by
    unfold aFxAndInt; rw [show Int.emod 0 aFxModVal = 0 from rfl, Int.toNat_zero, Nat.zero_and]; rfl
  refine And.intro (fun hne => ?_) (And.intro (fun hne => ?_) (kit_cap_aval (f61 (by omega)
    (by omega)) (f61 (by omega) (by omega)) (f61 (by omega) (by omega))
    (f61 (by omega) (by omega))))
  all_goals simp only [touch_kit_kernel_kit_cap_allowed_p_typed, h0, show aFxWrap 0 = 0 from rfl,
    fxW (f61 (n := ram) (by omega) (by omega)),
    fxW (f61 (n := rkit) (by omega) (by omega))]; simp [Ne.symm hne]

/-- TK-CAP-2: On non-negative fixnums, `kit-cap-allowed?` holds iff both required masks are exact bitwise subsets. -/
theorem tk_cap_2_exact_subset (am kit ram rkit : Nat)
    (ham : am < 1152921504606846976) (hkit : kit < 1152921504606846976)
    (hram : ram < 1152921504606846976) (hrkit : rkit < 1152921504606846976) :
    (touch_kit_kernel_kit_cap_allowed_p_typed (am : Int) (kit : Int) (ram : Int) (rkit : Int) = true <->
      (am &&& ram) = ram /\ (kit &&& rkit) = rkit) /\
    touch_kit_kernel_kit_cap_allowed_p (AVal.int (am : Int)) (AVal.int (kit : Int))
      (AVal.int (ram : Int)) (AVal.int (rkit : Int)) =
      aBool (touch_kit_kernel_kit_cap_allowed_p_typed (am : Int) (kit : Int) (ram : Int) (rkit : Int)) := by
  refine And.intro ?_ (kit_cap_aval (f61 (by omega) (by omega)) (f61 (by omega) (by omega))
    (f61 (by omega) (by omega)) (f61 (by omega) (by omega)))
  simp only [touch_kit_kernel_kit_cap_allowed_p_typed, fxAndInt_nat ham hram, fxAndInt_nat hkit hrkit,
    fxWn (Nat.lt_of_le_of_lt Nat.and_le_left ham), fxWn hram, fxWn (Nat.lt_of_le_of_lt Nat.and_le_left hkit),
    fxWn hrkit,
    Bool.and_eq_true, decide_eq_true_eq, Int.ofNat_inj]

/-- TK-CAP-3: Attenuating capability masks via bitwise `&&&` is monotone (never turns denied into allowed). -/
theorem tk_cap_3_attenuation_monotone (am kit maskAm maskKit ram rkit : Nat)
    (ham : am < 1152921504606846976) (hkit : kit < 1152921504606846976)
    (hma : maskAm < 1152921504606846976) (hmk : maskKit < 1152921504606846976)
    (hram : ram < 1152921504606846976) (hrkit : rkit < 1152921504606846976) :
    (touch_kit_kernel_kit_cap_allowed_p_typed
      ((am &&& maskAm : Nat) : Int) ((kit &&& maskKit : Nat) : Int) (ram : Int) (rkit : Int) = true ->
      touch_kit_kernel_kit_cap_allowed_p_typed (am : Int) (kit : Int) (ram : Int) (rkit : Int) = true) /\
    (touch_kit_kernel_kit_cap_allowed_p_typed (am : Int) (kit : Int) (ram : Int) (rkit : Int) = false ->
      touch_kit_kernel_kit_cap_allowed_p_typed
        ((am &&& maskAm : Nat) : Int) ((kit &&& maskKit : Nat) : Int) (ram : Int) (rkit : Int) = false) := by
  have hsub : forall a m r : Nat, ((a &&& m) &&& r) = r -> (a &&& r) = r := fun a m r h => by
    apply Nat.eq_of_testBit_eq; intro i
    have hi : ((a &&& m) &&& r).testBit i = r.testBit i := congrArg (fun x => x.testBit i) h
    simp only [Nat.testBit_and] at hi |-
    cases ha : a.testBit i <;> cases hm : m.testBit i <;> cases hr : r.testBit i <;> simp_all
  have hfwd : touch_kit_kernel_kit_cap_allowed_p_typed ((am &&& maskAm : Nat) : Int) ((kit &&& maskKit : Nat) : Int)
      (ram : Int) (rkit : Int) = true ->
      touch_kit_kernel_kit_cap_allowed_p_typed (am : Int) (kit : Int) (ram : Int) (rkit : Int) = true := fun h => by
    rw [(tk_cap_2_exact_subset _ _ ram rkit (Nat.lt_of_le_of_lt Nat.and_le_left ham)
      (Nat.lt_of_le_of_lt Nat.and_le_left hkit) hram hrkit).1] at h
    rw [(tk_cap_2_exact_subset am kit ram rkit ham hkit hram hrkit).1]
    exact And.intro (hsub am maskAm ram h.1) (hsub kit maskKit rkit h.2)
  refine And.intro hfwd fun hf => ?_
  cases h : touch_kit_kernel_kit_cap_allowed_p_typed ((am &&& maskAm : Nat) : Int) ((kit &&& maskKit : Nat) : Int)
    (ram : Int) (rkit : Int); rfl; rw [hfwd h] at hf; contradiction
-- ===========================================================================
-- Suite 4: Slider Quantization, WCAG Contrast, Grid & Pagination (TK-CTRL-1..5)
-- ===========================================================================

private theorem sl_facts (val lo hi step : Int) (hlh : lo <= hi) (hs1 : 1 <= step) :
    lo <= touch_proto_ids_am_clamp_i64_typed val lo hi /\ touch_proto_ids_am_clamp_i64_typed val lo hi <= hi /\
    0 <= Int.fdiv (hi - lo) step /\ Int.fdiv (hi - lo) step * step <= hi - lo /\
    hi - lo < Int.fdiv (hi - lo) step * step + step /\ Int.fdiv (hi - lo) step <= hi - lo /\
    0 <= Int.fmod (touch_proto_ids_am_clamp_i64_typed val lo hi - lo) step /\
    Int.fmod (touch_proto_ids_am_clamp_i64_typed val lo hi - lo) step < step := by
  have hc := clamp_bounds (x := val) hlh
  have hq0 := Int.fdiv_nonneg (a := hi - lo) (b := step) (by omega) (by omega)
  have hd := Int.mul_fdiv_add_fmod (hi - lo) step
  have hr0 := Int.fmod_nonneg_of_pos (hi - lo) (show 0 < step by omega)
  have hr1 := Int.fmod_lt_of_pos (hi - lo) (show 0 < step by omega)
  have hm := Int.mul_le_mul_of_nonneg_left (show 1 <= step by omega) hq0
  have := Int.mul_comm (Int.fdiv (hi - lo) step) step
  exact And.intro hc.1 (And.intro hc.2 (And.intro hq0 (And.intro (by omega) (And.intro (by omega) (And.intro
    (by omega) (And.intro (Int.fmod_nonneg_of_pos _ (by omega)) (Int.fmod_lt_of_pos _ (by omega))))))))

private theorem slider_snap_clean (val lo hi step : Int)
    (hlo : -536870911 <= lo) (hlh : lo <= hi) (hhi : hi <= 536870911)
    (hs1 : 1 <= step) (hsm : step <= 536870911) :
    let cl := touch_proto_ids_am_clamp_i64_typed val lo hi
    let lastTick := lo + Int.fdiv (hi - lo) step * step
    touch_kit_kernel_slider_snap_q4_typed val lo hi step =
      if cl <= lastTick then
        let rem := Int.fmod (cl - lo) step
        let base := cl - rem
        if rem * 2 >= step then base + step else base
      else if cl - lastTick >= hi - cl then hi else lastTick := by
  have hf := sl_facts val lo hi step hlh hs1
  simp only [touch_kit_kernel_slider_snap_q4_typed, touch_proto_ids_am_q4_coord_max_typed,
    show aFxSubInt 0 536870911 = -536870911 from rfl]
  rw [dite_eq_right (by simp only [fxW (f61 (n := lo) (by omega) (by omega)), fxW (f61 (n := hi) (by omega) (by omega)),
    fxW (f61 (n := step) (by omega) (by omega)), show aFxWrap 536870911 = 536870911 from rfl,
    show aFxWrap (-536870911) = -536870911 from rfl, show aFxWrap 1 = 1 from rfl]; simp; omega)]
  simp (disch := first | exact f61 (by omega) (by omega) | omega) only [fxSubInt_eq, fxDivInt_eq, fxMulInt_eq,
    fxAddInt_eq, fxModInt_eq, fxW, dite_eq_ite]

private theorem slider_snap_aval (val lo hi step : Int)
    (hval : inFix61 val)
    (hlo : -536870911 <= lo) (hlh : lo <= hi) (hhi : hi <= 536870911)
    (hs1 : 1 <= step) (hsm : step <= 536870911) :
    touch_kit_kernel_slider_snap_q4 (AVal.int val) (AVal.int lo) (AVal.int hi) (AVal.int step) =
      AVal.int (touch_kit_kernel_slider_snap_q4_typed val lo hi step) := by
  have hf := sl_facts val lo hi step hlh hs1
  rw [slider_snap_clean val lo hi step hlo hlh hhi hs1 hsm]
  unfold touch_kit_kernel_slider_snap_q4
  rw [in61 hval, in61 (f61 (n := lo) (by omega) (by omega)), in61 (f61 (n := hi) (by omega) (by omega)),
    in61 (f61 (n := step) (by omega) (by omega)), alien_aGuard_true, alien_aGuard_true, alien_aGuard_true,
    alien_aGuard_true, show touch_proto_ids_am_q4_coord_max = AVal.int 536870911 from rfl]
  simp (disch := first | exact f61 (by omega) (by omega) | omega) only [fxSub_aval, fxDiv_aval, fxMul_aval,
    fxAdd_aval, fxMod_aval, fxLt_aval, fxGt_aval, fxLe_aval, fxGe_aval, aval_clamp_eq, aTruth_aBool,
    alien_aBool_or_ite, Int.zero_sub]
  rw [ite_eq_right (by simp; omega)]
  repeat' split
  all_goals first | exact ret61 (f61 (by omega) (by omega)) | (simp only [decide_eq_true_eq] at *; omega)

private theorem mul_step_cmp (k q step : Int) (hs : 0 < step) : (k = q /\ k * step = q * step) \/
    (k + 1 <= q /\ k * step + step <= q * step) \/ (q + 1 <= k /\ q * step + step <= k * step) := by
  have m := fun a b : Int => fun h : a + 1 <= b => by
    have := Int.mul_le_mul_of_nonneg_right h (Int.le_of_lt hs); rw [Int.add_mul, Int.one_mul] at this; exact this
  by_cases h : k = q; . exact Or.inl (And.intro h (by rw [h]))
  by_cases h2 : k < q; . exact Or.inr (Or.inl (And.intro h2 (m k q h2)))
  exact Or.inr (Or.inr (And.intro (by omega) (m q k (by omega))))

private theorem slider_snap_opt_core (val lo hi step : Int)
    (hlo : -536870911 <= lo) (hlh : lo <= hi) (hhi : hi <= 536870911)
    (hs1 : 1 <= step) (hsm : step <= 536870911) :
    let cl := touch_proto_ids_am_clamp_i64_typed val lo hi
    let s := touch_kit_kernel_slider_snap_q4_typed val lo hi step
    lo <= s /\ s <= hi /\
    sliderPermittedTick lo hi step s /\
    (forall t : Int, sliderPermittedTick lo hi step t ->
      Int.natAbs (s - cl) <= Int.natAbs (t - cl) /\
      (Int.natAbs (s - cl) = Int.natAbs (t - cl) -> t <= s)) := by
  have hf := sl_facts val lo hi step hlh hs1
  dsimp only; rw [slider_snap_clean val lo hi step hlo hlh hhi hs1 hsm]; dsimp only
  generalize hcl : touch_proto_ids_am_clamp_i64_typed val lo hi = cl at *
  generalize hqm : Int.fdiv (hi - lo) step = qm at *
  have hd := Int.mul_fdiv_add_fmod (cl - lo) step
  have hc1 := Int.mul_comm step (Int.fdiv (cl - lo) step)
  have hq00 := Int.fdiv_nonneg (a := cl - lo) (b := step) (by omega) (by omega)
  generalize hq : Int.fdiv (cl - lo) step = q at *
  generalize hr : Int.fmod (cl - lo) step = r at *
  have hqq := mul_step_cmp q qm step (by omega)
  have hq1 : (q + 1) * step = q * step + step := by rw [Int.add_mul, Int.one_mul]
  have hq0 := Int.mul_nonneg (show 0 <= q by omega) (show 0 <= step by omega)
  have tick : forall t, sliderPermittedTick lo hi step t -> forall Q, t = hi \/ exists k, 0 <= k /\
      t = lo + k * step /\ t <= hi /\ ((k = Q /\ k * step = Q * step) \/ (k + 1 <= Q /\ k * step + step <= Q * step) \/
        (Q + 1 <= k /\ Q * step + step <= k * step)) := by
    intro t ht Q; rcases ht with ht | ht; exact Or.inl ht; cases ht; rename_i k hk
    exact Or.inr (Exists.intro k (And.intro hk.1 (And.intro hk.2.1 (And.intro hk.2.2
      (mul_step_cmp k Q step (by omega))))))
  by_cases hle : cl <= lo + qm * step <;> simp only [hle, reduceIte]
  . by_cases htie : r * 2 >= step <;> simp only [htie, reduceIte] <;>
      refine And.intro (by omega) (And.intro (by omega) (And.intro ?_ fun t ht => ?_))
    . exact Or.inr (Exists.intro (q + 1) (by omega))
    . rcases tick t ht q with h | h; omega; cases h; omega
    . exact Or.inr (Exists.intro q (by omega))
    . rcases tick t ht q with h | h; omega; cases h; omega
  . by_cases hn : cl - (lo + qm * step) >= hi - cl <;> simp only [hn, reduceIte] <;>
      refine And.intro (by omega) (And.intro (by omega) (And.intro ?_ fun t ht => ?_))
    . exact Or.inl rfl
    . rcases tick t ht qm with h | h; omega; cases h; omega
    . exact Or.inr (Exists.intro qm (by omega))
    . rcases tick t ht qm with h | h; omega; cases h; omega

private theorem sl_fix (val lo hi step : Int) (hlo : -536870911 <= lo) (hlh : lo <= hi) (hhi : hi <= 536870911)
    (hs1 : 1 <= step) (hsm : step <= 536870911) (ht : sliderPermittedTick lo hi step val) :
    touch_kit_kernel_slider_snap_q4_typed val lo hi step = val := by
  have h := slider_snap_opt_core val lo hi step hlo hlh hhi hs1 hsm
  have hc : touch_proto_ids_am_clamp_i64_typed val lo hi = val := by
    have : lo <= val /\ val <= hi := by
      rcases ht with h | h; omega; cases h; rename_i k hk; have := Int.mul_nonneg hk.1 (show 0 <= step by omega); omega
    unfold touch_proto_ids_am_clamp_i64_typed; split <;> (try split) <;> omega
  have := (h.2.2.2 val ht).1; rw [hc] at this; omega

/-- TK-CTRL-1: `slider-snap-q4` keeps results in `[lo, hi]`, fixes endpoints `lo` and `hi`, and matches `AVal`. -/
theorem tk_ctrl_1_slider_bounds_and_endpoints (val lo hi step : Int)
    (hval : inFix61 val)
    (hlo : -536870911 <= lo) (hlh : lo <= hi) (hhi : hi <= 536870911)
    (hs1 : 1 <= step) (hsm : step <= 536870911) :
    lo <= touch_kit_kernel_slider_snap_q4_typed val lo hi step /\
    touch_kit_kernel_slider_snap_q4_typed val lo hi step <= hi /\
    touch_kit_kernel_slider_snap_q4_typed lo lo hi step = lo /\
    touch_kit_kernel_slider_snap_q4_typed hi lo hi step = hi /\
    touch_kit_kernel_slider_snap_q4 (AVal.int val) (AVal.int lo) (AVal.int hi) (AVal.int step) =
      AVal.int (touch_kit_kernel_slider_snap_q4_typed val lo hi step) := by
  have hopt := slider_snap_opt_core val lo hi step hlo hlh hhi hs1 hsm
  exact And.intro hopt.1 (And.intro hopt.2.1 (And.intro (sl_fix lo lo hi step hlo hlh hhi hs1 hsm
    (Or.inr (Exists.intro 0 (by omega)))) (And.intro (sl_fix hi lo hi step hlo hlh hhi hs1 hsm (Or.inl rfl))
    (slider_snap_aval val lo hi step hval hlo hlh hhi hs1 hsm))))

/-- TK-CTRL-2: `slider-snap-q4` returns a permitted tick minimizing distance to `clamp(val, lo, hi)` across all
    permitted ticks (including `(last_tick, hi]`), breaks exact ties round-half-up, and is idempotent and monotone. -/
theorem tk_ctrl_2_slider_nearest_tick_optimal (val val2 lo hi step : Int)
    (hlo : -536870911 <= lo) (hlh : lo <= hi) (hhi : hi <= 536870911)
    (hs1 : 1 <= step) (hsm : step <= 536870911) :
    let cl := touch_proto_ids_am_clamp_i64_typed val lo hi
    let s := touch_kit_kernel_slider_snap_q4_typed val lo hi step
    sliderPermittedTick lo hi step s /\
    (forall t : Int, sliderPermittedTick lo hi step t ->
      Int.natAbs (s - cl) <= Int.natAbs (t - cl) /\
      (Int.natAbs (s - cl) = Int.natAbs (t - cl) -> t <= s)) /\
    touch_kit_kernel_slider_snap_q4_typed s lo hi step = s /\
    (val <= val2 -> s <= touch_kit_kernel_slider_snap_q4_typed val2 lo hi step) := by
  have hopt1 := slider_snap_opt_core val lo hi step hlo hlh hhi hs1 hsm
  refine And.intro hopt1.2.2.1 (And.intro hopt1.2.2.2 (And.intro (sl_fix _ lo hi step hlo hlh hhi hs1 hsm
    hopt1.2.2.1) fun hle => ?_))
  have hopt2 := slider_snap_opt_core val2 lo hi step hlo hlh hhi hs1 hsm
  have hcl : touch_proto_ids_am_clamp_i64_typed val lo hi <= touch_proto_ids_am_clamp_i64_typed val2 lo hi := by
    unfold touch_proto_ids_am_clamp_i64_typed; split <;> (try split) <;> (try split) <;> (try split) <;> omega
  have h1 := hopt1.2.2.2 _ hopt2.2.2.1; have h2 := hopt2.2.2.2 _ hopt1.2.2.1
  dsimp only at *; omega

-- Check the original 256 LUT entries in 16-entry blocks so each reduction stays shallow.
private def srgbLutChunks : List (List Int) :=
  [[0, 20, 40, 60, 80, 99, 119, 139, 159, 179, 199, 219, 241, 264, 288, 313], [340, 367, 396, 427, 458, 491, 526, 562, 599, 637, 677, 718, 761, 805, 851, 898],
   [947, 997, 1048, 1101, 1156, 1212, 1270, 1330, 1391, 1453, 1517, 1583, 1651, 1720, 1790, 1863], [1937, 2013, 2090, 2170, 2250, 2333, 2418, 2504, 2592, 2681, 2773, 2866, 2961, 3058, 3157, 3258],
   [3360, 3464, 3570, 3678, 3788, 3900, 4014, 4129, 4247, 4366, 4488, 4611, 4736, 4864, 4993, 5124], [5257, 5392, 5530, 5669, 5810, 5953, 6099, 6246, 6395, 6547, 6700, 6856, 7014, 7174, 7335, 7500],
   [7666, 7834, 8004, 8177, 8352, 8528, 8708, 8889, 9072, 9258, 9445, 9635, 9828, 10022, 10219, 10417], [10619, 10822, 11028, 11235, 11446, 11658, 11873, 12090, 12309, 12530, 12754, 12980, 13209, 13440, 13673, 13909],
   [14146, 14387, 14629, 14874, 15122, 15371, 15623, 15878, 16135, 16394, 16656, 16920, 17187, 17456, 17727, 18001], [18277, 18556, 18837, 19121, 19407, 19696, 19987, 20281, 20577, 20876, 21177, 21481, 21787, 22096, 22407, 22721],
   [23038, 23357, 23678, 24002, 24329, 24658, 24990, 25325, 25662, 26001, 26344, 26688, 27036, 27386, 27739, 28094], [28452, 28813, 29176, 29542, 29911, 30282, 30656, 31033, 31412, 31794, 32179, 32567, 32957, 33350, 33745, 34143],
   [34544, 34948, 35355, 35764, 36176, 36591, 37008, 37429, 37852, 38278, 38706, 39138, 39572, 40009, 40449, 40891], [41337, 41785, 42236, 42690, 43147, 43606, 44069, 44534, 45002, 45473, 45947, 46423, 46903, 47385, 47871, 48359],
   [48850, 49344, 49841, 50341, 50844, 51349, 51858, 52369, 52884, 53401, 53921, 54445, 54971, 55500, 56032, 56567], [57105, 57646, 58190, 58737, 59287, 59840, 60396, 60955, 61517, 62082, 62650, 63221, 63795, 64372, 64952, 65535]]
private def srgbLutInts : List Int := srgbLutChunks.flatten
private theorem srgbLutInts_len : srgbLutInts.length = 256 := by
  simp only [srgbLutInts, srgbLutChunks, List.flatten_cons, List.flatten_nil, List.length_append]; rfl
private theorem srgbLutInts_all_ok :
    srgbLutInts.all (fun v => decide (0 <= v /\ v <= 65535)) = true := by
  simp only [srgbLutInts, srgbLutChunks, List.flatten_cons, List.flatten_nil, List.all_append, Bool.and_eq_true]
  repeat (first | apply And.intro | decide)
private def wcagPow5 (x : Int) : Int := let x2 := x * x; x2 * x2 * x
private def wcagPow12 (x : Int) : Int := let x2 := x * x; let x4 := x2 * x2; x4 * x4 * x4
private def wcagDen12 : Int := 10761 ^ 12
private def wcagScale5 : Int := (2 * 65535) ^ 5
private theorem wcagPow5_eq (x : Int) : wcagPow5 x = x ^ 5 := by
  simp only [wcagPow5, Int.pow_succ, Int.pow_zero, Int.one_mul, Int.mul_assoc]
private theorem wcagPow12_eq (x : Int) : wcagPow12 x = x ^ 12 := by
  simp only [wcagPow12, Int.pow_succ, Int.pow_zero, Int.one_mul, Int.mul_assoc]
private def wcagCheckEntry (c : Nat) (y : Int) : Bool :=
  decide (0 <= y /\ y <= 65535) &&
  if c <= 10 then
    decide (323 * (2 * y - 1) <= 2 * 6425 * (c : Int) /\ 2 * 6425 * (c : Int) <= 323 * (2 * y + 1))
  else
    let rhs := wcagScale5 * wcagPow12 (40 * (c : Int) + 561)
    decide (1 <= y /\ wcagPow5 (2 * y - 1) * wcagDen12 <= rhs /\ rhs <= wcagPow5 (2 * y + 1) * wcagDen12)
private def wcagCheckList : Nat -> List Int -> Bool
  | _, [] => true
  | c, y :: ys => wcagCheckEntry c y && wcagCheckList (c + 1) ys
private theorem srgbLutInts_wcag_cert : wcagCheckList 0 srgbLutInts = true := by
  have hAppend : forall (base : Nat) (l1 l2 : List Int),
      wcagCheckList base (l1 ++ l2) = (wcagCheckList base l1 && wcagCheckList (base + l1.length) l2) := by
    intro base l1; induction l1 generalizing base with
    | nil => simp [wcagCheckList]
    | cons y ys ih =>
      intro l2; simp only [List.cons_append, wcagCheckList, List.length_cons, ih, Bool.and_assoc]
      rw [show base + 1 + ys.length = base + (ys.length + 1) by omega]
  simp only [srgbLutInts, srgbLutChunks, List.flatten_cons, List.flatten_nil, hAppend, Bool.and_eq_true]
  repeat (first | apply And.intro | decide)
private theorem wcagCheckList_getElem : forall (l : List Int) (base i : Nat) (hi : i < l.length),
    wcagCheckList base l = true -> wcagCheckEntry (base + i) (l[i]'hi) = true
  | [], _, _, hi, _ => absurd hi (Nat.not_lt_zero _)
  | _ :: _, _, 0, _, h => by simp only [wcagCheckList, Bool.and_eq_true] at h; simpa using h.1
  | _ :: ys, base, i + 1, hi, h => by
    simp only [wcagCheckList, Bool.and_eq_true] at h
    rw [show base + (i + 1) = (base + 1) + i by omega]; exact wcagCheckList_getElem ys (base + 1) i _ h.2
private theorem int_pow_le_of_le_nonneg {a b : Int} (ha : 0 <= a) (hab : a <= b) : forall k : Nat, a ^ k <= b ^ k
  | 0 => by simp
  | k + 1 => by
    have ih := int_pow_le_of_le_nonneg ha hab k; rw [Int.pow_succ, Int.pow_succ]
    exact Int.le_trans (Int.mul_le_mul_of_nonneg_right ih ha)
      (Int.mul_le_mul_of_nonneg_left hab (Int.le_trans (Int.pow_nonneg ha) ih))
private theorem int_pow_lt_of_lt_nonneg {a b : Int} (ha : 0 <= a) (hab : a < b) :
    forall k : Nat, a ^ (k + 1) < b ^ (k + 1)
  | 0 => by simp only [Int.pow_succ, Int.pow_zero, Int.one_mul]; exact hab
  | k + 1 => by
    rw [Int.pow_succ a (k + 1), Int.pow_succ b (k + 1)]
    exact Int.lt_of_le_of_lt (Int.mul_le_mul_of_nonneg_left (Int.le_of_lt hab) (Int.pow_nonneg ha))
      (Int.mul_lt_mul_of_pos_right (int_pow_lt_of_lt_nonneg ha hab k) (by omega))
private theorem int_le_of_pow5_le {a b : Int} (ha : 0 <= a) (hb : 0 <= b) (h : a ^ 5 <= b ^ 5) : a <= b :=
  Int.not_lt.mp fun hgt => absurd h (Int.not_le.mpr (int_pow_lt_of_lt_nonneg hb hgt 4))
private theorem wcag_chan_diff_from_half_ulp
    {c y s val : Int} (hc0 : 0 <= c) (hc1 : c <= 255) (hs : 0 < s)
    (hy : wcagLinHalfUlp c y) (hy1 : c > 10 -> 1 <= y) (hv : wcagChanFloor c s val) :
    2 * s * y - s - 2 <= 2 * val /\ 2 * val <= 2 * s * y + s := by
  unfold wcagLinHalfUlp at hy; unfold wcagChanFloor at hv
  by_cases hc10 : c <= 10
  . simp only [hc10, reduceIte] at hy hv
    have h1 := Int.mul_le_mul_of_nonneg_right hy.2.2.1 (Int.le_of_lt hs)
    have h2 := Int.mul_le_mul_of_nonneg_right hy.2.2.2 (Int.le_of_lt hs)
    constructor <;> grind
  simp only [hc10, reduceIte] at hy hv
  have hy1 := hy1 (by omega)
  have hD : 0 < (10761 : Int) ^ 12 := by decide
  have hs5 : 0 <= s ^ 5 := Int.pow_nonneg (Int.le_of_lt hs)
  have hA := Int.mul_le_mul_of_nonneg_right hy.2.2.1 hs5
  have hB := Int.mul_le_mul_of_nonneg_left hv.2.2.2 (show (0 : Int) <= 2 ^ 5 by decide)
  have hC := Int.mul_le_mul_of_nonneg_left hv.2.2.1 (show (0 : Int) <= 2 ^ 5 by decide)
  have hE := Int.mul_le_mul_of_nonneg_right hy.2.2.2 hs5
  have h1 : (s * (2 * y - 1)) ^ 5 <= (2 * (val + 1)) ^ 5 := by
    refine Int.le_of_mul_le_mul_right ?_ hD; rw [Int.mul_pow, Int.mul_pow]; grind
  have h2 : (2 * val) ^ 5 <= (s * (2 * y + 1)) ^ 5 := by
    refine Int.le_of_mul_le_mul_right ?_ hD; rw [Int.mul_pow, Int.mul_pow]; grind
  have h3 := int_le_of_pow5_le (Int.mul_nonneg (Int.le_of_lt hs) (by omega)) (by omega) h1
  have h4 := int_le_of_pow5_le (by omega) (Int.mul_nonneg (Int.le_of_lt hs) (by omega)) h2
  constructor <;> grind
private theorem discrete_ivt (P : Nat -> Prop) [DecidablePred P] :
    forall n : Nat, P 0 -> Not (P (n + 1)) -> exists k : Nat, k <= n /\ P k /\ Not (P (k + 1))
  | 0, h0, h1 => Exists.intro 0 (And.intro (Nat.le_refl 0) (And.intro h0 h1))
  | n + 1, h0, h2 => by
    by_cases hmid : P (n + 1)
    . exact Exists.intro (n + 1) (And.intro (Nat.le_refl _) (And.intro hmid h2))
    . cases discrete_ivt P n h0 hmid; rename_i k hk
      exact Exists.intro k (And.intro (Nat.le_trans hk.1 (Nat.le_succ n)) hk.2)
private theorem wcag_chan_floor_exists (c s : Int) (hc0 : 0 <= c) (hc1 : c <= 255) (hs : 0 < s) :
    exists val : Int, wcagChanFloor c s val := by
  unfold wcagChanFloor
  by_cases hc10 : c <= 10
  . have hd := Int.mul_fdiv_add_fmod (6425 * c * s) 323
    have hr0 := Int.fmod_nonneg_of_pos (6425 * c * s) (show (0 : Int) < 323 by omega)
    have hr1 := Int.fmod_lt_of_pos (6425 * c * s) (show (0 : Int) < 323 by omega)
    have h0 : 0 <= 6425 * c * s := Int.mul_nonneg (by omega) (Int.le_of_lt hs)
    have h1 := Int.mul_le_mul_of_nonneg_right (show 6425 * c <= 64250 by omega) (Int.le_of_lt hs)
    exact Exists.intro (Int.fdiv (6425 * c * s) 323) (by simp only [hc10, reduceIte]; omega)
  let rhs := ((65535 * s) ^ 5) * ((40 * c + 561) ^ 12)
  have hN : ((65535 * s).toNat : Int) = 65535 * s := Int.toNat_of_nonneg (by omega)
  have hP0 : ((0 : Nat) : Int) ^ 5 * (10761 ^ 12) <= rhs := by
    rw [show ((0 : Nat) : Int) ^ 5 * (10761 ^ 12) = 0 by decide]
    exact Int.mul_nonneg (Int.pow_nonneg (by omega)) (Int.pow_nonneg (by omega))
  have hPtop : Not ((((65535 * s).toNat + 1 : Nat) : Int) ^ 5 * (10761 ^ 12) <= rhs) := fun hle => by
    have h1 : (65535 * s) ^ 5 < (((65535 * s).toNat + 1 : Nat) : Int) ^ 5 := int_pow_lt_of_lt_nonneg
      (show 0 <= 65535 * s by omega) (show 65535 * s < (((65535 * s).toNat + 1 : Nat) : Int) by omega) 4
    have h2 := int_pow_le_of_le_nonneg (show 0 <= 40 * c + 561 by omega) (show 40 * c + 561 <= 10761 by omega) 12
    have h3 := Int.mul_le_mul_of_nonneg_left h2 (Int.pow_nonneg (show 0 <= 65535 * s by omega) : 0 <= (65535 * s) ^ 5)
    have h4 := Int.mul_lt_mul_of_pos_right h1 (show 0 < (10761 : Int) ^ 12 by decide)
    omega
  cases discrete_ivt (fun k : Nat => ((k : Int) ^ 5) * (10761 ^ 12) <= rhs) _ hP0 hPtop; rename_i k hk
  refine Exists.intro (k : Int) (And.intro (by omega) (And.intro (by omega) ?_))
  simp only [hc10, reduceIte]
  have := hk.2.2; rw [show ((k + 1 : Nat) : Int) = (k : Int) + 1 by omega] at this
  exact And.intro hk.2.1 (by omega)

private theorem srgb_chan_lin_bounds (c : Int) (hc : inFix61 c) :
    exists v : Int,
      touch_kit_kernel_srgb_chan_lin_q16 (AVal.int c) = AVal.int v /\
      0 <= v /\ v <= 65535 /\
      (c = 0 -> v = 0) /\
      (c = 255 -> v = 65535) /\
      (0 <= c -> c <= 255 -> wcagLinHalfUlp c v /\ (c > 10 -> 1 <= v)) := by
  have hb := clamp_bounds (x := c) (lo := 0) (hi := 255) (by omega)
  have hlt : (touch_proto_ids_am_clamp_i64_typed c 0 255).toNat < srgbLutInts.length := by rw [srgbLutInts_len]; omega
  have hv := of_decide_eq_true (List.all_eq_true.mp srgbLutInts_all_ok _ (List.getElem_mem hlt))
  refine Exists.intro _ (And.intro ?_ (And.intro hv.1 (And.intro hv.2 (And.intro (fun h => ?_)
    (And.intro (fun h => ?_) (fun h0 h1 => ?_))))))
  . unfold touch_kit_kernel_srgb_chan_lin_q16
    rw [in61 hc, alien_aGuard_true, aval_clamp_eq hc (f61 (by omega) (by omega)) (f61 (by omega) (by omega))]
    -- Match the extracted literal to the certified LUT one block at a time.
    have peel {a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 : AVal} {t1 t2 l : List AVal}
        (h : [a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15] = l)
        (ht : t1 = t2) : a0 :: a1 :: a2 :: a3 :: a4 :: a5 :: a6 :: a7 :: a8 :: a9 :: a10 :: a11 :: a12 :: a13 :: a14 :: a15 :: t1 = l ++ t2 := by
      subst h; subst ht; rfl
    let lookup (l : List AVal) := aRet61 (aAt (AVal.vec l) (AVal.int (touch_proto_ids_am_clamp_i64_typed c 0 255)))
    refine (fun {l1 l2 : List AVal} (h : l1 = l2) => (congrArg lookup h).trans)
      (l2 := srgbLutInts.map AVal.int) ?_ ?_
    . have hm : srgbLutInts.map AVal.int = (srgbLutChunks.map (List.map AVal.int)).flatten := List.map_flatten
      refine Eq.trans ?_ hm.symm
      repeat (refine peel rfl ?_)
      rfl
    . simp only [lookup, aAt, aVecRef, show Not (touch_proto_ids_am_clamp_i64_typed c 0 255 < 0) by omega,
        reduceIte, List.getElem?_map, List.getElem?_eq_getElem hlt, Option.map_some]
      exact ret61 (f61 (by omega) (by omega))
  . subst h; rfl
  . subst h
    have hlast : srgbLutInts.getLast? = some 65535 := by
      simp only [srgbLutInts, srgbLutChunks, List.flatten_cons, List.flatten_nil, List.getLast?_append, List.getLast?_nil]; rfl
    change 255 < srgbLutInts.length at hlt; rw [List.getLast?_eq_getElem?, show srgbLutInts.length - 1 = 255 by rw [srgbLutInts_len],
      List.getElem?_eq_getElem hlt] at hlast
    exact Option.some.inj hlast
  have hidx : touch_proto_ids_am_clamp_i64_typed c 0 255 = c := by
    unfold touch_proto_ids_am_clamp_i64_typed; split <;> (try split) <;> omega
  have hchk := wcagCheckList_getElem srgbLutInts 0 _ hlt srgbLutInts_wcag_cert
  simp only [Nat.zero_add, wcagCheckEntry, Bool.and_eq_true] at hchk
  unfold wcagLinHalfUlp
  by_cases hc10 : (touch_proto_ids_am_clamp_i64_typed c 0 255).toNat <= 10
  . have hdec := of_decide_eq_true (by simpa only [hc10, reduceIte] using hchk.2)
    rw [show (((touch_proto_ids_am_clamp_i64_typed c 0 255).toNat : Nat) : Int) = c by omega] at hdec
    simp only [show c <= 10 by omega, reduceIte]; exact And.intro (And.intro hv.1 (And.intro hv.2 hdec)) (by omega)
  . have hdec := of_decide_eq_true (by simpa only [hc10, reduceIte] using hchk.2)
    rw [show (((touch_proto_ids_am_clamp_i64_typed c 0 255).toNat : Nat) : Int) = c by omega, wcagPow5_eq,
      wcagPow5_eq, wcagPow12_eq] at hdec
    simp only [show Not (c <= 10) by omega, reduceIte]
    exact And.intro (And.intro hv.1 (And.intro hv.2 hdec.2)) (fun _ => hdec.1)

private theorem rgba_channels_aval (c : Int) (hc : inFix61 c) :
    touch_kit_kernel_rgba_r (AVal.int c) = AVal.int (touch_kit_kernel_rgba_r_typed c) /\
    touch_kit_kernel_rgba_g (AVal.int c) = AVal.int (touch_kit_kernel_rgba_g_typed c) /\
    touch_kit_kernel_rgba_b (AVal.int c) = AVal.int (touch_kit_kernel_rgba_b_typed c) /\
    touch_kit_kernel_rgba_a (AVal.int c) = AVal.int (touch_kit_kernel_rgba_a_typed c) /\
    0 <= touch_kit_kernel_rgba_r_typed c /\ touch_kit_kernel_rgba_r_typed c <= 255 /\
    0 <= touch_kit_kernel_rgba_g_typed c /\ touch_kit_kernel_rgba_g_typed c <= 255 /\
    0 <= touch_kit_kernel_rgba_b_typed c /\ touch_kit_kernel_rgba_b_typed c <= 255 /\
    0 <= touch_kit_kernel_rgba_a_typed c /\ touch_kit_kernel_rgba_a_typed c <= 255 := by
  have h1 := fxAndInt_mask255_bounds (aFxShrInt c 24); have h2 := fxAndInt_mask255_bounds (aFxShrInt c 16)
  have h3 := fxAndInt_mask255_bounds (aFxShrInt c 8); have h4 := fxAndInt_mask255_bounds c
  have s1 : inFix61 (aFxShrInt c 24) := alien_fxWrap_bounds _
  have s2 : inFix61 (aFxShrInt c 16) := alien_fxWrap_bounds _
  have s3 : inFix61 (aFxShrInt c 8) := alien_fxWrap_bounds _; have s4 : inFix61 (255 : Int) := f61 (by omega) (by omega)
  have s5 : inFix61 (24 : Int) := f61 (by omega) (by omega); have s6 : inFix61 (16 : Int) := f61 (by omega) (by omega)
  have s7 : inFix61 (8 : Int) := f61 (by omega) (by omega)
  have a1 : inFix61 (aFxAndInt (aFxShrInt c 24) 255) := f61 (by omega) (by omega)
  have a2 : inFix61 (aFxAndInt (aFxShrInt c 16) 255) := f61 (by omega) (by omega)
  have a3 : inFix61 (aFxAndInt (aFxShrInt c 8) 255) := f61 (by omega) (by omega)
  have a4 : inFix61 (aFxAndInt c 255) := f61 (by omega) (by omega)
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (by
    simp only [touch_kit_kernel_rgba_r_typed, touch_kit_kernel_rgba_g_typed, touch_kit_kernel_rgba_b_typed,
      touch_kit_kernel_rgba_a_typed]; omega))))
  all_goals simp (disch := assumption) only [touch_kit_kernel_rgba_r, touch_kit_kernel_rgba_g,
    touch_kit_kernel_rgba_b, touch_kit_kernel_rgba_a, touch_kit_kernel_rgba_r_typed, touch_kit_kernel_rgba_g_typed,
    touch_kit_kernel_rgba_b_typed, touch_kit_kernel_rgba_a_typed, in61 hc, alien_aGuard_true, fxShr_aval, fxAnd_aval,
    ret61]

private theorem wcag_lum_bounds (rgba : Int) (hc : inFix61 rgba) :
    exists lum : Int,
      touch_kit_kernel_wcag_lum_q16 (AVal.int rgba) = AVal.int lum /\
      0 <= lum /\ lum <= 65535 /\
      (rgba = 255 -> lum = 0) /\
      (rgba = 4294967295 -> lum = 65535) /\
      (forall s rRef gRef bRef : Int, 0 < s ->
        wcagChanFloor (touch_kit_kernel_rgba_r_typed rgba) s rRef ->
        wcagChanFloor (touch_kit_kernel_rgba_g_typed rgba) s gRef ->
        wcagChanFloor (touch_kit_kernel_rgba_b_typed rgba) s bRef ->
        let S := 10000 * s
        let lRef := 2126 * rRef + 7152 * gRef + 722 * bRef
        0 <= lRef /\ lRef <= 65535 * S /\
        -3 * S <= 2 * (lRef - S * lum) /\ 2 * (lRef - S * lum) <= 3 * S) := by
  have hch := rgba_channels_aval rgba hc
  cases srgb_chan_lin_bounds _ (f61 (n := touch_kit_kernel_rgba_r_typed rgba) (by omega) (by omega)); rename_i lr hr
  cases srgb_chan_lin_bounds _ (f61 (n := touch_kit_kernel_rgba_g_typed rgba) (by omega) (by omega)); rename_i lg hg
  cases srgb_chan_lin_bounds _ (f61 (n := touch_kit_kernel_rgba_b_typed rgba) (by omega) (by omega)); rename_i lb hb
  have := hr.2.1; have := hr.2.2.1; have := hg.2.1; have := hg.2.2.1; have := hb.2.1; have := hb.2.2.1
  have hd := Int.mul_fdiv_add_fmod (2126 * lr + 7152 * lg + 722 * lb) 10000
  have hr0 := Int.fmod_nonneg_of_pos (2126 * lr + 7152 * lg + 722 * lb) (show (0 : Int) < 10000 by omega)
  have hr1 := Int.fmod_lt_of_pos (2126 * lr + 7152 * lg + 722 * lb) (show (0 : Int) < 10000 by omega)
  refine Exists.intro (Int.fdiv (2126 * lr + 7152 * lg + 722 * lb) 10000) (And.intro ?_ (And.intro (by omega)
    (And.intro (by omega) (And.intro (fun h => ?_) (And.intro (fun h => ?_) ?_)))))
  . unfold touch_kit_kernel_wcag_lum_q16
    rw [in61 hc, alien_aGuard_true, hch.1, hch.2.1, hch.2.2.1, hr.1, hg.1, hb.1]
    simp (disch := first | assumption | (apply f61 <;> omega) | omega) only [fxMul_aval, fxAdd_aval, fxDiv_aval,
      ret61]
  . subst h; have := hr.2.2.2.1 (by decide); have := hg.2.2.2.1 (by decide); have := hb.2.2.2.1 (by decide); omega
  . subst h; have := hr.2.2.2.2.1 (by decide); have := hg.2.2.2.2.1 (by decide); have := hb.2.2.2.2.1 (by decide)
    omega
  intro s rRef gRef bRef hs hrF hgF hbF
  have hrd := wcag_chan_diff_from_half_ulp hch.2.2.2.2.1 hch.2.2.2.2.2.1 hs
    (hr.2.2.2.2.2 hch.2.2.2.2.1 hch.2.2.2.2.2.1).1 (hr.2.2.2.2.2 hch.2.2.2.2.1 hch.2.2.2.2.2.1).2 hrF
  have hgd := wcag_chan_diff_from_half_ulp hch.2.2.2.2.2.2.1 hch.2.2.2.2.2.2.2.1 hs
    (hg.2.2.2.2.2 hch.2.2.2.2.2.2.1 hch.2.2.2.2.2.2.2.1).1 (hg.2.2.2.2.2 hch.2.2.2.2.2.2.1 hch.2.2.2.2.2.2.2.1).2 hgF
  have hbd := wcag_chan_diff_from_half_ulp hch.2.2.2.2.2.2.2.2.1 hch.2.2.2.2.2.2.2.2.2.1 hs
    (hb.2.2.2.2.2 hch.2.2.2.2.2.2.2.2.1 hch.2.2.2.2.2.2.2.2.2.1).1
    (hb.2.2.2.2.2 hch.2.2.2.2.2.2.2.2.1 hch.2.2.2.2.2.2.2.2.2.1).2 hbF
  have h1 := Int.mul_le_mul_of_nonneg_left (show 10000 * Int.fdiv (2126 * lr + 7152 * lg + 722 * lb) 10000 <=
    2126 * lr + 7152 * lg + 722 * lb by omega) (show 0 <= 2 * s by omega)
  have h2 := Int.mul_le_mul_of_nonneg_left (show 2126 * lr + 7152 * lg + 722 * lb <=
    10000 * Int.fdiv (2126 * lr + 7152 * lg + 722 * lb) 10000 + 9999 by omega) (show 0 <= 2 * s by omega)
  have := hrF.1; have := hrF.2.1; have := hgF.1; have := hgF.2.1; have := hbF.1; have := hbF.2.1
  dsimp only
  refine And.intro (by omega) (And.intro (by omega) (And.intro ?_ ?_)) <;> grind
private theorem or_pow2 {a b k : Nat} (hb : b < 2 ^ k) : (a * 2 ^ k) ||| b = a * 2 ^ k + b := by
  rw [Nat.mul_comm]; exact (Nat.two_pow_add_eq_or_of_lt hb a).symm
private theorem rgba_pack_alpha_255 (r g b : Int)
    (hr : 0 <= r /\ r <= 255) (hg : 0 <= g /\ g <= 255) (hb : 0 <= b /\ b <= 255) :
    touch_kit_kernel_rgba_a_typed (touch_kit_kernel_rgba_pack_typed r g b 255) = 255 /\
    touch_kit_kernel_rgba_pack (AVal.int r) (AVal.int g) (AVal.int b) (AVal.int 255) =
      AVal.int (touch_kit_kernel_rgba_pack_typed r g b 255) := by
  have hm : forall x : Int, 0 <= x -> x <= 255 -> aFxAndInt x 255 = x := fun x h0 h1 => by
    rw [show x = (x.toNat : Int) by omega, show (255 : Int) = ((255 : Nat) : Int) from rfl,
      fxAndInt_nat (by omega) (by omega), show (255 : Nat) = 2 ^ 8 - 1 from rfl, Nat.and_two_pow_sub_one_eq_mod,
      Nat.mod_eq_of_lt (by omega)]
  have hpack : touch_kit_kernel_rgba_pack_typed r g b 255 =
      ((r.toNat * 2 ^ 24 + (g.toNat * 2 ^ 16 + (b.toNat * 2 ^ 8 + 255)) : Nat) : Int) := by
    simp only [touch_kit_kernel_rgba_pack_typed, hm r hr.1 hr.2, hm g hg.1 hg.2, hm b hb.1 hb.2,
      hm 255 (by omega) (by omega)]
    rw [show r = (r.toNat : Int) by omega, show g = (g.toNat : Int) by omega, show b = (b.toNat : Int) by omega,
      show (24 : Int) = ((24 : Nat) : Int) from rfl, show (16 : Int) = ((16 : Nat) : Int) from rfl,
      show (8 : Int) = ((8 : Nat) : Int) from rfl, fxShlInt_nat (by omega) (by omega),
      fxShlInt_nat (by omega) (by omega), fxShlInt_nat (by omega) (by omega),
      show (255 : Int) = ((255 : Nat) : Int) from rfl, fxOrInt_nat (by omega) (by omega), or_pow2 (by omega),
      fxOrInt_nat (by omega) (by omega), or_pow2 (by omega), fxOrInt_nat (by omega) (by omega), or_pow2 (by omega)]
    simp only [Int.toNat_natCast]
  refine And.intro ?_ ?_
  . rw [touch_kit_kernel_rgba_a_typed, hpack, show (255 : Int) = ((255 : Nat) : Int) from rfl,
      fxAndInt_nat (by omega) (by omega), show (255 : Nat) = 2 ^ 8 - 1 from rfl, Nat.and_two_pow_sub_one_eq_mod]
    omega
  have WA : forall a c : Int, inFix61 (aFxAndInt a c) := fun _ _ => alien_fxWrap_bounds _
  have WS : forall a c : Int, inFix61 (aFxShlInt a c) := fun _ _ => alien_fxWrap_bounds _
  have WO : forall a c : Int, inFix61 (aFxOrInt a c) := fun _ _ => alien_fxWrap_bounds _
  unfold touch_kit_kernel_rgba_pack touch_kit_kernel_rgba_pack_typed
  simp (disch := first | apply WA | apply WS | apply WO | (apply f61 <;> omega)) only [in61, alien_aGuard_true,
    fxAnd_aval, fxShl_aval, fxOr_aval, ret61]
private theorem blend_chan (x y a : Int) (hx : 0 <= x /\ x <= 255) (hy : 0 <= y /\ y <= 255)
    (ha : 0 <= a /\ a <= 255) :
    0 <= Int.fdiv (x * a + y * (255 - a) + 127) 255 /\ Int.fdiv (x * a + y * (255 - a) + 127) 255 <= 255 /\
    aFxDivInt (aFxAddInt (aFxAddInt (aFxMulInt x a) (aFxMulInt y (255 - a))) 127) 255 =
      Int.fdiv (x * a + y * (255 - a) + 127) 255 /\
    aFxDiv (aFxAdd (aFxAdd (aFxMul (AVal.int x) (AVal.int a)) (aFxMul (AVal.int y) (AVal.int (255 - a))))
      (AVal.int 127)) (AVal.int 255) = AVal.int (Int.fdiv (x * a + y * (255 - a) + 127) 255) := by
  have h1 := Int.mul_le_mul_of_nonneg_right hx.2 ha.1
  have h2 := Int.mul_le_mul_of_nonneg_right hy.2 (show 0 <= 255 - a by omega)
  have h3 := Int.mul_nonneg hx.1 ha.1; have h4 := Int.mul_nonneg hy.1 (show 0 <= 255 - a by omega)
  have hd := Int.mul_fdiv_add_fmod (x * a + y * (255 - a) + 127) 255
  have hr0 := Int.fmod_nonneg_of_pos (x * a + y * (255 - a) + 127) (show (0 : Int) < 255 by omega)
  have hr1 := Int.fmod_lt_of_pos (x * a + y * (255 - a) + 127) (show (0 : Int) < 255 by omega)
  refine And.intro (by omega) (And.intro (by omega) (And.intro ?_ ?_)) <;>
    simp (disch := first | (apply f61 <;> omega) | omega) only [fxMulInt_eq, fxAddInt_eq, fxDivInt_eq, fxMul_aval,
      fxAdd_aval, fxDiv_aval]

private theorem blend_rgba_over_opaque (fg bg : Int) (hfg : inFix61 fg) (hbg : inFix61 bg) :
    touch_kit_kernel_rgba_a_typed (touch_kit_kernel_blend_rgba_over_typed fg bg) = 255 /\
    touch_kit_kernel_blend_rgba_over (AVal.int fg) (AVal.int bg) =
      AVal.int (touch_kit_kernel_blend_rgba_over_typed fg bg) := by
  have hf := rgba_channels_aval fg hfg; have hb := rgba_channels_aval bg hbg
  have ha := And.intro hf.2.2.2.2.2.2.2.2.2.2.1 hf.2.2.2.2.2.2.2.2.2.2.2
  have cr := blend_chan _ _ _ (And.intro hf.2.2.2.2.1 hf.2.2.2.2.2.1) (And.intro hb.2.2.2.2.1 hb.2.2.2.2.2.1) ha
  have cg := blend_chan _ _ _ (And.intro hf.2.2.2.2.2.2.1 hf.2.2.2.2.2.2.2.1)
    (And.intro hb.2.2.2.2.2.2.1 hb.2.2.2.2.2.2.2.1) ha
  have cb := blend_chan _ _ _ (And.intro hf.2.2.2.2.2.2.2.2.1 hf.2.2.2.2.2.2.2.2.2.1)
    (And.intro hb.2.2.2.2.2.2.2.2.1 hb.2.2.2.2.2.2.2.2.2.1) ha
  have hpk := rgba_pack_alpha_255 _ _ _ (And.intro cr.1 cr.2.1) (And.intro cg.1 cg.2.1) (And.intro cb.1 cb.2.1)
  have hinv := fxSubInt_eq (f61 (n := 255) (by omega) (by omega))
    (f61 (n := touch_kit_kernel_rgba_a_typed fg) (by omega) (by omega)) (f61 (by omega) (by omega))
  simp only [touch_kit_kernel_blend_rgba_over_typed, hinv, cr.2.2.1, cg.2.2.1, cb.2.2.1]
  refine And.intro hpk.1 ?_
  unfold touch_kit_kernel_blend_rgba_over
  rw [in61 hfg, in61 hbg, alien_aGuard_true, alien_aGuard_true, hf.1, hf.2.1, hf.2.2.1, hf.2.2.2.1, hb.1, hb.2.1,
    hb.2.2.1]
  dsimp only
  rw [fxSub_aval (f61 (by omega) (by omega)) (f61 (by omega) (by omega)) (f61 (by omega) (by omega)), cr.2.2.2,
    cg.2.2.2, cb.2.2.2, hpk.2]
  exact ret61 (alien_fxWrap_bounds _)

/-- Universal `< 4 Q8` WCAG 2.1 contrast error bound: whenever reference luminances `l1Ref/s, l2Ref/s`
    in `[0, 65535]` lie within `+-1.5` Q16 of `l1, l2` (covering the `<= 0.5` LUT rounding plus `< 1.0`
    truncation error of `wcag-lum-q16` for all `256^3` sRGB colors), both the exact rational contrast
    ratio and its floored Q8 integer differ from `q` by strictly `< 4` Q8. -/
private theorem wcag_contrast_error_lt_4
    (l1 l2 s l1Ref l2Ref : Int)
    (hl1_0 : 0 <= l1) (hl1_1 : l1 <= 65535)
    (hl2_0 : 0 <= l2) (hl2_1 : l2 <= 65535)
    (hs : 0 < s)
    (hr1_0 : 0 <= l1Ref) (hr1_1 : l1Ref <= 65535 * s)
    (hr2_0 : 0 <= l2Ref) (hr2_1 : l2Ref <= 65535 * s)
    (hd1_lo : -3 * s <= 2 * (l1Ref - s * l1)) (hd1_hi : 2 * (l1Ref - s * l1) <= 3 * s)
    (hd2_lo : -3 * s <= 2 * (l2Ref - s * l2)) (hd2_hi : 2 * (l2Ref - s * l2) <= 3 * s) :
    let q := Int.fdiv (256 * (20 * max l1 l2 + 65535)) (20 * min l1 l2 + 65535)
    let nRef := 256 * (20 * max l1Ref l2Ref + 65535 * s)
    let dRef := 20 * min l1Ref l2Ref + 65535 * s
    let qRef := Int.fdiv nRef dRef;
    (-4 * dRef < q * dRef - nRef) /\ (q * dRef - nRef < 4 * dRef) /\
    (-4 < q - qRef) /\ (q - qRef < 4) := by
  dsimp only
  have E : -3 * s <= 2 * (max l1Ref l2Ref - s * max l1 l2) /\ 2 * (max l1Ref l2Ref - s * max l1 l2) <= 3 * s /\
      -3 * s <= 2 * (min l1Ref l2Ref - s * min l1 l2) /\ 2 * (min l1Ref l2Ref - s * min l1 l2) <= 3 * s := by
    rcases Int.le_total l1 l2 with h | h <;> have := Int.mul_le_mul_of_nonneg_left h (Int.le_of_lt hs)
    . rw [Int.max_eq_right h, Int.min_eq_left h]; omega
    . rw [Int.max_eq_left h, Int.min_eq_right h]; omega
  have B : 0 <= min l1 l2 /\ max l1 l2 <= 65535 /\ 0 <= min l1Ref l2Ref /\ max l1Ref l2Ref <= 65535 * s /\
      min l1 l2 <= max l1 l2 /\ min l1Ref l2Ref <= max l1Ref l2Ref := by omega
  generalize max l1 l2 = hi at *; generalize min l1 l2 = lo at *
  generalize max l1Ref l2Ref = hiR at *; generalize min l1Ref l2Ref = loR at *
  have hDp : 0 < 20 * lo + 65535 := by omega
  have hRp : 0 < 20 * loR + 65535 * s := by omega
  have qd := Int.mul_fdiv_add_fmod (256 * (20 * hi + 65535)) (20 * lo + 65535)
  have q0 := Int.fmod_nonneg_of_pos (256 * (20 * hi + 65535)) hDp
  have q1 := Int.fmod_lt_of_pos (256 * (20 * hi + 65535)) hDp
  have rd := Int.mul_fdiv_add_fmod (256 * (20 * hiR + 65535 * s)) (20 * loR + 65535 * s)
  have r0 := Int.fmod_nonneg_of_pos (256 * (20 * hiR + 65535 * s)) hRp
  have r1 := Int.fmod_lt_of_pos (256 * (20 * hiR + 65535 * s)) hRp
  generalize Int.fdiv (256 * (20 * hi + 65535)) (20 * lo + 65535) = q at *
  generalize Int.fmod (256 * (20 * hi + 65535)) (20 * lo + 65535) = qr at *
  generalize Int.fdiv (256 * (20 * hiR + 65535 * s)) (20 * loR + 65535 * s) = qR at *
  generalize Int.fmod (256 * (20 * hiR + 65535 * s)) (20 * loR + 65535 * s) = qRr at *
  have m1 := Int.mul_le_mul_of_nonneg_right E.1 (Int.le_of_lt hRp)
  have m2 := Int.mul_le_mul_of_nonneg_right E.2.1 (Int.le_of_lt hRp)
  have m3 := Int.mul_le_mul_of_nonneg_left E.2.2.1 (show 0 <= 20 * hiR + 65535 * s by omega)
  have m4 := Int.mul_le_mul_of_nonneg_left E.2.2.2 (show 0 <= 20 * hiR + 65535 * s by omega)
  have m5 := Int.mul_le_mul_of_nonneg_right (show 20 * hiR + 65535 * s <= 21 * (20 * loR + 65535 * s) by omega)
    (show 0 <= 3 * s by omega)
  have m6 := Int.mul_le_mul_of_nonneg_right (show 65535 <= 20 * lo + 65535 by omega)
    (Int.le_of_lt (Int.mul_pos hs hRp))
  have m7 := Int.mul_lt_mul_of_pos_right q1 hRp; have m8 := Int.mul_le_mul_of_nonneg_right q0 (Int.le_of_lt hRp)
  have m9 := Int.mul_lt_mul_of_pos_right r1 hDp; have m10 := Int.mul_le_mul_of_nonneg_right r0 (Int.le_of_lt hDp)
  have X : -(3 * (20 * lo + 65535) * (20 * loR + 65535 * s)) < 256 * (20 * hi + 65535) * (20 * loR + 65535 * s) -
      256 * (20 * hiR + 65535 * s) * (20 * lo + 65535) /\ 256 * (20 * hi + 65535) * (20 * loR + 65535 * s) -
      256 * (20 * hiR + 65535 * s) * (20 * lo + 65535) < 3 * (20 * lo + 65535) * (20 * loR + 65535 * s) := by
    have := Int.mul_pos hs hRp
    constructor <;> refine Int.lt_of_mul_lt_mul_left ?_ (show 0 <= 2 * s by omega) <;> grind
  have P := Int.mul_pos hDp hRp
  have qd2 := congrArg (fun t => t * (20 * loR + 65535 * s)) qd
  have rd2 := congrArg (fun t => t * (20 * lo + 65535)) rd
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ ?_))
  any_goals (refine Int.lt_of_mul_lt_mul_left ?_ (Int.le_of_lt hDp); grind)
  all_goals (refine Int.lt_of_mul_lt_mul_left ?_ (Int.le_of_lt P); grind)

private theorem contrast_zero (a b : Int) (ha : inFix61 a) (hb : inFix61 b)
    (hne : Ne (touch_kit_kernel_rgba_a_typed a) 255 \/ Ne (touch_kit_kernel_rgba_a_typed b) 255) :
    touch_kit_kernel_wcag_contrast_q8 (AVal.int a) (AVal.int b) = AVal.int 0 := by
  have hac := rgba_channels_aval a ha; have hbc := rgba_channels_aval b hb
  unfold touch_kit_kernel_wcag_contrast_q8
  rw [in61 ha, in61 hb, alien_aGuard_true, alien_aGuard_true, hac.2.2.2.1, hbc.2.2.2.1,
    fxEq_aval (f61 (by omega) (by omega)) (f61 (n := 255) (by omega) (by omega)),
    fxEq_aval (f61 (by omega) (by omega)) (f61 (n := 255) (by omega) (by omega))]
  simp only [aNot, aTruth_aBool, alien_aBool_or_ite]
  simp only [show (!decide (touch_kit_kernel_rgba_a_typed a = 255) || !decide (touch_kit_kernel_rgba_a_typed b = 255))
    = true by simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; exact hne, reduceIte]
  exact ret61 (f61 (by omega) (by omega))
private theorem contrast_opaque (a b l1 l2 : Int) (ha : inFix61 a) (hb : inFix61 b)
    (hop : touch_kit_kernel_rgba_a_typed a = 255 /\ touch_kit_kernel_rgba_a_typed b = 255)
    (h1 : touch_kit_kernel_wcag_lum_q16 (AVal.int a) = AVal.int l1)
    (h2 : touch_kit_kernel_wcag_lum_q16 (AVal.int b) = AVal.int l2)
    (b1 : 0 <= l1 /\ l1 <= 65535) (b2 : 0 <= l2 /\ l2 <= 65535) :
    256 <= Int.fdiv (256 * (20 * max l1 l2 + 65535)) (20 * min l1 l2 + 65535) /\
    Int.fdiv (256 * (20 * max l1 l2 + 65535)) (20 * min l1 l2 + 65535) <= 5376 /\
    touch_kit_kernel_wcag_contrast_q8 (AVal.int a) (AVal.int b) =
      AVal.int (Int.fdiv (256 * (20 * max l1 l2 + 65535)) (20 * min l1 l2 + 65535)) := by
  have hac := rgba_channels_aval a ha; have hbc := rgba_channels_aval b hb
  have hd := Int.mul_fdiv_add_fmod (256 * (20 * max l1 l2 + 65535)) (20 * min l1 l2 + 65535)
  have r0 := Int.fmod_nonneg_of_pos (256 * (20 * max l1 l2 + 65535)) (show 0 < 20 * min l1 l2 + 65535 by omega)
  have r1 := Int.fmod_lt_of_pos (256 * (20 * max l1 l2 + 65535)) (show 0 < 20 * min l1 l2 + 65535 by omega)
  have B : 256 <= Int.fdiv (256 * (20 * max l1 l2 + 65535)) (20 * min l1 l2 + 65535) /\
      Int.fdiv (256 * (20 * max l1 l2 + 65535)) (20 * min l1 l2 + 65535) <= 5376 := by
    have e := mul_step_cmp (Int.fdiv (256 * (20 * max l1 l2 + 65535)) (20 * min l1 l2 + 65535)) 256 1 (by omega)
    constructor <;> refine Int.not_lt.mp fun h => ?_
    . have := Int.mul_le_mul_of_nonneg_left (show Int.fdiv (256 * (20 * max l1 l2 + 65535))
        (20 * min l1 l2 + 65535) <= 255 by omega) (show 0 <= 20 * min l1 l2 + 65535 by omega); omega
    . have := Int.mul_le_mul_of_nonneg_left (show 5377 <= Int.fdiv (256 * (20 * max l1 l2 + 65535))
        (20 * min l1 l2 + 65535) by omega) (show 0 <= 20 * min l1 l2 + 65535 by omega); omega
  refine And.intro B.1 (And.intro B.2 ?_)
  unfold touch_kit_kernel_wcag_contrast_q8
  rw [in61 ha, in61 hb, alien_aGuard_true, alien_aGuard_true, hac.2.2.2.1, hbc.2.2.2.1, hop.1, hop.2,
    fxEq_aval (f61 (n := 255) (by omega) (by omega)) (f61 (n := 255) (by omega) (by omega))]
  simp only [aNot, aTruth_aBool, decide_true, Bool.not_true, Bool.false_eq_true, reduceIte, h1, h2,
    fxGe_aval (f61 (n := l1) (by omega) (by omega)) (f61 (n := l2) (by omega) (by omega))]
  rw [show (if decide (l1 >= l2) = true then AVal.int l1 else AVal.int l2) = AVal.int (max l1 l2) by
      by_cases h : l1 >= l2 <;> simp [h] <;> omega,
    show (if decide (l1 >= l2) = true then AVal.int l2 else AVal.int l1) = AVal.int (min l1 l2) by
      by_cases h : l1 >= l2 <;> simp [h] <;> omega]
  simp (disch := first | (apply f61 <;> omega) | omega) only [fxMul_aval, fxAdd_aval, fxDiv_aval, ret61]

/-- TK-CTRL-3: `wcag-contrast-q8` requires opaque `alpha = 255`, certifies all 256 sRGB LUT entries
    to `+-0.5` Q16 against the exact WCAG 2.1 sRGB transfer function (`wcagLinHalfUlp`), proves
    non-vacuousness of `wcagChanFloor`, discharges the `+-1.5` Q16 luminance error bound directly from
    the certified LUT and channel weights, proves unconditional `< 4` Q8 contrast error against the
    exact WCAG 2.1 transfer function for all opaque pairs, `contrast(c, c) = 256`,
    `contrast(0x000000FF, 0xFFFFFFFF) = 5376`, and `blend-rgba-over` returns opaque `alpha = 255`. -/
theorem tk_ctrl_3_wcag_contrast_exact_formula (c1 c2 fg bg : Int)
    (hc1 : inFix61 c1) (hc2 : inFix61 c2) (hfg : inFix61 fg) (hbg : inFix61 bg) :
    (forall c : Int, 0 <= c -> c <= 255 ->
      exists y : Int, touch_kit_kernel_srgb_chan_lin_q16 (AVal.int c) = AVal.int y /\ wcagLinHalfUlp c y) /\
    (forall c s : Int, 0 <= c -> c <= 255 -> 0 < s -> exists val : Int, wcagChanFloor c s val) /\
    ((Ne (touch_kit_kernel_rgba_a_typed c1) 255 \/ Ne (touch_kit_kernel_rgba_a_typed c2) 255) ->
      touch_kit_kernel_wcag_contrast_q8 (AVal.int c1) (AVal.int c2) = AVal.int 0) /\
    (touch_kit_kernel_rgba_a_typed c1 = 255 /\ touch_kit_kernel_rgba_a_typed c2 = 255 ->
      exists l1 l2 q : Int,
        touch_kit_kernel_wcag_lum_q16 (AVal.int c1) = AVal.int l1 /\
        touch_kit_kernel_wcag_lum_q16 (AVal.int c2) = AVal.int l2 /\
        0 <= l1 /\ l1 <= 65535 /\ 0 <= l2 /\ l2 <= 65535 /\
        q = Int.fdiv (256 * (20 * max l1 l2 + 65535)) (20 * min l1 l2 + 65535) /\
        touch_kit_kernel_wcag_contrast_q8 (AVal.int c1) (AVal.int c2) = AVal.int q /\
        256 <= q /\ q <= 5376 /\
        (forall s r1 g1 b1 r2 g2 b2 : Int, 0 < s ->
          wcagChanFloor (touch_kit_kernel_rgba_r_typed c1) s r1 ->
          wcagChanFloor (touch_kit_kernel_rgba_g_typed c1) s g1 ->
          wcagChanFloor (touch_kit_kernel_rgba_b_typed c1) s b1 ->
          wcagChanFloor (touch_kit_kernel_rgba_r_typed c2) s r2 ->
          wcagChanFloor (touch_kit_kernel_rgba_g_typed c2) s g2 ->
          wcagChanFloor (touch_kit_kernel_rgba_b_typed c2) s b2 ->
          let S := 10000 * s
          let l1Ref := 2126 * r1 + 7152 * g1 + 722 * b1
          let l2Ref := 2126 * r2 + 7152 * g2 + 722 * b2
          let nRef := 256 * (20 * max l1Ref l2Ref + 65535 * S)
          let dRef := 20 * min l1Ref l2Ref + 65535 * S
          let qRef := Int.fdiv nRef dRef
          (-3 * S <= 2 * (l1Ref - S * l1)) /\ (2 * (l1Ref - S * l1) <= 3 * S) /\
          (-3 * S <= 2 * (l2Ref - S * l2)) /\ (2 * (l2Ref - S * l2) <= 3 * S) /\
          (-4 * dRef < q * dRef - nRef) /\ (q * dRef - nRef < 4 * dRef) /\
          (-4 < q - qRef) /\ (q - qRef < 4))) /\
    touch_kit_kernel_wcag_contrast_q8 (AVal.int c1) (AVal.int c2) =
      touch_kit_kernel_wcag_contrast_q8 (AVal.int c2) (AVal.int c1) /\
    (touch_kit_kernel_rgba_a_typed c1 = 255 ->
      touch_kit_kernel_wcag_contrast_q8 (AVal.int c1) (AVal.int c1) = AVal.int 256) /\
    touch_kit_kernel_wcag_contrast_q8 (AVal.int 255) (AVal.int 4294967295) = AVal.int 5376 /\
    touch_kit_kernel_rgba_a_typed (touch_kit_kernel_blend_rgba_over_typed fg bg) = 255 /\
    touch_kit_kernel_blend_rgba_over (AVal.int fg) (AVal.int bg) =
      AVal.int (touch_kit_kernel_blend_rgba_over_typed fg bg) := by
  have hbl := blend_rgba_over_opaque fg bg hfg hbg
  cases wcag_lum_bounds c1 hc1; rename_i l1 L1
  cases wcag_lum_bounds c2 hc2; rename_i l2 L2
  refine And.intro (fun c hc0 hc255 => ?_) (And.intro wcag_chan_floor_exists (And.intro (contrast_zero c1 c2 hc1 hc2)
    (And.intro (fun hop => ?_) (And.intro ?_ (And.intro (fun ha => ?_) (And.intro ?_ hbl))))))
  . cases srgb_chan_lin_bounds c (f61 (by omega) (by omega)); rename_i y hy
    exact Exists.intro y (And.intro hy.1 (hy.2.2.2.2.2 hc0 hc255).1)
  . have C := contrast_opaque c1 c2 l1 l2 hc1 hc2 hop L1.1 L2.1 (And.intro L1.2.1 L1.2.2.1)
      (And.intro L2.2.1 L2.2.2.1)
    refine Exists.intro l1 (Exists.intro l2 (Exists.intro _ (And.intro L1.1 (And.intro L2.1 (And.intro L1.2.1
      (And.intro L1.2.2.1 (And.intro L2.2.1 (And.intro L2.2.2.1 (And.intro rfl (And.intro C.2.2 (And.intro C.1
      (And.intro C.2.1 fun s r1 g1 b1 r2 g2 b2 hs hr1 hg1 hb1 hr2 hg2 hb2 => ?_))))))))))))
    have h1 := L1.2.2.2.2.2 s r1 g1 b1 hs hr1 hg1 hb1; have h2 := L2.2.2.2.2.2 s r2 g2 b2 hs hr2 hg2 hb2
    have herr := wcag_contrast_error_lt_4 l1 l2 (10000 * s) (2126 * r1 + 7152 * g1 + 722 * b1)
      (2126 * r2 + 7152 * g2 + 722 * b2) L1.2.1 L1.2.2.1 L2.2.1 L2.2.2.1 (by omega) h1.1 h1.2.1 h2.1 h2.2.1
      h1.2.2.1 h1.2.2.2 h2.2.2.1 h2.2.2.2
    exact And.intro h1.2.2.1 (And.intro h1.2.2.2 (And.intro h2.2.2.1 (And.intro h2.2.2.2 herr)))
  . by_cases hop : touch_kit_kernel_rgba_a_typed c1 = 255 /\ touch_kit_kernel_rgba_a_typed c2 = 255
    . rw [(contrast_opaque c1 c2 l1 l2 hc1 hc2 hop L1.1 L2.1 (And.intro L1.2.1 L1.2.2.1)
        (And.intro L2.2.1 L2.2.2.1)).2.2, (contrast_opaque c2 c1 l2 l1 hc2 hc1 (And.intro hop.2 hop.1) L2.1 L1.1
        (And.intro L2.2.1 L2.2.2.1) (And.intro L1.2.1 L1.2.2.1)).2.2, Int.max_comm, Int.min_comm]
    . rw [contrast_zero c1 c2 hc1 hc2 (by omega), contrast_zero c2 c1 hc2 hc1 (by omega)]
  . rw [(contrast_opaque c1 c1 l1 l1 hc1 hc1 (And.intro ha ha) L1.1 L1.1 (And.intro L1.2.1 L1.2.2.1)
      (And.intro L1.2.1 L1.2.2.1)).2.2, Int.max_self, Int.min_self, Int.mul_comm 256 (20 * l1 + 65535),
      Int.mul_fdiv_cancel_left 256 (by omega)]
  . have hw := f61 (n := 4294967295) (by omega) (by omega); have hk := f61 (n := 255) (by omega) (by omega)
    cases wcag_lum_bounds 255 hk; rename_i lb LB
    cases wcag_lum_bounds 4294967295 hw; rename_i lw LW
    rw [(contrast_opaque 255 4294967295 lb lw hk hw (And.intro (by decide) (by decide)) LB.1 LW.1
      (And.intro LB.2.1 LB.2.2.1) (And.intro LW.2.1 LW.2.2.1)).2.2, LB.2.2.2.1 rfl, LW.2.2.2.2.1 rfl]
    decide

private theorem grid_cases (n cols : Int) (hn : inFix61 n) (hc : inFix61 cols) :
    touch_kit_kernel_grid_row_count (AVal.int n) (AVal.int cols) =
      AVal.int (touch_kit_kernel_grid_row_count_typed n cols) /\
    ((n <= 0 \/ cols < 1 \/ cols > 6 \/ n > 16777216) -> touch_kit_kernel_grid_row_count_typed n cols = 0) /\
    (1 <= cols /\ cols <= 6 /\ 0 < n /\ n <= 16777216 ->
      touch_kit_kernel_grid_row_count_typed n cols = Int.fdiv (n + (cols - 1)) cols) := by
  have W : forall k : Int, -1152921504606846976 <= k -> k < 1152921504606846976 -> aFxWrap k = k :=
    fun k h1 h2 => fxW (f61 h1 h2)
  unfold touch_kit_kernel_grid_row_count touch_kit_kernel_grid_row_count_typed
  rw [in61 hn, in61 hc, alien_aGuard_true, alien_aGuard_true,
    show touch_proto_ids_am_max_lazy_total = AVal.int 16777216 from rfl]
  simp only [fxLe_aval hn (f61 (n := 0) (by omega) (by omega)), fxLt_aval hc (f61 (n := 1) (by omega) (by omega)),
    fxGt_aval hc (f61 (n := 6) (by omega) (by omega)), fxGt_aval hn (f61 (n := 16777216) (by omega) (by omega)),
    aTruth_aBool, alien_aBool_or_ite, touch_proto_ids_am_max_lazy_total_typed, fxW hn, fxW hc,
    W 0 (by omega) (by omega), W 1 (by omega) (by omega), W 6 (by omega) (by omega),
    W 16777216 (by omega) (by omega)]
  by_cases h : n <= 0 \/ cols < 1 \/ cols > 6 \/ n > 16777216
  . have hb : (decide (n <= 0) || (decide (cols < 1) || (decide (cols > 6) || decide (n > 16777216)))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h
    refine And.intro ?_ (And.intro (fun _ => ?_) (fun h2 => by omega)) <;>
      (try simp only [hb, reduceIte, ret61 (f61 (n := 0) (by omega) (by omega))]) <;>
      rcases h with h | h | h | h <;> simp [h]
  have hcm : inFix61 (cols - 1) := f61 (by omega) (by omega)
  have hnc : inFix61 (n + (cols - 1)) := f61 (by omega) (by omega)
  have hd := Int.mul_fdiv_add_fmod (n + (cols - 1)) cols
  have hr0 := Int.fmod_nonneg_of_pos (n + (cols - 1)) (show 0 < cols by omega)
  have hq0 := Int.fdiv_nonneg (a := n + (cols - 1)) (b := cols) (by omega) (by omega)
  have hm := Int.mul_le_mul_of_nonneg_left (show 1 <= cols by omega) hq0
  have := Int.mul_comm cols (Int.fdiv (n + (cols - 1)) cols)
  have hq : inFix61 (Int.fdiv (n + (cols - 1)) cols) := f61 (by omega) (by omega)
  have hb : (decide (n <= 0) || (decide (cols < 1) || (decide (cols > 6) || decide (n > 16777216)))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [hb, Bool.false_eq_true, reduceIte, show Not (n <= 0) by omega, show Not (cols < 1) by omega,
    show Not (cols > 6) by omega, show Not (n > 16777216) by omega, reduceDIte, decide_false]
  rw [fxSub_aval hc (f61 (by omega) (by omega)) hcm, fxAdd_aval hn hcm hnc, fxDiv_aval hnc hc (by omega) hq,
    fxSubInt_eq hc (f61 (by omega) (by omega)) hcm, fxAddInt_eq hn hcm hnc, fxDivInt_eq hnc hc (by omega) hq]
  exact And.intro (ret61 hq) (And.intro (fun h2 => by simp at h2) (fun _ => rfl))

/-- TK-CTRL-4: `grid-row-count` computes exact ceiling division `ceil(n / cols)` for `1 <= cols <= 6`
    and `0 < n <= 16777216`, returns `0` outside that range, and matches `AVal`. -/
theorem tk_ctrl_4_grid_row_count_exact (n cols : Int)
    (hn : inFix61 n) (hc : inFix61 cols) :
    (1 <= cols /\ cols <= 6 /\ 0 < n /\ n <= 16777216 ->
      let rows := touch_kit_kernel_grid_row_count_typed n cols
      1 <= rows /\ rows * cols >= n /\ (rows - 1) * cols < n) /\
    ((n <= 0 \/ cols < 1 \/ cols > 6 \/ n > 16777216) ->
      touch_kit_kernel_grid_row_count_typed n cols = 0) /\
    touch_kit_kernel_grid_row_count (AVal.int n) (AVal.int cols) =
      AVal.int (touch_kit_kernel_grid_row_count_typed n cols) := by
  have hg := grid_cases n cols hn hc
  refine And.intro (fun h => ?_) (And.intro hg.2.1 hg.1)
  dsimp only; rw [hg.2.2 h]
  have hd := Int.mul_fdiv_add_fmod (n + (cols - 1)) cols
  have hr0 := Int.fmod_nonneg_of_pos (n + (cols - 1)) (show 0 < cols by omega)
  have hr1 := Int.fmod_lt_of_pos (n + (cols - 1)) (show 0 < cols by omega)
  have h1 := mul_step_cmp 0 (Int.fdiv (n + (cols - 1)) cols) cols (by omega); rw [Int.zero_mul] at h1
  have := Int.mul_comm cols (Int.fdiv (n + (cols - 1)) cols)
  rw [Int.sub_mul, Int.one_mul]; omega

/-- TK-CTRL-5: `page-consume-terminal` accepts iff `req_active /\ req_gen = cur_gen /\ req_tok = cur_tok`,
    clears `next_req_active = false` on acceptance, preserves `req_active` on rejection, and matches `AVal`. -/
theorem tk_ctrl_5_pagination_one_shot_consumption (reqActive : Bool)
    (curGen curTok reqGen reqTok : Int)
    (hcg : inFix61 curGen) (hct : inFix61 curTok)
    (hrg : inFix61 reqGen) (hrt : inFix61 reqTok) :
    let res := touch_kit_kernel_page_consume_terminal_typed reqActive curGen curTok reqGen reqTok
    (res.accepted = true <-> reqActive = true /\ reqGen = curGen /\ reqTok = curTok) /\
    (res.accepted = true -> res.next_req_active = false) /\
    (res.accepted = false -> res.next_req_active = reqActive) /\
    touch_kit_kernel_page_can_consume_p_typed reqActive curGen curTok reqGen reqTok = res.accepted /\
    touch_kit_kernel_page_can_consume_p (aBool reqActive) (AVal.int curGen) (AVal.int curTok)
      (AVal.int reqGen) (AVal.int reqTok) = aBool res.accepted /\
    touch_kit_kernel_page_consume_terminal (aBool reqActive) (AVal.int curGen) (AVal.int curTok)
      (AVal.int reqGen) (AVal.int reqTok) =
      touch_kit_kernel_make_pageconsumeresult (aBool res.accepted) (aBool res.next_req_active) := by
  have hb : forall a n : AVal, aIsBoxedStruct "__struct_touch_kit.kernel/pageconsumeresult" 2
    (touch_kit_kernel_make_pageconsumeresult a n) = true := fun _ _ => rfl
  unfold touch_kit_kernel_page_consume_terminal touch_kit_kernel_page_can_consume_p
  simp only [in61 hcg, in61 hct, in61 hrg, in61 hrt, alien_aGuard_true, fxEq_aval hrg hcg, fxEq_aval hrt hct, hb,
    alien_aGuardTy_true, touch_kit_kernel_page_consume_terminal_typed, touch_kit_kernel_page_can_consume_p_typed,
    fxW hrg, fxW hcg, fxW hrt, fxW hct]
  cases reqActive <;> by_cases hg : reqGen = curGen <;> by_cases ht : reqTok = curTok <;>
    simp [hg, ht, aTruth_aBool, aTrue, aBool]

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
