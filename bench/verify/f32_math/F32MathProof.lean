-- @alien-proof: proof-of-extracted
/-
  F32MathProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 sorryAx, 0 custom axioms)
  formal proofs for the shared production Ziv midpoint filter and correctly-rounded binary32
  rounding macros in `lib/f32_math.aln` (mechanically extracted into `F32MathExtracted.lean`).

  Attribution: Clean-room architecture inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0) and CORE-MATH / Ziv's strategy.

  Soundness contract (explicit):
  Every rounding soundness and dual-body refinement theorem below is **conditional** on the
  per-kernel approximation error bound `|approx - exact| <= err` (i.e., `approx - err <= exact`
  and `exact <= approx + err` in units of binade-`k` binary64 ULPs). The Lean proofs establish
  that whenever that error bound holds and the shared production Ziv guard accepts, fast-path
  binary32 RNE rounding agrees identically with exact multi-binade IEEE-754 binary32 RNE
  (including lower-binade ULP halving at `2^k - 2^(k-25)` and upper-binade doubling at `2^(k+1)`),
  and otherwise control unconditionally transfers to the exact fallback.

  Verified public theorems (all proved directly on the 12 mechanically extracted `AVal` roots):
  1. `ziv_exp_bits_eq`, `ziv_normal_exp_iff`, `ziv_scalar_exp_iff`:
     Exact characterization of the shared production `u64` exponent extractor `(b >> 52) & 2047`
     and unsigned range guards `(e - 897) < 254` (`ziv-raw`) and `(e - 897) < 253` (`ziv-ret`).
  2. `ziv_binade_safe_err_iff`, `ziv_low_safe_rejects_invalid_err`, `ziv_low_safe_iff`,
     `ziv_low_safe_full_iff`, `ziv_safe_iff`, `ziv_safe_scalar_iff`, `ziv_raw_bits_ok_iff`:
     Tightened `0 <= err < 2^27` (`Q27`) lower-binade error bound and exact iff characterization
     of the shared 3-instruction `u64` Ziv midpoint filter
     `((b + (2^28 + err)) & (2^29 - 1)) > 2 * err` on both low 29 bits and full 64-bit IEEE-754 words.
  3. `ziv_round_bits_exact`, `ziv_fast_sig_eq_rne`:
     Exact characterization of the shared 3-instruction GPR RNE rounding `(b + 2^28) & ~0x1FFFFFFF`
     and significand rounding `ziv-round-fast-sig`.
  4. `ziv_rounding_soundness`, `ziv_rounding_soundness_across_binades`:
     Conditional on `|approx - exact| <= err`, proves single-binade AND full 3-binade
     (lower binade `2^k - Q27`, current binade `k`, upper binade `2^(k+1) + G29`) RNE soundness.
  5. `ziv_scalar_bits_no_overflow`, `ziv_scalar_bits_select_refines_rne`,
     `ziv_dual_select_refines_rne_across_binades`, `ziv_dual_select_subnormal_uses_fallback`:
     No-overflow preservation (never carries `exp <= 1149` into `1151`, preserves sign bit, zeroes
     all 29 low bits) and end-to-end dual-body refinement directly on the extracted production
     `ziv-scalar-bits-select` and `ziv-dual-select` roots.
-/

import AlienPrelude
import AlienTypedPrelude
import F32MathExtracted

namespace F32MathProof

open AlienPrelude
open F32MathExtracted

set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Constants, Multi-Binade RNE Model & Kernel-Only `aFx`/`aU64` Lemmas -/

/-- Number of guard bits between IEEE-754 binary64 (52 mantissa bits) and binary32 (23 mantissa bits): `2^29`. -/
abbrev G29 : Int := 536870912

/-- Halfway midpoint of the 29 guard bits: `2^28`. -/
abbrev H28 : Int := 268435456

/-- Lower-binade midpoint safety limit: `2^27` (`2^k - 2^(k-25)` in binade-`k` f64 ULPs). -/
abbrev Q27 : Int := 134217728

/-- Bitmask for the low 29 guard bits: `2^29 - 1`. -/
abbrev M29 : Int := 536870911

/-- Implicit leading-one significand at the base of binade `k`: `2^52 = 2^23 * 2^29`. -/
abbrev B52 : Int := 4503599627370496

/-- Upper-binade base significand `2 * 2^52 = 2^53 = 2^24 * 2^29`. -/
abbrev B53 : Int := 9007199254740992

/-- `2^63`: sign bit position of an IEEE-754 binary64 word. -/
abbrev P63 : Int := 9223372036854775808

/-- `2^64`: modulus of 64-bit unsigned arithmetic (`aU64Mod`). -/
abbrev P64 : Int := 18446744073709551616

/-- Rounding mask `2^64 - 2^29 = 0xFFFFFFFFE0000000` clearing the 29 low binary64 mantissa bits. -/
abbrev MASK_HI35 : Int := 18446744073172680704

/-- Canonical IEEE-754 Round-to-Nearest-Even of non-negative integer significand `x` on a uniform `2^29` lattice. -/
def roundNearestEven (x : Int) : Int :=
  let q := x / G29
  let r := x % G29
  if r < H28 then q
  else if r > H28 then q + 1
  else if q % 2 == 0 then q else q + 1

/-- Multi-binade IEEE-754 Round-to-Nearest-Even around normal binade `k` (`[B52, B53)` in units of binade-`k` f64 ULPs).
    - Below `B52` (binade `k-1`), binary32 ULP halves to `H28 = 2^28`, so the midpoint just below `2^k` sits at
      `B52 - Q27`: values strictly in `(B52 - Q27, B52)` round up to `2^23` (`2^k`, even); values `<= B52 - Q27`
      round into binade `k-1` (`<= 2^23 - 1` here, strictly distinct from `2^23`).
    - In `[B52, B53)` (binade `k`), binary32 ULP is `G29 = 2^29`, using exact `roundNearestEven`.
    - Above `B53` (binade `k+1`), binary32 ULP doubles to `2 * G29`, so the midpoint just above `2^(k+1)` sits at
      `B53 + G29`: values in `[B53, B53 + G29)` round down to `2^24` (`2^(k+1)`, even); values `>= B53 + G29`
      round strictly above `2^24`. -/
def roundNearestEvenBinade (x : Int) : Int :=
  if x < B52 then
    if x > B52 - Q27 then 8388608
    else 8388607
  else if x < B53 then
    roundNearestEven x
  else
    if x < B53 + G29 then 16777216
    else 16777217

private theorem wrap_of_bounds {n : Int} (h1 : -aFxHalf ≤ n) (h2 : n < aFxHalf) : aFxWrap n = n := by
  simp only [aFxWrap, aFxModVal, aFxHalf] at *
  by_cases hn : 0 ≤ n
  · have hm : Int.emod n 2305843009213693952 = n := Int.emod_eq_of_lt hn (by omega)
    rw [hm]; split <;> omega
  · have hm : Int.emod n 2305843009213693952 = n + 2305843009213693952 := by
      show n % 2305843009213693952 = n + 2305843009213693952
      omega
    rw [hm]; split <;> omega

private theorem wrap_nonneg_small {x : Int} (h0 : 0 ≤ x) (h1 : x < aFxHalf) : aFxWrap x = x :=
  wrap_of_bounds (by simp only [aFxHalf]; omega) h1

private theorem isFix_of_bounds {n : Int} (h1 : -aFxHalf ≤ n) (h2 : n < aFxHalf) : aIsFix n = true := by
  unfold aIsFix aFxHalf at *
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  omega

private theorem in61_of_bounds {n : Int} (h1 : -aFxHalf ≤ n) (h2 : n < aFxHalf) :
    aIn61 (AVal.int n) = true := by
  unfold aIn61 aFxHalf at *
  simp only [decide_eq_true_eq]
  omega

private theorem isFix61_of_bounds {n : Int} (h1 : -aFxHalf ≤ n) (h2 : n < aFxHalf) :
    aIsFix61 (AVal.int n) = aBool true := by
  unfold aIsFix61 aFxHalf at *
  dsimp only
  have h : -1152921504606846976 ≤ n ∧ n ≤ 1152921504606846975 := by omega
  simp [h, aBool]

private theorem u64OfInt_toNat (n : Int) :
    (aU64OfInt n).toNat = (Int.emod n P64).toNat := by
  unfold aU64OfInt aU64Mod P64
  have hlt : (Int.emod n 18446744073709551616).toNat < 2 ^ 64 := by
    have h0 : 0 ≤ n % 18446744073709551616 := Int.emod_nonneg n (by omega)
    have h1 : n % 18446744073709551616 < 18446744073709551616 := Int.emod_lt_of_pos n (by omega)
    change (n % 18446744073709551616).toNat < 2 ^ 64
    omega
  rw [UInt64.toNat_ofNat_of_lt' hlt]

private theorem u64OfInt_toNat_of_range {n : Int} (h0 : 0 ≤ n) (h1 : n < P64) :
    (aU64OfInt n).toNat = n.toNat := by
  rw [u64OfInt_toNat]
  have hm : Int.emod n P64 = n := Int.emod_eq_of_lt h0 h1
  rw [hm]

private theorem u64OfInt_intCast {n : Int} (h0 : 0 ≤ n) (h1 : n < P64) :
    ((aU64OfInt n).toNat : Int) = n := by
  rw [u64OfInt_toNat_of_range h0 h1]
  exact Int.toNat_of_nonneg h0

private theorem u64_add_val (a b : Int) :
    aU64Add (AVal.int a) (AVal.int b) = AVal.int ((a + b) % P64) := by
  unfold aU64Add aU64Val
  dsimp only
  congr 1
  rw [UInt64.toNat_add, u64OfInt_toNat, u64OfInt_toNat]
  have hp : (UInt64.size : Int) = P64 := by decide
  have ha0 : 0 ≤ a % P64 := Int.emod_nonneg a (by unfold P64; omega)
  have hb0 : 0 ≤ b % P64 := Int.emod_nonneg b (by unfold P64; omega)
  have h1 : (((a % P64).toNat + (b % P64).toNat) % UInt64.size : Nat) =
      ((((a % P64).toNat + (b % P64).toNat : Nat) : Int) % (UInt64.size : Int)).toNat := by
    omega
  have ha : ((a % P64).toNat : Int) = a % P64 := Int.toNat_of_nonneg ha0
  have hb : ((b % P64).toNat : Int) = b % P64 := Int.toNat_of_nonneg hb0
  have hmod : (a % P64 + b % P64) % P64 = (a + b) % P64 := by
    rw [← Int.add_emod]
  have hnat : ((a % P64).toNat + (b % P64).toNat) % UInt64.size = ((a + b) % P64).toNat := by
    rw [h1, Int.natCast_add, ha, hb, hp, hmod]
  change ((Int.ofNat (((a % P64).toNat + (b % P64).toNat) % UInt64.size)) : Int) = (a + b) % P64
  rw [hnat, Int.ofNat_eq_natCast]
  exact Int.toNat_of_nonneg (Int.emod_nonneg (a + b) (by unfold P64; omega))

private theorem u64_sub_val (a b : Int) :
    aU64Sub (AVal.int a) (AVal.int b) = AVal.int ((a - b) % P64) := by
  unfold aU64Sub aU64Val
  dsimp only
  congr 1
  rw [UInt64.toNat_sub, u64OfInt_toNat, u64OfInt_toNat]
  have hp : (UInt64.size : Int) = P64 := by decide
  have ha0 : 0 ≤ a % P64 := Int.emod_nonneg a (by unfold P64; omega)
  have hb0 : 0 ≤ b % P64 := Int.emod_nonneg b (by unfold P64; omega)
  have hb1 : b % P64 < P64 := Int.emod_lt_of_pos b (by unfold P64; omega)
  have ha : ((a % P64).toNat : Int) = a % P64 := Int.toNat_of_nonneg ha0
  have hb : ((b % P64).toNat : Int) = b % P64 := Int.toNat_of_nonneg hb0
  have hsub : (UInt64.size - (b % P64).toNat + (a % P64).toNat) % UInt64.size =
      ((a - b) % P64).toNat := by
    have hz : (((UInt64.size - (b % P64).toNat + (a % P64).toNat) % UInt64.size : Nat) : Int) =
        ((a - b) % P64) := by
      have hle : (b % P64).toNat ≤ UInt64.size := by omega
      rw [Int.natCast_emod, Int.natCast_add, Int.natCast_sub hle, ha, hb, hp]
      have : (P64 - b % P64 + a % P64) % P64 = (a % P64 - b % P64) % P64 := by
        unfold P64; omega
      rw [this, ← Int.sub_emod]
    omega
  change Int.ofNat ((UInt64.size - (b % P64).toNat + (a % P64).toNat) % UInt64.size) = (a - b) % P64
  rw [hsub, Int.ofNat_eq_natCast]
  exact Int.toNat_of_nonneg (Int.emod_nonneg (a - b) (by unfold P64; omega))

private theorem u64_and_mask29 (a : Int) :
    aU64And (AVal.int a) (AVal.int M29) = AVal.int (a % G29) := by
  unfold aU64And aU64Val M29 G29
  dsimp only
  congr 1
  rw [UInt64.toNat_and, u64OfInt_toNat, u64OfInt_toNat_of_range (by omega) (by unfold P64; omega)]
  have hm : (536870911 : Int).toNat = 2 ^ 29 - 1 := by decide
  rw [hm, Nat.and_two_pow_sub_one_eq_mod]
  have hnat : ((Int.emod a P64).toNat % 2 ^ 29 : Nat) = (a % 536870912).toNat := by
    have ha0 : 0 ≤ a % P64 := Int.emod_nonneg a (by unfold P64; omega)
    have h50 : 0 ≤ a % 536870912 := Int.emod_nonneg a (by omega)
    have ha : ((a % P64).toNat : Int) = a % P64 := Int.toNat_of_nonneg ha0
    have hcast : (((a % P64).toNat % 2 ^ 29 : Nat) : Int) = a % 536870912 := by
      rw [Int.natCast_emod, ha]
      have hp : ((2 ^ 29 : Nat) : Int) = 536870912 := by decide
      rw [hp]; unfold P64; omega
    change ((a % P64).toNat % 2 ^ 29 : Nat) = (a % 536870912).toNat
    omega
  change Int.ofNat ((Int.emod a P64).toNat % 2 ^ 29) = a % 536870912
  rw [hnat, Int.ofNat_eq_natCast]
  exact Int.toNat_of_nonneg (Int.emod_nonneg a (by omega))

private theorem u64_and_mask11 (a : Int) :
    aU64And (AVal.int a) (AVal.int 2047) = AVal.int (a % 2048) := by
  unfold aU64And aU64Val
  dsimp only
  congr 1
  rw [UInt64.toNat_and, u64OfInt_toNat, u64OfInt_toNat_of_range (by omega) (by unfold P64; omega)]
  have hm : (2047 : Int).toNat = 2 ^ 11 - 1 := by decide
  rw [hm, Nat.and_two_pow_sub_one_eq_mod]
  have hnat : ((Int.emod a P64).toNat % 2 ^ 11 : Nat) = (a % 2048).toNat := by
    have ha0 : 0 ≤ a % P64 := Int.emod_nonneg a (by unfold P64; omega)
    have h20 : 0 ≤ a % 2048 := Int.emod_nonneg a (by omega)
    have ha : ((a % P64).toNat : Int) = a % P64 := Int.toNat_of_nonneg ha0
    have hcast : (((a % P64).toNat % 2 ^ 11 : Nat) : Int) = a % 2048 := by
      rw [Int.natCast_emod, ha]
      have hp : ((2 ^ 11 : Nat) : Int) = 2048 := by decide
      rw [hp]; unfold P64; omega
    change ((a % P64).toNat % 2 ^ 11 : Nat) = (a % 2048).toNat
    omega
  change Int.ofNat ((Int.emod a P64).toNat % 2 ^ 11) = a % 2048
  rw [hnat, Int.ofNat_eq_natCast]
  exact Int.toNat_of_nonneg (Int.emod_nonneg a (by omega))

private theorem u64_shr_val {a : Int} (h0 : 0 ≤ a) (h1 : a < P64) (k : Nat) (hk : k < 64) :
    aU64Shr (AVal.int a) (AVal.int (k : Int)) = AVal.int (a / ((2 : Int) ^ k)) := by
  unfold aU64Shr aU64Val
  dsimp only
  congr 1
  rw [UInt64.toNat_shiftRight, u64OfInt_toNat_of_range h0 h1]
  have hkmod : (aU64OfInt (k : Int) &&& (63 : UInt64)).toNat % 64 = k := by
    rw [UInt64.toNat_and, u64OfInt_toNat_of_range (by omega) (by unfold P64; omega)]
    have h63 : (63 : UInt64).toNat = 2 ^ 6 - 1 := by decide
    have hkt : ((k : Int).toNat : Nat) = k := by omega
    rw [h63, hkt, Nat.and_two_pow_sub_one_eq_mod, Nat.mod_eq_of_lt (by omega), Nat.mod_eq_of_lt hk]
  rw [hkmod, Nat.shiftRight_eq_div_pow]
  change ((a.toNat / 2 ^ k : Nat) : Int) = a / ((2 : Int) ^ k)
  rw [Int.natCast_ediv, Int.toNat_of_nonneg h0, Int.natCast_pow]; rfl

private theorem u64_and_mask_hi35 {a : Int} (h0 : 0 ≤ a) (h1 : a < P64) :
    aU64And (AVal.int a) (AVal.int MASK_HI35) = AVal.int ((a / G29) * G29) := by
  unfold aU64And aU64Val MASK_HI35 G29
  dsimp only
  congr 1
  have hba : (aU64OfInt a &&& aU64OfInt 18446744073172680704).toNat = (a.toNat / 2 ^ 29) * 2 ^ 29 := by
    rw [UInt64.toNat_and, u64OfInt_toNat_of_range h0 h1,
        u64OfInt_toNat_of_range (by omega) (by unfold P64; omega)]
    apply Nat.eq_of_testBit_eq
    intro i
    rw [Nat.testBit_and]
    by_cases hi : i < 29
    · have hm : ((18446744073172680704 : Int).toNat).testBit i = false := by
        have hval : (18446744073172680704 : Int).toNat = (2 ^ 35 - 1) * 2 ^ 29 := by decide
        rw [hval, Nat.mul_comm, Nat.testBit_two_pow_mul]
        have : ¬ (29 ≤ i) := by omega
        simp [this]
      rw [hm, Bool.and_false, Nat.mul_comm, Nat.testBit_two_pow_mul]
      have : ¬ (29 ≤ i) := by omega
      simp [this]
    · by_cases hi64 : i < 64
      · have hm : ((18446744073172680704 : Int).toNat).testBit i = true := by
          have hval : (18446744073172680704 : Int).toNat = (2 ^ 35 - 1) * 2 ^ 29 := by decide
          rw [hval, Nat.mul_comm, Nat.testBit_two_pow_mul]
          have hge : 29 ≤ i := by omega
          simp only [hge, decide_true, Bool.true_and]
          rw [Nat.testBit_two_pow_sub_one]
          exact decide_eq_true (by omega)
        rw [hm, Bool.and_true, Nat.mul_comm, Nat.testBit_two_pow_mul]
        have hge : 29 ≤ i := by omega
        simp only [hge, decide_true, Bool.true_and]
        rw [Nat.testBit_div_two_pow]
        have : i - 29 + 29 = i := by omega
        rw [this]
      · have ha64 : a.toNat < 2 ^ i := by
          have : a.toNat < 2 ^ 64 := by unfold P64 at h1; omega
          have hp : 2 ^ 64 ≤ 2 ^ i := Nat.pow_le_pow_right (by omega) (by omega)
          omega
        have hmul64 : (a.toNat / 2 ^ 29) * 2 ^ 29 < 2 ^ i := by
          have hle : (a.toNat / 2 ^ 29) * 2 ^ 29 ≤ a.toNat := Nat.div_mul_le_self _ _
          omega
        rw [Nat.testBit_lt_two_pow ha64, Bool.false_and, Nat.testBit_lt_two_pow hmul64]
  rw [hba]
  change (((a.toNat / 2 ^ 29) * 2 ^ 29 : Nat) : Int) = (a / 536870912) * 536870912
  rw [Int.natCast_mul, Int.natCast_ediv, Int.toNat_of_nonneg h0]
  have hp : ((2 ^ 29 : Nat) : Int) = 536870912 := by decide
  rw [hp]

private theorem u64_lt_iff {a b : Int} (ha0 : 0 ≤ a) (ha1 : a < P64) (hb0 : 0 ≤ b) (hb1 : b < P64) :
    aU64Lt (AVal.int a) (AVal.int b) = aBool (decide (a < b)) := by
  unfold aU64Lt
  dsimp only
  rw [u64OfInt_toNat_of_range ha0 ha1, u64OfInt_toNat_of_range hb0 hb1]
  have h : (a.toNat < b.toNat) ↔ (a < b) := by omega
  simp [h]

private theorem u64_gt_iff {a b : Int} (ha0 : 0 ≤ a) (ha1 : a < P64) (hb0 : 0 ≤ b) (hb1 : b < P64) :
    aU64Gt (AVal.int a) (AVal.int b) = aBool (decide (a > b)) := by
  unfold aU64Gt
  dsimp only
  rw [u64OfInt_toNat_of_range ha0 ha1, u64OfInt_toNat_of_range hb0 hb1]
  have h : (a.toNat > b.toNat) ↔ (a > b) := by omega
  simp [h]

private theorem aBool_eq_true_iff (b : Bool) : aBool b = aBool true ↔ b = true := by
  cases b <;> simp [aBool]

private theorem aBool_eq_false_iff (b : Bool) : aBool b = AVal.nil ↔ b = false := by
  cases b <;> simp [aBool]

private theorem aFxAnd_mask29_nonneg {x : Int} (h0 : 0 ≤ x) (h1 : x < aFxHalf) :
    aFxAndInt x M29 = x % G29 := by
  unfold aFxAndInt M29 G29
  have hmod_x : Int.emod x aFxModVal = x :=
    Int.emod_eq_of_lt h0 (by simp only [aFxModVal, aFxHalf] at *; omega)
  have hmod_m : Int.emod 536870911 aFxModVal = 536870911 := by decide
  rw [hmod_x, hmod_m]
  have hto : (536870911 : Int).toNat = 2 ^ 29 - 1 := by decide
  rw [hto, Nat.and_two_pow_sub_one_eq_mod, Int.ofNat_eq_natCast]
  have hlt : ((x.toNat % 2 ^ 29 : Nat) : Int) < aFxHalf := by
    have : x.toNat % 2 ^ 29 < 2 ^ 29 := Nat.mod_lt _ (by decide)
    simp only [aFxHalf]; omega
  rw [wrap_nonneg_small (Int.natCast_nonneg _) hlt]
  have hnat : (x.toNat : Int) = x := Int.toNat_of_nonneg h0
  have hpow : ((2 ^ 29 : Nat) : Int) = 536870912 := by decide
  rw [Int.natCast_emod, hnat, hpow]

/-! ## Section 2: Shared Production Exponent & Bit Extraction Theorems -/

/-- Exact characterization of shared production `ziv-exp-bits-expr` (`(b >> 52) & 2047`) on any 64-bit word. -/
theorem ziv_exp_bits_eq [AValModel] (b : Int) (hb0 : 0 ≤ b) (hb1 : b < P64) :
    f32_math_ziv_exp_bits (AVal.int b) = AVal.int ((b / B52) % 2048) := by
  unfold f32_math_ziv_exp_bits
  have hshr : aU64Shr (AVal.int b) (AVal.int 52) = AVal.int (b / B52) := by
    have h := u64_shr_val hb0 hb1 52 (by omega)
    have hp : ((2 : Int) ^ (52 : Nat)) = B52 := by decide
    rw [hp] at h; exact h
  simp only [aIsInt, aGuardTy, ↓reduceIte, hshr, u64_and_mask11]

/-- Exact iff characterization of shared production `ziv-normal-exp?` (`(exp - 897) mod 2^64 < 254`, used in `ziv-raw`). -/
theorem ziv_normal_exp_iff [AValModel] (exp : Int) (hlo : -aFxHalf ≤ exp) (hhi : exp < aFxHalf) :
    f32_math_ziv_normal_exp_p (AVal.int exp) = aBool true ↔ (897 ≤ exp ∧ exp ≤ 1150) := by
  unfold f32_math_ziv_normal_exp_p
  rw [in61_of_bounds hlo hhi]
  simp only [aGuard, ↓reduceIte, u64_sub_val]
  have h0 : 0 ≤ (exp - 897) % P64 := Int.emod_nonneg _ (by unfold P64; omega)
  have h1 : (exp - 897) % P64 < P64 := Int.emod_lt_of_pos _ (by unfold P64; omega)
  rw [u64_lt_iff h0 h1 (by omega) (by unfold P64; omega), aBool_eq_true_iff, decide_eq_true_eq]
  unfold aFxHalf P64 at *
  omega

/-- Exact iff characterization of shared production `ziv-scalar-exp?` (`(exp - 897) mod 2^64 < 253`, used in `ziv-ret`). -/
theorem ziv_scalar_exp_iff [AValModel] (exp : Int) (hlo : -aFxHalf ≤ exp) (hhi : exp < aFxHalf) :
    f32_math_ziv_scalar_exp_p (AVal.int exp) = aBool true ↔ (897 ≤ exp ∧ exp ≤ 1149) := by
  unfold f32_math_ziv_scalar_exp_p
  rw [in61_of_bounds hlo hhi]
  simp only [aGuard, ↓reduceIte, u64_sub_val]
  have h0 : 0 ≤ (exp - 897) % P64 := Int.emod_nonneg _ (by unfold P64; omega)
  have h1 : (exp - 897) % P64 < P64 := Int.emod_lt_of_pos _ (by unfold P64; omega)
  rw [u64_lt_iff h0 h1 (by omega) (by unfold P64; omega), aBool_eq_true_iff, decide_eq_true_eq]
  unfold aFxHalf P64 at *
  omega

/-! ## Section 3: Lower-Binade Error Bound & 3-Instruction Production Midpoint Filter -/

/-- Exact iff characterization of `ziv-binade-safe-err?` (`0 <= err < 2^27 = Q27`). -/
theorem ziv_binade_safe_err_iff (err : Int) (hlo : -aFxHalf ≤ err) (hhi : err < aFxHalf) :
    f32_math_ziv_binade_safe_err_p_typed err = true ↔ (0 ≤ err ∧ err < Q27) := by
  unfold f32_math_ziv_binade_safe_err_p_typed Q27
  have hwe : aFxWrap err = err := wrap_of_bounds hlo hhi
  have hw0 : aFxWrap 0 = 0 := wrap_nonneg_small (by omega) (by simp only [aFxHalf]; omega)
  have hwq : aFxWrap 134217728 = 134217728 := wrap_nonneg_small (by omega) (by simp only [aFxHalf]; omega)
  rw [hwe, hw0, hwq]
  simp only [Bool.and_eq_true, decide_eq_true_eq]

private theorem binade_safe_aval_eq [AValModel] (err : Int) (hlo : -aFxHalf ≤ err) (hhi : err < aFxHalf) :
    f32_math_ziv_binade_safe_err_p (AVal.int err) = aBool (decide (0 ≤ err ∧ err < Q27)) := by
  unfold f32_math_ziv_binade_safe_err_p Q27
  rw [in61_of_bounds hlo hhi]
  have hfe : aIsFix err = true := isFix_of_bounds hlo hhi
  have hf0 : aIsFix 0 = true := by decide
  have hfq : aIsFix 134217728 = true := by decide
  simp only [aGuard, aFxGe, aFxLt, hfe, hf0, hfq, Bool.and_self, ↓reduceIte]
  by_cases h0 : 0 ≤ err
  · have hge : decide (err ≥ 0) = true := decide_eq_true (by omega)
    simp only [hge, aBool, aTruth, ↓reduceIte]
    by_cases h1 : err < 134217728
    · have hlt : decide (err < 134217728) = true := decide_eq_true h1
      have hboth : decide (0 ≤ err ∧ err < 134217728) = true := decide_eq_true ⟨h0, h1⟩
      simp [hlt, hboth]
    · have hlt : decide (err < 134217728) = false := decide_eq_false h1
      have hboth : decide (0 ≤ err ∧ err < 134217728) = false := decide_eq_false (by omega)
      simp [hlt, hboth]
  · have hge : decide (err ≥ 0) = false := decide_eq_false (by omega)
    have hboth : decide (0 ≤ err ∧ err < 134217728) = false := decide_eq_false (by omega)
    simp [hge, hboth, aBool, aTruth]

private theorem u64_low_ok_eval (b err : Int) (herr0 : 0 ≤ err) (herr1 : err < Q27) :
    aU64Gt (aU64And (aU64Add (AVal.int b) (aU64Add (AVal.int H28) (AVal.int err))) (AVal.int M29))
           (aU64Add (AVal.int err) (AVal.int err)) =
      aBool (decide ((b % G29) < H28 - err ∨ (b % G29) > H28 + err)) := by
  rw [u64_add_val H28 err, u64_add_val b _, u64_and_mask29, u64_add_val err err]
  have hm1 : (H28 + err) % P64 = H28 + err := Int.emod_eq_of_lt (by unfold H28; omega) (by unfold H28 Q27 P64 at *; omega)
  have hm2 : (err + err) % P64 = err + err := Int.emod_eq_of_lt (by omega) (by unfold Q27 P64 at *; omega)
  rw [hm1, hm2]
  have hmod_eq : ((b + (H28 + err)) % P64) % G29 = ((b % G29) + (H28 + err)) % G29 := by
    unfold P64 G29; omega
  rw [hmod_eq]
  have hl0 : 0 ≤ ((b % G29) + (H28 + err)) % G29 := Int.emod_nonneg _ (by unfold G29; omega)
  have hl1 : ((b % G29) + (H28 + err)) % G29 < P64 := by
    have := Int.emod_lt_of_pos ((b % G29) + (H28 + err)) (by unfold G29; omega : (0 : Int) < G29)
    unfold G29 P64 at *; omega
  rw [u64_gt_iff hl0 hl1 (by omega) (by unfold Q27 P64 at *; omega)]
  congr 1
  apply decide_eq_decide.mpr
  have hr0 : 0 ≤ b % G29 := Int.emod_nonneg b (by unfold G29; omega)
  have hr1 : b % G29 < G29 := Int.emod_lt_of_pos b (by unfold G29; omega)
  unfold G29 H28 Q27 at *; omega

/-- Invalid error bounds (`err < 0` or `err >= 2^27`, which would allow crossing the lower-binade midpoint
    `2^k - 2^(k-25)`) are always rejected fail-closed by `ziv-low-safe?`. -/
theorem ziv_low_safe_rejects_invalid_err [AValModel] (low29 err : Int)
    (hl0 : -aFxHalf ≤ low29) (hl1 : low29 < aFxHalf)
    (hlo : -aFxHalf ≤ err) (hhi : err < aFxHalf)
    (hbad : err < 0 ∨ err ≥ Q27) :
    f32_math_ziv_low_safe_p (AVal.int low29) (AVal.int err) = AVal.nil := by
  unfold f32_math_ziv_low_safe_p
  rw [in61_of_bounds hl0 hl1, in61_of_bounds hlo hhi, binade_safe_aval_eq err hlo hhi]
  have hdec : decide (0 ≤ err ∧ err < Q27) = false := decide_eq_false (by omega)
  simp [aGuard, hdec, aBool, aTruth]

/-- Core arithmetic identity of the shared 3-instruction production filter `ziv-low-ok-expr`:
    for `0 <= low29 < 2^29` and `0 <= err < 2^27`, `ziv-low-safe?` holds iff `low29` lies strictly outside
    `[2^28 - err, 2^28 + err]`. -/
theorem ziv_low_safe_iff [AValModel] (low29 err : Int)
    (hlow0 : 0 ≤ low29) (hlow1 : low29 < G29)
    (herr0 : 0 ≤ err) (herr1 : err < Q27) :
    f32_math_ziv_low_safe_p (AVal.int low29) (AVal.int err) = aBool true ↔
      (low29 < H28 - err ∨ low29 > H28 + err) := by
  unfold f32_math_ziv_low_safe_p
  have hl_lo : -aFxHalf ≤ low29 := by simp only [aFxHalf]; omega
  have hl_hi : low29 < aFxHalf := by simp only [aFxHalf, G29] at *; omega
  have he_lo : -aFxHalf ≤ err := by simp only [aFxHalf]; omega
  have he_hi : err < aFxHalf := by simp only [aFxHalf, Q27] at *; omega
  rw [in61_of_bounds hl_lo hl_hi, in61_of_bounds he_lo he_hi, binade_safe_aval_eq err he_lo he_hi]
  have hdec : decide (0 ≤ err ∧ err < Q27) = true := decide_eq_true ⟨herr0, herr1⟩
  simp only [aGuard, hdec, aBool, aTruth, ↓reduceIte]
  have hlow_eq := u64_low_ok_eval low29 err herr0 herr1
  have hmod : low29 % G29 = low29 := Int.emod_eq_of_lt hlow0 hlow1
  rw [hmod] at hlow_eq
  change aU64Gt (aU64And (aU64Add (AVal.int low29) (aU64Add (AVal.int H28) (AVal.int err))) (AVal.int M29))
         (aU64Add (AVal.int err) (AVal.int err)) = aBool true ↔ _
  rw [hlow_eq, aBool_eq_true_iff, decide_eq_true_eq]

/-- Full characterization of `ziv-low-safe?` including lower-binade error-bound validity `0 <= err < 2^27`. -/
theorem ziv_low_safe_full_iff [AValModel] (low29 err : Int)
    (hlow0 : 0 ≤ low29) (hlow1 : low29 < G29)
    (hlo : -aFxHalf ≤ err) (hhi : err < aFxHalf) :
    f32_math_ziv_low_safe_p (AVal.int low29) (AVal.int err) = aBool true ↔
      (0 ≤ err ∧ err < Q27 ∧ (low29 < H28 - err ∨ low29 > H28 + err)) := by
  by_cases hvalid : 0 ≤ err ∧ err < Q27
  · rw [ziv_low_safe_iff low29 err hlow0 hlow1 hvalid.1 hvalid.2]
    exact ⟨fun h => ⟨hvalid.1, hvalid.2, h⟩, fun h => h.2.2⟩
  · have hbad : err < 0 ∨ err ≥ Q27 := by omega
    rw [ziv_low_safe_rejects_invalid_err low29 err (by simp only [aFxHalf]; omega)
          (by simp only [aFxHalf, G29] at *; omega) hlo hhi hbad]
    constructor
    · intro h; simp [aBool] at h
    · intro h; omega

/-- Exact characterization of combined `ziv-safe?`. -/
theorem ziv_safe_iff [AValModel] (exp low29 err : Int)
    (helo : -aFxHalf ≤ exp) (hehi : exp < aFxHalf)
    (hlow0 : 0 ≤ low29) (hlow1 : low29 < G29)
    (herrlo : -aFxHalf ≤ err) (herrhi : err < aFxHalf) :
    f32_math_ziv_safe_p (AVal.int exp) (AVal.int low29) (AVal.int err) = aBool true ↔
      (897 ≤ exp ∧ exp ≤ 1150 ∧ 0 ≤ err ∧ err < Q27 ∧ (low29 < H28 - err ∨ low29 > H28 + err)) := by
  unfold f32_math_ziv_safe_p
  rw [in61_of_bounds helo hehi,
      in61_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf, G29] at *; omega),
      in61_of_bounds herrlo herrhi]
  simp only [aGuard, ↓reduceIte]
  by_cases he : 897 ≤ exp ∧ exp ≤ 1150
  · have hne : f32_math_ziv_normal_exp_p (AVal.int exp) = aBool true :=
      (ziv_normal_exp_iff exp helo hehi).mpr he
    rw [hne]
    simp only [aBool, aTruth, ↓reduceIte]
    change f32_math_ziv_low_safe_p (AVal.int low29) (AVal.int err) = aBool true ↔ _
    rw [ziv_low_safe_full_iff low29 err hlow0 hlow1 herrlo herrhi]
    exact ⟨fun h => ⟨he.1, he.2, h⟩, fun h => h.2.2⟩
  · have hne : f32_math_ziv_normal_exp_p (AVal.int exp) = AVal.nil := by
      unfold f32_math_ziv_normal_exp_p
      rw [in61_of_bounds helo hehi]
      simp only [aGuard, ↓reduceIte, u64_sub_val]
      have h0 : 0 ≤ (exp - 897) % P64 := Int.emod_nonneg _ (by unfold P64; omega)
      have h1 : (exp - 897) % P64 < P64 := Int.emod_lt_of_pos _ (by unfold P64; omega)
      rw [u64_lt_iff h0 h1 (by omega) (by unfold P64; omega), aBool_eq_false_iff, decide_eq_false_iff_not]
      unfold aFxHalf P64 at *; omega
    rw [hne]
    simp only [aTruth, Bool.false_eq_true, ↓reduceIte]
    constructor
    · intro h; simp [aBool] at h
    · intro h; exact False.elim (he ⟨h.1, h.2.1⟩)

/-- Exact characterization of scalar `ziv-safe-scalar?` (`exp in [897, 1149]`, `err < Q27`). -/
theorem ziv_safe_scalar_iff [AValModel] (exp low29 err : Int)
    (helo : -aFxHalf ≤ exp) (hehi : exp < aFxHalf)
    (hlow0 : 0 ≤ low29) (hlow1 : low29 < G29)
    (herrlo : -aFxHalf ≤ err) (herrhi : err < aFxHalf) :
    f32_math_ziv_safe_scalar_p (AVal.int exp) (AVal.int low29) (AVal.int err) = aBool true ↔
      (897 ≤ exp ∧ exp ≤ 1149 ∧ 0 ≤ err ∧ err < Q27 ∧ (low29 < H28 - err ∨ low29 > H28 + err)) := by
  unfold f32_math_ziv_safe_scalar_p
  rw [in61_of_bounds helo hehi,
      in61_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf, G29] at *; omega),
      in61_of_bounds herrlo herrhi]
  simp only [aGuard, ↓reduceIte]
  by_cases he : 897 ≤ exp ∧ exp ≤ 1149
  · have hse : f32_math_ziv_scalar_exp_p (AVal.int exp) = aBool true :=
      (ziv_scalar_exp_iff exp helo hehi).mpr he
    rw [hse]
    simp only [aBool, aTruth, ↓reduceIte]
    change f32_math_ziv_low_safe_p (AVal.int low29) (AVal.int err) = aBool true ↔ _
    rw [ziv_low_safe_full_iff low29 err hlow0 hlow1 herrlo herrhi]
    exact ⟨fun h => ⟨he.1, he.2, h⟩, fun h => h.2.2⟩
  · have hse : f32_math_ziv_scalar_exp_p (AVal.int exp) = AVal.nil := by
      unfold f32_math_ziv_scalar_exp_p
      rw [in61_of_bounds helo hehi]
      simp only [aGuard, ↓reduceIte, u64_sub_val]
      have h0 : 0 ≤ (exp - 897) % P64 := Int.emod_nonneg _ (by unfold P64; omega)
      have h1 : (exp - 897) % P64 < P64 := Int.emod_lt_of_pos _ (by unfold P64; omega)
      rw [u64_lt_iff h0 h1 (by omega) (by unfold P64; omega), aBool_eq_false_iff, decide_eq_false_iff_not]
      unfold aFxHalf P64 at *; omega
    rw [hse]
    simp only [aTruth, Bool.false_eq_true, ↓reduceIte]
    constructor
    · intro h; simp [aBool] at h
    · intro h; exact False.elim (he ⟨h.1, h.2.1⟩)

/-- Exact characterization of the shared production batch guard `ziv-raw-bits-ok?` (`ziv-raw-ok-expr`)
    on any full 64-bit IEEE-754 word `b` (positive or negative). -/
theorem ziv_raw_bits_ok_iff [AValModel] (b err : Int)
    (hb0 : 0 ≤ b) (hb1 : b < P64)
    (herrlo : -aFxHalf ≤ err) (herrhi : err < aFxHalf) :
    f32_math_ziv_raw_bits_ok_p (AVal.int b) (AVal.int err) = aBool true ↔
      (897 ≤ (b / B52) % 2048 ∧ (b / B52) % 2048 ≤ 1150 ∧ 0 ≤ err ∧ err < Q27 ∧
        ((b % G29) < H28 - err ∨ (b % G29) > H28 + err)) := by
  unfold f32_math_ziv_raw_bits_ok_p
  rw [in61_of_bounds herrlo herrhi, binade_safe_aval_eq err herrlo herrhi]
  simp only [aIsInt, aGuardTy, aGuard, ↓reduceIte]
  by_cases herr : 0 ≤ err ∧ err < Q27
  · have hdec : decide (0 ≤ err ∧ err < Q27) = true := decide_eq_true herr
    simp only [hdec, aBool, aTruth, ↓reduceIte]
    have hshr : aU64Shr (AVal.int b) (AVal.int 52) = AVal.int (b / B52) := by
      have h := u64_shr_val hb0 hb1 52 (by omega)
      have hp : ((2 : Int) ^ (52 : Nat)) = B52 := by decide
      rw [hp] at h; exact h
    rw [hshr, u64_and_mask11, u64_sub_val]
    have h0 : 0 ≤ ((b / B52) % 2048 - 897) % P64 := Int.emod_nonneg _ (by unfold P64; omega)
    have h1 : ((b / B52) % 2048 - 897) % P64 < P64 := Int.emod_lt_of_pos _ (by unfold P64; omega)
    rw [u64_lt_iff h0 h1 (by omega) (by unfold P64; omega)]
    have he_iff : (((b / B52) % 2048 - 897) % P64 < 254) ↔ (897 ≤ (b / B52) % 2048 ∧ (b / B52) % 2048 ≤ 1150) := by
      have he0 : 0 ≤ (b / B52) % 2048 := Int.emod_nonneg _ (by omega)
      have he1 : (b / B52) % 2048 < 2048 := Int.emod_lt_of_pos _ (by omega)
      unfold P64; omega
    by_cases he : 897 ≤ (b / B52) % 2048 ∧ (b / B52) % 2048 ≤ 1150
    · have hde : decide (((b / B52) % 2048 - 897) % P64 < 254) = true := decide_eq_true (he_iff.mpr he)
      simp only [hde, aBool, aTruth, ↓reduceIte]
      have hlow := u64_low_ok_eval b err herr.1 herr.2
      change aU64Gt (aU64And (aU64Add (AVal.int b) (aU64Add (AVal.int H28) (AVal.int err))) (AVal.int M29))
             (aU64Add (AVal.int err) (AVal.int err)) = aBool true ↔ _
      rw [hlow, aBool_eq_true_iff, decide_eq_true_eq]
      exact ⟨fun h => ⟨he.1, he.2, herr.1, herr.2, h⟩, fun h => h.2.2.2.2⟩
    · have hde : decide (((b / B52) % 2048 - 897) % P64 < 254) = false :=
        decide_eq_false (fun h => he (he_iff.mp h))
      simp only [hde, aBool, aTruth, Bool.false_eq_true, ↓reduceIte]
      constructor
      · intro h; cases h
      · intro h; exact False.elim (he ⟨h.1, h.2.1⟩)
  · have hdec : decide (0 ≤ err ∧ err < Q27) = false := decide_eq_false herr
    simp only [hdec, aBool, aTruth, Bool.false_eq_true, ↓reduceIte]
    constructor
    · intro h; cases h
    · intro h; exact False.elim (herr ⟨h.2.2.1, h.2.2.2.1⟩)

/-! ## Section 4: Production Bit-Rounding & Significand Rounding Theorems -/

/-- Exact characterization of shared production `ziv-round-bits-expr` (`(b + 2^28) & ~0x1FFFFFFF`):
    rounds `b` to nearest multiple of `2^29` and zeroes all 29 low mantissa bits. -/
theorem ziv_round_bits_exact [AValModel] (b : Int) (hb0 : 0 ≤ b) (hb1 : b + H28 < P64) :
    f32_math_ziv_round_bits (AVal.int b) = AVal.int (((b + H28) / G29) * G29) := by
  unfold f32_math_ziv_round_bits
  simp only [aIsInt, aGuardTy, ↓reduceIte]
  rw [u64_add_val b 268435456]
  have hm : (b + 268435456) % P64 = b + 268435456 := Int.emod_eq_of_lt (by omega) (by unfold H28 at hb1; exact hb1)
  rw [hm]
  have hhi := u64_and_mask_hi35 (a := b + 268435456) (by omega) (by unfold H28 at hb1; exact hb1)
  unfold MASK_HI35 at hhi
  rw [hhi]; rfl

private theorem round_fast_sig_val [AValModel] (sig : Int) (hs0 : 0 ≤ sig) (hs1 : sig < 2 ^ 54) :
    f32_math_ziv_round_fast_sig (AVal.int sig) = AVal.int ((sig + H28) / G29) := by
  unfold f32_math_ziv_round_fast_sig
  rw [in61_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega)]
  simp only [aGuard, ↓reduceIte]
  rw [u64_add_val sig 268435456]
  have hm : (sig + 268435456) % P64 = sig + 268435456 := Int.emod_eq_of_lt (by omega) (by unfold P64; omega)
  rw [hm]
  have hhi := u64_and_mask_hi35 (a := sig + 268435456) (by omega) (by unfold P64; omega)
  unfold MASK_HI35 at hhi
  rw [hhi]
  have hq0 : 0 ≤ ((sig + 268435456) / G29) * G29 := by unfold G29; omega
  have hq1 : ((sig + 268435456) / G29) * G29 < P64 := by unfold G29 P64; omega
  have hshr : aU64Shr (AVal.int (((sig + 268435456) / G29) * G29)) (AVal.int 29) =
      AVal.int ((((sig + 268435456) / G29) * G29) / G29) := by
    have h := u64_shr_val hq0 hq1 29 (by omega)
    have hp29 : ((2 : Int) ^ (29 : Nat)) = G29 := by decide
    rw [hp29] at h; exact h
  rw [hshr]
  have hmuldiv : ((sig + 268435456) / G29) * G29 / G29 = (sig + 268435456) / G29 := by unfold G29; omega
  rw [hmuldiv]
  rw [isFix61_of_bounds (by simp only [aFxHalf, G29]; omega) (by simp only [aFxHalf, G29]; omega)]
  simp only [aBool, aTruth, aRet61, aIn61, ↓reduceIte]
  have hin : decide (-1152921504606846976 ≤ (sig + 268435456) / G29 ∧ (sig + 268435456) / G29 ≤ 1152921504606846975) = true :=
    decide_eq_true (by unfold G29; omega)
  simp [hin, H28]

/-- When `ziv-low-safe?` passes, `approx` cannot sit on the exact midpoint tie, so `ziv-round-fast-sig`
    equals exact IEEE-754 Round-to-Nearest-Even `roundNearestEven approx`. -/
theorem ziv_fast_sig_eq_rne [AValModel] (approx err : Int)
    (ha0 : 0 ≤ approx) (ha1 : approx < 2 ^ 54)
    (herr0 : 0 ≤ err) (herr1 : err < Q27)
    (hsafe : f32_math_ziv_low_safe_p (AVal.int (approx % G29)) (AVal.int err) = aBool true) :
    f32_math_ziv_round_fast_sig (AVal.int approx) = AVal.int (roundNearestEven approx) := by
  have hlow0 : 0 ≤ approx % G29 := Int.emod_nonneg _ (by unfold G29; omega)
  have hlow1 : approx % G29 < G29 := Int.emod_lt_of_pos _ (by unfold G29; omega)
  have hgap := (ziv_low_safe_iff (approx % G29) err hlow0 hlow1 herr0 herr1).mp hsafe
  rw [round_fast_sig_val approx ha0 ha1]
  congr 1
  unfold roundNearestEven G29 H28 at *
  have hdiv : (approx + 268435456) / 536870912 =
      if approx % 536870912 < 268435456 then approx / 536870912 else approx / 536870912 + 1 := by
    omega
  rw [hdiv]
  rcases hgap with hlt | hgt
  · have hlt' : approx % 536870912 < 268435456 := by omega
    simp [hlt']
  · have hnotlt : ¬ (approx % 536870912 < 268435456) := by omega
    have hgt' : approx % 536870912 > 268435456 := by omega
    simp [hnotlt, hgt']

/-! ## Section 5: Conditional Ziv Rounding Soundness (Single-Binade & Full 3-Binade) -/

/-- Single-binade Ziv Rounding Soundness Theorem (conditional on `|approx - exact| <= err`):
    whenever `approx - err <= exact <= approx + err` (`0 <= err < Q27`) and `ziv-low-safe?` holds,
    `approx` and `exact` have identical `roundNearestEven` AND equal `ziv-round-fast-sig approx`. -/
theorem ziv_rounding_soundness [AValModel] (approx exact err : Int)
    (ha0 : 0 ≤ approx) (ha1 : approx < 2 ^ 54)
    (he0 : 0 ≤ exact)
    (herr0 : 0 ≤ err) (herr1 : err < Q27)
    (hclose : approx - err ≤ exact ∧ exact ≤ approx + err)
    (hsafe : f32_math_ziv_low_safe_p (AVal.int (approx % G29)) (AVal.int err) = aBool true) :
    roundNearestEven approx = roundNearestEven exact ∧
      f32_math_ziv_round_fast_sig (AVal.int approx) = AVal.int (roundNearestEven exact) := by
  have hlow0 : 0 ≤ approx % G29 := Int.emod_nonneg _ (by unfold G29; omega)
  have hlow1 : approx % G29 < G29 := Int.emod_lt_of_pos _ (by unfold G29; omega)
  have hgap := (ziv_low_safe_iff (approx % G29) err hlow0 hlow1 herr0 herr1).mp hsafe
  have hfast := ziv_fast_sig_eq_rne approx err ha0 ha1 herr0 herr1 hsafe
  have hrne : roundNearestEven approx = roundNearestEven exact := by
    unfold roundNearestEven G29 H28 Q27 at *
    rcases hgap with hlt | hgt
    · have ha_lt : approx % 536870912 < 268435456 := by omega
      simp only [ha_lt, ↓reduceIte]
      by_cases hcross : exact < 536870912 * (approx / 536870912)
      · have hdiv_e : exact / 536870912 = approx / 536870912 - 1 := by omega
        have hrem_e : exact % 536870912 > 268435456 := by omega
        have hnotlt_e : ¬ (exact % 536870912 < 268435456) := by omega
        simp only [hnotlt_e, hrem_e, ↓reduceIte]
        omega
      · have hdiv_e : exact / 536870912 = approx / 536870912 := by omega
        have hrem_e : exact % 536870912 < 268435456 := by omega
        simp only [hrem_e, ↓reduceIte, hdiv_e]
    · have ha_gt : approx % 536870912 > 268435456 := by omega
      have ha_notlt : ¬ (approx % 536870912 < 268435456) := by omega
      simp only [ha_notlt, ha_gt, ↓reduceIte]
      by_cases hcross : exact ≥ 536870912 * (approx / 536870912 + 1)
      · have hdiv_e : exact / 536870912 = approx / 536870912 + 1 := by omega
        have hrem_e : exact % 536870912 < 268435456 := by omega
        simp only [hrem_e, ↓reduceIte, hdiv_e]
      · have hdiv_e : exact / 536870912 = approx / 536870912 := by omega
        have hrem_e : exact % 536870912 > 268435456 := by omega
        have hnotlt_e : ¬ (exact % 536870912 < 268435456) := by omega
        simp only [hnotlt_e, hrem_e, ↓reduceIte, hdiv_e]
  exact ⟨hrne, by rw [hfast, hrne]⟩

/-- Full 3-Binade Ziv Rounding Soundness Theorem (conditional on `|approx - exact| <= err`):
    For ANY normal binade-`k` approximation `approx ∈ [B52, B53)` and ANY `exact` with `|approx - exact| <= err`,
    whenever `ziv-low-safe? (approx % G29) err = true` (which enforces `err < Q27 = 2^27`),
    `exact` can NEVER cross the halved lower-binade midpoint `B52 - Q27` (`2^k - 2^(k-25)`) OR the
    doubled upper-binade midpoint `B53 + G29` (`2^(k+1) + 2^(k-23)`), so multi-binade IEEE-754 RNE
    agrees identically: `roundNearestEvenBinade approx = roundNearestEvenBinade exact` AND
    `ziv-round-fast-sig approx = roundNearestEvenBinade exact`. -/
theorem ziv_rounding_soundness_across_binades [AValModel] (approx exact err : Int)
    (ha_lo : B52 ≤ approx) (ha_hi : approx < B53)
    (herrlo : -aFxHalf ≤ err) (herrhi : err < aFxHalf)
    (hclose : approx - err ≤ exact ∧ exact ≤ approx + err)
    (hsafe : f32_math_ziv_low_safe_p (AVal.int (approx % G29)) (AVal.int err) = aBool true) :
    roundNearestEvenBinade approx = roundNearestEvenBinade exact ∧
      f32_math_ziv_round_fast_sig (AVal.int approx) = AVal.int (roundNearestEvenBinade exact) := by
  have hlow0 : 0 ≤ approx % G29 := Int.emod_nonneg _ (by unfold G29; omega)
  have hlow1 : approx % G29 < G29 := Int.emod_lt_of_pos _ (by unfold G29; omega)
  have hfull := (ziv_low_safe_full_iff (approx % G29) err hlow0 hlow1 herrlo herrhi).mp hsafe
  have herr0 : 0 ≤ err := hfull.1
  have herr1 : err < Q27 := hfull.2.1
  have hgap : approx % G29 < H28 - err ∨ approx % G29 > H28 + err := hfull.2.2
  have ha0 : 0 ≤ approx := by unfold B52 at ha_lo; omega
  have ha1 : approx < 2 ^ 54 := by unfold B53 at ha_hi; omega
  have hfast := ziv_fast_sig_eq_rne approx err ha0 ha1 herr0 herr1 hsafe
  have ha_bin : roundNearestEvenBinade approx = roundNearestEven approx := by
    unfold roundNearestEvenBinade
    have h1 : ¬ (approx < B52) := by omega
    simp [h1, ha_hi]
  have hrne_bin : roundNearestEven approx = roundNearestEvenBinade exact := by
    by_cases hlt_b : exact < B52
    · -- Lower binade crossing: `approx` is at the bottom of binade `k` (`approx < B52 + Q27`),
      -- so `exact >= approx - err >= B52 - err > B52 - Q27` stays strictly above the lower midpoint!
      have hgt_mid : exact > B52 - Q27 := by omega
      have ha_q : approx / G29 = 8388608 := by unfold B52 G29 Q27 at *; omega
      have ha_r : approx % G29 < H28 := by unfold B52 G29 H28 Q27 at *; omega
      unfold roundNearestEvenBinade roundNearestEven
      simp only [hlt_b, hgt_mid, ↓reduceIte, ha_r, ha_q]
    · by_cases hge_u : exact ≥ B53
      · -- Upper binade crossing: `approx` is at the top of binade `k` (`approx > B53 - Q27`),
        -- so `approx % G29 > H28` rounds up to `2^24 = 16777216`, and `exact < B53 + G29` rounds down to `2^24`!
        have hlt_u : exact < B53 + G29 := by unfold Q27 G29 at *; omega
        have hnotlt : ¬ (exact < B53) := by omega
        have ha_q : approx / G29 = 16777215 := by unfold B53 G29 Q27 at *; omega
        have ha_r : approx % G29 > H28 := by unfold B53 G29 H28 Q27 at *; omega
        have ha_notlt : ¬ (approx % G29 < H28) := by omega
        unfold roundNearestEvenBinade roundNearestEven
        simp only [hlt_b, hnotlt, hlt_u, ha_notlt, ha_r, ha_q, ↓reduceIte]
        rfl
      · -- Both `approx` and `exact` stay in binade `k`: single-binade Ziv soundness applies!
        have he_lo : B52 ≤ exact := by omega
        have he_hi : exact < B53 := by omega
        have he0 : 0 ≤ exact := by unfold B52 at he_lo; omega
        unfold roundNearestEvenBinade
        simp only [hlt_b, he_hi, ↓reduceIte]
        exact (ziv_rounding_soundness approx exact err ha0 ha1 he0 herr0 herr1 hclose hsafe).1
  exact ⟨by rw [ha_bin, hrne_bin], by rw [hfast, hrne_bin]⟩

/-! ## Section 6: Production Scalar No-Overflow & Dual-Body Refinement Theorems -/

/-- Production scalar bit rounding `(b + 2^28) & ~0x1FFFFFFF` on any normal `f64` word
    (`sign ∈ {0, 1}`, `897 <= exp <= 1149`) preserves the sign bit, zeroes all 29 low mantissa bits,
    and yields biased exponent in `[897, 1150]` (can NEVER carry into `1151 = 2^128`). -/
theorem ziv_scalar_bits_no_overflow [AValModel] (sign exp m_hi low29 err : Int)
    (hsgn : sign = 0 ∨ sign = 1)
    (he0 : 0 ≤ exp) (he1 : exp < 2048)
    (hm0 : 0 ≤ m_hi) (hm1 : m_hi < 8388608)
    (hlow0 : 0 ≤ low29) (hlow1 : low29 < G29)
    (herrlo : -aFxHalf ≤ err) (herrhi : err < aFxHalf)
    (hsafe : f32_math_ziv_safe_scalar_p (AVal.int exp) (AVal.int low29) (AVal.int err) = aBool true) :
    let b := sign * P63 + exp * B52 + m_hi * G29 + low29
    let rbits := ((b + H28) / G29) * G29
    f32_math_ziv_round_bits (AVal.int b) = AVal.int rbits ∧
      rbits / P63 = sign ∧
      rbits % G29 = 0 ∧
      897 ≤ (rbits / B52) % 2048 ∧ (rbits / B52) % 2048 ≤ 1150 := by
  have hsc := (ziv_safe_scalar_iff exp low29 err
    (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega)
    hlow0 hlow1 herrlo herrhi).mp hsafe
  dsimp only
  have hb0 : 0 ≤ sign * P63 + exp * B52 + m_hi * G29 + low29 := by
    unfold P63 B52 G29; omega
  have hb1 : sign * P63 + exp * B52 + m_hi * G29 + low29 + H28 < P64 := by
    unfold P63 P64 B52 G29 H28 at *; rcases hsgn with rfl | rfl <;> omega
  refine ⟨ziv_round_bits_exact _ hb0 hb1, ?_, ?_, ?_, ?_⟩
  · unfold P63 B52 G29 H28 at *; rcases hsgn with rfl | rfl <;> omega
  · unfold G29; omega
  · unfold P63 B52 G29 H28 at *; rcases hsgn with rfl | rfl <;> omega
  · unfold P63 B52 G29 H28 at *; rcases hsgn with rfl | rfl <;> omega

/-- End-to-End Production Scalar Bit-Level Dual-Body Refinement Theorem directly on
    `f32_math_ziv_scalar_bits_select` (which invokes the EXACT production `ziv-ret` macros
    `ziv-exp-bits-expr`, `ziv-scalar-exp-expr`, `ziv-low-ok-expr`, `ziv-round-bits-expr`):
    Conditional on `|approx_sig - exact_sig| <= err`, where `b = sign * 2^63 + exp * 2^52 + m_hi * 2^29 + low29`
    and `exact_bits` is the exact IEEE-754 binary32-in-f64 bit encoding of `roundNearestEvenBinade exact_sig`
    (`sign * 2^63 + (exp - 1) * 2^52 + roundNearestEvenBinade exact_sig * 2^29` when `exp ∈ [897, 1149]`,
    and arbitrary fallback bits otherwise), `ziv-scalar-bits-select b err exact_bits` ALWAYS equals `exact_bits`! -/
theorem ziv_scalar_bits_select_refines_rne [AValModel]
    (sign exp m_hi low29 exact_sig err exact_bits : Int)
    (hsgn : sign = 0 ∨ sign = 1)
    (he0 : 0 ≤ exp) (he1 : exp < 2048)
    (hm0 : 0 ≤ m_hi) (hm1 : m_hi < 8388608)
    (hlow0 : 0 ≤ low29) (hlow1 : low29 < G29)
    (herrlo : -aFxHalf ≤ err) (herrhi : err < aFxHalf)
    (hclose : (B52 + m_hi * G29 + low29) - err ≤ exact_sig ∧
              exact_sig ≤ (B52 + m_hi * G29 + low29) + err)
    (hexact : (897 ≤ exp ∧ exp ≤ 1149) →
      exact_bits = sign * P63 + (exp - 1) * B52 + roundNearestEvenBinade exact_sig * G29) :
    let b := sign * P63 + exp * B52 + m_hi * G29 + low29
    f32_math_ziv_scalar_bits_select (AVal.int b) (AVal.int err) (AVal.int exact_bits) =
      AVal.int exact_bits := by
  dsimp only
  let b := sign * P63 + exp * B52 + m_hi * G29 + low29
  have hb_def : b = sign * P63 + exp * B52 + m_hi * G29 + low29 := rfl
  have hb0 : 0 ≤ b := by rw [hb_def]; unfold P63 B52 G29 at *; rcases hsgn with rfl | rfl <;> omega
  have hb1 : b < P64 := by rw [hb_def]; unfold P63 P64 B52 G29 at *; rcases hsgn with rfl | rfl <;> omega
  have hexp_eq : (b / B52) % 2048 = exp := by
    rw [hb_def]; unfold P63 B52 G29 at *; rcases hsgn with rfl | rfl <;> omega
  have hmod_eq : b % G29 = low29 := by
    rw [hb_def]; unfold P63 B52 G29 at *; rcases hsgn with rfl | rfl <;> omega
  have hinner :
      (if aTruth
          (if aTruth (f32_math_ziv_binade_safe_err_p (AVal.int err)) then
            if aTruth (aU64Lt (aU64Sub (aU64And (aU64Shr (AVal.int b) (AVal.int 52)) (AVal.int 2047)) (AVal.int 897)) (AVal.int 253)) then
              aU64Gt (aU64And (aU64Add (AVal.int b) (aU64Add (AVal.int 268435456) (AVal.int err))) (AVal.int 536870911)) (aU64Add (AVal.int err) (AVal.int err))
            else AVal.nil
           else AVal.nil)
       then aU64And (aU64Add (AVal.int b) (AVal.int 268435456)) (AVal.int 18446744073172680704)
       else AVal.int exact_bits) = AVal.int exact_bits := by
    rw [binade_safe_aval_eq err herrlo herrhi]
    by_cases herr : 0 ≤ err ∧ err < Q27
    · have hdec : decide (0 ≤ err ∧ err < Q27) = true := decide_eq_true herr
      simp only [hdec, aBool, aTruth, ↓reduceIte]
      have hshr : aU64Shr (AVal.int b) (AVal.int 52) = AVal.int (b / B52) := by
        have h := u64_shr_val hb0 hb1 52 (by omega)
        have hp : ((2 : Int) ^ (52 : Nat)) = B52 := by decide
        rw [hp] at h; exact h
      rw [hshr, u64_and_mask11, hexp_eq, u64_sub_val]
      have h0 : 0 ≤ (exp - 897) % P64 := Int.emod_nonneg _ (by unfold P64; omega)
      have h1 : (exp - 897) % P64 < P64 := Int.emod_lt_of_pos _ (by unfold P64; omega)
      rw [u64_lt_iff h0 h1 (by omega) (by unfold P64; omega)]
      have he_iff : ((exp - 897) % P64 < 253) ↔ (897 ≤ exp ∧ exp ≤ 1149) := by
        unfold P64; omega
      by_cases he : 897 ≤ exp ∧ exp ≤ 1149
      · have hde : decide ((exp - 897) % P64 < 253) = true := decide_eq_true (he_iff.mpr he)
        simp only [hde, aBool, aTruth, ↓reduceIte]
        have hlow_eval := u64_low_ok_eval b err herr.1 herr.2
        rw [hmod_eq] at hlow_eval
        change (if aTruth (aU64Gt (aU64And (aU64Add (AVal.int b) (aU64Add (AVal.int H28) (AVal.int err))) (AVal.int M29))
                                  (aU64Add (AVal.int err) (AVal.int err)))
                then aU64And (aU64Add (AVal.int b) (AVal.int H28)) (AVal.int MASK_HI35)
                else AVal.int exact_bits) = AVal.int exact_bits
        rw [hlow_eval]
        by_cases hgap : low29 < H28 - err ∨ low29 > H28 + err
        · have hdg : decide (low29 < H28 - err ∨ low29 > H28 + err) = true := decide_eq_true hgap
          simp only [hdg, aBool, aTruth, ↓reduceIte]
          have hb_add : b + H28 < P64 := by rw [hb_def]; unfold P63 P64 B52 G29 H28 at *; rcases hsgn with rfl | rfl <;> omega
          rw [u64_add_val b H28, Int.emod_eq_of_lt (by unfold H28; omega) hb_add,
              u64_and_mask_hi35 (by unfold H28; omega) hb_add]
          let approx_sig := B52 + m_hi * G29 + low29
          have hap_def : approx_sig = B52 + m_hi * G29 + low29 := rfl
          have ha_lo : B52 ≤ approx_sig := by rw [hap_def]; unfold B52 G29 at *; omega
          have ha_hi : approx_sig < B53 := by rw [hap_def]; unfold B52 B53 G29 at *; omega
          have hap_mod : approx_sig % G29 = low29 := by rw [hap_def]; unfold B52 G29 at *; omega
          have hlsafe : f32_math_ziv_low_safe_p (AVal.int (approx_sig % G29)) (AVal.int err) = aBool true := by
            rw [hap_mod]
            exact (ziv_low_safe_iff low29 err hlow0 hlow1 herr.1 herr.2).mpr hgap
          have h3b := (ziv_rounding_soundness_across_binades approx_sig exact_sig err
            ha_lo ha_hi herrlo herrhi hclose hlsafe).2
          rw [round_fast_sig_val approx_sig (by unfold B52 at ha_lo; omega) (by unfold B53 at ha_hi; omega)] at h3b
          have hrne_eq : (approx_sig + H28) / G29 = roundNearestEvenBinade exact_sig := by
            injection h3b
          rw [hexact he, ← hrne_eq, hb_def, hap_def]
          congr 1
          unfold P63 B52 G29 H28 at *
          rcases hsgn with rfl | rfl <;> omega
        · have hdg : decide (low29 < H28 - err ∨ low29 > H28 + err) = false := decide_eq_false hgap
          simp [hdg, aBool, aTruth]
      · have hde : decide ((exp - 897) % P64 < 253) = false := decide_eq_false (fun h => he (he_iff.mp h))
        simp [hde, aBool, aTruth]
    · have hdec : decide (0 ≤ err ∧ err < Q27) = false := decide_eq_false herr
      simp [hdec, aBool, aTruth]
  unfold f32_math_ziv_scalar_bits_select
  dsimp only
  rw [in61_of_bounds herrlo herrhi, hinner]
  simp [aIsInt, aGuardTy, aGuard]

/-- Master Dual-Body Refinement Theorem directly on extracted `f32_math_ziv_dual_select`
    across ALL 3 binades (conditional on `|approx - exact| <= err`):
    For EVERY biased exponent `exp`, normal binade-`k` approximation `approx ∈ [B52, B53)`,
    exact significand `exact`, and error bound `err` with `approx - err <= exact <= approx + err`,
    `ziv-dual-select` ALWAYS returns `roundNearestEvenBinade exact`. -/
theorem ziv_dual_select_refines_rne_across_binades [AValModel] (exp approx exact err : Int)
    (helo : -aFxHalf ≤ exp) (hehi : exp < aFxHalf)
    (ha_lo : B52 ≤ approx) (ha_hi : approx < B53)
    (herrlo : -aFxHalf ≤ err) (herrhi : err < aFxHalf)
    (hclose : approx - err ≤ exact ∧ exact ≤ approx + err) :
    f32_math_ziv_dual_select (AVal.int exp) (AVal.int approx) (AVal.int err)
      (AVal.int (roundNearestEvenBinade exact)) = AVal.int (roundNearestEvenBinade exact) := by
  have ha0 : 0 ≤ approx := by unfold B52 at ha_lo; omega
  have ha1 : approx < aFxHalf := by unfold B53 aFxHalf at *; omega
  have hrne_b : -aFxHalf ≤ roundNearestEvenBinade exact ∧ roundNearestEvenBinade exact < aFxHalf := by
    unfold roundNearestEvenBinade roundNearestEven aFxHalf B52 B53 G29 H28 Q27 at *
    by_cases h1 : exact < 4503599627370496
    · simp only [h1, ↓reduceIte]; by_cases h1a : exact > 4503599627370496 - 134217728 <;> simp only [h1a, ↓reduceIte] <;> omega
    · simp only [h1, ↓reduceIte]
      by_cases h2 : exact < 9007199254740992
      · simp only [h2, ↓reduceIte]
        by_cases h2a : exact % 536870912 < 268435456
        · simp only [h2a, ↓reduceIte]; omega
        · simp only [h2a, ↓reduceIte]
          by_cases h2b : exact % 536870912 > 268435456
          · simp only [h2b, ↓reduceIte]; omega
          · simp only [h2b, ↓reduceIte]
            by_cases h2c : (exact / 536870912 % 2 == 0) = true <;> simp only [h2c, ↓reduceIte] <;> omega
      · simp only [h2, ↓reduceIte]; by_cases h3 : exact < 9007199254740992 + 536870912 <;> simp only [h3, ↓reduceIte] <;> omega
  unfold f32_math_ziv_dual_select
  rw [in61_of_bounds helo hehi,
      in61_of_bounds (by simp only [aFxHalf]; omega) ha1,
      in61_of_bounds herrlo herrhi,
      in61_of_bounds hrne_b.1 hrne_b.2]
  simp only [aGuard, ↓reduceIte]
  have hfa : aIsFix approx = true := isFix_of_bounds (by simp only [aFxHalf]; omega) ha1
  have hfm : aIsFix 536870911 = true := by decide
  have hand : aFxAnd (AVal.int approx) (AVal.int 536870911) = AVal.int (approx % G29) := by
    unfold aFxAnd
    simp only [hfa, hfm, Bool.and_self, ↓reduceIte]
    congr 1
    exact aFxAnd_mask29_nonneg ha0 ha1
  rw [hand]
  have hlow0 : 0 ≤ approx % G29 := Int.emod_nonneg _ (by unfold G29; omega)
  have hlow1 : approx % G29 < G29 := Int.emod_lt_of_pos _ (by unfold G29; omega)
  by_cases hs : 897 ≤ exp ∧ exp ≤ 1150 ∧ 0 ≤ err ∧ err < Q27 ∧
      (approx % G29 < H28 - err ∨ approx % G29 > H28 + err)
  · have hsf : f32_math_ziv_safe_p (AVal.int exp) (AVal.int (approx % G29)) (AVal.int err) = aBool true :=
      (ziv_safe_iff exp (approx % G29) err helo hehi hlow0 hlow1 herrlo herrhi).mpr hs
    rw [hsf]
    simp only [aBool, aTruth, ↓reduceIte]
    have hls : f32_math_ziv_low_safe_p (AVal.int (approx % G29)) (AVal.int err) = aBool true :=
      (ziv_low_safe_full_iff (approx % G29) err hlow0 hlow1 herrlo herrhi).mpr ⟨hs.2.2.1, hs.2.2.2.1, hs.2.2.2.2⟩
    rw [(ziv_rounding_soundness_across_binades approx exact err ha_lo ha_hi herrlo herrhi hclose hls).2]
    simp only [aRet61, in61_of_bounds hrne_b.1 hrne_b.2, ↓reduceIte]
  · have hns : aTruth (f32_math_ziv_safe_p (AVal.int exp) (AVal.int (approx % G29)) (AVal.int err)) = false := by
      unfold f32_math_ziv_safe_p
      rw [in61_of_bounds helo hehi,
          in61_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf, G29] at *; omega),
          in61_of_bounds herrlo herrhi]
      simp only [aGuard, ↓reduceIte]
      by_cases he : 897 ≤ exp ∧ exp ≤ 1150
      · rw [(ziv_normal_exp_iff exp helo hehi).mpr he]
        simp only [aBool, aTruth, ↓reduceIte]
        by_cases herr : 0 ≤ err ∧ err < Q27
        · unfold f32_math_ziv_low_safe_p
          rw [in61_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf, G29] at *; omega),
              in61_of_bounds herrlo herrhi, binade_safe_aval_eq err herrlo herrhi]
          have hd : decide (0 ≤ err ∧ err < Q27) = true := decide_eq_true herr
          simp only [aGuard, hd, aBool, aTruth, ↓reduceIte]
          have hle := u64_low_ok_eval (approx % G29) err herr.1 herr.2
          rw [Int.emod_emod] at hle
          change aTruth (aU64Gt (aU64And (aU64Add (AVal.int (approx % G29)) (aU64Add (AVal.int H28) (AVal.int err))) (AVal.int M29))
                         (aU64Add (AVal.int err) (AVal.int err))) = false
          rw [hle]
          have hng : decide (approx % G29 < H28 - err ∨ approx % G29 > H28 + err) = false :=
            decide_eq_false (fun hg => hs ⟨he.1, he.2, herr.1, herr.2, hg⟩)
          simp [hng, aBool, aTruth]
        · rw [ziv_low_safe_rejects_invalid_err (approx % G29) err
                (by simp only [aFxHalf]; omega) (by simp only [aFxHalf, G29] at *; omega)
                herrlo herrhi (by omega)]
      · have hne : f32_math_ziv_normal_exp_p (AVal.int exp) = AVal.nil := by
          unfold f32_math_ziv_normal_exp_p
          rw [in61_of_bounds helo hehi]
          simp only [aGuard, ↓reduceIte, u64_sub_val]
          have h0 : 0 ≤ (exp - 897) % P64 := Int.emod_nonneg _ (by unfold P64; omega)
          have h1 : (exp - 897) % P64 < P64 := Int.emod_lt_of_pos _ (by unfold P64; omega)
          rw [u64_lt_iff h0 h1 (by omega) (by unfold P64; omega), aBool_eq_false_iff, decide_eq_false_iff_not]
          unfold aFxHalf P64 at *; omega
        rw [hne]; rfl
    rw [hns]
    simp only [Bool.false_eq_true, ↓reduceIte, aRet61, in61_of_bounds hrne_b.1 hrne_b.2]

/-- Subnormals, zeros, infinities, NaNs, and overflows (`exp < 897` or `exp > 1150`) unconditionally
    bypass the fast path and return the exact fallback `exact_res`. -/
theorem ziv_dual_select_subnormal_uses_fallback [AValModel] (exp approx err exact_res : Int)
    (helo : -aFxHalf ≤ exp) (hehi : exp < aFxHalf)
    (ha0 : 0 ≤ approx) (ha1 : approx < 2 ^ 54)
    (herrlo : -aFxHalf ≤ err) (herrhi : err < aFxHalf)
    (hrlo : -aFxHalf ≤ exact_res) (hrhi : exact_res < aFxHalf)
    (hout : exp < 897 ∨ exp > 1150) :
    f32_math_ziv_dual_select (AVal.int exp) (AVal.int approx) (AVal.int err) (AVal.int exact_res) =
      AVal.int exact_res := by
  unfold f32_math_ziv_dual_select
  rw [in61_of_bounds helo hehi,
      in61_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega),
      in61_of_bounds herrlo herrhi,
      in61_of_bounds hrlo hrhi]
  simp only [aGuard, ↓reduceIte]
  have hne : f32_math_ziv_normal_exp_p (AVal.int exp) = AVal.nil := by
    unfold f32_math_ziv_normal_exp_p
    rw [in61_of_bounds helo hehi]
    simp only [aGuard, ↓reduceIte, u64_sub_val]
    have h0 : 0 ≤ (exp - 897) % P64 := Int.emod_nonneg _ (by unfold P64; omega)
    have h1 : (exp - 897) % P64 < P64 := Int.emod_lt_of_pos _ (by unfold P64; omega)
    rw [u64_lt_iff h0 h1 (by omega) (by unfold P64; omega), aBool_eq_false_iff, decide_eq_false_iff_not]
    unfold aFxHalf P64 at *; omega
  have hfa : aIsFix approx = true := isFix_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega)
  have hfm : aIsFix 536870911 = true := by decide
  have hand : aFxAnd (AVal.int approx) (AVal.int 536870911) = AVal.int (approx % G29) := by
    unfold aFxAnd; simp only [hfa, hfm, Bool.and_self, ↓reduceIte]
    congr 1; exact aFxAnd_mask29_nonneg ha0 (by simp only [aFxHalf]; omega)
  rw [hand]
  have hsf : f32_math_ziv_safe_p (AVal.int exp) (AVal.int (approx % G29)) (AVal.int err) = AVal.nil := by
    unfold f32_math_ziv_safe_p
    rw [in61_of_bounds helo hehi,
        in61_of_bounds (by simp only [aFxHalf, G29]; omega) (by simp only [aFxHalf, G29]; omega),
        in61_of_bounds herrlo herrhi, hne]
    simp [aGuard, aTruth]
  rw [hsf]
  simp only [aTruth, Bool.false_eq_true, ↓reduceIte, aRet61, in61_of_bounds hrlo hrhi]

end F32MathProof
