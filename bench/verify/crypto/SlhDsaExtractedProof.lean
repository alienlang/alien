-- @alien-proof: extracted
import SlhDsaExtracted

/-!
# FIPS 205 SLH-DSA Extracted Proofs

Machine-checked proofs directly over the compiler-extracted definitions in
`SlhDsaExtracted` (mechanically generated from shipped `lib/crypto_slhdsa_hash.aln`,
`lib/crypto_slhdsa.aln`, and `lib/crypto_slhdsa_internal.aln` via One-Reader slicing
and `alien-lean --typed --import-prelude`).

Proved invariants (11 public theorems, Init-only Lean 4, zero `sorry`, zero `axiom`,
zero `native_decide`; 100% live semantic-mutant bound -- every public theorem has a
dedicated claim-specific planted `.aln` fault kill in `test-crypto-mutants.aln`):
- `adrs_tags_exact_and_distinct`: all 7 FIPS 205 Section 4.2 ADRS domain tags (`0..6`)
  in raw `AVal`, `_typed`, and `AlienNative`, pairwise distinct and bounded in `[0, 7)`
- `slh_params_fips205_table2_exact`: exact per-set FIPS 205 Table 2 correspondence for
  all 12 standardized parameter sets in raw `AVal` and `_typed` (pinning every field:
  `n, h, d, h', a, k, len1, len2, wots_len, m, ka_bytes, tree_bytes, leaf_bytes,
  pk_bytes, sk_bytes, sig_bytes`, family/Cat-1 flags, canonical names, NIST OIDs,
  exact SHA2/SHAKE tuple parity, and pairwise name/OID injectivity)
- `slh_prehash_bits_exact` & `slh_prehash_ok_fips205_sound`: all 8 FIPS 205 Section
  10.2.2 pre-hash collision strengths and all 96 `(ParamSet, PreHash)` pairs enforcing
  `>= 8 * n`-bit strength fail-closed on raw `AVal`
- `tree_idx_step_leaf_sound` & `tree_idx_step_next_sound`: split-64 hypertree index
  exact 64-bit div/mod recomposition `(nextHi * 2^32 + nextLo) * 2^hp + leaf =
  hi * 2^32 + lo`, `< 2^32 < 2^60` fixnum safety, and universal fix61 `AlienNative`
  bridges for all `0 <= hi, lo < 2^32` and `1 <= hp <= 31`
- `bswap32_fx_exact_involutive_bridge`: exact 4-byte reversal on raw `AVal` & `_typed`,
  `[0, 2^32)` closure, involution, and injectivity
- `slhdsa_msg_caps_exact`: exact message-size headroom ceilings (`< 64 MiB`) in Pure
  and Pre-Hash modes
- `pack4_exact_injective_bridge`, `pack4_nib_exact_injective_bridge`,
  `pack_chain4_sched_exact_injective_bridge`: exact 4-lane CT bit-packer arithmetic,
  raw `AVal` == `_typed` bridges, `< 2^60` fixnum safety, and injectivity
-/

namespace SlhDsaExtractedProof

open AlienPrelude
open SlhDsaExtracted

-- ============================================================================
-- 0. Private fixnum & bitwise arithmetic helpers
-- ============================================================================

private theorem aFxWrap_eq_of_in61 (x : Int) (h : -1152921504606846976 <= x /\ x <= 1152921504606846975) :
    aFxWrap x = x := by
  unfold aFxWrap
  change (if x % 2305843009213693952 >= 1152921504606846976 then
    x % 2305843009213693952 - 2305843009213693952 else x % 2305843009213693952) = x
  split <;> omega

private theorem aIsFix_of_in61 (x : Int) (h : -1152921504606846976 <= x /\ x <= 1152921504606846975) :
    aIsFix x = true := by
  simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega

private theorem aIn61_of_in61 (x : Int) (h : -1152921504606846976 <= x /\ x <= 1152921504606846975) :
    aIn61 (AVal.int x) = true := by
  simp only [aIn61, decide_eq_true_eq]; omega

private theorem aIn64_of_in61 (x : Int) (h : -1152921504606846976 <= x /\ x <= 1152921504606846975) :
    aIn64 (AVal.int x) = true := by
  simp only [aIn64, decide_eq_true_eq]; omega

private theorem aFxWrap_nat_lt_pow60 (n : Nat) (hn : n < 1152921504606846976) :
    aFxWrap (n : Int) = (n : Int) :=
  aFxWrap_eq_of_in61 (n : Int) (And.intro (by omega) (by omega))

private theorem emod_nat_lt_pow60_toNat (n : Nat) (hn : n < 1152921504606846976) :
    (Int.emod (n : Int) aFxModVal).toNat = n := by
  have heq : Int.emod (n : Int) aFxModVal = (n : Int) := by
    change (n : Int) % 2305843009213693952 = (n : Int)
    omega
  rw [heq]
  omega

private theorem fdiv_nat_pow2 (n k : Nat) :
    Int.fdiv (n : Int) ((2 : Int) ^ k) = ((n / 2 ^ k : Nat) : Int) := by
  have hpos : (0 : Int) <= (2 : Int) ^ k := Int.pow_nonneg (by decide)
  rw [Int.fdiv_eq_ediv_of_nonneg _ hpos]
  change (n : Int) / ((2 ^ k : Nat) : Int) = ((n / 2 ^ k : Nat) : Int)
  exact (Int.natCast_ediv n (2 ^ k)).symm

private theorem nat_and_255 (n : Nat) : n &&& 255 = n % 256 := by
  have h : (255 : Nat) = 2 ^ 8 - 1 := by decide
  rw [h, Nat.and_two_pow_sub_one_eq_mod]

private theorem nat_shift_or_add (a b k : Nat) (hb : b < 2 ^ k) :
    (a <<< k) ||| b = 2 ^ k * a + b := by
  apply Nat.eq_of_testBit_eq
  intro j
  rw [Nat.testBit_or, Nat.testBit_shiftLeft, Nat.testBit_two_pow_mul_add a hb]
  by_cases hj : j < k
  . have hge : Not (j >= k) := by omega
    simp [hj, hge]
  . have hge : j >= k := by omega
    have hbj : b.testBit j = false :=
      Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hb (Nat.pow_le_pow_right (by decide) hge))
    simp [hj, hge, hbj]

private theorem nat_mul_pow2_or_add (a b k : Nat) (hb : b < 2 ^ k) :
    (a * 2 ^ k) ||| b = a * 2 ^ k + b := by
  have h := nat_shift_or_add a b k hb
  rw [Nat.shiftLeft_eq] at h
  rw [h, Nat.mul_comm]

private theorem pow2_4 : (2 : Nat) ^ 4 = 16 := rfl
private theorem pow2_8 : (2 : Nat) ^ 8 = 256 := rfl
private theorem pow2_12 : (2 : Nat) ^ 12 = 4096 := by
  rw [show (12 : Nat) = 8 + 4 from rfl, Nat.pow_add, pow2_8, pow2_4]
private theorem pow2_16 : (2 : Nat) ^ 16 = 65536 := by
  rw [show (16 : Nat) = 8 + 8 from rfl, Nat.pow_add, pow2_8]
private theorem pow2_24 : (2 : Nat) ^ 24 = 16777216 := by
  rw [show (24 : Nat) = 16 + 8 from rfl, Nat.pow_add, pow2_16, pow2_8]
private theorem pow2_28 : (2 : Nat) ^ 28 = 268435456 := by
  rw [show (28 : Nat) = 24 + 4 from rfl, Nat.pow_add, pow2_24, pow2_4]
private theorem pow2_31 : (2 : Nat) ^ 31 = 2147483648 := by
  rw [show (31 : Nat) = 28 + 3 from rfl, Nat.pow_add, pow2_28]
private theorem pow2_32 : (2 : Nat) ^ 32 = 4294967296 := by
  rw [show (32 : Nat) = 16 + 16 from rfl, Nat.pow_add, pow2_16]

private theorem nat_mul_16_or_add (a b : Nat) (hb : b < 16) : (a * 16) ||| b = a * 16 + b := by
  simpa [pow2_4] using nat_mul_pow2_or_add a b 4 (by rw [pow2_4]; exact hb)

private theorem nat_mul_256_or_add (a b : Nat) (hb : b < 256) : (a * 256) ||| b = a * 256 + b := by
  simpa [pow2_8] using nat_mul_pow2_or_add a b 8 (by rw [pow2_8]; exact hb)

private theorem nat_mul_4096_or_add (a b : Nat) (hb : b < 4096) : (a * 4096) ||| b = a * 4096 + b := by
  simpa [pow2_12] using nat_mul_pow2_or_add a b 12 (by rw [pow2_12]; exact hb)

private theorem nat_mul_65536_or_add (a b : Nat) (hb : b < 65536) : (a * 65536) ||| b = a * 65536 + b := by
  simpa [pow2_16] using nat_mul_pow2_or_add a b 16 (by rw [pow2_16]; exact hb)

private theorem nat_mul_16777216_or_add (a b : Nat) (hb : b < 16777216) :
    (a * 16777216) ||| b = a * 16777216 + b := by
  simpa [pow2_24] using nat_mul_pow2_or_add a b 24 (by rw [pow2_24]; exact hb)

private theorem nat_mul_268435456_or_add (a b : Nat) (hb : b < 268435456) :
    (a * 268435456) ||| b = a * 268435456 + b := by
  simpa [pow2_28] using nat_mul_pow2_or_add a b 28 (by rw [pow2_28]; exact hb)

private theorem aFxShlInt_nat (n k : Nat) (hn : n < 1152921504606846976) (hk : k < 61)
    (hprod : n * 2 ^ k < 1152921504606846976) :
    aFxShlInt (n : Int) (k : Int) = ((n * 2 ^ k : Nat) : Int) := by
  have hwk : aFxWrap (k : Int) = (k : Int) := aFxWrap_nat_lt_pow60 k (by omega)
  have hmodk : ((k : Int).emod 64).toNat = k := by
    have h : Int.emod (k : Int) 64 = (k : Int) := by change (k : Int) % 64 = (k : Int); omega
    rw [h]; omega
  unfold aFxShlInt
  rw [hwk, hmodk, emod_nat_lt_pow60_toNat n hn]
  dsimp only
  rw [Nat.shiftLeft_eq]
  exact aFxWrap_nat_lt_pow60 (n * 2 ^ k) hprod

private theorem aFxShrInt_nat (n k : Nat) (hn : n < 1152921504606846976) (hk : k < 61) :
    aFxShrInt (n : Int) (k : Int) = ((n / 2 ^ k : Nat) : Int) := by
  have hwn : aFxWrap (n : Int) = (n : Int) := aFxWrap_nat_lt_pow60 n hn
  have hwk : aFxWrap (k : Int) = (k : Int) := aFxWrap_nat_lt_pow60 k (by omega)
  have hmodk : ((k : Int).emod 64).toNat = k := by
    have h : Int.emod (k : Int) 64 = (k : Int) := by change (k : Int) % 64 = (k : Int); omega
    rw [h]; omega
  unfold aFxShrInt
  rw [hwn, hwk, hmodk]
  dsimp only
  rw [fdiv_nat_pow2]
  have hle : n / 2 ^ k <= n := Nat.div_le_self n (2 ^ k)
  exact aFxWrap_nat_lt_pow60 (n / 2 ^ k) (by omega)

private theorem aFxAndInt_nat (a b : Nat) (ha : a < 1152921504606846976) (hb : b < 1152921504606846976) :
    aFxAndInt (a : Int) (b : Int) = ((a &&& b : Nat) : Int) := by
  unfold aFxAndInt
  rw [emod_nat_lt_pow60_toNat a ha, emod_nat_lt_pow60_toNat b hb]
  have hlt : a &&& b < 1152921504606846976 :=
    Nat.lt_of_le_of_lt (Nat.and_le_left) ha
  exact aFxWrap_nat_lt_pow60 (a &&& b) hlt

private theorem aFxOrInt_nat (a b : Nat) (ha : a < 1152921504606846976) (hb : b < 1152921504606846976)
    (hor : a ||| b < 1152921504606846976) :
    aFxOrInt (a : Int) (b : Int) = ((a ||| b : Nat) : Int) := by
  unfold aFxOrInt
  rw [emod_nat_lt_pow60_toNat a ha, emod_nat_lt_pow60_toNat b hb]
  exact aFxWrap_nat_lt_pow60 (a ||| b) hor

-- ============================================================================
-- 1. FIPS 205 specification helpers & AVal encodings
-- ============================================================================

/-- FIPS 205 byte-ceiling division `ceil(x / 8)`. -/
def ceilDiv8 (x : Nat) : Nat := (x + 7) / 8

/-- FIPS 205 Table 2 security parameter `n` in bytes (`16`, `24`, or `32`). -/
def fipsN : Paramset -> Nat
  | .slhsha2_128s | .slhsha2_128f | .slhshake_128s | .slhshake_128f => 16
  | .slhsha2_192s | .slhsha2_192f | .slhshake_192s | .slhshake_192f => 24
  | .slhsha2_256s | .slhsha2_256f | .slhshake_256s | .slhshake_256f => 32

/-- FIPS 205 Section 10.2.2 collision strength in bits for each approved pre-hash. -/
def fipsPreHashBits : Prehash -> Nat
  | .phsha256 | .phsha3_256 | .phshake128_256 => 128
  | .phsha384 | .phsha3_384                   => 192
  | .phsha512 | .phsha3_512 | .phshake256_512 => 256

/-- FIPS 205 Section 10.2.2 predicate: collision strength `>= 8 * n` bits. -/
def fipsPreHashOk (p : Paramset) (ph : Prehash) : Bool :=
  decide (fipsPreHashBits ph >= 8 * fipsN p)

/-- Mathematical split-64 leaf index `lo mod 2^hp`. -/
def treeIdxLeafSpec (lo hp : Nat) : Nat := lo % 2 ^ hp

/-- Mathematical split-64 shifted low word `(lo / 2^hp) + (hi mod 2^hp) * 2^(32 - hp)`. -/
def treeIdxNextLoSpec (hi lo hp : Nat) : Nat :=
  (lo / 2 ^ hp) + (hi % 2 ^ hp) * 2 ^ (32 - hp)

/-- Mathematical split-64 shifted high word `hi / 2^hp`. -/
def treeIdxNextHiSpec (hi hp : Nat) : Nat := hi / 2 ^ hp

/-- Canonical runtime `AVal` data tag encoding of `Paramset`. -/
def paramToAVal : Paramset -> AVal
  | .slhsha2_128s  => AVal.vec [AVal.err "__data_8:paramset:slhsha2_128s"]
  | .slhsha2_128f  => AVal.vec [AVal.err "__data_8:paramset:slhsha2_128f"]
  | .slhsha2_192s  => AVal.vec [AVal.err "__data_8:paramset:slhsha2_192s"]
  | .slhsha2_192f  => AVal.vec [AVal.err "__data_8:paramset:slhsha2_192f"]
  | .slhsha2_256s  => AVal.vec [AVal.err "__data_8:paramset:slhsha2_256s"]
  | .slhsha2_256f  => AVal.vec [AVal.err "__data_8:paramset:slhsha2_256f"]
  | .slhshake_128s => AVal.vec [AVal.err "__data_8:paramset:slhshake_128s"]
  | .slhshake_128f => AVal.vec [AVal.err "__data_8:paramset:slhshake_128f"]
  | .slhshake_192s => AVal.vec [AVal.err "__data_8:paramset:slhshake_192s"]
  | .slhshake_192f => AVal.vec [AVal.err "__data_8:paramset:slhshake_192f"]
  | .slhshake_256s => AVal.vec [AVal.err "__data_8:paramset:slhshake_256s"]
  | .slhshake_256f => AVal.vec [AVal.err "__data_8:paramset:slhshake_256f"]

/-- Canonical runtime `AVal` data tag encoding of `Prehash`. -/
def preHashToAVal : Prehash -> AVal
  | .phsha256       => AVal.vec [AVal.err "__data_7:prehash:phsha256"]
  | .phsha384       => AVal.vec [AVal.err "__data_7:prehash:phsha384"]
  | .phsha512       => AVal.vec [AVal.err "__data_7:prehash:phsha512"]
  | .phsha3_256     => AVal.vec [AVal.err "__data_7:prehash:phsha3_256"]
  | .phsha3_384     => AVal.vec [AVal.err "__data_7:prehash:phsha3_384"]
  | .phsha3_512     => AVal.vec [AVal.err "__data_7:prehash:phsha3_512"]
  | .phshake128_256 => AVal.vec [AVal.err "__data_7:prehash:phshake128_256"]
  | .phshake256_512 => AVal.vec [AVal.err "__data_7:prehash:phshake256_512"]

/-- Canonical runtime `AVal` boxed struct encoding of `Slhparams`. -/
def slhparamsToAVal (s : Slhparams) : AVal :=
  AVal.vec [
    AVal.sym "__struct_slhparams",
    AVal.int s.n, AVal.int s.h, AVal.int s.d, AVal.int s.hp, AVal.int s.a, AVal.int s.k,
    AVal.int s.len1, AVal.int s.len2, AVal.int s.wots_len, AVal.int s.m,
    AVal.int s.ka_bytes, AVal.int s.tree_bytes, AVal.int s.leaf_bytes,
    AVal.int s.pk_bytes, AVal.int s.sk_bytes, AVal.int s.sig_bytes,
    if s.is_shake then aTrue else AVal.nil,
    if s.is_cat1 then aTrue else AVal.nil,
    AVal.str s.name, AVal.str s.oid]

-- ============================================================================
-- 2. FIPS 205 Section 4.2 ADRS Domain Tags (0..6)
-- ============================================================================

/-- All 7 extracted ADRS type tags match FIPS 205 Section 4.2 (`0..6`) in raw `AVal`,
    `_typed`, and `AlienNative` representations, are pairwise distinct, and lie in `[0, 7)`. -/
theorem adrs_tags_exact_and_distinct [AValModel] :
    adrs_wots_hash = AVal.int 0 /\ adrs_wots_hash_typed = 0 /\ AlienNative.adrs_wots_hash = 0 /\
    adrs_wots_pk = AVal.int 1 /\ adrs_wots_pk_typed = 1 /\ AlienNative.adrs_wots_pk = 1 /\
    adrs_tree = AVal.int 2 /\ adrs_tree_typed = 2 /\ AlienNative.adrs_tree = 2 /\
    adrs_fors_tree = AVal.int 3 /\ adrs_fors_tree_typed = 3 /\ AlienNative.adrs_fors_tree = 3 /\
    adrs_fors_roots = AVal.int 4 /\ adrs_fors_roots_typed = 4 /\ AlienNative.adrs_fors_roots = 4 /\
    adrs_wots_prf = AVal.int 5 /\ adrs_wots_prf_typed = 5 /\ AlienNative.adrs_wots_prf = 5 /\
    adrs_fors_prf = AVal.int 6 /\ adrs_fors_prf_typed = 6 /\ AlienNative.adrs_fors_prf = 6 /\
    ([adrs_wots_hash_typed, adrs_wots_pk_typed, adrs_tree_typed, adrs_fors_tree_typed,
      adrs_fors_roots_typed, adrs_wots_prf_typed, adrs_fors_prf_typed] : List Int).Nodup /\
    forall t, List.Mem t [adrs_wots_hash_typed, adrs_wots_pk_typed, adrs_tree_typed,
      adrs_fors_tree_typed, adrs_fors_roots_typed, adrs_wots_prf_typed, adrs_fors_prf_typed] ->
      0 <= t /\ t < 7 := by
  refine And.intro (AlienNative.adrs_wots_hash_aval_bridge.trans rfl)
    (And.intro rfl (And.intro rfl
    (And.intro (AlienNative.adrs_wots_pk_aval_bridge.trans rfl)
    (And.intro rfl (And.intro rfl
    (And.intro (AlienNative.adrs_tree_aval_bridge.trans rfl)
    (And.intro rfl (And.intro rfl
    (And.intro (AlienNative.adrs_fors_tree_aval_bridge.trans rfl)
    (And.intro rfl (And.intro rfl
    (And.intro (AlienNative.adrs_fors_roots_aval_bridge.trans rfl)
    (And.intro rfl (And.intro rfl
    (And.intro (AlienNative.adrs_wots_prf_aval_bridge.trans rfl)
    (And.intro rfl (And.intro rfl
    (And.intro (AlienNative.adrs_fors_prf_aval_bridge.trans rfl)
    (And.intro rfl (And.intro rfl (by decide)))))))))))))))))))))

-- ============================================================================
-- 3. FIPS 205 Table 2 Parameter Sets (all 12 standardized sets, exact per-set pin)
-- ============================================================================

private def fips205Table2Spec : Paramset -> Slhparams
  | .slhsha2_128s  => Slhparams.mk 16 63  7 9 12 14 32 3 35 30 21 7 2 32  64  7856 false true  ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 50, 45, 49, 50, 56, 115] : List UInt8)  ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 48] : List UInt8)
  | .slhsha2_128f  => Slhparams.mk 16 66 22 3  6 33 32 3 35 34 25 8 1 32  64 17088 false true  ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 50, 45, 49, 50, 56, 102] : List UInt8)  ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 49] : List UInt8)
  | .slhsha2_192s  => Slhparams.mk 24 63  7 9 14 17 48 3 51 39 30 7 2 48  96 16224 false false ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 50, 45, 49, 57, 50, 115] : List UInt8)  ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 50] : List UInt8)
  | .slhsha2_192f  => Slhparams.mk 24 66 22 3  8 33 48 3 51 42 33 8 1 48  96 35664 false false ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 50, 45, 49, 57, 50, 102] : List UInt8)  ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 51] : List UInt8)
  | .slhsha2_256s  => Slhparams.mk 32 64  8 8 14 22 64 3 67 47 39 7 1 64 128 29792 false false ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 50, 45, 50, 53, 54, 115] : List UInt8)  ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 52] : List UInt8)
  | .slhsha2_256f  => Slhparams.mk 32 68 17 4  9 35 64 3 67 49 40 8 1 64 128 49856 false false ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 50, 45, 50, 53, 54, 102] : List UInt8)  ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 53] : List UInt8)
  | .slhshake_128s => Slhparams.mk 16 63  7 9 12 14 32 3 35 30 21 7 2 32  64  7856 true  true  ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 75, 69, 45, 49, 50, 56, 115] : List UInt8) ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 54] : List UInt8)
  | .slhshake_128f => Slhparams.mk 16 66 22 3  6 33 32 3 35 34 25 8 1 32  64 17088 true  true  ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 75, 69, 45, 49, 50, 56, 102] : List UInt8) ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 55] : List UInt8)
  | .slhshake_192s => Slhparams.mk 24 63  7 9 14 17 48 3 51 39 30 7 2 48  96 16224 true  false ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 75, 69, 45, 49, 57, 50, 115] : List UInt8) ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 56] : List UInt8)
  | .slhshake_192f => Slhparams.mk 24 66 22 3  8 33 48 3 51 42 33 8 1 48  96 35664 true  false ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 75, 69, 45, 49, 57, 50, 102] : List UInt8) ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 57] : List UInt8)
  | .slhshake_256s => Slhparams.mk 32 64  8 8 14 22 64 3 67 47 39 7 1 64 128 29792 true  false ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 75, 69, 45, 50, 53, 54, 115] : List UInt8) ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 51, 48] : List UInt8)
  | .slhshake_256f => Slhparams.mk 32 68 17 4  9 35 64 3 67 49 40 8 1 64 128 49856 true  false ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 75, 69, 45, 50, 53, 54, 102] : List UInt8) ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 51, 49] : List UInt8)

private theorem slh_params_aval_eq_typed [AValModel] (p : Paramset) :
    slh_params (paramToAVal p) = slhparamsToAVal (slh_params_typed p) := by
  cases p <;>
    simp [slh_params, slh_params_typed, paramToAVal, slhparamsToAVal,
          make_slhparams, aGuardTy, aGuard, aIn61, aIsStr, aIsDataTag, aIsDataTagStr,
          aIsBoxedStruct, aIsErr, aTruth, aPatTake, aPatAnd, aPatDataTag,
          aVecP, aVecLen, aTrue]

private theorem slh_params_table2_algebra (p : Paramset) :
    let s := fips205Table2Spec p
    s.h = s.d * s.hp /\ s.len1 = 2 * s.n /\ s.len2 = 3 /\ s.wots_len = s.len1 + s.len2 /\
    s.pk_bytes = 2 * s.n /\ s.sk_bytes = 4 * s.n /\
    s.sig_bytes = (1 + s.k * (1 + s.a) + s.h + s.d * s.wots_len) * s.n /\
    s.ka_bytes = (ceilDiv8 (s.k.toNat * s.a.toNat) : Int) /\
    s.tree_bytes = (ceilDiv8 (s.h - s.hp).toNat : Int) /\
    s.leaf_bytes = (ceilDiv8 s.hp.toNat : Int) /\
    s.ka_bytes + s.tree_bytes + s.leaf_bytes = s.m /\
    s.d < 256 /\ s.h - s.hp <= 64 /\ 1 <= s.hp /\ s.hp <= 9 /\ 6 <= s.a /\ s.a <= 14 /\
    s.is_cat1 = decide (s.n = 16) := by
  cases p <;> decide

private abbrev sha2ShakeParity (s1 s2 : Slhparams) : Prop :=
  s1.n = s2.n /\ s1.h = s2.h /\ s1.d = s2.d /\ s1.hp = s2.hp /\
  s1.a = s2.a /\ s1.k = s2.k /\ s1.len1 = s2.len1 /\ s1.len2 = s2.len2 /\
  s1.wots_len = s2.wots_len /\ s1.m = s2.m /\ s1.ka_bytes = s2.ka_bytes /\
  s1.tree_bytes = s2.tree_bytes /\ s1.leaf_bytes = s2.leaf_bytes /\
  s1.pk_bytes = s2.pk_bytes /\ s1.sk_bytes = s2.sk_bytes /\ s1.sig_bytes = s2.sig_bytes /\
  s1.is_shake = false /\ s2.is_shake = true /\ s1.is_cat1 = s2.is_cat1

private theorem slh_params_table2_parity_and_distinct :
    sha2ShakeParity (fips205Table2Spec .slhsha2_128s) (fips205Table2Spec .slhshake_128s) /\
    sha2ShakeParity (fips205Table2Spec .slhsha2_128f) (fips205Table2Spec .slhshake_128f) /\
    sha2ShakeParity (fips205Table2Spec .slhsha2_192s) (fips205Table2Spec .slhshake_192s) /\
    sha2ShakeParity (fips205Table2Spec .slhsha2_192f) (fips205Table2Spec .slhshake_192f) /\
    sha2ShakeParity (fips205Table2Spec .slhsha2_256s) (fips205Table2Spec .slhshake_256s) /\
    sha2ShakeParity (fips205Table2Spec .slhsha2_256f) (fips205Table2Spec .slhshake_256f) /\
    (forall p1 p2, ((fips205Table2Spec p1).name = (fips205Table2Spec p2).name -> p1 = p2) /\
                   ((fips205Table2Spec p1).oid = (fips205Table2Spec p2).oid -> p1 = p2)) := by
  have hinj (p1 p2 : Paramset) :
      ((fips205Table2Spec p1).name = (fips205Table2Spec p2).name -> p1 = p2) /\
      ((fips205Table2Spec p1).oid = (fips205Table2Spec p2).oid -> p1 = p2) := by
    constructor
    . intro h; cases p1 <;> cases p2 <;> first | rfl | exact absurd h (by decide)
    . intro h; cases p1 <;> cases p2 <;> first | rfl | exact absurd h (by decide)
  exact And.intro (by decide) (And.intro (by decide) (And.intro (by decide)
    (And.intro (by decide) (And.intro (by decide) (And.intro (by decide) hinj)))))

/-- Exact per-set FIPS 205 Table 2 correspondence for all 12 standardized parameter sets
    in both raw `AVal` (`slh_params`) and `_typed` (`slh_params_typed`), pinning every
    numeric parameter (`n, h, d, h', a, k, len1, len2, wots_len, m, ka_bytes, tree_bytes,
    leaf_bytes, pk_bytes, sk_bytes, sig_bytes`), family/Cat-1 flags, canonical FIPS 205
    name, NIST OID, algebraic identities, exact SHA2/SHAKE parameter parity, and pairwise
    name/OID distinctness directly over the extracted functions (zero universe-polymorphic
    `casesOn` in the theorem type so MetaM mutant-witness auditing binds directly). -/
theorem slh_params_fips205_table2_exact [AValModel] :
    slh_params (AVal.vec [AVal.err "__data_8:paramset:slhsha2_128s"]) =
      make_slhparams (AVal.int 16) (AVal.int 63) (AVal.int 7) (AVal.int 9) (AVal.int 12) (AVal.int 14)
        (AVal.int 32) (AVal.int 3) (AVal.int 35) (AVal.int 30) (AVal.int 21) (AVal.int 7) (AVal.int 2)
        (AVal.int 32) (AVal.int 64) (AVal.int 7856) AVal.nil aTrue
        (AVal.str ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 50, 45, 49, 50, 56, 115] : List UInt8))
        (AVal.str ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 48] : List UInt8)) /\
    slh_params (AVal.vec [AVal.err "__data_8:paramset:slhsha2_128f"]) =
      make_slhparams (AVal.int 16) (AVal.int 66) (AVal.int 22) (AVal.int 3) (AVal.int 6) (AVal.int 33)
        (AVal.int 32) (AVal.int 3) (AVal.int 35) (AVal.int 34) (AVal.int 25) (AVal.int 8) (AVal.int 1)
        (AVal.int 32) (AVal.int 64) (AVal.int 17088) AVal.nil aTrue
        (AVal.str ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 50, 45, 49, 50, 56, 102] : List UInt8))
        (AVal.str ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 49] : List UInt8)) /\
    slh_params (AVal.vec [AVal.err "__data_8:paramset:slhsha2_192s"]) =
      make_slhparams (AVal.int 24) (AVal.int 63) (AVal.int 7) (AVal.int 9) (AVal.int 14) (AVal.int 17)
        (AVal.int 48) (AVal.int 3) (AVal.int 51) (AVal.int 39) (AVal.int 30) (AVal.int 7) (AVal.int 2)
        (AVal.int 48) (AVal.int 96) (AVal.int 16224) AVal.nil AVal.nil
        (AVal.str ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 50, 45, 49, 57, 50, 115] : List UInt8))
        (AVal.str ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 50] : List UInt8)) /\
    slh_params (AVal.vec [AVal.err "__data_8:paramset:slhsha2_192f"]) =
      make_slhparams (AVal.int 24) (AVal.int 66) (AVal.int 22) (AVal.int 3) (AVal.int 8) (AVal.int 33)
        (AVal.int 48) (AVal.int 3) (AVal.int 51) (AVal.int 42) (AVal.int 33) (AVal.int 8) (AVal.int 1)
        (AVal.int 48) (AVal.int 96) (AVal.int 35664) AVal.nil AVal.nil
        (AVal.str ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 50, 45, 49, 57, 50, 102] : List UInt8))
        (AVal.str ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 51] : List UInt8)) /\
    slh_params (AVal.vec [AVal.err "__data_8:paramset:slhsha2_256s"]) =
      make_slhparams (AVal.int 32) (AVal.int 64) (AVal.int 8) (AVal.int 8) (AVal.int 14) (AVal.int 22)
        (AVal.int 64) (AVal.int 3) (AVal.int 67) (AVal.int 47) (AVal.int 39) (AVal.int 7) (AVal.int 1)
        (AVal.int 64) (AVal.int 128) (AVal.int 29792) AVal.nil AVal.nil
        (AVal.str ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 50, 45, 50, 53, 54, 115] : List UInt8))
        (AVal.str ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 52] : List UInt8)) /\
    slh_params (AVal.vec [AVal.err "__data_8:paramset:slhsha2_256f"]) =
      make_slhparams (AVal.int 32) (AVal.int 68) (AVal.int 17) (AVal.int 4) (AVal.int 9) (AVal.int 35)
        (AVal.int 64) (AVal.int 3) (AVal.int 67) (AVal.int 49) (AVal.int 40) (AVal.int 8) (AVal.int 1)
        (AVal.int 64) (AVal.int 128) (AVal.int 49856) AVal.nil AVal.nil
        (AVal.str ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 50, 45, 50, 53, 54, 102] : List UInt8))
        (AVal.str ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 53] : List UInt8)) /\
    slh_params (AVal.vec [AVal.err "__data_8:paramset:slhshake_128s"]) =
      make_slhparams (AVal.int 16) (AVal.int 63) (AVal.int 7) (AVal.int 9) (AVal.int 12) (AVal.int 14)
        (AVal.int 32) (AVal.int 3) (AVal.int 35) (AVal.int 30) (AVal.int 21) (AVal.int 7) (AVal.int 2)
        (AVal.int 32) (AVal.int 64) (AVal.int 7856) aTrue aTrue
        (AVal.str ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 75, 69, 45, 49, 50, 56, 115] : List UInt8))
        (AVal.str ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 54] : List UInt8)) /\
    slh_params (AVal.vec [AVal.err "__data_8:paramset:slhshake_128f"]) =
      make_slhparams (AVal.int 16) (AVal.int 66) (AVal.int 22) (AVal.int 3) (AVal.int 6) (AVal.int 33)
        (AVal.int 32) (AVal.int 3) (AVal.int 35) (AVal.int 34) (AVal.int 25) (AVal.int 8) (AVal.int 1)
        (AVal.int 32) (AVal.int 64) (AVal.int 17088) aTrue aTrue
        (AVal.str ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 75, 69, 45, 49, 50, 56, 102] : List UInt8))
        (AVal.str ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 55] : List UInt8)) /\
    slh_params (AVal.vec [AVal.err "__data_8:paramset:slhshake_192s"]) =
      make_slhparams (AVal.int 24) (AVal.int 63) (AVal.int 7) (AVal.int 9) (AVal.int 14) (AVal.int 17)
        (AVal.int 48) (AVal.int 3) (AVal.int 51) (AVal.int 39) (AVal.int 30) (AVal.int 7) (AVal.int 2)
        (AVal.int 48) (AVal.int 96) (AVal.int 16224) aTrue AVal.nil
        (AVal.str ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 75, 69, 45, 49, 57, 50, 115] : List UInt8))
        (AVal.str ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 56] : List UInt8)) /\
    slh_params (AVal.vec [AVal.err "__data_8:paramset:slhshake_192f"]) =
      make_slhparams (AVal.int 24) (AVal.int 66) (AVal.int 22) (AVal.int 3) (AVal.int 8) (AVal.int 33)
        (AVal.int 48) (AVal.int 3) (AVal.int 51) (AVal.int 42) (AVal.int 33) (AVal.int 8) (AVal.int 1)
        (AVal.int 48) (AVal.int 96) (AVal.int 35664) aTrue AVal.nil
        (AVal.str ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 75, 69, 45, 49, 57, 50, 102] : List UInt8))
        (AVal.str ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 57] : List UInt8)) /\
    slh_params (AVal.vec [AVal.err "__data_8:paramset:slhshake_256s"]) =
      make_slhparams (AVal.int 32) (AVal.int 64) (AVal.int 8) (AVal.int 8) (AVal.int 14) (AVal.int 22)
        (AVal.int 64) (AVal.int 3) (AVal.int 67) (AVal.int 47) (AVal.int 39) (AVal.int 7) (AVal.int 1)
        (AVal.int 64) (AVal.int 128) (AVal.int 29792) aTrue AVal.nil
        (AVal.str ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 75, 69, 45, 50, 53, 54, 115] : List UInt8))
        (AVal.str ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 51, 48] : List UInt8)) /\
    slh_params (AVal.vec [AVal.err "__data_8:paramset:slhshake_256f"]) =
      make_slhparams (AVal.int 32) (AVal.int 68) (AVal.int 17) (AVal.int 4) (AVal.int 9) (AVal.int 35)
        (AVal.int 64) (AVal.int 3) (AVal.int 67) (AVal.int 49) (AVal.int 40) (AVal.int 8) (AVal.int 1)
        (AVal.int 64) (AVal.int 128) (AVal.int 49856) aTrue AVal.nil
        (AVal.str ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 75, 69, 45, 50, 53, 54, 102] : List UInt8))
        (AVal.str ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 51, 49] : List UInt8)) /\
    slh_params_typed .slhsha2_128s = Slhparams.mk 16 63 7 9 12 14 32 3 35 30 21 7 2 32 64 7856 false true
      ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 50, 45, 49, 50, 56, 115] : List UInt8)
      ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 48] : List UInt8) /\
    slh_params_typed .slhsha2_128f = Slhparams.mk 16 66 22 3 6 33 32 3 35 34 25 8 1 32 64 17088 false true
      ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 50, 45, 49, 50, 56, 102] : List UInt8)
      ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 49] : List UInt8) /\
    slh_params_typed .slhsha2_192s = Slhparams.mk 24 63 7 9 14 17 48 3 51 39 30 7 2 48 96 16224 false false
      ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 50, 45, 49, 57, 50, 115] : List UInt8)
      ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 50] : List UInt8) /\
    slh_params_typed .slhsha2_192f = Slhparams.mk 24 66 22 3 8 33 48 3 51 42 33 8 1 48 96 35664 false false
      ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 50, 45, 49, 57, 50, 102] : List UInt8)
      ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 51] : List UInt8) /\
    slh_params_typed .slhsha2_256s = Slhparams.mk 32 64 8 8 14 22 64 3 67 47 39 7 1 64 128 29792 false false
      ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 50, 45, 50, 53, 54, 115] : List UInt8)
      ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 52] : List UInt8) /\
    slh_params_typed .slhsha2_256f = Slhparams.mk 32 68 17 4 9 35 64 3 67 49 40 8 1 64 128 49856 false false
      ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 50, 45, 50, 53, 54, 102] : List UInt8)
      ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 53] : List UInt8) /\
    slh_params_typed .slhshake_128s = Slhparams.mk 16 63 7 9 12 14 32 3 35 30 21 7 2 32 64 7856 true true
      ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 75, 69, 45, 49, 50, 56, 115] : List UInt8)
      ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 54] : List UInt8) /\
    slh_params_typed .slhshake_128f = Slhparams.mk 16 66 22 3 6 33 32 3 35 34 25 8 1 32 64 17088 true true
      ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 75, 69, 45, 49, 50, 56, 102] : List UInt8)
      ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 55] : List UInt8) /\
    slh_params_typed .slhshake_192s = Slhparams.mk 24 63 7 9 14 17 48 3 51 39 30 7 2 48 96 16224 true false
      ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 75, 69, 45, 49, 57, 50, 115] : List UInt8)
      ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 56] : List UInt8) /\
    slh_params_typed .slhshake_192f = Slhparams.mk 24 66 22 3 8 33 48 3 51 42 33 8 1 48 96 35664 true false
      ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 75, 69, 45, 49, 57, 50, 102] : List UInt8)
      ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 50, 57] : List UInt8) /\
    slh_params_typed .slhshake_256s = Slhparams.mk 32 64 8 8 14 22 64 3 67 47 39 7 1 64 128 29792 true false
      ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 75, 69, 45, 50, 53, 54, 115] : List UInt8)
      ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 51, 48] : List UInt8) /\
    slh_params_typed .slhshake_256f = Slhparams.mk 32 68 17 4 9 35 64 3 67 49 40 8 1 64 128 49856 true false
      ([83, 76, 72, 45, 68, 83, 65, 45, 83, 72, 65, 75, 69, 45, 50, 53, 54, 102] : List UInt8)
      ([50, 46, 49, 54, 46, 56, 52, 48, 46, 49, 46, 49, 48, 49, 46, 51, 46, 52, 46, 51, 46, 51, 49] : List UInt8) /\
    (forall p : Paramset,
      let s := slh_params_typed p
      s.h = s.d * s.hp /\ s.len1 = 2 * s.n /\ s.len2 = 3 /\ s.wots_len = s.len1 + s.len2 /\
      s.pk_bytes = 2 * s.n /\ s.sk_bytes = 4 * s.n /\
      s.sig_bytes = (1 + s.k * (1 + s.a) + s.h + s.d * s.wots_len) * s.n /\
      s.ka_bytes = (ceilDiv8 (s.k.toNat * s.a.toNat) : Int) /\
      s.tree_bytes = (ceilDiv8 (s.h - s.hp).toNat : Int) /\
      s.leaf_bytes = (ceilDiv8 s.hp.toNat : Int) /\
      s.ka_bytes + s.tree_bytes + s.leaf_bytes = s.m /\
      s.d < 256 /\ s.h - s.hp <= 64 /\ 1 <= s.hp /\ s.hp <= 9 /\ 6 <= s.a /\ s.a <= 14 /\
      s.is_cat1 = decide (s.n = 16)) /\
    sha2ShakeParity (slh_params_typed .slhsha2_128s) (slh_params_typed .slhshake_128s) /\
    sha2ShakeParity (slh_params_typed .slhsha2_128f) (slh_params_typed .slhshake_128f) /\
    sha2ShakeParity (slh_params_typed .slhsha2_192s) (slh_params_typed .slhshake_192s) /\
    sha2ShakeParity (slh_params_typed .slhsha2_192f) (slh_params_typed .slhshake_192f) /\
    sha2ShakeParity (slh_params_typed .slhsha2_256s) (slh_params_typed .slhshake_256s) /\
    sha2ShakeParity (slh_params_typed .slhsha2_256f) (slh_params_typed .slhshake_256f) /\
    (forall p1 p2 : Paramset,
      ((slh_params_typed p1).name = (slh_params_typed p2).name -> p1 = p2) /\
      ((slh_params_typed p1).oid = (slh_params_typed p2).oid -> p1 = p2)) := by
  have htyped (p : Paramset) : slh_params_typed p = fips205Table2Spec p := by
    cases p <;> decide
  have hmk (p : Paramset) :
      slhparamsToAVal (fips205Table2Spec p) =
      let s := fips205Table2Spec p
      make_slhparams (AVal.int s.n) (AVal.int s.h) (AVal.int s.d) (AVal.int s.hp)
        (AVal.int s.a) (AVal.int s.k) (AVal.int s.len1) (AVal.int s.len2) (AVal.int s.wots_len)
        (AVal.int s.m) (AVal.int s.ka_bytes) (AVal.int s.tree_bytes) (AVal.int s.leaf_bytes)
        (AVal.int s.pk_bytes) (AVal.int s.sk_bytes) (AVal.int s.sig_bytes)
        (if s.is_shake then aTrue else AVal.nil) (if s.is_cat1 then aTrue else AVal.nil)
        (AVal.str s.name) (AVal.str s.oid) := by
    cases p <;>
      simp [fips205Table2Spec, slhparamsToAVal, make_slhparams, aGuard, aIn61, aIsStr, aTrue]
  have hrow (p : Paramset) :
      slh_params (paramToAVal p) =
      let s := fips205Table2Spec p
      make_slhparams (AVal.int s.n) (AVal.int s.h) (AVal.int s.d) (AVal.int s.hp)
        (AVal.int s.a) (AVal.int s.k) (AVal.int s.len1) (AVal.int s.len2) (AVal.int s.wots_len)
        (AVal.int s.m) (AVal.int s.ka_bytes) (AVal.int s.tree_bytes) (AVal.int s.leaf_bytes)
        (AVal.int s.pk_bytes) (AVal.int s.sk_bytes) (AVal.int s.sig_bytes)
        (if s.is_shake then aTrue else AVal.nil) (if s.is_cat1 then aTrue else AVal.nil)
        (AVal.str s.name) (AVal.str s.oid) :=
    ((slh_params_aval_eq_typed p).trans (congrArg slhparamsToAVal (htyped p))).trans (hmk p)
  have halg (p : Paramset) :
      let s := slh_params_typed p
      s.h = s.d * s.hp /\ s.len1 = 2 * s.n /\ s.len2 = 3 /\ s.wots_len = s.len1 + s.len2 /\
      s.pk_bytes = 2 * s.n /\ s.sk_bytes = 4 * s.n /\
      s.sig_bytes = (1 + s.k * (1 + s.a) + s.h + s.d * s.wots_len) * s.n /\
      s.ka_bytes = (ceilDiv8 (s.k.toNat * s.a.toNat) : Int) /\
      s.tree_bytes = (ceilDiv8 (s.h - s.hp).toNat : Int) /\
      s.leaf_bytes = (ceilDiv8 s.hp.toNat : Int) /\
      s.ka_bytes + s.tree_bytes + s.leaf_bytes = s.m /\
      s.d < 256 /\ s.h - s.hp <= 64 /\ 1 <= s.hp /\ s.hp <= 9 /\ 6 <= s.a /\ s.a <= 14 /\
      s.is_cat1 = decide (s.n = 16) := by
    rw [htyped p]
    exact slh_params_table2_algebra p
  have hpd := slh_params_table2_parity_and_distinct
  have hpar128s : sha2ShakeParity (slh_params_typed .slhsha2_128s) (slh_params_typed .slhshake_128s) := by
    rw [htyped .slhsha2_128s, htyped .slhshake_128s]; exact hpd.1
  have hpar128f : sha2ShakeParity (slh_params_typed .slhsha2_128f) (slh_params_typed .slhshake_128f) := by
    rw [htyped .slhsha2_128f, htyped .slhshake_128f]; exact hpd.2.1
  have hpar192s : sha2ShakeParity (slh_params_typed .slhsha2_192s) (slh_params_typed .slhshake_192s) := by
    rw [htyped .slhsha2_192s, htyped .slhshake_192s]; exact hpd.2.2.1
  have hpar192f : sha2ShakeParity (slh_params_typed .slhsha2_192f) (slh_params_typed .slhshake_192f) := by
    rw [htyped .slhsha2_192f, htyped .slhshake_192f]; exact hpd.2.2.2.1
  have hpar256s : sha2ShakeParity (slh_params_typed .slhsha2_256s) (slh_params_typed .slhshake_256s) := by
    rw [htyped .slhsha2_256s, htyped .slhshake_256s]; exact hpd.2.2.2.2.1
  have hpar256f : sha2ShakeParity (slh_params_typed .slhsha2_256f) (slh_params_typed .slhshake_256f) := by
    rw [htyped .slhsha2_256f, htyped .slhshake_256f]; exact hpd.2.2.2.2.2.1
  have hinj (p1 p2 : Paramset) :
      ((slh_params_typed p1).name = (slh_params_typed p2).name -> p1 = p2) /\
      ((slh_params_typed p1).oid = (slh_params_typed p2).oid -> p1 = p2) := by
    rw [htyped p1, htyped p2]; exact hpd.2.2.2.2.2.2 p1 p2
  exact And.intro (hrow .slhsha2_128s)
    (And.intro (hrow .slhsha2_128f)
    (And.intro (hrow .slhsha2_192s)
    (And.intro (hrow .slhsha2_192f)
    (And.intro (hrow .slhsha2_256s)
    (And.intro (hrow .slhsha2_256f)
    (And.intro (hrow .slhshake_128s)
    (And.intro (hrow .slhshake_128f)
    (And.intro (hrow .slhshake_192s)
    (And.intro (hrow .slhshake_192f)
    (And.intro (hrow .slhshake_256s)
    (And.intro (hrow .slhshake_256f)
    (And.intro (htyped .slhsha2_128s)
    (And.intro (htyped .slhsha2_128f)
    (And.intro (htyped .slhsha2_192s)
    (And.intro (htyped .slhsha2_192f)
    (And.intro (htyped .slhsha2_256s)
    (And.intro (htyped .slhsha2_256f)
    (And.intro (htyped .slhshake_128s)
    (And.intro (htyped .slhshake_128f)
    (And.intro (htyped .slhshake_192s)
    (And.intro (htyped .slhshake_192f)
    (And.intro (htyped .slhshake_256s)
    (And.intro (htyped .slhshake_256f)
    (And.intro halg
    (And.intro hpar128s
    (And.intro hpar128f
    (And.intro hpar192s
    (And.intro hpar192f
    (And.intro hpar256s
    (And.intro hpar256f hinj))))))))))))))))))))))))))))))

-- ============================================================================
-- 4. FIPS 205 Section 10.2.2 Pre-Hash Strength Guard (`slh_prehash_bits`, `slh_prehash_ok`)
-- ============================================================================

private theorem slh_prehash_bits_aval_eq_typed [AValModel] (ph : Prehash) :
    slh_prehash_bits (preHashToAVal ph) = AVal.int (slh_prehash_bits_typed ph) := by
  cases ph <;>
    simp [slh_prehash_bits, slh_prehash_bits_typed, preHashToAVal,
          aGuardTy, aRet61, aIsDataTag, aIsDataTagStr, aIsErr, aTruth,
          aPatTake, aPatAnd, aPatDataTag, aVecP, aVecLen, aTrue]

private theorem slh_prehash_bits_refines_spec (ph : Prehash) :
    slh_prehash_bits_typed ph = (fipsPreHashBits ph : Int) := by
  cases ph <;> decide

/-- Exact FIPS 205 Section 10.2.2 pre-hash collision strength (in bits) across all 8
    approved pre-hash algorithms in both raw `AVal` and `_typed` representations. -/
theorem slh_prehash_bits_exact [AValModel] :
    slh_prehash_bits (AVal.vec [AVal.err "__data_7:prehash:phsha256"]) = AVal.int 128 /\
    slh_prehash_bits (AVal.vec [AVal.err "__data_7:prehash:phsha384"]) = AVal.int 192 /\
    slh_prehash_bits (AVal.vec [AVal.err "__data_7:prehash:phsha512"]) = AVal.int 256 /\
    slh_prehash_bits (AVal.vec [AVal.err "__data_7:prehash:phsha3_256"]) = AVal.int 128 /\
    slh_prehash_bits (AVal.vec [AVal.err "__data_7:prehash:phsha3_384"]) = AVal.int 192 /\
    slh_prehash_bits (AVal.vec [AVal.err "__data_7:prehash:phsha3_512"]) = AVal.int 256 /\
    slh_prehash_bits (AVal.vec [AVal.err "__data_7:prehash:phshake128_256"]) = AVal.int 128 /\
    slh_prehash_bits (AVal.vec [AVal.err "__data_7:prehash:phshake256_512"]) = AVal.int 256 /\
    slh_prehash_bits_typed .phsha256 = 128 /\
    slh_prehash_bits_typed .phsha384 = 192 /\
    slh_prehash_bits_typed .phsha512 = 256 /\
    slh_prehash_bits_typed .phsha3_256 = 128 /\
    slh_prehash_bits_typed .phsha3_384 = 192 /\
    slh_prehash_bits_typed .phsha3_512 = 256 /\
    slh_prehash_bits_typed .phshake128_256 = 128 /\
    slh_prehash_bits_typed .phshake256_512 = 256 := by
  exact And.intro (slh_prehash_bits_aval_eq_typed .phsha256)
    (And.intro (slh_prehash_bits_aval_eq_typed .phsha384)
    (And.intro (slh_prehash_bits_aval_eq_typed .phsha512)
    (And.intro (slh_prehash_bits_aval_eq_typed .phsha3_256)
    (And.intro (slh_prehash_bits_aval_eq_typed .phsha3_384)
    (And.intro (slh_prehash_bits_aval_eq_typed .phsha3_512)
    (And.intro (slh_prehash_bits_aval_eq_typed .phshake128_256)
    (And.intro (slh_prehash_bits_aval_eq_typed .phshake256_512)
    (And.intro rfl (And.intro rfl (And.intro rfl (And.intro rfl
    (And.intro rfl (And.intro rfl (And.intro rfl rfl))))))))))))))

private theorem slh_shl3_n (n : Nat) (hn : n < 100) :
    aFxShl (AVal.int (n : Int)) (AVal.int 3) = AVal.int ((8 * n : Nat) : Int) := by
  have hfxn : aIsFix (n : Int) = true := aIsFix_of_in61 n (And.intro (by omega) (by omega))
  have hfx3 : aIsFix 3 = true := aIsFix_of_in61 3 (And.intro (by omega) (by omega))
  have hshl : aFxShlInt (n : Int) 3 = ((8 * n : Nat) : Int) := by
    have h := aFxShlInt_nat n 3 (by omega) (by decide) (by omega)
    have hmul : n * 2 ^ 3 = 8 * n := by omega
    rw [hmul] at h
    exact h
  simp only [aFxShl, hfxn, hfx3, Bool.and_self, ite_true, hshl]

private def slhParamTagList : List (Prod String Nat) :=
  [("__data_8:paramset:slhsha2_128s", 16), ("__data_8:paramset:slhsha2_128f", 16),
   ("__data_8:paramset:slhsha2_192s", 24), ("__data_8:paramset:slhsha2_192f", 24),
   ("__data_8:paramset:slhsha2_256s", 32), ("__data_8:paramset:slhsha2_256f", 32),
   ("__data_8:paramset:slhshake_128s", 16), ("__data_8:paramset:slhshake_128f", 16),
   ("__data_8:paramset:slhshake_192s", 24), ("__data_8:paramset:slhshake_192f", 24),
   ("__data_8:paramset:slhshake_256s", 32), ("__data_8:paramset:slhshake_256f", 32)]

private def slhPrehashTagList : List (Prod String Nat) :=
  [("__data_7:prehash:phsha256", 128), ("__data_7:prehash:phsha384", 192),
   ("__data_7:prehash:phsha512", 256), ("__data_7:prehash:phsha3_256", 128),
   ("__data_7:prehash:phsha3_384", 192), ("__data_7:prehash:phsha3_512", 256),
   ("__data_7:prehash:phshake128_256", 128), ("__data_7:prehash:phshake256_512", 256)]

/-- Complete FIPS 205 Section 10.2.2 pre-hash strength enforcement across all `12 * 8 = 96`
    `(ParamSet, PreHash)` pairs on raw `AVal` `slh_prehash_ok`: accepts iff collision strength
    is `>= 8 * n` bits and rejects weak combinations (such as 128-bit SHA-256 under 256-bit
    `SLH-DSA-SHAKE-256f`) fail-closed. -/
theorem slh_prehash_ok_fips205_sound [AValModel] :
    slh_prehash_ok (AVal.vec [AVal.err "__data_8:paramset:slhshake_256f"])
      (AVal.vec [AVal.err "__data_7:prehash:phsha256"]) = AVal.nil /\
    forall pTag n phTag bits,
      List.Mem (pTag, n) slhParamTagList ->
      List.Mem (phTag, bits) slhPrehashTagList ->
      slh_prehash_ok (AVal.vec [AVal.err pTag]) (AVal.vec [AVal.err phTag]) =
        (if 8 * n <= bits then aTrue else AVal.nil) /\
      (slh_prehash_ok (AVal.vec [AVal.err pTag]) (AVal.vec [AVal.err phTag]) = aTrue <->
        8 * n <= bits) := by
  have href (p : Paramset) (ph : Prehash) :
      slh_prehash_ok (paramToAVal p) (preHashToAVal ph) =
        if fipsPreHashOk p ph then aTrue else AVal.nil := by
    have hp_tag : (aIsDataTag "__data_8:paramset:slhsha2_128s" (paramToAVal p) ||
        aIsDataTag "__data_8:paramset:slhsha2_128f" (paramToAVal p) ||
        aIsDataTag "__data_8:paramset:slhsha2_192s" (paramToAVal p) ||
        aIsDataTag "__data_8:paramset:slhsha2_192f" (paramToAVal p) ||
        aIsDataTag "__data_8:paramset:slhsha2_256s" (paramToAVal p) ||
        aIsDataTag "__data_8:paramset:slhsha2_256f" (paramToAVal p) ||
        aIsDataTag "__data_8:paramset:slhshake_128s" (paramToAVal p) ||
        aIsDataTag "__data_8:paramset:slhshake_128f" (paramToAVal p) ||
        aIsDataTag "__data_8:paramset:slhshake_192s" (paramToAVal p) ||
        aIsDataTag "__data_8:paramset:slhshake_192f" (paramToAVal p) ||
        aIsDataTag "__data_8:paramset:slhshake_256s" (paramToAVal p) ||
        aIsDataTag "__data_8:paramset:slhshake_256f" (paramToAVal p)) = true := by
      cases p <;> rfl
    have hph_tag : (aIsDataTag "__data_7:prehash:phsha256" (preHashToAVal ph) ||
        aIsDataTag "__data_7:prehash:phsha384" (preHashToAVal ph) ||
        aIsDataTag "__data_7:prehash:phsha512" (preHashToAVal ph) ||
        aIsDataTag "__data_7:prehash:phsha3_256" (preHashToAVal ph) ||
        aIsDataTag "__data_7:prehash:phsha3_384" (preHashToAVal ph) ||
        aIsDataTag "__data_7:prehash:phsha3_512" (preHashToAVal ph) ||
        aIsDataTag "__data_7:prehash:phshake128_256" (preHashToAVal ph) ||
        aIsDataTag "__data_7:prehash:phshake256_512" (preHashToAVal ph)) = true := by
      cases ph <;> rfl
    have hn_lt : fipsN p < 100 := by cases p <;> decide
    have hn_val : slhparams_n (slh_params (paramToAVal p)) = AVal.int (fipsN p : Int) := by
      rw [slh_params_aval_eq_typed p]
      have hspec : (slh_params_typed p).n = (fipsN p : Int) := by cases p <;> decide
      unfold slhparams_n slhparamsToAVal
      simp only [aGuardTy, aIsBoxedStruct, aVecRef, aRet61, hspec]
      simp
      omega
    have hbits_lt : fipsPreHashBits ph < 512 := by cases ph <;> decide
    unfold slh_prehash_ok
    dsimp only
    rw [hp_tag, hph_tag]
    simp only [aGuardTy, ite_true]
    rw [slh_prehash_bits_aval_eq_typed ph, slh_prehash_bits_refines_spec ph, hn_val, slh_shl3_n _ hn_lt]
    have hfx1 : aIsFix (fipsPreHashBits ph : Int) = true :=
      aIsFix_of_in61 _ (And.intro (by omega) (by omega))
    have hfx2 : aIsFix ((8 * fipsN p : Nat) : Int) = true :=
      aIsFix_of_in61 _ (And.intro (by omega) (by omega))
    unfold aFxGe fipsPreHashOk
    simp only [hfx1, hfx2, Bool.and_self, ite_true, ge_iff_le]
    by_cases hcmp : 8 * fipsN p <= fipsPreHashBits ph
    . have hb : decide (fipsPreHashBits ph >= 8 * fipsN p) = true := by
        simp only [decide_eq_true_eq]; omega
      have hi : ((8 * fipsN p : Nat) : Int) <= (fipsPreHashBits ph : Int) := by omega
      simp only [hb, hi, ite_true]; rfl
    . have hb : decide (fipsPreHashBits ph >= 8 * fipsN p) = false := by
        simp only [decide_eq_false_iff_not]; omega
      have hi : Not (((8 * fipsN p : Nat) : Int) <= (fipsPreHashBits ph : Int)) := by omega
      simp only [hb, hi, Bool.false_eq_true, ite_false]; rfl
  have h1 : slh_prehash_ok (AVal.vec [AVal.err "__data_8:paramset:slhshake_256f"])
      (AVal.vec [AVal.err "__data_7:prehash:phsha256"]) = AVal.nil :=
    href .slhshake_256f .phsha256
  refine And.intro h1 ?_
  intro pTag n phTag bits hp hph
  have hpair (p : Paramset) (ph : Prehash) :
      slh_prehash_ok (paramToAVal p) (preHashToAVal ph) =
        (if 8 * fipsN p <= fipsPreHashBits ph then aTrue else AVal.nil) /\
      (slh_prehash_ok (paramToAVal p) (preHashToAVal ph) = aTrue <->
        8 * fipsN p <= fipsPreHashBits ph) := by
    have hr := href p ph
    rw [hr]
    cases p <;> cases ph <;> decide
  have hcons {alpha : Type} {x a : alpha} {l : List alpha} (h : List.Mem x (a :: l)) :
      x = a \/ List.Mem x l := by
    cases h with
    | head => exact Or.inl rfl
    | tail _ ht => exact Or.inr ht
  have hnil {alpha : Type} {x : alpha} (h : List.Mem x []) : False := by cases h
  unfold slhParamTagList at hp
  unfold slhPrehashTagList at hph
  have hp_cases :
      (pTag = "__data_8:paramset:slhsha2_128s" /\ n = 16) \/
      (pTag = "__data_8:paramset:slhsha2_128f" /\ n = 16) \/
      (pTag = "__data_8:paramset:slhsha2_192s" /\ n = 24) \/
      (pTag = "__data_8:paramset:slhsha2_192f" /\ n = 24) \/
      (pTag = "__data_8:paramset:slhsha2_256s" /\ n = 32) \/
      (pTag = "__data_8:paramset:slhsha2_256f" /\ n = 32) \/
      (pTag = "__data_8:paramset:slhshake_128s" /\ n = 16) \/
      (pTag = "__data_8:paramset:slhshake_128f" /\ n = 16) \/
      (pTag = "__data_8:paramset:slhshake_192s" /\ n = 24) \/
      (pTag = "__data_8:paramset:slhshake_192f" /\ n = 24) \/
      (pTag = "__data_8:paramset:slhshake_256s" /\ n = 32) \/
      (pTag = "__data_8:paramset:slhshake_256f" /\ n = 32) := by
    repeat (rcases hcons hp with heq | hp; injection heq with h1 h2; simp [h1, h2])
    exact False.elim (hnil hp)
  have hph_cases :
      (phTag = "__data_7:prehash:phsha256" /\ bits = 128) \/
      (phTag = "__data_7:prehash:phsha384" /\ bits = 192) \/
      (phTag = "__data_7:prehash:phsha512" /\ bits = 256) \/
      (phTag = "__data_7:prehash:phsha3_256" /\ bits = 128) \/
      (phTag = "__data_7:prehash:phsha3_384" /\ bits = 192) \/
      (phTag = "__data_7:prehash:phsha3_512" /\ bits = 256) \/
      (phTag = "__data_7:prehash:phshake128_256" /\ bits = 128) \/
      (phTag = "__data_7:prehash:phshake256_512" /\ bits = 256) := by
    repeat (rcases hcons hph with heq | hph; injection heq with h1 h2; simp [h1, h2])
    exact False.elim (hnil hph)
  have hp_ex : Exists (fun p : Paramset => paramToAVal p = AVal.vec [AVal.err pTag] /\ fipsN p = n) := by
    rcases hp_cases with h | h | h | h | h | h | h | h | h | h | h | h <;>
      (cases h.1; cases h.2; first
        | exact Exists.intro .slhsha2_128s (And.intro rfl rfl)
        | exact Exists.intro .slhsha2_128f (And.intro rfl rfl)
        | exact Exists.intro .slhsha2_192s (And.intro rfl rfl)
        | exact Exists.intro .slhsha2_192f (And.intro rfl rfl)
        | exact Exists.intro .slhsha2_256s (And.intro rfl rfl)
        | exact Exists.intro .slhsha2_256f (And.intro rfl rfl)
        | exact Exists.intro .slhshake_128s (And.intro rfl rfl)
        | exact Exists.intro .slhshake_128f (And.intro rfl rfl)
        | exact Exists.intro .slhshake_192s (And.intro rfl rfl)
        | exact Exists.intro .slhshake_192f (And.intro rfl rfl)
        | exact Exists.intro .slhshake_256s (And.intro rfl rfl)
        | exact Exists.intro .slhshake_256f (And.intro rfl rfl))
  have hph_ex : Exists (fun ph : Prehash => preHashToAVal ph = AVal.vec [AVal.err phTag] /\ fipsPreHashBits ph = bits) := by
    rcases hph_cases with k | k | k | k | k | k | k | k <;>
      (cases k.1; cases k.2; first
        | exact Exists.intro .phsha256 (And.intro rfl rfl)
        | exact Exists.intro .phsha384 (And.intro rfl rfl)
        | exact Exists.intro .phsha512 (And.intro rfl rfl)
        | exact Exists.intro .phsha3_256 (And.intro rfl rfl)
        | exact Exists.intro .phsha3_384 (And.intro rfl rfl)
        | exact Exists.intro .phsha3_512 (And.intro rfl rfl)
        | exact Exists.intro .phshake128_256 (And.intro rfl rfl)
        | exact Exists.intro .phshake256_512 (And.intro rfl rfl))
  cases hp_ex with
  | intro p hp' =>
    cases hph_ex with
    | intro ph hph' =>
      rw [<- hp'.1, <- hph'.1, <- hp'.2, <- hph'.2]
      exact hpair p ph

-- ============================================================================
-- 5. Split-64 Hypertree Index Arithmetic (`tree_idx_step_leaf`, `tree_idx_step_next`)
-- ============================================================================

private theorem pow2_le_31 (hp : Nat) (h2 : hp <= 31) :
    2 ^ hp <= 2147483648 := by
  have hle : 2 ^ hp <= 2 ^ 31 := Nat.pow_le_pow_right (by decide) h2
  rw [pow2_31] at hle
  exact hle

private theorem tree_idx_mask_aval (hp : Nat) (h1 : 1 <= hp) (h2 : hp <= 31) :
    aFxSub (aFxShl (AVal.int 1) (AVal.int (hp : Int))) (AVal.int 1) =
      AVal.int ((2 ^ hp - 1 : Nat) : Int) := by
  have hpow : 2 ^ hp <= 2147483648 := pow2_le_31 hp h2
  have hpos : 1 <= 2 ^ hp := Nat.one_le_pow hp 2 (by decide)
  have hshl : aFxShlInt 1 (hp : Int) = ((2 ^ hp : Nat) : Int) := by
    have h := aFxShlInt_nat 1 hp (by omega) (by omega) (by omega)
    simpa using h
  have hfx1 : aIsFix 1 = true := aIsFix_of_in61 1 (And.intro (by omega) (by omega))
  have hfxhp : aIsFix (hp : Int) = true := aIsFix_of_in61 hp (And.intro (by omega) (by omega))
  have hfxp : aIsFix ((2 ^ hp : Nat) : Int) = true := aIsFix_of_in61 (2 ^ hp : Nat) (And.intro (by omega) (by omega))
  have hwp : aFxWrap ((2 ^ hp : Nat) : Int) = ((2 ^ hp : Nat) : Int) := aFxWrap_nat_lt_pow60 (2 ^ hp) (by omega)
  have hw1 : aFxWrap 1 = 1 := aFxWrap_eq_of_in61 1 (And.intro (by omega) (by omega))
  simp only [aFxShl, hfx1, hfxhp, Bool.and_self, ite_true, hshl]
  simp only [aFxSub, hfxp, hfx1, Bool.and_self, ite_true, aFxSubInt, hwp, hw1]
  have hsub : ((2 ^ hp : Nat) : Int) - 1 = ((2 ^ hp - 1 : Nat) : Int) := by omega
  rw [hsub]
  exact congrArg AVal.int (aFxWrap_nat_lt_pow60 (2 ^ hp - 1) (by omega))

private theorem make_treeidx_eq (hi lo : Nat) (hhi : hi < 4294967296) (hlo : lo < 4294967296) :
    make_treeidx (AVal.int hi) (AVal.int lo) =
      AVal.rawStruct 0 "__struct_treeidx" [AVal.int hi, AVal.int lo] := by
  unfold make_treeidx
  rw [aIn64_of_in61 hi (And.intro (by omega) (by omega)), aIn64_of_in61 lo (And.intro (by omega) (by omega))]
  simp [aGuard]

private theorem treeidx_hi_mk [AValModel] (hi lo : Nat) (hhi : hi < 4294967296) (hlo : lo < 4294967296) :
    treeidx_hi (make_treeidx (AVal.int hi) (AVal.int lo)) = AVal.int hi := by
  rw [make_treeidx_eq hi lo hhi hlo]
  simp [treeidx_hi, aGuardTy, aIsRawStruct, aVecRef]

private theorem treeidx_lo_mk [AValModel] (hi lo : Nat) (hhi : hi < 4294967296) (hlo : lo < 4294967296) :
    treeidx_lo (make_treeidx (AVal.int hi) (AVal.int lo)) = AVal.int lo := by
  rw [make_treeidx_eq hi lo hhi hlo]
  simp [treeidx_lo, aGuardTy, aIsRawStruct, aVecRef]

private theorem tree_idx_next_lo_eq (hi lo hp : Nat)
    (hlo : lo < 4294967296) (h2 : hp <= 31) :
    ((lo / 2 ^ hp) ||| ((hi % 2 ^ hp) * 2 ^ (32 - hp))) = treeIdxNextLoSpec hi lo hp := by
  have hpow : 2 ^ hp * 2 ^ (32 - hp) = 4294967296 := by
    rw [<- Nat.pow_add, show hp + (32 - hp) = 32 by omega, pow2_32]
  have hdiv_lt : lo / 2 ^ hp < 2 ^ (32 - hp) :=
    (Nat.div_lt_iff_lt_mul (Nat.two_pow_pos hp)).mpr (by rw [Nat.mul_comm, hpow]; exact hlo)
  rw [Nat.or_comm, nat_mul_pow2_or_add (hi % 2 ^ hp) (lo / 2 ^ hp) (32 - hp) hdiv_lt]
  unfold treeIdxNextLoSpec
  rw [Nat.add_comm]

private theorem tree_idx_step_64bit_recomp (hi lo hp : Nat)
    (hhi : hi < 4294967296) (hlo : lo < 4294967296) (h1 : 1 <= hp) (h2 : hp <= 31) :
    let leaf := treeIdxLeafSpec lo hp
    let nextHi := treeIdxNextHiSpec hi hp
    let nextLo := treeIdxNextLoSpec hi lo hp
    (nextHi * 4294967296 + nextLo) * 2 ^ hp + leaf = hi * 4294967296 + lo /\
    leaf < 2 ^ hp /\ nextHi < 4294967296 /\ nextLo < 4294967296 := by
  have hpow : 2 ^ (32 - hp) * 2 ^ hp = 4294967296 := by
    rw [<- Nat.pow_add, show (32 - hp) + hp = 32 by omega, pow2_32]
  have hrem_lt : hi % 2 ^ hp < 2 ^ hp := Nat.mod_lt hi (Nat.two_pow_pos hp)
  have hdiv_lt : lo / 2 ^ hp < 2 ^ (32 - hp) :=
    (Nat.div_lt_iff_lt_mul (Nat.two_pow_pos hp)).mpr (by rw [hpow]; exact hlo)
  have hhi_div : hi / 2 ^ hp < 4294967296 :=
    Nat.lt_of_le_of_lt (Nat.div_le_self hi (2 ^ hp)) hhi
  have hnext_lo_lt : treeIdxNextLoSpec hi lo hp < 4294967296 := by
    unfold treeIdxNextLoSpec
    have hsucc : hi % 2 ^ hp + 1 <= 2 ^ hp := hrem_lt
    have hmul := Nat.mul_le_mul_right (2 ^ (32 - hp)) hsucc
    have hmul2 : (hi % 2 ^ hp) * 2 ^ (32 - hp) + 2 ^ (32 - hp) <= 4294967296 := by
      have hcomm : 2 ^ hp * 2 ^ (32 - hp) = 4294967296 := by rw [Nat.mul_comm, hpow]
      simpa [Nat.add_mul, Nat.one_mul, hcomm] using hmul
    omega
  have hrecomp : (treeIdxNextHiSpec hi hp * 4294967296 + treeIdxNextLoSpec hi lo hp) * 2 ^ hp +
      treeIdxLeafSpec lo hp = hi * 4294967296 + lo := by
    unfold treeIdxNextHiSpec treeIdxNextLoSpec treeIdxLeafSpec
    have hhi_dm : (hi / 2 ^ hp) * 2 ^ hp + hi % 2 ^ hp = hi := by
      rw [Nat.mul_comm]; exact Nat.div_add_mod hi (2 ^ hp)
    have hlo_dm : (lo / 2 ^ hp) * 2 ^ hp + lo % 2 ^ hp = lo := by
      rw [Nat.mul_comm]; exact Nat.div_add_mod lo (2 ^ hp)
    calc ((hi / 2 ^ hp) * 4294967296 + (lo / 2 ^ hp + (hi % 2 ^ hp) * 2 ^ (32 - hp))) * 2 ^ hp + lo % 2 ^ hp
        = (hi / 2 ^ hp) * 2 ^ hp * 4294967296 + (hi % 2 ^ hp) * (2 ^ (32 - hp) * 2 ^ hp) +
            ((lo / 2 ^ hp) * 2 ^ hp + lo % 2 ^ hp) := by
          simp only [Nat.add_mul, Nat.mul_assoc]
          have h1' : (hi / 2 ^ hp) * (4294967296 * 2 ^ hp) = (hi / 2 ^ hp) * (2 ^ hp * 4294967296) := by
            rw [Nat.mul_comm 4294967296 (2 ^ hp)]
          omega
      _ = ((hi / 2 ^ hp) * 2 ^ hp + hi % 2 ^ hp) * 4294967296 + lo := by
          rw [hpow, hlo_dm, Nat.add_mul]
      _ = hi * 4294967296 + lo := by rw [hhi_dm]
  exact And.intro hrecomp (And.intro (Nat.mod_lt lo (Nat.two_pow_pos hp))
    (And.intro hhi_div hnext_lo_lt))

private theorem alienInFix61I64_lit1 : AlienTypedPrelude.alienInFix61I64 (Int64.ofInt 1) := by
  unfold AlienTypedPrelude.alienInFix61I64 AlienTypedPrelude.alienInFix61 aFxHalf; decide

private theorem alienInFix61I64_lit32 : AlienTypedPrelude.alienInFix61I64 (Int64.ofInt 32) := by
  unfold AlienTypedPrelude.alienInFix61I64 AlienTypedPrelude.alienInFix61 aFxHalf; decide

private theorem treeidx_hi_aOf [AValModel] (ti : AlienNative.Treeidx) :
    treeidx_hi (AlienNative.aOf_Treeidx ti) = AlienTypedPrelude.aOfI64 ti.hi := by
  simp [treeidx_hi, AlienNative.aOf_Treeidx, AlienTypedPrelude.aOfI64, aGuardTy, aIsRawStruct, aVecRef]

private theorem treeidx_lo_aOf [AValModel] (ti : AlienNative.Treeidx) :
    treeidx_lo (AlienNative.aOf_Treeidx ti) = AlienTypedPrelude.aOfI64 ti.lo := by
  simp [treeidx_lo, AlienNative.aOf_Treeidx, AlienTypedPrelude.aOfI64, aGuardTy, aIsRawStruct, aVecRef]

private theorem isRawStruct_aOf_Treeidx (ti : AlienNative.Treeidx) :
    aIsRawStruct 0 "__struct_treeidx" 2 (AlienNative.aOf_Treeidx ti) = true := by
  simp [AlienNative.aOf_Treeidx, aIsRawStruct]

private theorem make_treeidx_aOf (a b : Int64) :
    make_treeidx (AlienTypedPrelude.aOfI64 a) (AlienTypedPrelude.aOfI64 b) =
      AlienNative.aOf_Treeidx (AlienNative.Treeidx.mk a b) := by
  unfold make_treeidx AlienNative.aOf_Treeidx
  rw [AlienTypedPrelude.aIn64_aOfI64 a, AlienTypedPrelude.aIn64_aOfI64 b]
  rfl

/-- Exact split-64 leaf extraction (`lo mod 2^hp`), strict `< 2^hp` bound, and universal
    fix61 `AlienNative` bridge for live `tree_idx_step_leaf`. -/
theorem tree_idx_step_leaf_sound [AValModel] :
    (forall hi lo hp : Nat,
      hi < 4294967296 -> lo < 4294967296 -> 1 <= hp -> hp <= 31 ->
      tree_idx_step_leaf (make_treeidx (AVal.int hi) (AVal.int lo)) (AVal.int hp) =
        AVal.int (treeIdxLeafSpec lo hp : Int) /\
      treeIdxLeafSpec lo hp < 2 ^ hp) /\
    (forall (ti : AlienNative.Treeidx) (hp : Int64),
      AlienTypedPrelude.alienInFix61I64 ti.lo -> AlienTypedPrelude.alienInFix61I64 hp ->
      AlienTypedPrelude.aOfI64 (AlienNative.tree_idx_step_leaf ti hp) =
        tree_idx_step_leaf (AlienNative.aOf_Treeidx ti) (AlienTypedPrelude.aOfI64 hp)) := by
  constructor
  . intro hi lo hp hhi hlo h1 h2
    have hex : tree_idx_step_leaf (make_treeidx (AVal.int hi) (AVal.int lo)) (AVal.int hp) =
        AVal.int (treeIdxLeafSpec lo hp : Int) := by
      have hmask := tree_idx_mask_aval hp h1 h2
      have hpow : 2 ^ hp <= 2147483648 := pow2_le_31 hp h2
      have hmod_lt : lo % 2 ^ hp < 1152921504606846976 := by
        have h := Nat.mod_lt lo (Nat.two_pow_pos hp)
        omega
      have hand : aFxAndInt (lo : Int) ((2 ^ hp - 1 : Nat) : Int) = ((lo % 2 ^ hp : Nat) : Int) := by
        rw [aFxAndInt_nat lo (2 ^ hp - 1) (by omega) (by omega), Nat.and_two_pow_sub_one_eq_mod]
      have hfxlo : aIsFix (lo : Int) = true := aIsFix_of_in61 lo (And.intro (by omega) (by omega))
      have hfxm : aIsFix ((2 ^ hp - 1 : Nat) : Int) = true := aIsFix_of_in61 (2 ^ hp - 1 : Nat) (And.intro (by omega) (by omega))
      have hin_res : aIn61 (AVal.int ((lo % 2 ^ hp : Nat) : Int)) = true := aIn61_of_in61 (lo % 2 ^ hp : Nat) (And.intro (by omega) (by omega))
      have hlo_mk := treeidx_lo_mk hi lo hhi hlo
      have hti_mk := make_treeidx_eq hi lo hhi hlo
      unfold tree_idx_step_leaf treeIdxLeafSpec
      rw [hlo_mk, hti_mk, hmask, aIn61_of_in61 hp (And.intro (by omega) (by omega))]
      simp only [aGuard, aGuardTy, aIsRawStruct, List.length_cons, List.length_nil,
                 Bool.and_self, ite_true, aFxAnd, hfxlo, hfxm, hand, aRet61, hin_res]
      rfl

    exact And.intro hex (Nat.mod_lt lo (Nat.two_pow_pos hp))
  . intro ti hp hlo hhp
    let p2 := AlienTypedPrelude.aFx61Shl (Int64.ofInt 1) hp
    let mask := AlienTypedPrelude.aFx61Sub p2 (Int64.ofInt 1)
    have h1 : AVal.int 1 = AlienTypedPrelude.aOfI64 (Int64.ofInt 1) := rfl
    have hshl := AlienTypedPrelude.aFxShl_aOfI64 (Int64.ofInt 1) hp alienInFix61I64_lit1 hhp
    have hsub := AlienTypedPrelude.aFxSub_aOfI64 p2 (Int64.ofInt 1)
      (AlienTypedPrelude.aFx61Shl_inFix61 (Int64.ofInt 1) hp) alienInFix61I64_lit1
    have hand := AlienTypedPrelude.aFxAnd_aOfI64 ti.lo mask hlo
      (AlienTypedPrelude.aFx61Sub_inFix61 p2 (Int64.ofInt 1))
    have hret := AlienTypedPrelude.aRet61_aOfI64 (AlienTypedPrelude.aFx61And_inFix61 ti.lo mask)
    unfold AlienNative.tree_idx_step_leaf tree_idx_step_leaf
    rw [isRawStruct_aOf_Treeidx ti, AlienTypedPrelude.aIn61_aOfI64 hhp, treeidx_lo_aOf ti]
    simp only [aGuardTy, aGuard, ite_true]
    rw [h1, hshl, hsub, hand, hret]


/-- Exact split-64 quotient shift (`hi / 2^hp`, `(lo / 2^hp) + (hi mod 2^hp) * 2^(32 - hp)`),
    64-bit Euclidean recomposition `(nextHi * 2^32 + nextLo) * 2^hp + leaf = hi * 2^32 + lo`,
    `< 2^32 < 2^60` fixnum safety, and universal fix61 `AlienNative` bridge for live
    `tree_idx_step_next`. -/
theorem tree_idx_step_next_sound [AValModel] :
    (forall hi lo hp : Nat,
      hi < 4294967296 -> lo < 4294967296 -> 1 <= hp -> hp <= 31 ->
      tree_idx_step_next (make_treeidx (AVal.int hi) (AVal.int lo)) (AVal.int hp) =
        make_treeidx (AVal.int (treeIdxNextHiSpec hi hp : Int))
                     (AVal.int (treeIdxNextLoSpec hi lo hp : Int)) /\
      (treeIdxNextHiSpec hi hp * 4294967296 + treeIdxNextLoSpec hi lo hp) * 2 ^ hp +
        treeIdxLeafSpec lo hp = hi * 4294967296 + lo /\
      treeIdxNextHiSpec hi hp < 4294967296 /\
      treeIdxNextLoSpec hi lo hp < 4294967296) /\
    (forall (ti : AlienNative.Treeidx) (hp : Int64),
      AlienTypedPrelude.alienInFix61I64 ti.hi -> AlienTypedPrelude.alienInFix61I64 ti.lo ->
      AlienTypedPrelude.alienInFix61I64 hp ->
      AlienNative.aOf_Treeidx (AlienNative.tree_idx_step_next ti hp) =
        tree_idx_step_next (AlienNative.aOf_Treeidx ti) (AlienTypedPrelude.aOfI64 hp)) := by
  constructor
  . intro hi lo hp hhi hlo h1 h2
    have hex : tree_idx_step_next (make_treeidx (AVal.int hi) (AVal.int lo)) (AVal.int hp) =
        make_treeidx (AVal.int (treeIdxNextHiSpec hi hp : Int))
                     (AVal.int (treeIdxNextLoSpec hi lo hp : Int)) := by
      have hpow_le : 2 ^ hp <= 2147483648 := pow2_le_31 hp h2
      have hpow_mul : 2 ^ hp * 2 ^ (32 - hp) = 4294967296 := by
        rw [<- Nat.pow_add, show hp + (32 - hp) = 32 by omega, pow2_32]
      have hmask := tree_idx_mask_aval hp h1 h2
      have hrem_lt : hi % 2 ^ hp < 2 ^ hp := Nat.mod_lt hi (Nat.two_pow_pos hp)
      have hcarry_lt : (hi % 2 ^ hp) * 2 ^ (32 - hp) < 4294967296 := by
        have hmul : (hi % 2 ^ hp) * 2 ^ (32 - hp) < 2 ^ hp * 2 ^ (32 - hp) :=
          Nat.mul_lt_mul_of_pos_right hrem_lt (Nat.two_pow_pos (32 - hp))
        omega
      have hlo_div_lt : lo / 2 ^ hp < 4294967296 :=
        Nat.lt_of_le_of_lt (Nat.div_le_self lo (2 ^ hp)) hlo
      have hhi_div_lt : hi / 2 ^ hp < 4294967296 :=
        Nat.lt_of_le_of_lt (Nat.div_le_self hi (2 ^ hp)) hhi
      have hnext_lo_eq := tree_idx_next_lo_eq hi lo hp hlo h2
      have hnext_lo_lt : treeIdxNextLoSpec hi lo hp < 4294967296 := by
        unfold treeIdxNextLoSpec
        have hdiv_lt : lo / 2 ^ hp < 2 ^ (32 - hp) :=
          (Nat.div_lt_iff_lt_mul (Nat.two_pow_pos hp)).mpr (by rw [Nat.mul_comm, hpow_mul]; exact hlo)
        have hmul_le : (hi % 2 ^ hp) * 2 ^ (32 - hp) + 2 ^ (32 - hp) <= 2 ^ hp * 2 ^ (32 - hp) := by
          have hsucc : hi % 2 ^ hp + 1 <= 2 ^ hp := hrem_lt
          have := Nat.mul_le_mul_right (2 ^ (32 - hp)) hsucc
          simpa [Nat.add_mul, Nat.one_mul] using this
        omega
      have hsub32 : aFxSub (AVal.int 32) (AVal.int (hp : Int)) = AVal.int ((32 - hp : Nat) : Int) := by
        have hfx32 : aIsFix 32 = true := aIsFix_of_in61 32 (And.intro (by omega) (by omega))
        have hfxhp : aIsFix (hp : Int) = true := aIsFix_of_in61 hp (And.intro (by omega) (by omega))
        have hw32 : aFxWrap 32 = 32 := aFxWrap_eq_of_in61 32 (And.intro (by omega) (by omega))
        have hwhp : aFxWrap (hp : Int) = (hp : Int) := aFxWrap_nat_lt_pow60 hp (by omega)
        simp only [aFxSub, hfx32, hfxhp, Bool.and_self, ite_true, aFxSubInt, hw32, hwhp]
        have hcast : (32 : Int) - (hp : Int) = ((32 - hp : Nat) : Int) := by omega
        rw [hcast]
        exact congrArg AVal.int (aFxWrap_nat_lt_pow60 (32 - hp) (by omega))
      have hand_hi : aFxAndInt (hi : Int) ((2 ^ hp - 1 : Nat) : Int) = ((hi % 2 ^ hp : Nat) : Int) := by
        rw [aFxAndInt_nat hi (2 ^ hp - 1) (by omega) (by omega), Nat.and_two_pow_sub_one_eq_mod]
      have hcarry_shl : aFxShlInt ((hi % 2 ^ hp : Nat) : Int) ((32 - hp : Nat) : Int) =
          (((hi % 2 ^ hp) * 2 ^ (32 - hp) : Nat) : Int) :=
        aFxShlInt_nat (hi % 2 ^ hp) (32 - hp) (by omega) (by omega) (by omega)
      have hshr_lo : aFxShrInt (lo : Int) (hp : Int) = ((lo / 2 ^ hp : Nat) : Int) :=
        aFxShrInt_nat lo hp (by omega) (by omega)
      have hshr_hi : aFxShrInt (hi : Int) (hp : Int) = ((hi / 2 ^ hp : Nat) : Int) :=
        aFxShrInt_nat hi hp (by omega) (by omega)
      have hor_lo : aFxOrInt ((lo / 2 ^ hp : Nat) : Int) (((hi % 2 ^ hp) * 2 ^ (32 - hp) : Nat) : Int) =
          ((treeIdxNextLoSpec hi lo hp : Nat) : Int) := by
        rw [aFxOrInt_nat (lo / 2 ^ hp) ((hi % 2 ^ hp) * 2 ^ (32 - hp)) (by omega) (by omega)
            (by rw [hnext_lo_eq]; omega), hnext_lo_eq]
      have hfxhi : aIsFix (hi : Int) = true := aIsFix_of_in61 hi (And.intro (by omega) (by omega))
      have hfxlo : aIsFix (lo : Int) = true := aIsFix_of_in61 lo (And.intro (by omega) (by omega))
      have hfxhp : aIsFix (hp : Int) = true := aIsFix_of_in61 hp (And.intro (by omega) (by omega))
      have hfxm : aIsFix ((2 ^ hp - 1 : Nat) : Int) = true := aIsFix_of_in61 (2 ^ hp - 1 : Nat) (And.intro (by omega) (by omega))
      have hfxrem : aIsFix ((hi % 2 ^ hp : Nat) : Int) = true := aIsFix_of_in61 (hi % 2 ^ hp : Nat) (And.intro (by omega) (by omega))
      have hfx32m : aIsFix ((32 - hp : Nat) : Int) = true := aIsFix_of_in61 (32 - hp : Nat) (And.intro (by omega) (by omega))
      have hfxld : aIsFix ((lo / 2 ^ hp : Nat) : Int) = true :=
        aIsFix_of_in61 (lo / 2 ^ hp : Nat) (And.intro (Int.natCast_nonneg _) (by omega))
      have hfxcar : aIsFix (((hi % 2 ^ hp) * 2 ^ (32 - hp) : Nat) : Int) = true :=
        aIsFix_of_in61 ((hi % 2 ^ hp) * 2 ^ (32 - hp) : Nat) (And.intro (Int.natCast_nonneg _) (by omega))
      have hhi_mk := treeidx_hi_mk hi lo hhi hlo
      have hlo_mk := treeidx_lo_mk hi lo hhi hlo
      have hti_mk := make_treeidx_eq hi lo hhi hlo
      have hout_mk := make_treeidx_eq (hi / 2 ^ hp) (treeIdxNextLoSpec hi lo hp) hhi_div_lt hnext_lo_lt
      have h_and_aval : aFxAnd (AVal.int hi) (AVal.int ((2 ^ hp - 1 : Nat) : Int)) = AVal.int ((hi % 2 ^ hp : Nat) : Int) := by
        simp only [aFxAnd, hfxhi, hfxm, Bool.and_self, ite_true, hand_hi]
      have h_car_aval : aFxShl (AVal.int ((hi % 2 ^ hp : Nat) : Int)) (AVal.int ((32 - hp : Nat) : Int)) =
          AVal.int (((hi % 2 ^ hp) * 2 ^ (32 - hp) : Nat) : Int) := by
        simp only [aFxShl, hfxrem, hfx32m, Bool.and_self, ite_true, hcarry_shl]
      have h_slo_aval : aFxShr (AVal.int lo) (AVal.int hp) = AVal.int ((lo / 2 ^ hp : Nat) : Int) := by
        simp only [aFxShr, hfxlo, hfxhp, Bool.and_self, ite_true, hshr_lo]
      have h_shi_aval : aFxShr (AVal.int hi) (AVal.int hp) = AVal.int ((hi / 2 ^ hp : Nat) : Int) := by
        simp only [aFxShr, hfxhi, hfxhp, Bool.and_self, ite_true, hshr_hi]
      have h_or_aval : aFxOr (AVal.int ((lo / 2 ^ hp : Nat) : Int))
          (AVal.int (((hi % 2 ^ hp) * 2 ^ (32 - hp) : Nat) : Int)) =
          AVal.int ((treeIdxNextLoSpec hi lo hp : Nat) : Int) := by
        simp only [aFxOr, hfxld, hfxcar, Bool.and_self, ite_true, hor_lo]
      unfold tree_idx_step_next treeIdxNextHiSpec
      dsimp only
      rw [hhi_mk, hlo_mk, hti_mk, hmask, hsub32, h_and_aval, h_car_aval, h_slo_aval, h_shi_aval, h_or_aval,
          hout_mk, aIn61_of_in61 hp (And.intro (by omega) (by omega))]
      simp only [aGuard, aGuardTy, aIsRawStruct, List.length_cons, List.length_nil, ite_true]
      simp

    have hr := tree_idx_step_64bit_recomp hi lo hp hhi hlo h1 h2
    exact And.intro hex (And.intro hr.1 (And.intro hr.2.2.1 hr.2.2.2))
  . intro ti hp hhi hlo hhp
    let p2 := AlienTypedPrelude.aFx61Shl (Int64.ofInt 1) hp
    let mask := AlienTypedPrelude.aFx61Sub p2 (Int64.ofInt 1)
    let rem := AlienTypedPrelude.aFx61And ti.hi mask
    let sh32 := AlienTypedPrelude.aFx61Sub (Int64.ofInt 32) hp
    let carry := AlienTypedPrelude.aFx61Shl rem sh32
    let loShr := AlienTypedPrelude.aFx61Shr ti.lo hp
    have h1 : AVal.int 1 = AlienTypedPrelude.aOfI64 (Int64.ofInt 1) := rfl
    have h32 : AVal.int 32 = AlienTypedPrelude.aOfI64 (Int64.ofInt 32) := rfl
    have hshl1 := AlienTypedPrelude.aFxShl_aOfI64 (Int64.ofInt 1) hp alienInFix61I64_lit1 hhp
    have hmask := AlienTypedPrelude.aFxSub_aOfI64 p2 (Int64.ofInt 1)
      (AlienTypedPrelude.aFx61Shl_inFix61 (Int64.ofInt 1) hp) alienInFix61I64_lit1
    have hand_hi := AlienTypedPrelude.aFxAnd_aOfI64 ti.hi mask hhi
      (AlienTypedPrelude.aFx61Sub_inFix61 p2 (Int64.ofInt 1))
    have hsub32 := AlienTypedPrelude.aFxSub_aOfI64 (Int64.ofInt 32) hp alienInFix61I64_lit32 hhp
    have hcarry := AlienTypedPrelude.aFxShl_aOfI64 rem sh32
      (AlienTypedPrelude.aFx61And_inFix61 ti.hi mask)
      (AlienTypedPrelude.aFx61Sub_inFix61 (Int64.ofInt 32) hp)
    have hshr_lo := AlienTypedPrelude.aFxShr_aOfI64 ti.lo hp hlo hhp
    have hshr_hi := AlienTypedPrelude.aFxShr_aOfI64 ti.hi hp hhi hhp
    have hor_lo := AlienTypedPrelude.aFxOr_aOfI64 loShr carry
      (AlienTypedPrelude.aFx61Shr_inFix61 ti.lo hp)
      (AlienTypedPrelude.aFx61Shl_inFix61 rem sh32)
    unfold AlienNative.tree_idx_step_next tree_idx_step_next
    dsimp only
    rw [isRawStruct_aOf_Treeidx ti, AlienTypedPrelude.aIn61_aOfI64 hhp,
        treeidx_hi_aOf ti, treeidx_lo_aOf ti]
    simp only [aGuardTy, aGuard, ite_true]
    rw [h1, h32, hshl1, hmask, hand_hi, hsub32, hcarry, hshr_lo, hshr_hi, hor_lo,
        make_treeidx_aOf, isRawStruct_aOf_Treeidx]
    rfl


-- ============================================================================
-- 6. Big-Endian `bswap32_fx` (exact byte permutation, involution, injectivity)
-- ============================================================================

private theorem u32_decomp (k : Nat) (hk : k < 4294967296) :
    k = (k % 256) + ((k / 256) % 256) * 256 +
      ((k / 65536) % 256) * 65536 + ((k / 16777216) % 256) * 16777216 := by
  omega

private theorem bswap32_bytes_inv (b0 b1 b2 b3 : Nat)
    (h0 : b0 < 256) (h1 : b1 < 256) (h2 : b2 < 256) (h3 : b3 < 256) :
    let r := b0 * 16777216 + b1 * 65536 + b2 * 256 + b3
    (r % 256) * 16777216 + ((r / 256) % 256) * 65536 +
      ((r / 65536) % 256) * 256 + (r / 16777216) % 256 =
    b0 + b1 * 256 + b2 * 65536 + b3 * 16777216 := by
  dsimp only
  have h_r0 : (b0 * 16777216 + b1 * 65536 + b2 * 256 + b3) % 256 = b3 := by omega
  have h_r1 : ((b0 * 16777216 + b1 * 65536 + b2 * 256 + b3) / 256) % 256 = b2 := by omega
  have h_r2 : ((b0 * 16777216 + b1 * 65536 + b2 * 256 + b3) / 65536) % 256 = b1 := by omega
  have h_r3 : ((b0 * 16777216 + b1 * 65536 + b2 * 256 + b3) / 16777216) % 256 = b0 := by omega
  rw [h_r0, h_r1, h_r2, h_r3]
  omega

private theorem bswap32_bytes_inj (a0 a1 a2 a3 b0 b1 b2 b3 : Nat)
    (ha1 : a1 < 256) (ha2 : a2 < 256) (ha3 : a3 < 256)
    (hb1 : b1 < 256) (hb2 : b2 < 256) (hb3 : b3 < 256)
    (heq : a0 * 16777216 + a1 * 65536 + a2 * 256 + a3 =
           b0 * 16777216 + b1 * 65536 + b2 * 256 + b3) :
    a0 = b0 /\ a1 = b1 /\ a2 = b2 /\ a3 = b3 := by
  omega

private theorem aFxShr_int_nat (n k : Nat) (hn : n < 1152921504606846976) (hk : k < 61) :
    aFxShr (AVal.int (n : Int)) (AVal.int (k : Int)) = AVal.int ((n / 2 ^ k : Nat) : Int) := by
  have h1 : aIsFix (n : Int) = true := aIsFix_of_in61 n (And.intro (by omega) (by omega))
  have h2 : aIsFix (k : Int) = true := aIsFix_of_in61 k (And.intro (by omega) (by omega))
  simp only [aFxShr, h1, h2, Bool.and_self, ite_true, aFxShrInt_nat n k hn hk]

private theorem aFxAnd_int_255 (n : Nat) (hn : n < 1152921504606846976) :
    aFxAnd (AVal.int (n : Int)) (AVal.int 255) = AVal.int ((n % 256 : Nat) : Int) := by
  have h1 : aIsFix (n : Int) = true := aIsFix_of_in61 n (And.intro (by omega) (by omega))
  have h2 : aIsFix 255 = true := aIsFix_of_in61 255 (And.intro (by omega) (by omega))
  have ha : aFxAndInt (n : Int) 255 = ((n % 256 : Nat) : Int) := by
    simpa [nat_and_255] using aFxAndInt_nat n 255 hn (by decide)
  simp only [aFxAnd, h1, h2, Bool.and_self, ite_true, ha]

private theorem aFxShl_int_nat (n k : Nat) (hn : n < 1152921504606846976) (hk : k < 61)
    (hprod : n * 2 ^ k < 1152921504606846976) :
    aFxShl (AVal.int (n : Int)) (AVal.int (k : Int)) = AVal.int ((n * 2 ^ k : Nat) : Int) := by
  have h1 : aIsFix (n : Int) = true := aIsFix_of_in61 n (And.intro (by omega) (by omega))
  have h2 : aIsFix (k : Int) = true := aIsFix_of_in61 k (And.intro (by omega) (by omega))
  simp only [aFxShl, h1, h2, Bool.and_self, ite_true, aFxShlInt_nat n k hn hk hprod]

private theorem aFxOr_int_nat (a b : Nat) (ha : a < 1152921504606846976) (hb : b < 1152921504606846976)
    (hor : a ||| b < 1152921504606846976) :
    aFxOr (AVal.int (a : Int)) (AVal.int (b : Int)) = AVal.int ((a ||| b : Nat) : Int) := by
  have h1 : aIsFix (a : Int) = true := aIsFix_of_in61 a (And.intro (by omega) (by omega))
  have h2 : aIsFix (b : Int) = true := aIsFix_of_in61 b (And.intro (by omega) (by omega))
  simp only [aFxOr, h1, h2, Bool.and_self, ite_true, aFxOrInt_nat a b ha hb hor]

/-- Exact 4-byte reversal on raw `AVal` (`bswap32_fx`) and `_typed` (`bswap32_fx_typed`),
    `[0, 2^32)` closure, involution, and injectivity for all `0 <= n, m < 2^32`. -/
theorem bswap32_fx_exact_involutive_bridge [AValModel] (n m : Nat)
    (hn : n < 4294967296) (hm : m < 4294967296) :
    bswap32_fx (AVal.int n) =
      AVal.int (((n % 256) * 16777216 + ((n / 256) % 256) * 65536 +
                 ((n / 65536) % 256) * 256 + (n / 16777216) % 256 : Nat) : Int) /\
    bswap32_fx (AVal.int n) = AVal.int (bswap32_fx_typed n) /\
    (0 <= bswap32_fx_typed n /\ bswap32_fx_typed n < 4294967296) /\
    bswap32_fx_typed (bswap32_fx_typed n) = n /\
    (bswap32_fx_typed n = bswap32_fx_typed m -> n = m) := by
  have bswap32_fx_exact_bytes (n : Nat) (hn : n < 4294967296) :
      bswap32_fx_typed (n : Int) =
        (((n % 256) * 16777216 + ((n / 256) % 256) * 65536 +
          ((n / 65536) % 256) * 256 + (n / 16777216) % 256 : Nat) : Int) := by
    let b0 := n % 256
    let b1 := (n / 256) % 256
    let b2 := (n / 65536) % 256
    let b3 := (n / 16777216) % 256
    have hb0 : b0 < 256 := Nat.mod_lt _ (by decide)
    have hb1 : b1 < 256 := Nat.mod_lt _ (by decide)
    have hb2 : b2 < 256 := Nat.mod_lt _ (by decide)
    have hb3 : b3 < 256 := Nat.mod_lt _ (by decide)
    have hsh8 : aFxShrInt (n : Int) 8 = ((n / 256 : Nat) : Int) := by
      simpa [pow2_8] using aFxShrInt_nat n 8 (by omega) (by decide)
    have hsh16 : aFxShrInt (n : Int) 16 = ((n / 65536 : Nat) : Int) := by
      simpa [pow2_16] using aFxShrInt_nat n 16 (by omega) (by decide)
    have hsh24 : aFxShrInt (n : Int) 24 = ((n / 16777216 : Nat) : Int) := by
      simpa [pow2_24] using aFxShrInt_nat n 24 (by omega) (by decide)
    have ha0 : aFxAndInt (n : Int) 255 = (b0 : Int) := by
      simpa [b0, nat_and_255] using aFxAndInt_nat n 255 (by omega) (by decide)
    have ha1 : aFxAndInt ((n / 256 : Nat) : Int) 255 = (b1 : Int) := by
      simpa [b1, nat_and_255] using aFxAndInt_nat (n / 256) 255 (by omega) (by decide)
    have ha2 : aFxAndInt ((n / 65536 : Nat) : Int) 255 = (b2 : Int) := by
      simpa [b2, nat_and_255] using aFxAndInt_nat (n / 65536) 255 (by omega) (by decide)
    have ha3 : aFxAndInt ((n / 16777216 : Nat) : Int) 255 = (b3 : Int) := by
      simpa [b3, nat_and_255] using aFxAndInt_nat (n / 16777216) 255 (by omega) (by decide)
    have hs0 : aFxShlInt (b0 : Int) 24 = ((b0 * 16777216 : Nat) : Int) := by
      simpa [pow2_24] using aFxShlInt_nat b0 24 (by omega) (by decide) (by rw [pow2_24]; omega)
    have hs1 : aFxShlInt (b1 : Int) 16 = ((b1 * 65536 : Nat) : Int) := by
      simpa [pow2_16] using aFxShlInt_nat b1 16 (by omega) (by decide) (by rw [pow2_16]; omega)
    have hs2 : aFxShlInt (b2 : Int) 8 = ((b2 * 256 : Nat) : Int) := by
      simpa [pow2_8] using aFxShlInt_nat b2 8 (by omega) (by decide) (by rw [pow2_8]; omega)
    have hor23 : (b2 * 256) ||| b3 = b2 * 256 + b3 :=
      nat_mul_256_or_add b2 b3 hb3
    have hor123 : (b1 * 65536) ||| (b2 * 256 + b3) = b1 * 65536 + (b2 * 256 + b3) :=
      nat_mul_65536_or_add b1 (b2 * 256 + b3) (by omega)
    have hor0123 : (b0 * 16777216) ||| (b1 * 65536 + (b2 * 256 + b3)) =
        b0 * 16777216 + (b1 * 65536 + (b2 * 256 + b3)) :=
      nat_mul_16777216_or_add b0 (b1 * 65536 + (b2 * 256 + b3)) (by omega)
    unfold bswap32_fx_typed
    rw [hsh8, hsh16, hsh24, ha0, ha1, ha2, ha3, hs0, hs1, hs2]
    rw [aFxOrInt_nat (b2 * 256) b3 (by omega) (by omega) (by rw [hor23]; omega), hor23]
    rw [aFxOrInt_nat (b1 * 65536) (b2 * 256 + b3) (by omega) (by omega) (by rw [hor123]; omega), hor123]
    rw [aFxOrInt_nat (b0 * 16777216) (b1 * 65536 + (b2 * 256 + b3)) (by omega) (by omega)
        (by rw [hor0123]; omega), hor0123]
    dsimp only [b0, b1, b2, b3]
    omega

  have hri : (0 <= bswap32_fx_typed n /\ bswap32_fx_typed n < 4294967296) /\
      bswap32_fx_typed (bswap32_fx_typed n) = n /\
      (bswap32_fx_typed n = bswap32_fx_typed m -> n = m) := by
    have heq_n := bswap32_fx_exact_bytes n hn
    have heq_m := bswap32_fx_exact_bytes m hm
    have hb0 : n % 256 < 256 := Nat.mod_lt _ (by decide)
    have hb1 : (n / 256) % 256 < 256 := Nat.mod_lt _ (by decide)
    have hb2 : (n / 65536) % 256 < 256 := Nat.mod_lt _ (by decide)
    have hb3 : (n / 16777216) % 256 < 256 := Nat.mod_lt _ (by decide)
    let r : Nat := (n % 256) * 16777216 + ((n / 256) % 256) * 65536 +
      ((n / 65536) % 256) * 256 + (n / 16777216) % 256
    have hr : r < 4294967296 := by dsimp [r]; omega
    refine And.intro (And.intro (by rw [heq_n]; exact Int.natCast_nonneg _) (by rw [heq_n]; exact Int.ofNat_lt.mpr hr)) (And.intro ?_ ?_)
    . rw [heq_n]
      change bswap32_fx_typed (r : Int) = n
      rw [bswap32_fx_exact_bytes r hr]
      exact congrArg (fun k : Nat => (k : Int))
        ((bswap32_bytes_inv _ _ _ _ hb0 hb1 hb2 hb3).trans (u32_decomp n hn).symm)
    . intro h
      rw [heq_n, heq_m] at h
      have hnat := Int.ofNat.inj h
      have hinj := bswap32_bytes_inj _ _ _ _ _ _ _ _ hb1 hb2 hb3
        (Nat.mod_lt _ (by decide)) (Nat.mod_lt _ (by decide)) (Nat.mod_lt _ (by decide)) hnat
      rw [u32_decomp n hn, u32_decomp m hm, hinj.1, hinj.2.1, hinj.2.2.1, hinj.2.2.2]

  have hav : bswap32_fx (AVal.int n) = AVal.int (bswap32_fx_typed n) := by
    let b0 := n % 256
    let b1 := (n / 256) % 256
    let b2 := (n / 65536) % 256
    let b3 := (n / 16777216) % 256
    have hb0 : b0 < 256 := Nat.mod_lt _ (by decide)
    have hb1 : b1 < 256 := Nat.mod_lt _ (by decide)
    have hb2 : b2 < 256 := Nat.mod_lt _ (by decide)
    have hb3 : b3 < 256 := Nat.mod_lt _ (by decide)
    have hsh8 : aFxShr (AVal.int (n : Int)) (AVal.int 8) = AVal.int ((n / 256 : Nat) : Int) := by
      simpa [pow2_8] using aFxShr_int_nat n 8 (by omega) (by decide)
    have hsh16 : aFxShr (AVal.int (n : Int)) (AVal.int 16) = AVal.int ((n / 65536 : Nat) : Int) := by
      simpa [pow2_16] using aFxShr_int_nat n 16 (by omega) (by decide)
    have hsh24 : aFxShr (AVal.int (n : Int)) (AVal.int 24) = AVal.int ((n / 16777216 : Nat) : Int) := by
      simpa [pow2_24] using aFxShr_int_nat n 24 (by omega) (by decide)
    have ha0 : aFxAnd (AVal.int (n : Int)) (AVal.int 255) = AVal.int (b0 : Int) :=
      aFxAnd_int_255 n (by omega)
    have ha1 : aFxAnd (AVal.int ((n / 256 : Nat) : Int)) (AVal.int 255) = AVal.int (b1 : Int) :=
      aFxAnd_int_255 (n / 256) (by omega)
    have ha2 : aFxAnd (AVal.int ((n / 65536 : Nat) : Int)) (AVal.int 255) = AVal.int (b2 : Int) :=
      aFxAnd_int_255 (n / 65536) (by omega)
    have ha3 : aFxAnd (AVal.int ((n / 16777216 : Nat) : Int)) (AVal.int 255) = AVal.int (b3 : Int) :=
      aFxAnd_int_255 (n / 16777216) (by omega)
    have hs0 : aFxShl (AVal.int (b0 : Int)) (AVal.int 24) = AVal.int ((b0 * 16777216 : Nat) : Int) := by
      simpa [pow2_24] using aFxShl_int_nat b0 24 (by omega) (by decide) (by rw [pow2_24]; omega)
    have hs1 : aFxShl (AVal.int (b1 : Int)) (AVal.int 16) = AVal.int ((b1 * 65536 : Nat) : Int) := by
      simpa [pow2_16] using aFxShl_int_nat b1 16 (by omega) (by decide) (by rw [pow2_16]; omega)
    have hs2 : aFxShl (AVal.int (b2 : Int)) (AVal.int 8) = AVal.int ((b2 * 256 : Nat) : Int) := by
      simpa [pow2_8] using aFxShl_int_nat b2 8 (by omega) (by decide) (by rw [pow2_8]; omega)
    have hor23_n : (b2 * 256) ||| b3 = b2 * 256 + b3 := nat_mul_256_or_add b2 b3 hb3
    have hor123_n : (b1 * 65536) ||| (b2 * 256 + b3) = b1 * 65536 + (b2 * 256 + b3) :=
      nat_mul_65536_or_add b1 (b2 * 256 + b3) (by omega)
    have hor0123_n : (b0 * 16777216) ||| (b1 * 65536 + (b2 * 256 + b3)) =
        b0 * 16777216 + (b1 * 65536 + (b2 * 256 + b3)) :=
      nat_mul_16777216_or_add b0 (b1 * 65536 + (b2 * 256 + b3)) (by omega)
    have hor23 : aFxOr (AVal.int ((b2 * 256 : Nat) : Int)) (AVal.int (b3 : Int)) =
        AVal.int ((b2 * 256 + b3 : Nat) : Int) := by
      rw [aFxOr_int_nat _ _ (by omega) (by omega) (by rw [hor23_n]; omega), hor23_n]
    have hor123 : aFxOr (AVal.int ((b1 * 65536 : Nat) : Int)) (AVal.int ((b2 * 256 + b3 : Nat) : Int)) =
        AVal.int ((b1 * 65536 + (b2 * 256 + b3) : Nat) : Int) := by
      rw [aFxOr_int_nat _ _ (by omega) (by omega) (by rw [hor123_n]; omega), hor123_n]
    have hor0123 : aFxOr (AVal.int ((b0 * 16777216 : Nat) : Int))
        (AVal.int ((b1 * 65536 + (b2 * 256 + b3) : Nat) : Int)) =
        AVal.int ((b0 * 16777216 + (b1 * 65536 + (b2 * 256 + b3)) : Nat) : Int) := by
      rw [aFxOr_int_nat _ _ (by omega) (by omega) (by rw [hor0123_n]; omega), hor0123_n]
    have hret_eq : ((b0 * 16777216 + (b1 * 65536 + (b2 * 256 + b3)) : Nat) : Int) = bswap32_fx_typed n := by
      rw [bswap32_fx_exact_bytes n hn]; dsimp only [b0, b1, b2, b3]; omega
    unfold bswap32_fx
    rw [aIn61_of_in61 n (And.intro (by omega) (by omega))]
    simp only [aGuard, ite_true]
    rw [hsh8, hsh16, hsh24, ha0, ha1, ha2, ha3, hs0, hs1, hs2, hor23, hor123, hor0123]
    have hin : aIn61 (AVal.int ((b0 * 16777216 + (b1 * 65536 + (b2 * 256 + b3)) : Nat) : Int)) = true :=
      aIn61_of_in61 _ (And.intro (by omega) (by omega))
    simp only [aRet61, hin, ite_true]
    exact congrArg AVal.int hret_eq

  have heq := bswap32_fx_exact_bytes n hn
  exact And.intro (hav.trans (congrArg AVal.int heq))
    (And.intro hav (And.intro hri.1 (And.intro hri.2.1 hri.2.2)))

-- ============================================================================
-- 7. Message-Size Ceilings & 4-Lane CT Bit-Packers
-- ============================================================================

/-- Exact FIPS 205 message-size ceilings leave full prefix/M' headroom strictly below
    the 64 MiB (`2^26`) concatenation cap in both Pure and Pre-Hash modes. -/
theorem slhdsa_msg_caps_exact [AValModel] :
    slhdsa_max_msg_bytes = AVal.int 67100000 /\
    slhdsa_max_mprime_bytes = AVal.int 67100257 /\
    slhdsa_max_hash_msg_bytes = AVal.int 67108000 /\
    slhdsa_max_msg_bytes_typed = 67100000 /\
    slhdsa_max_mprime_bytes_typed = 67100257 /\
    slhdsa_max_hash_msg_bytes_typed = 67108000 /\
    slhdsa_max_msg_bytes_typed + 257 = slhdsa_max_mprime_bytes_typed /\
    slhdsa_max_mprime_bytes_typed < 67108864 /\
    slhdsa_max_hash_msg_bytes_typed + 332 < 67108864 := by
  refine And.intro (AlienNative.slhdsa_max_msg_bytes_aval_bridge.trans rfl)
    (And.intro (AlienNative.slhdsa_max_mprime_bytes_aval_bridge.trans rfl)
    (And.intro (AlienNative.slhdsa_max_hash_msg_bytes_aval_bridge.trans rfl)
    (And.intro rfl (And.intro rfl (And.intro rfl (And.intro (by decide) (And.intro (by decide) (by decide))))))))

/-- Exact 32-bit lane packing formula on raw `AVal` (`pack4`) and `_typed` (`pack4_typed`),
    `< 2^32` fixnum safety, and injectivity for all `0 <= a, b, c, d < 256`. -/
theorem pack4_exact_injective_bridge [AValModel] (a b c d a' b' c' d' : Nat)
    (ha : a < 256) (hb : b < 256) (hc : c < 256) (hd : d < 256)
    (ha' : a' < 256) (hb' : b' < 256) (hc' : c' < 256) (hd' : d' < 256) :
    pack4 (AVal.int a) (AVal.int b) (AVal.int c) (AVal.int d) =
      AVal.int ((a + b * 256 + c * 65536 + d * 16777216 : Nat) : Int) /\
    pack4_typed a b c d = ((a + b * 256 + c * 65536 + d * 16777216 : Nat) : Int) /\
    (0 <= pack4_typed a b c d /\ pack4_typed a b c d < 4294967296) /\
    (pack4_typed a b c d = pack4_typed a' b' c' d' -> a = a' /\ b = b' /\ c = c' /\ d = d') := by
  have heq (x y z w : Nat) (hx : x < 256) (hy : y < 256) (hz : z < 256) (hw : w < 256) :
      pack4_typed x y z w = ((x + y * 256 + z * 65536 + w * 16777216 : Nat) : Int) := by
    have hsy : aFxShlInt (y : Int) 8 = ((y * 256 : Nat) : Int) := by
      simpa [pow2_8] using aFxShlInt_nat y 8 (by omega) (by decide) (by rw [pow2_8]; omega)
    have hsz : aFxShlInt (z : Int) 16 = ((z * 65536 : Nat) : Int) := by
      simpa [pow2_16] using aFxShlInt_nat z 16 (by omega) (by decide) (by rw [pow2_16]; omega)
    have hsw : aFxShlInt (w : Int) 24 = ((w * 16777216 : Nat) : Int) := by
      simpa [pow2_24] using aFxShlInt_nat w 24 (by omega) (by decide) (by rw [pow2_24]; omega)
    have hor_zw : (z * 65536) ||| (w * 16777216) = w * 16777216 + z * 65536 := by
      rw [Nat.or_comm]; exact nat_mul_16777216_or_add w (z * 65536) (by omega)
    have hor_yzw : (y * 256) ||| (w * 16777216 + z * 65536) = (w * 256 + z) * 65536 + y * 256 := by
      rw [Nat.or_comm, show w * 16777216 + z * 65536 = (w * 256 + z) * 65536 by omega]
      exact nat_mul_65536_or_add (w * 256 + z) (y * 256) (by omega)
    have hor_xyzw : x ||| ((w * 256 + z) * 65536 + y * 256) = ((w * 256 + z) * 256 + y) * 256 + x := by
      rw [Nat.or_comm, show (w * 256 + z) * 65536 + y * 256 = ((w * 256 + z) * 256 + y) * 256 by omega]
      exact nat_mul_256_or_add ((w * 256 + z) * 256 + y) x hx
    unfold pack4_typed
    rw [hsy, hsz, hsw]
    rw [aFxOrInt_nat (z * 65536) (w * 16777216) (by omega) (by omega) (by rw [hor_zw]; omega), hor_zw]
    rw [aFxOrInt_nat (y * 256) (w * 16777216 + z * 65536) (by omega) (by omega) (by rw [hor_yzw]; omega), hor_yzw]
    rw [aFxOrInt_nat x ((w * 256 + z) * 65536 + y * 256) (by omega) (by omega) (by rw [hor_xyzw]; omega), hor_xyzw]
    omega
  have hav : pack4 (AVal.int a) (AVal.int b) (AVal.int c) (AVal.int d) =
      AVal.int ((a + b * 256 + c * 65536 + d * 16777216 : Nat) : Int) := by
    have hsb : aFxShl (AVal.int b) (AVal.int 8) = AVal.int ((b * 256 : Nat) : Int) := by
      simpa [pow2_8] using aFxShl_int_nat b 8 (by omega) (by decide) (by rw [pow2_8]; omega)
    have hsc : aFxShl (AVal.int c) (AVal.int 16) = AVal.int ((c * 65536 : Nat) : Int) := by
      simpa [pow2_16] using aFxShl_int_nat c 16 (by omega) (by decide) (by rw [pow2_16]; omega)
    have hsd : aFxShl (AVal.int d) (AVal.int 24) = AVal.int ((d * 16777216 : Nat) : Int) := by
      simpa [pow2_24] using aFxShl_int_nat d 24 (by omega) (by decide) (by rw [pow2_24]; omega)
    have hor_cd : (c * 65536) ||| (d * 16777216) = d * 16777216 + c * 65536 := by
      rw [Nat.or_comm]; exact nat_mul_16777216_or_add d (c * 65536) (by omega)
    have hor_bcd : (b * 256) ||| (d * 16777216 + c * 65536) = (d * 256 + c) * 65536 + b * 256 := by
      rw [Nat.or_comm, show d * 16777216 + c * 65536 = (d * 256 + c) * 65536 by omega]
      exact nat_mul_65536_or_add (d * 256 + c) (b * 256) (by omega)
    have hor_abcd : a ||| ((d * 256 + c) * 65536 + b * 256) = ((d * 256 + c) * 256 + b) * 256 + a := by
      rw [Nat.or_comm, show (d * 256 + c) * 65536 + b * 256 = ((d * 256 + c) * 256 + b) * 256 by omega]
      exact nat_mul_256_or_add ((d * 256 + c) * 256 + b) a ha
    have ho1 : aFxOr (AVal.int ((c * 65536 : Nat) : Int)) (AVal.int ((d * 16777216 : Nat) : Int)) =
        AVal.int ((d * 16777216 + c * 65536 : Nat) : Int) := by
      rw [aFxOr_int_nat _ _ (by omega) (by omega) (by rw [hor_cd]; omega), hor_cd]
    have ho2 : aFxOr (AVal.int ((b * 256 : Nat) : Int)) (AVal.int ((d * 16777216 + c * 65536 : Nat) : Int)) =
        AVal.int (((d * 256 + c) * 65536 + b * 256 : Nat) : Int) := by
      rw [aFxOr_int_nat _ _ (by omega) (by omega) (by rw [hor_bcd]; omega), hor_bcd]
    have ho3 : aFxOr (AVal.int a) (AVal.int (((d * 256 + c) * 65536 + b * 256 : Nat) : Int)) =
        AVal.int ((((d * 256 + c) * 256 + b) * 256 + a : Nat) : Int) := by
      rw [aFxOr_int_nat _ _ (by omega) (by omega) (by rw [hor_abcd]; omega), hor_abcd]
    unfold pack4
    rw [aIn61_of_in61 a (And.intro (by omega) (by omega)), aIn61_of_in61 b (And.intro (by omega) (by omega)),
        aIn61_of_in61 c (And.intro (by omega) (by omega)), aIn61_of_in61 d (And.intro (by omega) (by omega))]
    simp only [aGuard, ite_true]
    rw [hsb, hsc, hsd, ho1, ho2, ho3]
    have hin : aIn61 (AVal.int ((((d * 256 + c) * 256 + b) * 256 + a : Nat) : Int)) = true :=
      aIn61_of_in61 _ (And.intro (by omega) (by omega))
    simp only [aRet61, hin, ite_true]
    exact congrArg AVal.int (by omega)
  have h1 := heq a b c d ha hb hc hd
  have h2 := heq a' b' c' d' ha' hb' hc' hd'
  refine And.intro hav (And.intro h1 (And.intro (And.intro (by rw [h1]; omega) (by rw [h1]; omega)) ?_))
  intro h; rw [h1, h2] at h; omega

/-- Exact 16-bit WOTS+ nibble packing formula on raw `AVal` (`pack4_nib`) and `_typed`
    (`pack4_nib_typed`), `< 2^16` fixnum safety, and injectivity for all `0 <= a, b, c, d < 16`. -/
theorem pack4_nib_exact_injective_bridge [AValModel] (a b c d a' b' c' d' : Nat)
    (ha : a < 16) (hb : b < 16) (hc : c < 16) (hd : d < 16)
    (ha' : a' < 16) (hb' : b' < 16) (hc' : c' < 16) (hd' : d' < 16) :
    pack4_nib (AVal.int a) (AVal.int b) (AVal.int c) (AVal.int d) =
      AVal.int ((a + b * 16 + c * 256 + d * 4096 : Nat) : Int) /\
    pack4_nib_typed a b c d = ((a + b * 16 + c * 256 + d * 4096 : Nat) : Int) /\
    (0 <= pack4_nib_typed a b c d /\ pack4_nib_typed a b c d < 65536) /\
    (pack4_nib_typed a b c d = pack4_nib_typed a' b' c' d' -> a = a' /\ b = b' /\ c = c' /\ d = d') := by
  have heq (x y z w : Nat) (hx : x < 16) (hy : y < 16) (hz : z < 16) (hw : w < 16) :
      pack4_nib_typed x y z w = ((x + y * 16 + z * 256 + w * 4096 : Nat) : Int) := by
    have hsy : aFxShlInt (y : Int) 4 = ((y * 16 : Nat) : Int) := by
      simpa [pow2_4] using aFxShlInt_nat y 4 (by omega) (by decide) (by rw [pow2_4]; omega)
    have hsz : aFxShlInt (z : Int) 8 = ((z * 256 : Nat) : Int) := by
      simpa [pow2_8] using aFxShlInt_nat z 8 (by omega) (by decide) (by rw [pow2_8]; omega)
    have hsw : aFxShlInt (w : Int) 12 = ((w * 4096 : Nat) : Int) := by
      simpa [pow2_12] using aFxShlInt_nat w 12 (by omega) (by decide) (by rw [pow2_12]; omega)
    have hor_zw : (z * 256) ||| (w * 4096) = w * 4096 + z * 256 := by
      rw [Nat.or_comm]; exact nat_mul_4096_or_add w (z * 256) (by omega)
    have hor_yzw : (y * 16) ||| (w * 4096 + z * 256) = (w * 16 + z) * 256 + y * 16 := by
      rw [Nat.or_comm, show w * 4096 + z * 256 = (w * 16 + z) * 256 by omega]
      exact nat_mul_256_or_add (w * 16 + z) (y * 16) (by omega)
    have hor_xyzw : x ||| ((w * 16 + z) * 256 + y * 16) = ((w * 16 + z) * 16 + y) * 16 + x := by
      rw [Nat.or_comm, show (w * 16 + z) * 256 + y * 16 = ((w * 16 + z) * 16 + y) * 16 by omega]
      exact nat_mul_16_or_add ((w * 16 + z) * 16 + y) x hx
    unfold pack4_nib_typed
    rw [hsy, hsz, hsw]
    rw [aFxOrInt_nat (z * 256) (w * 4096) (by omega) (by omega) (by rw [hor_zw]; omega), hor_zw]
    rw [aFxOrInt_nat (y * 16) (w * 4096 + z * 256) (by omega) (by omega) (by rw [hor_yzw]; omega), hor_yzw]
    rw [aFxOrInt_nat x ((w * 16 + z) * 256 + y * 16) (by omega) (by omega) (by rw [hor_xyzw]; omega), hor_xyzw]
    omega
  have hav : pack4_nib (AVal.int a) (AVal.int b) (AVal.int c) (AVal.int d) =
      AVal.int ((a + b * 16 + c * 256 + d * 4096 : Nat) : Int) := by
    have hsb : aFxShl (AVal.int b) (AVal.int 4) = AVal.int ((b * 16 : Nat) : Int) := by
      simpa [pow2_4] using aFxShl_int_nat b 4 (by omega) (by decide) (by rw [pow2_4]; omega)
    have hsc : aFxShl (AVal.int c) (AVal.int 8) = AVal.int ((c * 256 : Nat) : Int) := by
      simpa [pow2_8] using aFxShl_int_nat c 8 (by omega) (by decide) (by rw [pow2_8]; omega)
    have hsd : aFxShl (AVal.int d) (AVal.int 12) = AVal.int ((d * 4096 : Nat) : Int) := by
      simpa [pow2_12] using aFxShl_int_nat d 12 (by omega) (by decide) (by rw [pow2_12]; omega)
    have hor_cd : (c * 256) ||| (d * 4096) = d * 4096 + c * 256 := by
      rw [Nat.or_comm]; exact nat_mul_4096_or_add d (c * 256) (by omega)
    have hor_bcd : (b * 16) ||| (d * 4096 + c * 256) = (d * 16 + c) * 256 + b * 16 := by
      rw [Nat.or_comm, show d * 4096 + c * 256 = (d * 16 + c) * 256 by omega]
      exact nat_mul_256_or_add (d * 16 + c) (b * 16) (by omega)
    have hor_abcd : a ||| ((d * 16 + c) * 256 + b * 16) = ((d * 16 + c) * 16 + b) * 16 + a := by
      rw [Nat.or_comm, show (d * 16 + c) * 256 + b * 16 = ((d * 16 + c) * 16 + b) * 16 by omega]
      exact nat_mul_16_or_add ((d * 16 + c) * 16 + b) a ha
    have ho1 : aFxOr (AVal.int ((c * 256 : Nat) : Int)) (AVal.int ((d * 4096 : Nat) : Int)) =
        AVal.int ((d * 4096 + c * 256 : Nat) : Int) := by
      rw [aFxOr_int_nat _ _ (by omega) (by omega) (by rw [hor_cd]; omega), hor_cd]
    have ho2 : aFxOr (AVal.int ((b * 16 : Nat) : Int)) (AVal.int ((d * 4096 + c * 256 : Nat) : Int)) =
        AVal.int (((d * 16 + c) * 256 + b * 16 : Nat) : Int) := by
      rw [aFxOr_int_nat _ _ (by omega) (by omega) (by rw [hor_bcd]; omega), hor_bcd]
    have ho3 : aFxOr (AVal.int a) (AVal.int (((d * 16 + c) * 256 + b * 16 : Nat) : Int)) =
        AVal.int ((((d * 16 + c) * 16 + b) * 16 + a : Nat) : Int) := by
      rw [aFxOr_int_nat _ _ (by omega) (by omega) (by rw [hor_abcd]; omega), hor_abcd]
    unfold pack4_nib
    rw [aIn61_of_in61 a (And.intro (by omega) (by omega)), aIn61_of_in61 b (And.intro (by omega) (by omega)),
        aIn61_of_in61 c (And.intro (by omega) (by omega)), aIn61_of_in61 d (And.intro (by omega) (by omega))]
    simp only [aGuard, ite_true]
    rw [hsb, hsc, hsd, ho1, ho2, ho3]
    have hin : aIn61 (AVal.int ((((d * 16 + c) * 16 + b) * 16 + a : Nat) : Int)) = true :=
      aIn61_of_in61 _ (And.intro (by omega) (by omega))
    simp only [aRet61, hin, ite_true]
    exact congrArg AVal.int (by omega)
  have h1 := heq a b c d ha hb hc hd
  have h2 := heq a' b' c' d' ha' hb' hc' hd'
  refine And.intro hav (And.intro h1 (And.intro (And.intro (by rw [h1]; omega) (by rw [h1]; omega)) ?_))
  intro h; rw [h1, h2] at h; omega

/-- Exact 44-bit WOTS+ 4-lane schedule packing formula (`n:8 | max_s:4 | ss:16 | sts:16`)
    on raw `AVal` (`pack_chain4_sched`) and `_typed` (`pack_chain4_sched_typed`),
    `< 2^44 < 2^60` fixnum safety, and injectivity. -/
theorem pack_chain4_sched_exact_injective_bridge [AValModel] (n sts ss maxS n' sts' ss' maxS' : Nat)
    (hn : n < 256) (hm : maxS < 16) (hss : ss < 65536) (hsts : sts < 65536)
    (hn' : n' < 256) (hm' : maxS' < 16) (hss' : ss' < 65536) (hsts' : sts' < 65536) :
    pack_chain4_sched (AVal.int n) (AVal.int sts) (AVal.int ss) (AVal.int maxS) =
      AVal.int ((n + maxS * 256 + ss * 4096 + sts * 268435456 : Nat) : Int) /\
    pack_chain4_sched_typed n sts ss maxS =
      ((n + maxS * 256 + ss * 4096 + sts * 268435456 : Nat) : Int) /\
    (0 <= pack_chain4_sched_typed n sts ss maxS /\
      pack_chain4_sched_typed n sts ss maxS < 17592186044416) /\
    (pack_chain4_sched_typed n sts ss maxS = pack_chain4_sched_typed n' sts' ss' maxS' ->
      n = n' /\ sts = sts' /\ ss = ss' /\ maxS = maxS') := by
  have heq (x st s0 ms : Nat) (hx : x < 256) (hms : ms < 16) (hs0 : s0 < 65536) (hst : st < 65536) :
      pack_chain4_sched_typed x st s0 ms =
        ((x + ms * 256 + s0 * 4096 + st * 268435456 : Nat) : Int) := by
    have hsm : aFxShlInt (ms : Int) 8 = ((ms * 256 : Nat) : Int) := by
      simpa [pow2_8] using aFxShlInt_nat ms 8 (by omega) (by decide) (by rw [pow2_8]; omega)
    have hss0 : aFxShlInt (s0 : Int) 12 = ((s0 * 4096 : Nat) : Int) := by
      simpa [pow2_12] using aFxShlInt_nat s0 12 (by omega) (by decide) (by rw [pow2_12]; omega)
    have hst0 : aFxShlInt (st : Int) 28 = ((st * 268435456 : Nat) : Int) := by
      simpa [pow2_28] using aFxShlInt_nat st 28 (by omega) (by decide) (by rw [pow2_28]; omega)
    have hor_ss : (s0 * 4096) ||| (st * 268435456) = st * 268435456 + s0 * 4096 := by
      rw [Nat.or_comm]; exact nat_mul_268435456_or_add st (s0 * 4096) (by omega)
    have hor_mss : (ms * 256) ||| (st * 268435456 + s0 * 4096) =
        (st * 65536 + s0) * 4096 + ms * 256 := by
      rw [Nat.or_comm, show st * 268435456 + s0 * 4096 = (st * 65536 + s0) * 4096 by omega]
      exact nat_mul_4096_or_add (st * 65536 + s0) (ms * 256) (by omega)
    have hor_all : x ||| ((st * 65536 + s0) * 4096 + ms * 256) =
        ((st * 65536 + s0) * 16 + ms) * 256 + x := by
      rw [Nat.or_comm, show (st * 65536 + s0) * 4096 + ms * 256 = ((st * 65536 + s0) * 16 + ms) * 256 by omega]
      exact nat_mul_256_or_add ((st * 65536 + s0) * 16 + ms) x hx
    unfold pack_chain4_sched_typed
    rw [hsm, hss0, hst0]
    rw [aFxOrInt_nat (s0 * 4096) (st * 268435456) (by omega) (by omega) (by rw [hor_ss]; omega), hor_ss]
    rw [aFxOrInt_nat (ms * 256) (st * 268435456 + s0 * 4096) (by omega) (by omega) (by rw [hor_mss]; omega), hor_mss]
    rw [aFxOrInt_nat x ((st * 65536 + s0) * 4096 + ms * 256) (by omega) (by omega) (by rw [hor_all]; omega), hor_all]
    omega
  have hav : pack_chain4_sched (AVal.int n) (AVal.int sts) (AVal.int ss) (AVal.int maxS) =
      AVal.int ((n + maxS * 256 + ss * 4096 + sts * 268435456 : Nat) : Int) := by
    have hsm : aFxShl (AVal.int maxS) (AVal.int 8) = AVal.int ((maxS * 256 : Nat) : Int) := by
      simpa [pow2_8] using aFxShl_int_nat maxS 8 (by omega) (by decide) (by rw [pow2_8]; omega)
    have hss0 : aFxShl (AVal.int ss) (AVal.int 12) = AVal.int ((ss * 4096 : Nat) : Int) := by
      simpa [pow2_12] using aFxShl_int_nat ss 12 (by omega) (by decide) (by rw [pow2_12]; omega)
    have hst0 : aFxShl (AVal.int sts) (AVal.int 28) = AVal.int ((sts * 268435456 : Nat) : Int) := by
      simpa [pow2_28] using aFxShl_int_nat sts 28 (by omega) (by decide) (by rw [pow2_28]; omega)
    have hor_ss : (ss * 4096) ||| (sts * 268435456) = sts * 268435456 + ss * 4096 := by
      rw [Nat.or_comm]; exact nat_mul_268435456_or_add sts (ss * 4096) (by omega)
    have hor_mss : (maxS * 256) ||| (sts * 268435456 + ss * 4096) =
        (sts * 65536 + ss) * 4096 + maxS * 256 := by
      rw [Nat.or_comm, show sts * 268435456 + ss * 4096 = (sts * 65536 + ss) * 4096 by omega]
      exact nat_mul_4096_or_add (sts * 65536 + ss) (maxS * 256) (by omega)
    have hor_all : n ||| ((sts * 65536 + ss) * 4096 + maxS * 256) =
        ((sts * 65536 + ss) * 16 + maxS) * 256 + n := by
      rw [Nat.or_comm, show (sts * 65536 + ss) * 4096 + maxS * 256 = ((sts * 65536 + ss) * 16 + maxS) * 256 by omega]
      exact nat_mul_256_or_add ((sts * 65536 + ss) * 16 + maxS) n hn
    have ho1 : aFxOr (AVal.int ((ss * 4096 : Nat) : Int)) (AVal.int ((sts * 268435456 : Nat) : Int)) =
        AVal.int ((sts * 268435456 + ss * 4096 : Nat) : Int) := by
      rw [aFxOr_int_nat _ _ (by omega) (by omega) (by rw [hor_ss]; omega), hor_ss]
    have ho2 : aFxOr (AVal.int ((maxS * 256 : Nat) : Int)) (AVal.int ((sts * 268435456 + ss * 4096 : Nat) : Int)) =
        AVal.int (((sts * 65536 + ss) * 4096 + maxS * 256 : Nat) : Int) := by
      rw [aFxOr_int_nat _ _ (by omega) (by omega) (by rw [hor_mss]; omega), hor_mss]
    have ho3 : aFxOr (AVal.int n) (AVal.int (((sts * 65536 + ss) * 4096 + maxS * 256 : Nat) : Int)) =
        AVal.int ((((sts * 65536 + ss) * 16 + maxS) * 256 + n : Nat) : Int) := by
      rw [aFxOr_int_nat _ _ (by omega) (by omega) (by rw [hor_all]; omega), hor_all]
    unfold pack_chain4_sched
    rw [aIn61_of_in61 n (And.intro (by omega) (by omega)), aIn61_of_in61 sts (And.intro (by omega) (by omega)),
        aIn61_of_in61 ss (And.intro (by omega) (by omega)), aIn61_of_in61 maxS (And.intro (by omega) (by omega))]
    simp only [aGuard, ite_true]
    rw [hsm, hss0, hst0, ho1, ho2, ho3]
    have hin : aIn61 (AVal.int ((((sts * 65536 + ss) * 16 + maxS) * 256 + n : Nat) : Int)) = true :=
      aIn61_of_in61 _ (And.intro (by omega) (by omega))
    simp only [aRet61, hin, ite_true]
    exact congrArg AVal.int (by omega)
  have h1 := heq n sts ss maxS hn hm hss hsts
  have h2 := heq n' sts' ss' maxS' hn' hm' hss' hsts'
  refine And.intro hav (And.intro h1 (And.intro (And.intro (by rw [h1]; omega) (by rw [h1]; omega)) ?_))
  intro h; rw [h1, h2] at h; omega

end SlhDsaExtractedProof
