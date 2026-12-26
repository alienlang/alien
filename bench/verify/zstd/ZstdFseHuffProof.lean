-- @alien-proof: design-model-only
-- Only some theorems in this file detect regressions in shipped .aln code.
-- Mixed file, so it takes the weaker class. Theorems that name ZstdFseExtracted definitions can catch a change there.
-- Others, such as canonical_ranks_disjoint and quad4_u32_pair_exact, are about formulas written by hand in this file.
/-
  ZstdFseHuffProof: Mechanically checked Lean 4.36.0 (Init-only) proofs for RFC 8878 Zstandard
  FSE table encoding/decoding (Section 4.1 & 3.1.1.3.2) and Canonical Huffman tables + 2-symbol
  packed lookup decoding (Section 4.2), bridged directly to the `alien-lean` extraction
  `ZstdFseExtracted` of production `lib/zstd_fse.aln`.

  Scope:
  1. Extracted source bridges for EVERY `[AValModel]`:
     - `fse-symbol`, `fse-width`, `fse-base` exact bitfield decoding & round-trip.
     - `valid-fse-kind?` RFC 8878 symbol-count ceilings (LL <= 36, OF <= 32, ML <= 53, plain <= 256).
     - `literal-code` (all 36 codes, RFC 8878 Table 6) & `match-code` (all 53 codes, RFC 8878 Table 7):
       exact base + extra-bits recurrence, strict monotonicity, and contiguous partition of
       `[0, 131071]` and `[3, 131074]`.
     - `pack-len-entry`, `pack-off-entry`, and `decorate-entry`: non-overlapping 60-bit hot-path
       bit-packing, zero 61-bit fixnum wrap/overflow, exact field recovery matching `seq-u8-leaf`,
       and fail-closed rejection (`0`) on out-of-range symbols.
     - `step-to` & RFC 8878 FSE spread step `step = (2^lg >>> 1) + (2^lg >>> 3) + 3`: oddness and
       coprimality with `2^lg` for EVERY `lg >= 4` (explaining RFC 8878's `accuracyLog >= 5`
       minimum: `lg = 1, 3` are even!), full-period permutation, and bounded landing in `[0, top]`.
  2. FSE transition-table memory safety:
     - Every valid state transition `(nbBits, base)` keeps `base + bits < 2^lg` for every read bit
       pattern `bits < 2^nbBits` (table indexing can never go out of bounds).
  3. Canonical Huffman table & 2-symbol `tab2` equivalence:
     - RFC 8878 Section 4.2.1 last-weight inference satisfies Kraft's equality `sum = 2^depth`.
     - Canonical counting-sort placement (`rank-starts` / `fill-canonical`) assigns disjoint
       contiguous intervals of width `2^(depth - width)` partitioning `[0, 2^depth)` (prefix-free,
       complete, valid entries).
     - `build-tab2` 2-symbol split 11-bit lookup tables (`tab2` packed `u16` pairs + `meta2` byte
       metadata) are exact with respect to 1- or 2-step single-symbol decoding across all 3 arms
       (including width-11 single-symbol entries), have zero field overlap, and emit 5 sequential
       little-endian 16-bit writes (`quad4-x2` / `u8-x2-one-loop`) byte-for-byte identically to
       sequential decoding (with `c <= ap57` matching the active loop-guard refill iterations before
       signed handoff rebiasing by `+57`).
-/

import AlienPrelude
import AlienTypedPrelude
import ZstdFseExtracted

namespace ZstdFseHuffProof

open AlienPrelude
open ZstdFseExtracted

set_option linter.unusedSectionVars false

variable [AValModel]

/-! ## Section 1: Fixnum Arithmetic & Bitwise Primitives over `AlienPrelude` -/

theorem aFxWrap_eq_self (x : Int) (hlo : -(2 ^ 60 : Int) ≤ x) (hhi : x < 2 ^ 60) :
    aFxWrap x = x := by
  show (if x % 2305843009213693952 ≥ 1152921504606846976 then
          x % 2305843009213693952 - 2305843009213693952
        else x % 2305843009213693952) = x
  split <;> omega

theorem aFxWrap_bounds (x : Int) : -(2 ^ 60 : Int) ≤ aFxWrap x ∧ aFxWrap x < 2 ^ 60 := by
  show -(2 ^ 60 : Int) ≤ (if x % 2305843009213693952 ≥ 1152921504606846976 then
          x % 2305843009213693952 - 2305843009213693952
        else x % 2305843009213693952) ∧
       (if x % 2305843009213693952 ≥ 1152921504606846976 then
          x % 2305843009213693952 - 2305843009213693952
        else x % 2305843009213693952) < 2 ^ 60
  split <;> omega

theorem aIsFix_of_bounds (x : Int) (hlo : -(2 ^ 60 : Int) ≤ x) (hhi : x < 2 ^ 60) :
    aIsFix x = true := by
  simp only [aIsFix, aFxHalf, decide_eq_true_eq]
  omega

theorem aIsFix_aFxWrap (x : Int) : aIsFix (aFxWrap x) = true :=
  aIsFix_of_bounds _ (aFxWrap_bounds x).1 (aFxWrap_bounds x).2

theorem aIn61_of_bounds (x : Int) (hlo : -(2 ^ 60 : Int) ≤ x) (hhi : x < 2 ^ 60) :
    aIn61 (AVal.int x) = true := by
  simp only [aIn61, decide_eq_true_eq]
  omega

theorem aRet61_of_bounds (x : Int) (hlo : -(2 ^ 60 : Int) ≤ x) (hhi : x < 2 ^ 60) :
    aRet61 (AVal.int x) = AVal.int x := by
  simp only [aRet61, aIn61_of_bounds x hlo hhi, ↓reduceIte]

theorem aFxAndInt_nat (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) :
    aFxAndInt (a : Int) (b : Int) = ((a &&& b : Nat) : Int) := by
  have haM : (a : Int) % 2305843009213693952 = (a : Int) := Int.emod_eq_of_lt (by omega) (by omega)
  have hbM : (b : Int) % 2305843009213693952 = (b : Int) := Int.emod_eq_of_lt (by omega) (by omega)
  have hle : (a &&& b) ≤ a := Nat.and_le_left
  change aFxWrap (Int.ofNat (((a : Int) % 2305843009213693952).toNat &&&
                              ((b : Int) % 2305843009213693952).toNat)) = ((a &&& b : Nat) : Int)
  rw [haM, hbM, Int.toNat_natCast, Int.toNat_natCast]
  exact aFxWrap_eq_self ((a &&& b : Nat) : Int) (by omega) (by omega)

theorem aFxOrInt_nat (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) :
    aFxOrInt (a : Int) (b : Int) = ((a ||| b : Nat) : Int) := by
  have haM : (a : Int) % 2305843009213693952 = (a : Int) := Int.emod_eq_of_lt (by omega) (by omega)
  have hbM : (b : Int) % 2305843009213693952 = (b : Int) := Int.emod_eq_of_lt (by omega) (by omega)
  have hor : (a ||| b) < 2 ^ 60 := Nat.or_lt_two_pow ha hb
  change aFxWrap (Int.ofNat (((a : Int) % 2305843009213693952).toNat |||
                              ((b : Int) % 2305843009213693952).toNat)) = ((a ||| b : Nat) : Int)
  rw [haM, hbM, Int.toNat_natCast, Int.toNat_natCast]
  exact aFxWrap_eq_self ((a ||| b : Nat) : Int) (by omega) (by omega)

theorem aFxShlInt_nat (a k : Nat) (ha : a < 2 ^ 60) (hk : k < 64) (hres : a * 2 ^ k < 2 ^ 60) :
    aFxShlInt (a : Int) (k : Int) = ((a <<< k : Nat) : Int) := by
  have haM : (a : Int) % 2305843009213693952 = (a : Int) := Int.emod_eq_of_lt (by omega) (by omega)
  have hkW : aFxWrap (k : Int) = (k : Int) := aFxWrap_eq_self (k : Int) (by omega) (by omega)
  have hkM : (k : Int) % 64 = (k : Int) := Int.emod_eq_of_lt (by omega) (by omega)
  have hsh : a <<< k = a * 2 ^ k := Nat.shiftLeft_eq a k
  change aFxWrap (Int.ofNat (((a : Int) % 2305843009213693952).toNat <<<
                              ((aFxWrap (k : Int) % 64).toNat))) = ((a <<< k : Nat) : Int)
  rw [hkW, hkM, haM, Int.toNat_natCast, Int.toNat_natCast]
  exact aFxWrap_eq_self ((a <<< k : Nat) : Int) (by omega) (by omega)

theorem aFxShrInt_nat (a k : Nat) (ha : a < 2 ^ 60) (hk : k < 64) :
    aFxShrInt (a : Int) (k : Int) = ((a >>> k : Nat) : Int) := by
  have haW : aFxWrap (a : Int) = (a : Int) := aFxWrap_eq_self (a : Int) (by omega) (by omega)
  have hkW : aFxWrap (k : Int) = (k : Int) := aFxWrap_eq_self (k : Int) (by omega) (by omega)
  have hkM : (k : Int) % 64 = (k : Int) := Int.emod_eq_of_lt (by omega) (by omega)
  have hpow : ((2 : Int) ^ k) = ((2 ^ k : Nat) : Int) := (Int.natCast_pow 2 k).symm
  have hpos : (0 : Int) ≤ ((2 ^ k : Nat) : Int) := Int.natCast_nonneg (2 ^ k)
  have hdiv : Int.fdiv (a : Int) ((2 : Int) ^ k) = ((a / 2 ^ k : Nat) : Int) := by
    rw [hpow, Int.fdiv_eq_ediv_of_nonneg _ hpos]; rfl
  have hle : a / 2 ^ k ≤ a := Nat.div_le_self a (2 ^ k)
  have hle' : ((a / 2 ^ k : Nat) : Int) < 2 ^ 60 := by omega
  have hshr : a >>> k = a / 2 ^ k := Nat.shiftRight_eq_div_pow a k
  change aFxWrap (Int.fdiv (aFxWrap (a : Int)) ((2 : Int) ^ ((aFxWrap (k : Int) % 64).toNat))) =
         ((a >>> k : Nat) : Int)
  rw [hkW, hkM, haW, Int.toNat_natCast, hdiv, hshr]
  exact aFxWrap_eq_self ((a / 2 ^ k : Nat) : Int) (Int.natCast_nonneg _) hle'

theorem aFxSubInt_nat (a b : Nat) (ha : a < 2 ^ 60) (hb : b ≤ a) :
    aFxSubInt (a : Int) (b : Int) = ((a - b : Nat) : Int) := by
  unfold aFxSubInt
  rw [aFxWrap_eq_self (a : Int) (by omega) (by omega),
      aFxWrap_eq_self (b : Int) (by omega) (by omega)]
  have hsub : (a : Int) - (b : Int) = ((a - b : Nat) : Int) := by omega
  rw [hsub]
  exact aFxWrap_eq_self ((a - b : Nat) : Int) (by omega) (by omega)

/-- Bit-packing identity: when `lo < 2^k`, bitwise OR with `hi <<< k` equals exact addition
    `lo + hi * 2^k` (proven by induction on `k` over bit-by-bit extensionality). -/
private theorem pack_or_add (lo hi k : Nat) (hlo : lo < 2 ^ k) :
    (lo ||| (hi <<< k)) = lo + hi * 2 ^ k := by
  rw [Nat.shiftLeft_eq]
  induction k generalizing lo with
  | zero =>
    have : lo = 0 := by omega
    subst this; simp
  | succ k ih =>
    have hp : 2 ^ (k + 1) = 2 * 2 ^ k := by rw [Nat.pow_succ, Nat.mul_comm]
    have hdiv : lo / 2 < 2 ^ k := by rw [hp] at hlo; omega
    have hstep : (lo / 2) ||| (hi * 2 ^ k) = lo / 2 + hi * 2 ^ k := ih (lo / 2) hdiv
    have hmul : hi * 2 ^ (k + 1) = 2 * (hi * 2 ^ k) := by rw [hp, Nat.mul_left_comm]
    have hmod0 : (hi * 2 ^ (k + 1)) % 2 = 0 := by rw [hmul]; omega
    have hmod1 : (lo + hi * 2 ^ (k + 1)) % 2 = lo % 2 := by rw [hmul]; omega
    have hd1 : (hi * 2 ^ (k + 1)) / 2 = hi * 2 ^ k := by rw [hmul]; omega
    have hd2 : (lo + hi * 2 ^ (k + 1)) / 2 = lo / 2 + hi * 2 ^ k := by rw [hmul]; omega
    apply Nat.eq_of_testBit_eq
    intro i
    cases i with
    | zero =>
      rw [Nat.testBit_or, Nat.testBit_zero, Nat.testBit_zero, Nat.testBit_zero, hmod0, hmod1]
      simp
    | succ j =>
      rw [Nat.testBit_or, Nat.testBit_succ, Nat.testBit_succ, Nat.testBit_succ, hd1, hd2,
          ← Nat.testBit_or, hstep]

/-! ## Section 2: Extracted FSE Unpackers & RFC 8878 Symbol-Kind Limits -/

/-- Packed FSE raw entry `sym | (width << 8) | (base << 12)` unpacks identically via extracted
    `fse-symbol`, `fse-width`, and `fse-base`. -/
theorem fse_entry_roundtrip (sym width base : Nat)
    (hsym : sym < 256) (hwidth : width < 16) (hbase : base < 512) :
    let entry : Int := ((sym ||| (width <<< 8) ||| (base <<< 12) : Nat) : Int)
    zstd_fse_fse_symbol_typed entry = (sym : Int) ∧
    zstd_fse_fse_width_typed entry = (width : Int) ∧
    zstd_fse_fse_base_typed entry = (base : Int) := by
  intro entry
  have h1 : sym ||| (width <<< 8) = sym + width * 2 ^ 8 := pack_or_add sym width 8 hsym
  have h2 : (sym + width * 2 ^ 8) ||| (base <<< 12) = (sym + width * 2 ^ 8) + base * 2 ^ 12 :=
    pack_or_add _ base 12 (by omega)
  have hcomb : sym ||| (width <<< 8) ||| (base <<< 12) = sym + 256 * width + 4096 * base := by
    rw [h1, h2]; omega
  have hentry_lt : sym ||| (width <<< 8) ||| (base <<< 12) < 2 ^ 60 := by omega
  refine ⟨?_, ?_, ?_⟩
  · change aFxAndInt ((sym ||| (width <<< 8) ||| (base <<< 12) : Nat) : Int) ((255 : Nat) : Int) = (sym : Int)
    rw [aFxAndInt_nat _ 255 hentry_lt (by decide), hcomb]
    have : (sym + 256 * width + 4096 * base) &&& (2 ^ 8 - 1) = (sym + 256 * width + 4096 * base) % 2 ^ 8 :=
      Nat.and_two_pow_sub_one_eq_mod _ 8
    change (((sym + 256 * width + 4096 * base) &&& (2 ^ 8 - 1) : Nat) : Int) = (sym : Int)
    rw [this]; omega
  · change aFxAndInt (aFxShrInt ((sym ||| (width <<< 8) ||| (base <<< 12) : Nat) : Int) ((8 : Nat) : Int))
                     ((15 : Nat) : Int) = (width : Int)
    rw [aFxShrInt_nat _ 8 hentry_lt (by decide), hcomb]
    have hshr : (sym + 256 * width + 4096 * base) >>> 8 = width + 16 * base := by
      rw [Nat.shiftRight_eq_div_pow]; omega
    rw [hshr, aFxAndInt_nat _ 15 (by omega) (by decide)]
    have : (width + 16 * base) &&& (2 ^ 4 - 1) = (width + 16 * base) % 2 ^ 4 :=
      Nat.and_two_pow_sub_one_eq_mod _ 4
    change (((width + 16 * base) &&& (2 ^ 4 - 1) : Nat) : Int) = (width : Int)
    rw [this]; omega
  · change aFxShrInt ((sym ||| (width <<< 8) ||| (base <<< 12) : Nat) : Int) ((12 : Nat) : Int) = (base : Int)
    rw [aFxShrInt_nat _ 12 hentry_lt (by decide), hcomb, Nat.shiftRight_eq_div_pow]
    omega

/-- Guarded `AVal` bridge for `fse-symbol`, `fse-width`, and `fse-base` on every 61-bit fixnum. -/
theorem fse_unpack_aval_bridge (e : Int) (hlo : -(2 ^ 60 : Int) ≤ e) (hhi : e < 2 ^ 60) :
    zstd_fse_fse_symbol (AVal.int e) = AVal.int (zstd_fse_fse_symbol_typed e) ∧
    zstd_fse_fse_width (AVal.int e) = AVal.int (zstd_fse_fse_width_typed e) ∧
    zstd_fse_fse_base (AVal.int e) = AVal.int (zstd_fse_fse_base_typed e) := by
  have he  : aIsFix e = true := aIsFix_of_bounds e hlo hhi
  have heI : aIn61 (AVal.int e) = true := aIn61_of_bounds e hlo hhi
  have h1I : aIn61 (AVal.int (aFxAndInt e 255)) = true :=
    aIn61_of_bounds _ (aFxWrap_bounds _).1 (aFxWrap_bounds _).2
  have h2a : aIsFix (aFxShrInt e 8) = true := aIsFix_aFxWrap _
  have h2I : aIn61 (AVal.int (aFxAndInt (aFxShrInt e 8) 15)) = true :=
    aIn61_of_bounds _ (aFxWrap_bounds _).1 (aFxWrap_bounds _).2
  have h3I : aIn61 (AVal.int (aFxShrInt e 12)) = true :=
    aIn61_of_bounds _ (aFxWrap_bounds _).1 (aFxWrap_bounds _).2
  have hf8   : aIsFix 8   = true := aIsFix_of_bounds 8   (by omega) (by omega)
  have hf12  : aIsFix 12  = true := aIsFix_of_bounds 12  (by omega) (by omega)
  have hf15  : aIsFix 15  = true := aIsFix_of_bounds 15  (by omega) (by omega)
  have hf255 : aIsFix 255 = true := aIsFix_of_bounds 255 (by omega) (by omega)
  refine ⟨?_, ?_, ?_⟩
  · simp only [zstd_fse_fse_symbol, zstd_fse_fse_symbol_typed, aGuard, heI, aFxAnd, he, hf255,
               Bool.and_self, ↓reduceIte, aRet61, h1I]
  · simp only [zstd_fse_fse_width, zstd_fse_fse_width_typed, aGuard, heI, aFxShr, aFxAnd, he,
               hf8, hf15, h2a, Bool.and_self, ↓reduceIte, aRet61, h2I]
  · simp only [zstd_fse_fse_base, zstd_fse_fse_base_typed, aGuard, heI, aFxShr, he, hf12,
               Bool.and_self, ↓reduceIte, aRet61, h3I]

/-- Exact RFC 8878 symbol-count cap enforced by extracted `zstd_fse_valid_fse_kind_p_typed`. -/
theorem valid_fse_kind_iff (kind symbols : Int)
    (hk : -(2 ^ 60 : Int) ≤ kind ∧ kind < 2 ^ 60)
    (hs : -(2 ^ 60 : Int) ≤ symbols ∧ symbols < 2 ^ 60) :
    zstd_fse_valid_fse_kind_p_typed kind symbols = true ↔
      (kind = -1 ∧ 1 ≤ symbols ∧ symbols ≤ 256) ∨
      (kind = 0  ∧ 1 ≤ symbols ∧ symbols ≤ 36)  ∨
      (kind = 1  ∧ 1 ≤ symbols ∧ symbols ≤ 32)  ∨
      (kind = 2  ∧ 1 ≤ symbols ∧ symbols ≤ 53) := by
  unfold zstd_fse_valid_fse_kind_p_typed
  rw [aFxWrap_eq_self kind hk.1 hk.2, aFxWrap_eq_self symbols hs.1 hs.2,
      aFxWrap_eq_self (-1) (by omega) (by omega),
      aFxWrap_eq_self 0 (by omega) (by omega),
      aFxWrap_eq_self 1 (by omega) (by omega),
      aFxWrap_eq_self 2 (by omega) (by omega),
      aFxWrap_eq_self 32 (by omega) (by omega),
      aFxWrap_eq_self 36 (by omega) (by omega),
      aFxWrap_eq_self 53 (by omega) (by omega),
      aFxWrap_eq_self 256 (by omega) (by omega)]
  by_cases h1 : kind = -1
  · simp [h1]
  · by_cases h2 : kind = 0
    · simp [h2]
    · by_cases h3 : kind = 1
      · simp [h3]
      · by_cases h4 : kind = 2
        · simp [h4]
        · simp [h1, h2, h3, h4]

/-- Invalid FSE table kinds (outside `{-1, 0, 1, 2}`) or out-of-range symbol counts are always rejected. -/
theorem valid_fse_kind_rejects_oversized (kind symbols : Int)
    (hk : -(2 ^ 60 : Int) ≤ kind ∧ kind < 2 ^ 60)
    (hs : -(2 ^ 60 : Int) ≤ symbols ∧ symbols < 2 ^ 60)
    (hbad : symbols ≤ 0 ∨ symbols > 256 ∨ (kind = 0 ∧ symbols > 36) ∨
            (kind = 1 ∧ symbols > 32) ∨ (kind = 2 ∧ symbols > 53) ∨
            (kind ≠ -1 ∧ kind ≠ 0 ∧ kind ≠ 1 ∧ kind ≠ 2)) :
    zstd_fse_valid_fse_kind_p_typed kind symbols = false := by
  cases h : zstd_fse_valid_fse_kind_p_typed kind symbols
  · rfl
  · have hiff := (valid_fse_kind_iff kind symbols hk hs).mp h
    omega

/-! ## Section 3: RFC 8878 Table 6 (`literal-code`) & Table 7 (`match-code`) Soundness -/

/-- RFC 8878 Section 3.1.1.3.2.1.1 extra bits for literal length code `0 <= c < 36`. -/
def rfcLitExtra (c : Nat) : Nat :=
  if c < 16 then 0
  else match c - 16 with
    | 0 | 1 | 2 | 3 => 1
    | 4 | 5 => 2
    | 6 | 7 => 3
    | 8 => 4
    | 9 => 6
    | 10 => 7
    | 11 => 8
    | 12 => 9
    | 13 => 10
    | 14 => 11
    | 15 => 12
    | 16 => 13
    | 17 => 14
    | 18 => 15
    | 19 => 16
    | _ => 0

/-- RFC 8878 Section 3.1.1.3.2.1.1 baseline defined by the canonical cumulative recurrence
    `base(0) = 0`, `base(c+1) = base(c) + 2 ^ extra(c)`. -/
def rfcLitBase : Nat → Nat
  | 0 => 0
  | c + 1 => rfcLitBase c + 2 ^ rfcLitExtra c

/-- RFC 8878 Section 3.1.1.3.2.1.2 extra bits for match length code `0 <= c < 53`. -/
def rfcMatchExtra (c : Nat) : Nat :=
  if c < 32 then 0
  else match c - 32 with
    | 0 | 1 | 2 | 3 => 1
    | 4 | 5 => 2
    | 6 | 7 => 3
    | 8 | 9 => 4
    | 10 => 5
    | 11 => 7
    | 12 => 8
    | 13 => 9
    | 14 => 10
    | 15 => 11
    | 16 => 12
    | 17 => 13
    | 18 => 14
    | 19 => 15
    | 20 => 16
    | _ => 0

/-- RFC 8878 Section 3.1.1.3.2.1.2 baseline defined by the canonical cumulative recurrence
    `base(0) = 3`, `base(c+1) = base(c) + 2 ^ extra(c)`. -/
def rfcMatchBase : Nat → Nat
  | 0 => 3
  | c + 1 => rfcMatchBase c + 2 ^ rfcMatchExtra c

private theorem rfcLitBase_lt16 (c : Nat) (hc : c < 16) : rfcLitBase c = c := by
  induction c with
  | zero => rfl
  | succ k ih =>
    have hk : k < 16 := by omega
    simp only [rfcLitBase, rfcLitExtra, hk, ↓reduceIte, ih hk]

private theorem rfcMatchBase_lt32 (c : Nat) (hc : c < 32) : rfcMatchBase c = c + 3 := by
  induction c with
  | zero => rfl
  | succ k ih =>
    have hk : k < 32 := by omega
    simp only [rfcMatchBase, rfcMatchExtra, hk, ↓reduceIte, ih hk]

private def litHighTable : List Int :=
  [513, 577, 641, 705, 770, 898, 1027, 1283, 1540, 2054, 4103, 8200,
   16393, 32778, 65547, 131084, 262157, 524302, 1048591, 2097168]

private def matchHighTable : List Int :=
  [1121, 1185, 1249, 1313, 1378, 1506, 1635, 1891, 2148, 2660, 3173,
   4199, 8296, 16489, 32874, 65643, 131180, 262253, 524398, 1048687, 2097264]

private theorem litHighTable_spec :
    ∀ k : Fin 20, litHighTable[k.val]? = some ((rfcLitBase (k.val + 16) * 32 + rfcLitExtra (k.val + 16) : Nat) : Int) := by
  decide

private theorem matchHighTable_spec :
    ∀ k : Fin 21, matchHighTable[k.val]? = some ((rfcMatchBase (k.val + 32) * 32 + rfcMatchExtra (k.val + 32) : Nat) : Int) := by
  decide

private theorem litCode_lt_60 :
    ∀ i : Fin 36, rfcLitBase i.val * 32 + rfcLitExtra i.val < 2 ^ 22 := by
  decide

private theorem matchCode_lt_60 :
    ∀ i : Fin 53, rfcMatchBase i.val * 32 + rfcMatchExtra i.val < 2 ^ 22 := by
  decide

private theorem aGuard_true (b : Bool) (v : AVal) (hb : b = true) : aGuard b v = v := by
  unfold aGuard; rw [hb]; rfl

private theorem aFxLt_nat_const (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) :
    aFxLt (AVal.int (a : Int)) (AVal.int (b : Int)) = aBool (decide ((a : Int) < (b : Int))) := by
  unfold aFxLt; dsimp only
  rw [aIsFix_of_bounds (a : Int) (by omega) (by omega),
      aIsFix_of_bounds (b : Int) (by omega) (by omega)]
  rfl

private theorem aFxShl_nat_const (a k : Nat) (ha : a < 2 ^ 60) (hk : k < 64) (hres : a * 2 ^ k < 2 ^ 60) :
    aFxShl (AVal.int (a : Int)) (AVal.int (k : Int)) = AVal.int ((a <<< k : Nat) : Int) := by
  unfold aFxShl; dsimp only
  rw [aIsFix_of_bounds (a : Int) (by omega) (by omega),
      aIsFix_of_bounds (k : Int) (by omega) (by omega)]
  exact congrArg AVal.int (aFxShlInt_nat a k ha hk hres)

private theorem aFxSub_nat_const (a b : Nat) (ha : a < 2 ^ 60) (hb : b ≤ a) :
    aFxSub (AVal.int (a : Int)) (AVal.int (b : Int)) = AVal.int ((a - b : Nat) : Int) := by
  unfold aFxSub; dsimp only
  rw [aIsFix_of_bounds (a : Int) (by omega) (by omega),
      aIsFix_of_bounds (b : Int) (by omega) (by omega)]
  exact congrArg AVal.int (aFxSubInt_nat a b ha hb)

private theorem aFxAdd_nat_const (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) (hab : a + b < 2 ^ 60) :
    aFxAdd (AVal.int (a : Int)) (AVal.int (b : Int)) = AVal.int ((a + b : Nat) : Int) := by
  unfold aFxAdd; dsimp only
  rw [aIsFix_of_bounds (a : Int) (by omega) (by omega),
      aIsFix_of_bounds (b : Int) (by omega) (by omega)]
  apply congrArg AVal.int
  unfold aFxAddInt
  rw [aFxWrap_eq_self (a : Int) (by omega) (by omega),
      aFxWrap_eq_self (b : Int) (by omega) (by omega)]
  have hcast : (a : Int) + (b : Int) = ((a + b : Nat) : Int) := by omega
  rw [hcast]
  exact aFxWrap_eq_self ((a + b : Nat) : Int) (by omega) (by omega)

private theorem aTruth_aBool_true : aTruth (aBool true) = true := rfl
private theorem aTruth_aBool_false : aTruth (aBool false) = false := rfl

/-- Every one of the 36 literal-length codes in extracted production `zstd_fse_literal_code` matches
    the RFC 8878 cumulative recurrence `(base << 5) | extra` without trapping. -/
theorem literal_code_matches_rfc8878 (c : Nat) (hc : c < 36) :
    zstd_fse_literal_code (AVal.int (c : Int)) =
      AVal.int ((rfcLitBase c * 32 + rfcLitExtra c : Nat) : Int) := by
  unfold zstd_fse_literal_code
  rw [aGuard_true _ _ (aIn61_of_bounds (c : Int) (by omega) (by omega))]
  have h16 : (16 : Int) = ((16 : Nat) : Int) := rfl
  have h5  : (5  : Int) = ((5  : Nat) : Int) := rfl
  rw [h16, aFxLt_nat_const c 16 (by omega) (by omega)]
  by_cases hlt : c < 16
  · have hdec : decide ((c : Int) < ((16 : Nat) : Int)) = true := decide_eq_true (by omega)
    rw [hdec, aTruth_aBool_true]
    simp only [↓reduceIte]
    rw [h5, aFxShl_nat_const c 5 (by omega) (by omega) (by omega)]
    have hshv : c <<< 5 = rfcLitBase c * 32 + rfcLitExtra c := by
      rw [Nat.shiftLeft_eq, rfcLitBase_lt16 c hlt]
      simp [rfcLitExtra, hlt]
    rw [hshv]
    have hlt_c : rfcLitBase c * 32 + rfcLitExtra c < 2 ^ 22 := litCode_lt_60 ⟨c, hc⟩
    exact aRet61_of_bounds _ (by omega) (by omega)
  · have hge : 16 ≤ c := by omega
    have hdec : decide ((c : Int) < ((16 : Nat) : Int)) = false := decide_eq_false (by omega)
    rw [hdec, aTruth_aBool_false]
    simp only [Bool.false_eq_true, ↓reduceIte]
    have hvec : [AVal.int 513, AVal.int 577, AVal.int 641, AVal.int 705, AVal.int 770,
                 AVal.int 898, AVal.int 1027, AVal.int 1283, AVal.int 1540, AVal.int 2054,
                 AVal.int 4103, AVal.int 8200, AVal.int 16393, AVal.int 32778, AVal.int 65547,
                 AVal.int 131084, AVal.int 262157, AVal.int 524302, AVal.int 1048591,
                 AVal.int 2097168] = litHighTable.map AVal.int := rfl
    rw [hvec, aFxSub_nat_const c 16 (by omega) hge]
    have hk_lt : c - 16 < 20 := by omega
    have hspec := litHighTable_spec ⟨c - 16, hk_lt⟩
    have hck : (c - 16) + 16 = c := by omega
    rw [hck] at hspec
    have htbl_eq :
        (litHighTable.map AVal.int)[c - 16]? =
          some (AVal.int ((rfcLitBase c * 32 + rfcLitExtra c : Nat) : Int)) := by
      rw [List.getElem?_map, hspec]; rfl
    have hnotneg : ¬(((c - 16 : Nat) : Int) < 0) := by omega
    have hlt_c : rfcLitBase c * 32 + rfcLitExtra c < 2 ^ 22 := litCode_lt_60 ⟨c, hc⟩
    simp only [aAt, aVecRef, hnotneg, ↓reduceIte, Int.toNat_natCast, htbl_eq]
    exact aRet61_of_bounds _ (by omega) (by omega)

/-- RFC 8878 literal-length codes form a strictly contiguous, non-overlapping partition of `[0, 131071]`. -/
theorem literal_code_partitions_0_to_131071 :
    rfcLitBase 0 = 0 ∧
    (∀ c : Nat, rfcLitBase (c + 1) = rfcLitBase c + 2 ^ rfcLitExtra c) ∧
    rfcLitBase 35 + 2 ^ rfcLitExtra 35 - 1 = 131071 := by
  exact ⟨rfl, fun _ => rfl, rfl⟩

/-- Every literal-length code has `extra <= 16` and `base <= 65536`. -/
theorem literal_code_field_bounds :
    ∀ c : Fin 36, rfcLitExtra c.val ≤ 16 ∧ rfcLitBase c.val ≤ 65536 := by
  decide

/-- Every one of the 53 match-length codes in extracted production `zstd_fse_match_code` matches
    the RFC 8878 cumulative recurrence `(base << 5) | extra` without trapping. -/
theorem match_code_matches_rfc8878 (c : Nat) (hc : c < 53) :
    zstd_fse_match_code (AVal.int (c : Int)) =
      AVal.int ((rfcMatchBase c * 32 + rfcMatchExtra c : Nat) : Int) := by
  unfold zstd_fse_match_code
  rw [aGuard_true _ _ (aIn61_of_bounds (c : Int) (by omega) (by omega))]
  have h32 : (32 : Int) = ((32 : Nat) : Int) := rfl
  have h3  : (3  : Int) = ((3  : Nat) : Int) := rfl
  have h5  : (5  : Int) = ((5  : Nat) : Int) := rfl
  rw [h32, aFxLt_nat_const c 32 (by omega) (by omega)]
  by_cases hlt : c < 32
  · have hdec : decide ((c : Int) < ((32 : Nat) : Int)) = true := decide_eq_true (by omega)
    rw [hdec, aTruth_aBool_true]
    simp only [↓reduceIte]
    rw [h3, aFxAdd_nat_const c 3 (by omega) (by omega) (by omega),
        h5, aFxShl_nat_const (c + 3) 5 (by omega) (by omega) (by omega)]
    have hshv : (c + 3) <<< 5 = rfcMatchBase c * 32 + rfcMatchExtra c := by
      rw [Nat.shiftLeft_eq, rfcMatchBase_lt32 c hlt]
      simp [rfcMatchExtra, hlt]
    rw [hshv]
    have hlt_c : rfcMatchBase c * 32 + rfcMatchExtra c < 2 ^ 22 := matchCode_lt_60 ⟨c, hc⟩
    exact aRet61_of_bounds _ (by omega) (by omega)
  · have hge : 32 ≤ c := by omega
    have hdec : decide ((c : Int) < ((32 : Nat) : Int)) = false := decide_eq_false (by omega)
    rw [hdec, aTruth_aBool_false]
    simp only [Bool.false_eq_true, ↓reduceIte]
    have hvec : [AVal.int 1121, AVal.int 1185, AVal.int 1249, AVal.int 1313, AVal.int 1378,
                 AVal.int 1506, AVal.int 1635, AVal.int 1891, AVal.int 2148, AVal.int 2660,
                 AVal.int 3173, AVal.int 4199, AVal.int 8296, AVal.int 16489, AVal.int 32874,
                 AVal.int 65643, AVal.int 131180, AVal.int 262253, AVal.int 524398,
                 AVal.int 1048687, AVal.int 2097264] = matchHighTable.map AVal.int := rfl
    rw [hvec, aFxSub_nat_const c 32 (by omega) hge]
    have hk_lt : c - 32 < 21 := by omega
    have hspec := matchHighTable_spec ⟨c - 32, hk_lt⟩
    have hck : (c - 32) + 32 = c := by omega
    rw [hck] at hspec
    have htbl_eq :
        (matchHighTable.map AVal.int)[c - 32]? =
          some (AVal.int ((rfcMatchBase c * 32 + rfcMatchExtra c : Nat) : Int)) := by
      rw [List.getElem?_map, hspec]; rfl
    have hnotneg : ¬(((c - 32 : Nat) : Int) < 0) := by omega
    have hlt_c : rfcMatchBase c * 32 + rfcMatchExtra c < 2 ^ 22 := matchCode_lt_60 ⟨c, hc⟩
    simp only [aAt, aVecRef, hnotneg, ↓reduceIte, Int.toNat_natCast, htbl_eq]
    exact aRet61_of_bounds _ (by omega) (by omega)

/-- RFC 8878 match-length codes form a strictly contiguous, non-overlapping partition of `[3, 131074]`. -/
theorem match_code_partitions_3_to_131074 :
    rfcMatchBase 0 = 3 ∧
    (∀ c : Nat, rfcMatchBase (c + 1) = rfcMatchBase c + 2 ^ rfcMatchExtra c) ∧
    rfcMatchBase 52 + 2 ^ rfcMatchExtra 52 - 1 = 131074 := by
  exact ⟨rfl, fun _ => rfl, rfl⟩

/-- Every match-length code has `extra <= 16` and `3 <= base <= 65539`. -/
theorem match_code_field_bounds :
    ∀ c : Fin 53, rfcMatchExtra c.val ≤ 16 ∧ 3 ≤ rfcMatchBase c.val ∧ rfcMatchBase c.val ≤ 65539 := by
  decide

/-! ## Section 4: 60-Bit Packed Hot-Path Table Layout (`pack-len-entry`, `pack-off-entry`, `decorate-entry`) -/

/-- Extracted `pack-len-entry` packs all 6 hot-path fields (`width[0..3]`, `base[4..12]`, `ew[13..17]`,
    `bl[18..34]`, `ew_mask[35..50]`, `nw_mask[51..59]`) strictly inside `[0, 2^60)` with ZERO bit
    overlap, and every unpack expression in `seq-u8-leaf` recovers the exact original field. -/
theorem pack_len_entry_exact (width base bl ew : Nat)
    (hw : width ≤ 9) (hb : base < 512) (hbl : bl < 131072) (hew : ew ≤ 16) :
    let code : Int := ((bl * 32 + ew : Nat) : Int)
    let packed := zstd_fse_pack_len_entry_typed (width : Int) (base : Int) code
    0 ≤ packed ∧ packed < 2 ^ 60 ∧
    packed.toNat % 16 = width ∧
    (packed.toNat / 2 ^ 4) % 512 = base ∧
    (packed.toNat / 2 ^ 13) % 32 = ew ∧
    (packed.toNat / 2 ^ 18) % 131072 = bl ∧
    (packed.toNat / 2 ^ 35) % 65536 = 2 ^ ew - 1 ∧
    (packed.toNat / 2 ^ 51) = 2 ^ width - 1 := by
  intro code packed
  have hpow_ew : 2 ^ ew ≤ 2 ^ 16 := Nat.pow_le_pow_right (by decide) hew
  have hpow_ew_pos : 1 ≤ 2 ^ ew := Nat.one_le_two_pow
  have hpow_w : 2 ^ width ≤ 2 ^ 9 := Nat.pow_le_pow_right (by decide) hw
  have hpow_w_pos : 1 ≤ 2 ^ width := Nat.one_le_two_pow
  have hcode_lt : bl * 32 + ew < 2 ^ 60 := by omega
  have hew_eq : aFxAndInt code ((31 : Nat) : Int) = (ew : Int) := by
    rw [aFxAndInt_nat _ 31 hcode_lt (by omega)]
    have : (bl * 32 + ew) &&& (2 ^ 5 - 1) = (bl * 32 + ew) % 2 ^ 5 :=
      Nat.and_two_pow_sub_one_eq_mod _ 5
    change (((bl * 32 + ew) &&& (2 ^ 5 - 1) : Nat) : Int) = (ew : Int)
    rw [this]; omega
  have hbl_eq : aFxShrInt code ((5 : Nat) : Int) = (bl : Int) := by
    rw [aFxShrInt_nat _ 5 hcode_lt (by omega), Nat.shiftRight_eq_div_pow]; omega
  have hewm_eq : aFxSubInt (aFxShlInt ((1 : Nat) : Int) (ew : Int)) ((1 : Nat) : Int) = ((2 ^ ew - 1 : Nat) : Int) := by
    rw [aFxShlInt_nat 1 ew (by omega) (by omega) (by omega), Nat.shiftLeft_eq, Nat.one_mul,
        aFxSubInt_nat (2 ^ ew) 1 (by omega) hpow_ew_pos]
  have hnwm_eq : aFxSubInt (aFxShlInt ((1 : Nat) : Int) (width : Int)) ((1 : Nat) : Int) = ((2 ^ width - 1 : Nat) : Int) := by
    rw [aFxShlInt_nat 1 width (by omega) (by omega) (by omega), Nat.shiftLeft_eq, Nat.one_mul,
        aFxSubInt_nat (2 ^ width) 1 (by omega) hpow_w_pos]
  let ewm := 2 ^ ew - 1
  let nwm := 2 ^ width - 1
  have hewm_lt : ewm < 2 ^ 16 := by omega
  have hnwm_lt : nwm < 2 ^ 9 := by omega
  have h51 : aFxShlInt (nwm : Int) ((51 : Nat) : Int) = ((nwm <<< 51 : Nat) : Int) :=
    aFxShlInt_nat nwm 51 (by omega) (by omega) (by omega)
  have h35 : aFxShlInt (ewm : Int) ((35 : Nat) : Int) = ((ewm <<< 35 : Nat) : Int) :=
    aFxShlInt_nat ewm 35 (by omega) (by omega) (by omega)
  have h18 : aFxShlInt (bl : Int) ((18 : Nat) : Int) = ((bl <<< 18 : Nat) : Int) :=
    aFxShlInt_nat bl 18 (by omega) (by omega) (by omega)
  have h13 : aFxShlInt (ew : Int) ((13 : Nat) : Int) = ((ew <<< 13 : Nat) : Int) :=
    aFxShlInt_nat ew 13 (by omega) (by omega) (by omega)
  have h4 : aFxShlInt (base : Int) ((4 : Nat) : Int) = ((base <<< 4 : Nat) : Int) :=
    aFxShlInt_nat base 4 (by omega) (by omega) (by omega)
  have h_s51_lt : nwm <<< 51 < 2 ^ 60 := by rw [Nat.shiftLeft_eq]; omega
  have h_s35_lt : ewm <<< 35 < 2 ^ 51 := by rw [Nat.shiftLeft_eq]; omega
  have h_s18_lt : bl <<< 18 < 2 ^ 35 := by rw [Nat.shiftLeft_eq]; omega
  have h_s13_lt : ew <<< 13 < 2 ^ 18 := by rw [Nat.shiftLeft_eq]; omega
  have h_s4_lt  : base <<< 4 < 2 ^ 13 := by rw [Nat.shiftLeft_eq]; omega
  have h_o4 : (ewm <<< 35) ||| (nwm <<< 51) = ewm * 2 ^ 35 + nwm * 2 ^ 51 := by
    rw [pack_or_add _ _ 51 h_s35_lt, Nat.shiftLeft_eq]
  have h_o4_lt : (ewm <<< 35) ||| (nwm <<< 51) < 2 ^ 60 := by rw [h_o4]; omega
  have h_o3 : (bl <<< 18) ||| ((ewm <<< 35) ||| (nwm <<< 51)) =
      bl * 2 ^ 18 + ewm * 2 ^ 35 + nwm * 2 ^ 51 := by
    rw [h_o4]
    have hfac : ewm * 2 ^ 35 + nwm * 2 ^ 51 = (ewm + nwm * 2 ^ 16) <<< 35 := by
      rw [Nat.shiftLeft_eq, Nat.add_mul, Nat.mul_assoc, ← Nat.pow_add]
    rw [hfac, pack_or_add _ _ 35 h_s18_lt, Nat.shiftLeft_eq, Nat.add_mul, Nat.mul_assoc, ← Nat.pow_add, Nat.add_assoc]
  have h_o3_lt : (bl <<< 18) ||| ((ewm <<< 35) ||| (nwm <<< 51)) < 2 ^ 60 := by rw [h_o3]; omega
  have h_o2 : (ew <<< 13) ||| ((bl <<< 18) ||| ((ewm <<< 35) ||| (nwm <<< 51))) =
      ew * 2 ^ 13 + bl * 2 ^ 18 + ewm * 2 ^ 35 + nwm * 2 ^ 51 := by
    rw [h_o3]
    have hfac : bl * 2 ^ 18 + ewm * 2 ^ 35 + nwm * 2 ^ 51 =
        (bl + ewm * 2 ^ 17 + nwm * 2 ^ 33) <<< 18 := by
      rw [Nat.shiftLeft_eq, Nat.add_mul, Nat.add_mul, Nat.mul_assoc, Nat.mul_assoc, ← Nat.pow_add, ← Nat.pow_add]
    rw [hfac, pack_or_add _ _ 18 h_s13_lt, Nat.shiftLeft_eq, Nat.add_mul, Nat.add_mul,
        Nat.mul_assoc, Nat.mul_assoc, ← Nat.pow_add, ← Nat.pow_add, ← Nat.add_assoc, ← Nat.add_assoc]
  have h_o2_lt : (ew <<< 13) ||| ((bl <<< 18) ||| ((ewm <<< 35) ||| (nwm <<< 51))) < 2 ^ 60 := by
    rw [h_o2]; omega
  have h_o1 : (base <<< 4) ||| ((ew <<< 13) ||| ((bl <<< 18) ||| ((ewm <<< 35) ||| (nwm <<< 51)))) =
      base * 2 ^ 4 + ew * 2 ^ 13 + bl * 2 ^ 18 + ewm * 2 ^ 35 + nwm * 2 ^ 51 := by
    rw [h_o2]
    have hfac : ew * 2 ^ 13 + bl * 2 ^ 18 + ewm * 2 ^ 35 + nwm * 2 ^ 51 =
        (ew + bl * 2 ^ 5 + ewm * 2 ^ 22 + nwm * 2 ^ 38) <<< 13 := by
      rw [Nat.shiftLeft_eq, Nat.add_mul, Nat.add_mul, Nat.add_mul, Nat.mul_assoc, Nat.mul_assoc, Nat.mul_assoc,
          ← Nat.pow_add, ← Nat.pow_add, ← Nat.pow_add]
    rw [hfac, pack_or_add _ _ 13 h_s4_lt, Nat.shiftLeft_eq, Nat.add_mul, Nat.add_mul, Nat.add_mul,
        Nat.mul_assoc, Nat.mul_assoc, Nat.mul_assoc, ← Nat.pow_add, ← Nat.pow_add, ← Nat.pow_add,
        ← Nat.add_assoc, ← Nat.add_assoc, ← Nat.add_assoc]
  have h_o1_lt : (base <<< 4) ||| ((ew <<< 13) ||| ((bl <<< 18) ||| ((ewm <<< 35) ||| (nwm <<< 51)))) < 2 ^ 60 := by
    rw [h_o1]; omega
  have h_o0 : width ||| ((base <<< 4) ||| ((ew <<< 13) ||| ((bl <<< 18) ||| ((ewm <<< 35) ||| (nwm <<< 51))))) =
      width + base * 2 ^ 4 + ew * 2 ^ 13 + bl * 2 ^ 18 + ewm * 2 ^ 35 + nwm * 2 ^ 51 := by
    rw [h_o1]
    have hfac : base * 2 ^ 4 + ew * 2 ^ 13 + bl * 2 ^ 18 + ewm * 2 ^ 35 + nwm * 2 ^ 51 =
        (base + ew * 2 ^ 9 + bl * 2 ^ 14 + ewm * 2 ^ 31 + nwm * 2 ^ 47) <<< 4 := by
      rw [Nat.shiftLeft_eq, Nat.add_mul, Nat.add_mul, Nat.add_mul, Nat.add_mul,
          Nat.mul_assoc, Nat.mul_assoc, Nat.mul_assoc, Nat.mul_assoc,
          ← Nat.pow_add, ← Nat.pow_add, ← Nat.pow_add, ← Nat.pow_add]
    rw [hfac, pack_or_add _ _ 4 (by omega), Nat.add_mul, Nat.add_mul, Nat.add_mul, Nat.add_mul,
        Nat.mul_assoc, Nat.mul_assoc, Nat.mul_assoc, Nat.mul_assoc,
        ← Nat.pow_add, ← Nat.pow_add, ← Nat.pow_add, ← Nat.pow_add,
        ← Nat.add_assoc, ← Nat.add_assoc, ← Nat.add_assoc, ← Nat.add_assoc]
  have hpacked : packed =
      ((width + base * 2 ^ 4 + ew * 2 ^ 13 + bl * 2 ^ 18 + ewm * 2 ^ 35 + nwm * 2 ^ 51 : Nat) : Int) := by
    change zstd_fse_pack_len_entry_typed (width : Int) (base : Int) code = _
    unfold zstd_fse_pack_len_entry_typed
    change (let __xal_var_ew := aFxAndInt code ((31 : Nat) : Int);
            let __xal_var_bl := aFxShrInt code ((5 : Nat) : Int);
            let __xal_var_ew_45_mask := aFxSubInt (aFxShlInt ((1 : Nat) : Int) __xal_var_ew) ((1 : Nat) : Int);
            let __xal_var_nw_45_mask := aFxSubInt (aFxShlInt ((1 : Nat) : Int) (width : Int)) ((1 : Nat) : Int);
            aFxOrInt (width : Int)
              (aFxOrInt (aFxShlInt (base : Int) ((4 : Nat) : Int))
                (aFxOrInt (aFxShlInt __xal_var_ew ((13 : Nat) : Int))
                  (aFxOrInt (aFxShlInt __xal_var_bl ((18 : Nat) : Int))
                    (aFxOrInt (aFxShlInt __xal_var_ew_45_mask ((35 : Nat) : Int))
                      (aFxShlInt __xal_var_nw_45_mask ((51 : Nat) : Int))))))) = _
    dsimp only
    rw [hew_eq, hbl_eq, hewm_eq, hnwm_eq, h51, h35, h18, h13, h4]
    rw [aFxOrInt_nat _ _ (by omega) h_s51_lt,
        aFxOrInt_nat _ _ (by omega) h_o4_lt,
        aFxOrInt_nat _ _ (by omega) h_o3_lt,
        aFxOrInt_nat _ _ (by omega) h_o2_lt,
        aFxOrInt_nat _ _ (by omega) h_o1_lt,
        h_o0]
  rw [hpacked, Int.toNat_natCast]
  refine ⟨by omega, by omega, ?_, ?_, ?_, ?_, ?_, ?_⟩ <;> omega

/-- Extracted `pack-off-entry` packs all 5 hot-path offset fields (`ow[0..4]`, `width[5..8]`,
    `base[9..17]`, `ob=2^ow[18..49]`, `nw_mask[50..57]`) strictly inside `[0, 2^60)` with ZERO
    bit overlap, and the decoded offset value `ob + (ew &&& (ob - 1))` equals `2^ow + ew % 2^ow >= 1`. -/
theorem pack_off_entry_exact (ow width base ew : Nat)
    (how : ow ≤ 31) (hw : width ≤ 8) (hb : base < 256) :
    let packed := zstd_fse_pack_off_entry_typed (ow : Int) (width : Int) (base : Int)
    0 ≤ packed ∧ packed < 2 ^ 60 ∧
    packed.toNat % 32 = ow ∧
    (packed.toNat / 2 ^ 5) % 16 = width ∧
    (packed.toNat / 2 ^ 9) % 512 = base ∧
    (packed.toNat / 2 ^ 18) % 2 ^ 32 = 2 ^ ow ∧
    (packed.toNat / 2 ^ 50) = 2 ^ width - 1 ∧
    (2 ^ ow + (ew &&& (2 ^ ow - 1))) = 2 ^ ow + ew % 2 ^ ow ∧
    1 ≤ 2 ^ ow + (ew &&& (2 ^ ow - 1)) := by
  intro packed
  have hpow_ow : 2 ^ ow ≤ 2 ^ 31 := Nat.pow_le_pow_right (by decide) how
  have hpow_ow_pos : 1 ≤ 2 ^ ow := Nat.one_le_two_pow
  have hpow_w : 2 ^ width ≤ 2 ^ 8 := Nat.pow_le_pow_right (by decide) hw
  have hpow_w_pos : 1 ≤ 2 ^ width := Nat.one_le_two_pow
  let ob := 2 ^ ow
  let nwm := 2 ^ width - 1
  have hob_eq : aFxShlInt ((1 : Nat) : Int) (ow : Int) = (ob : Int) := by
    rw [aFxShlInt_nat 1 ow (by omega) (by omega) (by omega), Nat.shiftLeft_eq, Nat.one_mul]
  have hnwm_eq : aFxSubInt (aFxShlInt ((1 : Nat) : Int) (width : Int)) ((1 : Nat) : Int) = (nwm : Int) := by
    rw [aFxShlInt_nat 1 width (by omega) (by omega) (by omega), Nat.shiftLeft_eq, Nat.one_mul,
        aFxSubInt_nat (2 ^ width) 1 (by omega) hpow_w_pos]
  have h50 : aFxShlInt (nwm : Int) ((50 : Nat) : Int) = ((nwm <<< 50 : Nat) : Int) :=
    aFxShlInt_nat nwm 50 (by omega) (by omega) (by omega)
  have h18 : aFxShlInt (ob : Int) ((18 : Nat) : Int) = ((ob <<< 18 : Nat) : Int) :=
    aFxShlInt_nat ob 18 (by omega) (by omega) (by omega)
  have h9 : aFxShlInt (base : Int) ((9 : Nat) : Int) = ((base <<< 9 : Nat) : Int) :=
    aFxShlInt_nat base 9 (by omega) (by omega) (by omega)
  have h5 : aFxShlInt (width : Int) ((5 : Nat) : Int) = ((width <<< 5 : Nat) : Int) :=
    aFxShlInt_nat width 5 (by omega) (by omega) (by omega)
  have h_s50_lt : nwm <<< 50 < 2 ^ 60 := by rw [Nat.shiftLeft_eq]; omega
  have h_s18_lt : ob <<< 18 < 2 ^ 50 := by rw [Nat.shiftLeft_eq]; omega
  have h_s9_lt  : base <<< 9 < 2 ^ 18 := by rw [Nat.shiftLeft_eq]; omega
  have h_s5_lt  : width <<< 5 < 2 ^ 9 := by rw [Nat.shiftLeft_eq]; omega
  have h_o3 : (ob <<< 18) ||| (nwm <<< 50) = ob * 2 ^ 18 + nwm * 2 ^ 50 := by
    rw [pack_or_add _ _ 50 h_s18_lt, Nat.shiftLeft_eq]
  have h_o3_lt : (ob <<< 18) ||| (nwm <<< 50) < 2 ^ 60 := by rw [h_o3]; omega
  have h_o2 : (base <<< 9) ||| ((ob <<< 18) ||| (nwm <<< 50)) =
      base * 2 ^ 9 + ob * 2 ^ 18 + nwm * 2 ^ 50 := by
    rw [h_o3]
    have hfac : ob * 2 ^ 18 + nwm * 2 ^ 50 = (ob + nwm * 2 ^ 32) <<< 18 := by
      rw [Nat.shiftLeft_eq, Nat.add_mul, Nat.mul_assoc, ← Nat.pow_add]
    rw [hfac, pack_or_add _ _ 18 h_s9_lt, Nat.shiftLeft_eq, Nat.add_mul, Nat.mul_assoc, ← Nat.pow_add, Nat.add_assoc]
  have h_o2_lt : (base <<< 9) ||| ((ob <<< 18) ||| (nwm <<< 50)) < 2 ^ 60 := by rw [h_o2]; omega
  have h_o1 : (width <<< 5) ||| ((base <<< 9) ||| ((ob <<< 18) ||| (nwm <<< 50))) =
      width * 2 ^ 5 + base * 2 ^ 9 + ob * 2 ^ 18 + nwm * 2 ^ 50 := by
    rw [h_o2]
    have hfac : base * 2 ^ 9 + ob * 2 ^ 18 + nwm * 2 ^ 50 =
        (base + ob * 2 ^ 9 + nwm * 2 ^ 41) <<< 9 := by
      rw [Nat.shiftLeft_eq, Nat.add_mul, Nat.add_mul, Nat.mul_assoc, Nat.mul_assoc, ← Nat.pow_add, ← Nat.pow_add]
    rw [hfac, pack_or_add _ _ 9 h_s5_lt, Nat.shiftLeft_eq, Nat.add_mul, Nat.add_mul, Nat.mul_assoc, Nat.mul_assoc,
        ← Nat.pow_add, ← Nat.pow_add]
    omega
  have h_o1_lt : (width <<< 5) ||| ((base <<< 9) ||| ((ob <<< 18) ||| (nwm <<< 50))) < 2 ^ 60 := by
    rw [h_o1]; omega
  have h_o0 : ow ||| ((width <<< 5) ||| ((base <<< 9) ||| ((ob <<< 18) ||| (nwm <<< 50)))) =
      ow + width * 2 ^ 5 + base * 2 ^ 9 + ob * 2 ^ 18 + nwm * 2 ^ 50 := by
    rw [h_o1]
    have hfac : width * 2 ^ 5 + base * 2 ^ 9 + ob * 2 ^ 18 + nwm * 2 ^ 50 =
        (width + base * 2 ^ 4 + ob * 2 ^ 13 + nwm * 2 ^ 45) <<< 5 := by
      rw [Nat.shiftLeft_eq, Nat.add_mul, Nat.add_mul, Nat.add_mul, Nat.mul_assoc, Nat.mul_assoc, Nat.mul_assoc,
          ← Nat.pow_add, ← Nat.pow_add, ← Nat.pow_add]
    rw [hfac, pack_or_add _ _ 5 (by omega), Nat.add_mul, Nat.add_mul, Nat.add_mul,
        Nat.mul_assoc, Nat.mul_assoc, Nat.mul_assoc, ← Nat.pow_add, ← Nat.pow_add, ← Nat.pow_add]
    omega
  have hpacked : packed =
      ((ow + width * 2 ^ 5 + base * 2 ^ 9 + ob * 2 ^ 18 + nwm * 2 ^ 50 : Nat) : Int) := by
    change zstd_fse_pack_off_entry_typed (ow : Int) (width : Int) (base : Int) = _
    unfold zstd_fse_pack_off_entry_typed
    change (let __xal_pb_0 := aFxShlInt ((1 : Nat) : Int) (ow : Int);
            let __xal_pb_1 := aFxSubInt (aFxShlInt ((1 : Nat) : Int) (width : Int)) ((1 : Nat) : Int);
            aFxOrInt (ow : Int)
              (aFxOrInt (aFxShlInt (width : Int) ((5 : Nat) : Int))
                (aFxOrInt (aFxShlInt (base : Int) ((9 : Nat) : Int))
                  (aFxOrInt (aFxShlInt __xal_pb_0 ((18 : Nat) : Int))
                    (aFxShlInt __xal_pb_1 ((50 : Nat) : Int)))))) = _
    dsimp only
    rw [hob_eq, hnwm_eq, h50, h18, h9, h5]
    rw [aFxOrInt_nat _ _ (by omega) h_s50_lt,
        aFxOrInt_nat _ _ (by omega) h_o3_lt,
        aFxOrInt_nat _ _ (by omega) h_o2_lt,
        aFxOrInt_nat _ _ (by omega) h_o1_lt,
        h_o0]
  have hand : ew &&& (2 ^ ow - 1) = ew % 2 ^ ow := Nat.and_two_pow_sub_one_eq_mod ew ow
  rw [hpacked, Int.toNat_natCast, hand]
  refine ⟨by omega, by omega, ?_, ?_, ?_, ?_, ?_, rfl, by omega⟩ <;> omega

/-- Extracted `decorate-entry` fails closed to `0` on every out-of-range LL (`sym >= 36`),
    OF (`sym >= 32`), or ML (`sym >= 53`) symbol, and on every negative symbol. -/
theorem decorate_entry_rejects_oob_symbol (entry sym kind : Int)
    (he : -(2 ^ 60 : Int) ≤ entry ∧ entry < 2 ^ 60)
    (hs : -(2 ^ 60 : Int) ≤ sym ∧ sym < 2 ^ 60)
    (hbad : (kind = 0 ∧ (sym < 0 ∨ sym ≥ 36)) ∨
            (kind = 1 ∧ (sym < 0 ∨ sym ≥ 32)) ∨
            (kind = 2 ∧ (sym < 0 ∨ sym ≥ 53))) :
    zstd_fse_decorate_entry (AVal.int entry) (AVal.int sym) (AVal.int kind) = AVal.int 0 := by
  have hk : -(2 ^ 60 : Int) ≤ kind ∧ kind < 2 ^ 60 := by omega
  have heI := aIn61_of_bounds entry he.1 he.2
  have hsI := aIn61_of_bounds sym hs.1 hs.2
  have hkI := aIn61_of_bounds kind hk.1 hk.2
  have hsF := aIsFix_of_bounds sym hs.1 hs.2
  have hkF := aIsFix_of_bounds kind hk.1 hk.2
  have hw_eq := (fse_unpack_aval_bridge entry he.1 he.2).2.1
  have hb_eq := (fse_unpack_aval_bridge entry he.1 he.2).2.2
  have hf0  : aIsFix 0   = true := aIsFix_of_bounds 0  (by omega) (by omega)
  have hf1  : aIsFix 1   = true := aIsFix_of_bounds 1  (by omega) (by omega)
  have hf32 : aIsFix 32  = true := aIsFix_of_bounds 32 (by omega) (by omega)
  have hf36 : aIsFix 36  = true := aIsFix_of_bounds 36 (by omega) (by omega)
  have hf53 : aIsFix 53  = true := aIsFix_of_bounds 53 (by omega) (by omega)
  have h0I  : aIn61 (AVal.int 0) = true := aIn61_of_bounds 0 (by omega) (by omega)
  have h10  : decide ((1 : Int) = 0) = false := by decide
  have h20  : decide ((2 : Int) = 0) = false := by decide
  have h21  : decide ((2 : Int) = 1) = false := by decide
  rcases hbad with ⟨rfl, hsym⟩ | ⟨rfl, hsym⟩ | ⟨rfl, hsym⟩
  · unfold zstd_fse_decorate_entry
    rw [hw_eq, hb_eq]
    rcases hsym with hlt | hge
    · have h1 : decide (sym < 0) = true := decide_eq_true hlt
      simp only [aGuard, heI, hsI, hkI, aFxEq, hkF, Bool.and_self, decide_true,
                 aBool, aTruth, aTrue, aFxLt, hsF, h1, ↓reduceIte, aRet61]
    · have h1 : decide (sym < 0) = false := decide_eq_false (by omega)
      have h2 : decide (sym ≥ 36) = true := decide_eq_true hge
      simp only [aGuard, heI, hsI, hkI, aFxEq, hkF, Bool.and_self, decide_true,
                 aBool, aTruth, aTrue, aFxLt, aFxGe, hsF, hf36, h1, h2, Bool.false_eq_true, ↓reduceIte, aRet61]
  · unfold zstd_fse_decorate_entry
    rw [hw_eq, hb_eq]
    rcases hsym with hlt | hge
    · have h1 : decide (sym < 0) = true := decide_eq_true hlt
      simp only [aGuard, heI, hsI, hkI, aFxEq, hkF, hf0, Bool.and_self, decide_true, h10,
                 aBool, aTruth, aTrue, aFxLt, hsF, h1, Bool.false_eq_true, ↓reduceIte, aRet61, h0I]
    · have h1 : decide (sym < 0) = false := decide_eq_false (by omega)
      have h2 : decide (sym ≥ 32) = true := decide_eq_true hge
      simp only [aGuard, heI, hsI, hkI, aFxEq, hkF, hf0, Bool.and_self, decide_true, h10,
                 aBool, aTruth, aTrue, aFxLt, aFxGe, hsF, hf32, h1, h2, Bool.false_eq_true, ↓reduceIte, aRet61, h0I]
  · unfold zstd_fse_decorate_entry
    rw [hw_eq, hb_eq]
    rcases hsym with hlt | hge
    · have h1 : decide (sym < 0) = true := decide_eq_true hlt
      simp only [aGuard, heI, hsI, hkI, aFxEq, hkF, hf0, hf1, Bool.and_self, decide_true, h20, h21,
                 aBool, aTruth, aTrue, aFxLt, hsF, h1, Bool.false_eq_true, ↓reduceIte, aRet61, h0I]
    · have h1 : decide (sym < 0) = false := decide_eq_false (by omega)
      have h2 : decide (sym ≥ 53) = true := decide_eq_true hge
      simp only [aGuard, heI, hsI, hkI, aFxEq, hkF, hf0, hf1, Bool.and_self, decide_true, h20, h21,
                 aBool, aTruth, aTrue, aFxLt, aFxGe, hsF, hf53, h1, h2, Bool.false_eq_true, ↓reduceIte, aRet61, h0I]

/-- Extracted `zstd_fse_max_log_for_kind_typed` enforces exact per-kind RFC 8878 accuracy-log
    ceilings (`kind = -1 -> 15`, `kind = 0 or 2 -> 9`, `kind = 1 -> 8`, any other kind `-> -1`),
    preventing 60-bit `pack-len-entry`/`pack-off-entry` field overflow even from direct API calls. -/
theorem extracted_max_log_for_kind_sound (kind : Int)
    (hk : -(2 ^ 60 : Int) ≤ kind ∧ kind < 2 ^ 60) :
    (kind = -1 → zstd_fse_max_log_for_kind_typed kind = 15) ∧
    (kind = 0  → zstd_fse_max_log_for_kind_typed kind = 9) ∧
    (kind = 1  → zstd_fse_max_log_for_kind_typed kind = 8) ∧
    (kind = 2  → zstd_fse_max_log_for_kind_typed kind = 9) ∧
    (kind ≠ -1 ∧ kind ≠ 0 ∧ kind ≠ 1 ∧ kind ≠ 2 →
      zstd_fse_max_log_for_kind_typed kind = -1) := by
  have hwk := aFxWrap_eq_self kind hk.1 hk.2
  have hwM1 : aFxWrap (-1) = (-1) := aFxWrap_eq_self (-1) (by omega) (by omega)
  have hw0  : aFxWrap 0    = 0    := aFxWrap_eq_self 0    (by omega) (by omega)
  have hw1  : aFxWrap 1    = 1    := aFxWrap_eq_self 1    (by omega) (by omega)
  have hw2  : aFxWrap 2    = 2    := aFxWrap_eq_self 2    (by omega) (by omega)
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro h; subst h; simp only [zstd_fse_max_log_for_kind_typed, hwM1, ↓reduceDIte]
  · intro h; subst h; simp only [zstd_fse_max_log_for_kind_typed, hwM1, hw0, hw1, hw2]; decide
  · intro h; subst h; simp only [zstd_fse_max_log_for_kind_typed, hwM1, hw0, hw1, hw2]; decide
  · intro h; subst h; simp only [zstd_fse_max_log_for_kind_typed, hwM1, hw0, hw1, hw2]; decide
  · intro ⟨hnM1, hn0, hn1, hn2⟩
    unfold zstd_fse_max_log_for_kind_typed
    rw [hwk, hwM1, hw0, hw1, hw2]
    have d0 : decide (kind = 0) = false := decide_eq_false hn0
    have d2 : decide (kind = 2) = false := decide_eq_false hn2
    simp only [hnM1, hn1, d0, d2, Bool.or_self, Bool.false_eq_true, ↓reduceDIte]

/-! ## Section 5: FSE Spread-Step Permutation & State-Transition Safety (RFC 8878 Section 4.1) -/

/-- RFC 8878 Section 4.1.1 FSE symbol-spreading step `(2^lg >>> 1) + (2^lg >>> 3) + 3`. -/
def fseSpreadStep (lg : Nat) : Nat := (2 ^ lg >>> 1) + (2 ^ lg >>> 3) + 3

/-- For EVERY `lg >= 4` (including all RFC 8878 compressed FSE accuracy logs `5 <= lg <= 15` and
    default logs `5, 6`), `fseSpreadStep lg` is odd. Note why RFC 8878 sets the minimum compressed
    log to `5`: `fseSpreadStep 1 = 4` and `fseSpreadStep 3 = 8` are even and would collide! -/
theorem fse_spread_step_odd (lg : Nat) (h4 : 4 ≤ lg) : fseSpreadStep lg % 2 = 1 := by
  obtain ⟨k, rfl⟩ : ∃ k, lg = k + 4 := ⟨lg - 4, by omega⟩
  unfold fseSpreadStep
  rw [Nat.shiftRight_eq_div_pow, Nat.shiftRight_eq_div_pow]
  have h3 : 2 ^ (k + 4) = 8 * (2 * 2 ^ k) := by
    have : 2 ^ (k + 4) = 2 ^ k * 16 := by rw [Nat.pow_add]
    omega
  have hd1 : 2 ^ (k + 4) / 2 ^ 1 = 2 * (2 ^ (k + 2)) := by
    have : 2 ^ (k + 4) = 2 * (2 * 2 ^ (k + 2)) := by rw [Nat.pow_succ, Nat.pow_succ]; omega
    omega
  have hd3 : 2 ^ (k + 4) / 2 ^ 3 = 2 * (2 ^ k) := by omega
  rw [hd1, hd3]; omega

/-- For EVERY `lg >= 4`, `fseSpreadStep lg` is coprime to `2^lg`, so stepping by
    `fseSpreadStep lg` modulo `2^lg` is a full-period permutation visiting every table slot once. -/
theorem fse_spread_step_coprime (lg : Nat) (h4 : 4 ≤ lg) :
    Nat.gcd (fseSpreadStep lg) (2 ^ lg) = 1 := by
  have hodd : fseSpreadStep lg % 2 = 1 := fse_spread_step_odd lg h4
  have hcop2 : Nat.Coprime (fseSpreadStep lg) 2 := by
    unfold Nat.Coprime
    rw [Nat.gcd_comm, Nat.gcd_rec, hodd]; rfl
  exact Nat.Coprime.pow_right lg hcop2

private theorem aFxAddInt_nat (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) (hab : a + b < 2 ^ 60) :
    aFxAddInt (a : Int) (b : Int) = ((a + b : Nat) : Int) := by
  unfold aFxAddInt
  have h0a : (0 : Int) ≤ (a : Int) := Int.natCast_nonneg a
  have h0b : (0 : Int) ≤ (b : Int) := Int.natCast_nonneg b
  have h0s : (0 : Int) ≤ ((a + b : Nat) : Int) := Int.natCast_nonneg (a + b)
  rw [aFxWrap_eq_self (a : Int) (by omega) (by omega),
      aFxWrap_eq_self (b : Int) (by omega) (by omega)]
  have hcast : (a : Int) + (b : Int) = ((a + b : Nat) : Int) := by omega
  rw [hcast]
  exact aFxWrap_eq_self ((a + b : Nat) : Int) (by omega) (by omega)

/-- Production bridge: extracted `zstd_fse_fse_spread_step_typed (2^lg)` equals `fseSpreadStep lg`
    for all RFC 8878 accuracy logs `4 <= lg <= 15`, so the live production spread step in
    `lib/zstd_fse.aln` is odd and coprime to `2^lg`. -/
theorem extracted_fse_spread_step_coprime (lg : Nat) (h4 : 4 ≤ lg) (h15 : lg ≤ 15) :
    zstd_fse_fse_spread_step_typed ((2 ^ lg : Nat) : Int) = ((fseSpreadStep lg : Nat) : Int) ∧
    Nat.gcd (zstd_fse_fse_spread_step_typed ((2 ^ lg : Nat) : Int)).toNat (2 ^ lg) = 1 := by
  have hpow_le : 2 ^ lg ≤ 2 ^ 15 := Nat.pow_le_pow_right (by decide) h15
  have hpow_lt : 2 ^ lg < 2 ^ 60 := by omega
  have hsh1 : aFxShrInt ((2 ^ lg : Nat) : Int) ((1 : Nat) : Int) = (((2 ^ lg >>> 1 : Nat)) : Int) :=
    aFxShrInt_nat (2 ^ lg) 1 (by omega) (by omega)
  have hsh3 : aFxShrInt ((2 ^ lg : Nat) : Int) ((3 : Nat) : Int) = (((2 ^ lg >>> 3 : Nat)) : Int) :=
    aFxShrInt_nat (2 ^ lg) 3 (by omega) (by omega)
  have heq : zstd_fse_fse_spread_step_typed ((2 ^ lg : Nat) : Int) = ((fseSpreadStep lg : Nat) : Int) := by
    unfold zstd_fse_fse_spread_step_typed fseSpreadStep
    change aFxAddInt (aFxAddInt (aFxShrInt ((2 ^ lg : Nat) : Int) ((1 : Nat) : Int))
                                (aFxShrInt ((2 ^ lg : Nat) : Int) ((3 : Nat) : Int))) ((3 : Nat) : Int) = _
    rw [hsh1, hsh3]
    have h1_le : 2 ^ lg >>> 1 ≤ 2 ^ 15 := by rw [Nat.shiftRight_eq_div_pow]; omega
    have h3_le : 2 ^ lg >>> 3 ≤ 2 ^ 15 := by rw [Nat.shiftRight_eq_div_pow]; omega
    rw [aFxAddInt_nat _ _ (by omega) (by omega) (by omega),
        aFxAddInt_nat _ _ (by omega) (by omega) (by omega)]
  refine ⟨heq, ?_⟩
  rw [heq, Int.toNat_natCast]
  exact fse_spread_step_coprime lg h4

private theorem aRet61_eq_int_imp (v : AVal) (n : Int) (h : aRet61 v = AVal.int n) : v = AVal.int n := by
  unfold aRet61 at h
  by_cases hc : aIn61 v = true
  · simp only [hc] at h; exact h
  · simp only [hc] at h; cases h

private theorem aval_int_inj {a b : Int} (h : AVal.int a = AVal.int b) : a = b := by
  cases h; rfl

/-- Extracted `zstd_fse_step_to` always returns an index strictly inside `[0, top]` whenever it
    terminates within `fuel` steps on valid `mask = 2^lg - 1` (`lg <= 9`) and `top <= mask`. -/
theorem step_to_returns_in_bounds (fuel : Nat) (pos step mask top res : Nat)
    (hpos : pos < 2 ^ 10) (hstep : step < 2 ^ 10) (hmask : mask < 2 ^ 10) (htop : top ≤ mask)
    (hres : zstd_fse_step_to fuel (AVal.int pos) (AVal.int step) (AVal.int mask) (AVal.int top) =
            AVal.int res) :
    res ≤ top := by
  induction fuel generalizing pos with
  | zero =>
    simp only [zstd_fse_step_to] at hres
    cases hres
  | succ f ih =>
    unfold zstd_fse_step_to at hres
    have hf_pos  := aIsFix_of_bounds pos  (by omega) (by omega)
    have hf_step := aIsFix_of_bounds step (by omega) (by omega)
    have hf_mask := aIsFix_of_bounds mask (by omega) (by omega)
    have hf_top  := aIsFix_of_bounds top  (by omega) (by omega)
    have hi_pos  := aIn61_of_bounds  pos  (by omega) (by omega)
    have hi_step := aIn61_of_bounds  step (by omega) (by omega)
    have hi_mask := aIn61_of_bounds  mask (by omega) (by omega)
    have hi_top  := aIn61_of_bounds  top  (by omega) (by omega)
    have hadd : aFxAdd (AVal.int (pos : Int)) (AVal.int (step : Int)) = AVal.int ((pos + step : Nat) : Int) := by
      simp only [aFxAdd, hf_pos, hf_step, Bool.and_self, ↓reduceIte]
      apply congrArg AVal.int
      unfold aFxAddInt
      rw [aFxWrap_eq_self pos (by omega) (by omega), aFxWrap_eq_self step (by omega) (by omega)]
      have : (pos : Int) + (step : Int) = ((pos + step : Nat) : Int) := by omega
      rw [this]; exact aFxWrap_eq_self _ (by omega) (by omega)
    have hf_add := aIsFix_of_bounds ((pos + step : Nat) : Int) (by omega) (by omega)
    have hand : aFxAnd (AVal.int ((pos + step : Nat) : Int)) (AVal.int (mask : Int)) =
                AVal.int (((pos + step) &&& mask : Nat) : Int) := by
      simp only [aFxAnd, hf_add, hf_mask, Bool.and_self, ↓reduceIte]
      exact congrArg AVal.int (aFxAndInt_nat (pos + step) mask (by omega) (by omega))
    let nxt := (pos + step) &&& mask
    have hnxt_le : nxt ≤ mask := Nat.and_le_right
    have hnxt_lt : nxt < 2 ^ 10 := by omega
    have hf_nxt := aIsFix_of_bounds (nxt : Int) (by omega) (by omega)
    simp only [aGuard, hi_pos, hi_step, hi_mask, hi_top, ↓reduceIte] at hres
    have hret := aRet61_eq_int_imp _ _ hres
    rw [hadd, hand] at hret
    have hle_eq : aFxLe (AVal.int (nxt : Int)) (AVal.int (top : Int)) =
                  aBool (decide ((nxt : Int) ≤ (top : Int))) := by
      simp only [aFxLe, hf_nxt, hf_top, Bool.and_self, ↓reduceIte]
    rw [hle_eq] at hret
    by_cases hle : (nxt : Int) ≤ (top : Int)
    · have hd : decide ((nxt : Int) ≤ (top : Int)) = true := decide_eq_true hle
      rw [hd] at hret
      simp only [aBool, aTruth, aTrue, ↓reduceIte] at hret
      have heq : (nxt : Int) = (res : Int) := aval_int_inj hret
      omega
    · have hd : decide ((nxt : Int) ≤ (top : Int)) = false := decide_eq_false hle
      rw [hd] at hret
      simp only [aBool, aTruth, Bool.false_eq_true, ↓reduceIte] at hret
      exact ih nxt hnxt_lt hret

/-- RFC 8878 Section 4.1.1 FSE transition entry `(nbBits, newStateBaseline)` for cursor `cur >= 1`
    in a table of size `2^lg` (`0 <= lg <= 9`). -/
def fseNbBits (lg cur : Nat) : Nat := lg - Nat.log2 cur

def fseBaseline (lg cur : Nat) : Nat := (cur <<< fseNbBits lg cur) - 2 ^ lg

/-- For EVERY FSE accuracy log `lg` and valid state cursor `1 <= cur < 2^lg`:
    1. `0 <= fseNbBits lg cur <= lg`,
    2. `cur * 2^(fseNbBits lg cur)` lies in `[2^lg, 2^(lg + 1))`, and
    3. for EVERY `bits < 2^(fseNbBits lg cur)`, the next FSE state `fseBaseline lg cur + bits`
       is strictly within `[0, 2^lg - 1]`, so table indexing can NEVER go out of bounds! -/
theorem fse_transition_state_in_bounds (lg cur bits : Nat)
    (hcur1 : 1 ≤ cur) (hcur_lt : cur < 2 ^ lg)
    (hbits : bits < 2 ^ fseNbBits lg cur) :
    fseNbBits lg cur ≤ lg ∧
    2 ^ lg ≤ cur * 2 ^ fseNbBits lg cur ∧
    fseBaseline lg cur + bits < 2 ^ lg := by
  have hlog_lt : Nat.log2 cur < lg := by
    have hnot : ¬(lg ≤ Nat.log2 cur) := fun hle => by
      have hpow : 2 ^ lg ≤ 2 ^ Nat.log2 cur := Nat.pow_le_pow_right (by decide) hle
      have hlb : 2 ^ Nat.log2 cur ≤ cur := Nat.log2_self_le (by omega)
      omega
    omega
  have hsum : Nat.log2 cur + fseNbBits lg cur = lg := by unfold fseNbBits; omega
  have hlb : 2 ^ Nat.log2 cur ≤ cur := Nat.log2_self_le (by omega)
  have hub : cur < 2 ^ (Nat.log2 cur + 1) := (Nat.log2_lt (by omega)).mp (Nat.lt_succ_self _)
  have hpow_lb : 2 ^ lg ≤ cur * 2 ^ fseNbBits lg cur := by
    calc 2 ^ lg = 2 ^ (Nat.log2 cur + fseNbBits lg cur) := by rw [hsum]
      _ = 2 ^ Nat.log2 cur * 2 ^ fseNbBits lg cur := Nat.pow_add 2 _ _
      _ ≤ cur * 2 ^ fseNbBits lg cur := Nat.mul_le_mul_right _ hlb
  have hpow_ub : (cur + 1) * 2 ^ fseNbBits lg cur ≤ 2 ^ (lg + 1) := by
    calc (cur + 1) * 2 ^ fseNbBits lg cur
        ≤ 2 ^ (Nat.log2 cur + 1) * 2 ^ fseNbBits lg cur := Nat.mul_le_mul_right _ hub
      _ = 2 ^ (Nat.log2 cur + 1 + fseNbBits lg cur) := (Nat.pow_add 2 _ _).symm
      _ = 2 ^ (lg + 1) := by congr 1; omega
  have hbase_eq : fseBaseline lg cur = cur * 2 ^ fseNbBits lg cur - 2 ^ lg := by
    unfold fseBaseline; rw [Nat.shiftLeft_eq]
  have h2pow : 2 ^ (lg + 1) = 2 ^ lg + 2 ^ lg := by rw [Nat.pow_succ]; omega
  refine ⟨by unfold fseNbBits; omega, hpow_lb, ?_⟩
  rw [hbase_eq]
  have : cur * 2 ^ fseNbBits lg cur + 2 ^ fseNbBits lg cur = (cur + 1) * 2 ^ fseNbBits lg cur := by
    rw [Nat.add_mul, Nat.one_mul]
  omega

/-! ## Section 6: Canonical Huffman Tables, Kraft Equality, Prefix-Freeness & `tab2` Exactness -/

/-- Weight-to-slot-width mapping from RFC 8878 Section 4.2.1: weight `0` is absent (`0` slots),
    weight `w >= 1` occupies `2^(w - 1)` table slots and has codeword bit-length `depth + 1 - w`. -/
def huffSlotWidth (w : Nat) : Nat := if w = 0 then 0 else 2 ^ (w - 1)

def huffCodeBits (depth w : Nat) : Nat := depth + 1 - w

/-- Sum of slot widths across a weight list. -/
def huffWeightSum : List Nat → Nat
  | [] => 0
  | w :: ws => huffSlotWidth w + huffWeightSum ws

private theorem pow2_of_and_pred_zero_aux (n : Nat) :
    ∀ g : Nat, g ≤ n → 0 < g → g &&& (g - 1) = 0 → ∃ k : Nat, g = 2 ^ k := by
  induction n with
  | zero => intro g hle hpos _; omega
  | succ n ih =>
    intro g hle hpos hand
    if hg1 : g = 1 then
      exact ⟨0, hg1⟩
    else if hev : g % 2 = 0 then
      let m := g / 2
      have hm_pos : 0 < m := by omega
      have hm_le : m ≤ n := by omega
      have hg_eq : g = 2 * m := by omega
      have hdiv : (g &&& (g - 1)) / 2 = m &&& (m - 1) := by
        rw [Nat.and_div_two_pow (n := 1)]
        have h1 : g / 2 ^ 1 = m := by omega
        have h2 : (g - 1) / 2 ^ 1 = m - 1 := by omega
        rw [h1, h2]
      have hmand : m &&& (m - 1) = 0 := by rw [← hdiv, hand]
      obtain ⟨k, hk⟩ := ih m hm_le hm_pos hmand
      exact ⟨k + 1, by rw [Nat.pow_succ]; omega⟩
    else
      let m := g / 2
      have hm_pos : 0 < m := by omega
      have hdiv : (g &&& (g - 1)) / 2 = m &&& m := by
        rw [Nat.and_div_two_pow (n := 1)]
        have h1 : g / 2 ^ 1 = m := by omega
        have h2 : (g - 1) / 2 ^ 1 = m := by omega
        rw [h1, h2]
      have hm0 : m &&& m = 0 := by rw [← hdiv, hand]
      rw [Nat.and_self] at hm0
      omega

private theorem pow2_of_and_pred_zero (g : Nat) (hpos : 0 < g)
    (hand : g &&& (g - 1) = 0) : ∃ k : Nat, g = 2 ^ k :=
  pow2_of_and_pred_zero_aux g g (Nat.le_refl g) hpos hand

/-- Production bridge for RFC 8878 Section 4.2.1 last-weight completion: whenever the extracted
    production predicate `zstd_huff_huff_gap_valid_p_typed rank1 gap` returns `true` for a weight
    list `ws` with `0 < huffWeightSum ws < 2^depth` (`1 <= depth <= 11`) and
    `gap = 2^depth - huffWeightSum ws`, then:
    1. `rank1 >= 2` and `rank1` is even (ensuring at least one sibling pair at max depth),
    2. `gap` is a genuine power of two `2^k` with `k < depth` (proved from `gap &&& (gap - 1) = 0`),
    3. setting `lastW = k + 1` satisfies `1 <= lastW <= depth`, and
    4. appending `lastW` achieves exact Kraft equality `huffWeightSum (ws ++ [lastW]) = 2^depth`. -/
theorem extracted_huff_gap_valid_kraft_complete (ws : List Nat) (depth rank1 : Nat)
    (_hd1 : 1 ≤ depth) (hd11 : depth ≤ 11)
    (hrank : rank1 < 2 ^ 30)
    (hsum_pos : 0 < huffWeightSum ws) (hsum_lt : huffWeightSum ws < 2 ^ depth)
    (hvalid : zstd_huff_huff_gap_valid_p_typed (rank1 : Int) ((2 ^ depth - huffWeightSum ws : Nat) : Int) = true) :
    2 ≤ rank1 ∧ rank1 % 2 = 0 ∧
    ∃ lastW : Nat, 1 ≤ lastW ∧ lastW ≤ depth ∧
      2 ^ (lastW - 1) = 2 ^ depth - huffWeightSum ws ∧
      huffWeightSum (ws ++ [lastW]) = 2 ^ depth := by
  let gap := 2 ^ depth - huffWeightSum ws
  have hpow_le : 2 ^ depth ≤ 2048 := Nat.pow_le_pow_right (by decide) hd11
  have hgap_pos : 0 < gap := by omega
  have hgap_lt : gap < 2048 := by omega
  unfold zstd_huff_huff_gap_valid_p_typed at hvalid
  have hr_w : aFxWrap (rank1 : Int) = (rank1 : Int) := aFxWrap_eq_self _ (by omega) (by omega)
  have hg_w : aFxWrap (gap : Int) = (gap : Int) := aFxWrap_eq_self _ (by omega) (by omega)
  have h2_w : aFxWrap 2 = 2 := aFxWrap_eq_self 2 (by omega) (by omega)
  have h0_w : aFxWrap 0 = 0 := aFxWrap_eq_self 0 (by omega) (by omega)
  have hr1_and : aFxAndInt (rank1 : Int) ((1 : Nat) : Int) = ((rank1 &&& 1 : Nat) : Int) :=
    aFxAndInt_nat rank1 1 (by omega) (by omega)
  have hgap_sub : aFxSubInt (gap : Int) ((1 : Nat) : Int) = ((gap - 1 : Nat) : Int) := by
    unfold aFxSubInt
    rw [hg_w, aFxWrap_eq_self ((1 : Nat) : Int) (by omega) (by omega)]
    have : (gap : Int) - ((1 : Nat) : Int) = ((gap - 1 : Nat) : Int) := by omega
    rw [this]; exact aFxWrap_eq_self ((gap - 1 : Nat) : Int) (by omega) (by omega)
  have hgap_and : aFxAndInt (gap : Int) ((gap - 1 : Nat) : Int) = ((gap &&& (gap - 1) : Nat) : Int) :=
    aFxAndInt_nat gap (gap - 1) (by omega) (by omega)
  change ((((decide (aFxWrap (rank1 : Int) ≥ aFxWrap 2) &&
             decide (aFxWrap (aFxAndInt (rank1 : Int) ((1 : Nat) : Int)) = aFxWrap 0)) &&
            decide (aFxWrap (gap : Int) > aFxWrap 0)) &&
           decide (aFxWrap (aFxAndInt (gap : Int) (aFxSubInt (gap : Int) ((1 : Nat) : Int))) = aFxWrap 0))) = true at hvalid
  rw [hr_w, hg_w, h2_w, h0_w, hr1_and, hgap_sub, hgap_and] at hvalid
  have hr1_w : aFxWrap ((rank1 &&& 1 : Nat) : Int) = ((rank1 &&& 1 : Nat) : Int) := by
    have : rank1 &&& 1 ≤ 1 := Nat.and_le_right
    exact aFxWrap_eq_self _ (by omega) (by omega)
  have hga_w : aFxWrap ((gap &&& (gap - 1) : Nat) : Int) = ((gap &&& (gap - 1) : Nat) : Int) := by
    have : gap &&& (gap - 1) ≤ gap := Nat.and_le_left
    exact aFxWrap_eq_self _ (by omega) (by omega)
  rw [hr1_w, hga_w] at hvalid
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hvalid
  have ⟨⟨⟨hr_ge2, hr_even_and⟩, _⟩, hga_zero⟩ := hvalid
  have hrank_even : rank1 % 2 = 0 := by
    have h1 : rank1 &&& 1 = 0 := by omega
    have hmod : rank1 &&& 1 = rank1 % 2 := Nat.and_two_pow_sub_one_eq_mod rank1 1
    omega
  have hand_zero : gap &&& (gap - 1) = 0 := by omega
  obtain ⟨k, hgap_pow⟩ := pow2_of_and_pred_zero gap hgap_pos hand_zero
  have hk_lt_depth : k < depth := by
    if hge : depth ≤ k then
      have hpow : 2 ^ depth ≤ 2 ^ k := Nat.pow_le_pow_right (by decide) hge
      omega
    else
      omega
  refine ⟨by omega, hrank_even, k + 1, by omega, by omega, ?_, ?_⟩
  · change 2 ^ k = gap; exact hgap_pow.symm
  · have happ : ∀ xs ys, huffWeightSum (xs ++ ys) = huffWeightSum xs + huffWeightSum ys := by
      intro xs ys
      induction xs with
      | nil => simp [huffWeightSum]
      | cons x xs ih => simp [huffWeightSum, ih, Nat.add_assoc]
    rw [happ, huffWeightSum, huffWeightSum, huffSlotWidth]
    have hne : k + 1 ≠ 0 := by omega
    simp only [hne, ↓reduceIte, Nat.add_sub_cancel, Nat.add_zero]
    omega

/-- Canonical Huffman table layout over a weight list: assigns each nonzero symbol `i` with
    weight `w_i` its contiguous slot interval `[start_i, start_i + 2^(w_i - 1))` ordered by
    ascending weight (matching `count-ranks` + `rank-starts` + `fill-canonical` in `lib/zstd_huff.aln`). -/
def canonicalSlotsOfRank (ws : List Nat) (w : Nat) : Nat :=
  ws.foldl (fun acc x => if x = w then acc + huffSlotWidth w else acc) 0

def rankStart (ws : List Nat) : Nat → Nat
  | 0 => 0
  | w + 1 => rankStart ws w + canonicalSlotsOfRank ws w

/-- Rank starts are monotone non-decreasing, and each rank `w` occupies the exact disjoint slice
    `[rankStart ws w, rankStart ws (w + 1))`. -/
theorem canonical_ranks_disjoint (ws : List Nat) (w1 w2 idx : Nat) (hlt : w1 < w2)
    (h1 : rankStart ws w1 ≤ idx ∧ idx < rankStart ws (w1 + 1))
    (h2 : rankStart ws w2 ≤ idx ∧ idx < rankStart ws (w2 + 1)) :
    False := by
  have hmono : ∀ a b, a ≤ b → rankStart ws a ≤ rankStart ws b := by
    intro a b hab
    induction b with
    | zero =>
      have : a = 0 := by omega
      subst this; exact Nat.le_refl _
    | succ b ih =>
      by_cases h : a ≤ b
      · exact Nat.le_trans (ih h) (Nat.le_add_right _ _)
      · have : a = b + 1 := by omega
        subst this; exact Nat.le_refl _
  have hle : rankStart ws (w1 + 1) ≤ rankStart ws w2 := hmono (w1 + 1) w2 hlt
  omega

/-- Within a single canonical Huffman table of depth `1 <= depth <= 11`, every slot `idx < 2^depth`
    represents the `depth`-bit prefix `idx`. If two codewords `(p1, len1)` and `(p2, len2)` have
    disjoint filled slot intervals `[p1 * 2^(depth - len1), (p1 + 1) * 2^(depth - len1))` and
    `[p2 * 2^(depth - len2), (p2 + 1) * 2^(depth - len2))`, then NEITHER codeword is a prefix of
    the other! -/
theorem disjoint_slots_implies_prefix_free (depth p1 len1 p2 len2 : Nat)
    (hl1 : len1 ≤ depth) (hl2 : len2 ≤ depth) (hle : len1 ≤ len2)
    (hdisj : (p1 + 1) * 2 ^ (depth - len1) ≤ p2 * 2 ^ (depth - len2) ∨
             (p2 + 1) * 2 ^ (depth - len2) ≤ p1 * 2 ^ (depth - len1)) :
    p2 / 2 ^ (len2 - len1) ≠ p1 := by
  intro heq
  have hpow : 2 ^ (depth - len1) = 2 ^ (len2 - len1) * 2 ^ (depth - len2) := by
    rw [← Nat.pow_add]; congr 1; omega
  have hdiv_lb : p1 * 2 ^ (len2 - len1) ≤ p2 := by
    rw [← heq]; exact Nat.div_mul_le_self p2 (2 ^ (len2 - len1))
  have hdiv_ub : p2 + 1 ≤ (p1 + 1) * 2 ^ (len2 - len1) := by
    have hpos : 0 < 2 ^ (len2 - len1) := Nat.two_pow_pos _
    have hlt : p2 < (p1 + 1) * 2 ^ (len2 - len1) := by
      have := Nat.lt_div_mul_add (a := p2) hpos
      rw [heq] at this
      have : p1 * 2 ^ (len2 - len1) + 2 ^ (len2 - len1) = (p1 + 1) * 2 ^ (len2 - len1) := by
        rw [Nat.add_mul, Nat.one_mul]
      omega
    omega
  have hlo : p1 * 2 ^ (depth - len1) ≤ p2 * 2 ^ (depth - len2) := by
    calc p1 * 2 ^ (depth - len1)
        = p1 * (2 ^ (len2 - len1) * 2 ^ (depth - len2)) := by rw [hpow]
      _ = (p1 * 2 ^ (len2 - len1)) * 2 ^ (depth - len2) := (Nat.mul_assoc _ _ _).symm
      _ ≤ p2 * 2 ^ (depth - len2) := Nat.mul_le_mul_right _ hdiv_lb
  have hhi : (p2 + 1) * 2 ^ (depth - len2) ≤ (p1 + 1) * 2 ^ (depth - len1) := by
    calc (p2 + 1) * 2 ^ (depth - len2)
        ≤ ((p1 + 1) * 2 ^ (len2 - len1)) * 2 ^ (depth - len2) := Nat.mul_le_mul_right _ hdiv_ub
      _ = (p1 + 1) * (2 ^ (len2 - len1) * 2 ^ (depth - len2)) := Nat.mul_assoc _ _ _
      _ = (p1 + 1) * 2 ^ (depth - len1) := by rw [← hpow]
  have hpos2 : 0 < 2 ^ (depth - len2) := Nat.two_pow_pos _
  rcases hdisj with hA | hB
  · have : (p2 + 1) * 2 ^ (depth - len2) ≤ p2 * 2 ^ (depth - len2) := Nat.le_trans hhi hA
    rw [Nat.add_mul, Nat.one_mul] at this
    omega
  · have : (p2 + 1) * 2 ^ (depth - len2) ≤ p2 * 2 ^ (depth - len2) := Nat.le_trans hB hlo
    rw [Nat.add_mul, Nat.one_mul] at this
    omega

private theorem fdiv_pos_eq_ediv (x : Int) (d : Nat) (hd : 0 < d) :
    Int.fdiv x (d : Int) = x / (d : Int) := by
  have h : (0 : Int) ≤ (d : Int) ∨ (d : Int) ∣ x := Or.inl (by omega)
  rw [Int.fdiv_eq_ediv]; simp only [h, ↓reduceIte]; omega

private theorem pow2_14_eq : (2 : Nat) ^ 14 = 16384 := by
  have h10 : (2 : Nat) ^ 10 = 1024 := rfl
  have h4 : (2 : Nat) ^ 4 = 16 := rfl
  rw [show (14 : Nat) = 10 + 4 from rfl, Nat.pow_add, h10, h4]

private theorem pow2_22_eq : (2 : Nat) ^ 22 = 4194304 := by
  have h10 : (2 : Nat) ^ 10 = 1024 := rfl
  have h2 : (2 : Nat) ^ 2 = 4 := rfl
  rw [show (22 : Nat) = 10 + 10 + 2 from rfl, Nat.pow_add, Nat.pow_add, h10, h2]

private theorem pow2_30_eq : (2 : Nat) ^ 30 = 1073741824 := by
  have h10 : (2 : Nat) ^ 10 = 1024 := rfl
  rw [show (30 : Nat) = 10 + 10 + 10 from rfl, Nat.pow_add, Nat.pow_add, h10]

private theorem pow2_31_eq : (2 : Nat) ^ 31 = 2147483648 := by
  rw [show (31 : Nat) = 30 + 1 from rfl, Nat.pow_add, pow2_30_eq]

private theorem pow2_60_eq : (2 : Nat) ^ 60 = 1152921504606846976 := by
  rw [show (60 : Nat) = 30 + 30 from rfl, Nat.pow_add, pow2_30_eq]

private theorem pow2_61_eq : (2 : Nat) ^ 61 = 2305843009213693952 := by
  rw [show (61 : Nat) = 30 + 31 from rfl, Nat.pow_add, pow2_30_eq, pow2_31_eq]

/-- Helper: bitwise OR of a high multiple of `2^k` (`h * 2^k`) with `lo < 2^k` equals addition. -/
private theorem hi_mul_or_add (lo h k : Nat) (hlo : lo < 2 ^ k) :
    (h * 2 ^ k) ||| lo = h * 2 ^ k + lo := by
  rw [Nat.or_comm]
  have h1 := pack_or_add lo h k hlo
  rw [Nat.shiftLeft_eq] at h1
  omega

private theorem aFxAndInt_pow2_sub_one (x : Int) (m k : Nat) (hm : m = 2 ^ k - 1) (hk : k ≤ 8) :
    aFxAndInt x (m : Int) = x % ((2 ^ k : Nat) : Int) := by
  have h2k_pos : 0 < 2 ^ k := Nat.two_pow_pos k
  have h2k_le : 2 ^ k ≤ 256 := Nat.pow_le_pow_right (by omega) hk
  have hmod_m : Int.emod (m : Int) aFxModVal = (m : Int) :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  have hxmod_nonneg : 0 ≤ Int.emod x aFxModVal := Int.emod_nonneg x (by unfold aFxModVal; omega)
  have htoNat : (Int.emod x aFxModVal).toNat &&& m = (Int.emod x aFxModVal).toNat % (2 ^ k) := by
    rw [hm]; exact Nat.and_two_pow_sub_one_eq_mod _ k
  have hdvd : ((2 ^ k : Nat) : Int) ∣ aFxModVal := by
    have h1 : (2 ^ k : Nat) ∣ 2 ^ 61 := Nat.pow_dvd_pow 2 (by omega)
    have h2 : aFxModVal = ((2 ^ 61 : Nat) : Int) := by rw [pow2_61_eq]; rfl
    rw [h2]; exact Int.ofNat_dvd.mpr h1
  have hrem_eq : Int.ofNat ((Int.emod x aFxModVal).toNat % (2 ^ k)) =
      x % ((2 ^ k : Nat) : Int) := by
    change (((Int.emod x aFxModVal).toNat % (2 ^ k) : Nat) : Int) = _
    rw [Int.natCast_emod, Int.toNat_of_nonneg hxmod_nonneg]
    exact Int.emod_emod_of_dvd x hdvd
  unfold aFxAndInt
  rw [hmod_m, Int.toNat_natCast, htoNat, hrem_eq]
  have hrem_lo : 0 ≤ x % ((2 ^ k : Nat) : Int) := Int.emod_nonneg x (by omega)
  have hrem_hi : x % ((2 ^ k : Nat) : Int) < ((2 ^ k : Nat) : Int) := Int.emod_lt_of_pos x (by omega)
  exact aFxWrap_eq_self _ (by omega) (by omega)

private theorem aFxShrInt_i32_ediv (x : Int) (s d : Nat)
    (hx1 : -2147483648 ≤ x) (hx2 : x < 2147483648) (hs : s ≤ 30) (hd : 2 ^ s = d) :
    aFxShrInt x (s : Int) = x / (d : Int) := by
  subst hd
  unfold aFxShrInt
  rw [aFxWrap_eq_self x (by omega) (by omega),
      aFxWrap_eq_self (s : Int) (by omega) (by omega)]
  have hms : (Int.emod (s : Int) 64).toNat = s := by
    change ((s : Int) % 64).toNat = s
    rw [Int.emod_eq_of_lt (by omega) (by omega)]; exact Int.toNat_natCast s
  rw [hms]
  dsimp only
  have h2pos : 0 < 2 ^ s := Nat.two_pow_pos s
  have h2p : (0 : Int) < ((2 ^ s : Nat) : Int) := by omega
  have h2ge1 : (1 : Int) ≤ ((2 ^ s : Nat) : Int) := by omega
  have h2cast : ((2 : Int) ^ s) = ((2 ^ s : Nat) : Int) := by simp
  rw [h2cast, fdiv_pos_eq_ediv x (2 ^ s) h2pos]
  have hfd_lo : -2147483648 ≤ x / ((2 ^ s : Nat) : Int) := by
    rw [Int.le_ediv_iff_mul_le h2p]
    have hmul : (2147483648 : Int) * 1 ≤ (2147483648 : Int) * ((2 ^ s : Nat) : Int) :=
      Int.mul_le_mul_of_nonneg_left h2ge1 (by omega)
    omega
  have hfd_hi : x / ((2 ^ s : Nat) : Int) < 2147483648 := by
    rw [Int.ediv_lt_iff_lt_mul h2p]
    have hmul : (2147483648 : Int) * 1 ≤ (2147483648 : Int) * ((2 ^ s : Nat) : Int) :=
      Int.mul_le_mul_of_nonneg_left h2ge1 (by omega)
    omega
  exact aFxWrap_eq_self _ (by omega) (by omega)

private theorem tab3_fields_exact (nb s1 s2 s3 nbytes : Nat) (raw : Int)
    (hnb : nb ≤ 11) (hs1 : s1 < 256) (hs2 : s2 < 256) (hs3 : s3 < 256)
    (hr1 : -2147483648 ≤ raw) (hr2 : raw < 2147483648)
    (hcases :
      (raw = ((nb + s1 * 64 + s2 * 16384 + s3 * 4194304 + 1073741824 : Nat) : Int) ∧ nbytes = 1) ∨
      (raw = ((nb + s1 * 64 + s2 * 16384 + s3 * 4194304 : Nat) : Int) - 2147483648 ∧ nbytes = 2) ∨
      (raw = ((nb + s1 * 64 + s2 * 16384 + s3 * 4194304 : Nat) : Int) - 1073741824 ∧ nbytes = 3)) :
    aFxAndInt raw 63 = (nb : Int) ∧
    aFxAndInt (aFxShrInt raw 6) 255 = (s1 : Int) ∧
    aFxAndInt (aFxShrInt raw 14) 255 = (s2 : Int) ∧
    aFxAndInt (aFxShrInt raw 22) 255 = (s3 : Int) ∧
    aFxAndInt (aFxShrInt raw 30) 3 = (nbytes : Int) := by
  rw [show aFxAndInt raw 63 = raw % 64 from aFxAndInt_pow2_sub_one raw 63 6 rfl (by omega),
      show aFxShrInt raw 6 = raw / 64 from aFxShrInt_i32_ediv raw 6 64 hr1 hr2 (by omega) rfl,
      show aFxShrInt raw 14 = raw / 16384 from aFxShrInt_i32_ediv raw 14 16384 hr1 hr2 (by omega) pow2_14_eq,
      show aFxShrInt raw 22 = raw / 4194304 from aFxShrInt_i32_ediv raw 22 4194304 hr1 hr2 (by omega) pow2_22_eq,
      show aFxShrInt raw 30 = raw / 1073741824 from aFxShrInt_i32_ediv raw 30 1073741824 hr1 hr2 (by omega) pow2_30_eq,
      show aFxAndInt (raw / 64) 255 = (raw / 64) % 256 from aFxAndInt_pow2_sub_one _ 255 8 rfl (by omega),
      show aFxAndInt (raw / 16384) 255 = (raw / 16384) % 256 from aFxAndInt_pow2_sub_one _ 255 8 rfl (by omega),
      show aFxAndInt (raw / 4194304) 255 = (raw / 4194304) % 256 from aFxAndInt_pow2_sub_one _ 255 8 rfl (by omega),
      show aFxAndInt (raw / 1073741824) 3 = (raw / 1073741824) % 4 from aFxAndInt_pow2_sub_one _ 3 2 rfl (by omega)]
  rcases hcases with ⟨hraw, hny⟩ | ⟨hraw, hny⟩ | ⟨hraw, hny⟩ <;> (subst hraw; subst hny; refine ⟨?_, ?_, ?_, ?_, ?_⟩ <;> omega)

private theorem aFxOrInt_hi_neg (lo hi hiMod : Nat) (hneg : Int)
    (hlo : lo < 1073741824)
    (hme : Int.emod hneg aFxModVal = ((hi * 1073741824 : Nat) : Int))
    (hhi : hi * 1073741824 = hiMod)
    (hge_base : 1152921504606846976 ≤ hiMod)
    (hlt_base : hiMod + 1073741824 ≤ 2305843009213693952) :
    aFxOrInt hneg (lo : Int) = ((hiMod + lo : Nat) : Int) - 2305843009213693952 := by
  unfold aFxOrInt
  have hmlo : Int.emod (lo : Int) aFxModVal = (lo : Int) :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  rw [hme, hmlo, Int.toNat_natCast, Int.toNat_natCast]
  have hor_nat := hi_mul_or_add lo hi 30 (by rw [pow2_30_eq]; omega)
  rw [pow2_30_eq] at hor_nat
  rw [hor_nat, hhi]
  unfold aFxWrap aFxHalf aFxModVal
  have hge : (1152921504606846976 : Int) ≤ ((hiMod + lo : Nat) : Int) := by omega
  have hlt : ((hiMod + lo : Nat) : Int) < 2305843009213693952 := by omega
  have hmod : (Int.ofNat (hiMod + lo)).emod 2305843009213693952 = ((hiMod + lo : Nat) : Int) :=
    Int.emod_eq_of_lt (Int.natCast_nonneg _) hlt
  dsimp only
  rw [hmod]; simp only [hge, ↓reduceIte]

private theorem aFxOrInt_neg_2G (lo : Nat) (hlo : lo < 1073741824) :
    aFxOrInt (-2147483648 : Int) (lo : Int) = (lo : Int) - 2147483648 := by
  have h := aFxOrInt_hi_neg lo 2147483646 2305843007066210304 (-2147483648) hlo rfl rfl (by omega) (by omega)
  omega

private theorem aFxOrInt_neg_1G (lo : Nat) (hlo : lo < 1073741824) :
    aFxOrInt (-1073741824 : Int) (lo : Int) = (lo : Int) - 1073741824 := by
  have h := aFxOrInt_hi_neg lo 2147483647 2305843008139952128 (-1073741824) hlo rfl rfl (by omega) (by omega)
  omega

/-- Production bridge for live `pack-tab3-word` (`lib/zstd_huff.aln`, called at all 5 arms of
    `build-tab3-loop`): proves exact signed `i32` bounds, exact 1/2/3-symbol signed values,
    zero bits `[5..4]` (`aFxAndInt raw 63 = nb`, justifying shift-without-mask `(u64-shl b (u64 e))`),
    exact little-endian symbol bytes `s1`/`s2`/`s3` at bit offsets `6`/`14`/`22`, and exact
    arithmetic-right-shift `nbBytes` recovery `aFxAndInt (aFxShrInt raw 30) 3 = nbytes`. -/
theorem extracted_pack_tab3_word_sound (nb s1 s2 s3 nbytes : Nat)
    (hnb_lo : 1 ≤ nb) (hnb_hi : nb ≤ 11)
    (hs1 : s1 < 256) (hs2 : s2 < 256) (hs3 : s3 < 256)
    (hny_lo : 1 ≤ nbytes) (hny_hi : nbytes ≤ 3)
    (h1z : nbytes = 1 → s2 = 0 ∧ s3 = 0)
    (h2z : nbytes = 2 → s3 = 0) :
    let raw := zstd_huff_pack_tab3_word_typed (nb : Int) (s1 : Int) (s2 : Int) (s3 : Int) (nbytes : Int)
    let lo := nb + s1 * 64 + s2 * 16384 + s3 * 4194304
    (-2147483648 : Int) ≤ raw ∧ raw < 2147483648 ∧
    (nbytes = 1 → raw = ((lo + 1073741824 : Nat) : Int)) ∧
    (nbytes = 2 → raw = (lo : Int) - 2147483648) ∧
    (nbytes = 3 → raw = (lo : Int) - 1073741824) ∧
    aFxAndInt raw 63 = (nb : Int) ∧
    aFxAndInt (aFxShrInt raw 6) 255 = (s1 : Int) ∧
    aFxAndInt (aFxShrInt raw 14) 255 = (s2 : Int) ∧
    aFxAndInt (aFxShrInt raw 22) 255 = (s3 : Int) ∧
    aFxAndInt (aFxShrInt raw 30) 3 = (nbytes : Int) := by
  have hlo1 : (s1 * 64) ||| nb = nb + s1 * 64 := by
    have h := hi_mul_or_add nb s1 6 (by omega)
    rw [show (2 : Nat) ^ 6 = 64 from rfl] at h; rw [h]; exact Nat.add_comm _ _
  have hlo2 : (s2 * 16384) ||| (nb + s1 * 64) = nb + s1 * 64 + s2 * 16384 := by
    have h := hi_mul_or_add (nb + s1 * 64) s2 14 (by rw [pow2_14_eq]; omega)
    rw [pow2_14_eq] at h; rw [h]; exact Nat.add_comm _ _
  have hlo3 : (s3 * 4194304) ||| (nb + s1 * 64 + s2 * 16384) =
      nb + s1 * 64 + s2 * 16384 + s3 * 4194304 := by
    have h := hi_mul_or_add (nb + s1 * 64 + s2 * 16384) s3 22 (by rw [pow2_22_eq]; omega)
    rw [pow2_22_eq] at h; rw [h]; exact Nat.add_comm _ _
  have hs1sh : aFxShlInt (s1 : Int) 6 = ((s1 * 64 : Nat) : Int) := by
    change aFxShlInt (s1 : Int) ((6 : Nat) : Int) = _
    rw [aFxShlInt_nat s1 6 (by rw [pow2_60_eq]; omega) (by omega) (by rw [pow2_60_eq]; omega), Nat.shiftLeft_eq]
  have hs2sh : aFxShlInt (s2 : Int) 14 = ((s2 * 16384 : Nat) : Int) := by
    change aFxShlInt (s2 : Int) ((14 : Nat) : Int) = _
    rw [aFxShlInt_nat s2 14 (by rw [pow2_60_eq]; omega) (by omega) (by rw [pow2_14_eq, pow2_60_eq]; omega), Nat.shiftLeft_eq, pow2_14_eq]
  have hs3sh : aFxShlInt (s3 : Int) 22 = ((s3 * 4194304 : Nat) : Int) := by
    change aFxShlInt (s3 : Int) ((22 : Nat) : Int) = _
    rw [aFxShlInt_nat s3 22 (by rw [pow2_60_eq]; omega) (by omega) (by rw [pow2_22_eq, pow2_60_eq]; omega), Nat.shiftLeft_eq, pow2_22_eq]
  have hor1 : aFxOrInt ((s1 * 64 : Nat) : Int) (nb : Int) = ((nb + s1 * 64 : Nat) : Int) := by
    rw [aFxOrInt_nat _ _ (by rw [pow2_60_eq]; omega) (by rw [pow2_60_eq]; omega), hlo1]
  have hor2 : aFxOrInt ((s2 * 16384 : Nat) : Int) ((nb + s1 * 64 : Nat) : Int) =
      ((nb + s1 * 64 + s2 * 16384 : Nat) : Int) := by
    rw [aFxOrInt_nat _ _ (by rw [pow2_60_eq]; omega) (by rw [pow2_60_eq]; omega), hlo2]
  have hor3 : aFxOrInt ((s3 * 4194304 : Nat) : Int) ((nb + s1 * 64 + s2 * 16384 : Nat) : Int) =
      ((nb + s1 * 64 + s2 * 16384 + s3 * 4194304 : Nat) : Int) := by
    rw [aFxOrInt_nat _ _ (by rw [pow2_60_eq]; omega) (by rw [pow2_60_eq]; omega), hlo3]
  have hmain : ∀ (raw : Int),
      raw = zstd_huff_pack_tab3_word_typed (nb : Int) (s1 : Int) (s2 : Int) (s3 : Int) (nbytes : Int) →
      (-2147483648 : Int) ≤ raw ∧ raw < 2147483648 ∧
      (nbytes = 1 → raw = ((nb + s1 * 64 + s2 * 16384 + s3 * 4194304 + 1073741824 : Nat) : Int)) ∧
      (nbytes = 2 → raw = ((nb + s1 * 64 + s2 * 16384 + s3 * 4194304 : Nat) : Int) - 2147483648) ∧
      (nbytes = 3 → raw = ((nb + s1 * 64 + s2 * 16384 + s3 * 4194304 : Nat) : Int) - 1073741824) ∧
      aFxAndInt raw 63 = (nb : Int) ∧
      aFxAndInt (aFxShrInt raw 6) 255 = (s1 : Int) ∧
      aFxAndInt (aFxShrInt raw 14) 255 = (s2 : Int) ∧
      aFxAndInt (aFxShrInt raw 22) 255 = (s3 : Int) ∧
      aFxAndInt (aFxShrInt raw 30) 3 = (nbytes : Int) := by
    intro raw hraw_def
    have hny_cases : nbytes = 1 ∨ nbytes = 2 ∨ nbytes = 3 := by omega
    rcases hny_cases with h1 | h2 | h3
    · subst h1
      have ⟨hs2z, hs3z⟩ := h1z rfl
      subst hs2z; subst hs3z
      have hraw : raw = ((nb + s1 * 64 + 1073741824 : Nat) : Int) := by
        rw [hraw_def]; unfold zstd_huff_pack_tab3_word_typed
        have heq1 : aFxWrap ((1 : Nat) : Int) = aFxWrap 1 := rfl
        simp only [heq1, ↓reduceDIte]
        rw [hs1sh, hor1]
        change aFxOrInt ((1073741824 : Nat) : Int) ((nb + s1 * 64 : Nat) : Int) = _
        rw [aFxOrInt_nat _ _ (by rw [pow2_60_eq]; omega) (by rw [pow2_60_eq]; omega)]
        have hhi := hi_mul_or_add (nb + s1 * 64) 1 30 (by rw [pow2_30_eq]; omega)
        rw [pow2_30_eq, Nat.one_mul] at hhi
        rw [hhi, Nat.add_comm]
      clear hraw_def hlo1 hlo2 hlo3 hs1sh hs2sh hs3sh hor1 hor2 hor3 h1z h2z
      have hr1 : (-2147483648 : Int) ≤ raw := by rw [hraw]; omega
      have hr2 : raw < 2147483648 := by rw [hraw]; omega
      have hreq : raw = ((nb + s1 * 64 + 0 * 16384 + 0 * 4194304 + 1073741824 : Nat) : Int) := by
        simpa using hraw
      have hf := tab3_fields_exact nb s1 0 0 1 raw hnb_hi hs1 (Nat.zero_lt_succ 255) (Nat.zero_lt_succ 255) hr1 hr2 (Or.inl ⟨hreq, rfl⟩)
      exact ⟨hr1, hr2, fun _ => hreq, fun h => absurd h (by decide), fun h => absurd h (by decide), hf.1, hf.2.1, hf.2.2.1, hf.2.2.2.1, hf.2.2.2.2⟩
    · subst h2
      have hs3z := h2z rfl
      subst hs3z
      have hsub : aFxSubInt ((2 : Nat) : Int) 4 = (-2 : Int) := rfl
      have hsh30 : aFxShlInt (-2 : Int) 30 = (-2147483648 : Int) := rfl
      have hraw : raw = ((nb + s1 * 64 + s2 * 16384 : Nat) : Int) - 2147483648 := by
        rw [hraw_def]; unfold zstd_huff_pack_tab3_word_typed
        have hne : ¬ (aFxWrap ((2 : Nat) : Int) = aFxWrap 1) := by
          rw [show aFxWrap ((2 : Nat) : Int) = 2 from rfl, show aFxWrap 1 = 1 from rfl]; omega
        simp only [hne, ↓reduceDIte]
        rw [hsub, hsh30, hs1sh, hor1, hs2sh, hor2, hs3sh, hor3,
            aFxOrInt_neg_2G _ (by clear hraw_def hsub hsh30 hne hlo1 hlo2 hlo3 hs1sh hs2sh hs3sh hor1 hor2 hor3; omega)]
        omega
      clear hraw_def hsub hsh30 hlo1 hlo2 hlo3 hs1sh hs2sh hs3sh hor1 hor2 hor3 h1z h2z
      have hr1 : (-2147483648 : Int) ≤ raw := by rw [hraw]; omega
      have hr2 : raw < 2147483648 := by rw [hraw]; omega
      have hreq : raw = ((nb + s1 * 64 + s2 * 16384 + 0 * 4194304 : Nat) : Int) - 2147483648 := by
        simpa using hraw
      have hf := tab3_fields_exact nb s1 s2 0 2 raw hnb_hi hs1 hs2 (Nat.zero_lt_succ 255) hr1 hr2 (Or.inr (Or.inl ⟨hreq, rfl⟩))
      exact ⟨hr1, hr2, fun h => absurd h (by decide), fun _ => hreq, fun h => absurd h (by decide), hf.1, hf.2.1, hf.2.2.1, hf.2.2.2.1, hf.2.2.2.2⟩
    · subst h3
      have hsub : aFxSubInt ((3 : Nat) : Int) 4 = (-1 : Int) := rfl
      have hsh30 : aFxShlInt (-1 : Int) 30 = (-1073741824 : Int) := rfl
      have hraw : raw = ((nb + s1 * 64 + s2 * 16384 + s3 * 4194304 : Nat) : Int) - 1073741824 := by
        rw [hraw_def]; unfold zstd_huff_pack_tab3_word_typed
        have hne : ¬ (aFxWrap ((3 : Nat) : Int) = aFxWrap 1) := by
          rw [show aFxWrap ((3 : Nat) : Int) = 3 from rfl, show aFxWrap 1 = 1 from rfl]; omega
        simp only [hne, ↓reduceDIte]
        rw [hsub, hsh30, hs1sh, hor1, hs2sh, hor2, hs3sh, hor3,
            aFxOrInt_neg_1G _ (by clear hraw_def hsub hsh30 hne hlo1 hlo2 hlo3 hs1sh hs2sh hs3sh hor1 hor2 hor3; omega)]
      clear hraw_def hsub hsh30 hlo1 hlo2 hlo3 hs1sh hs2sh hs3sh hor1 hor2 hor3 h1z h2z
      have hr1 : (-2147483648 : Int) ≤ raw := by rw [hraw]; omega
      have hr2 : raw < 2147483648 := by rw [hraw]; omega
      have hf := tab3_fields_exact nb s1 s2 s3 3 raw hnb_hi hs1 hs2 hs3 hr1 hr2 (Or.inr (Or.inr ⟨hraw, rfl⟩))
      exact ⟨hr1, hr2, fun h => absurd h (by decide), fun h => absurd h (by decide), fun _ => hraw, hf.1, hf.2.1, hf.2.2.1, hf.2.2.2.1, hf.2.2.2.2⟩
  exact hmain _ rfl

/-- Exact specification of the 3-symbol 32-bit lookup word built by `build-tab3-loop`
    (`lib/zstd_huff.aln`) for 11-bit prefix `k < 2048` from a single-symbol table `tab` of
    depth `1 <= depth <= 11` (`sh = 11 - depth`, `sym = e >>> 8`, `w = e &&& 15`),
    bridged directly to live `zstd_huff_pack_tab3_word_typed`. -/
def packTab3Slot (tab : Nat → Nat) (sh k : Nat) : Int :=
  let e1 := tab (k >>> sh)
  let w1 := e1 &&& 15
  let s1 := e1 >>> 8
  if w1 ≥ 11 then
    zstd_huff_pack_tab3_word_typed (w1 : Int) (s1 : Int) 0 0 1
  else
    let e2 := tab (((k <<< w1) &&& 2047) >>> sh)
    let w2 := e2 &&& 15
    let s2 := e2 >>> 8
    let tot2 := w1 + w2
    if tot2 > 11 then
      zstd_huff_pack_tab3_word_typed (w1 : Int) (s1 : Int) 0 0 1
    else if tot2 = 11 then
      zstd_huff_pack_tab3_word_typed 11 (s1 : Int) (s2 : Int) 0 2
    else
      let e3 := tab (((k <<< tot2) &&& 2047) >>> sh)
      let w3 := e3 &&& 15
      let s3 := e3 >>> 8
      let tot3 := tot2 + w3
      if tot3 > 11 then
        zstd_huff_pack_tab3_word_typed (tot2 : Int) (s1 : Int) (s2 : Int) 0 2
      else
        zstd_huff_pack_tab3_word_typed (tot3 : Int) (s1 : Int) (s2 : Int) (s3 : Int) 3

/-- Unpacked 1-, 2-, or 3-symbol decode semantics of `packTab3Slot` on any 11-bit prefix `k < 2048`
    over a valid depth-`1..11` single-symbol Huffman table `tab`: all table lookups stay strictly
    in bounds `< 2^depth`, the resulting word fits losslessly in signed `i32`, and every bitfield
    matches `extracted_pack_tab3_word_sound` across all three multi-symbol cases. -/
theorem pack_tab3_slot_exact (tab : Nat → Nat) (depth k : Nat)
    (hd1 : 1 ≤ depth) (hd11 : depth ≤ 11) (hk : k < 2048)
    (hvalid : ∀ idx < 2 ^ depth,
      let e := tab idx
      (e >>> 8) < 256 ∧ 1 ≤ (e &&& 15) ∧ (e &&& 15) ≤ depth) :
    let sh := 11 - depth
    let e1 := tab (k >>> sh)
    let w1 := e1 &&& 15
    let s1 := e1 >>> 8
    let e2 := tab (((k <<< w1) &&& 2047) >>> sh)
    let w2 := e2 &&& 15
    let s2 := e2 >>> 8
    let e3 := tab (((k <<< (w1 + w2)) &&& 2047) >>> sh)
    let w3 := e3 &&& 15
    let s3 := e3 >>> 8
    let slot := packTab3Slot tab sh k
    (-2147483648 : Int) ≤ slot ∧ slot < 2147483648 ∧
    aFxAndInt (aFxShrInt slot 6) 255 = (s1 : Int) ∧
    (w1 + w2 > 11 → aFxAndInt slot 63 = (w1 : Int) ∧ aFxAndInt (aFxShrInt slot 30) 3 = 1) ∧
    (w1 + w2 ≤ 11 ∧ w1 + w2 + w3 > 11 →
      aFxAndInt slot 63 = ((w1 + w2 : Nat) : Int) ∧
      aFxAndInt (aFxShrInt slot 14) 255 = (s2 : Int) ∧
      aFxAndInt (aFxShrInt slot 30) 3 = 2) ∧
    (w1 + w2 + w3 ≤ 11 →
      aFxAndInt slot 63 = ((w1 + w2 + w3 : Nat) : Int) ∧
      aFxAndInt (aFxShrInt slot 14) 255 = (s2 : Int) ∧
      aFxAndInt (aFxShrInt slot 22) 255 = (s3 : Int) ∧
      aFxAndInt (aFxShrInt slot 30) 3 = 3) := by
  intro sh e1 w1 s1 e2 w2 s2 e3 w3 s3
  dsimp only
  have hsh_pow : 2 ^ sh * 2 ^ depth = 2048 := by
    rw [← Nat.pow_add]; have : sh + depth = 11 := by omega
    rw [this]
  have hidx1 : k >>> sh < 2 ^ depth := by
    rw [Nat.shiftRight_eq_div_pow]
    exact Nat.div_lt_of_lt_mul (by rw [hsh_pow]; exact hk)
  have hidx_mask : ∀ x, (x &&& 2047) >>> sh < 2 ^ depth := by
    intro x
    have hlt2048 : x &&& 2047 < 2048 := by
      have : x &&& (2 ^ 11 - 1) = x % 2 ^ 11 := Nat.and_two_pow_sub_one_eq_mod x 11
      change x &&& (2 ^ 11 - 1) < 2048
      rw [this]; exact Nat.mod_lt _ (by decide)
    rw [Nat.shiftRight_eq_div_pow]
    exact Nat.div_lt_of_lt_mul (by rw [hsh_pow]; exact hlt2048)
  have ⟨hs1, hw1_lo, hw1_hi⟩ := hvalid _ hidx1
  have ⟨hs2, hw2_lo, hw2_hi⟩ := hvalid _ (hidx_mask (k <<< w1))
  have ⟨hs3, hw3_lo, hw3_hi⟩ := hvalid _ (hidx_mask (k <<< (w1 + w2)))
  have hw1_lo' : 1 ≤ w1 := hw1_lo
  have hw2_lo' : 1 ≤ w2 := hw2_lo
  have hw3_lo' : 1 ≤ w3 := hw3_lo
  have hw1_11 : w1 ≤ 11 := Nat.le_trans hw1_hi hd11
  have hw2_11 : w2 ≤ 11 := Nat.le_trans hw2_hi hd11
  have hw3_11 : w3 ≤ 11 := Nat.le_trans hw3_hi hd11
  have hrun : ∀ (r : Int), r = packTab3Slot tab sh k →
      -2147483648 ≤ r ∧ r < 2147483648 ∧
      aFxAndInt (aFxShrInt r 6) 255 = (s1 : Int) ∧
      (w1 + w2 > 11 → aFxAndInt r 63 = (w1 : Int) ∧ aFxAndInt (aFxShrInt r 30) 3 = 1) ∧
      (w1 + w2 ≤ 11 ∧ w1 + w2 + w3 > 11 →
        aFxAndInt r 63 = ((w1 + w2 : Nat) : Int) ∧
        aFxAndInt (aFxShrInt r 14) 255 = (s2 : Int) ∧
        aFxAndInt (aFxShrInt r 30) 3 = 2) ∧
      (w1 + w2 + w3 ≤ 11 →
        aFxAndInt r 63 = ((w1 + w2 + w3 : Nat) : Int) ∧
        aFxAndInt (aFxShrInt r 14) 255 = (s2 : Int) ∧
        aFxAndInt (aFxShrInt r 22) 255 = (s3 : Int) ∧
        aFxAndInt (aFxShrInt r 30) 3 = 3) := by
    intro r hr
    by_cases hw11 : w1 ≥ 11
    · have hsp : r = zstd_huff_pack_tab3_word_typed (w1 : Int) (s1 : Int) ((0 : Nat) : Int) ((0 : Nat) : Int) ((1 : Nat) : Int) := by
        rw [hr]; unfold packTab3Slot; dsimp only; dsimp only [w1, e1] at hw11; simp only [hw11, ↓reduceIte]; rfl
      have ⟨hb1, hb2, _, _, _, hnb, hs1', _, _, hny⟩ :=
        extracted_pack_tab3_word_sound w1 s1 0 0 1 hw1_lo' hw1_11 hs1 (by decide) (by decide) (by decide) (by decide) (fun _ => ⟨rfl, rfl⟩) (fun h => absurd h (by decide))
      rw [← hsp] at hb1 hb2 hnb hs1' hny
      exact ⟨hb1, hb2, hs1', fun _ => ⟨hnb, hny⟩, fun h => by omega, fun h => by omega⟩
    · by_cases hgt2 : w1 + w2 > 11
      · have hsp : r = zstd_huff_pack_tab3_word_typed (w1 : Int) (s1 : Int) ((0 : Nat) : Int) ((0 : Nat) : Int) ((1 : Nat) : Int) := by
          rw [hr]; unfold packTab3Slot; dsimp only; dsimp only [w1, w2, e1, e2] at hw11 hgt2; simp only [hw11, hgt2, ↓reduceIte]; rfl
        have ⟨hb1, hb2, _, _, _, hnb, hs1', _, _, hny⟩ :=
          extracted_pack_tab3_word_sound w1 s1 0 0 1 hw1_lo' hw1_11 hs1 (by decide) (by decide) (by decide) (by decide) (fun _ => ⟨rfl, rfl⟩) (fun h => absurd h (by decide))
        rw [← hsp] at hb1 hb2 hnb hs1' hny
        exact ⟨hb1, hb2, hs1', fun _ => ⟨hnb, hny⟩, fun h => by omega, fun h => by omega⟩
      · by_cases heq2 : w1 + w2 = 11
        · have hsp : r = zstd_huff_pack_tab3_word_typed ((11 : Nat) : Int) (s1 : Int) (s2 : Int) ((0 : Nat) : Int) ((2 : Nat) : Int) := by
            rw [hr]; unfold packTab3Slot; dsimp only; dsimp only [w1, w2, e1, e2] at hw11 heq2; simp only [hw11, heq2, ↓reduceIte]; rfl
          have ⟨hb1, hb2, _, _, _, hnb, hs1', hs2', _, hny⟩ :=
            extracted_pack_tab3_word_sound 11 s1 s2 0 2 (by decide) (by decide) hs1 hs2 (by decide) (by decide) (by decide) (fun h => absurd h (by decide)) (fun _ => rfl)
          rw [← hsp] at hb1 hb2 hnb hs1' hs2' hny
          refine ⟨hb1, hb2, hs1', fun h => by omega, fun _ => ?_, fun h => by omega⟩
          rw [heq2]; exact ⟨hnb, hs2', hny⟩
        · by_cases hgt3 : w1 + w2 + w3 > 11
          · have hsp : r = zstd_huff_pack_tab3_word_typed ((w1 + w2 : Nat) : Int) (s1 : Int) (s2 : Int) ((0 : Nat) : Int) ((2 : Nat) : Int) := by
              rw [hr]; unfold packTab3Slot; dsimp only; dsimp only [w1, w2, w3, e1, e2, e3] at hw11 hgt2 heq2 hgt3; simp only [hw11, hgt2, heq2, hgt3, ↓reduceIte]; rfl
            have ⟨hb1, hb2, _, _, _, hnb, hs1', hs2', _, hny⟩ :=
              extracted_pack_tab3_word_sound (w1 + w2) s1 s2 0 2 (by omega) (by omega) hs1 hs2 (by decide) (by decide) (by decide) (fun h => absurd h (by decide)) (fun _ => rfl)
            rw [← hsp] at hb1 hb2 hnb hs1' hs2' hny
            exact ⟨hb1, hb2, hs1', fun h => by omega, fun _ => ⟨hnb, hs2', hny⟩, fun h => by omega⟩
          · have hsp : r = zstd_huff_pack_tab3_word_typed ((w1 + w2 + w3 : Nat) : Int) (s1 : Int) (s2 : Int) (s3 : Int) ((3 : Nat) : Int) := by
              rw [hr]; unfold packTab3Slot; dsimp only; dsimp only [w1, w2, w3, e1, e2, e3] at hw11 hgt2 heq2 hgt3; simp only [hw11, hgt2, heq2, hgt3, ↓reduceIte]; rfl
            have ⟨hb1, hb2, _, _, _, hnb, hs1', hs2', hs3', hny⟩ :=
              extracted_pack_tab3_word_sound (w1 + w2 + w3) s1 s2 s3 3 (by omega) (by omega) hs1 hs2 hs3 (by decide) (by decide) (fun h => absurd h (by decide)) (fun h => absurd h (by decide))
            rw [← hsp] at hb1 hb2 hnb hs1' hs2' hs3' hny
            exact ⟨hb1, hb2, hs1', fun h => by omega, fun h => by omega, fun _ => ⟨hnb, hs2', hs3', hny⟩⟩
  exact hrun (packTab3Slot tab sh k) rfl

/-- Arithmetic model lemma (distinct from extracted-function proofs above) for Wave 15's pre-biased
    Huffman cursor `ap57 = ap - 57`, entry bound `ap57 <= (sLen - 8) * 8`, live pre-shift sentinel
    `b0 = ((w ||| 1) <<< sh) &&& (2^64 - 1)` with cursor recovery `(ap57 ||| 7) - (sh + c) = ap57 - c`,
    and live five-`u16` store sequence in `decode-quad-x2-4p` / `decode-lane-x2-5` (`lib/zstd_huff.aln:217-250`):
    1. For every `ap >= 57` with `ap - 57 <= (sLen - 8) * 8` (`8 <= sLen`), `pA = (ap - 57) / 8`
       satisfies `pA + 8 <= sLen` (8-byte `bytes-u64-at` load stays strictly in bounds),
       `sh = ((ap - 57) ^^^ 7) &&& 7 = 7 - ((ap - 57) % 8)` aligns top unread bit
       `ap - 1 = 8 * pA + 56 + r` to MSB bit `63`, and all 56 unread bits `[63..8]` (strictly
       covering the 55 bits peeked by 5 x 11-bit lookups) are preserved identically by `w ||| 1`.
    2. After shifting `b0` left by `c <= 55` consumed bits (`sh + c <= 62 < 64`), bit `sh + c` is `1`
       and every lower bit `< sh + c` is `0` (so `i64-ctz` recovers exact `sh + c`), and
       `(ap57 ||| 7) - (sh + c) = ap57 - c` recovers the exact updated pre-biased cursor.
    3. Five successive `u8-vec-set-u16` stores with per-step symbol counts `n0..n4 in {1, 2}`
       starting at `op` with `op + 10 <= oend` keep every 2-byte store in bounds (`p0+2..p4+2 <= oend`)
       and advance the stream output cursor to `p5 = op + n0 + n1 + n2 + n3 + n4 <= oend`. -/
theorem huff_shifted_cursor_and_sentinel_exact
    (ap sLen w c op oend n0 n1 n2 n3 n4 : Nat)
    (hsLen : 8 ≤ sLen) (hap : 57 ≤ ap) (hap_ub : ap - 57 ≤ (sLen - 8) * 8)
    (hc : c ≤ 55) (hc_ap : c ≤ ap - 57) (hop : op + 10 ≤ oend)
    (hn0 : 1 ≤ n0 ∧ n0 ≤ 2) (hn1 : 1 ≤ n1 ∧ n1 ≤ 2) (hn2 : 1 ≤ n2 ∧ n2 ≤ 2)
    (hn3 : 1 ≤ n3 ∧ n3 ≤ 2) (hn4 : 1 ≤ n4 ∧ n4 ≤ 2) :
    let ap57 := ap - 57
    let pA := ap57 / 8
    let r := ap57 % 8
    let sh := (ap57 ^^^ 7) &&& 7
    let b0 := ((w ||| 1) <<< sh) &&& (2 ^ 64 - 1)
    let b5 := (b0 <<< c) &&& (2 ^ 64 - 1)
    let p1 := op + n0
    let p2 := p1 + n1
    let p3 := p2 + n2
    let p4 := p3 + n3
    let p5 := p4 + n4
    pA + 8 ≤ sLen ∧
    sh = 7 - r ∧
    8 * pA + 56 + r = ap - 1 ∧
    (56 + r) + sh = 63 ∧
    sh + c < 64 ∧
    (∀ k, k < 56 → b0.testBit (63 - k) = w.testBit (56 + r - k)) ∧
    b5.testBit (sh + c) = true ∧
    (∀ j, j < sh + c → b5.testBit j = false) ∧
    (ap57 ||| 7) - (sh + c) = ap57 - c ∧
    op + 2 ≤ oend ∧ p1 + 2 ≤ oend ∧ p2 + 2 ≤ oend ∧ p3 + 2 ≤ oend ∧ p4 + 2 ≤ oend ∧
    p5 ≤ oend := by
  dsimp only
  have hsh : ((ap - 57) ^^^ 7) &&& 7 = 7 - (ap - 57) % 8 := by
    have hmod : (((ap - 57) ^^^ 7) &&& 7) = ((ap - 57) % 8) ^^^ 7 := by
      apply Nat.eq_of_testBit_eq; intro i
      have h7 : ∀ x, (x &&& 7) = x % 2 ^ 3 := fun x => by
        have := Nat.and_two_pow_sub_one_eq_mod x 3; simpa using this
      have h8 : (8 : Nat) = 2 ^ 3 := rfl
      rw [h7, h8, Nat.testBit_mod_two_pow, Nat.testBit_xor, Nat.testBit_xor, Nat.testBit_mod_two_pow]
      by_cases hi : i < 3 <;> simp [hi]
      have : (7 : Nat).testBit i = false := Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le (by decide : 7 < 2 ^ 3) (Nat.pow_le_pow_right (by decide) (Nat.le_of_not_lt hi)))
      simp [this]
    rw [hmod]
    have hr : (ap - 57) % 8 < 8 := Nat.mod_lt _ (by decide)
    generalize (ap - 57) % 8 = r at hr ⊢
    rcases (by omega : r = 0 ∨ r = 1 ∨ r = 2 ∨ r = 3 ∨ r = 4 ∨ r = 5 ∨ r = 6 ∨ r = 7) with
      rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  have hr_lt : (ap - 57) % 8 < 8 := Nat.mod_lt _ (by decide)
  have hm64 : ∀ x, x &&& (2 ^ 64 - 1) = x % 2 ^ 64 := fun x => Nat.and_two_pow_sub_one_eq_mod x 64
  have hor7 : ((ap - 57) ||| 7) = (ap - 57) + (7 - (ap - 57) % 8) := by
    have hdiv : (ap - 57) + (7 - (ap - 57) % 8) = ((ap - 57) / 8) * 8 + 7 := by omega
    rw [hdiv]
    have hmul : ∀ q t, t < 8 → ((q * 8 + t) ||| 7) = q * 8 + 7 := by
      intro q t ht
      apply Nat.eq_of_testBit_eq; intro i
      have hq : q * 8 = q <<< 3 := by rw [Nat.shiftLeft_eq]
      have hqt : q * 8 + t = t ||| (q <<< 3) := by
        rw [pack_or_add t q 3 ht, hq]; omega
      have hq7 : q * 8 + 7 = 7 ||| (q <<< 3) := by
        rw [pack_or_add 7 q 3 (by decide), hq]; omega
      rw [hqt, hq7, Nat.testBit_or, Nat.testBit_or, Nat.testBit_or]
      by_cases hi : i < 3
      · have h7t : (7 : Nat).testBit i = true := by
          rcases (by omega : i = 0 ∨ i = 1 ∨ i = 2) with rfl | rfl | rfl <;> decide
        simp [h7t]
      · have h2p : 2 ^ 3 ≤ 2 ^ i := Nat.pow_le_pow_right (by omega) (by omega)
        have h7f : (7 : Nat).testBit i = false := Nat.testBit_lt_two_pow (by omega)
        have htf : t.testBit i = false := Nat.testBit_lt_two_pow (by omega)
        simp [h7f, htf]
    have hstep := hmul ((ap - 57) / 8) ((ap - 57) % 8) hr_lt
    have hsplit : ((ap - 57) / 8) * 8 + (ap - 57) % 8 = ap - 57 := by omega
    rw [hsplit] at hstep
    exact hstep
  refine ⟨by omega, hsh, by omega, by omega, by omega, ?_, ?_, ?_, ?_, by omega, by omega, by omega, by omega, by omega, by omega⟩
  · intro k hk
    rw [hsh, hm64, Nat.testBit_mod_two_pow, Nat.testBit_shiftLeft]
    have hlt64 : 63 - k < 64 := by omega
    have hge : 7 - (ap - 57) % 8 ≤ 63 - k := by omega
    have heq : 63 - k - (7 - (ap - 57) % 8) = 56 + (ap - 57) % 8 - k := by omega
    simp only [hlt64, decide_true, Bool.true_and, hge, heq, Nat.testBit_or]
    have h1 : (1 : Nat).testBit (56 + (ap - 57) % 8 - k) = false := by
      cases h : 56 + (ap - 57) % 8 - k with
      | zero => omega
      | succ n => simp [Nat.testBit_succ]
    simp [h1]
  · rw [hsh, hm64, hm64, Nat.testBit_mod_two_pow, Nat.testBit_shiftLeft]
    have hlt64 : 7 - (ap - 57) % 8 + c < 64 := by omega
    have hge : c ≤ 7 - (ap - 57) % 8 + c := by omega
    have hsub : 7 - (ap - 57) % 8 + c - c = 7 - (ap - 57) % 8 := by omega
    simp only [hlt64, decide_true, Bool.true_and, hge, hsub, Nat.testBit_mod_two_pow, Nat.testBit_shiftLeft]
    have hlt64s : 7 - (ap - 57) % 8 < 64 := by omega
    have hself : 7 - (ap - 57) % 8 - (7 - (ap - 57) % 8) = 0 := Nat.sub_self _
    simp [hlt64s, hself]
  · intro j hj
    rw [hsh] at hj ⊢
    rw [hm64, hm64, Nat.testBit_mod_two_pow, Nat.testBit_shiftLeft]
    have hlt64 : j < 64 := by omega
    by_cases hcj : c ≤ j
    · simp only [hlt64, decide_true, Bool.true_and, hcj, Nat.testBit_mod_two_pow, Nat.testBit_shiftLeft]
      have hlt2 : j - c < 64 := by omega
      have hns : ¬ (7 - (ap - 57) % 8 ≤ j - c) := by omega
      simp [hlt2, hns]
    · simp [hlt64, hcj]
  · rw [hsh, hor7]; omega

/-- Arithmetic model lemma for Wave 15's single-pass split `tab2` (`(i32-vec 2048)`) + `meta2`
    (`(u8-vec 2048)`) packing across all three arms of `pack-tab2-meta` and `build-tab2-loop`
    (`lib/zstd_huff.aln:146-184`):
    1. When `w1 < 11` and `w1 + w2 <= 11`, `tab2` stores `s1 ||| (s2 <<< 8)` (`< 65536`, exact
       little-endian pair `(s1, s2)`) and `meta2` stores `(w1 + w2) ||| 128` (`bits = w1 + w2`, `cnt = 2`).
    2. When `w1 < 11` and `w1 + w2 > 11`, `tab2` stores `s1 ||| (s2 <<< 8)` (low byte `s1` kept) and
       `meta2` stores `w1 ||| 64` (`bits = w1`, `cnt = 1`).
    3. When `w1 = 11` (the width-11 single-symbol arm at `lib/zstd_huff.aln:174-179`), `tab2` stores
       `s1` alone (`< 65536`, low byte `s1`) and `meta2` stores `11 ||| 64` (`bits = 11`, `cnt = 1`). -/
theorem huff_split_tab2_meta2_pack_exact (s1 s2 w1 w2 : Nat)
    (hs1 : s1 < 256) (hs2 : s2 < 256)
    (hw1_lo : 1 ≤ w1) (hw1_hi : w1 ≤ 11) (hw2_lo : 1 ≤ w2) (hw2_hi : w2 ≤ 11) :
    let val := if w1 = 11 then s1 else s1 ||| (s2 <<< 8)
    let md := if w1 < 11 ∧ w1 + w2 ≤ 11 then (w1 + w2) ||| 128 else w1 ||| 64
    val < 65536 ∧
    val % 256 = s1 ∧
    md < 256 ∧
    (w1 < 11 ∧ w1 + w2 ≤ 11 → (val / 256) % 256 = s2 ∧ (md &&& 63) = w1 + w2 ∧ (md >>> 6) = 2) ∧
    (w1 < 11 ∧ w1 + w2 > 11 → (md &&& 63) = w1 ∧ (md >>> 6) = 1) ∧
    (w1 = 11 → val = s1 ∧ (md &&& 63) = 11 ∧ (md >>> 6) = 1) := by
  have hv : s1 ||| (s2 <<< 8) = s1 + s2 * 256 := pack_or_add s1 s2 8 hs1
  dsimp only
  by_cases hw11 : w1 = 11
  · subst hw11
    have h1 : (if (11 : Nat) = 11 then s1 else s1 ||| (s2 <<< 8)) = s1 := by split <;> omega
    have h2 : (if 11 < 11 ∧ 11 + w2 ≤ 11 then (11 + w2) ||| 128 else 11 ||| 64) = 75 := by
      split
      · omega
      · decide
    rw [h1, h2]
    refine ⟨by omega, by omega, by omega, fun h => by omega, fun h => by omega, fun _ => ⟨rfl, by decide, by decide⟩⟩
  · have hlt11 : w1 < 11 := by omega
    have h1 : (if w1 = 11 then s1 else s1 ||| (s2 <<< 8)) = s1 + s2 * 256 := by
      split
      · contradiction
      · exact hv
    rw [h1]
    by_cases hle : w1 + w2 ≤ 11
    · have h2 : (if w1 < 11 ∧ w1 + w2 ≤ 11 then (w1 + w2) ||| 128 else w1 ||| 64) = (w1 + w2) + 128 := by
        split
        · have h := pack_or_add (w1 + w2) 2 6 (by omega); simpa using h
        · omega
      rw [h2]
      have hand : ((w1 + w2 + 128) &&& 63) = (w1 + w2 + 128) % 64 := by
        have := Nat.and_two_pow_sub_one_eq_mod (w1 + w2 + 128) 6; simpa using this
      have hsr : (w1 + w2 + 128) >>> 6 = (w1 + w2 + 128) / 64 := Nat.shiftRight_eq_div_pow _ 6
      rw [hand, hsr]
      exact ⟨by omega, by omega, by omega, fun _ => ⟨by omega, by omega, by omega⟩, fun h => by omega, fun h => False.elim (hw11 h)⟩
    · have h2 : (if w1 < 11 ∧ w1 + w2 ≤ 11 then (w1 + w2) ||| 128 else w1 ||| 64) = w1 + 64 := by
        split
        · omega
        · have h := pack_or_add w1 1 6 (by omega); simpa using h
      rw [h2]
      have hand : ((w1 + 64) &&& 63) = (w1 + 64) % 64 := by
        have := Nat.and_two_pow_sub_one_eq_mod (w1 + 64) 6; simpa using this
      have hsr : (w1 + 64) >>> 6 = (w1 + 64) / 64 := Nat.shiftRight_eq_div_pow _ 6
      rw [hand, hsr]
      exact ⟨by omega, by omega, by omega, fun h => by omega, fun _ => ⟨by omega, by omega⟩, fun h => False.elim (hw11 h)⟩

/-- Arithmetic model lemma (distinct from extracted-function proofs above): pairing two `tab2`
    lookups `(v1, v2)` into one little-endian 32-bit word via
    `(v1 &&& 65535) ||| ((v2 &&& 65535) <<< (v1 >>> 24))` (model of the former packed-`u32`
    `quad4-x2` store layout; the current `decode-quad-x2-4p` hot path at `lib/zstd_huff.aln:217`
    emits five successive `u16` stores modeled in `huff_shifted_cursor_and_sentinel_exact`) places
    all 2, 3, or 4 output bytes in their exact sequential byte lanes. -/
theorem quad4_u32_pair_exact (b0 b1 b2 b3 : Nat) (n1 n2 : Bool)
    (h0 : b0 < 256) (h1 : b1 < 256) (h2 : b2 < 256) (h3 : b3 < 256) :
    let lo1 := if n1 then b0 + 256 * b1 else b0
    let sh1 := if n1 then 16 else 8
    let lo2 := if n2 then b2 + 256 * b3 else b2
    let word := lo1 ||| (lo2 <<< sh1)
    word % 256 = b0 ∧
    (n1 = true → (word / 256) % 256 = b1 ∧ (word / 65536) % 256 = b2 ∧
                 (n2 = true → (word / 16777216) % 256 = b3)) ∧
    (n1 = false → (word / 256) % 256 = b2 ∧
                  (n2 = true → (word / 65536) % 256 = b3)) := by
  cases n1 <;> cases n2 <;> simp only [Bool.false_eq_true, ↓reduceIte]
  · have hw : b0 ||| (b2 <<< 8) = b0 + b2 * 256 := pack_or_add b0 b2 8 h0
    rw [hw]; exact ⟨by omega, fun h => False.elim h, fun _ => ⟨by omega, fun h => False.elim h⟩⟩
  · have hw : b0 ||| ((b2 + 256 * b3) <<< 8) = b0 + (b2 + 256 * b3) * 256 := pack_or_add b0 _ 8 h0
    rw [hw]; exact ⟨by omega, fun h => False.elim h, fun _ => ⟨by omega, fun _ => by omega⟩⟩
  · have hw : (b0 + 256 * b1) ||| (b2 <<< 16) = b0 + 256 * b1 + b2 * 65536 :=
      pack_or_add _ b2 16 (by omega)
    rw [hw]; exact ⟨by omega, fun _ => ⟨by omega, by omega, fun h => False.elim h⟩, fun h => by cases h⟩
  · have hw : (b0 + 256 * b1) ||| ((b2 + 256 * b3) <<< 16) =
        b0 + 256 * b1 + (b2 + 256 * b3) * 65536 :=
      pack_or_add _ _ 16 (by omega)
    rw [hw]; exact ⟨by omega, fun _ => ⟨by omega, by omega, fun _ => by omega⟩, fun h => by cases h⟩

/-- Direct bridge to extracted `zstd_fse/bits-at`: reading zero bits from any byte slice and in-range
    bit offset returns `AVal.int 0` immediately without reading any byte (total & OOB-free). -/
theorem extracted_bits_at_zero_returns_zero (fuel : Nat) (bs : List UInt8) (endv bit : Int)
    (he : -aFxHalf ≤ endv ∧ endv < aFxHalf) (hb : -aFxHalf ≤ bit ∧ bit < aFxHalf) :
    zstd_fse_bits_at fuel (AVal.str bs) (AVal.int endv) (AVal.int bit) (AVal.int 0) = AVal.int 0 := by
  unfold zstd_fse_bits_at
  have h1 : aIsStr (AVal.str bs) = true := rfl
  have h2 : aIn61 (AVal.int endv) = true := aIn61_of_bounds endv he.1 he.2
  have h3 : aIn61 (AVal.int bit) = true := aIn61_of_bounds bit hb.1 hb.2
  have h4 : aIn61 (AVal.int 0) = true := by decide
  have h5 : aTruth (aFxLe (AVal.int 0) (AVal.int 0)) = true := by decide
  have h6 : aRet61 (AVal.int 0) = AVal.int 0 := by decide
  rw [h1, h2, h3, h4]
  simp only [aGuardTy, aGuard, h5, ↓reduceIte, h6]

/-- Production `zstd_fse_pack_len_1280_typed` packs all five 40-bit `bzhi` sequence-length fields
    disjointly inside `[0, 2^40)`: `[0..4]=width+ew`, `[5..8]=width`, `[9..13]=ew`,
    `[14..22]=base`, and `[23..39]=bl`. -/
theorem pack_len_1280_exact (width base bl ew : Nat)
    (hw : width ≤ 9) (hb : base < 512) (hbl : bl < 131072) (hew : ew ≤ 16) :
    let code : Int := ((bl * 32 + ew : Nat) : Int)
    let packed := zstd_fse_pack_len_1280_typed (width : Int) (base : Int) code
    0 ≤ packed ∧ packed < 2 ^ 59 ∧
    packed.toNat % 128 = width + ew ∧
    (packed.toNat / 2 ^ 7) % 16 = width ∧
    (packed.toNat / 2 ^ 11) % 32 = ew ∧
    (packed.toNat / 2 ^ 16) % 512 = base ∧
    (packed.toNat / 2 ^ 42) = bl := by
  intro code packed
  have hcode_lt : bl * 32 + ew < 2 ^ 60 := by omega
  have hew_eq : aFxAndInt code 31 = (ew : Int) := by
    change aFxAndInt ((bl * 32 + ew : Nat) : Int) ((31 : Nat) : Int) = (ew : Int)
    rw [aFxAndInt_nat _ _ hcode_lt (by omega)]
    have : (bl * 32 + ew) &&& 31 = ew := by
      have hm := Nat.and_two_pow_sub_one_eq_mod (bl * 32 + ew) 5
      change (bl * 32 + ew) &&& (2 ^ 5 - 1) = ew
      rw [hm]; omega
    exact congrArg Nat.cast this
  have hbl_eq : aFxShrInt code 5 = (bl : Int) := by
    change aFxShrInt ((bl * 32 + ew : Nat) : Int) ((5 : Nat) : Int) = (bl : Int)
    rw [aFxShrInt_nat _ _ hcode_lt (by omega)]
    have : (bl * 32 + ew) >>> 5 = bl := by rw [Nat.shiftRight_eq_div_pow]; omega
    exact congrArg Nat.cast this
  have hwe : aFxAddInt (width : Int) (ew : Int) = ((width + ew : Nat) : Int) := by
    unfold aFxAddInt
    rw [aFxWrap_eq_self (width : Int) (by omega) (by omega),
        aFxWrap_eq_self (ew : Int) (by omega) (by omega)]
    have hc : (width : Int) + (ew : Int) = ((width + ew : Nat) : Int) := by omega
    rw [hc]
    exact aFxWrap_eq_self ((width + ew : Nat) : Int) (by omega) (by omega)
  have hsh42 : aFxShlInt (bl : Int) ((42 : Nat) : Int) = ((bl <<< 42 : Nat) : Int) :=
    aFxShlInt_nat bl 42 (by omega) (by omega) (by omega)
  have hsh16 : aFxShlInt (base : Int) ((16 : Nat) : Int) = ((base <<< 16 : Nat) : Int) :=
    aFxShlInt_nat base 16 (by omega) (by omega) (by omega)
  have hsh11 : aFxShlInt (ew : Int) ((11 : Nat) : Int) = ((ew <<< 11 : Nat) : Int) :=
    aFxShlInt_nat ew 11 (by omega) (by omega) (by omega)
  have hsh7 : aFxShlInt (width : Int) ((7 : Nat) : Int) = ((width <<< 7 : Nat) : Int) :=
    aFxShlInt_nat width 7 (by omega) (by omega) (by omega)
  have hbl_v : bl <<< 42 = bl * 2 ^ 42 := Nat.shiftLeft_eq _ _
  have hbase_v : base <<< 16 = base * 2 ^ 16 := Nat.shiftLeft_eq _ _
  have hew_v : ew <<< 11 = ew * 2 ^ 11 := Nat.shiftLeft_eq _ _
  have hw_v : width <<< 7 = width * 2 ^ 7 := Nat.shiftLeft_eq _ _
  have ho1 : (base <<< 16) ||| (bl <<< 42) = base * 2 ^ 16 + bl * 2 ^ 42 := by
    rw [pack_or_add _ _ 42 (by rw [hbase_v]; omega), hbase_v]
  have ho2 : (ew <<< 11) ||| (base * 2 ^ 16 + bl * 2 ^ 42) =
      ew * 2 ^ 11 + base * 2 ^ 16 + bl * 2 ^ 42 := by
    have hf : base * 2 ^ 16 + bl * 2 ^ 42 = (base + bl * 2 ^ 26) <<< 16 := by
      rw [Nat.shiftLeft_eq, Nat.add_mul, Nat.mul_assoc, ← Nat.pow_add]
    rw [hf, pack_or_add _ _ 16 (by rw [hew_v]; omega), hew_v, Nat.add_mul, Nat.mul_assoc, ← Nat.pow_add, Nat.add_assoc]
  have ho3 : (width <<< 7) ||| (ew * 2 ^ 11 + base * 2 ^ 16 + bl * 2 ^ 42) =
      width * 2 ^ 7 + ew * 2 ^ 11 + base * 2 ^ 16 + bl * 2 ^ 42 := by
    have hf : ew * 2 ^ 11 + base * 2 ^ 16 + bl * 2 ^ 42 =
        (ew + base * 2 ^ 5 + bl * 2 ^ 31) <<< 11 := by
      rw [Nat.shiftLeft_eq, Nat.add_mul, Nat.add_mul, Nat.mul_assoc, Nat.mul_assoc, ← Nat.pow_add, ← Nat.pow_add]
    rw [hf, pack_or_add _ _ 11 (by rw [hw_v]; omega), hw_v, Nat.add_mul, Nat.add_mul,
        Nat.mul_assoc, Nat.mul_assoc, ← Nat.pow_add, ← Nat.pow_add, ← Nat.add_assoc, ← Nat.add_assoc]
  have ho4 : (width + ew) ||| (width * 2 ^ 7 + ew * 2 ^ 11 + base * 2 ^ 16 + bl * 2 ^ 42) =
      (width + ew) + width * 2 ^ 7 + ew * 2 ^ 11 + base * 2 ^ 16 + bl * 2 ^ 42 := by
    have hf : width * 2 ^ 7 + ew * 2 ^ 11 + base * 2 ^ 16 + bl * 2 ^ 42 =
        (width + ew * 2 ^ 4 + base * 2 ^ 9 + bl * 2 ^ 35) <<< 7 := by
      rw [Nat.shiftLeft_eq, Nat.add_mul, Nat.add_mul, Nat.add_mul,
          Nat.mul_assoc, Nat.mul_assoc, Nat.mul_assoc, ← Nat.pow_add, ← Nat.pow_add, ← Nat.pow_add]
    rw [hf, pack_or_add _ _ 7 (by omega), Nat.add_mul, Nat.add_mul, Nat.add_mul,
        Nat.mul_assoc, Nat.mul_assoc, Nat.mul_assoc, ← Nat.pow_add, ← Nat.pow_add, ← Nat.pow_add,
        ← Nat.add_assoc, ← Nat.add_assoc, ← Nat.add_assoc]
  have hraw : packed = (((width + ew) + width * 2 ^ 7 + ew * 2 ^ 11 + base * 2 ^ 16 + bl * 2 ^ 42 : Nat) : Int) := by
    change zstd_fse_pack_len_1280_typed (width : Int) (base : Int) code = _
    unfold zstd_fse_pack_len_1280_typed
    dsimp only
    rw [hew_eq, hbl_eq, hwe]
    change aFxOrInt ((width + ew : Nat) : Int)
             (aFxOrInt (aFxShlInt (width : Int) ((7 : Nat) : Int))
               (aFxOrInt (aFxShlInt (ew : Int) ((11 : Nat) : Int))
                 (aFxOrInt (aFxShlInt (base : Int) ((16 : Nat) : Int))
                   (aFxShlInt (bl : Int) ((42 : Nat) : Int))))) = _
    rw [hsh42, hsh16, hsh11, hsh7,
        aFxOrInt_nat _ _ (by rw [hbase_v]; omega) (by rw [hbl_v]; omega), ho1,
        aFxOrInt_nat _ _ (by rw [hew_v]; omega) (by omega), ho2,
        aFxOrInt_nat _ _ (by rw [hw_v]; omega) (by omega), ho3,
        aFxOrInt_nat _ _ (by omega) (by omega), ho4]
  rw [hraw, Int.toNat_natCast]
  clear hew_eq hbl_eq hwe hsh42 hsh16 hsh11 hsh7 hbl_v hbase_v hew_v hw_v ho1 ho2 ho3 ho4 hraw
  simp only [Nat.reducePow]
  have hd7 : (width + ew + width * 128 + ew * 2048 + base * 65536 + bl * 4398046511104) / 128 =
      width + ew * 16 + base * 512 + bl * 34359738368 := by omega
  have hd11 : (width + ew + width * 128 + ew * 2048 + base * 65536 + bl * 4398046511104) / 2048 =
      ew + base * 32 + bl * 2147483648 := by omega
  have hd16 : (width + ew + width * 128 + ew * 2048 + base * 65536 + bl * 4398046511104) / 65536 =
      base + bl * 67108864 := by omega
  refine ⟨by omega, by omega, by omega, by rw [hd7]; omega, by rw [hd11]; omega, by rw [hd16]; omega, by omega⟩

private def checkPow2 (f g : Nat → AVal) (n : Nat) : Nat → Nat → Bool
  | lo, 0 => if lo < n then decide (f lo = g lo) else true
  | lo, d + 1 => checkPow2 f g n lo d && checkPow2 f g n (lo + 2 ^ d) d

private theorem checkPow2_sound (f g : Nat → AVal) (n d lo : Nat)
    (h : checkPow2 f g n lo d = true) : ∀ k, lo ≤ k → k < lo + 2 ^ d → k < n → f k = g k := by
  induction d generalizing lo with
  | zero =>
    intro k h1 h2 hlt
    have hk : k = lo := by omega
    subst hk
    simp only [checkPow2, hlt, ↓reduceIte] at h
    exact of_decide_eq_true h
  | succ d ih =>
    intro k h1 h2 hlt
    simp only [checkPow2, Bool.and_eq_true] at h
    have hp : 2 ^ (d + 1) = 2 ^ d + 2 ^ d := by rw [Nat.pow_succ]; omega
    by_cases hmid : k < lo + 2 ^ d
    · exact ih lo h.1 k h1 hmid hlt
    · exact ih (lo + 2 ^ d) h.2 k (by omega) (by omega) hlt

private theorem fin_all_eq {n : Nat} (f g : Nat → AVal)
    (hn : n ≤ 64) (h : checkPow2 f g n 0 6 = true) : ∀ i : Fin n, f i.val = g i.val :=
  fun ⟨k, hk⟩ => checkPow2_sound f g n 6 0 h k (Nat.zero_le k) (by omega) hk

/-- Every single one of the 89 live entries in extracted production `zstd_fse_len_code_1280_vec`
    (36 LL entries at `0..35` and 53 ML entries at `64..116`) matches both `zstd_fse_pack_len_1280`
    and the RFC 8878 cumulative recurrence `(ew) | (ew << 11) | (bl << 42)` (7-bit carry-free need layout). -/
theorem extracted_len_code_1280_lut_exact :
    (∀ c : Fin 36,
      aVecRef zstd_fse_len_code_1280_vec (AVal.int (c.val : Int)) =
        zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_literal_code (AVal.int (c.val : Int))) ∧
      aVecRef zstd_fse_len_code_1280_vec (AVal.int (c.val : Int)) =
        AVal.int ((rfcLitExtra c.val + rfcLitExtra c.val * 2048 + rfcLitBase c.val * 4398046511104 : Nat) : Int)) ∧
    (∀ c : Fin 53,
      aVecRef zstd_fse_len_code_1280_vec (AVal.int ((c.val + 64 : Nat) : Int)) =
        zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_match_code (AVal.int (c.val : Int))) ∧
      aVecRef zstd_fse_len_code_1280_vec (AVal.int ((c.val + 64 : Nat) : Int)) =
        AVal.int ((rfcMatchExtra c.val + rfcMatchExtra c.val * 2048 + rfcMatchBase c.val * 4398046511104 : Nat) : Int)) := by
  have hll1 : ∀ c : Fin 36,
      aVecRef zstd_fse_len_code_1280_vec (AVal.int (c.val : Int)) =
        zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_literal_code (AVal.int (c.val : Int))) :=
    fin_all_eq (fun k => aVecRef zstd_fse_len_code_1280_vec (AVal.int (k : Int)))
      (fun k => zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_literal_code (AVal.int (k : Int))))
      (by omega) rfl
  have hll2 : ∀ c : Fin 36,
      aVecRef zstd_fse_len_code_1280_vec (AVal.int (c.val : Int)) =
        AVal.int ((rfcLitExtra c.val + rfcLitExtra c.val * 2048 + rfcLitBase c.val * 4398046511104 : Nat) : Int) :=
    fin_all_eq (fun k => aVecRef zstd_fse_len_code_1280_vec (AVal.int (k : Int)))
      (fun k => AVal.int ((rfcLitExtra k + rfcLitExtra k * 2048 + rfcLitBase k * 4398046511104 : Nat) : Int))
      (by omega) rfl
  have hml1 : ∀ c : Fin 53,
      aVecRef zstd_fse_len_code_1280_vec (AVal.int ((c.val + 64 : Nat) : Int)) =
        zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_match_code (AVal.int (c.val : Int))) :=
    fin_all_eq (fun k => aVecRef zstd_fse_len_code_1280_vec (AVal.int ((k + 64 : Nat) : Int)))
      (fun k => zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_match_code (AVal.int (k : Int))))
      (by omega) rfl
  have hml2 : ∀ c : Fin 53,
      aVecRef zstd_fse_len_code_1280_vec (AVal.int ((c.val + 64 : Nat) : Int)) =
        AVal.int ((rfcMatchExtra c.val + rfcMatchExtra c.val * 2048 + rfcMatchBase c.val * 4398046511104 : Nat) : Int) :=
    fin_all_eq (fun k => aVecRef zstd_fse_len_code_1280_vec (AVal.int ((k + 64 : Nat) : Int)))
      (fun k => AVal.int ((rfcMatchExtra k + rfcMatchExtra k * 2048 + rfcMatchBase k * 4398046511104 : Nat) : Int))
      (by omega) rfl
  exact ⟨fun c => ⟨hll1 c, hll2 c⟩, fun c => ⟨hml1 c, hml2 c⟩⟩

/-- Every single one of the 160 live Appendix-A default entries in extracted production
    `zstd_fse_default_lut_1280_vec` (64 LL at `0..63`, 32 OF at `64..95`, 64 ML at `128..191`)
    equals the live 40/50-bit packing of `zstd_fse_default_raw_vec`. -/
theorem extracted_default_lut_1280_exact :
    (∀ i : Fin 64,
      let raw := aVecRef (zstd_fse_default_raw_vec (AVal.int 0)) (AVal.int (i.val : Int))
      aVecRef zstd_fse_default_lut_1280_vec (AVal.int (i.val : Int)) =
        zstd_fse_pack_len_1280 (zstd_fse_fse_width raw) (zstd_fse_fse_base raw)
          (zstd_fse_literal_code (zstd_fse_fse_symbol raw))) ∧
    (∀ i : Fin 32,
      let raw := aVecRef (zstd_fse_default_raw_vec (AVal.int 1)) (AVal.int (i.val : Int))
      aVecRef zstd_fse_default_lut_1280_vec (AVal.int ((i.val + 64 : Nat) : Int)) =
        zstd_fse_pack_off_1280 (zstd_fse_fse_symbol raw) (zstd_fse_fse_width raw) (zstd_fse_fse_base raw)) ∧
    (∀ i : Fin 64,
      let raw := aVecRef (zstd_fse_default_raw_vec (AVal.int 2)) (AVal.int (i.val : Int))
      aVecRef zstd_fse_default_lut_1280_vec (AVal.int ((i.val + 128 : Nat) : Int)) =
        zstd_fse_pack_len_1280 (zstd_fse_fse_width raw) (zstd_fse_fse_base raw)
          (zstd_fse_match_code (zstd_fse_fse_symbol raw))) := by
  have h0 : ∀ i : Fin 64,
      let raw := aVecRef (zstd_fse_default_raw_vec (AVal.int 0)) (AVal.int (i.val : Int))
      aVecRef zstd_fse_default_lut_1280_vec (AVal.int (i.val : Int)) =
        zstd_fse_pack_len_1280 (zstd_fse_fse_width raw) (zstd_fse_fse_base raw)
          (zstd_fse_literal_code (zstd_fse_fse_symbol raw)) :=
    fin_all_eq (fun k => aVecRef zstd_fse_default_lut_1280_vec (AVal.int (k : Int)))
      (fun k =>
        let raw := aVecRef (zstd_fse_default_raw_vec (AVal.int 0)) (AVal.int (k : Int))
        zstd_fse_pack_len_1280 (zstd_fse_fse_width raw) (zstd_fse_fse_base raw)
          (zstd_fse_literal_code (zstd_fse_fse_symbol raw))) (by omega) rfl
  have h1 : ∀ i : Fin 32,
      let raw := aVecRef (zstd_fse_default_raw_vec (AVal.int 1)) (AVal.int (i.val : Int))
      aVecRef zstd_fse_default_lut_1280_vec (AVal.int ((i.val + 64 : Nat) : Int)) =
        zstd_fse_pack_off_1280 (zstd_fse_fse_symbol raw) (zstd_fse_fse_width raw) (zstd_fse_fse_base raw) :=
    fin_all_eq (fun k => aVecRef zstd_fse_default_lut_1280_vec (AVal.int ((k + 64 : Nat) : Int)))
      (fun k =>
        let raw := aVecRef (zstd_fse_default_raw_vec (AVal.int 1)) (AVal.int (k : Int))
        zstd_fse_pack_off_1280 (zstd_fse_fse_symbol raw) (zstd_fse_fse_width raw) (zstd_fse_fse_base raw)) (by omega) rfl
  have h2 : ∀ i : Fin 64,
      let raw := aVecRef (zstd_fse_default_raw_vec (AVal.int 2)) (AVal.int (i.val : Int))
      aVecRef zstd_fse_default_lut_1280_vec (AVal.int ((i.val + 128 : Nat) : Int)) =
        zstd_fse_pack_len_1280 (zstd_fse_fse_width raw) (zstd_fse_fse_base raw)
          (zstd_fse_match_code (zstd_fse_fse_symbol raw)) :=
    fin_all_eq (fun k => aVecRef zstd_fse_default_lut_1280_vec (AVal.int ((k + 128 : Nat) : Int)))
      (fun k =>
        let raw := aVecRef (zstd_fse_default_raw_vec (AVal.int 2)) (AVal.int (k : Int))
        zstd_fse_pack_len_1280 (zstd_fse_fse_width raw) (zstd_fse_fse_base raw)
          (zstd_fse_match_code (zstd_fse_fse_symbol raw))) (by omega) rfl
  exact ⟨h0, h1, h2⟩

/-- Production `zstd_fse_decorate_entry_1280` matches `pack_len_1280`/`pack_off_1280` at `(width=0, base=0)`
    for every valid symbol of all three sequence kinds (36 LL, 32 OF, 53 ML), and returns `0` out-of-range. -/
theorem extracted_decorate_entry_1280_exact :
    (∀ s : Fin 36,
      zstd_fse_decorate_entry_1280 (AVal.int (s.val : Int)) (AVal.int 0) =
        zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_literal_code (AVal.int (s.val : Int)))) ∧
    (∀ s : Fin 32,
      zstd_fse_decorate_entry_1280 (AVal.int (s.val : Int)) (AVal.int 1) =
        zstd_fse_pack_off_1280 (AVal.int (s.val : Int)) (AVal.int 0) (AVal.int 0) ∧
      zstd_fse_pack_off_1280 (AVal.int (s.val : Int)) (AVal.int 0) (AVal.int 0) =
        AVal.int ((s.val + 2 ^ (s.val + 19) : Nat) : Int)) ∧
    (∀ s : Fin 53,
      zstd_fse_decorate_entry_1280 (AVal.int (s.val : Int)) (AVal.int 2) =
        zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_match_code (AVal.int (s.val : Int)))) ∧
    zstd_fse_decorate_entry_1280 (AVal.int 36) (AVal.int 0) = AVal.int 0 ∧
    zstd_fse_decorate_entry_1280 (AVal.int 32) (AVal.int 1) = AVal.int 0 ∧
    zstd_fse_decorate_entry_1280 (AVal.int 53) (AVal.int 2) = AVal.int 0 := by
  have hll : ∀ s : Fin 36,
      zstd_fse_decorate_entry_1280 (AVal.int (s.val : Int)) (AVal.int 0) =
        zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_literal_code (AVal.int (s.val : Int))) :=
    fin_all_eq (fun k => zstd_fse_decorate_entry_1280 (AVal.int (k : Int)) (AVal.int 0))
      (fun k => zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_literal_code (AVal.int (k : Int))))
      (by omega) rfl
  have hof1 : ∀ s : Fin 32,
      zstd_fse_decorate_entry_1280 (AVal.int (s.val : Int)) (AVal.int 1) =
        zstd_fse_pack_off_1280 (AVal.int (s.val : Int)) (AVal.int 0) (AVal.int 0) :=
    fin_all_eq (fun k => zstd_fse_decorate_entry_1280 (AVal.int (k : Int)) (AVal.int 1))
      (fun k => zstd_fse_pack_off_1280 (AVal.int (k : Int)) (AVal.int 0) (AVal.int 0)) (by omega) rfl
  have hof2 : ∀ s : Fin 32,
      zstd_fse_pack_off_1280 (AVal.int (s.val : Int)) (AVal.int 0) (AVal.int 0) =
        AVal.int ((s.val + 2 ^ (s.val + 19) : Nat) : Int) :=
    fin_all_eq (fun k => zstd_fse_pack_off_1280 (AVal.int (k : Int)) (AVal.int 0) (AVal.int 0))
      (fun k => AVal.int ((k + 2 ^ (k + 19) : Nat) : Int)) (by omega) rfl
  have hml : ∀ s : Fin 53,
      zstd_fse_decorate_entry_1280 (AVal.int (s.val : Int)) (AVal.int 2) =
        zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_match_code (AVal.int (s.val : Int))) :=
    fin_all_eq (fun k => zstd_fse_decorate_entry_1280 (AVal.int (k : Int)) (AVal.int 2))
      (fun k => zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_match_code (AVal.int (k : Int))))
      (by omega) rfl
  exact ⟨hll, fun s => ⟨hof1 s, hof2 s⟩, hml, rfl, rfl, rfl⟩

/-- Wave 16 7-bit carry-free `need` invariant: summing raw packed LL, ML, and OF entries and masking
    with `127` (`% 128`) recovers the exact total sequence bit-width `need_ll + need_ml + need_of`
    with zero carry out of bits `0..6` across all RFC 8878 legal widths (`25 + 25 + 39 = 89 < 128`). -/
theorem carry_free_need_1280_exact
    (ll_w ll_ew ml_w ml_ew of_w of_ow ll_hi ml_hi of_hi : Nat)
    (hllw : ll_w ≤ 9) (hllew : ll_ew ≤ 16)
    (hmlw : ml_w ≤ 9) (hmlew : ml_ew ≤ 16)
    (hofw : of_w ≤ 8) (hofow : of_ow ≤ 31) :
    let ll := (ll_w + ll_ew) + ll_hi * 128
    let ml := (ml_w + ml_ew) + ml_hi * 128
    let of := (of_ow + of_w) + of_hi * 128
    (ll + ml + of) % 128 = (ll_w + ll_ew) + (ml_w + ml_ew) + (of_ow + of_w) ∧
    (ll_w + ll_ew) + (ml_w + ml_ew) + (of_ow + of_w) ≤ 89 := by
  omega

/-! ## Section 8: Wave 17 Zstd Invariants (X1 Batch Budget, `wbt` LUT, Bit-39 Sentinel, `tab3` Burst & FSE Zero-Run) -/

private theorem aFxAddInt_nat_w17 (a b : Nat) (hsum : a + b < 2 ^ 60) :
    aFxAddInt (a : Int) (b : Int) = ((a + b : Nat) : Int) := by
  unfold aFxAddInt
  rw [aFxWrap_eq_self (a : Int) (by omega) (by omega),
      aFxWrap_eq_self (b : Int) (by omega) (by omega)]
  have hc : (a : Int) + (b : Int) = ((a + b : Nat) : Int) := by omega
  rw [hc]
  exact aFxWrap_eq_self ((a + b : Nat) : Int) (by omega) (by omega)

private theorem aFxMulInt_nat_w17 (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) (hprod : a * b < 2 ^ 60) :
    aFxMulInt (a : Int) (b : Int) = ((a * b : Nat) : Int) := by
  unfold aFxMulInt
  rw [aFxWrap_eq_self (a : Int) (by omega) (by omega),
      aFxWrap_eq_self (b : Int) (by omega) (by omega)]
  have hc : (a : Int) * (b : Int) = ((a * b : Nat) : Int) := (Int.natCast_mul a b).symm
  rw [hc]
  exact aFxWrap_eq_self ((a * b : Nat) : Int) (by omega) (by omega)

/-- Group A (`quad4-x1-nb`): For ALL Huffman depths `1 <= depth <= 11` (`sh = 64 - depth in 53..63`,
    specifically `sh = 54 -> 1310` for `depth = 10`) and ALL `md >= 0`, `ma >= 0`, the extracted
    X1 batch-budget formula guarantees floor-safety `(nb - 1) * 5 * depth <= md`, cursor-cap
    `nb * 64 <= ma`, and forward progress `1 <= nb` whenever `ma >= 64`. -/
theorem extracted_quad4_x1_nb_floor_safe (depth md ma : Nat)
    (hd1 : 1 ≤ depth) (hd11 : depth ≤ 11)
    (hmd : md < 2 ^ 45) (hma : ma < 2 ^ 45) :
    let sh : Int := ((64 - depth : Nat) : Int)
    let nb := zstd_huff_quad4_x1_nb_typed (md : Int) (ma : Int) sh
    0 ≤ nb ∧
    nb * 64 ≤ (ma : Int) ∧
    (nb - 1) * (5 * (depth : Int)) ≤ (md : Int) ∧
    (64 ≤ ma → 1 ≤ nb) := by
  intro sh nb
  have hsh_lo : 53 ≤ 64 - depth := by omega
  have hsh_hi : 64 - depth ≤ 63 := by omega
  have hmdW : aFxWrap (md : Int) = (md : Int) := aFxWrap_eq_self _ (by omega) (by omega)
  have h0W : aFxWrap (0 : Int) = 0 := aFxWrap_eq_self 0 (by omega) (by omega)
  have hshW : aFxWrap sh = sh := aFxWrap_eq_self sh (by omega) (by omega)
  have h53W : aFxWrap (53 : Int) = 53 := aFxWrap_eq_self 53 (by omega) (by omega)
  have h54W : aFxWrap (54 : Int) = 54 := aFxWrap_eq_self 54 (by omega) (by omega)
  have hcap : aFxShrInt (ma : Int) 6 = ((ma / 64 : Nat) : Int) := by
    change aFxShrInt (ma : Int) ((6 : Nat) : Int) = _
    rw [aFxShrInt_nat ma 6 (by omega) (by omega), Nat.shiftRight_eq_div_pow]
  have hmult_step : ∀ mult : Nat, mult ≤ 1456 → 5 * depth * mult ≤ 65536 →
      let est := zstd_huff_quad4_x1_est_typed (md : Int) (mult : Int)
      let res := zstd_huff_quad4_x1_min_typed ((ma / 64 : Nat) : Int) est
      0 ≤ res ∧ res * 64 ≤ (ma : Int) ∧ (res - 1) * (5 * (depth : Int)) ≤ (md : Int) ∧ (64 ≤ ma → 1 ≤ res) := by
    intro mult hmult_le hsafe
    have hprod_lt : md * mult < 2 ^ 60 := by
      have h1 : md * mult ≤ md * 1456 := Nat.mul_le_mul_left md hmult_le
      omega
    have hest : zstd_huff_quad4_x1_est_typed (md : Int) (mult : Int) =
        ((1 + (md * mult) / 65536 : Nat) : Int) := by
      unfold zstd_huff_quad4_x1_est_typed
      rw [aFxMulInt_nat_w17 md mult (by omega) (by omega) hprod_lt]
      change aFxAddInt ((1 : Nat) : Int) (aFxShrInt ((md * mult : Nat) : Int) ((16 : Nat) : Int)) = _
      rw [aFxShrInt_nat (md * mult) 16 hprod_lt (by omega), Nat.shiftRight_eq_div_pow]
      have hdiv_lt : (md * mult) / 2 ^ 16 < 2 ^ 59 := by
        have : (md * mult) / 2 ^ 16 ≤ md * mult := Nat.div_le_self _ _
        have : md * mult ≤ md * 1456 := Nat.mul_le_mul_left md hmult_le
        omega
      exact aFxAddInt_nat_w17 1 ((md * mult) / 2 ^ 16) (by omega)
    have hq_safe : ((md * mult) / 65536) * (5 * depth) ≤ md := by
      have hq1 : ((md * mult) / 65536) * 65536 ≤ md * mult := Nat.div_mul_le_self (md * mult) 65536
      have hq2 : (((md * mult) / 65536) * (5 * depth)) * 65536 ≤ md * 65536 := by
        calc (((md * mult) / 65536) * (5 * depth)) * 65536
            = (((md * mult) / 65536) * 65536) * (5 * depth) := by rw [Nat.mul_right_comm]
          _ ≤ (md * mult) * (5 * depth) := Nat.mul_le_mul_right (5 * depth) hq1
          _ = md * (5 * depth * mult) := by rw [Nat.mul_assoc, Nat.mul_comm mult (5 * depth)]
          _ ≤ md * 65536 := Nat.mul_le_mul_left md hsafe
      exact Nat.le_of_mul_le_mul_right hq2 (by omega)
    dsimp only
    rw [hest]
    unfold zstd_huff_quad4_x1_min_typed
    have hcapW : aFxWrap ((ma / 64 : Nat) : Int) = ((ma / 64 : Nat) : Int) :=
      aFxWrap_eq_self _ (by omega) (by omega)
    have hestW : aFxWrap ((1 + (md * mult) / 65536 : Nat) : Int) = ((1 + (md * mult) / 65536 : Nat) : Int) := by
      have hq_le : (md * mult) / 65536 ≤ md := by
        have : (md * mult) / 65536 ≤ ((md * mult) / 65536) * (5 * depth) :=
          Nat.le_mul_of_pos_right _ (by omega)
        omega
      exact aFxWrap_eq_self _ (by omega) (by omega)
    rw [hcapW, hestW]
    split
    · rename_i hlt
      have hcap_le_q : ma / 64 ≤ (md * mult) / 65536 := by omega
      have hnat_bound : (ma / 64 - 1) * (5 * depth) ≤ md := by
        have : (ma / 64 - 1) * (5 * depth) ≤ ((md * mult) / 65536) * (5 * depth) :=
          Nat.mul_le_mul_right (5 * depth) (by omega)
        omega
      have hint_bound : (((ma / 64 : Nat) : Int) - 1) * (5 * (depth : Int)) ≤ (md : Int) := by
        by_cases h0 : ma / 64 = 0
        · rw [h0]
          change ((0 : Int) - 1) * (5 * (depth : Int)) ≤ (md : Int)
          omega
        · have hc : (((ma / 64 : Nat) : Int) - 1) * (5 * (depth : Int)) =
              (((ma / 64 - 1) * (5 * depth) : Nat) : Int) := by
            rw [Int.natCast_mul]
            have h1 : (((ma / 64 - 1 : Nat) : Int)) = ((ma / 64 : Nat) : Int) - 1 := by omega
            have h2 : (((5 * depth : Nat) : Int)) = 5 * (depth : Int) := by omega
            rw [h1, h2]
          rw [hc]; omega
      exact ⟨by omega, by omega, hint_bound, by intro hma64; omega⟩
    · have hint_bound : (((1 + (md * mult) / 65536 : Nat) : Int) - 1) * (5 * (depth : Int)) ≤ (md : Int) := by
        have hc : (((1 + (md * mult) / 65536 : Nat) : Int) - 1) * (5 * (depth : Int)) =
            ((((md * mult) / 65536) * (5 * depth) : Nat) : Int) := by
          rw [Int.natCast_mul]
          have h1 : ((((md * mult) / 65536 : Nat) : Int)) = ((1 + (md * mult) / 65536 : Nat) : Int) - 1 := by omega
          have h2 : (((5 * depth : Nat) : Int)) = 5 * (depth : Int) := by omega
          rw [h1, h2]
        rw [hc]; omega
      exact ⟨by omega, by omega, hint_bound, by intro _; omega⟩
  have hnb_eq : nb = zstd_huff_quad4_x1_min_typed ((ma / 64 : Nat) : Int)
      (zstd_huff_quad4_x1_est_typed (md : Int) (zstd_huff_quad4_x1_mult_typed sh)) := by
    change zstd_huff_quad4_x1_nb_typed (md : Int) (ma : Int) sh = _
    unfold zstd_huff_quad4_x1_nb_typed
    rw [hmdW, h0W, hcap]
    have hnot : ¬((md : Int) < 0) := by omega
    simp only [hnot, ↓reduceDIte]
  rw [hnb_eq]
  unfold zstd_huff_quad4_x1_mult_typed
  rw [hshW, h53W, h54W]
  by_cases hd11_eq : depth = 11
  · have hcond : sh ≤ 53 := by omega
    simp only [hcond, ↓reduceDIte]
    exact hmult_step 1191 (by omega) (by omega)
  · have hnot53 : ¬(sh ≤ 53) := by omega
    simp only [hnot53, ↓reduceDIte]
    by_cases hd10_eq : depth = 10
    · have hcond : sh = 54 := by omega
      simp only [hcond, ↓reduceDIte]
      exact hmult_step 1310 (by omega) (by omega)
    · have hnot54 : ¬(sh = 54) := by omega
      simp only [hnot54, ↓reduceDIte]
      have hd9 : depth ≤ 9 := by omega
      have hsafe9 : 5 * depth * 1456 ≤ 65536 := by omega
      exact hmult_step 1456 (by omega) hsafe9

/-- Group A (`quad4-x1-nb`): Negative above-floor bit budget `md < 0` fails closed to `0` batches. -/
theorem extracted_quad4_x1_nb_neg_zero (md ma sh : Int)
    (hmd_lo : -(2 ^ 60 : Int) ≤ md) (hmd_neg : md < 0) :
    zstd_huff_quad4_x1_nb_typed md ma sh = 0 := by
  unfold zstd_huff_quad4_x1_nb_typed
  rw [aFxWrap_eq_self md hmd_lo (by omega), aFxWrap_eq_self 0 (by omega) (by omega)]
  simp only [hmd_neg, ↓reduceDIte]

private theorem log2_eq_of_bounds (i k : Nat) (hlo : 2 ^ k ≤ i) (hhi : i < 2 ^ (k + 1)) :
    Nat.log2 i = k := by
  have hpos : i ≠ 0 := by
    have : 1 ≤ 2 ^ k := Nat.one_le_two_pow
    omega
  have h1 : k ≤ Nat.log2 i := (Nat.le_log2 hpos).mpr hlo
  have h2 : Nat.log2 i < k + 1 := (Nat.log2_lt hpos).mpr hhi
  omega

/-- Group B1 (`wbt` FSE LUT indexing): Proves the exact `mk-fse-wb-rodata` bijection
    `i = 2 * sz + n` across ALL `lg in 5..9`, `c in 1..sz`, `t in 0..c-1` (`n = c + t`),
    exact inverse recovery of `(lg, sz, n)` from `Nat.log2 i`, global injectivity, and tight
    extracted byte-offset ceilings (`<= 4092` for `lg = 5..8`, `<= 8188` for `lg = 9`, `< 8192`). -/
theorem extracted_wbt_rodata_bijection_and_bounds (lg c t : Nat)
    (hlg5 : 5 ≤ lg) (hlg9 : lg ≤ 9)
    (hc1 : 1 ≤ c) (hcsz : c ≤ 2 ^ lg) (ht : t < c) :
    let sz := 2 ^ lg
    let n := c + t
    let i := 2 * sz + n
    let off := zstd_fse_fse_wbt_off_fn_typed (sz : Int) (n : Int)
    1 ≤ n ∧ n < 2 * sz ∧
    2 ^ (lg + 1) < i ∧ i < 2 ^ (lg + 2) ∧
    Nat.log2 i = lg + 1 ∧
    i - 2 ^ Nat.log2 i = n ∧
    Nat.log2 i - 1 = lg ∧
    2 ^ Nat.log2 i / 2 = sz ∧
    (∀ lg' n', 5 ≤ lg' → lg' ≤ 9 → 1 ≤ n' → n' < 2 * 2 ^ lg' →
      2 * 2 ^ lg + n = 2 * 2 ^ lg' + n' → lg = lg' ∧ n = n') ∧
    off = ((4 * i : Nat) : Int) ∧
    off % 4 = 0 ∧
    (lg ≤ 8 → off ≤ 4092 ∧ off + 4 ≤ 4096) ∧
    (lg = 9 → off ≤ 8188 ∧ off + 4 ≤ 8192) ∧
    off < 8192 ∧ off + 4 ≤ 8192 := by
  intro sz n i off
  have _ := hlg5; have _ := hc1
  have hsz_le512 : sz ≤ 512 := by
    change 2 ^ lg ≤ 2 ^ 9
    exact Nat.pow_le_pow_right (by decide) hlg9
  have hpow1 : 2 ^ (lg + 1) = 2 * sz := by
    show 2 ^ (lg + 1) = 2 * 2 ^ lg
    rw [Nat.pow_succ]; omega
  have hpow2 : 2 ^ (lg + 2) = 4 * sz := by
    show 2 ^ (lg + 1 + 1) = 4 * 2 ^ lg
    rw [Nat.pow_succ, Nat.pow_succ]; omega
  have hn1 : 1 ≤ n := by omega
  have hn_lt : n < 2 * sz := by omega
  have hi_lo : 2 ^ (lg + 1) < i := by omega
  have hi_hi : i < 2 ^ (lg + 2) := by omega
  have hlog : Nat.log2 i = lg + 1 := log2_eq_of_bounds i (lg + 1) (by omega) hi_hi
  have hinj : ∀ lg' n', 5 ≤ lg' → lg' ≤ 9 → 1 ≤ n' → n' < 2 * 2 ^ lg' →
      2 * 2 ^ lg + n = 2 * 2 ^ lg' + n' → lg = lg' ∧ n = n' := by
    intro lg' n' _ _ hn1' hn_lt' heq
    have hp1' : 2 ^ (lg' + 1) = 2 * 2 ^ lg' := by rw [Nat.pow_succ]; omega
    have hp2' : 2 ^ (lg' + 2) = 4 * 2 ^ lg' := by rw [Nat.pow_succ, Nat.pow_succ]; omega
    have hlog' : Nat.log2 (2 * 2 ^ lg' + n') = lg' + 1 :=
      log2_eq_of_bounds _ (lg' + 1) (by omega) (by omega)
    have hlg_eq : lg = lg' := by
      have : Nat.log2 i = Nat.log2 (2 * 2 ^ lg' + n') := congrArg Nat.log2 heq
      rw [hlog, hlog'] at this
      omega
    subst hlg_eq
    exact ⟨rfl, by omega⟩
  have hoff : off = ((4 * i : Nat) : Int) := by
    change zstd_fse_fse_wbt_off_fn_typed (sz : Int) (n : Int) = _
    unfold zstd_fse_fse_wbt_off_fn_typed
    change aFxAddInt (aFxShlInt (sz : Int) ((3 : Nat) : Int)) (aFxShlInt (n : Int) ((2 : Nat) : Int)) = _
    rw [aFxShlInt_nat sz 3 (by omega) (by omega) (by omega),
        aFxShlInt_nat n 2 (by omega) (by omega) (by omega),
        Nat.shiftLeft_eq, Nat.shiftLeft_eq,
        aFxAddInt_nat_w17 (sz * 2 ^ 3) (n * 2 ^ 2) (by omega)]
    congr 1; omega
  have hle8 : lg ≤ 8 → off ≤ 4092 ∧ off + 4 ≤ 4096 := by
    intro h8
    have hsz256 : sz ≤ 256 := by
      change 2 ^ lg ≤ 2 ^ 8
      exact Nat.pow_le_pow_right (by decide) h8
    rw [hoff]; omega
  have heq9 : lg = 9 → off ≤ 8188 ∧ off + 4 ≤ 8192 := by
    intro h9
    rw [hoff]; omega
  refine ⟨hn1, hn_lt, hi_lo, hi_hi, hlog, ?_, ?_, ?_, hinj, hoff, ?_, hle8, heq9, ?_, ?_⟩
  · rw [hlog, hpow1]; omega
  · rw [hlog]; omega
  · rw [hlog, hpow1]; omega
  · rw [hoff]; omega
  · rw [hoff]; omega
  · rw [hoff]; omega

private theorem pack_len_1280_val_w17 (w b bl ew : Nat)
    (hw : w ≤ 9) (hb : b < 512) (hbl : bl < 131072) (hew : ew ≤ 16) :
    zstd_fse_pack_len_1280_typed (w : Int) (b : Int) ((bl * 32 + ew : Nat) : Int) =
      (((w + ew) + w * 2 ^ 7 + ew * 2 ^ 11 + b * 2 ^ 16 + bl * 2 ^ 42 : Nat) : Int) := by
  unfold zstd_fse_pack_len_1280_typed; dsimp only
  have hcode_lt : bl * 32 + ew < 2 ^ 60 := by omega
  have hew_eq : aFxAndInt ((bl * 32 + ew : Nat) : Int) 31 = (ew : Int) := by
    change aFxAndInt ((bl * 32 + ew : Nat) : Int) ((31 : Nat) : Int) = _
    rw [aFxAndInt_nat (bl * 32 + ew) 31 hcode_lt (by omega)]
    have : 31 = 2 ^ 5 - 1 := by decide
    rw [this, Nat.and_two_pow_sub_one_eq_mod]; congr 1; omega
  have hbl_eq : aFxShrInt ((bl * 32 + ew : Nat) : Int) 5 = (bl : Int) := by
    change aFxShrInt ((bl * 32 + ew : Nat) : Int) ((5 : Nat) : Int) = _
    rw [aFxShrInt_nat (bl * 32 + ew) 5 hcode_lt (by omega), Nat.shiftRight_eq_div_pow]
    congr 1; omega
  rw [hew_eq, hbl_eq, aFxAddInt_nat_w17 w ew (by omega)]
  change aFxOrInt ((w + ew : Nat) : Int)
           (aFxOrInt (aFxShlInt (w : Int) ((7 : Nat) : Int))
             (aFxOrInt (aFxShlInt (ew : Int) ((11 : Nat) : Int))
               (aFxOrInt (aFxShlInt (b : Int) ((16 : Nat) : Int))
                 (aFxShlInt (bl : Int) ((42 : Nat) : Int))))) = _
  rw [aFxShlInt_nat bl 42 (by omega) (by omega) (by omega),
      aFxShlInt_nat b 16 (by omega) (by omega) (by omega),
      aFxShlInt_nat ew 11 (by omega) (by omega) (by omega),
      aFxShlInt_nat w 7 (by omega) (by omega) (by omega)]
  have hbl_v : bl <<< 42 = bl * 2 ^ 42 := Nat.shiftLeft_eq _ _
  have hb_v : b <<< 16 = b * 2 ^ 16 := Nat.shiftLeft_eq _ _
  have hew_v : ew <<< 11 = ew * 2 ^ 11 := Nat.shiftLeft_eq _ _
  have hw_v : w <<< 7 = w * 2 ^ 7 := Nat.shiftLeft_eq _ _
  have ho1 : (b <<< 16) ||| (bl <<< 42) = b * 2 ^ 16 + bl * 2 ^ 42 := by
    rw [pack_or_add _ _ 42 (by rw [hb_v]; omega), hb_v]
  have ho2 : (ew <<< 11) ||| (b * 2 ^ 16 + bl * 2 ^ 42) = ew * 2 ^ 11 + b * 2 ^ 16 + bl * 2 ^ 42 := by
    have hf : b * 2 ^ 16 + bl * 2 ^ 42 = (b + bl * 2 ^ 26) <<< 16 := by
      rw [Nat.shiftLeft_eq, Nat.add_mul, Nat.mul_assoc, ← Nat.pow_add]
    rw [hf, pack_or_add _ _ 16 (by rw [hew_v]; omega), hew_v, Nat.add_mul, Nat.mul_assoc, ← Nat.pow_add, Nat.add_assoc]
  have ho3 : (w <<< 7) ||| (ew * 2 ^ 11 + b * 2 ^ 16 + bl * 2 ^ 42) =
      w * 2 ^ 7 + ew * 2 ^ 11 + b * 2 ^ 16 + bl * 2 ^ 42 := by
    have hf : ew * 2 ^ 11 + b * 2 ^ 16 + bl * 2 ^ 42 = (ew + b * 2 ^ 5 + bl * 2 ^ 31) <<< 11 := by
      rw [Nat.shiftLeft_eq, Nat.add_mul, Nat.add_mul, Nat.mul_assoc, Nat.mul_assoc, ← Nat.pow_add, ← Nat.pow_add]
    rw [hf, pack_or_add _ _ 11 (by rw [hw_v]; omega), hw_v, Nat.add_mul, Nat.add_mul,
        Nat.mul_assoc, Nat.mul_assoc, ← Nat.pow_add, ← Nat.pow_add, ← Nat.add_assoc, ← Nat.add_assoc]
  have ho4 : (w + ew) ||| (w * 2 ^ 7 + ew * 2 ^ 11 + b * 2 ^ 16 + bl * 2 ^ 42) =
      (w + ew) + w * 2 ^ 7 + ew * 2 ^ 11 + b * 2 ^ 16 + bl * 2 ^ 42 := by
    have hf : w * 2 ^ 7 + ew * 2 ^ 11 + b * 2 ^ 16 + bl * 2 ^ 42 =
        (w + ew * 2 ^ 4 + b * 2 ^ 9 + bl * 2 ^ 35) <<< 7 := by
      rw [Nat.shiftLeft_eq, Nat.add_mul, Nat.add_mul, Nat.add_mul,
          Nat.mul_assoc, Nat.mul_assoc, Nat.mul_assoc, ← Nat.pow_add, ← Nat.pow_add, ← Nat.pow_add]
    rw [hf, pack_or_add _ _ 7 (by omega), Nat.add_mul, Nat.add_mul, Nat.add_mul,
        Nat.mul_assoc, Nat.mul_assoc, Nat.mul_assoc, ← Nat.pow_add, ← Nat.pow_add, ← Nat.pow_add,
        ← Nat.add_assoc, ← Nat.add_assoc, ← Nat.add_assoc]
  rw [aFxOrInt_nat _ _ (by rw [hb_v]; omega) (by rw [hbl_v]; omega), ho1,
      aFxOrInt_nat _ _ (by rw [hew_v]; omega) (by omega), ho2,
      aFxOrInt_nat _ _ (by rw [hw_v]; omega) (by omega), ho3,
      aFxOrInt_nat _ _ (by omega) (by omega), ho4]

/-- Group B2 (`wbt` entry transition & additive 1280-entry packing): For every `lg in 5..9` and
    cursor `1 <= n < 2 * 2^lg` (including the single-symbol `n >= 2^lg`, `w = 0` case), the
    `mk-fse-wb-rodata` transition `(w, b)` stays strictly in-bounds (`b + bits < 2^lg`), packs
    without overlap into `u32`, and adds carry-free onto pre-tagged LL/ML/OF entries to recover
    `zstd_fse_pack_len_1280_typed` / `pack_off_1280` bit-for-bit. -/
theorem wbt_rodata_entry_pack_exact (lg n ew bl ow : Nat)
    (hlg5 : 5 ≤ lg) (hlg9 : lg ≤ 9)
    (hn1 : 1 ≤ n) (hn_lt : n < 2 * 2 ^ lg)
    (hew : ew ≤ 16) (hbl : bl < 131072) (how : ow ≤ 31) :
    let sz := 2 ^ lg
    let w := fseNbBits lg n
    let b := fseBaseline lg n
    let wbLen := w ||| (w <<< 7) ||| (b <<< 16)
    let wbOff := w ||| (w <<< 7) ||| (b <<< 11)
    w ≤ lg ∧ 2 ^ lg ≤ n * 2 ^ w ∧ b < sz ∧
    (∀ bits, bits < 2 ^ w → b + bits < sz) ∧
    wbLen < 2 ^ 25 ∧
    wbLen = w + w * 2 ^ 7 + b * 2 ^ 16 ∧
    (((ew + ew * 2 ^ 11 + bl * 2 ^ 42) + wbLen : Nat) : Int) =
      zstd_fse_pack_len_1280_typed (w : Int) (b : Int) ((bl * 32 + ew : Nat) : Int) ∧
    (lg ≤ 8 →
      wbOff < 2 ^ 19 ∧
      wbOff = w + w * 2 ^ 7 + b * 2 ^ 11 ∧
      (ow + 2 ^ (ow + 19)) + wbOff = (ow + w) + w * 2 ^ 7 + b * 2 ^ 11 + 2 ^ (ow + 19)) := by
  intro sz w b wbLen wbOff
  have _ := hlg5; have _ := how
  have h2pow : 2 ^ (lg + 1) = 2 * sz := by
    show 2 ^ (lg + 1) = 2 * 2 ^ lg
    rw [Nat.pow_succ]; omega
  have hlog_le : Nat.log2 n ≤ lg := by
    have hlt : Nat.log2 n < lg + 1 := (Nat.log2_lt (by omega)).mpr (by omega)
    omega
  have hsum : Nat.log2 n + w = lg := by
    change Nat.log2 n + fseNbBits lg n = lg
    unfold fseNbBits; omega
  have hlb : 2 ^ Nat.log2 n ≤ n := Nat.log2_self_le (by omega)
  have hub : n < 2 ^ (Nat.log2 n + 1) := (Nat.log2_lt (by omega)).mp (Nat.lt_succ_self _)
  have hpow_lb : sz ≤ n * 2 ^ w := by
    calc sz = 2 ^ (Nat.log2 n + w) := by rw [hsum]
      _ = 2 ^ Nat.log2 n * 2 ^ w := Nat.pow_add 2 _ _
      _ ≤ n * 2 ^ w := Nat.mul_le_mul_right _ hlb
  have hpow_ub : (n + 1) * 2 ^ w ≤ 2 * sz := by
    calc (n + 1) * 2 ^ w
        ≤ 2 ^ (Nat.log2 n + 1) * 2 ^ w := Nat.mul_le_mul_right _ hub
      _ = 2 ^ (Nat.log2 n + 1 + w) := (Nat.pow_add 2 _ _).symm
      _ = 2 ^ (lg + 1) := by congr 1; omega
      _ = 2 * sz := h2pow
  have hb_eq : b = n * 2 ^ w - sz := by
    change fseBaseline lg n = _
    unfold fseBaseline; rw [Nat.shiftLeft_eq]
  have hstep_ub : b + 2 ^ w ≤ sz := by
    have : n * 2 ^ w + 2 ^ w = (n + 1) * 2 ^ w := by rw [Nat.add_mul, Nat.one_mul]
    omega
  have h2w_pos : 1 ≤ 2 ^ w := Nat.one_le_two_pow
  have hb_lt : b < sz := by omega
  have hw_le : w ≤ lg := by
    change fseNbBits lg n ≤ lg
    unfold fseNbBits; omega
  have hsz_le512 : sz ≤ 512 := by
    change 2 ^ lg ≤ 2 ^ 9
    exact Nat.pow_le_pow_right (by decide) hlg9
  have hwbLen_eq : wbLen = w + w * 2 ^ 7 + b * 2 ^ 16 := by
    change (w ||| (w <<< 7)) ||| (b <<< 16) = _
    rw [pack_or_add w w 7 (by omega), pack_or_add (w + w * 2 ^ 7) b 16 (by omega)]
  have hpack_len : zstd_fse_pack_len_1280_typed (w : Int) (b : Int) ((bl * 32 + ew : Nat) : Int) =
      (((ew + ew * 2 ^ 11 + bl * 2 ^ 42) + wbLen : Nat) : Int) := by
    rw [pack_len_1280_val_w17 w b bl ew (by omega) (by omega) hbl hew, hwbLen_eq]
    congr 1; omega
  have hof_part : lg ≤ 8 →
      wbOff < 2 ^ 19 ∧
      wbOff = w + w * 2 ^ 7 + b * 2 ^ 11 ∧
      (ow + 2 ^ (ow + 19)) + wbOff = (ow + w) + w * 2 ^ 7 + b * 2 ^ 11 + 2 ^ (ow + 19) := by
    intro h8
    have hsz256 : sz ≤ 256 := by
      change 2 ^ lg ≤ 2 ^ 8
      exact Nat.pow_le_pow_right (by decide) h8
    have hwbOff_eq : wbOff = w + w * 2 ^ 7 + b * 2 ^ 11 := by
      change (w ||| (w <<< 7)) ||| (b <<< 11) = _
      rw [pack_or_add w w 7 (by omega), pack_or_add (w + w * 2 ^ 7) b 11 (by omega)]
    refine ⟨by rw [hwbOff_eq]; omega, hwbOff_eq, by rw [hwbOff_eq]; omega⟩
  exact ⟨hw_le, hpow_lb, hb_lt, fun bits hbits => by omega,
         by rw [hwbLen_eq]; omega, hwbLen_eq, hpack_len.symm, hof_part⟩

private theorem testBit_split3 (a b c j : Nat) (ha : a < 2 ^ 25) (hb : b < 2 ^ 15) :
    (a + b * 2 ^ 25 + c * 2 ^ 40).testBit j =
      if j < 25 then a.testBit j
      else if j < 40 then b.testBit (j - 25)
      else c.testBit (j - 40) := by
  have hsum : a + b * 2 ^ 25 + c * 2 ^ 40 = 2 ^ 25 * (b + 2 ^ 15 * c) + a := by
    have h40 : 2 ^ 40 = 2 ^ 25 * 2 ^ 15 := (Nat.pow_add 2 25 15).symm
    rw [h40]; omega
  rw [hsum, Nat.testBit_two_pow_mul_add _ ha]
  split
  · rfl
  · rename_i hge25
    rw [Nat.add_comm b (2 ^ 15 * c), Nat.testBit_two_pow_mul_add _ hb]
    split
    · rename_i hlt15
      have hlt40 : j < 40 := by omega
      simp only [hlt40, ↓reduceIte]
    · rename_i hge15
      have hn40 : ¬(j < 40) := by omega
      have hsub : j - 25 - 15 = j - 40 := by omega
      simp only [hn40, ↓reduceIte, hsub]

private theorem testBit_hi_clear_mask (j : Nat) :
    (576459652825350143 : Nat).testBit j = (decide (j < 25) || decide (40 ≤ j ∧ j < 59)) := by
  have hdecomp : (576459652825350143 : Nat) = (2 ^ 25 - 1) + 0 * 2 ^ 25 + (2 ^ 19 - 1) * 2 ^ 40 := by
    simp only [Nat.reducePow]
  rw [hdecomp, testBit_split3 _ _ _ j (by simp only [Nat.reducePow]; omega) (by omega)]
  split
  · rename_i h25
    rw [Nat.testBit_two_pow_sub_one]; simp [h25]
  · rename_i hn25
    split
    · rename_i h40
      simp only [Nat.zero_testBit]
      have h1 : ¬(j < 25) := hn25
      have h2 : ¬(40 ≤ j ∧ j < 59) := by omega
      simp [h1, h2]
    · rename_i hn40
      rw [Nat.testBit_two_pow_sub_one]
      have h1 : ¬(j < 25) := hn25
      have h2 : (j - 40 < 19) ↔ (40 ≤ j ∧ j < 59) := by omega
      simp [h1, h2]

private theorem testBit_hi_sentinel (j : Nat) :
    (549755813888 : Nat).testBit j = decide (39 = j) := by
  have hpow : (549755813888 : Nat) = 2 ^ 39 := by simp only [Nat.reducePow]
  rw [hpow, Nat.testBit_two_pow]

/-- Group B3 (CRITICAL-1 bit-39 sentinel + clear mask `0x7ffff0001ffffff` disjointness):
    Proves that bit-39 sentinel `549755813888 = 2^39` and bits-`25..39` clear mask
    `576459652825350143` are 100% disjoint from ALL 1280-entry payloads (`0..24` and `40..58`,
    including every `zstd_fse_pack_len_1280_typed` entry) AND ALL `wbt` cursors `cur <= 8192`
    (including `c = 512` post-increment `8188 + 4 = 8192 = 2^13` at bit 38). -/
theorem extracted_fse_hi_sentinel_and_mask_disjoint
    (lo hi cur width base bl ew : Nat)
    (hlo : lo < 2 ^ 25) (hhi : hi < 2 ^ 19) (hcur : cur ≤ 8192)
    (hw : width ≤ 9) (hb : base < 512) (hbl : bl < 131072) (hew : ew ≤ 16) :
    let payload := lo + hi * 2 ^ 40
    let withCur := payload ||| (cur <<< 25)
    let packed := zstd_fse_pack_len_1280_typed (width : Int) (base : Int) ((bl * 32 + ew : Nat) : Int)
    payload < 2 ^ 59 ∧
    withCur < 2 ^ 59 ∧
    zstd_fse_fse_hi_clear_typed (payload : Int) = (payload : Int) ∧
    zstd_fse_fse_hi_clear_typed (withCur : Int) = (payload : Int) ∧
    zstd_fse_fse_hi_clear_typed (zstd_fse_fse_hi_stamp_sentinel_typed (withCur : Int)) = (payload : Int) ∧
    zstd_fse_fse_hi_test_sentinel_typed (payload : Int) = false ∧
    zstd_fse_fse_hi_test_sentinel_typed (withCur : Int) = false ∧
    zstd_fse_fse_hi_test_sentinel_typed (zstd_fse_fse_hi_stamp_sentinel_typed (withCur : Int)) = true ∧
    (cur < 8192 → (withCur >>> 25) % 8192 = cur) ∧
    zstd_fse_fse_hi_clear_typed packed = packed ∧
    zstd_fse_fse_hi_test_sentinel_typed packed = false := by
  intro payload withCur packed
  have hpay_lt : payload < 2 ^ 59 := by
    have h59 : 2 ^ 59 = 2 ^ 19 * 2 ^ 40 := (Nat.pow_add 2 19 40).symm
    have : hi * 2 ^ 40 + 2 ^ 40 ≤ 2 ^ 19 * 2 ^ 40 := by
      have : (hi + 1) * 2 ^ 40 ≤ 2 ^ 19 * 2 ^ 40 := Nat.mul_le_mul_right (2 ^ 40) (by omega)
      rw [Nat.add_mul, Nat.one_mul] at this; exact this
    simp only [Nat.reducePow] at hlo ⊢; omega
  have hwithCur_eq : withCur = lo + cur * 2 ^ 25 + hi * 2 ^ 40 := by
    apply Nat.eq_of_testBit_eq
    intro j
    have hpay_s : payload = lo + 0 * 2 ^ 25 + hi * 2 ^ 40 := by omega
    have hcur_lt15 : cur < 2 ^ 15 := by simp only [Nat.reducePow]; omega
    change (payload ||| (cur <<< 25)).testBit j = _
    rw [Nat.testBit_or, hpay_s, testBit_split3 lo 0 hi j hlo (by omega),
        testBit_split3 lo cur hi j hlo hcur_lt15, Nat.testBit_shiftLeft]
    by_cases h25 : j < 25
    · have hn : ¬(25 ≤ j) := by omega
      simp [h25, hn]
    · by_cases h40 : j < 40
      · have hge : 25 ≤ j := by omega
        simp [h25, h40, hge]
      · have hge : 25 ≤ j := by omega
        have hc0 : cur.testBit (j - 25) = false :=
          Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hcur_lt15 (Nat.pow_le_pow_right (by decide) (by omega)))
        simp [h25, h40, hge, hc0]
  have hwithCur_lt : withCur < 2 ^ 59 := by
    rw [hwithCur_eq]
    have h1 : lo < 2 ^ 25 := hlo
    have h2 : cur ≤ 8192 := hcur
    have h3 : hi < 2 ^ 19 := hhi
    simp only [Nat.reducePow] at h1 h3 ⊢; omega
  have hclear_gen : ∀ (a b c : Nat), a < 2 ^ 25 → b < 2 ^ 15 → c < 2 ^ 19 →
      zstd_fse_fse_hi_clear_typed ((a + b * 2 ^ 25 + c * 2 ^ 40 : Nat) : Int) = ((a + c * 2 ^ 40 : Nat) : Int) := by
    intro a b c ha hb hc
    have hlt60 : a + b * 2 ^ 25 + c * 2 ^ 40 < 2 ^ 60 := by
      simp only [Nat.reducePow] at ha hb hc ⊢; omega
    unfold zstd_fse_fse_hi_clear_typed
    change aFxAndInt ((a + b * 2 ^ 25 + c * 2 ^ 40 : Nat) : Int) ((576459652825350143 : Nat) : Int) = _
    rw [aFxAndInt_nat _ _ hlt60 (by simp only [Nat.reducePow]; omega)]
    congr 1
    apply Nat.eq_of_testBit_eq
    intro j
    have hac : a + c * 2 ^ 40 = a + 0 * 2 ^ 25 + c * 2 ^ 40 := by omega
    rw [Nat.testBit_and, testBit_split3 a b c j ha hb, testBit_hi_clear_mask j,
        hac, testBit_split3 a 0 c j ha (by omega)]
    by_cases h25 : j < 25
    · simp [h25]
    · by_cases h40 : j < 40
      · have hn40 : ¬(40 ≤ j ∧ j < 59) := by omega
        simp [h25, h40, hn40]
      · by_cases h59 : j < 59
        · have h4059 : 40 ≤ j ∧ j < 59 := by omega
          simp [h25, h40, h4059]
        · have hn59 : ¬(40 ≤ j ∧ j < 59) := by omega
          have hc0 : c.testBit (j - 40) = false :=
            Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hc (Nat.pow_le_pow_right (by decide) (by omega)))
          simp [h25, h40, hn59, hc0]
  have hcur_lt15 : cur < 2 ^ 15 := by simp only [Nat.reducePow]; omega
  have hclear_pay : zstd_fse_fse_hi_clear_typed (payload : Int) = (payload : Int) := by
    have : payload = lo + 0 * 2 ^ 25 + hi * 2 ^ 40 := by omega
    rw [this]; exact hclear_gen lo 0 hi hlo (by omega) hhi
  have hclear_cur : zstd_fse_fse_hi_clear_typed (withCur : Int) = (payload : Int) := by
    rw [hwithCur_eq]; exact hclear_gen lo cur hi hlo hcur_lt15 hhi
  have hstamp_eq : zstd_fse_fse_hi_stamp_sentinel_typed (withCur : Int) =
      ((lo + (cur + 2 ^ 14) * 2 ^ 25 + hi * 2 ^ 40 : Nat) : Int) := by
    unfold zstd_fse_fse_hi_stamp_sentinel_typed
    change aFxOrInt (withCur : Int) ((549755813888 : Nat) : Int) = _
    rw [aFxOrInt_nat withCur 549755813888 (by simp only [Nat.reducePow] at hwithCur_lt ⊢; omega)
          (by simp only [Nat.reducePow]; omega)]
    congr 1
    apply Nat.eq_of_testBit_eq
    intro j
    have hcur14_lt : cur + 2 ^ 14 < 2 ^ 15 := by simp only [Nat.reducePow]; omega
    rw [Nat.testBit_or, hwithCur_eq, testBit_split3 lo cur hi j hlo hcur_lt15,
        testBit_hi_sentinel j, testBit_split3 lo (cur + 2 ^ 14) hi j hlo hcur14_lt]
    by_cases h25 : j < 25
    · have hne : ¬(39 = j) := by omega
      simp [h25, hne]
    · by_cases h40 : j < 40
      · have hcur_add : cur + 2 ^ 14 = 2 ^ 14 * 1 + cur := by omega
        have hcur_lt14 : cur < 2 ^ 14 := by simp only [Nat.reducePow]; omega
        rw [hcur_add, Nat.testBit_two_pow_mul_add _ hcur_lt14]
        by_cases h39 : j = 39
        · subst h39
          have hcur14 : cur.testBit (39 - 25) = false := Nat.testBit_lt_two_pow hcur_lt14
          simp [h25, h40, hcur14]
        · have hlt14 : j - 25 < 14 := by omega
          have hne39 : ¬(39 = j) := by omega
          simp [h25, h40, hlt14, hne39]
      · have hne : ¬(39 = j) := by omega
        simp [h25, h40, hne]
  have hclear_stamp : zstd_fse_fse_hi_clear_typed (zstd_fse_fse_hi_stamp_sentinel_typed (withCur : Int)) = (payload : Int) := by
    rw [hstamp_eq]
    exact hclear_gen lo (cur + 2 ^ 14) hi hlo (by simp only [Nat.reducePow]; omega) hhi
  have htest_gen : ∀ (a b c : Nat), a < 2 ^ 25 → b < 2 ^ 15 → c < 2 ^ 19 →
      zstd_fse_fse_hi_test_sentinel_typed ((a + b * 2 ^ 25 + c * 2 ^ 40 : Nat) : Int) = b.testBit 14 := by
    intro a b c ha hb hc
    have hlt60 : a + b * 2 ^ 25 + c * 2 ^ 40 < 2 ^ 60 := by
      simp only [Nat.reducePow] at ha hb hc ⊢; omega
    unfold zstd_fse_fse_hi_test_sentinel_typed
    change (!(decide (aFxWrap (aFxAndInt ((a + b * 2 ^ 25 + c * 2 ^ 40 : Nat) : Int) ((549755813888 : Nat) : Int)) = aFxWrap 0))) = _
    rw [aFxAndInt_nat _ _ hlt60 (by simp only [Nat.reducePow]; omega)]
    have hand_eq : (a + b * 2 ^ 25 + c * 2 ^ 40) &&& 549755813888 = if b.testBit 14 then 549755813888 else 0 := by
      apply Nat.eq_of_testBit_eq
      intro j
      rw [Nat.testBit_and, testBit_split3 a b c j ha hb, testBit_hi_sentinel j]
      by_cases h39 : 39 = j
      · subst h39
        cases hbit : b.testBit 14 <;> simp [testBit_hi_sentinel]
      · cases hbit : b.testBit 14 <;> simp [h39, testBit_hi_sentinel]
    rw [hand_eq, aFxWrap_eq_self 0 (by omega) (by omega)]
    cases hb14 : b.testBit 14
    · simp only [Bool.false_eq_true, ↓reduceIte, Int.natCast_zero, aFxWrap_eq_self 0 (by omega) (by omega),
                 decide_true, Bool.not_true]
    · have hne : ((549755813888 : Nat) : Int) ≠ 0 := by omega
      have hws : aFxWrap ((549755813888 : Nat) : Int) = ((549755813888 : Nat) : Int) :=
        aFxWrap_eq_self _ (by omega) (by omega)
      simp only [↓reduceIte, hws, decide_eq_false hne, Bool.not_false]
  have htest_pay : zstd_fse_fse_hi_test_sentinel_typed (payload : Int) = false := by
    have : payload = lo + 0 * 2 ^ 25 + hi * 2 ^ 40 := by omega
    rw [this, htest_gen lo 0 hi hlo (by omega) hhi]; rfl
  have htest_cur : zstd_fse_fse_hi_test_sentinel_typed (withCur : Int) = false := by
    rw [hwithCur_eq, htest_gen lo cur hi hlo hcur_lt15 hhi]
    exact Nat.testBit_lt_two_pow (by simp only [Nat.reducePow]; omega)
  have htest_stamp : zstd_fse_fse_hi_test_sentinel_typed (zstd_fse_fse_hi_stamp_sentinel_typed (withCur : Int)) = true := by
    rw [hstamp_eq, htest_gen lo (cur + 2 ^ 14) hi hlo (by simp only [Nat.reducePow]; omega) hhi]
    have hcur_add : cur + 2 ^ 14 = 2 ^ 14 * 1 + cur := by omega
    rw [hcur_add, Nat.testBit_two_pow_mul_add _ (by simp only [Nat.reducePow]; omega)]
    simp
  have hcur_extract : cur < 8192 → (withCur >>> 25) % 8192 = cur := by
    intro hlt8192
    rw [hwithCur_eq, Nat.shiftRight_eq_div_pow]
    have hfactor : lo + cur * 2 ^ 25 + hi * 2 ^ 40 = lo + (cur + hi * 2 ^ 15) * 2 ^ 25 := by
      rw [Nat.add_mul, Nat.mul_assoc, ← Nat.pow_add, Nat.add_assoc]
    have hdiv : (lo + cur * 2 ^ 25 + hi * 2 ^ 40) / 2 ^ 25 = cur + hi * 2 ^ 15 := by
      rw [hfactor, Nat.add_mul_div_right _ _ (Nat.two_pow_pos 25), Nat.div_eq_of_lt hlo, Nat.zero_add]
    rw [hdiv]
    have h15 : hi * 2 ^ 15 = (hi * 4) * 8192 := by simp only [Nat.reducePow]; omega
    rw [h15, Nat.add_mul_mod_self_right, Nat.mod_eq_of_lt hlt8192]
  have hpacked_decomp : ∃ a c : Nat, a < 2 ^ 25 ∧ c < 2 ^ 19 ∧ packed = ((a + 0 * 2 ^ 25 + c * 2 ^ 40 : Nat) : Int) := by
    have hp_val : packed = (((width + ew + width * 2 ^ 7 + ew * 2 ^ 11 + base * 2 ^ 16) + 0 * 2 ^ 25 + (bl * 4) * 2 ^ 40 : Nat) : Int) := by
      change zstd_fse_pack_len_1280_typed (width : Int) (base : Int) ((bl * 32 + ew : Nat) : Int) = _
      rw [pack_len_1280_val_w17 width base bl ew hw hb hbl hew]
      apply congrArg Nat.cast
      have h42 : (bl * 4) * 2 ^ 40 = bl * 2 ^ 42 := by
        rw [Nat.mul_assoc, show (4 : Nat) * 2 ^ 40 = 2 ^ 42 from (Nat.pow_add 2 2 40).symm]
      rw [h42]; omega
    exact ⟨width + ew + width * 2 ^ 7 + ew * 2 ^ 11 + base * 2 ^ 16, bl * 4,
           by simp only [Nat.reducePow]; omega, by simp only [Nat.reducePow]; omega, hp_val⟩
  obtain ⟨pa, pc, hpa, hpc, hp_eq⟩ := hpacked_decomp
  have hpacked_clear : zstd_fse_fse_hi_clear_typed packed = packed := by
    rw [hp_eq, hclear_gen pa 0 pc hpa (by omega) hpc]
    apply congrArg Nat.cast; omega
  have hpacked_test : zstd_fse_fse_hi_test_sentinel_typed packed = false := by
    rw [hp_eq, htest_gen pa 0 pc hpa (by omega) hpc]; rfl
  exact ⟨hpay_lt, hwithCur_lt, hclear_pay, hclear_cur, hclear_stamp,
         htest_pay, htest_cur, htest_stamp, hcur_extract, hpacked_clear, hpacked_test⟩

/-- Group C1 (`tab3` 5-lookup `u32` burst lane-disjointness):
    Proves BOTH `quad4-x2-no0` (`no0 = (mo - 3) >> 4` for `mo >= 19`, `0` for `mo < 19`) guarantees
    `15 * no0 + 1 <= mo` (every 4-byte `u32` store in all 5 lookups of the last step stays strictly
    inside lane `[oa, oa + mo)`) AND `u8-x2-lim16` (`lim16 = limit - 16`) keeps all 5 4-byte `u32`
    stores strictly `< limit`. -/
theorem extracted_tab3_burst_lane_disjoint
    (mo limit oa p0 n n0 n1 n2 n3 n4 : Nat)
    (hmo : mo < 2 ^ 45) (hlim_lo : 16 ≤ limit) (hlim_hi : limit < 2 ^ 45)
    (hn0 : 1 ≤ n0 ∧ n0 ≤ 3) (hn1 : 1 ≤ n1 ∧ n1 ≤ 3) (hn2 : 1 ≤ n2 ∧ n2 ≤ 3)
    (hn3 : 1 ≤ n3 ∧ n3 ≤ 3) (hn4 : 1 ≤ n4 ∧ n4 ≤ 3) :
    let no0 := zstd_huff_quad4_x2_no0_fn_typed (mo : Int)
    let lim16 := zstd_huff_u8_x2_lim16_fn_typed (limit : Int)
    0 ≤ no0 ∧
    (mo < 19 → no0 = 0) ∧
    (19 ≤ mo → 1 ≤ no0 ∧ 15 * no0 + 1 ≤ (mo : Int) ∧ 16 * no0 + 3 ≤ (mo : Int)) ∧
    (1 ≤ n → (n : Int) ≤ no0 →
      let base := oa + 15 * (n - 1)
      let q1 := base + n0
      let q2 := q1 + n1
      let q3 := q2 + n2
      let q4 := q3 + n3
      let q5 := q4 + n4
      base + 4 ≤ oa + mo ∧ q1 + 4 ≤ oa + mo ∧ q2 + 4 ≤ oa + mo ∧
      q3 + 4 ≤ oa + mo ∧ q4 + 4 ≤ oa + mo ∧ q5 ≤ oa + mo) ∧
    0 ≤ lim16 ∧
    lim16 + 16 = (limit : Int) ∧
    ((p0 : Int) ≤ lim16 →
      let r1 := p0 + n0
      let r2 := r1 + n1
      let r3 := r2 + n2
      let r4 := r3 + n3
      let r5 := r4 + n4
      p0 + 4 ≤ limit ∧ r1 + 4 ≤ limit ∧ r2 + 4 ≤ limit ∧
      r3 + 4 ≤ limit ∧ r4 + 4 ≤ limit ∧ r5 < limit) := by
  intro no0 lim16
  have hno0_eq : no0 = if mo < 19 then 0 else (((mo - 3) / 16 : Nat) : Int) := by
    change zstd_huff_quad4_x2_no0_fn_typed (mo : Int) = _
    unfold zstd_huff_quad4_x2_no0_fn_typed
    dsimp only
    rw [aFxWrap_eq_self (mo : Int) (by omega) (by omega), aFxWrap_eq_self 19 (by omega) (by omega)]
    by_cases h19 : mo < 19
    · have hc : (mo : Int) < 19 := by omega
      simp only [h19, hc, ↓reduceDIte, ↓reduceIte]
    · have hc : ¬((mo : Int) < 19) := by omega
      simp only [h19, hc, ↓reduceDIte, ↓reduceIte]
      change aFxShrInt (aFxSubInt (mo : Int) ((3 : Nat) : Int)) ((4 : Nat) : Int) = _
      rw [aFxSubInt_nat mo 3 (by omega) (by omega),
          aFxShrInt_nat (mo - 3) 4 (by omega) (by omega),
          Nat.shiftRight_eq_div_pow]
  have hlim16_eq : lim16 = ((limit - 16 : Nat) : Int) := by
    change zstd_huff_u8_x2_lim16_fn_typed (limit : Int) = _
    unfold zstd_huff_u8_x2_lim16_fn_typed
    exact aFxSubInt_nat limit 16 (by omega) hlim_lo
  rw [hno0_eq, hlim16_eq]
  split
  · rename_i h19
    refine ⟨by omega, fun _ => rfl, fun hge => by omega, fun hn1' hle => by omega,
            by omega, by omega, fun hp0 => by dsimp only; omega⟩
  · rename_i hge19
    have hge : 19 ≤ mo := by omega
    refine ⟨by omega, fun hlt => by omega, fun _ => by omega,
            fun hn1' hle => by dsimp only; omega,
            by omega, by omega, fun hp0 => by dsimp only; omega⟩

/-- Group C2 (`normalized-fast-sc` 2-step zero-run bit budget):
    For ALL `left in 1..512` (covering every sequence FSE `lg <= 9` and Huffman weight FSE `lg <= 6`),
    ALL 32-bit loaded windows `raw32`, and ALL bit offsets `bit`, the extracted RFC 8878 probability
    bit-width `nb = zstd_fse_fse_prob_nb_fn_typed k left low` satisfies `1 <= nb <= 10`, the 2-step
    zero-run path consumes at most `nb + 2 + 2 <= 14 <= 25 <= 32 - (bit & 7)` valid bits inside the
    32-bit window, every extracted bit matches `raw32.testBit` at index `< 32`, and the decoded
    probability `v = dec - 1` lies in `[-1, left]`. -/
theorem extracted_normalized_fast_sc_zero_run_bit_budget
    (left raw32 bit : Nat)
    (hleft1 : 1 ≤ left) (hleft512 : left ≤ 512) :
    let k := Nat.log2 (left + 1)
    let half := 2 ^ k
    let short := 2 * half - 2 - left
    let r := bit % 8
    let w := raw32 >>> r
    let low := w &&& (half - 1)
    let nbEx := zstd_fse_fse_prob_nb_fn_typed (k : Int) (left : Int) (low : Int)
    let nb := nbEx.toNat
    let w1 := w >>> nb
    let r1 := w1 &&& 3
    let r2 := (w1 >>> 2) &&& 3
    let dec := if low < short ∨ !w.testBit k then low else low + half - short
    1 ≤ k ∧ k ≤ 9 ∧
    half ≤ left + 1 ∧ left + 1 < 2 * half ∧
    short < half ∧
    nbEx = ((if low < short then k else k + 1 : Nat) : Int) ∧
    1 ≤ nb ∧ nb ≤ 10 ∧
    r ≤ 7 ∧
    nb + 2 + 2 ≤ 14 ∧ 14 ≤ 25 ∧
    nb + 4 ≤ 32 - r ∧ r + nb + 4 ≤ 21 ∧
    (∀ j, j < nb → w.testBit j = raw32.testBit (r + j) ∧ r + j < 32) ∧
    (∀ j, j < 2 → r1.testBit j = raw32.testBit (r + nb + j) ∧ r + nb + j < 32) ∧
    (∀ j, j < 2 → r2.testBit j = raw32.testBit (r + nb + 2 + j) ∧ r + nb + 2 + j < 32) ∧
    dec ≤ left + 1 := by
  intro k half short r w low nbEx nb w1 r1 r2 dec
  have hk1 : 1 ≤ k := (Nat.le_log2 (by omega)).mpr (by omega)
  have hk9 : k ≤ 9 := by
    have hlt10 : k < 10 := (Nat.log2_lt (by omega)).mpr (by simp only [Nat.reducePow]; omega)
    omega
  have hhalf_lo : half ≤ left + 1 := Nat.log2_self_le (by omega)
  have hhalf_hi : left + 1 < 2 * half := by
    have h := (Nat.log2_lt (by omega)).mp (Nat.lt_succ_self k)
    change left + 1 < 2 ^ (k + 1) at h
    rw [Nat.pow_succ] at h; omega
  have hshort_lt : short < half := by omega
  have hlow_eq : low = w % half := Nat.and_two_pow_sub_one_eq_mod w k
  have hhalf_pos : 0 < half := Nat.two_pow_pos k
  have hlow_lt : low < half := by rw [hlow_eq]; exact Nat.mod_lt w hhalf_pos
  have hnbEx : nbEx = ((if low < short then k else k + 1 : Nat) : Int) := by
    change zstd_fse_fse_prob_nb_fn_typed (k : Int) (left : Int) (low : Int) = _
    unfold zstd_fse_fse_prob_nb_fn_typed
    dsimp only
    have hh_shl : aFxShlInt 1 (k : Int) = (half : Int) := by
      change aFxShlInt ((1 : Nat) : Int) (k : Int) = _
      rw [aFxShlInt_nat 1 k (by omega) (by omega) (by omega), Nat.shiftLeft_eq, Nat.one_mul]
    rw [hh_shl]
    have h2h_shl : aFxShlInt (half : Int) 1 = ((2 * half : Nat) : Int) := by
      change aFxShlInt (half : Int) ((1 : Nat) : Int) = _
      rw [aFxShlInt_nat half 1 (by omega) (by omega) (by omega), Nat.shiftLeft_eq]
      congr 1; omega
    rw [h2h_shl]
    have hsub1 : aFxSubInt ((2 * half : Nat) : Int) 2 = ((2 * half - 2 : Nat) : Int) :=
      aFxSubInt_nat (2 * half) 2 (by omega) (by omega)
    rw [hsub1]
    have hsub2 : aFxSubInt ((2 * half - 2 : Nat) : Int) (left : Int) = (short : Int) :=
      aFxSubInt_nat (2 * half - 2) left (by omega) (by omega)
    rw [hsub2, aFxWrap_eq_self (low : Int) (by omega) (by omega),
        aFxWrap_eq_self (short : Int) (by omega) (by omega)]
    by_cases hls : low < short
    · have hc : (low : Int) < (short : Int) := by omega
      simp only [hls, hc, ↓reduceDIte, ↓reduceIte]
    · have hc : ¬((low : Int) < (short : Int)) := by omega
      simp only [hls, hc, ↓reduceDIte, ↓reduceIte]
      exact aFxAddInt_nat_w17 k 1 (by omega)
  have hnb_val : nb = if low < short then k else k + 1 := by
    change nbEx.toNat = _
    rw [hnbEx, Int.toNat_natCast]
  have hnb1 : 1 ≤ nb := by rw [hnb_val]; split <;> omega
  have hnb10 : nb ≤ 10 := by rw [hnb_val]; split <;> omega
  have hr7 : r ≤ 7 := by omega
  have hbit_w : ∀ j, j < nb → w.testBit j = raw32.testBit (r + j) ∧ r + j < 32 := by
    intro j hj
    exact ⟨Nat.testBit_shiftRight raw32, by omega⟩
  have hbit_r1 : ∀ j, j < 2 → r1.testBit j = raw32.testBit (r + nb + j) ∧ r + nb + j < 32 := by
    intro j hj
    have h3 : (3 : Nat) = 2 ^ 2 - 1 := by decide
    refine ⟨?_, by omega⟩
    change ((w >>> nb) &&& 3).testBit j = _
    rw [h3, Nat.testBit_and, Nat.testBit_two_pow_sub_one, Nat.testBit_shiftRight, Nat.testBit_shiftRight]
    simp only [hj, decide_true, Bool.and_true]
    congr 1; omega
  have hbit_r2 : ∀ j, j < 2 → r2.testBit j = raw32.testBit (r + nb + 2 + j) ∧ r + nb + 2 + j < 32 := by
    intro j hj
    have h3 : (3 : Nat) = 2 ^ 2 - 1 := by decide
    refine ⟨?_, by omega⟩
    change (((w >>> nb) >>> 2) &&& 3).testBit j = _
    rw [h3, Nat.testBit_and, Nat.testBit_two_pow_sub_one, Nat.testBit_shiftRight,
        Nat.testBit_shiftRight, Nat.testBit_shiftRight]
    simp only [hj, decide_true, Bool.and_true]
    congr 1; omega
  have hdec : dec ≤ left + 1 := by
    change (if low < short ∨ !w.testBit k then low else low + half - short) ≤ left + 1
    split <;> omega
  exact ⟨hk1, hk9, hhalf_lo, hhalf_hi, hshort_lt, hnbEx, hnb1, hnb10, hr7,
         by omega, by omega, by omega, by omega, hbit_w, hbit_r1, hbit_r2, hdec⟩

end ZstdFseHuffProof
