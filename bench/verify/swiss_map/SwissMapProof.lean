/-
  SwissMapProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 sorryAx)
  formal proofs for the clean-room 16-byte SWAR SwissTable integer map
  (`lib/swiss_map.aln`, mechanically extracted into `SwissMapExtracted.lean`).

  Attribution: Clean-room design inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0) and Abseil
  SwissTable 16-byte control-byte group probing.

  Verified public theorems (all bridged directly to `SwissMapExtracted.*_typed`, covering all 26 extracted roots):
  1.  `swiss_hash_bijective`: full bijection (injectivity, surjectivity, range preservation, and explicit two-sided inverse) of `swiss-hash` on the 61-bit signed fixnum domain `[-2^60, 2^60)`.
  2.  `h2_disjoint_from_sentinels`: `0 <= h2(h) <= 127`, disjoint from `CTRL-EMPTY (128)` and `CTRL-DELETED (254)`.
  3.  `ctrl_states_disjoint_partition`: exact partition of valid control bytes into FULL (0..127), EMPTY (128), DELETED (254).
  4.  `h1_in_group_bounds`: `0 <= swiss-h1(h, 2^m - 1) < 2^m` for all power-of-two group counts `2^m <= 2^59`.
  5.  `swar_match_exact`: exact bit-for-bit equivalence between `swiss-swar-match4(w, tag)` and bytewise equality across all 4 lanes and all `2^32 * 2^8` inputs (zero inter-lane carry/borrow false positives).
  6.  `swar_empty_exact`: unconditional exact bit-for-bit equivalence between `swiss-swar-empty4(w)` and `byte_j(w) == 0x80` across all 4 lanes.
  7.  `swar_empty_valid_exact`: exact equivalence of the fast 3-op `swiss-swar-empty4-valid(w)` and `swiss-swar-empty4(w)` on every valid SwissTable control word.
  8.  `swar_avail_valid_exact`: exact equivalence of the 1-op `swiss-swar-avail4(w)` and `(byte_j(w) == 0x80 || byte_j(w) == 0xFE)` on every valid control word.
  9.  `pack16_lane16_exact`: exact bit-position bijection of `swiss-pack16` and `swiss-lane16-of-tz` across all 16 slots of a 16-byte group, with non-slot bits `{4..7, 12..15, 20..23}` and `>= 28` proven 0 (`(p.toNat &&& 252645135) = p.toNat`).
  10. `pack_cm16_exact`: exact equivalence of the production 1-XOR `swiss-pack-cm16(swar-nm4 w0 pat, ..., swar-nm4 w3 pat)` formula with `swiss-pack16(swar-match4 w0 tag, ...)` and lane-exact 16-byte equality across all 16 slots.
  11. `triangular_probe_step_closed_form`: iterating `swiss-next-group` matches `(g0 + k*(k+1)/2) mod 2^m` for every step `k`.
  12. `triangular_probe_bijection`: `k -> (g0 + k*(k+1)/2) mod 2^m` is both injective and surjective (a bijection on `Fin (2^m)`) for every `m` and `g0`.
  13. `load_factor_leaves_empty`: `0 < swiss-max-load(cap) <= cap - 2 < cap` for all `cap >= 16` (leaving `>= cap/8 >= 2` EMPTY slots so every probe terminates).
  14. `pow2_cap_valid`: `swiss-pow2-cap(need)` yields a power-of-two capacity in `[16, MAX-CAP]` accommodating `need <= 7340032` with strictly positive empty slack, and returns fail-closed `0` for `7340032 < need < 2^60`.
  15. `rehash_cap_leaves_growth`: `swiss-rehash-cap(len, cap)` preserves power-of-two capacity and strictly increases headroom `len < swiss-max-load(ncap) < ncap` for all `4 <= m <= 23` (including `m = 23` `MAX-CAP` tombstone compaction when `len < 7340032`), and signals `ncap > MAX-CAP` when `cap = MAX-CAP` and `len = 7340032`.
  16. `ctrl_group_in_bounds`: for every valid power-of-two capacity `cap = 2^m` (`4 <= m <= 23`) and group index `g < cap / 16`, `base = swiss-group-base(g) = g * 16` is 16-byte aligned and satisfies `0 <= base` and `base + 15 < cap` (mirror-free control region).
  17. `i64_u32_roundtrip`: lossless 2x32-bit little-endian round-trip for every 61-bit signed fixnum `x in [-2^60, 2^60 - 1]`.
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

private theorem fxMul_nat {a b : Nat} (ha : a < 1152921504606846976)
    (hb : b < 1152921504606846976) (hab : a * b < 1152921504606846976) :
    aFxMulInt (a : Int) (b : Int) = ((a * b : Nat) : Int) := by
  simp only [aFxMulInt]
  rw [fxWrap_nat ha, fxWrap_nat hb]
  have hcast : (a : Int) * (b : Int) = ((a * b : Nat) : Int) := by exact (Int.natCast_mul a b).symm
  rw [hcast]
  exact fxWrap_nat hab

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

private theorem testBit_add_256 (a b k : Nat) (ha : a < 256) :
    (a + 256 * b).testBit k = if k < 8 then a.testBit k else b.testBit (k - 8) :=
  testBit_add_pow2 a b 8 k ha

private theorem xor_add_256 (a b c d : Nat) (ha : a < 256) (hc : c < 256) :
    (a + 256 * b) ^^^ (c + 256 * d) = (a ^^^ c) + 256 * (b ^^^ d) := by
  have hx : a ^^^ c < 256 := Nat.xor_lt_two_pow (n := 8) ha hc
  apply Nat.eq_of_testBit_eq; intro k
  rw [Nat.testBit_xor, testBit_add_256 a b k ha, testBit_add_256 c d k hc, testBit_add_256 (a ^^^ c) (b ^^^ d) k hx]
  by_cases hk : k < 8 <;> simp [hk, Nat.testBit_xor]

private theorem and_add_256 (a b c d : Nat) (ha : a < 256) (hc : c < 256) :
    (a + 256 * b) &&& (c + 256 * d) = (a &&& c) + 256 * (b &&& d) := by
  have hx : a &&& c < 256 := Nat.lt_of_le_of_lt Nat.and_le_left ha
  apply Nat.eq_of_testBit_eq; intro k
  rw [Nat.testBit_and, testBit_add_256 a b k ha, testBit_add_256 c d k hc, testBit_add_256 (a &&& c) (b &&& d) k hx]
  by_cases hk : k < 8 <;> simp [hk, Nat.testBit_and]

private theorem or_add_256 (a b c d : Nat) (ha : a < 256) (hc : c < 256) :
    (a + 256 * b) ||| (c + 256 * d) = (a ||| c) + 256 * (b ||| d) := by
  have hx : a ||| c < 256 := Nat.or_lt_two_pow (n := 8) ha hc
  apply Nat.eq_of_testBit_eq; intro k
  rw [Nat.testBit_or, testBit_add_256 a b k ha, testBit_add_256 c d k hc, testBit_add_256 (a ||| c) (b ||| d) k hx]
  by_cases hk : k < 8 <;> simp [hk, Nat.testBit_or]

private theorem split4_bytes (w : Nat) (hw : w < 4294967296) :
    w = (w % 256) + 256 * (((w / 256) % 256) + 256 * (((w / 65536) % 256) + 256 * ((w / 16777216) % 256))) := by
  omega

/-- Extract byte lane `j` (`0..3`) of unsigned 32-bit word `w`. -/
def byteLane (w j : Nat) : Nat := (w >>> (8 * j)) &&& 255

private theorem byteLane_pack4 (b0 b1 b2 b3 : Nat)
    (h0 : b0 < 256) (h1 : b1 < 256) (h2 : b2 < 256) (h3 : b3 < 256) :
    byteLane (b0 + 256 * (b1 + 256 * (b2 + 256 * b3))) 0 = b0 ∧
    byteLane (b0 + 256 * (b1 + 256 * (b2 + 256 * b3))) 1 = b1 ∧
    byteLane (b0 + 256 * (b1 + 256 * (b2 + 256 * b3))) 2 = b2 ∧
    byteLane (b0 + 256 * (b1 + 256 * (b2 + 256 * b3))) 3 = b3 := by
  unfold byteLane
  simp only [Nat.shiftRight_eq_div_pow, Nat.and_two_pow_sub_one_eq_mod (n := 8)]
  refine ⟨by omega, by omega, by omega, by omega⟩

private theorem msb_bit_pack4 (d0 d1 d2 d3 : Nat)
    (h0 : d0 = 0 ∨ d0 = 128) (h1 : d1 = 0 ∨ d1 = 128)
    (h2 : d2 = 0 ∨ d2 = 128) (h3 : d3 = 0 ∨ d3 = 128) :
    (((d0 + 256 * (d1 + 256 * (d2 + 256 * d3))) >>> 7) &&& 1 = 1 ↔ d0 = 128) ∧
    (((d0 + 256 * (d1 + 256 * (d2 + 256 * d3))) >>> 15) &&& 1 = 1 ↔ d1 = 128) ∧
    (((d0 + 256 * (d1 + 256 * (d2 + 256 * d3))) >>> 23) &&& 1 = 1 ↔ d2 = 128) ∧
    (((d0 + 256 * (d1 + 256 * (d2 + 256 * d3))) >>> 31) &&& 1 = 1 ↔ d3 = 128) := by
  rcases h0 with rfl | rfl <;> rcases h1 with rfl | rfl <;>
  rcases h2 with rfl | rfl <;> rcases h3 with rfl | rfl <;> decide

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
      let u := toU61 x
      let u1 := u ^^^ (u >>> 31)
      let u2 := (u1 * 861740826845236827) % 2305843009213693952
      toU61 (swiss_map_swiss_hash_typed x) = u2 ^^^ (u2 >>> 30) := by
    intro x; dsimp only; unfold swiss_map_swiss_hash_typed; dsimp only
    rw [toU61_aFxXorInt, toU61_shr30_mask, toU61_aFxMulInt, toU61_aFxXorInt, toU61_shr31_mask]
    have hc : toU61 861740826845236827 = 861740826845236827 := by decide
    rw [hc]
  have hrange : ∀ x : Int, -aFxHalf ≤ swiss_map_swiss_hash_typed x ∧ swiss_map_swiss_hash_typed x < aFxHalf := by
    intro x; unfold swiss_map_swiss_hash_typed; dsimp only; unfold aFxXorInt; exact aFxWrap_bounds _
  have hleft : ∀ x : Int, -aFxHalf ≤ x → x < aFxHalf → swissHashInv (swiss_map_swiss_hash_typed x) = x := by
    intro x hx0 hx1
    unfold swissHashInv
    dsimp only
    rw [hto_hash x]
    have hu : toU61 x < 2305843009213693952 := toU61_lt x
    have hu1 : toU61 x ^^^ (toU61 x >>> 31) < 2305843009213693952 :=
      Nat.xor_lt_two_pow (n := 61) hu (by rw [Nat.shiftRight_eq_div_pow]; omega)
    have hu2 : ((toU61 x ^^^ (toU61 x >>> 31)) * 861740826845236827) % 2305843009213693952 < 2305843009213693952 :=
      Nat.mod_lt _ (by omega)
    rw [xor_shr30_left_inv _ hu2, mul_mod61_inv_left _ hu1, xor_shr31_invol _ hu]
    exact aFxWrap_toU61 hx0 hx1
  have hright : ∀ y : Int, -aFxHalf ≤ y → y < aFxHalf →
      -aFxHalf ≤ swissHashInv y ∧ swissHashInv y < aFxHalf ∧ swiss_map_swiss_hash_typed (swissHashInv y) = y := by
    intro y hy0 hy1
    refine ⟨(aFxWrap_bounds _).1, (aFxWrap_bounds _).2, ?_⟩
    have hhi := hrange (swissHashInv y)
    have hto : toU61 (swiss_map_swiss_hash_typed (swissHashInv y)) = toU61 y := by
      rw [hto_hash (swissHashInv y)]
      unfold swissHashInv; dsimp only
      rw [toU61_aFxWrap, toU61_nat_mod]
      have hyu : toU61 y < 2305843009213693952 := toU61_lt y
      have hzu : toU61 y ^^^ (toU61 y >>> 30) < 2305843009213693952 :=
        Nat.xor_lt_two_pow (n := 61) hyu (by rw [Nat.shiftRight_eq_div_pow]; omega)
      have hu2 : (toU61 y ^^^ (toU61 y >>> 30)) ^^^ ((toU61 y ^^^ (toU61 y >>> 30)) >>> 60) < 2305843009213693952 :=
        Nat.xor_lt_two_pow (n := 61) hzu (by rw [Nat.shiftRight_eq_div_pow]; omega)
      have hu1 : (((toU61 y ^^^ (toU61 y >>> 30)) ^^^ ((toU61 y ^^^ (toU61 y >>> 30)) >>> 60)) * 341911336640623059) %
          2305843009213693952 < 2305843009213693952 := Nat.mod_lt _ (by omega)
      have hu : ((((toU61 y ^^^ (toU61 y >>> 30)) ^^^ ((toU61 y ^^^ (toU61 y >>> 30)) >>> 60)) * 341911336640623059) %
          2305843009213693952) ^^^
          (((((toU61 y ^^^ (toU61 y >>> 30)) ^^^ ((toU61 y ^^^ (toU61 y >>> 30)) >>> 60)) * 341911336640623059) %
          2305843009213693952) >>> 31) < 2305843009213693952 :=
        Nat.xor_lt_two_pow (n := 61) hu1 (by rw [Nat.shiftRight_eq_div_pow]; omega)
      rw [Nat.mod_eq_of_lt hu, xor_shr31_invol _ hu1, mul_mod61_inv_right _ hu2, xor_shr30_right_inv _ hyu]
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

/-! ## Section 3: H2 Sentinel Disjointness, Control Partition & H1 Group Bounds -/

/-- Theorem 1: 7-bit H2 fingerprint always lies in `[0, 127]` and never collides with EMPTY (128) or DELETED (254). -/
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

/-- Theorem 2: Valid SwissTable control bytes partition cleanly into FULL, EMPTY, and DELETED. -/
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

/-- Theorem 3: Initial group index `swiss-h1(h, 2^m - 1)` always lies in `[0, 2^m)`. -/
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

/-! ## Section 3: Exact Borrow-Free 4-Byte SWAR Match, Empty & Available Masks -/

private def swarByteMatch (x : Nat) : Nat :=
  ((((x &&& 127) + 127) ||| x) &&& 128) ^^^ 128

private theorem swarByteMatch_exact (x : Nat) (hx : x < 256) :
    swarByteMatch x = if x = 0 then 128 else 0 := by
  unfold swarByteMatch
  by_cases h0 : x = 0
  · subst h0; decide
  · simp only [h0, ↓reduceIte]
    have hlo : x &&& 127 = x % 128 := Nat.and_two_pow_sub_one_eq_mod x 7
    rw [hlo]
    have hbit7 : ((((x % 128) + 127) ||| x) &&& 128) = 128 := by
      have hsub : ((((x % 128) + 127) ||| x) &&& 128) < 256 :=
        Nat.lt_of_le_of_lt Nat.and_le_right (by omega)
      apply Nat.eq_of_testBit_eq; intro k
      rw [Nat.testBit_and, Nat.testBit_or]
      by_cases hk : k = 7
      · subst hk
        have h128 : (128 : Nat).testBit 7 = true := by decide
        rw [h128, Bool.and_true]
        by_cases h128lt : x < 128
        · have hm : x % 128 = x := Nat.mod_eq_of_lt h128lt
          rw [hm]
          have ht : (x + 127).testBit 7 = true := by
            simp only [Nat.testBit, Nat.shiftRight_eq_div_pow]
            have : (x + 127) / 2 ^ 7 = 1 := by omega
            rw [this]; decide
          rw [ht, Bool.true_or]
        · have ht : x.testBit 7 = true := by
            simp only [Nat.testBit, Nat.shiftRight_eq_div_pow]
            have : x / 2 ^ 7 = 1 := by omega
            rw [this]; decide
          rw [ht, Bool.or_true]
      · have h128f : (128 : Nat).testBit k = false := by
          have : (128 : Nat) = 2 ^ 7 := by decide
          rw [this, Nat.testBit_two_pow]
          exact decide_eq_false (Ne.symm hk)
        rw [h128f, Bool.and_false]
    rw [hbit7]; decide

private theorem nat_xor_eq_zero_iff (a b : Nat) : a ^^^ b = 0 ↔ a = b := by
  constructor
  · intro h
    apply Nat.eq_of_testBit_eq; intro k
    have hk := congrArg (fun n => n.testBit k) h
    rw [Nat.testBit_xor, Nat.zero_testBit] at hk
    cases ha : a.testBit k <;> cases hb : b.testBit k <;> simp [ha, hb] at hk ⊢
  · intro h; subst h
    apply Nat.eq_of_testBit_eq; intro k
    rw [Nat.testBit_xor, Nat.zero_testBit]; cases (a.testBit k) <;> rfl

private theorem pack4_lt_u32 {a b c d : Nat} (ha : a < 256) (hb : b < 256) (hc : c < 256) (hd : d < 256) :
    a + 256 * (b + 256 * (c + 256 * d)) < 4294967296 := by omega

private theorem pack4_lt_fx61 {a b c d : Nat} (ha : a < 256) (hb : b < 256) (hc : c < 256) (hd : d < 256) :
    a + 256 * (b + 256 * (c + 256 * d)) < 1152921504606846976 := by omega

/-- Theorem 5 (Master SWAR Match Equivalence): for every 32-bit word `w`, every byte `tag < 256`,
    and every lane `j < 4`, bit `(8*j + 7)` of `swiss-swar-match4(w, tag)` is 1 iff `byte_j(w) = tag`,
    and all non-MSB lane bits are 0. -/
theorem swar_match_exact (w tag : Nat) (hw : w < 4294967296) (ht : tag < 256) :
    let m := swiss_map_swiss_swar_match4_typed (w : Int) (tag : Int)
    0 ≤ m ∧ m < 4294967296 ∧
    (m.toNat &&& 2139062143) = 0 ∧
    (∀ j : Nat, j < 4 → (((m.toNat >>> (8 * j + 7)) &&& 1 = 1) ↔ byteLane w j = tag)) := by
  have swar_match4_nat_form : ∀ (b0 b1 b2 b3 t : Nat),
      b0 < 256 → b1 < 256 → b2 < 256 → b3 < 256 → t < 256 →
      swiss_map_swiss_swar_match4_typed (((b0 + 256 * (b1 + 256 * (b2 + 256 * b3))) : Nat) : Int) (t : Int) =
      (((swarByteMatch (b0 ^^^ t) + 256 * (swarByteMatch (b1 ^^^ t) +
         256 * (swarByteMatch (b2 ^^^ t) + 256 * swarByteMatch (b3 ^^^ t)))) : Nat) : Int) := by
    intro b0 b1 b2 b3 t h0 h1 h2 h3 ht
    have hw : b0 + 256 * (b1 + 256 * (b2 + 256 * b3)) < 4294967296 := by omega
    have hpat_eq : t * 16843009 = t + 256 * (t + 256 * (t + 256 * t)) := by omega
    have hpat_lt : t * 16843009 < 4294967296 := by omega
    have ht255 : t &&& 255 = t := by
      rw [Nat.and_two_pow_sub_one_eq_mod (n := 8)]; exact Nat.mod_eq_of_lt ht
    have hx0 : b0 ^^^ t < 256 := Nat.xor_lt_two_pow (n := 8) h0 ht
    have hx1 : b1 ^^^ t < 256 := Nat.xor_lt_two_pow (n := 8) h1 ht
    have hx2 : b2 ^^^ t < 256 := Nat.xor_lt_two_pow (n := 8) h2 ht
    have hx3 : b3 ^^^ t < 256 := Nat.xor_lt_two_pow (n := 8) h3 ht
    have ha0 : (b0 ^^^ t) &&& 127 < 128 := Nat.lt_of_le_of_lt Nat.and_le_right (by omega)
    have ha1 : (b1 ^^^ t) &&& 127 < 128 := Nat.lt_of_le_of_lt Nat.and_le_right (by omega)
    have ha2 : (b2 ^^^ t) &&& 127 < 128 := Nat.lt_of_le_of_lt Nat.and_le_right (by omega)
    have ha3 : (b3 ^^^ t) &&& 127 < 128 := Nat.lt_of_le_of_lt Nat.and_le_right (by omega)
    have hs0 : ((b0 ^^^ t) &&& 127) + 127 < 256 := by omega
    have hs1 : ((b1 ^^^ t) &&& 127) + 127 < 256 := by omega
    have hs2 : ((b2 ^^^ t) &&& 127) + 127 < 256 := by omega
    have hs3 : ((b3 ^^^ t) &&& 127) + 127 < 256 := by omega
    have ho0 : (((b0 ^^^ t) &&& 127) + 127) ||| (b0 ^^^ t) < 256 := Nat.or_lt_two_pow (n := 8) hs0 hx0
    have ho1 : (((b1 ^^^ t) &&& 127) + 127) ||| (b1 ^^^ t) < 256 := Nat.or_lt_two_pow (n := 8) hs1 hx1
    have ho2 : (((b2 ^^^ t) &&& 127) + 127) ||| (b2 ^^^ t) < 256 := Nat.or_lt_two_pow (n := 8) hs2 hx2
    have ho3 : (((b3 ^^^ t) &&& 127) + 127) ||| (b3 ^^^ t) < 256 := Nat.or_lt_two_pow (n := 8) hs3 hx3
    have hm0 : ((((b0 ^^^ t) &&& 127) + 127) ||| (b0 ^^^ t)) &&& 128 < 256 := Nat.lt_of_le_of_lt Nat.and_le_right (by omega)
    have hm1 : ((((b1 ^^^ t) &&& 127) + 127) ||| (b1 ^^^ t)) &&& 128 < 256 := Nat.lt_of_le_of_lt Nat.and_le_right (by omega)
    have hm2 : ((((b2 ^^^ t) &&& 127) + 127) ||| (b2 ^^^ t)) &&& 128 < 256 := Nat.lt_of_le_of_lt Nat.and_le_right (by omega)
    have hm3 : ((((b3 ^^^ t) &&& 127) + 127) ||| (b3 ^^^ t)) &&& 128 < 256 := Nat.lt_of_le_of_lt Nat.and_le_right (by omega)
    have hlo7_const : (2139062143 : Nat) = 127 + 256 * (127 + 256 * (127 + 256 * 127)) := by decide
    have hhi8_const : (2155905152 : Nat) = 128 + 256 * (128 + 256 * (128 + 256 * 128)) := by decide
    have hstep1 : aFxMulInt (aFxAndInt (t : Int) 255) 16843009 = ((t * 16843009 : Nat) : Int) := by
      have h1 : aFxAndInt (t : Int) 255 = (t : Int) := by
        have ha := fxAnd_nat (a := t) (b := 255) (by omega) (by omega)
        rw [ht255] at ha; exact ha
      rw [h1]
      exact fxMul_nat (a := t) (b := 16843009) (by omega) (by omega) (by omega)
    have hstep2 : aFxXorInt (((b0 + 256 * (b1 + 256 * (b2 + 256 * b3))) : Nat) : Int) ((t * 16843009 : Nat) : Int) =
        (((b0 ^^^ t) + 256 * ((b1 ^^^ t) + 256 * ((b2 ^^^ t) + 256 * (b3 ^^^ t))) : Nat) : Int) := by
      rw [fxXor_nat hw hpat_lt, hpat_eq,
          xor_add_256 b0 _ t _ h0 ht, xor_add_256 b1 _ t _ h1 ht, xor_add_256 b2 _ t _ h2 ht]
    generalize hx0_eq : b0 ^^^ t = x0 at hx0 ha0 hs0 ho0 hm0 hstep2 ⊢
    generalize hx1_eq : b1 ^^^ t = x1 at hx1 ha1 hs1 ho1 hm1 hstep2 ⊢
    generalize hx2_eq : b2 ^^^ t = x2 at hx2 ha2 hs2 ho2 hm2 hstep2 ⊢
    generalize hx3_eq : b3 ^^^ t = x3 at hx3 ha3 hs3 ho3 hm3 hstep2 ⊢
    have hxw_lt : x0 + 256 * (x1 + 256 * (x2 + 256 * x3)) < 4294967296 := by omega
    have hstep3 : aFxAndInt (((x0 + 256 * (x1 + 256 * (x2 + 256 * x3))) : Nat) : Int) 2139062143 =
        ((((x0 &&& 127) + 256 * ((x1 &&& 127) + 256 * ((x2 &&& 127) + 256 * (x3 &&& 127)))) : Nat) : Int) := by
      have hfx : aFxAndInt (((x0 + 256 * (x1 + 256 * (x2 + 256 * x3))) : Nat) : Int) 2139062143 =
          ((((x0 + 256 * (x1 + 256 * (x2 + 256 * x3))) &&& 2139062143) : Nat) : Int) :=
        fxAnd_nat (a := x0 + 256 * (x1 + 256 * (x2 + 256 * x3))) (b := 2139062143) (by omega) (by omega)
      rw [hfx, hlo7_const, and_add_256 x0 _ 127 _ hx0 (by omega), and_add_256 x1 _ 127 _ hx1 (by omega),
          and_add_256 x2 _ 127 _ hx2 (by omega)]
    have hstep4 : aFxAddInt ((((x0 &&& 127) + 256 * ((x1 &&& 127) + 256 * ((x2 &&& 127) + 256 * (x3 &&& 127)))) : Nat) : Int) 2139062143 =
        (((((x0 &&& 127) + 127) + 256 * (((x1 &&& 127) + 127) + 256 * (((x2 &&& 127) + 127) + 256 * ((x3 &&& 127) + 127)))) : Nat) : Int) := by
      have hfx : aFxAddInt ((((x0 &&& 127) + 256 * ((x1 &&& 127) + 256 * ((x2 &&& 127) + 256 * (x3 &&& 127)))) : Nat) : Int) 2139062143 =
          (((((x0 &&& 127) + 256 * ((x1 &&& 127) + 256 * ((x2 &&& 127) + 256 * (x3 &&& 127)))) + 2139062143) : Nat) : Int) :=
        fxAdd_nat (a := (x0 &&& 127) + 256 * ((x1 &&& 127) + 256 * ((x2 &&& 127) + 256 * (x3 &&& 127)))) (b := 2139062143) (by omega)
      rw [hfx]; apply congrArg (fun n : Nat => (n : Int)); omega
    have hstep5 : aFxOrInt (((((x0 &&& 127) + 127) + 256 * (((x1 &&& 127) + 127) + 256 * (((x2 &&& 127) + 127) + 256 * ((x3 &&& 127) + 127)))) : Nat) : Int)
        (((x0 + 256 * (x1 + 256 * (x2 + 256 * x3))) : Nat) : Int) =
        ((((((x0 &&& 127) + 127) ||| x0) + 256 * ((((x1 &&& 127) + 127) ||| x1) +
           256 * ((((x2 &&& 127) + 127) ||| x2) + 256 * (((x3 &&& 127) + 127) ||| x3)))) : Nat) : Int) := by
      rw [fxOr_nat (by omega) hxw_lt,
          or_add_256 _ _ x0 _ hs0 hx0, or_add_256 _ _ x1 _ hs1 hx1, or_add_256 _ _ x2 _ hs2 hx2]
    have hstep6 : aFxAndInt ((((((x0 &&& 127) + 127) ||| x0) + 256 * ((((x1 &&& 127) + 127) ||| x1) +
           256 * ((((x2 &&& 127) + 127) ||| x2) + 256 * (((x3 &&& 127) + 127) ||| x3)))) : Nat) : Int) 2155905152 =
        (((((((x0 &&& 127) + 127) ||| x0) &&& 128) + 256 * (((((x1 &&& 127) + 127) ||| x1) &&& 128) +
           256 * (((((x2 &&& 127) + 127) ||| x2) &&& 128) + 256 * ((((x3 &&& 127) + 127) ||| x3) &&& 128)))) : Nat) : Int) := by
      have hfx : aFxAndInt ((((((x0 &&& 127) + 127) ||| x0) + 256 * ((((x1 &&& 127) + 127) ||| x1) +
           256 * ((((x2 &&& 127) + 127) ||| x2) + 256 * (((x3 &&& 127) + 127) ||| x3)))) : Nat) : Int) 2155905152 =
          (((((((x0 &&& 127) + 127) ||| x0) + 256 * ((((x1 &&& 127) + 127) ||| x1) +
           256 * ((((x2 &&& 127) + 127) ||| x2) + 256 * (((x3 &&& 127) + 127) ||| x3)))) &&& 2155905152) : Nat) : Int) :=
        fxAnd_nat (b := 2155905152) (pack4_lt_fx61 ho0 ho1 ho2 ho3) (by omega)
      rw [hfx, hhi8_const,
          and_add_256 _ _ 128 _ ho0 (by omega), and_add_256 _ _ 128 _ ho1 (by omega),
          and_add_256 _ _ 128 _ ho2 (by omega)]
    have hstep7 : aFxXorInt (((((((x0 &&& 127) + 127) ||| x0) &&& 128) + 256 * (((((x1 &&& 127) + 127) ||| x1) &&& 128) +
           256 * (((((x2 &&& 127) + 127) ||| x2) &&& 128) + 256 * ((((x3 &&& 127) + 127) ||| x3) &&& 128)))) : Nat) : Int) 2155905152 =
        (((swarByteMatch x0 + 256 * (swarByteMatch x1 + 256 * (swarByteMatch x2 + 256 * swarByteMatch x3))) : Nat) : Int) := by
      have hfx : aFxXorInt (((((((x0 &&& 127) + 127) ||| x0) &&& 128) + 256 * (((((x1 &&& 127) + 127) ||| x1) &&& 128) +
           256 * (((((x2 &&& 127) + 127) ||| x2) &&& 128) + 256 * ((((x3 &&& 127) + 127) ||| x3) &&& 128)))) : Nat) : Int) 2155905152 =
          ((((((((x0 &&& 127) + 127) ||| x0) &&& 128) + 256 * (((((x1 &&& 127) + 127) ||| x1) &&& 128) +
           256 * (((((x2 &&& 127) + 127) ||| x2) &&& 128) + 256 * ((((x3 &&& 127) + 127) ||| x3) &&& 128)))) ^^^ 2155905152) : Nat) : Int) :=
        fxXor_nat (b := 2155905152) (pack4_lt_u32 hm0 hm1 hm2 hm3) (by omega)
      rw [hfx, hhi8_const,
          xor_add_256 _ _ 128 _ hm0 (by omega), xor_add_256 _ _ 128 _ hm1 (by omega),
          xor_add_256 _ _ 128 _ hm2 (by omega)]
      rfl
    unfold swiss_map_swiss_swar_match4_typed swiss_map_swiss_swar_nm4_typed
    dsimp only
    rw [hstep1, hstep2, hstep3, hstep4, hstep5, hstep6, hstep7]
  let b0 := w % 256
  let b1 := (w / 256) % 256
  let b2 := (w / 65536) % 256
  let b3 := (w / 16777216) % 256
  have h0 : b0 < 256 := Nat.mod_lt _ (by omega)
  have h1 : b1 < 256 := Nat.mod_lt _ (by omega)
  have h2 : b2 < 256 := Nat.mod_lt _ (by omega)
  have h3 : b3 < 256 := Nat.mod_lt _ (by omega)
  have hw_eq : w = b0 + 256 * (b1 + 256 * (b2 + 256 * b3)) := split4_bytes w hw
  have hm := swar_match4_nat_form b0 b1 b2 b3 tag h0 h1 h2 h3 ht
  rw [← hw_eq] at hm
  have hx0 : b0 ^^^ tag < 256 := Nat.xor_lt_two_pow (n := 8) h0 ht
  have hx1 : b1 ^^^ tag < 256 := Nat.xor_lt_two_pow (n := 8) h1 ht
  have hx2 : b2 ^^^ tag < 256 := Nat.xor_lt_two_pow (n := 8) h2 ht
  have hx3 : b3 ^^^ tag < 256 := Nat.xor_lt_two_pow (n := 8) h3 ht
  have hd0 : swarByteMatch (b0 ^^^ tag) = if b0 = tag then 128 else 0 := by
    rw [swarByteMatch_exact _ hx0]; by_cases he : b0 = tag <;> simp [he, nat_xor_eq_zero_iff]
  have hd1 : swarByteMatch (b1 ^^^ tag) = if b1 = tag then 128 else 0 := by
    rw [swarByteMatch_exact _ hx1]; by_cases he : b1 = tag <;> simp [he, nat_xor_eq_zero_iff]
  have hd2 : swarByteMatch (b2 ^^^ tag) = if b2 = tag then 128 else 0 := by
    rw [swarByteMatch_exact _ hx2]; by_cases he : b2 = tag <;> simp [he, nat_xor_eq_zero_iff]
  have hd3 : swarByteMatch (b3 ^^^ tag) = if b3 = tag then 128 else 0 := by
    rw [swarByteMatch_exact _ hx3]; by_cases he : b3 = tag <;> simp [he, nat_xor_eq_zero_iff]
  let d0 := swarByteMatch (b0 ^^^ tag)
  let d1 := swarByteMatch (b1 ^^^ tag)
  let d2 := swarByteMatch (b2 ^^^ tag)
  let d3 := swarByteMatch (b3 ^^^ tag)
  have hd0c : d0 = 0 ∨ d0 = 128 := by dsimp only [d0]; rw [hd0]; split <;> simp
  have hd1c : d1 = 0 ∨ d1 = 128 := by dsimp only [d1]; rw [hd1]; split <;> simp
  have hd2c : d2 = 0 ∨ d2 = 128 := by dsimp only [d2]; rw [hd2]; split <;> simp
  have hd3c : d3 = 0 ∨ d3 = 128 := by dsimp only [d3]; rw [hd3]; split <;> simp
  dsimp only
  rw [hm]
  refine ⟨by omega, ?_, ?_, ?_⟩
  · rcases hd0c with h | h <;> rcases hd1c with h' | h' <;>
    rcases hd2c with h'' | h'' <;> rcases hd3c with h''' | h''' <;>
    dsimp only [d0, d1, d2, d3] at h h' h'' h''' <;> omega
  · simp only [Int.toNat_natCast]
    rcases hd0c with h | h <;> rcases hd1c with h' | h' <;>
    rcases hd2c with h'' | h'' <;> rcases hd3c with h''' | h''' <;>
    dsimp only [d0, d1, d2, d3] at h h' h'' h''' <;>
    rw [h, h', h'', h'''] <;> decide
  · intro j hj
    simp only [Int.toNat_natCast]
    have hbl := byteLane_pack4 b0 b1 b2 b3 h0 h1 h2 h3
    rw [← hw_eq] at hbl
    have hmb := msb_bit_pack4 d0 d1 d2 d3 hd0c hd1c hd2c hd3c
    have hiff0 : d0 = 128 ↔ b0 = tag := by dsimp only [d0]; rw [hd0]; split <;> simp [*]
    have hiff1 : d1 = 128 ↔ b1 = tag := by dsimp only [d1]; rw [hd1]; split <;> simp [*]
    have hiff2 : d2 = 128 ↔ b2 = tag := by dsimp only [d2]; rw [hd2]; split <;> simp [*]
    have hiff3 : d3 = 128 ↔ b3 = tag := by dsimp only [d3]; rw [hd3]; split <;> simp [*]
    match j with
    | 0 => rw [hbl.1]; exact hmb.1.trans hiff0
    | 1 => rw [hbl.2.1]; exact hmb.2.1.trans hiff1
    | 2 => rw [hbl.2.2.1]; exact hmb.2.2.1.trans hiff2
    | 3 => rw [hbl.2.2.2]; exact hmb.2.2.2.trans hiff3
    | j + 4 => omega

/-- Theorem 5 (Unconditional SWAR Empty Mask): `swiss-swar-empty4(w)` is bit-for-bit exact
    for `byte_j(w) == 0x80` (128) on all 4 lanes of any 32-bit word `w`. -/
theorem swar_empty_exact (w : Nat) (hw : w < 4294967296) :
    let m := swiss_map_swiss_swar_empty4_typed (w : Int)
    0 ≤ m ∧ m < 4294967296 ∧
    (m.toNat &&& 2139062143) = 0 ∧
    (∀ j : Nat, j < 4 → (((m.toNat >>> (8 * j + 7)) &&& 1 = 1) ↔ byteLane w j = 128)) := by
  exact swar_match_exact w 128 hw (by omega)

/-- Valid 4-byte SwissTable control word predicate: every byte is FULL (0..127), EMPTY (128), or DELETED (254). -/
def IsValidCtrlWord4 (w : Nat) : Prop :=
  w < 4294967296 ∧ ∀ j : Nat, j < 4 → IsValidCtrlByte (byteLane w j)

private theorem valid_ctrl_bit7_bit6 (b : Nat) (hv : IsValidCtrlByte b) :
    (b.testBit 7 && !(b.testBit 6)) = decide (b = 128) := by
  rcases hv with h | rfl | rfl
  · have h7 : b.testBit 7 = false := Nat.testBit_lt_two_pow h
    have hne : b ≠ 128 := by omega
    simp [h7, hne]
  · decide
  · decide

private theorem valid_ctrl_bit7 (b : Nat) (hv : IsValidCtrlByte b) :
    b.testBit 7 = decide (b = 128 ∨ b = 254) := by
  rcases hv with h | rfl | rfl
  · have h7 : b.testBit 7 = false := Nat.testBit_lt_two_pow h
    have hne : ¬ (b = 128 ∨ b = 254) := by omega
    simp [h7, hne]
  · decide
  · decide

/-- Theorem 6 (Fast Hot-Path Empty Equivalence): on every valid 4-byte SwissTable control word,
    the 3-op hot-path `swiss-swar-empty4-valid(w)` equals the exact `swiss-swar-empty4(w)`. -/
theorem swar_empty_valid_exact (w : Nat) (hv : IsValidCtrlWord4 w) :
    swiss_map_swiss_swar_empty4_valid_typed (w : Int) =
    swiss_map_swiss_swar_empty4_typed (w : Int) := by
  have hw := hv.1
  have hvalid := hv.2
  have hm := swar_empty_exact w hw
  have hshl_lt : w <<< 1 < 1152921504606846976 := by
    have h2 : 2 ^ 1 = 2 := by decide
    rw [Nat.shiftLeft_eq, h2]; omega
  have hshl : aFxShlInt (w : Int) 1 = ((w <<< 1 : Nat) : Int) :=
    fxShl_nat (a := w) (s := 1) (by omega) (by omega) hshl_lt
  have hneg1 : (Int.emod (-1 : Int) aFxModVal).toNat = 2305843009213693951 := by decide
  have hlhs_nat : swiss_map_swiss_swar_empty4_valid_typed (w : Int) =
      (((w &&& ((w <<< 1) ^^^ 2305843009213693951)) &&& 2155905152 : Nat) : Int) := by
    unfold swiss_map_swiss_swar_empty4_valid_typed
    rw [hshl]
    have hxor : aFxXorInt ((w <<< 1 : Nat) : Int) (-1) =
        aFxWrap (((w <<< 1) ^^^ 2305843009213693951 : Nat) : Int) := by
      simp only [aFxXorInt, Int.ofNat_eq_natCast]
      rw [emod_nat_lt (by omega), hneg1]
    rw [hxor]
    have hlt61 : (w <<< 1) ^^^ 2305843009213693951 < 2305843009213693952 :=
      Nat.xor_lt_two_pow (n := 61) (by omega) (by decide)
    have hmod_xor : (Int.emod (aFxWrap (((w <<< 1) ^^^ 2305843009213693951 : Nat) : Int)) aFxModVal).toNat =
        (w <<< 1) ^^^ 2305843009213693951 := by
      let u := (w <<< 1) ^^^ 2305843009213693951
      have hu : u < 2305843009213693952 := hlt61
      change (Int.emod (aFxWrap (u : Int)) aFxModVal).toNat = u
      simp only [aFxWrap, aFxModVal, aFxHalf]
      have hme : Int.emod (u : Int) 2305843009213693952 = (u : Int) := Int.emod_eq_of_lt (by omega) (by omega)
      rw [hme]
      by_cases hge : (1152921504606846976 : Int) ≤ (u : Int)
      · simp only [hge, ↓reduceIte]
        have hsub : Int.emod ((u : Int) - 2305843009213693952) 2305843009213693952 = (u : Int) := by
          change ((u : Int) - 2305843009213693952) % 2305843009213693952 = (u : Int)
          omega
        rw [hsub, Int.toNat_natCast]
      · simp only [hge, ↓reduceIte, hme, Int.toNat_natCast]
    have hand1 : aFxAndInt (w : Int) (aFxWrap (((w <<< 1) ^^^ 2305843009213693951 : Nat) : Int)) =
        ((w &&& ((w <<< 1) ^^^ 2305843009213693951) : Nat) : Int) := by
      simp only [aFxAndInt, Int.ofNat_eq_natCast]
      rw [emod_nat_lt (by omega), hmod_xor]
      exact fxWrap_nat (Nat.lt_of_le_of_lt Nat.and_le_left (by omega))
    rw [hand1]
    have hc80 : (2155905152 : Int) = ((2155905152 : Nat) : Int) := rfl
    rw [hc80]
    exact fxAnd_nat (Nat.lt_of_le_of_lt Nat.and_le_left (by omega)) (by omega)
  rw [hlhs_nat]
  have hrhs_eq : swiss_map_swiss_swar_empty4_typed (w : Int) =
      ((swiss_map_swiss_swar_empty4_typed (w : Int)).toNat : Int) := by
    have h0 := hm.1
    omega
  rw [hrhs_eq]
  apply congrArg (fun n : Nat => (n : Int))
  apply Nat.eq_of_testBit_eq
  intro k
  rw [Nat.testBit_and, Nat.testBit_and, Nat.testBit_xor, Nat.testBit_shiftLeft]
  by_cases hmask : (2155905152 : Nat).testBit k = true
  · have hklt : k < 32 := by
      by_cases h32 : k < 32
      · exact h32
      · exfalso
        have hf : (2155905152 : Nat).testBit k = false :=
          Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le (by decide : 2155905152 < 2 ^ 32)
            (Nat.pow_le_pow_right (by omega) (by omega)))
        rw [hf] at hmask; cases hmask
    have hk_cases : k = 7 ∨ k = 15 ∨ k = 23 ∨ k = 31 := by
      have hfin : ∀ i : Fin 32, (2155905152 : Nat).testBit i.val = true →
          i.val = 7 ∨ i.val = 15 ∨ i.val = 23 ∨ i.val = 31 := by decide
      exact hfin ⟨k, hklt⟩ hmask
    have hbit_rhs : ∀ j : Nat, j < 4 →
        (swiss_map_swiss_swar_empty4_typed (w : Int)).toNat.testBit (8 * j + 7) =
        decide (byteLane w j = 128) := by
      intro j hj
      have hiff := hm.2.2.2 j hj
      have htb : (swiss_map_swiss_swar_empty4_typed (w : Int)).toNat.testBit (8 * j + 7) = true ↔
          (((swiss_map_swiss_swar_empty4_typed (w : Int)).toNat >>> (8 * j + 7)) &&& 1 = 1) := by
        rw [Nat.testBit, Nat.one_and_eq_mod_two, Nat.and_one_is_mod]
        have hlt2 : ((swiss_map_swiss_swar_empty4_typed (w : Int)).toNat >>> (8 * j + 7)) % 2 < 2 := Nat.mod_lt _ (by omega)
        cases hrem : ((swiss_map_swiss_swar_empty4_typed (w : Int)).toNat >>> (8 * j + 7)) % 2 with
        | zero => decide
        | succ m =>
          have hm0 : m = 0 := by omega
          subst hm0; decide
      cases hb : (swiss_map_swiss_swar_empty4_typed (w : Int)).toNat.testBit (8 * j + 7)
      · symm; rw [decide_eq_false_iff_not]; intro heq
        have ht1 := hiff.mpr heq
        have ht2 := htb.mpr ht1
        rw [hb] at ht2; cases ht2
      · symm; rw [decide_eq_true_eq]; exact hiff.mp (htb.mp hb)
    have hbyte_bit : ∀ j p : Nat, p < 8 → (byteLane w j).testBit p = w.testBit (8 * j + p) := by
      intro j p hp
      unfold byteLane
      rw [Nat.testBit_and, Nat.testBit_shiftRight]
      have h255 : (255 : Nat).testBit p = true := by
        have hfin : ∀ q : Fin 8, (255 : Nat).testBit q.val = true := by decide
        exact hfin ⟨p, hp⟩
      rw [h255, Bool.and_true]
    rcases hk_cases with rfl | rfl | rfl | rfl
    · have h7 := hbit_rhs 0 (by omega); simp only [Nat.mul_zero, Nat.zero_add] at h7
      have hv0 := valid_ctrl_bit7_bit6 (byteLane w 0) (hvalid 0 (by omega))
      rw [hbyte_bit 0 7 (by omega), hbyte_bit 0 6 (by omega)] at hv0
      have h61 : (2305843009213693951 : Nat).testBit 7 = true := by decide
      rw [h7, ← hv0, hmask, h61]; cases (w.testBit 7) <;> cases (w.testBit 6) <;> rfl
    · have h15 := hbit_rhs 1 (by omega)
      have hv1 := valid_ctrl_bit7_bit6 (byteLane w 1) (hvalid 1 (by omega))
      rw [hbyte_bit 1 7 (by omega), hbyte_bit 1 6 (by omega)] at hv1
      have h61 : (2305843009213693951 : Nat).testBit 15 = true := by decide
      rw [h15, ← hv1, hmask, h61]; cases (w.testBit 15) <;> cases (w.testBit 14) <;> rfl
    · have h23 := hbit_rhs 2 (by omega)
      have hv2 := valid_ctrl_bit7_bit6 (byteLane w 2) (hvalid 2 (by omega))
      rw [hbyte_bit 2 7 (by omega), hbyte_bit 2 6 (by omega)] at hv2
      have h61 : (2305843009213693951 : Nat).testBit 23 = true := by decide
      rw [h23, ← hv2, hmask, h61]; cases (w.testBit 23) <;> cases (w.testBit 22) <;> rfl
    · have h31 := hbit_rhs 3 (by omega)
      have hv3 := valid_ctrl_bit7_bit6 (byteLane w 3) (hvalid 3 (by omega))
      rw [hbyte_bit 3 7 (by omega), hbyte_bit 3 6 (by omega)] at hv3
      have h61 : (2305843009213693951 : Nat).testBit 31 = true := by decide
      rw [h31, ← hv3, hmask, h61]; cases (w.testBit 31) <;> cases (w.testBit 30) <;> rfl
  · have hm0 : (2155905152 : Nat).testBit k = false := by
      cases hc : (2155905152 : Nat).testBit k
      · rfl
      · exfalso; exact hmask hc
    rw [hm0, Bool.and_false]
    symm
    by_cases hk32 : k < 32
    · have h7f : (2139062143 : Nat).testBit k = true := by
        have hfin : ∀ i : Fin 32, (2155905152 : Nat).testBit i.val = false → (2139062143 : Nat).testBit i.val = true := by decide
        exact hfin ⟨k, hk32⟩ hm0
      have hz := congrArg (fun n => n.testBit k) hm.2.2.1
      rw [Nat.testBit_and, h7f, Bool.and_true, Nat.zero_testBit] at hz
      exact hz
    · have hlt32 : (swiss_map_swiss_swar_empty4_typed (w : Int)).toNat < 2 ^ 32 := by
        have h0 := hm.1; have h1 := hm.2.1; omega
      exact Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hlt32 (Nat.pow_le_pow_right (by omega) (by omega)))

/-- Theorem 7 (Available-Slot Mask): on every valid control word, `swiss-swar-avail4(w)` marks
    exactly EMPTY (128) or DELETED (254) lanes at bit `8*j + 7`. -/
theorem swar_avail_valid_exact (w : Nat) (hv : IsValidCtrlWord4 w) :
    let m := swiss_map_swiss_swar_avail4_typed (w : Int)
    0 ≤ m ∧ m < 4294967296 ∧
    (∀ j : Nat, j < 4 →
      (((m.toNat >>> (8 * j + 7)) &&& 1 = 1) ↔ (byteLane w j = 128 ∨ byteLane w j = 254))) := by
  have hw := hv.1
  have hm : swiss_map_swiss_swar_avail4_typed (w : Int) = ((w &&& 2155905152 : Nat) : Int) := by
    unfold swiss_map_swiss_swar_avail4_typed
    have hc80 : (2155905152 : Int) = ((2155905152 : Nat) : Int) := rfl
    rw [hc80]
    exact fxAnd_nat (by omega) (by omega)
  have hlt : w &&& 2155905152 < 4294967296 := Nat.lt_of_le_of_lt Nat.and_le_left hw
  dsimp only
  rw [hm]
  refine ⟨by omega, by omega, ?_⟩
  intro j hj
  simp only [Int.toNat_natCast]
  have hbit : (((w &&& 2155905152) >>> (8 * j + 7)) &&& 1 = 1) ↔ (w &&& 2155905152).testBit (8 * j + 7) = true := by
    rw [Nat.testBit, Nat.one_and_eq_mod_two, Nat.and_one_is_mod]
    have hlt2 : ((w &&& 2155905152) >>> (8 * j + 7)) % 2 < 2 := Nat.mod_lt _ (by omega)
    cases hrem : ((w &&& 2155905152) >>> (8 * j + 7)) % 2 with
    | zero => decide
    | succ m =>
      have hm0 : m = 0 := by omega
      subst hm0; decide
  rw [hbit, Nat.testBit_and]
  have hhi : (2155905152 : Nat).testBit (8 * j + 7) = true := by
    match j with | 0 => decide | 1 => decide | 2 => decide | 3 => decide | j + 4 => omega
  rw [hhi, Bool.and_true]
  have hbl7 : (byteLane w j).testBit 7 = w.testBit (8 * j + 7) := by
    unfold byteLane; rw [Nat.testBit_and, Nat.testBit_shiftRight]
    have h255 : (255 : Nat).testBit 7 = true := by decide
    rw [h255, Bool.and_true]
  rw [← hbl7, valid_ctrl_bit7 (byteLane w j) (hv.2 j hj), decide_eq_true_eq]

/-! ## Section 4: 16-Lane Pack & Trailing-Zero Lane Bijection -/

/-- Packed bit position in `swiss-pack16` for 16-byte group slot `s in 0..15`. -/
def packBitPos (s : Nat) : Nat := 8 * (s % 4) + (s / 4)

/-- Theorem 9: `swiss-pack16` maps every 16-byte group slot `s in 0..15` to a distinct bit position
    `packBitPos s`, zeroes all non-slot bits (`(p.toNat &&& 252645135) = p.toNat`), and
    `swiss-lane16-of-tz (packBitPos s) = s` is its exact left inverse. -/
theorem pack16_lane16_exact (m0 m1 m2 m3 : Nat)
    (h0 : m0 < 4294967296) (h1 : m1 < 4294967296) (h2 : m2 < 4294967296) (h3 : m3 < 4294967296) :
    let p := swiss_map_swiss_pack16_typed (m0 : Int) (m1 : Int) (m2 : Int) (m3 : Int)
    0 ≤ p ∧ p < 268435456 ∧
    (p.toNat &&& 252645135) = p.toNat ∧
    (∀ s : Nat, s < 16 →
      swiss_map_swiss_lane16_of_tz_typed ((packBitPos s : Nat) : Int) = (s : Int) ∧
      p.toNat.testBit (packBitPos s) =
        (match s / 4 with
         | 0 => m0.testBit (8 * (s % 4) + 7)
         | 1 => m1.testBit (8 * (s % 4) + 7)
         | 2 => m2.testBit (8 * (s % 4) + 7)
         | _ => m3.testBit (8 * (s % 4) + 7))) := by
  have hsh0 : aFxShrInt (m0 : Int) 7 = ((m0 >>> 7 : Nat) : Int) := fxShr_nat (a := m0) (s := 7) (by omega) (by omega)
  have hsh1 : aFxShrInt (m1 : Int) 6 = ((m1 >>> 6 : Nat) : Int) := fxShr_nat (a := m1) (s := 6) (by omega) (by omega)
  have hsh2 : aFxShrInt (m2 : Int) 5 = ((m2 >>> 5 : Nat) : Int) := fxShr_nat (a := m2) (s := 5) (by omega) (by omega)
  have hsh3 : aFxShrInt (m3 : Int) 4 = ((m3 >>> 4 : Nat) : Int) := fxShr_nat (a := m3) (s := 4) (by omega) (by omega)
  have ha0 : aFxAndInt ((m0 >>> 7 : Nat) : Int) 16843009 = (((m0 >>> 7) &&& 16843009 : Nat) : Int) :=
    fxAnd_nat (a := m0 >>> 7) (b := 16843009) (by rw [Nat.shiftRight_eq_div_pow]; omega) (by omega)
  have ha1 : aFxAndInt ((m1 >>> 6 : Nat) : Int) 33686018 = (((m1 >>> 6) &&& 33686018 : Nat) : Int) :=
    fxAnd_nat (a := m1 >>> 6) (b := 33686018) (by rw [Nat.shiftRight_eq_div_pow]; omega) (by omega)
  have ha2 : aFxAndInt ((m2 >>> 5 : Nat) : Int) 67372036 = (((m2 >>> 5) &&& 67372036 : Nat) : Int) :=
    fxAnd_nat (a := m2 >>> 5) (b := 67372036) (by rw [Nat.shiftRight_eq_div_pow]; omega) (by omega)
  have ha3 : aFxAndInt ((m3 >>> 4 : Nat) : Int) 134744072 = (((m3 >>> 4) &&& 134744072 : Nat) : Int) :=
    fxAnd_nat (a := m3 >>> 4) (b := 134744072) (by rw [Nat.shiftRight_eq_div_pow]; omega) (by omega)
  have hb0 : (m0 >>> 7) &&& 16843009 < 268435456 := Nat.lt_of_le_of_lt Nat.and_le_right (by omega)
  have hb1 : (m1 >>> 6) &&& 33686018 < 268435456 := Nat.lt_of_le_of_lt Nat.and_le_right (by omega)
  have hb2 : (m2 >>> 5) &&& 67372036 < 268435456 := Nat.lt_of_le_of_lt Nat.and_le_right (by omega)
  have hb3 : (m3 >>> 4) &&& 134744072 < 268435456 := Nat.lt_of_le_of_lt Nat.and_le_right (by omega)
  have hp : swiss_map_swiss_pack16_typed (m0 : Int) (m1 : Int) (m2 : Int) (m3 : Int) =
      ((((((m0 >>> 7) &&& 16843009) ||| ((m1 >>> 6) &&& 33686018)) |||
        ((m2 >>> 5) &&& 67372036)) ||| ((m3 >>> 4) &&& 134744072) : Nat) : Int) := by
    unfold swiss_map_swiss_pack16_typed
    have hb01 : ((m0 >>> 7) &&& 16843009) ||| ((m1 >>> 6) &&& 33686018) < 268435456 :=
      Nat.or_lt_two_pow (n := 28) hb0 hb1
    have hb012 : (((m0 >>> 7) &&& 16843009) ||| ((m1 >>> 6) &&& 33686018)) ||| ((m2 >>> 5) &&& 67372036) < 268435456 :=
      Nat.or_lt_two_pow (n := 28) hb01 hb2
    rw [hsh0, hsh1, hsh2, hsh3, ha0, ha1, ha2, ha3,
        fxOr_nat (by omega) (by omega), fxOr_nat (by omega) (by omega), fxOr_nat (by omega) (by omega)]
  dsimp only
  rw [hp]
  have hb01 : ((m0 >>> 7) &&& 16843009) ||| ((m1 >>> 6) &&& 33686018) < 268435456 :=
    Nat.or_lt_two_pow (n := 28) hb0 hb1
  have hb012 : (((m0 >>> 7) &&& 16843009) ||| ((m1 >>> 6) &&& 33686018)) ||| ((m2 >>> 5) &&& 67372036) < 268435456 :=
    Nat.or_lt_two_pow (n := 28) hb01 hb2
  have hlt28 : (((((m0 >>> 7) &&& 16843009) ||| ((m1 >>> 6) &&& 33686018)) |||
                ((m2 >>> 5) &&& 67372036)) ||| ((m3 >>> 4) &&& 134744072)) < 268435456 :=
    Nat.or_lt_two_pow (n := 28) hb012 hb3
  refine ⟨by omega, by omega, ?_, ?_⟩
  · simp only [Int.toNat_natCast]
    apply Nat.eq_of_testBit_eq; intro k
    simp only [Nat.testBit_and, Nat.testBit_or]
    by_cases hk28 : k < 28
    · have hsub : ∀ i : Fin 28, (252645135 : Nat).testBit i.val = false →
          (16843009 : Nat).testBit i.val = false ∧
          (33686018 : Nat).testBit i.val = false ∧
          (67372036 : Nat).testBit i.val = false ∧
          (134744072 : Nat).testBit i.val = false := by decide
      cases hm : (252645135 : Nat).testBit k
      · have hs := hsub ⟨k, hk28⟩ hm
        rw [hs.1, hs.2.1, hs.2.2.1, hs.2.2.2]; simp
      · simp
    · have hlt : (252645135 : Nat) < 2 ^ k :=
        Nat.lt_of_lt_of_le (by decide : 252645135 < 2 ^ 28) (Nat.pow_le_pow_right (by omega) (by omega))
      have h0' : (16843009 : Nat).testBit k = false :=
        Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le (by decide : 16843009 < 2 ^ 28) (Nat.pow_le_pow_right (by omega) (by omega)))
      have h1' : (33686018 : Nat).testBit k = false :=
        Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le (by decide : 33686018 < 2 ^ 28) (Nat.pow_le_pow_right (by omega) (by omega)))
      have h2' : (67372036 : Nat).testBit k = false :=
        Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le (by decide : 67372036 < 2 ^ 28) (Nat.pow_le_pow_right (by omega) (by omega)))
      have h3' : (134744072 : Nat).testBit k = false :=
        Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le (by decide : 134744072 < 2 ^ 28) (Nat.pow_le_pow_right (by omega) (by omega)))
      rw [h0', h1', h2', h3']; simp
  · intro s hs
    constructor
    · unfold swiss_map_swiss_lane16_of_tz_typed packBitPos
      have hbp : 8 * (s % 4) + s / 4 < 32 := by omega
      have hmod4 : (8 * (s % 4) + s / 4) &&& 3 = s / 4 := by
        have h3 : (8 * (s % 4) + s / 4) &&& 3 = (8 * (s % 4) + s / 4) % 4 :=
          Nat.and_two_pow_sub_one_eq_mod (8 * (s % 4) + s / 4) 2
        rw [h3]; omega
      have hdiv8 : (8 * (s % 4) + s / 4) >>> 3 = s % 4 := by
        have h8 : 2 ^ 3 = 8 := by decide
        rw [Nat.shiftRight_eq_div_pow, h8]; omega
      have ha3' : aFxAndInt ((8 * (s % 4) + s / 4 : Nat) : Int) 3 = ((s / 4 : Nat) : Int) := by
        have h := fxAnd_nat (a := 8 * (s % 4) + s / 4) (b := 3) (by omega) (by omega)
        rw [hmod4] at h; exact h
      have hsh2' : aFxShlInt ((s / 4 : Nat) : Int) 2 = (((s / 4) * 4 : Nat) : Int) := by
        have h4 : 2 ^ 2 = 4 := by decide
        have h := fxShl_nat (a := s / 4) (s := 2) (by omega) (by omega) (by rw [Nat.shiftLeft_eq, h4]; omega)
        rw [Nat.shiftLeft_eq, h4] at h; exact h
      have hsr3' : aFxShrInt ((8 * (s % 4) + s / 4 : Nat) : Int) 3 = ((s % 4 : Nat) : Int) := by
        have h := fxShr_nat (a := 8 * (s % 4) + s / 4) (s := 3) (by omega) (by omega)
        rw [hdiv8] at h; exact h
      rw [ha3', hsh2', hsr3', fxAdd_nat (by omega)]
      apply congrArg (fun n : Nat => (n : Int))
      omega
    · simp only [Int.toNat_natCast, Nat.testBit_or, Nat.testBit_and, Nat.testBit_shiftRight]
      have hfin : ∀ i : Fin 16,
          ((16843009 : Nat).testBit (packBitPos i.val) = decide (i.val / 4 = 0)) ∧
          ((33686018 : Nat).testBit (packBitPos i.val) = decide (i.val / 4 = 1)) ∧
          ((67372036 : Nat).testBit (packBitPos i.val) = decide (i.val / 4 = 2)) ∧
          ((134744072 : Nat).testBit (packBitPos i.val) = decide (i.val / 4 = 3)) := by decide
      have hc := hfin ⟨s, hs⟩
      rw [hc.1, hc.2.1, hc.2.2.1, hc.2.2.2]
      have hs4 : s / 4 = 0 ∨ s / 4 = 1 ∨ s / 4 = 2 ∨ s / 4 = 3 := by omega
      unfold packBitPos
      rcases hs4 with hq | hq | hq | hq
      · rw [hq]
        have h0 : decide (0 = 0) = true := by decide
        have h1 : decide (0 = 1) = false := by decide
        have h2 : decide (0 = 2) = false := by decide
        have h3 : decide (0 = 3) = false := by decide
        rw [h0, h1, h2, h3]; simp only [Bool.and_true, Bool.and_false, Bool.or_false, Bool.false_or]
        apply congrArg m0.testBit; omega
      · rw [hq]
        have h0 : decide (1 = 0) = false := by decide
        have h1 : decide (1 = 1) = true := by decide
        have h2 : decide (1 = 2) = false := by decide
        have h3 : decide (1 = 3) = false := by decide
        rw [h0, h1, h2, h3]; simp only [Bool.and_true, Bool.and_false, Bool.or_false, Bool.false_or]
        apply congrArg m1.testBit; omega
      · rw [hq]
        have h0 : decide (2 = 0) = false := by decide
        have h1 : decide (2 = 1) = false := by decide
        have h2 : decide (2 = 2) = true := by decide
        have h3 : decide (2 = 3) = false := by decide
        rw [h0, h1, h2, h3]; simp only [Bool.and_true, Bool.and_false, Bool.or_false, Bool.false_or]
        apply congrArg m2.testBit; omega
      · rw [hq]
        have h0 : decide (3 = 0) = false := by decide
        have h1 : decide (3 = 1) = false := by decide
        have h2 : decide (3 = 2) = false := by decide
        have h3 : decide (3 = 3) = true := by decide
        rw [h0, h1, h2, h3]; simp only [Bool.and_true, Bool.and_false, Bool.or_false, Bool.false_or]
        apply congrArg m3.testBit; omega

/-- Theorem 10 (Production 1-XOR 16-Byte Match Mask): the exact production `sw-pack-cm16` formula
    over four `sw-nm4` non-match words equals `swiss-pack16` over four exact `swar-match4` words,
    keeps all non-slot bits 0 (`(cm.toNat &&& 252645135) = cm.toNat`), and sets bit `packBitPos s`
    iff control byte `s` of the 16-byte group equals `tag`. -/
theorem pack_cm16_exact (w0 w1 w2 w3 tag : Nat)
    (h0 : w0 < 4294967296) (h1 : w1 < 4294967296) (h2 : w2 < 4294967296) (h3 : w3 < 4294967296)
    (ht : tag < 256) :
    let pat := ((tag * 16843009 : Nat) : Int)
    let cm := swiss_map_swiss_pack_cm16_typed
      (swiss_map_swiss_swar_nm4_typed (w0 : Int) pat)
      (swiss_map_swiss_swar_nm4_typed (w1 : Int) pat)
      (swiss_map_swiss_swar_nm4_typed (w2 : Int) pat)
      (swiss_map_swiss_swar_nm4_typed (w3 : Int) pat)
    let p := swiss_map_swiss_pack16_typed
      (swiss_map_swiss_swar_match4_typed (w0 : Int) (tag : Int))
      (swiss_map_swiss_swar_match4_typed (w1 : Int) (tag : Int))
      (swiss_map_swiss_swar_match4_typed (w2 : Int) (tag : Int))
      (swiss_map_swiss_swar_match4_typed (w3 : Int) (tag : Int))
    cm = p ∧
    0 ≤ cm ∧ cm < 268435456 ∧
    (cm.toNat &&& 252645135) = cm.toNat ∧
    (∀ s : Nat, s < 16 →
      (cm.toNat.testBit (packBitPos s) = true ↔
        (match s / 4 with
         | 0 => byteLane w0 (s % 4)
         | 1 => byteLane w1 (s % 4)
         | 2 => byteLane w2 (s % 4)
         | _ => byteLane w3 (s % 4)) = tag)) := by
  have swar_nm4_lt_u32 : ∀ (w t : Nat), w < 4294967296 → t < 256 →
      let pat := t * 16843009
      let nm := swiss_map_swiss_swar_nm4_typed (w : Int) (pat : Int)
      0 ≤ nm ∧ nm < 4294967296 ∧
      (∀ j : Nat, j < 4 →
        nm.toNat.testBit (8 * j + 7) = !(swiss_map_swiss_swar_match4_typed (w : Int) (t : Int)).toNat.testBit (8 * j + 7)) := by
    intro w t hw ht
    have hpat_lt : t * 16843009 < 4294967296 := by omega
    have hpat_fx : aFxMulInt (aFxAndInt (t : Int) 255) 16843009 = ((t * 16843009 : Nat) : Int) := by
      have ht255 : t &&& 255 = t := by
        rw [Nat.and_two_pow_sub_one_eq_mod (n := 8)]; exact Nat.mod_eq_of_lt ht
      have h1 : aFxAndInt (t : Int) 255 = (t : Int) := by
        have h := fxAnd_nat (a := t) (b := 255) (by omega) (by omega)
        rw [ht255] at h; exact h
      rw [h1]
      exact fxMul_nat (a := t) (b := 16843009) (by omega) (by omega) (by omega)
    have hnm_nat : ∃ u : Nat, u < 4294967296 ∧ swiss_map_swiss_swar_nm4_typed (w : Int) ((t * 16843009 : Nat) : Int) = (u : Int) := by
      unfold swiss_map_swiss_swar_nm4_typed; dsimp only
      rw [fxXor_nat hw hpat_lt]
      have hx_lt : w ^^^ (t * 16843009) < 4294967296 := Nat.xor_lt_two_pow (n := 32) hw hpat_lt
      have hc7f : (2139062143 : Int) = ((2139062143 : Nat) : Int) := rfl
      rw [hc7f, fxAnd_nat (a := w ^^^ (t * 16843009)) (b := 2139062143) (by omega) (by omega)]
      have ha_le : (w ^^^ (t * 16843009)) &&& 2139062143 ≤ 2139062143 := Nat.and_le_right
      rw [fxAdd_nat (a := (w ^^^ (t * 16843009)) &&& 2139062143) (b := 2139062143) (by omega)]
      have hs_lt : ((w ^^^ (t * 16843009)) &&& 2139062143) + 2139062143 < 4294967296 := by omega
      rw [fxOr_nat hs_lt hx_lt]
      exact ⟨_, Nat.or_lt_two_pow (n := 32) hs_lt hx_lt, rfl⟩
    rcases hnm_nat with ⟨u, hu_lt, hu_eq⟩
    dsimp only
    rw [hu_eq]
    refine ⟨by omega, by omega, ?_⟩
    intro j hj
    simp only [Int.toNat_natCast]
    have hm_eq : swiss_map_swiss_swar_match4_typed (w : Int) (t : Int) = (((u &&& 2155905152) ^^^ 2155905152 : Nat) : Int) := by
      unfold swiss_map_swiss_swar_match4_typed; dsimp only
      rw [hpat_fx, hu_eq]
      have hc80 : (2155905152 : Int) = ((2155905152 : Nat) : Int) := rfl
      rw [hc80, fxAnd_nat (by omega) (by omega)]
      exact fxXor_nat (Nat.lt_of_le_of_lt Nat.and_le_left hu_lt) (by omega)
    rw [hm_eq, Int.toNat_natCast, Nat.testBit_xor, Nat.testBit_and]
    have h80 : (2155905152 : Nat).testBit (8 * j + 7) = true := by
      match j with | 0 => decide | 1 => decide | 2 => decide | 3 => decide | j + 4 => omega
    rw [h80, Bool.and_true]
    cases (u.testBit (8 * j + 7)) <;> rfl
  have hn0 := swar_nm4_lt_u32 w0 tag h0 ht
  have hn1 := swar_nm4_lt_u32 w1 tag h1 ht
  have hn2 := swar_nm4_lt_u32 w2 tag h2 ht
  have hn3 := swar_nm4_lt_u32 w3 tag h3 ht
  have hm0 := swar_match_exact w0 tag h0 ht
  have hm1 := swar_match_exact w1 tag h1 ht
  have hm2 := swar_match_exact w2 tag h2 ht
  have hm3 := swar_match_exact w3 tag h3 ht
  dsimp only at hn0 hn1 hn2 hn3 hm0 hm1 hm2 hm3 ⊢
  let n0 := (swiss_map_swiss_swar_nm4_typed (w0 : Int) ((tag * 16843009 : Nat) : Int)).toNat
  let n1 := (swiss_map_swiss_swar_nm4_typed (w1 : Int) ((tag * 16843009 : Nat) : Int)).toNat
  let n2 := (swiss_map_swiss_swar_nm4_typed (w2 : Int) ((tag * 16843009 : Nat) : Int)).toNat
  let n3 := (swiss_map_swiss_swar_nm4_typed (w3 : Int) ((tag * 16843009 : Nat) : Int)).toNat
  let m0 := (swiss_map_swiss_swar_match4_typed (w0 : Int) (tag : Int)).toNat
  let m1 := (swiss_map_swiss_swar_match4_typed (w1 : Int) (tag : Int)).toNat
  let m2 := (swiss_map_swiss_swar_match4_typed (w2 : Int) (tag : Int)).toNat
  let m3 := (swiss_map_swiss_swar_match4_typed (w3 : Int) (tag : Int)).toNat
  have hen0 : swiss_map_swiss_swar_nm4_typed (w0 : Int) ((tag * 16843009 : Nat) : Int) = (n0 : Int) := by dsimp only [n0]; omega
  have hen1 : swiss_map_swiss_swar_nm4_typed (w1 : Int) ((tag * 16843009 : Nat) : Int) = (n1 : Int) := by dsimp only [n1]; omega
  have hen2 : swiss_map_swiss_swar_nm4_typed (w2 : Int) ((tag * 16843009 : Nat) : Int) = (n2 : Int) := by dsimp only [n2]; omega
  have hen3 : swiss_map_swiss_swar_nm4_typed (w3 : Int) ((tag * 16843009 : Nat) : Int) = (n3 : Int) := by dsimp only [n3]; omega
  have hem0 : swiss_map_swiss_swar_match4_typed (w0 : Int) (tag : Int) = (m0 : Int) := by dsimp only [m0]; omega
  have hem1 : swiss_map_swiss_swar_match4_typed (w1 : Int) (tag : Int) = (m1 : Int) := by dsimp only [m1]; omega
  have hem2 : swiss_map_swiss_swar_match4_typed (w2 : Int) (tag : Int) = (m2 : Int) := by dsimp only [m2]; omega
  have hem3 : swiss_map_swiss_swar_match4_typed (w3 : Int) (tag : Int) = (m3 : Int) := by dsimp only [m3]; omega
  have hp_nm := pack16_lane16_exact n0 n1 n2 n3 (by dsimp only [n0]; omega) (by dsimp only [n1]; omega)
    (by dsimp only [n2]; omega) (by dsimp only [n3]; omega)
  have hp_m := pack16_lane16_exact m0 m1 m2 m3 (by dsimp only [m0]; omega) (by dsimp only [m1]; omega)
    (by dsimp only [m2]; omega) (by dsimp only [m3]; omega)
  dsimp only at hp_nm hp_m
  have hcm_eq : swiss_map_swiss_pack_cm16_typed (n0 : Int) (n1 : Int) (n2 : Int) (n3 : Int) =
      (((swiss_map_swiss_pack16_typed (n0 : Int) (n1 : Int) (n2 : Int) (n3 : Int)).toNat ^^^ 252645135 : Nat) : Int) := by
    have hdef : swiss_map_swiss_pack_cm16_typed (n0 : Int) (n1 : Int) (n2 : Int) (n3 : Int) =
        aFxXorInt (swiss_map_swiss_pack16_typed (n0 : Int) (n1 : Int) (n2 : Int) (n3 : Int)) 252645135 := rfl
    rw [hdef]
    have hpn : swiss_map_swiss_pack16_typed (n0 : Int) (n1 : Int) (n2 : Int) (n3 : Int) =
        ((swiss_map_swiss_pack16_typed (n0 : Int) (n1 : Int) (n2 : Int) (n3 : Int)).toNat : Int) := by omega
    rw [hpn]
    have hc : (252645135 : Int) = ((252645135 : Nat) : Int) := rfl
    rw [hc]
    exact fxXor_nat (by omega) (by omega)
  have heq_cm_p : swiss_map_swiss_pack_cm16_typed (n0 : Int) (n1 : Int) (n2 : Int) (n3 : Int) =
      swiss_map_swiss_pack16_typed (m0 : Int) (m1 : Int) (m2 : Int) (m3 : Int) := by
    rw [hcm_eq]
    have hpm_cast : swiss_map_swiss_pack16_typed (m0 : Int) (m1 : Int) (m2 : Int) (m3 : Int) =
        ((swiss_map_swiss_pack16_typed (m0 : Int) (m1 : Int) (m2 : Int) (m3 : Int)).toNat : Int) := by omega
    rw [hpm_cast]
    apply congrArg (fun n : Nat => (n : Int))
    apply Nat.eq_of_testBit_eq; intro k
    rw [Nat.testBit_xor]
    by_cases hslot : (252645135 : Nat).testBit k = true
    · have hk28 : k < 28 := by
        by_cases h28 : k < 28
        · exact h28
        · exfalso
          have hf : (252645135 : Nat).testBit k = false :=
            Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le (by decide : 252645135 < 2 ^ 28) (Nat.pow_le_pow_right (by omega) (by omega)))
          rw [hf] at hslot; cases hslot
      have hfind : ∃ s : Fin 16, packBitPos s.val = k := by
        have hfin : ∀ i : Fin 28, (252645135 : Nat).testBit i.val = true →
            packBitPos ((i.val % 4) * 4 + i.val / 8) = i.val ∧ (i.val % 4) * 4 + i.val / 8 < 16 := by decide
        have hf := hfin ⟨k, hk28⟩ hslot
        exact ⟨⟨(k % 4) * 4 + k / 8, hf.2⟩, hf.1⟩
      rcases hfind with ⟨⟨s, hs⟩, rfl⟩
      rw [hslot, (hp_nm.2.2.2 s hs).2, (hp_m.2.2.2 s hs).2]
      have hs4 : s / 4 = 0 ∨ s / 4 = 1 ∨ s / 4 = 2 ∨ s / 4 = 3 := by omega
      have hsm4 : s % 4 < 4 := Nat.mod_lt s (by omega)
      rcases hs4 with hq | hq | hq | hq <;> rw [hq]
      · rw [hn0.2.2 (s % 4) hsm4]; cases (m0.testBit (8 * (s % 4) + 7)) <;> rfl
      · rw [hn1.2.2 (s % 4) hsm4]; cases (m1.testBit (8 * (s % 4) + 7)) <;> rfl
      · rw [hn2.2.2 (s % 4) hsm4]; cases (m2.testBit (8 * (s % 4) + 7)) <;> rfl
      · rw [hn3.2.2 (s % 4) hsm4]; cases (m3.testBit (8 * (s % 4) + 7)) <;> rfl
    · have hsf : (252645135 : Nat).testBit k = false := by
        cases hc : (252645135 : Nat).testBit k
        · rfl
        · exfalso; exact hslot hc
      have hz1 : (swiss_map_swiss_pack16_typed (n0 : Int) (n1 : Int) (n2 : Int) (n3 : Int)).toNat.testBit k = false := by
        have h := congrArg (fun x => x.testBit k) hp_nm.2.2.1
        rw [Nat.testBit_and, hsf, Bool.and_false] at h; exact h.symm
      have hz2 : (swiss_map_swiss_pack16_typed (m0 : Int) (m1 : Int) (m2 : Int) (m3 : Int)).toNat.testBit k = false := by
        have h := congrArg (fun x => x.testBit k) hp_m.2.2.1
        rw [Nat.testBit_and, hsf, Bool.and_false] at h; exact h.symm
      rw [hz1, hz2, hsf]; rfl
  rw [hen0, hen1, hen2, hen3, hem0, hem1, hem2, hem3, heq_cm_p]
  refine ⟨rfl, hp_m.1, hp_m.2.1, hp_m.2.2.1, ?_⟩
  intro s hs
  rw [(hp_m.2.2.2 s hs).2]
  have hbit_iff : ∀ (v : Nat) (k : Nat), v.testBit k = true ↔ ((v >>> k) &&& 1 = 1) := by
    intro v k
    rw [Nat.testBit, Nat.one_and_eq_mod_two, Nat.and_one_is_mod]
    have hlt2 : (v >>> k) % 2 < 2 := Nat.mod_lt _ (by omega)
    cases hrem : (v >>> k) % 2 with
    | zero => decide
    | succ r =>
      have hr0 : r = 0 := by omega
      subst hr0; decide
  have hs4 : s / 4 = 0 ∨ s / 4 = 1 ∨ s / 4 = 2 ∨ s / 4 = 3 := by omega
  have hsm4 : s % 4 < 4 := Nat.mod_lt s (by omega)
  rcases hs4 with hq | hq | hq | hq
  · rw [hq]; simp only; rw [hbit_iff]; exact hm0.2.2.2 (s % 4) hsm4
  · rw [hq]; simp only; rw [hbit_iff]; exact hm1.2.2.2 (s % 4) hsm4
  · rw [hq]; simp only; rw [hbit_iff]; exact hm2.2.2.2 (s % 4) hsm4
  · rw [hq]; simp only; rw [hbit_iff]; exact hm3.2.2.2 (s % 4) hsm4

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

/-- Theorem 9: Iterating the extracted `swiss-next-group` matches `(g0 + k*(k+1)/2) mod 2^m`. -/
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

/-- Theorem 10 (Triangular Probing Bijection): for every power-of-two `G = 2^m` and every
    initial group `g0`, `k -> (g0 + k*(k+1)/2) mod G` is a bijection on `Fin G` (both injective
    and surjective), guaranteeing every group is visited once before cycling. -/
theorem triangular_probe_bijection (m g0 : Nat) :
    let f : Fin (2 ^ m) → Fin (2 ^ m) :=
      fun k => ⟨(g0 + tri k.val) % 2 ^ m, Nat.mod_lt _ (Nat.two_pow_pos m)⟩
    Function.Injective f ∧ Function.Surjective f := by
  have hinj := tri_mod_pow2_inj m g0
  exact ⟨hinj, fin_surj_of_inj (2 ^ m) _ hinj⟩

/-! ## Section 6: Load Factor, Capacity Doubling, Rehash & Mirror Bounds -/

/-- Theorem 11 (Search Termination Guarantee): `0 < swiss-max-load(cap) <= cap - 2 < cap` for all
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

/-- Theorem 14 (`swiss-pow2-cap` Soundness & Fail-Closed Ceiling): for every 61-bit signed fixnum `need`,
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

/-- Theorem 15 (`swiss-rehash-cap` Soundness incl. `m = 23` MAX-CAP Compaction):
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

/-- Theorem 16 (Mirror-Free Control Group Bounds): for every power-of-two capacity `cap = 2^m`
    (`4 <= m <= 23`) and aligned group index `0 <= g < cap / 16`, `base = swiss-group-base(g)` equals
    `g * 16`, is 16-byte aligned, and keeps the entire 16-byte control group `[base .. base + 15]`
    strictly inside `[0, cap)` (no 16-byte mirror needed). -/
theorem ctrl_group_in_bounds (m : Nat) (hm4 : 4 ≤ m) (hm23 : m ≤ 23) (g : Int)
    (hg0 : 0 ≤ g) (hg1 : g < ((2 ^ (m - 4) : Nat) : Int)) :
    let cap := ((2 ^ m : Nat) : Int)
    let base := swiss_map_swiss_group_base_typed g
    cap ≤ swiss_map_max_cap_typed ∧
    0 ≤ base ∧
    base = g * 16 ∧
    base % 16 = 0 ∧
    base + 15 < cap := by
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
  have hmc : swiss_map_max_cap_typed = 8388608 := rfl
  dsimp only
  rw [hshl, hmc]
  refine ⟨by omega, by omega, by omega, by omega, by omega⟩

/-! ## Section 7: Lossless 61-Bit Fixnum 2x32-Bit Little-Endian Round-Trip -/

/-- Theorem 15 (Lossless i64 Encoding): `(lo32, hi32)` reconstructs every 61-bit signed Alien `i64`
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
#print axioms h2_disjoint_from_sentinels
#print axioms ctrl_states_disjoint_partition
#print axioms h1_in_group_bounds
#print axioms swar_match_exact
#print axioms swar_empty_exact
#print axioms swar_empty_valid_exact
#print axioms swar_avail_valid_exact
#print axioms pack16_lane16_exact
#print axioms pack_cm16_exact
#print axioms triangular_probe_step_closed_form
#print axioms triangular_probe_bijection
#print axioms load_factor_leaves_empty
#print axioms pow2_cap_valid
#print axioms rehash_cap_leaves_growth
#print axioms ctrl_group_in_bounds
#print axioms i64_u32_roundtrip

end SwissMapProof
