-- @alien-proof: extracted
-- Lean 4.36.0 (Init-only, axiom-audited) typed-extraction pilot for all 18 F32MathProof theorems.
import Init
import AlienPrelude
import AlienTypedPrelude
import AlienSimp
import F32MathTypedExtracted

namespace F32MathTypedPilot
open AlienPrelude AlienTypedPrelude AlienSimp F32MathTypedExtracted

/-! ## Section 1: Baseline Constants & Multi-Binade IEEE-754 RNE Model -/
abbrev G29 : Int := 536870912
abbrev H28 : Int := 268435456
abbrev Q27 : Int := 134217728
abbrev M29 : Int := 536870911
abbrev B52 : Int := 4503599627370496
abbrev B53 : Int := 9007199254740992
abbrev P63 : Int := 9223372036854775808
abbrev P64 : Int := 18446744073709551616
abbrev MASK_HI35 : Int := 18446744073172680704
def roundNearestEven (x : Int) : Int :=
  let q := x / G29; let r := x % G29
  if r < H28 then q else if r > H28 then q + 1 else if q % 2 == 0 then q else q + 1
def roundNearestEvenBinade (x : Int) : Int :=
  if x < B52 then if x > B52 - Q27 then 8388608 else 8388607
  else if x < B53 then roundNearestEven x
  else if x < B53 + G29 then 16777216 else 16777217

/-! ## Section 2: Native `Int64` / `UInt64` Arithmetic, Bitwise & RNE Helpers -/
private theorem pilot_i64 {n : Int} (h0 : -aFxHalf <= n) (h1 : n < aFxHalf) : (Int64.ofInt n).toInt = n :=
  alien_i64_ofInt_toInt (by alien_bounds) (by alien_bounds)
private theorem pilot_aOfI64 {n : Int} (h0 : -aFxHalf <= n) (h1 : n < aFxHalf) :
    aOfI64 (Int64.ofInt n) = AVal.int n := by rw [aOfI64, pilot_i64 h0 h1]
private theorem pilot_fx {n : Int} (h0 : -aFxHalf <= n) (h1 : n < aFxHalf) :
    alienInFix61I64 (Int64.ofInt n) := alien_inFix61I64_ofInt n h0 h1
private theorem pilot_g29 {n : Int} (h0 : 0 <= n) (h1 : n < G29) : alienInFix61 n := by
  unfold G29 at h1; alien_bounds
private theorem pilot_bool (b : Bool) : aOfBool b = aBool true <-> b = true := aOfBool_injective.eq_iff
private theorem pilot_u64_nat (n : Int) : (aU64OfInt n).toNat = (n % P64).toNat := by
  unfold aU64OfInt aU64Mod P64; rw [UInt64.toNat_ofNat']
  exact Nat.mod_eq_of_lt (by change (n % 18446744073709551616).toNat < 18446744073709551616; omega)
private theorem pilot_u64_add (a b : Int) : aU64OfInt a + aU64OfInt b = aU64OfInt (a + b) := by
  apply UInt64.toNat_inj.mp; rw [UInt64.toNat_add, pilot_u64_nat, pilot_u64_nat, pilot_u64_nat]
  change _ % 18446744073709551616 = _; unfold P64; omega
private theorem pilot_u64_exp {b : Int} (hb0 : 0 <= b) (hb1 : b < P64) :
    ((aU64OfInt b >>> (aU64OfInt 52 &&& 63)) &&& aU64OfInt 2047) = aU64OfInt ((b / B52) % 2048) := by
  apply UInt64.toNat_inj.mp
  rw [UInt64.toNat_and, UInt64.toNat_shiftRight, show (aU64OfInt 52 &&& 63).toNat % 64 = 52 by decide,
      Nat.shiftRight_eq_div_pow, show (aU64OfInt 2047).toNat = 2 ^ 11 - 1 by decide,
      Nat.and_two_pow_sub_one_eq_mod, pilot_u64_nat, pilot_u64_nat]
  unfold B52 P64 at *; omega
private theorem pilot_u64_round {b : Int} (hb0 : 0 <= b) (hb1 : b + H28 < P64) :
    Int.ofNat ((aU64OfInt b + aU64OfInt 268435456) &&& aU64OfInt 18446744073172680704).toNat =
      ((b + H28) / G29) * G29 := by
  have hi35 (u : UInt64) : (u &&& aU64OfInt MASK_HI35).toNat = (u.toNat / 2 ^ 29) * 2 ^ 29 := by
    have h2 := congrArg BitVec.toNat (show (u &&& aU64OfInt MASK_HI35).toBitVec = (u.toBitVec >>> 29) <<< 29 by
      rw [UInt64.toBitVec_and, show (aU64OfInt MASK_HI35).toBitVec = BitVec.allOnes 64 <<< 29 by decide]
      apply BitVec.eq_of_getElem_eq; intro i hi
      simp only [BitVec.getElem_and, BitVec.getElem_shiftLeft, BitVec.getElem_ushiftRight, BitVec.getElem_allOnes]
      by_cases h29 : i < 29 <;> simp [h29, hi, show Not (i < 29) -> 29 + (i - 29) = i by omega])
    simp only [UInt64.toNat_toBitVec, BitVec.toNat_shiftLeft, BitVec.toNat_ushiftRight,
      Nat.shiftRight_eq_div_pow, Nat.shiftLeft_eq] at h2
    have : u.toNat < 2 ^ 64 := u.toBitVec.isLt; omega
  rw [pilot_u64_add, hi35, pilot_u64_nat, Int.ofNat_eq_natCast]; unfold G29 H28 P64 at *; omega
private theorem pilot_sub_897 (x k : Int) (h0 : -aFxHalf <= x) (h1 : x < aFxHalf) (hk : 0 <= k /\ k < 1000) :
    (aU64OfInt x - aU64OfInt 897).toNat < (aU64OfInt k).toNat <-> (897 <= x /\ x < 897 + k) := by
  rw [UInt64.toNat_sub, pilot_u64_nat, pilot_u64_nat, pilot_u64_nat]
  change (18446744073709551616 - _ + _) % 18446744073709551616 < _ <-> _; unfold aFxHalf P64 at *; omega
private theorem pilot_binade_iff {err : Int} (h0 : -aFxHalf <= err) (h1 : err < aFxHalf) :
    AlienNative.f32_math_ziv_binade_safe_err_p (Int64.ofInt err) = true <-> (0 <= err /\ err < Q27) := by
  simp only [AlienNative.f32_math_ziv_binade_safe_err_p, aFx61Ge, aFx61Lt, Q27,
    pilot_i64 h0 h1, pilot_i64 (n := 0) (by alien_bounds) (by alien_bounds),
    pilot_i64 (n := 134217728) (by alien_bounds) (by alien_bounds), Bool.and_eq_true, decide_eq_true_eq]
private theorem pilot_low_ok (b err : Int) (herr0 : 0 <= err) (herr1 : err < Q27) :
    (((aU64OfInt b + (aU64OfInt H28 + aU64OfInt err)) &&& aU64OfInt M29).toNat >
      (aU64OfInt err + aU64OfInt err).toNat) <-> (b % G29 < H28 - err \/ b % G29 > H28 + err) := by
  rw [pilot_u64_add H28 err, pilot_u64_add b, pilot_u64_add err err, UInt64.toNat_and,
      show (aU64OfInt M29).toNat = 2 ^ 29 - 1 by decide, Nat.and_two_pow_sub_one_eq_mod,
      pilot_u64_nat, pilot_u64_nat]
  unfold G29 H28 Q27 P64 at *; omega
private theorem pilot_low_iff {low29 err : Int} (hlow0 : 0 <= low29) (hlow1 : low29 < G29)
    (hlo : -aFxHalf <= err) (hhi : err < aFxHalf) :
    AlienNative.f32_math_ziv_low_safe_p (Int64.ofInt low29) (Int64.ofInt err) = true <->
      (0 <= err /\ err < Q27 /\ (low29 < H28 - err \/ low29 > H28 + err)) := by
  have hl := pilot_g29 hlow0 hlow1
  simp only [AlienNative.f32_math_ziv_low_safe_p, Bool.and_eq_true, pilot_binade_iff hlo hhi,
    decide_eq_true_eq, pilot_i64 hl.1 hl.2, pilot_i64 hlo hhi, and_assoc]
  exact and_congr_right fun h0 => and_congr_right fun h1 => by
    rw [pilot_low_ok low29 err h0 h1, Int.emod_eq_of_lt hlow0 hlow1]
private theorem pilot_fast_sig [AValModel] {sig : Int} (hs0 : 0 <= sig) (hs1 : sig < 2 ^ 54) :
    f32_math_ziv_round_fast_sig (AVal.int sig) = AVal.int ((sig + H28) / G29) := by
  have hq : alienInFix61 ((sig + H28) / G29) := by unfold H28 G29; alien_bounds
  have hv : Int.ofNat (((aU64OfInt sig + aU64OfInt 268435456) &&& aU64OfInt 18446744073172680704) >>>
      (aU64OfInt 29 &&& 63)).toNat = (sig + H28) / G29 := by
    rw [UInt64.toNat_shiftRight, show (aU64OfInt 29 &&& 63).toNat % 64 = 29 by decide,
        Nat.shiftRight_eq_div_pow, Int.ofNat_eq_natCast]
    have hr := pilot_u64_round hs0 (by unfold H28 P64; omega)
    rw [Int.ofNat_eq_natCast] at hr; unfold G29 H28 at *; omega
  simp only [f32_math_ziv_round_fast_sig, aU64Add, aU64And, aU64Shr, aU64Val, aU64OfInt_aOfU64]
  rw [hv, alien_in61_of_bounds (n := sig) (by alien_bounds), alien_aIsFix61_of_bounds hq]
  simp only [aGuard, aTruth, ite_true, alien_ret61_of_bounds hq]
private theorem pilot_dual_eq [AValModel] {exp approx err res : Int}
    (hexp : alienInFix61 exp) (ha0 : 0 <= approx) (ha1 : approx < aFxHalf)
    (herr : alienInFix61 err) (hres : alienInFix61 res) :
    f32_math_ziv_dual_select (AVal.int exp) (AVal.int approx) (AVal.int err) (AVal.int res) =
      if AlienNative.f32_math_ziv_safe_p (Int64.ofInt exp) (Int64.ofInt (approx % G29)) (Int64.ofInt err)
      then aRet61 (f32_math_ziv_round_fast_sig (AVal.int approx)) else AVal.int res := by
  have hap : alienInFix61 approx := And.intro (by alien_bounds) ha1
  have hm := pilot_g29 (n := approx % G29) (by unfold G29; omega) (by unfold G29; omega)
  have hand : aFxAnd (AVal.int approx) (AVal.int M29) = AVal.int (approx % G29) := by
    simp only [aFxAnd, alien_isFix_of_bounds hap, alien_isFix_of_bounds (n := M29) (by unfold M29; alien_bounds),
      Bool.and_self, ite_true, aFxAndInt, M29, G29]
    rw [show Int.emod approx aFxModVal = approx from Int.emod_eq_of_lt ha0 (by unfold aFxModVal aFxHalf at *; omega),
        show (Int.emod 536870911 aFxModVal).toNat = 2 ^ 29 - 1 by decide, Nat.and_two_pow_sub_one_eq_mod,
        Int.ofNat_eq_natCast, alien_fxWrap_of_bounds (by unfold alienInFix61 aFxHalf; omega)]
    congr 1; omega
  simp only [f32_math_ziv_dual_select, alien_in61_of_bounds hexp, alien_in61_of_bounds hap,
    alien_in61_of_bounds herr, alien_in61_of_bounds hres, aGuard, ite_true, hand]
  rw [<- pilot_aOfI64 hexp.1 hexp.2, <- pilot_aOfI64 hm.1 hm.2, <- pilot_aOfI64 herr.1 herr.2,
      AlienNative.f32_math_ziv_safe_p_aval_bridge _ _ _ (pilot_fx hexp.1 hexp.2) (pilot_fx hm.1 hm.2)
        (pilot_fx herr.1 herr.2), aTruth_aOfBool]
  split <;> simp only [alien_ret61_of_bounds hres]
private theorem pilot_rne_not_mid {x : Int} (hne : Not (x % G29 = H28)) :
    roundNearestEven x = (x + H28) / G29 := by
  unfold roundNearestEven G29 H28 at *; dsimp only; split <;> (try split) <;> omega
private theorem pilot_rne_binade {approx exact err : Int}
    (ha_lo : B52 <= approx) (ha_hi : approx < B53) (herr0 : 0 <= err) (herr1 : err < Q27)
    (hclose : approx - err <= exact /\ exact <= approx + err)
    (hgap : approx % G29 < H28 - err \/ approx % G29 > H28 + err) :
    (approx + H28) / G29 = roundNearestEvenBinade exact := by
  unfold roundNearestEvenBinade; split
  case isTrue => split <;> (unfold B52 G29 H28 Q27 at *; omega)
  case isFalse =>
    split
    case isTrue => rw [pilot_rne_not_mid (by unfold G29 H28 Q27 at *; omega)]; unfold G29 H28 Q27 at *; omega
    case isFalse => split <;> (unfold B53 G29 H28 Q27 at *; omega)

/-! ## Section 3: Exponent, Bit-Extraction & Midpoint Filter Theorems (1-10) -/
theorem ziv_exp_bits_eq [AValModel] (b : Int) (hb0 : 0 <= b) (hb1 : b < P64) :
    f32_math_ziv_exp_bits (AVal.int b) = AVal.int ((b / B52) % 2048) := by
  rw [show AVal.int b = aOfInt b from rfl, AlienNative.f32_math_ziv_exp_bits_aval_bridge b]
  simp only [AlienNative.f32_math_ziv_exp_bits, aOfInt, pilot_u64_exp hb0 hb1, pilot_u64_nat, Int.ofNat_eq_natCast]
  congr 1; unfold P64; omega
theorem ziv_normal_exp_iff [AValModel] (exp : Int) (hlo : -aFxHalf <= exp) (hhi : exp < aFxHalf) :
    f32_math_ziv_normal_exp_p (AVal.int exp) = aBool true <-> (897 <= exp /\ exp <= 1150) := by
  rw [<- pilot_aOfI64 hlo hhi, AlienNative.f32_math_ziv_normal_exp_p_aval_bridge _ (pilot_fx hlo hhi), pilot_bool]
  simp only [AlienNative.f32_math_ziv_normal_exp_p, pilot_i64 hlo hhi, decide_eq_true_eq,
    pilot_sub_897 exp 254 hlo hhi (by omega)]; omega
theorem ziv_scalar_exp_iff [AValModel] (exp : Int) (hlo : -aFxHalf <= exp) (hhi : exp < aFxHalf) :
    f32_math_ziv_scalar_exp_p (AVal.int exp) = aBool true <-> (897 <= exp /\ exp <= 1149) := by
  rw [<- pilot_aOfI64 hlo hhi, AlienNative.f32_math_ziv_scalar_exp_p_aval_bridge _ (pilot_fx hlo hhi), pilot_bool]
  simp only [AlienNative.f32_math_ziv_scalar_exp_p, pilot_i64 hlo hhi, decide_eq_true_eq,
    pilot_sub_897 exp 253 hlo hhi (by omega)]; omega
theorem ziv_binade_safe_err_iff (err : Int) (hlo : -aFxHalf <= err) (hhi : err < aFxHalf) :
    f32_math_ziv_binade_safe_err_p_typed err = true <-> (0 <= err /\ err < Q27) := by
  simp only [f32_math_ziv_binade_safe_err_p_typed, Q27, alien_fxWrap_of_bounds (And.intro hlo hhi),
    alien_fxWrap_of_bounds (n := 0) (by alien_bounds), alien_fxWrap_of_bounds (n := 134217728) (by alien_bounds),
    Bool.and_eq_true, decide_eq_true_eq]
theorem ziv_low_safe_rejects_invalid_err [AValModel] (low29 err : Int) (hl0 : -aFxHalf <= low29)
    (hl1 : low29 < aFxHalf) (hlo : -aFxHalf <= err) (hhi : err < aFxHalf) (hbad : err < 0 \/ err >= Q27) :
    f32_math_ziv_low_safe_p (AVal.int low29) (AVal.int err) = AVal.nil := by
  rw [<- pilot_aOfI64 hl0 hl1, <- pilot_aOfI64 hlo hhi,
      AlienNative.f32_math_ziv_low_safe_p_aval_bridge _ _ (pilot_fx hl0 hl1) (pilot_fx hlo hhi)]
  have hf : AlienNative.f32_math_ziv_binade_safe_err_p (Int64.ofInt err) = false :=
    Bool.eq_false_iff.mpr (fun h => by have := (pilot_binade_iff hlo hhi).mp h; omega)
  simp only [AlienNative.f32_math_ziv_low_safe_p, hf, Bool.false_and]; rfl
theorem ziv_low_safe_full_iff [AValModel] (low29 err : Int) (hlow0 : 0 <= low29) (hlow1 : low29 < G29)
    (hlo : -aFxHalf <= err) (hhi : err < aFxHalf) :
    f32_math_ziv_low_safe_p (AVal.int low29) (AVal.int err) = aBool true <->
      (0 <= err /\ err < Q27 /\ (low29 < H28 - err \/ low29 > H28 + err)) := by
  have hl := pilot_g29 hlow0 hlow1
  rw [<- pilot_aOfI64 hl.1 hl.2, <- pilot_aOfI64 hlo hhi,
      AlienNative.f32_math_ziv_low_safe_p_aval_bridge _ _ (pilot_fx hl.1 hl.2) (pilot_fx hlo hhi), pilot_bool]
  exact pilot_low_iff hlow0 hlow1 hlo hhi
theorem ziv_low_safe_iff [AValModel] (low29 err : Int) (hlow0 : 0 <= low29) (hlow1 : low29 < G29)
    (herr0 : 0 <= err) (herr1 : err < Q27) :
    f32_math_ziv_low_safe_p (AVal.int low29) (AVal.int err) = aBool true <->
      (low29 < H28 - err \/ low29 > H28 + err) := by
  rw [ziv_low_safe_full_iff low29 err hlow0 hlow1 (by alien_bounds) (by unfold Q27 at herr1; alien_bounds)]
  exact Iff.intro (fun h => h.2.2) (fun h => And.intro herr0 (And.intro herr1 h))
theorem ziv_safe_iff [AValModel] (exp low29 err : Int) (helo : -aFxHalf <= exp) (hehi : exp < aFxHalf)
    (hlow0 : 0 <= low29) (hlow1 : low29 < G29) (herrlo : -aFxHalf <= err) (herrhi : err < aFxHalf) :
    f32_math_ziv_safe_p (AVal.int exp) (AVal.int low29) (AVal.int err) = aBool true <->
      (897 <= exp /\ exp <= 1150 /\ 0 <= err /\ err < Q27 /\ (low29 < H28 - err \/ low29 > H28 + err)) := by
  have hl := pilot_g29 hlow0 hlow1
  rw [<- pilot_aOfI64 helo hehi, <- pilot_aOfI64 hl.1 hl.2, <- pilot_aOfI64 herrlo herrhi,
      AlienNative.f32_math_ziv_safe_p_aval_bridge _ _ _ (pilot_fx helo hehi) (pilot_fx hl.1 hl.2)
        (pilot_fx herrlo herrhi), pilot_bool]
  simp only [AlienNative.f32_math_ziv_safe_p, AlienNative.f32_math_ziv_normal_exp_p, Bool.and_eq_true,
    decide_eq_true_eq, pilot_i64 helo hehi, pilot_sub_897 exp 254 helo hehi (by omega),
    pilot_low_iff hlow0 hlow1 herrlo herrhi]; omega
theorem ziv_safe_scalar_iff [AValModel] (exp low29 err : Int) (helo : -aFxHalf <= exp) (hehi : exp < aFxHalf)
    (hlow0 : 0 <= low29) (hlow1 : low29 < G29) (herrlo : -aFxHalf <= err) (herrhi : err < aFxHalf) :
    f32_math_ziv_safe_scalar_p (AVal.int exp) (AVal.int low29) (AVal.int err) = aBool true <->
      (897 <= exp /\ exp <= 1149 /\ 0 <= err /\ err < Q27 /\ (low29 < H28 - err \/ low29 > H28 + err)) := by
  have hl := pilot_g29 hlow0 hlow1
  rw [<- pilot_aOfI64 helo hehi, <- pilot_aOfI64 hl.1 hl.2, <- pilot_aOfI64 herrlo herrhi,
      AlienNative.f32_math_ziv_safe_scalar_p_aval_bridge _ _ _ (pilot_fx helo hehi) (pilot_fx hl.1 hl.2)
        (pilot_fx herrlo herrhi), pilot_bool]
  simp only [AlienNative.f32_math_ziv_safe_scalar_p, AlienNative.f32_math_ziv_scalar_exp_p, Bool.and_eq_true,
    decide_eq_true_eq, pilot_i64 helo hehi, pilot_sub_897 exp 253 helo hehi (by omega),
    pilot_low_iff hlow0 hlow1 herrlo herrhi]; omega
theorem ziv_raw_bits_ok_iff [AValModel] (b err : Int) (hb0 : 0 <= b) (hb1 : b < P64)
    (herrlo : -aFxHalf <= err) (herrhi : err < aFxHalf) :
    f32_math_ziv_raw_bits_ok_p (AVal.int b) (AVal.int err) = aBool true <->
      (897 <= (b / B52) % 2048 /\ (b / B52) % 2048 <= 1150 /\ 0 <= err /\ err < Q27 /\
        ((b % G29) < H28 - err \/ (b % G29) > H28 + err)) := by
  rw [show AVal.int b = aOfInt b from rfl, <- pilot_aOfI64 herrlo herrhi,
      AlienNative.f32_math_ziv_raw_bits_ok_p_aval_bridge b _ (pilot_fx herrlo herrhi), pilot_bool]
  simp only [AlienNative.f32_math_ziv_raw_bits_ok_p, Bool.and_eq_true, pilot_binade_iff herrlo herrhi,
    decide_eq_true_eq, pilot_u64_exp hb0 hb1, pilot_i64 herrlo herrhi,
    pilot_sub_897 ((b / B52) % 2048) 254 (by alien_bounds) (by alien_bounds) (by omega)]
  by_cases h : 0 <= err /\ err < Q27
  case pos => rw [pilot_low_ok b err h.1 h.2]; omega
  case neg => exact Iff.intro (fun hx => absurd hx.1 h) (fun hx => absurd (And.intro hx.2.2.1 hx.2.2.2.1) h)

/-! ## Section 4: Rounding, Conditional Soundness & Dual-Body Refinement (11-18) -/
theorem ziv_round_bits_exact [AValModel] (b : Int) (hb0 : 0 <= b) (hb1 : b + H28 < P64) :
    f32_math_ziv_round_bits (AVal.int b) = AVal.int (((b + H28) / G29) * G29) := by
  rw [show AVal.int b = aOfInt b from rfl, AlienNative.f32_math_ziv_round_bits_aval_bridge b]
  simp only [AlienNative.f32_math_ziv_round_bits, aOfInt, pilot_u64_round hb0 hb1]
theorem ziv_rounding_soundness [AValModel] (approx exact err : Int) (ha0 : 0 <= approx) (ha1 : approx < 2 ^ 54)
    (he0 : 0 <= exact) (herr0 : 0 <= err) (herr1 : err < Q27)
    (hclose : approx - err <= exact /\ exact <= approx + err)
    (hsafe : f32_math_ziv_low_safe_p (AVal.int (approx % G29)) (AVal.int err) = aBool true) :
    roundNearestEven approx = roundNearestEven exact /\
      f32_math_ziv_round_fast_sig (AVal.int approx) = AVal.int (roundNearestEven exact) := by
  have _ := he0
  have hgap := (ziv_low_safe_iff (approx % G29) err (by unfold G29; omega) (by unfold G29; omega) herr0 herr1).mp hsafe
  have he : roundNearestEven exact = (approx + H28) / G29 := by
    rw [pilot_rne_not_mid (by unfold G29 H28 Q27 at *; omega)]; unfold G29 H28 Q27 at *; omega
  exact And.intro (by rw [pilot_rne_not_mid (by unfold G29 H28 Q27 at *; omega), he])
    (by rw [pilot_fast_sig ha0 ha1, he])
theorem ziv_fast_sig_eq_rne [AValModel] (approx err : Int) (ha0 : 0 <= approx) (ha1 : approx < 2 ^ 54)
    (herr0 : 0 <= err) (herr1 : err < Q27)
    (hsafe : f32_math_ziv_low_safe_p (AVal.int (approx % G29)) (AVal.int err) = aBool true) :
    f32_math_ziv_round_fast_sig (AVal.int approx) = AVal.int (roundNearestEven approx) :=
  (ziv_rounding_soundness approx approx err ha0 ha1 ha0 herr0 herr1 (by omega) hsafe).2
theorem ziv_rounding_soundness_across_binades [AValModel] (approx exact err : Int)
    (ha_lo : B52 <= approx) (ha_hi : approx < B53) (herrlo : -aFxHalf <= err) (herrhi : err < aFxHalf)
    (hclose : approx - err <= exact /\ exact <= approx + err)
    (hsafe : f32_math_ziv_low_safe_p (AVal.int (approx % G29)) (AVal.int err) = aBool true) :
    roundNearestEvenBinade approx = roundNearestEvenBinade exact /\
      f32_math_ziv_round_fast_sig (AVal.int approx) = AVal.int (roundNearestEvenBinade exact) := by
  have hf := (ziv_low_safe_full_iff (approx % G29) err (by unfold G29; omega) (by unfold G29; omega)
    herrlo herrhi).mp hsafe
  have heq := pilot_rne_binade ha_lo ha_hi hf.1 hf.2.1 hclose hf.2.2
  exact And.intro (by rw [<- pilot_rne_binade ha_lo ha_hi hf.1 hf.2.1 (by omega) hf.2.2, heq])
    (by rw [pilot_fast_sig (by unfold B52 at ha_lo; omega) (by unfold B53 at ha_hi; omega), heq])
theorem ziv_scalar_bits_no_overflow [AValModel] (sign exp m_hi low29 err : Int) (hsgn : sign = 0 \/ sign = 1)
    (he0 : 0 <= exp) (he1 : exp < 2048) (hm0 : 0 <= m_hi) (hm1 : m_hi < 8388608) (hlow0 : 0 <= low29)
    (hlow1 : low29 < G29) (herrlo : -aFxHalf <= err) (herrhi : err < aFxHalf)
    (hsafe : f32_math_ziv_safe_scalar_p (AVal.int exp) (AVal.int low29) (AVal.int err) = aBool true) :
    let b := sign * P63 + exp * B52 + m_hi * G29 + low29
    let rbits := ((b + H28) / G29) * G29
    f32_math_ziv_round_bits (AVal.int b) = AVal.int rbits /\ rbits / P63 = sign /\ rbits % G29 = 0 /\
      897 <= (rbits / B52) % 2048 /\ (rbits / B52) % 2048 <= 1150 := by
  have hsc := (ziv_safe_scalar_iff exp low29 err (by alien_bounds) (by alien_bounds) hlow0 hlow1 herrlo herrhi).mp hsafe
  refine And.intro (ziv_round_bits_exact _ (by unfold P63 B52 G29 at *; rcases hsgn with rfl | rfl <;> omega)
    (by unfold P63 P64 B52 G29 H28 at *; rcases hsgn with rfl | rfl <;> omega))
    (And.intro ?_ (And.intro ?_ (And.intro ?_ ?_)))
  all_goals unfold P63 B52 G29 H28 at *; rcases hsgn with rfl | rfl <;> omega
theorem ziv_scalar_bits_select_refines_rne [AValModel] (sign exp m_hi low29 exact_sig err exact_bits : Int)
    (hsgn : sign = 0 \/ sign = 1) (he0 : 0 <= exp) (he1 : exp < 2048) (hm0 : 0 <= m_hi) (hm1 : m_hi < 8388608)
    (hlow0 : 0 <= low29) (hlow1 : low29 < G29) (herrlo : -aFxHalf <= err) (herrhi : err < aFxHalf)
    (hclose : (B52 + m_hi * G29 + low29) - err <= exact_sig /\ exact_sig <= (B52 + m_hi * G29 + low29) + err)
    (hexact : (897 <= exp /\ exp <= 1149) ->
      exact_bits = sign * P63 + (exp - 1) * B52 + roundNearestEvenBinade exact_sig * G29) :
    let b := sign * P63 + exp * B52 + m_hi * G29 + low29
    f32_math_ziv_scalar_bits_select (AVal.int b) (AVal.int err) (AVal.int exact_bits) = AVal.int exact_bits := by
  dsimp only; let b := sign * P63 + exp * B52 + m_hi * G29 + low29
  have hbr := AlienNative.f32_math_ziv_scalar_bits_select_aval_bridge b (Int64.ofInt err)
    exact_bits (pilot_fx herrlo herrhi)
  simp only [aOfInt, pilot_aOfI64 herrlo herrhi] at hbr; rw [hbr]
  unfold AlienNative.f32_math_ziv_scalar_bits_select; congr 1; split
  case isFalse => rfl
  case isTrue hc =>
    have hb : 0 <= b /\ b < P64 /\ (b / B52) % 2048 = exp /\ b % G29 = low29 := by
      unfold b P63 P64 B52 G29 at *; rcases hsgn with rfl | rfl <;> omega
    simp only [Bool.and_eq_true, pilot_binade_iff herrlo herrhi, decide_eq_true_eq, pilot_u64_exp hb.1 hb.2.1,
      hb.2.2.1, pilot_i64 herrlo herrhi, pilot_sub_897 exp 253 (by alien_bounds) (by alien_bounds) (by omega)] at hc
    have hgap := (pilot_low_ok b err hc.1.1 hc.1.2).mp hc.2.2; rw [hb.2.2.2] at hgap
    rw [pilot_u64_round hb.1 (by unfold b P63 P64 B52 G29 H28 at *; rcases hsgn with rfl | rfl <;> omega),
        hexact (by omega), <- pilot_rne_binade (approx := B52 + m_hi * G29 + low29) (exact := exact_sig)
          (by unfold B52 G29 at *; omega) (by unfold B52 B53 G29 at *; omega) hc.1.1 hc.1.2 hclose
          (by rw [show (B52 + m_hi * G29 + low29) % G29 = low29 by unfold B52 G29 at *; omega]; exact hgap)]
    unfold b P63 B52 G29 H28 at *; rcases hsgn with rfl | rfl <;> omega
theorem ziv_dual_select_refines_rne_across_binades [AValModel] (exp approx exact err : Int)
    (helo : -aFxHalf <= exp) (hehi : exp < aFxHalf) (ha_lo : B52 <= approx) (ha_hi : approx < B53)
    (herrlo : -aFxHalf <= err) (herrhi : err < aFxHalf) (hclose : approx - err <= exact /\ exact <= approx + err) :
    f32_math_ziv_dual_select (AVal.int exp) (AVal.int approx) (AVal.int err)
      (AVal.int (roundNearestEvenBinade exact)) = AVal.int (roundNearestEvenBinade exact) := by
  have hrne : alienInFix61 (roundNearestEvenBinade exact) := by
    unfold alienInFix61 roundNearestEvenBinade roundNearestEven aFxHalf B52 B53 G29 H28 Q27
    dsimp only; repeat (first | split | omega | (constructor <;> omega))
  rw [pilot_dual_eq (And.intro helo hehi) (by unfold B52 at ha_lo; omega) (by unfold B53 at ha_hi; alien_bounds)
        (And.intro herrlo herrhi) hrne]
  split
  case isFalse => rfl
  case isTrue hs =>
    have hf := (pilot_low_iff (by unfold G29; omega) (by unfold G29; omega) herrlo herrhi).mp
      ((Bool.and_eq_true _ _).mp hs).2
    rw [pilot_fast_sig (by unfold B52 at ha_lo; omega) (by unfold B53 at ha_hi; omega),
        pilot_rne_binade ha_lo ha_hi hf.1 hf.2.1 hclose hf.2.2, alien_ret61_of_bounds hrne]
theorem ziv_dual_select_subnormal_uses_fallback [AValModel] (exp approx err exact_res : Int)
    (helo : -aFxHalf <= exp) (hehi : exp < aFxHalf) (ha0 : 0 <= approx) (ha1 : approx < 2 ^ 54)
    (herrlo : -aFxHalf <= err) (herrhi : err < aFxHalf) (hrlo : -aFxHalf <= exact_res)
    (hrhi : exact_res < aFxHalf) (hout : exp < 897 \/ exp > 1150) :
    f32_math_ziv_dual_select (AVal.int exp) (AVal.int approx) (AVal.int err) (AVal.int exact_res) =
      AVal.int exact_res := by
  rw [pilot_dual_eq (And.intro helo hehi) ha0 (by alien_bounds) (And.intro herrlo herrhi) (And.intro hrlo hrhi)]
  have hne : AlienNative.f32_math_ziv_normal_exp_p (Int64.ofInt exp) = false := by
    simp only [AlienNative.f32_math_ziv_normal_exp_p, pilot_i64 helo hehi, decide_eq_false_iff_not,
      pilot_sub_897 exp 254 helo hehi (by omega)]; omega
  simp only [AlienNative.f32_math_ziv_safe_p, hne, Bool.false_and, Bool.false_eq_true, ite_false]

end F32MathTypedPilot

#print axioms F32MathTypedPilot.ziv_exp_bits_eq
#print axioms F32MathTypedPilot.ziv_normal_exp_iff
#print axioms F32MathTypedPilot.ziv_scalar_exp_iff
#print axioms F32MathTypedPilot.ziv_binade_safe_err_iff
#print axioms F32MathTypedPilot.ziv_low_safe_rejects_invalid_err
#print axioms F32MathTypedPilot.ziv_low_safe_iff
#print axioms F32MathTypedPilot.ziv_low_safe_full_iff
#print axioms F32MathTypedPilot.ziv_safe_iff
#print axioms F32MathTypedPilot.ziv_safe_scalar_iff
#print axioms F32MathTypedPilot.ziv_raw_bits_ok_iff
#print axioms F32MathTypedPilot.ziv_round_bits_exact
#print axioms F32MathTypedPilot.ziv_fast_sig_eq_rne
#print axioms F32MathTypedPilot.ziv_rounding_soundness
#print axioms F32MathTypedPilot.ziv_rounding_soundness_across_binades
#print axioms F32MathTypedPilot.ziv_scalar_bits_no_overflow
#print axioms F32MathTypedPilot.ziv_scalar_bits_select_refines_rne
#print axioms F32MathTypedPilot.ziv_dual_select_refines_rne_across_binades
#print axioms F32MathTypedPilot.ziv_dual_select_subnormal_uses_fallback
