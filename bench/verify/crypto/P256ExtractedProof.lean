/-
Arithmetic properties of the live P-256 extraction. The `_typed` definitions use
Alien's signed 61-bit fixnum operators, not unbounded arithmetic. The exactness
lemmas discharge the no-wrap obligations before reasoning about radix weights.
The selection and swap statements describe values, not machine-code timing.
The extracted multiplication and squaring are not verified by these lemmas.
-/
import P256Extracted
namespace P256ExtractedProof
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

theorem montgomery_one : value fe_one_typed = R % P := by decide

theorem field_montgomery_r2 : value fe_r2_typed = R ^ 2 % P := by decide

theorem scalar_montgomery_r2 : value sn_r2_typed = R ^ 2 % N := by decide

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
