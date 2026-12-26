-- @alien-proof: extracted
/-
Arithmetic properties of the live P-256 extraction. The `_typed` definitions use
Alien's signed 61-bit fixnum operators, not unbounded arithmetic. The exactness
lemmas discharge the no-wrap obligations before reasoning about radix weights.
The selection and swap statements describe values, not machine-code timing.
The field multiplication and squaring proofs cover lazy inputs and the loose output range.
-/
import P256Extracted
namespace P256ExtractedProof
open AlienPrelude
open P256Extracted

theorem wrap_id (x : Int) (h1 : -(2 ^ 60 : Int) ≤ x) (h2 : x < 2 ^ 60) : aFxWrap x = x := by
  show (if x % 2305843009213693952 ≥ 1152921504606846976 then x % 2305843009213693952 - 2305843009213693952
    else x % 2305843009213693952) = x
  split <;> omega

theorem and_pow (a : Int) (k : Nat) (hk : k ≤ 60) :
    aFxWrap (Int.ofNat ((a % 2305843009213693952).toNat &&& (2 ^ k - 1))) = a % 2 ^ k := by
  rw [Nat.and_two_pow_sub_one_eq_mod]
  have h0 : 0 ≤ a % 2305843009213693952 := Int.emod_nonneg _ (by decide)
  have hk' : (2 : Nat) ^ k ∣ 2 ^ 61 := Nat.pow_dvd_pow 2 (by omega)
  have hp : 0 < (2 : Nat) ^ k := Nat.pos_of_ne_zero (by simp)
  have hle : (2 : Nat) ^ k ≤ 2 ^ 60 := Nat.pow_le_pow_right (by decide) hk
  have e : (Int.ofNat ((a % 2305843009213693952).toNat % 2 ^ k) : Int) = a % 2 ^ k := by
    rw [Int.ofNat_eq_natCast, Int.natCast_emod, Int.toNat_of_nonneg h0]
    have hd : ((2 ^ k : Nat) : Int) ∣ 2305843009213693952 := by
      have := Int.natCast_dvd_natCast.mpr hk'; simpa using this
    rw [Int.emod_emod_of_dvd a hd]; simp
  rw [e]
  have hp' : (0 : Int) < 2 ^ k := by exact_mod_cast hp
  have hle' : (2 : Int) ^ k ≤ 2 ^ 60 := by exact_mod_cast hle
  have := Int.emod_nonneg a (Int.ne_of_gt hp')
  have := Int.emod_lt_of_pos a hp'
  exact wrap_id _ (by omega) (by omega)

theorem and26 (a : Int) : aFxAndInt a 67108863 = a % 2 ^ 26 := and_pow a 26 (by decide)
theorem and52 (a : Int) : aFxAndInt a 4503599627370495 = a % 2 ^ 52 := and_pow a 52 (by decide)
theorem and48 (a : Int) : aFxAndInt a 281474976710655 = a % 2 ^ 48 := and_pow a 48 (by decide)
theorem and1 (a : Int) : aFxAndInt a 1 = a % 2 := and_pow a 1 (by decide)

private theorem pow_quot_range (a : Int) (k : Nat) (h1 : -(2 ^ 60 : Int) ≤ a) (h2 : a < 2 ^ 60) :
    -(2 ^ 60 : Int) ≤ a / 2 ^ k ∧ a / 2 ^ k < 2 ^ 60 := by
  have hp : (0 : Int) < 2 ^ k := Int.pow_pos (by decide)
  have hm : (0 : Int) ≤ 2 ^ 60 * (2 ^ k - 1) := Int.mul_nonneg (by decide) (by omega)
  constructor
  · apply Int.le_ediv_of_mul_le hp
    have : -(2 ^ 60 : Int) * 2 ^ k = -(2 ^ 60) - 2 ^ 60 * (2 ^ k - 1) := by
      rw [Int.mul_sub, Int.neg_mul, Int.mul_one]; omega
    omega
  · apply Int.ediv_lt_of_lt_mul hp
    have : (2 ^ 60 : Int) * 2 ^ k = 2 ^ 60 + 2 ^ 60 * (2 ^ k - 1) := by
      rw [Int.mul_sub, Int.mul_one]; omega
    omega

theorem shr_pow (a : Int) (k : Nat) (hk : k < 64) (h1 : -(2 ^ 60 : Int) ≤ a) (h2 : a < 2 ^ 60) :
    aFxShrInt a k = a / 2 ^ k := by
  change aFxWrap (Int.fdiv (aFxWrap a) (2 ^ (aFxWrap (k : Int) % 64).toNat)) = a / 2 ^ k
  have hq := pow_quot_range a k h1 h2
  rw [wrap_id (k : Int) (by omega) (by omega), Int.emod_eq_of_lt (by omega) (by omega), wrap_id a h1 h2,
    Int.fdiv_eq_ediv_of_nonneg _ (Int.le_of_lt (Int.pow_pos (by decide)))]
  simp only [Int.toNat_natCast]
  exact wrap_id _ hq.1 hq.2

theorem shr52 (a : Int) (h1 : -(2 ^ 60 : Int) ≤ a) (h2 : a < 2 ^ 60) : aFxShrInt a 52 = a / 2 ^ 52 :=
  shr_pow a 52 (by decide) h1 h2
theorem shr48 (a : Int) (h1 : -(2 ^ 60 : Int) ≤ a) (h2 : a < 2 ^ 60) : aFxShrInt a 48 = a / 2 ^ 48 :=
  shr_pow a 48 (by decide) h1 h2

theorem shl_pow (x : Int) (k : Nat) (hk : k < 64) (h1 : -(2 ^ 60 : Int) ≤ x * 2 ^ k) (h2 : x * 2 ^ k < 2 ^ 60) :
    aFxShlInt x k = x * 2 ^ k := by
  change aFxWrap (Int.ofNat ((x % 2305843009213693952).toNat <<< (aFxWrap (k : Int) % 64).toNat)) = _
  rw [wrap_id (k : Int) (by omega) (by omega), Int.emod_eq_of_lt (a := (k : Int)) (b := 64) (by omega) (by omega),
    Nat.shiftLeft_eq]
  simp only [Int.toNat_natCast]
  have h0 : 0 ≤ x % 2305843009213693952 := Int.emod_nonneg _ (by decide)
  rw [Int.ofNat_eq_natCast, Int.natCast_mul, Int.toNat_of_nonneg h0, Int.natCast_pow]
  have hc : (x % 2305843009213693952 * ((2 : Nat) : Int) ^ k) % 2305843009213693952
      = (x * 2 ^ k) % 2305843009213693952 := by
    rw [Int.mul_emod, Int.emod_emod, ← Int.mul_emod]; rfl
  have hw : ∀ y z : Int, y % 2305843009213693952 = z % 2305843009213693952 → aFxWrap y = aFxWrap z := by
    intro y z h
    show (if y % 2305843009213693952 ≥ 1152921504606846976 then y % 2305843009213693952 - 2305843009213693952
      else y % 2305843009213693952) = (if z % 2305843009213693952 ≥ 1152921504606846976 then
      z % 2305843009213693952 - 2305843009213693952 else z % 2305843009213693952)
    rw [h]
  rw [hw _ _ hc, wrap_id _ h1 h2]

theorem shl44 (x : Int) (h1 : -(2 ^ 60 : Int) ≤ x * 2 ^ 44) (h2 : x * 2 ^ 44 < 2 ^ 60) :
    aFxShlInt x 44 = x * 2 ^ 44 := shl_pow x 44 (by decide) h1 h2

theorem add_eq (a b : Int) (ha1 : -(2 ^ 60 : Int) ≤ a) (ha2 : a < 2 ^ 60) (hb1 : -(2 ^ 60 : Int) ≤ b)
    (hb2 : b < 2 ^ 60) (h1 : -(2 ^ 60 : Int) ≤ a + b) (h2 : a + b < 2 ^ 60) : aFxAddInt a b = a + b := by
  unfold aFxAddInt; rw [wrap_id a ha1 ha2, wrap_id b hb1 hb2, wrap_id _ h1 h2]

theorem sub_eq (a b : Int) (ha1 : -(2 ^ 60 : Int) ≤ a) (ha2 : a < 2 ^ 60) (hb1 : -(2 ^ 60 : Int) ≤ b)
    (hb2 : b < 2 ^ 60) (h1 : -(2 ^ 60 : Int) ≤ a - b) (h2 : a - b < 2 ^ 60) : aFxSubInt a b = a - b := by
  unfold aFxSubInt; rw [wrap_id a ha1 ha2, wrap_id b hb1 hb2, wrap_id _ h1 h2]
theorem shl36 (x : Int) (h1 : -(2 ^ 60 : Int) ≤ x * 2 ^ 36) (h2 : x * 2 ^ 36 < 2 ^ 60) :
    aFxShlInt x 36 = x * 2 ^ 36 := shl_pow x 36 (by decide) h1 h2
theorem shl16 (x : Int) (h1 : -(2 ^ 60 : Int) ≤ x * 2 ^ 16) (h2 : x * 2 ^ 16 < 2 ^ 60) :
    aFxShlInt x 16 = x * 2 ^ 16 := shl_pow x 16 (by decide) h1 h2

def val5 (l0 l1 l2 l3 l4 : Int) : Int := l0 + 2 ^ 52 * l1 + 2 ^ 104 * l2 + 2 ^ 156 * l3 + 2 ^ 208 * l4
def P : Int := 2 ^ 256 - 2 ^ 224 + 2 ^ 192 + 2 ^ 96 - 1

def value (a : Xalmv1) : Int := val5 a.v0 a.v1 a.v2 a.v3 a.v4

def digit (a : Int) : Prop := 0 ≤ a ∧ a < 2 ^ 52

def normal (a : Xalmv1) : Prop := digit a.v0 ∧ digit a.v1 ∧ digit a.v2 ∧ digit a.v3 ∧ digit a.v4

theorem fe_wide_spec (l0 l1 l2 l3 l4 : Int)
    (h0 : -(2 ^ 58 : Int) < l0 ∧ l0 < 2 ^ 58) (h1 : -(2 ^ 58 : Int) < l1 ∧ l1 < 2 ^ 58)
    (h2 : -(2 ^ 58 : Int) < l2 ∧ l2 < 2 ^ 58) (h3 : -(2 ^ 58 : Int) < l3 ∧ l3 < 2 ^ 58)
    (h4 : -(2 ^ 58 : Int) < l4 ∧ l4 < 2 ^ 58)
    (hv : 0 ≤ val5 l0 l1 l2 l3 l4 ∧ val5 l0 l1 l2 l3 l4 < 2 ^ 261) :
    let r := fe_wide_typed l0 l1 l2 l3 l4
    normal r ∧ 0 ≤ value r ∧ value r < 2 * P ∧
    ∃ q, 0 ≤ q ∧ q < 32 ∧ value r = val5 l0 l1 l2 l3 l4 - q * P := by
  dsimp only
  generalize hr : fe_wide_typed l0 l1 l2 l3 l4 = r
  unfold fe_wide_typed at hr
  extract_lets m c1 c2 c3 c4 h d0 d1 d2 d3 d4 at hr
  unfold value at ⊢
  unfold val5 at hv ⊢
  have ec1 : c1 = l1 + l0 / 2 ^ 52 := by
    show aFxAddInt l1 (aFxShrInt l0 52) = _
    rw [shr52 _ (by omega) (by omega), add_eq _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  clear_value c1
  have ec2 : c2 = l2 + c1 / 2 ^ 52 := by
    show aFxAddInt l2 (aFxShrInt c1 52) = _
    rw [shr52 _ (by omega) (by omega), add_eq _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  clear_value c2
  have ec3 : c3 = l3 + c2 / 2 ^ 52 := by
    show aFxAddInt l3 (aFxShrInt c2 52) = _
    rw [shr52 _ (by omega) (by omega), add_eq _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  clear_value c3
  have ec4 : c4 = l4 + c3 / 2 ^ 52 := by
    show aFxAddInt l4 (aFxShrInt c3 52) = _
    rw [shr52 _ (by omega) (by omega), add_eq _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  clear_value c4
  have eh : h = c4 / 2 ^ 48 := by
    show aFxShrInt c4 48 = _
    rw [shr48 _ (by omega) (by omega)]
  clear_value h
  have hh : 0 ≤ h ∧ h < 32 := by omega
  have ed0 : d0 = l0 % 2 ^ 52 + h := by
    show aFxAddInt (aFxAndInt l0 4503599627370495) h = _
    rw [and52, add_eq _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  clear_value d0
  have ed1 : d1 = c1 % 2 ^ 52 - h * 2 ^ 44 + d0 / 2 ^ 52 := by
    show aFxAddInt (aFxSubInt (aFxAndInt c1 4503599627370495) (aFxShlInt h 44)) (aFxShrInt d0 52) = _
    rw [and52, shl44 _ (by omega) (by omega), shr52 _ (by omega) (by omega),
      sub_eq _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_eq _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  clear_value d1
  have ed2 : d2 = c2 % 2 ^ 52 + d1 / 2 ^ 52 := by
    show aFxAddInt (aFxAndInt c2 4503599627370495) (aFxShrInt d1 52) = _
    rw [and52, shr52 _ (by omega) (by omega), add_eq _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  clear_value d2
  have ed3 : d3 = c3 % 2 ^ 52 - h * 2 ^ 36 + d2 / 2 ^ 52 := by
    show aFxAddInt (aFxSubInt (aFxAndInt c3 4503599627370495) (aFxShlInt h 36)) (aFxShrInt d2 52) = _
    rw [and52, shl36 _ (by omega) (by omega), shr52 _ (by omega) (by omega),
      sub_eq _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_eq _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  clear_value d3
  have ed4 : d4 = c4 % 2 ^ 48 + h * 2 ^ 16 + d3 / 2 ^ 52 := by
    show aFxAddInt (aFxAddInt (aFxAndInt c4 281474976710655) (aFxShlInt h 16)) (aFxShrInt d3 52) = _
    rw [and48, shl16 _ (by omega) (by omega), shr52 _ (by omega) (by omega),
      add_eq (c4 % 2 ^ 48) _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega),
      add_eq _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  clear_value d4
  subst hr
  have em : m = 4503599627370495 := rfl
  simp only [em, and52, normal, digit]
  unfold P
  refine ⟨?_, ?_, ?_, h, hh.1, hh.2, ?_⟩ <;> omega

abbrev N : Int := 115792089210356248762697446949407573529996955224135760342422259061068512044369

private theorem wide_mod (a b c d e : Int)
    (ha : -(2 ^ 58 : Int) < a ∧ a < 2 ^ 58) (hb : -(2 ^ 58 : Int) < b ∧ b < 2 ^ 58)
    (hc : -(2 ^ 58 : Int) < c ∧ c < 2 ^ 58) (hd : -(2 ^ 58 : Int) < d ∧ d < 2 ^ 58)
    (he : -(2 ^ 58 : Int) < e ∧ e < 2 ^ 58) (hv : 0 ≤ val5 a b c d e ∧ val5 a b c d e < 2 ^ 261) :
    normal (fe_wide_typed a b c d e) ∧ value (fe_wide_typed a b c d e) < 2 * P ∧
    value (fe_wide_typed a b c d e) % P = val5 a b c d e % P := by
  obtain ⟨hn, _, hr, q, _, _, h⟩ := fe_wide_spec a b c d e ha hb hc hd he hv
  exact ⟨hn, hr, by rw [h, Int.sub_mul_emod_self_right]⟩

theorem fe_add_mod (a b : Xalmv1) (ha : normal a) (hb : normal b)
    (hav : value a < 2 * P) (hbv : value b < 2 * P) :
    let c := fe_add_typed a.v0 a.v1 a.v2 a.v3 a.v4 b.v0 b.v1 b.v2 b.v3 b.v4
    normal c ∧ value c < 2 * P ∧ value c % P = (value a + value b) % P := by
  dsimp only
  unfold normal digit at ha hb
  unfold fe_add_typed
  simp (disch := omega) only [add_eq]
  unfold value at hav hbv ⊢
  have he : val5 (a.v0 + b.v0) (a.v1 + b.v1) (a.v2 + b.v2) (a.v3 + b.v3) (a.v4 + b.v4) =
      val5 a.v0 a.v1 a.v2 a.v3 a.v4 + val5 b.v0 b.v1 b.v2 b.v3 b.v4 := by unfold val5; omega
  rw [← he]
  apply wide_mod <;> (unfold val5 P at *; omega)

theorem fe_sub_mod (a b : Xalmv1) (ha : normal a) (hb : normal b)
    (hav : value a < 2 * P) (hbv : value b < 2 * P) :
    let c := fe_sub_typed a.v0 a.v1 a.v2 a.v3 a.v4 b.v0 b.v1 b.v2 b.v3 b.v4
    normal c ∧ value c < 2 * P ∧ value c % P = (value a - value b) % P := by
  dsimp only
  unfold normal digit at ha hb
  unfold fe_sub_typed
  simp (disch := omega) only [sub_eq, add_eq]
  have he : val5 (a.v0 - b.v0 + 4503599627370494) (a.v1 - b.v1 + 35184372088831)
      (a.v2 - b.v2) (a.v3 - b.v3 + 137438953472) (a.v4 - b.v4 + 562949953290240) =
      value a - value b + 2 * P := by unfold value val5 P; omega
  have h := wide_mod (a.v0 - b.v0 + 4503599627370494) (a.v1 - b.v1 + 35184372088831)
      (a.v2 - b.v2) (a.v3 - b.v3 + 137438953472) (a.v4 - b.v4 + 562949953290240)
      (by omega) (by omega) (by omega) (by omega) (by omega)
      (by rw [he]; unfold value val5 P at *; omega)
  rw [he, Int.add_mul_emod_self_right] at h
  exact h

theorem fe_neg_mod (a : Xalmv1) (ha : normal a) (hv : value a < 2 * P) :
    let c := fe_neg_typed a.v0 a.v1 a.v2 a.v3 a.v4
    normal c ∧ value c < 2 * P ∧ value c % P = (-value a) % P := by
  dsimp only
  unfold normal digit at ha
  unfold fe_neg_typed
  simp (disch := omega) only [sub_eq]
  have he : val5 (4503599627370494 - a.v0) (35184372088831 - a.v1) (0 - a.v2)
      (137438953472 - a.v3) (562949953290240 - a.v4) = -value a + 2 * P := by
    unfold value val5 P; omega
  have h := wide_mod (4503599627370494 - a.v0) (35184372088831 - a.v1) (0 - a.v2)
      (137438953472 - a.v3) (562949953290240 - a.v4)
      (by omega) (by omega) (by omega) (by omega) (by omega)
      (by rw [he]; unfold value val5 P at *; omega)
  rw [he, Int.add_mul_emod_self_right] at h
  exact h

theorem borrow_div (x : Int) (h : -2 ^ 52 ≤ x ∧ x < 2 ^ 52) :
    borrow52_typed x = -(x / 2 ^ 52) := by
  unfold borrow52_typed
  rw [shr52 _ (by omega) (by omega), and1]
  omega

theorem borrow_spec (x : Int) (h : -2 ^ 52 ≤ x ∧ x < 2 ^ 52) :
    borrow52_typed x = if x < 0 then 1 else 0 := by
  rw [borrow_div x h]
  split <;> omega

theorem borrow_step (x y b : Int) (hx : digit x) (hy : digit y) (hb : 0 ≤ b ∧ b ≤ 1) :
    let r := aFxSubInt (aFxSubInt x y) b
    let c := borrow52_typed r
    digit (aFxAndInt r 4503599627370495) ∧ 0 ≤ c ∧ c ≤ 1 ∧
    aFxAndInt r 4503599627370495 - 2 ^ 52 * c = x - y - b := by
  unfold digit at hx hy ⊢
  simp (disch := omega) only [sub_eq, and52, borrow_div]
  omega

def fix (a : Int) : Prop := -(2 ^ 60 : Int) ≤ a ∧ a < 2 ^ 60
private def residue (a : Int) : Nat := (a % 2305843009213693952).toNat

private theorem residue_lt (a : Int) : residue a < 2 ^ 61 := by
  unfold residue; omega

private theorem wrap_spec (a : Int) : aFxWrap a =
    (if a % 2305843009213693952 ≥ 1152921504606846976 then
      a % 2305843009213693952 - 2305843009213693952 else a % 2305843009213693952) := rfl

private theorem wrap_residue (a : Int) (ha : fix a) : aFxWrap (Int.ofNat (residue a)) = a := by
  unfold residue
  rw [Int.ofNat_eq_natCast, Int.toNat_of_nonneg (Int.emod_nonneg _ (by decide)), wrap_spec, Int.emod_emod]
  unfold fix at ha
  split <;> omega

private theorem residue_wrap (a : Nat) (ha : a < 2 ^ 61) : residue (aFxWrap (Int.ofNat a)) = a := by
  unfold residue
  rw [Int.ofNat_eq_natCast, wrap_spec]
  split <;> omega

private theorem xor_residue (a b : Int) : residue (aFxXorInt a b) = residue a ^^^ residue b :=
  residue_wrap _ (Nat.xor_lt_two_pow (residue_lt _) (residue_lt _))

private theorem and_zero (a : Int) : aFxAndInt 0 a = 0 := by
  change aFxWrap (Int.ofNat (0 &&& residue a)) = 0
  rw [Nat.zero_and]; decide

private theorem and_ones (a : Int) (ha : fix a) : aFxAndInt (-1) a = a := by
  change aFxWrap (Int.ofNat ((2 ^ 61 - 1) &&& residue a)) = a
  rw [Nat.and_comm, Nat.and_two_pow_sub_one_eq_mod, Nat.mod_eq_of_lt (residue_lt a), wrap_residue a ha]

private theorem wrap_fix (a : Int) : fix (aFxWrap a) := by
  unfold fix
  rw [wrap_spec]
  split <;> omega

theorem ct_sel_zero (a b : Int) (ha : fix a) : ct_sel_typed 0 a b = a := by
  rw [ct_sel_typed, and_zero]
  change aFxWrap (Int.ofNat (residue a ^^^ 0)) = a
  rw [Nat.xor_zero, wrap_residue a ha]

theorem ct_sel_ones (a b : Int) (hb : fix b) : ct_sel_typed (-1) a b = b := by
  have h : fix (aFxXorInt a b) := wrap_fix _
  rw [ct_sel_typed, and_ones _ h]
  change aFxWrap (Int.ofNat (residue a ^^^ residue (aFxXorInt a b))) = b
  rw [xor_residue, ← Nat.xor_assoc, Nat.xor_self, Nat.zero_xor, wrap_residue b hb]

private theorem isFix_of_fix (a : Int) (ha : fix a) : aIsFix a = true := by
  unfold fix at ha
  simp only [aIsFix, aFxHalf, decide_eq_true_eq]
  omega

private theorem in61_of_fix (a : Int) (ha : fix a) : aIn61 (AVal.int a) = true := by
  unfold fix at ha
  simp only [aIn61, decide_eq_true_eq]
  omega

private theorem xor_aval (a b : Int) (ha : fix a) (hb : fix b) :
    aFxXor (.int a) (.int b) = .int (aFxXorInt a b) := by
  simp only [aFxXor, isFix_of_fix _ ha, isFix_of_fix _ hb, Bool.true_and, ite_true]

private theorem and_aval (a b : Int) (ha : fix a) (hb : fix b) :
    aFxAnd (.int a) (.int b) = .int (aFxAndInt a b) := by
  simp only [aFxAnd, isFix_of_fix _ ha, isFix_of_fix _ hb, Bool.true_and, ite_true]

theorem ct_sel_aval (k a b : Int) (hk : fix k) (ha : fix a) (hb : fix b) :
    ct_sel (.int k) (.int a) (.int b) = .int (ct_sel_typed k a b) := by
  have hx : fix (aFxXorInt a b) := wrap_fix _
  have hm : fix (aFxAndInt k (aFxXorInt a b)) := wrap_fix _
  have hy : fix (ct_sel_typed k a b) := wrap_fix _
  unfold ct_sel
  simp only [aGuard, in61_of_fix _ hk, in61_of_fix _ ha, in61_of_fix _ hb, ite_true]
  rw [xor_aval _ _ ha hb, and_aval _ _ hk hx, xor_aval _ _ ha hm]
  exact ite_eq_left (in61_of_fix _ hy)

theorem ct_swap (a b k : Int) (ha : fix a) (hb : fix b) (hk : k = 0 ∨ k = -1) :
    (ct_sel_typed k a b, ct_sel_typed k b a) = if k = 0 then (a, b) else (b, a) := by
  rcases hk with rfl | rfl
  · rw [ct_sel_zero _ _ ha, ct_sel_zero _ _ hb]; rfl
  · rw [ct_sel_ones _ _ hb, ct_sel_ones _ _ ha]; rfl

theorem field_sel_zero (a b : Xalmv1) (ha : normal a) :
    p256_fe_cond_sel_typed 0 a.v0 a.v1 a.v2 a.v3 a.v4 b.v0 b.v1 b.v2 b.v3 b.v4 = a := by
  unfold normal digit at ha
  cases a
  dsimp only at ha
  simp (disch := unfold fix; omega) only [p256_fe_cond_sel_typed, fe_csel_typed, ct_sel_zero]

theorem field_sel_ones (a b : Xalmv1) (hb : normal b) :
    p256_fe_cond_sel_typed (-1) a.v0 a.v1 a.v2 a.v3 a.v4 b.v0 b.v1 b.v2 b.v3 b.v4 = b := by
  unfold normal digit at hb
  cases b
  dsimp only at hb
  simp (disch := unfold fix; omega) only [p256_fe_cond_sel_typed, fe_csel_typed, ct_sel_ones]

/-! A shared arithmetic description of the two live five-digit subtraction chains. -/
private def difference (x y b : Int) : Int := aFxSubInt (aFxSubInt x y) b

private def sub5 (a m : Xalmv1) : Xalmv1 × Int :=
  let r0 := aFxSubInt a.v0 m.v0
  let b0 := borrow52_typed r0
  let r1 := difference a.v1 m.v1 b0
  let b1 := borrow52_typed r1
  let r2 := aFxSubInt (if m.v2 = 0 then a.v2 else aFxSubInt a.v2 m.v2) b1
  let b2 := borrow52_typed r2
  let r3 := difference a.v3 m.v3 b2
  let b3 := borrow52_typed r3
  let r4 := difference a.v4 m.v4 b3
  let b4 := borrow52_typed r4
  (⟨aFxAndInt r0 m52_typed, aFxAndInt r1 m52_typed, aFxAndInt r2 m52_typed,
    aFxAndInt r3 m52_typed, aFxAndInt r4 m52_typed⟩, b4)

private theorem sub5_exact (a m : Xalmv1) (ha : normal a) (hm : normal m) :
    let (s, b) := sub5 a m
    normal s ∧ (0 ≤ b ∧ b ≤ 1) ∧ value s - 2 ^ 260 * b = value a - value m := by
  obtain ⟨ha0, ha1, ha2, ha3, ha4⟩ := ha
  obtain ⟨hm0, hm1, hm2, hm3, hm4⟩ := hm
  unfold sub5
  extract_lets r0 b0 r1 b1 r2 b2 r3 b3 r4 b4
  have h0 := borrow_step a.v0 m.v0 0 ha0 hm0 (by decide)
  have hr0 : aFxSubInt (aFxSubInt a.v0 m.v0) 0 = aFxSubInt a.v0 m.v0 := by
    unfold digit at ha0 hm0
    simp (disch := omega) only [sub_eq, Int.sub_zero]
  dsimp only at h0
  rw [hr0] at h0
  change digit (aFxAndInt r0 4503599627370495) ∧ 0 ≤ b0 ∧ b0 ≤ 1 ∧
    aFxAndInt r0 4503599627370495 - 2 ^ 52 * b0 = a.v0 - m.v0 - 0 at h0
  clear_value r0 b0
  have h1 := borrow_step a.v1 m.v1 b0 ha1 hm1 ⟨h0.2.1, h0.2.2.1⟩
  change digit (aFxAndInt r1 4503599627370495) ∧ 0 ≤ b1 ∧ b1 ≤ 1 ∧
    aFxAndInt r1 4503599627370495 - 2 ^ 52 * b1 = a.v1 - m.v1 - b0 at h1
  clear_value r1 b1
  have h2 := borrow_step a.v2 m.v2 b1 ha2 hm2 ⟨h1.2.1, h1.2.2.1⟩
  have hr2 : aFxSubInt a.v2 m.v2 = if m.v2 = 0 then a.v2 else aFxSubInt a.v2 m.v2 := by
    split
    · rename_i hz
      unfold digit at ha2
      simp (disch := omega) only [hz, sub_eq, Int.sub_zero]
    · rfl
  dsimp only at h2
  rw [hr2] at h2
  change digit (aFxAndInt r2 4503599627370495) ∧ 0 ≤ b2 ∧ b2 ≤ 1 ∧
    aFxAndInt r2 4503599627370495 - 2 ^ 52 * b2 = a.v2 - m.v2 - b1 at h2
  clear_value r2 b2
  have h3 := borrow_step a.v3 m.v3 b2 ha3 hm3 ⟨h2.2.1, h2.2.2.1⟩
  change digit (aFxAndInt r3 4503599627370495) ∧ 0 ≤ b3 ∧ b3 ≤ 1 ∧
    aFxAndInt r3 4503599627370495 - 2 ^ 52 * b3 = a.v3 - m.v3 - b2 at h3
  clear_value r3 b3
  have h4 := borrow_step a.v4 m.v4 b3 ha4 hm4 ⟨h3.2.1, h3.2.2.1⟩
  change digit (aFxAndInt r4 4503599627370495) ∧ 0 ≤ b4 ∧ b4 ≤ 1 ∧
    aFxAndInt r4 4503599627370495 - 2 ^ 52 * b4 = a.v4 - m.v4 - b3 at h4
  clear_value r4 b4
  refine ⟨⟨h0.1, h1.1, h2.1, h3.1, h4.1⟩, ⟨h4.2.1, h4.2.2.1⟩, ?_⟩
  simp only [value, val5, m52_typed]
  omega

private def subtractOnce (a m : Xalmv1) : Xalmv1 :=
  let (s, b) := sub5 a m
  let k := aFxSubInt 0 (borrow52_typed (aFxSubInt 0 b))
  fe_csel_typed k s.v0 s.v1 s.v2 s.v3 s.v4 a.v0 a.v1 a.v2 a.v3 a.v4

private theorem val_bounds (a : Xalmv1) (ha : normal a) : 0 ≤ value a ∧ value a < 2 ^ 260 := by
  unfold normal digit at ha
  unfold value val5
  omega

private theorem subtractOnce_exact (a m : Xalmv1) (ha : normal a) (hm : normal m)
    (hav : value a < 2 * value m) :
    normal (subtractOnce a m) ∧ value (subtractOnce a m) = value a % value m := by
  have hs := sub5_exact a m ha hm
  unfold subtractOnce
  generalize he : sub5 a m = p at hs ⊢
  obtain ⟨s, b⟩ := p
  obtain ⟨hs, hb, hv⟩ := hs
  have hsVal := val_bounds s hs
  have haVal := val_bounds a ha
  have hb' : b = 0 ∨ b = 1 := by omega
  rcases hb' with rfl | rfl
  · have hk : aFxSubInt 0 (borrow52_typed (aFxSubInt 0 0)) = 0 := by decide
    dsimp only
    rw [hk]
    change normal (p256_fe_cond_sel_typed 0 s.v0 s.v1 s.v2 s.v3 s.v4 a.v0 a.v1 a.v2 a.v3 a.v4) ∧
      value (p256_fe_cond_sel_typed 0 s.v0 s.v1 s.v2 s.v3 s.v4 a.v0 a.v1 a.v2 a.v3 a.v4) = value a % value m
    rw [field_sel_zero _ _ hs]
    refine ⟨hs, ?_⟩
    have h : value s = value a - value m := by omega
    calc
      value s = value a - value m := h
      _ = (value a - value m) % value m := (Int.emod_eq_of_lt (by omega) (by omega)).symm
      _ = value a % value m := by
        simpa only [Int.one_mul] using Int.sub_mul_emod_self_right (value a) 1 (value m)
  · have hk : aFxSubInt 0 (borrow52_typed (aFxSubInt 0 1)) = -1 := by decide
    dsimp only
    rw [hk]
    change normal (p256_fe_cond_sel_typed (-1) s.v0 s.v1 s.v2 s.v3 s.v4 a.v0 a.v1 a.v2 a.v3 a.v4) ∧
      value (p256_fe_cond_sel_typed (-1) s.v0 s.v1 s.v2 s.v3 s.v4 a.v0 a.v1 a.v2 a.v3 a.v4) = value a % value m
    rw [field_sel_ones _ _ ha, Int.emod_eq_of_lt haVal.1 (by omega)]
    exact ⟨ha, rfl⟩

private def pLimbs : Xalmv1 := ⟨4503599627370495, 17592186044415, 0, 68719476736, 281474976645120⟩
private def nLimbs : Xalmv1 := ⟨2756213597218129, 3054930678533947, 4503599622973178, 68719476735, 281474976645120⟩

theorem fe_canon_spec (a : Xalmv1) (ha : normal a) (hv : value a < 2 * P) :
    let b := fe_canon_typed a.v0 a.v1 a.v2 a.v3 a.v4
    normal b ∧ value b = value a % P := by
  dsimp only
  have h : value pLimbs = P := by decide
  have hf : fe_canon_typed a.v0 a.v1 a.v2 a.v3 a.v4 = subtractOnce a pLimbs := by
    simp only [fe_canon_typed, fe_sub_p_if_ge_typed, subtractOnce, sub5, difference, fe_csel_typed, pLimbs,
      ite_true]
  rw [hf, ← h]
  exact subtractOnce_exact a pLimbs ha (by unfold normal digit; decide) (by simpa only [h])

theorem scalar_reduce_spec (a : Xalmv1) (ha : normal a) (hv : value a < 2 * N) :
    let b := sn_reduce_typed a.v0 a.v1 a.v2 a.v3 a.v4
    normal b ∧ value b = value a % N := by
  dsimp only
  have h : value nLimbs = N := by decide
  have hf : sn_reduce_typed a.v0 a.v1 a.v2 a.v3 a.v4 = subtractOnce a nLimbs := by
    simp only [sn_reduce_typed, sn_sub_n_if_ge_typed, subtractOnce, sub5, difference, fe_csel_typed, nLimbs,
      Int.reduceEq, ite_false]
  rw [hf, ← h]
  exact subtractOnce_exact a nLimbs ha (by unfold normal digit; decide) (by simpa only [h])

theorem scalar_reduce_range (a : Xalmv1) (ha : normal a) (hv : value a < 2 ^ 256) :
    let b := value (sn_reduce_typed a.v0 a.v1 a.v2 a.v3 a.v4)
    0 ≤ b ∧ b < N := by
  dsimp only
  rw [(scalar_reduce_spec a ha (by unfold N; omega)).2]
  exact ⟨Int.emod_nonneg _ (by decide), Int.emod_lt_of_pos _ (by decide)⟩

theorem field_add_canonical (a b : Xalmv1) (ha : normal a) (hb : normal b)
    (hav : value a < P) (hbv : value b < P) :
    let c := p256_fe_add_typed a.v0 a.v1 a.v2 a.v3 a.v4 b.v0 b.v1 b.v2 b.v3 b.v4
    normal c ∧ value c = (value a + value b) % P := by
  have hp : 0 < P := by decide
  obtain ⟨hn, hr, he⟩ := fe_add_mod a b ha hb (by omega) (by omega)
  unfold p256_fe_add_typed
  exact (fe_canon_spec _ hn hr).imp_right (·.trans he)

theorem field_sub_canonical (a b : Xalmv1) (ha : normal a) (hb : normal b)
    (hav : value a < P) (hbv : value b < P) :
    let c := p256_fe_sub_typed a.v0 a.v1 a.v2 a.v3 a.v4 b.v0 b.v1 b.v2 b.v3 b.v4
    normal c ∧ value c = (value a - value b) % P := by
  have hp : 0 < P := by decide
  obtain ⟨hn, hr, he⟩ := fe_sub_mod a b ha hb (by omega) (by omega)
  unfold p256_fe_sub_typed
  exact (fe_canon_spec _ hn hr).imp_right (·.trans he)

theorem field_neg_canonical (a : Xalmv1) (ha : normal a) (hav : value a < P) :
    let c := p256_fe_neg_typed a.v0 a.v1 a.v2 a.v3 a.v4
    normal c ∧ value c = (-value a) % P := by
  have hp : 0 < P := by decide
  obtain ⟨hn, hr, he⟩ := fe_neg_mod a ha (by omega)
  unfold p256_fe_neg_typed
  exact (fe_canon_spec _ hn hr).imp_right (·.trans he)

theorem scalar_add_canonical (a b : Xalmv1) (ha : normal a) (hb : normal b)
    (hav : value a < N) (hbv : value b < N) :
    let c := p256_scalar_add_n_typed a.v0 a.v1 a.v2 a.v3 a.v4 b.v0 b.v1 b.v2 b.v3 b.v4
    normal c ∧ value c = (value a + value b) % N := by
  dsimp only
  unfold p256_scalar_add_n_typed sn_add_typed
  extract_lets m s0 s1 s2 s3 s4
  unfold normal digit at ha hb
  have e0 : s0 = a.v0 + b.v0 := by
    show aFxAddInt a.v0 b.v0 = _
    simp (disch := omega) only [add_eq]
  clear_value s0
  have e1 : s1 = a.v1 + b.v1 + s0 / 2 ^ 52 := by
    show aFxAddInt (aFxAddInt a.v1 b.v1) (aFxShrInt s0 52) = _
    simp (disch := omega) only [add_eq, shr52]
  clear_value s1
  have e2 : s2 = a.v2 + b.v2 + s1 / 2 ^ 52 := by
    show aFxAddInt (aFxAddInt a.v2 b.v2) (aFxShrInt s1 52) = _
    simp (disch := omega) only [add_eq, shr52]
  clear_value s2
  have e3 : s3 = a.v3 + b.v3 + s2 / 2 ^ 52 := by
    show aFxAddInt (aFxAddInt a.v3 b.v3) (aFxShrInt s2 52) = _
    simp (disch := omega) only [add_eq, shr52]
  clear_value s3
  have e4 : s4 = a.v4 + b.v4 + s3 / 2 ^ 52 := by
    show aFxAddInt (aFxAddInt a.v4 b.v4) (aFxShrInt s3 52) = _
    simp (disch := omega) only [add_eq, shr52]
  clear_value s4
  have hcarry : aFxShrInt s4 52 = 0 := by
    rw [shr52 _ (by omega) (by omega)]
    unfold value val5 N at hav hbv
    omega
  let s : Xalmv1 := ⟨s0 % 2 ^ 52, s1 % 2 ^ 52, s2 % 2 ^ 52, s3 % 2 ^ 52, s4 % 2 ^ 52⟩
  have hsn : normal s := by unfold s normal digit; dsimp only; omega
  have hsv : value s = value a + value b := by
    have ht : s4 / 2 ^ 52 = 0 := (shr52 _ (by omega) (by omega)).symm.trans hcarry
    unfold s value val5; dsimp only; omega
  have em : m = 4503599627370495 := rfl
  simp only [hcarry, em, and52]
  have h := scalar_reduce_spec s hsn (by rw [hsv]; omega)
  rw [hsv] at h
  exact h

/-- Montgomery radix 2^260, factored to stay below Lean's literal exponent threshold. -/
def R : Int := (2 ^ 130) ^ 2

/-- Inverse of the Montgomery radix modulo the P-256 field prime. -/
def RInv : Int := 0xfffffffe00000003fffffffd0000000200000001fffffffe000000030000000

theorem montgomery_one : value fe_one_typed = R % P := by decide

theorem field_montgomery_r2 : value fe_r2_typed = R ^ 2 % P := by decide

theorem scalar_montgomery_r2 : value sn_r2_typed = R ^ 2 % N := by decide

private abbrev B : Int := 67108864

private def eval26 : List Int → Int
  | [] => 0
  | x :: xs => x + B * eval26 xs

private def bounded (m : Int) : List Int → Prop
  | [] => True
  | x :: xs => (-m < x ∧ x < m) ∧ bounded m xs

private theorem bounded_mono {m n : Int} {xs : List Int} (h : bounded m xs) (hm : m ≤ n) :
    bounded n xs := by
  induction xs with
  | nil => trivial
  | cons x xs ih => exact ⟨⟨by have := h.1.1; omega, by have := h.1.2; omega⟩, ih h.2⟩

/-- Eliminate the low column using the signed radix-2^26 coefficients of P.
The operation order matches the extracted column updates. -/
private def fieldRound : List Int → Int × List Int
  | t :: c1 :: c2 :: c3 :: c4 :: c5 :: c6 :: c7 :: c8 :: c9 :: cs =>
    let q := aFxAndInt t 67108863
    (q, aFxAddInt c1 (aFxShrInt (aFxSubInt t q) 26) ::
      c2 :: aFxAddInt c3 (aFxShlInt q 18) :: c4 :: c5 :: c6 ::
      aFxAddInt c7 (aFxShlInt q 10) :: aFxSubInt c8 (aFxShlInt q 16) ::
      aFxAddInt c9 (aFxShlInt q 22) :: cs)
  | _ => (0, [])

private def fieldReduce : Nat → List Int → List Int
  | 0, cs => cs
  | n + 1, cs => fieldReduce n (fieldRound cs).2

private theorem shr26 (a : Int) (hl : -(2 ^ 60 : Int) ≤ a) (hh : a < 2 ^ 60) :
    aFxShrInt a 26 = a / B :=
  shr_pow a 26 (by decide) hl hh

private theorem shl10 (a : Int) (hl : -(2 ^ 60 : Int) ≤ a * 2 ^ 10)
    (hh : a * 2 ^ 10 < 2 ^ 60) : aFxShlInt a 10 = a * 2 ^ 10 :=
  shl_pow a 10 (by decide) hl hh

private theorem shl18 (a : Int) (hl : -(2 ^ 60 : Int) ≤ a * 2 ^ 18)
    (hh : a * 2 ^ 18 < 2 ^ 60) : aFxShlInt a 18 = a * 2 ^ 18 :=
  shl_pow a 18 (by decide) hl hh

private theorem shl22 (a : Int) (hl : -(2 ^ 60 : Int) ≤ a * 2 ^ 22)
    (hh : a * 2 ^ 22 < 2 ^ 60) : aFxShlInt a 22 = a * 2 ^ 22 :=
  shl_pow a 22 (by decide) hl hh

private theorem shl26 (a : Int) (hl : -(2 ^ 60 : Int) ≤ a * 2 ^ 26)
    (hh : a * 2 ^ 26 < 2 ^ 60) : aFxShlInt a 26 = a * 2 ^ 26 :=
  shl_pow a 26 (by decide) hl hh

private theorem fieldRound_spec (cs : List Int) (m : Int) (hl : 10 ≤ cs.length)
    (hm : 2 ^ 58 ≤ m ∧ m ≤ 2 ^ 58 + 10 * 2 ^ 49) (hc : bounded m cs) :
    let (q, ds) := fieldRound cs
    0 ≤ q ∧ q < B ∧ ds.length + 1 = cs.length ∧ bounded (m + 2 ^ 49) ds ∧
      B * eval26 ds = eval26 cs + q * P := by
  rcases cs with _ | ⟨t, cs⟩
  · simp at hl
  rcases cs with _ | ⟨c1, cs⟩
  · simp at hl
  rcases cs with _ | ⟨c2, cs⟩
  · simp at hl
  rcases cs with _ | ⟨c3, cs⟩
  · simp at hl
  rcases cs with _ | ⟨c4, cs⟩
  · simp at hl
  rcases cs with _ | ⟨c5, cs⟩
  · simp at hl
  rcases cs with _ | ⟨c6, cs⟩
  · simp at hl
  rcases cs with _ | ⟨c7, cs⟩
  · simp at hl
  rcases cs with _ | ⟨c8, cs⟩
  · simp at hl
  rcases cs with _ | ⟨c9, cs⟩
  · simp at hl
  simp only [bounded] at hc
  obtain ⟨ht, h1, h2, h3, h4, h5, h6, h7, h8, h9, htail⟩ := hc
  dsimp only [fieldRound]
  rw [and26]
  generalize hq : t % 2 ^ 26 = q
  have hq' : 0 ≤ q ∧ q < 2 ^ 26 := by omega
  simp (disch := omega) only [shl18, shl10, shl16, shl22, add_eq, sub_eq, shr26, B]
  have ht' : (t - q) / 67108864 = t / 67108864 := by rw [← hq]; omega
  rw [ht']
  refine ⟨by omega, by omega, rfl, ?_, ?_⟩
  · simp only [bounded]
    have htail' := bounded_mono htail (show m ≤ m + 2 ^ 49 by omega)
    exact ⟨⟨by omega, by omega⟩, ⟨by omega, by omega⟩, ⟨by omega, by omega⟩,
      ⟨by omega, by omega⟩, ⟨by omega, by omega⟩, ⟨by omega, by omega⟩,
      ⟨by omega, by omega⟩, ⟨by omega, by omega⟩, ⟨by omega, by omega⟩, htail'⟩
  · simp only [eval26, P, B]
    omega

private theorem fieldReduce_spec (n : Nat) (cs : List Int) (m : Int)
    (hl : cs.length = n + 10) (hm : 2 ^ 58 ≤ m)
    (hm' : m + (n : Int) * 2 ^ 49 ≤ 2 ^ 58 + 10 * 2 ^ 49) (hc : bounded m cs) :
    let ds := fieldReduce n cs
    ds.length = 10 ∧ bounded (2 ^ 58 + 10 * 2 ^ 49) ds ∧
      ∃ q, 0 ≤ q ∧ q < B ^ n ∧ B ^ n * eval26 ds = eval26 cs + q * P := by
  induction n generalizing cs m with
  | zero =>
    exact ⟨hl, bounded_mono hc (by omega), 0, by decide, by decide, by simp [fieldReduce]⟩
  | succ n ih =>
    generalize h : fieldRound cs = round
    obtain ⟨q, ds⟩ := round
    have hs := fieldRound_spec cs m (by omega) ⟨hm, by omega⟩ hc
    rw [h] at hs
    obtain ⟨hq0, hqB, hlen, hbound, hval⟩ := hs
    have hr := ih ds (m + 2 ^ 49) (by omega) (by omega) (by omega) hbound
    obtain ⟨hln, hb, q', hq'0, hq'B, hrec⟩ := hr
    simp only [fieldReduce, h, Int.pow_succ]
    refine ⟨hln, hb, q + B * q', by simp only [B]; omega, by simp only [B] at *; omega, ?_⟩
    calc
      B ^ n * B * eval26 (fieldReduce n ds) = B * (B ^ n * eval26 (fieldReduce n ds)) := by
        rw [Int.mul_left_comm B, Int.mul_assoc]
      _ = B * (eval26 ds + q' * P) := by rw [hrec]
      _ = eval26 cs + (q + B * q') * P := by
        rw [Int.mul_add, hval, Int.add_mul, Int.mul_assoc]
        exact Int.add_assoc _ _ _

/-- Propagate signed carries and keep the last column as an unmasked digit. -/
private def carry26 (x : Int) : List Int → List Int
  | [] => [x]
  | y :: ys => aFxAndInt x 67108863 :: carry26 (aFxAddInt y (aFxShrInt x 26)) ys

private def carried : List Int → Prop
  | [] | [_] => True
  | x :: y :: ys => (0 ≤ x ∧ x < B) ∧ carried (y :: ys)

private theorem carry26_spec (x : Int) (xs : List Int)
    (hx : -(2 ^ 59 : Int) < x ∧ x < 2 ^ 59)
    (hs : bounded (2 ^ 58 + 10 * 2 ^ 49) xs) :
    let ys := carry26 x xs
    ys.length = xs.length + 1 ∧ carried ys ∧ eval26 ys = eval26 (x :: xs) := by
  induction xs generalizing x with
  | nil => exact ⟨rfl, trivial, rfl⟩
  | cons y ys ih =>
    have hy := hs.1
    have hquot : -(2 ^ 33 : Int) ≤ x / B ∧ x / B < 2 ^ 33 := by simp only [B]; omega
    dsimp only [carry26]
    rw [and26, shr26 _ (by omega) (by omega), add_eq _ _ (by omega) (by omega)
      (by omega) (by omega) (by omega) (by omega)]
    obtain ⟨hl, hcarry, hv⟩ := ih (y + x / B) ⟨by omega, by omega⟩ hs.2
    refine ⟨by simp only [List.length_cons, hl], ?_, ?_⟩
    · cases ys <;> exact ⟨⟨by omega, by change _ % 67108864 < 67108864; omega⟩, hcarry⟩
    · simp only [eval26] at hv ⊢
      rw [hv]
      unfold B
      omega
private def pair26 (lo hi : Int) : Int := aFxOrInt lo (aFxShlInt hi 26)

private theorem pair26_spec (lo hi : Int) (hl : 0 ≤ lo ∧ lo < B) (hh : 0 ≤ hi ∧ hi < B) :
    pair26 lo hi = lo + B * hi := by
  unfold B at hl hh ⊢
  unfold pair26
  rw [shl26 _ (by omega) (by omega)]
  change aFxWrap (Int.ofNat ((lo % 2305843009213693952).toNat |||
    ((hi * 2 ^ 26) % 2305843009213693952).toNat)) = _
  rw [Int.emod_eq_of_lt hl.1 (by omega), Int.emod_eq_of_lt (by omega : 0 ≤ hi * 2 ^ 26) (by omega)]
  have hlo : lo.toNat < 2 ^ 26 := by omega
  have hhi : (hi * 2 ^ 26).toNat = hi.toNat <<< 26 := by
    rw [Nat.shiftLeft_eq, Int.toNat_mul hh.1 (by decide)]
    rfl
  rw [hhi, Nat.or_comm lo.toNat, ← Nat.shiftLeft_add_eq_or_of_lt hlo, Nat.shiftLeft_eq, Int.ofNat_eq_natCast,
    Int.natCast_add, Int.natCast_mul, Int.toNat_of_nonneg hh.1, Int.toNat_of_nonneg hl.1]
  exact (wrap_id _ (by omega) (by omega)).trans (by omega)

private def pack26 : List Int → Xalmv1
  | [d0, d1, d2, d3, d4, d5, d6, d7, d8, top] =>
    ⟨pair26 d0 d1, pair26 d2 d3, pair26 d4 d5, pair26 d6 d7, aFxAddInt d8 (aFxShlInt top 26)⟩
  | _ => ⟨0, 0, 0, 0, 0⟩

private theorem pack26_spec (ds : List Int) (hl : ds.length = 10) (hd : carried ds)
    (hv : 0 ≤ eval26 ds ∧ eval26 ds < 2 * P) :
    normal (pack26 ds) ∧ value (pack26 ds) = eval26 ds := by
  rcases ds with _ | ⟨d0, ds⟩
  · simp at hl
  rcases ds with _ | ⟨d1, ds⟩
  · simp at hl
  rcases ds with _ | ⟨d2, ds⟩
  · simp at hl
  rcases ds with _ | ⟨d3, ds⟩
  · simp at hl
  rcases ds with _ | ⟨d4, ds⟩
  · simp at hl
  rcases ds with _ | ⟨d5, ds⟩
  · simp at hl
  rcases ds with _ | ⟨d6, ds⟩
  · simp at hl
  rcases ds with _ | ⟨d7, ds⟩
  · simp at hl
  rcases ds with _ | ⟨d8, ds⟩
  · simp at hl
  rcases ds with _ | ⟨top, ds⟩
  · simp at hl
  have hnil : ds = [] := by simpa using hl
  subst ds
  simp only [carried, eval26, B, P] at hd hv
  obtain ⟨h0, h1, h2, h3, h4, h5, h6, h7, h8, _⟩ := hd
  have ht : 0 ≤ top ∧ top < 2 ^ 23 := ⟨by omega, by omega⟩
  simp only [pack26]
  rw [shl26 _ (by omega) (by omega), add_eq _ _ (by omega) (by omega) (by omega) (by omega)
    (by omega) (by omega)]
  simp (disch := (unfold B; omega)) only [pair26_spec]
  simp only [normal, digit, value, val5, eval26, B]
  omega

private def fieldFinish (cs : List Int) : Xalmv1 :=
  match fieldReduce 10 cs with
  | x :: xs => pack26 (carry26 x xs)
  | [] => ⟨0, 0, 0, 0, 0⟩

private theorem fieldFinish_spec (cs : List Int) (hl : cs.length = 20) (hc : bounded (2 ^ 58) cs)
    (hv : 0 ≤ eval26 cs ∧ eval26 cs < R * P) :
    let r := fieldFinish cs
    normal r ∧ 0 ≤ value r ∧ value r < 2 * P ∧
      ∃ q, 0 ≤ q ∧ q < R ∧ R * value r = eval26 cs + q * P := by
  have h := fieldReduce_spec 10 cs (2 ^ 58) hl (by decide) (by decide) hc
  generalize he : fieldReduce 10 cs = ds
  rw [he] at h
  obtain ⟨hdlen, hb, q, hq0, hqR, hred⟩ := h
  change q < R at hqR
  change R * eval26 ds = _ at hred
  have hval : 0 ≤ eval26 ds ∧ eval26 ds < 2 * P := by
    unfold R P at *
    omega
  cases ds with
  | nil => simp at hdlen
  | cons x xs =>
    obtain ⟨hlen, hcarried, hcarry⟩ := carry26_spec x xs ⟨by have := hb.1.1; omega,
      by have := hb.1.2; omega⟩ hb.2
    obtain ⟨hn, hp⟩ := pack26_spec (carry26 x xs) (hlen.trans hdlen) hcarried (by rwa [hcarry])
    simp only [fieldFinish, he]
    rw [hp, hcarry]
    exact ⟨hn, hval.1, hval.2, q, hq0, hqR, hred⟩
/-- The lazy field operands have nonnegative limbs below 2^53. Their total value is
bounded separately, so a carry from one limb into the next is permitted. -/
def lazyLimbs (a : Xalmv1) : Prop :=
  (0 ≤ a.v0 ∧ a.v0 < 2 ^ 53) ∧ (0 ≤ a.v1 ∧ a.v1 < 2 ^ 53) ∧
  (0 ≤ a.v2 ∧ a.v2 < 2 ^ 53) ∧ (0 ≤ a.v3 ∧ a.v3 < 2 ^ 53) ∧ (0 ≤ a.v4 ∧ a.v4 < 2 ^ 53)

private def split26 (a : Xalmv1) : List Int :=
  [aFxAndInt a.v0 67108863, aFxShrInt a.v0 26, aFxAndInt a.v1 67108863, aFxShrInt a.v1 26,
    aFxAndInt a.v2 67108863, aFxShrInt a.v2 26, aFxAndInt a.v3 67108863, aFxShrInt a.v3 26,
    aFxAndInt a.v4 67108863, aFxShrInt a.v4 26]

private theorem getD_range {ds : List Int} (h : ∀ d ∈ ds, 0 ≤ d ∧ d < 2 ^ 27) (i : Nat) :
    0 ≤ ds.getD i 0 ∧ ds.getD i 0 < 2 ^ 27 := by
  rw [List.getD_eq_getElem?_getD]
  cases he : ds[i]? with
  | none => decide
  | some d => exact h d (List.mem_of_getElem? he)

private theorem split26_spec (a : Xalmv1) (ha : lazyLimbs a) :
    (∀ i, 0 ≤ (split26 a).getD i 0 ∧ (split26 a).getD i 0 < 2 ^ 27) ∧
      eval26 (split26 a) = value a := by
  unfold lazyLimbs at ha
  simp (disch := omega) only [split26, and26, shr26, B]
  constructor
  · intro i
    apply getD_range
    simp
    omega
  · simp only [eval26, value, val5, B]
    omega

/-- Descending first indices give the extraction's right-associated column sums.
A square uses one term for each unordered pair. -/
private def columnPairs (square : Bool) (k : Nat) : List (Nat × Nat) :=
  let hi := if square then k / 2 else min k 9
  ((List.range' (k - 9) (hi + 1 - (k - 9))).reverse).map (fun i => (i, k - i))

private def sumColumn (add : Int → Int → Int) (term : Nat → Nat → Int) : List (Nat × Nat) → Int
  | [] => 0
  | [(i, j)] => term i j
  | (i, j) :: p :: ps => add (term i j) (sumColumn add term (p :: ps))

private def columns (add : Int → Int → Int) (term : Nat → Nat → Int) (square : Bool) : List Int :=
  ((List.range 19).map fun k => sumColumn add term (columnPairs square k)) ++ [0]

private def termFx (xs ys : List Int) (square : Bool) (i j : Nat) : Int :=
  let x := xs.getD i 0
  aFxMulInt (if square && decide (i < j) then aFxShlInt x 1 else x) (ys.getD j 0)

private def termZ (xs ys : List Int) (square : Bool) (i j : Nat) : Int :=
  let x := xs.getD i 0
  (if square && decide (i < j) then x * 2 else x) * ys.getD j 0

private def termLimit (square : Bool) : Int := if square then 2 ^ 55 else 2 ^ 54

private theorem mul_eq (x y : Int) (hx : fix x) (hy : fix y) (hxy : fix (x * y)) :
    aFxMulInt x y = x * y := by
  unfold aFxMulInt
  rw [wrap_id x hx.1 hx.2, wrap_id y hy.1 hy.2, wrap_id _ hxy.1 hxy.2]

private theorem term_spec (xs ys : List Int) (square : Bool)
    (hx : ∀ i, 0 ≤ xs.getD i 0 ∧ xs.getD i 0 < 2 ^ 27)
    (hy : ∀ j, 0 ≤ ys.getD j 0 ∧ ys.getD j 0 < 2 ^ 27) (i j : Nat) :
    termFx xs ys square i j = termZ xs ys square i j ∧
      0 ≤ termZ xs ys square i j ∧ termZ xs ys square i j < termLimit square := by
  let x := xs.getD i 0
  let y := ys.getD j 0
  have hX : 0 ≤ x ∧ x < 2 ^ 27 := hx i
  have hY : 0 ≤ y ∧ y < 2 ^ 27 := hy j
  have productBound (u m : Int) (hU : 0 ≤ u ∧ u < m) (hM : m = 2 ^ 27 ∨ m = 2 ^ 28) :
      0 ≤ u * y ∧ u * y < m * 2 ^ 27 := by
    refine ⟨Int.mul_nonneg hU.1 hY.1, ?_⟩
    have h := Int.mul_le_mul_of_nonneg_right (show u ≤ m by omega) hY.1
    have h' := Int.mul_lt_mul_of_pos_left hY.2 (show 0 < m by omega)
    exact Int.lt_of_le_of_lt h h'
  have hsingle := productBound x (2 ^ 27) hX (Or.inl rfl)
  have hdouble := productBound (x * 2) (2 ^ 28) (by omega) (Or.inr rfl)
  have hshl : aFxShlInt x 1 = x * 2 := shl_pow x 1 (by decide) (by omega) (by omega)
  change aFxMulInt (if square && decide (i < j) then aFxShlInt x 1 else x) y = _ ∧ _
  unfold termZ termLimit
  change _ ∧
    0 ≤ (if square && decide (i < j) then x * 2 else x) * y ∧
    (if square && decide (i < j) then x * 2 else x) * y < _
  rw [hshl]
  cases square <;> by_cases hij : i < j <;>
    simp only [Bool.false_and, Bool.true_and, Bool.false_eq_true, ite_false, ite_true, hij, decide_true,
      decide_false] <;>
    exact ⟨mul_eq _ _ ⟨by omega, by omega⟩ ⟨by omega, by omega⟩ ⟨by omega, by omega⟩,
      by omega, by omega⟩

private theorem sumColumn_spec (f z : Nat → Nat → Int) (m : Int)
    (ht : ∀ i j, f i j = z i j ∧ 0 ≤ z i j ∧ z i j < m) (ps : List (Nat × Nat))
    (hl : m * (ps.length : Int) < 2 ^ 58) :
    sumColumn aFxAddInt f ps = sumColumn (· + ·) z ps ∧
      0 ≤ sumColumn (· + ·) z ps ∧ sumColumn (· + ·) z ps ≤ m * (ps.length : Int) := by
  induction ps with
  | nil => simp [sumColumn]
  | cons p ps ih =>
    obtain ⟨i, j⟩ := p
    have ht' := ht i j
    have hlen : m * (((i, j) :: ps).length : Int) = m * (ps.length : Int) + m := by
      simp only [List.length_cons, Int.natCast_succ, Int.mul_add, Int.mul_one]
    rw [hlen] at hl ⊢
    cases ps with
    | nil => simpa [sumColumn] using ⟨ht'.1, ht'.2.1, Int.le_of_lt ht'.2.2⟩
    | cons p ps =>
      have h := ih (by omega)
      simp only [sumColumn, ht'.1, h.1]
      refine ⟨add_eq _ _ (by omega) (by omega) (by have := h.2.1; omega)
        (by have := h.2.2; omega) (by have := h.2.1; omega) (by have := h.2.2; omega),
        by have := h.2.1; omega, by have := h.2.2; omega⟩

private theorem columns_spec (xs ys : List Int) (square : Bool)
    (hx : ∀ i, 0 ≤ xs.getD i 0 ∧ xs.getD i 0 < 2 ^ 27)
    (hy : ∀ j, 0 ≤ ys.getD j 0 ∧ ys.getD j 0 < 2 ^ 27) :
    columns aFxAddInt (termFx xs ys square) square = columns (· + ·) (termZ xs ys square) square ∧
      bounded (2 ^ 58) (columns aFxAddInt (termFx xs ys square) square) := by
  have budget : ∀ k : Fin 19, termLimit square * ((columnPairs square k.val).length : Int) < 2 ^ 58 := by
    cases square <;> decide
  have h (k : Nat) (hk : k ∈ List.range 19) :=
    sumColumn_spec _ _ _ (term_spec xs ys square hx hy)
      (columnPairs square k) (budget ⟨k, List.mem_range.mp hk⟩)
  have he : columns aFxAddInt (termFx xs ys square) square = columns (· + ·) (termZ xs ys square) square := by
    unfold columns
    rw [List.map_congr_left (fun k hk => (h k hk).1)]
  refine ⟨he, ?_⟩
  rw [he]
  unfold columns
  have hb (ks : List Nat) (hks : ∀ k ∈ ks, k ∈ List.range 19) :
      bounded (2 ^ 58) ((ks.map fun k => sumColumn (· + ·) (termZ xs ys square) (columnPairs square k)) ++ [0]) := by
    induction ks with
    | nil => exact ⟨⟨by decide, by decide⟩, trivial⟩
    | cons k ks ih =>
      have hk := hks k (List.mem_cons_self ..)
      obtain ⟨_, hl, hu⟩ := h k hk
      have hb' : termLimit square * ((columnPairs square k).length : Int) < 2 ^ 58 :=
        budget ⟨k, List.mem_range.mp hk⟩
      refine ⟨?_, ih (fun i hi => hks i (List.mem_cons_of_mem k hi))⟩
      change -2 ^ 58 < sumColumn (· + ·) (termZ xs ys square) (columnPairs square k) ∧
        sumColumn (· + ·) (termZ xs ys square) (columnPairs square k) < 2 ^ 58
      exact ⟨by omega, by omega⟩
  exact hb _ (fun _ hmem => hmem)
private theorem columns_value (x0 x1 x2 x3 x4 x5 x6 x7 x8 x9 y0 y1 y2 y3 y4 y5 y6 y7 y8 y9 : Int) :
    let xs := [x0, x1, x2, x3, x4, x5, x6, x7, x8, x9]
    let ys := [y0, y1, y2, y3, y4, y5, y6, y7, y8, y9]
    eval26 (columns (· + ·) (termZ xs ys false) false) = eval26 xs * eval26 ys ∧
      eval26 (columns (· + ·) (termZ xs xs true) true) = eval26 xs * eval26 xs := by
  dsimp only
  let add0 : List Int -> List Int -> List Int :=
    List.rec (fun cs => cs) (fun r _ ih cs =>
      match cs with
      | [] => r :: ih []
      | c :: cs => (r + c) :: ih cs)
  let shiftAdd : Nat -> List Int -> List Int -> List Int :=
    Nat.rec add0 (fun _ ih rs cs =>
      match cs with
      | [] => 0 :: ih rs []
      | c :: cs => c :: ih rs cs)
  have hadd0 : forall rs cs, eval26 (add0 rs cs) = eval26 rs + eval26 cs := by
    intro rs
    induction rs with
    | nil => intro cs; simp [add0, eval26]
    | cons r rs ih =>
      intro cs
      cases cs with
      | nil => simp [add0, eval26, ih []]
      | cons c cs =>
        simp only [add0, eval26, ih cs, Int.mul_add]
        ac_rfl
  have hshift : forall k rs cs, eval26 (shiftAdd k rs cs) = B ^ k * eval26 rs + eval26 cs := by
    intro k
    induction k with
    | zero =>
      intro rs cs
      change eval26 (add0 rs cs) = _
      simp [hadd0]
    | succ k ih =>
      intro rs cs
      cases cs with
      | nil =>
        simp only [shiftAdd, eval26, ih rs [], Int.add_zero, Int.zero_add, Int.pow_succ]
        rw [Int.mul_comm (B ^ k) B, Int.mul_assoc]
      | cons c cs =>
        simp only [shiftAdd, eval26, ih rs cs, Int.mul_add, Int.pow_succ]
        rw [Int.mul_comm (B ^ k) B, Int.mul_assoc]
        ac_rfl
  have hscale (c : Int) : forall zs, eval26 (zs.map (fun z => c * z)) = c * eval26 zs := by
    intro zs
    induction zs with
    | nil => simp [eval26]
    | cons z zs ih =>
      simp only [List.map_cons, eval26, ih, Int.mul_add]
      congr 1; ac_rfl
  have hsnoc : forall zs, eval26 (zs ++ [0]) = eval26 zs := by
    intro zs
    induction zs with
    | nil => simp [eval26]
    | cons z zs ih => simp [eval26, ih]
  have hmul (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 b0 b1 b2 b3 b4 b5 b6 b7 b8 b9 : Int) :
      eval26 (columns (fun u v => u + v) (termZ [a0, a1, a2, a3, a4, a5, a6, a7, a8, a9]
        [b0, b1, b2, b3, b4, b5, b6, b7, b8, b9] false) false) =
      eval26 [a0, a1, a2, a3, a4, a5, a6, a7, a8, a9] *
        eval26 [b0, b1, b2, b3, b4, b5, b6, b7, b8, b9] := by
    let bs := [b0, b1, b2, b3, b4, b5, b6, b7, b8, b9]
    have hdef : columns (fun u v => u + v)
        (termZ [a0, a1, a2, a3, a4, a5, a6, a7, a8, a9] bs false) false =
        (shiftAdd 9 (bs.map (fun z => a9 * z))
          (shiftAdd 8 (bs.map (fun z => a8 * z))
            (shiftAdd 7 (bs.map (fun z => a7 * z))
              (shiftAdd 6 (bs.map (fun z => a6 * z))
                (shiftAdd 5 (bs.map (fun z => a5 * z))
                  (shiftAdd 4 (bs.map (fun z => a4 * z))
                    (shiftAdd 3 (bs.map (fun z => a3 * z))
                      (shiftAdd 2 (bs.map (fun z => a2 * z))
                        (shiftAdd 1 (bs.map (fun z => a1 * z))
                          (bs.map (fun z => a0 * z))))))))))) ++ [0] := rfl
    rw [hdef, hsnoc]
    simp only [hshift, hscale]
    generalize eval26 bs = Y
    simp only [eval26, Int.mul_zero, Int.add_zero, Int.add_mul, Int.mul_add,
      Int.pow_succ, Int.pow_zero, Int.one_mul, Int.mul_assoc, Int.mul_left_comm]
    ac_rfl
  refine And.intro (hmul x0 x1 x2 x3 x4 x5 x6 x7 x8 x9 y0 y1 y2 y3 y4 y5 y6 y7 y8 y9) ?_
  have hsq : columns (fun u v => u + v) (termZ [x0, x1, x2, x3, x4, x5, x6, x7, x8, x9]
      [x0, x1, x2, x3, x4, x5, x6, x7, x8, x9] true) true =
      columns (fun u v => u + v) (termZ [x0, x1, x2, x3, x4, x5, x6, x7, x8, x9]
      [x0, x1, x2, x3, x4, x5, x6, x7, x8, x9] false) false := by
    have h2 (u v : Int) : u * 2 * v = v * u + u * v := by
      rw [Int.mul_assoc, Int.mul_comm 2 v, <- Int.mul_assoc, show (2 : Int) = 1 + 1 from rfl,
        Int.mul_add, Int.mul_one, Int.mul_comm v u]
    simp [columns, List.range, List.range.loop, List.range', columnPairs, sumColumn, termZ, h2]
    repeat (refine And.intro (by ac_rfl) ?_)
    ac_rfl
  rw [hsq]
  exact hmul x0 x1 x2 x3 x4 x5 x6 x7 x8 x9 x0 x1 x2 x3 x4 x5 x6 x7 x8 x9

private def mulColumns (a b : Xalmv1) : List Int :=
  columns aFxAddInt (termFx (split26 a) (split26 b) false) false

private def sqrColumns (a : Xalmv1) : List Int :=
  columns aFxAddInt (termFx (split26 a) (split26 a) true) true

private theorem fe_mul_body (a b : Xalmv1) :
    fe_mul_typed a.v0 a.v1 a.v2 a.v3 a.v4 b.v0 b.v1 b.v2 b.v3 b.v4 =
      fieldFinish (mulColumns a b) := by
  unfold fe_mul_typed
  extract_lets x0 x1 x2 x3 x4 x5 x6 x7 x8 x9 y0 y1 y2 y3 y4 y5 y6 y7 y8 y9
    cc0 cc1 cc2 cc3 cc4 cc5 cc6 cc7 cc8 cc9 cc10 cc11 cc12 cc13 cc14 cc15 cc16 cc17 cc18
    tt0 qq0 tt1 qq1 tt2 qq2 tt3 qq3 tt4 qq4 tt5 qq5 tt6 qq6 tt7 qq7 tt8 qq8 tt9 qq9
    uu0 uu1 uu2 uu3 uu4 uu5 uu6 uu7 uu8 uu9
  have hcols : mulColumns a b =
      [cc0, cc1, cc2, cc3, cc4, cc5, cc6, cc7, cc8, cc9,
        cc10, cc11, cc12, cc13, cc14, cc15, cc16, cc17, cc18, 0] := rfl
  have hround (t c1 c2 c3 c4 c5 c6 c7 c8 c9 : Int) (cs : List Int) (n : Nat)
      (q t1 : Int) (hq : q = aFxAndInt t 67108863)
      (ht1 : t1 = aFxAddInt c1 (aFxShrInt (aFxSubInt t q) 26)) :
      fieldReduce (n + 1) (t :: c1 :: c2 :: c3 :: c4 :: c5 :: c6 :: c7 :: c8 :: c9 :: cs) =
      fieldReduce n (t1 :: c2 :: aFxAddInt c3 (aFxShlInt q 18) :: c4 :: c5 :: c6 ::
        aFxAddInt c7 (aFxShlInt q 10) :: aFxSubInt c8 (aFxShlInt q 16) ::
        aFxAddInt c9 (aFxShlInt q 22) :: cs) := by
    subst hq; subst ht1; rfl
  have hcarry (x y u : Int) (ys : List Int) (hu : u = aFxAddInt y (aFxShrInt x 26)) :
      carry26 x (y :: ys) = aFxAndInt x 67108863 :: carry26 u ys := by
    subst hu; rfl
  rw [hcols]
  unfold fieldFinish
  rw [hround tt0 _ _ _ _ _ _ _ _ _ _ 9 qq0 tt1 rfl rfl]
  rw [hround tt1 _ _ _ _ _ _ _ _ _ _ 8 qq1 tt2 rfl rfl]
  rw [hround tt2 _ _ _ _ _ _ _ _ _ _ 7 qq2 tt3 rfl rfl]
  rw [hround tt3 _ _ _ _ _ _ _ _ _ _ 6 qq3 tt4 rfl rfl]
  rw [hround tt4 _ _ _ _ _ _ _ _ _ _ 5 qq4 tt5 rfl rfl]
  rw [hround tt5 _ _ _ _ _ _ _ _ _ _ 4 qq5 tt6 rfl rfl]
  rw [hround tt6 _ _ _ _ _ _ _ _ _ _ 3 qq6 tt7 rfl rfl]
  rw [hround tt7 _ _ _ _ _ _ _ _ _ _ 2 qq7 tt8 rfl rfl]
  rw [hround tt8 _ _ _ _ _ _ _ _ _ _ 1 qq8 tt9 rfl rfl]
  rw [hround tt9 _ _ _ _ _ _ _ _ _ _ 0 qq9 uu0 rfl rfl]
  change _ = pack26 (carry26 uu0 _)
  rw [hcarry uu0 _ uu1 _ rfl, hcarry uu1 _ uu2 _ rfl, hcarry uu2 _ uu3 _ rfl,
    hcarry uu3 _ uu4 _ rfl, hcarry uu4 _ uu5 _ rfl, hcarry uu5 _ uu6 _ rfl,
    hcarry uu6 _ uu7 _ rfl, hcarry uu7 _ uu8 _ rfl, hcarry uu8 _ uu9 _ rfl]
  rfl

private theorem fe_sqr_body (a : Xalmv1) :
    fe_sqr_typed a.v0 a.v1 a.v2 a.v3 a.v4 = fieldFinish (sqrColumns a) := by
  unfold fe_sqr_typed
  extract_lets x0 x1 x2 x3 x4 x5 x6 x7 x8 x9 dd0 dd1 dd2 dd3 dd4 dd5 dd6 dd7 dd8 dd9
    cc0 cc1 cc2 cc3 cc4 cc5 cc6 cc7 cc8 cc9 cc10 cc11 cc12 cc13 cc14 cc15 cc16 cc17 cc18
    tt0 qq0 tt1 qq1 tt2 qq2 tt3 qq3 tt4 qq4 tt5 qq5 tt6 qq6 tt7 qq7 tt8 qq8 tt9 qq9
    uu0 uu1 uu2 uu3 uu4 uu5 uu6 uu7 uu8 uu9
  have hcols : sqrColumns a =
      [cc0, cc1, cc2, cc3, cc4, cc5, cc6, cc7, cc8, cc9,
        cc10, cc11, cc12, cc13, cc14, cc15, cc16, cc17, cc18, 0] := rfl
  have hround (t c1 c2 c3 c4 c5 c6 c7 c8 c9 : Int) (cs : List Int) (n : Nat)
      (q t1 : Int) (hq : q = aFxAndInt t 67108863)
      (ht1 : t1 = aFxAddInt c1 (aFxShrInt (aFxSubInt t q) 26)) :
      fieldReduce (n + 1) (t :: c1 :: c2 :: c3 :: c4 :: c5 :: c6 :: c7 :: c8 :: c9 :: cs) =
      fieldReduce n (t1 :: c2 :: aFxAddInt c3 (aFxShlInt q 18) :: c4 :: c5 :: c6 ::
        aFxAddInt c7 (aFxShlInt q 10) :: aFxSubInt c8 (aFxShlInt q 16) ::
        aFxAddInt c9 (aFxShlInt q 22) :: cs) := by
    subst hq; subst ht1; rfl
  have hcarry (x y u : Int) (ys : List Int) (hu : u = aFxAddInt y (aFxShrInt x 26)) :
      carry26 x (y :: ys) = aFxAndInt x 67108863 :: carry26 u ys := by
    subst hu; rfl
  rw [hcols]
  unfold fieldFinish
  rw [hround tt0 _ _ _ _ _ _ _ _ _ _ 9 qq0 tt1 rfl rfl]
  rw [hround tt1 _ _ _ _ _ _ _ _ _ _ 8 qq1 tt2 rfl rfl]
  rw [hround tt2 _ _ _ _ _ _ _ _ _ _ 7 qq2 tt3 rfl rfl]
  rw [hround tt3 _ _ _ _ _ _ _ _ _ _ 6 qq3 tt4 rfl rfl]
  rw [hround tt4 _ _ _ _ _ _ _ _ _ _ 5 qq4 tt5 rfl rfl]
  rw [hround tt5 _ _ _ _ _ _ _ _ _ _ 4 qq5 tt6 rfl rfl]
  rw [hround tt6 _ _ _ _ _ _ _ _ _ _ 3 qq6 tt7 rfl rfl]
  rw [hround tt7 _ _ _ _ _ _ _ _ _ _ 2 qq7 tt8 rfl rfl]
  rw [hround tt8 _ _ _ _ _ _ _ _ _ _ 1 qq8 tt9 rfl rfl]
  rw [hround tt9 _ _ _ _ _ _ _ _ _ _ 0 qq9 uu0 rfl rfl]
  change _ = pack26 (carry26 uu0 _)
  rw [hcarry uu0 _ uu1 _ rfl, hcarry uu1 _ uu2 _ rfl, hcarry uu2 _ uu3 _ rfl,
    hcarry uu3 _ uu4 _ rfl, hcarry uu4 _ uu5 _ rfl, hcarry uu5 _ uu6 _ rfl,
    hcarry uu6 _ uu7 _ rfl, hcarry uu7 _ uu8 _ rfl, hcarry uu8 _ uu9 _ rfl]
  rfl

private theorem product_bound (a b : Xalmv1) (ha : lazyLimbs a) (hb : lazyLimbs b)
    (hav : value a < 4 * P) (hbv : value b < 4 * P) :
    0 ≤ value a * value b ∧ value a * value b < R * P := by
  have nonneg (x : Xalmv1) (hx : lazyLimbs x) : 0 ≤ value x := by
    unfold value val5
    unfold lazyLimbs at hx
    omega
  refine ⟨Int.mul_nonneg (nonneg a ha) (nonneg b hb), ?_⟩
  calc
    value a * value b ≤ (4 * P) * value b :=
      Int.mul_le_mul_of_nonneg_right (Int.le_of_lt hav) (nonneg b hb)
    _ < (4 * P) * (4 * P) := Int.mul_lt_mul_of_pos_left hbv (by decide)
    _ ≤ R * P := by decide

private theorem mulColumns_spec (a b : Xalmv1) (ha : lazyLimbs a) (hb : lazyLimbs b) :
    bounded (2 ^ 58) (mulColumns a b) ∧ eval26 (mulColumns a b) = value a * value b := by
  obtain ⟨hax, hav⟩ := split26_spec a ha
  obtain ⟨hbx, hbv⟩ := split26_spec b hb
  obtain ⟨he, hbound⟩ := columns_spec (split26 a) (split26 b) false hax hbx
  refine ⟨hbound, ?_⟩
  unfold mulColumns
  rw [he, ← hav, ← hbv]
  exact (columns_value _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _).1

private theorem sqrColumns_spec (a : Xalmv1) (ha : lazyLimbs a) :
    bounded (2 ^ 58) (sqrColumns a) ∧ eval26 (sqrColumns a) = value a * value a := by
  obtain ⟨hax, hav⟩ := split26_spec a ha
  obtain ⟨he, hbound⟩ := columns_spec (split26 a) (split26 a) true hax hax
  refine ⟨hbound, ?_⟩
  unfold sqrColumns
  rw [he, ← hav]
  exact (columns_value _ _ _ _ _ _ _ _ _ _ 0 0 0 0 0 0 0 0 0 0).2

private theorem apply_radix_inverse (x y : Int) (h : (R * x) % P = y % P) :
    x % P = (y * RInv) % P := by
  have hInv : (R * RInv) % P = 1 := by decide
  calc
    x % P = ((R * RInv) * x) % P := by
      rw [Int.mul_emod (R * RInv) x, hInv, Int.one_mul, Int.emod_emod]
    _ = ((R * x) * RInv) % P := by congr 1; ac_rfl
    _ = (y * RInv) % P := by rw [Int.mul_emod (R * x) RInv, h, ← Int.mul_emod]

/-- The extracted field product stays within the loose field range and gives the
product of the input values times the Montgomery radix inverse modulo P. -/
theorem fe_mul_montgomery (a b : Xalmv1) (ha : lazyLimbs a) (hb : lazyLimbs b)
    (hav : value a < 4 * P) (hbv : value b < 4 * P) :
    let r := fe_mul_typed a.v0 a.v1 a.v2 a.v3 a.v4 b.v0 b.v1 b.v2 b.v3 b.v4
    normal r ∧ 0 ≤ value r ∧ value r < 2 * P ∧
      value r % P = (value a * value b * RInv) % P := by
  dsimp only
  rw [fe_mul_body]
  obtain ⟨hbound, hv⟩ := mulColumns_spec a b ha hb
  obtain ⟨hn, h0, hr, q, _, _, hq⟩ :=
    fieldFinish_spec (mulColumns a b) (by simp [mulColumns, columns]) hbound
      (by rw [hv]; exact product_bound a b ha hb hav hbv)
  exact ⟨hn, h0, hr, apply_radix_inverse _ _ (by rw [hq, hv, Int.add_mul_emod_self_right])⟩

/-- The extracted square uses the symmetric columns and satisfies the same
loose-range and Montgomery congruence guarantees as the field product. -/
theorem fe_sqr_montgomery (a : Xalmv1) (ha : lazyLimbs a) (hav : value a < 4 * P) :
    let r := fe_sqr_typed a.v0 a.v1 a.v2 a.v3 a.v4
    normal r ∧ 0 ≤ value r ∧ value r < 2 * P ∧
      value r % P = (value a * value a * RInv) % P := by
  dsimp only
  rw [fe_sqr_body]
  obtain ⟨hbound, hv⟩ := sqrColumns_spec a ha
  obtain ⟨hn, h0, hr, q, _, _, hq⟩ :=
    fieldFinish_spec (sqrColumns a) (by simp [sqrColumns, columns]) hbound
      (by rw [hv]; exact product_bound a a ha ha hav hav)
  exact ⟨hn, h0, hr, apply_radix_inverse _ _ (by rw [hq, hv, Int.add_mul_emod_self_right])⟩

/-- NIST P-256 curve parameter b in standard integer form. -/
def P256_B : Int := 0x5AC635D8AA3A93E7B3EBBD55769886BC651D06B0CC53B0F63BCE3C3E27D2604B

/-- The extracted curve constant fe_b is canonical and equals b * R mod P. -/
theorem field_montgomery_b :
    normal fe_b_typed ∧ value fe_b_typed < P ∧ value fe_b_typed = (P256_B * R) % P :=
  ⟨by unfold normal digit; dsimp; omega, by decide, by decide⟩

/-- The extracted Montgomery inversion factor fe_r3 is canonical and equals R^3 mod P. -/
theorem field_montgomery_r3 :
    normal fe_r3_typed ∧ value fe_r3_typed < P ∧ value fe_r3_typed = R ^ 3 % P :=
  ⟨by unfold normal digit; dsimp; omega, by decide, by decide⟩

private theorem normal_lazy (a : Xalmv1) (ha : normal a) : lazyLimbs a := by
  unfold normal digit at ha
  unfold lazyLimbs
  omega

/-- Conversion into Montgomery form preserves normal limbs, stays below 2*P, and multiplies by R mod P. -/
theorem fe_to_mont_spec (a : Xalmv1) (ha : normal a) (hav : value a < 4 * P) :
    let r := fe_to_mont_typed a.v0 a.v1 a.v2 a.v3 a.v4
    normal r ∧ 0 ≤ value r ∧ value r < 2 * P ∧ value r % P = (value a * R) % P := by
  dsimp only [fe_to_mont_typed]
  have hr2n : lazyLimbs fe_r2_typed := by unfold lazyLimbs; dsimp; omega
  have hr2v : value fe_r2_typed < 4 * P := by decide
  obtain ⟨hn, h0, hlt, hmod⟩ := fe_mul_montgomery a fe_r2_typed (normal_lazy a ha) hr2n hav hr2v
  refine ⟨hn, h0, hlt, ?_⟩
  rw [hmod, field_montgomery_r2]
  have hR2 : (R ^ 2 % P * RInv) % P = R % P := by decide
  calc
    (value a * (R ^ 2 % P) * RInv) % P
        = (value a * (R ^ 2 % P * RInv)) % P := by congr 1; ac_rfl
    _ = (value a % P * ((R ^ 2 % P * RInv) % P)) % P := Int.mul_emod (value a) (R ^ 2 % P * RInv) P
    _ = (value a % P * (R % P)) % P := by rw [hR2]
    _ = (value a * R) % P := (Int.mul_emod (value a) R P).symm

/-- Conversion out of Montgomery form yields canonical limbs below P equal to value(a) * RInv mod P. -/
theorem fe_from_mont_spec (a : Xalmv1) (ha : normal a) (hav : value a < 4 * P) :
    let r := fe_from_mont_typed a.v0 a.v1 a.v2 a.v3 a.v4
    normal r ∧ 0 ≤ value r ∧ value r < P ∧ value r = (value a * RInv) % P := by
  dsimp only [fe_from_mont_typed]
  let one : Xalmv1 := ⟨1, 0, 0, 0, 0⟩
  have hone_l : lazyLimbs one := by unfold lazyLimbs one; dsimp; omega
  have hone_v : value one < 4 * P := by decide
  obtain ⟨hn, h0, hlt, hmod⟩ := fe_mul_montgomery a one (normal_lazy a ha) hone_l hav hone_v
  have h1 : value one = 1 := by decide
  rw [h1, Int.mul_one] at hmod
  have hcan := fe_canon_spec (fe_mul_typed a.v0 a.v1 a.v2 a.v3 a.v4 1 0 0 0 0) hn hlt
  have hval : value (fe_canon_typed (fe_mul_typed a.v0 a.v1 a.v2 a.v3 a.v4 1 0 0 0 0).v0
      (fe_mul_typed a.v0 a.v1 a.v2 a.v3 a.v4 1 0 0 0 0).v1
      (fe_mul_typed a.v0 a.v1 a.v2 a.v3 a.v4 1 0 0 0 0).v2
      (fe_mul_typed a.v0 a.v1 a.v2 a.v3 a.v4 1 0 0 0 0).v3
      (fe_mul_typed a.v0 a.v1 a.v2 a.v3 a.v4 1 0 0 0 0).v4) = (value a * RInv) % P := by
    rw [hcan.2, hmod]
  refine ⟨hcan.1, ?_, ?_, hval⟩
  · rw [hval]; exact Int.emod_nonneg _ (by decide)
  · rw [hval]; exact Int.emod_lt_of_pos _ (by decide)

/-- Round-tripping any canonical field element through fe_to_mont and fe_from_mont recovers its exact value. -/
theorem fe_from_to_mont_roundtrip (a : Xalmv1) (ha : normal a) (hav : value a < P) :
    let m := fe_to_mont_typed a.v0 a.v1 a.v2 a.v3 a.v4
    value (fe_from_mont_typed m.v0 m.v1 m.v2 m.v3 m.v4) = value a := by
  dsimp only
  obtain ⟨hm_n, hm_0, hm_lt, hm_mod⟩ := fe_to_mont_spec a ha (by unfold P at *; omega)
  obtain ⟨_, _, _, hf_eq⟩ := fe_from_mont_spec _ hm_n (by unfold P at *; omega)
  have ha0 : 0 ≤ value a := by unfold normal digit at ha; unfold value val5; omega
  have hInv : (R * RInv) % P = 1 := by decide
  rw [hf_eq, Int.mul_emod, hm_mod, ← Int.mul_emod]
  calc
    (value a * R * RInv) % P = (value a * (R * RInv)) % P := by congr 1; ac_rfl
    _ = value a % P := by
          rw [Int.mul_emod (value a) (R * RInv), hInv, Int.mul_one, Int.emod_emod]
    _ = value a := Int.emod_eq_of_lt ha0 hav

/-- Converting the extracted curve constant fe_b out of Montgomery form yields the exact NIST P-256 b. -/
theorem fe_from_mont_b :
    value (fe_from_mont_typed fe_b_typed.v0 fe_b_typed.v1 fe_b_typed.v2 fe_b_typed.v3 fe_b_typed.v4) = P256_B := by
  obtain ⟨hb_n, hb_lt, hb_mod⟩ := field_montgomery_b
  obtain ⟨_, _, _, hf_eq⟩ := fe_from_mont_spec fe_b_typed hb_n (by unfold P at *; omega)
  rw [hf_eq, hb_mod]
  decide

/-- Exact limb equality matches structural equality on normal five-limb representations. -/
theorem limbs_eq_iff (a b : Xalmv1) (ha : normal a) (hb : normal b) :
    limbs_eq_typed a.v0 a.v1 a.v2 a.v3 a.v4 b.v0 b.v1 b.v2 b.v3 b.v4 = true ↔ a = b := by
  unfold normal digit at ha hb
  simp only [limbs_eq_typed, Bool.and_eq_true, decide_eq_true_eq,
    wrap_id a.v0 (by omega) (by omega), wrap_id a.v1 (by omega) (by omega),
    wrap_id a.v2 (by omega) (by omega), wrap_id a.v3 (by omega) (by omega),
    wrap_id a.v4 (by omega) (by omega),
    wrap_id b.v0 (by omega) (by omega), wrap_id b.v1 (by omega) (by omega),
    wrap_id b.v2 (by omega) (by omega), wrap_id b.v3 (by omega) (by omega),
    wrap_id b.v4 (by omega) (by omega)]
  cases a; cases b
  simp [and_assoc]

private theorem normal_unique (a b : Xalmv1) (ha : normal a) (hb : normal b)
    (h : value a = value b) : a = b := by
  rcases a with ⟨a0, a1, a2, a3, a4⟩
  rcases b with ⟨b0, b1, b2, b3, b4⟩
  unfold normal digit at ha hb
  unfold value val5 at h
  dsimp only at ha hb h
  have h0 : a0 = b0 := by omega
  have h1 : a1 = b1 := by omega
  have h2 : a2 = b2 := by omega
  have h3 : a3 = b3 := by omega
  have h4 : a4 = b4 := by omega
  simp [h0, h1, h2, h3, h4]

/-- Field equality on loose elements agrees with congruence modulo P. -/
theorem fe_eq_iff_mod (a b : Xalmv1) (ha : normal a) (hb : normal b)
    (hav : value a < 2 * P) (hbv : value b < 2 * P) :
    fe_eq_typed a.v0 a.v1 a.v2 a.v3 a.v4 b.v0 b.v1 b.v2 b.v3 b.v4 = true ↔
      value a % P = value b % P := by
  unfold fe_eq_typed
  dsimp only
  have hca := fe_canon_spec a ha hav
  have hcb := fe_canon_spec b hb hbv
  rw [limbs_eq_iff _ _ hca.1 hcb.1]
  constructor
  · intro heq
    rw [← hca.2, ← hcb.2, heq]
  · intro hmod
    apply normal_unique _ _ hca.1 hcb.1
    rw [hca.2, hcb.2, hmod]

/-- Constant-time limb equality mask returns -1 when equal and 0 when distinct on 52-bit limbs. -/
theorem ct_eq_mask_spec (a b : Int) (ha0 : 0 ≤ a) (ha1 : a < 2 ^ 52)
    (hb0 : 0 ≤ b) (hb1 : b < 2 ^ 52) :
    ct_eq_mask_typed a b = if a = b then -1 else 0 := by
  unfold ct_eq_mask_typed
  have hxor_eq : aFxXorInt a b = ((a.toNat ^^^ b.toNat : Nat) : Int) := by
    change aFxWrap (Int.ofNat ((a % 2305843009213693952).toNat ^^^ (b % 2305843009213693952).toNat)) = _
    have ham : a % 2305843009213693952 = a := Int.emod_eq_of_lt ha0 (by omega)
    have hbm : b % 2305843009213693952 = b := Int.emod_eq_of_lt hb0 (by omega)
    rw [ham, hbm, Int.ofNat_eq_natCast]
    have hlt : a.toNat ^^^ b.toNat < 2 ^ 52 := Nat.xor_lt_two_pow (by omega) (by omega)
    exact wrap_id _ (by omega) (by omega)
  have hlt : a.toNat ^^^ b.toNat < 2 ^ 52 := Nat.xor_lt_two_pow (by omega) (by omega)
  have hxor_range : 0 ≤ aFxXorInt a b ∧ aFxXorInt a b < 2 ^ 52 := by rw [hxor_eq]; omega
  have hxor_zero : aFxXorInt a b = 0 ↔ a = b := by
    rw [hxor_eq]
    constructor
    · intro hz
      have hnz : a.toNat ^^^ b.toNat = 0 := by omega
      have hne : a.toNat = b.toNat := by
        have h1 : (a.toNat ^^^ b.toNat) ^^^ b.toNat = b.toNat := by rw [hnz, Nat.zero_xor]
        rw [Nat.xor_assoc, Nat.xor_self, Nat.xor_zero] at h1
        exact h1
      omega
    · intro hab; subst hab; simp
  have hneg : aFxSubInt 0 (aFxXorInt a b) = -(aFxXorInt a b) := by
    have := sub_eq 0 (aFxXorInt a b) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    omega
  rw [hneg, borrow_spec (-(aFxXorInt a b)) (by omega)]
  by_cases hab : a = b
  · have hz : aFxXorInt a b = 0 := hxor_zero.mpr hab
    rw [hz]
    simp only [hab, ite_true]
    decide
  · have hnz : aFxXorInt a b ≠ 0 := fun h => hab (hxor_zero.mp h)
    have hneg_lt : -(aFxXorInt a b) < 0 := by omega
    simp only [hneg_lt, hab, ite_true, ite_false]
    decide

/-- Constant-time limb selector limb_at returns the selected limb for indices 0..4 and 0 otherwise. -/
theorem limb_at_spec (q k0 k1 k2 k3 k4 : Int) :
    limb_at_typed q k0 k1 k2 k3 k4 =
      if q = 0 then k0 else if q = 1 then k1 else if q = 2 then k2
      else if q = 3 then k3 else if q = 4 then k4 else 0 := by
  rfl

/-- Every comb scalar recoding digit odd_digit is always odd and lies in [-15, 15] for i < 63 and [1, 31] for i = 63. -/
theorem odd_digit_odd_and_bounded (k0 k1 k2 k3 k4 i : Int) (hi0 : 0 ≤ i) (hi1 : i ≤ 63) :
    let d := odd_digit_typed k0 k1 k2 k3 k4 i
    d % 2 ≠ 0 ∧ (i < 63 → -15 ≤ d ∧ d ≤ 15) ∧ (i = 63 → 1 ≤ d ∧ d ≤ 31) := by
  dsimp only [odd_digit_typed]
  let p := aFxAddInt (aFxShlInt i 2) 1
  let q := aFxDivInt p 52
  let o := aFxSubInt p (aFxMulInt q 52)
  let lo := aFxShrInt (limb_at_typed q k0 k1 k2 k3 k4) o
  let hi := aFxShlInt (aFxAndInt (limb_at_typed (aFxAddInt q 1) k0 k1 k2 k3 k4) 15) (aFxSubInt 52 o)
  let v := aFxAndInt (aFxOrInt lo hi) 15
  change (if _h : aFxWrap i < aFxWrap 63 then aFxSubInt (aFxShlInt v 1) 15 else aFxAddInt (aFxShlInt v 1) 1) % 2 ≠ 0 ∧
    (i < 63 → -15 ≤ (if _h : aFxWrap i < aFxWrap 63 then aFxSubInt (aFxShlInt v 1) 15 else aFxAddInt (aFxShlInt v 1) 1) ∧
      (if _h : aFxWrap i < aFxWrap 63 then aFxSubInt (aFxShlInt v 1) 15 else aFxAddInt (aFxShlInt v 1) 1) ≤ 15) ∧
    (i = 63 → 1 ≤ (if _h : aFxWrap i < aFxWrap 63 then aFxSubInt (aFxShlInt v 1) 15 else aFxAddInt (aFxShlInt v 1) 1) ∧
      (if _h : aFxWrap i < aFxWrap 63 then aFxSubInt (aFxShlInt v 1) 15 else aFxAddInt (aFxShlInt v 1) 1) ≤ 31)
  have hv_eq : v = (aFxOrInt lo hi) % 2 ^ 4 := and_pow (aFxOrInt lo hi) 4 (by decide)
  have hv0 : 0 ≤ v := by rw [hv_eq]; exact Int.emod_nonneg _ (by decide)
  have hv1 : v < 16 := by rw [hv_eq]; exact Int.emod_lt_of_pos _ (by decide)
  have hsh : aFxShlInt v 1 = v * 2 := shl_pow v 1 (by decide) (by omega) (by omega)
  have hwi : aFxWrap i = i := wrap_id i (by omega) (by omega)
  have hw63 : aFxWrap 63 = 63 := by decide
  rw [hwi, hw63]
  by_cases hlt : i < 63
  · simp only [hlt, dite_true, hsh]
    have hsub : aFxSubInt (v * 2) 15 = v * 2 - 15 :=
      sub_eq (v * 2) 15 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    rw [hsub]
    exact ⟨by omega, fun _ => ⟨by omega, by omega⟩, fun h63 => by omega⟩
  · simp only [hlt, dite_false, hsh]
    have hadd : aFxAddInt (v * 2) 1 = v * 2 + 1 :=
      add_eq (v * 2) 1 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    rw [hadd]
    exact ⟨by omega, fun h => h.elim, fun _ => ⟨by omega, by omega⟩⟩

private theorem shr59_neg_delta (d : Int) (hd1 : -(2 ^ 58 : Int) ≤ d) (hd2 : d ≤ 2 ^ 58) :
    aFxShrInt (aFxSubInt 0 d) 59 = if 0 < d then -1 else 0 := by
  have hsub : aFxSubInt 0 d = -d := by
    have := sub_eq 0 d (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    omega
  rw [hsub]
  have hsh : aFxShrInt (-d) 59 = (-d) / 2 ^ 59 := shr_pow (-d) 59 (by decide) (by omega) (by omega)
  rw [hsh]
  by_cases hpos : 0 < d
  · simp only [hpos, ite_true]; omega
  · simp only [hpos, ite_false]; omega

private theorem and_neg1_mask (m : Int) (hm : m = 0 ∨ m = -1) (a : Int)
    (ha1 : -(2 ^ 60 : Int) ≤ a) (ha2 : a < 2 ^ 60) :
    aFxAndInt a m = if m = -1 then a else 0 := by
  rcases hm with rfl | rfl
  · change aFxWrap (Int.ofNat ((a % 2305843009213693952).toNat &&& 0)) = 0
    simp; decide
  · change aFxWrap (Int.ofNat ((a % 2305843009213693952).toNat &&& (2 ^ 61 - 1))) = a
    rw [Nat.and_two_pow_sub_one_eq_mod]
    have h0 : 0 ≤ a % 2305843009213693952 := Int.emod_nonneg _ (by decide)
    have hlt : (a % 2305843009213693952).toNat < 2 ^ 61 := by
      have := Int.emod_lt_of_pos a (by decide : (0 : Int) < 2305843009213693952); omega
    rw [Nat.mod_eq_of_lt hlt, Int.ofNat_eq_natCast, Int.toNat_of_nonneg h0]
    have : aFxWrap (a % 2305843009213693952) = aFxWrap a := by
      show (if a % 2305843009213693952 % 2305843009213693952 ≥ 1152921504606846976 then
        a % 2305843009213693952 % 2305843009213693952 - 2305843009213693952
        else a % 2305843009213693952 % 2305843009213693952) =
        (if a % 2305843009213693952 ≥ 1152921504606846976 then
        a % 2305843009213693952 - 2305843009213693952
        else a % 2305843009213693952)
      rw [Int.emod_emod]
    rw [this, wrap_id a ha1 ha2]

private theorem aval_in61 (x : Int) (h1 : -(2 ^ 60 : Int) ≤ x) (h2 : x < 2 ^ 60) :
    aIn61 (AVal.int x) = true := by
  unfold aIn61
  simp only [decide_eq_true_eq]
  omega

private theorem aval_in64 (x : Int) (h1 : -(2 ^ 60 : Int) ≤ x) (h2 : x < 2 ^ 60) :
    aIn64 (AVal.int x) = true := by
  unfold aIn64
  simp only [decide_eq_true_eq]
  omega

private theorem aval_isfix (x : Int) (h1 : -(2 ^ 60 : Int) ≤ x) (h2 : x < 2 ^ 60) :
    aIsFix x = true := by
  unfold aIsFix aFxHalf
  simp only [decide_eq_true_eq]
  omega

private theorem pow2_pos_int (k : Nat) : (1 : Int) ≤ 2 ^ k := by
  induction k with
  | zero => decide
  | succ n ih => rw [Int.pow_succ]; omega

private theorem bound_le_2p27 (bound : Int) (k : Nat) (hb0 : 0 ≤ bound)
    (hb1 : bound * (2 ^ k : Int) ≤ 2 ^ 27) : bound ≤ 2 ^ 27 := by
  have hp : (1 : Int) ≤ 2 ^ k := pow2_pos_int k
  have hm : bound * 1 ≤ bound * (2 ^ k : Int) := Int.mul_le_mul_of_nonneg_left hp hb0
  omega

private theorem ct_sel_mask_val (m a b : Int) (hm : m = 0 ∨ m = -1)
    (ha1 : -(2 ^ 60 : Int) ≤ a) (ha2 : a < 2 ^ 60)
    (hb1 : -(2 ^ 60 : Int) ≤ b) (hb2 : b < 2 ^ 60) :
    ct_sel_typed m a b = if m = -1 then b else a := by
  rcases hm with rfl | rfl
  · simp only [show ((0 : Int) = -1) = False by decide, ite_false]
    exact ct_sel_zero a b ⟨ha1, ha2⟩
  · simp only [ite_true]
    exact ct_sel_ones a b ⟨hb1, hb2⟩

private theorem make_xalmv1_is_raw [AValModel] (a b c d e : Int)
    (ha : -(2 ^ 60 : Int) ≤ a ∧ a < 2 ^ 60) (hb : -(2 ^ 60 : Int) ≤ b ∧ b < 2 ^ 60)
    (hc : -(2 ^ 60 : Int) ≤ c ∧ c < 2 ^ 60) (hd : -(2 ^ 60 : Int) ≤ d ∧ d < 2 ^ 60)
    (he : -(2 ^ 60 : Int) ≤ e ∧ e < 2 ^ 60) :
    aIsRawStruct 0 "__struct_xalmv1" 5
      (make_xalmv1 (AVal.int a) (AVal.int b) (AVal.int c) (AVal.int d) (AVal.int e)) = true := by
  simp only [make_xalmv1, aval_in64 a ha.1 ha.2, aval_in64 b hb.1 hb.2,
    aval_in64 c hc.1 hc.2, aval_in64 d hd.1 hd.2, aval_in64 e he.1 he.2, aGuard, ite_true,
    aIsRawStruct, List.length_cons, List.length_nil]
  decide

private theorem shr1 (x : Int) (h1 : -(2 ^ 60 : Int) ≤ x) (h2 : x < 2 ^ 60) :
    aFxShrInt x 1 = x / 2 := shr_pow x 1 (by decide) h1 h2

private theorem shl1 (x : Int) (h1 : -(2 ^ 60 : Int) ≤ x * 2) (h2 : x * 2 < 2 ^ 60) :
    aFxShlInt x 1 = x * 2 := shl_pow x 1 (by decide) h1 h2

private theorem divsteps_step_eval [AValModel] (fuel : Nat) (i delta f g u v q r : Int)
    (hi : 0 ≤ i ∧ i < 26)
    (hdb : -1000 ≤ delta ∧ delta ≤ 1000)
    (hf : -(2 ^ 52 : Int) ≤ f ∧ f < 2 ^ 52)
    (hg : -(2 ^ 52 : Int) ≤ g ∧ g < 2 ^ 52)
    (hu : -(2 ^ 27 : Int) ≤ u ∧ u ≤ 2 ^ 27)
    (hv : -(2 ^ 27 : Int) ≤ v ∧ v ≤ 2 ^ 27)
    (hq : -(2 ^ 27 : Int) ≤ q ∧ q ≤ 2 ^ 27)
    (hr : -(2 ^ 27 : Int) ≤ r ∧ r ≤ 2 ^ 27)
    (x : Int) (hx : x = if 0 < delta ∧ g % 2 = 1 then -1 else 0)
    (nf ng nu nv nq nr nd c g1 u1 v1 q1 r1 : Int)
    (hnf_d : nf = if x = -1 then g else f)
    (hng_d : ng = if x = -1 then -f else g)
    (hnu_d : nu = if x = -1 then q else u)
    (hnv_d : nv = if x = -1 then r else v)
    (hnq_d : nq = if x = -1 then -u else q)
    (hnr_d : nr = if x = -1 then -v else r)
    (hnd_d : nd = (if x = -1 then -delta else delta) + 2)
    (hc_d : c = -(ng % 2))
    (hg1_d : g1 = (ng + if c = -1 then nf else 0) / 2)
    (hu1_d : u1 = nu * 2) (hv1_d : v1 = nv * 2)
    (hq1_d : q1 = nq + if c = -1 then nu else 0)
    (hr1_d : r1 = nr + if c = -1 then nv else 0)
    (hraw : aIsRawStruct 0 "__struct_xalmv1" 5
      (divsteps fuel (AVal.int (i + 1)) (AVal.int nd) (AVal.int nf) (AVal.int g1)
        (AVal.int u1) (AVal.int v1) (AVal.int q1) (AVal.int r1)) = true) :
    divsteps (fuel + 1) (AVal.int i) (AVal.int delta) (AVal.int f) (AVal.int g)
      (AVal.int u) (AVal.int v) (AVal.int q) (AVal.int r) =
      divsteps fuel (AVal.int (i + 1)) (AVal.int nd) (AVal.int nf) (AVal.int g1)
        (AVal.int u1) (AVal.int v1) (AVal.int q1) (AVal.int r1) := by
  have hx_m : x = 0 ∨ x = -1 := by rw [hx]; split <;> simp
  have hx_b : -(2 ^ 60 : Int) ≤ x ∧ x < 2 ^ 60 := by rcases hx_m with h | h <;> rw [h] <;> omega
  have hnf_b : -(2 ^ 52 : Int) ≤ nf ∧ nf < 2 ^ 52 := by rw [hnf_d]; split <;> omega
  have hng_b : -(2 ^ 52 : Int) ≤ ng ∧ ng ≤ 2 ^ 52 := by rw [hng_d]; split <;> omega
  have hnu_b : -(2 ^ 27 : Int) ≤ nu ∧ nu ≤ 2 ^ 27 := by rw [hnu_d]; split <;> omega
  have hnv_b : -(2 ^ 27 : Int) ≤ nv ∧ nv ≤ 2 ^ 27 := by rw [hnv_d]; split <;> omega
  have hnq_b : -(2 ^ 27 : Int) ≤ nq ∧ nq ≤ 2 ^ 27 := by rw [hnq_d]; split <;> omega
  have hnr_b : -(2 ^ 27 : Int) ≤ nr ∧ nr ≤ 2 ^ 27 := by rw [hnr_d]; split <;> omega
  have hc_m : c = 0 ∨ c = -1 := by rw [hc_d]; omega
  have hc_b : -(2 ^ 60 : Int) ≤ c ∧ c < 2 ^ 60 := by rcases hc_m with h | h <;> rw [h] <;> omega
  have hge_f : aFxGe (AVal.int i) (AVal.int 26) = AVal.nil := by
    simp only [aFxGe, aval_isfix i (by omega) (by omega), show aIsFix 26 = true by rfl,
      Bool.and_self, ite_true, aBool]
    have hng26 : ¬(i ≥ 26) := by omega
    simp only [hng26, decide_false, Bool.false_eq_true, ite_false]
  simp only [divsteps,
    aval_in61 i (by omega) (by omega), aval_in61 delta (by omega) (by omega),
    aval_in61 f (by omega) (by omega), aval_in61 g (by omega) (by omega),
    aval_in61 u (by omega) (by omega), aval_in61 v (by omega) (by omega),
    aval_in61 q (by omega) (by omega), aval_in61 r (by omega) (by omega),
    aGuard, ite_true, hge_f, aTruth, Bool.false_eq_true, ite_false]
  have hfx_x : aFxAnd (aFxShr (aFxSub (AVal.int 0) (AVal.int delta)) (AVal.int 59))
      (aFxSub (AVal.int 0) (aFxAnd (AVal.int g) (AVal.int 1))) = AVal.int x := by
    have hsd : aFxSubInt 0 delta = -delta := by
      have := sub_eq 0 delta (by omega) (by omega) (by omega) (by omega) (by omega) (by omega); omega
    have h1 : aFxSub (AVal.int 0) (AVal.int delta) = AVal.int (-delta) := by
      simp only [aFxSub, aval_isfix 0 (by omega) (by omega), aval_isfix delta (by omega) (by omega),
        Bool.and_self, ite_true, hsd]
    have h2 : aFxShr (AVal.int (-delta)) (AVal.int 59) = AVal.int (if 0 < delta then -1 else 0) := by
      simp only [aFxShr, aval_isfix (-delta) (by omega) (by omega), aval_isfix 59 (by omega) (by omega),
        Bool.and_self, ite_true]
      congr 1; rw [← hsd]; exact shr59_neg_delta delta (by omega) (by omega)
    have h3 : aFxAnd (AVal.int g) (AVal.int 1) = AVal.int (g % 2) := by
      simp only [aFxAnd, aval_isfix g (by omega) (by omega), aval_isfix 1 (by omega) (by omega),
        Bool.and_self, ite_true, and1]
    have h4 : aFxSub (AVal.int 0) (AVal.int (g % 2)) = AVal.int (-(g % 2)) := by
      have := sub_eq 0 (g % 2) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
      simp only [aFxSub, aval_isfix 0 (by omega) (by omega), aval_isfix (g % 2) (by omega) (by omega),
        Bool.and_self, ite_true]; congr 1; omega
    have h5 : aFxAndInt (if 0 < delta then -1 else 0) (-(g % 2)) = x := by
      rw [hx]; have hgm : g % 2 = 0 ∨ g % 2 = 1 := by omega
      by_cases hd : 0 < delta
      · rcases hgm with hm | hm <;> simp [hd, hm] <;> decide
      · rcases hgm with hm | hm <;> simp [hd, hm] <;> decide
    rw [h1, h2, h3, h4]
    have hf1 : aIsFix (if 0 < delta then -1 else 0) = true := by split <;> decide
    simp only [aFxAnd, hf1, aval_isfix (-(g % 2)) (by omega) (by omega), Bool.and_self, ite_true, h5]
  have hneg (y : Int) (h1 : -(2 ^ 52 : Int) <= y) (h2 : y <= 2 ^ 52) :
      aFxSub (AVal.int 0) (AVal.int y) = AVal.int (-y) := by
    have := sub_eq 0 y (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    simp only [aFxSub, aval_isfix 0 (by omega) (by omega), aval_isfix y (by omega) (by omega),
      Bool.and_self, ite_true]; congr 1; omega
  rw [hfx_x, hneg f (by omega) (by omega), hneg u (by omega) (by omega), hneg v (by omega) (by omega),
    hneg delta (by omega) (by omega)]
  rw [ct_sel_aval x f g hx_b ⟨by omega, by omega⟩ ⟨by omega, by omega⟩,
      ct_sel_mask_val x f g hx_m (by omega) (by omega) (by omega) (by omega), ← hnf_d]
  rw [ct_sel_aval x g (-f) hx_b ⟨by omega, by omega⟩ ⟨by omega, by omega⟩,
      ct_sel_mask_val x g (-f) hx_m (by omega) (by omega) (by omega) (by omega), ← hng_d]
  rw [ct_sel_aval x u q hx_b ⟨by omega, by omega⟩ ⟨by omega, by omega⟩,
      ct_sel_mask_val x u q hx_m (by omega) (by omega) (by omega) (by omega), ← hnu_d]
  rw [ct_sel_aval x v r hx_b ⟨by omega, by omega⟩ ⟨by omega, by omega⟩,
      ct_sel_mask_val x v r hx_m (by omega) (by omega) (by omega) (by omega), ← hnv_d]
  rw [ct_sel_aval x q (-u) hx_b ⟨by omega, by omega⟩ ⟨by omega, by omega⟩,
      ct_sel_mask_val x q (-u) hx_m (by omega) (by omega) (by omega) (by omega), ← hnq_d]
  rw [ct_sel_aval x r (-v) hx_b ⟨by omega, by omega⟩ ⟨by omega, by omega⟩,
      ct_sel_mask_val x r (-v) hx_m (by omega) (by omega) (by omega) (by omega), ← hnr_d]
  rw [ct_sel_aval x delta (-delta) hx_b ⟨by omega, by omega⟩ ⟨by omega, by omega⟩,
      ct_sel_mask_val x delta (-delta) hx_m (by omega) (by omega) (by omega) (by omega)]
  have hfx_c : aFxSub (AVal.int 0) (aFxAnd (AVal.int ng) (AVal.int 1)) = AVal.int c := by
    have hs := sub_eq 0 (ng % 2) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    simp only [aFxAnd, aval_isfix ng (by omega) (by omega), aval_isfix 1 (by omega) (by omega),
      Bool.and_self, ite_true, and1, aFxSub, aval_isfix 0 (by omega) (by omega),
      aval_isfix (ng % 2) (by omega) (by omega)]
    congr 1; rw [hc_d]; omega
  have hfx_i1 : aFxAdd (AVal.int i) (AVal.int 1) = AVal.int (i + 1) := by
    simp only [aFxAdd, aval_isfix i (by omega) (by omega), aval_isfix 1 (by omega) (by omega),
      Bool.and_self, ite_true, add_eq i 1 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
  have hfx_nd : aFxAdd (AVal.int (if x = -1 then -delta else delta)) (AVal.int 2) = AVal.int nd := by
    have h1 : -(2 ^ 60 : Int) ≤ (if x = -1 then -delta else delta) ∧ (if x = -1 then -delta else delta) < 2 ^ 60 := by split <;> omega
    simp only [aFxAdd, aval_isfix _ h1.1 h1.2, aval_isfix 2 (by omega) (by omega), Bool.and_self, ite_true,
      add_eq _ 2 h1.1 h1.2 (by omega) (by omega) (by omega) (by omega), hnd_d]
  have hfx_g1 : aFxShr (aFxAdd (AVal.int ng) (aFxAnd (AVal.int nf) (AVal.int c))) (AVal.int 1) = AVal.int g1 := by
    have hca : aFxAnd (AVal.int nf) (AVal.int c) = AVal.int (if c = -1 then nf else 0) := by
      simp only [aFxAnd, aval_isfix nf (by omega) (by omega), aval_isfix c hc_b.1 hc_b.2,
        Bool.and_self, ite_true, and_neg1_mask c hc_m nf (by omega) (by omega)]
    rw [hca]
    have h1 : -(2 ^ 52 : Int) ≤ (if c = -1 then nf else 0) ∧ (if c = -1 then nf else 0) < 2 ^ 52 := by split <;> omega
    have hsum : aFxAdd (AVal.int ng) (AVal.int (if c = -1 then nf else 0)) = AVal.int (ng + if c = -1 then nf else 0) := by
      simp only [aFxAdd, aval_isfix ng (by omega) (by omega),
        aval_isfix (if c = -1 then nf else 0) (by omega) (by omega), Bool.and_self, ite_true,
        add_eq ng (if c = -1 then nf else 0) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    rw [hsum]
    simp only [aFxShr, aval_isfix (ng + if c = -1 then nf else 0) (by omega) (by omega),
      aval_isfix 1 (by omega) (by omega), Bool.and_self, ite_true,
      shr1 (ng + if c = -1 then nf else 0) (by omega) (by omega), hg1_d]
  have hfx_u1 : aFxShl (AVal.int nu) (AVal.int 1) = AVal.int u1 := by
    simp only [aFxShl, aval_isfix nu (by omega) (by omega), aval_isfix 1 (by omega) (by omega),
      Bool.and_self, ite_true, shl1 nu (by omega) (by omega), hu1_d]
  have hfx_v1 : aFxShl (AVal.int nv) (AVal.int 1) = AVal.int v1 := by
    simp only [aFxShl, aval_isfix nv (by omega) (by omega), aval_isfix 1 (by omega) (by omega),
      Bool.and_self, ite_true, shl1 nv (by omega) (by omega), hv1_d]
  have hqr (a b w : Int) (ha : -(2 ^ 27 : Int) <= a /\ a <= 2 ^ 27) (hb : -(2 ^ 27 : Int) <= b /\ b <= 2 ^ 27)
      (hw : w = a + if c = -1 then b else 0) : aFxAdd (AVal.int a) (aFxAnd (AVal.int b) (AVal.int c)) = AVal.int w := by
    have hca : aFxAnd (AVal.int b) (AVal.int c) = AVal.int (if c = -1 then b else 0) := by
      simp only [aFxAnd, aval_isfix b (by omega) (by omega), aval_isfix c hc_b.1 hc_b.2,
        Bool.and_self, ite_true, and_neg1_mask c hc_m b (by omega) (by omega)]
    rw [hca]
    have h3 : -(2 ^ 27 : Int) <= (if c = -1 then b else 0) /\ (if c = -1 then b else 0) <= 2 ^ 27 := by
      split <;> omega
    simp only [aFxAdd, aval_isfix a (by omega) (by omega),
      aval_isfix (if c = -1 then b else 0) (by omega) (by omega), Bool.and_self, ite_true,
      add_eq a (if c = -1 then b else 0) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega), hw]
  have hfx_q1 := hqr nq nu q1 hnq_b hnu_b hq1_d
  have hfx_r1 := hqr nr nv r1 hnr_b hnv_b hr1_d
  rw [hfx_c, hfx_i1, hfx_nd, hfx_g1, hfx_u1, hfx_v1, hfx_q1, hfx_r1]
  simp only [aGuardTy, hraw, ite_true]

private theorem range_from_sum (a b : Int) (h : (a.natAbs : Int) + (b.natAbs : Int) ≤ 2 ^ 27) :
    (-(2 ^ 60 : Int) ≤ a ∧ a < 2 ^ 60) ∧ (-(2 ^ 60 : Int) ≤ b ∧ b < 2 ^ 60) := by omega

private theorem range_from_bounds (a lo hi : Int) (h1 : -10000 ≤ lo) (h2 : hi ≤ 10000)
    (hlo : lo ≤ a) (hhi : a ≤ hi) : -(2 ^ 60 : Int) ≤ a ∧ a < 2 ^ 60 := by omega

private theorem divsteps_step_arith (delta f g u v q r bound : Int)
    (hodd : delta % 2 ≠ 0)
    (hf : -(2 ^ 52 : Int) ≤ f ∧ f < 2 ^ 52) (hg : -(2 ^ 52 : Int) ≤ g ∧ g < 2 ^ 52)
    (hb0 : 0 ≤ bound)
    (huv : Int.natAbs u + Int.natAbs v ≤ bound.toNat)
    (hqr : Int.natAbs q + Int.natAbs r ≤ bound.toNat)
    (x : Int) (hx : x = if 0 < delta ∧ g % 2 = 1 then -1 else 0)
    (nf ng nu nv nq nr nd c g1 u1 v1 q1 r1 : Int)
    (hnf_d : nf = if x = -1 then g else f)
    (hng_d : ng = if x = -1 then -f else g)
    (hnu_d : nu = if x = -1 then q else u)
    (hnv_d : nv = if x = -1 then r else v)
    (hnq_d : nq = if x = -1 then -u else q)
    (hnr_d : nr = if x = -1 then -v else r)
    (hnd_d : nd = (if x = -1 then -delta else delta) + 2)
    (hc_d : c = -(ng % 2))
    (hg1_d : g1 = (ng + if c = -1 then nf else 0) / 2)
    (hu1_d : u1 = nu * 2) (hv1_d : v1 = nv * 2)
    (hq1_d : q1 = nq + if c = -1 then nu else 0)
    (hr1_d : r1 = nr + if c = -1 then nv else 0) :
    u1 * r1 - v1 * q1 = (u * r - v * q) * 2 ∧
    nd % 2 ≠ 0 ∧
    (-(2 ^ 52 : Int) ≤ nf ∧ nf < 2 ^ 52) ∧
    (-(2 ^ 52 : Int) ≤ g1 ∧ g1 < 2 ^ 52) ∧
    Int.natAbs u1 + Int.natAbs v1 ≤ (bound * 2).toNat ∧
    Int.natAbs q1 + Int.natAbs r1 ≤ (bound * 2).toNat ∧
    nd.natAbs ≤ delta.natAbs + 2 := by
  have hswap_det : nu * nr - nv * nq = u * r - v * q := by
    rw [hnu_d, hnv_d, hnq_d, hnr_d]
    by_cases hx1 : x = -1
    · simp only [hx1, ite_true]
      have h1 : q * -v = -(v * q) := by rw [Int.mul_neg, Int.mul_comm]
      have h2 : r * -u = -(u * r) := by rw [Int.mul_neg, Int.mul_comm]
      omega
    · simp only [hx1, ite_false]
  have hdet : u1 * r1 - v1 * q1 = (u * r - v * q) * 2 := by
    rw [hu1_d, hv1_d, hq1_d, hr1_d]
    by_cases hc1 : c = -1
    · simp only [hc1, ite_true, Int.mul_add]
      have h1 : nu * 2 * nr = (nu * nr) * 2 := by ac_rfl
      have h3 : nv * 2 * nq = (nv * nq) * 2 := by ac_rfl
      have hcancel : nu * 2 * nv = nv * 2 * nu := by ac_rfl
      omega
    · simp only [hc1, ite_false, Int.add_zero]
      have h1 : nu * 2 * nr = (nu * nr) * 2 := by ac_rfl
      have h2 : nv * 2 * nq = (nv * nq) * 2 := by ac_rfl
      omega
  have hnf_b : -(2 ^ 52 : Int) ≤ nf ∧ nf < 2 ^ 52 := by
    rw [hnf_d]; by_cases hx1 : x = -1 <;> simp only [hx1, ite_true, ite_false] <;> omega
  have hng_b : -(2 ^ 52 : Int) ≤ ng ∧ ng ≤ 2 ^ 52 := by
    rw [hng_d]; by_cases hx1 : x = -1 <;> simp only [hx1, ite_true, ite_false] <;> omega
  have hg1_b : -(2 ^ 52 : Int) ≤ g1 ∧ g1 < 2 ^ 52 := by
    rw [hg1_d]; by_cases hc1 : c = -1 <;> simp only [hc1, ite_true, ite_false] <;> omega
  have hnuv : Int.natAbs nu + Int.natAbs nv ≤ bound.toNat := by
    rw [hnu_d, hnv_d]; by_cases hx1 : x = -1 <;> simp only [hx1, ite_true, ite_false] <;> omega
  have hnqr : Int.natAbs nq + Int.natAbs nr ≤ bound.toNat := by
    rw [hnq_d, hnr_d]; by_cases hx1 : x = -1 <;> simp only [hx1, ite_true, ite_false] <;> omega
  have hb2 : (bound * 2).toNat = bound.toNat * 2 := by
    have : bound = (bound.toNat : Int) := (Int.toNat_of_nonneg hb0).symm
    conv => lhs; rw [this]
    have : ((bound.toNat : Int) * 2) = ((bound.toNat * 2 : Nat) : Int) := by rfl
    rw [this, Int.toNat_natCast]
  have huv1 : Int.natAbs u1 + Int.natAbs v1 ≤ (bound * 2).toNat := by
    rw [hu1_d, hv1_d, hb2]
    have hu2 : (nu * 2).natAbs = nu.natAbs * 2 := by rw [Int.natAbs_mul]; rfl
    have hv2 : (nv * 2).natAbs = nv.natAbs * 2 := by rw [Int.natAbs_mul]; rfl
    rw [hu2, hv2, ← Nat.add_mul]
    exact Nat.mul_le_mul_right 2 hnuv
  have hqr1 : Int.natAbs q1 + Int.natAbs r1 ≤ (bound * 2).toNat := by
    rw [hq1_d, hr1_d, hb2, Nat.mul_two]
    by_cases hc1 : c = -1
    · simp only [hc1, ite_true]
      have h1 := Int.natAbs_add_le nq nu
      have h2 := Int.natAbs_add_le nr nv
      calc
        (nq + nu).natAbs + (nr + nv).natAbs
            ≤ (nq.natAbs + nu.natAbs) + (nr.natAbs + nv.natAbs) := Nat.add_le_add h1 h2
        _ = (nq.natAbs + nr.natAbs) + (nu.natAbs + nv.natAbs) := by ac_rfl
        _ ≤ bound.toNat + bound.toNat := Nat.add_le_add hnqr hnuv
    · simp only [hc1, ite_false, Int.add_zero]
      exact Nat.le_trans hnqr (Nat.le_add_right _ _)
  have hnd_all : nd % 2 ≠ 0 ∧ nd.natAbs ≤ delta.natAbs + 2 := by
    rw [hnd_d]
    clear hx hf hg huv hqr hnf_d hng_d hnu_d hnv_d hnq_d hnr_d hc_d hg1_d hu1_d hv1_d hq1_d hr1_d hswap_det hdet hnf_b hng_b hg1_b hnuv hnqr huv1 hqr1 hb2
    by_cases hx1 : x = -1 <;> simp only [hx1, ite_true, ite_false] <;> omega
  exact ⟨hdet, hnd_all.1, hnf_b, hg1_b, huv1, hqr1, hnd_all.2⟩

/-- Inductive step invariants for the extracted Bernstein-Yang SafeGCD divsteps kernel:
for any remaining step count k = 26 - i, the 2x2 transition matrix determinant doubles at every step,
delta stays odd with bounded magnitude, and the L1 row norms double at most by 2^k without 61-bit overflow. -/
theorem divsteps_invariants [AValModel] (k : Nat) (hk : k ≤ 26) (fuel : Nat) (hfuel : k < fuel)
    (delta f g u v q r bound : Int)
    (hodd : delta % 2 ≠ 0)
    (hdb : delta.natAbs + 2 * k ≤ 1000)
    (hf : -(2 ^ 52 : Int) ≤ f ∧ f < 2 ^ 52)
    (hg : -(2 ^ 52 : Int) ≤ g ∧ g < 2 ^ 52)
    (hb0 : 0 ≤ bound)
    (hb1 : bound * (2 ^ k : Int) ≤ 2 ^ 27)
    (huv : Int.natAbs u + Int.natAbs v ≤ bound.toNat)
    (hqr : Int.natAbs q + Int.natAbs r ≤ bound.toNat) :
    ∃ delta' u' v' q' r' : Int,
      divsteps fuel (AVal.int (26 - k)) (AVal.int delta) (AVal.int f) (AVal.int g)
        (AVal.int u) (AVal.int v) (AVal.int q) (AVal.int r) =
        make_xalmv1 (AVal.int delta') (AVal.int u') (AVal.int v') (AVal.int q') (AVal.int r') ∧
      u' * r' - v' * q' = (u * r - v * q) * (2 ^ k : Int) ∧
      delta' % 2 ≠ 0 ∧
      -(delta.natAbs + 2 * k : Int) ≤ delta' ∧ delta' ≤ (delta.natAbs + 2 * k : Int) ∧
      (Int.natAbs u' + Int.natAbs v' : Int) ≤ bound * (2 ^ k : Int) ∧
      (Int.natAbs q' + Int.natAbs r' : Int) ≤ bound * (2 ^ k : Int) := by
  induction k generalizing fuel delta f g u v q r bound with
  | zero =>
    cases fuel with
    | zero => omega
    | succ fuel =>
      have hu : -(2 ^ 27 : Int) ≤ u ∧ u ≤ 2 ^ 27 := by omega
      have hv : -(2 ^ 27 : Int) ≤ v ∧ v ≤ 2 ^ 27 := by omega
      have hq : -(2 ^ 27 : Int) ≤ q ∧ q ≤ 2 ^ 27 := by omega
      have hr : -(2 ^ 27 : Int) ≤ r ∧ r ≤ 2 ^ 27 := by omega
      refine ⟨delta, u, v, q, r, ?_, by simp, hodd, by omega, by omega, by omega, by omega⟩
      have h26 : (26 - ((0 : Nat) : Int)) = 26 := by decide
      rw [h26]
      simp only [divsteps,
        aval_in61 26 (by omega) (by omega), aval_in61 delta (by omega) (by omega),
        aval_in61 f (by omega) (by omega), aval_in61 g (by omega) (by omega),
        aval_in61 u (by omega) (by omega), aval_in61 v (by omega) (by omega),
        aval_in61 q (by omega) (by omega), aval_in61 r (by omega) (by omega),
        aGuard, ite_true]
      have hge : aFxGe (AVal.int 26) (AVal.int 26) = aTrue := by decide
      rw [hge]
      simp only [aTruth, ite_true, aGuardTy,
        make_xalmv1_is_raw delta u v q r ⟨by omega, by omega⟩ ⟨by omega, by omega⟩
          ⟨by omega, by omega⟩ ⟨by omega, by omega⟩ ⟨by omega, by omega⟩]
  | succ k ih =>
    cases fuel with
    | zero => omega
    | succ fuel =>
      have hb27 : bound ≤ 2 ^ 27 := bound_le_2p27 bound (k + 1) hb0 hb1
      have hu : -(2 ^ 27 : Int) ≤ u ∧ u ≤ 2 ^ 27 := by omega
      have hv : -(2 ^ 27 : Int) ≤ v ∧ v ≤ 2 ^ 27 := by omega
      have hq : -(2 ^ 27 : Int) ≤ q ∧ q ≤ 2 ^ 27 := by omega
      have hr : -(2 ^ 27 : Int) ≤ r ∧ r ≤ 2 ^ 27 := by omega
      have hi_b : 0 ≤ 26 - ((k + 1 : Nat) : Int) ∧ 26 - ((k + 1 : Nat) : Int) < 26 := by omega
      have hdb_i : -1000 ≤ delta ∧ delta ≤ 1000 := by omega
      have hi_add : (26 - ((k + 1 : Nat) : Int)) + 1 = 26 - (k : Int) := by omega
      let x : Int := if 0 < delta ∧ g % 2 = 1 then -1 else 0
      let nf := if x = -1 then g else f
      let ng := if x = -1 then -f else g
      let nu := if x = -1 then q else u
      let nv := if x = -1 then r else v
      let nq := if x = -1 then -u else q
      let nr := if x = -1 then -v else r
      let nd := (if x = -1 then -delta else delta) + 2
      let c : Int := -(ng % 2)
      let g1 := (ng + if c = -1 then nf else 0) / 2
      let u1 := nu * 2
      let v1 := nv * 2
      let q1 := nq + if c = -1 then nu else 0
      let r1 := nr + if c = -1 then nv else 0
      obtain ⟨hdet_step, hnd_odd, hnf_b, hg1_b, huv1, hqr1, hnd_abs⟩ :=
        divsteps_step_arith delta f g u v q r bound hodd hf hg hb0 huv hqr
          x rfl nf ng nu nv nq nr nd c g1 u1 v1 q1 r1
          rfl rfl rfl rfl rfl rfl rfl rfl rfl rfl rfl rfl rfl
      have hnd_db : nd.natAbs + 2 * k ≤ 1000 := by
        have h1 : delta.natAbs + 2 + 2 * k = delta.natAbs + 2 * (k + 1) := by omega
        exact Nat.le_trans (Nat.add_le_add_right hnd_abs (2 * k)) (h1.symm ▸ hdb)
      have hb_next : (bound * 2) * (2 ^ k : Int) ≤ 2 ^ 27 := by
        calc
          bound * 2 * (2 ^ k : Int) = bound * (2 ^ (k + 1) : Int) := by rw [Int.pow_succ]; ac_rfl
          _ ≤ 2 ^ 27 := hb1
      obtain ⟨delta', u', v', q', r', heval, hdet', hodd', hdl', hdu', huv', hqr'⟩ :=
        ih (Nat.le_of_succ_le hk) fuel (Nat.lt_of_succ_lt_succ hfuel) nd nf g1 u1 v1 q1 r1 (bound * 2)
          hnd_odd hnd_db hnf_b hg1_b (Int.mul_nonneg hb0 (by decide)) hb_next huv1 hqr1
      have huv'27 : (Int.natAbs u' + Int.natAbs v' : Int) ≤ 2 ^ 27 :=
        Int.le_trans huv' hb_next
      have hqr'27 : (Int.natAbs q' + Int.natAbs r' : Int) ≤ 2 ^ 27 :=
        Int.le_trans hqr' hb_next
      have hraw : aIsRawStruct 0 "__struct_xalmv1" 5
          (divsteps fuel (AVal.int ((26 - ((k + 1 : Nat) : Int)) + 1)) (AVal.int nd) (AVal.int nf) (AVal.int g1)
            (AVal.int u1) (AVal.int v1) (AVal.int q1) (AVal.int r1)) = true := by
        rw [hi_add, heval]
        have hnd_le : (nd.natAbs : Int) + 2 * (k : Int) ≤ 10000 := by
          have h1 : (nd.natAbs : Int) + 2 * (k : Int) = ((nd.natAbs + 2 * k : Nat) : Int) := by
            rw [Int.natCast_add, Int.natCast_mul]; rfl
          rw [h1]
          exact Int.ofNat_le.mpr (Nat.le_trans hnd_db (by decide))
        have hd'_r : -(2 ^ 60 : Int) ≤ delta' ∧ delta' < 2 ^ 60 :=
          range_from_bounds delta' (-(nd.natAbs + 2 * k : Int)) (nd.natAbs + 2 * k : Int)
            (Int.neg_le_neg hnd_le) hnd_le hdl' hdu'
        have ⟨hu'_r, hv'_r⟩ := range_from_sum u' v' huv'27
        have ⟨hq'_r, hr'_r⟩ := range_from_sum q' r' hqr'27
        exact make_xalmv1_is_raw delta' u' v' q' r' hd'_r hu'_r hv'_r hq'_r hr'_r
      have hstep := divsteps_step_eval fuel (26 - ((k + 1 : Nat) : Int)) delta f g u v q r
        hi_b hdb_i hf hg hu hv hq hr x rfl nf ng nu nv nq nr nd c g1 u1 v1 q1 r1
        rfl rfl rfl rfl rfl rfl rfl rfl rfl rfl rfl rfl rfl hraw
      have hstep' : divsteps (fuel + 1) (AVal.int (26 - ((k + 1 : Nat) : Int))) (AVal.int delta)
          (AVal.int f) (AVal.int g) (AVal.int u) (AVal.int v) (AVal.int q) (AVal.int r) =
          make_xalmv1 (AVal.int delta') (AVal.int u') (AVal.int v') (AVal.int q') (AVal.int r') := by
        refine hstep.trans ?_
        rw [hi_add]
        exact heval
      have hdl_step : (nd.natAbs : Int) + 2 * (k : Int) ≤ (delta.natAbs : Int) + 2 * ((k + 1 : Nat) : Int) := by
        have h1 : (nd.natAbs : Int) + 2 * (k : Int) = ((nd.natAbs + 2 * k : Nat) : Int) := by
          rw [Int.natCast_add, Int.natCast_mul]; rfl
        have h2 : (delta.natAbs : Int) + 2 * ((k + 1 : Nat) : Int) = ((delta.natAbs + 2 * (k + 1) : Nat) : Int) := by
          symm; rw [Int.natCast_add, Int.natCast_mul]; rfl
        rw [h1, h2]
        exact Int.ofNat_le.mpr (by have := Nat.add_le_add_right hnd_abs (2 * k); omega)
      have hdl'' : -(delta.natAbs + 2 * ((k + 1 : Nat) : Int) : Int) ≤ delta' :=
        Int.le_trans (Int.neg_le_neg hdl_step) hdl'
      have hdu'' : delta' ≤ (delta.natAbs + 2 * ((k + 1 : Nat) : Int) : Int) :=
        Int.le_trans hdu' hdl_step
      refine ⟨delta', u', v', q', r', hstep', ?_, hodd', hdl'', hdu'', ?_, ?_⟩
      · rw [hdet', hdet_step, Int.pow_succ]; ac_rfl
      · calc
          (Int.natAbs u' + Int.natAbs v' : Int) ≤ bound * 2 * (2 ^ k : Int) := huv'
          _ = bound * (2 ^ (k + 1) : Int) := by rw [Int.pow_succ]; ac_rfl
      · calc
          (Int.natAbs q' + Int.natAbs r' : Int) ≤ bound * 2 * (2 ^ k : Int) := hqr'
          _ = bound * (2 ^ (k + 1) : Int) := by rw [Int.pow_succ]; ac_rfl

/-- Top-level 26-step SafeGCD transition matrix theorem: starting from identity (1, 0, 0, 1) with delta = 1,
divsteps produces a matrix of exact determinant 2^26, odd delta in [-53, 53], and L1 row norms at most 2^26. -/
theorem divsteps_26_invariants [AValModel] (f g : Int)
    (hf : -(2 ^ 52 : Int) ≤ f ∧ f < 2 ^ 52) (hg : -(2 ^ 52 : Int) ≤ g ∧ g < 2 ^ 52) :
    ∃ delta' u' v' q' r' : Int,
      divsteps 27 (AVal.int 0) (AVal.int 1) (AVal.int f) (AVal.int g)
        (AVal.int 1) (AVal.int 0) (AVal.int 0) (AVal.int 1) =
        make_xalmv1 (AVal.int delta') (AVal.int u') (AVal.int v') (AVal.int q') (AVal.int r') ∧
      u' * r' - v' * q' = 67108864 ∧
      delta' % 2 ≠ 0 ∧ -53 ≤ delta' ∧ delta' ≤ 53 ∧
      (Int.natAbs u' + Int.natAbs v' : Int) ≤ 67108864 ∧
      (Int.natAbs q' + Int.natAbs r' : Int) ≤ 67108864 := by
  obtain ⟨d', u', v', q', r', he, hdet, hodd, hdl, hdu, huv, hqr⟩ :=
    divsteps_invariants 26 (by decide) 27 (by decide) 1 f g 1 0 0 1 1
      (by decide) (by omega) hf hg (by decide) (by decide) (by decide) (by decide)
  exact ⟨d', u', v', q', r', he, by simpa using hdet, hodd, by omega, by omega, by simpa using huv, by simpa using hqr⟩

/-! ## Montgomery product modulo N

`sn-mul` sums the same digit columns as the field product, clears ten low columns with multiples of N, propagates
carries and subtracts N once. -/

/-- Eliminate the low column modulo N: `q` clears it because 33602639 inverts -N modulo 2^26, and `q * N` is added
through the signed radix-2^26 coefficients of N. The operation order matches the extracted column updates. -/
private def scalarRound : List Int → Int × List Int
  | t :: c1 :: c2 :: c3 :: c4 :: c5 :: c6 :: c7 :: c8 :: c9 :: cs =>
    let q := aFxAndInt (aFxMulInt (aFxAndInt t 67108863) 33602639) 67108863
    (q, aFxSubInt (aFxAddInt c1 (aFxShrInt (aFxSubInt t (aFxMulInt q 60611247)) 26)) (aFxMulInt q 26038080) ::
      aFxSubInt c2 (aFxMulInt q 35107012) :: aFxSubInt c3 (aFxMulInt q 21586849) ::
      aFxSubInt c4 (aFxMulInt q 4397317) :: c5 :: c6 ::
      aFxAddInt c7 (aFxShlInt q 10) :: aFxSubInt c8 (aFxShlInt q 16) ::
      aFxAddInt c9 (aFxShlInt q 22) :: cs)
  | _ => (0, [])

private def scalarReduce : Nat → List Int → List Int
  | 0, cs => cs
  | n + 1, cs => scalarReduce n (scalarRound cs).2

private theorem mulc_eq (q c : Int) (hq : 0 ≤ q ∧ q < 2 ^ 26) (hc : 0 ≤ c ∧ c < 2 ^ 26) :
    aFxMulInt q c = q * c := by
  have h0 := Int.mul_nonneg hq.1 hc.1
  have h1 := Int.mul_le_mul_of_nonneg_right (show q ≤ 2 ^ 26 by omega) hc.1
  exact mul_eq q c ⟨by omega, by omega⟩ ⟨by omega, by omega⟩ ⟨by omega, by omega⟩

private theorem scalarRound_spec (cs : List Int) (m : Int) (hl : 10 ≤ cs.length)
    (hm : 2 ^ 58 ≤ m ∧ m ≤ 2 ^ 58 + 10 * 2 ^ 53) (hc : bounded m cs) :
    let (q, ds) := scalarRound cs
    0 ≤ q ∧ q < B ∧ ds.length + 1 = cs.length ∧ bounded (m + 2 ^ 53) ds ∧
      B * eval26 ds = eval26 cs + q * N := by
  obtain ⟨t, c1, c2, c3, c4, c5, c6, c7, c8, c9, cs, rfl⟩ : ∃ t c1 c2 c3 c4 c5 c6 c7 c8 c9 ds,
      cs = t :: c1 :: c2 :: c3 :: c4 :: c5 :: c6 :: c7 :: c8 :: c9 :: ds := by
    iterate 10 (rcases cs with _ | ⟨_, cs⟩; · simp at hl)
    exact ⟨_, _, _, _, _, _, _, _, _, _, _, rfl⟩
  simp only [bounded] at hc
  obtain ⟨ht, h1, h2, h3, h4, h5, h6, h7, h8, h9, htail⟩ := hc
  dsimp only [scalarRound]
  rw [and26 t, mulc_eq (t % 2 ^ 26) 33602639 (by omega) (by decide), and26]
  generalize hq : t % 2 ^ 26 * 33602639 % 2 ^ 26 = q
  have hq' : 0 ≤ q ∧ q < 2 ^ 26 := by omega
  simp only [mulc_eq q _ hq' ⟨(by decide : (0 : Int) ≤ 60611247), by decide⟩,
    mulc_eq q _ hq' ⟨(by decide : (0 : Int) ≤ 26038080), by decide⟩,
    mulc_eq q _ hq' ⟨(by decide : (0 : Int) ≤ 35107012), by decide⟩,
    mulc_eq q _ hq' ⟨(by decide : (0 : Int) ≤ 21586849), by decide⟩,
    mulc_eq q _ hq' ⟨(by decide : (0 : Int) ≤ 4397317), by decide⟩]
  simp (disch := omega) only [shl10, shl16, shl22, add_eq, sub_eq, shr26, B]
  have hdvd : 67108864 * ((t - q * 60611247) / 67108864) = t - q * 60611247 := by omega
  generalize (t - q * 60611247) / 67108864 = u at hdvd ⊢
  refine ⟨by omega, by omega, rfl, ?_, ?_⟩
  · simp only [bounded]
    exact ⟨⟨by omega, by omega⟩, ⟨by omega, by omega⟩, ⟨by omega, by omega⟩,
      ⟨by omega, by omega⟩, ⟨by omega, by omega⟩, ⟨by omega, by omega⟩,
      ⟨by omega, by omega⟩, ⟨by omega, by omega⟩, ⟨by omega, by omega⟩, bounded_mono htail (by omega)⟩
  · simp only [eval26, N, B]
    omega

private theorem scalarReduce_spec (n : Nat) (cs : List Int) (m : Int)
    (hl : cs.length = n + 10) (hm : 2 ^ 58 ≤ m)
    (hm' : m + (n : Int) * 2 ^ 53 ≤ 2 ^ 58 + 10 * 2 ^ 53) (hc : bounded m cs) :
    let ds := scalarReduce n cs
    ds.length = 10 ∧ bounded (2 ^ 58 + 10 * 2 ^ 53) ds ∧
      ∃ q, 0 ≤ q ∧ q < B ^ n ∧ B ^ n * eval26 ds = eval26 cs + q * N := by
  induction n generalizing cs m with
  | zero => exact ⟨hl, bounded_mono hc (by omega), 0, by decide, by decide, by simp [scalarReduce]⟩
  | succ n ih =>
    have hs := scalarRound_spec cs m (by omega) ⟨hm, by omega⟩ hc
    generalize h : scalarRound cs = round at hs
    obtain ⟨q, ds⟩ := round
    obtain ⟨hq0, hqB, hlen, hbound, hval⟩ := hs
    obtain ⟨hln, hb, q', hq'0, hq'B, hrec⟩ := ih ds (m + 2 ^ 53) (by omega) (by omega) (by omega) hbound
    simp only [scalarReduce, h, Int.pow_succ]
    refine ⟨hln, hb, q + B * q', by simp only [B]; omega, by simp only [B] at *; omega, ?_⟩
    calc
      B ^ n * B * eval26 (scalarReduce n ds) = B * (B ^ n * eval26 (scalarReduce n ds)) := by
        rw [Int.mul_left_comm B, Int.mul_assoc]
      _ = B * (eval26 ds + q' * N) := by rw [hrec]
      _ = eval26 cs + (q + B * q') * N := by
        rw [Int.mul_add, hval, Int.add_mul, Int.mul_assoc]
        exact Int.add_assoc _ _ _

/-- Carry propagation from the wider columns left by the scalar reduction. -/
private theorem carry26_wide (x : Int) (xs : List Int) (hx : -(2 ^ 59 : Int) - 2 ^ 34 < x ∧ x < 2 ^ 59 + 2 ^ 34)
    (hs : bounded (2 ^ 59) xs) :
    let ys := carry26 x xs
    ys.length = xs.length + 1 ∧ carried ys ∧ eval26 ys = eval26 (x :: xs) := by
  induction xs generalizing x with
  | nil => exact ⟨rfl, trivial, rfl⟩
  | cons y ys ih =>
    have hy := hs.1
    dsimp only [carry26]
    rw [and26, shr26 _ (by omega) (by omega)]
    simp only [B]
    rw [add_eq _ _ (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)]
    obtain ⟨hl, hcarry, hv⟩ := ih (y + x / 67108864) ⟨by omega, by omega⟩ hs.2
    refine ⟨by simp only [List.length_cons, hl], ?_, ?_⟩
    · cases ys <;> exact ⟨⟨by omega, by change _ % 67108864 < 67108864; omega⟩, hcarry⟩
    · simp only [eval26, B] at hv ⊢
      rw [hv]
      omega

/-- The packed limbs pass through the six-limb subtraction with the bits above 2^260 as the sixth limb. -/
private def scalarPack (ds : List Int) : Xalmv1 :=
  let p := pack26 ds
  sn_sub_n_if_ge_typed p.v0 p.v1 p.v2 p.v3 (aFxAndInt p.v4 4503599627370495) (aFxShrInt p.v4 52)

private def scalarFinish (cs : List Int) : Xalmv1 :=
  match scalarReduce 10 cs with
  | x :: xs => scalarPack (carry26 x xs)
  | [] => ⟨0, 0, 0, 0, 0⟩

private theorem scalarFinish_spec (cs : List Int) (hl : cs.length = 20) (hc : bounded (2 ^ 58) cs)
    (hv : 0 ≤ eval26 cs ∧ eval26 cs < R * N) :
    normal (scalarFinish cs) ∧ ∃ v q, value (scalarFinish cs) = v % N ∧ R * v = eval26 cs + q * N := by
  have h := scalarReduce_spec 10 cs (2 ^ 58) hl (by decide) (by decide) hc
  generalize he : scalarReduce 10 cs = ds at h
  obtain ⟨hdlen, hb, q, hq0, hqR, hred⟩ := h
  change q < R at hqR
  change R * eval26 ds = _ at hred
  have hval : 0 ≤ eval26 ds ∧ eval26 ds < 2 * N := by
    unfold R N at *
    omega
  cases ds with
  | nil => simp at hdlen
  | cons x xs =>
    have hb' := bounded_mono hb.2 (show (2 ^ 58 + 10 * 2 ^ 53 : Int) ≤ 2 ^ 59 by decide)
    obtain ⟨hlen, hcarried, hcarry⟩ := carry26_wide x xs ⟨by have := hb.1.1; omega, by have := hb.1.2; omega⟩ hb'
    obtain ⟨hn, hp⟩ := pack26_spec (carry26 x xs) (hlen.trans hdlen) hcarried
      (by rw [hcarry]; exact ⟨hval.1, by unfold P N at *; omega⟩)
    rw [hcarry] at hp
    simp only [scalarFinish, he, scalarPack]
    generalize pack26 (carry26 x xs) = p at hn hp
    have hd := hn.2.2.2.2
    unfold digit at hd
    have h4 : aFxAndInt p.v4 4503599627370495 = p.v4 := by rw [and52]; omega
    have h5 : aFxShrInt p.v4 52 = 0 := by rw [shr52 _ (by omega) (by omega)]; omega
    rw [h4, h5]
    have hs := scalar_reduce_spec p hn (by rw [hp]; exact hval.2)
    unfold sn_reduce_typed at hs
    exact ⟨hs.1, eval26 (x :: xs), q, by rw [hs.2, hp], hred⟩

/-- Inverse of the Montgomery radix 2^260 modulo the group order N. -/
def ScalarRInv : Int := 0x760d0662c4905c1f007f8b6041e607723e52fcea1d4fbc5527830544c82cf81b

/-- `ScalarRInv` really is the inverse of the radix, so the scalar product theorems fix one residue. -/
private theorem scalar_radix_inverse : (R * ScalarRInv) % N = 1 := by decide

private theorem scalar_apply_radix_inverse (x y : Int) (h : (R * x) % N = y % N) :
    x % N = (y * ScalarRInv) % N := by
  calc
    x % N = ((R * ScalarRInv) * x) % N := by
      rw [Int.mul_emod (R * ScalarRInv) x, scalar_radix_inverse, Int.one_mul, Int.emod_emod]
    _ = ((R * x) * ScalarRInv) % N := by congr 1; ac_rfl
    _ = (y * ScalarRInv) % N := by rw [Int.mul_emod (R * x) ScalarRInv, h, ← Int.mul_emod]

private theorem lazy_nonneg (a : Xalmv1) (ha : lazyLimbs a) : 0 ≤ value a := by
  unfold lazyLimbs at ha
  unfold value val5
  omega

/-- The extracted scalar product returns the canonical residue of a * b / 2^260 modulo N. The inputs need not be
canonical: limbs may reach 2^53 as long as the product of the two values stays below 2^260 * N. -/
theorem sn_mul_montgomery (a b : Xalmv1) (ha : lazyLimbs a) (hb : lazyLimbs b)
    (hab : value a * value b < R * N) :
    let r := sn_mul_typed a.v0 a.v1 a.v2 a.v3 a.v4 b.v0 b.v1 b.v2 b.v3 b.v4
    normal r ∧ 0 ≤ value r ∧ value r < N ∧ value r = (value a * value b * ScalarRInv) % N := by
  have hbody : sn_mul_typed a.v0 a.v1 a.v2 a.v3 a.v4 b.v0 b.v1 b.v2 b.v3 b.v4 = scalarFinish (mulColumns a b) := by
    unfold sn_mul_typed
    extract_lets x0 x1 x2 x3 x4 x5 x6 x7 x8 x9 y0 y1 y2 y3 y4 y5 y6 y7 y8 y9
      cc0 cc1 cc2 cc3 cc4 cc5 cc6 cc7 cc8 cc9 cc10 cc11 cc12 cc13 cc14 cc15 cc16 cc17 cc18
      tt0 qq0 tt1 qq1 tt2 qq2 tt3 qq3 tt4 qq4 tt5 qq5 tt6 qq6 tt7 qq7 tt8 qq8 tt9 qq9
      uu0 uu1 uu2 uu3 uu4 uu5 uu6 uu7 uu8 uu9
    have hcols : mulColumns a b =
        [cc0, cc1, cc2, cc3, cc4, cc5, cc6, cc7, cc8, cc9,
          cc10, cc11, cc12, cc13, cc14, cc15, cc16, cc17, cc18, 0] := rfl
    have hround (t c1 c2 c3 c4 c5 c6 c7 c8 c9 : Int) (cs : List Int) (n : Nat) (q t1 : Int)
        (hq : q = aFxAndInt (aFxMulInt (aFxAndInt t 67108863) 33602639) 67108863)
        (ht1 : t1 = aFxSubInt (aFxAddInt c1 (aFxShrInt (aFxSubInt t (aFxMulInt q 60611247)) 26))
          (aFxMulInt q 26038080)) :
        scalarReduce (n + 1) (t :: c1 :: c2 :: c3 :: c4 :: c5 :: c6 :: c7 :: c8 :: c9 :: cs) =
        scalarReduce n (t1 :: aFxSubInt c2 (aFxMulInt q 35107012) :: aFxSubInt c3 (aFxMulInt q 21586849) ::
          aFxSubInt c4 (aFxMulInt q 4397317) :: c5 :: c6 :: aFxAddInt c7 (aFxShlInt q 10) ::
          aFxSubInt c8 (aFxShlInt q 16) :: aFxAddInt c9 (aFxShlInt q 22) :: cs) := by
      subst hq; subst ht1; rfl
    have hcarry (x y u : Int) (ys : List Int) (hu : u = aFxAddInt y (aFxShrInt x 26)) :
        carry26 x (y :: ys) = aFxAndInt x 67108863 :: carry26 u ys := by
      subst hu; rfl
    rw [hcols]
    unfold scalarFinish
    rw [hround tt0 _ _ _ _ _ _ _ _ _ _ 9 qq0 tt1 rfl rfl]
    rw [hround tt1 _ _ _ _ _ _ _ _ _ _ 8 qq1 tt2 rfl rfl]
    rw [hround tt2 _ _ _ _ _ _ _ _ _ _ 7 qq2 tt3 rfl rfl]
    rw [hround tt3 _ _ _ _ _ _ _ _ _ _ 6 qq3 tt4 rfl rfl]
    rw [hround tt4 _ _ _ _ _ _ _ _ _ _ 5 qq4 tt5 rfl rfl]
    rw [hround tt5 _ _ _ _ _ _ _ _ _ _ 4 qq5 tt6 rfl rfl]
    rw [hround tt6 _ _ _ _ _ _ _ _ _ _ 3 qq6 tt7 rfl rfl]
    rw [hround tt7 _ _ _ _ _ _ _ _ _ _ 2 qq7 tt8 rfl rfl]
    rw [hround tt8 _ _ _ _ _ _ _ _ _ _ 1 qq8 tt9 rfl rfl]
    rw [hround tt9 _ _ _ _ _ _ _ _ _ _ 0 qq9 uu0 rfl rfl]
    change _ = scalarPack (carry26 uu0 _)
    rw [hcarry uu0 _ uu1 _ rfl, hcarry uu1 _ uu2 _ rfl, hcarry uu2 _ uu3 _ rfl,
      hcarry uu3 _ uu4 _ rfl, hcarry uu4 _ uu5 _ rfl, hcarry uu5 _ uu6 _ rfl,
      hcarry uu6 _ uu7 _ rfl, hcarry uu7 _ uu8 _ rfl, hcarry uu8 _ uu9 _ rfl]
    rfl
  dsimp only
  rw [hbody]
  obtain ⟨hbound, hv⟩ := mulColumns_spec a b ha hb
  obtain ⟨hn, v, q, hr, hq⟩ := scalarFinish_spec (mulColumns a b) (by simp [mulColumns, columns]) hbound
    (by rw [hv]; exact ⟨Int.mul_nonneg (lazy_nonneg a ha) (lazy_nonneg b hb), hab⟩)
  refine ⟨hn, ?_, ?_, ?_⟩
  · rw [hr]; exact Int.emod_nonneg _ (by decide)
  · rw [hr]; exact Int.emod_lt_of_pos _ (by decide)
  · rw [hr]; exact scalar_apply_radix_inverse _ _ (by rw [hq, hv, Int.add_mul_emod_self_right])

/-- Every pair of values below 2^256, canonical or not, is inside the input range of the scalar product. -/
private theorem scalar_product_range (a b : Xalmv1) (hb : normal b)
    (hav : value a < 2 ^ 256) (hbv : value b < 2 ^ 256) : value a * value b < R * N := by
  have h1 := Int.mul_le_mul_of_nonneg_right (Int.le_of_lt hav) (val_bounds b hb).1
  have h2 := Int.mul_lt_mul_of_pos_left hbv (show (0 : Int) < 2 ^ 256 by decide)
  have h3 : (2 ^ 256 * 2 ^ 256 : Int) ≤ R * N := by decide
  omega

/-- The exported scalar product on all inputs below 2^256: canonical limbs of the one value below N whose product
with 2^260 is a * b modulo N. -/
theorem scalar_mul_canonical (a b : Xalmv1) (ha : normal a) (hb : normal b)
    (hav : value a < 2 ^ 256) (hbv : value b < 2 ^ 256) :
    let c := p256_scalar_mul_n_typed a.v0 a.v1 a.v2 a.v3 a.v4 b.v0 b.v1 b.v2 b.v3 b.v4
    normal c ∧ 0 ≤ value c ∧ value c < N ∧ (value c * R) % N = (value a * value b) % N := by
  dsimp only [p256_scalar_mul_n_typed]
  obtain ⟨hn, h0, hlt, he⟩ := sn_mul_montgomery a b (normal_lazy a ha) (normal_lazy b hb)
    (scalar_product_range a b hb hav hbv)
  with_reducible refine ⟨hn, h0, hlt, ?_⟩
  rw [he, Int.mul_emod, Int.emod_emod, ← Int.mul_emod]
  calc
    (value a * value b * ScalarRInv * R) % N = (value a * value b * (R * ScalarRInv)) % N := by congr 1; ac_rfl
    _ = (value a * value b) % N := by
      rw [Int.mul_emod _ (R * ScalarRInv), scalar_radix_inverse, Int.mul_one, Int.emod_emod]

/-- The two-step product used by signing and verification, first by R^2 and then by b, is plain multiplication
modulo N on standard-domain scalars. -/
theorem scalar_mul_standard (a b : Xalmv1) (ha : normal a) (hb : normal b)
    (hav : value a < 2 ^ 256) (hbv : value b < 2 ^ 256) :
    let r2 := sn_r2_typed
    let m := p256_scalar_mul_n_typed a.v0 a.v1 a.v2 a.v3 a.v4 r2.v0 r2.v1 r2.v2 r2.v3 r2.v4
    let c := p256_scalar_mul_n_typed m.v0 m.v1 m.v2 m.v3 m.v4 b.v0 b.v1 b.v2 b.v3 b.v4
    normal c ∧ value c = (value a * value b) % N := by
  dsimp only [p256_scalar_mul_n_typed]
  have hr2 : normal sn_r2_typed ∧ value sn_r2_typed < 2 ^ 256 :=
    ⟨by unfold normal digit; dsimp; omega, by decide⟩
  obtain ⟨hmn, _, hmlt, hm⟩ := sn_mul_montgomery a sn_r2_typed (normal_lazy a ha) (normal_lazy _ hr2.1)
    (scalar_product_range a _ hr2.1 hav hr2.2)
  generalize sn_mul_typed a.v0 a.v1 a.v2 a.v3 a.v4 sn_r2_typed.v0 sn_r2_typed.v1 sn_r2_typed.v2 sn_r2_typed.v3
    sn_r2_typed.v4 = m at hmn hmlt hm ⊢
  obtain ⟨hcn, _, _, hc⟩ := sn_mul_montgomery m b (normal_lazy m hmn) (normal_lazy b hb)
    (scalar_product_range m b hb (by unfold N at hmlt; omega) hbv)
  with_reducible refine ⟨hcn, ?_⟩
  have hR : (R ^ 2 % N * ScalarRInv * ScalarRInv) % N = 1 := by decide
  rw [hc, hm, scalar_montgomery_r2, Int.mul_assoc, Int.mul_emod, Int.emod_emod, ← Int.mul_emod]
  calc
    (value a * (R ^ 2 % N) * ScalarRInv * (value b * ScalarRInv)) % N
        = (value a * value b * (R ^ 2 % N * ScalarRInv * ScalarRInv)) % N := by congr 1; ac_rfl
    _ = (value a * value b) % N := by rw [Int.mul_emod, hR, Int.mul_one, Int.emod_emod]

/-! ## Exported field product and square -/

private theorem canonical_product (c : Xalmv1) (x : Int) (hn : normal c) (hlt : value c < 2 * P)
    (he : value c % P = (x * RInv) % P) :
    let r := fe_canon_typed c.v0 c.v1 c.v2 c.v3 c.v4
    normal r ∧ 0 ≤ value r ∧ value r < P ∧ value r = (x * RInv) % P ∧ (value r * R) % P = x % P := by
  dsimp only
  obtain ⟨hcn, hcv⟩ := fe_canon_spec c hn hlt
  rw [he] at hcv
  have hInv : (R * RInv) % P = 1 := by decide
  refine ⟨hcn, ?_, ?_, hcv, ?_⟩
  · rw [hcv]; exact Int.emod_nonneg _ (by decide)
  · rw [hcv]; exact Int.emod_lt_of_pos _ (by decide)
  · rw [hcv, Int.mul_emod, Int.emod_emod, ← Int.mul_emod]
    calc
      (x * RInv * R) % P = (x * (R * RInv)) % P := by congr 1; ac_rfl
      _ = x % P := by rw [Int.mul_emod, hInv, Int.mul_one, Int.emod_emod]

/-- The exported field product returns the canonical residue of a * b / 2^260 modulo P. Its documented inputs are
canonical, and it stays correct for lazy limbs with values below 4 * P. -/
theorem field_mul_canonical (a b : Xalmv1) (ha : lazyLimbs a) (hb : lazyLimbs b)
    (hav : value a < 4 * P) (hbv : value b < 4 * P) :
    let c := p256_fe_mul_typed a.v0 a.v1 a.v2 a.v3 a.v4 b.v0 b.v1 b.v2 b.v3 b.v4
    normal c ∧ 0 ≤ value c ∧ value c < P ∧ value c = (value a * value b * RInv) % P ∧
      (value c * R) % P = (value a * value b) % P := by
  obtain ⟨hn, _, hr, he⟩ := fe_mul_montgomery a b ha hb hav hbv
  dsimp only [p256_fe_mul_typed]
  with_reducible exact canonical_product _ _ hn hr he

/-- The exported field square is the exported product of a value with itself, canonical and on the same inputs. -/
theorem field_sqr_canonical (a : Xalmv1) (ha : lazyLimbs a) (hav : value a < 4 * P) :
    let c := p256_fe_sqr_typed a.v0 a.v1 a.v2 a.v3 a.v4
    normal c ∧ 0 ≤ value c ∧ value c < P ∧ value c = (value a * value a * RInv) % P ∧
      (value c * R) % P = (value a * value a) % P := by
  obtain ⟨hn, _, hr, he⟩ := fe_sqr_montgomery a ha hav
  dsimp only [p256_fe_sqr_typed]
  with_reducible exact canonical_product _ _ hn hr he

/-! ## Zero test and range tests -/

private theorem or_digit (x y : Int) (hx : digit x) (hy : digit y) :
    digit (aFxOrInt x y) ∧ (aFxOrInt x y = 0 ↔ x = 0 ∧ y = 0) := by
  unfold digit at *
  have hlt : x.toNat ||| y.toNat < 2 ^ 52 := Nat.or_lt_two_pow (by omega) (by omega)
  have he : aFxOrInt x y = ((x.toNat ||| y.toNat : Nat) : Int) := by
    change aFxWrap (Int.ofNat ((x % 2305843009213693952).toNat ||| (y % 2305843009213693952).toNat)) = _
    rw [Int.emod_eq_of_lt hx.1 (by omega), Int.emod_eq_of_lt hy.1 (by omega), Int.ofNat_eq_natCast]
    exact wrap_id _ (by omega) (by omega)
  rw [he]
  have hz := @Nat.or_eq_zero_iff x.toNat y.toNat
  omega

/-- The zero test returns the all-ones mask exactly when the five normal limbs encode zero. -/
theorem ct_zero_mask_spec (a : Xalmv1) (ha : normal a) :
    ct_zero_mask_typed a.v0 a.v1 a.v2 a.v3 a.v4 = if value a = 0 then -1 else 0 := by
  obtain ⟨h0, h1, h2, h3, h4⟩ := ha
  have o3 := or_digit _ _ h3 h4
  have o2 := or_digit _ _ h2 o3.1
  have o1 := or_digit _ _ h1 o2.1
  have o0 := or_digit _ _ h0 o1.1
  unfold ct_zero_mask_typed
  generalize aFxOrInt a.v0 _ = x at o0
  have hz : x = 0 ↔ value a = 0 := by
    rw [o0.2, o1.2, o2.2, o3.2]
    unfold digit at *
    unfold value val5
    omega
  have hx := o0.1
  unfold digit at hx
  simp (disch := omega) only [sub_eq, borrow_spec, ← hz]
  by_cases h : x = 0
  · subst h; decide
  · have : (0 : Int) - x < 0 := by omega
    simp only [h, this, ite_true, ite_false]
    decide

/-- The low four steps of a five-limb borrow chain: masked digits, a borrow bit, and the exact difference. -/
private theorem borrow_chain (x0 x1 x2 x3 y0 y1 y2 y3 : Int) (hx0 : digit x0) (hx1 : digit x1) (hx2 : digit x2)
    (hx3 : digit x3) (hy0 : digit y0) (hy1 : digit y1) (hy2 : digit y2) (hy3 : digit y3) :
    let r0 := aFxSubInt x0 y0
    let b0 := borrow52_typed r0
    let r1 := aFxSubInt (aFxSubInt x1 y1) b0
    let b1 := borrow52_typed r1
    let r2 := aFxSubInt (aFxSubInt x2 y2) b1
    let b2 := borrow52_typed r2
    let r3 := aFxSubInt (aFxSubInt x3 y3) b2
    let b3 := borrow52_typed r3
    ∃ d0 d1 d2 d3, aFxAndInt r0 4503599627370495 = d0 ∧ aFxAndInt r1 4503599627370495 = d1 ∧
      aFxAndInt r2 4503599627370495 = d2 ∧ aFxAndInt r3 4503599627370495 = d3 ∧
      digit d0 ∧ digit d1 ∧ digit d2 ∧ digit d3 ∧ (0 ≤ b3 ∧ b3 ≤ 1) ∧
      val5 d0 d1 d2 d3 0 - 2 ^ 208 * b3 = val5 x0 x1 x2 x3 0 - val5 y0 y1 y2 y3 0 := by
  intro r0 b0 r1 b1 r2 b2 r3 b3
  have h0 := borrow_step x0 y0 0 hx0 hy0 (by decide)
  have hr0 : aFxSubInt (aFxSubInt x0 y0) 0 = r0 := by
    show _ = aFxSubInt x0 y0
    unfold digit at hx0 hy0
    simp (disch := omega) only [sub_eq, Int.sub_zero]
  dsimp only at h0
  rw [hr0] at h0
  have h1 := borrow_step x1 y1 b0 hx1 hy1 ⟨h0.2.1, h0.2.2.1⟩
  have h2 := borrow_step x2 y2 b1 hx2 hy2 ⟨h1.2.1, h1.2.2.1⟩
  have h3 := borrow_step x3 y3 b2 hx3 hy3 ⟨h2.2.1, h2.2.2.1⟩
  refine ⟨_, _, _, _, rfl, rfl, rfl, rfl, h0.1, h1.1, h2.1, h3.1, ⟨h3.2.1, h3.2.2.1⟩, ?_⟩
  have e0 : aFxAndInt r0 4503599627370495 - 2 ^ 52 * b0 = x0 - y0 - 0 := h0.2.2.2
  have e1 : aFxAndInt r1 4503599627370495 - 2 ^ 52 * b1 = x1 - y1 - b0 := h1.2.2.2
  have e2 : aFxAndInt r2 4503599627370495 - 2 ^ 52 * b2 = x2 - y2 - b1 := h2.2.2.2
  have e3 : aFxAndInt r3 4503599627370495 - 2 ^ 52 * b3 = x3 - y3 - b2 := h3.2.2.2
  unfold val5
  omega

/-- The borrow chain returns 1 exactly when the first of two normal values is the smaller one, else 0. -/
theorem limbs_lt_bit_spec (a m : Xalmv1) (ha : normal a) (hm : normal m) :
    limbs_lt_bit_typed a.v0 a.v1 a.v2 a.v3 a.v4 m.v0 m.v1 m.v2 m.v3 m.v4 =
      if value a < value m then 1 else 0 := by
  obtain ⟨ha0, ha1, ha2, ha3, ha4⟩ := ha
  obtain ⟨hm0, hm1, hm2, hm3, hm4⟩ := hm
  obtain ⟨d0, d1, d2, d3, _, _, _, _, h0, h1, h2, h3, hb, h⟩ :=
    borrow_chain a.v0 a.v1 a.v2 a.v3 m.v0 m.v1 m.v2 m.v3 ha0 ha1 ha2 ha3 hm0 hm1 hm2 hm3
  dsimp only [limbs_lt_bit_typed]
  generalize borrow52_typed (aFxSubInt (aFxSubInt a.v3 m.v3) _) = b3 at hb h ⊢
  have h4 := borrow_step a.v4 m.v4 b3 ha4 hm4 hb
  dsimp only at h4
  generalize borrow52_typed _ = b4 at h4 ⊢
  unfold digit at *
  unfold value
  unfold val5 at *
  split <;> omega

/-- The coordinate range check returns 1 exactly on normal limbs below P and 0 on every value from P up to 2^260. -/
theorem fe_lt_p_spec (a : Xalmv1) (ha : normal a) :
    fe_lt_p_typed a.v0 a.v1 a.v2 a.v3 a.v4 = if value a < P then 1 else 0 := by
  have h := limbs_lt_bit_spec a pLimbs ha (by unfold normal digit; decide)
  rw [show value pLimbs = P by decide] at h
  dsimp only [pLimbs] at h
  rw [fe_lt_p_typed, h]

/-! ## Scalar negation, lazy sums and small multiples -/

/-- The scalar negation returns N - a in normal limbs, for a up to N inclusive. -/
theorem sn_neg_spec (a : Xalmv1) (ha : normal a) (hav : value a ≤ N) :
    let r := sn_neg_typed a.v0 a.v1 a.v2 a.v3 a.v4
    normal r ∧ value r = N - value a := by
  obtain ⟨h0, h1, h2, h3, h4⟩ := ha
  obtain ⟨d0, d1, d2, d3, e0, e1, e2, e3, hd0, hd1, hd2, hd3, hb, h⟩ :=
    borrow_chain 2756213597218129 3054930678533947 4503599622973178 68719476735 a.v0 a.v1 a.v2 a.v3
      (by unfold digit; decide) (by unfold digit; decide) (by unfold digit; decide) (by unfold digit; decide) h0 h1 h2 h3
  dsimp only [sn_neg_typed, m52_typed]
  rw [e0, e1, e2, e3]
  generalize borrow52_typed _ = b3 at hb h ⊢
  unfold digit at h4
  simp (disch := omega) only [sub_eq]
  unfold value at hav
  unfold normal digit value at *
  unfold val5 N at *
  dsimp only
  omega

/-- The lazy sum adds the two values exactly and lands inside the input range of the field product and square. -/
theorem fe_addl_spec (a b : Xalmv1) (ha : normal a) (hb : normal b)
    (hav : value a < 2 * P) (hbv : value b < 2 * P) :
    let c := fe_addl_typed a.v0 a.v1 a.v2 a.v3 a.v4 b.v0 b.v1 b.v2 b.v3 b.v4
    lazyLimbs c ∧ value c = value a + value b ∧ value c < 4 * P := by
  dsimp only
  unfold normal digit at ha hb
  unfold fe_addl_typed
  simp (disch := omega) only [add_eq]
  unfold lazyLimbs
  unfold value val5 at *
  dsimp only
  omega

/-- Multiplication by a constant from 0 to 8 returns a loose element congruent to a * k modulo P. -/
theorem fe_mulk_spec (a : Xalmv1) (k : Int) (ha : normal a) (hav : value a < 2 * P) (hk : 0 ≤ k ∧ k ≤ 8) :
    let c := fe_mulk_typed a.v0 a.v1 a.v2 a.v3 a.v4 k
    normal c ∧ 0 ≤ value c ∧ value c < 2 * P ∧ value c % P = (value a * k) % P := by
  dsimp only
  have ha0 := (val_bounds a ha).1
  unfold normal digit at ha
  have hb (x : Int) (hx : 0 ≤ x ∧ x < 2 ^ 52) : aFxMulInt x k = x * k ∧ 0 ≤ x * k ∧ x * k < 2 ^ 58 := by
    have h0 := Int.mul_nonneg hx.1 hk.1
    have h1 := Int.mul_le_mul_of_nonneg_left hk.2 hx.1
    exact ⟨mul_eq x k ⟨by omega, by omega⟩ ⟨by omega, by omega⟩ ⟨by omega, by omega⟩, h0, by omega⟩
  have h0 := hb a.v0 ha.1
  have h1 := hb a.v1 ha.2.1
  have h2 := hb a.v2 ha.2.2.1
  have h3 := hb a.v3 ha.2.2.2.1
  have h4 := hb a.v4 ha.2.2.2.2
  unfold fe_mulk_typed
  rw [h0.1, h1.1, h2.1, h3.1, h4.1]
  have he : val5 (a.v0 * k) (a.v1 * k) (a.v2 * k) (a.v3 * k) (a.v4 * k) = value a * k := by
    unfold value val5
    simp only [Int.add_mul, Int.mul_assoc]
  have hv0 := Int.mul_nonneg ha0 hk.1
  have hv1 := Int.mul_le_mul_of_nonneg_left hk.2 ha0
  obtain ⟨hn, hr, hm⟩ := wide_mod (a.v0 * k) (a.v1 * k) (a.v2 * k) (a.v3 * k) (a.v4 * k)
    (by omega) (by omega) (by omega) (by omega) (by omega) (by rw [he]; unfold P at hav; omega)
  exact ⟨hn, (val_bounds _ hn).1, hr, by rw [hm, he]⟩

/-! ## Powers and the square root

`fe-sqrs`, `fe-pow-x30`, `fe-pow-x32` and `fe-sqrt` have no `_typed` version, so these statements are about the
fuel-based `AVal` definitions. Fuel only bounds the recursion of `fe-sqrs`. Any fuel above the largest count works. -/

/-- The five-limb struct value that holds r. -/
def boxed (r : Xalmv1) : AVal :=
  .rawStruct 0 "__struct_xalmv1" [.int r.v0, .int r.v1, .int r.v2, .int r.v3, .int r.v4]

/-- The loose element a stands for x: normal limbs, a value below 2 * P, and the residue of 2^260 * x. -/
def montOf (a : Xalmv1) (x : Int) : Prop := normal a ∧ value a < 2 * P ∧ value a % P = (R * x) % P

private def isInt (x : AVal) (i : Int) : Prop := x = .int i ∧ fix i

private def isBox (A : AVal) (r : Xalmv1) : Prop :=
  A = boxed r ∧ fix r.v0 ∧ fix r.v1 ∧ fix r.v2 ∧ fix r.v3 ∧ fix r.v4
private def boxIs (r : Xalmv1) (A : AVal) : Prop := isBox A r

private theorem isInt_op (f : AVal → AVal → AVal) (g : Int → Int → Int)
    (h : ∀ i j, f (.int i) (.int j) = if aIsFix i && aIsFix j then .int (g i j) else .err "not-fixnum")
    (hg : ∀ i j, fix (g i j)) {x y : AVal} {i j : Int} (hx : isInt x i) (hy : isInt y j) : isInt (f x y) (g i j) := by
  rw [hx.1, hy.1, h, isFix_of_fix _ hx.2, isFix_of_fix _ hy.2]
  exact ⟨rfl, hg i j⟩

private theorem isInt_add {x y i j} : isInt x i → isInt y j → isInt (aFxAdd x y) (aFxAddInt i j) :=
  isInt_op aFxAdd aFxAddInt (fun _ _ => rfl) fun _ _ => wrap_fix _
private theorem isInt_sub {x y i j} : isInt x i → isInt y j → isInt (aFxSub x y) (aFxSubInt i j) :=
  isInt_op aFxSub aFxSubInt (fun _ _ => rfl) fun _ _ => wrap_fix _
private theorem isInt_mul {x y i j} : isInt x i → isInt y j → isInt (aFxMul x y) (aFxMulInt i j) :=
  isInt_op aFxMul aFxMulInt (fun _ _ => rfl) fun _ _ => wrap_fix _
private theorem isInt_and {x y i j} : isInt x i → isInt y j → isInt (aFxAnd x y) (aFxAndInt i j) :=
  isInt_op aFxAnd aFxAndInt (fun _ _ => rfl) fun _ _ => wrap_fix _
private theorem isInt_or {x y i j} : isInt x i → isInt y j → isInt (aFxOr x y) (aFxOrInt i j) :=
  isInt_op aFxOr aFxOrInt (fun _ _ => rfl) fun _ _ => wrap_fix _
private theorem isInt_shl {x y i j} : isInt x i → isInt y j → isInt (aFxShl x y) (aFxShlInt i j) :=
  isInt_op aFxShl aFxShlInt (fun _ _ => rfl) fun _ _ => wrap_fix _
private theorem isInt_shr {x y i j} : isInt x i → isInt y j → isInt (aFxShr x y) (aFxShrInt i j) :=
  isInt_op aFxShr aFxShrInt (fun _ _ => rfl) fun _ _ => wrap_fix _

private theorem isBox_mk [AValModel] {x0 x1 x2 x3 x4 i0 i1 i2 i3 i4} (h0 : isInt x0 i0) (h1 : isInt x1 i1)
    (h2 : isInt x2 i2) (h3 : isInt x3 i3) (h4 : isInt x4 i4) :
    isBox (make_xalmv1 x0 x1 x2 x3 x4) ⟨i0, i1, i2, i3, i4⟩ := by
  rw [h0.1, h1.1, h2.1, h3.1, h4.1]
  refine ⟨?_, h0.2, h1.2, h2.2, h3.2, h4.2⟩
  simp only [make_xalmv1, aval_in64 _ h0.2.1 h0.2.2, aval_in64 _ h1.2.1 h1.2.2, aval_in64 _ h2.2.1 h2.2.2,
    aval_in64 _ h3.2.1 h3.2.2, aval_in64 _ h4.2.1 h4.2.2, aGuard, ite_true]
  rfl
private theorem isBox_ret [AValModel] {A : AVal} {r : Xalmv1} (h : isBox A r) :
    isBox (let t := A; aGuardTy (aIsRawStruct 0 "__struct_xalmv1" 5 t) t t) r := by
  obtain ⟨rfl, h⟩ := h
  exact ⟨rfl, h⟩

private theorem guard_int [AValModel] {x : AVal} {i : Int} (h : isInt x i) (v : AVal) : aGuard (aIn61 x) v = v := by
  rw [h.1, in61_of_fix _ h.2]
  rfl

/-- On fixnum limbs the boxed product and square compute the typed ones. Both bodies are the same let chain over the
two operator families, so each pair of bindings is related in turn. -/
private theorem fe_mul_sqr_boxed [AValModel] (a b : Xalmv1) {x0 x1 x2 x3 x4 y0 y1 y2 y3 y4 : AVal}
    (h0 : isInt x0 a.v0) (h1 : isInt x1 a.v1) (h2 : isInt x2 a.v2) (h3 : isInt x3 a.v3) (h4 : isInt x4 a.v4)
    (k0 : isInt y0 b.v0) (k1 : isInt y1 b.v1) (k2 : isInt y2 b.v2) (k3 : isInt y3 b.v3) (k4 : isInt y4 b.v4) :
    isBox (fe_mul x0 x1 x2 x3 x4 y0 y1 y2 y3 y4) (fe_mul_typed a.v0 a.v1 a.v2 a.v3 a.v4 b.v0 b.v1 b.v2 b.v3 b.v4) ∧
      isBox (fe_sqr x0 x1 x2 x3 x4) (fe_sqr_typed a.v0 a.v1 a.v2 a.v3 a.v4) := by
  unfold fe_mul fe_mul_typed fe_sqr fe_sqr_typed
  simp -zeta only [guard_int h0, guard_int h1, guard_int h2, guard_int h3, guard_int h4, guard_int k0, guard_int k1,
    guard_int k2, guard_int k3, guard_int k4]
  constructor <;> refine isBox_ret ?_
  all_goals
    repeat
      extract_lets +onlyGivenNames -merge v
      change boxIs _ _
      extract_lets +onlyGivenNames -merge i
      change isBox _ _
      have : isInt v i := by
        repeat' first
          | with_reducible assumption | with_reducible apply isInt_add | with_reducible apply isInt_mul
          | with_reducible apply isInt_and | with_reducible apply isInt_shr | with_reducible apply isInt_shl
          | with_reducible apply isInt_sub | exact ⟨rfl, by unfold fix; decide⟩
      clear_value v i
    apply isBox_mk <;> repeat' first
      | with_reducible assumption | with_reducible apply isInt_or | with_reducible apply isInt_shl
      | with_reducible apply isInt_and | with_reducible apply isInt_add | exact ⟨rfl, by unfold fix; decide⟩

/-- Five separate limb values that stand for t. -/
private def limbsOf (x0 x1 x2 x3 x4 : AVal) (t : Int) : Prop :=
  ∃ a : Xalmv1, isInt x0 a.v0 ∧ isInt x1 a.v1 ∧ isInt x2 a.v2 ∧ isInt x3 a.v3 ∧ isInt x4 a.v4 ∧ montOf a t
private def eltOf (A : AVal) (t : Int) : Prop := ∃ r, A = boxed r ∧ montOf r t

private theorem mont_limbs {a : Xalmv1} {t : Int} (h : montOf a t) :
    limbsOf (.int a.v0) (.int a.v1) (.int a.v2) (.int a.v3) (.int a.v4) t := by
  have hn := h.1
  unfold normal digit at hn
  exact ⟨a, ⟨rfl, by unfold fix; omega⟩, ⟨rfl, by unfold fix; omega⟩, ⟨rfl, by unfold fix; omega⟩,
    ⟨rfl, by unfold fix; omega⟩, ⟨rfl, by unfold fix; omega⟩, h⟩
private theorem elt_limbs [AValModel] {A : AVal} {t : Int} (h : eltOf A t) :
    limbsOf (xalmv1_v0 A) (xalmv1_v1 A) (xalmv1_v2 A) (xalmv1_v3 A) (xalmv1_v4 A) t := by
  obtain ⟨r, rfl, h⟩ := h
  exact mont_limbs h
private theorem elt_ret [AValModel] {A : AVal} {t : Int} (h : eltOf A t) :
    eltOf (let r := A; aGuardTy (aIsRawStruct 0 "__struct_xalmv1" 5 r) r r) t := by
  obtain ⟨r, rfl, h⟩ := h
  exact ⟨r, rfl, h⟩

private theorem mont_product (u v s t : Int) (hu : u % P = (R * s) % P) (hv : v % P = (R * t) % P) :
    (u * v * RInv) % P = (R * (s * t)) % P := by
  have hInv : (R * RInv) % P = 1 := by decide
  calc
    (u * v * RInv) % P = (R * s * (R * t) * RInv) % P := by
      rw [Int.mul_emod (u * v), Int.mul_emod u, hu, hv, ← Int.mul_emod (R * s), ← Int.mul_emod]
    _ = (R * (s * t) * (R * RInv)) % P := by congr 1; ac_rfl
    _ = (R * (s * t)) % P := by rw [Int.mul_emod, hInv, Int.mul_one, Int.emod_emod]

private theorem elt_mul [AValModel] {x0 x1 x2 x3 x4 y0 y1 y2 y3 y4 : AVal} {s t : Int}
    (hx : limbsOf x0 x1 x2 x3 x4 s) (hy : limbsOf y0 y1 y2 y3 y4 t) :
    eltOf (fe_mul x0 x1 x2 x3 x4 y0 y1 y2 y3 y4) (s * t) := by
  obtain ⟨a, h0, h1, h2, h3, h4, han, hav, ha⟩ := hx
  obtain ⟨b, k0, k1, k2, k3, k4, hbn, hbv, hb⟩ := hy
  obtain ⟨hn, _, hlt, hm⟩ := fe_mul_montgomery a b (normal_lazy a han) (normal_lazy b hbn)
    (by unfold P at *; omega) (by unfold P at *; omega)
  exact ⟨_, (fe_mul_sqr_boxed a b h0 h1 h2 h3 h4 k0 k1 k2 k3 k4).1.1, hn, hlt, hm.trans (mont_product _ _ _ _ ha hb)⟩

private theorem elt_sqr [AValModel] {x0 x1 x2 x3 x4 : AVal} {t : Int} (hx : limbsOf x0 x1 x2 x3 x4 t) :
    eltOf (fe_sqr x0 x1 x2 x3 x4) (t * t) := by
  obtain ⟨a, h0, h1, h2, h3, h4, han, hav, ha⟩ := hx
  obtain ⟨hn, _, hlt, hm⟩ := fe_sqr_montgomery a (normal_lazy a han) (by unfold P at *; omega)
  exact ⟨_, (fe_mul_sqr_boxed a a h0 h1 h2 h3 h4 h0 h1 h2 h3 h4).2.1, hn, hlt, hm.trans (mont_product _ _ _ _ ha ha)⟩

private theorem elt_sqrs [AValModel] (n : Nat) (hn : n < 2 ^ 60) (fuel : Nat) (hf : n < fuel)
    {x0 x1 x2 x3 x4 : AVal} {t : Int} (hx : limbsOf x0 x1 x2 x3 x4 t) :
    eltOf (fe_sqrs fuel x0 x1 x2 x3 x4 (.int n)) (t ^ 2 ^ n) := by
  induction n generalizing fuel x0 x1 x2 x3 x4 t with
  | zero =>
    obtain ⟨fuel, rfl⟩ : ∃ k, fuel = k + 1 := ⟨fuel - 1, by omega⟩
    obtain ⟨a, h0, h1, h2, h3, h4, ha⟩ := hx
    unfold fe_sqrs
    rw [guard_int h0, guard_int h1, guard_int h2, guard_int h3, guard_int h4,
      guard_int (x := .int ((0 : Nat) : Int)) (i := 0) ⟨rfl, by unfold fix; decide⟩]
    refine elt_ret ?_
    rw [show aFxLe (.int ((0 : Nat) : Int)) (.int 0) = aTrue by decide]
    exact ⟨a, (isBox_mk h0 h1 h2 h3 h4).1, by rwa [Nat.pow_zero, Int.pow_one]⟩
  | succ n ih =>
    obtain ⟨fuel, rfl⟩ : ∃ k, fuel = k + 1 := ⟨fuel - 1, by omega⟩
    have hstep := elt_limbs (elt_sqr hx)
    obtain ⟨a, h0, h1, h2, h3, h4, _⟩ := hx
    have hc : isInt (.int ((n + 1 : Nat) : Int)) ((n + 1 : Nat) : Int) := ⟨rfl, by unfold fix; omega⟩
    have hle : aFxLe (.int ((n + 1 : Nat) : Int)) (.int 0) = .nil := by
      simp only [aFxLe, isFix_of_fix _ hc.2, show aIsFix 0 = true by decide, Bool.and_self, ite_true, aBool,
        show ¬((n + 1 : Nat) : Int) ≤ 0 by omega, decide_false, Bool.false_eq_true, ite_false]
    have hsub : aFxSub (.int ((n + 1 : Nat) : Int)) (.int 1) = .int (n : Int) := by
      have h1 : isInt (.int 1) 1 := ⟨rfl, by unfold fix; decide⟩
      refine (isInt_sub hc h1).1.trans (congrArg AVal.int ?_)
      rw [sub_eq _ _ (by omega) (by omega) (by decide) (by decide) (by omega) (by omega)]
      omega
    unfold fe_sqrs
    rw [guard_int h0, guard_int h1, guard_int h2, guard_int h3, guard_int h4, guard_int hc]
    refine elt_ret ?_
    rw [hle, hsub]
    have := ih (by omega) fuel (by omega) hstep
    rw [show t ^ 2 ^ (n + 1) = (t * t) ^ 2 ^ n by
      rw [Nat.pow_succ, Nat.mul_comm, Int.pow_mul, Int.pow_succ, Int.pow_one]]
    exact this

/-! Powers of one base. The exponents add on products and scale by 2^n on repeated squares. -/

private theorem pow_mul_elt [AValModel] {x0 x1 x2 x3 x4 y0 y1 y2 y3 y4 : AVal} {t : Int} {i j : Nat}
    (hx : limbsOf x0 x1 x2 x3 x4 (t ^ i)) (hy : limbsOf y0 y1 y2 y3 y4 (t ^ j)) :
    eltOf (fe_mul x0 x1 x2 x3 x4 y0 y1 y2 y3 y4) (t ^ (i + j)) := Int.pow_add .. ▸ elt_mul hx hy
private theorem pow_sqr_elt [AValModel] {x0 x1 x2 x3 x4 : AVal} {t : Int} {i : Nat}
    (hx : limbsOf x0 x1 x2 x3 x4 (t ^ i)) : eltOf (fe_sqr x0 x1 x2 x3 x4) (t ^ (i + i)) :=
  Int.pow_add .. ▸ elt_sqr hx
private theorem pow_sqrs_elt [AValModel] {x0 x1 x2 x3 x4 : AVal} {t : Int} {i fuel : Nat} (n : Nat) (hf : n < fuel)
    (hx : limbsOf x0 x1 x2 x3 x4 (t ^ i)) (hn : n < 2 ^ 60 := by decide) :
    eltOf (fe_sqrs fuel x0 x1 x2 x3 x4 (.int n)) (t ^ (i * 2 ^ n)) := Int.pow_mul .. ▸ elt_sqrs n hn fuel hf hx

private theorem limbs_guard [AValModel] {x0 x1 x2 x3 x4 : AVal} {t : Int} (h : limbsOf x0 x1 x2 x3 x4 t) (v : AVal) :
    aGuard (aIn61 x0) (aGuard (aIn61 x1) (aGuard (aIn61 x2) (aGuard (aIn61 x3) (aGuard (aIn61 x4) v)))) = v := by
  obtain ⟨a, h0, h1, h2, h3, h4, _⟩ := h
  rw [guard_int h0, guard_int h1, guard_int h2, guard_int h3, guard_int h4]

private theorem x30_elt [AValModel] {fuel : Nat} (hf : 15 < fuel) {x0 x1 x2 x3 x4 : AVal} {t : Int}
    (h : limbsOf x0 x1 x2 x3 x4 t) : eltOf (fe_pow_x30 fuel x0 x1 x2 x3 x4) (t ^ (2 ^ 30 - 1)) := by
  unfold fe_pow_x30
  rw [limbs_guard h]
  refine elt_ret ?_
  have h1 : limbsOf x0 x1 x2 x3 x4 (t ^ 1) := by rwa [Int.pow_one]
  extract_lets +onlyGivenNames -merge A b c d e f; have hs := elt_limbs (pow_sqr_elt h1 : eltOf A _)
  extract_lets +onlyGivenNames -merge A b c d e f; have h2 := elt_limbs (pow_mul_elt hs h1 : eltOf A _)
  extract_lets +onlyGivenNames -merge A b c d e f; have hs := elt_limbs (pow_sqr_elt h2 : eltOf A _)
  extract_lets +onlyGivenNames -merge A b c d e f; have h3 := elt_limbs (pow_mul_elt hs h1 : eltOf A _)
  extract_lets +onlyGivenNames -merge A b c d e f; have hs := elt_limbs (pow_sqrs_elt 3 (by omega) h3 : eltOf A _)
  extract_lets +onlyGivenNames -merge A b c d e f; have h6 := elt_limbs (pow_mul_elt hs h3 : eltOf A _)
  extract_lets +onlyGivenNames -merge A b c d e f; have hs := elt_limbs (pow_sqrs_elt 6 (by omega) h6 : eltOf A _)
  extract_lets +onlyGivenNames -merge A b c d e f; have h12 := elt_limbs (pow_mul_elt hs h6 : eltOf A _)
  extract_lets +onlyGivenNames -merge A b c d e f; have hs := elt_limbs (pow_sqrs_elt 3 (by omega) h12 : eltOf A _)
  extract_lets +onlyGivenNames -merge A b c d e f; have h15 := elt_limbs (pow_mul_elt hs h3 : eltOf A _)
  extract_lets +onlyGivenNames -merge A b c d e f; have hs := elt_limbs (pow_sqrs_elt 15 (by omega) h15 : eltOf A _)
  exact pow_mul_elt hs h15

private theorem x32_elt [AValModel] {fuel : Nat} (hf : 2 < fuel) {a0 a1 a2 a3 a4 x0 x1 x2 x3 x4 : AVal} {s t : Int}
    (ha : limbsOf a0 a1 a2 a3 a4 t) (hx : limbsOf x0 x1 x2 x3 x4 s) :
    eltOf (fe_pow_x32 fuel a0 a1 a2 a3 a4 x0 x1 x2 x3 x4) (s ^ 4 * t ^ 3) := by
  unfold fe_pow_x32
  rw [limbs_guard ha, limbs_guard hx]
  refine elt_ret ?_
  have h1 : limbsOf a0 a1 a2 a3 a4 (t ^ 1) := by rwa [Int.pow_one]
  extract_lets +onlyGivenNames -merge A b c d e f; have hs := elt_limbs (pow_sqr_elt h1 : eltOf A _)
  extract_lets +onlyGivenNames -merge A b c d e f; have h3 := elt_limbs (pow_mul_elt hs h1 : eltOf A _)
  extract_lets +onlyGivenNames -merge A b c d e f; have hs := elt_limbs (elt_sqrs 2 (by decide) fuel hf hx : eltOf A _)
  exact elt_mul hs h3

/-- (P + 1) / 4, the exponent of the square root chain. -/
private def rootExp : Nat := 0x3fffffffc0000000400000000000000000000000400000000000000000000000

private theorem sqrt_elt [AValModel] {fuel : Nat} (hf : 96 < fuel) {x0 x1 x2 x3 x4 : AVal} {t : Int}
    (h : limbsOf x0 x1 x2 x3 x4 t) : eltOf (fe_sqrt fuel x0 x1 x2 x3 x4) (t ^ rootExp) := by
  unfold fe_sqrt
  rw [limbs_guard h]
  refine elt_ret ?_
  have h1 : limbsOf x0 x1 x2 x3 x4 (t ^ 1) := by rwa [Int.pow_one]
  extract_lets +onlyGivenNames -merge A b c d e f; have h30 := elt_limbs (x30_elt (by omega) h : eltOf A _)
  extract_lets +onlyGivenNames -merge A b c d e f; have h32 := elt_limbs (x32_elt (by omega) h h30 : eltOf A _)
  rw [← Int.pow_mul, ← Int.pow_add] at h32
  extract_lets +onlyGivenNames -merge A b c d e f; have hs := elt_limbs (pow_sqrs_elt 32 (by omega) h32 : eltOf A _)
  extract_lets +onlyGivenNames -merge A b c d e f; have h64 := elt_limbs (pow_mul_elt hs h1 : eltOf A _)
  extract_lets +onlyGivenNames -merge A b c d e f; have hs := elt_limbs (pow_sqrs_elt 96 hf h64 : eltOf A _)
  extract_lets +onlyGivenNames -merge A b c d e f; have h160 := elt_limbs (pow_mul_elt hs h1 : eltOf A _)
  rw [show rootExp = ((((2 ^ 30 - 1) * 4 + 3) * 2 ^ 32 + 1) * 2 ^ 96 + 1) * 2 ^ 94 by decide]
  exact pow_sqrs_elt 94 (by omega) h160

/-- Repeated squaring: for a loose element standing for x and any count below 2^60, the result stands for x^(2^n). -/
theorem fe_sqrs_spec [AValModel] (fuel n : Nat) (hf : n < fuel) (hn : n < 2 ^ 60) (a : Xalmv1) (x : Int)
    (ha : montOf a x) :
    ∃ r, fe_sqrs fuel (.int a.v0) (.int a.v1) (.int a.v2) (.int a.v3) (.int a.v4) (.int n) = boxed r ∧
      montOf r (x ^ 2 ^ n) := elt_sqrs n hn fuel hf (mont_limbs ha)

/-- The first square root chain raises x to 2^30 - 1. -/
theorem fe_pow_x30_spec [AValModel] (fuel : Nat) (hf : 15 < fuel) (a : Xalmv1) (x : Int) (ha : montOf a x) :
    ∃ r, fe_pow_x30 fuel (.int a.v0) (.int a.v1) (.int a.v2) (.int a.v3) (.int a.v4) = boxed r ∧
      montOf r (x ^ (2 ^ 30 - 1)) := x30_elt hf (mont_limbs ha)

/-- The second chain returns y^4 * x^3, which is x^(2^32 - 1) when y is x^(2^30 - 1). -/
theorem fe_pow_x32_spec [AValModel] (fuel : Nat) (hf : 2 < fuel) (a b : Xalmv1) (x y : Int)
    (ha : montOf a x) (hb : montOf b y) :
    ∃ r, fe_pow_x32 fuel (.int a.v0) (.int a.v1) (.int a.v2) (.int a.v3) (.int a.v4)
        (.int b.v0) (.int b.v1) (.int b.v2) (.int b.v3) (.int b.v4) = boxed r ∧
      montOf r (y ^ 4 * x ^ 3) ∧ (y = x ^ (2 ^ 30 - 1) → montOf r (x ^ (2 ^ 32 - 1))) := by
  obtain ⟨r, hr, hm⟩ := x32_elt hf (mont_limbs ha) (mont_limbs hb)
  refine ⟨r, hr, hm, fun hy => ?_⟩
  rw [hy, ← Int.pow_mul, ← Int.pow_add] at hm
  exact hm

/-! ### Primality of the field modulus

Fermat's little theorem and a Pocklington certificate chain, used only to read the root exponent below. -/

private def isPrime (p : Nat) : Prop := 2 ≤ p ∧ ∀ d, d ∣ p → d = 1 ∨ d = p

private theorem prime_coprime {p a : Nat} (hp : isPrime p) (h : ¬p ∣ a) : Nat.Coprime p a := by
  rcases hp.2 _ (Nat.gcd_dvd_left p a) with h1 | h1
  · exact h1
  · exact absurd (h1 ▸ Nat.gcd_dvd_right p a) h
private theorem prime_mul {p a b : Nat} (hp : isPrime p) (h : p ∣ a * b) : p ∣ a ∨ p ∣ b := by
  by_cases ha : p ∣ a
  · exact Or.inl ha
  · exact Or.inr ((prime_coprime hp ha).dvd_of_dvd_mul_left h)

private theorem exists_prime (n : Nat) (hn : 2 ≤ n) : ∃ r, isPrime r ∧ r ∣ n := by
  induction n using Nat.strongRecOn with
  | ind n ih =>
    by_cases h : ∃ d, d ∣ n ∧ d ≠ 1 ∧ d ≠ n
    · obtain ⟨d, hd, h1, h2⟩ := h
      have hle := Nat.le_of_dvd (by omega) hd
      have h0 : d ≠ 0 := by rintro rfl; have := Nat.zero_dvd.mp hd; omega
      obtain ⟨r, hr, hrd⟩ := ih d (by omega) (by omega)
      exact ⟨r, hr, Nat.dvd_trans hrd hd⟩
    · exact ⟨n, ⟨hn, fun d hd => Classical.byContradiction fun hc => h ⟨d, hd, by omega, by omega⟩⟩, Nat.dvd_refl n⟩

/-- A number is prime when every prime divisor exceeds its square root. -/
private theorem prime_of_large_factors {n : Nat} (hn : 2 ≤ n) (h : ∀ r, isPrime r → r ∣ n → n < r * r) :
    isPrime n := by
  refine ⟨hn, fun d hd => Classical.byContradiction fun hc => ?_⟩
  obtain ⟨e, rfl⟩ := hd
  have hd0 : d ≠ 0 := by rintro rfl; simp at hn
  have he0 : e ≠ 0 := by rintro rfl; simp at hn
  have he1 : e ≠ 1 := by rintro rfl; simp at hc
  obtain ⟨r, hr, hrd⟩ := exists_prime d (by omega)
  obtain ⟨s, hs, hse⟩ := exists_prime e (by omega)
  have h1 := h r hr (Nat.dvd_trans hrd (Nat.dvd_mul_right d e))
  have h2 := h s hs (Nat.dvd_trans hse (Nat.dvd_mul_left e d))
  have h3 := Nat.mul_le_mul (Nat.le_of_dvd (by omega) hrd) (Nat.le_of_dvd (by omega) hse)
  have h4 := Nat.lt_of_mul_lt_mul_left (Nat.lt_of_le_of_lt h3 h1)
  have h5 := Nat.lt_of_mul_lt_mul_right (Nat.lt_of_le_of_lt h3 h2)
  omega

private theorem prod_scaled (a p : Nat) (l : List Nat) :
    (l.map fun i => a * i % p).prod % p = a ^ l.length * l.prod % p := by
  induction l with
  | nil => simp
  | cons x l ih =>
    simp only [List.map_cons, List.prod_cons, List.length_cons, Nat.pow_succ]
    rw [Nat.mul_mod, Nat.mod_mod, ih, ← Nat.mul_mod]
    congr 1; ac_rfl

private theorem prod_unit {p : Nat} (hp : isPrime p) (l : List Nat) (h : ∀ x ∈ l, ¬p ∣ x) : ¬p ∣ l.prod := by
  induction l with
  | nil => intro h1; have := Nat.le_of_dvd (by decide) h1; have := hp.1; simp at *; omega
  | cons x l ih =>
    intro h1
    rcases prime_mul hp h1 with h1 | h1
    · exact h x List.mem_cons_self h1
    · exact ih (fun y hy => h y (List.mem_cons_of_mem _ hy)) h1

/-- Fermat's little theorem: multiplication by a permutes the nonzero residues, so their product cancels. -/
private theorem fermat {p a : Nat} (hp : isPrime p) (ha : ¬p ∣ a) : a ^ (p - 1) % p = 1 := by
  have h2 := hp.1
  let L := List.range' 1 (p - 1)
  let M := L.map fun i => a * i % p
  have hL (x : Nat) : x ∈ L ↔ 1 ≤ x ∧ x < p := by simp only [L, List.mem_range'_1]; omega
  have hunit (x : Nat) (hx : x ∈ L) : ¬p ∣ x := fun hd => by
    have := (hL x).mp hx
    have := Nat.le_of_dvd (by omega) hd
    omega
  have hM : M.Nodup := by
    refine List.pairwise_map.mpr (List.Pairwise.imp_of_mem ?_ (List.pairwise_lt_range' (s := 1) (n := p - 1)))
    intro i j hi hj hij heq
    have hd := Nat.dvd_of_mod_eq_zero (Nat.sub_mod_eq_zero_of_mod_eq heq.symm)
    rw [← Nat.mul_sub] at hd
    have := (hL j).mp hj
    rcases prime_mul hp hd with h | h
    · exact ha h
    · exact hunit (j - i) ((hL _).mpr (by omega)) h
  have hsub : M ⊆ L := by
    intro x hx
    obtain ⟨i, hi, rfl⟩ := List.mem_map.mp hx
    refine (hL _).mpr ⟨Nat.pos_of_ne_zero fun h => ?_, Nat.mod_lt _ (by omega)⟩
    rcases prime_mul hp (Nat.dvd_of_mod_eq_zero h) with h | h
    · exact ha h
    · exact hunit i hi h
  have hperm : List.Perm M L := by
    refine (List.perm_ext_iff_of_nodup hM List.nodup_range').mpr fun x => ⟨fun h => hsub h, fun hx => ?_⟩
    refine Classical.byContradiction fun hn => ?_
    have := List.Nodup.length_le_of_subset (List.nodup_cons.mpr ⟨hn, hM⟩) (List.cons_subset.mpr ⟨hx, hsub⟩)
    simp only [M, L, List.length_cons, List.length_map] at this
    omega
  have h := prod_scaled a p L
  rw [show (L.map fun i => a * i % p).prod = L.prod from hperm.prod_nat, List.length_range'] at h
  have hd := Nat.dvd_of_mod_eq_zero (Nat.sub_mod_eq_zero_of_mod_eq h.symm)
  rw [← Nat.sub_one_mul] at hd
  have hd := (prime_coprime hp (prod_unit hp L hunit)).dvd_of_dvd_mul_right hd
  have hpos : 0 < a ^ (p - 1) := Nat.pow_pos (Nat.pos_of_ne_zero fun h => ha (h ▸ Nat.dvd_zero p))
  obtain ⟨k, hk⟩ := hd
  rw [show a ^ (p - 1) = p * k + 1 by omega, Nat.mul_add_mod, Nat.mod_eq_of_lt (by omega)]

private theorem pow_gcd {a r s t : Nat} (hr : 2 ≤ r) (hs : a ^ s % r = 1) (ht : a ^ t % r = 1) :
    a ^ Nat.gcd s t % r = 1 := by
  induction s, t using Nat.gcd.induction with
  | H0 n => simpa using ht
  | H1 m n _ ih =>
    rw [Nat.gcd_rec]
    refine ih ?_ hs
    rw [← Nat.div_add_mod n m, Nat.pow_add, Nat.pow_mul, Nat.mul_mod, Nat.pow_mod, hs, Nat.one_pow,
      Nat.mod_eq_of_lt (show 1 < r by omega), Nat.one_mul, Nat.mod_mod] at ht
    exact ht

/-- Fast modular power for the certificates, evaluated by the kernel. -/
private def powMod (n : Nat) : Nat → Nat → Nat → Nat
  | 0, _, _ => 1 % n
  | f + 1, b, e => if e % 2 = 1 then powMod n f (b * b % n) (e / 2) * b % n else powMod n f (b * b % n) (e / 2)

private theorem powMod_eq (n f b e : Nat) (h : e < 2 ^ f) : powMod n f b e = b ^ e % n := by
  induction f generalizing b e with
  | zero => obtain rfl : e = 0 := by omega
            rfl
  | succ f ih =>
    have hs : powMod n f (b * b % n) (e / 2) = b ^ (2 * (e / 2)) % n := by
      rw [ih _ _ (by rw [Nat.pow_succ] at h; omega), ← Nat.pow_mod, Nat.pow_mul, Nat.pow_two]
    simp only [powMod, hs]
    split
    · rw [Nat.mod_mul_mod, ← Nat.pow_succ]; congr 2; omega
    · congr 2; omega

/-- Pocklington's step: a prime q with a witness w for n divides r - 1 for every prime divisor r of n. -/
private theorem pocklington {n q m w : Nat} (hq : isPrime q) (hn : 2 ≤ n ∧ n < 2 ^ 256 ∧ n - 1 = q * m)
    (hw : powMod n 256 w (n - 1) = 1 ∧ Nat.gcd (powMod n 256 w m + (n - 1)) n = 1) :
    ∀ r, isPrime r → r ∣ n → q ∣ r - 1 := by
  intro r hr hrn
  obtain ⟨hn2, hnb, hnm⟩ := hn
  have hm : m < 2 ^ 256 := by
    have := Nat.le_mul_of_pos_left m (show 0 < q by have := hq.1; omega)
    omega
  rw [powMod_eq n 256 w _ (by omega), powMod_eq n 256 w _ hm] at hw
  obtain ⟨h1, h2⟩ := hw
  have hr2 := hr.1
  have h1r : w ^ (n - 1) % r = 1 := by rw [← Nat.mod_mod_of_dvd _ hrn, h1, Nat.mod_eq_of_lt (by omega)]
  have hrw : ¬r ∣ w := fun hd => by
    rw [Nat.pow_mod, Nat.mod_eq_zero_of_dvd hd, Nat.zero_pow (by omega), Nat.zero_mod] at h1r
    omega
  have hg := pow_gcd hr2 h1r (fermat hr hrw)
  refine Classical.byContradiction fun hc => ?_
  have hcop : Nat.Coprime (Nat.gcd (n - 1) (r - 1)) q :=
    (prime_coprime hq fun hd => hc (Nat.dvd_trans hd (Nat.gcd_dvd_right _ _))).symm
  obtain ⟨k, hk⟩ := hcop.dvd_of_dvd_mul_left (m := q) (n := m)
    (Nat.dvd_trans (Nat.gcd_dvd_left (n - 1) (r - 1)) (by rw [hnm]; exact Nat.dvd_refl _))
  have hmr : w ^ m % n % r = 1 := by
    rw [Nat.mod_mod_of_dvd _ hrn, hk, Nat.pow_mul, Nat.pow_mod, hg, Nat.one_pow, Nat.mod_eq_of_lt (by omega)]
  have hd : r ∣ w ^ m % n + (n - 1) := by
    obtain ⟨j, hj⟩ := hrn
    refine ⟨w ^ m % n / r + j, ?_⟩
    have := Nat.div_add_mod (w ^ m % n) r
    rw [Nat.mul_add, ← hj]
    omega
  have := Nat.le_of_dvd (by decide) (h2 ▸ Nat.dvd_gcd hd hrn)
  omega

private theorem prime_of_certified {n F : Nat} (hn : 2 ≤ n) (hF : n ≤ F * F)
    (h : ∀ r, isPrime r → r ∣ n → F ∣ r - 1) : isPrime n := by
  refine prime_of_large_factors hn fun r hr hrn => ?_
  have h2 := hr.1
  have := Nat.le_of_dvd (by omega) (h r hr hrn)
  exact Nat.lt_of_le_of_lt hF (Nat.mul_lt_mul_of_lt_of_le (by omega) (by omega) (by omega))

private def noDivisor (n : Nat) : Nat → Nat → Bool
  | 0, lo => decide (n % lo ≠ 0)
  | f + 1, lo => noDivisor n f lo && noDivisor n f (lo + 2 ^ f)

private theorem noDivisor_spec (n f lo d : Nat) (h : noDivisor n f lo = true) (hd : lo ≤ d ∧ d < lo + 2 ^ f) :
    n % d ≠ 0 := by
  induction f generalizing lo with
  | zero => obtain rfl : d = lo := by omega
            simpa [noDivisor] using h
  | succ f ih =>
    simp only [noDivisor, Bool.and_eq_true] at h
    rw [Nat.pow_succ] at hd
    by_cases hc : d < lo + 2 ^ f
    · exact ih lo h.1 ⟨hd.1, hc⟩
    · exact ih _ h.2 (by omega)

private theorem prime_by_trial (n f : Nat) (h : 2 ≤ n ∧ n < (2 + 2 ^ f) * (2 + 2 ^ f) ∧ noDivisor n f 2 = true) :
    isPrime n := by
  refine prime_of_large_factors h.1 fun r hr hrn => ?_
  have hr2 := hr.1
  have : ¬r < 2 + 2 ^ f := fun hc => noDivisor_spec n f 2 r h.2.2 ⟨hr2, hc⟩ (Nat.mod_eq_zero_of_dvd hrn)
  exact Nat.lt_of_lt_of_le h.2.1 (Nat.mul_le_mul (by omega) (by omega))

/-- The P-256 field prime is prime, by a chain of Pocklington certificates down to trial division. -/
private theorem prime_field : isPrime 0xffffffff00000001000000000000000000000000ffffffffffffffffffffffff := by
  have a1 : isPrime 704251 := prime_by_trial _ 10 (by decide +kernel)
  have a2 : isPrime 78283 := prime_by_trial _ 9 (by decide +kernel)
  have b1 : isPrime 204061199 := prime_by_trial _ 14 (by decide +kernel)
  have a : isPrime 46076956964474543 := prime_of_certified (F := 704251 * 78283) (by decide) (by decide) fun r hr h =>
    Nat.Coprime.mul_dvd_of_dvd_of_dvd (by decide +kernel)
      (pocklington (m := 65426896042) (w := 2) a1 (by decide +kernel) (by decide +kernel) r hr h)
      (pocklington (m := 588594675274) (w := 2) a2 (by decide +kernel) (by decide +kernel) r hr h)
  have b : isPrime 34282281433 := prime_of_certified (by decide) (by decide)
    (pocklington (m := 168) (w := 2) b1 (by decide +kernel) (by decide +kernel))
  have c : isPrime 774023187263532362759620327192479577272145303 :=
    prime_of_certified (F := 46076956964474543 * 34282281433) (by decide) (by decide) fun r hr h =>
      Nat.Coprime.mul_dvd_of_dvd_of_dvd (by decide +kernel)
        (pocklington (m := 16798487535978261528513091914) (w := 2) a (by decide +kernel) (by decide +kernel) r hr h)
        (pocklington (m := 22577936908202977552973533084188294) (w := 2) b (by decide +kernel) (by decide +kernel) r hr h)
  have d : isPrime 835945042244614951780389953367877943453916927241 := prime_of_certified (by decide) (by decide)
    (pocklington (m := 1080) (w := 2) c (by decide +kernel) (by decide +kernel))
  exact prime_of_certified (by decide) (by decide)
    (pocklington (m := 138516389665330497628477975950) (w := 2) d (by decide +kernel) (by decide +kernel))

private theorem dvd_sub_iff (u v : Int) : u % P = v % P ↔ P ∣ u - v :=
  Int.emod_eq_emod_iff_emod_sub_eq_zero.trans Int.dvd_iff_emod_eq_zero.symm
private theorem field_mul_zero {u v : Int} (h : P ∣ u * v) : P ∣ u ∨ P ∣ v := by
  have hP : P.natAbs = 0xffffffff00000001000000000000000000000000ffffffffffffffffffffffff := by decide
  rw [← Int.natAbs_dvd_natAbs, Int.natAbs_mul, hP] at h
  rw [← Int.natAbs_dvd_natAbs, ← Int.natAbs_dvd_natAbs, hP]
  exact prime_mul prime_field h
private theorem pow_emod (u : Int) (n : Nat) : u ^ n % P = (u % P) ^ n % P := by
  induction n with
  | zero => rw [Int.pow_zero, Int.pow_zero]
  | succ n ih => rw [Int.pow_succ, Int.pow_succ, Int.mul_emod, ih, Int.mul_emod ((u % P) ^ n), Int.emod_emod]

private theorem field_fermat (u : Int) (hu : ¬P ∣ u) (n : Nat)
    (hn : n = 0xffffffff00000001000000000000000000000000ffffffffffffffffffffffff - 1) : u ^ n % P = 1 := by
  have h0 := Int.emod_nonneg u (show P ≠ 0 by decide)
  have ha : u % P = ((u % P).toNat : Int) := (Int.toNat_of_nonneg h0).symm
  have hd : ¬0xffffffff00000001000000000000000000000000ffffffffffffffffffffffff ∣ (u % P).toNat := by
    intro hd
    have h1 := Int.natCast_dvd_natCast.mpr hd
    rw [← ha] at h1
    exact hu (Int.dvd_of_emod_eq_zero ((Int.emod_emod u P).symm.trans (Int.emod_eq_zero_of_dvd h1)))
  have h := fermat prime_field hd
  rw [← hn] at h
  rw [pow_emod, ha, ← Int.natCast_pow]
  exact congrArg (fun k : Nat => (k : Int)) h

/-- With s = x^((P + 1) / 4), s * s is x or -x modulo P. It is x when x is a square, and then s is one of its roots. -/
private theorem root_facts (x : Int) (e : Nat) (he : e = rootExp) :
    ((x ^ e * x ^ e) % P = x % P ∨ (x ^ e * x ^ e) % P = (-x) % P) ∧
      ∀ y, (y * y) % P = x % P → (x ^ e * x ^ e) % P = x % P ∧ (x ^ e % P = y % P ∨ x ^ e % P = (-y) % P) := by
  obtain ⟨h, hh⟩ : ∃ h : Nat, h = 2 * rootExp - 1 := ⟨_, rfl⟩
  have hpow : h + h = 0xffffffff00000001000000000000000000000000ffffffffffffffffffffffff - 1 := by
    rw [hh]; decide
  have hs : x ^ e * x ^ e = x ^ h * x := by
    rw [← Int.pow_add, ← Int.pow_succ, show e + e = h + 1 by rw [he, hh]; decide]
  have hzero (hx : P ∣ x) (z : Int) : (z * x) % P = x % P := by
    rw [Int.emod_eq_zero_of_dvd hx, Int.emod_eq_zero_of_dvd (Int.dvd_mul_of_dvd_right hx)]
  refine ⟨?_, fun y hy => ?_⟩
  · rw [hs]
    by_cases hx : P ∣ x
    · exact Or.inl (hzero hx _)
    · have hf := field_fermat x hx _ hpow
      have hd : P ∣ (x ^ h - 1) * (x ^ h + 1) := by
        have := (dvd_sub_iff (x ^ (h + h)) 1).mp (hf.trans (by decide))
        rwa [Int.pow_add, show x ^ h * x ^ h - 1 = (x ^ h - 1) * (x ^ h + 1) by grind] at this
      rcases field_mul_zero hd with hd | hd
      · refine Or.inl ((dvd_sub_iff _ _).mpr ?_)
        rw [show x ^ h * x - x = (x ^ h - 1) * x by grind]
        exact Int.dvd_mul_of_dvd_left hd
      · refine Or.inr ((dvd_sub_iff _ _).mpr ?_)
        rw [show x ^ h * x - -x = (x ^ h + 1) * x by grind]
        exact Int.dvd_mul_of_dvd_left hd
  · have hroot : (x ^ e * x ^ e) % P = x % P := by
      rw [hs]
      by_cases hx : P ∣ x
      · exact hzero hx _
      · have hyn : ¬P ∣ y := fun hd => hx (Int.dvd_of_emod_eq_zero
          (hy.symm.trans (Int.emod_eq_zero_of_dvd (Int.dvd_mul_of_dvd_left hd))))
        have hf : x ^ h % P = 1 := by
          rw [pow_emod, ← hy, ← pow_emod, show (y * y) ^ h = y ^ (h + h) by rw [Int.pow_add, Int.mul_pow]]
          exact field_fermat y hyn _ hpow
        rw [Int.mul_emod, hf, Int.one_mul, Int.emod_emod]
    refine ⟨hroot, ?_⟩
    have hd := (dvd_sub_iff _ _).mp (hroot.trans hy.symm)
    rw [show x ^ e * x ^ e - y * y = (x ^ e - y) * (x ^ e - -y) by grind] at hd
    exact (field_mul_zero hd).imp (dvd_sub_iff _ _).mpr (dvd_sub_iff _ _).mpr

/-- The square root chain raises x to (P + 1) / 4. This holds for every x, square or not. -/
theorem fe_sqrt_spec [AValModel] (fuel : Nat) (hf : 96 < fuel) (a : Xalmv1) (x : Int) (ha : montOf a x) :
    ∃ r, ∃ e : Nat, fe_sqrt fuel (.int a.v0) (.int a.v1) (.int a.v2) (.int a.v3) (.int a.v4) = boxed r ∧
      4 * (e : Int) = P + 1 ∧ montOf r (x ^ e) := by
  obtain ⟨r, hr, hm⟩ := sqrt_elt hf (mont_limbs ha)
  exact ⟨r, rootExp, hr, by decide, hm⟩

/-- On a square the result s is a square root: s * s is x, and s is y or -y for every root y. -/
theorem fe_sqrt_of_square [AValModel] (fuel : Nat) (hf : 96 < fuel) (a : Xalmv1) (x y : Int) (ha : montOf a x)
    (hy : (y * y) % P = x % P) :
    ∃ r s, fe_sqrt fuel (.int a.v0) (.int a.v1) (.int a.v2) (.int a.v3) (.int a.v4) = boxed r ∧ montOf r s ∧
      (s * s) % P = x % P ∧ (s % P = y % P ∨ s % P = (-y) % P) := by
  obtain ⟨r, hr, hm⟩ := sqrt_elt hf (mont_limbs ha)
  exact ⟨r, _, hr, hm, (root_facts x _ rfl).2 y hy⟩

/-- What a caller must check. The function reports nothing on a non-square: it returns s with s * s = -x. Squaring the
result and comparing it with the input, as point decompression does, accepts exactly the squares. -/
theorem fe_sqrt_check [AValModel] (fuel : Nat) (hf : 96 < fuel) (a : Xalmv1) (x : Int) (ha : montOf a x) :
    ∃ r s, fe_sqrt fuel (.int a.v0) (.int a.v1) (.int a.v2) (.int a.v3) (.int a.v4) = boxed r ∧ montOf r s ∧
      ((¬∃ y, (y * y) % P = x % P) → (s * s) % P = (-x) % P) ∧
      (let q := fe_sqr_typed r.v0 r.v1 r.v2 r.v3 r.v4
       fe_eq_typed q.v0 q.v1 q.v2 q.v3 q.v4 a.v0 a.v1 a.v2 a.v3 a.v4 = true ↔ ∃ y, (y * y) % P = x % P) := by
  obtain ⟨r, hr, hm⟩ := sqrt_elt hf (mont_limbs ha)
  obtain ⟨hor, hsq⟩ := root_facts x _ rfl
  generalize x ^ rootExp = s at hm hor hsq
  refine ⟨r, s, hr, hm, fun hn => hor.resolve_left fun h => hn ⟨s, h⟩, ?_⟩
  obtain ⟨hn, _, hlt, hq⟩ := fe_sqr_montgomery r (normal_lazy r hm.1) (by have := hm.2.1; unfold P at *; omega)
  have hmod := hq.trans (mont_product _ _ _ _ hm.2.2 hm.2.2)
  dsimp only
  rw [fe_eq_iff_mod _ a hn ha.1 hlt ha.2.1, hmod, ha.2.2]
  have hcancel (z : Int) : z % P = (R * z * RInv) % P := by
    rw [show R * z * RInv = z * (R * RInv) by ac_rfl, Int.mul_emod, show (R * RInv) % P = 1 by decide, Int.mul_one,
      Int.emod_emod]
  constructor
  · intro h
    exact ⟨s, by rw [hcancel (s * s), hcancel x, Int.mul_emod, h, ← Int.mul_emod]⟩
  · rintro ⟨y, hy⟩
    rw [Int.mul_emod, (hsq y hy).1, ← Int.mul_emod]

end P256ExtractedProof

#print axioms P256ExtractedProof.wrap_id
#print axioms P256ExtractedProof.and_pow
#print axioms P256ExtractedProof.and26
#print axioms P256ExtractedProof.and52
#print axioms P256ExtractedProof.and48
#print axioms P256ExtractedProof.and1
#print axioms P256ExtractedProof.shr_pow
#print axioms P256ExtractedProof.shr52
#print axioms P256ExtractedProof.shr48
#print axioms P256ExtractedProof.shl_pow
#print axioms P256ExtractedProof.shl44
#print axioms P256ExtractedProof.add_eq
#print axioms P256ExtractedProof.sub_eq
#print axioms P256ExtractedProof.shl36
#print axioms P256ExtractedProof.shl16
#print axioms P256ExtractedProof.fe_wide_spec
#print axioms P256ExtractedProof.fe_add_mod
#print axioms P256ExtractedProof.fe_sub_mod
#print axioms P256ExtractedProof.fe_neg_mod
#print axioms P256ExtractedProof.borrow_div
#print axioms P256ExtractedProof.borrow_spec
#print axioms P256ExtractedProof.borrow_step
#print axioms P256ExtractedProof.ct_sel_zero
#print axioms P256ExtractedProof.ct_sel_ones
#print axioms P256ExtractedProof.ct_sel_aval
#print axioms P256ExtractedProof.ct_swap
#print axioms P256ExtractedProof.field_sel_zero
#print axioms P256ExtractedProof.field_sel_ones
#print axioms P256ExtractedProof.fe_canon_spec
#print axioms P256ExtractedProof.scalar_reduce_spec
#print axioms P256ExtractedProof.scalar_reduce_range
#print axioms P256ExtractedProof.field_add_canonical
#print axioms P256ExtractedProof.field_sub_canonical
#print axioms P256ExtractedProof.field_neg_canonical
#print axioms P256ExtractedProof.scalar_add_canonical
#print axioms P256ExtractedProof.montgomery_one
#print axioms P256ExtractedProof.field_montgomery_r2
#print axioms P256ExtractedProof.scalar_montgomery_r2
#print axioms P256ExtractedProof.fe_mul_montgomery
#print axioms P256ExtractedProof.fe_sqr_montgomery
#print axioms P256ExtractedProof.field_montgomery_b
#print axioms P256ExtractedProof.field_montgomery_r3
#print axioms P256ExtractedProof.fe_to_mont_spec
#print axioms P256ExtractedProof.fe_from_mont_spec
#print axioms P256ExtractedProof.fe_from_to_mont_roundtrip
#print axioms P256ExtractedProof.fe_from_mont_b
#print axioms P256ExtractedProof.limbs_eq_iff
#print axioms P256ExtractedProof.fe_eq_iff_mod
#print axioms P256ExtractedProof.ct_eq_mask_spec
#print axioms P256ExtractedProof.limb_at_spec
#print axioms P256ExtractedProof.odd_digit_odd_and_bounded
#print axioms P256ExtractedProof.divsteps_invariants
#print axioms P256ExtractedProof.divsteps_26_invariants
#print axioms P256ExtractedProof.sn_mul_montgomery
#print axioms P256ExtractedProof.scalar_mul_canonical
#print axioms P256ExtractedProof.scalar_mul_standard
#print axioms P256ExtractedProof.field_mul_canonical
#print axioms P256ExtractedProof.field_sqr_canonical
#print axioms P256ExtractedProof.ct_zero_mask_spec
#print axioms P256ExtractedProof.limbs_lt_bit_spec
#print axioms P256ExtractedProof.fe_lt_p_spec
#print axioms P256ExtractedProof.sn_neg_spec
#print axioms P256ExtractedProof.fe_addl_spec
#print axioms P256ExtractedProof.fe_mulk_spec
#print axioms P256ExtractedProof.fe_sqrs_spec
#print axioms P256ExtractedProof.fe_pow_x30_spec
#print axioms P256ExtractedProof.fe_pow_x32_spec
#print axioms P256ExtractedProof.fe_sqrt_spec
#print axioms P256ExtractedProof.fe_sqrt_of_square
#print axioms P256ExtractedProof.fe_sqrt_check
