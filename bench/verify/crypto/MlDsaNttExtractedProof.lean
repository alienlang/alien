/-
  MlDsaNttExtractedProof: [Extracted Source Bridge] for the FIPS 204 ML-DSA core of
  `lib/crypto_mldsa_ntt.aln` (`q = 8380417`).

  The executable definitions come from the imported `MlDsaNttExtracted` module. These proofs check
  their semantics; source regeneration and byte-for-byte comparison are separate checks. The two
  guarded Parts bridges hold for every `AValModel` interpretation. The remaining theorems do not
  need an instance. The mask results describe values, not machine-level timing.

  1. Fixnum layer & AVal bridges. Every extracted 61-bit primitive (`sign-mask`, `eq-mask`, `select-mask`,
     `signed32`, `montgomery-reduce`, `reduce32`, `caddq`, `freeze`, `power2-round`, `decompose`, `make-hint`,
     `use-hint`, `norm-step`, `reject-combine`) is proved to return `.int` or a raw Parts struct from its `_typed`
     companion on all 61-bit fixnum inputs without tripping any guard.
  2. Constant-time masks. `sign-mask`, `eq-mask`, `select-mask`, and `signed32` match their exact integer specs.
  3. Montgomery reduction, `reduce32`, `caddq`, `freeze`, and NTT butterflies. Exact congruence mod `8380417`,
     range bounds, and exact 61-bit arithmetic under the stated input bounds for Montgomery reduction,
     centered reduction, canonical freezing, and individual Cooley-Tukey / Gentleman-Sande butterflies
     over the extracted `montgomery-reduce`. The layered model below composes those scalar operations.
  4. FIPS 204 `Power2Round`. Exact decomposition `r = r1 * 2^13 + r0` with `-2^12 < r0 <= 2^12` for `0 <= r < q`.
  5. FIPS 204 `Decompose`. Exact multiply-shift quotient and decomposition for BOTH `gamma2 = (q-1)/88 = 95232`
     (ML-DSA-44) and `gamma2 = (q-1)/32 = 261888` (ML-DSA-65/87), including the wrap-around boundary
     `r - r0 = q - 1 -> r1 = 0, r0 = r0 - 1`.
  6. FIPS 204 `MakeHint` / `UseHint`. Exact bit characterization and `UseHint(MakeHint(z, r), r) = HighBits(r + z)`
     round-trip theorem for both parameter sets.
  7. Infinity-norm step & combined 4-bound `reject-combine`. Exact branch-free mask semantics for `|x| >= b` and
     the four-condition signing rejection predicate.
  8. Layered round trip. A coefficient model follows the portable `i64-vec-ntt` schedule for modes 0 and 1.
     Its inputs and outputs are polynomials represented by coefficient functions. The proof covers the bounded
     arithmetic for all 256 lanes. The builtin implementation, including vector mutation, offset and count
     handling, SIMD paths, and machine-code timing, is outside its scope.
-/

import MlDsaNttExtracted

namespace MlDsaNttExtractedProof

open AlienPrelude
open MlDsaNttExtracted

abbrev Q : Int := 8380417
abbrev FX_HALF : Int := 1152921504606846976
abbrev FX_MOD : Int := 2305843009213693952

/-! ## Section 1: 61-bit fixnum layer -/

theorem wrap_eq (n : Int) : aFxWrap n = (n + FX_HALF) % FX_MOD - FX_HALF := by
  show (if n % 2305843009213693952 ≥ 1152921504606846976
        then n % 2305843009213693952 - 2305843009213693952
        else n % 2305843009213693952) =
       (n + 1152921504606846976) % 2305843009213693952 - 1152921504606846976
  split <;> omega

theorem fix_iff (x : Int) : aIsFix x = true ↔ -FX_HALF ≤ x ∧ x < FX_HALF := by
  simp only [aIsFix, aFxHalf, FX_HALF, decide_eq_true_eq]

theorem in61_iff (x : Int) : aIn61 (AVal.int x) = true ↔ -FX_HALF ≤ x ∧ x < FX_HALF := by
  simp only [aIn61, FX_HALF, decide_eq_true_eq]; omega

theorem in64_of_fix (x : Int) (hx : -FX_HALF ≤ x ∧ x < FX_HALF) : aIn64 (AVal.int x) = true := by
  simp only [aIn64, decide_eq_true_eq]; simp only [FX_HALF] at hx; omega

theorem wrap_range (x : Int) : -FX_HALF ≤ aFxWrap x ∧ aFxWrap x < FX_HALF := by
  rw [wrap_eq]; simp only [FX_HALF, FX_MOD]; omega

theorem fix_wrap (x : Int) : aIsFix (aFxWrap x) = true :=
  (fix_iff _).mpr (wrap_range x)

theorem in61_wrap (x : Int) : aIn61 (AVal.int (aFxWrap x)) = true :=
  (in61_iff _).mpr (wrap_range x)

theorem wrap_id (x : Int) (hx : -FX_HALF ≤ x ∧ x < FX_HALF) : aFxWrap x = x := by
  rw [wrap_eq]; simp only [FX_HALF, FX_MOD] at *; omega

theorem wrap_emod (x : Int) : aFxWrap (x % FX_MOD) = aFxWrap x := by
  rw [wrap_eq, wrap_eq]; simp only [FX_HALF, FX_MOD]; omega

private theorem fxAdd_range (a b : Int) : -FX_HALF ≤ aFxAddInt a b ∧ aFxAddInt a b < FX_HALF := wrap_range _
private theorem fxSub_range (a b : Int) : -FX_HALF ≤ aFxSubInt a b ∧ aFxSubInt a b < FX_HALF := wrap_range _
private theorem fxMul_range (a b : Int) : -FX_HALF ≤ aFxMulInt a b ∧ aFxMulInt a b < FX_HALF := wrap_range _
private theorem fxAnd_range (a b : Int) : -FX_HALF ≤ aFxAndInt a b ∧ aFxAndInt a b < FX_HALF := wrap_range _
private theorem fxOr_range  (a b : Int) : -FX_HALF ≤ aFxOrInt a b  ∧ aFxOrInt a b  < FX_HALF := wrap_range _
private theorem fxXor_range (a b : Int) : -FX_HALF ≤ aFxXorInt a b ∧ aFxXorInt a b < FX_HALF := wrap_range _
private theorem fxShl_range (a b : Int) : -FX_HALF ≤ aFxShlInt a b ∧ aFxShlInt a b < FX_HALF := wrap_range _
private theorem fxShr_range (a b : Int) : -FX_HALF ≤ aFxShrInt a b ∧ aFxShrInt a b < FX_HALF := wrap_range _

theorem fxAdd_exact (a b : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) (hb : -FX_HALF ≤ b ∧ b < FX_HALF)
    (hs : -FX_HALF ≤ a + b ∧ a + b < FX_HALF) : aFxAddInt a b = a + b := by
  simp only [aFxAddInt, wrap_id a ha, wrap_id b hb, wrap_id (a + b) hs]

theorem fxSub_exact (a b : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) (hb : -FX_HALF ≤ b ∧ b < FX_HALF)
    (hd : -FX_HALF ≤ a - b ∧ a - b < FX_HALF) : aFxSubInt a b = a - b := by
  simp only [aFxSubInt, wrap_id a ha, wrap_id b hb, wrap_id (a - b) hd]

theorem fxMul_exact (a b : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) (hb : -FX_HALF ≤ b ∧ b < FX_HALF)
    (hp : -FX_HALF ≤ a * b ∧ a * b < FX_HALF) : aFxMulInt a b = a * b := by
  simp only [aFxMulInt, wrap_id a ha, wrap_id b hb, wrap_id (a * b) hp]

private theorem ediv_pow2_fix (a : Int) (k : Nat) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) :
    -FX_HALF ≤ a / (2 : Int) ^ k ∧ a / (2 : Int) ^ k < FX_HALF := by
  have hp : (0 : Int) < (2 : Int) ^ k := Int.pow_pos (by decide)
  have hm : (0 : Int) ≤ FX_HALF * ((2 : Int) ^ k - 1) := Int.mul_nonneg (by decide) (by omega)
  constructor
  · apply Int.le_ediv_of_mul_le hp
    have : -FX_HALF * (2 : Int) ^ k = -FX_HALF - FX_HALF * ((2 : Int) ^ k - 1) := by
      rw [Int.mul_sub, Int.neg_mul, Int.mul_one]; omega
    omega
  · apply Int.ediv_lt_of_lt_mul hp
    have : FX_HALF * (2 : Int) ^ k = FX_HALF + FX_HALF * ((2 : Int) ^ k - 1) := by
      rw [Int.mul_sub, Int.mul_one]; omega
    omega

theorem fxShr_exact (a n : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) (hn : 0 ≤ n ∧ n < 64) :
    aFxShrInt a n = a / (2 : Int) ^ n.toNat := by
  change aFxWrap (Int.fdiv (aFxWrap a) ((2 : Int) ^ (aFxWrap n % 64).toNat)) = _
  rw [wrap_id n (by simp only [FX_HALF]; omega), Int.emod_eq_of_lt hn.1 hn.2, wrap_id a ha,
      Int.fdiv_eq_ediv_of_nonneg _ (Int.le_of_lt (Int.pow_pos (by decide)))]
  exact wrap_id _ (ediv_pow2_fix a n.toNat ha)

theorem fxShl_exact (a n : Int) (hn : 0 ≤ n ∧ n < 64)
    (hp : -FX_HALF ≤ a * (2 : Int) ^ n.toNat ∧ a * (2 : Int) ^ n.toNat < FX_HALF) :
    aFxShlInt a n = a * (2 : Int) ^ n.toNat := by
  change aFxWrap (Int.ofNat ((a % FX_MOD).toNat <<< (aFxWrap n % 64).toNat)) = _
  rw [wrap_id n (by simp only [FX_HALF]; omega), Int.emod_eq_of_lt hn.1 hn.2, Nat.shiftLeft_eq]
  have h0 : 0 ≤ a % FX_MOD := Int.emod_nonneg _ (by decide)
  rw [Int.ofNat_eq_natCast, Int.natCast_mul, Int.toNat_of_nonneg h0, Int.natCast_pow, wrap_eq]
  change (a % FX_MOD * (2 : Int) ^ n.toNat + FX_HALF) % FX_MOD - FX_HALF = a * (2 : Int) ^ n.toNat
  have hcong : ((a % FX_MOD) * (2 : Int) ^ n.toNat) % FX_MOD = (a * (2 : Int) ^ n.toNat) % FX_MOD := by
    rw [Int.mul_emod, Int.emod_emod, ← Int.mul_emod]
  have hwrap : aFxWrap (a * (2 : Int) ^ n.toNat) = a * (2 : Int) ^ n.toNat := wrap_id _ hp
  rw [wrap_eq] at hwrap
  have h1 : ((a % FX_MOD) * (2 : Int) ^ n.toNat + FX_HALF) % FX_MOD =
      (a * (2 : Int) ^ n.toNat + FX_HALF) % FX_MOD := by
    rw [Int.add_emod, hcong, ← Int.add_emod]
  rw [h1]; exact hwrap

theorem fxAnd_zero (b : Int) : aFxAndInt 0 b = 0 := by
  change aFxWrap (Int.ofNat ((0 % FX_MOD).toNat &&& (b % FX_MOD).toNat)) = 0
  have h0 : (0 % FX_MOD).toNat = 0 := by decide
  rw [h0, Nat.zero_and]; decide

theorem fxAnd_neg1 (b : Int) (hb : -FX_HALF ≤ b ∧ b < FX_HALF) : aFxAndInt (-1) b = b := by
  change aFxWrap (Int.ofNat (((-1 : Int) % FX_MOD).toNat &&& (b % FX_MOD).toNat)) = b
  have hneg : ((-1 : Int) % FX_MOD).toNat = 2 ^ 61 - 1 := by decide
  rw [hneg]
  have h0 : 0 ≤ b % FX_MOD := Int.emod_nonneg _ (by decide)
  have hlt_i : b % FX_MOD < FX_MOD := Int.emod_lt_of_pos _ (by decide)
  have hlt : (b % FX_MOD).toNat < 2 ^ 61 := by simp only [FX_MOD] at h0 hlt_i ⊢; omega
  rw [Nat.and_comm, Nat.and_two_pow_sub_one_eq_mod, Nat.mod_eq_of_lt hlt,
      Int.ofNat_eq_natCast, Int.toNat_of_nonneg h0, wrap_emod, wrap_id b hb]

theorem fxXor_neg1_zero : aFxXorInt (-1) 0 = -1 := by decide
theorem fxXor_neg1_neg1 : aFxXorInt (-1) (-1) = 0 := by decide
theorem fxAnd_one_zero : aFxAndInt 1 0 = 0 := by decide
theorem fxAnd_one_neg1 : aFxAndInt 1 (-1) = 1 := by decide

theorem fxOr_mask (a b : Int) (ha : a = 0 ∨ a = -1) (hb : b = 0 ∨ b = -1) :
    aFxOrInt a b = if a = -1 ∨ b = -1 then -1 else 0 := by
  rcases ha with rfl | rfl <;> rcases hb with rfl | rfl <;> decide

/-! ## Section 2: Constant-time mask primitives & signed32 -/

theorem sign_mask_typed_spec (x : Int) (hx : -FX_HALF ≤ x ∧ x < FX_HALF) :
    sign_mask_typed x = if x < 0 then -1 else 0 := by
  simp only [sign_mask_typed]
  rw [fxShr_exact x 60 hx (by omega)]
  have hp : (2 : Int) ^ (60 : Int).toNat = FX_HALF := by decide
  rw [hp]; simp only [FX_HALF] at hx ⊢
  split <;> omega

private theorem sign_mask_fix_range (x : Int) :
    -FX_HALF ≤ sign_mask_typed x ∧ sign_mask_typed x < FX_HALF := fxShr_range _ _

theorem sign_mask_typed_range (x : Int) (hx : -FX_HALF ≤ x ∧ x < FX_HALF) :
    sign_mask_typed x = 0 ∨ sign_mask_typed x = -1 := by
  rw [sign_mask_typed_spec x hx]; split <;> simp

private theorem nat_eq_of_xor_eq_zero (u v : Nat) (h : u ^^^ v = 0) : u = v := by
  apply Nat.eq_of_testBit_eq
  intro i
  have hb : (u ^^^ v).testBit i = false := by rw [h]; simp
  rw [Nat.testBit_xor] at hb
  cases hu : u.testBit i <;> cases hv : v.testBit i <;> simp_all

private theorem xor_eq_zero_iff (a b : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF)
    (hb : -FX_HALF ≤ b ∧ b < FX_HALF) : aFxXorInt a b = 0 ↔ a = b := by
  constructor
  · intro h
    change aFxWrap (Int.ofNat ((a % FX_MOD).toNat ^^^ (b % FX_MOD).toNat)) = 0 at h
    have h0a : 0 ≤ a % FX_MOD := Int.emod_nonneg a (by decide)
    have h0b : 0 ≤ b % FX_MOD := Int.emod_nonneg b (by decide)
    have hma : a % FX_MOD < FX_MOD := Int.emod_lt_of_pos a (by decide)
    have hmb : b % FX_MOD < FX_MOD := Int.emod_lt_of_pos b (by decide)
    have hua : (a % FX_MOD).toNat < 2 ^ 61 := by simp only [FX_MOD] at h0a hma ⊢; omega
    have hub : (b % FX_MOD).toNat < 2 ^ 61 := by simp only [FX_MOD] at h0b hmb ⊢; omega
    have hlt : (a % FX_MOD).toNat ^^^ (b % FX_MOD).toNat < 2 ^ 61 := Nat.xor_lt_two_pow hua hub
    rw [Int.ofNat_eq_natCast, wrap_eq] at h
    have hxor0 : (a % FX_MOD).toNat ^^^ (b % FX_MOD).toNat = 0 := by
      simp only [FX_HALF, FX_MOD] at h hlt ⊢
      omega
    have hueq : (a % FX_MOD).toNat = (b % FX_MOD).toNat := nat_eq_of_xor_eq_zero _ _ hxor0
    have hmeq : a % FX_MOD = b % FX_MOD := by omega
    simp only [FX_HALF, FX_MOD] at ha hb hmeq; omega
  · intro h; subst h
    change aFxWrap (Int.ofNat ((a % FX_MOD).toNat ^^^ (a % FX_MOD).toNat)) = 0
    rw [Nat.xor_self]; decide

private theorem or_neg_sign (x : Int) (hx : -FX_HALF ≤ x ∧ x < FX_HALF) :
    sign_mask_typed (aFxOrInt x (aFxSubInt 0 x)) = if x = 0 then 0 else -1 := by
  by_cases hx0 : x = 0
  · subst hx0; decide
  · simp only [hx0, ite_false]
    rw [sign_mask_typed_spec _ (fxOr_range _ _)]
    have hneg : aFxOrInt x (aFxSubInt 0 x) < 0 := by
      have hsub : aFxSubInt 0 x = aFxWrap (-x) := by
        simp only [aFxSubInt, wrap_id 0 (by simp only [FX_HALF]; omega), wrap_id x hx, Int.zero_sub]
      rw [hsub]
      change aFxWrap (Int.ofNat ((x % FX_MOD).toNat ||| (aFxWrap (-x) % FX_MOD).toNat)) < 0
      have h0x : 0 ≤ x % FX_MOD := Int.emod_nonneg x (by decide)
      have hmx : x % FX_MOD < FX_MOD := Int.emod_lt_of_pos x (by decide)
      have h0nx : 0 ≤ aFxWrap (-x) % FX_MOD := Int.emod_nonneg _ (by decide)
      have hmnx : aFxWrap (-x) % FX_MOD < FX_MOD := Int.emod_lt_of_pos _ (by decide)
      have hu1_lt : (x % FX_MOD).toNat < 2 ^ 61 := by simp only [FX_MOD] at h0x hmx ⊢; omega
      have hu2_lt : (aFxWrap (-x) % FX_MOD).toNat < 2 ^ 61 := by simp only [FX_MOD] at h0nx hmnx ⊢; omega
      have hor_lt : (x % FX_MOD).toNat ||| (aFxWrap (-x) % FX_MOD).toNat < 2 ^ 61 :=
        Nat.or_lt_two_pow hu1_lt hu2_lt
      have hbit60 : ((x % FX_MOD).toNat ||| (aFxWrap (-x) % FX_MOD).toNat).testBit 60 = true := by
        rw [Nat.testBit_or]
        by_cases hxpos : 0 < x
        · have hwn : aFxWrap (-x) = -x := wrap_id (-x) (by simp only [FX_HALF] at *; omega)
          rw [hwn]
          have hu2_ge : 2 ^ 60 ≤ ((-x) % FX_MOD).toNat := by
            simp only [FX_HALF, FX_MOD] at hx ⊢; omega
          have hb2 : ((-x) % FX_MOD).toNat.testBit 60 = true := by
            rw [Nat.testBit_eq_decide_div_mod_eq]; simp only [decide_eq_true_eq]
            have : ((-x) % FX_MOD).toNat < 2 ^ 61 := by rw [← hwn]; exact hu2_lt
            omega
          simp [hb2]
        · have hu1_ge : 2 ^ 60 ≤ (x % FX_MOD).toNat := by
            simp only [FX_HALF, FX_MOD] at hx ⊢; omega
          have hb1 : (x % FX_MOD).toNat.testBit 60 = true := by
            rw [Nat.testBit_eq_decide_div_mod_eq]; simp only [decide_eq_true_eq]; omega
          simp [hb1]
      have hor_ge : 2 ^ 60 ≤ (x % FX_MOD).toNat ||| (aFxWrap (-x) % FX_MOD).toNat := by
        rw [Nat.testBit_eq_decide_div_mod_eq] at hbit60
        simp only [decide_eq_true_eq] at hbit60; omega
      rw [Int.ofNat_eq_natCast, wrap_eq]; simp only [FX_HALF, FX_MOD] at hor_lt hor_ge ⊢; omega
    exact ite_eq_left hneg

theorem eq_mask_typed_spec (a b : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF)
    (hb : -FX_HALF ≤ b ∧ b < FX_HALF) :
    eq_mask_typed a b = if a = b then -1 else 0 := by
  simp only [eq_mask_typed]
  rw [or_neg_sign _ (fxXor_range a b)]
  by_cases hab : a = b
  · have h0 : aFxXorInt a b = 0 := (xor_eq_zero_iff a b ha hb).mpr hab
    rw [h0]; simp only [hab, ite_true, fxXor_neg1_zero]
  · have hne : aFxXorInt a b ≠ 0 := fun h0 => hab ((xor_eq_zero_iff a b ha hb).mp h0)
    simp only [hab, hne, ite_false, fxXor_neg1_neg1]

private theorem eq_mask_fix_range (a b : Int) :
    -FX_HALF ≤ eq_mask_typed a b ∧ eq_mask_typed a b < FX_HALF := fxXor_range _ _

theorem select_mask_typed_zero (a b : Int) (hb : -FX_HALF ≤ b ∧ b < FX_HALF) :
    select_mask_typed 0 a b = b := by
  simp only [select_mask_typed, fxAnd_zero]
  change aFxWrap (Int.ofNat ((b % FX_MOD).toNat ^^^ (0 % FX_MOD).toNat)) = b
  have h0 : (0 % FX_MOD).toNat = 0 := by decide
  rw [h0, Nat.xor_zero]
  have hnn := Int.emod_nonneg b (by decide : FX_MOD ≠ 0)
  rw [Int.ofNat_eq_natCast, Int.toNat_of_nonneg hnn, wrap_emod, wrap_id b hb]

private theorem wrap_mod (x : Int) : aFxWrap x % FX_MOD = x % FX_MOD := by
  rw [wrap_eq]; simp only [FX_HALF, FX_MOD]; omega

theorem select_mask_typed_neg1 (a b : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) :
    select_mask_typed (-1) a b = a := by
  simp only [select_mask_typed]
  rw [fxAnd_neg1 _ (fxXor_range a b)]
  change aFxWrap (Int.ofNat ((b % FX_MOD).toNat ^^^
    (aFxWrap (Int.ofNat ((a % FX_MOD).toNat ^^^ (b % FX_MOD).toNat)) % FX_MOD).toNat)) = a
  have h0a := Int.emod_nonneg a (by decide : FX_MOD ≠ 0)
  have hlt (x : Int) : (x % FX_MOD).toNat < 2 ^ 61 := by
    have h := Int.emod_lt_of_pos x (by decide : 0 < FX_MOD)
    simp only [FX_MOD] at h ⊢; omega
  have mod_nat (u : Nat) (hu : u < 2 ^ 61) : (Int.ofNat u % FX_MOD).toNat = u := by
    rw [Int.ofNat_eq_natCast, Int.emod_eq_of_lt (by omega) (by simp only [FX_MOD]; omega)]; rfl
  have hmod : (aFxWrap (Int.ofNat ((a % FX_MOD).toNat ^^^ (b % FX_MOD).toNat)) % FX_MOD).toNat =
      (a % FX_MOD).toNat ^^^ (b % FX_MOD).toNat := by
    rw [wrap_mod, mod_nat _ (Nat.xor_lt_two_pow (hlt a) (hlt b))]
  rw [hmod, Nat.xor_comm (a % FX_MOD).toNat (b % FX_MOD).toNat, ← Nat.xor_assoc, Nat.xor_self, Nat.zero_xor]
  rw [Int.ofNat_eq_natCast, Int.toNat_of_nonneg h0a, wrap_emod, wrap_id a ha]

private theorem xor_two_pow_31 (u : Nat) (hu : u < 2 ^ 32) :
    u ^^^ 2 ^ 31 = if u < 2 ^ 31 then u + 2 ^ 31 else u - 2 ^ 31 := by
  apply Nat.eq_of_testBit_eq
  intro i
  rw [Nat.testBit_xor]
  split
  · rename_i hlt31
    by_cases hi : i = 31
    · subst hi
      have hb1 : u.testBit 31 = false := Nat.testBit_lt_two_pow hlt31
      have hb2 : (2 ^ 31 : Nat).testBit 31 = true := by decide
      have hb3 : (u + 2 ^ 31).testBit 31 = true := by
        rw [Nat.testBit_eq_decide_div_mod_eq]; simp only [decide_eq_true_eq]; omega
      simp [hb1, hb2, hb3]
    · have hb2 : (2 ^ 31 : Nat).testBit i = false := by
        rw [Nat.testBit_two_pow]; simp [Ne.symm hi]
      rw [hb2, Bool.xor_false]
      by_cases hlt_i : i < 31
      · rw [Nat.testBit_eq_decide_div_mod_eq, Nat.testBit_eq_decide_div_mod_eq]
        have h2i : 0 < 2 ^ i := Nat.two_pow_pos i
        have hpow : 2 ^ i ∣ 2 ^ 31 := Nat.pow_dvd_pow 2 (by omega)
        obtain ⟨k, hk⟩ := hpow
        have hk_even : 2 ∣ k := by
          have : 2 ^ (i + 1) ∣ 2 ^ 31 := Nat.pow_dvd_pow 2 (by omega)
          obtain ⟨m, hm⟩ := this
          have h1 : 2 ^ i * k = 2 ^ i * (2 * m) := by
            rw [← hk, hm, Nat.pow_succ, Nat.mul_assoc, Nat.mul_comm 2 m]
          exact ⟨m, Nat.eq_of_mul_eq_mul_left h2i h1⟩
        rw [hk, Nat.add_mul_div_left _ _ h2i]
        obtain ⟨m, rfl⟩ := hk_even
        simp [Nat.add_mul_mod_self_left]
      · have hi_gt : 32 ≤ i := by omega
        have hb1 : u.testBit i = false :=
          Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hlt31 (Nat.pow_le_pow_right (by decide) (by omega)))
        have hb3 : (u + 2 ^ 31).testBit i = false :=
          Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le (by omega) (Nat.pow_le_pow_right (by decide) hi_gt))
        rw [hb1, hb3]
  · rename_i hge31
    by_cases hi : i = 31
    · subst hi
      have hb1 : u.testBit 31 = true := by
        rw [Nat.testBit_eq_decide_div_mod_eq]; simp only [decide_eq_true_eq]; omega
      have hb2 : (2 ^ 31 : Nat).testBit 31 = true := by decide
      have hb3 : (u - 2 ^ 31).testBit 31 = false := Nat.testBit_lt_two_pow (by omega)
      simp [hb1, hb2, hb3]
    · have hb2 : (2 ^ 31 : Nat).testBit i = false := by
        rw [Nat.testBit_two_pow]; simp [Ne.symm hi]
      rw [hb2, Bool.xor_false]
      by_cases hlt_i : i < 31
      · rw [Nat.testBit_eq_decide_div_mod_eq, Nat.testBit_eq_decide_div_mod_eq]
        have h2i : 0 < 2 ^ i := Nat.two_pow_pos i
        have hpow : 2 ^ i ∣ 2 ^ 31 := Nat.pow_dvd_pow 2 (by omega)
        obtain ⟨k, hk⟩ := hpow
        have hk_even : 2 ∣ k := by
          have : 2 ^ (i + 1) ∣ 2 ^ 31 := Nat.pow_dvd_pow 2 (by omega)
          obtain ⟨m, hm⟩ := this
          have h1 : 2 ^ i * k = 2 ^ i * (2 * m) := by
            rw [← hk, hm, Nat.pow_succ, Nat.mul_assoc, Nat.mul_comm 2 m]
          exact ⟨m, Nat.eq_of_mul_eq_mul_left h2i h1⟩
        have hdecomp : u = (u - 2 ^ 31) + 2 ^ i * k := by omega
        have hdiv : u / 2 ^ i = ((u - 2 ^ 31) + 2 ^ i * k) / 2 ^ i := congrArg (· / 2 ^ i) hdecomp
        rw [hdiv, Nat.add_mul_div_left _ _ h2i]
        obtain ⟨m, rfl⟩ := hk_even
        simp [Nat.add_mul_mod_self_left]
      · have hi_gt : 32 ≤ i := by omega
        have hb1 : u.testBit i = false :=
          Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hu (Nat.pow_le_pow_right (by decide) hi_gt))
        have hb3 : (u - 2 ^ 31).testBit i = false :=
          Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le (by omega) (Nat.pow_le_pow_right (by decide) hi_gt))
        rw [hb1, hb3]

theorem signed32_typed_spec (x : Int) :
    signed32_typed x = (x + 2147483648) % 4294967296 - 2147483648 := by
  simp only [signed32_typed]
  have hand : aFxAndInt x 4294967295 = x % 4294967296 := by
    change aFxWrap (Int.ofNat ((x % FX_MOD).toNat &&& ((4294967295 : Int) % FX_MOD).toNat)) = x % 4294967296
    have hm : ((4294967295 : Int) % FX_MOD).toNat = 2 ^ 32 - 1 := by decide
    rw [hm, Nat.and_two_pow_sub_one_eq_mod, Int.ofNat_eq_natCast]
    have hlt : (x % FX_MOD).toNat % 2 ^ 32 < 2 ^ 32 := Nat.mod_lt _ (by decide)
    rw [wrap_id _ (by simp only [FX_HALF]; omega)]
    have hnn := Int.emod_nonneg x (by decide : FX_MOD ≠ 0)
    have hnat : (((x % FX_MOD).toNat % 2 ^ 32 : Nat) : Int) = (x % FX_MOD) % 4294967296 := by
      have : ((x % FX_MOD).toNat : Int) = x % FX_MOD := Int.toNat_of_nonneg hnn
      omega
    rw [hnat]
    simp only [FX_MOD]; omega
  rw [hand]
  let r := x % 4294967296
  have hr : 0 ≤ r ∧ r < 4294967296 := ⟨Int.emod_nonneg _ (by decide), Int.emod_lt_of_pos _ (by decide)⟩
  have hxor : aFxXorInt r 2147483648 = if r < 2147483648 then r + 2147483648 else r - 2147483648 := by
    change aFxWrap (Int.ofNat ((r % FX_MOD).toNat ^^^ ((2147483648 : Int) % FX_MOD).toNat)) = _
    have h1 : (r % FX_MOD).toNat = r.toNat := by
      rw [Int.emod_eq_of_lt hr.1 (by simp only [FX_MOD]; omega)]
    have h2 : ((2147483648 : Int) % FX_MOD).toNat = 2 ^ 31 := by decide
    rw [h1, h2, xor_two_pow_31 r.toNat (by omega)]
    split
    · rw [Int.ofNat_eq_natCast, wrap_id _ (by simp only [FX_HALF]; omega)]; omega
    · rw [Int.ofNat_eq_natCast, wrap_id _ (by simp only [FX_HALF]; omega)]; omega
  change aFxSubInt (aFxXorInt r 2147483648) 2147483648 = _
  rw [hxor]
  split
  · rw [fxSub_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)]; omega
  · rw [fxSub_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)]; omega

theorem signed32_typed_range (x : Int) :
    -2147483648 ≤ signed32_typed x ∧ signed32_typed x < 2147483648 := by
  rw [signed32_typed_spec]; omega

theorem signed32_typed_mod (x : Int) :
    signed32_typed x % 4294967296 = x % 4294967296 := by
  rw [signed32_typed_spec]; omega

/-! ## Section 3: Montgomery reduction, reduce32, caddq, freeze, and NTT butterflies -/

theorem montgomery_reduce_typed_no_overflow (a : Int)
    (ha : -17996808470921216 < a ∧ a < 17996808470921216) :
    let t0 := signed32_typed (aFxMulInt (signed32_typed a) 58728449);
    -FX_HALF ≤ signed32_typed a * 58728449 ∧ signed32_typed a * 58728449 < FX_HALF ∧
    -FX_HALF ≤ t0 * Q ∧ t0 * Q < FX_HALF ∧
    -FX_HALF ≤ a - t0 * Q ∧ a - t0 * Q < FX_HALF := by
  have h1 := signed32_typed_range a
  have h2 := signed32_typed_range (aFxMulInt (signed32_typed a) 58728449)
  simp only [FX_HALF, Q]; omega

theorem montgomery_reduce_typed_exact (a : Int)
    (ha : -17996808470921216 < a ∧ a < 17996808470921216) :
    montgomery_reduce_typed a * 4294967296 = a - signed32_typed (signed32_typed a * 58728449) * Q ∧
    (montgomery_reduce_typed a * 4294967296) % Q = a % Q := by
  have h1 := signed32_typed_range a
  have hmul : aFxMulInt (signed32_typed a) 58728449 = signed32_typed a * 58728449 :=
    fxMul_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)
  let t0 := signed32_typed (signed32_typed a * 58728449)
  have ht0 : -2147483648 ≤ t0 ∧ t0 < 2147483648 := signed32_typed_range _
  have hqmul : aFxMulInt t0 8380417 = t0 * Q :=
    fxMul_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)
  have hsub : aFxSubInt a (t0 * Q) = a - t0 * Q :=
    fxSub_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q]; omega) (by simp only [FX_HALF, Q]; omega)
  have hshr : aFxShrInt (a - t0 * Q) 32 = (a - t0 * Q) / 4294967296 := by
    rw [fxShr_exact _ 32 (by simp only [FX_HALF, Q]; omega) (by omega)]; rfl
  have hmr : montgomery_reduce_typed a = (a - t0 * Q) / 4294967296 := by
    unfold montgomery_reduce_typed
    rw [hmul]
    change aFxShrInt (aFxSubInt a (aFxMulInt t0 8380417)) 32 = _
    rw [hqmul, hsub, hshr]
  have ht0_mod : t0 % 4294967296 = (a * 58728449) % 4294967296 := by
    show signed32_typed (signed32_typed a * 58728449) % 4294967296 = _
    rw [signed32_typed_mod, Int.mul_emod, signed32_typed_mod, ← Int.mul_emod]
  have hdiv : (a - t0 * Q) % 4294967296 = 0 := by
    have hq : (t0 * Q) % 4294967296 = a % 4294967296 := by
      rw [Int.mul_emod, ht0_mod, ← Int.mul_emod, Int.mul_assoc, Int.mul_emod a]
      have hinv : (58728449 * Q : Int) % 4294967296 = 1 := by decide
      rw [hinv, Int.mul_one, Int.emod_emod]
    rw [Int.sub_emod, hq, Int.sub_self, Int.zero_emod]
  have heq : montgomery_reduce_typed a * 4294967296 = a - t0 * Q := by
    rw [hmr]; exact Int.ediv_mul_cancel_of_emod_eq_zero hdiv
  refine ⟨heq, ?_⟩
  rw [heq, Int.sub_emod, Int.mul_emod_left, Int.sub_zero, Int.emod_emod]

theorem montgomery_reduce_typed_range (a : Int)
    (ha : -17996808470921216 < a ∧ a < 17996808470921216) :
    -Q < montgomery_reduce_typed a ∧ montgomery_reduce_typed a < Q := by
  have heq := (montgomery_reduce_typed_exact a ha).1
  have ht0 := signed32_typed_range (signed32_typed a * 58728449)
  simp only [Q] at *; omega

theorem reduce32_typed_spec (a : Int) (ha : -2143289344 ≤ a ∧ a ≤ 2143289344) :
    reduce32_typed a % Q = a % Q ∧ -6291200 ≤ reduce32_typed a ∧ reduce32_typed a ≤ 6291200 := by
  unfold reduce32_typed
  have h1 : aFxAddInt a 4194304 = a + 4194304 :=
    fxAdd_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)
  rw [h1]
  have h2 : aFxShrInt (a + 4194304) 23 = (a + 4194304) / 8388608 := by
    rw [fxShr_exact _ 23 (by simp only [FX_HALF]; omega) (by omega)]; rfl
  rw [h2]
  let t := (a + 4194304) / 8388608
  have ht : -256 ≤ t ∧ t ≤ 256 := by omega
  have h3 : aFxMulInt t 8380417 = t * Q :=
    fxMul_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)
  change aFxSubInt a (aFxMulInt t 8380417) % Q = a % Q ∧ _
  rw [h3]
  have h4 : aFxSubInt a (t * Q) = a - t * Q :=
    fxSub_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q]; omega) (by simp only [FX_HALF, Q]; omega)
  rw [h4]
  refine ⟨by rw [Int.sub_emod, Int.mul_emod_left, Int.sub_zero, Int.emod_emod], ?_, ?_⟩ <;>
    (simp only [Q]; omega)

theorem caddq_typed_spec (a : Int) (ha : -Q ≤ a ∧ a < Q) :
    caddq_typed a % Q = a % Q ∧ 0 ≤ caddq_typed a ∧ caddq_typed a < Q := by
  unfold caddq_typed
  have ha_fix : -FX_HALF ≤ a ∧ a < FX_HALF := by simp only [FX_HALF, Q] at *; omega
  rw [sign_mask_typed_spec a ha_fix]
  split
  · rw [fxAnd_neg1 8380417 (by simp only [FX_HALF]; omega)]
    rw [fxAdd_exact _ _ ha_fix (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega)]
    refine ⟨?_, by simp only [Q] at *; omega, by simp only [Q] at *; omega⟩
    show (a + Q) % Q = a % Q
    rw [Int.add_emod, Int.emod_self, Int.add_zero, Int.emod_emod]
  · rw [fxAnd_zero]
    rw [fxAdd_exact _ _ ha_fix (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega), Int.add_zero]
    exact ⟨rfl, by omega, by omega⟩

theorem freeze_typed_spec (a : Int) (ha : -2143289344 ≤ a ∧ a ≤ 2143289344) :
    freeze_typed a = a % Q ∧ 0 ≤ freeze_typed a ∧ freeze_typed a < Q := by
  unfold freeze_typed
  have hr := reduce32_typed_spec a ha
  have hc := caddq_typed_spec (reduce32_typed a) (by simp only [Q] at *; omega)
  have hcong : caddq_typed (reduce32_typed a) % Q = a % Q := by rw [hc.1, hr.1]
  have heq : caddq_typed (reduce32_typed a) = a % Q := by
    rw [← Int.emod_eq_of_lt hc.2.1 hc.2.2, hcong]
  exact ⟨heq, hc.2.1, hc.2.2⟩

/-- Hand-written Cooley-Tukey butterfly high output composed over the extracted `montgomery_reduce_typed` (the live NTT is the `i64-vec-ntt` builtin). -/
def ct_butterfly_hi (a b zeta : Int) : Int :=
  aFxAddInt a (montgomery_reduce_typed (aFxMulInt zeta b))

/-- Hand-written Cooley-Tukey butterfly low output composed over the extracted `montgomery_reduce_typed`. -/
def ct_butterfly_lo (a b zeta : Int) : Int :=
  aFxSubInt a (montgomery_reduce_typed (aFxMulInt zeta b))

/-- Hand-written Gentleman-Sande butterfly high output over extracted fixnum addition (the live INTT is the `i64-vec-ntt` builtin). -/
def gs_butterfly_hi (a b : Int) : Int :=
  aFxAddInt a b

/-- Hand-written Gentleman-Sande butterfly low output composed over the extracted `montgomery_reduce_typed`. -/
def gs_butterfly_lo (a b zeta : Int) : Int :=
  montgomery_reduce_typed (aFxMulInt zeta (aFxSubInt a b))

private theorem mul_bound_symm (x y M N : Int) (hx : -M ≤ x ∧ x ≤ M) (hy : -N ≤ y ∧ y ≤ N)
    (hM : 0 ≤ M) (hN : 0 ≤ N) : -(M * N) ≤ x * y ∧ x * y ≤ M * N := by
  have hax : x.natAbs ≤ M.toNat := by omega
  have hay : y.natAbs ≤ N.toNat := by omega
  have hprod : (x * y).natAbs ≤ M.toNat * N.toNat := by
    rw [Int.natAbs_mul]; exact Nat.mul_le_mul hax hay
  have hMN : (M.toNat : Int) * (N.toNat : Int) = M * N := by
    rw [Int.toNat_of_nonneg hM, Int.toNat_of_nonneg hN]
  have hle : ((x * y).natAbs : Int) ≤ M * N := by
    rw [← hMN]; exact_mod_cast hprod
  omega

theorem ct_butterfly_cong (a b zeta : Int)
    (ha : -1000000000 ≤ a ∧ a ≤ 1000000000)
    (hb : -1000000000 ≤ b ∧ b ≤ 1000000000)
    (hz : -Q < zeta ∧ zeta < Q) :
    (ct_butterfly_hi a b zeta * 4294967296) % Q = (a * 4294967296 + zeta * b) % Q ∧
    (ct_butterfly_lo a b zeta * 4294967296) % Q = (a * 4294967296 - zeta * b) % Q := by
  have hmb := mul_bound_symm zeta b Q 1000000000 (by omega) hb (by decide) (by decide)
  have hprod : -17996808470921216 < zeta * b ∧ zeta * b < 17996808470921216 := by
    simp only [Q] at hmb; omega
  have hmul : aFxMulInt zeta b = zeta * b :=
    fxMul_exact _ _ (by simp only [FX_HALF, Q] at *; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)
  have hmr := montgomery_reduce_typed_exact (zeta * b) hprod
  have hmrr := montgomery_reduce_typed_range (zeta * b) hprod
  have hhi : ct_butterfly_hi a b zeta = a + montgomery_reduce_typed (zeta * b) := by
    unfold ct_butterfly_hi; rw [hmul]
    exact fxAdd_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega) (by simp only [FX_HALF, Q] at *; omega)
  have hlo : ct_butterfly_lo a b zeta = a - montgomery_reduce_typed (zeta * b) := by
    unfold ct_butterfly_lo; rw [hmul]
    exact fxSub_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega) (by simp only [FX_HALF, Q] at *; omega)
  constructor
  · rw [hhi, Int.add_mul, Int.add_emod, hmr.2, ← Int.add_emod]
  · rw [hlo, Int.sub_mul, Int.sub_emod, hmr.2, ← Int.sub_emod]

theorem gs_butterfly_cong (a b zeta : Int)
    (ha : -1000000000 ≤ a ∧ a ≤ 1000000000)
    (hb : -1000000000 ≤ b ∧ b ≤ 1000000000)
    (hz : -Q < zeta ∧ zeta < Q) :
    gs_butterfly_hi a b = a + b ∧
    (gs_butterfly_lo a b zeta * 4294967296) % Q = (zeta * (a - b)) % Q := by
  have hadd : gs_butterfly_hi a b = a + b :=
    fxAdd_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)
  have hsub : aFxSubInt a b = a - b :=
    fxSub_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)
  have hmb := mul_bound_symm zeta (a - b) Q 2000000000 (by omega) (by omega) (by decide) (by decide)
  have hprod : -17996808470921216 < zeta * (a - b) ∧ zeta * (a - b) < 17996808470921216 := by
    simp only [Q] at hmb; omega
  have hmul : aFxMulInt zeta (a - b) = zeta * (a - b) :=
    fxMul_exact _ _ (by simp only [FX_HALF, Q] at *; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)
  refine ⟨hadd, ?_⟩
  unfold gs_butterfly_lo; rw [hsub, hmul]
  exact (montgomery_reduce_typed_exact (zeta * (a - b)) hprod).2

/-- The wrapped outputs always fit a fixnum. Exact, non-wrapping arithmetic uses the bounds in
    `ct_butterfly_cong`; this result alone does not assert that no intermediate wrapped. -/
theorem ct_butterfly_no_overflow (a b zeta : Int) :
    -FX_HALF ≤ ct_butterfly_hi a b zeta ∧ ct_butterfly_hi a b zeta < FX_HALF ∧
    -FX_HALF ≤ ct_butterfly_lo a b zeta ∧ ct_butterfly_lo a b zeta < FX_HALF :=
  ⟨(fxAdd_range _ _).1, (fxAdd_range _ _).2, (fxSub_range _ _).1, (fxSub_range _ _).2⟩

/-! ## Section 4: FIPS 204 Power2Round -/

theorem power_high_typed_eq (r : Int) (hr : 0 ≤ r ∧ r < Q) :
    power_high_typed r = (r + 4095) / 8192 := by
  unfold power_high_typed
  have hr_fix : -FX_HALF ≤ r ∧ r < FX_HALF := by simp only [FX_HALF, Q] at *; omega
  rw [fxAdd_exact _ _ hr_fix (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega)]
  rw [fxShr_exact _ 13 (by simp only [FX_HALF, Q] at *; omega) (by omega)]
  rfl

theorem power_high_typed_range (r : Int) (hr : 0 ≤ r ∧ r < Q) :
    0 ≤ power_high_typed r ∧ power_high_typed r ≤ 1023 := by
  rw [power_high_typed_eq r hr]; simp only [Q] at hr; omega

theorem power_low_typed_eq (r : Int) (hr : 0 ≤ r ∧ r < Q) :
    power_low_typed r (power_high_typed r) = r - power_high_typed r * 8192 := by
  unfold power_low_typed
  have hh := power_high_typed_range r hr
  have hshl : aFxShlInt (power_high_typed r) 13 = power_high_typed r * 8192 := by
    have hp : (2 : Int) ^ (13 : Int).toNat = 8192 := by decide
    have hmul : -FX_HALF ≤ power_high_typed r * (2 : Int) ^ (13 : Int).toNat ∧
        power_high_typed r * (2 : Int) ^ (13 : Int).toNat < FX_HALF := by
      rw [hp]; simp only [FX_HALF]; omega
    rw [fxShl_exact _ 13 (by omega) hmul, hp]
  rw [hshl]
  exact fxSub_exact _ _ (by simp only [FX_HALF, Q] at *; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega)

theorem power2_round_typed_spec (r : Int) (hr : 0 ≤ r ∧ r < Q) :
    let p := power2_round_typed r
    r = p.hi * 8192 + p.lo ∧ -4096 < p.lo ∧ p.lo ≤ 4096 ∧ 0 ≤ p.hi ∧ p.hi ≤ 1023 := by
  dsimp only [power2_round_typed]
  have hh := power_high_typed_eq r hr
  have hl := power_low_typed_eq r hr
  rw [hl, hh]
  simp only [Q] at hr; omega

/-! ## Section 5: FIPS 204 Decompose (ML-DSA-44 and ML-DSA-65/87) -/

theorem high_modulus_typed_44 : high_modulus_typed 95232 = 44 := by decide
theorem high_modulus_typed_65 : high_modulus_typed 261888 = 16 := by decide

theorem raw_high_typed_eq_44 (r : Int) (hr : 0 ≤ r ∧ r < Q) :
    raw_high_typed r 95232 = (r + 95231) / 190464 := by
  unfold raw_high_typed
  have hr_fix : -FX_HALF ≤ r ∧ r < FX_HALF := by simp only [FX_HALF, Q] at *; omega
  have ha : aFxShlInt 95232 1 = 190464 := by decide
  have hs : aFxSubInt 95232 1 = 95231 := by decide
  have hx : aFxAddInt r 95231 = r + 95231 :=
    fxAdd_exact _ _ hr_fix (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega)
  have hif : (if _h : aFxWrap 95232 = aFxWrap 95232 then (22550 : Int) else 8200) = 22550 := by simp
  dsimp only
  rw [ha, hs, hx, hif]
  let x := r + 95231
  have hx_rng : 95231 ≤ x ∧ x < Q + 95231 := by omega
  have hxm : aFxMulInt x 22550 = x * 22550 :=
    fxMul_exact _ _ (by simp only [FX_HALF, Q] at *; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega)
  have hh : aFxShrInt (x * 22550) 32 = (x * 22550) / 4294967296 := by
    rw [fxShr_exact _ 32 (by simp only [FX_HALF, Q] at *; omega) (by omega)]; rfl
  let h := (x * 22550) / 4294967296
  have hh_rng : 0 ≤ h ∧ h ≤ 44 := by simp only [Q] at hx_rng; omega
  have h1 : aFxAddInt h 1 = h + 1 :=
    fxAdd_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)
  have h2 : aFxMulInt (h + 1) 190464 = (h + 1) * 190464 :=
    fxMul_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)
  have h3 : aFxAddInt x 1 = x + 1 :=
    fxAdd_exact _ _ (by simp only [FX_HALF, Q] at *; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega)
  have h4 : aFxSubInt ((h + 1) * 190464) (x + 1) = (h + 1) * 190464 - (x + 1) :=
    fxSub_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega) (by simp only [FX_HALF, Q] at *; omega)
  change aFxSubInt (aFxShrInt (aFxMulInt x 22550) 32)
    (sign_mask_typed (aFxSubInt (aFxMulInt (aFxAddInt (aFxShrInt (aFxMulInt x 22550) 32) 1) 190464)
      (aFxAddInt x 1))) = _
  rw [hxm, hh]
  change aFxSubInt h (sign_mask_typed (aFxSubInt (aFxMulInt (aFxAddInt h 1) 190464) (aFxAddInt x 1))) = _
  rw [h1, h2, h3, h4, sign_mask_typed_spec _ (by simp only [FX_HALF, Q] at *; omega)]
  split <;>
    (rw [fxSub_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)];
     simp only [Q] at hx_rng; omega)

theorem raw_high_typed_eq_65 (r : Int) (hr : 0 ≤ r ∧ r < Q) :
    raw_high_typed r 261888 = (r + 261887) / 523776 := by
  unfold raw_high_typed
  have hr_fix : -FX_HALF ≤ r ∧ r < FX_HALF := by simp only [FX_HALF, Q] at *; omega
  have ha : aFxShlInt 261888 1 = 523776 := by decide
  have hs : aFxSubInt 261888 1 = 261887 := by decide
  have hx : aFxAddInt r 261887 = r + 261887 :=
    fxAdd_exact _ _ hr_fix (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega)
  have hne : aFxWrap 261888 ≠ aFxWrap 95232 := by decide
  have hif : (if _h : aFxWrap 261888 = aFxWrap 95232 then (22550 : Int) else 8200) = 8200 := by
    exact dite_eq_right hne
  dsimp only
  rw [ha, hs, hx, hif]
  let x := r + 261887
  have hx_rng : 261887 ≤ x ∧ x < Q + 261887 := by omega
  have hxm : aFxMulInt x 8200 = x * 8200 :=
    fxMul_exact _ _ (by simp only [FX_HALF, Q] at *; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega)
  have hh : aFxShrInt (x * 8200) 32 = (x * 8200) / 4294967296 := by
    rw [fxShr_exact _ 32 (by simp only [FX_HALF, Q] at *; omega) (by omega)]; rfl
  let h := (x * 8200) / 4294967296
  have hh_rng : 0 ≤ h ∧ h ≤ 16 := by simp only [Q] at hx_rng; omega
  have h1 : aFxAddInt h 1 = h + 1 :=
    fxAdd_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)
  have h2 : aFxMulInt (h + 1) 523776 = (h + 1) * 523776 :=
    fxMul_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)
  have h3 : aFxAddInt x 1 = x + 1 :=
    fxAdd_exact _ _ (by simp only [FX_HALF, Q] at *; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega)
  have h4 : aFxSubInt ((h + 1) * 523776) (x + 1) = (h + 1) * 523776 - (x + 1) :=
    fxSub_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega) (by simp only [FX_HALF, Q] at *; omega)
  change aFxSubInt (aFxShrInt (aFxMulInt x 8200) 32)
    (sign_mask_typed (aFxSubInt (aFxMulInt (aFxAddInt (aFxShrInt (aFxMulInt x 8200) 32) 1) 523776)
      (aFxAddInt x 1))) = _
  rw [hxm, hh]
  change aFxSubInt h (sign_mask_typed (aFxSubInt (aFxMulInt (aFxAddInt h 1) 523776) (aFxAddInt x 1))) = _
  rw [h1, h2, h3, h4, sign_mask_typed_spec _ (by simp only [FX_HALF, Q] at *; omega)]
  split <;>
    (rw [fxSub_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)];
     simp only [Q] at hx_rng; omega)

private theorem fxAnd_right_zero (a : Int) : aFxAndInt a 0 = 0 := by
  change aFxWrap (Int.ofNat ((a % FX_MOD).toNat &&& (0 % FX_MOD).toNat)) = 0
  have h0 : (0 % FX_MOD).toNat = 0 := by decide
  rw [h0, Nat.and_zero]; decide

private theorem fxAnd_right_neg1 (a : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) :
    aFxAndInt a (-1) = a := by
  change aFxWrap (Int.ofNat ((a % FX_MOD).toNat &&& ((-1 : Int) % FX_MOD).toNat)) = a
  rw [Nat.and_comm]
  exact fxAnd_neg1 a ha

theorem high_bits_typed_spec_44 (r : Int) (hr : 0 ≤ r ∧ r < Q) :
    high_bits_typed r 95232 = if (r + 95231) / 190464 = 44 then 0 else (r + 95231) / 190464 := by
  unfold high_bits_typed
  dsimp only
  rw [raw_high_typed_eq_44 r hr, high_modulus_typed_44]
  let h := (r + 95231) / 190464
  have hh : 0 ≤ h ∧ h ≤ 44 := by simp only [Q] at hr; omega
  change aFxAndInt h (aFxXorInt (-1) (eq_mask_typed h 44)) = _
  rw [eq_mask_typed_spec h 44 (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)]
  split
  · rw [fxXor_neg1_neg1, fxAnd_right_zero]
  · rw [fxXor_neg1_zero, fxAnd_right_neg1 h (by simp only [FX_HALF]; omega)]

theorem high_bits_typed_spec_65 (r : Int) (hr : 0 ≤ r ∧ r < Q) :
    high_bits_typed r 261888 = if (r + 261887) / 523776 = 16 then 0 else (r + 261887) / 523776 := by
  unfold high_bits_typed
  dsimp only
  rw [raw_high_typed_eq_65 r hr, high_modulus_typed_65]
  let h := (r + 261887) / 523776
  have hh : 0 ≤ h ∧ h ≤ 16 := by simp only [Q] at hr; omega
  change aFxAndInt h (aFxXorInt (-1) (eq_mask_typed h 16)) = _
  rw [eq_mask_typed_spec h 16 (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)]
  split
  · rw [fxXor_neg1_neg1, fxAnd_right_zero]
  · rw [fxXor_neg1_zero, fxAnd_right_neg1 h (by simp only [FX_HALF]; omega)]

theorem low_bits_typed_spec_44 (r : Int) (hr : 0 ≤ r ∧ r < Q) :
    let h := (r + 95231) / 190464
    low_bits_typed r 95232 = r - h * 190464 + (if h = 44 then -1 else 0) := by
  unfold low_bits_typed
  dsimp only
  rw [raw_high_typed_eq_44 r hr, high_modulus_typed_44]
  let h := (r + 95231) / 190464
  have hh : 0 ≤ h ∧ h ≤ 44 := by simp only [Q] at hr; omega
  have hshl : aFxShlInt 95232 1 = 190464 := by decide
  change aFxAddInt (aFxSubInt r (aFxMulInt h (aFxShlInt 95232 1))) (eq_mask_typed h 44) = _
  rw [hshl]
  have hmul : aFxMulInt h 190464 = h * 190464 :=
    fxMul_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)
  have hsub : aFxSubInt r (h * 190464) = r - h * 190464 :=
    fxSub_exact _ _ (by simp only [FX_HALF, Q] at *; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega)
  rw [hmul, hsub, eq_mask_typed_spec h 44 (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)]
  split <;>
    exact fxAdd_exact _ _ (by simp only [FX_HALF, Q] at *; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega)

theorem low_bits_typed_spec_65 (r : Int) (hr : 0 ≤ r ∧ r < Q) :
    let h := (r + 261887) / 523776
    low_bits_typed r 261888 = r - h * 523776 + (if h = 16 then -1 else 0) := by
  unfold low_bits_typed
  dsimp only
  rw [raw_high_typed_eq_65 r hr, high_modulus_typed_65]
  let h := (r + 261887) / 523776
  have hh : 0 ≤ h ∧ h ≤ 16 := by simp only [Q] at hr; omega
  have hshl : aFxShlInt 261888 1 = 523776 := by decide
  change aFxAddInt (aFxSubInt r (aFxMulInt h (aFxShlInt 261888 1))) (eq_mask_typed h 16) = _
  rw [hshl]
  have hmul : aFxMulInt h 523776 = h * 523776 :=
    fxMul_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)
  have hsub : aFxSubInt r (h * 523776) = r - h * 523776 :=
    fxSub_exact _ _ (by simp only [FX_HALF, Q] at *; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega)
  rw [hmul, hsub, eq_mask_typed_spec h 16 (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)]
  split <;>
    exact fxAdd_exact _ _ (by simp only [FX_HALF, Q] at *; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega)

/-- Wrap-around boundary theorem for ML-DSA-44: when `r - r0 = q - 1` (i.e. `r >= q - gamma2`),
    `decompose` sets `r1 = 0` and decrements `r0` by 1 so `r0 = r - q`. -/
theorem decompose_typed_wrap_44 (r : Int) (hr : Q - 95232 ≤ r ∧ r < Q) :
    let d := decompose_typed r 95232
    d.hi = 0 ∧ d.lo = r - Q ∧ -95232 ≤ d.lo ∧ d.lo < 0 := by
  dsimp only [decompose_typed]
  have hr' : 0 ≤ r ∧ r < Q := by simp only [Q] at *; omega
  rw [high_bits_typed_spec_44 r hr', low_bits_typed_spec_44 r hr']
  simp only [Q] at *
  have h44 : (r + 95231) / 190464 = 44 := by omega
  simp [h44]; omega

/-- Wrap-around boundary theorem for ML-DSA-65/87: when `r - r0 = q - 1` (i.e. `r >= q - gamma2`),
    `decompose` sets `r1 = 0` and decrements `r0` by 1 so `r0 = r - q`. -/
theorem decompose_typed_wrap_65 (r : Int) (hr : Q - 261888 ≤ r ∧ r < Q) :
    let d := decompose_typed r 261888
    d.hi = 0 ∧ d.lo = r - Q ∧ -261888 ≤ d.lo ∧ d.lo < 0 := by
  dsimp only [decompose_typed]
  have hr' : 0 ≤ r ∧ r < Q := by simp only [Q] at *; omega
  rw [high_bits_typed_spec_65 r hr', low_bits_typed_spec_65 r hr']
  simp only [Q] at *
  have h16 : (r + 261887) / 523776 = 16 := by omega
  simp [h16]; omega

/-- Full FIPS 204 `Decompose` invariant for ML-DSA-44 (`gamma2 = (q-1)/88 = 95232`). -/
theorem decompose_typed_spec_44 (r : Int) (hr : 0 ≤ r ∧ r < Q) :
    let d := decompose_typed r 95232
    (d.hi * 190464 + d.lo) % Q = r ∧
    0 ≤ d.hi ∧ d.hi < 44 ∧ -95232 ≤ d.lo ∧ d.lo ≤ 95232 := by
  dsimp only [decompose_typed]
  rw [high_bits_typed_spec_44 r hr, low_bits_typed_spec_44 r hr]
  simp only [Q] at hr ⊢
  by_cases h44 : (r + 95231) / 190464 = 44
  · simp only [h44, ite_true]
    have heq : 0 * 190464 + (r - 44 * 190464 + -1) = r - 8380417 := by omega
    rw [heq]; omega
  · simp only [h44, ite_false]
    have hsum : (r + 95231) / 190464 * 190464 + (r - (r + 95231) / 190464 * 190464 + 0) = r := by omega
    rw [hsum, Int.emod_eq_of_lt hr.1 hr.2]; omega

/-- Full FIPS 204 `Decompose` invariant for ML-DSA-65/87 (`gamma2 = (q-1)/32 = 261888`). -/
theorem decompose_typed_spec_65 (r : Int) (hr : 0 ≤ r ∧ r < Q) :
    let d := decompose_typed r 261888
    (d.hi * 523776 + d.lo) % Q = r ∧
    0 ≤ d.hi ∧ d.hi < 16 ∧ -261888 ≤ d.lo ∧ d.lo ≤ 261888 := by
  dsimp only [decompose_typed]
  rw [high_bits_typed_spec_65 r hr, low_bits_typed_spec_65 r hr]
  simp only [Q] at hr ⊢
  by_cases h16 : (r + 261887) / 523776 = 16
  · simp only [h16, ite_true]
    have heq : 0 * 523776 + (r - 16 * 523776 + -1) = r - 8380417 := by omega
    rw [heq]; omega
  · simp only [h16, ite_false]
    have hsum : (r + 261887) / 523776 * 523776 + (r - (r + 261887) / 523776 * 523776 + 0) = r := by omega
    rw [hsum, Int.emod_eq_of_lt hr.1 hr.2]; omega

/-! ## Section 6: FIPS 204 MakeHint / UseHint & round-trip theorem -/

theorem make_hint_typed_spec (z r gamma2 : Int) :
    make_hint_typed z r gamma2 =
      if high_bits_typed r gamma2 = high_bits_typed (freeze_typed (aFxAddInt r z)) gamma2
      then 0 else 1 := by
  unfold make_hint_typed
  have h1 : -FX_HALF ≤ high_bits_typed r gamma2 ∧ high_bits_typed r gamma2 < FX_HALF := fxAnd_range _ _
  have h2 : -FX_HALF ≤ high_bits_typed (freeze_typed (aFxAddInt r z)) gamma2 ∧
      high_bits_typed (freeze_typed (aFxAddInt r z)) gamma2 < FX_HALF := fxAnd_range _ _
  rw [eq_mask_typed_spec _ _ h1 h2]
  split
  · rw [fxXor_neg1_neg1, fxAnd_one_zero]
  · rw [fxXor_neg1_zero, fxAnd_one_neg1]

theorem make_hint_typed_bit (z r gamma2 : Int) :
    make_hint_typed z r gamma2 = 0 ∨ make_hint_typed z r gamma2 = 1 := by
  rw [make_hint_typed_spec]; split <;> simp

private theorem use_hint_typed_formula (h r gamma2 m : Int)
    (hm_eq : high_modulus_typed gamma2 = m) (hm_rng : 1 ≤ m ∧ m ≤ 64)
    (hh_bit : h = 0 ∨ h = 1)
    (hr1 : 0 ≤ high_bits_typed r gamma2 ∧ high_bits_typed r gamma2 < m)
    (hr0 : -1000000 ≤ low_bits_typed r gamma2 ∧ low_bits_typed r gamma2 ≤ 1000000) :
    use_hint_typed h r gamma2 =
      if h = 0 then high_bits_typed r gamma2
      else if low_bits_typed r gamma2 > 0 then (high_bits_typed r gamma2 + 1) % m
      else (high_bits_typed r gamma2 - 1) % m := by
  unfold use_hint_typed
  dsimp only
  rw [hm_eq]
  let r1 := high_bits_typed r gamma2
  let r0 := low_bits_typed r gamma2
  have hsub1 : aFxSubInt r0 1 = r0 - 1 :=
    fxSub_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)
  change (let d := aFxAddInt 1 (aFxShlInt (sign_mask_typed (aFxSubInt r0 1)) 1);
          let x := aFxAddInt r1 (aFxMulInt h d);
          aFxSubInt (aFxAddInt x (aFxAndInt (sign_mask_typed x) m)) (aFxAndInt (eq_mask_typed x m) m)) = _
  rw [hsub1, sign_mask_typed_spec (r0 - 1) (by simp only [FX_HALF]; omega)]
  rcases hh_bit with rfl | rfl
  · have hmul0 : aFxMulInt 0 (aFxAddInt 1 (aFxShlInt (if r0 - 1 < 0 then -1 else 0) 1)) = 0 := by
      rw [fxMul_exact _ _ (by simp only [FX_HALF]; omega) (fxAdd_range _ _) (by simp only [FX_HALF]; omega), Int.zero_mul]
    dsimp only
    rw [hmul0, fxAdd_exact r1 0 (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega),
        Int.add_zero, sign_mask_typed_spec r1 (by simp only [FX_HALF]; omega)]
    have hnotneg : ¬ (r1 < 0) := by omega
    have hnem : r1 ≠ m := by omega
    simp only [hnotneg, ite_false, fxAnd_zero]
    rw [fxAdd_exact r1 0 (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega),
        Int.add_zero, eq_mask_typed_spec r1 m (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)]
    simp only [hnem, ite_false, fxAnd_zero]
    rw [fxSub_exact r1 0 (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega),
        Int.sub_zero]
    rfl
  · dsimp only
    simp only [show (1 : Int) ≠ 0 by decide, ite_false]
    by_cases hpos : r0 > 0
    · have hnotlt : ¬ (r0 - 1 < 0) := by omega
      simp only [hnotlt, ite_false]
      have hd : aFxAddInt 1 (aFxShlInt 0 1) = 1 := by decide
      have hm1 : aFxMulInt 1 1 = 1 := by decide
      rw [hd, hm1]
      have hx : aFxAddInt r1 1 = r1 + 1 :=
        fxAdd_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)
      rw [hx, sign_mask_typed_spec (r1 + 1) (by simp only [FX_HALF]; omega)]
      have hnn : ¬ (r1 + 1 < 0) := by omega
      simp only [hnn, ite_false, fxAnd_zero]
      rw [fxAdd_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega),
          Int.add_zero, eq_mask_typed_spec (r1 + 1) m (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)]
      split
      · rename_i heq
        rw [fxAnd_neg1 m (by simp only [FX_HALF]; omega)]
        rw [fxSub_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)]
        rw [heq, Int.sub_self, Int.emod_self]
      · rename_i hne
        rw [fxAnd_zero]
        rw [fxSub_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega),
            Int.sub_zero, Int.emod_eq_of_lt (by omega) (by omega)]
    · have hlt : r0 - 1 < 0 := by omega
      simp only [hlt, ite_true]
      have hd : aFxAddInt 1 (aFxShlInt (-1) 1) = -1 := by decide
      have hm1 : aFxMulInt 1 (-1) = -1 := by decide
      rw [hd, hm1]
      have hx : aFxAddInt r1 (-1) = r1 - 1 := by
        rw [fxAdd_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)]; omega
      rw [hx, sign_mask_typed_spec (r1 - 1) (by simp only [FX_HALF]; omega)]
      split
      · rename_i hneg
        have hr1_0 : r1 = 0 := by omega
        rw [hr1_0, fxAnd_neg1 m (by simp only [FX_HALF]; omega)]
        rw [fxAdd_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)]
        rw [eq_mask_typed_spec (0 - 1) m (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)]
        have hne : (0 - 1 : Int) ≠ m := by omega
        simp only [hne, ite_false, fxAnd_zero]
        rw [fxSub_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega),
            Int.sub_zero]
        have hmod : (0 - 1 : Int) % m = m - 1 := by
          have : (0 - 1 : Int) = (-1) * m + (m - 1) := by omega
          rw [this, Int.add_emod, Int.mul_emod_left, Int.zero_add, Int.emod_emod,
              Int.emod_eq_of_lt (by omega) (by omega)]
        change 0 - 1 + m = (r1 - 1) % m
        rw [hr1_0, hmod]; omega
      · rename_i hnn
        rw [fxAnd_zero]
        rw [fxAdd_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega),
            Int.add_zero, eq_mask_typed_spec (r1 - 1) m (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega)]
        have hne : r1 - 1 ≠ m := by omega
        simp only [hne, ite_false, fxAnd_zero]
        rw [fxSub_exact _ _ (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF]; omega),
            Int.sub_zero, Int.emod_eq_of_lt (by omega) (by omega)]

theorem use_hint_typed_zero_44 (r : Int) (hr : 0 ≤ r ∧ r < Q) :
    use_hint_typed 0 r 95232 = high_bits_typed r 95232 := by
  have hd := decompose_typed_spec_44 r hr
  dsimp only [decompose_typed] at hd
  rw [use_hint_typed_formula 0 r 95232 44 high_modulus_typed_44 (by omega) (Or.inl rfl)
    ⟨hd.2.1, hd.2.2.1⟩ (by omega)]
  simp

theorem use_hint_typed_zero_65 (r : Int) (hr : 0 ≤ r ∧ r < Q) :
    use_hint_typed 0 r 261888 = high_bits_typed r 261888 := by
  have hd := decompose_typed_spec_65 r hr
  dsimp only [decompose_typed] at hd
  rw [use_hint_typed_formula 0 r 261888 16 high_modulus_typed_65 (by omega) (Or.inl rfl)
    ⟨hd.2.1, hd.2.2.1⟩ (by omega)]
  simp

private theorem roundtrip_arith (r z g2 m : Int) (hm : 2 * g2 * m = Q - 1)
    (hg : 0 < g2) (hm_pos : 2 ≤ m) (hr : 0 ≤ r ∧ r < Q) (hz : -g2 ≤ z ∧ z ≤ g2) :
    let h1 := (r + g2 - 1) / (2 * g2);
    let r1 := if h1 = m then 0 else h1;
    let r0 := r - h1 * (2 * g2) + (if h1 = m then -1 else 0);
    let rz := (r + z) % Q;
    let h2 := (rz + g2 - 1) / (2 * g2);
    let r1' := if h2 = m then 0 else h2;
    r1 ≠ r1' → (if r0 > 0 then (r1 + 1) % m else (r1 - 1) % m) = r1' := by
  let h1 := (r + g2 - 1) / (2 * g2)
  let r1 := if h1 = m then 0 else h1
  let r0 := r - h1 * (2 * g2) + (if h1 = m then -1 else 0)
  let rz := (r + z) % Q
  let h2 := (rz + g2 - 1) / (2 * g2)
  let r1' := if h2 = m then 0 else h2
  change r1 ≠ r1' → (if r0 > 0 then (r1 + 1) % m else (r1 - 1) % m) = r1'
  intro hne
  have hgsmall : g2 < Q := by
    have hb : (2 * g2) * 1 ≤ (2 * g2) * m := Int.mul_le_mul_of_nonneg_left (by omega) (by omega)
    rw [Int.mul_one, hm] at hb
    omega
  have hh1_mul : h1 * (2 * g2) ≤ r + g2 - 1 ∧ r + g2 - 1 < (h1 + 1) * (2 * g2) := by
    have hpos : 0 < 2 * g2 := by omega
    exact ⟨Int.ediv_mul_le _ (by omega), by
      have := Int.lt_ediv_add_one_mul_self (r + g2 - 1) hpos; rw [Int.add_mul, Int.one_mul] at this ⊢; omega⟩
  have hh2_mul : h2 * (2 * g2) ≤ rz + g2 - 1 ∧ rz + g2 - 1 < (h2 + 1) * (2 * g2) := by
    have hpos : 0 < 2 * g2 := by omega
    exact ⟨Int.ediv_mul_le _ (by omega), by
      have := Int.lt_ediv_add_one_mul_self (rz + g2 - 1) hpos; rw [Int.add_mul, Int.one_mul] at this ⊢; omega⟩
  have hrz_cases : rz = r + z ∨ (r + z < 0 ∧ rz = r + z + Q) ∨
      (Q ≤ r + z ∧ rz = r + z - Q) := by
    change (r + z) % Q = r + z ∨ (r + z < 0 ∧ (r + z) % Q = r + z + Q) ∨
      (Q ≤ r + z ∧ (r + z) % Q = r + z - Q)
    simp only [Q] at hr hgsmall ⊢; omega
  -- Since |z| <= g2, h2 can only differ from h1 by +-1 (mod m), with sign determined by r0 > 0.
  have h1_bnd : 0 ≤ h1 ∧ h1 ≤ m := by
    constructor
    · exact Int.ediv_nonneg (by omega) (by omega)
    · have : r + g2 - 1 < (m + 1) * (2 * g2) := by rw [Int.add_mul, Int.one_mul, Int.mul_comm m]; omega
      have := Int.ediv_lt_of_lt_mul (by omega : 0 < 2 * g2) this; omega
  have h2_bnd : 0 ≤ h2 ∧ h2 ≤ m := by
    have hrz_bnd : 0 ≤ rz ∧ rz < Q := ⟨Int.emod_nonneg _ (by omega), Int.emod_lt_of_pos _ (by omega)⟩
    constructor
    · exact Int.ediv_nonneg (by omega) (by omega)
    · have : rz + g2 - 1 < (m + 1) * (2 * g2) := by rw [Int.add_mul, Int.one_mul, Int.mul_comm m]; omega
      have := Int.ediv_lt_of_lt_mul (by omega : 0 < 2 * g2) this; omega
  have hm_mul : m * (2 * g2) = Q - 1 := by rw [Int.mul_comm]; exact hm
  -- Case split on r0 > 0
  have h_goal : (if r0 > 0 then (r1 + 1) % m else (r1 - 1) % m) = r1' := by
    rcases hrz_cases with hrz | ⟨hunder, hrz⟩ | ⟨hover, hrz⟩
    · -- No wrap mod Q: rz = r + z
      have hdiff_lo : (h2 - h1 - 1) * (2 * g2) < z := by
        have h1' : (h2 - h1 - 1) * (2 * g2) = h2 * (2 * g2) - (h1 + 1) * (2 * g2) := by
          rw [Int.sub_mul, Int.sub_mul, Int.add_mul, Int.one_mul]; omega
        omega
      have hdiff_hi : z < (h2 - h1 + 1) * (2 * g2) := by
        have h1' : (h2 - h1 + 1) * (2 * g2) = (h2 + 1) * (2 * g2) - h1 * (2 * g2) := by
          rw [Int.add_mul, Int.sub_mul, Int.add_mul, Int.one_mul]; omega
        omega
      have hdelta : h2 = h1 - 1 ∨ h2 = h1 ∨ h2 = h1 + 1 := by
        have hge2 : ¬ (h2 ≥ h1 + 2) := by
          intro hc
          have : 1 * (2 * g2) ≤ (h2 - h1 - 1) * (2 * g2) := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
          omega
        have hle2 : ¬ (h2 ≤ h1 - 2) := by
          intro hc
          have : (h2 - h1 + 1) * (2 * g2) ≤ (-1) * (2 * g2) := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
          omega
        omega
      rcases hdelta with h2eq | h2eq | h2eq
      · -- h2 = h1 - 1
        have hr0_le : r0 ≤ 0 := by
          have : h1 * (2 * g2) = (h2 + 1) * (2 * g2) := by rw [h2eq]; congr 1; omega
          have hr_lt := hh2_mul.2
          rw [hrz, ← this] at hr_lt
          have : r - h1 * (2 * g2) ≤ 0 := by omega
          dsimp only [r0]; split <;> omega
        have hr1_eq : r1' = (r1 - 1) % m := by
          dsimp only [r1, r1']
          by_cases hm1 : h1 = m
          · have hm2 : h2 ≠ m := by omega
            simp only [hm1, hm2, ite_true, ite_false]
            have : (0 - 1 : Int) % m = m - 1 := by
              have : (0 - 1 : Int) = (-1) * m + (m - 1) := by omega
              rw [this, Int.add_emod, Int.mul_emod_left, Int.zero_add, Int.emod_emod,
                  Int.emod_eq_of_lt (by omega) (by omega)]
            rw [this]; omega
          · have hm2 : h2 ≠ m := by omega
            simp only [hm1, hm2, ite_false]
            rw [Int.emod_eq_of_lt (by omega) (by omega)]; omega
        simp only [show ¬ (r0 > 0) by omega, ite_false]; exact hr1_eq.symm
      · -- h2 = h1 contradicts r1 ≠ r1'
        exfalso; apply hne; dsimp only [r1, r1']; rw [h2eq]
      · -- h2 = h1 + 1
        have hm1 : h1 ≠ m := by omega
        have hr0_gt : r0 > 0 := by
          have : (h1 + 1) * (2 * g2) = h2 * (2 * g2) := by rw [h2eq]
          have hr_ge := hh2_mul.1
          rw [hrz, ← this] at hr_ge
          rw [Int.add_mul, Int.one_mul] at hr_ge
          dsimp only [r0]; simp only [hm1, ite_false]; omega
        have hr1_eq : r1' = (r1 + 1) % m := by
          dsimp only [r1, r1']
          simp only [hm1, ite_false]
          by_cases hm2 : h2 = m
          · simp only [hm2, ite_true]
            have : h1 + 1 = m := by omega
            rw [this, Int.emod_self]
          · simp only [hm2, ite_false]
            rw [Int.emod_eq_of_lt (by omega) (by omega)]; omega
        simp only [hr0_gt, ite_true]; exact hr1_eq.symm
    · -- Wrap below 0: rz = r + z + Q, so r < g2 hence h1 = 0, r1 = 0, and z < -r <= 0
      have hh1_0 : h1 = 0 := by
        have : r + g2 - 1 < 1 * (2 * g2) := by omega
        have := Int.ediv_lt_of_lt_mul (by omega : 0 < 2 * g2) this; omega
      have hr0_eq : r0 = r := by dsimp only [r0]; rw [hh1_0]; simp [show (0 : Int) ≠ m by omega]
      have hh2_ge : m - 1 ≤ h2 := by
        have : (m - 1) * (2 * g2) ≤ rz + g2 - 1 := by
          rw [Int.sub_mul, Int.one_mul, hm_mul]; omega
        exact Int.le_ediv_of_mul_le (by omega) this
      have hh2_m1 : h2 = m - 1 := by
        by_cases h2m : h2 = m
        · exfalso; apply hne; dsimp only [r1, r1']; rw [hh1_0, h2m]; simp [show (0 : Int) ≠ m by omega]
        · omega
      have hr0_le : r0 ≤ 0 := by
        -- If r > 0 then rz + g2 - 1 = r + z + Q + g2 - 1 >= 1 - g2 + Q + g2 - 1 = Q > Q - 1 = m*(2*g2), so h2 = m!
        have hlt_m : rz + g2 - 1 < m * (2 * g2) := by
          have : h2 + 1 = m := by omega
          rw [← this]; exact hh2_mul.2
        rw [hm_mul] at hlt_m; omega
      simp only [show ¬ (r0 > 0) by omega, ite_false]
      dsimp only [r1, r1']
      rw [hh1_0, hh2_m1]
      simp only [show (0 : Int) ≠ m by omega, show m - 1 ≠ m by omega, ite_false]
      have : (0 - 1 : Int) = (-1) * m + (m - 1) := by omega
      rw [this, Int.add_emod, Int.mul_emod_left, Int.zero_add, Int.emod_emod,
          Int.emod_eq_of_lt (by omega) (by omega)]
    · -- Wrap above Q: rz = r + z - Q, so r >= Q - g2 hence h1 = m, r1 = 0, r0 = r - Q < 0
      have hh1_m : h1 = m := by
        have : m * (2 * g2) ≤ r + g2 - 1 := by rw [hm_mul]; omega
        have := Int.le_ediv_of_mul_le (by omega : 0 < 2 * g2) this; omega
      have hr0_neg : r0 < 0 := by
        dsimp only [r0]; rw [hh1_m]; simp only [ite_true]; rw [hm_mul]; omega
      have hh2_0 : h2 = 0 := by
        have : rz + g2 - 1 < 1 * (2 * g2) := by omega
        have := Int.ediv_lt_of_lt_mul (by omega : 0 < 2 * g2) this; omega
      exfalso; apply hne; dsimp only [r1, r1']; rw [hh1_m, hh2_0]; simp [show (0 : Int) ≠ m by omega]
  exact h_goal

/-- FIPS 204 `UseHint(MakeHint(z, r), r) = HighBits((r + z) mod q)` for ML-DSA-44 (`gamma2 = 95232`). -/
theorem use_hint_make_hint_roundtrip_44 (r z : Int) (hr : 0 ≤ r ∧ r < Q) (hz : -95232 ≤ z ∧ z ≤ 95232) :
    use_hint_typed (make_hint_typed z r 95232) r 95232 =
      high_bits_typed (freeze_typed (aFxAddInt r z)) 95232 := by
  have hrz : aFxAddInt r z = r + z :=
    fxAdd_exact _ _ (by simp only [FX_HALF, Q] at *; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega)
  have hfr := freeze_typed_spec (r + z) (by simp only [Q] at *; omega)
  have hd := decompose_typed_spec_44 r hr
  dsimp only [decompose_typed] at hd
  rw [use_hint_typed_formula (make_hint_typed z r 95232) r 95232 44 high_modulus_typed_44
    (by omega) (make_hint_typed_bit z r 95232) ⟨hd.2.1, hd.2.2.1⟩ (by omega)]
  rw [make_hint_typed_spec, hrz]
  by_cases heq : high_bits_typed r 95232 = high_bits_typed (freeze_typed (r + z)) 95232
  · simp only [heq, ite_true]
  · simp only [heq, ite_false, show (1 : Int) ≠ 0 by decide]
    rw [high_bits_typed_spec_44 r hr,
        high_bits_typed_spec_44 (freeze_typed (r + z)) ⟨hfr.2.1, hfr.2.2⟩, hfr.1] at heq ⊢
    rw [low_bits_typed_spec_44 r hr]
    have arith := roundtrip_arith r z 95232 44 (by decide) (by decide) (by decide) hr hz
    simp only [Int.add_sub_assoc, show (95232 : Int) - 1 = 95231 by decide,
      show (2 : Int) * 95232 = 190464 by decide] at arith
    exact arith heq

/-- FIPS 204 `UseHint(MakeHint(z, r), r) = HighBits((r + z) mod q)` for ML-DSA-65/87 (`gamma2 = 261888`). -/
theorem use_hint_make_hint_roundtrip_65 (r z : Int) (hr : 0 ≤ r ∧ r < Q) (hz : -261888 ≤ z ∧ z ≤ 261888) :
    use_hint_typed (make_hint_typed z r 261888) r 261888 =
      high_bits_typed (freeze_typed (aFxAddInt r z)) 261888 := by
  have hrz : aFxAddInt r z = r + z :=
    fxAdd_exact _ _ (by simp only [FX_HALF, Q] at *; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF, Q] at *; omega)
  have hfr := freeze_typed_spec (r + z) (by simp only [Q] at *; omega)
  have hd := decompose_typed_spec_65 r hr
  dsimp only [decompose_typed] at hd
  rw [use_hint_typed_formula (make_hint_typed z r 261888) r 261888 16 high_modulus_typed_65
    (by omega) (make_hint_typed_bit z r 261888) ⟨hd.2.1, hd.2.2.1⟩ (by omega)]
  rw [make_hint_typed_spec, hrz]
  by_cases heq : high_bits_typed r 261888 = high_bits_typed (freeze_typed (r + z)) 261888
  · simp only [heq, ite_true]
  · simp only [heq, ite_false, show (1 : Int) ≠ 0 by decide]
    rw [high_bits_typed_spec_65 r hr,
        high_bits_typed_spec_65 (freeze_typed (r + z)) ⟨hfr.2.1, hfr.2.2⟩, hfr.1] at heq ⊢
    rw [low_bits_typed_spec_65 r hr]
    have arith := roundtrip_arith r z 261888 16 (by decide) (by decide) (by decide) hr hz
    simp only [Int.add_sub_assoc, show (261888 : Int) - 1 = 261887 by decide,
      show (2 : Int) * 261888 = 523776 by decide] at arith
    exact arith heq

/-! ## Section 7: Infinity-norm step and combined 4-bound reject mask -/

private theorem fxXor_neg1_fix (x : Int) (hx : -FX_HALF ≤ x ∧ x < FX_HALF) :
    aFxXorInt x (-1) = -(x + 1) := by
  change aFxWrap (Int.ofNat ((x % FX_MOD).toNat ^^^ ((-1 : Int) % FX_MOD).toNat)) = -(x + 1)
  have hneg : ((-1 : Int) % FX_MOD).toNat = 2 ^ 61 - 1 := by decide
  rw [hneg]
  have h0x := Int.emod_nonneg x (by decide : FX_MOD ≠ 0)
  have hmx := Int.emod_lt_of_pos x (by decide : (0 : Int) < FX_MOD)
  have hu_lt : (x % FX_MOD).toNat < 2 ^ 61 := by simp only [FX_MOD] at h0x hmx ⊢; omega
  have hxor : (x % FX_MOD).toNat ^^^ (2 ^ 61 - 1) = 2 ^ 61 - 1 - (x % FX_MOD).toNat := by
    let u : BitVec 61 := BitVec.ofNatLT (x % FX_MOD).toNat hu_lt
    have h := congrArg BitVec.toNat (BitVec.xor_allOnes (x := u))
    rw [BitVec.toNat_xor, BitVec.toNat_allOnes, BitVec.toNat_not] at h
    exact h
  rw [hxor, Int.ofNat_eq_natCast, wrap_eq]
  simp only [FX_HALF, FX_MOD] at hx h0x hmx hu_lt ⊢; omega

theorem norm_step_typed_spec (m x b : Int) (hm : m = 0 ∨ m = -1)
    (hx : -(FX_HALF / 2) < x ∧ x < FX_HALF / 2) (hb : 0 < b ∧ b < FX_HALF / 2) :
    norm_step_typed m x b = if m = -1 ∨ x ≥ b ∨ x ≤ -b then -1 else 0 := by
  unfold norm_step_typed
  dsimp only
  have hx_fix : -FX_HALF ≤ x ∧ x < FX_HALF := by simp only [FX_HALF] at *; omega
  rw [sign_mask_typed_spec x hx_fix]
  have hax : aFxSubInt (aFxXorInt x (if x < 0 then -1 else 0)) (if x < 0 then -1 else 0) =
      if x < 0 then -x else x := by
    split
    · rw [fxXor_neg1_fix x hx_fix]
      rw [fxSub_exact _ _ (by simp only [FX_HALF] at *; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF] at *; omega)]
      omega
    · have hx0 : aFxXorInt x 0 = x := by
        change aFxWrap (Int.ofNat ((x % FX_MOD).toNat ^^^ (0 % FX_MOD).toNat)) = x
        have h0 : (0 % FX_MOD).toNat = 0 := by decide
        rw [h0, Nat.xor_zero]
        have hnn := Int.emod_nonneg x (by decide : FX_MOD ≠ 0)
        rw [Int.ofNat_eq_natCast, Int.toNat_of_nonneg hnn, wrap_emod, wrap_id x hx_fix]
      rw [hx0, fxSub_exact x 0 hx_fix (by simp only [FX_HALF]; omega) (by simp only [FX_HALF] at *; omega), Int.sub_zero]
  rw [hax]
  let ax := if x < 0 then -x else x
  have hax_rng : 0 ≤ ax ∧ ax < FX_HALF / 2 := by
    change 0 ≤ (if x < 0 then -x else x) ∧ (if x < 0 then -x else x) < FX_HALF / 2
    split <;> omega
  have hb1 : aFxSubInt b 1 = b - 1 :=
    fxSub_exact _ _ (by simp only [FX_HALF] at *; omega) (by simp only [FX_HALF]; omega) (by simp only [FX_HALF] at *; omega)
  have hdiff : aFxSubInt (b - 1) ax = b - 1 - ax :=
    fxSub_exact _ _ (by simp only [FX_HALF] at *; omega) (by simp only [FX_HALF] at *; omega) (by simp only [FX_HALF] at *; omega)
  change aFxOrInt m (sign_mask_typed (aFxSubInt (aFxSubInt b 1) ax)) = _
  rw [hb1, hdiff, sign_mask_typed_spec (b - 1 - ax) (by simp only [FX_HALF] at *; omega)]
  have hsm_rng : (if b - 1 - ax < 0 then (-1 : Int) else 0) = 0 ∨
      (if b - 1 - ax < 0 then (-1 : Int) else 0) = -1 := by split <;> simp
  rw [fxOr_mask m _ hm hsm_rng]
  have hcond : (b - 1 - ax < 0) ↔ (x ≥ b ∨ x ≤ -b) := by
    change (b - 1 - (if x < 0 then -x else x) < 0) ↔ _
    split <;> omega
  by_cases hm1 : m = -1
  · simp [hm1]
  · by_cases hlt : b - 1 - ax < 0
    · have hor : x ≥ b ∨ x ≤ -b := hcond.mp hlt
      simp [hm1, hlt, hor]
    · have hnor : ¬ (x ≥ b ∨ x ≤ -b) := fun h => hlt (hcond.mpr h)
      simp [hm1, hlt, hnor]

theorem reject_combine_typed_spec (mz mr mt w omega : Int)
    (hmz : mz = 0 ∨ mz = -1) (hmr : mr = 0 ∨ mr = -1) (hmt : mt = 0 ∨ mt = -1)
    (hw : 0 ≤ w ∧ w < FX_HALF / 2) (ho : 0 ≤ omega ∧ omega < FX_HALF / 2) :
    reject_combine_typed mz mr mt w omega =
      if mz = -1 ∨ mr = -1 ∨ mt = -1 ∨ w > omega then -1 else 0 := by
  unfold reject_combine_typed
  have hsub : aFxSubInt omega w = omega - w :=
    fxSub_exact _ _ (by simp only [FX_HALF] at *; omega) (by simp only [FX_HALF] at *; omega) (by simp only [FX_HALF] at *; omega)
  rw [hsub, sign_mask_typed_spec (omega - w) (by simp only [FX_HALF] at *; omega)]
  have h1 : aFxOrInt mz mr = if mz = -1 ∨ mr = -1 then -1 else 0 := fxOr_mask mz mr hmz hmr
  have h1r : aFxOrInt mz mr = 0 ∨ aFxOrInt mz mr = -1 := by rw [h1]; split <;> simp
  have hsmr : (if omega - w < 0 then (-1 : Int) else 0) = 0 ∨
      (if omega - w < 0 then (-1 : Int) else 0) = -1 := by split <;> simp
  have h2 := fxOr_mask mt (if omega - w < 0 then -1 else 0) hmt hsmr
  have h2r : aFxOrInt mt (if omega - w < 0 then -1 else 0) = 0 ∨
      aFxOrInt mt (if omega - w < 0 then -1 else 0) = -1 := by
    rw [h2]; rcases hmt with rfl | rfl <;> (split <;> simp)
  rw [fxOr_mask _ _ h1r h2r, h1, h2]
  rcases hmz with rfl | rfl <;> rcases hmr with rfl | rfl <;> rcases hmt with rfl | rfl <;>
    (by_cases hlt : omega - w < 0 <;> simp [hlt] <;> omega)

theorem reject_combine_typed_accept_iff (mz mr mt w omega : Int)
    (hmz : mz = 0 ∨ mz = -1) (hmr : mr = 0 ∨ mr = -1) (hmt : mt = 0 ∨ mt = -1)
    (hw : 0 ≤ w ∧ w < FX_HALF / 2) (ho : 0 ≤ omega ∧ omega < FX_HALF / 2) :
    reject_combine_typed mz mr mt w omega = 0 ↔ mz = 0 ∧ mr = 0 ∧ mt = 0 ∧ w ≤ omega := by
  rw [reject_combine_typed_spec mz mr mt w omega hmz hmr hmt hw ho]
  rcases hmz with rfl | rfl <;> rcases hmr with rfl | rfl <;> rcases hmt with rfl | rfl <;>
    (by_cases hgt : w > omega <;> simp [hgt] <;> omega)

/-! ## Section 8: Guarded AVal-to-typed bridges (every AValModel) -/

private theorem ret61_fix (x : Int) (hx : -FX_HALF ≤ x ∧ x < FX_HALF) :
    aRet61 (AVal.int x) = AVal.int x := by
  simp only [aRet61, (in61_iff x).mpr hx, ite_true]

private theorem aFxAdd_fix (a b : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) (hb : -FX_HALF ≤ b ∧ b < FX_HALF) :
    aFxAdd (AVal.int a) (AVal.int b) = AVal.int (aFxAddInt a b) := by
  simp only [aFxAdd, (fix_iff a).mpr ha, (fix_iff b).mpr hb, Bool.and_self, ite_true]

private theorem aFxSub_fix (a b : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) (hb : -FX_HALF ≤ b ∧ b < FX_HALF) :
    aFxSub (AVal.int a) (AVal.int b) = AVal.int (aFxSubInt a b) := by
  simp only [aFxSub, (fix_iff a).mpr ha, (fix_iff b).mpr hb, Bool.and_self, ite_true]

private theorem aFxMul_fix (a b : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) (hb : -FX_HALF ≤ b ∧ b < FX_HALF) :
    aFxMul (AVal.int a) (AVal.int b) = AVal.int (aFxMulInt a b) := by
  simp only [aFxMul, (fix_iff a).mpr ha, (fix_iff b).mpr hb, Bool.and_self, ite_true]

private theorem aFxAnd_fix (a b : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) (hb : -FX_HALF ≤ b ∧ b < FX_HALF) :
    aFxAnd (AVal.int a) (AVal.int b) = AVal.int (aFxAndInt a b) := by
  simp only [aFxAnd, (fix_iff a).mpr ha, (fix_iff b).mpr hb, Bool.and_self, ite_true]

private theorem aFxOr_fix (a b : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) (hb : -FX_HALF ≤ b ∧ b < FX_HALF) :
    aFxOr (AVal.int a) (AVal.int b) = AVal.int (aFxOrInt a b) := by
  simp only [aFxOr, (fix_iff a).mpr ha, (fix_iff b).mpr hb, Bool.and_self, ite_true]

private theorem aFxXor_fix (a b : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) (hb : -FX_HALF ≤ b ∧ b < FX_HALF) :
    aFxXor (AVal.int a) (AVal.int b) = AVal.int (aFxXorInt a b) := by
  simp only [aFxXor, (fix_iff a).mpr ha, (fix_iff b).mpr hb, Bool.and_self, ite_true]

private theorem aFxShl_fix (a b : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) (hb : -FX_HALF ≤ b ∧ b < FX_HALF) :
    aFxShl (AVal.int a) (AVal.int b) = AVal.int (aFxShlInt a b) := by
  simp only [aFxShl, (fix_iff a).mpr ha, (fix_iff b).mpr hb, Bool.and_self, ite_true]

private theorem aFxShr_fix (a b : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) (hb : -FX_HALF ≤ b ∧ b < FX_HALF) :
    aFxShr (AVal.int a) (AVal.int b) = AVal.int (aFxShrInt a b) := by
  simp only [aFxShr, (fix_iff a).mpr ha, (fix_iff b).mpr hb, Bool.and_self, ite_true]

theorem mldsa_q_aval : mldsa_q = AVal.int mldsa_q_typed := by
  simp only [mldsa_q, mldsa_q_typed]; exact ret61_fix 8380417 (by simp only [FX_HALF]; omega)

theorem sign_mask_aval (x : Int) (hx : -FX_HALF ≤ x ∧ x < FX_HALF) :
    sign_mask (AVal.int x) = AVal.int (sign_mask_typed x) := by
  unfold sign_mask sign_mask_typed
  simp only [aGuard, (in61_iff x).mpr hx, ite_true]
  rw [aFxShr_fix x 60 hx (by simp only [FX_HALF]; omega)]
  exact ret61_fix _ (fxShr_range _ _)

theorem eq_mask_aval (a b : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) (hb : -FX_HALF ≤ b ∧ b < FX_HALF) :
    eq_mask (AVal.int a) (AVal.int b) = AVal.int (eq_mask_typed a b) := by
  unfold eq_mask eq_mask_typed
  simp only [aGuard, (in61_iff a).mpr ha, (in61_iff b).mpr hb, ite_true]
  rw [aFxXor_fix a b ha hb,
      aFxSub_fix 0 _ (by simp only [FX_HALF]; omega) (fxXor_range _ _),
      aFxOr_fix _ _ (fxXor_range _ _) (fxSub_range _ _),
      sign_mask_aval _ (fxOr_range _ _),
      aFxXor_fix (-1) _ (by simp only [FX_HALF]; omega) (sign_mask_fix_range _)]
  exact ret61_fix _ (fxXor_range _ _)

theorem select_mask_aval (m a b : Int) (hm : -FX_HALF ≤ m ∧ m < FX_HALF)
    (ha : -FX_HALF ≤ a ∧ a < FX_HALF) (hb : -FX_HALF ≤ b ∧ b < FX_HALF) :
    select_mask (AVal.int m) (AVal.int a) (AVal.int b) = AVal.int (select_mask_typed m a b) := by
  unfold select_mask select_mask_typed
  simp only [aGuard, (in61_iff m).mpr hm, (in61_iff a).mpr ha, (in61_iff b).mpr hb, ite_true]
  rw [aFxXor_fix a b ha hb, aFxAnd_fix m _ hm (fxXor_range _ _), aFxXor_fix b _ hb (fxAnd_range _ _)]
  exact ret61_fix _ (fxXor_range _ _)

theorem signed32_aval (x : Int) (hx : -FX_HALF ≤ x ∧ x < FX_HALF) :
    signed32 (AVal.int x) = AVal.int (signed32_typed x) := by
  unfold signed32 signed32_typed
  simp only [aGuard, (in61_iff x).mpr hx, ite_true]
  rw [aFxAnd_fix x _ hx (by simp only [FX_HALF]; omega),
      aFxXor_fix _ _ (fxAnd_range _ _) (by simp only [FX_HALF]; omega),
      aFxSub_fix _ _ (fxXor_range _ _) (by simp only [FX_HALF]; omega)]
  exact ret61_fix _ (fxSub_range _ _)

theorem montgomery_reduce_aval (a : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) :
    montgomery_reduce (AVal.int a) = AVal.int (montgomery_reduce_typed a) := by
  unfold montgomery_reduce montgomery_reduce_typed
  simp only [aGuard, (in61_iff a).mpr ha, ite_true]
  have hs1 : -FX_HALF ≤ signed32_typed a ∧ signed32_typed a < FX_HALF := fxSub_range _ _
  have hs2 : -FX_HALF ≤ signed32_typed (aFxMulInt (signed32_typed a) 58728449) ∧
      signed32_typed (aFxMulInt (signed32_typed a) 58728449) < FX_HALF := fxSub_range _ _
  rw [signed32_aval a ha,
      aFxMul_fix _ _ hs1 (by simp only [FX_HALF]; omega),
      signed32_aval _ (fxMul_range _ _),
      aFxMul_fix _ _ hs2 (by simp only [FX_HALF]; omega),
      aFxSub_fix a _ ha (fxMul_range _ _),
      aFxShr_fix _ 32 (fxSub_range _ _) (by simp only [FX_HALF]; omega)]
  exact ret61_fix _ (fxShr_range _ _)

theorem reduce32_aval (a : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) :
    reduce32 (AVal.int a) = AVal.int (reduce32_typed a) := by
  unfold reduce32 reduce32_typed
  simp only [aGuard, (in61_iff a).mpr ha, ite_true]
  rw [aFxAdd_fix a _ ha (by simp only [FX_HALF]; omega),
      aFxShr_fix _ 23 (fxAdd_range _ _) (by simp only [FX_HALF]; omega),
      aFxMul_fix _ _ (fxShr_range _ _) (by simp only [FX_HALF]; omega),
      aFxSub_fix a _ ha (fxMul_range _ _)]
  exact ret61_fix _ (fxSub_range _ _)

theorem caddq_aval (a : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) :
    caddq (AVal.int a) = AVal.int (caddq_typed a) := by
  unfold caddq caddq_typed
  simp only [aGuard, (in61_iff a).mpr ha, ite_true]
  rw [sign_mask_aval a ha,
      aFxAnd_fix _ _ (sign_mask_fix_range _) (by simp only [FX_HALF]; omega),
      aFxAdd_fix a _ ha (fxAnd_range _ _)]
  exact ret61_fix _ (fxAdd_range _ _)

theorem freeze_aval (a : Int) (ha : -FX_HALF ≤ a ∧ a < FX_HALF) :
    freeze (AVal.int a) = AVal.int (freeze_typed a) := by
  unfold freeze freeze_typed
  simp only [aGuard, (in61_iff a).mpr ha, ite_true]
  have hr : -FX_HALF ≤ reduce32_typed a ∧ reduce32_typed a < FX_HALF := fxSub_range _ _
  have hc : -FX_HALF ≤ caddq_typed (reduce32_typed a) ∧ caddq_typed (reduce32_typed a) < FX_HALF := fxAdd_range _ _
  rw [reduce32_aval a ha, caddq_aval _ hr]
  exact ret61_fix _ hc

theorem power_high_aval (r : Int) (hr : -FX_HALF ≤ r ∧ r < FX_HALF) :
    power_high (AVal.int r) = AVal.int (power_high_typed r) := by
  unfold power_high power_high_typed
  simp only [aGuard, (in61_iff r).mpr hr, ite_true]
  rw [aFxAdd_fix r _ hr (by simp only [FX_HALF]; omega),
      aFxShr_fix _ 13 (fxAdd_range _ _) (by simp only [FX_HALF]; omega)]
  exact ret61_fix _ (fxShr_range _ _)

theorem power_low_aval (r hi : Int) (hr : -FX_HALF ≤ r ∧ r < FX_HALF)
    (hhi : -FX_HALF ≤ hi ∧ hi < FX_HALF) :
    power_low (AVal.int r) (AVal.int hi) = AVal.int (power_low_typed r hi) := by
  unfold power_low power_low_typed
  simp only [aGuard, (in61_iff r).mpr hr, (in61_iff hi).mpr hhi, ite_true]
  rw [aFxShl_fix hi 13 hhi (by simp only [FX_HALF]; omega),
      aFxSub_fix r _ hr (fxShl_range _ _)]
  exact ret61_fix _ (fxSub_range _ _)

theorem power2_round_aval [AValModel] (r : Int) (hr : -FX_HALF ≤ r ∧ r < FX_HALF) :
    power2_round (AVal.int r) =
      AVal.rawStruct 0 "__struct_parts"
        [AVal.int (power2_round_typed r).hi, AVal.int (power2_round_typed r).lo] := by
  unfold power2_round power2_round_typed
  simp only [aGuard, (in61_iff r).mpr hr, ite_true]
  have hh : -FX_HALF ≤ power_high_typed r ∧ power_high_typed r < FX_HALF := fxShr_range _ _
  have hl : -FX_HALF ≤ power_low_typed r (power_high_typed r) ∧
      power_low_typed r (power_high_typed r) < FX_HALF := fxSub_range _ _
  rw [power_high_aval r hr, power_low_aval r _ hr hh]
  simp only [make_parts, aGuard, in64_of_fix _ hh, in64_of_fix _ hl,
    ite_true, aGuardTy, aIsRawStruct, List.length_cons, List.length_nil]
  rfl

theorem high_modulus_aval (gamma2 : Int) (hg : -FX_HALF ≤ gamma2 ∧ gamma2 < FX_HALF) :
    high_modulus (AVal.int gamma2) = AVal.int (high_modulus_typed gamma2) := by
  unfold high_modulus high_modulus_typed
  simp only [aGuard, (in61_iff gamma2).mpr hg, ite_true, aFxEq,
    (fix_iff gamma2).mpr hg, show aIsFix 95232 = true by decide, Bool.and_self,
    wrap_id gamma2 hg, wrap_id 95232 (by simp only [FX_HALF]; omega)]
  by_cases h : gamma2 = 95232
  · subst h; simp only [decide_true, aBool, aTruth, ite_true, dite_true]
    exact ret61_fix 44 (by simp only [FX_HALF]; omega)
  · simp only [decide_eq_false h, Bool.false_eq_true, aBool, aTruth, ite_false, dite_eq_right h]
    exact ret61_fix 16 (by simp only [FX_HALF]; omega)

theorem raw_high_aval (r gamma2 : Int) (hr : -FX_HALF ≤ r ∧ r < FX_HALF)
    (hg : -FX_HALF ≤ gamma2 ∧ gamma2 < FX_HALF) :
    raw_high (AVal.int r) (AVal.int gamma2) = AVal.int (raw_high_typed r gamma2) := by
  unfold raw_high raw_high_typed
  simp only [aGuard, (in61_iff r).mpr hr, (in61_iff gamma2).mpr hg, ite_true]
  rw [aFxShl_fix gamma2 1 hg (by simp only [FX_HALF]; omega),
      aFxSub_fix gamma2 1 hg (by simp only [FX_HALF]; omega),
      aFxAdd_fix r _ hr (fxSub_range _ _)]
  simp only [aFxEq, (fix_iff gamma2).mpr hg, show aIsFix 95232 = true by decide, Bool.and_self,
    wrap_id gamma2 hg, wrap_id 95232 (by simp only [FX_HALF]; omega)]
  by_cases h : gamma2 = 95232
  · simp only [h, decide_true, aBool, aTruth, ite_true, dite_true]
    rw [aFxMul_fix _ 22550 (fxAdd_range _ _) (by simp only [FX_HALF]; omega),
        aFxShr_fix _ 32 (fxMul_range _ _) (by simp only [FX_HALF]; omega),
        aFxAdd_fix _ 1 (fxShr_range _ _) (by simp only [FX_HALF]; omega),
        aFxMul_fix _ _ (fxAdd_range _ _) (fxShl_range _ _),
        aFxAdd_fix _ 1 (fxAdd_range _ _) (by simp only [FX_HALF]; omega),
        aFxSub_fix _ _ (fxMul_range _ _) (fxAdd_range _ _),
        sign_mask_aval _ (fxSub_range _ _),
        aFxSub_fix _ _ (fxShr_range _ _) (sign_mask_fix_range _)]
    exact ret61_fix _ (fxSub_range _ _)
  · simp only [decide_eq_false h, Bool.false_eq_true, aBool, aTruth, ite_true, ite_false, dite_eq_right h]
    rw [aFxMul_fix _ 8200 (fxAdd_range _ _) (by simp only [FX_HALF]; omega),
        aFxShr_fix _ 32 (fxMul_range _ _) (by simp only [FX_HALF]; omega),
        aFxAdd_fix _ 1 (fxShr_range _ _) (by simp only [FX_HALF]; omega),
        aFxMul_fix _ _ (fxAdd_range _ _) (fxShl_range _ _),
        aFxAdd_fix _ 1 (fxAdd_range _ _) (by simp only [FX_HALF]; omega),
        aFxSub_fix _ _ (fxMul_range _ _) (fxAdd_range _ _),
        sign_mask_aval _ (fxSub_range _ _),
        aFxSub_fix _ _ (fxShr_range _ _) (sign_mask_fix_range _)]
    exact ret61_fix _ (fxSub_range _ _)

theorem high_bits_aval (r gamma2 : Int) (hr : -FX_HALF ≤ r ∧ r < FX_HALF)
    (hg : -FX_HALF ≤ gamma2 ∧ gamma2 < FX_HALF) :
    high_bits (AVal.int r) (AVal.int gamma2) = AVal.int (high_bits_typed r gamma2) := by
  unfold high_bits high_bits_typed
  simp only [aGuard, (in61_iff r).mpr hr, (in61_iff gamma2).mpr hg, ite_true]
  have hm_fix : -FX_HALF ≤ high_modulus_typed gamma2 ∧ high_modulus_typed gamma2 < FX_HALF := by
    unfold high_modulus_typed; split <;> (simp only [FX_HALF]; omega)
  have hrh_fix : -FX_HALF ≤ raw_high_typed r gamma2 ∧ raw_high_typed r gamma2 < FX_HALF := by
    unfold raw_high_typed; exact fxSub_range _ _
  have heq_fix : -FX_HALF ≤ eq_mask_typed (raw_high_typed r gamma2) (high_modulus_typed gamma2) ∧
      eq_mask_typed (raw_high_typed r gamma2) (high_modulus_typed gamma2) < FX_HALF := fxXor_range _ _
  rw [raw_high_aval r gamma2 hr hg, high_modulus_aval gamma2 hg,
      eq_mask_aval _ _ hrh_fix hm_fix,
      aFxXor_fix (-1) _ (by simp only [FX_HALF]; omega) heq_fix,
      aFxAnd_fix _ _ hrh_fix (fxXor_range _ _)]
  exact ret61_fix _ (fxAnd_range _ _)

theorem low_bits_aval (r gamma2 : Int) (hr : -FX_HALF ≤ r ∧ r < FX_HALF)
    (hg : -FX_HALF ≤ gamma2 ∧ gamma2 < FX_HALF) :
    low_bits (AVal.int r) (AVal.int gamma2) = AVal.int (low_bits_typed r gamma2) := by
  unfold low_bits low_bits_typed
  simp only [aGuard, (in61_iff r).mpr hr, (in61_iff gamma2).mpr hg, ite_true]
  have hm_fix : -FX_HALF ≤ high_modulus_typed gamma2 ∧ high_modulus_typed gamma2 < FX_HALF := by
    unfold high_modulus_typed; split <;> (simp only [FX_HALF]; omega)
  have hrh_fix : -FX_HALF ≤ raw_high_typed r gamma2 ∧ raw_high_typed r gamma2 < FX_HALF := by
    unfold raw_high_typed; exact fxSub_range _ _
  have heq_fix : -FX_HALF ≤ eq_mask_typed (raw_high_typed r gamma2) (high_modulus_typed gamma2) ∧
      eq_mask_typed (raw_high_typed r gamma2) (high_modulus_typed gamma2) < FX_HALF := fxXor_range _ _
  rw [raw_high_aval r gamma2 hr hg, high_modulus_aval gamma2 hg,
      eq_mask_aval _ _ hrh_fix hm_fix,
      aFxShl_fix gamma2 1 hg (by simp only [FX_HALF]; omega),
      aFxMul_fix _ _ hrh_fix (fxShl_range _ _),
      aFxSub_fix r _ hr (fxMul_range _ _),
      aFxAdd_fix _ _ (fxSub_range _ _) heq_fix]
  exact ret61_fix _ (fxAdd_range _ _)

theorem decompose_aval [AValModel] (r gamma2 : Int) (hr : -FX_HALF ≤ r ∧ r < FX_HALF)
    (hg : -FX_HALF ≤ gamma2 ∧ gamma2 < FX_HALF) :
    decompose (AVal.int r) (AVal.int gamma2) =
      AVal.rawStruct 0 "__struct_parts"
        [AVal.int (decompose_typed r gamma2).hi, AVal.int (decompose_typed r gamma2).lo] := by
  unfold decompose decompose_typed
  simp only [aGuard, (in61_iff r).mpr hr, (in61_iff gamma2).mpr hg, ite_true]
  rw [high_bits_aval r gamma2 hr hg, low_bits_aval r gamma2 hr hg]
  have hhi : -FX_HALF ≤ high_bits_typed r gamma2 ∧ high_bits_typed r gamma2 < FX_HALF := fxAnd_range _ _
  have hlo : -FX_HALF ≤ low_bits_typed r gamma2 ∧ low_bits_typed r gamma2 < FX_HALF := fxAdd_range _ _
  simp only [make_parts, aGuard, in64_of_fix _ hhi, in64_of_fix _ hlo,
    ite_true, aGuardTy, aIsRawStruct, List.length_cons, List.length_nil]
  rfl

theorem make_hint_aval (z r gamma2 : Int) (hz : -FX_HALF ≤ z ∧ z < FX_HALF)
    (hr : -FX_HALF ≤ r ∧ r < FX_HALF) (hg : -FX_HALF ≤ gamma2 ∧ gamma2 < FX_HALF) :
    make_hint (AVal.int z) (AVal.int r) (AVal.int gamma2) = AVal.int (make_hint_typed z r gamma2) := by
  unfold make_hint make_hint_typed
  simp only [aGuard, (in61_iff z).mpr hz, (in61_iff r).mpr hr, (in61_iff gamma2).mpr hg, ite_true]
  have hfr : -FX_HALF ≤ freeze_typed (aFxAddInt r z) ∧ freeze_typed (aFxAddInt r z) < FX_HALF := fxAdd_range _ _
  have hhb1 : -FX_HALF ≤ high_bits_typed r gamma2 ∧ high_bits_typed r gamma2 < FX_HALF := fxAnd_range _ _
  have hhb2 : -FX_HALF ≤ high_bits_typed (freeze_typed (aFxAddInt r z)) gamma2 ∧
      high_bits_typed (freeze_typed (aFxAddInt r z)) gamma2 < FX_HALF := fxAnd_range _ _
  have heq : -FX_HALF ≤ eq_mask_typed (high_bits_typed r gamma2) (high_bits_typed (freeze_typed (aFxAddInt r z)) gamma2) ∧
      eq_mask_typed (high_bits_typed r gamma2) (high_bits_typed (freeze_typed (aFxAddInt r z)) gamma2) < FX_HALF := fxXor_range _ _
  rw [aFxAdd_fix r z hr hz, high_bits_aval r gamma2 hr hg, freeze_aval _ (fxAdd_range _ _),
      high_bits_aval _ gamma2 hfr hg, eq_mask_aval _ _ hhb1 hhb2,
      aFxXor_fix (-1) _ (by simp only [FX_HALF]; omega) heq,
      aFxAnd_fix 1 _ (by simp only [FX_HALF]; omega) (fxXor_range _ _)]
  exact ret61_fix _ (fxAnd_range _ _)

theorem use_hint_aval (h r gamma2 : Int) (hh : -FX_HALF ≤ h ∧ h < FX_HALF)
    (hr : -FX_HALF ≤ r ∧ r < FX_HALF) (hg : -FX_HALF ≤ gamma2 ∧ gamma2 < FX_HALF) :
    use_hint (AVal.int h) (AVal.int r) (AVal.int gamma2) = AVal.int (use_hint_typed h r gamma2) := by
  unfold use_hint use_hint_typed
  simp only [aGuard, (in61_iff h).mpr hh, (in61_iff r).mpr hr, (in61_iff gamma2).mpr hg, ite_true]
  have hm_fix : -FX_HALF ≤ high_modulus_typed gamma2 ∧ high_modulus_typed gamma2 < FX_HALF := by
    unfold high_modulus_typed; split <;> (simp only [FX_HALF]; omega)
  have hhb : -FX_HALF ≤ high_bits_typed r gamma2 ∧ high_bits_typed r gamma2 < FX_HALF := fxAnd_range _ _
  have hlb : -FX_HALF ≤ low_bits_typed r gamma2 ∧ low_bits_typed r gamma2 < FX_HALF := fxAdd_range _ _
  rw [high_modulus_aval gamma2 hg, low_bits_aval r gamma2 hr hg, high_bits_aval r gamma2 hr hg,
      aFxSub_fix _ 1 hlb (by simp only [FX_HALF]; omega),
      sign_mask_aval _ (fxSub_range _ _),
      aFxShl_fix _ 1 (sign_mask_fix_range _) (by simp only [FX_HALF]; omega),
      aFxAdd_fix 1 _ (by simp only [FX_HALF]; omega) (fxShl_range _ _),
      aFxMul_fix h _ hh (fxAdd_range _ _),
      aFxAdd_fix _ _ hhb (fxMul_range _ _),
      sign_mask_aval _ (fxAdd_range _ _),
      eq_mask_aval _ _ (fxAdd_range _ _) hm_fix,
      aFxAnd_fix _ _ (sign_mask_fix_range _) hm_fix,
      aFxAdd_fix _ _ (fxAdd_range _ _) (fxAnd_range _ _),
      aFxAnd_fix _ _ (eq_mask_fix_range _ _) hm_fix,
      aFxSub_fix _ _ (fxAdd_range _ _) (fxAnd_range _ _)]
  exact ret61_fix _ (fxSub_range _ _)

theorem norm_step_aval (m x b : Int) (hm : -FX_HALF ≤ m ∧ m < FX_HALF)
    (hx : -FX_HALF ≤ x ∧ x < FX_HALF) (hb : -FX_HALF ≤ b ∧ b < FX_HALF) :
    norm_step (AVal.int m) (AVal.int x) (AVal.int b) = AVal.int (norm_step_typed m x b) := by
  unfold norm_step norm_step_typed
  simp only [aGuard, (in61_iff m).mpr hm, (in61_iff x).mpr hx, (in61_iff b).mpr hb, ite_true]
  have hs : -FX_HALF ≤ sign_mask_typed x ∧ sign_mask_typed x < FX_HALF := fxShr_range _ _
  rw [sign_mask_aval x hx,
      aFxXor_fix x _ hx hs,
      aFxSub_fix _ _ (fxXor_range _ _) hs,
      aFxSub_fix b 1 hb (by simp only [FX_HALF]; omega),
      aFxSub_fix _ _ (fxSub_range _ _) (fxSub_range _ _),
      sign_mask_aval _ (fxSub_range _ _),
      aFxOr_fix m _ hm (sign_mask_fix_range _)]
  exact ret61_fix _ (fxOr_range _ _)

theorem reject_combine_aval (mz mr mt w omega : Int)
    (hmz : -FX_HALF ≤ mz ∧ mz < FX_HALF) (hmr : -FX_HALF ≤ mr ∧ mr < FX_HALF)
    (hmt : -FX_HALF ≤ mt ∧ mt < FX_HALF) (hw : -FX_HALF ≤ w ∧ w < FX_HALF)
    (ho : -FX_HALF ≤ omega ∧ omega < FX_HALF) :
    reject_combine (AVal.int mz) (AVal.int mr) (AVal.int mt) (AVal.int w) (AVal.int omega) =
      AVal.int (reject_combine_typed mz mr mt w omega) := by
  unfold reject_combine reject_combine_typed
  simp only [aGuard, (in61_iff mz).mpr hmz, (in61_iff mr).mpr hmr, (in61_iff mt).mpr hmt,
    (in61_iff w).mpr hw, (in61_iff omega).mpr ho, ite_true]
  rw [aFxOr_fix mz mr hmz hmr,
      aFxSub_fix omega w ho hw,
      sign_mask_aval _ (fxSub_range _ _),
      aFxOr_fix mt _ hmt (sign_mask_fix_range _),
      aFxOr_fix _ _ (fxOr_range _ _) (fxOr_range _ _)]
  exact ret61_fix _ (fxOr_range _ _)

/-! ## Layered NTT using the extracted arithmetic -/

private abbrev Poly := Nat → Int
private abbrev Bounded (f : Poly) : Prop := ∀ i < 256, -Q < f i ∧ f i < Q
private abbrev Near (x : Int) : Prop := -Q < x ∧ x < Q
private abbrev Cong (a b : Int) : Prop := a % Q = b % Q
private abbrev R : Int := 4294967296
private abbrev Rinv : Int := 8265825

-- The signed i32 table in the portable runtime (index zero is unused).
private def nttZetas : Array Int := #[
  -4186625, 25847, -2608894, -518909, 237124, -777960, -876248, 466468,
  1826347, 2353451, -359251, -2091905, 3119733, -2884855, 3111497, 2680103,
  2725464, 1024112, -1079900, 3585928, -549488, -1119584, 2619752, -2108549,
  -2118186, -3859737, -1399561, -3277672, 1757237, -19422, 4010497, 280005,
  2706023, 95776, 3077325, 3530437, -1661693, -3592148, -2537516, 3915439,
  -3861115, -3043716, 3574422, -2867647, 3539968, -300467, 2348700, -539299,
  -1699267, -1643818, 3505694, -3821735, 3507263, -2140649, -1600420, 3699596,
  811944, 531354, 954230, 3881043, 3900724, -2556880, 2071892, -2797779,
  -3930395, -1528703, -3677745, -3041255, -1452451, 3475950, 2176455, -1585221,
  -1257611, 1939314, -4083598, -1000202, -3190144, -3157330, -3632928, 126922,
  3412210, -983419, 2147896, 2715295, -2967645, -3693493, -411027, -2477047,
  -671102, -1228525, -22981, -1308169, -381987, 1349076, 1852771, -1430430,
  -3343383, 264944, 508951, 3097992, 44288, -1100098, 904516, 3958618,
  -3724342, -8578, 1653064, -3249728, 2389356, -210977, 759969, -1316856,
  189548, -3553272, 3159746, -1851402, -2409325, -177440, 1315589, 1341330,
  1285669, -1584928, -812732, -1439742, -3019102, -3881060, -3628969, 3839961,
  2091667, 3407706, 2316500, 3817976, -3342478, 2244091, -2446433, -3562462,
  266997, 2434439, -1235728, 3513181, -3520352, -3759364, -1197226, -3193378,
  900702, 1859098, 909542, 819034, 495491, -1613174, -43260, -522500,
  -655327, -3122442, 2031748, 3207046, -3556995, -525098, -768622, -3595838,
  342297, 286988, -2437823, 4108315, 3437287, -3342277, 1735879, 203044,
  2842341, 2691481, -2590150, 1265009, 4055324, 1247620, 2486353, 1595974,
  -3767016, 1250494, 2635921, -3548272, -2994039, 1869119, 1903435, -1050970,
  -1333058, 1237275, -3318210, -1430225, -451100, 1312455, 3306115, -1962642,
  -1279661, 1917081, -2546312, -1374803, 1500165, 777191, 2235880, 3406031,
  -542412, -2831860, -1671176, -1846953, -2584293, -3724270, 594136, -3776993,
  -2013608, 2432395, 2454455, -164721, 1957272, 3369112, 185531, -1207385,
  -3183426, 162844, 1616392, 3014001, 810149, 1652634, -3694233, -1799107,
  -3038916, 3523897, 3866901, 269760, 2213111, -975884, 1717735, 472078,
  -426683, 1723600, -1803090, 1910376, -1667432, -1104333, -260646, -3833893,
  -2939036, -2235985, -420899, -2286327, 183443, -976891, 1612842, -3545687,
  -554416, 3919660, -48306, -1362209, 3937738, 1400424, -846154, 1976782]

private def zeta (k : Nat) : Int := nttZetas[k]?.getD 0

private def forwardZeta (blocks block : Nat) : Int := zeta (blocks + block)
private def inverseZeta (blocks block : Nat) : Int := -zeta (2 * blocks - 1 - block)

private def stageLengths : List Nat := [1, 2, 4, 8, 16, 32, 64, 128]

private def ctPair (a b z : Int) : Int × Int :=
  let t := montgomery_reduce_typed (aFxMulInt z b)
  (reduce32_typed (aFxAddInt a t), reduce32_typed (aFxSubInt a t))

private def gsPair (a b z : Int) : Int × Int :=
  (reduce32_typed (aFxAddInt a b), montgomery_reduce_typed (aFxMulInt z (aFxSubInt a b)))

private def lane (bfly : Int → Int → Int → Int × Int) (twiddle : Nat → Nat → Int)
    (len : Nat) (f : Poly) (i : Nat) : Int :=
  let z := twiddle (128 / len) (i / (2 * len))
  if i % (2 * len) < len then (bfly (f i) (f (i + len)) z).1
  else (bfly (f (i - len)) (f i) z).2

private def forward (bfly : Int → Int → Int → Int × Int) : List Nat → Poly → Poly
  | [], f => f
  | len :: rest, f => lane bfly forwardZeta len (forward bfly rest f)

private def inverse (bfly : Int → Int → Int → Int × Int) : List Nat → Poly → Poly
  | [], f => f
  | len :: rest, f => inverse bfly rest (lane bfly inverseZeta len f)

/-- Coefficient model of portable `i64-vec-ntt` mode 0. All eight Cooley-Tukey layers
    compose the extracted fixnum arithmetic, with extracted reduce32 on both outputs. -/
def layeredForward (f : Nat → Int) : Nat → Int := forward ctPair stageLengths f

/-- Coefficient model of portable mode 1. Eight Gentleman-Sande layers use negated,
    reverse-order twiddles and reduce32 on sums. The final Montgomery operand is 41978. -/
def layeredInverse (f : Nat → Int) (i : Nat) : Int :=
  montgomery_reduce_typed (aFxMulInt 41978 (inverse gsPair stageLengths f i))

private def signedWord (x : Int) : Int := (x + 2147483648) % R - 2147483648

private def montInt (x : Int) : Int :=
  (x - signedWord (signedWord x * 58728449) * Q) / R

private def centeredInt (x : Int) : Int := x - ((x + 4194304) / 8388608) * Q

private def ctInt (a b z : Int) : Int × Int :=
  let t := montInt (z * b)
  (centeredInt (a + t), centeredInt (a - t))

private def gsInt (a b z : Int) : Int × Int :=
  (centeredInt (a + b), montInt (z * (a - b)))

private theorem montInt_eq (x : Int) (hx : -17996808470921216 < x ∧ x < 17996808470921216) :
    montgomery_reduce_typed x = montInt x := by
  have he := (montgomery_reduce_typed_exact x hx).1
  have hs (y : Int) : signed32_typed y = signedWord y := signed32_typed_spec y
  simp only [hs] at he
  unfold montInt
  rw [← he, Int.mul_ediv_cancel _ (by decide)]

private theorem centered_spec (x : Int) (hx : -(2 * Q) < x ∧ x < 2 * Q) :
    reduce32_typed x = centeredInt x ∧ Near (reduce32_typed x) ∧ Cong (reduce32_typed x) x := by
  have hb : -2143289344 ≤ x ∧ x ≤ 2143289344 := by unfold Q at *; omega
  have hr := reduce32_typed_spec x hb
  have he : reduce32_typed x = centeredInt x := by
    unfold reduce32_typed centeredInt
    rw [fxAdd_exact _ _ (by simp only [Q, FX_HALF] at *; omega) (by decide) (by simp only [Q, FX_HALF] at *; omega)]
    rw [fxShr_exact _ _ (by simp only [Q, FX_HALF] at *; omega) (by decide)]
    change aFxSubInt x (aFxMulInt ((x + 4194304) / 8388608) 8380417) = _
    rw [fxMul_exact _ _ (by simp only [Q, FX_HALF] at *; omega) (by decide) (by simp only [Q, FX_HALF] at *; omega)]
    exact fxSub_exact _ _ (by simp only [Q, FX_HALF] at *; omega) (by simp only [Q, FX_HALF] at *; omega)
      (by simp only [Q, FX_HALF] at *; omega)
  exact ⟨he, (by simp only [Near, Q]; omega), hr.1⟩

private theorem cong_add {a b c d : Int} (h : Cong a b) (h' : Cong c d) : Cong (a + c) (b + d) := by
  change (a + c) % Q = (b + d) % Q
  rw [Int.add_emod a c, Int.add_emod b d, h, h']

private theorem cong_sub {a b c d : Int} (h : Cong a b) (h' : Cong c d) : Cong (a - c) (b - d) := by
  change (a - c) % Q = (b - d) % Q
  rw [Int.sub_emod a c, Int.sub_emod b d, h, h']

private theorem cong_mul {a b c d : Int} (h : Cong a b) (h' : Cong c d) : Cong (a * c) (b * d) := by
  change (a * c) % Q = (b * d) % Q
  rw [Int.mul_emod a c, Int.mul_emod b d, h, h']

private theorem montCong (x : Int) (hx : -17996808470921216 < x ∧ x < 17996808470921216) :
    Cong (montgomery_reduce_typed x) (Rinv * x) := by
  have h := (montgomery_reduce_typed_exact x hx).2
  have hh : Cong (R * Rinv) 1 := by decide
  have ha : Cong (montgomery_reduce_typed x * (R * Rinv)) (montgomery_reduce_typed x * 1) :=
    cong_mul rfl hh
  rw [← Int.mul_assoc, Int.mul_one] at ha
  have hb : Cong (montgomery_reduce_typed x * R * Rinv) (x * Rinv) := cong_mul h rfl
  exact ha.symm.trans (hb.trans (by rw [Int.mul_comm x Rinv]))

private theorem addNear_exact (a b : Int) (ha : Near a) (hb : Near b) :
    aFxAddInt a b = a + b := by
  exact fxAdd_exact _ _ (by simp only [Near, Q, FX_HALF] at *; omega) (by simp only [Near, Q, FX_HALF] at *; omega)
    (by simp only [Near, Q, FX_HALF] at *; omega)

private theorem subNear_exact (a b : Int) (ha : Near a) (hb : Near b) :
    aFxSubInt a b = a - b := by
  exact fxSub_exact _ _ (by simp only [Near, Q, FX_HALF] at *; omega) (by simp only [Near, Q, FX_HALF] at *; omega)
    (by simp only [Near, Q, FX_HALF] at *; omega)

private theorem montProduct (z x : Int) (hz : Near z) (hx : -(2 * Q) < x ∧ x < 2 * Q) :
    let t := montgomery_reduce_typed (aFxMulInt z x)
    t = montInt (z * x) ∧ Near t ∧ Cong t (Rinv * (z * x)) := by
  have hp := mul_bound_symm z x Q (2 * Q) (by omega) (by omega) (by decide) (by decide)
  have hm : aFxMulInt z x = z * x := by
    exact fxMul_exact _ _ (by simp only [Near, Q, FX_HALF] at *; omega) (by simp only [Near, Q, FX_HALF] at *; omega)
      (by simp only [Near, Q, FX_HALF] at *; omega)
  have h : -17996808470921216 < z * x ∧ z * x < 17996808470921216 := by unfold Q at hp; omega
  dsimp only
  rw [hm]
  exact ⟨montInt_eq _ h, montgomery_reduce_typed_range _ h, montCong _ h⟩

private theorem ctPair_spec (a b z : Int) (ha : Near a) (hb : Near b) (hz : Near z) :
    let p := ctPair a b z
    p = ctInt a b z ∧ Near p.1 ∧ Near p.2 ∧
    Cong p.1 (a + (Rinv * z) * b) ∧ Cong p.2 (a - (Rinv * z) * b) := by
  let t := montgomery_reduce_typed (aFxMulInt z b)
  have ht : t = montInt (z * b) ∧ Near t ∧ Cong t ((Rinv * z) * b) := by
    rw [Int.mul_assoc]
    exact montProduct z b hz (by omega)
  have hs := centered_spec (a + t) (by have := ht.2.1; omega)
  have hd := centered_spec (a - t) (by have := ht.2.1; omega)
  have hAdd : aFxAddInt a (montgomery_reduce_typed (aFxMulInt z b)) = a + t := addNear_exact a t ha ht.2.1
  have hSub : aFxSubInt a (montgomery_reduce_typed (aFxMulInt z b)) = a - t := subNear_exact a t ha ht.2.1
  simp only [ctPair, hAdd, hSub]
  exact ⟨by rw [hs.1, hd.1, ht.1]; rfl, hs.2.1, hd.2.1,
    hs.2.2.trans (cong_add rfl ht.2.2), hd.2.2.trans (cong_sub rfl ht.2.2)⟩

private theorem gsPair_spec (a b z : Int) (ha : Near a) (hb : Near b) (hz : Near z) :
    let p := gsPair a b z
    p = gsInt a b z ∧ Near p.1 ∧ Near p.2 ∧ Cong p.1 (a + b) ∧ Cong p.2 ((Rinv * z) * (a - b)) := by
  have hs := centered_spec (a + b) (by omega)
  have hd := montProduct z (a - b) hz (by omega)
  simp only [gsPair, addNear_exact a b ha hb, subNear_exact a b ha hb]
  exact ⟨by rw [hs.1, hd.1]; rfl, hs.2.1, hd.2.1, hs.2.2, by rw [Int.mul_assoc]; exact hd.2.2⟩

private def twiddlePairs (blocks : Nat) : List (Int × Int) :=
  let row := (nttZetas.toList.drop blocks).take blocks
  row.zip row.reverse

private def twiddleCheck (pair : Int × Int) : Bool :=
  decide (Near pair.1 ∧ Near (-pair.2) ∧ Cong ((Rinv * -pair.2) * (Rinv * pair.1)) 1)

-- Check adjacent slices of the table directly, avoiding a fresh array lookup for every cell
-- of the kernel's finite certificate.
set_option maxRecDepth 4096 in
private theorem twiddle_checks :
    (stageLengths.all fun len => (twiddlePairs (128 / len)).all twiddleCheck) = true := by decide

set_option maxRecDepth 4096 in
private theorem twiddlePair_mem (n i : Nat) (hn : n ≤ 128) (hi : i < n) :
    (zeta (n + i), zeta (2 * n - 1 - i)) ∈ twiddlePairs n := by
  let row := (nttZetas.toList.drop n).take n
  have hs : nttZetas.size = 256 := by decide
  have hr : row.length = n := by
    simp only [row, List.length_take, List.length_drop, Array.length_toList, hs]
    omega
  have cell (j : Nat) (hj : j < n) : row[j]? = some (zeta (n + j)) := by
    rw [show row[j]? = nttZetas[n + j]? by
      simp only [row, List.getElem?_take_of_lt hj, List.getElem?_drop, Array.getElem?_toList]]
    have hk : n + j < nttZetas.size := by omega
    simp only [zeta, Array.getElem?_eq_getElem hk, Option.getD_some]
  apply List.mem_iff_getElem?.mpr
  refine ⟨i, List.getElem?_zip_eq_some.mpr ⟨cell i hi, ?_⟩⟩
  have hrev : i < row.length := by rw [hr]; exact hi
  rw [List.getElem?_reverse hrev, hr, cell _ (by omega)]
  congr 2
  omega

set_option maxRecDepth 4096 in
private theorem twiddles (len block : Nat) (h : len ∈ stageLengths) (hb : block < 128 / len) :
    Near (forwardZeta (128 / len) block) ∧ Near (inverseZeta (128 / len) block) ∧
    Cong ((Rinv * inverseZeta (128 / len) block) * (Rinv * forwardZeta (128 / len) block)) 1 := by
  have hc := List.all_eq_true.mp twiddle_checks len h
  have hm := twiddlePair_mem (128 / len) block (Nat.div_le_self ..) hb
  exact of_decide_eq_true (List.all_eq_true.mp hc _ hm)


private theorem geometry (len i : Nat) (hlen : len ∈ stageLengths) (hi : i < 256) :
    let block := i / (2 * len)
    let off := i % (2 * len)
    block < 128 / len ∧
    (off < len → i + len < 256 ∧ (i + len) / (2 * len) = block ∧ ¬ (i + len) % (2 * len) < len) ∧
    (¬ off < len → i - len < 256 ∧ (i - len) / (2 * len) = block ∧
      (i - len) % (2 * len) < len ∧ i - len + len = i) := by
  simp only [stageLengths, List.mem_cons, List.not_mem_nil, or_false] at hlen
  rcases hlen with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> dsimp only <;> omega

private theorem lane_exact (bfly exactPair : Int → Int → Int → Int × Int)
    (twiddle : Nat → Nat → Int) (len : Nat) (hlen : len ∈ stageLengths)
    (hz : ∀ block < 128 / len, Near (twiddle (128 / len) block))
    (hp : ∀ a b z, Near a → Near b → Near z →
      bfly a b z = exactPair a b z ∧ Near (bfly a b z).1 ∧ Near (bfly a b z).2)
    (f g : Poly) (hf : Bounded f) (he : ∀ i < 256, f i = g i) (i : Nat) (hi : i < 256) :
    lane bfly twiddle len f i = lane exactPair twiddle len g i ∧ Near (lane bfly twiddle len f i) := by
  have hg := geometry len i hlen hi
  have ht := hz _ hg.1
  by_cases hlo : i % (2 * len) < len
  · have hj := (hg.2.1 hlo).1
    have h := hp _ _ _ (hf i hi) (hf _ hj) ht
    simp only [lane, hlo, ↓reduceIte]
    exact ⟨by rw [h.1, he i hi, he _ hj], h.2.1⟩
  · have hj := (hg.2.2 hlo).1
    have h := hp _ _ _ (hf _ hj) (hf i hi) ht
    simp only [lane, hlo, ↓reduceIte]
    exact ⟨by rw [h.1, he _ hj, he i hi], h.2.2⟩

private theorem forward_exact (steps : List Nat) (hs : ∀ l ∈ steps, l ∈ stageLengths)
    (f : Poly) (hf : Bounded f) :
    ∀ i < 256, forward ctPair steps f i = forward ctInt steps f i ∧ Near (forward ctPair steps f i) := by
  induction steps with
  | nil => exact fun i hi => ⟨rfl, hf i hi⟩
  | cons len rest ih =>
    have hlen := hs len (List.mem_cons_self ..)
    have ht := ih (fun l hl => hs l (List.mem_cons_of_mem _ hl))
    exact lane_exact ctPair ctInt forwardZeta len hlen (fun b hb => (twiddles len b hlen hb).1)
      (fun a b z ha hb hz => let h := ctPair_spec a b z ha hb hz; ⟨h.1, h.2.1, h.2.2.1⟩)
      _ _ (fun i hi => (ht i hi).2) (fun i hi => (ht i hi).1)

private theorem inverse_exact (steps : List Nat) (hs : ∀ l ∈ steps, l ∈ stageLengths)
    (f g : Poly) (hf : Bounded f) (he : ∀ i < 256, f i = g i) :
    ∀ i < 256, inverse gsPair steps f i = inverse gsInt steps g i ∧ Near (inverse gsPair steps f i) := by
  induction steps generalizing f g with
  | nil => exact fun i hi => ⟨he i hi, hf i hi⟩
  | cons len rest ih =>
    have hlen := hs len (List.mem_cons_self ..)
    have ht := lane_exact gsPair gsInt inverseZeta len hlen (fun b hb => (twiddles len b hlen hb).2.1)
      (fun a b z ha hb hz => let h := gsPair_spec a b z ha hb hz; ⟨h.1, h.2.1, h.2.2.1⟩)
      f g hf he
    exact ih (fun l hl => hs l (List.mem_cons_of_mem _ hl)) _ _ (fun i hi => (ht i hi).2)
      (fun i hi => (ht i hi).1)

/-- Integer forward schedule with signed 32-bit Montgomery words. -/
def integerForward (f : Nat → Int) : Nat → Int := forward ctInt stageLengths f

/-- Integer inverse schedule with signed 32-bit Montgomery words and the final scale. -/
def integerInverse (f : Nat → Int) (i : Nat) : Int :=
  montInt (41978 * inverse gsInt stageLengths f i)

/-- Every forward stage stays in `(-q, q)`. The result equals the integer schedule
    with explicit signed 32-bit Montgomery words and no wrapping fixnum arithmetic. -/
theorem layeredForward_exact (f : Nat → Int) (hf : ∀ i < 256, -Q < f i ∧ f i < Q) (i : Nat) (hi : i < 256) :
    layeredForward f i = integerForward f i ∧ -Q < layeredForward f i ∧ layeredForward f i < Q :=
  forward_exact stageLengths (fun _ h => h) f hf i hi

/-- Every inverse stage and final scale stay in `(-q, q)` and agree with the integer
    schedule. Truncation to a signed 32-bit Montgomery word is included in that schedule. -/
theorem layeredInverse_exact (f : Nat → Int) (hf : ∀ i < 256, -Q < f i ∧ f i < Q) (i : Nat) (hi : i < 256) :
    layeredInverse f i = integerInverse f i ∧
    -Q < layeredInverse f i ∧ layeredInverse f i < Q := by
  have h := inverse_exact stageLengths (fun _ h => h) f f hf (fun _ _ => rfl) i hi
  have hm := montProduct 41978 (inverse gsPair stageLengths f i) (by decide) (by have := h.2; omega)
  exact ⟨hm.1.trans (congrArg (fun x => montInt (41978 * x)) h.1), hm.2.1⟩

private theorem pair_cancel (a b u v zf zi c : Int) (ha : Near a) (hb : Near b) (hu : Near u) (hv : Near v)
    (hzf : Near zf) (hzi : Near zi) (hz : Cong ((Rinv * zi) * (Rinv * zf)) 1)
    (huc : Cong u (c * (ctPair a b zf).1)) (hvc : Cong v (c * (ctPair a b zf).2)) :
    Cong (gsPair u v zi).1 ((2 * c) * a) ∧ Cong (gsPair u v zi).2 ((2 * c) * b) := by
  have hf := ctPair_spec a b zf ha hb hzf
  have hg := gsPair_spec u v zi hu hv hzi
  let t := (Rinv * zf) * b
  have hU : Cong u (c * (a + t)) := huc.trans (cong_mul rfl hf.2.2.2.1)
  have hV : Cong v (c * (a - t)) := hvc.trans (cong_mul rfl hf.2.2.2.2)
  have hsum : c * (a + t) + c * (a - t) = (2 * c) * a := by
    rw [← Int.mul_add, show (a + t) + (a - t) = 2 * a by omega]
    ac_rfl
  have hdiff : c * (a + t) - c * (a - t) = (2 * c) * t := by
    rw [← Int.mul_sub, show (a + t) - (a - t) = 2 * t by omega]
    ac_rfl
  constructor
  · have h := hg.2.2.2.1.trans (cong_add hU hV)
    rwa [hsum] at h
  · have h := hg.2.2.2.2.trans (cong_mul rfl (cong_sub hU hV))
    have hrearrange : (Rinv * zi) * ((2 * c) * t) = ((Rinv * zi) * (Rinv * zf)) * ((2 * c) * b) := by
      dsimp only [t]
      ac_rfl
    rw [hdiff, hrearrange] at h
    exact h.trans (by simpa only [Int.one_mul] using cong_mul hz (rfl : Cong ((2 * c) * b) _))

private theorem lane_cancel (len : Nat) (hlen : len ∈ stageLengths) (f g : Poly)
    (hf : Bounded f) (hg : Bounded g) (c : Int)
    (hc : ∀ j < 256, Cong (g j) (c * lane ctPair forwardZeta len f j)) (i : Nat) (hi : i < 256) :
    Cong (lane gsPair inverseZeta len g i) ((2 * c) * f i) := by
  have hgeom := geometry len i hlen hi
  obtain ⟨hzf, hzi, hz⟩ := twiddles len _ hlen hgeom.1
  by_cases hlo : i % (2 * len) < len
  · obtain ⟨hj, hblock, hhi⟩ := hgeom.2.1 hlo
    have hU := hc i hi
    have hV := hc (i + len) hj
    simp only [lane, hlo, hhi, ↓reduceIte, hblock, Nat.add_sub_cancel] at hU hV ⊢
    exact (pair_cancel _ _ _ _ _ _ c (hf i hi) (hf _ hj) (hg i hi) (hg _ hj) hzf hzi hz hU hV).1
  · obtain ⟨hj, hblock, hlow, hadd⟩ := hgeom.2.2 hlo
    have hU := hc (i - len) hj
    have hV := hc i hi
    simp only [lane, hlo, hlow, ↓reduceIte, hblock, hadd] at hU hV ⊢
    exact (pair_cancel _ _ _ _ _ _ c (hf _ hj) (hf i hi) (hg _ hj) (hg i hi) hzf hzi hz hU hV).2

private theorem layers_cancel (steps : List Nat) (hs : ∀ l ∈ steps, l ∈ stageLengths)
    (f : Poly) (hf : Bounded f) (g : Poly) (hg : Bounded g) (c : Int)
    (hc : ∀ j < 256, Cong (g j) (c * forward ctPair steps f j)) (i : Nat) (hi : i < 256) :
    Cong (inverse gsPair steps g i) ((2 ^ steps.length * c) * f i) := by
  induction steps generalizing g c with
  | nil => simpa only [inverse, forward, List.length_nil, Int.pow_zero, Int.one_mul] using hc i hi
  | cons len rest ih =>
    have hlen := hs len (List.mem_cons_self ..)
    have hrest l hl := hs l (List.mem_cons_of_mem _ hl)
    have hfb : Bounded (forward ctPair rest f) := fun j hj => (forward_exact rest hrest f hf j hj).2
    let g' := lane gsPair inverseZeta len g
    have hgb : Bounded g' := by
      intro j hj
      exact (lane_exact gsPair gsInt inverseZeta len hlen (fun b hb => (twiddles len b hlen hb).2.1)
        (fun a b z ha hb hz => let h := gsPair_spec a b z ha hb hz; ⟨h.1, h.2.1, h.2.2.1⟩)
        g g hg (fun _ _ => rfl) j hj).2
    have he := ih hrest g' hgb (2 * c) (lane_cancel len hlen _ g hfb hg c hc)
    simpa only [inverse, List.length_cons, Int.pow_succ, Int.mul_assoc, g'] using he

/-- All eight forward and inverse layers cancel modulo 8380417 after accounting for the
    final Montgomery factor. A further extracted Montgomery reduction returns the input residue. -/
theorem layered_roundtrip (f : Nat → Int) (hf : ∀ i < 256, -Q < f i ∧ f i < Q) (i : Nat) (hi : i < 256) :
    let g := layeredInverse (layeredForward f) i
    g % Q = (4294967296 * f i) % Q ∧ montgomery_reduce_typed g % Q = f i % Q ∧ -Q < g ∧ g < Q := by
  have hfb : Bounded (layeredForward f) := fun j hj => (layeredForward_exact f hf j hj).2
  have h := layers_cancel stageLengths (fun _ h => h) f hf (layeredForward f) hfb 1
    (fun j _ => by rw [Int.one_mul]; rfl) i hi
  let x := inverse gsPair stageLengths (layeredForward f) i
  have hx : Near x :=
    (inverse_exact stageLengths (fun _ h => h) _ _ hfb (fun _ _ => rfl) i hi).2
  have hscale : Cong x (256 * f i) := h
  have hm := montProduct 41978 x (by decide) (by omega)
  intro g
  have hg : Near g := hm.2.1
  have hc : Cong g (R * f i) := by
    have he := hm.2.2.trans (cong_mul (rfl : Cong Rinv Rinv) (cong_mul (rfl : Cong 41978 41978) hscale))
    have ha : Rinv * (41978 * (256 * f i)) = (Rinv * 41978 * 256) * f i := by ac_rfl
    rw [ha] at he
    exact he.trans (cong_mul (by decide : Cong (Rinv * 41978 * 256) R) rfl)
  have hd : Cong (montgomery_reduce_typed g) (Rinv * g) := montCong g (by simp only [Near, Q] at hg; omega)
  have he := hd.trans (cong_mul (rfl : Cong Rinv Rinv) hc)
  rw [← Int.mul_assoc Rinv R] at he
  have hfinal := he.trans (cong_mul (by decide : Cong (Rinv * R) 1) (rfl : Cong (f i) _))
  rw [Int.one_mul] at hfinal
  exact ⟨hc, hfinal, hg⟩

end MlDsaNttExtractedProof

#print axioms MlDsaNttExtractedProof.layered_roundtrip
#print axioms MlDsaNttExtractedProof.layeredForward_exact
#print axioms MlDsaNttExtractedProof.layeredInverse_exact
#print axioms MlDsaNttExtractedProof.wrap_eq
#print axioms MlDsaNttExtractedProof.fix_iff
#print axioms MlDsaNttExtractedProof.in61_iff
#print axioms MlDsaNttExtractedProof.in64_of_fix
#print axioms MlDsaNttExtractedProof.wrap_range
#print axioms MlDsaNttExtractedProof.fix_wrap
#print axioms MlDsaNttExtractedProof.in61_wrap
#print axioms MlDsaNttExtractedProof.wrap_id
#print axioms MlDsaNttExtractedProof.wrap_emod
#print axioms MlDsaNttExtractedProof.fxAdd_exact
#print axioms MlDsaNttExtractedProof.fxSub_exact
#print axioms MlDsaNttExtractedProof.fxMul_exact
#print axioms MlDsaNttExtractedProof.fxShr_exact
#print axioms MlDsaNttExtractedProof.fxShl_exact
#print axioms MlDsaNttExtractedProof.fxAnd_zero
#print axioms MlDsaNttExtractedProof.fxAnd_neg1
#print axioms MlDsaNttExtractedProof.fxXor_neg1_zero
#print axioms MlDsaNttExtractedProof.fxXor_neg1_neg1
#print axioms MlDsaNttExtractedProof.fxAnd_one_zero
#print axioms MlDsaNttExtractedProof.fxAnd_one_neg1
#print axioms MlDsaNttExtractedProof.fxOr_mask
#print axioms MlDsaNttExtractedProof.sign_mask_typed_spec
#print axioms MlDsaNttExtractedProof.sign_mask_typed_range
#print axioms MlDsaNttExtractedProof.eq_mask_typed_spec
#print axioms MlDsaNttExtractedProof.select_mask_typed_zero
#print axioms MlDsaNttExtractedProof.select_mask_typed_neg1
#print axioms MlDsaNttExtractedProof.signed32_typed_spec
#print axioms MlDsaNttExtractedProof.signed32_typed_range
#print axioms MlDsaNttExtractedProof.signed32_typed_mod
#print axioms MlDsaNttExtractedProof.montgomery_reduce_typed_no_overflow
#print axioms MlDsaNttExtractedProof.montgomery_reduce_typed_exact
#print axioms MlDsaNttExtractedProof.montgomery_reduce_typed_range
#print axioms MlDsaNttExtractedProof.reduce32_typed_spec
#print axioms MlDsaNttExtractedProof.caddq_typed_spec
#print axioms MlDsaNttExtractedProof.freeze_typed_spec
#print axioms MlDsaNttExtractedProof.ct_butterfly_cong
#print axioms MlDsaNttExtractedProof.gs_butterfly_cong
#print axioms MlDsaNttExtractedProof.ct_butterfly_no_overflow
#print axioms MlDsaNttExtractedProof.power_high_typed_eq
#print axioms MlDsaNttExtractedProof.power_high_typed_range
#print axioms MlDsaNttExtractedProof.power_low_typed_eq
#print axioms MlDsaNttExtractedProof.power2_round_typed_spec
#print axioms MlDsaNttExtractedProof.high_modulus_typed_44
#print axioms MlDsaNttExtractedProof.high_modulus_typed_65
#print axioms MlDsaNttExtractedProof.raw_high_typed_eq_44
#print axioms MlDsaNttExtractedProof.raw_high_typed_eq_65
#print axioms MlDsaNttExtractedProof.high_bits_typed_spec_44
#print axioms MlDsaNttExtractedProof.high_bits_typed_spec_65
#print axioms MlDsaNttExtractedProof.low_bits_typed_spec_44
#print axioms MlDsaNttExtractedProof.low_bits_typed_spec_65
#print axioms MlDsaNttExtractedProof.decompose_typed_wrap_44
#print axioms MlDsaNttExtractedProof.decompose_typed_wrap_65
#print axioms MlDsaNttExtractedProof.decompose_typed_spec_44
#print axioms MlDsaNttExtractedProof.decompose_typed_spec_65
#print axioms MlDsaNttExtractedProof.make_hint_typed_spec
#print axioms MlDsaNttExtractedProof.make_hint_typed_bit
#print axioms MlDsaNttExtractedProof.use_hint_typed_zero_44
#print axioms MlDsaNttExtractedProof.use_hint_typed_zero_65
#print axioms MlDsaNttExtractedProof.use_hint_make_hint_roundtrip_44
#print axioms MlDsaNttExtractedProof.use_hint_make_hint_roundtrip_65
#print axioms MlDsaNttExtractedProof.norm_step_typed_spec
#print axioms MlDsaNttExtractedProof.reject_combine_typed_spec
#print axioms MlDsaNttExtractedProof.reject_combine_typed_accept_iff
#print axioms MlDsaNttExtractedProof.mldsa_q_aval
#print axioms MlDsaNttExtractedProof.sign_mask_aval
#print axioms MlDsaNttExtractedProof.eq_mask_aval
#print axioms MlDsaNttExtractedProof.select_mask_aval
#print axioms MlDsaNttExtractedProof.signed32_aval
#print axioms MlDsaNttExtractedProof.montgomery_reduce_aval
#print axioms MlDsaNttExtractedProof.reduce32_aval
#print axioms MlDsaNttExtractedProof.caddq_aval
#print axioms MlDsaNttExtractedProof.freeze_aval
#print axioms MlDsaNttExtractedProof.power_high_aval
#print axioms MlDsaNttExtractedProof.power_low_aval
#print axioms MlDsaNttExtractedProof.power2_round_aval
#print axioms MlDsaNttExtractedProof.high_modulus_aval
#print axioms MlDsaNttExtractedProof.raw_high_aval
#print axioms MlDsaNttExtractedProof.high_bits_aval
#print axioms MlDsaNttExtractedProof.low_bits_aval
#print axioms MlDsaNttExtractedProof.decompose_aval
#print axioms MlDsaNttExtractedProof.make_hint_aval
#print axioms MlDsaNttExtractedProof.use_hint_aval
#print axioms MlDsaNttExtractedProof.norm_step_aval
#print axioms MlDsaNttExtractedProof.reject_combine_aval
