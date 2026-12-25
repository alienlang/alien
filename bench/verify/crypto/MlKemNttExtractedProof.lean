-- @alien-proof: extracted
/-
  MlKemNttExtractedProof: [Extracted Source Bridge] for the scalar reductions and the division-free
  `Compress_d` / `Decompress_d` of `lib/crypto_mlkem_ntt.aln` (FIPS 203 ML-KEM, `q = 3329`).

  `MlKemNttExtracted` is NOT hand-written: `alien --expand-macros` followed by `alien-lean --roots
  mlkem-q,montgomery-reduce,barrett-reduce,fqmul,compress-d,decompress-d` produces it byte for byte, and both
  `run_verify.aln --verify-acr-file` and `check-crypto-extraction.aln --check` regenerate it and reject any drift.
  The `mont-red` and `barrett-red` macros are expanded into the extracted bodies, so the same arithmetic is the
  one inlined by every NTT, inverse NTT and base-multiplication loop of the module. The theorems hold for EVERY
  `AValModel` interpretation:

  1. Fixnum layer. The extracted 61-bit operations (`aFxAddInt`, `aFxSubInt`, `aFxMulInt`, `aFxAndInt`,
     `aFxXorInt`, `aFxShrInt`, `aFxShlInt`) equal the hand model of `MlKemProofs` (`fxAdd`, ..., `fxShl`).
  2. Bridges. The extracted `_typed` bodies equal `fxMontRed`, `fxFqmul`, `fxBarrettRed`, `fxCompressD` and
     `fxDecompressD` for every integer input, and the guarded `AVal` definitions return `.int` of the `_typed`
     result on every fixnum argument (no guard, trap or wrap is dropped).
  3. Source-to-spec. Montgomery reduction is exact (`r * 2^16 = a mod q`, `r in (-q, q)` for `|a| < q 2^15`),
     Barrett reduction is exact with centered range `[-1664, 1664]` for `|a| < 2^15`, the multiply-shift
     `compress-d` / `decompress-d` equal FIPS 203 `Compress_d` / `Decompress_d` for `1 <= d <= 11`, and their round
     trip is within circular distance `round(q / 2^(d+1))` for `d in {1, 4, 5, 10, 11}`.
  4. Butterflies and base multiplication. The Cooley-Tukey and Gentleman-Sande butterflies and the
     `bm-pairs-k1` / `bm-acc-term` coefficient formulas, written over the extracted `fqmul`, `barrett-reduce` and
     `montgomery-reduce`, satisfy their algebraic specifications modulo `q`.

  5. Layered round trip. A coefficient model follows the portable `i64-vec-ntt` schedule for modes 2 and 3,
     using the production twiddle table represented in `MlKemProofs` and composing the extracted primitives.
     The proof covers the bounded integer arithmetic for all 256 lanes. The builtin implementation, including
     vector mutation, offset and count handling, SIMD paths, and machine-code timing, is outside its scope.
-/

import MlKemNttExtracted
import MlKemProofs

namespace MlKemNttExtractedProof

open AlienPrelude
open MlKemNttExtracted
open MlKemProofs (Q fxWrap fxAdd fxSub fxMul fxShr fxShl fxAnd fxXor toU fromU fxMontRed montRed fxFqmul
  fxBarrettRed barrettRed fxCompressD fxDecompressD compressD decompressD distQ roundQDivPow
  fxMontRed_eq fxMontRed_spec fxFqmul_spec fxBarrettRed_spec montRed_cong barrettRed_cong
  fxCompressD_eq_fips fxDecompressD_eq_fips compress_decompress_circular_dist basemulZeta basemulZeta_spec
  ctButterfly gsButterfly ct_gs_butterfly_cancel bitRev7 powMod Q_NAT)

set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
variable [AValModel]

/-- The exported accessor is independent of the literals in the arithmetic roots. Pin both views to FIPS 203. -/
private theorem mlkem_q_eq : MlKemNttExtracted.crypto_mlkem_ntt_mlkem_q = AVal.int 3329 /\
    crypto_mlkem_ntt_mlkem_q_typed = 3329 /\ crypto_mlkem_ntt_mlkem_q_typed = Q := by
  exact And.intro rfl (And.intro rfl rfl)

/-! ## Fixnum layer: the extracted 61-bit operations equal the hand model of `MlKemProofs` -/

theorem wrap_eq (n : Int) : aFxWrap n = fxWrap n := by
  show (if n % 2305843009213693952 ≥ 1152921504606846976 then n % 2305843009213693952 - 2305843009213693952
    else n % 2305843009213693952) = (n + 2 ^ 60) % 2 ^ 61 - 2 ^ 60
  split <;> omega

theorem fix_iff (x : Int) : aIsFix x = true ↔ -(2 ^ 60 : Int) ≤ x ∧ x < 2 ^ 60 := by
  simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega

theorem in61_iff (x : Int) : aIn61 (AVal.int x) = true ↔ -(2 ^ 60 : Int) ≤ x ∧ x < 2 ^ 60 := by
  simp only [aIn61, decide_eq_true_eq]; omega

theorem fxWrap_range (x : Int) : -(2 ^ 60 : Int) ≤ fxWrap x ∧ fxWrap x < 2 ^ 60 := by
  unfold fxWrap; omega

theorem fxWrap_congr (x y : Int) (h : x % 2 ^ 61 = y % 2 ^ 61) : fxWrap x = fxWrap y := by
  unfold fxWrap; omega

theorem fxSub_range (a b : Int) : -(2 ^ 60 : Int) ≤ fxSub a b ∧ fxSub a b < 2 ^ 60 := fxWrap_range _
theorem fxAdd_range (a b : Int) : -(2 ^ 60 : Int) ≤ fxAdd a b ∧ fxAdd a b < 2 ^ 60 := fxWrap_range _
theorem fxMul_range (a b : Int) : -(2 ^ 60 : Int) ≤ fxMul a b ∧ fxMul a b < 2 ^ 60 := fxWrap_range _

theorem wrap_fix (x : Int) (h : -(2 ^ 60 : Int) ≤ x ∧ x < 2 ^ 60) : aFxWrap x = x := by
  rw [wrap_eq]; unfold fxWrap; omega

theorem addInt_eq (a b : Int) : aFxAddInt a b = fxAdd a b := by
  simp only [aFxAddInt, wrap_eq, fxAdd]; unfold fxWrap; omega

theorem subInt_eq (a b : Int) : aFxSubInt a b = fxSub a b := by
  simp only [aFxSubInt, wrap_eq, fxSub]; unfold fxWrap; omega

theorem mulInt_eq (a b : Int) : aFxMulInt a b = fxMul a b := by
  simp only [aFxMulInt, wrap_eq, fxMul]
  have ha : fxWrap a % 2 ^ 61 = a % 2 ^ 61 := by unfold fxWrap; omega
  have hb : fxWrap b % 2 ^ 61 = b % 2 ^ 61 := by unfold fxWrap; omega
  have h : (fxWrap a * fxWrap b) % 2 ^ 61 = (a * b) % 2 ^ 61 := by
    rw [Int.mul_emod, ha, hb, ← Int.mul_emod]
  exact fxWrap_congr _ _ h

theorem andInt_eq (a b : Int) : aFxAndInt a b = fxAnd a b := by
  simp only [aFxAndInt, wrap_eq, fxAnd, fromU, toU, aFxModVal]; rfl

theorem xorInt_eq (a b : Int) : aFxXorInt a b = fxXor a b := by
  simp only [aFxXorInt, wrap_eq, fxXor, fromU, toU, aFxModVal]; rfl

private theorem pow_quot_range (a : Int) (k : Nat) (ha : -(2 ^ 60 : Int) ≤ a ∧ a < 2 ^ 60) :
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

/-- An arithmetic shift of a fixnum by a public amount `0 <= n < 64` is the floor quotient, never wrapping. -/
theorem shrInt_eq (a n : Int) (ha : -(2 ^ 60 : Int) ≤ a ∧ a < 2 ^ 60) (hn : 0 ≤ n ∧ n < 64) :
    aFxShrInt a n = fxShr a n.toNat := by
  change aFxWrap (Int.fdiv (aFxWrap a) (2 ^ (aFxWrap n % 64).toNat)) = a / 2 ^ n.toNat
  rw [wrap_fix n (by omega), Int.emod_eq_of_lt hn.1 hn.2, wrap_fix a ha,
    Int.fdiv_eq_ediv_of_nonneg _ (Int.le_of_lt (Int.pow_pos (by decide))),
    wrap_fix _ (pow_quot_range a _ ha)]

/-- A left shift by `0 <= n < 64` is the wrapped product with `2^n` for every operand. -/
theorem shlInt_eq (x n : Int) (hn : 0 ≤ n ∧ n < 64) : aFxShlInt x n = fxShl x n.toNat := by
  change aFxWrap (Int.ofNat ((x % 2305843009213693952).toNat <<< (aFxWrap n % 64).toNat)) = _
  rw [wrap_fix n (by omega), Int.emod_eq_of_lt hn.1 hn.2, Nat.shiftLeft_eq]
  have h0 : 0 ≤ x % 2305843009213693952 := Int.emod_nonneg _ (by decide)
  rw [Int.ofNat_eq_natCast, Int.natCast_mul, Int.toNat_of_nonneg h0, Int.natCast_pow, wrap_eq]
  unfold fxShl
  have hc : (x % 2305843009213693952 * (2 : Nat) ^ n.toNat) % 2 ^ 61 = (x * 2 ^ n.toNat) % 2 ^ 61 := by
    rw [Int.mul_emod, show (2305843009213693952 : Int) = 2 ^ 61 from rfl, Int.emod_emod, ← Int.mul_emod]
    rfl
  exact fxWrap_congr _ _ hc

/-! ## Line-for-line bridges: extracted `_typed` definitions equal the hand fixnum models -/

theorem montgomery_reduce_eq (a : Int) : crypto_mlkem_ntt_montgomery_reduce_typed a = fxMontRed a := by
  simp only [crypto_mlkem_ntt_montgomery_reduce_typed, subInt_eq, xorInt_eq, andInt_eq, mulInt_eq]
  rw [shrInt_eq _ _ (fxSub_range _ _) (by decide)]
  rfl

theorem fqmul_eq (a b : Int) : crypto_mlkem_ntt_fqmul_typed a b = fxFqmul a b := by
  simp only [crypto_mlkem_ntt_fqmul_typed, subInt_eq, xorInt_eq, andInt_eq, mulInt_eq]
  rw [shrInt_eq _ _ (fxSub_range _ _) (by decide)]
  rfl

theorem barrett_reduce_eq (a : Int) : crypto_mlkem_ntt_barrett_reduce_typed a = fxBarrettRed a := by
  simp only [crypto_mlkem_ntt_barrett_reduce_typed, subInt_eq, addInt_eq, mulInt_eq]
  rw [shrInt_eq _ _ (fxAdd_range _ _) (by decide), mlkem_q_eq.2.1.symm, mlkem_q_eq.2.2]
  rfl

theorem compress_d_eq (x : Int) (d : Nat) (hd : d < 64) :
    crypto_mlkem_ntt_compress_d_typed x d = fxCompressD x d := by
  simp only [crypto_mlkem_ntt_compress_d_typed, subInt_eq, addInt_eq, mulInt_eq, andInt_eq]
  rw [shlInt_eq _ _ (by omega), shlInt_eq _ _ (by omega), Int.toNat_natCast,
    shrInt_eq _ _ (fxMul_range _ _) (by decide)]
  -- Compare the rounding term structurally, without reducing the entire symbolic bitwise operation.
  simp only [fxCompressD, MlKemProofs.COMPRESS_M, Int.reduceNatCast', show (40 : Int).toNat = 40 by rfl]

theorem decompress_d_eq (y : Int) (d : Nat) (hd1 : 1 ≤ d) (hd : d < 64) :
    crypto_mlkem_ntt_decompress_d_typed y d = fxDecompressD y d := by
  simp only [crypto_mlkem_ntt_decompress_d_typed, subInt_eq, addInt_eq, mulInt_eq]
  have hs : fxSub (d : Int) 1 = ((d - 1 : Nat) : Int) := by
    rw [MlKemProofs.fxSub_eq _ _ (by omega) (by omega)]; omega
  rw [hs, shlInt_eq _ _ (by omega), Int.toNat_natCast, shrInt_eq _ _ (fxAdd_range _ _) (by omega),
    Int.toNat_natCast]
  rfl

/-! ## Source-to-spec: range and congruence of the extracted reductions modulo `q = 3329` -/

/-- Extracted `montgomery-reduce`: output in `(-q, q)` and `r * 2^16 = a (mod q)` for `|a| < q * 2^15`. -/
theorem extracted_montgomery_reduce (a : Int) (hlo : -(Q * 32768) < a) (hhi : a < Q * 32768) :
    -Q < crypto_mlkem_ntt_montgomery_reduce_typed a ∧ crypto_mlkem_ntt_montgomery_reduce_typed a < Q ∧
    (crypto_mlkem_ntt_montgomery_reduce_typed a * 65536) % Q = a % Q := by
  rw [montgomery_reduce_eq]; exact fxMontRed_spec a hlo hhi

/-- Extracted `montgomery-reduce` is the exact (non-wrapping) Montgomery quotient on its input range. -/
theorem extracted_montgomery_exact (a : Int) (hlo : -(Q * 32768) < a) (hhi : a < Q * 32768) :
    crypto_mlkem_ntt_montgomery_reduce_typed a = montRed a := by
  rw [montgomery_reduce_eq, fxMontRed_eq a hlo hhi]

/-- Extracted `fqmul`: the Montgomery product `a * b * 2^-16 mod q`, in `(-q, q)`. -/
theorem extracted_fqmul (a b : Int) (hlo : -(Q * 32768) < a * b) (hhi : a * b < Q * 32768) :
    -Q < crypto_mlkem_ntt_fqmul_typed a b ∧ crypto_mlkem_ntt_fqmul_typed a b < Q ∧
    (crypto_mlkem_ntt_fqmul_typed a b * 65536) % Q = (a * b) % Q := by
  rw [fqmul_eq]; exact fxFqmul_spec a b hlo hhi

/-- Extracted `fqmul` equals `montRed (a * b)` with no fixnum wrap. -/
theorem extracted_fqmul_exact (a b : Int) (hlo : -(Q * 32768) < a * b) (hhi : a * b < Q * 32768) :
    crypto_mlkem_ntt_fqmul_typed a b = montRed (a * b) := by
  rw [fqmul_eq]
  unfold fxFqmul
  rw [MlKemProofs.fxMul_eq a b (by unfold Q at hlo; omega) (by unfold Q at hhi; omega),
    fxMontRed_eq _ hlo hhi]

/-- Extracted `barrett-reduce`: centered output in `[-1664, 1664]`, congruent mod `q`, for `|a| < 2^15`. -/
theorem extracted_barrett_reduce (a : Int) (hlo : -32768 < a) (hhi : a < 32768) :
    -1664 ≤ crypto_mlkem_ntt_barrett_reduce_typed a ∧ crypto_mlkem_ntt_barrett_reduce_typed a ≤ 1664 ∧
    crypto_mlkem_ntt_barrett_reduce_typed a % Q = a % Q := by
  rw [barrett_reduce_eq]; exact fxBarrettRed_spec a hlo hhi

theorem extracted_barrett_exact (a : Int) (hlo : -32768 < a) (hhi : a < 32768) :
    crypto_mlkem_ntt_barrett_reduce_typed a = barrettRed a := by
  rw [barrett_reduce_eq, MlKemProofs.fxBarrettRed_eq a hlo hhi]

/-! ## Division-free `Compress_d` / `Decompress_d` (anti-KyberSlash) -/

/-- Extracted multiply-shift `compress-d` equals FIPS 203 `Compress_d` for `x < q`, `1 <= d <= 11`. -/
theorem extracted_compress_fips (x d : Nat) (hx : x < 3329) (hd1 : 1 ≤ d) (hd2 : d ≤ 11) :
    crypto_mlkem_ntt_compress_d_typed x d = (compressD x d : Int) := by
  rw [compress_d_eq _ _ (by omega), fxCompressD_eq_fips x d hx hd1 hd2]

/-- Extracted `decompress-d` equals FIPS 203 `Decompress_d` and is canonical, for `y < 2^d`, `1 <= d <= 11`. -/
theorem extracted_decompress_fips (y d : Nat) (hy : y < 2 ^ d) (hd1 : 1 ≤ d) (hd2 : d ≤ 11) :
    crypto_mlkem_ntt_decompress_d_typed y d = (decompressD y d : Int) ∧ decompressD y d < 3329 := by
  rw [decompress_d_eq _ _ hd1 (by omega)]; exact fxDecompressD_eq_fips y d hy hd1 hd2

/-- Round trip of the extracted functions: `Decompress_d (Compress_d x)` is within circular distance
    `round(q / 2^(d+1))` of `x` for every canonical `x` and every ML-KEM `d in {1, 4, 5, 10, 11}`. -/
theorem extracted_compress_roundtrip (x d : Nat) (hx : x < 3329)
    (hd : d = 1 ∨ d = 4 ∨ d = 5 ∨ d = 10 ∨ d = 11) :
    crypto_mlkem_ntt_decompress_d_typed (crypto_mlkem_ntt_compress_d_typed x d) d =
      (decompressD (compressD x d) d : Int) ∧
    distQ (decompressD (compressD x d) d) x ≤ roundQDivPow d := by
  have hd1 : 1 ≤ d := by omega
  have hd2 : d ≤ 11 := by omega
  rw [extracted_compress_fips x d hx hd1 hd2]
  refine ⟨(extracted_decompress_fips _ d (Nat.mod_lt _ (Nat.two_pow_pos d)) hd1 hd2).1, ?_⟩
  exact compress_decompress_circular_dist x d hx hd

/-! ## Butterflies and base multiplication over the extracted reductions -/

/-- The forward Cooley-Tukey butterfly of `ntt-at` (`t = fqmul z b`, `(a + t, a - t)`) built from the
    extracted `fqmul` is the hand model `ctButterfly`, and satisfies `t * 2^16 = z * b (mod q)`. -/
theorem extracted_ct_butterfly (a b z : Int) (hlo : -(Q * 32768) < z * b) (hhi : z * b < Q * 32768) :
    (a + crypto_mlkem_ntt_fqmul_typed z b, a - crypto_mlkem_ntt_fqmul_typed z b) = ctButterfly a b z ∧
    -Q < crypto_mlkem_ntt_fqmul_typed z b ∧ crypto_mlkem_ntt_fqmul_typed z b < Q ∧
    ((a + crypto_mlkem_ntt_fqmul_typed z b) * 65536) % Q = (a * 65536 + z * b) % Q ∧
    ((a - crypto_mlkem_ntt_fqmul_typed z b) * 65536) % Q = (a * 65536 - z * b) % Q := by
  have he := extracted_fqmul_exact z b hlo hhi
  have hs := extracted_fqmul z b hlo hhi
  rw [he] at hs ⊢
  refine ⟨rfl, hs.1, hs.2.1, ?_, ?_⟩
  · rw [Int.add_mul, Int.add_emod, hs.2.2, ← Int.add_emod]
  · rw [Int.sub_mul, Int.sub_emod, hs.2.2, ← Int.sub_emod]

/-- The inverse Gentleman-Sande butterfly of `invntt-at` built from the extracted `barrett-reduce` and
    `fqmul` equals the hand model `gsButterfly` on its operand ranges. -/
theorem extracted_gs_butterfly (u v z : Int) (hs1 : -32768 < u + v) (hs2 : u + v < 32768)
    (hlo : -(Q * 32768) < z * (v - u)) (hhi : z * (v - u) < Q * 32768) :
    (crypto_mlkem_ntt_barrett_reduce_typed (u + v), crypto_mlkem_ntt_fqmul_typed z (v - u)) =
      gsButterfly u v z := by
  rw [extracted_barrett_exact _ hs1 hs2, extracted_fqmul_exact _ _ hlo hhi]
  rfl

/-- Forward then inverse butterfly over the extracted functions returns `(2a, 2b) mod q` whenever the
    twiddles satisfy `z_fwd * z_inv = -2^32 (mod q)`. -/
theorem extracted_butterfly_cancel (a b zf zi : Int)
    (hpair : (zf * zi) % Q = (-(65536 * 65536)) % Q)
    (h1 : -(Q * 32768) < zf * b) (h2 : zf * b < Q * 32768)
    (h3 : -32768 < 2 * a) (h4 : 2 * a < 32768)
    (h5 : -(Q * 32768) < zi * (-(2 * crypto_mlkem_ntt_fqmul_typed zf b)))
    (h6 : zi * (-(2 * crypto_mlkem_ntt_fqmul_typed zf b)) < Q * 32768) :
    crypto_mlkem_ntt_barrett_reduce_typed ((a + crypto_mlkem_ntt_fqmul_typed zf b) +
        (a - crypto_mlkem_ntt_fqmul_typed zf b)) % Q = (2 * a) % Q ∧
    crypto_mlkem_ntt_fqmul_typed zi ((a - crypto_mlkem_ntt_fqmul_typed zf b) -
        (a + crypto_mlkem_ntt_fqmul_typed zf b)) % Q = (2 * b) % Q := by
  have hsum : (a + crypto_mlkem_ntt_fqmul_typed zf b) + (a - crypto_mlkem_ntt_fqmul_typed zf b) = 2 * a := by
    omega
  have hdif : (a - crypto_mlkem_ntt_fqmul_typed zf b) - (a + crypto_mlkem_ntt_fqmul_typed zf b) =
      -(2 * crypto_mlkem_ntt_fqmul_typed zf b) := by omega
  have hc := ct_gs_butterfly_cancel a b zf zi hpair
  dsimp only [ctButterfly, gsButterfly] at hc
  rw [← extracted_fqmul_exact zf b h1 h2] at hc
  rw [hsum, hdif, extracted_barrett_exact _ h3 h4, extracted_fqmul_exact _ _ h5 h6]
  rw [hsum, hdif] at hc
  exact hc

/-- A Montgomery-domain output coefficient `r` in `(-q, q)` with `r * 2^16 = expected (mod q)`. -/
def BasemulOut (r expected : Int) : Prop := -Q < r ∧ r < Q ∧ (r * 65536) % Q = expected % Q

/-- One `bm-pairs-k1` / `bm-acc-term` coefficient pair computed with the extracted Montgomery reduction:
    `r0 = mont(a0*b0 + mont(a1*b1)*z)`, `r1 = mont(a0*b1 + a1*b0)` multiply in `Z_q[X]/(X^2 - gamma)`
    scaled by `2^-16`, when `z = gamma * 2^16 (mod q)`. -/
theorem extracted_basemul_pair (a0 a1 b0 b1 gamma z : Int) (hz : z % Q = (gamma * 65536) % Q)
    (h1 : -(Q * 32768) < a1 * b1) (h2 : a1 * b1 < Q * 32768)
    (h3 : -(Q * 32768) < a0 * b0 + crypto_mlkem_ntt_montgomery_reduce_typed (a1 * b1) * z)
    (h4 : a0 * b0 + crypto_mlkem_ntt_montgomery_reduce_typed (a1 * b1) * z < Q * 32768)
    (h5 : -(Q * 32768) < a0 * b1 + a1 * b0) (h6 : a0 * b1 + a1 * b0 < Q * 32768) :
    BasemulOut (crypto_mlkem_ntt_montgomery_reduce_typed
        (a0 * b0 + crypto_mlkem_ntt_montgomery_reduce_typed (a1 * b1) * z)) (a0 * b0 + a1 * b1 * gamma) ∧
    BasemulOut (crypto_mlkem_ntt_montgomery_reduce_typed (a0 * b1 + a1 * b0)) (a0 * b1 + a1 * b0) := by
  have hm := extracted_montgomery_reduce (a1 * b1) h1 h2
  have h0 := extracted_montgomery_reduce _ h3 h4
  have hr1 := extracted_montgomery_reduce _ h5 h6
  unfold BasemulOut
  refine ⟨⟨h0.1, h0.2.1, ?_⟩, hr1⟩
  rw [h0.2.2]
  have hmz : (crypto_mlkem_ntt_montgomery_reduce_typed (a1 * b1) * z) % Q = (a1 * b1 * gamma) % Q := by
    rw [Int.mul_emod, hz, ← Int.mul_emod, Int.mul_comm gamma, ← Int.mul_assoc, Int.mul_emod, hm.2.2,
      ← Int.mul_emod]
  rw [Int.add_emod, hmz, ← Int.add_emod]

/-- The base multiplication at pair index `p < 128` with the shipped signed twiddle `basemulZeta p`
    computes the product modulo `X^2 - 17^(2 BitRev7(p) + 1)`. -/
theorem extracted_basemul_at (p : Nat) (hp : p < 128) (a0 a1 b0 b1 : Int)
    (h1 : -(Q * 32768) < a1 * b1) (h2 : a1 * b1 < Q * 32768)
    (h3 : -(Q * 32768) < a0 * b0 + crypto_mlkem_ntt_montgomery_reduce_typed (a1 * b1) * basemulZeta p)
    (h4 : a0 * b0 + crypto_mlkem_ntt_montgomery_reduce_typed (a1 * b1) * basemulZeta p < Q * 32768)
    (h5 : -(Q * 32768) < a0 * b1 + a1 * b0) (h6 : a0 * b1 + a1 * b0 < Q * 32768) :
    BasemulOut (crypto_mlkem_ntt_montgomery_reduce_typed
        (a0 * b0 + crypto_mlkem_ntt_montgomery_reduce_typed (a1 * b1) * basemulZeta p))
        (a0 * b0 + a1 * b1 * (powMod 17 (2 * bitRev7 p + 1) Q_NAT : Int)) ∧
    BasemulOut (crypto_mlkem_ntt_montgomery_reduce_typed (a0 * b1 + a1 * b0)) (a0 * b1 + a1 * b0) :=
  extracted_basemul_pair a0 a1 b0 b1 _ _ (basemulZeta_spec p hp).1 h1 h2 h3 h4 h5 h6

/-! ## AOT-faithful `AVal` definitions agree with the `_typed` companions on fixnum arguments -/

theorem fix_wrap (x : Int) : aIsFix (aFxWrap x) = true := by
  rw [fix_iff, wrap_eq]; exact fxWrap_range x

theorem fix_of_in61 (x : Int) (h : aIn61 (AVal.int x) = true) : aIsFix x = true := by
  rw [fix_iff]; rw [in61_iff] at h; exact h

theorem in61_of_fix (x : Int) (h : aIsFix x = true) : aIn61 (AVal.int x) = true := by
  rw [in61_iff]; rw [fix_iff] at h; exact h

theorem fix_addInt (a b : Int) : aIsFix (aFxAddInt a b) = true := fix_wrap _
theorem fix_subInt (a b : Int) : aIsFix (aFxSubInt a b) = true := fix_wrap _
theorem fix_mulInt (a b : Int) : aIsFix (aFxMulInt a b) = true := fix_wrap _
theorem fix_andInt (a b : Int) : aIsFix (aFxAndInt a b) = true := fix_wrap _
theorem fix_xorInt (a b : Int) : aIsFix (aFxXorInt a b) = true := fix_wrap _
theorem fix_shrInt (a b : Int) : aIsFix (aFxShrInt a b) = true := fix_wrap _
theorem fix_shlInt (a b : Int) : aIsFix (aFxShlInt a b) = true := fix_wrap _

theorem lit_fix (n : Int) (h : -(2 ^ 60 : Int) ≤ n ∧ n < 2 ^ 60) : aIsFix n = true := (fix_iff n).2 h

theorem aval_montgomery_reduce (a : Int) (ha : aIn61 (AVal.int a) = true) :
    crypto_mlkem_ntt_montgomery_reduce (AVal.int a) =
      AVal.int (crypto_mlkem_ntt_montgomery_reduce_typed a) := by
  simp only [crypto_mlkem_ntt_montgomery_reduce, crypto_mlkem_ntt_montgomery_reduce_typed, aGuard, aRet61,
    ha, fix_of_in61 a ha, aFxMul, aFxSub, aFxXor, aFxAnd, aFxShr, fix_subInt, fix_mulInt, fix_andInt, fix_xorInt,
    in61_of_fix _ (fix_shrInt _ _), Bool.and_self, Bool.true_and, ite_true, lit_fix 62209 (by decide),
    lit_fix 65535 (by decide), lit_fix 32768 (by decide), lit_fix 3329 (by decide), lit_fix 16 (by decide)]

theorem aval_fqmul (a b : Int) (ha : aIn61 (AVal.int a) = true) (hb : aIn61 (AVal.int b) = true) :
    crypto_mlkem_ntt_fqmul (AVal.int a) (AVal.int b) = AVal.int (crypto_mlkem_ntt_fqmul_typed a b) := by
  simp only [crypto_mlkem_ntt_fqmul, crypto_mlkem_ntt_fqmul_typed, aGuard, aRet61, ha, hb,
    fix_of_in61 a ha, fix_of_in61 b hb, aFxMul, aFxSub, aFxXor, aFxAnd, aFxShr, fix_subInt, fix_mulInt,
    fix_andInt, fix_xorInt, in61_of_fix _ (fix_shrInt _ _), Bool.and_self, Bool.true_and, ite_true,
    lit_fix 62209 (by decide), lit_fix 65535 (by decide), lit_fix 32768 (by decide), lit_fix 3329 (by decide),
    lit_fix 16 (by decide)]

theorem aval_barrett_reduce (a : Int) (ha : aIn61 (AVal.int a) = true) :
    crypto_mlkem_ntt_barrett_reduce (AVal.int a) = AVal.int (crypto_mlkem_ntt_barrett_reduce_typed a) := by
  simp only [crypto_mlkem_ntt_barrett_reduce, crypto_mlkem_ntt_barrett_reduce_typed, aGuard, aRet61, ha,
    fix_of_in61 a ha, aFxMul, aFxSub, aFxAdd, aFxShr, fix_addInt, fix_mulInt, fix_shrInt,
    in61_of_fix _ (fix_subInt _ _), Bool.and_self, Bool.true_and, Bool.and_true, ite_true,
    lit_fix 20159 (by decide), lit_fix 33554432 (by decide), lit_fix 26 (by decide), lit_fix 3329 (by decide)]

theorem aval_compress_d (x d : Int) (hx : aIn61 (AVal.int x) = true) (hd : aIn61 (AVal.int d) = true) :
    crypto_mlkem_ntt_compress_d (AVal.int x) (AVal.int d) =
      AVal.int (crypto_mlkem_ntt_compress_d_typed x d) := by
  simp only [crypto_mlkem_ntt_compress_d, crypto_mlkem_ntt_compress_d_typed, aGuard, aRet61, hx, hd,
    fix_of_in61 x hx, fix_of_in61 d hd, aFxMul, aFxSub, aFxAdd, aFxShr, aFxShl, aFxAnd, fix_addInt, fix_mulInt,
    fix_shrInt, fix_shlInt, fix_subInt, in61_of_fix _ (fix_andInt _ _), Bool.and_self, Bool.true_and,
    Bool.and_true, ite_true, lit_fix 1664 (by decide), lit_fix 330282857 (by decide), lit_fix 40 (by decide),
    lit_fix 1 (by decide)]

theorem aval_decompress_d (y d : Int) (hy : aIn61 (AVal.int y) = true) (hd : aIn61 (AVal.int d) = true) :
    crypto_mlkem_ntt_decompress_d (AVal.int y) (AVal.int d) =
      AVal.int (crypto_mlkem_ntt_decompress_d_typed y d) := by
  simp only [crypto_mlkem_ntt_decompress_d, crypto_mlkem_ntt_decompress_d_typed, aGuard, aRet61, hy, hd,
    fix_of_in61 y hy, fix_of_in61 d hd, aFxMul, aFxSub, aFxAdd, aFxShr, aFxShl, fix_addInt, fix_mulInt,
    fix_shlInt, fix_subInt, in61_of_fix _ (fix_shrInt _ _), Bool.and_self, Bool.true_and, Bool.and_true, ite_true,
    lit_fix 3329 (by decide), lit_fix 1 (by decide)]

/-- End to end over the AOT-faithful definitions: `decompress-d (compress-d x d) d` is the FIPS 203 round trip
    and lands within circular distance `round(q / 2^(d+1))` of `x`. -/
theorem aval_compress_roundtrip (x d : Nat) (hx : x < 3329) (hd : d = 1 ∨ d = 4 ∨ d = 5 ∨ d = 10 ∨ d = 11) :
    crypto_mlkem_ntt_decompress_d (crypto_mlkem_ntt_compress_d (AVal.int x) (AVal.int d)) (AVal.int d) =
      AVal.int (decompressD (compressD x d) d) ∧
    distQ (decompressD (compressD x d) d) x ≤ roundQDivPow d := by
  have hd11 : d ≤ 11 := by omega
  have hxi : aIn61 (AVal.int x) = true := by rw [in61_iff]; omega
  have hdi : aIn61 (AVal.int d) = true := by rw [in61_iff]; omega
  have hc : compressD x d < 2 ^ d := Nat.mod_lt _ (Nat.two_pow_pos d)
  have hp : 2 ^ d ≤ 2 ^ 11 := Nat.pow_le_pow_right (by decide) hd11
  have hci : aIn61 (AVal.int (compressD x d)) = true := by rw [in61_iff]; omega
  rw [aval_compress_d _ _ hxi hdi, extracted_compress_fips x d hx (by omega) hd11, aval_decompress_d _ _ hci hdi]
  have hr := extracted_compress_roundtrip x d hx hd
  rw [extracted_compress_fips x d hx (by omega) hd11] at hr
  exact ⟨by rw [hr.1], hr.2⟩

/-- `fqmul` over the AOT-faithful definition: on fixnum operands with `|a * b| < q * 2^15` it returns the
    Montgomery product in `(-q, q)`. -/
theorem aval_fqmul_spec (a b : Int) (hlo : -(Q * 32768) < a * b) (hhi : a * b < Q * 32768)
    (ha : aIn61 (AVal.int a) = true) (hb : aIn61 (AVal.int b) = true) :
    crypto_mlkem_ntt_fqmul (AVal.int a) (AVal.int b) = AVal.int (montRed (a * b)) ∧
    -Q < montRed (a * b) ∧ montRed (a * b) < Q ∧ (montRed (a * b) * 65536) % Q = (a * b) % Q := by
  rw [aval_fqmul a b ha hb, extracted_fqmul_exact a b hlo hhi]
  have h := extracted_fqmul a b hlo hhi
  rw [extracted_fqmul_exact a b hlo hhi] at h
  exact ⟨rfl, h⟩

/-- `barrett-reduce` over the AOT-faithful definition. -/
theorem aval_barrett_spec (a : Int) (hlo : -32768 < a) (hhi : a < 32768) :
    crypto_mlkem_ntt_barrett_reduce (AVal.int a) = AVal.int (barrettRed a) ∧
    -1664 ≤ barrettRed a ∧ barrettRed a ≤ 1664 ∧ barrettRed a % Q = a % Q := by
  rw [aval_barrett_reduce a (by rw [in61_iff]; omega), extracted_barrett_exact a hlo hhi]
  have h := extracted_barrett_reduce a hlo hhi
  rw [extracted_barrett_exact a hlo hhi] at h
  exact ⟨rfl, h⟩

/-! ## Layered NTT using the extracted arithmetic -/

private abbrev Poly := Nat → Int
private def Bounded (b : Int) (f : Poly) : Prop := ∀ i < 256, -b < f i ∧ f i < b
private def Agrees (f g : Poly) : Prop := ∀ i < 256, f i = g i

private abbrev fqmul := crypto_mlkem_ntt_fqmul_typed
private abbrev barrett := crypto_mlkem_ntt_barrett_reduce_typed

private def forwardLayer (len : Nat) (f : Poly) (i : Nat) : Int :=
  let z := MlKemProofs.zetaAt (128 / len + i / (2 * len))
  if i % (2 * len) < len then aFxAddInt (f i) (fqmul z (f (i + len)))
  else aFxSubInt (f (i - len)) (fqmul z (f i))

private def inverseLayer (len : Nat) (reduceSum : Bool) (f : Poly) (i : Nat) : Int :=
  let z := MlKemProofs.zetaAt (256 / len - 1 - i / (2 * len))
  if i % (2 * len) < len then
    let s := aFxAddInt (f i) (f (i + len))
    if reduceSum then barrett s else s
  else fqmul z (aFxSubInt (f i) (f (i - len)))

private def inverseFinal (f : Poly) (i : Nat) : Int :=
  if i < 128 then fqmul 1441 (aFxAddInt (f i) (f (i + 128)))
  else fqmul 1397 (aFxSubInt (f i) (f (i - 128)))

private def forwardLayers (f : Poly) : Poly :=
  forwardLayer 2 (forwardLayer 4 (forwardLayer 8
    (forwardLayer 16 (forwardLayer 32 (forwardLayer 64 (forwardLayer 128 f))))))

private def inversePass1 (f : Poly) : Poly :=
  inverseLayer 8 true (inverseLayer 4 false (inverseLayer 2 false f))

private def inversePass2 (f : Poly) : Poly := inverseLayer 32 true (inverseLayer 16 false f)

private def inverseLayers (f : Poly) : Poly := inverseLayer 64 false (inversePass2 (inversePass1 f))

/-- Coefficient model of portable `i64-vec-ntt` mode 2. The seven layers use extracted fixnum
    addition, subtraction and Montgomery multiplication, followed by extracted Barrett reduction. -/
def layeredForward (f : Nat → Int) (i : Nat) : Int := barrett (forwardLayers f i)

/-- Coefficient model of portable mode 3, with Barrett on sums at lengths 8 and 32 and
    the length-128 butterfly fused with Montgomery scaling (1441 and 1397). -/
def layeredInverse (f : Nat → Int) : Nat → Int := inverseFinal (inverseLayers f)

private theorem mul_bounded (a b m n : Int) (hm : 0 ≤ m) (hn : 0 ≤ n)
    (ha : -m ≤ a ∧ a ≤ m) (hb : -n ≤ b ∧ b ≤ n) :
    -(m * n) ≤ a * b ∧ a * b ≤ m * n := by
  have ha' : a.natAbs ≤ m.toNat := by omega
  have hb' : b.natAbs ≤ n.toNat := by omega
  have h : (a * b).natAbs ≤ m.toNat * n.toNat := Int.natAbs_mul a b ▸ Nat.mul_le_mul ha' hb'
  have hc : ((a * b).natAbs : Int) ≤ m * n := by
    have hn' : (m.toNat : Int) * (n.toNat : Int) = m * n := by
      rw [Int.toNat_of_nonneg hm, Int.toNat_of_nonneg hn]
    rw [← hn']
    exact_mod_cast h
  omega

private theorem layerIndices (len i : Nat) (hpos : 2 ≤ len) (hi : i < 256)
    (hcover : (128 / len) * (2 * len) = 256) :
    (i % (2 * len) < len → i + len < 256) ∧ i - len < 256 ∧
    128 / len + i / (2 * len) < 128 := by
  have hb : i / (2 * len) < 128 / len :=
    Nat.div_lt_of_lt_mul (by rw [Nat.mul_comm (2 * len), hcover]; exact hi)
  have he := Nat.mul_le_mul_right (2 * len) (show i / (2 * len) + 1 ≤ 128 / len by omega)
  rw [Nat.add_mul, Nat.one_mul, hcover] at he
  have hd := Nat.div_add_mod i (2 * len)
  rw [Nat.mul_comm (2 * len)] at hd
  have hn : 128 / len ≤ 64 := Nat.div_le_div_left hpos (by decide)
  omega

private theorem fqmul_layer_exact (z x : Int)
    (hz : -1664 ≤ z ∧ z ≤ 1664) (hx : -(8 * Q) < x ∧ x < 8 * Q) :
    fqmul z x = montRed (z * x) ∧ -Q < montRed (z * x) ∧ montRed (z * x) < Q := by
  have hp := mul_bounded z x 1664 (8 * Q) (by decide) (by decide) hz (by omega)
  have lo : -(Q * 32768) < z * x := by unfold Q at *; omega
  have hi : z * x < Q * 32768 := by unfold Q at *; omega
  exact ⟨extracted_fqmul_exact _ _ lo hi, MlKemProofs.montRed_bounds _ lo hi⟩

private theorem forwardLayer_eq (len : Nat) (f g : Poly) (hfg : Agrees f g) (hg : Bounded (7 * Q) g)
    (hpos : 2 ≤ len) (hcover : (128 / len) * (2 * len) = 256) :
    Agrees (forwardLayer len f) (MlKemProofs.nttLayer len g) := by
  intro i hi
  have hidx := layerIndices len i hpos hi hcover
  let z := MlKemProofs.zetaAt (128 / len + i / (2 * len))
  have hz : -1664 ≤ z ∧ z ≤ 1664 := MlKemProofs.alienZetas_bounds_all _ hidx.2.2
  have hi' := hg i hi
  by_cases hlo : i % (2 * len) < len
  · have hj := hidx.1 hlo
    have hj' := hg (i + len) hj
    obtain ⟨hmul, hm⟩ := fqmul_layer_exact z (g (i + len)) hz (by unfold Q at *; omega)
    simp only [forwardLayer, MlKemProofs.nttLayer, hlo, ↓reduceIte, hfg i hi, hfg _ hj]
    change aFxAddInt (g i) (fqmul z (g (i + len))) = g i + montRed (z * g (i + len))
    rw [hmul, addInt_eq, MlKemProofs.fxAdd_eq _ _ (by unfold Q at *; omega) (by unfold Q at *; omega)]
  · have hj := hidx.2.1
    have hj' := hg (i - len) hj
    obtain ⟨hmul, hm⟩ := fqmul_layer_exact z (g i) hz (by unfold Q at *; omega)
    simp only [forwardLayer, MlKemProofs.nttLayer, hlo, ↓reduceIte, hfg i hi, hfg _ hj]
    change aFxSubInt (g (i - len)) (fqmul z (g i)) = g (i - len) - montRed (z * g i)
    rw [hmul, subInt_eq, MlKemProofs.fxSub_eq _ _ (by unfold Q at *; omega) (by unfold Q at *; omega)]

private theorem bounded_weaken {b c : Int} {f : Poly} (hb : Bounded b f) (hbc : b ≤ c) :
    Bounded c f := by
  intro i hi
  have h := hb i hi
  omega

private theorem forwardLayer_bound (s : Nat) (hs : s < 7) (f : Poly) (b : Int)
    (hb : Bounded b f) (hc : b ≤ 7 * Q) :
    Bounded (b + 2300) (MlKemProofs.nttLayer (2 ^ (s + 1)) f) :=
  fun i hi => MlKemProofs.nttLayer_bound s hs f b hc hb i hi

/-- All seven forward layers and the final Barrett pass agree coefficient for coefficient
    with the unbounded-integer schedule. The layer proof discharges the fixnum bounds. -/
theorem layeredForward_exact (f : Nat → Int) (hf : ∀ i < 256, -Q < f i ∧ f i < Q)
    (i : Nat) (hi : i < 256) : layeredForward f i = MlKemProofs.nttPoly f i := by
  have b0 : Bounded Q f := hf
  have b1 := forwardLayer_bound 6 (by decide) _ _ b0 (by decide)
  have b2 := forwardLayer_bound 5 (by decide) _ _ b1 (by decide)
  have b3 := forwardLayer_bound 4 (by decide) _ _ b2 (by decide)
  have b4 := forwardLayer_bound 3 (by decide) _ _ b3 (by decide)
  have b5 := forwardLayer_bound 2 (by decide) _ _ b4 (by decide)
  have b6 := forwardLayer_bound 1 (by decide) _ _ b5 (by decide)
  have e0 : Agrees f f := fun _ _ => rfl
  have e1 := forwardLayer_eq 128 _ _ e0 (bounded_weaken b0 (by decide)) (by decide) (by decide)
  have e2 := forwardLayer_eq 64 _ _ e1 (bounded_weaken b1 (by decide)) (by decide) (by decide)
  have e3 := forwardLayer_eq 32 _ _ e2 (bounded_weaken b2 (by decide)) (by decide) (by decide)
  have e4 := forwardLayer_eq 16 _ _ e3 (bounded_weaken b3 (by decide)) (by decide) (by decide)
  have e5 := forwardLayer_eq 8 _ _ e4 (bounded_weaken b4 (by decide)) (by decide) (by decide)
  have e6 := forwardLayer_eq 4 _ _ e5 (bounded_weaken b5 (by decide)) (by decide) (by decide)
  have e7 := forwardLayer_eq 2 _ _ e6 (bounded_weaken b6 (by decide)) (by decide) (by decide)
  obtain ⟨hbLo, hbHi, _⟩ := MlKemProofs.nttPoly_bounds f hf i hi
  have he : forwardLayers f i = MlKemProofs.nttLayers f i := e7 i hi
  change barrett (forwardLayers f i) = barrettRed (MlKemProofs.nttLayers f i)
  calc
    _ = barrett (MlKemProofs.nttLayers f i) := congrArg barrett he
    _ = _ := extracted_barrett_exact (MlKemProofs.nttLayers f i)
      (by unfold Q at hbLo; omega) (by unfold Q at hbHi; omega)

private theorem inverseLayer_eq (len : Nat) (red : Bool) (f g : Poly) (hfg : Agrees f g)
    (hg : Bounded (4 * Q) g) (hpos : 2 ≤ len)
    (hcover : (128 / len) * (2 * len) = 256) (hmax : 256 / len ≤ 128) :
    Agrees (inverseLayer len red f)
      (if red then MlKemProofs.invnttLayer len g else MlKemProofs.invnttLayerUnred len g) := by
  intro i hi
  have hidx := layerIndices len i hpos hi hcover
  let z := MlKemProofs.zetaAt (256 / len - 1 - i / (2 * len))
  have hbase : 256 / len - 1 < 128 := by omega
  have hk : 256 / len - 1 - i / (2 * len) < 128 := Nat.lt_of_le_of_lt (Nat.sub_le _ _) hbase
  have hz : -1664 ≤ z ∧ z ≤ 1664 := MlKemProofs.alienZetas_bounds_all _ hk
  have hi' := hg i hi
  by_cases hlo : i % (2 * len) < len
  · have hj := hidx.1 hlo
    have hj' := hg (i + len) hj
    have hs : aFxAddInt (g i) (g (i + len)) = g i + g (i + len) := by
      rw [addInt_eq, MlKemProofs.fxAdd_eq _ _ (by unfold Q at *; omega) (by unfold Q at *; omega)]
    have hr := extracted_barrett_exact (g i + g (i + len)) (by unfold Q at *; omega) (by unfold Q at *; omega)
    cases red <;>
      simp only [inverseLayer, MlKemProofs.invnttLayer, MlKemProofs.invnttLayerUnred, hlo, ↓reduceIte,
        hfg i hi, hfg _ hj, hs, hr, Bool.false_eq_true]
  · have hj := hidx.2.1
    have hj' := hg (i - len) hj
    have hd : aFxSubInt (g i) (g (i - len)) = g i - g (i - len) := by
      rw [subInt_eq, MlKemProofs.fxSub_eq _ _ (by unfold Q at *; omega) (by unfold Q at *; omega)]
    have hm := (fqmul_layer_exact z (g i - g (i - len)) hz (by omega)).1
    cases red <;>
      simp only [inverseLayer, MlKemProofs.invnttLayer, MlKemProofs.invnttLayerUnred, hlo, ↓reduceIte,
        hfg i hi, hfg _ hj, hd, hm, z, Bool.false_eq_true]

private theorem inverseFinal_eq (f g : Poly) (hfg : Agrees f g) (hg : Bounded (2 * Q) g) :
    Agrees (inverseFinal f) (MlKemProofs.invnttLayer128Fused g) := by
  intro i hi
  have hi' := hg i hi
  by_cases hlo : i < 128
  · have hj : i + 128 < 256 := by omega
    have hj' := hg (i + 128) hj
    simp only [inverseFinal, MlKemProofs.invnttLayer128Fused, hlo, ↓reduceIte, hfg i hi, hfg _ hj,
      MlKemProofs.F_INVNTT]
    rw [addInt_eq, MlKemProofs.fxAdd_eq _ _ (by unfold Q at *; omega) (by unfold Q at *; omega)]
    exact (fqmul_layer_exact 1441 _ (by decide) (by omega)).1
  · have hj : i - 128 < 256 := by omega
    have hj' := hg (i - 128) hj
    simp only [inverseFinal, MlKemProofs.invnttLayer128Fused, hlo, ↓reduceIte, hfg i hi, hfg _ hj,
      MlKemProofs.F_INVNTT_Z1]
    rw [subInt_eq, MlKemProofs.fxSub_eq _ _ (by unfold Q at *; omega) (by unfold Q at *; omega)]
    exact (fqmul_layer_exact 1397 _ (by decide) (by omega)).1

private theorem inverse_eq (f g : Poly) (e0 : Agrees f g) (hg : Bounded Q g) :
    Agrees (layeredInverse f) (MlKemProofs.invnttFused g) := by
  have b j hj := MlKemProofs.invnttFused_bounds g hg j hj
  have b2 : Bounded (2 * Q) (MlKemProofs.invnttLayerUnred 2 g) := by
    intro j hj
    obtain ⟨lo, hi, _⟩ := b j hj
    exact ⟨lo, hi⟩
  have b4 : Bounded (4 * Q) (MlKemProofs.invnttLayerUnred 4 (MlKemProofs.invnttLayerUnred 2 g)) := by
    intro j hj
    obtain ⟨_, _, lo, hi, _⟩ := b j hj
    exact ⟨lo, hi⟩
  have bp1 : Bounded Q (MlKemProofs.invnttPass1 g) := by
    intro j hj
    obtain ⟨_, _, _, _, lo, hi, _⟩ := b j hj
    exact ⟨lo, hi⟩
  have b16 : Bounded (2 * Q) (MlKemProofs.invnttLayerUnred 16 (MlKemProofs.invnttPass1 g)) := by
    intro j hj
    obtain ⟨_, _, _, _, _, _, lo, hi, _⟩ := b j hj
    exact ⟨lo, hi⟩
  have bp2 : Bounded Q (MlKemProofs.invnttPass2 (MlKemProofs.invnttPass1 g)) := by
    intro j hj
    obtain ⟨_, _, _, _, _, _, _, _, lo, hi, _⟩ := b j hj
    exact ⟨lo, hi⟩
  have b64 : Bounded (2 * Q)
      (MlKemProofs.invnttLayerUnred 64 (MlKemProofs.invnttPass2 (MlKemProofs.invnttPass1 g))) := by
    intro j hj
    obtain ⟨_, _, _, _, _, _, _, _, _, _, lo, hi, _⟩ := b j hj
    exact ⟨lo, hi⟩
  have e1 : Agrees (inverseLayer 2 false f) (MlKemProofs.invnttLayerUnred 2 g) :=
    inverseLayer_eq 2 false f g e0 (bounded_weaken hg (by decide)) (by decide) (by decide) (by decide)
  have e2 : Agrees (inverseLayer 4 false (inverseLayer 2 false f))
      (MlKemProofs.invnttLayerUnred 4 (MlKemProofs.invnttLayerUnred 2 g)) :=
    inverseLayer_eq 4 false _ _ e1 (bounded_weaken b2 (by decide)) (by decide) (by decide) (by decide)
  have e3 : Agrees (inversePass1 f) (MlKemProofs.invnttPass1 g) :=
    inverseLayer_eq 8 true _ _ e2 b4 (by decide) (by decide) (by decide)
  have e4 : Agrees (inverseLayer 16 false (inversePass1 f))
      (MlKemProofs.invnttLayerUnred 16 (MlKemProofs.invnttPass1 g)) :=
    inverseLayer_eq 16 false _ _ e3 (bounded_weaken bp1 (by decide)) (by decide) (by decide) (by decide)
  have e5 : Agrees (inversePass2 (inversePass1 f)) (MlKemProofs.invnttPass2 (MlKemProofs.invnttPass1 g)) :=
    inverseLayer_eq 32 true _ _ e4 (bounded_weaken b16 (by decide)) (by decide) (by decide) (by decide)
  have e6 : Agrees (inverseLayers f)
      (MlKemProofs.invnttLayerUnred 64 (MlKemProofs.invnttPass2 (MlKemProofs.invnttPass1 g))) :=
    inverseLayer_eq 64 false _ _ e5 (bounded_weaken bp2 (by decide)) (by decide) (by decide) (by decide)
  exact inverseFinal_eq (inverseLayers f) _ e6 b64

/-- The extracted arithmetic agrees with the exact fused integer inverse across all seven
    layers, including both signed differences and both fused scale constants. -/
theorem layeredInverse_exact (f : Nat → Int) (hf : ∀ i < 256, -Q < f i ∧ f i < Q)
    (i : Nat) (hi : i < 256) : layeredInverse f i = MlKemProofs.invnttFused f i :=
  inverse_eq f f (fun _ _ => rfl) hf i hi

/-- The portable coefficient model returns the input times `2^16` modulo `q`; one extracted
    Montgomery reduction removes that factor. The inverse output lies in `(-q, q)`. -/
theorem layered_roundtrip (f : Nat → Int) (hf : ∀ i < 256, -Q < f i ∧ f i < Q) (i : Nat) (hi : i < 256) :
    let g := layeredInverse (layeredForward f) i
    g % Q = (65536 * f i) % Q ∧ crypto_mlkem_ntt_montgomery_reduce_typed g % Q = f i % Q ∧ -Q < g ∧ g < Q := by
  have he := layeredForward_exact f hf
  have href : Bounded Q (MlKemProofs.nttPoly f) := by
    intro j hj
    have hb := (MlKemProofs.nttPoly_bounds f hf j hj).2.2
    unfold Q
    omega
  intro g
  have h := MlKemProofs.invnttFused_ntt_invertible f i hi
  have hs : g = MlKemProofs.invnttFused (MlKemProofs.nttPoly f) i :=
    inverse_eq _ _ he href i hi
  have hb₀ := MlKemProofs.invnttFused_bounds _ href i hi
  obtain ⟨_, _, _, _, _, _, _, _, _, _, _, _, hlo, hhi⟩ := hb₀
  have hlo' : -(Q * 32768) < MlKemProofs.invnttFused (MlKemProofs.nttPoly f) i := by unfold Q at *; omega
  have hhi' : MlKemProofs.invnttFused (MlKemProofs.nttPoly f) i < Q * 32768 := by unfold Q at *; omega
  rw [hs, extracted_montgomery_exact _ hlo' hhi']
  exact ⟨h.1, h.2, hlo, hhi⟩

#print axioms layeredForward_exact
#print axioms layeredInverse_exact
#print axioms layered_roundtrip
#print axioms wrap_eq
#print axioms fix_iff
#print axioms in61_iff
#print axioms fxWrap_range
#print axioms fxWrap_congr
#print axioms fxSub_range
#print axioms fxAdd_range
#print axioms fxMul_range
#print axioms wrap_fix
#print axioms addInt_eq
#print axioms subInt_eq
#print axioms mulInt_eq
#print axioms andInt_eq
#print axioms xorInt_eq
#print axioms shrInt_eq
#print axioms shlInt_eq
#print axioms montgomery_reduce_eq
#print axioms fqmul_eq
#print axioms barrett_reduce_eq
#print axioms compress_d_eq
#print axioms decompress_d_eq
#print axioms extracted_montgomery_reduce
#print axioms extracted_montgomery_exact
#print axioms extracted_fqmul
#print axioms extracted_fqmul_exact
#print axioms extracted_barrett_reduce
#print axioms extracted_barrett_exact
#print axioms extracted_compress_fips
#print axioms extracted_decompress_fips
#print axioms extracted_compress_roundtrip
#print axioms extracted_ct_butterfly
#print axioms extracted_gs_butterfly
#print axioms extracted_butterfly_cancel
#print axioms extracted_basemul_pair
#print axioms extracted_basemul_at
#print axioms fix_wrap
#print axioms fix_of_in61
#print axioms in61_of_fix
#print axioms fix_addInt
#print axioms fix_subInt
#print axioms fix_mulInt
#print axioms fix_andInt
#print axioms fix_xorInt
#print axioms fix_shrInt
#print axioms fix_shlInt
#print axioms lit_fix
#print axioms aval_montgomery_reduce
#print axioms aval_fqmul
#print axioms aval_barrett_reduce
#print axioms aval_compress_d
#print axioms aval_decompress_d
#print axioms aval_compress_roundtrip
#print axioms aval_fqmul_spec
#print axioms aval_barrett_spec

end MlKemNttExtractedProof
