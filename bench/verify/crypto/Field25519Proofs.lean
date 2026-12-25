-- @alien-proof: design-spec
/-
  Field25519Proofs: GF(2^255 - 19) arithmetic of `lib/crypto_field25519.aln` and the X25519 base-point path
  of `lib/acr_tls.aln` (`x25519-base`), modelled line for line. Init-only Lean 4 (no Mathlib, no Lake).

  What is proved:
  1. Fixnums. Alien `i64` values are 61-bit signed fixnums: `fxWrap` reduces into `[-2^60, 2^60)`, and
     `fxAdd`/`fxSub`/`fxMul`/`fxShl` wrap, `fxShr` is an arithmetic (floor) shift, `fxAnd`/`fxOr`/`fxXor` act
     on the 61-bit two's complement pattern, and `fxMulHi` is `floor(a * b / 2^60)`. The exact split
     `x * y = fxMulHi x y * 2^60 + (fxMul x y mod 2^60)` and the three-piece 51-bit split
     `lo + (mid + 512 hi) 2^51 = x * y` used by `fp-wide` hold for every product below 2^120
     (`fx_split_exact`, `fx_split51`, `fx_split_exact_57`).
  2. Field operations. `fp_carry`, `fp_add`, `fp_sub` (biases `2(R - 19)`, `2(R - 1)`), `fp_mul`,
     `fp_square`, `fp_a24` (all three are the `fp-wide` macro expansion, including its term order, its
     skip rules and its doubled/19-folded operands), `fp_to_bytes` (freeze plus `fp-store` packing) and
     `fp_select`. For each one: a fixnum model (`fxCarry`, `fxFpAdd`, `fxFpSub`, `fxFpWide`,
     `fxToBytesLimbs`, `fxFpSelect`) equals the exact natural-number model on `BoundedField` inputs (so no
     61-bit wraparound changes any result); explicit intermediate bounds below 2^60 (`*_no_overflow`);
     `BoundedField` outputs; and exact congruences modulo p.
  3. Canonical encoding. `BoundedField a -> fieldVal a < 2p`; the branch-free carry `q` is exactly
     `[fieldVal a >= p]`; the encoded integer is `fieldVal a mod p < p`.
  4. Inversion chain. `fp-chain250` computes exponents `2^250 - 1` and `11`, `fp-inv` computes `p - 2`
     (so zero maps to zero) and `ed-pow22523` computes `(p - 5) / 8 = 2^252 - 3`, both as exponents and as
     congruences on bounded field elements.
  5. Masks, recoding, clamping, birational map. `ct-eq-mask`, `ed-make-masks` and the comb-entry sign and
     magnitude are exhaustively checked; `ed-comb-recode` yields digits in `[-8, 8)` (top digit in `[0, 8]`)
     whose signed radix-16 value is the scalar; clamped scalars lie in `[2^254, 2^255)` and are multiples
     of 8; `x25519-base` computes `u = (Z + Y) (Z - Y)^(p - 2)` and `u` is invariant under projective
     scaling by any `k` with `k^(p-1) = 1 (mod p)`.

  Model scope: strings are modelled as their little-endian integer value; the primality of p (needed to
  turn the Fermat exponent into a true inverse) is not re-proved in this Init-only file; the Edwards
  comb table contents and point formulas are out of scope.
-/

namespace Field25519Proofs

def FX_MOD : Nat := 2^61
def FX_HALF : Nat := 2^60
def R : Nat := 2^51
def MASK51 : Nat := 2^51 - 1
def P25519 : Nat := 2^255 - 19

theorem mask51_eq : MASK51 = 2251799813685247 ∧ R = 2251799813685248 := ⟨rfl, rfl⟩

def fxWrap (x : Int) : Int := (x + 2 ^ 60) % 2 ^ 61 - 2 ^ 60
def fxAdd (a b : Int) : Int := fxWrap (a + b)
def fxSub (a b : Int) : Int := fxWrap (a - b)
def fxMul (a b : Int) : Int := fxWrap (a * b)
def fxMulHi (a b : Int) : Int := fxWrap ((a * b) / 2 ^ 60)
def fxShr (a : Int) (n : Nat) : Int := a / (2 ^ n : Int)
def fxShl (a : Int) (n : Nat) : Int := fxWrap (a * (2 ^ n : Int))
def toU (a : Int) : Nat := (a % 2 ^ 61).toNat
def fromU (u : Nat) : Int := fxWrap (u : Int)
def fxAnd (a b : Int) : Int := fromU (toU a &&& toU b)
def fxOr (a b : Int) : Int := fromU (toU a ||| toU b)
def fxXor (a b : Int) : Int := fromU (toU a ^^^ toU b)

theorem fxWrap_of_range (x : Int) (h1 : -(2 ^ 60 : Int) ≤ x) (h2 : x < 2 ^ 60) : fxWrap x = x := by
  unfold fxWrap; omega

theorem fxWrap_emod (x : Int) : fxWrap x % 2 ^ 61 = x % 2 ^ 61 := by
  unfold fxWrap; omega

theorem fxAdd_nat (a b : Nat) (h : a + b < 2 ^ 60) : fxAdd a b = ((a + b : Nat) : Int) := by
  unfold fxAdd; rw [fxWrap_of_range] <;> omega

theorem fxMul_nat (a b : Nat) (h : a * b < 2 ^ 60) : fxMul a b = ((a * b : Nat) : Int) := by
  unfold fxMul; rw [fxWrap_of_range] <;> push_cast <;> omega

theorem fxShr_nat (a n : Nat) : fxShr a n = ((a / 2 ^ n : Nat) : Int) := by
  unfold fxShr; push_cast; rfl

theorem toU_nat (a : Nat) (h : a < 2 ^ 61) : toU a = a := by
  unfold toU; omega

theorem toU_fxWrap (x : Int) : toU (fxWrap x) = toU x := by
  unfold toU; rw [fxWrap_emod]

theorem fromU_small (u : Nat) (h : u < 2 ^ 60) : fromU u = u := by
  unfold fromU; rw [fxWrap_of_range] <;> omega

theorem fxAnd_mask (a k : Nat) (ha : a < 2 ^ 61) (hk : k ≤ 60) :
    fxAnd a ((2 ^ k - 1 : Nat) : Int) = ((a % 2 ^ k : Nat) : Int) := by
  have hp : 2 ^ k ≤ 2 ^ 60 := Nat.pow_le_pow_right (by decide) hk
  have hp0 : 0 < 2 ^ k := Nat.two_pow_pos k
  unfold fxAnd
  rw [toU_nat a ha, toU_nat _ (by omega), Nat.and_two_pow_sub_one_eq_mod]
  have : a % 2 ^ k < 2 ^ k := Nat.mod_lt _ hp0
  exact fromU_small _ (by omega)


theorem toU_natMod (n : Nat) : toU (n : Int) = n % 2 ^ 61 := by
  unfold toU; omega

theorem natCast_mul2 (x y : Nat) : (x : Int) * (y : Int) = ((x * y : Nat) : Int) := (Int.natCast_mul x y).symm

theorem fxMulHi_nat (x y : Nat) (h : x * y < 2 ^ 120) :
    fxMulHi x y = ((x * y / 2 ^ 60 : Nat) : Int) := by
  unfold fxMulHi; rw [natCast_mul2]; generalize x * y = n at h ⊢
  rw [fxWrap_of_range] <;> omega

theorem split_lo (x y : Nat) : fxAnd (fxMul x y) 2251799813685247 = ((x * y % R : Nat) : Int) := by
  unfold fxAnd fxMul
  rw [toU_fxWrap, natCast_mul2, toU_natMod,
    show toU 2251799813685247 = 2 ^ 51 - 1 by decide, Nat.and_two_pow_sub_one_eq_mod,
    Nat.mod_mod_of_dvd _ (by decide)]
  have : x * y % 2 ^ 51 < 2 ^ 51 := Nat.mod_lt _ (by decide)
  exact fromU_small _ (by omega)

theorem split_mid (x y : Nat) :
    fxAnd (fxShr (fxMul x y) 51) 511 = ((x * y / R % 512 : Nat) : Int) := by
  unfold fxAnd fxMul fxShr
  rw [show toU 511 = 2 ^ 9 - 1 by decide, Nat.and_two_pow_sub_one_eq_mod, natCast_mul2]
  have key : toU (fxWrap ((x * y : Nat) : Int) / 2 ^ 51) % 2 ^ 9 = x * y / R % 512 := by
    have h1 : ((toU (fxWrap ((x * y : Nat) : Int) / 2 ^ 51) % 2 ^ 9 : Nat) : Int)
        = ((x * y / R % 512 : Nat) : Int) := by
      unfold toU fxWrap R
      generalize x * y = z
      omega
    exact Int.ofNat.inj h1
  rw [key]
  have : x * y / R % 512 < 512 := Nat.mod_lt _ (by decide)
  exact fromU_small _ (by omega)

/-- Exact `fxmulhi` split: the high half times 2^60 plus the low 60 bits of the wrapped product. -/
theorem fx_split_exact (x y : Nat) (h : x * y < 2 ^ 120) :
    ((x * y : Nat) : Int) = fxMulHi x y * 2 ^ 60 + (fxMul x y) % 2 ^ 60 := by
  rw [fxMulHi_nat x y h]; unfold fxMul fxWrap; rw [natCast_mul2]
  generalize x * y = z at h ⊢
  omega

/-- The 51-bit three-piece split used by every `fp-wide` product. -/
theorem fx_split51 (x y : Nat) (h : x * y < 2 ^ 120) :
    fxAnd (fxMul x y) 2251799813685247 + (fxAnd (fxShr (fxMul x y) 51) 511 + 512 * fxMulHi x y) * 2 ^ 51
      = ((x * y : Nat) : Int) := by
  rw [split_lo, split_mid, fxMulHi_nat x y h]; unfold R
  generalize x * y = z; omega


/-! ## Field elements -/

structure Field51 where
  v0 : Nat
  v1 : Nat
  v2 : Nat
  v3 : Nat
  v4 : Nat

structure FieldI where
  v0 : Int
  v1 : Int
  v2 : Int
  v3 : Int
  v4 : Int

def Field51.toI (a : Field51) : FieldI := ⟨a.v0, a.v1, a.v2, a.v3, a.v4⟩

def BoundedField (a : Field51) : Prop :=
  a.v0 < R ∧ a.v1 < R + 128 ∧ a.v2 < R ∧ a.v3 < R ∧ a.v4 < R

def fieldVal (a : Field51) : Nat :=
  a.v0 + a.v1 * R + a.v2 * R ^ 2 + a.v3 * R ^ 3 + a.v4 * R ^ 4

theorem bounded_fieldVal_lt_two_p (a : Field51) (h : BoundedField a) : fieldVal a < 2 * P25519 := by
  obtain ⟨h0, h1, h2, h3, h4⟩ := h
  simp only [fieldVal, P25519, R] at *
  omega

def fp_carry (l0 h0 l1 h1 l2 h2 l3 h3 l4 h4 : Nat) : Field51 :=
  let cv1 := l1 + (h0 + l0 / R)
  let cv2 := l2 + (h1 + cv1 / R)
  let cv3 := l3 + (h2 + cv2 / R)
  let cv4 := l4 + (h3 + cv3 / R)
  let cv0 := l0 % R + 19 * (h4 + cv4 / R)
  ⟨cv0 % R, cv1 % R + cv0 / R, cv2 % R, cv3 % R, cv4 % R⟩

def coeffVal (l0 h0 l1 h1 l2 h2 l3 h3 l4 h4 : Nat) : Nat :=
  (l0 + h0 * R) + (l1 + h1 * R) * R + (l2 + h2 * R) * R ^ 2 + (l3 + h3 * R) * R ^ 3
    + (l4 + h4 * R) * R ^ 4

theorem fp_carry_val (l0 h0 l1 h1 l2 h2 l3 h3 l4 h4 : Nat) :
    ∃ c, fieldVal (fp_carry l0 h0 l1 h1 l2 h2 l3 h3 l4 h4) + c * P25519
      = coeffVal l0 h0 l1 h1 l2 h2 l3 h3 l4 h4 := by
  refine ⟨h4 + (l4 + (h3 + (l3 + (h2 + (l2 + (h1 + (l1 + (h0 + l0 / R)) / R)) / R)) / R)) / R, ?_⟩
  simp only [fp_carry, fieldVal, coeffVal, P25519, R]
  omega


/-- Admissible carry inputs: every `fp-carry` call site (add, sub, mul, square, a24) stays within these. -/
def CarryIn (l0 h0 l1 h1 l2 h2 l3 h3 l4 h4 : Nat) : Prop :=
  l0 < 6 * R ∧ l1 < 6 * R ∧ l2 < 6 * R ∧ l3 < 6 * R ∧ l4 < 6 * R ∧
  h0 < 78 * R ∧ h1 < 78 * R ∧ h2 < 78 * R ∧ h3 < 78 * R ∧ h4 < 6 * R

/-- Every intermediate fixnum value `fp-carry` computes, in evaluation order. -/
def carryIntermediates (l0 h0 l1 h1 l2 h2 l3 h3 l4 h4 : Nat) : List Nat :=
  let cv1 := l1 + (h0 + l0 / R)
  let cv2 := l2 + (h1 + cv1 / R)
  let cv3 := l3 + (h2 + cv2 / R)
  let cv4 := l4 + (h3 + cv3 / R)
  let cv0 := l0 % R + 19 * (h4 + cv4 / R)
  [l0, h0, l1, h1, l2, h2, l3, h3, l4, h4, h0 + l0 / R, cv1, h1 + cv1 / R, cv2, h2 + cv2 / R, cv3,
   h3 + cv3 / R, cv4, h4 + cv4 / R, 19 * (h4 + cv4 / R), cv0, cv1 % R + cv0 / R]

theorem fp_carry_no_overflow (l0 h0 l1 h1 l2 h2 l3 h3 l4 h4 : Nat)
    (h : CarryIn l0 h0 l1 h1 l2 h2 l3 h3 l4 h4) :
    ∀ x ∈ carryIntermediates l0 h0 l1 h1 l2 h2 l3 h3 l4 h4, x < 2 ^ 58 := by
  obtain ⟨a0, a1, a2, a3, a4, b0, b1, b2, b3, b4⟩ := h
  simp only [carryIntermediates, R, List.mem_cons, List.not_mem_nil, or_false] at *
  intro x hx
  rcases hx with h | h | h | h | h | h | h | h | h | h | h | h | h | h | h | h | h | h | h | h | h | h <;>
    subst h <;> omega

theorem fp_carry_bounded (l0 h0 l1 h1 l2 h2 l3 h3 l4 h4 : Nat)
    (h : CarryIn l0 h0 l1 h1 l2 h2 l3 h3 l4 h4) :
    BoundedField (fp_carry l0 h0 l1 h1 l2 h2 l3 h3 l4 h4) := by
  obtain ⟨a0, a1, a2, a3, a4, b0, b1, b2, b3, b4⟩ := h
  simp only [BoundedField, fp_carry, R] at *
  omega

/-- Line-for-line fixnum model of the `fp-carry` macro. -/
def fxCarry (l0 h0 l1 h1 l2 h2 l3 h3 l4 h4 : Int) : FieldI :=
  let cv1 := fxAdd l1 (fxAdd h0 (fxShr l0 51))
  let cv2 := fxAdd l2 (fxAdd h1 (fxShr cv1 51))
  let cv3 := fxAdd l3 (fxAdd h2 (fxShr cv2 51))
  let cv4 := fxAdd l4 (fxAdd h3 (fxShr cv3 51))
  let cv0 := fxAdd (fxAnd l0 2251799813685247) (fxMul 19 (fxAdd h4 (fxShr cv4 51)))
  ⟨fxAnd cv0 2251799813685247, fxAdd (fxAnd cv1 2251799813685247) (fxShr cv0 51),
   fxAnd cv2 2251799813685247, fxAnd cv3 2251799813685247, fxAnd cv4 2251799813685247⟩

theorem fxAnd_M51 (a : Nat) (h : a < 2 ^ 61) :
    fxAnd (a : Int) 2251799813685247 = ((a % R : Nat) : Int) :=
  fxAnd_mask a 51 h (by decide)

theorem fxMul_19 (a : Nat) (h : 19 * a < 2 ^ 60) : fxMul 19 (a : Int) = ((19 * a : Nat) : Int) :=
  fxMul_nat 19 a h

/-- Zero silent wraparound in `fp-carry`: the fixnum macro equals the exact natural-number carry. -/
theorem fxCarry_exact (l0 h0 l1 h1 l2 h2 l3 h3 l4 h4 : Nat)
    (h : CarryIn l0 h0 l1 h1 l2 h2 l3 h3 l4 h4) :
    fxCarry l0 h0 l1 h1 l2 h2 l3 h3 l4 h4 = (fp_carry l0 h0 l1 h1 l2 h2 l3 h3 l4 h4).toI := by
  obtain ⟨a0, a1, a2, a3, a4, b0, b1, b2, b3, b4⟩ := h
  simp only [R] at *
  simp (disch := omega) only [fxCarry, fp_carry, Field51.toI, fxShr_nat, fxAdd_nat, fxAnd_M51, fxMul_19, R]


theorem mod_of_carry {v c t : Nat} (h : v + c * P25519 = t) : v % P25519 = t % P25519 := by
  rw [← h, Nat.add_mul_mod_self_right]

/-! ## Addition and subtraction (`fp-binop`) -/

def fp_add (a b : Field51) : Field51 :=
  fp_carry (a.v0 + b.v0) 0 (a.v1 + b.v1) 0 (a.v2 + b.v2) 0 (a.v3 + b.v3) 0 (a.v4 + b.v4) 0

/-- `a - b + 2p` limb-wise with the source biases `2(R - 19)` and `2(R - 1)`. -/
def fp_sub (a b : Field51) : Field51 :=
  fp_carry (a.v0 + 4503599627370458 - b.v0) 0 (a.v1 + 4503599627370494 - b.v1) 0
    (a.v2 + 4503599627370494 - b.v2) 0 (a.v3 + 4503599627370494 - b.v3) 0
    (a.v4 + 4503599627370494 - b.v4) 0

def fxFpAdd (a b : FieldI) : FieldI :=
  fxCarry (fxAdd a.v0 b.v0) 0 (fxAdd a.v1 b.v1) 0 (fxAdd a.v2 b.v2) 0 (fxAdd a.v3 b.v3) 0
    (fxAdd a.v4 b.v4) 0

def fxFpSub (a b : FieldI) : FieldI :=
  fxCarry (fxAdd (fxSub a.v0 b.v0) 4503599627370458) 0 (fxAdd (fxSub a.v1 b.v1) 4503599627370494) 0
    (fxAdd (fxSub a.v2 b.v2) 4503599627370494) 0 (fxAdd (fxSub a.v3 b.v3) 4503599627370494) 0
    (fxAdd (fxSub a.v4 b.v4) 4503599627370494) 0

theorem two_p_biases :
    4503599627370458 + 4503599627370494 * R + 4503599627370494 * R ^ 2 + 4503599627370494 * R ^ 3
      + 4503599627370494 * R ^ 4 = 2 * P25519 := by
  decide

theorem fp_add_carryIn (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    CarryIn (a.v0 + b.v0) 0 (a.v1 + b.v1) 0 (a.v2 + b.v2) 0 (a.v3 + b.v3) 0 (a.v4 + b.v4) 0 := by
  obtain ⟨a0, a1, a2, a3, a4⟩ := ha; obtain ⟨b0, b1, b2, b3, b4⟩ := hb
  simp only [CarryIn, R] at *; omega

theorem fp_add_bounded (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    BoundedField (fp_add a b) :=
  fp_carry_bounded _ _ _ _ _ _ _ _ _ _ (fp_add_carryIn a b ha hb)

theorem fp_add_no_overflow (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    ∀ x ∈ carryIntermediates (a.v0 + b.v0) 0 (a.v1 + b.v1) 0 (a.v2 + b.v2) 0 (a.v3 + b.v3) 0
      (a.v4 + b.v4) 0, x < 2 ^ 58 :=
  fp_carry_no_overflow _ _ _ _ _ _ _ _ _ _ (fp_add_carryIn a b ha hb)

theorem fp_add_val (a b : Field51) :
    fieldVal (fp_add a b) % P25519 = (fieldVal a + fieldVal b) % P25519 := by
  obtain ⟨c, hc⟩ := fp_carry_val (a.v0 + b.v0) 0 (a.v1 + b.v1) 0 (a.v2 + b.v2) 0 (a.v3 + b.v3) 0
    (a.v4 + b.v4) 0
  rw [fp_add, mod_of_carry hc]
  congr 1
  simp only [coeffVal, fieldVal, R]; omega

theorem fxFpAdd_exact (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    fxFpAdd a.toI b.toI = (fp_add a b).toI := by
  have hc := fp_add_carryIn a b ha hb
  obtain ⟨a0, a1, a2, a3, a4⟩ := ha; obtain ⟨b0, b1, b2, b3, b4⟩ := hb
  simp only [R] at *
  simp (disch := omega) only [fxFpAdd, fp_add, Field51.toI, fxAdd_nat]
  exact fxCarry_exact _ _ _ _ _ _ _ _ _ _ hc

theorem fxSubBias (a b k : Nat) (h1 : b ≤ a + k) (h2 : a + k < 2 ^ 60) (h3 : b < 2 ^ 60) :
    fxAdd (fxSub a b) k = ((a + k - b : Nat) : Int) := by
  unfold fxAdd fxSub
  rw [fxWrap_of_range ((a : Int) - b) (by omega) (by omega), fxWrap_of_range _ (by omega) (by omega)]
  omega

theorem fxSubBias0 (a b : Nat) (h1 : b ≤ a + 4503599627370458) (h2 : a + 4503599627370458 < 2 ^ 60)
    (h3 : b < 2 ^ 60) :
    fxAdd (fxSub a b) 4503599627370458 = ((a + 4503599627370458 - b : Nat) : Int) :=
  fxSubBias a b 4503599627370458 h1 h2 h3

theorem fxSubBias1 (a b : Nat) (h1 : b ≤ a + 4503599627370494) (h2 : a + 4503599627370494 < 2 ^ 60)
    (h3 : b < 2 ^ 60) :
    fxAdd (fxSub a b) 4503599627370494 = ((a + 4503599627370494 - b : Nat) : Int) :=
  fxSubBias a b 4503599627370494 h1 h2 h3

/-- Every subtraction limb `a_i - b_i + bias_i` is nonnegative before the carry. -/
theorem fp_sub_limbs_nonneg (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    0 ≤ (a.v0 : Int) - b.v0 + 4503599627370458 ∧ 0 ≤ (a.v1 : Int) - b.v1 + 4503599627370494 ∧
    0 ≤ (a.v2 : Int) - b.v2 + 4503599627370494 ∧ 0 ≤ (a.v3 : Int) - b.v3 + 4503599627370494 ∧
    0 ≤ (a.v4 : Int) - b.v4 + 4503599627370494 := by
  obtain ⟨a0, a1, a2, a3, a4⟩ := ha; obtain ⟨b0, b1, b2, b3, b4⟩ := hb
  simp only [R] at *; omega

theorem fp_sub_carryIn (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    CarryIn (a.v0 + 4503599627370458 - b.v0) 0 (a.v1 + 4503599627370494 - b.v1) 0
      (a.v2 + 4503599627370494 - b.v2) 0 (a.v3 + 4503599627370494 - b.v3) 0
      (a.v4 + 4503599627370494 - b.v4) 0 := by
  obtain ⟨a0, a1, a2, a3, a4⟩ := ha; obtain ⟨b0, b1, b2, b3, b4⟩ := hb
  simp only [CarryIn, R] at *; omega

theorem fp_sub_bounded (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    BoundedField (fp_sub a b) :=
  fp_carry_bounded _ _ _ _ _ _ _ _ _ _ (fp_sub_carryIn a b ha hb)

theorem fp_sub_no_overflow (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    ∀ x ∈ carryIntermediates (a.v0 + 4503599627370458 - b.v0) 0 (a.v1 + 4503599627370494 - b.v1) 0
      (a.v2 + 4503599627370494 - b.v2) 0 (a.v3 + 4503599627370494 - b.v3) 0
      (a.v4 + 4503599627370494 - b.v4) 0, x < 2 ^ 58 :=
  fp_carry_no_overflow _ _ _ _ _ _ _ _ _ _ (fp_sub_carryIn a b ha hb)

theorem fp_sub_val (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    fieldVal (fp_sub a b) % P25519 = (fieldVal a + 2 * P25519 - fieldVal b) % P25519 := by
  obtain ⟨c, hc⟩ := fp_carry_val (a.v0 + 4503599627370458 - b.v0) 0 (a.v1 + 4503599627370494 - b.v1) 0
      (a.v2 + 4503599627370494 - b.v2) 0 (a.v3 + 4503599627370494 - b.v3) 0
      (a.v4 + 4503599627370494 - b.v4) 0
  rw [fp_sub, mod_of_carry hc]
  congr 1
  obtain ⟨a0, a1, a2, a3, a4⟩ := ha; obtain ⟨b0, b1, b2, b3, b4⟩ := hb
  simp only [coeffVal, fieldVal, P25519, R] at *; omega

theorem fxFpSub_exact (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    fxFpSub a.toI b.toI = (fp_sub a b).toI := by
  have hc := fp_sub_carryIn a b ha hb
  obtain ⟨a0, a1, a2, a3, a4⟩ := ha; obtain ⟨b0, b1, b2, b3, b4⟩ := hb
  simp only [R] at *
  simp (disch := omega) only [fxFpSub, fp_sub, Field51.toI, fxSubBias0, fxSubBias1]
  exact fxCarry_exact _ _ _ _ _ _ _ _ _ _ hc


/-! ## Products (`fp-wide`): multiply, square, scale by a24 -/

inductive WideMode where
  | mul
  | sq
  | scale

def limb (a : Field51) : Nat → Nat
  | 0 => a.v0
  | 1 => a.v1
  | 2 => a.v2
  | 3 => a.v3
  | _ => a.v4

def fxLimb (a : FieldI) : Nat → Int
  | 0 => a.v0
  | 1 => a.v1
  | 2 => a.v2
  | 3 => a.v3
  | _ => a.v4

/-- `j = (5 + k - i) mod 5`, the limb of `b` paired with limb `i` of `a` in coefficient `k`. -/
def pairIdx (k i : Nat) : Nat := (5 + k - i) % 5

/-- The macro's skip test: squaring visits `i <= j` only; scaling visits `i = k` only. -/
def skipTerm : WideMode → Nat → Nat → Bool
  | .mul, _, _ => false
  | .sq, k, i => decide (i > pairIdx k i)
  | .scale, k, i => decide (i ≠ k)

def termIdx (m : WideMode) (k : Nat) : List Nat := (List.range 5).filter (fun i => !skipTerm m k i)

def termX : WideMode → Field51 → Nat → Nat → Nat
  | .sq, a, k, i => if i < pairIdx k i then limb a i * 2 else limb a i
  | _, a, _, i => limb a i

def termY : WideMode → Field51 → Nat → Nat → Nat
  | .scale, _, _, _ => 121665
  | _, b, k, i => if i + pairIdx k i ≥ 5 then limb b (pairIdx k i) * 19 else limb b (pairIdx k i)

def fxTermX : WideMode → FieldI → Nat → Nat → Int
  | .sq, a, k, i => if i < pairIdx k i then fxMul (fxLimb a i) 2 else fxLimb a i
  | _, a, _, i => fxLimb a i

def fxTermY : WideMode → FieldI → Nat → Nat → Int
  | .scale, _, _, _ => 121665
  | _, b, k, i => if i + pairIdx k i ≥ 5 then fxMul (fxLimb b (pairIdx k i)) 19 else fxLimb b (pairIdx k i)

def wideProds (m : WideMode) (a b : Field51) (k : Nat) : List Nat :=
  (termIdx m k).map (fun i => termX m a k i * termY m b k i)

def wideLo (m : WideMode) (a b : Field51) (k : Nat) : Nat := ((wideProds m a b k).map (· % R)).sum

def wideHi (m : WideMode) (a b : Field51) (k : Nat) : Nat :=
  ((wideProds m a b k).map (fun p => p / R % 512)).sum + ((wideProds m a b k).map (· / 2 ^ 60)).sum * 2 ^ 9

def fp_wide (m : WideMode) (a b : Field51) : Field51 :=
  fp_carry (wideLo m a b 0) (wideHi m a b 0) (wideLo m a b 1) (wideHi m a b 1) (wideLo m a b 2)
    (wideHi m a b 2) (wideLo m a b 3) (wideHi m a b 3) (wideLo m a b 4) (wideHi m a b 4)

def fp_mul (a b : Field51) : Field51 := fp_wide .mul a b
def fp_square (a : Field51) : Field51 := fp_wide .sq a a
def fp_a24 (a : Field51) : Field51 := fp_wide .scale a a

/-- The macro's left fold `(fx+ (fx+ x0 x1) x2 ...)` over a nonempty list. -/
def fxSumFrom (acc : Int) : List Int → Int
  | [] => acc
  | y :: ys => fxSumFrom (fxAdd acc y) ys

def fxSumL : List Int → Int
  | [] => 0
  | x :: xs => fxSumFrom x xs

/-- Fixnum pieces of coefficient `k`; the macro conses each piece, so it sums them in reverse index order. -/
def fxWideLo (m : WideMode) (a b : FieldI) (k : Nat) : Int :=
  fxSumL ((termIdx m k).reverse.map
    (fun i => fxAnd (fxMul (fxTermX m a k i) (fxTermY m b k i)) 2251799813685247))

def fxWideHi (m : WideMode) (a b : FieldI) (k : Nat) : Int :=
  fxAdd (fxSumL ((termIdx m k).reverse.map
      (fun i => fxAnd (fxShr (fxMul (fxTermX m a k i) (fxTermY m b k i)) 51) 511)))
    (fxShl (fxSumL ((termIdx m k).reverse.map (fun i => fxMulHi (fxTermX m a k i) (fxTermY m b k i)))) 9)

def fxFpWide (m : WideMode) (a b : FieldI) : FieldI :=
  fxCarry (fxWideLo m a b 0) (fxWideHi m a b 0) (fxWideLo m a b 1) (fxWideHi m a b 1) (fxWideLo m a b 2)
    (fxWideHi m a b 2) (fxWideLo m a b 3) (fxWideHi m a b 3) (fxWideLo m a b 4) (fxWideHi m a b 4)

/-! ### Generic list lemmas -/

theorem fxSumFrom_nat (acc : Nat) (l : List Nat) (h : acc + l.sum < 2 ^ 60) :
    fxSumFrom (acc : Int) (l.map (fun n : Nat => (n : Int))) = ((acc + l.sum : Nat) : Int) := by
  induction l generalizing acc with
  | nil => simp [fxSumFrom]
  | cons y ys ih =>
    simp only [List.map_cons, fxSumFrom, List.sum_cons] at h ⊢
    rw [fxAdd_nat acc y (by omega), ih (acc + y) (by omega), Nat.add_assoc]

theorem fxSumL_nat (l : List Nat) (h : l.sum < 2 ^ 60) :
    fxSumL (l.map (fun n : Nat => (n : Int))) = ((l.sum : Nat) : Int) := by
  cases l with
  | nil => rfl
  | cons x xs =>
    simp only [List.map_cons, fxSumL, List.sum_cons] at h ⊢
    exact fxSumFrom_nat x xs h

theorem sum_lo_hi (l : List Nat) :
    (l.map (· % R)).sum + ((l.map (fun p => p / R % 512)).sum + (l.map (· / 2 ^ 60)).sum * 2 ^ 9) * R
      = l.sum := by
  induction l with
  | nil => rfl
  | cons p ps ih =>
    simp only [List.map_cons, List.sum_cons] at ih ⊢
    have : p % R + (p / R % 512 + p / 2 ^ 60 * 2 ^ 9) * R = p := by unfold R; omega
    simp only [Nat.add_mul] at ih this ⊢
    omega

theorem sum_mod_le (l : List Nat) : (l.map (· % R)).sum ≤ l.length * R := by
  induction l with
  | nil => simp
  | cons p ps ih =>
    simp only [List.map_cons, List.sum_cons, List.length_cons, Nat.succ_mul]
    have : p % R < R := Nat.mod_lt _ (by unfold R; decide)
    omega

theorem sum_le_weighted (l : List Nat) (f g : Nat → Nat) (S : Nat) (h : ∀ i ∈ l, f i ≤ g i * S) :
    (l.map f).sum ≤ (l.map g).sum * S := by
  induction l with
  | nil => simp
  | cons x xs ih =>
    simp only [List.map_cons, List.sum_cons, Nat.add_mul]
    have h1 := h x (by simp)
    have h2 := ih (fun i hi => h i (by simp [hi]))
    omega

theorem wide_coeff (m : WideMode) (a b : Field51) (k : Nat) :
    wideLo m a b k + wideHi m a b k * R = (wideProds m a b k).sum :=
  sum_lo_hi _

theorem termIdx_lt (m : WideMode) (k i : Nat) (h : i ∈ termIdx m k) : i < 5 := by
  unfold termIdx at h; rw [List.mem_filter, List.mem_range] at h; exact h.1

theorem termIdx_length (m : WideMode) (k : Nat) : (termIdx m k).length ≤ 5 := by
  unfold termIdx; exact Nat.le_trans (List.length_filter_le _ _) (by simp)


/-! ### Per-term bounds -/

/-- Limb bound shared by every input: `M = R + 127`. -/
def LM : Nat := R + 127

def wx : WideMode → Nat → Nat → Nat
  | .sq, k, i => if i < pairIdx k i then 2 else 1
  | _, _, _ => 1

def wy : WideMode → Nat → Nat → Nat
  | .scale, _, _ => 1
  | _, k, i => if i + pairIdx k i ≥ 5 then 19 else 1

/-- Term weight; `wideScale` is the per-mode unit (`M^2`, or `121665 M` for the a24 scale). -/
def wt (m : WideMode) (k i : Nat) : Nat := wx m k i * wy m k i

def wideScale : WideMode → Nat
  | .mul => LM * LM
  | .sq => LM * LM
  | .scale => LM * 121665

theorem limb_le (a : Field51) (h : BoundedField a) (i : Nat) : limb a i ≤ LM := by
  obtain ⟨h0, h1, h2, h3, h4⟩ := h
  unfold LM
  match i with
  | 0 => simp only [limb]; omega
  | 1 => simp only [limb]; omega
  | 2 => simp only [limb]; omega
  | 3 => simp only [limb]; omega
  | _ + 4 => simp only [limb]; omega

theorem fxLimb_toI (a : Field51) (i : Nat) : fxLimb a.toI i = (limb a i : Int) := by
  match i with
  | 0 => rfl
  | 1 => rfl
  | 2 => rfl
  | 3 => rfl
  | _ + 4 => rfl

theorem mul_le_scaled {x y cx cy M : Nat} (hx : x ≤ cx * M) (hy : y ≤ cy * M) :
    x * y ≤ (cx * cy) * (M * M) := by
  have := Nat.mul_le_mul hx hy
  rwa [Nat.mul_mul_mul_comm] at this

theorem termX_le (m : WideMode) (a : Field51) (h : BoundedField a) (k i : Nat) :
    termX m a k i ≤ wx m k i * LM := by
  have := limb_le a h i
  cases m <;> simp only [termX, wx] <;> (try split) <;> omega

theorem termY_le (m : WideMode) (b : Field51) (h : BoundedField b) (k i : Nat) (hm : m ≠ .scale) :
    termY m b k i ≤ wy m k i * LM := by
  have := limb_le b h (pairIdx k i)
  cases m <;> simp only [termY, wy] <;> (try split) <;> first | omega | exact absurd rfl hm

theorem term_le (m : WideMode) (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) (k i : Nat) :
    termX m a k i * termY m b k i ≤ wt m k i * wideScale m := by
  cases m with
  | scale =>
    have := Nat.mul_le_mul_right 121665 (limb_le a ha i)
    show limb a i * 121665 ≤ (1 * 1) * (LM * 121665)
    simp only [Nat.one_mul]; exact this
  | mul => exact mul_le_scaled (termX_le .mul a ha k i) (termY_le .mul b hb k i (by intro h; cases h))
  | sq => exact mul_le_scaled (termX_le .sq a ha k i) (termY_le .sq b hb k i (by intro h; cases h))

theorem wt_le_38 : ∀ k, k < 5 → ∀ i, i < 5 → wt .mul k i ≤ 38 ∧ wt .sq k i ≤ 38 ∧ wt .scale k i ≤ 38 := by
  decide

theorem weight_sums :
    (∀ k, k < 4 → ((termIdx .mul k).map (wt .mul k)).sum ≤ 77 ∧ ((termIdx .sq k).map (wt .sq k)).sum ≤ 77
      ∧ ((termIdx .scale k).map (wt .scale k)).sum ≤ 1) ∧
    ((termIdx .mul 4).map (wt .mul 4)).sum ≤ 5 ∧ ((termIdx .sq 4).map (wt .sq 4)).sum ≤ 5 ∧
      ((termIdx .scale 4).map (wt .scale 4)).sum ≤ 1 := by
  decide

theorem wideProd_lt (m : WideMode) (a b : Field51) (ha : BoundedField a) (hb : BoundedField b)
    (k i : Nat) (hk : k < 5) (hi : i < 5) : termX m a k i * termY m b k i < 2 ^ 120 := by
  have h1 := term_le m a b ha hb k i
  have h2 := wt_le_38 k hk i hi
  have h3 : wt m k i * wideScale m ≤ 38 * wideScale m := by
    cases m <;> exact Nat.mul_le_mul_right _ (by omega)
  cases m <;> unfold wideScale at h1 h3 <;> simp only [LM, R] at h1 h3 <;> omega

theorem wideSum_le (m : WideMode) (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) (k : Nat) :
    (wideProds m a b k).sum ≤ ((termIdx m k).map (wt m k)).sum * wideScale m :=
  sum_le_weighted _ _ _ _ (fun i _ => term_le m a b ha hb k i)

theorem wideLo_le (m : WideMode) (a b : Field51) (k : Nat) : wideLo m a b k ≤ 5 * R := by
  have h1 := sum_mod_le (wideProds m a b k)
  have h2 : (wideProds m a b k).length ≤ 5 := by
    unfold wideProds; rw [List.length_map]; exact termIdx_length m k
  have h3 := Nat.mul_le_mul_right R h2
  unfold wideLo; omega

theorem wideHi_lt (m : WideMode) (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) (k : Nat)
    (hk : k < 4) : wideHi m a b k < 78 * R := by
  have h1 := wide_coeff m a b k
  have h2 := wideSum_le m a b ha hb k
  have h3 := weight_sums.1 k hk
  have h4 : ((termIdx m k).map (wt m k)).sum * wideScale m ≤ 77 * wideScale m := by
    cases m <;> exact Nat.mul_le_mul_right _ (by omega)
  cases m <;> unfold wideScale at h2 h4 <;> simp only [LM, R] at h1 h2 h4 ⊢ <;> omega

theorem wideHi4_lt (m : WideMode) (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    wideHi m a b 4 < 6 * R := by
  have h1 := wide_coeff m a b 4
  have h2 := wideSum_le m a b ha hb 4
  have h3 := weight_sums.2
  have h4 : ((termIdx m 4).map (wt m 4)).sum * wideScale m ≤ 5 * wideScale m := by
    cases m <;> exact Nat.mul_le_mul_right _ (by omega)
  cases m <;> unfold wideScale at h2 h4 <;> simp only [LM, R] at h1 h2 h4 ⊢ <;> omega

theorem wide_carryIn (m : WideMode) (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    CarryIn (wideLo m a b 0) (wideHi m a b 0) (wideLo m a b 1) (wideHi m a b 1) (wideLo m a b 2)
      (wideHi m a b 2) (wideLo m a b 3) (wideHi m a b 3) (wideLo m a b 4) (wideHi m a b 4) := by
  have l0 := wideLo_le m a b 0; have l1 := wideLo_le m a b 1; have l2 := wideLo_le m a b 2
  have l3 := wideLo_le m a b 3; have l4 := wideLo_le m a b 4
  have h0 := wideHi_lt m a b ha hb 0 (by decide); have h1 := wideHi_lt m a b ha hb 1 (by decide)
  have h2 := wideHi_lt m a b ha hb 2 (by decide); have h3 := wideHi_lt m a b ha hb 3 (by decide)
  have h4 := wideHi4_lt m a b ha hb
  unfold CarryIn; simp only [R] at *; omega


/-! ### Fixnum exactness of `fp-wide` -/

theorem fxShl_nat (a n : Nat) (h : a * 2 ^ n < 2 ^ 60) : fxShl (a : Int) n = ((a * 2 ^ n : Nat) : Int) := by
  unfold fxShl
  rw [show (a : Int) * 2 ^ n = ((a * 2 ^ n : Nat) : Int) by rw [Int.natCast_mul, Int.natCast_pow]; rfl]
  exact fxWrap_of_range _ (by omega) (by omega)

theorem fxMul_r2 (a : Nat) (h : a * 2 < 2 ^ 60) : fxMul (a : Int) 2 = ((a * 2 : Nat) : Int) := fxMul_nat a 2 h

theorem fxMul_r19 (a : Nat) (h : a * 19 < 2 ^ 60) : fxMul (a : Int) 19 = ((a * 19 : Nat) : Int) :=
  fxMul_nat a 19 h

theorem fxTermX_exact (m : WideMode) (a : Field51) (ha : BoundedField a) (k i : Nat) :
    fxTermX m a.toI k i = (termX m a k i : Int) := by
  have h := limb_le a ha i
  unfold LM R at h
  cases m <;> simp only [fxTermX, termX, fxLimb_toI]
  split
  · exact fxMul_r2 _ (by omega)
  · rfl

theorem fxTermY_exact (m : WideMode) (b : Field51) (hb : BoundedField b) (k i : Nat) :
    fxTermY m b.toI k i = (termY m b k i : Int) := by
  have h := limb_le b hb (pairIdx k i)
  unfold LM R at h
  cases m <;> simp only [fxTermY, termY, fxLimb_toI]
  · split
    · exact fxMul_r19 _ (by omega)
    · rfl
  · split
    · exact fxMul_r19 _ (by omega)
    · rfl
  · rfl

theorem wideHi_lt78 (m : WideMode) (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) (k : Nat)
    (hk : k < 5) : wideHi m a b k < 78 * R := by
  by_cases h4 : k = 4
  · subst h4; have := wideHi4_lt m a b ha hb; unfold R at *; omega
  · exact wideHi_lt m a b ha hb k (by omega)

theorem fxWideLo_exact (m : WideMode) (a b : Field51) (ha : BoundedField a) (hb : BoundedField b)
    (k : Nat) : fxWideLo m a.toI b.toI k = (wideLo m a b k : Int) := by
  have heq : ((termIdx m k).reverse.map (fun i => termX m a k i * termY m b k i % R)).sum = wideLo m a b k := by
    unfold wideLo wideProds; rw [List.map_reverse, List.sum_reverse, List.map_map]; rfl
  have hl : (termIdx m k).reverse.map
      (fun i => fxAnd (fxMul (fxTermX m a.toI k i) (fxTermY m b.toI k i)) 2251799813685247)
      = ((termIdx m k).reverse.map (fun i => termX m a k i * termY m b k i % R)).map
          (fun n : Nat => (n : Int)) := by
    rw [List.map_map]
    exact List.map_congr_left (fun i _ => by
      simp only [Function.comp]; rw [fxTermX_exact m a ha, fxTermY_exact m b hb, split_lo])
  have hlo := wideLo_le m a b k
  unfold fxWideLo
  rw [hl, fxSumL_nat _ (by rw [heq]; unfold R at *; omega), heq]

theorem fxWideHi_exact (m : WideMode) (a b : Field51) (ha : BoundedField a) (hb : BoundedField b)
    (k : Nat) (hk : k < 5) : fxWideHi m a.toI b.toI k = (wideHi m a b k : Int) := by
  have hmid : ((termIdx m k).reverse.map (fun i => termX m a k i * termY m b k i / R % 512)).sum
      = ((wideProds m a b k).map (fun p => p / R % 512)).sum := by
    unfold wideProds; rw [List.map_reverse, List.sum_reverse, List.map_map]; rfl
  have hhi : ((termIdx m k).reverse.map (fun i => termX m a k i * termY m b k i / 2 ^ 60)).sum
      = ((wideProds m a b k).map (· / 2 ^ 60)).sum := by
    unfold wideProds; rw [List.map_reverse, List.sum_reverse, List.map_map]; rfl
  have lm : (termIdx m k).reverse.map
      (fun i => fxAnd (fxShr (fxMul (fxTermX m a.toI k i) (fxTermY m b.toI k i)) 51) 511)
      = ((termIdx m k).reverse.map (fun i => termX m a k i * termY m b k i / R % 512)).map
          (fun n : Nat => (n : Int)) := by
    rw [List.map_map]
    exact List.map_congr_left (fun i _ => by
      simp only [Function.comp]; rw [fxTermX_exact m a ha, fxTermY_exact m b hb, split_mid])
  have lh : (termIdx m k).reverse.map (fun i => fxMulHi (fxTermX m a.toI k i) (fxTermY m b.toI k i))
      = ((termIdx m k).reverse.map (fun i => termX m a k i * termY m b k i / 2 ^ 60)).map
          (fun n : Nat => (n : Int)) := by
    rw [List.map_map]
    exact List.map_congr_left (fun i hi => by
      simp only [Function.comp]
      rw [fxTermX_exact m a ha, fxTermY_exact m b hb,
        fxMulHi_nat _ _ (wideProd_lt m a b ha hb k i hk (termIdx_lt m k i (List.mem_reverse.mp hi)))])
  have hw := wideHi_lt78 m a b ha hb k hk
  have hR : R = 2251799813685248 := rfl
  unfold wideHi at hw
  unfold fxWideHi wideHi
  rw [lm, lh, fxSumL_nat _ (by rw [hmid]; omega),
    fxSumL_nat _ (by rw [hhi]; omega), hmid, hhi, fxShl_nat _ _ (by omega),
    fxAdd_nat _ _ (by omega)]

/-- Zero silent wraparound in every product: the fixnum `fp-wide` expansion equals the exact model. -/
theorem fxFpWide_exact (m : WideMode) (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    fxFpWide m a.toI b.toI = (fp_wide m a b).toI := by
  unfold fxFpWide fp_wide
  simp only [fxWideLo_exact m a b ha hb, fxWideHi_exact m a b ha hb _ (by decide : 0 < 5),
    fxWideHi_exact m a b ha hb _ (by decide : 1 < 5), fxWideHi_exact m a b ha hb _ (by decide : 2 < 5),
    fxWideHi_exact m a b ha hb _ (by decide : 3 < 5), fxWideHi_exact m a b ha hb _ (by decide : 4 < 5)]
  exact fxCarry_exact _ _ _ _ _ _ _ _ _ _ (wide_carryIn m a b ha hb)


/-! ### Exact value of `fp-wide` modulo p -/

def wideSum (m : WideMode) (a b : Field51) : Nat :=
  (wideProds m a b 0).sum + (wideProds m a b 1).sum * R + (wideProds m a b 2).sum * R ^ 2
    + (wideProds m a b 3).sum * R ^ 3 + (wideProds m a b 4).sum * R ^ 4

theorem fp_wide_val (m : WideMode) (a b : Field51) :
    fieldVal (fp_wide m a b) % P25519 = wideSum m a b % P25519 := by
  obtain ⟨c, hc⟩ := fp_carry_val (wideLo m a b 0) (wideHi m a b 0) (wideLo m a b 1) (wideHi m a b 1)
    (wideLo m a b 2) (wideHi m a b 2) (wideLo m a b 3) (wideHi m a b 3) (wideLo m a b 4) (wideHi m a b 4)
  rw [fp_wide, mod_of_carry hc, coeffVal, wide_coeff, wide_coeff, wide_coeff, wide_coeff, wide_coeff]
  rfl

/-- The folded schoolbook convolution: `A * B = sum + p * D` with the explicit `R^5 = p + 19` overflow `D`. -/
theorem wideSum_mul (a b : Field51) :
    wideSum .mul a b + P25519 * ((a.v1 * b.v4 + a.v2 * b.v3 + a.v3 * b.v2 + a.v4 * b.v1)
      + (a.v2 * b.v4 + a.v3 * b.v3 + a.v4 * b.v2) * R + (a.v3 * b.v4 + a.v4 * b.v3) * R ^ 2
      + a.v4 * b.v4 * R ^ 3) = fieldVal a * fieldVal b := by
  simp [wideSum, wideProds, termIdx, termX, termY, pairIdx, limb, skipTerm, List.range, List.range.loop,
    List.filter, fieldVal, P25519, R]
  grind

theorem wideSum_sq (a : Field51) :
    wideSum .sq a a + P25519 * ((2 * a.v1 * a.v4 + 2 * a.v2 * a.v3) + (2 * a.v2 * a.v4 + a.v3 * a.v3) * R
      + 2 * a.v3 * a.v4 * R ^ 2 + a.v4 * a.v4 * R ^ 3) = fieldVal a * fieldVal a := by
  simp [wideSum, wideProds, termIdx, termX, termY, pairIdx, limb, skipTerm, List.range, List.range.loop,
    List.filter, fieldVal, P25519, R]
  grind

theorem wideSum_scale (a : Field51) : wideSum .scale a a = 121665 * fieldVal a := by
  simp [wideSum, wideProds, termIdx, termX, termY, limb, skipTerm, List.range, List.range.loop,
    List.filter, fieldVal, R]
  grind

theorem fp_mul_val (a b : Field51) :
    fieldVal (fp_mul a b) % P25519 = (fieldVal a * fieldVal b) % P25519 := by
  rw [fp_mul, fp_wide_val, ← wideSum_mul, Nat.add_mul_mod_self_left]

theorem fp_square_val (a : Field51) :
    fieldVal (fp_square a) % P25519 = (fieldVal a * fieldVal a) % P25519 := by
  rw [fp_square, fp_wide_val, ← wideSum_sq, Nat.add_mul_mod_self_left]

theorem fp_a24_val (a : Field51) : fieldVal (fp_a24 a) % P25519 = (121665 * fieldVal a) % P25519 := by
  rw [fp_a24, fp_wide_val, wideSum_scale]


/-! ### Public wrappers: bounded output, zero overflow, exact fixnum model -/

theorem fp_mul_bounded (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    BoundedField (fp_mul a b) :=
  fp_carry_bounded _ _ _ _ _ _ _ _ _ _ (wide_carryIn .mul a b ha hb)

theorem fp_square_bounded (a : Field51) (ha : BoundedField a) : BoundedField (fp_square a) :=
  fp_carry_bounded _ _ _ _ _ _ _ _ _ _ (wide_carryIn .sq a a ha ha)

theorem fp_a24_bounded (a : Field51) (ha : BoundedField a) : BoundedField (fp_a24 a) :=
  fp_carry_bounded _ _ _ _ _ _ _ _ _ _ (wide_carryIn .scale a a ha ha)

theorem fxFpMul_exact (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    fxFpWide .mul a.toI b.toI = (fp_mul a b).toI := fxFpWide_exact .mul a b ha hb

theorem fxFpSquare_exact (a : Field51) (ha : BoundedField a) :
    fxFpWide .sq a.toI a.toI = (fp_square a).toI := fxFpWide_exact .sq a a ha ha

theorem fxFpA24_exact (a : Field51) (ha : BoundedField a) :
    fxFpWide .scale a.toI a.toI = (fp_a24 a).toI := fxFpWide_exact .scale a a ha ha

/-- No silent 61-bit wraparound anywhere in `fp-mul` / `fp-square` / `fp-a24`: every operand is a fixnum,
    every exact product is below 2^120 (so `fxmulhi` never wraps), every summed piece is below 2^60, and
    every carry intermediate is below 2^58. -/
theorem fp_wide_no_overflow (m : WideMode) (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) :
    (∀ k, k < 5 → ∀ i ∈ termIdx m k, termX m a k i < 2 ^ 60 ∧ termY m b k i < 2 ^ 60 ∧
        termX m a k i * termY m b k i < 2 ^ 120) ∧
    (∀ k, k < 5 → wideLo m a b k < 2 ^ 60 ∧ wideHi m a b k < 2 ^ 60) ∧
    (∀ x ∈ carryIntermediates (wideLo m a b 0) (wideHi m a b 0) (wideLo m a b 1) (wideHi m a b 1)
      (wideLo m a b 2) (wideHi m a b 2) (wideLo m a b 3) (wideHi m a b 3) (wideLo m a b 4) (wideHi m a b 4),
      x < 2 ^ 58) := by
  refine ⟨fun k hk i hi => ⟨?_, ?_, wideProd_lt m a b ha hb k i hk (termIdx_lt m k i hi)⟩,
    fun k hk => ⟨?_, ?_⟩, fp_carry_no_overflow _ _ _ _ _ _ _ _ _ _ (wide_carryIn m a b ha hb)⟩
  · have h1 := termX_le m a ha k i
    have h2 : wx m k i ≤ 2 := by cases m <;> simp only [wx] <;> (try split) <;> omega
    have h3 := Nat.mul_le_mul_right LM h2
    unfold LM R at *; omega
  · have h1 := limb_le b hb (pairIdx k i)
    unfold LM R at h1
    cases m <;> simp only [termY] <;> (try split) <;> omega
  · have := wideLo_le m a b k; unfold R at *; omega
  · have := wideHi_lt78 m a b ha hb k hk; unfold R at *; omega

/-! ## Canonical encoding (`fp-to-bytes`) -/

/-- The branch-free freeze: `q` is the carry out of `a + 19`; then add `19 q` and drop bit 255. -/
def toBytesQ (a : Field51) : Nat :=
  let c0 := (a.v0 + 19) / R
  let c1 := (a.v1 + c0) / R
  let c2 := (a.v2 + c1) / R
  let c3 := (a.v3 + c2) / R
  (a.v4 + c3) / R

def fp_to_bytes_limbs (a : Field51) : Field51 :=
  let q := toBytesQ a
  let w0 := a.v0 + 19 * q
  let w1 := a.v1 + w0 / R
  let w2 := a.v2 + w1 / R
  let w3 := a.v3 + w2 / R
  let w4 := a.v4 + w3 / R
  ⟨w0 % R, w1 % R, w2 % R, w3 % R, w4 % R⟩

def fp_to_bytes_val (a : Field51) : Nat := fieldVal (fp_to_bytes_limbs a)

def fxToBytesLimbs (a : FieldI) : FieldI :=
  let m : Int := 2251799813685247
  let c0 := fxShr (fxAdd a.v0 19) 51
  let c1 := fxShr (fxAdd a.v1 c0) 51
  let c2 := fxShr (fxAdd a.v2 c1) 51
  let c3 := fxShr (fxAdd a.v3 c2) 51
  let q := fxShr (fxAdd a.v4 c3) 51
  let w0 := fxAdd a.v0 (fxMul 19 q)
  let w1 := fxAdd a.v1 (fxShr w0 51)
  let w2 := fxAdd a.v2 (fxShr w1 51)
  let w3 := fxAdd a.v3 (fxShr w2 51)
  let w4 := fxAdd a.v4 (fxShr w3 51)
  ⟨fxAnd w0 m, fxAnd w1 m, fxAnd w2 m, fxAnd w3 m, fxAnd w4 m⟩

theorem toBytesQ_cases (a : Field51) (h : BoundedField a) :
    (fieldVal a ≥ P25519 ∧ toBytesQ a = 1) ∨ (fieldVal a < P25519 ∧ toBytesQ a = 0) := by
  obtain ⟨h0, h1, h2, h3, h4⟩ := h
  by_cases hc : fieldVal a ≥ P25519
  · left; refine ⟨hc, ?_⟩; simp only [toBytesQ, fieldVal, P25519, R] at *; omega
  · right; refine ⟨by omega, ?_⟩; simp only [toBytesQ, fieldVal, P25519, R] at *; omega

/-- The branch-free carry `q` is exactly `[fieldVal a >= p]`. -/
theorem toBytesQ_exact (a : Field51) (h : BoundedField a) :
    toBytesQ a = if fieldVal a ≥ P25519 then 1 else 0 := by
  rcases toBytesQ_cases a h with ⟨hc, hq⟩ | ⟨hc, hq⟩
  · rw [hq]; simp [hc]
  · rw [hq]; simp [Nat.not_le.mpr hc]

theorem fp_to_bytes_val_eq (a : Field51) (h : BoundedField a) :
    fp_to_bytes_val a = fieldVal a % P25519 := by
  have hq := toBytesQ_cases a h
  have hlt := bounded_fieldVal_lt_two_p a h
  have e1 : fp_to_bytes_val a + (a.v4 + (a.v3 + (a.v2 + (a.v1 + (a.v0 + 19 * toBytesQ a) / R) / R) / R) / R) / R
      * R ^ 5 = fieldVal a + 19 * toBytesQ a := by
    simp only [fp_to_bytes_val, fp_to_bytes_limbs, fieldVal, R]; omega
  have e2 : fp_to_bytes_val a < R ^ 5 := by
    simp only [fp_to_bytes_val, fp_to_bytes_limbs, fieldVal, R]; omega
  generalize (a.v4 + (a.v3 + (a.v2 + (a.v1 + (a.v0 + 19 * toBytesQ a) / R) / R) / R) / R) / R = t at e1
  generalize fp_to_bytes_val a = out at e1 e2 ⊢
  generalize toBytesQ a = q at hq e1
  generalize fieldVal a = V at hq e1 hlt ⊢
  have hR : R ^ 5 = 57896044618658097711785492504343953926634992332820282019728792003956564819968 := by
    decide
  have hP : P25519 = 57896044618658097711785492504343953926634992332820282019728792003956564819949 := by
    decide
  rw [hR] at e1 e2
  rw [hP] at hq hlt ⊢
  omega

theorem fp_to_bytes_lt_p (a : Field51) (h : BoundedField a) : fp_to_bytes_val a < P25519 := by
  rw [fp_to_bytes_val_eq a h]; exact Nat.mod_lt _ (by decide)

theorem fp_to_bytes_canonical_limbs (a : Field51) :
    (fp_to_bytes_limbs a).v0 < R ∧ (fp_to_bytes_limbs a).v1 < R ∧ (fp_to_bytes_limbs a).v2 < R ∧
      (fp_to_bytes_limbs a).v3 < R ∧ (fp_to_bytes_limbs a).v4 < R := by
  simp only [fp_to_bytes_limbs, R]; omega

theorem fxToBytes_exact (a : Field51) (h : BoundedField a) :
    fxToBytesLimbs a.toI = (fp_to_bytes_limbs a).toI := by
  have hq := toBytesQ_cases a h
  obtain ⟨h0, h1, h2, h3, h4⟩ := h
  simp only [R, toBytesQ] at *
  have e19 : ∀ n : Nat, n + 19 < 2 ^ 60 → fxAdd (n : Int) 19 = ((n + 19 : Nat) : Int) :=
    fun n hn => fxAdd_nat n 19 hn
  simp (disch := omega) only [fxToBytesLimbs, fp_to_bytes_limbs, toBytesQ, Field51.toI, e19, fxShr_nat,
    fxAdd_nat, fxMul_19, fxAnd_M51, R]


/-! ### Byte packing (`fp-store`) -/

theorem or_shift_eq_add {x n : Nat} (h : x < 2 ^ n) (y : Nat) : x ||| (y <<< n) = 2 ^ n * y + x := by
  apply Nat.eq_of_testBit_eq
  intro j
  rw [Nat.testBit_or, Nat.testBit_shiftLeft, Nat.testBit_two_pow_mul_add _ h]
  by_cases hj : j < n
  · simp [hj, Nat.not_le_of_lt hj]
  · have hnj : n ≤ j := Nat.le_of_not_lt hj
    have hx : x.testBit j = false :=
      Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le h (Nat.pow_le_pow_right (by decide) hnj))
    simp [hj, hnj, hx]

/-- The five little-endian words `fp-store` appends: four `u56` and one `u32` (each append keeps only the low
    bits of its word, which is the `%` here). -/
def storeWords (v : Field51) : List Nat :=
  [(v.v0 ||| (v.v1 <<< 51)) % 2 ^ 56, ((v.v1 >>> 5) ||| (v.v2 <<< 46)) % 2 ^ 56,
   ((v.v2 >>> 10) ||| (v.v3 <<< 41)) % 2 ^ 56, ((v.v3 >>> 15) ||| (v.v4 <<< 36)) % 2 ^ 56,
   (v.v4 >>> 20) % 2 ^ 32]

/-- The little-endian integer value of the 32-byte string built from the words. -/
def wordsVal : List Nat → Nat
  | [w0, w1, w2, w3, w4] => w0 + w1 * 2 ^ 56 + w2 * 2 ^ 112 + w3 * 2 ^ 168 + w4 * 2 ^ 224
  | _ => 0

theorem fp_store_val (v : Field51) (h0 : v.v0 < R) (h1 : v.v1 < R) (h2 : v.v2 < R) (h3 : v.v3 < R)
    (h4 : v.v4 < R) : wordsVal (storeWords v) = fieldVal v := by
  unfold R at *
  simp only [storeWords, wordsVal, fieldVal, R, Nat.shiftRight_eq_div_pow]
  rw [or_shift_eq_add h0, or_shift_eq_add (by omega), or_shift_eq_add (by omega),
    or_shift_eq_add (by omega)]
  omega

/-- The full encoder: the 32-byte output of `fp-to-bytes` is the little-endian encoding of `a mod p`. -/
theorem fp_to_bytes_encodes (a : Field51) (h : BoundedField a) :
    wordsVal (storeWords (fp_to_bytes_limbs a)) = fieldVal a % P25519 ∧
      wordsVal (storeWords (fp_to_bytes_limbs a)) < P25519 := by
  obtain ⟨c0, c1, c2, c3, c4⟩ := fp_to_bytes_canonical_limbs a
  rw [fp_store_val _ c0 c1 c2 c3 c4]
  exact ⟨fp_to_bytes_val_eq a h, fp_to_bytes_lt_p a h⟩

/-- `fp-store` word on fixnums: `fxshl` wraps modulo 2^61, but the `u56` append keeps the low 56 bits only,
    which agree with the exact shift. -/
theorem store_word_faithful (x y n : Nat) (hx : x < 2 ^ 60) :
    toU (fxOr (x : Int) (fxShl (y : Int) n)) % 2 ^ 56 = (x ||| (y <<< n)) % 2 ^ 56 := by
  unfold fxOr fromU fxShl
  rw [toU_fxWrap, toU_natMod, toU_nat x (by omega), toU_fxWrap,
    show (y : Int) * 2 ^ n = ((y * 2 ^ n : Nat) : Int) by rw [Int.natCast_mul, Int.natCast_pow]; rfl,
    toU_natMod, Nat.mod_mod_of_dvd _ (by decide), Nat.or_mod_two_pow, Nat.or_mod_two_pow,
    Nat.mod_mod_of_dvd _ (by decide), Nat.shiftLeft_eq]

/-! ## Constant-time selection (`fp-select`, `fp-mask`) -/

def fp_select (a b : Field51) (bit : Nat) : Field51 := if bit = 0 then a else b

def fpMask (x y mask : Int) : Int := fxXor x (fxAnd mask (fxXor x y))

def fxFpSelect (a b : FieldI) (bit : Int) : FieldI :=
  let m := fxSub 0 bit
  ⟨fpMask a.v0 b.v0 m, fpMask a.v1 b.v1 m, fpMask a.v2 b.v2 m, fpMask a.v3 b.v3 m, fpMask a.v4 b.v4 m⟩

theorem fxXor_nat (x y : Nat) (hx : x < 2 ^ 60) (hy : y < 2 ^ 60) :
    fxXor (x : Int) (y : Int) = ((x ^^^ y : Nat) : Int) := by
  unfold fxXor
  rw [toU_nat x (by omega), toU_nat y (by omega)]
  exact fromU_small _ (Nat.xor_lt_two_pow hx hy)

theorem fpMask_zero (x y : Nat) (hx : x < 2 ^ 60) (hy : y < 2 ^ 60) : fpMask x y 0 = x := by
  unfold fpMask
  rw [fxXor_nat x y hx hy]
  unfold fxAnd
  rw [show toU 0 = 0 by decide, Nat.zero_and, show fromU 0 = ((0 : Nat) : Int) by decide,
    fxXor_nat x 0 hx (by decide), Nat.xor_zero]

theorem fpMask_ones (x y : Nat) (hx : x < 2 ^ 60) (hy : y < 2 ^ 60) : fpMask x y (-1) = y := by
  have hxy := Nat.xor_lt_two_pow hx hy
  unfold fpMask
  rw [fxXor_nat x y hx hy]
  unfold fxAnd
  rw [show toU (-1) = 2 ^ 61 - 1 by decide, toU_nat _ (by omega), Nat.and_comm,
    Nat.and_two_pow_sub_one_eq_mod, Nat.mod_eq_of_lt (by omega), fromU_small _ hxy,
    fxXor_nat x _ hx hxy, ← Nat.xor_assoc, Nat.xor_self, Nat.zero_xor]

theorem fp_select_zero (a b : Field51) : fp_select a b 0 = a := rfl

theorem fp_select_one (a b : Field51) : fp_select a b 1 = b := rfl

theorem fp_select_bounded (a b : Field51) (bit : Nat) (ha : BoundedField a) (hb : BoundedField b) :
    BoundedField (fp_select a b bit) := by
  unfold fp_select; split <;> assumption

/-- The branch-free fixnum selection agrees with `fp_select` for `bit` in `{0, 1}`. -/
theorem fxFpSelect_exact (a b : Field51) (ha : BoundedField a) (hb : BoundedField b) (bit : Nat)
    (hbit : bit ≤ 1) : fxFpSelect a.toI b.toI bit = (fp_select a b bit).toI := by
  obtain ⟨a0, a1, a2, a3, a4⟩ := ha; obtain ⟨b0, b1, b2, b3, b4⟩ := hb
  unfold R at *
  have hb' : bit = 0 ∨ bit = 1 := by omega
  rcases hb' with h | h <;> subst h
  · simp only [fxFpSelect, fp_select, Field51.toI, show fxSub 0 ((0 : Nat) : Int) = 0 by decide]
    rw [fpMask_zero _ _ (by omega) (by omega), fpMask_zero _ _ (by omega) (by omega),
      fpMask_zero _ _ (by omega) (by omega), fpMask_zero _ _ (by omega) (by omega),
      fpMask_zero _ _ (by omega) (by omega)]
    rfl
  · simp only [fxFpSelect, fp_select, Field51.toI, show fxSub 0 ((1 : Nat) : Int) = -1 by decide]
    rw [fpMask_ones _ _ (by omega) (by omega), fpMask_ones _ _ (by omega) (by omega),
      fpMask_ones _ _ (by omega) (by omega), fpMask_ones _ _ (by omega) (by omega),
      fpMask_ones _ _ (by omega) (by omega)]
    rfl


/-! ## Branch-free masks and the signed radix-16 comb recoding -/

/-- `ct-eq-mask`: `0 - (((a xor b) - 1) >> 8 & 1)`. -/
def ctEqMask (a b : Int) : Int := fxSub 0 (fxAnd (fxShr (fxSub (fxXor a b) 1) 8) 1)

theorem ct_eq_mask_spec :
    ∀ a : Nat, a < 16 → ∀ b : Nat, b < 16 → ctEqMask (a : Int) (b : Int) = if a = b then -1 else 0 := by
  decide

/-- One mask of `ed-make-masks`: `((j xor digit) - 1) >> 8`. -/
def edMask (digit j : Int) : Int := fxShr (fxSub (fxXor j digit) 1) 8

/-- The `ed-make-masks` loop: store mask `j` for `j = 0 .. 15` into a 16-entry vector of zeros. -/
def edMakeMasksAux (digit : Int) (m : List Int) (j : Nat) : Nat → List Int
  | 0 => m
  | n + 1 => edMakeMasksAux digit (m.set j (edMask digit j)) (j + 1) n

def edMakeMasks (digit : Int) : List Int := edMakeMasksAux digit (List.replicate 16 0) 0 16

theorem ed_make_masks_spec :
    ∀ d : Nat, d < 16 →
      edMakeMasks (d : Int) = (List.range 16).map (fun j => if j = d then (-1 : Int) else 0) := by
  decide

/-- `ed-comb-entry` sign and magnitude: `neg = ((d + 16) >> 4) xor 1`, `|d| = d - 2 neg d`. -/
def combNeg (d : Int) : Int := fxXor (fxShr (fxAdd d 16) 4) 1
def combAbs (d : Int) : Int := fxSub d (fxMul (fxMul 2 (combNeg d)) d)

theorem comb_entry_sign_abs :
    ∀ n : Nat, n < 17 → combNeg ((n : Int) - 8) = (if n < 8 then 1 else 0) ∧
      combAbs ((n : Int) - 8) = (((n : Int) - 8).natAbs : Int) := by
  decide

/-- Byte `k` of a little-endian 256-bit scalar. -/
def byteAt (s k : Nat) : Nat := s / 256 ^ k % 256

/-- `(byte s (i >> 1)) >> ((i & 1) << 2) & 15`, the nibble read of `ed-comb-recode`. -/
def nibble (s i : Nat) : Nat := (byteAt s (i >>> 1) >>> ((i &&& 1) <<< 2)) &&& 15

theorem nibble_eq (s i : Nat) : nibble s i = s / 16 ^ i % 16 := by
  unfold nibble byteAt
  rw [Nat.shiftRight_eq_div_pow, Nat.shiftRight_eq_div_pow, Nat.shiftLeft_eq,
    show (15 : Nat) = 2 ^ 4 - 1 from rfl, Nat.and_two_pow_sub_one_eq_mod,
    show (1 : Nat) = 2 ^ 1 - 1 from rfl, Nat.and_two_pow_sub_one_eq_mod]
  have hi : i = 2 * (i / 2) + i % 2 := (Nat.div_add_mod i 2).symm
  have h256 : (256 : Nat) ^ (i / 2) = 16 ^ (2 * (i / 2)) := by rw [Nat.pow_mul]
  rcases Nat.mod_two_eq_zero_or_one i with h | h
  · rw [h, h256]
    rw [h, Nat.add_zero] at hi
    rw [← hi]
    simp only [Nat.zero_mul, Nat.pow_zero, Nat.div_one]
    exact Nat.mod_mod_of_dvd _ (by decide)
  · rw [h, h256]
    rw [h] at hi
    rw [Nat.one_mul, show (2 : Nat) ^ (2 ^ 2) = 16 from rfl,
      show (256 : Nat) = 16 * 16 from rfl, Nat.mod_mul_right_div_self, Nat.mod_mod, Nat.div_div_eq_div_mul,
      ← Nat.pow_succ, show (2 * (i / 2)).succ = i by omega]

/-- The `ed-comb-recode` loop: `v = nibble + carry`, `c = (v + 8) >> 4` (forced to 0 at `i = 63`), digit
    `v - (c << 4)`. -/
def recodeAux (nib : Nat → Int) : Nat → Int → Nat → List Int
  | _, _, 0 => []
  | i, carry, n + 1 =>
    let v := fxAdd (nib i) carry
    let c := if i = 63 then 0 else fxShr (fxAdd v 8) 4
    fxSub v (fxShl c 4) :: recodeAux nib (i + 1) c n

def edCombRecode (s : Nat) : List Int := recodeAux (fun i => (nibble s i : Int)) 0 0 64

/-- Signed radix-16 value `d0 + 16 d1 + 16^2 d2 + ...`. -/
def sval : List Int → Int
  | [] => 0
  | d :: ds => d + 16 * sval ds

/-- `sum_{k < n} nib (i + k) 16^k`. -/
def nsum (nib : Nat → Int) (i : Nat) : Nat → Int
  | 0 => 0
  | n + 1 => nib i + 16 * nsum nib (i + 1) n

theorem fxSmall_add (a b : Int) (h1 : -(2 ^ 59 : Int) ≤ a) (h2 : a < 2 ^ 59) (h3 : -(2 ^ 59 : Int) ≤ b)
    (h4 : b < 2 ^ 59) : fxAdd a b = a + b := by
  unfold fxAdd; exact fxWrap_of_range _ (by omega) (by omega)

theorem fxSmall_sub (a b : Int) (h1 : -(2 ^ 59 : Int) ≤ a) (h2 : a < 2 ^ 59) (h3 : -(2 ^ 59 : Int) ≤ b)
    (h4 : b < 2 ^ 59) : fxSub a b = a - b := by
  unfold fxSub; exact fxWrap_of_range _ (by omega) (by omega)

/-- One recoding step on a nibble `0 <= nb <= 15` and a carry in `{0, 1}`. -/
theorem recode_step (nb c : Int) (h1 : 0 ≤ nb) (h2 : nb ≤ 15) (hc : c = 0 ∨ c = 1) :
    fxAdd nb c = nb + c ∧ fxShr (fxAdd (fxAdd nb c) 8) 4 = (nb + c + 8) / 16 ∧
      ((nb + c + 8) / 16 = 0 ∨ (nb + c + 8) / 16 = 1) ∧
      fxSub (fxAdd nb c) (fxShl ((nb + c + 8) / 16) 4) = nb + c - 16 * ((nb + c + 8) / 16) ∧
      fxSub (fxAdd nb c) (fxShl 0 4) = nb + c := by
  have e1 : fxAdd nb c = nb + c := fxSmall_add _ _ (by omega) (by omega) (by omega) (by omega)
  have e2 : fxAdd (nb + c) 8 = nb + c + 8 := fxSmall_add _ _ (by omega) (by omega) (by omega) (by omega)
  have e3 : ∀ x : Int, (x = 0 ∨ x = 1) → fxShl x 4 = 16 * x := by
    intro x hx; unfold fxShl; rw [fxWrap_of_range _ (by omega) (by omega)]; omega
  have hq : (nb + c + 8) / 16 = 0 ∨ (nb + c + 8) / 16 = 1 := by omega
  refine ⟨e1, ?_, hq, ?_, ?_⟩
  · rw [e1, e2]; unfold fxShr; rfl
  · rw [e1, e3 _ hq]; exact fxSmall_sub _ _ (by omega) (by omega) (by omega) (by omega)
  · rw [e1, e3 0 (Or.inl rfl), fxSmall_sub _ _ (by omega) (by omega) (by omega) (by omega)]; omega

theorem recode_value (nib : Nat → Int) (hnib : ∀ k, 0 ≤ nib k ∧ nib k ≤ 15) :
    ∀ n i c, i + n = 64 → (c = 0 ∨ c = 1) →
      sval (recodeAux nib i c n) = (if n = 0 then 0 else c) + nsum nib i n := by
  intro n
  induction n with
  | zero => intro i c _ _; rfl
  | succ n ih =>
    intro i c hin hc
    obtain ⟨s1, s2, s3, s4, s5⟩ := recode_step (nib i) c (hnib i).1 (hnib i).2 hc
    simp only [recodeAux, sval, nsum]
    by_cases h63 : i = 63
    · have hn : n = 0 := by omega
      subst hn
      subst h63
      simp only [↓reduceIte]
      rw [s5]
      simp only [recodeAux, sval, nsum, Nat.zero_add, Nat.one_ne_zero, ↓reduceIte]
      omega
    · simp only [h63, ↓reduceIte]
      rw [s2, s4, ih (i + 1) _ (by omega) s3]
      have hn : n ≠ 0 := by omega
      simp only [hn, ↓reduceIte, Nat.add_one_ne_zero]
      omega

theorem recode_digits (nib : Nat → Int) (hnib : ∀ k, 0 ≤ nib k ∧ nib k ≤ 15) (h63 : nib 63 ≤ 7) :
    ∀ n i c, i + n = 64 → (c = 0 ∨ c = 1) → ∀ k, k < n →
      (k + i < 63 → -8 ≤ (recodeAux nib i c n).getD k 0 ∧ (recodeAux nib i c n).getD k 0 < 8) ∧
      (k + i = 63 → 0 ≤ (recodeAux nib i c n).getD k 0 ∧ (recodeAux nib i c n).getD k 0 ≤ 8) := by
  intro n
  induction n with
  | zero => intro i c _ _ k hk; omega
  | succ n ih =>
    intro i c hin hc k hk
    obtain ⟨s1, s2, s3, s4, s5⟩ := recode_step (nib i) c (hnib i).1 (hnib i).2 hc
    have hb := hnib i
    cases k with
    | zero =>
      simp only [recodeAux, List.getD_cons_zero]
      by_cases hi : i = 63
      · subst hi; simp only [↓reduceIte]; rw [s5]; constructor <;> intro h <;> omega
      · simp only [hi, ↓reduceIte]; rw [s2, s4]; constructor <;> intro h <;> omega
    | succ k =>
      simp only [recodeAux, List.getD_cons_succ]
      by_cases hi : i = 63
      · omega
      · simp only [hi, ↓reduceIte]; rw [s2]
        have := ih (i + 1) _ (by omega) s3 k (by omega)
        constructor <;> intro h
        · exact this.1 (by omega)
        · exact this.2 (by omega)

theorem nsum_eq (s : Nat) : ∀ n i, nsum (fun k => ((s / 16 ^ k % 16 : Nat) : Int)) i n
    = ((s / 16 ^ i % 16 ^ n : Nat) : Int) := by
  intro n
  induction n with
  | zero => intro i; simp [nsum, Nat.mod_one]
  | succ n ih =>
    intro i
    simp only [nsum]
    have e1 : s / 16 ^ (i + 1) = s / 16 ^ i / 16 := by rw [Nat.pow_succ, Nat.div_div_eq_div_mul]
    have e2 : s / 16 ^ i % 16 ^ (n + 1) = s / 16 ^ i % 16 + 16 * (s / 16 ^ i / 16 % 16 ^ n) := by
      rw [Nat.pow_succ, Nat.mul_comm (16 ^ n) 16, Nat.mod_mul]
    rw [ih (i + 1), e1, e2]
    omega

/-- `ed-comb-recode` on any scalar below 2^255: 64 signed digits, `d_i` in `[-8, 8)` for `i < 63`, top digit
    in `[0, 8]`, whose signed radix-16 value is exactly the scalar. -/
theorem ed_comb_recode_correct (s : Nat) (hs : s < 2 ^ 255) :
    (edCombRecode s).length = 64 ∧ sval (edCombRecode s) = s ∧
      (∀ k, k < 63 → -8 ≤ (edCombRecode s).getD k 0 ∧ (edCombRecode s).getD k 0 < 8) ∧
      0 ≤ (edCombRecode s).getD 63 0 ∧ (edCombRecode s).getD 63 0 ≤ 8 := by
  have hnib : ∀ k, 0 ≤ ((nibble s k : Nat) : Int) ∧ ((nibble s k : Nat) : Int) ≤ 15 := by
    intro k; rw [nibble_eq]; have := Nat.mod_lt (s / 16 ^ k) (by decide : 16 > 0); omega
  have h63 : ((nibble s 63 : Nat) : Int) ≤ 7 := by
    rw [nibble_eq]
    have : s / 16 ^ 63 < 8 := by
      rw [Nat.div_lt_iff_lt_mul (by decide)]; exact Nat.lt_of_lt_of_le hs (by decide)
    omega
  have hd := recode_digits _ hnib h63 64 0 0 rfl (Or.inl rfl)
  refine ⟨?_, ?_, fun k hk => (hd k (by omega)).1 (by omega), (hd 63 (by decide)).2 rfl⟩
  · have : ∀ n i c, (recodeAux (fun i => (nibble s i : Int)) i c n).length = n := by
      intro n; induction n with
      | zero => intro i c; rfl
      | succ n ih => intro i c; simp only [recodeAux, List.length_cons, ih]
    exact this 64 0 0
  · unfold edCombRecode
    rw [recode_value _ hnib 64 0 0 rfl (Or.inl rfl)]
    have hn : (fun i => ((nibble s i : Nat) : Int)) = (fun k => ((s / 16 ^ k % 16 : Nat) : Int)) := by
      funext k; rw [nibble_eq]
    rw [hn, nsum_eq]
    simp only [Nat.pow_zero, Nat.div_one]
    rw [Nat.mod_eq_of_lt (Nat.lt_of_lt_of_le hs (by decide))]
    simp


/-! ## X25519 scalar clamping -/

/-- `x25519-clamp-scalar` on the little-endian scalar: byte 0 `& 248`, bytes 1..30 kept, byte 31 `& 127 | 64`. -/
def clampScalar (s : Nat) : Nat :=
  (byteAt s 0 &&& 248) + 256 * (s / 256 % 2 ^ 240) + 2 ^ 248 * ((byteAt s 31 &&& 127) ||| 64)

set_option maxRecDepth 8192 in
theorem clamp_bytes : ∀ b, b < 256 → (b &&& 248) % 8 = 0 ∧ b &&& 248 < 256 ∧
    64 ≤ ((b &&& 127) ||| 64) ∧ ((b &&& 127) ||| 64) < 128 := by
  decide

/-- Clamped scalars have the low three bits clear, bit 255 clear and bit 254 set: they lie in
    `[2^254, 2^255)` and are multiples of the cofactor 8. -/
theorem clamp_props (s : Nat) :
    clampScalar s % 8 = 0 ∧ 2 ^ 254 ≤ clampScalar s ∧ clampScalar s < 2 ^ 255 ∧
      clampScalar s / 2 ^ 254 % 2 = 1 ∧ clampScalar s / 2 ^ 255 = 0 := by
  have h0 := clamp_bytes (byteAt s 0) (Nat.mod_lt _ (by decide))
  have h31 := clamp_bytes (byteAt s 31) (Nat.mod_lt _ (by decide))
  have hm : s / 256 % 2 ^ 240 < 2 ^ 240 := Nat.mod_lt _ (by decide)
  unfold clampScalar
  generalize byteAt s 0 &&& 248 = x at h0 ⊢
  generalize (byteAt s 31 &&& 127) ||| 64 = y at h31 ⊢
  generalize s / 256 % 2 ^ 240 = m at hm ⊢
  omega

/-! ## Fermat inversion chain (`fp-chain250`, `fp-inv`, `ed-pow22523`) -/

/-- `fp-squares`: square `count` times. -/
def squaresG {α : Type} (sq : α → α) (a : α) : Nat → α
  | 0 => a
  | n + 1 => squaresG sq (sq a) n

/-- `fp-chain250`, generic in the squaring and multiplication it uses. -/
def chain250G {α : Type} (sq : α → α) (mul : α → α → α) (z : α) : α × α :=
  let z2 := sq z
  let z8 := squaresG sq z2 2
  let z9 := mul z z8
  let z11 := mul z2 z9
  let p5 := mul (sq z11) z9
  let p10 := mul (squaresG sq p5 5) p5
  let p20 := mul (squaresG sq p10 10) p10
  let p40 := mul (squaresG sq p20 20) p20
  let p50 := mul (squaresG sq p40 10) p10
  let p100 := mul (squaresG sq p50 50) p50
  let p200 := mul (squaresG sq p100 100) p100
  let p250 := mul (squaresG sq p200 50) p50
  (p250, z11)

def invG {α : Type} (sq : α → α) (mul : α → α → α) (z : α) : α :=
  mul (squaresG sq (chain250G sq mul z).1 5) (chain250G sq mul z).2

def pow22523G {α : Type} (sq : α → α) (mul : α → α → α) (v : α) : α :=
  mul (squaresG sq (chain250G sq mul v).1 2) v

def fp_squares (a : Field51) (n : Nat) : Field51 := squaresG fp_square a n
def fp_chain250 (z : Field51) : Field51 × Field51 := chain250G fp_square fp_mul z
def fp_inv (z : Field51) : Field51 := invG fp_square fp_mul z
def ed_pow22523 (v : Field51) : Field51 := pow22523G fp_square fp_mul v

theorem squaresG_rep {α : Type} (sq : α → α) (Q : Nat → α → Prop) (hsq : ∀ e x, Q e x → Q (2 * e) (sq x)) :
    ∀ n e x, Q e x → Q (e * 2 ^ n) (squaresG sq x n) := by
  intro n
  induction n with
  | zero => intro e x h; simpa [squaresG] using h
  | succ n ih =>
    intro e x h
    have := ih (2 * e) (sq x) (hsq e x h)
    rw [show e * 2 ^ (n + 1) = 2 * e * 2 ^ n by rw [Nat.pow_succ]; grind]
    exact this

/-- Any squaring/multiplication pair that doubles/adds an exponent invariant runs the chain to `z^(2^250-1)`
    and `z^11`. -/
theorem chain250G_rep {α : Type} (sq : α → α) (mul : α → α → α) (Q : Nat → α → Prop)
    (hsq : ∀ e x, Q e x → Q (2 * e) (sq x)) (hmul : ∀ a b x y, Q a x → Q b y → Q (a + b) (mul x y))
    (z : α) (hz : Q 1 z) : Q (2 ^ 250 - 1) (chain250G sq mul z).1 ∧ Q 11 (chain250G sq mul z).2 := by
  have hs := squaresG_rep sq Q hsq
  have z2 := hsq _ _ hz
  have z8 := hs 2 _ _ z2
  have z9 := hmul _ _ _ _ hz z8
  have z11 := hmul _ _ _ _ z2 z9
  have p5 := hmul _ _ _ _ (hsq _ _ z11) z9
  have p10 := hmul _ _ _ _ (hs 5 _ _ p5) p5
  have p20 := hmul _ _ _ _ (hs 10 _ _ p10) p10
  have p40 := hmul _ _ _ _ (hs 20 _ _ p20) p20
  have p50 := hmul _ _ _ _ (hs 10 _ _ p40) p10
  have p100 := hmul _ _ _ _ (hs 50 _ _ p50) p50
  have p200 := hmul _ _ _ _ (hs 100 _ _ p100) p100
  have p250 := hmul _ _ _ _ (hs 50 _ _ p200) p50
  exact ⟨p250, z11⟩

theorem invG_rep {α : Type} (sq : α → α) (mul : α → α → α) (Q : Nat → α → Prop)
    (hsq : ∀ e x, Q e x → Q (2 * e) (sq x)) (hmul : ∀ a b x y, Q a x → Q b y → Q (a + b) (mul x y))
    (z : α) (hz : Q 1 z) : Q (P25519 - 2) (invG sq mul z) ∧ Q (2 ^ 252 - 3) (pow22523G sq mul z) := by
  obtain ⟨h250, h11⟩ := chain250G_rep sq mul Q hsq hmul z hz
  have hs := squaresG_rep sq Q hsq
  exact ⟨hmul _ _ _ _ (hs 5 _ _ h250) h11, hmul _ _ _ _ (hs 2 _ _ h250) hz⟩

/-- The exponents themselves: `fp-chain250` yields `2^250 - 1` and `11`, `fp-inv` yields `p - 2 = 2^255 - 21`,
    and `ed-pow22523` yields `2^252 - 3 = (p - 5) / 8`. -/
theorem chain_exponents :
    chain250G (fun e => 2 * e) (· + ·) 1 = (2 ^ 250 - 1, 11) ∧
    invG (fun e => 2 * e) (· + ·) 1 = P25519 - 2 ∧ P25519 - 2 = 2 ^ 255 - 21 ∧
    pow22523G (fun e => 2 * e) (· + ·) 1 = 2 ^ 252 - 3 ∧ (P25519 - 5) / 8 = 2 ^ 252 - 3 := by
  have h := invG_rep (fun e => 2 * e) (· + ·) (fun e x => x = e) (fun e x h => by simp [h])
    (fun a b x y hx hy => by simp [hx, hy]) 1 rfl
  have c := chain250G_rep (fun e => 2 * e) (· + ·) (fun e x => x = e) (fun e x h => by simp [h])
    (fun a b x y hx hy => by simp [hx, hy]) 1 rfl
  refine ⟨Prod.ext c.1 c.2, h.1, by decide, h.2, by decide⟩

/-- `Rep z e x`: `x` is a bounded field element congruent to `z^e` modulo p. -/
def Rep (z : Field51) (e : Nat) (x : Field51) : Prop :=
  BoundedField x ∧ fieldVal x % P25519 = fieldVal z ^ e % P25519

theorem rep_sq (z : Field51) : ∀ e x, Rep z e x → Rep z (2 * e) (fp_square x) := by
  intro e x ⟨hb, hv⟩
  refine ⟨fp_square_bounded x hb, ?_⟩
  rw [fp_square_val, Nat.mul_mod, hv, ← Nat.mul_mod, ← Nat.pow_add, Nat.two_mul]

theorem rep_mul (z : Field51) : ∀ a b x y, Rep z a x → Rep z b y → Rep z (a + b) (fp_mul x y) := by
  intro a b x y ⟨hbx, hx⟩ ⟨hby, hy⟩
  refine ⟨fp_mul_bounded x y hbx hby, ?_⟩
  rw [fp_mul_val, Nat.mul_mod, hx, hy, ← Nat.mul_mod, ← Nat.pow_add]

/-- Fermat inversion: `fp-inv z` is bounded and congruent to `z^(p-2)`; `ed-pow22523 v` to `v^((p-5)/8)`. -/
theorem fp_inv_val (z : Field51) (hz : BoundedField z) :
    BoundedField (fp_inv z) ∧ fieldVal (fp_inv z) % P25519 = fieldVal z ^ (P25519 - 2) % P25519 :=
  (invG_rep fp_square fp_mul (Rep z) (rep_sq z) (rep_mul z) z ⟨hz, by rw [Nat.pow_one]⟩).1

theorem ed_pow22523_val (v : Field51) (hv : BoundedField v) :
    BoundedField (ed_pow22523 v) ∧
      fieldVal (ed_pow22523 v) % P25519 = fieldVal v ^ ((P25519 - 5) / 8) % P25519 := by
  rw [chain_exponents.2.2.2.2]
  exact (invG_rep fp_square fp_mul (Rep v) (rep_sq v) (rep_mul v) v ⟨hv, by rw [Nat.pow_one]⟩).2

theorem fp_chain250_val (z : Field51) (hz : BoundedField z) :
    Rep z (2 ^ 250 - 1) (fp_chain250 z).1 ∧ Rep z 11 (fp_chain250 z).2 :=
  chain250G_rep fp_square fp_mul (Rep z) (rep_sq z) (rep_mul z) z ⟨hz, by rw [Nat.pow_one]⟩

/-- Zero inverts to zero, as X25519 requires: `0^(p-2) = 0`. -/
theorem fp_inv_zero (z : Field51) (hz : BoundedField z) (h0 : fieldVal z % P25519 = 0) :
    fieldVal (fp_inv z) % P25519 = 0 := by
  rw [(fp_inv_val z hz).2, Nat.pow_mod, h0, Nat.zero_pow (by decide)]
  rfl


/-! ## X25519 base point through the birational map `u = (1 + y) / (1 - y) = (Z + Y) / (Z - Y)` -/

theorem int_pow_emod (a m : Int) : ∀ n : Nat, a ^ n % m = (a % m) ^ n % m := by
  intro n
  induction n with
  | zero => rw [Int.pow_zero, Int.pow_zero]
  | succ n ih =>
    rw [Int.pow_succ, Int.pow_succ, Int.mul_emod, ih]
    conv => rhs; rw [Int.mul_emod, Int.emod_emod]

/-- The Montgomery `u` of projective Edwards `(Y : Z)`, with inversion by the Fermat exponent. -/
def uProj (Y Z : Int) : Int := ((Z + Y) * (Z - Y) ^ (P25519 - 2)) % (P25519 : Int)

/-- `x25519-base` value: `fp-to-bytes (fp-mul (fp-add z y) (fp-inv (fp-sub z y)))` encodes `uProj Y Z`. -/
theorem x25519_base_u (y z : Field51) (hy : BoundedField y) (hz : BoundedField z) :
    (fp_to_bytes_val (fp_mul (fp_add z y) (fp_inv (fp_sub z y))) : Int)
      = uProj (fieldVal y) (fieldVal z) := by
  have hs := fp_sub_bounded z y hz hy
  have ha := fp_add_bounded z y hz hy
  have hi := fp_inv_val (fp_sub z y) hs
  have hm := fp_mul_bounded _ _ ha hi.1
  have hyl := bounded_fieldVal_lt_two_p y hy
  have hsub := fp_sub_val z y hz hy
  have hS : (fieldVal (fp_sub z y) : Int) % (P25519 : Int) = ((fieldVal z : Int) - fieldVal y) % P25519 := by
    unfold P25519 at hsub hyl ⊢; omega
  rw [fp_to_bytes_val_eq _ hm, fp_mul_val, Nat.mul_mod, fp_add_val, hi.2, ← Nat.mul_mod]
  unfold uProj
  rw [Int.natCast_emod, Int.natCast_mul, Int.natCast_pow, Int.natCast_add, Int.mul_emod,
    int_pow_emod (fieldVal (fp_sub z y) : Int), hS, ← int_pow_emod, ← Int.mul_emod, Int.add_comm (fieldVal z : Int)]

/-- Projective scaling: `(kY : kZ)` gives `k^(p-1)` times the same `u`. -/
theorem uProj_scale (k Y Z : Int) : uProj (k * Y) (k * Z) = (k ^ (P25519 - 1) * uProj Y Z) % P25519 := by
  unfold uProj
  have he : P25519 - 1 = (P25519 - 2) + 1 := by decide
  rw [show k * Z + k * Y = k * (Z + Y) by rw [Int.mul_add], show k * Z - k * Y = k * (Z - Y) by rw [Int.mul_sub],
    Int.mul_pow, he, Int.pow_succ]
  rw [Int.mul_emod (k ^ (P25519 - 2) * k), Int.emod_emod, ← Int.mul_emod]
  congr 1
  grind

/-- Hence `u` is invariant under any scaling `k` with `k^(p-1) = 1 (mod p)`, i.e. every `k` that is nonzero
    modulo the prime p by Fermat's little theorem (primality of p is not re-proved here). -/
theorem uProj_scale_invariant (k Y Z : Int) (hk : k ^ (P25519 - 1) % (P25519 : Int) = 1) :
    uProj (k * Y) (k * Z) = uProj Y Z := by
  rw [uProj_scale, Int.mul_emod, hk, Int.one_mul, Int.emod_emod]
  unfold uProj; rw [Int.emod_emod]

/-- Cross-multiplied form, valid with no inverse at all: `(kZ + kY)(Z - Y) = (Z + Y)(kZ - kY)`. -/
theorem birational_cross (k Y Z : Int) : (k * Z + k * Y) * (Z - Y) = (Z + Y) * (k * Z - k * Y) := by
  grind


/-! ## Additional overflow certificates -/

/-- Every intermediate fixnum of `fp-to-bytes`, in evaluation order. -/
def toBytesIntermediates (a : Field51) : List Nat :=
  let c0 := (a.v0 + 19) / R
  let c1 := (a.v1 + c0) / R
  let c2 := (a.v2 + c1) / R
  let c3 := (a.v3 + c2) / R
  let q := (a.v4 + c3) / R
  let w0 := a.v0 + 19 * q
  let w1 := a.v1 + w0 / R
  let w2 := a.v2 + w1 / R
  let w3 := a.v3 + w2 / R
  let w4 := a.v4 + w3 / R
  [a.v0 + 19, c0, a.v1 + c0, c1, a.v2 + c1, c2, a.v3 + c2, c3, a.v4 + c3, q, 19 * q, w0, w0 / R, w1, w1 / R,
   w2, w2 / R, w3, w3 / R, w4]

theorem fp_to_bytes_no_overflow (a : Field51) (h : BoundedField a) :
    ∀ x ∈ toBytesIntermediates a, x < 2 ^ 52 := by
  obtain ⟨h0, h1, h2, h3, h4⟩ := h
  simp only [toBytesIntermediates, R, List.mem_cons, List.not_mem_nil, or_false] at *
  intro x hx
  rcases hx with h | h | h | h | h | h | h | h | h | h | h | h | h | h | h | h | h | h | h | h <;>
    subst h <;> omega

/-- The exact split for operands below 2^57 (every `fp-wide` operand is below 2^57). -/
theorem fx_split_exact_57 (x y : Nat) (hx : x < 2 ^ 57) (hy : y < 2 ^ 57) :
    ((x * y : Nat) : Int) = fxMulHi x y * 2 ^ 60 + (fxMul x y) % 2 ^ 60 ∧
    fxAnd (fxMul x y) 2251799813685247 + (fxAnd (fxShr (fxMul x y) 51) 511 + 512 * fxMulHi x y) * 2 ^ 51
      = ((x * y : Nat) : Int) := by
  have h : x * y < 2 ^ 120 := Nat.lt_of_lt_of_le (Nat.mul_lt_mul'' hx hy) (by decide)
  exact ⟨fx_split_exact x y h, fx_split51 x y h⟩

end Field25519Proofs

#print axioms Field25519Proofs.mask51_eq
#print axioms Field25519Proofs.fxWrap_of_range
#print axioms Field25519Proofs.fxWrap_emod
#print axioms Field25519Proofs.fxAdd_nat
#print axioms Field25519Proofs.fxMul_nat
#print axioms Field25519Proofs.fxShr_nat
#print axioms Field25519Proofs.toU_nat
#print axioms Field25519Proofs.toU_fxWrap
#print axioms Field25519Proofs.fromU_small
#print axioms Field25519Proofs.fxAnd_mask
#print axioms Field25519Proofs.toU_natMod
#print axioms Field25519Proofs.natCast_mul2
#print axioms Field25519Proofs.fxMulHi_nat
#print axioms Field25519Proofs.split_lo
#print axioms Field25519Proofs.split_mid
#print axioms Field25519Proofs.fx_split_exact
#print axioms Field25519Proofs.fx_split51
#print axioms Field25519Proofs.bounded_fieldVal_lt_two_p
#print axioms Field25519Proofs.fp_carry_val
#print axioms Field25519Proofs.fp_carry_no_overflow
#print axioms Field25519Proofs.fp_carry_bounded
#print axioms Field25519Proofs.fxAnd_M51
#print axioms Field25519Proofs.fxMul_19
#print axioms Field25519Proofs.fxCarry_exact
#print axioms Field25519Proofs.mod_of_carry
#print axioms Field25519Proofs.two_p_biases
#print axioms Field25519Proofs.fp_add_carryIn
#print axioms Field25519Proofs.fp_add_bounded
#print axioms Field25519Proofs.fp_add_no_overflow
#print axioms Field25519Proofs.fp_add_val
#print axioms Field25519Proofs.fxFpAdd_exact
#print axioms Field25519Proofs.fxSubBias
#print axioms Field25519Proofs.fxSubBias0
#print axioms Field25519Proofs.fxSubBias1
#print axioms Field25519Proofs.fp_sub_limbs_nonneg
#print axioms Field25519Proofs.fp_sub_carryIn
#print axioms Field25519Proofs.fp_sub_bounded
#print axioms Field25519Proofs.fp_sub_no_overflow
#print axioms Field25519Proofs.fp_sub_val
#print axioms Field25519Proofs.fxFpSub_exact
#print axioms Field25519Proofs.fxSumFrom_nat
#print axioms Field25519Proofs.fxSumL_nat
#print axioms Field25519Proofs.sum_lo_hi
#print axioms Field25519Proofs.sum_mod_le
#print axioms Field25519Proofs.sum_le_weighted
#print axioms Field25519Proofs.wide_coeff
#print axioms Field25519Proofs.termIdx_lt
#print axioms Field25519Proofs.termIdx_length
#print axioms Field25519Proofs.limb_le
#print axioms Field25519Proofs.fxLimb_toI
#print axioms Field25519Proofs.mul_le_scaled
#print axioms Field25519Proofs.termX_le
#print axioms Field25519Proofs.termY_le
#print axioms Field25519Proofs.term_le
#print axioms Field25519Proofs.wt_le_38
#print axioms Field25519Proofs.weight_sums
#print axioms Field25519Proofs.wideProd_lt
#print axioms Field25519Proofs.wideSum_le
#print axioms Field25519Proofs.wideLo_le
#print axioms Field25519Proofs.wideHi_lt
#print axioms Field25519Proofs.wideHi4_lt
#print axioms Field25519Proofs.wide_carryIn
#print axioms Field25519Proofs.fxShl_nat
#print axioms Field25519Proofs.fxMul_r2
#print axioms Field25519Proofs.fxMul_r19
#print axioms Field25519Proofs.fxTermX_exact
#print axioms Field25519Proofs.fxTermY_exact
#print axioms Field25519Proofs.wideHi_lt78
#print axioms Field25519Proofs.fxWideLo_exact
#print axioms Field25519Proofs.fxWideHi_exact
#print axioms Field25519Proofs.fxFpWide_exact
#print axioms Field25519Proofs.fp_wide_val
#print axioms Field25519Proofs.wideSum_mul
#print axioms Field25519Proofs.wideSum_sq
#print axioms Field25519Proofs.wideSum_scale
#print axioms Field25519Proofs.fp_mul_val
#print axioms Field25519Proofs.fp_square_val
#print axioms Field25519Proofs.fp_a24_val
#print axioms Field25519Proofs.fp_mul_bounded
#print axioms Field25519Proofs.fp_square_bounded
#print axioms Field25519Proofs.fp_a24_bounded
#print axioms Field25519Proofs.fxFpMul_exact
#print axioms Field25519Proofs.fxFpSquare_exact
#print axioms Field25519Proofs.fxFpA24_exact
#print axioms Field25519Proofs.fp_wide_no_overflow
#print axioms Field25519Proofs.toBytesQ_cases
#print axioms Field25519Proofs.toBytesQ_exact
#print axioms Field25519Proofs.fp_to_bytes_val_eq
#print axioms Field25519Proofs.fp_to_bytes_lt_p
#print axioms Field25519Proofs.fp_to_bytes_canonical_limbs
#print axioms Field25519Proofs.fxToBytes_exact
#print axioms Field25519Proofs.or_shift_eq_add
#print axioms Field25519Proofs.fp_store_val
#print axioms Field25519Proofs.fp_to_bytes_encodes
#print axioms Field25519Proofs.store_word_faithful
#print axioms Field25519Proofs.fxXor_nat
#print axioms Field25519Proofs.fpMask_zero
#print axioms Field25519Proofs.fpMask_ones
#print axioms Field25519Proofs.fp_select_zero
#print axioms Field25519Proofs.fp_select_one
#print axioms Field25519Proofs.fp_select_bounded
#print axioms Field25519Proofs.fxFpSelect_exact
#print axioms Field25519Proofs.ct_eq_mask_spec
#print axioms Field25519Proofs.ed_make_masks_spec
#print axioms Field25519Proofs.comb_entry_sign_abs
#print axioms Field25519Proofs.nibble_eq
#print axioms Field25519Proofs.fxSmall_add
#print axioms Field25519Proofs.fxSmall_sub
#print axioms Field25519Proofs.recode_step
#print axioms Field25519Proofs.recode_value
#print axioms Field25519Proofs.recode_digits
#print axioms Field25519Proofs.nsum_eq
#print axioms Field25519Proofs.ed_comb_recode_correct
#print axioms Field25519Proofs.clamp_bytes
#print axioms Field25519Proofs.clamp_props
#print axioms Field25519Proofs.squaresG_rep
#print axioms Field25519Proofs.chain250G_rep
#print axioms Field25519Proofs.invG_rep
#print axioms Field25519Proofs.chain_exponents
#print axioms Field25519Proofs.rep_sq
#print axioms Field25519Proofs.rep_mul
#print axioms Field25519Proofs.fp_inv_val
#print axioms Field25519Proofs.ed_pow22523_val
#print axioms Field25519Proofs.fp_chain250_val
#print axioms Field25519Proofs.fp_inv_zero
#print axioms Field25519Proofs.int_pow_emod
#print axioms Field25519Proofs.x25519_base_u
#print axioms Field25519Proofs.uProj_scale
#print axioms Field25519Proofs.uProj_scale_invariant
#print axioms Field25519Proofs.birational_cross
#print axioms Field25519Proofs.fp_to_bytes_no_overflow
#print axioms Field25519Proofs.fx_split_exact_57
