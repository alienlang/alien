/-
  SwissMapProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 sorryAx)
  formal proofs for the clean-room 16-byte SIMD SwissTable integer map
  (`lib/swiss_map.aln`, mechanically extracted into `SwissMapExtracted.lean`).

  Attribution: Clean-room design inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0) and Abseil
  SwissTable 16-byte control-byte group probing.

  Scope & Trust Boundary:
  - All 29 pure single-source constants, offset formulas, bitmath helpers, 16-bit mask
    combinators, triangular probe transitions, and capacity/rehash rules in `lib/swiss_map.aln`
    are mechanically extracted via `alien-lean` into `SwissMapExtracted.lean` and proved directly
    here against `SwissMapExtracted.*_typed`.
  - The compiler/runtime SIMD16 primitives `u8-vec-eq16-mask` and `u8-vec-msb16-mask` are
    trusted primitives (NOT mechanically extracted from x86-64/AArch64/Wasm32 backend lowering);
    their target lowering parity is covered empirically by `tests/regress/u8_vec_mask16_simd.aln`.
    `simdEq16Mask` and `simdMsb16Mask` below specify their abstract 16-lane model, and the
    extracted mask combinators (`swiss-mask16-deleted`, `swiss-mask16-full`,
    `swiss-mask16-clear-lsb`) are proved exact relative to that model.
  - Stateful affine `!u8-vec` table operations (`get-or`, `put!`, `del!`, `rehash-loop`, `clear!`)
    are verified by runtime invariant, Dual-Body oracle, collider, and fail-closed trap suites in
    `tests/swiss_map_test.aln` while sharing the exact verified single-source macros/constants.

  Verified public theorems (all bridged directly to `SwissMapExtracted.*_typed`, covering all 29 extracted roots):
  1.  `swiss_hash_bijective`: full bijection (injectivity, surjectivity, range preservation, and explicit two-sided inverse) of `swiss-hash` on the 61-bit signed fixnum domain `[-2^60, 2^60)`.
  2.  `ctrl_sentinels_pinned`: pins single-source `CTRL-EMPTY = 128`, `CTRL-DELETED = 254`, and exact predicate agreement with `swiss-ctrl-empty?` and `swiss-ctrl-deleted?`.
  3.  `h2_disjoint_from_sentinels`: `0 <= h2(h) <= 127`, disjoint from `CTRL-EMPTY (128)` and `CTRL-DELETED (254)`.
  4.  `ctrl_states_disjoint_partition`: exact partition of valid control bytes into FULL (0..127), EMPTY (128), DELETED (254).
  5.  `ctrl_msb_iff_avail`: exact equivalence `swiss-ctrl-msb?(b) <-> (b == CTRL-EMPTY || b == CTRL-DELETED)` (bit 7 == 1 iff available) on every valid SwissTable control byte.
  6.  `h1_in_group_bounds`: `0 <= swiss-h1(h, 2^m - 1) < 2^m` for all power-of-two group counts `2^m <= 2^59`.
  7.  `simd16_eq_mask_exact`: 16-lane specification property of abstract model `simdEq16Mask` for trusted primitive `u8-vec-eq16-mask`: bit `j in 0..15` is 1 iff `ctrl[base+j] == (tag & 255)`, bits `>= 16` are 0, and `mask != 0 <-> exists j < 16, ctrl[base+j] == (tag & 255)`.
  8.  `simd16_msb_mask_exact`: 16-lane specification property of abstract model `simdMsb16Mask` for trusted primitive `u8-vec-msb16-mask`: on valid control bytes, bit `j in 0..15` is 1 iff `ctrl[base+j]` is `EMPTY (128)` or `DELETED (254)` (bit 7 == 1), and bits `>= 16` are 0.
  9.  `simd16_deleted_mask_exact`: exact equivalence of extracted `swiss-mask16-deleted (msb16, eq16 CTRL-EMPTY)` with `ctrl[base+j] == CTRL-DELETED (254)` across all 16 lanes (with bits `>= 16` equal to 0).
  10. `simd16_full_mask_exact`: exact equivalence of extracted `swiss-mask16-full (msb16)` with `swiss-ctrl-full? ctrl[base+j]` across all 16 lanes (with bits `>= 16` equal to 0).
  11. `mask16_clear_lsb_exact`: exact bit-level specification of extracted `swiss-mask16-clear-lsb(m)` on every nonzero 16-bit mask `0 < m < 65536`: clears ONLY `j0 = ctz16(m) < 16`, preserves every other bit `j != j0`, strictly decreases `0 <= m' < m`, so lane iteration visits every set bit in ascending order and terminates in `<= 16` steps.
  12. `h2s_pack_roundtrip_and_inc`: exact bit-packing round-trip and carry-free step increment for `swiss-h2s-{pack,h2,step,inc}` across all `0 <= h2 <= 127` and `0 <= step <= 524288`.
  13. `triangular_probe_step_closed_form`: iterating `swiss-next-group` matches `(g0 + k*(k+1)/2) mod 2^m` for every step `k`.
  14. `triangular_probe_bijection`: `k -> (g0 + k*(k+1)/2) mod 2^m` is both injective and surjective (a bijection on `Fin (2^m)`) for every `m` and `g0`.
  15. `load_factor_leaves_empty`: `0 < swiss-max-load(cap) <= cap - 2 < cap` for all `cap >= 16` (leaving `>= cap/8 >= 2` EMPTY slots so every probe terminates).
  16. `pow2_cap_valid`: `swiss-pow2-cap(need)` yields a power-of-two capacity in `[16, MAX-CAP]` accommodating `need <= 7340032` with strictly positive empty slack, and returns fail-closed `0` for `7340032 < need < 2^60`.
  17. `rehash_cap_leaves_growth`: `swiss-rehash-cap(len, cap)` preserves power-of-two capacity and strictly increases headroom `len < swiss-max-load(ncap) < ncap` for all `4 <= m <= 23` (including `m = 23` `MAX-CAP` tombstone compaction when `len < 7340032`), and signals `ncap > MAX-CAP` when `cap = MAX-CAP` and `len = 7340032`.
  18. `ctrl_group_in_bounds`: for every valid power-of-two capacity `cap = 2^m` (`4 <= m <= 23`) and group index `g < cap / 16`, `base = swiss-group-base(g) = g * 16` and `co = swiss-ctrl-off(base) = 16 + base` keep the 16-byte control group `[co .. co + 15]` strictly inside `[16, 16 + cap)`.
  19. `kv_off_in_bounds`: for every valid power-of-two capacity `cap = 2^m` (`4 <= m <= 23`), `gmask = cap / 16 - 1`, and `0 <= slot < cap`, `off = swiss-kv-off(gmask, slot) = 16 + cap + 16 * slot` and `voff = swiss-val-off(gmask, slot) = off + 8` stay strictly inside `[16 + cap, 16 + 17 * cap)`, and `swiss-kv-off(gmask, cap) = 16 + 17 * cap`.
  20. `i64_u32_roundtrip`: lossless 2x32-bit little-endian round-trip for every 61-bit signed fixnum `x in [-2^60, 2^60 - 1]`.
-/

import AlienPrelude
import SwissMapExtracted

namespace SwissMapProof

open AlienPrelude
open SwissMapExtracted

set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Pure Init Fixnum & Bitwise Helpers -/

private theorem fxWrap_eq_self {n : Int} (h1 : -aFxHalf ≤ n) (h2 : n < aFxHalf) :
    aFxWrap n = n := by
  simp only [aFxWrap, aFxModVal, aFxHalf] at *
  by_cases hn : 0 ≤ n
  · have hm : Int.emod n 2305843009213693952 = n := Int.emod_eq_of_lt hn (by omega)
    rw [hm]; split <;> omega
  · have hm : Int.emod n 2305843009213693952 = n + 2305843009213693952 := by
      have h0 : Int.emod (n + 2305843009213693952) 2305843009213693952 = Int.emod n 2305843009213693952 :=
        Int.add_emod_right n 2305843009213693952
      rw [← h0]; exact Int.emod_eq_of_lt (by omega) (by omega)
    rw [hm]; split <;> omega

private theorem fxWrap_nat {n : Nat} (hn : n < 1152921504606846976) :
    aFxWrap (n : Int) = (n : Int) :=
  fxWrap_eq_self (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega)

private theorem emod_nat_lt {n : Nat} (hn : n < 2305843009213693952) :
    (Int.emod (n : Int) aFxModVal).toNat = n := by
  have h1 : Int.emod (n : Int) 2305843009213693952 = (n : Int) :=
    Int.emod_eq_of_lt (by omega) (by omega)
  simp only [aFxModVal, h1, Int.toNat_natCast]

private theorem fxAnd_nat {a b : Nat} (ha : a < 1152921504606846976)
    (hb : b < 1152921504606846976) :
    aFxAndInt (a : Int) (b : Int) = ((a &&& b : Nat) : Int) := by
  simp only [aFxAndInt, Int.ofNat_eq_natCast]
  rw [emod_nat_lt (by omega), emod_nat_lt (by omega)]
  have hlt : a &&& b < 1152921504606846976 := Nat.lt_of_le_of_lt Nat.and_le_left ha
  exact fxWrap_nat hlt

private theorem fxOr_nat {a b : Nat} (ha : a < 4294967296) (hb : b < 4294967296) :
    aFxOrInt (a : Int) (b : Int) = ((a ||| b : Nat) : Int) := by
  simp only [aFxOrInt, Int.ofNat_eq_natCast]
  rw [emod_nat_lt (by omega), emod_nat_lt (by omega)]
  have hlt : a ||| b < 4294967296 := Nat.or_lt_two_pow (n := 32) ha hb
  exact fxWrap_nat (by omega)

private theorem fxXor_nat {a b : Nat} (ha : a < 4294967296) (hb : b < 4294967296) :
    aFxXorInt (a : Int) (b : Int) = ((a ^^^ b : Nat) : Int) := by
  simp only [aFxXorInt, Int.ofNat_eq_natCast]
  rw [emod_nat_lt (by omega), emod_nat_lt (by omega)]
  have hlt : a ^^^ b < 4294967296 := Nat.xor_lt_two_pow (n := 32) ha hb
  exact fxWrap_nat (by omega)

private theorem fxAdd_nat {a b : Nat} (hab : a + b < 1152921504606846976) :
    aFxAddInt (a : Int) (b : Int) = ((a + b : Nat) : Int) := by
  simp only [aFxAddInt]
  rw [fxWrap_nat (by omega), fxWrap_nat (by omega)]
  have hcast : (a : Int) + (b : Int) = ((a + b : Nat) : Int) := by omega
  rw [hcast]
  exact fxWrap_nat hab

private theorem fxSub_nat {a b : Nat} (hle : b ≤ a) (ha : a < 1152921504606846976) :
    aFxSubInt (a : Int) (b : Int) = ((a - b : Nat) : Int) := by
  simp only [aFxSubInt]
  rw [fxWrap_nat ha, fxWrap_nat (by omega)]
  have hcast : (a : Int) - (b : Int) = ((a - b : Nat) : Int) := by omega
  rw [hcast]
  exact fxWrap_nat (by omega)

private theorem int_fdiv_eq_ediv_pos (a : Int) (b : Int) (hb : 0 < b) :
    Int.fdiv a b = a / b := by
  cases a with
  | ofNat n =>
    exact Int.fdiv_eq_ediv_of_nonneg (a := (n : Int)) (by omega)
  | negSucc n =>
    cases b with
    | ofNat m =>
      cases m with
      | zero => simp only [Int.ofNat_eq_natCast] at hb; omega
      | succ k => rfl
    | negSucc m => omega

private theorem fxShr_nat {a s : Nat} (ha : a < 1152921504606846976) (hs : s < 64) :
    aFxShrInt (a : Int) (s : Int) = ((a >>> s : Nat) : Int) := by
  simp only [aFxShrInt]
  rw [fxWrap_nat (n := s) (by omega), fxWrap_nat (n := a) ha]
  have hs64 : (Int.emod (s : Int) 64).toNat = s := by
    have : Int.emod (s : Int) 64 = (s : Int) := Int.emod_eq_of_lt (by omega) (by omega)
    simp only [this, Int.toNat_natCast]
  rw [hs64]
  have hfdiv : Int.fdiv (a : Int) ((2 : Int) ^ s) = ((a / 2 ^ s : Nat) : Int) := by
    have hpow : ((2 : Int) ^ s) = ((2 ^ s : Nat) : Int) := by simp
    have hpos : (0 : Int) < ((2 ^ s : Nat) : Int) := by have := Nat.two_pow_pos s; omega
    rw [hpow, int_fdiv_eq_ediv_pos (a : Int) ((2 ^ s : Nat) : Int) hpos]
    exact (Int.natCast_ediv a (2 ^ s)).symm
  rw [hfdiv, ← Nat.shiftRight_eq_div_pow]
  have hle : a >>> s ≤ a := by rw [Nat.shiftRight_eq_div_pow]; exact Nat.div_le_self a _
  exact fxWrap_nat (Nat.lt_of_le_of_lt hle ha)

private theorem fxShl_nat {a s : Nat} (ha : a < 1152921504606846976) (hs : s < 64)
    (hlt : a <<< s < 1152921504606846976) :
    aFxShlInt (a : Int) (s : Int) = ((a <<< s : Nat) : Int) := by
  simp only [aFxShlInt, Int.ofNat_eq_natCast]
  rw [fxWrap_nat (n := s) (by omega), emod_nat_lt (n := a) (by omega)]
  have hs64 : (Int.emod (s : Int) 64).toNat = s := by
    have : Int.emod (s : Int) 64 = (s : Int) := Int.emod_eq_of_lt (by omega) (by omega)
    simp only [this, Int.toNat_natCast]
  rw [hs64]
  exact fxWrap_nat hlt

private theorem testBit_add_pow2 (a b m k : Nat) (ha : a < 2 ^ m) :
    (a + 2 ^ m * b).testBit k = if k < m then a.testBit k else b.testBit (k - m) := by
  by_cases hk : k < m
  · simp only [hk, ↓reduceIte]
    have hdiv_pow : 2 ^ m = 2 ^ k * 2 ^ (m - k) := by
      rw [← Nat.pow_add]; congr 1; omega
    have hpos : 0 < 2 ^ k := Nat.two_pow_pos k
    have hdiv_eq : (a + 2 ^ m * b) / 2 ^ k = a / 2 ^ k + 2 ^ (m - k) * b := by
      rw [hdiv_pow, Nat.mul_assoc, Nat.add_mul_div_left a (2 ^ (m - k) * b) hpos]
    have h2dvd : 2 ∣ 2 ^ (m - k) := by
      refine ⟨2 ^ (m - k - 1), ?_⟩
      have h1 : m - k = (m - k - 1) + 1 := by omega
      conv => lhs; rw [h1, Nat.pow_succ, Nat.mul_comm]
    rcases h2dvd with ⟨q, hq⟩
    have hmod : (a / 2 ^ k + 2 ^ (m - k) * b) % 2 = (a / 2 ^ k) % 2 := by
      rw [hq, Nat.mul_assoc, Nat.add_mul_mod_self_left]
    simp only [Nat.testBit, Nat.shiftRight_eq_div_pow, hdiv_eq, Nat.one_and_eq_mod_two, hmod]
  · simp only [hk, ↓reduceIte]
    have hge : m ≤ k := by omega
    have hpow_eq : 2 ^ k = 2 ^ m * 2 ^ (k - m) := by
      rw [← Nat.pow_add]; congr 1; omega
    have hdiv_m : (a + 2 ^ m * b) / 2 ^ m = b := by
      rw [Nat.add_mul_div_left a b (Nat.two_pow_pos m), Nat.div_eq_of_lt ha, Nat.zero_add]
    have hdiv_k : (a + 2 ^ m * b) / 2 ^ k = b / 2 ^ (k - m) := by
      rw [hpow_eq, ← Nat.div_div_eq_div_mul, hdiv_m]
    simp only [Nat.testBit, Nat.shiftRight_eq_div_pow, hdiv_k]

/-! ## Section 2: 61-Bit SplitMix61 Permutation Bijection -/

private def toU61 (x : Int) : Nat := (Int.emod x aFxModVal).toNat

private theorem toU61_lt (x : Int) : toU61 x < 2305843009213693952 := by
  unfold toU61
  have h0 : 0 ≤ Int.emod x aFxModVal := Int.emod_nonneg x (by simp [aFxModVal])
  have h1 : Int.emod x aFxModVal < aFxModVal := Int.emod_lt_of_pos x (by simp [aFxModVal])
  simp only [aFxModVal] at h0 h1 ⊢; omega

private theorem aFxWrap_bounds (n : Int) : -aFxHalf ≤ aFxWrap n ∧ aFxWrap n < aFxHalf := by
  simp only [aFxWrap, aFxModVal, aFxHalf]
  have h0 : 0 ≤ Int.emod n 2305843009213693952 := Int.emod_nonneg n (by omega)
  have h1 : Int.emod n 2305843009213693952 < 2305843009213693952 := Int.emod_lt_of_pos n (by omega)
  split <;> omega

private theorem aFxWrap_toU61 {x : Int} (h1 : -aFxHalf ≤ x) (h2 : x < aFxHalf) :
    aFxWrap ((toU61 x : Nat) : Int) = x := by
  unfold toU61
  simp only [aFxWrap, aFxModVal, aFxHalf] at h1 h2 ⊢
  change (if ((x % 2305843009213693952).toNat : Int) % 2305843009213693952 ≥ 1152921504606846976
          then ((x % 2305843009213693952).toNat : Int) % 2305843009213693952 - 2305843009213693952
          else ((x % 2305843009213693952).toNat : Int) % 2305843009213693952) = x
  split <;> omega

private theorem toU61_aFxWrap (n : Int) : toU61 (aFxWrap n) = toU61 n := by
  unfold toU61
  simp only [aFxWrap, aFxModVal, aFxHalf]
  change ((if n % 2305843009213693952 ≥ 1152921504606846976
           then n % 2305843009213693952 - 2305843009213693952
           else n % 2305843009213693952) % 2305843009213693952).toNat = (n % 2305843009213693952).toNat
  split <;> omega

private theorem toU61_nat_mod (n : Nat) : toU61 (n : Int) = n % 2305843009213693952 := by
  unfold toU61; simp only [aFxModVal]
  change ((n : Int) % 2305843009213693952).toNat = n % 2305843009213693952
  omega

private theorem toU61_aFxXorInt (a b : Int) :
    toU61 (aFxXorInt a b) = toU61 a ^^^ toU61 b := by
  unfold aFxXorInt; rw [toU61_aFxWrap, Int.ofNat_eq_natCast, toU61_nat_mod]
  have hlt : toU61 a ^^^ toU61 b < 2305843009213693952 :=
    Nat.xor_lt_two_pow (n := 61) (toU61_lt a) (toU61_lt b)
  exact Nat.mod_eq_of_lt hlt

private theorem toU61_aFxMulInt (a b : Int) :
    toU61 (aFxMulInt a b) = (toU61 a * toU61 b) % 2305843009213693952 := by
  unfold aFxMulInt; rw [toU61_aFxWrap]
  have ha : (aFxWrap a) % 2305843009213693952 = ((toU61 a : Nat) : Int) := by
    have h := toU61_aFxWrap a; unfold toU61 at h ⊢; simp only [aFxModVal] at h ⊢
    change (aFxWrap a) % 2305843009213693952 = ((a % 2305843009213693952).toNat : Int)
    change ((aFxWrap a) % 2305843009213693952).toNat = (a % 2305843009213693952).toNat at h
    omega
  have hb : (aFxWrap b) % 2305843009213693952 = ((toU61 b : Nat) : Int) := by
    have h := toU61_aFxWrap b; unfold toU61 at h ⊢; simp only [aFxModVal] at h ⊢
    change (aFxWrap b) % 2305843009213693952 = ((b % 2305843009213693952).toNat : Int)
    change ((aFxWrap b) % 2305843009213693952).toNat = (b % 2305843009213693952).toNat at h
    omega
  have hm : (aFxWrap a * aFxWrap b) % 2305843009213693952 =
      (((toU61 a : Nat) : Int) * ((toU61 b : Nat) : Int)) % 2305843009213693952 := by
    rw [Int.mul_emod, ha, hb]
  have h1 : toU61 (aFxWrap a * aFxWrap b) = ((aFxWrap a * aFxWrap b) % 2305843009213693952).toNat := rfl
  rw [h1, hm, ← Int.natCast_mul]
  change (((toU61 a * toU61 b : Nat) : Int) % 2305843009213693952).toNat = (toU61 a * toU61 b) % 2305843009213693952
  omega

private theorem toU61_shr31_mask (x : Int) :
    toU61 (aFxAndInt (aFxShrInt x 31) 1073741823) = toU61 x >>> 31 := by
  have hs31 : (Int.emod (aFxWrap 31) 64).toNat = 31 := by decide
  have hp31 : (2 : Int) ^ 31 = 2147483648 := by decide
  have hm30 : toU61 1073741823 = 1073741823 := by decide
  unfold aFxAndInt aFxShrInt
  rw [hs31]; dsimp only; rw [hp31, toU61_aFxWrap, Int.ofNat_eq_natCast, toU61_nat_mod]
  change ((toU61 (aFxWrap (Int.fdiv (aFxWrap x) 2147483648)) &&& toU61 1073741823) % 2305843009213693952) =
    toU61 x >>> 31
  rw [hm30, toU61_aFxWrap, Nat.and_two_pow_sub_one_eq_mod (n := 30), Nat.shiftRight_eq_div_pow]
  have h230 : 2 ^ 30 = 1073741824 := by decide
  have h231 : 2 ^ 31 = 2147483648 := by decide
  rw [h230, h231, int_fdiv_eq_ediv_pos _ _ (by omega)]
  have hlt : toU61 (aFxWrap x / 2147483648) % 1073741824 < 2305843009213693952 :=
    Nat.lt_of_lt_of_le (Nat.mod_lt _ (by omega)) (by omega)
  rw [Nat.mod_eq_of_lt hlt]
  change ((if x % 2305843009213693952 ≥ 1152921504606846976
           then x % 2305843009213693952 - 2305843009213693952
           else x % 2305843009213693952) / 2147483648 % 2305843009213693952).toNat % 1073741824 =
    (x % 2305843009213693952).toNat / 2147483648
  split <;> omega

private theorem toU61_shr30_mask (x : Int) :
    toU61 (aFxAndInt (aFxShrInt x 30) 2147483647) = toU61 x >>> 30 := by
  have hs30 : (Int.emod (aFxWrap 30) 64).toNat = 30 := by decide
  have hp30 : (2 : Int) ^ 30 = 1073741824 := by decide
  have hm31 : toU61 2147483647 = 2147483647 := by decide
  unfold aFxAndInt aFxShrInt
  rw [hs30]; dsimp only; rw [hp30, toU61_aFxWrap, Int.ofNat_eq_natCast, toU61_nat_mod]
  change ((toU61 (aFxWrap (Int.fdiv (aFxWrap x) 1073741824)) &&& toU61 2147483647) % 2305843009213693952) =
    toU61 x >>> 30
  rw [hm31, toU61_aFxWrap, Nat.and_two_pow_sub_one_eq_mod (n := 31), Nat.shiftRight_eq_div_pow]
  have h231 : 2 ^ 31 = 2147483648 := by decide
  have h230 : 2 ^ 30 = 1073741824 := by decide
  rw [h231, h230, int_fdiv_eq_ediv_pos _ _ (by omega)]
  have hlt : toU61 (aFxWrap x / 1073741824) % 2147483648 < 2305843009213693952 :=
    Nat.lt_of_lt_of_le (Nat.mod_lt _ (by omega)) (by omega)
  rw [Nat.mod_eq_of_lt hlt]
  change ((if x % 2305843009213693952 ≥ 1152921504606846976
           then x % 2305843009213693952 - 2305843009213693952
           else x % 2305843009213693952) / 1073741824 % 2305843009213693952).toNat % 2147483648 =
    (x % 2305843009213693952).toNat / 1073741824
  split <;> omega

private theorem xor_shr31_invol (u : Nat) (hu : u < 2305843009213693952) :
    (u ^^^ (u >>> 31)) ^^^ ((u ^^^ (u >>> 31)) >>> 31) = u := by
  apply Nat.eq_of_testBit_eq; intro k
  rw [Nat.testBit_xor, Nat.testBit_shiftRight, Nat.testBit_xor, Nat.testBit_xor,
      Nat.testBit_shiftRight, Nat.testBit_shiftRight]
  have hzero : u.testBit (31 + (31 + k)) = false := by
    have hpow : 2305843009213693952 ≤ 2 ^ (31 + (31 + k)) := by
      have h61 : (2305843009213693952 : Nat) = 2 ^ 61 := by decide
      rw [h61]; exact Nat.pow_le_pow_right (by omega) (by omega)
    exact Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hu hpow)
  rw [hzero, Bool.xor_false]
  cases (u.testBit k) <;> cases (u.testBit (31 + k)) <;> rfl

private theorem xor_shr30_left_inv (u : Nat) (hu : u < 2305843009213693952) :
    let y := u ^^^ (u >>> 30)
    let z := y ^^^ (y >>> 30)
    z ^^^ (z >>> 60) = u := by
  dsimp only
  apply Nat.eq_of_testBit_eq; intro k
  simp only [Nat.testBit_xor, Nat.testBit_shiftRight]
  have hz : ∀ n : Nat, 61 ≤ n → u.testBit n = false := by
    intro n hn
    have h61 : (2305843009213693952 : Nat) = 2 ^ 61 := by decide
    exact Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hu (by rw [h61]; exact Nat.pow_le_pow_right (by omega) hn))
  rw [hz (30 + (60 + k)) (by omega), hz (30 + (30 + (60 + k))) (by omega)]
  by_cases hk : k = 0
  · subst hk
    simp only [Nat.add_zero]
    cases (u.testBit 0) <;> cases (u.testBit 30) <;> cases (u.testBit 60) <;> rfl
  · rw [hz (60 + k) (by omega), hz (30 + (30 + k)) (by omega)]
    cases (u.testBit k) <;> cases (u.testBit (30 + k)) <;> rfl

private theorem xor_shr30_right_inv (y : Nat) (hy : y < 2305843009213693952) :
    let z := y ^^^ (y >>> 30)
    let u := z ^^^ (z >>> 60)
    u ^^^ (u >>> 30) = y := by
  dsimp only
  apply Nat.eq_of_testBit_eq; intro k
  simp only [Nat.testBit_xor, Nat.testBit_shiftRight]
  have hz : ∀ n : Nat, 61 ≤ n → y.testBit n = false := by
    intro n hn
    have h61 : (2305843009213693952 : Nat) = 2 ^ 61 := by decide
    exact Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hy (by rw [h61]; exact Nat.pow_le_pow_right (by omega) hn))
  rw [hz (30 + (60 + k)) (by omega), hz (60 + (30 + k)) (by omega), hz (30 + (60 + (30 + k))) (by omega)]
  by_cases hk : k = 0
  · subst hk
    simp only [Nat.add_zero]
    cases (y.testBit 0) <;> cases (y.testBit 30) <;> cases (y.testBit 60) <;> rfl
  · rw [hz (60 + k) (by omega), hz (30 + (30 + k)) (by omega)]
    cases (y.testBit k) <;> cases (y.testBit (30 + k)) <;> rfl

/-- Explicit two-sided inverse of `swiss-hash` on the 61-bit signed fixnum domain `[-2^60, 2^60)`. -/
def swissHashInv (y : Int) : Int :=
  let u3 := toU61 y
  let z := u3 ^^^ (u3 >>> 30)
  let u2 := z ^^^ (z >>> 60)
  let u1 := (u2 * 341911336640623059) % 2305843009213693952
  let u := u1 ^^^ (u1 >>> 31)
  aFxWrap (u : Int)

private theorem mul_mod61_inv_left (u : Nat) (hu : u < 2305843009213693952) :
    (((u * 861740826845236827) % 2305843009213693952) * 341911336640623059) % 2305843009213693952 = u := by
  have hinv : (861740826845236827 * 341911336640623059) % 2305843009213693952 = 1 := by decide
  rw [Nat.mod_mul_mod, Nat.mul_assoc, Nat.mul_mod, hinv, Nat.mul_one, Nat.mod_mod, Nat.mod_eq_of_lt hu]

private theorem mul_mod61_inv_right (v : Nat) (hv : v < 2305843009213693952) :
    (((v * 341911336640623059) % 2305843009213693952) * 861740826845236827) % 2305843009213693952 = v := by
  have hinv : (341911336640623059 * 861740826845236827) % 2305843009213693952 = 1 := by decide
  rw [Nat.mod_mul_mod, Nat.mul_assoc, Nat.mul_mod, hinv, Nat.mul_one, Nat.mod_mod, Nat.mod_eq_of_lt hv]

/-- Theorem 1 (61-Bit Hash Bijection): `swiss-hash` is a true bijection (both injective and surjective,
    with explicit two-sided inverse `swissHashInv`) on the full 61-bit signed fixnum domain `[-2^60, 2^60)`. -/
theorem swiss_hash_bijective :
    (∀ x : Int, -aFxHalf ≤ swiss_map_swiss_hash_typed x ∧ swiss_map_swiss_hash_typed x < aFxHalf) ∧
    (∀ x : Int, -aFxHalf ≤ x → x < aFxHalf → swissHashInv (swiss_map_swiss_hash_typed x) = x) ∧
    (∀ y : Int, -aFxHalf ≤ y → y < aFxHalf →
      -aFxHalf ≤ swissHashInv y ∧ swissHashInv y < aFxHalf ∧ swiss_map_swiss_hash_typed (swissHashInv y) = y) ∧
    (∀ x y : Int, -aFxHalf ≤ x → x < aFxHalf → -aFxHalf ≤ y → y < aFxHalf →
      swiss_map_swiss_hash_typed x = swiss_map_swiss_hash_typed y → x = y) := by
  have hto_hash : ∀ x : Int,
      let u1 := toU61 x ^^^ (toU61 x >>> 31)
      let u2 := (u1 * 861740826845236827) % 2305843009213693952
      toU61 (swiss_map_swiss_hash_typed x) = u2 ^^^ (u2 >>> 30) := by
    intro x; dsimp only; unfold swiss_map_swiss_hash_typed; dsimp only
    rw [toU61_aFxXorInt, toU61_shr30_mask, toU61_aFxMulInt, toU61_aFxXorInt, toU61_shr31_mask]
    have hm : toU61 861740826845236827 = 861740826845236827 := by decide
    rw [hm]
  have hrange : ∀ x : Int, -aFxHalf ≤ swiss_map_swiss_hash_typed x ∧ swiss_map_swiss_hash_typed x < aFxHalf := by
    intro x; unfold swiss_map_swiss_hash_typed; dsimp only; unfold aFxXorInt; exact aFxWrap_bounds _
  have hleft : ∀ x : Int, -aFxHalf ≤ x → x < aFxHalf → swissHashInv (swiss_map_swiss_hash_typed x) = x := by
    intro x hx0 hx1
    unfold swissHashInv; dsimp only
    rw [hto_hash x]
    have hu1_lt : toU61 x ^^^ (toU61 x >>> 31) < 2305843009213693952 :=
      Nat.xor_lt_two_pow (n := 61) (toU61_lt x) (Nat.lt_of_le_of_lt (by rw [Nat.shiftRight_eq_div_pow]; exact Nat.div_le_self _ _) (toU61_lt x))
    have hu2_lt : ((toU61 x ^^^ (toU61 x >>> 31)) * 861740826845236827) % 2305843009213693952 < 2305843009213693952 :=
      Nat.mod_lt _ (by omega)
    have hstep1 := xor_shr30_left_inv _ hu2_lt
    dsimp only at hstep1
    rw [hstep1, mul_mod61_inv_left _ hu1_lt, xor_shr31_invol _ (toU61_lt x)]
    exact aFxWrap_toU61 hx0 hx1
  have hright : ∀ y : Int, -aFxHalf ≤ y → y < aFxHalf →
      -aFxHalf ≤ swissHashInv y ∧ swissHashInv y < aFxHalf ∧ swiss_map_swiss_hash_typed (swissHashInv y) = y := by
    intro y hy0 hy1
    have hinv_b : -aFxHalf ≤ swissHashInv y ∧ swissHashInv y < aFxHalf := aFxWrap_bounds _
    refine ⟨hinv_b.1, hinv_b.2, ?_⟩
    have hto : toU61 (swiss_map_swiss_hash_typed (swissHashInv y)) = toU61 y := by
      rw [hto_hash (swissHashInv y)]
      have hinv_u : toU61 (swissHashInv y) =
          let u3 := toU61 y; let z := u3 ^^^ (u3 >>> 30); let u2 := z ^^^ (z >>> 60)
          let u1 := (u2 * 341911336640623059) % 2305843009213693952
          u1 ^^^ (u1 >>> 31) := by
        unfold swissHashInv; dsimp only; rw [toU61_aFxWrap, toU61_nat_mod]
        have hu1_lt : (((toU61 y ^^^ (toU61 y >>> 30)) ^^^ ((toU61 y ^^^ (toU61 y >>> 30)) >>> 60)) * 341911336640623059) % 2305843009213693952 < 2305843009213693952 :=
          Nat.mod_lt _ (by omega)
        let u1 := (((toU61 y ^^^ (toU61 y >>> 30)) ^^^ ((toU61 y ^^^ (toU61 y >>> 30)) >>> 60)) * 341911336640623059) % 2305843009213693952
        have hlt : u1 ^^^ (u1 >>> 31) < 2305843009213693952 :=
          Nat.xor_lt_two_pow (n := 61) hu1_lt (Nat.lt_of_le_of_lt (by rw [Nat.shiftRight_eq_div_pow]; exact Nat.div_le_self _ _) hu1_lt)
        exact Nat.mod_eq_of_lt hlt
      rw [hinv_u]; dsimp only
      have hu1_lt : (((toU61 y ^^^ (toU61 y >>> 30)) ^^^ ((toU61 y ^^^ (toU61 y >>> 30)) >>> 60)) * 341911336640623059) % 2305843009213693952 < 2305843009213693952 :=
        Nat.mod_lt _ (by omega)
      have hz_lt : toU61 y ^^^ (toU61 y >>> 30) < 2305843009213693952 :=
        Nat.xor_lt_two_pow (n := 61) (toU61_lt y) (Nat.lt_of_le_of_lt (by rw [Nat.shiftRight_eq_div_pow]; exact Nat.div_le_self _ _) (toU61_lt y))
      have hu2_lt : (toU61 y ^^^ (toU61 y >>> 30)) ^^^ ((toU61 y ^^^ (toU61 y >>> 30)) >>> 60) < 2305843009213693952 :=
        Nat.xor_lt_two_pow (n := 61) hz_lt (Nat.lt_of_le_of_lt (by rw [Nat.shiftRight_eq_div_pow]; exact Nat.div_le_self _ _) hz_lt)
      rw [xor_shr31_invol _ hu1_lt, mul_mod61_inv_right _ hu2_lt]
      exact xor_shr30_right_inv _ (toU61_lt y)
    have hhi := hrange (swissHashInv y)
    calc swiss_map_swiss_hash_typed (swissHashInv y)
      _ = aFxWrap ((toU61 (swiss_map_swiss_hash_typed (swissHashInv y)) : Nat) : Int) := (aFxWrap_toU61 hhi.1 hhi.2).symm
      _ = aFxWrap ((toU61 y : Nat) : Int) := by rw [hto]
      _ = y := aFxWrap_toU61 hy0 hy1
  have hinj : ∀ x y : Int, -aFxHalf ≤ x → x < aFxHalf → -aFxHalf ≤ y → y < aFxHalf →
      swiss_map_swiss_hash_typed x = swiss_map_swiss_hash_typed y → x = y := by
    intro x y hx0 hx1 hy0 hy1 heq
    calc x = swissHashInv (swiss_map_swiss_hash_typed x) := (hleft x hx0 hx1).symm
         _ = swissHashInv (swiss_map_swiss_hash_typed y) := by rw [heq]
         _ = y := hleft y hy0 hy1
  exact ⟨hrange, hleft, hright, hinj⟩

/-! ## Section 3: Sentinel Tag Pinning, H2 Disjointness, Control Partition, MSB & H1 Group Bounds -/

/-- Theorem 2 (Exact Sentinel Tag Pinning): `CTRL-EMPTY` is pinned to `128 (0x80)` and
    `CTRL-DELETED` is pinned to `254 (0xFE)`, agreeing with `swiss-ctrl-empty?` and
    `swiss-ctrl-deleted?` (all expanding single-source `sw-empty-tag-expr` / `sw-deleted-tag-expr`). -/
theorem ctrl_sentinels_pinned :
    swiss_map_ctrl_empty_typed = 128 ∧
    swiss_map_ctrl_deleted_typed = 254 ∧
    swiss_map_swiss_ctrl_empty_p_typed swiss_map_ctrl_empty_typed = true ∧
    swiss_map_swiss_ctrl_deleted_p_typed swiss_map_ctrl_deleted_typed = true ∧
    (∀ b : Int, -aFxHalf ≤ b → b < aFxHalf →
      (swiss_map_swiss_ctrl_empty_p_typed b = true ↔ b = 128)) ∧
    (∀ b : Int, -aFxHalf ≤ b → b < aFxHalf →
      (swiss_map_swiss_ctrl_deleted_p_typed b = true ↔ b = 254)) := by
  refine ⟨rfl, rfl, by decide, by decide, ?_, ?_⟩
  · intro b hb0 hb1
    unfold swiss_map_swiss_ctrl_empty_p_typed
    rw [fxWrap_eq_self hb0 hb1,
        fxWrap_eq_self (n := 128) (by simp [aFxHalf]) (by simp [aFxHalf]),
        decide_eq_true_eq]
  · intro b hb0 hb1
    unfold swiss_map_swiss_ctrl_deleted_p_typed
    rw [fxWrap_eq_self hb0 hb1,
        fxWrap_eq_self (n := 254) (by simp [aFxHalf]) (by simp [aFxHalf]),
        decide_eq_true_eq]

/-- Theorem 3: 7-bit H2 fingerprint always lies in `[0, 127]` and never collides with EMPTY (128) or DELETED (254). -/
theorem h2_disjoint_from_sentinels (h : Int) :
    0 ≤ swiss_map_swiss_h2_typed h ∧
    swiss_map_swiss_h2_typed h ≤ 127 ∧
    swiss_map_swiss_h2_typed h ≠ swiss_map_ctrl_empty_typed ∧
    swiss_map_swiss_h2_typed h ≠ swiss_map_ctrl_deleted_typed := by
  simp only [swiss_map_swiss_h2_typed, swiss_map_ctrl_empty_typed, swiss_map_ctrl_deleted_typed,
             aFxAndInt, Int.ofNat_eq_natCast]
  have h127 : (Int.emod (127 : Int) aFxModVal).toNat = 127 := emod_nat_lt (n := 127) (by omega)
  rw [h127]
  have hle : ((Int.emod h aFxModVal).toNat &&& 127) ≤ 127 := Nat.and_le_right
  rw [fxWrap_nat (by omega)]
  omega

/-- Valid SwissTable control byte predicate: FULL (0..127), EMPTY (128), or DELETED (254). -/
def IsValidCtrlByte (b : Nat) : Prop := b < 128 ∨ b = 128 ∨ b = 254

/-- Theorem 4: Valid SwissTable control bytes partition cleanly into FULL, EMPTY, and DELETED. -/
theorem ctrl_states_disjoint_partition (b : Nat) (hv : IsValidCtrlByte b) :
    (swiss_map_swiss_ctrl_full_p_typed (b : Int) = true ∨
     swiss_map_swiss_ctrl_empty_p_typed (b : Int) = true ∨
     swiss_map_swiss_ctrl_deleted_p_typed (b : Int) = true) ∧
    ¬ (swiss_map_swiss_ctrl_full_p_typed (b : Int) = true ∧
       swiss_map_swiss_ctrl_empty_p_typed (b : Int) = true) ∧
    ¬ (swiss_map_swiss_ctrl_full_p_typed (b : Int) = true ∧
       swiss_map_swiss_ctrl_deleted_p_typed (b : Int) = true) ∧
    ¬ (swiss_map_swiss_ctrl_empty_p_typed (b : Int) = true ∧
       swiss_map_swiss_ctrl_deleted_p_typed (b : Int) = true) := by
  have hlt : b < 1152921504606846976 := by rcases hv with h | rfl | rfl <;> omega
  simp only [swiss_map_swiss_ctrl_full_p_typed, swiss_map_swiss_ctrl_empty_p_typed,
             swiss_map_swiss_ctrl_deleted_p_typed, Bool.and_eq_true, decide_eq_true_eq]
  rw [fxWrap_nat hlt,
      fxWrap_eq_self (n := 0) (by simp [aFxHalf]) (by simp [aFxHalf]),
      fxWrap_eq_self (n := 128) (by simp [aFxHalf]) (by simp [aFxHalf]),
      fxWrap_eq_self (n := 254) (by simp [aFxHalf]) (by simp [aFxHalf])]
  rcases hv with h | rfl | rfl <;> omega

/-- Theorem 5 (`EMPTY | DELETED <-> bit 7 == 1`): on every valid control byte `b`,
    `swiss-ctrl-msb?(b)` holds iff bit 7 of `b` is 1, iff `b` is EMPTY (128) or DELETED (254),
    and iff `¬ swiss-ctrl-full?(b)`. -/
theorem ctrl_msb_iff_avail (b : Nat) (hv : IsValidCtrlByte b) :
    (swiss_map_swiss_ctrl_msb_p_typed (b : Int) = true ↔ b.testBit 7 = true) ∧
    (swiss_map_swiss_ctrl_msb_p_typed (b : Int) = true ↔
      swiss_map_swiss_ctrl_empty_p_typed (b : Int) = true ∨
      swiss_map_swiss_ctrl_deleted_p_typed (b : Int) = true) ∧
    (swiss_map_swiss_ctrl_msb_p_typed (b : Int) = false ↔
      swiss_map_swiss_ctrl_full_p_typed (b : Int) = true) := by
  have hb256 : b < 256 := by rcases hv with h | rfl | rfl <;> omega
  have hand : aFxAndInt (b : Int) 255 = (b : Int) := by
    have h := fxAnd_nat (a := b) (b := 255) (by omega) (by omega)
    rw [Nat.and_two_pow_sub_one_eq_mod (n := 8), Nat.mod_eq_of_lt hb256] at h
    exact h
  have hbit7 : b.testBit 7 = true ↔ 128 ≤ b := by
    simp only [Nat.testBit, Nat.shiftRight_eq_div_pow, Nat.one_and_eq_mod_two]
    have h128 : 2 ^ 7 = 128 := by decide
    rw [h128]
    by_cases hge : 128 ≤ b
    · have hd : b / 128 = 1 := by omega
      rw [hd]; simp [hge]
    · have hd : b / 128 = 0 := by omega
      rw [hd]; simp [hge]
  simp only [swiss_map_swiss_ctrl_msb_p_typed, swiss_map_swiss_ctrl_empty_p_typed,
             swiss_map_swiss_ctrl_deleted_p_typed, swiss_map_swiss_ctrl_full_p_typed,
             Bool.and_eq_true, decide_eq_true_eq, decide_eq_false_iff_not]
  rw [hand, fxWrap_nat (by omega),
      fxWrap_eq_self (n := 0) (by simp [aFxHalf]) (by simp [aFxHalf]),
      fxWrap_eq_self (n := 128) (by simp [aFxHalf]) (by simp [aFxHalf]),
      fxWrap_eq_self (n := 254) (by simp [aFxHalf]) (by simp [aFxHalf])]
  rcases hv with h | rfl | rfl
  · refine ⟨⟨fun hc => by omega, fun hb => by have := hbit7.mp hb; omega⟩,
            ⟨fun hc => by omega, fun hc => by omega⟩,
            ⟨fun _ => by omega, fun _ => by omega⟩⟩
  · refine ⟨⟨fun _ => by decide, fun _ => by omega⟩,
            ⟨fun _ => Or.inl rfl, fun _ => by omega⟩,
            ⟨fun hc => by omega, fun hc => by omega⟩⟩
  · refine ⟨⟨fun _ => by decide, fun _ => by omega⟩,
            ⟨fun _ => Or.inr rfl, fun _ => by omega⟩,
            ⟨fun hc => by omega, fun hc => by omega⟩⟩

/-- Theorem 6: Initial group index `swiss-h1(h, 2^m - 1)` always lies in `[0, 2^m)`. -/
theorem h1_in_group_bounds (h : Int) (m : Nat) (hm : m ≤ 59) :
    0 ≤ swiss_map_swiss_h1_typed h ((2 ^ m - 1 : Nat) : Int) ∧
    swiss_map_swiss_h1_typed h ((2 ^ m - 1 : Nat) : Int) < ((2 ^ m : Nat) : Int) := by
  have hpow_pos : 1 ≤ 2 ^ m := Nat.one_le_two_pow
  have hpow_lt : 2 ^ m ≤ 2 ^ 59 := Nat.pow_le_pow_right (by omega) hm
  have hmask_lt : 2 ^ m - 1 < 1152921504606846976 := by omega
  simp only [swiss_map_swiss_h1_typed, aFxAndInt, Int.ofNat_eq_natCast]
  rw [emod_nat_lt (by omega)]
  have hle : ((Int.emod (aFxShrInt h 7) aFxModVal).toNat &&& (2 ^ m - 1)) ≤ 2 ^ m - 1 := Nat.and_le_right
  rw [fxWrap_nat (by omega)]
  omega

/-! ## Section 4: Trusted SIMD16 Primitive Spec Models & Extracted Mask Combinator Proofs -/

/-- Abstract 16-lane specification model for trusted compiler/runtime SIMD16 primitive
    `(u8-vec-eq16-mask ctrl base tag)` (not mechanically extracted from backend lowering;
    cross-target lowering parity is tested by `tests/regress/u8_vec_mask16_simd.aln`). -/
def simdEq16MaskGo (ctrl : Nat → Nat) (base tag : Nat) : Nat → Nat
  | 0 => 0
  | k + 1 =>
    let rest := simdEq16MaskGo ctrl base tag k
    if ctrl (base + k) % 256 = tag % 256 then rest ||| (1 <<< k) else rest

/-- 16-bit equality bitmask model for control group `ctrl[base .. base + 15]` against byte `tag & 255`. -/
def simdEq16Mask (ctrl : Nat → Nat) (base tag : Nat) : Nat :=
  simdEq16MaskGo ctrl base tag 16

/-- Abstract 16-lane specification model for trusted compiler/runtime SIMD16 primitive
    `(u8-vec-msb16-mask ctrl base)`, bridged through extracted `swiss-ctrl-msb?`
    (cross-target lowering parity is tested by `tests/regress/u8_vec_mask16_simd.aln`). -/
def simdMsb16MaskGo (ctrl : Nat → Nat) (base : Nat) : Nat → Nat
  | 0 => 0
  | k + 1 =>
    let rest := simdMsb16MaskGo ctrl base k
    if swiss_map_swiss_ctrl_msb_p_typed ((ctrl (base + k) % 256 : Nat) : Int) then rest ||| (1 <<< k) else rest

/-- 16-bit MSB (bit 7 == 1) bitmask for control group `ctrl[base .. base + 15]`. -/
def simdMsb16Mask (ctrl : Nat → Nat) (base : Nat) : Nat :=
  simdMsb16MaskGo ctrl base 16

private theorem testBit_one_shl (k j : Nat) : (1 <<< k).testBit j = decide (k = j) := by
  have h1 : (1 <<< k : Nat) = 2 ^ k := by rw [Nat.shiftLeft_eq, Nat.one_mul]
  rw [h1, Nat.testBit_two_pow]

private theorem simdEq16MaskGo_spec (ctrl : Nat → Nat) (base tag : Nat) :
    ∀ n : Nat,
      simdEq16MaskGo ctrl base tag n < 2 ^ n ∧
      (∀ j : Nat, (simdEq16MaskGo ctrl base tag n).testBit j =
        (decide (j < n) && decide (ctrl (base + j) % 256 = tag % 256))) := by
  intro n
  induction n with
  | zero =>
    refine ⟨by simp [simdEq16MaskGo], fun j => by simp [simdEq16MaskGo]⟩
  | succ k ih =>
    rcases ih with ⟨hlt, htb⟩
    have hlt1 : simdEq16MaskGo ctrl base tag k < 2 ^ (k + 1) :=
      Nat.lt_of_lt_of_le hlt (Nat.pow_le_pow_right (by omega) (by omega))
    have hsh : 1 <<< k < 2 ^ (k + 1) := by
      rw [Nat.shiftLeft_eq, Nat.one_mul, Nat.pow_succ]; omega
    constructor
    · simp only [simdEq16MaskGo]
      split
      · exact Nat.or_lt_two_pow hlt1 hsh
      · exact hlt1
    · intro j
      simp only [simdEq16MaskGo]
      by_cases heq : ctrl (base + k) % 256 = tag % 256
      · simp only [heq, ↓reduceIte, Nat.testBit_or, htb, testBit_one_shl]
        by_cases hjk : j = k
        · subst hjk; simp [heq]
        · have hne : k ≠ j := Ne.symm hjk
          have hlt_iff : decide (j < k) = decide (j < k + 1) := by
            by_cases h1 : j < k <;> simp [h1, show j < k + 1 ↔ j < k by omega]
          simp [hne, hlt_iff]
      · simp only [heq, ↓reduceIte, htb]
        by_cases hjk : j = k
        · subst hjk; simp [heq]
        · have hlt_iff : decide (j < k) = decide (j < k + 1) := by
            by_cases h1 : j < k <;> simp [h1, show j < k + 1 ↔ j < k by omega]
          simp [hlt_iff]

private theorem simdMsb16MaskGo_spec (ctrl : Nat → Nat) (base : Nat) :
    ∀ n : Nat,
      simdMsb16MaskGo ctrl base n < 2 ^ n ∧
      (∀ j : Nat, (simdMsb16MaskGo ctrl base n).testBit j =
        (decide (j < n) && swiss_map_swiss_ctrl_msb_p_typed ((ctrl (base + j) % 256 : Nat) : Int))) := by
  intro n
  induction n with
  | zero =>
    refine ⟨by simp [simdMsb16MaskGo], fun j => by simp [simdMsb16MaskGo]⟩
  | succ k ih =>
    rcases ih with ⟨hlt, htb⟩
    have hlt1 : simdMsb16MaskGo ctrl base k < 2 ^ (k + 1) :=
      Nat.lt_of_lt_of_le hlt (Nat.pow_le_pow_right (by omega) (by omega))
    have hsh : 1 <<< k < 2 ^ (k + 1) := by
      rw [Nat.shiftLeft_eq, Nat.one_mul, Nat.pow_succ]; omega
    constructor
    · simp only [simdMsb16MaskGo]
      split
      · exact Nat.or_lt_two_pow hlt1 hsh
      · exact hlt1
    · intro j
      simp only [simdMsb16MaskGo]
      cases hmsb : swiss_map_swiss_ctrl_msb_p_typed ((ctrl (base + k) % 256 : Nat) : Int)
      · simp only [Bool.false_eq_true, ↓reduceIte, htb]
        by_cases hjk : j = k
        · subst hjk
          simp only [Nat.lt_irrefl, decide_false, Bool.false_and, Nat.lt_succ_self, decide_true,
                     Bool.true_and, hmsb]
        · have hlt_iff : decide (j < k) = decide (j < k + 1) := by
            by_cases h1 : j < k <;> simp [h1, show j < k + 1 ↔ j < k by omega]
          rw [hlt_iff]
      · simp only [↓reduceIte, Nat.testBit_or, htb, testBit_one_shl]
        by_cases hjk : j = k
        · subst hjk
          simp only [Nat.lt_irrefl, decide_false, Bool.false_and, decide_true, Bool.false_or,
                     Nat.lt_succ_self, Bool.true_and, hmsb]
        · have hne : decide (k = j) = false := decide_eq_false (Ne.symm hjk)
          have hlt_iff : decide (j < k) = decide (j < k + 1) := by
            by_cases h1 : j < k <;> simp [h1, show j < k + 1 ↔ j < k by omega]
          rw [hne, Bool.or_false, hlt_iff]

private theorem exists_testBit_of_pos_pow :
    ∀ (n m : Nat), 0 < m → m < 2 ^ n → ∃ j : Nat, j < n ∧ m.testBit j = true := by
  intro n
  induction n with
  | zero => intro m hm0 hlt; simp at hlt; omega
  | succ k ih =>
    intro m hm0 hlt
    by_cases hodd : m % 2 = 1
    · refine ⟨0, Nat.zero_lt_succ k, ?_⟩
      simp only [Nat.testBit, Nat.shiftRight_zero, Nat.one_and_eq_mod_two, hodd]; decide
    · have hdiv_pos : 0 < m / 2 := by omega
      have hdiv_lt : m / 2 < 2 ^ k := by rw [Nat.pow_succ] at hlt; omega
      rcases ih (m / 2) hdiv_pos hdiv_lt with ⟨j, hj, htb⟩
      refine ⟨j + 1, Nat.succ_lt_succ hj, ?_⟩
      rw [Nat.testBit_succ]; exact htb

private theorem exists_testBit_of_pos {m : Nat} (hm0 : 0 < m) (hm16 : m < 65536) :
    ∃ j : Nat, j < 16 ∧ m.testBit j = true := by
  have h216 : 2 ^ 16 = 65536 := by decide
  exact exists_testBit_of_pos_pow 16 m hm0 (by rw [h216]; exact hm16)

/-- Theorem 7 (Abstract `u8-vec-eq16-mask` Model Spec): bit `j in 0..15` is 1 iff
    `ctrl[base + j] % 256 = tag % 256`, bits `>= 16` are 0, and `mask != 0` iff some lane matches. -/
theorem simd16_eq_mask_exact (ctrl : Nat → Nat) (base tag : Nat) :
    let m := simdEq16Mask ctrl base tag
    m < 65536 ∧
    (∀ j : Nat, j < 16 → (m.testBit j = true ↔ ctrl (base + j) % 256 = tag % 256)) ∧
    (∀ j : Nat, 16 ≤ j → m.testBit j = false) ∧
    (m ≠ 0 ↔ ∃ j : Nat, j < 16 ∧ ctrl (base + j) % 256 = tag % 256) := by
  have hsp := simdEq16MaskGo_spec ctrl base tag 16
  have h216 : 2 ^ 16 = 65536 := by decide
  dsimp only [simdEq16Mask]
  refine ⟨by rw [← h216]; exact hsp.1, ?_, ?_, ?_⟩
  · intro j hj
    rw [hsp.2 j]; simp [hj]
  · intro j hj
    rw [hsp.2 j]; have hnot : decide (j < 16) = false := decide_eq_false (by omega); rw [hnot]; rfl
  · constructor
    · intro hne
      have hpos : 0 < simdEq16MaskGo ctrl base tag 16 := Nat.pos_of_ne_zero hne
      rcases exists_testBit_of_pos hpos (by rw [← h216]; exact hsp.1) with ⟨j, hj, htb⟩
      refine ⟨j, hj, ?_⟩
      rw [hsp.2 j] at htb; simp [hj] at htb; exact htb
    · rintro ⟨j, hj, heq⟩ h0
      have htb := hsp.2 j
      rw [h0, Nat.zero_testBit] at htb
      simp [hj, heq] at htb

/-- All 16 bytes of control group `ctrl[base .. base + 15]` are valid SwissTable control bytes. -/
def ValidCtrlGroup16 (ctrl : Nat → Nat) (base : Nat) : Prop :=
  ∀ j : Nat, j < 16 → IsValidCtrlByte (ctrl (base + j))

/-- Theorem 8 (Abstract `u8-vec-msb16-mask` Model Spec): on every valid 16-byte control group,
    `simdMsb16Mask ctrl base < 65536`, bit `j < 16` is 1 iff `ctrl[base + j]` is EMPTY (128) or
    DELETED (254) (bit 7 == 1), and bits `>= 16` are 0. -/
theorem simd16_msb_mask_exact (ctrl : Nat → Nat) (base : Nat) (hv : ValidCtrlGroup16 ctrl base) :
    let av := simdMsb16Mask ctrl base
    av < 65536 ∧
    (∀ j : Nat, j < 16 →
      (av.testBit j = true ↔
        swiss_map_swiss_ctrl_empty_p_typed (ctrl (base + j) : Int) = true ∨
        swiss_map_swiss_ctrl_deleted_p_typed (ctrl (base + j) : Int) = true)) ∧
    (∀ j : Nat, 16 ≤ j → av.testBit j = false) := by
  have hsp := simdMsb16MaskGo_spec ctrl base 16
  have h216 : 2 ^ 16 = 65536 := by decide
  dsimp only [simdMsb16Mask]
  refine ⟨by rw [← h216]; exact hsp.1, ?_, ?_⟩
  · intro j hj
    have hvj := hv j hj
    have hlt256 : ctrl (base + j) < 256 := by rcases hvj with h | h | h <;> omega
    rw [hsp.2 j, Nat.mod_eq_of_lt hlt256]
    simp only [hj, decide_true, Bool.true_and]
    exact (ctrl_msb_iff_avail (ctrl (base + j)) hvj).2.1
  · intro j hj
    rw [hsp.2 j]; have hnot : decide (j < 16) = false := decide_eq_false (by omega); rw [hnot]; rfl

/-- Theorem 9 (Extracted DELETED Mask Combinator Exactness): on every valid 16-byte control group,
    extracted `swiss-mask16-deleted (msb16, eq16 CTRL-EMPTY)` has bit `j < 16` set iff
    `ctrl[base + j] == CTRL-DELETED (254)`, and all bits `>= 16` are 0. -/
theorem simd16_deleted_mask_exact (ctrl : Nat → Nat) (base : Nat) (hv : ValidCtrlGroup16 ctrl base) :
    let av := simdMsb16Mask ctrl base
    let em := simdEq16Mask ctrl base swiss_map_ctrl_empty_typed.toNat
    let dm := swiss_map_swiss_mask16_deleted_typed (av : Int) (em : Int)
    0 ≤ dm ∧ dm < 65536 ∧
    (∀ j : Nat, j < 16 →
      (dm.toNat.testBit j = true ↔ swiss_map_swiss_ctrl_deleted_p_typed (ctrl (base + j) : Int) = true)) ∧
    (∀ j : Nat, 16 ≤ j → dm.toNat.testBit j = false) := by
  have hem_tag : swiss_map_ctrl_empty_typed.toNat = 128 := rfl
  have hav := simd16_msb_mask_exact ctrl base hv
  have hem := simd16_eq_mask_exact ctrl base 128
  dsimp only
  rw [hem_tag]
  unfold swiss_map_swiss_mask16_deleted_typed
  rw [fxXor_nat (by omega) (by omega)]
  have hlt16 : simdMsb16Mask ctrl base ^^^ simdEq16Mask ctrl base 128 < 65536 :=
    Nat.xor_lt_two_pow (n := 16) hav.1 hem.1
  refine ⟨by omega, by omega, ?_, ?_⟩
  · intro j hj
    rw [Int.toNat_natCast, Nat.testBit_xor]
    have hvj := hv j hj
    have hlt256 : ctrl (base + j) < 256 := by rcases hvj with h | h | h <;> omega
    have hav_j := hav.2.1 j hj
    have hem_j := hem.2.1 j hj
    have hpart := ctrl_states_disjoint_partition (ctrl (base + j)) hvj
    have hem_iff : (simdEq16Mask ctrl base 128).testBit j = true ↔
        swiss_map_swiss_ctrl_empty_p_typed (ctrl (base + j) : Int) = true := by
      rw [hem_j, Nat.mod_eq_of_lt hlt256]
      unfold swiss_map_swiss_ctrl_empty_p_typed
      rw [fxWrap_nat (by omega), fxWrap_eq_self (n := 128) (by simp [aFxHalf]) (by simp [aFxHalf]),
          decide_eq_true_eq]
      have h128 : 128 % 256 = 128 := by decide
      rw [h128]; omega
    cases hb1 : (simdMsb16Mask ctrl base).testBit j <;>
    cases hb2 : (simdEq16Mask ctrl base 128).testBit j
    · simp only [Bool.false_xor, Bool.false_eq_true, false_iff]
      intro hd; have := hav_j.mpr (Or.inr hd); rw [hb1] at this; exact Bool.false_ne_true this
    · exfalso
      have he := hem_iff.mp hb2
      have := hav_j.mpr (Or.inl he); rw [hb1] at this; exact Bool.false_ne_true this
    · simp only [Bool.true_xor, Bool.not_false, true_iff]
      rcases hav_j.mp hb1 with he | hd
      · exfalso; have := hem_iff.mpr he; rw [hb2] at this; exact Bool.false_ne_true this
      · exact hd
    · simp only [Bool.true_xor, Bool.not_true, Bool.false_eq_true, false_iff]
      intro hd; have he := hem_iff.mp hb2; exact hpart.2.2.2 ⟨he, hd⟩
  · intro j hj
    rw [Int.toNat_natCast, Nat.testBit_xor, hav.2.2 j hj, hem.2.2.1 j hj]; rfl

/-- Theorem 10 (Extracted FULL Mask Combinator Exactness): on every valid 16-byte control group,
    extracted `swiss-mask16-full (msb16)` has bit `j < 16` set iff
    `swiss-ctrl-full?(ctrl[base + j])`, and all bits `>= 16` are 0. -/
theorem simd16_full_mask_exact (ctrl : Nat → Nat) (base : Nat) (hv : ValidCtrlGroup16 ctrl base) :
    let av := simdMsb16Mask ctrl base
    let fm := swiss_map_swiss_mask16_full_typed (av : Int)
    0 ≤ fm ∧ fm < 65536 ∧
    (∀ j : Nat, j < 16 →
      (fm.toNat.testBit j = true ↔ swiss_map_swiss_ctrl_full_p_typed (ctrl (base + j) : Int) = true)) ∧
    (∀ j : Nat, 16 ≤ j → fm.toNat.testBit j = false) := by
  have hav := simd16_msb_mask_exact ctrl base hv
  dsimp only
  unfold swiss_map_swiss_mask16_full_typed
  have hxor : aFxXorInt (simdMsb16Mask ctrl base : Int) 65535 =
      ((simdMsb16Mask ctrl base ^^^ 65535 : Nat) : Int) :=
    fxXor_nat (a := simdMsb16Mask ctrl base) (b := 65535) (by omega) (by omega)
  rw [hxor]
  have hlt16 : simdMsb16Mask ctrl base ^^^ 65535 < 65536 :=
    Nat.xor_lt_two_pow (n := 16) hav.1 (by omega)
  have h65535_lt : ∀ j : Nat, j < 16 → (65535 : Nat).testBit j = true := by
    intro j hj
    have : (65535 : Nat) = 2 ^ 16 - 1 := by decide
    rw [this, Nat.testBit_two_pow_sub_one]; exact decide_eq_true hj
  have h65535_ge : ∀ j : Nat, 16 ≤ j → (65535 : Nat).testBit j = false := by
    intro j hj
    have hpow : 65536 ≤ 2 ^ j := by
      have h16 : (65536 : Nat) = 2 ^ 16 := by decide
      rw [h16]; exact Nat.pow_le_pow_right (by omega) hj
    exact Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le (by omega) hpow)
  refine ⟨by omega, by omega, ?_, ?_⟩
  · intro j hj
    rw [Int.toNat_natCast, Nat.testBit_xor, h65535_lt j hj]
    have hvj := hv j hj
    have hpart := ctrl_states_disjoint_partition (ctrl (base + j)) hvj
    have hav_j := hav.2.1 j hj
    cases hb : (simdMsb16Mask ctrl base).testBit j
    · simp only [Bool.false_xor, true_iff]
      rcases hpart.1 with hf | he | hd
      · exact hf
      · exfalso; have := hav_j.mpr (Or.inl he); rw [hb] at this; exact Bool.false_ne_true this
      · exfalso; have := hav_j.mpr (Or.inr hd); rw [hb] at this; exact Bool.false_ne_true this
    · simp only [Bool.true_xor, Bool.not_true, Bool.false_eq_true, false_iff]
      intro hf
      rcases hav_j.mp hb with he | hd
      · exact hpart.2.1 ⟨hf, he⟩
      · exact hpart.2.2.1 ⟨hf, hd⟩
  · intro j hj
    rw [Int.toNat_natCast, Nat.testBit_xor, hav.2.2 j hj, h65535_ge j hj]; rfl

/-- Exact trailing-zero lane index `0..15` (returns `16` when no bit `< 16` is set). -/
def ctz16From (m i : Nat) : Nat :=
  if i ≥ 16 then 16
  else if m.testBit i then i
  else ctz16From m (i + 1)
termination_by 16 - i

/-- Exact `i64-ctz` lane specification on nonzero 16-bit SIMD masks. -/
def ctz16 (m : Nat) : Nat := ctz16From m 0

private theorem ctz16From_spec (m : Nat) :
    ∀ i : Nat,
      (∀ j : Nat, j < i → m.testBit j = false) →
      (∃ j : Nat, i ≤ j ∧ j < 16 ∧ m.testBit j = true) →
      let k := ctz16From m i
      i ≤ k ∧ k < 16 ∧ m.testBit k = true ∧ (∀ j : Nat, j < k → m.testBit j = false) := by
  intro i
  induction hn : (16 - i) generalizing i with
  | zero =>
    intro _ ⟨j, hij, hj16, _⟩; omega
  | succ d ih =>
    intro hlow ⟨j, hij, hj16, htb⟩
    dsimp only
    rw [ctz16From]
    have hnot : ¬ (i ≥ 16) := by omega
    simp only [hnot, ↓reduceIte]
    cases hi : m.testBit i
    · simp only [Bool.false_eq_true, ↓reduceIte]
      have hlow' : ∀ t : Nat, t < i + 1 → m.testBit t = false := by
        intro t ht
        by_cases hti : t = i
        · subst hti; exact hi
        · exact hlow t (by omega)
      have hex' : ∃ t : Nat, i + 1 ≤ t ∧ t < 16 ∧ m.testBit t = true := by
        refine ⟨j, ?_, hj16, htb⟩
        by_cases hji : j = i
        · subst hji; rw [hi] at htb; exact False.elim (Bool.false_ne_true htb)
        · omega
      have hrec := ih (i + 1) (by omega) hlow' hex'
      exact ⟨by omega, hrec.2.1, hrec.2.2.1, hrec.2.2.2⟩
    · simp only [↓reduceIte]
      exact ⟨Nat.le_refl i, by omega, hi, hlow⟩

private theorem testBit_sub_one_of_ctz (m k : Nat) (hk_set : m.testBit k = true)
    (hk_low : ∀ j : Nat, j < k → m.testBit j = false) :
    ∀ j : Nat, (m - 1).testBit j =
      if j < k then true else if j = k then false else m.testBit j := by
  have hm_ge : 2 ^ k ≤ m := by
    have hne : m / 2 ^ k ≠ 0 := by
      intro h0
      simp only [Nat.testBit, Nat.shiftRight_eq_div_pow, h0] at hk_set
      exact Bool.false_ne_true hk_set
    have hpos : 0 < m / 2 ^ k := Nat.pos_of_ne_zero hne
    have hdiv := Nat.div_add_mod m (2 ^ k)
    have hmul : 2 ^ k * 1 ≤ 2 ^ k * (m / 2 ^ k) := Nat.mul_le_mul_left (2 ^ k) hpos
    omega
  have hdvd : m % 2 ^ k = 0 := by
    apply Nat.eq_of_testBit_eq; intro t
    rw [Nat.testBit_mod_two_pow, Nat.zero_testBit]
    by_cases ht : t < k
    · simp [ht, hk_low t ht]
    · simp [ht]
  have hodd : (m / 2 ^ k) % 2 = 1 := by
    simp only [Nat.testBit, Nat.shiftRight_eq_div_pow, Nat.one_and_eq_mod_two] at hk_set
    have hlt2 : (m / 2 ^ k) % 2 < 2 := Nat.mod_lt _ (by omega)
    cases hrem : (m / 2 ^ k) % 2 with
    | zero => rw [hrem] at hk_set; exact False.elim (Bool.false_ne_true hk_set)
    | succ r => rw [hrem] at hlt2; omega
  let q := m / 2 ^ k
  have hq_ge1 : 1 ≤ q := by
    dsimp only [q]
    have hne : m / 2 ^ k ≠ 0 := fun h => by rw [h] at hodd; exact absurd hodd (by decide)
    exact Nat.pos_of_ne_zero hne
  have hm_eq : m = 2 ^ k * q := by
    have h1 := Nat.div_add_mod m (2 ^ k); dsimp only [q]; omega
  have hsub_eq : m - 1 = (2 ^ k - 1) + 2 ^ k * (q - 1) := by
    have hp : 1 ≤ 2 ^ k := Nat.one_le_two_pow
    have hmul : 2 ^ k * q = 2 ^ k + 2 ^ k * (q - 1) := by
      have : q = 1 + (q - 1) := by omega
      conv => lhs; rw [this, Nat.mul_add, Nat.mul_one]
    omega
  intro j
  rw [hsub_eq, testBit_add_pow2 (2 ^ k - 1) (q - 1) k j (by have := Nat.two_pow_pos k; omega)]
  by_cases hjk : j < k
  · simp only [hjk, ↓reduceIte, Nat.testBit_two_pow_sub_one, decide_true]
  · simp only [hjk, ↓reduceIte]
    by_cases hjeq : j = k
    · subst hjeq
      simp only [Nat.sub_self, ↓reduceIte, Nat.testBit, Nat.shiftRight_zero, Nat.one_and_eq_mod_two]
      have : (q - 1) % 2 = 0 := by dsimp only [q]; omega
      simp [this]
    · simp only [hjeq, ↓reduceIte]
      have hpos_j : 1 ≤ j - k := by omega
      have hq_div : (q - 1) / 2 ^ (j - k) = q / 2 ^ (j - k) := by
        have h2dvd : 2 ∣ 2 ^ (j - k) := by
          refine ⟨2 ^ (j - k - 1), ?_⟩
          have : j - k = (j - k - 1) + 1 := by omega
          conv => lhs; rw [this, Nat.pow_succ, Nat.mul_comm]
        rcases h2dvd with ⟨c, hc⟩
        have hqmod : q % 2 ^ (j - k) ≥ 1 := by
          by_cases h0 : q % 2 ^ (j - k) = 0
          · exfalso
            have hd2 : 2 ∣ q := Nat.dvd_trans ⟨c, hc⟩ (Nat.dvd_of_mod_eq_zero h0)
            rcases hd2 with ⟨r, hr⟩
            dsimp only [q] at hr hodd; omega
          · omega
        have hdm := Nat.div_add_mod q (2 ^ (j - k))
        have hdm1 : q - 1 = 2 ^ (j - k) * (q / 2 ^ (j - k)) + (q % 2 ^ (j - k) - 1) := by omega
        have hlt_r : q % 2 ^ (j - k) - 1 < 2 ^ (j - k) := by
          have := Nat.mod_lt q (Nat.two_pow_pos (j - k)); omega
        rw [hdm1, Nat.add_comm, Nat.add_mul_div_left _ _ (Nat.two_pow_pos (j - k)),
            Nat.div_eq_of_lt hlt_r, Nat.zero_add]
      have hm_tb : m.testBit j = q.testBit (j - k) := by
        rw [hm_eq]
        have h0 : 2 ^ k * q = 0 + 2 ^ k * q := by omega
        rw [h0, testBit_add_pow2 0 q k j (Nat.two_pow_pos k)]
        simp [hjk]
      rw [hm_tb]
      simp only [Nat.testBit, Nat.shiftRight_eq_div_pow, hq_div]

/-- Theorem 11 (Extracted `swiss-mask16-clear-lsb` Exactness): on every nonzero 16-bit SIMD mask
    `0 < m < 65536`, `j0 = ctz16 m < 16` is the lowest set lane, and `m' = swiss-mask16-clear-lsb(m)`
    strictly decreases (`0 <= m' < m < 65536`), clears ONLY bit `j0`, and preserves every bit `j != j0`. -/
theorem mask16_clear_lsb_exact (m : Nat) (hm0 : 0 < m) (hm16 : m < 65536) :
    let j0 := ctz16 m
    let m' := swiss_map_swiss_mask16_clear_lsb_typed (m : Int)
    j0 < 16 ∧
    m.testBit j0 = true ∧
    (∀ j : Nat, j < j0 → m.testBit j = false) ∧
    0 ≤ m' ∧ m' < (m : Int) ∧ m' < 65536 ∧
    m'.toNat.testBit j0 = false ∧
    (∀ j : Nat, j ≠ j0 → m'.toNat.testBit j = m.testBit j) := by
  have hex := exists_testBit_of_pos hm0 hm16
  have hctz := ctz16From_spec m 0 (fun j hj => by omega) (by rcases hex with ⟨j, hj, hb⟩; exact ⟨j, by omega, hj, hb⟩)
  dsimp only [ctz16] at hctz ⊢
  unfold swiss_map_swiss_mask16_clear_lsb_typed
  dsimp only
  have hsub1 : aFxSubInt (m : Int) 1 = ((m - 1 : Nat) : Int) :=
    fxSub_nat (a := m) (b := 1) (by omega) (by omega)
  have hand1 : aFxAndInt (m : Int) ((m - 1 : Nat) : Int) = ((m &&& (m - 1) : Nat) : Int) :=
    fxAnd_nat (a := m) (b := m - 1) (by omega) (by omega)
  rw [hsub1, hand1]
  have hlt_m : m &&& (m - 1) < m := by
    have hle : m &&& (m - 1) ≤ m - 1 := Nat.and_le_right
    omega
  have hsub := testBit_sub_one_of_ctz m (ctz16From m 0) hctz.2.2.1 hctz.2.2.2
  refine ⟨hctz.2.1, hctz.2.2.1, hctz.2.2.2, by omega, by omega, by omega, ?_, ?_⟩
  · rw [Int.toNat_natCast, Nat.testBit_and, hsub (ctz16From m 0)]
    simp
  · intro j hne
    rw [Int.toNat_natCast, Nat.testBit_and, hsub j]
    by_cases hlt : j < ctz16From m 0
    · simp [hlt, hctz.2.2.2 j hlt]
    · simp [hlt, hne]

/-- Theorem 12 (Packed `(h2, step)` Register Word Soundness): for all `0 <= h2 <= 127` and
    `0 <= step <= 524288`, `swiss-h2s-{pack,h2,step,inc}` preserve exact `h2` and `step` round-trip
    and carry-free step increment `inc(pack(h2, step)) = pack(h2, step + 1)`. -/
theorem h2s_pack_roundtrip_and_inc (h2 step : Nat) (hh2 : h2 < 128) (hstep : step ≤ 524288) :
    let w := swiss_map_swiss_h2s_pack_typed (h2 : Int) (step : Int)
    0 ≤ w ∧
    swiss_map_swiss_h2s_h2_typed w = (h2 : Int) ∧
    swiss_map_swiss_h2s_step_typed w = (step : Int) ∧
    swiss_map_swiss_h2s_inc_typed w = swiss_map_swiss_h2s_pack_typed (h2 : Int) ((step + 1 : Nat) : Int) := by
  have h27 : 2 ^ 7 = 128 := by decide
  have hpack_eq : ∀ s : Nat, s ≤ 524289 →
      swiss_map_swiss_h2s_pack_typed (h2 : Int) (s : Int) = ((h2 + 128 * s : Nat) : Int) := by
    intro s hs
    unfold swiss_map_swiss_h2s_pack_typed
    have hsh : aFxShlInt (s : Int) 7 = ((s <<< 7 : Nat) : Int) :=
      fxShl_nat (a := s) (s := 7) (by omega) (by omega) (by rw [Nat.shiftLeft_eq, h27]; omega)
    rw [hsh, fxOr_nat (by omega) (by rw [Nat.shiftLeft_eq, h27]; omega)]
    congr 1
    apply Nat.eq_of_testBit_eq; intro k
    have hsh_eq : s <<< 7 = 2 ^ 7 * s := by rw [Nat.shiftLeft_eq, Nat.mul_comm]
    rw [Nat.testBit_or, ← h27, testBit_add_pow2 h2 s 7 k (by omega), hsh_eq]
    have h0 : 2 ^ 7 * s = 0 + 2 ^ 7 * s := by omega
    rw [h0, testBit_add_pow2 0 s 7 k (by omega)]
    by_cases hk : k < 7
    · simp [hk]
    · have h0h : h2.testBit k = false := by
        have hpow : 128 ≤ 2 ^ k := by rw [← h27]; exact Nat.pow_le_pow_right (by omega) (by omega)
        exact Nat.testBit_lt_two_pow (by omega)
      simp [hk, h0h]
  dsimp only
  rw [hpack_eq step (by omega), hpack_eq (step + 1) (by omega)]
  refine ⟨by omega, ?_, ?_, ?_⟩
  · unfold swiss_map_swiss_h2s_h2_typed
    have h : aFxAndInt ((h2 + 128 * step : Nat) : Int) 127 = (((h2 + 128 * step) &&& 127 : Nat) : Int) :=
      fxAnd_nat (a := h2 + 128 * step) (b := 127) (by omega) (by omega)
    rw [h, Nat.and_two_pow_sub_one_eq_mod (n := 7), h27]
    congr 1; omega
  · unfold swiss_map_swiss_h2s_step_typed
    have h : aFxShrInt ((h2 + 128 * step : Nat) : Int) 7 = (((h2 + 128 * step) >>> 7 : Nat) : Int) :=
      fxShr_nat (a := h2 + 128 * step) (s := 7) (by omega) (by omega)
    rw [h, Nat.shiftRight_eq_div_pow, h27]
    congr 1; omega
  · unfold swiss_map_swiss_h2s_inc_typed
    have h : aFxAddInt ((h2 + 128 * step : Nat) : Int) 128 = (((h2 + 128 * step) + 128 : Nat) : Int) :=
      fxAdd_nat (a := h2 + 128 * step) (b := 128) (by omega)
    rw [h]
    have heq : (h2 + 128 * step) + 128 = h2 + 128 * (step + 1) := by omega
    rw [heq]

/-! ## Section 5: Triangular Probing Closed-Form & Bijection on `Fin (2^m)` -/

/-- Triangular number `T(k) = k * (k + 1) / 2`. -/
def tri (k : Nat) : Nat := k * (k + 1) / 2

private theorem two_dvd_mul_succ (k : Nat) : 2 ∣ k * (k + 1) := by
  by_cases h : k % 2 = 0
  · refine ⟨(k / 2) * (k + 1), ?_⟩
    have h2 : k = 2 * (k / 2) := by omega
    conv => lhs; arg 1; rw [h2]
    rw [Nat.mul_assoc]
  · refine ⟨k * ((k + 1) / 2), ?_⟩
    have h2 : k + 1 = 2 * ((k + 1) / 2) := by omega
    conv => lhs; arg 2; rw [h2]
    rw [← Nat.mul_assoc, Nat.mul_comm k 2, Nat.mul_assoc]

private theorem two_mul_tri (k : Nat) : 2 * tri k = k * (k + 1) := by
  unfold tri
  rcases two_dvd_mul_succ k with ⟨q, hq⟩
  rw [hq, Nat.mul_div_cancel_left q (by omega)]

private theorem tri_succ (k : Nat) : tri (k + 1) = tri k + (k + 1) := by
  have h1 := two_mul_tri k
  have h2 := two_mul_tri (k + 1)
  have h3 : (k + 1) * (k + 1 + 1) = k * (k + 1) + 2 * (k + 1) := by
    rw [Nat.mul_add, Nat.add_mul, Nat.mul_one, Nat.one_mul, Nat.mul_add]
    have hcomm : k * 2 = 2 * k := Nat.mul_comm k 2
    omega
  omega

/-- Iterative group sequence produced by calling extracted `swiss-next-group` with `step = 1, 2, ...`. -/
def probeSeq (g0 gmask : Int) : Nat → Int
  | 0 => g0
  | k + 1 => swiss_map_swiss_next_group_typed (probeSeq g0 gmask k) ((k + 1 : Nat) : Int) gmask

/-- Theorem 13: Iterating the extracted `swiss-next-group` matches `(g0 + k*(k+1)/2) mod 2^m`. -/
theorem triangular_probe_step_closed_form (m : Nat) (hm : m ≤ 58) (g0 : Nat) (hg0 : g0 < 2 ^ m) :
    ∀ k : Nat, k < 2 ^ m →
      probeSeq (g0 : Int) ((2 ^ m - 1 : Nat) : Int) k = (((g0 + tri k) % 2 ^ m : Nat) : Int) := by
  have hpow_pos : 1 ≤ 2 ^ m := Nat.one_le_two_pow
  have hpow_le : 2 ^ m ≤ 2 ^ 58 := Nat.pow_le_pow_right (by omega) hm
  have hpow_lt : 2 ^ m < 576460752303423488 := by omega
  intro k
  induction k with
  | zero =>
    intro _
    simp only [probeSeq, tri, Nat.zero_mul, Nat.zero_div, Nat.add_zero]
    rw [Nat.mod_eq_of_lt hg0]
  | succ k ih =>
    intro hk
    have hprev := ih (by omega)
    simp only [probeSeq]
    rw [hprev]
    unfold swiss_map_swiss_next_group_typed
    have hmod_lt : (g0 + tri k) % 2 ^ m < 2 ^ m := Nat.mod_lt _ (by omega)
    rw [fxAdd_nat (by omega), fxAnd_nat (by omega) (by omega),
        Nat.and_two_pow_sub_one_eq_mod, tri_succ]
    have hmod_add : (((g0 + tri k) % 2 ^ m) + (k + 1)) % 2 ^ m = (g0 + (tri k + (k + 1))) % 2 ^ m := by
      rw [Nat.add_mod, Nat.mod_mod, ← Nat.add_mod, Nat.add_assoc]
    rw [hmod_add]

private theorem pow2_dvd_mul_of_odd {u v : Nat} (hodd : u % 2 = 1) :
    ∀ n : Nat, 2 ^ n ∣ u * v → 2 ^ n ∣ v := by
  intro n
  induction n generalizing v with
  | zero => intro _; exact Nat.one_dvd v
  | succ n ih =>
    intro hdvd
    have h2 : 2 ∣ u * v := Nat.dvd_trans (by
      rw [Nat.pow_succ]; exact Nat.dvd_mul_left 2 (2 ^ n)) hdvd
    have hv2 : 2 ∣ v := by
      rcases h2 with ⟨q, hq⟩
      have hvm : v % 2 = 0 := by
        by_cases he : v % 2 = 0
        · exact he
        · exfalso
          have hv1 : v % 2 = 1 := by omega
          have hmul : (u * v) % 2 = 1 := by rw [Nat.mul_mod, hodd, hv1]
          omega
      exact Nat.dvd_of_mod_eq_zero hvm
    rcases hv2 with ⟨v', rfl⟩
    have hdvd' : 2 ^ n ∣ u * v' := by
      rcases hdvd with ⟨q, hq⟩
      refine ⟨q, ?_⟩
      have h1 : u * (2 * v') = 2 * (u * v') := by rw [← Nat.mul_assoc, Nat.mul_comm u 2, Nat.mul_assoc]
      have h2' : 2 ^ (n + 1) * q = 2 * (2 ^ n * q) := by rw [Nat.pow_succ, Nat.mul_comm (2 ^ n) 2, Nat.mul_assoc]
      omega
    rcases ih hdvd' with ⟨r, hr⟩
    refine ⟨r, ?_⟩
    rw [Nat.pow_succ, hr, Nat.mul_comm (2 ^ n) 2, Nat.mul_assoc]

private theorem tri_diff_double (a b : Nat) (hab : a ≤ b) :
    2 * (tri b - tri a) = (b - a) * (b + a + 1) := by
  have hle : tri a ≤ tri b := by
    have ha := two_mul_tri a; have hb := two_mul_tri b
    have hmul : a * (a + 1) ≤ b * (b + 1) := Nat.mul_le_mul hab (by omega)
    omega
  have h1 : 2 * (tri b - tri a) = 2 * tri b - 2 * tri a := Nat.mul_sub_left_distrib 2 (tri b) (tri a)
  rw [h1, two_mul_tri b, two_mul_tri a]
  let d := b - a
  have hb_eq : b = d + a := by dsimp only [d]; omega
  have hexp : b * (b + 1) = a * (a + 1) + d * (b + a + 1) := by
    rw [hb_eq]
    simp only [Nat.add_mul, Nat.mul_add, Nat.mul_one, Nat.one_mul]
    have hcomm : d * a = a * d := Nat.mul_comm d a
    omega
  rw [hexp, Nat.add_sub_cancel_left]

private theorem tri_mod_pow2_inj (m g0 : Nat) :
    Function.Injective (fun k : Fin (2 ^ m) => (⟨(g0 + tri k.val) % 2 ^ m, Nat.mod_lt _ (Nat.two_pow_pos m)⟩ : Fin (2 ^ m))) := by
  intro ⟨a, ha⟩ ⟨b, hb⟩ heq
  have hmod : (g0 + tri a) % 2 ^ m = (g0 + tri b) % 2 ^ m := congrArg Fin.val heq
  apply Fin.ext
  dsimp only
  have hpair : ∀ x y : Nat, x < y → y < 2 ^ m → (g0 + tri x) % 2 ^ m = (g0 + tri y) % 2 ^ m → False := by
    intro x y hxy hy hm_eq
    have htx_le : tri x ≤ tri y := by
      have hx2 := two_mul_tri x; have hy2 := two_mul_tri y
      have hmul : x * (x + 1) ≤ y * (y + 1) := Nat.mul_le_mul (by omega) (by omega)
      omega
    have hdvd_m : 2 ^ m ∣ tri y - tri x := by
      have hsum_eq : (g0 + tri y) = (g0 + tri x) + (tri y - tri x) := by omega
      have hmod0 : (tri y - tri x) % 2 ^ m = 0 := by
        have h1 : ((g0 + tri x) % 2 ^ m + (tri y - tri x) % 2 ^ m) % 2 ^ m = (g0 + tri x) % 2 ^ m := by
          rw [← Nat.add_mod, ← hsum_eq, hm_eq]
        have hlt1 : (g0 + tri x) % 2 ^ m < 2 ^ m := Nat.mod_lt _ (Nat.two_pow_pos m)
        have hlt2 : (tri y - tri x) % 2 ^ m < 2 ^ m := Nat.mod_lt _ (Nat.two_pow_pos m)
        by_cases hsum : (g0 + tri x) % 2 ^ m + (tri y - tri x) % 2 ^ m < 2 ^ m
        · rw [Nat.mod_eq_of_lt hsum] at h1; omega
        · have hsub : ((g0 + tri x) % 2 ^ m + (tri y - tri x) % 2 ^ m) % 2 ^ m =
              (g0 + tri x) % 2 ^ m + (tri y - tri x) % 2 ^ m - 2 ^ m := by
            rw [Nat.mod_eq_sub_mod (by omega), Nat.mod_eq_of_lt (by omega)]
          rw [hsub] at h1; omega
      exact Nat.dvd_of_mod_eq_zero hmod0
    have hdvd_m1 : 2 ^ (m + 1) ∣ (y - x) * (y + x + 1) := by
      rw [← tri_diff_double x y (by omega), Nat.pow_succ]
      rcases hdvd_m with ⟨q, hq⟩
      refine ⟨q, ?_⟩
      rw [hq, Nat.mul_comm (2 ^ m) 2, Nat.mul_assoc]
    have hpar : (y - x) % 2 = 1 ∨ (y + x + 1) % 2 = 1 := by omega
    rcases hpar with hodd1 | hodd2
    · have hd2 : 2 ^ (m + 1) ∣ y + x + 1 := pow2_dvd_mul_of_odd hodd1 (m + 1) hdvd_m1
      have hle : 2 ^ (m + 1) ≤ y + x + 1 := Nat.le_of_dvd (by omega) hd2
      have hlt : y + x + 1 < 2 ^ (m + 1) := by rw [Nat.pow_succ]; omega
      omega
    · rw [Nat.mul_comm] at hdvd_m1
      have hd1 : 2 ^ (m + 1) ∣ y - x := pow2_dvd_mul_of_odd hodd2 (m + 1) hdvd_m1
      have hle : 2 ^ (m + 1) ≤ y - x := Nat.le_of_dvd (by omega) hd1
      have hlt : y - x < 2 ^ (m + 1) := by rw [Nat.pow_succ]; omega
      omega
  by_cases hab_eq : a = b
  · exact hab_eq
  · exfalso
    rcases Nat.lt_or_gt_of_ne hab_eq with hlt | hgt
    · exact hpair a b hlt hb hmod
    · exact hpair b a hgt ha hmod.symm

private def swapFin {n : Nat} (a b x : Fin n) : Fin n :=
  if x = a then b else if x = b then a else x

private theorem swapFin_invol {n : Nat} (a b x : Fin n) : swapFin a b (swapFin a b x) = x := by
  unfold swapFin
  by_cases h1 : x = a
  · subst h1; by_cases h2 : b = x <;> simp [h2]
  · by_cases h2 : x = b
    · subst h2; simp [h1]
    · simp [h1, h2]

private theorem swapFin_inj {n : Nat} (a b : Fin n) : Function.Injective (swapFin a b) := by
  intro x y h
  have := congrArg (swapFin a b) h
  rw [swapFin_invol, swapFin_invol] at this
  exact this

private theorem fin_surj_of_inj : ∀ (n : Nat) (f : Fin n → Fin n),
    Function.Injective f → Function.Surjective f := by
  intro n
  induction n with
  | zero => intro f _ y; exact Fin.elim0 y
  | succ n ih =>
    intro f hinj
    let last : Fin (n + 1) := ⟨n, Nat.lt_succ_self n⟩
    let g : Fin (n + 1) → Fin (n + 1) := fun x => swapFin (f last) last (f x)
    have hginj : Function.Injective g := (swapFin_inj (f last) last).comp hinj
    have hglast : g last = last := by simp [g, swapFin]
    let g' : Fin n → Fin n := fun x =>
      let y := g ⟨x.val, Nat.lt_succ_of_lt x.isLt⟩
      ⟨y.val, by
        have hne : y ≠ last := by
          intro heq
          have : (⟨x.val, Nat.lt_succ_of_lt x.isLt⟩ : Fin (n + 1)) = last := hginj (heq.trans hglast.symm)
          have hval : x.val = n := congrArg Fin.val this
          omega
        have : y.val ≠ n := fun hv => hne (Fin.ext hv)
        omega⟩
    have hg'inj : Function.Injective g' := by
      intro x1 x2 h
      have hval : (g' x1).val = (g' x2).val := congrArg Fin.val h
      have heq : (⟨x1.val, Nat.lt_succ_of_lt x1.isLt⟩ : Fin (n + 1)) = ⟨x2.val, Nat.lt_succ_of_lt x2.isLt⟩ :=
        hginj (Fin.ext hval)
      have hxv : x1.val = x2.val := congrArg (fun a : Fin (n + 1) => a.val) heq
      exact Fin.ext hxv
    have hg'surj := ih g' hg'inj
    intro y
    let z := swapFin (f last) last y
    by_cases hz : z = last
    · refine ⟨last, ?_⟩
      have hfl : swapFin (f last) last (f last) = last := by simp [swapFin]
      have h1 : swapFin (f last) last (f last) = swapFin (f last) last y := hfl.trans hz.symm
      exact swapFin_inj (f last) last h1
    · have hzlt : z.val < n := by
        have : z.val ≠ n := fun hv => hz (Fin.ext hv)
        omega
      rcases hg'surj ⟨z.val, hzlt⟩ with ⟨x, hx⟩
      refine ⟨⟨x.val, Nat.lt_succ_of_lt x.isLt⟩, ?_⟩
      have hval : (g' x).val = z.val := congrArg Fin.val hx
      exact swapFin_inj (f last) last (Fin.ext hval)

/-- Theorem 14 (Triangular Probing Bijection): for every power-of-two `G = 2^m` and every
    initial group `g0`, `k -> (g0 + k*(k+1)/2) mod G` is a bijection on `Fin G` (both injective
    and surjective), guaranteeing every group is visited once before cycling. -/
theorem triangular_probe_bijection (m g0 : Nat) :
    let f : Fin (2 ^ m) → Fin (2 ^ m) :=
      fun k => ⟨(g0 + tri k.val) % 2 ^ m, Nat.mod_lt _ (Nat.two_pow_pos m)⟩
    Function.Injective f ∧ Function.Surjective f := by
  have hinj := tri_mod_pow2_inj m g0
  exact ⟨hinj, fin_surj_of_inj (2 ^ m) _ hinj⟩

/-! ## Section 6: Load Factor, Capacity Doubling, Rehash & Arena Bounds -/

/-- Theorem 15 (Search Termination Guarantee): `0 < swiss-max-load(cap) <= cap - 2 < cap` for all
    `cap >= 16`, guaranteeing at least `cap / 8 >= 2` EMPTY slots in every table. -/
theorem load_factor_leaves_empty (cap : Int) (hcap : 16 ≤ cap) :
    0 < swiss_map_swiss_max_load_typed cap ∧
    swiss_map_swiss_max_load_typed cap ≤ cap - 2 ∧
    swiss_map_swiss_max_load_typed cap < cap := by
  unfold swiss_map_swiss_max_load_typed
  have h8 : Int.fdiv cap 8 = cap / 8 := Int.fdiv_eq_ediv_of_nonneg (a := cap) (by omega)
  rw [h8]
  omega

/-- Power-of-two predicate for table capacities. -/
def IsPow2Cap (cap : Int) : Prop := ∃ m : Nat, 4 ≤ m ∧ m ≤ 23 ∧ cap = ((2 ^ m : Nat) : Int)

/-- Theorem 16 (`swiss-pow2-cap` Soundness & Fail-Closed Ceiling): for every 61-bit signed fixnum `need`,
    if `need <= 7340032` then `swiss-pow2-cap(need)` returns a power-of-two capacity in `[16, MAX-CAP]`
    with `need <= max_load(cap) < cap`; if `need > 7340032` then `swiss-pow2-cap(need) = 0` (fail-closed). -/
theorem pow2_cap_valid (need : Int) (hn0 : -aFxHalf ≤ need) (hn1 : need < aFxHalf) :
    let cap := swiss_map_swiss_pow2_cap_typed need
    (need ≤ 7340032 → IsPow2Cap cap ∧ cap ≤ swiss_map_max_cap_typed ∧
      need ≤ swiss_map_swiss_max_load_typed cap ∧ swiss_map_swiss_max_load_typed cap < cap) ∧
    (7340032 < need → cap = 0) := by
  have pow2_cap_loop_inv :
      ∀ (rem : Nat) (m : Nat) (nd : Int),
        4 ≤ m → m + rem = 23 →
        let res := swiss_map_pow2_cap_loop_typed ((2 ^ m : Nat) : Int) nd (rem : Int) (by omega)
        IsPow2Cap res ∧
        (nd ≤ 7340032 → nd ≤ swiss_map_swiss_max_load_typed res) := by
    intro rem
    induction rem with
    | zero =>
      intro m nd hm hsum
      have hm23 : m = 23 := by omega
      subst hm23
      dsimp only
      unfold swiss_map_pow2_cap_loop_typed
      have hz : ((0 : Nat) : Int) ≤ 0 := Int.le_refl 0
      simp only [hz, ↓reduceDIte]
      refine ⟨⟨23, by omega, by omega, rfl⟩, ?_⟩
      intro hnd
      unfold swiss_map_swiss_max_load_typed
      have hval : ((2 ^ 23 : Nat) : Int) - Int.fdiv ((2 ^ 23 : Nat) : Int) 8 = 7340032 := by decide
      omega
    | succ r ih =>
      intro m nd hm hsum
      have hm22 : m ≤ 22 := by omega
      have hpow_le : 2 ^ m ≤ 2 ^ 22 := Nat.pow_le_pow_right (by omega) hm22
      have hpow_eq : 2 ^ 22 = 4194304 := by decide
      dsimp only
      unfold swiss_map_pow2_cap_loop_typed
      have hr_pos : ¬ (((r + 1 : Nat) : Int) ≤ 0) := by omega
      simp only [hr_pos, ↓reduceDIte]
      split
      · rename_i hcond
        have hnot_ovf : ¬ (((2 ^ m : Nat) : Int) + ((2 ^ m : Nat) : Int) > 8388608) := by omega
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hcond
        refine ⟨⟨m, hm, by omega, rfl⟩, ?_⟩
        intro _
        rcases hcond with hok | hbad
        · exact hok
        · omega
      · have hadd : ((2 ^ m : Nat) : Int) + ((2 ^ m : Nat) : Int) = ((2 ^ (m + 1) : Nat) : Int) := by
          rw [Nat.pow_succ]; omega
        have hsub : ((r + 1 : Nat) : Int) - 1 = (r : Int) := by omega
        have heq : swiss_map_pow2_cap_loop_typed (((2 ^ m : Nat) : Int) + ((2 ^ m : Nat) : Int)) nd
            (((r + 1 : Nat) : Int) - 1) (by omega) =
            swiss_map_pow2_cap_loop_typed ((2 ^ (m + 1) : Nat) : Int) nd (r : Int) (by omega) := by
          congr 1
        rw [heq]
        exact ih (m + 1) nd (by omega) (by omega)
  dsimp only
  unfold swiss_map_swiss_pow2_cap_typed
  have hwn : aFxWrap need = need := fxWrap_eq_self hn0 hn1
  have h734 : aFxWrap 7340032 = 7340032 := fxWrap_eq_self (n := 7340032) (by simp [aFxHalf]) (by simp [aFxHalf])
  have h14 : aFxWrap 14 = 14 := fxWrap_eq_self (n := 14) (by simp [aFxHalf]) (by simp [aFxHalf])
  rw [hwn, h734, h14]
  constructor
  · intro hneed
    have hnot_gt : ¬ (need > 7340032) := by omega
    simp only [hnot_gt, ↓reduceDIte]
    split
    · rename_i hle
      have hcap16 : IsPow2Cap 16 := ⟨4, by omega, by omega, by decide⟩
      have hml : swiss_map_swiss_max_load_typed 16 = 14 := by decide
      have hmc : swiss_map_max_cap_typed = 8388608 := rfl
      exact ⟨hcap16, by omega, by omega, by omega⟩
    · have hinv := pow2_cap_loop_inv 19 4 need (by omega) (by omega)
      have hloop_eq : swiss_map_pow2_cap_loop_typed 16 need 19 (by omega) =
          swiss_map_pow2_cap_loop_typed ((2 ^ 4 : Nat) : Int) need ((19 : Nat) : Int) (by omega) := rfl
      dsimp only at hinv
      rw [← hloop_eq] at hinv
      rcases hinv with ⟨hp2, hfit⟩
      have hcap_bounds : 16 ≤ swiss_map_pow2_cap_loop_typed 16 need 19 (by omega) ∧
          swiss_map_pow2_cap_loop_typed 16 need 19 (by omega) ≤ swiss_map_max_cap_typed := by
        rcases hp2 with ⟨m, hm4, hm23, heq⟩
        have h16 : 2 ^ 4 = 16 := by decide
        have h23 : 2 ^ 23 = 8388608 := by decide
        have hle1 : 2 ^ 4 ≤ 2 ^ m := Nat.pow_le_pow_right (by omega) hm4
        have hle2 : 2 ^ m ≤ 2 ^ 23 := Nat.pow_le_pow_right (by omega) hm23
        have hmc : swiss_map_max_cap_typed = 8388608 := rfl
        rw [heq, hmc]; omega
      exact ⟨hp2, hcap_bounds.2, hfit hneed, (load_factor_leaves_empty _ hcap_bounds.1).2.2⟩
  · intro hgt
    have hgt' : need > 7340032 := by omega
    simp only [hgt', ↓reduceDIte]

/-- Theorem 17 (`swiss-rehash-cap` Soundness incl. `m = 23` MAX-CAP Compaction):
    For all `4 <= m <= 23` and `cap = 2^m`:
    - When `m <= 22` and `nlen <= max_load(cap)`, or `m = 23` and `nlen < 7340032` (`max_load(MAX-CAP)`),
      `ncap = swiss-rehash-cap(nlen, cap)` stays power-of-two in `[16, MAX-CAP]` and guarantees
      strictly positive post-rehash headroom `nlen < swiss-max-load(ncap) < ncap`.
    - When `m = 23` (`cap = MAX-CAP`) and `nlen = 7340032`, `ncap = 16777216 > MAX-CAP`, triggering
      the fail-closed capacity ceiling in `rehash-arena`. -/
theorem rehash_cap_leaves_growth (nlen : Int) (m : Nat)
    (hm4 : 4 ≤ m) (hm23 : m ≤ 23) (hn0 : 0 ≤ nlen) :
    let cap := ((2 ^ m : Nat) : Int)
    let ncap := swiss_map_swiss_rehash_cap_typed nlen cap
    (((m ≤ 22 ∧ nlen ≤ swiss_map_swiss_max_load_typed cap) ∨ (m = 23 ∧ nlen < 7340032)) →
      IsPow2Cap ncap ∧ ncap ≤ swiss_map_max_cap_typed ∧
      nlen < swiss_map_swiss_max_load_typed ncap ∧ swiss_map_swiss_max_load_typed ncap < ncap) ∧
    ((m = 23 ∧ nlen = 7340032) → ncap = 16777216 ∧ swiss_map_max_cap_typed < ncap) := by
  have h16_eq : 2 ^ 4 = 16 := by decide
  have h23_eq : 2 ^ 23 = 8388608 := by decide
  have hpow_ge16 : 16 ≤ 2 ^ m := by
    have := Nat.pow_le_pow_right (by omega : 0 < 2) hm4; omega
  have hpow_le23 : 2 ^ m ≤ 8388608 := by
    have := Nat.pow_le_pow_right (by omega : 0 < 2) hm23; omega
  have hml_cap : swiss_map_swiss_max_load_typed ((2 ^ m : Nat) : Int) = ((2 ^ m - 2 ^ m / 8 : Nat) : Int) := by
    unfold swiss_map_swiss_max_load_typed
    have h8 : Int.fdiv ((2 ^ m : Nat) : Int) 8 = ((2 ^ m / 8 : Nat) : Int) := by
      rw [Int.fdiv_eq_ediv_of_nonneg (a := ((2 ^ m : Nat) : Int)) (by omega)]
      exact (Int.natCast_ediv (2 ^ m) 8).symm
    rw [h8]; omega
  dsimp only
  constructor
  · intro hcase
    have hlen_lt : nlen < ((2 ^ m : Nat) : Int) := by
      rcases hcase with ⟨_, hle⟩ | ⟨rfl, hlt⟩
      · rw [hml_cap] at hle; omega
      · rw [h23_eq]; omega
    have hshl_n : aFxShlInt nlen 1 = nlen + nlen := by
      have hnn : nlen = (nlen.toNat : Int) := by omega
      rw [hnn]
      have h2 : 2 ^ 1 = 2 := by decide
      have h : aFxShlInt (nlen.toNat : Int) 1 = ((nlen.toNat <<< 1 : Nat) : Int) :=
        fxShl_nat (a := nlen.toNat) (s := 1) (by omega) (by omega) (by rw [Nat.shiftLeft_eq, h2]; omega)
      rw [h, Nat.shiftLeft_eq, h2]; omega
    have hshl_c : aFxShlInt ((2 ^ m : Nat) : Int) 1 = ((2 ^ (m + 1) : Nat) : Int) := by
      have h2 : 2 ^ 1 = 2 := by decide
      have h : aFxShlInt ((2 ^ m : Nat) : Int) 1 = (((2 ^ m) <<< 1 : Nat) : Int) :=
        fxShl_nat (a := 2 ^ m) (s := 1) (by omega) (by omega) (by rw [Nat.shiftLeft_eq, h2]; omega)
      rw [h, Nat.shiftLeft_eq, h2, Nat.pow_succ]
    unfold swiss_map_swiss_rehash_cap_typed
    rw [hshl_n, hshl_c,
        fxWrap_eq_self (n := nlen + nlen) (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega),
        fxWrap_nat (n := 2 ^ m) (by omega),
        fxWrap_eq_self (n := 8388608) (by simp [aFxHalf]) (by simp [aFxHalf]),
        fxWrap_eq_self (n := nlen) (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega),
        fxWrap_eq_self (n := 7340032) (by simp [aFxHalf]) (by simp [aFxHalf])]
    have hmc : swiss_map_max_cap_typed = 8388608 := rfl
    split
    · rename_i hlt
      refine ⟨⟨m, hm4, hm23, rfl⟩, by rw [hmc]; omega, ?_, (load_factor_leaves_empty _ (by omega)).2.2⟩
      rw [hml_cap]; omega
    · split
      · rename_i hcond
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hcond
        have hml8 : swiss_map_swiss_max_load_typed 8388608 = 7340032 := by decide
        refine ⟨⟨23, by omega, by omega, by decide⟩, by rw [hmc]; omega, by omega, by omega⟩
      · rename_i hnot_lt hnot_m23
        rcases hcase with ⟨hm22, hle⟩ | ⟨rfl, hlt⟩
        · have hml_2 : swiss_map_swiss_max_load_typed ((2 ^ (m + 1) : Nat) : Int) =
              ((2 ^ (m + 1) - 2 ^ (m + 1) / 8 : Nat) : Int) := by
            unfold swiss_map_swiss_max_load_typed
            have h8 : Int.fdiv ((2 ^ (m + 1) : Nat) : Int) 8 = ((2 ^ (m + 1) / 8 : Nat) : Int) := by
              rw [Int.fdiv_eq_ediv_of_nonneg (a := ((2 ^ (m + 1) : Nat) : Int)) (by omega)]
              exact (Int.natCast_ediv (2 ^ (m + 1)) 8).symm
            rw [h8]; omega
          have h2m1 : 2 ^ (m + 1) = 2 * 2 ^ m := by rw [Nat.pow_succ]; omega
          have hle23 : 2 ^ (m + 1) ≤ 8388608 := by
            have := Nat.pow_le_pow_right (by omega : 0 < 2) (by omega : m + 1 ≤ 23); omega
          refine ⟨⟨m + 1, by omega, by omega, rfl⟩, by rw [hmc]; omega, ?_, (load_factor_leaves_empty _ (by omega)).2.2⟩
          rw [hml_cap] at hle; rw [hml_2]; omega
        · exfalso
          have ht : (decide (((2 ^ 23 : Nat) : Int) = 8388608) && decide (nlen < 7340032)) = true := by
            simp only [Bool.and_eq_true, decide_eq_true_eq, h23_eq]
            exact ⟨rfl, hlt⟩
          exact hnot_m23 ht
  · rintro ⟨rfl, rfl⟩
    decide

/-- Theorem 18 (Mirror-Free Control Group & Header Offset Bounds): for every power-of-two capacity
    `cap = 2^m` (`4 <= m <= 23`) and aligned group index `0 <= g < cap / 16`, `base = swiss-group-base(g)`
    equals `g * 16`, `co = swiss-ctrl-off(base)` equals `16 + base`, and the 16-byte control group
    `[co .. co + 15]` stays strictly inside `[16, 16 + cap)` (no 16-byte mirror needed). -/
theorem ctrl_group_in_bounds (m : Nat) (hm4 : 4 ≤ m) (hm23 : m ≤ 23) (g : Int)
    (hg0 : 0 ≤ g) (hg1 : g < ((2 ^ (m - 4) : Nat) : Int)) :
    let cap := ((2 ^ m : Nat) : Int)
    let base := swiss_map_swiss_group_base_typed g
    let co := swiss_map_swiss_ctrl_off_typed base
    cap ≤ swiss_map_max_cap_typed ∧
    0 ≤ base ∧
    base = g * 16 ∧
    base % 16 = 0 ∧
    base + 15 < cap ∧
    co = 16 + base ∧
    16 ≤ co ∧
    co + 15 < 16 + cap := by
  have hpow_split : 2 ^ m = 2 ^ (m - 4) * 16 := by
    have h16 : 2 ^ 4 = 16 := by decide
    rw [← h16, ← Nat.pow_add]; congr 1; omega
  have hpow_le23 : 2 ^ m ≤ 8388608 := by
    have h23 : 2 ^ 23 = 8388608 := by decide
    have := Nat.pow_le_pow_right (by omega : 0 < 2) hm23; omega
  have hgn : g = (g.toNat : Int) := by omega
  have hshl : swiss_map_swiss_group_base_typed g = ((g.toNat * 16 : Nat) : Int) := by
    unfold swiss_map_swiss_group_base_typed
    rw [hgn]
    have h16 : 2 ^ 4 = 16 := by decide
    have h := fxShl_nat (a := g.toNat) (s := 4) (by omega) (by omega) (by rw [Nat.shiftLeft_eq, h16]; omega)
    rw [Nat.shiftLeft_eq, h16] at h; exact h
  have hco : swiss_map_swiss_ctrl_off_typed ((g.toNat * 16 : Nat) : Int) = ((16 + g.toNat * 16 : Nat) : Int) := by
    unfold swiss_map_swiss_ctrl_off_typed
    exact fxAdd_nat (a := 16) (b := g.toNat * 16) (by omega)
  have hmc : swiss_map_max_cap_typed = 8388608 := rfl
  dsimp only
  rw [hshl, hco, hmc]
  refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega⟩

/-- Theorem 19 (Interleaved KV & Value Offset Exactness + Arena Bounds): for every power-of-two capacity
    `cap = 2^m` (`4 <= m <= 23`), `gmask = cap / 16 - 1`, and `0 <= slot < cap`,
    `off = swiss-kv-off(gmask, slot)` equals `16 + cap + 16 * slot`, `voff = swiss-val-off(gmask, slot)`
    equals `off + 8`, both stay strictly inside `[16 + cap, 16 + 17 * cap)`, and `swiss-kv-off(gmask, cap)`
    equals the exact arena size `16 + 17 * cap`. -/
theorem kv_off_in_bounds (m : Nat) (hm4 : 4 ≤ m) (hm23 : m ≤ 23) (slot : Nat)
    (hslot : slot < 2 ^ m) :
    let cap := ((2 ^ m : Nat) : Int)
    let gmask := ((2 ^ (m - 4) - 1 : Nat) : Int)
    let off := swiss_map_swiss_kv_off_typed gmask (slot : Int)
    let voff := swiss_map_swiss_val_off_typed gmask (slot : Int)
    off = 16 + cap + 16 * (slot : Int) ∧
    off % 16 = 0 ∧
    16 + cap ≤ off ∧
    off + 15 < 16 + 17 * cap ∧
    voff = off + 8 ∧
    voff + 7 < 16 + 17 * cap ∧
    swiss_map_swiss_kv_off_typed gmask cap = 16 + 17 * cap := by
  have h16 : 2 ^ 4 = 16 := by decide
  have h23 : 2 ^ 23 = 8388608 := by decide
  have hpow_split : 2 ^ m = 2 ^ (m - 4) * 16 := by
    rw [← h16, ← Nat.pow_add]; congr 1; omega
  have hpow_pos : 1 ≤ 2 ^ (m - 4) := Nat.one_le_two_pow
  have hpow_le23 : 2 ^ m ≤ 8388608 := by
    have := Nat.pow_le_pow_right (by omega : 0 < 2) hm23; omega
  have hkv_eval : ∀ s : Nat, s ≤ 2 ^ m →
      swiss_map_swiss_kv_off_typed ((2 ^ (m - 4) - 1 : Nat) : Int) (s : Int) =
        (((((2 ^ (m - 4) - 1) + 2) + s) * 16 : Nat) : Int) := by
    intro s hs
    unfold swiss_map_swiss_kv_off_typed
    have ha1 : aFxAddInt ((2 ^ (m - 4) - 1 : Nat) : Int) 2 = (((2 ^ (m - 4) - 1) + 2 : Nat) : Int) :=
      fxAdd_nat (a := 2 ^ (m - 4) - 1) (b := 2) (by omega)
    have ha2 : aFxAddInt (((2 ^ (m - 4) - 1) + 2 : Nat) : Int) (s : Int) =
        ((((2 ^ (m - 4) - 1) + 2) + s : Nat) : Int) :=
      fxAdd_nat (a := (2 ^ (m - 4) - 1) + 2) (b := s) (by omega)
    have hs4 : aFxShlInt ((((2 ^ (m - 4) - 1) + 2) + s : Nat) : Int) 4 =
        (((((2 ^ (m - 4) - 1) + 2) + s) <<< 4 : Nat) : Int) :=
      fxShl_nat (a := ((2 ^ (m - 4) - 1) + 2) + s) (s := 4) (by omega) (by omega) (by rw [Nat.shiftLeft_eq, h16]; omega)
    rw [ha1, ha2, hs4, Nat.shiftLeft_eq, h16]
  have hval_eval : swiss_map_swiss_val_off_typed ((2 ^ (m - 4) - 1 : Nat) : Int) (slot : Int) =
      ((((((2 ^ (m - 4) - 1) + 2) + slot) * 16 + 8 : Nat) : Int)) := by
    unfold swiss_map_swiss_val_off_typed
    have hkv := hkv_eval slot (by omega)
    unfold swiss_map_swiss_kv_off_typed at hkv
    rw [hkv]
    exact fxAdd_nat (a := (((2 ^ (m - 4) - 1) + 2) + slot) * 16) (b := 8) (by omega)
  dsimp only
  rw [hkv_eval slot (by omega), hkv_eval (2 ^ m) (Nat.le_refl _), hval_eval]
  refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega⟩

/-! ## Section 7: Lossless 61-Bit Fixnum 2x32-Bit Little-Endian Round-Trip -/

/-- Theorem 20 (Lossless i64 Encoding): `(lo32, hi32)` reconstructs every 61-bit signed Alien `i64`
    (including `0`, `-1`, `-2^60`, `2^60 - 1`) identically. -/
theorem i64_u32_roundtrip (x : Int) (hx0 : -aFxHalf ≤ x) (hx1 : x < aFxHalf) :
    swiss_map_swiss_i64_from_u32s_typed
      (swiss_map_swiss_i64_lo32_typed x)
      (swiss_map_swiss_i64_hi32_typed x) = x := by
  unfold swiss_map_swiss_i64_from_u32s_typed swiss_map_swiss_i64_lo32_typed swiss_map_swiss_i64_hi32_typed
  let u : Nat := (Int.emod x aFxModVal).toNat
  have hu_lt : u < 2305843009213693952 := by
    have h0 : 0 ≤ Int.emod x aFxModVal := Int.emod_nonneg x (by simp [aFxModVal])
    have h1 : Int.emod x aFxModVal < aFxModVal := Int.emod_lt_of_pos x (by simp [aFxModVal])
    dsimp only [u]; simp only [aFxModVal] at h0 h1 ⊢; omega
  have hlo : aFxAndInt x 4294967295 = ((u % 4294967296 : Nat) : Int) := by
    simp only [aFxAndInt, Int.ofNat_eq_natCast]
    have hc : (Int.emod (4294967295 : Int) aFxModVal).toNat = 4294967295 := emod_nat_lt (n := 4294967295) (by omega)
    rw [hc, Nat.and_two_pow_sub_one_eq_mod (n := 32)]
    exact fxWrap_nat (Nat.lt_of_lt_of_le (Nat.mod_lt _ (by omega)) (by omega))
  have hshr32_eq : aFxShrInt x 32 = x / 4294967296 := by
    simp only [aFxShrInt]
    rw [fxWrap_eq_self (n := 32) (by simp [aFxHalf]) (by simp [aFxHalf]), fxWrap_eq_self hx0 hx1]
    have h32 : (Int.emod (32 : Int) 64).toNat = 32 := by decide
    have hpow : (2 : Int) ^ 32 = 4294967296 := by decide
    rw [h32, hpow, int_fdiv_eq_ediv_pos x 4294967296 (by omega)]
    exact fxWrap_eq_self (by simp only [aFxHalf] at hx0 hx1 ⊢; omega)
                         (by simp only [aFxHalf] at hx0 hx1 ⊢; omega)
  have hhi_mod : (Int.emod (x / 4294967296) aFxModVal).toNat % 4294967296 % 536870912 = u / 4294967296 := by
    dsimp only [u]
    simp only [aFxModVal, aFxHalf] at hx0 hx1 ⊢
    change (x / 4294967296 % 2305843009213693952).toNat % 4294967296 % 536870912 =
      (x % 2305843009213693952).toNat / 4294967296
    omega
  have hhi : aFxAndInt (aFxShrInt x 32) 4294967295 =
      (((Int.emod (x / 4294967296) aFxModVal).toNat % 4294967296 : Nat) : Int) := by
    rw [hshr32_eq]
    simp only [aFxAndInt, Int.ofNat_eq_natCast]
    have hc : (Int.emod (4294967295 : Int) aFxModVal).toNat = 4294967295 := emod_nat_lt (n := 4294967295) (by omega)
    rw [hc, Nat.and_two_pow_sub_one_eq_mod (n := 32)]
    exact fxWrap_nat (Nat.lt_of_lt_of_le (Nat.mod_lt _ (by omega)) (by omega))
  rw [hlo, hhi]
  let hiN := (Int.emod (x / 4294967296) aFxModVal).toNat % 4294967296
  have hhiN_lt : hiN < 4294967296 := Nat.mod_lt _ (by omega)
  have hshl32 : (Int.emod (aFxShlInt (hiN : Int) 32) aFxModVal).toNat = (u / 4294967296) * 4294967296 := by
    simp only [aFxShlInt, Int.ofNat_eq_natCast]
    rw [fxWrap_eq_self (n := 32) (by simp [aFxHalf]) (by simp [aFxHalf]), emod_nat_lt (n := hiN) (by omega)]
    have h32 : (Int.emod (32 : Int) 64).toNat = 32 := by decide
    rw [h32, Nat.shiftLeft_eq]
    have hmod_wrap : ∀ n : Nat, (Int.emod (aFxWrap (n : Int)) aFxModVal).toNat = n % 2305843009213693952 := by
      intro n
      simp only [aFxWrap, aFxModVal, aFxHalf]
      change ((if (n : Int) % 2305843009213693952 ≥ 1152921504606846976
               then (n : Int) % 2305843009213693952 - 2305843009213693952
               else (n : Int) % 2305843009213693952) % 2305843009213693952).toNat = n % 2305843009213693952
      split <;> omega
    rw [hmod_wrap]
    have hpow32 : 2 ^ 32 = 4294967296 := by decide
    have hpow61 : 2305843009213693952 = 536870912 * 4294967296 := by decide
    rw [hpow32, hpow61, Nat.mul_mod_mul_right, hhi_mod]
  simp only [aFxOrInt, Int.ofNat_eq_natCast]
  rw [emod_nat_lt (n := u % 4294967296) (Nat.lt_of_lt_of_le (Nat.mod_lt _ (by omega)) (by omega)), hshl32]
  have hor_eq : (u % 4294967296) ||| ((u / 4294967296) * 4294967296) = u := by
    apply Nat.eq_of_testBit_eq; intro k
    have hu_split : u = (u % 4294967296) + 2 ^ 32 * (u / 4294967296) := by
      have : 2 ^ 32 = 4294967296 := by decide
      omega
    conv => rhs; rw [hu_split]
    rw [testBit_add_pow2 (u % 4294967296) (u / 4294967296) 32 k (Nat.mod_lt u (by omega))]
    rw [Nat.testBit_or]
    have hsh : (u / 4294967296) * 4294967296 = (u / 4294967296) <<< 32 := by
      have h232 : 2 ^ 32 = 4294967296 := by decide
      rw [Nat.shiftLeft_eq, h232]
    rw [hsh, Nat.testBit_shiftLeft]
    by_cases hk : k < 32
    · have hge : ¬ (32 ≤ k) := by omega
      simp [hk, hge]
    · have hge : 32 ≤ k := by omega
      have hlt32 : u % 4294967296 < 2 ^ 32 := Nat.mod_lt u (by omega)
      have hlo0 : (u % 4294967296).testBit k = false :=
        Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hlt32 (Nat.pow_le_pow_right (by omega) hge))
      simp [hk, hge, hlo0]
  rw [hor_eq]
  dsimp only [u]
  simp only [aFxWrap, aFxModVal, aFxHalf] at hx0 hx1 ⊢
  change (if ((x % 2305843009213693952).toNat : Int) % 2305843009213693952 ≥ 1152921504606846976
          then ((x % 2305843009213693952).toNat : Int) % 2305843009213693952 - 2305843009213693952
          else ((x % 2305843009213693952).toNat : Int) % 2305843009213693952) = x
  split <;> omega

/-! ## Section 8: Kernel Axiom Audit (0 sorry, 0 custom axioms) -/

#print axioms swiss_hash_bijective
#print axioms ctrl_sentinels_pinned
#print axioms h2_disjoint_from_sentinels
#print axioms ctrl_states_disjoint_partition
#print axioms ctrl_msb_iff_avail
#print axioms h1_in_group_bounds
#print axioms simd16_eq_mask_exact
#print axioms simd16_msb_mask_exact
#print axioms simd16_deleted_mask_exact
#print axioms simd16_full_mask_exact
#print axioms mask16_clear_lsb_exact
#print axioms h2s_pack_roundtrip_and_inc
#print axioms triangular_probe_step_closed_form
#print axioms triangular_probe_bijection
#print axioms load_factor_leaves_empty
#print axioms pow2_cap_valid
#print axioms rehash_cap_leaves_growth
#print axioms ctrl_group_in_bounds
#print axioms kv_off_in_bounds
#print axioms i64_u32_roundtrip

end SwissMapProof
