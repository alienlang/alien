/-
  MlKemNttExtractedProof: [Extracted Source Bridge] for the scalar reductions and the division-free
  `Compress_d` / `Decompress_d` of `lib/exp/crypto_mlkem_ntt.aln` (FIPS 203 ML-KEM, `q = 3329`).

  `MlKemNttExtracted` is NOT hand-written: `alien --expand-macros` followed by `alien-lean --roots
  montgomery-reduce,barrett-reduce,fqmul,compress-d,decompress-d` produces it byte for byte, and both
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

  Scope: the vector loops (`ntt-at`, `invntt-at`, `basemul-acc-at`, byte codecs, samplers) index with `put` and
  cannot be extracted, and `zeta` (a 128-way case table) exceeds the Lean elaborator recursion limit; their
  shapes are modelled by hand in `MlKemProofs`. No claim is made about compiled machine code or timing.
-/

import MlKemNttExtracted
import MlKemProofs

namespace MlKemNttExtractedProof

open MlKemNttExtracted
open MlKemProofs (Q fxWrap fxAdd fxSub fxMul fxShr fxShl fxAnd fxXor toU fromU fxMontRed montRed fxFqmul
  fxBarrettRed barrettRed fxCompressD fxDecompressD compressD decompressD distQ roundQDivPow
  fxMontRed_eq fxMontRed_spec fxFqmul_spec fxBarrettRed_spec montRed_cong barrettRed_cong
  fxCompressD_eq_fips fxDecompressD_eq_fips compress_decompress_circular_dist basemulZeta basemulZeta_spec
  ctButterfly gsButterfly ct_gs_butterfly_cancel bitRev7 powMod Q_NAT)

set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
variable [AValModel]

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

theorem montgomery_reduce_eq (a : Int) : exp_crypto_mlkem_ntt_montgomery_reduce_typed a = fxMontRed a := by
  simp only [exp_crypto_mlkem_ntt_montgomery_reduce_typed, subInt_eq, xorInt_eq, andInt_eq, mulInt_eq]
  rw [shrInt_eq _ _ (fxSub_range _ _) (by decide)]
  rfl

theorem fqmul_eq (a b : Int) : exp_crypto_mlkem_ntt_fqmul_typed a b = fxFqmul a b := by
  simp only [exp_crypto_mlkem_ntt_fqmul_typed, subInt_eq, xorInt_eq, andInt_eq, mulInt_eq]
  rw [shrInt_eq _ _ (fxSub_range _ _) (by decide)]
  rfl

theorem barrett_reduce_eq (a : Int) : exp_crypto_mlkem_ntt_barrett_reduce_typed a = fxBarrettRed a := by
  simp only [exp_crypto_mlkem_ntt_barrett_reduce_typed, subInt_eq, addInt_eq, mulInt_eq]
  rw [shrInt_eq _ _ (fxAdd_range _ _) (by decide)]
  rfl

theorem compress_d_eq (x : Int) (d : Nat) (hd : d < 64) :
    exp_crypto_mlkem_ntt_compress_d_typed x d = fxCompressD x d := by
  simp only [exp_crypto_mlkem_ntt_compress_d_typed, subInt_eq, addInt_eq, mulInt_eq, andInt_eq]
  rw [shlInt_eq _ _ (by omega), shlInt_eq _ _ (by omega), Int.toNat_natCast,
    shrInt_eq _ _ (fxMul_range _ _) (by decide)]
  rfl

theorem decompress_d_eq (y : Int) (d : Nat) (hd1 : 1 ≤ d) (hd : d < 64) :
    exp_crypto_mlkem_ntt_decompress_d_typed y d = fxDecompressD y d := by
  simp only [exp_crypto_mlkem_ntt_decompress_d_typed, subInt_eq, addInt_eq, mulInt_eq]
  have hs : fxSub (d : Int) 1 = ((d - 1 : Nat) : Int) := by
    rw [MlKemProofs.fxSub_eq _ _ (by omega) (by omega)]; omega
  rw [hs, shlInt_eq _ _ (by omega), Int.toNat_natCast, shrInt_eq _ _ (fxAdd_range _ _) (by omega),
    Int.toNat_natCast]
  rfl

/-! ## Source-to-spec: range and congruence of the extracted reductions modulo `q = 3329` -/

/-- Extracted `montgomery-reduce`: output in `(-q, q)` and `r * 2^16 = a (mod q)` for `|a| < q * 2^15`. -/
theorem extracted_montgomery_reduce (a : Int) (hlo : -(Q * 32768) < a) (hhi : a < Q * 32768) :
    -Q < exp_crypto_mlkem_ntt_montgomery_reduce_typed a ∧ exp_crypto_mlkem_ntt_montgomery_reduce_typed a < Q ∧
    (exp_crypto_mlkem_ntt_montgomery_reduce_typed a * 65536) % Q = a % Q := by
  rw [montgomery_reduce_eq]; exact fxMontRed_spec a hlo hhi

/-- Extracted `montgomery-reduce` is the exact (non-wrapping) Montgomery quotient on its input range. -/
theorem extracted_montgomery_exact (a : Int) (hlo : -(Q * 32768) < a) (hhi : a < Q * 32768) :
    exp_crypto_mlkem_ntt_montgomery_reduce_typed a = montRed a := by
  rw [montgomery_reduce_eq, fxMontRed_eq a hlo hhi]

/-- Extracted `fqmul`: the Montgomery product `a * b * 2^-16 mod q`, in `(-q, q)`. -/
theorem extracted_fqmul (a b : Int) (hlo : -(Q * 32768) < a * b) (hhi : a * b < Q * 32768) :
    -Q < exp_crypto_mlkem_ntt_fqmul_typed a b ∧ exp_crypto_mlkem_ntt_fqmul_typed a b < Q ∧
    (exp_crypto_mlkem_ntt_fqmul_typed a b * 65536) % Q = (a * b) % Q := by
  rw [fqmul_eq]; exact fxFqmul_spec a b hlo hhi

/-- Extracted `fqmul` equals `montRed (a * b)` with no fixnum wrap. -/
theorem extracted_fqmul_exact (a b : Int) (hlo : -(Q * 32768) < a * b) (hhi : a * b < Q * 32768) :
    exp_crypto_mlkem_ntt_fqmul_typed a b = montRed (a * b) := by
  rw [fqmul_eq]
  unfold fxFqmul
  rw [MlKemProofs.fxMul_eq a b (by unfold Q at hlo; omega) (by unfold Q at hhi; omega),
    fxMontRed_eq _ hlo hhi]

/-- Extracted `barrett-reduce`: centered output in `[-1664, 1664]`, congruent mod `q`, for `|a| < 2^15`. -/
theorem extracted_barrett_reduce (a : Int) (hlo : -32768 < a) (hhi : a < 32768) :
    -1664 ≤ exp_crypto_mlkem_ntt_barrett_reduce_typed a ∧ exp_crypto_mlkem_ntt_barrett_reduce_typed a ≤ 1664 ∧
    exp_crypto_mlkem_ntt_barrett_reduce_typed a % Q = a % Q := by
  rw [barrett_reduce_eq]; exact fxBarrettRed_spec a hlo hhi

theorem extracted_barrett_exact (a : Int) (hlo : -32768 < a) (hhi : a < 32768) :
    exp_crypto_mlkem_ntt_barrett_reduce_typed a = barrettRed a := by
  rw [barrett_reduce_eq, MlKemProofs.fxBarrettRed_eq a hlo hhi]

/-! ## Division-free `Compress_d` / `Decompress_d` (anti-KyberSlash) -/

/-- Extracted multiply-shift `compress-d` equals FIPS 203 `Compress_d` for `x < q`, `1 <= d <= 11`. -/
theorem extracted_compress_fips (x d : Nat) (hx : x < 3329) (hd1 : 1 ≤ d) (hd2 : d ≤ 11) :
    exp_crypto_mlkem_ntt_compress_d_typed x d = (compressD x d : Int) := by
  rw [compress_d_eq _ _ (by omega), fxCompressD_eq_fips x d hx hd1 hd2]

/-- Extracted `decompress-d` equals FIPS 203 `Decompress_d` and is canonical, for `y < 2^d`, `1 <= d <= 11`. -/
theorem extracted_decompress_fips (y d : Nat) (hy : y < 2 ^ d) (hd1 : 1 ≤ d) (hd2 : d ≤ 11) :
    exp_crypto_mlkem_ntt_decompress_d_typed y d = (decompressD y d : Int) ∧ decompressD y d < 3329 := by
  rw [decompress_d_eq _ _ hd1 (by omega)]; exact fxDecompressD_eq_fips y d hy hd1 hd2

/-- Round trip of the extracted functions: `Decompress_d (Compress_d x)` is within circular distance
    `round(q / 2^(d+1))` of `x` for every canonical `x` and every ML-KEM `d in {1, 4, 5, 10, 11}`. -/
theorem extracted_compress_roundtrip (x d : Nat) (hx : x < 3329)
    (hd : d = 1 ∨ d = 4 ∨ d = 5 ∨ d = 10 ∨ d = 11) :
    exp_crypto_mlkem_ntt_decompress_d_typed (exp_crypto_mlkem_ntt_compress_d_typed x d) d =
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
    (a + exp_crypto_mlkem_ntt_fqmul_typed z b, a - exp_crypto_mlkem_ntt_fqmul_typed z b) = ctButterfly a b z ∧
    -Q < exp_crypto_mlkem_ntt_fqmul_typed z b ∧ exp_crypto_mlkem_ntt_fqmul_typed z b < Q ∧
    ((a + exp_crypto_mlkem_ntt_fqmul_typed z b) * 65536) % Q = (a * 65536 + z * b) % Q ∧
    ((a - exp_crypto_mlkem_ntt_fqmul_typed z b) * 65536) % Q = (a * 65536 - z * b) % Q := by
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
    (exp_crypto_mlkem_ntt_barrett_reduce_typed (u + v), exp_crypto_mlkem_ntt_fqmul_typed z (v - u)) =
      gsButterfly u v z := by
  rw [extracted_barrett_exact _ hs1 hs2, extracted_fqmul_exact _ _ hlo hhi]
  rfl

/-- Forward then inverse butterfly over the extracted functions returns `(2a, 2b) mod q` whenever the
    twiddles satisfy `z_fwd * z_inv = -2^32 (mod q)`. -/
theorem extracted_butterfly_cancel (a b zf zi : Int)
    (hpair : (zf * zi) % Q = (-(65536 * 65536)) % Q)
    (h1 : -(Q * 32768) < zf * b) (h2 : zf * b < Q * 32768)
    (h3 : -32768 < 2 * a) (h4 : 2 * a < 32768)
    (h5 : -(Q * 32768) < zi * (-(2 * exp_crypto_mlkem_ntt_fqmul_typed zf b)))
    (h6 : zi * (-(2 * exp_crypto_mlkem_ntt_fqmul_typed zf b)) < Q * 32768) :
    exp_crypto_mlkem_ntt_barrett_reduce_typed ((a + exp_crypto_mlkem_ntt_fqmul_typed zf b) +
        (a - exp_crypto_mlkem_ntt_fqmul_typed zf b)) % Q = (2 * a) % Q ∧
    exp_crypto_mlkem_ntt_fqmul_typed zi ((a - exp_crypto_mlkem_ntt_fqmul_typed zf b) -
        (a + exp_crypto_mlkem_ntt_fqmul_typed zf b)) % Q = (2 * b) % Q := by
  have hsum : (a + exp_crypto_mlkem_ntt_fqmul_typed zf b) + (a - exp_crypto_mlkem_ntt_fqmul_typed zf b) = 2 * a := by
    omega
  have hdif : (a - exp_crypto_mlkem_ntt_fqmul_typed zf b) - (a + exp_crypto_mlkem_ntt_fqmul_typed zf b) =
      -(2 * exp_crypto_mlkem_ntt_fqmul_typed zf b) := by omega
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
    (h3 : -(Q * 32768) < a0 * b0 + exp_crypto_mlkem_ntt_montgomery_reduce_typed (a1 * b1) * z)
    (h4 : a0 * b0 + exp_crypto_mlkem_ntt_montgomery_reduce_typed (a1 * b1) * z < Q * 32768)
    (h5 : -(Q * 32768) < a0 * b1 + a1 * b0) (h6 : a0 * b1 + a1 * b0 < Q * 32768) :
    BasemulOut (exp_crypto_mlkem_ntt_montgomery_reduce_typed
        (a0 * b0 + exp_crypto_mlkem_ntt_montgomery_reduce_typed (a1 * b1) * z)) (a0 * b0 + a1 * b1 * gamma) ∧
    BasemulOut (exp_crypto_mlkem_ntt_montgomery_reduce_typed (a0 * b1 + a1 * b0)) (a0 * b1 + a1 * b0) := by
  have hm := extracted_montgomery_reduce (a1 * b1) h1 h2
  have h0 := extracted_montgomery_reduce _ h3 h4
  have hr1 := extracted_montgomery_reduce _ h5 h6
  unfold BasemulOut
  refine ⟨⟨h0.1, h0.2.1, ?_⟩, hr1⟩
  rw [h0.2.2]
  have hmz : (exp_crypto_mlkem_ntt_montgomery_reduce_typed (a1 * b1) * z) % Q = (a1 * b1 * gamma) % Q := by
    rw [Int.mul_emod, hz, ← Int.mul_emod, Int.mul_comm gamma, ← Int.mul_assoc, Int.mul_emod, hm.2.2,
      ← Int.mul_emod]
  rw [Int.add_emod, hmz, ← Int.add_emod]

/-- The base multiplication at pair index `p < 128` with the shipped signed twiddle `basemulZeta p`
    computes the product modulo `X^2 - 17^(2 BitRev7(p) + 1)`. -/
theorem extracted_basemul_at (p : Nat) (hp : p < 128) (a0 a1 b0 b1 : Int)
    (h1 : -(Q * 32768) < a1 * b1) (h2 : a1 * b1 < Q * 32768)
    (h3 : -(Q * 32768) < a0 * b0 + exp_crypto_mlkem_ntt_montgomery_reduce_typed (a1 * b1) * basemulZeta p)
    (h4 : a0 * b0 + exp_crypto_mlkem_ntt_montgomery_reduce_typed (a1 * b1) * basemulZeta p < Q * 32768)
    (h5 : -(Q * 32768) < a0 * b1 + a1 * b0) (h6 : a0 * b1 + a1 * b0 < Q * 32768) :
    BasemulOut (exp_crypto_mlkem_ntt_montgomery_reduce_typed
        (a0 * b0 + exp_crypto_mlkem_ntt_montgomery_reduce_typed (a1 * b1) * basemulZeta p))
        (a0 * b0 + a1 * b1 * (powMod 17 (2 * bitRev7 p + 1) Q_NAT : Int)) ∧
    BasemulOut (exp_crypto_mlkem_ntt_montgomery_reduce_typed (a0 * b1 + a1 * b0)) (a0 * b1 + a1 * b0) :=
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
    exp_crypto_mlkem_ntt_montgomery_reduce (AVal.int a) =
      AVal.int (exp_crypto_mlkem_ntt_montgomery_reduce_typed a) := by
  simp only [exp_crypto_mlkem_ntt_montgomery_reduce, exp_crypto_mlkem_ntt_montgomery_reduce_typed, aGuard, aRet61,
    ha, fix_of_in61 a ha, aFxMul, aFxSub, aFxXor, aFxAnd, aFxShr, fix_subInt, fix_mulInt, fix_andInt, fix_xorInt,
    in61_of_fix _ (fix_shrInt _ _), Bool.and_self, Bool.true_and, ite_true, lit_fix 62209 (by decide),
    lit_fix 65535 (by decide), lit_fix 32768 (by decide), lit_fix 3329 (by decide), lit_fix 16 (by decide)]

theorem aval_fqmul (a b : Int) (ha : aIn61 (AVal.int a) = true) (hb : aIn61 (AVal.int b) = true) :
    exp_crypto_mlkem_ntt_fqmul (AVal.int a) (AVal.int b) = AVal.int (exp_crypto_mlkem_ntt_fqmul_typed a b) := by
  simp only [exp_crypto_mlkem_ntt_fqmul, exp_crypto_mlkem_ntt_fqmul_typed, aGuard, aRet61, ha, hb,
    fix_of_in61 a ha, fix_of_in61 b hb, aFxMul, aFxSub, aFxXor, aFxAnd, aFxShr, fix_subInt, fix_mulInt,
    fix_andInt, fix_xorInt, in61_of_fix _ (fix_shrInt _ _), Bool.and_self, Bool.true_and, ite_true,
    lit_fix 62209 (by decide), lit_fix 65535 (by decide), lit_fix 32768 (by decide), lit_fix 3329 (by decide),
    lit_fix 16 (by decide)]

theorem aval_barrett_reduce (a : Int) (ha : aIn61 (AVal.int a) = true) :
    exp_crypto_mlkem_ntt_barrett_reduce (AVal.int a) = AVal.int (exp_crypto_mlkem_ntt_barrett_reduce_typed a) := by
  simp only [exp_crypto_mlkem_ntt_barrett_reduce, exp_crypto_mlkem_ntt_barrett_reduce_typed, aGuard, aRet61, ha,
    fix_of_in61 a ha, aFxMul, aFxSub, aFxAdd, aFxShr, fix_addInt, fix_mulInt, fix_shrInt,
    in61_of_fix _ (fix_subInt _ _), Bool.and_self, Bool.true_and, Bool.and_true, ite_true,
    lit_fix 20159 (by decide), lit_fix 33554432 (by decide), lit_fix 26 (by decide), lit_fix 3329 (by decide)]

theorem aval_compress_d (x d : Int) (hx : aIn61 (AVal.int x) = true) (hd : aIn61 (AVal.int d) = true) :
    exp_crypto_mlkem_ntt_compress_d (AVal.int x) (AVal.int d) =
      AVal.int (exp_crypto_mlkem_ntt_compress_d_typed x d) := by
  simp only [exp_crypto_mlkem_ntt_compress_d, exp_crypto_mlkem_ntt_compress_d_typed, aGuard, aRet61, hx, hd,
    fix_of_in61 x hx, fix_of_in61 d hd, aFxMul, aFxSub, aFxAdd, aFxShr, aFxShl, aFxAnd, fix_addInt, fix_mulInt,
    fix_shrInt, fix_shlInt, fix_subInt, in61_of_fix _ (fix_andInt _ _), Bool.and_self, Bool.true_and,
    Bool.and_true, ite_true, lit_fix 1664 (by decide), lit_fix 330282857 (by decide), lit_fix 40 (by decide),
    lit_fix 1 (by decide)]

theorem aval_decompress_d (y d : Int) (hy : aIn61 (AVal.int y) = true) (hd : aIn61 (AVal.int d) = true) :
    exp_crypto_mlkem_ntt_decompress_d (AVal.int y) (AVal.int d) =
      AVal.int (exp_crypto_mlkem_ntt_decompress_d_typed y d) := by
  simp only [exp_crypto_mlkem_ntt_decompress_d, exp_crypto_mlkem_ntt_decompress_d_typed, aGuard, aRet61, hy, hd,
    fix_of_in61 y hy, fix_of_in61 d hd, aFxMul, aFxSub, aFxAdd, aFxShr, aFxShl, fix_addInt, fix_mulInt,
    fix_shlInt, fix_subInt, in61_of_fix _ (fix_shrInt _ _), Bool.and_self, Bool.true_and, Bool.and_true, ite_true,
    lit_fix 3329 (by decide), lit_fix 1 (by decide)]

/-- End to end over the AOT-faithful definitions: `decompress-d (compress-d x d) d` is the FIPS 203 round trip
    and lands within circular distance `round(q / 2^(d+1))` of `x`. -/
theorem aval_compress_roundtrip (x d : Nat) (hx : x < 3329) (hd : d = 1 ∨ d = 4 ∨ d = 5 ∨ d = 10 ∨ d = 11) :
    exp_crypto_mlkem_ntt_decompress_d (exp_crypto_mlkem_ntt_compress_d (AVal.int x) (AVal.int d)) (AVal.int d) =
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
    exp_crypto_mlkem_ntt_fqmul (AVal.int a) (AVal.int b) = AVal.int (montRed (a * b)) ∧
    -Q < montRed (a * b) ∧ montRed (a * b) < Q ∧ (montRed (a * b) * 65536) % Q = (a * b) % Q := by
  rw [aval_fqmul a b ha hb, extracted_fqmul_exact a b hlo hhi]
  have h := extracted_fqmul a b hlo hhi
  rw [extracted_fqmul_exact a b hlo hhi] at h
  exact ⟨rfl, h⟩

/-- `barrett-reduce` over the AOT-faithful definition. -/
theorem aval_barrett_spec (a : Int) (hlo : -32768 < a) (hhi : a < 32768) :
    exp_crypto_mlkem_ntt_barrett_reduce (AVal.int a) = AVal.int (barrettRed a) ∧
    -1664 ≤ barrettRed a ∧ barrettRed a ≤ 1664 ∧ barrettRed a % Q = a % Q := by
  rw [aval_barrett_reduce a (by rw [in61_iff]; omega), extracted_barrett_exact a hlo hhi]
  have h := extracted_barrett_reduce a hlo hhi
  rw [extracted_barrett_exact a hlo hhi] at h
  exact ⟨rfl, h⟩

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
